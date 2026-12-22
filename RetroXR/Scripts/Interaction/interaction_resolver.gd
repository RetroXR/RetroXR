## What the desktop pointer is aiming at: one query, nearest hit wins.
##
## The ray walks the scene front to back and stops at the first thing it can do
## something with. Three consequences worth stating, because each replaces a rule
## that used to be written out longhand:
##
##   * WORLD IS IN THE MASK, so a wall, a desk or a bookcase is a hit that ends
##     the walk. Occlusion is not a separate test bolted onto the result; a wall
##     is simply nearer than what is behind it.
##   * AN AREA IS NOT A SURFACE. A grab zone -- a socket's reach sphere, holding
##     something or not -- is a volume hanging in the air: the walk sees through
##     it and carries on. What a socket holds is reached by its own body. A
##     BODY that yields nothing is the object itself and blocks.
##     Without this the NES's bay zone cast a dead cap over the whole console
##     whenever its flap was shut: not the cart (right) and not the console
##     (wrong), just nothing at all.
##   * A CONTROL RECESSED INTO WHAT YOU ARE POINTING AT BEATS IT, within
##     ENCLOSURE_DEPTH. A console's grab box encloses its own buttons and a
##     keyboard's encloses its keys, so the nearest surface is the shell and the
##     thing you meant is a few millimetres behind it.
##
## There is no priority ladder. Ranking button over pointer over pickable
## regardless of distance is what let a button four metres away beat a cartridge
## in front of your face; the ladder only existed because the two rays it was
## reconciling could not see each other's geometry.
class_name InteractionResolver
extends RefCounted


## 1:World, 3:Pickable, 21:XRPointer, 23:XRPointerSuppress. One mask, because a
## nearest-hit rule is meaningless across two queries that see different worlds.
const QUERY_MASK := (1 << 0) | (1 << 2) | (1 << 20) | (1 << 22)
## On a body whose pointer area alone is what a pointer meets (a cabinet aimed at by its own mesh): the body's own
## collision boxes, coarse and standing in front of its doors and its bay, are seen through.
const POINTER_BY_AREA := &"pointer_by_area"

## How far past the first grabbable thing a control still wins.
##
## FLUSH, not merely nearby. The rule has no notion of which side you are coming
## from, so any slack lets a control be operated through the back of the object
## housing it: the keyboard's key field sits 1 mm under the board's top face but
## 13 mm above its underside and 12 mm inside its back edge, so at 50 mm the board
## could not be picked up from below, from behind, or by its palm rest — every aim
## that happened to line up with a key gave the key.
##
## 5 mm keeps a control that is level with the surface it sits in and drops one
## that is merely inside the volume. A control recessed deeper than this needs the
## shell carved away in front of it, which is what every other case in the room
## already does.
const ENCLOSURE_DEPTH := 0.005
## How far inside its host's box a seated medium (MediaTray.SEATED_IN_HOST) is still
## reached through it: a tape in the Datasette's door lies 18-30 mm behind the box.
const SEATED_DEPTH := 0.04
## How far inside its object's box a seated cover (a CoverSlots slot's: a battery door, a bay's lid) is still
## reached through it, from in front of its outer face. A mod's shell lays its cover flush with the case, and the
## case's grab and pointer boxes stand 5-15 mm proud of it (the TurboExpress's battery cover 12-15 mm under its
## body box, the Saturn's battery door 5): the cover could not be pointed at at all, only the console behind it.
## From behind (through the object) it is never reached, so a handheld is still picked up by its face.
const COVER_DEPTH := 0.02
## How far inside its console's box a unit seated in one of the console's own unit sockets (ExpansionPort.GROUP:
## the A501 in the A500's trapdoor) is still reached through it, from the socket's open side (the zone's +Y, out
## of the bay). The A501 lies 4 mm inside the A500's grab and pointer boxes, which stand down to the feet, and with
## the trapdoor cover off the desktop pointer gave the computer, never the card (2026-12-16). From the other side
## (through the case) it is never reached.
const UNIT_DEPTH := 0.02

