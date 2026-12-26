## SonyHbd50Body -- the Sony HBD-50 3.5-inch disk drive, built (UnitBody).
##
## 160 x 67 x 245.5 mm, laid out from RetroXR-models sony/msx/disk-drive (params.py; Y up from the
## table, +Z the front, its face at z 122.75): a dark painted cover over a plastic front, the slot
## with its thumb notch in a black panel, the POWER and IN USE lamps, the eject button in its well
## (EjectButtonPivot), a grille in the top, and on the steel back the vents, the POWER switch
## (drawn), the two 34-way headers (ComputerAnchor takes the interface's plug, ExtDriveAnchor
## nothing) and the mains cord's bushing (PowerCordExit).
class_name SonyHbd50Body
extends UnitBody

const HALF_W := 80.0
const TOP := 67.0
const FRONT := 122.75
const BACK := -122.75
const EJECT := Vector3(50.7, 35.8, 128.3)
const COMPUTER := Vector3(36.0, 19.35, -120.55)
const EXT_DRIVE := Vector3(-35.65, 19.35, -120.55)
const CORD := Vector3(-1.7, 28.76, -128.7)


func _build() -> void:
	offset_mm = Vector3(0.0, -TOP * 0.5, 1.7)
	var cover := [SOLID, Color8(43, 43, 46)]
	var front := [SOLID, Color8(36, 36, 39)]
	var panel := [GLOSS, Color8(20, 20, 22)]
	var steel := [METAL, Color8(165, 167, 169)]
	var black := [SOLID, Color8(24, 24, 25)]
	var cavity := [CAVITY, Color8(5, 5, 5)]
	var upper := PackedVector2Array([Vector2(-HALF_W, 20.94), Vector2(HALF_W, 20.94), Vector2(HALF_W, TOP - 2.0),
		Vector2(HALF_W - 0.6, TOP - 0.6), Vector2(HALF_W - 2.0, TOP), Vector2(-HALF_W + 2.0, TOP), Vector2(-HALF_W + 0.6, TOP - 0.6), Vector2(-HALF_W, TOP - 2.0)])
	extrude(cover, upper, BACK + 1.0, FRONT - 24.4)
	extrude(front, upper, FRONT - 24.0, FRONT)
	extrude(black, PackedVector2Array([Vector2(-HALF_W + 0.8, 21.2), Vector2(HALF_W - 0.8, 21.2), Vector2(HALF_W - 0.8, TOP - 0.8), Vector2(-HALF_W + 0.8, TOP - 0.8)]),
		FRONT - 24.5, FRONT - 23.9)
	# The narrower lower block, the plate under it, the feet.
	box(front, Vector3(-HALF_W + 3.0, 4.0, BACK + 1.0), Vector3(HALF_W - 3.0, 20.94, FRONT - 1.5), ["+y"])
	for x: float in [-62.0, 62.0]:
		for z: float in [-96.0, 96.0]:
			tube(black, Vector3(x, 4.0, z), Vector3.DOWN, 7.0, 4.0, 12)
	# The top's grille: three by four groups of small square holes, the front middle one plain.
	for gx in 3:
		for gz in 4:
			if gx == 1 and gz == 3:
				continue
			var x0 := -73.0 + 50.0 * float(gx)
			var z0 := -108.0 + 48.0 * float(gz)
			for i in 9:
				for j in 7:
					top(cavity, x0 + 4.84 * i, x0 + 4.84 * i + 3.12, z0 + 4.84 * j, z0 + 4.84 * j + 3.12, TOP + 0.03)
	# The front: the panel, the slot and its notch, the groove, the button's well.
	var fz := FRONT + 0.02
	face(panel, -41.77, 74.57, 30.56, 63.73, fz)
	face([SOLID, Color8(52, 52, 56)], -16.5, 37.8, 35.1, 60.9, fz + 0.03)
	face(cavity, -35.6, 56.73, 49.8, 55.6, fz + 0.06)
	face(cavity, -HALF_W, HALF_W, 27.2, 27.9, fz)
	face(cavity, 44.5, 57.4, 32.3, 45.9, fz + 0.06)
	quad([UnitBody.lamp(Color8(52, 92, 66)), Color.WHITE], Vector3(63.7, 53.2, fz + 0.03), Vector3(69.85, 53.2, fz + 0.03),
		Vector3(69.85, 55.15, fz + 0.03), Vector3(63.7, 55.15, fz + 0.03), Vector3.BACK)
	# The steel back: vents, the switch, the headers' frames, the bushing.
	box(steel, Vector3(-74.0, 5.0, BACK), Vector3(74.0, TOP - 3.0, BACK + 1.0), ["+z"])
	for i in 14:
		var x := 68.75 - 4.043 * float(i)
		face(cavity, x - 1.1, x + 1.1, 36.1, 55.35, BACK - 0.03, Vector3.FORWARD)
	face(cavity, -63.7, -37.85, 47.15, 57.0, BACK - 0.03, Vector3.FORWARD)
	box([GLOSS, Color8(18, 18, 19)], Vector3(-61.0, 48.4, BACK - 2.2), Vector3(-40.5, 55.8, BACK), ["+z"])
	face([SOLID, Color8(190, 190, 186)], -68.0, 68.3, 24.55, 28.1, BACK - 0.03, Vector3.FORWARD)
	box(black, Vector3(-10.1, 28.0, BACK - 4.0), Vector3(10.1, 43.8, BACK), ["+z"])
	for at: Vector3 in [COMPUTER, EXT_DRIVE]:
		face(black, at.x - 24.6, at.x + 24.6, at.y - 4.7, at.y + 4.7, BACK - 0.04, Vector3.FORWARD)
		face(cavity, at.x - 22.6, at.x + 22.6, at.y - 3.1, at.y + 3.1, BACK - 0.08, Vector3.FORWARD)
		for i in 17:
			for y: float in [-1.27, 1.27]:
				face([METAL, Color8(196, 158, 84)], at.x + (i - 8) * 2.54 - 0.32, at.x + (i - 8) * 2.54 + 0.32,
					at.y + y - 0.32, at.y + y + 0.32, BACK - 0.12, Vector3.FORWARD)
	node("Body", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	_at = EJECT
	box([GLOSS, Color8(132, 128, 110)], Vector3(47.0, 32.6, FRONT - 1.0), Vector3(54.4, 39.4, 128.3), ["-z"])
	node("EjectButtonPivot", "", EJECT)
	node("EjectButton", "EjectButtonPivot", EJECT, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO
	quad([UnitBody.lamp(Color8(90, 42, 43)), Color.WHITE], Vector3(63.7, 48.75, fz + 0.03), Vector3(69.85, 48.75, fz + 0.03),
		Vector3(69.85, 50.6, fz + 0.03), Vector3(63.7, 50.6, fz + 0.03), Vector3.BACK)
	node("InUseLED", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	node("DiskAnchor", "", Vector3(10.565, 53.0, 66.75), Quaternion(-0.70711, 0.0, 0.0, 0.70711))
	# +Z the way a plug goes in, which is identity on a back face.
	node("ComputerAnchor", "", Vector3(COMPUTER.x, COMPUTER.y, BACK - 0.2))
	node("ExtDriveAnchor", "", Vector3(EXT_DRIVE.x, EXT_DRIVE.y, BACK - 0.2))
	node("PowerCordExit", "", CORD, Quaternion(Vector3.RIGHT, -0.877))
