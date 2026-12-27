## The Fujitsu FM TOWNS 20F in primitives (fmtowns20f_primitive) and what goes with it.
##
##     "$godot" --headless --path RetroXR res://Tests/fmtowns_tests.tscn
##
## tables/    what the core is told, its card, its media, its leads.
## system/    the computer: the CD door, drive 0, VOLUME, the pad covers.
## reach/     everything on it a hand works, under the desktop pointer, from four sides.
## live/      a CD and a disk changed while it runs.
## keyboard/  117 keys: what each sends, each reached by the desktop pointer.
## pads/      the pad and the mouse in either port, and what the core is told of them.
## monitor/   its monitor on the RGB lead; the VGA lead to another set; the sound.
## save/      a saved room with all of it.
##
## Exits 0 when everything passes, 1 otherwise.
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 64
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const DISC_SCENE := preload("res://Scenes/Objects/media/disc.tscn")
const EXPANSION_SCENE := preload("res://Scenes/Objects/expansion.tscn")
const MOUSE := preload("res://Scenes/Objects/peripherals/fmtowns_mouse.tscn")
const PAD := preload("res://Scenes/Objects/controllers/fujitsu/fmtowns_pad.tscn")
const RGB_LEAD := preload("res://Scenes/Objects/cables/fmtowns_rgb_cable.tscn")
const VGA_LEAD := preload("res://Scenes/Objects/cables/fmtowns_vga_cable.tscn")
const TV := preload("res://Scenes/Objects/tv.tscn")
const TOWNS := "fmtowns"
const CORE := "geartowns"
const ROOM := "__fmtowns_tests"

## What Geartowns reads for a key, where it is not the key's own character ("jis", libretro.cpp).
const CODES := {"Break": 19, "Copy": 316, "PreviousLine": 280, "Home": 278, "NextLine": 281, "Delete": 127, "Insert": 277,
	"Esc": 96, "Minus": 45, "Caret": 94, "Yen": 92, "BackSpace": 8, "Tab": 9, "At": 64, "LeftBracket": 93, "RightBracket": 35,
	"KPAsterisk": 268, "KPSlash": 267, "KPPlus": 270, "KPMinus": 269, "KPEquals": 272, "KPPeriod": 266, "KPEnter": 271, "Ctrl": 306,
	"Semicolon": 59, "Colon": 58, "Up": 273, "Down": 274, "Right": 275, "Left": 276, "LeftShift": 304, "RightShift": 303, "Comma": 44,
	"Period": 46, "Slash": 47, "Underscore": 95, "Hiragana": 319, "Cap": 301, "Space": 32, "KanaKanji": 307, "Muhenkan": 311,
	"Henkan": 312, "Return": 13}
## The keys the core has nothing for: only their caps move.
const DUMB_KEYS := ["KanjiDictionary", "WordErase", "WordRegister", "PF16", "PF17", "PF18", "PF19", "PF20", "HalfFullWidth",
	"Katakana", "Cancel", "Execute", "KP000"]
## Where an eye stands to a thing in front of it: seated, standing, from the left and from the right.
const EYES := [Vector3(0.0, 0.2, 0.6), Vector3(0.0, 0.5, 0.45), Vector3(-0.35, 0.3, 0.5), Vector3(0.35, 0.3, 0.5)]

var _spawned: Array = []


func _ready() -> void:
	suite_tag = "fmtowns"
	get_tree().create_timer(270.0).timeout.connect(func() -> void:
		print("[fmtowns] FAIL  timed out")
		get_tree().quit(1))
	_tables()
	await _system()
	await _reach()
	await _live()
	await _keyboard()
	await _pads()
	await _monitor()
	await _desk()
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
	sys.systemid = TOWNS
	sys.core_name = CORE
	sys.core_start_stand_in = func() -> void: pass
	return await _put(sys, Vector3(0, 1, 0)) as RetroSystem


func _board(at: Vector3) -> RetroExpansion:
	var unit := EXPANSION_SCENE.instantiate() as RetroExpansion
	unit.expansion_id = "fmtowns_keyboard"
	return await _put(unit, at) as RetroExpansion


