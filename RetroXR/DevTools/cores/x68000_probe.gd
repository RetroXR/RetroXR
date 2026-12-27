## The Sharp X68000 on its real core (px68k), through the game's own sockets, slots, keys and power bar.
## It needs the machine's own ROMs, keropi/iplrom.dat and keropi/cgrom.dat, in the system folder. One leg a
## process ("never loop cores in one process"):
##
##   python DevTools/cores/x68000_test_media.py <folder>
##   "$godot" --path RetroXR res://DevTools/cores/x68000_probe.tscn -- --no-mods --leg=<leg> --media=<folder> [--out=DIR]
##
##   empty    on with nothing in it: its request for a disk (px68k gives an error instead
##            on the first machine's ROM, iplrom.dat 1.0; the later ones ask); a disk put in, RESET; off
##   disk     a.xdf in drive 0 starts, on the monitor; keys; out and b.xdf in, RESET: the other starts
##   drives   a.xdf in 0 and b.xdf in 1: both read at once; EJECT 1; b.xdf back in
##   second   b.xdf in drive 1 alone
##   input    the mouse and a joystick at once
##
## Prints [x68core] PASS/FAIL lines and writes <leg>_<what>.png, the core's own frames. A picture's CONTENT
## is read by eye; what is asserted is that it changed when it should.
extends Node3D

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const EXPANSION_SCENE := preload("res://Scenes/Objects/expansion.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const MOUSE := preload("res://Scenes/Objects/peripherals/x68000_mouse.tscn")
const STICK := preload("res://Scenes/Objects/controllers/atari/atari_2600_cx40.tscn")
const LEAD := preload("res://Scenes/Objects/cables/x68000_monitor_cable.tscn")
const JOY_UP := 1 << 4

var _failures: Array[String] = []
var _leg := "empty"
var _media := ""
var _out := OS.get_user_data_dir().path_join("x68000_probe")
var _sys: RetroSystem = null
var _tv: RetroTV = null
var _lib: Libretro = null
var _keys := {}


func _ok(cond: bool, msg: String) -> void:
	print("[x68core] %s  %s" % ["PASS" if cond else "FAIL", msg])
	if not cond:
		_failures.append(msg)


## By the clock: the core runs on its own thread at its own speed, however slowly the room draws.
func _wait(s: float) -> void:
	var until := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame


func _put(n: Node3D, at: Vector3) -> Node3D:
	n.position = at
	if n is RigidBody3D:
		(n as RigidBody3D).freeze = true
	add_child(n)
	n.add_to_group("spawned")
	await _wait(0.5)
	return n


func _shot(what: String) -> Image:
	var img := _lib.GetVideoImage() as Image
	if img == null or img.is_empty():
		_ok(false, "%s: a frame to save" % what)
		return null
	DirAccess.make_dir_recursive_absolute(_out)
	var path := _out.path_join("%s_%s.png" % [_leg, what])
	img.save_png(path)
	print("[x68core] frame %dx%d -> %s" % [img.get_width(), img.get_height(), path])
	# The core draws the next frame into the same Image.
	return img.duplicate() as Image


## How much of two frames differs, 0 to 1.
func _diff(a: Image, b: Image) -> float:
	if a == null or b == null or a.get_size() != b.get_size():
		return 1.0
	var n := 0
	for y in a.get_height():
		for x in a.get_width():
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			if absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) > 0.15:
				n += 1
	return float(n) / float(a.get_width() * a.get_height())


func _changed(a: Image, b: Image) -> bool:
	return a != null and b != null and _diff(a, b) > 0.0001


func _poke(button: Node3D) -> void:
	for down: bool in [true, false]:
		button.call("pointer_event", XRToolsPointerEvent.new(XRToolsPointerEvent.Type.PRESSED if down else XRToolsPointerEvent.Type.RELEASED,
			button, button, button.global_position, button.global_position))
		await _wait(0.12)
	await _wait(0.15)


## The keyboard's own key, as a fingertip does.
func _key(code: int) -> void:
	await _poke(_keys[code])


func _disk(file: String) -> RetroCartridge:
	var disk := CART_SCENE.instantiate() as RetroCartridge
	disk.systemid = "x68000"
	disk.rom_path = _media.path_join(file)
	disk.game_label = file.get_basename()
	return await _put(disk, Vector3(1.5, 1.0, 0.0)) as RetroCartridge


func _insert(drive: int, file: String) -> void:
	var zone := (_sys.get_node("CartridgeSlot") if drive == 0 else _sys.second_drive().zone) as XRToolsSnapZone
	zone.pick_up_object(await _disk(file))
	await _wait(1.0)
	_ok(zone.picked_up_object != null, "%s in drive %d" % [file, drive])


func _eject(drive: int) -> void:
	var zone := (_sys.get_node("CartridgeSlot") if drive == 0 else _sys.second_drive().zone) as XRToolsSnapZone
	var out := zone.picked_up_object as Node3D
	await _poke(_sys.get_node("EjectButton") if drive == 0 else (_sys.get_model() as RetroSystemModelSharpX68000).second_eject_button())
	await _wait(1.0)
	_ok(zone.picked_up_object == null, "EJECT %d puts it out" % drive)
	if out != null:
		out.queue_free()
	await _wait(0.5)


func _power_on(secs: float) -> bool:
	await _poke(_sys.get_node("PowerButton"))
	for w in 600:
		if _sys.is_powered_on:
			break
		await get_tree().process_frame
	await _wait(secs)
	_ok(_sys.is_powered_on, "POWER switched it on")
	return _sys.is_powered_on


