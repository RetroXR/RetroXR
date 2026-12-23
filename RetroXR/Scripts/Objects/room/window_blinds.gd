## Vinyl mini blinds that raise and lower on a pull cord.
##
## Slats are one MultiMesh — 48 of them in a single draw call, with no per-frame
## mesh rebuild; only instance transforms move. Draw calls are the binding
## constraint on Quest, so a slat-per-MeshInstance would have been 48 of them for
## a window dressing.
##
## `drop` is 0 (fully raised) to 1 (fully lowered) and everything derives from it.
## Real blinds do not slide as a rigid unit: the slats STACK at the headrail as
## they rise, so the pitch between them collapses rather than the whole assembly
## translating. That is why raising bunches them at the top instead of sliding
## them out of view.
##
## The tilt wand turns the slats: grab it (trigger) and twist it, or on desktop click it and roll the wheel.
## Two turns either way from level close the slats, one way or the other, up to `max_tilt_deg`. The ladder strings
## stay vertical and ride the slats' edges, the front one dropping as the back one rises. Lowered slats let
## `level_leak` of the daylight through when level and none when shut, so tilting them darkens the room.
##
## Pulling is BeadPullCord's, not a second interaction. The cord signals `pulled`
## and this steps `drop`; leaving the cord's light_path empty stops it toggling a
## lamp as well.
class_name WindowBlinds
extends Node3D

const SLAT_SHADER: Shader = preload("res://Shaders/blind_slat.gdshader")
## The blind's parts, modeled in Blender (RetroXR-models rooms/bedroom/blinds.py): a crowned 1-inch slat with its
## ladder strings and rungs, the headrail with end caps, brackets, tilter and cord lock, the bottom rail, and the
## clear tilt wand. Built for `width` 1.44; without it the parts fall back to plain boxes.
const PARTS_PATH := "res://imported-assets/bedroom/blinds.glb"


signal drop_changed(drop: float)
## The daylight the blinds let in was worked out again: they moved, the slats turned, or the time of day did.
signal daylight_changed


## Window opening the blinds cover, in this node's local space.
@export var width: float = 1.44
@export var height: float = 1.18

@export var slat_count: int = 48
@export var slat_thickness: float = 0.0022
@export var slat_height: float = 0.019

## Pitch when fully raised. Not zero — stacked vinyl slats still occupy their own
## thickness, and collapsing them to a plane makes the headrail look empty.
@export var stack_pitch: float = 0.0055

@export var slat_color: Color = Color(0.87, 0.85, 0.79)

## Peak bow of a hanging slat's middle, in metres. 6 mm is a draught through a
## closed window, not a gale — at more than about 12 mm the slats visibly pass
## through each other, because the gap between them is only a few millimetres
## wider than the slat is thick.
@export var sway_amplitude: float = 0.006
@export var sway_speed: float = 1.1

## Lower bound on the window sun while the blind is down, used ONLY when the sun
## actually casts shadows. See _apply(): with shadows on, the slats do the
## occluding and the light has to survive for them to occlude it.
@export_range(0.0, 1.0) var shadowed_min_open: float = 0.85

## 0 = raised (stacked at the headrail), 1 = lowered (covering the window).
@export_range(0.0, 1.0) var drop: float = 1.0:
	set(v):
		drop = clampf(v, 0.0, 1.0)
		_apply()
		drop_changed.emit(drop)

## -1 to 1: the slats' tilt, as a fraction of `max_tilt_deg` either way; 0 is level.
@export_range(-1.0, 1.0) var tilt: float = 0.0:
	set(v):
		tilt = clampf(v, -1.0, 1.0)
		_apply()

@export var max_tilt_deg: float = 80.0

## Daylight a lowered blind lets through with its slats level, as a fraction of an open window. Tilted shut,
## none.
@export_range(0.0, 1.0) var level_leak: float = 0.35

## How much a single pull changes `drop`. Pulls step DOWN through the range and
## wrap back to fully lowered, which matches the one-cord blinds this models —
## a two-cord blind would need a second cord to reverse, and one cord that only
## ever goes one way is easier to understand in VR than a hidden direction toggle.
@export var step: float = 0.25

@export var animate_time: float = 0.45

## Everything the window's daylight drives, dimmed together as the blinds close.
## Scaling only the sun SPOT was not enough: that removed the sun patch but left
## the room's general daylight untouched, so closing the blinds barely changed the
## room. A covered window has to take the ambient down with it.
##
## Owning these energies is safe. QualityManager rewrites shadow_enabled on every
## light, but only touches light_energy for the "ceiling_light" group, and none of
## these is in it.
@export var sun_path: NodePath
@export var sun_energy: float = 3.0

