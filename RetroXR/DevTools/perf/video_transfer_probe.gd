## Real-core transfer timing. Use an isolated --root containing cores/ and system/.
## Requires a real core/content and a GPU, so this is a tool rather than a test.
## Optional: --seconds, --warmup, --save=<png> (the last frame shown), --api=<hw render>,
## --extra=<core>|<rom> (more machines at once), --change-at=<s>:<key>=<value> (a core
## option mid-run), --shots=<s>,... (sampled captures of every machine at those times).
extends Node3D

const CFG := "user://transfer.cfg"

var _lib: Libretro
var _failed := ""


func _ready() -> void:
	var args: Dictionary = {}
	var env: Array[String] = []
	var opts: Dictionary = {}
	var lines: PackedStringArray = OS.get_cmdline_user_args()
	# A headset has no command line: the same arguments, one a line, in
	# user://transfer.cfg, deleted once read so a crash cannot wedge a relaunch.
	if lines.is_empty() and FileAccess.file_exists(CFG):
		lines = FileAccess.get_file_as_string(CFG).split("\n", false)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CFG))
		print("[transfer] args from %s: %s" % [CFG, " ".join(lines)])
	for raw: String in lines:
		var arg := raw.strip_edges()
		if not (arg.begins_with("--") and arg.contains("=")):
			continue
		var key := arg.get_slice("=", 0).trim_prefix("--")
		var value := arg.substr(arg.find("=") + 1)
		# --env=NAME=VALUE (repeatable): set before the core starts, e.g.
		# XENU_SYNC_READBACK=1 (the synchronous control) or XENU_UNTHROTTLED=1.
		# Android only: on Windows the extension's getenv reads the C runtime's
		# copy, which OS.set_environment does not reach -- set them in the shell.
		# --opt=key=value (repeatable): a core option, e.g. mupen64plus-rdp-plugin=parallel.
		if key == "env":
			env.append(value)
		elif key == "opt":
			opts[value.get_slice("=", 0)] = value.substr(value.find("=") + 1)
		else:
			args[key] = value
	for pair: String in env:
		OS.set_environment(pair.get_slice("=", 0), pair.substr(pair.find("=") + 1))
		print("[transfer] env " + pair)
	if args.has("upload-bench"):
		await _upload_bench(str(args["upload-bench"]), float(args.get("seconds", 6.0)))
		get_tree().quit(0)
		return
	var root_dir := str(args.get("root", ""))
	var core := str(args.get("core", ""))
	var rom := str(args.get("rom", ""))
	if root_dir.begins_with("user://"):
		root_dir = ProjectSettings.globalize_path(root_dir)
	if root_dir.is_empty() or core.is_empty() or rom.is_empty():
		push_error("[transfer] need --root=<isolated core root> --core=<name> --rom=<path>")
		print("[transfer] FAIL missing --root/--core/--rom")
		get_tree().quit(2)
		return
	if not opts.is_empty():
		CoreOptionsStore.merge_values(root_dir, core, opts)
		print("[transfer] core options " + JSON.stringify(opts))
	# --api=vulkan|d3d11|d3d12|gl...: what GET_PREFERRED_HW_RENDER answers, as
	# the room's per-core choice would push it (AppPrefs.hw_render_choices).
	var api := str(args.get("api", ""))
	if not api.is_empty():
		AppPrefs._push_hw_render(api)
		print("[transfer] preferred hw render " + api)
	var seconds := maxf(float(args.get("seconds", 15.0)), 1.0)
	var warmup := maxf(float(args.get("warmup", 5.0)), 0.0)
	# --room=1: the same machines inside the real room, with its XR session (room_ab_runner.gd).
	# --machines=0 runs the room alone, the baseline.
	if args.has("room"):
		_enter_room(args, lines, root_dir, core, rom, seconds, warmup)
		return
	get_tree().create_timer(seconds + warmup + 60.0).timeout.connect(func() -> void: get_tree().quit(1))
	# --extra=<core>|<rom> (repeatable): more machines in the same process, each
	# on its own screen, as a room runs them. Machine 0 is --core/--rom.
	var specs: Array = [[core, rom]]
	for raw: String in lines:
		var a := raw.strip_edges()
		if a.begins_with("--extra="):
			var spec := a.trim_prefix("--extra=")
			specs.append([spec.get_slice("|", 0), spec.substr(spec.find("|") + 1)])
	var camera := Camera3D.new()
	add_child(camera)
	var machines: Array[Dictionary] = []
	for i in specs.size():
		var lib := Libretro.new()
		add_child(lib)
		if not lib.has_method("SetVideoTransferProfiling"):
			push_error("[transfer] rebuild libretro-godot for transfer profiling")
			get_tree().quit(1)
			return
		var m := {"lib": lib, "core": str(specs[i][0]), "rom": str(specs[i][1]), "failed": ""}
		lib.content_load_failed.connect(func(reason: String) -> void: m["failed"] = reason)
		var screen := MeshInstance3D.new()
		screen.mesh = QuadMesh.new()
		screen.position = Vector3(-1.2 * (specs.size() - 1) / 2.0 + 1.2 * i, 0.0, -2.0 - 0.3 * specs.size())
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		screen.material_override = material
		add_child(screen)
		m["material"] = material
		machines.append(m)
		lib.StartContent(root_dir, m["core"], m["rom"])
		print("[transfer] machine %d: %s %s" % [i, m["core"], m["rom"]])
	_lib = machines[0]["lib"]
	# --change-at=<s>:<key>=<value>: a core option on machine 0 that many seconds
	# into the measurement, e.g. ppsspp_internal_resolution=960x544 (a frame of a
	# new size mid-game). --shots=<s>[,<s>...]: sampled captures of every machine
	# at those times, <save-sampled prefix>_m<i>_<s>s.png.
	var change := str(args.get("change-at", ""))
	var change_at := float(change.get_slice(":", 0)) if not change.is_empty() else -1.0
	var change_kv := change.substr(change.find(":") + 1) if not change.is_empty() else ""
	var shots: Array[float] = []
	for t: String in str(args.get("shots", "")).split(",", false):
		shots.append(float(t))
	var sampled_path := str(args.get("save-sampled", ""))
	await get_tree().create_timer(warmup).timeout
	for m: Dictionary in machines:
		m["lib"].call("SetVideoTransferProfiling", true)
		m["first"] = m["lib"].GetFrameCount()
	var started := Time.get_ticks_msec()
	var changed := false
	while Time.get_ticks_msec() - started < seconds * 1000.0:
		var t := (Time.get_ticks_msec() - started) / 1000.0
		for m: Dictionary in machines:
			m["material"].albedo_texture = m["lib"].GetVideoTexture()
		if not changed and change_at >= 0.0 and t >= change_at:
			changed = true
			_lib.SetCoreOption(change_kv.get_slice("=", 0), change_kv.substr(change_kv.find("=") + 1))
			print("[transfer] at %.1fs set %s" % [t, change_kv])
		if not shots.is_empty() and t >= shots[0]:
			var at: float = shots.pop_front()
			if not sampled_path.is_empty():
				for i in machines.size():
					await _capture_sampled(machines[i]["lib"],
						sampled_path.get_basename() + "_m%d_%ds.png" % [i, int(at)])
		await get_tree().process_frame
	for m: Dictionary in machines:
		m["lib"].call("SetVideoTransferProfiling", false)
	if not sampled_path.is_empty():
		await _capture_sampled(_lib, sampled_path)
		for i in range(1, machines.size()):
			await _capture_sampled(machines[i]["lib"], sampled_path.get_basename() + "_m%d.png" % i)
	# --save=<png>: the last frame shown, to check its orientation and colors.
	var save_path := str(args.get("save", ""))
	if not save_path.is_empty():
		# GetVideoImage: the CPU copy, or for a shared-ring frame the GPU copy
		# it reads back (a savestate thumbnail's path).
		var img: Image = _lib.GetVideoImage()
		if img and not img.is_empty():
			img.save_png(save_path)
			print("[transfer] saved " + save_path)
		else:
			print("[transfer] no image to save")
	var all_ok := true
	for i in machines.size():
		var m: Dictionary = machines[i]
		var stats: Dictionary = m["lib"].call("GetVideoTransferStats")
		stats["core"] = m["core"]
		stats["seconds"] = (Time.get_ticks_msec() - started) / 1000.0
		stats["frames"] = m["lib"].GetFrameCount() - int(m["first"])
		stats["failure"] = m["failed"]
		stats["machine"] = i
		print("[transfer] RESULT " + JSON.stringify(stats))
		all_ok = all_ok and str(m["failed"]).is_empty()
	for m: Dictionary in machines:
		m["lib"].StopContent()
	await get_tree().create_timer(2.0).timeout
	get_tree().quit(0 if all_ok else 1)