func _disk(file: String, sysid := TOWNS) -> RetroCartridge:
	var game := CART_SCENE.instantiate() as RetroCartridge
	game.systemid = sysid
	game.rom_path = "/roms/%s/%s" % [sysid, file]
	game.game_label = file.get_basename()
	return await _put(game, Vector3(1.0 + 0.3 * _spawned.size(), 3, 0)) as RetroCartridge


func _cd(file: String) -> Node3D:
	var disc := DISC_SCENE.instantiate() as Node3D
	disc.set("systemid", TOWNS)
	disc.set("rom_path", "/roms/fmtowns/" + file)
	disc.set("game_label", file.get_basename())
	return await _put(disc, Vector3(1.0 + 0.3 * _spawned.size(), 3, 0))


## Of `buttons`, those the desktop pointer does not take when aimed at from every eye, with what it took.
func _unreached(buttons: Array, eyes := EYES) -> Array:
	var missed: Array = []
	for b: Variant in buttons:
		if b == null:
			missed.append("missing")
			continue
		for way: Vector3 in eyes:
			var got := _aimed((b as Node3D).global_position, way)
			if got != b:
				missed.append([(b as Node3D).name, way, got])
	return missed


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


# ── tables/ ───────────────────────────────────────────────────────────────────

func _tables() -> void:
	_eq(ForcedCoreOptions.geartowns_machine(CORE, TOWNS), {"geartowns_keyboard_layout": "jis", "geartowns_virtual_keyboard": "off"},
		"tables/the core's keyboard is the machine's own")
	_eq([ForcedCoreOptions.geartowns_machine(CORE, "msx"), ForcedCoreOptions.geartowns_machine("np2kai", TOWNS)], [{}, {}],
		"tables/another machine and another core are left alone")
	_ok(BiosBoot.boots_with_no_content(CORE, TOWNS), "tables/it starts with nothing in it")
	_eq([SystemModelRegistry.serves("pc_tower", TOWNS), SystemModelRegistry.current_id("pc_tower", TOWNS)], [false, "fmtowns20f_primitive"],
		"tables/a room's tower for it becomes the 20F")
	_eq([MediaForm.kind_for(TOWNS, "/a/b.cue"), MediaForm.kind_for(TOWNS, "/a/b.chd"), MediaForm.kind_for(TOWNS, "/a/b.d88"), MediaForm.kind_for(TOWNS, "/a/b.hdm")],
		[MediaForm.KIND_DISC, MediaForm.KIND_DISC, MediaForm.KIND_FLOPPY, MediaForm.KIND_FLOPPY], "tables/its games are CDs, its disks 3.5-inch")
	_eq(str(PowerProfiles.for_machine("fmtowns20f_primitive", TOWNS).get("inlet", "")), "cord", "tables/its mains cord is its own")
	var spawns: Array = SpawnCatalog.items_for(TOWNS).map(func(i: Dictionary) -> String: return str(i.get("spawn", i.get("expansion_id", ""))))
	_ok(["fmtowns_pad", "fmtowns_mouse", "tv:fmtowns_monitor", "fmtowns_rgb_cable", "fmtowns_vga_cable"].all(func(t: String) -> bool: return spawns.has(t)),
		"tables/its card has the pad, the mouse, the monitor and both leads", str(spawns))
	_ok(not spawns.has("retro_mouse") and not spawns.has("retro_keyboard") and not spawns.has("vga_cable"), "tables/and no PC's keyboard, mouse or lead", str(spawns))
	_ok(Array(ExpansionCatalog.ids_for_host(TOWNS)) == ["fmtowns_keyboard"], "tables/its one unit is its keyboard")


# ── system/ ───────────────────────────────────────────────────────────────────

