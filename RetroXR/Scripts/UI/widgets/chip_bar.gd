## ChipBar — a TabContainer's tabs as ONE row of chips, with room for a second
## row when several tabs are folded under one chip.
##
## TabStrip's pills wrap: ten tabs took two rows of the page and fifteen took
## three, before anything of the page itself was drawn. A chip is as wide as its
## word, the row never wraps (it scrolls sideways if it must), and tabs that
## belong together can share a chip:
##
##   ChipBar.wrap(tabs, {"Media": ["Books", "Videos", "DVDs"]})
##
## shows "Media" in place of those three, and, while one of them is the tab
## showing, a smaller row under the bar to pick among them. The TabContainer is
## untouched: every tab is still a tab, `current_tab` still emits `tab_changed`,
## and code that asks for a tab by its title still finds it.
##
## Call wrap() after every tab has been added, as with TabStrip.
class_name ChipBar
extends VBoxContainer

const SUB_HEIGHT := 42
const SUB_FONT := 18

var _tabs: TabContainer = null
## group name -> Array of the tab titles under it.
var _groups: Dictionary = {}
## tab title -> group name, for the titles that are in one.
var _group_of: Dictionary = {}
var _row: HBoxContainer = null
var _row_scroll: ScrollContainer = null
var _sub_row: HBoxContainer = null
var _sub_scroll: ScrollContainer = null
## The second row with its arrows: what is shown and hidden.
var _sub_holder: Control = null
## chip key (a tab title, or a group name) -> Button.
var _chips: Dictionary = {}
## The group whose members the second row is showing, or "".
var _sub_group := ""
## group name -> the member last shown, so its chip goes back to it.
var _last_in_group: Dictionary = {}


## Hide `tabs`' own bar and return a VBox holding the chips above it.
static func wrap(tabs: TabContainer, groups: Dictionary = {}) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", MenuTheme.metric(&"gap"))
	var bar := ChipBar.new()
	bar._build(tabs, groups)
	box.add_child(bar)
	tabs.tabs_visible = false
	box.add_child(tabs)
	return box


func _build(tabs: TabContainer, groups: Dictionary) -> void:
	_tabs = tabs
	_groups = groups
	for group: String in groups:
		for title: String in groups[group]:
			_group_of[title] = group
	add_theme_constant_override("separation", 6)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_row_scroll = _strip()
	_row = _row_scroll.get_child(0) as HBoxContainer
	add_child(_with_arrows(_row_scroll, MenuTheme.metric(&"chip_height")))
	_sub_scroll = _strip()
	_sub_row = _sub_scroll.get_child(0) as HBoxContainer
	_sub_holder = _with_arrows(_sub_scroll, SUB_HEIGHT)
	_sub_holder.visible = false
	add_child(_sub_holder)

	var seen_groups := {}
	for i in tabs.get_tab_count():
		if tabs.is_tab_hidden(i):
			continue
		var title := tabs.get_tab_title(i)
		var group := str(_group_of.get(title, ""))
		if group.is_empty():
			var idx := i
			_row.add_child(_chip(title, title, tabs.get_tab_icon(i), false,
				func() -> void: _tabs.current_tab = idx))
		elif not seen_groups.has(group):
			# The group's chip stands where its first member was.
			seen_groups[group] = true
			var g := group
			_row.add_child(_chip(group, group, null, false, func() -> void: _open_group(g)))

	tabs.tab_changed.connect(func(_i: int) -> void: _refresh())
	_refresh()


## One row: an HBox that never wraps, in a scroll with no bar of its own (the
## thumbstick scrolls pages; a chip row that overflows follows the chip chosen).
func _strip() -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	scroll.add_child(row)
	return scroll


## `scroll` between two arrows that show only while the row is wider than the
## panel. A chip off the edge has to be reachable by a laser, and a laser
## cannot drag a row sideways: the panel can be made too narrow for eight chips.
func _with_arrows(scroll: ScrollContainer, height: int) -> HBoxContainer:
	var holder := HBoxContainer.new()
	holder.add_theme_constant_override("separation", 4)
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var arrows: Array[Button] = []
	for glyph: int in [MenuIcons.BACK, MenuIcons.FOLDED]:
		var btn := Button.new()
		btn.theme_type_variation = &"QuietButton"
		btn.add_theme_font_override("font", MenuIcons.symbols())
		btn.add_theme_font_size_override("font_size", 22)
		btn.text = String.chr(glyph)
		btn.custom_minimum_size = Vector2(height, height)
		btn.focus_mode = Control.FOCUS_NONE
		btn.visible = false
		arrows.append(btn)
	var step := func(way: int) -> void:
		scroll.scroll_horizontal += way * int(maxf(scroll.size.x * 0.6, 120.0))
	arrows[0].pressed.connect(func() -> void: step.call(-1))
	arrows[1].pressed.connect(func() -> void: step.call(1))
	holder.add_child(arrows[0])
	holder.add_child(scroll)
	holder.add_child(arrows[1])
	var row := scroll.get_child(0) as Control
	# Asked of the HOLDER's width, which the arrows cannot change: asking the
	# scroll would flicker, each arrow shown narrowing it and hidden widening it.
	var sync := func() -> void:
		# Deferred once at build, and a view can be freed before that frame ends.
		if not is_instance_valid(row) or not is_instance_valid(holder):
			return
		var over := row.get_combined_minimum_size().x > holder.size.x + 1.0
		for btn: Button in arrows:
			btn.visible = over
	holder.resized.connect(sync)
	row.minimum_size_changed.connect(sync)
	sync.call_deferred()
	return holder


