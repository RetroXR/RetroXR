## CdiPad -- the CD-i's wired controllers: the Touchpad (22ER9017), the Paddle (22ER9019) and the
## Gamepad (22ER9021), in primitives (CdiBody) at the sizes of RetroXR-models' philips/cd-i.
## CdiRemote is the two infrared ones.
##
## The CD-i has a pointer and two buttons and nothing else. Every direction control is the D-pad,
## button 1 is RetroPad B and button 2 RetroPad A, and a third button is both at once. SAME CDi
## declares no names for its inputs; B and A are how MAME's libretro cores read buttons 1 and 2, so
## this is unconfirmed against a running game. The disc keys (PLAY, STOP and the rest) go in under a
## finger and send nothing: the core has no such keys. The slide switches are drawn only.
##
## A mod's model goes in as `shell_path`, a GLB with CdiParts' node names, before _ready.
class_name CdiPad
extends AnimatedController

const MM := 0.001
const B := 1 << ControllerBindings.JOYPAD_B
const A := 1 << ControllerBindings.JOYPAD_A

## "press": {cap: [what it sends, its travel in mm]}; "keys": the caps that send nothing, "key_mm"
## their travel; "rocker": [the direction control, how far it leans].
const PADS := {
	"touchpad": {"press": {"Button1Top": [B, 1.2], "Button1Bottom": [B, 1.2], "Button2Right": [A, 1.2], "Button3Left": [B | A, 1.2]},
		"rocker": ["Disc", 8.0]},
	"paddle": {"press": {"Button1": [B, 1.0], "Button2": [A, 1.0]}, "rocker": ["Disc", 7.0],
		"keys": ["KeyPlay", "KeyPause", "KeyStop", "KeyTrackBack", "KeyTrackForward"], "key_mm": 0.8},
	"gamepad": {"press": {"Button1": [B, 1.2], "Button2": [A, 1.2], "Button3": [B | A, 1.2]}, "rocker": ["DPad", 7.0]},
	"commander": {"press": {"Button1": [B, 1.0], "Button1R": [B, 1.0], "Button2": [A, 1.0]}, "rocker": ["Disc", 7.0],
		"keys": ["KeyPlay", "KeyPause", "KeyStop", "KeyTrackBack", "KeyTrackForward", "KeyVolumeDown", "KeyVolumeUp", "KeyCdiTv"], "key_mm": 0.8},
	"thumbstick": {"press": {"Button1L": [B, 0.8], "Button1R": [B, 0.8], "Button2L": [A, 0.8], "Button2R": [A, 0.8]},
		"rocker": ["Thumbstick", 9.0],
		"keys": ["KeyPlay", "KeyPause", "KeyStop", "KeyTrackBack", "KeyTrackForward", "KeyVolumeDown", "KeyVolumeUp", "KeyTvCdi"], "key_mm": 0.8},
}

## Which of PADS this is.
@export var kind := "touchpad"
## A mod's model instead of the primitives.
@export var shell_path := ""

## The last frame it sent (the tests read it).
var last_sent: Dictionary = {}


func _ready() -> void:
	dress_model(get_node_or_null("Model") as Node3D, kind, shell_path)
	super._ready()


## Put the case under `holder`, unless a mod already has.
static func dress_model(holder: Node3D, which: String, path: String) -> void:
	if holder == null or holder.get_child_count() > 0:
		return
	var case := RetroSystemModelCdiPlayer.load_shell(path) if not path.is_empty() else CdiBody.raise(which)
	if case == null:
		push_warning("[CDi] no model for '%s' (%s)" % [which, path])
		return
	holder.add_child(case)


func _control(part_name: String) -> MeshInstance3D:
	var found := find_child(part_name, true, false) as MeshInstance3D
	if found == null:
		push_warning("[CDi] %s: no %s" % [kind, part_name])
	return found


func _cache_meshes() -> void:
	_anim.buttons.clear()
	_anim.dpad = {}
	var pad: Dictionary = PADS.get(kind, {})
	for part_name: String in pad.get("press", {}):
		var cap := _control(part_name)
		if cap == null:
			continue
		var how: Array = pad["press"][part_name]
		var bits := int(how[0])
		_anim.buttons.append({"node": cap, "rest": cap.transform, "bit": ControllerBindings.JOYPAD_A if bits == A else ControllerBindings.JOYPAD_B,
			"mask": bits, "depth": float(how[1]) * MM, "dir": Vector3.DOWN})
	var how: Array = pad.get("rocker", [])
	var disc := _control(str(how[0])) if not how.is_empty() else null
	if disc != null:
		_anim.dpad = {"node": disc, "rest": disc.transform, "pivot": Vector3.ZERO}


func _extra_poke_targets() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var pad: Dictionary = PADS.get(kind, {})
	for part_name: String in pad.get("keys", []):
		var cap := _control(part_name)
		if cap != null:
			out.append(ControlPoke.button(cap, -1, Vector3.DOWN, {"depth": float(pad["key_mm"]) * MM}))
	return out


func _dpad_tilt_deg() -> float:
	return float((PADS[kind]["rocker"] as Array)[1])


## UP is away from the player, toward -Z.
func _dpad_pitch_sign() -> float:
	return -1.0


## The four directions and the two buttons are all the CD-i has.
static func own_buttons(btn: int) -> int:
	var out := btn & (B | A)
	for bit: int in [ControllerBindings.JOYPAD_UP, ControllerBindings.JOYPAD_DOWN, ControllerBindings.JOYPAD_LEFT, ControllerBindings.JOYPAD_RIGHT]:
		out |= btn & (1 << bit)
	return out


func _deliver_joypad(pad: Dictionary) -> void:
	pad["btn"] = own_buttons(int(pad["btn"]))
	last_sent = pad.duplicate()
	super._deliver_joypad(pad)


func _add_cable_to_scene() -> void:
	super()
	if plug_mesh_path.is_empty() and _cable_plug != null:
		var shape := CdiBody.plug_shape()
		_cable_plug.set_plug_shape(shape["mesh"], shape["exit"])
		_cable_rope.end_anchor_offset = _cable_plug.cable_anchor
