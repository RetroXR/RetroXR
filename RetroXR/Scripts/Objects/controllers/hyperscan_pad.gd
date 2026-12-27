## HyperscanPad -- the HyperScan's controller (mattel/hyperscan/controller, 138.4 x 54.6 x 103.3 mm).
##
## HyperScanEmu reads the four color buttons as B red, A green, Y yellow and X blue, the shoulders as L
## and R, the triggers as L2 and R2, and the stick as the left one. L3 is never sent: on the first port it
## is the core's virtual card switch and the real stick does not click; R3 is nothing on it either.
##
## The model's frame: Y up from the table, the player toward +Z, the cord out of -Z. A mod's model goes
## in as Model before this is ready, with the GLB's own part names.
class_name HyperscanPad
extends AnimatedController

const MM := 0.001
const TILT_DEG := 18.0
const CORD := Color8(24, 24, 26)
const UNREAL := (1 << ControllerBindings.JOYPAD_L3) | (1 << ControllerBindings.JOYPAD_R3)
## [part, bit, press mm, way].
const BUTTONS := [
	["ButtonR", ControllerBindings.JOYPAD_B, 1.6, Vector3.DOWN], ["ButtonG", ControllerBindings.JOYPAD_A, 1.6, Vector3.DOWN],
	["ButtonY", ControllerBindings.JOYPAD_Y, 1.6, Vector3.DOWN], ["ButtonB", ControllerBindings.JOYPAD_X, 1.6, Vector3.DOWN],
	["ButtonStart", ControllerBindings.JOYPAD_START, 1.2, Vector3.DOWN], ["ButtonSelect", ControllerBindings.JOYPAD_SELECT, 1.2, Vector3.DOWN],
	["ShoulderL", ControllerBindings.JOYPAD_L, 0.3, Vector3.BACK], ["ShoulderR", ControllerBindings.JOYPAD_R, 0.3, Vector3.BACK],
	# The triggers swing 5 degrees at their roots: about this far at the finger.
	["TriggerL", ControllerBindings.JOYPAD_L2, 1.0, Vector3.BACK], ["TriggerR", ControllerBindings.JOYPAD_R2, 1.0, Vector3.BACK],
]

static var _plug: Dictionary = {}


func _ready() -> void:
	_build_shell()
	super._ready()


func _cache_meshes() -> void:
	_anim.buttons.clear()
	for row: Array in BUTTONS:
		var cap := _find_mesh(row[0])
		if cap == null:
			push_warning("[HyperscanPad] control mesh not found: %s" % row[0])
			continue
		_anim.buttons.append({"node": cap, "rest": cap.transform, "bit": row[1], "depth": float(row[2]) * MM, "dir": row[3]})
	_anim.stick_tilt_deg = TILT_DEG
	var stick := find_child("StickPivot", true, false) as Node3D
	if stick == null:
		push_warning("[HyperscanPad] control not found: StickPivot")
		return
	_anim.stick_l = {"node": stick, "rest": stick.transform, "pivot": stick.position}


func _send_joypad(btn: int, alx: int, aly: int, arx: int, ary: int) -> void:
	super._send_joypad(btn & ~UNREAL, alx, aly, arx, ary)


func _deliver_joypad(pad: Dictionary) -> void:
	# A poked cap joined after _send_joypad's own mask.
	pad["btn"] = int(pad["btn"]) & ~UNREAL
	super._deliver_joypad(pad)


func _add_cable_to_scene() -> void:
	super()
	if plug_mesh_path.is_empty() and _cable_plug != null:
		_cable_plug.set_plug_shape(plug()["mesh"], plug()["exit"])
		_cable_rope.end_anchor_offset = _cable_plug.cable_anchor
	_cable_rope.rope_color = CORD


## The 6-pin mini-DIN on its lead, its body translucent red on the real one.
static func plug() -> Dictionary:
	if _plug.is_empty():
		var red := Color8(168, 8, 30)
		_plug = ConnectorShapes.mesh_of(func(s: ConnectorShapes.Sink) -> Dictionary:
			StandInSolids.mini_din_plug(s)
			ConnectorShapes.slab(s, "body", ConnectorShapes.rrect(13.8, 12.8, 3.0, 3), -24.0, 0.0, false)
			ConnectorShapes.post(s, "body", Vector2.ZERO, 4.6, -24.0, -43.5, 14, 3.2)
			return {"exit": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -42.8) * MM), "size": Vector3(13.8, 12.8, 49.8) * MM},
			{"body": red, "groove": red.darkened(0.4), "metal": Color8(200, 198, 192), "core": Color8(8, 8, 9)})
	return _plug


