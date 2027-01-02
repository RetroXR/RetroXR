## The console makers' own mice (ConsoleMouse), one class for eleven of them.
##
##     "$godot" --headless --path RetroXR res://Tests/console_mouse_tests.tscn
##
## card/    each platform's card offers its own, and no other's.
## shell/   every kind: its keys, its collision box, its cord, and what each key sends.
## port/    each seats in its own console and is announced by the name the core has for it.
## select/  the PC Engine's SELECT goes out as the joypad's.
## save/    a saved room brings back each kind.
##
## Exits 0 when everything passes, 1 otherwise.
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 92
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const MOUSE := preload("res://Scenes/Objects/peripherals/console_mouse.tscn")
const ROOM := "__console_mouse_tests"
const CARDS := {"dreamcast": ["dreamcast"], "saturn": ["saturn", "saturn_white"], "genesis": ["megamouse", "segamouse"], "psx": ["psx"],
	"ps2": ["ps2"], "tg16": ["pcengine"], "supergrafx": ["pcengine"], "pcfx": ["pcfx"], "3do": ["3do"],
	"loopy": ["loopy"]}
## What each core lists on a port (its own controller info), and the id the mouse must be given.
const LISTS := {
	"dreamcast": [["Controller", 1], ["Mouse", 2], ["Keyboard", 3]],
	"saturn": [["Control Pad", 1], ["Mouse", 0x102], ["Saturn Keyboard", 0x103]],
	"genesis": [["Joypad Auto", 1], ["MD Mouse", 2], ["MD Lightgun", 4]],
	"psx": [["standard", 1], ["analog", 5], ["mouse", 0x102]],
	"tg16": [["PCE Joypad", 1], ["PCE Mouse", 2]],
	"pcfx": [["PCFX Joypad", 1], ["PCFX Mouse", 2]],
	"3do": [["3DO Joypad", 1], ["3DO Mouse", 2]],
	# Gloopy lists its pad alone: its mouse is an option's (RetroSystem.loopy_mouse_in), and the plain id does.
	"loopy": [["Loopy Gamepad", 1]]}

var _spawned: Array = []


func _ready() -> void:
	suite_tag = "console_mouse"
	get_tree().create_timer(200.0).timeout.connect(func() -> void:
		print("[console_mouse] FAIL  timed out")
		get_tree().quit(1))
	_card()
	await _shell()
	await _port()
	await _select()
	await _saved_room()
	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _put(node: Node3D, at: Vector3) -> Node3D:
	node.position = at
	if node is RigidBody3D:
		(node as RigidBody3D).freeze = true
	add_child(node)
	_spawned.append(node)
	await _wait(4)
	return node


func _clear() -> void:
	for n: Variant in _spawned:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_spawned.clear()
	await _wait(20)


func _mouse(kind: String, at := Vector3(0.4, 1.0, 0.4)) -> ConsoleMouse:
	var mouse := MOUSE.instantiate() as ConsoleMouse
	mouse.kind = kind
	return await _put(mouse, at) as ConsoleMouse


func _console(systemid: String) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = systemid
	sys.core_start_stand_in = func() -> void: pass
	return await _put(sys, Vector3(0, 1, 0)) as RetroSystem


func _card() -> void:
	for systemid: String in CARDS:
		var got: Array = []
		for row: Dictionary in SpawnCatalog.items_for(systemid):
			if str(row.get("spawn", "")).begins_with(ConsoleMouse.SPAWN_PREFIX):
				got.append(str(row["spawn"]).substr(ConsoleMouse.SPAWN_PREFIX.length()))
		_eq(got, CARDS[systemid], "card/%s offers its own" % systemid)
	_eq(SpawnCatalog.items_for("snes").filter(func(r: Dictionary) -> bool:
		return str(r.get("spawn", "")).begins_with(ConsoleMouse.SPAWN_PREFIX)).size(), 0, "card/the Super NES offers none of them")


