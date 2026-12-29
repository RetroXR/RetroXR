## Samba de Amigo's maracas (DreamcastMaracas): the bar, the two maracas it builds, and the one frame it sends.
##
##     "$godot" --headless --path RetroXR res://Tests/dreamcast_maracas_tests.tscn
##
## set/   the card, the three bodies, their cords and sensor boxes, and that they go together.
## place/ where a maraca is becomes a stick.
## hand/  a maraca in a hand: its shake, its button, its place, and the other one lost.
## pad/   a keyboard's or a pad's map plays both.
## port/  the core is told what it is; no memory unit slot.
## save/  a saved room brings back the set where it lay.
extends "res://Tests/test_suite.gd"

const SET := preload("res://Scenes/Objects/controllers/dreamcast_maracas.tscn")
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const ROOM := "__dreamcast_maracas_tests"
const B := 1 << ControllerBindings.JOYPAD_B
const A := 1 << ControllerBindings.JOYPAD_A
const X := 1 << ControllerBindings.JOYPAD_X
const START := 1 << ControllerBindings.JOYPAD_START
const L := 1 << ControllerBindings.JOYPAD_L
const R := 1 << ControllerBindings.JOYPAD_R

var _ctrl: XRController3D
var _tracker: XRControllerTracker


func _ready() -> void:
	suite_tag = "dreamcast_maracas"
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[dreamcast_maracas] FAIL  timed out")
		get_tree().quit(1))
	_ctrl = XRController3D.new()
	_ctrl.tracker = &"right_hand"
	add_child(_ctrl)
	_tracker = XRControllerTracker.new()
	_tracker.name = &"right_hand"
	XRServer.add_tracker(_tracker)
	_place()
	await _set_and_port()
	await _saved_room()
	XRServer.remove_tracker(_tracker)
	_finish()


func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _place() -> void:
	var head := Vector3(0, 1.6, 0)
	var f := Vector3.FORWARD
	_ok(DreamcastMaracas.place_of(Vector3(0.5, 1.7, -0.3), head, f).is_equal_approx(Vector2(1, -1)), "place/high on the right")
	_ok(DreamcastMaracas.place_of(Vector3(-0.5, 0.9, -0.3), head, f).is_equal_approx(Vector2(-1, 1)), "place/low on the left")
	_ok(DreamcastMaracas.place_of(Vector3(0, 1.3, -0.3), head, f).length() < 0.01, "place/the chest is the middle")
	_ok(DreamcastMaracas.place_of(Vector3(3, 9, 0), head, f).is_equal_approx(Vector2(1, -1)), "place/never past the end")
	_ok(DreamcastMaracas.place_of(Vector3(0, 1.3, 0.5), head, Vector3.RIGHT).is_equal_approx(Vector2(1, 0)), "place/facing the bar, not north")


