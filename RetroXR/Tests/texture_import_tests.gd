## texture_import_tests — a 3D model's textures reach the GPU compressed.
##
## A GLB's extracted textures import as Lossless, with "Detect 3D" set to flip
## them to VRAM Compressed the first time the EDITOR draws one. Imported headless,
## or never opened, they are never drawn: 101 of them shipped that way until
## 2026-09-30, every cartridge and console from that month. Lossless on a Quest
## means a PNG decoded on the CPU at load and uploaded as RGBA8 — ~532 MiB of
## them against ~100 MiB as ETC2 / ASTC, and slower to load.
##
## So this walks res://imported-assets and fails on any raster texture that does
## not import VRAM Compressed with mipmaps and a mobile (ETC2/ASTC) file, and on
## any normal map not imported as one (two channels; the engine rebuilds Z).
## High Quality (ASTC 4x4 on a Quest) is chosen per texture and is not checked:
## tools.md says which textures want it and how that was measured.
##
## Since 2026-12-04 most of them import with 4.8's STREAMED importer
## (`streamed_texture_2d`, performance.md "Texture streaming"): it always
## compresses for the GPU and always builds mipmaps, so it has neither option;
## what still applies is the mobile file and the normal-map setting.
##
## The menu's shipped tile pictures (res://Textures/menu_thumbs, 412 of them,
## 256 x 256 with transparency) are flat pictures, drawn at their own size: they
## import VRAM Compressed WITHOUT mipmaps (a quarter of RGBA8; 2026-12-03 they
## were Godot's default Lossless, 19 MB of the Quest's textures for 72 of them).
## A new one arrives Lossless unless its .import is set, which `thumbs/` catches.
##
## The system icons (res://Textures/SystemIcons, 271 SVGs, 213-330 px, drawn
## from 60 px list rows up to the compact tiles) import VRAM Compressed, High
## Quality (BPTC on desktop, ASTC 4x4 on a Quest: DXT5 blotched their small
## red details) WITH mipmaps, for the 60 px rows. They were Lossless without
## mipmaps until 2026-12-04: ~61 MB loaded, ~20 MB now. `icons/` holds them.
##
## Reads .import files only; no renderer, no device.
##
##   "$godot" --headless --path RetroXR res://Tests/texture_import_tests.tscn
extends "res://Tests/test_suite.gd"

const ROOT := "res://imported-assets"
const THUMBS := "res://Textures/menu_thumbs"
const ICONS := "res://Textures/SystemIcons"
const STREAMED := "streamed_texture_2d"
# Drawn by shaders that never read UV (the street projects its panoramas from VERTEX), so 4.8's
# streaming gets no feedback for them and leaves them at their smallest mip: never streamed.
# The Chicago High-Rise samples its own by direction, floor plan and lightmap UV.
const NEVER_STREAMED := ["res://imported-assets/bedroom/street/", "res://imported-assets/chicago_tower/",
	"res://imported-assets/room_finishes/"]
const RASTER := ["png", "jpg", "jpeg", "webp", "tga", "bmp"]
## "normal" as a word of the file name: _normal, Normal_, NormalGL. Not
## "trees_NormalTree_Bark", which is a tree's bark.
const NORMAL_NAME := "(?i)(^|[_. -])normal(gl|dx)?([_. -]|$)"


