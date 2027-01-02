## LoopyController -- the Casio Loopy's gamepad (XN-100), a stand-in at the sizes of RetroXR-models
## casio/loopy/controller (docs/dev/loopy.md).
##
## Gloopy reads A on RetroPad B, B on A, C on Y, D on X, L and R on L and R, START on START.
##
## Its frame is the GLB's: the face toward +Z, the cord out of +Y; the scene lays Model flat. A mod's
## model goes in as Model before this is ready, with the GLB's own part names.
class_name LoopyController
extends AnimatedController

const MM := 0.001
const CORD := Color8(26, 26, 28)
const TILT_DEG := 6.0
## [part, bit, press mm, way].
const BUTTONS := [
	["Button_A", ControllerBindings.JOYPAD_B, 1.2, Vector3.FORWARD], ["Button_B", ControllerBindings.JOYPAD_A, 1.2, Vector3.FORWARD],
	["Button_C", ControllerBindings.JOYPAD_Y, 1.2, Vector3.FORWARD], ["Button_D", ControllerBindings.JOYPAD_X, 1.2, Vector3.FORWARD],
	["Button_Start", ControllerBindings.JOYPAD_START, 1.2, Vector3.FORWARD],
	["Shoulder_L", ControllerBindings.JOYPAD_L, 0.8, Vector3(0.138, -0.990, 0.0)], ["Shoulder_R", ControllerBindings.JOYPAD_R, 0.8, Vector3(-0.134, -0.991, 0.0)],
]


func _ready() -> void:
	var model := get_node_or_null("Model") as Node3D
	if model != null and model.get_child_count() == 0:
		var body := LoopyBody.make(LoopyBody.PAD)
		model.add_child(body)
		for row: Array in BUTTONS.slice(0, 4):
			var cap := body.find_child(row[0], true, false) as Node3D
			StandInSolids.words(cap, str(row[0]).right(1), Vector3(0.0, 0.0, 0.1), 4.0, Color8(236, 236, 240), Basis.IDENTITY)
	super._ready()


func _cache_meshes() -> void:
	_anim.buttons.clear()
	for row: Array in BUTTONS:
		var cap := find_child(row[0], true, false) as MeshInstance3D
		if cap == null:
			push_warning("[LoopyController] control mesh not found: %s" % row[0])
			continue
		_anim.buttons.append({"node": cap, "rest": cap.transform, "bit": row[1], "depth": float(row[2]) * MM, "dir": row[3]})
	var pad := find_child("DPad", true, false) as Node3D
	if pad == null:
		push_warning("[LoopyController] control not found: DPad")
		return
	ControlAnimator.stand_up(pad)
	_anim.dpad = {"node": pad, "rest": pad.transform, "pivot": pad.position}


func _dpad_tilt_deg() -> float:
	return TILT_DEG


## UP is the edge toward the cord, at -Z once stood up (ControlAnimator.stand_up).
func _dpad_pitch_sign() -> float:
	return -1.0


func _add_cable_to_scene() -> void:
	super()
	if plug_mesh_path.is_empty() and _cable_plug != null:
		_cable_plug.set_plug_shape(plug()["mesh"], plug()["exit"])
		_cable_rope.end_anchor_offset = _cable_plug.cable_anchor
	_cable_rope.rope_color = CORD


static var _plug: Dictionary = {}


## The CONTROL port's plug, the mouse's too: a flat metal shell with 16 contacts inside, its grip plain.
static func plug() -> Dictionary:
	if _plug.is_empty():
		var draw := func(s: ConnectorShapes.Sink) -> Dictionary:
			var shell := ConnectorShapes.rrect(22.0, 4.8, 0.8, 2)
			var bore := ConnectorShapes.rrect(21.0, 3.8, 0.5, 2)
			ConnectorShapes.walls(s, "metal", shell, 0.0, 7.0)
			ConnectorShapes.band(s, "metal", shell, bore, 7.0)
			ConnectorShapes.face(s, "cavity", bore, 6.8)
			ConnectorShapes.slab(s, "body", ConnectorShapes.rrect(29.0, 11.0, 2.0, 3), -26.0, 0.0, false)
			ConnectorShapes.post(s, "body", Vector2.ZERO, 3.6, -26.0, -38.0, 10, 2.6)
			return {"exit": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -37.5) * MM), "size": Vector3(29.0, 11.0, 45.0) * MM}
		_plug = ConnectorShapes.mesh_of(draw, {"body": Color8(34, 34, 37), "metal": Color8(196, 194, 186)})
	return _plug
