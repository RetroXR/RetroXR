## What R.O.B. and its pieces are built from: the model's rig (RobGeometry, written
## from RetroXR-models' GLBs) and plain primitive meshes laid on it.
##
## build_rig() makes one Node3D per row of a RobGeometry table, under its parent, at
## the model's own transform: the pivots and anchors keep the model's names, so the
## drive turns the same nodes whichever body is worn. A row that is a MESH in the
## model becomes an empty Node3D of that name holding the stand-in's meshes, in
## PRIMITIVE_GROUP, which is what the xenu.rob mod hides when it puts the model's
## own meshes on the same pivots.
class_name RobPrim
extends RefCounted

## The stand-in's mesh holders: hidden by a mod that dresses the thing.
const PRIMITIVE_GROUP := &"rob_primitive"

## R.O.B. (NES-012) and its pieces, light gray with darker gray (the model's
## colors.json `nes`), and the Family Computer Robot's cream with maroon (`hvc`).
const COLORS := {
	"nes": {"shell": Color8(172, 171, 167), "arms": Color8(138, 136, 138), "band": Color8(111, 109, 112),
		"neck": Color8(146, 145, 143), "light": Color8(201, 199, 193), "dark": Color8(130, 129, 131)},
	"hvc": {"shell": Color8(232, 227, 216), "arms": Color8(122, 34, 48), "band": Color8(92, 30, 42),
		"neck": Color8(232, 227, 216), "light": Color8(234, 224, 186), "dark": Color8(118, 24, 30)},
}
const BLACK := Color8(39, 39, 41)
const VISOR := Color8(20, 20, 22)
const RUBBER := Color8(36, 36, 38)
const CAP_RED := Color8(176, 30, 37)
const CAP_BLUE := Color8(36, 70, 160)
const LED_RED := Color8(170, 18, 22)
## The Stack-Up blocks (the model's block editions).
const BLOCK_COLORS := [Color8(196, 40, 44), Color8(236, 234, 226), Color8(36, 82, 170),
	Color8(238, 196, 40), Color8(44, 146, 72)]
const BLOCK_NAMES := ["red", "white", "blue", "yellow", "green"]

static var _mats: Dictionary = {}


static func color(variant: String, key: String) -> Color:
	var row: Dictionary = COLORS.get(variant, COLORS["nes"])
	return row.get(key, Color.GRAY)


## One shared material per color and roughness: every R.O.B. and piece draws
## from the same few.
static func mat(c: Color, rough: float = 0.5) -> StandardMaterial3D:
	var key := "%s/%.2f" % [c.to_html(), rough]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	_mats[key] = m
	return m


## The rig of `rows` under `root`: {name: Node3D}. Mesh rows become empty holders in
## PRIMITIVE_GROUP; pivots and anchors plain Node3Ds.
static func build_rig(root: Node3D, rows: Array) -> Dictionary:
	var out := {}
	for row: Array in rows:
		var node_name := str(row[0])
		var parent: Node3D = root if str(row[1]).is_empty() else out.get(str(row[1]), root)
		var n := Node3D.new()
		n.name = node_name
		n.transform = row[2] as Transform3D
		parent.add_child(n)
		if (row[3] as AABB).size != Vector3.ZERO:
			n.add_to_group(PRIMITIVE_GROUP)
		out[node_name] = n
	return out


## The mesh row's bounding box, or an empty AABB.
static func aabb_of(rows: Array, node_name: String) -> AABB:
	for row: Array in rows:
		if str(row[0]) == node_name:
			return row[3] as AABB
	return AABB()


## The transform of `node_name` relative to the object's root, from the rows.
static func rest_xform(rows: Array, node_name: String) -> Transform3D:
	var by_name := {}
	for row: Array in rows:
		by_name[str(row[0])] = row
	var xf := Transform3D.IDENTITY
	var at := node_name
	while by_name.has(at):
		var row: Array = by_name[at]
		xf = (row[2] as Transform3D) * xf
		at = str(row[1])
	return xf


