## DreamcastMaracas -- Samba de Amigo's maracas (HKT-9700): a bar on the floor and two maracas corded to it.
##
## Three bodies, all this class. The one the spawn menu makes is the BAR (the lead): it owns the cord, the plug and the
## port, and sends the one frame the core reads. It builds the two maracas beside it, captive: saved in its entry
## (maraca_poses), freed with it, each on a cord of its own that ends in the bar, its sensor box half way along.
##
## What flycast's Maracas take (libretro.cpp, MDT_MaracasController): the right one's shake is B, its button START, its
## place the right stick; the left one's shake A, its button X, its place the left stick; R and L say that one is lost.
## The real bar hears where each maraca is. Here that is measured from the player's head: X half a meter to a side, Y -1
## just over the head to +1 at the waist, facing the bar. The numbers are estimated, and no headset has tried them.
##
## A model: under `Model` of each by its `role` ("bar", "right", "left"), and the sensor box as a maraca's child
## `SensorBox`. The maracas lie along -Z, the button up.
class_name DreamcastMaracas
extends AnimatedController

const MODEL := "res://imported-assets/peripherals/console_controllers/%s.glb"
const MODELS := {"bar": "dc_maraca_bar", "right": "dc_maraca", "left": "dc_maraca"}
const SENSOR := "dc_maraca_sensor"
const MM := 0.001
## The bar without the bump behind it, whose sockets a cord has to reach.
const BAR_BOX := Vector3(0.668, 0.028, 0.068)
const BAR_MID := Vector3(0.0, 13.6, -0.5)
## The way out of the bump's sockets.
const SOCKET_OUT := Vector3(0.6, 0.0, -0.8)
## The maraca's middle, up its own axis, and where a fist closes on it, mm.
const MARACA_MID := 107.8
const FIST := 95.0
const MARACA_CORD := 2.5
const CORD := Color(0.31, 0.31, 0.39)
const MARACA_CORD_COLOR := Color(0.02, 0.02, 0.025)
## The maracas' places from the bar when the set spawns.
const LAID := {"right": Vector3(0.13, 0.04, 0.22), "left": Vector3(-0.13, 0.04, 0.22)}
const SHAKE_BIT := {"right": ControllerBindings.JOYPAD_B, "left": ControllerBindings.JOYPAD_A}
const BUTTON_BIT := {"right": ControllerBindings.JOYPAD_START, "left": ControllerBindings.JOYPAD_X}
const LOST_BIT := {"right": ControllerBindings.JOYPAD_R, "left": ControllerBindings.JOYPAD_L}
const READ := (1 << ControllerBindings.JOYPAD_B) | (1 << ControllerBindings.JOYPAD_A) \
	| (1 << ControllerBindings.JOYPAD_X) | (1 << ControllerBindings.JOYPAD_START)
## A swing past this many g closes the switch, once, for SHAKE_HOLD s; under SHAKE_OFF it can close again.
const SHAKE_ON := 1.6
const SHAKE_OFF := 0.8
const SHAKE_HOLD := 0.06
const SHAKE_GAP := 0.12
const REACH_X := 0.5
const HIGH := 0.1
const LOW := -0.7

## Set on a maraca before it enters the tree.
var role := "bar"
var device_names := PackedStringArray(["maracas"])
var no_vmu_slots := true
## What went to the core last, for the suite.
var last_sent := {}

var _stand_in := false
var _lead: DreamcastMaracas = null
var _maracas := {}          # role -> DreamcastMaracas
var _poses := {}
var _motion := MotionSampler.new()
var _armed := true
var _shake_left := 0.0
var _since_shake := 1.0
var _frame := {}            # a maraca's own part of what is sent
var _sensor: Node3D = null


static func models() -> Array:
	return [MODEL % "dc_maraca_bar", MODEL % "dc_maraca", MODEL % SENSOR]


func label() -> String:
	return "Maracas (HKT-9700)"


func is_bar() -> bool:
	return role == "bar"


func maraca(of_role: String) -> DreamcastMaracas:
	var m: Variant = _maracas.get(of_role)
	return m as DreamcastMaracas if is_instance_valid(m) else null


