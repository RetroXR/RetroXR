## SpawnMenuSceneView — the menu's SCENE tab: pick a room, or manage a room's
## save slots.
##
## A ribbon of pages. ROOMS is three panels stacked in one Control, one visible
## at a time: the room picker, and the slot grid you reach through the card of any
## room RoomCatalog gives slots. OBJECTS (SceneObjectsPage) lists what is spawned
## in the room, nearest first, to find or delete. ROOM OPTIONS (RoomOptionsPage) is
## what the room being stood in lets the player change, and is there only for a
## room that lets them change something. The Furnishings button on a room's card opens a
## third panel of ROOMS, that room's furnishing layouts (FurnishingsPage).
## Everything it wants done it asks for by signal — SpawnMenu2D relays these to
## its own, so the controller on the far side is unchanged.
class_name SpawnMenuSceneView
extends Control

signal scene_change_requested(scene_id: String)
## The slot signals all name the room whose grid is open. Each room in
## Each slot-keeping room has its own set, and this panel shows one at a time.
signal slot_load_requested(slot_id: String, room_id: String)
signal slot_save_requested(slot_id: String, room_id: String)
signal slot_delete_requested(slot_id: String, room_id: String)
signal slot_create_requested(room_id: String)
signal slot_rename_requested(slot_id: String, new_name: String, room_id: String)
## The cards are up: the picture of the room being stood in may be out of date.
signal pictures_shown
## Which of the two panels' scrolls the thumbstick should now drive. The menu
## owns _active_scroll, and this view switches panels on its own.
signal scroll_changed(scroll: ScrollContainer)

var _rooms_panel:   Control         = null
var _states_panel:  Control         = null
var _rooms_grid:    GridContainer   = null
var _passthrough_card: Control      = null
## room_id -> card, for the rooms mods registered. See _sync_mod_room_cards.
var _mod_room_cards: Dictionary     = {}
## room_id -> the TextureRect over each room card's colour. See _sync_room_pictures.
var _room_pictures: Dictionary      = {}
var _rooms_scroll:  ScrollContainer = null
var _states_scroll: ScrollContainer = null
var _states_vbox:   VBoxContainer   = null
## slot_id -> pending-hide. A card's action row is revealed on hover and hidden a
## frame late, so moving between the card and its own buttons does not flicker.
var _hover_pending: Dictionary      = {}
var _rename_slot_id: String         = ""
var _rename_edit:   LineEdit        = null
## Which room's slots the states panel is showing.
var _slot_room:     String          = "bedroom"
var _states_title:  Label           = null
## The bottom "+ Save New" bar. Hidden for a room the player is not standing in:
## saving writes the CURRENT scene's contents, which are not that room's.
var _save_bar:      Control         = null
var _tabs:          TabContainer    = null
var _objects_page:  SceneObjectsPage = null
var _options_page:  RoomOptionsPage = null
var _furnishings_page: FurnishingsPage = null
var _furnishings_panel: Control     = null
var _furnishings_title: Label       = null
## room_id -> the Furnishings button on its card.
var _furnishings_buttons: Dictionary = {}
var _ribbon:        Control         = null

const ROOM_CARD_MIN_HEIGHT := 190.0

const ROOMS_TAB   := 0
const OBJECTS_TAB := 1
const OPTIONS_TAB := 2


static func create() -> SpawnMenuSceneView:
	var v := SpawnMenuSceneView.new()
	v._build()
	return v


static func _scene_manager() -> Node:
	return Engine.get_main_loop().root.get_node_or_null("SceneManager")


## The scroll the currently visible panel owns.
func active_scroll() -> ScrollContainer:
	if _tabs != null and _tabs.current_tab == OBJECTS_TAB:
		return _objects_page.active_scroll()
	if _tabs != null and _tabs.current_tab == OPTIONS_TAB:
		return _options_page.active_scroll()
	if _furnishings_panel != null and _furnishings_panel.visible:
		return _furnishings_page.active_scroll()
	return _states_scroll if _states_panel != null and _states_panel.visible else _rooms_scroll


