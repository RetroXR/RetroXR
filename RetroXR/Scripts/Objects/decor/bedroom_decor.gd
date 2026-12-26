## BedroomDecor — a small thing that stands on a nightstand, a desk or a shelf: the RETRO XR lamps, plants and
## clocks (RetroXR-models generic/bedroom-decor, imported-assets/furniture/bedroom-decor/). One scene each on this one
## script; what a piece does is what its model's contract says it has:
##
##   light + switch   a LAMP. LampSwitch holds its state (saved and synced as a VRSlider); the parts that glow
##                    (`light.glow`) go dark with it. On a desktop GPU it also lights the room, an omni light in a shade
##                    or a spot out of a head. On a headset it only GLOWS: every light in reach is paid for by every
##                    pixel of what it reaches there (screen_cast_light.gd), so none is made. `light.kind`
##                    "glow" (the string lights) lights the room nowhere.
##   display          an LED CLOCK: the real time, drawn over the model's stand-in 7:42.
##   hands            a wind-up CLOCK: the hands turned to the real time.
##   wall             hangs on what it is let go against (WallHanger): the string lights, the picture frames, the
##                    corkboard (whose cork is a surface like any other: a Poster let go against it is pinned up). Its origin
##                    is the middle of its BACK.
##   picture          a FRAME: a Poster let go against it fits itself into it (picture_pose, picture_size).
##   none of those    a prop. (The boomboxes are of the same set, on a script of their own: Boombox.)
##
## Collision is the contract's hulls (`solid_shape`), fitted to the drawn parts by the models repo (tools/collision.py).
## The frame is glTF meters, the origin the middle of the base on the floor (or of a wall piece's back), the front +Z.
class_name BedroomDecor
extends XRToolsPickable

const TAG := "Decor"
const CLICK_CLIP := "res://Audio/lamp/chain_pull.wav"
## How far a pointer's boxes stand out of the switch and the shade, so they are met before the lamp's own collision.
const AIM_SWITCH := 0.008
const AIM_SHADE := 0.004
## Light3D energy per watt, and how far a lamp reaches (m).
const OMNI_PER_WATT := 0.008
const SPOT_PER_WATT := 0.03
const REACH := 4.0
## A bulb's radius (m), for the path tracer's soft shadows.
const BULB_SIZE := 0.03
## A shade beside the wall its own light falls on has to be the brighter of the two; with no light, as drawn.
const GLOW_BESIDE_LIGHT := 2.2
## The render layer of a lamp's shadow stand-ins (_stand_in_shadow): no camera draws it, and a lamp's own light casts
## nothing of it.
const SHADOW_LAYER := 1 << 14
## How much larger than a frame's opening its picture is: its edge goes under the rails. Cut to the opening, a line of
## the pale backing board showed all round it.
const UNDER_RAILS := 0.006
## A halogen's LOW.
const LOW := 0.4
## What the wind-up clock's alarm is set to.
const ALARM_HOUR := 7.0

## The model's contract.
@export_file("*.json") var contract_path := ""
## The type the scene is saved and spawned as.
@export var type_id := ""

## What a clock asks for the time: {hour, minute, second}. A test sets its own.
var time_source: Callable = Time.get_time_dict_from_system
## Set from a save before _ready: it was hanging, and hangs again.
var stuck_from_save := false

@onready var _model: ApplianceModel = get_node_or_null("Model") as ApplianceModel

var _contract: Dictionary = {}
var _hanger: WallHanger = null
var _switch: LampSwitch = null
var _light: Light3D = null
var _full_energy := 0.0
# This lamp's own copies of the glowing materials, and the energy each was drawn with.
var _glow: Dictionary = {}
# The switch part on every level, and how it stands on the model.
var _switch_rest: Dictionary = {}
var _click: PcmOneShot = null
var _click_frames: PackedVector2Array
var _display: VfdDisplay = null
var _shown := ""


