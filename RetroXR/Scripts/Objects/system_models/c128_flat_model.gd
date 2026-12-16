## RetroSystemModelC128Flat -- a primitive Commodore 128, the flat one, at the sizes of
## RetroXR-models' commodore/c128/console (MEASUREMENTS.md, exports/keymap.json; the GLB
## frame: Y up from the table, +Z the front, the middle of the plan at x 0).
##
## The C64's wedge (RetroSystemModelC64Wedge) supplies how a Commodore with its keyboard
## in its case behaves: a VRButton on every cap sending its RETROK code to the machine, a
## latching key held down until pressed again, the caps moving on any key that reaches the
## core, the ON rocker, the expansion port and its cartridge's seat (the 64's cartridges),
## the Datasette's and the drives' cords, the two CONTROL PORTs, the A/V DIN. It is
## subclassed rather than factored: everything the 128 does differently is its body (the
## case, the details and the 92 caps are built here from the 128's own numbers) and three
## keys; the behavior is the 64's unchanged.
##
## What the 128 has that the 64 does not:
##   the case       432 x 54.85 x 324.25: the flat rear block (47 high), a short concave
##                  fall up to the keyboard deck's rear lip, the deck falling 11.2 degrees
##                  to the thin front lip, the top row's band 1.5 proud behind a ledge;
##                  nine vent grooves across the rear block; the nameplate; the POWER lamp
##                  over ESC; the right end's port band let 11 in;
##   the keys       92: the 64's 66 (the same matrix) and the top row (ESC, TAB, ALT, CAPS
##                  LOCK, HELP, LINE FEED, 40/80 DISPLAY, NO SCROLL, the four cursor keys,
##                  F1 to F7) and the keypad, pressed 3.5 along the plate's normal;
##                  RETROK codes are x128's built-in positional keymap (vice-libretro
##                  retrodep/arch_keymap.c, the X128 block), which differs from x64's:
##                  F1/F3/F5/F7 are RETROK F9 to F12, ESC to NO SCROLL are F1 to F8,
##                  the £ is INSERT, the up arrow DELETE, = is BACKSLASH;
##   three keys     SHIFT LOCK latches as on the 64 (held down until pressed again). CAPS
##                  LOCK (RETROK F4) latches on the case too, but VICE's is a toggle (each
##                  press flips it), so each press is a tap at the core and the cap stays
##                  down or comes up on the core's word that it went down (TOGGLES).
##                  40/80 DISPLAY is a locking key whose CAP IS THE TRUTH, as on the real
##                  machine, which reads it at power-on: it sends no key at all. Its
##                  position goes to x128 as the core option `vice_c128_video_output`
##                  ("VDC" down, "VICII" up; ForcedCoreOptions.vice_c128_video, a C64 game
##                  always "VICII"), in the forced options at every start and, pressed
##                  while the machine runs, at once (RetroSystem.refresh_vice_c128_video).
##                  VICE's own F7 just flips its column resource without telling the
##                  frontend, so the cap and the picture would drift apart. It stays where
##                  it is across power-off (display_80_down); it is not saved with the room
##                  (a model has no saved state). The top row's four cursor keys press no
##                  key of their own in that map: they send the arrows, which x128 reads as
##                  the 64's CRSR keys (shifted for up and left); their caps are told apart
##                  from CRSR's by TWIN;
##   RESET          a button on the right end, live (the core's reset);
##   the back       USER PORT, RGBI (a female DE-9, drawn only: x128 shows one chip at a
##                  time, the VDC's 80 columns on the same screen when 40/80 is down),
##                  RF, the channel switch, VIDEO and SERIAL in their gray rings, the
##                  CASSETTE edge, the EXPANSION PORT;
##   VIDEO          the 8-pin DIN on the back (c128_av_port.tscn, taking c128_av_plug):
##                  picture and mono sound on the game's A/V Cable (c128_av_cable.tscn);
##   the supply     its own square 5-pin DIN (c128_power_plug) on the right end, the
##                  310416 brick drawn as itself (BrickBodyShape) with its square plug
##                  (DcPlugShape.SQUARE_DINS).
##
## Markers carry the GLB's empties' names at their places: CartridgeAnchor,
## CassetteAnchor, SerialAnchor, VideoAnchor, RGBIAnchor, RFAnchor, UserPortAnchor,
## ControlPort1Anchor, ControlPort2Anchor, PowerAnchor, PowerSwitchPivot,
## ResetButtonPivot, ChannelSwitchPivot; each key's cap is Key_<name> on the empty
## Key_<name>Pivot at the middle of its top, as the GLB's.
class_name RetroSystemModelC128Flat
extends RetroSystemModelC64Wedge

## The front face's z and the back's (the GLB's bounds).
const FRONT_Z := 0.162
const BACK_Z := -0.16225
const HALF_W := 0.216
## The underside (over the feet), the rear block's top and the seam under it.
const UNDER := 0.003
const BLOCK_TOP := 0.047
const SEAM_DROP := 0.0105
## The deck: 17 high at the front lip, falling 0.1988 per unit forward (11.24 degrees),
## the top row's band 1.5 proud behind the ledge 121 behind the front.
const DECK_FRONT := 0.017
const DECK_TAN := 0.1988
const LEDGE_F := 0.121
const LEDGE := 0.0015
## The back's band of openings: windows from the sill up, 24 deep, under this height.
const STRIP_TOP := 0.032
const STRIP_DEPTH := 0.024
## The right end's port band: let 11 in, from 7.6 in front of the middle to 136.3 behind
## it, 10.8 to 32.8 high.
const BAND_FLOOR_X := 0.205
const BAND_Z := Vector2(-0.1363, 0.0076)
const BAND_Y := Vector2(0.0108, 0.0328)

const C128_CASE := Color8(198, 194, 182)
const C128_KEY := Color8(206, 204, 198)
const C128_TOP_KEY := Color8(120, 116, 110)
const C128_LEGEND := Color(0.16, 0.15, 0.14)
const C128_TOP_LEGEND := Color(0.93, 0.92, 0.88)
const C128_GROOVE := Color8(40, 38, 36)
const RING := Color8(196, 194, 188)
const RESET_GRAY := Color8(214, 212, 206)
const BADGE_GRAY := Color8(150, 150, 148)
const LAMP_RED := Color(0.42, 0.05, 0.04)