func _build() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# The Rooms page holds the two stacked panels below, as this view did alone.
	var rooms_page := Control.new()
	rooms_page.name = "Rooms"
	_tabs.add_child(rooms_page)
	_objects_page = SceneObjectsPage.create()
	_tabs.add_child(_objects_page)
	_options_page = RoomOptionsPage.create()
	_tabs.add_child(_options_page)
	_tabs.tab_changed.connect(func(_i: int) -> void:
		scroll_changed.emit(active_scroll()))
	# A mod may add a tab of its own here (ModApi.register_menu_page).
	MenuPageCatalog.add_tabs("scene", _tabs, null)
	_ribbon = TabStrip.wrap(_tabs)
	_ribbon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_ribbon)
	# Until the menu is opened in a room that has some: this is built before any room is.
	TabStrip.show_tab(_ribbon, OPTIONS_TAB, false)

	# ── Level 1: Rooms panel ──────────────────────────────────────────────────
	var rooms_scroll := MenuStyle.vscroll()
	rooms_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rooms_scroll = rooms_scroll
	_rooms_panel = rooms_scroll
	rooms_page.add_child(rooms_scroll)

	var rooms_vbox := MenuStyle.vbox(14)
	rooms_scroll.add_child(rooms_vbox)

	rooms_vbox.add_child(MenuStyle.spacer(10))
	rooms_vbox.add_child(MenuStyle.header("SCENES", 24))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	rooms_vbox.add_child(grid)
	_rooms_grid = grid

	# 90s Bedroom card → navigates to its state grid. Leads the grid: it is the
	# room the player boots into and the one they furnish.
	grid.add_child(_make_room_card(RoomCatalog.menu_title_of("bedroom"), Color(0.30, 0.16, 0.36), "bedroom",
		show_states.bind("bedroom")))

	# Arcade Room card → navigates to its state grid
	grid.add_child(_make_room_card(RoomCatalog.menu_title_of("arcade"), Color(0.15, 0.13, 0.35), "arcade",
		show_states.bind("arcade")))

	# Chicago High-Rise card → navigates to its state grid
	grid.add_child(_make_room_card(RoomCatalog.menu_title_of("chicago"), Color(0.10, 0.16, 0.28), "chicago",
		show_states.bind("chicago")))

	# Passthrough card (only if supported) → direct scene switch. Added late: see
	# _sync_passthrough_card.
	_sync_passthrough_card()

	# Rooms mods brought, after the shipped ones. See _sync_mod_room_cards.
	_sync_mod_room_cards()
	_sync_room_pictures()
	rooms_scroll.resized.connect(_fit_room_cards)
	# A card that comes later (passthrough, a mod's room) is as tall as the others.
	grid.child_entered_tree.connect(func(_card: Node) -> void: _fit_room_cards.call_deferred())

	# ── Level 2: States panel ─────────────────────────────────────────────────
	var states_root := VBoxContainer.new()
	states_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	states_root.add_theme_constant_override("separation", 0)
	states_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	states_root.visible = false
	_states_panel = states_root
	rooms_page.add_child(states_root)

	_states_title = _add_back_row(states_root)

	# Slot scroll
	_states_scroll = MenuStyle.vscroll()
	states_root.add_child(_states_scroll)

	_states_vbox = MenuStyle.vbox(10)
	_states_scroll.add_child(_states_vbox)

	# Bottom bar: Save New
	var bottom_bar := HBoxContainer.new()
	bottom_bar.custom_minimum_size = Vector2(0, 64)
	bottom_bar.add_theme_constant_override("separation", 0)
	states_root.add_child(bottom_bar)
	_save_bar = bottom_bar

	var save_new_btn := Button.new()
	save_new_btn.text = "  + Save New  "
	save_new_btn.add_theme_font_size_override("font_size", 22)
	save_new_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_new_btn.custom_minimum_size = Vector2(0, 64)
	save_new_btn.add_theme_stylebox_override("normal",
		MenuStyle.rounded(MenuStyle.COLOR_BTN_SAVE, 6))
	save_new_btn.pressed.connect(func(): slot_create_requested.emit(_slot_room))
	bottom_bar.add_child(save_new_btn)

	# ── Level 2: a room's furnishings ─────────────────────────────────────────
	var furnishings_root := MenuStyle.vbox(0)
	furnishings_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	furnishings_root.visible = false
	_furnishings_panel = furnishings_root
	rooms_page.add_child(furnishings_root)
	_furnishings_title = _add_back_row(furnishings_root)
	_furnishings_page = FurnishingsPage.create()
	furnishings_root.add_child(_furnishings_page)


