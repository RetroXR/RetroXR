## The NEC PC-9801RX2 in primitives (pc9801rx2_desktop) and what goes with it.
##
##     "$godot" --headless --path RetroXR res://Tests/pc98_tests.tscn
##
## machine/   Pc98Machine and what the core is told, and nothing of it for another core.
## tables/    its card, its media, its leads.
## system/    the computer: its drive and lever, its jacks, its buttons under the desktop pointer.
## live/      disks changed while it runs: what the core is told, through a stand-in for it.
## keyboard/  106 keys: what each sends, CAPS that stays down, each reached by the desktop pointer.
## mouse/     its port, and two buttons.
## monitor/   the PC-KD854n on the RGB lead; the VGA lead to another set.
## save/      a saved room with all of it.
##
## Exits 0 when everything passes, 1 otherwise.
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 48
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const EXPANSION_SCENE := preload("res://Scenes/Objects/expansion.tscn")
const MOUSE := preload("res://Scenes/Objects/peripherals/pc98_mouse.tscn")
const RGB_LEAD := preload("res://Scenes/Objects/cables/pc98_rgb_cable.tscn")
const VGA_LEAD := preload("res://Scenes/Objects/cables/pc98_vga_cable.tscn")
const TV := preload("res://Scenes/Objects/tv.tscn")
const PC98 := "pc98"
const ROOM := "__pc98_tests"
const CAPS := 301

## The keys whose code to the core is not the character's own (np2kai's 106-key table, sdl/libretro/kbtrans.c).
const ODD_KEYS := {"Stop": 19, "Copy": 316, "Esc": 27, "Minus": 45, "Caret": 61, "Yen": 92, "BackSpace": 8, "Tab": 9, "At": 64,
	"LeftBracket": 91, "Return": 13, "Ctrl": 306, "CapsLock": CAPS, "Semicolon": 59, "Colon": 39, "RightBracket": 93, "LeftShift": 304,
	"RightShift": 303, "Comma": 44, "Period": 46, "Slash": 47, "Underscore": 2, "Graph": 305, "Nfer": 308, "Space": 32, "Xfer": 307,
	"RollUp": 280, "RollDown": 281, "Insert": 277, "Delete": 127, "Up": 273, "Down": 274, "Left": 276, "Right": 275, "HomeClr": 278,
	"Help": 279, "KPMinus": 269, "KPSlash": 267, "KPAsterisk": 268, "KPPlus": 270, "KPEquals": 272, "KPPeriod": 266, "KPEnter": 271}
## The keys the core has nothing for: only their caps move.
const DUMB_KEYS := ["VF1", "VF2", "VF3", "VF4", "VF5", "Kana", "KPComma"]

var _spawned: Array = []


func _ready() -> void:
	suite_tag = "pc98"
	get_tree().create_timer(240.0).timeout.connect(func() -> void:
		print("[pc98] FAIL  timed out")
		get_tree().quit(1))
	_machine()
	_tables()
	await _system()
	await _live()
	await _keyboard()
	await _mouse()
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
	sys.systemid = PC98
	sys.core_name = Pc98Machine.CORE
	sys.core_start_stand_in = func() -> void: pass
	return await _put(sys, Vector3(0, 1, 0)) as RetroSystem


func _board(at: Vector3) -> RetroExpansion:
	var unit := EXPANSION_SCENE.instantiate() as RetroExpansion
	unit.expansion_id = "pc98_keyboard"
	return await _put(unit, at) as RetroExpansion


func _game(file: String, sysid := PC98) -> RetroCartridge:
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


## What the desktop pointer, `way` from `at`, takes when aimed at it.
func _aimed(at: Vector3, way: Vector3) -> Node:
	var hand := Node3D.new()
	add_child(hand)
	var got := InteractionResolver.resolve_desktop(get_viewport().find_world_3d().direct_space_state, at + way, at - way * 0.05, hand)
	hand.queue_free()
	return got.action_node if got != null else null


# ── machine/ ──────────────────────────────────────────────────────────────────