# ── Building ──────────────────────────────────────────────────────────────────

func _ready() -> void:
	systemid = "dreamcast"
	if not is_bar():
		captive = true
		cable_length = MARACA_CORD
	_build()
	super._ready()
	if is_bar():
		_build_maracas.call_deferred()


func _build() -> void:
	var model := get_node("Model") as Node3D
	_stand_in = model.get_child_count() == 0
	if _stand_in:
		model.add_child((load(MODEL % MODELS[role]) as PackedScene).instantiate())
	var shape := get_node("CollisionShape3D") as CollisionShape3D
	var aim := BoxShape3D.new()
	if is_bar():
		mass = 1.2
		model.position = -BAR_MID * MM
		var box := BoxShape3D.new()
		box.size = BAR_BOX
		shape.shape = box
		aim.size = BAR_BOX + Vector3.ONE * 0.006
		_hands_at(Vector3(BAR_BOX.x * 0.5 - 0.1, 0.0, 0.0))
	else:
		mass = 0.2
		angular_damp = 3.0
		model.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 0.0, MARACA_MID * MM))
		var head := CylinderShape3D.new()
		head.radius = 0.0455
		head.height = 0.075
		shape.shape = head
		shape.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.0, -0.0797))
		var rod := CylinderShape3D.new()
		rod.radius = 0.015
		rod.height = 0.155
		var handle := CollisionShape3D.new()
		handle.name = "Handle"
		handle.shape = rod
		handle.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.0, 0.037))
		add_child(handle)
		aim.size = Vector3(0.098, 0.098, 0.24)
		_hands_at(Vector3(0.0, 0.0, (MARACA_MID - FIST) * MM))
		_sensor = get_node_or_null("SensorBox") as Node3D
		if _sensor == null:
			_sensor = (load(MODEL % SENSOR) as PackedScene).instantiate() as Node3D
			_sensor.name = "SensorBox"
			add_child(_sensor)
		_sensor.top_level = true
		_sensor.visible = false
	(get_node("PointerArea/CollisionShape3D") as CollisionShape3D).shape = aim
	var cord := model.find_child("CordExit", true, false) as Node3D
	if cord != null:
		(get_node("CableAttachPoint") as Node3D).position = to_local_of(cord).origin


func _hands_at(right: Vector3) -> void:
	(get_node("HandRight") as Node3D).position = right
	(get_node("HandLeft") as Node3D).position = Vector3(-right.x, right.y, right.z)


## Where a node of the model stands on this body.
func to_local_of(node: Node3D) -> Transform3D:
	var out := Transform3D.IDENTITY
	while node != null and node != self:
		out = node.transform * out
		node = node.get_parent() as Node3D
	return out


func _cache_meshes() -> void:
	_anim.buttons.clear()
	if is_bar():
		return
	var part := get_node("Model").find_child("ButtonCPivot", true, false) as Node3D
	if part == null:
		push_warning("[DreamcastMaracas] ButtonCPivot not found")
		return
	if _stand_in:
		part.position.z += 0.001   # no well for it to go down
	_anim.buttons.append({"node": part, "rest": part.transform, "bit": BUTTON_BIT[role], "depth": 0.001, "dir": Vector3.FORWARD})


func _build_maracas() -> void:
	if not is_inside_tree() or not _maracas.is_empty():
		return
	for side: String in LAID:
		var m := (load(scene_file_path) as PackedScene).instantiate() as DreamcastMaracas
		m.role = side
		m._lead = self
		_maracas[side] = m
		get_parent().add_child(m)
		m.global_transform = global_transform.translated_local(LAID[side])
		m.add_collision_exception_with(self)
	_apply_poses()


func maraca_poses() -> Dictionary:
	var out := {}
	for side: String in LAID:
		var m := maraca(side)
		if m != null:
			var at := m.global_position
			var r := m.global_rotation_degrees
			out[side] = {"position": [at.x, at.y, at.z], "rotation": [r.x, r.y, r.z]}
	return out


