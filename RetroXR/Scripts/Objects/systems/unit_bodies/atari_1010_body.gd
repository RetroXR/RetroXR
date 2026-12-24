## Atari1010Body -- the Atari 1010 program recorder, built (UnitBody).
##
## 186 x 78 x 148 mm, laid out from RetroXR-models atari/800xl/recorder (params.py; the GLB frame:
## Y up from the table, +Z the front): the cream case with its beveled top, the dark front with the
## six piano keys (STOP/EJECT, the fifth, is the unit's EjectButton, pressed down), the aluminum
## strip behind them, the cassette's door (LidPivot at its back edge) over its bay
## (CassetteAnchor), the tape counter, and at the back the two I/O CONNECTORS (Sio1Anchor,
## Sio2Anchor: either cord in either) and POWER IN.
class_name Atari1010Body
extends UnitBody

const TOP := 73.8
const HALF_D := 74.05
const SECTION := [Vector2(-87.3, 5.5), Vector2(87.3, 5.5), Vector2(92.4, 10.2), Vector2(93.2, 39.4), Vector2(92.1, 68.9),
	Vector2(87.2, TOP), Vector2(-87.2, TOP), Vector2(-92.1, 68.9), Vector2(-93.2, 39.4), Vector2(-92.4, 10.2)]
const WALL := -61.0
const SIO_1 := Vector3(22.9, 23.3, -68.6)
const SIO_2 := Vector3(-34.9, 23.3, -68.6)
const POWER := Vector3(-65.0, 21.5, -66.3)
## The bay: x0, x1, z0, z1, and its floor.
const BAY := [-72.7, 43.3, -50.55, 27.75]
const BAY_FLOOR := 47.0
const DARK_BACK := 54.35


func _build() -> void:
	offset_mm = Vector3(0.0, -39.15, 0.0)
	var case_c := [SOLID, Color8(226, 214, 195)]
	var dark := [SOLID, Color8(36, 32, 29)]
	var strip := [METAL, Color8(200, 198, 192)]
	var black := [SOLID, Color8(24, 24, 25)]
	var metal := [METAL, Color8(204, 204, 202)]
	var cavity := [CAVITY, Color8(5, 5, 5)]
	var section := PackedVector2Array(SECTION)
	# The case front to back, in slices: the keys' front, the strip, the bay, the back, the recess.
	extrude(dark, UnitBody.notched(section, -68.45, 38.75, 52.0, 200.0), DARK_BACK, HALF_D)
	extrude(case_c, section, BAY[3], DARK_BACK)
	extrude(case_c, UnitBody.notched(section, BAY[0], BAY[1], BAY_FLOOR, 200.0), BAY[2], BAY[3])
	extrude(case_c, section, WALL, BAY[2])
	extrude(case_c, UnitBody.notched(section, -75.4, 50.9, 0.0, 32.8), -HALF_D, WALL)
	for x: float in [-69.0, 69.0]:
		for z: float in [-57.4, 48.3]:
			tube(black, Vector3(x, 5.5, z), Vector3.DOWN, 5.0, 5.5, 10)
	top(strip, -87.0, 87.0, 36.55, DARK_BACK, TOP + 0.05)
	# The bay's floor: the head's opening, the plate, the spindles.
	top(cavity, -50.0, 20.0, 1.0, 12.0, BAY_FLOOR + 0.05)
	top(metal, -26.5, -3.0, -21.0, -9.0, BAY_FLOOR + 0.05)
	for x: float in [-36.0, 6.5]:
		tube(black, Vector3(x, BAY_FLOOR, -16.0), Vector3.UP, 4.2, 9.0, 8)
	# The counter: its window, the three wheels' figures, the reset button.
	top(black, 46.2, 76.7, 18.95, 27.65, TOP + 0.05)
	for i in 3:
		top([SOLID, Color8(230, 228, 220)], 59.6 + 5.9 * float(i), 62.8 + 5.9 * float(i), 21.0, 25.4, TOP + 0.08)
	tube(black, Vector3(51.8, TOP, 22.7), Vector3.UP, 2.6, 4.5, 12)
	# The notches along the back's bevel.
	for i in 21:
		var x := -76.7 + 7.63 * float(i)
		box(cavity, Vector3(x - 1.65, 71.0, -HALF_D - 0.05), Vector3(x + 1.65, TOP + 0.05, -70.0), ["+z", "-y"])
	tube([GLOSS, Color8(48, 8, 10)], Vector3(-76.7, 24.6, HALF_D - 1.0), Vector3.BACK, 2.8, 1.2, 12)
	for i in 6:
		if i != 4:
			_key(i)
	node("Body", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	_at = Vector3(_key_x(4), 65.0, 59.05)
	_key(4)
	node("EjectButton", "", _at, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO

	sio_socket(SIO_1, WALL)
	sio_socket(SIO_2, WALL)
	tube(black, Vector3(POWER.x, POWER.y, WALL), Vector3.FORWARD, 6.6, absf(POWER.z - WALL), 16)
	tube(cavity, POWER, Vector3.FORWARD, 3.4, 0.05, 14)
	tube(metal, POWER, Vector3.FORWARD, 1.05, 0.3, 8)
	node("Rear", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	# The door: a frame round its clear window, hinged at its back.
	var pivot := Vector3(-14.75, 63.0, -56.15)
	_at = pivot
	var y0 := TOP - 3.0
	var y1 := TOP
	box(case_c, Vector3(-71.4, y0, -47.75), Vector3(42.2, y1, -31.15))
	box(case_c, Vector3(-71.4, y0, 2.55), Vector3(42.2, y1, 27.65))
	box(case_c, Vector3(-71.4, y0, -31.15), Vector3(-54.0, y1, 2.55), ["-z", "+z"])
	box(case_c, Vector3(24.5, y0, -31.15), Vector3(42.2, y1, 2.55), ["-z", "+z"])
	box([GLASS, Color(0.12, 0.12, 0.11, 0.3)], Vector3(-54.0, y0 + 0.2, -31.15), Vector3(24.5, y0 + 1.0, 2.55), ["-x", "+x", "-z", "+z"])
	node("LidPivot", "", pivot)
	node("Lid", "LidPivot", pivot, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO
	node("CassetteAnchor", "", Vector3(-14.75, 53.7, -13.45), Quaternion(-0.70711, 0.0, 0.0, 0.70711))
	node("Sio1Anchor", "", SIO_1)
	node("Sio2Anchor", "", SIO_2)
	node("DCInPort", "", POWER)


static func _key_x(i: int) -> float:
	return -59.375 + 17.77 * float(i)


## A piano key: its top plate standing out over the front, its body down behind it.
func _key(i: int) -> void:
	var x := _key_x(i)
	var paint := [SOLID, Color8(122, 34, 30)] if i == 0 else [SOLID, Color8(44, 39, 35)]
	box(paint, Vector3(x - 8.3, 68.2, 55.7), Vector3(x + 8.3, 72.7, 72.75))
	box(paint, Vector3(x - 8.0, 56.0, 60.0), Vector3(x + 8.0, 68.2, 68.8), ["+y", "-y"])
