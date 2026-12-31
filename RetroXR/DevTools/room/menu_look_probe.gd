## menu_look_probe — how every page of the spawn menu LOOKS, in one pass.
##
## The before/after record for a restyle: the real menu at its real size in a
## viewport of its own, each top-level page shown in turn and, on a page that
## hosts sub-tabs, each of those. One PNG a page, at the menu's logical size.
##
## WINDOWED (headless draws nothing):
##
##     "$godot" --path RetroXR --resolution 640x480 --position 20,20 \
##         res://DevTools/room/menu_look_probe.tscn -- --out=/tmp/menu_look
##
## `--pictures` lends the menu the 3D controller's spawn code, which it has in
## the room and not here, so the tiles of things to spawn get their baked
## pictures; each tab is then given `--wait` seconds (8) to bake them.
## With `--ship` as well, every picture baked is then written to
## res://Textures/menu_thumbs/ as the game's shipped picture of that thing
## (MenuThumbBaker.SHIPPED_DIR), a mod's things left out. Run it after a model
## the menu spawns is added or changed, then the editor's import, and commit.
## `--games=snes` shows that system's games instead of walking the pages: the
## page as it opens, a screen further down, and the first game's own page.
## `--size=1600x1100` is the panel's size in viewport pixels, which the player
## can drag from 1600x1100 to 4000x2600 (CurvedPanel): a layout is not checked
## until it has been seen at both ends. `--only=SPAWN,OPTIONS` keeps it to some pages; `--theme=<id>` shows a menu
## theme other than the player's (not saved). It presses nothing but navigation.
## The pages are the machine's own: its systems, its games, its mods.
extends Node

const MENU := preload("res://Scenes/UI/spawn_menu.tscn")
var _size := Vector2i(2200, 1800)

var _out := "user://menu_look_probe"
var _only := PackedStringArray()
var _games := ""
var _system := ""
## `--rob-near`: the menu is told a R.O.B. stands by its spawn spot (no room here), so
## the R.O.B. sets' tiles carry their green "Sets up on the R.O.B. nearby".
var _rob_near := false
var _hold := ""
## `--tabs=Electronics,Power`: of a page's tabs, only these.
## `--pictures --ship --copies -- --no-mods`: the ship step for the menu's things.
## With `--stale`, only the things whose copies are stale (a file they are built
## from has changed: MenuThumbBaker.stale_copies, which menu_copy_fresh_tests
## fails on) or that have no copy yet; every other copy, picture and manifest
## row is left exactly as it is. With `--match=ps4,dualshock4` as well, only things with one of
## those in their token: a new item's, while something else is stale and not ready.
## Every token the pages stand for (every system's page, every color a tile
## turns to: SpawnView.collect_page_tokens) is built for real, and its picture
## (SHIPPED_DIR) and its copy (MenuThumbBaker.SHIPPED_COPIES, MenuCopyShipper)
## written where the game ships them from; the old copies are cleared first.
## Refused with a mod mounted (a mod may dress the game's own things). Run it
## after a model the menu shows is added or changed, then the editor's import.
var _tabs := PackedStringArray()
var _match := PackedStringArray()
var _pictures := false
var _ship := false
var _copies := false
var _repair := false
var _wait := 8.0
## `--tab-wait=S`: seconds on each tab before its still (a page that measures
## on a worker, OPTIONS > Storage); `--scrolls=N`: N more stills of each tab,
## each a page further down. `--open="Subtitle Font"`: of each tab holding a dropdown of that name, one more with its
## list open and one with its last option chosen (shown only, not saved).
var _tab_wait := 0.0
var _scrolls := 0
var _open := ""
var _theme := ""
## Never in the tree: only its spawn code is borrowed.
var _controller: Node3D = null
var _sub: SubViewport = null
var _menu: Control = null
var _shots := 0
const EXTRA_TOKENS := "res://DevTools/room/menu_extra_tokens.json"


