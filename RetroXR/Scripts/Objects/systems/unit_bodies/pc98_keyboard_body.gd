## Pc98KeyboardBody -- the PC-9800 series keyboard of 1987 on, built (UnitBody): the PC-9801RX2's.
##
## 435 x 34 x 180 mm, laid out from RetroXR-models nec/pc98/keyboard (params.py and
## exports/keymap.json; the GLB frame: Y up, +Z toward the typist): a cream top shell whose deck falls
## 5 degrees to a thin front lip, the band across its back flatter, over a gray lower shell. The 106
## caps stand on their pivots as the GLB's do (the KEYS table, AmigaKeycaps' rows), each pivot's -Y the
## press. The cord is fixed: it leaves under the back edge at CordAnchor, along -Z.
##
## A key whose code is negative is one np2kai has no key for (KANA, the keypad's comma, vf1 to vf5):
## its cap moves and nothing is sent (UnitKeyboard). CAPS locks down, as the real key does. Its lamp is
## CapsLamp on the slate panel; KanaLamp stays dark. The Japanese legends are left off.
class_name Pc98KeyboardBody
extends UnitBody

const HALF_W := 217.5
const BACK := -90.0
const FRONT := 90.0
## The way a cap is pressed, and how far (m).
const PRESS_DIR := Vector3(0.0, -0.99619, -0.08716)
const TRAVEL := 0.0038
## RETURN's upper row in key units: WIDER than its lower one, the L the other way up from the Amiga's.
const RETURN_UPPER_U := 1.75
## Its lower row's middle stands this far (m) from its pivot, which is the middle of the whole cap.
const RETURN_AT := Vector3(-0.00116, 0.0, 0.0)
const KEY_COLOR := Color8(219, 212, 188)
const GRAY_COLOR := Color8(172, 174, 165)

