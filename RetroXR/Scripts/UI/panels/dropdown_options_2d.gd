## Option list rendered inside a DropdownPanel's viewport.
##
## Buttons stay on ACTION_MODE_BUTTON_RELEASE and swallow a second activation
## in the same frame, for the same reason VRDropdown does: xr-tools delivers
## both a touch and a mouse press for every VR click.
class_name DropdownOptions2D
extends Control

signal option_chosen(id: Variant)

static var COLOR_BG: Color:
	get: return MenuTheme.color(&"popout")
static var COLOR_TITLE: Color:
	get: return MenuStyle.COLOR_TITLE

const ROW_H := 56
const PAD := 10

## A row's height. A dropdown's list keeps ROW_H; a card of ACTIONS (a game's
## menu) asks for taller rows, because each is a thing to press, not to read.
var row_height: int = ROW_H
## The viewport's pixels to one logical pixel of this card (set_density): 1 draws
## it as laid out; 2 lays it out at half the viewport and draws it doubled, as the
## spawn menu is, so a list reads at the size of the toggle that opened it.
var density := 1.0
## A dropdown's LIST: its rows are the theme's RowButton and the current one is
## held down in the accent, as a chosen tab is. A card of actions leaves this off
## and keeps the buttons it had.
var list_rows := false
var _panel: PanelContainer = null

var _list: GridContainer = null
var _scroll: ScrollContainer = null
var _title_marquee: HoverMarquee = null
## What the card is about (a game's name), over the list. Hidden on a dropdown.
var _title: Label = null
const TITLE_PX := 60
var _last_activate_frame := -1


func _ready() -> void:
	_build()


