## A theme that brings code, and a page that is a scene.
##
## The theme lays the menu out itself (dock_shell.gd) and shows its own ABOUT
## page. Because it runs this mod's code inside the menu it is guarded: if the
## menu does not come up with it once, the next menu is the default theme's.
extends RetroMod

const DIR := "res://mods/xenu.menu_shell_example/"


func register(api: ModApi) -> void:
	api.register_menu_theme("xenu.menu_shell_example:dock", {
		"label": "Dock",
		"tokens": {"colors": {"accent": "#3ccf91", "switch_on": "#3ccf91",
			"switch_on_border": "#3ccf91", "progress_fill": "#3ccf91"}},
		"shell": DIR + "dock_shell.gd",
		"pages": {"about": DIR + "about_page.tscn"},
	})
	# No "under": a button of its own in the page list, whatever the theme.
	api.register_menu_page("xenu.menu_shell_example:notes", {
		"label": "Notes",
		"scene": DIR + "notes_page.tscn",
	})