## The keys travel 3.5 along the plate's normal (keymap.json's `direction`, `travel`).
const C128_PRESS_DIR := Vector3(0.0, -0.98081, -0.19498)
const C128_TRAVEL := 0.0035

## Keys VICE toggles on each press (keyboard row -4): CAPS LOCK (RETROK F4). 40/80 DISPLAY
## (F7) was one too until 2026-12-14; it is DISPLAY_KEY now, a cap that sends nothing.
const TOGGLES: Array[int] = [285]
## 40/80 DISPLAY: a locking key read through `vice_c128_video_output`, never sent as F7.
const DISPLAY_KEY := 288
## The top row's cursor keys' codes are their arrows' plus this (RETROK UP 273, DOWN 274,
## RIGHT 275, LEFT 276), so a cap is not two keys' at once: CRSR's own keys send 274 and
## 275 as on the 64.
const TWIN := 1000

## The 92 keys: [node name (Key_<name>), legend, code (RETROK, or TWIN + RETROK), the
## middle of its top (m, keymap.json's pivot), width in key units, latches, a top-row
## (dark) cap, depth (m; 0 for the standard 18)]. Generated from keymap.json.
const C128_KEYS: Array = [
	["Esc", "ESC", 282, Vector3(-0.188595, 0.052942, 0.027874), 1.0, false, true, 0.0],
	["Tab", "TAB", 283, Vector3(-0.169545, 0.052942, 0.027874), 1.0, false, true, 0.0],
	["Alt", "ALT", 284, Vector3(-0.150495, 0.052942, 0.027874), 1.0, false, true, 0.0],
	["CapsLock", "CAPS\nLOCK", 285, Vector3(-0.131445, 0.052942, 0.027874), 1.0, true, true, 0.0],
	["Help", "HELP", 286, Vector3(-0.074295, 0.052942, 0.027874), 1.0, false, true, 0.0],
	["LineFeed", "LINE\nFEED", 287, Vector3(-0.055245, 0.052942, 0.027874), 1.0, false, true, 0.0],
	["Display4080", "40/80\nDISPLAY", 288, Vector3(-0.036195, 0.052942, 0.027874), 1.0, true, true, 0.0],
	["NoScroll", "NO\nSCROLL", 289, Vector3(-0.017145, 0.052942, 0.027874), 1.0, false, true, 0.0],
	["Up", "↑", 1273, Vector3(0.040005, 0.052942, 0.027874), 1.0, false, true, 0.0],
	["Down", "↓", 1274, Vector3(0.059055, 0.052942, 0.027874), 1.0, false, true, 0.0],
	["Left", "←", 1276, Vector3(0.078105, 0.052942, 0.027874), 1.0, false, true, 0.0],
	["Right", "→", 1275, Vector3(0.097155, 0.052942, 0.027874), 1.0, false, true, 0.0],
	["F1", "F1\nF2", 290, Vector3(0.130493, 0.052942, 0.027874), 1.0, false, true, 0.0],
	["F3", "F3\nF4", 291, Vector3(0.149542, 0.052942, 0.027874), 1.0, false, true, 0.0],
	["F5", "F5\nF6", 292, Vector3(0.168593, 0.052942, 0.027874), 1.0, false, true, 0.0],
	["F7", "F7\nF8", 293, Vector3(0.187643, 0.052942, 0.027874), 1.0, false, true, 0.0],
	["LeftArrow", "←", 96, Vector3(-0.188595, 0.046083, 0.054682), 1.0, false, false, 0.0],
	["1", "1", 49, Vector3(-0.169545, 0.046083, 0.054682), 1.0, false, false, 0.0],
	["2", "2", 50, Vector3(-0.150495, 0.046083, 0.054682), 1.0, false, false, 0.0],
	["3", "3", 51, Vector3(-0.131445, 0.046083, 0.054682), 1.0, false, false, 0.0],
	["4", "4", 52, Vector3(-0.112395, 0.046083, 0.054682), 1.0, false, false, 0.0],
	["5", "5", 53, Vector3(-0.093345, 0.046083, 0.054682), 1.0, false, false, 0.0],
	["6", "6", 54, Vector3(-0.074295, 0.046083, 0.054682), 1.0, false, false, 0.0],
	["7", "7", 55, Vector3(-0.055245, 0.046083, 0.054682), 1.0, false, false, 0.0],
	["8", "8", 56, Vector3(-0.036195, 0.046083, 0.054682), 1.0, false, false, 0.0],
	["9", "9", 57, Vector3(-0.017145, 0.046083, 0.054682), 1.0, false, false, 0.0],
	["0", "0", 48, Vector3(0.001905, 0.046083, 0.054682), 1.0, false, false, 0.0],
	["Plus", "+", 45, Vector3(0.020955, 0.046083, 0.054682), 1.0, false, false, 0.0],
	["Minus", "-", 61, Vector3(0.040005, 0.046083, 0.054682), 1.0, false, false, 0.0],
	["Pound", "£", 277, Vector3(0.059055, 0.046083, 0.054682), 1.0, false, false, 0.0],
	["ClrHome", "CLR\nHOME", 278, Vector3(0.078105, 0.046083, 0.054682), 1.0, false, false, 0.0],
	["InstDel", "INST\nDEL", 8, Vector3(0.097155, 0.046083, 0.054682), 1.0, false, false, 0.0],
	["KP7", "7", 263, Vector3(0.130493, 0.046083, 0.054682), 1.0, false, false, 0.0],
	["KP8", "8", 264, Vector3(0.149542, 0.046083, 0.054682), 1.0, false, false, 0.0],
	["KP9", "9", 265, Vector3(0.168593, 0.046083, 0.054682), 1.0, false, false, 0.0],
	["KPPlus", "+", 270, Vector3(0.187643, 0.046083, 0.054682), 1.0, false, false, 0.0],
	["Control", "CTRL", 9, Vector3(-0.183833, 0.041365, 0.073287), 1.5, false, false, 0.0],
	["Q", "Q", 113, Vector3(-0.160020, 0.041365, 0.073287), 1.0, false, false, 0.0],
	["W", "W", 119, Vector3(-0.140970, 0.041365, 0.073287), 1.0, false, false, 0.0],
	["E", "E", 101, Vector3(-0.121920, 0.041365, 0.073287), 1.0, false, false, 0.0],
	["R", "R", 114, Vector3(-0.102870, 0.041365, 0.073287), 1.0, false, false, 0.0],
	["T", "T", 116, Vector3(-0.083820, 0.041365, 0.073287), 1.0, false, false, 0.0],
	["Y", "Y", 121, Vector3(-0.064770, 0.041365, 0.073287), 1.0, false, false, 0.0],
	["U", "U", 117, Vector3(-0.045720, 0.041365, 0.073287), 1.0, false, false, 0.0],
	["I", "I", 105, Vector3(-0.026670, 0.041365, 0.073287), 1.0, false, false, 0.0],
	["O", "O", 111, Vector3(-0.007620, 0.041365, 0.073287), 1.0, false, false, 0.0],
	["P", "P", 112, Vector3(0.011430, 0.041365, 0.073287), 1.0, false, false, 0.0],
	["At", "@", 91, Vector3(0.030480, 0.041365, 0.073287), 1.0, false, false, 0.0],
	["Asterisk", "*", 93, Vector3(0.049530, 0.041365, 0.073287), 1.0, false, false, 0.0],
	["UpArrow", "↑", 127, Vector3(0.068580, 0.041365, 0.073287), 1.0, false, false, 0.0],
	["Restore", "RESTORE", 280, Vector3(0.092392, 0.041365, 0.073287), 1.5, false, false, 0.0],
	["KP4", "4", 260, Vector3(0.130493, 0.041365, 0.073287), 1.0, false, false, 0.0],
	["KP5", "5", 261, Vector3(0.149542, 0.041365, 0.073287), 1.0, false, false, 0.0],
	["KP6", "6", 262, Vector3(0.168593, 0.041365, 0.073287), 1.0, false, false, 0.0],
	["KPMinus", "-", 269, Vector3(0.187643, 0.041365, 0.073287), 1.0, false, false, 0.0],
	["RunStop", "RUN\nSTOP", 27, Vector3(-0.193358, 0.037059, 0.091870), 1.0, false, false, 0.0],
	["ShiftLock", "SHIFT\nLOCK", 301, Vector3(-0.174308, 0.037059, 0.091870), 1.0, true, false, 0.0],
	["A", "A", 97, Vector3(-0.155258, 0.037059, 0.091870), 1.0, false, false, 0.0],
	["S", "S", 115, Vector3(-0.136208, 0.037059, 0.091870), 1.0, false, false, 0.0],
	["D", "D", 100, Vector3(-0.117158, 0.037059, 0.091870), 1.0, false, false, 0.0],
	["F", "F", 102, Vector3(-0.098108, 0.037059, 0.091870), 1.0, false, false, 0.0],
	["G", "G", 103, Vector3(-0.079058, 0.037059, 0.091870), 1.0, false, false, 0.0],
	["H", "H", 104, Vector3(-0.060008, 0.037059, 0.091870), 1.0, false, false, 0.0],
	["J", "J", 106, Vector3(-0.040958, 0.037059, 0.091870), 1.0, false, false, 0.0],
	["K", "K", 107, Vector3(-0.021908, 0.037059, 0.091870), 1.0, false, false, 0.0],
	["L", "L", 108, Vector3(-0.002858, 0.037059, 0.091870), 1.0, false, false, 0.0],
	["Colon", ":", 59, Vector3(0.016192, 0.037059, 0.091870), 1.0, false, false, 0.0],
	["Semicolon", ";", 39, Vector3(0.035242, 0.037059, 0.091870), 1.0, false, false, 0.0],
	["Equals", "=", 92, Vector3(0.054292, 0.037059, 0.091870), 1.0, false, false, 0.0],
	["Return", "RETURN", 13, Vector3(0.082867, 0.037059, 0.091870), 2.0, false, false, 0.0],
	["KP1", "1", 257, Vector3(0.130493, 0.037059, 0.091870), 1.0, false, false, 0.0],
	["KP2", "2", 258, Vector3(0.149542, 0.037059, 0.091870), 1.0, false, false, 0.0],
	["KP3", "3", 259, Vector3(0.168593, 0.037059, 0.091870), 1.0, false, false, 0.0],
	["Commodore", "C=", 306, Vector3(-0.193358, 0.033341, 0.110570), 1.0, false, false, 0.0],
	["LShift", "SHIFT", 304, Vector3(-0.169545, 0.033341, 0.110570), 1.5, false, false, 0.0],
	["Z", "Z", 122, Vector3(-0.145733, 0.033341, 0.110570), 1.0, false, false, 0.0],
	["X", "X", 120, Vector3(-0.126683, 0.033341, 0.110570), 1.0, false, false, 0.0],
	["C", "C", 99, Vector3(-0.107633, 0.033341, 0.110570), 1.0, false, false, 0.0],
	["V", "V", 118, Vector3(-0.088583, 0.033341, 0.110570), 1.0, false, false, 0.0],
	["B", "B", 98, Vector3(-0.069533, 0.033341, 0.110570), 1.0, false, false, 0.0],
	["N", "N", 110, Vector3(-0.050483, 0.033341, 0.110570), 1.0, false, false, 0.0],
	["M", "M", 109, Vector3(-0.031433, 0.033341, 0.110570), 1.0, false, false, 0.0],
	["Comma", ",", 44, Vector3(-0.012383, 0.033341, 0.110570), 1.0, false, false, 0.0],
	["Period", ".", 46, Vector3(0.006667, 0.033341, 0.110570), 1.0, false, false, 0.0],
	["Slash", "/", 47, Vector3(0.025717, 0.033341, 0.110570), 1.0, false, false, 0.0],
	["RShift", "SHIFT", 303, Vector3(0.049530, 0.033341, 0.110570), 1.5, false, false, 0.0],
	["CrsrUpDown", "CRSR\n↑↓", 274, Vector3(0.073343, 0.033341, 0.110570), 1.0, false, false, 0.0],
	["CrsrLeftRight", "CRSR\n←→", 275, Vector3(0.092392, 0.033341, 0.110570), 1.0, false, false, 0.0],
	["KP0", "0", 256, Vector3(0.140018, 0.033341, 0.110570), 2.0, false, false, 0.0],
	["KPPeriod", ".", 266, Vector3(0.168593, 0.033341, 0.110570), 1.0, false, false, 0.0],
	["Space", "", 32, Vector3(-0.050483, 0.028643, 0.129075), 9.0, false, false, 0.0],
	["KPEnter", "ENTER", 271, Vector3(0.187643, 0.035165, 0.101395), 1.0, false, false, 0.0363],
]

