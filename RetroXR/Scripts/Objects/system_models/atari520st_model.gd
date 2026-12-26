## RetroSystemModelAtari520ST -- a primitive Atari 520ST (1985, the plain US unit: no drive in it,
## no television jack), at the sizes of RetroXR-models' atari/520st/console. Built in code; nothing
## is loaded. What it shares with the 800XL is RetroSystemModelAtariWedge.
##
##   the case     470 x 238 x 60: the ribbed rear block, the band with the ten slanted function
##                keys, the keyboard deck rising 10.6 degrees, on a base set in 5.5;
##   the keys     94, pressed 3.5 (the function keys 2.5, straight down), typing hatari's codes
##                (translate_key);
##   the right    ports 0 and 1 in a notch of the skirt: 0, nearer the front, takes the mouse
##                (AtariStMouse) or a joystick, 1 a joystick;
##   the back     from behind's left: RESET (a button, the game's RESET), POWER, the 7-pin inlet,
##                Midi Out and In, Monitor (the 13-pin DIN: the SM124's and the SC1224's cable, and
##                the RGB SCART lead), Printer, Modem, Floppy Disk (the 14-pin DIN: the SF354's
##                cable, "atari_st_floppy"), Hard Disk. MIDI, Printer, Modem and Hard Disk are
##                drawn, not wired;
##   the left     the cartridge port, drawn only: hatari's core takes no cartridge;
##   the lamp     in the deck's front left corner.
##
## Which port is which to hatari (joypad_libretro_port): libretro port 0 is the ST's port 1, the
## joystick port, and port 1 its port 0; the mouse is libretro port 0's (mouse_libretro_port).
##
## The computer takes no medium itself: a disk goes in the SF354. The monitor on its cable decides
## the picture hatari draws (RetroSystem.atari_st_monitor): the SM124's is mono, any other color.
##
## The row yields to a mod's own 520ST.
class_name RetroSystemModelAtari520ST
extends RetroSystemModelAtariWedge

const HD_MM := 119.0
## The case's underside over the table (the feet).
const FT := 1.4
const HALF := 235.0
const BASE_HALF := 229.5
## Where the right end's ports' flanges stand: the solid stops here, the skirt goes on.
const PORT_X := 219.3
const TILT := 10.6
const DECK_Y := 26.4 + FT
const DECK_TAN := 0.187
const FLOPPY_CONNECTOR := "atari_st_floppy"
const MONITOR_CONNECTOR := "atari_st_monitor_plug"

const CASE := Color8(184, 182, 171)
const KEY := Color8(219, 213, 194)
const FUNCTION_KEY := Color8(180, 175, 161)
const KEY_PLATE := Color8(26, 25, 24)
const KEY_INK := Color8(82, 76, 70)
const BADGE := Color8(196, 197, 198)
const RIB_SHADE := Color8(140, 138, 128)

## The three bodies and the base under them, as side profiles (f, y): params `block`, `band`,
## `deck`, `base`.
const BLOCK := [Vector2(158.0, 13.6), Vector2(158.0, 60.0), Vector2(238.0, 60.0), Vector2(238.0, 13.6)]
const BAND := [Vector2(155.4, 11.4), Vector2(118.0, 32.4), Vector2(118.0, 53.9), Vector2(155.4, 59.5)]
const DECK := [Vector2(0.0, 12.0), Vector2(0.0, 26.9), Vector2(0.9, 27.9), Vector2(116.0, 49.5), Vector2(116.0, 34.4)]
const BASE := [Vector2(29.0, 1.4), Vector2(20.5, 6.6), Vector2(4.5, 13.45), Vector2(116.0, 34.4), Vector2(118.0, 32.4),
	Vector2(158.0, 40.0), Vector2(237.2, 40.0), Vector2(237.2, 1.4)]

