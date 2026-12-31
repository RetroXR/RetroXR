## What a room of cabinets in attract costs with so many of their videos playing: the Starlight Arcade as a launch boots it,
## `n` real cabinets with a board each in front of the player, and one leg for each number of videos ("Attract Videos
## at Once"). attract_scale_probe is the videos alone, with no room and no cabinet drawn.
##
## On a Quest: export the preset "Quest stutter probe" with `run/main_scene.stutterprobe` set to this scene for the export
## only. Snaps in its files folder as roms/arcade/media/video/<set>.mp4, an empty roms/arcade/<set>.zip beside each, and the
## arguments one a line in user://attractroom.cfg. The GPU's figures are the runtime's own (logcat, VrApi), read between a
## leg's two lines. On a desktop, windowed, with APPDATA and USERPROFILE of a scratch folder: it only tries the probe itself.
##
##   --n=24          cabinets, in rows of eight, every one before the player's eyes
##   --legs=0,3,8,16,24,3   videos at once, in this order: name one twice to see how far a run drifts
##   --seconds=8     measured per leg, after `--settle=5`
## Lines: `[attractroom] leg <k> begins`, `[attractroom] leg <k>: ...`: frames, the late ones, the app's CPU, and each video's
## own pictures a second (its slowest too: a decoder that cannot keep up shows there first). Exit 0, 2 on the safety timer.
extends Node

const Common := preload("res://DevTools/perf/arcade_perf_common.gd")
const CFG := "user://attractroom.cfg"
const ROOM := "arcade"

var _driver := false
var _n := 24
var _legs := PackedStringArray(["0", "3", "8", "16", "24", "3"])
var _seconds := 8.0
var _settle := 5.0
var _cabinets: Array[RetroSystem] = []


func _ready() -> void:
	if not _driver:
		AppPrefs.show_welcome = false
		AppPrefs.arcade_attract_mode = true
		SceneManager.last_room_id = ROOM
		SceneManager.active_slots[ROOM] = "clean"
		var driver := Node.new()
		driver.name = "AttractRoomProbe"
		driver.set_script(get_script())
		driver.set("_driver", true)
		get_tree().root.add_child.call_deferred(driver)
		get_tree().change_scene_to_file.call_deferred("res://Scenes/BootScene.tscn")
		return
	var args := OS.get_cmdline_user_args()
	if FileAccess.file_exists(CFG):
		args.append_array(FileAccess.get_file_as_string(CFG).split("\n", false))
	for a in args:
		var kv := a.trim_prefix("--").split("=")
		match kv[0]:
			"n": _n = int(kv[1])
			"legs": _legs = kv[1].split(",", false)
			"seconds": _seconds = float(kv[1])
			"settle": _settle = float(kv[1])
	get_tree().create_timer(180.0 + _legs.size() * (_seconds + _settle)).timeout.connect(func() -> void:
		print("[attractroom] gave up")
		get_tree().quit(2))
	await _run()
	print("[attractroom] done")
	get_tree().quit(0)


