## MenuThemeAssets — the files a menu theme brings: fonts, pictures, sounds.
##
## A theme row (MenuThemeCatalog) may name
##
##   fonts       {body, heading, icons}  font files. `body` is the menu's text,
##               `heading` its titles and group names, and `icons` a glyph font
##               tried BEFORE the game's, so a glyph it has at one of the
##               game's codepoints (MenuIcons) is drawn in place of the game's.
##   icons       {page id: picture}  drawn on that page's button instead of its
##               glyph, tinted as the glyph is (so: white on transparent).
##   background  a picture behind the whole menu, with `background_opacity`.
##   sounds      {hover, press, page, open, close}  played by MenuSounds, at
##               `sound_volume_db`.
##
## Each is loaded here the first time it is asked for and kept until the theme
## changes. A file that is missing or will not load is said once and is then
## simply not there: the menu draws what it would have without it.
##
## A pack carries either what the editor imported or the bare file, so each
## kind is tried as a resource first and then read from the file itself.
class_name MenuThemeAssets
extends RefCounted

const FONT_SLOTS := ["body", "heading", "icons"]
const SOUND_NAMES := ["hover", "press", "page", "open", "close"]

## "kind:name" -> the loaded resource, or null for one that would not load.
static var _cache: Dictionary = {}


## Forget everything: the theme changed.
static func clear() -> void:
	_cache.clear()


static func font(row: Dictionary, slot: String) -> Font:
	return _asset("font:" + slot, str((row.get("fonts", {}) as Dictionary).get(slot, "")), _load_font) as Font


static func page_icon(row: Dictionary, page_id: String) -> Texture2D:
	return _asset("icon:" + page_id, str((row.get("icons", {}) as Dictionary).get(page_id, "")),
		_load_texture) as Texture2D


static func background(row: Dictionary) -> Texture2D:
	return _asset("background", str(row.get("background", "")), _load_texture) as Texture2D


static func sound(row: Dictionary, name: String) -> AudioStream:
	return _asset("sound:" + name, str((row.get("sounds", {}) as Dictionary).get(name, "")),
		_load_sound) as AudioStream


static func has_sounds(row: Dictionary) -> bool:
	return not (row.get("sounds", {}) as Dictionary).is_empty()


static func _asset(key: String, path: String, loader: Callable) -> Resource:
	if path.is_empty():
		return null
	if _cache.has(key):
		return _cache[key]
	var made: Resource = loader.call(path)
	if made == null:
		push_warning("[MenuTheme] %s: %s will not load; the menu goes without it" % [key, path])
	else:
		print("[MenuTheme] %s from %s" % [key, path])
	_cache[key] = made
	return made


static func _imported(path: String) -> Resource:
	return load(path) if ResourceLoader.exists(path) else null


static func _load_font(path: String) -> Resource:
	var font := _imported(path) as Font
	if font != null:
		return font
	if not FileAccess.file_exists(path):
		return null
	var file := FontFile.new()
	file.data = FileAccess.get_file_as_bytes(path)
	return file if not file.data.is_empty() else null


static func _load_texture(path: String) -> Resource:
	var tex := _imported(path) as Texture2D
	if tex != null:
		return tex
	if not FileAccess.file_exists(path):
		return null
	var image := Image.new()
	var bytes := FileAccess.get_file_as_bytes(path)
	var err := ERR_FILE_UNRECOGNIZED
	match path.get_extension().to_lower():
		"png": err = image.load_png_from_buffer(bytes)
		"jpg", "jpeg": err = image.load_jpg_from_buffer(bytes)
		"webp": err = image.load_webp_from_buffer(bytes)
	if err != OK:
		return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func _load_sound(path: String) -> Resource:
	var stream := _imported(path) as AudioStream
	if stream != null:
		return stream
	if not FileAccess.file_exists(path):
		return null
	match path.get_extension().to_lower():
		"ogg": return AudioStreamOggVorbis.load_from_buffer(FileAccess.get_file_as_bytes(path))
		"wav": return AudioStreamWAV.load_from_buffer(FileAccess.get_file_as_bytes(path))
		"mp3":
			var mp3 := AudioStreamMP3.new()
			mp3.data = FileAccess.get_file_as_bytes(path)
			return mp3
	return null
