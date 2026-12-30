## MenuSettingGrid — a settings page as titled groups of rows, two groups across.
##
## A page of settings was one row a setting, each the full width of the panel:
## a switch at the far end of a meter of nothing, six settings to a screen, and
## nothing to say which of them belong together. Laid out here a page reads the
## way a phone's or a console's settings do:
##
##   VIEW                              AUDIO
##   ┌───────────────────────────┐     ┌───────────────────────────┐
##   │ Field of View   ──●── 75° │     │ Spatial Audio          ◉  │
##   │ Zoom            ●──── 1×  │     │ Microphone             ◉  │
##   │ Height Offset   ──●─ -0.3 │     │ Input            Default ⌄│
##   └───────────────────────────┘     └───────────────────────────┘
##
## One soft panel a GROUP, not a box a setting; one line a setting, its name on
## the left and its control on the right, so the controls line up down the
## panel's edge; a hairline between rows; a short heading over each group.
##
## The page is still BUILT the ordinary way, a VBox of rows, and `arrange` lays
## it out afterwards:
##
##   MenuStyle.section(vbox, "View")          # a group starts here
##   MenuStyle.menu_slider_row(vbox, ...)
##   vbox.add_child(MenuStyle.hint("..."))    # small print under that row
##   MenuSettingGrid.arrange(vbox)
##
## A group starts at a `section`, at a MenuStyle.header, or -- on a page that
## names no sections -- at a rule. A group that holds only settings and their
## small print is narrow and stands beside another; one that holds anything
## else (a text field, a row of buttons, a list) takes the page's width.
##
## Everything is MOVED, never rebuilt, so whatever a view holds on to (a
## switch, a slider, a row it hides and shows) is the same node afterwards. A
## row the view hides takes its line with it, and a group with nothing showing
## is not drawn.
##
## The panel can be dragged from 800 to 2000 logical pixels wide, so the number
## of columns is the page's to decide as it is resized: one where two would
## squeeze a name against its control, three where there is the room.
##
## Only in a theme with the `setting_groups` flag; RetroXR Classic keeps its rows.
class_name MenuSettingGrid
extends RefCounted

## Marks a control as one setting. Set by MenuStyle's row builders.
const META_SETTING := &"menu_setting"
## Marks small print (MenuStyle.hint).
const META_HINT := &"menu_hint"
## Marks a group's start and carries its title (MenuStyle.section).
const META_SECTION := &"menu_section"
## Marks a heading (MenuStyle.header): a group starts there, titled by its text.
const META_HEADER := &"menu_header"

## A wrapped label asks for no more than this, so one long name cannot push its
## column wider than the other.
const LABEL_MIN_WIDTH := 96.0
## A row is the laser's target for its switch, so it is never shorter than this.
const ROW_HEIGHT := 50
const ROW_PAD_Y := 5
const HINT_LINES := 2
## The narrowest a column of groups may be: a name, a slider and its value.
const COLUMN_MIN_WIDTH := 400.0
const COLUMNS_MAX := 3


static func mark(control: Control) -> void:
	control.set_meta(META_SETTING, true)


static func mark_hint(label: Label) -> void:
	label.set_meta(META_HINT, true)


static func mark_header(label: Label) -> void:
	label.set_meta(META_HEADER, true)


static func enabled() -> bool:
	return MenuTheme.flag(&"setting_groups")


static func is_setting(node: Node) -> bool:
	return node is VRDropdown or node.has_meta(META_SETTING) or _switch_of(node) != null


## The switch a row ends in, for a row that is a name and a switch -- which is
## a setting however it was built (several views lay that row out by hand).
static func _switch_of(node: Node) -> VRToggle:
	if node is HBoxContainer and node.get_child_count() >= 2:
		return node.get_child(node.get_child_count() - 1) as VRToggle
	return null


