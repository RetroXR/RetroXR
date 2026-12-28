## RoomFurnishings -- a room's furnishings saved apart from its save slots, and put on whatever save the room stands in.
##
## A furnishing layout is a slot file (ScenePersistence: the same version, entries, manifest and picture, which is why
## this extends it) that holds the furniture, the decor, the rugs and posters, the room's style and its finishes, and
## nothing else. The player's own are in user://furnishings/<room>/; the ready-made ones are RoomLayouts', read here for
## their furnishings alone.
##
## `apply` swaps the furnishings IN PLACE: the consoles are not rebuilt, so a running game runs on. The save slot is never
## written by it; the slot simply saves the room as it stands, so a slot always holds furnishings of its own.
##
## What stood on a piece that went: with the piece of the same type in the new layout (its place in the drawer, on the
## shelf or in the stand kept), or else set down on clear floor nearby. The furnishings as they were are kept in one file
## (BEFORE), which "Put Back" applies.
##
## Televisions and boomboxes are gear, not furnishings: consoles are wired to one and tapes are in the other. A ready-made
## layout brings its own only to a room that has none.
class_name RoomFurnishings
extends ScenePersistence

const FURNISHINGS_DIR := "user://furnishings"
## The furnishings before the last apply. No slot's id can be this (eight hex digits), and no manifest lists it.
const BEFORE := "_before"
const OVERLAY_OWNER := &"furnishings"
## World and Pickable: what a thing can stand on or run into.
const SOLID := 0b101
## Where a thing is set down: how far out it looks, and the clear height it would like over it (not under a bed).
const REACH := 3.0
const STEP := 0.25
const HEADROOM := 0.5
## How near a thing still is to where an apply put it for Put Back to take it along.
const UNTOUCHED := 0.3

## What the last apply moved, for Put Back: {root (instance id), riders, extras}. This run's only; the file outlives it.
static var _last := {}

## node -> its saved type, from the last _snapshot.
var _types: Dictionary = {}


# ── what is a furnishing ──────────────────────────────────────────────────────

## Everything on the SPAWN menu's Furniture tab (a mod's too), and what decorates a room. By class, so a new piece built on
## one of these is in; room_furnishings_tests holds every shipped row of the tab to it.
static func is_furnishing(node: Node) -> bool:
	if node is Poster:
		# One stuck to a television or a console is that thing's.
		var host := _spawned_root(node.get_parent())
		return host == null or is_furnishing(host)
	if node is Table or node is Nightstand or node is DrawerFurniture or node is Seat or node is SpeakerStand \
			or node is BedroomDecor or node is RobotGamer:
		return true
	return node.has_meta(MOD_TYPE_META) and _is_mod_furniture(str(node.get_meta(MOD_TYPE_META)))


## The same of a saved entry's type, for a file that holds more than furnishings (a ready-made layout).
static func is_furnishing_type(type: String) -> bool:
	return type in ["poster", "robot_gamer"] or type in BEDROOM_DECOR_IDS or type in DECOR_FURNITURE_IDS \
		or SpawnCatalog.FURNITURE.any(func(row: Array) -> bool: return row[1] == type) or _is_mod_furniture(type)


static func _is_mod_furniture(type: String) -> bool:
	return SpawnCatalog.mod_spawnables().any(func(row: Dictionary) -> bool:
		return row["type"] == type and row["tab"] == "furniture")


## Furniture a thing can be in the way of, as a lamp or a picture is not.
static func _is_bulky(node: Node) -> bool:
	return not (node is Poster or node is BedroomDecor or node is RobotGamer)


# ── the store ─────────────────────────────────────────────────────────────────

func slot_dir() -> String:
	return "%s/%s" % [FURNISHINGS_DIR, room_id.uri_encode()]


## The ready-made ones first, then the player's own.
func get_slots() -> Array[Dictionary]:
	var out := RoomLayouts.slots_for(room_id)
	for s: Variant in _load_manifest().get("slots", []):
		out.append(s as Dictionary)
	return out


func has_before() -> bool:
	return FileAccess.file_exists(_slot_file(BEFORE))