## How near (degrees of view) the crosshair must pass to a control on the thing in the hand for
## it to count as "looked at", and the least that is in metres. A held object's own shell is hit
## first almost anywhere on it, and a control sunk into it -- a power switch in its recess -- is
## only reached by a ray that threads the opening; this is what makes the control light when the
## crosshair is on it as the eye sees it.
const ASSIST_ANGLE_DEG := 1.25
const ASSIST_MIN_GAP := 0.003
const ASSIST_REACH := 1.5
## How far behind the point where the ray meets the held object's own body a control may sit and
## still be in sight: a recess, not the far side. A switch on the back of a console must not be
## worked through the console.
const ASSIST_HIDDEN_DEPTH := 0.015
## How long the list of the held object's controls is kept before it is walked again (a model can
## finish loading after the grab).
const ASSIST_CONTROLS_TTL_MS := 1000

static var _assist_held_id := 0
static var _assist_controls: Array[Node3D] = []
static var _assist_walked_ms := 0

## Hits to walk before giving up. Only volumes overlapping at one spot cost steps: a handheld's back
## holds a cover's slot, its six cells' slots and a socket's reach, all over its battery cover.
const MAX_STEPS := 16


## `passes_through`: a node whose own shapes the ray never meets (what DesktopPickup.ray_passes_through names: a held
## stylus drawn AT the crosshair on a touch screen would otherwise stand in front of the point it touches).
static func resolve_desktop(
		space_state: PhysicsDirectSpaceState3D,
		from: Vector3,
		to: Vector3,
		grabber: Node3D,
		passes_through: Node = null) -> InteractionTarget:
	if space_state == null:
		return InteractionTarget.none()

	# A menu drawn over the room is what the crosshair is on, whatever is nearer.
	var menu := MenuOnTop.menu_hit(space_state, from, to)
	if not menu.is_empty():
		var on_menu := _classify(menu, from, grabber)
		if on_menu.is_valid():
			return on_menu

	var exclude: Array[RID] = []
	var found: InteractionTarget = null

	for _step in MAX_STEPS:
		var query := PhysicsRayQueryParameters3D.create(from, to, QUERY_MASK)
		query.collide_with_bodies = true
		query.collide_with_areas = true
		query.exclude = exclude
		var hit := space_state.intersect_ray(query)
		if hit.is_empty():
			break
		if hit.collider is Node and (hit.collider as Node).has_meta(POINTER_BY_AREA):
			exclude.append(hit.rid)
			continue
		if is_instance_valid(passes_through) and hit.collider is Node \
				and (hit.collider == passes_through or passes_through.is_ancestor_of(hit.collider as Node)):
			exclude.append(hit.rid)
			continue
		# A socket's REACH SPHERE is an affordance volume, not a surface: it is
		# invisible, far bigger than the part it holds, and it overlaps its
		# neighbors. A console's socket on an expansion unit reaches 160 mm, and
		# even as a fallback it handed you the console when you pointed at the air
		# beside the stack. What the socket holds is reached by its own body.
		if hit.collider is XRToolsSnapZone:
			exclude.append(hit.rid)
			continue

		var target := _classify(hit, from, grabber)
		if target.is_valid():
			if found == null:
				# Keep walking a little further: this may be the shell around the
				# control that was actually meant.
				found = target
			elif _is_control(target) and not _is_control(found) \
					and target.distance - found.distance <= ENCLOSURE_DEPTH:
				return target
			elif _seated_in(target, found) and target.distance - found.distance <= SEATED_DEPTH:
				# A medium seated in the thing met first, which a hand may take (an open tray's
				# disc, the Datasette's tape with its door up): the host's box is only round it.
				return target
			elif _cover_on(target, found, from) and target.distance - found.distance <= COVER_DEPTH:
				# A cover seated flush in the thing met first, met from in front of its face: take the cover off.
				return target
			elif _unit_in(target, found, from) and target.distance - found.distance <= UNIT_DEPTH:
				# A unit seated in a bay of the thing met first, met from the bay's open side: take it out.
				return target
			elif not _is_control(target) and target.action_node == found.action_node:
				# The same object again, met on another of its surfaces (a console's pointer box and its body are both
				# its top): not what is behind it. Ending the walk here hid every control recessed into it, however
				# shallow -- the shell Pico's keys, 1.9 mm in. At any depth: every rule after it still measures from
				# where the object was met first, and a handheld's body box stands 6 mm proud of its pointer box, which
				# ended the walk there, short of the battery cover under both.
				exclude.append(hit.rid)
				continue
			else:
				return found
			exclude.append(hit.rid)
			continue

		# Nothing doable here. See through a volume, stop at a surface — except
		# something a socket is holding, which is part of the machine around it
		# rather than an obstacle in front of it. A cart seated in a shut NES
		# stands 2 mm proud of the deck; left to block, it put a dead cap over the
		# whole console, giving neither the cart (right) nor the console (wrong).
		if hit.collider is Area3D or _is_socketed(hit.collider):
			exclude.append(hit.rid)
			continue
		break

	return found if found != null else InteractionTarget.none()


