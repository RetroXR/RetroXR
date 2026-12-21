extends SubViewport
## Lays out and renders text (epub) pages for the 3D reader. One chapter's BBCode goes
## into the RichTextLabel at page width; paginate() cuts its lines into page-sized runs
## (src/ui/text_paginator.gd) and render_page() draws one run onto cream paper with a
## folio, capturing the viewport into an ImageTexture the book rig can map onto a sheet.
## Renders are serialized (one viewport), callers await render_page().

const TextPaginator := preload("res://Scripts/Data/epub/text_paginator.gd")

const BASE_HEIGHT_PX := 1536
const MARGIN_X := 0.09
const MARGIN_TOP := 0.08
const MARGIN_BOTTOM := 0.1
const FONT_FRACTION := 0.028
const INK := Color(0.16, 0.13, 0.11)
## Open Sans (OFL, fonts/OpenSans-LICENSE), upright and italic, as variable fonts:
## the engine's own font has no bold or italic face, so [b] and [i] were drawn
## synthetic, the bold smeared. The body keeps the weight the default font had
## near enough (500), bold is a real 750, italics are the italic cut.
const FONT_UPRIGHT := "res://fonts/OpenSans-Variable.ttf"
const FONT_ITALIC := "res://fonts/OpenSans-Italic-Variable.ttf"
const BODY_WEIGHT := 500
const BOLD_WEIGHT := 750
static var _faces: Dictionary = {}

signal render_finished

@onready var _paper: ColorRect = $Paper
@onready var _clip: Control = $Paper/Clip
@onready var _label: RichTextLabel = $Paper/Clip/Text
@onready var _folio: Label = $Paper/Folio

var _rendering: bool = false
var _current_text: String = ""
var _page_px: Vector2i = Vector2i(680, BASE_HEIGHT_PX)
## The text area's full height, which pagination fills; _clip is cut to each page's.
var _page_h: float = 840.0
var _body_px: int = int(round(BASE_HEIGHT_PX * FONT_FRACTION))


func _ready() -> void:
	render_target_update_mode = SubViewport.UPDATE_DISABLED


## Builds a renderer in code (the node tree reader.tscn used to carry): Paper > Clip >
## Text, plus a Folio label. Used by book_page_provider.gd so a world book can render
## text pages without a scene of its own.
static func create() -> SubViewport:
	var viewport := SubViewport.new()
	viewport.name = "TextRenderer"
	viewport.disable_3d = true
	viewport.size = Vector2i(680, BASE_HEIGHT_PX)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var paper := ColorRect.new()
	paper.name = "Paper"
	paper.size = Vector2(680, BASE_HEIGHT_PX)
	paper.color = Color(0.95, 0.91, 0.82)
	viewport.add_child(paper)
	var clip := Control.new()
	clip.name = "Clip"
	clip.clip_contents = true
	clip.position = Vector2(60, 80)
	clip.size = Vector2(560, 840)
	paper.add_child(clip)
	var text := RichTextLabel.new()
	text.name = "Text"
	text.bbcode_enabled = true
	text.fit_content = false
	text.scroll_active = false
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size = Vector2(560, 1000000)
	clip.add_child(text)
	var folio := Label.new()
	folio.name = "Folio"
	folio.position = Vector2(0, 950)
	folio.size = Vector2(680, 40)
	folio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	paper.add_child(folio)
	viewport.set_script(load("res://Scripts/Data/epub/text_page_renderer.gd"))
	return viewport


## Sizes the page for a kind: `page_size_m` fixes the aspect, `paper` the background,
## `text_scale` the body size relative to the default (pocket books run smaller), `ink` the text's colour (a book
## that sets its own on <body>, EpubPackage.page_colors: reStella View's guide is light type on its night blue).
func configure(page_size_m: Vector2, paper: Color, text_scale: float = 1.0, ink: Color = INK) -> void:
	var aspect: float = page_size_m.x / maxf(page_size_m.y, 0.001)
	_page_px = Vector2i(maxi(int(round(BASE_HEIGHT_PX * aspect)), 64), BASE_HEIGHT_PX)
	size = _page_px
	_paper.color = paper
	_paper.position = Vector2.ZERO
	_paper.size = Vector2(_page_px)
	var margin_x: float = _page_px.x * MARGIN_X
	_clip.position = Vector2(margin_x, _page_px.y * MARGIN_TOP)
	_clip.size = Vector2(_page_px.x - 2.0 * margin_x, _page_px.y * (1.0 - MARGIN_TOP - MARGIN_BOTTOM))
	_page_h = _clip.size.y
	var font_px: int = maxi(int(round(BASE_HEIGHT_PX * FONT_FRACTION * text_scale)), 8)
	_body_px = font_px
	for override_name in ["normal_font_size", "bold_font_size", "italics_font_size", "bold_italics_font_size", "mono_font_size"]:
		_label.add_theme_font_size_override(override_name, font_px)
	_label.add_theme_color_override("default_color", ink)
	var faces := book_faces()
	for slot: String in faces:
		_label.add_theme_font_override(slot, faces[slot])
	if faces.has("normal_font"):
		_folio.add_theme_font_override("font", faces["normal_font"])
	_label.position = Vector2.ZERO
	_label.size = Vector2(_clip.size.x, 1000000.0)
	_folio.add_theme_font_size_override("font_size", maxi(int(font_px * 0.75), 8))
	_folio.add_theme_color_override("font_color", ink.lerp(paper, 0.35))
	_folio.position = Vector2(0.0, _page_px.y * (1.0 - MARGIN_BOTTOM * 0.7))
	_folio.size = Vector2(_page_px.x, font_px)
	_current_text = ""
	_label.text = ""


