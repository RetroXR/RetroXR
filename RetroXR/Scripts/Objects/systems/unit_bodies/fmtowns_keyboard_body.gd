## FmTownsKeyboardBody -- the Fujitsu FMT-KB105, the FM TOWNS' keyboard, built (UnitBody).
##
## 466 x 37 x 204 mm, laid out from RetroXR-models fujitsu/fmtowns/keyboard (params.py and
## exports/keymap.json; the GLB frame: Y up, +Z toward the typist): a gray case whose deck falls 4.1
## degrees to its front, a dark plate under the caps. The 117 caps stand on their pivots as the GLB's do
## (the KEYS table, AmigaKeycaps' rows). The cord is fixed and leaves at the back, at CordAnchor.
##
## KEYS names each key by the RETROK that says what it is; `core_code` is what Geartowns reads for it, for
## that core names some otherwise. A key whose code is negative is one it has no name for (PF16 to PF20,
## 000, and eight for Japanese text): its cap moves and nothing is sent. No key latches, CAP either: the
## machine keeps its state. The Japanese legends are left off.
class_name FmTownsKeyboardBody
extends UnitBody

const HALF_W := 233.0
const BACK := -99.5
const FRONT := 99.5
const SLOPE := 4.1
## The way a cap is pressed, and how far (m).
const PRESS_DIR := Vector3(0.0, -0.99744, -0.0715)
const TRAVEL := 0.0038
## RETURN's upper row in key units, wider than its lower one, and where the lower one's middle stands
## from the pivot (m), which is the middle of the whole cap.
const RETURN_UPPER_U := 1.5
const RETURN_AT := Vector3(0.00238, 0.0, 0.0)
const LETTER := Color8(105, 101, 94)
const DARK := Color8(41, 42, 45)
const LEGEND := Color8(214, 214, 208)

## What Geartowns takes (libretro.cpp and its "jis" layout, read from the source, not yet run): the
## TOWNS' ESC is its backquote, [ its ] and ] its #.
const CORE_NAMES := {27: 96, 91: 93, 93: 35}
## Keys of a PC keyboard that stand where one of the machine's does.
const PC_NAMES := {61: 94, 39: 58, 305: 306, 96: 64}