func restore_maracas(poses: Dictionary) -> void:
	_poses = poses
	if not _maracas.is_empty():
		_apply_poses()


func _apply_poses() -> void:
	for side: String in _poses:
		var m := maraca(side)
		var row: Variant = _poses[side]
		if m == null or not row is Dictionary:
			continue
		var at: Array = (row as Dictionary).get("position", [])
		var r: Array = (row as Dictionary).get("rotation", [])
		if at.size() == 3:
			m.global_position = Vector3(at[0], at[1], at[2])
		if r.size() == 3:
			m.global_rotation_degrees = Vector3(r[0], r[1], r[2])
	_poses = {}


func _exit_tree() -> void:
	super._exit_tree()
	for m: Variant in _maracas.values():
		if is_instance_valid(m) and not (m as Node).is_queued_for_deletion():
			(m as Node).queue_free()


# ── Cords ─────────────────────────────────────────────────────────────────────

func _add_cable_to_scene() -> void:
	if is_bar():
		super._add_cable_to_scene()
		_cable_rope.rope_color = CORD
		if plug_mesh_path.is_empty():
			var shape := ConsoleMouse._own_plug([22.0, 11.5, 11.0])
			_cable_plug.set_plug_shape(shape["mesh"], shape["exit"])
			_cable_rope.end_anchor_offset = _cable_plug.cable_anchor
		return
	if not is_instance_valid(_lead) or not is_instance_valid(_cable_instance):
		return
	var port := _lead.get_node("Model").find_child("MaracaPort1" if role == "left" else "MaracaPort2", true, false) as Node3D
	# Its own plug goes before the cord enters the room, where it would hook itself up to hands.
	var own := _cable_instance.get_node_or_null("ControllerPlug")
	if own != null:
		_cable_instance.remove_child(own)
		own.free()
	get_tree().current_scene.add_child(_cable_instance)
	_cable_rope = _cable_instance.get_node("VerletRope") as VerletRope
	_cable_rope.start_node = _cable_attach_point
	_cable_rope.end_node = port if port != null else _lead
	_cable_rope.end_anchor_offset = Vector3.ZERO
	_cable_rope.start_exit_axis = Vector3.BACK
	_cable_rope.end_exit_axis = SOCKET_OUT
	_cable_rope.rope_color = MARACA_CORD_COLOR
	_resize_cable()
	_cable_rope._init_points()
	_max_rope_length = _cable_rope.segment_count * _cable_rope.segment_length


func _physics_process(delta: float) -> void:
	if is_bar():
		super._physics_process(delta)
		return
	# The head of it, which is what swings.
	_motion.sample(global_transform.translated_local(Vector3(0.0, 0.0, -0.08)), delta)
	_swing(((_motion.accel_world - Vector3.UP * MotionSampler.G) / MotionSampler.G).length(), delta)


## The sensor box rides the middle of its cord, which runs in at one end and out at the other.
func _ride_cord() -> void:
	if _sensor == null or not is_instance_valid(_cable_rope) or _cable_rope.point_count() < 4:
		return
	var mid := _cable_rope.point_count() / 2
	var a: Vector3 = _cable_rope.point_position(mid - 1)
	var b: Vector3 = _cable_rope.point_position(mid + 1)
	var along := a - b
	if along.length_squared() < 0.000001:
		return
	along = along.normalized()
	var up := Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT
	var turned := Basis.looking_at(-along, up)
	_sensor.global_transform = Transform3D(turned, (a + b) * 0.5 - turned * Vector3(0.0125, 0.009, 0.0))
	_sensor.visible = true


# ── What a maraca says ────────────────────────────────────────────────────────

func _held_by_hand() -> bool:
	return is_instance_valid(_holding_ctrl)


## One tick of the shake switch at `g`.
func _swing(g: float, delta: float) -> void:
	_shake_left = maxf(_shake_left - delta, 0.0)
	_since_shake += delta
	if g < SHAKE_OFF:
		_armed = true
	if g < SHAKE_ON or not _armed or _since_shake < SHAKE_GAP or not _held_by_hand():
		return
	_armed = false
	_since_shake = 0.0
	_shake_left = SHAKE_HOLD
	_holding_ctrl.trigger_haptic_pulse("haptic", 0.0, 0.35, 0.03, 0.0)


