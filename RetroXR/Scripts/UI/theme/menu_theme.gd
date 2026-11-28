## MenuTheme — the menu theme in use: its tokens, and the Godot Theme built from them.
##
## Everything the spawn menu and the floating object panels draw takes its
## colors and sizes from here (through MenuStyle's builders, mostly), so the
## look is one table and a mod can ship another (MenuThemeCatalog).
##
##   MenuTheme.color(&"accent")      MenuTheme.metric(&"row_height")
##   root.theme = MenuTheme.theme()  # Button, LineEdit, ScrollBar ... and the variations
##
## A widget copies a color when it is BUILT. So a change of theme does two
## things: `theme()` is a new resource, which Godot spreads to every control
## under a root holding it, and `bus.changed` fires, on which the menu rebuilds
## what it built from tokens. Nothing polls.
##
## All static. The choice itself is AppPrefs' (`menu_theme`); this only applies it.
class_name MenuTheme
extends RefCounted


## Carries `changed`: a static class cannot declare a signal of its own.
class Bus extends RefCounted:
	signal changed


static var bus := Bus.new()

static var _id: String = ""
static var _tokens: Dictionary = {}
static var _theme: Theme = null


## The id of the theme in use.
static func active_id() -> String:
	_ensure()
	return _id


static func color(name: StringName) -> Color:
	_ensure()
	var colors: Dictionary = _tokens["colors"]
	if not colors.has(name):
		push_warning("[MenuTheme] no color named '%s'" % name)
		return Color.MAGENTA
	return colors[name]


## A color the theme may not set (a mod's theme from before it was named): its own,
## else `fallback`, with no warning.
static func color_or(name: StringName, fallback: Color) -> Color:
	_ensure()
	return (_tokens["colors"] as Dictionary).get(name, fallback)


## The corners of a panel (the menu's own, an object's menu, the loading card).
static func panel_radius() -> int:
	_ensure()
	var r := int((_tokens["metrics"] as Dictionary).get(&"radius_panel", 0))
	return r if r > 0 else 18


## A panel's hairline: the theme's separator laid over `surface` (opaque, so it
## reads the same over a curtain as over the room).
static func hairline(surface: Color) -> Color:
	var sep := color_or(&"separator", Color(1, 1, 1, 0.08))
	return Color(surface.r, surface.g, surface.b).lerp(Color(sep.r, sep.g, sep.b), clampf(sep.a * 2.5, 0.0, 1.0))


static func metric(name: StringName) -> int:
	_ensure()
	var metrics: Dictionary = _tokens["metrics"]
	if not metrics.has(name):
		push_warning("[MenuTheme] no metric named '%s'" % name)
		return 0
	return metrics[name]


static func flag(name: StringName) -> bool:
	_ensure()
	return bool((_tokens["flags"] as Dictionary).get(name, false))


## The Godot Theme for the theme in use. One resource, shared by every root.
static func theme() -> Theme:
	_ensure()
	if _theme == null:
		_theme = MenuThemeBuilder.build(_tokens)
		# The theme's own fonts, with the game's glyphs still behind them: a
		# label holds text and an icon codepoint in one string.
		var body := font("body")
		if body != null:
			_theme.default_font = MenuIcons.with_symbols(body)
		var heading := font("heading")
		if heading != null:
			for variation: StringName in [&"HeaderLabel", &"GroupLabel"]:
				_theme.set_font(&"font", variation, MenuIcons.with_symbols(heading))
	return _theme


## A font the theme brings ("body", "heading", "icons"), or null.
static func font(slot: String) -> Font:
	_ensure()
	return MenuThemeAssets.font(MenuThemeCatalog.row_of(_id), slot)


## The picture the theme draws on a page's button instead of its glyph, or null.
static func page_icon(page_id: String) -> Texture2D:
	_ensure()
	return MenuThemeAssets.page_icon(MenuThemeCatalog.row_of(_id), page_id)


## The picture behind the menu, or null.
static func background() -> Texture2D:
	_ensure()
	return MenuThemeAssets.background(MenuThemeCatalog.row_of(_id))


static func background_opacity() -> float:
	_ensure()
	return float(MenuThemeCatalog.row_of(_id).get("background_opacity", 1.0))


## Switch to `theme_id`. An id nothing registered (a theme whose mod is switched
## off, say) draws the default and returns false; the caller's stored choice is
## its own to keep. Does nothing when it is already the theme in use.
static func use(theme_id: String) -> bool:
	var known := MenuThemeCatalog.has_theme(theme_id)
	var wanted := theme_id if known else MenuThemeTokens.DEFAULT_ID
	if not known:
		print("[MenuTheme] '%s' is not a theme this build knows; using %s" % [theme_id, wanted])
	if wanted == _id and not _tokens.is_empty():
		return known
	_apply(wanted)
	return known


## Build the tokens again from the catalog, for a theme whose row changed under
## it (its mod was updated or withdrawn).
static func reload() -> void:
	var wanted := _id if MenuThemeCatalog.has_theme(_id) else MenuThemeTokens.DEFAULT_ID
	_apply(wanted)


static func _ensure() -> void:
	if _tokens.is_empty():
		_apply(MenuThemeTokens.DEFAULT_ID, false)


static func _apply(theme_id: String, announce := true) -> void:
	var problems := PackedStringArray()
	_tokens = MenuThemeTokens.resolve(MenuThemeCatalog.tokens_of(theme_id), problems,
		theme_id != MenuThemeTokens.CLASSIC_ID)
	_id = theme_id
	_theme = null
	MenuThemeAssets.clear()
	for line: String in problems:
		print("[MenuTheme] %s: %s (ignored)" % [theme_id, line])
	MenuStyle.refresh()
	MenuIcons.refresh()
	if announce:
		print("[MenuTheme] using %s" % theme_id)
		bus.changed.emit()
