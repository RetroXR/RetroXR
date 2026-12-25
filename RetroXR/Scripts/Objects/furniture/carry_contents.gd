## CarryContents — what lies in a piece of furniture (in its drawers, on its shelf, on its top) is HELD IN PLACE while
## the whole piece is carried, and is ordinary physics again the moment it is put down. Sliding a drawer with the piece
## standing is not a carry: what is in the drawer rides and jostles by physics as it always did.
##
## One rule, chosen 2026-11-14 over what it replaced (docs/dev/furniture.md has the history): physics alone cannot carry
## things in a piece moved as fast as a hand moves it (a pickable settles a few mm into a floor and a floor lifting past
## ~1.3 m/s outruns it; a quarter swing's walls cut through a box in one tick), and the stack of fixes that let it try
## (a speed and thickness threshold, continuous collision switched off, lids) was harder to trust than this.
##
## Each place it carries things is a bin, an Area3D, so Jolt reports what arrives and leaves (no per-tick queries; an
## idle piece costs nothing). The tick the piece is first held (its hold is POLLED by the owner: a ray grab emits no
## picked_up), everything in a bin is latched: frozen kinematic, put on the held layer (it passes through what the
## carried piece passes through, and pushes nothing in the room), and put where it lay in the piece every tick. A thing
## let go into or over the piece mid-carry is ordinary physics. Put down, each is let go with the piece's velocity at its place, on its
## own layer and mask again. Only a body this froze is ever unfrozen; one a hand takes out mid-carry is the hand's.
##
## Lying in a bin is more than reaching into it: a thing that goes down past the bin's floor to where the piece itself stands,
## or lower, stands on something else
## (`_lies_in`). The cube shelf a basket stood in reached into the basket's bin from above, so the basket "carried" the
## whole bookcase (2026-12-24).
##
## The owner calls `add_bin()` once per place, `step()` from its _physics_process AFTER whatever moves it this tick
## (process_physics_priority above the grab driver's and the laser pickup's), every tick, with its own polled `held`,
## and `release()` from _exit_tree.
class_name CarryContents
extends RefCounted

## [{frame: Node3D, box: AABB, area: Area3D}], each box in its frame's own space (a drawer's inside rides its drawer
## body; a shelf or the top, the piece).
var bins: Array[Dictionary] = []

## How near counts as down to the piece's foot, and how far under a bin's floor a thing lying in it may reach (what it
## settles into the floor, and a slight tilt).
const FLOOR_SLACK := 0.02

var _piece: RigidBody3D = null
## What reaches into the bins now, by instance id: {body, bins (the index of each bin it is in)}.
var _in: Dictionary = {}
## The piece's pose at the end of the last tick: the first held tick's move (the hold has already moved it) is measured
## from here, and a latched body's place is taken in it.
var _prev := Transform3D()
var _have_prev := false
## Held since the carry began (the latch is taken on its first tick only).
var _carrying := false
## Latched bodies by instance id: {body, rel (its pose in the piece), mode, layer, mask}.
var _latched: Dictionary = {}
## What the last putting down let go of ([{body, rel}]), and the physics tick it was: take_along. The bins cannot say, they
## lost a latched body the moment it went onto the held layer.
var _put_down: Array[Dictionary] = []
var _put_down_tick := -1


## A place it carries things: `box` in `frame`'s space. `mask` is the layer what it carries is on.
func add_bin(piece: RigidBody3D, frame: Node3D, box: AABB, mask: int) -> void:
	_piece = piece
	var area := Area3D.new()
	area.name = "CarryBin%d" % bins.size()
	area.collision_layer = 0
	area.collision_mask = mask
	area.monitorable = false
	var shape := BoxShape3D.new()
	shape.size = box.size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = box.get_center()
	area.add_child(cs)
	frame.add_child(area)
	area.body_entered.connect(_on_entered.bind(bins.size()))
	area.body_exited.connect(_on_exited.bind(bins.size()))
	bins.append({"frame": frame, "box": box, "area": area})


func step(piece: RigidBody3D, held: bool, delta: float) -> void:
	var now := piece.global_transform
	if not held or not _have_prev:
		_carrying = false
		if not _latched.is_empty():
			_let_go_all(piece, now * _prev.affine_inverse() if _have_prev else Transform3D(), delta, "put down")
		_prev = now
		_have_prev = true
		return
	# What is in it when the carry BEGINS is held; a thing let go into or over it mid-carry is ordinary physics (latched
	# as it arrived, one let go over the top was frozen hanging in the air where the hand let go of it).
	if not _carrying:
		_carrying = true
		_latch_new(piece)
	_carry(now)
	_prev = now