const RESET_AT := Vector3(188.2, 15.15, -118.8)
const SWITCH := Vector3(171.6, 19.6, -113.1)
const POWER := Vector3(151.9, 20.4, -114.9)
const MIDI_OUT := Vector3(130.4, 20.7, -114.9)
const MIDI_IN := Vector3(109.0, 20.7, -114.9)
const MONITOR := Vector3(21.4, 20.0, -114.9)
const FLOPPY := Vector3(-120.3, 22.4, -114.9)
const PRINTER := Vector3(-20.9, 16.4, -118.47)
const MODEM := Vector3(-77.9, 16.4, -118.3)
const HARD_DISK := Vector3(-159.0, 16.9, -118.47)
const PORT_0 := Vector3(225.2, 17.5, -61.6)
const PORT_1 := Vector3(225.2, 17.5, -96.1)
const CARTRIDGE := Vector3(-213.0, 15.5, -78.2)
## The round sockets' openings' floor, and the D-subs' plates'.
const DIN_FLOOR := -113.6
const DSUB_FLOOR := -112.3

## The function keys: their pitch, their lean (across for a depth) and the band's fall.
const FKEY_DEPTH := 19.3
const FKEY_SHEAR := 0.955
const BAND_TAN := 0.14973

## [node name, legend, RETROK code, the middle of its top (mm), width, depth (mm), look].
const ROWS: Array = [
	["F1", "F1", 282, Vector3(-193.25, 55.4, -9), 28.13, 19.3, 1],
	["F2", "F2", 283, Vector3(-163.92, 55.4, -9), 28.13, 19.3, 1],
	["F3", "F3", 284, Vector3(-134.59, 55.4, -9), 28.13, 19.3, 1],
	["F4", "F4", 285, Vector3(-105.26, 55.4, -9), 28.13, 19.3, 1],
	["F5", "F5", 286, Vector3(-75.93, 55.4, -9), 28.13, 19.3, 1],
	["F6", "F6", 287, Vector3(-46.6, 55.4, -9), 28.13, 19.3, 1],
	["F7", "F7", 288, Vector3(-17.27, 55.4, -9), 28.13, 19.3, 1],
	["F8", "F8", 289, Vector3(12.06, 55.4, -9), 28.13, 19.3, 1],
	["F9", "F9", 290, Vector3(41.39, 55.4, -9), 28.13, 19.3, 1],
	["F10", "F10", 291, Vector3(70.72, 55.4, -9), 28.13, 19.3, 1],
	["Esc", "Esc", 27, Vector3(-210.88, 52.96, 21.93), 18, 18, 0],
	["1", "!\n1", 49, Vector3(-191.82, 52.96, 21.93), 18, 18, 0],
	["2", "@\n2", 50, Vector3(-172.78, 52.96, 21.93), 18, 18, 0],
	["3", "#\n3", 51, Vector3(-153.72, 52.96, 21.93), 18, 18, 0],
	["4", "$\n4", 52, Vector3(-134.67, 52.96, 21.93), 18, 18, 0],
	["5", "%\n5", 53, Vector3(-115.62, 52.96, 21.93), 18, 18, 0],
	["6", "^\n6", 54, Vector3(-96.57, 52.96, 21.93), 18, 18, 0],
	["7", "&\n7", 55, Vector3(-77.53, 52.96, 21.93), 18, 18, 0],
	["8", "*\n8", 56, Vector3(-58.48, 52.96, 21.93), 18, 18, 0],
	["9", "(\n9", 57, Vector3(-39.42, 52.96, 21.93), 18, 18, 0],
	["0", ")\n0", 48, Vector3(-20.38, 52.96, 21.93), 18, 18, 0],
	["Minus", "_\n-", 45, Vector3(-1.32, 52.96, 21.93), 18, 18, 0],
	["Equals", "+\n=", 61, Vector3(17.73, 52.96, 21.93), 18, 18, 0],
	["Grave", "~\n`", 96, Vector3(36.77, 52.96, 21.93), 18, 18, 0],
	["Backspace", "Backspace", 8, Vector3(60.59, 52.96, 21.93), 27.53, 18, 0],
	["Tab", "Tab", 9, Vector3(-206.11, 45.92, 39.99), 27.53, 18, 0],
	["Q", "Q", 113, Vector3(-182.3, 45.92, 39.99), 18, 18, 0],
	["W", "W", 119, Vector3(-163.25, 45.92, 39.99), 18, 18, 0],
	["E", "E", 101, Vector3(-144.2, 45.92, 39.99), 18, 18, 0],
	["R", "R", 114, Vector3(-125.15, 45.92, 39.99), 18, 18, 0],
	["T", "T", 116, Vector3(-106.1, 45.92, 39.99), 18, 18, 0],
	["Y", "Y", 121, Vector3(-87.05, 45.92, 39.99), 18, 18, 0],
	["U", "U", 117, Vector3(-68, 45.92, 39.99), 18, 18, 0],
	["I", "I", 105, Vector3(-48.95, 45.92, 39.99), 18, 18, 0],
	["O", "O", 111, Vector3(-29.9, 45.92, 39.99), 18, 18, 0],
	["P", "P", 112, Vector3(-10.85, 45.92, 39.99), 18, 18, 0],
	["LeftBracket", "{\n[", 91, Vector3(8.2, 45.92, 39.99), 18, 18, 0],
	["RightBracket", "}\n]", 93, Vector3(27.25, 45.92, 39.99), 18, 18, 0],
	["Return", "Return", 13, Vector3(39.16, 43.78, 49.28), 32.29, 37.05, 0],
	["Delete", "Delete", 127, Vector3(65.35, 45.92, 39.99), 18, 18, 0],
	["Control", "Control", 306, Vector3(-203.73, 41.63, 58.57), 32.29, 18, 0],
	["A", "A", 97, Vector3(-177.54, 41.63, 58.57), 18, 18, 0],
	["S", "S", 115, Vector3(-158.49, 41.63, 58.57), 18, 18, 0],
	["D", "D", 100, Vector3(-139.44, 41.63, 58.57), 18, 18, 0],
	["F", "F", 102, Vector3(-120.39, 41.63, 58.57), 18, 18, 0],
	["G", "G", 103, Vector3(-101.34, 41.63, 58.57), 18, 18, 0],
	["H", "H", 104, Vector3(-82.29, 41.63, 58.57), 18, 18, 0],
	["J", "J", 106, Vector3(-63.24, 41.63, 58.57), 18, 18, 0],
	["K", "K", 107, Vector3(-44.19, 41.63, 58.57), 18, 18, 0],
	["L", "L", 108, Vector3(-25.14, 41.63, 58.57), 18, 18, 0],
	["Semicolon", ":\n;", 59, Vector3(-6.09, 41.63, 58.57), 18, 18, 0],
	["Apostrophe", "\"\n'", 39, Vector3(12.96, 41.63, 58.57), 18, 18, 0],
	["Backslash", "|\n\\", 92, Vector3(65.35, 41.63, 58.57), 18, 18, 0],
	["LShift", "Shift", 304, Vector3(-198.97, 38.32, 77.33), 41.81, 18, 0],
	["Z", "Z", 122, Vector3(-168.01, 38.32, 77.33), 18, 18, 0],
	["X", "X", 120, Vector3(-148.96, 38.32, 77.33), 18, 18, 0],
	["C", "C", 99, Vector3(-129.91, 38.32, 77.33), 18, 18, 0],
	["V", "V", 118, Vector3(-110.86, 38.32, 77.33), 18, 18, 0],
	["B", "B", 98, Vector3(-91.81, 38.32, 77.33), 18, 18, 0],
	["N", "N", 110, Vector3(-72.76, 38.32, 77.33), 18, 18, 0],
	["M", "M", 109, Vector3(-53.71, 38.32, 77.33), 18, 18, 0],
	["Comma", "<\n,", 44, Vector3(-34.66, 38.32, 77.33), 18, 18, 0],
	["Period", ">\n.", 46, Vector3(-15.61, 38.32, 77.33), 18, 18, 0],
	["Slash", "?\n/", 47, Vector3(3.44, 38.32, 77.33), 18, 18, 0],
	["RShift", "Shift", 303, Vector3(27.25, 38.32, 77.33), 27.53, 18, 0],
	["Alternate", "Alternate", 308, Vector3(-182.3, 38.75, 96.79), 27.53, 18, 0],
	["Space", "", 32, Vector3(-82.29, 40.52, 97.12), 170.4, 18, 0],
	["CapsLock", "CapsLock", 301, Vector3(17.73, 38.75, 96.79), 27.53, 18, 0],
	["Help", "Help", 315, Vector3(95.45, 52.96, 21.93), 27.53, 18, 0],
	["Undo", "Undo", 322, Vector3(124.02, 52.96, 21.93), 27.53, 18, 0],
	["Insert", "Insert", 277, Vector3(90.69, 45.92, 39.99), 18, 18, 0],
	["Up", "↑", 273, Vector3(109.74, 45.92, 39.99), 18, 18, 0],
	["ClrHome", "Clr\nHome", 278, Vector3(128.79, 45.92, 39.99), 18, 18, 0],
	["Left", "←", 276, Vector3(90.69, 41.63, 58.57), 18, 18, 0],
	["Down", "↓", 274, Vector3(109.74, 41.63, 58.57), 18, 18, 0],
	["Right", "→", 275, Vector3(128.79, 41.63, 58.57), 18, 18, 0],
	["KPLeftParen", "(", 40, Vector3(154.31, 52.96, 21.93), 18, 18, 0],
	["KPRightParen", ")", 41, Vector3(173.36, 52.96, 21.93), 18, 18, 0],
	["KPSlash", "/", 267, Vector3(192.41, 52.96, 21.93), 18, 18, 0],
	["KPAsterisk", "*", 268, Vector3(211.46, 52.96, 21.93), 18, 18, 0],
	["KP7", "7", 263, Vector3(154.31, 45.92, 39.99), 18, 18, 0],
	["KP8", "8", 264, Vector3(173.36, 45.92, 39.99), 18, 18, 0],
	["KP9", "9", 265, Vector3(192.41, 45.92, 39.99), 18, 18, 0],
	["KPMinus", "−", 269, Vector3(211.46, 45.92, 39.99), 18, 18, 0],
	["KP4", "4", 260, Vector3(154.31, 41.63, 58.57), 18, 18, 0],
	["KP5", "5", 261, Vector3(173.36, 41.63, 58.57), 18, 18, 0],
	["KP6", "6", 262, Vector3(192.41, 41.63, 58.57), 18, 18, 0],
	["KPPlus", "+", 270, Vector3(211.46, 41.63, 58.57), 18, 18, 0],
	["KP1", "1", 257, Vector3(154.31, 38.32, 77.33), 18, 18, 0],
	["KP2", "2", 258, Vector3(173.36, 38.32, 77.33), 18, 18, 0],
	["KP3", "3", 259, Vector3(192.41, 38.32, 77.33), 18, 18, 0],
	["KPEnter", "Enter", 271, Vector3(211.46, 38.54, 87.06), 18, 37.05, 0],
	["KP0", "0", 256, Vector3(163.84, 38.75, 96.79), 37.05, 18, 0],
	["KPPeriod", ".", 266, Vector3(192.41, 38.75, 96.79), 18, 18, 0],
]

