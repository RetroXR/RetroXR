## Arcadia2001Pad -- one of the Arcadia 2001's two keypads (emerson/arcadia-2001/controller, 72 x 51.3 x
## 155.25 mm), wired to the console: twelve keys, a red ACTION button in each side, and a disc with a
## stick screwed into it.
##
## AmiArcadia reads the D-pad (and the left stick) as the disc; B is key 1, A key 2, Y key 4, X key 5,
## R key 0, R2 Enter, R3 key 6 and L3 Clear; the right stick picks keys 1 to 9 but 5 by its direction, up
## for 8 and down for 2 as on a PC's number pad. The ACTION buttons are key 2, as they are wired. So keys 2, 3, 7, 8 and 9 press
## the right stick's way.
##
## The keys also take an overlay (SystemCard, arcadia_overlay). The model's frame: Y up from its back,
## the keys toward -Z and the disc toward the player, the cord out of -Z. A mod's model goes in as Model
## before this is ready, with the GLB's own part names.
class_name Arcadia2001Pad
extends AnimatedController

const MM := 0.001
const TILT_DEG := 6.0
const CORD := Color8(34, 32, 30)
const OVERLAY_GROUP := "arcadia_overlay"
## Where an overlay's middle lies, over the keys.
const OVERLAY_AT := Vector3(0.0, 15.05, -1.3)
## key -> [bit or -1, the right stick's direction].
const KEYS := {
	"1": [ControllerBindings.JOYPAD_B, Vector2.ZERO], "2": [-1, Vector2.DOWN], "3": [-1, Vector2(1.0, 1.0)],
	"4": [ControllerBindings.JOYPAD_Y, Vector2.ZERO], "5": [ControllerBindings.JOYPAD_X, Vector2.ZERO], "6": [ControllerBindings.JOYPAD_R3, Vector2.ZERO],
	"7": [-1, Vector2(-1.0, -1.0)], "8": [-1, Vector2.UP], "9": [-1, Vector2(1.0, -1.0)],
	"Clear": [ControllerBindings.JOYPAD_L3, Vector2.ZERO], "0": [ControllerBindings.JOYPAD_R, Vector2.ZERO], "Enter": [ControllerBindings.JOYPAD_R2, Vector2.ZERO],
}
const KEY_PRESS := 0.0004
const ACTION_PRESS := 0.0015

@export_enum("left", "right") var side := "left"


func _ready() -> void:
	_build_shell()
	super._ready()
	var model := get_node_or_null("Model") as Node3D
	if model != null:
		SystemCard.seat_on(self, "OverlaySeat", OVERLAY_GROUP, model.transform * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), OVERLAY_AT * MM))


func _cache_meshes() -> void:
	_anim.buttons.clear()
	for key: String in KEYS:
		var cap := _find_mesh("Key_" + key)
		if cap == null:
			push_warning("[Arcadia2001Pad] control mesh not found: Key_%s" % key)
			continue
		var row: Array = KEYS[key]
		var entry := {"node": cap, "rest": cap.transform, "bit": row[0], "depth": KEY_PRESS, "dir": Vector3.DOWN}
		var push: Vector2 = row[1]
		if push != Vector2.ZERO:
			# Eight ways: a full throw presses within its own 22.5 degrees either side (it presses past 0.5).
			entry["stick"] = "right"
			entry["stick_dir"] = push.normalized() * (0.5 / cos(PI / 8.0) + 0.001)
		_anim.buttons.append(entry)
	for row: Array in [["Button_Left", Vector3.RIGHT], ["Button_Right", Vector3.LEFT]]:
		var cap := _find_mesh(row[0])
		if cap == null:
			push_warning("[Arcadia2001Pad] control mesh not found: %s" % row[0])
			continue
		_anim.buttons.append({"node": cap, "rest": cap.transform, "bit": ControllerBindings.JOYPAD_A, "depth": ACTION_PRESS, "dir": row[1]})
	var disc := find_child("DiscPivot", true, false) as Node3D
	if disc == null:
		push_warning("[Arcadia2001Pad] control not found: DiscPivot")
		return
	_anim.dpad = {"node": disc, "rest": disc.transform, "pivot": disc.position, "axis": "left"}


func _dpad_tilt_deg() -> float:
	return TILT_DEG