func _ready() -> void:
	suite_tag = "teximport"
	var imports: Array[String] = []
	_walk(ROOT, imports)
	var textures := 0
	var lossless: Array[String] = []
	var no_mips: Array[String] = []
	var no_mobile: Array[String] = []
	var normals: Array[String] = []
	var streamed := 0
	var wrongly_streamed: Array[String] = []
	var normal_name := RegEx.create_from_string(NORMAL_NAME)
	for path: String in imports:
		var cfg := ConfigFile.new()
		if cfg.load(path) != OK:
			continue
		var importer := str(cfg.get_value("remap", "importer", ""))
		if importer != "texture" and importer != STREAMED:
			continue
		var src := path.trim_suffix(".import")
		# An .import left behind by a deleted image imports nothing.
		if not FileAccess.file_exists(src):
			continue
		textures += 1
		if importer == STREAMED:
			streamed += 1
			for dir: String in NEVER_STREAMED:
				if src.begins_with(dir):
					wrongly_streamed.append(src)
		elif int(cfg.get_value("params", "compress/mode", 0)) != 2:
			lossless.append(src)
			continue
		elif not bool(cfg.get_value("params", "mipmaps/generate", false)):
			no_mips.append(src)
		if not (cfg.has_section_key("remap", "path.etc2") or cfg.has_section_key("remap", "path.astc")):
			no_mobile.append(src)
		if normal_name.search(src.get_file().get_basename()) != null \
				and int(cfg.get_value("params", "compress/normal_map", 0)) != 1:
			normals.append(src)

	# A walk that finds nothing passes every case below.
	_ok(textures >= 100, "found the model textures (%d)" % textures)
	# The streamed importer is what keeps a far object's textures small; a mass
	# revert to the plain one would pass every case below.
	_ok(streamed >= 790, "most of them stream (%d of %d)" % [streamed, textures])
	_ok(wrongly_streamed.is_empty(), "nothing a UV-less shader draws streams (it stays blurry)", _list(wrongly_streamed))
	_ok(lossless.is_empty(), "every model texture imports VRAM Compressed", _list(lossless))
	_ok(no_mips.is_empty(), "...with mipmaps", _list(no_mips))
	_ok(no_mobile.is_empty(), "...and an ETC2 or ASTC file for the Quest", _list(no_mobile))
	_ok(normals.is_empty(), "every normal map imports as a normal map", _list(normals))

	_uvless()
	_thumbs()
	_icons()
	_finish()


## A shader that works out its own texture coordinates and never reads UV is not heard by
## streaming, so whatever it draws stays at its smallest mip (the bedroom's walls, carpet and
## tables did, 2026-12-04 to 12-24). Found by reading every shader and every scene that sets one
## up in a material, so a new one needs no line in NEVER_STREAMED.
func _uvless() -> void:
	var deaf: Array[String] = []
	var shaders: Array[String] = []
	_files("res://Shaders", ["gdshader"], shaders)
	var uv := RegEx.create_from_string("(?<![\\w.])UV\\b")
	var sampler := RegEx.create_from_string("uniform\\s+(\\w+\\s+)?sampler2D")
	for path: String in shaders:
		var code := _shader_code(path, {})
		if code.contains("shader_type spatial") and sampler.search(code) != null \
				and uv.search(code) == null and not code.contains("STREAMING_LOD"):
			deaf.append(path)
	_ok("res://Shaders/pbr_surface.gdshader" in deaf, "uvless/ the scan finds the room surfaces' shader (%d found)" % deaf.size())

	var scenes: Array[String] = []
	_files("res://Scenes", ["tscn", "tres"], scenes)
	_files(ROOT, ["tscn", "tres"], scenes)
	var resource := RegEx.create_from_string("\\[ext_resource type=\"(Texture2D|Shader)\"[^\\n]*path=\"([^\"]+)\"[^\\n]* id=\"([^\"]+)\"")
	var used := RegEx.create_from_string("(?m)^(shader|shader_parameter/\\w+) = ExtResource\\(\"([^\"]+)\"\\)")
	var drawn := {}
	for path: String in scenes:
		var text := FileAccess.get_file_as_string(path)
		var names := {}
		for m: RegExMatch in resource.search_all(text):
			names[m.get_string(3)] = m.get_string(2)
		if not names.values().any(func(n: String) -> bool: return n in deaf):
			continue
		for block: String in text.split("\n["):
			var textures: Array[String] = []
			var by_deaf := false
			for m: RegExMatch in used.search_all(block):
				var target := str(names.get(m.get_string(2), ""))
				if m.get_string(1) == "shader":
					by_deaf = target in deaf
				else:
					textures.append(target)
			if by_deaf:
				for t: String in textures:
					drawn[t] = path.get_file()
	_ok(drawn.size() >= 13, "uvless/ found the textures such shaders draw (%d)" % drawn.size())
	var stuck: Array[String] = []
	for t: String in drawn:
		var cfg := ConfigFile.new()
		if cfg.load(t + ".import") == OK and str(cfg.get_value("remap", "importer", "")) == STREAMED:
			stuck.append("%s (%s)" % [t, drawn[t]])
	_ok(stuck.is_empty(), "uvless/ none of them streams (it would stay blurry)", _list(stuck))


