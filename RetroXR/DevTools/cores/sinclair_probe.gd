## The ZX81 and the ZX Spectrum on their real cores (81, fuse), through the game's own spawn
## menu, leads and power button. One leg a process ("never loop cores in one process"):
##
##   "$godot" --path RetroXR res://DevTools/cores/sinclair_probe.tscn -- --no-mods --leg=<leg> \
##       [--tape=PATH] [--rom=PATH] [--out=DIR]
##
##   zx81        switched on with nothing in it, then P and 1 on its own keys: PRINT 1 at the foot
##   zx81tape    --tape (a .p) in the recorder on EAR, then switched on: the program is there
##   spectrum    switched on with nothing in it, P and 1 on its own keys; the badge switched it on
##   tapeboot    --tape (a .tap) in the recorder, then switched on: it loads
##   tapeswap    on with an empty recorder; the tape goes in while it runs, then LOAD "" typed
##   cartridge   the Interface 2 on the edge, --rom in its slot, a tape in the recorder: the ROM runs
##   joystick    the Interface 2, a pad in each port, held left: 6 typed by the first, 1 by the second
##
## Prints [sinclair] PASS/FAIL lines and writes <leg>_<what>.png, the core's own frames. A
## picture's CONTENT is read by eye; what is asserted is that it changed when it should.
extends Node3D

const MENU_SCRIPT := "res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"
const K_ENTER := 13
const K_SYMBOL := 306
const JOY_LEFT := 1 << 6
const JOY_RIGHT := 1 << 7

var _failures: Array[String] = []
var _menu: Node3D = null
var _disk_info: Array = []
var _sysid := "zxspectrum"
var _leg := "spectrum"
var _tape := ""
var _rom := ""
var _out := OS.get_user_data_dir().path_join("sinclair_probe")
var _sys: RetroSystem = null
var _lib: Libretro = null


func _ok(cond: bool, msg: String) -> void:
	print("[sinclair] %s  %s" % ["PASS" if cond else "FAIL", msg])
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
	print("[sinclair] frame %dx%d -> %s" % [img.get_width(), img.get_height(), path])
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
	var model := _sys.get_model() as RetroSystemModelSinclair
	for k in model.key_buttons():
		if int(k.get_meta(model.key_meta, 0)) == code:
			k.button_pressed.emit()
			await _wait(0.35)
			return
	_ok(false, "there is a key %d" % code)


## SYMBOL SHIFT and a key: two held at once, which a pressed button is not.
func _symbol(code: int) -> void:
	_sys._core_key(K_SYMBOL, true)
	await _wait(0.08)
	_sys._core_key(code, true)
	await _wait(0.1)
	_sys._core_key(code, false)
	await _wait(0.08)
	_sys._core_key(K_SYMBOL, false)
	await _wait(0.25)


func _unit(id: String, connector := "") -> RetroExpansion:
	var unit := await _spawn_token(_token_for(func(i: Dictionary) -> bool:
		return id in SpawnCatalog.spawn_token(_sysid, i)), func(n: Node) -> bool: return n is RetroExpansion) as RetroExpansion
	if unit == null:
		_ok(false, "%s spawns" % id)
		return null
	(unit as RigidBody3D).freeze = true
	unit.global_position = Vector3(-0.4, 0.05, -0.1) if not connector.is_empty() else Vector3(0.0, 0.3, -0.5)
	await _frames(10)
	if not connector.is_empty():
		_sys.build_lead_sockets()
		var lead := unit.get_lead()
		lead.plug.freeze = false
		_sys.lead_socket(connector).pick_up_object(lead.plug)
	else:
		var zone := _sys.get_node_or_null(SystemExpansions.unit_socket_name(ExpansionCatalog.socket_of(id))) as XRToolsSnapZone
		if zone != null and zone.enabled and bool(zone.snap_filter.call(unit)):
			zone.pick_up_object(unit)
	await _frames(40)
	_ok(unit.get_host() == _sys, "%s is on the computer" % id)
	return unit


func _load_tape(recorder: RetroExpansion) -> void:
	var tape := await _spawn_piece(_tape)
	var tray := recorder.get("_tray") as MediaTray
	tray.set_open(true)
	await _wait(0.5)
	recorder.restore_media_in_slot(tape)
	await _wait(0.5)
	tray.set_open(false)
	await _wait(1.0)
	_ok(recorder.get_loaded_media_path().ends_with(_tape.get_file()), "the tape is in the recorder")


