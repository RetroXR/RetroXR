## VRDrawer and the nightstand that uses it: a drawer taken by its handle (trigger or grip) follows the hand along its
## runners from where it was taken, stops at both ends, coasts on a flick and eases itself shut, a fingertip on its
## front pushes it in (but never one reaching INTO it), the grip never lifts the furniture, its open amount saves, and
## what rests in it rides out with it. The nightstand is turned 90 degrees and moved, so a frame mix-up shows.
##   godot --headless --path RetroXR res://Tests/vr_drawer_tests.tscn [-- --only=<group>]
## Groups: rig contract latch grip coast soft push pull save carry haul real mission beds living desk table again
extends "res://Tests/test_suite.gd"

const HAND := &"/vr_drawer_tests/hand"
const FAR := Vector3(0, 5, 0)
const NIGHTSTAND := preload("res://Scenes/Objects/furniture/nightstand.tscn")
const CONTRACT := "res://imported-assets/furniture/nightstand/nightstand_contract.json"

## Moves the held nightstand on the physics tick at the grab driver's priority (-80), as a hand does.
class Mover extends Node:
	var step: Callable
	func _init() -> void:
		process_physics_priority = -80
	func _physics_process(delta: float) -> void:
		step.call(delta)

## Reads what CarryContents let go of in the tick it let go, right after it (priority 101 against its 100) and before
## the physics step: the velocity it gave, not what the room did to it next.
class ReleaseRecorder extends Node:
	var things: Array[RigidBody3D] = []
	var velocities: Array[Vector3] = []
	var frozen: Array[bool] = []
	func _init() -> void:
		process_physics_priority = 101
	func _physics_process(_delta: float) -> void:
		if not velocities.is_empty():
			return
		for t in things:
			velocities.append(t.linear_velocity)
			frozen.append(t.freeze)

class FakePickup extends Node:
	var enabled := true
	var picked_up_object: Node = null

var _hand: XRControllerTracker
var _ctrl: XRController3D
var _pickup: FakePickup
var _only := ""
var _max_fps := 0


func _ready() -> void:
	suite_tag = "vr_drawer"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
	_max_fps = Engine.max_fps
	Engine.max_fps = 60
	_tracked_hand()
	_floor()
	var ns := NIGHTSTAND.instantiate() as Nightstand
	ns.position = Vector3(1.0, 0.0, -0.5)
	ns.rotation_degrees = Vector3(0, 90, 0)
	add_child(ns)
	await _ticks(3)
	if _group("rig"):
		_rig(ns)
	if _group("contract"):
		_contract()
	if _group("latch"):
		await _latch(ns)
	if _group("grip"):
		await _grip(ns)
	if _group("coast"):
		await _coast(ns)
	if _group("soft"):
		await _soft(ns)
	if _group("push"):
		await _push(ns)
	if _group("pull"):
		await _pull(ns)
	if _group("save"):
		await _save(ns)
	if _group("carry"):
		await _carry(ns)
	if _group("haul"):
		await _haul(ns)
		await _rough_haul(ns)
	if _group("mission"):
		await _mission()
	if _group("beds"):
		await _beds()
	if _group("living"):
		await _living()
	if _group("cube"):
		await _living_carry_in_shelf()
	if _group("shelf"):
		await _wall_shelf()
	if _group("lock"):
		await _locked_piece()
	if _group("desk"):
		await _desk()
	if _group("table"):
		await _table_carry()
	if _group("tab"):
		await _tab(ns)
	if _group("laser"):
		await _laser(ns)
	if _group("real"):
		await _real_hold(ns)
		await _ray_hold(ns)
	if _group("again"):
		await _again(ns)
		await _again_by_buttons()
		await _ray_carry_collision()
		await _debug_view_after_carry(ns)
		await _angled_drop()
		await _drag_lag()
		await _pickup_spill()
		await _small_items()
		await _held_only_while_carried()
	XRServer.remove_tracker(_hand)
	Engine.max_fps = _max_fps
	_finish()


func _group(g: String) -> bool:
	return _only == "" or _only == g


# --- tab/ -- the desktop's menu key over furniture with drawers ---------------------------------------------------------
## Tab opens the menu of whatever the crosshair is on (InteractionResolver.options_host). On a piece with drawers it used
## to meet only the drawer PULLS (the pointer layer alone), so the menu came up on a pull and the spawn menu everywhere
## else: the case, a drawer's front, a door, a shelf. Every aim at any part of the piece must give the piece, and a wall
## in front of it must give nothing.
func _tab(ns: Nightstand) -> void:
	var space := ns.get_world_3d().direct_space_state
	var ids := ["mission_chest", "tv_stand_wall_unit", "tv_stand_credenza", "bookshelf_oak", "computer_desk_mission",
		"computer_desk_corner", "bed_captain"]
	var pieces: Array[XRToolsPickable] = [ns]
	for i in ids.size():
		var piece := ScenePersistence.load_scene(ScenePersistence.PLAIN_SCENES[ids[i]]).instantiate() as XRToolsPickable
		piece.position = Vector3(-12.0 + 4.0 * i, 0.0, -4.0)
		piece.freeze = true
		add_child(piece)
		pieces.append(piece)
	for i in 6:
		await get_tree().physics_frame
	for piece in pieces:
		var box := _tab_local_box(piece)
		var front := piece.global_basis.z.normalized()
		var up := Vector3.UP
		var side := piece.global_basis.x.normalized()
		var aims: Array = []
		# Every case box of the piece's own, from in front, from above and from its +X side, each ray starting just
		# outside the piece (never past a neighbour) and going on through: whatever of the piece it meets first.
		for cs: Node in piece.get_children():
			if not (cs is CollisionShape3D and (cs as CollisionShape3D).shape is BoxShape3D):
				continue
			# A box with no volume (the corner desk's first diagonal step, 0 wide) is nothing to aim at.
			var bs := ((cs as CollisionShape3D).shape as BoxShape3D).size
			if bs.x * bs.y * bs.z < 1e-9:
				continue
			var lc := (cs as Node3D).position
			var at := piece.global_transform * lc
			aims.append(["%s from the front" % cs.name, piece.global_transform * Vector3(lc.x, lc.y, box.end.z + 0.3),
				at - front * 0.5])
			aims.append(["%s from above" % cs.name, piece.global_transform * Vector3(lc.x, box.end.y + 0.3, lc.z),
				at - up * 0.5])
			aims.append(["%s from the side" % cs.name, piece.global_transform * Vector3(box.end.x + 0.3, lc.y, lc.z),
				at - side * 0.5])
		for body: Node in piece.find_children("DrawerBody*", "AnimatableBody3D", false, false):
			var face := (body as Node3D).get_node_or_null("BoxFront") as Node3D
			if face != null:
				aims.append(["%s's front" % body.name, face.global_position + front * 1.0, face.global_position - front * 0.3])
		for handle: Node in piece.find_children("DrawerHandle*", "Area3D", false, false):
			var at := (handle as Node3D).global_position
			aims.append(["%s (the pull)" % handle.name, at + front * 1.0, at - front * 0.3])
		for leaf: Node in piece.find_children("LeafBody", "CollisionObject3D", true, false):
			var at := (leaf as Node3D).global_transform * _tab_shape_centre(leaf)
			aims.append(["door %s" % leaf.get_parent().get_parent().get_parent().name, at + front * 1.0, at - front * 0.3])
		var shut := 0
		var open := 0
		for a: Array in aims:
			var host := InteractionResolver.options_host(space, a[1], a[2])
			var old := _tab_pointer_only(space, a[1], a[2])
			if host == piece:
				open += 1
			else:
				print("[vr_drawer] tab/ %s: %s gave %s (the pointer layer alone: %s)" % [piece.name, a[0],
					host.name if host != null else "nothing", old.name if old != null else "nothing"])
			if old != piece:
				shut += 1
		_ok(open == aims.size(), "tab/%s: Tab over any of its %d parts aimed at opens ITS menu (%d did; the pointer layer alone found it on %d)" % [
			piece.name, aims.size(), open, aims.size() - shut])
	# A drawer pulled out, aimed into from above: its floor, not the carry bin, and the piece's menu.
	var chest := pieces[1] as DrawerFurniture
	var d0 := chest.drawers()[0]
	d0.set_value(1.0)
	for i in 30:
		await get_tree().physics_frame
	var floor_at := chest.global_transform * chest.drawer_seat_local(0)
	_ok(InteractionResolver.options_host(space, floor_at + Vector3(0, 1.5, 0), floor_at - Vector3(0, 0.05, 0)) == chest,
		"tab/an open drawer aimed into from above opens the chest's menu")
	d0.set_value(0.0)
	# The control: a wall between the crosshair and the piece stops it (the pointer layer alone saw through it).
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var wcs := CollisionShape3D.new()
	var wbox := BoxShape3D.new()
	wbox.size = Vector3(2.5, 2.5, 0.1)
	wcs.shape = wbox
	wall.add_child(wcs)
	var target := pieces[2]
	var tbox := _tab_local_box(target)
	var first_case: Node3D = null
	for cs: Node in target.get_children():
		if cs is CollisionShape3D and first_case == null:
			first_case = cs as Node3D
	var lc := first_case.position
	var tc := target.global_transform * lc
	var from := target.global_transform * Vector3(lc.x, lc.y, tbox.end.z + 0.8)
	_ok(InteractionResolver.options_host(space, from, tc) == target,
		"tab/(the wall's control) the same aim with no wall opens %s's menu" % target.name)
	wall.position = target.global_transform * Vector3(lc.x, lc.y, tbox.end.z + 0.4)
	wall.basis = target.global_basis
	add_child(wall)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_ok(InteractionResolver.options_host(space, from, tc) == null,
		"tab/a wall in front of the piece: Tab opens no object's menu through it")
	wall.queue_free()
	for piece in pieces:
		if piece != ns:
			piece.queue_free()
	await _ticks(2)


# --- laser/ -- the headset's laser takes every piece of furniture ------------------------------------------------------
## The VR laser (function_pointer.tscn's RayCast) meets BODIES on the pointer layers only, and FunctionPickup takes the
## pickable that is the collider or its parent. A furniture case is on the pickable layer, so with no PointerArea the
## laser passed through it: the corner, bench and cubby TV stands, the open bookcases and coffee tables could not be
## taken at all, and the rest nowhere on the case. Every case box of every furniture piece, aimed at from the front,
## above and the side with the REAL laser, must give the piece. The control: with the PointerArea switched off, the
## same aims at a pull or a door must meet exactly what they meet with it (it never covers a control the laser met).
func _laser(ns: Nightstand) -> void:
	var pieces: Array[XRToolsPickable] = [ns]
	var x := -12.0
	for id: String in ScenePersistence.PLAIN_SCENES:
		var ps := ScenePersistence.load_scene(ScenePersistence.PLAIN_SCENES[id])
		if ps == null or not ps.resource_path.contains("/furniture/"):
			continue
		var piece := ps.instantiate() as XRToolsPickable
		if not (piece is DrawerFurniture or piece is Nightstand):
			if piece != null:
				piece.free()
			continue
		piece.position = Vector3(x, 0.0, -8.0)
		piece.freeze = true
		add_child(piece)
		pieces.append(piece)
		x += 3.0
	# The laser's ray as FunctionPointer sets it up (its script copies these onto its RayCast in _ready): bodies only,
	# its default mask (the rig's two pointers leave it alone).
	var pointer := Node3D.new()
	var ray := RayCast3D.new()
	ray.name = "RayCast"
	ray.collision_mask = XRToolsFunctionPointer.DEFAULT_MASK
	ray.collide_with_bodies = true
	ray.collide_with_areas = false
	ray.enabled = true
	pointer.add_child(ray)
	add_child(pointer)
	for i in 6:
		await get_tree().physics_frame
	for piece in pieces:
		var area := piece.get_node_or_null("PointerArea") as CollisionObject3D
		_ok(area != null, "laser/%s has a PointerArea" % piece.name)
		var box := _tab_local_box(piece)
		var aims: Array = []
		for cs: Node in piece.get_children():
			if not (cs is CollisionShape3D):
				continue
			var shape := (cs as CollisionShape3D).shape
			if shape is BoxShape3D:
				var bs := (shape as BoxShape3D).size
				if bs.x * bs.y * bs.z < 1e-9:
					continue
			var lc := (cs as Node3D).position
			aims.append(["%s from the front" % cs.name, Vector3(lc.x, lc.y, box.end.z + 0.3), lc])
			aims.append(["%s from above" % cs.name, Vector3(lc.x, box.end.y + 0.3, lc.z), lc])
			aims.append(["%s from the side" % cs.name, Vector3(box.end.x + 0.3, lc.y, lc.z), lc])
		var took := 0
		for a: Array in aims:
			var got := await _laser_hit(ray, piece.global_transform * (a[1] as Vector3),
				piece.global_transform * (a[2] as Vector3))
			if _laser_pickable(got) == piece:
				took += 1
			else:
				print("[vr_drawer] laser/ %s: %s met %s" % [piece.name, a[0], got.name if got != null else "nothing"])
		_ok(aims.size() > 0 and took == aims.size(), "laser/%s: the laser takes it at all %d case aims (%d did)" % [
			piece.name, aims.size(), took])
		# The control: pulls and doors meet the same with the PointerArea off as on.
		var front := piece.global_basis.z.normalized()
		var controls: Array = []
		for handle: Node in piece.find_children("DrawerHandle*", "Area3D", false, false):
			controls.append([handle.name, (handle as Node3D).global_position])
		for leaf: Node in piece.find_children("LeafBody", "CollisionObject3D", true, false):
			controls.append([leaf.get_parent().get_parent().get_parent().name,
				(leaf as Node3D).global_transform * _tab_shape_centre(leaf)])
		if area == null or controls.is_empty():
			continue
		var same := 0
		for c: Array in controls:
			var at: Vector3 = c[1]
			var with_area := await _laser_hit(ray, at + front * 1.0, at - front * 0.3)
			var layer := area.collision_layer
			area.collision_layer = 0
			var without := await _laser_hit(ray, at + front * 1.0, at - front * 0.3)
			area.collision_layer = layer
			if without == null or without == with_area:
				same += 1
			else:
				print("[vr_drawer] laser/ %s: %s met %s, and %s with the PointerArea" % [piece.name, c[0], without.name,
					with_area.name if with_area != null else "nothing"])
		_ok(same == controls.size(), "laser/%s: the PointerArea covers none of its %d pulls/doors the laser met" % [
			piece.name, controls.size()])
	pointer.queue_free()
	for piece in pieces:
		if piece != ns:
			piece.queue_free()
	await _ticks(2)


## What the real laser meets cast from `from` through `to` (its RayCast, placed and forced).
func _laser_hit(ray: RayCast3D, from: Vector3, to: Vector3) -> Node3D:
	var pointer := ray.get_parent() as Node3D
	pointer.global_transform = Transform3D(Basis.looking_at(to - from, Vector3.UP if absf((to - from).normalized().y) < 0.99
		else Vector3.FORWARD), from - pointer.global_basis * ray.position)
	ray.target_position = Vector3(0, 0, -((to - from).length() + 0.5))
	await get_tree().physics_frame
	ray.force_raycast_update()
	return ray.get_collider() as Node3D if ray.is_colliding() else null


## FunctionPickup._resolve_pickable: the collider, or its parent, as a pickable.
func _laser_pickable(collider: Node3D) -> XRToolsPickable:
	if collider == null:
		return null
	if collider is XRToolsPickable:
		return collider as XRToolsPickable
	return collider.get_parent() as XRToolsPickable


