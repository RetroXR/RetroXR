## MenuStyle — the spawn menu's palette, and builders for the widgets it makes
## over and over.
##
## The menu builds its whole UI in code, so a sixth of it was widget
## boilerplate: 104 `Label.new()` followed by a font-size override and a colour
## override, 17 hand-rolled rounded stylebox loops, and so on. Those live here
## now, so a view file is the layout and the wiring rather than the ceremony.
##
## Every builder returns exactly what the inline version did — this is a place to
## put the repetition, not an opportunity to restyle. Anything a caller varies
## (action_mode, focus_mode, size flags) is deliberately left to the caller: the
## menu runs in a Viewport2Din3D where those have real consequences, and baking
## one choice in here would apply it to widgets that must not have it.
##
## All static. Never instantiated.
class_name MenuStyle
extends RefCounted

# ── Palette ───────────────────────────────────────────────────────────────────
# The menu theme's colours under the names the menu has always used for them.
# `static var`, not `const`: MenuTheme writes them (refresh) when the theme
# changes, and every `MenuStyle.COLOR_*` read picks up the theme in use. What a
# name MEANS is fixed; a theme only says what colour that is.
static var COLOR_BG: Color
static var COLOR_NAV_ACTIVE: Color
static var COLOR_NAV_INACTIVE: Color
static var COLOR_TITLE: Color
static var COLOR_LICENSE: Color
static var COLOR_DESC: Color
static var COLOR_BTN_DL: Color
## Lighter than COLOR_BTN_DL, which is a button fill and unreadable as text here.
static var COLOR_RECOMMENDED: Color
## Netplay, by strategy, brightest first. Light enough to read as text: the only
## other purple here is the alternate tile fill, which is dark and is not.
static var COLOR_NETPLAY: Color
static var COLOR_NETPLAY_DET: Color
static var COLOR_NETPLAY_LOCK: Color
static var COLOR_BTN_UPD: Color
static var COLOR_BTN_REUP: Color
static var COLOR_BTN_BUSY: Color

# Scrollbar. The track matches the recessed nav chrome; the grabber climbs in
# brightness through hover and drag so the state reads from a metre away.
static var COLOR_SCROLL_TRACK: Color
static var COLOR_SCROLL_GRAB: Color
static var COLOR_SCROLL_GRAB_HI: Color
static var COLOR_SCROLL_GRAB_ON: Color

# Scene view
static var COLOR_SCENE_ACTIVE: Color
static var COLOR_SCENE_INACTIVE: Color
static var COLOR_BTN_SAVE: Color
static var COLOR_BTN_CLEAR: Color
static var COLOR_BTN_LOAD: Color
static var COLOR_SLOT_ACTIVE: Color
static var COLOR_SLOT_NORMAL: Color

# Tiles (SystemGridBrowser, and every grid of things to spawn).
static var COLOR_TILE: Color
static var COLOR_TILE_HOVER: Color
static var COLOR_TILE_ALT: Color
static var COLOR_TILE_ALT_HOVER: Color
static var COLOR_BADGE_HERE: Color

# Status, as text.
static var COLOR_OK: Color
static var COLOR_WARN: Color
static var COLOR_BAD: Color
static var COLOR_PENDING: Color

## The spawn menu's OPTIONS type scale: a setting's name, and what it is set to
## (a slider's readout, a dropdown's choice, a text field's contents).
static var MENU_NAME_SIZE: int = 22
static var MENU_VALUE_SIZE: int = 20

static var _loaded := false


## A page laid out small and drawn `by` times as large has its letters made at that size
## too: Godot makes them at the size they are laid out at, and stretched they are a blur.
static func fine_text(page: Control, by: float) -> void:
	var view := page.get_viewport() as SubViewport if page.is_inside_tree() else null
	if view != null and not is_equal_approx(view.oversampling_override, by):
		view.oversampling_override = by
		print("[Menu] %s: letters made at %.2fx" % [page.name, by])


