## CommodoreMonitorShell -- a Commodore Amiga monitor as a RetroTV cabinet (2026-12-15):
## the Amiga 1080 (Cbm1080Shell) and the 1084S-P (Cbm1084sShell).
##
## Geometry and controls only, as every RetroTVShell: the tube, the sockets, the sound and
## the power are the set's. Everything is in the RetroXR-models item's GLB frame (meters,
## +Y up from the table, the screen toward +Z, the middle of the width at x 0), under a
## node lowered by half the height so the set's origin stays the middle of its body, and
## every part, pivot and anchor carries the GLB's own name. So the same code drives
##   - the STAND-IN, built here from boxes and cylinders (`model_levels` empty): the
##     game's own tube sits in its ScreenSeat at the item's stock-tube scale; and
##   - a MOD's model (`model_levels` the three GLB levels, nearest first): its own glass
##     is the picture (recentred on the ScreenSeat), its moving parts are lifted off
##     LOD0 onto the shell so they draw at every distance, and its anchors place the
##     sockets. A mod's scene is this script (a subclass) with `model_levels` set, and
##     ModApi.override_tv_shell puts it in place of the stand-in; nothing else changes.
##
## A subclass names its parts (POWER, the door, the knobs, the slides) and builds its
## stand-in; this class builds the controls on whichever is there:
##   POWER          a latched VRButton: the set's own power (set_power), its lamp lit
##                  while the set is on
##   the door       a VRHinge on the model's ControlDoorPivot (the pivot's X); the knobs
##                  and slides behind it answer a hand only with it open
##   VOLUME,        VRKnobs: the set's volume and the options panel's brightness; the
##   BRIGHT(NESS)   rest turn and keep their place
##   the slides     VRSliders; the INPUT slide picks the set's source (the subclass says
##                  which position is which input; a second one that decides it, the
##                  1084S's rear CVBS / LCA, follows through _follow_source), the rest
##                  only move
## The collision is the subclass's boxes in the GLB frame, kept clear of the front well
## and the rear jacks (a box over a control hides it from the laser).
class_name CommodoreMonitorShell
extends RetroTVShell

const MM := 0.001
const POINTABLE := 1 | (1 << 20)
const SYNC_SECONDS := 0.25
## BRIGHT spans the options panel's Brightness from 0.5 to 1.5, its middle 1.0.
const BRIGHT_LOW := 0.5
const LAMP_RED := Color(1.0, 0.06, 0.04)
## A phono plug's origin stands this far proud of the model's jack tip (xenu.c1702's).
const PHONO_PROUD := 0.007

## The model's three levels, nearest first. Empty: the stand-in.
@export var model_levels: PackedStringArray = PackedStringArray()

var levels: Array[Node3D] = []
var current_lod := 0
var power_button: VRButton = null
var door_hinge: VRHinge = null
## The knobs by the model's part name (KnobVolume, ...).
var knobs: Dictionary = {}
## The slides by the model's part name (VideoMode, SignalSwitch, ...).
var sliders: Dictionary = {}
var _tv: RetroTV = null
var _door: Node3D = null
var _lit_lamp: StandardMaterial3D = null
var _lamp_lit := false
var _knobs_open := true
var _volume_part := ""
var _volume_seen := -1.0
var _bright_seen := -1.0
var _source_seen := -1
var _sync_clock := 0.0
var _stand_in := true


# ── what a subclass says ─────────────────────────────────────────────────────

## The log's name for this monitor.
func _monitor_name() -> String:
	return "Commodore monitor"


## The cabinet's height, mm: the model's origin is on the table, the set's mid-height.
func _height_mm() -> float:
	return body_size.y / MM


## ScreenSeat in the GLB frame, mm, and the tube's lean (degrees about X, + leans back).
func _tube_center_mm() -> Vector3:
	return Vector3.ZERO


func _tube_lean_deg() -> float:
	return 0.0


## The stock tube's scale for the stand-in (the item README's).
func _tube_scale() -> Vector3:
	return Vector3.ONE