static func box(parent: Node3D, node_name: String, size: Vector3, center: Vector3,
		material: Material, basis := Basis.IDENTITY) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = material
	parent.add_child(mi)
	mi.transform = Transform3D(basis, center)
	return mi


## A box filling `aabb` (in the parent's frame), shrunk by `inset` all round.
static func box_aabb(parent: Node3D, node_name: String, aabb: AABB, material: Material,
		inset := 0.0) -> MeshInstance3D:
	var size := (aabb.size - Vector3.ONE * inset * 2.0).max(Vector3.ONE * 0.0005)
	return box(parent, node_name, size, aabb.get_center(), material)


static func cyl(parent: Node3D, node_name: String, r_top: float, r_bottom: float, height: float,
		xform: Transform3D, material: Material, segments := 24) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var m := CylinderMesh.new()
	m.top_radius = r_top
	m.bottom_radius = r_bottom
	m.height = height
	m.radial_segments = segments
	m.rings = 1
	mi.mesh = m
	mi.material_override = material
	parent.add_child(mi)
	mi.transform = xform
	return mi


static func sphere(parent: Node3D, node_name: String, radius: float, at: Vector3,
		material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 16
	m.rings = 8
	mi.mesh = m
	mi.material_override = material
	parent.add_child(mi)
	mi.position = at
	return mi


## A prism standing on the convex outline `plan` (x, z; any winding) from y0 to y1,
## with its top and its bottom.
static func prism(parent: Node3D, node_name: String, plan: PackedVector2Array, y0: float,
		y1: float, material: Material) -> MeshInstance3D:
	var pts := plan
	# Counter-clockwise seen from above (+Y), so the side normals face out.
	var area := 0.0
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		area += a.x * b.y - b.x * a.y
	if area > 0.0:
		pts = PackedVector2Array()
		for i in range(plan.size() - 1, -1, -1):
			pts.append(plan[i])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := pts.size()
	for i in n:
		var a := pts[i]
		var b := pts[(i + 1) % n]
		var normal := Vector3(b.y - a.y, 0.0, -(b.x - a.x)).normalized()
		var q := [Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y)]
		for k: int in [0, 2, 1, 0, 3, 2]:
			st.set_normal(normal)
			st.add_vertex(q[k])
	for i in range(1, n - 1):
		for v: Vector2 in [pts[0], pts[i + 1], pts[i]]:
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(v.x, y1, v.y))
		for v: Vector2 in [pts[0], pts[i], pts[i + 1]]:
			st.set_normal(Vector3.DOWN)
			st.add_vertex(Vector3(v.x, y0, v.y))
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = material
	parent.add_child(mi)
	return mi


## A bar of `width` x `height` lying level in `parent`'s frame from `a` to `b` (x, z)
## at height `y`, its ends square and running `width / 2` past each point.
static func bar(parent: Node3D, node_name: String, a: Vector2, b: Vector2, width: float,
		height: float, y: float, material: Material) -> MeshInstance3D:
	var d := b - a
	var basis := Basis(Vector3.UP, atan2(d.x, d.y))
	var mid := (a + b) * 0.5
	return box(parent, node_name, Vector3(width, height, d.length() + width), Vector3(mid.x, y, mid.y),
		material, basis)


## The collision box for a mesh row, as a direct child of `body` (a CollisionObject3D
## takes only direct children), from the row's rest pose.
static func collision_box(body: CollisionObject3D, node_name: String, aabb: AABB,
		at: Transform3D) -> CollisionShape3D:
	var col := CollisionShape3D.new()
	col.name = node_name
	var shape := BoxShape3D.new()
	shape.size = aabb.size.max(Vector3.ONE * 0.002)
	col.shape = shape
	body.add_child(col)
	col.transform = at * Transform3D(Basis.IDENTITY, aabb.get_center())
	return col