## Lay `page`'s rows out as groups. Does nothing in a theme without setting
## groups. Call once, after the page is built.
static func arrange(page: BoxContainer) -> void:
	if not enabled():
		return
	var groups := _read(page)
	if groups.is_empty():
		return
	var rows := 0
	# A band is a run of narrow groups, shared out over columns; a wide group
	# ends the band and takes the page's width.
	var bands: Array = []
	var band := {}
	for group: Dictionary in groups:
		var items: Array = group["items"]
		if items.is_empty():
			continue
		rows += items.size()
		var block := _group(group)
		if bool(group["wide"]):
			band = {}
			page.add_child(block)
			continue
		if band.is_empty():
			band = {"box": _band(), "blocks": [], "weights": [], "columns": 0}
			bands.append(band)
			page.add_child(band["box"])
		(band["blocks"] as Array).append(block)
		(band["weights"] as Array).append(items.size() + 2)
	print("[Menu] %s: %d rows in %d groups" % [_page_name(page), rows, groups.size()])
	if bands.is_empty():
		return
	var scroll := page.get_parent() as ScrollContainer
	var fit := func() -> void:
		var columns := _columns_for(scroll)
		for b: Dictionary in bands:
			_share_out(b, columns)
	if scroll != null:
		scroll.resized.connect(fit)
	fit.call()


## How many columns of groups fit across `scroll`. Measured from the scroll,
## never from the columns: their width follows their content's, and reading it
## back to choose their number latches on the first wide measurement.
static func _columns_for(scroll: ScrollContainer) -> int:
	if scroll == null or scroll.size.x <= 0.0:
		return 2
	var avail := scroll.size.x
	var bar := scroll.get_v_scroll_bar()
	if bar != null:
		avail -= bar.get_combined_minimum_size().x
	var gap := float(MenuTheme.metric(&"gap") + 4)
	return clampi(int(floor((avail + gap) / (COLUMN_MIN_WIDTH + gap))), 1, COLUMNS_MAX)


## Share a band's groups out over `columns` columns, each group to whichever
## column is shortest so far, in the order the page was written.
static func _share_out(band: Dictionary, columns: int) -> void:
	var blocks: Array = band["blocks"]
	columns = mini(columns, blocks.size())
	if columns == int(band["columns"]):
		return
	band["columns"] = columns
	var box := band["box"] as HBoxContainer
	for block: Control in blocks:
		if block.get_parent() != null:
			block.get_parent().remove_child(block)
	for old: Node in box.get_children():
		box.remove_child(old)
		old.queue_free()
	var heights: Array[int] = []
	for i in columns:
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		column.add_theme_constant_override("separation", MenuTheme.metric(&"gap") + 6)
		box.add_child(column)
		heights.append(0)
	for i in blocks.size():
		var side := 0
		for c in columns:
			if heights[c] < heights[side]:
				side = c
		box.get_child(side).add_child(blocks[i])
		heights[side] += int((band["weights"] as Array)[i])


static func _page_name(page: Node) -> String:
	var parent := page.get_parent()
	return str(parent.name) if parent is ScrollContainer else str(page.name)


## The page as groups, in order: {title, items: [{control, hint}], wide}. Every
## row is taken off the page as it is read; rules, headings and section marks
## stay behind, hidden.
static func _read(page: BoxContainer) -> Array:
	var named := false
	for child: Node in page.get_children():
		if child.has_meta(META_SECTION) or child.has_meta(META_HEADER):
			named = true
			break
	var groups: Array = []
	var current := {}
	for child: Node in page.get_children():
		var control := child as Control
		if control == null:
			continue
		if child.has_meta(META_SECTION) or child.has_meta(META_HEADER):
			var title := str(child.get_meta(META_SECTION)) if child.has_meta(META_SECTION) \
				else (child as Label).text
			current = {"title": title, "items": [], "wide": false}
			groups.append(current)
			control.visible = false
			continue
		if child is HSeparator:
			control.visible = false
			if not named:
				current = {}
			continue
		# A bare spacer: the groups' own gaps do that job.
		if child.get_class() == "Control" and child.get_child_count() == 0 \
				and child.get_script() == null:
			control.visible = false
			continue
		if current.is_empty():
			current = {"title": "", "items": [], "wide": false}
			groups.append(current)
		var items: Array = current["items"]
		if child.has_meta(META_HINT) and not items.is_empty() \
				and (items.back() as Dictionary)["hint"] == null \
				and is_setting((items.back() as Dictionary)["control"]):
			(items.back() as Dictionary)["hint"] = control
		else:
			items.append({"control": control, "hint": null})
			if not is_setting(child) and not child.has_meta(META_HINT):
				current["wide"] = true
		page.remove_child(control)
	return groups


static func _band() -> HBoxContainer:
	var box := HBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", MenuTheme.metric(&"gap") + 4)
	return box