## The furnishings of the room as it stands, in a slot file's shape. What one of them holds that is no furnishing (the
## loudspeaker on a stand) is left out of the numbering, so every reference to it is written as empty.
func _snapshot(root: Node) -> Dictionary:
	_types.clear()
	var ids := {}
	for node: Node in _spawned_in(root):
		if is_furnishing(node):
			ids[node] = ids.size()
	_build_descendant_index(root)
	var objects: Array[Dictionary] = []
	for node: Node in ids:
		var entry := serialize_node(node, ids[node], ids)
		if entry.is_empty():
			push_warning("[Furnishings] %s has no save entry: left where it is" % node.name)
			continue
		_types[node] = str(entry["type"])
		objects.append(entry)
	_clear_descendant_index()
	var out := {"version": VERSION, "objects": objects}
	var fixtures := _collect_fixtures(root).filter(func(rec: Dictionary) -> bool:
		return not root.get_node_or_null(NodePath(str(rec["path"]))) is RetroTV)
	if not fixtures.is_empty():
		out["fixtures"] = fixtures
	var look := _room_look(root)
	if look != null and not look.look.is_empty():
		out["look"] = look.look
	var options := RoomOptions.in_room(root)
	if options != null and not options.values().is_empty():
		out["room_options"] = options.values()
	return out


## A layout's file, checked as a slot is; {} when it cannot be used. From a ready-made one, its furnishings, and its
## television and boomboxes where the room has none of its own.
func _read_layout(root: Node, id: String) -> Dictionary:
	var ready_made := RoomLayouts.is_layout_slot(id)
	var path := RoomLayouts.path_of_slot(id) if ready_made else _slot_file(id)
	var objects: Variant = _read_objects(path) if not path.is_empty() else null
	if not objects is Array:
		push_warning("[Furnishings] '%s' cannot be read (%s): the room is left as it is" % [id, path])
		return {}
	var doc := JsonStore.read_dict(path)
	var out := {"objects": objects, "look": doc.get("look", ""), "room_options": doc.get("room_options", {}),
		"fixtures": doc.get("fixtures", [])}
	if ready_made:
		var gear := _spawned_in(root)
		gear.append_array(root.get_tree().get_nodes_in_group("fixture"))
		var has_tv := gear.any(func(n: Node) -> bool: return n is RetroTV)
		var has_box := gear.any(func(n: Node) -> bool: return n is Boombox)
		var kept: Array = []
		var left_out := {}
		for entry: Dictionary in objects:
			var type := str(entry["type"])
			if is_furnishing_type(type) or (type == "tv" and not has_tv) or (type in BOOMBOX_IDS and not has_box):
				kept.append(entry)
			else:
				left_out[int(entry["id"])] = true
		_forget_ids(kept, left_out)
		out["objects"] = kept
	return out


# ── the swap ──────────────────────────────────────────────────────────────────

## Take the room's furnishings away and put layout `id`'s in their place. A coroutine. False, and the room as it was, for a
## layout that cannot be read, a room that is somebody else's, or a swap already under way.
func apply(root: Node, id: String) -> bool:
	if swapping:
		print("[Furnishings] a swap is under way: '%s' not applied" % id)
		return false
	if not RoomOptions.may_change(root.get_tree()):
		print("[Furnishings] not applied: in a session the room is the host's")
		return false
	var want := _read_layout(root, id)
	if want.is_empty():
		return false
	DirAccess.make_dir_recursive_absolute(slot_dir())
	if not _write_scene_to_file(root, _slot_file(BEFORE)):
		push_warning("[Furnishings] '%s' not applied: the furnishings there are could not be kept for Put Back" % id)
		return false
	swapping = true
	var overlay := root.get_tree().root.get_node_or_null("LoadingOverlay")
	if overlay != null:
		overlay.begin(OVERLAY_OWNER, "FURNISHING  %s" % RoomCatalog.title_of(room_id))
		restore_progress.connect(func(done: int, total: int) -> void:
			overlay.set_phase(OVERLAY_OWNER, "PLACING FURNISHINGS  %d / %d" % [done, total],
				float(done) / maxf(total, 1.0)))
	var ok: bool = await _swap(root, want, id)
	swapping = false
	if overlay != null:
		overlay.end(OVERLAY_OWNER)
	return ok


