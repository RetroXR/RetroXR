## menu_layout_tests — the spawn menu's theme and the layout it drives.
##
## The menu draws from a theme (MenuTheme), and the theme's flags pick how it is
## laid out: a rail or a top bar (MenuShell), one row of chips or wrapping pills
## (ChipBar / TabStrip), settings in titled groups or one row each
## (MenuSettingGrid). None of that shows in a headless run of the menu, which
## cannot be driven there, so each piece is built on its own here and asked
## what it made.
##
## The panel is resizable, 800 to 2000 logical pixels wide and 550 to 1300
## tall, and every layout here is held to both ends: a layout that is right at
## the default size and wrong at the smallest shipped once already.
##
## How any of it LOOKS is DevTools/room/menu_look_probe (windowed, `--size`).
##
##   "$godot" --headless --path RetroXR res://Tests/menu_layout_tests.tscn
extends "res://Tests/test_suite.gd"

## Cases in this file, NOT counting the guard below.
const EXPECTED_CASES := 370

var _stage: Control = null
var _heard := Heard.new()


## Counts "Lambda capture ... was freed": something still queued for a node that is gone.
class Heard extends Logger:
	var _lock := Mutex.new()
	var _lambdas := 0

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String,
			_editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if (code + rationale).contains("Lambda capture"):
			_lock.lock()
			_lambdas += 1
			_lock.unlock()

	func lambdas() -> int:
		_lock.lock()
		var n := _lambdas
		_lock.unlock()
		return n


func _ready() -> void:
	suite_tag = "menulayout"
	OS.add_logger(_heard)
	get_tree().create_timer(40.0).timeout.connect(func() -> void:
		push_error("[menulayout] TIMEOUT")
		get_tree().quit(1))
	_stage = Control.new()
	_stage.size = Vector2(1100, 900)
	add_child(_stage)

	_group_theme()
	_group_tokens()
	_group_catalog()
	await _group_groups()
	await _group_classic_rows()
	_group_chips()
	await _group_shell()
	await _group_grid()
	_group_thumbs()
	_group_stage()
	await _group_cable_picture()
	_group_twin_parts()
	await _group_mod_menu()
	await _group_guard()
	await _group_assets()
	await _group_rebuild()
	_group_swatch()
	await _group_dropdown()
	await _group_marquee()
	await _group_list()
	MenuTheme.use(MenuThemeTokens.DEFAULT_ID)

	await get_tree().process_frame
	_eq(_heard.lambdas(), 0, "suite/no menu closed here left anything queued for its rows")
	OS.remove_logger(_heard)
	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


# ── swatch/ ───────────────────────────────────────────────────────────────────

## A color's swatch is filled and ringed by the engine (SpawnMenuSpawnView._hold_icon);
## it was drawn a pixel at a time, which is kept here as what it must still be.
func _swatch_by_hand(color: Color) -> Image:
	const SIZE := 34
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var mid := (SIZE - 1) * 0.5
	var ring := Color(0.92, 0.94, 1.0)
	for y in SIZE:
		for x in SIZE:
			var d := Vector2(x - mid, y - mid).length()
			var fill := ring if d > mid - 4.0 else Color(color, 1.0)
			fill.a = clampf(mid + 0.5 - d, 0.0, 1.0)
			img.set_pixel(x, y, fill)
	return img


# ── list/ — VirtualRowList: what is bound, and when ──────────────────────────

func _group_list() -> void:
	var scroll := ScrollContainer.new()
	scroll.size = Vector2(600, 400)
	add_child(scroll)
	var list := VirtualRowList.new()
	list.row_height = 100
	scroll.add_child(list)
	var binds: Array[int] = [0]
	list.set_row_builder(func() -> Control: return Control.new())
	list.set_row_binder(func(_row: Control, _index: int) -> void: binds[0] += 1)
	list.set_row_count(200)
	await get_tree().process_frame
	await get_tree().process_frame
	var pool := list._pool.size()
	_ok(pool > 0 and binds[0] == pool, "list/as it opens, each row on screen is bound once",
		"%d binds for %d rows" % [binds[0], pool])
	# Geometry: gathered and laid out once, and a row whose item has not changed is not bound.
	var before := binds[0]
	list.gap = Vector2(4, 4)
	list.gap = Vector2(6, 6)
	_eq(binds[0], before, "list/a gap set twice lays nothing out at once")
	await get_tree().process_frame
	_eq(binds[0], before, "list/and when it is laid out, rows keeping their items are not bound again")
	list.columns = 4
	await get_tree().process_frame
	var grown := list._pool.size()
	_ok(binds[0] - before <= grown and grown > pool, "list/more columns bind the rows that are new, once",
		"%d more binds, the pool %d -> %d" % [binds[0] - before, pool, grown])
	_ok(list.row_for_index(0) != null and list.row_for_index(199) == null,
		"list/the row showing an item can be asked for, and is null off screen")
	before = binds[0]
	list.rebind_visible()
	_eq(binds[0] - before, list.visible_indices().size(), "list/data that changed binds every row on screen, at once")
	scroll.free()

	# A page's child kept for the next page (the games pages' tile list): it stays in the tree,
	# hidden, with what it holds, where the page's other children are taken out and freed.
	var browser := SystemGridBrowser.new()
	add_child(browser)
	await get_tree().process_frame
	var pages: Array[String] = []
	var kept := Control.new()
	kept.set_meta(SystemGridBrowser.META_KEPT, true)
	var kept_child := Label.new()
	kept.add_child(kept_child)
	var passing: Array[Control] = []
	# Left the tree even once, and what it holds was put in the tree again: the cost kept for.
	var left: Array[int] = [0]
	kept.tree_exited.connect(func() -> void: left[0] += 1)
	browser.set_detail_populator(func(systemid: String, vbox: VBoxContainer) -> void:
		pages.append(systemid)
		if kept.get_parent() == null:
			vbox.add_child(kept)
		kept.visible = systemid != "list_page"
		var mine := Label.new()
		passing.append(mine)
		vbox.add_child(mine))
	browser.open_system("nes")
	var first_page := passing[0]
	browser.open_system("snes")
	_ok(left[0] == 0 and not kept.is_queued_for_deletion() and kept_child.is_inside_tree() and kept.visible
		and first_page.get_parent() == null,
		"list/a kept child never leaves the tree across pages, and the page's own children do",
		"left the tree %d times" % left[0])
	browser.open_system("list_page")
	_ok(left[0] == 0 and not kept.is_queued_for_deletion() and not kept.visible,
		"list/and is hidden, not freed, under a page that does not show it")
	_eq(pages, ["nes", "snes", "list_page"], "list/each page was populated once")
	browser.free()

	# A RomM cover is held at the size it is drawn, in whole blocks, compressed; and the cache
	# lets every one go when its page is left.
	var cover := Image.create(603, 811, false, Image.FORMAT_RGBA8)
	cover.fill(Color(0.6, 0.2, 0.3))
	var raw := cover.get_data().size()
	RommArtCache.shape(cover)
	_ok(cover.get_width() <= RommArtCache.BOX.x and cover.get_height() <= RommArtCache.BOX.y
		and cover.get_width() % 4 == 0 and cover.get_height() % 4 == 0,
		"list/a cover is scaled to the tile it is drawn on, in whole 4x4 blocks", str(cover.get_size()))
	if MediaArtCache.compression_mode() >= 0:
		_ok(cover.is_compressed() and cover.get_data().size() * 8 <= cover.get_width() * cover.get_height() * 4,
			"list/and compressed: an eighth of its pixels' bytes or less",
			"%d bytes for %s (%d as it came)" % [cover.get_data().size(), cover.get_size(), raw])
	else:
		_ok(not cover.is_compressed(), "list/and left as it is where this build has no encoder")
	var small := Image.create(130, 186, false, Image.FORMAT_RGB8)
	RommArtCache.shape(small)
	_eq(small.get_size(), Vector2i(128, 184), "list/a small cover is not scaled up, only trimmed to whole blocks")
	var covers := RommArtCache.new()
	covers._textures[7] = PlaceholderTexture2D.new()
	covers._lru_order.append(7)
	_ok(covers.release() == 1 and covers._textures.is_empty() and covers._lru_order.is_empty(),
		"list/the cache lets go of every cover when its page is left")
	covers.free()

	# A thing the game has no record of (a mod's own console) is keyed by the mods that could
	# change it, not by every running mod: another mod's update leaves its copy alone.
	var was_override: Variant = MenuThumbBaker.touch_override
	var mods_now := {"versions": {"a.console": "a.console@1.0", "b.dresser": "b.dresser@2.0", "c.console": "c.console@1.0"},
		"classes": {"TVRemote": {"b.dresser": true}}, "ids": {}, "shadowed": {}}
	MenuThumbBaker.touch_override = mods_now
	var keyer := MenuThumbBaker.new()
	_eq(Array(MenuThumbBaker.could_touch("model:3ds:a.console:unit")), ["a.console@1.0", "b.dresser@2.0"],
		"list/a mod's own thing could be changed by its mod and by a mod that hooks a class, and by no other")
	var key_before := keyer._token_key("model:3ds:a.console:unit")
	var updated: Dictionary = mods_now.duplicate(true)
	(updated["versions"] as Dictionary)["c.console"] = "c.console@1.1"
	MenuThumbBaker.touch_override = updated
	_eq(keyer._token_key("model:3ds:a.console:unit"), key_before,
		"list/another mod updated: the thing's copy keeps its key (it was thrown away, and built again on this thread)")
	(updated["versions"] as Dictionary)["b.dresser"] = "b.dresser@2.1"
	MenuThumbBaker.touch_override = updated.duplicate(true)
	_ok(keyer._token_key("model:3ds:a.console:unit") != key_before,
		"list/a mod that could change it updated: its copy is made again")
	# A thing built to be looked at is given no collision and no hover outlines.
	var subject := RigidBody3D.new()
	var hull := CollisionShape3D.new()
	hull.shape = BoxShape3D.new()
	subject.add_child(hull)
	var part := Node3D.new()
	subject.add_child(part)
	var outline := PickableHighlight.new()
	part.add_child(outline)
	var in_room := Node3D.new()
	var room_outline := PickableHighlight.new()
	in_room.add_child(room_outline)
	keyer._as_picture_subject(subject)
	_ok(hull.disabled and subject.has_meta(PickableHighlight.META_PICTURE),
		"list/a thing built for its tile has its collision shapes left out before it enters the tree")
	_ok(outline._for_picture() and not room_outline._for_picture(),
		"list/and its parts make no hover outlines, where a thing in the room does")
	subject.free()
	in_room.free()
	MenuThumbBaker.touch_override = was_override
	keyer.free()


# ── marquee/ — a name too long for its place slides past while pointed at ─────

func _group_marquee() -> void:
	var box := Control.new()
	box.size = Vector2(400, 60)
	add_child(box)
	var btn := Button.new()
	btn.clip_text = true
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.text = "The Legend of Zelda: Majora's Mask 3D (USA) (En,Fr,Es)"
	btn.add_theme_color_override("font_color", Color(0.9, 0.8, 0.7))
	btn.size = Vector2(120, 40)
	box.add_child(btn)
	var picture := Button.new()
	box.add_child(picture)
	var slide := HoverMarquee.attach(btn, [picture])
	await get_tree().process_frame
	_ok(slide.overflows() and not slide.is_running() and not slide.is_processing(),
		"marquee/a name cut short does nothing until it is pointed at")
	picture.mouse_entered.emit()
	_ok(slide.is_running() and is_zero_approx(btn.get_theme_color(&"font_color").a),
		"marquee/pointed at (its picture counts), it draws the name itself and the button's own text is blanked")
	slide._process(HoverMarquee.START_SECONDS + 0.01)
	slide._process(0.5)
	_ok(slide._at > 10.0, "marquee/and the name moves left", "%.1f px" % slide._at)
	for i in 400:
		slide._process(0.1)
		if slide._phase == 2:
			break
	_ok(slide._phase == 2 and is_equal_approx(slide._at, slide._text_px - slide.size.x),
		"marquee/as far as its end and no farther", "%.1f of %.1f" % [slide._at, slide._text_px - slide.size.x])
	# The row recycled under the pointer: another game's name starts over; one that fits stops it.
	btn.text = "Another Game With a Name That Is Also Far Too Long For It"
	slide._process(0.016)
	_ok(slide.is_running() and slide._at < 2.0, "marquee/another name in the same row starts from its beginning")
	btn.text = "Short"
	slide._process(0.016)
	_ok(not slide.is_running(), "marquee/and a name that fits is left alone")
	btn.text = "The Legend of Zelda: Majora's Mask 3D (USA) (En,Fr,Es)"
	slide.refresh()
	picture.mouse_exited.emit()
	_ok(not slide.is_running() and not slide.is_processing()
		and btn.get_theme_color(&"font_color").is_equal_approx(Color(0.9, 0.8, 0.7)),
		"marquee/let go of, it stops and the button has its own color back")
	# A card's title: for as long as it is shown, pointed at or not.
	var title := Label.new()
	title.clip_text = true
	title.text = "The Legend of Zelda: Majora's Mask 3D"
	title.size = Vector2(120, 30)
	title.visible = false
	box.add_child(title)
	var title_slide := HoverMarquee.attach(title)
	title_slide.always = true
	_ok(not title_slide.is_running(), "marquee/a card's title does not run while the card is put away")
	title.visible = true
	_ok(title_slide.is_running(), "marquee/and runs for as long as it is up, unpointed at")
	title.visible = false
	_ok(not title_slide.is_running(), "marquee/and stops with it")
	box.free()


