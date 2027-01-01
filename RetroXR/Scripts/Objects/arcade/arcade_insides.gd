## ArcadeInsides — what stands inside a shut cabinet is not drawn (docs/dev/arcade.md "The insides of a shut cabinet").
##
## A cabinet, one built from a model or the Morphing one, holds a board in its bay, the board's cords and their plugs, the
## I/O board, the cash box and its coins: on a New Net City more surfaces than the cabinet's own, and none of them seen until
## a door is opened. Once every door, tray and panel is shut and the cabinet has stood still, every drawn thing within its bounds is asked, from points on it, whether
## the shell stops the view of it every way out (`sealed`), on a worker. What is sealed is taken out of the picture; what shows
## through a vent or pokes out of a panel stays. A door, a cover or the tray that moves puts all of it back at once.
##
## The rendering server is told, never the nodes: `visible` is saved and read by other code, and stays what it was. A node
## that is shown, or enters the tree again, tells the server so itself: the worst a missed case does is draw a thing.
class_name ArcadeInsides
extends Node

## Still this long before anything is taken out of the picture.
const SETTLE_SEC := 1.0
## How often the cabinet is looked at for what no signal tells (a door posed by a save, the cabinet carried).
const LOOK_SEC := 0.25
## How often it is asked whether something came or went inside (a coin in the box).
const COUNT_SEC := 4.0
## Moved: the cabinet or a door by this much (metres), a thing inside by this much (a cord settles a little).
const MOVED := 0.001
const PART_MOVED := 0.02
## A thing whose middle is this far out of the cabinet's bounds is not in it (a panel lies on them).
const OUTSIDE := 0.03
## The hidden parts that only a script of the cabinet's own could move are gone round in this many looks.
const ROUNDS := 8
## Points on a part, and the ways out of each, that must all be shut off.
const POINTS := 14

## Surfaces read back from the GPU a frame, for all cabinets, where the caches do not have them (MeshArraysCache).
const READS_PER_FRAME := 1
## A door or a tray this near shut is shut.
const SHUT_DEG := 0.5
const DOOR_THROW_DEG := 30.0
const SHUT_VALUE := 0.01

## What is worked out of a mesh once: its id and which of its surfaces are solid -> {ref: WeakRef, points: its outermost
## vertices, tree: its solid triangles, surfaces: what those come from until a worker has made them}. A worker writes only an
## entry whose cabinet is `_working`, and there is one of those at a time.
static var _shapes := {}
static var _working := 0
static var _reads_frame := -1
static var _reads := 0
static var _ways := PackedVector3Array()

var _cabinet: Node3D = null    # the cabinet's model root, whose meshes are the shell
var _enabled := true
var _hidden := {}              # instance id -> where it stood, in the cabinet's frame
var _loose := {}               # of those, what stands in it and is no part of it (a body, a cord) -> [where, the hidden parts of it]
var _round := 0
var _doors: Array[Node] = []    # its hinges and drawers
var _covers: Array[XRToolsSnapZone] = []
var _movers: Array[Node3D] = []
var _walls: Array = []         # the shell as it was asked of, while its insides are hidden
var _stood: Array[Transform3D] = []
var _box := AABB()
var _still := 0.0
var _look := 0.0
var _count_in := 0.0
var _count := -1
var _near := PackedInt64Array()    # all that was about the cabinet at the last count, its neighbors' parts too
var _job := 0                  # the one asked last; an answer to an older one is dropped
var _asking := false
var _reading := false
var _done := false
var _said_open := ""
var _said_strange := ""
var _join: ArcadeJoin           # what is left in the picture, drawn in a few pieces


## For `cabinet`, the root of a cabinet's model (in its machine, all its doors built).
static func on(cabinet: Node3D) -> ArcadeInsides:
	var it := ArcadeInsides.new()
	it.name = "ArcadeInsides"
	it._cabinet = cabinet
	it._join = ArcadeJoin.new(cabinet)
	cabinet.add_child(it)
	return it


func _ready() -> void:
	# Cabinets that came with one save are not all looked at in one frame.
	_look = randf() * LOOK_SEC
	_find_doors()


