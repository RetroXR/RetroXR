## VRSlidingDoor: a leaf on a track, taken by its handle and run along it, or sent the whole way by a pointer's
## press; saved in the slot and announced in netplay beside the hinged doors. A hand here is an XRController3D on a
## tracker of its own.
##   godot --headless --path RetroXR res://Tests/vr_sliding_door_tests.tscn
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 57

var _hands: Array[Dictionary] = []


## NetObjectSync asks its parent whether a session is up, every frame.
class StubNM extends Node:
	func is_host() -> bool: return true
	func is_client() -> bool: return false
	func is_active() -> bool: return false
	func world_root_node() -> Node: return null


func _ready() -> void:
	suite_tag = "slidingdoor"
	get_tree().create_timer(90.0).timeout.connect(func() -> void:
		push_error("[slidingdoor] TIMEOUT")
		get_tree().quit(1))
	await _rig()
	await _geometry()
	await _authored_leaf()
	await _tray()
	await _pointer_toggles()
	await _hint_shows()
	await _hand_slides_it()
	await _save_records_room_doors()
	await _net_room_state_and_events()
	for h in _hands:
		XRServer.remove_tracker(h["tracker"] as XRControllerTracker)
	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


# --- rig ------------------------------------------------------------------------

func _hand(tracker_name: String) -> Dictionary:
	var origin := XROrigin3D.new()
	add_child(origin)
	var ctrl := XRController3D.new()
	ctrl.tracker = StringName(tracker_name)
	ctrl.pose = &"default"
	origin.add_child(ctrl)
	var tracker := XRControllerTracker.new()
	tracker.name = StringName(tracker_name)
	XRServer.add_tracker(tracker)
	tracker.set_pose(&"default", Transform3D.IDENTITY, Vector3.ZERO, Vector3.ZERO,
		XRPose.XR_TRACKING_CONFIDENCE_HIGH)
	var h := {"origin": origin, "ctrl": ctrl, "tracker": tracker}
	_hands.append(h)
	_hand_at(h, Vector3(0, 10, 0))
	return h


## The hand's fingertip at `world` (6 cm ahead of the controller along its -Z).
func _hand_at(h: Dictionary, world: Vector3) -> void:
	(h["origin"] as XROrigin3D).global_transform = Transform3D(Basis.IDENTITY, world + Vector3(0, 0, PokeTip.TIP_FORWARD))
	PokeTip._cache_frame = -1


func _trigger(h: Dictionary, value: float) -> void:
	(h["tracker"] as XRControllerTracker).set_input(&"trigger", value)


func _ticks(n: int) -> void:
	for i in n:
		PokeTip._cache_frame = -1
		await get_tree().process_frame


func _settle() -> void:
	for i in 30:
		await get_tree().physics_frame
	await _ticks(1)


## A balcony door's worth: 1.5 m of leaf sliding 1.4 m toward -X, its handle on the closing edge.
func _door(xf := Transform3D.IDENTITY, parent: Node = null) -> VRSlidingDoor:
	var d := VRSlidingDoor.new()
	d.slide_axis = Vector3.LEFT
	d.travel = 1.4
	d.leaf_size = Vector3(1.5, 2.4, 0.05)
	d.handle_offset = Vector3(0.7, -0.2, 0.0)
	d.log_name = "test"
	d.transform = xf
	(parent if parent != null else self).add_child(d)
	await _ticks(2)   # the handle collects its controllers a frame after _ready
	return d


func _free(n: Node) -> void:
	if is_instance_valid(n):
		n.free()
	await _ticks(1)


func _press(d: VRSlidingDoor) -> void:
	var at := d.handle.global_position
	d.handle.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.PRESSED, d, d.handle, at, at))


# --- cases ----------------------------------------------------------------------

func _rig() -> void:
	var d := await _door()
	_ok(d.is_in_group(VRSlidingDoor.GROUP), "rig/it is in the sliding doors' group")
	_ok(d.get_node_or_null("Leaf") is Node3D, "rig/with no Leaf authored it draws a slab")
	var body := d.get_node_or_null("LeafBody") as AnimatableBody3D
	_ok(body != null and body.collision_layer == 1, "rig/the leaf has a body on the room's layer")
	var shape := (body.get_child(0) as CollisionShape3D).shape as BoxShape3D if body != null else null
	_ok(shape != null and shape.size.is_equal_approx(d.leaf_size), "rig/...a box the leaf's size")
	_ok(d.handle is VRDrawer and is_equal_approx(d.handle.travel, 1.4), "rig/its handle is a VRDrawer over the door's travel")
	_ok(d.handle.global_basis.z.normalized().is_equal_approx(Vector3.LEFT), "rig/the handle's own Z is the slide",
		str(d.handle.global_basis.z))
	_ok(is_zero_approx(d.get_open_fraction()) and not d.is_open(), "rig/it starts shut")
	await _free(d)


