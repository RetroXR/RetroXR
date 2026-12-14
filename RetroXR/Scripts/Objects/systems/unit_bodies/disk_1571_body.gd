## Disk1571Body -- the Commodore 1571 disk drive, built (UnitBody).
##
## The C128's double-sided drive at its real 216 x 76 x 346 mm, laid out from RetroXR-models
## commodore/c128/disk-drive-1571 (MEASUREMENTS.md; the GLB frame: Y up from the table, +Z the
## front, the front face at z 173): four feet, the tapered skirt under the upper case (its
## corners R3, its top edges rolled R5), the cover joint at 53, the twelve vent grooves across
## the top's back half. In front: the parting band with the slot (138 wide) in it, the finger
## channel down the middle, the POWER and DRIVE lamps (DriveLED, the one the unit lights), the
## C= square and the name plate, and the turn lever (LeverPivot: drawn open, along the upper
## half over the slot; closed it turns a quarter clockwise as seen from the front, about +Z,
## to hang down across it). At the back: the C14 inlet (PowerInletAnchor), the rocker
## (PowerSwitchPivot), the two serial sockets (Serial1Anchor, where the cord leaves) and the
## device switches. A seated disk's place is DiskAnchor, the GLB's own transform.
class_name Disk1571Body
extends UnitBody

const TOP := 76.0
const FRONT := 173.0
const BACK := -173.0
## The upper case's floor, over the skirt.
const CASE_Y := 20.0


