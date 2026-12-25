## What makes a frame late while the player spawns things, looks at 3D tiles and
## installs mods, in the real room on whatever device runs it.
##
## Boots the game as a launch does (BootScene), then runs its legs:
##
##   spawn  each thing of SPAWNS through the menu controller's own spawn, three
##          times: cold, warm, and once more with every node's making charged to
##          the script that made it (the third is not a time to quote: the
##          stopwatches are in it)
##   tiles  a few systems' pages with live 3D on: filling, then at rest
##   clicks every page, sub-tab and a few systems of the menu clicked in turn, twice over (what is built at the first
##          visit, and what every visit costs), the worst last as a table
##   power  a Game Boy Advance's screen lit for the first time
##   mods   real packs downloaded and installed through the MODS tab, from the
##          stand-in catalogue (Tools/probe_modio_server.py), on the Browse page,
##          on Installed, and with the menu closed
##
## Every frame over the budget is printed with what ran in it: the scripts'
## share, the menu's own named costs (MenuFrameCosts), and what each listener of
## the signals an install raises took.
##
##   APPDATA=<scratch>/appdata USERPROFILE=<scratch>/home "$godot" --path RetroXR \
##     --resolution 1280x720 --position 20,20 res://DevTools/perf/stutter_probe.tscn \
##     -- --legs=spawn,tiles,mods [--late-ms=8]
##
## It installs mods, so it runs only where the data root holds probe_home.txt: a
## scratch home, or a headset's probe package (feature `stutterprobe`, preset
## "Quest stutter probe", com.xenu.retroxr.stutter). There the legs come from
## stutter_probe.json in the data root ({"legs": "clicks", "pages": "GAMES,CONTROLS", "visits": 2, "late_ms": 21}).
## Prints [stutter] lines, leaves them in user://stutter.txt, and quits.
extends Node

const MARKER := "probe_home.txt"
const SERVER := "http://127.0.0.1:8765"
const TIMEOUT_SEC := 600.0
## Spawn tokens: a light thing, a controller, consoles from plain to heavy, a set.
const SPAWNS := ["composite_cable", "model:nes:nes", "model:n64:nintendo_64", "model:ps2:xenu.ps2:scph30001r",
	"model:snes:xenu.sfc:shvc001", "tv:retroxr_crt", "nightstand"]
const PAGES := ["nes", "ps2", "n64", "wiiu"]
## Installs on each of the three places the player can be standing.
const INSTALLS_EACH := 2

var _driver := false
## `--spawns=a,b` (or "spawns" in the json): these tokens in place of SPAWNS; `rom:<systemid>:<file>` is a game out of
## the data root's roms/<systemid>/. `--charge-first` (or "charge_first"): the stopwatches on the first spawn, not the third.
var _only_spawns := PackedStringArray()
var _lines := PackedStringArray()
var _late_ms := 0.0
var _late_shown := 24

var _t_proc := 0
var _t_end := 0
var _sampling := false
var _frames := PackedFloat32Array()
var _notes := PackedStringArray()
var _notes_ms: PackedFloat32Array = []
var _mark := ""
## What the wrapped listeners took this frame: name -> ms.
var _heard: Dictionary = {}
## Where a frame went outside nodes' _process: when its physics ticks began, when its nodes' turn began (awaits on
## process_frame run between the two), and when the frame was handed to the renderer.
var _t_phys := 0
var _t_turn := 0
var _t_draw := 0
## How long a call sent to the render thread waited there: the time that thread was busy with something else.
var _render_wait := 0.0
var _compiled := PackedInt64Array([0, 0, 0, 0, 0])
var _vram := 0
const COMPILES := ["canvas", "mesh", "surface", "draw", "special"]


func _stage_stamps() -> void:
	get_tree().physics_frame.connect(func() -> void:
		if _t_phys < _t_draw:
			_t_phys = Time.get_ticks_usec())
	get_tree().process_frame.connect(func() -> void: _t_turn = Time.get_ticks_usec())
	RenderingServer.frame_pre_draw.connect(func() -> void: _t_draw = Time.get_ticks_usec())


## Runs on the render thread.
func _heard_by_renderer(sent: int) -> void:
	_render_wait = maxf(_render_wait, (Time.get_ticks_usec() - sent) / 1000.0)


