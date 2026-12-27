## Bakes the IEC appliance connectors (C7, C8, C14, C18) and the travel adapters. The C13 and C17
## plugs are models (extract_mains_plugs.gd).
## Connector mating planes are z=0; plugs point +Z into sockets and cords leave -Z.
##
## The wall plugs are models now (RetroXR-models' generic/mains-plug), baked into
## Scenes/Objects/cables/<plug>.res by extract_mains_plugs.gd, not here.
##
## Each connector is ONE surface on the shared connector material
## (Shaders/connector.gdshader): the moulding goes in first after set_color() with
## the matte class, the contacts after it with theirs, and the vertex index where
## the moulding ends is what lets _check_outward still test the two parts apart.
extends SceneTree

const PlugMats := preload("res://DevTools/gen/plug_materials.gd")
const DIR := "res://Scenes/Objects/cables/"
const Specs := preload("res://DevTools/gen/mains_specs.gd")

func _init() -> void:
	# `-- --adapters` bakes the travel adapters alone, leaving the plugs be.
	var adapters_only := OS.get_cmdline_user_args().has("--adapters")
	# `-- --c14` bakes the C14 and C18 inlets alone.
	if OS.get_cmdline_user_args().has("--c14"):
		_bake_c14()
		_bake_c14(false)
		quit()
		return
	for id: String in _adapter_plugs():
		_bake_adapter(id)
	if adapters_only:
		quit()
		return
	_bake_c14()
	_bake_c14(false)
	_bake_c7(false)
	_bake_c7(true)
	_bake_c8(false)
	_bake_c8(true)
	quit()

## SCHURTER 4810 gives the straight C7 moulding as 19.6 x 12 mm. The mating
## contour below follows the usual 16-ish x 8-ish figure-eight profile with
## 8.0 mm contact spacing; C7P replaces the neutral lobe with the square key
## shown on Quail WS-027A-2's dimensioned drawing.
func _bake_c7(polarized: bool) -> void:
	var plastic := _begin(PlugMats.matte_vertex(Color(0.045,0.045,0.050)))
	var face0 := _c7_ring(0.000,polarized,1.0)
	var face1 := _c7_ring(-0.003,polarized,1.10)
	# _round_ring begins on the upper-right side; the figure-eight begins at its
	# top waist. Rotate each rear ring six vertices so corresponding points stay
	# on the same side of the moulding instead of twisting the loft.
	var body_back := _rotate_ring(_round_ring(-0.032,0.0105,0.0063,0.0035),6)
	_loft(plastic,face0,face1,200)
	_loft(plastic,face1,body_back,201)
	var boot := [
		body_back,
		_rotate_ring(_round_ring(-0.036,0.0082,0.0052,0.0030),6),
		_rotate_ring(_round_ring(-0.039,0.0088,0.0056,0.0032),6),
		_rotate_ring(_round_ring(-0.043,0.0055,0.0035,0.0025),6),
		_rotate_ring(_round_ring(-0.046,0.0060,0.0038,0.0027),6),
		_rotate_ring(_round_ring(-0.050,0.0036,0.0018,0.0018),6),
	]
	_loft_chain(plastic,boot,202); _cap(plastic,boot[-1],Vector3(0,0,-0.050),false)
	_cap(plastic,face0,Vector3.ZERO,true)
	# Two recessed female contacts, 8.0 mm on centre.
	var dark := _part(plastic,PlugMats.matte_vertex(Color(0.006,0.006,0.008)))
	for x in [-0.004,0.004]:
		_cylinder(plastic,Vector3(x,0,0.0006),0.00145,0.0012,16)
	var suffix := "_polarized" if polarized else ""
	_save(DIR + "iec_c7%s_plug.res" % suffix,plastic,dark)