func _system() -> void:
	var sys := await _computer()
	var model := sys.get_model() as RetroSystemModelFmTowns20F
	_ok(model != null, "system/an FM TOWNS is the 20F", str(sys.get_model()))
	if model == null:
		return
	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	var disk := await _disk("Game.d88")
	var cd := await _cd("Game.cue")
	_ok(model.secondary_media_zone(disk) == model.floppy_zone() and model.secondary_media_zone(cd) == null, "system/a disk goes in drive 0, a CD does not")
	_eq(sys.accepts_media(await _disk("Game.dsk", "msx")), false, "system/another machine's disk goes nowhere")
	# The CD: OPEN, the disc on the spindle, shut.
	_poke(sys.get_node("EjectButton"), true)
	_poke(sys.get_node("EjectButton"), false)
	await _secs(1.5)
	_ok(model.is_lid_open() and absf(model.get_lid_angle_deg() - 40.0) < 1.0, "system/OPEN lets the door down 40 degrees", str(model.get_lid_angle_deg()))
	slot.pick_up_object(cd)
	await _secs(1.0)
	_ok(cd.has_meta(MediaTray.SEATED_IN_HOST) and absf(cd.global_basis.y.dot(Vector3.BACK)) > 0.999, "system/a CD stands upright on the spindle", str([cd.get_parent(), cd.global_basis.y]))
	_ok(cd.global_position.distance_to(sys.global_transform * Vector3(0.0, 0.1527, 0.1866)) < 0.004, "system/on its middle", str(sys.to_local(cd.global_position)))
	var leaf := _aimed(sys.to_global(Vector3(0.0, 0.1356, 0.244)), Vector3(0.0, 0.2, 0.6))
	_ok(leaf != null and model.is_ancestor_of(leaf), "system/the open door is taken by the desktop pointer, to shut it by hand", str(leaf))
	model.set_lid_angle_deg(0.0)
	await _secs(0.5)
	_ok(not model.is_lid_open(), "system/shut on the disc")
	_eq(sys.rom_path, "/roms/fmtowns/Game.cue", "system/and it is the machine's game")
	model.set_lid_angle_deg(40.0)
	await _secs(0.5)
	slot.drop_object()
	cd.global_position = Vector3(4, 3, 0)
	await _wait(10)
	model.set_lid_angle_deg(0.0)
	await _secs(0.5)
	# The disk.
	model.floppy_zone().pick_up_object(disk)
	await _secs(0.8)
	_ok(disk.global_basis.z.dot(Vector3.UP) > 0.999 and disk.global_basis.y.dot(Vector3.FORWARD) > 0.999, "system/a disk in drive 0 lies label up, its shutter first")
	_eq(sys.rom_path, "/roms/fmtowns/Game.d88", "system/and is the machine's game")
	var body := disk.get_node("CollisionShape3D") as CollisionShape3D
	_ok((body.shape as BoxShape3D).size.is_equal_approx(MediaDimensions.FLOPPY_SIZE), "system/it is a 3.5-inch disk's size", str((body.shape as BoxShape3D).size))
	_poke(model.drive_eject_button(), true)
	_poke(model.drive_eject_button(), false)
	await _secs(0.8)
	_ok(model.floppy_zone().picked_up_object != disk and sys.rom_path.is_empty(), "system/its own button pushes it out", sys.rom_path)
	# VOLUME.
	var before := model.volume()
	var keys := model.volume_buttons()
	_poke(keys[0], true)
	_poke(keys[0], false)
	await _secs(0.3)
	var down := model.volume()
	for i in 2:
		_poke(keys[1], true)
		_poke(keys[1], false)
		await _secs(0.3)
	_ok(absf(before - down - 0.1) < 0.001 and absf(model.volume() - before - 0.1) < 0.001, "system/VOLUME rocks down and up", str([before, down, model.volume()]))
	# The pad ports' covers.
	sys.seed_port_covers()
	await _secs(0.5)
	var covers := sys.get_port_covers()
	_ok(covers.size() == 2 and covers.values().all(func(c: Variant) -> bool: return c != null and (c as Node).has_node("Shell")), "system/both PAD & MOUSE ports wear their covers", str(covers))
	var zones := sys.controller_ports().zones if "zones" in sys.controller_ports() else []
	_ok(zones.is_empty() or not (zones[0] as XRToolsSnapZone).enabled, "system/a covered port takes no plug")
	await _clear()


# ── reach/ ────────────────────────────────────────────────────────────────────