var _reset_cap: MeshInstance3D = null


func _init() -> void:
	super()
	hw = HALF * MM
	hd = HD_MM * MM
	band_top = 60.0 * MM
	case_color = CASE
	port_anchors = [PORT_0 * MM, PORT_1 * MM]
	power_anchor = POWER * MM
	av_anchor = MONITOR * MM
	av_port_scene = "res://Scenes/Objects/cables/atari_st_monitor_port.tscn"
	lead_at = {FLOPPY_CONNECTOR: "FloppyAnchor"}
	press_dir = Vector3(0.0, -cos(deg_to_rad(TILT)), -sin(deg_to_rad(TILT)))
	rows = ROWS
	key_meta = &"atari520st_key"
	log_tag = "Atari520ST"
	key_color = KEY
	key_ink = KEY_INK
	special_color = FUNCTION_KEY
	special_ink = Color8(236, 232, 220)
	special_travel = 2.5
	cap_top_in = Vector2(3.4, 4.7)
	cap_h = 11.0
	rocker_throw = 6.0
	led_at = Vector3(-216.5, deck_y(12.45), HD_MM - 12.45) * MM
	led_lit = 1.6
	cuts = [
		# The port panel, let in under the block's overhang, and the openings in it.
		[-230.0, 230.0, 236.1, 300.0, 1.0, 44.7],
		_back_cut(Vector3(188.2, 15.15, 0.0), 7.0, 7.3, -112.0),
		_back_cut(SWITCH, 11.0, 20.2, -109.0),
		_back_cut(POWER, 16.6, 16.6, DIN_FLOOR),
		_back_cut(MIDI_OUT, 16.6, 16.6, DIN_FLOOR),
		_back_cut(MIDI_IN, 16.6, 16.6, DIN_FLOOR),
		_back_cut(MONITOR, 16.6, 16.6, DIN_FLOOR),
		_back_cut(FLOPPY, 16.6, 16.6, DIN_FLOOR),
		_back_cut(PRINTER, 54.0, 14.9, DSUB_FLOOR),
		_back_cut(MODEM, 54.0, 14.9, DSUB_FLOOR),
		_back_cut(HARD_DISK, 46.0, 15.1, DSUB_FLOOR),
		# The mouse and joystick ports' notch in the right skirt, and the two windows behind it.
		[226.8, 240.0, 169.5, 228.5, 1.0, 24.9],
		[PORT_X, 227.0, 170.4, 191.3, 10.9, 22.8],
		[PORT_X, 227.0, 205.3, 226.8, 10.9, 22.8],
		# The cartridge port's bay in the left.
		[-240.0, -206.0, 168.6, 226.5, 5.3, 24.2],
	]


