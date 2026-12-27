## RetroSystemModelAmiga1200 -- a primitive Commodore Amiga 1200, at the sizes of RetroXR-models'
## commodore/amiga1200/console (README "Empties", params.py; the GLB frame: meters, Y up from
## the table, +Z the front, the middle of the plan at x 0). Built in code from prisms, boxes
## and tubes; nothing is loaded.
##
## The Amiga 500's (RetroSystemModelAmiga500) supplies how it behaves: the keys, CAPS LOCK as
## a toggle, the internal drive with its EJECT, the ports and what PUAE calls them, POWER on
## the lamp (the A1200 has no switch either). What is this machine's own:
##
##   the case       a slab tilted 14.92 degrees, 468 wide, over a flat base of 459: the raised
##                  keyboard deck, the block behind it 7.6 lower with seven grooves, a pod at
##                  each rear corner standing out to 489.8; the ports in a wall 17 under the
##                  back's overhang;
##   the keys       96 (keymap.json's), pressed 3.5 along the deck's normal: the keypad, two
##                  blank keys (PUAE's 0x2B and 0x30 by RETROK 35 and 60) and RETURN an L
##                  turned round, wider in its upper row;
##   the drive      DF0: in the right pod, its slot along the slope: a disk goes in along -X
##                  lying on the slope, EJECT under the slot's rear end;
##   the back       the A500's sockets in another order, COMP. (composite color video, where
##                  the A500's is mono), R.F. MODULATOR drawn only;
##   the lamps      H. DISK (drawn), F. DISK (DF0:'s motor, yellow) and POWER (green);
##   not wired      the PC Card slot in the left side and the trapdoor underneath: drawn.
class_name RetroSystemModelAmiga1200
extends RetroSystemModelAmiga500

const FRONT := 121.5
const HALF_SLAB := 234.0
const HALF_BASE := 229.4
const HALF_PODS := 244.9
## A plane of the slab: its height f mm behind the nose is k + SLOPE f (params `planes`).
const SLOPE := 0.26644
const DECK_K := 18.15
const BLOCK_K := 10.55
const DECK_END := 172.0
## The port wall: 17 in under the back's edge.
const WALL_F := 226.2
const CASE_1200 := Color8(217, 213, 204)
const KEY_1200 := Color8(222, 219, 211)
const GRAY_1200 := Color8(163, 153, 128)
const RCA_WHITE_1200 := Color8(222, 222, 216)
const RCA_YELLOW := Color8(226, 196, 74)
const RCA_BROWN := Color8(112, 52, 44)
const POWER_GREEN := Color(0.1, 1.0, 0.2)
const FLOPPY_YELLOW := Color(1.0, 0.72, 0.1)
const PRESS_1200 := Vector3(0.0, -0.966286, -0.25747)

## The side profiles, (f, height) mm: over the base, over the slab's overhang on it, and a pod.
const OVER_BASE: Array[Vector2] = [
	Vector2(0.0, 10.1), Vector2(0.0, 12.5), Vector2(1.8, 17.0), Vector2(6.0, 19.75), Vector2(172.0, 63.98), Vector2(176.4, 57.55),
	Vector2(228.2, 71.3), Vector2(234.0, 66.0), Vector2(243.0, 40.7), Vector2(243.0, 35.2), Vector2(226.2, 30.7), Vector2(226.2, 2.5),
	Vector2(25.3, 2.5), Vector2(11.0, 5.0), Vector2(6.0, 5.4), Vector2(2.2, 7.4)]
const OVER_SLAB: Array[Vector2] = [
	Vector2(0.0, 10.1), Vector2(0.0, 12.5), Vector2(1.8, 17.0), Vector2(6.0, 19.75), Vector2(172.0, 63.98), Vector2(176.4, 57.55),
	Vector2(228.2, 71.3), Vector2(234.0, 66.0), Vector2(243.0, 40.7), Vector2(243.0, 35.2), Vector2(170.7, 16.0), Vector2(167.8, 6.4),
	Vector2(126.1, 6.4), Vector2(118.5, 33.9), Vector2(11.0, 5.0), Vector2(6.0, 5.4), Vector2(2.2, 7.4)]