func _reach() -> void:
	var sys := await _computer()
	var model := sys.get_model() as RetroSystemModelFmTowns20F
	sys.seed_port_covers()
	await _secs(0.5)
	var front: Array = [sys.get_node("PowerButton"), sys.get_node("EjectButton"), model.drive_eject_button()]
	front.append_array(model.volume_buttons())
	var missed := _unreached(front)
	_ok(missed.is_empty(), "reach/POWER, OPEN, VOLUME and drive 0's button, the door shut", str(missed).left(500))
	missed = _unreached([sys.get_node("ResetButton")], [Vector3(0.6, 0.2, 0.1), Vector3(0.45, 0.5, 0.2), Vector3(0.45, 0.2, 0.45)])
	_ok(missed.is_empty(), "reach/RESET on its right side", str(missed).left(500))
	# A cover is taken by the slot that holds it.
	missed = []
	for cover: Node3D in sys.get_port_covers().values():
		for way: Vector3 in EYES:
			var got := _aimed(cover.global_position, way) as XRToolsSnapZone
			if got == null or got.picked_up_object != cover:
				missed.append([cover.name, way, got])
	_ok(missed.is_empty(), "reach/the two pad covers", str(missed).left(500))
	var disk := await _disk("Game.d88")
	model.floppy_zone().pick_up_object(disk)
	model.set_lid_angle_deg(40.0)
	await _secs(1.0)
	missed = _unreached([sys.get_node("EjectButton"), model.drive_eject_button()])
	_ok(missed.is_empty(), "reach/OPEN and drive 0's button, the door down and a disk in", str(missed).left(500))
	# The door's leaf leans out over the lower front: what is under it is taken from in front.
	missed = _unreached([sys.get_node("PowerButton")] + model.volume_buttons(), [Vector3(0.0, 0.0, 0.6), Vector3(-0.3, 0.0, 0.5), Vector3(0.3, 0.0, 0.5)])
	_ok(missed.is_empty(), "reach/POWER and VOLUME under the open door, from in front", str(missed).left(500))
	await _clear()


# ── live/ ─────────────────────────────────────────────────────────────────────

func _live() -> void:
	var sys := await _computer()
	var model := sys.get_model() as RetroSystemModelFmTowns20F
	var tray := sys.disc_tray()
	var calls: Array = []
	tray.disk_call_sink = func(method: String, args: Array) -> void: calls.append([method] + args)
	model.floppy_zone().pick_up_object(await _disk("A.d88"))
	await _secs(0.8)
	sys.is_powered_on = true
	tray.on_disk_control_ready(true, 1, 0, false)
	calls.clear()
	_poke(model.drive_eject_button(), true)
	_poke(model.drive_eject_button(), false)
	await _secs(0.8)
	_ok(calls == [["SetDiskEjectState", true], ["RequestDiskInfo"]] and tray.disc_ejected, "live/a disk pushed out while it runs is told to the core once", str(calls))
	calls.clear()
	model.floppy_zone().pick_up_object(await _disk("B.d88"))
	await _secs(0.8)
	_ok(calls.size() >= 1 and str(calls).contains("B.d88") and not tray.disc_ejected, "live/and the next one put in", str(calls))
	calls.clear()
	model.set_lid_angle_deg(40.0)
	await _secs(0.5)
	model.set_lid_angle_deg(0.0)
	await _secs(0.5)
	_eq(calls, [], "live/the CD door, with nothing behind it, tells the core nothing of the disk")
	sys.is_powered_on = false
	tray.disk_call_sink = Callable()
	await _clear()


# ── keyboard/ ─────────────────────────────────────────────────────────────────

