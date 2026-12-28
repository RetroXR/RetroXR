## FurnishingsPage -- a room's furnishing layouts (RoomFurnishings), reached by the Furnishings button on its card: to put
## on the room, whichever save it stands in, and to save the room's own as.
##
## Applying and saving are for the room the player is IN, since they work on what stands there; another room's layouts
## can be looked at, renamed and deleted.
class_name FurnishingsPage
extends VBoxContainer

const CONFIRM_SECONDS := 3.0

## Tests and probes: the room and its id, in place of the one the player stands in.
var root_override: Node = null
var room_override := ""

var _shown := ""
var _scroll: ScrollContainer = null
var _rows: VBoxContainer = null
var _save_btn: Button = null
var _back_btn: Button = null
var _hint: Label = null
var _renaming := ""
var _edit: LineEdit = null
## layout id -> {button name -> Button}, for tests and probes.
var buttons: Dictionary = {}


static func create() -> FurnishingsPage:
	var p := FurnishingsPage.new()
	p._build()
	return p


func active_scroll() -> ScrollContainer:
	return _scroll


func save_button() -> Button:
	return _save_btn


func back_button() -> Button:
	return _back_btn


func _build() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll = MenuStyle.vscroll()
	add_child(_scroll)
	var page := MenuStyle.vbox(10)
	_scroll.add_child(page)
	page.add_child(MenuStyle.spacer(6))
	_hint = MenuStyle.hint("")
	page.add_child(_hint)
	_back_btn = MenuStyle.row_button("Put Back the Furnishings From Before", MenuStyle.MENU_NAME_SIZE, 0, 60, false)
	_back_btn.pressed.connect(func() -> void: _apply(RoomFurnishings.BEFORE))
	page.add_child(_back_btn)
	_rows = MenuStyle.vbox(10)
	page.add_child(_rows)
	_save_btn = Button.new()
	_save_btn.text = "  + Save Current Furnishings  "
	_save_btn.add_theme_font_size_override("font_size", 22)
	_save_btn.custom_minimum_size = Vector2(0, 64)
	_save_btn.add_theme_stylebox_override("normal", MenuStyle.rounded(MenuStyle.COLOR_BTN_SAVE, 6))
	_save_btn.pressed.connect(_save_new)
	add_child(_save_btn)


func _root() -> Node:
	if root_override != null:
		return root_override
	return get_tree().current_scene if is_inside_tree() else null


## Whether the room shown is the one the player is in.
func _here() -> bool:
	return _root() != null and _shown == _current_room()


func _current_room() -> String:
	if not room_override.is_empty():
		return room_override
	var sm := get_tree().root.get_node_or_null("SceneManager") if is_inside_tree() else null
	return str(sm.current_scene_id) if sm != null else ""


## Show `room_id`'s layouts.
func open(room_id: String) -> void:
	_shown = room_id
	_renaming = ""
	refresh()


## Standing in the room with its save restored: before that, what is there is not the room.
func _ready_to_work() -> bool:
	if ScenePersistence.swapping or not _here():
		return false
	if root_override != null:
		return true
	var sm := get_tree().root.get_node_or_null("SceneManager")
	return sm != null and sm.is_scene_content_ready(_shown)


func refresh() -> void:
	if _shown.is_empty():
		return
	for row in _rows.get_children():
		_rows.remove_child(row)
		row.queue_free()
	buttons.clear()
	_edit = null
	var store := RoomFurnishings.new(_shown)
	var host := RoomOptions.may_change(get_tree())
	var mine := host and _here()
	if not _here():
		_hint.text = "Go to this room to apply its furnishings or save new ones."
	elif not host:
		_hint.text = "You are visiting this room: only its host can change it."
	else:
		_hint.text = "Furniture, decor, posters and the room's style, without your consoles and games. Applying one keeps your " \
			+ "consoles, games, cables and televisions."
	_back_btn.visible = mine and store.has_before()
	_save_btn.visible = mine
	for slot in store.get_slots():
		_rows.add_child(_card(store, slot, mine))


