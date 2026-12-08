## What the menu's 3D tiles cost, in the real room, on whatever device runs it.
##
## Boots the game as a player's launch does (BootScene), waits for the room,
## opens the spawn menu, and on a few pages of tiles measures frames with the
## live 3D tiles OFF (flat pictures) and then ON: while their things are being
## built, standing at rest, with one pointed at (lifted and turning), and
## scrolling. Frame times are the main loop's own; the render times are the
## root viewport's as the renderer measures them (CPU and GPU).
##
## Nothing boots it: it is the launched scene of a probe-only export
## (docs/dev/quest-device.md, feature `tilesprobe`, package ...tilesprobe), or
## a windowed desktop run:
##
##     "$godot" --path RetroXR res://DevTools/perf/menu_tiles_probe.tscn
##
## A fresh install has no ROMs and no mods: the pages are the game's own things
## (a system's page, the Power tab, Furniture). Game tiles are not measured.
## Prints [tileperf] lines, leaves them in user://tiles_perf.txt, and quits.
## The player's prefs are changed in memory only.
extends Node

## Place the second page's things without drawing them: the control leg that told the drawing of a new thing
## (about half the late frames while a page filled, 2026-11-28) from the rest.
const HIDE_SECOND_PAGE := false

const PAGES: Array = [
	["system", "nes"],
	["tabs", ["Power"]],
	["tabs", ["Furniture"]],
]

var _lines: PackedStringArray = PackedStringArray()
var _frames: PackedFloat32Array = PackedFloat32Array()
var _cpu: PackedFloat32Array = PackedFloat32Array()
var _gpu: PackedFloat32Array = PackedFloat32Array()
var _sampling := false
var _driver := false


func _say(text: String) -> void:
	_lines.append(text)
	print("[tileperf] " + text)


func _ready() -> void:
	if not _driver:
		# The launched scene: leave a driver on the root, which outlives every
		# scene change, and boot as a launch does.
		# Live 3D on from the start, as a player has it: the probe switches it off for its flat legs, and a run cut
		# short in one of them left it off, so the menu prepared nothing behind the boot curtain.
		AppPrefs.menu_live_3d = true
		var driver := Node.new()
		driver.name = "MenuTilesProbe"
		driver.set_script(get_script())
		driver.set("_driver", true)
		get_tree().root.add_child.call_deferred(driver)
		get_tree().change_scene_to_file.call_deferred("res://Scenes/BootScene.tscn")
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	# First of every node each frame, so the stamps below bracket the frame's script work.
	process_priority = -100000
	MenuFrameCosts.on = true
	process_physics_priority = -100000
	# And a node LAST of every node: the two stamps bracket every _process of the frame. (Not the draw signals: with
	# the renderer on its own thread they come from it, at times that are not this frame's.)
	# The frame's process_frame signal: what is resumed on it (every awaiting coroutine) runs after this stamp and
	# before the nodes' _process, so "physics now" splits into the physics steps and those coroutines.
	get_tree().process_frame.connect(func() -> void: _t_pf = Time.get_ticks_usec())
	var last := EndStamp.new()
	last.probe = self
	last.process_priority = 100000
	last.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(last)
	AppPrefs.show_welcome = false
	get_tree().create_timer(420.0).timeout.connect(func() -> void:
		_say("TIMEOUT")
		_finish(1))
	_run()


## Main-thread stamps: the first physics step of a frame, this node's _process (first of all) and EndStamp's (last).
## Physics is the steps up to this _process; scripts every node's _process; "other" the rest of the frame: what is
## deferred to the frame's end, the menu's GUI, sending the frame to be drawn and waiting on the headset.
class EndStamp extends Node:
	var probe: Node = null

	func _process(_delta: float) -> void:
		probe.set("_t_end", Time.get_ticks_usec())


var _t_phys := 0
var _t_pf := 0
var _phys_this_frame := false
var _t_proc := 0
var _t_end := 0
var _scripts_ms := 0.0
var _draw_ms := 0.0
var _split := ""
var _scr: PackedFloat32Array = PackedFloat32Array()
var _drw: PackedFloat32Array = PackedFloat32Array()


