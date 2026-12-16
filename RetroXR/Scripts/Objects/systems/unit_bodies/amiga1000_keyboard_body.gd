## Amiga1000KeyboardBody -- the Amiga 1000's keyboard, built (UnitBody).
##
## The keyboard at its real 406 x 38.8 x 158 mm, laid out from RetroXR-models
## commodore/amiga1000/keyboard (README's node list and params.py; the GLB frame: Y up, +Z
## toward the typist): a low wedge, 24 high at its rounded front edge and 31 at the back, on
## four pads, with two legs folded under its back edge (LegLeftPivot / LegRightPivot, which
## swing down 90 degrees about Z: drawn folded). The 89 caps stand on its top as the GLB's
## do, each Key_<n> on its empty Key_<n>Pivot (the KEYS table, AmigaKeycaps' rows), the
## pivot turned so its -Y is the press (PRESS_DIR, 3.5 down). The lead's 4P4C jack is in the
## back at KeyboardJackAnchor (the cord leaves along -Z). The legends and CAPS LOCK's lamp
## are UnitKeyboard's, put on when the unit wires the caps.
class_name Amiga1000KeyboardBody
extends UnitBody

const HALF_W := 203.0
const FRONT := 79.0
const FRONT_TOP := 24.0
const REAR_TOP := 31.0
const NOSE_R := 7.5
## The way a cap is pressed, and how far (m).
const PRESS_DIR := Vector3(0.0, -0.99902, -0.04426)
const TRAVEL := 0.0035
const KEY_COLOR := Color8(193, 184, 171)
const GRAY_COLOR := Color8(147, 141, 127)
const SPACE_COLOR := Color8(194, 185, 149)

