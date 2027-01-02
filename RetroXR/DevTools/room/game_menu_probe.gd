## game_menu_probe — a game's menu, the card that opens IN FRONT of its tile.
##
## The card is its own quad a few centimeters off the spawn menu's, so it only
## exists where the menu is on a real 3D panel: menu_look_probe, which draws the
## menu flat, cannot show it. This one stands the real menu on its real quad in
## front of a camera, opens a system's games, and opens a game's menu.
##
## WINDOWED (headless draws nothing):
##
##     "$godot" --path RetroXR --resolution 1100x900 --position 20,20 \
##         res://DevTools/room/game_menu_probe.tscn -- --games=psx --out=/tmp/game_menu
##
## `--orbit` (with --live) records the camera moving round the panel, with one
## tile pointed at part of the way: frames f_00000.png ... at 30 a second into
## --out, half the window's size, for an mp4 (imageio, libx264, -crf 24).
## `--simple` turns the arcade lists' simple mode on for the run (not saved): a game's tile stands the cabinet it
## spawns as.
## `--live` photographs the games standing in front of their tiles instead
## (MenuTileStage): live.png once they have been built, side.png from the side
## where their depth shows, and hover.png with one pointed at. `--game=N` is which tile (0 is the first); `--press=delete` presses that
## action and shoots the card again (delete only ASKS; nothing is deleted).
## Writes menu.png (the card over its tile) and, with --press, pressed.png.
extends Node3D

const VIEWPORT_2D_IN_3D := preload("res://addons/godot-xr-tools/objects/viewport_2d_in_3d.tscn")
const SPAWN_MENU := preload("res://Scenes/UI/spawn_menu.tscn")

var _out := "user://game_menu_probe"
var _games := "psx"
var _game := 0
var _press := ""
var _live := false
var _orbit := false
var _spawn := false
var _downloads := false
var _tab := ""
## `--kavita=<library>` (with --tab=Books): open that Kavita library and its first
## series on the Books tab, against the server OPTIONS > Kavita names (needs the
## network): kavita_home.png, kavita_series.png, kavita_books.png. `--kavita-keep`
## also downloads the series' smallest book, as its tile's button does, and
## shoots it coming down and standing in its tile (kavita_down.png, kavita_kept.png).
var _kavita := ""
var _kavita_keep := false
## `--komga=<library>`: the same for the Komga side (komga_home.png ...), against the
## server OPTIONS > Media names (needs the network).
var _komga := ""
var _spawn_other := false


## `--system=psx`: that system's own page, its tiles' things in their boxes.
var _system := ""
## `--wheel`: point at the game's tile and wait for its logo to come out.
var _wheel := false
## `--curved`: the panel bent round the player, as the room's is by default.
var _curved := false
## `--hold=PlayStation`: with --system, hold the tile of that name and shoot
## the card its question is put on.
var _hold := ""
## `--pick=Blue` (with --hold=@game): press the card's button of that text, or
## `--pick=@custom` its Custom swatch, and shoot the card again (game_card_pick.png).
## `--point=Gold front, silver back` points at one first, for the name it reads out.
var _pick := ""
var _point := ""
## `--add-bodies` (with --hold=@game): two bodies added to the game's system as a
## mod's are (ModCartShells.add_bodies), for this run only: "Demo (palette only)"
## with a palette of its own and `mix: false`, and "Demo (no colors)" with no
## tint. Plain boxes written under user://: what is shown is how the card treats
## an added body, not a model. `--body=<name>` picks a Body before --pick.
var _add_bodies := false
var _body := ""
## `--turn=GameCube`: with --system, point at the tile of that name and turn it
## to its next color twice and back once, shooting the carousel as it goes
## (turn_NN.png, slowed tenfold). The defaults it writes are put back.
var _scroll := 0
var _turn := ""
var _first_children: Array = []
## `--then=psx`: after the first system's games, go back and open this one's.
var _then := ""
## `--romm`: the RomM library switched on for this run, in memory only (the
## config file is never written), so the page lists the synced index's games
## beside the downloaded ones. `--search=text` narrows the list to them.
var _romm := false
var _search := ""
## `--source=downloaded` (with --live): pick that entry of the page's source filter
## as a press on the dropdown does, then say whether the things still stand and
## where the stage measures each tile against where the tile is (filter.png).
var _source := ""
var _added := {}