const POD: Array[Vector2] = [
	Vector2(117.8, 41.9), Vector2(228.2, 71.3), Vector2(234.0, 66.0), Vector2(243.0, 40.7), Vector2(243.0, 35.2), Vector2(170.7, 16.0),
	Vector2(167.8, 6.4), Vector2(126.1, 6.4)]

## The anchors (README "Empties", mm there).
const MOUSE_1200 := Vector3(145.0, 16.0, -109.6)
const GAME_1200 := Vector3(109.8, 16.0, -109.6)
const DISK_1200 := Vector3(65.1, 16.0, -109.77)
const SERIAL_1200 := Vector3(9.2, 16.0, -109.6)
const PARALLEL_1200 := Vector3(-48.1, 16.0, -109.77)
const AUDIO_R_1200 := Vector3(-82.6, 17.8, -105.3)
const AUDIO_L_1200 := Vector3(-95.4, 17.8, -105.3)
const RGB_1200 := Vector3(-128.3, 16.0, -109.6)
const COMP_1200 := Vector3(-161.1, 17.8, -105.3)
const RF_1200 := Vector3(-191.6, 17.8, -103.3)
const POWER_1200 := Vector3(-212.1, 21.1, -100.9)
const CARD_1200 := Vector3(-188.4, 13.1, 27.1)
const TRAPDOOR_1200 := Vector3(30.8, 7.7, 23.55)
const EJECT_1200 := Vector3(243.0, 39.91, -100.15)
## The slot's middle on the pod's end, and its length and height, along the slope.
const SLOT_1200 := Vector3(244.9, 40.24, -61.6)
const SLOT_SIZE := Vector2(92.0, 6.0)
## [x, width, y, height, depth] of the port wall's windows, mm.
const WINDOWS_1200 := [[145.0, 30.6, 16.0, 16.0, 2.0], [109.8, 30.6, 16.0, 16.0, 2.0], [65.1, 50.4, 16.0, 16.0, 2.0], [9.2, 53.4, 16.0, 16.0, 2.0],
	[-48.1, 53.4, 16.0, 16.0, 2.0], [-82.6, 12.2, 17.8, 12.2, 3.0], [-95.4, 12.2, 17.8, 12.2, 3.0], [-128.3, 50.4, 16.0, 16.0, 2.0],
	[-161.1, 12.2, 17.8, 12.2, 3.0], [-191.6, 12.2, 17.8, 12.2, 5.0], [-212.1, 17.7, 20.6, 18.6, 7.0]]
## The lamps' windows' middles behind the nose: H. DISK, F. DISK, POWER.
const LAMPS_F := {"H. DISK": 142.5, "F. DISK": 134.8, "POWER": 127.0}
const LAMP_X := 201.8