## Sixty frames a second by the clock, with --disable-vsync. With vsync and the monitor asleep Windows
## hands out about four a second (13 s a thing instead of half of one, 2026-12-19); with neither, a thing
## had settled before its late textures were read, and the waits below, in game time, were over at once.
var _paced := 0


func _process(_delta: float) -> void:
	if DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED:
		return
	var left := 16667 - (Time.get_ticks_usec() - _paced)
	if left > 0:
		OS.delay_usec(left)
	_paced = Time.get_ticks_usec()


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--only="):
			_only = a.trim_prefix("--only=").to_upper().split(",", false)
		elif a == "--pictures":
			_pictures = true
		elif a == "--ship":
			_ship = true
		elif a == "--repair-parts":
			_repair = true
		elif a == "--copies":
			_copies = true
		elif a.begins_with("--match="):
			_match = a.trim_prefix("--match=").split(",", false)
		elif a.begins_with("--wait="):
			_wait = float(a.trim_prefix("--wait="))
		elif a.begins_with("--tab-wait="):
			_tab_wait = float(a.trim_prefix("--tab-wait="))
		elif a.begins_with("--scrolls="):
			_scrolls = int(a.trim_prefix("--scrolls="))
		elif a.begins_with("--open="):
			_open = a.trim_prefix("--open=")
		elif a.begins_with("--tabs="):
			_tabs = a.trim_prefix("--tabs=").to_upper().split(",", false)
		elif a.begins_with("--system="):
			_system = a.trim_prefix("--system=")
		elif a.begins_with("--hold="):
			_hold = a.trim_prefix("--hold=")
		elif a == "--rob-near":
			_rob_near = true
		elif a.begins_with("--games="):
			_games = a.trim_prefix("--games=")
		elif a.begins_with("--size="):
			var parts := a.trim_prefix("--size=").split("x")
			if parts.size() == 2:
				_size = Vector2i(int(parts[0]), int(parts[1]))
		elif a.begins_with("--theme="):
			_theme = a.trim_prefix("--theme=")
		elif a.begins_with("--mods="):
			_register_mods(a.trim_prefix("--mods=").split(",", false))
	if not _theme.is_empty():
		_set_theme(_theme)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	get_tree().create_timer(5400.0 if _copies else 300.0).timeout.connect(func() -> void:
		print("[lookprobe] TIMEOUT")
		get_tree().quit(1))

	_sub = SubViewport.new()
	_sub.size = _size
	_sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_sub.transparent_bg = false
	add_child(_sub)
	_menu = MENU.instantiate() as Control
	_sub.add_child(_menu)
	await _settle(90)

	if _pictures:
		_controller = Node3D.new()
		_controller.set_script(load("res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"))
		_menu.call("spawn_view").set_token_builder(_controller.build_for_picture)
		_menu.call("spawn_view")._bake_shipped = _ship
		if _ship:
			# A tile that already wears the picture the game ships never asks
			# for another: take it off, so each is made again as its tab is shown.
			var arts: Dictionary = _menu.call("spawn_view")._spawn_tile_art
			for token: String in arts:
				for art: TextureRect in arts[token]:
					if is_instance_valid(art):
						art.texture = null
		print("[lookprobe] pictures: spawn code borrowed from the controller")
		if _repair:
			await _repair_parts()
		if _copies:
			await _ship_everything()
			return
	if not _system.is_empty():
		await _shoot_system()
	if not _games.is_empty():
		await _shoot_games()
		print("[lookprobe] wrote %d stills to %s" % [_shots, ProjectSettings.globalize_path(_out)])
		get_tree().quit(0)
		return

	for page: Dictionary in _pages():
		var label := str(page["label"])
		if not _only.is_empty() and not _only.has(label.to_upper()):
			continue
		(page["button"] as BaseButton).pressed.emit()
		await _settle(40)
		var tabs := _visible_tabs()
		if tabs == null:
			await _shoot(label)
			continue
		for i in tabs.get_tab_count():
			if tabs.is_tab_hidden(i):
				continue
			if not _tabs.is_empty() and not _tabs.has(tabs.get_tab_title(i).to_upper()):
				continue
			tabs.current_tab = i
			await _settle(30)
			if _pictures:
				await get_tree().create_timer(_wait).timeout
			if _tab_wait > 0.0:
				await get_tree().create_timer(_tab_wait).timeout
			await _shoot("%s_%s" % [label, tabs.get_tab_title(i)])
			if not _open.is_empty():
				await _shoot_open(tabs, "%s_%s" % [label, tabs.get_tab_title(i)])
			for k in _scrolls:
				for node: Node in tabs.find_children("*", "ScrollContainer", true, false):
					var sc := node as ScrollContainer
					if sc.is_visible_in_tree():
						sc.scroll_vertical += int(sc.size.y * 0.9)
				await _settle(10)
				await _shoot("%s_%s_down%d" % [label, tabs.get_tab_title(i), k + 1])
	if _ship:
		_ship_pictures()
	print("[lookprobe] wrote %d stills to %s" % [_shots, ProjectSettings.globalize_path(_out)])
	get_tree().quit(0)