const KEYS: Array = [
	["Stop", "STOP", 19, Vector3(-0.197644, 0.033045, -0.047939), 1.0, 1.0, true, false],
	["Copy", "COPY", 316, Vector3(-0.173831, 0.033045, -0.047939), 1.0, 1.0, true, false],
	["F1", "F1", 282, Vector3(-0.147637, 0.033045, -0.047939), 1.25, 1.0, true, false],
	["F2", "F2", 283, Vector3(-0.123825, 0.033045, -0.047939), 1.25, 1.0, true, false],
	["F3", "F3", 284, Vector3(-0.100012, 0.033045, -0.047939), 1.25, 1.0, true, false],
	["F4", "F4", 285, Vector3(-0.076200, 0.033045, -0.047939), 1.25, 1.0, true, false],
	["F5", "F5", 286, Vector3(-0.052387, 0.033045, -0.047939), 1.25, 1.0, true, false],
	["F6", "F6", 287, Vector3(-0.023812, 0.033045, -0.047939), 1.25, 1.0, true, false],
	["F7", "F7", 288, Vector3(0.000000, 0.033045, -0.047939), 1.25, 1.0, true, false],
	["F8", "F8", 289, Vector3(0.023813, 0.033045, -0.047939), 1.25, 1.0, true, false],
	["F9", "F9", 290, Vector3(0.047625, 0.033045, -0.047939), 1.25, 1.0, true, false],
	["F10", "F10", 291, Vector3(0.071438, 0.033045, -0.047939), 1.25, 1.0, true, false],
	["VF1", "vf1", -3, Vector3(0.100013, 0.033045, -0.047939), 1.25, 1.0, true, false],
	["VF2", "vf2", -4, Vector3(0.123825, 0.033045, -0.047939), 1.25, 1.0, true, false],
	["VF3", "vf3", -5, Vector3(0.147638, 0.033045, -0.047939), 1.25, 1.0, true, false],
	["VF4", "vf4", -6, Vector3(0.171450, 0.033045, -0.047939), 1.25, 1.0, true, false],
	["VF5", "vf5", -7, Vector3(0.195263, 0.033045, -0.047939), 1.25, 1.0, true, false],
	["Esc", "ESC", 27, Vector3(-0.195262, 0.029522, -0.019137), 1.25, 1.0, true, false],
	["Digit1", "!\n1", 49, Vector3(-0.173831, 0.029522, -0.019137), 1.0, 1.0, false, false],
	["Digit2", "\"\n2", 50, Vector3(-0.154781, 0.029522, -0.019137), 1.0, 1.0, false, false],
	["Digit3", "#\n3", 51, Vector3(-0.135731, 0.029522, -0.019137), 1.0, 1.0, false, false],
	["Digit4", "$\n4", 52, Vector3(-0.116681, 0.029522, -0.019137), 1.0, 1.0, false, false],
	["Digit5", "%\n5", 53, Vector3(-0.097631, 0.029522, -0.019137), 1.0, 1.0, false, false],
	["Digit6", "&\n6", 54, Vector3(-0.078581, 0.029522, -0.019137), 1.0, 1.0, false, false],
	["Digit7", "'\n7", 55, Vector3(-0.059531, 0.029522, -0.019137), 1.0, 1.0, false, false],
	["Digit8", "(\n8", 56, Vector3(-0.040481, 0.029522, -0.019137), 1.0, 1.0, false, false],
	["Digit9", ")\n9", 57, Vector3(-0.021431, 0.029522, -0.019137), 1.0, 1.0, false, false],
	["Digit0", "0", 48, Vector3(-0.002381, 0.029522, -0.019137), 1.0, 1.0, false, false],
	["Minus", "=\n-", 45, Vector3(0.016669, 0.029522, -0.019137), 1.0, 1.0, false, false],
	["Caret", "`\n^", 61, Vector3(0.035719, 0.029522, -0.019137), 1.0, 1.0, false, false],
	["Yen", "|\n¥", 92, Vector3(0.054769, 0.029522, -0.019137), 1.0, 1.0, false, false],
	["BackSpace", "BS", 8, Vector3(0.076200, 0.029522, -0.019137), 1.25, 1.0, true, false],
	["Insert", "INS", 277, Vector3(0.097631, 0.029522, -0.019137), 1.0, 1.0, true, false],
	["Delete", "DEL", 127, Vector3(0.116681, 0.029522, -0.019137), 1.0, 1.0, true, false],
	["HomeClr", "HOME\nCLR", 278, Vector3(0.140494, 0.029522, -0.019137), 1.0, 1.0, true, false],
	["Help", "HELP", 279, Vector3(0.159544, 0.029522, -0.019137), 1.0, 1.0, true, false],
	["KPMinus", "-", 269, Vector3(0.178594, 0.029522, -0.019137), 1.0, 1.0, true, false],
	["KPSlash", "/", 267, Vector3(0.197644, 0.029522, -0.019137), 1.0, 1.0, true, false],
	["Tab", "TAB", 9, Vector3(-0.190500, 0.027861, -0.000159), 1.75, 1.0, true, false],
	["Q", "Q", 113, Vector3(-0.164306, 0.027861, -0.000159), 1.0, 1.0, false, false],
	["W", "W", 119, Vector3(-0.145256, 0.027861, -0.000159), 1.0, 1.0, false, false],
	["E", "E", 101, Vector3(-0.126206, 0.027861, -0.000159), 1.0, 1.0, false, false],
	["R", "R", 114, Vector3(-0.107156, 0.027861, -0.000159), 1.0, 1.0, false, false],
	["T", "T", 116, Vector3(-0.088106, 0.027861, -0.000159), 1.0, 1.0, false, false],
	["Y", "Y", 121, Vector3(-0.069056, 0.027861, -0.000159), 1.0, 1.0, false, false],
	["U", "U", 117, Vector3(-0.050006, 0.027861, -0.000159), 1.0, 1.0, false, false],
	["I", "I", 105, Vector3(-0.030956, 0.027861, -0.000159), 1.0, 1.0, false, false],
	["O", "O", 111, Vector3(-0.011906, 0.027861, -0.000159), 1.0, 1.0, false, false],
	["P", "P", 112, Vector3(0.007144, 0.027861, -0.000159), 1.0, 1.0, false, false],
	["At", "~\n@", 64, Vector3(0.026194, 0.027861, -0.000159), 1.0, 1.0, false, false],
	["LeftBracket", "{\n[", 91, Vector3(0.045244, 0.027861, -0.000159), 1.0, 1.0, false, false],
	["RollUp", "ROLL\nUP", 280, Vector3(0.097631, 0.027861, -0.000159), 1.0, 1.0, true, false],
	["RollDown", "ROLL\nDOWN", 281, Vector3(0.116681, 0.027861, -0.000159), 1.0, 1.0, true, false],
	["KP7", "7", 263, Vector3(0.140494, 0.027861, -0.000159), 1.0, 1.0, false, false],
	["KP8", "8", 264, Vector3(0.159544, 0.027861, -0.000159), 1.0, 1.0, false, false],
	["KP9", "9", 265, Vector3(0.178594, 0.027861, -0.000159), 1.0, 1.0, false, false],
	["KPAsterisk", "*", 268, Vector3(0.197644, 0.027861, -0.000159), 1.0, 1.0, true, false],
	["Ctrl", "CTRL", 306, Vector3(-0.197644, 0.026201, 0.018818), 1.0, 1.0, true, false],
	["CapsLock", "CAPS", 301, Vector3(-0.178594, 0.026201, 0.018818), 1.0, 1.0, true, false],
	["A", "A", 97, Vector3(-0.159544, 0.026201, 0.018818), 1.0, 1.0, false, false],
	["S", "S", 115, Vector3(-0.140494, 0.026201, 0.018818), 1.0, 1.0, false, false],
	["D", "D", 100, Vector3(-0.121444, 0.026201, 0.018818), 1.0, 1.0, false, false],
	["F", "F", 102, Vector3(-0.102394, 0.026201, 0.018818), 1.0, 1.0, false, false],
	["G", "G", 103, Vector3(-0.083344, 0.026201, 0.018818), 1.0, 1.0, false, false],
	["H", "H", 104, Vector3(-0.064294, 0.026201, 0.018818), 1.0, 1.0, false, false],
	["J", "J", 106, Vector3(-0.045244, 0.026201, 0.018818), 1.0, 1.0, false, false],
	["K", "K", 107, Vector3(-0.026194, 0.026201, 0.018818), 1.0, 1.0, false, false],
	["L", "L", 108, Vector3(-0.007144, 0.026201, 0.018818), 1.0, 1.0, false, false],
	["Semicolon", "+\n;", 59, Vector3(0.011906, 0.026201, 0.018818), 1.0, 1.0, false, false],
	["Colon", "*\n:", 39, Vector3(0.030956, 0.026201, 0.018818), 1.0, 1.0, false, false],
	["RightBracket", "}\n]", 93, Vector3(0.050006, 0.026201, 0.018818), 1.0, 1.0, false, false],
	["Up", "^", 273, Vector3(0.107156, 0.026201, 0.018818), 2.0, 1.0, true, false],
	["KP4", "4", 260, Vector3(0.140494, 0.026201, 0.018818), 1.0, 1.0, false, false],
	["KP5", "5", 261, Vector3(0.159544, 0.026201, 0.018818), 1.0, 1.0, false, false],
	["KP6", "6", 262, Vector3(0.178594, 0.026201, 0.018818), 1.0, 1.0, false, false],
	["KPPlus", "+", 270, Vector3(0.197644, 0.026201, 0.018818), 1.0, 1.0, true, false],
	["LeftShift", "SHIFT", 304, Vector3(-0.183070, 0.024541, 0.037796), 2.5, 1.0, true, false],
	["Z", "Z", 122, Vector3(-0.150019, 0.024541, 0.037796), 1.0, 1.0, false, false],
	["X", "X", 120, Vector3(-0.130969, 0.024541, 0.037796), 1.0, 1.0, false, false],
	["C", "C", 99, Vector3(-0.111919, 0.024541, 0.037796), 1.0, 1.0, false, false],
	["V", "V", 118, Vector3(-0.092869, 0.024541, 0.037796), 1.0, 1.0, false, false],
	["B", "B", 98, Vector3(-0.073819, 0.024541, 0.037796), 1.0, 1.0, false, false],
	["N", "N", 110, Vector3(-0.054769, 0.024541, 0.037796), 1.0, 1.0, false, false],
	["M", "M", 109, Vector3(-0.035719, 0.024541, 0.037796), 1.0, 1.0, false, false],
	["Comma", "<\n,", 44, Vector3(-0.016669, 0.024541, 0.037796), 1.0, 1.0, false, false],
	["Period", ">\n.", 46, Vector3(0.002381, 0.024541, 0.037796), 1.0, 1.0, false, false],
	["Slash", "?\n/", 47, Vector3(0.021431, 0.024541, 0.037796), 1.0, 1.0, false, false],
	["Underscore", "_", 2, Vector3(0.040481, 0.024541, 0.037796), 1.0, 1.0, false, false],
	["RightShift", "SHIFT", 303, Vector3(0.069056, 0.024541, 0.037796), 2.0, 1.0, true, false],
	["Left", "<", 276, Vector3(0.097631, 0.024541, 0.037796), 1.0, 1.0, true, false],
	["Right", ">", 275, Vector3(0.116681, 0.024541, 0.037796), 1.0, 1.0, true, false],
	["KP1", "1", 257, Vector3(0.140494, 0.024541, 0.037796), 1.0, 1.0, false, false],
	["KP2", "2", 258, Vector3(0.159544, 0.024541, 0.037796), 1.0, 1.0, false, false],
	["KP3", "3", 259, Vector3(0.178594, 0.024541, 0.037796), 1.0, 1.0, false, false],
	["KPEquals", "=", 272, Vector3(0.197644, 0.024541, 0.037796), 1.0, 1.0, true, false],
	["Kana", "KANA", -1, Vector3(-0.159544, 0.022880, 0.056773), 1.0, 1.0, true, false],
	["Graph", "GRPH", 305, Vector3(-0.140494, 0.022880, 0.056773), 1.0, 1.0, true, false],
	["Nfer", "NFER", 308, Vector3(-0.116681, 0.022880, 0.056773), 1.5, 1.0, true, false],
	["Space", "", 32, Vector3(-0.040481, 0.022880, 0.056773), 6.5, 1.0, false, false],
	["Xfer", "XFER", 307, Vector3(0.035719, 0.022880, 0.056773), 1.5, 1.0, true, false],
	["Down", "v", 274, Vector3(0.107156, 0.022880, 0.056773), 2.0, 1.0, true, false],
	["KP0", "0", 256, Vector3(0.140494, 0.022880, 0.056773), 1.0, 1.0, false, false],
	["KPComma", ",", -2, Vector3(0.159544, 0.022880, 0.056773), 1.0, 1.0, false, false],
	["KPPeriod", ".", 266, Vector3(0.178594, 0.022880, 0.056773), 1.0, 1.0, false, false],
	["KPEnter", "ENTER", 271, Vector3(0.197644, 0.022880, 0.056773), 1.0, 1.0, true, false],
	["Return", "RETURN", 13, Vector3(0.074962, 0.027031, 0.009329), 1.5, 2.0, true, false],
]


