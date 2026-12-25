## RoomTextures — the player's own pictures for walls, floors and ceilings: whatever images are in `<data root>/textures/`.
##
## Each one is a finish on the Room Options page like the shipped ones (RoomFinishes), for any surface. PNG, JPG and WebP,
## of any size and shape, in the folder or in a folder inside it (a downloaded texture set, unzipped). The name says the
## rest, all of it optional:
##
##   red brick.jpg             a picture, one tile of it a meter wide
##   red brick 80cm.jpg        a tile 80 cm wide (cm, mm, m, in or ft)
##   red brick_normal.png      its normal map (OpenGL), and _roughness and _ao: in rooms lit by Godot's lights
##   Bricks001_1K-JPG_Color    the names ambientCG and Poly Haven give their files work as they are
##
## Read and prepared on the worker pool: shrunk to what the machine draws, given mipmaps and, on a Quest, compressed for
## its GPU. Until that is done a wall keeps the room's own look; then everything in the group WAITERS is told.
##
## A finish's id is "file:" and the picture's path in the folder, and a saved room keeps it: a file renamed is another
## finish. Other players in a session have no such file and see the room's own wall.
class_name RoomTextures
extends RefCounted

const PREFIX := "file:"
const EXTENSIONS := ["png", "jpg", "jpeg", "webp"]
## Told `room_texture_ready(finish_id)` when a picture can be worn.
const WAITERS := &"room_texture_waiter"
const DEFAULT_METERS := 1.0
## Past this the rest of the folder is left out, and said to be: it is a list to pick from by hand.
const MAX_FILES := 400
const MAX_BYTES := 64 * 1024 * 1024
const MAX_PX_DESKTOP := 2048
const MAX_PX_MOBILE := 1024

## What the end of a name says a file is. "" is a map nothing here draws.
const ROLES := {
	"color": "picture", "colour": "picture", "col": "picture", "albedo": "picture", "diffuse": "picture", "diff": "picture",
	"basecolor": "picture", "base_color": "picture",
	"normal": "normal", "normalgl": "normal", "normal_gl": "normal", "nor": "normal", "nor_gl": "normal",
	"roughness": "roughness_tex", "rough": "roughness_tex",
	"ao": "ao", "ambientocclusion": "ao", "ambient_occlusion": "ao",
	"normaldx": "", "normal_dx": "", "nor_dx": "", "displacement": "", "disp": "", "height": "", "metalness": "",
	"metallic": "", "arm": "", "bump": "",
}
const METERS_IN := {"mm": 0.001, "cm": 0.01, "m": 1.0, "in": 0.0254, "ft": 0.3048}

## Suites and probes: a folder of their own in place of the player's.
static var dir_override := ""

## finish id -> its row, as RoomFinishes has them, with `file` true and paths outside the project.
static var _rows: Dictionary = {}
static var _scanned := false
## finish id -> {texture, normal, roughness_tex, ao}, once read. {} for a file that could not be.
static var _read: Dictionary = {}
static var _reading: Dictionary = {}


static func folder() -> String:
	return dir_override if not dir_override.is_empty() else RomLibrary.default_textures_root()


static func is_file(finish_id: String) -> bool:
	return finish_id.begins_with(PREFIX)


static func rows() -> Dictionary:
	if not _scanned:
		scan()
	return _rows


## Look in the folder again. A picture that was replaced under its name is read again if anything wears it.
static func scan() -> void:
	_scanned = true
	var was := _rows
	_rows = {}
	var root := folder()
	var places := {"": _pictures_in(root)}
	var dir := DirAccess.open(root)
	if dir != null:
		for sub: String in dir.get_directories():
			if not sub.begins_with("."):
				places[sub] = _pictures_in(root.path_join(sub))
	var left := MAX_FILES
	for sub: String in places:
		var files: PackedStringArray = places[sub]
		if files.size() > left:
			print("[RoomTextures] more than %d pictures in %s: the rest are left out" % [MAX_FILES, root])
			files = files.slice(0, left)
		left -= files.size()
		_rows.merge(describe(root, sub, files))
	for id: String in _rows:
		_rows[id]["stamp"] = _stamp(_rows[id])
		if was.has(id) and was[id]["stamp"] != _rows[id]["stamp"] and _read.has(id):
			print("[RoomTextures] %s has changed: read again" % id)
			_read.erase(id)
			pictures(id)
	if _rows.keys() != was.keys():
		print("[RoomTextures] %d of the player's own in %s" % [_rows.size(), root])