## `--pictures --ship --repair-parts -- --no-mods`: put right the texture parts
## that were shipped EMPTY (MenuCopyShipper.EMPTY_PART_BYTES), and nothing else.
## Only the things whose copies draw with one are built; each part is written
## again under the name it has (its name is its content, so a thing that paints
## the same picture writes the same file). No copy, picture or manifest is
## touched. Says how many are still empty: a part whose thing paints differently
## now has another name, and its copies want the full ship step.
func _repair_parts() -> void:
	if not _ship or not Mods.fingerprint().is_empty():
		print("[lookprobe] --repair-parts needs --ship and no mods (-- --no-mods): mods %s" % [Mods.fingerprint()])
		get_tree().quit(1)
		return
	var parts_dir := MenuCopyShipper.PARTS
	var empty := PackedStringArray()
	for file: String in DirAccess.get_files_at(parts_dir):
		if file.ends_with(".res") and MenuCopyShipper.is_empty_part(parts_dir.path_join(file)):
			empty.append(file)
	if empty.is_empty():
		print("[lookprobe] REPAIR OK: no part is empty")
		get_tree().quit(0)
		return
	var view: Variant = _menu.call("spawn_view")
	var baker: MenuThumbBaker = view._thumbs
	var tokens: Array = []
	for token: String in await view.collect_page_tokens():
		if not _is_mod_token(token):
			tokens.append(token)
	var more: Variant = JSON.parse_string(FileAccess.get_file_as_string(EXTRA_TOKENS))
	for token: Variant in (more if more is Array else []):
		if not tokens.has(str(token)):
			tokens.append(str(token))
	var wanted: Array = []
	for token: String in tokens:
		var file := MenuThumbBaker.SHIPPED_COPIES.path_join(MenuThumbBaker.shipped_name(token).get_basename() + ".scn")
		if not FileAccess.file_exists(file):
			continue
		for dep: String in ResourceLoader.get_dependencies(file):
			if empty.has(dep.get_slice("::", 2).get_file()) or empty.has(dep.get_file()):
				wanted.append(token)
				break
	print("[lookprobe] repair: %d empty part(s); %d of %d things draw with one: %s" % [empty.size(), wanted.size(),
		tokens.size(), ", ".join(PackedStringArray(wanted))])
	MenuThumbBaker.shipping = true
	MenuThumbBaker.repairing = true
	var waiting := {}
	for token: String in wanted:
		if baker.get_or_request_token(token, true) == null:
			waiting[token] = true
	var still := 0
	var last_left := -1
	while not waiting.is_empty() and still <= 120:
		await get_tree().create_timer(1.0).timeout
		for token: String in waiting.keys():
			if baker.get_or_request_token(token, true) != null or baker._failed.has(baker._token_key(token)):
				waiting.erase(token)
		still = still + 1 if waiting.size() == last_left else 0
		if waiting.size() != last_left:
			last_left = waiting.size()
			print("[lookprobe] repair: %d of %d left" % [waiting.size(), wanted.size()])
	MenuThumbBaker.shipping = false
	MenuThumbBaker.repairing = false
	var left := PackedStringArray()
	for file: String in empty:
		if MenuCopyShipper.is_empty_part(parts_dir.path_join(file)):
			left.append(file)
	print("[lookprobe] REPAIR %s: %d of %d empty part(s) written again%s" % ["OK" if left.is_empty() else "INCOMPLETE",
		empty.size() - left.size(), empty.size(), "" if left.is_empty() else "; still empty: " + ", ".join(left)])
	get_tree().quit(0 if left.is_empty() else 1)