## Everything on it that opens. Found again each time it is asked: a cabinet that takes a game's shape has new doors.
func _find_doors() -> void:
	_doors.clear()
	_movers.clear()
	_covers.clear()
	for n in _cabinet.find_children("*", "Area3D", true, false):
		var target: Node3D = null
		if n is VRHinge:
			# A switch that tips (the main switch's rocker) opens nothing.
			if (n as VRHinge).max_deg - (n as VRHinge).min_deg < DOOR_THROW_DEG:
				continue
			target = (n as VRHinge).target
			if not (n as VRHinge).rotation_changed.is_connected(_on_moved):
				(n as VRHinge).rotation_changed.connect(_on_moved)
		elif n is VRDrawer:
			target = (n as VRDrawer).target
			if not (n as VRDrawer).value_changed.is_connected(_on_moved):
				(n as VRDrawer).value_changed.connect(_on_moved)
		if target != null:
			_doors.append(n)
			_movers.append(target)
	var host := CoverSlots.host_of(self)
	var slots := CoverSlots.of(host) if host != null else null
	if slots != null:
		for socket in slots.sockets():
			var zone := slots.slot(socket)
			if zone == null or not _cabinet.is_ancestor_of(zone):
				continue
			_covers.append(zone)
			if not zone.has_dropped.is_connected(_on_cover_moved):
				zone.has_dropped.connect(_on_cover_moved)
	_box = ArcadeCabinetFromModel._mesh_bounds_in(_cabinet, _cabinet)
	_note_stand()


## Every door, tray and panel shut.
func is_shut() -> bool:
	return what_is_open().is_empty()


## The first thing on it that stands open, by name; "" when all of it is shut.
func what_is_open() -> String:
	for d in _doors:
		if not is_instance_valid(d):
			return "a door that is gone"
		if d is VRHinge and absf((d as VRHinge).get_rotation_deg()) > SHUT_DEG:
			return "%s at %.1f deg" % [d.name, (d as VRHinge).get_rotation_deg()]
		if d is VRDrawer and absf((d as VRDrawer).value) > SHUT_VALUE:
			return "%s at %.2f" % [d.name, (d as VRDrawer).value]
	for z in _covers:
		if not is_instance_valid(z) or z.picked_up_object == null:
			return "a cover off %s" % (z.name if is_instance_valid(z) else &"?")
	return ""


func _exit_tree() -> void:
	_open("it goes")
	if _reading and _working == get_instance_id():
		_working = 0    # no worker has it, and what waits for the next frame may never see one
	_reading = false


## The cabinet was built again (it took a game's shape): everything on it is new.
func again() -> void:
	_open("it was built again")
	_stood.clear()


func set_enabled(on_: bool) -> void:
	_enabled = on_
	_open("switched %s" % ("on" if on_ else "off"))


## The parts out of the picture now (a probe, a suite).
func hidden_now() -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	for id: int in _hidden:
		var g := instance_from_id(id) as GeometryInstance3D
		if g != null:
			out.append(g)
	return out


## How it is drawn while it is shut (a probe, a suite).
func join() -> ArcadeJoin:
	return _join


## A cap, a stick or a wheel of the cabinet's moves (ArcadeControlModule).
func stir() -> void:
	_join.stir()


func _on_moved(_v: float) -> void:
	if (_done or _asking) and _has_moved():
		_open("a door moved")


func _on_cover_moved() -> void:
	_open("a cover moved")


func _process(delta: float) -> void:
	_look -= delta
	if _look > 0.0 or not _enabled:
		return
	_look += LOOK_SEC
	if _look <= 0.0:
		_look = LOOK_SEC
	if _stood.is_empty() or _has_moved():
		_open("it moved")
		_note_stand()
		return
	if _eye_inside():
		_open("the player looks inside")
		return
	if _done:
		_watch()
		return
	_still += LOOK_SEC
	if _still >= SETTLE_SEC and not _asking and _working == 0 and _cabinet.is_visible_in_tree() \
			and _cabinet.global_basis.y.normalized().y > 0.95:
		_find_doors()
		var open := what_is_open()
		if open != _said_open:
			_said_open = open
			if not open.is_empty():
				print("[Arcade] %s stands open (%s): its insides are drawn" % [ScreenLayer.whose(_cabinet, _cabinet.name), open])
		if open.is_empty():
			_asking = true
			_working = get_instance_id()
			_ask()
		else:
			_still = 0.0


