## Which decoder libVLC uses for each clip, what it costs, and whether the picture is right: every clip in
## the folder, once in software and once with the headset's or the graphics card's decoder. WINDOWED, never --headless.
##
## On a Quest: export the preset "Quest transfer probe" with `run/main_scene.transferprobe` set to this scene
## for the export only, put the clips in its files folder under `videos/` (chmod 777, quest-device.md) and the
## arguments, one a line, in user://vlcdecode.cfg.
##
##   --seconds=2.0   measured per leg, after a second to settle
##   --idle=2.0      how long the app is measured with no video first
##   --players=1     the same clip this many times at once
##   --only=h264     clips with this in the name
##   --legs=sw_gpu,hw_direct   the ways to try, of: sw_ (libVLC's decoder) and hw_ (the device's), each with who
##                   turns the YUV into RGBA: `cpu` (libVLC) or `gpu` (YuvToRgba). `hw_direct` is the decoder drawing
##                   into the texture itself (SurfaceVideo, a Quest's only). What the game does is the default two;
##                   sw_gpu,hw_gpu on Windows, where XENU_VLC_HW=dxva2 tries the older decoder, and on Linux, where
##                   XENU_VLC_HW=vaapi_drm tries an NVIDIA card too (extensions.md, "vlc-godot")
##   --styles=sans:100,serif:150   every leg once for each of these subtitle styles (SubtitleStyle id : percent)
##   --cycles=N      open and shut each clip N times instead, some before a picture has come, and say what the process
##                   holds afterward (files open, memory): the second half must hold no more than the first (a Quest
##                   needs 60 or more to be warm). Its exit code counts too
##   --dir=<path>    the clips' folder, instead of the data root's videos/
##
## A clip of a still pattern with its true picture beside it (<clip>.png) has every leg compared with that, tile by
## tile (`off by`, 0-255; a wrong stride, crop or color matrix is far over 10). ffmpeg makes one, with the clip's own
## matrix (bt709 for HD, bt601 below):
##   ffmpeg -i clip.mp4 -frames:v 1 -vf scale=in_color_matrix=bt709:in_range=tv,format=rgb24 clip.png
## A clip named subs_* is one plain dark color with a line of white text as its subtitle, always on: every leg must
## show the text, and must lose it when the subtitles are switched off.
## Each leg's last picture is saved as user://vlcdecode/<clip>_<leg>.png.
## Lines: `[vlcdecode]`. Exit 0, 1 when a leg showed nothing, a picture is wrong, or a headset decoded in software
## what it has a decoder for (HARDWARE), 2 on the safety timer.
extends Node

const CFG := "user://vlcdecode.cfg"
const OUT := "user://vlcdecode"
const TILES := 16
## What a Quest 3 has a hardware decoder for and libVLC's MediaCodec module asks it for (AV1 with a patch of ours).
const HARDWARE: Array[String] = ["h264", "hevc", "vp9", "av1"]

var _seconds := 2.0
var _idle := 2.0
var _players := 1
var _cycles := 0
var _only := ""
var _dir := ""
var _legs := PackedStringArray(["sw_gpu", "hw_direct"])
var _styles := PackedStringArray([""])
var _bad := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() and FileAccess.file_exists(CFG):
		args = FileAccess.get_file_as_string(CFG).split("\n", false)
	for a in args:
		var kv := a.strip_edges().trim_prefix("--").split("=")
		if kv.size() == 2:
			match kv[0]:
				"seconds": _seconds = float(kv[1])
				"idle": _idle = float(kv[1])
				"players": _players = int(kv[1])
				"cycles": _cycles = int(kv[1])
				"only": _only = kv[1]
				"dir": _dir = kv[1]
				"styles": _styles = kv[1].split(",", false)
				"legs": _legs = kv[1].split(",", false)
	get_tree().create_timer(170.0).timeout.connect(func() -> void:
		print("[vlcdecode] gave up")
		get_tree().quit(2))
	if not ClassDB.class_exists("VlcPlayer"):
		print("[vlcdecode] no VlcPlayer: its library did not load")
		get_tree().quit(1)
		return
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	LoadingOverlay.suspend()
	Engine.max_fps = 72
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var dir := _dir if not _dir.is_empty() else DataPaths.media_root().path_join("videos")
	await get_tree().create_timer(1.0).timeout
	var idle := _cpu()
	await get_tree().create_timer(_idle).timeout
	_window("no video", _idle)
	print("[vlcdecode] idle: %.2f cores; clips in %s" % [(_cpu() - idle) / _idle, dir])
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() == "png" or (not _only.is_empty() and not f.contains(_only)):
			continue
		var truth := dir.path_join(f.get_basename() + ".png")
		var right := Image.load_from_file(truth) if FileAccess.file_exists(truth) else null
		for n in _legs.size() * _styles.size():
			var leg := _legs[n % _legs.size()]
			var style := _styles[n / _legs.size()]
			if not style.is_empty():
				SubtitleStyle.apply(style.get_slice(":", 0), int(style.get_slice(":", 1)))
			if _cycles > 0:
				await _open_and_shut(dir.path_join(f), leg)
				continue
			var got := await _leg(dir.path_join(f), leg, right, style.replace(":", "_"))
			# libVLC falls back to its own decoder without a word, and its pictures are planar: a headset's are not.
			if OS.get_name() == "Android" and leg.begins_with("hw_") and not got.is_empty() \
					and got != ("ANOP" if leg == "hw_direct" else "NV12") \
					and HARDWARE.any(func(c: String) -> bool: return f.contains(c)):
				_bad += 1
				print("[vlcdecode] %s %s: %s, FELL BACK" % [f, leg, got])
	print("[vlcdecode] done, %d bad" % _bad)
	get_tree().quit(1 if _bad > 0 else 0)