## UP leans the disc toward the keys, to -Z.
func _dpad_pitch_sign() -> float:
	return -1.0


func _add_cable_to_scene() -> void:
	super()
	_cable_rope.rope_color = CORD


# ── the stand-in ─────────────────────────────────────────────────────────────

func _build_shell() -> void:
	var model := get_node_or_null("Model") as Node3D
	if model == null or model.get_child_count() > 0:
		return
	var brown := StandInSolids.paint(Color8(66, 60, 55), 0.5)
	var black := StandInSolids.paint(Color8(42, 38, 35), 0.3)
	var keypad := StandInSolids.paint(Color8(200, 195, 180), 0.45)
	var gold := StandInSolids.paint(Color8(196, 188, 158), 0.35, 0.7)
	var action := StandInSolids.paint(Color8(172, 8, 32), 0.35)
	var s := StandInSolids.new()
	s.box(brown, Vector3(-33.7, 0.0, -58.9), Vector3(33.7, 13.4, 96.3))
	s.box(brown, Vector3(-33.7, 13.4, 34.0), Vector3(33.7, 17.6, 96.3))
	s.box(brown, Vector3(-33.7, 13.4, -46.0), Vector3(-29.0, 17.0, 34.0))
	s.box(brown, Vector3(29.0, 13.4, -46.0), Vector3(33.7, 17.0, 34.0))
	s.box(brown, Vector3(-33.7, 13.4, -58.9), Vector3(33.7, 17.0, -46.0))
	s.box(StandInSolids.paint(Color8(182, 182, 175), 0.4), Vector3(-27.0, 17.0, -56.0), Vector3(27.0, 17.2, -49.0))
	s.box(keypad, Vector3(-29.0, 13.4, -46.0), Vector3(29.0, 13.9, 34.0))
	s.post(black, Vector3(0.0, 17.6, 65.9), Vector3.UP, 0.8, 23.5, 22.5, 28)
	s.commit(model, "Body")
	StandInSolids.words(model, "%s HAND CONTROLLER" % side.to_upper(), Vector3(0.0, 8.0, 96.4), 3.4, Color8(226, 226, 220), Basis.IDENTITY)
	var order := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "Clear", "0", "Enter"]
	for i in order.size():
		var cap := StandInSolids.new()
		cap.ring(black, ConnectorShapes.circle(6.0, 16), ConnectorShapes.circle(5.3, 16), Vector2.ZERO, 0.0, 0.1, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO))
		cap.post(keypad, Vector3(0.0, -0.7, 0.0), Vector3.UP, 0.72, 6.0, -1.0, 16)
		var mesh := cap.commit(model, "Key_" + str(order[i]), Vector3(-15.0 + 15.0 * (i % 3), 14.6, -22.56 + 15.04 * floorf(i / 3.0)))
		StandInSolids.words(mesh, str(order[i]).to_lower(), Vector3(0.0, 0.15, 0.0), 3.4 if str(order[i]).length() == 1 else 2.2, Color8(40, 36, 34))
	for row: Array in [["Button_Left", -1.0], ["Button_Right", 1.0]]:
		var cap := StandInSolids.new()
		cap.box(action, Vector3(-2.6, -4.2, -8.0), Vector3(2.6, 4.2, 8.0))
		cap.commit(model, row[0], Vector3(33.3 * float(row[1]), 8.425, -0.25))
	var disc := StandInSolids.empty(model, "DiscPivot", Vector3(0.0, 9.6, 65.9))
	var d := StandInSolids.new()
	d.post(gold, Vector3(0.0, 8.6, 0.0), Vector3.UP, 1.4, 19.7, 19.2, 28)
	d.post(black, Vector3(0.0, 10.0, 0.0), Vector3.UP, 1.7, 7.0, 5.5)
	d.commit(disc, "Disc")
	var stick := StandInSolids.empty(disc, "StickPivot", Vector3(0.0, 11.6, 0.0))
	var k := StandInSolids.new()
	k.post(gold, Vector3.ZERO, Vector3.UP, 24.0, 4.2, 5.2)
	k.post(black, Vector3(0.0, 24.0, 0.0), Vector3.UP, 6.1, 5.9, 5.2)
	k.commit(stick, "Stick")
	print("[Arcadia2001Pad] %s: the %s keypad built" % [name, side])
