## SpawnGameTiles — a system's games as tiles, and the page a tile opens.
##
## The game list was one 100 px row a game with up to seven icon buttons on it:
## seven games to a screen, and a row of glyphs to learn before the first spawn.
## A tile is a picture of the game with three things to press:
##
##   +--------------------+
##   |                 x3 |   x3: the game's other versions
##   |    picture    [Sc] |   Scrape: only while the game has not been scraped
##   |               [cs] |   the other way to spawn it (its case, or the bare disc)
##   +--------------------+   press the picture: spawn it
##   | Super Game       > |   press the name: the game's page
##   +--------------------+
##
## Everything else a row offered (saves, the manual, the key chip, a memory
## pack's contents, the shell's colors, deleting it) is on the game's MENU: a
## card on its own quad that opens in front of the tile, as a dropdown's list
## does, each thing to do with its name written out. Holding the picture still
## opens the shell and body choices, as holding a row did.
##
## Off a 3D panel (a flat scene, a probe) there is no quad to open, and the
## same actions are a page over the list instead (show_page).
##
## The tiles are the SAME pooled list as the rows (VirtualRowList, with
## columns), bound from the same row models, so a library of a hundred thousand
## costs what a screenful does and everything that rebinds a row by its index
## (a download's progress, art that landed) reaches its tile unchanged.
##
## The picture is the best flat art the game has: its box, else its label, else
## the server's cover, else its wheel; with none of those, the file's own name.
class_name SpawnGameTiles
extends RefCounted

## The narrowest a tile may be; the page fits as many as that allows.
const TILE_MIN_WIDTH := 176.0
const PICTURE_HEIGHT := 150
const NAME_HEIGHT := 46
const GAP := 10
## A button on the picture: a laser's target, at arm's length.
## How solid the disc number and the region flag are over a tile's picture.
const BADGE_ALPHA := 0.72
## How solid a corner button is over the picture while it is not pointed at.
const CORNER_ALPHA := 0.8
const CORNER := 46
const ART_BOX := Vector2i(288, 384)
## The size a game's wheel art is decoded at for the strip under its tile.
const WHEEL_SIZE := Vector2i(600, 220)
const DISC_GLYPH := 0xF05EE      # md-disc
const NEXT_GLYPH := 0xF0142      # md-chevron_right

var _view: SpawnMenuSpawnView = null
var _list: VirtualRowList = null
## The game menu's quad, a child of the menu's own, made on first use.
var _popout: DropdownPanel = null
## The game the menu is open for (its _facts), and the tile it opened from.
var _menu_facts: Dictionary = {}
var _menu_anchor: Control = null
## The games themselves standing in front of their tiles (MenuTileStage): made
## for the list it stands on, where the menu is on a 3D panel.
var _stage: MenuTileStage = null


func _init(view: SpawnMenuSpawnView) -> void:
	_view = view


## Whether a system's games are shown as tiles (the player's choice, kept).
static func enabled() -> bool:
	return AppPrefs.game_tiles


## Make `list` a grid of tiles and keep its columns fitted to its width.
func attach(list: VirtualRowList) -> void:
	_list = list
	# The stage belongs to the list it stood on; this is another.
	if is_instance_valid(_stage):
		_stage.queue_free()
	_stage = null
	list.gap = Vector2(GAP, GAP)
	list.row_height = PICTURE_HEIGHT + NAME_HEIGHT + GAP
	# One line kept ready above and below, not the list's three: a line here is `columns`
	# tiles, and three each way was 30 tiles built, put in the tree and bound for the 15 on
	# screen (a tile is 18 nodes; 50 of them were most of the freeze as a big page opened).
	list.overscan = 1
	list.set_row_builder(_build_tile)
	list.set_row_binder(_bind_tile)
	list.resized.connect(_fit_columns)
	# The menu belongs to a tile; a list that scrolls takes the tile from under it.
	list.window_moved.connect(_on_window_moved)
	list.tree_exiting.connect(close_menu)
	_fit_columns()


func _fit_columns() -> void:
	if not is_instance_valid(_list) or _list.size.x <= 0.0:
		return
	_list.columns = maxi(1, int(floor((_list.size.x + GAP) / (TILE_MIN_WIDTH + GAP))))


# ── Tile ──────────────────────────────────────────────────────────────────────

func _corner_button(node_name: String, font_size: int) -> Button:
	var b := Button.new()
	b.name = node_name
	b.custom_minimum_size = Vector2(CORNER, CORNER)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", MenuIcons.symbols())
	b.add_theme_font_size_override("font_size", font_size)
	# Over a picture: its own dark plate, so it reads on any cover.
	var plate := MenuStyle.rounded(Color(0.05, 0.055, 0.07, 0.62), 10)
	var lit := MenuStyle.rounded(MenuTheme.color(&"accent"), 10)
	b.add_theme_stylebox_override("normal", plate)
	b.add_theme_stylebox_override("hover", lit)
	b.add_theme_stylebox_override("pressed", lit)
	b.add_theme_stylebox_override("disabled", plate)
	# See-through over the game's picture until it is the thing pointed at.
	b.modulate.a = CORNER_ALPHA
	b.mouse_entered.connect(func() -> void: b.modulate.a = 1.0)
	b.mouse_exited.connect(func() -> void: b.modulate.a = CORNER_ALPHA)
	return b


func _place(control: Control, preset: Control.LayoutPreset, inset: int) -> void:
	control.set_anchors_preset(preset)
	var right := preset in [Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_RIGHT]
	var bottom := preset in [Control.PRESET_BOTTOM_LEFT, Control.PRESET_BOTTOM_RIGHT]
	control.grow_horizontal = Control.GROW_DIRECTION_BEGIN if right else Control.GROW_DIRECTION_END
	control.grow_vertical = Control.GROW_DIRECTION_BEGIN if bottom else Control.GROW_DIRECTION_END
	control.offset_left = -inset if right else inset
	control.offset_right = -inset if right else inset
	control.offset_top = -inset if bottom else inset
	control.offset_bottom = -inset if bottom else inset


## How wide the ring of a download's progress is on its tile, in logical px.
const DOWNLOAD_RING := 84.0


