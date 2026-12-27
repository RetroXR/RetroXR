## The Amstrad CPC 464 on its real core (cap32), through the game's own spawn menu, slots, leads, ports
## and power button. One leg a process ("never loop cores in one process"):
##
##   python DevTools/cores/cpc_test_media.py <roms>/amstradcpc
##   "$godot" --path RetroXR res://DevTools/cores/cpc_probe.tscn -- --no-mods --leg=<leg> \
##       --media=<roms>/amstradcpc [--out=DIR]
##
##   empty      on with nothing in it, on the CTM644; keys; the lead moved to a GT65, which is green
##   power      its 5 V: none without the monitor's lead, nor with the monitor off; off with it
##   tape       one.cdt in its deck loads; out; two.cdt in while it runs
##   disk       a.dsk in the DDI-1 runs; out; b.dsk in while it runs
##   drive      on with the drive empty; a disc put in after
##   both       a disc and a tape: the disc runs, and the tape once it is put in again
##   sticks     a JY-2, and a second in its base
##
## Prints [cpc] PASS/FAIL lines and writes <leg>_<what>.png, the core's own frames. A picture's CONTENT
## is read by eye; what is asserted is that it changed when it should.
extends Node3D

const MENU_SCRIPT := "res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"
const JOY_B := 1
const JOY_SELECT := 1 << 2
const JOY_UP := 1 << 4
const JOY_LEFT := 1 << 6
const JOY_A := 1 << 8

var _failures: Array[String] = []
var _menu: Node3D = null
var _sysid := "amstradcpc"
var _leg := "empty"
var _media := ""
var _out := OS.get_user_data_dir().path_join("cpc_probe")
var _sys: RetroSystem = null
var _lib: Libretro = null


func _ok(cond: bool, msg: String) -> void:
	print("[cpc] %s  %s" % ["PASS" if cond else "FAIL", msg])
	if not cond:
		_failures.append(msg)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## By the clock: the core runs on its own thread at its own speed, however slowly the room draws.
func _wait(s: float) -> void:
	var until := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame


func _ensure_menu() -> void:
	if _menu != null:
		return
	_menu = Node3D.new()
	add_child(_menu)
	_menu.set_script(load(MENU_SCRIPT))
	_menu.set_process(false)
	_menu.set_physics_process(false)
	_menu.set_process_input(false)
	_menu.set_process_unhandled_input(false)


func _known() -> Dictionary:
	var known := {}
	for n in get_tree().get_nodes_in_group("spawned"):
		known[n] = true
	return known


func _new_spawned(known: Dictionary, want: Callable) -> Node3D:
	for waited in 300:
		for n in get_tree().get_nodes_in_group("spawned"):
			if not known.has(n) and want.call(n):
				return n as Node3D
		await get_tree().process_frame
	return null


func _spawn_token(token: String, want: Callable) -> Node3D:
	_ensure_menu()
	var known := _known()
	await _menu.call("_on_spawn_requested", token)
	return await _new_spawned(known, want)


func _spawn_piece(path: String) -> RetroCartridge:
	_ensure_menu()
	var known := _known()
	await _menu.call("_on_spawn_cartridge_requested", path, path.get_file().get_basename(), _sysid)
	return await _new_spawned(known, func(n: Node) -> bool: return n is RetroCartridge) as RetroCartridge


func _token_for(pred: Callable) -> String:
	for item: Dictionary in SpawnCatalog.items_for(_sysid):
		if pred.call(item):
			return SpawnCatalog.spawn_token(_sysid, item)
	return ""


func _plug_in(plug: Node3D, socket: int) -> bool:
	if plug == null:
		return false
	if plug is RigidBody3D:
		(plug as RigidBody3D).freeze = false
	_sys.restore_controller_plug(socket, plug)
	await _frames(40)
	var zone := _port_zone(socket)
	return zone != null and zone.picked_up_object == plug


func _port_zone(socket: int) -> XRToolsSnapZone:
	return _sys.get_node_or_null("ControllerPort%d" % (socket + 1)) as XRToolsSnapZone


func _shot(what: String) -> Image:
	var img := _lib.GetVideoImage() as Image
	if img == null or img.is_empty():
		_ok(false, "%s: a frame to save" % what)
		return null
	DirAccess.make_dir_recursive_absolute(_out)
	var path := _out.path_join("%s_%s.png" % [_leg, what])
	img.save_png(path)
	print("[cpc] frame %dx%d -> %s" % [img.get_width(), img.get_height(), path])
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


