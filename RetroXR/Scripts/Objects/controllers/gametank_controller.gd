## GameTankController -- Clydeware's GameTank pad, a primitive stand-in at the sizes of
## RetroXR-models clydeware/gametank/controller.
##
## The GameTank core reads A and B on RetroPad A and B, C on Y (and on X), START on START (the
## libretro docs' table for the GameTank). The S key is START.
##
## A mod's model goes in as Model before this is ready, with the GLB's own part names.
class_name GameTankController
extends AnimatedController

const CORD := Color8(50, 52, 57)
const TILT_DEG := 4.0
const PRESS := 0.0006
const BUTTONS := {"ButtonA": ControllerBindings.JOYPAD_A, "ButtonB": ControllerBindings.JOYPAD_B,
	"ButtonC": ControllerBindings.JOYPAD_Y, "ButtonS": ControllerBindings.JOYPAD_START}


func _ready() -> void:
	var model := get_node_or_null("Model") as Node3D
	if model != null and model.get_child_count() == 0:
		var body := GameTankBody.make(GameTankBody.PAD)
		model.add_child(body)
		_letter(body)
	super._ready()


func _cache_meshes() -> void:
	_anim.buttons.clear()
	for part: String in BUTTONS:
		var cap := find_child(part, true, false) as MeshInstance3D
		if cap == null:
			push_warning("[GameTankController] control mesh not found: %s" % part)
			continue
		_anim.buttons.append({"node": cap, "rest": cap.transform, "bit": BUTTONS[part], "depth": PRESS, "dir": Vector3.DOWN})
	var pad := find_child("DPad", true, false) as Node3D
	if pad == null:
		push_warning("[GameTankController] control not found: DPad")
		return
	_anim.dpad = {"node": pad, "rest": pad.transform, "pivot": pad.position}


func _dpad_tilt_deg() -> float:
	return TILT_DEG


## UP is the arm away from the player, at -Z.
func _dpad_pitch_sign() -> float:
	return -1.0


## Each cap's letter, on its top.
func _letter(body: Node3D) -> void:
	for part: String in BUTTONS:
		var cap := body.find_child(part, true, false) as Node3D
		if cap != null:
			SonyJs55._words(cap, "Letter", part.right(1), Vector3(0.0, 0.12, 0.0), 0.0055, Color8(214, 214, 210))


func _add_cable_to_scene() -> void:
	super()
	if plug_mesh_path.is_empty() and _cable_plug != null:
		_cable_plug.set_plug_shape(plug()["mesh"], plug()["exit"])
		_cable_rope.end_anchor_offset = _cable_plug.cable_anchor
	_cable_rope.rope_color = CORD


static var _plug: Dictionary = {}


## A molded DE-9, female, its gray hood drawing in to its relief.
static func plug() -> Dictionary:
	if _plug.is_empty():
		var draw := func(s: ConnectorShapes.Sink) -> Dictionary:
			return ConnectorShapes.dsub_plug(s, "E", false, {"molded": true, "nose": 6.0, "hood": "straight",
				"hood_size": [21.3, 17.0, 10.5, 28.0, 2.2], "ribs": [0, 0.0, 0.0, 0.0],
				"relief": [[3.8, 2.8, 18.0]], "exit_in": 0.0})
		_plug = ConnectorShapes.mesh_of(draw, {"body": Color8(58, 61, 66), "light": Color8(30, 30, 32)})
	return _plug
