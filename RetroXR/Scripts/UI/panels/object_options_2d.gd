## ObjectOptions2D — 2D UI for the generic object menu.
##
## Deliberately almost empty: a title, a ✕, whatever facts the object has about
## itself (set_info — a tape's place and file), whatever few choices it offers
## (set_choices — a Game Boy Printer's paper roll), and whatever
## FloatingObjectPanel3D adds. It exists so that a table, a trash can or any other plain pickable has
## a menu to put the "lock in place" row into, rather than that row being the
## privilege of the ten objects that happened to grow a settings panel.
##
## An object that answers `debug_state()` also gets a Debug tab (enable_debug):
## its own buttons (set_debug_actions, from `debug_actions()`) over its facts in
## DebugRows (set_debug), the sections every Debug tab in the game shows. Anything
## FloatingObjectPanel3D adds (lock, delete, power) stays under both tabs.
##
## Emits:
##   close_requested — user pressed ✕
##   choice_made(row, item) — user picked `item` of the object's choice `row`
##   debug_action(row, item) — user pressed `item` of the Debug tab's button row `row`
class_name ObjectOptions2D
extends Control

signal close_requested
signal choice_made(row: int, item: int)
## A text row was written (Enter, or the field lost focus): the row and what is in it.
signal text_committed(row: int, text: String)
signal debug_action(row: int, item: int)

## The Debug tab's label column: the page is 340 px.
const DEBUG_LABEL_WIDTH := 110

static var COLOR_BG: Color:
	get:
		return MenuTheme.color_or(&"surface", Color(0.08, 0.08, 0.16, 0.96))
static var COLOR_TITLE: Color:
	get:
		return MenuTheme.color_or(&"text", Color(0.9, 0.9, 1.0))
static var COLOR_CAPTION: Color:
	get:
		return MenuTheme.color_or(&"text_dim", Color(0.55, 0.55, 0.68))
static var COLOR_INFO: Color:
	get:
		return MenuTheme.color_or(&"text", Color(0.82, 0.82, 0.92))

var _title: Label = null
var _panel: Control = null
## The object's facts, under the title.
var _info: VBoxContainer = null
## The object's choices (set_choices), under its facts.
var _choices: VBoxContainer = null
## The object's text fields (set_texts), under its choices.
var _texts: VBoxContainer = null
## RopeTuning's sliders, when the debug switch is on and this is a cord's plug.
var _tuning: VBoxContainer = null
## Options / Debug, shown only for an object with a Debug tab (enable_debug).
var _tab_bar: HBoxContainer = null
var _options_tab: Button = null
var _debug_tab: Button = null
## The Options tab's page (facts, choices, tuning) and the Debug tab's.
var _options_page: VBoxContainer = null
var _debug_page: VBoxContainer = null
var _debug_actions: VBoxContainer = null
var _debug_rows: DebugRows = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func _build_ui() -> void:
	var margin := MenuStyle.object_panel_root(self, 12)
	_panel = margin.get_parent() as Control
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	var title_row := MenuStyle.title_row(vbox, "Object", 22)
	_title = title_row.get_child(0) as Label
	# Wrapped: an unwrapped title as long as a film's name widened the whole box
	# past the 340 px page, pushing the ✕ off it and clipping every row below.
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MenuStyle.close_button(title_row, func() -> void: close_requested.emit(),
		22, 36.0)

	# Hidden until an object with a Debug tab is shown (enable_debug).
	_tab_bar = MenuStyle.hbox(6)
	_tab_bar.visible = false
	vbox.add_child(_tab_bar)
	var tabs := ButtonGroup.new()
	_options_tab = _tab_button("Options", tabs)
	_options_tab.button_pressed = true
	_options_tab.pressed.connect(func() -> void: show_debug_tab(false))
	_debug_tab = _tab_button("Debug", tabs)
	_debug_tab.pressed.connect(func() -> void: show_debug_tab(true))

	# Built now, empty, so it sits under the title whatever comes later: the lock
	# row is appended to this same box once the panel finds it, and goes below.
	# No ScrollContainer anywhere in here: PowerMenuRows puts its rows in the
	# first one it finds, and the page grows to fit instead.
	_options_page = MenuStyle.vbox(8)
	vbox.add_child(_options_page)

	_info = VBoxContainer.new()
	_info.add_theme_constant_override("separation", 6)
	_info.visible = false
	_options_page.add_child(_info)

	_choices = VBoxContainer.new()
	_choices.add_theme_constant_override("separation", 8)
	_choices.visible = false
	_options_page.add_child(_choices)

	_texts = VBoxContainer.new()
	_texts.add_theme_constant_override("separation", 8)
	_texts.visible = false
	_options_page.add_child(_texts)

	_tuning = VBoxContainer.new()
	_tuning.add_theme_constant_override("separation", 2)
	_tuning.visible = false
	_options_page.add_child(_tuning)

	_debug_page = MenuStyle.vbox(8)
	_debug_page.visible = false
	vbox.add_child(_debug_page)
	_debug_actions = MenuStyle.vbox(8)
	_debug_page.add_child(_debug_actions)
	_debug_rows = DebugRows.new()
	_debug_rows.label_width = DEBUG_LABEL_WIDTH
	_debug_page.add_child(_debug_rows)


