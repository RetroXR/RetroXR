## Zx81RamPackBody -- Sinclair's ZX 16K RAM, built (UnitBody).
##
## Laid out from RetroXR-models sinclair/zx81/ram-pack (params.py; the GLB frame: Y up, the
## computer toward +Z): a black wedge 76.4 wide and 75.9 tall, its front upright, its back
## leaning out toward the foot, two fins under it that rest on the table, and the blue 2 x
## 23-way edge socket standing out of its front (PlugAnchor, the socket's mouth).
class_name Zx81RamPackBody
extends UnitBody

const HALF := 38.2
const TOP := 75.9
const FRONT := 13.8


func _build() -> void:
	# Centered on the GLB's bounds (x -38.2..38.2, y -2.9..75.9, z -20.15..29).
	offset_mm = Vector3(0.0, -36.5, -4.425)
	var case_c := [SOLID, Color8(30, 31, 33)]
	var edge := [SOLID, Color8(44, 45, 48)]
	var blue := [SOLID, Color8(30, 104, 164)]
	var board := [SOLID, Color8(38, 96, 62)]
	var screw := [METAL, Color8(52, 52, 54)]
	var cavity := [CAVITY, Color8(4, 4, 4)]
	# The side's outline (z, y): the front stops 11.3 up over the connector.
	var side := [Vector2(-20.1, 0.0), Vector2(5.1, 0.0), Vector2(5.1, 11.3), Vector2(FRONT, 11.3), Vector2(FRONT, TOP - 1.0),
		Vector2(FRONT - 1.0, TOP), Vector2(-10.8, TOP), Vector2(-11.8, TOP - 1.0)]
	for i in side.size():
		var a: Vector2 = side[i]
		var c: Vector2 = side[(i + 1) % side.size()]
		var n := Vector3(0.0, -(c.x - a.x), c.y - a.y).normalized()
		quad(case_c, Vector3(-HALF, a.y, a.x), Vector3(HALF, a.y, a.x), Vector3(HALF, c.y, c.x), Vector3(-HALF, c.y, c.x), n)
	var flat := PackedVector2Array(side)
	var idx := Geometry2D.triangulate_polygon(flat)
	for s: float in [1.0, -1.0]:
		var n := Vector3(s, 0.0, 0.0)
		for t in range(0, idx.size(), 3):
			var p := flat[idx[t]]
			var q := flat[idx[t + 1]]
			var r := flat[idx[t + 2]]
			tri(case_c, Vector3(HALF * s, p.y, p.x), Vector3(HALF * s, q.y, q.x), Vector3(HALF * s, r.y, r.x), n, n, n, n)
		# The parting line down the side.
		quad(edge, Vector3((HALF + 0.03) * s, 0.0, -0.2), Vector3((HALF + 0.03) * s, TOP - 1.0, -0.2),
			Vector3((HALF + 0.03) * s, TOP - 1.0, 0.2), Vector3((HALF + 0.03) * s, 0.0, 0.2), n)
	top(cavity, -10.7, 15.3, -0.5, 0.5, TOP + 0.03)
	for x: float in [27.5, -27.2]:
		box(case_c, Vector3(x - 0.9, -2.9, -14.0), Vector3(x + 0.9, 0.0, -0.5), ["+y"])
	for x: float in [-29.5, 29.3]:
		tube(screw, Vector3(x, 17.5, FRONT), Vector3.BACK, 2.9, 1.2, 12)
	for x: float in [-32.5, 32.5]:
		tube(cavity, Vector3(x, 70.4, -12.45), Vector3.FORWARD, 2.2, 0.05, 10)
	# The socket: its flange, its body and the slot's dark mouth; the board over it.
	box(board, Vector3(-27.4, 8.0, 5.1), Vector3(34.9, 9.6, 8.0), ["-z"])
	box(blue, Vector3(4.4 - 31.4, 0.9, 5.1), Vector3(4.4 + 31.4, 12.6 - 1.4, 8.0), ["-z"])
	box(blue, Vector3(4.4 - 29.85, 2.0, 8.0), Vector3(4.4 + 29.85, 11.5 - 0.35, 29.0), ["-z"])
	face(cavity, 4.4 - 29.2, 4.4 + 29.2, 5.7, 7.8, 29.03)
	face([SOLID, Color8(222, 220, 212)], 4.4 - 23.6, 4.4 - 22.2, 5.7, 7.8, 29.05)
	node("Body", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	node("PlugAnchor", "", Vector3(4.4, 6.75, 29.0))