## Matching panel-mount C8 and C8P inlets. The mating shroud projects from the
## z=0 seating plane and keeps both pins inside it, like the existing C14 asset.
func _bake_c8(polarized: bool) -> void:
	var plastic := _begin(PlugMats.matte_vertex(Color(0.035,0.035,0.040)))
	_box(plastic,Vector3(0,0,-0.0015),Vector3(0.0280,0.0160,0.0030))
	_box(plastic,Vector3(0,0,-0.0090),Vector3(0.0210,0.0125,0.0150))
	var shroud0 := _c7_ring(0.000,polarized,1.04)
	var shroud1 := _c7_ring(0.006,polarized,1.04)
	# _loft faces outward for rings advancing in -Z, which every moulding does.
	# A shroud stands out of the panel in +Z, so its rings go in reversed.
	_loft(plastic,shroud1,shroud0,250)
	var metal := _part(plastic,PlugMats.metal_vertex(Color(0.68,0.69,0.66)))
	for x in [-0.004,0.004]:
		_cylinder(plastic,Vector3(x,0,0.0030),0.00115,0.0060,16)
	var suffix := "_polarized" if polarized else ""
	_save(DIR + "iec_c8%s_inlet.res" % suffix,plastic,metal,true)

## The C14 inlet, and with `earth` false the C18 (a Philips CD-i's MAINS A.C.; it takes a C17 and,
## the outline being the same, a C13): ConnectorShapes.iec_inlet, on this family's one surface. Its
## mouth is at z 0, where a plug's origin stands when it is home, and the block runs back to the face
## it is on: STANDS out of it (meta "stands", ApplianceMains.inlet_proud), as these go on solid backs.
const STANDS_MM := 1.5
func _bake_c14(earth := true) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paint := {"core": PlugMats.matte_vertex(Color(0.035,0.035,0.040)), "cavity": PlugMats.matte_vertex(Color(0.004,0.004,0.004)),
		"metal": PlugMats.metal_vertex(Color(0.68,0.69,0.66))}
	var sink := ConnectorShapes.Sink.new({"core": st, "cavity": st, "metal": st}, Transform3D.IDENTITY, paint)
	ConnectorShapes.iec_inlet(sink, "c14" if earth else "c18", STANDS_MM, false)
	st.set_material(PlugMats.connector())
	var mesh := st.commit()
	mesh.set_meta("stands", STANDS_MM * 0.001)
	var path := DIR + ("iec_c14_inlet.res" if earth else "iec_c18_inlet.res")
	print("[gen] %s err=%d size=%s" % [path, ResourceSaver.save(mesh, path), mesh.get_aabb()])

## A SurfaceTool with the moulding's vertex class set, ready for its geometry.
func _begin(cls: Color) -> SurfaceTool:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(cls)
	return st

## Switch the tool to the contacts' class and return the vertex index they start
## at — generate_normals() keeps a non-indexed tool's vertex order, so that index
## is what _check_outward uses to test the moulding and the contacts apart.
func _part(st: SurfaceTool, cls: Color) -> int:
	var split: int = st.commit_to_arrays()[Mesh.ARRAY_VERTEX].size()
	st.set_color(cls)
	return split

## ONE surface on the shared connector material; `split` is where the contacts
## begin in it.
func _save(path: String, st: SurfaceTool, split: int, shrouded := false) -> void:
	st.generate_normals()
	var mat := PlugMats.connector()
	st.set_material(mat)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays()); mesh.surface_set_material(0,mat)
	var err := ResourceSaver.save(mesh,path)
	var total: int = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()
	var shroud := ""
	if shrouded:
		# On an inlet nothing but the shroud stands in front of the mating plane.
		shroud = "  shroud %s" % _check_outward(mesh,"moulding",0,split,0.0001)
	print("[gen] %s err=%d size=%s %s %s%s"
		% [path,err,mesh.get_aabb().size,_check_outward(mesh,"moulding",0,split),
		_check_outward(mesh,"contacts",split,total),shroud])