func _ready() -> void:
	super()
	add_to_group("spawned")
	_contract = DeckFace.contract(contract_path, TAG)
	if _contract.is_empty() or _model == null:
		push_warning("[%s] %s: no contract or no model (%s); nothing to build" % [TAG, name, contract_path])
		return
	var boxes: Array = _contract.get("collision", [])
	for i in boxes.size():
		if not bool(boxes[i].get("soft", false)):
			add_child(solid_shape("Part%d" % i, boxes[i]))
	if DrawerFurniture.build_pointer_area(self) == 0:
		push_warning("[%s] %s: no collision in %s: it falls through the floor and no laser can take it" % [TAG, name,
			contract_path.get_file()])
	# Leaves: a pointer takes the plant by them, nothing else meets them (they trail over a shelf's edge).
	for i in boxes.size():
		if bool(boxes[i].get("soft", false)):
			get_node("PointerArea").add_child(_shape("Soft%d" % i, _box(boxes[i])))
	# Weighted low, as each of these is (a lamp's base, a pot's soil, a clock's feet): Godot takes the boxes to be solid
	# through and through, and a lamp under its big light shade goes over at a touch.
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, float((_contract["size"] as Array)[1]) * 0.2, 0.0)
	if bool(_contract.get("wall", false)):
		var whole := _box({"centre": _contract["centre"], "size": _contract["size"]})
		center_of_mass = whole.get_center()
		_hanger = WallHanger.attach(self, whole, stuck_from_save)
	for i in range(1, _model.levels.size()):
		for m in _model.levels[i].find_children("*", "MeshInstance3D", true, false):
			m.add_to_group("outline_exclude")
	var does := "a prop"
	if _contract.has("light"):
		_build_lamp()
		does = "a lamp, %s" % ("glow only" if _light == null else _light.get_class())
	elif _contract.has("display") or _contract.has("hands"):
		_build_clock()
		does = "a clock"
	if _hanger != null:
		does += ", hangs on a wall"
	print("[%s] %s (%s): %d boxes, %s" % [TAG, name, type_id, boxes.size(), does])


## Whether a lamp here lights the room or only glows.
static func lights_the_room() -> bool:
	return not ShellLighting.active() and RenderingServer.get_current_rendering_method() != "mobile"


func lamp_switch() -> LampSwitch:
	return _switch


func room_light() -> Light3D:
	return _light


## Whether it hangs on something now.
func is_stuck() -> bool:
	return _hanger != null and _hanger.stick.is_stuck()


## What it hangs on, or null.
func stick_host() -> Node3D:
	return _hanger.stick.target if is_stuck() else null


## How big a picture a frame takes, width first; zero for anything else.
func picture_size() -> Vector2:
	var row: Dictionary = _contract.get("picture", {})
	if row.is_empty():
		return Vector2.ZERO
	return Vector2(row["size"][0], row["size"][1]) + Vector2.ONE * UNDER_RAILS


## Where a picture lies in a frame, in the room: its middle, facing out.
func picture_pose() -> Transform3D:
	var out := float((_contract.get("picture", {}) as Dictionary).get("out", 0.0))
	return global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, out))


## The time an LED clock shows now ("" on anything else).
func shown_time() -> String:
	return _shown


# --- lamps ----------------------------------------------------------------------------------------------------------------

func _build_lamp() -> void:
	var light: Dictionary = _contract["light"]
	for part_name: String in light.get("glow", []):
		for node in _model.parts(part_name):
			_own_glow(node as MeshInstance3D)
	if lights_the_room() and str(light.get("kind", "")) != "glow":
		_build_light(light)
	_build_switch(_contract.get("switch", {}))


## Give this lamp its own copy of a glowing part's materials: the mesh is shared by every lamp of its kind.
func _own_glow(mesh: MeshInstance3D) -> void:
	if mesh == null or mesh.mesh == null:
		push_warning("[%s] %s: a glowing part of %s is no mesh" % [TAG, name, contract_path.get_file()])
		return
	for i in mesh.mesh.get_surface_count():
		var src := mesh.get_active_material(i) as BaseMaterial3D
		if src == null or not src.emission_enabled:
			continue
		var own := src.duplicate() as BaseMaterial3D
		mesh.set_surface_override_material(i, own)
		_glow[own] = src.emission_energy_multiplier


func _build_light(row: Dictionary) -> void:
	var at := _model.part_transform("BulbCenter", self)
	var watts := float(row.get("watts", 40.0))
	if str(row.get("kind", "omni")) == "spot":
		var spot := SpotLight3D.new()
		spot.spot_range = REACH
		# The contract's cone is the whole of it, Godot's angle its half.
		spot.spot_angle = float(row.get("cone_deg", 90.0)) * 0.5
		spot.spot_angle_attenuation = 0.7
		# The marker's +Z is the way it shines; a Light3D shines along its -Z.
		at.basis = at.basis * Basis(Vector3.UP, PI)
		_full_energy = watts * SPOT_PER_WATT
		_light = spot
	else:
		var omni := OmniLight3D.new()
		omni.omni_range = REACH
		_full_energy = watts * OMNI_PER_WATT
		_light = omni
	var c: Array = row.get("color", [1.0, 0.8, 0.55])
	_light.name = "RoomLight"
	_light.light_color = Color(c[0], c[1], c[2])
	_light.transform = at
	_light.shadow_caster_mask &= ~SHADOW_LAYER
	_light.set_meta(QualityManager.TRACED_SIZE_META, BULB_SIZE)
	add_child(_light)
	_stand_in_shadow()