## The frame that ended at `now`, by stage, and what the renderer made in it.
func _stages(now: int) -> String:
	var out := PackedStringArray()
	var phys := _t_phys if _t_phys > _t_draw else _t_turn
	for part: Array in [["after nodes", _t_draw - _t_end], ["draw", phys - _t_draw], ["physics", _t_turn - phys],
			["process_frame", now - _t_turn]]:
		if int(part[1]) > 1500:
			out.append("%s %.1f" % [part[0], int(part[1]) / 1000.0])
	if _render_wait > 5.0:
		out.append("render thread busy %.1f" % _render_wait)
	_render_wait = 0.0
	for i in COMPILES.size():
		var made := int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS + i))
		if made > _compiled[i]:
			out.append("%d %s pipelines" % [made - _compiled[i], COMPILES[i]])
		_compiled[i] = made
	var vram := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
	if absi(vram - _vram) > 1 << 20:
		out.append("video memory %+d MB" % ((vram - _vram) / 1048576))
	_vram = vram
	return ", ".join(out)


func _say(text: String) -> void:
	_lines.append(text)
	print("[stutter] " + text)


class EndStamp extends Node:
	var probe: Node = null

	func _process(_delta: float) -> void:
		probe.set("_t_end", Time.get_ticks_usec())


func _ready() -> void:
	if not _driver:
		AppPrefs.menu_live_3d = true
		var driver := Node.new()
		driver.name = "StutterProbe"
		driver.set_script(get_script())
		driver.set("_driver", true)
		get_tree().root.add_child.call_deferred(driver)
		get_tree().change_scene_to_file.call_deferred("res://Scenes/BootScene.tscn")
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -100000
	var last := EndStamp.new()
	last.probe = self
	last.process_priority = 100000
	last.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(last)
	AppPrefs.show_welcome = false
	get_tree().create_timer(TIMEOUT_SEC).timeout.connect(func() -> void:
		_say("TIMEOUT")
		_finish(1))
	if not FileAccess.file_exists(DataPaths.media_root(MARKER)):
		# A probe package's first launch makes its folders; the packs and the marker go in after it.
		_say("no %s in %s: nothing run" % [MARKER, DataPaths.media_root()])
		_finish(2)
		return
	MenuFrameCosts.on = true
	_stage_stamps()
	_run()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var wall := (now - _t_proc) / 1000.0 if _t_proc > 0 else 0.0
	var scripts := (_t_end - _t_proc) / 1000.0 if _t_end >= _t_proc else 0.0
	var stages := _stages(now)
	_t_proc = now
	RenderingServer.call_on_render_thread(_heard_by_renderer.bind(now))
	var costs := MenuFrameCosts.take(0.4)
	var heard := PackedStringArray()
	for what: String in _heard:
		if float(_heard[what]) >= 0.4:
			heard.append("%s %.1f" % [what, float(_heard[what])])
	_heard.clear()
	if not _sampling:
		return
	_frames.append(wall)
	if wall > _late_ms:
		_notes_ms.append(wall)
		_notes.append("late %6.1f ms | nodes' _process %5.1f | %s | %s%s%s" % [wall, scripts, stages,
			"[%s] " % costs if not costs.is_empty() else "",
			"{%s} " % ", ".join(heard) if not heard.is_empty() else "",
			"at: " + _mark if not _mark.is_empty() else ""])
		# The longest are kept, in the order they came.
		if _notes.size() > _late_shown:
			var least := _notes_ms.find(Array(_notes_ms).min())
			_notes_ms.remove_at(least)
			_notes.remove_at(least)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## The renderer's counts of pipelines made, by COMPILES, as the stretch being measured began.
var _compiled_at_begin := PackedInt64Array()


func _compile_counts() -> PackedInt64Array:
	var out := PackedInt64Array()
	for i in COMPILES.size():
		out.append(int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS + i)))
	return out


func _begin() -> void:
	_compiled_at_begin = _compile_counts()
	_frames.clear()
	_notes.clear()
	_notes_ms.clear()
	if _loads != null:
		_loads.seen.clear()
	_sampling = true