## Godot's front face is the clockwise one, so generate_normals() returns the
## negative of (b-a) x (c-a) and a soup wound anticlockwise-from-outside bakes
## inside out. Only the stored normals tell the two apart: for the vertex
## furthest along each axis, its normal must not point back down that axis.
## Faces exactly edge-on to an axis (open shroud rims) read 0 and are ignored.
##
## first/last pick one PART out of the single surface, by vertex index, and
## zmin/zmax narrow it further. A whole-part test only ever samples the widest
## thing on each axis, so on a panel inlet the flange hides the shroud behind it
## entirely; the inlets are checked twice, once over the shroud alone.
func _check_outward(mesh: ArrayMesh, label: String, first: int, last: int,
		zmin := -1e9, zmax := 1e9) -> String:
	var arrays := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var pick := PackedInt32Array()
	for i in range(first, last):
		if v[i].z >= zmin and v[i].z <= zmax: pick.append(i)
	if pick.is_empty(): return "%s <-- NOTHING IN RANGE" % label
	var bad := PackedStringArray()
	var axes := {"+X":Vector3.RIGHT,"-X":Vector3.LEFT,"+Y":Vector3.UP,
		"-Y":Vector3.DOWN,"+Z":Vector3.BACK,"-Z":Vector3.FORWARD}
	for label_axis: String in axes:
		var axis: Vector3 = axes[label_axis]
		var best := pick[0]
		for i in pick:
			if v[i].dot(axis) > v[best].dot(axis): best = i
		if n[best].dot(axis) < -0.0001: bad.append(label_axis)
	if bad.is_empty(): return "%s outward" % label
	return "%s <-- INSIDE OUT on %s" % [label,", ".join(bad)]

## 24-point rounded rectangle, matching the outlet generator's dry molded edges.
func _round_ring(z: float, hx: float, hy: float, radius: float) -> PackedVector3Array:
	var out := PackedVector3Array(); var r := minf(radius,minf(hx,hy))
	var centres := [Vector2(hx-r,hy-r),Vector2(-hx+r,hy-r),Vector2(-hx+r,-hy+r),Vector2(hx-r,-hy+r)]
	for corner in 4:
		for sample in 6:
			var a := deg_to_rad(float(corner)*90.0+float(sample)*15.0)
			var p: Vector2 = centres[corner]+Vector2(cos(a),sin(a))*r
			out.append(Vector3(p.x,p.y,z))
	return out