## Everything back in the picture, and the wait begins again.
func _open(why: String) -> void:
	if not _hidden.is_empty():
		print("[Arcade] %s: its insides are drawn again (%s)" % [ScreenLayer.whose(_cabinet, _cabinet.name), why])
	_show_all()
	_join.part()
	_job += 1
	_asking = false
	_done = false
	_still = 0.0
	_walls = []


func _show_all() -> void:
	for id: int in _hidden:
		_show(id)
	_hidden.clear()
	_loose.clear()


static func _show(id: int) -> void:
	var g := instance_from_id(id) as GeometryInstance3D
	if g != null and g.is_inside_tree():
		RenderingServer.instance_set_visible(g.get_instance(), g.is_visible_in_tree())


func _note_stand() -> void:
	_stood.clear()
	_stood.append(_cabinet.global_transform)
	for m in _movers:
		_stood.append(m.transform if is_instance_valid(m) else Transform3D.IDENTITY)


func _has_moved() -> bool:
	if _stood.size() != _movers.size() + 1:
		return true
	if not _same(_cabinet.global_transform, _stood[0]):
		return true
	for i in _movers.size():
		if not is_instance_valid(_movers[i]) or not _same(_movers[i].transform, _stood[i + 1]):
			return true
	return false


## The same place to a millimetre, at a metre from its origin too.
static func _same(a: Transform3D, b: Transform3D) -> bool:
	return a.origin.distance_to(b.origin) < MOVED and a.basis.x.distance_to(b.basis.x) < MOVED \
		and a.basis.y.distance_to(b.basis.y) < MOVED and a.basis.z.distance_to(b.basis.z) < MOVED


## The player's head through the shell. In the cabinet's bounds alone it is only leaning over the controls.
func _eye_inside() -> bool:
	var eye := get_viewport().get_camera_3d()
	if eye == null or _hidden.is_empty():
		return false
	var at := _cabinet.global_transform.affine_inverse() * eye.global_position
	return _box.has_point(at) and sealed(PackedVector3Array([at]), _walls, 0, _box)


## Shut, and its insides out of the picture: one that is moving (taken away, a cord pulled) is drawn, and what is
## new inside is asked about.
func _watch() -> void:
	var to_me := _cabinet.global_transform.affine_inverse()
	# A board, a coin, a cord: each is one thing to look at, however many parts it is drawn in.
	for id: int in _loose.keys():
		var n := instance_from_id(id) as Node3D
		if n == null or not n.is_inside_tree() or (to_me * _middle_of(n)).distance_to(_loose[id][0]) > PART_MOVED:
			for part: int in _loose[id][1]:
				_show(part)
				_hidden.erase(part)
			_loose.erase(id)
			_done = false
			_still = 0.0
	var ids := _hidden.keys()
	_round = (_round + 1) % ROUNDS
	for i in range(_round, ids.size(), ROUNDS):
		var id: int = ids[i]
		var g := instance_from_id(id) as GeometryInstance3D
		if g == null or not g.is_inside_tree():
			_hidden.erase(id)
		elif (to_me * _middle(g)).distance_to(_hidden[id]) > PART_MOVED:
			_show(id)
			_hidden.erase(id)
			_done = false
			_still = 0.0
	_count_in -= LOOK_SEC
	if _count_in <= 0.0:
		_count_in = COUNT_SEC
		# Mostly nothing about it has changed at all.
		var near := _about()
		if near != _near:
			_near = near
			if _within().size() != _count:
				_done = false
				_still = 0.0
	if _done:
		_join.step(_within)


static func _middle(g: GeometryInstance3D) -> Vector3:
	return g.global_transform * g.get_aabb().get_center()


static func _middle_of(n: Node3D) -> Vector3:
	return _middle(n as GeometryInstance3D) if n is GeometryInstance3D else n.global_position


## What `g` moves with: the nearest body over it, itself with none (a cord always), or null for a part of the cabinet's own.
func _moves_with(g: GeometryInstance3D) -> Node3D:
	if g is VerletRope:
		return g
	var n := g.get_parent()
	while n != null and n != _cabinet:
		if n is RigidBody3D:
			return n as Node3D if not n.is_ancestor_of(_cabinet) else g
		n = n.get_parent()
	return null if n != null else g


