## StandInSolids -- plain solids for a machine drawn in code: boxes, round posts, slabs of an outline, rings.
##
## One of these is one part. Every solid of one material is one surface, and commit() gives one mesh for
## the part, so a part that moves is a node and the rest is a single draw per material. Sizes are in
## millimeters, in the part's own frame. Connectors are ConnectorShapes': sink() hands it the same surfaces.
##
## Used by the HyperScan's and the Arcadia 2001's stand-ins, their pads and their cards.
class_name StandInSolids
extends RefCounted

const MM := 0.001

static var _materials: Dictionary = {}

## material -> the SurfaceTool of everything in it.
var _tools: Dictionary = {}
var triangles := 0


## The one material of this look, shared by everything that asks for it.
static func paint(color: Color, roughness := 0.5, metallic := 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [color.to_html(), roughness, metallic]
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = roughness
		m.metallic = metallic
		_materials[key] = m
	return _materials[key]


func tool(material: Material) -> SurfaceTool:
	if not _tools.has(material):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[material] = st
	return _tools[material]


## A triangle in millimeters with a normal at each corner, wound to face them.
func tri(material: Material, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:
		var t := b
		b = c
		c = t
		t = nb
		nb = nc
		nc = t
	var st := tool(material)
	for v: Array in [[a, na], [b, nb], [c, nc]]:
		st.set_normal(v[1])
		st.add_vertex((v[0] as Vector3) * MM)
	triangles += 1


func quad(material: Material, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	tri(material, a, b, c, n, n, n)
	tri(material, a, c, d, n, n, n)


## An outline (x, y) of `frame` drawn out from its z = lo to z = hi; `lo_scale` narrows the lo end.
func slab(material: Material, outline: PackedVector2Array, lo: float, hi: float, frame := Transform3D.IDENTITY, lo_scale := Vector2.ONE) -> void:
	var p := ConnectorShapes._ccw(outline.duplicate())
	for i in p.size():
		var a := p[i]
		var b := p[(i + 1) % p.size()]
		var a0 := frame * Vector3(a.x * lo_scale.x, a.y * lo_scale.y, lo)
		var b0 := frame * Vector3(b.x * lo_scale.x, b.y * lo_scale.y, lo)
		var b1 := frame * Vector3(b.x, b.y, hi)
		var a1 := frame * Vector3(a.x, a.y, hi)
		var n := (b1 - a1).cross(a1 - a0).normalized()
		if n.dot(frame.basis * Vector3(b.y - a.y, a.x - b.x, 0.0)) < 0.0:
			n = -n
		quad(material, a0, b0, b1, a1, n)
	var idx := Geometry2D.triangulate_polygon(p)
	for i in range(0, idx.size(), 3):
		for end: Array in [[lo, lo_scale, -1.0], [hi, Vector2.ONE, 1.0]]:
			var s: Vector2 = end[1]
			var n := (frame.basis.z * float(end[2])).normalized()
			tri(material, frame * Vector3(p[idx[i]].x * s.x, p[idx[i]].y * s.y, end[0]), frame * Vector3(p[idx[i + 1]].x * s.x, p[idx[i + 1]].y * s.y, end[0]),
				frame * Vector3(p[idx[i + 2]].x * s.x, p[idx[i + 2]].y * s.y, end[0]), n, n, n)


func box(material: Material, lo: Vector3, hi: Vector3, frame := Transform3D.IDENTITY) -> void:
	slab(material, PackedVector2Array([Vector2(lo.x, lo.y), Vector2(hi.x, lo.y), Vector2(hi.x, hi.y), Vector2(lo.x, hi.y)]), lo.z, hi.z, frame)


## A round post from `at` along `axis`, r0 there and r1 at its far end, shaded round, capped at both.
func post(material: Material, at: Vector3, axis: Vector3, length: float, r0: float, r1 := -1.0, sides := 20) -> void:
	var far := r0 if r1 < 0.0 else r1
	var n := axis.normalized()
	var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := n.cross(u)
	var tip := at + n * length
	var lean := (r0 - far) / maxf(length, 0.001)
	for i in sides:
		var d0 := u * cos(TAU * i / sides) + v * sin(TAU * i / sides)
		var d1 := u * cos(TAU * (i + 1) / sides) + v * sin(TAU * (i + 1) / sides)
		var n0 := (d0 + n * lean).normalized()
		var n1 := (d1 + n * lean).normalized()
		tri(material, at + d0 * r0, at + d1 * r0, tip + d1 * far, n0, n1, n1)
		tri(material, at + d0 * r0, tip + d1 * far, tip + d0 * far, n0, n1, n0)
		tri(material, at, at + d0 * r0, at + d1 * r0, -n, -n, -n)
		tri(material, tip, tip + d0 * far, tip + d1 * far, n, n, n)


## A slab of `outer` with `inner` cut through it: both star-shaped round `middle`, any two outlines.
func ring(material: Material, outer: PackedVector2Array, inner: PackedVector2Array, middle: Vector2, lo: float, hi: float,
		frame := Transform3D.IDENTITY) -> void:
	var turns: Array[float] = []
	for poly: PackedVector2Array in [outer, inner]:
		for q in poly:
			turns.append(fposmod((q - middle).angle(), TAU))
	turns.sort()
	var kept: Array[float] = []
	for t in turns:
		if kept.is_empty() or t - kept[-1] > 0.0005:
			kept.append(t)
	for i in kept.size():
		var o0 := _on_edge(outer, middle, kept[i])
		var o1 := _on_edge(outer, middle, kept[(i + 1) % kept.size()])
		var i0 := _on_edge(inner, middle, kept[i])
		var i1 := _on_edge(inner, middle, kept[(i + 1) % kept.size()])
		for face: Array in [[hi, 1.0], [lo, -1.0]]:
			var z: float = face[0]
			quad(material, frame * Vector3(o0.x, o0.y, z), frame * Vector3(o1.x, o1.y, z), frame * Vector3(i1.x, i1.y, z),
				frame * Vector3(i0.x, i0.y, z), frame.basis.z * float(face[1]))
		for wall: Array in [[o0, o1, 1.0], [i0, i1, -1.0]]:
			var a: Vector2 = wall[0]
			var b: Vector2 = wall[1]
			var d := Vector2(b.y - a.y, a.x - b.x).normalized() * float(wall[2])
			quad(material, frame * Vector3(a.x, a.y, lo), frame * Vector3(b.x, b.y, lo), frame * Vector3(b.x, b.y, hi),
				frame * Vector3(a.x, a.y, hi), frame.basis * Vector3(d.x, d.y, 0.0))


static func _on_edge(poly: PackedVector2Array, middle: Vector2, turn: float) -> Vector2:
	var far := middle + Vector2.from_angle(turn) * 2000.0
	var best := middle
	for i in poly.size():
		var hit: Variant = Geometry2D.segment_intersects_segment(middle, far, poly[i], poly[(i + 1) % poly.size()])
		if hit is Vector2 and middle.distance_squared_to(hit) > middle.distance_squared_to(best):
			best = hit
	if best != middle:
		return best
	# A ray through a corner can miss both its edges by a rounding: that corner.
	for q in poly:
		if absf(angle_difference((q - middle).angle(), turn)) < 0.001:
			return q
	return best


## ConnectorShapes' way in: a surface of this part for each role of `roles` (role -> material), `frame` in
## meters from the connector's frame.
func sink(roles: Dictionary, frame: Transform3D) -> ConnectorShapes.Sink:
	var sts := {}
	for role: String in roles:
		sts[role] = tool(roles[role])
	return ConnectorShapes.Sink.new(sts, frame)


## The part: a mesh named `part` under `parent` at `at` (mm).
func commit(parent: Node3D, part: String, at := Vector3.ZERO) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	for material: Material in _tools:
		(_tools[material] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	var mi := MeshInstance3D.new()
	mi.name = part
	mi.mesh = mesh
	parent.add_child(mi)
	mi.position = at * MM
	return mi


## An empty named `part` at `at` (mm): a pivot or a marker.
static func empty(parent: Node3D, part: String, at: Vector3, basis := Basis.IDENTITY) -> Node3D:
	var n := Node3D.new()
	n.name = part
	parent.add_child(n)
	n.transform = Transform3D(basis, at * MM)
	return n


## A line of plain print, `height` mm tall, lying on the face `basis` looks out of.
static func words(parent: Node3D, text: String, at: Vector3, height: float, ink: Color, basis := Basis(Vector3.RIGHT, -PI * 0.5)) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 48
	l.pixel_size = height * MM / 36.0
	l.outline_size = 0
	l.modulate = ink
	l.shaded = true
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.visibility_range_end = 2.5
	parent.add_child(l)
	l.transform = Transform3D(basis, at * MM)
	return l


# ── the 6-pin mini-DIN (RetroXR-models common/minidin.py: a PS/2 plug's own pins and key) ──────────

const MINI_DIN_6: Array[Vector2] = [Vector2(1.0, -2.0), Vector2(-1.0, -2.0), Vector2(2.5, 0.0), Vector2(-2.5, 0.0), Vector2(2.0, 2.0), Vector2(-2.0, 2.0)]


## The socket, its mouth at z 0 looking along +Z, its key up. `r` is the bore's.
static func mini_din_socket(s: ConnectorShapes.Sink, r := 4.7, depth := 6.0) -> void:
	ConnectorShapes.walls(s, "metal", ConnectorShapes.circle(r, 16), -depth, 0.0, true)
	ConnectorShapes.face(s, "cavity", ConnectorShapes.circle(r, 16), -depth)
	ConnectorShapes.slab(s, "core", ConnectorShapes.circle(3.85, 12), -depth, -1.2)
	for at in MINI_DIN_6:
		ConnectorShapes.dot(s, "cavity", Vector2(-at.x, at.y), 0.45, -1.15, 6)
	ConnectorShapes.face(s, "cavity", ConnectorShapes.rrect(1.5, 2.4, 0.0, 0, Vector2(0.0, 1.2)), -1.15)


## The plug's connector: the skirt from the body's face (z 0) to 6.3, its pins and key inside.
static func mini_din_plug(s: ConnectorShapes.Sink) -> void:
	var skirt := ConnectorShapes.circle(4.5, 16)
	var bore := ConnectorShapes.circle(4.2, 16)
	ConnectorShapes.walls(s, "metal", skirt, -0.5, 6.3)
	ConnectorShapes.band(s, "metal", skirt, bore, 6.3)
	ConnectorShapes.walls(s, "metal", bore, 1.0, 6.3, true)
	ConnectorShapes.face(s, "core", bore, 1.0)
	for at in MINI_DIN_6:
		ConnectorShapes.post(s, "metal", at, 0.3, 1.0, 5.2)
	ConnectorShapes.box(s, "core", Vector3(-0.7, 0.0, 1.0), Vector3(0.7, 2.4, 5.6), ["-z"])
