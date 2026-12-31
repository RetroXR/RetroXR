## What N cabinets in ATTRACT cost, the videos alone: ArcadeAttract nodes on stand-in hosts, no cabinet
## models and no cores, playing real video snaps from the library. WINDOWED, never --headless (the frames
## are uploaded to a real renderer). It only reads the library.
##
##   "$godot" --path RetroXR --resolution 320x240 --position 20,20 res://DevTools/perf/attract_scale_probe.tscn \
##       -- --n=30 [--cap=3] [--seconds=5] [--system=arcade]
##
## --n         cabinets, in rows of ten in front of the camera, all of them in view
## --cap       videos playing at once (ArcadeAttract.videos_override); left out, this machine's own. 3 is a
##             Quest's automatic
## --short     the still picture only
## --turns     how many times the camera walks from one end of the rows to the other (the hand-over cost)
##
## On a headset: export the preset "Quest transfer probe" with `run/main_scene.transferprobe` set to this scene for the
## export only, put .mp4 files in its roms/arcade/media/video and the arguments in user://attract.cfg. A debug build
## logs libVLC's own trace (tag VLC), which names the decoder it took.
##
## Lines: `[attract_perf] opened`, `still`, `walking`: attract ms a frame on the main thread and its worst
## frame, videos decoding, the process's threads, CPU (cores busy) and memory. Exit 0, 2 on the safety timer.
extends Node3D

## A headset has no command line: the same arguments, one a line, deleted once read.
const CFG := "user://attract.cfg"

var _n := 30
var _seconds := 5.0
var _system := "arcade"
var _turns := 2
var _short := false
var _cap := -1
var _cam: Camera3D
var _hosts: Array[Node3D] = []


class Host extends Node3D:
	var rom_path := ""
	var systemid := ""
	var attract_session := false
	var is_powered_on := false
	var told := false

	func on_media_missing(_rom: String, _systemid: String, _kinds: Array) -> void:
		told = true