static func _back_cut(at: Vector3, w: float, h: float, floor_z: float) -> Array:
	return [at.x - w * 0.5, at.x + w * 0.5, HD_MM - floor_z, 300.0, at.y - h * 0.5, at.y + h * 0.5]


## The deck's height (mm) `f` behind the front.
static func deck_y(f: float) -> float:
	return DECK_Y + DECK_TAN * f


func top_at(z: float) -> float:
	var f := HD_MM - z / MM
	if f <= 116.0:
		return deck_y(f) * MM
	return (band_y(f) if f <= 155.4 else 60.0) * MM


# --- the case -------------------------------------------------------------------

func _build_case() -> void:
	var b := {}
	var shell := _st(b, case_color)
	# The block's ends hang as skirts over the base, whose own ends are 5.5 in.
	_solid(shell, PackedVector2Array(BLOCK), -HALF, HALF)
	_solid(shell, PackedVector2Array(BAND), -HALF, HALF)
	_solid(shell, PackedVector2Array(DECK), -HALF, HALF)
	_solid(shell, PackedVector2Array(BASE), -BASE_HALF, BASE_HALF)
	var pads := _st(b, PORT_BLACK)
	for at: Vector2 in [Vector2(-211.0, 40.0), Vector2(211.0, 40.0), Vector2(210.6, 221.6), Vector2(-195.0, 221.3)]:
		_tube(pads, Vector3(at.x, 1.5, HD_MM - at.y) * MM, Vector3.DOWN, 6.5 * MM, 1.5 * MM, 12)
	_commit(b, "Case")


