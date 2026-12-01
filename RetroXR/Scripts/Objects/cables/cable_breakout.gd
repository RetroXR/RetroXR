## The molded block where a lead of one round cable splits into its cords: a component
## lead's five phonos leave one a hand's length from the plugs (2026-12-01).
##
## Shaped after the splitter on a single-jacket five-phono lead (Steren's, sold as
## CableWholesale 10V2-13106): a flat slab with rounded edges, a little wider where the
## cords leave it in a row from its flat end, two stepped round collars where the cable
## enters, and three raised bars across each face. The Xbox 360's is a funnel and the
## Wii's and Sony's could not be found in a photograph; all four wear this one.
##
## Drawn only. The cord is the rope's (trunk_radius: one jacket to the junction, thin
## tails beyond it), and the block rides the junction particle where the rope last DREW
## it, so it runs after the rope has meshed (process_priority) and the two never part
## by a frame. It has no body: the junction particle already stands off surfaces by the
## trunk's collision_radius, which is about half the block's thickness.
##
## Local frame, the one VerletRope.get_breakout_transform gives: origin the junction,
## +Z out along the tails, X across their row, Y through the slab.
extends MeshInstance3D

## Along the cord: where the slab's flat end is, where it starts, and each collar's length.
const FACE_Z := 0.008
const SLAB_Z := -0.011
const COLLAR := 0.006
## The slab is this much narrower where the cable enters than where the cords leave.
const WAIST := 0.84
const CORNER := 0.0028
const CHAMFER := 0.0009
## Slab material either side of the row of cords, and over the cable; the two collars' steps out from it.
const MARGIN := 0.0025
const WALL := 0.0014
const NECK := 0.0009
const SHOULDER := 0.0019
const BAR_HEIGHT := 0.0005
## Points round a section: a multiple of four, the corners' arcs.
const AROUND := 24
## Frames it goes on following a cord that has fallen asleep: the rope draws the last
## tick's interpolation after its solver has stopped.
const SETTLE_FRAMES := 3

var rope: VerletRope
## 0 the rope's start, 1 its end.
var end := 0

var _still := 0

# One mesh per size, shared by every lead of that kind in the room.
static var _meshes := {}


## A block for `cords` cords of `cord_radius` off a cable of `trunk_radius`, in the jacket's color.
func setup(p_rope: VerletRope, p_end: int, cords: int, cord_radius: float, trunk_radius: float,
		color: Color) -> void:
	rope = p_rope
	end = p_end
	top_level = true
	process_priority = 1
	var half_width: float = float(cords) * cord_radius + MARGIN
	var half_thick: float = maxf(trunk_radius, cord_radius) + WALL
	mesh = _mesh_for(half_width, half_thick, trunk_radius)
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.62
	material_override = mat
	set_color(color)


func set_color(color: Color) -> void:
	var mat := material_override as StandardMaterial3D
	if mat != null:
		mat.albedo_color = color


func _process(_delta: float) -> void:
	place()


## Onto the junction as the rope draws it now. `force` after the rope is re-laid.
func place(force: bool = false) -> void:
	if not is_instance_valid(rope):
		return
	if rope.is_sleeping() and not force:
		if _still >= SETTLE_FRAMES:
			return
		_still += 1
	else:
		_still = 0
	var at: Transform3D = rope.get_breakout_transform(end)
	if not at.is_finite():
		return
	global_transform = at


static func _mesh_for(half_width: float, half_thick: float, trunk_radius: float) -> ArrayMesh:
	var key := "%.4f/%.4f/%.4f" % [half_width, half_thick, trunk_radius]
	if not _meshes.has(key):
		_meshes[key] = _build(half_width, half_thick, trunk_radius)
	return _meshes[key]


## Sections along Z as [z, half width, half thickness, corner radius]; a corner radius
## equal to both halves is a circle. Each pair of neighbors is one band with its own
## vertices, so a step between two sections at one Z is a crisp shoulder.
static func _build(half_width: float, half_thick: float, trunk_radius: float) -> ArrayMesh:
	var neck: float = trunk_radius + NECK
	var shoulder: float = trunk_radius + SHOULDER
	var z0: float = SLAB_Z - COLLAR * 2.0
	var z1: float = SLAB_Z - COLLAR
	var waist: float = maxf(half_width * WAIST, half_thick)
	var corner: float = minf(CORNER, half_thick)
	var sections: Array = [
		[z0, neck - CHAMFER, neck - CHAMFER, neck - CHAMFER],
		[z0 + CHAMFER, neck, neck, neck],
		[z1, neck, neck, neck],
		[z1, shoulder, shoulder, shoulder],
		[SLAB_Z, shoulder, shoulder, shoulder],
		[SLAB_Z, waist - CHAMFER, half_thick - CHAMFER, corner],
		[SLAB_Z + CHAMFER, waist, half_thick, corner],
		[FACE_Z - CHAMFER, half_width, half_thick, corner],
		[FACE_Z, half_width - CHAMFER, half_thick - CHAMFER, corner],
	]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in sections.size() - 1:
		_band(st, sections[i], sections[i + 1])
	_cap(st, sections[0], -1.0)
	_cap(st, sections[sections.size() - 1], 1.0)
	# Three bars across each face, on the slab's parallel middle.
	var run: float = FACE_Z - SLAB_Z
	for face: float in [-1.0, 1.0]:
		for k in 3:
			var z: float = SLAB_Z + run * (0.34 + 0.2 * float(k))
			_bar(st, Vector3(0, face * half_thick, z),
					Vector3(waist * 1.1, BAR_HEIGHT, run * 0.09), face)
	return st.commit()


