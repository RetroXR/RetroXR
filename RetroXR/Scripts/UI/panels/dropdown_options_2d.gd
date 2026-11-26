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

var _list: GridContainer = null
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
	var sb := MenuStyle.rounded(COLOR_BG, 8)
	sb.border_color = MenuTheme.color(&"popout_border")
	for side in ["border_width_left", "border_width_right",
			"border_width_top", "border_width_bottom"]:
		sb.set(side, 3)
	panel.add_theme_stylebox_override("panel", sb)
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

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	MenuStyle.fat_vscroll_bar(scroll, 24, 40)
	column.add_child(scroll)

	_list = GridContainer.new()
	_list.columns = 1
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("h_separation", 4)
	_list.add_theme_constant_override("v_separation", 4)
	scroll.add_child(_list)


## options: Array of [display_name: String, id: Variant, (Texture2D), (variation)].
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
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", font_size)
		btn.add_theme_color_override("font_color", COLOR_TITLE)
		# The tick is a Nerd Font glyph. The caller's font is the panel's, and it
		# cannot draw one, so it goes in with the glyph table behind it.
		btn.add_theme_font_override("font", MenuIcons.with_symbols(font))
		if entry.size() > 2 and entry[2] is Texture2D:
			btn.icon = entry[2]
			btn.add_theme_constant_override("icon_max_width", 32)
		if disabled.has(entry[1]):
			btn.disabled = true
			btn.modulate.a = 0.4
		var captured: Variant = entry[1]
		btn.pressed.connect(func() -> void: _choose(captured))
		_list.add_child(btn)


## Head the card with `text` (a game's name), or with nothing for "".
func set_title(text: String, font_size: int = 34) -> void:
	_build()
	_title.text = text
	_title.add_theme_font_size_override("font_size", font_size)
	_title.visible = not text.is_empty()


## Pixel size this list wants, so the panel can size itself to fit. A grid
## dropdown (render scale, MSAA) must keep its columns or it becomes a very
## long single column.
static func wanted_size(option_count: int, columns: int, col_px: float = 300.0,
		row_px: int = ROW_H) -> Vector2:
	var cols := maxi(1, columns)
	var rows := int(ceil(float(option_count) / float(cols)))
	return Vector2(PAD * 2 + cols * col_px, PAD * 2 + rows * (row_px + 4))


## How wide one column must be for its widest option, as set_options draws it:
## the tick's room and the label in `font` at `font_size`, an icon, the button's
## own margins, and the scroll bar beside the list. Never under `at_least`. The
## list used to be the toggle's width whatever it held, and a long option such as
## "Australia / New Zealand (Type I)" ran off its right edge.
static func column_px(options: Array, font: Font, font_size: int = 22, at_least: float = 300.0) -> float:
	var f := MenuIcons.with_symbols(font)
	var widest := 0.0
	for entry: Array in options:
		var text := "%s %s" % [String.chr(MenuIcons.CHECK), str(entry[0])]
		var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		if entry.size() > 2 and entry[2] is Texture2D:
			w += 32 + 4
		widest = maxf(widest, w)
	# The button's style margins, and the fat scroll bar (MenuStyle.fat_vscroll_bar, 24).
	return maxf(at_least, widest + 2 * 12 + 24 + 8)


func _choose(id: Variant) -> void:
	var frame := Engine.get_process_frames()
	if frame == _last_activate_frame:
		return
	_last_activate_frame = frame
	option_chosen.emit(id)


static func _same(a: Variant, b: Variant) -> bool:
	return typeof(a) == typeof(b) and a == b
