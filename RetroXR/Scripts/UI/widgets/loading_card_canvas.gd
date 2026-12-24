## LoadingCardCanvas — LoadingCardArt's strokes on an Android surface, with android.graphics.
##
## Everything here runs on LoadingCardLayer's drawing thread and asks nothing of the game's main or render thread
## once it is under way: that is the point of it.
##
## Java methods are picked by the NUMBER of arguments and then by what each can take, and a script's number fits an int,
## a long and a float alike. So only methods with one such form are used: setARGB and not setColor, drawPaint with a
## paint that replaces and not eraseColor. And Godot's own method of a name comes first: a Rect's `set` is never reached,
## so a picture is cut and sized here (`_bitmap_of`) and only placed there.
class_name LoadingCardCanvas
extends RefCounted

## The surface's pixels to one of the card's. 1216 across 42 degrees is a little finer than a Quest 3's panel.
const SCALE := 2.0
## Godot's own font is Open Sans SemiBold as a woff2, which Android does not read. This is the same face.
const PLAIN_FONT := "res://fonts/OpenSans-Variable.ttf"
const PLAIN_WEIGHT := "'wght' 600"
## Android reads a typeface from a file.
const FONT_FILE := "user://loading_card_font.ttf"

## The surface keeps no alpha, so what is round the card is filled with `behind` in place of nothing.
var opaque := false
var behind := Color.BLACK

var _surface: Object = null
var _java: Object = null
## The canvas being drawn on: the surface's, or the plate's while it is made.
var _target: Object = null
var _frame: Object = null
var _ink: Object = null
var _replace: Object = null
var _plate: Object = null
var _plate_canvas: Object = null
var _plate_key := ""
var _pictures := {}
## Texture path -> its Image, for the pieces cut from it.
var _sheets := {}
var _widths := {}
## Where a line of text's baseline is under its middle, in its size.
var _drop := 0.38


static func surface_size() -> Vector2i:
	return Vector2i(LoadingCardArt.SIZE_PX * SCALE)


## Everything that is made once. "" when it can draw, else why it cannot.
func start(surface: Object, font: FontFile) -> String:
	_surface = surface
	_java = Engine.get_singleton("JavaClassWrapper")
	var mode_class: Object = _java.call("wrap", "android.graphics.PorterDuff$Mode")
	var config_class: Object = _java.call("wrap", "android.graphics.Bitmap$Config")
	var bitmaps: Object = _java.call("wrap", "android.graphics.Bitmap")
	if mode_class == null or config_class == null or bitmaps == null:
		return "android.graphics is not all there"
	var replacing: Object = _make("android.graphics.PorterDuffXfermode", [mode_class.call("valueOf", "SRC")])
	_ink = _make("android.graphics.Paint")
	_replace = _make("android.graphics.Paint")
	var size := surface_size()
	_plate = bitmaps.call("createBitmap", size.x, size.y, config_class.call("valueOf", "ARGB_8888"))
	if _plate != null:
		_plate_canvas = _make("android.graphics.Canvas", [_plate])
	for made: Object in [replacing, _ink, _replace, _plate, _plate_canvas]:
		if made == null:
			return "android.graphics did not make something"
	_ink.call("setAntiAlias", true)
	_replace.call("setXfermode", replacing)
	return _take_font(font)


func _make(path: String, args: Array = []) -> Object:
	var java_class: Object = _java.call("wrap", path)
	return java_class.callv(path.get_slice(".", path.get_slice_count(".") - 1), args) if java_class != null else null


func _take_font(font: FontFile) -> String:
	var plain := not _android_reads(font)
	if plain:
		font = load(PLAIN_FONT) as FontFile
	if font == null:
		return "no font"
	var data := font.data
	var kept := FileAccess.get_file_as_bytes(FONT_FILE) if FileAccess.file_exists(FONT_FILE) else PackedByteArray()
	if kept != data:
		var file := FileAccess.open(FONT_FILE, FileAccess.WRITE)
		if file == null:
			return "the font's file cannot be written (%s)" % error_string(FileAccess.get_open_error())
		file.store_buffer(data)
		file.close()
	var faces: Object = _java.call("wrap", "android.graphics.Typeface")
	var face: Object = faces.call("createFromFile", ProjectSettings.globalize_path(FONT_FILE)) if faces != null else null
	if face == null:
		return "Android cannot read the font"
	_ink.call("setTypeface", face)
	if plain:
		_ink.call("setFontVariationSettings", PLAIN_WEIGHT)
	var rid := font.get_rids()[0]
	var ts := TextServerManager.get_primary_interface()
	_drop = (ts.font_get_ascent(rid, 100) - ts.font_get_descent(rid, 100)) / 200.0
	return ""


