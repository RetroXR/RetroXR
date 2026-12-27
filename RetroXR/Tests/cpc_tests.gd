## The Amstrad CPC 464 in primitives (amstrad_cpc464_primitive) and what goes with it.
##
##     "$godot" --headless --path RetroXR res://Tests/cpc_tests.tscn
##
## machine/   CpcMachine: what the core starts as and turns into, with what content, for every mix
##            of interface, disc and tape; the blank disc.
## options/   what the core is told, and nothing of it for another core.
## live/      media changed while it runs: what the core is told, through a stand-in for it.
## system/    its keys, its cassette deck, its loudspeaker.
## units/     the DDI-1: the interface on FLOPPY DISC, the drive on its ribbon, 3-inch discs.
## ports/     one JOYSTICK socket, and the second player's in the first joystick's base.
## monitor/   its picture and its 5 V, both by the monitor's lead; the GT65 is green.
## save/      a saved room with all of it.
##
## Exits 0 when everything passes, 1 otherwise.
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 68
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const CPC := "amstradcpc"
const EXPANSION_SCENE := preload("res://Scenes/Objects/expansion.tscn")
const JY2 := preload("res://Scenes/Objects/controllers/amstrad/amsoft_jy2.tscn")
const LEAD := preload("res://Scenes/Objects/cables/amstrad_monitor_cable.tscn")
const TV := preload("res://Scenes/Objects/tv.tscn")
const OUTLET := preload("res://Scenes/Objects/room/wall_outlet.tscn")
const ROOM := "__cpc_tests"
const BLANK := "/t/no_disc_in_drive_cpc.dsk"

## The keys whose code to the core is not their own place's on a PC's keyboard.
const ODD_KEYS := {"Copy": 308, "Clr": 127, "Del": 8, "LBracket": 93, "RBracket": 92, "Backslash": 96, "Pound": 61, "Minus": 45,
	"At": 91, "Semicolon": 39, "Colon": 59, "Slash": 47, "Comma": 44, "Period": 46, "Tab": 9, "Esc": 27, "Enter": 13, "PadEnter": 271,
	"PadDot": 266, "LShift": 304, "RShift": 304, "Ctrl": 306, "CapsLock": 301, "Space": 32, "Up": 273, "Down": 274, "Right": 275, "Left": 276}

var _spawned: Array = []


func _ready() -> void:
	suite_tag = "cpc"
	get_tree().create_timer(240.0).timeout.connect(func() -> void:
		print("[cpc] FAIL  timed out")
		get_tree().quit(1))
	_machine()
	_options()
	await _live()
	await _system()
	await _units()
	await _ports()
	await _monitor()
	await _saved_room()
	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


# ── machine/ ──────────────────────────────────────────────────────────────────

func _plan(facts: Dictionary) -> Dictionary:
	var all := {"blank": BLANK}
	all.merge(facts)
	return CpcMachine.plan(all)


