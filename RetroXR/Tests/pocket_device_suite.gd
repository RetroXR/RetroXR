## PocketDeviceSuite — what the suites of the TI-83, the NC1020 and the MORAL i9 share (RetroSystemModelPocketDevice).
## No scene beside it: it is not a suite.
extends "res://Tests/test_suite.gd"

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")


## Stands in for the machine: what its model says to the core.
class StubHost extends Node3D:
	var is_powered_on := true
	var touches: Array = []
	var codes: Array = []
	var toggles := 0
	var volume := -1.0
	var device := -1

	func feed_touch_point(_port: int, _index: int, uv: Vector2, pressed: bool) -> void:
		touches.append([uv, pressed])

	func _core_key(code: int, down: bool) -> void:
		codes.append([code, down])

	func toggle_power() -> void:
		toggles += 1
		is_powered_on = not is_powered_on

	func set_audio_volume(v: float) -> void:
		volume = v

	func set_controller_port_device(_port: int, what: int) -> void:
		device = what


var _only := ""
var _spawned: Array[Node] = []


## Runs [[name, Callable], ...]; `--only=` picks by the name's start.
func _run(tag: String, groups: Array) -> void:
	suite_tag = tag
	get_tree().current_scene = self
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[%s] TIMEOUT" % tag)
		get_tree().quit(1))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			_only = arg.split("=")[1]
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.6, 2)
	add_child(cam)
	cam.current = true
	for c: Array in groups:
		if not _only.is_empty() and not String(c[0]).begins_with(_only):
			continue
		await (c[1] as Callable).call()
		await _clear()
	_finish()


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame


func _clear() -> void:
	for n in _spawned + get_tree().get_nodes_in_group("spawned"):
		if is_instance_valid(n) and not (n as Node).is_queued_for_deletion():
			(n as Node).queue_free()
	_spawned.clear()
	await _wait(4)


func _machine(systemid: String) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = systemid
	sys.freeze = true
	sys.position = Vector3(_spawned.size() * 2.0, 1, 0)
	add_child(sys)
	sys.add_to_group("spawned")
	_spawned.append(sys)
	await _wait(20)
	return sys


## The spawn token's object, frozen in the air.
func _object(token: String) -> Node3D:
	var obj := ScenePersistence.instantiate(token)
	if obj == null:
		return null
	if obj is RigidBody3D:
		(obj as RigidBody3D).freeze = true
	obj.position = Vector3(_spawned.size() * 2.0, 3, 0)
	add_child(obj)
	obj.add_to_group("spawned")
	_spawned.append(obj)
	for plug: Node in obj.find_children("Plug?0", "RigidBody3D", false, false):
		(plug as RigidBody3D).freeze = true
	await _wait(6)
	return obj


func _stand(id: String) -> ConsoleStand:
	var stand := (load("res://Scenes/Objects/stands/console_stand.tscn") as PackedScene).instantiate() as ConsoleStand
	stand.stand_id = id
	stand.freeze = true
	stand.position = Vector3(0, 3, 2)
	add_child(stand)
	_spawned.append(stand)
	await _wait(4)
	return stand


## The model talks to a stand-in from here on.
func _stub(sys: RetroSystem) -> StubHost:
	var model := sys.get_model() as RetroSystemModelPocketDevice
	sys.set_process(false)
	sys.get_node("HandheldInput").set_process(false)
	var host := StubHost.new()
	host.name = "Stub"
	add_child(host)
	_spawned.append(host)
	model._host = host
	return host


## A finger on a key and off it again, long enough for its cap to go in; how far in it went, in meters.
func _tap(model: RetroSystemModelPocketDevice, key_name: String) -> float:
	var key: Dictionary = model.keys[key_name]
	var node := key["node"] as Node3D
	var rest := node.transform
	(key["button"] as VRButton).button_pressed.emit()
	var most := 0.0
	var until := Time.get_ticks_msec() + int(RetroSystemModelPocketDevice.TAP_S * 1000.0) + 120
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		most = maxf(most, node.position.distance_to(rest.origin)
			+ node.basis.x.distance_to(rest.basis.x) * 0.01)
	return most


func _card(systemid: String) -> RetroCartridge:
	var cart := CART_SCENE.instantiate() as RetroCartridge
	cart.systemid = systemid
	cart.position = Vector3(0, 3, 0)
	add_child(cart)
	cart.add_to_group("spawned")
	_spawned.append(cart)
	return cart


## The machine's parts that draw, in its model's own frame.
func _drawn(model: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var into := model.global_transform.affine_inverse()
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree() or mi.mesh == null or not model.get_node("Shell").is_ancestor_of(mi):
			continue
		# By its points: a lid's box, drawn open and turned shut, is larger than the lid.
		for v in mi.mesh.get_faces():
			var at := into * mi.global_transform * v
			out = AABB(at, Vector3.ZERO) if first else out.expand(at)
			first = false
	return out


## Whether the plug of one lead seats in a socket, as the two say.
func _fits(plug: Node, port: Port) -> bool:
	return plug != null and port != null and plug.is_in_group(port.snap_require)


## Every row a card must offer, by spawn token.
func _offered(systemid: String, tokens: Array) -> void:
	var have: Array = SpawnCatalog.items_for(systemid).map(func(i: Dictionary) -> String: return str(i.get("spawn", "")))
	for token: String in tokens:
		_ok(have.has(token), "tables/its card offers %s" % token, str(have))


func _saved_again(node: Node3D) -> Dictionary:
	return ScenePersistence.new()._serialize_node(node, 1, {node: 1})