func _reset(secs: float) -> void:
	await _poke(_sys.get_node("ResetButton"))
	await _wait(secs)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--leg="):
			_leg = a.get_slice("=", 1)
		elif a.begins_with("--media="):
			_media = a.get_slice("=", 1)
		elif a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	get_tree().create_timer(150.0).timeout.connect(func() -> void:
		_ok(false, "timed out")
		_finish())
	await _wait(0.2)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	_sys = SYSTEM_SCENE.instantiate() as RetroSystem
	_sys.systemid = "x68000"
	_sys.core_name = SecondDrive.CORE
	await _put(_sys, Vector3.ZERO)
	var unit := EXPANSION_SCENE.instantiate() as RetroExpansion
	unit.expansion_id = "x68000_keyboard"
	await _put(unit, Vector3(0, 0, 0.4))
	(_sys.find_children("*", "UnitLeadPort", true, false)[0] as XRToolsSnapZone).pick_up_object(unit.get_lead().plug)
	for button in (unit.get_node(UnitKeyboard.NODE_NAME) as UnitKeyboard).key_buttons():
		_keys[int(button.get_meta(UnitKeyboard.KEY_META))] = button
	_tv = (load("res://Scenes/Objects/tv.tscn") as PackedScene).instantiate() as RetroTV
	_tv.tv_model = "sharp_cz600de"
	await _put(_tv, Vector3(-0.5, 0.17, 0.0))
	var lead := await _put(LEAD.instantiate() as Node3D, Vector3(0, 0.4, -0.5))
	(CompositeCable.port_named(_tv, "X68000In") as XRToolsSnapZone).pick_up_object(lead.get_node("PlugB0"))
	(_sys.get_node("AvMultiOut") as XRToolsSnapZone).pick_up_object(lead.get_node("PlugA0"))
	await _wait(0.6)
	_ok(unit.get_host() == _sys and _sys.sends_video_to(_tv), "its keyboard and its monitor are on it")
	_lib = _sys.get_libretro_node()
	_lib.connect("content_load_failed", func(reason: String) -> void:
		_ok(false, "content_load_failed: %s" % reason.replace("\n", " | ")))
	await call("_leg_" + _leg)
	if _sys.is_powered_on:
		_sys.power_off()
	await _wait(1.0)
	_ok(not _sys.is_powered_on, "and off")
	_finish()


func _leg_empty() -> void:
	if not await _power_on(12.0):
		return
	var asks := _shot("asks")
	await _room("room")
	await _insert(0, "a.xdf")
	await _reset(14.0)
	_ok(_changed(asks, _shot("disk_in")), "a disk put in after is started from")


func _leg_disk() -> void:
	await _insert(0, "a.xdf")
	if not await _power_on(14.0):
		return
	var a := _shot("a")
	for code: int in [104, 101, 108, 108, 111, 32]:
		await _key(code)
	var typed := _shot("typed")
	_ok(_changed(a, typed), "what is typed is on the screen")
	await _room("room")
	await _eject(0)
	await _insert(0, "b.xdf")
	await _reset(14.0)
	_ok(_changed(a, _shot("b")), "RESET starts the disk that is in it now")


func _leg_drives() -> void:
	await _insert(0, "a.xdf")
	await _insert(1, "b.xdf")
	if not await _power_on(14.0):
		return
	var last := _shot("on")
	for step: String in ["both", "one_out", "one_back"]:
		if step == "one_out":
			await _eject(1)
		elif step == "one_back":
			await _insert(1, "b.xdf")
		await _key(49)
		await _wait(4.0)
		var now := _shot(step)
		_ok(_changed(last, now), "drive 1 read: %s" % step)
		last = now


func _leg_second() -> void:
	await _insert(1, "b.xdf")
	if not await _power_on(16.0):
		return
	_shot("on")


func _leg_input() -> void:
	var mouse := await _put(MOUSE.instantiate() as Node3D, Vector3(0.4, 0.002, 0.4)) as X68000Mouse
	var stick := await _put(STICK.instantiate() as Node3D, Vector3(0.7, 0, 0.4)) as RetroController
	_sys.controller_ports().accessory_zone.pick_up_object(mouse.get("_cable_plug"))
	_sys.restore_controller_plug(0, stick.get_plug())
	await _insert(0, "a.xdf")
	if not await _power_on(14.0):
		return
	await _key(50)
	await _wait(1.0)
	var last := _shot("pointer")
	mouse.set_physical_mouse(true)
	for i in 30:
		mouse.feed_physical(4, 3, 0)
		await get_tree().process_frame
	await _wait(0.6)
	var moved := _shot("pointer_moved")
	_ok(_changed(last, moved), "the mouse moves its pointer")
	mouse.set_physical_mouse(false)
	await _key(51)
	await _wait(0.5)
	last = _shot("stick_idle")
	stick.set_external_buttons(&"probe", JOY_UP)
	await _wait(0.4)
	await _key(51)
	await _wait(0.5)
	_ok(_changed(last, _shot("stick_up")), "the stick is read beside it")
	stick.set_external_buttons(&"probe", 0)


## The room as a player sees it: the machine, its lamps and the picture on its monitor.
func _room(what: String) -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.look_at_from_position(Vector3(-0.35, 0.45, 1.0), Vector3(-0.28, 0.15, 0.0))
	cam.fov = 45.0
	cam.current = true
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 25, 0)
	add_child(sun)
	await _wait(1.0)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join("%s_%s.png" % [_leg, what]))
	cam.queue_free()
	sun.queue_free()


func _finish() -> void:
	print("[x68core] %s (%d failed)" % ["ALL CHECKS PASSED" if _failures.is_empty() else "FAILURES", _failures.size()])
	for f in _failures:
		print("[x68core]   failed: %s" % f)
	get_tree().quit(0 if _failures.is_empty() else 1)
