## The Robot Gamer: a 30 cm RetroXR robot (its head the app's headset mark) busy with
## a little handheld. A prop on the Objects tab; it was the xenu.robotgamer mod until
## 2026-12-01, whose saved type ScenePersistence still reads.
##
## The model carries its own AnimationPlayer with two clips: "Idle" (2.5 s) loops,
## "Play" (3 s: lean in, mash the buttons, a victory hop) runs once. The trigger
## while the robot is held is XRToolsPickable's action(), and that is what plays
## it; on a desktop the hand makes the same call for Shift + left-click on a held
## object. A trigger during Play is ignored rather than restarting it.
##
## Not replicated: in a netplay session each peer sees its own robot's Play.
class_name RobotGamer
extends XRToolsPickable

const IDLE := &"Idle"
const PLAY := &"Play"
const BLEND := 0.2

var _player: AnimationPlayer


func _ready() -> void:
	super()
	_player = find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _player == null:
		push_warning("[RobotGamer] %s: the model has no AnimationPlayer" % name)
		return
	for anim: StringName in [IDLE, PLAY]:
		if not _player.has_animation(anim):
			push_warning("[RobotGamer] %s: the model has no '%s' animation" % [name, anim])
			_player = null
			return
	_player.get_animation(IDLE).loop_mode = Animation.LOOP_LINEAR
	_player.get_animation(PLAY).loop_mode = Animation.LOOP_NONE
	_player.animation_finished.connect(_on_animation_finished)
	_player.play(IDLE)
	action_pressed.connect(func(_pickable: Variant) -> void: play())


## Plays "Play" once. False, and nothing played, while it is already running.
func play() -> bool:
	if _player == null or _player.current_animation == PLAY:
		return false
	_player.play(PLAY, BLEND)
	return true


func _on_animation_finished(anim: StringName) -> void:
	if anim == PLAY:
		_player.play(IDLE, BLEND)