func _ready() -> void:
	# The default theme, whatever the player's own menu wears (in memory only).
	AppPrefs.menu_theme = ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--theme="):
			AppPrefs.menu_theme = a.trim_prefix("--theme=")
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--games="):
			_games = a.trim_prefix("--games=")
		elif a.begins_with("--game="):
			_game = int(a.trim_prefix("--game="))
		elif a.begins_with("--system="):
			_system = a.trim_prefix("--system=")
		elif a.begins_with("--then="):
			_then = a.trim_prefix("--then=")
		elif a.begins_with("--hold="):
			_hold = a.trim_prefix("--hold=")
		elif a == "--add-bodies":
			_add_bodies = true
		elif a.begins_with("--body="):
			_body = a.trim_prefix("--body=")
		elif a.begins_with("--pick="):
			_pick = a.trim_prefix("--pick=")
		elif a.begins_with("--point="):
			_point = a.trim_prefix("--point=")
		elif a.begins_with("--scroll="):
			_scroll = int(a.trim_prefix("--scroll="))
		elif a.begins_with("--turn="):
			_turn = a.trim_prefix("--turn=")
		elif a == "--flat":
			# The control for --fill-time: Live 3D off (in memory, never saved).
			AppPrefs.menu_live_3d = false
		elif a == "--gpu-compress":
			# The control for the Betsy stall: pictures compressed on Betsy's second GPU device,
			# as before project.godot turned compress_with_gpu off (in memory, never saved).
			ProjectSettings.set_setting("rendering/textures/vram_compression/compress_with_gpu", true)
		elif a == "--curved":
			_curved = true
		elif a == "--wheel":
			_wheel = true
		elif a == "--simple":
			# The arcade lists' simple mode, for this run only (not saved): each game's tile stands its cabinet.
			AppPrefs.arcade_simple = true
		elif a == "--live":
			_live = true
		elif a == "--orbit":
			_orbit = true
		elif a == "--spawn":
			_spawn = true
		elif a == "--spawn=other":
			# The tile's corner button: the game's other form (its case, or its disc).
			_spawn = true
			_spawn_other = true
		elif a == "--romm":
			_romm = true
		elif a.begins_with("--tab="):
			# A Spawn sub-tab by its title (CDs, Videos, Records, Tapes, DVDs, Books,
			# Posters): its tiles, then the things standing in them, one pointed at.
			# Writes tab.png, tab_hover.png and tab_side.png.
			_tab = a.trim_prefix("--tab=")
		elif a.begins_with("--kavita="):
			_kavita = a.trim_prefix("--kavita=")
		elif a.begins_with("--komga="):
			_komga = a.trim_prefix("--komga=")
		elif a == "--kavita-keep":
			_kavita_keep = true
		elif a == "--downloads":
			# With --romm: the first server game shown as coming down (42%) and the
			# second as waiting behind it. Nothing is fetched: the downloader is
			# only told it has one, in memory. Shoots downloads.png.
			_downloads = true
		elif a.begins_with("--source="):
			_source = a.trim_prefix("--source=")
		elif a.begins_with("--search="):
			_search = a.trim_prefix("--search=")
		elif a.begins_with("--press="):
			_press = a.trim_prefix("--press=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[gamemenu] TIMEOUT")
		get_tree().quit(1))
	# Off a headset the start-up loading screen is a 2D layer over everything,
	# and with no room loaded here nothing would take it down.
	await get_tree().process_frame
	for owner: Variant in LoadingOverlay.owners():
		LoadingOverlay.end(owner)

	var camera := Camera3D.new()
	camera.position = Vector3(0, 0, 0.83)
	camera.fov = 60.0
	add_child(camera)
	camera.make_current()

	var panel := VIEWPORT_2D_IN_3D.instantiate() as XRToolsViewport2DIn3D
	panel.name = "SpawnMenuViewport"
	panel.screen_size = Vector2(1.1, 0.9)
	panel.viewport_size = Vector2(2200, 1800)
	panel.unshaded = true
	# As the room's menu is: a tile's hole is seen through only on a panel that
	# is drawn with its picture's alpha.
	panel.transparent = XRToolsViewport2DIn3D.TransparancyMode.TRANSPARENT
	panel.update_mode = XRToolsViewport2DIn3D.UpdateMode.UPDATE_ALWAYS
	panel.scene = SPAWN_MENU
	add_child(panel)
	if _curved:
		var bend := Node3D.new()
		bend.name = "CurvedPanel"
		bend.set_script(load("res://Scripts/UI/widgets/curved_panel.gd"))
		bend.set("follow_prefs", false)
		bend.set("show_controls", false)
		bend.set("curved", true)
		panel.add_child(bend)
	await _settle(90)

	var menu := panel.get_scene_instance() as Control
	var view: Variant = menu.call("spawn_view")
	if not _system.is_empty():
		await _shoot_system(menu, view, camera)
		get_tree().quit(0)
		return
	if not _tab.is_empty():
		await _shoot_tab(menu, view, camera)
		get_tree().quit(0)
		return
	for node: Node in menu.find_children("*", "TabContainer", true, false):
		var tabs := node as TabContainer
		for i in tabs.get_tab_count():
			if tabs.get_tab_title(i) == "Games":
				tabs.current_tab = i
	await _settle(20)
	if _romm:
		view.romm_config.enabled = true
		print("[gamemenu] RomM shown: %s (in memory only)" % view._romm_shown())
	var opened_at := Time.get_ticks_msec()
	# `--scroll-time`: what opening a big library costs, and what scrolling it costs at five
	# depths (frames over 13.9 ms are late: 72 Hz). Use with --romm for a synced index of
	# thousands, with or without --live.
	if "--scroll-time" in OS.get_cmdline_user_args():
		await _time_scroll(view, menu)
		get_tree().quit(0)
		return
	view._cartridges_browser.open_system(_games)
	if _live:
		# How long the page takes to fill: until the stage's count of things stands
		# still for a second.
		var last := -1
		var last_change := opened_at
		var stage_now: Node3D = null
		while Time.get_ticks_msec() - last_change < 1000 and Time.get_ticks_msec() - opened_at < 30000:
			await get_tree().process_frame
			stage_now = view._game_tiles._stage if view._game_tiles != null else null
			var n: int = stage_now._things.size() if is_instance_valid(stage_now) else 0
			if n != last:
				last = n
				last_change = Time.get_ticks_msec()
		print("[gamemenu] page filled: %d things, the last %d ms after the page opened" % [last,
			last_change - opened_at])
	await _settle(120)
	if not _search.is_empty():
		view._romm_filter = _search
		view._rebuild_romm_rows(true)
		await _settle(60)
	print("[gamemenu] %d rows: %s" % [(view._romm_rows as Array).size(), ", ".join((view._romm_rows as Array)
		.slice(0, 8).map(func(r: Dictionary) -> String: return "%s[%s]" % [str(r.get("path", "")).get_file()
			if not str(r.get("path", "")).is_empty() else str(r.get("label", r.get("name", "?"))), r.get("source", "?")]))])
	if (view._romm_rows as Array).size() <= _game:
		print("[gamemenu] %s has no game %d here" % [_games, _game])
		get_tree().quit(1)
		return

	var tile: Control = null
	for cell: Control in view._romm_list._pool:
		if cell.visible and view._romm_list._slot_index[view._romm_list._pool.find(cell)] == _game:
			tile = cell
	if tile == null:
		print("[gamemenu] tile %d is not on screen" % _game)
		get_tree().quit(1)
		return
	if _downloads:
		var ids: Array[int] = []
		for row: Dictionary in view._romm_rows:
			if str(row.get("source", "")) == "server" and ids.size() < 2:
				ids.append(int(view.romm_catalog.rom_id_at(int(row.get("index", -1)))))
		if ids.size() < 2:
			print("[gamemenu] downloads: FAIL, fewer than two server games on this page")
			get_tree().quit(1)
			return
		view.romm_downloader._current_rom_id = ids[0]
		Activity.begin(RommSpawnSync.dl_key(ids[0]), "download", "Probe game", {"progress": 0.42})
		Activity.queue(RommSpawnSync.dl_key(ids[1]), "download", "Probe game two")
		view._romm_list.rebind_visible()
		await _settle(20)
		print("[gamemenu] downloads: rom %d shown at 42%%, rom %d waiting" % [ids[0], ids[1]])
		await _shoot("downloads")
		view.romm_downloader._current_rom_id = 0
		get_tree().quit(0)
		return
	if not _then.is_empty():
		await _settle(400)
		var first_stage: Node = view._game_tiles._stage
		print("[gamemenu] %s: stage=%s things=%d" % [_games, first_stage != null,
			first_stage._things.size() if first_stage != null else 0])
		await _shoot("first")
		view._cartridges_browser._on_detail_back()
		await _settle(30)
		view._cartridges_browser.open_system(_then)
		await _settle(500)
		var second: Node = view._game_tiles._stage
		print("[gamemenu] %s: stage=%s valid=%s things=%d tiles=%d hidden=%s rows=%d baker=%s" % [_then, second != null,
			is_instance_valid(second), second._things.size() if is_instance_valid(second) else 0,
			second._tiles.size() if is_instance_valid(second) else 0,
			second._hidden() if is_instance_valid(second) else "-", (view._romm_rows as Array).size(), view._thumbs.stats()])
		await _shoot("second")
		get_tree().quit(0)
		return
	# `--marquee`: point at the tile (use --game=N for one whose name is cut short) and shoot
	# its name three times as it slides (marquee_0..2.png), then its card, whose title does
	# the same for as long as the card is up (marquee_card_0..1.png).
	if "--marquee" in OS.get_cmdline_user_args():
		# The first tile on screen whose name is cut short, unless --game named one that is.
		if not (tile.get_node("Name/HoverMarquee") as HoverMarquee).overflows():
			for cell: Control in view._romm_list._pool:
				if cell.visible and (cell.get_node("Name/HoverMarquee") as HoverMarquee).overflows():
					tile = cell
					_game = view._romm_list._slot_index[view._romm_list._pool.find(cell)]
					break
		var name_btn := tile.get_node("Name") as Button
		var slide := name_btn.get_node("HoverMarquee") as HoverMarquee
		print("[gamemenu] marquee: '%s' overflows=%s (%.0f px of text in %.0f)" % [name_btn.text, slide.overflows(),
			slide._text_px, slide._room().size.x])
		(tile.get_node("Picture") as Button).mouse_entered.emit()
		for i in 3:
			await _settle(45)
			print("[gamemenu] marquee %d: running=%s at %.0f px, phase %d" % [i, slide.is_running(), slide._at, slide._phase])
			await _shoot("marquee_%d" % i)
		(tile.get_node("Picture") as Button).mouse_exited.emit()
		await _settle(5)
		print("[gamemenu] marquee after leaving: running=%s, name color alpha %.1f" % [slide.is_running(),
			name_btn.get_theme_color(&"font_color").a])
		view._game_tiles.show_menu(_game, tile)
		for i in 2:
			await _settle(70)
			var title_slide: HoverMarquee = (view._game_tiles._popout.card_ui() as DropdownOptions2D)._title_marquee
			print("[gamemenu] marquee card %d: running=%s at %.0f px (%.0f px of title in %.0f, overflows=%s)" % [i,
				title_slide.is_running(), title_slide._at, title_slide._text_px, title_slide._room().size.x, title_slide.overflows()])
			await _shoot("marquee_card_%d" % i)
		get_tree().quit(0)
		return
	if _wheel:
		(tile.get_node("Picture") as Button).mouse_entered.emit()
		await _settle(12)
		await _shoot("wheel_before")
		await _settle(60)
		var wheel: Node3D = view._game_tiles._wheel
		print("[gamemenu] wheel: made=%s showing=%s" % [wheel != null, wheel != null and wheel.is_showing()])
		await _shoot("wheel")
		camera.position = Vector3(0.55, 0.05, 0.7)
		camera.look_at(Vector3(-0.05, 0.05, 0.0))
		await _settle(10)
		await _shoot("wheel_side")
		(tile.get_node("Picture") as Button).mouse_exited.emit()
		await _settle(30)
		print("[gamemenu] wheel after leaving: showing=%s" % (wheel != null and wheel.is_showing()))
		get_tree().quit(0)
		return
	if _live:
		# A thing a bake, a bake every 120 ms and a few frames each.
		await _settle(600)
		var stage: Node3D = view._game_tiles._stage
		if stage != null:
			count_textures(stage)
		print("[gamemenu] stage: %s, %d things built, baker %s" % [stage != null,
			stage._things.size() if stage != null else 0, view._thumbs.stats()])
		if _orbit:
			await _record_orbit(camera, stage, tile)
			get_tree().quit(0)
			return
		if _spawn:
			await _record_spawn(camera, panel, menu, view, stage, tile)
			get_tree().quit(0)
			return
		await _shoot("live")
		if not _source.is_empty():
			await _pick_source(view, stage, menu)
			get_tree().quit(0)
			return
		if "--making" in OS.get_cmdline_user_args():
			# How a tile looks while its thing is being made: every other tile's
			# thing let go and its mark put on, as the stage does it (making.png).
			var n := 0
			for one: Control in stage._live_tiles():
				n += 1
				if n % 2 == 0:
					continue
				var want: Dictionary = stage._tiles[one]
				stage._let_go(str(want["key"]))
				(want["art"] as CanvasItem).visible = true
				(want["hole"] as Control).visible = false
				stage._mark_making(want["hole"] as Control, true)
			stage.set_process(false)
			await _settle(20)
			await _shoot("making")
			get_tree().quit(0)
			return
		if stage != null:
			stage.hover(tile, true)
			await _settle(40)
			await _shoot("hover")
		camera.position = Vector3(0.62, 0.05, 0.62)
		camera.look_at(Vector3(-0.05, 0.05, 0.0))
		await _settle(10)
		await _shoot("side")
		get_tree().quit(0)
		return
	if _hold == "@game":
		if _add_bodies:
			_add_demo_bodies()
		# Hold the game's picture: its cartridge's body and shell, on the card.
		(tile.find_child("HoldPress", true, false) as HoldPress).held.emit()
		var frame := tile.get_global_transform()
		view._options_anchor = Rect2(frame.origin, tile.size * frame.get_scale())
		view._fit_options_card()
		await _settle(40)
		view._fit_options_card()
		await _settle(10)
		if not is_instance_valid(view._options_popout):
			# A theme with no card (Classic): the question is a page over the menu.
			if _pick == "@custom":
				var custom := view._spawn_options_panel.find_child("ShellCustom", true, false) as Button
				custom.button_pressed = true
				custom.pressed.emit()
				await _settle(20)
			print("[gamemenu] game page: no card in this theme, the options cover the menu")
			await _shoot("game_page")
			get_tree().quit(0)
			return
		var held_card: SpawnOptionsCard = view._options_popout.card_ui()
		print("[gamemenu] game card: content needs %s, card is %s logical px wide" % [
			held_card.content().get_combined_minimum_size(), SpawnOptionsCard.WIDTH])
		await _shoot("game_card")
		if not _body.is_empty():
			for node: Node in held_card.panel().find_children("*", "Button", true, false):
				if (node as Button).text.strip_edges() == _body:
					(node as Button).button_pressed = true
					(node as Button).pressed.emit()
					print("[gamemenu] body picked: %s" % _body)
			await _settle(40)
			view._fit_options_card()
			await _settle(10)
			await _shoot("game_card_body")
		if not _pick.is_empty() or not _point.is_empty():
			var picked: Button = null
			var pointed: Button = null
			for node: Node in held_card.panel().find_children("*", "Button", true, false):
				var b := node as Button
				if (_pick == "@custom" and b.name == &"ShellCustom") or b.text.strip_edges() == _pick:
					picked = b
				if not _point.is_empty() and b.text.strip_edges() == _point:
					pointed = b
			if picked != null:
				picked.button_pressed = true
				picked.pressed.emit()
			if pointed != null:
				pointed.mouse_entered.emit()
			print("[gamemenu] picked %s, pointed at %s" % [
				picked.text if picked != null else "nothing", pointed.text if pointed != null else "nothing"])
			await _settle(40)
			view._fit_options_card()
			await _settle(10)
			print("[gamemenu] game card after the pick: content needs %s" % [
				held_card.content().get_combined_minimum_size()])
			await _shoot("game_card_pick")
		get_tree().quit(0)
		return
	view._game_tiles.show_menu(_game, tile)
	await _settle(60)
	var popout: Node3D = view._game_tiles._popout
	print("[gamemenu] card: visible=%s at %s (panel-local, meters), %s px" % [
		popout != null and popout.visible,
		popout.position if popout != null else Vector3.ZERO,
		popout._viewport.viewport_size if popout != null else Vector2.ZERO])
	await _shoot("menu")

	if not _press.is_empty():
		view._game_tiles._do(_press, view._game_tiles._menu_facts)
		await _settle(60)
		await _shoot("pressed")
	get_tree().quit(0)


