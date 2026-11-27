## Shown in place of the game's ABOUT page while the Dock theme is on.
extends MarginContainer


## Called by the menu with {menu, page_id} before the page is shown.
func setup_page(_ctx: Dictionary) -> void:
	var column := MenuStyle.vbox(12)
	add_child(column)
	column.add_child(MenuStyle.label("RetroXR", 44, MenuTheme.color(&"accent")))
	column.add_child(MenuStyle.label("This page is the Dock theme's own.", MenuStyle.MENU_NAME_SIZE,
		MenuTheme.color(&"text")))
	column.add_child(MenuStyle.hint("A theme may replace any built-in page with a Control scene. "
		+ "Pick another theme under OPTIONS to see the game's own."))
