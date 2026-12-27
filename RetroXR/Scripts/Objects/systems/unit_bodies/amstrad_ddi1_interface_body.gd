## AmstradDdi1InterfaceBody -- the Amstrad DDI-1's interface, built (UnitBody).
##
## Laid out from RetroXR-models amstrad/cpc/disk-interface (params.py; Y up, its outer face at z 0,
## +Z toward the computer): a shallow charcoal box 165 x 71.2 x 15.9 mm, its walls leaning in toward
## the computer, two ribs that stand against the computer's back, the low nose with the 50-way edge
## connector (EdgeAnchor: the board's edge with it home, 6.7 inside the nose), two screws in the
## outer face, and the gray ribbon out of its +X end (CordExit, -Z the way it goes, its width along X).
class_name AmstradDdi1InterfaceBody
extends UnitBody

const HALF_W := 82.5
const TOP := 71.2
const FACE := 15.9
const NOSE_Z := 28.7
const EDGE := Vector3(-19.8, 26.7, 22.0)
const CORD := Vector3(86.5, 38.8, 1.9)
## Its bounds, the ribbon's first 4 mm among them: what the unit's box is.
const LO := Vector3(-82.5, 0.0, 0.0)
const HI := Vector3(86.5, 71.2, 28.7)


func _build() -> void:
	offset_mm = -(LO + HI) * 0.5
	var shell := [SOLID, Color8(72, 74, 76)]
	var black := [SOLID, Color8(20, 20, 21)]
	var cavity := [CAVITY, Color8(4, 4, 4)]
	var gold := [METAL, Color8(224, 200, 152)]
	var ribbon := [SOLID, Color8(132, 128, 132)]
	# The box, drawn lying on its outer face and stood up.
	_xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	loft(shell, rrect(-HALF_W, HALF_W, -TOP, 0.0, [3.0, 3.0, 3.0, 3.0], 4),
		[Vector2(0.0, 0.8), Vector2(0.8, 0.0), Vector2(FACE - 1.3, 1.4), Vector2(FACE - 0.4, 1.8), Vector2(FACE, 2.8)])
	# The ribs: high at the top, lowest at the computer's belt, high again at the foot.
	_xf = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3.ZERO)
	var rib := PackedVector2Array([Vector2(FACE - 0.6, 7.6), Vector2(FACE + 6.4, 7.6), Vector2(FACE + 8.2, 9.4),
		Vector2(FACE + 8.2, 11.6), Vector2(FACE + 1.3, 27.6), Vector2(FACE + 5.4, 58.0), Vector2(FACE + 4.6, 59.4),
		Vector2(FACE - 0.6, 59.4)])
	for x: float in [-71.3, 71.3]:
		extrude(shell, rib, -x - 0.65, -x + 0.65)
	_xf = Transform3D.IDENTITY
	# The nose round its opening, the connector sunk in it.
	box(shell, Vector3(-65.2, 31.5, FACE - 0.5), Vector3(25.8, 33.1, NOSE_Z), ["-z"])
	box(shell, Vector3(-65.2, 20.9, FACE - 0.5), Vector3(25.8, 21.9, NOSE_Z), ["-z"])
	box(shell, Vector3(-65.2, 21.9, FACE - 0.5), Vector3(-55.6, 31.5, NOSE_Z), ["-z", "-y", "+y"])
	box(shell, Vector3(15.6, 21.9, FACE - 0.5), Vector3(25.8, 31.5, NOSE_Z), ["-z", "-y", "+y"])
	box(black, Vector3(-55.6, 21.9, FACE), Vector3(15.6, 31.5, NOSE_Z - 0.9), ["-z", "-x", "+x", "+y", "-y"])
	face(cavity, -53.4, 13.8, 23.7, 29.7, NOSE_Z - 0.86)
	for i in 25:
		var x := EDGE.x + (float(i) - 12.0) * 2.54
		for y: float in [28.55, 24.85]:
			face(gold, x - 0.55, x + 0.55, y - 0.95, y + 0.95, NOSE_Z - 0.8)
	# The ribbon and the slot it leaves by, the paper patch, the screws.
	quad(cavity, Vector3(HALF_W + 0.03, 16.6, 0.9), Vector3(HALF_W + 0.03, 61.0, 0.9), Vector3(HALF_W - 0.15, 61.0, 3.0),
		Vector3(HALF_W - 0.15, 16.6, 3.0), Vector3.RIGHT)
	box(ribbon, Vector3(HALF_W - 0.5, CORD.y - 21.6, CORD.z - 0.45), Vector3(CORD.x, CORD.y + 21.6, CORD.z + 0.45), ["-x"])
	face([SOLID, Color8(214, 203, 190)], 15.7, 30.1, 9.8, 20.0, FACE + 0.05)
	for x: float in [-60.2, 60.2]:
		tube(cavity, Vector3(x, 35.7, 0.0), Vector3.FORWARD, 3.6, 0.04, 16)
		tube([METAL, Color8(158, 159, 160)], Vector3(x, 35.7, 0.0), Vector3.FORWARD, 2.8, 0.08, 16)
		face(cavity, x - 1.7, x + 1.7, 35.4, 36.0, -0.12, Vector3.FORWARD)
		face(cavity, x - 0.3, x + 0.3, 34.0, 37.4, -0.12, Vector3.FORWARD)
	node("Interface", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	node("EdgeAnchor", "", EDGE)
	node("CordExit", "", CORD, Basis(Vector3.UP, Vector3.FORWARD, Vector3.LEFT).get_rotation_quaternion())