const KEYS_A1200: Array = [
	["Esc", "Esc", 27, Vector3(-0.212884, 0.063150, -0.012047), 1.0, 1.0, true, false],
	["F1", "F1", 282, Vector3(-0.181737, 0.063150, -0.012047), 1.25, 1.0, true, false],
	["F2", "F2", 283, Vector3(-0.157925, 0.063150, -0.012047), 1.25, 1.0, true, false],
	["F3", "F3", 284, Vector3(-0.134112, 0.063150, -0.012047), 1.25, 1.0, true, false],
	["F4", "F4", 285, Vector3(-0.110300, 0.063150, -0.012047), 1.25, 1.0, true, false],
	["F5", "F5", 286, Vector3(-0.086487, 0.063150, -0.012047), 1.25, 1.0, true, false],
	["F6", "F6", 287, Vector3(-0.054007, 0.063150, -0.012047), 1.25, 1.0, true, false],
	["F7", "F7", 288, Vector3(-0.030194, 0.063150, -0.012047), 1.25, 1.0, true, false],
	["F8", "F8", 289, Vector3(-0.006382, 0.063150, -0.012047), 1.25, 1.0, true, false],
	["F9", "F9", 290, Vector3(0.017431, 0.063150, -0.012047), 1.25, 1.0, true, false],
	["F10", "F10", 291, Vector3(0.041243, 0.063150, -0.012047), 1.25, 1.0, true, false],
	["Grave", "~\n`", 96, Vector3(-0.208121, 0.056402, 0.015608), 1.5, 1.0, true, false],
	["1", "!\n1", 49, Vector3(-0.184309, 0.056402, 0.015608), 1.0, 1.0, false, false],
	["2", "@\n2", 50, Vector3(-0.165259, 0.056402, 0.015608), 1.0, 1.0, false, false],
	["3", "#\n3", 51, Vector3(-0.146209, 0.056402, 0.015608), 1.0, 1.0, false, false],
	["4", "$\n4", 52, Vector3(-0.127159, 0.056402, 0.015608), 1.0, 1.0, false, false],
	["5", "%\n5", 53, Vector3(-0.108109, 0.056402, 0.015608), 1.0, 1.0, false, false],
	["6", "^\n6", 54, Vector3(-0.089059, 0.056402, 0.015608), 1.0, 1.0, false, false],
	["7", "&\n7", 55, Vector3(-0.070009, 0.056402, 0.015608), 1.0, 1.0, false, false],
	["8", "*\n8", 56, Vector3(-0.050959, 0.056402, 0.015608), 1.0, 1.0, false, false],
	["9", "(\n9", 57, Vector3(-0.031909, 0.056402, 0.015608), 1.0, 1.0, false, false],
	["0", ")\n0", 48, Vector3(-0.012859, 0.056402, 0.015608), 1.0, 1.0, false, false],
	["Minus", "_\n-", 45, Vector3(0.006191, 0.056402, 0.015608), 1.0, 1.0, false, false],
	["Equals", "+\n=", 61, Vector3(0.025241, 0.056402, 0.015608), 1.0, 1.0, false, false],
	["Backslash", "¦\n\\", 92, Vector3(0.044291, 0.056402, 0.015608), 1.0, 1.0, false, false],
	["Backspace", "<-", 8, Vector3(0.063341, 0.056402, 0.015608), 1.0, 1.0, true, false],
	["Del", "Del", 127, Vector3(0.094393, 0.056402, 0.015608), 1.5, 1.0, true, false],
	["Help", "Help", 277, Vector3(0.122968, 0.056402, 0.015608), 1.5, 1.0, true, false],
	["KPLeftParen", "(", 278, Vector3(0.157067, 0.056402, 0.015608), 1.0, 1.0, true, false],
	["KPRightParen", ")", 279, Vector3(0.176117, 0.056402, 0.015608), 1.0, 1.0, true, false],
	["KPSlash", "/", 267, Vector3(0.195167, 0.056402, 0.015608), 1.0, 1.0, true, false],
	["KPAsterisk", "*", 268, Vector3(0.214217, 0.056402, 0.015608), 1.0, 1.0, true, false],
	["Tab", "Tab", 9, Vector3(-0.203359, 0.050050, 0.033621), 2.0, 1.0, true, false],
	["Q", "Q", 113, Vector3(-0.174784, 0.050050, 0.033621), 1.0, 1.0, false, false],
	["W", "W", 119, Vector3(-0.155734, 0.050050, 0.033621), 1.0, 1.0, false, false],
	["E", "E", 101, Vector3(-0.136684, 0.050050, 0.033621), 1.0, 1.0, false, false],
	["R", "R", 114, Vector3(-0.117634, 0.050050, 0.033621), 1.0, 1.0, false, false],
	["T", "T", 116, Vector3(-0.098584, 0.050050, 0.033621), 1.0, 1.0, false, false],
	["Y", "Y", 121, Vector3(-0.079534, 0.050050, 0.033621), 1.0, 1.0, false, false],
	["U", "U", 117, Vector3(-0.060484, 0.050050, 0.033621), 1.0, 1.0, false, false],
	["I", "I", 105, Vector3(-0.041434, 0.050050, 0.033621), 1.0, 1.0, false, false],
	["O", "O", 111, Vector3(-0.022384, 0.050050, 0.033621), 1.0, 1.0, false, false],
	["P", "P", 112, Vector3(-0.003334, 0.050050, 0.033621), 1.0, 1.0, false, false],
	["LeftBracket", "{\n[", 91, Vector3(0.015716, 0.050050, 0.033621), 1.0, 1.0, false, false],
	["RightBracket", "}\n]", 93, Vector3(0.034766, 0.050050, 0.033621), 1.0, 1.0, false, false],
	["KP7", "7", 263, Vector3(0.157067, 0.050050, 0.033621), 1.0, 1.0, false, false],
	["KP8", "8", 264, Vector3(0.176117, 0.050050, 0.033621), 1.0, 1.0, false, false],
	["KP9", "9", 265, Vector3(0.195167, 0.050050, 0.033621), 1.0, 1.0, false, false],
	["KPMinus", "-", 269, Vector3(0.214217, 0.050050, 0.033621), 1.0, 1.0, true, false],
	["Ctrl", "Ctrl", 306, Vector3(-0.210503, 0.044857, 0.051944), 1.25, 1.0, true, false],
	["CapsLock", "Caps\nLock", 301, Vector3(-0.189071, 0.044857, 0.051944), 1.0, 1.0, true, true],
	["A", "A", 97, Vector3(-0.170021, 0.044857, 0.051944), 1.0, 1.0, false, false],
	["S", "S", 115, Vector3(-0.150971, 0.044857, 0.051944), 1.0, 1.0, false, false],
	["D", "D", 100, Vector3(-0.131921, 0.044857, 0.051944), 1.0, 1.0, false, false],
	["F", "F", 102, Vector3(-0.112871, 0.044857, 0.051944), 1.0, 1.0, false, false],
	["G", "G", 103, Vector3(-0.093821, 0.044857, 0.051944), 1.0, 1.0, false, false],
	["H", "H", 104, Vector3(-0.074771, 0.044857, 0.051944), 1.0, 1.0, false, false],
	["J", "J", 106, Vector3(-0.055721, 0.044857, 0.051944), 1.0, 1.0, false, false],
	["K", "K", 107, Vector3(-0.036671, 0.044857, 0.051944), 1.0, 1.0, false, false],
	["L", "L", 108, Vector3(-0.017621, 0.044857, 0.051944), 1.0, 1.0, false, false],
	["Semicolon", ":\n;", 59, Vector3(0.001429, 0.044857, 0.051944), 1.0, 1.0, false, false],
	["Apostrophe", "\"\n'", 39, Vector3(0.020479, 0.044857, 0.051944), 1.0, 1.0, false, false],
	["Blank2B", "", 35, Vector3(0.039529, 0.044857, 0.051944), 1.0, 1.0, false, false],
	["Up", "^", 273, Vector3(0.108680, 0.044857, 0.051944), 1.0, 1.0, false, false],
	["KP4", "4", 260, Vector3(0.157067, 0.044857, 0.051944), 1.0, 1.0, false, false],
	["KP5", "5", 261, Vector3(0.176117, 0.044857, 0.051944), 1.0, 1.0, false, false],
	["KP6", "6", 262, Vector3(0.195167, 0.044857, 0.051944), 1.0, 1.0, false, false],
	["KPPlus", "+", 270, Vector3(0.214217, 0.044857, 0.051944), 1.0, 1.0, true, false],
	["LShift", "Shift", 304, Vector3(-0.205740, 0.040341, 0.070447), 1.75, 1.0, true, false],
	["Blank30", "", 60, Vector3(-0.179546, 0.040341, 0.070447), 1.0, 1.0, false, false],
	["Z", "Z", 122, Vector3(-0.160496, 0.040341, 0.070447), 1.0, 1.0, false, false],
	["X", "X", 120, Vector3(-0.141446, 0.040341, 0.070447), 1.0, 1.0, false, false],
	["C", "C", 99, Vector3(-0.122396, 0.040341, 0.070447), 1.0, 1.0, false, false],
	["V", "V", 118, Vector3(-0.103346, 0.040341, 0.070447), 1.0, 1.0, false, false],
	["B", "B", 98, Vector3(-0.084296, 0.040341, 0.070447), 1.0, 1.0, false, false],
	["N", "N", 110, Vector3(-0.065246, 0.040341, 0.070447), 1.0, 1.0, false, false],
	["M", "M", 109, Vector3(-0.046196, 0.040341, 0.070447), 1.0, 1.0, false, false],
	["Comma", "<\n,", 44, Vector3(-0.027146, 0.040341, 0.070447), 1.0, 1.0, false, false],
	["Period", ">\n.", 46, Vector3(-0.008096, 0.040341, 0.070447), 1.0, 1.0, false, false],
	["Slash", "?\n/", 47, Vector3(0.010954, 0.040341, 0.070447), 1.0, 1.0, false, false],
	["RShift", "Shift", 303, Vector3(0.046672, 0.040341, 0.070447), 2.75, 1.0, true, false],
	["Left", "<", 276, Vector3(0.089630, 0.040341, 0.070447), 1.0, 1.0, false, false],
	["Down", "v", 274, Vector3(0.108680, 0.040341, 0.070447), 1.0, 1.0, false, false],
	["Right", ">", 275, Vector3(0.127730, 0.040341, 0.070447), 1.0, 1.0, false, false],
	["KP1", "1", 257, Vector3(0.157067, 0.040341, 0.070447), 1.0, 1.0, false, false],
	["KP2", "2", 258, Vector3(0.176117, 0.040341, 0.070447), 1.0, 1.0, false, false],
	["KP3", "3", 259, Vector3(0.195167, 0.040341, 0.070447), 1.0, 1.0, false, false],
	["LAlt", "Alt", 308, Vector3(-0.196215, 0.036501, 0.089130), 1.25, 1.0, true, false],
	["LAmiga", "A", 311, Vector3(-0.172403, 0.036501, 0.089130), 1.25, 1.0, true, false],
	["Space", "", 32, Vector3(-0.074771, 0.036501, 0.089130), 9.0, 1.0, false, false],
	["RAmiga", "A", 312, Vector3(0.022860, 0.036501, 0.089130), 1.25, 1.0, true, false],
	["RAlt", "Alt", 307, Vector3(0.046672, 0.036501, 0.089130), 1.25, 1.0, true, false],
	["KP0", "0", 256, Vector3(0.166592, 0.036501, 0.089130), 2.0, 1.0, false, false],
	["KPPeriod", ".", 266, Vector3(0.195167, 0.036501, 0.089130), 1.0, 1.0, false, false],
	["KPEnter", "Enter", 271, Vector3(0.214217, 0.038420, 0.079793), 1.0, 2.0, true, false],
	["Return", "Return", 13, Vector3(0.060960, 0.047452, 0.042787), 1.25, 2.0, true, false],
]


