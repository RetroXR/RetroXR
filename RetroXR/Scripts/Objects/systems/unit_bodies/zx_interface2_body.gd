## ZxInterface2Body -- Sinclair's ZX Interface 2, built (UnitBody).
##
## Laid out from RetroXR-models sinclair/zx-spectrum/interface-2 (params.py; the GLB frame: Y
## up, the computer toward +Z): a black case low at the left, where two male DE-9 joystick
## ports stand on end in its top (Port1Anchor, Port2Anchor), and high at the right, where a
## round-ended door hinged at its back (DoorPivot) lies over the ROM cartridge's well
## (CartFloor, where a cartridge's case comes to rest, its board 14.6 down in the socket); the
## 2 x 28-way edge socket stands out of its front (PlugAnchor), and the ZX Printer's window is
## in its back.
class_name ZxInterface2Body
extends UnitBody

const HALF := 59.3
const FRONT := 38.05
const BACK := -38.05
const LOW := 18.6
const HIGH := 29.6
## The slope between the two tops: the low one's edge at the front and the back, the high one's.
const LOW_X := Vector2(28.9 - HALF, 63.4 - HALF)
const HIGH_X := Vector2(38.6 - HALF, 72.8 - HALF)
const PORTS: Array[Vector3] = [Vector3(-43.5, 18.1, -7.05), Vector3(-20.5, 18.1, -7.05)]
## The well under the door: its middle, its half length and its round ends' radius.
const WELL := Vector3(20.55, 0.0, 14.25)
const WELL_HALF := 28.65
const WELL_R := 8.0
const WELL_FLOOR := 12.0