## The warm directional fill standing in for sky light through the window.
@export var daylight_path: NodePath
@export var daylight_open: float = 0.15
## Not zero when shut — a vinyl blind leaks, and the room still has its lamps.
@export var daylight_shut: float = 0.035

## The room Environment's ambient, which is the rest of the daylight.
@export var env_path: NodePath
@export var ambient_open: float = 0.25
@export var ambient_shut: float = 0.10

var _sun: Light3D = null
var _daylight: Light3D = null
var _env: Environment = null

var _slats: MultiMeshInstance3D = null
var _strings: MultiMeshInstance3D = null
var _wand: VRKnob = null
var _tilt_reported := 0.0
var _tilt_report_at := 0
var _slat_mat: ShaderMaterial = null
var _bottom: MeshInstance3D = null
var _tween: Tween = null


# The scene save finds the room's blinds through this group, not by walking the
# whole room for them (ScenePersistence.BLINDS_GROUP).
func _init() -> void:
	add_to_group(ScenePersistence.BLINDS_GROUP)


func _ready() -> void:
	if not sun_path.is_empty():
		_sun = get_node_or_null(sun_path) as Light3D
	if not daylight_path.is_empty():
		_daylight = get_node_or_null(daylight_path) as Light3D
	if not env_path.is_empty():
		var we := get_node_or_null(env_path) as WorldEnvironment
		if we != null and we.environment != null:
			# Duplicated because a .tscn sub_resource is SHARED between instances
			# of that scene; writing ambient on the shared copy would have every
			# bedroom in a session dimming together.
			we.environment = we.environment.duplicate()
			_env = we.environment
	_build()
	_apply()


## Meshes from the Blender model, by node name; empty if it is missing.
func _parts() -> Dictionary:
	var out := {}
	if not ResourceLoader.exists(PARTS_PATH):
		return out
	var root := (load(PARTS_PATH) as PackedScene).instantiate()
	for node in root.find_children("*", "MeshInstance3D", true, false):
		out[String(node.name)] = (node as MeshInstance3D).mesh
	root.free()
	return out