# ── dropdown/ — a dropdown's list: what it covers, when it closes, how it is drawn ─

## One list panel for every dropdown on a menu, which is only ever one dropdown's at a time.
func _shared_list() -> void:
	var host := (load("res://addons/godot-xr-tools/objects/viewport_2d_in_3d.tscn") as PackedScene).instantiate() as XRToolsViewport2DIn3D
	host.update_mode = XRToolsViewport2DIn3D.UpdateMode.UPDATE_ONCE
	add_child(host)
	var page := VBoxContainer.new()
	host.get_node("Viewport").add_child(page)
	var many: Array = range(40).map(func(i: int) -> Array: return ["Option %d" % i, i])
	var first := VRDropdown.create("First", many, 3)
	var second := VRDropdown.create("Second", many.slice(0, 20), 5)
	page.add_child(first)
	page.add_child(second)
	var picked := {"first": [], "second": []}
	first.item_selected.connect(func(id: Variant) -> void: picked["first"].append(id))
	second.item_selected.connect(func(id: Variant) -> void: picked["second"].append(id))
	await get_tree().process_frame
	first._on_toggle_pressed()
	var panel := first._popout
	var list := panel.card_ui() as DropdownOptions2D
	await get_tree().process_frame
	await get_tree().process_frame
	list._scroll.scroll_vertical = 600
	_ok(first.lists_in_popout() and list._list.get_child_count() == 40 and list._scroll.scroll_vertical > 0,
		"dropdown/shared: the first one's list is up, scrolled down", str(list._scroll.scroll_vertical))
	await get_tree().process_frame
	second._on_toggle_pressed()
	_ok(second._popout == panel and host.find_children("*", "DropdownPanel", false, false).size() == 1,
		"dropdown/shared: the second opens in the same panel")
	_ok(second.lists_in_popout() and not first.is_open() and not first.lists_in_popout(),
		"dropdown/shared: and it is the second's list now, the first is closed")
	_eq([list._list.get_child_count(), list._scroll.scroll_vertical], [20, 0], "dropdown/shared: its own options, from the top")
	# What a page does while another dropdown of it is open: new options for a closed one, or its row made again.
	first.set_options(many.slice(0, 2), 1)
	_ok(second.lists_in_popout(), "dropdown/shared: a closed one given new options leaves the open list alone")
	page.remove_child(first)
	_ok(second.lists_in_popout(), "dropdown/shared: so does one that leaves the page")
	list._choose(7)
	_eq(picked, {"first": [], "second": [7]}, "dropdown/shared: the choice goes to the one that asked, once")
	_ok(not panel.visible and not second.is_open() and second.get_selected_id() == 7, "dropdown/shared: and the list is put away")
	await get_tree().process_frame
	second._on_toggle_pressed()
	page.remove_child(second)
	await get_tree().process_frame
	_ok(not panel.visible and is_instance_valid(panel), "dropdown/shared: one that leaves with its list open takes the list, not the panel")
	page.add_child(second)
	second._on_toggle_pressed()
	_ok(second.lists_in_popout() and host.find_children("*", "DropdownPanel", false, false).size() == 1,
		"dropdown/shared: a row made again opens in the same one, none left behind")
	second.close()
	first.free()
	host.free()


func _group_dropdown() -> void:
	await _shared_list()
	var page := VBoxContainer.new()
	add_child(page)
	var drop := VRDropdown.create("Source", [["All", "all"], ["Downloaded", "downloaded"], ["Local only", "local"]], "all")
	page.add_child(drop)
	await get_tree().process_frame
	_ok(not VRDropdown.open_in_panel(), "dropdown/with none open, nothing is drawn over the panel")
	_eq(drop._opt_btns.size(), 0, "dropdown/the in-panel list's buttons are not made until that list is opened")
	# No Viewport2Din3D here: the list opens in the panel, over what the panel shows.
	drop._on_toggle_pressed()
	_ok(drop.is_open() and not drop.lists_in_popout() and VRDropdown.open_in_panel(),
		"dropdown/a list opened in the panel covers what is under it")
	_eq(drop._opt_btns.size(), 3, "dropdown/and has a button for each option then")
	# On a quad of its own in front of the panel it covers nothing in it: 3D tiles stay.
	var quad := DropdownPanel.new()
	drop._popout = quad
	quad.take(drop, drop._on_popout_chosen)
	quad.visible = true
	_ok(drop.lists_in_popout() and not VRDropdown.open_in_panel(),
		"dropdown/a list on its own quad in front of the panel does not: the tiles keep their things")
	quad.visible = false
	_ok(VRDropdown.open_in_panel(), "dropdown/and with the quad put away the list is the panel's again")
	drop._popout = null
	quad.free()
	# Its page left for another: the list goes with it.
	page.visible = false
	_ok(not drop.is_open() and VRDropdown._open_dropdown == null,
		"dropdown/a list left open closes when its page goes out of sight")
	page.visible = true
	_ok(not drop.is_open(), "dropdown/and does not come back with the page")
	page.free()

	# The list itself: drawn at the host's scale, in the theme's rows, with room for its own edge.
	var list := DropdownOptions2D.new()
	add_child(list)
	_eq(list.edge(), 3, "dropdown/a card drawn as laid out has a three pixel edge")
	list.set_density(2.0)
	_ok(list.scale.is_equal_approx(Vector2(2, 2)) and is_equal_approx(list.anchor_right, 0.5)
		and is_equal_approx(list.anchor_bottom, 0.5),
		"dropdown/on a panel drawn doubled the list is laid out in half the viewport and drawn doubled")
	_eq(list.edge(), 2, "dropdown/and its edge is two of its own pixels, not six on the panel")
	list.list_rows = true
	list.set_options([["All", "all"], ["Local only", "local"]], "local", null, 18)
	var rows := list._list.get_children()
	_ok(rows.size() == 2 and (rows[0] as Button).theme_type_variation == &"RowButton"
		and not (rows[0] as Button).button_pressed and (rows[1] as Button).button_pressed,
		"dropdown/a list's rows are the theme's rows and the chosen one is held down")
	list.list_rows = false
	list.set_options([["Spawn", "spawn"], ["Delete", "delete", null, &"DangerButton"]], &"__none__", null, 34)
	rows = list._list.get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	_ok((rows[0] as Button).theme_type_variation == &"" and not (rows[0] as Button).toggle_mode
		and (rows[1] as Button).theme_type_variation == &"DangerButton",
		"dropdown/a card of actions keeps its own buttons")
	var bare := DropdownOptions2D.wanted_size(5, 1, 200.0, 52)
	var edged := DropdownOptions2D.wanted_size(5, 1, 200.0, 52, 2)
	_eq(edged - bare, Vector2(4, 4), "dropdown/a list's size has room for its edge, so five rows need no scroll bar")
	var font := ThemeDB.fallback_font
	_ok(DropdownOptions2D.column_px([["Downloaded + local", "x"]], font, 18, 0.0, false) + 24.0
		== DropdownOptions2D.column_px([["Downloaded + local", "x"]], font, 18, 0.0, true),
		"dropdown/and a list that shows every row keeps no room for a scroll bar")
	list.free()


func _group_swatch() -> void:
	for color: Color in [Color(0.83, 0.12, 0.31), Color(0.02, 0.03, 0.05, 0.4)]:
		var made := SpawnMenuSpawnView._hold_icon(color).get_image()
		var by_hand := _swatch_by_hand(color)
		var differ := 0
		for y in by_hand.get_height():
			for x in by_hand.get_width():
				if made.get_pixel(x, y) != by_hand.get_pixel(x, y):
					differ += 1
		_ok(made.get_size() == by_hand.get_size() and differ == 0,
			"swatch/#%s is the picture drawn a pixel at a time" % color.to_html(), "%d pixels differ" % differ)
	_ok(SpawnMenuSpawnView._hold_icon(Color(0.83, 0.12, 0.31)) == SpawnMenuSpawnView._hold_icon(Color(0.83, 0.12, 0.31)),
		"swatch/a color asked for again is the same texture")


# ── theme/ ────────────────────────────────────────────────────────────────────

func _group_theme() -> void:
	MenuTheme.use(MenuThemeTokens.DEFAULT_ID)
	_eq(MenuTheme.active_id(), MenuThemeTokens.DARK_ID, "theme/a fresh menu wears RetroXR Dark")
	_ok(MenuThemeCatalog.has_theme(MenuThemeTokens.CLASSIC_ID), "theme/the old look is still in the catalog")
	_eq(MenuStyle.COLOR_BG, MenuTheme.color(&"bg"), "theme/MenuStyle's palette is the theme's")
	_ok(not MenuTheme.flag(&"top_nav") and MenuTheme.flag(&"setting_groups"),
		"theme/Dark is a rail and settings groups")

	var dark := MenuTheme.theme()
	for variation: StringName in [&"RailButton", &"Chip", &"Tile", &"Group", &"GroupRow", &"GroupLabel"]:
		_ok(dark.get_type_variation_base(variation) != &"", "theme/the Theme has the %s variation" % variation)

	var heard := [0]
	var on_changed := func() -> void: heard[0] += 1
	MenuTheme.bus.changed.connect(on_changed)
	_ok(MenuTheme.use(MenuThemeTokens.CLASSIC_ID), "theme/Classic can be switched to")
	_eq(heard[0], 1, "theme/and a change of theme is announced once")
	_ok(MenuTheme.flag(&"top_nav") and not MenuTheme.flag(&"setting_groups"),
		"theme/Classic is the top bar and one row a setting")
	_eq(MenuStyle.COLOR_BG, Color(0.08, 0.08, 0.16, 0.96), "theme/with the colors the menu always had")
	_eq(MenuTheme.metric(&"switch_width"), 104, "theme/and the switch it always had")
	_ok(MenuTheme.theme() != dark, "theme/and its own Theme resource")
	MenuTheme.use(MenuThemeTokens.CLASSIC_ID)
	_eq(heard[0], 1, "theme/switching to the theme in use announces nothing")

	_ok(not MenuTheme.use("no.such:theme"), "theme/an unknown theme is refused")
	_eq(MenuTheme.active_id(), MenuThemeTokens.DEFAULT_ID, "theme/and the default is drawn in its place")
	MenuTheme.bus.changed.disconnect(on_changed)
	MenuTheme.use(MenuThemeTokens.DEFAULT_ID)


# ── tokens/ ───────────────────────────────────────────────────────────────────

func _group_tokens() -> void:
	var problems := PackedStringArray()
	var out := MenuThemeTokens.resolve({
		"colors": {"accent": "#ff8000", "bg": [0.1, 0.2, 0.3], "text": "not a color", "no_such": "#fff"},
		"metrics": {"radius": 3.6, "pad": "wide"},
		"flags": {"top_nav": true, "setting_groups": 1},
		"sounds": {},
	}, problems)
	_eq(out["colors"]["accent"], Color.html("#ff8000"), "tokens/a color may be a hex string")
	_eq(out["colors"]["bg"], Color(0.1, 0.2, 0.3, 1.0), "tokens/or three numbers")
	_eq(out["colors"]["text"], MenuThemeTokens.BASE["colors"]["text"], "tokens/a color that cannot be read keeps the base's")
	_eq(out["colors"]["tile"], MenuThemeTokens.BASE["colors"]["tile"], "tokens/and so does one the theme leaves out")
	_eq(out["metrics"]["radius"], 4, "tokens/a metric is a whole number of pixels")
	_eq(out["flags"]["top_nav"], true, "tokens/a flag is taken")
	_eq(out["flags"]["setting_groups"], false, "tokens/but only a true or a false")
	_eq(problems.size(), 5, "tokens/and every value ignored is listed")
	_ok("\n".join(problems).contains("no_such") and "\n".join(problems).contains("sounds"),
		"tokens/by name, an unknown table included")
	_eq(MenuThemeTokens.BASE["colors"]["bg"], Color(0.08, 0.08, 0.16, 0.96), "tokens/resolving does not write the base")


# ── catalog/ ──────────────────────────────────────────────────────────────────

func _group_catalog() -> void:
	MenuThemeCatalog.clear_mods()
	var row := {"label": "Amber", "tokens": {"colors": {"accent": "#ffb000"}}}
	_eq(MenuThemeCatalog.register_mod_theme("t.one:amber", row, "t.one"), "", "catalog/a mod adds a theme")
	_ok(MenuThemeCatalog.ids().has("t.one:amber"), "catalog/and it is listed after the shipped ones")
	_eq(MenuThemeCatalog.label_of("t.one:amber"), "Amber", "catalog/under its label")
	_ok(not MenuThemeCatalog.register_mod_theme(MenuThemeTokens.DARK_ID, row, "t.one").is_empty(),
		"catalog/a shipped theme cannot be replaced")
	_ok(not MenuThemeCatalog.register_mod_theme("t.one:amber", row, "t.two").is_empty(),
		"catalog/nor another mod's")
	_ok(not MenuThemeCatalog.register_mod_theme("t.one:blank", {"tokens": {}}, "t.one").is_empty(),
		"catalog/a theme needs a label")

	_ok(MenuTheme.use("t.one:amber"), "catalog/a mod's theme can be worn")
	_eq(MenuTheme.color(&"accent"), Color.html("#ffb000"), "catalog/with what it changes")
	_eq(MenuTheme.color(&"bg"), MenuThemeTokens.DARK["colors"]["bg"], "catalog/over the DEFAULT theme for what it does not")
	_ok(not MenuTheme.flag(&"top_nav"), "catalog/so a theme of one color is the default menu, not the old one")
	MenuThemeCatalog.drop_mod("t.one")
	_ok(not MenuThemeCatalog.has_theme("t.one:amber"), "catalog/a withdrawn mod's theme is gone")
	_eq(MenuTheme.active_id(), MenuThemeTokens.DEFAULT_ID, "catalog/and the menu goes back to the default")
	MenuThemeCatalog.clear_mods()