func _end(what: String) -> void:
	_sampling = false
	if _frames.is_empty():
		_say("%s: no frames" % what)
		return
	var sorted := _frames.duplicate()
	sorted.sort()
	var n := sorted.size()
	var total := 0.0
	var late := 0
	var over := 0.0
	for ms: float in sorted:
		total += ms
		if ms > _late_ms:
			late += 1
			over += ms - _budget()
	_say("%-44s %4d frames, p50 %5.1f p99 %6.1f max %7.1f ms | late %3d, %6.0f ms lost" % [what, n,
		sorted[n / 2], sorted[mini(n - 1, int(n * 0.99))], sorted[n - 1], late, over])
	# Of the whole stretch: a frame that made some and was not late is not in the notes below.
	var made := PackedStringArray()
	var counts := _compile_counts()
	for i in COMPILES.size():
		if counts[i] > _compiled_at_begin[i]:
			made.append("%d %s" % [counts[i] - _compiled_at_begin[i], COMPILES[i]])
	_say("    pipelines made: " + ("none" if made.is_empty() else ", ".join(made)))
	for note in _notes:
		_say("    " + note)
	if _loads != null:
		for line: String in _loads.seen:
			_say("    loaded on the main thread: " + line)


## With --main-loads (or "main_loads" in stutter_probe.json): every file read on the main thread while a stretch is
## measured, and the script lines that asked. A format loader is asked about each path before anything reads it and
## turns every one down; what is cached already never gets here. Off by default: the stack is not free.
class MainLoads extends ResourceFormatLoader:
	var seen: PackedStringArray = []

	func _recognize_path(_path: String, _type: StringName) -> bool:
		return OS.get_thread_caller_id() == OS.get_main_thread_id()

	# Asking whether a file exists is not reading it.
	func _exists(_path: String) -> bool:
		return false

	# Noted, and left to the loader whose file it is.
	func _load(path: String, _original: String, _sub_threads: bool, _cache_mode: int) -> Variant:
		var asked := PackedStringArray()
		for trace: ScriptBacktrace in Engine.capture_script_backtraces():
			for i in trace.get_frame_count():
				var file := trace.get_frame_file(i).get_file()
				if file != "stutter_probe.gd" and asked.size() < 5:
					asked.append("%s:%d" % [file, trace.get_frame_line(i)])
		seen.append("%s < %s" % [path, " < ".join(asked)])
		return ERR_SKIP


var _loads: MainLoads = null


func _watch_loads() -> void:
	_loads = MainLoads.new()
	ResourceLoader.add_resource_format_loader(_loads, true)
	_say("recording main-thread loads")


## `--scripts` (with the engine's own -d --ignore-error-breaks): every script function's time over the frame a page
## opens in, or a thing is spawned in, printed by Godot's local profiler as "ACCUMULATED" between these two lines.
var _by_script := false
var _profiling := false


func _scripts(what: String, on: bool) -> void:
	if not _by_script:
		return
	if on:
		_profiling = _script_clicks.is_empty()
		for part: String in _script_clicks:
			_profiling = _profiling or what.contains(part)
	if not _profiling:
		return
	if on:
		_say("SCRIPTS %s (%d scenes scanned for plugs so far)" % [what, ConnectorScan._cache.size()])
	EngineDebugger.profiler_enable(&"scripts", on)
	if not on:
		_say("SCRIPTS END " + what)


func _budget() -> float:
	var xr := XRServer.find_interface("OpenXR")
	if xr != null and xr.is_initialized():
		var rate := float(xr.call("get_display_refresh_rate"))
		if rate > 1.0:
			return 1000.0 / rate
	return 1000.0 / maxf(DisplayServer.screen_get_refresh_rate(), 60.0)


func _controller() -> Node3D:
	for node: Node in get_tree().root.find_children("*", "Node3D", true, false):
		if node.has_method("build_for_picture") and node.has_method("_get_menu"):
			return node
	return null


