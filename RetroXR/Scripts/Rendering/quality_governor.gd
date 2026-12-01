extends Node
## Holds a headset's room at the display rate by stepping quality down, one notch at a time, only when it has to.
##
## The Starlight Arcade (242 objects) ran 33 fps on a Quest 3 at the player's settings and 70-72 at eye buffer 0.8,
## MSAA off and parts culled from ~31 px (release build, 2026-11-13, performance.md); the bedroom holds 72 at full
## quality. One setting for every room would cost the light rooms their quality, so this measures instead: once a
## room has finished arriving it watches the frame rate, and while that stays under the display rate it takes the
## next step below, mildest first. Nothing is saved -- the player's own settings are untouched and every room
## starts again from them. It steps back UP, one notch at a time, once the GPU has room for the notch it would undo
## (a Wii U core switched off leaves the room as light as before it started, 2026-11-29); nothing is remembered
## between rooms or launches.
##
## Headset only. The player switches it on the menu's Graphics page (`QualityManager.auto_adjust`, default off);
## `vrsprobe.cfg` "no_governor": true is the control arm.

## Mildest first. `cull` is QualityManager.detail_cull_k, `eye` a ceiling on the eye buffer, `msaa` 0 is off.
const STEPS: Array[Dictionary] = [
	{"cull": 80.0},
	{"eye": 0.9},
	{"cull": 60.0},
	{"eye": 0.8},
	{"msaa": 0},
	{"cull": 40.0},
]
## A room has arrived when SceneManager says its saved objects are restored (`scene_content_ready`), it has existed
## this long, and its spawned objects have stopped coming for SETTLED_SEC. Without the first, a 40 s restore read as
## "settled (2 objects)" 30 s in and the governor judged the room on its 2-20 fps loading frames (Quest, 2026-11-13).
## RESTORE_GIVE_UP_SEC arms it anyway should that signal never come.
const MIN_ROOM_SEC := 20.0
const SETTLED_SEC := 10.0
const RESTORE_GIVE_UP_SEC := 180.0
## Each verdict is the mean frame rate over this long, and a step waits this long to take effect before the next.
const WINDOW_SEC := 4.0
const AFTER_STEP_SEC := 3.0
## Under this share of the display rate (70 of 72), a window counts against the room; two in a row take a step.
## 0.94 stopped the Starlight Arcade at step 5, 69-70 fps, one step short of the 72 that step 6 holds.
const SLOW_SHARE := 0.97

static var enabled: bool = true
## A suite's switch: -1 is the truth (LoadingOverlay), 1 and 0 say a curtain is up or is not.
static var curtain_up := -1


## LoadingOverlay is looked up, never named: QualityManager preloads this script, and naming the autoload here made
## compiling QualityManager compile LoadingOverlay, whose rig preloads the loading panel, whose theme code leads back:
## a load cycle ("Parse Error: Busy" on loading_rig.tscn) that left SceneManager uncompiled, and a Quest booted to
## nothing but "No viewport was marked with use_xr" (2026-11-29).
static func _curtain() -> bool:
	if curtain_up >= 0:
		return curtain_up == 1
	var tree := Engine.get_main_loop() as SceneTree
	var overlay: Node = tree.root.get_node_or_null(^"LoadingOverlay") if tree != null else null
	return overlay != null and bool(overlay.call("is_active"))

## Where a level per room used to be remembered between launches. It is not any more: one heavy session (a core, a
## loading screen) left a room lowered at every launch after it. The file is deleted once (_forget_old_memory).
const OLD_LEVELS_PATH := "user://quality_governor.json"