## One blank tile. Called a few dozen times in all, not once a game.
func _build_tile() -> Control:
	var tile := Control.new()

	var picture := Button.new()
	picture.name = "Picture"
	picture.theme_type_variation = &"Tile"
	picture.focus_mode = Control.FOCUS_NONE
	picture.clip_contents = true
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picture.offset_bottom = -(NAME_HEIGHT + 2)
	HoldPress.attach(picture)
	tile.add_child(picture)
	# Pointed at: the thing standing in front of this tile lifts and turns.
	picture.mouse_entered.connect(func() -> void:
		if is_instance_valid(_stage):
			_stage.hover(tile, true))
	picture.mouse_exited.connect(func() -> void:
		if is_instance_valid(_stage):
			_stage.hover(tile, false))

	var art := TextureRect.new()
	art.name = "Art"
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	# The whole width: the corner buttons lie OVER the picture, a little
	# see-through. They had a column of their own, which cost every game a
	# quarter of its tile.
	art.offset_right = -6
	picture.add_child(art)

	# With no art at all the picture is the file's own name.
	var title := Label.new()
	title.name = "Title"
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", MenuStyle.COLOR_LICENSE)
	title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	# Clear of the buttons in the picture's corners.
	title.offset_right = -(CORNER + 10)  # the file's name still clears the buttons
	picture.add_child(title)
	# The stage hides the art while the thing itself stands there; the file's
	# name goes with it, or it would be read through the thing.
	art.visibility_changed.connect(func() -> void: title.visible = art.visible)

	# The tile's window into its box (MenuTileStage): where this is shown the
	# panel is see-through, and the thing stands in a recess behind it. Under
	# the buttons and the badges, which are added after it.
	var hole := ColorRect.new()
	hole.name = "Hole"
	hole.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hole.material = _hole_material()
	hole.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	hole.offset_right = -6
	hole.visible = false
	picture.add_child(hole)

	# On the server, coming down, or out of reach: said over the picture.
	var state := Label.new()
	state.name = "State"
	state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	state.add_theme_font_override("font", MenuIcons.symbols())
	state.add_theme_font_size_override("font_size", 46)
	state.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	state.add_theme_constant_override("outline_size", 10)
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	state.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	state.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picture.add_child(state)

	# How far its download has got, round the figure in the middle of the tile.
	var ring := ProgressRing.new()
	ring.name = "Ring"
	ring.anchor_left = 0.5
	ring.anchor_right = 0.5
	ring.anchor_top = 0.5
	ring.anchor_bottom = 0.5
	ring.offset_left = -DOWNLOAD_RING * 0.5
	ring.offset_right = DOWNLOAD_RING * 0.5
	ring.offset_top = -DOWNLOAD_RING * 0.5
	ring.offset_bottom = DOWNLOAD_RING * 0.5
	ring.grow = 0.0
	ring.thickness = 6.0
	picture.add_child(ring)

	# The three buttons are one column down the right edge, so whatever stands
	# for the game (its picture, or the thing itself) has the rest to itself.
	var scrape := _corner_button("Scrape", 22)
	scrape.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	scrape.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	scrape.grow_vertical = Control.GROW_DIRECTION_BOTH
	scrape.offset_left = -6
	scrape.offset_right = -6
	scrape.offset_top = -4
	scrape.offset_bottom = -4
	picture.add_child(scrape)

	var variants := _corner_button("Variants", 17)
	variants.custom_minimum_size = Vector2(CORNER, 36)
	_place(variants, Control.PRESET_TOP_RIGHT, 6)
	picture.add_child(variants)

	var other := _corner_button("Other", 24)
	other.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	other.add_theme_constant_override("icon_max_width", 28)
	_place(other, Control.PRESET_BOTTOM_RIGHT, 6)
	picture.add_child(other)

	var badges := HBoxContainer.new()
	badges.name = "Badges"
	badges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badges.add_theme_constant_override("separation", 6)
	_place(badges, Control.PRESET_BOTTOM_LEFT, 8)
	picture.add_child(badges)
	var disc := Label.new()
	disc.name = "Disc"
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disc.add_theme_font_override("font", MenuIcons.symbols())
	disc.add_theme_font_size_override("font_size", 26)
	disc.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	disc.add_theme_constant_override("outline_size", 6)
	# A little see-through, with the flag: they are facts about the game laid
	# over its picture, and solid they sat on it like stickers.
	disc.modulate.a = BADGE_ALPHA
	badges.add_child(disc)
	# A picture that can be HELD for more (a cartridge's shells and colors).
	# The row it replaced wore a swatch for this; a tile said nothing.
	# A palette, not the word HOLD (which read as a state): what holding gives is
	# its shells and colors. The tooltip says to hold.
	var hold_mark := Label.new()
	hold_mark.name = "HoldMark"
	hold_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hold_mark.text = String.chr(MenuIcons.PALETTE)
	hold_mark.add_theme_font_override("font", MenuIcons.symbols())
	hold_mark.add_theme_font_size_override("font_size", 22)
	hold_mark.add_theme_color_override("font_color", MenuTheme.color(&"text_soft"))
	hold_mark.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	hold_mark.add_theme_constant_override("outline_size", 5)
	hold_mark.size_flags_vertical = Control.SIZE_SHRINK_END
	hold_mark.visible = false
	badges.add_child(hold_mark)
	var flag := Label.new()
	flag.name = "RegionFlag"
	flag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flag.add_theme_font_override("font", MenuIcons.flags_font())
	flag.add_theme_font_size_override("font_size", 24)
	flag.modulate.a = BADGE_ALPHA
	badges.add_child(flag)

	var name_btn := Button.new()
	name_btn.name = "Name"
	name_btn.theme_type_variation = &"QuietButton"
	name_btn.focus_mode = Control.FOCUS_NONE
	name_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_btn.clip_text = true
	name_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_btn.add_theme_font_override("font", MenuIcons.symbols())
	name_btn.add_theme_font_size_override("font_size", 17)
	name_btn.add_theme_color_override("font_color", MenuStyle.COLOR_TITLE)
	name_btn.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	name_btn.offset_top = -NAME_HEIGHT
	name_btn.tooltip_text = "More to do with this game: saves, manual, case, delete"
	tile.add_child(name_btn)
	# The game's wheel art (its logo), where it has one: in place of its name.
	var wheel := TextureRect.new()
	wheel.name = "Wheel"
	wheel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wheel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wheel.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	wheel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wheel.offset_left = 6
	wheel.offset_top = 4
	wheel.offset_bottom = -4
	# Clear of the chevron at its right end.
	wheel.offset_right = -26
	wheel.visible = false
	name_btn.add_child(wheel)
	# A name too long for its tile slides past while the tile is pointed at (its picture or
	# its name), where it otherwise ends in "...".
	HoverMarquee.attach(name_btn, [tile.get_node_or_null("Picture")])
	return tile