## Back to the rooms, and the panel's title, which is returned.
func _add_back_row(to: Control) -> Label:
	var back_row := MenuStyle.hbox(8)
	back_row.custom_minimum_size = Vector2(0, 52)
	to.add_child(back_row)

	var back_btn := Button.new()
	back_btn.add_theme_font_override("font", MenuIcons.symbols())
	back_btn.text = "%s Back" % String.chr(MenuIcons.BACK)
	back_btn.add_theme_font_size_override("font_size", 20)
	back_btn.pressed.connect(show_rooms)
	back_row.add_child(back_btn)

	var title_lbl := MenuStyle.header("")
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	back_row.add_child(title_lbl)
	# Spacer so title stays centered despite back button width
	var back_spacer := Control.new()
	back_spacer.custom_minimum_size = back_btn.custom_minimum_size
	back_spacer.size_flags_horizontal = Control.SIZE_SHRINK_END
	back_row.add_child(back_spacer)
	return title_lbl


# ── Panel navigation ──────────────────────────────────────────────────────────

## Back to the room picker. The ribbon keeps whichever page was last chosen:
## someone who opened OBJECTS to hunt for a cartridge reopens the menu on it.
func show_rooms() -> void:
	_sync_passthrough_card()
	_sync_mod_room_cards()
	_sync_room_pictures()
	_sync_options_tab()
	_show_panel(_rooms_panel)
	scroll_changed.emit(active_scroll())
	pictures_shown.emit()


## The Room Options tab, for a room that has any. Asked each time the menu's SCENE page opens, as the room and what mods
## bring to it both change under a menu that was built once.
func _sync_options_tab() -> void:
	TabStrip.show_tab(_ribbon, OPTIONS_TAB, _options_page.refresh())


## The Room Options page, for tests and probes.
func options_page() -> RoomOptionsPage:
	return _options_page


## The Furnishings page, for tests and probes.
func furnishings_page() -> FurnishingsPage:
	return _furnishings_page


## The Objects page, for tests and probes.
func objects_page() -> SceneObjectsPage:
	return _objects_page


func show_objects() -> void:
	if _tabs != null:
		_tabs.current_tab = OBJECTS_TAB


## Whether the runtime offers an alpha-blend mode is only knowable once the
## OpenXR session is up, and this view is built from the player rig's _ready() —
## early enough that a headset which does support passthrough still answers no.
## So the question is re-asked every time the tab is opened, and the card appears
## as soon as the answer changes.
func _sync_passthrough_card() -> void:
	if _passthrough_card != null or _rooms_grid == null:
		return
	var sm := _scene_manager()
	if sm == null or not sm.is_passthrough_supported():
		return
	# Straight to its state grid, like the arcade: passthrough is the other room
	# whose whole contents were spawned, so it keeps slots of its own and picking
	# one is how you enter it. "Clean Room" is the empty-handed way in.
	_passthrough_card = _make_room_card("Passthrough AR", Color(0.85, 0.85, 0.9), "passthrough",
		show_states.bind("passthrough"))
	_rooms_grid.add_child(_passthrough_card)


## A card for every room a mod registered, and none for a mod that has gone.
## Re-run each time the tab opens, like the passthrough card: this view is built
## once, from the player rig's _ready(), and Mods.apply_live can mount a mod (and
## with it a room) long after that. Before this the tab had a card only for the
## shipped rooms, so a room registered through ModApi.register_room could not be
## reached at all. A room with slots opens its grid, like the arcade; one without
## switches straight to it.
func _sync_mod_room_cards() -> void:
	if _rooms_grid == null:
		return
	for room_id: String in _mod_room_cards.keys():
		if not RoomCatalog.is_mod_room(room_id):
			var gone: Control = _mod_room_cards[room_id]
			_rooms_grid.remove_child(gone)
			gone.queue_free()
			_mod_room_cards.erase(room_id)
			_room_pictures.erase(room_id)
			_furnishings_buttons.erase(room_id)
	for room_id: String in RoomCatalog.ids():
		if not RoomCatalog.is_mod_room(room_id) or _mod_room_cards.has(room_id):
			continue
		var on_press: Callable = show_states.bind(room_id) if RoomCatalog.has_slots(room_id) \
				else scene_change_requested.emit.bind(room_id)
		# The thumb's color from the id, so two mod rooms do not share one.
		var tint := Color.from_hsv(float(room_id.hash() % 360) / 360.0, 0.55, 0.35)
		var card := _make_room_card(RoomCatalog.menu_title_of(room_id), tint, room_id, on_press)
		_rooms_grid.add_child(card)
		_mod_room_cards[room_id] = card