## Press the computer's own key, as a fingertip does.
func _key(code: int) -> void:
	var model := _sys.get_model() as RetroSystemModelAmstradCpc464
	for k in model.key_buttons():
		if int(k.get_meta(model.key_meta, 0)) == code:
			k.button_pressed.emit()
			await _wait(0.35)
			return
	_ok(false, "there is a key %d" % code)


## A unit off the computer's card, frozen at `at`.
func _unit(id: String, at: Vector3) -> RetroExpansion:
	var unit := await _spawn_token("expansion:" + id, func(n: Node) -> bool: return n is RetroExpansion) as RetroExpansion
	if unit == null:
		_ok(false, "%s spawns" % id)
		return null
	(unit as RigidBody3D).freeze = true
	unit.global_position = at
	await _frames(10)
	return unit


func _lead_into(unit: RetroExpansion, zone: XRToolsSnapZone) -> void:
	var plug := (unit.get_lead() as UnitLead).plug_at(0)
	plug.freeze = false
	zone.pick_up_object(plug)
	await _frames(40)


## The DDI-1 on its interface at FLOPPY DISC.
func _drive() -> RetroExpansion:
	var interface := await _unit("amstrad_ddi1_interface", Vector3(0.3, 0.05, -0.5))
	var drive := await _unit("amstrad_ddi1", Vector3(0.5, 0.05, -0.5))
	_sys.restore_expansion(interface)
	await _wait(0.8)
	_ok(interface.get_host() == _sys, "the interface is on the computer")
	await _lead_into(interface, drive.find_children("*", "UnitLeadPort", true, false)[0])
	await _wait(0.5)
	_ok(drive.get_host() == _sys, "and the drive on its ribbon")
	return drive


## A monitor of this kind with the lead between it and the computer.
var _lead: Node3D = null

func _monitor(kind: String) -> RetroTV:
	var tv := await _spawn_token("tv:" + kind, func(n: Node) -> bool: return n is RetroTV) as RetroTV
	if tv == null:
		_ok(false, "%s spawns" % kind)
		return null
	tv.freeze = true
	tv.global_position = Vector3(0, 0.05, -0.9)
	await _frames(20)
	return tv


## The lead's socket on the computer or a monitor: its 5 V's, or its picture's.
func _socket_for(on: Node, volts: bool) -> XRToolsSnapZone:
	if on is RetroTV:
		return CompositeCable.port_named(on, "PowerOutlet" if volts else "AmstradIn") as XRToolsSnapZone
	if volts:
		var inlets := PowerInput.of(on).inlets()
		return null if inlets.is_empty() else inlets[0] as XRToolsSnapZone
	for port: Node in on.find_children("*", "RcaPort", true, false):
		if str(port.get("connector")) == "amstrad_monitor_plug":
			return port as XRToolsSnapZone
	return null


func _cable_up(tv: RetroTV) -> void:
	if _lead == null:
		_lead = await _spawn_token("amstrad_monitor_cable", func(n: Node) -> bool: return n is AmstradMonitorCable) as Node3D
	await _frames(20)
	for row: Array in [["PlugA0", _sys], ["PlugA1", _sys], ["PlugB0", tv], ["PlugB1", tv]]:
		var plug := _lead.get_node(str(row[0])) as RcaPlug
		var held := plug.seated_port()
		if held != null and (row[1] as Node).is_ancestor_of(held):
			continue
		if held != null:
			(held as XRToolsSnapZone).drop_object()
			await _frames(5)
		var into := _socket_for(row[1], str(row[0]).ends_with("1"))
		if into == null:
			_ok(false, "%s has a socket on %s" % [row[0], (row[1] as Node).name])
			continue
		plug.freeze = false
		into.pick_up_object(plug)
		await _frames(5)
	await _wait(0.6)


## A cassette into the machine's own deck.
func _tape(file: String) -> RetroCartridge:
	var cart := await _spawn_piece(_media.path_join(file))
	var zone := _sys.get_node("CartridgeSlot") as XRToolsSnapZone
	if _sys.get_model().has_method("set_lid_open"):
		_sys.get_model().call("set_lid_open", true)
		await _wait(0.8)
	zone.pick_up_object(cart)
	await _wait(1.0)
	_ok(zone.picked_up_object == cart, "%s in the deck" % file)
	return cart


func _tape_out() -> void:
	var zone := _sys.get_node("CartridgeSlot") as XRToolsSnapZone
	var old := zone.picked_up_object as Node3D
	zone.drop_object()
	await _wait(0.5)
	old.queue_free()
	await _wait(0.5)


func _take_out(unit: RetroExpansion) -> void:
	var old := (unit.get("_slot") as MediaSlot).get_media()
	unit.call("_on_open_pressed")
	await _wait(1.5)
	old.queue_free()
	await _wait(0.5)