## What a row model says about its game, worked out once for the tile and the page.
func _facts(index: int) -> Dictionary:
	var model: Dictionary = _view._romm_rows[index]
	var systemid := _view._romm_detail_systemid
	var cat_index := int(model.get("index", -1))
	var entry: Dictionary = _view.romm_catalog.row(cat_index) if cat_index >= 0 else {}
	var local_path := str(model["path"])
	var disc_index := int(model.get("disc_index", -1))
	var disc_entry: Dictionary = _view.romm_catalog.row(disc_index) if disc_index >= 0 else {}
	var disc_id := int(disc_entry.get("id", 0)) if ArcadeDiscs.server_holds_disc(disc_entry) else 0
	var local_disc := ""
	if ArcadeDiscs.applies(systemid) and not local_path.is_empty():
		local_disc = ArcadeDiscs.disc_for(local_path)
	var is_pack: bool = systemid == "satellaview" and not local_path.is_empty() \
		and BsxPack.is_pack_path(local_path)
	var is_medium := is_pack and BsxPack.is_medium_path(local_path)
	var meta := _view._romm_row_meta(systemid, local_path)
	var label := str(model["label"])
	var current_dl := _view.romm_downloader.current_rom_id()
	var rom_id := int(entry.get("id", 0))
	return {
		"index": index, "systemid": systemid, "cat_index": cat_index, "entry": entry,
		"rom_id": rom_id, "local_path": local_path, "source": str(model["source"]),
		"label": BsxPack.display_name(local_path) if is_medium else label,
		"disc_entry": disc_entry, "disc_id": disc_id, "local_disc": local_disc,
		"disc_missing": disc_id > 0 and local_disc.is_empty(),
		"is_pack": is_pack, "is_medium": is_medium, "game": meta["game"], "has_manual": meta["has_manual"],
		"manual_path": meta["manual_path"],
		"variants": int(model.get("variants", 0)),
		"downloading": current_dl != 0 and (current_dl == rom_id or current_dl == disc_id),
		"dl_id": current_dl,
		# Asked for, and waiting behind another download.
		"waiting": _view._romm_sync.is_waiting(rom_id) or _view._romm_sync.is_waiting(disc_id),
		"reachable": _view.romm_client.is_reachable(),
		# A disc game on this device: the case it was sold in (RetroGameCase).
		"has_case": not local_path.is_empty() and MediaDimensions.is_disc_system(systemid)
			and not GameCase.NO_CASE.has(SystemIds.canonical(systemid)) and not ArcadeDiscs.applies(systemid)
			and not NaomiGdRom.NAOMI_SYSTEMS.has(SystemIds.canonical(systemid)),
		# Its key chip has a button of its own, except in simple mode, where the cabinet comes with it.
		"gd_game": not local_path.is_empty() and NaomiGdRom.is_gd_game(systemid, local_path)
			and not (AppPrefs.arcade_simple and CabinetAssembly.applies(systemid)),
	}


## What pressing "spawn" does for a game on this device: the cartridge, disc or
## board, with `options` (a shell, a body) when the player chose some.
func _spawner(f: Dictionary) -> Callable:
	var systemid: String = f["systemid"]
	var local_path: String = f["local_path"]
	var label: String = f["label"]
	return func(options: Dictionary) -> void:
		if _view.romm_cache != null:
			_view.romm_cache.touch(systemid, RommCacheManifest.relative_path(systemid, local_path))
		_view.spawn_cartridge_requested.emit(local_path, label, systemid, options)


## Spawn the game itself: straight away, or by way of the board-and-disc choice.
func _spawn_game(f: Dictionary) -> void:
	var spawn := _spawner(f)
	if not str(f["local_disc"]).is_empty():
		_view._show_arcade_game_choice(str(f["label"]), spawn, str(f["local_disc"]), str(f["systemid"]))
	else:
		spawn.call({})


## The tile whose picture was pressed: what stands in it is what the spawn flies
## out of the menu (connected ahead of the spawn itself).
func _note_press(tile: Control, same: bool) -> void:
	if is_instance_valid(_stage):
		_stage.note_press(tile, same)


func _spawn_case(f: Dictionary) -> void:
	_view.spawn_case_requested.emit(str(f["local_path"]), str(f["label"]), str(f["systemid"]))


## What a tile's hole is drawn with: nothing at all, written over whatever is
## under it, alpha included. Blending is off, so this is not "a transparent
## color" (which would leave the tile's own fill showing) but a cut through the
## menu's picture to what is behind the panel.
static var _hole: ShaderMaterial = null


static func _hole_material() -> ShaderMaterial:
	if _hole == null:
		var shader := Shader.new()
		shader.code = "shader_type canvas_item;\nrender_mode blend_disabled;\nvoid fragment() {\n\tCOLOR = vec4(0.0);\n}\n"
		_hole = ShaderMaterial.new()
		_hole.shader = shader
	return _hole


## The stage for this list, made the first time a tile on a 3D panel asks; null
## in a flat scene or with live 3D off.
func _stage_for(tile: Control) -> MenuTileStage:
	if not MenuTileStage.enabled() or _view._thumbs == null:
		return null
	if is_instance_valid(_stage):
		return _stage
	var host := _host_of(tile)
	if host == null:
		return null
	_stage = MenuTileStage.new()
	_stage.name = "TileStage"
	host.add_child(_stage)
	_stage.setup(host, _list, _view._thumbs)
	_stage.covered = _covered
	return _stage