## The keys' dark plates in plan, [x0, x1, z0, z1] (m): the main block and the keypad on
## the deck, the top row's four groups on the band behind the ledge.
const PLATES := [
	[-0.1985, 0.1071, 0.0448, 0.1388], [0.1206, 0.1975, 0.0448, 0.1202],
	[-0.1985, -0.1214, 0.0182, 0.0376], [-0.0842, -0.0072, 0.0182, 0.0376],
	[0.0302, 0.1071, 0.0182, 0.0376], [0.1206, 0.1975, 0.0182, 0.0376],
]

## The openings in the back: [x0, x1, y0, y1, depth in from the back face].
const REAR_OPENINGS := {
	"user": [-0.1998, -0.1248, 0.0045, 0.0218, 0.024],
	"rgbi": [-0.1205, -0.0870, 0.0110, 0.0289, 0.0025],
	"channel": [-0.0506, -0.0400, 0.0188, 0.0275, 0.004],
	"cassette": [0.0160, 0.0683, 0.0045, 0.0198, 0.024],
	"cart": [0.0760, 0.1538, 0.0092, 0.0299, 0.024],
}

## The band's holes round its sockets (the control ports' pin shells, POWER's shroud), m,
## (along, up), and how deep they run in.
const BAND_HOLE_D := Vector2(0.018, 0.0094)
const BAND_HOLE_POWER := Vector2(0.0142, 0.0142)
const BAND_HOLE_DEPTH := 0.008
## SERIAL's and VIDEO's square windows in the back, behind their light gray rings 17 across
## (params `back` din_ring), m.
const DIN_WINDOW := 0.0172
const DIN_WINDOW_DEPTH := 0.004
const MM := 0.001