## The body text's size in pixels, which a chapter's headings are sized from.
func body_px() -> int:
	return _body_px


## The page's four faces, made once: {normal_font, bold_font, italics_font,
## bold_italics_font}. Empty when the font files are missing (the label keeps the
## engine's font and its synthetic bold).
static func book_faces() -> Dictionary:
	if not _faces.is_empty():
		return _faces
	if not ResourceLoader.exists(FONT_UPRIGHT) or not ResourceLoader.exists(FONT_ITALIC):
		push_warning("[EPUB] book fonts missing; pages fall back to the default font")
		return {}
	var upright: Font = load(FONT_UPRIGHT)
	var italic: Font = load(FONT_ITALIC)
	_faces = {
		"normal_font": _weighted(upright, BODY_WEIGHT),
		"bold_font": _weighted(upright, BOLD_WEIGHT),
		"italics_font": _weighted(italic, BODY_WEIGHT),
		"bold_italics_font": _weighted(italic, BOLD_WEIGHT),
	}
	return _faces


static func _weighted(base: Font, weight: int) -> FontVariation:
	var face := FontVariation.new()
	face.base_font = base
	face.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return face


func page_height() -> float:
	return _page_h


## How much of the text area the page starting at `first_line` fills: down to the
## bottom of the last line that fits, as page_starts() cut it. The text area was
## drawn whole, so the top of the next page's first line showed under the last
## (20 px of it on page 136 of Alice, read as a line cut in half).
func visible_height(first_line: int) -> float:
	var count := _label.get_line_count()
	if count == 0 or first_line < 0 or first_line >= count:
		return _page_h
	var top := _label.get_line_offset(first_line)
	var shown := 0.0
	for i in range(first_line, count):
		var bottom: float = _label.get_line_offset(i + 1) if i + 1 < count else float(_label.get_content_height())
		if bottom - top > _page_h + TextPaginator.EPSILON:
			break
		shown = bottom - top
	# A line taller than a page still gets its page (page_starts), cut by the area.
	return shown if shown > 0.0 else _page_h


func page_pixels() -> Vector2i:
	return _page_px


## First line index of every page `bbcode` needs at the current page size.
func paginate(bbcode: String) -> PackedInt32Array:
	_set_text(bbcode)
	var count: int = _label.get_line_count()
	var offsets := PackedFloat32Array()
	for i in range(count):
		offsets.append(_label.get_line_offset(i))
	return TextPaginator.page_starts(offsets, float(_label.get_content_height()), page_height())


func line_count() -> int:
	return _label.get_line_count()


## Renders the page starting at `first_line` of `bbcode`, read back once as an Image
## (the book makes its own texture, mipmaps and cache file from it, off the main
## thread). Null when the viewport produced no image (headless): blank paper.
func render_page(bbcode: String, first_line: int, folio_text: String) -> Image:
	while _rendering:
		await render_finished
	_rendering = true
	_set_text(bbcode)
	var offset: float = 0.0
	if first_line > 0 and first_line < _label.get_line_count():
		offset = _label.get_line_offset(first_line)
	_label.position = Vector2(0.0, -offset)
	_clip.size.y = visible_height(first_line)
	_folio.text = folio_text
	render_target_update_mode = SubViewport.UPDATE_ONCE
	# TWO frames: with the separate render thread, the readback after one was
	# the viewport from before its first draw, so the first page drawn came out
	# black (every time, whichever page; measured in a window with Alice). The
	# page cache would have kept it.
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var result: Image = null
	var viewport_texture: ViewportTexture = get_texture()
	if viewport_texture != null:
		var image: Image = viewport_texture.get_image()
		if image != null and not image.is_empty():
			result = image
	_rendering = false
	render_finished.emit()
	return result


func _set_text(bbcode: String) -> void:
	if bbcode == _current_text:
		return
	_current_text = bbcode
	_label.text = bbcode