## A shader's code with its includes in place and its comments out.
func _shader_code(path: String, seen: Dictionary) -> String:
	if seen.has(path) or not FileAccess.file_exists(path):
		return ""
	seen[path] = true
	var code := RegEx.create_from_string("(?<!:)//[^\\n]*").sub(FileAccess.get_file_as_string(path), "", true)
	code = RegEx.create_from_string("(?s)/\\*.*?\\*/").sub(code, "", true)
	for m: RegExMatch in RegEx.create_from_string("#include\\s+\"([^\"]+)\"").search_all(code):
		var inner := m.get_string(1)
		if not inner.begins_with("res://"):
			inner = path.get_base_dir().path_join(inner).simplify_path()
		code += _shader_code(inner, seen)
	return code


func _files(dir_path: String, extensions: Array[String], out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for f: String in dir.get_files():
		if f.get_extension() in extensions:
			out.append(dir_path.path_join(f))
	for d: String in dir.get_directories():
		_files(dir_path.path_join(d), extensions, out)


func _thumbs() -> void:
	var imports: Array[String] = []
	_walk(THUMBS, imports)
	var found := 0
	var lossless: Array[String] = []
	var with_mips: Array[String] = []
	for path: String in imports:
		var cfg := ConfigFile.new()
		if cfg.load(path) != OK or str(cfg.get_value("remap", "importer", "")) != "texture":
			continue
		if not FileAccess.file_exists(path.trim_suffix(".import")):
			continue
		found += 1
		if int(cfg.get_value("params", "compress/mode", 0)) != 2:
			lossless.append(path.trim_suffix(".import"))
		elif bool(cfg.get_value("params", "mipmaps/generate", false)):
			with_mips.append(path.trim_suffix(".import"))
	_ok(found >= 100, "thumbs/ found the shipped tile pictures (%d)" % found)
	_ok(lossless.is_empty(), "thumbs/ every shipped tile picture imports VRAM Compressed", _list(lossless))
	_ok(with_mips.is_empty(), "thumbs/ ...and without mipmaps (drawn at its own size)", _list(with_mips))


func _icons() -> void:
	var imports: Array[String] = []
	var dir := DirAccess.open(ICONS)
	if dir:
		for f: String in dir.get_files():
			if f.ends_with(".svg.import"):
				imports.append(ICONS.path_join(f))
	var found := 0
	var wrong: Array[String] = []
	for path: String in imports:
		var cfg := ConfigFile.new()
		if cfg.load(path) != OK or str(cfg.get_value("remap", "importer", "")) != "texture":
			continue
		if not FileAccess.file_exists(path.trim_suffix(".import")):
			continue
		found += 1
		if int(cfg.get_value("params", "compress/mode", 0)) != 2 \
				or not bool(cfg.get_value("params", "compress/high_quality", false)) \
				or not bool(cfg.get_value("params", "mipmaps/generate", false)):
			wrong.append(path.trim_suffix(".import"))
	_ok(found >= 200, "icons/ found the system icons (%d)" % found)
	_ok(wrong.is_empty(), "icons/ every system icon imports VRAM Compressed, High Quality, with mipmaps", _list(wrong))


func _walk(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for f: String in dir.get_files():
		if f.ends_with(".import") and f.trim_suffix(".import").get_extension().to_lower() in RASTER:
			out.append(dir_path.path_join(f))
	for d: String in dir.get_directories():
		_walk(dir_path.path_join(d), out)


func _list(paths: Array[String]) -> String:
	if paths.is_empty():
		return ""
	var shown := ", ".join(paths.slice(0, 5))
	return shown + (" and %d more" % (paths.size() - 5) if paths.size() > 5 else "")