## What is drawn about the cabinet: the server's boxes stand square to the room, so of one that does not, and of the machine
## beside it, there is more in this than stands within it.
func _about() -> PackedInt64Array:
	return RenderingServer.instances_cull_aabb(_cabinet.global_transform * _box, _cabinet.get_world_3d().scenario)


## The instance ids of what is drawn within the cabinet's bounds, itself included; what is hidden is not. A part drawn joined
## is, and the piece it is drawn in is not. A neighbor's parts are none of it: each was asked about in vain, and one that hid
## its own insides set all those beside it asking again.
func _within() -> PackedInt64Array:
	var out := PackedInt64Array()
	var joined := {}
	for id in _join.joined():
		joined[id] = true
		out.append(id)
	var to_me := _cabinet.global_transform.affine_inverse()
	var bounds := _box.grow(OUTSIDE)
	for id in _about():
		var g := instance_from_id(id) as GeometryInstance3D
		if g != null and not joined.has(id) and not g.has_meta(ArcadeJoin.META_PIECE) and not g.has_meta(ScreenLayer.META_HOLE) and bounds.has_point(to_me * _middle(g)):
			out.append(id)
	return out


# ── what is sealed ──────────────────────────────────────────────────────────

## Reads what the caches do not have, a little a frame, then gives it all to a worker. `_working` is this one's until it answers.
func _ask() -> void:
	_job += 1
	var job := _job
	var me := get_instance_id()
	var took := 0
	var ids := _within()
	# What is hidden already is not among them: the server leaves it out.
	for id: int in _hidden:
		if not ids.has(id):
			ids.append(id)
	_reading = true
	for id in ids:
		var g := instance_from_id(id) as MeshInstance3D
		while g != null and g.mesh != null and not g is VerletRope and not _have(g):
			await get_tree().process_frame
			if not is_inside_tree() or _job != job:
				if _reading and _working == me:
					_working = 0
				_reading = false
				return
			g = instance_from_id(id) as MeshInstance3D
	_reading = false
	var t0 := Time.get_ticks_usec()
	var to_me := _cabinet.global_transform.affine_inverse()
	var walls: Array = []
	var parts: Array = []
	for id in ids:
		var g := instance_from_id(id) as GeometryInstance3D
		if g == null or not g.is_visible_in_tree():
			continue
		# The cabinet's own shadow (ShadowMerge) stands within its walls, and falls outside them.
		if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and g.get_parent() == _cabinet.get_parent():
			continue
		var xf := to_me * g.global_transform
		var mi := g as MeshInstance3D
		var shape: Variant = _shapes.get(_shape_key(mi)) if mi != null and mi.mesh != null and not mi is VerletRope else null
		if shape != null and g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and (_cabinet.is_ancestor_of(g) or _cover_of(mi)):
			walls.append({"id": id, "to": xf.affine_inverse(), "box": xf * mi.get_aabb(), "shape": shape})
		if not _of_the_player(g):
			parts.append({"id": id, "xf": xf, "shape": shape, "points": PackedVector3Array() if shape != null else _points_of(g, xf)})
	# The largest first: it stops most of what is asked.
	walls.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["box"] as AABB).get_volume() > (b["box"] as AABB).get_volume())
	var ground := _box
	took = Time.get_ticks_usec() - t0
	BackgroundTask.start(func() -> void:
		var t1 := Time.get_ticks_usec()
		for w: Dictionary in walls:
			ArcadeInsides._work_out(w["shape"])
			w["tree"] = (w["shape"] as Dictionary)["tree"]
		var shut: Array[int] = []
		for p: Dictionary in parts:
			var points: PackedVector3Array = p["points"]
			if p["shape"] != null:
				ArcadeInsides._work_out(p["shape"])
				points = (p["xf"] as Transform3D) * ((p["shape"] as Dictionary)["points"] as PackedVector3Array)
			if not points.is_empty() and ArcadeInsides.sealed(points, walls, int(p["id"]), ground):
				shut.append(int(p["id"]))
		ArcadeInsides._answered.call_deferred(me, job, shut, walls, parts.size(), took, Time.get_ticks_usec() - t1), false, "cabinet insides")


