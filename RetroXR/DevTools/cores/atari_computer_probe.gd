## The Atari 800XL and the 520ST on their real cores (atari800, hatari), through the game's own
## spawn menu, leads, ports and power button. One leg a process ("never loop cores in one process"):
##
##   python DevTools/cores/atari_test_media.py <media folder>
##   "$godot" --path RetroXR res://DevTools/cores/atari_computer_probe.tscn -- --no-mods --leg=<leg> \
##       --media=<media folder> [--out=DIR]
##
##   xlempty    on with nothing in it: BASIC, and PRINT 1+1 on its own keys
##   xlcart     test.car in the slot: the console keys, HELP and a CX40 in each port, as it reads them
##   xlpaddles  test.car, the CX30 in port 1, turned one way and then the other
##   xldisk     disk1.atr in the 1050 behind the 1010; off, disk2.atr in, on again
##   xltape     tape.cas in the 1010
##   xllive     on empty with both units; disk1 in, then disk2; the OS's cold start, called from BASIC
##   xllivetape on empty with both units; disk1 in, then the cassette; the same
##   st         the SF354 empty; st1.st in while it runs, then st2.st; A on its keys, the mouse, a CX40
##   ststick0   no mouse: a CX40 in port 0
##   stmono     the SM124 on its cable
##
## The st legs need atari_test_media.py's tos.img as the core's system file. It is a test
## program, not an operating system: a real TOS is not tried here, and none is downloaded.
##
## Prints [atari] PASS/FAIL lines and writes <leg>_<what>.png, the core's own frames. A
## picture's CONTENT is read by eye; what is asserted is that it changed when it should.
extends Node3D

const MENU_SCRIPT := "res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"
const JOY_B := 1
const JOY_UP := 1 << 4
const JOY_LEFT := 1 << 6
const JOY_RIGHT := 1 << 7

var _failures: Array[String] = []
var _menu: Node3D = null
var _disk_info: Array = []
var _sysid := "atari800"
var _leg := "xlempty"
var _media := ""
var _out := OS.get_user_data_dir().path_join("atari_computer_probe")
var _sys: RetroSystem = null
var _lib: Libretro = null


func _ok(cond: bool, msg: String) -> void:
	print("[atari] %s  %s" % ["PASS" if cond else "FAIL", msg])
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
	print("[atari] frame %dx%d -> %s" % [img.get_width(), img.get_height(), path])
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
	var model := _sys.get_model() as RetroSystemModelAtariWedge
	for k in model.key_buttons():
		if int(k.get_meta(model.key_meta, 0)) == code:
			k.button_pressed.emit()
			await _wait(0.35)
			return
	_ok(false, "there is a key %d" % code)


## Keys held at once at the core for a moment (a shot of them named `what`), which a pressed
## button is not.
func _held(codes: Array, what: String) -> Image:
	for code: int in codes:
		_sys._core_key(code, true)
		await _wait(0.06)
	await _wait(0.25)
	var img := _shot(what)
	for code: int in codes:
		_sys._core_key(code, false)
	await _wait(0.2)
	return img


## A unit off the computer's card, its cable's far end in `zone`.
func _unit(id: String, at: Vector3, zone: XRToolsSnapZone) -> RetroExpansion:
	var unit := await _spawn_token(_token_for(func(i: Dictionary) -> bool:
		return SpawnCatalog.spawn_token(_sysid, i) == "expansion:" + id), func(n: Node) -> bool: return n is RetroExpansion) as RetroExpansion
	if unit == null:
		_ok(false, "%s spawns" % id)
		return null
	(unit as RigidBody3D).freeze = true
	unit.global_position = at
	await _frames(10)
	var plug := (unit.get_lead() as UnitLead).plug_at(0)
	plug.freeze = false
	zone.pick_up_object(plug)
	await _frames(40)
	_ok(unit.get_host() == _sys, "%s is on the computer" % id)
	return unit


## The 1050 in PERIPHERAL and the 1010 behind it: [drive, recorder].
func _sio_chain() -> Array:
	_sys.build_lead_sockets()
	var drive := await _unit("atari_1050", Vector3(-0.5, 0.05, 0.0), _sys.lead_socket("atari_sio"))
	var free_socket: XRToolsSnapZone = null
	for port in drive.own_lead_sockets():
		if port.picked_up_object == null:
			free_socket = port
	var recorder := await _unit("atari_1010", Vector3(-0.9, 0.05, 0.0), free_socket)
	return [drive, recorder]