## Is something drawn over the list IN the panel: a dropdown's list where it has
## no quad of its own (VRDropdown.open_in_panel), or a page (a game's saves, its
## details) laid over the whole view? A thing standing in its box would show
## through the hole its tile cuts in any of them.
## Not this game's menu (_popout), nor a filter's list: each is a quad of its own,
## DropdownPanel's Z_OFFSET in front of the panel, and the things stand behind the
## panel's face, so it hides them as anything in front would. Counted, every game
## on the page turned flat for as long as one game's menu, or one filter, was open.
func _covered() -> bool:
	if is_instance_valid(_view._spawn_options_panel) and _view._spawn_options_panel.is_visible_in_tree() \
			and not _view._on_options_card():
		return true
	if VRDropdown.open_in_panel():
		return true
	var parent := _view.get_parent()
	if parent == null:
		return false
	for i in range(_view.get_index() + 1, parent.get_child_count()):
		var over := parent.get_child(i) as PanelContainer
		if over != null and over.visible:
			return true
	return false


func forget(rom_name: String) -> void:
	if is_instance_valid(_stage):
		_stage.forget_rom(rom_name)


## Scrolled: only what is on screen now is worth a picture, and none is made
## while the list is still moving.
func _on_window_moved() -> void:
	close_menu()
	var thumbs := _view._thumbs
	if thumbs == null or not is_instance_valid(_list):
		return
	thumbs.note_scroll()
	var on_screen: Array = []
	for i: int in _list.visible_indices():
		if i < _view._romm_rows.size():
			on_screen.append(str((_view._romm_rows[i] as Dictionary)["path"]))
	thumbs.keep_only(on_screen)


## The picture for a game's tile: the thing itself where that has been baked
## (its case when it has one and the art for it, else its cartridge or disc),
## and until then, or with 3D pictures off, the best flat art it has.
func _picture_for(f: Dictionary) -> Texture2D:
	var systemid: String = f["systemid"]
	var local_path: String = f["local_path"]
	var tex: Texture2D = null
	_picture_is_wheel = false
	# A Satellaview memory pack too: it is a cartridge of its own shape, and
	# left out it was the one kind of tile with a word where its thing stands.
	if not local_path.is_empty() and _view._thumbs != null \
			and MenuThumbBaker.enabled():
		# What the press on the picture gives (SpawnForm), art for its case or none.
		var as_case := SpawnForm.case_first(bool(f["has_case"]))
		tex = _view._thumbs.get_or_request(systemid, local_path, str(f["label"]), as_case)
		if tex != null:
			return tex
	if not local_path.is_empty():
		for kind: String in ["box_front", "box", "label"]:
			tex = _view.scraped_art.get_or_request(systemid, local_path, kind, ART_BOX, true)
			if tex != null:
				return tex
	if int(f["rom_id"]) > 0:
		tex = _view.romm_art.get_or_request(int(f["rom_id"]),
			str((f["entry"] as Dictionary).get("cover_small", "")), systemid)
	if tex == null and not local_path.is_empty():
		tex = _view.scraped_art.get_or_request(systemid, local_path.get_file(), "wheel",
			SpawnMenuSpawnView.WHEEL_BOX)
		_picture_is_wheel = tex != null
	return tex


## Set by _picture_for: the picture it gave is the game's wheel art (it had nothing
## else), so the strip under the tile shows the name and not the logo again.
var _picture_is_wheel := false


## Fill a recycled tile for `index`. Runs on every scroll, so it is cheap and
## disconnects whatever it connected last time. Tiles are pooled: everything a
## branch sets only sometimes is set here every time.
## The tile's picture, the logo under it and the name it shows where it has neither: the part
## of a bind that art landing changes.
func _bind_art(tile: Control, f: Dictionary) -> void:
	var systemid: String = f["systemid"]
	var local_path: String = f["local_path"]
	var local := not local_path.is_empty()
	var picture := tile.get_node("Picture") as Button
	var art := picture.get_node("Art") as TextureRect
	var title := picture.get_node("Title") as Label
	var name_btn := tile.get_node("Name") as Button
	var wheel := name_btn.get_node("Wheel") as TextureRect
	art.texture = _picture_for(f)
	# Under the picture, the game's wheel art (its logo) in place of its name; the
	# name where it has none, or where the logo is already the picture.
	var logo: Texture2D = null
	if local and not _picture_is_wheel:
		logo = _view.scraped_art.get_or_request(systemid, local_path.get_file(), "wheel", WHEEL_SIZE, true)
	wheel.texture = logo
	wheel.visible = logo != null
	if logo != null:
		name_btn.text = String.chr(NEXT_GLYPH)
		name_btn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		name_btn.tooltip_text = "%s: more to do with this game (saves, manual, case, delete)" % f["label"]
	else:
		name_btn.text = "%s  %s" % [f["label"], String.chr(NEXT_GLYPH)]
		name_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		name_btn.tooltip_text = "More to do with this game: saves, manual, case, delete"
	# The file's own name, as it would be printed on a blank label.
	title.text = ""
	if art.texture == null:
		title.text = _view._row_filename(local_path, f["entry"]).get_file().get_basename()
		if title.text.is_empty():
			title.text = str(f["label"])


## A game's art landed (its cover, its logo): show it on the tile that is showing that game,
## and do nothing else. This was a whole bind: the row read from the index again, every signal
## taken off and put back, the stage asked again, for a picture. Scrolling a library whose
## covers were still arriving bound every tile twice (performance.md, 2026-12-05).
## False when no tile shows `index` as it was last bound (the caller binds it whole).
func refresh_art(index: int) -> bool:
	var tile := _list.row_for_index(index) if is_instance_valid(_list) else null
	if tile == null or int(tile.get_meta(&"bound_index", -1)) != index or not tile.has_meta(&"bound_facts"):
		return false
	_bind_art(tile, tile.get_meta(&"bound_facts"))
	return true