func _run() -> void:
	var legs := "spawn,tiles,mods"
	var config := DataPaths.media_root("stutter_probe.json")
	if FileAccess.file_exists(config):
		var said: Variant = JSON.parse_string(FileAccess.get_file_as_string(config))
		if said is Dictionary:
			legs = str((said as Dictionary).get("legs", legs))
			_late_ms = float((said as Dictionary).get("late_ms", 0.0))
			_only_spawns = str((said as Dictionary).get("spawns", "")).split(",", false)
			_only_pages = str((said as Dictionary).get("pages", "")).split(",", false)
			_visits = int((said as Dictionary).get("visits", _visits))
			_charge_first = bool((said as Dictionary).get("charge_first", false))
			if bool((said as Dictionary).get("main_loads", false)):
				_watch_loads()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--legs="):
			legs = arg.trim_prefix("--legs=")
		elif arg.begins_with("--spawns="):
			_only_spawns = arg.trim_prefix("--spawns=").split(",", false)
		elif arg.begins_with("--late-ms="):
			_late_ms = float(arg.trim_prefix("--late-ms="))
		elif arg == "--no-pso-save":
			# The control for the pipeline cache's save: never written in play (in memory, never saved).
			ProjectSettings.set_setting("rendering/rendering_device/pipeline_cache/save_chunk_size_mb", 100000.0)
		elif arg.begins_with("--pages="):
			_only_pages = arg.trim_prefix("--pages=").split(",", false)
		elif arg.begins_with("--script-clicks="):
			_script_clicks = arg.trim_prefix("--script-clicks=").split(",", false)
		elif arg.begins_with("--visits="):
			_visits = int(arg.trim_prefix("--visits="))
		elif arg == "--charge-first":
			_charge_first = true
		elif arg == "--main-loads":
			_watch_loads()
		elif arg == "--scripts":
			_by_script = EngineDebugger.is_active()
			if not _by_script:
				_say("--scripts needs the engine started with -d --ignore-error-breaks")
	var ctl: Node3D = null
	for i in 240:
		await _wait(1.0)
		ctl = _controller()
		if ctl != null and LoadingOverlay.owners().is_empty():
			break
	if ctl == null:
		_say("no spawn menu controller")
		_finish(1)
		return
	if _late_ms <= 0.0:
		_late_ms = _budget() * 1.5
	_say("%s %s, %s | xr %s | budget %.1f ms, late over %.1f | debug build %s | %d mods running" % [OS.get_name(),
		OS.get_model_name(), RenderingServer.get_video_adapter_name(), get_tree().root.use_xr, _budget(), _late_ms,
		OS.is_debug_build(), Mods.all_mods().filter(func(r: ModRecord) -> bool: return r.loaded).size()])
	# The first seconds, for as long as the boot's own warm-up runs beside them (ModelWarmer, OutlineShaders).
	_begin()
	await _wait(8.0)
	for i in 40:
		if ModelWarmer._shells_finished and not ModelWarmer._screens_draining and OutlineShaders.is_ready():
			break
		await _wait(1.0)
	_end("room, as it opens")
	_begin()
	await _wait(4.0)
	_end("room, menu closed")
	for leg in legs.split(",", false):
		match leg:
			"spawn": await _leg_spawn(ctl)
			"tiles": await _leg_tiles(ctl)
			"mods": await _leg_mods(ctl)
			"clicks": await _leg_clicks(ctl)
			"power": await _leg_power()
			_: _say("no leg named %s" % leg)
	_say("DONE")
	_finish(0)


# ── spawning ──────────────────────────────────────────────────────────────────

func _spawned() -> Array[Node]:
	return get_tree().get_nodes_in_group("spawned")


## --charge-first (or "charge_first" in the json): the stopwatches stand on the FIRST spawn of a thing, which is the one
## that compiles its shaders on a new install, and not on the third.
var _charge_first := false


func _leg_spawn(ctl: Node3D) -> void:
	for token: String in (_only_spawns if not _only_spawns.is_empty() else PackedStringArray(SPAWNS)):
		var charged := 0 if _charge_first else 2
		for i in 3:
			var before := _spawned()
			if i == charged:
				_profile_start()
			_begin()
			_mark = "the spawn"
			if i < 2:
				_scripts("%s-%s" % [token, ["cold", "warm"][i]], true)
			var t := Time.get_ticks_usec()
			await _spawn(ctl, token)
			var took := (Time.get_ticks_usec() - t) / 1000.0
			await get_tree().process_frame
			await get_tree().process_frame
			if i < 2:
				_scripts(token, false)
			_mark = ""
			await _wait(1.6)
			_end("spawn %s %s (call %.1f ms)" % [token, ["cold", "warm", "third"][i] if i != charged else "charged", took])
			if i == charged:
				_profile_say()
			else:
				await _hover(token, before)
			for node in _spawned():
				if not before.has(node):
					node.queue_free()
			await _wait(0.6)


