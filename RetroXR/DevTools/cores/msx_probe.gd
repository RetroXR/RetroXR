## The Sony HB-75P on its real core (blueMSX), through the game's own spawn menu, slots, leads, ports
## and power button. One leg a process ("never loop cores in one process"):
##
##   python DevTools/cores/msx_test_media.py <roms>/msx <C-BIOS Machines folder> <libretro>/system/bluemsx
##   "$godot" --path RetroXR res://DevTools/cores/msx_probe.tscn -- --no-mods --leg=<leg> \
##       --media=<roms>/msx [--out=DIR]
##
##   empty      on with nothing in it
##   carts      read1.mx1 in slot 1, quiet.mx1 in slot 2; its own keys, the JS-55 in port 1 and a CX40
##              in port 2, and no SELECT from either; the MOS-1, which the core does not read
##   slot2      a cartridge in slot 2 alone
##   msx2       read2.mx2: an MSX2
##   disk       diskA.dsk in the HBD-50 with a cartridge in slot 1; out; diskB.dsk in, all while it runs
##   drive      on with the drive empty, a disk put in after; then a list of two (pair.m3u)
##   tape       tape.mx1 in slot 1 reads tape.cas in the SDC-500
##   both       a disk and a tape: the disk runs
##   refused    a disk with only C-BIOS installed: not started, and why
##
## The media are msx_test_media.py's own programs over C-BIOS: no real BASIC or Disk BASIC is tried
## here, and none is downloaded.
##
## Prints [msx] PASS/FAIL lines and writes <leg>_<what>.png, the core's own frames. A
## picture's CONTENT is read by eye; what is asserted is that it changed when it should.
extends Node3D

const MENU_SCRIPT := "res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"
const JOY_B := 1
const JOY_SELECT := 1 << 2
const JOY_UP := 1 << 4
const JOY_LEFT := 1 << 6
const JOY_A := 1 << 8

var _failures: Array[String] = []
var _menu: Node3D = null
var _sysid := "msx"
var _leg := "empty"
var _media := ""
var _out := OS.get_user_data_dir().path_join("msx_probe")
var _sys: RetroSystem = null
var _lib: Libretro = null


func _ok(cond: bool, msg: String) -> void:
	print("[msx] %s  %s" % ["PASS" if cond else "FAIL", msg])
	if not cond:
		_failures.append(msg)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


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
	print("[msx] frame %dx%d -> %s" % [img.get_width(), img.get_height(), path])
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
	var model := _sys.get_model() as RetroSystemModelSonyHb75p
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


## The HBD-50 on its interface in slot 2.
func _drive() -> RetroExpansion:
	var interface := await _unit("sony_hbd50_interface", Vector3(0.3, 0.05, -0.4))
	var drive := await _unit("sony_hbd50", Vector3(0.4, 0.05, -0.55))
	await _lead_into(interface, drive.find_children("*", "UnitLeadPort", true, false)[0])
	(_sys.get("_slot2") as XRToolsSnapZone).pick_up_object(interface)
	await _wait(0.8)
	_ok(drive.get_host() == _sys, "the drive is on the computer")
	return drive


func _recorder() -> RetroExpansion:
	_sys.build_lead_sockets()
	var recorder := await _unit("sony_sdc500", Vector3(-0.4, 0.05, -0.3))
	await _lead_into(recorder, _sys.lead_socket("msx_tape"))
	_ok(recorder.get_host() == _sys, "the recorder is on the computer")
	return recorder


func _cart(file: String, slot := 1) -> void:
	var cart := await _spawn_piece(_media.path_join(file))
	var zone := (_sys.get_node("CartridgeSlot") if slot == 1 else _sys.get("_slot2")) as XRToolsSnapZone
	zone.pick_up_object(cart)
	await _wait(0.8)
	_ok(zone.picked_up_object == cart, "%s in slot %d" % [file, slot])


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
		return str(i.get("kind", "")) == "system" and str(i.get("model_id", "")) == "sony_hb75p_primitive"),
		func(n: Node) -> bool: return n is RetroSystem) as RetroSystem
	if _sys == null:
		_ok(false, "the computer spawns")
		_finish()
		return
	if _sys.resolve_core_name().is_empty():
		_sys.core_name = "bluemsx"
	(_sys as RigidBody3D).freeze = true
	_sys.global_transform = Transform3D.IDENTITY
	await _frames(30)
	_lib = _sys.get_libretro_node()
	_lib.connect("content_load_failed", func(reason: String) -> void:
		_ok(false, "content_load_failed: %s" % reason.replace("\n", " | ")))
	print("[msx] %s: core %s" % [_sysid, _sys.resolve_core_name()])
	await call("_leg_" + _leg)
	if _sys.is_powered_on:
		_sys.power_off()
	await _wait(1.0)
	_finish()


func _leg_empty() -> void:
	if not await _power_on(6.0):
		return
	_ok(_diff(_shot("on"), _shot("on2")) < 0.01, "it runs")


