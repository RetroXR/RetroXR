## MenuHintBar — one fixed line at the foot of a settings page that says, in
## full, what the row being pointed at does.
##
## A row in a settings group has room for two lines of small print, and some
## settings need a paragraph. A tooltip is the desktop's answer and a poor one
## in a headset: it waits on a still pointer, and a laser held at arm's length
## is never still. Growing the row under the pointer moves every row below it,
## which then is no longer under the pointer. So the whole text goes HERE,
## where it moves nothing: aim at a row and read the bar.
##
## A row says what it wants shown with `MenuHintBar.describe(control, text)`.
## The bar asks the viewport what is under the pointer each frame it is on
## screen and walks up from there, so the text follows whichever laser is the
## pointer with no signal to wire per row.
class_name MenuHintBar
extends PanelContainer

const META_TEXT := &"menu_hint_text"
## A row whose description is a Label of the view's own: read as it stands, so
## small print the view rewrites (a status, a count) is never out of date.
const META_SOURCE := &"menu_hint_source"
## On a source label the LAYOUT put out of sight (a subtitle inside its row):
## hidden, and still what the row says.
const META_STOWED := &"menu_hint_stowed"
const IDLE_TEXT := "Point at a setting to read about it."
const LINES := 3

var _label: Label = null
var _shown := ""


## Give `control` (a row) the text the bar shows while it is pointed at.
static func describe(control: Control, text: String) -> void:
	control.set_meta(META_TEXT, text)


## Give `control` the text of `label`, read each time the row is pointed at.
## A label the view has hidden says nothing.
static func describe_from(control: Control, label: Label) -> void:
	control.set_meta(META_SOURCE, label)


## What the bar shows for `control` itself ("" for none).
static func text_of(control: Node) -> String:
	if control.has_meta(META_SOURCE):
		var label := control.get_meta(META_SOURCE) as Label
		if not is_instance_valid(label):
			return ""
		return label.text if label.visible or label.has_meta(META_STOWED) else ""
	return str(control.get_meta(META_TEXT, ""))


static func create() -> MenuHintBar:
	var bar := MenuHintBar.new()
	bar._build()
	return bar


func _build() -> void:
	theme_type_variation = &"Group"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	_label = Label.new()
	_label.theme_type_variation = &"HintLabel"
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.max_lines_visible = LINES
	_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.custom_minimum_size.x = 1
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(_label)
	# The bar's height is fixed at its tallest, so a longer text never moves
	# the page above it.
	var font := ThemeDB.fallback_font
	var size := MenuTheme.metric(&"hint_font")
	_label.custom_minimum_size.y = font.get_height(size) * LINES
	_show("")


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	var at: Node = get_viewport().gui_get_hovered_control()
	var text := ""
	# A row is a few containers above the label or switch the pointer is on.
	var steps := 0
	while at != null and steps < 12:
		if at.has_meta(META_TEXT) or at.has_meta(META_SOURCE):
			text = text_of(at)
			break
		at = at.get_parent()
		steps += 1
	if text != _shown:
		_show(text)


func _show(text: String) -> void:
	_shown = text
	_label.text = IDLE_TEXT if text.is_empty() else text
	_label.modulate.a = 0.6 if text.is_empty() else 1.0
