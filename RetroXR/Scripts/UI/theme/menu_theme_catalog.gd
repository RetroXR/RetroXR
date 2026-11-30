## MenuThemeCatalog — every menu theme there is: the shipped ones, then mods'.
##
## A row is {label, tokens} (MenuThemeTokens says what `tokens` holds). A mod
## ADDS themes; it does not replace a shipped one, so the player can always get
## back to a look that is known to work.
class_name MenuThemeCatalog
extends RefCounted

## The menu's own pages, which a theme may replace with a scene. Written out
## here, not asked of SpawnMenu2D: the menu's scripts read the theme as they
## load, and the theme reading them back is a circle (menu_layout_tests holds
## this list to the menu's).
const PAGE_IDS := ["spawn", "scene", "net", "cores", "mods", "controls", "graphics", "options", "activity", "about"]

static var _overlay := ModOverlayTable.new(MenuThemeTokens.SHIPPED)


static func _table() -> Dictionary:
	return _overlay.table()


static func has_theme(theme_id: String) -> bool:
	return _table().has(theme_id)


## Every theme id, shipped first, then mods' in the order they registered.
static func ids() -> Array:
	return _table().keys()


static func label_of(theme_id: String) -> String:
	return str((_table().get(theme_id, {}) as Dictionary).get("label", theme_id))


## The tokens a theme sets (not yet laid over the base), or {} for an unknown id.
static func tokens_of(theme_id: String) -> Dictionary:
	return (_table().get(theme_id, {}) as Dictionary).get("tokens", {})


## Which mod a theme came from, or "" for a shipped one.
static func owner_of(theme_id: String) -> String:
	return _overlay.owner_of(theme_id)


## Add a mod's theme. Returns "" or why it was refused.
static func register_mod_theme(theme_id: String, row: Dictionary, mod_id: String) -> String:
	if _overlay.is_shipped(theme_id):
		return "'%s' is a shipped theme; a mod adds themes, it does not replace one" % theme_id
	if _overlay.is_mod(theme_id):
		return "theme '%s' is already registered by mod '%s'" % [theme_id, _overlay.owner_of(theme_id)]
	if str(row.get("label", "")).strip_edges().is_empty():
		return "a theme needs a label"
	var tokens: Variant = row.get("tokens", {})
	if not (tokens is Dictionary):
		return "a theme's tokens must be a table"
	var pages: Variant = row.get("pages", {})
	if not (pages is Dictionary):
		return "a theme's pages must be a table of page id to scene"
	for page_id: String in pages:
		if not PAGE_IDS.has(page_id):
			return "a theme can replace one of %s; not '%s'" % [", ".join(PAGE_IDS), page_id]
	for key: String in ["fonts", "icons", "sounds"]:
		if not (row.get(key, {}) is Dictionary):
			return "a theme's %s must be a table of name to file" % key
	for slot: String in row.get("fonts", {}):
		if not MenuThemeAssets.FONT_SLOTS.has(slot):
			return "a theme's fonts are %s; not '%s'" % [", ".join(MenuThemeAssets.FONT_SLOTS), slot]
	for sound: String in row.get("sounds", {}):
		if not MenuThemeAssets.SOUND_NAMES.has(sound):
			return "a theme's sounds are %s; not '%s'" % [", ".join(MenuThemeAssets.SOUND_NAMES), sound]
	_overlay.add(theme_id, {"label": str(row["label"]), "tokens": tokens,
		"shell": str(row.get("shell", "")), "pages": (pages as Dictionary).duplicate(),
		"fonts": (row.get("fonts", {}) as Dictionary).duplicate(),
		"icons": (row.get("icons", {}) as Dictionary).duplicate(),
		"background": str(row.get("background", "")),
		"background_opacity": clampf(float(row.get("background_opacity", 1.0)), 0.0, 1.0),
		"sounds": (row.get("sounds", {}) as Dictionary).duplicate(),
		"sound_volume_db": clampf(float(row.get("sound_volume_db", -8.0)), -40.0, 6.0)}, mod_id)
	return ""


## A theme's whole row: what MenuThemeAssets reads its files from.
static func row_of(theme_id: String) -> Dictionary:
	return _table().get(theme_id, {})


## The script a theme lays the menu out with (it extends MenuShell), or "".
static func shell_of(theme_id: String) -> String:
	return str((_table().get(theme_id, {}) as Dictionary).get("shell", ""))


## The pages a theme replaces: page id -> the scene shown in its place.
static func pages_of(theme_id: String) -> Dictionary:
	return (_table().get(theme_id, {}) as Dictionary).get("pages", {})


## True for a theme that brings code of its own (a shell, a page): the kind
## that can fail to build, which the menu guards against.
static func is_scripted(theme_id: String) -> bool:
	return not shell_of(theme_id).is_empty() or not pages_of(theme_id).is_empty()


## Withdraw one mod's themes. The theme in use falls back when it was one of them.
static func drop_mod(mod_id: String) -> void:
	var was_theirs := _overlay.owner_of(MenuTheme.active_id()) == mod_id
	_overlay.drop_owner(mod_id)
	if was_theirs:
		print("[MenuTheme] the theme in use came from mod '%s', which is gone" % mod_id)
		MenuTheme.reload()


## For tests, which share process state.
static func clear_mods() -> void:
	_overlay.clear()