func _build_details() -> void:
	var b := {}
	_build_ribs(_st(b, RIB_SHADE), _st(b, CAVITY))
	_build_wells(_st(b, KEY_PLATE))
	_build_back(b)
	_build_de9s(b)
	_build_cartridge_port(b)
	# The badge: a slanted plate in the band's top.
	var metal := _st(b, BADGE)
	var band := func(x: float, f: float, over: float) -> Vector3: return Vector3(x, band_y(f) + over, HD_MM - f) * MM
	_quad(metal, band.call(131.5, 147.5, 0.2), band.call(223.2, 147.9, 0.2), band.call(212.3, 137.8, 0.2), band.call(121.1, 137.4, 0.2), Vector3.UP)
	var lie := Basis(Vector3.RIGHT, atan(BAND_TAN)) * Basis(Vector3.RIGHT, -PI * 0.5)
	_print("Badge", "ATARI 520ST", band.call(172.0, 142.6, 0.4), lie, 0.0062, Color8(38, 52, 92))
	_commit(b, "Details", {PORT_METAL.to_html(): 0.35})
	var lens := BoxMesh.new()
	lens.size = Vector3(10.0, 0.6, 1.3) * MM
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(TILT))
	var up := tilt * Vector3.UP
	_build_lamp(lens, Transform3D(tilt, led_at), up)
	_build_rocker(Vector3(SWITCH.x, SWITCH.y, -115.6), Vector2(10.0, 19.2))
	_reset_cap = MeshInstance3D.new()
	_reset_cap.name = "ResetButton"
	var cap := BoxMesh.new()
	cap.size = Vector3(5.2, 5.2, 7.0) * MM
	_reset_cap.mesh = cap
	_reset_cap.set_surface_override_material(0, _mat(PORT_BLACK, 0.45))
	add_child(_reset_cap)
	_reset_cap.position = (RESET_AT + Vector3(0.0, 0.0, 3.5)) * MM
	_build_port_names()
	_build_markers({"PowerAnchor": POWER, "MidiOutAnchor": MIDI_OUT, "MidiInAnchor": MIDI_IN, "MonitorAnchor": MONITOR,
		"FloppyAnchor": FLOPPY, "PrinterAnchor": PRINTER, "ModemAnchor": MODEM, "HardDiskAnchor": HARD_DISK,
		"ControlPort0Anchor": PORT_0, "ControlPort1Anchor": PORT_1, "CartridgeAnchor": CARTRIDGE, "ResetButtonPivot": RESET_AT})


