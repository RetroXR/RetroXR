## How text subtitles look on every player (OPTIONS > General > Subtitles): AppPrefs.subtitle_font, an id here, and
## AppPrefs.subtitle_size, a percentage of libVLC's own size (a sixteenth of the picture's height).
##
## libVLC draws them into the picture with a font of the system's, so each style names one per platform. A DVD's
## subtitles are pictures on the disc, and an .ass file brings its own styles: neither is changed by this.
class_name SubtitleStyle

const DEFAULT_FONT := "sans"
const DEFAULT_SIZE := 100
const SIZES: Array[int] = [75, 100, 125, 150, 200, 250]

## The ids are saved. Android's names are the families of its fonts.xml, Linux's fontconfig's.
const FONTS: Array[Dictionary] = [
	{"id": "sans", "name": "Sans Serif",
		"Android": "sans-serif", "Windows": "Arial", "macOS": "Helvetica", "Linux": "sans-serif"},
	{"id": "serif", "name": "Serif",
		"Android": "serif", "Windows": "Georgia", "macOS": "Georgia", "Linux": "serif"},
	{"id": "mono", "name": "Monospace",
		"Android": "monospace", "Windows": "Consolas", "macOS": "Menlo", "Linux": "monospace"},
	{"id": "casual", "name": "Casual",
		"Android": "casual", "Windows": "Comic Sans MS", "macOS": "Chalkboard", "Linux": "Comic Neue"},
	{"id": "cursive", "name": "Cursive",
		"Android": "cursive", "Windows": "Segoe Script", "macOS": "Snell Roundhand", "Linux": "cursive"},
]


static var _fonts := {}


static func has_font(id: String) -> bool:
	return FONTS.any(func(f: Dictionary) -> bool: return f["id"] == id)


## The family to ask libVLC for: the default style's for an id nobody knows.
static func family(id: String, platform := OS.get_name()) -> String:
	var fallback := ""
	for f in FONTS:
		var named := str(f.get(platform, f["Linux"]))
		if f["id"] == id:
			return named
		if f["id"] == DEFAULT_FONT:
			fallback = named
	return fallback


## The same font for the menu to write with: the system's own, as libVLC finds it.
static func font(id: String) -> Font:
	if not _fonts.has(id):
		var f := SystemFont.new()
		f.font_names = PackedStringArray([family(id)])
		_fonts[id] = f
	return _fonts[id]


## [[name, id, font], ...] for a dropdown, each name in its own font.
static func font_items() -> Array:
	return FONTS.map(func(f: Dictionary) -> Array: return [f["name"], f["id"], font(f["id"])])


## The same for the sizes, with `current` among them if it is one of the player's own making.
static func size_items(current: int) -> Array:
	var sizes := SIZES.duplicate()
	if current not in sizes:
		sizes.append(current)
		sizes.sort()
	return sizes.map(func(s: int) -> Array: return ["%d%%" % s, s])


## Tell every player, for the next video each one opens. False where the video library is missing or predates this.
static func apply(id: String, percent: int) -> bool:
	if not ClassDB.class_exists(&"VlcPlayer") or not ClassDB.class_has_method(&"VlcPlayer", &"set_subtitle_style"):
		print("[Subtitles] no video library that takes a style")
		return false
	ClassDB.class_call_static(&"VlcPlayer", &"set_subtitle_style", family(id), percent)
	return true