## Two added bodies for --add-bodies, registered as a mod's rows are.
func _add_demo_bodies() -> void:
	var dir := "user://game_menu_probe_added"
	DirAccess.make_dir_recursive_absolute(dir)
	var size := Vector3(0.116, 0.076, 0.018)
	var paths: Array[String] = []
	for body_name: String in ["tinted", "plain"]:
		var root := Node3D.new()
		root.name = "Body"
		var shell := MeshInstance3D.new()
		shell.name = "Shell"
		var box := BoxMesh.new()
		box.size = size
		var plastic := StandardMaterial3D.new()
		plastic.resource_name = "ProbeDemo_Plastic" if body_name == "tinted" else "ProbeDemo_Own"
		plastic.albedo_color = Color(0.55, 0.55, 0.58)
		box.material = plastic
		shell.mesh = box
		root.add_child(shell)
		shell.owner = root
		var packed := PackedScene.new()
		packed.pack(root)
		var path := "%s/%s.tscn" % [dir, body_name]
		ResourceSaver.save(packed, path)
		root.free()
		paths.append(path)
	var palette := CartridgeShellPalette.new()
	var presets: Array[CartridgeShellPreset] = []
	for row: Array in [["probe.demo:teal", "Demo Teal", Color(0.1, 0.6, 0.6)], ["probe.demo:orange", "Demo Orange", Color(0.95, 0.5, 0.1)]]:
		var preset := CartridgeShellPreset.new()
		preset.id = StringName(row[0])
		preset.display_name = row[1]
		preset.color = row[2]
		presets.append(preset)
	palette.presets = presets
	ResourceSaver.save(palette, dir + "/palette.tres")
	var said := ModCartShells.add_bodies(_games, {"bodies": [{"id": "probe.demo:tinted", "label": "Demo (palette only)",
		"model": paths[0], "size": size}], "palette": dir + "/palette.tres", "tint": ["ProbeDemo_Plastic"], "mix": false}, "probe.demo")
	var said2 := ModCartShells.add_bodies(_games, {"bodies": [{"id": "probe.plain:plain", "label": "Demo (no colors)",
		"model": paths[1], "size": size}]}, "probe.plain")
	print("[gamemenu] added demo bodies to %s: %s / %s" % [_games, said if not said.is_empty() else "ok",
		said2 if not said2.is_empty() else "ok"])


func _pick_source(view: Variant, stage: Node3D, menu: Control) -> void:
	var drop: VRDropdown = null
	for node: Node in (view as Node).find_children("*", "", true, false):
		var d := node as VRDropdown
		if d != null and d._ids.has("downloaded") and d._ids.has("local"):
			drop = d
	if drop == null:
		print("[gamemenu] source: FAIL, no source filter on the page")
		return
	# `--scroll=PX`: down the list first, as a player is by the time they filter.
	if _scroll != 0:
		var sc: ScrollContainer = (view._game_tiles._stage as MenuTileStage)._scroll()
		sc.scroll_vertical += _scroll
		await _settle(60)
	_say_stage("before", view, stage)
	drop._on_toggle_pressed()
	await _settle(10)
	# `--dropdown`: leave the list open instead of picking from it. What the tiles do under it
	# (dropdown.png: the things still stand, but for what the list itself hides), and what
	# becomes of it when its page is left for another (left.png: it closes).
	if "--dropdown" in OS.get_cmdline_user_args():
		await _settle(40)
		_say_stage("dropdown open", view, stage)
		print("[gamemenu] dropdown: open=%s, the one open=%s" % [drop.is_open(), VRDropdown._open_dropdown == drop])
		await _shoot("dropdown")
		menu.call("show_page", "options")
		await _settle(40)
		print("[gamemenu] left the page: open=%s, any open=%s, its list drawn=%s" % [drop.is_open(),
			VRDropdown._open_dropdown != null, is_instance_valid(drop._popout) and drop._popout.visible])
		await _shoot("left")
		# And a list of several columns, on the Graphics page (grid.png).
		menu.call("show_page", "graphics")
		await _settle(30)
		for node: Node in menu.find_children("*", "", true, false):
			var grid := node as VRDropdown
			if grid != null and grid._grid_cols > 1 and grid.is_visible_in_tree():
				grid._on_toggle_pressed()
				await _settle(30)
				print("[gamemenu] grid dropdown '%s': %d columns, %d options, open=%s" % [grid._label.text,
					grid._grid_cols, grid._ids.size(), grid.is_open()])
				break
		await _shoot("grid")
		return
	drop._on_item_pressed(_source)
	for wait: int in [2, 30, 120]:
		await _settle(wait)
		_say_stage("after %s +%d" % [_source, wait], view, stage)
	await _shoot("filter")
	# `--refresh`: the page rebuilt under the filter, as a RomM sync landing does
	# (SystemGridBrowser.refresh_detail keeps the filters and the scroll offset).
	if "--refresh" in OS.get_cmdline_user_args():
		view._cartridges_browser.refresh_detail()
		for wait: int in [2, 30, 120]:
			await _settle(wait)
			_say_stage("refreshed +%d" % wait, view, stage)
		await _shoot("refreshed")


func _say_stage(when: String, view: Variant, stage: Variant) -> void:
	var live: Node3D = view._game_tiles._stage
	print("[gamemenu] %s: %d rows, stage same=%s hidden=%s (%s) standing=%d" % [when,
		(view._romm_rows as Array).size(), is_instance_valid(stage) and live == stage, live._hidden(), live._hidden_reason(),
		live._things.values().filter(func(h: Dictionary) -> bool:
			return is_instance_valid(h["thing"]) and (h["thing"] as Node3D).visible).size()])
	var scroll: ScrollContainer = live._scroll()
	var w := scroll.get_global_transform()
	print("[gamemenu]   window %s scroll_vertical=%d max=%s" % [Rect2(w.origin, scroll.size * w.get_scale()),
		scroll.scroll_vertical, scroll.get_v_scroll_bar().max_value])
	for tile: Control in live._live_tiles():
		var hole := (live._tiles[tile] as Dictionary)["hole"] as Control
		var h := hole.get_global_transform()
		var t := tile.get_global_transform()
		print("[gamemenu]   tile vis=%s at %s, hole vis=%s at %s" % [tile.is_visible_in_tree(), t.origin,
			hole.visible, h.origin])


## ── What a thing's build costs this thread, by node (--build-profile) ────────
##
## A thing with no copy is built for real: its scene's nodes enter the tree and
## every _ready runs, here. The tree says when each node has entered (node_added,
## after its own enter-tree notification and _enter_tree) and when each is ready
## (`ready`, after its _ready), and nothing else runs between two of those in one
## go, so the time from one event to the next is the later node's own: its
## entering (the engine's side: a body into its space, a mesh into the scenario)
## or its _ready less whatever its children took. A node made INSIDE a parent's
## _ready carries the parent's code that made it, so an entering is charged to
## the script BUILDING it ("made by": the nearest scripted ancestor not ready
## yet). The first event of a frame is charged nothing (the time before
## it is the frame's, not the node's). Controls are left out: the page's own
## tiles are not a thing's build.
var _prof: Dictionary = {}
var _prof_count: Dictionary = {}
var _prof_last := 0
var _prof_frame := -1
var _heard: Dictionary = {}
var _hooked: Dictionary = {}
var _hooked_calls: Dictionary = {}
var _heard_since := 0


func _profile_builds() -> void:
	# Every listener already on node_added, timed where it runs (in the tree, on
	# a thing's real parts): each is taken off and put back behind a stopwatch,
	# in the same order. What they take is theirs, not the entering node's.
	for held: Dictionary in get_tree().node_added.get_connections():
		var heard := held["callable"] as Callable
		var owner := heard.get_object()
		var script := owner.get_script() as Script if owner != null else null
		var said := "%s.%s" % [script.resource_path.get_file() if script != null else str(owner), heard.get_method()]
		# The mods' own hooks, each behind a stopwatch too: what ModHooks takes
		# less what its watchers take is its own looking-up.
		if owner is ModHooks:
			var watchers: Array = owner.get("_node_watchers")
			print("[gamemenu] ModHooks: %d watchers on %d names: %s" % [watchers.size(),
				(owner.get("_watched") as Dictionary).size(), ", ".join((owner.get("_watched") as Dictionary).keys())])
			for w: Dictionary in watchers:
				var cb := w["cb"] as Callable
				var mine := "%s on %s" % [w["owner"], w["cls"]]
				w["cb"] = func(n: Node) -> void:
					var began := Time.get_ticks_usec()
					cb.call(n)
					_hooked[mine] = int(_hooked.get(mine, 0)) + Time.get_ticks_usec() - began
					_hooked_calls[mine] = int(_hooked_calls.get(mine, 0)) + 1
		get_tree().node_added.disconnect(heard)
		get_tree().node_added.connect(func(n: Node) -> void:
			if not heard.is_valid():
				return
			var began := Time.get_ticks_usec()
			heard.call(n)
			var took := Time.get_ticks_usec() - began
			if not n is Control:
				_heard[said] = int(_heard.get(said, 0)) + took
				_heard_since += took)
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is Control:
			return
		_prof_charge("made by " + _prof_maker(n))
		if not n.is_node_ready():
			n.ready.connect(func() -> void: _prof_charge("ready " + _prof_name(n)), CONNECT_ONE_SHOT))