func _machine() -> void:
	_eq(ForcedCoreOptions.np2kai_machine("np2kai", PC98), {"np2kai_drive": "FDD1", "np2kai_inputmouse": "ON", "np2kai_keyboard": "Ja"},
		"machine/the core's disk control is drive 1's, its mouse on, its keyboard Japanese")
	_eq([ForcedCoreOptions.np2kai_machine("np2kai", "msx"), ForcedCoreOptions.np2kai_machine("quasi88", PC98)], [{}, {}],
		"machine/another machine and another core are left alone")
	_ok(BiosBoot.boots_with_no_content("np2kai", PC98), "machine/it starts with nothing in it")
	_eq(Pc98Machine.disk_to_insert(""), Pc98Machine.no_disk_path(), "machine/no disk is the path of none")
	_ok(not FileAccess.file_exists(Pc98Machine.no_disk_path()), "machine/where nothing is")
	_eq([Pc98Machine.is_floppy("/a/B.D88"), Pc98Machine.is_floppy("/a/b.hdm"), Pc98Machine.is_floppy("/a/b.hdi"), Pc98Machine.is_floppy("/a/b.cue")],
		[true, true, false, false], "machine/a floppy goes in while it runs, a hard disk or a CD does not")


# ── tables/ ───────────────────────────────────────────────────────────────────

func _tables() -> void:
	_eq([SystemModelRegistry.serves("pc_tower", PC98), SystemModelRegistry.current_id("pc_tower", PC98)], [false, "pc9801rx2_desktop"],
		"tables/a room's tower for it becomes the PC-9801RX2")
	_eq([MediaForm.kind_for(PC98, "/a/b.d88"), MediaForm.kind_for(PC98, "/a/b.fdi")], [MediaForm.KIND_FLOPPY_525, MediaForm.KIND_FLOPPY_525],
		"tables/its disks are 5.25-inch")
	_eq(str(PowerProfiles.for_machine("pc9801rx2_desktop", PC98).get("inlet", "")), "c14", "tables/its supply is inside")
	var spawns: Array = SpawnCatalog.items_for(PC98).map(func(i: Dictionary) -> String: return str(i.get("spawn", i.get("expansion_id", ""))))
	_ok(["pc98_mouse", "tv:nec_kd854n", "pc98_rgb_cable", "pc98_vga_cable"].all(func(t: String) -> bool: return spawns.has(t)),
		"tables/its card has the mouse, the monitor and both leads", str(spawns))
	_ok(not spawns.has("retro_mouse") and not spawns.has("retro_keyboard") and not spawns.has("vga_cable"), "tables/and no PC's keyboard, mouse or lead", str(spawns))
	_ok(Array(ExpansionCatalog.ids_for_host(PC98)) == ["pc98_keyboard"], "tables/its one unit is its keyboard")


# ── system/ ───────────────────────────────────────────────────────────────────

func _system() -> void:
	var sys := await _computer()
	var model := sys.get_model() as RetroSystemModelPc9801Rx2
	_ok(model != null, "system/a PC-98 is the PC-9801RX2", str(sys.get_model()))
	if model == null:
		return
	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	var disk := await _game("Game.d88")
	_eq([sys.accepts_media(disk), sys.accepts_media(await _game("Game.dsk", "msx"))], [true, false], "system/drive 1 takes its disks, not another machine's")
	slot.pick_up_object(disk)
	await _secs(1.0)
	_ok(disk.global_basis.z.dot(Vector3.UP) > 0.999 and disk.global_basis.y.dot(Vector3.BACK) > 0.999, "system/label up, its head window (-Y) first")
	_ok(absf(absf(model.drive_lever(0).rotation.z) - PI * 0.5) < 0.02 and absf(model.drive_lever(1).rotation.z) < 0.001,
		"system/drive 1's lever turns down behind it, drive 2's stays", str(model.drive_lever(0).rotation.z))
	_poke(sys.get_node("EjectButton"), true)
	_poke(sys.get_node("EjectButton"), false)
	await _secs(0.8)
	_ok(slot.picked_up_object != disk and absf(model.drive_lever(0).rotation.z) < 0.02, "system/the lever turned up lets it out")
	disk.global_position = Vector3(3, 3, 0)
	await _wait(5)
	var missed: Array = []
	for row: Array in [["PowerButton", 0.0], ["ResetButton", 0.0], ["EjectButton", 0.0]]:
		var btn := sys.get_node(str(row[0])) as VRButton
		for way: Vector3 in [Vector3(0, 0.25, 0.55), Vector3(-0.3, 0.45, 0.45), Vector3(0.3, 0.05, 0.5)]:
			if _aimed(btn.global_position, way) != btn:
				missed.append([row[0], way, _aimed(btn.global_position, way)])
	_ok(missed.is_empty(), "system/POWER, RESET and the lever are taken by the desktop pointer aimed at them", str(missed))
	sys.build_lead_sockets()
	var jack := sys.lead_socket("pc98_keyboard_plug")
	_ok(jack != null and jack.global_position.distance_to((model.get_node("KeyboardAnchor") as Node3D).global_position) < 0.0005
		and jack.global_basis.z.dot(sys.global_basis.z) > 0.999, "system/KEYBOARD is on its front, facing out")
	await _clear()