## Take the palette from the menu theme in use. MenuTheme calls it on every
## change of theme; `_static_init` covers the first read.
static func refresh() -> void:
	_loaded = true
	COLOR_BG = MenuTheme.color(&"bg")
	COLOR_NAV_ACTIVE = MenuTheme.color(&"accent")
	COLOR_NAV_INACTIVE = MenuTheme.color(&"surface")
	COLOR_TITLE = MenuTheme.color(&"text")
	COLOR_LICENSE = MenuTheme.color(&"text_soft")
	COLOR_DESC = MenuTheme.color(&"text_dim")
	COLOR_BTN_DL = MenuTheme.color(&"fill_positive")
	COLOR_RECOMMENDED = MenuTheme.color(&"ok_text")
	COLOR_NETPLAY = MenuTheme.color(&"netplay")
	COLOR_NETPLAY_DET = MenuTheme.color(&"netplay_det")
	COLOR_NETPLAY_LOCK = MenuTheme.color(&"netplay_lock")
	COLOR_BTN_UPD = MenuTheme.color(&"fill_update")
	COLOR_BTN_REUP = MenuTheme.color(&"surface_raised")
	COLOR_BTN_BUSY = MenuTheme.color(&"fill_busy")
	COLOR_SCROLL_TRACK = MenuTheme.color(&"scroll_track")
	COLOR_SCROLL_GRAB = MenuTheme.color(&"scroll_grab")
	COLOR_SCROLL_GRAB_HI = MenuTheme.color(&"scroll_grab_hover")
	COLOR_SCROLL_GRAB_ON = MenuTheme.color(&"scroll_grab_pressed")
	COLOR_SCENE_ACTIVE = MenuTheme.color(&"fill_selected")
	COLOR_SCENE_INACTIVE = MenuTheme.color(&"surface_alt")
	COLOR_BTN_SAVE = MenuTheme.color(&"fill_positive")
	COLOR_BTN_CLEAR = MenuTheme.color(&"fill_danger")
	COLOR_BTN_LOAD = MenuTheme.color(&"fill_info")
	COLOR_SLOT_ACTIVE = MenuTheme.color(&"fill_slot_selected")
	COLOR_SLOT_NORMAL = MenuTheme.color(&"surface")
	COLOR_TILE = MenuTheme.color(&"tile")
	COLOR_TILE_HOVER = MenuTheme.color(&"tile_hover")
	COLOR_TILE_ALT = MenuTheme.color(&"tile_alt")
	COLOR_TILE_ALT_HOVER = MenuTheme.color(&"tile_alt_hover")
	COLOR_BADGE_HERE = MenuTheme.color(&"badge_here")
	COLOR_OK = MenuTheme.color(&"ok_text")
	COLOR_WARN = MenuTheme.color(&"busy")
	COLOR_BAD = MenuTheme.color(&"bad")
	COLOR_PENDING = MenuTheme.color(&"pending")
	MENU_NAME_SIZE = MenuTheme.metric(&"name_font")
	MENU_VALUE_SIZE = MenuTheme.metric(&"value_font")


static func _static_init() -> void:
	if not _loaded:
		# Asking the theme for its id loads it, and loading it calls refresh().
		MenuTheme.active_id()


# ── Builders ──────────────────────────────────────────────────────────────────

## The tinted plate one save sits on — a memory card's or a cartridge's. Defined
## once because the two lists show the same kind of thing and were drifting: one
## had rounded plates with a title and a detail line, the other flat buttons
## holding a single run-on string.
static func save_plate_box() -> StyleBoxFlat:
	var s := rounded(MenuTheme.color(&"plate"), MenuTheme.metric(&"radius"))
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


