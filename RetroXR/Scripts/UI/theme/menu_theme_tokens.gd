## MenuThemeTokens — the shipped menu themes, as data.
##
## A theme is three flat tables: `colors` (name -> Color), `metrics` (name ->
## number, in the menu's logical pixels, where one is about a millimetre on the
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
	},
	"flags": {
		# Leave Godot's own Button / LineEdit / Slider drawing alone, as the
		# menu did before it had themes.
		"native_controls": true,
		# The page list along the top (false: an icon rail down the left).
		"top_nav": true,
		# Sub-tabs as pills that wrap onto more rows (false: one row of chips).
		"wrapping_tabs": true,
	},
}

## id -> {label, tokens}. BASE under each; DEFAULT_ID is what a fresh install uses.
const SHIPPED := {
	CLASSIC_ID: {
		"label": "RetroXR Classic",
		"tokens": {},
	},
}

const DEFAULT_ID := CLASSIC_ID


## `tokens` laid over BASE. Unknown tables and names are dropped and listed in
## `problems`, so a theme written for a newer build still loads on this one and
## the Mods page can say what it ignored. A colour may be a Color, "#rrggbb[aa]"
## or [r, g, b(, a)] -- a theme.json has no Color type.
static func resolve(tokens: Dictionary, problems: PackedStringArray = PackedStringArray()) -> Dictionary:
	var out: Dictionary = BASE.duplicate(true)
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