func _physics_process(_delta: float) -> void:
	if not _phys_this_frame:
		_phys_this_frame = true
		_t_phys = Time.get_ticks_usec()


func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	var phys_ms := (now - _t_phys) / 1000.0 if _phys_this_frame else 0.0
	# The frame that just ended: its scripts, and what else it held; then this frame's physics.
	_scripts_ms = (_t_end - _t_proc) / 1000.0 if _t_end >= _t_proc else 0.0
	_draw_ms = (now - _t_end) / 1000.0 - phys_ms
	var resumed_ms := (now - _t_pf) / 1000.0 if _t_pf > 0 and _t_pf <= now and now - _t_pf < 1000000 else 0.0
	_split = "scripts %4.1f other %4.1f | physics now %4.1f (resumed %4.1f)" % [_scripts_ms, _draw_ms, phys_ms, resumed_ms]
	var costs := MenuFrameCosts.take()
	if not costs.is_empty():
		_split += " [%s]" % costs
	_phys_this_frame = false
	# The frame's length by the wall clock, not `delta`: delta is smoothed toward the refresh rate and hides a
	# frame that ran long.
	var wall_ms := (now - _t_proc) / 1000.0 if _t_proc > 0 else delta * 1000.0
	_t_proc = now
	if not _sampling:
		return
	_scr.append(_scripts_ms)
	_drw.append(_draw_ms)
	_frames.append(wall_ms)
	_note_frame(wall_ms)
	# Asking the renderer anything waits for its thread: only now and then, or the probe makes the stalls it counts.
	_asks += 1
	if _asks % 36 == 0:
		var rid := get_tree().root.get_viewport_rid()
		_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid)
			+ RenderingServer.get_frame_setup_time_cpu())
		_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))


var _asks := 0


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## What each late frame had in it: the main thread's process and physics time, the pipelines compiled while drawing
## (a stall) and in the background, and the thing the baker last handed over if that was this frame or the one before.
var _late_notes: PackedStringArray = PackedStringArray()
var _pipes_draw := -1
var _pipes_spec := -1
var _pipes_other := -1
var _prev_note := ""


func _note_frame(ms: float) -> void:
	var note := _split
	var age := Engine.get_process_frames() - MenuThumbBaker.last_step_frame
	if age <= 2:
		note += " | handed over %d frames ago: %s" % [age, MenuThumbBaker.last_step]
	var landed := Engine.get_process_frames() - MenuThumbBaker.last_copy_frame
	if landed <= 4:
		note += " | a copy landed %d frames ago" % landed
	var budget := _frame_budget()
	# On a desk nothing is late: XENU_TILEPERF_SCRIPTS_MS notes every frame whose scripts took longer instead.
	var by_scripts := float(OS.get_environment("XENU_TILEPERF_SCRIPTS_MS")) if OS.has_environment("XENU_TILEPERF_SCRIPTS_MS") else 0.0
	var noted := _scripts_ms > by_scripts if by_scripts > 0.0 else ms > budget * 1.5
	if noted and _late_notes.size() < 30:
		# Pipelines compiled since the last late frame (or the measure's start): asked only now, as asking waits on
		# the renderer's thread.
		var pipes := _pipelines()
		note += " | pipelines since: draw +%d spec +%d other +%d" % [pipes[0] - _pipes_at[0], pipes[1] - _pipes_at[1],
			pipes[2] - _pipes_at[2]]
		_pipes_at = pipes
		_late_notes.append("late %5.1f ms | %s || before: %s" % [ms, note, _prev_note])
	_prev_note = note


var _pipes_at: Array = [0, 0, 0]


static func _pipelines() -> Array:
	return [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH)
			+ RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE)
			+ RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS)]