static func _answered(me: int, job: int, shut: Array[int], walls: Array, asked: int, took: int, worked: int) -> void:
	_working = 0
	var it := instance_from_id(me) as ArcadeInsides
	if it == null or it._job != job or not it._enabled or not it.is_inside_tree():
		return
	it._asking = false
	if it._has_moved() or not it.is_shut():
		it._open("it moved")
		return
	it._done = true
	it._walls = walls
	it._count_in = COUNT_SEC
	var to_me := it._cabinet.global_transform.affine_inverse()
	var before := it._hidden.size()
	var strange := PackedStringArray()
	it._show_all()
	for id in it._join.joined():
		if shut.has(id):
			it._join.part()
			break
	for id in shut:
		var g := instance_from_id(id) as GeometryInstance3D
		if g != null and g.is_inside_tree():
			it._hidden[id] = to_me * _middle(g)
			var with := it._moves_with(g)
			if with == g and not g is VerletRope:
				strange.append("%s of %s" % [g.name, g.get_parent().name])
			if with != null:
				var root := with.get_instance_id()
				if not it._loose.has(root):
					it._loose[root] = [to_me * _middle_of(with), [] as Array[int]]
				(it._loose[root][1] as Array).append(id)
			RenderingServer.instance_set_visible(g.get_instance(), false)
	it._near = it._about()
	it._count = it._within().size()
	if it._hidden.size() != before:
		print("[Arcade] %s is shut: %d of %d parts in it are out of sight and not drawn (%.1f ms, %.0f on a worker)" % [
			ScreenLayer.whose(it._cabinet, it._cabinet.name), it._hidden.size(), asked, took / 1000.0, worked / 1000.0])
	# Not of the cabinet's model and in no body: a game's screen was lost to one of these (ScreenLayer's hole).
	var said := ", ".join(strange)
	if said != it._said_strange:
		it._said_strange = said
		if not said.is_empty():
			print("[Arcade] %s: also out of sight, not of its own model: %s" % [ScreenLayer.whose(it._cabinet, it._cabinet.name), said])
	it._join.ask(it._within())


## Which mesh, and which of its surfaces nobody sees through.
static func _shape_key(mi: MeshInstance3D) -> String:
	var key := str(mi.mesh.get_instance_id())
	for s in mi.mesh.get_surface_count():
		key += "1" if _solid(mi, s) else "0"
	return key


static func _solid(mi: MeshInstance3D, s: int) -> bool:
	var mat := mi.get_active_material(s) as BaseMaterial3D
	return mat == null or mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED


## Is this mesh's shape here, or what it is worked out from? Reads a surface or two of it where it is not.
static func _have(mi: MeshInstance3D) -> bool:
	var key := _shape_key(mi)
	if _shapes.has(key) and (_shapes[key]["ref"] as WeakRef).get_ref() == mi.mesh:
		return true
	if _reads_frame != Engine.get_process_frames():
		_reads_frame = Engine.get_process_frames()
		_reads = 0
	for s in mi.mesh.get_surface_count():
		if MeshArraysCache.known(mi.mesh, s).is_empty():
			if _reads >= READS_PER_FRAME:
				return false
			_reads += 1
			MeshArraysCache.read_back(mi.mesh, s)
	for k: String in _shapes.keys():
		if (_shapes[k]["ref"] as WeakRef).get_ref() == null:
			_shapes.erase(k)
	var surfaces: Array = []
	for s in mi.mesh.get_surface_count():
		var arr := MeshArraysCache.surface(mi.mesh, s)
		surfaces.append([arr[1], arr[3], _solid(mi, s)])
	_shapes[key] = {"ref": weakref(mi.mesh), "surfaces": surfaces, "points": PackedVector3Array(), "tree": null}
	return true