func _keyboard() -> void:
	var sys := await _computer()
	var unit := await _board(Vector3(0, 1, 0.5))
	var keys := unit.get_node_or_null(UnitKeyboard.NODE_NAME) as UnitKeyboard
	_ok(keys != null and keys.key_buttons().size() == 117, "keyboard/117 keys", str(keys.key_buttons().size()) if keys != null else "none")
	if keys == null:
		return
	var by_name := {}
	for row: Array in FmTownsKeyboardBody.KEYS:
		for b: VRButton in keys.key_buttons():
			if int(b.get_meta(UnitKeyboard.KEY_META)) == int(row[2]):
				by_name[str(row[0])] = b
	var missed := _unreached(by_name.values(), [Vector3(0, 0.55, 0.25), Vector3(0, 0.3, 0.52), Vector3(-0.25, 0.4, 0.4), Vector3(0.25, 0.4, 0.4)])
	_ok(by_name.size() == 117 and missed.is_empty(), "keyboard/each is taken by the desktop pointer aimed at its cap, high, low and from the sides", str(missed).left(400))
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
	var jack := sys.lead_socket("fmtowns_keyboard_plug")
	_ok(jack != null and sys.to_local(jack.global_position).distance_to(Vector3(-0.0512, 0.0221, 0.2)) < 0.0005
		and jack.global_basis.z.dot(sys.global_basis.z) > 0.999, "keyboard/KEYBOARD is on the computer's front, facing out")
	jack.pick_up_object(unit.get_lead().plug)
	await _wait(10)
	_ok(unit.get_host() == sys, "keyboard/its plug there joins it to the computer")
	var want := CODES.duplicate()
	want.erase("Cancel")
	for i in 10:
		want["KP%d" % i] = 256 + i
		want["Digit%d" % i] = 48 + i
	for i in 15:
		want["PF%d" % (i + 1)] = 282 + i
	for i in 26:
		want[char(65 + i)] = 97 + i
	var wrong: Array = []
	for name_: String in want:
		sent.clear()
		if by_name.has(name_):
			_poke(by_name[name_], true)
			_poke(by_name[name_], false)
			for i in 20:
				await _secs(0.05)
				if sent.size() >= 2:
					break
		if sent != [[want[name_], true], [want[name_], false]]:
			wrong.append([name_, sent.duplicate()])
	_ok(want.size() + DUMB_KEYS.size() == 117 and wrong.is_empty(), "keyboard/each sends what the core reads for it", str([want.size(), wrong]).left(400))
	sent.clear()
	var moved: Array = []
	for name_: String in DUMB_KEYS:
		var b := by_name[name_] as VRButton
		var code := int(b.get_meta(UnitKeyboard.KEY_META))
		_poke(b, true)
		await _secs(0.08)
		if keys.cap_rest(code).y - keys.cap_of(code).position.y < 0.003:
			moved.append(name_)
		_poke(b, false)
		await _secs(0.1)
	_ok(sent.is_empty() and moved.is_empty(), "keyboard/thirteen the core has no name for move, and send nothing", str([sent, moved]))
	for code: int in [61, 39, 305, 293, 310]:
		sys.call("_core_key", code, true)
		sys.call("_core_key", code, false)
	_eq(sent, [[94, true], [94, false], [58, true], [58, false], [306, true], [306, false], [293, true], [293, false]],
		"keyboard/a real keyboard's = and ' are the keys that stand there, its right Ctrl is CTRL, and a key the machine lacks is not sent")
	sys.is_powered_on = false
	await _clear()


# ── pads/ ─────────────────────────────────────────────────────────────────────

func _pads() -> void:
	var sys := await _computer()
	var model := sys.get_model() as RetroSystemModelFmTowns20F
	var ports := sys.controller_ports()
	var pad := await _put(PAD.instantiate() as Node3D, Vector3(-0.4, 1, 0.4)) as FmTownsPad
	var mouse := await _put(MOUSE.instantiate() as Node3D, Vector3(0.4, 1, 0.4)) as FmTownsMouse
	_eq([model.get_controller_port_count(), Connectors.of(pad), Connectors.of(mouse)], [2, "fmtowns_controller", "fmtowns_controller"], "pads/two ports, of their own kind")
	sys.restore_controller_plug(0, pad.get("_cable_plug"))
	sys.restore_controller_plug(1, mouse.get("_cable_plug"))
	await _secs(0.4)
	_ok(ports.controllers[0] == pad and ports.controllers[1] == mouse, "pads/a pad seats in 1 and the mouse in 2")
	_eq(Array(RetroSystem.device_names_of(pad)), ["Original gamepad"], "pads/the pad goes to the core by its name")
	_eq([ports.device_port_for(RetroSystem.RETRO_DEVICE_MOUSE, 1, 0), ports.device_port_for(RetroSystem.RETRO_DEVICE_MOUSE, 0, 0), ports.device_port_for(RetroSystem.RETRO_DEVICE_JOYPAD, 1, 1)],
		[1, 0, 1], "pads/the core is told of a mouse on the port it is in")
	var got: Array = []
	sys.core_mouse_sink = func(port: int, dx: int, dy: int, buttons: int) -> void: got.append([port, dx, dy, buttons])
	sys.is_powered_on = true
	sys.call("_core_mouse", 0, 3, 4, RetroMouse.MOUSE_BTN_MIDDLE)
	_eq(got, [[0, 3, 4, 0]], "pads/a real mouse's middle button is not sent")
	sys.is_powered_on = false
	var names: Array = pad.get("_anim").buttons.map(func(b: Dictionary) -> String: return str((b["node"] as Node).name))
	_eq(names, ["ButtonB", "ButtonA", "ButtonSelect", "ButtonRun"], "pads/the pad's four buttons and its pad move")
	_ok(not (pad.get("_anim").dpad as Dictionary).is_empty(), "pads/and its direction pad")
	await _clear()