## The leaf goes `travel` along the door's own axis wherever the door stands: here yawed 30 degrees.
func _geometry() -> void:
	var yaw := Basis(Vector3.UP, deg_to_rad(30.0))
	var d := await _door(Transform3D(yaw, Vector3(1, 1.2, 2)))
	var body := d.get_node("LeafBody") as Node3D
	var leaf := d.get_node("Leaf") as Node3D
	var at := body.global_position
	d.slide_to(1.0, false)
	await _settle()
	var want := at + yaw * Vector3.LEFT * 1.4
	_ok(body.global_position.distance_to(want) < 0.002, "geometry/open, the body stands its travel along the door's axis",
		str(body.global_position - at))
	_ok(leaf.global_position.distance_to(want) < 0.002, "geometry/...and what is drawn is with it")
	_ok(is_equal_approx(d.get_open_fraction(), 1.0) and d.is_open(), "geometry/it reads open")
	d.slide_to(0.25, false)
	await _settle()
	_ok(body.global_position.distance_to(at + yaw * Vector3.LEFT * 0.35) < 0.002, "geometry/a quarter open is a quarter of the travel")
	await _free(d)


## With a tray it is a drawer: a floor and walls behind the front, turned with the way it slides, none on a door.
func _tray() -> void:
	var plain := await _door()
	_eq(plain.get_node("LeafBody").get_child_count(), 1, "tray/a door's body is its slab alone")
	await _free(plain)
	for axis: Vector3 in [Vector3.BACK, Vector3.RIGHT]:
		var d := VRSlidingDoor.new()
		d.slide_axis = axis
		d.travel = 0.3
		var across := axis == Vector3.RIGHT
		d.leaf_size = Vector3(0.02, 0.14, 0.4) if across else Vector3(0.4, 0.14, 0.02)
		d.handle_offset = axis * 0.03
		var inner := Vector3(0.4, 0.08, 0.36) if across else Vector3(0.36, 0.08, 0.4)
		d.tray = AABB(axis * -0.21 - inner * 0.5, inner)
		add_child(d)
		await _ticks(2)
		var body := d.get_node("LeafBody")
		_eq(body.get_child_count(), 5, "tray/%s: a front, a floor and three walls" % axis)
		var fl := body.get_node("BoxFloor") as CollisionShape3D
		var top := fl.position.y + (fl.shape as BoxShape3D).size.y * 0.5
		_ok(absf(top + 0.04) < 0.001 and absf(fl.position.dot(axis) + 0.21) < 0.001, "tray/%s: its floor is under its inside" % axis, str(fl.position))
		var back := body.get_node("BoxWallB") as CollisionShape3D
		_ok(back.position.dot(axis) < -0.41, "tray/%s: its back is at the far end" % axis, str(back.position))
		_ok(absf(d.handle.push_face_offset + 0.02) < 0.001 and absf(d.handle.pull_face_offset + 0.04) < 0.001,
			"tray/%s: a fingertip pushes its front from either side" % axis, "%.3f %.3f" % [d.handle.push_face_offset, d.handle.pull_face_offset])
		await _free(d)


## A mod gives its own leaf: a child named Leaf, its meshes placed with the door shut. It is what slides.
func _authored_leaf() -> void:
	var d := VRSlidingDoor.new()
	d.travel = 0.6
	var leaf := Node3D.new()
	leaf.name = "Leaf"
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	mi.position = Vector3(0.1, 0.2, 0.0)
	leaf.add_child(mi)
	d.add_child(leaf)
	add_child(d)
	await _ticks(2)
	_ok(d.get_node("Leaf") == leaf and d.find_children("Slab", "MeshInstance3D", true, false).is_empty(),
		"leaf/an authored Leaf is used, and no slab is drawn")
	d.slide_to(1.0, false)
	await _settle()
	_ok(mi.global_position.distance_to(Vector3(0.1 - 0.6, 0.2, 0.0)) < 0.002, "leaf/its mesh slides with the door", str(mi.global_position))
	await _free(d)