func _swap(root: Node, want: Dictionary, id: String) -> bool:
	var tree := root.get_tree()
	var pieces: Array[Node] = []
	pieces.assign(_types.keys())
	await tree.physics_frame
	if not is_instance_valid(root) or not root.is_inside_tree():
		return false
	pieces = pieces.filter(func(p: Variant) -> bool: return is_instance_valid(p))
	var riders := _find_riders(root, pieces)
	var extras: Array = []
	if id == BEFORE and int(_last.get("root", 0)) == root.get_instance_id():
		_recall(riders)
		extras = _last["extras"]
	_last = {}

	var held := {}
	_hold_still_group(root, held)
	_take_away(root, pieces, extras)
	await tree.process_frame
	if not is_instance_valid(root) or not root.is_inside_tree():
		_let_go(held)
		return false

	_dress_room(root, want)
	var generation := _restore_generation + 1
	var spawned: Dictionary = await instantiate_objects_async(root, want["objects"])
	# A drawer's body follows its handle on the physics tick, and the queries below see a body from the tick after.
	for i in 3:
		await tree.physics_frame
	if not _still_ours(root, generation):
		_let_go(held)
		print("[Furnishings] '%s': the room changed under the swap, which stops here" % id)
		return false
	var made: Dictionary = {}
	for entry: Dictionary in want["objects"]:
		var node: Variant = spawned.get(int(entry["id"]))
		if is_instance_valid(node):
			made[node] = str(entry["type"])
	await _seat_riders(root, riders, made)
	if not _still_ours(root, generation):
		_let_go(held)
		return false
	_let_go(held)
	var nm := tree.root.get_node_or_null("NetworkManager")
	if nm != null:
		for node: Node3D in made:
			nm.on_local_spawn(node)
	_last = {"root": root.get_instance_id(), "riders": riders.values(), "extras": made.keys().filter(
		func(n: Node) -> bool: return n is RetroTV or n is Boombox)}
	print("[Furnishings] '%s' applied to %s: %d pieces away, %d in, %d things moved with them" % [id, room_id,
		pieces.size(), made.size(), riders.size()])
	return true


func _dress_room(root: Node, want: Dictionary) -> void:
	_restore_fixtures(root, want["fixtures"])
	var look := str(want["look"])
	var values: Dictionary = want["room_options"] if want["room_options"] is Dictionary else {}
	if RoomOptionCatalog.has_options(room_id):
		RoomOptions.ensure(root, room_id).put_on(values, look)
	else:
		_restore_look(root, look)
		_restore_options(root, values)


## Free the pieces, with what is in their sockets let go of first. `extras`: the television and boomboxes a ready-made
## layout brought, which Put Back takes away again unless something has been plugged or put into one since.
func _take_away(root: Node, pieces: Array[Node], extras: Array) -> void:
	# The player gets up before the seat goes, not as it goes.
	for piece in pieces:
		if piece is Seat and (piece as Seat).is_occupied():
			(piece as Seat).stand()
	# A thing of the player's that is a child of a piece must not go with it.
	for node: Node in _spawned_in(root):
		if node in pieces or node in extras:
			continue
		if pieces.any(func(p: Node) -> bool: return p.is_ancestor_of(node)):
			print("[Furnishings] %s was part of a piece that goes: it stays" % node.name)
			node.reparent(root)
	Vanish.instant = true
	for piece in pieces:
		for zone: Node in piece.find_children("*", "XRToolsSnapZone", true, false):
			var occupant: Variant = zone.get("picked_up_object")
			if not is_instance_valid(occupant):
				continue
			(zone as XRToolsSnapZone).drop_object()
			# A cover or a cell belongs to the piece it is on.
			if occupant is PortCover or occupant is BatteryCell:
				occupant.drop_and_free()
	for piece in pieces:
		if piece.has_method("drop_and_free"):
			piece.call("drop_and_free")
		else:
			piece.queue_free()
	for extra: Variant in extras:
		if not is_instance_valid(extra) or (extra as Node).is_queued_for_deletion():
			continue
		var used := (extra as Node).find_children("*", "XRToolsSnapZone", true, false).any(func(z: Node) -> bool:
			var o: Variant = z.get("picked_up_object")
			return is_instance_valid(o) and not o is PortCover)
		if used or (extra as XRToolsPickable).is_picked_up():
			print("[Furnishings] %s came with the layout and is in use: it stays" % (extra as Node).name)
		else:
			Trash.delete_with_dependents(extra as XRToolsPickable)
	Vanish.instant = false