## One thing through the menu's own path: a token of the menu's, or `rom:<systemid>:<file>`, a game's cartridge or disc
## out of the data root's `roms/<systemid>/`, as its tile spawns it.
func _spawn(ctl: Node3D, token: String) -> void:
	if token.begins_with("rom:"):
		var parts := token.split(":", true, 2)
		var path := DataPaths.media_root("roms/%s/%s" % [parts[1], parts[2]])
		if not FileAccess.file_exists(path):
			_say("no %s: nothing spawned for %s" % [path, token])
			return
		await ctl.call("_on_spawn_cartridge_requested", path, parts[2].get_basename(), parts[1])
		return
	await ctl.call("_on_spawn_requested", token)


## The first time the spawned thing is pointed at: its outline is made then, not as it is built.
func _hover(token: String, before: Array[Node]) -> void:
	for node in _spawned():
		if before.has(node) or not node.has_signal("highlight_updated"):
			continue
		_begin()
		_mark = "the hover"
		var t := Time.get_ticks_usec()
		node.emit_signal("highlight_updated", node, true)
		var took := (Time.get_ticks_usec() - t) / 1000.0
		await _wait(0.5)
		_mark = ""
		node.emit_signal("highlight_updated", node, false)
		var outlines := 0
		for hl: Node in node.find_children("*", "PickableHighlight", true, false):
			outlines += hl.get_child_count()
		_end("first hover %s (call %.1f ms, %d outline nodes)" % [token, took, outlines])
		return


## Every node's making, charged to the script being readied above it, and what
## each listener of node_added took of it.
var _prof: Dictionary = {}
var _prof_count: Dictionary = {}
var _prof_on := false
var _prof_last := 0
var _prof_frame := -1
## [signal, stopwatch, listener] of what stands behind a stopwatch now. They come off again with the profile: left on,
## they were 8 ms of every later TV on a desktop, in the numbers this probe is for.
var _prof_wired: Array = []
var _prof_gaps := PackedStringArray()
var _prof_at := ""


func _profile_start() -> void:
	_prof.clear()
	_prof_count.clear()
	_prof_gaps.clear()
	_prof_on = true
	_prof_frame = -1
	_time_listeners(get_tree(), &"node_added", true)
	var made := func(n: Node) -> void:
		if n is Control:
			return
		_charge("made in " + _maker(n))
		if not n.is_node_ready():
			n.ready.connect(func() -> void: _charge("ready " + _named(n)), CONNECT_ONE_SHOT)
	get_tree().node_added.connect(made)
	_prof_wired.append([get_tree().node_added, made, Callable()])


func _charge(what: String) -> void:
	var now := Time.get_ticks_usec()
	var frame := Engine.get_process_frames()
	if frame == _prof_frame:
		_prof[what] = int(_prof.get(what, 0)) + now - _prof_last
		_prof_count[what] = int(_prof_count.get(what, 0)) + 1
		# A long wait for one node: who was at work. The lines it had got to, and the ones the node before was made at.
		if now - _prof_last > 2000:
			_prof_gaps.append("%5.1f ms before %s: %s  (after %s)" % [(now - _prof_last) / 1000.0, what, _asked(), _prof_at])
	_prof_at = _asked()
	_prof_frame = frame
	_prof_last = Time.get_ticks_usec()


## The script lines at work now, innermost first.
static func _asked() -> String:
	var out := PackedStringArray()
	for trace: ScriptBacktrace in Engine.capture_script_backtraces():
		for i in trace.get_frame_count():
			var file := trace.get_frame_file(i).get_file()
			if file != "stutter_probe.gd" and out.size() < 4:
				out.append("%s:%d" % [file, trace.get_frame_line(i)])
	return " < ".join(out)


static func _named(n: Node) -> String:
	var script := n.get_script() as Script
	return n.get_class() + ("" if script == null else " " + script.resource_path.get_file())


static func _maker(n: Node) -> String:
	var up := n.get_parent()
	while up != null:
		var script := up.get_script() as Script
		if script != null and not up.is_node_ready() and not script.resource_path.is_empty():
			return script.resource_path.get_file()
		up = up.get_parent()
	return "later: %s under %s" % [_named(n), _named(n.get_parent()) if n.get_parent() != null else "-"]