## Every other light still casts the lamp's shadow; its own does not. The bulb is INSIDE the lamp: the shade would shut
## its light in, and the wire that holds the shade, 5 cm from the bulb, was a rope across the whole wall. (The real
## light comes off the shade, not off a point.) So the model casts nothing, and its lightest level casts for it, seen
## only as a shadow, on a layer the lamp's own light leaves out.
func _stand_in_shadow() -> void:
	for level in _model.levels:
		for m: MeshInstance3D in level.find_children("*", "MeshInstance3D", true, false):
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var far := _model.levels[-1]
	for m: MeshInstance3D in far.find_children("*", "MeshInstance3D", true, false):
		var shadow := MeshInstance3D.new()
		shadow.name = "Shadow%s" % m.name
		shadow.mesh = m.mesh
		shadow.layers = SHADOW_LAYER
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		shadow.add_to_group("outline_exclude")
		shadow.transform = global_transform.affine_inverse() * m.global_transform
		add_child(shadow)


func _build_switch(row: Dictionary) -> void:
	var part := _model.part("Switch") as MeshInstance3D
	var shade := _model.part("Shade") as MeshInstance3D
	if part == null or shade == null:
		push_warning("[%s] %s: no Switch or Shade part in %s; it stays on" % [TAG, name, contract_path.get_file()])
		return
	for node in _model.parts("Switch"):
		_switch_rest[node] = node.transform
	var steps := (row.get("positions_mm", [0, 1]) as Array).size()
	# Where the part is at any step: a slide's knob is 18 mm along at full.
	var rest := part.transform
	var part_box := ApplianceModel.node_bounds(part, self)
	for i in steps:
		part.transform = rest * switch_pose(row, i)
		part_box = part_box.merge(ApplianceModel.node_bounds(part, self))
	part.transform = rest
	var fingers: Array[AABB] = [part_box]
	var aims: Array[AABB] = [part_box.grow(AIM_SWITCH)]
	var touch := str(row.get("kind", "")) == "touch"
	if touch:
		fingers.clear()
	for b: Dictionary in _contract.get("collision", []):
		if str(b.get("name", "")) == "Shade":
			aims.append(_box(b).grow(AIM_SHADE))
		elif touch:            # the whole metal stand is the switch
			fingers.append(_box(b))
	_switch = LampSwitch.new()
	_switch.set_up(aims, fingers, steps)
	_switch.value = 1.0
	add_child(_switch)
	_switch.set_knob_mesh(shade)
	_switch.pointer_outline = shade
	if not touch:
		_click_frames = PcmClip.load_frames(CLICK_CLIP)
		_click = PcmOneShot.new()
		_click.name = "Click"
		_click.unit_size = 0.6
		_click.max_distance = 3.0
		_click.volume = 0.5
		add_child(_click)
	_switch.stepped.connect(_on_step)
	_switch.value_changed.connect(_on_switched)
	_on_step(_switch.step())


## Pose the switch and light the lamp for a step, however it came.
func _on_step(step: int) -> void:
	var level := 0.0 if step == 0 else (1.0 if step == _switch.steps - 1 else LOW)
	for mat: BaseMaterial3D in _glow:
		mat.emission_energy_multiplier = float(_glow[mat]) * level * (1.0 if _light == null else GLOW_BESIDE_LIGHT)
	if _light != null:
		_light.light_energy = _full_energy * level
		_light.visible = level > 0.0
	var pose := switch_pose(_contract.get("switch", {}), step)
	for node: Node3D in _switch_rest:
		node.transform = (_switch_rest[node] as Transform3D) * pose


## The click is for a press, never for a room being put back.
func _on_switched(_value: float) -> void:
	if _click != null and _switch.last_input != "code":
		_click.play(_click_frames)


## How the switch part stands at `step`, from how the model draws it.
static func switch_pose(row: Dictionary, step: int) -> Transform3D:
	var a: Array = row.get("axis", [1, 0, 0])
	var axis := Vector3(a[0], a[1], a[2]).normalized()
	match str(row.get("kind", "")):
		"turn_key":
			return Transform3D(Basis(axis, deg_to_rad(float(row.get("step_deg", 90.0))) * step), Vector3.ZERO)
		"push":        # a latching button: in while the lamp is on
			return Transform3D(Basis.IDENTITY, axis * float(row.get("travel_mm", 0.0)) * 0.001 * step)
		"rocker":      # drawn on; off, the other end is down
			return Transform3D(Basis(axis, deg_to_rad(-2.0 * float(row.get("tilt_deg", 0.0))) * (1 - step)), Vector3.ZERO)
		"slide":
			return Transform3D(Basis.IDENTITY, axis * float((row["positions_mm"] as Array)[step]) * 0.001)
	return Transform3D.IDENTITY