static func band_y(f: float) -> float:
	return 53.9 + (f - 118.0) * BAND_TAN


## 53 ribs at 45 degrees across the block's top and on down its back: each a shaded groove, its
## slots dark. On the top they lean, down the back they stand.
func _build_ribs(shade: SurfaceTool, dark: SurfaceTool) -> void:
	for i in 53:
		var x := -220.8 + 7.05 * float(i)
		var at := func(f: float, over: float) -> Vector3: return Vector3(x + (238.0 - f) * -0.99 + 68.0, 60.0 + over, HD_MM - f) * MM
		var strip := func(st: SurfaceTool, f0: float, f1: float, w: float, over: float) -> void:
			var a: Vector3 = at.call(f0, over)
			var c: Vector3 = at.call(f1, over)
			var half := Vector3(w * 0.5, 0.0, 0.0) * MM
			_quad(st, a - half, a + half, c + half, c - half, Vector3.UP)
		strip.call(shade, 170.0, 238.0, 3.4, 0.04)
		strip.call(dark, 175.0, 201.2, 1.3, 0.08)
		strip.call(dark, 204.0, 223.5, 1.3, 0.08)
		var xb := x + 68.0
		_box(shade, Vector3(xb - 1.7, 49.9, -HD_MM - 0.05) * MM, Vector3(xb + 1.7, 60.0, -HD_MM + 0.1) * MM, ["+z"])