func _set_and_port() -> void:
	_eq(SpawnCatalog.items_for("dreamcast").filter(func(r: Dictionary) -> bool: return r.get("spawn", "") == "dreamcast_maracas").size(), 1, "set/its card has it once")
	var bar := SET.instantiate() as DreamcastMaracas
	bar.position = Vector3(0, 1, 0.5)
	bar.freeze = true
	add_child(bar)
	await _secs(0.5)
	var right := bar.maraca("right")
	var left := bar.maraca("left")
	_ok(right != null and left != null, "set/the bar builds two maracas")
	for m: DreamcastMaracas in [right, left]:
		m.freeze = true
		_ok(m.captive and not m.is_in_group("spawned"), "set/%s: not a thing of its own to a save" % m.role)
		var rope := m.get("_cable_rope") as VerletRope
		_ok(rope != null and bar.is_ancestor_of(rope.end_node), "set/%s: its cord ends in the bar" % m.role)
		_ok(m.get_plug() == null, "set/%s: it has no plug" % m.role)
		var box := m.get("_sensor") as Node3D
		var mid: Vector3 = rope.point_position(rope.point_count() / 2)
		_ok(box.visible and box.global_position.distance_to(mid) < 0.03, "set/%s: the sensor box rides its cord" % m.role)
		_eq((m.get("_anim") as ControlAnimator).buttons.size(), 1, "set/%s: its button is there" % m.role)
	_ok((right.get("_cable_rope") as VerletRope).end_node != (left.get("_cable_rope") as VerletRope).end_node, "set/a socket each")

	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = "dreamcast"
	sys.core_start_stand_in = func() -> void: pass
	sys.position = Vector3(1.5, 1, 0)
	sys.freeze = true
	add_child(sys)
	await _secs(0.3)
	sys.restore_controller_plug(1, bar.get_plug())
	await _secs(0.5)
	var ports := sys.controller_ports()
	_ok(ports.controllers[1] == bar, "port/it seats")
	ports.controller_info = [{"port": 0, "controllers": []}, {"port": 1, "controllers": [{"name": "Controller", "id": 1}, {"name": "Maracas", "id": 0x501}]}]
	_eq(ports.core_device_id(1, 1, RetroSystem.device_names_of(bar.get_plug())), 0x501, "port/the core is told what it is")
	_eq(bar.vmu_slot_count(), 0, "port/no slot for a memory unit")

	bar._send_joypad(B | X | L | ControllerBindings.JOYPAD_UP, 1000, -2000, 3000, 4000)
	_eq(bar.last_sent, {"btn": B | X, "alx": 1000, "aly": -2000, "arx": 3000, "ary": 4000}, "pad/its shakes, buttons and places, nothing else")
	bar._send_joypad((1 << ControllerBindings.JOYPAD_R2) | (1 << ControllerBindings.JOYPAD_L2), 0, 0, 0, 0)
	_eq(int(bar.last_sent["btn"]), A | B, "pad/the triggers shake them")

	var eye := Camera3D.new()
	add_child(eye)
	eye.make_current()
	eye.global_position = Vector3(0, 1.6, 1.8)
	right.global_position = Vector3(0.5, 1.7, 1.5)
	right.set("_holding_ctrl", _ctrl)
	await _secs(0.2)
	_eq(int(bar.last_sent["btn"]), L, "hand/the right one in a hand, still: the left one is lost")
	_ok(int(bar.last_sent["arx"]) > 30000 and int(bar.last_sent["ary"]) < -30000, "hand/its place is the right stick")
	_ok(int(bar.last_sent["alx"]) == 0, "hand/and not the left one's")
	_tracker.set_input(&"ax_button", 1.0)
	await _secs(0.1)
	_eq(int(bar.last_sent["btn"]), L | START, "hand/its button is START")
	_tracker.set_input(&"ax_button", 0.0)
	await _secs(0.1)
	var seen := [0]
	var was := [false]
	var watch := func() -> void:
		var on := (int(bar.last_sent["btn"]) & B) != 0
		if on and not was[0]:
			seen[0] += 1
		was[0] = on
	get_tree().process_frame.connect(watch)
	right._swing(0.2, 0.2)
	for g: float in [1.0, 2.5, 2.6, 2.2, 0.3]:
		right._swing(g, 0.011)
	await _secs(0.3)
	_eq(seen[0], 1, "hand/one swing is one shake")
	for i in 3:
		right._swing(2.5, 0.011)
		await _secs(0.2)
		right._swing(0.2, 0.2)
		await _secs(0.05)
	_eq(seen[0], 4, "hand/three more, three more")
	get_tree().process_frame.disconnect(watch)
	left.set("_holding_ctrl", _ctrl)
	right.set("_holding_ctrl", null)
	left.global_position = Vector3(-0.5, 0.9, 1.5)
	_tracker.set_input(&"trigger", 1.0)
	await _secs(0.2)
	_eq(int(bar.last_sent["btn"]), A | R, "hand/the left one's shake is A, and the right one is lost")
	_ok(int(bar.last_sent["alx"]) < -30000 and int(bar.last_sent["aly"]) > 30000, "hand/its place is the left stick")
	_tracker.set_input(&"trigger", 0.0)
	left.set("_holding_ctrl", null)

	bar.queue_free()
	sys.queue_free()
	eye.queue_free()
	await _secs(0.4)
	_ok(not is_instance_valid(right) and not is_instance_valid(left), "set/they go with the bar")


func _saved_room() -> void:
	var bar := SET.instantiate() as DreamcastMaracas
	bar.position = Vector3(0, 1, 0.5)
	bar.freeze = true
	add_child(bar)
	await _secs(0.4)
	bar.maraca("left").freeze = true
	bar.maraca("left").global_position = Vector3(-0.7, 1.4, 0.2)
	var saves := ScenePersistence.new(ROOM)
	saves.save_slot(self, "a")
	ScenePersistence.flush_pending_writes()
	await _secs(0.3)
	bar.queue_free()
	await _secs(0.3)
	var at := [Vector3.ZERO]
	var catcher := func(n: Node) -> void:
		if n is DreamcastMaracas:
			(n as DreamcastMaracas).freeze = true
	get_tree().node_added.connect(catcher)
	saves.load_slot_async(self, "a")
	await _secs(3.0)
	get_tree().node_added.disconnect(catcher)
	var sets := get_tree().get_nodes_in_group("spawned").filter(func(n: Node) -> bool: return n is DreamcastMaracas)
	_eq(sets.size(), 1, "save/one set comes back")
	if sets.size() == 1 and (sets[0] as DreamcastMaracas).maraca("left") != null:
		at[0] = (sets[0] as DreamcastMaracas).maraca("left").global_position
	var gone: Vector3 = at[0] - Vector3(-0.7, 1.4, 0.2)
	_ok(Vector2(gone.x, gone.z).length() < 0.05, "save/its left maraca where it lay (%s)" % at[0])
	saves.delete_slot("a")
	for n: Node in sets:
		n.queue_free()
	await _secs(0.3)