func _bind_tile(tile: Control, index: int) -> void:
	if index < 0 or index >= _view._romm_rows.size():
		return
	var f := _facts(index)
	var systemid: String = f["systemid"]
	var local_path: String = f["local_path"]
	var local := not local_path.is_empty()

	var picture := tile.get_node("Picture") as Button
	var art := picture.get_node("Art") as TextureRect
	var title := picture.get_node("Title") as Label
	var state := picture.get_node("State") as Label
	var scrape := picture.get_node("Scrape") as Button
	var variants := picture.get_node("Variants") as Button
	var other := picture.get_node("Other") as Button
	var name_btn := tile.get_node("Name") as Button
	var wheel := name_btn.get_node("Wheel") as TextureRect
	var hold := picture.get_node("HoldPress") as HoldPress

	SpawnMenuSpawnView._disconnect_all(picture.pressed)
	hold.reset()
	hold.ensure_connected()
	hold.hold_enabled = false
	for sig: Signal in [hold.clicked, hold.held, scrape.pressed, variants.pressed, other.pressed,
			name_btn.pressed]:
		SpawnMenuSpawnView._disconnect_all(sig)
	tile.modulate = Color.WHITE
	picture.disabled = false
	(picture.get_node("Badges/HoldMark") as Label).visible = false
	name_btn.pressed.connect(show_menu.bind(index, tile))
	tile.set_meta(&"bound_facts", f)
	tile.set_meta(&"bound_index", index)
	_bind_art(tile, f)

	var stage := _stage_for(tile)
	if stage != null:
		# Only a game on this device is a thing that can stand there.
		var stands := local and not bool(f["downloading"])
		if stands and AppPrefs.arcade_simple and CabinetAssembly.applies(systemid):
			# Simple mode: the cabinet the game spawns as, built in its form, stands in the box.
			stage.assign(tile, picture.get_node("Hole") as Control, art, systemid, "", "", false)
			stage.assign_token(tile, picture.get_node("Hole") as Control, art,
				CabinetAssembly.picture_token(systemid, local_path))
		elif stands and not SystemModelRegistry.machine_for_game(systemid, local_path).is_empty():
			# The game is a machine of its own (OwnGame): that is what stands in the box.
			stage.assign(tile, picture.get_node("Hole") as Control, art, systemid, "", "", false)
			stage.assign_token(tile, picture.get_node("Hole") as Control, art,
				SpawnCatalog.spawn_token(systemid, {"kind": "system",
					"model_id": SystemModelRegistry.machine_for_game(systemid, local_path)}))
		else:
			stage.assign(tile, picture.get_node("Hole") as Control, art, systemid,
				local_path if stands else "", str(f["label"]),
				SpawnForm.case_first(bool(f["has_case"])))
	else:
		art.visible = true
		(picture.get_node("Hole") as Control).visible = false

	(picture.get_node("Badges/RegionFlag") as Label).text = MenuIcons.region_flags(
		_view._row_regions(int(f["cat_index"]), systemid, local_path))
	(picture.get_node("Badges/Disc") as Label).text = MenuIcons.disc_badge(
		MenuIcons.disc_number(_view._row_filename(local_path, f["entry"])))

	var variant_count: int = f["variants"]
	variants.visible = variant_count > 1
	variants.text = "×%d" % variant_count
	variants.tooltip_text = "%d versions of this game" % variant_count
	if variants.visible:
		variants.pressed.connect(_show_variants.bind(f))

	# ── What a press does, and what the picture says about where the game is ──
	state.text = ""
	other.visible = false
	other.icon = null
	var ring := picture.get_node("Ring") as ProgressRing
	ring.fill = MenuTheme.color(&"progress_fill")
	ring.track = MenuTheme.color(&"progress_track")
	ring.show_progress(-1.0, false)
	if bool(f["downloading"]):
		# The figure in a ring that fills with it: this tile is rebound at each
		# new percent (RommSpawnSync), and at no other time while it comes down.
		var pct: int = _view._romm_sync.progress_pct(int(f["dl_id"]))
		state.text = "%d%%" % pct
		state.add_theme_color_override("font_color", MenuIcons.TINT_BUSY)
		state.add_theme_font_size_override("font_size", 26)
		ring.show_progress(pct / 100.0, true)
		picture.tooltip_text = "Downloading. Cancel it from the game's page, or from Activity."
		art.modulate.a = 0.35
	elif bool(f["waiting"]):
		# Asked for and behind another: it looked like any game still on the server.
		state.text = String.chr(MenuIcons.PAUSED)
		state.add_theme_color_override("font_color", MenuTheme.color(&"pending"))
		state.add_theme_font_size_override("font_size", 30)
		ring.show_progress(0.0, true)
		picture.tooltip_text = "Waiting to download. Cancel it from Activity."
		art.modulate.a = 0.35
	elif not local:
		state.add_theme_font_size_override("font_size", 46)
		art.modulate.a = 0.45
		if bool(f["reachable"]):
			state.text = String.chr(MenuIcons.DOWNLOAD)
			state.add_theme_color_override("font_color", MenuIcons.TINT_DOWNLOAD)
			picture.tooltip_text = "Download from RomM (%s)" % ByteSize.human(_size_of(f))
			picture.pressed.connect(_view._enqueue_game.bind(f["entry"], f["disc_entry"], systemid))
		else:
			state.text = String.chr(MenuIcons.SYNC_OFF)
			state.add_theme_color_override("font_color", MenuIcons.TINT_MUTED)
			picture.tooltip_text = "RomM is unreachable. This title is on the server only."
			picture.disabled = true
			tile.modulate = SpawnMenuSpawnView.UNREACHABLE_DIM
	else:
		art.modulate.a = 1.0
		# The case first, where the player asked for that and the game has one.
		# What stands in the tile is what this press gives (SpawnForm.case_first
		# decides both): it takes that thing out of the tile, and the corner
		# button's other form leaves as a copy of itself. The tile used to show a
		# case only where the game had art for one, whatever the press gave.
		var case_first := SpawnForm.case_first(bool(f["has_case"]))
		picture.tooltip_text = "Spawn it in its case" if case_first else "Spawn it"
		hold.clicked.connect(_note_press.bind(tile, true))
		if case_first:
			hold.clicked.connect(_spawn_case.bind(f))
		else:
			hold.clicked.connect(_spawn_game.bind(f))
		hold.hold_enabled = SpawnMenuSpawnView._has_spawn_options(systemid)
		(picture.get_node("Badges/HoldMark") as Label).visible = hold.hold_enabled
		if hold.hold_enabled:
			picture.tooltip_text += ". Hold for its shells and colors."
		hold.held.connect(_view._show_cart_spawn_options.bind(systemid, str(f["label"]), _spawner(f), local_path))
		if bool(f["has_case"]):
			other.visible = true
			other.pressed.connect(_note_press.bind(tile, false))
			if case_first:
				other.text = String.chr(DISC_GLYPH)
				other.tooltip_text = "The disc by itself"
				other.pressed.connect(_spawn_game.bind(f))
			else:
				other.icon = MenuIcons.case_icon(GameCase.icon_of(systemid, local_path))
				other.text = "" if other.icon != null else String.chr(MenuIcons.CASE)
				other.tooltip_text = "This game in its case, with its discs and manual"
				other.pressed.connect(_spawn_case.bind(f))
		if bool(f["disc_missing"]) and bool(f["reachable"]):
			# The board is here and its disc is not: the game cannot start.
			state.text = String.chr(MenuIcons.DOWNLOAD)
			state.add_theme_font_size_override("font_size", 46)
			state.add_theme_color_override("font_color", MenuIcons.TINT_DOWNLOAD)
			picture.tooltip_text = "Download the disc (%s)" % ByteSize.human(
				int((f["disc_entry"] as Dictionary).get("fs_size_bytes", 0)))
			SpawnMenuSpawnView._disconnect_all(hold.clicked)
			hold.hold_enabled = false
			hold.clicked.connect(func() -> void:
				_view.romm_downloader.enqueue(f["disc_entry"], systemid))

	# Offered on the tile only until it has been done: after that it is on the page.
	var can_scrape := local and not bool(f["is_medium"])
	var queued := can_scrape and _view.scrape_queue != null and _view.scrape_queue.is_queued(local_path)
	scrape.visible = can_scrape and (queued or not ScrapeQueue.is_scraped(f["game"]))
	scrape.disabled = queued
	# Being scraped now, or waiting its turn: told apart (both were an hourglass).
	var scraping := queued and _view.scrape_queue.is_running(local_path)
	scrape.text = String.chr(MenuIcons.RETRY if scraping else (MenuIcons.PAUSED if queued else MenuIcons.SCRAPE))
	scrape.tooltip_text = "Being scraped now" if scraping else ("Waiting in the scrape queue" if queued
		else "Fetch this game's artwork and details from ScreenScraper")
	if scrape.visible and not queued:
		scrape.pressed.connect(_view._scrape_ui.on_scrape_pressed.bind(local_path, systemid))


