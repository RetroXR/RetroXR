## ReStellaReceiveScreen -- the "receiving broadcast" picture a BS-X console shows on its own screen at power-on.
##
## A 256x224 Super Famicom frame: the static half (logo, window, dish, bottom line) is the committed
## restella_receiving_bg.png, and what moves (the schedule line, the 16-block bar, the three phase lines) is drawn
## over it here from ReStellaReceive.view, with the bitmap glyphs of restella_receiving_font.png. Both pictures come
## from Tools/gen/gen_restella_receiving_screen.py. The console hands `texture()` to its screens in place of the
## core's picture (RetroSystem.get_video_texture) until the core starts.
class_name ReStellaReceiveScreen
extends RefCounted

const BG_PATH := "res://Textures/ReStella/restella_receiving_bg.png"
const FONT_PATH := "res://Textures/ReStella/restella_receiving_font.png"
## The glyph strip's characters, in order (the generator's GLYPHS); anything else is drawn as a space.
const GLYPHS := " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.:-/"
const CELL := Vector2i(6, 11)
const SIZE := Vector2i(256, 224)

const SCHEDULE_AT := Vector2i(72, 122)
const BAR_AT := Vector2i(40, 140)
const BLOCK := Vector2i(9, 11)
const BLOCK_STEP := 11
const LINES_AT := Vector2i(40, 160)
const LINE_STEP := 14

const PERIWINKLE := Color8(160, 180, 255)
const GREEN := Color8(120, 255, 120)
const GOLD := Color8(255, 223, 83)
const UNLIT := Color8(40, 48, 140)

var _bg: Image = null
var _font: Image = null
var _tex: ImageTexture = null
var _last: Dictionary = {}


## `bg` and `font` default to the committed pictures (loaded on the main thread).
func _init(bg: Image = null, font: Image = null) -> void:
	_bg = bg if bg != null else _image(BG_PATH)
	_font = font if font != null else _image(FONT_PATH)


## Draw `v` (ReStellaReceive.view) when it differs from the last frame drawn.
func show(v: Dictionary) -> void:
	if v == _last and _tex != null:
		return
	_last = v.duplicate(true)
	var img := compose(_bg, _font, v)
	if _tex == null or _tex.get_size() != Vector2(img.get_size()):
		_tex = ImageTexture.create_from_image(img)
	else:
		_tex.update(img)


## The picture last shown (null before the first `show`).
func texture() -> Texture2D:
	return _tex


## The frame for `v` over `bg`: pure, so a suite can read its pixels.
static func compose(bg: Image, font: Image, v: Dictionary) -> Image:
	var img: Image
	if bg != null:
		img = bg.duplicate() as Image
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
	else:
		img = Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
		img.fill(Color8(0, 0, 40))
	draw_text(img, font, SCHEDULE_AT, str(v.get("schedule", "")), PERIWINKLE)
	var lit := int(v.get("blocks", 0))
	for i in ReStellaReceive.BLOCKS:
		var r := Rect2i(BAR_AT + Vector2i(i * BLOCK_STEP, 0), BLOCK)
		img.fill_rect(r, Color.BLACK)
		img.fill_rect(r.grow(-1), GOLD if i < lit else UNLIT)
	var lines: Array = v.get("lines", [])
	for i in lines.size():
		var line: Dictionary = lines[i]
		draw_text(img, font, LINES_AT + Vector2i(0, i * LINE_STEP), str(line.get("text", "")),
			GREEN if bool(line.get("done", false)) else GOLD)
	return img


## `text` in the strip's glyphs at `at`, with the one-pixel black shadow the background's own lettering has.
static func draw_text(img: Image, font: Image, at: Vector2i, text: String, color: Color) -> void:
	if font == null:
		return
	_glyphs(img, font, at + Vector2i.ONE, text, Color.BLACK)
	_glyphs(img, font, at, text, color)


static func _glyphs(img: Image, font: Image, at: Vector2i, text: String, color: Color) -> void:
	var up := text.to_upper()
	for i in up.length():
		var g := GLYPHS.find(up[i])
		if g <= 0:
			continue
		var ox := at.x + i * CELL.x
		for y in CELL.y:
			for x in CELL.x:
				if font.get_pixel(g * CELL.x + x, y).a < 0.5:
					continue
				var px := Vector2i(ox + x, at.y + y)
				if px.x >= 0 and px.y >= 0 and px.x < img.get_width() and px.y < img.get_height():
					img.set_pixelv(px, color)


static func _image(path: String) -> Image:
	var tex := load(path) as Texture2D if ResourceLoader.exists(path) else null
	if tex == null:
		push_warning("[ReStella] %s is missing: the receiving screen is drawn without it" % path)
		return null
	var img := tex.get_image()
	if img != null and img.is_compressed():
		img.decompress()
	if img != null and img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img