func _machine() -> void:
	var pick := func(facts: Dictionary) -> Array:
		var p := _plan(facts)
		return [p["start_model"], p["model"], p["content"], p["disc"], p["tape"], p["drive"], p["autorun"], p["notices"].size()]
	_eq(pick.call({}), ["464", "464", "", "", "", false, true, 0], "machine/bare: a 464 with nothing in it")
	_eq(pick.call({"tape": "/r/a.cdt"}), ["464", "464", "/r/a.cdt", "", "/r/a.cdt", false, true, 0], "machine/a tape is the content")
	_eq(pick.call({"interface": true, "disc": "/r/a.dsk"}), ["6128", "464", "/r/a.dsk", "/r/a.dsk", "", true, true, 0],
		"machine/a disc starts a 6128, which is then made a 464: the only way the core gives a 464 its AMSDOS")
	_eq(pick.call({"interface": true}), ["6128", "464", BLANK, "", "", true, false, 0], "machine/with the drive empty, from a blank disc, and nothing is typed for it")
	_eq(pick.call({"interface": true, "tape": "/r/a.cdt"}), ["6128", "464", BLANK, "", "/r/a.cdt", true, false, 0], "machine/a tape with the drive empty is still loaded")
	_eq(pick.call({"interface": true, "disc": "/r/a.dsk", "tape": "/r/a.cdt"}), ["6128", "464", "/r/a.dsk", "/r/a.dsk", "", true, true, 1],
		"machine/a disc goes before a tape, and that is said")
	_eq(pick.call({"disc": "/r/a.dsk"}), ["464", "464", "", "", "", false, true, 0], "machine/a disc with no interface is not read")
	_eq(pick.call({"interface": true, "drive_dark": true})[7], 1, "machine/a drive with no power is said")
	_eq([pick.call({"other": "/r/a.sna"}).slice(0, 3), pick.call({"other": "/r/a.cpr"}).slice(0, 3)],
		[["464", "464", "/r/a.sna"], ["6128+", "6128+", "/r/a.cpr"]], "machine/a snapshot as it is; a cartridge on the machine that takes one")
	var used := []
	for i in ["", "/r/a.dsk"]:
		for t in ["", "/r/a.cdt"]:
			for on in [false, true]:
				var p := _plan({"interface": on, "disc": i, "tape": t})
				used.append_array([p["start_model"], p["model"]])
	_ok(not used.has("464DDI"), "machine/never 464DDI, which the core offers and turns into a 6128")
	var image := CpcMachine.blank_disc()
	_eq([image.size(), image.slice(0, 8).get_string_from_ascii(), image.slice(256, 266).get_string_from_ascii(), image[256 + 26], image[512], image[image.size() - 1]],
		[256 + 40 * 4864, "MV - CPC", "Track-Info", 0xC1, 0xE5, 0xE5], "machine/the blank disc: 40 tracks of 9 sectors from &C1, all &E5")
	_ok(BiosBoot.is_empty_media(CpcMachine.blank_path()) and BiosBoot.boots_with_no_content("cap32", CPC), "machine/the blank is known for no game; the core starts with nothing")


# ── options/ ──────────────────────────────────────────────────────────────────

func _options() -> void:
	var disc := _plan({"interface": true, "disc": "/r/a.dsk"})
	var opts := func(planned: Dictionary, running: bool, green: bool) -> Dictionary:
		return ForcedCoreOptions.cap32_machine("cap32", CPC, planned, running, green)
	_eq([opts.call(disc, false, false).get("cap32_model"), opts.call(disc, true, false).get("cap32_model")], ["6128", "464"], "options/a 6128 at the start, a 464 once it runs")
	_eq([opts.call(disc, false, false).get("cap32_scr_tube"), opts.call(disc, false, true).get("cap32_scr_tube")], ["color", "green"], "options/green on the GT65")
	_eq([opts.call(disc, false, false).get("cap32_retrojoy0"), opts.call(disc, false, false).get("cap32_retrojoy1")], ["joystick_port1", "joystick_port2"],
		"options/a joystick port each")
	_eq([ForcedCoreOptions.cap32_machine("crocods", CPC, disc, false, false), ForcedCoreOptions.cap32_machine("cap32", "msx", disc, false, false)], [{}, {}],
		"options/another core and another machine are left alone")
	var exts := RomCompat.extensions_for_core("cap32")
	_ok(exts.is_empty() or (exts.has("dsk") and exts.has("cdt") and not exts.has("zip") and not exts.has("voc")), "options/an archive is unpacked, not handed over", str(exts))


# ── live/ ─────────────────────────────────────────────────────────────────────

func _spawn(model_id := "") -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = CPC
	sys.model_id = model_id
	sys.core_name = CpcMachine.CORE
	sys.freeze = true
	add_child(sys)
	_spawned.append(sys)
	await _wait(30)
	return sys


## The launch as a start with `facts` leaves it, with the core up.
func _run(sys: RetroSystem, facts: Dictionary, calls: Array) -> void:
	var launch := sys.expansion_launch()
	launch.set("_cpc_running", _plan(facts))
	launch.set("_cpc_in", {CpcMachine.DRIVE: str(facts.get("disc", "")), CpcMachine.RECORDER: ""})
	(launch.get("_cpc_images") as Dictionary).clear()
	launch.set("_cpc_passed_over", str(facts.get("tape", "")) if str(facts.get("disc", "")) != "" else "")
	launch.cpc_settled = true
	sys.disc_tray().disc_ejected = false
	calls.clear()