# ── what stands on what ───────────────────────────────────────────────────────

## Every body that stands on, in or in a socket of one of `pieces`, itself or on top of one that does. body -> {body, type
## and at (the piece's), path (what of the piece it is on: a drawer, a socket), rel (its pose in that), zone (it is in a
## socket), base (the body the pile stands by), from}.
func _find_riders(root: Node, pieces: Array[Node]) -> Dictionary:
	var out := {}
	for piece in pieces:
		for zone: Node in piece.find_children("*", "XRToolsSnapZone", true, false):
			var body: Variant = zone.get("picked_up_object")
			if is_instance_valid(body) and body is RigidBody3D and not body in pieces \
					and not (body is PortCover or body is BatteryCell):
				out[body] = _rider(body, piece, zone as Node3D, body, true)
	var loose := _loose_gear(root)
	var on := {}
	for body: RigidBody3D in loose:
		on[body] = _under(body)
	for body: RigidBody3D in loose:
		for collider: Node3D in on[body]:
			var piece := _spawned_root(collider)
			if piece in pieces and not piece is Poster:
				out[body] = _rider(body, piece, collider, body, false)
				break
	# Then what stands on those, until nothing more does.
	var grew := true
	while grew:
		grew = false
		for body: RigidBody3D in loose:
			if out.has(body):
				continue
			for collider: Node3D in on[body]:
				var under := _spawned_root(collider)
				if out.has(under):
					var r: Dictionary = (out[under] as Dictionary).duplicate()
					r.merge({"body": body, "zone": false, "from": body.global_transform,
						"rel": r["from"].affine_inverse() * body.global_transform, "carrier": under}, true)
					out[body] = r
					grew = true
					break
	return out


func _rider(body: RigidBody3D, piece: Node, frame: Node3D, base: RigidBody3D, zone: bool) -> Dictionary:
	return {"body": body, "type": _types.get(piece, ""), "at": (piece as Node3D).global_position,
		"path": piece.get_path_to(frame), "rel": frame.global_transform.orthonormalized().affine_inverse() * body.global_transform,
		"zone": zone, "base": base, "carrier": null, "from": body.global_transform}


## Put Back: whatever is still where the last apply put it goes back to where it was before that.
func _recall(riders: Dictionary) -> void:
	for r: Dictionary in _last["riders"]:
		var body: Variant = r["body"]
		if not is_instance_valid(body) or not r.has("to") or (body as XRToolsPickable) == null:
			continue
		var in_socket: bool = (body as XRToolsPickable).is_picked_up()
		if (body as Node3D).global_position.distance_to(r["to"]) < UNTOUCHED and (not in_socket or riders.has(body)):
			riders[body] = r


## The bodies of the player's gear that stand loose: not in a hand or a socket, and no lead's end (it hangs on its lead,
## and falls to wherever that lies).
func _loose_gear(root: Node) -> Array[RigidBody3D]:
	var out: Array[RigidBody3D] = []
	for node: Node in _spawned_in(root):
		if is_furnishing(node) or node is CompositeCable or node is PowerCord:
			continue
		var bodies: Array[Node] = [node]
		if node is SpeakerPair:
			bodies = node.find_children("*", "RigidBody3D", true, false)
		for b: Node in bodies:
			var body := b as RigidBody3D
			if body == null or body is RcaPlug or body is CablePlug or body is ControllerPlug:
				continue
			if body is XRToolsPickable and Trash.is_held(body as XRToolsPickable) \
					or XRToolsSnapZone.holder_of(body) != null:
				continue
			out.append(body)
	return out


