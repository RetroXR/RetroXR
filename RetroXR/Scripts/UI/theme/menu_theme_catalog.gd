## MenuThemeCatalog — every menu theme there is: the shipped ones, then mods'.
##
## A row is {label, tokens} (MenuThemeTokens says what `tokens` holds). A mod
## ADDS themes; it does not replace a shipped one, so the player can always get
## back to a look that is known to work.
class_name MenuThemeCatalog
extends RefCounted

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
	_overlay.add(theme_id, {"label": str(row["label"]), "tokens": tokens}, mod_id)
	return ""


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