## Hand the machines to a runner on the tree's root and swap the default room in, as BootScene
## does, so the room's PlayerRig starts XR and restores it as a launch would.
func _enter_room(args: Dictionary, lines: PackedStringArray, root_dir: String, core: String, rom: String,
		seconds: float, warmup: float) -> void:
	var specs: Array = []
	if int(args.get("machines", 1)) > 0:
		specs.append([core, rom])
		for raw: String in lines:
			var a := raw.strip_edges()
			if a.begins_with("--extra="):
				var spec := a.trim_prefix("--extra=")
				specs.append([spec.get_slice("|", 0), spec.substr(spec.find("|") + 1)])
	var runner: Node = load("res://DevTools/perf/room_ab_runner.gd").new()
	runner.name = "RoomAbRunner"
	runner.set("specs", specs)
	runner.set("root_dir", root_dir)
	runner.set("settle", float(args.get("settle", 20.0)))
	runner.set("warmup", warmup)
	runner.set("seconds", seconds)
	runner.set("label", str(args.get("label", "")))
	var room_id: String = SceneManager.default_room()
	var packed := load(RoomCatalog.path_of(room_id)) as PackedScene
	if packed == null:
		print("[roomab] FAIL cannot load room " + room_id)
		get_tree().quit(1)
		return
	var room := packed.instantiate()
	SceneManager.current_scene_id = room_id
	print("[roomab] entering %s" % room_id)
	# The probe is freed by the swap: the give-up timer holds the tree, not this node.
	var tree := get_tree()
	tree.create_timer(float(args.get("settle", 20.0)) + warmup + seconds + 90.0).timeout.connect(
		func() -> void:
			print("[roomab] TIMEOUT")
			tree.quit(1))
	get_tree().root.add_child.call_deferred(runner)
	get_tree().change_scene_to_node.call_deferred(room)


