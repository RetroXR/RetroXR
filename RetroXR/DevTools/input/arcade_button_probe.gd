## Which game action a RetroPad bit is, on a real arcade core: NEEDS a real core and romset (not a suite).
## Boots the romset in a bare cabinet, coins and starts player 1, waits for play, then presses one pad bit
## and saves the frames after it, so the frames say what the bit did (a jump lifts the character, an attack swings).
## ONE core and ONE bit per process.
##
##   "$godot" --headless --path RetroXR res://DevTools/input/arcade_button_probe.tscn \
##       -- --rom=<romset zip> --core=fbneo --bit=0 --out=<folder> [--play=30] [--start=3]
##
## --bit is the libretro joypad id (0 B, 8 A). --play is how long to wait after START before the press.
extends Node3D

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")


func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			args[a.get_slice("=", 0).substr(2)] = a.substr(a.find("=") + 1)
	var rom := str(args.get("rom", ""))
	var out := str(args.get("out", ""))
	var bit := int(args.get("bit", "0"))
	var play := float(args.get("play", "30"))
	var start_bit := int(args.get("start", "3"))
	var hold := int(args.get("hold", "4"))
	if rom.is_empty() or not FileAccess.file_exists(rom) or out.is_empty():
		print("[probe] pass --rom=<zip> --out=<folder>")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	get_tree().create_timer(play + 120.0).timeout.connect(func() -> void:
		print("[probe] TIMED OUT")
		get_tree().quit(2))
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = "arcade"
	sys.core_name = str(args.get("core", "fbneo"))
	sys.rom_path = rom
	sys.freeze = true
	add_child(sys)
	await get_tree().process_frame
	sys.power_on()
	# --boot: how long the board takes before a coin counts (its RAM and ROM checks).
	await get_tree().create_timer(float(args.get("boot", "8"))).timeout
	if not sys.is_powered_on:
		print("[probe] the core did not start")
		get_tree().quit(1)
		return
	var lib: Libretro = sys.get_libretro_node()
	print("[probe] core=%s rom=%s bit=%d" % [sys.core_name, rom.get_file(), bit])
	await _tap(lib, 1 << ControllerBindings.JOYPAD_SELECT)
	await get_tree().create_timer(1.0).timeout
	await _tap(lib, 1 << start_bit)
	await get_tree().create_timer(0.5).timeout
	await _tap(lib, 1 << start_bit)
	# Play: walk right a little now and then (the intro is skipped by nothing pressed but time).
	var until := Time.get_ticks_msec() + int(play * 1000.0)
	var shot := 0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		# --timeline: a frame every half second of the wait, to find when play starts.
		if args.has("timeline") and Time.get_ticks_msec() - t0 >= shot * 500:
			_save(lib, out, "t%03d" % shot)
			shot += 1
	_save(lib, out, "before")
	# The core runs on its own clock: the bit is held `hold` ms, and a picture is kept every 50 ms for two seconds
	# (in memory: writing PNGs as it goes slows the probe's frames, never the core), so a jump (the character rising
	# for half a second) is told from a swing.
	var shots: Array[Image] = []
	var p0 := Time.get_ticks_msec()
	lib.SetJoypadState(0, 1 << bit, 0, 0, 0, 0)
	var released := false
	while Time.get_ticks_msec() - p0 < 2000:
		await get_tree().process_frame
		if not released and Time.get_ticks_msec() - p0 >= hold:
			lib.SetJoypadState(0, 0, 0, 0, 0, 0)
			released = true
		if Time.get_ticks_msec() - p0 >= shots.size() * 50:
			var img: Image = lib.GetVideoImage()
			shots.append(img.duplicate() as Image if img != null else Image.create(1, 1, false, Image.FORMAT_RGB8))
	lib.SetJoypadState(0, 0, 0, 0, 0, 0)
	for i in shots.size():
		shots[i].save_png(out.path_join("f%03d.png" % i))
	print("[probe] saved frames to %s" % out)
	sys.set_power(false)
	await get_tree().create_timer(1.0).timeout
	get_tree().quit(0)


func _tap(lib: Libretro, mask: int) -> void:
	lib.SetJoypadState(0, mask, 0, 0, 0, 0)
	await get_tree().create_timer(0.2).timeout
	lib.SetJoypadState(0, 0, 0, 0, 0, 0)


func _save(lib: Libretro, out: String, tag: String) -> void:
	var img: Image = lib.GetVideoImage() if lib.has_method("GetVideoImage") else null
	if (img == null or img.is_empty()) and lib.has_method("GetVideoTexture"):
		var tex := lib.GetVideoTexture() as Texture2D
		img = tex.get_image() if tex != null else null
	if img == null or img.is_empty():
		print("[probe] no frame for ", tag)
		return
	img.save_png(out.path_join(tag + ".png"))
