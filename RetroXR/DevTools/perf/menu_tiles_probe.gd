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
		var driver := Node.new()
		driver.name = "MenuTilesProbe"
		driver.set_script(get_script())
		driver.set("_driver", true)
		get_tree().root.add_child.call_deferred(driver)
		get_tree().change_scene_to_file.call_deferred("res://Scenes/BootScene.tscn")
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	AppPrefs.show_welcome = false
	get_tree().create_timer(420.0).timeout.connect(func() -> void:
		_say("TIMEOUT")
		_finish(1))
	_run()


func _process(delta: float) -> void:
	if not _sampling:
		return
	_frames.append(delta * 1000.0)
	var rid := get_tree().root.get_viewport_rid()
	_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid)
		+ RenderingServer.get_frame_setup_time_cpu())
	_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## Sample `seconds` of frames and say what they were.
func _measure(what: String, seconds: float, each_frame := Callable()) -> void:
	_frames.clear()
	_cpu.clear()
	_gpu.clear()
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
	var budget := 1000.0 / maxf(DisplayServer.screen_get_refresh_rate(), 60.0)
	var late := 0
	for ms: float in sorted:
		if ms > budget * 1.5:
			late += 1
	_say("%-34s fps %5.1f | frame ms mean %5.2f p50 %5.2f p95 %5.2f p99 %5.2f max %6.2f | late %d of %d | render cpu %5.2f gpu %5.2f ms | draws %d prims %dk" % [
		what, 1000.0 / maxf(mean, 0.001), mean, sorted[n / 2], sorted[int(n * 0.95)],
		sorted[mini(n - 1, int(n * 0.99))], sorted[n - 1], late, n, _mean(_cpu), _mean(_gpu),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0)])
	if MenuTileStage.stat_places > 0:
		_say("%-34s placed %d times in %d frames: %.2f ms each, worst %.2f" % ["", MenuTileStage.stat_places, n,
			MenuTileStage.stat_place_ms / MenuTileStage.stat_places, MenuTileStage.stat_place_worst_ms])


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


func _finish(code: int) -> void:
	var file := FileAccess.open("user://tiles_perf.txt", FileAccess.WRITE)
	if file != null:
		file.store_string("\n".join(_lines) + "\n")
		file.close()
	get_tree().quit(code)