## Stepping back up. A window counts toward it when the frame rate holds AND the GPU's time for the room, scaled by
## what undoing the last step would cost (_undo_cost), fits in UP_SHARE of the frame: the room's GPU time is all of
## it but the compositor's own pass (~2.3 ms of the Quest 3's 13.9, seen in VrApi's TW). UP_WINDOWS such windows in
## a row undo one step. A step down soon after a step up (UP_RETRY_SEC) doubles the windows needed, so a room on the
## edge does not see-saw. Estimates, not measurements, except the eye buffer's, which is its pixel count.
const UP_SHARE := 0.75
const UP_WINDOWS := 3
const UP_WINDOWS_MAX := 24
const UP_RETRY_SEC := 30.0
const UNDO_COST_MSAA := 1.3
const UNDO_COST_CULL := 1.15
## A suite's stand-in for the GPU timer, in ms; -1 reads the real one.
var gpu_ms_test := -1.0
var _room_id := ""

var qm: Node
## The player's switch. Off, the room keeps the player's own settings and nothing is watched.
var on := true
var _room_since := 0.0
var _spawned := -1
var _spawned_since := 0.0
var _level := 0
var _wait := 0.0
var _frames := 0
var _elapsed := 0.0
var _slow := 0
var _armed := false
var _content_ready := false
## The last window's frame rate and the rate it was held against, for the Graphics page (status()).
var _last_fps := -1.0
var _last_rate := -1.0
## The GPU's mean time for the room over the last window, ms (-1: no reading).
var _last_gpu := -1.0
var _gpu_sum := 0.0
var _gpu_n := 0
var _fast := 0
var _up_need := UP_WINDOWS
var _up_at := -1000.0
var _gpu_timer_on := false
var _gpu_rid := RID()
## The last reading _read_gpu took on the render thread; one frame behind.
var _gpu_last := 0.0
var _gpu_silent_said := false
## A loading curtain is up: nothing is judged, and the window starts again when it lifts.
var _curtained := false


## A new room: start again from the player's own settings.
func room_entered(room_id: String) -> void:
	if _level > 0:
		_restore()
		print("[QualityGovernor] %s: back to the player's settings" % room_id)
	_level = 0
	_room_id = room_id
	_last_fps = -1.0
	_last_gpu = -1.0
	_fast = 0
	_up_need = UP_WINDOWS
	_up_at = -1000.0
	_forget_old_memory()
	_room_since = Time.get_ticks_msec() / 1000.0
	_content_ready = false
	var sm := get_node_or_null("/root/SceneManager")
	if sm != null and not sm.is_connected("scene_content_ready", _on_content_ready):
		sm.connect("scene_content_ready", _on_content_ready)
	_spawned = -1
	_armed = false
	_slow = 0
	_frames = 0
	_elapsed = 0.0


## The player's switch, live in the room they stand in.
func set_on(value: bool) -> void:
	if value == on:
		return
	on = value
	_slow = 0
	_frames = 0
	_elapsed = 0.0
	if not on:
		if _level > 0:
			_restore()
		print("[QualityGovernor] %s: switched off at step %d/%d, back to the player's settings" % [_room_id, _level, STEPS.size()])
		_level = 0
		return
	print("[QualityGovernor] %s: switched on, from the player's settings" % _room_id)
	_fast = 0
	_wait = AFTER_STEP_SEC