## Returns what the decoder handed over ("NV12", "I420"; "ANOP" is a picture it drew itself).
func _leg(path: String, leg: String, right: Image, style := "") -> String:
	var all: Array[Object] = []
	for i in _players:
		all.append(_player(path, leg))
	var opened := Time.get_ticks_msec()
	var first := -1
	while Time.get_ticks_msec() - opened < 1000:
		await _frame(all)
		if first < 0 and all[0].get_frame_count() > 0:
			first = Time.get_ticks_msec() - opened
	var cpu := _cpu()
	var t := Time.get_ticks_usec()
	var before := _count(all)
	var main := 0
	while Time.get_ticks_usec() - t < _seconds * 1e6:
		main += await _frame(all)
	var took := (Time.get_ticks_usec() - t) / 1e6
	_window(path.get_file() + " " + leg, took)
	var shown := _count(all) - before
	var cores := (_cpu() - cpu) / took
	# A seek has to come back with pictures.
	before = all[0].get_frame_count()
	all[0].set_position(0.5)
	t = Time.get_ticks_usec()
	while Time.get_ticks_usec() - t < 600000:
		await _frame(all)
	var after_seek: int = all[0].get_frame_count() - before
	var chroma: String = all[0].get_decoded_chroma()
	var info: Dictionary = all[0].get_media_info()
	var tex: Texture2D = all[0].get_texture()
	var img: Image = await _picture(tex) if tex != null and shown > 0 else null
	if img != null:
		img.save_png("%s/%s_%s%s.png" % [OUT, path.get_file().get_basename(), leg, "" if style.is_empty() else "_" + style])
	var verdict := "" if img != null else " NOTHING SHOWN"
	if img != null and right != null and img.get_size() != right.get_size():
		verdict = ", %s and not %s WRONG" % [img.get_size(), right.get_size()]
		_bad += 1
	elif img != null and right != null:
		var off := _difference(img, right)
		verdict = ", off by %.0f%s" % [off, " WRONG" if off > 10.0 else ""]
		_bad += int(off > 10.0)
	if img != null and path.get_file().begins_with("subs_"):
		var on := _text_pixels(img)
		all[0].set_subtitle(-1)
		t = Time.get_ticks_usec()
		while Time.get_ticks_usec() - t < 600000:
			await _frame(all)
		var off := _text_pixels(await _picture(all[0].get_texture()))
		var fine := on > 200 and off == 0
		verdict += ", subtitle%s %d pixels, %d switched off%s" % ["" if style.is_empty() else " " + style, on, off, "" if fine else " SUBTITLES WRONG"]
		_bad += int(not fine)
	if img == null or after_seek == 0:
		_bad += 1
	print("[vlcdecode] %s %s: %s %s, %.1f pictures/s each, %.2f cores, first picture %d ms, main %.2f ms/s, lost %d, %d after a seek%s" % [
		path.get_file(), leg, chroma, all[0].get_video_size(), shown / took / _players, cores, first,
		main / 1000.0 / took, info.get("lost_pictures", -1), after_seek, verdict])
	for v in all:
		v.shutdown()
	return chroma


func _player(path: String, leg: String) -> Object:
	var v: Object = ClassDB.instantiate("VlcPlayer")
	v.set_hardware_decoding(leg.begins_with("hw_"))
	v.set_gpu_conversion(not leg.ends_with("_cpu"))
	v.set_direct_rendering(leg.ends_with("_direct"))
	v.set_media_options(PackedStringArray(["input-repeat=65535"]))
	v.open(path, false)
	v.play()
	return v


func _open_and_shut(path: String, leg: String) -> void:
	var held: Array[PackedInt64Array] = []
	var dark := 0
	for i in _cycles:
		var all: Array[Object] = [_player(path, leg)]
		var last: Texture2D = null
		for n in [0, 3, 30][i % 3]:
			await _frame(all)
			last = all[0].get_texture()
		if i % 3 == 2:
			dark += int(last == null)
		all[0].shutdown()
		all.clear()
		await get_tree().process_frame    # with the last picture still held, as a set holds it
		last = null
		if i == _cycles / 2 or i == _cycles - 1:
			await get_tree().create_timer(1.0).timeout
			held.append(_held())
	var more := held[1][0] - held[0][0]
	var leaks := more > 5
	_bad += int(leaks or dark > 0)
	print("[vlcdecode] %s %s: %d times, %d showed nothing; files open %d then %d, memory %d then %d MB%s" % [path.get_file(), leg,
		_cycles, dark, held[0][0], held[1][0], held[0][1], held[1][1], " LEAKS" if leaks else ""])


## The files this process has open, and its memory in MB.
func _held() -> PackedInt64Array:
	var out: Array = []
	OS.execute("ls", ["/proc/%d/fd" % OS.get_process_id()], out)
	OS.execute("cat", ["/proc/%d/status" % OS.get_process_id()], out)
	var files := (out[0] as String).split("\n", false).size() if out.size() > 1 else 0
	var rss := (out[1] as String).get_slice("VmRSS:", 1).get_slice("kB", 0).to_int() / 1024 if out.size() > 1 else 0
	return PackedInt64Array([files, rss])


## What a texture shows, on a surface in a room and through the shader's sRGB, as a television's glass has it: get_image() on the decoder's own reads garbage
## (performance.md, "Frames that never leave the GPU").
func _picture(tex: Texture2D) -> Image:
	var size := Vector2(tex.get_size())
	var view := SubViewport.new()
	view.size = size
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = 1.0
	eye.position.z = 1.0
	eye.environment = Environment.new()
	eye.environment.background_mode = Environment.BG_COLOR
	view.add_child(eye)
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode unshaded;
uniform sampler2D picture : source_color, filter_nearest;
void fragment() { ALBEDO = texture(picture, UV).rgb; }"""
	var quad := MeshInstance3D.new()
	quad.mesh = QuadMesh.new()
	(quad.mesh as QuadMesh).size = Vector2(size.x / size.y, 1.0)
	var paint := ShaderMaterial.new()
	paint.shader = shader
	paint.set_shader_parameter("picture", tex)
	quad.material_override = paint
	view.add_child(quad)
	add_child(view)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := view.get_texture().get_image()
	view.queue_free()
	return img


## One frame of the room: every player's picture uploaded and its sound drained. The microseconds it took.
func _frame(all: Array[Object]) -> int:
	await get_tree().process_frame
	var t := Time.get_ticks_usec()
	for v in all:
		v.update_frame()
		v.read_audio(4096)
	return Time.get_ticks_usec() - t


func _count(all: Array[Object]) -> int:
	var n := 0
	for v in all:
		n += v.get_frame_count()
	return n


## The same places of both pictures, by share of the size: the worst channel of the worst tile. A place on the edge
## of two colors is judged by the better side of it: who smooths the colors across it, and who does not, are both right.
func _difference(a: Image, b: Image) -> float:
	var worst := 0.0
	for y in TILES:
		for x in TILES:
			var at := Vector2i((Vector2(x, y) + Vector2(0.5, 0.5)) / TILES * Vector2(b.get_size()))
			var best := 255.0
			for beside: int in [0, -2, 2]:
				var p := a.get_pixel(at.x + beside, at.y)
				var q := b.get_pixel(at.x + beside, at.y)
				best = minf(best, maxf(absf(p.r - q.r), maxf(absf(p.g - q.g), absf(p.b - q.b))) * 255.0)
			worst = maxf(worst, best)
	return worst


## The near white pixels of a picture that has none of its own.
func _text_pixels(img: Image) -> int:
	var n := 0
	for y in range(img.get_height() / 2, img.get_height()):
		for x in img.get_width():
			n += int(img.get_pixel(x, y).get_luminance() > 0.8)
	return n


## The seconds just measured, for a sampler outside: Windows tells a script nothing of its process's CPU time.
func _window(what: String, seconds: float) -> void:
	if OS.get_name() == "Windows":
		var now := Time.get_unix_time_from_system()
		print("[vlcdecode] window %s pid %d from %.3f to %.3f" % [what, OS.get_process_id(), now - seconds, now])


## The process's CPU seconds (Android and Linux; 0 elsewhere). Through `cat`: Godot's own FileAccess reads nothing
## from /proc on a Quest.
func _cpu() -> float:
	var out: Array = []
	if OS.get_name() == "Windows" or OS.execute("cat", ["/proc/%d/stat" % OS.get_process_id()], out) != 0:
		return 0.0
	var stat: String = out[0]
	var w := stat.substr(stat.rfind(")") + 2).split(" ")
	return (int(w[11]) + int(w[12])) / 100.0 if w.size() > 12 else 0.0
