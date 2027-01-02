## UnitBody -- the built body of an expansion unit that no mod dresses.
##
## A unit whose row names a `body` (ExpansionCatalog) wears this instead of the plain
## gray box: boxes, tubes and a rounded case built at the real unit's sizes, with its
## colors, keys, door and lamps where the real one has them. It is built as a shell is
## laid out (RetroExpansion._build_shell): a Node3D named "Shell" whose empties carry
## the names the unit reads (DiskAnchor, LeverPivot, ActivityLED, LidPivot, ...), so
## the unit's slot, door, lid, cord and lamp work on it as they do on a mod's model,
## and a mod's shell replaces it (the unit builds a body only when no shell loaded).
##
## The geometry is written in the frame of the matching RetroXR-models item's GLB
## (millimeters, Y up from the table, +Z the front), so a figure read off the model's
## params.py goes in as it is; the root is moved down by `offset_mm` to centre it on
## the unit's box. Each kind is built once and its meshes shared by every unit of it.
class_name UnitBody
extends RefCounted

const MM := 0.001

## What a part is painted with. Every opaque part of one finish is one surface, its
## colors per vertex: a body is a handful of draws however many parts it has.
const SOLID := "solid"
const GLOSS := "gloss"
const METAL := "metal"
const GLASS := "glass"
## Unlit black: the inside of a slot, a well, a pocket.
const CAVITY := "cavity"

## kind -> {"offset": Vector3 (mm), "nodes": [[name, parent name, Transform3D (m), Mesh or null], ...]}.
static var _specs: Dictionary = {}
## On a built body's root: the kind that built it (a mod's shell has none).
const META_KIND := "unit_body"
static var _mats: Dictionary = {}

## The nodes of the body being built, in the order they are made.
var _nodes: Array = []
## Where the root sits in the unit, mm (the GLB origin below the box's middle).
var offset_mm := Vector3.ZERO
## Points are given in the GLB frame; `_at` is subtracted (the pivot a part hangs
## from) and `_xf` then applied (a part drawn turned about its pivot).
var _at := Vector3.ZERO
var _xf := Transform3D.IDENTITY
## finish key -> [SurfaceTool, Material]
var _parts: Dictionary = {}


## Whether `kind` is a body this file builds.
static func has_kind(kind: String) -> bool:
	return kind in ["c1530", "c1530_vic20", "c1541", "c1541_vic20", "c1571", "c1581",
		"amiga_1010", "amiga_a501", "amiga_a520", "amiga_vga_adapter", "amiga1000_keyboard", "pc98_keyboard", "disk_ii",
		"zx81_ram_pack", "zx_interface2", "cassette_recorder", "atari_1050", "atari_1010", "atari_sf354",
		"sony_hbd50_interface", "sony_hbd50", "sony_sdc500", "amstrad_ddi1_interface", "amstrad_ddi1",
		"uzenet_module", "nds_rumble_pak", "nds_memory_expansion_pak",
		"supervision_bend", "supervision_flat", "supervision_tvlink", "supervision_tvlink_adaptor", "mega_duck", "gamecom", "cdi_dvc", "x68000_keyboard", "fmtowns_keyboard"]


