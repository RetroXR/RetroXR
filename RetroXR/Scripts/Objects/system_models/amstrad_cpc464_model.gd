## RetroSystemModelAmstradCpc464 -- a primitive Amstrad CPC 464 (1984, the UK machine), at the sizes
## of RetroXR-models' amstrad/cpc/console. Built in code; nothing is loaded. The keys, the sockets
## and the case's builders are RetroSystemModelAtariWedge's.
##
##   the case     574.5 x 170 x 68, dark gray: an upper and a lower half that meet at a slanting
##                belt, the top falling 7.4 degrees to the front, slats along the top's rear edge
##                and the foot of the back, the long printed inlay over the keys;
##   the keys     74 in three openings, each 3.6 down. A key's code here is its character's where it
##                has one; CORE_KEYS says which cap32 reads for it (translate_key);
##   the deck     the machine's own slot: a cassette lies in the bay under the lid (LidPivot, 80
##                degrees up, sprung, shut by hand). STOP/EJECT is the game's EJECT. PLAY goes down
##                by itself while the machine is on with a tape under a shut lid, as cap32 runs the
##                tape itself; REC, REW, F.F. and PAUSE only move;
##   the right    VOLUME (a thumbwheel: the machine's own loudspeaker) and POWER (a slider that
##                stays where it is, so the machine comes back with its 5 V);
##   the back     MONITOR (picture only), 5V DC (DCInPort: the monitor's lead brings it), FLOPPY
##                DISC (the DDI-1's edge, `cpc_floppy_edge`), PRINTER and the stereo jack (drawn, not
##                wired), and one joystick port. A second joystick goes into the first one's base.
##
## The row yields to a mod's own CPC 464.
class_name RetroSystemModelAmstradCpc464
extends RetroSystemModelAtariWedge

const HD_MM := 85.5
## Half the width at the belt, at the top's edge, at the lower half's belt and at the underside.
const HALF := 287.25
const TOP_HALF := 284.26
const LOW_HALF := 286.05
const UNDER_HALF := 270.5
## Where the leaning ends begin, and the slatted strip behind the rest of the case (behind the front).
const END_X := 268.0
const REAR_F := 152.0
const FOOT := 1.6
## The top's height at the middle of the depth, and its rise toward the back.
const TOP_Y := 58.15
const TOP_TAN := 0.1302
const BELT_Y := 18.26
const BELT_TAN := 0.127

const CASE := Color8(64, 66, 70)
const DARK_KEY := Color8(43, 45, 49)
const GREEN_KEY := Color8(92, 168, 86)
const BLUE_KEY := Color8(60, 98, 172)
const RED_KEY := Color8(214, 66, 40)
const CREAM := Color8(236, 234, 222)
const YELLOW := Color8(232, 226, 178)
const INLAY := Color8(58, 66, 72)
const WHITE := Color8(228, 228, 222)
const DARK_INK := Color8(50, 54, 60)
const RED := Color8(222, 66, 44)
const GREEN := Color8(78, 158, 80)
const BLUE := Color8(58, 104, 184)
const MOLDED := Color8(112, 115, 120)
const JOINT := Color8(34, 35, 38)
const BAY := Color8(46, 48, 52)
const REFLECTOR := Color8(204, 207, 206)
const SHADE := Color8(24, 25, 27)
const SHELL_BLACK := Color8(74, 74, 76)
const LAMINATE := Color8(120, 128, 84)
const BOARD_GREEN := Color8(52, 98, 68)
const PANE := Color(0.38, 0.4, 0.42, 0.12)
const LAMP_OFF := Color8(110, 14, 22)

const LOOKS := {0: DARK_KEY, 2: GREEN_KEY, 3: BLUE_KEY, 4: RED_KEY}

## The back's sockets, each mouth on its anchor (the GLB's names).
const MONITOR := Vector3(120.8, 39.2, -80.6)
const DC := Vector3(96.0, 35.1, -81.6)
const FLOPPY := Vector3(-15.6, 28.4, -84.0)
const PRINTER := Vector3(-124.7, 28.4, -84.0)
const JOYSTICK := Vector3(-210.1, 35.4, -83.8)
const STEREO := Vector3(-234.6, 31.9, -83.3)
## The openings in the back: [x0, x1, y0, y1, how far in].
const BACK_OPENINGS := [[112.0, 129.6, 30.4, 48.0, 13.0], [90.6, 101.3, 29.0, 40.8, 12.0], [-64.6, 32.7, 21.1, 35.6, 24.0],
	[-164.6, -84.8, 21.1, 35.6, 24.0], [-220.0, -199.4, 29.0, 41.2, 12.0], [-238.3, -230.9, 28.2, 35.6, 12.0]]

## The loudspeaker, in the back behind the seven long slats.
const SPEAKER := Vector3(188.4, 44.2, -74.0)
const SLAT_PITCH := 5.98
const SLATS_SHUT := [-30, -12, 6, 9, 25, 27, 42]
const LOW_SLATS_SHUT := [-43, -30, -29, -13, -12, 4, 13, 14, 15]

## The disc interface in its own GLB frame (amstrad/cpc/disk-interface): its connector and its box.
const DDI_PLUG := Vector3(-19.8, 26.7, 22.0)
const DDI_LO := Vector3(-82.5, 0.0, 0.0)
const DDI_HI := Vector3(86.5, 71.2, 28.7)
const EDGE_SOCKET := "cpc_floppy_edge"

const LID_PIVOT := Vector3(204.2, 60.31, -41.41)
const LID_OPEN := 80.0
## The middle of a seated cassette: side A up, its tape edge to the front.
const CASSETTE_SEAT := Vector3(204.2, 45.52, -8.38)
const SPINDLES := {"SpindleSupply": Vector3(182.95, 41.54, -11.82), "SpindleTakeup": Vector3(225.45, 41.54, -11.82)}
const SPINDLE_RPS := 0.45

## The deck's keys on their rod: [name, legend, color].
const DECK := [["Rec", "●\nREC", RED_KEY], ["Play", "▶\nPLAY", DARK_KEY], ["Rew", "◀◀\nREW", DARK_KEY], ["Ff", "▶▶\nF.F.", DARK_KEY],
	["StopEject", "STOP\nEJECT", DARK_KEY], ["Pause", "PAUSE", DARK_KEY]]
const DECK_X := 158.6
const DECK_PITCH := 18.16
const DECK_ROD := Vector2(41.65, 60.9)
const DECK_PRESS := 10.0
const DECK_LATCH := 7.0
const DECK_TIME := 0.06

const WHEEL := Vector3(274.54, 23.94, 15.08)
const WHEEL_R := 12.6
const WHEEL_AXIS := Vector3(-0.0754, 0.9909, 0.1118)
const POWER_OFF_AT := Vector3(286.4, 29.3, -21.55)
const POWER_WAY := Vector3(0.0, 0.1122, -0.9937)
const POWER_THROW := 6.4
const LAMP_AT := Vector2(33.0, 48.2)