## The dark plate that shows round each key.
func _build_wells(plate: SurfaceTool) -> void:
	var tilt := Basis(Vector3.RIGHT, atan(DECK_TAN))
	for row: Array in rows:
		if is_special(row):
			continue
		var at: Vector3 = row[3]
		# The caps' tops stand 1.4 back over their bases.
		var f := HD_MM - at.z - 1.4
		var base := Vector2(row[4], row[5]) + Vector2(1.6, 1.6)
		_plate(plate, Vector3(at.x, deck_y(f) + 0.1, HD_MM - f), Vector3(base.x, 0.3, base.y), tilt)
	# Under the function keys: the band's channel between them.
	_quad(plate, Vector3(-217.5, 53.95, 0.99) * MM, Vector3(77.2, 53.95, 0.99) * MM, Vector3(95.6, 56.84, -18.3) * MM, Vector3(-199.0, 56.84, -18.3) * MM, Vector3.UP)


## The back's sockets, each mouth on its anchor; Hard Disk's DB-19 is drawn as its shell, its
## holes and its plate.
func _build_back(b: Dictionary) -> void:
	for row: Array in [[POWER, "270-7"], [MIDI_OUT, "180"], [MIDI_IN, "180"], [MONITOR, "13"], [FLOPPY, "14"]]:
		_back_din(b, row[0], DIN_FLOOR, row[1])
	for row: Array in [[PRINTER, false], [MODEM, true]]:
		var at: Vector3 = row[0]
		ConnectorShapes.dsub_socket(_connector_sink(b, _rear_frame(at * MM), _port_roles()), "B", row[1], at.z - DSUB_FLOOR + 0.8, true)
	var s := _connector_sink(b, _rear_frame(HARD_DISK * MM), _port_roles())
	var depth := HARD_DISK.z - DSUB_FLOOR
	var outer := ConnectorShapes.d_outline(30.0, 7.9, 2.54)
	var plate := ConnectorShapes.rrect(45.4, 12.5, 1.0, 2)
	ConnectorShapes.walls(s, "metal", outer, depth, 0.0)
	ConnectorShapes.face(s, "core", outer, 0.0)
	ConnectorShapes.face(s, "metal", plate, depth + 0.8)
	for i in 19:
		var upper := i < 10
		var x := (float(i) - 4.5 if upper else float(i - 10) - 4.0) * 2.77
		ConnectorShapes.dot(s, "cavity", Vector2(x, 1.42 if upper else -1.42), 0.6, 0.05, 6)


## The cartridge port's black connector in its bay, its contacts in two rows.
func _build_cartridge_port(b: Dictionary) -> void:
	var black := _st(b, PORT_BLACK)
	var pin := _st(b, PORT_METAL)
	_box(black, Vector3(CARTRIDGE.x, 11.1, HD_MM - 220.2) * MM, Vector3(-205.5, 19.9, HD_MM - 174.2) * MM, ["+x"])
	for i in 20:
		var z := HD_MM - 197.2 + (float(i) - 9.5) * 2.0
		for y: float in [14.1, 16.9]:
			_box(pin, Vector3(CARTRIDGE.x - 0.1, y - 0.6, z - 0.5) * MM, Vector3(CARTRIDGE.x, y + 0.6, z + 0.5) * MM, ["+x"])


## The names under the sockets, molded in the case's plastic.
func _build_port_names() -> void:
	var back := Basis(Vector3.UP, PI)
	var ink := Color8(120, 118, 110)
	for word: Array in [["Reset", 188.2], ["Power", 151.9], ["Midi Out", 130.4], ["Midi In", 109.0], ["Monitor", 21.4], ["Printer", -20.9],
			["Modem", -77.9], ["Floppy Disk", -120.3], ["Hard Disk", -159.0]]:
		_print("Name_%s" % str(word[0]).replace(" ", ""), str(word[0]), Vector3(float(word[1]), 5.15, -117.3) * MM, back, 0.0034, ink)
	var side := Basis(Vector3.UP, PI * 0.5)
	for i in 2:
		_print("Name_Port%d" % i, str(i), Vector3(235.1, 29.0, port_anchors[i].z / MM) * MM, side, 0.0042, ink)


# --- the keyboard -------------------------------------------------------------------