static func _builder(kind: String) -> UnitBody:
	match kind:
		"c1530":
			return DatasetteBody.new(false)
		"c1530_vic20":
			return DatasetteBody.new(true)
		"c1541":
			return DiskDriveBody.new(false)
		"c1541_vic20":
			return DiskDriveBody.new(true)
		"c1571":
			return Disk1571Body.new()
		"c1581":
			return Disk1581Body.new()
		"amiga_1010":
			return Amiga1010Body.new()
		"amiga_a501":
			return AmigaA501Body.new()
		"amiga_a520":
			return AmigaA520Body.new()
		"amiga_vga_adapter":
			return AmigaVgaAdapterBody.new()
		"amiga1000_keyboard":
			return Amiga1000KeyboardBody.new()
		"pc98_keyboard":
			return Pc98KeyboardBody.new()
		"fmtowns_keyboard":
			return FmTownsKeyboardBody.new()
		"disk_ii":
			return DiskIIBody.new()
		"zx81_ram_pack":
			return Zx81RamPackBody.new()
		"zx_interface2":
			return ZxInterface2Body.new()
		"cassette_recorder":
			return CassetteRecorderBody.new()
		"atari_1050":
			return Atari1050Body.new()
		"atari_1010":
			return Atari1010Body.new()
		"atari_sf354":
			return AtariSf354Body.new()
		"sony_hbd50_interface":
			return SonyHbd50InterfaceBody.new()
		"sony_hbd50":
			return SonyHbd50Body.new()
		"sony_sdc500":
			return SonySdc500Body.new()
		"amstrad_ddi1_interface":
			return AmstradDdi1InterfaceBody.new()
		"amstrad_ddi1":
			return AmstradDdi1Body.new()
		"uzenet_module":
			return UzeboxBody.new(kind)
		"nds_rumble_pak", "nds_memory_expansion_pak":
			return NdsPakBody.new(kind == "nds_rumble_pak")
		"supervision_bend":
			return SupervisionShellBody.new(false)
		"supervision_flat":
			return SupervisionShellBody.new(true)
		"supervision_tvlink":
			return SupervisionTvLinkBody.new()
		"supervision_tvlink_adaptor":
			return SupervisionTvLinkAdaptorBody.new()
		"mega_duck":
			return MegaDuckShellBody.new()
		"gamecom":
			return GamecomShellBody.new()
		"cdi_dvc":
			return CdiBody.new("cdi_dvc")
		"x68000_keyboard":
			return X68000KeyboardBody.new()
	return null


## A new body of `kind`: a Node3D named "Shell" holding its meshes and empties, placed
## for a unit whose box is centred on its origin. Null for a kind not built here.
static func instantiate(kind: String) -> Node3D:
	if not _specs.has(kind):
		var b := _builder(kind)
		if b == null:
			return null
		b._build()
		_specs[kind] = {"offset": b.offset_mm, "nodes": b._nodes}
	var spec: Dictionary = _specs[kind]
	var root := Node3D.new()
	root.name = "Shell"
	# Which kind built it: what is put on a built body only (UnitKeyboard's legends) asks.
	root.set_meta(META_KIND, kind)
	root.position = (spec["offset"] as Vector3) * MM
	var by_name := {"": root}
	for row: Array in spec["nodes"]:
		var n: Node3D
		if row[3] != null:
			var mi := MeshInstance3D.new()
			mi.mesh = row[3]
			n = mi
		else:
			n = Node3D.new()
		n.name = str(row[0])
		n.transform = row[2]
		(by_name[str(row[1])] as Node).add_child(n)
		by_name[str(row[0])] = n
	return root


