## The menu's frame as a dock: the page over a row of buttons along the bottom.
##
## A shell only arranges what the menu hands it. It must put ctx.content in the
## tree, call ctx.on_page / ctx.on_close, and fill _buttons so the menu can find
## a page's button. Sizes come from the theme, and nothing is narrower than a
## laser can hit: the player can shrink the panel to 800 x 550.
extends MenuShell

var _faces: Dictionary = {}


func build(menu: Control, ctx: Dictionary) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", MenuTheme.metric(&"gap"))
	var margin := MarginContainer.new()
	for side: String in ["margin_top", "margin_bottom", "margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, MenuTheme.metric(&"pad"))
	MenuShell._backdrop(menu).add_child(margin)
	margin.add_child(column)

	column.add_child(ctx["banner"])
	var content: Control = ctx["content"]
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(content)
	column.add_child(ctx["footer"])

	var dock := HBoxContainer.new()
	dock.add_theme_constant_override("separation", 4)
	column.add_child(dock)
	var on_page: Callable = ctx["on_page"]
	for page: Dictionary in ctx["pages"]:
		var id := str(page["id"])
		dock.add_child(_dock_button(id, int(page["icon"]), str(page["short"]),
			func() -> void: on_page.call(id)))
	var on_close: Callable = ctx["on_close"]
	dock.add_child(_dock_button("close", MenuIcons.CLOSE, "Close", on_close))


func _dock_button(id: String, glyph: int, title: String, pressed: Callable) -> Button:
	var btn := Button.new()
	btn.theme_type_variation = &"RailButton"
	btn.custom_minimum_size = Vector2(48, 64)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.focus_mode = Control.FOCUS_NONE
	btn.tooltip_text = title
	btn.pressed.connect(pressed)
	var face := Label.new()
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_theme_font_override("font", MenuIcons.symbols())
	face.add_theme_font_size_override("font_size", 30)
	face.text = String.chr(glyph)
	face.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	face.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.add_child(face)
	_buttons[id] = btn
	_faces[id] = face
	return btn


func set_active(page_id: String) -> void:
	for id: String in _buttons:
		var on := id == page_id
		(_buttons[id] as Button).add_theme_stylebox_override("normal", MenuStyle.rounded(
			MenuTheme.color(&"accent") if on else MenuTheme.color(&"surface"), MenuTheme.metric(&"radius")))
		(_faces[id] as Label).add_theme_color_override("font_color",
			MenuTheme.color(&"accent_text") if on else MenuTheme.color(&"text_dim"))