func _process(delta: float) -> void:
	if not enabled or not on or qm == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	# Behind a loading curtain the frames are the loading's, not the room's: the
	# menu built 541 previews behind one for 8.6 minutes at 46-67 fps, and a room
	# judged on them was stepped down for good (2026-11-29). Nothing counts while
	# one is up, and a room is not "arrived" before the last one has lifted.
	if _curtain():
		if not _curtained:
			_curtained = true
			print("[QualityGovernor] %s: a loading curtain is up: not judging the room" % _room_id)
		_frames = 0
		_elapsed = 0.0
		_slow = 0
		_spawned_since = now
		return
	if _curtained:
		_curtained = false
		_wait = AFTER_STEP_SEC
		print("[QualityGovernor] %s: the curtain is down" % _room_id)
	if not _armed:
		var count := get_tree().get_nodes_in_group("spawned").size()
		if count != _spawned:
			_spawned = count
			_spawned_since = now
		var restored := _content_ready or now - _room_since >= RESTORE_GIVE_UP_SEC
		if restored and _room_since > 0.0 and now - _room_since >= MIN_ROOM_SEC and now - _spawned_since >= SETTLED_SEC:
			_armed = true
			print("[QualityGovernor] room settled (%d objects): watching the frame rate" % count)
		return
	if _wait > 0.0:
		_wait -= delta
		return
	_frames += 1
	_elapsed += delta
	var gpu := _gpu_ms()
	if gpu > 0.0:
		_gpu_sum += gpu
		_gpu_n += 1
	if _elapsed < WINDOW_SEC:
		return
	var fps := _frames / _elapsed
	_last_gpu = _gpu_sum / _gpu_n if _gpu_n > 0 else -1.0
	_frames = 0
	_elapsed = 0.0
	_gpu_sum = 0.0
	_gpu_n = 0
	var rate: float = qm.call("effective_display_rate")
	_last_fps = fps
	_last_rate = rate
	if rate <= 0.0 or fps >= rate * SLOW_SHARE:
		_slow = 0
		_judge_up(rate)
		return
	_fast = 0
	if _level >= STEPS.size():
		return
	_slow += 1
	if _slow < 2:
		return
	_slow = 0
	_step(fps, rate)
	_wait = AFTER_STEP_SEC


func _on_content_ready(scene_id: String) -> void:
	_content_ready = true
	print("[QualityGovernor] %s: room restored, %.0f s after it began" % [scene_id, Time.get_ticks_msec() / 1000.0 - _room_since])


func _apply(s: Dictionary) -> void:
	if s.has("cull"):
		qm.call("set_runtime_detail_cull", float(s["cull"]))
	if s.has("eye"):
		qm.call("set_runtime_eye_ceiling", float(s["eye"]))
	if s.has("msaa"):
		get_tree().root.msaa_3d = int(s["msaa"]) as Viewport.MSAA


## What it is doing now, for the Graphics page: {on, state ("off", "loading", "arriving", "watching", "lowest"),
## level, steps, fps, rate, eye (the eye buffer drawn now), eye_set (the player's), msaa (now), msaa_set, cull}.
func status() -> Dictionary:
	var state := "off"
	if enabled and on:
		if _curtain():
			state = "loading"
		elif not _armed:
			state = "arriving"
		elif _level >= STEPS.size():
			state = "lowest"
		else:
			state = "watching"
	var eye_set := float(qm.get("eye_buffer_scale")) if qm != null else 1.0
	var eye := eye_set
	var cull := -1.0
	var msaa_set := int(qm.get("msaa_3d")) if qm != null else 0
	var msaa := msaa_set
	for i in _level:
		var s: Dictionary = STEPS[i]
		if s.has("eye"):
			eye = minf(eye, float(s["eye"]))
		if s.has("cull") and _culls():
			cull = float(s["cull"])
		if s.has("msaa"):
			msaa = int(s["msaa"])
	return {"on": enabled and on, "state": state, "level": _level, "steps": STEPS.size(), "fps": _last_fps,
		"gpu": _last_gpu,
		"rate": _last_rate, "eye": eye, "eye_set": eye_set, "msaa": msaa, "msaa_set": msaa_set, "cull": cull}


func _step(fps: float, rate: float) -> void:
	var s: Dictionary = STEPS[_level]
	_level += 1
	_apply(s)
	# With the detail cull switched off a cull-only step changes nothing: take the next one at once, or the room
	# waits a whole verdict for nothing.
	while _level < STEPS.size() and _is_noop(s):
		print("[QualityGovernor] step %d/%d %s does nothing (detail cull off): taking the next" % [
			_level, STEPS.size(), JSON.stringify(s)])
		s = STEPS[_level]
		_level += 1
		_apply(s)
	_fast = 0
	var now := Time.get_ticks_msec() / 1000.0
	if now - _up_at < UP_RETRY_SEC:
		_up_at = -1000.0
		_up_need = mini(_up_need * 2, UP_WINDOWS_MAX)
		print("[QualityGovernor] stepped down %.0f s after a step up: %d steady windows wanted before the next" % [
			now - _up_at, _up_need])
	print("[QualityGovernor] %.1f fps of %.0f (GPU %.1f ms): step %d/%d %s" % [fps, rate, _last_gpu, _level,
		STEPS.size(), JSON.stringify(s)])


