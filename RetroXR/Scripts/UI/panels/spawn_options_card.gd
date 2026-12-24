## SpawnOptionsCard — what a held tile asks, on a card of its own.
##
## Holding a tile asks which of a thing's forms to spawn: a cable's length and
## the color of its plugs, a console's color, a cartridge's shell, an adapter's
## outlet region, and whatever a mod's own row asks. That was a page laid over
## the whole menu, in the menu's old dress: the tile that was held went out of
## sight behind its own question.
##
## It is a card now, on a quad of its own a few centimeters in front of the
## panel (DropdownPanel, as a dropdown's list and a game's menu are), centered
## on the tile that was held and no bigger than what it asks. The view fills
## `content()` exactly as it filled the page, so every question that was ever
## put there (and every mod's) is on the card with no change to how it is built.
##
## Laid out at the menu's own scale: the root is drawn at twice its logical
## size, as the menu is, so a 52 px button here is a 52 px button there.
class_name SpawnOptionsCard
extends Control

signal close_requested
## What the card holds changed size: its quad should be fitted again.
signal content_resized

const UI_SCALE := 2.0
## The card's width, and the most of the menu's height it will take, in the
## menu's own (logical) pixels.
const WIDTH := 560.0
const MIN_HEIGHT := 150.0
const PAD := 14

var _panel: PanelContainer = null
var _title: Label = null
var _scroll: ScrollContainer = null
var _content: VBoxContainer = null
var _head: Control = null
var _foot: VBoxContainer = null


func _ready() -> void:
	theme = MenuTheme.theme()
	MenuWrap.watch(self)
	_panel = PanelContainer.new()
	_panel.name = "Card"
	# Drawn at the menu's scale: half the viewport, twice the size.
	_panel.scale = Vector2(UI_SCALE, UI_SCALE)
	_panel.anchor_right = 1.0 / UI_SCALE
	_panel.anchor_bottom = 1.0 / UI_SCALE
	MenuStyle.fine_text(self, UI_SCALE)
	var plate := MenuStyle.rounded(MenuTheme.color(&"popout"), MenuTheme.metric(&"radius"))
	plate.border_color = MenuTheme.color(&"popout").lightened(0.16)
	for side: String in ["border_width_left", "border_width_right", "border_width_top", "border_width_bottom"]:
		plate.set(side, 2)
	_panel.add_theme_stylebox_override("panel", plate)
	add_child(_panel)

	var margin := MarginContainer.new()
	for side: String in ["margin_top", "margin_bottom", "margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, PAD)
	_panel.add_child(margin)
	var column := MenuStyle.vbox(8)
	margin.add_child(column)

	var head := MenuStyle.hbox(8)
	_head = head
	column.add_child(head)
	_title = MenuStyle.label("", 22, MenuStyle.COLOR_TITLE)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.clip_text = true
	head.add_child(_title)
	MenuStyle.close_button(head, func() -> void: close_requested.emit())

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_scroll)
	MenuStyle.fat_vscroll_bar(_scroll)
	_content = MenuStyle.vbox(10)
	_content.name = "Content"
	_scroll.add_child(_content)
	_content.minimum_size_changed.connect(func() -> void: content_resized.emit())
	# Under the scroll, never in it: what acts on the choices above (SPAWN) stays
	# in reach however long they run. Out of the column while it holds nothing.
	_foot = MenuStyle.vbox(8)
	_foot.name = "Foot"
	_foot.visible = false
	column.add_child(_foot)
	_foot.minimum_size_changed.connect(func() -> void: content_resized.emit())


## The card's own panel: what the view keeps as "the options panel" and
## searches for its buttons.
func panel() -> PanelContainer:
	return _panel


## Empty the card and give it a title. Returns where the view puts its rows.
func open(title: String) -> VBoxContainer:
	clear()
	_title.text = title
	return _content


func content() -> VBoxContainer:
	return _content


## The card's foot, under the scrolling rows: shown once something is put there.
func foot() -> VBoxContainer:
	_foot.visible = true
	return _foot


## The wheel or a stick on the card: its rows scroll, never the menu behind it
## (SpawnMenuController finds this on whatever panel the pointer is on).
func scroll_active(pixels: float) -> void:
	if _scroll != null:
		_scroll.scroll_vertical += int(pixels)


func clear() -> void:
	if _content == null:
		return
	for child: Node in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	for child: Node in _foot.get_children():
		_foot.remove_child(child)
		child.queue_free()
	_foot.visible = false


## How big the card wants its quad, in the quad's own pixels: its width, and as
## tall as what it holds, up to `most_px`.
func wanted_px(most_px: float) -> Vector2:
	var head_h := _head.get_combined_minimum_size().y if _head != null else 40.0
	var inside := _content.get_combined_minimum_size().y if _content != null else 0.0
	var foot_h := _foot.get_combined_minimum_size().y + 8.0 if _foot != null and _foot.visible else 0.0
	var tall := maxf(MIN_HEIGHT, head_h + 8.0 + inside + foot_h + PAD * 2.0 + 6.0)
	return Vector2(WIDTH * UI_SCALE, minf(tall * UI_SCALE, most_px))