## [node name, legend, RETROK code in the room, the middle of its top (mm), width, depth (mm), look].
## Drawn up from the models' exports/keymap.json.
const ROWS: Array = [
	["Esc", "ESC", 27, Vector3(-241.47, 69.78, -13.44), 18.15, 18.15, 4],
	["1", "!\n1", 49, Vector3(-222.32, 69.78, -13.44), 18.15, 18.15, 0],
	["2", "\"\n2", 50, Vector3(-203.18, 69.78, -13.44), 18.15, 18.15, 0],
	["3", "#\n3", 51, Vector3(-184.03, 69.78, -13.44), 18.15, 18.15, 0],
	["4", "$\n4", 52, Vector3(-164.88, 69.78, -13.44), 18.15, 18.15, 0],
	["5", "%\n5", 53, Vector3(-145.72, 69.78, -13.44), 18.15, 18.15, 0],
	["6", "&\n6", 54, Vector3(-126.58, 69.78, -13.44), 18.15, 18.15, 0],
	["7", "'\n7", 55, Vector3(-107.42, 69.78, -13.44), 18.15, 18.15, 0],
	["8", "(\n8", 56, Vector3(-88.28, 69.78, -13.44), 18.15, 18.15, 0],
	["9", ")\n9", 57, Vector3(-69.12, 69.78, -13.44), 18.15, 18.15, 0],
	["0", "_\n0", 48, Vector3(-49.98, 69.78, -13.44), 18.15, 18.15, 0],
	["Minus", "=\n-", 45, Vector3(-30.82, 69.78, -13.44), 18.15, 18.15, 0],
	["Pound", "£\n↑", 61, Vector3(-11.68, 69.78, -13.44), 18.15, 18.15, 0],
	["Clr", "CLR", 127, Vector3(7.47, 69.78, -13.44), 18.15, 18.15, 0],
	["Del", "DEL", 8, Vector3(31.41, 69.78, -13.44), 27.72, 18.15, 2],
	["Tab", "TAB", 9, Vector3(-236.69, 67.29, 5.67), 27.73, 18.15, 2],
	["Q", "Q", 113, Vector3(-212.75, 67.29, 5.67), 18.15, 18.15, 0],
	["W", "W", 119, Vector3(-193.6, 67.29, 5.67), 18.15, 18.15, 0],
	["E", "E", 101, Vector3(-174.45, 67.29, 5.67), 18.15, 18.15, 0],
	["R", "R", 114, Vector3(-155.3, 67.29, 5.67), 18.15, 18.15, 0],
	["T", "T", 116, Vector3(-136.15, 67.29, 5.67), 18.15, 18.15, 0],
	["Y", "Y", 121, Vector3(-117, 67.29, 5.67), 18.15, 18.15, 0],
	["U", "U", 117, Vector3(-97.85, 67.29, 5.67), 18.15, 18.15, 0],
	["I", "I", 105, Vector3(-78.7, 67.29, 5.67), 18.15, 18.15, 0],
	["O", "O", 111, Vector3(-59.55, 67.29, 5.67), 18.15, 18.15, 0],
	["P", "P", 112, Vector3(-40.4, 67.29, 5.67), 18.15, 18.15, 0],
	["At", "|\n@", 64, Vector3(-21.25, 67.29, 5.67), 18.15, 18.15, 0],
	["LBracket", "[", 91, Vector3(-2.1, 67.29, 5.67), 18.15, 18.15, 0],
	["CapsLock", "CAPS\nLOCK", 301, Vector3(-234.29, 64.83, 24.61), 32.51, 18.15, 2],
	["A", "A", 97, Vector3(-207.96, 64.83, 24.61), 18.15, 18.15, 0],
	["S", "S", 115, Vector3(-188.81, 64.83, 24.61), 18.15, 18.15, 0],
	["D", "D", 100, Vector3(-169.66, 64.83, 24.61), 18.15, 18.15, 0],
	["F", "F", 102, Vector3(-150.51, 64.83, 24.61), 18.15, 18.15, 0],
	["G", "G", 103, Vector3(-131.36, 64.83, 24.61), 18.15, 18.15, 0],
	["H", "H", 104, Vector3(-112.21, 64.83, 24.61), 18.15, 18.15, 0],
	["J", "J", 106, Vector3(-93.06, 64.83, 24.61), 18.15, 18.15, 0],
	["K", "K", 107, Vector3(-73.91, 64.83, 24.61), 18.15, 18.15, 0],
	["L", "L", 108, Vector3(-54.76, 64.83, 24.61), 18.15, 18.15, 0],
	["Colon", "*\n:", 58, Vector3(-35.61, 64.83, 24.61), 18.15, 18.15, 0],
	["Semicolon", "+\n;", 59, Vector3(-16.46, 64.83, 24.61), 18.15, 18.15, 0],
	["RBracket", "]", 93, Vector3(2.69, 64.83, 24.61), 18.15, 18.15, 0],
	["LShift", "SHIFT", 304, Vector3(-229.51, 62.36, 43.56), 42.09, 18.15, 2],
	["Z", "Z", 122, Vector3(-198.39, 62.36, 43.56), 18.15, 18.15, 0],
	["X", "X", 120, Vector3(-179.24, 62.36, 43.56), 18.15, 18.15, 0],
	["C", "C", 99, Vector3(-160.09, 62.36, 43.56), 18.15, 18.15, 0],
	["V", "V", 118, Vector3(-140.94, 62.36, 43.56), 18.15, 18.15, 0],
	["B", "B", 98, Vector3(-121.79, 62.36, 43.56), 18.15, 18.15, 0],
	["N", "N", 110, Vector3(-102.64, 62.36, 43.56), 18.15, 18.15, 0],
	["M", "M", 109, Vector3(-83.49, 62.36, 43.56), 18.15, 18.15, 0],
	["Comma", "<\n,", 44, Vector3(-64.34, 62.36, 43.56), 18.15, 18.15, 0],
	["Period", ">\n.", 46, Vector3(-45.19, 62.36, 43.56), 18.15, 18.15, 0],
	["Slash", "?\n/", 47, Vector3(-26.04, 62.36, 43.56), 18.15, 18.15, 0],
	["Backslash", "\\", 92, Vector3(-6.89, 62.36, 43.56), 18.15, 18.15, 0],
	["RShift", "SHIFT", 303, Vector3(24.23, 62.36, 43.56), 42.09, 18.15, 2],
	["Space", "", 32, Vector3(-102.64, 59.86, 62.77), 171.35, 18.15, 0],
	["Ctrl", "CTRL", 306, Vector3(-6.89, 59.86, 62.77), 18.15, 18.15, 2],
	["Enter", "ENTER", 13, Vector3(26.62, 66.06, 15.14), 37.3, 37.41, 3],
	["Up", "↑", 273, Vector3(93.4, 75.44, -56.94), 18.15, 18.15, 0],
	["Left", "←", 276, Vector3(74.15, 73, -38.13), 18.15, 18.15, 0],
	["Copy", "COPY", 308, Vector3(93.4, 73, -38.13), 18.15, 18.15, 2],
	["Right", "→", 275, Vector3(112.5, 73, -38.13), 18.15, 18.15, 0],
	["Down", "↓", 274, Vector3(93.4, 70.52, -19.14), 18.15, 18.15, 0],
	["Pad7", "7", 263, Vector3(74.15, 67.29, 5.67), 18.15, 18.15, 0],
	["Pad8", "8", 264, Vector3(93.4, 67.29, 5.67), 18.15, 18.15, 0],
	["Pad9", "9", 265, Vector3(112.5, 67.29, 5.67), 18.15, 18.15, 0],
	["Pad4", "4", 260, Vector3(74.15, 64.83, 24.61), 18.15, 18.15, 0],
	["Pad5", "5", 261, Vector3(93.4, 64.83, 24.61), 18.15, 18.15, 0],
	["Pad6", "6", 262, Vector3(112.5, 64.83, 24.61), 18.15, 18.15, 0],
	["Pad1", "1", 257, Vector3(74.15, 62.36, 43.56), 18.15, 18.15, 0],
	["Pad2", "2", 258, Vector3(93.4, 62.36, 43.56), 18.15, 18.15, 0],
	["Pad3", "3", 259, Vector3(112.5, 62.36, 43.56), 18.15, 18.15, 0],
	["Pad0", "0", 256, Vector3(74.15, 59.86, 62.77), 18.15, 18.15, 0],
	["PadDot", ".", 266, Vector3(93.4, 59.86, 62.77), 18.15, 18.15, 0],
	["PadEnter", "ENTER", 271, Vector3(112.5, 59.86, 62.77), 18.15, 18.15, 3],
]

## ENTER is an L: its top and its foot about the top's middle ([x, z] mm).
const ENTER_TOP := [Vector2(-15.73, -15.71), Vector2(15.73, -15.71), Vector2(15.73, 15.71), Vector2(-10.94, 15.71), Vector2(-10.94, -3.4), Vector2(-15.73, -3.4)]
const ENTER_BASE := [Vector2(-18.65, -17.09), Vector2(18.65, -17.09), Vector2(18.65, 20.32), Vector2(-13.86, 20.32), Vector2(-13.86, 1.21), Vector2(-18.65, 1.21)]