## The script building `n`: its nearest ancestor with a script of its own that is
## not ready yet (a thing's parts are made in some _ready above them), or the
## node itself when none is.
static func _prof_maker(n: Node) -> String:
	var up := n.get_parent()
	while up != null:
		var script := up.get_script() as Script
		if script != null and not up.is_node_ready() and not script.resource_path.is_empty():
			return script.resource_path.get_file()
		up = up.get_parent()
	# Nothing above it is still being readied: it was put in the tree later (a
	# model that came off a loader thread, a part made in a coroutine, a thing
	# moved to its tile). Named by what it stands under.
	up = n.get_parent()
	while up != null:
		var script := up.get_script() as Script
		if script != null and not script.resource_path.is_empty():
			return "nothing being readied (%s under %s)" % [_prof_name(n), script.resource_path.get_file()]
		up = up.get_parent()
	return "nothing being readied (%s)" % _prof_name(n)


static func _prof_name(n: Node) -> String:
	var script := n.get_script() as Script
	var said := n.get_class()
	if script != null and not script.resource_path.is_empty():
		said += " " + script.resource_path.get_file()
	return said


func _prof_charge(what: String) -> void:
	var now := Time.get_ticks_usec()
	var frame := Engine.get_process_frames()
	if frame == _prof_frame:
		_prof[what] = int(_prof.get(what, 0)) + now - _prof_last - _heard_since
		_prof_count[what] = int(_prof_count.get(what, 0)) + 1
	_prof_frame = frame
	_prof_last = now
	_heard_since = 0


func _say_build_profile() -> void:
	if _prof.is_empty():
		return
	var names := _prof.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return int(_prof[a]) > int(_prof[b]))
	var total := 0
	for name: String in names:
		total += int(_prof[name])
	print("[gamemenu] build profile: %.1f ms charged to %d kinds of node" % [total / 1000.0, names.size()])
	for name: String in names.slice(0, 40):
		print("[gamemenu] profile %8.1f ms  x%-4d %s" % [int(_prof[name]) / 1000.0, int(_prof_count[name]), name])
	for said: String in _heard:
		print("[gamemenu] heard %8.1f ms  %s" % [int(_heard[said]) / 1000.0, said])
	var hooks := _hooked.keys()
	hooks.sort_custom(func(a: String, b: String) -> bool: return int(_hooked[a]) > int(_hooked[b]))
	var hooked := 0
	var calls := 0
	for mine: String in hooks:
		hooked += int(_hooked[mine])
		calls += int(_hooked_calls[mine])
	print("[gamemenu] mods' hooks: %.1f ms in %d calls of %d hooks" % [hooked / 1000.0, calls, hooks.size()])
	for mine: String in hooks.slice(0, 15):
		print("[gamemenu] hook %8.1f ms  x%-4d %s" % [int(_hooked[mine]) / 1000.0, int(_hooked_calls[mine]), mine])
	_say_listeners()


## What each node_added listener costs a node that enters the tree: every one of
## them runs for every part of every thing built. Each is called LISTENER_RUNS
## times with a bare Node3D and a MeshInstance3D that are in no tree (freed after).
const LISTENER_RUNS := 2000


func _say_listeners() -> void:
	var plain := Node3D.new()
	var drawn := MeshInstance3D.new()
	drawn.mesh = BoxMesh.new()
	var rows: Array = []
	for held: Dictionary in get_tree().node_added.get_connections():
		var heard := held["callable"] as Callable
		if heard.get_object() == self or not heard.is_valid():
			continue
		var took: Array[float] = []
		for node: Node in [plain, drawn]:
			var began := Time.get_ticks_usec()
			for i in LISTENER_RUNS:
				heard.call(node)
			took.append(float(Time.get_ticks_usec() - began) / LISTENER_RUNS)
		var owner := heard.get_object()
		var script := owner.get_script() as Script if owner != null else null
		rows.append([took[0] + took[1], "%6.1f us a Node3D, %6.1f us a MeshInstance3D: %s.%s" % [took[0], took[1],
			script.resource_path.get_file() if script != null else str(owner), heard.get_method()]])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var sum := 0.0
	for row: Array in rows:
		sum += float(row[0]) / 2.0
		print("[gamemenu] listener " + str(row[1]))
	print("[gamemenu] %d node_added listeners, %.0f us a node between them" % [rows.size(), sum])
	plain.free()
	drawn.free()