## The piece is about to be PUT from one pose to another in one go (a wall shelf let go of near a wall lands on it, from
## as far as a beam reaches): what lies in it goes along, at rest. It was let go of already this tick (step), and left
## where it was it hung in the air and fell.
func take_along(piece: RigidBody3D, from: Transform3D, to: Transform3D) -> void:
	var along := {}
	if _put_down_tick == Engine.get_physics_frames():
		for row in _put_down:
			if is_instance_valid(row["body"]):
				along[row["body"]] = to * (row["rel"] as Transform3D)
	# And what was put on it while it was carried, which was never latched.
	for id: int in _in.keys():
		var rb: Variant = (_in[id] as Dictionary)["body"]
		if not is_instance_valid(rb):
			_in.erase(id)
			continue
		var loose := rb as RigidBody3D
		if not along.has(loose) and not loose.freeze and not _taken(loose) \
				and _lies_in(piece, loose, (_in[id] as Dictionary)["bins"]):
			along[loose] = to * from.affine_inverse() * loose.global_transform
	for b: RigidBody3D in along:
		var at: Transform3D = along[b]
		b.global_transform = at
		PhysicsServer3D.body_set_state(b.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, at)
		b.linear_velocity = Vector3.ZERO
		b.angular_velocity = Vector3.ZERO
		b.reset_physics_interpolation()
	_prev = to
	if not along.is_empty():
		print("[CarryContents] %s: put in its place %.2f m away, %d thing(s) in it with it" % [piece.name,
			from.origin.distance_to(to.origin), along.size()])


## Let everything go (the owner leaving the tree).
func release(piece: RigidBody3D) -> void:
	if not _latched.is_empty():
		_let_go_all(piece, Transform3D(), 0.0, "gone")
	_in.clear()


## Whether a body is held in place by this piece now (for a test or a probe).
func is_latched(body: Node) -> bool:
	return body != null and _latched.has(body.get_instance_id())


func _on_entered(node: Node3D, bin: int) -> void:
	var rb := node as RigidBody3D
	if rb == null or rb == _piece:
		return
	var id := rb.get_instance_id()
	var row: Dictionary = _in.get(id, {"body": rb, "bins": []})
	(row["bins"] as Array).append(bin)
	_in[id] = row


func _on_exited(node: Node3D, bin: int) -> void:
	var rb := node as RigidBody3D
	if rb == null:
		return
	var id := rb.get_instance_id()
	if not _in.has(id):
		return
	var inside: Array = (_in[id] as Dictionary)["bins"]
	inside.erase(bin)
	if inside.is_empty():
		_in.erase(id)


## Latch whatever lies in the bins and is not latched yet, where it lay in the piece before this tick's move (the piece
## has already been moved this tick; the things in it not yet).
func _latch_new(piece: RigidBody3D) -> void:
	var n := 0
	for id: int in _in.keys():
		if _latched.has(id):
			continue
		var rb: Variant = (_in[id] as Dictionary)["body"]
		if not is_instance_valid(rb):
			_in.erase(id)
			continue
		var b := rb as RigidBody3D
		# Frozen means somebody else owns its pose (a hand, a socket, the cartridge in a console in the drawer).
		if b.freeze or _taken(b):
			continue
		if not _lies_in(piece, b, (_in[id] as Dictionary)["bins"]):
			print("[CarryContents] %s: %s reaches into it but stands on something else; left where it is" % [piece.name,
				b.name])
			continue
		_latched[id] = {"body": b, "rel": _prev.affine_inverse() * b.global_transform, "mode": b.freeze_mode,
			"layer": b.collision_layer, "mask": b.collision_mask}
		b.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		b.freeze = true
		b.collision_layer = piece.picked_up_layer
		b.collision_mask = 0
		n += 1
	if n > 0:
		print("[CarryContents] %s: carried; %d thing(s) in it held in place (%d in all)" % [piece.name, n,
			_latched.size()])