## The anchors (GLB empties).
const RGBI_ANCHOR := Vector3(-0.10410, 0.02080, -0.16170)
const RF_ANCHOR := Vector3(-0.07110, 0.02590, -0.16150)
const USER_ANCHOR := Vector3(-0.16230, 0.01072, -0.15950)
const CHANNEL_AT := Vector3(-0.04530, 0.02180, -0.15700)
const RESET_AT := Vector3(0.20650, 0.01880, -0.08440)
const LAMP_AT := Vector3(-0.189, 0.0, 0.004)
## The POWER lamp lit (the wedge's LED_LIT rule).
const LAMP_LIT := 1.6

var _toggled: Dictionary = {}
## Whether 40/80 DISPLAY is down (80 columns, the VDC). Kept across power-off.
var _display_80 := false
var _reset_cap: MeshInstance3D = null


func _init() -> void:
	hw = HALF_W
	hd = FRONT_Z
	floor_h = UNDER
	seam = STRIP_TOP
	band_top = BLOCK_TOP
	case_color = C128_CASE
	cart_anchor = Vector3(0.11490, 0.01955, -0.14800)
	cart_socket = Vector2(0.066, 0.009)
	port_anchors = [Vector3(0.20620, 0.02060, -0.01200), Vector3(0.20620, 0.02060, -0.04330)]
	power_anchor = Vector3(0.20500, 0.02480, -0.11800)
	rocker_at = Vector3(0.20100, 0.02100, -0.09900)
	rocker_size = Vector3(0.003, 0.0118, 0.0112)
	serial_anchor = Vector3(0.00230, 0.02330, -0.16100)
	cassette_anchor = Vector3(0.04220, 0.01072, -0.15950)
	av_anchor = Vector3(-0.01740, 0.02330, -0.16100)
	av_port_scene = "res://Scenes/Objects/cables/c128_av_port.tscn"
	press_dir = C128_PRESS_DIR
	keys = C128_KEYS
	badge_text = "commodore 128"
	key_meta = &"c128_key"
	log_tag = "C128Flat"
	led_at = Vector3(LAMP_AT.x, deck_at(LAMP_AT.z), LAMP_AT.z)
	# The window is 17 mm long, several times the 64's dome: driven softer, so the strip
	# reads as one small red LED behind it rather than a bar of light.
	led_lit = LAMP_LIT


## The top's height at depth z (m): the deck, the band behind the ledge, the rise to the
## deck's rear lip and the fall to the rear block.
func deck_at(z: float) -> float:
	var f := FRONT_Z - z
	if f <= LEDGE_F:
		return DECK_FRONT + DECK_TAN * f
	if f <= 0.166:
		return DECK_FRONT + DECK_TAN * f + LEDGE
	return BLOCK_TOP


func top_at(z: float) -> float:
	return deck_at(z)


## The press in this model's frame: 3.5 along the plate's normal.
func press() -> Vector3:
	return press_dir.normalized() * C128_TRAVEL


# --- the case -------------------------------------------------------------------

## The side profile, (f behind the front, height), mm.
const PROFILE_MM: Array[Vector2] = [
	Vector2(0.0, 9.0), Vector2(0.0, 14.5), Vector2(0.6, 16.2), Vector2(2.0, 17.4),
	Vector2(121.0, 41.05), Vector2(121.0, 42.55), Vector2(166.0, 51.5),
	Vector2(167.6, 51.2), Vector2(169.4, 49.9), Vector2(170.8, 48.0), Vector2(172.0, 47.0),
	Vector2(320.0, 47.0), Vector2(321.9, 46.5), Vector2(323.6, 45.0), Vector2(324.25, 43.0),
	Vector2(324.25, 3.0), Vector2(15.0, 3.0),
]


func _profile() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for q: Vector2 in PROFILE_MM:
		out.append(q * 0.001)
	return out