## TrueType and OpenType files; not the web's packed ones.
static func _android_reads(font: FontFile) -> bool:
	if font == null or font.data.size() < 4:
		return false
	var head := font.data.slice(0, 4)
	return head == PackedByteArray([0, 1, 0, 0]) or head.get_string_from_ascii() in ["OTTO", "true", "ttcf"]


## A new picture. False when the surface has none to give.
func begin() -> bool:
	if not bool(_surface.call("isValid")):
		return false
	_frame = _surface.call("lockCanvas", null)
	if _frame == null:
		return false
	_target = _frame
	opaque = bool(_frame.call("isOpaque"))
	return true


## Hand it to the headset.
func end() -> void:
	_target = null
	_surface.call("unlockCanvasAndPost", _frame)
	_frame = null


func plate(key: String, draw: Callable) -> void:
	if key != _plate_key:
		_plate_key = key
		_target = _plate_canvas
		var fill := behind if opaque else Color(0, 0, 0, 0)
		_color(_replace, fill)
		_target.call("drawPaint", _replace)
		_color(_replace, Color.BLACK)
		draw.call()
		_target = _frame
	# Replaces all of the last picture, so nothing has to be wiped first.
	_target.call("drawBitmap", _plate, 0.0, 0.0, _replace)


func box(rect: Rect2, radius: float, color: Color) -> void:
	_color(_ink, color)
	var from := rect.position * SCALE
	var to := rect.end * SCALE
	if radius > 0.0:
		_target.call("drawRoundRect", from.x, from.y, to.x, to.y, radius * SCALE, radius * SCALE, _ink)
	else:
		_target.call("drawRect", from.x, from.y, to.x, to.y, _ink)


func words(text: String, x: float, middle: float, size: float, color: Color) -> void:
	_color(_ink, color)
	_ink.call("setTextSize", size * SCALE)
	_target.call("drawText", text, x * SCALE, (middle + size * _drop) * SCALE, _ink)


func width_of(text: String, size: float) -> float:
	var key := "%s %.2f" % [text, size]
	if not _widths.has(key):
		if _widths.size() > 200:
			_widths.clear()
		_ink.call("setTextSize", size * SCALE)
		_widths[key] = float(_ink.call("measureText", text)) / SCALE
	return _widths[key]


func picture(path: String, from: Rect2i, to: Rect2, smooth: bool) -> void:
	var size := Vector2i((to.size * SCALE).round())
	var key := "%s %s %s" % [path, from, size]
	if not _pictures.has(key):
		_pictures[key] = _bitmap_of(path, from, size, smooth)
	if _pictures[key] == null:
		return
	_color(_ink, Color.BLACK)
	_target.call("drawBitmap", _pictures[key], roundf(to.position.x * SCALE), roundf(to.position.y * SCALE), _ink)


## A piece of a texture (all of it where `from` is empty) as an Android bitmap of `size`, or null.
func _bitmap_of(path: String, from: Rect2i, size: Vector2i, smooth: bool) -> Object:
	if not _sheets.has(path):
		_sheets[path] = _pixels_of(path)
	var sheet: Image = _sheets[path]
	if sheet == null:
		return null
	var piece := sheet.get_region(from) if from.has_area() else sheet.duplicate() as Image
	piece.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS if smooth else Image.INTERPOLATE_NEAREST)
	var png := piece.save_png_to_buffer()
	var reader: Object = _java.call("wrap", "android.graphics.BitmapFactory")
	var bitmap: Object = reader.call("decodeByteArray", png, 0, png.size()) if reader != null else null
	if bitmap == null:
		push_warning("[LoadingCard] Android cannot read a piece of %s" % path)
	return bitmap


## A texture's pixels, unpacked. Asks the render thread for them, once: the card in the room stands in until then.
func _pixels_of(path: String) -> Image:
	var texture := load(path) as Texture2D
	var image := texture.get_image() if texture != null else null
	if image == null or image.is_empty():
		push_warning("[LoadingCard] no pixels for %s" % path)
		return null
	image = image.duplicate() as Image
	if image.is_compressed() and image.decompress() != OK:
		push_warning("[LoadingCard] cannot unpack %s" % path)
		return null
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	return image


func _color(paint: Object, color: Color) -> void:
	paint.call("setARGB", color.a8, color.r8, color.g8, color.b8)