## What a body stands on: whatever is in a thin slab at its foot, drawn in from its sides so a neighbor is not in it.
func _under(body: RigidBody3D) -> Array[Node3D]:
	var box := _bounds(body)
	var foot := AABB(Vector3(box.position.x + box.size.x * 0.1, box.position.y - 0.015, box.position.z + box.size.z * 0.1),
		Vector3(box.size.x * 0.8, 0.03, box.size.z * 0.8))
	return _in_box(body.get_world_3d().direct_space_state, foot, [body])


static func _in_box(space: PhysicsDirectSpaceState3D, box: AABB, but: Array) -> Array[Node3D]:
	var shape := BoxShape3D.new()
	shape.size = box.size.max(Vector3.ONE * 0.005)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = box.get_center()
	query.collision_mask = SOLID
	var rids: Array[RID] = []
	for body: CollisionObject3D in but:
		rids.append(body.get_rid())
	query.exclude = rids
	var out: Array[Node3D] = []
	for hit in space.intersect_shape(query, 32):
		var found := hit["collider"] as Node3D
		# A deck's tray is a body of its own.
		if found != null and not found in out and not but.any(func(b: Node) -> bool: return b.is_ancestor_of(found)):
			out.append(found)
	return out


## A body's own shapes, as one box in the world.
static func _bounds(body: RigidBody3D) -> AABB:
	var out := AABB()
	var first := true
	for child in body.get_children():
		var cs := child as CollisionShape3D
		if cs == null or cs.shape == null or cs.disabled:
			continue
		var box := cs.global_transform * cs.shape.get_debug_mesh().get_aabb()
		out = box if first else out.merge(box)
		first = false
	return AABB(body.global_position - Vector3.ONE * 0.02, Vector3.ONE * 0.04) if first else out


static func _spawned_root(node: Node) -> Node:
	while node != null and not node.is_in_group("spawned"):
		node = node.get_parent()
	return node


static func _spawned_in(root: Node) -> Array[Node]:
	return root.get_tree().get_nodes_in_group("spawned").filter(func(n: Node) -> bool:
		return root.is_ancestor_of(n) and not n.is_queued_for_deletion())


# ── putting it all down again ─────────────────────────────────────────────────

## Each rider with the new piece of its old one's type, the nearest where there are several and one new piece for one old
## one; the rest on the floor. Then whatever a new piece stands in the middle of, out of its way.
func _seat_riders(root: Node, riders: Dictionary, made: Dictionary) -> void:
	var stands_for := {}   # "type|at" -> the new piece, or null
	var taken := {}
	for r: Dictionary in riders.values():
		var key := "%s|%s" % [r["type"], r["at"]]
		if stands_for.has(key):
			continue
		var best: Node3D = null
		for node: Node3D in made:
			if made[node] != r["type"] or taken.has(node):
				continue
			if best == null or node.global_position.distance_to(r["at"]) < best.global_position.distance_to(r["at"]):
				best = node
		stands_for[key] = best
		if best != null:
			taken[best] = true
	var piles := {}        # base -> the bodies set down together
	for body: Variant in riders:
		if not is_instance_valid(body):
			continue
		var r: Dictionary = riders[body]
		if str(r["type"]).is_empty():
			_put(body, r["from"])
			continue
		var piece: Node3D = stands_for["%s|%s" % [r["type"], r["at"]]]
		var frame := piece.get_node_or_null(r["path"]) as Node3D if piece != null else null
		if frame == null:
			if not piles.has(r["base"]):
				piles[r["base"]] = [] as Array[RigidBody3D]
			(piles[r["base"]] as Array[RigidBody3D]).append(body)
		elif r["zone"] and frame is XRToolsSnapZone:
			(frame as XRToolsSnapZone).pick_up_object(body)
		else:
			_put(body, _pose_on(r, riders, frame))
	await root.get_tree().physics_frame
	for base: Variant in piles:
		await _set_down(root, piles[base])
	if not is_instance_valid(root) or not root.is_inside_tree():
		return
	for body in _loose_gear(root):
		if riders.has(body) or made.has(_spawned_root(body)):
			continue
		var box := _bounds(body)
		# Drawn in, so a console pushed up against the new bed is left there.
		var core := AABB(box.position + box.size * 0.1 + Vector3.UP * 0.01, box.size * 0.8)
		if not _in_box(body.get_world_3d().direct_space_state, core, [body]).any(func(c: Node3D) -> bool:
				var root_of := _spawned_root(c)
				return made.has(root_of) and _is_bulky(root_of)):
			continue
		var pile: Array[RigidBody3D] = [body]
		_add_pile(body, _loose_gear(root), pile)
		print("[Furnishings] %s stands where new furniture is: moved out of its way" % body.name)
		for b in pile:
			riders[b] = {"body": b, "type": "", "at": Vector3.ZERO, "from": b.global_transform}
		await _set_down(root, pile)
	for body: Variant in riders:
		if is_instance_valid(body):
			riders[body]["to"] = (body as Node3D).global_position


