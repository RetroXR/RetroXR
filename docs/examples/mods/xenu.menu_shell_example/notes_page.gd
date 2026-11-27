## A page that is a scene: anything a Control can be. Its settings are the
## mod's, shared with api.settings().
extends MarginContainer

var _settings: ModSettings = null
var _count: Label = null


## Called by the menu with {menu, settings, page_id}.
func setup_page(ctx: Dictionary) -> void:
	_settings = ctx["settings"]
	var column := MenuStyle.vbox(12)
	add_child(column)
	column.add_child(MenuStyle.label("Notes", 36, MenuTheme.color(&"text")))
	_count = MenuStyle.label("", MenuStyle.MENU_NAME_SIZE, MenuTheme.color(&"text_dim"))
	column.add_child(_count)
	var btn := Button.new()
	btn.text = "Count One"
	btn.theme_type_variation = &"PrimaryButton"
	btn.custom_minimum_size = Vector2(240, 56)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	btn.pressed.connect(func() -> void:
		_settings.set_value("count", int(_settings.get_value("count", 0)) + 1)
		_show())
	column.add_child(btn)
	_show()


func _show() -> void:
	_count.text = "Pressed %d times, kept between runs." % int(_settings.get_value("count", 0))
