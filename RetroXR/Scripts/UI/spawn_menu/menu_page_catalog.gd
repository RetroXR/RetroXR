## MenuPageCatalog — pages mods add to the spawn menu.
##
## A mod with settings of its own, or anything else to show, adds a page:
## ModApi.register_menu_page("my.mod:options", {...}). A row is
##
##   label     the page's name, on its chip or its rail button
##   under     "" for a page of its own on the rail, or the page it is a tab of:
##             one of HOSTS ("options" puts it beside General, Systems ...)
##   icon      a MenuIcons codepoint for a rail button (optional)
##   scene     a Control scene, shown as the page; or
##   settings  rows built for it, so a mod has a page with no UI code:
##             {type, key, label, default, hint, ...} with type one of
##             "switch", "slider" (min, max, step), "dropdown" (options:
##             [[label, value], ...]), "text" and "note" (label only).
##             Each row reads and writes ModSettings.for_mod(mod).key.
##
## A scene that will not load, or is not a Control, is replaced by a line
## saying so: a mod's page can be broken without the menu being.
class_name MenuPageCatalog
extends RefCounted

## The pages that hold tabs, which a mod's page can be one of.
const HOSTS := ["spawn", "scene", "net", "mods", "cores", "options"]
const SETTING_TYPES := ["switch", "slider", "dropdown", "text", "note"]

static var _overlay := ModOverlayTable.new({})


## Every page id, in the order they were registered.
static func ids() -> Array:
	return _overlay.table().keys()


static func row(page_id: String) -> Dictionary:
	return _overlay.table().get(page_id, {})


static func owner_of(page_id: String) -> String:
	return _overlay.owner_of(page_id)


## The pages that are tabs of `host` ("" for the rail's own), in order.
static func pages_under(host: String) -> Array:
	var out: Array = []
	for page_id: String in ids():
		if str(row(page_id).get("under", "")) == host:
			out.append(page_id)
	return out


## Add a mod's page. Returns "" or why it was refused.
static func register_mod_page(page_id: String, spec: Dictionary, mod_id: String) -> String:
	if _overlay.is_mod(page_id):
		return "page '%s' is already registered by mod '%s'" % [page_id, _overlay.owner_of(page_id)]
	var label := str(spec.get("label", "")).strip_edges()
	if label.is_empty():
		return "a page needs a label"
	var under := str(spec.get("under", ""))
	if not under.is_empty() and not HOSTS.has(under):
		return "a page can be under one of %s, or \"\" for the rail; not '%s'" % [", ".join(HOSTS), under]
	var has_scene := not str(spec.get("scene", "")).is_empty()
	var settings: Variant = spec.get("settings", [])
	if not (settings is Array):
		return "a page's settings must be a list of rows"
	if has_scene == not (settings as Array).is_empty():
		return "a page is a scene or a list of settings, one of the two"
	for entry: Variant in settings:
		if not (entry is Dictionary):
			return "a setting is a row: {type, key, label, ...}"
		var kind := str((entry as Dictionary).get("type", ""))
		if not SETTING_TYPES.has(kind):
			return "a setting's type is one of %s; not '%s'" % [", ".join(SETTING_TYPES), kind]
		if kind != "note" and str((entry as Dictionary).get("key", "")).is_empty():
			return "a %s setting needs a key" % kind
	_overlay.add(page_id, {"label": label, "under": under, "icon": int(spec.get("icon", 0)),
		"scene": str(spec.get("scene", "")), "settings": (settings as Array).duplicate(true)}, mod_id)
	return ""


static func drop_mod(mod_id: String) -> void:
	_overlay.drop_owner(mod_id)


## For tests, which share process state.
static func clear_mods() -> void:
	_overlay.clear()


## Add every page registered under `host` to its TabContainer. Call just before
## the tabs are handed to TabStrip.wrap. `menu` is the SpawnMenu2D, handed to a
## scene page that asks for it.
static func add_tabs(host: String, tabs: TabContainer, menu: Node) -> void:
	for page_id: String in pages_under(host):
		var page := build(page_id, menu)
		tabs.add_child(page)
		print("[Menu] mod page '%s' (%s) under %s" % [row(page_id)["label"], page_id, host])