## `file` of the test media in `unit`, whatever it held taken out first.
func _insert(unit: RetroExpansion, file: String) -> void:
	var bay := unit.get_node("MediaBay") as XRToolsSnapZone
	var tray := unit.get("_tray") as MediaTray
	var lid := bool(ExpansionCatalog.field_of(unit.expansion_id, "lid"))
	if lid:
		tray.set_open(true)
		await _wait(0.6)
	# A slot holds its disk itself, a lidded bay by its zone.
	var slot := unit.get("_slot") as MediaSlot
	var old := bay.picked_up_object as Node3D
	if slot != null and not unit.get_media_path().is_empty():
		old = slot.get("_media") as Node3D
		unit.call("_on_open_pressed")
		await _wait(1.5)
		old.emit_signal("picked_up", old)
	elif old != null:
		bay.drop_object()
	if old != null:
		await _wait(0.5)
		old.queue_free()
		await _wait(0.5)
	var piece := await _spawn_piece(_media.path_join(file))
	unit.restore_media_in_slot(piece)
	await _wait(0.6)
	if lid:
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
	_sysid = "atarist" if _leg.begins_with("st") else "atari800"
	get_tree().create_timer(240.0).timeout.connect(func() -> void:
		_ok(false, "timed out")
		_finish())
	await _frames(5)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	_sys = await _spawn_token(_token_for(func(i: Dictionary) -> bool:
		return str(i.get("kind", "")) == "system" and str(i.get("model_id", "")) in ["atari800xl_primitive", "atari520st_primitive"]),
		func(n: Node) -> bool: return n is RetroSystem) as RetroSystem
	if _sys == null:
		_ok(false, "the computer spawns")
		_finish()
		return
	if _sys.resolve_core_name().is_empty():
		_sys.core_name = "hatari" if _sysid == "atarist" else "atari800"
	(_sys as RigidBody3D).freeze = true
	_sys.global_transform = Transform3D.IDENTITY
	await _frames(30)
	_lib = _sys.get_libretro_node()
	_lib.disk_control_ready.connect(func(has: bool, count: int, index: int, ejected: bool) -> void:
		_disk_info = [has, count, index, ejected]
		print("[atari] disk control: has=%s images=%d index=%d ejected=%s" % [has, count, index, ejected]))
	_lib.connect("content_load_failed", func(reason: String) -> void:
		_ok(false, "content_load_failed: %s" % reason.replace("\n", " | ")))
	print("[atari] %s: core %s" % [_sysid, _sys.resolve_core_name()])
	await call("_leg_" + _leg)
	if _sys.is_powered_on:
		_sys.power_off()
	await _wait(1.0)
	_finish()


func _leg_xlempty() -> void:
	if not await _power_on(6.0):
		return
	var blank := _shot("on")
	for c in "print 1":
		await _key(c.unicode_at(0))
	await _key(43)
	await _key("1".unicode_at(0))
	await _key(13)
	await _wait(0.8)
	_ok(_diff(blank, _shot("typed")) > 0.0005, "PRINT 1+1 typed on its own keys reached the core")


func _cartridge() -> void:
	var cart := await _spawn_piece(_media.path_join("test.car"))
	_sys.restore_media_in_slot(cart) if _sys.has_method("restore_media_in_slot") else (_sys.get_node("CartridgeSlot") as XRToolsSnapZone).pick_up_object(cart)
	await _wait(0.8)