## Each room card's picture, re-read every time the room grid is shown: a slot
## saved since (or a slot made active by loading it) changes which picture a room
## shows. SceneThumbnail.for_room says which; null keeps the card's colour.
func _sync_room_pictures() -> void:
	var sm := _scene_manager()
	for room_id: String in _room_pictures:
		var rect: TextureRect = _room_pictures[room_id]
		var active: String = sm.active_slot(room_id) if sm else "clean"
		rect.texture = SceneThumbnail.for_room(room_id, active)


## Open the slot grid for one room. Bound into that room's card, so which grid
## this is stays with the card rather than being inferred from where the player
## happens to be standing.
func show_states(room_id: String = "bedroom") -> void:
	_slot_room = room_id
	if _states_title != null:
		_states_title.text = _room_title(room_id)
	if _tabs != null:
		_tabs.current_tab = ROOMS_TAB
	_show_panel(_states_panel)
	scroll_changed.emit(_states_scroll)
	rebuild_states_grid()
	pictures_shown.emit()


## A room's furnishing layouts, from the button on its card.
func show_furnishings(room_id: String) -> void:
	_furnishings_title.text = "%s Furnishings" % _room_title(room_id)
	_tabs.current_tab = ROOMS_TAB
	_show_panel(_furnishings_panel)
	_furnishings_page.open(room_id)
	scroll_changed.emit(active_scroll())


func _show_panel(panel: Control) -> void:
	for p: Control in [_rooms_panel, _states_panel, _furnishings_panel]:
		if p != null:
			p.visible = p == panel


## A picture was taken while the cards were up: shown on them. A name being typed
## is left alone, and has the picture once it is entered.
func refresh_pictures() -> void:
	_sync_room_pictures()
	if _states_panel != null and _states_panel.visible and _rename_slot_id.is_empty():
		rebuild_states_grid()


func _room_title(room_id: String) -> String:
	return RoomCatalog.menu_title_of(room_id)


## True while the player is standing in the room whose grid is open — the only
## time the current scene's contents are this room's to write.
func _in_shown_room() -> bool:
	var sm := _scene_manager()
	return sm != null and sm.is_room_ready(_slot_room)


# ── Cards ─────────────────────────────────────────────────────────────────────

func _make_room_card(label_text: String, thumb_color: Color, room_id: String,
		on_press: Callable) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, ROOM_CARD_MIN_HEIGHT)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var card_vbox := VBoxContainer.new()
	card_vbox.add_theme_constant_override("separation", 6)
	card_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(card_vbox)
	# A Button does not lay out its children: without anchors the box shrank to
	# its label's width, and the picture with it.
	card_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)

	var thumb := PanelContainer.new()
	thumb.custom_minimum_size = Vector2(0, 140)
	thumb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.add_theme_stylebox_override("panel", MenuStyle.rounded(thumb_color, 4))
	card_vbox.add_child(thumb)
	# The colour shows through until the room has a picture (_sync_room_pictures).
	var picture := _picture_rect()
	thumb.add_child(picture)
	_room_pictures[room_id] = picture

	var lbl := MenuStyle.label(label_text, 18, MenuStyle.COLOR_TITLE)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_vbox.add_child(lbl)

	btn.pressed.connect(on_press)
	if RoomCatalog.has_furnishings(room_id):
		_add_furnishings_button(btn, room_id)
	return btn


## On the card's picture, in its corner over the name. A child of the card, so a press on it is not one on the card.
func _add_furnishings_button(card: Button, room_id: String) -> void:
	var btn := _make_action_btn("Furnishings", MenuStyle.COLOR_BTN_LOAD)
	btn.custom_minimum_size = Vector2(132, 44)
	card.add_child(btn)
	btn.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE)
	btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	btn.grow_vertical = Control.GROW_DIRECTION_BEGIN
	btn.position -= Vector2(14, 46)
	btn.pressed.connect(show_furnishings.bind(room_id))
	_furnishings_buttons[room_id] = btn


