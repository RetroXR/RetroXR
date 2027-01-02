## VFlashController -- the V.Flash's gamepad, a stand-in at the sizes of RetroXR-models
## vtech/vflash/controller (docs/dev/vflash.md).
##
## FlashEm reads the stick as the direction pad alone, so a stick is sent as one; red, yellow, green and
## blue as A, B, X and Y; ENTER as START, HELP as L2, MENU as R2, EXIT as SELECT. A to D are keyboard keys
## 1 to 4. The real middle piece lifts out and turns over for a left-handed player: it stays put here.
##
## Its frame is the GLB's: the face toward +Z, the cord out of +Y; the scene lays Model flat. A mod's
## model goes in as Model before this is ready, with the GLB's own part names.
class_name VFlashController
extends AnimatedController

const MM := 0.001
const NAVY := Color8(34, 48, 109)
const TILT_DEG := 16.0
## Past this much of its travel the stick is a direction.
const STICK_ON := 0.4
## A bit from here up is one of KEYS.
const KEY_SHIFT := 16
## A, B, C and D: RETROK_1 to RETROK_4, on the first pad. The core has one keyboard.
const KEYS: Array[int] = [49, 50, 51, 52]
## [part, bit, press mm, way].
const BUTTONS := [
	["Button_Red", ControllerBindings.JOYPAD_A, 1.5, Vector3.FORWARD], ["Button_Yellow", ControllerBindings.JOYPAD_B, 1.5, Vector3.FORWARD],
	["Button_Green", ControllerBindings.JOYPAD_X, 1.5, Vector3.FORWARD], ["Button_Blue", ControllerBindings.JOYPAD_Y, 1.5, Vector3.FORWARD],
	["Button_Enter", ControllerBindings.JOYPAD_START, 1.0, Vector3.FORWARD], ["Key_Exit", ControllerBindings.JOYPAD_SELECT, 0.8, Vector3.FORWARD],
	["Key_Help", ControllerBindings.JOYPAD_L2, 0.8, Vector3.FORWARD], ["Key_Menu", ControllerBindings.JOYPAD_R2, 0.8, Vector3.FORWARD],
	["Shoulder_L", ControllerBindings.JOYPAD_L, 1.5, Vector3.DOWN], ["Shoulder_R", ControllerBindings.JOYPAD_R, 1.5, Vector3.DOWN],
	["Key_A", KEY_SHIFT, 0.8, Vector3.FORWARD], ["Key_B", KEY_SHIFT + 1, 0.8, Vector3.FORWARD],
	["Key_C", KEY_SHIFT + 2, 0.8, Vector3.FORWARD], ["Key_D", KEY_SHIFT + 3, 0.8, Vector3.FORWARD],
]

static var _plug: Dictionary = {}

## What the core was last handed, for the tests: the joypad frame and the A to D mask.
var last_sent: Dictionary = {}
var _keys := 0


func _ready() -> void:
	_build_shell()
	super._ready()


func _cache_meshes() -> void:
	_anim.buttons.clear()
	for row: Array in BUTTONS:
		var cap := find_child(row[0], true, false) as MeshInstance3D
		if cap == null:
			push_warning("[VFlashController] control mesh not found: %s" % row[0])
			continue
		_anim.buttons.append({"node": cap, "rest": cap.transform, "bit": row[1], "depth": float(row[2]) * MM, "dir": row[3]})
	var stick := find_child("Stick", true, false) as Node3D
	if stick == null:
		push_warning("[VFlashController] control not found: Stick")
		return
	ControlAnimator.stand_up(stick)
	_anim.dpad = {"node": stick, "rest": stick.transform, "pivot": stick.position, "axis": "left"}


func _dpad_tilt_deg() -> float:
	return TILT_DEG


## UP leans away from the player, -Z once stood up (ControlAnimator.stand_up).
func _dpad_pitch_sign() -> float:
	return -1.0


## The stick's directions as the direction pad's bits.
static func stick_bits(x: float, y: float) -> int:
	return (int(y < -STICK_ON) << ControllerBindings.JOYPAD_UP) | (int(y > STICK_ON) << ControllerBindings.JOYPAD_DOWN) \
		| (int(x < -STICK_ON) << ControllerBindings.JOYPAD_LEFT) | (int(x > STICK_ON) << ControllerBindings.JOYPAD_RIGHT)


func _deliver_joypad(pad: Dictionary) -> void:
	var btn := int(pad["btn"])
	_hold_keys(btn >> KEY_SHIFT)
	pad["btn"] = (btn & ((1 << KEY_SHIFT) - 1)) | stick_bits(float(pad["alx"]) / ANALOG_SCALE, float(pad["aly"]) / ANALOG_SCALE)
	last_sent = pad.duplicate()
	last_sent["keys"] = btn >> KEY_SHIFT
	super._deliver_joypad(pad)


func on_unplugged() -> void:
	_hold_keys(0)
	super.on_unplugged()


func _exit_tree() -> void:
	_hold_keys(0)
	super._exit_tree()