func _build_case() -> void:
	var b := {}
	var shell := _st(b, case_color)
	var profile := _profile()
	var depth := FRONT_Z - BACK_Z
	# The back's band of openings, built as boxes below; the right end's port band.
	var back_cut := PackedVector2Array([Vector2(depth - STRIP_DEPTH, -0.001), Vector2(depth + 0.01, -0.001),
		Vector2(depth + 0.01, STRIP_TOP), Vector2(depth - STRIP_DEPTH, STRIP_TOP)])
	var band_cut := PackedVector2Array([Vector2(FRONT_Z - BAND_Z.y, -0.001), Vector2(FRONT_Z - BAND_Z.x, -0.001),
		Vector2(FRONT_Z - BAND_Z.x, BAND_Y.y), Vector2(FRONT_Z - BAND_Z.y, BAND_Y.y)])
	# The band's floor, its last 8 mm holed round the control ports' pin shells and POWER's
	# shroud (their mouths stand in the holes).
	var holes: Array = []
	for row: Array in [[port_anchors[0], BAND_HOLE_D], [port_anchors[1], BAND_HOLE_D], [power_anchor, BAND_HOLE_POWER]]:
		var at: Vector3 = row[0]
		var hole: Vector2 = row[1]
		var f := FRONT_Z - at.z
		holes.append([Vector2(f - hole.x * 0.5, at.y - hole.y * 0.5), Vector2(f + hole.x * 0.5, at.y + hole.y * 0.5)])
	_prism_cut(shell, profile, -HALF_W, BAND_FLOOR_X - BAND_HOLE_DEPTH, [back_cut])
	_prism_holed(shell, profile, BAND_FLOOR_X - BAND_HOLE_DEPTH, BAND_FLOOR_X, [back_cut], holes)
	_prism_cut(shell, profile, BAND_FLOOR_X, HALF_W, [back_cut, band_cut])
	# Under the port band.
	_box(shell, Vector3(BAND_FLOOR_X, UNDER, BAND_Z.x), Vector3(HALF_W, BAND_Y.x, BAND_Z.y))
	# The back's band, cut by its windows.
	var strip_z := BACK_Z + STRIP_DEPTH
	var cuts: Array = REAR_OPENINGS.values()
	for at: Vector3 in [serial_anchor, av_anchor]:
		var h := DIN_WINDOW * 0.5
		cuts.append([at.x - h, at.x + h, at.y - h, at.y + h, DIN_WINDOW_DEPTH])
	cuts.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
	var x := -HALF_W
	for cut: Array in cuts:
		var x0 := float(cut[0])
		var x1 := float(cut[1])
		if x0 > x:
			_box(shell, Vector3(x, UNDER, BACK_Z), Vector3(x0, STRIP_TOP, strip_z))
		if float(cut[2]) > UNDER:
			_box(shell, Vector3(x0, UNDER, BACK_Z), Vector3(x1, float(cut[2]), strip_z))
		if float(cut[3]) < STRIP_TOP:
			_box(shell, Vector3(x0, float(cut[3]), BACK_Z), Vector3(x1, STRIP_TOP, strip_z))
		if BACK_Z + float(cut[4]) < strip_z:
			_box(shell, Vector3(x0, float(cut[2]), BACK_Z + float(cut[4])), Vector3(x1, float(cut[3]), strip_z))
		x = x1
	_box(shell, Vector3(x, UNDER, BACK_Z), Vector3(HALF_W, STRIP_TOP, strip_z))
	# The four feet.
	var pads := _st(b, BLACK)
	for at: Vector2 in [Vector2(-0.168, 0.1325), Vector2(0.168, 0.1325), Vector2(-0.168, -0.1394), Vector2(0.168, -0.1394)]:
		_tube(pads, Vector3(at.x, 0.0, at.y), Vector3.UP, 0.00625, UNDER, 12)
	_commit(b, "Case")


# --- the details ------------------------------------------------------------------

## The ports (ConnectorShapes, at commodore/c128/console's sizes), each mouth on its anchor:
## RGBI's female DE-9 on its plate with two standoffs, RF's phono, SERIAL's 6-pin and
## VIDEO's 8-pin DIN in their light gray rings, the right end's two male DE-9s and POWER's
## square DIN in the band's holes.
func _build_ports(b: Dictionary) -> void:
	var dark := Color(0.02, 0.02, 0.02)
	var roles := {"metal": METAL, "core": BLACK, "cavity": dark, "shell": case_color, "ring": RING}
	var rgbi_wall := BACK_Z + float(REAR_OPENINGS["rgbi"][4]) - 0.0004
	var rs := _connector_sink(b, _rear_frame(RGBI_ANCHOR), roles)
	ConnectorShapes.dsub_socket(rs, "E", false, (RGBI_ANCHOR.z - (rgbi_wall - ConnectorShapes.FLANGE_T * MM)) / MM, true)
	var ff := _connector_sink(b, _rear_frame(Vector3(RF_ANCHOR.x, RF_ANCHOR.y, BACK_Z - 0.0006)), roles)
	ConnectorShapes.rca_jack(ff, 0.6, 3.2, 1.6)
	for row: Array in [[serial_anchor, "240-6"], [av_anchor, "262"]]:
		var at: Vector3 = row[0]
		var s := _connector_sink(b, _rear_frame(at), roles)
		var face := (at.z - BACK_Z) / MM
		ConnectorShapes.square_to_circle(s, "shell", DIN_WINDOW / MM, 8.5, face)
		ConnectorShapes.walls(s, "ring", ConnectorShapes.circle(8.5, 24), face - 0.3, face, true)
		ConnectorShapes.band(s, "ring", ConnectorShapes.circle(8.5, 24), ConnectorShapes.circle(7.6, 24), face - 0.3)
		ConnectorShapes.walls(s, "ring", ConnectorShapes.circle(7.6, 24), 0.0, face - 0.3, true)
		ConnectorShapes.din_socket(s, str(row[1]), 0.0)
	for at: Vector3 in port_anchors:
		var s := _connector_sink(b, _right_frame(at), roles)
		var floor_l := (BAND_FLOOR_X - at.x) / MM
		ConnectorShapes.dsub_socket(s, "E", true, -6.0, false)
		ConnectorShapes.walls(s, "cavity", ConnectorShapes.rrect(BAND_HOLE_D.x / MM - 0.1, BAND_HOLE_D.y / MM - 0.1, 0.0, 0),
			floor_l - BAND_HOLE_DEPTH / MM, floor_l, true)
	ConnectorShapes.square_din_socket(_connector_sink(b, _right_frame(power_anchor), roles), 0.0)
	print("[%s] built its ports' sockets" % log_tag)