const KEYS: Array = [
	["Esc", "ESC", 27, Vector3(-0.180075, 0.038029, -0.034302), 1.0, 1.0, true, false],
	["F1", "F1", 282, Vector3(-0.149119, 0.038029, -0.034302), 1.25, 1.0, true, false],
	["F2", "F2", 283, Vector3(-0.125306, 0.038029, -0.034302), 1.25, 1.0, true, false],
	["F3", "F3", 284, Vector3(-0.101494, 0.038029, -0.034302), 1.25, 1.0, true, false],
	["F4", "F4", 285, Vector3(-0.077681, 0.038029, -0.034302), 1.25, 1.0, true, false],
	["F5", "F5", 286, Vector3(-0.053869, 0.038029, -0.034302), 1.25, 1.0, true, false],
	["F6", "F6", 287, Vector3(-0.021722, 0.038029, -0.034302), 1.25, 1.0, true, false],
	["F7", "F7", 288, Vector3(0.002091, 0.038029, -0.034302), 1.25, 1.0, true, false],
	["F8", "F8", 289, Vector3(0.025903, 0.038029, -0.034302), 1.25, 1.0, true, false],
	["F9", "F9", 290, Vector3(0.049716, 0.038029, -0.034302), 1.25, 1.0, true, false],
	["F10", "F10", 291, Vector3(0.073528, 0.038029, -0.034302), 1.25, 1.0, true, false],
	["Del", "DEL", 127, Vector3(0.105675, 0.038029, -0.034302), 1.0, 1.0, true, false],
	["Grave", "~\n`", 96, Vector3(-0.177694, 0.036718, -0.013769), 1.25, 1.0, false, false],
	["Digit1", "!\n1", 49, Vector3(-0.156262, 0.036718, -0.013769), 1.0, 1.0, false, false],
	["Digit2", "@\n2", 50, Vector3(-0.137212, 0.036718, -0.013769), 1.0, 1.0, false, false],
	["Digit3", "#\n3", 51, Vector3(-0.118162, 0.036718, -0.013769), 1.0, 1.0, false, false],
	["Digit4", "$\n4", 52, Vector3(-0.099112, 0.036718, -0.013769), 1.0, 1.0, false, false],
	["Digit5", "%\n5", 53, Vector3(-0.080062, 0.036718, -0.013769), 1.0, 1.0, false, false],
	["Digit6", "^\n6", 54, Vector3(-0.061012, 0.036718, -0.013769), 1.0, 1.0, false, false],
	["Digit7", "&\n7", 55, Vector3(-0.041962, 0.036718, -0.013769), 1.0, 1.0, false, false],
	["Digit8", "*\n8", 56, Vector3(-0.022912, 0.036718, -0.013769), 1.0, 1.0, false, false],
	["Digit9", "(\n9", 57, Vector3(-0.003862, 0.036718, -0.013769), 1.0, 1.0, false, false],
	["Digit0", ")\n0", 48, Vector3(0.015188, 0.036718, -0.013769), 1.0, 1.0, false, false],
	["Minus", "_\n-", 45, Vector3(0.034238, 0.036718, -0.013769), 1.0, 1.0, false, false],
	["Equals", "+\n=", 61, Vector3(0.053288, 0.036718, -0.013769), 1.0, 1.0, false, false],
	["Backslash", "|\n\\", 92, Vector3(0.072338, 0.036718, -0.013769), 1.0, 1.0, false, false],
	["BackSpace", "BACK\nSPACE", 8, Vector3(0.098531, 0.036718, -0.013769), 1.75, 1.0, false, false],
	["Tab", "TAB", 9, Vector3(-0.172931, 0.035275, 0.005254), 1.75, 1.0, false, false],
	["Q", "Q", 113, Vector3(-0.146737, 0.035275, 0.005254), 1.0, 1.0, false, false],
	["W", "W", 119, Vector3(-0.127688, 0.035275, 0.005254), 1.0, 1.0, false, false],
	["E", "E", 101, Vector3(-0.108637, 0.035275, 0.005254), 1.0, 1.0, false, false],
	["R", "R", 114, Vector3(-0.089587, 0.035275, 0.005254), 1.0, 1.0, false, false],
	["T", "T", 116, Vector3(-0.070537, 0.035275, 0.005254), 1.0, 1.0, false, false],
	["Y", "Y", 121, Vector3(-0.051487, 0.035275, 0.005254), 1.0, 1.0, false, false],
	["U", "U", 117, Vector3(-0.032438, 0.035275, 0.005254), 1.0, 1.0, false, false],
	["I", "I", 105, Vector3(-0.013387, 0.035275, 0.005254), 1.0, 1.0, false, false],
	["O", "O", 111, Vector3(0.005663, 0.035275, 0.005254), 1.0, 1.0, false, false],
	["P", "P", 112, Vector3(0.024713, 0.035275, 0.005254), 1.0, 1.0, false, false],
	["LeftBracket", "{\n[", 91, Vector3(0.043763, 0.035275, 0.005254), 1.0, 1.0, false, false],
	["RightBracket", "}\n]", 93, Vector3(0.062813, 0.035275, 0.005254), 1.0, 1.0, false, false],
	["Return", "RETURN", 13, Vector3(0.077100, 0.034653, 0.014770), 2.0, 2.0, false, false],
	["Help", "HELP", 277, Vector3(0.105675, 0.035275, 0.005254), 1.0, 1.0, false, false],
	["Ctrl", "CTRL", 306, Vector3(-0.180075, 0.034031, 0.024286), 1.0, 1.0, false, false],
	["CapsLock", "CAPS\nLOCK", 301, Vector3(-0.161025, 0.034031, 0.024286), 1.0, 1.0, false, true],
	["A", "A", 97, Vector3(-0.141975, 0.034031, 0.024286), 1.0, 1.0, false, false],
	["S", "S", 115, Vector3(-0.122925, 0.034031, 0.024286), 1.0, 1.0, false, false],
	["D", "D", 100, Vector3(-0.103875, 0.034031, 0.024286), 1.0, 1.0, false, false],
	["F", "F", 102, Vector3(-0.084825, 0.034031, 0.024286), 1.0, 1.0, false, false],
	["G", "G", 103, Vector3(-0.065775, 0.034031, 0.024286), 1.0, 1.0, false, false],
	["H", "H", 104, Vector3(-0.046725, 0.034031, 0.024286), 1.0, 1.0, false, false],
	["J", "J", 106, Vector3(-0.027675, 0.034031, 0.024286), 1.0, 1.0, false, false],
	["K", "K", 107, Vector3(-0.008625, 0.034031, 0.024286), 1.0, 1.0, false, false],
	["L", "L", 108, Vector3(0.010425, 0.034031, 0.024286), 1.0, 1.0, false, false],
	["Semicolon", ":\n;", 59, Vector3(0.029475, 0.034031, 0.024286), 1.0, 1.0, false, false],
	["Quote", "\"\n'", 39, Vector3(0.048525, 0.034031, 0.024286), 1.0, 1.0, false, false],
	["Up", "^", 273, Vector3(0.105675, 0.034031, 0.024286), 1.0, 1.0, false, false],
	["LeftShift", "SHIFT", 304, Vector3(-0.165311, 0.033387, 0.043345), 2.55, 1.0, false, false],
	["Z", "Z", 122, Vector3(-0.131498, 0.033387, 0.043345), 1.0, 1.0, false, false],
	["X", "X", 120, Vector3(-0.112447, 0.033387, 0.043345), 1.0, 1.0, false, false],
	["C", "C", 99, Vector3(-0.093397, 0.033387, 0.043345), 1.0, 1.0, false, false],
	["V", "V", 118, Vector3(-0.074347, 0.033387, 0.043345), 1.0, 1.0, false, false],
	["B", "B", 98, Vector3(-0.055297, 0.033387, 0.043345), 1.0, 1.0, false, false],
	["N", "N", 110, Vector3(-0.036247, 0.033387, 0.043345), 1.0, 1.0, false, false],
	["M", "M", 109, Vector3(-0.017197, 0.033387, 0.043345), 1.0, 1.0, false, false],
	["Comma", "<\n,", 44, Vector3(0.001853, 0.033387, 0.043345), 1.0, 1.0, false, false],
	["Period", ">\n.", 46, Vector3(0.020903, 0.033387, 0.043345), 1.0, 1.0, false, false],
	["Slash", "?\n/", 47, Vector3(0.039953, 0.033387, 0.043345), 1.0, 1.0, false, false],
	["RightShift", "SHIFT", 303, Vector3(0.068051, 0.033387, 0.043345), 1.95, 1.0, false, false],
	["Left", "<", 276, Vector3(0.096150, 0.033387, 0.043345), 1.0, 1.0, false, false],
	["Right", ">", 275, Vector3(0.115200, 0.033387, 0.043345), 1.0, 1.0, false, false],
	["LeftAlt", "ALT", 308, Vector3(-0.152929, 0.032543, 0.062395), 1.25, 1.0, false, false],
	["LeftAmiga", "A", 311, Vector3(-0.129116, 0.032543, 0.062395), 1.25, 1.0, false, false],
	["Space", "", 32, Vector3(-0.046249, 0.032543, 0.062395), 7.45, 1.0, false, false],
	["RightAmiga", "A", 312, Vector3(0.036619, 0.032543, 0.062395), 1.25, 1.0, false, false],
	["RightAlt", "ALT", 307, Vector3(0.060431, 0.032543, 0.062395), 1.25, 1.0, false, false],
	["Down", "v", 274, Vector3(0.105675, 0.032543, 0.062395), 1.0, 1.0, false, false],
	["KP7", "7", 263, Vector3(0.143775, 0.036718, -0.013769), 1.0, 1.0, false, false],
	["KP8", "8", 264, Vector3(0.162825, 0.036718, -0.013769), 1.0, 1.0, false, false],
	["KP9", "9", 265, Vector3(0.181875, 0.036718, -0.013769), 1.0, 1.0, false, false],
	["KP4", "4", 260, Vector3(0.143775, 0.035275, 0.005254), 1.0, 1.0, false, false],
	["KP5", "5", 261, Vector3(0.162825, 0.035275, 0.005254), 1.0, 1.0, false, false],
	["KP6", "6", 262, Vector3(0.181875, 0.035275, 0.005254), 1.0, 1.0, false, false],
	["KP1", "1", 257, Vector3(0.143775, 0.034031, 0.024286), 1.0, 1.0, false, false],
	["KP2", "2", 258, Vector3(0.162825, 0.034031, 0.024286), 1.0, 1.0, false, false],
	["KP3", "3", 259, Vector3(0.181875, 0.034031, 0.024286), 1.0, 1.0, false, false],
	["KP0", "0", 256, Vector3(0.153300, 0.033387, 0.043345), 2.0, 1.0, false, false],
	["KPPeriod", ".", 266, Vector3(0.181875, 0.033387, 0.043345), 1.0, 1.0, false, false],
	["KPMinus", "-", 269, Vector3(0.143775, 0.032543, 0.062395), 1.0, 1.0, false, false],
	["KPEnter", "ENTER", 271, Vector3(0.172350, 0.032543, 0.062395), 2.0, 1.0, false, false],
]