## A system's own page on the 3D panel: its tiles, then the things standing in
## their boxes, one of them pointed at, and the page from the side.
func _shoot_system(menu: Control, view: Variant, camera: Camera3D) -> void:
	# The controller's spawn code, borrowed and never in the tree: a tile's
	# thing is built the way a press would build it.
	var ctl := Node3D.new()
	ctl.set_script(load("res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"))
	view.set_token_builder(ctl.build_for_picture)
	_first_children = get_children()
	for node: Node in menu.find_children("*", "TabContainer", true, false):
		var tabs := node as TabContainer
		for i in tabs.get_tab_count():
			if tabs.get_tab_title(i) == "Systems":
				tabs.current_tab = i
	if "--project-msaa" in OS.get_cmdline_user_args():
		# The control for the pipelines made at load: the engine told project.godot's MSAA level (2x) again,
		# as it was before QualityManager.apply_msaa told it the window's (in memory, never saved).
		ProjectSettings.set_setting(QualityManager.MSAA_SETTING, Viewport.MSAA_2X)
		print("[gamemenu] control: the engine makes load-time pipelines for MSAA %d, the window draws at %d" % [
			Viewport.MSAA_2X, get_tree().root.msaa_3d])
	await _settle(20)
	MenuFrameCosts.on = "--fill-time" in OS.get_cmdline_user_args()
	MenuFrameCosts.take()
	MenuFrameCosts.totals()
	var opened := Time.get_ticks_usec()
	view._systems_browser.open_system(_system)
	if "--fill-time" in OS.get_cmdline_user_args():
		print("[gamemenu] open_system(%s) itself: %.1f ms (opened at %d ms on the clock)" % [_system, (Time.get_ticks_usec() - opened) / 1000.0, opened / 1000])
		# How long until every tile on screen has its thing standing, and what the
		# frames cost meanwhile. XENU_NO_TWINS=1 is the control: every thing built
		# for real, no copy read (the game's shipped ones, a pack's or this machine's).
		var last := -1
		var last_change := opened
		var frame_at := opened
		var worst := 0.0
		var slow := 0
		var frames := 0
		# Each frame over SPIKE_MS is named with what the engine says it did in it:
		# the main thread's own process time, pipelines compiled (by kind) and video
		# memory added, so a spike reads as script, compile or upload.
		var pipes := [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH,
				Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW,
				Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]
		var pipe_was: Array[float] = []
		for p: int in pipes:
			pipe_was.append(Performance.get_monitor(p))
		var vmem_was := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
		var spikes: Array[String] = []
		# --spike-ms=14 names every frame a 72 Hz headset would have dropped.
		var spike_ms := 50.0
		for arg: String in OS.get_cmdline_user_args():
			if arg.begins_with("--spike-ms="):
				spike_ms = float(arg.trim_prefix("--spike-ms="))
		# Render CPU time per viewport (and the frame's setup), so a spike in the
		# draw says WHICH viewport's draw it is.
		var vps: Array[Viewport] = [get_tree().root]
		for n: Node in get_tree().root.find_children("*", "SubViewport", true, false):
			vps.append(n as Viewport)
		# Only when asked (--render-ms): each read waits for the render thread, 3-16 ms of the frame it
		# is asked in (Tracy, 2026-12-05), so with --spike-ms low every late frame made the next one late.
		var render_ms := "--render-ms" in OS.get_cmdline_user_args()
		if render_ms:
			for vp: Viewport in vps:
				RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
		# Phase stamps: physics tick(s), process done, draw begun, draw done.
		var marks := {}
		get_tree().physics_frame.connect(func() -> void: marks["physics"] = Time.get_ticks_usec())
		RenderingServer.frame_pre_draw.connect(func() -> void: marks["pre_draw"] = Time.get_ticks_usec())
		RenderingServer.frame_post_draw.connect(func() -> void: marks["post_draw"] = Time.get_ticks_usec())
		var tex_was := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
		get_tree().node_added.connect(func(n: Node) -> void:
			var what := n.get_class()
			if n is MeshInstance3D and (n as MeshInstance3D).mesh:
				what += "(%d surf)" % (n as MeshInstance3D).mesh.get_surface_count()
			_added[what] = int(_added.get(what, 0)) + 1)
		if "--build-profile" in OS.get_cmdline_user_args():
			_profile_builds()
		while Time.get_ticks_usec() - last_change < 1500000 and Time.get_ticks_usec() - opened < 120000000:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			var ms := (now - frame_at) / 1000.0
			var phases := "last physics %+.1f, pre_draw %+.1f, post_draw %+.1f ms from the frame's start" % [
				(int(marks.get("physics", 0)) - frame_at) / 1000.0, (int(marks.get("pre_draw", 0)) - frame_at) / 1000.0,
				(int(marks.get("post_draw", 0)) - frame_at) / 1000.0]
			frame_at = now
			frames += 1
			worst = maxf(worst, ms)
			var compiled: Array[int] = []
			for i in pipes.size():
				var v := Performance.get_monitor(pipes[i])
				compiled.append(int(v - pipe_was[i]))
				pipe_was[i] = v
			var vmem := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
			var tex := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
			var added := _added
			_added = {}
			var menu_costs := MenuFrameCosts.take(1.0)
			if ms > spike_ms:
				spikes.append("    menu code: " + menu_costs)
				spikes.append("    phases: " + phases)
				var per := PackedStringArray(["setup %.1f" % RenderingServer.get_frame_setup_time_cpu()])
				for vp: Viewport in vps:
					if render_ms and is_instance_valid(vp):
						var cpu := RenderingServer.viewport_get_measured_render_time_cpu(vp.get_viewport_rid())
						var gpu := RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid())
						if cpu + gpu > 2.0:
							per.append("%s cpu %.1f gpu %.1f" % [vp.get_path(), cpu, gpu])
				spikes.append("    render ms: " + ", ".join(per))
				spikes.append("    textures %+.1f MiB; nodes added in the frame before: %s" % [(tex - tex_was) / 1048576.0, str(added)])
				spikes.append("  frame %d at %.0f ms: %.1f ms, process %.1f ms, pipelines canvas/mesh/surface/draw/spec %s, vmem %+.1f MiB" % [
					frames, (now - opened) / 1000.0, ms, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
					str(compiled), (vmem - vmem_was) / 1048576.0])
			vmem_was = vmem
			tex_was = tex
			if ms > 1000.0 / 72.0:
				slow += 1
			var standing := 0
			for id: int in view._spawn_stages:
				var one: Node = view._spawn_stages[id]
				if is_instance_valid(one):
					standing += one._things.size()
			if standing != last:
				last = standing
				last_change = now
		print("[gamemenu] fill %s (%s): %d things standing, the last %.0f ms after the page opened; %d frames, worst %.1f ms, %d over 13.9 ms; baker %s" % [
			_system, "BUILT, no copies" if OS.has_environment("XENU_NO_TWINS") else "from copies", last,
			(last_change - opened) / 1000.0, frames, worst, slow, view._thumbs.stats()])
		for line in spikes:
			print("[gamemenu] spike" + line)
		# What the menu's own code spent on the whole fill, late frame or not.
		print("[gamemenu] menu code over the fill: " + MenuFrameCosts.totals())
		if "--textures" in OS.get_cmdline_user_args():
			_say_textures(view._spawn_stages)
		_say_build_profile()
		return
	await _settle(700)
	var stages: Dictionary = view._spawn_stages
	var built := 0
	var stage: Node = null
	for id: int in stages:
		var one: Node = stages[id]
		if is_instance_valid(one):
			built += one._things.size()
			if one._things.size() > 0:
				stage = one
	print("[gamemenu] system %s: %d stages, %d things standing, baker %s" % [_system, stages.size(),
		built, view._thumbs.stats()])
	# Anything a thing drew outside itself: a cord in the world's frame.
	for id: int in stages:
		var one: Node = stages[id]
		if not is_instance_valid(one):
			continue
		for node: Node in one.find_children("*", "Node3D", true, false):
			var n3 := node as Node3D
			if n3.is_visible_in_tree() and (n3.top_level or n3.is_class("VerletRope") or str(n3.get_class()).contains("Rope")):
				print("[gamemenu] loose: %s (%s) top_level=%s under %s" % [n3.name, n3.get_class(), n3.top_level, one.get_path_to(n3)])
	# What building these things left in the ROOM (here, this probe's root): a
	# picture's subject must leave nothing there.
	for node: Node in get_children():
		if not _first_children.has(node):
			print("[gamemenu] LEFT IN THE ROOM: %s (%s) groups=%s" % [node.name, node.get_class(), node.get_groups()])
			for part: Node in node.get_children():
				var who: Variant = part.get("controller") if part.get_script() != null else null
				print("[gamemenu]    part %s (%s) controller=%s" % [part.name, part.get_class(), who])
				if part.is_class("VerletRope"):
					var start: Variant = part.get("start_node")
					if start is Node and is_instance_valid(start):
						var holder: Node = (start as Node).get_parent()
						var script := holder.get_script() as Script
						var fields := PackedStringArray()
						for prop: Dictionary in holder.get_property_list():
							if str(prop["name"]).contains("cable") or str(prop["name"]).contains("cord"):
								fields.append("%s=%s" % [prop["name"], holder.get(prop["name"])])
						print("[gamemenu]    its cord starts on %s (%s, %s) in tree=%s path=%s fields: %s" % [holder.name,
							holder.get_class(), script.resource_path if script != null else "-", holder.is_inside_tree(),
							holder.get_path() if holder.is_inside_tree() else "-", ", ".join(fields)])
	for node: Node in get_tree().get_nodes_in_group("spawned"):
		print("[gamemenu] in the spawned group: %s" % node.get_path())
	for id: int in stages:
		var one: Node = stages[id]
		if not is_instance_valid(one):
			continue
		for key: String in one._things:
			if not key.contains("zzz"):
				continue
			var mic: Node3D = one._things[key]["thing"]
			for node: Node in mic.find_children("*", "", true, false):
				if node is Node3D and (node as Node3D).is_visible_in_tree() and not (node is CollisionShape3D):
					print("[gamemenu] mic part: %s (%s) top=%s" % [mic.get_path_to(node), node.get_class(), (node as Node3D).top_level])
	await _shoot("system_live")
	# `--scroll=PX`: the list scrolled so a row stands half out of its window,
	# where a tile's thing must not show past the list's edge.
	if _scroll != 0:
		for node: Node in (view as Node).find_children("*", "ScrollContainer", true, false):
			var sc := node as ScrollContainer
			if sc.is_visible_in_tree() and sc.get_v_scroll_bar().max_value > sc.size.y:
				sc.scroll_vertical += _scroll
				print("[gamemenu] scrolled %s by %d to %d" % [sc.name, _scroll, sc.scroll_vertical])
				break
		await _settle(120)
		await _shoot("system_scrolled")
		var side := camera.transform
		camera.position += Vector3(0, -0.45, 0)
		camera.look_at(camera.position + Vector3(0, 0.5, -1.2))
		await _settle(30)
		await _shoot("system_scrolled_below")
		# From above, at the panel's bottom edge: what a cut bottom row leaves under the menu.
		camera.transform = side
		camera.position += Vector3(0, 0.55, -0.1)
		camera.look_at(Vector3(camera.position.x, -0.45, -0.6))
		await _settle(30)
		await _shoot("system_scrolled_above")
		camera.transform = side
	if stage != null:
		for tile: Control in stage._tiles:
			if stage._things.has(str((stage._tiles[tile] as Dictionary)["key"])):
				stage.hover(tile, true)
				break
		await _settle(40)
		await _shoot("system_hover")
	if not _turn.is_empty():
		var turned: Button = null
		for node: Node in (view as Node).find_children("*", "Button", true, false):
			var label := node.get_node_or_null("TileName") as Label
			if label != null and label.text == _turn and (node as Control).is_visible_in_tree():
				turned = node
		if turned == null:
			print("[gamemenu] no tile named '%s' to turn" % _turn)
			return
		var before: Dictionary = AppPrefs.spawn_defaults.duplicate(true)
		turned.mouse_entered.emit()
		await _settle(30)
		for arg: String in OS.get_cmdline_user_args():
			if arg.begins_with("--turns="):
				# Turned that many colors (negative: backward) and left pointed at, so
				# the thing stands lifted out of its tile: turned.png, turned_side.png.
				for i in absi(int(arg.trim_prefix("--turns="))):
					view.turn_pointed_tile(signi(int(arg.trim_prefix("--turns="))))
					await _settle(6)
				print("[gamemenu] turned to %s, token %s" % [turned.get_meta(&"hold_shown", ""), turned.get_meta(&"spawn_token", "")])
				await _settle(240)
				for one: Variant in view._spawn_stages.values():
					if is_instance_valid(one) and (one as MenuTileStage)._tiles.has(turned):
						(one as MenuTileStage).hover(turned, true)
				await _settle(45)
				await _shoot("turned")
				camera.position = Vector3(0.55, 0.15, 0.7)
				camera.look_at(Vector3(-0.3, 0.2, 0.0))
				await _settle(10)
				await _shoot("turned_side")
				if "--clear-test" in OS.get_cmdline_user_args():
					await _clear_test()
				AppPrefs.spawn_defaults = before
				AppPrefs.save_prefs()
				return
		if "--strip" in OS.get_cmdline_user_args():
			# The color strip in the tile's corner as a turn slides it: every frame
			# of one turn to the next color (run with --fixed-fps 60), strip_NN.png,
			# with where the tile's corner is in the picture for a crop.
			var corner := turned.get_global_transform().origin + Vector2(turned.size.x, 0.0) * turned.get_global_transform().get_scale()
			print("[gamemenu] strip: the tile's top right corner is at %s of %s panel px" % [corner, _host_px(turned)])
			await _shoot("strip_00")
			view.turn_pointed_tile(1)
			for i in range(1, 20):
				await _shoot("strip_%02d" % i)
			AppPrefs.spawn_defaults = before
			AppPrefs.save_prefs()
			return
		var shot := 0
		for dir: int in [1, 1, 1, -1, -1]:
			var ok: bool = view.turn_pointed_tile(dir)
			print("[gamemenu] turn %+d: %s, shown %s, token %s" % [dir, ok,
				turned.get_meta(&"hold_shown", ""), turned.get_meta(&"spawn_token", "")])
			# Until the arriving thing has been built, then the slide slowed.
			for i in 240:
				await get_tree().process_frame
				if stage != null and stage._things.has(MenuTileStage.key_of(
						"token:" + str(turned.get_meta(&"spawn_token", "")), false)):
					break
			# The slide stepped by hand: a shot takes longer than the turn does.
			if stage != null:
				stage.set_process(false)
				for i in 13:
					if stage._tiles.has(turned):
						(stage._tiles[turned] as Dictionary)["slide"] = i / 12.0 * 0.999
					stage.place()
					await _settle(2)
					await _shoot("turn_%02d" % shot)
					shot += 1
				stage.set_process(true)
			await _settle(30)
			await _shoot("turn_%02d" % shot)
			shot += 1
		AppPrefs.spawn_defaults = before
		AppPrefs.save_prefs()
		print("[gamemenu] turn: defaults put back")
		return
	if not _hold.is_empty():
		var held: Button = null
		for node: Node in (view as Node).find_children("*", "Button", true, false):
			var label := node.get_node_or_null("TileName") as Label
			if label != null and label.text == _hold and (node as Control).is_visible_in_tree():
				held = node
		if held == null or not held.has_node("HoldPress"):
			print("[gamemenu] no tile named '%s' that can be held" % _hold)
		else:
			if stage != null:
				stage.hover(null, false)
			(held.get_node("HoldPress") as HoldPress).held.emit()
			# No pointer is over it here: say which tile was held.
			var frame := held.get_global_transform()
			view._options_anchor = Rect2(frame.origin, held.size * frame.get_scale())
			view._fit_options_card()
			await _settle(40)
			# A card of picture choices (a console's colors): until each has its
			# picture, or a minute, and how many never got one.
			var waiting := 0
			for i in 3600:
				waiting = 0
				for blank: Node in (view._spawn_options_panel as Node).find_children("Blank", "Panel", true, false):
					if (blank as Control).visible:
						waiting += 1
				if waiting == 0:
					break
				await get_tree().process_frame
			print("[gamemenu] options card: %d choices still without a picture" % waiting)
			# With live 3D on, each choice's thing stands behind a hole of its own
			# (SpawnMenuSpawnView._stand_on_choice): until all do, or no
			# more have come for two seconds (one scrolled out of the card's view never does).
			var holes: Array[Control] = []
			var standing := 0
			var stood := 0
			var still := 0
			for i in 3600:
				holes.clear()
				standing = 0
				for hole: Node in (view._spawn_options_panel as Node).find_children("Hole", "ColorRect", true, false):
					holes.append(hole as Control)
					if (hole as Control).visible:
						standing += 1
				still = still + 1 if standing == stood else 0
				stood = standing
				if standing == holes.size() or (standing > 0 and still > 120):
					break
				await get_tree().process_frame
			print("[gamemenu] options card: %d of %d choices stand in 3D" % [standing, holes.size()])
			var popout: Node3D = view._options_popout
			print("[gamemenu] options card: made=%s visible=%s size=%s on_card=%s" % [popout != null,
				popout != null and popout.visible, popout._viewport.viewport_size if popout != null else Vector2.ZERO,
				view._on_options_card()])
			await _shoot("card")
			# The choices below the card's edge, a page at a time.
			for node: Node in (view._spawn_options_panel as Node).find_children("*", "ScrollContainer", true, false):
				var long := node as ScrollContainer
				var bar := long.get_v_scroll_bar()
				var page := 1
				while bar.visible and long.scroll_vertical < int(bar.max_value - bar.page) and page < 6:
					long.scroll_vertical += int(bar.page * 0.9)
					await _settle(180)
					await _shoot("card_page%d" % (page + 1))
					page += 1
				long.scroll_vertical = 0
			await _settle(60)
			camera.position = Vector3(0.55, 0.05, 0.7)
			camera.look_at(Vector3(-0.05, 0.05, 0.0))
			await _settle(10)
			await _shoot("card_side")
			if not holes.is_empty() and is_instance_valid(view._card_stage):
				var pointed := holes[mini(5, holes.size() - 1)].get_parent() as Control
				view._card_stage.hover(pointed, true)
				camera.position = Vector3(0.0, 0.0, 0.83)
				camera.look_at(Vector3(0.0, 0.0, 0.0))
				await _settle(60)
				print("[gamemenu] options card: pointed at %s" % (pointed as Button).text)
				await _shoot("card_hover")
			return
	camera.position = Vector3(0.62, 0.05, 0.62)
	camera.look_at(Vector3(-0.05, 0.05, 0.0))
	await _settle(10)
	await _shoot("system_side")