func _build_details() -> void:
	var b := {}
	var black := _st(b, BLACK)
	var well := _st(b, Color(0.05, 0.05, 0.055))
	# The keys' plates, on the deck and on the band.
	var tilt := Basis(Vector3.RIGHT, atan(DECK_TAN))
	for span: Array in PLATES:
		var z0 := float(span[2])
		var z1 := float(span[3])
		var zm := (z0 + z1) * 0.5
		_box_turned(well, Vector3((float(span[0]) + float(span[1])) * 0.5, deck_at(zm) + 0.0003, zm),
			Vector3(float(span[1]) - float(span[0]), 0.0008, (z1 - z0) / cos(atan(DECK_TAN))), tilt)
	# The rear block's nine vent grooves, dark (their floors open to the inside), and the
	# notches they leave in both ends.
	var groove := _st(b, C128_GROOVE)
	for i in 9:
		var z := FRONT_Z - (0.243 + 0.00626 * i)
		_box(groove, Vector3(-HALF_W - 0.0002, BLOCK_TOP - 0.0001, z - 0.0014), Vector3(HALF_W + 0.0002, BLOCK_TOP + 0.00015, z + 0.0014), ["-y"])
	# The seam, 10.5 under the top's line round the back and both ends.
	var seam_c := _st(b, Color8(120, 116, 106))
	var sy := BLOCK_TOP - SEAM_DROP
	_box(seam_c, Vector3(-HALF_W, sy - 0.0003, BACK_Z - 0.0002), Vector3(HALF_W, sy + 0.0003, BACK_Z), ["+z"])
	var line: Array[Vector2] = []
	for q: Vector2 in _profile().slice(1, 15):
		line.append(Vector2(q.x, q.y - SEAM_DROP))
	for xe: float in [-HALF_W, HALF_W]:
		var out := 1.0 if xe > 0.0 else -1.0
		for i in line.size() - 1:
			var p0 := line[i]
			var p1 := line[i + 1]
			if p1.x - p0.x < 1e-5:
				continue
			var xx := xe + out * 0.0002
			_quad(seam_c, Vector3(xx, p0.y - 0.0003, FRONT_Z - p0.x), Vector3(xx, p1.y - 0.0003, FRONT_Z - p1.x),
				Vector3(xx, p1.y + 0.0003, FRONT_Z - p1.x), Vector3(xx, p0.y + 0.0003, FRONT_Z - p0.x), Vector3(out, 0, 0))
	# Inside the back's windows: their back walls.
	for key: String in REAR_OPENINGS:
		var cut: Array = REAR_OPENINGS[key]
		var wall := BACK_Z + float(cut[4])
		_box(black, Vector3(float(cut[0]), float(cut[2]), wall - 0.0004), Vector3(float(cut[1]), float(cut[3]), wall - 0.0001), ["+z"])
	# The cassette and user ports: the board's edge 2.5 inside, gold fingers on it.
	var board := _st(b, BOARD)
	var gold := _st(b, GOLD)
	for key: String in ["cassette", "user"]:
		var cut: Array = REAR_OPENINGS[key]
		var x0 := float(cut[0]) + 0.002
		var x1 := float(cut[1]) - 0.002
		_box(board, Vector3(x0, cassette_anchor.y - 0.000785, cassette_anchor.z), Vector3(x1, cassette_anchor.y + 0.000785, BACK_Z + float(cut[4]) - 0.0004))
		_box(gold, Vector3(x0 + 0.001, cassette_anchor.y - 0.00088, cassette_anchor.z - 0.0001), Vector3(x1 - 0.001, cassette_anchor.y + 0.00088, cassette_anchor.z + 0.007))
	# The expansion port's 44-way socket, its face on the anchor.
	var socket := _st(b, Color(0.06, 0.06, 0.065))
	_box(socket, Vector3(cart_anchor.x - cart_socket.x * 0.5, cart_anchor.y - cart_socket.y * 0.5, cart_anchor.z),
		Vector3(cart_anchor.x + cart_socket.x * 0.5, cart_anchor.y + cart_socket.y * 0.5, BACK_Z + STRIP_DEPTH - 0.0004))
	_build_ports(b)
	# The channel switch's knob in its window.
	var chan_floor := BACK_Z + float(REAR_OPENINGS["channel"][4]) - 0.0004
	_box(black, Vector3(CHANNEL_AT.x - 0.0016, CHANNEL_AT.y - 0.0022, BACK_Z + 0.0017), Vector3(CHANNEL_AT.x + 0.0016, CHANNEL_AT.y + 0.0022, chan_floor))
	# The right end's port band: the DE-9 shells, RESET's and the rocker's openings, POWER's
	# square DIN in its 14 mm metal shroud.
	var px := BAND_FLOOR_X
	_box(black, Vector3(px, RESET_AT.y - 0.00515, RESET_AT.z - 0.00535), Vector3(px + 0.0002, RESET_AT.y + 0.00515, RESET_AT.z + 0.00535), ["-x"])
	_box(black, Vector3(px, rocker_at.y - 0.0067, rocker_at.z - 0.0064), Vector3(px + 0.0002, rocker_at.y + 0.0067, rocker_at.z + 0.0064), ["-x"])
	# The nameplate on the rear block, over the F-keys.
	var badge := _st(b, BADGE_GRAY)
	_box(badge, Vector3(0.1475 - 0.036, BLOCK_TOP, -0.035 - 0.00725), Vector3(0.1475 + 0.036, BLOCK_TOP + 0.00025, -0.035 + 0.00725), ["-y"])
	_commit(b, "Details", {GOLD.to_html(): 0.3, METAL.to_html(): 0.35, BADGE_GRAY.to_html(): 0.4})
	# The POWER lamp: a flat dark red window 17 x 2.6 on the band over ESC, a mesh of its
	# own so it can glow.
	var lens := MeshInstance3D.new()
	lens.name = "PowerLed"
	var window := BoxMesh.new()
	window.size = Vector3(0.017, 0.0004, 0.0026)
	lens.mesh = window
	lens.set_surface_override_material(0, _mat(LAMP_RED, 0.3))
	add_child(lens)
	lens.transform = Transform3D(tilt, led_at + tilt * Vector3(0.0, 0.0002, 0.0))
	_power_light_mesh = lens
	prep_power_light(LED_COLOR, LED_GLOW_COLOR, led_glow_energy(), led_lit)
	lift_power_glow(tilt * Vector3.UP)
	# The rocker (POWER's cap) and RESET's light gray square, each a mesh of its own.
	_rocker = MeshInstance3D.new()
	_rocker.name = "PowerSwitch"
	var rocker_box := BoxMesh.new()
	rocker_box.size = rocker_size
	_rocker.mesh = rocker_box
	_rocker.set_surface_override_material(0, _mat(Color(0.17, 0.17, 0.18), 0.45))
	add_child(_rocker)
	_rocker.position = Vector3(px + rocker_size.x * 0.5, rocker_at.y, rocker_at.z)
	_reset_cap = MeshInstance3D.new()
	_reset_cap.name = "ResetButton"
	var reset_box := BoxMesh.new()
	reset_box.size = Vector3(0.0015, 0.0052, 0.0052)
	_reset_cap.mesh = reset_box
	_reset_cap.set_surface_override_material(0, _mat(RESET_GRAY, 0.5))
	add_child(_reset_cap)
	_reset_cap.position = Vector3(RESET_AT.x - 0.00075, RESET_AT.y, RESET_AT.z)
	# The printing: the nameplate, POWER under its lamp, the molded legends.
	var flat := Basis(Vector3.RIGHT, -PI * 0.5)
	_print("Badge", "commodore 128", Vector3(0.1475, BLOCK_TOP + 0.0003, -0.0375), flat, 0.0055, badge_ink)
	_print("BadgeLine", "PERSONAL COMPUTER", Vector3(0.1475, BLOCK_TOP + 0.0003, -0.0312), flat, 0.0026, badge_ink)
	_print("PowerPlate", "POWER", Vector3(LAMP_AT.x, deck_at(0.0094) + 0.0002, 0.0094), tilt * flat, 0.0022, Color(0.25, 0.24, 0.22))
	var side := Basis(Vector3.UP, PI * 0.5)
	var ink := Color(0.62, 0.6, 0.55)
	for pair: Array in [["CONTROL PORT 1", port_anchors[0].z], ["CONTROL PORT 2", port_anchors[1].z],
			["RESET", RESET_AT.z], ["POWER", power_anchor.z]]:
		_print("Legend_" + str(pair[0]).replace(" ", ""), str(pair[0]), Vector3(px + 0.0003, 0.0124 + UNDER, float(pair[1])), side, 0.0019, ink)
	var rear := Basis(Vector3.UP, PI)
	for row: Array in [["EXPANSION PORT", 0.1149, 0.0326], ["CASSETTE", 0.0422, 0.0225], ["SERIAL", 0.0023, 0.0128],
			["VIDEO", -0.0174, 0.0128], ["L-H", -0.0453, 0.0165], ["RF", -0.0711, 0.0188], ["RGBI", -0.1041, 0.031],
			["USER PORT", -0.1623, 0.024]]:
		_print("Legend_" + str(row[0]).replace(" ", "").replace("-", ""), str(row[0]),
			Vector3(float(row[1]), float(row[2]) + UNDER, BACK_Z - 0.0003), rear, 0.0019, ink)
	# The inlet's mouth, under the name SystemPower looks for (MODEL_INLETS).
	var dc := Marker3D.new()
	dc.name = "DCInPort"
	dc.set_meta(&"out", Vector3.RIGHT)
	add_child(dc)
	dc.position = power_anchor
	var marks: Array = [["CartridgeAnchor", cart_anchor], ["CassetteAnchor", cassette_anchor],
		["SerialAnchor", serial_anchor], ["VideoAnchor", av_anchor], ["RGBIAnchor", RGBI_ANCHOR],
		["RFAnchor", RF_ANCHOR], ["UserPortAnchor", USER_ANCHOR], ["PowerAnchor", power_anchor],
		["PowerSwitchPivot", rocker_at], ["ResetButtonPivot", RESET_AT], ["ChannelSwitchPivot", CHANNEL_AT]]
	for i in port_anchors.size():
		marks.append(["ControlPort%dAnchor" % (i + 1), port_anchors[i]])
	for pair: Array in marks:
		var m := Marker3D.new()
		m.name = str(pair[0])
		add_child(m)
		m.position = pair[1]