func _profile_say() -> void:
	_prof_on = false
	for wired: Array in _prof_wired:
		(wired[0] as Signal).disconnect(wired[1] as Callable)
		if (wired[2] as Callable).is_valid():
			(wired[0] as Signal).connect(wired[2] as Callable)
	_prof_wired.clear()
	var names := _prof.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return int(_prof[a]) > int(_prof[b]))
	var total := 0
	var nodes := 0
	for name: String in names:
		total += int(_prof[name])
		nodes += int(_prof_count[name]) if name.begins_with("made") or name.begins_with("listener") else 0
	_say("    charged %.1f ms" % (total / 1000.0))
	for name: String in names.slice(0, 14):
		_say("      %7.1f ms x%-4d %s" % [int(_prof[name]) / 1000.0, int(_prof_count[name]), name])
	for gap in _prof_gaps:
		_say("      gap %s" % gap)


## Put each listener of `sig` behind a stopwatch, in the order they had. For
## node_added (`prof`) into the profile, else into the frame's own costs.
func _time_listeners(from: Object, sig: StringName, prof := false) -> void:
	for held: Dictionary in from.get_signal_connection_list(sig):
		var heard := held["callable"] as Callable
		var flags := int(held["flags"])
		if flags & CONNECT_ONE_SHOT or flags & CONNECT_DEFERRED:
			continue
		var owner := heard.get_object()
		var script := owner.get_script() as Script if owner != null else null
		var said := "%s: %s.%s" % [sig, script.resource_path.get_file() if script != null else str(owner), heard.get_method()]
		from.disconnect(sig, heard)
		var arity := 0
		for one: Dictionary in from.get_signal_list():
			if str(one["name"]) == sig:
				arity = (one["args"] as Array).size()
		var timed := func(args: Array) -> void:
			if not heard.is_valid():
				return
			var t := Time.get_ticks_usec()
			heard.callv(args.slice(0, arity))
			var took := Time.get_ticks_usec() - t
			if prof:
				if _prof_on:
					var name := "listener " + said
					_prof[name] = int(_prof.get(name, 0)) + took
					_prof_count[name] = int(_prof_count.get(name, 0)) + 1
					_prof_last += took
			else:
				_heard[said] = float(_heard.get(said, 0.0)) + took / 1000.0
		var watch := heard
		match arity:
			0: watch = func() -> void: timed.call([])
			1: watch = func(a: Variant) -> void: timed.call([a])
			2: watch = func(a: Variant, b: Variant) -> void: timed.call([a, b])
			3: watch = func(a: Variant, b: Variant, c: Variant) -> void: timed.call([a, b, c])
			4: watch = func(a: Variant, b: Variant, c: Variant, d: Variant) -> void: timed.call([a, b, c, d])
		from.connect(sig, watch)
		if prof:
			_prof_wired.append([Signal(from, sig), watch, heard])


# ── 3D tiles ──────────────────────────────────────────────────────────────────

func _open_menu(ctl: Node3D) -> SpawnMenu2D:
	if not (ctl.get("_viewport_node") as Node3D).visible:
		_scripts("menu", true)
		ctl.call("_show_menu")
		await get_tree().process_frame
		await get_tree().process_frame
		_scripts("menu", false)
		await _wait(2.0)
	return ctl.call("_get_menu") as SpawnMenu2D


func _pick_tab(menu: Control, title: String) -> void:
	for node: Node in menu.find_children("*", "TabContainer", true, false):
		var tabs := node as TabContainer
		if not tabs.is_visible_in_tree():
			continue
		for i in tabs.get_tab_count():
			if tabs.get_tab_title(i) == title:
				tabs.current_tab = i
				return
	_say("no tab named %s" % title)


## [what, round, the call's own ms, the longest frame, ms lost over the budget] of each click.
var _clicks: Array = []
## `--pages=SPAWN,CORES`: only those pages of the clicks leg (a name not on the rail: SYSTEMS, GAMES, the open pages).
var _only_pages := PackedStringArray()
var _visits := 2
## `--script-clicks=CONTROLS (2),BIOS`: only these clicks are profiled by `--scripts` (the printing is ~10 s a click).
var _script_clicks := PackedStringArray()


func _on_route(page: String) -> bool:
	return _only_pages.is_empty() or _only_pages.has(page)