# ── groups/ — MenuSettingGrid ─────────────────────────────────────────────────

## A page as a view builds one: a scroll holding a column of rows.
func _page(width: float) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size = Vector2(width, 600)
	_stage.add_child(scroll)
	var vbox := MenuStyle.vbox(14)
	scroll.add_child(vbox)
	return vbox


func _bands(page: VBoxContainer) -> Array:
	var out: Array = []
	for c: Node in page.get_children():
		if c is HBoxContainer and (c as Control).visible:
			out.append(c)
	return out


func _click(target: Control) -> void:
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = target.size * 0.5
	target.gui_input.emit(up)


func _group_groups() -> void:
	MenuTheme.use(MenuThemeTokens.DARK_ID)
	# As the menu's root does: a row's padding is the theme's.
	_stage.theme = MenuTheme.theme()
	var page := _page(1000)
	MenuStyle.section(page, "View")
	var sw := MenuStyle.menu_switch_row(page, "Crosshair", false)
	var slider_row := MenuStyle.menu_slider_row(page, "Zoom", 0.0, 1.0, 0.1)
	var hint := MenuStyle.hint("How far in the view is drawn, and a good deal more besides.")
	page.add_child(hint)
	page.add_child(HSeparator.new())
	MenuStyle.section(page, "Sound")
	var drop := VRDropdown.create("Input", [["Default", 0], ["Other", 1]], 0)
	page.add_child(drop)
	MenuStyle.section(page, "Account")
	var field := LineEdit.new()
	page.add_child(field)
	var results := MenuStyle.vbox(4)
	page.add_child(results)
	await get_tree().process_frame
	MenuSettingGrid.arrange(page)
	await get_tree().process_frame

	var slider := slider_row[0] as HSlider
	_ok(slider.get_parent() is HBoxContainer and (slider_row[2] as Label).get_parent() == slider.get_parent(),
		"groups/a slider is on one line with its name")
	var bands := _bands(page)
	_eq(bands.size(), 1, "groups/the narrow groups share one band")
	var band := bands[0] as HBoxContainer
	_eq(band.get_child_count(), 2, "groups/of two columns at the default width")
	_ok(band.is_ancestor_of(sw) and band.is_ancestor_of(slider) and band.is_ancestor_of(drop),
		"groups/holding the very controls the view built")
	_ok(not band.is_ancestor_of(field) and page.is_ancestor_of(field),
		"groups/a group with a text field takes the page's width")

	var titles: Array = []
	for label: Node in page.find_children("*", "Label", true, false):
		if (label as Label).theme_type_variation == &"GroupLabel":
			titles.append((label as Label).text)
	_eq(titles, ["VIEW", "SOUND", "ACCOUNT"], "groups/each group has its heading")

	var slider_holder := slider.get_parent().get_parent().get_parent() as Control
	_ok(slider_holder.is_ancestor_of(hint), "groups/small print goes under the row it follows")
	_ok(not hint.is_visible_in_tree(), "groups/and is not drawn there: the bar at the foot says it")
	_eq(MenuHintBar.text_of(slider_holder), hint.text, "groups/the bar reads the row's small print")
	hint.text = "Changed since."
	_eq(MenuHintBar.text_of(slider_holder), "Changed since.", "groups/as it stands now, not as it was built")
	hint.visible = false
	_eq(MenuHintBar.text_of(slider_holder), "", "groups/and small print the view hid says nothing")
	hint.visible = true

	var sw_holder := sw.get_parent().get_parent().get_parent() as Control
	_ok(sw_holder.custom_minimum_size.y <= 0.0 and sw_holder.get_combined_minimum_size().y >= 44.0,
		"groups/a row is tall enough for a laser")
	_click(sw_holder)
	_ok(sw.button_pressed, "groups/pressing anywhere on a switch's row flips it")
	_click(sw_holder)
	_ok(sw.button_pressed, "groups/a second press in the same frame is dropped")
	await get_tree().process_frame
	_click(sw_holder)
	_ok(not sw.button_pressed, "groups/and the next frame's flips it back")

	sw.get_parent().visible = false
	_ok(not sw_holder.visible, "groups/a row the view hides takes its line with it")
	slider.get_parent().visible = false
	var view_block := sw_holder.get_parent().get_parent().get_parent() as Control
	_ok(not view_block.visible, "groups/and a group with nothing showing is not drawn")
	sw.get_parent().visible = true
	_ok(view_block.visible and sw_holder.visible, "groups/until one of its rows is shown again")
	slider.get_parent().visible = true

	var results_holder := results.get_parent().get_parent() as Control
	_ok(not results_holder.visible, "groups/a list with nothing in it is no row")
	results.add_child(Label.new())
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(results_holder.visible, "groups/and is one once it is filled")
	results.get_child(0).queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(not results_holder.visible, "groups/and none again once it is emptied")
	results.visible = false
	results.add_child(Label.new())
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(not results_holder.visible, "groups/a list the view hides is no row, filled or not")
	results.visible = true
	_ok(results_holder.visible, "groups/until the view shows it")

	# The panel is resizable: the columns are the page's to choose.
	var scroll := page.get_parent() as ScrollContainer
	scroll.size.x = 684
	await get_tree().process_frame
	_eq(band.get_child_count(), 1, "groups/the smallest panel gets one column")
	_ok(band.is_ancestor_of(sw) and band.is_ancestor_of(drop), "groups/still holding every group")
	scroll.size.x = 1880
	await get_tree().process_frame
	_eq(band.get_child_count(), 2, "groups/a wide panel never more columns than groups")
	scroll.queue_free()

	var wide := _page(1880)
	for title: String in ["A", "B", "C", "D"]:
		MenuStyle.section(wide, title)
		MenuStyle.menu_switch_row(wide, title)
	await get_tree().process_frame
	MenuSettingGrid.arrange(wide)
	await get_tree().process_frame
	_eq((_bands(wide)[0] as Control).get_child_count(), 3, "groups/and three where there is the room")
	wide.get_parent().queue_free()

	# A page that names no sections is grouped at its rules.
	var plain := _page(1000)
	MenuStyle.menu_switch_row(plain, "One")
	plain.add_child(HSeparator.new())
	MenuStyle.menu_switch_row(plain, "Two")
	await get_tree().process_frame
	MenuSettingGrid.arrange(plain)
	_eq((_bands(plain)[0] as Control).get_child_count(), 2, "groups/a page with no sections is grouped at its rules")
	plain.get_parent().queue_free()
	await _group_groups_closing()


## Every row's list says its children are leaving as the menu closes, and the
## checks that asks for are still queued when the rows are gone: 234 errors a quit.
func _group_groups_closing() -> void:
	var page := _page(1000)
	MenuStyle.section(page, "Found")
	var found := MenuStyle.vbox(4)
	page.add_child(found)
	for i in 3:
		found.add_child(Label.new())
	await get_tree().process_frame
	MenuSettingGrid.arrange(page)
	await get_tree().process_frame
	var row := found.get_parent().get_parent() as Control
	_ok(row.visible, "groups/a list filled before it is laid out is a row")

	var scroll := page.get_parent()
	_stage.remove_child(scroll)
	found.get_child(0).free()
	_stage.add_child(scroll)
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(row.visible, "groups/and still is when its page has been away and come back")

	var heard := _heard.lambdas()
	scroll.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(not is_instance_valid(row), "groups/a page closed takes its rows with it")
	_eq(_heard.lambdas() - heard, 0, "groups/and nothing is asked of a row that is gone")


func _group_classic_rows() -> void:
	MenuTheme.use(MenuThemeTokens.CLASSIC_ID)
	var page := _page(1000)
	MenuStyle.section(page, "View")
	var sw := MenuStyle.menu_switch_row(page, "Crosshair", false)
	var slider_row := MenuStyle.menu_slider_row(page, "Zoom", 0.0, 1.0, 0.1)
	await get_tree().process_frame
	MenuSettingGrid.arrange(page)
	_eq(sw.get_parent().get_parent(), page, "classic/a switch's row stays on the page")
	_eq((slider_row[0] as HSlider).get_parent(), page, "classic/a slider stays on a line of its own")
	_eq(_bands(page).size(), 2, "classic/and nothing is gathered into groups")
	var marks := 0
	for c: Node in page.get_children():
		if c.has_meta(MenuSettingGrid.META_SECTION) and (c as Control).visible:
			marks += 1
	_eq(marks, 0, "classic/a section mark draws nothing")
	page.get_parent().queue_free()
	MenuTheme.use(MenuThemeTokens.DARK_ID)


# ── chips/ — ChipBar ──────────────────────────────────────────────────────────

func _tabs(names: Array) -> TabContainer:
	var tabs := TabContainer.new()
	for n: String in names:
		var c := Control.new()
		c.name = n
		tabs.add_child(c)
	return tabs


func _texts(row: Node) -> Array:
	var out: Array = []
	for c: Node in row.get_children():
		out.append((c as Button).text)
	return out


func _group_chips() -> void:
	MenuTheme.use(MenuThemeTokens.DARK_ID)
	var tabs := _tabs(["Systems", "Books", "Videos", "Power"])
	var box := TabStrip.wrap(tabs, {"Media": ["Books", "Videos"]})
	_stage.add_child(box)
	var bar := box.get_child(0) as ChipBar
	_ok(bar != null, "chips/Dark draws tabs as a chip bar")
	_eq(_texts(bar._row), ["Systems", "Media", "Power"], "chips/tabs in a group share one chip, where the first stood")
	_ok(not bar._sub_holder.visible, "chips/with no second row while none of them is showing")
	_ok(not tabs.tabs_visible, "chips/and the TabContainer's own bar is hidden")

	(bar._chips["Media"] as Button).pressed.emit()
	_eq(tabs.get_tab_title(tabs.current_tab), "Books", "chips/a group's chip opens its first tab")
	_ok(bar._sub_holder.visible, "chips/and shows the second row")
	_eq(_texts(bar._sub_row), ["Books", "Videos"], "chips/of its members")
	_ok((bar._chips["Media"] as Button).button_pressed and (bar._chips["sub:Books"] as Button).button_pressed
		and not (bar._chips["Systems"] as Button).button_pressed, "chips/with the group and the tab lit")

	(bar._chips["sub:Videos"] as Button).pressed.emit()
	_eq(tabs.get_tab_title(tabs.current_tab), "Videos", "chips/a member's chip shows that tab")
	(bar._chips["Systems"] as Button).pressed.emit()
	_ok(not bar._sub_holder.visible, "chips/leaving the group puts the second row away")
	(bar._chips["Media"] as Button).pressed.emit()
	_eq(tabs.get_tab_title(tabs.current_tab), "Videos", "chips/and coming back returns to the member last shown")

	tabs.current_tab = 3
	_ok((bar._chips["Power"] as Button).button_pressed, "chips/a tab changed by code lights its chip too")
	box.queue_free()

	# A tab's icon (RomM's and Kavita's logos on OPTIONS) takes room in its chip:
	# an expand_icon chip left it out of the chip's size and drew it 0 px wide.
	var logo := ImageTexture.create_from_image(Image.create(64, 64, false, Image.FORMAT_RGBA8))
	var marked := _tabs(["Logo", "Plain"])
	marked.set_tab_icon(0, logo)
	var mbox := TabStrip.wrap(marked)
	_stage.add_child(mbox)
	var mbar := mbox.get_child(0) as ChipBar
	var with_icon := (mbar._chips["Logo"] as Button).get_combined_minimum_size().x
	var plain := Button.new()
	plain.theme_type_variation = &"Chip"
	plain.text = "Logo"
	_stage.add_child(plain)
	var room := float(MenuTheme.metric(&"chip_height") - 12)
	_ok(with_icon >= plain.get_combined_minimum_size().x + room, "chips/a tab's icon widens its chip by the icon",
		"%.0f px with the icon, %.0f without, icon %.0f" % [with_icon, plain.get_combined_minimum_size().x, room])
	plain.queue_free()
	mbox.queue_free()

	MenuTheme.use(MenuThemeTokens.CLASSIC_ID)
	var old := TabStrip.wrap(_tabs(["Systems", "Books", "Videos", "Power"]), {"Media": ["Books", "Videos"]})
	_stage.add_child(old)
	_ok(old.get_child(0) is TabStrip and old.get_child(0).get_child_count() == 4,
		"chips/Classic keeps a pill for every tab")
	old.queue_free()
	MenuTheme.use(MenuThemeTokens.DARK_ID)


# ── shell/ — MenuShell ────────────────────────────────────────────────────────