func _tab_button(text: String, group: ButtonGroup) -> Button:
	var b := MenuStyle.row_button(text, 18, 0, 40, false)
	b.toggle_mode = true
	b.button_group = group
	_tab_bar.add_child(b)
	return b


## Offer the Debug tab (an object answering debug_state()), or take it away.
func enable_debug(on: bool) -> void:
	if _tab_bar == null:
		return
	_tab_bar.visible = on
	if not on:
		show_debug_tab(false)


## Show the Debug tab's page (true) or the Options page.
func show_debug_tab(on: bool) -> void:
	if _debug_page == null:
		return
	on = on and _tab_bar.visible
	if _debug_page.visible == on:
		return
	_debug_page.visible = on
	_options_page.visible = not on
	# Both written: set_pressed_no_signal does not release the group's other button.
	_debug_tab.set_pressed_no_signal(on)
	_options_tab.set_pressed_no_signal(not on)
	print("[ObjectOptions2D] %s tab" % ("Debug" if on else "Options"))


func is_debug_shown() -> bool:
	return _debug_page != null and _debug_page.visible


## The Debug tab's buttons: rows of {caption, items, note}, each item a plain
## button (not a choice: a press is an action, nothing stays down).
func set_debug_actions(rows: Array) -> void:
	if _debug_actions == null:
		return
	for child: Node in _debug_actions.get_children():
		_debug_actions.remove_child(child)
		child.queue_free()
	for r in rows.size():
		var row: Dictionary = rows[r]
		var box := MenuStyle.vbox(4)
		box.add_child(MenuStyle.label(str(row.get("caption", "")), 13, COLOR_CAPTION))
		var buttons := MenuStyle.hbox(6)
		var items: Array = row.get("items", [])
		for i in items.size():
			var b := MenuStyle.row_button(str(items[i]), 16, 0, 44, false)
			b.pressed.connect(func() -> void: debug_action.emit(r, i))
			buttons.add_child(b)
		box.add_child(buttons)
		var note := str(row.get("note", ""))
		if not note.is_empty():
			var l := MenuStyle.label(note, 13, COLOR_CAPTION)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			box.add_child(l)
		_debug_actions.add_child(box)
	_debug_actions.visible = not rows.is_empty()


## The Debug tab's facts, [[section, [[label, value], ...]], ...] (DebugRows).
func set_debug(sections: Array) -> void:
	if _debug_rows != null:
		_debug_rows.show_sections(sections)


## The Debug tab's rows widget (suites read its values).
func debug_rows() -> DebugRows:
	return _debug_rows


func populate(title: String) -> void:
	if _title != null:
		_title.text = title


## Show `rows`, each a [caption, text] pair, under the title. The text wraps
## anywhere rather than at spaces: the longest of these is a path, and its file
## name, at the end, is the part worth reading. The labels are kept and
## rewritten, because some of this moves while the menu is up (a tape's place).
func set_info(rows: Array) -> void:
	if _info == null:
		return
	while _info.get_child_count() > rows.size():
		var gone := _info.get_child(_info.get_child_count() - 1)
		_info.remove_child(gone)
		gone.queue_free()
	while _info.get_child_count() < rows.size():
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		row.add_child(MenuStyle.label("", 13, COLOR_CAPTION))
		var text := MenuStyle.label("", 15, COLOR_INFO)
		text.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		row.add_child(text)
		_info.add_child(row)
	for i in rows.size():
		var pair: Array = rows[i]
		var row := _info.get_child(i)
		(row.get_child(0) as Label).text = str(pair[0])
		(row.get_child(1) as Label).text = str(pair[1])
	_info.visible = not rows.is_empty()


