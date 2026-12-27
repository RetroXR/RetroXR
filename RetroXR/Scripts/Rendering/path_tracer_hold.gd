class_name PathTracerHold
extends Node
## Keeps the loading card up while the path tracer still leaves surfaces out of the picture.
##
## The tracer does not trace a surface until its hit shader has compiled in the background. Until the
## driver has them cached (from the second launch on) the room stood without walls, floor and ceiling for some 30 s
## (docs/dev/nvidia-rtx.md, problem 10).
## A card that goes up while the tracer is on is held until the frames are whole, and switching the tracer on in a
## running room puts one up.
##
## QualityManager makes one, and only once the tracer is really on: nothing here runs on the shipped engine.

const OWNER := &"path_tracer"
const TITLE := "PATH TRACING"
const TEXT := "PREPARING PATH TRACING"
const DETAIL := "The first time takes longer"
## RenderingServer's RENDERING_NOT_READY_RT_*, by value: the shipped engine has no such names.
const NOT_READY_COMPILING := 2
const NOT_READY_PENDING := 4
## Each look waits for the render thread, so not every frame.
const POLL_S := 0.1
## Whole frames in a row before the card goes: what the restore spawned last is only counted once it has been drawn.
const WHOLE_POLLS := 5
## Surfaces left out with nothing compiling any more: their shaders failed, and waiting brings none of them.
const SETTLED_S := 3.0
## At most this long once nothing else keeps the card up.
const MAX_S := 300.0

## The engine's answer, 0 once frames are final. A seam for loading_overlay_tests.
var reasons: Callable = _engine_reasons
var _holding := false
var _poll := 0.0
var _whole := 0
var _settled_s := 0.0
var _alone_s := 0.0
var _saw_missing := false
var _overlay: Node = null


static func engine_can_say() -> bool:
	return RenderingServer.has_method(&"get_rendering_not_ready_reasons")


static func _engine_reasons() -> int:
	return int(RenderingServer.call(&"get_rendering_not_ready_reasons"))


## Looked up and not named, as in quality_governor.gd: QualityManager loads this script, and naming that autoload
## here is a load cycle. It enters the tree after QualityManager does.
func watch(overlay: Node) -> void:
	_overlay = overlay
	overlay.connect(&"overlay_shown", hold)
	if bool(overlay.call("is_up")):
		hold()


## Put the card up, or join the one that is up.
func hold() -> void:
	if _holding or _overlay == null:
		return
	_holding = true
	_poll = 0.0
	_whole = 0
	_settled_s = 0.0
	_alone_s = 0.0
	_saw_missing = false
	var joined := bool(_overlay.call("is_active"))
	# Joined, it has next to no weight and is nearly done: the bar and the words are the others' until only this is left.
	_overlay.call("begin", OWNER, "" if joined else TITLE, 0.01)
	_overlay.call("set_phase", OWNER, TEXT, 0.99)
	print("[PathTracer] the loading card stays until every surface is traced")


func release(why: String) -> void:
	if not _holding:
		return
	_holding = false
	print("[PathTracer] loading card let go: %s" % why)
	_overlay.call("end", OWNER)


func _exit_tree() -> void:
	if is_instance_valid(_overlay):
		release("the hold is gone")


func _process(delta: float) -> void:
	if not _holding:
		return
	_poll += delta
	if _poll < POLL_S:
		return
	var step := _poll
	_poll = 0.0
	if (_overlay.call("owners") as Array).size() > 1:
		_alone_s = 0.0
		_whole = 0
		_settled_s = 0.0
		return
	_alone_s += step
	var now := int(reasons.call())
	var missing := (now & NOT_READY_PENDING) != 0
	if missing and not _saw_missing:
		_saw_missing = true
		_overlay.call("set_detail", OWNER, PackedStringArray([DETAIL]))
		print("[PathTracer] surfaces are missing until their shaders compile (not ready 0x%x)" % now)
	_whole = 0 if missing else _whole + 1
	_settled_s = _settled_s + step if missing and (now & NOT_READY_COMPILING) == 0 else 0.0
	if _whole >= WHOLE_POLLS:
		release("every surface traced, %.1f s after the rest" % _alone_s)
	elif _settled_s >= SETTLED_S:
		push_warning("[PathTracer] some surfaces stay out of the traced picture: nothing is compiling any more")
		release("nothing left to compile, %.1f s after the rest" % _alone_s)
	elif _alone_s >= MAX_S:
		push_warning("[PathTracer] surfaces still missing after %d s" % int(MAX_S))
		release("waited too long")
