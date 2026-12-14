## BrickBodyShape — the body an AC adapter is drawn as when its PowerBrickCatalog
## variant names a `shape` and no model dresses it (PowerBrick._make_body): the real
## part's outline and features, built from primitives, in place of the plain box.
##
## In PowerBrick's in-line frame: the origin on the floor (the feet's soles) under the
## middle of the row's size_mm, the long axis Z. The shape fills that box exactly (its
## grommets and boots are in it), so the row's `dc` and `ac` anchors land where they did
## on the box.
##
## Shapes:
##   "c128_310416"  the Commodore 128's 310416 (RetroXR-models commodore/c128/psu,
##                  MEASUREMENTS.md): a beige box 104.8 x 80.5 x 152.4 on four feet 2.1
##                  high, two shells meeting at a seam 40 up, the cover's rim 0.5 proud;
##                  thirteen grooves across the top, six upright vents in each long side
##                  toward the mains end, the C= logo's sunk pad by the DC end; the DC cord
##                  out of a warm gray grommet 10 x 13 at the DC end, 29.5 toward +X, and a
##                  boot tapering 10.5 to 8 over 27; the mains cord out of a grommet 12 x 14
##                  and a collar 8.6 x 5 in the far end's middle.
class_name BrickBodyShape
extends RefCounted

const SEGMENTS := 16


## {mesh: ArrayMesh, case: AABB (what the hand and the table meet: the box without its
## cords' boots)} for `shape` at `size` (m, the row's size_mm), or {} for no such shape.
static func build(shape: String, size: Vector3) -> Dictionary:
	match shape:
		"c128_310416":
			return _c128_310416(size)
	return {}


static func has_shape(shape: String) -> bool:
	return shape == "c128_310416"


# --- the 310416 -------------------------------------------------------------------

const C128_BEIGE := Color8(204, 174, 130)
const C128_GROOVE := Color8(150, 124, 88)
const C128_SLOT := Color8(46, 38, 30)
const C128_GROMMET := Color8(150, 144, 134)
const C128_FOOT := Color(0.06, 0.06, 0.065)


static func _c128_310416(size: Vector3) -> Dictionary:
	var mm := 0.001
	var parts := {"shell": [], "groove": [], "slot": [], "grommet": [], "foot": []}
	var w := 104.8 * mm
	var length := 152.4 * mm
	var feet_h := 2.1 * mm
	var seam := feet_h + 40.0 * mm
	var top := feet_h + 80.5 * mm
	# The case's middle along Z: its DC end 30 short of the box's +Z (the grommet's 3 and
	# the boot's 27), its far end 8 short of -Z (the grommet's 3 and the collar's 5).
	var zc := (size.z * 0.5 - 30.0 * mm) - length * 0.5
	var front := zc + length * 0.5
	var back := zc - length * 0.5
	var r := 4.0 * mm
	# The base, and the cover 0.5 proud of it all round.
	_rounded_slab(parts["shell"], w, length, r, feet_h, seam - 0.3 * mm, zc)
	_rounded_slab(parts["shell"], w + 1.0 * mm, length + 1.0 * mm, r + 0.5 * mm, seam, top - 2.0 * mm, zc)
	# The top's rounded edge, read as a step in.
	_rounded_slab(parts["shell"], w - 2.0 * mm, length - 2.0 * mm, r, top - 2.0 * mm, top, zc)
	# The seam: a dark hairline in the 0.3 between the shells.
	_rounded_slab(parts["groove"], w - 0.6 * mm, length - 0.6 * mm, r, seam - 0.3 * mm, seam, zc)
	# Thirteen grooves across the top, 2.4 wide at 5.85, their middle 0.5 toward the mains end.
	for i in 13:
		var z := zc - 0.5 * mm + (float(i) - 6.0) * 5.85 * mm
		_box(parts["groove"], Vector3(w - 1.0 * mm, 0.4 * mm, 2.4 * mm), Vector3(0, top - 0.15 * mm, z))
		# Their ends down over the long edges.
		for sx: float in [-1.0, 1.0]:
			_box(parts["groove"], Vector3(0.4 * mm, 3.0 * mm, 2.4 * mm),
				Vector3(sx * (w * 0.5 + 0.35 * mm), top - 2.5 * mm, z))
	# Six upright vents in each long side, 2.3 wide at 5.82, 35.2 toward the mains end,
	# 3 above the base's face to 5 under the seam.
	var vent_h := 32.0 * mm
	for sx: float in [-1.0, 1.0]:
		for i in 6:
			var z := zc - 35.2 * mm + (float(i) - 2.5) * 5.82 * mm
			_box(parts["slot"], Vector3(0.4 * mm, vent_h, 2.3 * mm),
				Vector3(sx * (w * 0.5 + 0.05 * mm), feet_h + 3.0 * mm + vent_h * 0.5, z))
	# The C= logo's sunk pad, 12 square, 41 toward -X and 13 in from the DC end.
	_box(parts["groove"], Vector3(12.0 * mm, 0.3 * mm, 12.0 * mm), Vector3(-41.0 * mm, top + 0.05 * mm, front - 13.0 * mm))
	# The feet: 12 across, 38 and 60 off the middle.
	for fx: float in [-38.0, 38.0]:
		for fz: float in [-60.0, 60.0]:
			_tube_y(parts["foot"], 6.0 * mm, 6.0 * mm, feet_h, Vector3(fx * mm, feet_h * 0.5, zc + fz * mm))
	# The DC cord's grommet, its top at the seam, 29.5 toward +X, 3 out of the end; then
	# the boot, 10.5 to 8 over 27, on the cord's axis (the row's dc anchor height).
	var dc_x := 29.5 * mm
	_box(parts["grommet"], Vector3(10.0 * mm, 13.0 * mm, 3.0 * mm), Vector3(dc_x, seam - 6.5 * mm, front + 1.5 * mm))
	var dc_y := seam - 6.5 * mm
	_tube_z(parts["grommet"], 4.0 * mm, 5.25 * mm, 27.0 * mm, Vector3(dc_x, dc_y, front + 3.0 * mm))
	# The mains cord's grommet hanging from the seam in the far end's middle, its collar.
	_box(parts["grommet"], Vector3(12.0 * mm, 14.0 * mm, 3.0 * mm), Vector3(0, seam - 7.0 * mm, back - 1.5 * mm))
	_tube_z(parts["grommet"], 4.3 * mm, 4.3 * mm, -5.0 * mm, Vector3(0, seam - 7.0 * mm, back - 3.0 * mm))
	var mesh := _merge(parts, {"shell": [C128_BEIGE, 0.6], "groove": [C128_GROOVE, 0.8],
		"slot": [C128_SLOT, 0.9], "grommet": [C128_GROMMET, 0.55], "foot": [C128_FOOT, 0.9]})
	var case_box := AABB(Vector3(-(w + 1.0 * mm) * 0.5, 0.0, back - 0.5 * mm), Vector3(w + 1.0 * mm, top, length + 1.0 * mm))
	return {"mesh": mesh, "case": case_box}