## The ship step (--copies): every token's thing built, its copy and picture shipped.
func _ship_everything() -> void:
	if not _ship or not Mods.fingerprint().is_empty():
		print("[lookprobe] --copies needs --ship and no mods (-- --no-mods): mods %s" % [Mods.fingerprint()])
		get_tree().quit(1)
		return
	var view: Variant = _menu.call("spawn_view")
	var baker: MenuThumbBaker = view._thumbs
	MenuThumbBaker.shipping = true
	var began := Time.get_ticks_msec()
	var collect_only := "--collect-only" in OS.get_cmdline_user_args()
	var stale_only := "--stale" in OS.get_cmdline_user_args()
	# The old copies are set aside, not deleted: what is written now is all there
	# is, and only once it has been checked whole (_settle_ship) do they go. A
	# step that fails part way puts them back and exits non-zero.
	var shipped_dir := ProjectSettings.globalize_path(MenuThumbBaker.SHIPPED_COPIES)
	var kept_dir := shipped_dir + ".old"
	if not collect_only and not stale_only:
		_remove_tree(kept_dir)
		if DirAccess.dir_exists_absolute(shipped_dir) and DirAccess.rename_absolute(shipped_dir, kept_dir) != OK:
			print("[lookprobe] could not set the shipped copies aside: nothing shipped")
			get_tree().quit(1)
			return
		DirAccess.make_dir_recursive_absolute(shipped_dir.path_join("parts"))
	var tokens: Array = []
	for token: String in await view.collect_page_tokens():
		if not _is_mod_token(token):
			tokens.append(token)
	# The game's own things its pages offer only with a mod running, which this walk
	# cannot see (Tools/bake_mod_previews.py names any that are missing).
	var more: Variant = JSON.parse_string(FileAccess.get_file_as_string(EXTRA_TOKENS))
	for token: Variant in (more if more is Array else []):
		if not tokens.has(str(token)):
			tokens.append(str(token))
	if stale_only:
		# Only what has gone stale, or has no copy or no digest yet. The rest keep
		# their rows, so the manifest written at the end is still the whole of it.
		var stale: Dictionary = MenuThumbBaker.stale_copies()
		var kept := 0
		var again: Array = []
		for token: String in tokens:
			var row: Dictionary = MenuThumbBaker.manifest_row(token)
			if not _match.is_empty() and not _matches(token):
				continue
			if row.is_empty() or str(row.get("d", "")).is_empty() or stale.has(token):
				again.append(token)
				print("[lookprobe] stale: %s (%s)" % [token, str(stale.get(token, "never shipped with a digest"))])
		for token: String in MenuThumbBaker.manifest_tokens():
			if not again.has(token):
				baker.shipped_rows[token] = MenuThumbBaker.manifest_row(token)
				kept += 1
		print("[lookprobe] --stale: %d to ship again, %d kept as they are" % [again.size(), kept])
		if again.is_empty():
			MenuThumbBaker.shipping = false
			print("[lookprobe] SHIP OK: nothing is stale")
			get_tree().quit(0)
			return
		tokens = again
		# The walk asked for every tile it passed: built with `shipping` on, each was written again too.
		baker.drop_builds()
	print("[lookprobe] shipping %d things" % tokens.size())
	# `--collect-only`: the tokens, and nothing built or written.
	if collect_only:
		tokens.sort()
		print("[lookprobe] tokens: %s" % ", ".join(PackedStringArray(tokens)))
		MenuThumbBaker.shipping = false
		get_tree().quit(0)
		return
	var waiting := {}
	for token: String in tokens:
		if baker.get_or_request_token(token, true) == null:
			waiting[token] = true
	var last_left := -1
	var still := 0
	while not waiting.is_empty():
		await get_tree().create_timer(1.0).timeout
		for token: String in waiting.keys():
			if baker.get_or_request_token(token, true) != null or baker._failed.has(baker._token_key(token)):
				waiting.erase(token)
		if waiting.size() == last_left:
			still += 1
		else:
			still = 0
			last_left = waiting.size()
			print("[lookprobe] %d of %d left" % [waiting.size(), tokens.size()])
		if still > 120:
			print("[lookprobe] nothing moved for 120 s: %d left: %s" % [waiting.size(), ", ".join(PackedStringArray(waiting.keys().slice(0, 20)))])
			break
	var pictures_left_out := _ship_pictures(tokens)
	var manifest_err := baker.write_copy_manifest()
	if manifest_err != OK:
		print("[lookprobe] could not write the copies' manifest (%s)" % error_string(manifest_err))
	var missing := PackedStringArray()
	for token: String in tokens:
		if not baker.shipped_rows.has(token):
			missing.append(token)
	print("[lookprobe] shipped %d copies (%d parts) in %d s; no copy for %d: %s" % [baker.shipped_rows.size(),
		baker._shipper.wrote_parts if baker._shipper != null else 0, (Time.get_ticks_msec() - began) / 1000,
		missing.size(), ", ".join(missing)])
	MenuThumbBaker.shipping = false
	var whole := missing.is_empty() and pictures_left_out == 0 and manifest_err == OK \
		and FileAccess.file_exists(MenuThumbBaker.COPY_MANIFEST)
	if not whole and stale_only:
		# Written in place, so there is no old set to put back: say so.
		print("[lookprobe] SHIP FAILED (--stale): %d with no copy, %d pictures left out, manifest %s. Run the whole step."
			% [missing.size(), pictures_left_out, error_string(manifest_err)])
		get_tree().quit(1)
		return
	if not whole:
		# The shipped set stays as it was: the new one is thrown away.
		_remove_tree(shipped_dir)
		DirAccess.rename_absolute(kept_dir, shipped_dir)
		print("[lookprobe] SHIP FAILED: %d with no copy, %d pictures left out, manifest %s: the old copies are back"
			% [missing.size(), pictures_left_out, error_string(manifest_err)])
		get_tree().quit(1)
		return
	_remove_tree(kept_dir)
	print("[lookprobe] SHIP OK: %d copies, every picture, the manifest" % baker.shipped_rows.size())
	get_tree().quit(0)