# ── the stand-in ─────────────────────────────────────────────────────────────

func _build_shell() -> void:
	var model := get_node_or_null("Model") as Node3D
	if model == null or model.get_child_count() > 0:
		return
	var black := StandInSolids.paint(Color8(40, 40, 42), 0.5)
	var silver := StandInSolids.paint(Color8(200, 202, 206), 0.4, 0.5)
	var red := StandInSolids.paint(Color8(170, 26, 38), 0.6)
	var clear_red := StandInSolids.paint(Color8(140, 15, 15), 0.5)
	var s := StandInSolids.new()
	s.box(silver, Vector3(-50.0, 16.0, -27.0), Vector3(50.0, 39.0, 13.0))
	s.box(black, Vector3(-12.5, 39.0, -29.5), Vector3(12.5, 47.6, -3.0))
	s.box(black, Vector3(-5.0, 25.0, -34.0), Vector3(5.0, 35.0, -26.0))
	for side: float in [-1.0, 1.0]:
		var x := 37.0 * side
		s.post(black, Vector3(x, 10.0, 0.0), Vector3.UP, 28.0, 17.0, 27.0, 28)
		s.post(black, Vector3(x, 38.0, 0.0), Vector3.UP, 7.6, 27.0, 23.5, 28)
		# The grip, down and out toward the player.
		s.post(black, Vector3(47.0 * side, 27.0, 14.0), Vector3(9.5 * side, -16.0, 44.0), 48.0, 15.0, 10.5, 18)
		s.post(black, Vector3(47.0 * side, 27.0, 14.0) + Vector3(9.5 * side, -16.0, 44.0).normalized() * 48.0, Vector3(9.5 * side, -16.0, 44.0), 6.0, 10.5, 5.0, 18)
	s.commit(model, "Body")

	var pivot := StandInSolids.empty(model, "StickPivot", Vector3(-37.2, 31.8, -0.3))
	var stick := StandInSolids.new()
	stick.post(StandInSolids.paint(Color8(24, 24, 26), 0.2), Vector3(0.0, 8.0, 0.0), Vector3.UP, 11.5, 7.0, 4.2)
	stick.post(black, Vector3(0.0, 18.0, 0.0), Vector3.UP, 2.4, 11.0, 14.8, 28)
	stick.post(red, Vector3(0.0, 20.4, 0.0), Vector3.UP, 2.4, 13.6, 12.6, 28)
	stick.commit(pivot, "Stick")
	for row: Array in [["ButtonR", 37.0, -10.6, Color8(212, 10, 26)], ["ButtonB", 47.4, 0.2, Color8(8, 96, 178)], ["ButtonY", 26.6, 0.2, Color8(250, 188, 14)], ["ButtonG", 37.0, 11.0, Color8(118, 194, 60)]]:
		var cap := StandInSolids.new()
		cap.post(StandInSolids.paint(row[3], 0.2), Vector3(0.0, -3.5, 0.0), Vector3.UP, 4.4, 4.5, 4.2, 16)
		var mesh := cap.commit(model, row[0], Vector3(row[1], 47.6, row[2]))
		StandInSolids.words(mesh, str(row[0]).right(1), Vector3(0.0, 1.0, 0.0), 4.0, Color8(240, 240, 238))
	for row: Array in [["ButtonStart", -21.3], ["ButtonSelect", -10.8]]:
		var cap := StandInSolids.new()
		cap.box(red, Vector3(-4.4, -3.0, -2.7), Vector3(4.4, 0.4, 2.7))
		cap.commit(model, row[0], Vector3(0.0, 49.8, row[1]))
	for side: Array in [["L", -1.0], ["R", 1.0]]:
		var bar := StandInSolids.new()
		bar.box(clear_red, Vector3(-19.0, -6.5, -2.4), Vector3(19.0, 6.5, 9.0))
		bar.commit(model, "Shoulder" + str(side[0]), Vector3(36.0 * float(side[1]), 30.2, -31.0))
		var trigger := StandInSolids.new()
		trigger.box(clear_red, Vector3(-4.5, -13.0, -7.0), Vector3(4.5, -2.0, 4.0))
		trigger.commit(model, "Trigger" + str(side[0]), Vector3(37.5 * float(side[1]), 16.2, -18.0))
	print("[HyperscanPad] %s built" % name)