func _run() -> void:
	while not SceneManager.is_scene_content_ready(SceneManager.current_scene_id):
		await get_tree().process_frame
	if SceneManager.current_scene_id != ROOM:
		SceneManager.change_scene(ROOM)
		while not SceneManager.is_scene_content_ready(ROOM):
			await get_tree().process_frame
	await get_tree().create_timer(3.0).timeout
	var roms := PackedStringArray()
	var dir := RomLibrary.rom_dir_for_system("arcade")
	for f in DirAccess.get_files_at(dir.path_join("media/video")):
		roms.append(dir.path_join(f.get_basename() + ".zip"))
	if roms.is_empty():
		print("[attractroom] no snaps under ", dir)
		return
	ArcadeAttract.videos_override = 0
	var eye := _level_the_player()
	print("[attractroom] %s, %s, xr %s, %d snaps, player at %s" % [SceneManager.current_scene_id,
		RenderingServer.get_video_adapter_name(), get_tree().root.use_xr, roms.size(), eye.origin])
	var room := get_tree().current_scene
	for i in _n:
		var sys := Common.spawn_cabinet(room, 0, 1, "arcade_cabinet_generic", "", "")
		var row := int(i / 8)
		var at := Vector3((i % 8 - 3.5) * 1.0 * (1.0 + row * 0.35), 0.0, -(2.6 + row * 1.7))
		sys.global_transform = Transform3D(eye.basis, Vector3(eye.origin.x, 0.0, eye.origin.z) + eye.basis * at)
		# The farther rows stand higher, as in a stand: none is behind another.
		sys.global_position.y = row * 0.9
		await Common.seat_board(room, sys, roms[i % roms.size()])
		(sys.get_model() as RetroSystemModelArcadeCabinet).set_lid_angle_deg(0.0)
		sys.power_on()
		_cabinets.append(sys)
	await get_tree().create_timer(6.0).timeout
	print("[attractroom] %d cabinets stand, %d in attract" % [_cabinets.size(),
		_cabinets.filter(func(s: RetroSystem) -> bool: return s.attracting).size()])
	for leg in _legs:
		await _measure(int(leg))


## The headset may lie on a desk: the origin is turned until its eye is level, 1.6 m up, and stays there.
func _level_the_player() -> Transform3D:
	var cam := get_viewport().get_camera_3d()
	var origin := cam.get_parent() as Node3D
	for body in get_tree().root.find_children("*", "XRToolsPlayerBody", true, false):
		body.set("enabled", false)
	var ahead := -cam.global_basis.z
	ahead.y = 0.0
	var level := Transform3D(Basis.looking_at(ahead.normalized() if ahead.length() > 0.1 else Vector3.FORWARD), cam.global_position)
	level.origin.y = 1.6
	origin.global_transform = level * cam.transform.orthonormalized().affine_inverse()
	return level


func _attracts() -> Array[ArcadeAttract]:
	var out: Array[ArcadeAttract] = []
	for sys in _cabinets:
		for a in sys.find_children("*", "ArcadeAttract", true, false):
			out.append(a as ArcadeAttract)
	return out


func _measure(cap: int) -> void:
	ArcadeAttract.videos_override = cap
	_level_the_player()
	await get_tree().create_timer(_settle).timeout
	print("[attractroom] leg %d begins" % cap)
	var before := {}
	for a in _attracts():
		if a.is_video_playing():
			before[a] = int(a._vlc.get_frame_count())
	var cpu := _cpu()
	var t0 := Time.get_ticks_usec()
	var last := t0
	var frames := PackedFloat32Array()
	while Time.get_ticks_usec() - t0 < _seconds * 1.0e6:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		last = now
	var took := (Time.get_ticks_usec() - t0) / 1.0e6
	var cores := (_cpu() - cpu) / took
	var rates := PackedFloat32Array()
	var chromas := {}
	for a: ArcadeAttract in before:
		if a.is_video_playing():
			rates.append((int(a._vlc.get_frame_count()) - int(before[a])) / took)
			var by := str(a._vlc.get_decoded_chroma())
			chromas[by] = int(chromas.get(by, 0)) + 1
	rates.sort()
	var sum := 0.0
	for r in rates:
		sum += r
	frames.sort()
	var late := 0
	for ms in frames:
		late += int(ms > 20.0)
	print("[attractroom] leg %d: %.1f frames/s, 95%% within %.1f ms, %d late of %d, worst %.0f ms, %.2f cores, %d play (%s), pictures/s %.1f, slowest %.1f, %d draws" % [
		cap, frames.size() / took, frames[int(frames.size() * 0.95)], late, frames.size(), frames[-1], cores, rates.size(), chromas,
		sum / maxi(rates.size(), 1), rates[0] if not rates.is_empty() else 0.0,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])


## The process's CPU seconds, where /proc says them.
func _cpu() -> float:
	var f := FileAccess.open("/proc/self/stat", FileAccess.READ)
	if f == null:
		return 0.0
	var stat := f.get_line()
	var w := stat.substr(stat.rfind(")") + 2).split(" ")
	return (int(w[11]) + int(w[12])) / 100.0