## The deck's height at `z` (mm), under the caps.
static func deck_at(z: float) -> float:
	return 22.226 - z * tan(deg_to_rad(5.0))


func _build() -> void:
	offset_mm = Vector3(0.0, -17.0, 0.0)
	var cream := [SOLID, Color8(215, 211, 200)]
	var under := [SOLID, Color8(126, 128, 126)]
	var black := [SOLID, Color8(34, 35, 37)]
	var rubber := [SOLID, Color8(30, 31, 34)]
	# The two shells' side sections (z, y).
	_across(cream, PackedVector2Array([Vector2(BACK, 18.5), Vector2(73.0, 6.6), Vector2(FRONT, 5.0), Vector2(FRONT, 7.4),
		Vector2(78.0, deck_at(78.0)), Vector2(-56.0, deck_at(-56.0)), Vector2(-57.5, 29.3), Vector2(-88.0, 30.2), Vector2(BACK, 28.6)]), HALF_W)
	_across(under, PackedVector2Array([Vector2(-80.0, 1.0), Vector2(74.3, 1.0), Vector2(76.0, 6.2), Vector2(-88.5, 18.4),
		Vector2(-88.5, 11.0), Vector2(-80.0, 11.0)]), HALF_W - 1.2)
	for x: float in [-167.4, 167.4]:
		box(rubber, Vector3(x - 17.6, 0.0, 61.5), Vector3(x + 17.6, 1.0, 68.0), ["+y"])
	# The black plate, seen as a gap round every cap; the slate panel of the two lamps.
	var half := AmigaKeycaps.PITCH * 500.0 + 0.45
	for row: Array in KEYS:
		var at := (row[3] as Vector3) * 1000.0
		var w := (float(row[4]) - 1.0) * AmigaKeycaps.PITCH * 500.0 + half
		var d := (float(row[5]) - 1.0) * AmigaKeycaps.PITCH * 500.0 + half
		_deck(black, at.x - w, at.x + w, at.z - d, at.z + d, 0.06)
		if int(row[2]) == 13:
			# RETURN's upper row runs out past its lower one, which stands a little off the key beside it.
			var out := (RETURN_UPPER_U - float(row[4])) * AmigaKeycaps.PITCH * 1000.0
			_deck(black, at.x - w - out - 0.3, at.x - w, at.z - d, at.z, 0.06)
			_deck(black, at.x - w - 0.5, at.x - w, at.z, at.z + d, 0.06)
	_deck([SOLID, Color8(146, 154, 161)], -207.4, -169.2, 47.2, 66.4, 0.3)
	# The knob on the right end, which locks a cover the keyboard slides under.
	tube(cream, Vector3(217.4, 19.5, -76.7), Vector3.RIGHT, 8.5, 3.2, 20)
	node("Body", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	node("CordAnchor", "", Vector3(133.04, 6.0, -81.0))
	for lamp_row: Array in [["CapsLamp", 51.67], ["KanaLamp", 55.95]]:
		var z := float(lamp_row[1])
		var y := deck_at(z) + 0.3
		_at = Vector3(-198.97, y, z)
		box([lamp(Color8(58, 56, 54)), Color.WHITE], Vector3(-199.82, y - 0.5, z - 0.85), Vector3(-198.12, y + 0.25, z + 0.85), ["-y"])
		node(str(lamp_row[0]), "", _at, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO

	var turn := AmigaKeycaps.cap_basis(PRESS_DIR)
	for row: Array in KEYS:
		var at_mm := (row[3] as Vector3) * 1000.0
		var is_return := int(row[2]) == 13
		var mesh := AmigaKeycaps.cap_mesh(float(row[4]), float(row[5]), RETURN_UPPER_U if is_return else 0.0)
		mesh.surface_set_material(0, AmigaKeycaps.material(GRAY_COLOR if bool(row[6]) else KEY_COLOR, 0.55))
		_nodes.append(["Key_%sPivot" % row[0], "", Transform3D(turn, at_mm * MM), null, at_mm])
		_nodes.append(["Key_%s" % row[0], "Key_%sPivot" % row[0], Transform3D(Basis(), RETURN_AT if is_return else Vector3.ZERO), mesh, at_mm])


## A patch lying on the deck, `proud` over it.
func _deck(paint: Array, x0: float, x1: float, z0: float, z1: float, proud: float) -> void:
	quad(paint, Vector3(x0, deck_at(z0) + proud, z0), Vector3(x1, deck_at(z0) + proud, z0),
		Vector3(x1, deck_at(z1) + proud, z1), Vector3(x0, deck_at(z1) + proud, z1), -PRESS_DIR)


## A side section (z, y), counterclockwise or not, drawn across the width with its ends capped.
func _across(paint: Array, prof: PackedVector2Array, half: float) -> void:
	var way := -1.0 if Geometry2D.is_polygon_clockwise(prof) else 1.0
	for i in prof.size():
		var p := prof[i]
		var q := prof[(i + 1) % prof.size()]
		var out := Vector2(q.y - p.y, p.x - q.x).normalized() * way
		quad(paint, Vector3(-half, p.y, p.x), Vector3(half, p.y, p.x), Vector3(half, q.y, q.x), Vector3(-half, q.y, q.x),
			Vector3(0.0, out.y, out.x))
	var idx := Geometry2D.triangulate_polygon(prof)
	for s: float in [-1.0, 1.0]:
		var n := Vector3(s, 0.0, 0.0)
		for t in range(0, idx.size(), 3):
			var a := prof[idx[t]]
			var b := prof[idx[t + 1]]
			var c := prof[idx[t + 2]]
			tri(paint, Vector3(half * s, a.y, a.x), Vector3(half * s, b.y, b.x), Vector3(half * s, c.y, c.x), n, n, n, n)