const KEYS: Array = [
	["Break", "BREAK", 19, Vector3(-0.208451, 0.036291, -0.054016), 1, 1, true, false],
	["Copy", "COPY", 316, Vector3(-0.185210, 0.036291, -0.054016), 1, 1, true, false],
	["PF1", "PF1", 282, Vector3(-0.161588, 0.036291, -0.054016), 1, 1, true, false],
	["PF2", "PF2", 283, Vector3(-0.142538, 0.036291, -0.054016), 1, 1, true, false],
	["PF3", "PF3", 284, Vector3(-0.123488, 0.036291, -0.054016), 1, 1, true, false],
	["PF4", "PF4", 285, Vector3(-0.104438, 0.036291, -0.054016), 1, 1, true, false],
	["PF5", "PF5", 286, Vector3(-0.085388, 0.036291, -0.054016), 1, 1, true, false],
	["PF6", "PF6", 287, Vector3(-0.061766, 0.036291, -0.054016), 1, 1, true, false],
	["PF7", "PF7", 288, Vector3(-0.042716, 0.036291, -0.054016), 1, 1, true, false],
	["PF8", "PF8", 289, Vector3(-0.023666, 0.036291, -0.054016), 1, 1, true, false],
	["PF9", "PF9", 290, Vector3(-0.004616, 0.036291, -0.054016), 1, 1, true, false],
	["PF10", "PF10", 291, Vector3(0.014434, 0.036291, -0.054016), 1, 1, true, false],
	["PF11", "PF11", 292, Vector3(0.037675, 0.036291, -0.054016), 1, 1, true, false],
	["PF12", "PF12", 293, Vector3(0.056725, 0.036291, -0.054016), 1, 1, true, false],
	["KanjiDictionary", "", -11, Vector3(0.085300, 0.036291, -0.054016), 1, 1, true, false],
	["WordErase", "", -12, Vector3(0.104350, 0.036291, -0.054016), 1, 1, true, false],
	["WordRegister", "", -13, Vector3(0.123400, 0.036291, -0.054016), 1, 1, true, false],
	["PF13", "PF13", 294, Vector3(0.151975, 0.036291, -0.054016), 1, 1, true, false],
	["PF14", "PF14", 295, Vector3(0.171025, 0.036291, -0.054016), 1, 1, true, false],
	["PF15", "PF15", 296, Vector3(0.190075, 0.036291, -0.054016), 1, 1, true, false],
	["PF16", "PF16", -3, Vector3(0.209125, 0.036291, -0.054016), 1, 1, true, false],
	["PreviousLine", "", 280, Vector3(0.085300, 0.034929, -0.035015), 1, 1, true, false],
	["Home", "HOME", 278, Vector3(0.104350, 0.034929, -0.035015), 1, 1, true, false],
	["NextLine", "", 281, Vector3(0.123400, 0.034929, -0.035015), 1, 1, true, false],
	["PF17", "PF17", -4, Vector3(0.151975, 0.034929, -0.035015), 1, 1, true, false],
	["PF18", "PF18", -5, Vector3(0.171025, 0.034929, -0.035015), 1, 1, true, false],
	["PF19", "PF19", -6, Vector3(0.190075, 0.034929, -0.035015), 1, 1, true, false],
	["PF20", "PF20", -7, Vector3(0.209125, 0.034929, -0.035015), 1, 1, true, false],
	["HalfFullWidth", "", -9, Vector3(0.085300, 0.033567, -0.016013), 1, 1, true, false],
	["Delete", "", 127, Vector3(0.104350, 0.033567, -0.016013), 1, 1, true, false],
	["Insert", "", 277, Vector3(0.123400, 0.033567, -0.016013), 1, 1, true, false],
	["Esc", "ESC", 27, Vector3(-0.209975, 0.033975, -0.021714), 1, 1, true, false],
	["Digit1", "!\n1", 49, Vector3(-0.190925, 0.033975, -0.021714), 1, 1, false, false],
	["Digit2", "\"\n2", 50, Vector3(-0.171875, 0.033975, -0.021714), 1, 1, false, false],
	["Digit3", "#\n3", 51, Vector3(-0.152825, 0.033975, -0.021714), 1, 1, false, false],
	["Digit4", "$\n4", 52, Vector3(-0.133775, 0.033975, -0.021714), 1, 1, false, false],
	["Digit5", "%\n5", 53, Vector3(-0.114725, 0.033975, -0.021714), 1, 1, false, false],
	["Digit6", "&\n6", 54, Vector3(-0.095675, 0.033975, -0.021714), 1, 1, false, false],
	["Digit7", "'\n7", 55, Vector3(-0.076625, 0.033975, -0.021714), 1, 1, false, false],
	["Digit8", "(\n8", 56, Vector3(-0.057575, 0.033975, -0.021714), 1, 1, false, false],
	["Digit9", ")\n9", 57, Vector3(-0.038525, 0.033975, -0.021714), 1, 1, false, false],
	["Digit0", "0", 48, Vector3(-0.019475, 0.033975, -0.021714), 1, 1, false, false],
	["Minus", "=\n-", 45, Vector3(-0.000425, 0.033975, -0.021714), 1, 1, false, false],
	["Caret", "^", 94, Vector3(0.018625, 0.033975, -0.021714), 1, 1, false, false],
	["Yen", "¥\n|", 92, Vector3(0.037675, 0.033975, -0.021714), 1, 1, false, false],
	["BackSpace", "BS", 8, Vector3(0.056725, 0.033975, -0.021714), 1, 1, true, false],
	["Tab", "TAB", 9, Vector3(-0.205213, 0.032613, -0.002713), 1.5, 1, true, false],
	["Q", "Q", 113, Vector3(-0.181400, 0.032613, -0.002713), 1, 1, false, false],
	["W", "W", 119, Vector3(-0.162350, 0.032613, -0.002713), 1, 1, false, false],
	["E", "E", 101, Vector3(-0.143300, 0.032613, -0.002713), 1, 1, false, false],
	["R", "R", 114, Vector3(-0.124250, 0.032613, -0.002713), 1, 1, false, false],
	["T", "T", 116, Vector3(-0.105200, 0.032613, -0.002713), 1, 1, false, false],
	["Y", "Y", 121, Vector3(-0.086150, 0.032613, -0.002713), 1, 1, false, false],
	["U", "U", 117, Vector3(-0.067100, 0.032613, -0.002713), 1, 1, false, false],
	["I", "I", 105, Vector3(-0.048050, 0.032613, -0.002713), 1, 1, false, false],
	["O", "O", 111, Vector3(-0.029000, 0.032613, -0.002713), 1, 1, false, false],
	["P", "P", 112, Vector3(-0.009950, 0.032613, -0.002713), 1, 1, false, false],
	["At", "`\n@", 64, Vector3(0.009100, 0.032613, -0.002713), 1, 1, false, false],
	["LeftBracket", "{\n[", 91, Vector3(0.028150, 0.032613, -0.002713), 1, 1, false, false],
	["KPAsterisk", "*", 268, Vector3(0.151975, 0.032613, -0.002713), 1, 1, false, false],
	["KPSlash", "/", 267, Vector3(0.171025, 0.032613, -0.002713), 1, 1, false, false],
	["KPPlus", "+", 270, Vector3(0.190075, 0.032613, -0.002713), 1, 1, false, false],
	["KPMinus", "-", 269, Vector3(0.209125, 0.032613, -0.002713), 1, 1, false, false],
	["Ctrl", "CTRL", 306, Vector3(-0.202831, 0.031251, 0.016289), 1.75, 1, true, false],
	["A", "A", 97, Vector3(-0.176637, 0.031251, 0.016289), 1, 1, false, false],
	["S", "S", 115, Vector3(-0.157588, 0.031251, 0.016289), 1, 1, false, false],
	["D", "D", 100, Vector3(-0.138537, 0.031251, 0.016289), 1, 1, false, false],
	["F", "F", 102, Vector3(-0.119487, 0.031251, 0.016289), 1, 1, false, false],
	["G", "G", 103, Vector3(-0.100438, 0.031251, 0.016289), 1, 1, false, false],
	["H", "H", 104, Vector3(-0.081387, 0.031251, 0.016289), 1, 1, false, false],
	["J", "J", 106, Vector3(-0.062338, 0.031251, 0.016289), 1, 1, false, false],
	["K", "K", 107, Vector3(-0.043287, 0.031251, 0.016289), 1, 1, false, false],
	["L", "L", 108, Vector3(-0.024237, 0.031251, 0.016289), 1, 1, false, false],
	["Semicolon", "+\n;", 59, Vector3(-0.005188, 0.031251, 0.016289), 1, 1, false, false],
	["Colon", "*\n:", 58, Vector3(0.013863, 0.031251, 0.016289), 1, 1, false, false],
	["RightBracket", "}\n]", 93, Vector3(0.032913, 0.031251, 0.016289), 1, 1, false, false],
	["Up", "↑", 273, Vector3(0.104350, 0.031251, 0.016289), 1, 1, true, false],
	["KP7", "7", 263, Vector3(0.151975, 0.031251, 0.016289), 1, 1, false, false],
	["KP8", "8", 264, Vector3(0.171025, 0.031251, 0.016289), 1, 1, false, false],
	["KP9", "9", 265, Vector3(0.190075, 0.031251, 0.016289), 1, 1, false, false],
	["KPEquals", "=", 272, Vector3(0.209125, 0.031251, 0.016289), 1, 1, false, false],
	["Left", "←", 276, Vector3(0.085300, 0.030570, 0.025789), 1, 1, true, false],
	["Right", "→", 275, Vector3(0.123400, 0.030570, 0.025789), 1, 1, true, false],
	["LeftShift", "SHIFT", 304, Vector3(-0.198069, 0.029889, 0.035290), 2.25, 1, true, false],
	["Z", "Z", 122, Vector3(-0.167113, 0.029889, 0.035290), 1, 1, false, false],
	["X", "X", 120, Vector3(-0.148062, 0.029889, 0.035290), 1, 1, false, false],
	["C", "C", 99, Vector3(-0.129012, 0.029889, 0.035290), 1, 1, false, false],
	["V", "V", 118, Vector3(-0.109962, 0.029889, 0.035290), 1, 1, false, false],
	["B", "B", 98, Vector3(-0.090912, 0.029889, 0.035290), 1, 1, false, false],
	["N", "N", 110, Vector3(-0.071862, 0.029889, 0.035290), 1, 1, false, false],
	["M", "M", 109, Vector3(-0.052812, 0.029889, 0.035290), 1, 1, false, false],
	["Comma", "<\n,", 44, Vector3(-0.033762, 0.029889, 0.035290), 1, 1, false, false],
	["Period", ">\n.", 46, Vector3(-0.014713, 0.029889, 0.035290), 1, 1, false, false],
	["Slash", "?\n/", 47, Vector3(0.004338, 0.029889, 0.035290), 1, 1, false, false],
	["Underscore", "_", 95, Vector3(0.023388, 0.029889, 0.035290), 1, 1, false, false],
	["RightShift", "SHIFT", 303, Vector3(0.049581, 0.029889, 0.035290), 1.75, 1, true, false],
	["Down", "↓", 274, Vector3(0.104350, 0.029889, 0.035290), 1, 1, true, false],
	["KP4", "4", 260, Vector3(0.151975, 0.029889, 0.035290), 1, 1, false, false],
	["KP5", "5", 261, Vector3(0.171025, 0.029889, 0.035290), 1, 1, false, false],
	["KP6", "6", 262, Vector3(0.190075, 0.029889, 0.035290), 1, 1, false, false],
	["KPPeriod", ".", 266, Vector3(0.209125, 0.029889, 0.035290), 1, 1, false, false],
	["Hiragana", "", 319, Vector3(-0.198069, 0.028527, 0.054291), 2.25, 1, true, false],
	["Cap", "CAP", 301, Vector3(-0.155206, 0.028527, 0.054291), 2.25, 1, true, false],
	["Space", "", 32, Vector3(-0.086150, 0.028527, 0.054291), 5, 1, true, false],
	["KanaKanji", "", 307, Vector3(-0.021856, 0.028527, 0.054291), 1.75, 1, true, false],
	["Katakana", "", -8, Vector3(0.016244, 0.028527, 0.054291), 2.25, 1, true, false],
	["Cancel", "", -14, Vector3(0.051963, 0.028527, 0.054291), 1.5, 1, true, false],
	["KP1", "1", 257, Vector3(0.151975, 0.028527, 0.054291), 1, 1, false, false],
	["KP2", "2", 258, Vector3(0.171025, 0.028527, 0.054291), 1, 1, false, false],
	["KP3", "3", 259, Vector3(0.190075, 0.028527, 0.054291), 1, 1, false, false],
	["Muhenkan", "", 311, Vector3(-0.102819, 0.027165, 0.073292), 1.25, 1, true, false],
	["Henkan", "", 312, Vector3(-0.079006, 0.027165, 0.073292), 1.25, 1, true, false],
	["Execute", "", -15, Vector3(0.104350, 0.027165, 0.073292), 3, 1, true, false],
	["KP0", "0", 256, Vector3(0.161500, 0.027037, 0.075088), 2, 1, false, false],
	["KP000", "000", -10, Vector3(0.190075, 0.027165, 0.073292), 1, 1, false, false],
	["Return", "RETURN", 13, Vector3(0.054344, 0.031932, 0.006788), 1.25, 2, true, false],
	["KPEnter", "ENTER", 271, Vector3(0.209125, 0.027846, 0.063792), 1, 2, true, false],
]

