## SonySdc500Body -- the Sony SDC-500 data recorder, built (UnitBody).
##
## 140 x 49 x 177.45 mm, laid out from RetroXR-models sony/msx/recorder (params.py; Y up from the
## table, +Z the key side): a wedge rising 6.3 degrees to a ridge near its back, the lid with its
## window hinged at the back (LidPivot, front edge up) over the bay (CassetteAnchor), six cream
## keys with STOP/EJECT the wide one in front (EjectButton), the level slider, the counter, and at
## the back LOAD, REMOTE and SAVE with the lead's phone plugs in them (CableAnchor).
class_name SonySdc500Body
extends UnitBody

const HALF_W := 70.0
const FRONT := 88.72
const FOOT := 2.9
const RISE := 6.343
## The deck's frame: x across, h over the deck, -s back from its front edge.
const DECK_FRONT := Vector3(0.0, 33.0, FRONT)
const DECK_LONG := 144.7
const BAY := [-64.5, 41.0, 57.6, 127.0]
const HINGE := Vector2(128.0, -1.6)
const LOAD := Vector3(-31.2, 15.0, -88.95)

var _cream := [SOLID, Color8(206, 200, 180)]


func _build() -> void:
	offset_mm = Vector3(0.0, -24.5, 0.0)
	var case_c := [SOLID, Color8(44, 45, 49)]
	var dark := [SOLID, Color8(28, 28, 31)]
	var black := [GLOSS, Color8(16, 16, 18)]
	var steel := [METAL, Color8(178, 178, 176)]
	var white := [SOLID, Color8(214, 214, 210)]
	var cavity := [CAVITY, Color8(5, 5, 5)]
	# The sides, front, foot and back: a section along the depth, the deck left open.
	var side := PackedVector2Array([Vector2(FRONT, FOOT + 1.0), Vector2(FRONT, DECK_FRONT.y), Vector2(-55.1, 49.0),
		Vector2(-60.0, 37.8), Vector2(-88.72, 37.8), Vector2(-88.72, FOOT + 1.0)])
	for x: float in [-HALF_W, HALF_W]:
		var out := Vector3(signf(x), 0.0, 0.0)
		var idx := Geometry2D.triangulate_polygon(side)
		for t in range(0, idx.size(), 3):
			var p: Array[Vector3] = []
			for k in 3:
				p.append(Vector3(x, side[idx[t + k]].y, side[idx[t + k]].x))
			tri(case_c, p[0], p[1], p[2], out, out, out, out)
	face(case_c, -HALF_W, HALF_W, FOOT + 1.0, DECK_FRONT.y, FRONT)
	quad(case_c, Vector3(-HALF_W, 49.0, -55.1), Vector3(HALF_W, 49.0, -55.1), Vector3(HALF_W, 37.8, -60.0), Vector3(-HALF_W, 37.8, -60.0), Vector3(0.0, 0.4, -0.916))
	top(case_c, -HALF_W, HALF_W, -88.72, -60.0, 37.8)
	face(case_c, -HALF_W, HALF_W, FOOT + 1.0, 37.8, -88.72, Vector3.FORWARD)
	top(dark, -HALF_W, HALF_W, -88.72, FRONT, FOOT + 1.0, Vector3.DOWN)
	for at: Vector2 in [Vector2(-57.0, 62.0), Vector2(57.0, 62.0), Vector2(57.0, -46.0), Vector2(-57.0, -74.0)]:
		tube(dark, Vector3(at.x, FOOT + 1.0, at.y), Vector3.DOWN, 7.2, FOOT + 1.0, 12)
	# The jacks' panel: LOAD and SAVE's and REMOTE's plugs in them, DC IN 6V empty.
	face(dark, -65.5, -7.0, 6.0, 20.0, -88.75, Vector3.FORWARD)
	for x: float in [LOAD.x, -43.4, -53.5]:
		tube(steel, Vector3(x, LOAD.y, -88.72), Vector3.FORWARD, 3.4, 0.4, 12)
		tube(black, Vector3(x, LOAD.y, -89.12), Vector3.FORWARD, 4.0, 14.0 if x == LOAD.x else 12.0, 12)
	tube(cavity, Vector3(-18.2, 16.0, -88.72), Vector3.FORWARD, 3.0, 0.1, 12)

	_deck(Vector3.ZERO)
	_plate(case_c, -HALF_W, HALF_W, 0.0, float(BAY[2]))
	_plate(case_c, -HALF_W, HALF_W, float(BAY[3]), DECK_LONG)
	_plate(case_c, -HALF_W, BAY[0], BAY[2], BAY[3])
	_plate(dark, BAY[1], HALF_W, BAY[2], BAY[3])
	# The bay: walls, floor, the two spindles, the head zone's block.
	var floor_h := -13.0
	for x: float in [BAY[0], BAY[1]]:
		quad(dark, Vector3(x, floor_h, -float(BAY[2])), Vector3(x, 0.0, -float(BAY[2])), Vector3(x, 0.0, -float(BAY[3])),
			Vector3(x, floor_h, -float(BAY[3])), Vector3.RIGHT if x < 0.0 else Vector3.LEFT)
	face(dark, BAY[0], BAY[1], floor_h, 0.0, -float(BAY[3]))
	face(dark, BAY[0], BAY[1], floor_h, 0.0, -float(BAY[2]), Vector3.FORWARD)
	top([SOLID, Color8(58, 58, 62)], BAY[0], BAY[1], -float(BAY[3]), -float(BAY[2]), floor_h)
	for x: float in [-34.35, 8.15]:
		tube(white, Vector3(x, floor_h, -94.5), Vector3.UP, 3.4, 7.0, 6)
	box(steel, Vector3(-24.0, floor_h, -66.0), Vector3(-2.0, floor_h + 4.0, -58.5), ["-y"])
	# The strip with the keys' names, the level slider and its scale, the counter, the switches.
	_plate(white, -65.0, 65.0, 46.0, 53.4, 0.04)
	_plate(black, 22.8, 66.4, 27.4, 43.9, 0.04)
	box(_cream, Vector3(30.9, 0.0, -40.3), Vector3(45.0, 3.0, -28.6), ["-y"])
	for i in 11:
		_plate(white, 37.0 + 2.043 * i, 37.5 + 2.043 * i, 41.1, 43.7, 0.08)
	_plate(black, 43.9, 65.0, 108.3, 115.5, 0.04)
	for x: float in [46.5, 49.9, 53.3]:
		_plate(white, x - 1.0, x + 1.0, 111.4, 114.0, 0.08)
	box(black, Vector3(61.5, 0.0, -114.5), Vector3(63.7, 2.0, -109.8), ["-y"])
	for s: float in [81.2, 93.3]:
		_plate(black, 43.8, 64.8, s - 2.4, s + 2.4, 0.04)
		box(_cream, Vector3(53.5, 0.0, -s - 1.9), Vector3(56.8, 1.4, -s + 1.9), ["-y"])
	_plate([UnitBody.lamp(Color8(196, 190, 176)), Color.WHITE], 60.5, 64.1, 72.2, 75.8, 0.06)
	# The keys that are drawn: SAVE, LOAD, REW, FF and MUTE.
	for x: Vector2 in [Vector2(-65.6, -51.2), Vector2(-49.8, -26.9), Vector2(-25.3, -10.8), Vector2(-9.6, 5.0), Vector2(6.7, 21.3)]:
		_key(x.x, x.y, 28.4, 43.3)
	_xf = Transform3D.IDENTITY
	node("Body", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	var eject := Vector3(-22.2, 41.35, 69.5)
	_deck(eject)
	_key(-49.6, 5.2, 12.4, 27.2)
	_xf = Transform3D.IDENTITY
	node("EjectButton", "", eject, Quaternion.IDENTITY, true)

	# The lid: a flat plate, its window with the eleven marks of the tape's scale.
	var pivot := _on_deck(-13.1, HINGE.x, HINGE.y)
	_deck(pivot)
	var glass := [GLASS, Color(0.08, 0.08, 0.1, 0.32)]
	box(case_c, Vector3(-66.4, -2.0, -75.2), Vector3(42.0, 0.3, -55.2))
	box(case_c, Vector3(-66.4, -2.0, -129.6), Vector3(42.0, 0.3, -118.6))
	box(case_c, Vector3(-66.4, -2.0, -118.6), Vector3(-55.3, 0.3, -75.2), ["-z", "+z"])
	box(case_c, Vector3(10.7, -2.0, -118.6), Vector3(42.0, 0.3, -75.2), ["-z", "+z"])
	box(glass, Vector3(-55.3, -1.5, -118.6), Vector3(10.7, -0.1, -75.2), ["-x", "+x", "-z", "+z"])
	for i in 11:
		_plate(white, -22.17 + 2.022 * i, -21.7 + 2.022 * i, 91.3 if i == 5 else 93.3, 97.5 if i == 5 else 95.6, 0.0)
	_xf = Transform3D.IDENTITY
	node("LidPivot", "", pivot)
	node("Lid", "LidPivot", pivot, Quaternion.IDENTITY, true)

	# The cassette side A up with its open edge to the keys, lying with the deck.
	node("CassetteAnchor", "", Vector3(-13.1, 33.6, -4.0), Quaternion(Vector3.RIGHT, deg_to_rad(RISE)) * Quaternion(-0.70711, 0.0, 0.0, 0.70711))
	node("CableAnchor", "", Vector3(LOAD.x, LOAD.y, LOAD.z - 14.2))


## Draw in the deck's frame from here on, for a node that hangs at `pivot`.
func _deck(pivot: Vector3) -> void:
	_at = Vector3.ZERO
	_xf = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(RISE)), (DECK_FRONT - pivot) * MM)


## A point of the deck's frame in the GLB's.
static func _on_deck(x: float, s: float, h: float) -> Vector3:
	return DECK_FRONT + Basis(Vector3.RIGHT, deg_to_rad(RISE)) * Vector3(x, h, -s)


func _plate(paint: Array, x0: float, x1: float, s0: float, s1: float, h := 0.0) -> void:
	top(paint, x0, x1, -s1, -s0, h)


## A cream key: its square base and the raised cap on it.
func _key(x0: float, x1: float, s0: float, s1: float) -> void:
	box(_cream, Vector3(x0, -2.0, -s1), Vector3(x1, 1.6, -s0), ["-y"])
	box(_cream, Vector3(x0 + 2.6, 1.6, -s1 + 2.4), Vector3(x1 - 2.6, 6.1, -s0 - 2.4), ["-y"])
