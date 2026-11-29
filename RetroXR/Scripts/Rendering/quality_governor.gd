extends Node
## Holds a headset's room at the display rate by stepping quality down, one notch at a time, only when it has to.
##
## The Starlight Arcade (242 objects) ran 33 fps on a Quest 3 at the player's settings and 70-72 at eye buffer 0.8,
## MSAA off and parts culled from ~31 px (release build, 2026-11-13, performance.md); the bedroom holds 72 at full
## quality. One setting for every room would cost the light rooms their quality, so this measures instead: once a
## room has finished arriving it watches the frame rate, and while that stays under the display rate it takes the
## next step below, mildest first. Nothing is saved -- the player's own settings are untouched and every room
## starts again from them -- and it never steps back up within a room (a room only gets heavier as things move in).
##
## Headset only. The player switches it on the menu's Graphics page (`QualityManager.auto_adjust`, default on);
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

## The level each room needed last time, so a heavy room starts there instead of rediscovering it over its first
## minutes (the steps wait for the room to finish arriving: ~1.5 min of 35-45 fps in the Starlight Arcade, seen in
## the headset 2026-11-13). Only ever raised; a cache, not a setting.
##
## Keyed by the room AND the player's settings it was measured at (_settings_key): keyed by the room alone, a
## bedroom stepped all the way down at a 2.0x eye buffer started at step 6/6 (0.8x, MSAA off) at every setting
## after it, for good, though the empty room holds 72 fps at 2.0x (Quest 3, 2026-11-29). Old room-only keys
## are not read.
const LEVELS_PATH := "user://quality_governor.json"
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
	var remembered := _remembered_level()
	# Off (vrsprobe "no_governor") means off: a remembered level applied anyway made the control arm a copy of the
	# governed one.
	if remembered > 0 and enabled and on:
		_apply_remembered.call_deferred(mini(remembered, STEPS.size()))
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
	var remembered := 0
	if enabled and not _room_id.is_empty():
		remembered = _remembered_level()
	print("[QualityGovernor] %s: switched on" % _room_id)
	if remembered > 0:
		_apply_remembered(mini(remembered, STEPS.size()))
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
	if _level >= STEPS.size():
		return
	if _wait > 0.0:
		_wait -= delta
		return
	_frames += 1
	_elapsed += delta
	if _elapsed < WINDOW_SEC:
		return
	var fps := _frames / _elapsed
	_frames = 0
	_elapsed = 0.0
	var rate: float = qm.call("effective_display_rate")
	_last_fps = fps
	_last_rate = rate
	if rate <= 0.0 or fps >= rate * SLOW_SHARE:
		_slow = 0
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


func _apply_remembered(level: int) -> void:
	# Deferred from room_entered: the switch may have gone off, or on, since.
	if not on:
		return
	while _level < level:
		var s: Dictionary = STEPS[_level]
		_level += 1
		_apply(s)
	print("[QualityGovernor] %s: starting at step %d/%d, where it settled last time" % [_room_id, _level, STEPS.size()])


func _apply(s: Dictionary) -> void:
	if s.has("cull"):
		qm.call("set_runtime_detail_cull", float(s["cull"]))
	if s.has("eye"):
		qm.call("set_runtime_eye_ceiling", float(s["eye"]))
	if s.has("msaa"):
		get_tree().root.msaa_3d = int(s["msaa"]) as Viewport.MSAA


func _remember() -> void:
	if _room_id.is_empty():
		return
	var key := _settings_key()
	var levels := JsonStore.read_dict(LEVELS_PATH, "QualityGovernor")
	if int(levels.get(key, 0)) < _level:
		levels[key] = _level
		JsonStore.write_dict(LEVELS_PATH, levels, "QualityGovernor")


## The room and the player's settings a level was measured at: the same room at another eye buffer, anti-aliasing,
## foveation or refresh rate is judged afresh.
func _settings_key() -> String:
	if qm == null:
		return _room_id
	return "%s|eye %.2f|msaa %d|fov %d|%.0f Hz" % [_room_id, float(qm.get("eye_buffer_scale")),
		int(qm.get("msaa_3d")), int(qm.get("foveation_level")), float(qm.call("effective_display_rate"))]


func _remembered_level() -> int:
	var level := int(JsonStore.read_dict(LEVELS_PATH, "QualityGovernor").get(_settings_key(), 0))
	if level > 0:
		print("[QualityGovernor] %s: remembered step %d for these settings (%s)" % [_room_id, level, _settings_key()])
	return level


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
	_remember()
	print("[QualityGovernor] %.1f fps of %.0f: step %d/%d %s" % [fps, rate, _level, STEPS.size(), JSON.stringify(s)])


func _culls() -> bool:
	return qm == null or not qm.has_method("detail_cull_active") or bool(qm.call("detail_cull_active"))


func _is_noop(s: Dictionary) -> bool:
	return s.size() == 1 and s.has("cull") and not _culls()


func _restore() -> void:
	qm.call("set_runtime_detail_cull", -1.0)
	qm.call("set_runtime_eye_ceiling", -1.0)
	qm.call("apply_msaa")