## The picture is 16:9 of the width the grid gives a card (half the menu, and the menu is resizable), so a card's height
## follows the panel's width. Worked out from the scroll with its bar ALWAYS taken off, never from the card's own width:
## the bar comes and goes with the cards' height, so at some sizes the two chased each other inside one frame (bar in,
## cards narrower and shorter, bar out, cards taller, bar in) until Godot's message queue was full and it aborted.
func _fit_room_cards() -> void:
	if _rooms_grid == null or _rooms_scroll.size.x <= 0.0:
		return
	var gap := float(_rooms_grid.get_theme_constant("h_separation"))
	var width := _rooms_scroll.size.x - _rooms_scroll.get_v_scroll_bar().get_combined_minimum_size().x
	var card := (width - gap * (_rooms_grid.columns - 1)) / _rooms_grid.columns
	var want := maxf(roundf(card * 9.0 / 16.0) + 46.0, ROOM_CARD_MIN_HEIGHT)
	for child: Node in _rooms_grid.get_children():
		(child as Control).custom_minimum_size.y = want


## Rebuild the slot grid. Public because a save, load or delete lands on
## SceneManager rather than here, and the menu asks for a repaint afterwards.
func rebuild_states_grid() -> void:
	if not _states_vbox:
		return
	for child in _states_vbox.get_children():
		child.queue_free()
	_hover_pending.clear()

	var persistence := ScenePersistence.new(_slot_room)
	var slots := persistence.get_slots()
	var sm := _scene_manager()
	var active_id: String = sm.active_slot(_slot_room) if sm else "clean"
	if _save_bar != null:
		_save_bar.visible = _in_shown_room()

	for slot: Dictionary in slots:
		_states_vbox.add_child(_make_state_card(slot, active_id))

	_states_vbox.add_child(MenuStyle.spacer(8))


func _make_state_card(slot: Dictionary, active_slot_id: String) -> Control:
	var slot_id: String   = slot.get("id", "")
	var slot_name: String = slot.get("name", "")
	var readonly: bool    = slot.get("readonly", false)
	var is_active: bool   = (slot_id == active_slot_id)
	var is_renaming: bool = (slot_id == _rename_slot_id)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, 116)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var card_style := MenuStyle.rounded(
		MenuStyle.COLOR_SLOT_ACTIVE if is_active else MenuStyle.COLOR_SLOT_NORMAL, 6)
	if is_active:
		card_style.border_width_top = 2
		card_style.border_width_bottom = 2
		card_style.border_width_left = 2
		card_style.border_width_right = 2
		card_style.border_color = Color(0.5, 0.8, 0.5)
	panel.add_theme_stylebox_override("panel", card_style)

	var row := MenuStyle.hbox(10)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_child(row)

	# The room as it was saved (SceneThumbnail). A slot with no picture yet (saved
	# before there were any, or headless) keeps an empty dark box, so the names
	# still line up down the grid.
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(192, 108)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", MenuStyle.rounded(Color(0.06, 0.06, 0.08), 4))
	var picture := _picture_rect()
	picture.texture = SceneThumbnail.for_slot(_slot_room, slot_id)
	frame.add_child(picture)
	row.add_child(frame)

	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 4)
	inner.mouse_filter = Control.MOUSE_FILTER_PASS
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(inner)

	# Name row
	var name_row := MenuStyle.hbox(6)
	name_row.mouse_filter = Control.MOUSE_FILTER_PASS
	inner.add_child(name_row)

	if is_renaming:
		var edit := LineEdit.new()
		edit.text = slot_name
		edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		edit.add_theme_font_size_override("font_size", 20)
		_rename_edit = edit
		edit.text_submitted.connect(func(_t: String) -> void:
			_finish_rename()
		)
		edit.focus_exited.connect(func() -> void:
			_finish_rename()
		)
		name_row.add_child(edit)
	elif readonly:
		var name_lbl := MenuStyle.label(slot_name, 20, MenuStyle.COLOR_TITLE)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_row.add_child(name_lbl)
	else:
		var name_btn := Button.new()
		name_btn.text = slot_name
		name_btn.add_theme_font_size_override("font_size", 20)
		name_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_btn.flat = true
		name_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		name_btn.pressed.connect(_start_rename.bind(slot_id, slot_name))
		name_btn.mouse_entered.connect(_on_card_hover_enter.bind(slot_id, null))
		name_btn.mouse_exited.connect(_on_card_hover_exit.bind(slot_id, null))
		name_row.add_child(name_btn)

	if is_active:
		var dot := MenuStyle.label(String.chr(MenuIcons.DOT), 18, Color(0.4, 0.9, 0.4))
		dot.add_theme_font_override("font", MenuIcons.symbols())
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_row.add_child(dot)

	if slot.get("layout", false):
		var note := MenuStyle.label("Ready-made. Your changes go in a save of your own.", 14, MenuStyle.COLOR_DESC)
		note.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(note)

	# Action row (hidden until hover)
	var action_row := MenuStyle.hbox(8)
	action_row.visible = false
	action_row.mouse_filter = Control.MOUSE_FILTER_PASS
	inner.add_child(action_row)

	var load_btn := _make_action_btn("Load", MenuStyle.COLOR_BTN_LOAD)
	load_btn.pressed.connect(func(): slot_load_requested.emit(slot_id, _slot_room))
	load_btn.mouse_entered.connect(_on_card_hover_enter.bind(slot_id, action_row))
	load_btn.mouse_exited.connect(_on_card_hover_exit.bind(slot_id, action_row))
	action_row.add_child(load_btn)

	if not readonly:
		# Save only where it means something: overwriting a slot writes the CURRENT
		# scene, so offering it while standing somewhere else is offering to fill an
		# arcade slot with a passthrough room. Delete is not like that — a slot can
		# be binned from anywhere, and Load is how you travel to one.
		if _in_shown_room():
			var save_btn := _make_action_btn("Save", MenuStyle.COLOR_BTN_SAVE)
			save_btn.pressed.connect(func(): slot_save_requested.emit(slot_id, _slot_room))
			save_btn.mouse_entered.connect(_on_card_hover_enter.bind(slot_id, action_row))
			save_btn.mouse_exited.connect(_on_card_hover_exit.bind(slot_id, action_row))
			action_row.add_child(save_btn)

		var del_btn := _make_action_btn("Delete", MenuStyle.COLOR_BTN_CLEAR)
		del_btn.pressed.connect(func(): slot_delete_requested.emit(slot_id, _slot_room))
		del_btn.mouse_entered.connect(_on_card_hover_enter.bind(slot_id, action_row))
		del_btn.mouse_exited.connect(_on_card_hover_exit.bind(slot_id, action_row))
		action_row.add_child(del_btn)

	# Hover on the outer panel itself
	panel.mouse_entered.connect(_on_card_hover_enter.bind(slot_id, action_row))
	panel.mouse_exited.connect(_on_card_hover_exit.bind(slot_id, action_row))

	return panel