## `file` into `unit`, by its lid or its slot.
func _insert(unit: RetroExpansion, file: String) -> void:
	var tray := unit.get("_tray") as MediaTray
	if tray != null:
		tray.set_open(true)
		await _wait(0.6)
	unit.restore_media_in_slot(await _spawn_piece(_media.path_join(file)))
	await _wait(0.6)
	if tray != null:
		tray.set_open(false)
	await _wait(1.2)
	_ok(unit.get_loaded_media_path().ends_with(file), "%s is in the %s" % [file, unit.expansion_id])


func _pad(spawn: String, socket: int) -> Node3D:
	var pad := await _spawn_token(_token_for(func(e: Dictionary) -> bool: return str(e.get("spawn", "")) == spawn),
		func(n: Node) -> bool: return n is RetroMouse or n is RetroController) as Node3D
	if pad == null:
		_ok(false, "%s spawns" % spawn)
		return null
	pad.global_position = Vector3(0.45, 0.05, 0.1 + 0.2 * socket)
	await _frames(20)
	var plug: Node3D = pad.get("_cable_plug") if pad is RetroMouse else (pad as RetroController).get_plug()
	_ok(await _plug_in(plug, socket), "%s in port %d" % [spawn, socket])
	return pad


func _power_on(secs: float) -> bool:
	(_sys.get_node("PowerButton") as VRButton).button_pressed.emit()
	for w in 600:
		if _sys.is_powered_on:
			break
		await get_tree().process_frame
	await _wait(secs)
	_ok(_sys.is_powered_on, "its POWER switched it on")
	return _sys.is_powered_on


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--leg="):
			_leg = a.get_slice("=", 1)
		elif a.begins_with("--media="):
			_media = a.get_slice("=", 1)
		elif a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	get_tree().create_timer(240.0).timeout.connect(func() -> void:
		_ok(false, "timed out")
		_finish())
	await _frames(5)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	_sys = await _spawn_token(_token_for(func(i: Dictionary) -> bool:
		return str(i.get("kind", "")) == "system" and str(i.get("model_id", "")) == "amstrad_cpc464_primitive"),
		func(n: Node) -> bool: return n is RetroSystem) as RetroSystem
	if _sys == null:
		_ok(false, "the computer spawns")
		_finish()
		return
	if _sys.resolve_core_name().is_empty():
		_sys.core_name = "cap32"
	(_sys as RigidBody3D).freeze = true
	_sys.global_transform = Transform3D.IDENTITY
	await _frames(30)
	_lib = _sys.get_libretro_node()
	_lib.connect("content_load_failed", func(reason: String) -> void:
		_ok(false, "content_load_failed: %s" % reason.replace("\n", " | ")))
	print("[cpc] %s: core %s" % [_sysid, _sys.resolve_core_name()])
	await call("_leg_" + _leg)
	if _sys.is_powered_on:
		_sys.power_off()
	await _wait(1.0)
	_finish()


## The share of a frame that is green and nothing else.
func _greenness(img: Image) -> float:
	var n := 0
	var g := 0
	for y in range(0, img.get_height(), 4):
		for x in range(0, img.get_width(), 4):
			var p := img.get_pixel(x, y)
			if maxf(p.r, maxf(p.g, p.b)) > 0.05:
				n += 1
				if p.g > p.r + 0.02 and p.g > p.b + 0.02:
					g += 1
	return float(g) / float(maxi(n, 1))


func _leg_empty() -> void:
	var color := await _monitor("amstrad_ctm644")
	await _cable_up(color)
	if not await _power_on(5.0):
		return
	var on := _shot("on")
	_ok(_greenness(on) < 0.5, "in color on the CTM644")
	await _key(97)
	_ok(_diff(on, _shot("a")) > 0.0001, "its own A is typed")
	for code: int in [308, 127, 93, 92, 61, 91, 59, 47, 271, 266, 256, 265, 304, 306, 301, 9, 27, 13, 32, 273]:
		_ok((_sys.get_model() as RetroSystemModelAmstradCpc464).key_buttons().any(func(k: Node) -> bool: return int(k.get_meta(_sys.get_model().get("key_meta"), 0)) == code), "a key for %d" % code)
	var green := await _monitor("amstrad_gt65")
	green.global_position.x = 0.8
	await _cable_up(green)
	await _wait(2.0)
	_ok(_sys.is_powered_on, "still on, its lead moved (power simulation is off)")
	_ok(_greenness(_shot("green")) > 0.9, "in green on the GT65")


