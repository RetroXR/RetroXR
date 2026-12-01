## MenuShell — the frame round the spawn menu's pages: where the page list, the
## close button, the update banner and the page itself go.
##
## SpawnMenu2D owns the pages and everything they do. A shell only ARRANGES
## them, which is what lets a theme pick a layout (and, later, a mod bring its
## own) without touching what a page does:
##
##   var shell := MenuShell.create()
##   shell.build(menu, ctx)        # once
##   shell.set_active("options")   # whenever the page showing changes
##
## `ctx` is what the menu hands over:
##   pages    Array of {id, label, short, icon, group} in menu order
##   banner   Control   the update bar; hidden unless there is one to show
##   content  Control   the page area; takes all the room left
##   footer   Control   under the page (a settings page's description bar); the
##                      menu shows and hides it
##   on_page  Callable(id: String)   show that page
##   on_close Callable()             dismiss the menu
##
## A theme mod may bring a third (ModApi.register_menu_theme, `shell`): a script
## that extends MenuShell and overrides build() and set_active(), filling
## `_buttons` so button_of() answers. It must put `content` in the tree and call
## `on_page` and `on_close`; everything else about the frame is its own.
##
## Two ship: Rail (an icon rail down the left, the default) and Top (the title
## row and the row of page buttons the menu had before, for RetroXR Classic).
class_name MenuShell
extends RefCounted

## page id -> its button, for set_active and for anything that must find one.
var _buttons: Dictionary = {}


static func create() -> MenuShell:
	# A theme may bring its own: a script that extends MenuShell. One that will
	# not load, or is something else, is passed over for the built-in frame.
	var own := MenuThemeCatalog.shell_of(MenuTheme.active_id())
	if not own.is_empty():
		var script := load(own) as GDScript if ResourceLoader.exists(own) else null
		var made: Variant = script.new() if script != null and script.can_instantiate() else null
		if made is MenuShell:
			print("[MenuTheme] %s lays the menu out with %s" % [MenuTheme.active_id(), own])
			return made
		push_warning("[MenuTheme] %s: shell %s is not a script that extends MenuShell; using the built-in frame"
			% [MenuTheme.active_id(), own])
	if MenuTheme.flag(&"top_nav"):
		return Top.new()
	return Rail.new()


func build(_menu: Control, _ctx: Dictionary) -> void:
	pass


func set_active(_page_id: String) -> void:
	pass


## The button that shows a page, or null.
func button_of(page_id: String) -> BaseButton:
	return _buttons.get(page_id) as BaseButton


## The panel every shell stands on: the menu's background, full rect.
static func _backdrop(menu: Control) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Solid, whatever the theme's bg says: the tiles' things and their boxes stand
	# BEHIND the panel (MenuTileStage), seen only through each tile's hole, and a
	# tile cut by the list's edge keeps its thing. Through a backdrop at 0.97 the
	# boxes of a cut row showed faintly above the list, behind the page's header.
	var solid := MenuStyle.COLOR_BG
	solid.a = 1.0
	panel.add_theme_stylebox_override("panel",
		MenuStyle.rounded(solid, MenuTheme.metric(&"radius_panel")))
	menu.add_child(panel)
	# A theme's picture, behind everything and cut to the panel's round corners.
	var picture := MenuTheme.background()
	if picture != null:
		panel.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		var back := TextureRect.new()
		back.name = "Background"
		back.texture = picture
		back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.modulate.a = MenuTheme.background_opacity()
		panel.add_child(back)
	return panel


## What a page's button shows: the theme's picture for it where it has one
## (tinted as a glyph is, by `modulate`), else its glyph from the icon font.
## Returns the Control; a shell recolors it with tint_page_icon.
static func page_icon(page_id: String, glyph: int, px: int) -> Control:
	var picture := MenuTheme.page_icon(page_id)
	if picture != null:
		var art := TextureRect.new()
		art.texture = picture
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.custom_minimum_size = Vector2(px, px)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return art
	var icon := Label.new()
	icon.text = String.chr(glyph)
	icon.add_theme_font_override("font", MenuIcons.symbols())
	icon.add_theme_font_size_override("font_size", px)
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.clip_text = true
	return icon


