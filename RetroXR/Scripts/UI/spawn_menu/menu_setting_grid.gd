## MenuSettingGrid — a settings page as a grid of cards instead of one tall column.
##
## A page of settings was one row a setting, each the full width of the panel:
## a switch at the far right of 1000 px of nothing, a slider a meter long, and
## five settings to a screen. Most settings need a third of that width. So once
## a page has been built the ordinary way (a VBox of rows), `arrange` gathers
## each run of settings into a grid of cards, three across:
##
##   var vbox := MenuStyle.vbox(14)
##   ... MenuStyle.menu_switch_row(vbox, ...), VRDropdown.create(...) ...
##   MenuSettingGrid.arrange(vbox)
##
## What counts as a setting is what MenuStyle's row builders made (they mark
## it) and a VRDropdown. Anything else -- a heading, a paragraph of hint, a
## row of buttons, a text field -- keeps the full width and ends the run, so a
## page still reads top to bottom in the order it was written. A rule between
## settings is dropped and does not end the run: the cards' own edges do that job.
##
## The controls are MOVED, never rebuilt, so whatever a view holds on to (the
## switch, the slider, its labels) is the same node afterwards. A setting the
## view hides takes its card with it.
##
## Only in a theme with the `setting_cards` flag; RetroXR Classic keeps its rows.
class_name MenuSettingGrid
extends RefCounted

## Marks a control as one setting. Set by MenuStyle's row builders.
const META_SETTING := &"menu_setting"
## A wrapped label in a card asks for no more than this, so one long name
## cannot push its column wider than the others.
const LABEL_MIN_WIDTH := 96.0


## Marks a hint (MenuStyle.hint). One written straight after a setting goes into
## that setting's card: two lines of it, the whole of it as the card's tooltip.
const META_HINT := &"menu_hint"
const HINT_LINES := 2


static func mark_hint(label: Label) -> void:
	label.set_meta(META_HINT, true)


## Mark `control` as one setting, to be laid out as a card.
static func mark(control: Control) -> void:
	control.set_meta(META_SETTING, true)


static func is_setting(node: Node) -> bool:
	return node is VRDropdown or node.has_meta(META_SETTING) or _switch_of(node) != null


## The switch a row ends in, for a row that is a name and a switch -- which is
## a setting however it was built (several views lay that row out by hand).
static func _switch_of(node: Node) -> VRToggle:
	if node is HBoxContainer and node.get_child_count() >= 2:
		return node.get_child(node.get_child_count() - 1) as VRToggle
	return null


## Gather each run of settings among `page`'s children into a grid of cards.
## Does nothing in a theme without setting cards. Call once, after the page is built.
static func arrange(page: BoxContainer, columns := 3) -> void:
	if not MenuTheme.flag(&"setting_cards"):
		return
	var run: Array[Control] = []
	# setting -> the hint written under it.
	var hints := {}
	var cards := 0
	for child: Node in page.get_children():
		if is_setting(child):
			run.append(child as Control)
			continue
		if child.has_meta(META_HINT) and not run.is_empty() and not hints.has(run.back()):
			hints[run.back()] = child
			continue
		if child is HSeparator:
			# A rule between two settings is dropped and the run goes on through
			# it, so one page is one grid whose columns line up all the way down.
			(child as HSeparator).visible = false
			continue
		cards += _flush(page, run, hints, columns)
	cards += _flush(page, run, hints, columns)
	_even_columns(page, columns)
	if cards > 0:
		print("[Menu] %s: %d settings laid out as cards" % [_page_name(page), cards])


## Make every card one column wide, exactly. A grid shares out only what is
## LEFT after each column's minimum, so a column holding one long name came out
## wider than its neighbors. The width is taken from the page's scroll, never
## from the grid: a grid's own width follows its cards', and reading it back to
## size them latches on the first wide measurement.
static func _even_columns(page: BoxContainer, columns: int) -> void:
	var scroll := page.get_parent() as ScrollContainer
	if scroll == null:
		return
	var fit := func() -> void:
		var avail := scroll.size.x
		var bar := scroll.get_v_scroll_bar()
		if bar != null:
			avail -= bar.get_combined_minimum_size().x
		var sep := float(MenuTheme.metric(&"gap"))
		var width := floorf((avail - sep * (columns - 1)) / columns)
		if width <= 0.0:
			return
		for child: Node in page.get_children():
			if not (child is GridContainer and child.has_meta(&"menu_setting_grid")):
				continue
			for card: Node in child.get_children():
				(card as Control).custom_minimum_size.x = width
	scroll.resized.connect(fit)
	fit.call()


static func _page_name(page: Node) -> String:
	var parent := page.get_parent()
	return str(parent.name) if parent is ScrollContainer else str(page.name)


static func _flush(page: BoxContainer, run: Array[Control], hints: Dictionary, columns: int) -> int:
	if run.is_empty():
		return 0
	var grid := GridContainer.new()
	grid.columns = columns
	grid.set_meta(&"menu_setting_grid", true)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	grid.add_theme_constant_override("h_separation", MenuTheme.metric(&"gap"))
	grid.add_theme_constant_override("v_separation", MenuTheme.metric(&"gap"))
	page.add_child(grid)
	page.move_child(grid, run[0].get_index())
	for control: Control in run:
		page.remove_child(control)
		var hint := hints.get(control) as Label
		if hint != null:
			page.remove_child(hint)
		grid.add_child(_card(control, hint))
	hints.clear()
	var count := run.size()
	run.clear()
	return count


static func _card(control: Control, hint: Label) -> PanelContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = &"Card"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.visible = control.visible
	if hint == null:
		card.add_child(control)
		control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	else:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 4)
		card.add_child(column)
		column.add_child(control)
		column.add_child(hint)
		# The whole sentence is a card's width away from fitting: two lines of
		# it here, all of it on the card's tooltip.
		hint.max_lines_visible = HINT_LINES
		hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		card.tooltip_text = hint.text
	if control is VRDropdown:
		(control as VRDropdown).stack()
	var sw := _switch_of(control)
	if sw != null:
		# As tall as its name, and the whole card flips it: a small switch is
		# right for the eye and too small a target for a laser.
		control.custom_minimum_size.y = 0
		MenuStyle.press_anywhere(card, sw)
	# A label that takes its row's slack will be wrapped (MenuWrap, as it enters
	# the tree), and a wrapped label asks for up to 320 px unless it already has
	# a floor: three of those are wider than the page. Give it a card's floor.
	for node: Node in control.find_children("*", "Label", true, false):
		var label := node as Label
		var parent := label.get_parent()
		# A switch's own ON / OFF, a clipped caption: not text that wraps.
		if label.clip_text or parent is VRToggle or not (parent is BoxContainer):
			continue
		# A line of small print the view wrapped itself (a setting's subtitle):
		# two lines of it, as a hint gets, so one long one cannot make its whole
		# row of cards three times the height of the rest.
		if label != hint and label.autowrap_mode != TextServer.AUTOWRAP_OFF 				and label.get_theme_font_size("font_size") <= MenuTheme.metric(&"hint_font") + 1:
			label.max_lines_visible = HINT_LINES
			label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			if card.tooltip_text.is_empty():
				card.tooltip_text = label.text
		label.custom_minimum_size.x = LABEL_MIN_WIDTH 			if label.custom_minimum_size.x <= 0.0 			else minf(label.custom_minimum_size.x, LABEL_MIN_WIDTH)
	# Hidden by the view (a setting that does not apply here): no empty card.
	control.visibility_changed.connect(func() -> void:
		if is_instance_valid(card) and card.visible != control.visible:
			card.visible = control.visible)
	return card