# ── monitor/ ──────────────────────────────────────────────────────────────────

func _screen(kind: String, at: Vector3) -> RetroTV:
	var tv := TV.instantiate() as RetroTV
	tv.tv_model = kind
	return await _put(tv, at) as RetroTV


func _wire(lead: Node3D, sys: RetroSystem, tv: RetroTV, jack: String) -> void:
	(sys.get_node("FmTownsRgbOut") as XRToolsSnapZone).pick_up_object(lead.get_node("PlugA0"))
	CompositeCable.port_named(tv, jack).pick_up_object(lead.get_node("PlugB0"))
	await _secs(0.8)


func _monitor() -> void:
	var sys := await _computer()
	var tv := await _screen("fmtowns_monitor", Vector3(0, 1.4, -0.7))
	_eq([Array(tv.available_sources()), tv.current_source], [[RetroTV.Source.FMTOWNS_RGB], RetroTV.Source.FMTOWNS_RGB], "monitor/its one input is the FM TOWNS'")
	var lead := await _put(RGB_LEAD.instantiate() as Node3D, Vector3(0.4, 1.2, -0.3))
	await _wire(lead, sys, tv, "FmTownsRgbIn")
	_ok(sys.sends_video_to(tv), "monitor/the picture is on it by the RGB lead")
	var plug := lead.get_node("PlugA0") as Node3D
	_ok(sys.to_local(plug.global_position).distance_to(Vector3(-0.0491, 0.2649, -0.1976)) < 0.001, "monitor/the plug in ANALOG RGB", str(sys.to_local(plug.global_position)))
	_ok(absf((sys.global_basis.inverse() * plug.global_basis.y).dot(Vector3.RIGHT)) > 0.999, "monitor/standing on end")
	var missed := _unreached([tv.shell().power_button])
	_ok(missed.is_empty(), "monitor/its POWER is taken by the desktop pointer", str(missed))
	var model := sys.get_model() as RetroSystemModelFmTowns20F
	var gate: Dictionary = model.audio_gate()
	_eq(gate.get("gated"), true, "monitor/the sound stays with the computer's own loudspeaker")
	var phonos: Array = sys.find_children("*", "RcaPort", true, false).filter(func(p: Node) -> bool:
		return sys.to_local((p as Node3D).global_position).distance_to(Vector3(-0.0261, 0.041, -0.1982)) < 0.012)
	_eq(phonos.size(), 2, "monitor/AUDIO OUT is two phonos on its back")
	var other := await _screen("crt_plain", Vector3(1.4, 1.4, -0.6))
	lead.queue_free()
	await _wait(5)
	var vga := await _put(VGA_LEAD.instantiate() as Node3D, Vector3(0.6, 1.2, -0.3))
	await _wire(vga, sys, other, "VgaPort")
	_ok(sys.sends_video_to(other) and not sys.sends_video_to(tv), "monitor/another set takes it by VGA")
	await _clear()


# ── desk/ ─────────────────────────────────────────────────────────────────────