# --- clocks ---------------------------------------------------------------------------------------------------------------

func _build_clock() -> void:
	if _contract.has("display"):
		var row: Dictionary = _contract["display"]
		var part := _model.part(str(row.get("node", "Display"))) as MeshInstance3D
		if part == null:
			push_warning("[%s] %s: no display part; it stays at the model's 7:42" % [TAG, name])
			return
		var size: Array = row["size"]
		_display = VfdDisplay.new()
		_display.name = "Display"
		_display.size_m = Vector2(size[0], size[1])
		_display.px_per_mm = 4.0
		_display.painter = _paint_digits
		_display.position = ApplianceModel.node_bounds(part, self).get_center() + Vector3(0.0, 0.0, 0.0002)
		add_child(_display)
		_model.hide_part(part.name)
	var tick := Timer.new()
	tick.name = "Tick"
	tick.wait_time = 1.0
	tick.autostart = true
	tick.timeout.connect(tell_time)
	add_child(tick)
	tell_time()


## Show the time now: the digits only when the minute has changed (each is a viewport redraw), the hands every second.
func tell_time() -> void:
	var now: Dictionary = time_source.call()
	var h := int(now["hour"])
	var m := int(now["minute"])
	if _display != null:
		var text := digits_for(h, m)
		if text != _shown:
			_shown = text
			_display.refresh()
	elif _contract.has("hands"):
		var angles := hand_angles(h, m, int(now["second"]))
		for hand: String in angles:
			for node in _model.parts(hand):
				node.rotation.z = angles[hand]


## Four characters, twelve-hour, no leading zero, as a bedside clock shows them.
static func digits_for(hour: int, minute: int) -> String:
	var h := hour % 12
	return "%2d%02d" % [12 if h == 0 else h, minute]


## Each hand's turn about the dial's +Z (toward the reader), from twelve: clockwise is negative.
static func hand_angles(hour: int, minute: int, second: int) -> Dictionary:
	var mins := minute + second / 60.0
	return {"HourHand": -TAU * (hour % 12 + mins / 60.0) / 12.0, "MinuteHand": -TAU * mins / 60.0,
		"SecondHand": -TAU * second / 60.0, "AlarmHand": -TAU * ALARM_HOUR / 12.0}


## The digits where the models repo's tools/prep_textures.py draws them on its 512 x 128 stand-in.
func _paint_digits(canvas: Control, size: Vector2) -> void:
	var row: Dictionary = _contract["display"]
	var s := size.x / 512.0
	var lit := _rgb(row["lit"])
	var ghost := _rgb(row["ghost"])
	canvas.draw_rect(Rect2(Vector2.ZERO, size), _rgb(row["back"]))
	var x := [120.0, 190.0, 300.0, 370.0]
	for i in 4:
		var on: String = VfdDisplay.SEGS.get(_shown.substr(i, 1), "")
		var bars := VfdDisplay.seg_polys(Rect2(x[i] * s, 20.0 * s, 50.0 * s, 88.0 * s), 11.0 * s, 0.13)
		for bar: String in bars:
			canvas.draw_colored_polygon(bars[bar], lit if on.contains(bar) else ghost)
	for y: float in [54.0, 88.0]:
		canvas.draw_circle(Vector2(274.0, y) * s, 6.0 * s, lit)


static func _rgb(c: Array) -> Color:
	return Color8(int(c[0]), int(c[1]), int(c[2]))


static func _shape(shape_name: String, box: AABB) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.name = shape_name
	ApplianceModel.fit_box(cs, box)
	return cs


## One part of a contract's `collision`: its hull (points about the middle), or its box where it is too thin to have one.
## A box alone stood out round everything turned: a floppy lay on the empty corner of a lamp's round base, in the air.
static func solid_shape(shape_name: String, row: Dictionary) -> CollisionShape3D:
	var hull: Array = row.get("hull", [])
	if hull.is_empty():
		return _shape(shape_name, _box(row))
	var points := PackedVector3Array()
	for i in range(0, hull.size() - 2, 3):
		points.append(Vector3(hull[i], hull[i + 1], hull[i + 2]))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var cs := CollisionShape3D.new()
	cs.name = shape_name
	cs.shape = shape
	cs.position = _box(row).get_center()
	return cs


static func _box(row: Dictionary) -> AABB:
	var c: Array = row["centre"]
	var s: Array = row["size"]
	var size := Vector3(s[0], s[1], s[2])
	return AABB(Vector3(c[0], c[1], c[2]) - size * 0.5, size)