func _leg_xlcart() -> void:
	var sticks := [await _pad("atari_2600_cx40", 0), await _pad("atari_2600_cx40", 1)]
	await _cartridge()
	if not await _power_on(5.0):
		return
	var before := _shot("on")
	_ok(_diff(before, await _held([283], "option")) > 0.0001, "OPTION reads at the core")
	_ok(_diff(before, await _held([284], "select")) > 0.0001, "SELECT")
	_ok(_diff(before, await _held([285], "start")) > 0.0001, "START")
	await _key("a".unicode_at(0))
	await _wait(0.3)
	var typed := _shot("a")
	_ok(_diff(before, typed) > 0.0001, "a key")
	await _key(287)
	await _wait(0.3)
	_ok(_diff(typed, _shot("help")) > 0.0001, "HELP")
	for i in 2:
		var rest := _shot("rest")
		(sticks[i] as AnimatedController).set_external_buttons(&"probe", JOY_LEFT | JOY_B)
		await _wait(0.3)
		_ok(_diff(rest, _shot("stick%d_left_fire" % (i + 1))) > 0.0001, "the CX40 in port %d, left and fire" % (i + 1))
		(sticks[i] as AnimatedController).set_external_buttons(&"probe", 0)
		await _wait(0.3)
	await _key(286)
	await _wait(3.0)
	_shot("after_reset_key")


func _leg_xlpaddles() -> void:
	var paddles := await _pad("atari_2600_cx30", 0) as Atari2600CX30
	await _cartridge()
	if not await _power_on(5.0):
		return
	var rest := _shot("on")
	await _turn(paddles, 32767, 0, 0.6)
	var knob := paddles.knob_angle
	var right := _shot("right")
	_ok(_diff(rest, right) > 0.0001 and knob > 0.1, "turned right, the pot follows (knob %.0f degrees)" % rad_to_deg(knob))
	await _turn(paddles, -32767, JOY_B, 1.0)
	_shot("left_fire")
	print("[atari] knob now %.0f degrees" % rad_to_deg(paddles.knob_angle))
	await _turn(paddles.get_partner() as Atari2600CX30, 32767, JOY_B, 0.4)
	_shot("partner")


## What a held paddle sends each frame with its hand's stick over and `btn` down, for `secs`; the
## button stays down. Its own frames stop meanwhile: nobody holds it, so they say the stick is at rest.
func _turn(paddle: Atari2600CX30, stick: int, btn: int, secs: float) -> void:
	paddle.set_process(false)
	var until := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < until:
		paddle._send_joypad(btn, stick, 0, 0, 0)
		await get_tree().process_frame
	paddle._send_joypad(btn, 0, 0, 0, 0)
	await _frames(3)


func _leg_xldisk() -> void:
	var chain := await _sio_chain()
	await _insert(chain[0], "disk1.atr")
	if not await _power_on(6.0):
		return
	var one := _shot("disk1")
	await _insert(chain[0], "disk2.atr")
	_ok(_disk_info.size() == 4 and int(_disk_info[1]) >= 1 and not bool(_disk_info[3]), "the core holds it (%s)" % str(_disk_info))
	_sys.power_off()
	await _wait(1.5)
	if not await _power_on(6.0):
		return
	_ok(_diff(one, _shot("disk2")) > 0.0005, "off and on again, it starts the other disk")


func _leg_xltape() -> void:
	var chain := await _sio_chain()
	await _insert(chain[1], "tape.cas")
	if not await _power_on(45.0):
		return
	_shot("tape")


func _leg_xllive() -> void:
	var chain := await _sio_chain()
	if not await _power_on(5.0):
		return
	var basic := _shot("basic")
	await _insert(chain[0], "disk1.atr")
	_ok(_disk_info.size() == 4 and int(_disk_info[1]) >= 1 and not bool(_disk_info[3]), "the core holds the disk (%s)" % str(_disk_info))
	await _insert(chain[0], "disk2.atr")
	_ok(_disk_info.size() == 4 and int(_disk_info[1]) == 1 and not bool(_disk_info[3]), "and another in its place (%s)" % str(_disk_info))
	await _cold_start()
	await _wait(6.0)
	_ok(_diff(basic, _shot("disk2")) > 0.0005, "the OS starts it")


func _leg_xllivetape() -> void:
	var chain := await _sio_chain()
	if not await _power_on(5.0):
		return
	await _insert(chain[0], "disk1.atr")
	await _insert(chain[1], "tape.cas")
	_ok(_disk_info.size() == 4 and int(_disk_info[1]) == 1 and not bool(_disk_info[3]), "the cassette is in the core's drive (%s)" % str(_disk_info))
	await _cold_start()
	await _wait(45.0)
	_shot("tape")