## Show `rows`, each one choice the object offers: a caption, a row of buttons
## (`items`, the `selected` one down) and, if it has one, a `note` under them. A row's `kind` picks
## another widget: "toggle" (a switch for [On, Off]) or "dropdown" (a combo list of `items`). A
## press says which row and item (choice_made); the object's answer comes back
## as the next set_choices.
func set_choices(rows: Array) -> void:
	if _choices == null:
		return
	for child: Node in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()
	for r in rows.size():
		var row: Dictionary = rows[r]
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 4)
		var items: Array = row.get("items", [])
		match str(row.get("kind", "")):
			"toggle":
				# A switch, caption on the left: `items` are [On, Off] and `selected` the one showing, so a switch reports
				# item 0 when it is turned on and item 1 when it is turned off.
				var on := int(row.get("selected", 1)) == 0
				var line := HBoxContainer.new()
				line.add_theme_constant_override("separation", 8)
				var cap := MenuStyle.label(str(row.get("caption", "")), 16, COLOR_INFO)
				cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				line.add_child(cap)
				line.add_child(VRToggle.create(on, func(now_on: bool) -> void: choice_made.emit(r, 0 if now_on else 1)))
				box.add_child(line)
			"dropdown":
				# A combo: the list opens inline (a PopupMenu cannot be clicked inside a VR panel, vr_dropdown.gd) and a pick says
				# its item's index. The item showing is `selected`.
				var options: Array = []
				for i in items.size():
					options.append([str(items[i]), i])
				var drop := VRDropdown.create(str(row.get("caption", "")), options, int(row.get("selected", 0)), 1, Vector2(220, 44), 16)
				drop.item_selected.connect(func(id: Variant) -> void: choice_made.emit(r, int(id)))
				box.add_child(drop)
			_:
				box.add_child(MenuStyle.label(str(row.get("caption", "")), 13, COLOR_CAPTION))
				var buttons := MenuStyle.hbox(6)
				var group := ButtonGroup.new()
				for i in items.size():
					var b := MenuStyle.row_button(str(items[i]), 18, 0, 44, false)
					b.toggle_mode = true
					b.button_group = group
					b.button_pressed = i == int(row.get("selected", -1))
					b.pressed.connect(func() -> void: choice_made.emit(r, i))
					buttons.add_child(b)
				box.add_child(buttons)
		var note := str(row.get("note", ""))
		if not note.is_empty():
			var l := MenuStyle.label(note, 13, COLOR_CAPTION)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			box.add_child(l)
		_choices.add_child(box)
	_choices.visible = not rows.is_empty()


## Show `rows`, each a text the player writes: [{caption, text, max}]. The fields are kept while the rows keep their shape, and a
## field being typed in is never rewritten under the cursor. A commit says which row and what it holds (text_committed).
func set_texts(rows: Array) -> void:
	if _texts == null:
		return
	while _texts.get_child_count() > rows.size():
		var gone := _texts.get_child(_texts.get_child_count() - 1)
		_texts.remove_child(gone)
		gone.queue_free()
	while _texts.get_child_count() < rows.size():
		var r := _texts.get_child_count()
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 4)
		box.add_child(MenuStyle.label("", 13, COLOR_CAPTION))
		var edit := LineEdit.new()
		edit.custom_minimum_size = Vector2(0, 40)
		edit.add_theme_font_size_override("font_size", 18)
		edit.text_submitted.connect(func(t: String) -> void:
			text_committed.emit(r, t)
			edit.release_focus())
		edit.focus_exited.connect(func() -> void: text_committed.emit(r, edit.text))
		box.add_child(edit)
		_texts.add_child(box)
	for i in rows.size():
		var row: Dictionary = rows[i]
		var box := _texts.get_child(i)
		(box.get_child(0) as Label).text = str(row.get("caption", ""))
		var edit := box.get_child(1) as LineEdit
		edit.max_length = int(row.get("max", 0))
		if not edit.has_focus() and edit.text != str(row.get("text", "")):
			edit.text = str(row.get("text", ""))
	_texts.visible = not rows.is_empty()


## Rebuild the rope tuning section for `rope`, or take it away for null.
func set_tuning(rope: VerletRope) -> void:
	if _tuning == null:
		return
	for child: Node in _tuning.get_children():
		_tuning.remove_child(child)
		child.queue_free()
	if rope != null:
		RopeTuning.build(_tuning, rope)
	_tuning.visible = rope != null


## How many pixels of the page the rope tuning section takes, 0 when it is off.
func tuning_height() -> float:
	if _tuning == null or not _tuning.visible:
		return 0.0
	return _tuning.size.y + float((_tuning.get_parent() as VBoxContainer)
			.get_theme_constant("separation"))


## How tall the page has to be to show all of it, in pixels. Only right once the
## layout has run: a wrapped label measures itself at the width it was last given.
func content_height() -> float:
	return _panel.get_combined_minimum_size().y if _panel != null else 0.0