func _size_of(f: Dictionary) -> int:
	return int((f["entry"] as Dictionary).get("fs_size_bytes", 0)) \
		+ (int((f["disc_entry"] as Dictionary).get("fs_size_bytes", 0)) if int(f["disc_id"]) > 0 else 0)


func _show_variants(f: Dictionary) -> void:
	var game: Dictionary = f["game"]
	if game.is_empty():
		show_page(int(f["index"]))
		return
	_view._show_rom_variants_panel(game, str(f["systemid"]))


# ── The game's menu ───────────────────────────────────────────────────────────

## What can be done with a game, in the order it is offered: [[label, id,
## null, variation], ...]. One list for the menu's card and for the page.
func _actions(f: Dictionary) -> Array:
	var out: Array = []
	var add := func(glyph: int, text: String, id: String, variation: StringName = &"") -> void:
		out.append(["%s   %s" % [String.chr(glyph), text], id, null, variation])
	var systemid: String = f["systemid"]
	var local_path: String = f["local_path"]
	if bool(f["downloading"]):
		add.call(MenuIcons.CROSS, "Cancel the download", "cancel_download", &"DangerButton")
		return out
	if local_path.is_empty():
		if bool(f["reachable"]):
			add.call(MenuIcons.DOWNLOAD, "Download (%s)" % ByteSize.human(_size_of(f)), "download", &"InfoButton")
		return out
	var what := "disc" if MediaDimensions.is_disc_system(systemid) else "cartridge"
	if ArcadeDiscs.applies(systemid) or NaomiGdRom.NAOMI_SYSTEMS.has(SystemIds.canonical(systemid)):
		what = "board"
	if bool(f["is_pack"]):
		what = "memory pack"
	add.call(MenuIcons.PLUS, "Spawn the %s" % what, "spawn", &"PrimaryButton")
	if bool(f["has_case"]):
		add.call(MenuIcons.CASE, "Spawn it in its case", "case", &"PrimaryButton")
	if bool(f["gd_game"]):
		add.call(MenuIcons.CHIP, "Spawn its key chip", "key")
	if bool(f["disc_missing"]) and bool(f["reachable"]):
		add.call(MenuIcons.DOWNLOAD, "Download its disc", "disc", &"InfoButton")
	var game: Dictionary = f["game"]
	if not game.is_empty() and not bool(f["is_medium"]):
		add.call(MenuIcons.GAMEPAD, "About this game", "about")
	add.call(MenuIcons.CARD_SAVES, "Saves and achievements", "saves")
	if bool(f["has_manual"]):
		add.call(MenuIcons.BOOK, "Spawn the manual", "manual")
	if SpawnMenuSpawnView._has_spawn_options(systemid):
		add.call(MenuIcons.SETTINGS, "Choose shell and color", "shell")
	if int(f["variants"]) > 1 and not game.is_empty():
		add.call(MenuIcons.REGION, "Other versions (%d)" % int(f["variants"]), "variants")
	if bool(f["is_pack"]):
		add.call(MenuIcons.BSX_PACK_CONTENTS, "What is on this pack", "pack")
	if not bool(f["is_medium"]):
		var queued := _view.scrape_queue != null and _view.scrape_queue.is_queued(local_path)
		if not queued:
			var scraped := ScrapeQueue.is_scraped(game)
			add.call(MenuIcons.RESCRAPE if scraped else MenuIcons.SCRAPE,
				"Scrape again" if scraped else "Fetch artwork and details", "scrape")
	var forever := str(f["source"]) == "local"
	add.call(MenuIcons.DELETE_FOREVER if forever else MenuIcons.DELETE,
		"Delete permanently…" if forever else "Delete this copy…", "delete", &"DangerButton")
	return out


