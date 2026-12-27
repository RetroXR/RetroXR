## SuperACanController -- the Super A'Can's pad (Funtech UMCF-002), a primitive stand-in at the
## sizes of RetroXR-models funtech/super-acan/controller.
##
## V-Bear reads the four face buttons by where they are and not by their letters (the libretro
## docs' table for the Super A'Can): RetroPad B is the bottom one, A; A the right one, B;
## Y the left one, X; X the top one, Y. L, R, SELECT and START are their own.
##
## The TURBO switch is on the back. While it is ON a face button held down fires by itself. How
## fast the real one fires was never found: TURBO_HZ is a guess.
##
## A mod's model goes in as Model before this is ready, with the GLB's own part names.
class_name SuperACanController
extends AnimatedController

const MM := 0.001
const CORD := Color8(24, 24, 26)
const TILT_DEG := 5.0
const TURBO_HZ := 12.0
const TURBO_THROW := 3.8
const LEAN := deg_to_rad(22.5)
## [part, RetroPad bit, press in mm].
const BUTTONS := [
	["ButtonA", ControllerBindings.JOYPAD_B, 1.6], ["ButtonB", ControllerBindings.JOYPAD_A, 1.6],
	["ButtonX", ControllerBindings.JOYPAD_Y, 1.6], ["ButtonY", ControllerBindings.JOYPAD_X, 1.6],
	["Select", ControllerBindings.JOYPAD_SELECT, 1.2], ["Start", ControllerBindings.JOYPAD_START, 1.2],
	["ShoulderL", ControllerBindings.JOYPAD_L, 1.2], ["ShoulderR", ControllerBindings.JOYPAD_R, 1.2],
]
const FACE := (1 << ControllerBindings.JOYPAD_A) | (1 << ControllerBindings.JOYPAD_B) \
	| (1 << ControllerBindings.JOYPAD_X) | (1 << ControllerBindings.JOYPAD_Y)

var _turbo: VRSlider = null
var _turbo_clock := 0.0


func _ready() -> void:
	var model := get_node_or_null("Model") as Node3D
	if model != null and model.get_child_count() == 0:
		model.add_child(SuperACanBody.make(SuperACanBody.PAD))
	super._ready()
	_build_turbo()


func _cache_meshes() -> void:
	_anim.buttons.clear()
	for row: Array in BUTTONS:
		var cap := find_child(str(row[0]), true, false) as MeshInstance3D
		if cap == null:
			push_warning("[SuperACanController] control mesh not found: %s" % row[0])
			continue
		var way := Vector3.DOWN
		if row[0] == "ShoulderL":
			way = Vector3(sin(LEAN), 0.0, cos(LEAN))
		elif row[0] == "ShoulderR":
			way = Vector3(-sin(LEAN), 0.0, cos(LEAN))
		_anim.buttons.append({"node": cap, "rest": cap.transform, "bit": row[1], "depth": float(row[2]) * MM, "dir": way})
	var pad := find_child("DPad", true, false) as Node3D
	if pad == null:
		push_warning("[SuperACanController] control not found: DPad")
		return
	_anim.dpad = {"node": pad, "rest": pad.transform, "pivot": pad.position}


func _dpad_tilt_deg() -> float:
	return TILT_DEG


## UP is the arm away from the player, at -Z.
func _dpad_pitch_sign() -> float:
	return -1.0


# ── the turbo switch ─────────────────────────────────────────────────────────

func _build_turbo() -> void:
	var knob := find_child("TurboSwitch", true, false) as MeshInstance3D
	if knob == null:
		return
	var slider := VRSlider.new()
	slider.name = "Turbo"
	slider.axis_local = Vector3.LEFT
	slider.travel = TURBO_THROW * MM
	slider.steps = 2
	slider.value = 0.0
	slider.collision_layer = 1 | (1 << 20)
	slider.engage_radius = 0.014
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.010, 0.006, 0.008)
	col.shape = box
	slider.add_child(col)
	add_child(slider)
	var middle := knob.global_transform * knob.get_aabb().get_center()
	slider.position = to_local(middle) + Vector3.LEFT * TURBO_THROW * 0.5 * MM
	slider.set_knob_mesh(knob)
	slider.value_changed.connect(func(v: float) -> void: print("[SuperACanController] %s: turbo %s" % [name, "ON" if v > 0.5 else "OFF"]))
	_turbo = slider


func turbo_switch() -> VRSlider:
	return _turbo


func turbo_on() -> bool:
	return _turbo != null and _turbo.value > 0.5


## The face buttons held, let go for the second half of every beat.
static func fired(btn: int, clock: float) -> int:
	return btn if fmod(clock * TURBO_HZ, 1.0) < 0.5 else btn & ~FACE


func _process(delta: float) -> void:
	_turbo_clock += delta
	super._process(delta)


func _deliver_joypad(pad: Dictionary) -> void:
	if turbo_on():
		pad["btn"] = fired(int(pad["btn"]), _turbo_clock)
	super._deliver_joypad(pad)


# ── the plug ─────────────────────────────────────────────────────────────────

func _add_cable_to_scene() -> void:
	super()
	if plug_mesh_path.is_empty() and _cable_plug != null:
		_cable_plug.set_plug_shape(plug()["mesh"], plug()["exit"])
		_cable_rope.end_anchor_offset = _cable_plug.cable_anchor
	_cable_rope.rope_color = CORD


static var _plug: Dictionary = {}


## A molded DE-9, female: a slim black hood drawing in to its relief.
static func plug() -> Dictionary:
	if _plug.is_empty():
		var draw := func(s: ConnectorShapes.Sink) -> Dictionary:
			return ConnectorShapes.dsub_plug(s, "E", false, {"molded": true, "nose": 6.6, "hood": "straight",
				"hood_size": [20.4, 17.0, 9.6, 30.0, 2.0], "ribs": [0, 0.0, 0.0, 0.0],
				"relief": [[3.6, 2.7, 16.25]], "exit_in": 0.0})
		_plug = ConnectorShapes.mesh_of(draw, {"body": CORD, "light": Color8(34, 34, 36)})
	return _plug