# ── live/ ─────────────────────────────────────────────────────────────────────

func _live() -> void:
	var sys := await _computer()
	var calls: Array = []
	sys.disc_tray().disk_call_sink = func(method: String, args: Array) -> void: calls.append([method] + args)
	sys.is_powered_on = true
	var able := RetroSystem.can_attach_unit_images()
	var told := func(expected: Array) -> Array: return expected if able else []
	sys.disc_tray().request_disk_op(RetroSystem.DISK_OP_EJECT, "")
	_eq(calls, told.call([["AttachUnitImage", Pc98Machine.DRIVE, Pc98Machine.no_disk_path()]]), "live/a disk taken out is the path of none put in")
	_eq([sys.disc_tray().pc98_drive_empty, sys.disc_tray().disc_ejected], [able, able], "live/and the drive is empty")
	sys.disc_tray().on_disk_control_ready(true, 1, 0, false)
	_eq(sys.disc_tray().disc_ejected, able, "live/whatever the core says of it")
	calls.clear()
	sys.disc_tray().request_disk_op(RetroSystem.DISK_OP_CLOSE, "/r/b.d88")
	_eq(calls, told.call([["AttachUnitImage", Pc98Machine.DRIVE, "/r/b.d88"]]), "live/another put in goes in by being chosen")
	_ok(not sys.disc_tray().pc98_drive_empty, "live/and the drive is not")
	calls.clear()
	sys.disc_tray().request_disk_op(RetroSystem.DISK_OP_CLOSE, "/r/b.hdi")
	_eq(calls, [], "live/a hard disk waits for the next start")
	sys.is_powered_on = false
	sys.disc_tray().disk_call_sink = Callable()
	await _clear()


# ── keyboard/ ─────────────────────────────────────────────────────────────────