## One group: its heading, and a panel of its rows.
static func _group(group: Dictionary) -> VBoxContainer:
	var block := VBoxContainer.new()
	block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	block.add_theme_constant_override("separation", 6)
	var title := str(group["title"]).strip_edges()
	if not title.is_empty():
		var heading := Label.new()
		heading.text = title.to_upper()
		heading.theme_type_variation = &"GroupLabel"
		heading.clip_text = true
		block.add_child(heading)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"Group"
	block.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 0)
	panel.add_child(rows)
	var holders: Array[Control] = []
	for item: Dictionary in group["items"]:
		var holder := _row(item["control"], item["hint"], holders.is_empty())
		rows.add_child(holder)
		holders.append(holder)
	# Nothing showing (every row is for a headset, say): no empty panel.
	var sync := func() -> void:
		var any := false
		for holder: Control in holders:
			any = any or holder.visible
		block.visible = any
	for holder: Control in holders:
		holder.visibility_changed.connect(sync)
	sync.call()
	return block


## A row's panel, shown and hidden with the control in it. The checks are the
## row's OWN method, so one still queued as the menu closes goes with the row: as
## a lambda it outlived it, and every quit logged 234 "Lambda capture was freed".
class Row extends PanelContainer:
	var _control: Control = null
	## A list the view fills in later (a scan's results): no row while empty.
	var _is_list := false

	func follow(control: Control) -> void:
		_control = control
		_is_list = control is BoxContainer and not MenuSettingGrid.is_setting(control)
		control.visibility_changed.connect(_sync)
		if _is_list:
			# Deferred: a child on its way out is still counted as it says so.
			control.child_entered_tree.connect(_sync.unbind(1), CONNECT_DEFERRED)
			control.child_exiting_tree.connect(_sync.unbind(1), CONNECT_DEFERRED)
		_sync()

	func _sync() -> void:
		if not is_instance_valid(_control):
			return
		var shown := _control.visible and (not _is_list or _control.get_child_count() > 0)
		if visible != shown:
			visible = shown


## One row of a group: the control (and its small print) with the group's
## padding, and a hairline over every row but the first.
static func _row(control: Control, hint: Control, first: bool) -> Row:
	var holder := Row.new()
	holder.theme_type_variation = &"GroupRowFirst" if first else &"GroupRow"
	holder.visible = control.visible
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.custom_minimum_size.y = ROW_HEIGHT - ROW_PAD_Y * 2
	holder.add_child(column)
	column.add_child(control)
	if is_setting(control):
		control.custom_minimum_size.y = 0
	if hint != null:
		# The row's description is read off the bar at the foot of the page
		# while the row is pointed at (MenuHintBar), and nowhere else: under the
		# row as well it was the same sentence twice, and cost every row a line
		# or two. The label is kept (the view may rewrite or hide it), out of
		# sight in a holder that takes no room.
		var store := Control.new()
		store.name = "HintStore"
		store.visible = false
		column.add_child(store)
		store.add_child(hint)
		MenuHintBar.describe_from(holder, hint as Label)
	if control is VRDropdown:
		(control as VRDropdown).inline()
	var sw := _switch_of(control)
	if sw != null:
		# The whole row flips it: a small switch is right for the eye and too
		# small a target for a laser.
		MenuStyle.press_anywhere(holder, sw)
	_floor_labels(control, holder, hint)
	holder.follow(control)
	return holder


## A label that takes its row's slack will be wrapped (MenuWrap, as it enters
## the tree), and a wrapped label asks for up to 320 px unless it already has a
## floor: that is most of a column. Give it a row's floor instead.
static func _floor_labels(control: Control, holder: Control, hint: Control) -> void:
	for node: Node in control.find_children("*", "Label", true, false):
		var label := node as Label
		var parent := label.get_parent()
		# A switch's own ON / OFF, a clipped caption: not text that wraps.
		if label.clip_text or parent is VRToggle or not (parent is BoxContainer):
			continue
		# Small print the view wrapped itself (a setting's subtitle).
		if label != hint and label.autowrap_mode != TextServer.AUTOWRAP_OFF \
				and label.get_theme_font_size("font_size") <= MenuTheme.metric(&"hint_font") + 1:
			# A subtitle the view built into the row: on the bar, not also here.
			if not holder.has_meta(MenuHintBar.META_SOURCE):
				MenuHintBar.describe_from(holder, label)
			label.set_meta(MenuHintBar.META_STOWED, true)
			label.visible = false
			continue
		label.custom_minimum_size.x = LABEL_MIN_WIDTH \
			if label.custom_minimum_size.x <= 0.0 \
			else minf(label.custom_minimum_size.x, LABEL_MIN_WIDTH)
