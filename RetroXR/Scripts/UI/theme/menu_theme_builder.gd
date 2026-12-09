## MenuThemeBuilder — one Godot Theme from a theme's tokens.
##
## The Theme carries what Godot can spread by itself: how a Button, a LineEdit,
## a slider, a separator and a tooltip are drawn, and the menu's TYPE VARIATIONS
## -- a control says what it IS (`theme_type_variation = &"Chip"`) and the theme
## says how that looks:
##
##   Button:         RailButton  Chip  Tile  TileAlt  RowButton
##                   PrimaryButton  DangerButton  InfoButton  QuietButton
##   PanelContainer: Card  Overlay  Plate  ArtFrame  Badge
##   Label:          HeaderLabel  SoftLabel  HintLabel  ValueLabel
##
## RailButton and Chip are toggle buttons: `button_pressed` is "this is the page
## showing", drawn in the accent.
##
## With the `native_controls` flag (RetroXR Classic) the base types are left as
## Godot draws them, which is what the menu looked like before it had themes;
## the variations are built either way.
class_name MenuThemeBuilder
extends RefCounted

const BUTTON_STATES := ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]


static func build(tokens: Dictionary) -> Theme:
	var c: Dictionary = tokens["colors"]
	var m: Dictionary = tokens["metrics"]
	var native := bool((tokens["flags"] as Dictionary).get("native_controls", false))
	var t := Theme.new()
	var radius: int = m["radius"]

	if not native:
		_button(t, &"Button", c["surface_raised"], c["tile_hover"], c["accent"], c["text"], radius, 12, 6)
		t.set_color(&"font_disabled_color", &"Button", c["muted"])
		t.set_color(&"font_color", &"Label", c["text"])
		_line_edit(t, c, radius)
		_slider(t, c, m)
		_separators(t, c)
		_progress(t, c, radius)
		_tooltip(t, c, radius)
		_tabs(t, c, radius)
		t.set_stylebox(&"panel", &"PanelContainer", _flat(c["surface"], radius))
		t.set_stylebox(&"panel", &"Panel", _flat(c["surface"], radius))
		t.set_color(&"font_color", &"CheckBox", c["text"])
		t.set_color(&"font_hover_color", &"CheckBox", c["text"])
		t.set_color(&"font_pressed_color", &"CheckBox", c["text"])

	# ── Button variations ────────────────────────────────────────────────────
	_variation(t, &"RailButton", &"Button")
	_button(t, &"RailButton", Color(0, 0, 0, 0), c["surface_raised"], c["accent"], c["text_soft"], radius, 4, 6)
	t.set_color(&"font_pressed_color", &"RailButton", c["accent_text"])
	t.set_color(&"font_hover_pressed_color", &"RailButton", c["accent_text"])
	t.set_color(&"icon_normal_color", &"RailButton", c["text_soft"])
	t.set_color(&"icon_hover_color", &"RailButton", c["text"])
	t.set_color(&"icon_pressed_color", &"RailButton", c["accent_text"])
	t.set_color(&"icon_hover_pressed_color", &"RailButton", c["accent_text"])

	_variation(t, &"Chip", &"Button")
	@warning_ignore("integer_division")
	var chip_radius: int = mini(radius * 3, int(m["chip_height"]) / 2)
	_button(t, &"Chip", c["surface"], c["surface_raised"], c["accent"], c["text_soft"], chip_radius, 16, 4)
	t.set_color(&"font_pressed_color", &"Chip", c["accent_text"])
	t.set_color(&"font_hover_pressed_color", &"Chip", c["accent_text"])
	t.set_font_size(&"font_size", &"Chip", m["chip_font"])

	_variation(t, &"Tile", &"Button")
	_button(t, &"Tile", c["tile"], c["tile_hover"], c["tile_hover"], c["text"], radius + 2, 8, 8)
	_variation(t, &"TileAlt", &"Button")
	_button(t, &"TileAlt", c["tile_alt"], c["tile_alt_hover"], c["tile_alt_hover"], c["text"], radius + 2, 8, 8)

	_variation(t, &"RowButton", &"Button")
	_button(t, &"RowButton", c["surface_alt"], c["tile_hover"], c["accent"], c["text"], radius, 14, 6)
	t.set_font_size(&"font_size", &"RowButton", m["row_font"])

	_variation(t, &"PrimaryButton", &"Button")
	_button(t, &"PrimaryButton", c["fill_positive"], (c["fill_positive"] as Color).lightened(0.15),
		(c["fill_positive"] as Color).darkened(0.15), c["text"], radius, 14, 6)
	_variation(t, &"DangerButton", &"Button")
	_button(t, &"DangerButton", c["fill_danger"], (c["fill_danger"] as Color).lightened(0.15),
		(c["fill_danger"] as Color).darkened(0.15), c["text"], radius, 14, 6)
	_variation(t, &"InfoButton", &"Button")
	_button(t, &"InfoButton", c["fill_info"], (c["fill_info"] as Color).lightened(0.15),
		(c["fill_info"] as Color).darkened(0.15), c["text"], radius, 14, 6)
	_variation(t, &"QuietButton", &"Button")
	_button(t, &"QuietButton", Color(0, 0, 0, 0), c["surface_raised"], c["accent"], c["text_soft"], radius, 8, 4)

	# ── Panels ───────────────────────────────────────────────────────────────
	_variation(t, &"Card", &"PanelContainer")
	var card := _flat(c["surface"], radius + 2)
	card.content_margin_left = float(m["gap"]) + 2.0
	card.content_margin_right = float(m["gap"]) + 2.0
	card.content_margin_top = float(m["gap"])
	card.content_margin_bottom = float(m["gap"])
	t.set_stylebox(&"panel", &"Card", card)
	_variation(t, &"Overlay", &"PanelContainer")
	t.set_stylebox(&"panel", &"Overlay", _flat(c["overlay"], m["radius_panel"]))
	_variation(t, &"Plate", &"PanelContainer")
	var plate := _flat(c["plate"], radius)
	plate.content_margin_left = 8
	plate.content_margin_right = 8
	plate.content_margin_top = 6
	plate.content_margin_bottom = 6
	t.set_stylebox(&"panel", &"Plate", plate)

	# A picture's frame before its picture arrives (a mod's tile), with no
	# padding: the picture fills it. And the pill laid over a picture's corner
	# that says where the thing stands ("Installed", "Update available").
	_variation(t, &"ArtFrame", &"PanelContainer")
	t.set_stylebox(&"panel", &"ArtFrame", _flat(c["surface"], radius))
	_variation(t, &"Badge", &"PanelContainer")
	t.set_stylebox(&"panel", &"Badge", _padded(c["overlay"], radius * 2, 9, 3))

	# A settings group (MenuSettingGrid): the panel, and a row in it. A row is
	# only padding, and a hairline over every row but the group's first.
	_variation(t, &"Group", &"PanelContainer")
	t.set_stylebox(&"panel", &"Group", _flat(c["surface"], radius + 2))
	for first: bool in [true, false]:
		var row := StyleBoxFlat.new()
		row.bg_color = Color(0, 0, 0, 0)
		row.content_margin_left = 14
		row.content_margin_right = 14
		row.content_margin_top = 5
		row.content_margin_bottom = 5
		if not first:
			row.border_width_top = 1
			row.border_color = c["separator"]
		var name: StringName = &"GroupRowFirst" if first else &"GroupRow"
		_variation(t, name, &"PanelContainer")
		t.set_stylebox(&"panel", name, row)

	# ── Labels ───────────────────────────────────────────────────────────────
	_label(t, &"GroupLabel", c["text_dim"], m["hint_font"])
	_label(t, &"HeaderLabel", c["text"], m["header_font"])
	_label(t, &"SoftLabel", c["text_soft"], m["value_font"])
	_label(t, &"HintLabel", c["text_dim"], m["hint_font"])
	_label(t, &"ValueLabel", c["text_soft"], m["value_font"])
	return t