# --- the keyboard -------------------------------------------------------------------

## A cap `depth` deep (the keypad's ENTER, two rows tall), its top's middle at its origin,
## as _cap_mesh's.
static func _deep_cap_mesh(depth: float) -> ArrayMesh:
	var base := Vector2(CAP_BASE, depth)
	var top := base - CAP_TOP_IN
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var t := [Vector3(-top.x, 0, -top.y), Vector3(top.x, 0, -top.y), Vector3(top.x, 0, top.y), Vector3(-top.x, 0, top.y)]
	var bt := [Vector3(-base.x, -CAP_H * 2.0, -base.y), Vector3(base.x, -CAP_H * 2.0, -base.y),
		Vector3(base.x, -CAP_H * 2.0, base.y), Vector3(-base.x, -CAP_H * 2.0, base.y)]
	for i in 4:
		t[i] = t[i] * Vector3(0.5, 1.0, 0.5)
		bt[i] = bt[i] * Vector3(0.5, 0.5, 0.5)
	_quad(st, t[0], t[1], t[2], t[3], Vector3.UP)
	for i in 4:
		var a: Vector3 = t[i]
		var b: Vector3 = t[(i + 1) % 4]
		var c: Vector3 = bt[(i + 1) % 4]
		var d: Vector3 = bt[i]
		var n := (b - a).cross(d - a).normalized()
		var mid := (a + b + c + d) * 0.25
		if n.dot(Vector3(mid.x, 0.0, mid.z)) < 0.0:
			n = -n
		_quad(st, a, b, c, d, n)
	return st.commit()