func _live() -> void:
	var sys := await _spawn()
	var calls: Array = []
	sys.disc_tray().disk_call_sink = func(method: String, args: Array) -> void: calls.append([method] + args)
	sys.is_powered_on = true
	var able := RetroSystem.can_attach_unit_images()
	var told := func(expected: Array) -> Array: return expected if able else []
	var launch := sys.expansion_launch()

	_run(sys, {}, calls)
	sys.rom_path = "/r/one.cdt"
	launch.sync_cpc()
	_eq(calls, told.call([["AttachUnitImage", CpcMachine.RECORDER, "/r/one.cdt"]]), "live/a tape put in goes into the recorder")
	calls.clear()
	launch.sync_cpc()
	_eq(calls, [], "live/and only once")
	sys.disc_tray().media_left_running()
	_eq([calls, sys.rom_path], [told.call([["AttachUnitImage", CpcMachine.RECORDER, ""]]), ""], "live/taken out, the recorder is empty, and the next start does not read it")

	_run(sys, {"interface": true, "disc": "/r/a.dsk", "tape": "/r/one.cdt"}, calls)
	sys.rom_path = "/r/one.cdt"
	launch.sync_cpc()
	_ok(not calls.any(func(c: Array) -> bool: return c[1] == CpcMachine.RECORDER), "live/a tape passed over for the disc is not taken for one put in", str(calls))
	calls.clear()
	sys.rom_path = ""
	launch.sync_cpc()
	sys.rom_path = "/r/one.cdt"
	launch.sync_cpc()
	_eq(calls, told.call([["AttachUnitImage", CpcMachine.RECORDER, "/r/one.cdt"]]), "live/taken out and put back, it is")

	_run(sys, {}, calls)
	for i in 24:
		sys.rom_path = "/r/%d.cdt" % i
		launch.sync_cpc()
	_eq(calls.size(), CpcMachine.MAX_IMAGES if able else 0, "live/the core's list, which it lets run over, is never filled")
	sys.is_powered_on = false
	sys.disc_tray().disk_call_sink = Callable()
	await _clear()


func _clear() -> void:
	for n: Variant in _spawned:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_spawned.clear()
	await _wait(20)


## `n` in the room at `at`, held still.
func _put(n: Node3D, at: Vector3) -> Node3D:
	n.position = at
	if n is RigidBody3D:
		(n as RigidBody3D).freeze = true
	add_child(n)
	n.add_to_group("spawned")
	_spawned.append(n)
	await _wait(25)
	return n


func _cpc() -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = CPC
	sys.core_name = CpcMachine.CORE
	sys.core_start_stand_in = func() -> void: pass
	return await _put(sys, Vector3(0, 1, 0)) as RetroSystem


func _unit(id: String, at: Vector3) -> RetroExpansion:
	var unit := EXPANSION_SCENE.instantiate() as RetroExpansion
	unit.expansion_id = id
	return await _put(unit, at) as RetroExpansion


func _game(file: String, sysid := CPC) -> RetroCartridge:
	var game := CART_SCENE.instantiate() as RetroCartridge
	game.systemid = sysid
	game.rom_path = "/roms/%s/%s" % [sysid, file]
	game.game_label = file.get_basename()
	return await _put(game, Vector3(1.0 + 0.3 * _spawned.size(), 3, 0)) as RetroCartridge


func _takes(zone: XRToolsSnapZone, obj: Node3D) -> bool:
	return (zone.snap_require.is_empty() or obj.is_in_group(zone.snap_require)) and (not zone.snap_filter.is_valid() or bool(zone.snap_filter.call(obj)))


func _poke(button: Node, down: bool) -> void:
	var at := (button as Node3D).global_position
	button.call("pointer_event", XRToolsPointerEvent.new(
		XRToolsPointerEvent.Type.PRESSED if down else XRToolsPointerEvent.Type.RELEASED, button as Node3D, button as Node3D, at, at))


