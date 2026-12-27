## AmigaVgaAdapterBody -- Commodore's 390682-01 video adapter, built (UnitBody).
##
## RetroXR-models commodore/amiga/vga-adapter's params.py and GLB frame (mm, Y up out of the marked
## face; the DB-23's mouth +Z, the HD-15's -Z, the origin where the computer's male shell's rim
## stops): a T-shaped plated shell, 52.7 across the DB-23's end and 33.5 behind it, with a sunk
## panel and three ridges on its face, two thumbscrews toward the computer and two hex posts toward
## the monitor. VgaAnchor is the HD-15's face.
class_name AmigaVgaAdapterBody
extends UnitBody

const TOP := 8.25
const FOOT := -12.9


func _build() -> void:
	# Centred on the GLB's bounds (x -27.02..27.02, y -13.27..8.62, z -57.44..5.6).
	offset_mm = Vector3(0.0, 2.325, 25.92)
	var plate := [METAL, Color8(204, 202, 200)]
	var grained := [METAL, Color8(186, 184, 180)]
	var black := [SOLID, Color8(22, 22, 22)]
	var hole := [CAVITY, Color8(4, 4, 4)]
	var arm := UnitBody.rrect(-27.02, 27.02, -23.6, -0.01, [1.6, 1.6, 1.6, 1.6], 2)
	var stem := UnitBody.rrect(-17.385, 17.385, -51.86, -22.0, [1.6, 1.6, 1.6, 1.6], 2)
	for plan: PackedVector2Array in [arm, stem]:
		loft(plate, plan, [Vector2(FOOT, 1.7), Vector2(FOOT + 1.2, 0.6), Vector2(0.0, 0.0), Vector2(TOP - 1.2, 0.6), Vector2(TOP, 1.7)], Callable(), true, true)
	# The marked face: its grain, the panel with the C= and the number, three ridges.
	top(grained, -25.0, 25.0, -21.6, -1.4, TOP + 0.02)
	top(grained, -15.4, 15.4, -50.3, -21.6, TOP + 0.02)
	top(plate, -20.0, 20.36, -13.97, -2.82, TOP + 0.04)
	top(black, 11.0, 17.0, -10.6, -6.2, TOP + 0.05)
	for i in 9:
		var x := 7.1 - 3.22 * float(i)
		top(grained, x - 1.0, x + 1.0, -10.4, -6.4, TOP + 0.06)
	for z: float in [-41.95, -45.02, -48.07]:
		box(plate, Vector3(-9.7, TOP, z - 0.57), Vector3(9.7, TOP + 0.37, z + 0.57))
		box(plate, Vector3(-9.7, FOOT - 0.37, z - 0.57), Vector3(9.7, FOOT, z + 0.57))
	tube(black, Vector3(0.0, TOP - 0.4, -18.81), Vector3.UP, 3.3, 0.45, 6)
	# The DB-23: its flange, the shell's rim and the insert; the thumbscrews' studs and knobs.
	box(plate, Vector3(-25.1, -6.25, -1.57), Vector3(25.1, 6.25, -0.77))
	box(plate, Vector3(-19.4, -4.1, -0.8), Vector3(19.4, 4.1, 5.4))
	face(black, -18.6, 18.6, -3.5, 3.5, 5.6)
	for i in 23:
		var upper := i < 12
		var x := (float(i) - 5.5) * 2.77 if upper else (float(i) - 17.0) * 2.77
		var y := 1.42 if upper else -1.42
		face(hole, x - 0.55, x + 0.55, y - 0.55, y + 0.55, 5.62)
	for s: float in [-1.0, 1.0]:
		tube(plate, Vector3(22.135 * s, 0.0, -0.8), Vector3.BACK, 1.4, 2.7, 8)
		tube(grained, Vector3(22.135 * s, 0.0, -23.0), Vector3.FORWARD, 2.55, 4.6, 14)
	# The HD-15, looking back, and its posts.
	box(plate, Vector3(-15.4, -6.27, -51.87), Vector3(15.4, 6.27, -51.07))
	box(plate, Vector3(-8.4, -4.1, -57.24), Vector3(8.4, 4.1, -51.8))
	face(black, -7.8, 7.8, -3.5, 3.5, -57.42, Vector3.FORWARD)
	for row in 3:
		for i in 5:
			var x := (float(i) - 2.0) * 2.286 + (1.143 if row == 1 else 0.0) - 0.5
			var y := (1.0 - float(row)) * 1.981
			face(hole, x - 0.45, x + 0.45, y - 0.45, y + 0.45, -57.44, Vector3.FORWARD)
	for s: float in [-1.0, 1.0]:
		tube(plate, Vector3(12.495 * s, 0.0, -51.8), Vector3.FORWARD, 2.6, 4.8, 6)
	node("Adapter", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	node("VgaAnchor", "", Vector3(0.0, 0.0, -57.44))