func _culls() -> bool:
	return qm == null or not qm.has_method("detail_cull_active") or bool(qm.call("detail_cull_active"))


func _is_noop(s: Dictionary) -> bool:
	return s.size() == 1 and s.has("cull") and not _culls()


func _restore() -> void:
	qm.call("set_runtime_detail_cull", -1.0)
	qm.call("set_runtime_eye_ceiling", -1.0)
	qm.call("apply_msaa")


## A window that held the rate: counts toward undoing the last step when the GPU has room for it.
func _judge_up(rate: float) -> void:
	while _level > 0 and _is_noop(STEPS[_level - 1]):
		_level -= 1
	if _level == 0:
		_fast = 0
		return
	if _last_gpu <= 0.0:
		if not _gpu_silent_said:
			_gpu_silent_said = true
			print("[QualityGovernor] the GPU timer gives no reading: no step back up")
		return
	var budget := 1000.0 / rate * UP_SHARE
	var projected := _last_gpu * _undo_cost()
	if projected > budget:
		_fast = 0
		return
	_fast += 1
	if _fast < _up_need:
		return
	_fast = 0
	_step_up(projected, budget)


## Undo the last step: back to the player's settings, then every step still taken, in order.
func _step_up(projected: float, budget: float) -> void:
	if _level <= 0:
		return
	var undone: Dictionary = STEPS[_level - 1]
	_level -= 1
	_restore()
	for i in _level:
		_apply(STEPS[i])
	_up_at = Time.get_ticks_msec() / 1000.0
	_wait = AFTER_STEP_SEC
	print("[QualityGovernor] %s: GPU %.1f ms, %.1f with %s undone, fits %.1f: back up to step %d/%d" % [
		_room_id, _last_gpu, projected, JSON.stringify(undone), budget, _level, STEPS.size()])


## How much more the GPU would spend with the last step undone (1.3 = 30% more).
func _undo_cost() -> float:
	var s: Dictionary = STEPS[_level - 1]
	if s.has("eye"):
		var now_eye := _eye_at(_level)
		var after := _eye_at(_level - 1)
		return (after * after) / (now_eye * now_eye) if now_eye > 0.0 else 1.0
	if s.has("msaa"):
		return UNDO_COST_MSAA
	return UNDO_COST_CULL


## The eye buffer drawn with the first `level` steps taken.
func _eye_at(level: int) -> float:
	var eye := float(qm.get("eye_buffer_scale")) if qm != null else 1.0
	for i in level:
		var s: Dictionary = STEPS[i]
		if s.has("eye"):
			eye = minf(eye, float(s["eye"]))
	return eye


## The GPU's time for the main viewport's last frame, ms; 0 when it has none (a headless run).
func _gpu_ms() -> float:
	if gpu_ms_test >= 0.0:
		return gpu_ms_test
	if not _gpu_timer_on:
		_gpu_timer_on = true
		_gpu_rid = get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(_gpu_rid, true)
	# Read on the render thread: from here the call waits for it every frame, and a
	# Quest tore and dropped frames (one-frame black streaks, 2026-12-01).
	RenderingServer.call_on_render_thread(_read_gpu)
	return _gpu_last


func _read_gpu() -> void:
	_gpu_last = RenderingServer.viewport_get_measured_render_time_gpu(_gpu_rid)


## The levels a room used to be remembered at are gone, file and all.
static var _old_memory_gone := false
static func _forget_old_memory() -> void:
	if _old_memory_gone:
		return
	_old_memory_gone = true
	if FileAccess.file_exists(OLD_LEVELS_PATH):
		var err := DirAccess.remove_absolute(ProjectSettings.globalize_path(OLD_LEVELS_PATH))
		print("[QualityGovernor] the old per-room levels (%s) deleted: %s" % [OLD_LEVELS_PATH, error_string(err)])