# ── system/ ───────────────────────────────────────────────────────────────────

func _system() -> void:
	var sys := await _cpc()
	var model := sys.get_model() as RetroSystemModelAmstradCpc464
	_ok(model != null, "system/a CPC wears the 464's case", str(sys.get_model()))
	if model == null:
		return
	var sent: Array = []
	sys.core_key_sink = func(code: int, down: bool) -> void: sent.append([code, down])
	sys.is_powered_on = true
	var want := ODD_KEYS.duplicate()
	for i in 10:
		want["Pad%d" % i] = 256 + i
		want[str(i)] = 48 + i
	for i in 26:
		want[char(65 + i)] = 97 + i
	var keys := {}
	for button: Node in model.key_buttons():
		keys[str(button.name).trim_prefix("KeyButton_")] = button
	var wrong: Array = []
	for key: String in want:
		sent.clear()
		if keys.has(key):
			_poke(keys[key], true)
			await _secs(0.08)
			_poke(keys[key], false)
			await _secs(0.1)
		if sent != [[want[key], true], [want[key], false]]:
			wrong.append([key, sent.duplicate()])
	_ok(keys.size() == 74 and want.size() == 74 and wrong.is_empty(), "system/each of its 74 keys is the CPC's", str(wrong))
	sent.clear()
	_poke(keys["LShift"], true)
	_poke(keys["RShift"], true)
	await _secs(0.2)
	_poke(keys["LShift"], false)
	await _secs(0.2)
	_eq(sent, [[304, true]], "system/of both SHIFTs, one let go: the other is still down")
	_poke(keys["RShift"], false)
	await _secs(0.2)
	sent.clear()
	# F9, F10, HOME, END, PAGE UP, PAGE DOWN and INSERT open menus of the core's own.
	for code: int in [277, 278, 279, 280, 281, 292, 293]:
		sys.call("_core_key", code, true)
		sys.call("_core_key", code, false)
	_eq(sent, [], "system/no key opens the core's own menus")
	sys.call("_core_key", 290, true)
	sys.call("_core_key", 290, false)
	_eq(sent, [[265, true], [265, false]], "system/a real keyboard's F9 is the CPC's f9")
	sys.is_powered_on = false

	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	_ok(not model.is_lid_open() and not slot.enabled, "system/its deck is shut, and takes nothing")
	_poke(sys.get_node("EjectButton"), true)
	_poke(sys.get_node("EjectButton"), false)
	await _secs(1.2)
	_ok(model.is_lid_open() and slot.enabled and absf(model.get_lid_angle_deg() - 80.0) < 1.0, "system/STOP/EJECT opens it", str(model.get_lid_angle_deg()))
	var tape := await _game("T.cdt")
	var disc := await _game("D.dsk")
	_eq([sys.accepts_media(tape), sys.accepts_media(disc)], [true, false], "system/it takes a cassette, not a disc")
	slot.pick_up_object(tape)
	await _secs(0.8)
	model.shut_lid()
	await _wait(5)
	_ok(slot.picked_up_object == tape and not tape.enabled, "system/shut over a cassette, it keeps it")
	_eq(sys.expansion_launch().cpc_facts().get("tape"), tape.rom_path, "system/which is the machine's")
	sys.is_powered_on = true
	model.on_power_on()
	await _secs(0.4)
	_ok(model.is_play_down(), "system/PLAY goes down with a cassette in and the machine on")
	_poke(sys.get_node("EjectButton"), true)
	_poke(sys.get_node("EjectButton"), false)
	await _secs(1.0)
	_ok(not model.is_play_down() and model.is_lid_open() and sys.is_powered_on, "system/STOP/EJECT lets it up and opens, with the machine left on")
	sys.is_powered_on = false
	model.volume_knob().set_value(0.3)
	await _wait(2)
	_ok(absf(float(sys.get("_audio").get("_last_volume")) - 0.3) < 0.001, "system/VOLUME is the loudspeaker's own")
	await _clear()


# ── units/ ────────────────────────────────────────────────────────────────────