## Sample `seconds` of frames and say what they were.
func _measure(what: String, seconds: float, each_frame := Callable()) -> void:
	_frames.clear()
	_cpu.clear()
	_gpu.clear()
	_late_notes.clear()
	_pipes_at = _pipelines()
	_scr.clear()
	_drw.clear()
	MenuTileStage.stat_places = 0
	MenuTileStage.stat_place_ms = 0.0
	MenuTileStage.stat_place_worst_ms = 0.0
	_sampling = true
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		if each_frame.is_valid():
			each_frame.call()
		await get_tree().process_frame
	_sampling = false
	var sorted := _frames.duplicate()
	sorted.sort()
	var n := sorted.size()
	if n == 0:
		_say("%s: no frames" % what)
		return
	var total := 0.0
	for ms: float in sorted:
		total += ms
	var mean := total / n
	var budget := _frame_budget()
	var late := 0
	for ms: float in sorted:
		if ms > budget * 1.5:
			late += 1
	_say("%-34s fps %5.1f | frame ms mean %5.2f p50 %5.2f p95 %5.2f p99 %5.2f max %6.2f | late %d of %d | render cpu %5.2f gpu %5.2f ms | draws %d prims %dk" % [
		what, 1000.0 / maxf(mean, 0.001), mean, sorted[n / 2], sorted[int(n * 0.95)],
		sorted[mini(n - 1, int(n * 0.99))], sorted[n - 1], late, n, _mean(_cpu), _mean(_gpu),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0)])
	var scr_sorted := _scr.duplicate()
	scr_sorted.sort()
	var drw_sorted := _drw.duplicate()
	drw_sorted.sort()
	if scr_sorted.size() > 0:
		_say("%-34s main thread: scripts mean %.2f p95 %.2f max %.2f | other mean %.2f p95 %.2f max %.2f" % ["",
			_mean(_scr), scr_sorted[int(scr_sorted.size() * 0.95)], scr_sorted[-1],
			_mean(_drw), drw_sorted[int(drw_sorted.size() * 0.95)], drw_sorted[-1]])
	for line in _late_notes:
		_say("    " + line)
	if MenuTileStage.stat_places > 0:
		_say("%-34s placed %d times in %d frames: %.2f ms each, worst %.2f" % ["", MenuTileStage.stat_places, n,
			MenuTileStage.stat_place_ms / MenuTileStage.stat_places, MenuTileStage.stat_place_worst_ms])


## A frame's time at the rate frames are shown: the headset's when there is one (the screen's says 90 on a Quest
## running at 72).
func _frame_budget() -> float:
	var xr := XRServer.find_interface("OpenXR")
	if xr != null and xr.is_initialized():
		var rate := float(xr.call("get_display_refresh_rate"))
		if rate > 1.0:
			return 1000.0 / rate
	return 1000.0 / maxf(DisplayServer.screen_get_refresh_rate(), 60.0)


static func _mean(values: PackedFloat32Array) -> float:
	if values.is_empty():
		return 0.0
	var total := 0.0
	for v: float in values:
		total += v
	return total / values.size()


## The spawn menu's controller: found by what it answers, it has no class name.
func _controller() -> Node3D:
	for node: Node in get_tree().root.find_children("*", "Node3D", true, false):
		if node.has_method("build_for_picture") and node.has_method("_get_menu"):
			return node
	return null


func _pick_tab(menu: Control, title: String) -> bool:
	for node: Node in menu.find_children("*", "TabContainer", true, false):
		var tabs := node as TabContainer
		if not tabs.is_visible_in_tree():
			continue
		for i in tabs.get_tab_count():
			if tabs.get_tab_title(i) == title:
				tabs.current_tab = i
				return true
	return false


func _stages(view: SpawnMenuSpawnView) -> Array:
	var out: Array = []
	for id: int in view._spawn_stages:
		var one: Variant = view._spawn_stages[id]
		if is_instance_valid(one):
			out.append(one)
	return out


func _standing(view: SpawnMenuSpawnView) -> int:
	var n := 0
	for stage: MenuTileStage in _stages(view):
		for key: String in stage._things:
			var thing := (stage._things[key] as Dictionary)["thing"] as Node3D
			if is_instance_valid(thing) and thing.visible:
				n += 1
	return n


func _open(menu: SpawnMenu2D, view: SpawnMenuSpawnView, page: Array) -> String:
	menu.show_page("spawn")
	await _wait(0.3)
	if str(page[0]) == "system":
		_pick_tab(menu, "Systems")
		await _wait(0.3)
		view._systems_browser.open_system(str(page[1]))
		return "system %s" % page[1]
	for title: String in page[1]:
		if not _pick_tab(menu, title):
			_say("no tab named %s" % title)
		await _wait(0.3)
	return " > ".join(PackedStringArray(page[1]))