func _hold_keys(now: int) -> void:
	if now == _keys:
		return
	if is_instance_valid(_connected_system):
		for i in KEYS.size():
			if ((now ^ _keys) >> i) & 1:
				_connected_system._core_key(KEYS[i], ((now >> i) & 1) == 1)
	_keys = now


func _add_cable_to_scene() -> void:
	super()
	if plug_mesh_path.is_empty() and _cable_plug != null:
		_cable_plug.set_plug_shape(plug()["mesh"], plug()["exit"])
		_cable_rope.end_anchor_offset = _cable_plug.cable_anchor
	_cable_rope.rope_color = NAVY


## The plug, never photographed: what fills the socket, its lower corners round, in a plain grip.
static func plug() -> Dictionary:
	if _plug.is_empty():
		_plug = ConnectorShapes.mesh_of(func(s: ConnectorShapes.Sink) -> Dictionary:
			var skirt := ConnectorShapes.rrect(21.6, 8.6, 1.8, 3)
			var bore := ConnectorShapes.rrect(19.4, 6.4, 1.0, 3)
			ConnectorShapes.walls(s, "core", skirt, 0.0, 8.0)
			ConnectorShapes.band(s, "core", skirt, bore, 8.0)
			ConnectorShapes.face(s, "cavity", bore, 7.8)
			ConnectorShapes.slab(s, "body", ConnectorShapes.rrect(26.0, 12.5, 3.5, 4), -24.0, 0.0, false)
			ConnectorShapes.post(s, "body", Vector2.ZERO, 4.2, -24.0, -37.0, 12, 3.0)
			return {"exit": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -36.5) * MM), "size": Vector3(26.0, 12.5, 45.0) * MM},
			{"body": NAVY, "core": Color8(30, 30, 34)})
	return _plug


# ── the stand-in ─────────────────────────────────────────────────────────────

static func _outline() -> PackedVector2Array:
	var half: Array[Vector2] = [Vector2(22.0, -36.5), Vector2(48.0, -54.0), Vector2(53.0, -56.4), Vector2(59.0, -57.0), Vector2(68.0, -54.0), Vector2(79.0, -45.0), Vector2(84.0, -35.0), Vector2(85.7, -12.0),
		Vector2(85.7, 8.0), Vector2(83.5, 23.0), Vector2(76.0, 33.5), Vector2(64.0, 39.0), Vector2(46.0, 40.0), Vector2(30.0, 38.5), Vector2(15.0, 41.0), Vector2(0.0, 42.0)]
	var out := PackedVector2Array(half)
	for i in range(half.size() - 2, -1, -1):
		out.append(Vector2(-half[i].x, half[i].y))
	return out