## The triangles of every mesh of a kind (for tests and the report).
static func triangle_count(kind: String) -> int:
	if instantiate(kind) == null:
		return 0
	var tris := 0
	for row: Array in (_specs[kind] as Dictionary)["nodes"]:
		var mesh := row[3] as ArrayMesh
		if mesh == null:
			continue
		for i in mesh.get_surface_count():
			tris += (mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return tris


## Overridden by each kind.
func _build() -> void:
	pass


# ── nodes ─────────────────────────────────────────────────────────────────────


## An empty or a mesh at `at_mm` (GLB frame) under `parent` ("" the root), turned by
## `rot`. Its mesh is whatever has been drawn since the last node with one (`with_mesh`).
func node(node_name: String, parent: String, at_mm: Vector3, rot := Quaternion.IDENTITY,
		with_mesh := false) -> void:
	var parent_at := Vector3.ZERO
	for row: Array in _nodes:
		if str(row[0]) == parent:
			parent_at = row[4]
	var mesh: ArrayMesh = _flush() if with_mesh else null
	_nodes.append([node_name, parent, Transform3D(Basis(rot), (at_mm - parent_at) * MM), mesh, at_mm])


## Everything drawn so far, as one mesh with a surface per finish.
func _flush() -> ArrayMesh:
	if _parts.is_empty():
		return null
	var mesh := ArrayMesh.new()
	for key: String in _parts:
		var row: Array = _parts[key]
		(row[0] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, row[1])
	_parts.clear()
	return mesh


static func _finish(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.6
	match key:
		GLOSS:
			m.roughness = 0.35
		METAL:
			m.metallic = 0.4
			m.roughness = 0.5
		GLASS:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.05
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		CAVITY:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mats[key] = m
	return m


## A lamp's own material (not per vertex: the unit lights it by its emission).
static func lamp(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.15
	return m


## The builder a part of `paint` ([finish, color], or [Material, color] for a lamp) goes in.
func _st(paint: Array) -> SurfaceTool:
	var key: String = paint[0] if paint[0] is String else "lamp%d" % (paint[0] as Object).get_instance_id()
	if not _parts.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_parts[key] = [st, _finish(key) if paint[0] is String else paint[0]]
	return (_parts[key] as Array)[0]


# ── drawing (millimeters, GLB frame) ──────────────────────────────────────────


func _p(v: Vector3) -> Vector3:
	return _xf * ((v - _at) * MM)


## How far a drive's serial DIN stands out of its back face, and how deep its insert sits
## in its mouth: the collar stands proud so its insides show in a case with no hole cut.
const SERIAL_DIN_PROUD := 1.4
const SERIAL_DIN_DEPTH := 1.1


## A 6-pin serial-bus DIN socket (ConnectorShapes.din_socket, common/din.py's 240-degree
## layout with the middle pin) on a back face at `z_face` (GLB mm, facing -Z), its middle at
## `x`, `y`: the collar SERIAL_DIN_PROUD out, its mouth there (where the drive's
## SerialNAnchor stands, so the plug stops on it), key up. One draw per finish, shared with
## the body's.
func serial_din(x: float, y: float, z_face: float) -> Vector3:
	var mouth := Vector3(x, y, z_face - SERIAL_DIN_PROUD)
	round_din(mouth, "240-6", SERIAL_DIN_PROUD, SERIAL_DIN_DEPTH)
	return mouth


## A round DIN socket of `layout` (ConnectorShapes) on a back face, its mouth at `mouth`
## `proud` out of the face, its insert `depth` in, key up.
func round_din(mouth: Vector3, layout: String, proud: float, depth: float) -> void:
	ConnectorShapes.din_socket(_back_sink(mouth), layout, proud, depth)


## Atari's 13-pin SIO receptacle (ConnectorShapes.sio_socket) on a back wall at `z_wall`, its
## mouth at `mouth`, its row of six up.
func sio_socket(mouth: Vector3, z_wall: float) -> void:
	var out := absf(mouth.z - z_wall)
	ConnectorShapes.sio_socket(_back_sink(mouth), out, out - 0.02, Vector2(32.8, 16.0))


## Where a ConnectorShapes socket on the back draws: its face along -Z, its mouth at `mouth`.
func _back_sink(mouth: Vector3) -> ConnectorShapes.Sink:
	var paint := {"metal": [METAL, Color8(168, 168, 162)], "core": [SOLID, Color8(22, 22, 22)],
		"cavity": [CAVITY, Color8(6, 6, 6)]}
	var tools := {}
	var colors := {}
	for role: String in paint:
		tools[role] = _st(paint[role])
		colors[role] = (paint[role] as Array)[1]
	return ConnectorShapes.Sink.new(tools, _xf * Transform3D(Basis(Vector3.UP, PI), (mouth - _at) * MM), colors)


## A cross-section (x, y) drawn out along Z, its two ends capped.
func extrude(paint: Array, section: PackedVector2Array, z0: float, z1: float) -> void:
	var way := -1.0 if Geometry2D.is_polygon_clockwise(section) else 1.0
	for i in section.size():
		var a := section[i]
		var b := section[(i + 1) % section.size()]
		if a.distance_to(b) < 1e-4:
			continue
		var n := Vector3(b.y - a.y, a.x - b.x, 0.0).normalized() * way
		quad(paint, Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(b.x, b.y, z1), Vector3(a.x, a.y, z1), n)
	var idx := Geometry2D.triangulate_polygon(section)
	for t in range(0, idx.size(), 3):
		var p: Array[Vector2] = [section[idx[t]], section[idx[t + 1]], section[idx[t + 2]]]
		for z: float in [z0, z1]:
			var n := Vector3.FORWARD if z == z0 else Vector3.BACK
			tri(paint, Vector3(p[0].x, p[0].y, z), Vector3(p[1].x, p[1].y, z), Vector3(p[2].x, p[2].y, z), n, n, n, n)


## A cross-section less a notch open at its top or its foot (x0..x1, y0..y1).
static func notched(section: PackedVector2Array, x0: float, x1: float, y0: float, y1: float) -> PackedVector2Array:
	var out := Geometry2D.clip_polygons(section, PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)]))
	return out[0] if out.size() == 1 else section


