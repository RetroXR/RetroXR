class_name HeatLog
extends Node

## Writes down what the headset says about heat, and what became of the frame rate.
##
## A Quest warns an app before it slows it down (performance.md, "A Quest does warn an
## app about heat"). Nothing acts on that yet: this is how to learn whether a real
## session ever gets there, and how long after the first warning the frame rate falls.
##
## A warning goes out as a warning, not a print: Godot puts those on disk at once, and
## the log has to outlive an app the headset kills. Read user://logs/.
##
## The signals are OpenXRInterface's cpu_level_changed and gpu_level_changed, which
## carry a warning level and not a clock.

const GOVERNOR := preload("res://Scripts/Rendering/quality_governor.gd")
const LEVELS: PackedStringArray = ["normal", "warning", "impaired"]
const REASONS: PackedStringArray = ["compositing", "rendering", "heat"]
## The frame rate is judged over this long, and has fallen under this share of what the
## display ran at when the first warning came.
const WINDOW_SEC := 2.0
const FALLEN_SHARE := 0.8

var qm: Node
## Seconds since the app started. A suite supplies its own.
var clock := func() -> float: return Time.get_ticks_msec() / 1000.0
## The lines written, newest last. For suites.
var lines: PackedStringArray = []

var _levels := {"CPU": 0, "GPU": 0}
var _since := -1.0
var _rate_then := 0.0
var _fallen := false
var _frames := 0
var _elapsed := 0.0


## Listen to the headset. False when it has no such warnings to give.
func listen(xr: Object) -> bool:
	if xr == null or not xr.has_signal(&"gpu_level_changed"):
		print("[Heat] this headset gives no heat warnings")
		return false
	xr.connect(&"cpu_level_changed", _on_level.bind("CPU"))
	xr.connect(&"gpu_level_changed", _on_level.bind("GPU"))
	print("[Heat] listening for the headset's warnings")
	return true


func _ready() -> void:
	set_process(false)


func _on_level(reason: int, from: int, to: int, chip: String) -> void:
	var now: float = clock.call()
	var was_calm := _since < 0.0
	_levels[chip] = to
	var line := "%s %s -> %s (%s)" % [chip, _name(LEVELS, from), _name(LEVELS, to), _name(REASONS, reason)]
	if to > 0 and was_calm:
		_since = now
		_rate_then = _rate()
		_fallen = false
		_start_window()
		set_process(true)
	if not was_calm:
		line += ", %.0f s after the first warning" % (now - _since)
	_say(line, to > from)
	if _levels["CPU"] == 0 and _levels["GPU"] == 0 and _since >= 0.0:
		_say("back to normal after %.0f s, the frame rate %s" % [now - _since, "had fallen" if _fallen else "never fell"], false)
		_since = -1.0
		set_process(false)


## Only while a warning stands.
func _process(delta: float) -> void:
	# A loading screen's frames say nothing about heat.
	if GOVERNOR._curtain():
		_start_window()
		return
	_frames += 1
	_elapsed += delta
	if _elapsed < WINDOW_SEC:
		return
	var fps := _frames / _elapsed
	_start_window()
	if not _fallen and _rate_then > 0.0 and fps < _rate_then * FALLEN_SHARE:
		_fallen = true
		_say("the frame rate fell to %.0f, from a display at %.0f, %.0f s after the first warning" % [
			fps, _rate_then, clock.call() - _since], true)


func _start_window() -> void:
	_frames = 0
	_elapsed = 0.0


func _rate() -> float:
	return float(qm.call("effective_display_rate")) if qm != null else 0.0


## Every line carries what the room was asking of the headset.
func _say(what: String, warn: bool) -> void:
	var line := "[Heat] %s | %s" % [what, _scene()]
	lines.append(line)
	if warn:
		push_warning(line)
	else:
		print(line)


func _scene() -> String:
	var scenes := get_node_or_null("/root/SceneManager") if is_inside_tree() else null
	var out := "room %s, %d fps of %.0f" % [scenes.current_scene_id if scenes != null else "?",
		Engine.get_frames_per_second(), _rate()]
	if qm != null:
		out += ", eye %.2fx, MSAA %d, foveation %d, Auto Adjust %s" % [float(qm.get("eye_buffer_scale")),
			int(qm.get("msaa_3d")), int(qm.get("foveation_level")), _auto()]
	return out


func _auto() -> String:
	var st: Dictionary = qm.call("governor_status")
	return "step %d of %d" % [st["level"], st["steps"]] if st.get("on", false) else "off"


static func _name(names: PackedStringArray, i: int) -> String:
	return names[i] if i >= 0 and i < names.size() else str(i)