## The pivots of moving parts, lifted off LOD0 so they draw at every distance.
func _pivots() -> Array:
	return []


## Where each marker the set reads goes, in the GLB frame (mm) -> {name: Transform3D in mm}.
func _markers() -> Dictionary:
	return {}


## The collision boxes, GLB frame, mm: [[min, max], ...].
func _boxes_mm() -> Array:
	return []


## Build the stand-in under `root` (the GLB frame), every node named as the model's.
func _build_stand_in(_root: Node3D) -> void:
	pass


## Build the knobs, slides and anything else of this monitor's (after POWER and the door).
func _build_controls() -> void:
	pass


## The input the INPUT slide's `value` means, or -1 for none.
func _source_for_slide(_value: float) -> int:
	return -1


## The INPUT slide's value for the set's current source, or -1 to leave it.
func _slide_for_source(_source: int) -> float:
	return -1.0


## The INPUT slide's part name, or "".
func _input_slide() -> String:
	return ""


## The set's source moved: any other slide that says which input it is follows it (a
## 1084S's rear CVBS / LCA). The INPUT slide has already.
func _follow_source(_source: int) -> void:
	pass


## How far POWER goes in (m), and where the door stands open (degrees about its pivot's X).
func _power_travel() -> float:
	return 0.002


func _door_open_deg() -> float:
	return 90.0


## Behind the door: the knobs and these slides answer only with it open past this.
func _door_reach_deg() -> float:
	return 60.0


func _behind_door() -> Array:
	return []


# ── building ─────────────────────────────────────────────────────────────────

func _ready() -> void:
	_tv = get_parent() as RetroTV
	var offset := Vector3(0, -_height_mm() * 0.5 * MM, 0)
	_stand_in = model_levels.is_empty()
	if not _stand_in:
		for path: String in model_levels:
			var packed := load(path) as PackedScene
			if packed == null:
				push_warning("[TV] %s: %s did not load; the stand-in instead" % [_monitor_name(), path])
				for l: Node3D in levels:
					l.queue_free()
				levels.clear()
				_stand_in = true
				break
			var model := packed.instantiate() as Node3D
			# The GLB's own ScreenSeat is a Blender empty turned 90 degrees about X; the
			# set seats its glass on the first ScreenSeat it finds (RetroTVShell._seat),
			# which must be this script's, or the picture lies face down in the tube.
			var glb_seat := model.find_child("ScreenSeat", true, false)
			if glb_seat != null:
				glb_seat.name = "ModelScreenSeat"
			model.position = offset
			add_child(model)
			levels.append(model)
			model.visible = levels.size() == 1
	if _stand_in:
		var root := Node3D.new()
		root.name = "StandIn"
		root.position = offset
		add_child(root)
		_build_stand_in(root)
		levels.append(root)
	_place_markers(offset)
	if not _stand_in:
		_use_model_glass()
	for pivot_name: String in _pivots():
		_lift(pivot_name)
	_door = get_node_or_null("ControlDoorPivot") as Node3D
	_lit_lamp = StandardMaterial3D.new()
	_lit_lamp.albedo_color = Color(0.9, 0.12, 0.08)
	_lit_lamp.emission_enabled = true
	_lit_lamp.emission = LAMP_RED
	_lit_lamp.emission_energy_multiplier = 3.0
	if _tv != null:
		_tv.ready.connect(_finish_fit, CONNECT_ONE_SHOT)
	super._ready()
	print("[TV] %s: %s, %d level(s), body %s mm" % [_monitor_name(),
		"the stand-in" if _stand_in else "the model", levels.size(), (body_size / MM).snapped(Vector3.ONE * 0.1)])