## One click: `act` is what the control's own signal runs. The frame it lands in and the next 0.8 s are timed.
func _click(what: String, turn: int, act: Callable) -> void:
	_begin()
	_mark = what
	_scripts("%s (%d)" % [what, turn], true)
	var t := Time.get_ticks_usec()
	act.call()
	var took := (Time.get_ticks_usec() - t) / 1000.0
	await get_tree().process_frame
	await get_tree().process_frame
	_scripts(what, false)
	_mark = "after"
	await _wait(0.8)
	_mark = ""
	var worst := 0.0
	var lost := 0.0
	for ms: float in _frames:
		worst = maxf(worst, ms)
		lost += maxf(0.0, ms - _budget())
	_clicks.append([what, turn, took, worst, lost])
	_end("click %d %s (call %.1f ms)" % [turn, what, took])


## The menu's TabContainers on the page showing that are not inside another one's hidden tab.
func _shown_tabs(menu: Control) -> TabContainer:
	for node: Node in menu.find_children("*", "TabContainer", true, false):
		if (node as TabContainer).is_visible_in_tree():
			return node as TabContainer
	return null


const CLICK_SYSTEMS := ["nes", "psx", "snes"]
const CLICK_GAMES := ["nes", "gba", "psx", "arcade"]


## A handheld's screen as it first lights up, both ways it can: what ModelWarmer.warm_screens_of compiles ahead.
func _leg_power() -> void:
	var tex := ImageTexture.create_from_image(Image.create(240, 160, false, Image.FORMAT_RGBA8))
	var model := SystemModelRegistry.instantiate(SystemModelRegistry.row_for("game_boy_advance"))
	get_tree().current_scene.add_child(model)
	var eye := get_viewport().get_camera_3d()
	model.global_transform = eye.global_transform * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0, -0.35))
	await _wait(3.0)
	for look: Array in model.call("powered_on_screens", tex):
		_begin()
		(look[0] as MeshInstance3D).material_override = look[1]
		await _wait(1.5)
		_end("Game Boy Advance on: %s" % look[2])
	model.queue_free()


func _leg_clicks(ctl: Node3D) -> void:
	_late_shown = 4
	for turn in range(1, _visits + 1):
		await _click("open the menu", turn, func() -> void: ctl.call("_show_menu"))
		var menu := ctl.call("_get_menu") as SpawnMenu2D
		await _wait(1.0)
		for page: Dictionary in menu.nav_pages():
			var label := str(page["label"])
			if not _on_route(label):
				continue
			await _click("page " + label, turn, func() -> void: (page["button"] as BaseButton).pressed.emit())
			var tabs := _shown_tabs(menu)
			if tabs == null:
				continue
			for i in tabs.get_tab_count():
				if i != tabs.current_tab:
					await _click("%s > %s" % [label, tabs.get_tab_title(i)], turn, func() -> void: tabs.current_tab = i)
			await _click("%s > back to %s" % [label, tabs.get_tab_title(0)], turn, func() -> void: tabs.current_tab = 0)
		menu.show_page("spawn")
		var view := menu.spawn_view()
		await _wait(0.6)
		for id: String in CLICK_SYSTEMS if _on_route("SYSTEMS") else []:
			await _click("Systems > open %s" % id, turn, func() -> void: view._systems_browser.open_system(id))
			await _wait(1.0)
			await _click("Systems > back from %s" % id, turn, func() -> void: view._systems_browser.show_home())
		_pick_tab(menu, "Games")
		await _wait(0.6)
		for id: String in CLICK_GAMES if _on_route("GAMES") else []:
			await _click("Games > open %s" % id, turn, func() -> void: view._cartridges_browser.open_system(id))
			await _wait(1.0)
			_say("    %d rows" % (view._romm_rows as Array).size())
			await _click("Games > back from %s" % id, turn, func() -> void: view._cartridges_browser.show_home())
		_pick_tab(menu, "Systems")
		await _wait(0.6)
		await _click("close the menu", turn, func() -> void: ctl.call("_hide_menu"))
		await _wait(1.0)
	_clicks.sort_custom(func(a: Array, b: Array) -> bool: return float(a[3]) > float(b[3]))
	for row: Array in _clicks:
		_say("CLICK worst %7.1f ms | call %7.1f | lost %6.0f | visit %d | %s" % [row[3], row[2], row[4], row[1], row[0]])