func _shell_ctx(shown: Array) -> Dictionary:
	return {
		"pages": SpawnMenu2D.PAGES,
		"banner": Control.new(),
		"content": Control.new(),
		"footer": Control.new(),
		"on_page": func(id: String) -> void: shown.append(id),
		"on_close": func() -> void: shown.append("close"),
	}


func _group_shell() -> void:
	MenuTheme.use(MenuThemeTokens.DARK_ID)
	var host := Control.new()
	host.size = Vector2(1100, 900)
	_stage.add_child(host)
	var shown: Array = []
	var shell := MenuShell.create()
	_ok(shell is MenuShell.Rail, "shell/Dark's frame is the rail")
	shell.build(host, _shell_ctx(shown))
	await get_tree().process_frame

	var missing := PackedStringArray()
	for page: Dictionary in SpawnMenu2D.PAGES:
		if shell.button_of(str(page["id"])) == null:
			missing.append(str(page["id"]))
	_eq(missing, PackedStringArray(), "shell/every page has a button")
	shell.button_of("mods").pressed.emit()
	shell.button_of("close").pressed.emit()
	_eq(shown, ["mods", "close"], "shell/a button asks for its page, and Close closes")

	shell.set_active("mods")
	var lit := PackedStringArray()
	for page: Dictionary in SpawnMenu2D.PAGES:
		if (shell.button_of(str(page["id"])) as Button).button_pressed:
			lit.append(str(page["id"]))
	_eq(lit, PackedStringArray(["mods"]), "shell/only the page showing is lit")

	var rail := shell as MenuShell.Rail
	rail._fit(Vector2(1100, 900))
	var names := 0
	for btn: Button in rail._faces:
		if ((rail._faces[btn] as Array)[1] as Label).visible:
			names += 1
	_eq(names, rail._faces.size(), "shell/at the default size every button has its name")

	# The smallest panel is 550 tall: ten full buttons want 780.
	rail._fit(Vector2(800, 550))
	names = 0
	var tall := 0.0
	for btn: Button in rail._faces:
		tall += btn.custom_minimum_size.y + MenuShell.Rail.BUTTON_GAP
		if ((rail._faces[btn] as Array)[1] as Label).visible:
			names += 1
	_eq(names, 0, "shell/the smallest panel drops the names")
	_ok(tall <= 550.0, "shell/and the buttons fit its height (%d of 550)" % int(tall))
	var short := true
	for btn: Button in rail._faces:
		short = short and btn.custom_minimum_size.y >= MenuShell.Rail.BUTTON_MIN
	_ok(short, "shell/each still a target a laser can hit")
	_eq(rail._rail.custom_minimum_size.x, float(MenuShell.Rail.GLYPH_RAIL_WIDTH),
		"shell/and the rail gives the page its width back")
	host.queue_free()

	MenuTheme.use(MenuThemeTokens.CLASSIC_ID)
	_ok(MenuShell.create() is MenuShell.Top, "shell/Classic's frame is the top bar")
	MenuTheme.use(MenuThemeTokens.DARK_ID)


# ── grid/ — VirtualRowList with columns, and the game tiles' fit ───────────────

func _group_grid() -> void:
	var scroll := ScrollContainer.new()
	scroll.size = Vector2(430, 300)
	_stage.add_child(scroll)
	var list := VirtualRowList.new()
	list.row_height = 100
	list.columns = 4
	list.gap = Vector2(10, 10)
	var bound: Array = []
	var cells := {}
	list.set_row_builder(func() -> Control: return Control.new())
	list.set_row_binder(func(cell: Control, i: int) -> void:
		bound.append(i)
		cells[i] = cell)
	scroll.add_child(list)
	list.set_row_count(50)
	await get_tree().process_frame
	await get_tree().process_frame

	_eq(list.custom_minimum_size.y, 1300.0, "grid/fifty items four across are thirteen lines tall")
	# Three lines on screen and three of overscan either side: nine lines, from the top.
	_eq(list.visible_indices(), PackedInt32Array(range(0, 36)), "grid/the window is whole lines of items")
	var width := (list.size.x - 30.0) / 4.0
	_eq((cells[0] as Control).position, Vector2.ZERO, "grid/the first item is at the top left")
	_eq((cells[5] as Control).position, Vector2(width + 10.0, 100.0), "grid/the sixth is second on the second line")
	_eq((cells[5] as Control).size, Vector2(width, 90.0), "grid/a cell is a share of the width, less the gap")

	bound.clear()
	scroll.scroll_vertical = 400
	await get_tree().process_frame
	bound.sort()
	_eq(bound, [36, 37, 38, 39], "grid/a one-line step binds only the line that came into view")
	_eq(list.first_visible_index(), 16, "grid/and the first item on screen is the fifth line's")

	bound.clear()
	list.rebind_index(17)
	_eq(bound, [17], "grid/one item is rebound by its own index")
	list.rebind_index(49)
	_eq(bound, [17], "grid/and one off the screen is not")

	list.scroll_to_index(22)
	_eq(scroll.scroll_vertical, 500, "grid/scrolling to an item goes to its line")

	scroll.scroll_vertical = 0
	list.set_row_count(6)
	await get_tree().process_frame
	_eq(list.visible_indices(), PackedInt32Array(range(0, 6)), "grid/a last line that is not full shows what it has")
	_eq(list.custom_minimum_size.y, 200.0, "grid/and still takes a whole line's height")

	list.columns = 1
	list.gap = Vector2.ZERO
	await get_tree().process_frame
	_eq((cells[1] as Control).position, Vector2(0, 100), "grid/one column is the list it always was")

	# The game tiles choose their columns from the list's width.
	var tiles := SpawnGameTiles.new(null)
	var grid := VirtualRowList.new()
	scroll.remove_child(list)
	list.queue_free()
	scroll.add_child(grid)
	tiles._list = grid
	var counts: Array = []
	for w: float in [684.0, 950.0, 1880.0]:
		grid.size.x = w
		tiles._fit_columns()
		counts.append(grid.columns)
	_eq(counts, [3, 5, 10], "grid/game tiles: three across on the smallest panel, five by default, ten on the widest")
	scroll.queue_free()


# ── thumbs/ — MenuThumbBaker's bookkeeping (a picture itself needs a renderer) ─

func _group_thumbs() -> void:
	var baker := MenuThumbBaker.new()
	add_child(baker)
	# Headless there is no renderer to draw with: nothing is asked for, queued or built.
	_ok(not MenuThumbBaker.enabled(), "thumbs/headless, 3D pictures are off")
	# One switch: with live 3D off a tile shows its flat art and nothing is built for it.
	var live := AppPrefs.menu_live_3d
	AppPrefs.menu_live_3d = false
	_ok(not MenuThumbBaker.enabled() and not MenuTileStage.enabled(),
		"thumbs/live 3D off: no picture is baked and nothing stands on a tile")
	AppPrefs.menu_live_3d = live
	_eq(_app_prefs_default("menu_live_3d"), true, "thumbs/a fresh install has live 3D on")
	_ok(MenuThumbBaker.shipped_name("tv:retroxr_crt") != MenuThumbBaker.shipped_name("tv_retroxr_crt"),
		"thumbs/two tokens that read alike keep two shipped pictures")
	_ok(MenuThumbBaker.shipped_name("bed_brass").begins_with("bed_brass_")
		and MenuThumbBaker.shipped_name("bed_brass").ends_with(".webp"),
		"thumbs/and a shipped picture is named for its token")
	_eq(baker.get_or_request("snes", "C:/roms/snes/a.sfc", "A", false), null, "thumbs/and a tile is given no picture")
	_eq(baker._queue.size(), 0, "thumbs/with nothing queued for one")
	_ok(not baker.is_processing(), "thumbs/and the baker asleep")

	# Which pictures are saved is read off one listing of the folder, not asked of the disk a tile
	# at a time. A baker of its own, never in the tree: its listing is the one handed to it here.
	var lister := MenuThumbBaker.new()
	var probe_key := "zz_menu_layout_tests_saved"
	var probe_file := ProjectSettings.globalize_path(MenuThumbBaker.DIR.path_join(probe_key + ".png"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MenuThumbBaker.DIR))
	var made := FileAccess.open(probe_file, FileAccess.WRITE)
	if made != null:
		made.store_string("not a picture")
		made.close()
	_ok(lister._is_saved(probe_key) and not lister._is_saved("zz_no_such_picture"),
		"thumbs/saved: before the folder is listed, the disk is asked")
	lister._note_saved("zz_written_meanwhile", true)
	lister._note_saved("zz_removed_meanwhile", false)
	lister._take_saved_list(PackedStringArray(["zz_listed.png", "zz_removed_meanwhile.png", "wanted.json", "zz_half.png.tmp"]), 0)
	_ok(lister._is_saved("zz_listed") and not lister._is_saved(probe_key),
		"thumbs/saved: once listed, the list answers and the disk is not asked")
	_ok(not lister._is_saved("wanted") and not lister._is_saved("zz_half") and not lister._is_saved("zz_half.png"),
		"thumbs/saved: only whole pictures are on it")
	_ok(lister._is_saved("zz_written_meanwhile") and not lister._is_saved("zz_removed_meanwhile"),
		"thumbs/saved: what was written or removed while the folder was read is laid over the listing")
	lister._note_saved("zz_listed", false)
	lister._note_saved("zz_new", true)
	_ok(not lister._is_saved("zz_listed") and lister._is_saved("zz_new"),
		"thumbs/saved: and a picture written or removed after is on it at once")
	DirAccess.remove_absolute(probe_file)
	lister.free()

	var key := baker._key_for("psx", "C:/roms/psx/a.chd", false)
	_eq(baker._key_for("psx", "C:/roms/psx/a.chd", false), key, "thumbs/a game's picture has one key")
	_ok(baker._key_for("psx", "C:/roms/psx/a.chd", true) != key, "thumbs/its case is another picture")
	_ok(baker._key_for("psx", "C:/roms/psx/b.chd", false) != key, "thumbs/and so is another game")
	_ok(baker._keys.size() == 3, "thumbs/keys are remembered, not worked out on every bind")
	baker.forget("a.chd")
	_eq(baker._keys.size(), 1, "thumbs/a scraped game's keys are worked out again, both of them")

	# A floppy wears the game's wheel when it has no label scan: a wheel arriving is a new picture. A disc's key
	# does not move for one (no disc wears a wheel), so no saved disc tile is taken again for it.
	var floppy := RomLibrary.rom_dir_for_system("amiga").path_join("menu_layout_tests_floppy.adf")
	var disc_rom := RomLibrary.rom_dir_for_system("psx").path_join("menu_layout_tests_disc.chd")
	var floppy_before := baker._key_for("amiga", floppy, false)
	var disc_before := baker._key_for("psx", disc_rom, false)
	var wheels: Array[String] = []
	for pair: Array in [["amiga", "menu_layout_tests_floppy"], ["psx", "menu_layout_tests_disc"]]:
		var wheel_dir := RomLibrary.rom_dir_for_system(str(pair[0])).path_join("media/wheel")
		var made_dir := not DirAccess.dir_exists_absolute(wheel_dir)
		DirAccess.make_dir_recursive_absolute(wheel_dir)
		var wheel_path := wheel_dir.path_join(str(pair[1]) + ".png")
		Image.create(4, 4, false, Image.FORMAT_RGBA8).save_png(wheel_path)
		wheels.append(wheel_path)
		if made_dir:
			wheels.append(wheel_dir)
	baker.forget(floppy)
	baker.forget(disc_rom)
	_ok(baker._key_for("amiga", floppy, false) != floppy_before, "thumbs/a floppy's picture is taken again once its wheel is in")
	_eq(baker._key_for("psx", disc_rom, false), disc_before, "thumbs/a disc's is not: it wears no wheel")
	for path: String in wheels:
		DirAccess.remove_absolute(path)

	# A disc painting RetroXR's face (no label art) holds the picture of the case it is in until the face is on.
	var case_root := Node3D.new()
	var painting := RetroDisc.new()
	case_root.add_child(painting)
	_ok(not MenuThumbBaker._art_pending(case_root), "thumbs/late art: a disc with nothing being painted holds nothing up")
	painting._paints = 1
	_ok(MenuThumbBaker._art_pending(case_root), "thumbs/late art: a case's disc painting its face holds the case's picture")
	_ok(MenuThumbBaker._art_pending(painting), "thumbs/late art: and a disc's own")
	painting._paints = 0
	_ok(not MenuThumbBaker._art_pending(case_root), "thumbs/late art: and lets it go once painted")
	case_root.free()

	# Only what is on screen is worth a picture.
	for name: String in ["a", "b", "c"]:
		baker._queue.append({"key": name, "rom_path": "C:/roms/%s.chd" % name})
		baker._queued[name] = true
	baker.keep_only(["C:/roms/b.chd"])
	_eq([baker._queue.size(), baker._queued.keys()], [1, ["b"]], "thumbs/scrolled away: only what is on screen stays queued")
	baker._queue.clear()
	baker._queued.clear()

	# A tile's thing with a copy goes to the copies' lane, several at once; a build keeps the line.
	var twin_job := {"key": "thing:menu_layout_tests_twin", "rom_path": "C:/roms/psx/twin.chd", "systemid": "psx",
		"label": "", "as_case": false, "only_thing": true}
	var twin_path := MenuThumbBaker.TWIN_DIR.path_join(MenuThumbBaker._twin_name(str(twin_job["key"])) + ".scn")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MenuThumbBaker.TWIN_DIR))
	var twin_file := FileAccess.open(twin_path, FileAccess.WRITE)
	twin_file.store_string("not read in this case")
	twin_file.close()
	var build_job := {"key": "thing:menu_layout_tests_build", "rom_path": "C:/roms/psx/build.chd", "systemid": "psx",
		"label": "", "as_case": false, "only_thing": true}
	var picture_job := {"key": "menu_layout_tests_picture", "rom_path": "C:/roms/psx/twin.chd", "systemid": "psx",
		"label": "", "as_case": false}
	_eq(baker._copy_route(twin_job.duplicate()), {"path": twin_path, "shipped": false},
		"thumbs/copies/a tile's thing with a copy on this machine takes the copy")
	_eq(baker._copy_route(build_job.duplicate()), {}, "thumbs/copies/one with no copy is built, in the builds' line")
	_eq(baker._copy_route(picture_job.duplicate()), {}, "thumbs/copies/and a picture is the stage's, never a copy")
	_ok(MenuThumbBaker.copy_slots() >= 2, "thumbs/copies/more than one copy is read at once",
		str(MenuThumbBaker.copy_slots()))
	baker._queue.append(twin_job.duplicate())
	baker._queue.append(build_job.duplicate())
	baker._copies_out = MenuThumbBaker.copy_slots()
	baker._start_copies()
	_eq(baker._queue.size(), 2, "thumbs/copies/no more than copy_slots() at once: a full lane starts none")
	_eq(baker._first_build(), 1, "thumbs/copies/and the builds' line passes over a copy waiting its turn")
	baker._copies_out = 0
	baker._queue.clear()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(twin_path))

	# A kind of thing that proves slow to build is found out, but not by one bad bake.
	baker._note_cost("game|snes|false", 400.0)
	_ok(not baker._is_slow("game|snes|false"), "thumbs/the first of a kind is not held against it")
	baker._note_cost("game|snes|false", 50.0)
	baker._note_cost("game|snes|false", 50.0)
	_ok(not baker._is_slow("game|snes|false"), "thumbs/nor are two slow bakes")
	baker._note_cost("game|snes|false", 50.0)
	_ok(baker._is_slow("game|snes|false"), "thumbs/three over the budget, and most of them, make a kind slow")
	baker._note_cost("case|psx|true", 400.0)
	for ms: float in [4.0, 50.0, 5.0, 48.0, 4.0, 47.0, 5.0, 3.0]:
		baker._note_cost("case|psx|true", ms)
	_ok(not baker._is_slow("case|psx|true"), "thumbs/a kind that is mostly quick stays quick, whatever its one-off costs")
	baker.queue_free()