func _keyboard() -> void:
	var sys := await _computer()
	var unit := await _board(Vector3(0, 1, 0.4))
	var keys := unit.get_node_or_null(UnitKeyboard.NODE_NAME) as UnitKeyboard
	_ok(keys != null and keys.key_buttons().size() == 106, "keyboard/106 keys", str(keys.key_buttons().size()) if keys != null else "none")
	if keys == null:
		return
	var by_name := {}
	for row: Array in Pc98KeyboardBody.KEYS:
		for b: VRButton in keys.key_buttons():
			if int(b.get_meta(UnitKeyboard.KEY_META)) == int(row[2]):
				by_name[str(row[0])] = b
	var missed: Array = []
	for name_: String in by_name:
		var b := by_name[name_] as VRButton
		for way: Vector3 in [Vector3(0, 0.55, 0.25), Vector3(0, 0.3, 0.52), Vector3(-0.25, 0.4, 0.4), Vector3(0.25, 0.4, 0.4)]:
			if _aimed(b.global_position, way) != b:
				missed.append([name_, way])
	_ok(by_name.size() == 106 and missed.is_empty(), "keyboard/each is taken by the desktop pointer aimed at its cap, high, low and from the sides", str(missed).left(300))
	var sent: Array = []
	sys.core_key_sink = func(code: int, down: bool) -> void: sent.append([code, down])
	sys.is_powered_on = true
	_poke(by_name["A"], true)
	_poke(by_name["A"], false)
	await _secs(0.25)
	_eq(sent, [], "keyboard/unplugged, a key sends nothing")
	sys.build_lead_sockets()
	unit.get_lead().park_plug()
	await _wait(3)
	sys.lead_socket("pc98_keyboard_plug").pick_up_object(unit.get_lead().plug)
	await _wait(10)
	_ok(unit.get_host() == sys, "keyboard/its plug in KEYBOARD joins it to the computer")
	var want := ODD_KEYS.duplicate()
	want.erase("CapsLock")
	for i in 10:
		want["KP%d" % i] = 256 + i
		want["Digit%d" % i] = 48 + i
		want["F%d" % (i + 1)] = 282 + i
	for i in 26:
		want[char(65 + i)] = 97 + i
	var wrong: Array = []
	for name_: String in want:
		sent.clear()
		if by_name.has(name_):
			_poke(by_name[name_], true)
			_poke(by_name[name_], false)
			await _secs(0.15)
		if sent != [[want[name_], true], [want[name_], false]]:
			wrong.append([name_, sent.duplicate()])
	_ok(want.size() + 1 + DUMB_KEYS.size() == 106 and wrong.is_empty(), "keyboard/each sends what the core reads for it", str(wrong).left(300))
	sent.clear()
	var moved := true
	for name_: String in DUMB_KEYS:
		var b := by_name[name_] as VRButton
		var code := int(b.get_meta(UnitKeyboard.KEY_META))
		_poke(b, true)
		await _secs(0.08)
		moved = moved and keys.cap_rest(code).y - keys.cap_of(code).position.y > 0.003
		_poke(b, false)
		await _secs(0.12)
	_ok(sent.is_empty() and moved, "keyboard/vf1 to vf5, KANA and the keypad's comma move, and send nothing", str(sent))
	var lamp := unit.find_child("CapsLamp", true, false) as MeshInstance3D
	_poke(by_name["CapsLock"], true)
	_poke(by_name["CapsLock"], false)
	await _secs(0.3)
	_ok(sent == [[CAPS, true]] and keys.is_toggled(CAPS) and keys.cap_rest(CAPS).y - keys.cap_of(CAPS).position.y > 0.003,
		"keyboard/CAPS goes down and stays", str(sent))
	_ok(lamp != null and lamp.material_override != null, "keyboard/with its lamp lit")
	_poke(by_name["CapsLock"], true)
	_poke(by_name["CapsLock"], false)
	await _secs(0.3)
	_ok(sent == [[CAPS, true], [CAPS, false]] and not keys.is_toggled(CAPS) and lamp.material_override == null, "keyboard/pressed again, it comes up", str(sent))
	sent.clear()
	for code: int in [292, 293, 96]:
		sys.call("_core_key", code, true)
		sys.call("_core_key", code, false)
	_eq(sent, [[64, true], [64, false]], "keyboard/a real keyboard's F11 and F12, which opens the core's menu, are not sent; its ` is @")
	sys.is_powered_on = false
	await _clear()


# ── mouse/ ────────────────────────────────────────────────────────────────────

func _mouse() -> void:
	var sys := await _computer()
	var mouse := await _put(MOUSE.instantiate() as Node3D, Vector3(0.4, 1, 0.4)) as Pc98Mouse
	_eq([sys.get_model().get_controller_port_count(), Connectors.of(mouse)], [1, "pc98_controller"], "mouse/one MOUSE port, of its own kind")
	sys.restore_controller_plug(0, mouse.get("_cable_plug"))
	await _secs(0.4)
	_ok(sys.controller_ports().controllers[0] == mouse, "mouse/its plug seats there")
	var got: Array = []
	sys.core_mouse_sink = func(port: int, dx: int, dy: int, buttons: int) -> void: got.append([port, dx, dy, buttons])
	sys.is_powered_on = true
	sys.call("_core_mouse", 0, 3, 4, RetroMouse.MOUSE_BTN_MIDDLE)
	_eq(got, [[0, 3, 4, 0]], "mouse/a real mouse's middle button, which opens the core's menu, is not sent")
	sys.is_powered_on = false
	await _clear()


# ── monitor/ ──────────────────────────────────────────────────────────────────

func _screen(kind: String, at: Vector3) -> RetroTV:
	var tv := TV.instantiate() as RetroTV
	tv.tv_model = kind
	return await _put(tv, at) as RetroTV


func _wire(lead: Node3D, sys: RetroSystem, tv: RetroTV, jack: String) -> void:
	(sys.get_node("AvMultiOut") as XRToolsSnapZone).pick_up_object(lead.get_node("PlugA0"))
	CompositeCable.port_named(tv, jack).pick_up_object(lead.get_node("PlugB0"))
	await _secs(0.8)


func _monitor() -> void:
	var sys := await _computer()
	var tv := await _screen("nec_kd854n", Vector3(0, 1.4, -0.6))
	_eq([Array(tv.available_sources()), tv.current_source], [[RetroTV.Source.PC98_RGB], RetroTV.Source.PC98_RGB], "monitor/its one input is the PC-9801's")
	var lead := await _put(RGB_LEAD.instantiate() as Node3D, Vector3(0.4, 1.2, -0.3))
	await _wire(lead, sys, tv, "Pc98RgbIn")
	_ok(sys.sends_video_to(tv), "monitor/the picture is on it by the RGB lead")
	var out := (sys.get_node("AvMultiOut") as Node3D).global_position
	_ok(out.distance_to((sys.get_model().get_node("AnalogRGBAnchor") as Node3D).global_position) < 0.0005
		and (lead.get_node("PlugA0") as Node3D).global_position.distance_to(out) < 0.001, "monitor/the plug in ANALOG RGB")
	var missed: Array = []
	var knobs: Array = [tv.shell().power_button]
	for part: String in ["BrightnessWheelControl", "ContrastWheelControl"]:
		knobs.append(tv.shell().find_child(part, true, false))
	for knob: Variant in knobs:
		if knob == null or _aimed((knob as Node3D).global_position, Vector3(0.0, 0.5, 0.35)) != knob:
			missed.append(knob)
	_ok(missed.is_empty(), "monitor/POWER and its two wheels are taken from above by the desktop pointer", str(missed))
	var other := await _screen("crt_plain", Vector3(1.4, 1.4, -0.6))
	lead.queue_free()
	await _wait(5)
	var vga := await _put(VGA_LEAD.instantiate() as Node3D, Vector3(0.6, 1.2, -0.3))
	await _wire(vga, sys, other, "VgaPort")
	_ok(sys.sends_video_to(other) and not sys.sends_video_to(tv), "monitor/another set takes it by VGA")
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
	var unit := await _board(Vector3(0, 1, 0.4))
	sys.build_lead_sockets()
	sys.lead_socket("pc98_keyboard_plug").pick_up_object(unit.get_lead().plug)
	(sys.get_node("CartridgeSlot") as XRToolsSnapZone).pick_up_object(await _game("B.d88"))
	var mouse := await _put(MOUSE.instantiate() as Node3D, Vector3(0.4, 1, 0.4)) as Pc98Mouse
	sys.restore_controller_plug(0, mouse.get("_cable_plug"))
	var tv := await _screen("nec_kd854n", Vector3(0, 1.4, -0.8))
	var lead := await _put(RGB_LEAD.instantiate() as Node3D, Vector3(0.4, 1.2, -0.3))
	await _wire(lead, sys, tv, "Pc98RgbIn")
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
	_ok(back != null and back.get_model() is RetroSystemModelPc9801Rx2 and screen != null and screen.tv_model == "nec_kd854n",
		"save/the computer and its monitor come back")
	if back != null and screen != null:
		_eq(back.rom_path, "/roms/pc98/B.d88", "save/with the disk in drive 1")
		_eq(back.expansion_ids(), ["pc98_keyboard"], "save/the keyboard on its lead")
		_ok(back.controller_ports().controllers[0] is Pc98Mouse, "save/the mouse in its port")
		_ok(back.sends_video_to(screen), "save/and the picture on the monitor")
	saves.delete_slot("a")
	await _clear()
	ground.queue_free()
