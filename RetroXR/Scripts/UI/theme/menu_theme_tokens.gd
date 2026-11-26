## MenuThemeTokens — the shipped menu themes, as data.
##
## A theme is three flat tables: `colors` (name -> Color), `metrics` (name ->
## number, in the menu's logical pixels, where one is about a millimeter on the
## panel in a headset) and `flags` (name -> bool). A theme lists only what it
## changes: everything it leaves out comes from BASE, so a new token added here
## reaches every theme, a mod's included, without the mod knowing of it.
##
## BASE is "RetroXR Classic", the look the menu had before it had themes: every
## value is the constant it replaced, so that theme is the old menu.
##
## Names are an interface (docs/modding.md lists them for theme authors): add,
## never rename.
class_name MenuThemeTokens
extends RefCounted

const CLASSIC_ID := "retroxr_classic"

const BASE := {
	"colors": {
		# Surfaces, back to front.
		"bg": Color(0.08, 0.08, 0.16, 0.96),
		"surface": Color(0.12, 0.12, 0.25),
		"surface_alt": Color(0.15, 0.15, 0.30),
		"surface_raised": Color(0.18, 0.18, 0.35),
		"overlay": Color(0.06, 0.06, 0.13, 0.98),
		# A page that covers the page under it (a game's page, its saves).
		"page": Color(0.1, 0.1, 0.2),
		# A card on its own quad in front of the menu (a dropdown's list, a
		# game's menu), and the edge that sets it apart from what is behind it.
		"popout": Color(0.16, 0.16, 0.32),
		"popout_border": Color(0.55, 0.55, 0.90),
		"plate": Color(1, 1, 1, 0.05),
		"field": Color(0.1, 0.1, 0.1, 0.6),
		"separator": Color(1, 1, 1, 0.12),
		# The one accent: the page you are on, the tab you are on.
		"accent": Color(0.25, 0.25, 0.55),
		"accent_hover": Color(0.32, 0.32, 0.64),
		"accent_text": Color(0.9, 0.9, 1.0),
		# Text, brightest first.
		"text": Color(0.9, 0.9, 1.0),
		"text_soft": Color(0.65, 0.65, 0.80),
		"text_dim": Color(0.55, 0.55, 0.68),
		# Tiles (a system, a game, a thing to spawn).
		"tile": Color(0.14, 0.14, 0.28),
		"tile_hover": Color(0.24, 0.24, 0.46),
		"tile_alt": Color(0.22, 0.11, 0.30),
		"tile_alt_hover": Color(0.37, 0.19, 0.50),
		"badge_here": Color(0.62, 0.82, 0.66),
		# Button fills by what the button does.
		"fill_positive": Color(0.15, 0.45, 0.15),
		"fill_danger": Color(0.50, 0.15, 0.15),
		"fill_info": Color(0.15, 0.30, 0.55),
		"fill_update": Color(0.45, 0.30, 0.10),
		"fill_busy": Color(0.25, 0.20, 0.10),
		"fill_selected": Color(0.3, 0.5, 0.3),
		"fill_slot_selected": Color(0.20, 0.42, 0.20),
		# Status, as text and as icon tints.
		"ok": Color(0.40, 0.85, 0.45),
		"ok_text": Color(0.45, 0.85, 0.45),
		"warn": Color(1.00, 0.72, 0.20),
		"busy": Color(1.00, 0.75, 0.25),
		"bad": Color(0.95, 0.40, 0.40),
		"pending": Color(0.60, 0.60, 0.75),
		"muted": Color(0.45, 0.45, 0.58),
		"download": Color(0.45, 0.70, 1.00),
		"locate": Color(0.2, 0.9, 1.0),
		"netplay": Color(0.70, 0.55, 1.00),
		"netplay_det": Color(0.56, 0.46, 0.78),
		"netplay_lock": Color(0.46, 0.40, 0.60),
		# Scrollbar: the grabber climbs in brightness through hover and drag.
		"scroll_track": Color(0.12, 0.12, 0.25),
		"scroll_grab": Color(0.30, 0.30, 0.60),
		"scroll_grab_hover": Color(0.42, 0.42, 0.74),
		"scroll_grab_pressed": Color(0.55, 0.55, 0.90),
		# Toasts and progress.
		"toast": Color(0.05, 0.10, 0.28, 0.96),
		"toast_overflow": Color(0.05, 0.10, 0.28, 0.80),
		"progress_fill": Color(0.45, 0.70, 1.0),
		"progress_track": Color(0.25, 0.25, 0.38),
		"hold_fill": Color(0.55, 0.75, 1.0, 0.9),
		# Switches and tickboxes.
		"switch_on": Color(0.20, 0.52, 0.92),
		"switch_on_border": Color(0.11, 0.32, 0.62),
		"switch_off": Color(0.85, 0.86, 0.88),
		"switch_off_border": Color(0.54, 0.55, 0.59),
		"switch_knob": Color(0.96, 0.965, 0.975),
		"switch_knob_border": Color(0.50, 0.51, 0.55),
		"check_off": Color(0.30, 0.31, 0.36),
		"check_off_border": Color(0.55, 0.56, 0.62),
	},
	"metrics": {
		# Corners.
		"radius": 6,
		"radius_panel": 10,
		# Space.
		"pad": 14,
		"gap": 8,
		# The shell.
		"rail_width": 84,
		"nav_height": 52,
		"nav_font": 22,
		"chip_height": 56,
		"chip_font": 32,
		"title_font": 28,
		# Content.
		"row_height": 80,
		"row_font": 26,
		"name_font": 22,
		"value_font": 20,
		"header_font": 22,
		"hint_font": 16,
		"scroll_width": 40,
		"scroll_grabber_min": 60,
		# A switch: its track, the knob riding in it, and the corner of both.
		"switch_width": 104,
		"switch_height": 46,
		"switch_knob": 50,
		"switch_radius": 8,
		# A dropdown's closed box, where a page gives it a card of its own.
		"dropdown_height": 52,
		"dropdown_font": 18,
		# A slider's track thickness and grabber size.
		"slider_track": 10,
		"slider_knob": 28,
	},
	"flags": {
		# Leave Godot's own Button / LineEdit / Slider drawing alone, as the
		# menu did before it had themes.
		"native_controls": true,
		# The page list along the top (false: an icon rail down the left).
		"top_nav": true,
		# Sub-tabs as pills that wrap onto more rows (false: one row of chips).
		"wrapping_tabs": true,
		# Settings as titled groups of one-line rows, two groups across
		# (false: one full-width row a setting, down the page).
		"setting_groups": false,
		# The things to spawn (furniture, pads, cords) as tiles with a picture
		# each (false: one full-width row a thing).
		"spawn_tiles": false,
		# ON / OFF written in a switch's track, and a sheen on its knob.
		"switch_captions": true,
	},
}