## Do one of _actions' things for the game `f` describes.
func _do(id: String, f: Dictionary) -> void:
	var systemid: String = f["systemid"]
	var local_path: String = f["local_path"]
	var index: int = f["index"]
	print("[Menu] game menu: %s -> %s" % [f["label"], id])
	match id:
		"spawn": _spawn_game(f)
		"case": _spawn_case(f)
		"key": _view.spawn_key_requested.emit(local_path)
		"download": _view._enqueue_game(f["entry"], f["disc_entry"], systemid)
		"disc": _view.romm_downloader.enqueue(f["disc_entry"], systemid)
		"cancel_download": _view.romm_downloader.cancel_current()
		"about": _view._show_game_detail_panel(f["game"], systemid, local_path)
		"saves": _view._show_game_saves_panel(systemid, local_path, str(f["label"]))
		"manual": _view.spawn_manual_requested.emit(str(f["manual_path"]))
		"shell": _view._show_cart_spawn_options(systemid, str(f["label"]), _spawner(f), local_path)
		"variants": _view._show_rom_variants_panel(f["game"], systemid)
		"pack": _view._show_pack_contents_panel(local_path)
		"scrape": _view._scrape_ui.on_scrape_pressed(local_path, systemid)
		"delete":
			# Asked a second time, on the same card: a mis-aimed press must never
			# delete a four-gigabyte download.
			_open_card([
				["%s   Yes, delete it" % String.chr(MenuIcons.ERROR), "delete_yes", null, &"DangerButton"],
				["%s   Keep it" % String.chr(MenuIcons.BACK), "close"],
			], f)
		"delete_yes":
			# The row's own delete is two presses on one button; here the second
			# press was the card's, so it is armed and committed in one go.
			if index < _view._romm_rows.size() 					and str((_view._romm_rows[index] as Dictionary)["path"]) == local_path:
				_view._romm_delete_armed = index
				_view._on_rom_delete_pressed(index, null)
		"close":
			pass
		_:
			push_warning("[Menu] game menu: no action '%s'" % id)


## The Viewport2Din3D a control is drawn inside, or null in a flat scene.
static func _host_of(control: Control) -> XRToolsViewport2DIn3D:
	if control == null or control.get_viewport() == null:
		return null
	return control.get_viewport().get_parent() as XRToolsViewport2DIn3D


## Open the game's menu in front of its tile. Pressing the same tile's name
## again puts it away.
func show_menu(index: int, tile: Control) -> void:
	if index < 0 or index >= _view._romm_rows.size():
		return
	if is_instance_valid(_popout) and _popout.visible and _menu_anchor == tile:
		close_menu()
		return
	var f := _facts(index)
	if _host_of(tile) == null:
		print("[Menu] game menu: no 3D panel to open it on; using the page")
		show_page(index)
		return
	_menu_anchor = tile
	var rows := _actions(f)
	rows.append(["%s   Close" % String.chr(MenuIcons.CLOSE), "close"])
	_open_card(rows, f)


## Put `rows` on the card, under the game's name, and show it in front of the
## tile the menu was opened from.
func _open_card(rows: Array, f: Dictionary) -> void:
	var host := _host_of(_menu_anchor)
	if host == null or not is_instance_valid(_menu_anchor):
		return
	if not is_instance_valid(_popout):
		_popout = DropdownPanel.new()
		_popout.name = "GameMenuPopout"
		host.add_child(_popout)
		_popout.option_chosen.connect(func(id: Variant) -> void: _do(str(id), _menu_facts))
	_menu_facts = f
	# From the tile's top edge, so the card covers the tile it belongs to.
	var at := _menu_anchor.get_global_transform()
	var anchor := Rect2(at.origin + Vector2(0, 8), Vector2(_menu_anchor.size.x * at.get_scale().x, 0))
	_popout.show_actions_for(host, anchor, str(f["label"]), rows, MenuIcons.symbols(), 34, 88)
	print("[Menu] game menu: %s (%d things to do)" % [f["label"], rows.size()])


## The page these tiles were showing is left: for another system's, for a page that is not
## tiles, or for the systems. The tiles stay (the list is kept from page to page, spawn_view
## `_tile_list_for`); what they showed goes: a game's menu, the stage and the things standing on
## it (as when each page had a list of its own and the stage went with it), and every tile's
## cover and logo, so that a kept tile pins no texture its cache has let go of.
func page_left() -> void:
	close_menu()
	if is_instance_valid(_stage):
		_stage.queue_free()
	_stage = null
	if not is_instance_valid(_list):
		return
	var cleared := 0
	for tile: Control in _list._pool:
		if not is_instance_valid(tile) or not tile.has_meta(&"bound_index"):
			continue
		(tile.get_node("Picture/Art") as TextureRect).texture = null
		(tile.get_node("Name/Wheel") as TextureRect).texture = null
		tile.remove_meta(&"bound_index")
		tile.remove_meta(&"bound_facts")
		cleared += 1
	if cleared > 0:
		print("[Menu] games page left: %d kept tiles let go of their art" % cleared)
	# And it lists nothing until a page counts its rows: hidden behind another page it still
	# hears the scroll bar, and with the last page's count it would bind rows nobody sees.
	if _list.get_row_count() > 0:
		_list.set_row_count(0)


func close_menu() -> void:
	if is_instance_valid(_popout) and _popout.visible:
		_popout.hide_panel()
	_menu_anchor = null


# ── The game's page (where there is no 3D panel for a menu) ───────────────────

func _action(parent: Container, glyph: int, text: String, on_press: Callable,
		variation: StringName = &"") -> Button:
	var b := Button.new()
	b.add_theme_font_override("font", MenuIcons.symbols())
	b.add_theme_font_size_override("font_size", 20)
	b.text = "%s   %s" % [String.chr(glyph), text]
	b.custom_minimum_size = Vector2(250, 56)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	if variation != &"":
		b.theme_type_variation = variation
	b.pressed.connect(func() -> void: on_press.call())
	parent.add_child(b)
	return b