## The piece's own collision boxes' bounds, in its frame.
func _tab_local_box(piece: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for cs: Node in piece.get_children():
		if cs is CollisionShape3D and (cs as CollisionShape3D).shape is BoxShape3D:
			var size := ((cs as CollisionShape3D).shape as BoxShape3D).size
			var b := AABB((cs as Node3D).position - size * 0.5, size)
			box = b if first else box.merge(b)
			first = false
	return box


func _tab_shape_centre(body: Node) -> Vector3:
	for cs: Node in body.get_children():
		if cs is CollisionShape3D:
			return (cs as Node3D).position
	return Vector3.ZERO


## What the old Tab found: the first collider on the pointer layer alone, walked up (the repro, printed beside).
func _tab_pointer_only(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Node3D:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 << 20)
	q.collide_with_areas = true
	var hit := space.intersect_ray(q)
	return null if hit.is_empty() else InteractionResolver.options_host_of(hit.collider as Node)


# --- the hand ---------------------------------------------------------------------------------------------------------
func _tracked_hand() -> void:
	_hand = XRControllerTracker.new()
	_hand.name = HAND
	_hand.type = XRServer.TRACKER_CONTROLLER
	XRServer.add_tracker(_hand)
	var origin := XROrigin3D.new()
	add_child(origin)
	_ctrl = XRController3D.new()
	_ctrl.tracker = HAND
	origin.add_child(_ctrl)
	var tip := Node3D.new()
	tip.name = "PokeTip"
	_ctrl.add_child(tip)
	_pickup = FakePickup.new()
	_pickup.name = "FunctionPickup"
	_ctrl.add_child(_pickup)
	_place(FAR)
	_buttons(0.0, 0.0)


func _place(at: Vector3) -> void:
	_hand.set_pose(&"default", Transform3D(Basis(), at), Vector3.ZERO, Vector3.ZERO,
		XRPose.XR_TRACKING_CONFIDENCE_HIGH)


func _buttons(trigger: float, grip: float) -> void:
	_hand.set_input("trigger", trigger)
	_hand.set_input("grip", grip)
	_hand.set_input("trigger_click", trigger > 0.5)
	_hand.set_input("grip_click", grip > 0.5)


func _ticks(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _floor() -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10, 0.2, 10)
	cs.shape = box
	cs.position = Vector3(0, -0.1, 0)
	body.add_child(cs)
	add_child(body)


## The pull's middle in the world, wherever the drawer is now.
func _handle(ns: Nightstand) -> Vector3:
	return ns.global_transform * (Nightstand.DRAWER_HANDLE + ns.drawer_body().position)


## The way the drawer comes out, in the world: the nightstand's +Z.
func _out(ns: Nightstand) -> Vector3:
	return ns.global_basis.z.normalized()


## Shut and still, the hand away with nothing pressed.
func _reset(ns: Nightstand) -> void:
	_buttons(0.0, 0.0)
	_place(FAR)
	await _ticks(3)
	ns.drawer().set_value_no_signal(0.0)
	await _ticks(2)


## Take the handle with `action` ("trigger" / "grip"), the hand `off` metres along the drawer from the pull's middle.
func _take(ns: Nightstand, trigger: float, grip: float, off := 0.0) -> void:
	_place(_handle(ns) + _out(ns) * off)
	await _ticks(3)
	_buttons(trigger, grip)
	await _ticks(3)


# --- groups -----------------------------------------------------------------------------------------------------------
func _rig(ns: Nightstand) -> void:
	var d := ns.drawer()
	_ok(d is VRDrawer and d is VRSlider, "rig/the drawer handle is a VRDrawer (a VRSlider, so saves and netplay know it)")
	_ok(d.is_in_group(ScenePersistence.CONTROL_GROUP), "rig/the drawer is in the save's control group")
	var body_shapes := ns.drawer_body().find_children("Drawer*", "CollisionShape3D", false, false).size()
	_eq(body_shapes, Nightstand.DRAWER_BOXES.size(), "rig/the drawer body has its front, floor and four walls")
	var case_shapes := ns.find_children("Case*", "CollisionShape3D", false, false).size()
	var leg_shapes := ns.find_children("LegShape*", "CollisionShape3D", false, false).size()
	_ok(case_shapes == 6 and leg_shapes == 4, "rig/the case has six boxes and four legs (%d, %d)" % [case_shapes,
		leg_shapes])
	var drawn := ns.get_node("DrawerVisual")
	_ok(drawn.find_child("Drawer", true, false) is MeshInstance3D
		and drawn.find_child("DrawerPull", true, false) is MeshInstance3D
		and ns.drawer_body().find_children("*", "MeshInstance3D", true, false).is_empty(),
		"rig/the model's drawer and pull are drawn from DrawerVisual, not the synced body")
	_ok(ns.drawer().visual == drawn, "rig/the VRDrawer moves DrawerVisual with its body")
	var riders := ns.rider_shapes()
	_ok(riders.size() == 2 and riders[0].name == "CaseTop" and riders[1].name == "CaseBottom",
		"rig/it carries things on its top and its shelf")
	_ok(d.handle_mesh != null and d.handle_mesh.name == "DrawerPull", "rig/the handle outlined is the pull")
	_ok(ns.get_collision_exceptions().has(ns.drawer_body()), "rig/the drawer never collides with its own case")
	var leg := ns.get_node("LegShape0") as CollisionShape3D
	var foot_local := leg.transform * Vector3(0, -(leg.shape as CylinderShape3D).height / 2, 0)
	_ok(foot_local.distance_to(Nightstand.LEGS[0][1]) < 0.001, "rig/a leg's cylinder reaches its foot",
		str(foot_local))


func _contract() -> void:
	var c: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONTRACT))
	_ok(c is Dictionary, "contract/the model's contract reads")
	if not c is Dictionary:
		return
	var col: Dictionary = c["collision"]
	var same := true
	for pair: Array in [[col["carcass"], Nightstand.CASE_BOXES], [col["drawer"], Nightstand.DRAWER_BOXES]]:
		var rows: Array = pair[0]
		var mine: Array = pair[1]
		same = same and rows.size() == mine.size()
		for i in mini(rows.size(), mine.size()):
			same = same and _v3(rows[i]["centre"]).distance_to(mine[i][0]) < 1e-4 \
				and _v3(rows[i]["size"]).distance_to(mine[i][1]) < 1e-4
	_ok(same, "contract/the case and drawer boxes are the contract's")
	var legs_same := true
	for i in Nightstand.LEGS.size():
		var row: Dictionary = col["legs"][i]
		legs_same = legs_same and _v3(row["top"]).distance_to(Nightstand.LEGS[i][0]) < 1e-4 \
			and _v3(row["foot"]).distance_to(Nightstand.LEGS[i][1]) < 1e-4
	_ok(legs_same, "contract/the legs are the contract's")
	_ok(is_equal_approx(float(c["drawer_travel_m"]), Nightstand.DRAWER_TRAVEL), "contract/the drawer's travel")
	var marks := {}
	for m: Dictionary in c["markers"]:
		marks[m["node"]] = _v3(m["position"])
	_ok(marks.get("DrawerHandle", Vector3.INF).distance_to(Nightstand.DRAWER_HANDLE) < 1e-4
		and marks.get("DrawerSeat", Vector3.INF).distance_to(Nightstand.DRAWER_SEAT) < 1e-4
		and marks.get("TopSurface", Vector3.INF).distance_to(Nightstand.TOP_SURFACE) < 1e-4
		and marks.get("ShelfSurface", Vector3.INF).distance_to(Nightstand.SHELF_SURFACE) < 1e-4,
		"contract/the handle, drawer seat, top and shelf are the contract's markers")


func _v3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func _latch(ns: Nightstand) -> void:
	var d := ns.drawer()
	await _reset(ns)
	# Taken 2 cm off the pull's middle (inside its box): the drawer must not jump to the hand.
	await _take(ns, 0.9, 0.0, 0.012)
	_ok(d.is_held(), "latch/the trigger in the handle box takes hold")
	_ok(d.value < 0.01, "latch/taking hold does not jump the drawer to the hand (%.3f)" % d.value)
	var start := _handle(ns)
	for i in 10:
		_place(start + _out(ns) * (0.012 + 0.012 * (i + 1)))
		await _ticks(1)
	await _ticks(2)
	_ok(absf(d.open_distance() - 0.12) < 0.006, "latch/pulled 12 cm, it is 12 cm out (%.1f mm)" % (
		d.open_distance() * 1000.0))
	# The hand roams sideways and up; only the motion along the runners counts.
	_place(start + _out(ns) * 0.132 + Vector3(0, 0.15, 0) + ns.global_basis.x * 0.2)
	await _ticks(3)
	_ok(absf(d.open_distance() - 0.12) < 0.01 and d.is_held(),
		"latch/moving across the runners leaves it where it is, still held (%.1f mm)" % (d.open_distance() * 1000.0))
	_place(_handle(ns) + _out(ns) * 0.6)
	await _ticks(3)
	_ok(is_equal_approx(d.value, 1.0), "latch/pulled past the end it stops at its full travel (%.3f)" % d.value)
	_place(_handle(ns) - _out(ns) * 0.6)
	await _ticks(3)
	_ok(is_equal_approx(d.value, 0.0), "latch/pushed past shut it stops shut (%.3f)" % d.value)
	await _wait_until(func() -> bool: return ns.drawer_body().position.length() < 0.001, 1.0)
	var body_at := ns.drawer_body().position
	_ok(body_at.length() < 0.001, "latch/shut, the drawer body follows back to where it was modelled", str(body_at))
	_buttons(0.0, 0.0)
	await _ticks(3)
	_ok(not d.is_held(), "latch/letting the trigger go lets go")
	# A trigger already held as the hand arrives does not take hold (re-arm).
	_place(FAR)
	_buttons(0.9, 0.0)
	await _ticks(3)
	_place(_handle(ns))
	await _ticks(3)
	_ok(not d.is_held(), "latch/a trigger already down as the hand arrives does not take hold")
	await _reset(ns)


func _grip(ns: Nightstand) -> void:
	var d := ns.drawer()
	await _reset(ns)
	_place(_handle(ns))
	await _ticks(3)
	_ok(not _pickup.enabled, "grip/a hand in the handle box has its pickup muted, so a squeeze cannot lift the nightstand")
	_buttons(0.0, 0.9)
	await _ticks(3)
	_ok(d.is_held(), "grip/the grip takes hold too")
	_place(_handle(ns) + _out(ns) * 0.08)
	await _ticks(3)
	_ok(d.open_distance() > 0.06, "grip/and the drawer follows it (%.1f mm)" % (d.open_distance() * 1000.0))
	_ok(not _pickup.enabled, "grip/the pickup stays muted while held")
	_buttons(0.0, 0.0)
	_place(FAR)
	await _ticks(4)
	_ok(_pickup.enabled, "grip/the pickup is handed back once the hand leaves")
	d.grip_engages = false
	await _ticks(2)
	_place(_handle(ns))
	await _ticks(3)
	_ok(_pickup.enabled, "grip/control: with grip_engages off nothing is muted")
	d.grip_engages = true
	await _reset(ns)


func _coast(ns: Nightstand) -> void:
	var d := ns.drawer()
	await _reset(ns)
	await _take(ns, 0.9, 0.0)
	var start := _handle(ns)
	# A flick: 1 m/s for six frames, then let go moving.
	for i in 6:
		_place(start + _out(ns) * (0.0167 * (i + 1)))
		await _ticks(1)
	_buttons(0.0, 0.0)
	var at_release := d.open_distance()
	await _ticks(2)
	_place(FAR)
	_ok(d.is_moving(), "coast/let go moving, it slides on")
	var t0 := Time.get_ticks_msec()
	await _wait_until(func() -> bool: return not d.is_moving(), 3.0)
	_ok(d.open_distance() > at_release + 0.05,
		"coast/it slid on past where it was let go (%.0f -> %.0f mm)" % [at_release * 1000.0, d.open_distance() * 1000.0])
	_ok(not d.is_moving(), "coast/and came to rest by friction (%d ms)" % (Time.get_ticks_msec() - t0))
	# A slow let-go does not coast.
	await _take(ns, 0.9, 0.0)
	var s2 := _handle(ns)
	_place(s2 + _out(ns) * 0.03)
	await _ticks(20)
	_buttons(0.0, 0.0)
	await _ticks(2)
	_ok(not d.is_moving(), "coast/control: let go still, it stays")
	_place(FAR)
	await _ticks(3)
	# Coasting outlasts the widget sleep (PokeWake: 30 idle frames with no hand near).
	d.friction = 0.25
	d.restitution = 0.0
	d.set_value_no_signal(0.1)
	d._speed = 0.5
	d._coasting = true
	d.set_process(true)
	await _ticks(PokeWake.SLEEP_AFTER + 12)
	_ok(d.is_processing() and (d.is_moving() or is_equal_approx(d.value, 1.0)),
		"coast/a coasting drawer does not fall asleep mid-slide (%.2f)" % d.value)
	await _wait_until(func() -> bool: return not d.is_moving(), 4.0)
	_ok(is_equal_approx(d.value, 1.0), "coast/a hard flick runs it to the open stop (%.3f)" % d.value)
	d.friction = 1.6
	d.restitution = 0.15
	await _reset(ns)


func _soft(ns: Nightstand) -> void:
	var d := ns.drawer()
	await _reset(ns)
	d.set_value(0.01 / Nightstand.DRAWER_TRAVEL)
	await _wait_until(func() -> bool: return d.value <= 0.0, 2.0)
	_ok(d.value <= 0.0, "soft/left 10 mm out, it eases itself shut (%.1f mm)" % (d.open_distance() * 1000.0))
	d.set_value(0.03 / Nightstand.DRAWER_TRAVEL)
	await _ticks(20)
	_ok(absf(d.open_distance() - 0.03) < 0.0005, "soft/control: left 30 mm out, it stays (%.1f mm)" % (
		d.open_distance() * 1000.0))
	await _reset(ns)


func _push(ns: Nightstand) -> void:
	var d := ns.drawer()
	await _reset(ns)
	d.set_value_no_signal(0.6)
	await _ticks(2)
	var out := _out(ns)
	var right := ns.global_basis.x.normalized()
	# The front's face is 28 mm behind the pull's axis; a fingertip 10 cm to the right of the pull, on the front.
	var face := _handle(ns) - out * 0.028 + right * 0.1
	_place(face + out * 0.03)
	await _ticks(3)
	for i in 8:
		_place(face - out * 0.01 * (i + 1))
		await _ticks(1)
	await _ticks(2)
	_ok(d.open_distance() < 0.15 - 0.05, "push/a fingertip pressing the front pushes it in (%.0f -> %.0f mm)" % [
		150.0, d.open_distance() * 1000.0])
	_place(FAR)
	await _ticks(3)
	# Reaching INTO the open drawer (arriving behind the front, inside the box) never shuts it.
	d.set_value_no_signal(0.6)
	await _ticks(2)
	var inside := _handle(ns) - out * 0.1 + right * 0.1
	_place(inside)
	await _ticks(3)
	_place(inside - out * 0.05)
	await _ticks(3)
	_ok(absf(d.open_distance() - 0.15) < 0.001, "push/a hand reaching into the drawer does not shut it (%.0f mm)" % (
		d.open_distance() * 1000.0))
	_place(FAR)
	await _ticks(3)
	# A still fingertip just in front of the drawer, and the drawer slides out onto it (set from code, as a peer's
	# move or a coast would): the face passing the tip is not the tip pushing.
	d.set_value_no_signal(0.2)
	await _ticks(2)
	_place(_handle(ns) - out * 0.028 + right * 0.1 + out * 0.01)
	await _ticks(3)
	d.set_value(0.4)
	await _ticks(6)
	_ok(absf(d.value - 0.4) < 0.001, "push/the drawer sliding out onto a still fingertip is not pushed back (%.3f)" % d.value)
	await _reset(ns)


## A hand INSIDE a part-open drawer pushing out against the inside of its front opens it, following the fingertip; a
## hand resting in it, or moving back in, does not; and one outside the drawer moving away is not inside it.
func _pull(ns: Nightstand) -> void:
	var d := ns.drawer()
	await _reset(ns)
	d.set_value_no_signal(0.4)
	await _ticks(2)
	var out := _out(ns)
	var up := ns.global_basis.y.normalized()
	var right := ns.global_basis.x.normalized()
	# The inside of the front is 56 mm behind the pull's axis; the pull is 51 mm over the drawer's floor. A fingertip
	# 6 cm inside the drawer, 3 cm below the pull, 10 cm right of the middle.
	var inner_face := _handle(ns) - out * 0.056 - up * 0.03 + right * 0.1
	var start := d.open_distance()
	_place(inner_face - out * 0.06)
	await _ticks(4)
	_ok(absf(d.open_distance() - start) < 0.001, "pull/a hand resting inside the drawer moves nothing (%.0f mm)" % (
		d.open_distance() * 1000.0))
	for i in 18:
		_place(inner_face - out * 0.06 + out * 0.006 * (i + 1))
		await _ticks(1)
	await _ticks(2)
	_ok(d.open_distance() - start > 0.035, "pull/a fingertip inside pushing out on the inside of the front opens it (%.0f -> %.0f mm)" % [
		start * 1000.0, d.open_distance() * 1000.0])
	# And back in: the drawer stays where it was pushed (the hand leaving it is not a pull).
	var at := d.open_distance()
	var tip := inner_face - out * 0.06 + out * 0.108
	for i in 10:
		_place(tip - out * 0.01 * (i + 1))
		await _ticks(1)
	await _ticks(10)
	_ok(absf(d.open_distance() - at) < 0.01, "pull/the hand going back in leaves it out (%.0f mm, was %.0f)" % [
		d.open_distance() * 1000.0, at * 1000.0])
	_place(FAR)
	await _ticks(3)
	# Arriving from OUTSIDE (in front of the drawer) and moving away: not a hand in the drawer.
	d.set_value_no_signal(0.4)
	await _ticks(2)
	var before := d.open_distance()
	var outside := _handle(ns) + out * 0.06 - up * 0.03 + right * 0.1
	_place(outside)
	await _ticks(3)
	for i in 6:
		_place(outside + out * 0.01 * (i + 1))
		await _ticks(1)
	await _ticks(2)
	_ok(absf(d.open_distance() - before) < 0.001, "pull/a hand outside the drawer moving away does not pull it (%.0f mm)" % (
		d.open_distance() * 1000.0))
	await _reset(ns)
	# The Mission chest's drawers are built by FurnitureDrawers from its contract: its bottom drawer, from inside.
	var chest := ScenePersistence.load_scene(ScenePersistence.PLAIN_SCENES["mission_chest"]).instantiate() as DrawerFurniture
	chest.position = Vector3(-3.0, 0.0, 3.0)
	add_child(chest)
	await _ticks(3)
	var cd: VRDrawer = chest.drawers()[chest.drawers().size() - 1]
	cd.set_value_no_signal(0.4)
	await _ticks(3)
	var c0 := cd.open_distance()
	var face_at := func(along: float) -> Vector3:
		return cd.global_transform * Vector3(cd.pull_face_centre.x + 0.05, cd.pull_face_centre.y,
			cd.pull_face_offset + cd.open_distance() + along)
	var first: Vector3 = face_at.call(-0.06)
	_place(first)
	await _ticks(4)
	for i in 18:
		_place(first + cd.global_basis.z.normalized() * 0.006 * (i + 1))
		await _ticks(1)
	await _ticks(2)
	_ok(cd.open_distance() - c0 > 0.035, "pull/the Mission chest's drawer, pushed out from inside, opens (%.0f -> %.0f mm)" % [
		c0 * 1000.0, cd.open_distance() * 1000.0])
	_place(FAR)
	chest.queue_free()
	await _ticks(3)