const DARK_ID := "retroxr_dark"

## RetroXR Dark: neutral charcoal surfaces a step apart, one blue accent, and
## the page list as an icon rail. Color is kept for what it MEANS (green: on
## this device or done, amber: busy or needs care, red: destructive), so a page
## at rest is nearly all grays and the thing to press stands out of it.
const DARK := {
	"colors": {
		"bg": Color(0.075, 0.08, 0.095, 0.97),
		"surface": Color(0.11, 0.118, 0.14),
		"surface_alt": Color(0.145, 0.155, 0.185),
		"surface_raised": Color(0.18, 0.192, 0.228),
		"overlay": Color(0.06, 0.064, 0.078, 0.985),
		"page": Color(0.085, 0.09, 0.108),
		"popout": Color(0.125, 0.134, 0.16),
		"popout_border": Color(0.33, 0.56, 1.0),
		"plate": Color(1, 1, 1, 0.045),
		"field": Color(0.04, 0.043, 0.052, 0.9),
		"separator": Color(1, 1, 1, 0.08),
		"accent": Color(0.22, 0.47, 0.95),
		"accent_hover": Color(0.33, 0.56, 1.0),
		"accent_text": Color(1, 1, 1),
		"text": Color(0.93, 0.94, 0.96),
		"text_soft": Color(0.70, 0.72, 0.78),
		"text_dim": Color(0.52, 0.54, 0.60),
		"tile": Color(0.135, 0.145, 0.172),
		"tile_hover": Color(0.20, 0.215, 0.26),
		"tile_alt": Color(0.17, 0.13, 0.22),
		"tile_alt_hover": Color(0.25, 0.19, 0.33),
		"badge_here": Color(0.55, 0.85, 0.62),
		"fill_positive": Color(0.13, 0.46, 0.27),
		"fill_danger": Color(0.56, 0.17, 0.19),
		"fill_info": Color(0.16, 0.34, 0.66),
		"fill_update": Color(0.50, 0.34, 0.10),
		"fill_busy": Color(0.30, 0.24, 0.12),
		"fill_selected": Color(0.15, 0.42, 0.27),
		"fill_slot_selected": Color(0.15, 0.42, 0.27),
		"ok": Color(0.36, 0.84, 0.52),
		"ok_text": Color(0.45, 0.86, 0.58),
		"warn": Color(1.00, 0.74, 0.26),
		"busy": Color(1.00, 0.76, 0.30),
		"bad": Color(0.97, 0.43, 0.43),
		"pending": Color(0.62, 0.64, 0.72),
		"muted": Color(0.42, 0.44, 0.50),
		"download": Color(0.42, 0.68, 1.00),
		"netplay": Color(0.72, 0.58, 1.00),
		"netplay_det": Color(0.60, 0.50, 0.82),
		"netplay_lock": Color(0.50, 0.44, 0.64),
		"scroll_track": Color(0.10, 0.107, 0.127),
		"scroll_grab": Color(0.26, 0.275, 0.325),
		"scroll_grab_hover": Color(0.36, 0.38, 0.45),
		"scroll_grab_pressed": Color(0.33, 0.56, 1.0),
		"toast": Color(0.10, 0.107, 0.127, 0.97),
		"toast_overflow": Color(0.10, 0.107, 0.127, 0.82),
		"progress_fill": Color(0.22, 0.47, 0.95),
		"progress_track": Color(0.20, 0.212, 0.25),
		"hold_fill": Color(0.42, 0.66, 1.0, 0.9),
		"switch_on": Color(0.22, 0.47, 0.95),
		"switch_on_border": Color(0.22, 0.47, 0.95),
		"switch_off": Color(0.23, 0.245, 0.29),
		"switch_off_border": Color(0.23, 0.245, 0.29),
		"switch_knob": Color(0.95, 0.955, 0.97),
		"switch_knob_border": Color(0.62, 0.64, 0.70),
		"check_off": Color(0.18, 0.192, 0.228),
		"check_off_border": Color(0.40, 0.42, 0.48),
	},
	"metrics": {
		"radius": 10,
		"radius_panel": 18,
		"pad": 16,
		"gap": 10,
		"chip_height": 46,
		"chip_font": 21,
		"row_height": 64,
		"row_font": 22,
		"name_font": 20,
		"value_font": 18,
		"header_font": 20,
		# One logical pixel is about a millimeter on the panel, read from an
		# arm's length in a headset: nothing to read under 16, nothing to press
		# under 44 tall (a control may be DRAWN smaller where its row is the target).
		"hint_font": 16,
		"scroll_width": 34,
		"scroll_grabber_min": 60,
		"switch_width": 56,
		"switch_height": 30,
		"switch_knob": 24,
		"switch_radius": 15,
		"dropdown_height": 44,
		"dropdown_font": 18,
		"slider_track": 8,
		"slider_knob": 26,
	},
	"flags": {
		"native_controls": false,
		"top_nav": false,
		"wrapping_tabs": false,
		"setting_groups": true,
		"switch_captions": false,
		"spawn_tiles": true,
	},
}