## One triangle, its corners' normals given; wound to face `facing`.
func tri(paint: Array, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3,
		facing: Vector3) -> void:
	if (b - a).cross(c - a).dot(facing) > 0.0:
		var t := b
		b = c
		c = t
		var tn := nb
		nb = nc
		nc = tn
	var st := _st(paint)
	var col: Color = paint[1]
	for pair: Array in [[a, na], [b, nb], [c, nc]]:
		st.set_color(col)
		st.set_normal((_xf.basis * (pair[1] as Vector3)).normalized())
		st.add_vertex(_p(pair[0]))


func quad(paint: Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	tri(paint, a, b, c, n, n, n, n)
	tri(paint, a, c, d, n, n, n, n)


## An axis-aligned box, `skip` naming faces not drawn ("-x", "+y", ...).
func box(paint: Array, lo: Vector3, hi: Vector3, skip: Array = []) -> void:
	var p := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z)
	if not skip.has("+x"):
		quad(paint, p.call(hi.x, lo.y, lo.z), p.call(hi.x, hi.y, lo.z), p.call(hi.x, hi.y, hi.z), p.call(hi.x, lo.y, hi.z), Vector3.RIGHT)
	if not skip.has("-x"):
		quad(paint, p.call(lo.x, lo.y, lo.z), p.call(lo.x, hi.y, lo.z), p.call(lo.x, hi.y, hi.z), p.call(lo.x, lo.y, hi.z), Vector3.LEFT)
	if not skip.has("+y"):
		quad(paint, p.call(lo.x, hi.y, lo.z), p.call(hi.x, hi.y, lo.z), p.call(hi.x, hi.y, hi.z), p.call(lo.x, hi.y, hi.z), Vector3.UP)
	if not skip.has("-y"):
		quad(paint, p.call(lo.x, lo.y, lo.z), p.call(hi.x, lo.y, lo.z), p.call(hi.x, lo.y, hi.z), p.call(lo.x, lo.y, hi.z), Vector3.DOWN)
	if not skip.has("+z"):
		quad(paint, p.call(lo.x, lo.y, hi.z), p.call(hi.x, lo.y, hi.z), p.call(hi.x, hi.y, hi.z), p.call(lo.x, hi.y, hi.z), Vector3.BACK)
	if not skip.has("-z"):
		quad(paint, p.call(lo.x, lo.y, lo.z), p.call(hi.x, lo.y, lo.z), p.call(hi.x, hi.y, lo.z), p.call(lo.x, hi.y, lo.z), Vector3.FORWARD)