func _build() -> void:
	var parts := _parts()
	var slat: Mesh = parts.get("slat")
	if slat == null:
		var box := BoxMesh.new()
		box.size = Vector3(width, slat_height, slat_thickness)
		slat = box

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = slat
	mm.instance_count = slat_count

	# On blind_slat.gdshader rather than a StandardMaterial3D, for the sway. The
	# movement is a vertex displacement, so it costs no per-frame GDScript over 48
	# MultiMesh instances — see that shader's header. Sheen and colour are the
	# same vinyl as before, now as shader parameters.
	var mat := ShaderMaterial.new()
	mat.shader = SLAT_SHADER
	mat.set_shader_parameter("slat_color", slat_color)
	mat.set_shader_parameter("slat_roughness", 0.42)
	mat.set_shader_parameter("slat_half_width", width * 0.5)
	mat.set_shader_parameter("sway_speed", sway_speed)
	mat.set_shader_parameter("sway_amplitude", 0.0)
	_slat_mat = mat

	_slats = MultiMeshInstance3D.new()
	# Not physics-interpolated: the engine interpolates MultiMeshes in RenderingServer.tick()/pre_draw() on the
	# main thread, which with the separate render thread (thread_model.windows=2) writes the instance buffer
	# from the wrong thread ("buffer_update can only be called from the render thread") and scatters the
	# instances. These are placed from _process and tweens, so they have nothing to interpolate anyway.
	_slats.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_slats.name = "Slats"
	_slats.multimesh = mm
	_slats.material_override = mat
	add_child(_slats)

	# The ladder strings: two per slat (its front and back edge), vertical whatever the tilt.
	if parts.has("ladder_string"):
		var smm := MultiMesh.new()
		smm.transform_format = MultiMesh.TRANSFORM_3D
		smm.mesh = parts["ladder_string"]
		smm.instance_count = slat_count * 2
		_strings = MultiMeshInstance3D.new()
		# not physics-interpolated: see the note above
		_strings.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_strings.name = "LadderStrings"
		_strings.multimesh = smm
		_strings.material_override = mat
		add_child(_strings)

	# Headrail, fixed at the top. The rails' vertex colors pick out their plastic end caps from the painted steel.
	var hm := StandardMaterial3D.new()
	hm.albedo_color = slat_color.darkened(0.04)
	hm.vertex_color_use_as_albedo = parts.has("headrail")
	hm.roughness = 0.38
	var head := MeshInstance3D.new()
	head.name = "HeadRail"
	if parts.has("headrail"):
		head.mesh = parts["headrail"]
	else:
		var hb := BoxMesh.new()
		hb.size = Vector3(width + 0.03, 0.042, 0.032)
		head.mesh = hb
		head.position = Vector3(0.0, 0.021, 0.0)
	head.material_override = hm
	add_child(head)

	# Bottom rail rides the lowest slat, so it is placed in _apply().
	_bottom = MeshInstance3D.new()
	_bottom.name = "BottomRail"
	if parts.has("bottomrail"):
		_bottom.mesh = parts["bottomrail"]
	else:
		var bb := BoxMesh.new()
		bb.size = Vector3(width + 0.006, 0.026, 0.007)
		_bottom.mesh = bb
	_bottom.material_override = hm
	add_child(_bottom)

	# The tilt wand: clear acrylic, hooked to the tilter at the left end. It is a VRKnob turning about its own
	# length: the knob's pivot points its Z down the wand, and the wand mesh (built in this node's frame) hangs
	# under the pivot so it spins in place. Grabbed two thirds of the way down, where a hand would.
	if parts.has("wand"):
		var aabb: AABB = (parts["wand"] as Mesh).get_aabb()
		var axis_x := aabb.position.x + aabb.size.x * 0.5
		var axis_z := aabb.position.z + aabb.size.z * 0.5
		var grab_y := aabb.position.y + aabb.size.y * 0.25
		_wand = VRKnob.new()
		_wand.name = "TiltWand"
		_wand.position = Vector3(axis_x, grab_y, axis_z)
		_wand.deg_at_zero = 720.0
		_wand.deg_at_one = -720.0
		_wand.engage_radius = 0.06
		_wand.wheel_step = 0.04
		# twisted in the fist as a real wand is: it turns with the wrist's roll, 1:1
		_wand.follow_roll = true
		_wand.value = 0.5 + tilt * 0.5
		var shape := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.02
		cap.height = aabb.size.y
		shape.shape = cap
		shape.position = Vector3(0.0, aabb.position.y + aabb.size.y * 0.5 - grab_y, 0.0)
		_wand.add_child(shape)
		# a hand takes hold anywhere along the rod, top to bottom, not only at one spot on it
		_wand.engage_span = Vector2(aabb.position.y - grab_y, aabb.end.y - grab_y)
		var pivot := Node3D.new()
		pivot.name = VRKnob.PIVOT_NAME
		pivot.rotation = Vector3(deg_to_rad(90.0), 0.0, 0.0)
		_wand.add_child(pivot)
		var wand := MeshInstance3D.new()
		wand.name = "Wand"
		wand.mesh = parts["wand"]
		# the mesh is in the blind's frame: undo the knob's offset and the pivot's turn
		wand.transform = (Transform3D(Basis(), _wand.position) * Transform3D(pivot.basis, Vector3.ZERO)).affine_inverse()
		var wm := StandardMaterial3D.new()
		wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wm.albedo_color = Color(0.86, 0.92, 0.95, 0.35)
		wm.roughness = 0.05
		wm.metallic_specular = 0.9
		wand.material_override = wm
		wand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(wand)
		add_child(_wand)
		_wand.value_changed.connect(_on_wand_turned)