## Six seconds of the camera swinging from one side of the panel to the other
## and back, leaning in, with a tile pointed at through the middle of it: what
## standing in front of the menu and moving your head shows.
func _record_orbit(camera: Camera3D, stage: Node3D, tile: Control) -> void:
	const FRAMES := 180
	for i in FRAMES:
		var t := float(i) / float(FRAMES - 1)
		var swing := sin(t * TAU) * 0.62
		var lean := 0.80 - 0.16 * sin(t * PI)
		camera.position = Vector3(sin(swing) * lean, 0.04 + 0.10 * sin(t * TAU * 0.5), cos(swing) * lean)
		camera.look_at(Vector3(0.0, 0.02, 0.0))
		if stage != null:
			if i == 50:
				stage.hover(tile, true)
			elif i == 120:
				stage.hover(tile, false)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		@warning_ignore("integer_division")
		img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
		img.save_png(_out.path_join("f_%05d.png" % i))
	print("[gamemenu] orbit: %d frames in %s" % [FRAMES, _out])


## One of the Spawn page's own tabs on the 3D panel, its tiles' things built by
## the controller's spawn code (borrowed, in the tree: a case's paper is decoded
## through it).
func _shoot_tab(menu: Control, view: Variant, camera: Camera3D) -> void:
	var ctl := Node3D.new()
	ctl.name = "BorrowedController"
	add_child(ctl)
	ctl.set_script(load("res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"))
	ctl.set_process(false)
	ctl.set_physics_process(false)
	ctl.set_process_input(false)
	ctl.set_process_unhandled_input(false)
	view.set_token_builder(ctl.build_for_picture)
	var found := false
	for node: Node in menu.find_children("*", "TabContainer", true, false):
		var tabs := node as TabContainer
		for i in tabs.get_tab_count():
			if tabs.get_tab_title(i) == _tab:
				tabs.current_tab = i
				found = true
	if not found:
		print("[gamemenu] tab: FAIL, no tab titled '%s'" % _tab)
		return
	await _settle(600)
	if not _kavita.is_empty():
		# The folder's side as it is, then Kavita's chip (in memory: the player's
		# own choice of side is not written over).
		await _shoot("books_folder")
		AppPrefs.books_source = AppPrefs.BOOKS_KAVITA
		view._populate_books_tab()
		await _settle(60)
		await _shoot_kavita(menu)
		return
	if not _komga.is_empty():
		await _shoot("books_folder")
		AppPrefs.books_source = AppPrefs.BOOKS_KOMGA
		view._populate_books_tab()
		await _settle(60)
		await _shoot_kavita(menu, "KomgaBrowser", "komga", _komga)
		return
	var stages := 0
	var things := 0
	var first: Control = null
	var first_stage: MenuTileStage = null
	for one: Variant in _all_stages():
		var stage := one as MenuTileStage
		if not is_instance_valid(stage) or stage._hidden():
			continue
		stages += 1
		things += stage._things.size()
		for tile: Control in stage._tiles:
			if first == null and stage._things.has(str((stage._tiles[tile] as Dictionary)["key"])):
				first = tile
				first_stage = stage
	print("[gamemenu] tab %s: %d stage(s) showing, %d thing(s) standing, baker %s" % [_tab, stages, things, view._thumbs.stats()])
	await _shoot("tab")
	if first != null:
		first_stage.hover(first, true)
		await _settle(45)
		await _shoot("tab_hover")
	camera.position = Vector3(0.62, 0.05, 0.62)
	camera.look_at(Vector3(-0.05, 0.05, 0.0))
	await _settle(10)
	await _shoot("tab_side")


## Kavita's pages on the Books tab, driven as presses on its tiles drive them.
func _shoot_kavita(menu: Control, browser_class := "KavitaBrowser", prefix := "kavita", library_name := "") -> void:
	if library_name.is_empty():
		library_name = _kavita
	var found := menu.find_children("*", browser_class, true, false)
	var browser := found[0] as MediaBrowser if not found.is_empty() else null
	if browser == null or not browser.visible:
		print("[gamemenu] %s: FAIL, no %s on the Books tab (is OPTIONS > Media set up?)" % [prefix, browser_class])
		return
	var loaded := func() -> bool: return browser._status.text.is_empty()
	await _until(func() -> bool: return not browser._libraries.is_empty(), 900)
	await _settle(120)
	await _shoot(prefix + "_home")
	var library := {}
	for one: Dictionary in browser._libraries:
		if str(one.get("name", "")) == library_name:
			library = one
	if library.is_empty():
		print("[gamemenu] " + prefix + ": FAIL, no library '%s' among %s" % [library_name,
			str(browser._libraries.map(func(l: Dictionary) -> String: return str(l.get("name", ""))))])
		return
	browser._open_library(library)
	await _until(loaded, 1800)
	await _settle(600)
	print("[gamemenu] " + prefix + " %s: %d series as %s" % [library_name, browser._series_all.size(),
		"tiles" if browser._tiled else "rows"])
	await _shoot(prefix + "_series")
	if browser._series_all.is_empty():
		return
	browser._open_series(browser._series_all[0])
	await _until(loaded, 1800)
	await _settle(600)
	print("[gamemenu] " + prefix + " series '%s': %d book(s)" % [browser._series.get("name", ""), browser._books_all.size()])
	await _shoot(prefix + "_books")
	# Scrolled: the chips and the header stay where they are. Then as rows, by
	# the header's button, and back.
	var scroll: Node = browser.get_parent()
	while scroll != null and not (scroll is ScrollContainer):
		scroll = scroll.get_parent()
	if scroll != null:
		(scroll as ScrollContainer).scroll_vertical = 260
		await _settle(60)
		print("[gamemenu] " + prefix + " scrolled to %d" % (scroll as ScrollContainer).scroll_vertical)
		await _shoot(prefix + "_scrolled")
		(scroll as ScrollContainer).scroll_vertical = 0
	if browser._view_btn.visible:
		var tiles := AppPrefs.book_tiles
		browser._view_btn.pressed.emit()
		await _settle(120)
		await _shoot(prefix + "_rows")
		browser._view_btn.pressed.emit()
		AppPrefs.set_book_tiles(tiles)
		await _settle(120)
	if not _kavita_keep or browser._books_all.is_empty():
		return
	var book: Dictionary = browser._books_all[0]
	for one: Dictionary in browser._books_all:
		if int(one.bytes) < int(book.bytes):
			book = one
	browser._enqueue(book)
	await _until(func() -> bool: return browser._active_pct > 0 or not KavitaArtCache._is_id(browser._active_id), 600)
	await _shoot(prefix + "_down")
	await _until(func() -> bool: return not KavitaArtCache._is_id(browser._active_id), 7200)
	print("[gamemenu] " + prefix + " kept '%s': %s" % [book.name, "on the device" if FileAccess.file_exists(str(book.path)) else "FAILED"])
	await _settle(900)
	var standing := 0
	for one: Variant in _all_stages():
		var stage := one as MenuTileStage
		if is_instance_valid(stage):
			standing += stage._things.size()
	print("[gamemenu] " + prefix + ": %d thing(s) standing in tiles" % standing)
	await _shoot(prefix + "_kept")


## Wait for `done`, at most `frames` frames.
func _until(done: Callable, frames: int) -> void:
	for i in frames:
		if done.call():
			return
		await get_tree().process_frame


