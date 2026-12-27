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
##   "a500_312503"  the Amiga 500's 312503-01 (RetroXR-models commodore/amiga500/psu,
##                  params.py): a light warm gray box 105 x 75.7 x 155 on four corner feet
##                  4.3 high, two shells meeting 44 up; thirteen grooves 2.5 wide at 6
##                  across the top's middle, the C= pad by the DC end; the DC cord out of a
##                  flange 11 x 12 at the DC end, 25 toward +X, and its ribbed relief 20
##                  long tapering 9.6 to 7.4; the mains cord out of a flange 12 x 12 at the
##                  far end, 23.5 toward -X, its relief 12 long, 9.0 to 7.6; both cords on
##                  the axis 6 under the seam. No power switch: none in any photograph
##                  (the survey's SPEC S10), so the A500 comes on when this is plugged in.
##   "a1200_391029"  the Amiga 1200's 391029-02 (RetroXR-models commodore/amiga1200/psu,
##                  params.py): an off-white case 89 x 69 x 165 on feet 1 high, its two shells
##                  meeting 33.5 up and leaning in from there; nineteen grooves straight across
##                  the top; a black rocker switch in the mains end; both cords' ribbed boots
##                  toward +X, 30.6 and 33.6 long with their flanges. The switch is drawn on.
class_name BrickBodyShape
extends RefCounted

const SEGMENTS := 16


## {mesh: ArrayMesh, case: AABB (what the hand and the table meet: the box without its
## cords' boots)} for `shape` at `size` (m, the row's size_mm), or {} for no such shape.
static func build(shape: String, size: Vector3) -> Dictionary:
	match shape:
		"c128_310416":
			return _c128_310416(size)
		"a500_312503":
			return _a500_312503(size)
		"a1200_391029":
			return _a1200_391029(size)
	return {}


static func has_shape(shape: String) -> bool:
	return shape in ["c128_310416", "a500_312503", "a1200_391029"]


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


# --- the 391029-02 ----------------------------------------------------------------

const A1200_CASE := Color8(217, 213, 204)
const A1200_BOOT := Color8(210, 206, 196)
const A1200_GROOVE := Color8(134, 131, 123)