func _apply() -> void:
	if _slats == null:
		return
	# A blind does NOT compress every slat evenly as it rises. The slats still
	# HANGING stay at their full pitch with daylight between them, and only the
	# raised ones bunch up against the headrail. Interpolating one pitch across the
	# whole run was the first attempt and it read as a solid sheet, because at any
	# partial height the pitch fell below slat_height and every slat overlapped its
	# neighbour.
	var full_pitch := height / float(slat_count)
	var hanging := int(round(float(slat_count) * drop))
	var stacked := slat_count - hanging
	var mm := _slats.multimesh
	var a := deg_to_rad(max_tilt_deg) * tilt
	var turned := Basis(Vector3.RIGHT, a)
	var half_depth := 0.0125
	var y := 0.0
	for i in slat_count:
		var raised := i < stacked
		y -= stack_pitch if raised else full_pitch
		# raised slats lie flat in their stack; the hanging ones turn on their long axis
		mm.set_instance_transform(i, Transform3D(Basis() if raised else turned, Vector3(0.0, y, 0.0)))
		if _strings != null:
			var sm := _strings.multimesh
			if raised:
				sm.set_instance_transform(i * 2, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
				sm.set_instance_transform(i * 2 + 1, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
			else:
				# the front edge drops as the back one rises; each string reaches up one pitch to the slat above
				var dy := sin(a) * half_depth
				var dz := cos(a) * half_depth
				sm.set_instance_transform(i * 2, Transform3D(Basis(), Vector3(0.0, y - dy, dz)))
				sm.set_instance_transform(i * 2 + 1, Transform3D(Basis(), Vector3(0.0, y + dy, -dz)))
	if _bottom != null:
		_bottom.position = Vector3(0.0, y - 0.012, 0.0)
	var open := openness()
	if _sun != null:
		# Two different occlusion models, picked by whether the sun can cast.
		#
		# With NO shadows — Quest, and any LOW preset — nothing stops the spot, so
		# fading it out as the blind comes down IS the occlusion. That is the
		# original behaviour and it has to stay.
		#
		# With real shadows, the slats occlude it themselves, and they are not a
		# solid sheet: at 48 slats over 1.18 m the pitch is 24.6 mm against a
		# 19 mm slat, so roughly 5 mm of daylight survives between every pair.
		# That gap is what stripes a floor under a real vinyl mini blind — and
		# fading the spot to zero would leave nothing to cast it. So the energy
		# gets a floor and the geometry does the work.
		var lit: float = open
		if _sun.shadow_enabled:
			lit = maxf(open, shadowed_min_open)
		_sun.light_energy = sun_energy * lit
	if _daylight != null:
		_daylight.light_energy = lerpf(daylight_shut, daylight_open, open)
	if _env != null:
		_env.ambient_light_energy = lerpf(ambient_shut, ambient_open, open)

	# Only the HANGING slats can move. Raised ones are bunched against the
	# headrail with stack_pitch between them and no free length to bow, so the
	# amplitude follows the drop rather than being a constant — a fully raised
	# blind that still fluttered would read as a stack of loose vinyl.
	if _slat_mat != null:
		_slat_mat.set_shader_parameter("sway_amplitude", sway_amplitude * drop)
	daylight_changed.emit()


## Replace the daylight BASE these three energies are scaled from.
##
## TimeOfDay owns the numbers; this script keeps the only writes to
## WindowSun.light_energy, Dusk.light_energy and Environment.ambient_light_energy,
## so there is still exactly one writer per property. Colours are deliberately not
## here — nothing in this script has ever written a light_color, and TimeOfDay
## writes those direct.
func set_daylight_base(p_sun_energy: float, p_daylight_open: float,
		p_daylight_shut: float, p_ambient_open: float, p_ambient_shut: float) -> void:
	sun_energy = p_sun_energy
	daylight_open = p_daylight_open
	daylight_shut = p_daylight_shut
	ambient_open = p_ambient_open
	ambient_shut = p_ambient_shut
	_apply()


## Signal target for BeadPullCord.pulled, which carries a bool that means nothing
## here — a blind has no on/off, only a height. Needed as its own method because
## GDScript will not connect a 1-argument signal to a 0-argument callable.
func _on_cord_pulled(_on: bool) -> void:
	pull_step()


## One pull: step down through the range, wrapping back to fully lowered.
func pull_step() -> void:
	var target: float = drop - step
	if target < -0.001:
		target = 1.0
	target = clampf(target, 0.0, 1.0)
	_animate_to(target)
	NetworkManager.report_event(NetEvents.Event.EV_BLINDS,
		{"blinds": self, "drop": target})


func set_drop_remote(value: float) -> void:
	_animate_to(clampf(value, 0.0, 1.0))


func _animate_to(target: float) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_drop, drop, target, animate_time) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _set_drop(v: float) -> void:
	drop = v


## Fraction of the window still open, for anything that wants to dim with the
## blinds — the sun spot does.
func openness() -> float:
	return (1.0 - drop) + drop * slat_leak()


## What comes between the hanging slats, as a fraction of a bare window: `level_leak` with them level, none shut.
func slat_leak() -> float:
	var c := cos(deg_to_rad(max_tilt_deg) * tilt)
	return level_leak * c * c


## Where the bottom rail hangs, in the world: the window is bare below it.
func bottom_position() -> Vector3:
	return _bottom.global_position if _bottom != null else global_position


## The wand turned under a hand: tilt follows it, and the room hears about it a few times a second rather than
## every frame of the twist.
func _on_wand_turned(v: float) -> void:
	tilt = (v - 0.5) * 2.0
	var now := Time.get_ticks_msec()
	if absf(tilt - _tilt_reported) > 0.02 and now - _tilt_report_at > 120:
		_tilt_reported = tilt
		_tilt_report_at = now
		NetworkManager.report_event(NetEvents.Event.EV_BLINDS,
			{"blinds": self, "drop": drop, "tilt": tilt})


## A slot restore: drop and tilt at once, no animation and nothing reported. A pull
## still easing toward its target would otherwise land after this and undo it.
func apply_state(p_drop: float, p_tilt: float) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	drop = p_drop
	set_tilt_remote(p_tilt)
	print("[WindowBlinds] %s restored: drop %.2f tilt %.2f" % [name, drop, tilt])


## Another player turned the wand, or a late join is catching up: set it without reporting it back.
func set_tilt_remote(value: float) -> void:
	tilt = clampf(value, -1.0, 1.0)
	_tilt_reported = tilt
	if _wand != null:
		_wand.set_value_no_signal(0.5 + tilt * 0.5)
