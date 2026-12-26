## WiiRemoteJacket — the Wii Remote Jacket (RVL-022, RVL-027) as a primitive: a clear
## silicone sleeve over a Wii Remote.
##
## It works nothing. On (WiiRemoteFittings' JacketSeat) it leaves the face, B and the socket
## open; POWER is pressed through its skin; the battery cover is shut under it, and SYNC,
## with the cover off, is reached only through a hole. It is pulled off by its nose.
##
## Frame: RetroXR-models nintendo/wii/remote-jacket, the modeled remote's own: a GLB goes in
## at this node's origin, unturned.
##
## FOR A MOD (`api.dress(&"WiiRemoteJacket", ...)`, `api.offer_variants("wii_remote_jacket", ...)`):
## hide `Body` and hang the jacket on the root. `for_motion_plus` (from a variant id ending
## "_motionplus") says it is the long one, for a remote with a MotionPlus; set `sync_hole` to
## false for a jacket with no hole there. Both may be set in the hook.
class_name WiiRemoteJacket
extends XRToolsPickable

const GROUP := "wii_remote_jacket"
const LONG_SUFFIX := "_motionplus"

## The first is the thing as it comes, and is saved as no variant.
const VARIANTS := [
	{"id": "clear", "label": "Clear", "color": Color(0.886, 0.906, 0.922)},
	{"id": "clear_motionplus", "label": "Clear, for a MotionPlus", "color": Color(0.8, 0.84, 0.87)},
]

## Its GrabPoint on the game's remote, which is the remote's own: taken in a hand it lies
## where the remote would.
const GRAB_ON_REMOTE := Vector3(0.0, 0.0, 0.012)
## The jacket's frame in the game's remote (WiiRemoteShell.REMOTE_MODEL_AT).
const AT := Vector3(0.0, -0.0157, -0.027947)

const COLOR := Color(0.886, 0.906, 0.922, 0.42)
const WALL := 1.5

## The outline, in millimeters in the GAME REMOTE's frame: [z, half width, foot, top]. The long
## one is 16 longer than the real: the game's MotionPlus stands that much further out.
const SHORT := [[-84.0, 22.0, -13.0, 20.0], [-80.0, 26.5, -15.5, 22.5], [-66.0, 27.0, -16.5, 21.0],
	[-46.0, 26.0, -17.0, 18.5], [-30.0, 22.5, -17.4, 17.2], [-12.0, 20.3, -17.4, 17.0],
	[50.0, 20.3, -17.4, 17.0], [60.0, 22.8, -19.0, 18.2], [72.0, 23.2, -19.0, 19.0], [76.0, 22.0, -18.0, 18.0]]
const LONG := [[-84.0, 22.0, -13.0, 18.0], [-80.0, 26.0, -15.5, 20.0], [-66.0, 26.5, -16.5, 18.5],
	[-46.0, 25.0, -17.0, 17.6], [-30.0, 22.5, -17.4, 17.0], [-12.0, 20.3, -17.4, 17.0],
	[98.0, 20.5, -17.5, 17.0], [110.0, 23.0, -18.6, 18.2], [120.0, 23.2, -18.6, 19.0], [124.0, 22.0, -18.0, 18.0]]
## The openings: [z from, z to, half width, over the top or the foot, middle x].
const OPENINGS := [[-62.0, -21.0, 12.7, 1.0, 0.0], [-11.0, 68.0, 15.5, 1.0, 0.0],
	[-56.0, -30.0, 11.2, -1.0, 0.0], [67.0, 73.0, 6.0, -1.0, 0.0]]
const SYNC_OPENING := [52.5, 59.0, 3.4, -1.0, 6.0]
## The nose is shut but for the IR window.
const NOSE_OPENING := Vector2(8.75, 4.5)

var model_variant: String = "":
	set(value):
		model_variant = value
		for_motion_plus = value.ends_with(LONG_SUFFIX)

## The long jacket, for a remote with a MotionPlus in it.
var for_motion_plus := false:
	set(value):
		for_motion_plus = value
		_build()

## A round hole over SYNC (the later RVL-022).
var sync_hole := true:
	set(value):
		sync_hole = value
		_build()

var _body: MeshInstance3D = null
var _shape: CollisionShape3D = null
var _pointer: CollisionShape3D = null
var _worn := false