## The page itself: its scene, or its settings laid out as the menu's own are.
## The node is named for the page's label, which is what a TabContainer titles it.
static func build(page_id: String, menu: Node) -> Control:
	var spec := row(page_id)
	var page: Control = null
	var scene_path := str(spec.get("scene", ""))
	if not scene_path.is_empty():
		page = _scene_page(page_id, scene_path, menu)
	else:
		page = _settings_page(page_id, spec.get("settings", []))
	page.name = str(spec.get("label", page_id)).validate_node_name()
	return page


static func _scene_page(page_id: String, scene_path: String, menu: Node) -> Control:
	var packed := load(scene_path) as PackedScene if ResourceLoader.exists(scene_path) else null
	var node: Node = packed.instantiate() if packed != null else null
	if not (node is Control):
		if node != null:
			node.free()
		push_warning("[Menu] mod page %s: %s is not a Control scene that loads" % [page_id, scene_path])
		var column := MenuStyle.vbox(10)
		column.add_child(MenuStyle.hint("This page could not be loaded (%s). Its mod (%s) may need an update."
			% [scene_path.get_file(), owner_of(page_id)]))
		return column
	# A page that wants the menu or its own settings asks for them.
	if node.has_method("setup_page"):
		node.call("setup_page", {"menu": menu, "settings": ModSettings.for_mod(owner_of(page_id)),
			"page_id": page_id})
	return node as Control


static func _settings_page(page_id: String, rows: Array) -> Control:
	var settings := ModSettings.for_mod(owner_of(page_id))
	var scroll := MenuStyle.vscroll()
	var vbox := MenuStyle.vbox(14)
	scroll.add_child(vbox)
	vbox.add_child(MenuStyle.spacer(6))
	for entry: Dictionary in rows:
		var key := str(entry.get("key", ""))
		var label := str(entry.get("label", key))
		var default: Variant = entry.get("default")
		match str(entry["type"]):
			"switch":
				var sw := MenuStyle.menu_switch_row(vbox, label, bool(settings.get_value(key, bool(default))))
				sw.toggled.connect(func(on: bool) -> void: settings.set_value(key, on))
			"slider":
				var parts := MenuStyle.menu_slider_row(vbox, label, float(entry.get("min", 0.0)),
					float(entry.get("max", 1.0)), float(entry.get("step", 0.01)))
				var slider := parts[0] as HSlider
				var readout := parts[1] as Label
				slider.value = float(settings.get_value(key, float(default if default != null else 0.0)))
				readout.text = str(snappedf(slider.value, 0.01))
				slider.value_changed.connect(func(v: float) -> void:
					readout.text = str(snappedf(v, 0.01))
					settings.set_value(key, v))
			"dropdown":
				var options: Array = entry.get("options", [])
				var drop := VRDropdown.create(label, options, settings.get_value(key, default), 1,
					Vector2(220, 52), MenuStyle.MENU_NAME_SIZE)
				drop.item_selected.connect(func(id: Variant) -> void: settings.set_value(key, id))
				vbox.add_child(drop)
			"text":
				var line := MenuStyle.hbox(10)
				var name_lbl := MenuStyle.label(label, MenuStyle.MENU_NAME_SIZE, MenuStyle.COLOR_TITLE)
				name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				line.add_child(name_lbl)
				var field := LineEdit.new()
				field.custom_minimum_size = Vector2(320, 52)
				field.add_theme_font_size_override("font_size", MenuStyle.MENU_VALUE_SIZE)
				field.text = str(settings.get_value(key, default if default != null else ""))
				field.text_changed.connect(func(text: String) -> void: settings.set_value(key, text))
				line.add_child(field)
				vbox.add_child(line)
			"note":
				vbox.add_child(MenuStyle.hint(label))
				continue
		var hint := str(entry.get("hint", ""))
		if not hint.is_empty():
			vbox.add_child(MenuStyle.hint(hint))
	MenuSettingGrid.arrange(vbox)
	return scroll
