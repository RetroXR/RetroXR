## X68000KeyboardBody -- the Sharp X68000's keyboard, built (UnitBody).
##
## At its real 463 x 34 x 196 mm, laid out from RetroXR-models sharp/x68000/keyboard (the GLB frame:
## Y up from the table, +Z toward the typist): one thin wedge, its deck tilted 4.33 degrees, rolling
## down to a thin nose in front and ending in a round barrel behind, with a mouse socket's cap in each
## end of it. The 113 caps are the GLB's, each Key_<name> on its Key_<name>Pivot, the pivot turned so
## its -Y is the press (PRESS_DIR, 4 down). The coiled cord leaves the back at CableAnchor. Legends and
## the seven lamps are UnitKeyboard's, put on when the unit wires the caps.
class_name X68000KeyboardBody
extends UnitBody

const HALF_W := 231.5
const PRESS_DIR := Vector3(0.0, -0.99715, -0.0755)
const TRAVEL := 0.004
const CASE := Color8(124, 127, 125)
const KEY_COLOR := Color8(133, 130, 128)

## A cap's lamp.
const NONE := 0
const RED := 1
const GREEN := 2

## Codes of this keyboard's own, for the keys px68k has no single key for: this plus the key's X68000
## scan code (RetroSystemModelSharpX68000 types them).
const OWN := 0x5800