func _edge(sys: RetroSystem) -> XRToolsSnapZone:
	return sys.find_child("CpcFloppyEdgeSocket", true, false) as XRToolsSnapZone


func _units() -> void:
	_eq(Array(ExpansionCatalog.ids_for_host(CPC)), ["amstrad_ddi1_interface", "amstrad_ddi1"], "units/its two")
	var sys := await _cpc()
	var interface := await _unit("amstrad_ddi1_interface", Vector3(0, 1, -0.6))
	var drive := await _unit("amstrad_ddi1", Vector3(0.45, 1, -0.2))
	var zone := _edge(sys)
	_ok(zone != null and _takes(zone, interface) and not _takes(zone, drive), "units/FLOPPY DISC takes the interface, not the drive")
	var port := drive.find_children("*", "UnitLeadPort", true, false)[0] as UnitLeadPort
	var plug: RigidBody3D = interface.get_lead().plug
	port.pick_up_object(plug)
	await _secs(0.4)
	_ok(interface.get_host() == null and drive.get_host() == null, "units/the drive on the interface on nothing is nobody's")
	zone.pick_up_object(interface)
	await _secs(0.5)
	_ok(interface.get_host() == sys and drive.get_host() == sys, "units/the interface on brings the drive with it", str(sys.expansion_ids()))
	var foot := (interface.find_child("EdgeAnchor", true, false) as Node3D).global_position
	_ok(foot.distance_to((sys.find_child("FloppyAnchor", true, false) as Node3D).global_position) < 0.0006, "units/and sits on the board's edge")
	var facts := func() -> Dictionary: return sys.expansion_launch().cpc_facts()
	_eq([facts.call().get("interface"), facts.call().get("disc", "")], [true, ""], "units/the machine has a drive, empty")
	var bay := drive.get_node("MediaBay") as XRToolsSnapZone
	var disc := await _game("A.dsk")
	_eq([_takes(bay, disc), _takes(bay, await _game("A.dsk", "msx")), _takes(bay, await _game("T.cdt")), _takes(bay, await _game("C.cpr"))],
		[true, false, false, false], "units/it takes a 3-inch disc: not a 3.5-inch one, a cassette or a cartridge")
	bay.pick_up_object(disc)
	await _secs(1.0)
	_eq(facts.call().get("disc"), disc.rom_path, "units/a disc in it is the machine's")
	_ok(disc.global_basis.z.dot(Vector3.UP) > 0.999, "units/label up")
	drive.call("_on_open_pressed")
	await _secs(1.0)
	_eq(facts.call().get("disc", ""), "", "units/its button puts it out")
	port.drop_object()
	await _secs(0.4)
	_ok(drive.get_host() == null and interface.get_host() == sys, "units/the ribbon pulled: the drive leaves")
	plug.global_position += Vector3(0, 0.3, 0)
	port.pick_up_object(plug)
	await _secs(0.4)
	zone.drop_object()
	await _secs(0.4)
	_ok(interface.get_host() == null and drive.get_host() == null, "units/the interface pulled: both do")
	await _clear()


# ── ports/ ────────────────────────────────────────────────────────────────────

func _ports() -> void:
	var sys := await _cpc()
	var one := await _put(JY2.instantiate() as Node3D, Vector3(0.4, 1, 0.4)) as AmsoftJy2
	var two := await _put(JY2.instantiate() as Node3D, Vector3(0.7, 1, 0.4)) as AmsoftJy2
	var ports := sys.controller_ports()
	_eq([sys.get_model().get_controller_port_count(), Connectors.of(one)], [1, "de9_controller"], "ports/one JOYSTICK socket")
	var base := one.find_child("SecondJoystickPort", true, false) as XRToolsSnapZone
	_ok(_takes(base, two.get_plug()) and not _takes(base, one.get_plug()), "ports/the socket in its base takes another's plug, not its own")
	base.pick_up_object(two.get_plug())
	await _secs(0.3)
	_ok(ports.controllers[1] == null, "ports/in a joystick that is in nothing, the second is nobody's")
	sys.restore_controller_plug(0, one.get_plug())
	await _secs(0.4)
	_ok(ports.controllers[0] == one and ports.controllers[1] == two and two.get_port_index() == 1, "ports/that one plugged in: they are players 1 and 2")
	one._send_joypad((1 << 16) - 1, 9000, 0, 0, 0)
	_eq(int(one.last_sent["btn"]), AmsoftJy2.DPAD | (1 << ControllerBindings.JOYPAD_A) | (1 << ControllerBindings.JOYPAD_B), "ports/every button at once: the stick and two fires, no more")
	(ports.zones[0] as XRToolsSnapZone).drop_object()
	await _secs(0.4)
	_ok(ports.controllers[0] == null and ports.controllers[1] == null, "ports/the first pulled, both are gone")
	await _clear()


