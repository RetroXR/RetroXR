## AtariSf354Body -- the Atari SF354 3.5-inch floppy drive, built (UnitBody).
##
## 142 x 62 x 239 mm, laid out from RetroXR-models atari/520st/disk-drive (params.py; the GLB
## frame: Y up from the table, +Z the front, the front face at z 119.4): the 520ST's warm gray case
## with its slanted ribs over the back half, the slot with the thumb recess through its middle, the
## busy lamp (BusyLED), the eject button (EjectButtonPivot, pressed straight in), and at the back In
## and Out (InAnchor, OutAnchor: the 14-pin DINs; In takes the computer's cable, Out the next
## drive's), Power (the 5-pin DIN) and the power switch, drawn.
class_name AtariSf354Body
extends UnitBody

const TOP := 62.1
const FRONT := 119.4
const HALF_W := 71.0
const WALL := -115.8
const IN := Vector3(41.2, 36.9, -117.2)
const OUT := Vector3(15.6, 36.9, -117.2)
const POWER := Vector3(-20.2, 34.7, -117.2)


func _build() -> void:
	# Centred on the GLB's bounds (the button 6.7 out in front, the rocker 2.6 behind).
	offset_mm = Vector3(0.0, -TOP * 0.5, -2.05)
	var case_c := [SOLID, Color8(184, 182, 171)]
	var shade := [SOLID, Color8(140, 138, 128)]
	var black := [SOLID, Color8(26, 26, 27)]
	var cavity := [CAVITY, Color8(5, 5, 5)]
	var badge := [METAL, Color8(196, 197, 198)]
	var section := PackedVector2Array([Vector2(-HALF_W, 9.6), Vector2(HALF_W, 9.6), Vector2(HALF_W, 16.0), Vector2(69.6, TOP - 1.4),
		Vector2(68.2, TOP), Vector2(-68.2, TOP), Vector2(-69.6, TOP - 1.4), Vector2(-HALF_W, 16.0)])
	extrude(case_c, section, WALL, FRONT)
	# The back's frame round its sockets.
	box(case_c, Vector3(-70.0, 48.6, -FRONT), Vector3(70.0, TOP - 1.0, WALL), ["+z"])
	box(case_c, Vector3(-70.0, 9.6, -FRONT), Vector3(70.0, 25.0, WALL), ["+z"])
	box(case_c, Vector3(53.0, 25.0, -FRONT), Vector3(70.0, 48.6, WALL), ["+z"])
	box(case_c, Vector3(-70.0, 25.0, -FRONT), Vector3(-31.5, 48.6, WALL), ["+z"])
	box(shade, Vector3(-66.2, 4.1, -110.0), Vector3(66.2, 9.6, 110.0), ["+y"])
	for x: float in [-48.7, 48.7]:
		for z: float in [-94.6, 94.8]:
			tube(black, Vector3(x, 4.1, z), Vector3.DOWN, 6.4, 4.1, 10)
	# The ribs: 17 slanted grooves over the back half and on down the back.
	for i in 17:
		var x := -60.6 + 7.13 * float(i) + 3.5
		var z0 := FRONT - 167.64
		var clip := PackedVector2Array([Vector2(-60.6, z0), Vector2(60.6, z0), Vector2(60.6, -FRONT), Vector2(-60.6, -FRONT)])
		for shift: float in [0.0, 71.16]:
			var from := x - shift
			var strip := PackedVector2Array([Vector2(from - 1.7, z0), Vector2(from + 1.7, z0), Vector2(from + 1.7 + 71.16, -FRONT), Vector2(from - 1.7 + 71.16, -FRONT)])
			for piece: PackedVector2Array in Geometry2D.intersect_polygons(strip, clip):
				var idx := Geometry2D.triangulate_polygon(piece)
				for t in range(0, idx.size(), 3):
					var p: Array[Vector3] = []
					for k in 3:
						p.append(Vector3(piece[idx[t + k]].x, TOP + 0.04, piece[idx[t + k]].y))
					tri(shade, p[0], p[1], p[2], Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP)
		face(shade, x - 1.7, x + 1.7, 51.8, TOP - 1.0, -FRONT - 0.03, Vector3.FORWARD)
	# The badge, slanted in the top's front.
	quad(badge, Vector3(-59.8, TOP + 0.05, FRONT - 13.45), Vector3(51.9, TOP + 0.05, FRONT - 13.45),
		Vector3(61.7, TOP + 0.05, FRONT - 23.3), Vector3(-49.4, TOP + 0.05, FRONT - 23.3), Vector3.UP)
	# The front: the slot's wings, the thumb recess, the disk's slot, the eject button's hole.
	var fz := FRONT + 0.02
	face(shade, -49.2, 50.2, 34.7, 44.3, fz)
	face([SOLID, Color8(48, 52, 54)], -21.9, 17.6, 22.4, 49.6, fz + 0.02)
	face(cavity, -46.0, 47.0, 35.4, 39.2, fz + 0.04)
	face(cavity, 27.4, 43.2, 23.6, 30.3, fz)
	face(shade, -68.4, 68.4, 15.4, 15.9, fz)
	node("Body", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	round_din(IN, "14", absf(IN.z - WALL), 1.1)
	round_din(OUT, "14", absf(OUT.z - WALL), 1.1)
	round_din(POWER, "180", absf(POWER.z - WALL), 1.1)
	box(black, Vector3(-48.2, 25.9, -122.0), Vector3(-36.2, 37.9, -FRONT), ["+z"])
	node("Rear", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	var eject := Vector3(35.3, 26.95, 126.1)
	_at = eject
	box([GLOSS, Color8(208, 209, 209)], Vector3(28.0, 24.2, FRONT), Vector3(42.6, 29.7, 126.1), ["-z"])
	node("EjectButtonPivot", "", eject)
	node("EjectButton", "EjectButtonPivot", eject, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO

	quad([UnitBody.lamp(Color8(74, 14, 34)), Color.WHITE], Vector3(32.3, 48.7, fz + 0.04), Vector3(34.6, 48.7, fz + 0.04),
		Vector3(39.5, 54.0, fz + 0.04), Vector3(37.3, 54.0, fz + 0.04), Vector3.BACK)
	node("BusyLED", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	node("DiskAnchor", "", Vector3(0.5, 37.2, 66.9), Quaternion(-0.70711, 0.0, 0.0, 0.70711))
	node("InAnchor", "", IN)
	node("OutAnchor", "", OUT)
	node("DCInPort", "", POWER)