## [name, legend, code, its top's middle (mm), width and depth in key units, its lamp].
const KEYS: Array = [
	["Break", "BREAK", 19, Vector3(-211.93, 33.48, -60.68), 1, 1.0, NONE],
	["Copy", "COPY", 0x5862, Vector3(-188.12, 33.48, -60.68), 1, 1.0, NONE],
	["F1", "F1", 282, Vector3(-158.35, 31.72, -56.00), 1.25, 0.65, NONE],
	["F2", "F2", 283, Vector3(-134.54, 31.72, -56.00), 1.25, 0.65, NONE],
	["F3", "F3", 284, Vector3(-110.73, 31.72, -56.00), 1.25, 0.65, NONE],
	["F4", "F4", 285, Vector3(-86.92, 31.72, -56.00), 1.25, 0.65, NONE],
	["F5", "F5", 286, Vector3(-63.10, 31.72, -56.00), 1.25, 0.65, NONE],
	["F6", "F6", 287, Vector3(-33.34, 31.72, -56.00), 1.25, 0.65, NONE],
	["F7", "F7", 288, Vector3(-9.53, 31.72, -56.00), 1.25, 0.65, NONE],
	["F8", "F8", 289, Vector3(14.29, 31.72, -56.00), 1.25, 0.65, NONE],
	["F9", "F9", 290, Vector3(38.10, 31.72, -56.00), 1.25, 0.65, NONE],
	["F10", "F10", 291, Vector3(61.91, 31.72, -56.00), 1.25, 0.65, NONE],
	["Kana", "KANA", 0x585a, Vector3(90.49, 33.48, -60.68), 1, 1.0, RED],
	["Romaji", "ROMA", 0x585b, Vector3(109.54, 33.48, -60.68), 1, 1.0, RED],
	["CodeInput", "CODE", 0x585c, Vector3(128.59, 33.48, -60.68), 1, 1.0, RED],
	["Caps", "CAPS", 301, Vector3(154.78, 33.48, -60.68), 1, 1.0, RED],
	["SymbolInput", "SYM", 316, Vector3(173.83, 33.48, -60.68), 1, 1.0, NONE],
	["Register", "REG", 302, Vector3(192.88, 33.48, -60.68), 1, 1.0, NONE],
	["Help", "HELP", 292, Vector3(211.93, 33.48, -60.68), 1, 1.0, NONE],
	["Escape", "ESC", 27, Vector3(-211.93, 32.10, -33.16), 1, 1.0, NONE],
	["Digit1", "!\n1", 49, Vector3(-192.88, 32.10, -33.16), 1, 1.0, NONE],
	["Digit2", "\"\n2", 50, Vector3(-173.83, 32.10, -33.16), 1, 1.0, NONE],
	["Digit3", "#\n3", 51, Vector3(-154.78, 32.10, -33.16), 1, 1.0, NONE],
	["Digit4", "$\n4", 52, Vector3(-135.73, 32.10, -33.16), 1, 1.0, NONE],
	["Digit5", "%\n5", 53, Vector3(-116.68, 32.10, -33.16), 1, 1.0, NONE],
	["Digit6", "&\n6", 54, Vector3(-97.63, 32.10, -33.16), 1, 1.0, NONE],
	["Digit7", "'\n7", 55, Vector3(-78.58, 32.10, -33.16), 1, 1.0, NONE],
	["Digit8", "(\n8", 56, Vector3(-59.53, 32.10, -33.16), 1, 1.0, NONE],
	["Digit9", ")\n9", 57, Vector3(-40.48, 32.10, -33.16), 1, 1.0, NONE],
	["Digit0", "0", 48, Vector3(-21.43, 32.10, -33.16), 1, 1.0, NONE],
	["Minus", "=\n-", 45, Vector3(-2.38, 32.10, -33.16), 1, 1.0, NONE],
	["Caret", "~\n^", 61, Vector3(16.67, 32.10, -33.16), 1, 1.0, NONE],
	["Yen", "|\n¥", 92, Vector3(35.72, 32.10, -33.16), 1, 1.0, NONE],
	["BackSpace", "BS", 8, Vector3(59.53, 32.10, -33.16), 1.5, 1.0, NONE],
	["Tab", "TAB", 9, Vector3(-205.96, 31.15, -14.02), 1.5, 1.0, NONE],
	["Q", "Q", 113, Vector3(-183.36, 31.15, -14.02), 1, 1.0, NONE],
	["W", "W", 119, Vector3(-164.31, 31.15, -14.02), 1, 1.0, NONE],
	["E", "E", 101, Vector3(-145.26, 31.15, -14.02), 1, 1.0, NONE],
	["R", "R", 114, Vector3(-126.21, 31.15, -14.02), 1, 1.0, NONE],
	["T", "T", 116, Vector3(-107.16, 31.15, -14.02), 1, 1.0, NONE],
	["Y", "Y", 121, Vector3(-88.11, 31.15, -14.02), 1, 1.0, NONE],
	["U", "U", 117, Vector3(-69.06, 31.15, -14.02), 1, 1.0, NONE],
	["I", "I", 105, Vector3(-50.01, 31.15, -14.02), 1, 1.0, NONE],
	["O", "O", 111, Vector3(-30.96, 31.15, -14.02), 1, 1.0, NONE],
	["P", "P", 112, Vector3(-11.91, 31.15, -14.02), 1, 1.0, NONE],
	["At", "`\n@", 96, Vector3(7.14, 31.15, -14.02), 1, 1.0, NONE],
	["LeftBracket", "{\n[", 91, Vector3(26.19, 31.15, -14.02), 1, 1.0, NONE],
	["Return", "RETURN", 13, Vector3(55.37, 30.59, -4.59), 1.75, 2.0, NONE],
	["Control", "CTRL", 306, Vector3(-203.43, 30.00, 5.14), 1.75, 1.0, NONE],
	["A", "A", 97, Vector3(-178.59, 30.00, 5.14), 1, 1.0, NONE],
	["S", "S", 115, Vector3(-159.54, 30.00, 5.14), 1, 1.0, NONE],
	["D", "D", 100, Vector3(-140.49, 30.00, 5.14), 1, 1.0, NONE],
	["F", "F", 102, Vector3(-121.44, 30.00, 5.14), 1, 1.0, NONE],
	["G", "G", 103, Vector3(-102.39, 30.00, 5.14), 1, 1.0, NONE],
	["H", "H", 104, Vector3(-83.34, 30.00, 5.14), 1, 1.0, NONE],
	["J", "J", 106, Vector3(-64.29, 30.00, 5.14), 1, 1.0, NONE],
	["K", "K", 107, Vector3(-45.24, 30.00, 5.14), 1, 1.0, NONE],
	["L", "L", 108, Vector3(-26.19, 30.00, 5.14), 1, 1.0, NONE],
	["Semicolon", "+\n;", 59, Vector3(-7.14, 30.00, 5.14), 1, 1.0, NONE],
	["Colon", "*\n:", 39, Vector3(11.91, 30.00, 5.14), 1, 1.0, NONE],
	["RightBracket", "}\n]", 93, Vector3(30.96, 30.00, 5.14), 1, 1.0, NONE],
	["LeftShift", "SHIFT", 304, Vector3(-199.88, 28.89, 23.71), 2.25, 1.0, NONE],
	["Z", "Z", 122, Vector3(-169.07, 28.89, 23.71), 1, 1.0, NONE],
	["X", "X", 120, Vector3(-150.02, 28.89, 23.71), 1, 1.0, NONE],
	["C", "C", 99, Vector3(-130.97, 28.89, 23.71), 1, 1.0, NONE],
	["V", "V", 118, Vector3(-111.92, 28.89, 23.71), 1, 1.0, NONE],
	["B", "B", 98, Vector3(-92.87, 28.89, 23.71), 1, 1.0, NONE],
	["N", "N", 110, Vector3(-73.82, 28.89, 23.71), 1, 1.0, NONE],
	["M", "M", 109, Vector3(-54.77, 28.89, 23.71), 1, 1.0, NONE],
	["Comma", "<\n,", 44, Vector3(-35.72, 28.89, 23.71), 1, 1.0, NONE],
	["Period", ">\n.", 46, Vector3(-16.67, 28.89, 23.71), 1, 1.0, NONE],
	["Slash", "?\n/", 47, Vector3(2.38, 28.89, 23.71), 1, 1.0, NONE],
	["Underscore", "_", 0x5834, Vector3(21.43, 28.89, 23.71), 1, 1.0, NONE],
	["RightShift", "SHIFT", 303, Vector3(52.32, 28.89, 23.71), 2.25, 1.0, NONE],
	["Hiragana", "HIRA", 0x585f, Vector3(-178.59, 27.69, 42.28), 1, 1.0, GREEN],
	["XF1", "XF1", 0x5855, Vector3(-157.16, 27.69, 42.28), 1.25, 1.0, NONE],
	["XF2", "XF2", 0x5856, Vector3(-133.35, 27.69, 42.28), 1.25, 1.0, NONE],
	["XF3", "XF3", 0x5857, Vector3(-40.48, 27.69, 42.28), 1.5, 1.0, NONE],
	["XF4", "XF4", 0x5858, Vector3(-14.29, 27.69, 42.28), 1.25, 1.0, NONE],
	["XF5", "XF5", 0x5859, Vector3(9.53, 27.69, 42.28), 1.25, 1.0, NONE],
	["Space", "", 32, Vector3(-88.51, 27.71, 41.98), 3.5, 1.0, NONE],
	["FullWidth", "FULL", 0x5860, Vector3(30.96, 27.69, 42.28), 1, 1.0, GREEN],
	["Home", "HOME", 278, Vector3(90.49, 32.10, -33.16), 1, 1.0, NONE],
	["Insert", "INS", 277, Vector3(109.54, 32.10, -33.16), 1, 1.0, RED],
	["Delete", "DEL", 127, Vector3(128.59, 32.10, -33.16), 1, 1.0, NONE],
	["RollUp", "ROLL\nUP", 281, Vector3(90.49, 31.15, -14.02), 1, 1.0, NONE],
	["RollDown", "ROLL\nDOWN", 280, Vector3(109.54, 31.15, -14.02), 1, 1.0, NONE],
	["Undo", "UNDO", 279, Vector3(128.59, 31.15, -14.02), 1, 1.0, NONE],
	["Up", "↑", 273, Vector3(109.54, 30.00, 5.14), 1, 1.0, NONE],
	["Down", "↓", 274, Vector3(109.54, 28.89, 23.71), 1, 1.0, NONE],
	["Left", "←", 276, Vector3(90.49, 29.45, 14.43), 1, 2.0, NONE],
	["Right", "→", 275, Vector3(128.59, 29.45, 14.43), 1, 2.0, NONE],
	["Opt1", "OPT.1", 311, Vector3(95.25, 27.69, 42.28), 1.5, 1.0, NONE],
	["Opt2", "OPT.2", 312, Vector3(123.82, 27.69, 42.28), 1.5, 1.0, NONE],
	["Clear", "CLR", 12, Vector3(154.78, 32.10, -33.16), 1, 1.0, NONE],
	["KPDivide", "/", 267, Vector3(173.83, 32.10, -33.16), 1, 1.0, NONE],
	["KPMultiply", "*", 268, Vector3(192.88, 32.10, -33.16), 1, 1.0, NONE],
	["KPMinus", "-", 269, Vector3(211.93, 32.10, -33.16), 1, 1.0, NONE],
	["KP7", "7", 263, Vector3(154.78, 31.15, -14.02), 1, 1.0, NONE],
	["KP8", "8", 264, Vector3(173.83, 31.15, -14.02), 1, 1.0, NONE],
	["KP9", "9", 265, Vector3(192.88, 31.15, -14.02), 1, 1.0, NONE],
	["KPPlus", "+", 270, Vector3(211.93, 31.15, -14.02), 1, 1.0, NONE],
	["KP4", "4", 260, Vector3(154.78, 30.00, 5.14), 1, 1.0, NONE],
	["KP5", "5", 261, Vector3(173.83, 30.00, 5.14), 1, 1.0, NONE],
	["KP6", "6", 262, Vector3(192.88, 30.00, 5.14), 1, 1.0, NONE],
	["KPEquals", "=", 272, Vector3(211.93, 30.00, 5.14), 1, 1.0, NONE],
	["KP1", "1", 257, Vector3(154.78, 28.89, 23.71), 1, 1.0, NONE],
	["KP2", "2", 258, Vector3(173.83, 28.89, 23.71), 1, 1.0, NONE],
	["KP3", "3", 259, Vector3(192.88, 28.89, 23.71), 1, 1.0, NONE],
	["KP0", "0", 256, Vector3(154.78, 27.69, 42.28), 1, 1.0, NONE],
	["KPComma", ",", 0x5850, Vector3(173.83, 27.69, 42.28), 1, 1.0, NONE],
	["KPPeriod", ".", 266, Vector3(192.88, 27.69, 42.28), 1, 1.0, NONE],
	["KPEnter", "ENTER", 271, Vector3(211.93, 28.29, 33.07), 1, 2.0, NONE],
]
## RETURN is an L: its upper row is this many units wide, against the right edge.
const RETURN_UPPER := 2.0