static func _ring(section: Array) -> Array:
	var z: float = section[0]
	var a: float = section[1]
	var b: float = section[2]
	var r: float = minf(section[3], minf(a, b))
	var points: Array = []
	var per: int = AROUND / 4
	for q in 4:
		var centre := Vector2((a - r) * (1.0 if q == 0 or q == 3 else -1.0), (b - r) * (1.0 if q < 2 else -1.0))
		for k in per:
			var ang: float = (float(q) + float(k) / float(per - 1)) * PI * 0.5
			var dir := Vector2(cos(ang), sin(ang))
			points.append([Vector3(centre.x + dir.x * r, centre.y + dir.y * r, z), dir])
	return points


static func _band(st: SurfaceTool, from: Array, to: Array) -> void:
	var a: Array = _ring(from)
	var b: Array = _ring(to)
	var n: int = a.size()
	var normals: Array = []
	for i in n:
		var dir: Vector2 = a[i][1]
		var along: Vector3 = (b[i][0] as Vector3) - (a[i][0] as Vector3)
		var normal := Vector3(-dir.y, dir.x, 0).cross(along)
		normals.append(normal.normalized() if normal.length_squared() > 1e-16 else Vector3(dir.x, dir.y, 0))
	for i in n:
		var j: int = (i + 1) % n
		_tri(st, a[i][0], b[i][0], a[j][0], normals[i], normals[i], normals[j])
		_tri(st, a[j][0], b[i][0], b[j][0], normals[j], normals[i], normals[j])


## One triangle, wound to face the way its normals point (front faces are clockwise).
static func _tri(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, n0: Vector3, n1: Vector3,
		n2: Vector3) -> void:
	var ccw: bool = (p1 - p0).cross(p2 - p0).dot(n0 + n1 + n2) > 0.0
	var points: Array = [p0, p2, p1] if ccw else [p0, p1, p2]
	var normals: Array = [n0, n2, n1] if ccw else [n0, n1, n2]
	for k in 3:
		st.set_normal(normals[k])
		st.add_vertex(points[k])


static func _cap(st: SurfaceTool, section: Array, facing: float) -> void:
	var ring: Array = _ring(section)
	var n: int = ring.size()
	var centre := Vector3(0, 0, section[0])
	var normal := Vector3(0, 0, facing)
	for i in n:
		_tri(st, centre, ring[i][0], ring[(i + 1) % n][0], normal, normal, normal)


## A low box standing `size.y` proud of a face at `at`, `size` its half extents across and along.
static func _bar(st: SurfaceTool, at: Vector3, size: Vector3, face: float) -> void:
	var top: float = at.y + face * size.y
	var quads: Array = [
		[Vector3(0, face, 0), [Vector3(-1, top, -1), Vector3(-1, top, 1), Vector3(1, top, 1), Vector3(1, top, -1)]],
		[Vector3(0, 0, 1), [Vector3(-1, at.y, 1), Vector3(1, at.y, 1), Vector3(1, top, 1), Vector3(-1, top, 1)]],
		[Vector3(0, 0, -1), [Vector3(1, at.y, -1), Vector3(-1, at.y, -1), Vector3(-1, top, -1), Vector3(1, top, -1)]],
		[Vector3(1, 0, 0), [Vector3(1, at.y, 1), Vector3(1, at.y, -1), Vector3(1, top, -1), Vector3(1, top, 1)]],
		[Vector3(-1, 0, 0), [Vector3(-1, at.y, -1), Vector3(-1, at.y, 1), Vector3(-1, top, 1), Vector3(-1, top, -1)]],
	]
	for quad: Array in quads:
		var normal: Vector3 = quad[0]
		var corners: Array = []
		for c: Vector3 in quad[1]:
			corners.append(Vector3(at.x + c.x * size.x, c.y, at.z + c.z * size.z))
		# Wound for whichever way the triangle faces its normal.
		var flip: bool = ((corners[1] - corners[0]) as Vector3).cross(corners[2] - corners[0]).dot(normal) > 0.0
		var order: Array = [0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]
		for k: int in order:
			st.set_normal(normal)
			st.add_vertex(corners[k])