static var _known: Dictionary = {}


## The RETROK Geartowns is sent for `code`, -1 for a key the machine has none of.
static func core_code(code: int) -> int:
	if _known.is_empty():
		for row: Array in KEYS:
			_known[int(row[2])] = true
	code = int(PC_NAMES.get(code, code))
	if code < 0 or not _known.has(code):
		return -1
	return int(CORE_NAMES.get(code, code))


## The deck's height at `z` (mm), under the caps.
static func deck_at(z: float) -> float:
	return 25.0 - z * tan(deg_to_rad(SLOPE))


func _build() -> void:
	offset_mm = Vector3(0.0, -18.5, 0.0)
	var gray := [SOLID, Color8(112, 109, 101)]
	var plate := [SOLID, Color8(66, 65, 62)]
	var rubber := [SOLID, Color8(30, 31, 34)]
	# The case's side section (z, y).
	_across(gray, PackedVector2Array([Vector2(BACK + 1.0, 1.5), Vector2(FRONT - 1.0, 1.5), Vector2(FRONT, 4.0),
		Vector2(FRONT, deck_at(FRONT) - 2.0), Vector2(FRONT - 2.0, deck_at(FRONT - 2.0)), Vector2(BACK + 2.0, deck_at(BACK + 2.0)),
		Vector2(BACK, deck_at(BACK) - 2.0), Vector2(BACK, 4.0)]), HALF_W)
	for x: float in [-190.0, 190.0]:
		for z: float in [-82.0, 82.0]:
			box(rubber, Vector3(x - 14.0, 0.0, z - 4.0), Vector3(x + 14.0, 1.5, z + 4.0), ["+y"])
	# The plate, seen as a gap round every cap.
	var half := AmigaKeycaps.PITCH * 500.0 + 0.45
	for row: Array in KEYS:
		var at := (row[3] as Vector3) * 1000.0
		var wide := maxf(float(row[4]), RETURN_UPPER_U) if int(row[2]) == 13 else float(row[4])
		var w := (wide - 1.0) * AmigaKeycaps.PITCH * 500.0 + half
		var d := (float(row[5]) - 1.0) * AmigaKeycaps.PITCH * 500.0 + half
		_deck(plate, at.x - w, at.x + w, at.z - d, at.z + d, 0.06)
	# The cord's boot.
	box(rubber, Vector3(130.5, 11.0, -104.5), Vector3(138.5, 19.0, BACK), ["+z"])
	node("Body", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	node("CordAnchor", "", Vector3(134.5, 15.0, -104.5))

	var turn := AmigaKeycaps.cap_basis(PRESS_DIR)
	for row: Array in KEYS:
		var at_mm := (row[3] as Vector3) * 1000.0
		var is_return := int(row[2]) == 13
		var mesh := AmigaKeycaps.cap_mesh(float(row[4]), float(row[5]), RETURN_UPPER_U if is_return else 0.0)
		mesh.surface_set_material(0, AmigaKeycaps.material(DARK if bool(row[6]) else LETTER, 0.55))
		_nodes.append(["Key_%sPivot" % row[0], "", Transform3D(turn, at_mm * MM), null, at_mm])
		_nodes.append(["Key_%s" % row[0], "Key_%sPivot" % row[0], Transform3D(Basis(), RETURN_AT if is_return else Vector3.ZERO), mesh, at_mm])


## A patch lying on the deck, `proud` over it.
func _deck(paint: Array, x0: float, x1: float, z0: float, z1: float, proud: float) -> void:
	quad(paint, Vector3(x0, deck_at(z0) + proud, z0), Vector3(x1, deck_at(z0) + proud, z0),
		Vector3(x1, deck_at(z1) + proud, z1), Vector3(x0, deck_at(z1) + proud, z1), -PRESS_DIR)


## A side section (z, y), drawn across the width with its ends capped.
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