static func _pictures_in(path: String) -> PackedStringArray:
	var out := PackedStringArray()
	for file: String in DirAccess.get_files_at(path) if DirAccess.dir_exists_absolute(path) else PackedStringArray():
		# "._name" is what a Mac leaves beside every file it copies.
		if not file.begins_with(".") and file.get_extension().to_lower() in EXTENSIONS:
			out.append(file)
	return out


static func _stamp(r: Dictionary) -> String:
	var out := PackedStringArray()
	for key: String in ["texture", "normal", "roughness_tex", "ao"]:
		if r.has(key):
			out.append("%s:%d" % [r[key], FileAccess.get_modified_time(r[key])])
	return "|".join(out)


## The finishes one folder's files make: each picture, with the maps that are named after it.
static func describe(root: String, sub: String, files: PackedStringArray) -> Dictionary:
	var sets := {}
	for file: String in files:
		var said := parse_name(file.get_basename())
		var key := str(said["name"]).to_lower()
		if not sets.has(key):
			sets[key] = {"pictures": [], "plain": [], "maps": {}}
		var one: Dictionary = sets[key]
		said["file"] = file
		match str(said["role"]):
			"none":
				(one["plain"] as Array).append(said)
			"picture":
				(one["pictures"] as Array).append(said)
			_:
				(one["maps"] as Dictionary)[file] = said
	var out := {}
	for key: String in sets:
		var one: Dictionary = sets[key]
		# A set's own color map, before the preview of it that comes in the same download.
		var chosen: Array = one["pictures"] if not (one["pictures"] as Array).is_empty() else one["plain"]
		var maps: Dictionary = one["maps"]
		if chosen.is_empty():
			# "wall rough.jpg" and nothing it could be the roughness of: a picture with an unlucky name.
			for file: String in maps:
				var alone: Dictionary = (maps[file] as Dictionary).duplicate()
				alone["name"] = str(alone["whole"])
				chosen.append(alone)
			maps = {}
		for said: Dictionary in chosen:
			var rel := str(said["file"]) if sub.is_empty() else sub.path_join(said["file"])
			var row := {"label": str(said["name"]) if chosen.size() == 1 else "%s (%s)" % [said["name"],
					str(said["file"]).get_extension()],
				"for": RoomFinishes.KINDS, "file": true, "texture": root.path_join(rel), "meters": said["meters"]}
			for file: String in maps:
				var map: Dictionary = maps[file]
				if not str(map["role"]).is_empty():
					row[map["role"]] = root.path_join(file if sub.is_empty() else sub.path_join(file))
				# The size may be on any of them.
				if not said["sized"] and map["sized"]:
					row["meters"] = map["meters"]
			out[PREFIX + rel] = row
	return out


## What a file's name, without its extension, says: {name, role, meters, sized, whole}. `role` is "none" for a name that
## ends in no role, and "" for a map that is not drawn.
static func parse_name(stem: String) -> Dictionary:
	var left := stem
	# The size of the picture in a downloaded set's name: "_1K-JPG", "_2k". It is nothing to the wall.
	left = RegEx.create_from_string("(?i)[ _-]+\\d{1,2}k([ _-]+(jpg|png))?(?=$|[ _-])").sub(left, "", true)
	var meters := DEFAULT_METERS
	var sized := false
	var size := RegEx.create_from_string("(?i)(^|[ _-])(\\d+(\\.\\d+)?) ?(mm|cm|m|in|ft)(?=$|[ _-])")
	var found := size.search(left)
	if found != null:
		var said := float(found.get_string(2)) * float(METERS_IN[found.get_string(4).to_lower()])
		if said > 0.0:
			meters = clampf(said, 0.02, 50.0)
			sized = true
			left = left.substr(0, found.get_start()) + left.substr(found.get_end())
	var whole := _tidy(left)
	var role := "none"
	var low := left.to_lower()
	var end := ""
	for word: String in ROLES:
		for gap: String in ["_", "-", " "]:
			# The longest that fits: "nor_gl" is not a "gl", and "base_color" is not a "color".
			if word.length() > end.length() and low.ends_with(gap + word) and low.length() > word.length() + 1:
				end = word
	if not end.is_empty():
		role = str(ROLES[end])
		left = left.substr(0, left.length() - end.length() - 1)
	var name := _tidy(left)
	return {"name": name if not name.is_empty() else stem, "role": role, "meters": meters, "sized": sized,
		"whole": whole if not whole.is_empty() else stem}