static func _remove_tree(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub in DirAccess.get_directories_at(dir):
		_remove_tree(dir.path_join(sub))
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _matches(token: String) -> bool:
	for part in _match:
		if token.contains(part):
			return true
	return false


static func _is_mod_token(token: String) -> bool:
	var mod_id := RegEx.new()
	mod_id.compile("[a-z0-9_-]+[.][a-z0-9_.-]+:")
	return mod_id.search(token) != null or token.begins_with("mod:")


## A new picture's import settings, before the editor first sees it: left to itself it
## imports as Lossless, four times the memory (texture_import_tests thumbs/). The editor
## fills in the rest. One already imported keeps its own.
func _import_compressed(picture: String) -> void:
	var path := picture + ".import"
	if FileAccess.file_exists(path):
		return
	var cfg := ConfigFile.new()
	cfg.set_value("remap", "importer", "texture")
	cfg.set_value("params", "compress/mode", 2)
	cfg.set_value("params", "mipmaps/generate", false)
	var err := cfg.save(path)
	if err != OK:
		print("[lookprobe] could not write the import settings %s (%s)" % [path, error_string(err)])


## Write every token picture baked this run where the game ships them from.
## How many it left out.
func _ship_pictures(tokens: Array = []) -> int:
	var view: Variant = _menu.call("spawn_view")
	var baker: MenuThumbBaker = view._thumbs
	var dir := ProjectSettings.globalize_path(MenuThumbBaker.SHIPPED_DIR)
	DirAccess.make_dir_recursive_absolute(dir)
	var wrote := 0
	var skipped := PackedStringArray()
	for token: String in (tokens if not tokens.is_empty() else view._spawn_tile_art.keys()):
		if _is_mod_token(token):
			skipped.append(token)
			continue
		var tex := baker.get_or_request_token(token, true)
		if tex == null:
			skipped.append(token)
			continue
		var img := tex.get_image()
		var err := img.save_webp(dir.path_join(MenuThumbBaker.shipped_name(token)), true, 0.9)
		if err != OK or not FileAccess.file_exists(dir.path_join(MenuThumbBaker.shipped_name(token))):
			print("[lookprobe] could not write %s (%s)" % [token, error_string(err)])
			skipped.append(token)
			continue
		_import_compressed(dir.path_join(MenuThumbBaker.shipped_name(token)))
		wrote += 1
	# And what each of those things loads, so a player's first look at a page
	# reads them off the main thread (MenuThumbBaker.SHIPPED_LOADS). The game's
	# own files only: a mod's are learned where the mod is.
	var loads := {}
	var learned: Dictionary = baker.learned_loads()
	for key: String in learned:
		var own: Array = []
		for path: Variant in learned[key]:
			if not str(path).begins_with("res://mods/"):
				own.append(path)
		if not own.is_empty() and not _is_mod_token(key.trim_prefix("token:")):
			loads[key] = own
	var loads_file := FileAccess.open(ProjectSettings.globalize_path(MenuThumbBaker.SHIPPED_LOADS), FileAccess.WRITE)
	if loads_file != null:
		loads_file.store_string(JSON.stringify(loads, "\t", true))
		loads_file.close()
	print("[lookprobe] shipped what %d kinds of thing load" % loads.size())
	print("[lookprobe] shipped %d pictures to %s; left out %d: %s"
		% [wrote, dir, skipped.size(), ", ".join(skipped)])
	return skipped.size()


## One system's games: how the page opens, a screen further down, and a game's page.
## `--system=psx`: SPAWN > Systems with that system's own page open, at the
## top and a screen further down. With `--hold=<row token>` as well, that row's
## held card (the choices a long press offers) is opened and shot too.
func _shoot_system() -> void:
	_menu.call("show_page", "spawn")
	await _settle(20)
	var view: Variant = _menu.call("spawn_view")
	var tabs := _visible_tabs()
	for i in tabs.get_tab_count():
		if tabs.get_tab_title(i) == "Systems":
			tabs.current_tab = i
	await _settle(20)
	if _rob_near:
		view.call("set_rob_near", func(_token: String) -> bool: return true)
	view._systems_browser.open_system(_system)
	await _settle(40)
	if _pictures:
		await get_tree().create_timer(_wait).timeout
	await _shoot("system_%s" % _system)
	var scroll := view._systems_browser.find_child("*", true, false) as Node
	for node: Node in (view._systems_browser as Node).find_children("*", "ScrollContainer", true, false):
		if (node as ScrollContainer).is_visible_in_tree():
			(node as ScrollContainer).scroll_vertical += 600
	await _settle(20)
	if _pictures:
		await get_tree().create_timer(_wait).timeout
	await _shoot("system_%s_scrolled" % _system)
	if not _hold.is_empty():
		for item: Dictionary in SpawnCatalog.items_for(_system):
			if str(item.get("spawn", "")) == _hold:
				view.call("_show_model_spawn_options", _system, item)
		await _settle(30)
		if _pictures:
			await get_tree().create_timer(_wait).timeout
		await _shoot("held_%s" % _hold.replace(":", "_"))


func _shoot_games() -> void:
	var view: Variant = _menu.call("spawn_view")
	var tabs := _visible_tabs()
	for i in tabs.get_tab_count():
		if tabs.get_tab_title(i) == "Games":
			tabs.current_tab = i
	await _settle(20)
	view._cartridges_browser.open_system(_games)
	await _settle(120)
	await _shoot("games_%s" % _games)
	var scroll: ScrollContainer = view._cartridges_browser.get_active_scroll()
	if scroll != null:
		scroll.scroll_vertical += int(scroll.size.y)
		await _settle(60)
		await _shoot("games_%s_scrolled" % _games)
		scroll.scroll_vertical = 0
	if view._game_tiles != null and not (view._romm_rows as Array).is_empty():
		view._game_tiles.show_page(0)
		await _settle(60)
		await _shoot("game_page_%s" % _games)


## A theme for this run only. Asked for by name, so the probe still loads on a
## build from before menu themes.
## The menu wears the player's chosen theme as it is built, so the probe's is
## put where that is read: in memory only, never saved.
func _set_theme(theme_id: String) -> void:
	if not MenuThemeCatalog.has_theme(theme_id):
		print("[lookprobe] no menu theme '%s'; have %s" % [theme_id, MenuThemeCatalog.ids()])
		return
	AppPrefs.menu_theme = theme_id
	print("[lookprobe] theme: ", theme_id)


## `--mods=a.b,c.d`: register mods being written in this checkout
## (res://mods/<id>/), as a boot would, without mounting or saving anything.
func _register_mods(mod_ids: PackedStringArray) -> void:
	for mod_id: String in mod_ids:
		var dir := "res://mods/%s" % mod_id
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir + "/mod.json"))
		if not (data is Dictionary):
			print("[lookprobe] no mod '%s' at %s" % [mod_id, dir])
			continue
		var manifest := ModManifest.parse(data)
		var entry: Script = load(manifest.entry)
		var mod: RefCounted = entry.new() if entry != null else null
		if mod == null:
			print("[lookprobe] mod '%s': its entry will not load" % mod_id)
			continue
		var api := ModApi.new(manifest, ModHooks.new(get_tree()))
		mod.call("register", api)
		print("[lookprobe] mod %s registered: %s; problems %s" % [mod_id, api.contributions(), api.problems()])


