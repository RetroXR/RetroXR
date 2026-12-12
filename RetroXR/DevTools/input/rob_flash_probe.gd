## Records what a real NES game flashes at R.O.B.: fceumm runs the game, the
## Libretro node's frame-luma watch is armed (one brightness per EMULATED frame,
## libretro-godot FrameLuma.hpp), pads 1 and 2 are pressed on a script of frames,
## and every frame's brightness is written to <out>/<leg>_luma.txt (one value a
## line, the core frame first) along with the screens asked for. Then RobDecoder
## reads the same values and prints every command it decodes.
##
##     "$godot" --headless --path RetroXR res://DevTools/input/rob_flash_probe.tscn -- \
##         --root=<libretro root holding cores/fceumm_libretro.dll> \
##         --rom="<Gyromite (World).nes>" --leg=<name> --out=<dir> \
##         --steps="300-306:1:start,420-426:1:down" --shots=280,400 [--frames=N]
##
## --steps: `from-to:player:buttons`, buttons joined by `+` from
## a b select start up down left right; held over the core frames from..to.
## The control leg is any game that never talks to R.O.B. (DevTools/fixtures/roms/brix.nes):
## it must decode no command.
extends Node

const BITS := {"b": 0, "select": 2, "start": 3, "up": 4, "down": 5, "left": 6,
	"right": 7, "a": 8}

var root_dir := ""
var rom_path := ""
var leg := "rob"
var out_dir := ""
var frames := 0
var _steps: Array = []
var _shots: Array[int] = []
var _pads: Array = []
var _lib: Object = null
var _sent: Array[int] = [-1, -1]
var _luma := PackedFloat32Array()


func _ready() -> void:
	var steps_arg := ""
	var shots_arg := ""
	for arg in OS.get_cmdline_user_args():
		var a := str(arg)
		if a.begins_with("--root="):
			root_dir = a.trim_prefix("--root=").replace("\\", "/")
		elif a.begins_with("--rom="):
			rom_path = a.trim_prefix("--rom=").replace("\\", "/")
		elif a.begins_with("--leg="):
			leg = a.trim_prefix("--leg=")
		elif a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=").replace("\\", "/")
		elif a.begins_with("--steps="):
			steps_arg = a.trim_prefix("--steps=")
		elif a.begins_with("--shots="):
			shots_arg = a.trim_prefix("--shots=")
		elif a.begins_with("--frames="):
			frames = int(a.trim_prefix("--frames="))
	get_tree().create_timer(900.0).timeout.connect(func() -> void:
		print("[robflash] TIMEOUT")
		get_tree().quit(1))
	get_tree().current_scene = self
	if root_dir.is_empty() or not FileAccess.file_exists(root_dir.path_join("cores/fceumm_libretro.dll")) \
			or not FileAccess.file_exists(rom_path) or out_dir.is_empty():
		print("[robflash] need --root=, --rom= and --out=")
		get_tree().quit(1)
		return
	for s in steps_arg.split(",", false):
		var parts := s.split(":")
		var span := parts[0].split("-")
		var mask := 0
		for b in parts[2].split("+", false):
			mask |= 1 << int(BITS.get(b, 0))
		_steps.append({"from": int(span[0]), "to": int(span[1]), "player": int(parts[1]) - 1, "mask": mask})
	for f in shots_arg.split(",", false):
		_shots.append(int(f))
	DirAccess.make_dir_recursive_absolute(out_dir)
	await _run()


func _run() -> void:
	var sys := preload("res://Scenes/Objects/system.tscn").instantiate() as RetroSystem
	sys.systemid = "nes"
	sys.core_directory = root_dir
	sys.core_name = "fceumm"
	add_child(sys)
	sys.freeze = true
	for i in 10:
		await get_tree().physics_frame
	for i in 2:
		var pad := (load("res://Scenes/Objects/controllers/nes/nes_controller.tscn") as PackedScene).instantiate() as Node3D
		add_child(pad)
		pad.global_position = Vector3(-0.3 + 0.3 * i, 0, 0.6)
		(pad as RigidBody3D).freeze = true
		_pads.append(pad)
	for i in 6:
		await get_tree().physics_frame
	for i in 2:
		sys.restore_controller_plug(i, _pads[i].call("get_plug"))
	for i in 12:
		await get_tree().physics_frame
	for p: Variant in _pads:
		(p as Node).set_physics_process(false)
		(p as Node).set_process(false)
	sys.rom_path = rom_path
	sys.toggle_power()
	_lib = sys.get_libretro_node()
	if not _lib.has_method("SetFrameLumaWatch"):
		print("[robflash] this libretro-godot has no frame-luma watch: rebuild it")
		get_tree().quit(1)
		return
	var deadline := Time.get_ticks_msec() + 60000
	while (_lib.GetCoreIdentity() as Dictionary).is_empty() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	_lib.SetFrameLumaWatch(true)
	var start_frame := int(_lib.GetFrameCount())
	print("[robflash] %s: watching from core frame %d" % [leg, start_frame])
	var last := frames
	for f: int in _shots:
		last = maxi(last, f)
	for st: Dictionary in _steps:
		last = maxi(last, int(st["to"]) + 60)
	var sorted_shots := _shots.duplicate()
	sorted_shots.sort()
	var shot_i := 0
	while true:
		var frame := int(_lib.GetFrameCount())
		_luma.append_array(_lib.TakeFrameLuma())
		_drive(frame)
		while shot_i < sorted_shots.size() and frame >= sorted_shots[shot_i]:
			_shot(sorted_shots[shot_i])
			shot_i += 1
		if frame > last:
			break
		await get_tree().process_frame
	_luma.append_array(_lib.TakeFrameLuma())
	_lib.SetFrameLumaWatch(false)
	var f := FileAccess.open(out_dir.path_join("%s_luma.txt" % leg), FileAccess.WRITE)
	f.store_line("# first core frame %d" % start_frame)
	for v in _luma:
		f.store_line("%.4f" % v)
	f.close()
	print("[robflash] %s: %d frames of luma written" % [leg, _luma.size()])
	var dec := RobDecoder.new()
	var cmds: Array = []
	for i in _luma.size():
		var c := dec.feed(_luma[i])
		if c != RobDecoder.NONE:
			cmds.append("%d:%s" % [start_frame + i, RobDecoder.command_name(c)])
	print("[robflash] %s: %d commands decoded: %s" % [leg, cmds.size(), " ".join(cmds)])
	sys.toggle_power()
	for i in 30:
		await get_tree().process_frame
	print("[robflash] done")
	get_tree().quit(0)


func _drive(frame: int) -> void:
	for player in 2:
		var mask := 0
		for st: Dictionary in _steps:
			if int(st["player"]) == player and frame >= int(st["from"]) and frame <= int(st["to"]):
				mask |= int(st["mask"])
		if mask == _sent[player]:
			continue
		_sent[player] = mask
		(_pads[player] as Node).call("_deliver_joypad", {"btn": mask, "alx": 0, "aly": 0, "arx": 0, "ary": 0})


func _shot(frame: int) -> void:
	var img: Image = _lib.call("GetVideoImage")
	if img == null or img.is_empty():
		print("[robflash] frame %d: no image" % frame)
		return
	img.save_png(out_dir.path_join("%s_%05d.png" % [leg, frame]))