## The tile's picture pressed, as a hand presses it: what stands in it flies out
## to the cartridge the press made, and the next one grows into the box. The
## controller's own spawn code places it (no hand here, so it stays where a
## spawn starts, held still: this scene has no floor). Says where it ended, as
## the panel sees it: +z is the player's side.
func _record_spawn(camera: Camera3D, panel: Node3D, menu: Control, view: Variant, stage: Node3D,
		tile: Control) -> void:
	var ctl := Node3D.new()
	ctl.name = "BorrowedController"
	add_child(ctl)
	ctl.global_transform = panel.global_transform
	# Given its script once in the tree: its _ready (the rig's wiring) never runs.
	ctl.set_script(load("res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"))
	ctl.set_process(false)
	ctl.set_physics_process(false)
	ctl.set_process_input(false)
	ctl.set_process_unhandled_input(false)
	menu.spawn_cartridge_requested.connect(ctl._on_spawn_cartridge_requested)
	view.spawn_case_requested.connect(ctl._on_spawn_case_requested)
	camera.position = Vector3(0.30, 0.10, 0.95)
	camera.look_at(Vector3(-0.12, 0.05, 0.12))
	# A room's light, for what is made: the tiles' things have the stage's own.
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40.0, 25.0, 0.0)
	add_child(sun)
	const FRAMES := 150
	var made: Node3D = null
	for i in FRAMES:
		if i == 20:
			if _spawn_other:
				(tile.find_child("Other", true, false) as Button).pressed.emit()
			else:
				(tile.find_child("HoldPress", true, false) as HoldPress).clicked.emit()
		if made == null:
			for node: Node in get_tree().get_nodes_in_group("spawned").slice(0, 1):
				made = node as Node3D
				if made is RigidBody3D:
					(made as RigidBody3D).freeze = true
				print("[gamemenu] spawn: %s made at frame %d, %s from the panel (+z is the player's side)" % [
					made.name, i, panel.to_local(made.global_position)])
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		@warning_ignore("integer_division")
		img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
		img.save_png(_out.path_join("f_%05d.png" % i))
	if made == null:
		print("[gamemenu] spawn: FAIL, nothing was made")
		return
	var at := panel.to_local(made.global_position)
	var flights := get_tree().current_scene.find_children("SpawnFlight*", "", true, false).size()
	print("[gamemenu] spawn: %s ended %s from the panel, drawn %s, flights left %d, the stage holds %d: %s" % [
		made.name, at, made.visible, flights, stage._things.size() if is_instance_valid(stage) else -1,
		"PASS" if at.z > 0.0 and made.visible and flights == 0 else "FAIL"])


## Every tile stage in the tree (the stage keeps no list of them any more).
func _all_stages() -> Array:
	var out: Array = []
	for node: Node in get_tree().root.find_children("*", "Node3D", true, false):
		if node is MenuTileStage:
			out.append(node)
	return out


