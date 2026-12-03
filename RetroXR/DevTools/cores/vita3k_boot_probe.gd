## Does a Vita game boot on RetroXR's vita3k, and do the front touch screen and the
## rear touchpad reach it as two pointers (vita3k_rear_touch = pointer_port2)?
##
## Needs the real core, firmware and a game, so it is a probe. Windowed (the core
## renders on the GPU). One leg per process, a scratch root (never the player's):
##
##   "$godot" --path RetroXR --resolution 320x240 --position 20,20 \
##     res://DevTools/cores/vita3k_boot_probe.tscn -- \
##     --root=<scratch root: cores/vita3k_libretro.dll, system/vita3k/vita3k/*.pup> \
##     --rom=<game .vpk> --seconds=150 --shot=<prefix>.png --shots=60,90,120
##
## --rearmode=port2   (default) the room's pin: the rear pad is port 1's pointer
## --rearmode=l2      the control: the core's own default, the rear pad only while L2
##                    is held on port 0, so a --rear touch alone must do nothing
## --press=<id>@<s>[,...]   RetroPad id <id> on port 0 for a quarter second (0 B = Cross,
##                    8 A = Circle, 3 START)
## --front=<u>:<v>@<s>[,...]  a quarter-second tap on the screen (port 0, index 0)
## --rear=<u>:<v>@<s>[,...]   a quarter-second touch on the back (port 1, index 0)
## --frontdrag=/--reardrag=<u0>:<v0>><u1>:<v1>@<s>  a one-second swipe
## --shots=<s>[,...]  saves the frame at each time, as <shot>_<s>s.png
extends Node

var _lib: Node = null
var _rom := ""
var _root := ""
var _seconds := 120.0
var _shot := ""
var _rear_mode := "pointer_port2"
var _presses: Array = []
## [[port, Vector2 from, Vector2 to, start s, length s], ...]
var _touches: Array = []
var _shots: Array[float] = []
var _failed := ""
var _last_mask := -1
var _touching := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rom="):
			_rom = a.trim_prefix("--rom=")
		elif a.begins_with("--root="):
			_root = a.trim_prefix("--root=")
		elif a.begins_with("--seconds="):
			_seconds = float(a.trim_prefix("--seconds="))
		elif a.begins_with("--shot="):
			_shot = a.trim_prefix("--shot=")
		elif a.begins_with("--rearmode="):
			_rear_mode = "l2" if a.trim_prefix("--rearmode=") == "l2" else "pointer_port2"
		elif a.begins_with("--press="):
			for spec in a.trim_prefix("--press=").split(","):
				var p := spec.split("@")
				_presses.append([int(p[0]), float(p[1])])
		elif a.begins_with("--front=") or a.begins_with("--rear="):
			var port := 0 if a.begins_with("--front=") else 1
			for spec in a.split("=", true, 1)[1].split(","):
				var p := spec.split("@")
				var uv := _uv(p[0])
				_touches.append([port, uv, uv, float(p[1]), 0.25])
		elif a.begins_with("--frontdrag=") or a.begins_with("--reardrag="):
			var port := 0 if a.begins_with("--frontdrag=") else 1
			var p := a.split("=", true, 1)[1].split("@")
			var ends := p[0].split(">")
			_touches.append([port, _uv(ends[0]), _uv(ends[1]), float(p[1]), 1.0])
		elif a.begins_with("--shots="):
			for s in a.trim_prefix("--shots=").split(","):
				_shots.append(float(s))
	_shots.sort()
	get_tree().create_timer(_seconds + 90.0).timeout.connect(func() -> void:
		print("[vita] FAIL: timed out")
		get_tree().quit(1))
	if _root.is_empty() or _rom.is_empty() or not FileAccess.file_exists(_rom):
		print("[vita] FAIL: --root and --rom (an existing file) are both needed (rom '%s')" % _rom)
		get_tree().quit(1)
		return
	_lib = ClassDB.instantiate("Libretro") as Node
	if _lib == null:
		print("[vita] FAIL: could not instantiate Libretro")
		get_tree().quit(1)
		return
	add_child(_lib)
	_lib.connect("content_load_failed", func(reason: String) -> void: _failed = reason)
	# As the room pins it (ForcedCoreOptions.vita_touch), or the core's default.
	CoreOptionsStore.merge_values(_root, "vita3k", {"vita3k_rear_touch": _rear_mode, "vita3k_pstv_mode": "disabled"})
	print("[vita] rearmode=%s rom=%s root=%s" % [_rear_mode, _rom, _root])
	_lib.StartContent(_root, "vita3k", _rom)
	_run()


func _uv(s: String) -> Vector2:
	var p := s.split(":")
	return Vector2(float(p[0]), float(p[1]))


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	var fps_at := t0
	var fps_frames := 0
	var frames := 0
	while Time.get_ticks_msec() - t0 < int(_seconds * 1000.0):
		await get_tree().process_frame
		if not _failed.is_empty():
			print("[vita] FAIL: content load failed: %s" % _failed)
			get_tree().quit(1)
			return
		var now_s := (Time.get_ticks_msec() - t0) / 1000.0
		var mask := 0
		for pr: Array in _presses:
			if now_s >= float(pr[1]) and now_s < float(pr[1]) + 0.25:
				mask |= 1 << int(pr[0])
		_lib.call("SetJoypadState", 0, mask, 0, 0, 0, 0)
		if mask != _last_mask:
			_last_mask = mask
			print("[vita] t=%.2fs port 0 buttons 0x%x" % [now_s, mask])
		for port: int in [0, 1]:
			var at: Variant = null
			for tc: Array in _touches:
				if int(tc[0]) != port:
					continue
				var k := (now_s - float(tc[3])) / float(tc[4])
				if k >= 0.0 and k < 1.0:
					at = (tc[1] as Vector2).lerp(tc[2] as Vector2, k)
			var down := at != null
			var uv: Vector2 = at if down else Vector2.ZERO
			_lib.call("SetPointerIndexState", port, 0, int(uv.x * 65534.0) - 32767, int(uv.y * 65534.0) - 32767, down)
			if down != bool(_touching.get(port, false)):
				_touching[port] = down
				print("[vita] t=%.2fs %s touch %s %s" % [now_s, "front" if port == 0 else "rear", "on" if down else "off", str(uv)])
		if not _shots.is_empty() and now_s >= _shots[0] and not _shot.is_empty():
			var when := _shots.pop_front() as float
			var tex: Texture2D = _lib.call("GetVideoTexture")
			var img := tex.get_image() if tex != null else null
			if img != null:
				img.convert(Image.FORMAT_RGB8)
				var path := "%s_%ds.png" % [_shot.get_basename(), int(when)]
				img.save_png(path)
				print("[vita] saved %s (%dx%d)" % [path, img.get_width(), img.get_height()])
			else:
				print("[vita] t=%ds no picture yet" % int(when))
		if Time.get_ticks_msec() - fps_at >= 5000:
			var n := int(_lib.call("GetFrameCount"))
			var fps := (n - fps_frames) * 1000.0 / float(Time.get_ticks_msec() - fps_at)
			fps_frames = n
			fps_at = Time.get_ticks_msec()
			print("[vita] t=%ds core_fps=%.1f frames=%d" % [(fps_at - t0) / 1000, fps, n])
		if _lib.call("GetVideoTexture") != null:
			frames += 1
	print("[vita] %s: %d frames with a picture in %.0f s" % ["PASS" if frames > 0 else "FAIL", frames, _seconds])
	get_tree().quit(0 if frames > 0 else 1)
