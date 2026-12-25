## RoomOptionsPage -- the SCENE tab's Room Options page: what the room being stood in lets the player change.
##
## Built from the room's rows (RoomOptionCatalog), a mod's among them, so a room or a mod that adds an option adds nothing
## here: a surface is a list of the finishes made for it, a switch a switch, a choice a list. The room's looks (RoomLook)
## head the page. What is picked goes through RoomOptions, which puts it on the room and sends it to the other players.
##
## The player's own pictures (RoomTextures) are looked for again each time the page is shown.
##
## `refresh` is asked each time the menu's SCENE page opens, and answers whether there is anything to show: a room with no
## option has no tab.
class_name RoomOptionsPage
extends VBoxContainer

const TITLE := "Room Options"
## The first entry of every surface's list: the room's own wall.
const OWN := ""

## Tests and probes: the room and its id, in place of the one the player stands in.
var root_override: Node = null
var room_override := ""

var _scroll: ScrollContainer = null
## What the page was built for; it is built again when that is no longer so.
var _built := ""
## option id -> its VRDropdown or VRToggle.
var _controls: Dictionary = {}
var _style: VRDropdown = null
var _reset: Button = null


static func create() -> RoomOptionsPage:
	var p := RoomOptionsPage.new()
	p.name = TITLE
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return p


func active_scroll() -> ScrollContainer:
	return _scroll


## Show the room as it is now. False for a room with nothing to change.
func refresh() -> bool:
	var id := _room_id()
	var root := _root()
	if root == null or not RoomOptionCatalog.has_options(id):
		_clear()
		return false
	var options := RoomOptions.ensure(root, id)
	RoomTextures.scan()
	var built := _signature(options)
	if built != _built:
		_clear()
		_build(options)
		_built = built
	_sync(options)
	return true


## The control of one option, for tests and probes.
func control_of(id: String) -> Control:
	return _controls.get(id) as Control


func style_control() -> VRDropdown:
	return _style


func reset_button() -> Button:
	return _reset


func _root() -> Node:
	if root_override != null:
		return root_override
	return get_tree().current_scene if is_inside_tree() else null


func _room_id() -> String:
	if not room_override.is_empty():
		return room_override
	var sm := get_tree().root.get_node_or_null("SceneManager") if is_inside_tree() else null
	return str(sm.current_scene_id) if sm != null else ""


## Everything the rows are made from. Another room, a mod mounted or gone, a session joined or left: all build it again.
func _signature(options: RoomOptions) -> String:
	var parts := PackedStringArray([str(options.get_instance_id()), str(RoomOptions.may_change(get_tree())),
		",".join(RoomFinishes.ids())])
	for r: Dictionary in RoomOptionCatalog.rows_for(options.room_id):
		parts.append(str(r.hash()))
	return "|".join(parts)


func _clear() -> void:
	_built = ""
	_controls.clear()
	_style = null
	_reset = null
	if _scroll != null:
		remove_child(_scroll)
		_scroll.queue_free()
		_scroll = null


