## A console maker's keyboard, mouse and special controller in a real game: the half no headless suite can reach.
##
##     "$godot" --path RetroXR --resolution 320x240 --position 20,20 res://DevTools/input/console_input_probe.tscn -- \
##         --system=dreamcast "--rom=<disc>" --keyboard=dc_us:0 --mouse=dreamcast:1 --shots=<dir> \
##         "--steps=40 shot;41 key 13;43 shot;45 move 60 0;46 shot;47 click;49 shot"
##
## --keyboard, --mouse and --controller are <kind>:<port> (or dreamcast_maracas:<port>, or pad:<port>, the plain pad), a USB one's port counted from USB_SLOT_BASE. --tap=<kind>:<socket from 0> puts the controller in that multitap. --vga-box=pc|tv puts a VGA Box on a Dreamcast. A step is a time in seconds
## after the core is up, then: `key <retro code>` (held 0.15 s), `move <dx> <dy>` (counts, fed as a real mouse's),
## `click` (left, 0.15 s), `pad <bits> <lx> <ly> <rx> <ry> <seconds>` (a hand's RetroPad, the sticks -1..1), `shot`. A picture is also saved every ten seconds.
##
## Run WINDOWED: headless hands back a correctly sized frame with nothing in it.
extends Node

var _args: Dictionary = {}
var _lib: Object = null
var _at := 0.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var pair := str(a).trim_prefix("--").split("=", true, 1)
		_args[pair[0]] = pair[1] if pair.size() > 1 else ""
	get_tree().create_timer(400.0).timeout.connect(func() -> void:
		print("[input] TIMEOUT")
		get_tree().quit(1))
	DirAccess.make_dir_recursive_absolute(_args["shots"])
	await _run()
	get_tree().quit(0)


func _seat(sys: Node3D, dev: Node3D, port: int) -> void:
	add_child(dev)
	dev.position = Vector3(0.0, 0.3, 0.8)
	for i in 5:
		await get_tree().process_frame
	sys.call("restore_controller_plug", port, dev.get("_cable_plug"))
	await get_tree().process_frame
	print("[input] %s drives core port %d" % [dev.call("label"), int(dev.get("_port_index")) if dev is RetroController else port])


func _run() -> void:
	var sys := preload("res://Scenes/Objects/system.tscn").instantiate() as Node3D
	sys.set("systemid", _args["system"])
	sys.set("rom_path", _args["rom"])
	add_child(sys)
	await get_tree().process_frame
	var board: ConsoleKeyboard = null
	var mouse: ConsoleMouse = null
	var pad: RetroController = null
	if _args.has("keyboard"):
		var k: PackedStringArray = _args["keyboard"].split(":")
		board = (load("res://Scenes/Objects/peripherals/console_keyboard.tscn") as PackedScene).instantiate()
		board.kind = k[0]
		await _seat(sys, board, int(k[1]))
	if _args.has("mouse"):
		var m: PackedStringArray = _args["mouse"].split(":")
		mouse = (load("res://Scenes/Objects/peripherals/console_mouse.tscn") as PackedScene).instantiate()
		mouse.kind = m[0]
		await _seat(sys, mouse, int(m[1]))
	if _args.has("controller"):
		var c: PackedStringArray = _args["controller"].split(":")
		var scene: String = {"dreamcast_maracas": "dreamcast_maracas", "pad": "retro_controller"}.get(c[0], "console_controller")
		pad = (load("res://Scenes/Objects/controllers/%s.tscn" % scene) as PackedScene).instantiate()
		if pad is ConsoleController:
			(pad as ConsoleController).kind = c[0]
		elif c[0] == "pad":
			pad.systemid = _args["system"]
		if _args.has("tap"):
			var t: PackedStringArray = _args["tap"].split(":")
			var tap := (load("res://Scenes/Objects/controllers/console_tap.tscn") as PackedScene).instantiate() as ConsoleTap
			tap.kind = t[0]
			await _seat(sys, tap, int(c[1]))
			pad.freeze = true
			pad.position = Vector3(0.8, 1.0, 0.8)
			add_child(pad)
			await get_tree().create_timer(0.5).timeout
			tap.restore_socket(int(t[1]), pad)
			await get_tree().create_timer(0.5).timeout
			print("[input] in the tap's socket %d: libretro port %d" % [int(t[1]) + 1, pad.get_port_index()])
		else:
			await _seat(sys, pad, int(c[1]))

	if _args.has("vga-box"):
		var box := (load("res://Scenes/Objects/system_models/dreamcast/dc_vga_box.tscn") as PackedScene).instantiate() as VgaBox
		add_child(box)
		await get_tree().create_timer(0.5).timeout
		(sys.find_child("AvMultiOut", true, false) as XRToolsSnapZone).pick_up_object(box.get_node("PlugA0") as Node3D)
		box.mode_switch().set_value(1.0 if _args["vga-box"] == "pc" else 0.0)
		await get_tree().create_timer(0.5).timeout
		print("[input] VGA Box at %s: %s" % [_args["vga-box"], sys.call("all_forced_options", "flycast").get("reicast_cable_type")])

	sys.call("toggle_power")
	_lib = sys.call("get_libretro_node")
	var t0 := Time.get_ticks_msec()
	while (_lib.call("GetCoreIdentity") as Dictionary).is_empty():
		if Time.get_ticks_msec() - t0 > 120000:
			print("[input] the core never came up")
			return
		await get_tree().process_frame
	print("[input] core up after %d ms" % (Time.get_ticks_msec() - t0))
	for entry: Dictionary in sys.call("controller_ports").controller_info:
		print("[input] core port %d: told %d" % [int(entry.get("port", -1)), int(entry.get("current_id", -1))])

	t0 = Time.get_ticks_msec()
	var next := 10.0
	for step: String in str(_args.get("steps", "60 shot")).split(";", false):
		var w := step.strip_edges().split(" ", false)
		while _at < float(w[0]):
			await get_tree().process_frame
			_at = (Time.get_ticks_msec() - t0) / 1000.0
			if _at >= next:
				next += 10.0
				_shot()
		match w[1]:
			"shot":
				_shot()
			"key":
				for down: bool in [true, false]:
					board.call("_send_key", int(w[2]), down)
					await get_tree().create_timer(0.15).timeout
			"move":
				for i in 10:
					mouse.feed_physical(int(w[2]) / 10, int(w[3]) / 10, 0)
					await get_tree().process_frame
			"pad":
				var k := float(RetroController.ANALOG_SCALE)
				var till := Time.get_ticks_msec() + int(float(w[7]) * 1000.0)
				pad.set_process(false)
				while Time.get_ticks_msec() < till:
					pad._send_joypad(int(w[2]), int(float(w[3]) * k), int(float(w[4]) * k), int(float(w[5]) * k), int(float(w[6]) * k))
					await get_tree().process_frame
				print("[input] sent %s" % str(pad.get("last_sent")))
				pad.set_process(true)
			"click":
				for b: int in [1, 0]:
					mouse.feed_physical(0, 0, b)
					await get_tree().create_timer(0.15).timeout
		print("[input] t=%5.1f  %s" % [_at, " ".join(w.slice(1))])
	sys.call("toggle_power")
	await get_tree().create_timer(5.0).timeout


func _shot() -> void:
	var img: Image = _lib.call("GetVideoImage")
	if img == null or img.is_empty():
		print("[input] t=%5.1f  no picture" % _at)
		return
	img = img.duplicate()
	img.convert(Image.FORMAT_RGB8)
	img.save_png("%s/%05.1f.png" % [_args["shots"], _at])
