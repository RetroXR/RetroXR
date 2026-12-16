## DiskDriveBody -- the Commodore 1541 disk drive, built (UnitBody).
##
## The drive at its real 200 x 97 x 374 mm, laid out from RetroXR-models
## commodore/c64/disk-drive (params.py; the GLB frame: Y up from the table, +Z the front):
## the case rounded R7 on its feet, the cover's joint, the 23 vent grooves and the logo
## plaque on the top; at the back the inlet boss with its C14 inlet (PowerInletAnchor),
## the fuse holder, the rocker switch, the two serial sockets (Serial1Anchor, where the
## cord leaves) and the foil labels; in front the green power lamp and the drive's own
## front, with a seated disk's place (DiskAnchor) and the red activity lamp (ActivityLED).
##
## Two editions:
## - the brown-beige 1541 (1983-86): the dark taupe nameplate with its rainbow band, the
##   brown bezel with its slot, the finger cutout and the Newtronics turn lever on its
##   plinth (LeverPivot: open it lies along the top of the slot, closed it turns a
##   quarter down across it, about +Z);
## - the early off-white VIC-1541 (`vic`): the black nameplate and the black Alps bezel
##   in two planes, and its two-part door in a pocket through the bezel: the bar on its
##   pins (LeverPivot, raised 2.7 clear of the slot when open, pulled down shut) and the
##   flap under it (FlapPivot, drawn open: swung back 32 degrees about +X into the pocket,
##   under a disk's path; closed it stands upright).
class_name DiskDriveBody
extends UnitBody

const TOP := 97.0
const FRONT := 187.0
## The VIC-1541's door pocket through its bezel and into the case: x, and y (GLB).
const POCKET_X := 23.0
const POCKET_Y := Vector2(13.5, 42.9)
const POCKET_BACK := 174.0

var vic := false


func _init(vic20: bool) -> void:
	vic = vic20