## Each cap Key_<name> on its empty Key_<name>Pivot (the GLB's), light with dark legends,
## the top row's sixteen gray with light ones.
func _build_keyboard() -> void:
	var holder := Node3D.new()
	holder.name = "Keys"
	add_child(holder)
	var basis := cap_basis()
	var meshes := {}
	var key_mat := _mat(C128_KEY, 0.62)
	var top_mat := _mat(C128_TOP_KEY, 0.62)
	for row: Array in keys:
		var units := float(row[4])
		var depth := float(row[7])
		var mesh_key := "%s|%s" % [units, depth]
		if not meshes.has(mesh_key):
			meshes[mesh_key] = _deep_cap_mesh(depth) if depth > 0.0 else _cap_mesh(units)
		var pivot := Node3D.new()
		pivot.name = "Key_%sPivot" % str(row[0])
		holder.add_child(pivot)
		pivot.position = row[3]
		var cap := MeshInstance3D.new()
		cap.name = "Key_%s" % str(row[0])
		cap.mesh = meshes[mesh_key]
		var top_row := bool(row[6])
		cap.material_override = top_mat if top_row else key_mat
		pivot.add_child(cap)
		cap.transform = Transform3D(basis, Vector3.ZERO)
		var legend := str(row[1])
		if not legend.is_empty():
			var l := _label(legend, _legend_height(legend, units), C128_TOP_LEGEND if top_row else C128_LEGEND)
			l.name = "Legend"
			cap.add_child(l)
			l.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 0.0002, 0.0))
		var code := int(row[2])
		_caps[code] = [cap, cap.position]
		if TOGGLES.has(code):
			_toggled[code] = false
		elif code == DISPLAY_KEY:
			_display_80 = false
		elif bool(row[5]):
			_latching[code] = false
		_add_key(cap, code, units)
		# The button stands where the cap is (the cap hangs from its pivot, not from
		# this model), and the tall ENTER's touch zone is its own depth.
		var key: VRButton = _keys[_keys.size() - 1]
		key.transform = Transform3D(basis, row[3])
		if depth > 0.0:
			var col := key.get_node("CollisionShape3D") as CollisionShape3D
			(col.shape as BoxShape3D).size.z = depth - 0.002
	print("[%s] keyboard: %d keys wired, %d latching, %d toggling" % [log_tag, _caps.size(), _latching.size(), _toggled.size()])


## The key a code's cap is for, by RETROK: the top row's cursor keys are TWIN + theirs.
static func retrok_of(code: int) -> int:
	return code - TWIN if code >= TWIN else code


## To the machine. A toggle's cap is not moved here: it moves on the core's word that
## the key went down (on_core_key), which is also how a physical keyboard's F4 or F7
## moves it.
func _send(code: int, down: bool) -> void:
	if not TOGGLES.has(code):
		_show_key(code, down)
	if _host != null and is_instance_valid(_host) and _host.has_method("_core_key"):
		_host.call("_core_key", retrok_of(code), down)


## 40/80 DISPLAY: the cap goes down or comes up, on or off, and a machine that is on is
## told at once (its core option). Every other key is the wedge's.
func _on_key(key: VRButton) -> void:
	if int(key.get_meta(key_meta)) == DISPLAY_KEY:
		set_display_80(not _display_80)
		return
	super(key)


## Put 40/80 DISPLAY down (80 columns) or up, and tell the machine (it sets x128's
## `vice_c128_video_output` if it is running; off, the next start reads the cap).
func set_display_80(down: bool) -> void:
	_display_80 = down
	_show_key(DISPLAY_KEY, down)
	if _host != null and is_instance_valid(_host) and _host.has_method("refresh_vice_c128_video"):
		_host.call("refresh_vice_c128_video")


## Whether 40/80 DISPLAY is down: RetroSystem.c128_display_80 reads it for the core option.
func display_80_down() -> bool:
	return _display_80


## A toggle flips its cap on each key-down; an arrow moves the top row's cap when that
## is the key being held (or when CRSR has no key for it, up and left). 40/80 DISPLAY's
## cap answers no key from the core: its position is the truth, the core follows it.
func on_core_key(retrok: int, down: bool) -> void:
	if retrok == DISPLAY_KEY:
		return
	if TOGGLES.has(retrok):
		if down:
			var on := not bool(_toggled.get(retrok, false))
			_toggled[retrok] = on
			_show_key(retrok, on)
		return
	var twin := retrok + TWIN
	if _caps.has(twin) and (_down.has(twin) or not _caps.has(retrok)):
		_show_key(twin, down)
		return
	super(retrok, down)


## Whether a toggle (CAPS LOCK) or 40/80 DISPLAY is down on the case now.
func is_toggled(code: int) -> bool:
	if code == DISPLAY_KEY:
		return _display_80
	return bool(_toggled.get(code, false))


## Off, CAPS LOCK comes back up with every other key (the core starts with CAPS off
## whatever the case showed); 40/80 DISPLAY stays where it is, read at the next start.
func on_power_off() -> void:
	super()
	for code: int in _toggled.keys():
		_toggled[code] = false
		_show_key(code, false)


# --- the buttons ------------------------------------------------------------------

## The rocker on the right end is POWER, as on the 64; RESET beside it is live (the host
## resets the core on it); there is nothing to eject.
func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	super(power_btn, null, eject_btn)
	if reset_btn != null and _reset_cap != null:
		reset_btn.set_active(true)
		reset_btn.depress_depth = 0.0012
		reset_btn.set_latched_pressed(false)
		reset_btn.position = _reset_cap.position
		reset_btn.set_button_mesh(_reset_cap)
		reset_btn.depress_axis = Vector3.LEFT
		var lbl := reset_btn.get_node_or_null("ButtonLabel") as Label3D
		if lbl != null:
			lbl.hide()


# --- placement ----------------------------------------------------------------------

## The case under the keys in front (they are buttons of their own), the band and the
## rear block behind the top row.
func configure_collision(host: Node3D) -> void:
	var split := 0.018
	var front := AABB(Vector3(-HALF_W, 0.0, split), Vector3(HALF_W * 2.0, 0.018, FRONT_Z - split))
	var rear := AABB(Vector3(-HALF_W, 0.0, BACK_Z), Vector3(HALF_W * 2.0, BLOCK_TOP, split - BACK_Z))
	for path in ["CollisionShape3D", "PointerArea/CollisionShape3D"]:
		var col := host.get_node_or_null(path) as CollisionShape3D
		if col == null or not (col.shape is BoxShape3D):
			continue
		col.shape = col.shape.duplicate()
		(col.shape as BoxShape3D).size = front.size
		col.position = front.get_center()
		var body := col.get_parent()
		if body == null or body.has_node("RearBandShape3D"):
			continue
		var back := CollisionShape3D.new()
		back.name = "RearBandShape3D"
		var shape := BoxShape3D.new()
		shape.size = rear.size
		back.shape = shape
		body.add_child(back)
		back.position = rear.get_center()