func _ready() -> void:
	_short = "--short" in OS.get_cmdline_user_args()
	var args := OS.get_cmdline_user_args()
	if args.is_empty() and FileAccess.file_exists(CFG):
		args = FileAccess.get_file_as_string(CFG).split("\n", false)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CFG))
		_short = "--short" in args
		print("[attract_perf] args from %s: %s" % [CFG, " ".join(args)])
	for a in args:
		var kv := a.trim_prefix("--").split("=")
		if kv.size() != 2:
			continue
		match kv[0]:
			"n": _n = int(kv[1])
			"seconds": _seconds = float(kv[1])
			"system": _system = kv[1]
			"turns": _turns = int(kv[1])
			"cap": _cap = int(kv[1])
	get_tree().create_timer(55.0).timeout.connect(func() -> void: get_tree().quit(2))
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	LoadingOverlay.suspend()
	Engine.max_fps = 72
	_cam = Camera3D.new()
	_cam.fov = 100.0
	add_child(_cam)
	_cam.current = true
	_cam.position = Vector3(0, 1.5, 3)
	var roms := _roms_with_video()
	if roms.is_empty():
		print("[attract_perf] no video snaps under ", RomLibrary.rom_dir_for_system(_system))
		get_tree().quit(1)
		return
	_lookups(roms[0])
	ArcadeAttract.videos_override = _cap
	await _wait(1.0)
	if not _short:
		_say("empty", await _measure(1.5))
	var t := Time.get_ticks_usec()
	for i in _n:
		var h := Host.new()
		h.rom_path = roms[i % roms.size()]
		h.systemid = _system
		h.position = Vector3((i % 10 - 4.5) * 0.9, 1.3, -1.5 * int(i / 10))
		add_child(h)
		_hosts.append(h)
		var at := ArcadeAttract.new()
		h.add_child(at)
		# Its frame is run by _measure, on a clock.
		at.set_process(false)
		var t1 := Time.get_ticks_usec()
		at.start(h)
		ArcadeAttract.ask_missing(h, _system, h.rom_path)    # what the machine asks as it switches on
		if Time.get_ticks_usec() - t1 > 40000 or i % 5 == 0 or i == _n - 1:
			print("[attract_perf] cabinet %d switched on in %.0f ms" % [i, (Time.get_ticks_usec() - t1) / 1000.0])
	print("[attract_perf] opened %d in %.0f ms of the main thread" % [_n, (Time.get_ticks_usec() - t) / 1000.0])
	await _found(t)
	await _measure(4.0)
	_say("still", await _measure(_seconds))
	if not _short:
		_say("walking", await _measure(_seconds, true))
		_say("still again", await _measure(_seconds))
	t = Time.get_ticks_usec()
	for h in _hosts:
		var vlc: Variant = (h.get_child(0) as ArcadeAttract)._vlc
		if vlc != null:
			print("[attract_perf] %s: %d frames, at %d of %d ms" % [h.rom_path.get_file(), vlc.get_frame_count(), vlc.get_time(), vlc.get_length()])
	for h in _hosts:
		h.free()
	print("[attract_perf] closed in %.0f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
	get_tree().quit(0)


## Until every cabinet knows its game's media (a worker looks for it): how long that took, and the worst frame of it.
func _found(since: int) -> void:
	var worst := 0
	var last := Time.get_ticks_usec()
	while _hosts.any(func(h: Node) -> bool: return (h.get_child(0) as ArcadeAttract)._media_key.is_empty() or not h.told):
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		worst = maxi(worst, now - last)
		last = now
	print("[attract_perf] all found %.0f ms after the first was switched on, worst frame %.1f ms" % [
		(Time.get_ticks_usec() - since) / 1000.0, worst / 1000.0])


## What finding a game's media costs, piece by piece: each asked 20 times, the mean said.
func _lookups(rom: String) -> void:
	var dir := RomLibrary.rom_dir_for_system(_system)
	var mp4 := dir.path_join("media/video").path_join(rom.get_file().get_basename() + ".mp4")
	var asks := {
		"a file that is there": func() -> void: FileAccess.file_exists(mp4),
		"a file that is not": func() -> void: FileAccess.file_exists(mp4 + ".png"),
		"a file in no folder": func() -> void: FileAccess.file_exists(dir.path_join("media/wheel/x.png")),
		"a folder that is there": func() -> void: DirAccess.dir_exists_absolute(dir),
		"a folder that is not": func() -> void: DirAccess.dir_exists_absolute(dir + "_none"),
		"could_exist": func() -> void: DataPaths.could_exist(mp4),
		"rom_dirs_for_system": func() -> void: RomLibrary.rom_dirs_for_system(_system),
		"listing media/video": func() -> void: DirAccess.get_files_at(dir.path_join("media/video")),
		"the video": func() -> void: ArcadeAttract.resolve_media(_system, rom),
		"the still": func() -> void: ArcadeAttract.load_still(_system, rom),
		"what is missing": func() -> void: ArcadeAttract.missing_media(_system, rom),
	}
	for what: String in asks:
		var t := Time.get_ticks_usec()
		for i in 20:
			(asks[what] as Callable).call()
		print("[attract_perf] lookup, %s: %.2f ms" % [what, (Time.get_ticks_usec() - t) / 20000.0])


func _roms_with_video() -> PackedStringArray:
	var out := PackedStringArray()
	var dir := RomLibrary.rom_dir_for_system(_system)
	for f in DirAccess.get_files_at(dir.path_join("media/video")):
		out.append(dir.path_join(f.get_basename() + ".zip"))
	return out


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _measure(seconds: float, walk: bool = false) -> Dictionary:
	var before := _process_state()
	var t0 := Time.get_ticks_usec()
	var n := 0
	var sum := 0.0
	var worst := 0.0
	var late := 0
	var last := t0
	while Time.get_ticks_usec() - t0 < seconds * 1.0e6:
		if walk:
			var k := float(Time.get_ticks_usec() - t0) / (seconds * 1.0e6) * _turns
			_cam.position.x = sin(k * TAU) * 5.0
		await get_tree().process_frame
		var f0 := Time.get_ticks_usec()
		for h in _hosts:
			h.get_child(0).call("_process", 1.0 / 72.0)
		var ms := (Time.get_ticks_usec() - f0) / 1000.0
		var now := Time.get_ticks_usec()
		if now - last > 20000:
			late += 1
		last = now
		sum += ms
		worst = maxf(worst, ms)
		n += 1
	var took := (Time.get_ticks_usec() - t0) / 1.0e6
	var after := _process_state()
	var decoding := 0
	var players := 0
	for h in _hosts:
		var at := h.get_child(0) as ArcadeAttract
		decoding += int(at.is_video_playing())
		players += int(at.get("_vlc") != null)
	return {"frames": n, "ms": sum / maxi(n, 1), "worst": worst, "late": late, "decoding": decoding, "players": players,
		"cores": (after["cpu"] - before["cpu"]) / took, "threads": after["threads"], "mb": after["mb"]}


func _say(what: String, r: Dictionary) -> void:
	print("[attract_perf] %s: %.2f ms a frame (worst %.1f), %d frames over 20 ms of %d, %d decoding, %d players, %d threads, %.2f cores busy, %d MB" % [
		what, r["ms"], r["worst"], r["late"], r["frames"], r["decoding"], r["players"], r["threads"], r["cores"], r["mb"]])


## The process's CPU seconds, threads and memory: from /proc, or on Windows read from outside.
func _process_state() -> Dictionary:
	if OS.get_name() in ["Android", "Linux"]:
		var stat := "".join(_lines("/proc/self/stat"))
		var f := stat.substr(stat.rfind(")") + 2).split(" ")
		var rss := 0
		var threads := 0
		for line in _lines("/proc/self/status"):
			if line.begins_with("VmRSS:"): rss = int(line.trim_prefix("VmRSS:"))
			elif line.begins_with("Threads:"): threads = int(line.trim_prefix("Threads:"))
		# utime + stime, in hundredths of a second.
		return {"cpu": (int(f[11]) + int(f[12])) / 100.0 if f.size() > 12 else 0.0, "threads": threads, "mb": int(rss / 1024.0)}
	var out: Array = []
	# The parent of the shell is this process, whichever of the console wrapper and the game get_process_id names.
	OS.execute("powershell", ["-NoProfile", "-Command",
		"$me=(Get-CimInstance Win32_Process -Filter ('ProcessId='+$PID)).ParentProcessId; $p=Get-Process -Id $me;"
		+ " '{0} {1} {2}' -f $p.TotalProcessorTime.TotalSeconds,$p.Threads.Count,[int]($p.PrivateMemorySize64/1MB)"], out)
	var w := str(out[0]).strip_edges().split(" ") if not out.is_empty() else PackedStringArray()
	if w.size() < 3:
		return {"cpu": 0.0, "threads": 0, "mb": 0}
	return {"cpu": float(w[0]), "threads": int(w[1]), "mb": int(w[2])}


## A /proc file says it is empty, so it is read a line at a time.
func _lines(path: String) -> PackedStringArray:
	var out := PackedStringArray()
	var f := FileAccess.open(path, FileAccess.READ)
	while f != null and not f.eof_reached() and out.size() < 200:
		out.append(f.get_line())
	return out