func _leg_tiles(ctl: Node3D) -> void:
	_begin()
	var menu := await _open_menu(ctl)
	_end("the menu opening")
	var view := menu.spawn_view()
	menu.show_page("spawn")
	await _wait(0.5)
	_pick_tab(menu, "Systems")
	await _wait(1.0)
	_begin()
	await _wait(4.0)
	_end("Systems tab, at rest")
	for systemid: String in PAGES:
		_mark = "opening"
		_begin()
		_scripts(systemid, true)
		view._systems_browser.open_system(systemid)
		await get_tree().process_frame
		_mark = ""
		await get_tree().process_frame
		_scripts(systemid, false)
		await _wait(8.0)
		_end("%s page filling" % systemid)
		_say("    baker %s" % str(view._thumbs.stats()))
		_begin()
		await _wait(4.0)
		_end("%s page at rest" % systemid)


# ── mods ──────────────────────────────────────────────────────────────────────

func _leg_mods(ctl: Node3D) -> void:
	Modio.client.base_url = SERVER + "/v1"
	Modio.client.consent.state_path = "user://stutter_consent.json"
	Modio.client.consent.grant("probe")
	AppPrefs.mods_auto_install = true
	_time_listeners(Mods, &"mods_changed")
	for sig in [&"job_queued", &"job_started", &"job_progress", &"job_finished"]:
		_time_listeners(Modio.downloader, sig)
	for sig in [&"job_changed", &"summary_changed", &"noted"]:
		_time_listeners(Activity, sig)
	var hook := Modio.downloader.install_hook
	# Three arguments, as ModReviews.stage has: with two the downloader vets on this thread.
	Modio.downloader.install_hook = func(path: String, source: Dictionary, vetted: Dictionary = {}) -> Dictionary:
		var t := Time.get_ticks_usec()
		var out: Dictionary = hook.call(path, source, vetted)
		_heard["install hook"] = (Time.get_ticks_usec() - t) / 1000.0
		return out
	var menu := await _open_menu(ctl)
	var view: SpawnMenuModsView = menu.get("_mods_view")
	_begin()
	_mark = "the MODS page opening"
	_scripts("mods-page", true)
	menu.show_page("mods")
	for i in 4:
		await get_tree().process_frame
	_scripts("mods-page", false)
	await _wait(6.0)
	_mark = ""
	_end("MODS page opening")
	var wanted: Array = view._mods.filter(func(m: Dictionary) -> bool:
		return _installable(view, m))
	_say("%d mods in the catalogue, %d of them not installed, %d installed" % [view._mods.size(), wanted.size(),
		Mods.all_mods().size()])
	_begin()
	await _wait(3.0)
	_end("Browse at rest")
	for place in ["Browse", "Installed", "menu closed"]:
		if place == "Installed":
			_begin()
			_scripts("installed-page", true)
			_pick_tab(menu, "Installed")
			for i in 4:
				await get_tree().process_frame
			_scripts("installed-page", false)
			await _wait(3.0)
			_end("the Installed page opening")
		elif place == "menu closed":
			ctl.call("_hide_menu")
			await _wait(1.0)
		for i in INSTALLS_EACH:
			if wanted.is_empty():
				_say("no pack left to install")
				return
			await _install(view, wanted.pop_front(), place)


func _installable(view: SpawnMenuModsView, mod: Dictionary) -> bool:
	return Mods.find_by_source("modio_id", int(mod["id"])) == null \
		and Mods.mod(str(mod.get("file_name", "")).get_basename()) == null and view.downloader != null


func _install(view: SpawnMenuModsView, mod: Dictionary, place: String) -> void:
	var key := "modio-%d" % int(mod["id"])
	var ended := [false]
	var on_end := func(k: String, _ok: bool, _error: String, _result: Dictionary) -> void:
		if k == key:
			ended[0] = true
	Modio.downloader.job_finished.connect(on_end)
	_begin()
	_mark = "downloading"
	view._download(mod)
	var give_up := Time.get_ticks_msec() + 90000
	while not ended[0] and Time.get_ticks_msec() < give_up:
		await get_tree().process_frame
	_end("%s: %s (%s) coming down" % [place, mod["name"], ByteSize.human(int(mod["file_size"]))])
	_begin()
	_mark = "installing"
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	_mark = "after"
	await _wait(2.5)
	_mark = ""
	_end("%s: %s installing" % [place, mod["name"]])
	Modio.downloader.job_finished.disconnect(on_end)


func _finish(code: int) -> void:
	var file := FileAccess.open("user://stutter.txt", FileAccess.WRITE)
	if file != null:
		file.store_string("\n".join(_lines) + "\n")
		file.close()
	get_tree().quit(code)