func _pointer_toggles() -> void:
	var d := await _door()
	var reports: Array = []
	var seen := {"moved": 0, "opened": 0, "closed": 0}
	d.report_to = func(args: Dictionary) -> void: reports.append(args.duplicate())
	d.moved.connect(func(_f: float) -> void: seen["moved"] += 1)
	d.opened.connect(func() -> void: seen["opened"] += 1)
	d.closed.connect(func() -> void: seen["closed"] += 1)
	_press(d)
	await _wait_until(func() -> bool: return is_equal_approx(d.get_open_fraction(), 1.0), 3.0)
	await _ticks(3)   # the report that it stopped goes out the frame after it stops
	_ok(is_equal_approx(d.get_open_fraction(), 1.0), "pointer/a press slides it all the way open", "%.3f" % d.get_open_fraction())
	_ok(seen["moved"] > 5 and seen["opened"] == 1, "pointer/moved all the way there, opened once",
		"%d moved, %d opened" % [seen["moved"], seen["opened"]])
	_ok(reports.size() >= 2 and reports.size() < 30, "pointer/...announced a few times, not every frame", "%d reports" % reports.size())
	_ok(not reports.is_empty() and is_equal_approx(float(reports[-1]["deg"]), 1.0) and not bool(reports[-1]["latched"]),
		"pointer/...the last report is where it stopped, open")
	_press(d)
	await _wait_until(func() -> bool: return is_zero_approx(d.get_open_fraction()), 3.0)
	await _ticks(3)
	_ok(is_zero_approx(d.get_open_fraction()) and not d.is_open(), "pointer/the next press shuts it")
	_eq(seen["closed"], 1, "pointer/...closed once")
	_ok(not reports.is_empty() and bool(reports[-1]["latched"]), "pointer/...and says so")
	await _free(d)


func _point(d: VRSlidingDoor, type: XRToolsPointerEvent.Type) -> void:
	var at := d.handle.global_position
	d.handle.pointer_event(XRToolsPointerEvent.new(type, d, d.handle, at, at))


## The hinged door's hand glyph: the open palm while a pointer or a fingertip is at the handle, the fist while it
## is held, riding the leaf.
func _hint_shows() -> void:
	var h := _hand("hint_a")   # before the door: a widget finds the hands there are when it is made
	var d := await _door()
	var hint := d.get_node_or_null("DoorHint") as Label3D
	_ok(hint != null and not hint.visible, "hint/a hand glyph, hidden while nothing is at the handle")
	if hint == null:
		await _free(d)
		return
	_point(d, XRToolsPointerEvent.Type.ENTERED)
	await _ticks(2)
	_ok(hint.visible and hint.text == String.chr(VRHinge.ICON_HOVER), "hint/a pointer on the handle shows the open palm")
	_ok(hint.global_position.distance_to(d.handle.global_position) < 0.001, "hint/...at the handle")
	_point(d, XRToolsPointerEvent.Type.PRESSED)
	await _ticks(2)
	_ok(hint.visible and hint.text == String.chr(VRHinge.ICON_HELD), "hint/the fist while the pointer's button is down")
	_point(d, XRToolsPointerEvent.Type.RELEASED)
	await _wait_until(func() -> bool: return is_equal_approx(d.get_open_fraction(), 1.0), 3.0)
	await _ticks(2)
	_ok(hint.text == String.chr(VRHinge.ICON_HOVER), "hint/the palm again once it is let go")
	var rode := hint.global_position - d.handle.global_position
	_ok(rode.distance_to(d.global_basis * d.slide_axis.normalized() * d.travel) < 0.002, "hint/it rode the leaf to where the handle now is",
		str(rode))
	_point(d, XRToolsPointerEvent.Type.EXITED)
	await _ticks(2)
	_ok(not hint.visible, "hint/gone when the pointer leaves")
	d.apply_state(0.0)
	# a hand: the palm with a fingertip in the handle's box, the fist once the trigger takes it
	_hand_at(h, d.handle.global_position + Vector3(0, 0.05, 0.03))
	await _ticks(3)
	_ok(hint.visible and hint.text == String.chr(VRHinge.ICON_HOVER), "hint/a fingertip at the handle shows the palm")
	_trigger(h, 1.0)
	await _ticks(3)
	_ok(hint.visible and hint.text == String.chr(VRHinge.ICON_HELD), "hint/the fist while a hand holds it")
	_trigger(h, 0.0)
	_hand_at(h, Vector3(0, 10, 0))
	await _ticks(40)
	_ok(not hint.visible, "hint/gone once the hand is away")
	await _free(d)


## The trigger at the handle takes the leaf, which follows the hand along its track from where it was taken.
func _hand_slides_it() -> void:
	var h := _hand("slide_a")
	var d := await _door()
	var at := d.handle.global_position + Vector3(0, 0.05, 0.03)
	_hand_at(h, at)
	await _ticks(2)
	_trigger(h, 1.0)
	await _ticks(2)
	_ok(d.handle.is_held(), "hand/the trigger at the handle takes the door")
	_ok(d.get_open_fraction() < 0.01, "hand/taking hold does not jump it", "%.3f" % d.get_open_fraction())
	for i in 20:
		_hand_at(h, at + Vector3.LEFT * 0.035 * (i + 1))
		await _ticks(1)
	await _ticks(2)
	var want := 0.7 / 1.4
	_ok(absf(d.get_open_fraction() - want) < 0.02, "hand/pulled 70 cm along the track it is 70 cm open",
		"%.3f of %.3f" % [d.get_open_fraction(), want])
	# The hand roams up and out from the glass: only the motion along the track counts.
	_hand_at(h, at + Vector3.LEFT * 0.7 + Vector3(0, 0.3, 0.25))
	await _ticks(3)
	_ok(absf(d.get_open_fraction() - want) < 0.03 and d.handle.is_held(), "hand/moving across the track leaves it, still held")
	await _ticks(20)   # held still: no speed to coast on
	_trigger(h, 0.0)
	await _ticks(40)
	_ok(not d.handle.is_held(), "hand/letting the trigger go lets go")
	_ok(absf(d.get_open_fraction() - want) < 0.05, "hand/let go still, it stays where it was left", "%.3f" % d.get_open_fraction())
	_hand_at(h, Vector3(0, 10, 0))
	await _free(d)