## What cap32 reads for each key: its codes are PLACES on the CPC's keyboard. Several of a real
## keyboard's keys lead to one here, and nothing else reaches the core: it opens menus of its own on
## F9, F10, HOME, END, PAGE UP, PAGE DOWN and INSERT, and then takes no more keys.
const CORE_KEYS := {
	64: 91, 91: 93, 93: 92, 92: 96, 59: 39, 58: 59, 303: 304,
	# A real keyboard's ` and ', its right CTRL, and F1 to F10 for the CPC's f1 to f0.
	96: 96, 39: 59, 305: 306, 282: 257, 283: 258, 284: 259, 285: 260, 286: 261, 287: 262, 288: 263, 289: 264, 290: 265, 291: 256,
}
## A real keyboard's key -> the key that moves for it here, where that is another.
const SHOWN_AS := {96: 92, 39: 58, 305: 306, 282: 257, 283: 258, 284: 259, 285: 260, 286: 261, 287: 262, 288: 263, 289: 264, 290: 265, 291: 256}

var _lid: Node3D = null
var _lid_driver: Node3D = null
var _lid_hinge: VRSpringLatchedHinge = null
var _slot: XRToolsSnapZone = null
var _cassette: Node3D = null
var _play_down := false
## Deck key name -> its pivot; and each one's tween.
var _deck: Dictionary = {}
var _deck_tweens: Dictionary = {}
var _deck_buttons: Dictionary = {}
var _spindles: Array[Node3D] = []
var _volume: VRKnob = null
var _power_cap: MeshInstance3D = null


func _init() -> void:
	super()
	hw = HALF * MM
	hd = HD_MM * MM
	band_top = 68.0 * MM
	case_color = CASE
	port_anchors = [JOYSTICK * MM]
	av_anchor = MONITOR * MM
	power_anchor = DC * MM
	cart_anchor = CASSETTE_SEAT * MM
	av_port_scene = "res://Scenes/Objects/cables/amstrad_monitor_port.tscn"
	press_dir = Vector3(0.0, -0.99163, -0.12911)
	key_travel = 3.6
	rows = ROWS
	key_meta = &"amstrad_cpc464_key"
	log_tag = "AmstradCPC464"
	key_color = DARK_KEY
	key_ink = CREAM
	led_lit = 1.8


# --- the case -------------------------------------------------------------------

## The top's height (mm) at `y` behind the middle of the depth, and the belt's.
static func top_y(y: float) -> float:
	return TOP_Y + TOP_TAN * y


static func belt_y(y: float) -> float:
	return BELT_Y + BELT_TAN * y


func top_at(z: float) -> float:
	return top_y(-z / MM) * MM


static func _tilt() -> Basis:
	return Basis(Vector3.RIGHT, atan(TOP_TAN))


## The top's own frame: x across, y square off it, z down its slope to the front.
static func _plane() -> Transform3D:
	return Transform3D(_tilt(), Vector3(0.0, TOP_Y, 0.0) * MM)


## A place on the top (mm): (x, y behind the middle) in plan, `h` off it.
static func on_top(x: float, y: float, h: float) -> Vector3:
	return Vector3(x, top_y(y), -y) + _tilt() * Vector3(0.0, h, 0.0)


## A box in the top's frame, over [x0, x1] x [y0, y1] in plan, from h0 to h1 off it.
static func _flat(st: SurfaceTool, x0: float, x1: float, y0: float, y1: float, h0: float, h1: float) -> void:
	var k := sqrt(1.0 + TOP_TAN * TOP_TAN)
	_box(st, Vector3(x0, h0, -y1 * k) * MM, Vector3(x1, h1, -y0 * k) * MM)


## A cut in the case under a plan rectangle of the top, `deep` below it, in `steps` steps.
static func _well(x0: float, x1: float, y0: float, y1: float, deep: float, steps := 1) -> Array:
	var out: Array = []
	for i in steps:
		var a := lerpf(y0, y1, float(i) / steps)
		var b := lerpf(y0, y1, float(i + 1) / steps)
		out.append([x0, x1, HD_MM + a, HD_MM + b, top_y(a) - deep, 90.0])
	return out


static func _slat_x(i: int) -> float:
	return SLAT_PITCH * float(i)


func _build_case() -> void:
	var b := {}
	var shell := _st(b, case_color)
	var back := HD_MM + 85.0
	var belt := func(f: float) -> Vector2: return Vector2(f, belt_y(f - HD_MM))
	var top := func(f: float) -> Vector2: return Vector2(f, top_y(f - HD_MM))
	var front_up := [Vector2(0.0, top_y(-HD_MM) - 2.2), Vector2(0.7, top_y(-HD_MM) - 0.7), top.call(2.4)]
	var rear_up := [top.call(back - 9.9), Vector2(back - 8.1, 66.6), belt.call(back)]
	var rear_low := [belt.call(back - 1.2), Vector2(back - 6.6, FOOT)]
	var holes: Array = []
	for o: Array in BACK_OPENINGS:
		holes.append([o[0], o[1], back - float(o[4]), 260.0, o[2], o[3]])
	# The front part, with the keys' openings, the bay, the deck keys' recess and the right end's slots.
	cuts = holes.duplicate()
	for w: Array in [_well(-251.4, 46.2, -54.4, 23.1, 10.0, 4), _well(-189.4, 3.0, -73.3, -54.4, 10.0),
			_well(82.65, 103.5, 8.3, 27.2, 10.0), _well(63.65, 122.65, 27.2, 47.6, 10.0), _well(82.65, 103.5, 47.6, 66.4, 10.0),
			_well(63.6, 122.7, -73.6, 3.7, 10.0, 4), _well(144.4, 264.6, -30.1, 46.2, 5.5, 4), _well(149.7, 259.3, -28.3, 41.2, 18.6, 4),
			_well(144.2, 264.6, -90.0, -63.7, 5.6, 3), _well(148.9, 258.6, -82.5, -64.3, 15.0), _well(161.8, 188.0, 49.8, 58.1, 1.6)]:
		cuts.append_array(w)
	cuts.append([258.0, END_X, HD_MM - 28.3, HD_MM - 2.1, 21.2, 28.5])
	cuts.append([276.0, END_X, HD_MM + 17.6, HD_MM + 31.8, 25.8, 33.5])
	_solid(shell, PackedVector2Array([belt.call(1.9)] + front_up + [top.call(REAR_F), belt.call(REAR_F)]), -END_X, END_X)
	_solid(shell, PackedVector2Array([belt.call(3.1), Vector2(10.2, FOOT), Vector2(REAR_F, FOOT), belt.call(REAR_F)]), -END_X, END_X)
	# The strip along the back, with the slats in it.
	cuts = holes.duplicate()
	for i in range(-44, 45):
		if not i in SLATS_SHUT:
			cuts.append([_slat_x(i) - 1.5, _slat_x(i) + 1.5, HD_MM + 70.3, 260.0, 38.6 if i >= 29 and i <= 35 else 58.6, 90.0])
	_solid(shell, PackedVector2Array([belt.call(REAR_F), top.call(REAR_F)] + rear_up), -END_X, END_X)
	cuts = holes.duplicate()
	for i in range(-44, 45):
		if not i in LOW_SLATS_SHUT:
			cuts.append([_slat_x(i) - 1.23, _slat_x(i) + 1.23, HD_MM + 68.8, 260.0, 0.0, 15.3])
	_solid(shell, PackedVector2Array([Vector2(REAR_F, FOOT), belt.call(REAR_F)] + rear_low), -END_X, END_X)
	# The ends, leaning in over the belt and under it; the right one has VOLUME's and POWER's slots.
	var upper := PackedVector2Array([belt.call(1.9)] + front_up + rear_up)
	var lower := PackedVector2Array([belt.call(3.1), Vector2(10.2, FOOT)] + [rear_low[1], rear_low[0]])
	for side: float in [-1.0, 1.0]:
		_end(shell, side, upper, func(p: Vector2) -> float: return end_x(p.x - HD_MM, p.y),
			[] if side < 0.0 else [[Vector2(HD_MM - 28.3, 21.2), Vector2(HD_MM - 2.1, 28.5)], [Vector2(HD_MM + 17.6, 25.8), Vector2(HD_MM + 31.8, 33.5)]])
		_end(shell, side, lower, func(p: Vector2) -> float:
			return lerpf(UNDER_HALF, LOW_HALF, clampf((p.y - FOOT) / maxf(belt_y(p.x - HD_MM) - FOOT, 1.0), 0.0, 1.0)), [])
	var pads := _st(b, PORT_BLACK)
	for at: Vector2 in [Vector2(-252.4, -64.0), Vector2(0.0, -64.8), Vector2(252.4, -64.0), Vector2(-252.4, 62.7), Vector2(0.0, 62.8), Vector2(252.4, 62.7)]:
		_tube(pads, Vector3(at.x, FOOT, at.y) * MM, Vector3.DOWN, 3.9 * MM, FOOT * MM, 12)
	_commit(b, "Case")