## id -> {label, tokens}. BASE under each; DEFAULT_ID is what a fresh install uses.
const SHIPPED := {
	DARK_ID: {
		"label": "RetroXR Dark",
		"tokens": DARK,
	},
	CLASSIC_ID: {
		"label": "RetroXR Classic",
		"tokens": {},
	},
}

const DEFAULT_ID := DARK_ID


## `tokens` laid over BASE. Unknown tables and names are dropped and listed in
## `problems`, so a theme written for a newer build still loads on this one and
## the Mods page can say what it ignored. A color may be a Color, "#rrggbb[aa]"
## or [r, g, b(, a)] -- a theme.json has no Color type.
##
## `over_default` lays them over the game's DEFAULT theme rather than over BASE
## alone, which is what a mod's theme is: one that changes an accent color is
## the default menu with another accent, not the old menu with one. RetroXR
## Classic is the one theme that is BASE and nothing else.
static func resolve(tokens: Dictionary, problems: PackedStringArray = PackedStringArray(),
		over_default := false) -> Dictionary:
	var out: Dictionary = BASE.duplicate(true)
	if over_default:
		var shipped: Dictionary = (SHIPPED[DEFAULT_ID] as Dictionary)["tokens"]
		for table: String in shipped:
			for key: String in shipped[table]:
				out[table][key] = shipped[table][key]
	for table: String in tokens:
		if not out.has(table):
			problems.append("unknown table '%s'" % table)
			continue
		var given: Variant = tokens[table]
		if not (given is Dictionary):
			problems.append("'%s' is not a table" % table)
			continue
		for key: String in given:
			if not (out[table] as Dictionary).has(key):
				problems.append("unknown %s '%s'" % [table.trim_suffix("s"), key])
				continue
			var value: Variant = _coerce(table, given[key])
			if value == null:
				problems.append("%s '%s' has a value that cannot be read" % [table.trim_suffix("s"), key])
				continue
			out[table][key] = value
	return out


static func _coerce(table: String, value: Variant) -> Variant:
	match table:
		"colors":
			return parse_color(value)
		"metrics":
			if value is int or value is float:
				return int(round(float(value)))
			return null
		"flags":
			return value if value is bool else null
	return null


## A Color from what a theme may write for one, or null.
static func parse_color(value: Variant) -> Variant:
	if value is Color:
		return value
	if value is String:
		var text := (value as String).strip_edges()
		if Color.html_is_valid(text):
			return Color.html(text)
		return null
	if value is Array:
		var parts := value as Array
		if parts.size() < 3 or parts.size() > 4:
			return null
		for p: Variant in parts:
			if not (p is int or p is float):
				return null
		return Color(float(parts[0]), float(parts[1]), float(parts[2]),
			float(parts[3]) if parts.size() == 4 else 1.0)
	return null
