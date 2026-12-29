## The console makers' own keyboards (ConsoleKeyboard).
##
##     "$godot" --headless --path RetroXR res://Tests/console_keyboard_tests.tscn
##
## card/   each platform's card offers its own, and no other's.
## keys/   every kind: its keys lie clear of each other on a tilted deck, each found where it is and going in.
## port/   each seats in its own console and is announced by the name the core has for it.
## type/   a key reaches the machine's one key path, with the port the core reads it on.
## dress/  a mod's caps are used where the layout names them.
## save/   a saved room brings back each kind.
##
## Exits 0 when everything passes, 1 otherwise.
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 76
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const BOARD := preload("res://Scenes/Objects/peripherals/console_keyboard.tscn")
const ROOM := "__console_keyboard_tests"
const CARDS := {"dreamcast": ["dc_us", "dc_uk", "dc_de", "dc_jp", "dc_clear"], "ps2": ["ps2_en", "ps2_jp"], "saturn": ["saturn_us", "saturn_jp"]}
const COUNTS := {"dc_us": 104, "dc_uk": 105, "dc_de": 105, "dc_jp": 92, "dc_clear": 92, "ps2_en": 103, "ps2_jp": 106, "saturn_jp": 89, "saturn_us": 104}
const JP_ONLY := ["Key_Henkan", "Key_Kana", "Key_Muhenkan", "Key_RO", "Key_Yen"]

var _spawned: Array = []


## A console that writes down the keys it is given.
class Ear extends RetroSystem:
	var heard: Array = []

	func _core_key(code: int, down: bool, _character: int = 0, port: int = -1) -> void:
		heard.append([code, down, port])


func _ready() -> void:
	suite_tag = "console_keyboard"
	get_tree().create_timer(200.0).timeout.connect(func() -> void:
		print("[console_keyboard] FAIL  timed out")
		get_tree().quit(1))
	_card()
	await _keys()
	await _port()
	await _type()
	await _dress()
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


func _board(kind: String, at := Vector3(0.4, 1.0, 0.6)) -> ConsoleKeyboard:
	var board := BOARD.instantiate() as ConsoleKeyboard
	board.kind = kind
	return await _put(board, at) as ConsoleKeyboard


func _console(systemid: String) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = systemid
	sys.core_start_stand_in = func() -> void: pass
	return await _put(sys, Vector3(0, 1, 0)) as RetroSystem


func _card() -> void:
	for systemid: String in ["dreamcast", "ps2", "saturn", "psx"]:
		var got: Array = []
		for row: Dictionary in SpawnCatalog.items_for(systemid):
			if str(row.get("spawn", "")).begins_with(ConsoleKeyboard.SPAWN_PREFIX):
				var kind := str(row["spawn"]).substr(ConsoleKeyboard.SPAWN_PREFIX.length())
				got.append(kind)
				if str(ConsoleKeyboard.KINDS[kind]["label"]) != str(row["label"]):
					got.append("another label")
		_eq(got, CARDS.get(systemid, []), "card/%s offers its own" % systemid)


## The place on the board's top where key `i` is, in the world.
func _over(board: ConsoleKeyboard, i: int) -> Vector3:
	var mid: Vector2 = (board._keys[i]["rect"] as Rect2).get_center()
	return board._key_root.to_global(Vector3(mid.x, RetroKeyboard.KEY_TOP_Y, mid.y))


func _index(board: ConsoleKeyboard, code: int) -> int:
	return int(board._key_index_by_code.get(code, -1))