func _leg_power() -> void:
	AppPrefs.power_simulation = true
	var plate := (load("res://Scenes/Objects/room/wall_outlet.tscn") as PackedScene).instantiate() as Node3D
	add_child(plate)
	plate.global_position = Vector3(0, 0.3, -2.0)
	var tv := await _monitor("amstrad_ctm644")
	tv.set_power(true)
	var wall: XRToolsSnapZone = null
	for z: Node in plate.find_children("*", "", true, false):
		if z is XRToolsSnapZone:
			wall = z
			break
	(tv.power_input().captive as CaptiveMainsCord).set_hidden(false)
	wall.pick_up_object((tv.power_input().captive as Node).get("wall_plug"))
	await _wait(0.6)
	(_sys.get_node("PowerButton") as VRButton).button_pressed.emit()
	await _wait(1.0)
	_ok(not _sys.is_powered_on, "no power without the monitor's lead: %s" % PowerInput.of(_sys).why_not())
	await _cable_up(tv)
	_ok(PowerInput.of(_sys).is_live(), "5 V up the lead")
	if not await _power_on(3.0):
		return
	tv.set_power(false)
	await _wait(1.0)
	_ok(not _sys.is_powered_on, "the monitor switched off takes the computer with it")


func _leg_tape() -> void:
	await _tape("one.cdt")
	if not await _power_on(40.0):
		return
	var one := _shot("one")
	await _tape_out()
	for code: int in [27, 27]:
		await _key(code)
	await _wait(1.0)
	await _tape("two.cdt")
	await _wait(40.0)
	_ok(_diff(one, _shot("two")) > 0.0001, "another put in while it runs is read")


func _leg_disk() -> void:
	var drive := await _drive()
	await _insert(drive, "a.dsk")
	if not await _power_on(8.0):
		return
	var a := _shot("a")
	for code: int in [27, 27]:
		await _key(code)
	await _take_out(drive)
	for code: int in [99, 97, 116, 13]:
		await _key(code)
	await _wait(3.0)
	_shot("out")
	await _key(99)
	await _insert(drive, "b.dsk")
	for code: int in [99, 97, 116, 13]:
		await _key(code)
	await _wait(3.0)
	_ok(_diff(a, _shot("b_cat")) > 0.0001, "another put in is read")


func _leg_drive() -> void:
	var drive := await _drive()
	if not await _power_on(6.0):
		return
	var none := _shot("empty")
	await _insert(drive, "a.dsk")
	for code: int in [99, 97, 116, 13]:
		await _key(code)
	await _wait(3.0)
	_ok(_diff(none, _shot("cat")) > 0.0001, "a disc put in after the power-on is read")


func _leg_both() -> void:
	var drive := await _drive()
	await _insert(drive, "a.dsk")
	await _tape("one.cdt")
	if not await _power_on(8.0):
		return
	var a := _shot("disk")
	for code: int in [27, 27]:
		await _key(code)
	await _tape_out()
	await _tape("one.cdt")
	await _wait(40.0)
	_ok(_diff(a, _shot("tape")) > 0.0001, "the tape put in again is loaded")


func _leg_sticks() -> void:
	var one := await _pad("amsoft_jy2", 0) as AnimatedController
	var two := await _spawn_token(_token_for(func(e: Dictionary) -> bool: return str(e.get("spawn", "")) == "amsoft_jy2"),
		func(n: Node) -> bool: return n is RetroController and n != one) as AnimatedController
	await _frames(20)
	var base: XRToolsSnapZone = null
	for z: Node in one.find_children("*", "", true, false):
		if z is XRToolsSnapZone and z != one.get("_grab"):
			base = z
	_ok(base != null, "a socket in its base")
	if base != null:
		two.get_plug().freeze = false
		base.pick_up_object(two.get_plug())
		await _wait(0.6)
		_ok(_sys.get("_ports").controllers.size() > 1 and _sys.get("_ports").controllers[1] == two, "the second is player 2's")
	if not await _power_on(5.0):
		return
	var last := _shot("on")
	# On the keyboard's matrix both sticks are keys: the first's fire 2 is Z, the second's up is 6.
	for press: Array in [[one, "one_fire2", JOY_B], [two, "two_up", JOY_UP]]:
		(press[0] as AnimatedController).set_external_buttons(&"probe", press[2])
		await _wait(0.4)
		(press[0] as AnimatedController).set_external_buttons(&"probe", 0)
		await _wait(0.4)
		var now := _shot(press[1])
		_ok(_diff(last, now) > 0.0001, press[1])
		last = now


func _finish() -> void:
	print("[cpc] %s (%d failed)" % ["ALL CHECKS PASSED" if _failures.is_empty() else "FAILURES", _failures.size()])
	for f in _failures:
		print("[cpc]   failed: %s" % f)
	get_tree().quit(0 if _failures.is_empty() else 1)