## A shape's points and triangles, on the worker.
static func _work_out(shape: Dictionary) -> void:
	var surfaces: Array = shape["surfaces"]
	if surfaces.is_empty():
		return
	var ways := PackedVector3Array()
	for i in POINTS:
		var y := 1.0 - (i + 0.5) * 2.0 / POINTS
		var r := sqrt(1.0 - y * y)
		ways.append(Vector3(cos(i * 2.4) * r, y, sin(i * 2.4) * r))
	var best := PackedFloat32Array()
	best.resize(POINTS)
	best.fill(-INF)
	var points := PackedVector3Array()
	points.resize(POINTS)
	var faces := PackedVector3Array()
	for sf: Array in surfaces:
		var verts: PackedVector3Array = sf[0]
		for v in range(0, verts.size(), maxi(1, int(verts.size() / 800.0))):
			for i in POINTS:
				var d := ways[i].dot(verts[v])
				if d > best[i]:
					best[i] = d
					points[i] = verts[v]
		if sf[2]:
			for i: int in sf[1]:
				faces.append(verts[i])
	# A little in from its skin, so that a wall it lies against is still in front of it.
	var mid := Vector3.ZERO
	for p in points:
		mid += p / POINTS
	for i in POINTS:
		points[i] = points[i].lerp(mid, 0.03)
	shape["points"] = points
	var tree := TriangleMesh.new()
	if not faces.is_empty() and tree.create_from_faces(faces):
		shape["tree"] = tree
	shape["surfaces"] = []


## Is there no way out from any of `points` (the cabinet's frame) that a wall does not stop? `walls`: {id, to, box, tree}; the
## part's own mesh (`id`) stops nothing. The floor stops what goes down through it under the cabinet (`ground`).
static func sealed(points: PackedVector3Array, walls: Array, id: int, ground: AABB) -> bool:
	if _ways.is_empty():
		_make_ways()
	# What stopped the last point's look this way mostly stops this one's: asked first.
	var last := PackedInt32Array()
	last.resize(_ways.size())
	last.fill(-1)
	for at in points:
		for k in _ways.size():
			var way := _ways[k]
			var stopped := last[k] >= 0 and _stops(walls[last[k]], at, way)
			if not stopped:
				for i in walls.size():
					if i != last[k] and int(walls[i]["id"]) != id and _stops(walls[i], at, way):
						stopped = true
						last[k] = i
						break
			if not stopped and way.y < -0.01:
				var down := at + way * (at.y - ground.position.y) / -way.y
				stopped = down.x > ground.position.x and down.x < ground.end.x and down.z > ground.position.z and down.z < ground.end.z
			if not stopped:
				return false
	return true


static func _stops(w: Dictionary, at: Vector3, way: Vector3) -> bool:
	if w["tree"] == null or (w["box"] as AABB).grow(0.001).intersects_ray(at, way) == null:
		return false
	var to: Transform3D = w["to"]
	return not (w["tree"] as TriangleMesh).intersect_ray(to * at, (to.basis * way).normalized()).is_empty()


## The ways looked: spread evenly over the sphere (a golden spiral), none along an axis, where a seam would let it by.
static func _make_ways() -> void:
	var ways := PackedVector3Array()
	for i in 48:
		var y := 1.0 - (i + 0.5) * 2.0 / 48.0
		var r := sqrt(1.0 - y * y)
		var a := i * PI * (3.0 - sqrt(5.0))
		ways.append(Vector3(cos(a) * r, y, sin(a) * r))
	_ways = ways


## Points on a part that is no mesh of a model: a cord's own, else the corners of its box.
func _points_of(g: GeometryInstance3D, xf: Transform3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	if g is VerletRope:
		var to_me := _cabinet.global_transform.affine_inverse()
		for p: Vector3 in g.call("get_points"):
			out.append(to_me * p)
	else:
		for i in 8:
			out.append(xf * g.get_aabb().get_endpoint(i))
	return out


## A panel or door that comes off, standing in its place.
static func _cover_of(n: Node) -> bool:
	var p := n.get_parent()
	while p != null:
		if p is PortCover:
			return not (p as PortCover).is_picked_up() or (p as PortCover).freeze
		p = p.get_parent()
	return false


## A hand, or a thing in one, reaching into the cabinet.
static func _of_the_player(n: Node) -> bool:
	var p := n.get_parent()
	while p != null:
		if p is XROrigin3D or p is Camera3D:
			return true
		p = p.get_parent()
	return false