func _init() -> void:
	_body = MeshInstance3D.new()
	_body.name = "Body"
	_body.position = -AT
	add_child(_body)
	_shape = CollisionShape3D.new()
	_shape.name = "CollisionShape3D"
	_shape.shape = BoxShape3D.new()
	add_child(_shape)
	var area := StaticBody3D.new()
	area.name = "PointerArea"
	area.collision_layer = 1048576
	area.collision_mask = 0
	add_child(area)
	_pointer = CollisionShape3D.new()
	_pointer.name = "CollisionShape3D"
	_pointer.shape = BoxShape3D.new()
	area.add_child(_pointer)
	_build()


func _ready() -> void:
	super._ready()
	add_to_group("spawned")
	add_to_group(GROUP)
	# Out of the seat, however it was taken.
	grabbed.connect(func(_what: Node3D, by: Node3D) -> void: set_worn(by is XRToolsSnapZone))
	dropped.connect(func(_what: Node3D) -> void: set_worn(false))


## On a remote, only its nose is pointed at: the rest of it is the remote's.
func set_worn(worn: bool) -> void:
	if worn == _worn:
		return
	_worn = worn
	_fit_pointer()


func _build() -> void:
	if _body == null:
		return
	var rows: Array = LONG if for_motion_plus else SHORT
	_body.mesh = _sleeve(rows, sync_hole and not for_motion_plus)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = COLOR
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.35
	_body.set_surface_override_material(0, mat)
	var box := _bounds(rows)
	(_shape.shape as BoxShape3D).size = box.size
	_shape.position = box.get_center() - AT
	_fit_pointer()


func _fit_pointer() -> void:
	var box := _bounds(LONG if for_motion_plus else SHORT)
	if _worn:
		box.size.z = 0.012
	(_pointer.shape as BoxShape3D).size = box.size
	_pointer.position = box.get_center() - AT


static func _bounds(rows: Array) -> AABB:
	var box := AABB(Vector3(-rows[0][1], rows[0][2], rows[0][0]), Vector3.ZERO)
	for row: Array in rows:
		box = box.expand(Vector3(-row[1], row[2], row[0])).expand(Vector3(row[1], row[3], row[0]))
	return AABB(box.position * 0.001, box.size * 0.001)


## The sleeve: a skin of WALL between two rounded outlines, on a grid whose lines run along
## every opening's edges, so an opening is the cells left out and its edge a strip.
static func _sleeve(rows: Array, sync: bool) -> ArrayMesh:
	var holes := OPENINGS.duplicate()
	if sync:
		holes.append(SYNC_OPENING)
	# Lines along: the outline's own, and each opening's two ends.
	var zs := {}
	for row: Array in rows:
		zs[row[0]] = true
	for hole: Array in holes:
		zs[hole[0]] = true
		zs[hole[1]] = true
	var along: Array = zs.keys()
	along.sort()
	# Lines round: across the top and the foot at each opening's sides, then the two sides.
	var xs := {-14.0: true, 14.0: true, 0.0: true}
	for hole: Array in holes:
		xs[float(hole[4]) - float(hole[2])] = true
		xs[float(hole[4]) + float(hole[2])] = true
	var across: Array = xs.keys()
	across.sort()
	# [x on the flat, or the corner's angle; where]: top left to right, right corners and
	# side, foot right to left, left side.
	var ring: Array[Array] = []
	for x: float in across:
		ring.append([&"top", x])
	for a: float in [67.5, 45.0, 22.5, 0.0]:
		ring.append([&"top_right", a])
	for a: float in [0.0, -22.5, -45.0, -67.5]:
		ring.append([&"foot_right", a])
	for i in across.size():
		ring.append([&"foot", across[across.size() - 1 - i]])
	for a: float in [247.5, 225.0, 202.5, 180.0]:
		ring.append([&"foot_left", a])
	for a: float in [180.0, 157.5, 135.0, 112.5]:
		ring.append([&"top_left", a])
	var n := ring.size()
	var outer: Array[PackedVector3Array] = []
	var inner: Array[PackedVector3Array] = []
	for z: float in along:
		var at := _outline(rows, z)
		var o := PackedVector3Array()
		var i := PackedVector3Array()
		for k in n:
			o.append(_on_ring(ring[k], at, z, 0.0))
			i.append(_on_ring(ring[k], at, z, WALL))
		outer.append(o)
		inner.append(i)
	var open := func(r: int, k: int) -> bool:
		if r < 0 or r >= along.size() - 1:
			return true
		var a: Array = ring[k]
		var b: Array = ring[(k + 1) % n]
		var side := 1.0 if a[0] == &"top" and b[0] == &"top" else (-1.0 if a[0] == &"foot" and b[0] == &"foot" else 0.0)
		if side == 0.0:
			return false
		var x := (float(a[1]) + float(b[1])) * 0.5
		var z := (float(along[r]) + float(along[r + 1])) * 0.5
		for hole: Array in holes:
			if hole[3] == side and absf(x - hole[4]) < hole[2] and z > hole[0] and z < hole[1]:
				return true
		return false
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The far skins first: a see-through mesh is drawn in the order it is written.
	for skin in 2:
		for r in along.size() - 1:
			for k in n:
				if open.call(r, k):
					continue
				var j := (k + 1) % n
				if skin == 0:
					_quad(st, inner[r][k], inner[r + 1][k], inner[r + 1][j], inner[r][j])
				else:
					_quad(st, outer[r][k], outer[r][j], outer[r + 1][j], outer[r + 1][k])
					if open.call(r - 1, k):
						_quad(st, outer[r][j], outer[r][k], inner[r][k], inner[r][j])
					if open.call(r + 1, k):
						_quad(st, outer[r + 1][k], outer[r + 1][j], inner[r + 1][j], inner[r + 1][k])
					if open.call(r, (k + n - 1) % n):
						_quad(st, outer[r][k], outer[r + 1][k], inner[r + 1][k], inner[r][k])
					if open.call(r, j):
						_quad(st, outer[r + 1][j], outer[r][j], inner[r][j], inner[r + 1][j])
	_nose(st, outer[0])
	return st.commit()


## The nose's end: from its rim in to the IR window.
static func _nose(st: SurfaceTool, rim: PackedVector3Array) -> void:
	var middle := Vector3.ZERO
	for p: Vector3 in rim:
		middle += p / rim.size()
	middle.y = 0.0
	var hole := func(p: Vector3) -> Vector3:
		var to := p - middle
		var scale := minf(NOSE_OPENING.x * 0.001 / maxf(absf(to.x), 0.00001), NOSE_OPENING.y * 0.001 / maxf(absf(to.y), 0.00001))
		return Vector3(to.x * scale, to.y * scale, middle.z)
	for k in rim.size():
		var j := (k + 1) % rim.size()
		_quad(st, rim[j], rim[k], hole.call(rim[k]), hole.call(rim[j]))


static func _outline(rows: Array, z: float) -> Array:
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		if z <= b[0]:
			var f := inverse_lerp(a[0], b[0], z)
			return [lerpf(a[1], b[1], f), lerpf(a[2], b[2], f), lerpf(a[3], b[3], f)]
	return rows[-1].slice(1)


## A point of the outline [half width, foot, top], `inset` inside it.
static func _on_ring(spot: Array, at: Array, z: float, inset: float) -> Vector3:
	var half: float = at[0] - inset
	var foot: float = at[1] + inset
	var top: float = at[2] - inset
	var where: StringName = spot[0]
	if where == &"top" or where == &"foot":
		return Vector3(spot[1], top if where == &"top" else foot, z) * 0.001
	# The corners are quarter ovals from the flats' ends out to the sides, met halfway up.
	var a := deg_to_rad(spot[1])
	var right := where == &"top_right" or where == &"foot_right"
	var up := where == &"top_right" or where == &"top_left"
	var reach := half - 15.5
	var tall := minf(8.0, (top - foot) * 0.45)
	return Vector3((15.5 if right else -15.5) + cos(a) * reach,
		(top - tall if up else foot + tall) + sin(a) * tall, z) * 0.001


## Four corners, clockwise seen from the front.
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var face := (c - a).cross(b - a)
	if face.length_squared() < 1e-16:
		face = (d - a).cross(c - a)
	st.set_normal(face.normalized())
	for p: Vector3 in [a, b, c, a, c, d]:
		st.add_vertex(p)