# ── stage/ — MenuTileStage's handling of a thing (standing one needs a panel) ──

func _group_stage() -> void:
	_ok(not MenuTileStage.enabled(), "stage/headless, nothing stands in front of a tile")
	_ok(MenuTileStage.key_of("a.chd", true) != MenuTileStage.key_of("a.chd", false),
		"stage/a game's case and its disc are two things")

	# A page's tiles are freed whenever it is filled again. One still listed
	# raised the moment it was named as a Control and ended place(): every tile
	# stayed flat from the first time the player opened a second system.
	var tile_stage := MenuTileStage.new()
	_stage.add_child(tile_stage)
	var kept := Control.new()
	var gone := Control.new()
	_stage.add_child(kept)
	for tile: Control in [kept, gone]:
		var hole := Control.new()
		var art := Control.new()
		tile.add_child(hole)
		tile.add_child(art)
		tile_stage._tiles[tile] = {"key": "k|false", "hole": hole, "art": art}
	gone.free()
	_eq(tile_stage._live_tiles(), [kept] as Array[Control], "stage/a freed tile is forgotten, not looped over")
	_eq(tile_stage._tiles.size(), 1, "stage/and is off the list")
	# The menu shut: its panel hidden in the room, the list still "visible" in the
	# panel's SubViewport. The stage must not work a frame until it is opened, nor
	# be started by what still arrives (a thing built, a tile no longer pointed at).
	var shut_panel := Node3D.new()
	_stage.add_child(shut_panel)
	shut_panel.visible = false
	var shut := MenuTileStage.new()
	shut_panel.add_child(shut)
	_ok(not shut.is_processing(), "stage/made in a shut menu, it does nothing a frame")
	shut._hover_key = "k|false"
	shut.clear_hover()
	_ok(not shut.is_processing(), "stage/and nothing that arrives starts it")
	shut_panel.visible = true
	_ok(shut.is_processing() and shut._poll >= 0.25, "stage/the menu opened, it runs and places at once")
	shut._hover_key = "k|false"
	shut._lifts["k|false"] = 0.7
	shut._grows["k|false"] = 0.4
	shut_panel.visible = false
	_ok(not shut.is_processing(), "stage/shut again, it stops")
	_ok(shut._hover_key.is_empty() and shut._lifts.is_empty() and shut._grows.is_empty(),
		"stage/and what was lifted or growing is at rest for the next opening")
	shut_panel.queue_free()
	# More tiles on the page than the stage keeps things (a panel pulled out to
	# eight by six): a thing a tile stands for is never the one let go, or its
	# tile asks for it again and the top rows flicker for ever.
	var many: Array[Control] = []
	for i in MenuTileStage.KEEP + 12:
		var tile := Control.new()
		_stage.add_child(tile)
		many.append(tile)
		tile_stage._tiles[tile] = {"key": "on%d|false" % i, "hole": Control.new(), "art": Control.new()}
		tile.add_child(tile_stage._tiles[tile]["hole"])
		tile.add_child(tile_stage._tiles[tile]["art"])
		tile_stage._things["on%d|false" % i] = {"thing": null, "kind": "thing", "box": AABB()}
	for i in 5:
		tile_stage._things["off%d|false" % i] = {"thing": null, "kind": "thing", "box": AABB()}
	var let_go := tile_stage._trim_own()
	var kept_on := 0
	for i in MenuTileStage.KEEP + 12:
		kept_on += int(tile_stage._things.has("on%d|false" % i))
	_eq([let_go, kept_on, tile_stage._things.keys().filter(func(k: String) -> bool: return k.begins_with("off")).size()],
		[5, MenuTileStage.KEEP + 12, 0],
		"stage/over its budget it lets go of what no tile stands for, and of nothing a tile on the page wants")
	for tile: Control in many:
		tile_stage._tiles.erase(tile)
		tile.free()
	# While its thing is being made a tile's flat picture wears a ring going
	# round; with nothing coming it wears none.
	var pic := Control.new()
	_stage.add_child(pic)
	var pic_hole := Control.new()
	pic.add_child(pic_hole)
	tile_stage._mark_making(pic_hole, true)
	var mark := pic.get_node_or_null(MenuTileStage.MAKING_MARK) as Control
	var ring := mark.get_node_or_null("Ring") as ProgressRing if mark != null else null
	_ok(mark != null and mark.visible and ring != null and ring.unknown and (mark.get_node("Word") as Label).text == "3D",
		"stage/a tile whose thing is being made wears 3D in a ring going round")
	tile_stage._mark_making(pic_hole, true)
	_eq(pic.get_child_count(), 2, "stage/one mark, however often it is said")
	tile_stage._mark_making(pic_hole, false)
	_ok(mark != null and not mark.visible and not ring.unknown, "stage/and none once its thing stands or is not coming")
	pic.free()
	tile_stage._drop_all()
	_ok(not tile_stage._take({"rom_path": "none", "as_case": false}, null), "stage/and nothing that walks the tiles trips on one")
	# Each thing turns from rest: pointing at one after another for a minute
	# must not leave the next with a minute's turning to catch up on.
	tile_stage._things = {"a": {}, "b": {}}
	tile_stage._hover_key = "a"
	for i in 600:
		tile_stage._process(0.1)
	tile_stage._hover_key = "b"
	tile_stage._process(0.1)
	_ok(absf(tile_stage._turn_of("b")) < 0.2, "stage/a thing just pointed at starts turning from rest")
	_ok(absf(tile_stage._turn_of("a")) <= PI, "stage/and one let go of settles back by the nearest way")
	for i in 10:
		tile_stage._process(0.1)
	_ok(not tile_stage._spins.has("a"), "stage/back in its box, it forgets how far it turned")
	tile_stage._things = {}

	# A tile pressed to spawn gives up what stands in it: that is what flies out
	# to the object (SpawnFlight), and its box stays for the next one.
	MenuTileStage.forget_press()
	_ok(MenuTileStage.take_pressed().is_empty(), "stage/fly/with no tile pressed there is nothing to fly out")
	var standing := Node3D.new()
	tile_stage.add_child(standing)
	standing.position = Vector3(0.2, 0.1, -0.04)
	standing.scale = Vector3.ONE * 0.5
	var its_box := MeshInstance3D.new()
	tile_stage.add_child(its_box)
	tile_stage._things = {"k|false": {"thing": standing, "kind": "cartridge", "box": AABB()}}
	tile_stage._cubbies = {"k|false": its_box}
	tile_stage.note_press(kept)
	MenuTileStage._pressed_ms -= MenuTileStage.PRESS_KEPT_MS + 1
	_ok(MenuTileStage.take_pressed().is_empty() and standing.get_parent() == tile_stage,
		"stage/fly/a press long past leaves its thing in its box")
	tile_stage.note_press(kept)
	MenuTileStage.forget_press()
	_ok(MenuTileStage.take_pressed().is_empty(), "stage/fly/a press that came to nothing is forgotten")
	# A tile let go of away from it forgets only its OWN press: another tile's,
	# pressed since, is still the one the next spawn leaves.
	tile_stage.note_press(kept)
	var elsewhere := Control.new()
	MenuTileStage.forget_press(elsewhere)
	_ok(MenuTileStage._pressed_tile == kept, "stage/fly/a tile forgets its own press, not another's")
	elsewhere.free()
	MenuTileStage.forget_press(kept)
	_ok(MenuTileStage.take_pressed().is_empty(), "stage/fly/let go of away from the tile, nothing flies out")
	tile_stage.note_press(kept)
	var where := standing.global_transform
	var left := MenuTileStage.take_pressed()
	_ok(left.get("thing") == standing and standing.get_parent() == null and (left["at"] as Transform3D).is_equal_approx(where),
		"stage/fly/the pressed tile's thing is handed over, out of the tree, with where it stood")
	_ok(not tile_stage._things.has("k|false") and is_instance_valid(its_box) and not its_box.is_queued_for_deletion()
		and tile_stage._regrow.has("k|false"), "stage/fly/its box stays, waiting for the next one")
	_ok(MenuTileStage.take_pressed().is_empty(), "stage/fly/one press, one thing")
	# The next one grows into the box; a thing that follows nothing stands at once.
	tile_stage._things = {"k|false": {}, "other": {}}
	tile_stage._grows = {"k|false": 0.0}
	tile_stage._process(MenuTileStage.GROW_TIME * 0.5)
	var half := float(tile_stage._grows.get("k|false", -1.0))
	tile_stage._process(MenuTileStage.GROW_TIME * 0.6)
	_ok(half > 0.4 and half < 0.6 and not tile_stage._grows.has("k|false") and not tile_stage._grows.has("other"),
		"stage/fly/the next thing grows into the box and is then at rest")
	tile_stage._things = {}
	tile_stage._cubbies = {}
	standing.free()
	its_box.free()
	# The flight: from the tile's place and size to the object's, at its own size.
	var from_tile := Transform3D(Basis.from_euler(Vector3(0.0, 0.4, 0.0)).scaled(Vector3.ONE * 0.4), Vector3(0.3, 0.2, -0.05))
	var to_hand := Transform3D(Basis.from_euler(Vector3(0.3, -0.5, 0.1)), Vector3(-0.1, -0.2, 0.6))
	var mid := SpawnFlight.pose_at(from_tile, to_hand, 0.5)
	_ok(SpawnFlight.pose_at(from_tile, to_hand, 0.0).is_equal_approx(from_tile)
		and SpawnFlight.pose_at(from_tile, to_hand, 1.0).is_equal_approx(to_hand)
		and SpawnFlight.pose_at(from_tile, to_hand, 3.0).is_equal_approx(to_hand),
		"stage/fly/a flight starts as the tile's thing stood and ends as the object is, at its true size")
	_ok(mid.basis.get_scale().x > 0.4 and mid.basis.get_scale().x < 1.0 and mid.origin.z > -0.05 and mid.origin.z < 0.6,
		"stage/fly/and is between the two on the way")
	# A thing of several parts (a cable, an adapter with its lead): the hand takes
	# ONE part and the root stays where it was made. The copy is of the whole
	# thing, so it flies to where its root must be for that part to meet the real
	# one, not with its root on the part.
	var whole := Node3D.new()
	_stage.add_child(whole)
	whole.position = Vector3(0.0, 1.0, 0.3)
	var part := Node3D.new()
	whole.add_child(part)
	part.position = Vector3(0.4, 0.0, 0.1)
	var rest := whole.global_transform.affine_inverse() * part.global_transform
	part.global_position = Vector3(-0.2, 0.9, 0.7)
	var flier := Node3D.new()
	var flight := SpawnFlight.start(flier, Transform3D.IDENTITY, whole, part, rest)
	_ok((flight._to * rest).is_equal_approx(part.global_transform) and not flight._to.origin.is_equal_approx(part.global_position),
		"stage/fly/a copy of a thing of parts lands with its held part ON the held part, its root off it")
	flight.free()
	whole.visible = true
	var plain := SpawnFlight.start(Node3D.new(), Transform3D.IDENTITY, whole)
	_ok(plain._to.is_equal_approx(whole.global_transform), "stage/fly/and a thing in one piece lands root on root")
	plain.free()
	whole.free()
	# A tile the list's edge cuts keeps its thing only where the panel hides the
	# rest. The panel is 2200 x 1800 px here, the list's window ends 110 px above
	# its bottom edge, a box is 150 px deep, the eye 1700 px out.
	var panel_px := Vector2(2200, 1800)
	var window := Rect2(200, 300, 1900, 1390)
	var above := Vector3(1100, 600, 1700)
	var slightly := Rect2(400, 1500, 300, 280)
	var mostly := Rect2(400, 1620, 300, 280)
	_ok(MenuTileStage.cut_hidden(slightly, window, panel_px, 150.0, above, 300.0),
		"stage/cut/a tile the bottom edge cuts a little keeps its thing: the eye is above, and sees no box under the panel")
	_ok(not MenuTileStage.cut_hidden(mostly, window, panel_px, 150.0, above, 300.0),
		"stage/cut/one that reaches past the panel's own edge does not: its thing would stand out under the menu")
	_ok(not MenuTileStage.cut_hidden(slightly, window, panel_px, 150.0, Vector3(1100, 2600, 1700), 300.0),
		"stage/cut/nor one whose box an eye BELOW the panel would see under its edge")
	_ok(not MenuTileStage.cut_hidden(slightly, window, panel_px, 150.0, Vector3.INF, 0.0)
		and MenuTileStage.cut_hidden(slightly, window, panel_px, 10.0, Vector3.INF, 0.0),
		"stage/cut/with no eye to ask, the panel must reach past the tile by the box's depth")
	_ok(MenuTileStage.cut_hidden(Rect2(400, 200, 300, 280), window, panel_px, 150.0, above, 300.0),
		"stage/cut/a tile the top edge cuts, under the menu's header, keeps its thing")
	# It is the THING that must not reach past the panel, not its tile: a brick
	# in the middle of a tile that is mostly cut still stands in its box.
	var brick := Rect2(mostly.get_center() - Vector2(90, 30), Vector2(180, 60))
	_ok(MenuTileStage.cut_hidden(mostly, window, panel_px, 150.0, above, 300.0, brick),
		"stage/cut/a tile mostly cut keeps a thing that itself stays inside the panel")
	_ok(not MenuTileStage.cut_hidden(mostly, window, panel_px, 150.0, above, 300.0, Rect2(brick.position, Vector2(180, 200))),
		"stage/cut/and not one that would itself reach past the panel's edge")
	var fitted := MenuTileStage.rest_fit(AABB(Vector3(-0.05, -0.02, -0.04), Vector3(0.10, 0.04, 0.08)), "thing", 0.14, 0.11)
	_ok((fitted["span"] as Vector3).x * float(fitted["fit"]) <= 0.14 and (fitted["span"] as Vector3).y * float(fitted["fit"]) <= 0.11
		and float(fitted["depth"]) >= MenuTileStage.DEPTH and float(fitted["depth"]) <= MenuTileStage.MAX_DEPTH,
		"stage/cut/a thing is fitted inside its tile, its box between the shallowest and the deepest")
	# Which way each faces: the cosine between its front (+Z) and the eye's line.
	var gun := MenuTileStage.rest_fit(AABB(Vector3(-0.02, -0.1, -0.2), Vector3(0.04, 0.2, 0.4)), "thing", 0.14, 0.11)
	var ride := MenuTileStage.rest_fit(AABB(Vector3(-0.4, 0.0, -1.5), Vector3(0.8, 1.9, 3.0)), "thing", 0.14, 0.11)
	_ok((gun["faced"] as Basis).z.z < 0.6 and (ride["faced"] as Basis).z.z > 0.9,
		"stage/facing/a light gun shows its side, a cabinet with a seat before it its front")
	# Where a spawn starts: on the player's side of the menu (its +Z), not behind it.
	var menu_at := Transform3D(Basis.from_euler(Vector3(0.1, 2.0, 0.0)), Vector3(1.0, 1.4, -2.0))
	var controller: GDScript = load("res://Scripts/UI/spawn_menu/spawn_menu_controller.gd")
	var spot: Vector3 = controller.spawn_spot(menu_at, false)
	var floor_spot: Vector3 = controller.spawn_spot(menu_at, true)
	_ok((spot - menu_at.origin).dot(menu_at.basis.z) > 0.2 and is_equal_approx(spot.y, menu_at.origin.y),
		"stage/fly/a spawned thing starts in front of the menu, level with it")
	_ok((floor_spot - menu_at.origin).dot(menu_at.basis.z) < -1.0, "stage/fly/and one that stands on the floor, a stride past it")
	tile_stage.queue_free()
	kept.queue_free()

	# A box is drawn from inside only: every triangle of it faces its middle.
	var cubby := MenuTileStage._make_cubby_mesh()
	var points: PackedVector3Array = cubby.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var outward := 0
	for i in range(0, points.size(), 3):
		if (points[i + 1] - points[i]).cross(points[i + 2] - points[i]).dot(Vector3(0, 0, -0.5) - points[i]) > 0.0:
			outward += 1
	_eq(outward, 0, "stage/a box's walls face inward, so it is not seen from behind the panel")
	_eq(points.size(), 30, "stage/five walls of two triangles")

	# A thing built for its picture takes the cord it made for itself with it.
	var owner_script := GDScript.new()
	owner_script.source_code = "extends Node3D