## The case from the side, (depth, height), from under the nose round by the deck to the back.
const SIDE := [[-88.0, 1.0], [92.0, 1.0], [97.4, 3.4], [98.0, 5.4], [97.0, 7.3], [94.0, 9.0], [86.9, 11.7], [77.0, 14.6], [63.2, 16.8],
	[-83.5, 27.9], [-89.7, 26.9], [-95.0, 22.9], [-97.8, 17.4], [-97.8, 11.5], [-95.0, 6.0], [-90.6, 2.4]]


func _build() -> void:
	offset_mm = Vector3(0.0, -17.0, 0.0)
	var case_c := [SOLID, CASE]
	var shade := [SOLID, Color8(110, 112, 110)]
	var black := [SOLID, Color8(26, 26, 27)]
	var n := SIDE.size()
	var prof := PackedVector2Array()
	for row: Array in SIDE:
		prof.append(Vector2(row[0], row[1]))
	for i in n:
		var p := prof[i]
		var q := prof[(i + 1) % n]
		quad(case_c, Vector3(-HALF_W, p.y, p.x), Vector3(HALF_W, p.y, p.x), Vector3(HALF_W, q.y, q.x),
			Vector3(-HALF_W, q.y, q.x), Amiga1000KeyboardBody._out3(p, q))
	var idx := Geometry2D.triangulate_polygon(prof)
	for s: float in [-1.0, 1.0]:
		for t in range(0, idx.size(), 3):
			var nn := Vector3(s, 0.0, 0.0)
			var c: Array[Vector3] = []
			for k in 3:
				c.append(Vector3(HALF_W * s, prof[idx[t + k]].y, prof[idx[t + k]].x))
			tri(case_c, c[0], c[1], c[2], nn, nn, nn, nn)
	# The two shells' seam round it, the pads, the bed for a label over the function keys, the strip
	# under the space bar, the two mouse sockets' caps.
	for s: float in [-1.0, 1.0]:
		quad(shade, Vector3((HALF_W + 0.05) * s, 10.6, 78.0), Vector3((HALF_W + 0.05) * s, 11.3, 78.0),
			Vector3((HALF_W + 0.05) * s, 16.0, -80.0), Vector3((HALF_W + 0.05) * s, 15.3, -80.0), Vector3(s, 0, 0))
		box(shade, Vector3(minf(HALF_W * s, (HALF_W + 2.5) * s), 6.4, -92.6), Vector3(maxf(HALF_W * s, (HALF_W + 2.5) * s), 22.6, -76.4))
	for at: Vector2 in [Vector2(-200.0, 52.0), Vector2(200.0, 52.0), Vector2(-120.0, -78.0), Vector2(120.0, -78.0)]:
		box(black, Vector3(at.x - 5.0, 0.0, at.y - 5.0), Vector3(at.x + 5.0, 1.0, at.y + 5.0))
	_on_deck(shade, -169.4, 74.0, -78.4, -67.2)
	_on_deck([SOLID, Color8(58, 60, 60)], -188.7, 41.3, 53.6, 62.9)
	# The wells the caps stand in.
	for well: Array in [[-222.0, 72.0, -44.0, 52.5], [-222.0, -177.0, -72.0, -49.0], [-171.0, 75.0, -64.0, -49.0], [80.0, 139.0, -72.0, 52.5],
			[144.5, 222.0, -72.0, 52.5]]:
		_on_deck([SOLID, Color8(44, 46, 47)], well[0], well[1], well[2], well[3])
	node("Body", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	# The cord leaves it backward, along this one's -Z.
	node("CableAnchor", "", Vector3(-54.93, 14.46, -101.0))
	var turn := AmigaKeycaps.cap_basis(PRESS_DIR)
	for row: Array in KEYS:
		var at_mm := row[3] as Vector3
		var mesh := cap(row)
		mesh.surface_set_material(0, AmigaKeycaps.material(KEY_COLOR, 0.5))
		_nodes.append(["Key_%sPivot" % row[0], "", Transform3D(turn, at_mm * MM), null, at_mm])
		_nodes.append(["Key_%s" % row[0], "Key_%sPivot" % row[0], Transform3D.IDENTITY, mesh, at_mm])


## A flat patch on the deck, a hair over it.
func _on_deck(paint: Array, x0: float, x1: float, z0: float, z1: float) -> void:
	quad(paint, Vector3(x0, deck_at(z0) + 0.1, z0), Vector3(x1, deck_at(z0) + 0.1, z0), Vector3(x1, deck_at(z1) + 0.1, z1),
		Vector3(x0, deck_at(z1) + 0.1, z1), -PRESS_DIR)


## The deck's height at a depth (mm).
static func deck_at(z: float) -> float:
	return 16.8 + (63.2 - z) * 0.0757


## A key's cap, its top's middle at its origin.
static func cap(row: Array) -> ArrayMesh:
	var units := float(row[4])
	var deep := float(row[5])
	if str(row[0]) != "Return":
		return AmigaKeycaps.cap_mesh(units, deep)
	# Two rows, the upper one the wider, their right edges in line.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lower := AmigaKeycaps.base_size(units, 1.0)
	var upper := AmigaKeycaps.base_size(RETURN_UPPER, 1.0)
	var pitch := AmigaKeycaps.PITCH
	AmigaKeycaps._frustum(st, Vector2((upper.x - lower.x) * 0.5, 0.0), Vector2(lower.x, pitch + lower.y))
	AmigaKeycaps._frustum(st, Vector2(0.0, -pitch * 0.5), upper)
	return st.commit()