func _run() -> void:
	_say("device %s %s | renderer %s | refresh %.0f Hz | xr %s" % [OS.get_name(), OS.get_model_name(),
		RenderingServer.get_current_rendering_method(), DisplayServer.screen_get_refresh_rate(),
		get_tree().root.use_xr])
	# The room: its menu controller exists, and nothing is loading any more.
	var ctl: Node3D = null
	var waited := 0.0
	while waited < 240.0:
		await _wait(1.0)
		waited += 1.0
		ctl = _controller()
		if ctl != null and LoadingOverlay.owners().is_empty():
			break
	if ctl == null:
		_say("no spawn menu controller after %.0f s" % waited)
		_finish(1)
		return
	_say("room ready after %.0f s | xr %s" % [waited, get_tree().root.use_xr])
	await _wait(6.0)
	RenderingServer.viewport_set_measure_render_time(get_tree().root.get_viewport_rid(), true)
	await _measure("room, menu closed", 5.0)

	if not (ctl.get("_viewport_node") as Node3D).visible:
		ctl.call("_show_menu")
	await _wait(2.0)
	var menu := ctl.call("_get_menu") as SpawnMenu2D
	if menu == null:
		_say("the menu did not open")
		_finish(1)
		return
	var view := menu.spawn_view()
	var saved_3d: bool = AppPrefs.menu_live_3d
	# XENU_TILEPERF_SHOT=<png>: as a player has it (live 3D on throughout, no measuring), open the
	# Power tab, give its things time to stand, and save what the window shows.
	var shot := OS.get_environment("XENU_TILEPERF_SHOT")
	if not shot.is_empty():
		# XENU_TILEPERF_SHOT_SYSTEM=<systemid>: that system's page instead of Power.
		var shot_system := OS.get_environment("XENU_TILEPERF_SHOT_SYSTEM")
		await _open(menu, view, ["system", shot_system] if not shot_system.is_empty() else ["tabs", ["Power"]])
		await _wait(15.0)
		_say("shot: %d things standing" % _standing(view))
		var img := get_viewport().get_texture().get_image()
		img.save_png(shot)
		_say("shot saved to %s" % shot)
		# XENU_TILEPERF_SHOT_CAMEO=<name>|any: then the robot gamer's cameo at once, a
		# shot every quarter second while it plays (<shot>_cameo_NN.png).
		var cameo := OS.get_environment("XENU_TILEPERF_SHOT_CAMEO")
		if not cameo.is_empty():
			var pick := -1
			var cameos: Array = preload("res://Scripts/UI/spawn_menu/tile_cameo_variants.gd").ALL
			for n in cameos.size():
				if str((cameos[n] as Dictionary)["name"]) == cameo:
					pick = n
			MenuTileStage.cameo_now(pick)
			for n in 18:
				await _wait(0.25)
				get_viewport().get_texture().get_image().save_png(
					shot.get_basename() + "_cameo_%02d.png" % n)
			_say("cameo shots saved")
		_finish(0)
		return

	# Feature `artprobe` (a Quest export of the player's own app, performance.md "A game's art"): the PlayStation
	# games page with the player's ROMs and art, live 3D on, and what its art costs as this device holds it.
	if OS.has_feature("artprobe"):
		await _art_page(menu, view)
		return

	for page: Array in PAGES:
		# Flat pictures first: the page's own cost, and its pictures made or read.
		AppPrefs.menu_live_3d = false
		for stage: MenuTileStage in _stages(view):
			stage.place()
		var name: String = await _open(menu, view, page)
		await _wait(1.0)
		AppPrefs.menu_live_3d = true
		# Its flat pictures are made by the same baker: let it finish them with
		# no stage taking the things, so the 3D leg does not pay for them.
		AppPrefs.menu_live_3d = false
		await _measure("%s | flat, settling" % name, 6.0)
		await _measure("%s | flat, at rest" % name, 5.0)
		await _measure("%s | flat, scrolling" % name, 4.0, func() -> void:
			menu.scroll_active(sin(Time.get_ticks_msec() / 400.0) * 14.0))

		# Live: leave the page and come back, so its tiles are made with 3D on.
		AppPrefs.menu_live_3d = true
		menu.show_page("options")
		await _wait(0.5)
		var t0 := Time.get_ticks_msec()
		# The second page's things are placed and never drawn: what the late frames
		# of the first page's building are, the drawing of new things or the rest.
		MenuTileStage.debug_hide_things = HIDE_SECOND_PAGE and PAGES.find(page) == 1
		if MenuTileStage.debug_hide_things:
			_say("%s: its things are placed and not drawn (the control leg)" % str(page[1]))
		name = await _open(menu, view, page)
		await _measure("%s | 3D, building" % name, 10.0)
		var before := -1
		while Time.get_ticks_msec() - t0 < 40000:
			var now := _standing(view)
			if now == before and now > 0:
				break
			before = now
			await _wait(2.0)
		_say("%s | 3D: %d things standing after %.1f s, baker %s" % [name, _standing(view),
			(Time.get_ticks_msec() - t0) / 1000.0, str(view._thumbs.stats())])
		await _measure("%s | 3D, at rest" % name, 5.0)
		var hovered := false
		for stage: MenuTileStage in _stages(view):
			for tile: Control in stage._live_tiles():
				var key := str((stage._tiles[tile] as Dictionary)["key"])
				if not hovered and stage._things.has(key) and tile.is_visible_in_tree():
					stage.hover(tile, true)
					hovered = true
					await _measure("%s | 3D, one pointed at" % name, 4.0)
					stage.hover(tile, false)
		await _measure("%s | 3D, scrolling" % name, 4.0, func() -> void:
			menu.scroll_active(sin(Time.get_ticks_msec() / 400.0) * 14.0))
	AppPrefs.menu_live_3d = saved_3d
	_say("static memory %.0f MiB | video memory %.0f MiB" % [
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	_say("DONE")
	_finish(0)


## The systems the art page visits: cases (discs) and cartridges, whichever the device has games and art for.
const ART_SYSTEMS := ["ps2", "gc", "segacd", "wiiu", "gb", "gba", "n64", "genesis", "psx"]


func _art_page(menu: SpawnMenu2D, view: SpawnMenuSpawnView) -> void:
	AppPrefs.menu_live_3d = true
	for systemid: String in ART_SYSTEMS:
		if RomLibrary.rom_dir_for_system(systemid).is_empty() 				or not DirAccess.dir_exists_absolute(RomLibrary.rom_dir_for_system(systemid)):
			continue
		menu.show_page("spawn")
		await _wait(0.3)
		if not _pick_tab(menu, "Games"):
			_say("art: no Games tab")
			_finish(1)
			return
		await _wait(0.5)
		var t0 := Time.get_ticks_msec()
		view._cartridges_browser.open_system(systemid)
		var stage: Node3D = null
		var before := -1
		while Time.get_ticks_msec() - t0 < 60000:
			await _wait(3.0)
			stage = view._game_tiles._stage
			var now: int = stage._things.size() if stage != null else 0
			if now == before and now > 0 and int(view._thumbs.stats().get("waiting", 0)) == 0:
				break
			before = now
		if stage == null:
			_say("art %s: no stage on its games page" % systemid)
			continue
		_say("art %s: %d things after %.1f s, baker %s" % [systemid, stage._things.size(),
			(Time.get_ticks_msec() - t0) / 1000.0, str(view._thumbs.stats())])
		(load("res://DevTools/room/game_menu_probe.gd") as GDScript).call("count_textures", stage,
			"[tileperf] " + systemid)
		await _measure("%s games | 3D, at rest" % systemid, 4.0)
	_say("static memory %.0f MiB | video memory %.0f MiB | textures %.0f MiB" % [
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0])
	_say("DONE")
	_finish(0)


func _finish(code: int) -> void:
	var file := FileAccess.open("user://tiles_perf.txt", FileAccess.WRITE)
	if file != null:
		file.store_string("\n".join(_lines) + "\n")
		file.close()
	get_tree().quit(code)