var _cable_instance: Node = null
var _cable: Node = null
"
	owner_script.reload()
	var pictured := Node3D.new()
	pictured.set_script(owner_script)
	_stage.add_child(pictured)
	var cord_in_room := Node3D.new()
	add_child(cord_in_room)
	var cord_of_its_own := Node3D.new()
	pictured.add_child(cord_of_its_own)
	var bystander := Node3D.new()
	add_child(bystander)
	pictured.set("_cable_instance", cord_in_room)
	pictured.set("_cable", cord_of_its_own)
	_eq(MenuThumbBaker.free_companions(pictured), 1, "stage/the cord a pictured thing left in the room is freed")
	_ok(cord_in_room.is_queued_for_deletion() and not cord_in_room.is_inside_tree(), "stage/and is out of the room at once")
	_ok(not cord_of_its_own.is_queued_for_deletion(), "stage/a part of the thing itself is not a cord in the room")
	_ok(not bystander.is_queued_for_deletion(), "stage/and nothing else that is in the room is touched")
	# What its own sockets hold: a cover that is in the room goes with it, the
	# cable a seated plug ends is freed whole, and a thing that merely hangs
	# somewhere under something in the room is LEFT ALONE (the first version
	# climbed to a child of the room and freed it: the menu's own panel).
	var zone_scene := load("res://addons/godot-xr-tools/objects/snap_zone.tscn") as PackedScene
	var room := get_tree().current_scene
	var cover := Node3D.new()
	cover.name = "Cover"
	room.add_child(cover)
	cover.add_to_group("spawned")
	var cable := Node3D.new()
	cable.name = "Cable"
	room.add_child(cable)
	var plug := Node3D.new()
	cable.add_child(plug)
	var panel := Node3D.new()
	panel.name = "NotACable"
	room.add_child(panel)
	var deep := Node3D.new()
	panel.add_child(deep)
	var hanging := Node3D.new()
	deep.add_child(hanging)
	var zones: Array[XRToolsSnapZone] = []
	for held: Node3D in [cover, plug, hanging]:
		var zone := zone_scene.instantiate() as XRToolsSnapZone
		pictured.add_child(zone)
		zone.picked_up_object = held
		zones.append(zone)
	pictured.set("_cable_instance", null)
	MenuThumbBaker.free_companions(pictured)
	_ok(cover.get_parent() == zones[0] and not cover.is_in_group("spawned"),
		"stage/a cover seated on a pictured thing goes with it, out of the room and its groups")
	_ok(cable.is_queued_for_deletion() and not cable.is_inside_tree(), "stage/the cable a seated plug ends is freed whole")
	_ok(not panel.is_queued_for_deletion() and panel.is_inside_tree() and hanging.get_parent() == deep,
		"stage/and what only hangs under something in the room is left alone, with all above it")
	# A part the thing made beside ITSELF, in the stage it stands in (a prebuilt PC's board): it goes with the picture too,
	# or the PC is pictured as an empty case and the board stays in the stage, saved into the room.
	var beside := Node3D.new()
	beside.name = "BoardBeside"
	_stage.add_child(beside)
	beside.add_to_group("spawned")
	var chip := Node3D.new()
	chip.name = "ChipOnTheBoard"
	_stage.add_child(chip)
	var chip_zone := zone_scene.instantiate() as XRToolsSnapZone
	beside.add_child(chip_zone)
	chip_zone.picked_up_object = chip
	zones.append(chip_zone)
	var beside_zone := zone_scene.instantiate() as XRToolsSnapZone
	pictured.add_child(beside_zone)
	beside_zone.picked_up_object = beside
	zones.append(beside_zone)
	MenuThumbBaker.free_companions(pictured)
	_ok(beside.get_parent() == beside_zone and not beside.is_in_group("spawned"),
		"stage/a part the thing seated from its own stage goes with its picture, out of every group")
	_ok(chip.get_parent() == chip_zone and chip_zone.picked_up_object == chip,
		"stage/and so does what that part holds (its socket does not let go of it on the way)")
	# Moved whole (the stage to its tile, a tile to the room): every socket still holds what it held, nothing dropped.
	var seats := MenuThumbBaker.keep_seats(pictured)
	var pictured_parent := pictured.get_parent()
	pictured_parent.remove_child(pictured)
	MenuThumbBaker.give_back_seats(seats)
	pictured_parent.add_child(pictured)
	_ok(beside_zone.picked_up_object == beside and chip_zone.picked_up_object == chip,
		"stage/a thing moved whole keeps every part seated (keep_seats)")
	# Handed from the picture stage to a tile, a seated cover goes with its thing: its grab driver, in the world's frame
	# and stopped, put a PC's side panel back in front of the menu.
	var booth := Node3D.new()
	add_child(booth)
	var cased := Node3D.new()
	booth.add_child(cased)
	var lid_zone := zone_scene.instantiate() as XRToolsSnapZone
	cased.add_child(lid_zone)
	lid_zone.position = Vector3(0.1, 0.2, 0.0)
	var lid := CoverSlots.new_port_cover("test_lid", Vector3(0.1, 0.004, 0.1), "")
	lid_zone.add_child(lid)
	lid_zone.pick_up_object(lid)
	await get_tree().physics_frame
	await get_tree().physics_frame
	cased.process_mode = Node.PROCESS_MODE_DISABLED
	var tile_box := Node3D.new()
	add_child(tile_box)
	tile_box.position = Vector3(0.0, 1.0, -2.0)
	var handing := MenuThumbBaker.new()
	handing._stage = booth
	handing.add_taker(func(_job: Dictionary, took: Node3D) -> bool:
		tile_box.add_child(took)
		return true)
	handing._hand_over({}, cased)
	cased.position = Vector3(0.5, 0.0, 0.0)
	cased.scale = Vector3.ONE * 0.2
	await get_tree().physics_frame
	await get_tree().process_frame
	_ok(lid_zone.picked_up_object == lid and lid.global_transform.is_equal_approx(lid_zone.global_transform),
		"stage/a cover seated on a thing handed to a tile stands on it there (%s, its slot %s)" % [lid.global_position, lid_zone.global_position])
	handing.free()
	tile_box.queue_free()
	booth.queue_free()
	# These stand-ins are not pickables: a zone letting go of one would call
	# what it does not have.
	for zone: XRToolsSnapZone in zones:
		zone.picked_up_object = null
	panel.queue_free()
	pictured.queue_free()
	bystander.queue_free()

	# A thing on the stage is scenery: the laser must pass through it to the tile.
	var thing := RigidBody3D.new()
	thing.collision_layer = 5
	thing.collision_mask = 3
	var area := Area3D.new()
	area.collision_layer = 1 << 19
	thing.add_child(area)
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.position = Vector3(0.1, 0.0, 0.0)
	thing.add_child(mesh)
	var stage := MenuTileStage.new()
	stage._strip(thing)
	_eq([thing.collision_layer, thing.collision_mask, area.collision_layer], [0, 0, 0],
		"stage/a thing on the stage collides with nothing, its areas included")
	_ok(not thing.input_ray_pickable, "stage/and no ray picks it")
	_ok(mesh.layers & MenuTileStage.LIGHT_LAYER != 0 and mesh.layers & 1 != 0,
		"stage/it is drawn as before, and on the stage light's layer too")
	_eq(mesh.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "stage/and casts no shadow into the room")

	# The box a thing is fitted by, for a tree that is not in the scene yet.
	var box := MenuThumbBaker.visual_box(thing)
	_ok(box.get_center().is_equal_approx(Vector3(0.1, 0.0, 0.0)) and box.size.is_equal_approx(Vector3.ONE),
		"stage/a thing's box is where its meshes are")
	thing.free()
	stage.free()


# ── modmenu/ — themes and pages a mod adds (ModApi, the two catalogs, ModSettings) ─