## A flat rectangle on a front (+Z) face at depth `z`, facing out of it.
func face(paint: Array, x0: float, x1: float, y0: float, y1: float, z: float, n := Vector3.BACK) -> void:
	quad(paint, Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, y1, z), Vector3(x0, y1, z), n)


## A flat rectangle on a top (+Y) face at height `y`.
func top(paint: Array, x0: float, x1: float, z0: float, z1: float, y: float, n := Vector3.UP) -> void:
	quad(paint, Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), n)


## A round post along `axis` (a unit axis) from `at`, `length` long, its far end capped.
func tube(paint: Array, at: Vector3, axis: Vector3, r: float, length: float, segs := 12) -> void:
	var u := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := axis.cross(u).normalized()
	var tip := at + axis * length
	for i in segs:
		var a0 := TAU * float(i) / segs
		var a1 := TAU * float(i + 1) / segs
		var d0 := u * cos(a0) + v * sin(a0)
		var d1 := u * cos(a1) + v * sin(a1)
		var mid := (d0 + d1).normalized()
		tri(paint, at + d0 * r, tip + d0 * r, tip + d1 * r, d0, d0, d1, mid)
		tri(paint, at + d0 * r, tip + d1 * r, at + d1 * r, d0, d1, d1, mid)
		tri(paint, tip, tip + d0 * r, tip + d1 * r, axis, axis, axis, axis)


## A rounded rectangle in the x-z plane: corner radii [(-x,-z), (+x,-z), (+x,+z), (-x,+z)],
## and `front` x values (largest first) splitting its +Z edge.
static func rrect(x0: float, x1: float, z0: float, z1: float, r: Array, segs := 4,
		front: Array = []) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var arc := func(c: Vector2, rad: float, a0: float) -> void:
		if rad <= 0.0:
			pts.append(c)
			return
		for i in segs + 1:
			var a := a0 + PI * 0.5 * float(i) / segs
			pts.append(c + Vector2(cos(a), sin(a)) * rad)
	arc.call(Vector2(x0 + r[0], z0 + r[0]), float(r[0]), PI)
	arc.call(Vector2(x1 - r[1], z0 + r[1]), float(r[1]), PI * 1.5)
	arc.call(Vector2(x1 - r[2], z1 - r[2]), float(r[2]), 0.0)
	for x: float in front:
		pts.append(Vector2(x, z1))
	arc.call(Vector2(x0 + r[3], z1 - r[3]), float(r[3]), PI * 0.5)
	return pts


