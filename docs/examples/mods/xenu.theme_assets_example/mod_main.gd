## A theme that brings files as well as colors. Every path is in this mod's own
## folder; a file that will not load is simply gone without.
##
## Michroma-Regular.ttf is Vernon Adams's, under the SIL Open Font License 1.1.
## The background, the icons and the sounds were made for this example.
extends RetroMod

const DIR := "res://mods/xenu.theme_assets_example/"


func register(api: ModApi) -> void:
	api.register_menu_theme("xenu.theme_assets_example:dusk", {
		"label": "Dusk",
		"tokens": {
			"colors": {
				"accent": "#ff5ac8", "accent_hover": "#ff86d8",
				"switch_on": "#ff5ac8", "switch_on_border": "#ff5ac8", "progress_fill": "#ff5ac8",
				# See-through, so the background shows behind the pages.
				"page": "#14102acc", "surface": "#1e1838d0", "tile": "#241c44d8",
			},
		},
		# `body` would restyle every line of text; a display face suits titles.
		"fonts": {"heading": DIR + "Michroma-Regular.ttf"},
		# By page id. White on transparent: the menu tints them as it does glyphs.
		"icons": {"spawn": DIR + "icon_spawn.png", "options": DIR + "icon_options.png"},
		"background": DIR + "background.png",
		"background_opacity": 1.0,
		"sounds": {"hover": DIR + "hover.wav", "press": DIR + "press.wav", "page": DIR + "page.wav",
			"open": DIR + "open.wav", "close": DIR + "close.wav"},
		"sound_volume_db": -10.0,
	})