## The frame as a display SAMPLES it -- drawn into a viewport and read back
## from there, not through the texture's own get_image() (a shared-ring
## Texture2DRD reads back through another path). Opaque, as a set's glass shows it.
func _capture_sampled(lib: Libretro, path: String) -> void:
	var vtex: Texture2D = lib.GetVideoTexture()
	if vtex == null:
		print("[transfer] nothing to capture for " + path)
		return
	var sv := SubViewport.new()
	sv.size = Vector2i(vtex.get_width(), vtex.get_height())
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var rect := TextureRect.new()
	rect.texture = vtex
	rect.size = Vector2(sv.size)
	var opaque := ShaderMaterial.new()
	opaque.shader = Shader.new()
	opaque.shader.code = "shader_type canvas_item;\nvoid fragment() { COLOR.a = 1.0; }\n"
	rect.material = opaque
	sv.add_child(rect)
	add_child(sv)
	for i in 4:
		rect.texture = lib.GetVideoTexture()
		await RenderingServer.frame_post_draw
	sv.get_texture().get_image().save_png(path)
	print("[transfer] saved sampled %s (%dx%d, %s)" % [path, vtex.get_width(), vtex.get_height(), vtex.get_class()])
	sv.queue_free()


## --upload-bench=0,1,4: what Godot itself spends uploading an emulator-sized
## frame (640x480 RGBA8), which the transfer counters cannot see -- the
## texture_update counter times only the API call; the staging copy and the GPU
## copy happen in the frame's render. For each count, that many
## ImageTexture.update calls a frame for --seconds, with the viewport's measured
## render CPU/GPU time and the main loop's process time averaged.
func _upload_bench(counts_arg: String, seconds: float) -> void:
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var camera := Camera3D.new()
	add_child(camera)
	var w := 640
	var h := 480
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.4, 0.6))
	var screens: Array[MeshInstance3D] = []
	var textures: Array[ImageTexture] = []
	for i in 4:
		var tex := ImageTexture.create_from_image(img)
		textures.append(tex)
		var screen := MeshInstance3D.new()
		screen.mesh = QuadMesh.new()
		screen.position = Vector3(-1.5 + i, 0, -3.0)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = tex
		screen.material_override = mat
		add_child(screen)
		screens.append(screen)
	var data := img.get_data()
	for count_s: String in counts_arg.split(",", false):
		var count := int(count_s)
		for warm in 30:
			await get_tree().process_frame
		var frames := 0
		var cpu := 0.0
		var gpu := 0.0
		var call_us := 0
		var frame_us := 0
		var last := Time.get_ticks_usec()
		var started := Time.get_ticks_msec()
		while Time.get_ticks_msec() - started < seconds * 1000.0:
			# A different byte each frame, so nothing can skip an unchanged upload.
			data[0] = frames & 0xFF
			var t0 := Time.get_ticks_usec()
			for i in count:
				img.set_data(w, h, false, Image.FORMAT_RGBA8, data)
				textures[i % textures.size()].update(img)
			call_us += Time.get_ticks_usec() - t0
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			frame_us += now - last
			last = now
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) \
				+ RenderingServer.get_frame_setup_time_cpu()
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
			frames += 1
		print("[transfer] UPLOAD %s" % JSON.stringify({
			"uploads_per_frame": count, "frames": frames,
			"frame_ms": frame_us / 1000.0 / frames,
			"update_call_ms": call_us / 1000.0 / frames,
			"render_cpu_ms": cpu / frames, "render_gpu_ms": gpu / frames,
		}))