func _leg_carts() -> void:
	var one := await _pad("sony_js55", 0) as AnimatedController
	var two := await _pad("atari_2600_cx40", 1) as AnimatedController
	await _cart("read1.mx1", 1)
	await _cart("quiet.mx1", 2)
	if not await _power_on(6.0):
		return
	var rest := _shot("on")
	for key: Array in [["a", 97], ["lbracket", 91], ["rbracket", 93], ["pound", 96], ["graph", 308], ["select", 280], ["stop", 279], ["cap", 301], ["up", 273]]:
		_sys._core_key(key[1], true)
		await _wait(0.3)
		_ok(_diff(rest, _shot("key_" + str(key[0]))) > 0.0001, "%s reads at the core" % key[0])
		_sys._core_key(key[1], false)
		await _wait(0.3)
	_ok(_diff(rest, _shot("rest")) < 0.0001, "and lets go")
	await _key(97)
	for row: Array in [[one, "js55"], [two, "cx40"]]:
		for press: Array in [["left_1", JOY_LEFT | JOY_A], ["up_2", JOY_UP | JOY_B]]:
			(row[0] as AnimatedController).set_external_buttons(&"probe", press[1])
			await _wait(0.3)
			_ok(_diff(rest, _shot("%s_%s" % [row[1], press[0]])) > 0.0001, "the %s, %s" % [row[1], press[0]])
		(row[0] as AnimatedController).set_external_buttons(&"probe", JOY_SELECT)
		await _wait(0.6)
		_ok(_diff(rest, _shot("%s_select" % row[1])) < 0.0001, "the %s's SELECT is nothing to the core" % row[1])
		(row[0] as AnimatedController).set_external_buttons(&"probe", 0)
		await _wait(0.3)
	(_port_zone(0)).drop_object()
	await _wait(0.5)
	await _pad("sony_mos1", 0)
	_ok(_sys.msx_mouse_unread_port() == 0, "the core lists no mouse, and the machine says so")
	_shot("mouse")
	_sys.reset() if _sys.has_method("reset") else null
	await _wait(5.0)
	_shot("after_reset")


func _leg_slot2() -> void:
	await _cart("read1.mx1", 2)
	if await _power_on(6.0):
		_shot("on")


func _leg_msx2() -> void:
	await _cart("read2.mx2", 1)
	if await _power_on(8.0):
		_shot("on")


func _leg_disk() -> void:
	var drive := await _drive()
	await _cart("quiet.mx1", 1)
	await _insert(drive, "diskA.dsk")
	if not await _power_on(7.0):
		return
	var a := _shot("diskA")
	await _take_out(drive)
	await _wait(2.0)
	var out := _shot("out")
	_ok(_diff(a, out) > 0.0001, "taken out, it is gone")
	await _insert(drive, "diskB.dsk")
	await _wait(2.0)
	var b := _shot("diskB")
	_ok(_diff(out, b) > 0.0001 and _diff(a, b) > 0.00005, "another put in is read")


func _leg_drive() -> void:
	var drive := await _drive()
	if not await _power_on(7.0):
		return
	var none := _shot("empty")
	await _insert(drive, "diskA.dsk")
	await _wait(2.0)
	_ok(_diff(none, _shot("diskA")) > 0.0001, "a disk put in after the power-on is read")
	await _take_out(drive)
	await _insert(drive, "pair.m3u")
	await _wait(2.0)
	_shot("pair_diskB")


func _leg_tape() -> void:
	var recorder := await _recorder()
	await _cart("tape.mx1", 1)
	await _insert(recorder, "tape.cas")
	if await _power_on(12.0):
		_shot("tape")


func _leg_both() -> void:
	var drive := await _drive()
	var recorder := await _recorder()
	await _insert(drive, "diskA.dsk")
	await _insert(recorder, "tape.cas")
	if await _power_on(7.0):
		_shot("diskA")


func _leg_refused() -> void:
	var rom := CoreDownloadManager.default_system_dir("bluemsx").path_join("Machines/Shared Roms/MSX.rom")
	DirAccess.rename_absolute(rom, rom + ".away")
	var drive := await _drive()
	await _insert(drive, "diskA.dsk")
	(_sys.get_node("PowerButton") as VRButton).button_pressed.emit()
	await _wait(3.0)
	_ok(not _sys.is_powered_on and _sys.expansion_launch().launch_refusal.get("title") == "MSX BIOS required",
		"a disk on C-BIOS is refused: %s" % str(_sys.expansion_launch().launch_refusal))
	DirAccess.rename_absolute(rom + ".away", rom)


func _finish() -> void:
	print("[msx] %s (%d failed)" % ["ALL CHECKS PASSED" if _failures.is_empty() else "FAILURES", _failures.size()])
	for f in _failures:
		print("[msx]   failed: %s" % f)
	get_tree().quit(0 if _failures.is_empty() else 1)