func _keys() -> void:
	for kind: String in ConsoleKeyboard.kinds():
		var board := await _board(kind)
		var keys: Array = board._keys
		_eq(keys.size(), COUNTS[kind], "keys/%s: all there" % kind)
		var clash: Array = []
		var missed: Array = []
		var still: Array = []
		var silent: Array = []
		for i in keys.size():
			var key: Dictionary = keys[i]
			var cap := key["mesh"] as MeshInstance3D
			if int(key["keycode"]) == 0:
				silent.append(String(cap.name))
			for j in range(i + 1, keys.size()):
				# ENTER's box is the L's, and its corner is a neighbor's.
				if String((keys[j]["mesh"] as Node).name) != "Key_Enter" \
						and (key["rect"] as Rect2).grow(-0.0008).intersects((keys[j]["rect"] as Rect2).grow(-0.0008)):
					clash.append([cap.name, (keys[j]["mesh"] as Node).name])
			var at := board._key_root.to_local(_over(board, i))
			if board._key_at(Vector2(at.x, at.z)) != i:
				missed.append(cap.name)
			var before := cap.global_position
			board._set_cap_pressed(key, true)
			var way := cap.global_position - before
			board._set_cap_pressed(key, false)
			if absf(way.length() - float(board.spec()["travel"]) * 0.001) > 0.00001 or way.normalized().y > -0.95 \
					or not cap.global_position.is_equal_approx(before):
				still.append(cap.name)
		_eq([clash, missed], [[], []], "keys/%s: none on another, each found where it is" % kind)
		_eq(still, [], "keys/%s: each goes in its own travel and comes back" % kind)
		silent.sort()
		# The Saturn item names the key at Ro's place by its other print.
		silent = silent.map(func(n: String) -> String: return "Key_RO" if n == "Key_Underscore" else n)
		silent.sort()
		_eq(silent, JP_ONLY if kind in ["dc_jp", "dc_clear", "ps2_jp", "saturn_jp"] else [], "keys/%s: only the Japanese keys have no code" % kind)
		var out := board.get_node("CableAttachPoint") as Node3D
		var hull := ((board.get_node("CollisionShape3D") as CollisionShape3D).shape as ConvexPolygonShape3D).points
		var low := board._key_root.transform * Vector3(0, RetroKeyboard.KEY_TOP_Y, 0)
		_ok(hull.size() >= 8 and low.y > 0.02 and is_instance_valid(board.cable_instance()) and out.position.z < 0.0,
			"keys/%s: a case under them and a cord out of its back or side" % kind, str([hull.size(), low, out.position]))
		await _clear()


func _port() -> void:
	for kind: String in ["dc_us", "dc_clear"]:
		var board := await _board(kind)
		var sys := await _console("dreamcast")
		var ports := sys.controller_ports()
		var plug: ControllerPlug = board._cable_plug
		_eq(Connectors.of(board), str(Connectors.CONTROLLER_PORTS.get("dreamcast", "dreamcast_controller")), "port/%s: the plug is the console's" % kind)
		sys.restore_controller_plug(1, plug)
		await _secs(0.4)
		_ok(ports.controllers[1] == board and board.get_port_index() == 1, "port/%s: it seats" % kind)
		_ok(ports.claims_port_device(board.device_type), "port/%s: and is announced there" % kind)
		ports.controller_info = [{"port": 1, "controllers": [{"name": "Controller", "id": 1}, {"name": "Mouse", "id": 2}, {"name": "Keyboard", "id": 3}]}]
		_eq(ports.core_device_id(3, 1, RetroSystem.device_names_of(plug)), 3, "port/%s: the core is told of a keyboard" % kind)
		await _clear()
	for kind: String in ["saturn_us", "saturn_jp"]:
		var board := await _board(kind)
		var sys := await _console("saturn")
		var plug: ControllerPlug = board._cable_plug
		_eq(Connectors.of(board), str(Connectors.CONTROLLER_PORTS.get("saturn", "saturn_controller")), "port/%s: the plug is the console's" % kind)
		sys.restore_controller_plug(1, plug)
		await _secs(0.4)
		_ok(sys.controller_ports().controllers[1] == board and board.get_port_index() == 1, "port/%s: it seats" % kind)
		sys.controller_ports().controller_info = [{"port": 1, "controllers": [{"name": "Control Pad", "id": 1}, {"name": "Mouse", "id": 2}, {"name": "Keyboard", "id": 3}]}]
		_eq(sys.controller_ports().core_device_id(3, 1, RetroSystem.device_names_of(plug)), 3, "port/%s: the core is told of a keyboard" % kind)
		var cord := plug.find_child("CordPlug", true, false)
		_eq(cord != null, kind == "saturn_us", "port/%s: %s" % [kind, "its PS/2 plug is in the adaptor" if kind == "saturn_us" else "no adaptor on its own plug"])
		await _clear()
	var usb := await _board("ps2_en")
	var ps2 := await _console("ps2")
	_eq(Connectors.of(usb), Connectors.USB_A, "port/ps2: USB")
	ps2.restore_controller_plug(RetroSystem.USB_SLOT_BASE + 1, usb._cable_plug)
	await _secs(0.4)
	_ok(ps2.controller_ports().usb_controllers[1] == usb and usb.get_port_index() == 1, "port/ps2: it seats in the second USB socket")
	await _clear()