func _card(store: RoomFurnishings, slot: Dictionary, mine: bool) -> Control:
	var id := str(slot["id"])
	var own := not ScenePersistence.is_readonly_slot(id)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, 116)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", MenuStyle.rounded(MenuStyle.COLOR_SLOT_NORMAL, 6))
	var row := MenuStyle.hbox(10)
	panel.add_child(row)

	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(192, 108)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.add_theme_stylebox_override("panel", MenuStyle.rounded(Color(0.06, 0.06, 0.08), 4))
	var picture := TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.texture = SceneThumbnail.load_texture(store.thumbnail_path(id) if own else RoomLayouts.thumbnail_of_slot(id))
	frame.add_child(picture)
	row.add_child(frame)

	var inner := MenuStyle.vbox(6)
	inner.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(inner)
	if id == _renaming:
		_edit = LineEdit.new()
		_edit.text = str(slot["name"])
		_edit.add_theme_font_size_override("font_size", 20)
		_edit.text_submitted.connect(func(_t: String) -> void: _finish_rename())
		_edit.focus_exited.connect(_finish_rename)
		inner.add_child(_edit)
	else:
		inner.add_child(MenuStyle.label(str(slot["name"]), 20, MenuStyle.COLOR_TITLE))
	if not own:
		inner.add_child(MenuStyle.label("Ready-made", 14, MenuStyle.COLOR_DESC))

	var actions := MenuStyle.hbox(8)
	inner.add_child(actions)
	buttons[id] = {}
	_action(actions, id, "Apply", MenuStyle.COLOR_BTN_LOAD, mine, func() -> void: _apply(id))
	if own:
		_action(actions, id, "Save", MenuStyle.COLOR_BTN_SAVE, mine, _confirmed.bind(id, "Save", "Replace?", _save_over.bind(id)))
		_action(actions, id, "Rename", MenuStyle.COLOR_BTN_LOAD, true, func() -> void:
			_renaming = id
			refresh())
		_action(actions, id, "Delete", MenuStyle.COLOR_BTN_CLEAR, true, _confirmed.bind(id, "Delete", "Sure?", func() -> void:
			RoomFurnishings.new(_shown).delete_slot(id)
			print("[Furnishings] deleted %s" % id)
			refresh()))
	return panel


func _action(row: Container, id: String, text: String, color: Color, enabled: bool, on_press: Callable) -> void:
	var btn := Button.new()
	btn.text = text
	btn.disabled = not enabled
	btn.add_theme_font_size_override("font_size", 18)
	btn.custom_minimum_size = Vector2(92, 40)
	btn.add_theme_stylebox_override("normal", MenuStyle.rounded(color, 4))
	btn.pressed.connect(on_press)
	row.add_child(btn)
	buttons[id][text] = btn


## The first press asks, a second within a few seconds does it.
func _confirmed(id: String, text: String, ask: String, act: Callable) -> void:
	var btn: Button = buttons[id][text]
	if btn.text == ask:
		act.call()
		return
	btn.text = ask
	# The button's own tween, so it goes with the button when the page is drawn again.
	var wait := btn.create_tween()
	wait.tween_interval(CONFIRM_SECONDS)
	wait.tween_callback(btn.set_text.bind(text))


func _finish_rename() -> void:
	if _renaming.is_empty():
		return
	var id := _renaming
	var to := _edit.text.strip_edges() if _edit != null else ""
	_renaming = ""
	if not to.is_empty():
		RoomFurnishings.new(_shown).rename_slot(id, to)
	refresh.call_deferred()


func _apply(id: String) -> void:
	if not _ready_to_work():
		print("[Furnishings] '%s' not applied: the room is not ready" % id)
		return
	await RoomFurnishings.new(_shown).apply(_root(), id)
	refresh()


func _save_new() -> void:
	if not _ready_to_work():
		print("[Furnishings] not saved: the room is not ready")
		return
	var store := RoomFurnishings.new(_shown)
	var taken := store.get_slots().map(func(s: Dictionary) -> String: return str(s["name"]))
	var n := 1
	while "Furnishings %d" % n in taken:
		n += 1
	var id := store.create_new_slot(_root(), "Furnishings %d" % n)
	refresh()
	_take_picture(store.thumbnail_path(id))


func _save_over(id: String) -> void:
	if not _ready_to_work():
		print("[Furnishings] not saved: the room is not ready")
		return
	var store := RoomFurnishings.new(_shown)
	store.save_slot(_root(), id)
	refresh()
	_take_picture(store.thumbnail_path(id))


func _take_picture(path: String) -> void:
	if await SceneThumbnail.capture(path) and _renaming.is_empty():
		refresh()
