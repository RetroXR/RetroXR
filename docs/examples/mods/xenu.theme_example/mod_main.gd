## A menu theme of tokens alone. Anything it does not name is the default
## theme's, so this is the default menu with other colors and rounder corners.
## The token names are in Scripts/UI/theme/menu_theme_tokens.gd (BASE).
extends RetroMod


func register(api: ModApi) -> void:
	api.register_menu_theme("xenu.theme_example:amber", {
		"label": "Amber",
		"tokens": {
			"colors": {
				"bg": "#1a1410",
				"page": "#1f1813",
				"surface": "#2a2019",
				"surface_raised": "#382a20",
				"tile": "#2a2019",
				"accent": "#ffb000",
				"accent_hover": "#ffc640",
				"accent_text": "#1a1410",
				# The parts that are lit: each has a token of its own.
				"switch_on": "#ffb000",
				"switch_on_border": "#ffb000",
				"progress_fill": "#ffb000",
				"text": "#fff1dc",
				"text_dim": "#c9b08f",
			},
			"metrics": {
				"radius": 18,
			},
		},
	})