func _chip(key: String, text: String, icon: Texture2D, sub: bool, on_press: Callable) -> Button:
	var btn := plain_chip(text, icon, sub)
	# Release mode, and the bar sets which chip is on: a Viewport2Din3D click can
	# arrive as two presses, which would toggle a self-toggling chip back off.
	btn.pressed.connect(func() -> void: on_press.call())
	_chips[("sub:" if sub else "") + key] = btn
	return btn


## One chip as the bar draws it, for a row of them that is not a TabContainer's
## (the Books tab's two sources). Whoever makes it says which is on
## (`set_pressed_no_signal`), as the bar does for its own.
static func plain_chip(text: String, icon: Texture2D = null, sub := false) -> Button:
	var btn := Button.new()
	btn.theme_type_variation = &"Chip"
	btn.text = text
	btn.toggle_mode = true
	btn.focus_mode = Control.FOCUS_NONE
	var height := SUB_HEIGHT if sub else MenuTheme.metric(&"chip_height")
	btn.custom_minimum_size = Vector2(0, height)
	if sub:
		btn.add_theme_font_size_override("font_size", SUB_FONT)
	if icon != null:
		# NOT expand_icon: an expanded icon is left out of the button's minimum
		# size, and a chip is only as wide as its word, so the RomM and Kavita
		# logos were drawn zero pixels wide. icon_max_width alone scales the logo
		# to the chip's height, and the chip grows to hold it.
		btn.icon = icon
		btn.add_theme_constant_override("icon_max_width", height - 12)
		btn.add_theme_constant_override("h_separation", 8)
	return btn


## A tab's own chip, null for one that is under a group's or was hidden when the bar was built.
func chip_of(title: String) -> Button:
	return _chips.get(title) as Button


## A group's chip: go to the member last shown under it, or its first.
func _open_group(group: String) -> void:
	var want := str(_last_in_group.get(group, ""))
	var first := -1
	for i in _tabs.get_tab_count():
		if _tabs.is_tab_hidden(i) or str(_group_of.get(_tabs.get_tab_title(i), "")) != group:
			continue
		if first < 0:
			first = i
		if _tabs.get_tab_title(i) == want:
			_tabs.current_tab = i
			return
	if first >= 0:
		_tabs.current_tab = first
	_refresh()


func _show_sub_row(group: String) -> void:
	if group == _sub_group:
		return
	_sub_group = group
	for child: Node in _sub_row.get_children():
		_chips.erase("sub:" + (child as Button).text)
		_sub_row.remove_child(child)
		child.queue_free()
	_sub_holder.visible = not group.is_empty()
	if group.is_empty():
		return
	for i in _tabs.get_tab_count():
		var title := _tabs.get_tab_title(i)
		if _tabs.is_tab_hidden(i) or str(_group_of.get(title, "")) != group:
			continue
		var idx := i
		_sub_row.add_child(_chip(title, title, _tabs.get_tab_icon(i), true,
			func() -> void: _tabs.current_tab = idx))


func _refresh() -> void:
	if not is_instance_valid(_tabs) or _tabs.get_tab_count() == 0:
		return
	var current := _tabs.get_tab_title(_tabs.current_tab)
	var group := str(_group_of.get(current, ""))
	if not group.is_empty():
		_last_in_group[group] = current
	_show_sub_row(group)
	var on_key := group if not group.is_empty() else current
	for key: String in _chips:
		var btn := _chips[key] as Button
		var on := key == on_key or key == "sub:" + current
		btn.set_pressed_no_signal(on)
		if on:
			_follow.call_deferred(btn)


## Bring the chosen chip into view on a row that overflows.
func _follow(btn: Button) -> void:
	# Deferred: by now the second row may have been rebuilt, and this chip with it.
	if not is_instance_valid(btn) or btn.get_parent() == null:
		return
	var scroll := btn.get_parent().get_parent() as ScrollContainer
	if scroll != null and scroll.is_visible_in_tree():
		scroll.ensure_control_visible(btn)
