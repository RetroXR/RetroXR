## A page of settings beside the game's own OPTIONS tabs. The rows are built by
## the menu, so they wear whatever theme is on; each is kept for this mod in
## user://mods/<id>/settings.json and read back through api.settings().
extends RetroMod


func register(api: ModApi) -> void:
	api.register_menu_page("xenu.menu_page_example:options", {
		"label": "Example Mod",
		"under": "options",
		"settings": [
			{"type": "switch", "key": "enabled", "label": "Do the Thing", "default": true,
				"hint": "Whether this mod does its thing."},
			{"type": "slider", "key": "amount", "label": "How Much", "default": 0.5,
				"min": 0.0, "max": 1.0, "step": 0.05},
			{"type": "dropdown", "key": "style", "label": "Style", "default": "soft",
				"options": [["Soft", "soft"], ["Sharp", "sharp"], ["Loud", "loud"]]},
			{"type": "note", "label": "Changes apply at once."},
		],
	})
	var settings := api.settings()
	settings.changed.connect(func(key: String, value: Variant) -> void:
		print("[menu_page_example] %s is now %s" % [key, value]))
	print("[menu_page_example] enabled: %s" % settings.get_value("enabled", true))