func _save(ns: Nightstand) -> void:
	var d := ns.drawer()
	await _reset(ns)
	d.set_value(0.6)
	await _ticks(2)
	var sp := ScenePersistence.new()
	var records: Array = sp._serialize_articulated_controls(ns)
	var found := false
	for rec: Dictionary in records:
		if str(rec.get("path", "")) == "DrawerHandle" and str(rec.get("kind", "")) == "slider" \
				and is_equal_approx(float(rec.get("value", -1.0)), 0.6):
			found = true
	_ok(found, "save/the drawer is saved as DrawerHandle's slider value", str(records))
	var ns2 := NIGHTSTAND.instantiate() as Nightstand
	ns2.position = Vector3(-1.5, 0, 1.0)
	add_child(ns2)
	await _ticks(3)
	_ok(ns2.drawer().value == 0.0, "save/control: a fresh nightstand's drawer is shut")
	sp._restore_articulated_controls(ns2, records)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_ok(absf(ns2.drawer_body().position.z - 0.15) < 0.001, "save/a restore puts the drawer straight there, no slide (%.1f mm two ticks on)" % (
		ns2.drawer_body().position.z * 1000.0))
	await _ticks(3)
	_ok(absf(ns2.drawer().open_distance() - 0.15) < 0.001
		and absf(ns2.drawer_body().position.z - 0.15) < 0.001,
		"save/restored, the drawer is 150 mm out and its body with it (%.1f mm)" % (
			ns2.drawer_body().position.z * 1000.0))
	_ok(not ns2.drawer().is_moving(), "save/a restore does not set it sliding")
	_ok(ScenePersistence.PLAIN_SCENES.has("nightstand") and ScenePersistence.saved_kind_types().has("nightstand"),
		"save/the nightstand spawns and saves as nightstand")
	var spawnable := false
	for row: Array in SpawnCatalog.FURNITURE:
		spawnable = spawnable or row[1] == "nightstand"
	_ok(spawnable, "save/it is on the spawn menu's Furniture tab")
	ns2.queue_free()
	await _reset(ns)


func _carry(ns: Nightstand) -> void:
	var d := ns.drawer()
	await _reset(ns)
	await _ticks(30)
	var cube := RigidBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.08, 0.03, 0.1)
	cs.shape = box
	cube.add_child(cs)
	cube.mass = 0.2
	# As every pickable in the game has it (HeldObjectPhysics): a body that settles with it rests a few mm INTO a floor,
	# and without it these boxes rode a lifted drawer at speeds where a real thing fell out (2026-11-12).
	cube.continuous_cd = true
	cube.collision_layer = 4          # a room object's layer and mask, as the nightstand's own
	cube.collision_mask = 196613
	var pm := PhysicsMaterial.new()
	pm.friction = 0.8
	cube.physics_material_override = pm
	add_child(cube)
	cube.global_position = ns.global_transform * (Nightstand.DRAWER_SEAT + Vector3(0, 0.02, 0))
	for i in 45:
		await get_tree().physics_frame
	var rest := cube.global_position
	var seat := ns.global_transform * Nightstand.DRAWER_SEAT
	_ok(absf(rest.y - (seat.y + 0.015)) < 0.006, "carry/a box laid in the drawer rests on its floor (%.1f mm up)" % (
		(rest.y - seat.y) * 1000.0))
	await _take(ns, 0.9, 0.0)
	var start := _handle(ns)
	for i in 40:
		_place(start + _out(ns) * (0.005 * (i + 1)))
		await get_tree().physics_frame
	for i in 20:
		await get_tree().physics_frame
	var moved := (cube.global_position - rest).dot(_out(ns))
	_ok(absf(moved - d.open_distance()) < 0.03 and d.open_distance() > 0.15,
		"carry/pulled out %.0f mm, the box rode %.0f mm with it" % [d.open_distance() * 1000.0, moved * 1000.0])
	_ok(cube.global_position.y > seat.y, "carry/and is still in the drawer, not through its floor")
	_buttons(0.0, 0.0)
	_place(FAR)
	cube.queue_free()
	await _reset(ns)


## Pick the nightstand up as xr-tools does (frozen, on the held layer, nothing collides with it, its riders noted) and
## carry it as a hand would: 1.1 m across, 0.25 m up and a quarter turn in 1.6 s, with an 8 Hz tremor. A box in the
## drawer, one on the shelf and one on the top must come with it, and the drawer must never trail the case.
func _haul(ns: Nightstand) -> void:
	var d := ns.drawer()
	await _reset(ns)
	var boxes := {}
	for spot: String in ["drawer", "shelf", "top"]:
		var at: Vector3 = {"drawer": Nightstand.DRAWER_SEAT, "shelf": Nightstand.SHELF_SURFACE,
			"top": Nightstand.TOP_SURFACE}[spot]
		boxes[spot] = _loose_box(ns.global_transform * (at + Vector3(0.0, 0.03, 0.0)))
	for i in 60:
		await get_tree().physics_frame
	var local_before := {}
	for spot: String in boxes:
		local_before[spot] = ns.global_transform.affine_inverse() * (boxes[spot] as RigidBody3D).global_position
	var start := ns.global_transform
	ns.freeze = true
	ns.collision_layer = 1 << 16
	ns.collision_mask = 0
	ns.picked_up.emit(ns)          # as pick_up() does: HeldPhysics notes the riders, the nightstand couples its drawer
	var t := [0.0]
	var worst_lag := [0.0]
	var worst_body := [0.0]
	var mid := [false]
	var mover := Mover.new()
	mover.step = func(delta: float) -> void:
		t[0] += delta
		var u := clampf(t[0] / 1.6, 0.0, 1.0)
		var e := u * u * (3.0 - 2.0 * u)
		var tremor := Vector3(sin(t[0] * TAU * 8.0), sin(t[0] * TAU * 7.0 + 1.0), 0.0) * 0.004
		var turned := start.basis.rotated(Vector3.UP, e * PI * 0.5)
		ns.global_transform = Transform3D(turned, start.origin + Vector3(1.1 * e, 0.25 * sin(PI * u), 0.0) + tremor)
	add_child(mover)
	for i in 160:
		await get_tree().process_frame
		# What is DRAWN: the drawer's front against the case it belongs in, interpolated as the renderer sees them.
		var drawn := _drawn_drawer(ns)
		var want := ns.get_global_transform_interpolated() * Vector3(0, 0, d.open_distance())
		worst_lag[0] = maxf(worst_lag[0], drawn.distance_to(want))
		# What COLLIDES: the drawer body as the physics server has it, against the case as it is now.
		worst_body[0] = maxf(worst_body[0], _drawer_body_error(ns))
		if i == 80:
			# About 1 m/s here: under CarryContents' latch speed, so what is in it is ordinary physics, not frozen.
			# Carried: what is in it is held in place (CarryContents), and let go again once it is put down.
			mid[0] = ns.carry().is_latched(boxes["drawer"]) and (boxes["drawer"] as RigidBody3D).freeze
	mover.queue_free()
	for i in 10:
		await get_tree().physics_frame
	ns.freeze = false
	ns.collision_layer = 4
	ns.collision_mask = 196613
	ns.dropped.emit(ns)
	for i in 90:
		await get_tree().physics_frame
	_ok(worst_lag[0] < 0.004, "haul/the drawer never trails the case it is carried in (worst %.1f mm)" % (
		worst_lag[0] * 1000.0))
	_ok(mid[0], "haul/carried, what is in the drawer is held in place (CarryContents)")
	_ok(not ns.carry().is_latched(boxes["drawer"]) and not (boxes["drawer"] as RigidBody3D).freeze,
		"haul/put down, what is in the drawer is let go to ordinary physics")
	_ok(worst_body[0] < 0.02, "haul/the drawer's COLLISION body keeps up with the case while carried (worst %.1f mm)" % (
		worst_body[0] * 1000.0))
	_ok(_drawer_body_error(ns) < 0.001, "haul/put down, the drawer's collision body is where the drawer is drawn (%.1f mm)" % (
		_drawer_body_error(ns) * 1000.0))
	for spot: String in boxes:
		var b := boxes[spot] as RigidBody3D
		var local_after := ns.global_transform.affine_inverse() * b.global_position
		var moved: float = (local_after - local_before[spot]).length()
		# Ordinary physics carries these at ~1 m/s (under CarryContents' latch speed for a 30 mm box), and they slide
		# a little as it turns and stops: 30-33 mm, flapping on a 30 mm limit with the machine's load. "Comes with it"
		# means not left behind or lost, which is metres, not centimetres.
		_ok(moved < 0.05, "haul/a box %s comes with it (%.0f mm from where it lay in it)" % [
			"in the drawer" if spot == "drawer" else "on the " + spot, moved * 1000.0])
		b.queue_free()
	ns.global_transform = start
	for i in 10:
		await get_tree().physics_frame
	await _reset(ns)


## Where the drawer's pull is DRAWN this frame: the model's pull node (its origin is the model's, the nightstand's
## own origin with the drawer shut), interpolated as the renderer sees it.
func _drawn_drawer(ns: Nightstand) -> Vector3:
	var pull := ns.drawer().handle_mesh
	return pull.get_global_transform_interpolated().origin if pull != null else Vector3.INF


func _loose_box(at: Vector3) -> RigidBody3D:
	var cube := RigidBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.08, 0.03, 0.1)
	cs.shape = box
	cube.add_child(cs)
	cube.mass = 0.2
	# As every pickable in the game has it (HeldObjectPhysics): a body that settles with it rests a few mm INTO a floor,
	# and without it these boxes rode a lifted drawer at speeds where a real thing fell out (2026-11-12).
	cube.continuous_cd = true
	cube.collision_layer = 4
	cube.collision_mask = 196613
	var pm := PhysicsMaterial.new()
	pm.friction = 0.8
	cube.physics_material_override = pm
	add_child(cube)
	cube.global_position = at
	return cube


## Hauled hard: the same path in 0.3 s (peaks near 6 m/s) tipped 25 degrees on the way, and stopped dead. Things in the
## SHUT drawer must still be IN it. Riding by friction with nothing over them, two of three boxes left it; the drawer
## has a lid while the nightstand is held (Nightstand._physics_process).
func _rough_haul(ns: Nightstand) -> void:
	await _reset(ns)
	var inner := AABB(Vector3(-0.198, 0.458, -0.123), Vector3(0.396, 0.082, 0.27))
	var boxes: Array[RigidBody3D] = []
	for x: float in [-0.12, 0.0, 0.12]:
		boxes.append(_loose_box(ns.global_transform * (Nightstand.DRAWER_SEAT + Vector3(x, 0.03, 0.0))))
	for i in 60:
		await get_tree().physics_frame
	var start := ns.global_transform
	ns.freeze = true
	ns.collision_layer = 1 << 16
	ns.collision_mask = 0
	ns.picked_up.emit(ns)          # as pick_up() does: HeldPhysics notes the riders, the nightstand couples its drawer
	var t := [0.0]
	var mover := Mover.new()
	mover.step = func(delta: float) -> void:
		t[0] += delta
		var u := clampf(t[0] / 0.3, 0.0, 1.0)
		var e := u * u * (3.0 - 2.0 * u)
		ns.global_transform = Transform3D(start.basis.rotated(Vector3.UP, e * PI * 0.5).rotated(Vector3.RIGHT,
			sin(PI * u) * 0.44),
			start.origin + Vector3(1.1 * e, 0.25 * sin(PI * u), 0.0))
	add_child(mover)
	for i in 70:
		await get_tree().physics_frame
	# Gone NOW, not at the frame's end: queued, it moved the nightstand once more after it was let go, a teleport with
	# nothing carrying what is in it (CarryContents follows a HELD piece). A hand lets go outside the physics step.
	mover.free()
	ns.freeze = false
	ns.collision_layer = 4
	ns.collision_mask = 196613
	ns.dropped.emit(ns)
	for i in 60:
		await get_tree().physics_frame
	_ok(boxes.all(func(b: RigidBody3D) -> bool: return not b.freeze and not ns.carry().is_latched(b)),
		"haul/put down, nothing in it is frozen or held")
	var kept := 0
	var where := []
	for b in boxes:
		var local := ns.global_transform.affine_inverse() * b.global_position
		where.append((local * 1000.0).round())
		if inner.grow(0.012).has_point(local):
			kept += 1
		b.queue_free()
	_ok(kept == boxes.size(), "haul/hauled hard and stopped dead, every box is still in the drawer (%d of %d: %s)" % [
		kept, boxes.size(), str(where)])
	ns.global_transform = start
	for i in 10:
		await get_tree().physics_frame
	await _reset(ns)


## How far the drawer body the PHYSICS SERVER has (what things in the drawer collide with) is from where the drawer is.
func _drawer_body_error(ns: Nightstand) -> float:
	var server: Transform3D = PhysicsServer3D.body_get_state(ns.drawer_body().get_rid(),
		PhysicsServer3D.BODY_STATE_TRANSFORM)
	var want := ns.global_transform * Transform3D(Basis(), Vector3(0, 0, ns.drawer().open_distance()))
	return server.origin.distance_to(want.origin)


## The REAL hold: xr-tools' own pick_up() by a real XRToolsFunctionPickup on the hand, carried by moving the hand, and
## let_go() with the nightstand 0.3 m up, so it drops. What is in the drawer must come along and, once it has all
## settled, the drawer must hold nothing invisible: a box put in afterwards lies on the drawer's floor.
func _real_hold(ns: Nightstand) -> void:
	await _reset(ns)
	var drawer_box := _loose_box(ns.global_transform * (Nightstand.DRAWER_SEAT + Vector3(0.0, 0.03, 0.0)))
	for i in 60:
		await get_tree().physics_frame
	var local_before := ns.global_transform.affine_inverse() * drawer_box.global_position
	var hand := load("res://addons/godot-xr-tools/functions/function_pickup.tscn").instantiate() as Node3D
	hand.name = "RealPickup"
	_ctrl.add_child(hand)
	var start := ns.global_transform
	# The hand where the nightstand's origin is, so the grab's pull-in has nothing to pull.
	_place(start.origin)
	await _ticks(3)
	ns.pick_up(hand)
	var worst_body := 0.0
	for i in 120:
		var u := clampf(i / 90.0, 0.0, 1.0)
		var e := u * u * (3.0 - 2.0 * u)
		_place(start.origin + Vector3(0.9 * e, 0.3 * e, 0.0))
		await get_tree().physics_frame
		worst_body = maxf(worst_body, _drawer_body_error(ns))
	ns.let_go(hand, Vector3.ZERO, Vector3.ZERO)
	for i in 150:
		await get_tree().physics_frame
	var settled_err := _drawer_body_error(ns)
	var local_after := ns.global_transform.affine_inverse() * drawer_box.global_position
	_ok(worst_body < 0.02, "real/held by xr-tools, the drawer's collision body keeps up (worst %.1f mm)" % (
		worst_body * 1000.0))
	_ok(settled_err < 0.002, "real/dropped and settled, the collision body is where the drawer is (%.1f mm)" % (
		settled_err * 1000.0))
	_ok((local_after - local_before).length() < 0.03 and not drawer_box.freeze,
		"real/the box in the drawer came along and is loose again (%.0f mm, frozen %s)" % [
		(local_after - local_before).length() * 1000.0, drawer_box.freeze])
	var probe := _loose_box(ns.global_transform * (Nightstand.DRAWER_SEAT + Vector3(0.1, 0.03, 0.06)))
	for i in 90:
		await get_tree().physics_frame
	var up := (ns.global_transform.affine_inverse() * probe.global_position).y - Nightstand.DRAWER_SEAT.y
	_ok(absf(up - 0.015) < 0.004, "real/a box put in afterwards lies on the drawer's floor, nothing invisible under it (%.1f mm up)" % (
		up * 1000.0))
	print("[vr_drawer] real: nightstand at %s, drawer body server %s" % [ns.global_position,
		(PhysicsServer3D.body_get_state(ns.drawer_body().get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM) as Transform3D).origin])
	probe.queue_free()
	drawer_box.queue_free()
	hand.queue_free()
	ns.global_transform = start
	for i in 10:
		await get_tree().physics_frame
	await _reset(ns)


