## n64_mouse_tests -- the Nintendo 64 Mouse (NUS-017, N64Mouse): its shape, the port it fits, what the
## core is told, the warning for a core with no mouse, its row on the N64's card and its save entry.
##
##     "$godot" --headless --path RetroXR res://Tests/n64_mouse_tests.tscn
##
## No core runs. What parallel_n64 or mupen64plus-next then tells the game needs a core and content.
extends "res://Tests/test_suite.gd"

const MOUSE_SCENE := preload("res://Scenes/Objects/peripherals/n64_mouse.tscn")
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")


func _ready() -> void:
	suite_tag = "n64mouse"
	get_tree().create_timer(60.0).timeout.connect(func() -> void:
		print("[n64mouse] FAIL  timed out")
		get_tree().quit(1))
	await _shape()
	await _port()
	await _unread()
	_catalog()
	await _persist()
	_finish()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _mouse() -> N64Mouse:
	var m := MOUSE_SCENE.instantiate() as N64Mouse
	m.freeze = true
	add_child(m)
	await _frames(3)
	return m


func _machine(systemid: String) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = systemid
	sys.freeze = true
	add_child(sys)
	await _frames(6)
	return sys


func _shape() -> void:
	var m := await _mouse()
	var body := m.get_node_or_null("MouseVisual/Model/Body") as MeshInstance3D
	_ok(body != null, "shape/the stand-in has a body")
	if body != null:
		var box: AABB = body.transform * body.mesh.get_aabb()
		_ok(box.size.is_equal_approx(Vector3(0.058, 0.032, 0.1098)), "shape/at the real mouse's size", str(box.size))
		_ok(box.position.y >= 0.0 and box.end.y < 0.034, "shape/standing on the desk", str(box))
		# The hump is behind the keys: the shell is taller over the palm's half than at the cord's end.
		var arrays := body.mesh.surface_get_arrays(0)
		var tall := Vector3.ZERO
		for v: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			var at: Vector3 = body.transform * v
			if at.y > tall.y:
				tall = at
		_ok(tall.z > -0.01, "shape/its hump toward the palm (+Z), not over the keys", str(tall))
	for key: String in ["LeftButton", "RightButton"]:
		var mi := m.get_node_or_null("MouseVisual/Model/" + key) as MeshInstance3D
		_ok(mi != null and signf(mi.position.x) == (-1.0 if key == "LeftButton" else 1.0) and mi.position.z < 0.0,
			"shape/%s on its side, at the cord's end" % key)
	_eq(m._anim_btns.size(), 2, "shape/both keys are found to press, and no wheel")
	var pressed := m._button_pose(m._anim_btns[0], 1.0)
	var rest: Transform3D = m._anim_btns[0]["rest"]
	_ok(is_equal_approx(rest.origin.y - pressed.origin.y, N64Mouse.TRAVEL), "shape/a key goes straight down by its travel")
	m._phys_buttons = RetroMouse.MOUSE_BTN_LEFT | RetroMouse.MOUSE_BTN_RIGHT | RetroMouse.MOUSE_BTN_MIDDLE
	_eq(m._poll_buttons(), RetroMouse.MOUSE_BTN_LEFT | RetroMouse.MOUSE_BTN_RIGHT, "shape/a middle button is never reported")
	m.queue_free()
	await _frames(2)


func _port() -> void:
	var n64 := await _machine("n64")
	var snes := await _machine("snes")
	var m := await _mouse()
	var plug := m._cable_plug
	_ok(plug != null and plug.device_type == RetroSystem.RETRO_DEVICE_MOUSE, "port/its plug carries a mouse")
	_ok(n64._ports.accepts_plug(plug), "port/an N64 controller port takes it")
	_ok(not snes._ports.accepts_plug(plug), "port/a Super Nintendo's does not")
	m.restore_port_connection(n64, 1)
	await _frames(3)
	_ok(n64.get_port_controllers()[1] == m, "port/the console holds it in socket 2")
	_ok(m.get_connected_system() == n64 and m.get_port_index() == 1, "port/and it knows")
	_eq(n64._ports.libretro_port_for(m.device_type, 1), 1, "port/it drives the port it is in, not the first")
	_ok(n64._ports.claims_port_device(m.device_type), "port/and the core is told of it")
	m.queue_free()
	n64.queue_free()
	snes.queue_free()
	await _frames(3)


## The cores' own lists, as GetControllerInfo gives them.
func _info(names: Dictionary) -> Array:
	var out: Array = []
	for port in 4:
		var list: Array = []
		for key: String in names:
			list.append({"name": key, "id": int(names[key])})
		out.append({"port": port, "controllers": list, "current_id": 1})
	return out


func _unread() -> void:
	var n64 := await _machine("n64")
	var m := await _mouse()
	var parallel := _info({"Controller": 1, "Mouse": 2, "RetroPad": 1})
	var fork_v10 := _info({"Controller": 1, "RetroPad": 1, "Voice Recognition Unit": 257})
	n64._ports.controller_info = fork_v10
	_eq(n64.n64_mouse_unread_port(), -1, "unread/no mouse plugged in, nothing to say")
	m.restore_port_connection(n64, 1)
	await _frames(3)
	_eq(n64.n64_mouse_unread_port(), 1, "unread/a core that lists no mouse is named with its port")
	n64._ports.controller_info = parallel
	_eq(n64.n64_mouse_unread_port(), -1, "unread/one that lists a mouse is not")
	_eq(n64._ports.core_device_id(m.device_type, 1), 2, "unread/and is told RETRO_DEVICE_MOUSE")
	n64._ports.controller_info = []
	_eq(n64.n64_mouse_unread_port(), -1, "unread/nor one that lists nothing at all")
	m.queue_free()
	n64.queue_free()
	await _frames(3)


func _catalog() -> void:
	var found := false
	for row: Variant in SpawnCatalog.items_for("n64"):
		if SpawnCatalog.spawn_token("n64", row as Dictionary) == "n64_mouse":
			found = true
	_ok(found, "catalog/the N64's card offers it")
	_ok(ScenePersistence._is_known_type("n64_mouse"), "catalog/and a room can load it")


func _persist() -> void:
	const SLOT := "__n64mouse_selftest"
	var slot_file := "user://scenes/arcade/%s.json" % SLOT
	get_tree().current_scene = self
	var n64 := await _machine("n64")
	n64.add_to_group("spawned")
	var m := await _mouse()
	m.sensitivity = 1800.0
	m.restore_port_connection(n64, 1)
	await _frames(3)
	var sp := ScenePersistence.new("arcade")
	_ok(sp.save_slot(self, SLOT), "persist/the room saves")
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(slot_file))
	var types: Array = []
	if raw is Dictionary:
		for o: Dictionary in (raw as Dictionary).get("objects", []):
			types.append(str(o.get("type", "")))
	_ok("n64_mouse" in types and not "retro_mouse" in types, "persist/as an N64 mouse, not the plain one", str(types))
	sp.clear_scene(self)
	for i in 20:
		await get_tree().physics_frame
	await sp.load_slot_async(self, SLOT)
	for i in 40:
		await get_tree().physics_frame
	var back: N64Mouse = null
	for n in get_tree().get_nodes_in_group("spawned"):
		if n is N64Mouse:
			back = n as N64Mouse
	_ok(back != null and is_equal_approx(back.sensitivity, 1800.0), "persist/it comes back with its setting")
	_ok(back != null and back.get_port_index() == 1 and back.get_connected_system() != null, "persist/and in socket 2")
	sp.clear_scene(self)
	sp.delete_slot(SLOT)
	await _frames(3)
