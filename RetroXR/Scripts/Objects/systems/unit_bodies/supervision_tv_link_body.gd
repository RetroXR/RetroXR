## SupervisionTvLinkBody -- the TV-Link's base (Watara 9307) for the Supervision, built (UnitBody): the cradle the handheld
## lies in, the game card's slot under its front, and VIDEO, AUDIO, DC 9V and CONNECT SUPERVISION on its back.
##
## From RetroXR-models watara/supervision/tv-link (params.py, README.md; about 3 percent, from photographs): 168.6 x 81.9 x
## 249.9 mm, Y up from the table, +Z the front.
class_name SupervisionTvLinkBody
extends HandheldShellBody

const SHELL := [SOLID, Color8(208, 204, 196)]
const PRINT := [SOLID, Color8(44, 44, 46)]
const BACK := -132.1
const REAR_Y := 20.1


func _build() -> void:
	offset_mm = Vector3(0.0, -40.942, 7.2)
	# The pan and its floor, the bay open underneath and the card's slot under the front. Drawn across X.
	var side := func(x0: float, x1: float, outline: Array) -> void:
		_xf = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
		var section := PackedVector2Array()
		for p: Vector2 in outline:
			section.append(Vector2(-p.x, p.y))
		extrude(SHELL, section, x0, x1)
		_xf = Transform3D.IDENTITY
	# (z, y) outlines: the floor and the slope to the back, between the arms' lines.
	const FRONT := 117.7
	var middle := [Vector2(FRONT, 22.0), Vector2(FRONT, 44.0), Vector2(94.0, 52.0), Vector2(91.4, 29.1), Vector2(-8.9, 29.1), Vector2(-94.0, 72.5), Vector2(BACK, 72.5), Vector2(BACK, 20.0)]
	side.call(-29.5, 29.5, middle)
	var flank := middle.duplicate()
	flank[5] = Vector2(-106.4, 78.3)
	flank[6] = Vector2(BACK, 78.3)
	side.call(-56.0, -29.5, flank)
	side.call(29.5, 56.0, flank)
	for s: Array in [[-84.0, -56.0], [56.0, 84.0]]:
		side.call(s[0], s[1], [Vector2(78.0, 2.6), Vector2(102.0, 22.0), Vector2(98.0, 44.0), Vector2(6.0, 55.7), Vector2(-6.0, 53.0), Vector2(-8.9, 31.0),
			Vector2(-104.0, 81.8), Vector2(BACK, 78.6), Vector2(BACK, 9.4), Vector2(-124.0, 2.6)])
	# Under the floor: the tub's walls round the bay, and the slot's roof ahead of it.
	box(SHELL, Vector3(-56.0, 2.6, BACK), Vector3(56.0, 20.0, -93.5))
	box(SHELL, Vector3(-56.0, 2.6, -93.5), Vector3(-30.5, 20.0, 57.9))
	box(SHELL, Vector3(30.5, 2.6, -93.5), Vector3(56.0, 20.0, 57.9))
	box(SHELL, Vector3(-30.5, 2.6, -33.5), Vector3(30.5, 20.0, 57.9))
	box(BLACK, Vector3(-28.0, 11.5, 57.9), Vector3(28.0, 20.0, 60.0), ["-z"])
	for x: float in [-1.0, 1.0]:
		box(SHELL, Vector3(29.5 if x > 0 else -56.0, 9.0, 57.9), Vector3(56.0 if x > 0 else -29.5, 22.0, 100.0))
	for at: Vector2 in [Vector2(-43.0, -92.5), Vector2(43.0, -92.5), Vector2(-43.0, 34.5), Vector2(43.0, 34.5)]:
		tube([SOLID, Color8(52, 50, 48)], Vector3(at.x, 2.6, at.y), Vector3.DOWN, 7.2, 2.6, 12)
	# The five long lines on the slope.
	for i in 5:
		var z0 := -14.0 - 7.6 * i
		_line(z0)
	# The back: the header and DC 9V, then the three phono sockets, their mouths flush with the wall.
	face(MATTE, 14.0, 56.0, REAR_Y - 5.0, REAR_Y + 5.0, BACK - 0.03, Vector3.FORWARD)
	face(HOLE, 32.8, 53.2, REAR_Y - 3.4, REAR_Y + 3.4, BACK - 0.05, Vector3.FORWARD)
	for ring: Array in [[HOLE, 2.8, 0.06], [STEEL, 1.0, 0.08]]:
		tube(ring[0], Vector3(20.5, REAR_Y, BACK + 1.0), Vector3.FORWARD, ring[1], 1.0 + float(ring[2]), 12)
	for jack: Array in [[-15.0, Color8(222, 220, 212)], [-31.0, Color8(26, 26, 28)], [-66.0, Color8(176, 36, 48)]]:
		for ring: Array in [[HOLE, 6.4, 0.03], [STEEL, 4.2, 0.05], [[SOLID, jack[1]], 3.6, 0.07], [HOLE, 1.6, 0.09]]:
			tube(ring[0], Vector3(jack[0], REAR_Y, BACK + 1.0), Vector3.FORWARD, ring[1], 1.0 + float(ring[2]), 14)
	# COMM on the right, the switch's slit on the left.
	box(MATTE, Vector3(83.9, 12.9, -17.3), Vector3(84.1, 27.1, 5.3))
	quad(HOLE, Vector3(-84.05, 15.5, -66.0), Vector3(-84.05, 19.7, -66.0), Vector3(-84.05, 19.7, -56.0), Vector3(-84.05, 15.5, -56.0), Vector3.LEFT)
	node("Body", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	tube(named_lamp(Color8(84, 82, 78)), Vector3(-66.9, 47.5, 19.0), Vector3.UP, 1.6, 7.4, 8)
	node("PowerLamp", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	part("PowerSwitch", "", Vector3(-78.5, 17.6, -62.6), func() -> void:
		box(MATTE, Vector3(-84.7, 15.7, -64.8), Vector3(-83.0, 18.2, -60.4), ["+x"]))
	cover("BatteryDoor", "", Vector3(0.0, 3.6, -31.3), Vector3(-32.6, 1.9, -95.7), Vector3(32.6, 2.55, -31.3), SHELL)
	for i in 4:
		var turned := i % 2 == 0
		node("BatteryAA%d" % (i + 1), "", Vector3((i - 1.5) * 14.9, 12.55, -59.05 if turned else -67.95),
			Quaternion(0, 0, -1, 0) if turned else Quaternion(-1, 0, 0, 0))
	# INSERT GAME CARD HERE: its arrow, over the slot. Pressed, it hands the card back.
	_at = Vector3(0.0, 25.0, FRONT)
	tri(PRINT, Vector3(-4.0, 27.0, FRONT + 0.05), Vector3(4.0, 27.0, FRONT + 0.05), Vector3(0.0, 23.0, FRONT + 0.05), Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK)
	node("EjectButton", "", Vector3(0.0, 25.0, FRONT), Quaternion.IDENTITY, true)
	_at = Vector3.ZERO
	# The card, label down, its board edge to the back: where its own middle comes to rest.
	var lying := Quaternion(Vector3.RIGHT, deg_to_rad(93.0))
	node("CartAnchor", "", Vector3(0.0, 16.5, 57.9), lying)
	node("CardMiddle", "", Vector3(0.0, 16.5, 57.9) + lying * Vector3(0.0, 29.2, 2.2), lying)
	node("ConsoleAnchor", "", Vector3(0.0, 29.1, 2.1))
	node("CommPort", "", Vector3(76.9, 20.6, -6.0))
	node("ConnectPort", "", Vector3(43.0, REAR_Y, BACK))
	node("DCPort", "", Vector3(20.5, REAR_Y, BACK))
	node("AudioPort", "", Vector3(-15.0, REAR_Y, BACK))
	node("VideoPort", "", Vector3(-31.0, REAR_Y, BACK))
	node("RFPort", "", Vector3(-66.0, REAR_Y, BACK))


func _line(z: float) -> void:
	var slope := (72.5 - 29.1) / (94.0 - 8.9)
	var y := 29.1 + (-8.9 - z) * slope
	var n := Vector3(0.0, 1.0, slope).normalized()
	var up := n * 0.55
	var a := Vector3(-29.0, y, z)
	var b := Vector3(29.0, y, z)
	var along := Vector3(0.0, slope, -1.0).normalized() * 1.1
	quad(SHELL, a + up, b + up, b + along + up, a + along + up, n)
	quad(SHELL, a, b, b + up, a + up, -along.normalized())
	quad(SHELL, a + along, b + along, b + along + up, a + along + up, along.normalized())