## Held the way a RAY grab holds (frozen, on the held layer, and no picked_up / dropped from the pickable at all):
## what is in the drawer must still be held and, the most important half, let go when it is.
func _ray_hold(ns: Nightstand) -> void:
	await _reset(ns)
	var box := _loose_box(ns.global_transform * (ns.drawer_seat_local() + Vector3(0, 0.03, 0)))
	for i in 45:
		await get_tree().physics_frame
	ns.freeze = true
	ns.collision_layer = ns.picked_up_layer
	ns.collision_mask = 0
	for i in 5:
		await get_tree().physics_frame
	var on := ns.carry().is_latched(box)
	ns.freeze = false
	ns.collision_layer = 4
	ns.collision_mask = 196613
	for i in 5:
		await get_tree().physics_frame
	_ok(on and not ns.carry().is_latched(box) and not box.freeze,
		"real/held and let go by a ray (no signals), what is in the drawer is held, then let go")
	box.queue_free()
	await _reset(ns)


## The Mission pair, built from their contracts by DrawerFurniture: every drawer is its own VRDrawer that moves its
## own body and drawing and no other, carries what is in it, gets a lid while the piece is held, and saves.
func _mission() -> void:
	for v: Array in [["mission_nightstand", 2], ["mission_chest", 6]]:
		var piece := ScenePersistence.load_scene(ScenePersistence.PLAIN_SCENES[v[0]]).instantiate() as DrawerFurniture
		piece.position = Vector3(-3.0, 0.0, 2.0) if v[0] == "mission_chest" else Vector3(3.0, 0.0, 2.0)
		add_child(piece)
		await _ticks(3)
		var ds := piece.drawers()
		_eq(ds.size(), v[1], "mission/%s has its %d drawers" % [v[0], v[1]])
		if ds.size() != v[1]:
			piece.queue_free()
			continue
		# Its type comes from the instance (`type_id`, as a Seat's), so saved_kind_types() cannot list it: save one.
		var saved_type := str(ScenePersistence.new()._serialize_kind(piece, 1, {}).get("type", ""))
		_ok(ScenePersistence.PLAIN_SCENES.has(v[0]) and saved_type == v[0],
			"mission/%s spawns and saves as itself (saved as '%s')" % [v[0], saved_type])
		var tops := piece.rider_shapes()
		_ok(tops.size() == 1 and String(tops[0].name).begins_with("CaseTop_"),
			"mission/%s carries things on its top (and not its top rail)" % v[0])
		_ok(ds.all(func(d: VRDrawer) -> bool: return d.handle_mesh != null and d.visual != null),
			"mission/%s: every drawer is drawn from its own visual and outlined" % v[0])
		# Pull the LAST drawer out by its handle; only it moves.
		var k := ds.size() - 1
		var d := ds[k]
		var others_before := []
		for j in ds.size():
			others_before.append(piece.drawer_body(j).position)
		var box := _loose_box(piece.global_transform * (piece.drawer_seat_local(k) + Vector3(0, 0.03, 0)))
		for i in 45:
			await get_tree().physics_frame
		var rest := box.global_position
		var start := d.global_position
		var out := piece.global_basis.z
		_place(start)
		await _ticks(3)
		_buttons(0.9, 0.0)
		await _ticks(3)
		for i in 40:
			_place(start + out * (0.005 * (i + 1)))
			await get_tree().physics_frame
		_buttons(0.0, 0.0)
		_place(FAR)
		for i in 30:
			await get_tree().physics_frame
		var opened := d.open_distance()
		var moved_ok := absf(piece.drawer_body(k).position.z - opened) < 0.003 			and absf((piece.get_node("DrawerVisual%d" % (k + 1)) as Node3D).position.z - opened) < 0.003
		var others_still := true
		for j in ds.size():
			if j != k:
				others_still = others_still and piece.drawer_body(j).position.is_equal_approx(others_before[j])
		_ok(opened > 0.15 and moved_ok, "mission/%s: its bottom drawer pulls out %.0f mm, body and drawing with it" % [
			v[0], opened * 1000.0])
		_ok(others_still, "mission/%s: the other drawers stay shut" % v[0])
		var rode := (box.global_position - rest).dot(out)
		_ok(absf(rode - opened) < 0.03, "mission/%s: a box in it rode out %.0f of %.0f mm" % [v[0], rode * 1000.0,
			opened * 1000.0])
		box.queue_free()
		# Carried, what is in a drawer is held in place (CarryContents); put down, it is let go.
		var held_box := _loose_box(piece.global_transform * (piece.drawer_seat_local(0) + Vector3(0, 0.03, 0)))
		for i in 45:
			await get_tree().physics_frame
		piece.freeze = true
		piece.collision_layer = piece.picked_up_layer
		piece.collision_mask = 0
		for i in 4:
			await get_tree().physics_frame
		var was_held := piece.carry().is_latched(held_box)
		piece.freeze = false
		piece.collision_layer = 4
		piece.collision_mask = 196613
		for i in 4:
			await get_tree().physics_frame
		_ok(was_held and not piece.carry().is_latched(held_box) and not held_box.freeze,
			"mission/%s: carried, what is in its drawer is held in place; put down, it is let go" % v[0])
		held_box.queue_free()
		# Saved and restored on a fresh piece.
		var sp := ScenePersistence.new()
		var records: Array = sp._serialize_articulated_controls(piece)
		var fresh := ScenePersistence.load_scene(ScenePersistence.PLAIN_SCENES[v[0]]).instantiate() as DrawerFurniture
		fresh.position = piece.position + Vector3(0, 0, 2.0)
		add_child(fresh)
		await _ticks(3)
		sp._restore_articulated_controls(fresh, records)
		for i in 3:
			await get_tree().physics_frame
		_ok(absf(fresh.drawers()[k].open_distance() - opened) < 0.001
			and absf(fresh.drawer_body(k).position.z - opened) < 0.002,
			"mission/%s: saved and restored, that drawer is %.0f mm out again" % [v[0], opened * 1000.0])
		fresh.queue_free()
		piece.queue_free()
		await _ticks(2)


## The beds with drawers (ContractSeat, its drawers built by FurnitureDrawers as the Mission pair's): they come out of
## the bed's SIDE (+X), each moves its own body and drawing, clear of the mattress at full travel, gets a lid while
## the bed is held, and saves. The bed is turned, so a drawer that slid along the bed's Z instead shows.
func _beds() -> void:
	for v: Array in [["bed_captain", 3], ["bed_captain_navy", 3], ["bed_waterbed", 2]]:
		var piece := ScenePersistence.load_scene(ScenePersistence.PLAIN_SCENES[v[0]]).instantiate() as ContractSeat
		piece.transform = Transform3D(Basis(Vector3.UP, 0.6), Vector3(4.0, 0.0, -3.0))
		add_child(piece)
		await _ticks(3)
		var ds := piece.drawers()
		_eq(ds.size(), v[1], "beds/%s has its %d drawers" % [v[0], v[1]])
		if ds.size() != v[1]:
			piece.queue_free()
			continue
		_ok(ds.all(func(d: VRDrawer) -> bool: return d.handle_mesh != null and d.visual != null),
			"beds/%s: every drawer is drawn from its own visual and outlined" % v[0])
		var out := piece.global_basis.x
		_ok(ds.all(func(d: VRDrawer) -> bool: return (d.global_basis * d.axis_local).normalized().dot(out) > 0.999),
			"beds/%s: every drawer slides out of the bed's side (+X)" % v[0])
		var k := 0
		var d := ds[k]
		var body := piece.get_node("DrawerBody%d" % (k + 1)) as Node3D
		var others_before := []
		for j in ds.size():
			others_before.append((piece.get_node("DrawerBody%d" % (j + 1)) as Node3D).position)
		var start := d.global_position
		_place(start)
		await _ticks(3)
		_buttons(0.9, 0.0)
		await _ticks(3)
		for i in 120:
			_place(start + out * (0.005 * (i + 1)))
			await get_tree().physics_frame
		_buttons(0.0, 0.0)
		_place(FAR)
		for i in 30:
			await get_tree().physics_frame
		var opened := d.open_distance()
		var visual := piece.get_node("DrawerVisual%d" % (k + 1)) as Node3D
		_ok(opened > d.travel - 0.01 and absf(body.position.x - opened) < 0.003 and absf(body.position.z) < 0.001
			and absf(visual.position.x - opened) < 0.003,
			"beds/%s: its first drawer pulls all the way out of the side, %.0f of %.0f mm, body and drawing with it" % [
			v[0], opened * 1000.0, d.travel * 1000.0])
		var others_still := true
		for j in ds.size():
			if j != k:
				others_still = others_still and (piece.get_node("DrawerBody%d" % (j + 1)) as Node3D).position.is_equal_approx(others_before[j])
		_ok(others_still, "beds/%s: the other drawers stay shut" % v[0])
		# At full travel the drawer (its walls and its lid) is below the mattress and every bedding box, so the bedding
		# never stands in its way.
		var bedding_floor := INF
		for row: Dictionary in (piece.contract()["collision"] as Dictionary).get("bedding", []):
			bedding_floor = minf(bedding_floor, float(row["centre"][1]) - float(row["size"][1]) * 0.5)
		var drawer_top := -INF
		for j in ds.size():
			var b := piece.get_node("DrawerBody%d" % (j + 1)) as Node3D
			for cs: CollisionShape3D in b.find_children("*", "CollisionShape3D", false, false):
				drawer_top = maxf(drawer_top, cs.position.y + (cs.shape as BoxShape3D).size.y * 0.5)
		_ok(drawer_top < bedding_floor, "beds/%s: the drawers' tops (%.0f mm) are under the bedding (%.0f mm)" % [
			v[0], drawer_top * 1000.0, bedding_floor * 1000.0])
		# Carried, what is in a drawer is held in place (CarryContents); put down, it is let go.
		var held_box := _loose_box(piece.global_transform * (piece.drawer_seat_local(0) + Vector3(0, 0.03, 0)))
		for i in 45:
			await get_tree().physics_frame
		piece.freeze = true
		piece.collision_layer = piece.picked_up_layer
		piece.collision_mask = 0
		for i in 4:
			await get_tree().physics_frame
		var was_held := piece.carry().is_latched(held_box)
		piece.freeze = false
		piece.collision_layer = 4
		piece.collision_mask = 196613
		for i in 4:
			await get_tree().physics_frame
		_ok(was_held and not piece.carry().is_latched(held_box) and not held_box.freeze,
			"beds/%s: carried, what is in its drawer is held in place; put down, it is let go" % v[0])
		held_box.queue_free()
		# Saved and restored on a fresh bed.
		var sp := ScenePersistence.new()
		var records: Array = sp._serialize_articulated_controls(piece)
		var fresh := ScenePersistence.load_scene(ScenePersistence.PLAIN_SCENES[v[0]]).instantiate() as ContractSeat
		fresh.position = Vector3(-4.0, 0.0, -6.0)
		add_child(fresh)
		await _ticks(3)
		sp._restore_articulated_controls(fresh, records)
		for i in 3:
			await get_tree().physics_frame
		var fresh_body := fresh.get_node("DrawerBody%d" % (k + 1)) as Node3D
		_ok(absf(fresh.drawers()[k].open_distance() - opened) < 0.001 and absf(fresh_body.position.x - opened) < 0.002,
			"beds/%s: saved and restored, that drawer is %.0f mm out again" % [v[0], opened * 1000.0])
		fresh.queue_free()
		piece.queue_free()
		await _ticks(2)


## Opened, then the piece carried and put down, the drawer must still be taken by its handle: with xr-tools' REAL
## pickup as the hand's FunctionPickup (what PokeTip and the mute read), by a hand grab and by a ray grab.
## The living-room set (2026-11-14): every piece builds what its contract lists; every drawer and SLIDING door opens to
## its travel along its axis and back; two overlapping sliders keep to their own tracks; every HINGED door swings OUT
## (toward the front) on its own side, the free edge travelling and the hinge edge staying, and shuts again; a slider
## and a door are worked by a HAND; their state saves and restores; a box set on a top and on a shelf rests there.
func _living() -> void:
	var at := Vector3(0.0, 0.0, -3.0)
	for id: String in ScenePersistence.LIVING_ROOM_IDS + ScenePersistence.DECOR_FURNITURE_IDS:
		var piece := ScenePersistence.load_scene(ScenePersistence.PLAIN_SCENES[id]).instantiate() as DrawerFurniture
		piece.position = at
		piece.rotation_degrees = Vector3(0, 30, 0)
		add_child(piece)
		await _ticks(3)
		var c: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(piece.contract_path))
		var want_d: Array = c.get("drawers", [])
		var want_h: Array = c.get("doors", [])
		var ds := piece.drawers()
		var hs := piece.doors()
		_ok(ds.size() == want_d.size() and hs.size() == want_h.size(),
			"living/%s builds %d drawers/sliders and %d hinged doors (%d, %d)" % [id, want_d.size(), want_h.size(),
			ds.size(), hs.size()])
		var saved_type := str(ScenePersistence.new()._serialize_kind(piece, 1, {}).get("type", ""))
		var offered := (SpawnCatalog.FURNITURE + SpawnCatalog.OBJECTS).any(func(r: Array) -> bool: return r[1] == id)
		_ok(saved_type == id and offered, "living/%s spawns from its tab and saves as itself ('%s')" % [id, saved_type])
		# Every drawer and slider, one at a time: out by its travel along its own axis, the drawing with it, then home.
		for i in ds.size():
			var d := ds[i]
			var row: Dictionary = want_d[i]
			var axis := DrawerFurniture._v3(row.get("axis", [0, 0, 1])).normalized()
			var b0 := piece.drawer_body(i).position
			d.set_value(1.0)
			for k in 60:   # the body follows on the physics tick, critically damped (VRDrawer)
				await get_tree().physics_frame
			var moved := piece.drawer_body(i).position - b0
			var travel := float(row.get("travel_m", 0.0))
			_ok(absf(moved.dot(axis) - travel) < 0.004 and (moved - axis * moved.dot(axis)).length() < 0.002,
				"living/%s %s slides %.0f mm along %s (%.0f mm, %.1f mm off it)" % [id, row.get("node", "?"),
				travel * 1000.0, str(axis), moved.dot(axis) * 1000.0, (moved - axis * moved.dot(axis)).length() * 1000.0])
			d.set_value(0.0)
			for k in 60:
				await get_tree().physics_frame
			_ok(piece.drawer_body(i).position.distance_to(b0) < 0.002, "living/%s %s goes home" % [id, row.get("node", "?")])
		# Overlapping sliders: never in the same depth, at rest or slid all the way.
		var sliders := []
		for i in ds.size():
			if str(want_d[i].get("kind", "")) == "sliding_door":
				sliders.append(i)
		if sliders.size() == 2:
			for v: float in [0.0, 1.0]:
				for i: int in sliders:
					ds[i].set_value(v)
				for k in 60:
					await get_tree().physics_frame
				var a := _slab_aabb(piece, sliders[0])
				var bb := _slab_aabb(piece, sliders[1])
				_ok(not a.intersects(bb), "living/%s: its two sliding doors never share a track (%s, both at %.0f%%)" % [
					id, "z %.3f-%.3f vs %.3f-%.3f" % [a.position.z, a.end.z, bb.position.z, bb.end.z], v * 100.0])
			for i: int in sliders:
				ds[i].set_value(0.0)
		# Every hinged door: out on its own side, the leaf's free edge travelling round the hinge, then shut.
		for j in hs.size():
			await _check_door(piece, hs[j], want_h[j], id)
		piece.queue_free()
		await _ticks(2)
	await _living_hand()
	await _living_save()
	await _living_rest()
	await _living_carry()


## The world box of a sliding door's slab, in its piece's frame.
func _slab_aabb(piece: DrawerFurniture, i: int) -> AABB:
	var cs := piece.drawer_body(i).get_node("BoxFront") as CollisionShape3D
	var size := (cs.shape as BoxShape3D).size
	var c := piece.drawer_body(i).position + cs.position
	return AABB(c - size * 0.5, size).grow(-0.0005)


func _check_door(piece: DrawerFurniture, door: VRDoor, row: Dictionary, id: String) -> void:
	var box: Dictionary = row["box"]
	var c := DrawerFurniture._v3(box["centre"])
	var s := DrawerFurniture._v3(box["size"])
	var left := str(row.get("side", "left")) == "left"
	var free_x := c.x + (s.x * 0.5 if left else -s.x * 0.5)
	var hinge_x := c.x - (s.x * 0.5 if left else -s.x * 0.5)
	var front := c.z + s.z * 0.5
	var pivot := door.get_node("HingeFrame/HingePivot") as Node3D
	var free_m := Node3D.new()
	var hinge_m := Node3D.new()
	pivot.add_child(free_m)
	pivot.add_child(hinge_m)
	free_m.global_position = piece.global_transform * Vector3(free_x, c.y, front)
	hinge_m.global_position = piece.global_transform * Vector3(hinge_x, c.y, front)
	var leaf_hung := pivot.find_child(str(row.get("node", "")), true, false) != null
	_ok(leaf_hung, "living/%s %s: the model's door hangs on the hinge" % [id, row.get("node", "?")])
	door.open_to(float(row.get("open_deg", 100.0)), false)
	await get_tree().process_frame
	var inv := piece.global_transform.affine_inverse()
	var f := inv * free_m.global_position
	var h := inv * hinge_m.global_position
	var out_z := f.z - front
	var inward := (f.x - free_x) * (-1.0 if left else 1.0)
	_ok(absf(door.get_angle_deg() - float(row.get("open_deg", 100.0))) < 0.5 and out_z > s.x * 0.8 and inward > s.x * 0.8
		and h.distance_to(Vector3(hinge_x, c.y, front)) < 0.03,
		"living/%s %s swings OUT on its %s side to %.0f deg (free edge %.0f mm out, %.0f mm toward the hinge; hinge edge %.0f mm off)" % [
		id, row.get("node", "?"), row.get("side", "?"), door.get_angle_deg(), out_z * 1000.0, inward * 1000.0,
		h.distance_to(Vector3(hinge_x, c.y, front)) * 1000.0])
	door.close(false)
	await get_tree().process_frame
	f = inv * free_m.global_position
	_ok(door.get_angle_deg() < 0.5 and f.distance_to(Vector3(free_x, c.y, front)) < 0.005,
		"living/%s %s shuts again (%.1f deg)" % [id, row.get("node", "?"), door.get_angle_deg()])
	free_m.queue_free()
	hinge_m.queue_free()