## The upper half's half width (mm) at `y` behind the middle, `h` over the table.
static func end_x(y: float, h: float) -> float:
	return lerpf(HALF, TOP_HALF, clampf((h - belt_y(y)) / (top_y(y) - belt_y(y)), 0.0, 1.0))


## An end of a half: its profile from END_X out to x_at((f, y)), `holes` ([lo, hi] in (f, y)) through it.
func _end(st: SurfaceTool, side: float, profile: PackedVector2Array, x_at: Callable, holes: Array) -> void:
	var n := 10
	for i in n:
		var f0 := 171.0 * float(i) / n
		var f1 := 171.0 * float(i + 1) / n
		var strip := PackedVector2Array([Vector2(f0, -9.0), Vector2(f1, -9.0), Vector2(f1, 99.0), Vector2(f0, 99.0)])
		for band: PackedVector2Array in Geometry2D.intersect_polygons(profile, strip):
			for piece: PackedVector2Array in _cut_holes([band], holes):
				var out: Array[Vector3] = []
				for p in piece:
					out.append(Vector3(side * float(x_at.call(p)), p.y, HD_MM - p.x) * MM)
				var idx := Geometry2D.triangulate_polygon(piece)
				for t in range(0, idx.size(), 3):
					var a := out[idx[t]]
					var c := out[idx[t + 1]]
					var d := out[idx[t + 2]]
					var up := (c - a).cross(d - a).normalized()
					_tri(st, a, c, d, up if up.x * side > 0.0 else -up)
				var ccw := not Geometry2D.is_polygon_clockwise(piece)
				for j in piece.size():
					var k := (j + 1) % piece.size()
					var d := piece[k] - piece[j]
					# The strips' own edges are inside the case.
					if d.length() < 1e-4 or absf(d.x) < 1e-4 and (absf(piece[j].x - f0) < 1e-3 or absf(piece[j].x - f1) < 1e-3):
						continue
					var o := Vector2(d.y, -d.x).normalized() * (1.0 if ccw else -1.0)
					_quad(st, Vector3(side * END_X * MM, out[j].y, out[j].z), Vector3(side * END_X * MM, out[k].y, out[k].z), out[k], out[j], Vector3(0.0, o.y, -o.x))


## What was built in the top's frame, put there.
func _lay_on_top(b: Dictionary, node_name: String, roughness := {}) -> Node3D:
	var holder := _commit(b, node_name, roughness)
	holder.transform = _plane()
	return holder


## A word on the top, or on `on` in the top's frame: its capitals fill [x0, x1] x [y0, y1] in plan.
func _word(on: Node3D, text: String, x0: float, x1: float, y0: float, y1: float, ink: Color, h := 0.45) -> Label3D:
	var l := _label(text, (y1 - y0) / 0.72 * MM, ink)
	l.name = "Word_%s" % text.replace(" ", "")
	on.add_child(l)
	_fit(l, x1 - x0)
	var k := sqrt(1.0 + TOP_TAN * TOP_TAN)
	l.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5) * l.basis, Vector3((x0 + x1) * 0.5, h, -(y0 + y1) * 0.5 * k) * MM)
	return l


## Draws a label out to `width` (mm) across.
static func _fit(l: Label3D, width: float) -> void:
	var natural := l.font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x * l.pixel_size / MM
	l.basis = Basis.from_scale(Vector3(width / maxf(natural, 0.1), 1.0, 1.0))


# --- the details ------------------------------------------------------------------

func _build_details() -> void:
	_build_inlays()
	_build_bay()
	_build_lid()
	_build_deck()
	var b := {}
	_build_back(b)
	_build_right_end(b)
	_commit(b, "Details", {PORT_METAL.to_html(): 0.35, CAVITY.to_html(): 1.0})
	_build_volume()
	_build_power()
	var lens := CylinderMesh.new()
	lens.top_radius = 2.0 * MM
	lens.bottom_radius = 2.1 * MM
	lens.height = 1.6 * MM
	lens.radial_segments = 16
	_build_lamp(lens, Transform3D(_tilt(), on_top(LAMP_AT.x, LAMP_AT.y, 0.6) * MM), _tilt().y)
	_build_markers({"MonitorAnchor": MONITOR, "PowerAnchor": DC, "FloppyAnchor": FLOPPY, "PrinterAnchor": PRINTER,
		"JoystickAnchor": JOYSTICK, "StereoAnchor": STEREO, "CassetteSeat": CASSETTE_SEAT})
	(get_node("CassetteSeat") as Node3D).basis = _seat_basis()


## The long inlay over the keys and the one under the lid, as printed; the counter.
func _build_inlays() -> void:
	var b := {}
	var ground := _st(b, INLAY)
	var white := _st(b, WHITE)
	var red := _st(b, RED)
	var green := _st(b, GREEN)
	var blue := _st(b, BLUE)
	var seam := _st(b, JOINT)
	for r: Array in [[-251.3, 46.2, 31.4, 55.1], [144.2, 264.5, -60.6, -33.1]]:
		_flat(seam, r[0] - 0.4, r[1] + 0.4, r[2] - 0.4, r[3] + 0.4, -0.1, 0.05)
		_flat(ground, r[0], r[1], r[2], r[3], -0.1, 0.12)
	# The block of color.
	_flat(white, -5.4, 15.4, 35.6, 42.8, 0.0, 0.22)
	for lozenge: Array in [[red, -4.3, 1.4], [green, 2.2, 8.0], [blue, 8.7, 14.5]]:
		for y: Vector2 in [Vector2(37.0, 39.0), Vector2(39.8, 41.7)]:
			_flat(lozenge[0], lozenge[1], lozenge[2], y.x, y.y, 0.0, 0.32)
	# Under the lid: what plugs into what.
	_flat(green, 155.0, 190.8, -41.0, -36.0, 0.0, 0.22)
	_flat(red, 154.8, 190.8, -49.6, -44.3, 0.0, 0.22)
	_frame(white, ground, 154.8, 190.7, -58.2, -53.0)
	_flat(green, 190.8, 225.1, -38.76, -38.44, 0.0, 0.22)
	_flat(green, 240.3, 247.6, -39.06, -38.74, 0.0, 0.22)
	_flat(green, 247.44, 247.76, -49.5, -38.74, 0.0, 0.22)
	_flat(white, 225.1, 240.3, -47.0, -36.2, 0.0, 0.22)
	_flat(green, 225.5, 239.9, -46.6, -36.6, 0.0, 0.32)
	_flat(red, 190.8, 201.76, -47.16, -46.84, 0.0, 0.22)
	_flat(red, 201.44, 201.76, -52.86, -46.84, 0.0, 0.22)
	_flat(red, 201.6, 212.0, -52.86, -52.54, 0.0, 0.22)
	_flat(white, 190.7, 212.0, -55.96, -55.64, 0.0, 0.22)
	_frame(white, ground, 212.0, 254.5, -58.8, -49.5)
	_flat(white, 215.0, 240.3, -56.7, -53.7, 0.0, 0.37)
	_flat(ground, 215.32, 239.98, -56.38, -54.02, 0.0, 0.42)
	_flat(red, 242.2, 252.5, -56.8, -51.5, 0.0, 0.42)
	# The dark under the keys, and the deck keys' recess with the hole they stand in.
	var shade := _st(b, SHADE)
	for r: Array in [[-251.4, 46.2, -54.4, 23.1], [-189.4, 3.0, -73.3, -54.4], [82.65, 103.5, 8.3, 66.4], [63.65, 82.65, 27.2, 47.6],
			[103.5, 122.65, 27.2, 47.6], [63.6, 122.7, -73.6, 3.7]]:
		_flat(shade, r[0], r[1], r[2], r[3], -6.6, -6.3)
	_flat(_st(b, CASE), 144.2, 264.6, -85.4, -63.7, -5.7, -5.2)
	_flat(_st(b, CAVITY), 148.9, 258.6, -82.5, -64.3, -5.3, -5.1)
	# The dark in the slats along the rear edge.
	_flat(_st(b, CAVITY), -266.0, 266.0, 70.3, 75.6, -1.9, -1.7)
	# The counter: three wheels in a window, and the reset's post beside it.
	var black := _st(b, PORT_BLACK)
	_flat(black, 165.6, 175.5, 51.7, 56.6, -1.7, -1.4)
	_flat(black, 182.55, 185.0, 51.8, 56.9, -1.6, 3.6)
	_flat(black, 181.3, 182.55, 50.9, 57.2, -1.6, -1.0)
	var top := _lay_on_top(b, "Top", {CAVITY.to_html(): 1.0, SHADE.to_html(): 0.9})
	for i in 3:
		_word(top, "0", 166.6 + 3.2 * i, 168.1 + 3.2 * i, 52.8, 55.5, WHITE, -1.25).name = "CounterWheel%d" % (i + 1)
	var maker := _word(top, "AMSTRAD", -241.0, -198.0, 37.4, 47.9, WHITE)
	maker.outline_size = 9
	maker.outline_modulate = WHITE
	_word(top, "64k COLOUR PERSONAL COMPUTER", -192.0, -101.5, 36.05, 39.7, WHITE)
	_word(top, "CPC 464", -43.9, -10.0, 36.05, 42.95, WHITE)
	_word(top, "COLOUR", 16.7, 33.0, 35.8, 38.6, WHITE)
	_word(top, "ON", 25.4, 29.7, 46.6, 49.0, WHITE)
	_word(top, "MONITOR", 164.5, 181.3, -39.85, -37.15, WHITE)
	_word(top, "TAPE", 168.5, 177.2, -48.3, -45.6, DARK_INK)
	_word(top, "COMPUTER", 162.8, 182.5, -57.0, -54.2, WHITE)
	_word(top, "COUNTER", 165.8, 176.6, 60.0, 61.8, MOLDED, 0.1)
	_word(top, "RESET", 180.9, 187.7, 60.0, 61.8, MOLDED, 0.1)


