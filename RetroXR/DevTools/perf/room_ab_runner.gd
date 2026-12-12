## video_transfer_probe --room: the same machines, run INSIDE the real room instead of the probe's
## bare stage, so a transfer path can be judged by what the headset gets. The probe hands this
## runner its machines and swaps the room in as BootScene does (change_scene_to_node), so the room's
## own PlayerRig starts OpenXR and restores the room exactly as a launch does; this node hangs off
## the tree's root and survives the swap.
##
## After --settle seconds (the room loading, the XR session starting) each machine's screen is put
## 1.5 m in front of the player's camera, its core started, and after --warmup the frames are
## measured for --seconds: the interval between frames the main loop sees (what the headset is fed),
## the viewport's measured render time on the CPU and the GPU, the share of frames that missed the
## display's refresh (an interval over 1.5x its period), and each core's fps and transfer counters.
## --machines=0 measures the room alone. XENU_NO_SHARED_FRAMES=1 (--env, Android) is the control leg.
##
##   adb ... user://transfer.cfg: --room=1 --root=user://m64root --core=dolphin --rom=<..>
##       --extra=mupen64plus_next_gles3|<..> --settle=20 --warmup=15 --seconds=60 [--env=XENU_NO_SHARED_FRAMES=1]
extends Node

var specs: Array = []
var root_dir := ""
var settle := 20.0
var warmup := 15.0
var seconds := 60.0
var label := ""

var _machines: Array[Dictionary] = []


func _ready() -> void:
	print("[roomab] %s: room settling %.0fs, %d machine(s), warmup %.0fs, measuring %.0fs"
		% [label, settle, specs.size(), warmup, seconds])
	await get_tree().create_timer(settle).timeout
	var camera := get_viewport().get_camera_3d()
	var refresh := 0.0
	var xr := XRServer.primary_interface
	if xr and xr.is_initialized() and xr.has_method("get_display_refresh_rate"):
		refresh = float(xr.call("get_display_refresh_rate"))
	if refresh <= 0.0:
		refresh = float(DisplayServer.screen_get_refresh_rate())
	print("[roomab] scene=%s camera=%s xr=%s refresh=%.1f Hz" % [
		get_tree().current_scene.name if get_tree().current_scene else "?",
		camera.get_path() if camera else "none", xr.get_name() if xr else "none", refresh])
	for i in specs.size():
		_start_machine(i, camera)
	await get_tree().create_timer(warmup).timeout
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	for m: Dictionary in _machines:
		m["lib"].call("SetVideoTransferProfiling", true)
		m["first"] = m["lib"].GetFrameCount()
	var intervals := PackedFloat64Array()
	var cpu := 0.0
	var gpu := 0.0
	var process := 0.0
	var n := 0
	var started := Time.get_ticks_usec()
	var last := started
	while Time.get_ticks_usec() - started < int(seconds * 1000000.0):
		for m: Dictionary in _machines:
			m["material"].albedo_texture = m["lib"].GetVideoTexture()
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		intervals.append((now - last) / 1000.0)
		last = now
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) \
			+ RenderingServer.get_frame_setup_time_cpu()
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		process += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		n += 1
	var elapsed := (Time.get_ticks_usec() - started) / 1000000.0
	var result := _frame_result(intervals, refresh)
	result["label"] = label
	result["machines"] = specs.size()
	result["seconds"] = snappedf(elapsed, 0.1)
	result["render_cpu_ms"] = snappedf(cpu / maxf(n, 1), 0.01)
	result["render_gpu_ms"] = snappedf(gpu / maxf(n, 1), 0.01)
	result["process_ms"] = snappedf(process / maxf(n, 1), 0.01)
	var cores: Array = []
	for m: Dictionary in _machines:
		m["lib"].call("SetVideoTransferProfiling", false)
		var stats: Dictionary = m["lib"].call("GetVideoTransferStats")
		var frames: int = m["lib"].GetFrameCount() - int(m.get("first", 0))
		var rb: Dictionary = stats.get("readback_total", {})
		cores.append({"core": m["core"], "fps": snappedf(frames / elapsed, 0.1), "failure": m["failed"],
			"readback_ms_per_frame": snappedf(float(rb.get("total_ms", 0.0)) / maxf(float(rb.get("calls", 0)), 1.0), 0.001),
			"host_uploads": int((stats.get("texture_update", {}) as Dictionary).get("calls", 0)),
			"enabled": stats.get("enabled", false)})
	result["cores"] = cores
	print("[roomab] RESULT " + JSON.stringify(result))
	for m: Dictionary in _machines:
		m["lib"].StopContent()
	await get_tree().create_timer(3.0).timeout
	get_tree().quit(0)


func _start_machine(i: int, camera: Camera3D) -> void:
	var lib := Libretro.new()
	add_child(lib)
	var m := {"lib": lib, "core": str(specs[i][0]), "rom": str(specs[i][1]), "failed": ""}
	lib.content_load_failed.connect(func(reason: String) -> void: m["failed"] = reason)
	var screen := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.64, 0.48)
	screen.mesh = quad
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	screen.material_override = material
	add_child(screen)
	# 1.5 m in front of the player, side by side, facing them: where a set on the table would be.
	var basis := camera.global_transform.basis if camera else Basis()
	var origin := camera.global_position if camera else Vector3(0, 1.6, 0)
	var forward := -basis.z
	forward.y = 0.0
	forward = forward.normalized() if forward.length() > 0.01 else Vector3.FORWARD
	var right := forward.cross(Vector3.UP).normalized()
	var offset := (i - (specs.size() - 1) / 2.0) * 0.75
	screen.global_position = origin + forward * 1.5 + right * offset
	screen.look_at(origin, Vector3.UP, true)
	m["material"] = material
	_machines.append(m)
	lib.StartContent(root_dir, m["core"], m["rom"])
	# As a machine with a display does (system.gd): without it the sink takes no audio, the
	# audio brake measures nothing, and a core is paced by its fps ceiling alone (2026-12-11:
	# mupen64plus_next_gles3 then ran ~370 fps on a Quest; the room holds it at 60).
	lib.SetAudioPlaying(true)
	print("[roomab] machine %d: %s %s" % [i, m["core"], m["rom"].get_file()])


## Frame intervals as the headset is fed them: mean, percentiles, and the share that missed the
## display's refresh (an interval over 1.5 periods means at least one refresh had no new frame).
static func _frame_result(intervals: PackedFloat64Array, refresh: float) -> Dictionary:
	var sorted := intervals.duplicate()
	sorted.sort()
	var count := sorted.size()
	var total := 0.0
	for v in sorted:
		total += v
	var period := 1000.0 / refresh if refresh > 0.0 else 0.0
	var missed := 0
	for v in intervals:
		if period > 0.0 and v > 1.5 * period:
			missed += 1
	var pct := func(p: float) -> float:
		return snappedf(sorted[clampi(int(p * (count - 1)), 0, count - 1)], 0.01) if count > 0 else 0.0
	return {"frames": count, "refresh_hz": snappedf(refresh, 0.1),
		"interval_mean_ms": snappedf(total / maxf(count, 1), 0.01), "interval_p50_ms": pct.call(0.5),
		"interval_p95_ms": pct.call(0.95), "interval_p99_ms": pct.call(0.99), "interval_max_ms": pct.call(1.0),
		"missed_refresh_pct": snappedf(100.0 * missed / maxf(count, 1), 0.01)}