## The markers the set reads (ScreenSeat, the speakers, the jack, the cord), from the
## subclass's GLB-frame poses. The stand-in's ScreenSeat carries the stock tube's scale;
## a model's is unscaled, its own glass being the picture.
func _place_markers(offset: Vector3) -> void:
	var lean := Basis(Vector3.RIGHT, -deg_to_rad(_tube_lean_deg()))
	var seat := Marker3D.new()
	seat.name = "ScreenSeat"
	add_child(seat)
	seat.transform = Transform3D(lean * (Basis.from_scale(_tube_scale()) if _stand_in else Basis()),
		_tube_center_mm() * MM + offset)
	var marks := _markers()
	for marker_name: String in marks:
		var xf: Transform3D = marks[marker_name]
		var m := Marker3D.new()
		m.name = marker_name
		add_child(m)
		m.transform = Transform3D(xf.basis, xf.origin * MM + offset)


## The model's own glass as the set's picture: its Screen mesh, recentred on ScreenSeat
## and turned back by the tube's lean, so RetroTV's OSD and touch keep their frame.
func _use_model_glass() -> void:
	var picture := _part("Screen") as MeshInstance3D
	if picture == null or _tv == null:
		push_warning("[TV] %s: the model has no Screen; the stock tube shows" % _monitor_name())
		return
	var center := _tube_center_mm() * MM
	var unlean := Basis(Vector3.RIGHT, deg_to_rad(_tube_lean_deg()))
	var pose := levels[0].global_transform.affine_inverse() * picture.global_transform
	var mesh := ArrayMesh.new()
	for surface in picture.mesh.get_surface_count():
		var arrays := picture.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in vertices.size():
			vertices[i] = unlean * (pose * vertices[i] - center)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		var normals: Variant = arrays[Mesh.ARRAY_NORMAL]
		if normals is PackedVector3Array:
			var n := normals as PackedVector3Array
			for i in n.size():
				n[i] = unlean * (pose.basis * n[i])
			arrays[Mesh.ARRAY_NORMAL] = n
		# Tangents would need the same turn; the glass's material has no normal map.
		arrays[Mesh.ARRAY_TANGENT] = null
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_tv.screen_mesh().mesh = mesh
	for model: Node3D in levels:
		var glass := model.find_child("Screen", true, false) as Node3D
		if glass != null:
			glass.hide()


func _part(part_name: String) -> Node3D:
	return levels[0].find_child(part_name, true, false) as Node3D if not levels.is_empty() else null


## Take a moving part's pivot (and the part on it) out of LOD0 onto the shell, where it
## stays drawn whichever level shows, and hide the far levels' copies.
func _lift(pivot_name: String) -> void:
	var pivot := _part(pivot_name)
	if pivot == null:
		push_warning("[TV] %s: no %s on the %s" % [_monitor_name(), pivot_name, "stand-in" if _stand_in else "model"])
		return
	pivot.reparent(self, true)
	for i in range(1, levels.size()):
		var copy := levels[i].find_child(pivot_name, true, false) as Node3D
		if copy != null:
			copy.hide()


## A socket's pose in the set's frame on the model's anchor `anchor_name` (the plug goes
## in along GLB +Z, from behind): turned half round about Y so the zone's +Z points out
## of the back and its +Y stays up, and stood `proud` off the anchor.
func _port_pose(anchor_name: String, proud: float) -> Transform3D:
	var anchor := _part(anchor_name)
	if anchor == null or _tv == null:
		push_warning("[TV] %s: no %s to seat a socket on" % [_monitor_name(), anchor_name])
		return Transform3D()
	var pose := _tv.global_transform.affine_inverse() * anchor.global_transform
	pose.basis = pose.basis.orthonormalized() * Basis(Vector3.UP, PI)
	pose.origin += pose.basis.z * proud
	return pose


## A phono group's unused jack (the game's groups always build three): inside the
## cabinet behind the first, switched off in _finish_fit.
func _tucked(pose: Transform3D) -> Transform3D:
	return Transform3D(pose.basis, pose.origin - pose.basis.z * 0.05)


## The jacks a subclass tucked away: switched off and hidden once the set has built them.
func _tucked_jacks() -> Array:
	return []


