## The Sharp X68000 EXPERT in primitives (sharp_x68000_primitive) and what goes with it.
##
##     "$godot" --headless --path RetroXR res://Tests/x68000_tests.tscn
##
## registry/  its one body, its core, its BIOS, its card.
## drives/    two 5.25-inch drives read at once: what the core is told of each, through a stand-in for it.
## keys/      the keyboard on its lead: 113 keys, the chords for those px68k has no key for, the lamps.
## ports/     the mouse in MOUSE beside a joystick in JOY STICK 1.
## monitor/   the CZ-600DE on its lead; its door and its bars.
## save/      a saved room with all of it.
##
## Exits 0 when everything passes, 1 otherwise.
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 52
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const EXPANSION_SCENE := preload("res://Scenes/Objects/expansion.tscn")
const MOUSE := preload("res://Scenes/Objects/peripherals/x68000_mouse.tscn")
const CX40 := preload("res://Scenes/Objects/controllers/atari/atari_2600_cx40.tscn")
const LEAD := preload("res://Scenes/Objects/cables/x68000_monitor_cable.tscn")
const SCART := preload("res://Scenes/Objects/cables/x68000_scart_cable.tscn")
const TV := preload("res://Scenes/Objects/tv.tscn")
const X68 := "x68000"
const MODEL := "sharp_x68000_primitive"
const ROOM := "__x68000_tests"

var _spawned: Array = []


func _ready() -> void:
	suite_tag = "x68000"
	get_tree().create_timer(240.0).timeout.connect(func() -> void:
		print("[x68000] FAIL  timed out")
		get_tree().quit(1))
	_registry()
	await _drives()
	await _keys()
	await _reach()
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


func _computer() -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = X68
	sys.core_name = SecondDrive.CORE
	sys.core_start_stand_in = func() -> void: pass
	return await _put(sys, Vector3(0, 1, 0)) as RetroSystem


func _keyboard() -> RetroExpansion:
	var unit := EXPANSION_SCENE.instantiate() as RetroExpansion
	unit.expansion_id = "x68000_keyboard"
	return await _put(unit, Vector3(0, 1, 0.5)) as RetroExpansion


func _disk(file: String) -> RetroCartridge:
	var disk := CART_SCENE.instantiate() as RetroCartridge
	disk.systemid = X68
	disk.rom_path = "/roms/x68000/%s" % file
	disk.game_label = file.get_basename()
	return await _put(disk, Vector3(1.0 + 0.3 * _spawned.size(), 3, 0)) as RetroCartridge


func _takes(zone: XRToolsSnapZone, obj: Node3D) -> bool:
	return (zone.snap_require.is_empty() or obj.is_in_group(zone.snap_require)) and (not zone.snap_filter.is_valid() or bool(zone.snap_filter.call(obj)))


func _poke(button: Node, down: bool) -> void:
	var at := (button as Node3D).global_position
	button.call("pointer_event", XRToolsPointerEvent.new(
		XRToolsPointerEvent.Type.PRESSED if down else XRToolsPointerEvent.Type.RELEASED, button as Node3D, button as Node3D, at, at))


# ── registry/ ─────────────────────────────────────────────────────────────────