func _build(options: RoomOptions) -> void:
	_scroll = MenuStyle.vscroll()
	add_child(_scroll)
	var page := MenuStyle.vbox(14)
	_scroll.add_child(page)
	page.add_child(MenuStyle.spacer(6))
	var mine := RoomOptions.may_change(get_tree())
	if not mine:
		page.add_child(MenuStyle.hint("You are visiting this room: only its host can change it."))

	var looks := options.room_look()
	if looks != null:
		MenuStyle.section(page, "Style")
		var items: Array = [["Original", ""]]
		for id: String in RoomLook.LOOKS:
			items.append([RoomLook.LOOKS[id]["name"], id])
		_style = _dropdown(page, "Room Style", items, mine, func(id: Variant) -> void:
			options.pick_style(str(id))
			_sync(options))
		page.add_child(MenuStyle.hint("A new style puts its own walls and floor back."))

	# A group is one block whoever adds to it, in the order its first row came.
	var groups := {}
	for r: Dictionary in RoomOptionCatalog.rows_for(options.room_id):
		var group := str(r.get("group", "Room"))
		if not groups.has(group):
			groups[group] = []
		(groups[group] as Array).append(r)
	for group: String in groups:
		MenuStyle.section(page, group)
		for r: Dictionary in groups[group]:
			_add_row(page, options, r, looks != null, mine)

	if RoomOptionCatalog.rows_for(options.room_id).any(func(r: Dictionary) -> bool: return r["type"] == "surface"):
		MenuStyle.section(page, "Your Own Textures")
		page.add_child(MenuStyle.hint(("Put PNG, JPG or WebP pictures in %s and they are in every list above. A tile is a " +
			"meter wide, or as wide as the file's name says: \"red brick 80cm.jpg\".") % _folder_name()))
	MenuStyle.section(page, "")
	_reset = MenuStyle.row_button("Put the Room Back as It Was", MenuStyle.MENU_NAME_SIZE, 0, 60, false)
	_reset.disabled = not mine
	_reset.pressed.connect(func() -> void:
		options.reset()
		_sync(options))
	page.add_child(_reset)
	MenuSettingGrid.arrange(page)
	print("[RoomOptions] page for %s: %d options in %d groups%s" % [options.room_id, _controls.size(), groups.size(),
		"" if mine else ", the host's to change"])


static func _folder_name() -> String:
	if OS.has_feature("android"):
		return "the textures folder of the Web File Manager"
	return RoomTextures.folder()


func _add_row(page: Container, options: RoomOptions, r: Dictionary, has_styles: bool, mine: bool) -> void:
	var id := str(r["id"])
	var label := str(r["label"])
	match str(r["type"]):
		"surface":
			var items: Array = [["Same as Style" if has_styles else "Original", OWN]]
			for finish_id: String in RoomFinishes.ids_for(str(r["of"])):
				items.append([str(RoomFinishes.row(finish_id)["label"]), finish_id, RoomFinishes.swatch(finish_id)])
			_controls[id] = _dropdown(page, label, items, mine, func(to: Variant) -> void: _picked(options, id, to))
		"choice":
			_controls[id] = _dropdown(page, label, r["choices"], mine, func(to: Variant) -> void: _picked(options, id, to))
		"switch":
			var sw := MenuStyle.menu_switch_row(page, label, bool(options.value(id)))
			sw.disabled = not mine
			sw.toggled.connect(func(on: bool) -> void: _picked(options, id, on))
			_controls[id] = sw
	var hint := str(r.get("hint", ""))
	if not hint.is_empty():
		page.add_child(MenuStyle.hint(hint))


func _dropdown(page: Container, label: String, items: Array, mine: bool, on_pick: Callable) -> VRDropdown:
	var drop := VRDropdown.create(label, items, null, 1, Vector2(220, 52), MenuStyle.MENU_NAME_SIZE)
	if not mine:
		drop.set_disabled_ids(items.map(func(item: Array) -> Variant: return item[1]))
	drop.item_selected.connect(on_pick)
	page.add_child(drop)
	return drop


func _picked(options: RoomOptions, id: String, to: Variant) -> void:
	options.pick(id, to)
	_sync(options)


## Every control on what the room has now: a style takes the walls back with it, and a host may have changed anything.
func _sync(options: RoomOptions) -> void:
	if _style != null:
		_style.select_id(options.style())
	for id: String in _controls:
		var control: Control = _controls[id]
		if control is VRDropdown:
			var gone: Variant = options.missing(id) if RoomOptionCatalog.row(options.room_id, id)["type"] == "surface" else null
			# Its mod is off, or its file gone: the list has no such entry, so the box says what became of it.
			(control as VRDropdown).set_placeholder("Not Found" if gone != null else "")
			(control as VRDropdown).select_id(gone if gone != null else options.value(id))
		elif control is VRToggle:
			(control as VRToggle).set_state_no_signal(bool(options.value(id)))