## A box in outline: `ink` with the ground laid over its middle.
static func _frame(ink: SurfaceTool, ground: SurfaceTool, x0: float, x1: float, y0: float, y1: float) -> void:
	_flat(ink, x0, x1, y0, y1, 0.0, 0.22)
	_flat(ground, x0 + 0.32, x1 - 0.32, y0 + 0.32, y1 - 0.32, 0.0, 0.32)


# --- the cassette deck --------------------------------------------------------------

static func _seat_basis() -> Basis:
	return _tilt() * Basis(Vector3.RIGHT, -PI * 0.5) * Basis.IDENTITY


## The bay's floor and what stands on it: the reflector, the heads' sunk place, the chassis' strip.
func _build_bay() -> void:
	var b := {}
	_flat(_st(b, BAY), 149.7, 259.3, -28.3, 41.2, -20.0, -18.0)
	_flat(_st(b, REFLECTOR), 192.2, 216.0, 2.4, 16.2, -18.0, -17.8)
	_flat(_st(b, CAVITY), 170.0, 239.0, -21.4, -8.2, -18.0, -17.8)
	var metal := _st(b, PORT_METAL)
	_flat(metal, 160.3, 248.6, -28.0, -21.6, -18.0, -16.5)
	for r: Array in [[174.7, 182.5, 32.3, 40.9], [233.5, 241.5, 32.3, 40.9]]:
		_flat(metal, r[0], r[1], r[2], r[3], -18.0, -17.7)
	_flat(_st(b, PORT_BLACK), 162.0, 171.0, 28.6, 38.0, -18.0, -12.0)
	_lay_on_top(b, "Bay")
	for key: String in SPINDLES:
		var hub := Node3D.new()
		hub.name = key
		add_child(hub)
		hub.transform = Transform3D(_tilt(), (SPINDLES[key] as Vector3) * MM)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tube(st, Vector3(0.0, -1.0, 0.0) * MM, Vector3.UP, 5.7 * MM, 1.4 * MM, 16)
		_tube(st, Vector3.ZERO, Vector3.UP, 3.0 * MM, 9.3 * MM, 12)
		for i in 3:
			var turn := Basis(Vector3.UP, TAU * float(i) / 3.0)
			_box_turned(st, turn * Vector3(3.4, 4.2, 0.0) * MM, Vector3(2.0, 8.4, 1.2) * MM, turn)
		var mesh := MeshInstance3D.new()
		mesh.name = "%sMesh" % key
		mesh.mesh = st.commit()
		mesh.material_override = _mat(PORT_BLACK, 0.4)
		hub.add_child(mesh)
		_spindles.append(hub)


## The lid on its hinge at the back: a frame round a clear pane, the printed inlay in front.
func _build_lid() -> void:
	_lid = Node3D.new()
	_lid.name = "LidPivot"
	add_child(_lid)
	_lid.position = LID_PIVOT * MM
	var b := {}
	var frame := _st(b, CASE)
	for r: Array in [[145.4, 159.7, -29.0, 42.6], [249.8, 264.0, -29.0, 42.6], [159.7, 249.8, -29.0, 2.3], [159.7, 249.8, 36.0, 42.6]]:
		_flat(frame, r[0], r[1], r[2], r[3], -3.0, -0.6)
	var ground := _st(b, INLAY)
	var white := _st(b, WHITE)
	_flat(ground, 146.6, 262.8, -27.9, -0.3, -0.7, 0.0)
	for r: Array in [[184.1, 226.6, -7.56, -7.24], [183.94, 184.26, -7.4, -1.0], [226.44, 226.76, -7.4, -1.0], [182.1, 186.1, -4.36, -4.04],
			[224.6, 228.6, -4.36, -4.04], [195.24, 195.56, -7.4, -1.0], [215.24, 215.56, -7.4, -1.0], [205.19, 205.51, -10.3, -1.0]]:
		_flat(white, r[0], r[1], r[2], r[3], -0.1, 0.1)
	for i in 4:
		for x: float in [197.2 + 2.03 * i, 207.4 + 1.93 * i]:
			_flat(white, x - 0.16, x + 0.16, -7.4, -5.3, -0.1, 0.1)
	_flat(_st(b, RED), 162.0, 247.9, -24.7, -18.2, -0.1, 0.1)
	var leaf := _commit(b, "Lid")
	_word(leaf, "MICRO  COMPUTER  SOFTWARE  DATACORDER", 163.8, 246.0, -23.0, -20.0, DARK_INK, 0.25)
	var pane := MeshInstance3D.new()
	pane.name = "Pane"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_flat(st, 145.6, 263.9, 0.7, 40.3, -0.55, 0.0)
	pane.mesh = st.commit()
	var glass := StandardMaterial3D.new()
	glass.albedo_color = PANE
	glass.roughness = 0.06
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.material_override = glass
	leaf.add_child(pane)
	remove_child(leaf)
	_lid.add_child(leaf)
	leaf.transform = _lid.transform.affine_inverse() * _plane()
	_build_hinge()


## The spring latch: the lid springs up when let go (open_lid) and is pushed home by hand. The hinge
## turns a hidden frame of its own, as on RetroExpansion's sprung lids, and the lid copies it.
func _build_hinge() -> void:
	var bed := Node3D.new()
	bed.name = "LidBed"
	add_child(bed)
	bed.transform = Transform3D(_tilt(), LID_PIVOT * MM)
	_lid_driver = Node3D.new()
	_lid_driver.name = "LidDriver"
	bed.add_child(_lid_driver)
	_lid_driver.basis = Basis(Vector3.UP, PI)
	var hinge := VRSpringLatchedHinge.new()
	hinge.name = "LidHinge"
	hinge.target = _lid_driver
	hinge.min_deg = 0.0
	hinge.max_deg = LID_OPEN
	hinge.start_closed = true
	hinge.grip_engages = true
	hinge.collision_layer = 1 | (1 << 20)
	hinge.engage_radius = 0.042
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(95.0, 14.0, 36.0) * MM
	col.shape = box
	hinge.add_child(col)
	_lid.add_child(hinge)
	hinge.transform = _lid.transform.affine_inverse() * Transform3D(_tilt(), on_top(204.2, -11.0, -1.5) * MM)
	hinge.place_hint(Vector3(0.0, 0.02, 0.0))
	hinge.rotation_changed.connect(_on_lid_swung)
	_lid_hinge = hinge


