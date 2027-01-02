## GamecomShellBody -- Tiger's game.com (1997), built (UnitBody).
##
## From RetroXR-models tiger/gamecom/console (params.py, README.md: five studio photographs' cameras solved together, scaled by
## the published 190.5 x 112). The nodes have the names its GLB has, and StylusBay, which the game adds to that one.
class_name GamecomShellBody
extends HandheldShellBody

const SILVER := [SOLID, Color8(176, 177, 173)]
const FRAME := [SOLID, Color8(150, 151, 148)]
const TROUGH := [SOLID, Color8(128, 129, 126)]
const CHARCOAL := [SOLID, Color8(68, 69, 73)]
const BACK := [SOLID, Color8(44, 46, 48)]
const CAP := [SOLID, Color8(52, 53, 58)]
const RIDGE := [SOLID, Color8(72, 74, 80)]
const TEAL := [GLOSS, Color8(70, 153, 168)]
const PEN := [GLOSS, Color8(30, 31, 34)]
const LCD := Color8(150, 158, 138)

const SEAM := 4.5
const FACE := 11.1
const BACK_Z := -11.1
## The two cartridge slots, from their floor to the right side: y0, y1.
const SLOTS: Array[Vector2] = [Vector2(56.3, 97.8), Vector2(11.8, 53.3)]
const SLOT_X := 55.2
const SLOT_Z := Vector2(-9.6, 0.55)
const LID_X := 88.5
const BAY := Rect2(-82.0, 4.0, 116.0, 33.0)
const WINDOW := Rect2(-45.4, 39.0, 90.8, 61.0)
const LENS := Rect2(-33.15, 42.2, 66.1, 54.7)
const LENS_Z := 8.2


## The outline, `inset` in from its edge; the right side stands where the slots open when `slots_out`.
func _plan(inset: float, slots_out := false) -> PackedVector2Array:
	var half: Array[Vector2] = [Vector2(0, 0), Vector2(30, 0.3), Vector2(60, 1.0), Vector2(80, 2.0), Vector2(87.0, 3.4), Vector2(91.2, 6.6),
		Vector2(93.1, 11.8), Vector2(94.3, 24.0), Vector2(94.8, 37.5), Vector2(95.2, 53.3), Vector2(95.2, 56.3), Vector2(95.2, 72.0), Vector2(94.5, 88.0),
		Vector2(93.9, 97.8), Vector2(92.2, 103.6), Vector2(88.2, 107.8), Vector2(82.5, 109.6), Vector2(60, 110.7), Vector2(30, 111.7), Vector2(0, 112)]
	var ring := PackedVector2Array(half)
	for i in range(half.size() - 2, 0, -1):
		ring.append(Vector2(-half[i].x, half[i].y))
	var out := PackedVector2Array()
	for i in ring.size():
		var p := ring[i]
		var along := (ring[(i + 1) % ring.size()] - ring[posmod(i - 1, ring.size())]).normalized()
		var hold := slots_out and p.x > 90.0 and p.y > 11.0 and p.y < 98.0
		out.append(p if hold else p + Vector2(-along.y, along.x) * inset)
	return out


## The case's surface between two outlines, each at its own depth. `paints` by the height: [below the wave, above it].
func _slope(a: PackedVector2Array, za: float, b: PackedVector2Array, zb: float, low: Array, high: Array, skip_slots := false) -> void:
	for i in a.size():
		var j := (i + 1) % a.size()
		var y := (a[i].y + a[j].y) * 0.5
		if skip_slots and a[i].x > 90.0 and a[j].x > 90.0 and SLOTS.any(func(s: Vector2) -> bool: return y > s.x and y < s.y):
			continue
		var n := Vector3(a[j].x - a[i].x, a[j].y - a[i].y, 0.0).cross(Vector3(b[i].x - a[i].x, b[i].y - a[i].y, zb - za)).normalized()
		if n.dot(Vector3(a[i].x, a[i].y - 56.0, 0.0)) < 0.0:
			n = -n
		quad(high if y > 37.4 else low, Vector3(a[i].x, a[i].y, za), Vector3(a[j].x, a[j].y, za), Vector3(b[j].x, b[j].y, zb), Vector3(b[i].x, b[i].y, zb), n)


## A turned shape along X at (y, z): (x, radius) pairs.
func _turned(paint: Array, y: float, z: float, shape: Array, segs := 12) -> void:
	for i in shape.size() - 1:
		var p: Vector2 = shape[i]
		var q: Vector2 = shape[i + 1]
		var lean := (p.y - q.y) / maxf(q.x - p.x, 0.01)
		for k in segs:
			var a := TAU * k / segs
			var b := TAU * (k + 1) / segs
			var da := Vector3(0, cos(a), sin(a))
			var db := Vector3(0, cos(b), sin(b))
			var na := (da + Vector3.RIGHT * lean).normalized()
			var nb := (db + Vector3.RIGHT * lean).normalized()
			var at := Vector3(0, y, z)
			var mid := (da + db).normalized()
			tri(paint, at + Vector3(p.x, 0, 0) + da * p.y, at + Vector3(q.x, 0, 0) + da * q.y, at + Vector3(q.x, 0, 0) + db * q.y, na, na, nb, mid)
			tri(paint, at + Vector3(p.x, 0, 0) + da * p.y, at + Vector3(q.x, 0, 0) + db * q.y, at + Vector3(p.x, 0, 0) + db * p.y, na, nb, nb, mid)


## A flat shape on the face.
func _patch(paint: Array, outline: PackedVector2Array, z: float) -> void:
	var idx := Geometry2D.triangulate_polygon(outline)
	for t in range(0, idx.size(), 3):
		var p := [outline[idx[t]], outline[idx[t + 1]], outline[idx[t + 2]]].map(func(v: Vector2) -> Vector3: return Vector3(v.x, v.y, z))
		tri(paint, p[0], p[1], p[2], Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK)


## The outline of a long round-ended trough between two points.
static func _stadium(a: Vector2, b: Vector2, r: float, segs := 6) -> PackedVector2Array:
	var out := PackedVector2Array()
	var way := (b - a).angle()
	for i in segs + 1:
		out.append(b + Vector2.from_angle(way - PI * 0.5 + PI * i / segs) * r)
	for i in segs + 1:
		out.append(a + Vector2.from_angle(way + PI * 0.5 + PI * i / segs) * r)
	return out


## The line between silver and charcoal, left to right.
static func _wave() -> PackedVector2Array:
	var out := PackedVector2Array()
	for x: float in [-96.0, -86.0, -76.0, -67.0, -58.0, -48.0, 0.0, 48.0, 58.0, 67.0, 76.0, 86.0, 96.0]:
		out.append(Vector2(x, lerpf(32.7, 37.5, smoothstep(48.0, 86.0, absf(x)))))
	return out


## A loose cover's paint in its material, not its corners: the game draws the cover again as its own box.
static func _plain(paint: Array) -> Array:
	var m := StandardMaterial3D.new()
	m.albedo_color = paint[1]
	m.roughness = 0.55
	return [m, Color.WHITE]


func _build() -> void:
	var full := _plan(0.0)
	var bay_cut := [Rect2(SLOT_X, SLOTS[0].x, 60.0, SLOTS[0].y - SLOTS[0].x), Rect2(SLOT_X, SLOTS[1].x, 60.0, SLOTS[1].y - SLOTS[1].x)]
	var open_cut := [Rect2(LID_X, SLOTS[0].x, 60.0, SLOTS[0].y - SLOTS[0].x), Rect2(LID_X, SLOTS[1].x, 60.0, SLOTS[1].y - SLOTS[1].x)]
	# The back half, a slab at a time: behind the face, the slots' own depth, their lid.
	var mid := _plan(2.6, true)
	var low := _plan(6.0, true)
	slab_round(BACK, full, BAY, SLOT_Z.y, SEAM)
	slab_round(BACK, less(full, bay_cut), BAY, -4.6, SLOT_Z.y)
	slab_round(BACK, less(mid, bay_cut), BAY, SLOT_Z.x, -4.6)
	slab_round(BACK, less(low, open_cut), Rect2(BAY.position.x, 6.4, BAY.size.x, 30.6), BACK_Z, SLOT_Z.x)
	_slope(full, -4.6, mid, SLOT_Z.x, BACK, BACK, true)
	_slope(mid, SLOT_Z.x, low, BACK_Z, BACK, BACK, true)
	for s: Vector2 in SLOTS:
		var y := (s.x + s.y) * 0.5
		box(BLACK, Vector3(SLOT_X, y - 15.0, -3.7), Vector3(SLOT_X + 7.0, y + 15.0, -2.4), ["-x"])
		face(HOLE, SLOT_X + 0.1, LID_X, s.x + 0.1, s.y - 0.1, SLOT_Z.y - 0.05, Vector3.FORWARD)
	# The face: silver over charcoal, their line a wave, both going down to the edge.
	var front := _plan(5.0)
	_slope(full, SEAM, full, 6.3, CHARCOAL, SILVER)
	_slope(full, 6.3, front, FACE, CHARCOAL, SILVER)
	var wave := _wave()
	var above := PackedVector2Array(wave)
	above.append_array([Vector2(96, 130), Vector2(-96, 130)])
	var below := PackedVector2Array(wave)
	below.append_array([Vector2(96, -20), Vector2(-96, -20)])
	slab_round(SILVER, Geometry2D.intersect_polygons(front, above)[0], WINDOW, 6.0, FACE)
	extrude(CHARCOAL, Geometry2D.intersect_polygons(front, below)[0], 6.0, FACE - 0.6)
	# The screen's frame slopes down to it.
	var o := [WINDOW.position, Vector2(WINDOW.end.x, WINDOW.position.y), WINDOW.end, Vector2(WINDOW.position.x, WINDOW.end.y)]
	var i := [LENS.position, Vector2(LENS.end.x, LENS.position.y), LENS.end, Vector2(LENS.position.x, LENS.end.y)]
	for k in 4:
		var l := (k + 1) % 4
		var a := Vector3(o[k].x, o[k].y, FACE)
		var b := Vector3(o[l].x, o[l].y, FACE)
		var c := Vector3(i[l].x, i[l].y, LENS_Z)
		var n := (b - a).cross(c - a).normalized()
		quad(FRAME, a, b, c, Vector3(i[k].x, i[k].y, LENS_Z), n if n.z > 0.0 else -n)
	face(HOLE, WINDOW.position.x, WINDOW.end.x, WINDOW.position.y, WINDOW.end.y, 6.5)
	# The wells of the pad and the keys.
	tube(TROUGH, Vector3(-65.2, 59.0, 9.0), Vector3.BACK, 15.0, FACE + 0.04 - 9.0, 24)
	tube(TROUGH, Vector3(56.9, 93.0, 9.0), Vector3.BACK, 4.3, FACE + 0.04 - 9.0, 14)
	_patch(TROUGH, _stadium(Vector2(58.2, 69.0), Vector2(74.8, 74.4), 6.1), FACE + 0.04)
	_patch(TROUGH, _stadium(Vector2(59.2, 53.8), Vector2(75.8, 59.1), 6.1), FACE + 0.04)
	_patch(TROUGH, _stadium(Vector2(54.6, 38.2), Vector2(87.0, 42.9), 3.3), FACE + 0.04)
	for row: Array in [[Vector2(-77.6, 98.7), Vector2(-54.4, 97.2), 9], [Vector2(-80.9, 96.9), Vector2(-55.0, 93.8), 10], [Vector2(-81.2, 94.6), Vector2(-55.6, 90.1), 10],
			[Vector2(-81.6, 92.3), Vector2(-56.3, 86.4), 10], [Vector2(-79.2, 89.3), Vector2(-57.0, 83.0), 9]]:
		for h in int(row[2]):
			var at := (row[0] as Vector2).lerp(row[1], float(h) / (int(row[2]) - 1))
			var r := 0.78 if h > 1 and h < int(row[2]) - 1 else 0.5
			_patch(HOLE, PackedVector2Array([at + Vector2(r, 0), at + Vector2(0, r), at - Vector2(r, 0), at - Vector2(0, r)]), FACE + 0.04)
	# The stylus' trough and the hood its blunt end lies under.
	_patch(HOLE, PackedVector2Array([Vector2(-22, 14.4), Vector2(-5, 14.2), Vector2(20, 15.0), Vector2(47, 17.3), Vector2(62.4, 19.4), Vector2(62.4, 20.6),
		Vector2(47, 22.7), Vector2(20, 25.0), Vector2(-5, 25.8), Vector2(-22, 25.6)]), FACE - 0.55)
	_turned(CHARCOAL, 20.0, FACE - 1.0, [Vector2(-54.5, 0.2), Vector2(-45.0, 3.2), Vector2(-34.0, 5.2), Vector2(-24.0, 6.0), Vector2(-17.9, 6.2), Vector2(-17.9, 4.95)], 14)
	# The jacks: DC IN in the top edge, the earphones' in the bottom one.
	box(MATTE, Vector3(-55.2, 109.0, -5.0), Vector3(-44.2, 111.5, 1.0))
	tube(HOLE, Vector3(-49.3, 110.0, -2.0), Vector3.UP, 1.9, 1.55, 12)
	tube(STEEL, Vector3(-49.3, 110.0, -2.0), Vector3.UP, 0.65, 1.6, 6)
	box(BACK, Vector3(-74.3, 108.0, -4.0), Vector3(-55.9, 111.6, 4.0))
	phones(Vector3(44.8, 0.0, 1.3), 0.5)
	# The back: its label and the coin cell's door, for show.
	face([SOLID, Color8(72, 76, 80)], -36.0, 21.0, 58.5, 86.5, BACK_Z - 0.05, Vector3.FORWARD)
	for foot: Vector2 in [Vector2(-82, 16), Vector2(76, 14), Vector2(-82, 99), Vector2(82, 99.5)]:
		tube(BACK, Vector3(foot.x, foot.y, BACK_Z), Vector3.FORWARD, 2.4, 0.8, 10)
	node("Shell", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	part("BackupDoor", "", Vector3(-70.9, 57.95, BACK_Z), func() -> void: box(BACK, Vector3(-86.6, 45.4, BACK_Z - 0.25), Vector3(-55.1, 70.6, BACK_Z + 0.5)))
	screen("", Vector3(LENS.get_center().x, LENS.get_center().y, LENS_Z), LENS.size.x, LENS.size.y, LCD)
	cover("BatteryDoor", "", Vector3(-23.75, 38.1, -10.1), Vector3(-83.2, 6.2, -11.35), Vector3(35.7, 37.8, BACK_Z - 0.03), _plain(BACK))
	_controls()
	# Two cells to a row, the rows opposite ways round.
	for c in 4:
		var right := c < 2
		node("BatteryAA%d" % (c + 1), "", [Vector3(7.95, 27.5, -1.9), Vector3(-50.65, 27.5, -1.9), Vector3(4.15, 11.3, -1.9), Vector3(-55.35, 11.3, -1.9)][c],
			Quaternion(-0.5, 0.5, -0.5, 0.5) if right else Quaternion(-0.5, -0.5, 0.5, 0.5))
	node("ScreenAnchor", "", Vector3(-0.1, 69.55, 8.25))
	node("CartAnchor1", "", Vector3(SLOT_X, 77.05, -4.4))
	node("CartAnchor2", "", Vector3(SLOT_X, 32.55, -4.4))
	node("DCInPort", "", Vector3(-49.3, 111.5, -2.0))
	node("EarphonePort", "", Vector3(44.8, 0.3, 1.3))
	node("StylusBay", "", Vector3(-38.0, 20.0, 10.4))


func _controls() -> void:
	part("DPad", "", Vector3(-65.2, 59.0, 6.0), func() -> void:
		tube(CAP, Vector3(-65.2, 59.0, 7.1), Vector3.BACK, 12.3, 7.5, 24)
		box(RIDGE, Vector3(-74.8, 55.95, 14.0), Vector3(-55.6, 62.05, 15.05), ["-z"])
		box(RIDGE, Vector3(-68.25, 49.4, 14.0), Vector3(-62.15, 68.6, 15.05), ["-z"])
		tube(PEN, Vector3(-65.2, 59.0, 14.5), Vector3.BACK, 2.9, 2.0, 12))
	for key: Array in [["Button_A", 58.2, 69.0], ["Button_B", 74.8, 74.4], ["Button_C", 59.2, 53.8], ["Button_D", 75.8, 59.1]]:
		part(key[0], "", Vector3(key[1], key[2], 10.2), func() -> void: tube(CAP, Vector3(key[1], key[2], 8.0), Vector3.BACK, 4.9, 4.2, 18))
	part("Button_Power", "", Vector3(56.9, 93.0, 9.9), func() -> void: tube(TEAL, Vector3(56.9, 93.0, 8.0), Vector3.BACK, 2.9, 4.0, 14))
	for bar: Array in [["Button_Menu", 58.1, 38.8], ["Button_Sound", 70.6, 40.9], ["Button_Pause", 83.1, 42.2]]:
		var at := Vector2(bar[1], bar[2])
		part(bar[0], "", Vector3(at.x, at.y, 10.9), func() -> void:
			extrude(TEAL, _stadium(at - Vector2(4.1, 0.6), at + Vector2(4.1, 0.6), 1.6, 5), 9.0, 12.0))
	part("Stylus", "", Vector3(0.0, 20.0, 10.4), func() -> void:
		_turned(PEN, 20.0, 10.4, [Vector2(-38.0, 0.01), Vector2(-38.0, 2.2), Vector2(-36.5, 2.9), Vector2(-20.0, 4.75), Vector2(-10.0, 4.9), Vector2(5.0, 4.8),
			Vector2(20.0, 4.2), Vector2(35.0, 3.1), Vector2(46.0, 2.1), Vector2(48.7, 0.6), Vector2(48.7, 0.01)], 14))
	# A little larger than the real wheels: their rims show in the plain side, which has no dish for a finger.
	wheel("ContrastWheel", "", Vector3(-83.9, 95.2, -3.0), 11.0, 3.0)
	wheel("VolumeWheel", "", Vector3(-84.69, 78.4, -3.0), 11.0, 3.0)