static func _a1200_391029(size: Vector3) -> Dictionary:
	var mm := 0.001
	var parts := {"shell": [], "groove": [], "slot": [], "grommet": [], "foot": []}
	var w := 89.0 * mm
	var length := 165.0 * mm
	var feet_h := 1.0 * mm
	var seam := feet_h + 33.5 * mm
	var top := feet_h + 69.0 * mm
	# The DC boot stands 24 out of the case at +Z, the mains one 33 at -Z.
	var zc := (size.z * 0.5 - 24.0 * mm) - length * 0.5
	var front := zc + length * 0.5
	var back := zc - length * 0.5
	var r := 2.0 * mm
	# The lower shell leans out to the seam in fine steps, the upper leans back in.
	for i in 12:
		var inset := (3.7 - 0.32 * float(i)) * mm
		_rounded_slab(parts["shell"], w - 2.0 * inset, length - 2.0 * inset, r, feet_h + 2.775 * mm * float(i), feet_h + 2.775 * mm * float(i + 1), zc)
	_rounded_slab(parts["groove"], w - 0.6 * mm, length - 0.6 * mm, r, seam - 0.3 * mm, seam, zc)
	_rounded_slab(parts["shell"], w, length, r, seam, seam + 18.0 * mm, zc)
	_rounded_slab(parts["shell"], w - 1.4 * mm, length - 1.4 * mm, r, seam + 18.0 * mm, top - 1.5 * mm, zc)
	_rounded_slab(parts["shell"], w - 4.0 * mm, length - 4.0 * mm, r, top - 1.5 * mm, top, zc)
	# Nineteen grooves across the top and out over both edges, the first 27.7 from the mains end.
	for i in 19:
		var z := back + (27.7 + 6.205 * float(i)) * mm
		_box(parts["groove"], Vector3(w - 4.0 * mm, 0.4 * mm, 1.9 * mm), Vector3(0, top - 0.15 * mm, z))
		for sx: float in [-1.0, 1.0]:
			_box(parts["groove"], Vector3(0.4 * mm, 2.4 * mm, 1.9 * mm), Vector3(sx * (w * 0.5 - 0.75 * mm), top - 2.6 * mm, z))
	# The C= pad and the raised name at the DC end.
	_box(parts["groove"], Vector3(12.1 * mm, 0.3 * mm, 12.1 * mm), Vector3(-32.4 * mm, top + 0.05 * mm, front - 13.7 * mm))
	_box(parts["grommet"], Vector3(50.4 * mm, 0.5 * mm, 9.0 * mm), Vector3(8.0 * mm, top + 0.05 * mm, front - 13.1 * mm))
	# The rocker and its frame.
	_box(parts["foot"], Vector3(17.2 * mm, 25.0 * mm, 1.0 * mm), Vector3(-14.3 * mm, feet_h + 20.8 * mm, back - 0.2 * mm))
	_box(parts["foot"], Vector3(10.6 * mm, 9.0 * mm, 2.0 * mm), Vector3(-14.3 * mm, feet_h + 24.6 * mm, back - 1.2 * mm))
	for fx: float in [-30.1, 30.1]:
		for fz: float in [-69.0, 69.0]:
			_tube_y(parts["groove"], 5.2 * mm, 5.2 * mm, feet_h, Vector3(fx * mm, feet_h * 0.5, zc + fz * mm))
	# The boots: a square flange under the seam, then the ribbed boot.
	var cy := feet_h + 24.7 * mm
	for end: Array in [[25.0, front, 1.0, 5.5, 5.2, 24.0, 6], [24.8, back, -1.0, 6.0, 5.65, 33.0, 9]]:
		var x := float(end[0]) * mm
		var s := float(end[2])
		_box(parts["grommet"], Vector3(16.6 * mm, 17.0 * mm, 1.6 * mm), Vector3(x, cy, float(end[1]) + s * 0.8 * mm))
		_tube_z(parts["grommet"], float(end[4]) * mm, float(end[3]) * mm, s * float(end[5]) * mm, Vector3(x, cy, float(end[1])))
		for i in int(end[6]):
			_tube_z(parts["groove"], (float(end[3]) + 0.05) * mm, (float(end[3]) + 0.05) * mm, s * 1.0 * mm,
				Vector3(x, cy, float(end[1]) + s * (6.0 + 3.0 * float(i)) * mm))
	var mesh := _merge(parts, {"shell": [A1200_CASE, 0.6], "groove": [A1200_GROOVE, 0.8],
		"slot": [A1200_GROOVE, 0.9], "grommet": [A1200_BOOT, 0.5], "foot": [Color8(26, 26, 27), 0.4]})
	var case_box := AABB(Vector3(-w * 0.5, 0.0, back), Vector3(w, top, length))
	return {"mesh": mesh, "case": case_box}


# --- the 312503 -------------------------------------------------------------------

const A500_CASE := Color8(202, 200, 196)
const A500_RELIEF := Color8(178, 176, 168)
const A500_GROOVE := Color8(120, 118, 112)
const A500_FOOT := Color8(150, 148, 142)