static func tint_page_icon(icon: Control, tint: Color) -> void:
	if icon is Label:
		icon.add_theme_color_override("font_color", tint)
	else:
		icon.modulate = tint


## What the Activity page's button says of the record (ActivityLog.summary()):
## how much is running, how far, and failures nobody has looked at. A shell with
## nowhere to say it says nothing.
func set_activity(_summary: Dictionary) -> void:
	pass


# ── Rail ──────────────────────────────────────────────────────────────────────

## An icon rail down the left edge: one button a page, its glyph over its name,
## grouped by what the player is doing. It costs the page 84 px of width and
## gives back the title row, both rules and the button row: about 150 px of
## height, on a panel that is wider than it is tall.
class Rail extends MenuShell:
	const BUTTON_HEIGHT := 70
	const GLYPH_PT := 30
	const NAME_PT := 15
	const GROUP_GAP := 14
	## The least a button may be squeezed to, its name dropped: a laser's target.
	const BUTTON_MIN := 40
	## The panel width under which the rail shows glyphs alone, and its width then.
	const NAMES_MIN_WIDTH := 900.0
	const GLYPH_RAIL_WIDTH := 60
	const BUTTON_GAP := 4

	## The gaps between groups, closed up when the panel is short.
	var _gaps: Array[Control] = []
	var _rail: Control = null

	## page id -> [glyph Label, name Label], recolored as the page changes.
	var _faces: Dictionary = {}

	func build(menu: Control, ctx: Dictionary) -> void:
		var pad := MenuTheme.metric(&"pad")
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		MenuShell._backdrop(menu).add_child(row)

		var rail := PanelContainer.new()
		rail.custom_minimum_size = Vector2(MenuTheme.metric(&"rail_width"), 0)
		var rail_box := StyleBoxFlat.new()
		rail_box.bg_color = MenuTheme.color(&"surface")
		rail_box.corner_radius_top_left = MenuTheme.metric(&"radius_panel")
		rail_box.corner_radius_bottom_left = MenuTheme.metric(&"radius_panel")
		rail_box.set_content_margin_all(6)
		rail.add_theme_stylebox_override("panel", rail_box)
		row.add_child(rail)

		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", BUTTON_GAP)
		rail.add_child(column)
		_rail = rail
		# The rail's buttons must never be taller than the panel: it is read from
		# the MENU's height, which nothing in the rail can stretch.
		# Read when it runs, not when it is queued: on a panel that is its full
		# size before the menu is built there is no later `resized`, and the size
		# captured here was the menu's before its first layout.
		var fit := func() -> void:
			if is_instance_valid(menu):
				_fit(menu.size)
		menu.resized.connect(fit)
		fit.call_deferred()

		var last_group := ""
		var footed := false
		for page: Dictionary in ctx["pages"]:
			var group := str(page.get("group", ""))
			if bool(page.get("foot", str(page["id"]) == "about")) and not footed:
				# Activity and About stand apart at the foot of the rail.
				footed = true
				var push := Control.new()
				push.size_flags_vertical = Control.SIZE_EXPAND_FILL
				column.add_child(push)
			elif not last_group.is_empty() and group != last_group:
				var gap := MenuStyle.spacer(GROUP_GAP)
				_gaps.append(gap)
				column.add_child(gap)
			last_group = group
			column.add_child(_page_button(page, ctx["on_page"]))

		if ctx.get("web_server") != null:
			var files := _face_button(MenuIcons.FILE_SERVER, "File server", "file_server")
			files.toggle_mode = true
			column.add_child(files)
			var running_style := files.get_theme_stylebox("pressed").duplicate() as StyleBoxFlat
			running_style.bg_color = Color("#5EEAD4")
			files.add_theme_stylebox_override("pressed", running_style)
			files.add_theme_stylebox_override("hover_pressed", running_style)
			var setup: Callable = ctx["setup_server_button"]
			setup.call(files)
			var paint_server := func(on: bool) -> void:
				var tint := Color("#102A28") if on else MenuTheme.color(&"text_soft")
				for face: Control in _faces[files]:
					MenuShell.tint_page_icon(face, tint)
			(ctx["web_server"] as WebFileServer).running_changed.connect(paint_server)
			paint_server.call(files.button_pressed)

		var close := _face_button(MenuIcons.CLOSE, "Close")
		close.tooltip_text = "Close the menu"
		var on_close: Callable = ctx["on_close"]
		close.pressed.connect(func() -> void: on_close.call())
		column.add_child(close)
		_buttons["close"] = close

		var margin := MarginContainer.new()
		margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for side in ["margin_top", "margin_bottom", "margin_left", "margin_right"]:
			margin.add_theme_constant_override(side, pad)
		row.add_child(margin)
		var body := VBoxContainer.new()
		body.add_theme_constant_override("separation", MenuTheme.metric(&"gap"))
		margin.add_child(body)
		body.add_child(ctx["banner"])
		var content: Control = ctx["content"]
		content.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body.add_child(content)
		body.add_child(ctx["footer"])
		if ctx.get("status") != null:
			body.add_child(ctx["status"])

	## Make the buttons fit `height`. The panel can be dragged down to 550 px
	## tall and ten full buttons want 780: first the gaps between groups close,
	## then the names go and the buttons shrink to their glyphs.
	func _fit(panel: Vector2) -> void:
		var height := panel.y
		if _rail == null or not is_instance_valid(_rail) or height <= 0.0:
			return
		var count := _faces.size()
		var room := height - 12.0 - BUTTON_GAP * (count - 1)
		var gaps := float(_gaps.size()) * (GROUP_GAP + BUTTON_GAP)
		var roomy := room - gaps >= count * BUTTON_HEIGHT
		# A narrow panel needs the width more than the names: the rail goes to
		# its glyphs there too, and gives the page 24 px back.
		var named := room >= count * (BUTTON_MIN + 14.0) and panel.x >= NAMES_MIN_WIDTH
		_rail.custom_minimum_size.x = MenuTheme.metric(&"rail_width") if named else GLYPH_RAIL_WIDTH
		var each := BUTTON_HEIGHT
		if not roomy:
			each = clampi(int(floor(room / count)), BUTTON_MIN, BUTTON_HEIGHT)
		for gap: Control in _gaps:
			gap.visible = roomy
		for btn: Button in _faces:
			btn.custom_minimum_size.y = each
			((_faces[btn] as Array)[1] as Label).visible = named
			# With no name under it the tooltip has to say what the button is.
			if not named and btn.tooltip_text.is_empty():
				btn.tooltip_text = ((_faces[btn] as Array)[1] as Label).text

	func _page_button(page: Dictionary, on_page: Callable) -> Button:
		var id := str(page["id"])
		var btn := _face_button(int(page["icon"]), str(page.get("short", page["label"])), id)
		btn.toggle_mode = true
		btn.tooltip_text = str(page.get("hint", ""))
		# Release mode (the default) and a toggle the shell sets itself: a click in
		# a Viewport2Din3D can arrive as two presses, and a self-toggling button
		# would land back off. `toggled` is ignored; the page says which is on.
		btn.pressed.connect(func() -> void: on_page.call(id))
		_buttons[id] = btn
		if id == "activity":
			_wear_activity(btn)
		return btn

	## The Activity button's ring (round its glyph) and its count (at its corner).
	var _ring: ProgressRing = null
	var _badge: Label = null

	func _wear_activity(btn: Button) -> void:
		var icon := (_faces[btn] as Array)[0] as Control
		_ring = ProgressRing.new()
		_ring.name = "Ring"
		# The BUTTON's child, laid over the glyph: the glyph's label clips what
		# it draws, and a ring hung on it was cut off along its top and bottom.
		# It is as tall as the glyph's row, and the glyph is drawn smaller inside
		# it while it shows (set_activity): a ring round the full-size glyph
		# reached past the button's edge and over its name.
		_ring.grow = 0.0
		_ring.thickness = RING_THICK
		btn.add_child(_ring)
		_tint_ring(false)
		# The row keeps the full-size glyph's height while the glyph is small:
		# the ring is as big as the row, and the name under it does not move.
		icon.custom_minimum_size.y = ceilf(MenuIcons.symbols().get_height(GLYPH_PT)) if icon is Label else float(GLYPH_PT)
		icon.item_rect_changed.connect(_fit_ring.bind(icon))
		_badge = Label.new()
		_badge.name = "Badge"
		_badge.add_theme_font_size_override("font_size", 13)
		# Dark figures on a bright plate: read on the button lit and unlit.
		_badge.add_theme_color_override("font_color", Color(MenuTheme.color(&"bg"), 1.0))
		_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_badge.anchor_left = 1.0
		_badge.anchor_right = 1.0
		_badge.offset_left = -23
		_badge.offset_right = -1
		_badge.offset_top = 1
		_badge.offset_bottom = 19
		_badge.visible = false
		btn.add_child(_badge)

	## The ring on the button lit (its page open) is the glyph's own color: the
	## theme's progress color is the accent's kin, and was an arc of blue on blue.
	func _tint_ring(lit: bool) -> void:
		if _ring == null or not is_instance_valid(_ring):
			return
		var ink := MenuTheme.color(&"accent_text")
		_ring.fill = ink if lit else MenuTheme.color(&"progress_fill")
		_ring.track = Color(ink, 0.28) if lit else MenuTheme.color(&"progress_track")
		_ring.queue_redraw()

	## The ring's thickness, and how much smaller the glyph is drawn inside it.
	const RING_THICK := 2.5
	const GLYPH_IN_RING := 0.6

	## The ring over the glyph's row: a square on its middle, as tall as the row
	## less the stroke, so nothing of it is outside the row.
	func _fit_ring(icon: Control) -> void:
		if _ring == null or not is_instance_valid(_ring) or not is_instance_valid(icon):
			return
		var btn := _ring.get_parent() as Control
		var middle := btn.get_global_transform().affine_inverse() * icon.get_global_transform() * (icon.size * 0.5)
		var side := minf(icon.size.y, GLYPH_PT + 8.0) - RING_THICK
		_ring.position = middle - Vector2(side, side) * 0.5
		_ring.size = Vector2(side, side)

	func set_activity(summary: Dictionary) -> void:
		if _ring == null or not is_instance_valid(_ring):
			return
		var live := int(summary.get("live", 0))
		var unseen := int(summary.get("unseen", 0))
		_ring.show_progress(float(summary.get("progress", -1.0)), live > 0)
		var btn := _buttons.get("activity") as Button
		# The glyph steps inside the ring while there is one.
		var icon := (_faces[btn] as Array)[0] as Control if btn != null else null
		if icon is Label:
			icon.add_theme_font_size_override("font_size", int(GLYPH_PT * (GLYPH_IN_RING if live > 0 else 1.0)))
		elif icon != null:
			icon.pivot_offset = icon.size * 0.5
			icon.scale = Vector2.ONE * (GLYPH_IN_RING if live > 0 else 1.0)
		_badge.visible = live > 0 or unseen > 0
		# A failure nobody has looked at is what the count says first, in red.
		# Never the accent: the button it sits on is the accent while its page
		# is open, and the count was a figure on nothing.
		_badge.text = str(unseen if unseen > 0 else live)
		var plate := MenuStyle.rounded(MenuTheme.color(&"bad") if unseen > 0 else MenuTheme.color(&"busy"), 9)
		_badge.add_theme_stylebox_override("normal", plate)
		if btn != null:
			btn.tooltip_text = "%d failed. " % unseen if unseen > 0 else ""
			btn.tooltip_text += "%d running in the background" % live if live > 0 \
				else "Downloads, syncs and scraping: what is running, what finished and what failed"

	## A rail button: a glyph over a short name. The two are Labels of the
	## button's own, so each can be sized apart; neither takes the pointer.
	func _face_button(glyph: int, caption: String, page_id := "close") -> Button:
		var btn := Button.new()
		btn.theme_type_variation = &"RailButton"
		btn.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
		btn.focus_mode = Control.FOCUS_NONE
		var box := VBoxContainer.new()
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", 0)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(box)
		var icon := MenuShell.page_icon(page_id, glyph, GLYPH_PT)
		box.add_child(icon)
		var name_lbl := Label.new()
		name_lbl.text = caption
		name_lbl.add_theme_font_size_override("font_size", NAME_PT)
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Clipped, which also tells MenuWrap to leave it: a one-word caption in a
		# 72 px button must not break mid-word.
		name_lbl.clip_text = true
		box.add_child(name_lbl)
		_faces[btn] = [icon, name_lbl]
		_paint(btn, false)
		return btn

	func _paint(btn: Button, active: bool) -> void:
		var tint := MenuTheme.color(&"accent_text") if active else MenuTheme.color(&"text_soft")
		for face: Control in _faces.get(btn, []):
			MenuShell.tint_page_icon(face, tint)

	func set_active(page_id: String) -> void:
		for id: String in _buttons:
			var btn := _buttons[id] as Button
			if not btn.toggle_mode:
				continue
			btn.set_pressed_no_signal(id == page_id)
			_paint(btn, id == page_id)
		_tint_ring(page_id == "activity")