## The menu's top-level pages, in the order it shows them: {label, button}.
## Asked of the menu where it can say (`nav_pages`), else read off its nav bar.
func _pages() -> Array:
	if _menu.has_method("nav_pages"):
		return _menu.call("nav_pages")
	var out: Array = []
	for name: String in ["SPAWN", "SCENE", "NET", "MODS", "CORES", "CONTROLS",
			"GRAPHICS", "OPTIONS", "ABOUT"]:
		for node: Node in _menu.find_children("*", "Button", true, false):
			var b := node as Button
			if b.text == name and b.is_visible_in_tree():
				out.append({"label": name, "button": b})
				break
	return out


## The outermost TabContainer on screen, or null for a page with no sub-tabs.
func _visible_tabs() -> TabContainer:
	for node: Node in _menu.find_children("*", "TabContainer", true, false):
		var t := node as TabContainer
		if t.is_visible_in_tree():
			return t
	return null


func _shoot_open(page: Node, shot: String) -> void:
	for node: Node in page.find_children("*", "VBoxContainer", true, false):
		var drop := node as VRDropdown
		if drop == null or drop._label.text != _open or not drop.is_visible_in_tree():
			continue
		drop._on_toggle_pressed()
		await _settle(10)
		await _shoot("%s_open" % shot)
		drop.select_id(drop._ids.back())
		drop.close()
		await _settle(10)
		await _shoot("%s_last" % shot)


func _shoot(shot: String) -> void:
	await RenderingServer.frame_post_draw
	var img := _sub.get_texture().get_image()
	# At the menu's logical size (its ui_scale is 2), which is what it is laid out in.
	@warning_ignore("integer_division")
	img.resize(_size.x / 2, _size.y / 2, Image.INTERPOLATE_LANCZOS)
	var file := "%02d_%s.png" % [_shots, shot.to_lower().replace(" ", "_").replace("/", "")]
	var err := img.save_png(_out.path_join(file))
	if err != OK:
		print("[lookprobe] could not write %s (%s)" % [file, error_string(err)])
		return
	_shots += 1
	print("[lookprobe] ", file)


func _settle(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame
