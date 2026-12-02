extends Node3D

## What each suspect HOLDS, in RAM and VRAM: loads a room the way vram_census_probe does, lets it
## settle (the boot's shell warm included), then takes one thing away at a time and reads what came
## back -- the renderer's texture and buffer meters and Godot's own heap. An estimate of a render
## buffer or an atlas is easy to get wrong; what freeing it returns is not.
##
##   "$godot" --path RetroXR --render-thread safe --resolution 320x240 --position 20,20 \
##       res://DevTools/perf/mem_release_probe.tscn -- --scene=res://Scenes/ChicagoHighRiseScene.tscn
##
##   --cached     list what the resource cache holds at baseline and after the settle: every file under
##                res:// that ResourceLoader.has_cached() answers for, by folder and kind (a stand-in for
##                the resource dump 4.7 no longer binds)
##   --settle=N   seconds to let the room settle before the first step (default 25)
##
## Run under a scratch APPDATA (a copy of user://): the room may restore its slot. The steps are
## destructive, so the room is not usable afterwards; the probe quits.

var _scene_path := "res://Scenes/ChicagoHighRiseScene.tscn"
var _settle := 25.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			_scene_path = a.substr(8)
		elif a.begins_with("--settle="):
			_settle = float(a.substr(9))
	get_tree().create_timer(_settle + 180.0).timeout.connect(func() -> void:
		print("[mem] TIMEOUT")
		get_tree().quit(1))
	_run()


func _run() -> void:
	_line("baseline (autoloads only)")
	var cached := OS.get_cmdline_user_args().has("--cached")
	if cached:
		_cached("baseline")
	var packed := load(_scene_path) as PackedScene
	if packed == null:
		print("[mem] could not load %s" % _scene_path)
		get_tree().quit(1)
		return
	var room := packed.instantiate()
	add_child(room)
	get_tree().current_scene = room
	var t := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t) / 1000.0 < _settle:
		await get_tree().create_timer(1.0).timeout
	_line("room settled '%s'  window %s" % [_scene_path.get_file(), get_window().size])
	_viewports()
	if cached:
		_cached("room")
	var root := get_tree().root
	print("[mem] root: msaa_3d=%d screen_space_aa=%d taa=%s scaling_3d mode=%d scale=%.2f debanding=%s hdr2d=%s" % [
		root.msaa_3d, root.screen_space_aa, root.use_taa, root.scaling_3d_mode, root.scaling_3d_scale,
		root.use_debanding, root.use_hdr_2d])
	for we: Node in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		var env := (we as WorldEnvironment).environment
		if env != null:
			print("[mem] env %s: glow=%s ssao=%s ssil=%s ssr=%s sdfgi=%s vfog=%s" % [we.get_path(), env.glow_enabled,
				env.ssao_enabled, env.ssil_enabled, env.ssr_enabled, env.sdfgi_enabled, env.volumetric_fog_enabled])

	await _step("root MSAA off", func() -> void:
		root.msaa_3d = Viewport.MSAA_DISABLED)
	await _step("root screen-space AA off", func() -> void:
		root.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED)
	await _step("root TAA off", func() -> void:
		root.use_taa = false)
	await _step("root 3D scaling bilinear 1.0", func() -> void:
		root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		root.scaling_3d_scale = 1.0)
	await _step("main window -> 320x240", func() -> void:
		get_window().size = Vector2i(320, 240))
	await _step("glow off on every Environment", func() -> void:
		for we: Node in get_tree().root.find_children("*", "WorldEnvironment", true, false):
			var env := (we as WorldEnvironment).environment
			if env != null:
				env.glow_enabled = false)
	for n: Node in get_tree().root.find_children("*", "SubViewport", true, false):
		var sv := n as SubViewport
		var label := "%s (%dx%d)" % [str(sv.get_path()).right(48), sv.size.x, sv.size.y]
		await _step("3D off   " + label, func() -> void:
			sv.disable_3d = true)
		await _step("to 8x8   " + label, func() -> void:
			sv.size = Vector2i(8, 8))
	await _step("ModelWarmer._held cleared (%d assets)" % ModelWarmer._held.size(), func() -> void:
		ModelWarmer._held.clear())
	await _step("SystemIcons cache cleared (%d)" % SystemIcons._cache.size(), func() -> void:
		SystemIcons.forget())
	await _step("the room freed", func() -> void:
		room.queue_free())
	print("[mem] DONE")
	get_tree().quit(0)