static func _tidy(text: String) -> String:
	return RegEx.create_from_string("[ _]+").sub(text, " ", true).strip_edges().trim_suffix("-").strip_edges()


# ── pictures ──────────────────────────────────────────────────────────────────

## A finish's textures, {} until they have been read (and for a file that cannot be). Asking has them read.
static func pictures(finish_id: String) -> Dictionary:
	if _read.has(finish_id):
		return _read[finish_id]
	var r: Dictionary = rows().get(finish_id, {})
	if r.is_empty() or _reading.has(finish_id):
		return {}
	_reading[finish_id] = r["stamp"]
	var mobile := OS.has_feature("mobile")
	var compress := mobile and _can_compress()
	BackgroundTask.start(func() -> void:
		var images := {}
		for key: String in ["texture", "normal", "roughness_tex", "ao"]:
			if r.has(key):
				var img := read_picture(str(r[key]), MAX_PX_MOBILE if mobile else MAX_PX_DESKTOP, key == "normal", compress)
				if img != null:
					images[key] = img
		RoomTextures._arrived.call_deferred(finish_id, str(r["stamp"]), images), false, "room texture")
	return {}


static func _arrived(finish_id: String, stamp: String, images: Dictionary) -> void:
	_reading.erase(finish_id)
	if str((_rows.get(finish_id, {}) as Dictionary).get("stamp", "")) != stamp:
		# Replaced or taken away while it was being read.
		if _rows.has(finish_id):
			pictures(finish_id)
		return
	var out := {}
	if images.has("texture"):
		for key: String in images:
			out[key] = ImageTexture.create_from_image(images[key])
		var img: Image = images["texture"]
		print("[RoomTextures] %s: %d x %d%s, maps %s" % [finish_id, img.get_width(), img.get_height(),
			" compressed" if img.is_compressed() else "", ", ".join(images.keys())])
	_read[finish_id] = out
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and not out.is_empty():
		tree.call_group(WAITERS, &"room_texture_ready", finish_id)


## On a worker: one file, ready for the GPU, or null with the reason logged. What it is comes from its first bytes: a JPG
## named .png is common, and Godot goes by the name.
static func read_picture(path: String, max_px: int, is_normal: bool, compress: bool) -> Image:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_warning("[RoomTextures] cannot open %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return null
	if f.get_length() > MAX_BYTES:
		push_warning("[RoomTextures] %s is %d MB: too big to use" % [path, f.get_length() / 1048576])
		return null
	var bytes := f.get_buffer(f.get_length())
	f.close()
	var img := Image.new()
	var err := ERR_FILE_UNRECOGNIZED
	if bytes.size() > 12:
		if bytes[0] == 0x89 and bytes[1] == 0x50:
			err = img.load_png_from_buffer(bytes)
		elif bytes[0] == 0xFF and bytes[1] == 0xD8:
			err = img.load_jpg_from_buffer(bytes)
		elif bytes.slice(0, 4).get_string_from_ascii() == "RIFF":
			err = img.load_webp_from_buffer(bytes)
	if err != OK or img.is_empty():
		push_warning("[RoomTextures] %s is not a PNG, JPG or WebP that can be read (%s)" % [path, error_string(err)])
		return null
	# A block-compressed picture is made of 4 x 4 blocks.
	var shrink := minf(1.0, float(max_px) / float(maxi(img.get_width(), img.get_height())))
	var size := Vector2i(maxi(4, roundi(img.get_width() * shrink / 4.0) * 4), maxi(4, roundi(img.get_height() * shrink / 4.0) * 4))
	img.convert(Image.FORMAT_RGB8)
	if size != img.get_size():
		img.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS if shrink < 1.0 else Image.INTERPOLATE_BILINEAR)
	img.generate_mipmaps(is_normal)
	if compress:
		img.compress(Image.COMPRESS_ETC2, Image.COMPRESS_SOURCE_NORMAL if is_normal else Image.COMPRESS_SOURCE_SRGB)
	return img


## Asked rather than assumed: only RetroXR's own Quest engine has the encoder (PDFBook._can_compress_pages).
static func _can_compress() -> bool:
	return Image.create(4, 4, false, Image.FORMAT_RGB8).compress(Image.COMPRESS_ETC2) == OK


## For tests, which share process state.
static func forget() -> void:
	_rows = {}
	_read = {}
	_reading = {}
	_scanned = false