func _init() -> void:
	super()
	hw = HALF_PODS * MM
	hd = FRONT * MM
	floor_h = 0.0025
	seam = 0.0307
	band_top = 0.0713
	case_color = CASE_1200
	port_anchors = [MOUSE_1200 * MM, GAME_1200 * MM]
	power_anchor = POWER_1200 * MM
	av_anchor = COMP_1200 * MM
	press_dir = PRESS_1200
	log_tag = "Amiga1200"
	led_at = Vector3(LAMP_X, _deck(LAMPS_F["POWER"]), FRONT - float(LAMPS_F["POWER"])) * MM


static func _deck(f: float) -> float:
	return DECK_K + SLOPE * f


func top_at(z: float) -> float:
	var f := FRONT - z / MM
	return (_deck(f) if f <= DECK_END else BLOCK_K + SLOPE * minf(f, 228.2)) * MM


func amiga_machine() -> String:
	return "a1200"


func key_rows() -> Array:
	return KEYS_A1200


func key_colors() -> Array[Color]:
	return [KEY_1200, GRAY_1200]


func deck_under(z: float) -> float:
	return _deck(FRONT - z)


func deck_tan() -> float:
	return SLOPE


## The slab's frame at a point: local +Y off the slope, -Z up it toward the back.
static func _tilt() -> Basis:
	return Basis(Vector3.RIGHT, atan(SLOPE))