func _build() -> void:
	# The GLB's bounds run z -174.25 .. 179.5 (the lever's grip stands proud of the front):
	# the unit's box is centred on that.
	offset_mm = Vector3(0.0, -TOP * 0.5, -2.625)
	var case_c := [SOLID, Color8(204, 200, 186)]
	var shade := [SOLID, Color8(184, 180, 166)]
	var groove := [SOLID, Color8(170, 166, 152)]
	var seam := [SOLID, Color8(96, 92, 84)]
	var black := [SOLID, Color8(24, 24, 24)]
	var cavity := [CAVITY, Color8(6, 6, 6)]
	var plate := [METAL, Color8(150, 150, 146)]

	# The skirt, a tray tapering in 8 to its foot (its corners rounder than that, so the
	# inset stays a plan), and the upper case over it, its top edges rolled (the corners'
	# R3 drawn R5, which the R5 roll needs).
	loft(case_c, UnitBody.rrect(-88.0, 88.0, -172.5, 171.0, [8.5, 8.5, 8.5, 8.5], 2),
		[Vector2(4.0, 8.0), Vector2(CASE_Y, 0.0)], Callable(), true, false)
	var plan := UnitBody.rrect(-108.0, 108.0, BACK, FRONT, [5.0, 5.0, 5.0, 5.0], 2)
	loft(case_c, plan,
		[Vector2(CASE_Y, 0.0), Vector2(71.0, 0.0), Vector2(73.6, 0.9), Vector2(75.3, 2.4), Vector2(TOP, 4.6)])
	# The cover joint round the sides and the back (the front is the bezel's band).
	loft(seam, plan,
		[Vector2(52.7, -0.06), Vector2(53.3, -0.06)],
		func(mid: Vector2, _a: float, _b: float) -> bool: return mid.y > FRONT - 1.0, false, false)
	for fx: float in [-70.0, 70.0]:
		for fz: float in [143.0, -143.0]:
			tube(black, Vector3(fx, 0.0, fz), Vector3.UP, 8.0, 4.0, 10)

	# The top: twelve grooves across its back half, ending 10 in from the long edges.
	for i in 12:
		var z := FRONT - 247.0 - 5.4545 * i
		top(groove, -98.0, 98.0, z - 1.2, z + 1.2, TOP + 0.02)

	# The front. The parting band, set in, the right half's 1.5 lower; the slot in it.
	var fz := FRONT + 0.02
	face(shade, -108.0, 12.0, 52.0, 56.3, fz)
	face(shade, 43.0, 108.0, 50.7, 54.0, fz)
	face(cavity, -53.0, 85.0, 51.1, 54.9, fz + 0.02)
	# The finger channel down the middle, its ramp lit a little lighter.
	face(shade, 12.0, 43.0, 56.3, TOP - 5.0, fz)
	face(groove, 12.0, 43.0, CASE_Y, 50.6, fz)
	# The C= square (its mark not drawn) and the name plate.
	face(shade, 87.0, 99.5, 58.5, 71.0, fz + 0.01)
	box(plate, Vector3(53.1, 30.2, FRONT - 0.1), Vector3(98.5, 38.8, FRONT + 0.15), ["-z"])
	node("Body", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	_back(black, cavity, plate)
	node("Rear", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	_lever()

	# The two lamps in the band: POWER green (steady), DRIVE red (the unit's activity lamp).
	box([UnitBody.lamp(Color8(30, 120, 40)), Color.WHITE], Vector3(-97.2, 52.3, FRONT), Vector3(-81.4, 55.3, FRONT + 0.7), ["-z"])
	node("PowerLED", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	box([UnitBody.lamp(Color8(120, 22, 20)), Color.WHITE], Vector3(-76.3, 52.3, FRONT), Vector3(-60.7, 55.3, FRONT + 0.7), ["-z"])
	node("DriveLED", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	# The rocker, drawn off, in its bezel on the back.
	var rocker := Vector3(40.0, 58.0, -167.0)
	_at = rocker
	box([GLOSS, Color8(22, 22, 22)], rocker + Vector3(-5.0, -9.0, -6.0), rocker + Vector3(5.0, 9.0, -3.0))
	node("PowerSwitchPivot", "", rocker)
	node("PowerSwitch", "PowerSwitchPivot", rocker, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO

	# A seated disk's middle (the GLB's DiskAnchor: label up, slid in along -Z), the serial
	# sockets' mouths (the cord leaves the first along -Z) and the inlet's mouth.
	node("DiskAnchor", "", Vector3(16.0, 53.0, 103.35), Quaternion(0.0, 0.70711, 0.70711, 0.0))
	node("Serial1Anchor", "", Vector3(78.0, 29.0, -170.5))
	node("Serial2Anchor", "", Vector3(50.0, 29.0, -170.5))
	node("PowerInletAnchor", "", Vector3(76.0, 58.0, -173.3))


## The back: the inlet's frame and recess, the rocker's bezel, the two DIN sockets in their
## rings and the device switches' window.
func _back(black: Array, cavity: Array, metal: Array) -> void:
	var back := BACK
	box(black, Vector3(61.0, 47.0, back - 0.3), Vector3(91.0, 69.0, back), ["+z"])
	face(cavity, 63.8, 88.2, 49.8, 66.2, back - 0.32, Vector3.FORWARD)
	box(black, Vector3(33.0, 45.0, back - 0.3), Vector3(47.0, 71.0, back), ["+z"])
	face(cavity, 34.75, 45.25, 48.0, 68.0, back - 0.32, Vector3.FORWARD)
	for sx: float in [78.0, 50.0]:
		tube(black, Vector3(sx, 29.0, back), Vector3.FORWARD, 8.7, 0.3, 14)
		tube(metal, Vector3(sx, 29.0, back - 0.3), Vector3.FORWARD, 7.5, 0.05, 14)
		face(cavity, sx - 4.4, sx + 4.4, 25.0, 33.0, back - 0.4, Vector3.FORWARD)
	box(black, Vector3(21.0, 21.0, back - 0.1), Vector3(31.0, 28.0, back), ["+z"])
	for dx: float in [24.0, 28.0]:
		box([SOLID, Color8(230, 230, 226)], Vector3(dx - 0.8, 24.5, back - 1.1), Vector3(dx + 0.8, 26.9, back - 0.1), ["+z"])


## The turn lever, drawn open: a slim bar from the pivot along +X standing 1 off the face, its
## round-ended grip at the free end 2 further forward.
func _lever() -> void:
	var pivot := Vector3(-19.0, 65.5, FRONT)
	_at = pivot
	var lever := [GLOSS, Color8(52, 50, 48)]
	box(lever, pivot + Vector3(-4.4, -4.4, 1.0), pivot + Vector3(26.0, 4.4, 4.5))
	tube(lever, pivot + Vector3(0.0, 0.0, 1.0), Vector3.BACK, 4.4, 3.5, 12)
	box(lever, pivot + Vector3(17.7, -4.7, 4.5), pivot + Vector3(30.3, 4.7, 6.5))
	tube(lever, pivot + Vector3(30.3, 0.0, 4.5), Vector3.BACK, 4.7, 2.0, 12)
	node("LeverPivot", "", pivot)
	node("Lever", "LeverPivot", pivot, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO
