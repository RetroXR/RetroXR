## Atari1050Body -- the Atari 1050 5.25-inch disk drive, built (UnitBody).
##
## 188 x 87 x 314 mm, laid out from RetroXR-models atari/800xl/disk-drive (params.py; the GLB
## frame: Y up from the table, +Z the front, the bezel's face at z 152.3): the cream case with its
## beveled top edges, the aluminum strip across it, the dark brown bezel with the black mechanism's
## front and the slot in it, the activity lamp (ActivityLED), and the door latch (DoorLatchPivot:
## drawn open, level clear of the slot; closed it turns a quarter clockwise as seen from the front,
## about +Z, to hang down across it). At the back, in their recess: the two I/O CONNECTORS
## (SioAnchor1, SioAnchor2: either cord in either), POWER IN and the drive-number switch, drawn.
class_name Atari1050Body
extends UnitBody

const TOP := 87.45
const HALF_D := 152.26
## The case's cross-section (x, y): the bottom, the lower shoulder, the widest line, the bevel.
const SECTION := [Vector2(-86.66, 8.95), Vector2(86.66, 8.95), Vector2(92.09, 13.83), Vector2(94.17, 47.95),
	Vector2(92.09, 82.45), Vector2(86.87, TOP), Vector2(-86.87, TOP), Vector2(-92.09, 82.45), Vector2(-94.17, 47.95), Vector2(-92.09, 13.83)]
const WALL := -138.0
const SIO_1 := Vector3(23.7, 20.1, -145.04)
const SIO_2 := Vector3(-23.6, 20.1, -145.04)
const POWER := Vector3(-57.6, 20.2, -143.04)


func _build() -> void:
	# Centred on the GLB's bounds (the latch stands 9.7 out of the bezel).
	offset_mm = Vector3(0.0, -TOP * 0.5, -4.85)
	var case_c := [SOLID, Color8(226, 214, 195)]
	var bezel := [SOLID, Color8(62, 52, 41)]
	var panel := [SOLID, Color8(30, 31, 32)]
	var strip := [METAL, Color8(200, 198, 192)]
	var black := [SOLID, Color8(24, 24, 25)]
	var cavity := [CAVITY, Color8(5, 5, 5)]
	var section := PackedVector2Array(SECTION)
	var front := HALF_D - 19.5
	extrude(case_c, section, WALL, front)
	extrude(case_c, UnitBody.notched(section, -78.5, 78.5, 0.0, 39.3), -HALF_D, WALL)
	# The bezel, its face's foot sloping back under, and the plinth on its feet.
	extrude(bezel, UnitBody.notched(section, -200.0, 200.0, 0.0, 25.2), front, HALF_D)
	extrude(bezel, UnitBody.notched(section, -200.0, 200.0, 25.2, 200.0), front, HALF_D - 8.0)
	box(case_c, Vector3(-75.0, 2.6, -139.1), Vector3(75.0, 8.95, 124.0), ["+y"])
	for x: float in [-63.9, 63.9]:
		for z: float in [-130.7, 117.8]:
			tube(black, Vector3(x, 2.6, z), Vector3.DOWN, 5.5, 2.6, 10)
	# The aluminum strip over the top and its bevels.
	var sz := Vector2(HALF_D - 38.4, front)
	top(strip, -86.8, 86.8, sz.x, sz.y, TOP + 0.05)
	for s: float in [-1.0, 1.0]:
		var n := Vector3(s * 0.69, 0.72, 0.0).normalized()
		quad(strip, Vector3(s * 86.87, TOP, sz.x) + n * 0.05, Vector3(s * 86.87, TOP, sz.y) + n * 0.05,
			Vector3(s * 92.0, 82.55, sz.y) + n * 0.05, Vector3(s * 92.0, 82.55, sz.x) + n * 0.05, n)
	# The mechanism's front in the bezel, the slot in it and the two thumb scoops.
	var fz := HALF_D + 0.02
	face(panel, -72.9, 72.9, 37.5, 78.35, fz)
	face(black, 3.0, 35.0, 48.0, 75.0, fz + 0.02)
	face([SOLID, Color8(20, 20, 20)], -70.3, 69.8, 57.0, 66.0, fz + 0.03)
	face(cavity, -67.9, 67.9, 60.0, 63.3, fz + 0.05)
	# The block with the power switch hanging under the bezel at the left, and the power lamp.
	box(black, Vector3(-75.6, 8.3, HALF_D - 22.0), Vector3(-28.3, 25.1, HALF_D - 2.9))
	box([GLOSS, Color8(18, 18, 18)], Vector3(-64.0, 13.1, HALF_D - 4.0), Vector3(-49.5, 21.4, HALF_D - 0.8), ["-z"])
	tube([GLOSS, Color8(60, 10, 14)], Vector3(-37.9, 17.0, HALF_D - 3.0), Vector3.BACK, 2.7, 0.9, 12)
	# The vents down each side's bevel and over the back.
	for i in 31:
		var z := HALF_D - 51.3 - 7.735 * float(i)
		for s: float in [-1.0, 1.0]:
			var n := Vector3(s * 0.69, 0.72, 0.0).normalized()
			var a := Vector3(s * 87.6, TOP - 0.7, 0.0) + n * 0.04
			var b := Vector3(s * 91.4, 83.1, 0.0) + n * 0.04
			quad(cavity, a + Vector3(0, 0, z - 1.8), a + Vector3(0, 0, z + 1.8), b + Vector3(0, 0, z + 1.8), b + Vector3(0, 0, z - 1.8), n)
	for i in 21:
		var x := (float(i) - 10.0) * 7.725
		face(cavity, x - 1.86, x + 1.86, 55.9, 81.5, -HALF_D - 0.03, Vector3.FORWARD)
	node("Body", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	sio_socket(SIO_1, WALL)
	sio_socket(SIO_2, WALL)
	box(black, POWER + Vector3(-7.0, -7.0, 0.0), Vector3(POWER.x + 7.0, POWER.y + 7.0, WALL), ["+z"])
	tube(cavity, POWER + Vector3(0.0, 0.0, 0.1), Vector3.FORWARD, 3.4, 0.14, 14)
	tube([METAL, Color8(188, 186, 180)], POWER, Vector3.FORWARD, 1.05, 0.3, 8)
	box([SOLID, Color8(74, 72, 67)], Vector3(49.3, 18.8, WALL - 6.0), Vector3(65.2, 29.0, WALL), ["+z"])
	box(black, Vector3(54.0, 24.9, WALL - 7.6), Vector3(56.9, 29.1, WALL - 6.0), ["+z"])
	node("Rear", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	# The latch: a square head with the bar out to the right of it, over the slot.
	var pivot := Vector3(-36.9, 71.6, 150.26)
	_at = pivot
	box(panel, Vector3(-41.1, 69.8, HALF_D), Vector3(-34.1, 76.8, HALF_D + 9.7), ["-z"])
	box(panel, Vector3(-34.1, 72.2, HALF_D + 2.0), Vector3(-4.5, 74.4, HALF_D + 9.0))
	node("DoorLatchPivot", "", pivot)
	node("DoorLatch", "DoorLatchPivot", pivot, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO

	tube([UnitBody.lamp(Color8(122, 10, 14)), Color.WHITE], Vector3(-56.7, 42.6, HALF_D), Vector3.BACK, 2.45, 2.2, 14)
	node("ActivityLED", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	node("DiskAnchor", "", Vector3(0.0, 61.85, 75.085), Quaternion(0.0, 0.70711, 0.70711, 0.0))
	node("SioAnchor1", "", SIO_1)
	node("SioAnchor2", "", SIO_2)
	node("DCInPort", "", POWER)