## A HAND works a sliding door (the credenza's left one, along +X) and a hinged door (the pine bookcase's left one).
func _living_hand() -> void:
	var cr := ScenePersistence.instantiate("tv_stand_credenza") as DrawerFurniture
	cr.position = Vector3(2.0, 0.0, 3.0)
	add_child(cr)
	await _ticks(3)
	var d := cr.drawers()[0]
	var start := d.global_position
	var along := d.global_basis.z
	_place(start)
	await _ticks(3)
	_buttons(0.9, 0.0)
	await _ticks(3)
	for i in 50:
		_place(start + along * (0.006 * (i + 1)))
		await get_tree().physics_frame
	_buttons(0.0, 0.0)
	_place(FAR)
	for i in 20:
		await get_tree().physics_frame
	_ok(d.open_distance() > 0.2 and cr.drawer_body(0).position.x > 0.2,
		"living/hand: a hand slides the credenza's door %.0f mm along +X (body x %.0f mm)" % [d.open_distance() * 1000.0,
		cr.drawer_body(0).position.x * 1000.0])
	cr.queue_free()
	var bk := ScenePersistence.instantiate("bookshelf_pine") as DrawerFurniture
	bk.position = Vector3(-2.0, 0.0, 3.0)
	add_child(bk)
	await _ticks(3)
	var door := bk.doors()[0]
	var hinge := door.hinge
	# Take the leaf near its free edge, on its front face, and walk the hand round the hinge to 70 degrees.
	var pivot_world := door.global_transform * Vector3(-door.width * 0.5, door.height * 0.5, door.leaf_center_z + door.thickness * 0.5)
	var r := door.width * 0.8
	var take := pivot_world + bk.global_basis.x * r
	_place(take)
	await _ticks(3)
	_buttons(0.9, 0.0)
	await _ticks(3)
	for i in 40:
		var ang := deg_to_rad(70.0 * (i + 1) / 40.0)
		_place(pivot_world + bk.global_basis.x * (r * cos(ang)) + bk.global_basis.z * (r * sin(ang)))
		await get_tree().physics_frame
	_buttons(0.0, 0.0)
	_place(FAR)
	await _ticks(5)
	_ok(hinge.get_rotation_deg() > 40.0, "living/hand: a hand swings the pine bookcase's left door open (%.0f deg)" % hinge.get_rotation_deg())
	bk.queue_free()
	await _ticks(2)


## A slid door and a swung door save with the piece and come back on a fresh one.
func _living_save() -> void:
	var a := ScenePersistence.instantiate("tv_stand_wall_unit") as DrawerFurniture
	a.position = Vector3(4.0, 0.0, -2.0)
	add_child(a)
	var b := ScenePersistence.instantiate("bookshelf_midcentury") as DrawerFurniture
	b.position = Vector3(-4.0, 0.0, -2.0)
	add_child(b)
	await _ticks(3)
	a.doors()[2].open_to(60.0, false)
	b.drawers()[1].set_value(0.5)
	await _ticks(2)
	var sp := ScenePersistence.new()
	var ra: Array = sp._serialize_articulated_controls(a)
	var rb: Array = sp._serialize_articulated_controls(b)
	var a2 := ScenePersistence.instantiate("tv_stand_wall_unit") as DrawerFurniture
	a2.position = Vector3(4.0, 0.0, 2.0)
	add_child(a2)
	var b2 := ScenePersistence.instantiate("bookshelf_midcentury") as DrawerFurniture
	b2.position = Vector3(-4.0, 0.0, 2.0)
	add_child(b2)
	await _ticks(3)
	_ok(a2.doors()[2].get_angle_deg() < 0.5 and b2.drawers()[1].value == 0.0, "living/save control: fresh pieces start shut")
	sp._restore_articulated_controls(a2, ra)
	sp._restore_articulated_controls(b2, rb)
	await _ticks(3)
	_ok(absf(a2.doors()[2].get_angle_deg() - 60.0) < 0.5, "living/save: the wall unit's cabinet door comes back 60 deg open (%.1f)" % a2.doors()[2].get_angle_deg(), str(ra))
	_ok(absf(b2.drawers()[1].value - 0.5) < 0.01, "living/save: the bookcase's sliding door comes back half open (%.2f)" % b2.drawers()[1].value, str(rb))
	for n in [a, b, a2, b2]:
		n.queue_free()
	await _ticks(2)


## Held only while carried, on every living-room piece: a box set on every surface its contract names (each top,
## shelf, cubby, the compartment behind a door) and in every drawer is held in place while the whole piece is carried
## (it keeps its pose in the piece, frozen on the held layer), and is let go to ordinary physics, moving as the piece
## moved, the moment it is put down.
## The plain wooden table (Table, not a contract piece): what is on its top is held in place while it is carried, as the
## furniture's tops are, and is ordinary physics again when it is put down.
func _table_carry() -> void:
	var table := ScenePersistence.instantiate("table") as Table
	table.position = Vector3(0.0, 0.0, -3.5)
	add_child(table)
	await _ticks(3)
	var top := table.rider_shapes()[0]
	var top_y := top.position.y + (top.shape as BoxShape3D).size.y * 0.5
	var things: Array[RigidBody3D] = []
	for x: float in [-0.8, 0.0, 0.8]:
		things.append(_loose_box(table.global_transform * Vector3(x, top_y + 0.02, 0.2)))
	for i in 60:
		await get_tree().physics_frame
	var rel: Array[Transform3D] = []
	for t in things:
		rel.append(table.global_transform.affine_inverse() * t.global_transform)
	table.freeze = true
	table.collision_layer = table.picked_up_layer
	table.collision_mask = 0
	var v := Vector3(0.6, 0.3, 0.0)
	for i in 40:
		table.global_transform = Transform3D(Basis(Vector3.UP, 0.01) * table.global_basis,
			table.global_position + v / Engine.physics_ticks_per_second)
		await get_tree().physics_frame
	await get_tree().physics_frame
	var held := 0
	var worst := 0.0
	for k in things.size():
		var off := (table.global_transform.affine_inverse() * things[k].global_transform).origin.distance_to(rel[k].origin)
		worst = maxf(worst, off)
		if table.carry().is_latched(things[k]) and things[k].freeze and off < 0.005:
			held += 1
	_ok(held == things.size(), "table/carried, all %d things on the table's top are held in place (%d; worst %.1f mm)" % [
		things.size(), held, worst * 1000.0])
	var rec := ReleaseRecorder.new()
	rec.things = things
	table.global_position += v / Engine.physics_ticks_per_second
	table.freeze = false
	table.collision_layer = 4
	table.collision_mask = 196613
	add_child(rec)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var loose := 0
	for k in things.size():
		if not rec.frozen[k] and not table.carry().is_latched(things[k]) and things[k].collision_layer == 4:
			loose += 1
	rec.queue_free()
	_ok(loose == things.size(), "table/put down, all %d are ordinary physics again (%d)" % [things.size(), loose])
	for t in things:
		t.queue_free()
	table.queue_free()
	await _ticks(2)


func _living_carry() -> void:
	for id: String in ScenePersistence.LIVING_ROOM_IDS + ScenePersistence.DECOR_FURNITURE_IDS:
		var piece := ScenePersistence.instantiate(id) as DrawerFurniture
		# On the floor (it is 10 m square round the origin): off it, the piece and all in it fell the whole time.
		piece.position = Vector3(0.0, 0.0, -3.5)
		add_child(piece)
		await _ticks(3)
		var c: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(piece.contract_path))
		var things: Array[RigidBody3D] = []
		var where: Array[String] = []
		for s: Dictionary in c.get("surfaces", []):
			var sc := DrawerFurniture._v3(s["centre"])
			things.append(_loose_box(piece.global_transform * Vector3(sc.x, float(s["top_y"]) + 0.02, sc.z)))
			where.append(str(s.get("name", "?")))
		var ds := piece.drawers()
		for i in ds.size():
			if str((c["drawers"] as Array)[i].get("kind", "")) == "sliding_door":
				continue
			things.append(_loose_box(piece.global_transform * (piece.drawer_seat_local(i) + Vector3(0, 0.02, 0))))
			where.append(str((c["drawers"] as Array)[i].get("node", "?")))
		for i in 60:
			await get_tree().physics_frame
		var rel: Array[Transform3D] = []
		for t in things:
			rel.append(piece.global_transform.affine_inverse() * t.global_transform)
		# Carried: held as a hand holds it (frozen, on the held layer), moved 0.6 m/s sideways and up, turned.
		piece.freeze = true
		piece.collision_layer = piece.picked_up_layer
		piece.collision_mask = 0
		var v := Vector3(0.6, 0.3, 0.0)
		for i in 40:
			piece.global_transform = Transform3D(Basis(Vector3.UP, 0.01) * piece.global_basis,
				piece.global_position + v / Engine.physics_ticks_per_second)
			await get_tree().physics_frame
		# Moved here between ticks (a hand moves it on the tick, before CarryContents): one more tick for the step.
		await get_tree().physics_frame
		var held := 0
		var worst := 0.0
		var lost: Array[String] = []
		for k in things.size():
			var now := piece.global_transform.affine_inverse() * things[k].global_transform
			var off := now.origin.distance_to(rel[k].origin)
			worst = maxf(worst, off)
			if piece.carry().is_latched(things[k]) and things[k].freeze and off < 0.005:
				held += 1
			else:
				lost.append(where[k])
		_ok(held == things.size(), "living/carry %s: carried, all %d things on its surfaces and in its drawers are held in place (%d; worst %.1f mm; not: %s)" % [
			id, things.size(), held, worst * 1000.0, ", ".join(lost)])
		# Still carried and moving, then put down mid-move: let go, moving as the piece moved.
		for i in 3:
			piece.global_position += v / Engine.physics_ticks_per_second
			await get_tree().physics_frame
		var rec := ReleaseRecorder.new()
		rec.things = things
		# Let go mid-move: the hand moved it this tick too (CarryContents gives what it carried the piece's motion over
		# the tick it was let go on).
		piece.global_position += v / Engine.physics_ticks_per_second
		piece.freeze = false
		piece.collision_layer = 4
		piece.collision_mask = 196613
		add_child(rec)
		# Recorded in the release tick, after CarryContents and before the physics step (ReleaseRecorder).
		await get_tree().physics_frame
		await get_tree().physics_frame
		var loose := 0
		var moving := 0
		for k in things.size():
			var t := things[k]
			if not rec.frozen[k] and not piece.carry().is_latched(t) and t.collision_layer == 4:
				loose += 1
			if rec.velocities[k].x > 0.2:
				moving += 1
		rec.queue_free()
		_ok(loose == things.size() and moving == things.size(),
			"living/carry %s: put down, all %d are ordinary physics again (%d) and leave moving as the piece did (%d)" % [
			id, things.size(), loose, moving])
		for t in things:
			t.queue_free()
		piece.queue_free()
		await _ticks(2)


## cube/ -- a basket standing in the cube shelf and a microwave on the corner TV stand's shelf: the furniture reaches into what each carries things in, from above,
## and is not IN it. Taken out, each brings its own contents and leaves the furniture; the furniture carried brings them.
func _living_carry_in_shelf() -> void:
	var bc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
		"res://imported-assets/furniture/bedroom-decor/basket_contract.json"))
	var bin: AABB = DrawerFurniture.surface_bins(bc["surfaces"], DrawerFurniture.case_top(bc))[0]
	_ok(bin.end.y <= float(bc["size"][1]) + 0.001, "cube/ a basket carries what is inside it, no higher than its rim (%.0f of %.0f mm)" % [
		bin.end.y * 1000.0, float(bc["size"][1]) * 1000.0])
	for row: Array in [["basket", "bookshelf_cube", 0.042], ["microwave", "tv_stand_corner", 0.062]]:
		var id: String = row[0]
		var shelf := ScenePersistence.instantiate(row[1]) as DrawerFurniture
		shelf.position = Vector3(0.0, 0.0, -3.5)
		add_child(shelf)
		await _ticks(3)
		var piece := ScenePersistence.instantiate(id) as DrawerFurniture
		piece.position = shelf.position + Vector3(0.0, row[2], 0.0)
		add_child(piece)
		await _ticks(3)
		var c: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(piece.contract_path))
		var s: Dictionary = (c["surfaces"] as Array)[0]
		var sc := DrawerFurniture._v3(s["centre"])
		var thing := _loose_box(piece.global_transform * Vector3(sc.x, float(s["top_y"]) + 0.02, sc.z))
		for i in 60:
			await get_tree().physics_frame
		var before := shelf.global_position
		piece.freeze = true
		piece.collision_layer = piece.picked_up_layer
		piece.collision_mask = 0
		# Up off the shelf first, as a hand takes it, then straight out.
		var at := piece.global_position
		for i in 4:
			piece.global_position.y += 0.005
			await get_tree().physics_frame
		for i in 30:
			piece.global_position.z += 0.8 / Engine.physics_ticks_per_second
			await get_tree().physics_frame
		await get_tree().physics_frame
		_ok(not piece.carry().is_latched(shelf) and not shelf.freeze and shelf.global_position.distance_to(before) < 0.01,
			"cube/%s: taken out of the furniture it stands in, that stays (moved %.1f mm)" % [id,
			shelf.global_position.distance_to(before) * 1000.0])
		_ok(piece.carry().is_latched(thing), "cube/%s: what is in it comes along" % id)
		# Back in, held still a moment (let go in the tick it was moved, it would fly off with that speed), then the
		# whole shelf carried.
		piece.global_position = at + Vector3(0.0, 0.003, 0.0)
		for i in 5:
			await get_tree().physics_frame
		piece.freeze = false
		piece.collision_layer = 4
		piece.collision_mask = 196613
		for i in 30:
			await get_tree().physics_frame
		shelf.freeze = true
		shelf.collision_layer = shelf.picked_up_layer
		shelf.collision_mask = 0
		for i in 5:
			shelf.global_position += Vector3(0.0, 0.3, 0.0) / Engine.physics_ticks_per_second
			await get_tree().physics_frame
		await get_tree().physics_frame
		_ok(shelf.carry().is_latched(piece), "cube/%s: the shelf carried, it comes along" % id)
		thing.queue_free()
		piece.queue_free()
		shelf.queue_free()
		await _ticks(2)