## The six keys, each a cap on a lever that turns about one rod behind them.
func _build_deck() -> void:
	var top: Array = []
	var foot: Array = []
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		top.append(Vector2(6.2 * s.x, 5.25 * s.y))
		foot.append(Vector2(8.4 * s.x, 7.8 * s.y - 1.15))
	var mesh := _shaped_cap(top, foot, 12.0)
	for i in DECK.size():
		var key := str(DECK[i][0])
		var pivot := Node3D.new()
		pivot.name = "DeckKey%sPivot" % key
		add_child(pivot)
		pivot.position = Vector3(DECK_X + DECK_PITCH * float(i), DECK_ROD.x, DECK_ROD.y) * MM
		var cap := MeshInstance3D.new()
		cap.name = "DeckKey%s" % key
		cap.mesh = mesh
		cap.material_override = _mat(DECK[i][2], 0.45)
		pivot.add_child(cap)
		var at := Transform3D(_tilt(), on_top(DECK_X + DECK_PITCH * float(i), -74.6, 6.3) * MM)
		cap.transform = Transform3D(Basis.IDENTITY, pivot.position).affine_inverse() * at
		var legend := _label(str(DECK[i][1]), 3.7 * MM, YELLOW)
		legend.name = "Legend"
		cap.add_child(legend)
		legend.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 0.2, 0.0) * MM)
		_deck[key] = pivot
		if key == "StopEject":
			continue
		var button := VRButton.new()
		button.name = "DeckButton%s" % key
		button.state_tint = false
		_dress_deck_button(button, cap, at)
		add_child(button)
		button.set_outline_mesh(cap)
		button.button_pressed.connect(_on_deck_key.bind(key))
		_deck_buttons[key] = button


## A button over a deck key: it only listens, the key turns by itself (_dip).
func _dress_deck_button(button: VRButton, cap: MeshInstance3D, at: Transform3D) -> void:
	button.trigger_radius = KEY_REACH
	button.depress_depth = 0.0001
	button.depress_axis = Vector3.DOWN
	button.transform = at
	var col := button.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col == null:
		col = CollisionShape3D.new()
		col.name = "CollisionShape3D"
		button.add_child(col)
	var box := BoxShape3D.new()
	box.size = Vector3(15.6, 6.0, 12.0) * MM
	col.shape = box
	col.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, -2.8, 0.0) * MM)
	if button.get_node_or_null("ButtonMesh") == null:
		var mark := MeshInstance3D.new()
		mark.name = "ButtonMesh"
		var speck := BoxMesh.new()
		speck.size = Vector3.ONE * MM
		mark.mesh = speck
		mark.visible = false
		button.add_child(mark)


## A deck key's cap, for tests and probes.
func deck_key(key: String) -> Node3D:
	return _deck.get(key) as Node3D


func deck_button(key: String) -> VRButton:
	return _deck_buttons.get(key) as VRButton


## The key down on its lever and up again: all the way, or to where PLAY stays.
func _dip(key: String) -> void:
	var pivot := deck_key(key)
	if pivot == null or not is_inside_tree():
		return
	_stop_tween(key)
	var tw := create_tween()
	tw.tween_property(pivot, "rotation:x", deg_to_rad(DECK_PRESS), DECK_TIME)
	tw.tween_interval(DECK_TIME)
	tw.tween_property(pivot, "rotation:x", _deck_rest(key), DECK_TIME)
	_deck_tweens[key] = tw


func _deck_rest(key: String) -> float:
	return deg_to_rad(DECK_LATCH) if key == "Play" and _play_down else 0.0


func _stop_tween(key: String) -> void:
	var tw := _deck_tweens.get(key) as Tween
	if tw != null and tw.is_valid():
		tw.kill()


func _on_deck_key(key: String) -> void:
	if key == "Play" and _tape_ready():
		_play_down = true
	_dip(key)


func _tape_ready() -> bool:
	return is_instance_valid(_cassette) and not is_lid_open()


## PLAY goes down for a tape under a shut lid once the machine is on, and up with anything else gone.
func _settle_play() -> void:
	var down := _tape_ready() and (_play_down or _powered())
	if down == _play_down:
		return
	_play_down = down
	_dip("Play")


func is_play_down() -> bool:
	return _play_down


func is_lid_open() -> bool:
	return _lid_hinge != null and not _lid_hinge.is_latched_closed()


## STOP/EJECT: PLAY comes up and the lid springs open. It is shut by hand.
func open_lid() -> void:
	_dip("StopEject")
	if is_lid_open():
		return
	print("[%s] lid: opened by STOP/EJECT" % log_tag)
	_lid_hinge.open()
	_gate_bay()


## Without the hand: a restore, a test.
func shut_lid() -> void:
	if is_lid_open():
		_lid_hinge.set_state_remote(0.0, true)
	_gate_bay()


func _on_lid_swung(_deg: float) -> void:
	_lid.rotation.x = -_lid_driver.rotation.x
	_gate_bay()


## The bay takes a cassette, and gives one back, only while the lid is up.
func _gate_bay() -> void:
	var open := is_lid_open()
	if is_instance_valid(_slot) and _slot.enabled != open:
		_slot.enabled = open
	if is_instance_valid(_cassette) and "enabled" in _cassette and bool(_cassette.get("enabled")) != open:
		_cassette.set("enabled", open)
	_settle_play()


func _process(delta: float) -> void:
	super(delta)
	if _lid != null and _lid_driver != null:
		_lid.rotation.x = -_lid_driver.rotation.x
	if _play_down and _powered():
		for hub in _spindles:
			hub.rotate_object_local(Vector3.UP, -TAU * SPINDLE_RPS * delta)


# --- the back -----------------------------------------------------------------------

func _build_back(b: Dictionary) -> void:
	_pocket_din(b, _back_roles(), MONITOR * MM, -73.0 * MM, "240-6")
	_round_jack(b, DC, 4.6, 2.75, 1.05, 10.0)
	_round_jack(b, STEREO, 3.5, 1.8, 0.0, 10.0)
	ConnectorShapes.dsub_socket(_connector_sink(b, _rear_frame(JOYSTICK * MM), _back_roles()), "E", true, -6.0, false)
	var cavity := _st(b, CAVITY)
	for o: Array in BACK_OPENINGS:
		var wall := -85.0 + float(o[4])
		_box(cavity, Vector3(o[0], o[2], wall - 0.2) * MM, Vector3(o[1], o[3], wall - 0.1) * MM, ["+z"])
	_board_edge(b, FLOPPY, 25, 33.3, -19.41, BACK_OPENINGS[2])
	_board_edge(b, PRINTER, 17, 22.7, -136.13, BACK_OPENINGS[3])
	# The dark in the slats, just under the back's two slopes, and the loudspeaker behind the long ones.
	var lean := atan(8.26 / 39.09)
	_box_turned(cavity, Vector3(0.0, 53.0, 1.9 - back_y(53.0)) * MM, Vector3(532.0, 29.0, 0.2) * MM, Basis(Vector3.RIGHT, lean))
	_box_turned(cavity, Vector3(0.0, 8.6, 1.9 - 80.1) * MM, Vector3(532.0, 13.6, 0.2) * MM, Basis(Vector3.RIGHT, -atan(6.62 / 27.45)))
	_box_turned(_st(b, BAY), Vector3(SPEAKER.x, 52.6, 1.7 - back_y(52.6)) * MM, Vector3(40.0, 28.0, 0.2) * MM, Basis(Vector3.RIGHT, lean))
	_tube(cavity, Vector3(SPEAKER.x, SPEAKER.y, 1.6 - back_y(SPEAKER.y)) * MM, Vector3(0.0, sin(lean), -cos(lean)), 14.5 * MM, 0.15 * MM, 32)
	# The names molded over the sockets, on the lean of the back, and the edge of their panel.
	var face := Basis(Vector3.RIGHT, lean) * Basis(Vector3.UP, PI)
	for w: Array in [["MONITOR", 121.3, 48.5, 16.7], ["5V DC", 96.15, 43.5, 11.1], ["FLOPPY DISC", -15.85, 43.5, 24.3], ["PRINTER", -124.65, 43.5, 15.3],
			["USER PORTS", -213.4, 43.5, 23.8], ["(I/O)", -232.75, 43.5, 8.5]]:
		var at := Vector3(float(w[1]), float(w[2]) + FOOT + 1.4, 0.0)
		at.z = -back_y(at.y) - 0.15
		var l := _print("Name_%s" % str(w[0]).replace(" ", "").replace("/", ""), w[0], at * MM, Basis.IDENTITY, 2.4 / 0.72 * MM, MOLDED)
		_fit(l, w[3])
		l.basis = face * l.basis
	var line := _st(b, JOINT)
	_box_turned(line, Vector3(-54.25, 53.1, -back_y(53.1)) * MM, Vector3(389.5, 0.4, 0.2) * MM, Basis(Vector3.RIGHT, lean))
	for x: float in [-249.0, 140.5]:
		_box_turned(line, Vector3(x, 41.1, -back_y(41.1)) * MM, Vector3(0.4, 24.4, 0.2) * MM, Basis(Vector3.RIGHT, lean))