func _finish_fit() -> void:
	if _tv == null:
		return
	_fit_collision()
	var collar := _tv.get_node_or_null("TubeCollar") as Node3D
	if collar != null:
		collar.hide()
	for node: Node in _tv.get_children():
		var port := node as RcaPort
		if port != null and not _stand_in:
			port.show_jack = false
	for node_name: String in _tucked_jacks():
		var tucked := _tv.get_node_or_null(node_name) as RcaPort
		if tucked != null:
			tucked.enabled = false
			tucked.collision_layer = 0
			tucked.hide()
	for node: Node in _tv.get_children():
		if node is VRButton:
			(node as VRButton).set_active(false)
			(node as Node3D).position = Vector3(0, -10000, 0)
	_build_power(_power_travel())
	_build_door(_door_open_deg())
	_build_controls()
	_reach_knobs(_knobs_open)
	var slide := sliders.get(_input_slide()) as VRSlider
	if slide != null:
		slide.value_changed.connect(_on_input_slide)
		_sync_input_slide()
	print("[TV] %s: controls built: POWER, %s, %d knob(s), %d slide(s)" % [_monitor_name(),
		"the door" if door_hinge != null else "no door", knobs.size(), sliders.size()])


func _fit_collision() -> void:
	var boxes := _boxes_mm()
	if boxes.is_empty():
		return
	var offset := Vector3(0, -_height_mm() * 0.5, 0)
	for path: String in ["CollisionShape3D", "PointerArea/CollisionShape3D"]:
		var original := _tv.get_node_or_null(path) as CollisionShape3D
		if original == null:
			push_warning("[TV] %s: the set has no %s to fit" % [_monitor_name(), path])
			continue
		for i in boxes.size():
			var lo: Vector3 = (boxes[i] as Array)[0]
			var hi: Vector3 = (boxes[i] as Array)[1]
			var shape := BoxShape3D.new()
			shape.size = (hi - lo) * MM
			var col := original
			if i > 0:
				col = CollisionShape3D.new()
				col.name = "CabinetCollision%d" % i
				original.get_parent().add_child(col)
			col.shape = shape
			col.transform = Transform3D(Basis(), ((lo + hi) * 0.5 + offset) * MM)
	print("[TV] %s: the cabinet is %d boxes, clear of the front well and the jacks" % [_monitor_name(), boxes.size()])


## POWER, push-on/push-off: the set's own power, latched in while the set is switched on.
## The part's origin is its face and it goes in along -Z by `travel`.
func _build_power(travel := 0.002) -> void:
	var pivot := get_node_or_null("PowerButtonPivot") as Node3D
	var source := (pivot.get_node_or_null("PowerButton") if pivot != null else _part("PowerButton")) as MeshInstance3D
	if source == null:
		push_warning("[TV] %s: no PowerButton; POWER is the set's menu only" % _monitor_name())
		return
	var button := VRButton.new()
	button.name = "PowerButtonControl"
	button.transform = global_transform.affine_inverse() * source.global_transform
	button.contact_margin = 0.003
	button.depress_depth = travel
	button.depress_axis = Vector3(0, 0, -1)
	var cap := MeshInstance3D.new()
	cap.name = "ButtonMesh"
	cap.mesh = source.mesh
	button.add_child(cap)
	var bounds := cap.mesh.get_aabb()
	button.trigger_radius = bounds.end.z + 0.006
	var shape := BoxShape3D.new()
	shape.size = bounds.size + Vector3.ONE * 0.003
	var collider := CollisionShape3D.new()
	collider.name = "CollisionShape3D"
	collider.shape = shape
	collider.position = bounds.get_center()
	button.add_child(collider)
	add_child(button)
	button.set_button_mesh(cap)
	cap.show()
	button.button_pressed.connect(func() -> void:
		print("[TV] %s: POWER pressed, the set goes %s" % [_monitor_name(), "off" if _tv.is_switched_on() else "on"])
		_tv.set_power(not _tv.is_switched_on()))
	power_button = button
	source.hide()
	for i in range(1, levels.size()):
		var drawn := levels[i].find_child("PowerButton", true, false) as Node3D
		if drawn != null:
			drawn.hide()