## shelf/ -- the wall shelf (a contract's `wall`): let go of near a wall it hangs on it, level, with what stands on it;
## taken down it brings its things; no floor, no door and no other object is a wall to it; it is saved hanging.
func _wall_shelf() -> void:
	var wall := _slab(StaticBody3D.new(), Vector3(6, 3, 0.2), Vector3(0, 1.5, -8.1))
	var shelf := ScenePersistence.instantiate("wall_shelf") as DrawerFurniture
	shelf.position = Vector3(0.0, 1.5, -7.7)
	shelf.freeze = true
	add_child(shelf)
	await _ticks(3)
	var stick := shelf.get_node("SurfaceStick") as SurfaceStick
	var home := shelf.get_parent()
	var top := 0.09
	var things: Array[RigidBody3D] = [_loose_box(shelf.position + Vector3(-0.25, top + 0.02, 0.1)),
		_loose_box(shelf.position + Vector3(0.2, top + 0.02, 0.09))]
	for i in 40:
		await get_tree().physics_frame
	var rel: Array[Transform3D] = []
	for t in things:
		rel.append(shelf.global_transform.affine_inverse() * t.global_transform)
	var off := func() -> float:
		var worst := 0.0
		for k in things.size():
			worst = maxf(worst, (shelf.global_transform.affine_inverse() * things[k].global_transform).origin.distance_to(rel[k].origin))
		return worst * 1000.0
	# In a hand: tilted as a hand holds it, 30 cm out from the wall, and let go.
	_hold(shelf, true)
	for i in 10:
		shelf.rotation = Vector3(0.008, 0.01, 0.012) * i
		await get_tree().physics_frame
	await get_tree().physics_frame
	_hold(shelf, false)
	await _ticks(3)
	_ok(shelf.is_stuck() and shelf.freeze and shelf.global_basis.is_equal_approx(Basis.IDENTITY)
		and absf(shelf.global_position.z + 7.998) < 0.0005, "shelf/ let go of near a wall it hangs on it, level, its back on the wall (%s)" % [
		shelf.global_transform])
	_ok(shelf.get_parent() == home, "shelf/ it stays the room's child, or it forgets what is on it")
	for i in 40:
		await get_tree().physics_frame
	_ok(off.call() < 5.0 and things.all(func(t: RigidBody3D) -> bool: return not t.freeze and t.collision_layer == 4),
		"shelf/ what stands on it lands with it, and stands there loose (%.1f mm off)" % off.call())
	var entry: Dictionary = ScenePersistence.new()._serialize_kind(shelf, 1, {})
	_ok(bool(entry.get("stuck", false)), "shelf/ it is saved hanging (%s)" % entry)
	# Taken down, straight out and up.
	shelf.picked_up.emit(shelf)
	_hold(shelf, true)
	for i in 30:
		shelf.global_position += Vector3(0.0, 0.2, 0.8) / Engine.physics_ticks_per_second
		await get_tree().physics_frame
	await get_tree().physics_frame
	_ok(not shelf.is_stuck() and off.call() < 5.0 and things.all(func(t: RigidBody3D) -> bool: return shelf.carry().is_latched(t)),
		"shelf/ taken down, it brings what stands on it (%.1f mm off)" % off.call())
	_ok(not ScenePersistence.new()._serialize_kind(shelf, 1, {}).has("stuck"), "shelf/ and is not saved hanging")
	# Off a beam, across the room, held on its end: level all the same.
	shelf.global_transform = Transform3D(Basis(Vector3.BACK, 1.45), Vector3(0.0, 1.5, -6.0))
	stick.aim_direction = Vector3.FORWARD
	await _ticks(3)
	_hold(shelf, false)
	await _ticks(3)
	_ok(shelf.is_stuck() and shelf.global_basis.is_equal_approx(Basis.IDENTITY), "shelf/ a beam hangs it level, however it was held (%s)" % [
		shelf.global_basis.y])
	for t in things:
		t.queue_free()
	stick.peel(true)
	# What is no wall: a floor, something that is carried, something that moves.
	for row: Array in [["a floor", StaticBody3D.new(), Vector3(4, 0.2, 4), Vector3(20, 1.0, 0), Vector3(20, 1.4, 0), Vector3.DOWN],
			["another object", XRToolsPickable.new(), Vector3(1, 1, 0.2), Vector3(26, 1.5, 0), Vector3(26, 1.5, 0.3), Vector3.ZERO],
			["a door", AnimatableBody3D.new(), Vector3(1, 2, 0.1), Vector3(32, 1.5, 0), Vector3(32, 1.5, 0.3), Vector3.ZERO],
			["a wall (the control)", StaticBody3D.new(), Vector3(1, 2, 0.1), Vector3(38, 1.5, 0), Vector3(38, 1.5, 0.3), Vector3.ZERO]]:
		var body := row[1] as PhysicsBody3D
		if body is RigidBody3D:
			(body as RigidBody3D).freeze = true
			body.collision_layer = 1 | 4
		_slab(body, row[2], row[3])
		_hold(shelf, true)
		shelf.global_transform = Transform3D(Basis.IDENTITY, row[4])
		stick.aim_direction = row[5]
		await _ticks(3)
		_hold(shelf, false)
		await _ticks(2)
		_ok(shelf.is_stuck() == str(row[0]).begins_with("a wall"), "shelf/ %s: %s" % [row[0], "hung" if shelf.is_stuck() else "not hung"])
		stick.peel(true)
		body.free()
	shelf.free()
	# Saved with a clock on it, and back: both where they were.
	var sp := ScenePersistence.new()
	var spawned := {}
	var held := {}
	sp._spawn_entry(self, entry, spawned, {}, held)
	var clock := {"id": 2, "type": "clock_led_wood", "position": [0.1, float(entry["position"][1]) + top + 0.001, -7.9], "rotation": [0, 0, 0]}
	sp._spawn_entry(self, clock, spawned, {}, held)
	await _ticks(4)
	sp._let_go(held)
	for i in 60:
		await get_tree().physics_frame
	var back := spawned[1] as DrawerFurniture
	var on := spawned[2] as RigidBody3D
	_ok(back.is_stuck() and on.global_position.distance_to(Vector3(0.1, back.global_position.y + top, -7.9)) < 0.006,
		"shelf/ back from a save it hangs, and the clock stands on it (%s)" % on.global_position)
	back.free()
	on.free()
	wall.free()


## Locked in place, as a furnished room's furniture is: a hand opens its drawers all the same, by the grip as by the
## trigger, and the piece stays put; a hung one goes on hanging once it is unlocked, and can be taken down.
func _locked_piece() -> void:
	var sp := ScenePersistence.new()
	var chest := sp.deserialize_object({"type": "mission_chest", "position": [2, 0, 3], "rotation": [0, 0, 0],
		"locked": true}) as DrawerFurniture
	add_child(chest)
	await _ticks(3)
	var stood := chest.global_transform
	for by: Array in [["trigger", 0.9, 0.0], ["grip", 0.0, 0.9]]:
		var d := chest.drawers()[0]
		d.set_value(0.0)
		await _ticks(3)
		var start := d.global_position
		_place(start)
		await _ticks(3)
		_buttons(by[1], by[2])
		await _ticks(3)
		for i in 40:
			_place(start + chest.global_basis.z * (0.005 * (i + 1)))
			await get_tree().physics_frame
		_buttons(0.0, 0.0)
		_place(FAR)
		await _ticks(10)
		_ok(d.open_distance() > 0.15 and chest.drawer_body(0).position.z > 0.15,
			"lock/ a hand's %s opens a locked chest's drawer (%.0f mm)" % [by[0], d.open_distance() * 1000.0])
	_ok(not chest.is_picked_up() and not chest.can_pick_up(null) and chest.global_transform.is_equal_approx(stood),
		"lock/ and the chest has not moved")
	var box := _loose_box(chest.global_transform * chest.drawer_seat_local(0) + Vector3(0, 0.03, 0))
	for i in 40:
		await get_tree().physics_frame
	_ok(not box.freeze and not chest.carry().is_latched(box), "lock/ what lies in it is loose, not carried")
	box.free()
	chest.free()

	var wall := _slab(StaticBody3D.new(), Vector3(6, 3, 0.2), Vector3(0, 1.5, -8.1))
	await _ticks(2)
	var shelf := sp.deserialize_object({"type": "wall_shelf", "position": [0, 1.5, -7.998], "rotation": [0, 0, 0],
		"stuck": true, "locked": true}) as DrawerFurniture
	add_child(shelf)
	await _ticks(5)
	_ok(shelf.is_stuck() and shelf.freeze and not shelf.can_pick_up(null), "lock/ a wall shelf comes back hung and locked")
	ObjectLock.set_locked(shelf, false)
	for i in 20:
		await get_tree().physics_frame
	_ok(shelf.is_stuck() and shelf.freeze and absf(shelf.global_position.y - 1.5) < 0.0005,
		"lock/ unlocked, it goes on hanging (y %.3f)" % shelf.global_position.y)
	shelf.picked_up.emit(shelf)
	_ok(not shelf.is_stuck() and shelf.freeze_mode == RigidBody3D.FREEZE_MODE_KINEMATIC and not shelf.restore_freeze,
		"lock/ and comes down in a hand (mode %d)" % shelf.freeze_mode)
	shelf.free()
	wall.free()


## Held as a hand holds it (frozen, on the held layer), or let go.
func _hold(piece: XRToolsPickable, on: bool) -> void:
	piece.freeze = on
	piece.collision_layer = piece.picked_up_layer if on else 4
	piece.collision_mask = 0 if on else 196613


func _slab(body: PhysicsBody3D, size: Vector3, at: Vector3) -> PhysicsBody3D:
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	(cs.shape as BoxShape3D).size = size
	body.add_child(cs)
	add_child(body)
	body.global_position = at
	return body


## A box set on a TV stand's top and on a bookcase's shelf rests there.
func _living_rest() -> void:
	for v: Array in [["tv_stand_bench", "Top"], ["bookshelf_oak", "Shelf2"], ["coffee_table_glass", "Top"]]:
		var piece := ScenePersistence.instantiate(v[0]) as DrawerFurniture
		piece.position = Vector3(0.0, 0.0, 4.0)
		add_child(piece)
		await _ticks(3)
		var c: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(piece.contract_path))
		var surf: Dictionary = {}
		for s: Dictionary in c.get("surfaces", []):
			if s.get("name", "") == v[1]:
				surf = s
		if surf.is_empty():
			_ok(false, "living/rest: %s has a surface %s" % [v[0], v[1]])
			piece.queue_free()
			continue
		var centre := DrawerFurniture._v3(surf["centre"])
		var top := float(surf["top_y"])
		var box := _loose_box(piece.global_transform * Vector3(centre.x, top + 0.05, centre.z))
		for i in 90:
			await get_tree().physics_frame
		var rest_y := (piece.global_transform.affine_inverse() * box.global_position).y - 0.015
		_ok(absf(rest_y - top) < 0.012, "living/rest: a box set on %s's %s rests on it (%.0f mm off its top)" % [v[0], v[1],
			(rest_y - top) * 1000.0])
		box.queue_free()
		piece.queue_free()
		await _ticks(2)


func _again(ns: Nightstand) -> void:
	_pickup.name = "FakePickupAside"
	var real := load("res://addons/godot-xr-tools/functions/function_pickup.tscn").instantiate() as Node3D
	real.name = "FunctionPickup"
	_ctrl.add_child(real)
	await _ticks(3)
	for how in ["hand", "ray"]:
		await _reset(ns)
		var d := ns.drawer()
		await _take(ns, 0.9, 0.0)
		var s0 := _handle(ns)
		for i in 10:
			_place(s0 + _out(ns) * 0.012 * (i + 1))
			await _ticks(1)
		_buttons(0.0, 0.0)
		_place(FAR)
		await _ticks(5)
		var opened := d.open_distance()
		var start := ns.global_transform
		_place(start.origin)
		await _ticks(3)
		if how == "hand":
			real._pick_up_object(ns)
		else:
			real._start_ray_grab_at(ns, 0.5)
		for i in 60:
			_place(start.origin + Vector3(0.4 * i / 60.0, 0.1, 0.0))
			if how == "ray":
				ns.global_position = start.origin + Vector3(0.4 * i / 60.0, 0.1, 0.0)
			await get_tree().physics_frame
		if how == "hand":
			real.drop_object()
		else:
			real._end_ray_grab()
		_place(FAR)
		for i in 120:
			await get_tree().physics_frame
		print("[vr_drawer] again/%s: enabled %s poking %s held_obj %s value %.2f layer %d mask %d frozen %s processing %s" % [
			how, real.get("enabled"), PokeTip.is_poking(_ctrl), real.get("picked_up_object"), d.value,
			ns.collision_layer, ns.collision_mask, ns.freeze, d.is_processing()])
		await _take(ns, 0.9, 0.0)
		var took_trigger := d.is_held()
		_buttons(0.0, 0.0)
		await _ticks(3)
		await _take(ns, 0.0, 0.9)
		var took_grip := d.is_held()
		_buttons(0.0, 0.0)
		await _ticks(3)
		_ok(took_trigger and took_grip, "again/opened %.0f mm, carried by %s and put down, the handle is taken again (trigger %s, grip %s)" % [
			opened * 1000.0, how, took_trigger, took_grip])
		ns.global_transform = start
		for i in 10:
			await get_tree().physics_frame
	real.queue_free()
	_pickup.name = "FunctionPickup"
	await _ticks(2)
	await _reset(ns)


## As a hand does it: the grip squeezed ON the piece's top picks it up (FunctionPickup's own _process), let go puts
## it down, then the trigger and the grip on each drawer's handle.
func _again_by_buttons() -> void:
	_pickup.name = "FakePickupAside"
	var real := load("res://addons/godot-xr-tools/functions/function_pickup.tscn").instantiate() as Node3D
	real.name = "FunctionPickup"
	_ctrl.add_child(real)
	var laser := load("res://addons/godot-xr-tools/functions/function_pointer.tscn").instantiate() as Node3D
	laser.name = "FunctionPointer"
	laser.position = Vector3(0.02, 0.05, -0.1)
	_ctrl.add_child(laser)
	for kind in ["mission_nightstand", "mission_chest"]:
		var piece := ScenePersistence.load_scene(ScenePersistence.PLAIN_SCENES[kind]).instantiate() as DrawerFurniture
		piece.position = Vector3(3.0, 0.0, 2.0)
		add_child(piece)
		for i in 30:
			await get_tree().physics_frame
		for d in piece.drawers():
			var at := d._reach_point()
			_place(at)
			await _ticks(4)
			_buttons(0.9, 0.0)
			await _ticks(3)
			for i in 20:
				_place(at + piece.global_basis.z * 0.008 * (i + 1))
				await _ticks(1)
			_buttons(0.0, 0.0)
			await _ticks(2)
			_place(FAR)
			await _ticks(3)
		print("[vr_drawer] again/buttons %s opened by hand: %s" % [kind, piece.drawers().map(func(d: VRDrawer) -> String:
			return "%.2f" % d.value)])
		for i in 30:
			await get_tree().physics_frame
		var top := piece.global_transform * Vector3(0, piece.get_node("Model").get("levels")[0].get_aabb().end.y if false else 0.0, 0)
		var tops := piece.rider_shapes()
		var top_at := tops[0].global_position + Vector3(0, (tops[0].shape as BoxShape3D).size.y * 0.5 + 0.03, 0)
		_place(top_at)
		await _ticks(6)
		_buttons(0.0, 0.9)
		await _ticks(6)
		var held := piece.is_picked_up()
		for i in 60:
			_place(top_at + Vector3(0.3 * i / 60.0, 0.05, 0.0))
			await get_tree().physics_frame
		_buttons(0.0, 0.0)
		await _ticks(4)
		var dropped := not piece.is_picked_up()
		_place(FAR)
		for i in 150:
			await get_tree().physics_frame
		var took := 0
		var why := []
		for d in piece.drawers():
			for b: Vector2 in [Vector2(0.9, 0.0), Vector2(0.0, 0.9)]:
				_place(d._reach_point())
				await _ticks(4)
				_buttons(b.x, b.y)
				await _ticks(4)
				if d.is_held():
					took += 1
				else:
					why.append("%s %s val %.2f inbox %s proc %s pickup-enabled %s poking %s ptr %s push %s" % [d.name, b, d.value,
						d._tip_in_box(PokeTip.tip_of(_ctrl)), d.is_processing(), real.get("enabled"), PokeTip.is_poking(_ctrl),
						d._pointer_engaged, d._push_ctrl])
				_buttons(0.0, 0.0)
				await _ticks(3)
				_place(FAR)
				await _ticks(3)
		print("[vr_drawer] again/buttons %s: held %s dropped %s at %s up %s; not taken: %s" % [kind, held, dropped,
			piece.global_position, piece.global_basis.y, why])
		_ok(held and dropped and took == 2 * piece.drawers().size(),
			"again/%s picked up by the grip on its top and put down: %d of %d takes" % [kind, took, 2 * piece.drawers().size()])
		piece.queue_free()
		await _ticks(2)
	laser.queue_free()
	real.queue_free()
	_pickup.name = "FunctionPickup"
	await _ticks(2)


## Carried by the LASER (the pickup's own _process_ray_grab), turned a quarter and moved, let go: the physics engine
## must have every drawer's handle area, handle box and body where the nodes are, and a ray at a handle must meet it.
func _ray_carry_collision() -> void:
	_pickup.name = "FakePickupAside"
	var real := load("res://addons/godot-xr-tools/functions/function_pickup.tscn").instantiate() as Node3D
	real.name = "FunctionPickup"
	_ctrl.add_child(real)
	var laser := load("res://addons/godot-xr-tools/functions/function_pointer.tscn").instantiate() as Node3D
	laser.name = "FunctionPointer"
	_ctrl.add_child(laser)
	await _ticks(3)
	for kind in ["nightstand", "mission_chest"]:
		var piece := ScenePersistence.load_scene(ScenePersistence.PLAIN_SCENES[kind]).instantiate() as XRToolsPickable
		piece.position = Vector3(3.0, 0.0, 2.0)
		add_child(piece)
		for i in 30:
			await get_tree().physics_frame
		var ds: Array = piece.drawers() if piece is DrawerFurniture else [(piece as Nightstand).drawer()]
		for d: VRDrawer in ds:
			d.set_value(0.6)
		for i in 30:
			await get_tree().physics_frame
		var hand_at := piece.global_position + Vector3(0, 1.2, 1.5)
		_place(hand_at)
		await _ticks(3)
		_hand.set_pose(&"default", Transform3D(Basis.looking_at(piece.global_position + Vector3(0, 0.4, 0) - hand_at),
			hand_at), Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)
		await _ticks(3)
		var aim := Basis.looking_at(piece.global_position + Vector3(0, 0.4, 0) - hand_at)
		real._start_ray_grab_at(piece, hand_at.distance_to(piece.global_position))
		for i in 90:
			_hand.set_pose(&"default", Transform3D(Basis(Vector3.UP, 0.8 * i / 90.0) * aim, hand_at + Vector3(0.5 * i / 90.0, 0, 0)),
				Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)
			real.set("_ray_grab_basis", Basis(Vector3.UP, 1.4 * i / 90.0))
			await get_tree().physics_frame
		var mid := piece.global_transform
		real._end_ray_grab()
		_place(FAR)
		for i in 120:
			await get_tree().physics_frame
		_ok(mid.origin.distance_to(piece.global_position) > 0.0 and absf(piece.global_basis.get_euler().y) > 1.2,
			"again/%s: the laser carried it and turned it" % kind)
		print("[vr_drawer] again %s: held at %s, landed at %s yaw %.0f deg" % [kind, mid.origin, piece.global_position,
			rad_to_deg(piece.global_basis.get_euler().y)])
		var space := get_viewport().get_world_3d().direct_space_state
		for d: VRDrawer in ds:
			var c := d._knob_collision.global_position
			var q := PhysicsRayQueryParameters3D.create(c + piece.global_basis.z * 0.5, c, VRButton.POINTABLE_LAYER)
			q.collide_with_areas = true
			q.collide_with_bodies = false
			var hit := space.intersect_ray(q)
			var r := d.collision_report()
			_ok(r["area"] < 1.0 and r["box"] < 1.0 and r["body"] < 1.0 and hit.get("collider") == d,
				"again/%s %s carried by the laser and put down: collision where it is drawn (area %.1f, box %.1f, body %.1f mm, ray meets %s)" % [
				kind, d.name, r["area"], r["box"], r["body"], hit.get("collider")])
		piece.queue_free()
		await _ticks(2)
	laser.queue_free()
	real.queue_free()
	_pickup.name = "FunctionPickup"
	await _ticks(2)