func cap_frame(row: Array) -> Basis:
	return Basis(Vector3.RIGHT, atan(BAND_TAN)) if is_special(row) else Basis(Vector3.RIGHT, deg_to_rad(TILT))


## The function keys go straight down.
func special_press() -> Vector3:
	return Vector3.DOWN * special_travel * MM


func cap_mesh_of(row: Array) -> Mesh:
	if is_special(row):
		return _slanted_cap(float(row[4]), float(row[5]))
	if str(row[0]) == "Return":
		return AmigaKeycaps.cap_mesh(1.75, 2.0, 1.0)
	return super(row)


## A function key: a flat parallelogram, its back edge to the right of its front.
static func _slanted_cap(w: float, d: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lean := d * 0.5 * FKEY_SHEAR
	var t: Array[Vector3] = []
	var f: Array[Vector3] = []
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var at := Vector3(w * 0.5 * s.x - lean * s.y, 0.0, d * 0.5 * s.y)
		t.append((at + Vector3(0.0, 0.5, 0.0)) * MM)
		f.append((at - Vector3(0.0, 4.0, 0.0)) * MM)
	_block_faces(st, t, f)
	return st.commit()


## RETURN's is on its upper row, KEYPAD ENTER's and the rest's on their middles.
func legend_offset(row: Array) -> Vector3:
	if is_special(row):
		return Vector3(0.0, 0.5, 0.0)
	return AmigaKeycaps.return_legend_at(1.75, 2.0, 1.0) / MM + Vector3(-3.0, 0.0, 19.05) if str(row[0]) == "Return" else Vector3.ZERO


## hatari's keymap has no minus on its row (the code is read as the keypad's /): the underscore's
## is the ST's - key. The rest are the keys' own.
func translate_key(retrok: int) -> int:
	return 95 if retrok == 45 else retrok


## A PC keyboard has no HELP, UNDO or keypad parentheses: F11, F12, Page Up and Page Down are
## them at hatari, and move their caps.
const PC_KEYS := {292: 315, 294: 315, 293: 322, 279: 322, 280: 40, 281: 41, 305: 306, 307: 308}


func on_core_key(retrok: int, down: bool) -> void:
	super(int(PC_KEYS.get(retrok, retrok)), down)


# --- hookups ----------------------------------------------------------------------

func accepted_media_kinds() -> Array:
	return ["none"]


func configure_cartridge_slot(slot: Node3D) -> void:
	var visual := slot.get_node_or_null("SlotVisual") as MeshInstance3D
	if visual != null:
		visual.hide()


func configure_reset(reset_btn: VRButton) -> void:
	reset_btn.set_active(true)
	reset_btn.depress_depth = 0.002
	reset_btn.set_latched_pressed(false)
	reset_btn.position = _reset_cap.position
	reset_btn.set_button_mesh(_reset_cap)
	reset_btn.depress_axis = Vector3.BACK


func joypad_libretro_port(socket: int) -> int:
	return 1 - socket if socket in [0, 1] else socket


## hatari reads its one mouse on libretro port 0, whatever socket the mouse is in.
func mouse_libretro_port(_socket: int) -> int:
	return 0


## And the mouse is no port device there: port 0's stays the joystick's in port 1.
func mouse_claims_port() -> bool:
	return false


func body_boxes() -> Array[AABB]:
	var split := HD_MM - 118.0
	var block := HD_MM - 158.0
	# The function keys stand in the band between the deck and the block, their tops under the block's: a box as
	# tall as the block over them left the pointer on the computer from anywhere but straight above.
	return [AABB(Vector3(-HALF, 0.0, split), Vector3(HALF * 2.0, 27.0, HD_MM - split)),
		AABB(Vector3(-HALF, 0.0, -HD_MM), Vector3(HALF * 2.0, 60.0, block + HD_MM)),
		AABB(Vector3(-HALF, 0.0, block), Vector3(HALF * 2.0, BAND[2].y, split - block))]
