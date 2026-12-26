## A hand's laser stops at the room: walls, floors, shut doors (PointerSight, function_pointer.gd's local patch).
## It used to pick, light and grab what was in the next room, the World layer being none of its own.
##
##   rule/   the real laser and the real FunctionPickup in front of a wall: nothing behind it, everything before it or
##           set into it, and no OBJECT's part, scanned furniture or menu in front counted as a wall
##   rooms/  the furnished layouts in their real rooms: each thing that stands or hangs in one is still reached from
##           around it. No room's own fixture takes a laser (they are Area3Ds, which it does not see).
##
##   godot --headless --path RetroXR res://Tests/pointer_wall_tests.tscn [-- --only=<group>]
extends "res://Tests/test_suite.gd"

const POINTER := preload("res://addons/godot-xr-tools/functions/function_pointer.tscn")
const PICKUP := preload("res://addons/godot-xr-tools/functions/function_pickup.tscn")
const PANEL := preload("res://addons/godot-xr-tools/objects/viewport_2d_in_3d.tscn")
const POINTABLE := 1 << 20
const EYE := Vector3(0.0, 1.6, 0.0)
const AHEAD := Vector3(0.0, 0.0, -1.0)

var _only := ""
var _controller: XRController3D
var _pointer: XRToolsFunctionPointer
var _pickup: XRToolsFunctionPickup


func _wanted(what: String) -> bool:
	return _only.is_empty() or what.begins_with(_only)


func _ready() -> void:
	suite_tag = "wall"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=")
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		push_error("[wall] TIMEOUT")
		get_tree().quit(1))
	if _wanted("rule/") or _only.begins_with("rule/"):
		await _rule_cases()
	for id: String in RoomLayouts.shipped_ids():
		if ("rooms/" + id).begins_with(_only) or _only.begins_with("rooms/" + id):
			await _room_case(id)
	_finish()


func _ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
	await get_tree().process_frame