## The top's height at `z` (mm): the slope from the back's 31 to the front's 24.
static func top_at(z: float) -> float:
	return REAR_TOP + (FRONT_TOP - REAR_TOP) * (z + FRONT) / (2.0 * FRONT)


func _build() -> void:
	offset_mm = Vector3(0.0, -19.4, 0.0)
	var case_c := [SOLID, Color8(198, 186, 160)]
	var shade := [SOLID, Color8(180, 169, 145)]
	var black := [SOLID, Color8(24, 24, 24)]
	var cavity := [CAVITY, Color8(4, 4, 4)]

	# The side profile (z, y): flat bottom, the front's nose rolled, the sloped top, the
	# back's top edge rolled 2; drawn across the width with its ends capped.
	var prof := PackedVector2Array([Vector2(-FRONT, 2.0), Vector2(FRONT, 2.0), Vector2(FRONT, FRONT_TOP - NOSE_R)])
	for i in range(1, 7):
		var a := PI * 0.5 * float(i) / 6.0
		prof.append(Vector2(FRONT - NOSE_R + NOSE_R * cos(a), FRONT_TOP - NOSE_R + NOSE_R * sin(a)))
	prof.append(Vector2(-FRONT + 2.0, REAR_TOP))
	prof.append(Vector2(-FRONT, REAR_TOP - 2.0))
	var n := prof.size()
	for i in n:
		var p := prof[i]
		var q := prof[(i + 1) % n]
		quad(case_c, Vector3(-HALF_W, p.y, p.x), Vector3(HALF_W, p.y, p.x), Vector3(HALF_W, q.y, q.x),
			Vector3(-HALF_W, q.y, q.x), _out3(p, q))
	var idx := Geometry2D.triangulate_polygon(prof)
	for s: float in [-1.0, 1.0]:
		for t in range(0, idx.size(), 3):
			var a := prof[idx[t]]
			var b := prof[idx[t + 1]]
			var c := prof[idx[t + 2]]
			var nn := Vector3(s, 0, 0)
			tri(case_c, Vector3(HALF_W * s, a.y, a.x), Vector3(HALF_W * s, b.y, b.x), Vector3(HALF_W * s, c.y, c.x), nn, nn, nn, nn)
	# The four pads, the seam round it 6 up, the badge's pocket on the top.
	for at: Vector2 in [Vector2(-159.0, -41.0), Vector2(159.0, -41.0), Vector2(-159.0, 62.5), Vector2(159.0, 62.5)]:
		box(black, Vector3(at.x - 9.0, 0.0, at.y - 9.0), Vector3(at.x + 9.0, 2.0, at.y + 9.0))
	for s: float in [-1.0, 1.0]:
		quad(shade, Vector3((HALF_W + 0.02) * s, 5.6, -FRONT), Vector3((HALF_W + 0.02) * s, 6.4, -FRONT),
			Vector3((HALF_W + 0.02) * s, 6.4, FRONT), Vector3((HALF_W + 0.02) * s, 5.6, FRONT), Vector3(s, 0, 0))
	face(shade, -HALF_W, HALF_W, 5.6, 6.4, FRONT + 0.02)
	var bz := -FRONT + 17.0
	var by := top_at(bz) + 0.05
	quad(shade, Vector3(176.5, top_at(bz - 7.25) + 0.05, bz - 7.25), Vector3(191.5, top_at(bz - 7.25) + 0.05, bz - 7.25),
		Vector3(191.5, top_at(bz + 7.25) + 0.05, bz + 7.25), Vector3(176.5, top_at(bz + 7.25) + 0.05, bz + 7.25), Vector3.UP)
	# The lead's 4P4C jack in the back (amiga_ports.keyboard_jack, as the computer's KYBD),
	# its housing standing 1.5 out of the back, latch slot down, the opening's middle on the
	# anchor; and the cord's own plug latched in it (the keyboard-plug item, the A1000's
	# other end of the same cord).
	var jack_at := Vector3(-104.0, 10.1, -FRONT)
	var paints := {"core": black, "cavity": cavity, "gold": [METAL, Color8(212, 175, 90)]}
	var sts := {}
	var colors := {}
	for role: String in paints:
		sts[role] = _st(paints[role])
		colors[role] = (paints[role] as Array)[1]
	var face_at := jack_at + Vector3(0.0, 0.0, -1.5)
	var js := ConnectorShapes.Sink.new(sts, Transform3D(Basis(Vector3.UP, PI), (face_at - Vector3(0.0, ConnectorShapes.KBD_OPEN_Y, 0.0)) * MM), colors)
	ConnectorShapes.modular_jack(js, 1.5, 1.45)
	var plug_paint := {"clear": [GLASS, ConnectorShapes.MODULAR_PAINT["clear"]], "gold": [METAL, ConnectorShapes.MODULAR_PAINT["gold"]],
		"rubber": [SOLID, ConnectorShapes.MODULAR_PAINT["rubber"]]}
	for w: String in ["wire_black", "wire_red", "wire_green", "wire_yellow"]:
		plug_paint[w] = [SOLID, ConnectorShapes.MODULAR_PAINT[w]]
	var psts := {}
	var pcolors := {}
	for role: String in plug_paint:
		psts[role] = _st(plug_paint[role])
		pcolors[role] = (plug_paint[role] as Array)[1]
	# In the jack from behind: the plug's +Z into the keyboard (+Z), its latch (+Y) down.
	var ps := ConnectorShapes.Sink.new(psts, Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, 1)), face_at * MM), pcolors)
	ConnectorShapes.modular_plug(ps)
	node("Body", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	node("KeyboardJackAnchor", "", Vector3(-104.0, 10.1, -FRONT))
	node("BadgeAnchor", "", Vector3(184.0, by, bz))

	# The legs, folded flat under the back edge (a mod's model swings them 90 about Z).
	for side: Array in [["LegLeft", -188.0], ["LegRight", 188.0]]:
		var at := Vector3(float(side[1]), 4.0, -67.5)
		_at = at
		box(shade, at + Vector3(-1.5, -3.8, -6.0), at + Vector3(1.5, -2.0, 6.0))
		node(str(side[0]) + "Pivot", "", at)
		node(str(side[0]), str(side[0]) + "Pivot", at, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO

	# The caps, each on its pivot (turned so -Y is the press).
	var turn := AmigaKeycaps.cap_basis(PRESS_DIR)
	for row: Array in KEYS:
		var at_mm := (row[3] as Vector3) * 1000.0
		var upper := float(AmigaKeycaps.RETURN_UPPER_U["a1000"]) if int(row[2]) == 13 else 0.0
		var mesh := AmigaKeycaps.cap_mesh(float(row[4]), float(row[5]), upper)
		var color := GRAY_COLOR if bool(row[6]) else (SPACE_COLOR if int(row[2]) == 32 else KEY_COLOR)
		mesh.surface_set_material(0, AmigaKeycaps.material(color, 0.55))
		_nodes.append(["Key_%sPivot" % row[0], "", Transform3D(turn, at_mm * MM), null, at_mm])
		_nodes.append(["Key_%s" % row[0], "Key_%sPivot" % row[0], Transform3D.IDENTITY, mesh, at_mm])


## The outward normal of the profile's edge p -> q, in 3D (x across, y up, z the profile's x).
static func _out3(p: Vector2, q: Vector2) -> Vector3:
	var d := q - p
	var o := Vector2(d.y, -d.x).normalized()
	return Vector3(0.0, o.y, o.x)