## The set as it is used, every lead in and a disk in the drive: each control from a player's own eyes.
func _desk() -> void:
	var sys := await _computer()
	var model := sys.get_model() as RetroSystemModelFmTowns20F
	var unit := await _board(Vector3(0.05, 1.02, 0.45))
	sys.build_lead_sockets()
	sys.lead_socket("fmtowns_keyboard_plug").pick_up_object(unit.get_lead().plug)
	model.floppy_zone().pick_up_object(await _disk("Desk.d88"))
	var pad := await _put(PAD.instantiate() as Node3D, Vector3(-0.35, 1.02, 0.45)) as FmTownsPad
	sys.restore_controller_plug(0, pad.get("_cable_plug"))
	var mouse := await _put(MOUSE.instantiate() as Node3D, Vector3(0.36, 1.0, 0.45)) as FmTownsMouse
	sys.restore_controller_plug(1, mouse.get("_cable_plug"))
	var tv := await _screen("fmtowns_monitor", Vector3(0.38, 1.17, 0.0))
	await _wire(await _put(RGB_LEAD.instantiate() as Node3D, Vector3(0.2, 1.3, -0.5)), sys, tv, "FmTownsRgbIn")
	await _secs(1.0)
	var controls: Array = [sys.get_node("PowerButton"), sys.get_node("EjectButton"), model.drive_eject_button(), tv.shell().power_button]
	controls.append_array(model.volume_buttons())
	controls.append_array(unit.find_children("*", "VRButton", true, false))
	var missed: Array = []
	for eye: Vector3 in [Vector3(0.05, 1.55, 1.05), Vector3(0.05, 1.9, 1.1), Vector3(-0.35, 1.6, 0.95), Vector3(0.45, 1.6, 0.95)]:
		for c: Variant in controls:
			var way := eye - (c as Node3D).global_position
			var got := _aimed((c as Node3D).global_position, way)
			if got != c:
				missed.append([(c as Node).name, eye, got])
	_ok(controls.size() > 120 and missed.is_empty(), "desk/every key, button and switch of the set, from four places at the desk", str([controls.size(), missed]).left(900))
	_ok(_aimed(pad.global_position, Vector3(0, 0.5, 0.4)) == pad and _aimed(mouse.global_position + Vector3.UP * 0.012, Vector3(0, 0.5, 0.4)) == mouse,
		"desk/the pad and the mouse are picked up from it", str([_aimed(pad.global_position, Vector3(0, 0.5, 0.4)), _aimed(mouse.global_position + Vector3.UP * 0.012, Vector3(0, 0.5, 0.4))]))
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
	var unit := await _board(Vector3(0, 1, 0.5))
	sys.build_lead_sockets()
	sys.lead_socket("fmtowns_keyboard_plug").pick_up_object(unit.get_lead().plug)
	(sys.get_model() as RetroSystemModelFmTowns20F).floppy_zone().pick_up_object(await _disk("B.d88"))
	var pad := await _put(PAD.instantiate() as Node3D, Vector3(-0.4, 1, 0.4)) as FmTownsPad
	sys.restore_controller_plug(0, pad.get("_cable_plug"))
	var mouse := await _put(MOUSE.instantiate() as Node3D, Vector3(0.4, 1, 0.4)) as FmTownsMouse
	sys.restore_controller_plug(1, mouse.get("_cable_plug"))
	var tv := await _screen("fmtowns_monitor", Vector3(0, 1.4, -0.8))
	var lead := await _put(RGB_LEAD.instantiate() as Node3D, Vector3(0.4, 1.2, -0.3))
	await _wire(lead, sys, tv, "FmTownsRgbIn")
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
	_ok(back != null and back.get_model() is RetroSystemModelFmTowns20F and screen != null and screen.tv_model == "fmtowns_monitor",
		"save/the computer and its monitor come back")
	if back != null and screen != null:
		_eq(back.rom_path, "/roms/fmtowns/B.d88", "save/with its disk")
		_ok((back.get_model() as RetroSystemModelFmTowns20F).floppy_zone().picked_up_object != null, "save/in drive 0")
		_eq(back.expansion_ids(), ["fmtowns_keyboard"], "save/the keyboard on its lead")
		_ok(back.controller_ports().controllers[0] is FmTownsPad and back.controller_ports().controllers[1] is FmTownsMouse, "save/the pad and the mouse in their ports")
		_ok(back.sends_video_to(screen), "save/and the picture on the monitor")
	saves.delete_slot("a")
	await _clear()
	ground.queue_free()