# ── monitor/ ──────────────────────────────────────────────────────────────────

func _screen(kind: String, at: Vector3) -> RetroTV:
	var tv := TV.instantiate() as RetroTV
	tv.tv_model = kind
	return await _put(tv, at) as RetroTV


func _wire(lead: Node3D, sys: RetroSystem, tv: RetroTV) -> void:
	CompositeCable.port_named(tv, "AmstradIn").pick_up_object(lead.get_node("PlugB0"))
	CompositeCable.port_named(tv, "PowerOutlet").pick_up_object(lead.get_node("PlugB1"))
	(sys.get_node("AvMultiOut") as XRToolsSnapZone).pick_up_object(lead.get_node("PlugA0"))
	(PowerInput.of(sys).inlets()[0] as XRToolsSnapZone).pick_up_object(lead.get_node("PlugA1"))
	await _secs(0.8)


func _monitor() -> void:
	var simulated := AppPrefs.power_simulation
	var region := AppPrefs.mains_region
	AppPrefs.power_simulation = true
	AppPrefs.mains_region = MainsRegions.DEFAULT
	var plate := await _put(OUTLET.instantiate() as Node3D, Vector3(0, 1, -1.4))
	var sys := await _cpc()
	var tv := await _screen("amstrad_ctm644", Vector3(0, 1.17, -0.6))
	var lead := await _put(LEAD.instantiate() as Node3D, Vector3(0.4, 1.2, -0.3))
	_eq([Array(tv.available_sources()), tv.current_source], [[RetroTV.Source.AMSTRAD_CPC], RetroTV.Source.AMSTRAD_CPC], "monitor/its one input is the CPC's")
	var video := CompositeCable.port_named(tv, "AmstradIn") as XRToolsSnapZone
	var volts := CompositeCable.port_named(tv, "PowerOutlet") as XRToolsSnapZone
	_ok(_takes(video, lead.get_node("PlugB0")) and not _takes(video, lead.get_node("PlugB1"))
		and _takes(volts, lead.get_node("PlugB1")) and not _takes(volts, lead.get_node("PlugB0")), "monitor/each of the lead's plugs fits its own socket alone")
	_ok(not PowerInput.of(sys).is_live(), "monitor/with no lead the machine has no 5 V", PowerInput.of(sys).describe())
	await _wire(lead, sys, tv)
	(tv.power_input().captive as CaptiveMainsCord).set_hidden(false)
	(plate.find_children("*", "PowerPort", true, false)[0] as XRToolsSnapZone).pick_up_object(tv.power_input().captive.get("wall_plug"))
	tv.set_power(false)
	await _secs(0.4)
	var power := sys.get_model().latching_power_switch()
	power.set_value(1.0)
	await _secs(0.3)
	_ok(not sys.is_powered_on and power.value > 0.5, "monitor/with the monitor off, POWER does nothing, and stays at ON")
	tv.set_power(true)
	await _secs(0.6)
	_ok(sys.is_powered_on, "monitor/the monitor switched on, the machine comes on with it")
	_ok(sys.sends_video_to(tv), "monitor/and its picture is on it")
	tv.set_power(false)
	await _secs(0.5)
	_ok(not sys.is_powered_on, "monitor/the monitor switched off takes it down")
	power.set_value(0.0)
	_eq(sys.cpc_monitor_green(), false, "monitor/the CTM644 is a color one")
	var green := await _screen("amstrad_gt65", Vector3(1.2, 1.17, -0.6))
	for plug: String in ["B0", "B1"]:
		((lead.get_node("Plug" + plug) as RcaPlug).seated_port() as XRToolsSnapZone).drop_object()
	await _wait(5)
	CompositeCable.port_named(green, "AmstradIn").pick_up_object(lead.get_node("PlugB0"))
	await _secs(0.6)
	_eq(sys.cpc_monitor_green(), true, "monitor/the GT65 a green one")
	await _clear()
	AppPrefs.power_simulation = simulated
	AppPrefs.mains_region = region