## Everything about one game, each thing to do with it named: what a row's
## strip of glyphs used to offer, where there is room to say what each is.
func show_page(index: int) -> void:
	if index < 0 or index >= _view._romm_rows.size():
		return
	var f := _facts(index)
	var systemid: String = f["systemid"]
	var local_path: String = f["local_path"]
	var local := not local_path.is_empty()
	print("[Menu] game page: %s (%s)" % [f["label"], systemid])
	var vbox := _view._open_spawn_options_panel(str(f["label"]))

	var head := MenuStyle.hbox(16)
	vbox.add_child(head)
	var art := TextureRect.new()
	art.custom_minimum_size = Vector2(190, 220)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture = _picture_for(f)
	art.visible = art.texture != null
	head.add_child(art)
	var facts := MenuStyle.vbox(6)
	head.add_child(facts)
	var file_name := _view._row_filename(local_path, f["entry"])
	if not file_name.is_empty():
		var file_lbl := MenuStyle.label(file_name, 16, MenuStyle.COLOR_DESC)
		file_lbl.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		file_lbl.custom_minimum_size.x = 1
		facts.add_child(file_lbl)
	var flags := MenuIcons.region_flags(_view._row_regions(int(f["cat_index"]), systemid, local_path))
	if not flags.is_empty():
		var flag_lbl := Label.new()
		flag_lbl.add_theme_font_override("font", MenuIcons.flags_font())
		flag_lbl.add_theme_font_size_override("font_size", 30)
		flag_lbl.text = flags
		facts.add_child(flag_lbl)

	# ── Spawn it, or get it ──
	var spawns := HFlowContainer.new()
	spawns.add_theme_constant_override("h_separation", 10)
	spawns.add_theme_constant_override("v_separation", 10)
	facts.add_child(spawns)
	var close := _view._close_spawn_options_panel
	if bool(f["downloading"]):
		_action(spawns, MenuIcons.CROSS, "Cancel the download", func() -> void:
			_view.romm_downloader.cancel_current()
			close.call(), &"DangerButton")
	elif not local:
		if bool(f["reachable"]):
			_action(spawns, MenuIcons.DOWNLOAD, "Download (%s)" % ByteSize.human(_size_of(f)), func() -> void:
				_view._enqueue_game(f["entry"], f["disc_entry"], systemid)
				close.call(), &"InfoButton")
		else:
			facts.add_child(MenuStyle.hint("RomM is unreachable. This title is on the server only."))
	else:
		var what := "disc" if MediaDimensions.is_disc_system(systemid) else "cartridge"
		if ArcadeDiscs.applies(systemid) or NaomiGdRom.NAOMI_SYSTEMS.has(SystemIds.canonical(systemid)):
			what = "board"
		if bool(f["is_pack"]):
			what = "memory pack"
		_action(spawns, MenuIcons.PLUS, "Spawn the %s" % what, func() -> void:
			close.call()
			_spawn_game(f), &"PrimaryButton")
		if bool(f["has_case"]):
			_action(spawns, MenuIcons.CASE, "Spawn it in its case", func() -> void:
				close.call()
				_spawn_case(f), &"PrimaryButton")
		if bool(f["gd_game"]):
			_action(spawns, MenuIcons.CHIP, "Spawn its key chip", func() -> void:
				close.call()
				_view.spawn_key_requested.emit(local_path))
		if bool(f["disc_missing"]) and bool(f["reachable"]):
			_action(spawns, MenuIcons.DOWNLOAD, "Download its disc", func() -> void:
				_view.romm_downloader.enqueue(f["disc_entry"], systemid)
				close.call(), &"InfoButton")

	if not local:
		return
	vbox.add_child(MenuStyle.spacer(4))
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 10)
	actions.add_theme_constant_override("v_separation", 10)
	vbox.add_child(actions)
	var game: Dictionary = f["game"]
	if not game.is_empty() and not bool(f["is_medium"]):
		_action(actions, MenuIcons.GAMEPAD, "About this game",
			_view._show_game_detail_panel.bind(game, systemid, local_path))
	_action(actions, MenuIcons.CARD_SAVES, "Saves and achievements",
		_view._show_game_saves_panel.bind(systemid, local_path, str(f["label"])))
	if bool(f["has_manual"]):
		_action(actions, MenuIcons.BOOK, "Spawn the manual", func() -> void:
			close.call()
			_view.spawn_manual_requested.emit(str(f["manual_path"])))
	if SpawnMenuSpawnView._has_spawn_options(systemid):
		_action(actions, MenuIcons.SETTINGS, "Choose shell and color", func() -> void:
			_view._show_cart_spawn_options(systemid, str(f["label"]), _spawner(f), local_path))
	if int(f["variants"]) > 1 and not game.is_empty():
		_action(actions, MenuIcons.REGION, "Other versions (%d)" % int(f["variants"]),
			_view._show_rom_variants_panel.bind(game, systemid))
	if bool(f["is_pack"]):
		_action(actions, MenuIcons.BSX_PACK_CONTENTS, "What is on this pack",
			_view._show_pack_contents_panel.bind(local_path))
	if not bool(f["is_medium"]):
		var queued := _view.scrape_queue != null and _view.scrape_queue.is_queued(local_path)
		var scraped := ScrapeQueue.is_scraped(game)
		var scrape := _action(actions, MenuIcons.RESCRAPE if scraped else MenuIcons.SCRAPE,
			"Waiting to be scraped" if queued else ("Scrape again" if scraped else "Fetch artwork and details"),
			func() -> void:
				_view._scrape_ui.on_scrape_pressed(local_path, systemid)
				close.call())
		scrape.disabled = queued

	# Deleting is two presses, as it was on the row: the first arms it.
	var forever := str(f["source"]) == "local"
	var delete_btn := _action(actions, MenuIcons.DELETE_FOREVER if forever else MenuIcons.DELETE,
		"Delete permanently" if forever else "Delete this copy", func() -> void: pass, &"DangerButton")
	delete_btn.pressed.connect(func() -> void:
		var armed := _view._romm_delete_armed == index
		_view._on_rom_delete_pressed(index, delete_btn)
		if armed:
			close.call()
		else:
			delete_btn.text = "%s   Press again to delete" % String.chr(MenuIcons.ERROR))
