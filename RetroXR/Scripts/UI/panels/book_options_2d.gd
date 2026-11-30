## BookOptions2D — 2D UI for a PDF book's settings.
## Loaded into BookOptionsPanel's SubViewport via XRToolsViewport2DIn3D.
## Built programmatically, mirroring VCROptions2D.
##
## Emits:
##   half_page_toggled(enabled) — user toggled half-page (split spread) mode
##   size_changed(scale)        — size slider moved (fires live while dragging)
##   size_committed(scale)      — size slider drag finished (for net replication)
##   hardback_toggled(enabled)  — user toggled hardback physics (stiff boards)
##   direction_changed(dir)     — reading direction picked (PDFBook.ReadingDirection)
##   close_requested            — user pressed ✕
class_name BookOptions2D
extends Control

signal half_page_toggled(enabled: bool)
signal size_changed(scale: float)
signal size_committed(scale: float)
signal hardback_toggled(enabled: bool)
signal direction_changed(direction: int)
signal close_requested

# ── Palette (matches CoreOptions2D) ─────────────────────────────────────────────
static var COLOR_BG: Color:
	get:
		return MenuTheme.color_or(&"surface", Color(0.08, 0.08, 0.16, 0.96))
static var COLOR_TITLE: Color:
	get:
		return MenuTheme.color_or(&"text", Color(0.9,  0.9,  1.0))
static var COLOR_ROW: Color:
	get:
		return MenuTheme.color_or(&"text_soft", Color(0.65, 0.65, 0.80))

var _half_check: VRCheck = null
var _hardback_check: VRCheck = null
var _direction_drop: VRDropdown = null
var _size_slider: HSlider = null
var _size_val: Label = null
var _active_scroll: ScrollContainer = null
# Guard so populate() doesn't re-emit signals when it sets control values.
var _suppress_signal := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func _build_ui() -> void:
	var margin := MenuStyle.object_panel_root(self, 12)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 6)
	margin.add_child(root_vbox)

	MenuStyle.close_button(MenuStyle.title_row(root_vbox, "Book Settings"),
		func() -> void: close_requested.emit())

	root_vbox.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_vbox.add_child(scroll)
	MenuStyle.fat_vscroll_bar(scroll)
	_active_scroll = scroll

	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 4)
	scroll.add_child(rows)

	# Half-page toggle row: [label] [checkbox]
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 56)
	row.add_theme_constant_override("separation", 8)
	rows.add_child(row)

	var label := Label.new()
	label.text = "Half pages (split two-page scans)"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", COLOR_ROW)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)

	_half_check = VRCheck.create(false, func(pressed: bool) -> void:
		if _suppress_signal:
			return
		half_page_toggled.emit(pressed)
	)
	row.add_child(_half_check)

	# Hardback toggle row: [label] [checkbox]. Off = the book hangs like the
	# soft-cover manual or magazine most of these are.
	var hard_row := HBoxContainer.new()
	hard_row.custom_minimum_size = Vector2(0, 56)
	hard_row.add_theme_constant_override("separation", 8)
	rows.add_child(hard_row)

	var hard_label := Label.new()
	hard_label.text = "Hardcover"
	hard_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hard_label.add_theme_font_size_override("font_size", 18)
	hard_label.add_theme_color_override("font_color", COLOR_ROW)
	hard_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hard_row.add_child(hard_label)

	_hardback_check = VRCheck.create(false, func(pressed: bool) -> void:
		if _suppress_signal:
			return
		hardback_toggled.emit(pressed)
	)
	hard_row.add_child(_hardback_check)

	# Reading direction: right to left is for manga. VRDropdown, never
	# OptionButton (a Viewport2Din3D click fires twice).
	_direction_drop = VRDropdown.create("Reading direction",
		[["Left to right", PDFBook.ReadingDirection.LEFT_TO_RIGHT],
		 ["Right to left (manga)", PDFBook.ReadingDirection.RIGHT_TO_LEFT]],
		PDFBook.ReadingDirection.LEFT_TO_RIGHT, 1, Vector2(260, 52), 18)
	_direction_drop.item_selected.connect(func(id: Variant) -> void:
		if not _suppress_signal:
			direction_changed.emit(int(id)))
	rows.add_child(_direction_drop)

	# Size slider row: [label + value] then a full-width slider under it. The
	# value reads the factor and, once the book says (show_size), a page in cm.
	var size_row := MenuStyle.slider_row(rows, "Book size",
		PDFBook.SIZE_MIN, PDFBook.SIZE_MAX, 0.05, 240, 18, 48)
	_size_slider = size_row[0]
	_size_val = size_row[1]
	_size_slider.value = 1.0
	_size_val.text = "1.00×"

	# value_changed fires continuously while dragging → live resize; the
	# commit signal on drag end is what gets replicated to other players.
	_size_slider.value_changed.connect(func(v: float):
		_size_val.text = "%.2f×" % v
		if not _suppress_signal:
			size_changed.emit(v)
	)
	_size_slider.drag_ended.connect(func(value_changed_flag: bool):
		if not _suppress_signal and value_changed_flag:
			size_committed.emit(_size_slider.value)
	)


# ── Public API ─────────────────────────────────────────────────────────────────

## Sync the UI to the book's current state without re-emitting signals.
func populate(half_pages: bool, size_scale := 1.0, hardback := false,
		direction := PDFBook.ReadingDirection.LEFT_TO_RIGHT) -> void:
	_suppress_signal = true
	if _direction_drop:
		_direction_drop.select_id(direction)
	if _half_check:
		_half_check.button_pressed = half_pages
	if _hardback_check:
		_hardback_check.button_pressed = hardback
	if _size_slider:
		_size_slider.value = size_scale
		_size_val.text = "%.2f×" % size_scale
	_suppress_signal = false


## Show the size factor with one page's size, `page` in metres (width, height).
func show_size(size_scale: float, page: Vector2) -> void:
	if _size_val:
		_size_val.text = "%.2f×  ·  %.1f × %.1f cm" % [size_scale, page.x * 100.0, page.y * 100.0]


## Drive the active scroll container from an external stick input.
func scroll_active(pixels: float) -> void:
	if _active_scroll:
		_active_scroll.scroll_vertical += int(pixels)