## The CPC's sockets are plastic: their shells are dark.
func _back_roles() -> Dictionary:
	return {"metal": SHELL_BLACK, "core": PORT_BLACK, "cavity": CAVITY, "insulator": PORT_BLACK}


## The back's distance behind the middle, `h` (mm) over the table, above the belt.
static func back_y(h: float) -> float:
	return 85.0 - 8.26 * (h - FOOT - 27.45) / 39.09


## A round jack: its body to `deep` behind the mouth, its bore, and a pin where it has one.
func _round_jack(b: Dictionary, at: Vector3, body: float, bore: float, pin: float, deep: float) -> void:
	var s := _connector_sink(b, _rear_frame(at * MM), _port_roles())
	ConnectorShapes.walls(s, "core", ConnectorShapes.circle(body, 16), -deep, 0.0)
	ConnectorShapes.band(s, "core" if pin > 0.0 else "metal", ConnectorShapes.circle(body, 16), ConnectorShapes.circle(bore, 16), 0.0)
	ConnectorShapes.walls(s, "cavity", ConnectorShapes.circle(bore, 16), -4.0, 0.0, true)
	ConnectorShapes.face(s, "cavity", ConnectorShapes.circle(bore, 16), -4.0)
	if pin > 0.0:
		ConnectorShapes.post(s, "metal", Vector2.ZERO, pin, -4.0, -0.6, 8)


## The main board in an opening of the back: its bare edge with the contacts, slotted at `key_x`.
func _board_edge(b: Dictionary, at: Vector3, ways: int, half: float, key_x: float, opening: Array) -> void:
	var bare := _st(b, LAMINATE)
	for part: Vector2 in [Vector2(at.x - half, key_x - 0.6), Vector2(key_x + 0.6, at.x + half)]:
		_box(bare, Vector3(part.x, at.y - 0.8, at.z) * MM, Vector3(part.y, at.y + 0.8, at.z + 10.6) * MM)
	_box(_st(b, BOARD_GREEN), Vector3(opening[0], at.y - 0.8, at.z + 10.6) * MM, Vector3(opening[1], at.y + 0.8, -85.0 + float(opening[4])) * MM)
	var gold := _st(b, GOLD)
	for i in ways:
		var x := at.x + (float(i) - float(ways - 1) * 0.5) * 2.54
		if absf(x - key_x) > 1.4:
			_box(gold, Vector3(x - 0.8, at.y - 0.86, at.z + 0.4) * MM, Vector3(x + 0.8, at.y + 0.86, at.z + 8.9) * MM)


# --- the right end ------------------------------------------------------------------

func _build_right_end(b: Dictionary) -> void:
	var line := _st(b, JOINT)
	var corners := [Vector2(-34.5, 16.2), Vector2(-36.2, 38.3), Vector2(36.3, 47.4), Vector2(40.5, 25.6)]
	for i in 3:
		var p: Vector2 = corners[i]
		var q: Vector2 = corners[i + 1]
		var a := Vector3(end_x(p.x, p.y), p.y, -p.x)
		var c := Vector3(end_x(q.x, q.y), q.y, -q.x)
		var way := (c - a).normalized()
		_box_turned(line, (a + c) * 0.5 * MM, Vector3(0.2, 0.4, a.distance_to(c)) * MM, Basis(way.cross(Vector3.RIGHT).cross(way).normalized(), way.cross(Vector3.RIGHT).normalized(), way))
	var cavity := _st(b, CAVITY)
	_box(cavity, Vector3(285.0, 25.7, -31.9) * MM, Vector3(285.1, 33.6, -17.5) * MM)
	_box(cavity, Vector3(280.0, 21.1, 2.0) * MM, Vector3(280.1, 28.6, 28.4) * MM)
	var slope := Vector3(0.0, 0.1113, -0.9938)
	var face := Basis(slope, Vector3.RIGHT.cross(slope), Vector3.RIGHT)
	for w: Array in [["VOLUME", -16.0, 31.9, 12.0, 2.0], ["POWER", 23.5, 39.2, 9.8, 2.0], ["OFF", 18.0, 35.35, 4.0, 1.5], ["ON", 29.6, 36.75, 2.9, 1.5]]:
		var at := Vector3(end_x(w[1], w[2]) + 0.15, w[2], -float(w[1]))
		var l := _print("Name_%s" % str(w[0]), w[0], at * MM, Basis.IDENTITY, float(w[4]) / 0.72 * MM, MOLDED)
		_fit(l, w[3])
		l.basis = face * l.basis


## VOLUME: a wheel lying in the case, its rim in the slot. Toward the back is louder.
func _build_volume() -> void:
	_volume = VRKnob.new()
	_volume.name = "VolumeKnob"
	_volume.rim_drag = true
	_volume.rim_travel = 0.045
	_volume.engage_radius = 0.02
	_volume.icon_size = 0.018
	_volume.value = 0.8
	_volume.haptics = true
	_volume.detents = 10
	var axis := WHEEL_AXIS.normalized()
	var out := (Vector3.RIGHT - axis * axis.x).normalized()
	_volume.transform = Transform3D(Basis(out, axis.cross(out), axis), WHEEL * MM)
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(6.0, 24.0, 7.0) * MM
	col.shape = box
	col.position = Vector3(11.5, 0.0, 0.0) * MM
	_volume.add_child(col)
	var pivot := Node3D.new()
	pivot.name = "KnobPivot"
	_volume.add_child(pivot)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tube(st, Vector3(0.0, 0.0, -2.2) * MM, Vector3.BACK, (WHEEL_R - 0.5) * MM, 4.4 * MM, 40)
	for i in 60:
		var turn := Basis(Vector3.BACK, TAU * float(i) / 60.0)
		_box_turned(st, turn * Vector3(WHEEL_R - 0.4, 0.0, 0.0) * MM, Vector3(0.8, 0.6, 4.4) * MM, turn)
	var wheel := MeshInstance3D.new()
	wheel.name = "VolumeWheel"
	wheel.mesh = st.commit()
	wheel.material_override = _mat(PORT_BLACK, 0.4)
	pivot.add_child(wheel)
	add_child(_volume)
	_volume.value_changed.connect(func(_v: float) -> void: _apply_volume())


## The loudspeaker's level is the machine's own (sets_own_volume), so nothing else sets it.
func _apply_volume() -> void:
	if _host != null and is_instance_valid(_host) and _host.has_method("set_audio_volume"):
		_host.call("set_audio_volume", _volume.value)


func sets_own_volume() -> bool:
	return true


func volume_knob() -> VRKnob:
	return _volume


## POWER's cap, at OFF (build_power_slider makes it the switch).
func _build_power() -> void:
	var holder := Node3D.new()
	holder.name = "PowerSwitchPivot"
	add_child(holder)
	_power_cap = MeshInstance3D.new()
	_power_cap.name = "PowerSwitch"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(-9.0, -3.7, -3.4) * MM, Vector3(0.0, 3.7, 3.4) * MM)
	for i in 4:
		var z := -2.4 + 1.6 * float(i)
		_box(st, Vector3(0.0, -3.4, z - 0.4) * MM, Vector3(1.2, 3.4, z + 0.4) * MM, ["-x"])
	_power_cap.mesh = st.commit()
	_power_cap.set_surface_override_material(0, _mat(PORT_BLACK, 0.4))
	holder.add_child(_power_cap)
	_power_cap.position = POWER_OFF_AT * MM