# --- the case -------------------------------------------------------------------

static func _scaled(mm: Array[Vector2]) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for q in mm:
		out.append(q * MM)
	return out


func _build_case() -> void:
	var b := {}
	var shell := _st(b, case_color)
	var windows: Array = []
	for w: Array in WINDOWS_1200:
		var f0 := (WALL_F - float(w[4])) * MM
		var y0 := (float(w[2]) - float(w[3]) * 0.5) * MM
		var y1 := (float(w[2]) + float(w[3]) * 0.5) * MM
		windows.append([(float(w[0]) - float(w[1]) * 0.5) * MM, (float(w[0]) + float(w[1]) * 0.5) * MM,
			PackedVector2Array([Vector2(f0, y0), Vector2(0.232, y0), Vector2(0.232, y1), Vector2(f0, y1)])])
	windows.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
	var over_base := _scaled(OVER_BASE)
	for piece: Array in _window_slabs(-HALF_BASE * MM, HALF_BASE * MM, windows):
		_prism_cut(shell, over_base, float(piece[0]), float(piece[1]), piece[2])
	for s: float in [-1.0, 1.0]:
		_prism(shell, _scaled(OVER_SLAB), minf(s * HALF_BASE, s * HALF_SLAB) * MM, maxf(s * HALF_BASE, s * HALF_SLAB) * MM)
		_prism(shell, _scaled(POD), minf(s * HALF_SLAB, s * HALF_PODS) * MM, maxf(s * HALF_SLAB, s * HALF_PODS) * MM)
	var feet := _st(b, Color8(226, 220, 196))
	for at: Vector2 in [Vector2(206.3, -91.0), Vector2(-206.3, -91.0), Vector2(206.3, 78.7), Vector2(-206.3, 78.7)]:
		_tube(feet, Vector3(at.x, 0.0, at.y) * MM, Vector3.UP, 0.0058, 0.0025, 12)
	_commit(b, "Case")