func _build_shell() -> void:
	var model := get_node_or_null("Model") as Node3D
	if model == null or model.get_child_count() > 0:
		return
	var over := Transform3D(Basis(Vector3.LEFT, Vector3.UP, Vector3.FORWARD), Vector3.ZERO)
	var blue := StandInSolids.paint(Color8(86, 107, 196), 0.45)
	var silver := StandInSolids.paint(Color8(176, 177, 184), 0.35, 0.4)
	var amber := StandInSolids.paint(Color8(222, 118, 10), 0.35)
	var navy := StandInSolids.paint(NAVY, 0.35)
	var ink := Color8(40, 42, 52)
	var plan := _outline()
	var s := StandInSolids.new()
	s.slab(blue, plan, -30.0, -24.0, Transform3D.IDENTITY, Vector2(0.94, 0.92))
	s.slab(blue, plan, -24.0, -7.0)
	s.slab(blue, plan, 0.5, 7.0, over, Vector2(0.95, 0.93))
	s.slab(blue, PackedVector2Array([Vector2(-30.0, 38.0), Vector2(30.0, 38.0), Vector2(24.0, -12.0), Vector2(-24.0, -12.0)]), -35.5, -29.0)
	s.slab(silver, PackedVector2Array([Vector2(-50.0, 24.0), Vector2(-26.0, 27.5), Vector2(0.0, 28.6), Vector2(26.0, 27.5), Vector2(50.0, 24.0), Vector2(50.0, -24.0), Vector2(24.0, -28.0),
		Vector2(0.0, -29.0), Vector2(-24.0, -28.0), Vector2(-50.0, -24.0)]), -2.0, 0.6)
	s.post(navy, Vector3(0.0, 40.0, -19.0), Vector3.UP, 13.5, 3.4, 2.8, 12)
	for x: float in [-48.9, 48.9]:
		s.post(silver, Vector3(x, 0.0, -2.0), Vector3.BACK, 4.0, 29.0, 27.8, 36)
	s.commit(model, "Shell")

	var middle := StandInSolids.empty(model, "CenterPivot", Vector3(0.0, 0.0, 0.9))
	var c := StandInSolids.new()
	var flat := Transform3D.IDENTITY
	for x: float in [-48.9, 48.9]:
		var at := Vector2(x, 0.0)
		c.ring(amber, ConnectorShapes.circle(25.6, 36, at), ConnectorShapes.circle(20.0, 36, at), at, 0.0, 2.6, flat)
		c.post(silver, Vector3(x, 0.0, 0.0), Vector3.BACK, 3.4, 20.0, -1.0, 36)
	c.post(navy, Vector3(-48.9, 0.0, 3.4), Vector3.BACK, 0.2, 12.6, -1.0, 28)
	c.slab(silver, ConnectorShapes.rrect(54.0, 27.0, 5.0, 3), -0.4, 0.5)
	for i in 5:
		c.post(navy, Vector3(-19.0 + 9.5 * i, 0.0, 0.5), Vector3.BACK, 0.1, 0.8, -1.0, 8)
	c.commit(middle, "CenterPiece")
	var pivot := StandInSolids.empty(middle, "StickPivot", Vector3(-48.9, 0.0, 2.1))
	var stick := StandInSolids.new()
	stick.post(navy, Vector3(0.0, 0.0, 0.0), Vector3.BACK, 6.0, 11.0, 6.2, 24)
	stick.post(navy, Vector3(0.0, 0.0, 6.0), Vector3.BACK, 7.0, 6.2, 5.6)
	stick.post(navy, Vector3(0.0, 0.0, 12.0), Vector3.BACK, 2.2, 8.5, 12.1, 28)
	stick.post(navy, Vector3(0.0, 0.0, 14.2), Vector3.BACK, 3.3, 12.1, 10.6, 28)
	stick.commit(pivot, "Stick")
	for row: Array in [["Button_Yellow", 48.9, 11.6, Color8(206, 200, 24)], ["Button_Red", 37.3, 0.0, Color8(196, 14, 38)], ["Button_Green", 60.5, 0.0, Color8(14, 122, 62)], ["Button_Blue", 48.9, -11.6, Color8(18, 66, 182)]]:
		var cap := StandInSolids.new()
		cap.post(StandInSolids.paint(row[3], 0.2), Vector3(0.0, 0.0, -4.0), Vector3.BACK, 4.0, 5.2, 4.3, 18)
		cap.commit(StandInSolids.empty(middle, row[0] + "Pivot", Vector3(row[1], row[2], 7.1)), row[0])

	var enter := StandInSolids.new()
	var oval := PackedVector2Array()
	for i in 24:
		oval.append(Vector2(8.2 * cos(TAU * i / 24.0), 4.5 * sin(TAU * i / 24.0)))
	enter.slab(StandInSolids.paint(Color8(246, 158, 34), 0.3), oval, -3.0, 0.0)
	StandInSolids.words(enter.commit(StandInSolids.empty(model, "Button_EnterPivot", Vector3(-0.2, 22.9, 1.9)), "Button_Enter"), "ENTER", Vector3(0.0, -0.8, 0.1), 1.9, Color8(250, 250, 250), Basis.IDENTITY)
	for row: Array in [["Key_A", -19.2, -20.3], ["Key_B", -6.3, -22.0], ["Key_C", 6.7, -22.0], ["Key_D", 20.2, -20.1]]:
		var key := StandInSolids.new()
		key.slab(StandInSolids.paint(Color8(58, 52, 84), 0.25), ConnectorShapes.rrect(11.6, 5.0, 2.3, 3), -1.2, 0.0)
		StandInSolids.words(key.commit(StandInSolids.empty(model, row[0] + "Pivot", Vector3(row[1], row[2], 1.3)), row[0]), str(row[0]).right(1), Vector3(0.0, 0.0, 0.1), 2.6, Color8(220, 220, 232), Basis.IDENTITY)
	for row: Array in [["Key_Help", -20.6, 17.7], ["Key_Menu", 0.0, 16.0], ["Key_Exit", 20.5, 17.7]]:
		var key := StandInSolids.new()
		key.slab(silver, ConnectorShapes.rrect(row[2], 11.2, 1.5, 2), -7.0, 0.4)
		StandInSolids.words(key.commit(StandInSolids.empty(model, row[0] + "Pivot", Vector3(row[1], 36.4, 0.0)), row[0]), str(row[0]).trim_prefix("Key_").to_upper(), Vector3(0.0, -1.0, 0.5), 2.3, ink, Basis.IDENTITY)
	for side: Array in [["L", -1.0], ["R", 1.0]]:
		var bar := StandInSolids.new()
		bar.slab(StandInSolids.paint(Color8(178, 196, 224), 0.15), PackedVector2Array([Vector2(0.4 * float(side[1]), 11.0), Vector2(8.0 * float(side[1]), 11.9), Vector2(15.0 * float(side[1]), 8.0),
			Vector2(19.8 * float(side[1]), 1.0), Vector2(17.0 * float(side[1]), -10.0), Vector2(0.4 * float(side[1]), -10.0)]), -3.2, 3.2)
		bar.commit(StandInSolids.empty(model, "Shoulder_%sPivot" % side[0], Vector3(50.0 * float(side[1]), 32.0, -13.25)), "Shoulder_" + str(side[0]))
	StandInSolids.empty(model, "CordExit", Vector3(0.0, 53.5, -19.0))
	print("[VFlashController] %s built" % name)