func _build() -> void:
	# Centered on the GLB's bounds (x +-59.3, y 0..29.85, z -38.08..50.95).
	offset_mm = Vector3(0.0, -14.925, -6.435)
	var case_c := [SOLID, Color8(30, 31, 33)]
	var smooth := [GLOSS, Color8(24, 25, 27)]
	var conn := [SOLID, Color8(38, 41, 45)]
	var metal := [METAL, Color8(168, 168, 162)]
	var gold := [METAL, Color8(206, 164, 88)]
	var cavity := [CAVITY, Color8(4, 4, 4)]
	var tin := [METAL, Color8(168, 158, 122)]
	const R := 2.0

	# The two tops and the slope between them, the ends' edges beveled.
	var well := PackedVector2Array()
	for i in 17:
		var a := -PI * 0.5 + PI * float(i) / 16.0
		well.append(Vector2(WELL.x + WELL_HALF - WELL_R + WELL_R * cos(a), WELL.z + WELL_R * sin(a)))
	for i in 17:
		var a := PI * 0.5 + PI * float(i) / 16.0
		well.append(Vector2(WELL.x - WELL_HALF + WELL_R + WELL_R * cos(a), WELL.z + WELL_R * sin(a)))
	var ports: Array = []
	for at in PORTS:
		ports.append(UnitBody.rect(at.x - 6.3, at.x + 6.3, at.z - 10.2, at.z + 10.2))
	_flat(case_c, PackedVector2Array([Vector2(-HALF + R, FRONT), Vector2(-HALF + R, BACK), Vector2(LOW_X.y, BACK), Vector2(LOW_X.x, FRONT)]), LOW, ports)
	_flat(case_c, PackedVector2Array([Vector2(HIGH_X.x, FRONT), Vector2(HIGH_X.y, BACK), Vector2(HALF - R, BACK), Vector2(HALF - R, FRONT)]), HIGH, [well])
	var up := Vector3(HIGH_X.x - LOW_X.x, HIGH - LOW, 0.0).cross(Vector3(LOW_X.y - LOW_X.x, 0.0, BACK - FRONT)).normalized()
	quad(case_c, Vector3(LOW_X.x, LOW, FRONT), Vector3(LOW_X.y, LOW, BACK), Vector3(HIGH_X.y, HIGH, BACK), Vector3(HIGH_X.x, HIGH, FRONT), up if up.y > 0.0 else -up)
	for s: Array in [[-1.0, LOW], [1.0, HIGH]]:
		var x := HALF * float(s[0])
		var xi := (HALF - R) * float(s[0])
		var h := float(s[1])
		var out := Vector3(s[0], 0.0, 0.0)
		quad(case_c, Vector3(x, h - R, BACK), Vector3(xi, h, BACK), Vector3(xi, h, FRONT), Vector3(x, h - R, FRONT), (out + Vector3.UP).normalized())
		quad(case_c, Vector3(x, 7.2, BACK), Vector3(x, h - R, BACK), Vector3(x, h - R, FRONT), Vector3(x, 7.2, FRONT), out)
		# In under the seam to the foot.
		var foot := (HALF - 4.6) * float(s[0])
		quad(case_c, Vector3(foot, 0.0, BACK), Vector3(x, 7.2, BACK), Vector3(x, 7.2, FRONT), Vector3(foot, 0.0, FRONT), (out + Vector3.DOWN * 0.64).normalized())
	top(case_c, -HALF + 4.6, HALF - 4.6, BACK, FRONT, 0.0, Vector3.DOWN)
	# The front and back walls, the silhouette's two outlines.
	_wall(smooth, LOW_X.x, HIGH_X.x, FRONT, Vector3.BACK, R)
	_wall(smooth, LOW_X.y, HIGH_X.y, BACK, Vector3.FORWARD, R)

	# The well: its walls, its floor, and the 2 x 15-way socket on it.
	for i in well.size():
		var a := well[i]
		var c := well[(i + 1) % well.size()]
		var inward := Vector3(WELL.x - (a.x + c.x) * 0.5, 0.0, WELL.z - (a.y + c.y) * 0.5)
		var n := Vector3(c.y - a.y, 0.0, a.x - c.x).normalized()
		quad(case_c, Vector3(a.x, WELL_FLOOR, a.y), Vector3(a.x, HIGH, a.y), Vector3(c.x, HIGH, c.y), Vector3(c.x, WELL_FLOOR, c.y), n if n.dot(inward) > 0.0 else -n)
	top(cavity, WELL.x - WELL_HALF, WELL.x + WELL_HALF, WELL.z - WELL_R, WELL.z + WELL_R, WELL_FLOOR)
	box(conn, Vector3(WELL.x - 21.0, WELL_FLOOR, WELL.z - 4.5), Vector3(WELL.x + 21.0, 18.0, WELL.z + 4.5), ["-y"])
	top(cavity, WELL.x - 20.2, WELL.x + 20.2, WELL.z - 1.2, WELL.z + 1.2, 18.03)

	# The joystick ports, standing on end, their five-pin rows to the right.
	for at in PORTS:
		var tools := {}
		var colors := {}
		for role: Array in [["metal", conn], ["core", conn], ["cavity", cavity], ["pin", gold]]:
			tools[role[0]] = _st(role[1])
			colors[role[0]] = (role[1] as Array)[1]
		var frame := Transform3D(Basis(Vector3.FORWARD, Vector3.RIGHT, Vector3.UP), at * MM)
		ConnectorShapes.dsub_socket(ConnectorShapes.Sink.new(tools, frame, colors), "E", true, -6.0, false)
		var s := ConnectorShapes.Sink.new(tools, frame, colors)
		ConnectorShapes.walls(s, "cavity", ConnectorShapes.rrect(20.4, 12.6, 0.0, 0), -8.0, 0.5, true)

	# The edge socket toward the computer: a gold contact every 2.54 in the slot, the key pale.
	box(conn, Vector3(10.9 - 36.3, 2.4, FRONT), Vector3(10.9 + 36.3, 12.8, 50.95), ["-z"])
	face(cavity, 10.9 - 35.5, 10.9 + 35.5, 6.0, 9.2, 50.97)
	for i in 28:
		var x := 10.9 + (float(i) - 13.5) * 2.54
		if i == 4:
			face([SOLID, Color8(216, 214, 206)], x - 0.4, x + 0.4, 6.0, 9.2, 50.99)
			continue
		face(gold, x - 0.5, x + 0.5, 6.05, 6.5, 50.99)
		face(gold, x - 0.5, x + 0.5, 8.7, 9.15, 50.99)
	# The printer's window at the back, the board's edge in it.
	face(cavity, 33.5 - HALF, 107.2 - HALF, 1.3, 12.9, BACK - 0.03, Vector3.FORWARD)
	box(tin, Vector3(14.7 - 30.2, 8.1, BACK - 0.03), Vector3(14.7 + 33.1, 9.7, -36.0), ["+z"])
	node("Body", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	# The door, hinged on its back edge.
	var hinge := Vector3(WELL.x, 28.7, WELL.z - WELL_R - 0.25)
	_at = hinge
	var lid := PackedVector2Array()
	for p in well:
		lid.append(Vector2(WELL.x + (p.x - WELL.x) * 0.99, WELL.z + (p.y - WELL.z) * 0.97))
	loft(smooth, lid, [Vector2(HIGH - 1.6, 0.0), Vector2(HIGH - 0.1, 0.0)])
	node("DoorPivot", "", hinge)
	node("Door", "DoorPivot", hinge, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO

	node("PlugAnchor", "", Vector3(10.9, 7.6, 50.95))
	node("CartFloor", "", Vector3(WELL.x, 27.1, WELL.z))
	node("Port1Anchor", "", PORTS[0])
	node("Port2Anchor", "", PORTS[1])
	node("PrinterAnchor", "", Vector3(14.7, 8.9, -36.25))


## A level polygon (x, z) facing up at height `y`, less `cuts`.
func _flat(paint: Array, poly: PackedVector2Array, y: float, cuts: Array) -> void:
	var ring := PackedVector3Array()
	for p in poly:
		ring.append(Vector3(p.x, y, p.y))
	_cap(paint, ring, cuts, Vector3.UP)


## The front's or the back's wall: from the foot up to the two tops and the slope between.
func _wall(paint: Array, low_x: float, high_x: float, z: float, n: Vector3, r: float) -> void:
	var foot := HALF - 4.6
	var poly := PackedVector2Array([Vector2(-foot, 0.0), Vector2(foot, 0.0), Vector2(HALF, 7.2), Vector2(HALF, HIGH - r), Vector2(HALF - r, HIGH),
		Vector2(high_x, HIGH), Vector2(low_x, LOW), Vector2(-HALF + r, LOW), Vector2(-HALF, LOW - r), Vector2(-HALF, 7.2)])
	var idx := Geometry2D.triangulate_polygon(poly)
	for t in range(0, idx.size(), 3):
		var a := poly[idx[t]]
		var b := poly[idx[t + 1]]
		var c := poly[idx[t + 2]]
		tri(paint, Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), Vector3(c.x, c.y, z), n, n, n, n)