# --- the details ------------------------------------------------------------------

func _build_details() -> void:
	var b := {}
	var groove := _st(b, Color8(168, 164, 155))
	var black := _st(b, PORT_BLACK)
	var cavity := _st(b, Color(0.02, 0.02, 0.02))
	var tilt := _tilt()
	var flat := Basis(Vector3.RIGHT, -PI * 0.5)
	# Seven grooves across the block, closed: a line in a darker shade of the case.
	for i in 7:
		var f := 220.3 - 5.77 * float(i)
		_box_turned(groove, Vector3(0.0, BLOCK_K + SLOPE * f, FRONT - f) * MM, Vector3(0.457, 0.0004, 0.003), tilt)
	# The parting line's shade round the pods and the front, and the trapdoor's seam underneath.
	for x: float in [-1.0, 1.0]:
		_box_turned(groove, Vector3(x * HALF_PODS, 33.4 + 2.5 + SLOPE * (180.0 - 225.0), FRONT - 180.0) * MM, Vector3(0.0003, 0.0007, 0.126), tilt)
	for r: Array in [[29.3, 194.0, 1.3, 2.0], [29.3, 194.0, 84.1, 84.8], [29.3, 30.0, 1.3, 84.8], [193.3, 194.0, 1.3, 84.8]]:
		_box(groove, Vector3(r[0], 2.4, r[2]) * MM, Vector3(r[1], 2.6, r[3]) * MM)
	# The vent row under the front, on the base's slope.
	for i in 44:
		var x := -193.0 + 8.8 * float(i)
		_box_turned(cavity, Vector3(x, 3.5, 103.2) * MM, Vector3(0.0033, 0.0005, 0.011), Basis(Vector3.RIGHT, atan(0.147)))
	# The PC Card slot low in the base's left side.
	_box(cavity, Vector3(-HALF_BASE - 0.1, 10.2, -0.2) * MM, Vector3(-HALF_BASE + 0.1, 16.0, 54.4) * MM)
	# The drive's slot along the slope in the right pod, and EJECT's hole under its rear end.
	_box_turned(black, SLOT_1200 * MM, Vector3(0.0002, (SLOT_SIZE.y + 2.0) * MM, (SLOT_SIZE.x + 3.0) * MM), tilt)
	_box_turned(cavity, SLOT_1200 * MM, Vector3(0.0005, SLOT_SIZE.y * MM, SLOT_SIZE.x * MM), tilt)
	_box_turned(cavity, Vector3(HALF_PODS, EJECT_1200.y - 0.8, EJECT_1200.z) * MM, Vector3(0.0003, 0.0082, 0.0192), tilt)
	_build_ports(b)
	_commit(b, "Details", {PORT_METAL.to_html(): 0.4})
	# The lamps: POWER (the machine's lamp, and its POWER button), F. DISK, H. DISK.
	var lens := _lamp("PowerLed", LAMPS_F["POWER"], 0.0002)
	_power_light_mesh = lens
	prep_power_light(POWER_GREEN, POWER_GREEN, led_glow_energy(), led_lit)
	lift_power_glow(tilt * Vector3.UP)
	_lamp_frame = _lamp("PowerLampFrame", LAMPS_F["POWER"], 0.0, Vector3(0.017, 0.0002, 0.0040), KEY_PLATE)
	build_drive_lamp(0.0002)
	_lamp("HardDiskLed", LAMPS_F["H. DISK"], 0.0002)
	for word: String in LAMPS_F:
		var f := float(LAMPS_F[word])
		_print("Legend_" + word.replace(". ", ""), word, Vector3(184.0, _deck(f) + 0.3, FRONT - f) * MM, tilt * flat, 0.0024, Color8(150, 146, 138))
	_eject_cap = MeshInstance3D.new()
	_eject_cap.name = "EjectButton"
	var cap := BoxMesh.new()
	cap.size = Vector3(0.006, 0.0062, 0.017)
	_eject_cap.mesh = cap
	_eject_cap.set_surface_override_material(0, _mat(Color8(222, 216, 196), 0.45))
	add_child(_eject_cap)
	_eject_cap.transform = Transform3D(tilt, EJECT_1200 * MM + Vector3(-0.003, 0.0, 0.0))
	# The printing: the badge over ESC and AMIGA molded over DEL and HELP.
	var badge := MeshInstance3D.new()
	badge.name = "CommodoreBadge"
	var plate_mesh := BoxMesh.new()
	plate_mesh.size = Vector3(0.0504, 0.0004, 0.0124)
	badge.mesh = plate_mesh
	badge.set_surface_override_material(0, _mat(Color8(188, 196, 208), 0.35))
	add_child(badge)
	badge.transform = Transform3D(tilt, Vector3(-198.6, _deck(159.0) + 0.1, FRONT - 159.0) * MM)
	_print("Badge", "C= Commodore A1200", Vector3(-198.6, _deck(159.0) + 0.5, FRONT - 159.0) * MM, tilt * flat, 0.0042, Color8(38, 48, 92))
	_print("AmigaLettering", "AMIGA", Vector3(121.8, _deck(135.2) + 0.3, FRONT - 135.2) * MM, tilt * flat, 0.021, Color8(190, 186, 177))
	_build_markers()


func _lamp(node_name: String, f: float, proud: float, size := Vector3(0.015, 0.0004, 0.0023), color := LAMP) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.name = node_name
	var window := BoxMesh.new()
	window.size = size
	out.mesh = window
	out.set_surface_override_material(0, _mat(color, 0.15))
	add_child(out)
	var tilt := _tilt()
	out.transform = Transform3D(tilt, Vector3(LAMP_X, _deck(f), FRONT - f) * MM + tilt * Vector3(0.0, proud, 0.0))
	return out


## F. DISK: DF0:'s motor, yellow (the parts list's LEDs: one green, two yellow).
func build_drive_lamp(proud: float) -> MeshInstance3D:
	var drive := _lamp("DriveLed", LAMPS_F["F. DISK"], proud)
	drive_light_led = PUAE_LED_DF0
	prep_drive_light(drive, FLOPPY_YELLOW, led_lit)
	return drive


func _build_ports(b: Dictionary) -> void:
	var wall := FRONT - WALL_F
	_build_sockets(b, wall, [[MOUSE_1200, "E", true, false], [GAME_1200, "E", true, false], [DISK_1200, "B23", false, true],
		[SERIAL_1200, "B", true, true], [PARALLEL_1200, "B", false, true], [RGB_1200, "B23", true, true]],
		[[AUDIO_R_1200, RCA_RED], [AUDIO_L_1200, RCA_WHITE_1200], [COMP_1200, RCA_YELLOW], [RF_1200, RCA_BROWN]], POWER_1200)