## A filled box with every corner rounded. StyleBoxFlat has no set-all for corner
## radius the way it does for content margins, so this was written out as a
## four-key loop in seventeen places.
static func rounded(color: Color, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	return s


static func label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


## A section heading inside a view — "DISPLAY", "QUALITY", "MULTIPLAYER (LAN)".
static func header(text: String, font_size := 22) -> Label:
	var l := label(text, font_size, COLOR_TITLE)
	MenuSettingGrid.mark_header(l)
	return l


## Start a group of settings called `title` (MenuSettingGrid). A mark, not a
## heading: it draws nothing itself, and in a theme that lays settings out as
## one column of rows it is not there at all.
static func section(parent: Container, title: String) -> void:
	var mark := Control.new()
	mark.set_meta(MenuSettingGrid.META_SECTION, title)
	mark.visible = false
	parent.add_child(mark)


## The row every panel opens with: its name on the left, a ✕ on the right.
##
## Returned rather than built whole because the middle of the row is not always
## empty — CoreOptions2D puts the running core's name between the two, which is
## why the title can be told not to take the slack. The title Label is the row's
## first child, for the two panels that retitle themselves later.
static func title_row(parent: Container, text: String, font_size := 26,
		title_expands := true) -> HBoxContainer:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var lbl := label(text, font_size, COLOR_TITLE)
	if title_expands:
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)
	return row


## The ✕ that dismisses a panel.
##
## The three knobs are the three ways the panels differ, and each is a real
## difference rather than drift: `padded` surrounds the glyph with spaces to
## give the wide panels a hit area that grows with their taller rows, `square`
## sizes the compact ones as a fixed icon button instead, and a `font_size` of
## 0 leaves the theme's own size alone for the buttons that never overrode it.
static func close_button(row: Container, on_close: Callable, padded := true,
		square := 0.0, font_size := 22) -> Button:
	var btn := Button.new()
	btn.add_theme_font_override("font", MenuIcons.symbols())
	btn.text = ("  %s  " if padded else "%s") % String.chr(MenuIcons.CLOSE)
	if square > 0.0:
		btn.custom_minimum_size = Vector2(square, square)
	if font_size > 0:
		btn.add_theme_font_size_override("font_size", font_size)
	btn.pressed.connect(func() -> void: on_close.call())
	row.add_child(btn)
	return btn


## Explanatory small print under a control. Wraps, because these are sentences.
static func hint(text: String) -> Label:
	var l := label(text, MenuTheme.metric(&"hint_font"), COLOR_DESC)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MenuSettingGrid.mark_hint(l)
	return l


## A menu row's button: a fixed height, a font size, and nothing else assumed.
##
## `width` 0 means "take the row" (the usual list row); a positive width is a
## fixed-size button sitting beside one. `align_left` is what separates a row you
## read from a control you press.
##
## Deliberately does not touch action_mode, focus_mode or `disabled` — same
## reasoning as the rest of this file: the menu runs in a Viewport2Din3D where
## those have consequences the caller owns.
static func row_button(text: String, font_size := 26, width := 0,
					   height := 80, align_left := true) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, height)
	b.add_theme_font_size_override("font_size", font_size)
	if width <= 0:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if align_left:
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	return b


static func spacer(height: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, height)
	return c


## A checkbox sized and wired for a panel that lives on a Viewport2DIn3D.
##
## ACTION_MODE_BUTTON_RELEASE, never PRESS: every click inside a Viewport2DIn3D
## arrives as TWO presses, so a press-mode toggle flips twice and lands back where
## it started. Every panel that hand-rolled a CheckBox had to rediscover that.
static func check(text: String, font_size := 18, height := 38) -> CheckBox:
	var cb := CheckBox.new()
	cb.text = text
	cb.add_theme_font_size_override("font_size", font_size)
	cb.custom_minimum_size = Vector2(0, height)
	cb.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	return cb