## X=USR(58487): the OS's cold start, from BASIC on the computer's own keys. The core runs on, so
## what starts is what is in its drive now (its own reset opens the file it was started with).
func _cold_start() -> void:
	for c in "x=usr":
		await _key(c.unicode_at(0))
	await _shifted("9")
	for c in "58487":
		await _key(c.unicode_at(0))
	await _shifted("0")
	_shot("typed")
	await _key(13)


func _shifted(key: String) -> void:
	_sys._core_key(303, true)
	await _wait(0.1)
	await _key(key.unicode_at(0))
	_sys._core_key(303, false)
	await _wait(0.1)


func _leg_st() -> void:
	_sys.build_lead_sockets()
	var drive := await _unit("atari_sf354", Vector3(-0.5, 0.05, 0.0), _sys.lead_socket("atari_st_floppy"))
	var mouse := await _pad("atari_st_mouse", 0) as RetroMouse
	var stick := await _pad("atari_2600_cx40", 1) as AnimatedController
	if not await _power_on(5.0):
		return
	var on := _shot("on")
	await _insert(drive, "st1.st")
	await _wait(3.0)
	var one := _shot("disk1")
	_ok(_diff(on, one) > 0.0005, "a disk put in while it runs is read (%s)" % str(_disk_info))
	await _insert(drive, "st2.st")
	await _wait(3.0)
	var two := _shot("disk2")
	_ok(_diff(one, two) > 0.0005, "and another after it")
	await _key("a".unicode_at(0))
	await _wait(0.5)
	var key := _shot("a")
	_ok(_diff(two, key) > 0.0001, "A on its own keys")
	stick.set_external_buttons(&"probe", JOY_UP)
	await _wait(0.4)
	stick.set_external_buttons(&"probe", 0)
	await _wait(0.4)
	var joy := _shot("stick1_up")
	_ok(_diff(key, joy) > 0.0001, "the stick in port 1")
	_lib.SetMouseState(int(mouse.call("_report_port")), 12, 0, 1)
	await _wait(0.4)
	_lib.SetMouseState(int(mouse.call("_report_port")), 0, 0, 0)
	await _wait(0.4)
	_ok(_diff(joy, _shot("mouse_right_click")) > 0.0001, "the mouse")


func _leg_ststick0() -> void:
	var stick := await _pad("atari_2600_cx40", 0) as AnimatedController
	if not await _power_on(5.0):
		return
	# Port 0 is the mouse's until a program asks for its stick, which J asks the test program for.
	await _key(106)
	await _wait(0.5)
	var on := _shot("on")
	stick.set_external_buttons(&"probe", JOY_UP)
	await _wait(0.4)
	stick.set_external_buttons(&"probe", 0)
	await _wait(0.4)
	_ok(_diff(on, _shot("stick0_up")) > 0.0001, "the stick in port 0")


func _leg_stmono() -> void:
	var tv := await _spawn_token("tv:atari_sm124", func(n: Node) -> bool: return n is RetroTV) as RetroTV
	(tv as RigidBody3D).freeze = true
	tv.global_position = Vector3(0.0, 0.0, -0.6)
	var lead := await _spawn_token("atari_st_monitor_cable", func(n: Node) -> bool: return n.get_node_or_null("PlugB0") != null)
	await _frames(20)
	for port in _sys.find_children("*", "RcaPort", true, false):
		(port as RcaPort).pick_up_object(lead.get_node("PlugA0"))
	(tv.get_node("AtariStIn") as RcaPort).pick_up_object(lead.get_node("PlugB0"))
	await _wait(0.6)
	_eq_mono()
	if not await _power_on(5.0):
		return
	var img := _shot("on")
	_ok(img != null and img.get_height() >= 400, "the picture is the high resolution's")


func _eq_mono() -> void:
	_ok(_sys.atari_st_monitor() == "mono", "the SM124 makes it monochrome")


func _finish() -> void:
	print("[atari] %s (%d failed)" % ["ALL CHECKS PASSED" if _failures.is_empty() else "FAILURES", _failures.size()])
	for f in _failures:
		print("[atari]   failed: %s" % f)
	get_tree().quit(0 if _failures.is_empty() else 1)