static func _a500_312503(size: Vector3) -> Dictionary:
	var mm := 0.001
	var parts := {"shell": [], "groove": [], "slot": [], "grommet": [], "foot": []}
	var w := 105.0 * mm
	var length := 155.0 * mm
	var feet_h := 4.3 * mm
	var seam := feet_h + 44.0 * mm
	var top := feet_h + 75.7 * mm
	# The case's middle along Z: its DC end 21.2 short of the box's +Z (the flange's 1.2 and
	# the relief's 20), its far end 13.2 short of -Z (1.2 and 12).
	var zc := (size.z * 0.5 - 21.2 * mm) - length * 0.5
	var front := zc + length * 0.5
	var back := zc - length * 0.5
	var r := 3.0 * mm
	# The base and the cover, the cover 0.3 in at the seam; the top's edge eased (a step).
	_rounded_slab(parts["shell"], w, length, r, feet_h, seam - 0.3 * mm, zc)
	_rounded_slab(parts["shell"], w, length, r, seam, top - 2.0 * mm, zc)
	_rounded_slab(parts["shell"], w - 2.4 * mm, length - 2.4 * mm, r, top - 2.0 * mm, top, zc)
	_rounded_slab(parts["groove"], w - 0.6 * mm, length - 0.6 * mm, r, seam - 0.3 * mm, seam, zc)
	# Thirteen grooves 2.5 wide at 6 across the top, their middle the case's, their ends
	# 12.5 in from the long sides (read off the review renders; the params' `end` 46 is
	# not drawn).
	for i in 13:
		var z := zc + (float(i) - 6.0) * 6.0 * mm
		_box(parts["groove"], Vector3(w - 25.0 * mm, 0.4 * mm, 2.5 * mm), Vector3(0, top - 0.15 * mm, z))
	# The C= pad, 12.8 x 11.6, sunk by the DC end (params `logo.mark`: x -41.9).
	_box(parts["groove"], Vector3(11.6 * mm, 0.3 * mm, 12.8 * mm), Vector3(-41.9 * mm, top + 0.05 * mm, front - 12.7 * mm))
	# Four corner feet, 8 legs 2.6 wide, 3.8 in from the corners: drawn as square pads.
	for fx: float in [-1.0, 1.0]:
		for fz: float in [-1.0, 1.0]:
			_box(parts["foot"], Vector3(8.0 * mm, feet_h, 8.0 * mm),
				Vector3(fx * (w * 0.5 - 7.8 * mm), feet_h * 0.5, zc + fz * (length * 0.5 - 7.8 * mm)))
	# The cords' flanges and ribbed reliefs, on the axis 6 under the seam.
	var cy := seam - 6.0 * mm
	_box(parts["grommet"], Vector3(11.0 * mm, 12.0 * mm, 1.2 * mm), Vector3(25.0 * mm, cy, front + 0.6 * mm))
	_tube_z(parts["grommet"], 3.7 * mm, 4.8 * mm, 20.0 * mm, Vector3(25.0 * mm, cy, front + 1.2 * mm))
	for i in 7:
		var t := 0.15 + 0.8 * float(i) / 6.0
		var rr := lerpf(4.8, 3.7, t) * mm + 0.6 * mm
		_tube_z(parts["grommet"], rr, rr, 1.0 * mm, Vector3(25.0 * mm, cy, front + 1.2 * mm + 20.0 * mm * t - 0.5 * mm))
	_box(parts["grommet"], Vector3(12.0 * mm, 12.0 * mm, 1.2 * mm), Vector3(-23.5 * mm, cy, back - 0.6 * mm))
	_tube_z(parts["grommet"], 3.8 * mm, 4.5 * mm, -12.0 * mm, Vector3(-23.5 * mm, cy, back - 1.2 * mm))
	for i in 4:
		var t := 0.2 + 0.7 * float(i) / 3.0
		var rr := lerpf(4.5, 3.8, t) * mm + 0.6 * mm
		_tube_z(parts["grommet"], rr, rr, -1.0 * mm, Vector3(-23.5 * mm, cy, back - 1.2 * mm - 12.0 * mm * t + 0.5 * mm))
	var mesh := _merge(parts, {"shell": [A500_CASE, 0.62], "groove": [A500_GROOVE, 0.8],
		"slot": [A500_GROOVE, 0.9], "grommet": [A500_RELIEF, 0.55], "foot": [A500_FOOT, 0.9]})
	var case_box := AABB(Vector3(-w * 0.5, 0.0, back), Vector3(w, top, length))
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