## The control door: a hinge taken anywhere on its face, turning its pivot's X between
## `closed_deg` and `open_deg`.
func _build_door(open_deg := 90.0) -> void:
	if _door == null:
		return
	var leaf := _door.get_node_or_null("ControlDoor") as MeshInstance3D
	if leaf == null:
		push_warning("[TV] %s: no ControlDoor on its pivot" % _monitor_name())
		return
	var plastic := leaf.transform * leaf.get_aabb()
	var hinge := VRHinge.new()
	hinge.name = "ControlDoorHinge"
	hinge.target = _door
	hinge.min_deg = minf(0.0, open_deg)
	hinge.max_deg = maxf(0.0, open_deg)
	hinge.box_engages = true
	hinge.collision_layer = POINTABLE
	hinge.state_log_name = "%s control door" % _monitor_name()
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(plastic.size.x, plastic.size.y, plastic.size.z + 0.004)
	col.shape = box
	hinge.add_child(col)
	_door.add_child(hinge)
	hinge.position = plastic.get_center() + Vector3(0, 0, 0.002)
	hinge.place_hint(Vector3(0.0, 0.0, 0.012))
	door_hinge = hinge


## A knob on `pivot_name`, turning its `turner` about the turner's Z. `rim`: a thumbwheel
## dragged along the sliver of rim that shows (the 1080's); else a knob twisted.
func _knob(pivot_name: String, turner: Node3D, rim: bool, reach_at: Vector3) -> VRKnob:
	var part := pivot_name.trim_suffix("Pivot")
	var knob := VRKnob.new()
	knob.name = part + "Control"
	knob.target = turner
	knob.rim_drag = rim
	knob.rim_travel = 0.04
	knob.deg_at_zero = 135.0
	knob.deg_at_one = -135.0
	knob.engage_radius = 0.008 if rim else 0.012
	knob.icon_size = 0.012
	knob.value = 0.5
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(0.012, 0.012, 0.010)
	col.shape = box
	knob.add_child(col)
	add_child(knob)
	knob.position = reach_at
	knob.collision_layer = POINTABLE
	knobs[part] = knob
	return knob