## A case: `plan` (x, z) drawn up through `rings` (Vector2(y, inset)), each ring the plan
## pushed in by its inset, so a few rings at the top roll its edges over. Its walls'
## normals are smoothed round the corners and over the roll. `skip.call(mid, y0, y1)`
## leaves out a band of wall (an opening in the front); `cuts` are polygons cut out of
## the top (a well under a lid).
func loft(paint: Array, plan: PackedVector2Array, rings: Array, skip := Callable(),
		bottom := true, cap := true, cuts: Array = []) -> void:
	var n := plan.size()
	var area := 0.0
	for i in n:
		var a := plan[i]
		var b := plan[(i + 1) % n]
		area += a.x * b.y - b.x * a.y
	var outs: Array[Vector2] = []
	for i in n:
		var d := plan[(i + 1) % n] - plan[i]
		outs.append(Vector2(d.y, -d.x).normalized() * (1.0 if area > 0.0 else -1.0))
	var ring_pts: Array = []
	for ring: Vector2 in rings:
		var pts := PackedVector3Array()
		for i in n:
			var o0 := outs[(i - 1 + n) % n]
			var o1 := outs[i]
			var c0 := o0.dot(plan[i]) - ring.y
			var c1 := o1.dot(plan[i]) - ring.y
			var det := o0.x * o1.y - o0.y * o1.x
			var q := plan[i] - o0 * ring.y
			if absf(det) > 1e-3:
				q = Vector2((c0 * o1.y - o0.y * c1) / det, (o0.x * c1 - c0 * o1.x) / det)
			pts.append(Vector3(q.x, ring.x, q.y))
		ring_pts.append(pts)
	var k_last := ring_pts.size() - 1
	var normals: Array = []
	for k in ring_pts.size():
		var nk := PackedVector3Array()
		var ra: PackedVector3Array = ring_pts[maxi(k - 1, 0)]
		var rb: PackedVector3Array = ring_pts[mini(k + 1, k_last)]
		var rk: PackedVector3Array = ring_pts[k]
		for i in n:
			var o := outs[(i - 1 + n) % n] + outs[i]
			var h := Vector3(o.x, 0.0, o.y).normalized()
			var t := rb[i] - ra[i]
			var along := rk[(i + 1) % n] - rk[(i - 1 + n) % n]
			var nn := t.cross(along).normalized()
			if nn.dot(h) < 0.0:
				nn = -nn
			nk.append(nn if nn.length() > 0.5 else h)
		normals.append(nk)
	for k in k_last:
		var r0: PackedVector3Array = ring_pts[k]
		var r1: PackedVector3Array = ring_pts[k + 1]
		var n0: PackedVector3Array = normals[k]
		var n1: PackedVector3Array = normals[k + 1]
		for i in n:
			var j := (i + 1) % n
			if skip.is_valid() and skip.call((plan[i] + plan[j]) * 0.5, r0[i].y, r1[i].y):
				continue
			var facing := Vector3(outs[i].x, 0.0, outs[i].y)
			tri(paint, r0[i], r0[j], r1[j], n0[i], n0[j], n1[j], facing)
			tri(paint, r0[i], r1[j], r1[i], n0[i], n1[j], n1[i], facing)
	if bottom:
		_cap(paint, ring_pts[0], [], Vector3.DOWN)
	if cap:
		_cap(paint, ring_pts[k_last], cuts, Vector3.UP)


## A flat cap over a ring, less `cuts`. Each cut is taken out of the halves either side
## of a line through its middle, so no piece is left with a hole in it.
func _cap(paint: Array, ring: PackedVector3Array, cuts: Array, n: Vector3) -> void:
	var y := ring[0].y
	var flat := PackedVector2Array()
	for p in ring:
		var q := Vector2(p.x, p.z)
		if flat.is_empty() or flat[flat.size() - 1].distance_to(q) > 0.01:
			flat.append(q)
	if flat[0].distance_to(flat[flat.size() - 1]) <= 0.01:
		flat.remove_at(flat.size() - 1)
	var pieces: Array = [flat]
	for cut: PackedVector2Array in cuts:
		var cx := 0.0
		for q in cut:
			cx += q.x / cut.size()
		var next: Array = []
		for piece: PackedVector2Array in pieces:
			for half: PackedVector2Array in [
					PackedVector2Array([Vector2(-1e4, -1e4), Vector2(cx, -1e4), Vector2(cx, 1e4), Vector2(-1e4, 1e4)]),
					PackedVector2Array([Vector2(cx, -1e4), Vector2(1e4, -1e4), Vector2(1e4, 1e4), Vector2(cx, 1e4)])]:
				for side: PackedVector2Array in Geometry2D.intersect_polygons(piece, half):
					next.append_array(Geometry2D.clip_polygons(side, cut))
		pieces = next
	for piece: PackedVector2Array in pieces:
		var idx := Geometry2D.triangulate_polygon(piece)
		for t in range(0, idx.size(), 3):
			var a := piece[idx[t]]
			var b := piece[idx[t + 1]]
			var c := piece[idx[t + 2]]
			tri(paint, Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), Vector3(c.x, y, c.y), n, n, n, n)


## A rectangle in the x-z plane, as a cut.
static func rect(x0: float, x1: float, z0: float, z1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)])