## A caption on the left, a VRToggle switch on the right — the shape every
## boolean row in OPTIONS has. Adds the row to `parent` and returns the switch,
## since the row itself is never touched again.
## `tooltip` is on the LABEL rather than the switch, because the name is the
## wider target and the thing a player is reading when they want the
## explanation. Optional: only the rows whose setting is not self-evident from
## its name carry one.
static func switch_row(parent: Container, text: String, initial_on := false,
		font_size := 18, height := 56, tooltip := "") -> VRToggle:
	return _switch_row(parent, text, initial_on, font_size, COLOR_LICENSE,
		height, tooltip)


## The same row at the spawn menu's scale, matching menu_slider_row: every
## setting's name in OPTIONS is the bright TITLE at 22, whatever widget it heads.
static func menu_switch_row(parent: Container, text: String, initial_on := false,
		tooltip := "") -> VRToggle:
	return _switch_row(parent, text, initial_on, MENU_NAME_SIZE, COLOR_TITLE,
		68, tooltip)


static func _switch_row(parent: Container, text: String, initial_on: bool,
		font_size: int, color: Color, height: int, tooltip: String) -> VRToggle:
	var row := HBoxContainer.new()
	# In a group the row is as tall as its name; the group's rows give the air.
	row.custom_minimum_size = Vector2(0, 0 if MenuSettingGrid.enabled() else height)
	row.add_theme_constant_override("separation", 8)
	MenuSettingGrid.mark(row)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.tooltip_text = tooltip
	row.add_child(lbl)

	var sw := VRToggle.create(initial_on)
	row.add_child(sw)
	return sw


## Make all of `area` a way to flip `sw`. A small switch is right for the eye
## and wrong for a laser at arm's length: the target is the whole setting.
##
## On release, like every button here, and once a frame: a press inside a
## Viewport2Din3D has arrived as two before now.
static func press_anywhere(area: Control, sw: BaseButton) -> void:
	area.mouse_filter = Control.MOUSE_FILTER_STOP
	area.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var last := [-1]
	area.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click == null or click.button_index != MOUSE_BUTTON_LEFT or click.pressed:
			return
		if sw.disabled or not Rect2(Vector2.ZERO, area.size).has_point(click.position):
			return
		var frame := Engine.get_process_frames()
		if frame == last[0]:
			return
		last[0] = frame
		sw.button_pressed = not sw.button_pressed)


## A titled slider with its value read out on the right, the shape every options
## panel uses for a continuous setting: name and value on one line, the slider
## on the next.
##
## Returns [slider, value_label, name_label]. The caller owns what the value
## SAYS — the panels format differently ("%.2f", "%d×") and emit different
## signals — so this builds the row and connects nothing. The name label is
## returned because a row can be conditionally inert: the auto-save interval
## dims its own name when the periodic switch is off.
##
## `value_width` is a parameter rather than a constant because the two panels
## that had their own copy of this chose 70 and 80, and quietly restyling either
## is not what sharing the builder is for.
static func slider_row(parent: Container, text: String, minv: float, maxv: float,
		step: float, value_width := 70, font_size := 18, height := 44) -> Array:
	return _slider_row(parent, text, minv, maxv, step, value_width,
		font_size, font_size, COLOR_LICENSE, COLOR_TITLE, height, 8)


## The same row at the spawn menu's scale. The menu is read at arm's length in
## a headset rather than on a panel held in one hand, so it runs larger — and it
## swaps the two colours, leading with the bright TITLE on the setting's name
## because there the name is what the player is scanning for.
##
## A second entry point rather than four more optional arguments on slider_row:
## GDScript has no named arguments, so reaching a tenth parameter means writing
## out the nine before it at every call site.
static func menu_slider_row(parent: Container, text: String, minv: float, maxv: float,
		step: float, value_width := 80) -> Array:
	return _slider_row(parent, text, minv, maxv, step, value_width,
		MENU_NAME_SIZE, MENU_VALUE_SIZE, COLOR_TITLE, COLOR_LICENSE, 48, 10)