static func _variation(t: Theme, variation: StringName, base: StringName) -> void:
	t.set_type_variation(variation, base)


static func _flat(color: Color, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	# Without it a rounded corner is a staircase at the panel's 2x scale.
	s.anti_aliasing = true
	return s


static func _padded(color: Color, radius: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var s := _flat(color, radius)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


## A button type: its fills at rest, aimed at and pressed (a toggle that is ON
## keeps the pressed fill), and one text color.
static func _button(t: Theme, type: StringName, normal: Color, hover: Color, pressed: Color,
		text: Color, radius: int, pad_x: int, pad_y: int) -> void:
	t.set_stylebox(&"normal", type, _padded(normal, radius, pad_x, pad_y))
	t.set_stylebox(&"hover", type, _padded(hover, radius, pad_x, pad_y))
	t.set_stylebox(&"pressed", type, _padded(pressed, radius, pad_x, pad_y))
	t.set_stylebox(&"hover_pressed", type, _padded(pressed.lightened(0.08), radius, pad_x, pad_y))
	var off := normal
	off.a *= 0.5
	t.set_stylebox(&"disabled", type, _padded(off, radius, pad_x, pad_y))
	# No focus ring: the menu is worked by a laser, and the ring stays on the
	# last thing pressed, which reads as a second selection.
	t.set_stylebox(&"focus", type, StyleBoxEmpty.new())
	for state: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_hover_pressed_color", "font_focus_color"]:
		t.set_color(state, type, text)


static func _label(t: Theme, variation: StringName, color: Color, size: int) -> void:
	_variation(t, variation, &"Label")
	t.set_color(&"font_color", variation, color)
	t.set_font_size(&"font_size", variation, size)


static func _line_edit(t: Theme, c: Dictionary, radius: int) -> void:
	var normal := _padded(c["field"], radius, 12, 6)
	t.set_stylebox(&"normal", &"LineEdit", normal)
	var focus := _padded(c["field"], radius, 12, 6)
	focus.set_border_width_all(2)
	focus.border_color = c["accent_hover"]
	t.set_stylebox(&"focus", &"LineEdit", focus)
	t.set_stylebox(&"read_only", &"LineEdit", _padded((c["field"] as Color).darkened(0.2), radius, 12, 6))
	t.set_color(&"font_color", &"LineEdit", c["text"])
	t.set_color(&"font_placeholder_color", &"LineEdit", c["text_dim"])
	t.set_color(&"caret_color", &"LineEdit", c["text"])
	t.set_color(&"selection_color", &"LineEdit", c["accent"])


## A slider a laser can follow: a thick track, the traveled part in the accent,
## and a round grabber drawn here (the theme's own is a 16 px dot).
static func _slider(t: Theme, c: Dictionary, m: Dictionary) -> void:
	var half: float = float(m["slider_track"]) * 0.5
	@warning_ignore("integer_division")
	var radius: int = int(m["slider_track"]) / 2
	var track := _flat(c["progress_track"], radius)
	track.content_margin_top = half
	track.content_margin_bottom = half
	t.set_stylebox(&"slider", &"HSlider", track)
	var area := _flat(c["switch_on"], radius)
	area.content_margin_top = half
	area.content_margin_bottom = half
	t.set_stylebox(&"grabber_area", &"HSlider", area)
	t.set_stylebox(&"grabber_area_highlight", &"HSlider", area)
	var px: int = m["slider_knob"]
	t.set_icon(&"grabber", &"HSlider", _disc(px, c["switch_knob"], c["switch_knob_border"]))
	t.set_icon(&"grabber_highlight", &"HSlider", _disc(px, Color.WHITE, c["switch_on"]))
	t.set_icon(&"grabber_disabled", &"HSlider", _disc(px, c["muted"], c["switch_knob_border"]))


## A filled, ringed disc `px` across, antialiased by distance.
static func _disc(px: int, fill: Color, ring: Color) -> ImageTexture:
	var img := Image.create_empty(px, px, false, Image.FORMAT_RGBA8)
	var mid := (px - 1) * 0.5
	var outer := px * 0.5 - 0.5
	var inner := outer - 2.0
	for y in px:
		for x in px:
			var d := Vector2(x - mid, y - mid).length()
			var col := fill.lerp(ring, clampf(d - inner + 0.5, 0.0, 1.0))
			col.a *= clampf(outer - d + 0.5, 0.0, 1.0)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func _separators(t: Theme, c: Dictionary) -> void:
	var h := StyleBoxLine.new()
	h.color = c["separator"]
	h.thickness = 1
	t.set_stylebox(&"separator", &"HSeparator", h)
	var v := StyleBoxLine.new()
	v.color = c["separator"]
	v.thickness = 1
	v.vertical = true
	t.set_stylebox(&"separator", &"VSeparator", v)


static func _progress(t: Theme, c: Dictionary, radius: int) -> void:
	t.set_stylebox(&"background", &"ProgressBar", _flat(c["progress_track"], radius))
	t.set_stylebox(&"fill", &"ProgressBar", _flat(c["progress_fill"], radius))
	t.set_color(&"font_color", &"ProgressBar", c["text"])


## A TabContainer's own bar: the selected tab an accent pill, the others quiet chips,
## no frame round the page. The menu's pages hide this bar (TabStrip), so it is what
## an OBJECT's menu shows (a console's Controls / Options / System): without it, Godot's
## square default tabs stood in a panel that was otherwise the menu's.
static func _tabs(t: Theme, c: Dictionary, radius: int) -> void:
	for type: StringName in [&"TabContainer", &"TabBar"]:
		t.set_stylebox(&"tab_selected", type, _padded(c["accent"], radius, 14, 6))
		t.set_stylebox(&"tab_hovered", type, _padded(c["tile_hover"], radius, 14, 6))
		t.set_stylebox(&"tab_unselected", type, _padded(c["surface_alt"], radius, 14, 6))
		t.set_stylebox(&"tab_disabled", type, _padded(c["surface"], radius, 14, 6))
		t.set_stylebox(&"tab_focus", type, StyleBoxEmpty.new())
		t.set_color(&"font_selected_color", type, c["accent_text"])
		t.set_color(&"font_hovered_color", type, c["text"])
		t.set_color(&"font_unselected_color", type, c["text_soft"])
		t.set_color(&"font_disabled_color", type, c["muted"])
		t.set_constant(&"h_separation", type, 8)
		t.set_constant(&"tab_separation", type, 6)
	var page := StyleBoxEmpty.new()
	page.content_margin_top = 10
	t.set_stylebox(&"panel", &"TabContainer", page)
	t.set_stylebox(&"tabbar_background", &"TabContainer", StyleBoxEmpty.new())


static func _tooltip(t: Theme, c: Dictionary, radius: int) -> void:
	var s := _padded(c["overlay"], radius, 10, 6)
	s.set_border_width_all(1)
	s.border_color = c["separator"]
	t.set_stylebox(&"panel", &"TooltipPanel", s)
	t.set_color(&"font_color", &"TooltipLabel", c["text"])