func _build() -> void:
	offset_mm = Vector3(0.0, -TOP * 0.5, 0.0)
	var case_c := [SOLID, Color8(221, 217, 197) if vic else Color8(199, 191, 171)]
	var groove := [SOLID, Color8(196, 192, 172) if vic else Color8(176, 168, 149)]
	var seam := [SOLID, Color8(70, 68, 64)]
	var black := [SOLID, Color8(24, 24, 24)]
	var cavity := [CAVITY, Color8(6, 6, 6)]
	var silver := [METAL, Color8(178, 178, 172)]

	# The case, on its feet 2.5 up; the VIC-1541's is cut through where its door's pocket is.
	var plan := UnitBody.rrect(-100.0, 100.0, -FRONT, FRONT, [7.0, 7.0, 7.0, 7.0], 3,
		[POCKET_X, -POCKET_X] if vic else [])
	var rings := [Vector2(2.5, 0.0), Vector2(POCKET_Y.x, 0.0), Vector2(POCKET_Y.y, 0.0), Vector2(90.5, 0.0),
		Vector2(95.1, 1.9), Vector2(TOP, 6.5)]
	var pocket := func(mid: Vector2, y0: float, y1: float) -> bool:
		return vic and mid.y > FRONT - 1.0 and absf(mid.x) < POCKET_X and y0 >= POCKET_Y.x - 0.01 and y1 <= POCKET_Y.y + 0.01
	loft(case_c, plan, rings, pocket)
	var seam_y := 35.8 if vic else 42.5
	var bezel_x := Vector2(-76.0, 76.0) if vic else Vector2(-72.0, 80.0)
	loft(seam, plan, [Vector2(seam_y - 0.3, -0.06), Vector2(seam_y + 0.3, -0.06)],
		func(mid: Vector2, _a: float, _b: float) -> bool: return mid.y > FRONT - 1.0 and mid.x > bezel_x.x and mid.x < bezel_x.y,
		false, false)
	for fx: float in [-75.0, 75.0]:
		for fz: float in [-167.0, 167.0]:
			tube(black, Vector3(fx, 0.0, fz), Vector3.UP, 7.5, 2.5, 10)

	# The top: 23 grooves across its back half, and the logo plaque (its C= not drawn).
	for i in 23:
		var z := FRONT - 267.0 - 4.0 * i
		top(groove, -93.0, 93.0, z - 1.0, z + 1.0, TOP + 0.02)
	top(groove, -17.0, 9.0, -57.5, -32.5, TOP + 0.02)

	_back(black, cavity, silver, case_c)
	if vic:
		_vic_front(black, cavity)
	else:
		_c64_front(black, cavity)

	# The green power lamp left of the bezel, in its dark ring.
	var pl := Vector3(-85.0, 19.5, FRONT) if vic else Vector3(-84.0, 24.5, FRONT)
	tube(black, pl, Vector3.BACK, 3.4 if vic else 4.75, 0.6, 12)
	tube([GLOSS, Color8(28, 57, 35)], pl, Vector3.BACK, 2.5 if vic else 2.75, 0.8, 10)
	node("Body", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	_door()

	# The red activity lamp, its own mesh so the unit can light it.
	var led := [UnitBody.lamp(Color8(120, 22, 20)), Color.WHITE]
	if vic:
		tube(led, Vector3(-50.5, 18.0, 190.4), Vector3.BACK, 1.5, 0.3, 10)
	else:
		box(led, Vector3(-38.6, 18.8, 189.3), Vector3(-32.0, 20.8, 189.6), ["-z"])
	node("ActivityLED", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	# A seated disk's middle (label up, slid in along -Z), the serial sockets' mouths
	# (the cable's ends go in either), the inlet's mouth.
	node("DiskAnchor", "", Vector3(0.3, 35.7, 118.9) if vic else Vector3(5.0, 43.5, 118.9),
		Quaternion(0.0, 0.70711, 0.70711, 0.0))
	# The DINs' mouths as drawn (UnitBody.serial_din), 1.7 out of the back; the model's are
	# 2.5 in, in its holes.
	node("Serial1Anchor", "", Vector3(-30.0, 79.5, -FRONT - 0.3 - SERIAL_DIN_PROUD))
	node("Serial2Anchor", "", Vector3(-50.0, 79.5, -FRONT - 0.3 - SERIAL_DIN_PROUD))
	node("PowerInletAnchor", "", Vector3(16.5, 28.8 if vic else 35.0, -191.2))


## The back: the raised inlet boss and its C14 inlet, the fuse holder, the rocker switch
## in its window, the two serial sockets and the foil labels.
func _back(black: Array, cavity: Array, silver: Array, case_c: Array) -> void:
	var back := -FRONT
	var boss := Vector2(10.9, 46.1) if vic else Vector2(19.5, 51.5)
	box(case_c, Vector3(-11.0, boss.x, back - 4.0), Vector3(45.5, boss.y, back), ["+z"])
	var inlet_y := 28.8 if vic else 35.0
	box(black, Vector3(2.0, inlet_y - 10.5, back - 4.2), Vector3(31.0, inlet_y + 10.5, back - 4.0), ["+z"])
	face(cavity, 4.3, 28.7, inlet_y - 8.2, inlet_y + 8.2, back - 4.22, Vector3.FORWARD)
	var fuse := Vector3(-30.0, 35.2 if vic else 41.5, back)
	tube(black, fuse, Vector3.FORWARD, 11.0, 1.5, 12)
	tube(black, fuse, Vector3.FORWARD, 8.25, 10.0, 12)
	box(black, Vector3(51.5, 21.1, back - 0.2), Vector3(67.5, 55.1, back), ["+z"])
	box(black, Vector3(53.8, 27.4, back - 2.6), Vector3(65.2, 47.5, back - 0.2), ["+z"])
	# The two serial DINs in their black rings (UnitBody.serial_din: their mouths are the anchors).
	for sx: float in [-30.0, -50.0]:
		tube(black, Vector3(sx, 79.5, back), Vector3.FORWARD, 8.75, 0.3, 14)
		serial_din(sx, 79.5, back - 0.3)
	var warning := Vector2(36.8, 56.8) if vic else Vector2(44.5, 64.5)
	for r: Array in [[-11.0, 38.0, 53.5, 89.5], [44.0, 92.0, 59.5, 79.5], [-92.0, -45.0, warning.x, warning.y],
			[-92.0, -46.0, 18.5, 39.5]]:
		box(silver, Vector3(r[0], r[2], back - 0.2), Vector3(r[1], r[3], back), ["+z"])


## The brown-beige 1541's front: the taupe nameplate and its rainbow, the brown bezel, the
## slot with its square left end and its entry funnel, the finger cutout and its door face,
## the strip under the knob, the plinth the lever turns on.
func _c64_front(_black: Array, cavity: Array) -> void:
	box([SOLID, Color8(112, 98, 90)], Vector3(-91.0, 67.5, FRONT - 0.1), Vector3(93.0, 88.5, FRONT + 0.15), ["-z"])
	var stripes := [Color8(226, 46, 42), Color8(240, 132, 38), Color8(244, 214, 48), Color8(72, 178, 70), Color8(50, 130, 220)]
	for i in 5:
		var y := 86.0 - 3.85 * i
		box([SOLID, stripes[i]], Vector3(-18.0, y - 0.85, FRONT + 0.15), Vector3(28.0, y + 0.85, FRONT + 0.25), ["-z"])
	var bezel := [SOLID, Color8(92, 77, 70)]
	var bz := FRONT + 1.5
	box(bezel, Vector3(-72.0, 12.5, FRONT - 0.1), Vector3(80.0, 63.5, bz), ["-z"])
	face([SOLID, Color8(70, 58, 52)], -66.0, -38.5, 38.3, 48.7, bz + 0.02)
	face([SOLID, Color8(70, 58, 52)], 47.3, 77.0, 40.5, 46.5, bz + 0.02)
	face([SOLID, Color8(58, 48, 43)], 6.7, 47.3, 19.2, 56.2, bz + 0.01)
	quad([SOLID, Color8(84, 70, 63)], Vector3(6.7, 19.2, bz + 0.03), Vector3(47.3, 19.2, bz + 0.03),
		Vector3(38.7, 53.5, bz + 0.03), Vector3(16.0, 53.5, bz + 0.03), Vector3.BACK)
	face(cavity, -66.0, 77.0, 41.7, 45.3, bz + 0.05)
	box(bezel, Vector3(-38.7, 18.5, bz), Vector3(-30.7, 38.3, bz + 0.8), ["-z"])
	box(bezel, Vector3(-38.0, 45.7, bz), Vector3(6.5, 58.5, bz + 2.5), ["-z"])


## The VIC-1541's front: the black nameplate; the Alps bezel's lower panel 3 proud and its
## band 5.5 proud over the slot, both cut by the door's pocket; the slot either side of it.
func _vic_front(black: Array, cavity: Array) -> void:
	box([SOLID, Color8(22, 22, 22)], Vector3(-95.0, 61.0, FRONT - 0.1), Vector3(95.0, 82.0, FRONT + 0.15), ["-z"])
	var bezel := [SOLID, Color8(30, 30, 31)]
	var panel := FRONT + 3.0
	var band := FRONT + 5.5
	var slot := Vector2(32.5, 39.9)
	box(bezel, Vector3(-76.0, 6.0, FRONT - 0.1), Vector3(-POCKET_X, slot.x, panel), ["-z"])
	box(bezel, Vector3(POCKET_X, 6.0, FRONT - 0.1), Vector3(76.0, slot.x, panel), ["-z"])
	box(bezel, Vector3(-POCKET_X, 6.0, FRONT - 0.1), Vector3(POCKET_X, POCKET_Y.x, panel), ["-z", "-x", "+x"])
	box(bezel, Vector3(-76.0, slot.x, FRONT - 0.1), Vector3(-69.5, slot.y, panel), ["-z", "-y"])
	box(bezel, Vector3(70.0, slot.x, FRONT - 0.1), Vector3(76.0, slot.y, panel), ["-z", "-y"])
	face(cavity, -69.5, -POCKET_X, slot.x, slot.y, FRONT + 0.05)
	face(cavity, POCKET_X, 70.0, slot.x, slot.y, FRONT + 0.05)
	box(bezel, Vector3(-77.0, POCKET_Y.y, FRONT - 0.1), Vector3(77.0, 56.0, band), ["-z"])
	box(bezel, Vector3(-77.0, slot.y, FRONT - 0.1), Vector3(-POCKET_X, POCKET_Y.y, band), ["-z", "+y"])
	box(bezel, Vector3(POCKET_X, slot.y, FRONT - 0.1), Vector3(77.0, POCKET_Y.y, band), ["-z", "+y"])
	# The pocket the door is in, unlit black behind it.
	face(cavity, -POCKET_X, POCKET_X, POCKET_Y.x, POCKET_Y.y, POCKET_BACK)
	top(cavity, -POCKET_X, POCKET_X, POCKET_BACK, FRONT, POCKET_Y.x)
	top(cavity, -POCKET_X, POCKET_X, POCKET_BACK, FRONT, POCKET_Y.y, Vector3.DOWN)
	quad(cavity, Vector3(-POCKET_X, POCKET_Y.x, POCKET_BACK), Vector3(-POCKET_X, POCKET_Y.y, POCKET_BACK),
		Vector3(-POCKET_X, POCKET_Y.y, FRONT), Vector3(-POCKET_X, POCKET_Y.x, FRONT), Vector3.RIGHT)
	quad(cavity, Vector3(POCKET_X, POCKET_Y.x, POCKET_BACK), Vector3(POCKET_X, POCKET_Y.y, POCKET_BACK),
		Vector3(POCKET_X, POCKET_Y.y, FRONT), Vector3(POCKET_X, POCKET_Y.x, FRONT), Vector3.LEFT)
	# The activity lamp's black ring on the lower panel.
	tube(black, Vector3(-50.5, 18.0, panel), Vector3.BACK, 2.4, 0.4, 12)


## The door. The 1541's turn lever: the knob on its shaft and the flat paddle along the
## top of the slot. The VIC-1541's bar (a rounded rod on two pins) and its flap, drawn open.
func _door() -> void:
	if not vic:
		var pivot := Vector3(-26.0, 55.5, 191.0)
		_at = pivot
		var knob := [GLOSS, Color8(81, 68, 62)]
		tube(knob, pivot + Vector3(0.0, 0.0, -2.5), Vector3.BACK, 5.5, 12.5, 14)
		tube(knob, pivot, Vector3.BACK, 8.0, 1.0, 14)
		box(knob, pivot + Vector3(0.0, -5.0, 0.0), pivot + Vector3(35.0, 0.0, 7.5))
		node("LeverPivot", "", pivot)
		node("Lever", "LeverPivot", pivot, Quaternion.IDENTITY, true)
		_at = Vector3.ZERO
		return
	var door := [GLOSS, Color8(14, 14, 14)]
	var bar := Vector3(0.0, 41.6, 188.0)
	_at = bar
	box(door, bar + Vector3(-22.7, -4.4, -2.0), bar + Vector3(22.7, 1.1, 1.75))
	tube(door, bar + Vector3(-22.7, -1.65, 1.75), Vector3.RIGHT, 2.75, 45.4, 10)
	for s: float in [-1.0, 1.0]:
		tube([METAL, Color8(171, 171, 165)], bar + Vector3(22.7 * s, -1.0, 0.0), Vector3.RIGHT * s, 0.7, 0.8, 6)
	node("LeverPivot", "", bar)
	node("Lever", "LeverPivot", bar, Quaternion.IDENTITY, true)
	# The flap, drawn as it hangs open: its closed shape (upright, its face 1.5 behind the
	# panel's, two small ridges and a ledge across it) turned 32 degrees back about its
	# top-back edge, which is the pivot, so no part of it rises into a disk's path.
	var flap := Vector3(0.0, 34.4, 186.0)
	_at = flap
	_xf = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(32.0)), Vector3.ZERO)
	box(door, flap + Vector3(-22.7, -20.6, 0.0), flap + Vector3(22.7, 0.0, 2.5))
	for ry: float in [-3.0, -8.0]:
		box(door, flap + Vector3(-22.7, ry - 0.25, 2.5), flap + Vector3(22.7, ry + 0.25, 2.8), ["-z"])
	box(door, flap + Vector3(-22.7, -13.4, 2.5), flap + Vector3(22.7, -12.4, 4.0), ["-z"])
	_xf = Transform3D.IDENTITY
	node("FlapPivot", "", flap)
	node("Flap", "FlapPivot", flap, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO
