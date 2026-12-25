## PocketedSlab — a flat body with rounded corners and one rectangular pocket in its back: what a phone's
## stand-in is (the N-Gages), where BatteryBay.pocketed_box is a square-cornered one.
##
## One mesh rather than a slab and four corner cylinders, because a cylinder as big as those corners reaches far
## into the slab and would stand in the pocket.
class_name PocketedSlab
extends RefCounted

## Points on each quarter round.
const CORNER_STEPS := 10


## The slab, `size` across (x, thickness y, z) about the origin, its four upright edges rounded at `radius`, with
## a pocket `depth` deep in its back (-Y) over `hole` (x, z). An empty `hole` leaves the back whole.
static func build(size: Vector3, radius: float, hole: Rect2, depth: float, material: Material) -> ArrayMesh:
	var h := size * 0.5
	var ring := outline(Vector2(h.x, h.z), radius)
	var normals := _ring_normals()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_face(st, ring, h.y, Vector3.UP)
	for i in ring.size():
		var j := (i + 1) % ring.size()
		var a := ring[i]
		var b := ring[j]
		if a.is_equal_approx(b):
			continue
		_quad(st, [Vector3(a.x, -h.y, a.y), Vector3(b.x, -h.y, b.y), Vector3(b.x, h.y, b.y), Vector3(a.x, h.y, a.y)],
			[normals[i], normals[j], normals[j], normals[i]])
	if not hole.has_area():
		_face(st, ring, -h.y, Vector3.DOWN)
	else:
		# The back round the hole: the outline cut into four by the hole's sides, each part convex.
		var far := size.x + size.z
		for part: Rect2 in [Rect2(-far, -far, hole.position.x + far, far * 2.0),
				Rect2(hole.end.x, -far, far - hole.end.x, far * 2.0),
				Rect2(hole.position.x, -far, hole.size.x, hole.position.y + far),
				Rect2(hole.position.x, hole.end.y, hole.size.x, far - hole.end.y)]:
			for piece: PackedVector2Array in Geometry2D.intersect_polygons(ring, _corners(part)):
				_face(st, piece, -h.y, Vector3.DOWN)
		var top := -h.y + depth
		var c := _corners(hole)
		_face(st, c, top, Vector3.DOWN)
		var middle := hole.get_center()
		for i in 4:
			var a := c[i]
			var b := c[(i + 1) % 4]
			var into := (middle - (a + b) * 0.5)
			var n := Vector3(signf(into.x), 0, 0) if is_equal_approx(a.x, b.x) else Vector3(0, 0, signf(into.y))
			_quad(st, [Vector3(a.x, -h.y, a.y), Vector3(b.x, -h.y, b.y), Vector3(b.x, top, b.y), Vector3(a.x, top, a.y)],
				[n, n, n, n])
	var mesh := st.commit()
	if material != null:
		mesh.surface_set_material(0, material)
	return mesh


## The rounded rectangle, half sizes `half` (x, z), going round once: CORNER_STEPS + 1 points a corner, the
## straight sides being what joins one corner to the next.
static func outline(half: Vector2, radius: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for quarter in 4:
		var center := Vector2((half.x - radius) * (1.0 if quarter == 0 or quarter == 3 else -1.0),
			(half.y - radius) * (1.0 if quarter < 2 else -1.0))
		for step in CORNER_STEPS + 1:
			out.append(center + _direction(quarter, step) * radius)
	return out


static func _direction(quarter: int, step: int) -> Vector2:
	return Vector2.from_angle((quarter + float(step) / CORNER_STEPS) * PI * 0.5)


static func _ring_normals() -> PackedVector3Array:
	var out := PackedVector3Array()
	for quarter in 4:
		for step in CORNER_STEPS + 1:
			var d := _direction(quarter, step)
			out.append(Vector3(d.x, 0, d.y))
	return out


static func _corners(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


## A flat convex face at height `y`, as a fan.
static func _face(st: SurfaceTool, ring: PackedVector2Array, y: float, normal: Vector3) -> void:
	for i in range(1, ring.size() - 1):
		_triangle(st, [Vector3(ring[0].x, y, ring[0].y), Vector3(ring[i].x, y, ring[i].y),
			Vector3(ring[i + 1].x, y, ring[i + 1].y)], [normal, normal, normal])


static func _quad(st: SurfaceTool, at: Array[Vector3], normals: Array[Vector3]) -> void:
	_triangle(st, [at[0], at[1], at[2]], [normals[0], normals[1], normals[2]])
	_triangle(st, [at[0], at[2], at[3]], [normals[0], normals[2], normals[3]])


## One triangle facing its normals (Godot's front faces wind clockwise as seen from in front).
static func _triangle(st: SurfaceTool, at: Array[Vector3], normals: Array[Vector3]) -> void:
	var order := [0, 1, 2]
	if (at[1] - at[0]).cross(at[2] - at[0]).dot(normals[0] + normals[1] + normals[2]) > 0.0:
		order = [0, 2, 1]
	for i: int in order:
		st.set_normal(normals[i])
		st.set_uv(Vector2(at[i].x, at[i].z))
		st.add_vertex(at[i])
