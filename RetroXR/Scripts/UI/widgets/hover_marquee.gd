## HoverMarquee — a name too long for its Button or Label slides past while it
## is pointed at, where it otherwise ends in "...".
##
## A child of the control whose text it is (the HOST). It never touches the
## host's text or layout: while it runs it blanks the host's own text COLORS
## and draws the same string itself, clipped to the host's text area and moved
## left until the end has been read, then back. At rest it draws nothing and
## the host is exactly as it was, ellipsis and all.
##
## Usage:
##   HoverMarquee.attach(name_button)                    # runs while it is hovered
##   HoverMarquee.attach(name_button, [picture_button])  # ... or any of these is
##   HoverMarquee.attach(title_label).always = true      # runs whenever it is shown
##
## It asks nothing of the frame until it runs (set_process only while active), and
## a host whose text fits never starts it. A recycled row is safe: the host's text
## is read again each frame, and a change starts the pass over.
class_name HoverMarquee
extends Control

## Logical pixels a second.
const SPEED := 46.0
## Held at each end, so the start and the end can be read.
const HOLD_SECONDS := 0.9
## Before it first moves: a pointer passing over a tile starts nothing.
const START_SECONDS := 0.35
## The host's text colors blanked while this draws the text.
const COLOR_NAMES: Array[StringName] = [&"font_color", &"font_hover_color", &"font_pressed_color",
	&"font_hover_pressed_color", &"font_focus_color", &"font_disabled_color"]

## Run whenever the host is on screen and its text does not fit, hovered or not:
## for a card that is itself only there while it is pointed at.
var always := false:
	set(value):
		always = value
		_reconsider()

var _host: Control = null
var _hovered := 0
var _active := false
var _text := ""
var _text_px := 0.0
var _at := 0.0
var _clock := 0.0
## 0 waiting to start, 1 moving out, 2 held at the end, 3 moving back.
var _phase := 0
var _color := Color.WHITE
## The host's own overrides of the colors this blanks: name -> Color, put back after.
var _kept: Dictionary = {}


## Give `host` (a Button or a Label showing one clipped line) a marquee. `also` are
## other controls whose hover counts as the host's (a tile's picture, for its name).
static func attach(host: Control, also: Array = []) -> HoverMarquee:
	var m := HoverMarquee.new()
	m.name = "HoverMarquee"
	m._host = host
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.clip_contents = true
	# Placed by hand over the host's text area each time it starts (_start): no anchors.
	host.add_child(m)
	for source: Variant in [host] + also:
		var c := source as Control
		if c == null:
			continue
		c.mouse_entered.connect(m._on_hover.bind(1))
		c.mouse_exited.connect(m._on_hover.bind(-1))
	host.visibility_changed.connect(m._reconsider)
	host.resized.connect(m._reconsider)
	m.set_process(false)
	return m


func _on_hover(step: int) -> void:
	_hovered = maxi(0, _hovered + step)
	_reconsider()


## The host's text was set again: start, stop or carry on, for what it says now.
func refresh() -> void:
	_reconsider()


## Start or stop, for how things stand now.
func _reconsider() -> void:
	if not is_instance_valid(_host):
		return
	var wanted := (always or _hovered > 0) and _host.is_visible_in_tree() and overflows()
	if wanted and not _active:
		_start()
	elif not wanted and _active:
		_stop()
	elif _active:
		# The host was resized under it: over its text area as that is now.
		_place()


## The host's text as it is drawn, and the room it has.
func _host_text() -> String:
	return str(_host.get("text"))


func _measure() -> void:
	var font := _host.get_theme_font(&"font")
	var size := _host.get_theme_font_size(&"font_size")
	_text = _host_text()
	_text_px = font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x if font != null else 0.0


## The host's text area: inside its style's margins, for a Button.
func _room() -> Rect2:
	var left := 0.0
	var right := 0.0
	if _host is Button:
		var box := _host.get_theme_stylebox(&"normal")
		if box != null:
			left = box.get_margin(SIDE_LEFT)
			right = box.get_margin(SIDE_RIGHT)
	return Rect2(left, 0.0, maxf(0.0, _host.size.x - left - right), _host.size.y)


## Does the host's one line of text not fit where it is drawn?
func overflows() -> bool:
	if not is_instance_valid(_host) or _host_text().is_empty():
		return false
	_measure()
	return _text_px > _room().size.x + 0.5


func is_running() -> bool:
	return _active


func _start() -> void:
	_active = true
	_at = 0.0
	_clock = 0.0
	_phase = 0
	# The color the host draws its text in now, before it is blanked.
	_color = _host.get_theme_color(&"font_color")
	_kept.clear()
	for color_name: StringName in COLOR_NAMES:
		if _host.has_theme_color_override(color_name):
			_kept[color_name] = _host.get_theme_color(color_name)
		_host.add_theme_color_override(color_name, Color(0, 0, 0, 0))
	_place()
	set_process(true)
	queue_redraw()


func _place() -> void:
	var room := _room()
	position = Vector2(room.position.x, 0.0)
	size = room.size


func _stop() -> void:
	_active = false
	set_process(false)
	if is_instance_valid(_host):
		for color_name: StringName in COLOR_NAMES:
			if _kept.has(color_name):
				_host.add_theme_color_override(color_name, _kept[color_name])
			else:
				_host.remove_theme_color_override(color_name)
	_kept.clear()
	queue_redraw()


func _process(delta: float) -> void:
	if not is_instance_valid(_host):
		set_process(false)
		return
	# A row recycled under the pointer, or a title set again: from the start, or not at all.
	if _host_text() != _text:
		if not overflows():
			_stop()
			return
		_at = 0.0
		_clock = 0.0
		_phase = 0
	var far := maxf(0.0, _text_px - size.x)
	_clock += delta
	match _phase:
		0:
			if _clock >= START_SECONDS:
				_phase = 1
		1:
			_at = minf(far, _at + SPEED * delta)
			if _at >= far:
				_phase = 2
				_clock = 0.0
		2:
			if _clock >= HOLD_SECONDS:
				_phase = 3
		3:
			# Back three times as fast: it is being rewound, not read.
			_at = maxf(0.0, _at - SPEED * 3.0 * delta)
			if _at <= 0.0:
				_phase = 0
				_clock = -HOLD_SECONDS + START_SECONDS
	queue_redraw()


func _draw() -> void:
	if not _active or not is_instance_valid(_host):
		return
	var font := _host.get_theme_font(&"font")
	var font_size := _host.get_theme_font_size(&"font_size")
	if font == null:
		return
	var baseline := (size.y + font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
	draw_string(font, Vector2(-_at, baseline), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, _color)


func _exit_tree() -> void:
	if _active:
		_stop()