## The collision VIEW (OPTIONS > Collision Debug, CollisionDebug) after a carry: the lid it drew while the nightstand was
## held must not stay drawn once the lid is off. It did, as a box in the drawer, and read as "the collision is off after
## I carried it" (2026-11-12; the physics engine had everything right). Every switched-off shape is hidden.
func _debug_view_after_carry(ns: Nightstand) -> void:
	await _reset(ns)
	ns.drawer().set_value(0.5)
	for i in 30:
		await get_tree().physics_frame
	CollisionDebug.set_enabled(self, true)
	ns.freeze = true
	ns.collision_layer = ns.picked_up_layer
	ns.collision_mask = 0
	for i in 70:
		await get_tree().physics_frame
	ns.freeze = false
	ns.collision_layer = 4
	ns.collision_mask = 196613
	for i in 70:
		await get_tree().physics_frame
	var stale := 0
	var bodies: Array[CollisionObject3D] = [ns, ns.drawer_body()]
	for body in bodies:
		for o in body.get_children():
			if o is MeshInstance3D and o.has_meta(&"owner_id") and (o as MeshInstance3D).visible \
					and body.is_shape_owner_disabled(int(o.get_meta(&"owner_id", 0))):
				stale += 1
	CollisionDebug.set_enabled(self, false)
	_ok(stale == 0, "again/the collision view draws no switched-off shape after a carry (%d stale)" % stale)
	await _reset(ns)


## Dropped at an ANGLE (the owner's repro, 2026-11-12): the piece hits the floor tipped, turns as it settles, and the
## drawer bodies must turn WITH it. They kept their old world rotation (the follow wrote back only a position), so the
## drawn drawers were right and their collision swung out of them, more with every knock.
func _angled_drop() -> void:
	for kind in ["nightstand", "mission_chest"]:
		var piece := ScenePersistence.load_scene(ScenePersistence.PLAIN_SCENES[kind]).instantiate() as XRToolsPickable
		piece.position = Vector3(-3.0, 0.0, -3.0)
		add_child(piece)
		for i in 30:
			await get_tree().physics_frame
		var ds: Array = piece.drawers() if piece is DrawerFurniture else [(piece as Nightstand).drawer()]
		for d: VRDrawer in ds:
			d.set_value(0.6)
		for i in 30:
			await get_tree().physics_frame
		# Held tipped over 35 degrees, 25 cm up, and let go.
		piece.freeze = true
		piece.collision_layer = piece.picked_up_layer
		piece.collision_mask = 0
		await get_tree().physics_frame
		piece.global_transform = Transform3D(Basis(Vector3(1, 0, 0.4).normalized(), deg_to_rad(35.0)), Vector3(-3.0, 0.25, -3.0))
		for i in 5:
			await get_tree().physics_frame
		piece.freeze = false
		piece.collision_layer = 4
		piece.collision_mask = 196613
		for i in 240:
			await get_tree().physics_frame
		var worst := 0.0
		var worst_turn := 0.0
		for d: VRDrawer in ds:
			var r := d.collision_report()
			worst = maxf(worst, r["body"])
			var b_srv := PhysicsServer3D.body_get_state(d.target.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM) as Transform3D
			worst_turn = maxf(worst_turn, rad_to_deg(b_srv.basis.get_rotation_quaternion().angle_to(
				piece.global_basis.get_rotation_quaternion())))
		_ok(worst < 2.0 and worst_turn < 0.5,
			"again/%s dropped tipped 35 deg, landed and settled (tilt now %.0f deg): every drawer's collision is with it (%.1f mm at the handle, turned %.2f deg)" % [
			kind, rad_to_deg(piece.global_basis.y.angle_to(Vector3.UP)), worst, worst_turn])
		piece.queue_free()
		await _ticks(2)


## Pulled steadily (0.6 m/s, as a hand or a mouse drag does): how far behind the DRAWN drawer the physics engine has
## its collision, and how far the body's own node (what the collision VIEW rides) is behind it.
func _drag_lag() -> void:
	for kind in ["nightstand", "mission_chest"]:
		var piece := ScenePersistence.load_scene(ScenePersistence.PLAIN_SCENES[kind]).instantiate() as XRToolsPickable
		piece.position = Vector3(-3.0, 0.0, 3.0)
		add_child(piece)
		for i in 30:
			await get_tree().physics_frame
		var d: VRDrawer = piece.drawers()[0] if piece is DrawerFurniture else (piece as Nightstand).drawer()
		var worst_srv := 0.0
		var worst_node := 0.0
		var t := 0.0
		while t < 0.4:
			d.set_value(clampf(t * 0.6 / d.travel, 0.0, 1.0))
			await get_tree().process_frame
			t += get_process_delta_time()
			var drawn := d.visual.get_global_transform_interpolated()
			var srv := PhysicsServer3D.body_get_state(d.target.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM) as Transform3D
			worst_srv = maxf(worst_srv, srv.origin.distance_to(drawn.origin))
			worst_node = maxf(worst_node, d.target.get_global_transform_interpolated().origin.distance_to(drawn.origin))
		_ok(worst_srv < 0.010, "again/%s pulled at 0.6 m/s: its collision is within a physics tick of the drawn drawer (%.1f mm; the body's node, which a view riding it would show, %.1f mm)" % [
			kind, worst_srv * 1000.0, worst_node * 1000.0])
		piece.queue_free()
		await _ticks(2)


## PICKED UP with things in an open drawer ("objects sometimes fall through as I pick it up", 2026-11-12): the
## hand's pull-in (origin to the hand at 2.5 m/s, a metre up for a grab at the top), a desktop-style swing (a quarter
## turn round a point 1.5 m off in 0.35 s) and a stop dead. What was in the drawer must still be in it.
func _pickup_spill() -> void:
	const REMOTE := preload("res://Scenes/Objects/appliances/tv_remote.tscn")
	for kind in ["nightstand", "mission_chest"]:
		for how in ["pull_in", "swing"]:
			var piece := ScenePersistence.load_scene(ScenePersistence.PLAIN_SCENES[kind]).instantiate() as XRToolsPickable
			piece.position = Vector3(3.0, 0.0, -3.5)
			add_child(piece)
			for i in 30:
				await get_tree().physics_frame
			var d: VRDrawer = piece.drawers()[0] if piece is DrawerFurniture else (piece as Nightstand).drawer()
			d.set_value(0.6)
			for i in 30:
				await get_tree().physics_frame
			var seat: Vector3 = (piece as DrawerFurniture).drawer_seat_local(0) if piece is DrawerFurniture \
				else (piece as Nightstand).drawer_seat_local()
			var things: Array[RigidBody3D] = []
			things.append(_loose_box(piece.global_transform * (seat + Vector3(-0.06, 0.03, 0.0))))
			var remote := REMOTE.instantiate() as RigidBody3D
			add_child(remote)
			remote.global_transform = piece.global_transform * Transform3D(Basis(), seat + Vector3(0.08, 0.02, 0.0))
			things.append(remote)
			for i in 60:
				await get_tree().physics_frame
			var body := d.target as Node3D
			var start := piece.global_transform
			piece.freeze = true
			piece.collision_layer = piece.picked_up_layer
			piece.collision_mask = 0
			var t := [0.0]
			var mover := Mover.new()
			if how == "pull_in":
				mover.step = func(delta: float) -> void:
					t[0] += delta
					var up := minf(t[0] * 2.5, 1.0)
					piece.global_transform = Transform3D(start.basis, start.origin + Vector3(0, up, 0))
			else:
				var pivot := start.origin + Vector3(0, 1.0, 1.5)
				mover.step = func(delta: float) -> void:
					t[0] += delta
					var a := clampf(t[0] / 0.35, 0.0, 1.0) * PI * 0.5
					var off := start.origin + Vector3(0, 1.0, 0) - pivot
					piece.global_transform = Transform3D(start.basis.rotated(Vector3.UP, a),
						pivot + off.rotated(Vector3.UP, a))
			add_child(mover)
			for i in 90:
				await get_tree().physics_frame
			mover.queue_free()
			for i in 30:
				await get_tree().physics_frame
			var kept := 0
			var where := []
			for th in things:
				var local := body.global_transform.affine_inverse() * th.global_position
				var inner: AABB = (piece as DrawerFurniture)._drawers[0]["inner"] if piece is DrawerFurniture \
					else Nightstand.DRAWER_INNER
				if inner.grow(0.02).has_point(local):
					kept += 1
				else:
					where.append("%s at %s" % [th.name, local])
			_ok(kept == things.size(), "again/%s picked up by %s with a box and a remote in its open drawer: %d of %d still in it %s" % [
				kind, how, kept, things.size(), where])
			# Back down where it stood (in one tick: latched and carried), held still (let go to physics), put down.
			piece.global_transform = start
			for i in 40:
				await get_tree().physics_frame
			# Held still, still carried: held in place until it is put down.
			var latched_held := things.all(func(th: RigidBody3D) -> bool: return th.freeze)
			piece.freeze = false
			piece.collision_layer = 4
			piece.collision_mask = 196613
			for i in 60:
				await get_tree().physics_frame
			var still := 0
			for th in things:
				var inner: AABB = (piece as DrawerFurniture)._drawers[0]["inner"] if piece is DrawerFurniture 					else Nightstand.DRAWER_INNER
				if not th.freeze and inner.grow(0.02).has_point(body.global_transform.affine_inverse() * th.global_position):
					still += 1
			_ok(latched_held and still == things.size(),
				"again/%s by %s, set down and let go: everything in it is ordinary physics again and still in it (%d of %d; held in place while carried: %s)" % [
				kind, how, still, things.size(), latched_held])
			for th in things:
				th.queue_free()
			piece.queue_free()
			await _ticks(3)


## A Game Boy cartridge as the room has one (cartridge.tscn: the 1 kg default, damping 5 / 8, friction 0.8; the shell
## 57 x 65 x 7.5 mm, here lying flat), with continuous collision on as HeldObjectPhysics gives every pickable.
func _cart(at: Vector3) -> RigidBody3D:
	var c := _loose_box(at)
	((c.get_child(0) as CollisionShape3D).shape as BoxShape3D).size = Vector3(0.057, 0.0075, 0.065)
	c.mass = 1.0
	c.linear_damp = 5.0
	c.angular_damp = 8.0
	c.name = "GbCart"
	return c


## Small things ("Game Boy games fall through sometimes", 2026-11-12): cartridges DROPPED into an open drawer (15, 30,
## 60 cm, and thrown down at 4 m/s) must land in it; then lifted at 2.5 m/s and swung, they must still be in it.
func _small_items() -> void:
	for kind in ["nightstand", "mission_chest"]:
		for how in ["pull_in", "swing"]:
			var piece := ScenePersistence.load_scene(ScenePersistence.PLAIN_SCENES[kind]).instantiate() as XRToolsPickable
			piece.position = Vector3(-3.0, 0.0, -3.5)
			add_child(piece)
			for i in 30:
				await get_tree().physics_frame
			var d: VRDrawer = piece.drawers()[0] if piece is DrawerFurniture else (piece as Nightstand).drawer()
			d.set_value(0.8)
			for i in 40:
				await get_tree().physics_frame
			var body := d.target as Node3D
			var inner: AABB = (piece as DrawerFurniture)._drawers[0]["inner"] if piece is DrawerFurniture \
				else Nightstand.DRAWER_INNER
			var floor_y := inner.position.y
			var carts: Array[RigidBody3D] = []
			var spots := [[-0.1, 0.15, 0.0], [0.0, 0.30, 0.0], [0.1, 0.60, 0.0], [0.0, 0.25, 0.08]]
			for k in spots.size():
				var sp: Array = spots[k]
				var local := Vector3(inner.get_center().x + float(sp[0]) * inner.size.x * 2.0, floor_y + float(sp[1]),
					inner.get_center().z + float(sp[2]))
				var c := _cart(body.global_transform * local)
				if k == 3:
					c.linear_velocity = Vector3(0, -4.0, 0)
				carts.append(c)
			for i in 90:
				await get_tree().physics_frame
			var in_it := func() -> Array:
				var out := []
				for c in carts:
					var l := body.global_transform.affine_inverse() * c.global_position
					if not inner.grow(0.015).has_point(l):
						out.append("%s at %.0f mm over the floor" % [c.name, (l.y - floor_y) * 1000.0])
				return out
			var landed: Array = in_it.call()
			if how == "pull_in":
				_ok(landed.is_empty(), "again/%s: cartridges dropped into its open drawer land in it %s" % [kind, landed])
			# Picked up and moved as a hand moves it.
			var start := piece.global_transform
			piece.freeze = true
			piece.collision_layer = piece.picked_up_layer
			piece.collision_mask = 0
			var t := [0.0]
			var mover := Mover.new()
			if how == "pull_in":
				mover.step = func(delta: float) -> void:
					t[0] += delta
					piece.global_transform = Transform3D(start.basis, start.origin + Vector3(0, minf(t[0] * 2.5, 1.0), 0))
			else:
				var pivot := start.origin + Vector3(0, 0.0, 1.5)
				mover.step = func(delta: float) -> void:
					t[0] += delta
					var a := clampf(t[0] / 0.6, 0.0, 1.0)
					a = a * a * (3.0 - 2.0 * a) * PI * 0.5
					piece.global_transform = Transform3D(start.basis.rotated(Vector3.UP, a),
						pivot + (start.origin - pivot).rotated(Vector3.UP, a))
			add_child(mover)
			for i in 90:
				await get_tree().physics_frame
			mover.free()
			for i in 40:
				await get_tree().physics_frame
			var carried: Array = in_it.call()
			_ok(landed.is_empty() and carried.is_empty(), "again/%s: cartridges in its open drawer, picked up by %s: still in it %s" % [
				kind, how, carried])
			piece.freeze = false
			piece.collision_layer = 4
			piece.collision_mask = 196613
			for c in carts:
				c.queue_free()
			piece.queue_free()
			await _ticks(3)


## The whole unit carried holds what is in it in place; a drawer slid with the unit standing does not (what is in it
## rides and jostles by physics); and a thing a hand takes out of a carried drawer is loose again when it is let go,
## never left frozen in the air (xr-tools restores the freeze it FOUND, which was the carry's).
func _held_only_while_carried() -> void:
	var piece := ScenePersistence.load_scene(ScenePersistence.PLAIN_SCENES["nightstand"]).instantiate() as Nightstand
	piece.position = Vector3(2.5, 0.0, 3.5)
	add_child(piece)
	for i in 30:
		await get_tree().physics_frame
	var d := piece.drawer()
	d.set_value_no_signal(0.3)
	for i in 10:
		await get_tree().physics_frame
	# A plain pickable (the TV remote's own toggle-hold re-grabs it after a drop, which is the remote's business):
	# a box as a cartridge or a book is held, with continuous collision on as HeldObjectPhysics gives every pickable.
	var remote := XRToolsPickable.new()
	remote.name = "PlainPickable"
	var rcs := CollisionShape3D.new()
	var rbox := BoxShape3D.new()
	rbox.size = Vector3(0.05, 0.0225, 0.175)
	rcs.shape = rbox
	remote.add_child(rcs)
	remote.collision_layer = 4
	remote.collision_mask = 196613
	remote.linear_damp = 5.0
	add_child(remote)
	remote.global_transform = piece.global_transform * Transform3D(Basis(), piece.drawer_seat_local() + Vector3(0.06, 0.02, 0.0))
	for i in 60:
		await get_tree().physics_frame
	# Standing, the drawer slid out: what is in it is never frozen and rides out with it.
	var rest := remote.global_position
	var ever_frozen := false
	d.set_value(0.9)
	for i in 60:
		await get_tree().physics_frame
		ever_frozen = ever_frozen or remote.freeze
	var rode := (remote.global_position - rest).dot(piece.global_basis.z)
	_ok(not ever_frozen and rode > 0.1, "again/a drawer slid with the unit standing leaves what is in it loose; it rides (%.0f mm, frozen %s)" % [
		rode * 1000.0, ever_frozen])
	# Carried (held, standing still even): held in place.
	piece.freeze = true
	piece.collision_layer = piece.picked_up_layer
	piece.collision_mask = 0
	for i in 4:
		await get_tree().physics_frame
	_ok(remote.freeze and remote.collision_layer == piece.picked_up_layer,
		"again/the unit carried, what is in it is held in place, on the held layer (frozen %s, layer %d)" % [
		remote.freeze, remote.collision_layer])
	# A hand takes it out of the carried drawer and lets it go: loose, on its own layer.
	_pickup.name = "FakePickupAside"
	var hand := load("res://addons/godot-xr-tools/functions/function_pickup.tscn").instantiate() as Node3D
	hand.name = "FunctionPickup"
	_ctrl.add_child(hand)
	_place(remote.global_position)
	await _ticks(3)
	hand._pick_up_object(remote)
	for i in 6:
		await get_tree().physics_frame
	_place(remote.global_position + Vector3(0.3, 0.3, 0.0))
	for i in 6:
		await get_tree().physics_frame
	hand.drop_object()
	for i in 10:
		await get_tree().physics_frame
	_ok(not remote.freeze and remote.collision_layer == 4,
		"again/taken out of a carried drawer by a hand and let go, it is loose (frozen %s, layer %d)" % [
		remote.freeze, remote.collision_layer])
	piece.freeze = false
	piece.collision_layer = 4
	piece.collision_mask = 196613
	hand.queue_free()
	_pickup.name = "FunctionPickup"
	_place(FAR)
	remote.queue_free()
	piece.queue_free()
	await _ticks(3)