## A knob in the right side, turning about X. A VRKnob turns its target about Z: the target is an
## axle with its Z out of the side, `pivot_name` riding on it. `size`: the hand's box.
func _side_knob(pivot_name: String, size: Vector3) -> VRKnob:
	var pivot := get_node_or_null(pivot_name) as Node3D
	if pivot == null:
		return null
	var axle := Node3D.new()
	axle.name = pivot_name.trim_suffix("Pivot") + "Axle"
	add_child(axle)
	axle.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), pivot.position)
	var turner := Node3D.new()
	turner.name = "Turner"
	axle.add_child(turner)
	pivot.reparent(turner, true)
	var knob := _knob(pivot_name, turner, false, axle.position)
	knob.transform = axle.transform
	knob.follow_roll = true
	((knob.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D).size = size
	return knob


## VOLUME and BRIGHT(NESS): the set's volume and the options panel's brightness.
func _wire_knobs(volume_part: String, bright_part: String) -> void:
	_volume_part = volume_part
	var volume := knobs.get(volume_part) as VRKnob
	if volume != null:
		_volume_seen = _tv.audio().volume()
		volume.set_value_no_signal(_volume_seen)
		volume.value_changed.connect(_turn_volume)
	var bright := knobs.get(bright_part) as VRKnob
	if bright != null:
		_bright_seen = float(_tv.get_crt_params().get("crt_brightness", 1.0))
		bright.set_value_no_signal(clampf(_bright_seen - BRIGHT_LOW, 0.0, 1.0))
		bright.value_changed.connect(_turn_bright)


func _turn_volume(value: float) -> void:
	var want := snappedf(value, 0.05)
	for i in 21:
		var now := _tv.audio().volume()
		if absf(now - want) < 0.025:
			break
		if want > now:
			_tv.remote_volume_up()
		else:
			_tv.remote_volume_down()
	_volume_seen = _tv.audio().volume()


func _turn_bright(value: float) -> void:
	_bright_seen = BRIGHT_LOW + value
	_tv.set_crt_param("crt_brightness", _bright_seen)


## A slide on `pivot_name`'s part, `throw` along `axis` (the shell's frame), `steps`
## positions (value 0 where it is drawn).
func _slider(pivot_name: String, axis: Vector3, throw: float, steps: int) -> VRSlider:
	var part := pivot_name.trim_suffix("Pivot")
	var pivot := get_node_or_null(pivot_name) as Node3D
	var lever := (pivot.get_node_or_null(part) if pivot != null else null) as MeshInstance3D
	if lever == null:
		push_warning("[TV] %s: no %s/%s; that slide is not built" % [_monitor_name(), pivot_name, part])
		return null
	var slider := VRSlider.new()
	slider.name = part + "Control"
	slider.axis_local = axis
	slider.travel = throw
	slider.steps = steps
	slider.value = 0.0
	slider.collision_layer = POINTABLE
	slider.engage_radius = 0.010
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var across := Vector3.ONE * 0.008 + axis.abs() * throw
	box.size = across.max(Vector3(0.006, 0.006, 0.006)) + Vector3(0, 0, 0.002)
	col.shape = box
	slider.add_child(col)
	add_child(slider)
	# Its middle is half way along the throw: value 0 is where the lever is drawn.
	slider.global_position = lever.global_transform * lever.get_aabb().get_center() \
		+ global_basis * axis * throw * 0.5
	slider.set_knob_mesh(lever)
	slider.set_value_no_signal(0.0)
	sliders[part] = slider
	return slider


## The INPUT slide moved: the set shows that input.
func _on_input_slide(value: float) -> void:
	var source := _source_for_slide(value)
	if source < 0:
		print("[TV] %s: %s at %.2f picks no input" % [_monitor_name(), _input_slide(), value])
		return
	print("[TV] %s: %s at %.2f -> %s" % [_monitor_name(), _input_slide(), value, TvInputKinds.osd_name(source)])
	_source_seen = source
	_tv.set_source(source as RetroTV.Source)


## The set's source moved (its menu, the remote, a restore, a peer): the slide follows.
func _sync_input_slide() -> void:
	var slide := sliders.get(_input_slide()) as VRSlider
	if slide == null or _tv == null:
		return
	var source := int(_tv.current_source)
	if source == _source_seen:
		return
	_source_seen = source
	var want := _slide_for_source(source)
	if want >= 0.0 and not is_equal_approx(slide.value, want):
		slide.set_value_no_signal(want)
	_follow_source(source)


## The knobs and the slides behind the door answer a hand only with it open.
func _reach_knobs(open: bool) -> void:
	_knobs_open = open
	var controls: Array = knobs.values()
	for part: String in _behind_door():
		if sliders.has(part):
			controls.append(sliders[part])
	for control: Node in controls:
		control.process_mode = Node.PROCESS_MODE_INHERIT if open else Node.PROCESS_MODE_DISABLED
		(control as CollisionObject3D).collision_layer = POINTABLE if open else 0


func _door_open() -> bool:
	return _door != null and absf(_door.rotation_degrees.x) > _door_reach_deg()


## For tests and probes: the door all the way open, or shut.
func set_door_open(open: bool) -> void:
	if door_hinge == null:
		return
	door_hinge.set_rotation_deg_no_signal(door_hinge.min_deg + door_hinge.max_deg if open else 0.0)
	_reach_knobs(_door_open())


func is_stand_in() -> bool:
	return _stand_in


func set_lod(level: int) -> void:
	current_lod = clampi(level, 0, levels.size() - 1)
	for i in levels.size():
		levels[i].visible = i == current_lod


func _process(delta: float) -> void:
	if levels.size() > 1:
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			var distance := global_position.distance_to(camera.global_position)
			var next := current_lod
			var thresholds := [2.0, 5.0]
			while next < levels.size() - 1 and distance > float(thresholds[next]) + 0.25:
				next += 1
			while next > 0 and distance < float(thresholds[next - 1]) - 0.25:
				next -= 1
			if next != current_lod:
				set_lod(next)
	if _tv == null:
		return
	if power_button != null:
		power_button.set_latched_pressed(_tv.is_switched_on())
	var lit := _tv.is_on()
	if lit != _lamp_lit:
		_lamp_lit = lit
		var holders: Array[Node3D] = levels.duplicate()
		holders.append(self)
		for holder: Node3D in holders:
			for lamp: Node in holder.find_children("PowerLamp", "MeshInstance3D", true, false):
				(lamp as MeshInstance3D).material_override = _lit_lamp if lit else null
	var open := _door_open() if _door != null else true
	if open != _knobs_open:
		_reach_knobs(open)
	_sync_clock += delta
	if _sync_clock < SYNC_SECONDS:
		return
	_sync_clock = 0.0
	_sync_input_slide()
	var volume_knob := knobs.get(_volume_part) as VRKnob
	var volume := _tv.audio().volume()
	if volume_knob != null and not is_equal_approx(volume, _volume_seen):
		_volume_seen = volume
		volume_knob.set_value_no_signal(volume)


# ── stand-in helpers ─────────────────────────────────────────────────────────

static func mat(col: Color, rough := 0.55, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


## A box from `lo` to `hi` (mm, the parent's frame), named.
static func box(parent: Node3D, part: String, lo: Vector3, hi: Vector3, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part
	var mesh := BoxMesh.new()
	mesh.size = (hi - lo).abs() * MM
	mesh.material = material
	mi.mesh = mesh
	mi.position = (lo + hi) * 0.5 * MM
	parent.add_child(mi)
	return mi


## A cylinder of radius `r` (mm) centred at `at` (mm), its axis along `axis` (X, Y or Z),
## `length` mm long.
static func cylinder(parent: Node3D, part: String, at: Vector3, r: float, length: float, axis: Vector3,
		material: Material, sides := 20) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part
	var mesh := CylinderMesh.new()
	mesh.top_radius = r * MM
	mesh.bottom_radius = r * MM
	mesh.height = length * MM
	mesh.radial_segments = sides
	mesh.rings = 1
	mesh.material = material
	mi.mesh = mesh
	var basis := Basis()
	if axis.is_equal_approx(Vector3.RIGHT):
		basis = Basis(Vector3.BACK, PI * 0.5)
	elif axis.is_equal_approx(Vector3.BACK):
		basis = Basis(Vector3.RIGHT, PI * 0.5)
	mi.transform = Transform3D(basis, at * MM)
	parent.add_child(mi)
	return mi


## An empty at `at` (mm) named `part`.
static func empty(parent: Node3D, part: String, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = part
	n.position = at * MM
	parent.add_child(n)
	return n


## A male D-sub's mouth at `mouth` (mm, its rim; the plug comes in along +Z from behind
## a back panel whose face is `panel_z`): its flange, its shell and the dark insert.
static func dsub_male(parent: Node3D, part: String, mouth: Vector3, d_w: float, flange_w: float, panel_z: float,
		metal: Material, dark: Material) -> void:
	box(parent, part + "Flange", Vector3(mouth.x - flange_w * 0.5, mouth.y - 6.25, panel_z - 0.8),
		Vector3(mouth.x + flange_w * 0.5, mouth.y + 6.25, panel_z), metal)
	box(parent, part + "Shell", Vector3(mouth.x - d_w * 0.5, mouth.y - 4.25, mouth.z),
		Vector3(mouth.x + d_w * 0.5, mouth.y + 4.25, panel_z - 0.8), metal)
	box(parent, part + "Insert", Vector3(mouth.x - d_w * 0.5 + 0.7, mouth.y - 3.5, mouth.z + 0.1),
		Vector3(mouth.x + d_w * 0.5 - 0.7, mouth.y + 3.5, mouth.z + 1.6), dark)