## What the desktop's menu key (Tab) opens a menu over: the object along the camera's aim, or null (the spawn menu).
## The same walk as `resolve_desktop` -- one mask, nearest hit -- read for the object whose menu it is rather than for
## what a press would do: anything with a menu of its own (`toggle_options_ui`), else any pickable (a lock is a verb
## every pickable has). It used to cast against the POINTER layer alone, so it met only what a laser presses: on a piece
## of furniture with drawers that is the drawer pulls and nothing else -- its case, its drawer fronts, its doors and its
## shelves are pickable bodies -- and Tab opened the furniture's menu only when the crosshair was on a pull, and the
## spawn menu otherwise. Nor did it stop at a wall. A volume (an area that is no object's, a snap zone's reach) is seen
## through, as is a body marked POINTER_BY_AREA; a surface that is no object's (a wall) stops it.
static func options_host(space_state: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Node3D:
	if space_state == null or not MenuOnTop.menu_hit(space_state, from, to).is_empty():
		return null
	var exclude: Array[RID] = []
	for _step in MAX_STEPS:
		var query := PhysicsRayQueryParameters3D.create(from, to, QUERY_MASK)
		query.collide_with_bodies = true
		query.collide_with_areas = true
		query.exclude = exclude
		var hit := space_state.intersect_ray(query)
		if hit.is_empty():
			return null
		var collider := hit.collider as Node
		if collider == null or collider.has_meta(POINTER_BY_AREA) or collider is XRToolsSnapZone:
			exclude.append(hit.rid)
			continue
		var host := options_host_of(collider)
		if host != null:
			return host
		if collider is Area3D:
			exclude.append(hit.rid)
			continue
		return null
	return null


## The object whose menu a node is part of, walking up from it: anything with a menu of its own, else any pickable;
## null for a node inside a panel's viewport (a UI click, never an object's) and for one that is nobody's.
static func options_host_of(node: Node) -> Node3D:
	while node:
		if node is XRToolsViewport2DIn3D:
			return null
		if node.has_method("toggle_options_ui") or node is XRToolsPickable:
			return node as Node3D
		node = node.get_parent()
	return null


## A control is something you operate rather than pick up — the kind that is
## allowed to win from inside the object housing it.
static func _is_control(target: InteractionTarget) -> bool:
	return target.kind == InteractionTarget.KIND_BUTTON \
		or target.kind == InteractionTarget.KIND_POINTER


## What this hit means, reading the collider and then its ancestors.
##
## Order within a level is load-bearing: a RetroKeyboard IS an XRToolsPickable, so
## testing pickable before pointer_event is what makes a pointer_event on the board
## itself unreachable — which is why KeyboardKeyField exists as its own area.
static func _classify(
		hit: Dictionary,
		ray_from: Vector3,
		grabber: Node3D) -> InteractionTarget:
	var node := hit.collider as Node
	var distance: float = ray_from.distance_to(hit.position)
	while node:
		if node is VRButton:
			return _make_target(InteractionTarget.KIND_BUTTON, hit.collider as Node3D,
				node as Node3D, node as Node3D, node as Node3D,
				hit.position, distance, true, false)

		if node is XRToolsPickable:
			var pickable := node as XRToolsPickable
			if is_instance_valid(grabber) and pickable.can_pick_up(grabber):
				return _make_target(InteractionTarget.KIND_PICKABLE, hit.collider as Node3D,
					pickable, pickable, null, hit.position, distance, false, true)
			# Refused because a socket is holding it: the socket IS its affordance,
			# so hitting a seated cartridge means "pull it out", not "blocked". Its
			# own pointer body sits in front of the socket's reach sphere, so
			# without this a seated cart makes itself unreachable.
			var holder := _snap_zone_holding(pickable)
			if holder != null and is_instance_valid(grabber) and holder.can_pick_up(grabber):
				return _make_target(InteractionTarget.KIND_SNAP_PICKABLE, hit.collider as Node3D,
					holder, pickable, null, hit.position, distance, false, true)
			return InteractionTarget.none()

		if node.has_method("pointer_event") or node.has_signal("pointer_event"):
			var pointer_target := node as Node3D
			if pointer_target != null and _accepts_pointer(pointer_target, hit.position, ray_from):
				return _make_target(InteractionTarget.KIND_POINTER, hit.collider as Node3D,
					pointer_target, null, pointer_target,
					hit.position, distance, true, false)
			# Declined by an AREA: a volume that said "not here" is seen through, as any other volume is, and the
			# walk goes on to what is behind it. Climbing to its parents instead made the object it hangs off the
			# answer at the volume's own surface, in the air in front of whatever the ray was really on: the Pico
			# lid's grab strip, declining the eject tab, gave the console 7 mm in front of the tab.
			if pointer_target != null and node == hit.collider and hit.collider is Area3D:
				return InteractionTarget.none()

		node = node.get_parent()

	return InteractionTarget.none()


## Let a pointer target refuse a point it does not actually cover.
##
## A pointable area is a box, and some of them are much bigger than the thing
## they represent: the keyboard's key field is one slab over 95% of the board,
## because the caps have no colliders of their own. Declining leaves the walk to
## carry on to whatever is behind — the board itself — so the parts of it with no
## key under them can still be picked up.
##
## Two ways to ask. `accepts_pointer_at(at)` judges the point the ray reached the box at.
## `accepts_pointer_ray(from, at)` is for a control whose box is a fat shell around something
## small (a slider's knob): the point on the shell is nowhere near the thing, so it is given the
## ray itself and asked whether the ray touches it.
static func _accepts_pointer(node: Node3D, at: Vector3, ray_from: Vector3 = Vector3.ZERO) -> bool:
	if node.has_method("accepts_pointer_ray"):
		return bool(node.call("accepts_pointer_ray", ray_from, at))
	if node.has_method("accepts_pointer_at"):
		return bool(node.call("accepts_pointer_at", at))
	return true


## True when `target` is a medium a tray seated inside `found`'s object, to be taken.
static func _seated_in(target: InteractionTarget, found: InteractionTarget) -> bool:
	if target.kind != InteractionTarget.KIND_PICKABLE or found.kind != InteractionTarget.KIND_PICKABLE:
		return false
	var media := target.action_node
	var host := found.action_node
	return is_instance_valid(media) and is_instance_valid(host) and media.has_meta(MediaTray.SEATED_IN_HOST) \
		and host.is_ancestor_of(media)


## True when `target` is a cover seated in one of `found`'s own cover slots (CoverSlots), and the ray comes at its
## outer face (the slot's +Y), not through the object from behind it.
static func _cover_on(target: InteractionTarget, found: InteractionTarget, from: Vector3) -> bool:
	if target.kind != InteractionTarget.KIND_SNAP_PICKABLE or found.kind != InteractionTarget.KIND_PICKABLE:
		return false
	var zone := target.action_node as XRToolsSnapZone
	var host := found.action_node
	if zone == null or not is_instance_valid(host) or not zone.is_in_group(CoverSlots.SLOT_GROUP) \
			or not host.is_ancestor_of(zone):
		return false
	return (target.position - from).dot(zone.global_basis.y) < 0.0


## True when `target` is a unit seated in one of `found`'s own unit sockets (ExpansionPort.GROUP), and the ray comes
## at it from the socket's open side (against the zone's +Y), not through the console.
static func _unit_in(target: InteractionTarget, found: InteractionTarget, from: Vector3) -> bool:
	if target.kind != InteractionTarget.KIND_SNAP_PICKABLE or found.kind != InteractionTarget.KIND_PICKABLE:
		return false
	var zone := target.action_node as XRToolsSnapZone
	var host := found.action_node
	if zone == null or not is_instance_valid(host) or not zone.is_in_group(ExpansionPort.GROUP) \
			or not host.is_ancestor_of(zone):
		return false
	return (target.position - from).dot(zone.global_basis.y) < 0.0


## True when this collider belongs to something a socket is holding.
static func _is_socketed(collider: Object) -> bool:
	var node := collider as Node
	while node:
		if node is XRToolsPickable:
			return _snap_zone_holding(node as XRToolsPickable) != null
		node = node.get_parent()
	return false


## The snap zone currently holding this pickable, or null if a hand has it.
static func _snap_zone_holding(pickable: XRToolsPickable) -> XRToolsSnapZone:
	if not is_instance_valid(pickable) or not pickable.is_picked_up():
		return null
	# Through a Variant, for held_pickable's reason: a holder freed under the
	# pickable (a receptacle rebuilt for a new mains region) is a dead reference,
	# and casting it throws.
	var by: Variant = pickable.get_picked_up_by()
	if not is_instance_valid(by):
		return null
	return by as XRToolsSnapZone


## What a snap zone is holding, or null — including when it is still pointing at
## something that has been freed. A room teardown frees a cable while its plugs
## are seated, and the socket keeps the dead reference: xr-tools guards every one
## of its own reads with is_instance_valid for exactly that reason. The read has
## to go through a Variant, because BOTH casting a freed object and assigning one
## to a typed local throw "Trying to cast a freed object".
static func held_pickable(zone: XRToolsSnapZone) -> XRToolsPickable:
	if not is_instance_valid(zone):
		return null
	var held: Variant = zone.picked_up_object
	if not is_instance_valid(held):
		return null
	return held as XRToolsPickable


static func _make_target(
		kind: StringName,
		hit_node: Node3D,
		action_node: Node3D,
		highlight_node: Node3D,
		pointer_event_target: Node3D,
		position: Vector3,
		distance: float,
		can_activate: bool,
		can_grab: bool) -> InteractionTarget:
	var target := InteractionTarget.new()
	target.kind = kind
	target.hit_node = hit_node
	target.action_node = action_node
	target.highlight_node = highlight_node
	target.pointer_event_target = pointer_event_target
	target.position = position
	target.distance = distance
	target.can_activate = can_activate
	target.can_grab = can_grab
	return target


# ── Controls on what is held ──────────────────────────────────────────────────

## True when `target` is on `held` itself: its shell, or one of its controls.
static func on_held(held: Node3D, target: InteractionTarget) -> bool:
	if not is_instance_valid(held) or target == null or not target.is_valid():
		return false
	for node: Variant in [target.hit_node, target.pointer_event_target]:
		if is_instance_valid(node) and (node == held or held.is_ancestor_of(node as Node)):
			return true
	return false


## `current` -- what the ray resolved to -- unless that is no control and the crosshair passes
## close to one on the HELD object, in which case that control. Wherever the ray reaches a
## control itself the walk above has already said so and this changes nothing.
static func assist_held(held: Node3D, from: Vector3, to: Vector3,
		current: InteractionTarget) -> InteractionTarget:
	if not is_instance_valid(held):
		return current
	var direction := (to - from)
	if direction.length_squared() < 0.000001:
		return current
	direction = direction.normalized()
	# Nothing behind the held object's own body is in sight -- the resolver's ray does not see a
	# held body, so a control on its far side can be reached through it by either path.
	var hidden_past := held_body_distance(held, from, to) + ASSIST_HIDDEN_DEPTH
	if current != null and current.is_valid() and current.can_activate:
		var hit_held := is_instance_valid(current.hit_node) \
			and (current.hit_node == held or held.is_ancestor_of(current.hit_node))
		if not hit_held or current.distance <= hidden_past:
			return current
		current = InteractionTarget.none()
	var tolerance := tan(deg_to_rad(ASSIST_ANGLE_DEG))
	var best: Node3D = null
	var best_score := INF
	var best_t := 0.0
	for node: Node3D in _held_controls(held):
		if not is_instance_valid(node) or not node.is_visible_in_tree():
			continue
		var volume: Dictionary = node.call("desktop_aim_volume")
		if volume.is_empty():
			continue
		var gap := ray_box_gap(from, direction, volume["to_local"], float(volume["scale"]),
			volume["box"], ASSIST_REACH)
		var allowed := maxf(ASSIST_MIN_GAP, tolerance * float(gap["t"]))
		if float(gap["gap"]) > allowed or float(gap["t"]) > hidden_past:
			continue
		var score := float(gap["gap"]) / allowed
		if score < best_score:
			best_score = score
			best = node as Node3D
			best_t = float(gap["t"])
	if best == null:
		return current
	return _make_target(InteractionTarget.KIND_POINTER, best, best, best, best,
		from + direction * best_t, best_t, true, false)


## The held object's controls (whatever answers pointer_event and desktop_aim_volume). Asked every
## physics frame while something is held, so the walk is kept for the object and redone only when
## another is held or ASSIST_CONTROLS_TTL_MS has passed.
static func _held_controls(held: Node3D) -> Array[Node3D]:
	var now := Time.get_ticks_msec()
	if held.get_instance_id() == _assist_held_id and now - _assist_walked_ms < ASSIST_CONTROLS_TTL_MS:
		return _assist_controls
	_assist_held_id = held.get_instance_id()
	_assist_walked_ms = now
	_assist_controls.clear()
	for node: Node in held.find_children("*", "Node3D", true, false):
		if node.has_method("pointer_event") and node.has_method("desktop_aim_volume"):
			_assist_controls.append(node as Node3D)
	return _assist_controls


## How far along `from` -> `to` the ray first meets the held object's own body (its collision
## shapes, or any body under it), INF where it misses or the object is not in a world.
static func held_body_distance(held: Node3D, from: Vector3, to: Vector3) -> float:
	var body := held as CollisionObject3D
	if body == null or not held.is_inside_tree():
		return INF
	var space := held.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, to, body.collision_layer)
	query.collide_with_areas = false
	var exclude: Array[RID] = []
	for i in MAX_STEPS:
		query.exclude = exclude
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return INF
		var collider := hit.get("collider") as Node
		if collider != null and (collider == held or held.is_ancestor_of(collider)):
			return from.distance_to(hit["position"])
		exclude.append(hit["rid"])
	return INF