## Builds the panel once, from _ready or from the first set_options, whichever
## comes first. set_options used to `await ready` when called before the node was
## in the tree, which made it a coroutine only sometimes, and no caller awaits it.
## Building on demand keeps it synchronous on every path.
func _build() -> void:
	if _list != null:
		return
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	# The card is the root of its own viewport, so the menu's Theme does not
	# reach it by itself.
	theme = MenuTheme.theme()
	_panel = panel
	_dress_panel()
	add_child(panel)

	var margin := MarginContainer.new()
	for side in ["margin_top", "margin_bottom", "margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, PAD)
	panel.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	margin.add_child(column)
	_title = Label.new()
	_title.custom_minimum_size = Vector2(0, TITLE_PX - 6)
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.clip_text = true
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.add_theme_color_override("font_color", COLOR_TITLE)
	_title.visible = false
	column.add_child(_title)
	# A name too long for the card slides past for as long as the card is up: the card
	# is only there while its game is being dealt with.
	_title_marquee = HoverMarquee.attach(_title)
	_title_marquee.always = true

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	MenuStyle.fat_vscroll_bar(scroll, 24, 40)
	column.add_child(scroll)
	_scroll = scroll

	_list = GridContainer.new()
	_list.columns = 1
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("h_separation", 4)
	_list.add_theme_constant_override("v_separation", 4)
	scroll.add_child(_list)


## The card's own edge and corners, from the theme: the theme's corner, and an
## edge of about three viewport pixels however the card is scaled (two logical
## pixels on a card drawn doubled, where three would be six on the panel).
func _dress_panel() -> void:
	if _panel == null:
		return
	var sb := MenuStyle.rounded(COLOR_BG, MenuTheme.metric(&"radius"))
	sb.border_color = MenuTheme.color(&"popout_border")
	sb.set_border_width_all(edge())
	_panel.add_theme_stylebox_override("panel", sb)


## The edge's width in this card's own (logical) pixels.
func edge() -> int:
	return maxi(1, int(round(3.0 / maxf(density, 0.01))))


## Draw the card at `d` viewport pixels to one of its own: laid out in a `1 / d`
## part of the viewport and scaled up to fill it (the spawn menu's own arrangement,
## SpawnMenu2D.ui_scale), so the theme's sizes mean on the card what they mean on
## the panel behind it.
func set_density(d: float) -> void:
	d = maxf(d, 0.01)
	if is_equal_approx(d, density):
		return
	density = d
	scale = Vector2(d, d)
	anchor_right = 1.0 / d
	anchor_bottom = 1.0 / d
	MenuStyle.fine_text(self, d)
	_dress_panel()


## The font an option is drawn in: its own, a Font in the icon's place (a list of fonts, each name in itself), else `font`.
static func font_for(entry: Array, font: Font) -> Font:
	return entry[2] if entry.size() > 2 and entry[2] is Font else font


## That font as a row of a list is written in it, tick and all.
static func row_font(entry: Array, font: Font, font_size: int) -> Font:
	var own := font_for(entry, null)
	return MenuIcons.with_symbols(font) if own == null else MenuIcons.with_symbols_at(own, font_size)


## options: Array of [display_name: String, id: Variant, (Texture2D or Font), (variation)].
## The fourth element is a Button theme variation (&"DangerButton"), for a card
## whose rows are actions.
func set_options(options: Array, current_id: Variant, font: Font = null,
				 font_size: int = 22, columns: int = 1, disabled: Array = []) -> void:
	_build()
	_list.columns = maxi(1, columns)
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()

	for entry: Array in options:
		var btn := Button.new()
		btn.text = ("%s " % String.chr(MenuIcons.CHECK)
			if _same(entry[1], current_id) else "   ") + str(entry[0])
		btn.custom_minimum_size = Vector2(0, row_height)
		if entry.size() > 3 and entry[3] is StringName and entry[3] != &"":
			btn.theme_type_variation = entry[3]
		elif list_rows:
			# A list's rows are the menu's rows, and the one chosen is held down
			# in the accent (the variation's own pressed look and text colors).
			btn.theme_type_variation = &"RowButton"
			btn.toggle_mode = true
			btn.button_pressed = _same(entry[1], current_id)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", font_size)
		if not list_rows:
			btn.add_theme_color_override("font_color", COLOR_TITLE)
		# The tick is a Nerd Font glyph. The caller's font is the panel's, and it
		# cannot draw one, so it goes in with the glyph table behind it.
		btn.add_theme_font_override("font", row_font(entry, font, font_size))
		if entry.size() > 2 and entry[2] is Texture2D:
			btn.icon = entry[2]
			btn.add_theme_constant_override("icon_max_width", 32)
		if disabled.has(entry[1]):
			btn.disabled = true
			btn.modulate.a = 0.4
		var captured: Variant = entry[1]
		btn.pressed.connect(func() -> void: _choose(captured))
		_list.add_child(btn)


## Show the list from its first row.
func to_top() -> void:
	if _scroll != null:
		_scroll.scroll_vertical = 0


## Head the card with `text` (a game's name), or with nothing for "".
func set_title(text: String, font_size: int = 34) -> void:
	_build()
	_title.text = text
	_title.add_theme_font_size_override("font_size", font_size)
	_title.visible = not text.is_empty()
	if _title_marquee != null:
		_title_marquee.refresh()


## Pixel size this list wants, so the panel can size itself to fit. A grid
## dropdown (render scale, MSAA) must keep its columns or it becomes a very
## long single column.
static func wanted_size(option_count: int, columns: int, col_px: float = 300.0,
		row_px: int = ROW_H, edge_px: int = 0) -> Vector2:
	var cols := maxi(1, columns)
	var rows := int(ceil(float(option_count) / float(cols)))
	# `edge_px`: the card's border, which is room its list does not have. Left out, a list
	# was a few pixels short of its rows and grew a scroll bar it had no use for.
	return Vector2((PAD + edge_px) * 2 + cols * col_px, (PAD + edge_px) * 2 + rows * (row_px + 4))


## How wide one column must be for its widest option, as set_options draws it:
## the tick's room and the label in `font` at `font_size`, an icon, the button's
## own margins, and the scroll bar beside the list. Never under `at_least`. The
## list used to be the toggle's width whatever it held, and a long option such as
## "Australia / New Zealand (Type I)" ran off its right edge.
static func column_px(options: Array, font: Font, font_size: int = 22, at_least: float = 300.0,
		scroll_bar: bool = true) -> float:
	var widest := 0.0
	for entry: Array in options:
		var f := row_font(entry, font, font_size)
		var text := "%s %s" % [String.chr(MenuIcons.CHECK), str(entry[0])]
		var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		if entry.size() > 2 and entry[2] is Texture2D:
			w += 32 + 4
		widest = maxf(widest, w)
	# The button's style margins, and the fat scroll bar (MenuStyle.fat_vscroll_bar, 24) where
	# the list will have one: a list that shows every row keeps no room for a bar it never draws.
	return maxf(at_least, widest + 2 * 14 + (24 if scroll_bar else 0) + 8)


func _choose(id: Variant) -> void:
	var frame := Engine.get_process_frames()
	if frame == _last_activate_frame:
		return
	_last_activate_frame = frame
	option_chosen.emit(id)


static func _same(a: Variant, b: Variant) -> bool:
	return typeof(a) == typeof(b) and a == b