## Do one thing, give the renderer frames to let go of what it held, and print the difference.
func _step(what: String, action: Callable) -> void:
	var before := _read()
	action.call()
	for i in range(12):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var after := _read()
	print("[mem] %-64s tex %+8.1f  buf %+7.1f  heap %+8.1f MiB   (now tex %7.1f, heap %7.1f)" % [
		what.left(64), after.x - before.x, after.y - before.y, after.z - before.z, after.x, after.z])


func _line(what: String) -> void:
	var r := _read()
	print("[mem] %s: tex %.1f  buf %.1f  heap %.1f MiB  objects %d  resources %d  nodes %d" % [
		what, r.x, r.y, r.z, Performance.get_monitor(Performance.OBJECT_COUNT),
		Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])


func _read() -> Vector3:
	return Vector3(
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)


func _viewports() -> void:
	for n: Node in get_tree().root.find_children("*", "SubViewport", true, false):
		var sv := n as SubViewport
		print("[mem]   SubViewport %-60s %dx%d 3d=%s own_world=%s msaa=%d update=%d hdr2d=%s" % [
			str(sv.get_path()).right(60), sv.size.x, sv.size.y, not sv.disable_3d, sv.own_world_3d,
			sv.msaa_3d, sv.render_target_update_mode, sv.use_hdr_2d])


## Every resource file the cache holds, grouped. Script sizes are their source; for everything else the
## size is the imported file's (what was read), an indication of what it costs, not a measurement.
func _cached(when: String) -> void:
	var groups: Dictionary = {}
	var scripts := 0
	var script_bytes := 0
	for path: String in _resource_files("res://"):
		if not ResourceLoader.has_cached(path):
			continue
		var ext := path.get_extension()
		var bytes := _imported_size(path)
		if ext == "gd":
			scripts += 1
			script_bytes += bytes
		var parts := path.substr(6).split("/")
		var key := "%-5s %s" % [ext, "/".join(parts.slice(0, mini(2, parts.size() - 1)))]
		var g: Array = groups.get(key, [0, 0])
		g[0] += 1
		g[1] += bytes
		groups[key] = g
	print("[mem] cached at %s: %d scripts (%.1f MiB source)" % [when, scripts, script_bytes / 1048576.0])
	var keys := groups.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return groups[a][1] > groups[b][1])
	for k: String in keys.slice(0, 40):
		print("[mem]   %6d  %8.1f MiB  %s" % [groups[k][0], groups[k][1] / 1048576.0, k])


func _resource_files(dir: String) -> Array:
	var out: Array = []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for sub: String in d.get_directories():
		if sub.begins_with(".") or (dir == "res://" and sub == "android"):
			continue
		out.append_array(_resource_files(dir.path_join(sub)))
	for f: String in d.get_files():
		if f.ends_with(".import") or f.ends_with(".uid"):
			continue
		var ext := f.get_extension()
		if ext in ["gd", "tscn", "scn", "tres", "res", "glb", "gltf", "png", "jpg", "svg", "webp", "wav", "ogg",
				"mp3", "gdshader", "gdshaderinc", "ttf", "otf", "json", "exr", "hdr", "ogv", "obj", "fbx", "blend"]:
			out.append(dir.path_join(f))
	return out


func _imported_size(path: String) -> int:
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(path + ".import") and cfg.load(path + ".import") == OK:
		var dest: Variant = cfg.get_value("deps", "dest_files", [])
		var total := 0
		for f: Variant in dest:
			var fa := FileAccess.open(str(f), FileAccess.READ)
			if fa != null:
				total += fa.get_length()
		if total > 0:
			return total
	var fa2 := FileAccess.open(path, FileAccess.READ)
	return fa2.get_length() if fa2 != null else 0