## 24-point C7/C8 mating outline. Both variants keep identical topology so the
## rings loft cleanly into the 24-point rounded moulding behind them.
func _c7_ring(z: float, polarized: bool, scale: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var d := 0.0040 * scale
	var r := 0.0048 * scale
	var theta := acos(d/r)
	var h := sqrt(r*r-d*d)
	if polarized:
		var square_side := [
			Vector2(0,h),Vector2(-0.0010*scale,0.0040*scale),Vector2(-0.0030*scale,0.0048*scale),
			Vector2(-0.0076*scale,0.0048*scale),Vector2(-0.0085*scale,0.0045*scale),
			Vector2(-0.0088*scale,0.0037*scale),Vector2(-0.0088*scale,-0.0037*scale),
			Vector2(-0.0085*scale,-0.0045*scale),Vector2(-0.0076*scale,-0.0048*scale),
			Vector2(-0.0030*scale,-0.0048*scale),Vector2(-0.0010*scale,-0.0040*scale),Vector2(0,-h),
		]
		for p in square_side: out.append(Vector3(p.x,p.y,z))
	else:
		for sample in 12:
			var a := lerpf(theta,TAU-theta,float(sample)/12.0)
			out.append(Vector3(-d+cos(a)*r,sin(a)*r,z))
	# Bottom intersection to top intersection around the outside of the round lobe.
	for sample in 12:
		var a := lerpf(PI+theta,3.0*PI-theta,float(sample)/12.0)
		out.append(Vector3(d+cos(a)*r,sin(a)*r,z))
	return out

## The face outline, mirrored into the plug's frame and sampled as `n` points by
## angle round its centre, so every ring of one plug lofts into the next.
func _spec_ring(face: PackedVector2Array, centre: Vector2, z: float, scale: float,
		n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in n:
		# Mirrored: walk the angles the other way so the ring stays anticlockwise
		# in the plug's own frame.
		var dir := Vector2.from_angle(-TAU * float(i) / float(n) + PI)
		var hit := centre
		for k in face.size():
			var x: Variant = Geometry2D.segment_intersects_segment(centre, centre + dir * 500.0,
				face[k], face[(k + 1) % face.size()])
			if x != null:
				hit = x
				break
		var p := centre + (hit - centre) * scale
		out.append(Vector3(-p.x, p.y, 0) * 0.001 + Vector3(0, 0, z))
	return out


## One pin of a spec, from `z0` to `z1` out of the face, `scale` across.
func _spec_pin(st: SurfaceTool, pin: Dictionary, z0: float, z1: float, scale: float) -> void:
	var at: Vector2 = pin["at"]
	var length := z1 - z0
	var full := float(pin["len"]) * 0.001
	if str(pin["shape"]) == "round":
		# The Europlug's pins lean in toward their tips: centre the piece where
		# the pin is halfway along it.
		var tip: Vector2 = pin.get("tip", at)
		var t := (z0 + z1) * 0.5 / full
		var p := at.lerp(tip, t)
		_cylinder(st, Vector3(-p.x * 0.001, p.y * 0.001, (z0 + z1) * 0.5),
			float(pin["d"]) * 0.0005 * scale, length, 16)
		return
	var c := Vector3(-at.x * 0.001, at.y * 0.001, (z0 + z1) * 0.5)
	var size: Vector2 = pin["size"]
	if bool(pin.get("half_round", false)):
		# Flat side toward the live pins (up), round side away from them.
		var pts := PackedVector2Array()
		for i in 9:
			var a := PI + PI * float(i) / 8.0
			pts.append(Vector2(cos(a) * size.x * 0.5, size.y * 0.5 + sin(a) * size.y))
		_prism(st, Vector2(c.x, c.y), pts, z0, z1, scale)
		return
	# Mirroring X turns an anticlockwise angle clockwise.
	var angle := -deg_to_rad(float(pin.get("angle", 0.0)))
	_obox(st, c, Vector3(size.x * 0.001 * scale, size.y * 0.001 * scale, length), angle)


## A box turned `angle` about Z.
func _obox(st: SurfaceTool, c: Vector3, s: Vector3, angle: float) -> void:
	var tmp := SurfaceTool.new(); tmp.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(tmp, Vector3.ZERO, s)
	var verts: PackedVector3Array = tmp.commit_to_arrays()[Mesh.ARRAY_VERTEX]
	var basis := Basis(Vector3.BACK, angle)
	for v in verts: st.add_vertex(c + basis * v)


## A prism of the outline `pts` (millimetres about `at`, metres), from z0 to z1.
func _prism(st: SurfaceTool, at: Vector2, pts: PackedVector2Array, z0: float, z1: float,
		scale: float) -> void:
	var lo := PackedVector3Array()
	var hi := PackedVector3Array()
	# Mirrored, so walked backwards to keep the faces outward.
	for i in range(pts.size() - 1, -1, -1):
		var p := pts[i]
		var q := at + Vector2(-p.x, p.y) * 0.001 * scale
		lo.append(Vector3(q.x, q.y, z1)); hi.append(Vector3(q.x, q.y, z0))
	_loft(st, lo, hi, 400)
	_cap(st, lo, Vector3(at.x, at.y, z1), true)
	_cap(st, hi, Vector3(at.x, at.y, z0), false)


func _rotate_ring(ring: PackedVector3Array, offset: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in ring.size(): out.append(ring[(i+offset)%ring.size()])
	return out

func _loft_chain(st: SurfaceTool, rings: Array, group: int) -> void:
	for i in rings.size()-1: _loft(st,rings[i],rings[i+1],group+i)

func _loft(st: SurfaceTool, lo: PackedVector3Array, hi: PackedVector3Array, group: int) -> void:
	st.set_smooth_group(group)
	for i in lo.size():
		var j := (i+1)%lo.size()
		st.add_vertex(lo[i]);st.add_vertex(hi[j]);st.add_vertex(hi[i])
		st.add_vertex(lo[i]);st.add_vertex(lo[j]);st.add_vertex(hi[j])

func _cap(st: SurfaceTool, ring: PackedVector3Array, centre: Vector3, front: bool) -> void:
	for i in ring.size():
		var j := (i+1)%ring.size()
		if front:
			st.add_vertex(ring[i]);st.add_vertex(centre);st.add_vertex(ring[j])
		else:
			st.add_vertex(centre);st.add_vertex(ring[i]);st.add_vertex(ring[j])

func _box(st: SurfaceTool, c: Vector3, s: Vector3) -> void:
	var h := s * 0.5
	var v := [c+Vector3(-h.x,-h.y,-h.z),c+Vector3(h.x,-h.y,-h.z),c+Vector3(h.x,h.y,-h.z),c+Vector3(-h.x,h.y,-h.z),c+Vector3(-h.x,-h.y,h.z),c+Vector3(h.x,-h.y,h.z),c+Vector3(h.x,h.y,h.z),c+Vector3(-h.x,h.y,h.z)]
	for f in [[0,1,2],[0,2,3],[4,6,5],[4,7,6],[0,7,4],[0,3,7],[1,6,2],[1,5,6],[0,5,1],[0,4,5],[3,6,7],[3,2,6]]:
		st.add_vertex(v[f[0]]); st.add_vertex(v[f[1]]); st.add_vertex(v[f[2]])

func _cylinder(st: SurfaceTool, c: Vector3, r: float, length: float, sides: int) -> void:
	var z0 := c.z-length*0.5; var z1 := c.z+length*0.5
	for i in sides:
		var a := TAU*float(i)/sides; var b := TAU*float(i+1)/sides
		var p0 := Vector3(c.x+cos(a)*r,c.y+sin(a)*r,z0); var p1 := Vector3(c.x+cos(b)*r,c.y+sin(b)*r,z0)
		var q0 := Vector3(p0.x,p0.y,z1); var q1 := Vector3(p1.x,p1.y,z1)
		st.add_vertex(p0);st.add_vertex(q1);st.add_vertex(p1);st.add_vertex(p0);st.add_vertex(q0);st.add_vertex(q1)
		st.add_vertex(Vector3(c.x,c.y,z1));st.add_vertex(q1);st.add_vertex(q0)
		st.add_vertex(Vector3(c.x,c.y,z0));st.add_vertex(p0);st.add_vertex(p1)


## The travel adapter's plugs: every region's own (its strip's), once each.
func _adapter_plugs() -> PackedStringArray:
	var regions: Dictionary = (load("res://Scripts/Data/catalogs/mains_regions.gd") as GDScript) \
		.get_script_constant_map()["REGIONS"]
	var out := PackedStringArray()
	for id: String in regions:
		var plug := str(regions[id]["strip"]["plug"])
		if not out.has(plug):
			out.append(plug)
	return out


const ADAPTER_DIR := "res://Scenes/Objects/appliances/"
## How deep the adapter's block is behind its nose, and the least of its face.
const ADAPTER_DEPTH := 0.034
const ADAPTER_FACE := Vector2(0.050, 0.052)
const ADAPTER_TONE := Color(0.86, 0.86, 0.84)

## A travel adapter whose prongs are `id`'s: that plug's face run back as a nose
## as deep as the deepest well it goes into (a Schuko's 17.5) and 3 mm more, then
## a block wide enough for that face and for the universal socket on its back,
## whose openings are MainsSpecs' "universal_socket". In the plug's frame, as
## every wall plug is: pins +Z, the socket's face toward -Z, its frame the plug's
## turned half round about Y (TravelAdapter puts its port there).
func _bake_adapter(id: String) -> void:
	var spec: Dictionary = Specs.PLUGS[id]
	var socket: Dictionary = Specs.SOCKETS["universal_socket"]
	var well := 0.0
	for s: String in Specs.SOCKETS:
		if s != "universal_socket" and Specs.fits(id, s) and Specs.SOCKETS[s].has("recess"):
			well = maxf(well, float(Specs.SOCKETS[s]["recess"]["depth"]))
	var nose := (well + 3.0) * 0.001
	var back_z := -nose - ADAPTER_DEPTH
	var plastic := _begin(PlugMats.matte_vertex(ADAPTER_TONE))
	var face := Specs.outline(spec)
	var centre := Vector2.ZERO
	for p in face: centre += p
	centre /= face.size()
	var n := 24
	var face0 := _spec_ring(face, centre, 0.0, 1.0, n)
	var face1 := _spec_ring(face, centre, -nose, 1.0, n)
	_loft(plastic, face0, face1, 400)
	plastic.set_smooth_group(-1)
	_cap(plastic, face0, Vector3(-centre.x, centre.y, 0) * 0.001, true)
	# The block covers the nose's root and every opening of the socket, with 4 mm
	# round them, and is never smaller than a pocket adapter's face.
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in face:
		lo = lo.min(Vector2(-p.x, p.y)); hi = hi.max(Vector2(-p.x, p.y))
	for hole: Array in socket["holes"]:
		for part: Dictionary in hole:
			for p in _part_outline(part):
				lo = lo.min(Vector2(-p.x, p.y)); hi = hi.max(Vector2(-p.x, p.y))
	lo = lo * 0.001 - Vector2(0.004, 0.004)
	hi = hi * 0.001 + Vector2(0.004, 0.004)
	var mid := (lo + hi) * 0.5
	var half := ((hi - lo) * 0.5).max(ADAPTER_FACE * 0.5)
	var front := _rrect_ring(mid, half, 0.006, -nose)
	var front_in := _rrect_ring(mid, half - Vector2(0.0015, 0.0015), 0.0045, -nose + 0.0015)
	var rear := _rrect_ring(mid, half, 0.006, back_z)
	_loft(plastic, front_in, front, 401)
	_loft(plastic, front, rear, 402)
	# Flat faces: a fan in the sides' smooth group shades as a pyramid.
	plastic.set_smooth_group(-1)
	_cap(plastic, front_in, Vector3(mid.x, mid.y, -nose + 0.0015), true)
	_cap(plastic, rear, Vector3(mid.x, mid.y, back_z), false)
	# The universal socket's openings, a hair proud of the back, dark both ways.
	plastic.set_color(PlugMats.socket_vertex())
	for hole: Array in socket["holes"]:
		for part: Dictionary in hole:
			var ring := PackedVector3Array()
			for p in _part_outline(part):
				ring.append(Vector3(-p.x * 0.001, p.y * 0.001, back_z - 0.0002))
			var c := Vector3.ZERO
			for p in ring: c += p
			c /= ring.size()
			_cap(plastic, ring, c, true)
			_cap(plastic, ring, c, false)
	plastic.set_color(PlugMats.matte_vertex(ADAPTER_TONE))
	for pin: Dictionary in spec.get("pins", []):
		var sleeve := float(pin.get("sleeve", 0.0)) * 0.001
		if sleeve > 0.0:
			_spec_pin(plastic, pin, 0.0, sleeve, 1.0)
	var metal := _part(plastic, PlugMats.metal_vertex(Color(0.72, 0.70, 0.66)))
	for pin: Dictionary in spec.get("pins", []):
		var sleeve := float(pin.get("sleeve", 0.0)) * 0.001
		_spec_pin(plastic, pin, sleeve, float(pin["len"]) * 0.001, 0.98 if sleeve > 0.0 else 1.0)
	_save(ADAPTER_DIR + "travel_adapter_" + id + ".res", plastic, metal)


## One part of a socket's hole as an outline, millimetres in the socket's frame.
func _part_outline(part: Dictionary) -> PackedVector2Array:
	if str(part["shape"]) == "round":
		return Specs._circle(part["at"], float(part["d"]) * 0.5)
	return Specs._rect(part["at"], part["size"], float(part.get("angle", 0.0)))


## A rounded rectangle about `c` across Z, anticlockwise seen from +Z, 24 points
## (six a corner) so any two of them loft.
func _rrect_ring(c: Vector2, half: Vector2, radius: float, z: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var r := minf(radius, minf(half.x, half.y))
	var corners := [Vector2(half.x - r, half.y - r), Vector2(-half.x + r, half.y - r),
		Vector2(-half.x + r, -half.y + r), Vector2(half.x - r, -half.y + r)]
	for corner in 4:
		for sample in 6:
			var a := deg_to_rad(float(corner) * 90.0 + float(sample) * 18.0)
			var p: Vector2 = c + corners[corner] + Vector2(cos(a), sin(a)) * r
			out.append(Vector3(p.x, p.y, z))
	return out