# ── save/ ─────────────────────────────────────────────────────────────────────

func _saved_room() -> void:
	var ground := StaticBody3D.new()
	var slab := CollisionShape3D.new()
	slab.shape = BoxShape3D.new()
	(slab.shape as BoxShape3D).size = Vector3(20, 0.2, 20)
	ground.add_child(slab)
	ground.position = Vector3(0, 0.8, 0)
	add_child(ground)
	var sys := await _cpc()
	var interface := await _unit("amstrad_ddi1_interface", Vector3(0, 1, -0.6))
	var drive := await _unit("amstrad_ddi1", Vector3(0.45, 1, -0.2))
	(drive.find_children("*", "UnitLeadPort", true, false)[0] as UnitLeadPort).pick_up_object(interface.get_lead().plug)
	_edge(sys).pick_up_object(interface)
	await _secs(0.4)
	(drive.get_node("MediaBay") as XRToolsSnapZone).pick_up_object(await _game("B.dsk"))
	var model := sys.get_model() as RetroSystemModelAmstradCpc464
	model.set_lid_angle_deg(80.0)
	await _wait(5)
	(sys.get_node("CartridgeSlot") as XRToolsSnapZone).pick_up_object(await _game("T.cdt"))
	await _secs(0.6)
	model.shut_lid()
	var one := await _put(JY2.instantiate() as Node3D, Vector3(0.4, 1, 0.4)) as AmsoftJy2
	var two := await _put(JY2.instantiate() as Node3D, Vector3(0.7, 1, 0.4)) as AmsoftJy2
	(one.find_child("SecondJoystickPort", true, false) as XRToolsSnapZone).pick_up_object(two.get_plug())
	sys.restore_controller_plug(0, one.get_plug())
	var tv := await _screen("amstrad_gt65", Vector3(0, 1.17, -0.8))
	var lead := await _put(LEAD.instantiate() as Node3D, Vector3(0.4, 1.2, -0.3))
	await _wire(lead, sys, tv)
	var saves := ScenePersistence.new(ROOM)
	saves.save_slot(self, "a")
	ScenePersistence.flush_pending_writes()
	await _wait(10)
	await _clear()
	saves.load_slot_async(self, "a")
	await _secs(8.0)
	var back: RetroSystem = null
	var screen: RetroTV = null
	for n: Node in get_tree().get_nodes_in_group("spawned"):
		_spawned.append(n)
		if n is RetroSystem:
			back = n
		elif n is RetroTV:
			screen = n
	_ok(back != null and back.get_model() is RetroSystemModelAmstradCpc464 and screen != null, "save/the computer and its monitor come back")
	if back != null and screen != null:
		var facts := back.expansion_launch().cpc_facts()
		_eq([facts.get("interface"), facts.get("disc"), facts.get("tape")], [true, "/roms/amstradcpc/B.dsk", "/roms/amstradcpc/T.cdt"], "save/the drive with its disc, and the cassette")
		var players: Array = back.controller_ports().controllers
		_ok(players[0] is AmsoftJy2 and players[1] is AmsoftJy2 and (players[0] as AmsoftJy2).second_joystick() == players[1], "save/one joystick in the other")
		_ok(back.sends_video_to(screen) and back.cpc_monitor_green(), "save/on the monitor's lead")
		_ok(not (back.get_model() as RetroSystemModelAmstradCpc464).is_lid_open(), "save/its lid shut")
	saves.delete_slot("a")
	await _clear()
	ground.queue_free()