func _shape(size: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	return shape


func _body(at: Vector3, size: Vector3, layer: int, under: Node = self) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.add_child(_shape(size))
	under.add_child(body)
	body.global_position = at
	return body


## A thing a ray can take, as every object is built: a pickable with a pointer body of its own.
func _thing(at: Vector3) -> XRToolsPickable:
	var thing := XRToolsPickable.new()
	thing.freeze = true
	thing.collision_layer = 4
	thing.add_child(_shape(Vector3(0.2, 0.2, 0.2)))
	add_child(thing)
	thing.global_position = at
	_body(at, Vector3(0.2, 0.2, 0.2), POINTABLE, thing)
	return thing


## What the ray grab would light and take, asked as it asks each frame (its own _process waits for a live controller).
func _aimed() -> XRToolsPickable:
	_pickup.call("_process_pointer_highlight")
	var lit: Variant = _pickup.get("_pointer_highlighted")
	return lit if is_instance_valid(lit) else null


# --- rule/ ----------------------------------------------------------------------

func _rule_cases() -> void:
	var origin := XROrigin3D.new()
	add_child(origin)
	var camera := Camera3D.new()
	camera.position = EYE
	origin.add_child(camera)
	camera.make_current()
	_controller = XRController3D.new()
	_controller.tracker = &"right_hand"
	origin.add_child(_controller)
	_pointer = POINTER.instantiate() as XRToolsFunctionPointer
	_pointer.name = "FunctionPointer"
	_pointer.laser_length = XRToolsFunctionPointer.LaserLength.COLLIDE
	_controller.add_child(_pointer)
	_pickup = PICKUP.instantiate() as XRToolsFunctionPickup
	_pickup.ranged_enable = false
	_controller.add_child(_pickup)
	_controller.position = EYE
	var ray := _pointer.get_node("RayCast") as RayCast3D
	var whole := ray.target_position.z

	var thing := _thing(EYE + AHEAD * 2.0)
	var on_it := thing.get_child(1) as StaticBody3D
	await _ticks(4)
	_ok(_pointer.last_target == on_it and _aimed() == thing, "rule/with nothing between, a thing is met and lit",
		"%s, %s" % [_pointer.last_target, _aimed()])

	var wall := _body(EYE + AHEAD, Vector3(3.0, 3.0, 0.11), 1)
	await _ticks(4)
	_ok(_pointer.last_target == null, "rule/through a wall the laser meets nothing", str(_pointer.last_target))
	_ok(_aimed() == null, "rule/nor does the ray grab light it", str(_aimed()))
	_ok(not ray.is_colliding(), "rule/nor take it (the RayCast it reads)")
	_ok(absf(ray.to_global(ray.target_position).z - (EYE.z - 0.945)) < 0.02, "rule/the ray ends on the wall's face",
		str(ray.to_global(ray.target_position)))
	_pointer._button_pressed()
	_ok(_pointer.target == null, "rule/a press is not sent through it", str(_pointer.target))
	_pointer._button_released()

	var near := _thing(EYE + AHEAD * 0.6)
	await _ticks(4)
	_ok(_aimed() == near, "rule/a thing before the wall is met", str(_aimed()))
	near.free()
	await _ticks(4)
	_ok(_aimed() == null, "rule/and with it gone, the wall again")

	var plate := _body(EYE + AHEAD * 0.97, Vector3(0.1, 0.1, 0.02), POINTABLE)
	await _ticks(4)
	_ok(_pointer.last_target == plate, "rule/a plate set into the wall is met", str(_pointer.last_target))
	plate.global_position = EYE + AHEAD * 1.2
	await _ticks(4)
	_ok(_pointer.last_target == null, "rule/one on its other face is not", str(_pointer.last_target))
	plate.free()

	# A door: the wall swung aside gives the ray its whole length back.
	wall.global_position += Vector3(5.0, 0.0, 0.0)
	await _ticks(4)
	_ok(_aimed() == thing and is_equal_approx(ray.target_position.z, whole), "rule/with the wall gone the ray is whole again",
		"%s, %.3f of %.3f" % [_aimed(), ray.target_position.z, whole])
	wall.free()

	# Not the room: a part of an object, however solid, never hides what is behind it.
	var host := XRToolsPickable.new()
	host.freeze = true
	host.collision_layer = 0
	add_child(host)
	var part := _body(EYE + AHEAD, Vector3(1.0, 1.0, 0.1), 1, host)
	await _ticks(4)
	_ok(part.collision_layer == 1 and _aimed() == thing, "rule/an object's own solid part is no wall", str(_aimed()))
	var behind := _body(EYE + AHEAD * 1.4, Vector3(3.0, 3.0, 0.11), 1)
	await _ticks(4)
	_ok(_aimed() == null, "rule/and a wall behind such a part still is one", str(_aimed()))
	behind.free()
	host.free()

	# The player's real room is a scan: boxes round the furniture, a mesh some centimeters off.
	var scan := (load("res://Scenes/XR/real_room_surface.tscn") as PackedScene).instantiate() as RealRoomSurface
	scan.add_child(_shape(Vector3(1.0, 1.0, 0.3)))
	add_child(scan)
	scan.global_position = EYE + AHEAD
	scan.set_solid(true)
	await _ticks(4)
	_ok(scan.is_solid() and _aimed() == thing, "rule/the player's scanned real room is no wall", str(_aimed()))
	scan.free()

	# A menu drawn over the room is met through the wall it is drawn over.
	var pref: bool = AppPrefs.menus_on_top
	AppPrefs.menus_on_top = true
	thing.free()
	var panel := PANEL.instantiate() as XRToolsViewport2DIn3D
	panel.update_mode = XRToolsViewport2DIn3D.UpdateMode.UPDATE_ONCE
	panel.screen_size = Vector2(1.1, 0.9)
	panel.position = EYE + AHEAD * 1.3
	add_child(panel)
	wall = _body(EYE + AHEAD, Vector3(3.0, 3.0, 0.11), 1)
	MenuOnTop.watch(panel)
	await _ticks(20)
	_ok(MenuOnTop.is_on_top(panel) and _pointer.last_target == panel.get_node("StaticBody3D"),
		"rule/a menu drawn over the room is met through the wall", str(_pointer.last_target))
	AppPrefs.menus_on_top = pref
	panel.free()
	wall.free()
	origin.queue_free()
	await _ticks(2)


# --- rooms/ ---------------------------------------------------------------------

func _room_case(id: String) -> void:
	var home: String = RoomLayouts.row(id)["room"]
	var room := (load(RoomCatalog.path_of(home)) as PackedScene).instantiate() as Node3D
	var rig := room.get_node("PlayerRig")
	room.remove_child(rig)
	rig.free()
	add_child(room)
	await _ticks(2)
	_ok(await ScenePersistence.new(home).load_slot_async(room, RoomLayouts.slot_of(id)), "rooms/%s: the layout loads" % id)
	await _ticks(6)
	var space := room.get_world_3d().direct_space_state
	if home == "chicago":
		await _next_room(room, space)
	var seen := 0
	var lost: PackedStringArray = []
	for n: Node in room.find_children("*", "CollisionObject3D", true, false):
		var body := n as CollisionObject3D
		if body is Area3D or body.collision_layer & XRToolsFunctionPointer.DEFAULT_MASK == 0:
			continue
		var ways := _ways_to(space, body)
		if ways.x == 0:
			continue
		seen += 1
		if ways.y == 0:
			lost.append("%s (%d ways before)" % [room.get_path_to(body), ways.x])
	print("[wall] %s: %d things a laser meets" % [id, seen])
	_ok(seen > 0, "rooms/%s has things a laser works" % id)
	_ok(lost.is_empty(), "rooms/%s: a laser still reaches every one" % id, ", ".join(lost))
	room.queue_free()
	await _ticks(2)


## The report itself: stood in the living room, its door to the bedroom shut, pointing at the wall between them.
func _next_room(room: Node3D, space: PhysicsDirectSpaceState3D) -> void:
	room.get_node("Set/BedroomDoor").call("open_to", 0.0, false)
	await _ticks(4)
	var from := Vector3(1.2, 1.4, 0.9)
	var through := 0
	var still: PackedStringArray = []
	for n: Node in room.find_children("*", "CollisionObject3D", true, false):
		var body := n as CollisionObject3D
		# The bedroom is past the partition, x 3.64 to 3.75 m.
		if body is Area3D or body.collision_layer & XRToolsFunctionPointer.DEFAULT_MASK == 0 or body.global_position.x < 3.9:
			continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from,
			from + (body.global_position - from) * 1.2, XRToolsFunctionPointer.DEFAULT_MASK))
		if hit.is_empty() or (hit.position as Vector3).x < 3.9:
			continue
		through += 1
		if PointerSight.room_before(space, from, hit.position, hit.collider).is_empty():
			still.append(str(room.get_path_to(hit.collider)))
	print("[wall] from the living room %d aims met something of the bedroom's" % through)
	_ok(through > 0, "rooms/chicago_den: the bedroom has things in line with the living room")
	_ok(still.is_empty(), "rooms/chicago_den: and none is met through the wall", ", ".join(still))


## How many of the lasers aimed at the middle of `body`'s shapes from half a meter all round meet it: [as before this
## rule, with it].
func _ways_to(space: PhysicsDirectSpaceState3D, body: CollisionObject3D) -> Vector2i:
	var out := Vector2i.ZERO
	for shape: Node in body.get_children():
		var cs := shape as CollisionShape3D
		if cs == null or cs.disabled or cs.shape == null:
			continue
		var at := cs.global_position
		for x in [-1, 0, 1]:
			for y in [-1, 0, 1]:
				for z in [-1, 0, 1]:
					var way := Vector3(x, y, z)
					if way == Vector3.ZERO:
						continue
					way = way.normalized()
					var from := at - way * 0.6
					var q := PhysicsRayQueryParameters3D.create(from, at + way * 0.3, XRToolsFunctionPointer.DEFAULT_MASK)
					var hit := space.intersect_ray(q)
					if hit.is_empty() or hit.collider != body:
						continue
					out.x += 1
					if PointerSight.room_before(space, from, hit.position, body).is_empty():
						out.y += 1
	return out