func _build_markers() -> void:
	var dc := Marker3D.new()
	dc.name = "DCInPort"
	dc.set_meta(&"out", Vector3.FORWARD)
	add_child(dc)
	dc.position = POWER_1200 * MM
	for pair: Array in [["ControlPort1Anchor", MOUSE_1200], ["ControlPort2Anchor", GAME_1200], ["AudioRAnchor", AUDIO_R_1200],
			["AudioLAnchor", AUDIO_L_1200], ["VideoAnchor", COMP_1200], ["DiskDriveAnchor", DISK_1200], ["SerialAnchor", SERIAL_1200],
			["ParallelAnchor", PARALLEL_1200], ["PowerAnchor", POWER_1200], ["RGBAnchor", RGB_1200], ["RFAnchor", RF_1200],
			["PCCardSeat", CARD_1200], ["TrapdoorSeat", TRAPDOOR_1200], ["EjectButtonPivot", EJECT_1200]]:
		var m := Marker3D.new()
		m.name = str(pair[0])
		add_child(m)
		m.position = (pair[1] as Vector3) * MM
	# A seated disk on the slope: its shutter end in (-X), its label off the deck, 24 left out for a hand.
	var seat := Marker3D.new()
	seat.name = "FloppySeat"
	add_child(seat)
	seat.transform = Transform3D(disk_basis(), SLOT_1200 * MM + Vector3((47.0 - DISK_BITE) * MM, 0.0, 0.0))


## A disk lying in the slot: its +Y (the shutter) toward -X, its +Z (the label) the deck's normal.
static func disk_basis() -> Basis:
	var up := -PRESS_1200
	return Basis(Vector3.LEFT.cross(up), Vector3.LEFT, up)


# --- the leads and the units ----------------------------------------------------------

## VIDEO's own socket (the A520 plugs there as on the A500). No trapdoor card is made for this machine.
func has_unit_socket(socket_id: String) -> bool:
	return socket_id == "amiga_rgb"


func configure_unit_socket(socket_id: String, socket: Node3D) -> void:
	var zone := socket as XRToolsSnapZone
	if zone == null or socket_id != "amiga_rgb":
		return
	zone.transform = _in_host(socket, Transform3D(Basis.IDENTITY, (RGB_1200 - A520_RGB_ANCHOR + A520_FOOT) * MM))
	zone.grab_distance = 0.08
	_hide_plate(zone)


func configure_av_ports(ports: Array) -> void:
	var at := [COMP_1200, AUDIO_L_1200, AUDIO_R_1200]
	for i in mini(ports.size(), at.size()):
		var port := ports[i] as Node3D
		port.position = (at[i] as Vector3) * MM
		port.rotation = Vector3(PI, 0.0, 0.0)
		if "show_jack" in port:
			port.set("show_jack", false)


func configure_cable_attach(attach_point: Node3D) -> void:
	super(attach_point)
	attach_point.position = COMP_1200 * MM


func _power_word_left() -> float:
	return 0.1775


# --- placement ----------------------------------------------------------------------

## Under the keys in front (they are buttons of their own), the block and the pods behind them.
func collision_boxes() -> Array[AABB]:
	var split := (FRONT - DECK_END) * MM
	return [AABB(Vector3(-HALF_SLAB * MM, 0.0, split), Vector3(HALF_SLAB * 2.0 * MM, 0.022, FRONT * MM - split)),
		AABB(Vector3(-HALF_PODS * MM, 0.0, -FRONT * MM), Vector3(HALF_PODS * 2.0 * MM, 0.0713, split + FRONT * MM))]