func _mod_api(mod_id: String) -> ModApi:
	return ModApi.new(ModManifest.parse({"id": mod_id, "api_version": 1,
		"entry": "res://mods/%s/m.gd" % mod_id, "name": mod_id, "version": "1.0.0"}),
		ModHooks.new(get_tree()))


## A copy this machine saves of a thing was its whole body and its raw cover:
## 300 of them were 293 MB, a third of it the same cartridge bodies again and
## half of it uncompressed pictures. MenuTwinParts writes a mesh once for every
## copy that draws it and packs the pictures, and changes nothing the room
## draws with.
func _group_twin_parts() -> void:
	var dir_was := MenuTwinParts.dir
	MenuTwinParts.dir = "user://twin_parts_scratch"
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.UP]:
		tool.add_vertex(v)
	var body := tool.commit()
	var label := ImageTexture.create_from_image(Image.create_empty(16, 16, false, Image.FORMAT_RGBA8))
	var worn := StandardMaterial3D.new()
	worn.albedo_texture = label
	var twins: Array[Node3D] = []
	var got: Array = []
	for i in 2:
		var twin := Node3D.new()
		var part := MeshInstance3D.new()
		part.mesh = body
		part.material_override = worn
		twin.add_child(part)
		twins.append(twin)
		got.append(MenuTwinParts.lighten(twin))
	var first := twins[0].get_child(0) as MeshInstance3D
	var second := twins[1].get_child(0) as MeshInstance3D
	var files := Array(DirAccess.get_files_at(ProjectSettings.globalize_path(MenuTwinParts.dir)))
	_ok(int(got[0]["meshes"]) == 1 and first.mesh != body and first.mesh.resource_path.begins_with(MenuTwinParts.dir),
		"twinparts/a copy's mesh is a file of its own that the copy refers to", first.mesh.resource_path)
	_ok(files.size() == 1 and second.mesh.resource_path == first.mesh.resource_path,
		"twinparts/and the next copy that draws the same mesh refers to the same file", str(files))
	_ok(body.resource_path.is_empty() and worn.albedo_texture == label,
		"twinparts/the thing's own mesh and material are as they were: nothing the room draws with is changed")
	var packed_one := (first.material_override as StandardMaterial3D).albedo_texture
	_ok(first.material_override != worn and (packed_one is PortableCompressedTexture2D or int(got[0]["pictures"]) == 0),
		"twinparts/its picture is packed in a material of the copy's own", packed_one.get_class() if packed_one != null else "none")
	# Storage > Clear saved 3D tiles: every part goes, and none is remembered.
	var cleared := MenuTwinParts.clear()
	var left := DirAccess.get_files_at(ProjectSettings.globalize_path(MenuTwinParts.dir))
	_ok(cleared == files.size() and left.is_empty() and MenuTwinParts._known.is_empty(),
		"twinparts/clearing deletes every shared mesh and forgets where each was", "%d deleted, %d left" % [cleared, left.size()])
	for twin: Node3D in twins:
		twin.free()
	for f: String in files:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(MenuTwinParts.dir).path_join(f))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(MenuTwinParts.dir))
	MenuTwinParts.dir = dir_was


## A lead's picture is its plugs, each on a stub of its cord, and the stub stands
## where the ROPE has that cord fixed. A composite lead frays into a tail a plug
## at both ends and keeps those in the rope's per-tail slots: read only at its
## two single ends, it was pictured as six plugs and no cord at all.
func _group_cable_picture() -> void:
	for row: Array in [["res://Scenes/Objects/cables/composite_cable.tscn", 6, "a composite lead has a stub of cord on each of its six plugs"],
			["res://Scenes/Objects/cables/power_cord.tscn", 2, "a mains lead has one on each end"]]:
		var lead := (load(str(row[0])) as PackedScene).instantiate() as Node3D
		add_child(lead)
		for f in 3:
			await get_tree().process_frame
		lead.process_mode = Node.PROCESS_MODE_DISABLED
		var posed := MenuThumbBaker.pose_cable(lead)
		var stubs := lead.find_children("PictureStub*", "MeshInstance3D", true, false)
		_ok(posed and stubs.size() == int(row[1]), "cable/" + str(row[2]), "%d stubs" % stubs.size())
		if str(row[0]).contains("composite"):
			# On the plug's own cable_anchor, the number its cord hangs by.
			var off := 0.0
			for stub: MeshInstance3D in stubs:
				var plug := stub.get_parent() as Node3D
				var anchor: Vector3 = plug.get("cable_anchor")
				var start := stub.position - stub.basis.y * MenuThumbBaker.STUB_LENGTH * 0.5
				off = maxf(off, start.distance_to(anchor))
			_ok(off < 0.0005, "cable/and each stub starts where its plug's cord is fixed", "%.2f mm off" % (off * 1000.0))
		lead.queue_free()


