## SonyHbd50InterfaceBody -- the HBD-50's interface cartridge, built (UnitBody).
##
## Laid out from RetroXR-models sony/msx/disk-interface (params.py; Y up from the edge connector,
## +Z the label's face): an MSX cartridge's black case 109 wide with its label in a sunk field, the
## grooves down the band beside it, the finger wedge on the back, and out of its top end the
## cord's flat tail and round boss (CableAnchor, the cord going up).
class_name SonyHbd50InterfaceBody
extends UnitBody

const HALF_W := 54.5
const HALF_T := 8.4
const CASE_TOP := 106.6
const MOUTH := [-38.5, 49.5, 6.5, 17.9]
const CORD := Vector3(-9.05, 162.2, 0.0)


func _build() -> void:
	offset_mm = Vector3(0.0, -81.6, 1.49)
	var shell := [SOLID, Color8(42, 42, 45)]
	var boot := [SOLID, Color8(34, 34, 36)]
	var cavity := [CAVITY, Color8(4, 4, 4)]
	var label := [GLOSS, Color8(214, 214, 210)]
	# The case over its open connector end: a leg either side, the faces between them.
	box(shell, Vector3(-HALF_W, MOUTH[3], -HALF_T), Vector3(HALF_W, CASE_TOP, HALF_T), ["-y"])
	box(shell, Vector3(-HALF_W, 0.0, -HALF_T), Vector3(MOUTH[0], MOUTH[3], HALF_T), ["+y"])
	box(shell, Vector3(MOUTH[1], 0.0, -HALF_T), Vector3(HALF_W, MOUTH[3], HALF_T), ["+y"])
	for z: float in [-HALF_T, MOUTH[2]]:
		box(shell, Vector3(MOUTH[0], 0.0, z), Vector3(MOUTH[1], MOUTH[3], z + HALF_T - float(MOUTH[2])), ["+y", "-x", "+x"])
	quad(cavity, Vector3(MOUTH[0], MOUTH[3], -6.5), Vector3(MOUTH[1], MOUTH[3], -6.5), Vector3(MOUTH[1], MOUTH[3], 6.5),
		Vector3(MOUTH[0], MOUTH[3], 6.5), Vector3.DOWN)
	# The board and its contacts.
	box([SOLID, Color8(20, 112, 78)], Vector3(-27.72, 0.1, -0.8), Vector3(37.72, MOUTH[3], 0.8), ["+y"])
	for side: float in [-1.0, 1.0]:
		for i in 25:
			var x := 5.0 + (float(i) - 12.0) * 2.54
			face([METAL, Color8(196, 158, 84)], x - 0.85, x + 0.85, 1.3, 9.2, side * 0.83, Vector3(0.0, 0.0, side))
	# The label: Sony's light sheet, its dark band and stripes, no maker's mark.
	face([SOLID, Color8(24, 24, 26)], -38.25, 50.68, 24.98, 99.71, HALF_T + 0.02)
	face(label, -37.85, 49.7, 25.23, 98.95, HALF_T + 0.05)
	face([GLOSS, Color8(30, 32, 40)], -37.85, 49.7, 80.0, 90.0, HALF_T + 0.08)
	for i in 3:
		face([GLOSS, [Color8(196, 52, 44), Color8(232, 168, 48), Color8(44, 108, 172)][i]], -33.0, 45.0,
			34.0 + 4.0 * i, 36.4 + 4.0 * i, HALF_T + 0.08)
	# The band's nine grooves, and the lock hole.
	for i in 9:
		face([SOLID, Color8(24, 24, 26)], -52.0, -41.0, 30.0 + 7.0 * float(i), 32.0 + 7.0 * float(i), HALF_T + 0.02)
	tube([CAVITY, Color8(4, 4, 4)], Vector3(-46.52, 18.22, HALF_T), Vector3.BACK, 3.5, 0.03, 14)
	# The back: its caution label, and the finger wedge.
	face([SOLID, Color8(18, 18, 19)], -37.93, 50.43, 39.35, 77.04, -HALF_T - 0.03, Vector3.FORWARD)
	var low := -HALF_T
	var high := -HALF_T - 2.98
	quad(shell, Vector3(-37.9, 79.3, low), Vector3(50.2, 79.3, low), Vector3(50.2, 98.9, high), Vector3(-37.9, 98.9, high), Vector3(0.0, -0.15, -1.0).normalized())
	quad(shell, Vector3(-37.9, 98.9, high), Vector3(50.2, 98.9, high), Vector3(50.2, 101.6, low), Vector3(-37.9, 101.6, low), Vector3(0.0, 0.75, -0.66))
	for x: float in [-37.9, 50.2]:
		var out := Vector3(signf(x), 0.0, 0.0)
		tri(shell, Vector3(x, 79.3, low), Vector3(x, 98.9, high), Vector3(x, 101.6, low), out, out, out, out)
	# The tail: a foot, ribs with the wires between, a flat block, the boss and its neck.
	box(boot, Vector3(-34.65, CASE_TOP, -5.0), Vector3(16.55, 108.3, 5.0), ["-y"])
	for i in 6:
		var y := 109.0 + 2.8 * float(i)
		box(boot, Vector3(-32.8, y, -4.0), Vector3(14.7, y + 1.4, 4.0))
	box([SOLID, Color8(120, 122, 126)], Vector3(-31.3, 108.3, -2.6), Vector3(13.2, 125.7, 2.6), ["-y", "+y"])
	box(boot, Vector3(-33.25, 125.7, -4.0), Vector3(15.15, 143.0, 4.0))
	tube(boot, Vector3(CORD.x, 136.0, 0.0), Vector3.UP, 8.2, 15.6, 16)
	tube(boot, Vector3(CORD.x, 151.6, 0.0), Vector3.UP, 6.2, CORD.y - 151.6, 16)
	node("Body", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	# -Z the way the cord goes: straight up, out of the machine the cartridge stands in.
	node("CableAnchor", "", CORD, Quaternion(Vector3.RIGHT, PI * 0.5))