func _registry() -> void:
	_eq(SystemModelRegistry.rows_for(X68).map(func(r: Dictionary) -> String: return str(r.get("id", ""))), [MODEL], "registry/its own body, and no tower")
	_eq(SystemModelRegistry.current_id("pc_tower", X68), MODEL, "registry/a saved tower is now it")
	_eq(CoreRecommendations.core_for(X68), SecondDrive.CORE, "registry/its core")
	_eq(ForcedCoreOptions.px68k_drive("px68k", X68, 1), {"px68k_disk_drive": "FDD1"}, "registry/the core's tray by name")
	_eq([ForcedCoreOptions.px68k_drive("px68k", "msx", 1), ForcedCoreOptions.px68k_drive("other", X68, 1)], [{}, {}], "registry/another machine and another core are left alone")
	_ok(BiosBoot.boots_with_no_content("px68k", X68), "registry/it starts with nothing in its drives")
	_eq(Array(ExpansionCatalog.ids_for_host(X68)), ["x68000_keyboard"], "registry/its one unit, the keyboard")
	var spawns := SpawnCatalog.items_for(X68).map(func(i: Dictionary) -> String: return str(i.get("spawn", "")))
	var missing := ["x68000_mouse", "atari_2600_cx40", "tv:sharp_cz600de", "x68000_monitor_cable", "x68000_scart_cable"].filter(func(s: String) -> bool: return not spawns.has(s))
	_eq(missing, [], "registry/its card has the mouse, a stick, the monitor and both leads")
	var codes := {}
	for row: Array in X68000KeyboardBody.KEYS:
		codes[int(row[2])] = true
	_eq([X68000KeyboardBody.KEYS.size(), codes.size()], [113, 113], "registry/113 keys, no two alike")
	var unheard := codes.keys().filter(func(c: int) -> bool: return c >= X68000KeyboardBody.OWN and not RetroSystemModelSharpX68000.OWN_KEYS.has(c))
	_eq(unheard, [X68000KeyboardBody.OWN + 0x62], "registry/every key has something to say to the core but COPY")


# ── drives/ ───────────────────────────────────────────────────────────────────

func _drives() -> void:
	var sys := await _computer()
	var model := sys.get_model() as RetroSystemModelSharpX68000
	_ok(model != null, "drives/an X68000 wears the EXPERT's towers", str(sys.get_model()))
	if model == null:
		return
	var second := sys.second_drive()
	var own := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	var a := await _disk("A.dim")
	var b := await _disk("B.xdf")
	_ok(_takes(own, a) and _takes(second.zone, b), "drives/both take a 5.25-inch disk")
	_ok(a.media_kind == MediaForm.KIND_FLOPPY_525, "drives/which an X68000's is", str(a.media_kind))
	var calls: Array = []
	sys.disc_tray().disk_call_sink = func(method: String, args: Array) -> void: calls.append([method, second.told_drive()] + args)
	own.pick_up_object(a)
	second.zone.pick_up_object(b)
	await _secs(0.4)
	_eq(calls, [], "drives/off, the core is told nothing")
	_eq([sys.rom_path, second.wanted()], ["/roms/x68000/A.dim", ["/roms/x68000/A.dim", "/roms/x68000/B.xdf"]], "drives/the content is drive 0's disk alone")
	_ok(absf(a.global_position.distance_to(b.global_position) - 0.028) < 0.001 and a.global_basis.z.dot(Vector3.LEFT) > 0.99,
		"drives/they stand side by side, on edge", "%s %s" % [a.global_position.distance_to(b.global_position), a.global_basis.z])
	sys.is_powered_on = true
	second.begin(sys.rom_path)
	var able := RetroSystem.can_attach_unit_images()
	var attached := func(drive: int, path: String) -> Array: return [["AttachDriveImage", drive, "x68000_fdd%d" % drive, path]]
	_eq(calls, attached.call(1, "/roms/x68000/B.xdf") if able else calls, "drives/up, the core has drive 1's disk put in")
	calls.clear()
	second.sync()
	_eq(calls, [], "drives/and only once")
	_poke(model.second_eject_button(), true)
	_poke(model.second_eject_button(), false)
	await _secs(1.0)
	_ok(second.media() == null and sys.get_snapped_cartridge() == a, "drives/EJECT 1 puts out its own disk alone")
	_eq(calls, [["SetDiskEjectState", 1, true]], "drives/which the core is told")
	calls.clear()
	_poke(sys.get_node("EjectButton"), true)
	_poke(sys.get_node("EjectButton"), false)
	await _secs(1.0)
	_ok(sys.get_snapped_cartridge() == null and sys.is_powered_on, "drives/EJECT 0 the other, with the computer left on")
	_eq([calls, sys.rom_path], [[["SetDiskEjectState", 0, true]], ""], "drives/which the core is told, and the next start does not read it")
	sys.is_powered_on = false
	sys.disc_tray().disk_call_sink = Callable()
	await _clear()


# ── keys/ ─────────────────────────────────────────────────────────────────────

func _keys() -> void:
	var sys := await _computer()
	var unit := await _keyboard()
	var socket: XRToolsSnapZone = null
	for zone: Node in sys.find_children("*", "UnitLeadPort", true, false):
		socket = zone as XRToolsSnapZone
	_ok(socket != null and _takes(socket, unit.get_lead().plug), "keys/KEYBOARD takes its plug")
	if socket == null:
		return
	var sent: Array = []
	sys.core_key_sink = func(code: int, down: bool) -> void: sent.append([code, down])
	sys.is_powered_on = true
	var keys := unit.get_node(UnitKeyboard.NODE_NAME) as UnitKeyboard
	var by_code := {}
	for button in keys.key_buttons():
		by_code[int(button.get_meta(UnitKeyboard.KEY_META))] = button
	_poke(by_code[97], true)
	await _secs(0.1)
	_poke(by_code[97], false)
	await _secs(0.1)
	_eq(sent, [], "keys/on its own it types to nothing")
	socket.pick_up_object(unit.get_lead().plug)
	await _secs(0.5)
	_eq(unit.get_host(), sys, "keys/plugged in it is the computer's")
	var wrong: Array = []
	for code: int in by_code:
		sent.clear()
		_poke(by_code[code], true)
		await _wait(6)
		_poke(by_code[code], false)
		await _secs(0.12)
		var chord: Array = RetroSystemModelSharpX68000.OWN_KEYS.get(code, [code] if code < X68000KeyboardBody.OWN else [])
		var want: Array = chord.map(func(c: int) -> Array: return [c, true])
		var up := chord.duplicate()
		up.reverse()
		want.append_array(up.map(func(c: int) -> Array: return [c, false]))
		# COMPOSE goes up a moment after its key, and on a busy machine later than the wait above.
		var give_up := Time.get_ticks_msec() + 2000
		while sent.size() < want.size() and Time.get_ticks_msec() < give_up:
			await get_tree().process_frame
		if sent != want:
			wrong.append([code, sent.duplicate()])
	_ok(by_code.size() == 113 and wrong.is_empty(), "keys/each of the 113 is its own key, or its chord, let go in turn", str(wrong))
	# XF1 and XF2 held together share COMPOSE; so does a SHIFT held by hand with _.
	var own := X68000KeyboardBody.OWN
	sent.clear()
	for step: Array in [[0x55, true], [0x56, true], [0x55, false]]:
		sys.call("_core_key", own + int(step[0]), step[1])
	await _secs(0.15)
	_ok(not sent.has([314, false]), "keys/COMPOSE stays down while another of its keys is", str(sent))
	sys.call("_core_key", own + 0x56, false)
	await _secs(0.15)
	_eq(sent.back(), [314, false], "keys/and is let go last")
	sent.clear()
	for step: Array in [[304, true], [own + 0x34, true], [own + 0x34, false]]:
		sys.call("_core_key", step[0], step[1])
	_eq(sent, [[304, true], [48, true], [48, false]], "keys/_ leaves a SHIFT held by hand alone")
	sys.call("_core_key", 304, false)
	var lamps := X68000KeyboardBody.KEYS.filter(func(r: Array) -> bool: return int(r[6]) != X68000KeyboardBody.NONE)
	var before := lamps.map(func(r: Array) -> bool: return keys.lamp_lit(r[2]))
	for row: Array in lamps:
		sys.call("_core_key", row[2], true)
		sys.call("_core_key", row[2], false)
	_eq([lamps.size(), lamps.map(func(r: Array) -> bool: return keys.lamp_lit(r[2]))], [7, before.map(func(b: bool) -> bool: return not b)], "keys/seven lamps, each turned over by its key")
	sys.is_powered_on = false
	await _secs(0.3)
	_ok(not lamps.any(func(r: Array) -> bool: return keys.lamp_lit(r[2])), "keys/dark with the computer off")
	socket.drop_object()
	await _secs(0.4)
	_ok(unit.get_host() == null, "keys/unplugged it is nobody's")
	await _clear()


# ── reach/ ────────────────────────────────────────────────────────────────────

## What a desktop pointer takes in place of each button, aimed at its middle from `pitches` degrees over `flat`.
func _unaimed(buttons: Array, pitches: Array, flat: Vector3, up: Vector3) -> Array:
	var hand := Node3D.new()
	add_child(hand)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_viewport().world_3d.direct_space_state
	var out: Array = []
	for button: VRButton in buttons:
		var at := button.global_position
		for pitch: float in pitches:
			var way := up * sin(deg_to_rad(pitch)) + flat * cos(deg_to_rad(pitch))
			var got := InteractionResolver.resolve_desktop(space, at + way * 0.6, at - way * 0.05, hand).action_node
			if got != button:
				out.append("%s at %d: %s" % [button.name, pitch, got.name if got != null else "nothing"])
	hand.queue_free()
	return out


func _reach() -> void:
	var unit := await _keyboard()
	var keys := (unit.get_node(UnitKeyboard.NODE_NAME) as UnitKeyboard).key_buttons()
	var missed := await _unaimed(keys, [30.0, 45.0, 60.0, 85.0], Vector3.BACK, Vector3.UP)
	_ok(keys.size() == 113 and missed.is_empty(), "reach/the pointer takes each of the 113 keys, low and high", str(missed))
	await _clear()
	var sys := await _computer()
	var buttons: Array = []
	for node: Node in sys.find_children("*", "VRButton", true, false):
		if (node as Node3D).is_visible_in_tree():
			buttons.append(node)
	missed = []
	for button: VRButton in buttons:
		var out := -(button.global_basis.orthonormalized() * button.depress_axis).normalized()
		var side := Vector3.UP if absf(out.y) < 0.7 else Vector3.BACK
		missed.append_array(await _unaimed([button], [-20.0, 0.0, 30.0], out, side))
	print("[x68000] buttons: %s" % [buttons.map(func(b: Node) -> String: return String(b.name))])
	_ok(buttons.size() >= 4 and missed.is_empty(), "reach/and POWER, RESET and both EJECTs", str(missed))
	await _clear()


# ── ports/ ────────────────────────────────────────────────────────────────────

func _ports() -> void:
	var sys := await _computer()
	var ports := sys.controller_ports()
	var mouse := await _put(MOUSE.instantiate() as Node3D, Vector3(0.4, 1, 0.4)) as X68000Mouse
	var stick := await _put(CX40.instantiate() as Node3D, Vector3(0.7, 1, 0.4)) as RetroController
	_eq(sys.get_model().get_controller_port_count(), 2, "ports/two JOY STICK sockets")
	var plug := mouse.get("_cable_plug") as Node3D
	var first := ports.zones[0] as XRToolsSnapZone
	_ok(_takes(ports.accessory_zone, plug) and not _takes(first, plug) and _takes(first, stick.get_plug()) and not _takes(ports.accessory_zone, stick.get_plug()),
		"ports/each plug fits its own socket alone")
	sys.restore_controller_plug(0, stick.get_plug())
	ports.accessory_zone.pick_up_object(plug)
	await _secs(0.4)
	_ok(ports.controllers[0] == stick and ports.accessory_plug == plug, "ports/a stick and the mouse at once")
	_eq([ports.accessory_plug_at(0), mouse.call("_report_port")], [null, 0], "ports/port 0 stays the stick's to the core, and the mouse is read there too")
	await _clear()


# ── monitor/ ──────────────────────────────────────────────────────────────────

func _screen(at: Vector3) -> RetroTV:
	var tv := TV.instantiate() as RetroTV
	tv.tv_model = "sharp_cz600de"
	return await _put(tv, at) as RetroTV


func _wire(lead: Node3D, sys: RetroSystem, tv: RetroTV) -> void:
	(CompositeCable.port_named(tv, "X68000In") as XRToolsSnapZone).pick_up_object(lead.get_node("PlugB0"))
	(sys.get_node("AvMultiOut") as XRToolsSnapZone).pick_up_object(lead.get_node("PlugA0"))
	await _secs(0.6)


func _monitor() -> void:
	var sys := await _computer()
	var tv := await _screen(Vector3(0, 1.17, -0.8))
	var lead := await _put(LEAD.instantiate() as Node3D, Vector3(0.4, 1.2, -0.3))
	_eq([Array(tv.available_sources()), tv.current_source], [[RetroTV.Source.COMPOSITE_1, RetroTV.Source.X68000], RetroTV.Source.X68000], "monitor/VIDEO and ANALOG RGB, which it starts on")
	await _wire(lead, sys, tv)
	_ok(sys.sends_video_to(tv), "monitor/its picture is on it")
	var port := sys.get_node("AvMultiOut") as Node3D
	var anchor := sys.find_child("RgbAnchor", true, false) as Node3D
	_ok(port.global_position.distance_to(anchor.global_position) < 0.002, "monitor/the plug is at ANALOG RGB OUT", str(port.global_position - anchor.global_position))
	var fit := tv.get("_display").call("aspect_fit") as Vector2
	_ok(fit.x < 0.95 and fit.y < 0.95, "monitor/the picture's first column and line are inside the glass", str(fit))
	var plug := lead.get_node("PlugA0") as Node3D
	var wide := sys.global_basis.inverse() * plug.global_basis.y.normalized()
	_ok(wide.dot(Vector3.LEFT) > 0.99, "monitor/its wide side toward the socket's", str(wide))
	var shell := tv.find_children("*", "X68000MonitorShell", true, false)[0] as X68000MonitorShell
	shell.set_door_open(true)
	_ok(absf(shell.door_hinge.target.rotation_degrees.x - 95.0) < 0.5, "monitor/its door lies open")
	shell.input_bar.button_pressed.emit()
	_ok(not shell.analog and tv.current_source == RetroTV.Source.X68000, "monitor/the gray bar moves, and changes no picture")
	var on := tv.is_switched_on()
	shell.power_button.button_pressed.emit()
	_eq(tv.is_switched_on(), not on, "monitor/the red one is its power")
	var scart := await _put(SCART.instantiate() as Node3D, Vector3(0.8, 1.2, -0.3))
	_eq([Connectors.of(scart.get_node("PlugA0")), Connectors.of(scart.get_node("PlugB0")) != "x68000_rgb_plug"], ["x68000_rgb_plug", true], "monitor/the other lead ends in a SCART plug")
	await _clear()


# ── save/ ─────────────────────────────────────────────────────────────────────

func _saved_room() -> void:
	var ground := StaticBody3D.new()
	var slab := CollisionShape3D.new()
	slab.shape = BoxShape3D.new()
	(slab.shape as BoxShape3D).size = Vector3(20, 0.2, 20)
	ground.add_child(slab)
	ground.position = Vector3(0, 0.8, 0)
	add_child(ground)
	var sys := await _computer()
	var unit := await _keyboard()
	(sys.find_children("*", "UnitLeadPort", true, false)[0] as XRToolsSnapZone).pick_up_object(unit.get_lead().plug)
	(sys.get_node("CartridgeSlot") as XRToolsSnapZone).pick_up_object(await _disk("A.dim"))
	sys.second_drive().restore(await _disk("B.xdf"))
	var mouse := await _put(MOUSE.instantiate() as Node3D, Vector3(0.4, 1, 0.4)) as X68000Mouse
	sys.controller_ports().accessory_zone.pick_up_object(mouse.get("_cable_plug"))
	var tv := await _screen(Vector3(0, 1.17, -0.8))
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
	_ok(back != null and back.get_model() is RetroSystemModelSharpX68000 and screen != null, "save/the computer and its monitor come back")
	if back != null and screen != null:
		_eq(back.second_drive().wanted(), ["/roms/x68000/A.dim", "/roms/x68000/B.xdf"], "save/a disk in each drive")
		_eq(Array(back.expansion_ids()), ["x68000_keyboard"], "save/the keyboard on its lead")
		var held := back.controller_ports().accessory_plug
		_ok(held != null and SystemPorts.controller_of(held) is X68000Mouse, "save/the mouse in MOUSE", str(held))
		_ok(back.sends_video_to(screen), "save/on the monitor's lead")
	saves.delete_slot("a")
	await _clear()
	ground.queue_free()
