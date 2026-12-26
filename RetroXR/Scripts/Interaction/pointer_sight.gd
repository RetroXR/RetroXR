## Whether the ROOM stands between a hand's laser and what it points at: a wall, a floor, a shut door, a window.
##
## The laser's RayCast meets only the layers a laser works (pointable things and pages), so a wall was nothing to it and
## the next room's objects were picked, lit and grabbed through it (the owner, in the high-rise, 2026-12-25). The
## desktop's crosshair never did: the World layer is in its one mask (InteractionResolver).
##
## ONLY THE ROOM COUNTS. A first version (5f7dddd57, backed out by cdbaeb16d) let every object's boxes stand in the way
## too, and those are coarser than what they hold: a console hid its own buttons and its neighbour's. So a World body
## that is part of an object (a pickable above it) is seen through, and so is the player's real room, whose scan is
## boxes round the furniture and a mesh some centimetres off.
class_name PointerSight
extends RefCounted

## 1:World.
const ROOM_MASK := 1 << 0
## How far behind a room's surface a thing is still met: an outlet or a switch set into its wall, a door's own knob
## and handle, a thing standing against it. Under any wall here (the high-rise's thinnest is 11 cm).
const SET_IN := 0.05
## Bodies looked past before giving up: only an object's own World parts, or a scan's, cost one.
const MAX_STEPS := 8


## The room's surface between `from` and `at`, where the ray met `target`: intersect_ray's Dictionary, empty for none.
static func room_before(space: PhysicsDirectSpaceState3D, from: Vector3, at: Vector3, target: Node) -> Dictionary:
	var span := from.distance_to(at) - SET_IN
	if space == null or span <= 0.0:
		return {}
	var query := PhysicsRayQueryParameters3D.create(from, from.move_toward(at, span), ROOM_MASK)
	var exclude: Array[RID] = []
	for _step in MAX_STEPS:
		var hit := space.intersect_ray(query)
		if hit.is_empty() or _is_room(hit.collider as Node, target):
			return hit
		exclude.append(hit.rid)
		query.exclude = exclude
	return {}


static func _is_room(body: Node, target: Node) -> bool:
	if body is RealRoomSurface:
		return false
	if is_instance_valid(target) and (body == target or body.is_ancestor_of(target) or target.is_ancestor_of(body)):
		return false
	var at := body
	while at != null:
		if at is XRToolsPickable:
			return false
		at = at.get_parent()
	return true