## What a clear shell lifted out of its tile is drawn over, from the same camera:
## clear_shell_off.png the shell's two passes hidden (what is inside it, and the
## menu behind), clear_panel_depth.png the panel writing depth (a shell behind its
## face is then hidden by it), clear_opaque.png the shell drawn solid in its own
## color. And how much of the thing is behind the panel's face.
func _clear_test() -> void:
	var host := get_node("SpawnMenuViewport") as XRToolsViewport2DIn3D
	var thing: Node3D = null
	for one: Variant in _all_stages():
		var stage := one as MenuTileStage
		if is_instance_valid(stage) and not stage._hover_key.is_empty() and stage._things.has(stage._hover_key):
			thing = (stage._things[stage._hover_key] as Dictionary)["thing"] as Node3D
	if thing == null:
		print("[gamemenu] clear: no lifted thing")
		return
	var shells: Array = []
	var behind := 0
	var front := 0
	for node: Node in thing.find_children("*", "GeometryInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(i)
			if mat is ShaderMaterial and (mat as ShaderMaterial).shader == CartridgeColor.CLEAR_SHADER:
				shells.append([mi, i, mat])
		# Where its vertices are, along the panel's facing (+z out of the panel).
		var arrays := mi.mesh.surface_get_arrays(0)
		for v: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			var z := host.to_local(mi.global_transform * v).z
			if z < -0.001:
				behind += 1
			else:
				front += 1
	var kinds := {}
	for node: Node in thing.find_children("*", "GeometryInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(i)
			var said := "none"
			if mat is ShaderMaterial:
				var sm := mat as ShaderMaterial
				said = "shader %s prio %d next %s" % [sm.shader.resource_path.get_file() if sm.shader else "?", sm.render_priority,
					(sm.next_pass as ShaderMaterial).shader.resource_path.get_file() if sm.next_pass is ShaderMaterial else "-"]
			elif mat is BaseMaterial3D:
				var bm := mat as BaseMaterial3D
				said = "standard transp %d prio %d depth %d alpha %.2f blend %d" % [bm.transparency, bm.render_priority,
					bm.depth_draw_mode, bm.albedo_color.a, bm.blend_mode]
			kinds[said] = int(kinds.get(said, 0)) + 1
			if mat is ShaderMaterial and str((mat as ShaderMaterial).shader.resource_path).contains("clear"):
				shells.append([mi, i, mat])
	for said: String in kinds:
		print("[gamemenu] clear: %d surface(s): %s" % [kinds[said], said])
	print("[gamemenu] clear: %d clear surface(s); of the thing's vertices %d in front of the panel's face, %d behind it" % [
		shells.size(), front, behind])
	var panel_mat := host.get("_screen_material") as StandardMaterial3D
	print("[gamemenu] clear: the panel is %s, render_priority %d, depth_draw %d; the shell's passes are at %d and %d" % [
		["opaque", "alpha", "scissor", "hash", "depth pre-pass"][panel_mat.transparency] if panel_mat else "?",
		panel_mat.render_priority if panel_mat else -99, panel_mat.depth_draw_mode if panel_mat else -1,
		CartridgeColor.CLEAR_FILTER_PRIORITY - 1, CartridgeColor.CLEAR_FILTER_PRIORITY])
	for entry: Array in shells:
		(entry[0] as MeshInstance3D).set_surface_override_material(int(entry[1]), _invisible())
	await _settle(4)
	await _shoot("clear_shell_off")
	for entry: Array in shells:
		(entry[0] as MeshInstance3D).set_surface_override_material(int(entry[1]), entry[2])
	if panel_mat != null:
		panel_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	await _settle(4)
	await _shoot("clear_panel_depth")
	if panel_mat != null:
		panel_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
		# The panel in the OPAQUE pass: it writes depth, a tile's hole (alpha 0)
		# still cut out of it, and every see-through thing is drawn after it and
		# tested against it, whatever its priority.
		panel_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		panel_mat.alpha_scissor_threshold = 0.5
		panel_mat.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
		await _settle(4)
		await _shoot("clear_scissor")
		panel_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for entry: Array in shells:
		var solid := StandardMaterial3D.new()
		solid.albedo_color = ((entry[2] as ShaderMaterial).get_shader_parameter("tint") as Color)
		(entry[0] as MeshInstance3D).set_surface_override_material(int(entry[1]), solid)
	await _settle(4)
	await _shoot("clear_opaque")


func _invisible() -> Material:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0, 0, 0, 0)
	return m


func _host_px(control: Control) -> Vector2:
	return Vector2(control.get_viewport().size)


func _shoot(shot: String) -> void:
	await RenderingServer.frame_post_draw
	var err := get_viewport().get_texture().get_image().save_png(_out.path_join(shot + ".png"))
	print("[gamemenu] %s.png %s" % [shot, error_string(err)])


func _settle(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


## Every distinct texture the things standing on the tiles draw with, summed from
## each one's own format and size (performance.md, "Memory census": Godot's list
## sees almost none of the textures made at run time). Imported ones (a file of
## their own) are shared with the room; made ones are a game's art.
static func count_textures(stage: Node3D, tag := "[gamemenu]") -> void:
	var seen := {}
	var made := 0
	var made_n := 0
	var files := 0
	var rows: Array = []
	for entry: Variant in stage._things.values():
		var thing := (entry as Dictionary).get("thing") as Node3D
		if not is_instance_valid(thing):
			continue
		var nodes: Array[Node] = [thing]
		nodes.append_array(thing.find_children("*", "MeshInstance3D", true, false))
		for node: Node in nodes:
			var drawn := node as MeshInstance3D
			if drawn == null or drawn.mesh == null:
				continue
			var mats: Array[Material] = [drawn.material_override]
			for i in drawn.mesh.get_surface_count():
				mats.append(drawn.get_surface_override_material(i))
				mats.append(drawn.mesh.surface_get_material(i))
			for mat: Material in mats:
				for tex: Texture2D in _textures_of(mat):
					if seen.has(tex.get_instance_id()):
						continue
					seen[tex.get_instance_id()] = true
					var img := tex.get_image()
					if img == null:
						continue
					var bytes := img.get_data_size()
					var path := tex.resource_path
					if not path.is_empty() and not path.contains("::"):
						files += bytes
					else:
						made += bytes
						made_n += 1
						rows.append([bytes, "%s %dx%d format %s from %s" % [thing.name, img.get_width(), img.get_height(),
							str(img.get_format()), path if not path.is_empty() else "(made here)"]])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	print(tag + " textures of %d things: made at run time %d, %.1f MiB; imported (shared with the room) %.1f MiB"
		% [stage._things.size(), made_n, made / 1048576.0, files / 1048576.0])
	print(tag + " art made so far: %d pictures, %.1f ms on workers (%.1f ms each), compression mode %d"
		% [MediaArtCache.made, MediaArtCache.made_usec / 1000.0,
		MediaArtCache.made_usec / 1000.0 / maxi(MediaArtCache.made, 1), MediaArtCache.compression_mode()])
	for row: Array in rows:
		print(tag + "   %.2f MiB %s" % [int(row[0]) / 1048576.0, row[1]])


static func _textures_of(mat: Material) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	if mat is BaseMaterial3D:
		for prop: String in MenuTwinParts.PICTURES:
			var t: Variant = mat.get(prop)
			if t is Texture2D:
				out.append(t)
	elif mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
		for u: Dictionary in (mat as ShaderMaterial).shader.get_shader_uniform_list():
			var t: Variant = (mat as ShaderMaterial).get_shader_parameter(str(u["name"]))
			if t is Texture2D:
				out.append(t)
	return out


## --textures: every texture the things standing in the tiles hold, by any property of any node or
## resource under a stage, largest first. An upload stall is made of these (performance.md).
func _say_textures(stages: Dictionary) -> void:
	var found := {}
	var seen := {}
	for id: int in stages:
		var stage: Node = stages[id]
		if is_instance_valid(stage):
			_gather_textures(stage, "", found, seen, 0)
	var rows: Array = []
	var total := 0.0
	for tex: Texture2D in found:
		var fmt := RenderingServer.texture_get_format(tex.get_rid())
		var img := tex.get_image()
		var bytes := float(img.get_data_size()) if img != null else 0.0
		total += bytes
		rows.append([bytes, "%5.1f MiB %dx%d format %d %s '%s' at %s" % [bytes / 1048576.0, tex.get_width(), tex.get_height(), fmt,
			tex.get_class(), tex.resource_path.right(70), found[tex]]])
	rows.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	print("[gamemenu] textures the standing things hold: %d, %.1f MiB" % [rows.size(), total / 1048576.0])
	for row: Array in rows.slice(0, 16):
		print("[gamemenu]   %s" % row[1])
	# And their mesh buffers, which go to the GPU through the same transfers.
	var meshes := {}
	for id: int in stages:
		var stage: Node = stages[id]
		if not is_instance_valid(stage):
			continue
		for node: Node in stage.find_children("*", "MeshInstance3D", true, false):
			var mesh := (node as MeshInstance3D).mesh
			if mesh == null or meshes.has(mesh):
				continue
			var largest := 0
			var sum := 0
			var verts := 0
			for i in mesh.get_surface_count():
				var surf := RenderingServer.mesh_get_surface(mesh.get_rid(), i)
				verts += int(surf.get("vertex_count", 0))
				for part: String in ["vertex_data", "attribute_data", "skin_data", "index_data"]:
					var size := (surf.get(part, PackedByteArray()) as PackedByteArray).size()
					largest = maxi(largest, size)
					sum += size
				for lod: Dictionary in surf.get("lods", []):
					sum += (lod.get("index_data", PackedByteArray()) as PackedByteArray).size()
			meshes[mesh] = [sum, "%5.1f MiB in all, largest buffer %.1f MiB, %d surfaces, %d vertices: %s on %s" % [sum / 1048576.0,
				largest / 1048576.0, mesh.get_surface_count(), verts, mesh.resource_path.right(60), stage.get_path_to(node)]]
	var mesh_rows: Array = meshes.values()
	mesh_rows.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	var mesh_total := 0.0
	for row: Array in mesh_rows:
		mesh_total += float(row[0])
	print("[gamemenu] meshes the standing things hold: %d, %.1f MiB" % [mesh_rows.size(), mesh_total / 1048576.0])
	for row: Array in mesh_rows.slice(0, 12):
		print("[gamemenu]   %s" % row[1])


func _gather_textures(what: Object, at: String, found: Dictionary, seen: Dictionary, depth: int) -> void:
	if what == null or seen.has(what.get_instance_id()) or depth > 8:
		return
	seen[what.get_instance_id()] = true
	if what is Texture2D and not (what is ViewportTexture):
		if not found.has(what):
			found[what] = at
		return
	for prop: Dictionary in what.get_property_list():
		if int(prop["usage"]) & (PROPERTY_USAGE_STORAGE | PROPERTY_USAGE_SCRIPT_VARIABLE) == 0 and prop["type"] != TYPE_OBJECT:
			continue
		var value: Variant = what.get(prop["name"])
		if value is Resource:
			_gather_textures(value as Resource, "%s.%s" % [at, prop["name"]], found, seen, depth + 1)
		elif value is Array:
			for one: Variant in value as Array:
				if one is Resource:
					_gather_textures(one as Resource, "%s.%s[]" % [at, prop["name"]], found, seen, depth + 1)
	if what is MeshInstance3D and (what as MeshInstance3D).mesh != null:
		for i in (what as MeshInstance3D).mesh.get_surface_count():
			var mat := (what as MeshInstance3D).get_active_material(i)
			if mat != null:
				_gather_textures(mat, "%s:surface%d" % [at, i], found, seen, depth + 1)
			if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
				for u: Dictionary in (mat as ShaderMaterial).shader.get_shader_uniform_list():
					var value: Variant = (mat as ShaderMaterial).get_shader_parameter(u["name"])
					if value is Texture2D:
						_gather_textures(value as Texture2D, "%s:surface%d.%s" % [at, i, u["name"]], found, seen, depth + 1)
	if what is Node:
		for child: Node in (what as Node).get_children(true):
			_gather_textures(child, "%s/%s" % [at.get_file() if depth > 3 else at, child.name], found, seen, depth if child is Node else depth + 1)



## Texture memory now, and how many covers the two art caches hold.
func _say_textures_now(when: String, view: Variant) -> void:
	print("[gamemenu] textures %s: %.0f MiB in all; the caches hold %d RomM covers and %d scraped pictures" % [when,
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
		(view.romm_art._textures as Dictionary).size() if view.romm_art != null else 0,
		(view.scraped_art._textures as Dictionary).size() if view.scraped_art != null else 0])


func _time_scroll(view: Variant, menu: Control) -> void:
	_say_textures_now("before any games page is opened", view)
	MenuFrameCosts.on = true
	MenuFrameCosts.take()
	MenuFrameCosts.totals()
	var began := Time.get_ticks_usec()
	view._cartridges_browser.open_system(_games)
	var call_ms := (Time.get_ticks_usec() - began) / 1000.0
	# The frames the open itself makes late.
	var worst := 0.0
	var late := 0
	var prev := Time.get_ticks_usec()
	var first_frames := PackedStringArray()
	for i in 90:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - prev) / 1000.0
		prev = now
		worst = maxf(worst, ms)
		late += 1 if ms > 13.9 else 0
		if i < 4:
			first_frames.append("%.0f ms (menu code: %s)" % [ms, MenuFrameCosts.take(2.0)])
	print("[gamemenu]   the first frames after the call: " + "; ".join(first_frames))
	print("[gamemenu] open %s: %d rows; the call %.1f ms, then worst frame %.1f ms, %d of 90 late" % [_games,
		(view._romm_rows as Array).size(), call_ms, worst, late])
	print("[gamemenu]   menu code: " + MenuFrameCosts.totals())
	await _settle(240)
	# Back to the systems and in again (`--then=<system>` for another system's page): an open
	# with the tiles already there.
	for again: String in ([_then, _games] if not _then.is_empty() else [_games]):
		var vmem := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0
		view._cartridges_browser._on_detail_back()
		await _settle(60)
		var vmem_home := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0
		MenuFrameCosts.take()
		began = Time.get_ticks_usec()
		view._cartridges_browser.open_system(again)
		call_ms = (Time.get_ticks_usec() - began) / 1000.0
		worst = 0.0
		late = 0
		prev = Time.get_ticks_usec()
		for i in 90:
			await get_tree().process_frame
			var now2 := Time.get_ticks_usec()
			var ms2 := (now2 - prev) / 1000.0
			prev = now2
			worst = maxf(worst, ms2)
			late += 1 if ms2 > 13.9 else 0
		print("[gamemenu] open %s again: %d rows, %d tiles kept; the call %.1f ms, then worst frame %.1f ms, %d of 90 late; textures %.0f MiB on the page, %.0f at the systems" % [
			again, (view._romm_rows as Array).size(), (view._romm_list as VirtualRowList)._pool.size(), call_ms, worst, late, vmem, vmem_home])
		await _settle(200)
	var list: VirtualRowList = view._romm_list
	var sc: ScrollContainer = list._scroll
	var top := float(sc.get_v_scroll_bar().max_value) - sc.size.y
	print("[gamemenu] list: %d rows, %d pooled tiles, %d px tall" % [list.get_row_count(), list._pool.size(), int(top)])
	for part: float in [0.0, 0.25, 0.5, 0.75, 0.97]:
		sc.scroll_vertical = int(top * part)
		await _settle(90)
		MenuFrameCosts.totals()
		var stage: Variant = view._game_tiles._stage if view._game_tiles != null else null
		# A steady drag: 40 px a frame for 90 frames.
		var dragged: Array = await _frames_while(sc, 40, 90)
		var drag_code := MenuFrameCosts.totals()
		await _settle(60)
		MenuFrameCosts.totals()
		var rest: Array = await _frames_while(sc, 0, 90)
		print("[gamemenu] at %3d%% (row ~%d): dragging avg %.1f ms, worst %.1f, %d of 90 late | at rest avg %.1f ms, worst %.1f | things held %d, nodes %d" % [
			int(part * 100), list.first_visible_index(), dragged[0], dragged[1], dragged[2], rest[0], rest[1],
			(stage._things as Dictionary).size() if is_instance_valid(stage) else 0,
			int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
		print("[gamemenu]   dragging, menu code: " + drag_code)
		print("[gamemenu]   at rest, menu code: " + MenuFrameCosts.totals())
	print("[gamemenu] baker %s" % [view._thumbs.stats()])
	_say_textures_now("after scrolling the list at five depths", view)
	# Down the whole list, a screen at a time, as fast as the covers can come.
	for at: int in range(0, int(top), 600):
		sc.scroll_vertical = at
		await _settle(8)
	await _settle(240)
	_say_textures_now("after going down the whole list a screen at a time", view)
	view._cartridges_browser._on_detail_back()
	await _settle(180)
	_say_textures_now("back at the systems", view)


## [avg ms, worst ms, late] over `frames` frames, scrolling `step` px in each.
func _frames_while(sc: ScrollContainer, step: int, frames: int) -> Array:
	var sum := 0.0
	var worst := 0.0
	var late := 0
	var prev := Time.get_ticks_usec()
	for i in frames:
		if step != 0:
			sc.scroll_vertical += step
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - prev) / 1000.0
		prev = now
		sum += ms
		worst = maxf(worst, ms)
		late += 1 if ms > 13.9 else 0
	return [sum / frames, worst, late]