## How near the ray `from` + t * `direction` (t in 0..`reach`) comes to a box, and at which t:
## {gap, t}. `to_local` takes world points into the box's own space and `scale` is that space's
## scale (so the gap comes out in metres). The distance from a point on the ray to a box is
## convex in t, so a ternary search finds the least; it is 0 when the ray goes through the box.
static func ray_box_gap(from: Vector3, direction: Vector3, to_local: Transform3D, scale: float,
		box: AABB, reach: float) -> Dictionary:
	var lo := 0.0
	var hi := reach
	var local_from := to_local * from
	var local_dir := to_local.basis * direction
	for i in 40:
		var a := lo + (hi - lo) / 3.0
		var b := hi - (hi - lo) / 3.0
		if _box_distance(box, local_from + local_dir * a) < _box_distance(box, local_from + local_dir * b):
			hi = b
		else:
			lo = a
	var t := (lo + hi) * 0.5
	return {"gap": _box_distance(box, local_from + local_dir * t) * scale, "t": t}


static func _box_distance(box: AABB, p: Vector3) -> float:
	var end := box.position + box.size
	var d := Vector3(maxf(maxf(box.position.x - p.x, 0.0), p.x - end.x),
		maxf(maxf(box.position.y - p.y, 0.0), p.y - end.y),
		maxf(maxf(box.position.z - p.z, 0.0), p.z - end.z))
	return d.length()