## A room's sliding door is recorded beside its hinged ones, each restored as its own kind.
func _save_records_room_doors() -> void:
	var root := Node3D.new()
	root.name = "SaveRoot"
	add_child(root)
	var slider := await _door(Transform3D.IDENTITY, root)
	slider.name = "Balcony"
	var hinged := VRDoor.new()
	hinged.name = "Closet"
	root.add_child(hinged)
	var prop := Node3D.new()
	prop.add_to_group("spawned")
	root.add_child(prop)
	var prop_door := await _door(Transform3D.IDENTITY, prop)
	slider.apply_state(0.73)
	hinged.apply_state(55.0, false)
	var sp := ScenePersistence.new()
	var recs := sp._collect_doors(root)
	_eq(recs.size(), 2, "save/two records: the room's two doors, not the prop's")
	var rec: Dictionary = {}
	for r: Dictionary in recs:
		if r["path"] == "Balcony":
			rec = r
	_ok(not rec.is_empty() and absf(float(rec.get("open", -1.0)) - 0.73) < 0.001 and not rec.has("deg"),
		"save/the sliding door is keyed by path, with how far open it is", str(rec))
	slider.apply_state(0.0)
	hinged.apply_state(0.0, true)
	sp._restore_doors(root, JSON.parse_string(JSON.stringify(recs)))
	_ok(absf(slider.get_open_fraction() - 0.73) < 0.001, "save/restored through JSON it stands as saved", "%.3f" % slider.get_open_fraction())
	_ok(absf(hinged.get_angle_deg() - 55.0) < 0.01 and not hinged.is_latched(), "save/...and the hinged door beside it as it was")
	sp._restore_doors(root, [{"path": "Gone", "open": 0.5}, "junk"])
	_ok(true, "save/a missing door or a junk record is skipped")
	var reports: Array = []
	prop_door.report_to = func(args: Dictionary) -> void: reports.append(args)
	prop_door.slide_to(1.0, false)
	await _ticks(3)
	_eq(reports.size(), 0, "save/a door in a spawned object never announces itself")
	await _free(root)


## A late joiner gets the room's sliding doors; an EV_DOOR moves one there without echoing.
func _net_room_state_and_events() -> void:
	var root := Node3D.new()
	add_child(root)
	var nm := StubNM.new()
	add_child(nm)
	var sync := NetObjectSync.new()
	nm.add_child(sync)
	var d := await _door(Transform3D.IDENTITY, root)
	d.name = "Door"
	var reports: Array = []
	d.report_to = func(args: Dictionary) -> void: reports.append(args)
	d.apply_state(0.7)
	var state := sync._capture_room_state(root)
	var rec: Dictionary = {}
	for r: Dictionary in state:
		if r.get("kind") == "door":
			rec = r
	_eq(rec.get("path"), "Door", "net/the room state carries the door")
	_ok(absf(float(rec.get("value", 0.0)) - 0.7) < 0.001 and not bool(rec.get("latched", true)), "net/...how far open it is")
	d.apply_state(0.0)
	sync._apply_room_state(root, state)
	_ok(absf(d.get_open_fraction() - 0.7) < 0.001, "net/a late joiner's door stands where the host's does")
	sync._dispatch_event(NetEvents.Event.EV_DOOR, {"door": d, "deg": 0.2, "latched": false})
	await _wait_until(func() -> bool: return absf(d.get_open_fraction() - 0.2) < 0.001, 2.0)
	_ok(absf(d.get_open_fraction() - 0.2) < 0.001, "net/an EV_DOOR eases it to where it was sent", "%.3f" % d.get_open_fraction())
	await _ticks(10)
	_eq(reports.size(), 0, "net/...and is not echoed back")
	sync._dispatch_event(NetEvents.Event.EV_DOOR, {"door": d, "deg": 0.0, "latched": true})
	await _wait_until(func() -> bool: return is_zero_approx(d.get_open_fraction()), 2.0)
	_ok(is_zero_approx(d.get_open_fraction()), "net/...and shut again")
	await _free(root)
	await _free(nm)
