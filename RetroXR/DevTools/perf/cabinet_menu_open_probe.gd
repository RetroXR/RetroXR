## How long a cabinet's Tab menu takes to open, and which part of it: NEEDS the player's installed cores (not a suite).
## Builds an arcade cabinet with a board in it, switched OFF (the attract case: no core runs), then opens and shuts the
## Tab menu several times, timing the open call and the frames after it, then each of the panel's reads on its own.
##
##   "$godot" --path RetroXR res://DevTools/perf/cabinet_menu_open_probe.tscn --resolution 640x480 --position 20,20 \
##       -- [--rom=<zip>] [--core=fbneo] [--opens=4] > log 2>&1
##
## Send the output to a FILE: piped (`| grep`) on a busy machine a print stalls for 10-20 ms and the numbers are the pipe's.
## 2026-12-14, MAME, tmnt.zip, cabinet off: an opening was 100-112 ms (a core peek, the default core read from disk a dozen
## times, every row rebuilt), 14-22 ms after (the peek kept, CoreDefaults.saved_default_core, unchanged rows kept).
extends Node3D

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")


func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			args[a.get_slice("=", 0).substr(2)] = a.substr(a.find("=") + 1)
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[probe] TIMED OUT")
		get_tree().quit(2))
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, 1.6, 2.0)
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = "arcade"
	if args.has("core"):
		sys.core_name = str(args["core"])
	sys.rom_path = str(args.get("rom", DataPaths.media_root().path_join("roms/mame/tmnt.zip")))
	sys.freeze = true
	add_child(sys)
	for i in 30:
		await get_tree().process_frame
	var base := 0.0
	var tb := Time.get_ticks_usec()
	for f in 10:
		await get_tree().process_frame
		var nb := Time.get_ticks_usec()
		base = maxf(base, (nb - tb) / 1000.0)
		tb = nb
	print("[probe] worst frame with the menu shut %.1f ms" % base)
	print("[probe] cabinet core=%s rom=%s powered=%s" % [sys._resolve_core(), sys.rom_path.get_file(), sys.is_powered_on])
	for n in int(args.get("opens", "4")):
		var t0 := Time.get_ticks_usec()
		sys.toggle_options_ui(cam)
		var call_ms := (Time.get_ticks_usec() - t0) / 1000.0
		# The frames after the call: the UI scene is built in the SubViewport and filled a frame later on a first open.
		var worst := 0.0
		var last := Time.get_ticks_usec()
		for f in 10:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			worst = maxf(worst, (now - last) / 1000.0)
			last = now
		print("[probe] open %d: toggle_options_ui %.1f ms, worst frame after %.1f ms" % [n, call_ms, worst])
		sys.toggle_options_ui(cam)
		for f in 10:
			await get_tree().process_frame
	# Each read the panel makes, on its own.
	_time("_load_prelaunch_options", func() -> void: sys._load_prelaunch_options())
	_time("core_options_snapshot", func() -> void: sys.core_options_snapshot())
	_time("controls_state", func() -> void: sys.controls_state())
	_time("debug_state", func() -> void: sys.debug_state())
	_time("game_memory_state", func() -> void: sys.game_memory_state())
	_time("core_choices", func() -> void: sys.core_choices())
	var core := sys._resolve_core()
	_time("FirmwareState.evaluate", func() -> void: FirmwareState.shared().evaluate(core, FirmwareRequirements.for_core(core)))
	_time("CoreOptionsStore.peek", func() -> void: CoreOptionsStore.peek(sys._resolve_dir(), core))
	# The panel's own fill, step by step (the UI exists now).
	var panel: CoreOptionsPanel = sys._options_panel
	panel.visible = true
	panel._system = sys
	var ui := (panel._viewport_node.get_node("Viewport") as SubViewport).get_child(0) as CoreOptions2D
	var snap := sys.core_options_snapshot()
	_time("ui.populate", func() -> void: ui.populate(snap["definitions"], snap["values"], snap["controller_info"],
		sys.forced_core_options(), str(snap["unavailable"]), str(snap["core"])))
	_time("forced_core_options", func() -> void: sys.forced_core_options())
	_time("populate_system", func() -> void: ui.populate_system(sys.video_out_enabled, sys.supports_video_out_toggle(),
		sys.ignore_gravity, sys.pad_guid, sys.pad_ordinal, -1.0, sys.supports_cabinet_art_toggle(), sys.cabinet_art_enabled, -1))
	_time("populate_keyboard", func() -> void: ui.populate_keyboard(PhysicalKeyboard.offered_for(sys), PhysicalKeyboard.bound_to(sys)))
	_time("_populate_coin_entries", func() -> void: panel._populate_coin_entries(ui))
	_time("screen settings", func() -> void: ui.populate_screen_settings(sys.get_screen_settings_title(), sys.get_screen_param_specs(), sys.get_screen_params()))
	_time("populate_controls", func() -> void: ui.populate_controls(sys.controls_state()))
	_time("populate_debug", func() -> void: ui.populate_debug(sys.debug_state()))
	_time("_populate_dip_tab", func() -> void: panel._populate_dip_tab(ui))
	_time("populate_cores", func() -> void: ui.populate_cores(sys.core_choices(), sys.core_name, sys.default_core_name()))
	_time("populate_firmware", func() -> void: ui.populate_firmware(core, FirmwareState.shared().evaluate(core, FirmwareRequirements.for_core(core))))
	_time("_populate_cartridge_tab", func() -> void: panel._populate_cartridge_tab(ui))
	_time("_populate_saves_tab", func() -> void: panel._populate_saves_tab(ui))
	_time("PowerMenuRows", func() -> void: PowerMenuRows.ensure_in(ui, sys.power_input()))
	_time("TouchMenuRows", func() -> void: TouchMenuRows.ensure_in(ui, sys))
	_time("whole _populate", func() -> void: panel._populate())
	_time("ui._refresh_core_label", func() -> void: ui._refresh_core_label())
	_time("ui._refresh_controllers", func() -> void: ui._refresh_controllers())
	_time("ui._refresh_dip", func() -> void: ui._refresh_dip())
	var dir := sys._resolve_dir()
	_time("load_values", func() -> void: CoreOptionsStore.load_values(dir, core))
	var pk := CoreOptionsStore.peek(dir, core)
	var lv := CoreOptionsStore.load_values(dir, core)
	_time("effective_values", func() -> void: CoreOptionsStore.effective_values(pk, lv))
	_time("options_panel_anchor", func() -> void: sys.options_panel_anchor(Vector2(1, 1)))
	_time("_anchor", func() -> void: panel._anchor())
	panel.visible = false
	_time("visible = true", func() -> void: panel.visible = true)
	get_tree().quit(0)


func _time(what: String, f: Callable) -> void:
	var t0 := Time.get_ticks_usec()
	f.call()
	print("[probe] %s %.1f ms" % [what, (Time.get_ticks_usec() - t0) / 1000.0])