func _power_on(secs: float) -> bool:
	(_sys.get_node("PowerButton") as VRButton).button_pressed.emit()
	for w in 600:
		if _sys.is_powered_on:
			break
		await get_tree().process_frame
	await _wait(secs)
	_ok(_sys.is_powered_on, "pressing its name switched it on")
	return _sys.is_powered_on


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--leg="):
			_leg = a.get_slice("=", 1)
		elif a.begins_with("--tape="):
			_tape = a.get_slice("=", 1)
		elif a.begins_with("--rom="):
			_rom = a.get_slice("=", 1)
		elif a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	_sysid = "zx81" if _leg.begins_with("zx81") else "zxspectrum"
	get_tree().create_timer(150.0).timeout.connect(func() -> void:
		_ok(false, "timed out")
		_finish())
	await _frames(5)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	_sys = await _spawn_token(_token_for(func(i: Dictionary) -> bool:
		return str(i.get("kind", "")) == "system" and str(i.get("model_id", "")) == _sysid + "_primitive"),
		func(n: Node) -> bool: return n is RetroSystem) as RetroSystem
	if _sys == null:
		_ok(false, "the computer spawns")
		_finish()
		return
	if _sys.resolve_core_name().is_empty():
		_sys.core_name = "81" if _sysid == "zx81" else "fuse"
	(_sys as RigidBody3D).freeze = true
	_sys.global_transform = Transform3D.IDENTITY
	await _frames(30)
	_lib = _sys.get_libretro_node()
	_lib.disk_control_ready.connect(func(has: bool, count: int, index: int, ejected: bool) -> void:
		_disk_info = [has, count, index, ejected]
		print("[sinclair] disk control: has=%s images=%d index=%d ejected=%s" % [has, count, index, ejected]))
	_lib.connect("content_load_failed", func(reason: String) -> void:
		_ok(false, "content_load_failed: %s" % reason.replace("\n", " | ")))
	print("[sinclair] %s: core %s" % [_sysid, _sys.resolve_core_name()])
	match _leg:
		"zx81", "spectrum":
			await _leg_empty()
		"zx81tape", "tapeboot":
			await _load_tape(await _unit(_sysid + "_recorder", "zx_ear"))
			if await _power_on(12.0):
				_shot("loaded")
		"tapeswap":
			await _leg_swap()
		"cartridge":
			await _leg_cartridge()
		"joystick":
			await _leg_joystick()
	if _sys.is_powered_on:
		_sys.power_off()
	await _wait(1.0)
	_finish()


func _leg_empty() -> void:
	if not await _power_on(6.0):
		return
	var blank := _shot("on")
	await _key("p".unicode_at(0))
	await _key("1".unicode_at(0))
	await _wait(0.8)
	_ok(_diff(blank, _shot("typed")) > 0.0005, "its own P and 1 reached the core")


func _leg_swap() -> void:
	var recorder := await _unit("zxspectrum_recorder", "zx_ear")
	if not await _power_on(5.0):
		return
	await _load_tape(recorder)
	_ok(_disk_info.size() == 4 and int(_disk_info[1]) >= 1 and not bool(_disk_info[3]), "the core holds the tape (%s)" % str(_disk_info))
	var before := _shot("before")
	await _key("j".unicode_at(0))
	await _symbol("p".unicode_at(0))
	await _symbol("p".unicode_at(0))
	_shot("typed")
	await _key(K_ENTER)
	await _wait(12.0)
	_ok(_diff(before, _shot("loaded")) > 0.0005, "LOAD found it")


func _leg_cartridge() -> void:
	var recorder := await _unit("zxspectrum_recorder", "zx_ear")
	if not _tape.is_empty():
		await _load_tape(recorder)
	var unit := await _unit("zx_interface2")
	var cart := await _spawn_piece(_rom)
	_ok(cart != null and cart.kind() == MediaForm.KIND_CART, "the .rom is a cartridge")
	unit.restore_media_in_slot(cart)
	await _wait(0.6)
	_ok(unit.get_loaded_media_path().ends_with(_rom.get_file()), "it is in the Interface 2")
	if await _power_on(5.0):
		_shot("on")


func _leg_joystick() -> void:
	await _unit("zx_interface2")
	var pads: Array[RetroController] = []
	for i in 2:
		var pad := await _spawn_token(_token_for(func(e: Dictionary) -> bool: return str(e.get("spawn", "")) == SpawnCatalog.PRIMITIVE_CONTROLLER),
			func(n: Node) -> bool: return n is RetroController) as RetroController
		if pad == null:
			_ok(false, "a pad spawns")
			return
		pad.global_position = Vector3(-0.2 + 0.4 * i, 0.03, 0.35)
		await _frames(20)
		_ok(await _plug_in(pad.get_plug(), i), "a pad in joystick port %d" % (i + 1))
		pads.append(pad)
	if not await _power_on(6.0):
		return
	var before := _shot("on")
	await _key("p".unicode_at(0))
	for i in 2:
		(pads[i] as AnimatedController).set_external_buttons(&"probe", JOY_LEFT)
		await _wait(0.12)
		(pads[i] as AnimatedController).set_external_buttons(&"probe", 0)
		await _wait(0.6)
	_ok(_diff(before, _shot("left_left")) > 0.0005, "the pads reached the core")


func _finish() -> void:
	print("[sinclair] %s (%d failed)" % ["ALL CHECKS PASSED" if _failures.is_empty() else "FAILURES", _failures.size()])
	for f in _failures:
		print("[sinclair]   failed: %s" % f)
	get_tree().quit(0 if _failures.is_empty() else 1)