## Where a maraca is, as its stick: seen from `head`, facing `ahead` along the floor.
static func place_of(at: Vector3, head: Vector3, ahead: Vector3) -> Vector2:
	var right := ahead.cross(Vector3.UP).normalized()
	var d := at - head
	return Vector2(clampf(d.dot(right) / REACH_X, -1.0, 1.0), clampf(remap(d.y, HIGH, LOW, -1.0, 1.0), -1.0, 1.0))


func _place() -> Vector2:
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return Vector2.ZERO
	var ahead := _lead.global_position - eye.global_position if is_instance_valid(_lead) else Vector3.ZERO
	ahead.y = 0.0
	if ahead.length() < 0.5 or ahead.length() > 4.0:
		ahead = -eye.global_basis.z
		ahead.y = 0.0
	if ahead.length_squared() < 0.0001:
		return Vector2.ZERO
	return place_of(global_transform * Vector3(0.0, 0.0, -0.08), eye.global_position, ahead.normalized())


func _process(delta: float) -> void:
	if not is_bar():
		_frame = {}
	super._process(delta)
	if not is_bar():
		_ride_cord()


## A maraca in a hand is its shake (or the trigger), its button and its place. Anything else is a pad's map.
func _send_joypad(btn: int, alx: int, aly: int, arx: int, ary: int) -> void:
	if not is_bar() and _held_by_hand():
		btn = 0
		if _shake_left > 0.0 or _holding_ctrl.get_float("trigger") > 0.5:
			btn |= 1 << int(SHAKE_BIT[role])
		if maxf(_holding_ctrl.get_float("ax_button"), _holding_ctrl.get_float("by_button")) > 0.5:
			btn |= 1 << int(BUTTON_BIT[role])
		var at := _place() * ANALOG_SCALE
		alx = int(at.x) if role == "left" else 0
		aly = int(at.y) if role == "left" else 0
		arx = int(at.x) if role == "right" else 0
		ary = int(at.y) if role == "right" else 0
	else:
		if btn & (1 << ControllerBindings.JOYPAD_R2):
			btn |= 1 << ControllerBindings.JOYPAD_B
		if btn & (1 << ControllerBindings.JOYPAD_L2):
			btn |= 1 << ControllerBindings.JOYPAD_A
		btn &= READ
	if is_bar():
		for side: String in LAID:
			var m := maraca(side)
			if m == null:
				continue
			var f: Dictionary = m._frame
			if not f.is_empty():
				var both := DesktopPadService.merge({"btn": btn, "alx": alx, "aly": aly, "arx": arx, "ary": ary}, f)
				btn = both["btn"]; alx = both["alx"]; aly = both["aly"]; arx = both["arx"]; ary = both["ary"]
			var other := maraca("left" if side == "right" else "right")
			if other != null and other._held_by_hand() and not m._held_by_hand():
				btn |= 1 << int(LOST_BIT[side])
	super._send_joypad(btn, alx, aly, arx, ary)


func _deliver_joypad(pad: Dictionary) -> void:
	if not is_bar():
		_frame = pad
		return
	last_sent = pad
	super._deliver_joypad(pad)


func _has_input_target() -> bool:
	if is_bar():
		return super._has_input_target()
	return is_instance_valid(_lead) and _lead._has_input_target()


func _input_system() -> RetroSystem:
	if is_bar():
		return super._input_system()
	return _lead._input_system() if is_instance_valid(_lead) else null


func on_plugged_in(system: RetroSystem, port_index: int) -> void:
	super.on_plugged_in(system, port_index)
	for side: String in LAID:
		if maraca(side) != null:
			maraca(side).reload_bindings()


func on_unplugged() -> void:
	if _has_input_target():
		super._deliver_joypad({"btn": 0, "alx": 0, "aly": 0, "arx": 0, "ary": 0})
	super.on_unplugged()
	for side: String in LAID:
		if maraca(side) != null:
			maraca(side).reload_bindings()