## Whether `b` lies in one of the `inside` bins it reaches into: it does not go down past that bin's floor as far as the
## piece's own foot. (Past the floor alone is not enough: a thing tipped over a desk's edge lies on the desk.) Measured
## where the piece was before this tick's move, as the latch is (a drawer's body has moved with the piece already).
func _lies_in(piece: RigidBody3D, b: RigidBody3D, inside: Array) -> bool:
	if _lowest(b, _prev.affine_inverse() * b.global_transform) > _lowest(piece, Transform3D()) + FLOOR_SLACK:
		return true
	for i: int in inside:
		var frame := bins[i]["frame"] as Node3D
		var in_piece := piece.global_transform.affine_inverse() * frame.global_transform
		var to_bin := (_prev * in_piece).affine_inverse() * b.global_transform
		if _lowest(b, to_bin) >= (bins[i]["box"] as AABB).position.y - FLOOR_SLACK:
			return true
	return false


## The lowest point of a body's own collision, in the frame `to` takes the body's to.
static func _lowest(b: RigidBody3D, to: Transform3D) -> float:
	var low := INF
	for child in b.get_children():
		var cs := child as CollisionShape3D
		if cs == null or cs.shape == null or cs.disabled:
			continue
		var at := to * cs.transform
		var y := at.basis.y.normalized().y        # how upright the shape's own axis stands
		if cs.shape is SphereShape3D:
			low = minf(low, at.origin.y - (cs.shape as SphereShape3D).radius)
		elif cs.shape is CylinderShape3D:
			var c := cs.shape as CylinderShape3D
			low = minf(low, at.origin.y - c.height * 0.5 * absf(y) - c.radius * sqrt(maxf(1.0 - y * y, 0.0)))
		elif cs.shape is CapsuleShape3D:
			var c := cs.shape as CapsuleShape3D
			low = minf(low, at.origin.y - (c.height * 0.5 - c.radius) * absf(y) - c.radius)
		elif cs.shape is ConvexPolygonShape3D:
			for p in (cs.shape as ConvexPolygonShape3D).points:
				low = minf(low, (at * p).y)
		else:
			low = minf(low, (at * cs.shape.get_debug_mesh().get_aabb()).position.y)
	return low


## Put every latched body where it lay in the piece, now. One a hand has taken out meanwhile is its holder's.
func _carry(now: Transform3D) -> void:
	for id: int in _latched.keys():
		var row: Dictionary = _latched[id]
		var rb: Variant = row["body"]
		if not is_instance_valid(rb):
			_latched.erase(id)
			continue
		var b := rb as RigidBody3D
		if _taken(b):
			# Taken by a hand or a laser. Its hold recorded the freeze IT found (ours) and would put it back on release,
			# leaving the thing frozen in the air: it is told to let it go loose. Its layers are the hold's own (it gives
			# back the pickable's original ones); only the freeze mode is ours to give back. Not ours to touch again.
			(b as XRToolsPickable).restore_freeze = false
			b.freeze_mode = row["mode"]
			_latched.erase(id)
			print("[CarryContents] %s was taken out of it while carried" % b.name)
			continue
		var at: Transform3D = now * (row["rel"] as Transform3D)
		b.global_transform = at
		PhysicsServer3D.body_set_state(b.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, at)


## A latched pickable a hand has picked up or a laser holds.
func _taken(b: RigidBody3D) -> bool:
	var p := b as XRToolsPickable
	if p == null:
		return false
	if p.is_picked_up():
		return true
	for pickup in b.get_tree().get_nodes_in_group(XRToolsFunctionPickup.PICKUP_GROUP):
		if pickup.has_method("is_ray_grabbing_target") and pickup.is_ray_grabbing_target(p):
			return true
	return false


func _restore(b: RigidBody3D, row: Dictionary) -> void:
	b.freeze_mode = row["mode"]
	b.collision_layer = row["layer"]
	b.collision_mask = row["mask"]


## Let every latched body go, moving as the piece moves where it is (no jolt).
func _let_go_all(piece: RigidBody3D, motion: Transform3D, delta: float, why: String) -> void:
	var n := 0
	_put_down.clear()
	_put_down_tick = Engine.get_physics_frames()
	for id: int in _latched.keys():
		var row: Dictionary = _latched[id]
		var rb: Variant = row["body"]
		if not is_instance_valid(rb):
			continue
		var b := rb as RigidBody3D
		_put_down.append({"body": b, "rel": row["rel"]})
		b.freeze = false
		_restore(b, row)
		if delta > 0.0:
			var p := b.global_position
			b.linear_velocity = (p - motion.affine_inverse() * p) / delta
		b.angular_velocity = Vector3.ZERO
		b.sleeping = false
		n += 1
	_latched.clear()
	print("[CarryContents] %s: %s; %d thing(s) in it let go to ordinary physics" % [piece.name, why, n])