# --- primitives -------------------------------------------------------------------

## A slab y0..y1 with a rounded-rectangle plan w x d (corners r) about (0, zc): two boxes
## crossed and a post in each corner.
static func _rounded_slab(out: Array, w: float, d: float, r: float, y0: float, y1: float, zc: float) -> void:
	var h := y1 - y0
	var ym := (y0 + y1) * 0.5
	_box(out, Vector3(w - 2.0 * r, h, d), Vector3(0, ym, zc))
	_box(out, Vector3(w, h, d - 2.0 * r), Vector3(0, ym, zc))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_tube_y(out, r, r, h, Vector3(sx * (w * 0.5 - r), ym, zc + sz * (d * 0.5 - r)))


static func _box(out: Array, size: Vector3, at: Vector3) -> void:
	var m := BoxMesh.new()
	m.size = size
	out.append([m, Transform3D(Basis.IDENTITY, at)])


static func _tube_y(out: Array, r_top: float, r_bottom: float, length: float, at: Vector3) -> void:
	var m := CylinderMesh.new()
	m.top_radius = r_top
	m.bottom_radius = r_bottom
	m.height = length
	m.radial_segments = SEGMENTS
	m.rings = 1
	out.append([m, Transform3D(Basis.IDENTITY, at)])


## A cylinder from `start` along +Z (or -Z for a negative length), radius r_far at its far end.
static func _tube_z(out: Array, r_far: float, r_near: float, length: float, start: Vector3) -> void:
	var m := CylinderMesh.new()
	# CylinderMesh stands along +Y, its top at +Y: R_x(+90) lays the top along +Z.
	var toward := signf(length)
	m.top_radius = r_far if toward > 0.0 else r_near
	m.bottom_radius = r_near if toward > 0.0 else r_far
	m.height = absf(length)
	m.radial_segments = SEGMENTS
	m.rings = 1
	out.append([m, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), start + Vector3(0, 0, length * 0.5))])


## One mesh, a surface per part: {key: [color, roughness]}.
static func _merge(parts: Dictionary, looks: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for key: String in parts:
		var list: Array = parts[key]
		if list.is_empty():
			continue
		var st := SurfaceTool.new()
		for item: Array in list:
			st.append_from(item[0] as PrimitiveMesh, 0, item[1] as Transform3D)
		st.commit(mesh)
		var look: Array = looks[key]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = look[0]
		mat.roughness = float(look[1])
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	return mesh