## Where a rider goes on its new piece: in the frame it stood in, or on the thing it stood on, down to that frame.
func _pose_on(r: Dictionary, riders: Dictionary, frame: Node3D) -> Transform3D:
	var at: Transform3D = r["rel"]
	var carrier: Variant = r["carrier"]
	while carrier != null and riders.has(carrier):
		var under: Dictionary = riders[carrier]
		at = under["rel"] * at
		carrier = under["carrier"]
	return frame.global_transform.orthonormalized() * at


func _add_pile(under: RigidBody3D, gear: Array[RigidBody3D], pile: Array[RigidBody3D]) -> void:
	for body in gear:
		if not body in pile and _under(body).any(func(c: Node3D) -> bool: return _spawned_root(c) == under):
			pile.append(body)
			_add_pile(body, gear, pile)


## Stand a pile on the room's floor at the nearest clear place, not through a wall, with clear height over it where there
## is any such place.
func _set_down(root: Node, pile: Array[RigidBody3D]) -> bool:
	pile = pile.filter(func(b: Variant) -> bool: return is_instance_valid(b))
	if pile.is_empty():
		return false
	var box := _bounds(pile[0])
	for body in pile:
		box = box.merge(_bounds(body))
	var space := pile[0].get_world_3d().direct_space_state
	var middle := box.get_center()
	for headroom: float in [HEADROOM, 0.0]:
		for offset in _offsets():
			var over := middle + offset
			if offset != Vector3.ZERO and not _room_hit(space, middle, over).is_empty():
				continue
			var ground := _room_hit(space, over, over + Vector3.DOWN * 5.0)
			if ground.is_empty() or (ground["normal"] as Vector3).y < 0.9:
				continue
			var y: float = (ground["position"] as Vector3).y
			var place := AABB(Vector3(over.x - box.size.x * 0.5, y + 0.01, over.z - box.size.z * 0.5),
				box.size + Vector3.UP * headroom)
			if not _in_box(space, place, pile).is_empty():
				continue
			var by := offset + Vector3.UP * (y + 0.003 - box.position.y)
			for body in pile:
				_put(body, body.global_transform.translated(by))
			print("[Furnishings] %s set down %.2f m away%s" % [pile[0].name, offset.length(),
				" with %d on it" % (pile.size() - 1) if pile.size() > 1 else ""])
			await root.get_tree().physics_frame
			return true
	push_warning("[Furnishings] no clear floor within %.1f m for %s: it falls where it is" % [REACH, pile[0].name])
	return false


static func _offsets() -> Array[Vector3]:
	var out: Array[Vector3] = [Vector3.ZERO]
	for ring in range(1, int(REACH / STEP) + 1):
		for i in 12:
			out.append(Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 12.0) * STEP * ring)
	return out


## The first thing of the ROOM's on the way: nothing spawned counts.
static func _room_hit(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, SOLID)
	var skip: Array[RID] = []
	for i in 64:
		query.exclude = skip
		var hit := space.intersect_ray(query)
		if hit.is_empty() or _spawned_root(hit["collider"] as Node) == null:
			return hit
		skip.append(hit["rid"])
	return {}


static func _put(body: RigidBody3D, at: Transform3D) -> void:
	body.global_transform = at
	PhysicsServer3D.body_set_state(body.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, at)
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.reset_physics_interpolation()