func _shell() -> void:
	for kind: String in ConsoleMouse.kinds():
		var mouse := await _mouse(kind)
		var keys: Array = mouse.spec()["keys"]
		var box := (mouse.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
		var body := mouse.call("_find_button", "Body") as MeshInstance3D
		var size := body.get_aabb().size
		_ok(absf(size.x - box.size.x) < 0.003 and absf(size.y - box.size.y) < 0.003 and size.z < box.size.z + 0.002,
			"shell/%s: the body fills its collision box" % kind, "%s in %s" % [size, box.size])
		var lost: Array = []
		var wrong: Array = []
		var anims: Array = mouse.get("_anim_btns")
		for k: Dictionary in keys:
			var cap := mouse.call("_find_button", k["name"]) as MeshInstance3D
			if cap == null:
				lost.append(k["name"])
				continue
			var mine := anims.filter(func(e: Dictionary) -> bool: return e["node"] == cap)
			if mine.size() != 1 or int(mine[0]["bit"]) != int(k["bit"]):
				wrong.append([k["name"], "bit"])
			var rest: Vector3 = cap.get_aabb().get_center()
			var way: Vector3 = (mouse.call("_button_pose", mine[0], 1.0) as Transform3D) * rest - cap.transform * rest
			var into: Vector3 = k.get("sink", Vector3.DOWN)
			if way.length() < 0.00008 or way.length() > 0.0015 or way.dot(into) <= 0.0:
				wrong.append([k["name"], way])
		_eq([lost, wrong], [[], []], "shell/%s: every button is there, sends its bit and goes in" % kind)
		var out := mouse.get_node("MouseVisual/CableAttachPoint") as Node3D
		_ok(out.position.z < body.get_aabb().position.z + 0.012, "shell/%s: the cord leaves the front" % kind, str(out.position))
		_ok(is_instance_valid(mouse.cable_instance()) and (mouse.get("_cable_plug") as ControllerPlug).cable_anchor.z < 0.0,
			"shell/%s: a plug on its cord, the cord out of its back" % kind)
		await _clear()


func _port() -> void:
	for kind: String in ConsoleMouse.kinds():
		var mouse := await _mouse(kind)
		var sys := await _console(mouse.systemid)
		var ports := sys.controller_ports()
		var plug: ControllerPlug = mouse.get("_cable_plug")
		if kind == "ps2":
			_ok(ports.usb_zones.size() == 2 and Connectors.of(mouse) == Connectors.USB_A, "port/ps2: USB, and the console has two sockets")
			sys.restore_controller_plug(RetroSystem.USB_SLOT_BASE + 1, plug)
			await _secs(0.4)
			_ok(ports.usb_controllers[1] == mouse, "port/ps2: it seats in the second")
			_eq(mouse.get_port_index(), 1, "port/ps2: and reports there")
			await _clear()
			continue
		_eq(Connectors.of(mouse), str(Connectors.CONTROLLER_PORTS.get(mouse.systemid, mouse.systemid + "_controller")),
			"port/%s: the plug is the console's" % kind)
		sys.restore_controller_plug(0, plug)
		await _secs(0.4)
		_ok(ports.controllers[0] == mouse and mouse.get_port_index() == 0, "port/%s: it seats" % kind)
		var list: Array = []
		for row: Array in LISTS[mouse.systemid]:
			list.append({"name": row[0], "id": row[1]})
		ports.controller_info = [{"port": 0, "controllers": list}]
		var mice := (LISTS[mouse.systemid] as Array).filter(func(r: Array) -> bool: return str(r[0]).to_lower().contains("mouse"))
		var want: int = mice[0][1] if not mice.is_empty() else RetroMouse.RETRO_DEVICE_MOUSE
		_eq(ports.core_device_id(RetroMouse.RETRO_DEVICE_MOUSE, 0, RetroSystem.device_names_of(plug)), want,
			"port/%s: the core is told of its mouse" % kind)
		await _clear()


func _select() -> void:
	var mouse := await _mouse("pcengine")
	mouse.feed_physical(0, 0, RetroMouse.MOUSE_BTN_LEFT | RetroMouse.MOUSE_BTN_MIDDLE)
	_eq(mouse.call("_poll_buttons"), RetroMouse.MOUSE_BTN_LEFT | RetroMouse.MOUSE_BTN_MIDDLE, "select/a real mouse's middle button is RUN")
	_eq(ConsoleMouse.PAD_SELECT & (RetroMouse.MOUSE_BTN_LEFT | RetroMouse.MOUSE_BTN_RIGHT | RetroMouse.MOUSE_BTN_MIDDLE), 0,
		"select/SELECT is no mouse button")
	await _clear()
	var two := await _mouse("psx")
	two.feed_physical(0, 0, RetroMouse.MOUSE_BTN_RIGHT | RetroMouse.MOUSE_BTN_MIDDLE)
	_eq(two.call("_poll_buttons"), RetroMouse.MOUSE_BTN_RIGHT, "select/a two-button mouse has no middle one")
	await _clear()


func _saved_room() -> void:
	var at := -1.0
	for kind: String in ConsoleMouse.kinds():
		await _mouse(kind, Vector3(at, 1.0, 0.4))
		at += 0.25
	var saves := ScenePersistence.new(ROOM)
	saves.save_slot(self, "a")
	ScenePersistence.flush_pending_writes()
	await _wait(10)
	await _clear()
	saves.load_slot_async(self, "a")
	await _secs(6.0)
	var back: Array = []
	for n: Node in get_tree().get_nodes_in_group("spawned"):
		_spawned.append(n)
		if n is ConsoleMouse:
			back.append((n as ConsoleMouse).kind)
	back.sort()
	var want := ConsoleMouse.kinds()
	want.sort()
	_eq(back, want, "save/every kind comes back as itself")
	saves.delete_slot("a")
	await _clear()