# ── Top ───────────────────────────────────────────────────────────────────────

## The menu as it was before it had themes: a title row with the close button,
## a rule, the update bar, one row of page buttons in their groups, a rule, the page.
class Top extends MenuShell:
	func build(menu: Control, ctx: Dictionary) -> void:
		var margin := MarginContainer.new()
		for side in ["margin_top", "margin_bottom", "margin_left", "margin_right"]:
			margin.add_theme_constant_override(side, MenuTheme.metric(&"pad"))
		MenuShell._backdrop(menu).add_child(margin)

		var root_vbox := VBoxContainer.new()
		root_vbox.add_theme_constant_override("separation", MenuTheme.metric(&"gap"))
		margin.add_child(root_vbox)

		var on_close: Callable = ctx["on_close"]
		_buttons["close"] = MenuStyle.close_button(
			MenuStyle.title_row(root_vbox, "RETROXR MENU", MenuTheme.metric(&"title_font")),
			on_close, true, 0.0, 24)
		root_vbox.add_child(HSeparator.new())
		root_vbox.add_child(ctx["banner"])

		var nav_bar := HBoxContainer.new()
		nav_bar.add_theme_constant_override("separation", 6)
		root_vbox.add_child(nav_bar)
		var on_page: Callable = ctx["on_page"]
		var last_group := ""
		for page: Dictionary in ctx["pages"]:
			var id := str(page["id"])
			var group := str(page.get("group", ""))
			# Grouped by what the player is doing: a rule before each later group.
			if not last_group.is_empty() and group != last_group:
				var sep := VSeparator.new()
				sep.add_theme_constant_override("separation", 4)
				nav_bar.add_child(sep)
			last_group = group
			var btn := Button.new()
			btn.text = str(page["label"])
			btn.add_theme_font_size_override("font_size", MenuTheme.metric(&"nav_font"))
			btn.custom_minimum_size = Vector2(0, MenuTheme.metric(&"nav_height"))
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.pressed.connect(func() -> void: on_page.call(id))
			nav_bar.add_child(btn)
			_buttons[id] = btn

		root_vbox.add_child(HSeparator.new())
		var content: Control = ctx["content"]
		content.size_flags_vertical = Control.SIZE_EXPAND_FILL
		root_vbox.add_child(content)
		root_vbox.add_child(ctx["footer"])
		if ctx.get("status") != null:
			root_vbox.add_child(ctx["status"])

	## The tab says the count beside its name: "ACTIVITY (3)", or "(! 1)" for a
	## failure nobody has looked at.
	func set_activity(summary: Dictionary) -> void:
		var btn := _buttons.get("activity") as Button
		if btn == null:
			return
		var live := int(summary.get("live", 0))
		var unseen := int(summary.get("unseen", 0))
		btn.text = "ACTIVITY" + (" (! %d)" % unseen if unseen > 0 else (" (%d)" % live if live > 0 else ""))

	func set_active(page_id: String) -> void:
		for id: String in _buttons:
			if id == "close":
				continue
			var btn := _buttons[id] as Button
			var s := MenuStyle.rounded(
				MenuStyle.COLOR_NAV_ACTIVE if id == page_id else MenuStyle.COLOR_NAV_INACTIVE,
				MenuTheme.metric(&"radius"))
			# The longest labels (CONTROLS, GRAPHICS) fill the row's share, and with
			# no margin their letters ran into the button's edge.
			s.content_margin_left = 4
			s.content_margin_right = 4
			for state in ["normal", "hover", "pressed"]:
				btn.add_theme_stylebox_override(state, s)
