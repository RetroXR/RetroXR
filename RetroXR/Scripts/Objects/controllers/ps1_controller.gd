## Ps1Controller — the original PlayStation pad (SCPH-1080).
##
## Every control animates: the four face buttons, SELECT and START, both shoulder
## pairs, and a rocking D-pad.
##
## Its shell is RetroXR-models' own, unbranded (imported-assets/controllers/playstation/
## ps1_pad.glb, written by Tools/glb/prepare_unbranded_shells.py). The pad lies as a real one
## does on a table, on its two grips and its shoulder end, so its face slopes 6 degrees away
## from the player. Every control hangs from the shell's `Face`, which slopes with it: a button
## goes in along its parent's -Y, so that is its own bore and not the room's down.
##
## Mapping follows the hardware's own labelling onto the RetroPad: cross is the
## primary button (B), circle A, square Y, triangle X. A PS1 core reads fire off B,
## so cross must be B and not the other way round.
class_name Ps1Controller
extends AnimatedController

## The shell this scene ships. A mod puts its own in its place before the pad is ready, and
## then sets its hands itself.
const SHELL := "res://imported-assets/controllers/playstation/ps1_pad.glb"

## How far each control goes in, in meters: the model's own notes (RetroXR-models
## sony/ps1/controller, "Controls and moving parts"). The face caps stand 2.5 mm out of the
## shell and SELECT and START 1.1.
const PRESS_FACE: float = 0.0016
const PRESS_SMALL: float = 0.0008
const PRESS_SHOULDER: float = 0.002

## How much further out than the scene's hands this shell is held. It is added here and not in
## the scene because a mod's shell moves the scene's hands by its own amount.
const HAND_OUT := 0.0022

const FACE: Dictionary = {
	"BtnCross":    ControllerBindings.JOYPAD_B,
	"BtnCircle":   ControllerBindings.JOYPAD_A,
	"BtnSquare":   ControllerBindings.JOYPAD_Y,
	"BtnTriangle": ControllerBindings.JOYPAD_X,
}
const SMALL: Dictionary = {
	"BtnSelect": ControllerBindings.JOYPAD_SELECT,
	"BtnStart":  ControllerBindings.JOYPAD_START,
}
## Which way a shoulder travels, in its parent's frame.
##
## NOT the -Y every other control uses. The shoulders are on the pad's REAR
## VERTICAL FACE, stacked 1 over 2, so pressing them down slides them ALONG that
## face instead of into it -- which is what a straight-down press looked like
## from behind. A finger curls over the top edge and pushes FORWARD, into the
## body, which is +Z here: the cord leaves the far edge on -Z, so the front of
## the pad is +Z.
const SHOULDER_DIR := Vector3(0.0, 0.0, 1.0)


const SHOULDERS: Dictionary = {
	"BtnL1": ControllerBindings.JOYPAD_L,
	"BtnR1": ControllerBindings.JOYPAD_R,
	"BtnL2": ControllerBindings.JOYPAD_L2,
	"BtnR2": ControllerBindings.JOYPAD_R2,
}


func _ready() -> void:
	settle_shell(self, SHELL, HAND_OUT)
	super()


## Hold `pad` by its own shell's grips, which slope with its face, and keep its small print
## whole. Nothing on a pad wearing any other shell than `shell_path`. Before the pad's own
## _ready, which is when it reads where its hands are.
static func settle_shell(pad: Node3D, shell_path: String, hand_out: float) -> void:
	var shell := pad.get_node_or_null("Model") as Node3D
	if shell == null or shell.scene_file_path != shell_path:
		return
	var face := shell.get_node_or_null("Face") as Node3D
	if face == null:
		push_warning("[Ps1Controller] %s has no Face: its hands stay level" % shell_path)
		return
	var slope := Transform3D((shell.transform.basis * face.transform.basis).orthonormalized(), Vector3.ZERO)
	for side: String in ["HandRight", "HandLeft"]:
		var hand := pad.get_node_or_null(side) as Node3D
		if hand != null:
			hand.position.x += signf(hand.position.x) * hand_out
			hand.transform = slope * hand.transform
	# The marks are cut out of their picture where the ink covers less than half a pixel. A pad
	# in the hand is seen at a slant, and filtered the plain way their thin strokes drop out.
	for n in shell.find_children("*", "MeshInstance3D", true, false):
		var mesh := (n as MeshInstance3D).mesh
		for i in (mesh.get_surface_count() if mesh != null else 0):
			var ink := mesh.surface_get_material(i) as BaseMaterial3D
			if ink != null and ink.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
				ink.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


func _cache_meshes() -> void:
	_anim.buttons.clear()
	for stem: String in FACE:
		_add(stem, int(FACE[stem]), PRESS_FACE)
	for stem: String in SMALL:
		_add(stem, int(SMALL[stem]), PRESS_SMALL)
	for stem: String in SHOULDERS:
		_add(stem, int(SHOULDERS[stem]), PRESS_SHOULDER, SHOULDER_DIR)
	_anim.dpad = _rocker("DPad")


## The shell lies face-up — +Y out of the face — with the D-pad on -X, which puts
## its UP arm on -Z, so the engine's default pitch would lift UP instead of
## pressing it. Same as the NES pad.
func _dpad_pitch_sign() -> float:
	return -1.0


func _dpad_tilt_deg() -> float:
	return 6.0


func _add(stem: String, bit: int, depth: float, dir: Vector3 = Vector3.ZERO) -> void:
	var m := _find_mesh(stem)
	if m == null:
		push_warning("[Ps1Controller] control mesh not found: " + stem)
		return
	var entry := {"node": m, "rest": m.transform, "bit": bit, "depth": depth}
	# Omitted rather than passed as the default: ControlAnimator falls back to its
	# own press_dir when an entry carries no "dir", and writing a zero vector here
	# would pin the control in place instead.
	if dir != Vector3.ZERO:
		entry["dir"] = dir
	_anim.buttons.append(entry)


func _rocker(stem: String) -> Dictionary:
	var m := _find_mesh(stem)
	if m == null:
		push_warning("[Ps1Controller] control mesh not found: " + stem)
		return {}
	return {"node": m, "rest": m.transform, "pivot": _find_pivot(m, stem + "Pivot")}