func _group_mod_menu() -> void:
	MenuThemeCatalog.clear_mods()
	MenuPageCatalog.clear_mods()
	ModSettings.forget_all()
	var settings_file := "user://mods/t.menu/settings.json"
	var saved: Variant = _snapshot_file(settings_file)
	if FileAccess.file_exists(settings_file):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(settings_file))
	_eq(SpawnMenu2D.page_ids().size(), 10, "modmenu/the menu has ten pages of its own")
	_eq(MenuThemeCatalog.PAGE_IDS, SpawnMenu2D.page_ids(), "modmenu/and the theme catalog names the same ten")

	var api := _mod_api("t.menu")
	# ── a theme ──
	_ok(not _mod_api("t.bad").register_menu_theme("amber", {"label": "Amber"}),
		"modmenu/a theme's id carries its mod's name")
	_ok(api.register_menu_theme("t.menu:amber", {"label": "Amber",
		"tokens": {"colors": {"accent": "#ffb000", "no_such": "#fff"}}}), "modmenu/a mod registers a theme")
	_ok(MenuThemeCatalog.has_theme("t.menu:amber") and MenuThemeCatalog.owner_of("t.menu:amber") == "t.menu",
		"modmenu/and it is in the catalog under its mod")
	_ok("
".join(api.problems()).contains("no_such"), "modmenu/a color the game does not know is said, not refused")
	_ok(not api.failed(), "modmenu/and the mod still loads")
	_ok(not MenuThemeCatalog.is_scripted("t.menu:amber"), "modmenu/a theme of tokens alone brings no code")
	_ok((api.contributions().get("menu_theme", []) as Array).has("Amber"), "modmenu/the Mods page will list the theme")

	var other := _mod_api("t.other")
	_ok(not other.register_menu_theme("t.other:x", {"label": "X", "shell": "res://mods/t.menu/shell.gd"}),
		"modmenu/a theme's shell must be the mod's own file")
	_ok(not other.register_menu_theme("t.other:y", {"label": "Y", "pages": {"nope": "res://mods/t.other/p.tscn"}}),
		"modmenu/a theme can replace only a page the menu has")
	_ok(other.register_menu_theme("t.other:z", {"label": "Z", "pages": {"about": "res://mods/t.other/p.tscn"}}),
		"modmenu/and may replace one of those with a scene of its own")
	_ok(MenuThemeCatalog.is_scripted("t.other:z"), "modmenu/which makes it a theme with code, the kind the menu guards")
	# A scene that is not there: the shell falls back rather than failing.
	MenuThemeCatalog.register_mod_theme("t.other:shelled", {"label": "S", "shell": "res://mods/t.other/none.gd"}, "t.other")
	MenuTheme.use("t.other:shelled")
	_ok(MenuShell.create() is MenuShell.Rail, "modmenu/a theme whose shell will not load gets the built-in frame")
	MenuTheme.use(MenuThemeTokens.DEFAULT_ID)

	# ── a page ──
	_ok(not api.register_menu_page("t.menu:a", {"label": "", "settings": [{"type": "switch", "key": "k"}]}),
		"modmenu/a page needs a label")
	_ok(not api.register_menu_page("t.menu:b", {"label": "B", "under": "graphics",
		"settings": [{"type": "switch", "key": "k"}]}), "modmenu/a page goes under a page that has tabs")
	_ok(not api.register_menu_page("t.menu:c", {"label": "C"}), "modmenu/a page is a scene or settings")
	_ok(not api.register_menu_page("t.menu:d", {"label": "D", "scene": "res://mods/t.menu/p.tscn",
		"settings": [{"type": "switch", "key": "k"}]}), "modmenu/and not both")
	_ok(not api.register_menu_page("t.menu:e", {"label": "E", "settings": [{"type": "knob", "key": "k"}]}),
		"modmenu/a setting is one of the kinds the menu builds")
	_ok(not api.register_menu_page("t.menu:f", {"label": "F", "settings": [{"type": "slider"}]}),
		"modmenu/and has a key to be kept under")
	_ok(not api.register_menu_page("t.menu:g", {"label": "G", "scene": "res://Scenes/UI/spawn_menu.tscn"}),
		"modmenu/a page's scene must be the mod's own file")
	var rows := [
		{"type": "switch", "key": "loud", "label": "Loud", "default": false, "hint": "Louder."},
		{"type": "slider", "key": "gain", "label": "Gain", "default": 0.5, "min": 0.0, "max": 2.0, "step": 0.1},
		{"type": "note", "label": "That is all."},
	]
	_ok(api.register_menu_page("t.menu:options", {"label": "My Mod", "under": "options", "settings": rows}),
		"modmenu/a mod adds a page of settings under OPTIONS")
	_ok(api.register_menu_page("t.menu:own", {"label": "Mine", "settings": [{"type": "switch", "key": "x", "label": "X"}]}),
		"modmenu/and a page of its own on the rail")
	_eq(MenuPageCatalog.pages_under("options"), ["t.menu:options"], "modmenu/the catalog knows which page is whose tab")
	_eq(MenuPageCatalog.pages_under(""), ["t.menu:own"], "modmenu/and which stand on the rail")

	MenuTheme.use(MenuThemeTokens.DARK_ID)
	var tabs := TabContainer.new()
	_stage.add_child(tabs)
	MenuPageCatalog.add_tabs("options", tabs, null)
	_eq(tabs.get_tab_count(), 1, "modmenu/the page is added to its host's tabs")
	_eq(tabs.get_tab_title(0), "My Mod", "modmenu/titled with its label")
	await get_tree().process_frame

	var settings := api.settings()
	_ok(settings == ModSettings.for_mod("t.menu"), "modmenu/a mod's settings are one object, whoever asks")
	var heard: Array = []
	settings.changed.connect(func(key: String, value: Variant) -> void: heard.append([key, value]))
	var toggles := tabs.find_children("*", "VRToggle", true, false)
	_eq(toggles.size(), 1, "modmenu/a switch row is built for a switch setting")
	(toggles[0] as VRToggle).button_pressed = true
	_eq(settings.get_value("loud", false), true, "modmenu/flipping it sets the mod's setting")
	_eq(heard, [["loud", true]], "modmenu/and tells whoever listens, once")
	settings.set_value("loud", true)
	_eq(heard.size(), 1, "modmenu/setting it to what it is tells nobody")
	var sliders := tabs.find_children("*", "HSlider", true, false)
	_eq((sliders[0] as HSlider).value, 0.5, "modmenu/a slider starts at its default")
	(sliders[0] as HSlider).value = 1.5
	_eq(settings.get_value("gain"), 1.5, "modmenu/and moving it sets its setting")

	ModSettings.forget_all()
	_eq(ModSettings.for_mod("t.menu").get_value("gain"), 1.5, "modmenu/settings are kept between runs")
	tabs.queue_free()

	# A page's scene that will not load is a line saying so, not a broken menu.
	MenuPageCatalog.register_mod_page("t.menu:broken", {"label": "Broken", "scene": "res://mods/t.menu/none.tscn"}, "t.menu")
	var broken := MenuPageCatalog.build("t.menu:broken", null)
	_ok(broken != null and not broken.find_children("*", "Label", true, false).is_empty(),
		"modmenu/a page whose scene is missing says so in its place")
	broken.free()

	# ── the session's mod check ──
	_ok(api.menu_only(), "modmenu/a mod of themes and pages alone is left out of the netplay mod check")
	_ok(not _mod_api("t.none").menu_only(), "modmenu/a mod that registered nothing is not: it is counted")
	var hooked := _mod_api("t.hooked")
	hooked.register_menu_theme("t.hooked:x", {"label": "X"})
	hooked.on_node_added(&"RetroSystem", func(_n: Node) -> void: pass)
	_ok(not hooked.menu_only(), "modmenu/nor is one that also watches the room")
	var rec := ModRecord.new()
	rec.api = api
	_ok(Mods._menu_only(rec), "modmenu/the mod manager passes such a mod over")
	rec.api = null
	_ok(not Mods._menu_only(rec), "modmenu/and counts one whose registrations are gone")
	hooked.withdraw()

	api.withdraw()
	other.withdraw()
	_ok(not MenuThemeCatalog.has_theme("t.menu:amber") and MenuPageCatalog.ids().is_empty(),
		"modmenu/a withdrawn mod takes its themes and its pages with it")
	MenuThemeCatalog.clear_mods()
	MenuPageCatalog.clear_mods()
	ModSettings.forget_all()
	_restore_file(settings_file, saved)


# ── guard/ — a theme that brings code is used once on trust ───────────────────

func _group_guard() -> void:
	var scene := load("res://Scenes/UI/spawn_menu.tscn") as PackedScene
	var guard := SpawnMenu2D.THEME_GUARD
	var saved_guard: Variant = _snapshot_file(guard)
	var saved_theme := AppPrefs.menu_theme
	MenuThemeCatalog.clear_mods()
	# A page that is not there: the theme still counts as one with code.
	MenuThemeCatalog.register_mod_theme("t.guard:coded", {"label": "Coded",
		"pages": {"about": "res://mods/t.guard/none.tscn"}}, "t.guard")
	AppPrefs.menu_theme = "t.guard:coded"

	# The last build with it never finished: its marker is still there.
	var f := FileAccess.open(guard, FileAccess.WRITE)
	f.store_string("t.guard:coded")
	f.close()
	var menu := scene.instantiate() as Control
	_stage.add_child(menu)
	_eq(MenuTheme.active_id(), MenuThemeTokens.DEFAULT_ID, "guard/a theme that did not come up is not used again")
	_eq(AppPrefs.menu_theme, "t.guard:coded", "guard/the player's choice is kept, not rewritten")
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(not FileAccess.file_exists(guard), "guard/the marker is spent")
	menu.queue_free()
	await get_tree().process_frame

	# So the next build tries it again, and this time it comes up.
	menu = scene.instantiate() as Control
	_stage.add_child(menu)
	_eq(MenuTheme.active_id(), "t.guard:coded", "guard/the next menu tries the theme again")
	_ok(FileAccess.file_exists(guard), "guard/with the marker down while it is built")
	_ok(menu.current_page() == "spawn", "guard/a page scene that will not load leaves the built-in page")
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(not FileAccess.file_exists(guard), "guard/and lifted once the menu is up")
	menu.queue_free()
	await get_tree().process_frame

	# A theme whose mod is gone: the default, and the choice kept.
	MenuThemeCatalog.clear_mods()
	menu = scene.instantiate() as Control
	_stage.add_child(menu)
	_eq(MenuTheme.active_id(), MenuThemeTokens.DEFAULT_ID, "guard/a theme whose mod is gone shows the default")
	await get_tree().process_frame
	menu.queue_free()
	await get_tree().process_frame

	AppPrefs.menu_theme = saved_theme
	MenuTheme.use(MenuThemeTokens.DEFAULT_ID)
	_restore_file(guard, saved_guard)


# ── assets/ — the files a theme brings: fonts, pictures, sounds ───────────────

func _group_assets() -> void:
	MenuThemeCatalog.clear_mods()
	var api := _mod_api("t.assets")
	_ok(not api.register_menu_theme("t.assets:a", {"label": "A", "fonts": {"body": "res://fonts/Michroma-Regular.ttf"}}),
		"assets/a theme's font must be the mod's own file")
	_ok(not api.register_menu_theme("t.assets:b", {"label": "B", "background": "res://Textures/vr_splash.png"}),
		"assets/and its background")
	_ok(not api.register_menu_theme("t.assets:c", {"label": "C", "sounds": {"press": "res://Audio/cases/jewel_close_01.wav"}}),
		"assets/and its sounds")
	_ok(not _mod_api("t.assets2").register_menu_theme("t.assets2:d", {"label": "D",
		"fonts": {"title": "res://mods/t.assets2/f.ttf"}}), "assets/a font goes in a slot the menu has")
	_ok(not _mod_api("t.assets3").register_menu_theme("t.assets3:e", {"label": "E",
		"sounds": {"boom": "res://mods/t.assets3/b.wav"}}), "assets/and a sound on a moment the menu has")

	# The game's own files stand in for a mod's: the catalog takes any path.
	MenuThemeCatalog.register_mod_theme("t.assets:full", {"label": "Full",
		"fonts": {"heading": "res://fonts/Michroma-Regular.ttf", "icons": "res://fonts/RetroXR-Sockets.ttf",
			"body": "res://mods/t.assets/none.ttf"},
		"icons": {"spawn": "res://Textures/vr_splash.png"},
		"background": "res://Textures/vr_splash.png", "background_opacity": 0.5,
		"sounds": {"press": "res://Audio/cases/jewel_close_01.wav", "page": "res://Audio/cases/jewel_close_02.wav"},
	}, "t.assets")
	_ok(MenuTheme.use("t.assets:full"), "assets/a theme with files is used")
	var heading := MenuTheme.font("heading")
	_ok(heading != null, "assets/its heading font loads")
	var worn := MenuTheme.theme().get_font(&"font", &"HeaderLabel") as FontVariation
	_ok(worn != null and worn.base_font == heading, "assets/and is what a heading is drawn in")
	_ok(worn != null and not worn.fallbacks.is_empty(), "assets/with the game's glyphs still behind it")
	_ok(MenuTheme.font("body") == null, "assets/a font that is not there is gone without")
	_ok(MenuTheme.theme().default_font == null, "assets/and leaves the menu's text as it was")
	_ok(MenuIcons.symbols().fallbacks[0] == MenuTheme.font("icons"), "assets/its glyph font is tried before the game's")
	_ok(MenuTheme.background() != null and is_equal_approx(MenuTheme.background_opacity(), 0.5),
		"assets/its background loads, with its opacity")
	var with_art := MenuShell.page_icon("spawn", MenuIcons.PLUS, 30)
	var with_glyph := MenuShell.page_icon("net", MenuIcons.PLUS, 30)
	_ok(with_art is TextureRect, "assets/a page it has a picture for shows the picture")
	_ok(with_glyph is Label, "assets/and every other page its glyph")
	with_art.free()
	with_glyph.free()

	var holder := Control.new()
	_stage.add_child(holder)
	var shell := MenuShell.create()
	shell.build(holder, {"pages": SpawnMenu2D.PAGES, "banner": Control.new(), "content": Control.new(),
		"footer": Control.new(), "on_page": func(_id: String) -> void: pass, "on_close": func() -> void: pass})
	var back := holder.find_child("Background", true, false) as TextureRect
	_ok(back != null and back.texture == MenuTheme.background(), "assets/the frame draws the background behind the menu")
	_ok(back != null and back.get_index() == 0, "assets/under everything else")

	# ── sounds ──
	var early := Button.new()
	holder.add_child(early)
	var sounds := MenuSounds.create(holder, MenuThemeCatalog.row_of("t.assets:full"))
	_ok(sounds != null, "assets/a theme with sounds gets a player")
	holder.add_child(sounds)
	var wired_before := sounds.wired
	_ok(wired_before > 0 and early.has_meta(&"menu_sounds"), "assets/every button already in the menu is heard")
	early.pressed.emit()
	_eq(sounds.last_played, "press", "assets/a press plays the press sound")
	var late := Button.new()
	holder.add_child(late)
	_eq(sounds.wired, wired_before + 1, "assets/a button built later is heard too")
	holder.remove_child(late)
	holder.add_child(late)
	_eq(sounds.wired, wired_before + 1, "assets/and a recycled one only once")
	sounds.last_played = ""
	late.mouse_entered.emit()
	_eq(sounds.last_played, "", "assets/a moment the theme has no sound for is silent")
	sounds.play("page")
	_eq(sounds.last_played, "page", "assets/the menu plays the page sound by name")
	holder.queue_free()
	await get_tree().process_frame

	MenuTheme.use(MenuThemeTokens.DEFAULT_ID)
	_ok(MenuTheme.font("heading") == null and MenuTheme.background() == null, "assets/the default theme brings no files")
	_ok(MenuIcons.symbols().base_font == ThemeDB.fallback_font, "assets/and the icon font is the game's again")
	_ok(MenuSounds.create(_stage, MenuThemeCatalog.row_of(MenuThemeTokens.DEFAULT_ID)) == null,
		"assets/and no sounds: the game's own menu is silent")
	MenuThemeCatalog.clear_mods()


# ── rebuild/ — Apply Theme builds the menu again in place ─────────────────────

func _group_rebuild() -> void:
	# The pick is SAVED (it is the next launch's theme), so the player's file
	# is put back byte for byte, as is the choice in memory.
	var prefs_file: Variant = _snapshot_file(AppPrefs.PREFS_PATH)
	var theme_before := AppPrefs.menu_theme
	AppPrefs.menu_theme = ""
	MenuThemeCatalog.clear_mods()
	# The production controller and its real menu, as power_tests builds them;
	# "test" names no room, so it restores no slot.
	var scene_before := str(SceneManager.current_scene_id)
	SceneManager.current_scene_id = "test"
	var room := Node3D.new()
	add_child(room)
	var ctl := Node3D.new()
	ctl.name = "SpawnMenuController"
	ctl.set_script(load("res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"))
	var panel := (load("res://addons/godot-xr-tools/objects/viewport_2d_in_3d.tscn") as PackedScene) 		.instantiate() as XRToolsViewport2DIn3D
	panel.name = "SpawnMenuViewport"
	panel.scene = load("res://Scenes/UI/spawn_menu.tscn")
	ctl.add_child(panel)
	room.add_child(ctl)
	for i in 8:
		await get_tree().process_frame
	var first: SpawnMenu2D = ctl._get_menu()
	_ok(first != null and MenuTheme.active_id() == MenuThemeTokens.DEFAULT_ID, "rebuild/the menu comes up in the default theme")
	if first == null:
		room.queue_free()
		return

	# Picking is not applying.
	var options := first.options_view()
	var apply := options.find_child("ApplyTheme", true, false) as Button
	var drop := options.find_child("MenuThemePick", true, false) as VRDropdown
	_ok(apply != null and not apply.visible, "rebuild/Apply Theme is out of sight while the theme is the one worn")
	_ok(drop != null, "rebuild/the theme dropdown is on the General page")
	# The View sliders wait for their Apply button.
	var view_apply := options.find_child("ApplyView", true, false) as Button
	var ho := options._height_slider
	_ok(view_apply != null and view_apply.disabled, "view/Apply is idle while nothing is moved")
	if view_apply != null and ho != null:
		var before := AppPrefs.height_offset
		var want := before + 0.1 if before + 0.1 <= AppPrefs.HEIGHT_OFFSET_MAX else before - 0.1
		ho.value = want
		_ok(is_equal_approx(AppPrefs.height_offset, before) and not view_apply.disabled,
			"view/a moved Height Offset is not in effect until Apply")
		options._revert_view_rows()
		_ok(absf(ho.value - before) < 0.006 and view_apply.disabled, "view/reopening drops an unapplied move")
		ho.value = want
		view_apply.pressed.emit()
		_ok(absf(AppPrefs.height_offset - want) < 0.006 and view_apply.disabled, "view/Apply puts it in effect")
		ho.value = before
		view_apply.pressed.emit()
	# The servers share one chip, Connectors, over a page each (it was RomM beside
	# a Media page of Kavita and Komga, on a crowded row).
	var option_bars := options.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is ChipBar)
	var obar: ChipBar = option_bars[0] if not option_bars.is_empty() else null
	_ok(obar != null and obar._chips.has("Connectors") and not obar._chips.has("RomM")
		and not obar._chips.has("Media"), "rebuild/OPTIONS puts its servers under one Connectors chip",
		str(obar._chips.keys()) if obar != null else "no chip bar")
	if obar != null and obar._chips.has("Connectors"):
		(obar._chips["Connectors"] as Button).pressed.emit()
		_eq(_texts(obar._sub_row), ["RomM", "Kavita", "Komga", "Jellyfin", "Subsonic"], "rebuild/with RomM, Kavita, Komga, Jellyfin and Subsonic under it")
	if apply == null or drop == null:
		room.queue_free()
		return
	drop.item_selected.emit(MenuThemeTokens.CLASSIC_ID)
	_eq(AppPrefs.menu_theme, MenuThemeTokens.CLASSIC_ID, "rebuild/a pick is saved as the choice")
	_ok(apply.visible, "rebuild/and offers Apply Theme")
	await get_tree().process_frame
	_ok(ctl._get_menu() == first and MenuTheme.active_id() == MenuThemeTokens.DEFAULT_ID,
		"rebuild/but the menu is not rebuilt under the pointer")
	drop.item_selected.emit(MenuThemeTokens.DEFAULT_ID)
	_ok(not apply.visible, "rebuild/picking the worn theme again takes Apply away")
	drop.item_selected.emit(MenuThemeTokens.CLASSIC_ID)

	apply.pressed.emit()
	for i in 12:
		await get_tree().process_frame
	var second: SpawnMenu2D = ctl._get_menu()
	_ok(second != null and second != first, "rebuild/Apply builds a new menu on the same panel")
	_ok(not is_instance_valid(first), "rebuild/and the old one is gone")
	_eq(MenuTheme.active_id(), MenuThemeTokens.CLASSIC_ID, "rebuild/the new menu wears the theme that was picked")
	_ok(second != null and second._shell is MenuShell.Top, "rebuild/laid out as that theme lays it out")
	_ok(second != null and second.theme_apply_requested.get_connections().size() == 1
		and second.close_requested.get_connections().size() >= 1,
		"rebuild/and is wired to the controller as the first was, once")
	_eq(AppPrefs.mains_region_changed.get_connections().filter(
		func(c: Dictionary) -> bool: return (c["callable"] as Callable).get_object() == ctl).size(), 1,
		"rebuild/with nothing the controller hears connected twice")

	room.queue_free()
	await get_tree().process_frame
	SceneManager.current_scene_id = scene_before
	AppPrefs.menu_theme = theme_before
	MenuTheme.use(MenuThemeTokens.DEFAULT_ID)
	_restore_file(AppPrefs.PREFS_PATH, prefs_file)