static func _slider_row(parent: Container, text: String, minv: float, maxv: float,
		step: float, value_width: int, name_size: int, value_size: int,
		name_color: Color, value_color: Color, height: int, separation: int) -> Array:
	if MenuSettingGrid.enabled():
		return _slider_line(parent, text, minv, maxv, step, name_size, value_size,
			name_color, value_color)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", separation)
	parent.add_child(head)

	var name_lbl := Label.new()
	name_lbl.text = text
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.add_theme_font_size_override("font_size", name_size)
	name_lbl.add_theme_color_override("font_color", name_color)
	head.add_child(name_lbl)

	var val_lbl := Label.new()
	val_lbl.add_theme_font_size_override("font_size", value_size)
	val_lbl.add_theme_color_override("font_color", value_color)
	val_lbl.custom_minimum_size = Vector2(value_width, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(val_lbl)

	var slider := HSlider.new()
	slider.min_value = minv
	slider.max_value = maxv
	slider.step = step
	slider.custom_minimum_size = Vector2(0, height)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(slider)
	return [slider, val_lbl, name_lbl]


## A slider as ONE line, for a group of settings: its name on the left, then the
## slider and its value at the right, where every other row's control is.
static func _slider_line(parent: Container, text: String, minv: float, maxv: float,
		step: float, name_size: int, value_size: int, name_color: Color,
		value_color: Color) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	MenuSettingGrid.mark(row)
	parent.add_child(row)

	var name_lbl := Label.new()
	name_lbl.text = text
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.add_theme_font_size_override("font_size", name_size)
	name_lbl.add_theme_color_override("font_color", name_color)
	row.add_child(name_lbl)

	var slider := HSlider.new()
	slider.min_value = minv
	slider.max_value = maxv
	slider.step = step
	# Taller than it is drawn: the slider's own rect is what a laser must hit.
	slider.custom_minimum_size = Vector2(190, maxi(MenuTheme.metric(&"slider_knob") + 6, 40))
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)

	var val_lbl := Label.new()
	val_lbl.add_theme_font_size_override("font_size", value_size - 2)
	val_lbl.add_theme_color_override("font_color", value_color)
	val_lbl.custom_minimum_size = Vector2(62, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.clip_text = true
	row.add_child(val_lbl)
	return [slider, val_lbl, name_lbl]


## The "float in place" row every pickable device with an options panel carries.
## One builder so the wording, and what the wording promises, is the same on all
## of them — see FloatLock.
static func float_toggle(parent: Container) -> VRToggle:
	var sw := switch_row(parent, "Float in place (ignore gravity)")
	sw.tooltip_text = "Keep this where you put it instead of letting it fall"
	return sw


## The vertical scroll every view's root uses. Horizontal is off throughout: the
## panel is a fixed width and a sideways scroll in VR is a way to lose the UI.
static func vscroll() -> ScrollContainer:
	var s := ScrollContainer.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	fat_vscroll_bar(s)
	return s


## Size the vertical scrollbar as something a laser can actually hit.
##
## Every panel used to ask for this with a `scrollbar_v_width` theme constant,
## which is a Godot 3 name — Godot 4 takes the bar's width from the bar's own
## styleboxes and minimum size, so the override was discarded and the panels drew
## an 8 px bar with an 8 px grabber floor. The spawn panel is 2200 px across
## 1.1 m at ui_scale 2, so one logical pixel is one millimetre: that default is
## an 8 mm x 10 mm target held at arm's length, under the laser's own jitter.
##
## `min_grabber` is PADDING on the grabber box, not a size. ScrollBar adds its
## grabber stylebox's minimum size to the proportional length, so it raises the
## floor without touching the range — which is what the cartridge list needs,
## where 2744 rows come to 274,400 px of content and size the grabber at a
## quarter of a percent of the track, collapsing it onto that floor.
##
## A width or floor below zero takes the theme's (`scroll_width`,
## `scroll_grabber_min`), which is what every caller but a compact panel wants.
static func fat_vscroll_bar(scroll: ScrollContainer, width := -1, min_grabber := -1) -> void:
	var bar := scroll.get_v_scroll_bar()
	if bar == null:
		return
	if width < 0:
		width = MenuTheme.metric(&"scroll_width")
	if min_grabber < 0:
		min_grabber = MenuTheme.metric(&"scroll_grabber_min")
	bar.custom_minimum_size.x = width

	@warning_ignore("integer_division")
	var radius := width / 2
	bar.add_theme_stylebox_override("scroll", _track(COLOR_SCROLL_TRACK, radius, width))
	bar.add_theme_stylebox_override("scroll_focus", _track(COLOR_SCROLL_TRACK, radius, width))
	bar.add_theme_stylebox_override("grabber", _grabber(COLOR_SCROLL_GRAB, radius, min_grabber))
	bar.add_theme_stylebox_override("grabber_highlight", _grabber(COLOR_SCROLL_GRAB_HI, radius, min_grabber))
	bar.add_theme_stylebox_override("grabber_pressed", _grabber(COLOR_SCROLL_GRAB_ON, radius, min_grabber))


## The track. Its side margins are load bearing: ScrollContainer insets its
## content by the bar's THEME minimum width, not by `custom_minimum_size`, so a
## track with no margins gets a 40 px bar drawn straight over the right-hand
## column of tiles. Vertical margins are left alone — those would come off the
## track length instead.
static func _track(color: Color, radius: int, width: int) -> StyleBoxFlat:
	var s := rounded(color, radius)
	s.content_margin_left = width / 2.0
	s.content_margin_right = width / 2.0
	return s


static func _grabber(color: Color, radius: int, min_length: int) -> StyleBoxFlat:
	var s := rounded(color, radius)
	s.content_margin_top = min_length / 2.0
	s.content_margin_bottom = min_length / 2.0
	return s


static func vbox(separation: int, fill := true) -> VBoxContainer:
	var b := VBoxContainer.new()
	if fill:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_constant_override("separation", separation)
	return b


static func hbox(separation: int) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", separation)
	return b


## True when the headset is actually running.
##
## get_viewport().use_xr is false inside the menu's SubViewport even with the
## headset active — only the root window viewport is flagged, by xr_init.gd — so
## this asks OpenXR directly and is correct from any viewport.
static func is_vr_mode() -> bool:
	var xr := XRServer.find_interface("OpenXR")
	return xr != null and xr.is_initialized()


## The root every *_2d options panel puts inside its viewport: a full-rect
## PanelContainer carrying a rounded background, wrapping a MarginContainer.
## Returns the margin, which is what the caller fills.
##
## Ten of the eleven panels built this by hand, identically bar the radius and
## the padding. The eleventh (the dropdown) adds a border and anchors without
## offsets, so it keeps its own and is not forced through a flag.
## An object's menu (a console's, a card's, a TV's, …): the page as the menu draws
## its panels, in the theme in use: its surface, a hairline from its separator, the
## corners of a panel. Every object menu is built on this, so they read as one family
## with the spawn menu and the loading screen.
static func object_panel_root(parent: Node, pad: int) -> MarginContainer:
	var surface := MenuTheme.color_or(&"surface", Color(0.11, 0.118, 0.14))
	surface.a = 0.98
	var margin := panel_root(parent, surface, MenuTheme.panel_radius(), pad + 4)
	var box := (margin.get_parent() as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
	box.border_color = MenuTheme.hairline(surface)
	box.set_border_width_all(1)
	box.anti_aliasing = true
	return margin


static func panel_root(parent: Node, color: Color, radius: int,
		pad: int) -> MarginContainer:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", rounded(color, radius))
	parent.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["margin_top", "margin_bottom", "margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, pad)
	panel.add_child(margin)
	return margin
