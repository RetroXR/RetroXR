## Amiga1010Body -- the Commodore Amiga 1010 external 3.5-inch floppy drive, built (UnitBody).
##
## The drive at its real 155.6 x 69.8 x 225.4 mm, laid out from RetroXR-models
## commodore/amiga/floppy-drive (README's node list; the GLB frame: Y up from the table, +Z
## the front, the front face at z 110.45): a plain cream box with its top edges rolled, the
## seam low round the sides, four feet. In front: the slot across the face with the dust
## flap's wider opening in its middle (DiskFlapPivot, inside the slot: drawn shut, not
## swung), the channel down from it, the badge square at top left, the EJECT button under
## the slot's right half (EjectPivot/EjectButton, pressed 1.5 straight in) and the BUSY lamp
## low at the right (BusyLED, the one the unit lights). At the back: the DB-23 pass-through
## socket (PassThroughAnchor, a plug goes in along +Z: drawn, no second drive chains on it),
## the cord's square grommet (CordExit, where the lead leaves along -Z) and the vent slots
## along the top. A seated disk's place is DiskAnchor, the GLB's own transform (label up,
## shutter first along -Z).
class_name Amiga1010Body
extends UnitBody

const TOP := 69.8
const FRONT := 110.45
const BACK := -114.95
const HALF_W := 77.8


func _build() -> void:
	# Centred on the GLB's bounds (x +-77.8, y 0..69.8, z -114.95..110.45).
	offset_mm = Vector3(0.0, -TOP * 0.5, 2.25)
	var case_c := [SOLID, Color8(214, 205, 189)]
	var shade := [SOLID, Color8(196, 187, 171)]
	var seam := [SOLID, Color8(120, 114, 102)]
	var black := [SOLID, Color8(22, 22, 22)]
	var cavity := [CAVITY, Color8(6, 6, 6)]
	var metal := [METAL, Color8(170, 172, 174)]

	# The case: square in plan with small corners, its top edges rolled; the seam 9 up.
	var plan := UnitBody.rrect(-HALF_W, HALF_W, BACK, FRONT, [2.5, 2.5, 2.5, 2.5], 2)
	loft(case_c, plan, [Vector2(2.0, 0.6), Vector2(3.0, 0.0), Vector2(TOP - 3.0, 0.0),
		Vector2(TOP - 0.8, 0.9), Vector2(TOP, 3.0)], Callable(), true, true)
	loft(seam, plan, [Vector2(8.6, -0.06), Vector2(9.4, -0.06)], Callable(), false, false)
	for at: Vector2 in [Vector2(-62.0, 98.0), Vector2(62.0, 98.0), Vector2(-62.0, -102.0), Vector2(62.0, -102.0)]:
		tube(black, Vector3(at.x, 2.0, at.y), Vector3.DOWN, 4.0, 2.0, 10)

	var fz := FRONT + 0.02
	# The slot, and the flap's taller opening in its middle (its shut flap a shade in it).
	face(black, -52.0, 50.0, 42.6, 46.0, fz)
	face(cavity, -51.0, 49.0, 43.2, 45.4, fz + 0.02)
	face(black, -18.0, 16.0, 41.2, 47.6, fz + 0.01)
	face([SOLID, Color8(40, 40, 40)], -17.0, 15.0, 41.8, 47.0, fz + 0.03)
	# The channel down from the slot, the badge square, a line under the eject button.
	face(seam, -24.6, -23.8, 9.4, 41.2, fz)
	face(shade, -70.0, -60.0, 55.0, 65.0, fz)
	face(seam, -30.0, 66.0, 18.0, 18.6, fz)
	# The eject button's well.
	face(cavity, 32.6, 45.6, 25.3, 31.3, fz + 0.01)
	node("Body", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	_back(black, cavity, metal, shade)
	node("Rear", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	# EJECT: a cream bar 12 x 5 standing 2.5 out of its well.
	var eject := Vector3(39.1, 28.3, FRONT)
	_at = eject
	box([GLOSS, Color8(226, 218, 196)], eject + Vector3(-6.0, -2.5, -1.0), eject + Vector3(6.0, 2.5, 2.5))
	node("EjectPivot", "", eject)
	node("EjectButton", "EjectPivot", eject, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO

	# The BUSY lamp: a red lens 6 x 1.2, low at the right.
	box([UnitBody.lamp(Color8(110, 22, 24)), Color.WHITE], Vector3(54.0, 12.4, FRONT - 0.6), Vector3(60.0, 13.6, FRONT + 0.2), ["-z"])
	node("BusyLED", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	# The flap's hinge inside the slot (shut; a mod's model may swing its DiskFlap 0..80
	# degrees about +X), the disk's seat, and the two rear anchors.
	node("DiskFlapPivot", "", Vector3(0.0, 48.4, 93.55))
	node("DiskAnchor", "", Vector3(-0.3, 43.9, 55.45), Quaternion(-0.70711, 0.0, 0.0, 0.70711))
	node("PassThroughAnchor", "", Vector3(28.5, 15.6, -109.12))
	node("CordExit", "", Vector3(-24.7, 28.0, -114.35))


## The back: the DB-23 in its metal shell, the cord's grommet and the vent slots.
func _back(black: Array, cavity: Array, metal: Array, shade: Array) -> void:
	var bz := BACK - 0.02
	var n := Vector3.FORWARD
	# DB-23: a shell 47 x 12 with its D-shaped mouth (a trapezoid, wide side up).
	face(metal, 28.5 - 23.5, 28.5 + 23.5, 15.6 - 6.0, 15.6 + 6.0, bz, n)
	face(cavity, 28.5 - 19.0, 28.5 + 19.0, 15.6 - 3.0, 15.6 + 3.6, bz - 0.02, n)
	for s: float in [-1.0, 1.0]:
		tube(metal, Vector3(28.5 + 21.0 * s, 15.6, BACK), Vector3.FORWARD, 1.6, 0.6, 8)
	# The cord's grommet: a square boss 11 x 11 standing 4 out, the cord's hole in it.
	box(shade, Vector3(-30.2, 22.5, BACK - 4.0), Vector3(-19.2, 33.5, BACK))
	tube(black, Vector3(-24.7, 28.0, BACK - 4.0), Vector3.FORWARD, 2.8, 0.1, 10)
	# The vent slots high on the back.
	for i in 14:
		var x := -52.0 + 8.0 * i
		face(cavity, x - 1.2, x + 1.2, 58.0, 64.0, bz, n)