## The computer desks (2026-11-15): sized round the game's OWN computer, and proved with the real objects, not numbers.
## On every desk, turned 30 degrees and moved so a frame mix-up shows:
## - the PC tower (system.tscn, pc_tower) set in its cubby stands on the cubby floor with 20 mm either side and 30 mm over
##   it, and NOTHING of the desk is behind it (rays from its back face reach past the desk's back: an open back, so its
##   leads go out behind);
## - a plain keyboard-sized box left asleep on the tray rides it out and home exactly; the REAL keyboard
##   (retro_keyboard.tscn, damped) comes out with it, its whole case past the front, still on the tray, and back under;
## - the Plain Monitor and the RETRO XR TV each stand on the top (A: under the hutch, with 60 mm over the monitor).
## `-- --mutate=back` gives the desk a board behind its cubby, `--mutate=lip` takes the tray's lips and front away and
## makes it frictionless (the keyboard is then left behind), `--mutate=big` makes the monitor 1.3x: each must turn its
## check red.
const DESK_IDS := ["computer_desk_laminate", "computer_desk_corner", "computer_desk_mission"]
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const TV_SCENE := preload("res://Scenes/Objects/tv.tscn")
const KEYBOARD_SCENE := preload("res://Scenes/Objects/peripherals/retro_keyboard.tscn")


func _mutation() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mutate="):
			return a.substr(9)
	return ""


func _desk() -> void:
	var mut := _mutation()
	for id: String in DESK_IDS:
		var desk := ScenePersistence.instantiate(id) as DrawerFurniture
		desk.position = Vector3(0.0, 0.0, -2.5)
		desk.rotation_degrees = Vector3(0, 30, 0)
		add_child(desk)
		await _ticks(3)
		# Held still: what is measured is the desk's fit, not how far a 40 kg desk is nudged by a 12 kg tower.
		desk.freeze = true
		var c: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(desk.contract_path))
		var comp: Dictionary = c.get("computer", {})
		_ok(comp.has("tower_cubby") and comp.has("keyboard_tray") and comp.has("monitor_places"),
			"desk/%s: its contract names the tower cubby, the keyboard tray and the monitor's places" % id)
		if comp.is_empty():
			desk.queue_free()
			continue
		if mut == "back":
			var cub: Dictionary = comp["tower_cubby"]
			var lo := DrawerFurniture._v3(cub["min"])
			var hi := DrawerFurniture._v3(cub["max"])
			desk.add_child(desk._box("MutantBack", Vector3((lo.x + hi.x) * 0.5, (lo.y + hi.y) * 0.5, lo.z - 0.01),
				Vector3(hi.x - lo.x, hi.y - lo.y, 0.01)))
		await _desk_tower(desk, id, comp)
		await _desk_keyboard(desk, id, comp, mut == "lip")
		for model: String in ["crt_plain", "retroxr_crt"]:
			await _desk_monitor(desk, id, comp, model, mut == "big")
		desk.queue_free()
		await _ticks(2)


## The box a body's OWN collision shapes fill (its direct CollisionShape3D children: not its sockets, buttons and
## panels, which are bodies and areas of their own), in `frame`'s space. What it stands and fits by: the tower's is its
## 190 x 420 x 440 case, the Plain Monitor's its 360 x 390 x 410 cabinet, the keyboard's its 507 x 158 case.
func _visual_box(node: Node3D, frame: Node3D) -> AABB:
	var inv := frame.global_transform.affine_inverse()
	var out := AABB()
	var first := true
	for c in node.get_children():
		var cs := c as CollisionShape3D
		if cs == null or cs.disabled or cs.shape == null:
			continue
		var b := (inv * cs.global_transform) * cs.shape.get_debug_mesh().get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


## Move a drawer the way a hand does, over `seconds` (set_value alone snaps its target, and the body then follows at
## a speed no hand pulls a keyboard tray at).
func _ramp(d: VRDrawer, to: float, seconds := 1.0) -> void:
	var from := d.value
	var n := int(seconds * Engine.physics_ticks_per_second)
	for i in n:
		d.set_value(lerpf(from, to, float(i + 1) / n))
		await get_tree().physics_frame
	for i in 60:
		await get_tree().physics_frame


## Put `body` so its visible box's bottom middle lands 8 mm over `at` (frame space: x/z its middle, y its bottom; or its
## front at `front_z`), facing the frame's `basis`, then let it go and settle.
func _set_down(body: RigidBody3D, frame: Node3D, basis: Basis, at: Vector3, front_z := INF) -> void:
	# Worked out from the body's own box BEFORE it is moved: put down overlapping the desk, even frozen for a tick, it
	# shoves the desk away (the desk was pushed two metres).
	var own := Transform3D(basis, Vector3.ZERO) * _visual_box(body, body)
	var origin := Vector3(at.x - own.get_center().x, at.y + 0.008 - own.position.y, at.z - own.get_center().z)
	if front_z != INF:
		origin.z = front_z - own.end.z
	# Unfrozen FIRST, then moved: a frozen (kinematic) body moved by its transform gets the jump as a velocity, which it
	# keeps when let go (500 m/s: the monitor left the room).
	body.freeze = false
	body.global_transform = frame.global_transform * Transform3D(basis, origin)
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	for i in 120:
		await get_tree().physics_frame


func _desk_tower(desk: DrawerFurniture, id: String, comp: Dictionary) -> void:
	var cub: Dictionary = comp["tower_cubby"]
	var lo := DrawerFurniture._v3(cub["min"])
	var hi := DrawerFurniture._v3(cub["max"])
	var sys := SYSTEM_SCENE.instantiate() as RigidBody3D
	sys.set("model_id", "pc_tower")
	sys.set("systemid", "dos")
	sys.freeze = true
	sys.position = Vector3(3.0, 1.0, 3.0)
	add_child(sys)
	sys.add_to_group("spawned")
	await _ticks(90)          # the shell's GLB lands
	# In the cubby, its front 15 mm behind the cubby's front, facing out of the desk.
	await _set_down(sys, desk, Basis.IDENTITY, Vector3((lo.x + hi.x) * 0.5, lo.y, 0.0), hi.z - 0.015)
	var b := _visual_box(sys, desk)
	var left := b.position.x - lo.x
	var right := hi.x - b.end.x
	var over := hi.y - b.end.y
	var floor_gap := b.position.y - lo.y
	_ok(left >= 0.019 and right >= 0.019 and over >= 0.029 and absf(floor_gap) < 0.01 and b.position.z > lo.z - 0.001,
		"desk/%s: the PC tower (%.0f x %.0f x %.0f mm) stands in its cubby, %.0f / %.0f mm either side, %.0f mm over it, %.0f mm off the floor" % [
		id, b.size.x * 1000.0, b.size.y * 1000.0, b.size.z * 1000.0, left * 1000.0, right * 1000.0, over * 1000.0,
		floor_gap * 1000.0])
	# Its back: a 3 x 3 grid of rays out of the tower's back face, along the desk's -Z, 1.2 m: none may meet the desk.
	var space := desk.get_world_3d().direct_space_state
	var blocked := 0
	for i in 3:
		for j in 3:
			var p := Vector3(lerpf(b.position.x + 0.02, b.end.x - 0.02, i / 2.0),
				lerpf(b.position.y + 0.03, b.end.y - 0.03, j / 2.0), b.position.z - 0.003)
			var q := PhysicsRayQueryParameters3D.create(desk.global_transform * p,
				desk.global_transform * (p + Vector3(0, 0, -1.2)))
			q.exclude = [sys.get_rid()]
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty() and hit["collider"] == desk:
				blocked += 1
	_ok(blocked == 0, "desk/%s: nothing of the desk is behind the tower (%d of 9 rays out of its back meet the desk)" % [
		id, blocked])
	# The PC's side panel is a body of its own: left standing, the next desk's tower is set down on it.
	for zone: Node in sys.find_children("*", "XRToolsSnapZone", true, false):
		var held: Variant = zone.get("picked_up_object")
		if is_instance_valid(held):
			(held as Node).queue_free()
	sys.queue_free()
	await _ticks(2)


func _desk_keyboard(desk: DrawerFurniture, id: String, comp: Dictionary, mutate_lip: bool) -> void:
	var tray_row: Dictionary = comp["keyboard_tray"]
	var c: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(desk.contract_path))
	var k := -1
	var rows: Array = c["drawers"]
	for i in rows.size():
		if str(rows[i].get("node", "")) == str(tray_row["node"]):
			k = i
	_ok(k >= 0, "desk/%s: the keyboard tray %s is one of its drawers" % [id, tray_row["node"]])
	if k < 0:
		return
	var row: Dictionary = rows[k]
	var axis := DrawerFurniture._v3(row["axis"]).normalized()
	var travel := float(row["travel_m"])
	# The face it comes out of, along its axis (a turned tray names it; a front one is the case front).
	var face := float(row.get("case_face_m", c.get("case_front_z", 0.0)))
	var tray := desk.drawers()[k]
	var body := desk.drawer_body(k)
	if mutate_lip:
		for n: String in ["BoxWallB", "BoxWallL", "BoxWallR", "BoxWallF", "BoxFront"]:
			var s := body.get_node_or_null(n) as CollisionShape3D
			if s != null:
				s.disabled = true
		var slick := PhysicsMaterial.new()
		slick.friction = 0.0
		body.physics_material_override = slick
	var seat := desk.drawer_seat_local(k)
	var inner: Dictionary = row["inner"]
	var inner_len := float((inner.get("size_local", inner["size"]) as Array)[2])
	var at := seat + axis * (inner_len * 0.5 - 0.095)
	var inv := desk.global_transform.affine_inverse()
	# The CONTROL: a plain keyboard-sized box, set down and left to fall asleep, rides the tray out and home exactly. It
	# proves the tray carries what is on it, asleep or not.
	var box := RigidBody3D.new()
	var bcs := CollisionShape3D.new()
	var bsh := BoxShape3D.new()
	bsh.size = Vector3(0.507, 0.02, 0.158)
	bcs.shape = bsh
	bcs.position = Vector3(0, 0.01, 0)
	box.add_child(bcs)
	box.mass = 1.0
	box.collision_layer = 4
	box.collision_mask = 196613
	var pm := PhysicsMaterial.new()
	pm.friction = 0.8
	box.physics_material_override = pm
	box.position = desk.global_transform * (Vector3(seat.x, 0.05, seat.z) + axis * 0.7)
	add_child(box)
	await _ticks(2)
	await _set_down(box, desk, FurnitureDrawers.axis_basis(axis), Vector3(at.x, seat.y, at.z))
	var asleep := box.sleeping
	var q0 := inv * box.global_position
	await _ramp(tray, 1.0)
	var q1 := inv * box.global_position
	await _ramp(tray, 0.0)
	var q2 := inv * box.global_position
	var q_out := (q1 - q0).dot(axis)
	_ok(asleep and absf(q_out - travel) < 0.015 and absf(q1.y - q0.y) < 0.005 and q2.distance_to(q0) < 0.015,
		"desk/%s: a keyboard-sized box left asleep on the tray rides it %.0f mm out (tray %.0f) and home again (%.0f mm off; asleep before: %s)" % [
		id, q_out * 1000.0, travel * 1000.0, q2.distance_to(q0) * 1000.0, asleep])
	box.queue_free()
	await _ticks(2)
	# The REAL keyboard (retro_keyboard.tscn): a pull brings it out by the tray's travel, its whole case out from under
	# the top, still on the tray, and a push takes it back under.
	var kb := KEYBOARD_SCENE.instantiate() as RigidBody3D
	kb.position = desk.global_transform * (Vector3(seat.x, 0.05, seat.z) + axis * 0.7)
	add_child(kb)
	await _ticks(3)
	await _set_down(kb, desk, FurnitureDrawers.axis_basis(axis), Vector3(at.x, seat.y, at.z))
	# Its cord taken off: the cord's plug lies where the keyboard was spawned and tugs it (14-78 mm, measured), which is
	# the cord's business, not the tray's. The keyboard null-checks its plug.
	var cable := kb.get("_cable_instance") as Node
	if is_instance_valid(cable):
		cable.queue_free()
	kb.set("_cable_plug", null)
	kb.set("_cable_rope", null)
	for i in 30:
		await get_tree().physics_frame
	var p0 := inv * kb.global_position
	_ok(absf(p0.y - seat.y) < 0.03, "desk/%s: the keyboard rests on the tray (%.0f mm over its floor)" % [id,
		(p0.y - seat.y) * 1000.0])
	await _ramp(tray, 1.0)
	var p1 := inv * kb.global_position
	var out := (p1 - p0).dot(axis)
	var side := ((p1 - p0) - axis * out).length()
	var half := _visual_box(kb, kb).size.z * 0.5
	var back_edge := (p1 - axis * half).dot(axis)
	_ok(absf(out - travel) < 0.015 and back_edge > face and side < 0.01 and absf(p1.y - p0.y) < 0.005,
		"desk/%s: pulled out, the tray brings the keyboard %.0f mm out (tray %.0f), its whole case %.0f mm past the front, still on the tray (%.0f mm sideways, %.0f mm up/down)" % [
		id, out * 1000.0, travel * 1000.0, (back_edge - face) * 1000.0, side * 1000.0, (p1.y - p0.y) * 1000.0])
	await _ramp(tray, 0.0)
	var p2 := inv * kb.global_position
	var front_edge := (p2 + axis * half).dot(axis)
	_ok(front_edge < face + 0.005 and absf(p2.y - p0.y) < 0.005,
		"desk/%s: pushed home, the keyboard goes back in under the top on the tray (its front %.0f mm behind the front)" % [
		id, (face - front_edge) * 1000.0])
	kb.queue_free()
	await _ticks(2)


func _desk_monitor(desk: DrawerFurniture, id: String, comp: Dictionary, model: String, mutate_big: bool) -> void:
	var place: Dictionary = (comp["monitor_places"] as Array)[0]
	var lo := DrawerFurniture._v3(place["min"])
	var hi := DrawerFurniture._v3(place["max"])
	var tv := TV_SCENE.instantiate() as RigidBody3D
	tv.set("tv_model", model)
	tv.position = Vector3(-3.0, 1.0, 3.0)
	tv.freeze = true
	add_child(tv)
	await _ticks(60)
	if mutate_big:
		for ch in tv.get_children():
			if ch is Node3D:
				(ch as Node3D).scale *= 1.3
	# On the place, centred across it, its back 20 mm off the place's back.
	var own := _visual_box(tv, tv)
	await _set_down(tv, desk, Basis.IDENTITY, Vector3((lo.x + hi.x) * 0.5, lo.y, 0.0), lo.z + 0.02 + own.size.z)
	var b := _visual_box(tv, desk)
	var over := hi.y - b.end.y
	var need_over := 0.06 if id == "computer_desk_laminate" else 0.0
	_ok(b.position.x >= lo.x - 0.001 and b.end.x <= hi.x + 0.001 and b.position.z >= lo.z - 0.001
		and b.end.z <= hi.z + 0.001 and absf(b.position.y - lo.y) < 0.015 and over >= need_over,
		"desk/%s: the %s (%.0f x %.0f x %.0f mm) stands on %s, %.0f mm off it, %.0f mm deep of %.0f, %.0f mm clear over it" % [
		id, model, b.size.x * 1000.0, b.size.y * 1000.0, b.size.z * 1000.0, place.get("name", "?"),
		(b.position.y - lo.y) * 1000.0, b.size.z * 1000.0, (hi.z - lo.z) * 1000.0, over * 1000.0])
	tv.queue_free()
	await _ticks(2)