## A picture that fills its box and crops what does not fit, rather than
## letterboxing a 16:9 shot into a card of another shape.
func _picture_rect() -> TextureRect:
	var rect := TextureRect.new()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _make_action_btn(label_text: String, bg_color: Color) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.add_theme_font_size_override("font_size", 18)
	btn.custom_minimum_size = Vector2(80, 36)
	btn.add_theme_stylebox_override("normal", MenuStyle.rounded(bg_color, 4))
	return btn


func _on_card_hover_enter(slot_id: String, action_row: HBoxContainer) -> void:
	_hover_pending[slot_id] = false
	if action_row:
		action_row.visible = true


func _on_card_hover_exit(slot_id: String, action_row: HBoxContainer) -> void:
	_hover_pending[slot_id] = true
	(func(): _deferred_card_hide(slot_id, action_row)).call_deferred()


func _deferred_card_hide(slot_id: String, action_row: HBoxContainer) -> void:
	if _hover_pending.get(slot_id, false):
		if is_instance_valid(action_row):
			action_row.visible = false
		_hover_pending.erase(slot_id)


func _start_rename(slot_id: String, _current_name: String) -> void:
	_rename_slot_id = slot_id
	_rename_edit = null
	rebuild_states_grid()
	# Don't programmatically grab_focus() — it causes Android EditText desync
	# (Godot #72969). The user taps the LineEdit to focus it, which naturally
	# opens the overlay keyboard via virtual_keyboard_enabled (default true).


func _finish_rename() -> void:
	# Guard: if already cleared (e.g. called twice), bail immediately.
	if _rename_slot_id.is_empty():
		return
	var edit := _rename_edit
	var slot_id := _rename_slot_id
	# Clear state first so any re-entrant calls are no-ops.
	_rename_slot_id = ""
	_rename_edit = null
	var new_name := edit.text.strip_edges() if edit else ""
	if not new_name.is_empty():
		slot_rename_requested.emit(slot_id, new_name, _slot_room)
	rebuild_states_grid()