func _type() -> void:
	for row: Array in [["dc_us", 2, -1], ["ps2_en", 1, 1], ["saturn_us", 1, 1]]:
		var board := await _board(row[0])
		var ear := Ear.new()
		board._connected_system = ear
		board._port_index = row[1]
		board.pointer_press_at(_over(board, _index(board, 97)))
		board.pointer_release()
		_eq(ear.heard, [[97, true, row[2]], [97, false, row[2]]], "type/%s: A, down and up, on its port" % row[0])
		board._connected_system = null
		ear.free()
		await _clear()
	var jp := await _board("dc_jp")
	var ear := Ear.new()
	jp._connected_system = ear
	jp._port_index = 0
	for i in jp._keys.size():
		if int(jp._keys[i]["keycode"]) == 0:
			jp.pointer_press_at(_over(jp, i))
	jp.pointer_release()
	_eq(ear.heard, [], "type/a key with no code says nothing")
	jp._os_key(13, true, 0)
	var enter: Dictionary = jp._keys[_index(jp, 13)]
	_ok(bool(enter["down"]), "type/a real keyboard's ENTER moves this one's")
	jp._connected_system = null
	ear.free()
	await _clear()


func _dress() -> void:
	var board := BOARD.instantiate() as ConsoleKeyboard
	board.kind = "dc_us"
	var model := Node3D.new()
	model.position = Vector3(0, 0.001, 0)
	board.get_node("Shell").add_child(model)
	for k: Array in ConsoleKeyboardLayouts.KINDS["dc_us"]["keys"]:
		var pivot := Node3D.new()
		pivot.name = "%sPivot" % k[0]
		pivot.position = Vector3(float(k[3]), 25.0, float(k[4])) * 0.001
		model.add_child(pivot)
		var cap := MeshInstance3D.new()
		cap.name = str(k[0])
		cap.mesh = BoxMesh.new()
		pivot.add_child(cap)
	await _put(board, Vector3(0, 1, 0))
	_eq(board._keys.filter(func(k: Dictionary) -> bool: return model.is_ancestor_of(k["mesh"])).size(), 104, "dress/a mod's caps are the keys")
	_ok(board.get_node("Shell").find_child("Body", true, false) == null, "dress/and the stand-in case is not built")
	var key: Dictionary = board._keys[_index(board, 32)]
	var cap := key["mesh"] as Node3D
	var before := cap.global_position
	board._set_cap_pressed(key, true)
	var way := (cap.global_position - before).normalized()
	_ok(way.dot(-board._key_root.global_basis.y) > 0.999, "dress/a mod's cap goes straight into the deck", str(way))
	await _clear()


func _saved_room() -> void:
	var at := -1.8
	for kind: String in ConsoleKeyboard.kinds():
		await _board(kind, Vector3(at, 1.0, 0.4))
		at += 0.6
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
		if n is ConsoleKeyboard:
			back.append((n as ConsoleKeyboard).kind)
	back.sort()
	var want := ConsoleKeyboard.kinds()
	want.sort()
	_eq(back, want, "save/every kind comes back as itself")
	saves.delete_slot("a")
	await _clear()