# --- the keyboard -------------------------------------------------------------------

## Every cap's foot is 1.6 nearer the front than its top.
func cap_mesh_of(row: Array) -> Mesh:
	if str(row[0]) == "Enter":
		return _shaped_cap(ENTER_TOP, ENTER_BASE, 12.0)
	var w := float(row[4])
	var top: Array = []
	var foot: Array = []
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		top.append(Vector2((w - 5.85) * 0.5 * s.x, 6.1 * s.y))
		foot.append(Vector2(w * 0.5 * s.x, float(row[5]) * 0.5 * s.y + 1.6))
	return _shaped_cap(top, foot, 12.0)


## A cap whose top and foot are outlines (mm, [x, z] about the top's middle).
static func _shaped_cap(top: Array, base: Array, height: float) -> ArrayMesh:
	return RetroSystemModelSonyHb75p._shaped_cap(top, base, height)


func _build_keyboard() -> void:
	super()
	for row: Array in rows:
		var cap := cap_of(int(row[2])) as MeshInstance3D
		cap.material_override = _mat(LOOKS[int(row[6])], 0.45)
	# ENTER's box stops short of the ] key, which stands in the L's corner.
	for key in _keys:
		if int(key.get_meta(key_meta)) == 13:
			var col := key.get_node("CollisionShape3D") as CollisionShape3D
			(col.shape as BoxShape3D).size.x = 30.0 * MM
			col.position.x = 2.4 * MM


## The legends are large: a letter fills half its key, a word and a pair of signs less.
func _build_legend(cap: Node3D, row: Array) -> void:
	var text := str(row[1])
	if text.is_empty():
		return
	var lines := text.split("\n")
	var h := 8.2 if text.length() == 1 else (5.3 if lines.size() == 2 and lines[0].length() == 1 else 3.7)
	var l := _label(text, h * MM, key_ink)
	l.name = "Legend"
	if h > 5.0:
		# Drawn heavier, as the first keyboard's are.
		l.outline_size = 2
		l.outline_modulate = key_ink
		l.line_spacing = -14.0
	cap.add_child(l)
	l.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 0.2, 0.0) * MM + legend_offset(row) * MM)


func legend_offset(row: Array) -> Vector3:
	return Vector3(2.9, 0.0, 0.0) if str(row[0]) == "Enter" else Vector3.ZERO


## -1 for a key the CPC has not got.
func translate_key(retrok: int) -> int:
	return int(CORE_KEYS.get(retrok, retrok if _caps.has(retrok) else -1))


func on_core_key(retrok: int, down: bool) -> void:
	super(int(SHOWN_AS.get(retrok, retrok)), down)


# --- hookups ----------------------------------------------------------------------

## POWER is the slider at the right end, EJECT the deck's STOP/EJECT; there is no reset.
func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	super(power_btn, reset_btn, eject_btn)
	build_power_slider(power_btn, _power_cap, POWER_WAY, POWER_THROW * MM)
	if eject_btn == null:
		return
	eject_btn.set_active(true)
	var cap := deck_key("StopEject").get_node("DeckKeyStopEject") as MeshInstance3D
	_dress_deck_button(eject_btn, cap, deck_key("StopEject").transform * cap.transform)
	eject_btn.set_button_mesh(cap)


func has_cartridge_eject() -> bool:
	return true


func eject_cartridge(_slot_zone: XRToolsSnapZone) -> RigidBody3D:
	open_lid()
	return null


func accepted_media_kinds() -> Array:
	return [MediaForm.KIND_TAPE]


func configure_cartridge_slot(slot: Node3D) -> void:
	slot.transform = Transform3D(_seat_basis(), CASSETTE_SEAT * MM)
	var visual := slot.get_node_or_null("SlotVisual") as MeshInstance3D
	if visual != null:
		visual.hide()
	_slot = slot as XRToolsSnapZone
	_gate_bay()


func cartridge_middle() -> Vector3:
	return CASSETTE_SEAT * MM


func get_cartridge_insert_direction() -> Vector3:
	return -(global_transform.basis * _tilt().y).normalized()


func on_media_inserted(cartridge: Node) -> void:
	_cassette = cartridge as Node3D
	_gate_bay()


func on_media_cleared() -> void:
	if is_instance_valid(_cassette) and "enabled" in _cassette:
		_cassette.set("enabled", true)
	_cassette = null
	_settle_play()


func get_lid_angle_deg() -> float:
	return rad_to_deg(-_lid.rotation.x) if _lid != null else -1.0


func set_lid_angle_deg(open_deg: float) -> void:
	if _lid_hinge == null:
		return
	var open := open_deg > LID_OPEN * 0.5
	_lid_hinge.set_state_remote(LID_OPEN if open else 0.0, not open)


func on_power_on() -> void:
	super()
	_apply_volume()
	_settle_play()


## The one joystick port, in the back: wide side up, a plug going in along +Z.
func configure_controller_ports(port_zones: Array) -> void:
	for i in mini(port_zones.size(), port_anchors.size()):
		var zone := port_zones[i] as Node3D
		if zone != null:
			zone.transform = Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.BACK, PI), port_anchors[i])
	hide_port_placeholders(port_zones)


## MONITOR carries no sound.
func av_port_channels() -> Array:
	return [RcaPort.Channel.VIDEO]


func has_unit_socket(socket_id: String) -> bool:
	return socket_id == EDGE_SOCKET


## The disc interface on the FLOPPY DISC edge, by the middle of its foot.
func configure_unit_socket(socket_id: String, socket: Node3D) -> void:
	var zone := socket as XRToolsSnapZone
	if zone == null or socket_id != EDGE_SOCKET:
		super(socket_id, socket)
		return
	var foot := FLOPPY - DDI_PLUG + Vector3((DDI_LO.x + DDI_HI.x) * 0.5, DDI_LO.y, (DDI_LO.z + DDI_HI.z) * 0.5)
	var xf := Transform3D(Basis.IDENTITY, foot * MM)
	var host := zone.get_parent() as Node3D
	if host != null and is_inside_tree() and host.is_inside_tree():
		xf = host.global_transform.affine_inverse() * global_transform * xf
	zone.transform = xf
	zone.grab_distance = 0.08
	for part: String in ["ConnectorPlate", "ConnectorPins"]:
		var n := zone.get_node_or_null(part) as Node3D
		if n != null:
			n.visible = false


# --- the sound ----------------------------------------------------------------------

## The machine's own loudspeaker plays both channels, whatever the picture's lead reaches.
func audio_gate() -> Dictionary:
	return {"gated": true, "left": true, "right": true}


func audio_speaker_positions() -> PackedVector3Array:
	return PackedVector3Array([SPEAKER * MM, SPEAKER * MM])


# --- placement ----------------------------------------------------------------------

## Under the keys in three steps, round the bay and the deck keys, and over the back: nothing lies
## over a key, the lid or a cassette under it.
func body_boxes() -> Array[AABB]:
	var out: Array[AABB] = [AABB(Vector3(-HALF, 0.0, -85.0), Vector3(HALF + 280.0, 33.0, HD_MM + 85.0))]
	for r: Array in [[-HALF, 144.0, 45.0, HD_MM, 47.0], [-HALF, 144.0, 8.0, 45.0, 52.0], [-HALF, 144.0, -30.0, 8.0, 57.0],
			[-HALF, 144.0, -66.0, -30.0, 62.0], [-HALF, HALF, -85.0, -66.0, 66.0], [144.0, HALF, -66.0, -47.0, 63.0],
			[144.0, 265.0, 30.0, 60.0, 50.0], [265.0, 276.0, -47.0, HD_MM, 48.0]]:
		out.append(AABB(Vector3(r[0], 33.0, r[2]), Vector3(float(r[1]) - float(r[0]), float(r[4]) - 33.0, float(r[3]) - float(r[2]))))
	return out
