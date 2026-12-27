## RetroSystemModelAmiga500 -- a primitive Commodore Amiga 500, the wedge, at the sizes of
## RetroXR-models' commodore/amiga500/console (README "Empties", params.py; the GLB frame:
## meters, Y up from the table, +Z the front, the middle of the plan at x 0). Built in
## code from boxes, prisms and tubes; nothing is loaded.
##
## The C64's wedge (RetroSystemModelC64Wedge) supplies how a computer with its keyboard in
## its case behaves: a VRButton on every cap sending its RETROK code to the machine, the
## caps moving on any key that reaches the core, at least KEY_MIN_HOLD down, every key let
## go at power-off. Everything the Amiga 500 is, is built here:
##
##   the case       470 x 60 x 320: the front lip, the keyboard deck rising 10.5 degrees,
##                  the ledge and the badge band behind it, the rear block (60 high), its
##                  ribbed slope down to the back's overhang at 37; the rear block's ends
##                  let in 9 (the drive's slot is in the right one); the back's port panel
##                  recessed 8 under the overhang, from the sill at 4.5 to 33;
##   the keys       94 (keymap.json's), pressed 3.5 along the plate's normal; CAPS LOCK is
##                  a toggle at PUAE (each press flips it), so a press is a tap and its cap
##                  and lamp follow the core's word that it went down (AmigaKeycaps);
##   the drive      DF0:, the 3.5-inch slot in the right end of the rear block: a disk goes
##                  in along -X, label up, shutter first (configure_cartridge_slot), and
##                  EJECT under the slot pushes it 30 mm back out (eject_cartridge: the
##                  game's EJECT button is that cap, pressed 3 along -X); a disk is seated
##                  with 24 mm of it left outside, for a hand to take (the real one goes
##                  all the way in; the model's DiskAnchor is that, FloppySeat here is not);
##   the trapdoor   underneath, the A501's bay (unit socket "amiga_trapdoor"): its cover a
##                  PortCover (build_port_cover_slot), the card going in label side down
##                  with its edge toward the left, to the mainboard's connector;
##   the expansion  the 86-pin edge in the left end, under its snap-off cover: drawn, not
##                  wired (no unit for it);
##   the back       CONTROL PORT 1 and 2 (DE-9, the mouse and joysticks: Connectors
##                  "de9_controller", plugs in along +Z, wide side up), AUDIO R and L and
##                  the mono VIDEO phono (the A/V sockets: picture and stereo sound), DISK
##                  DRIVE (DB-23 female: the 1010's lead, "amiga_disk_plug"), SERIAL
##                  (DB-25 male) and PARALLEL (DB-25 female), drawn only; POWER (the square
##                  5-pin DIN: the 312503 supply's plug, DcPlugShape "amiga500_power_plug");
##                  RGB (DB-23 male: the A520's own socket, unit socket "amiga_rgb");
##   POWER          the real A500 has no switch, nor has its 312503 supply (it came on when
##                  the brick was plugged in, usually by a power strip's switch); the
##                  game's POWER button is the POWER lamp's window, pressed 0.5 in;
##   the lamps      POWER (the core running) and DRIVE (lit while DF0:'s motor runs, from
##                  PUAE's LED interface) on the deck right of the function keys: POWER
##                  red, DRIVE green, as an early A500's (later boards: green and amber).
##
## Which port is which to PUAE (joypad_libretro_port): libretro port 0 is the Amiga's
## port 2 (the joystick port) and port 1 its port 1 (the mouse port), so CONTROL PORT 1
## (socket 0) is libretro 1 and CONTROL PORT 2 (socket 1) libretro 0. A mouse is no port
## device on PUAE (mouse_claims_port false: AmigaMouse).
##
## Markers carry the GLB's empties' names at their places: ControlPort1Anchor,
## ControlPort2Anchor, AudioRightAnchor, AudioLeftAnchor, VideoAnchor, DiskDriveAnchor,
## SerialAnchor, ParallelAnchor, PowerAnchor (and DCInPort, SystemPower's), RGBAnchor,
## ExpansionPortAnchor, A501Seat, EjectButtonPivot, TrapdoorPivot, ExpansionCoverPivot,
## FloppySeat; each key's cap is Key_<name> on the empty Key_<name>Pivot at the middle of
## its top, as the GLB's.
class_name RetroSystemModelAmiga500
extends RetroSystemModelC64Wedge

const MM := 0.001
const HALF_W := 0.235
const FRONT_Z := 0.160
## The underside over the feet, the rear block's top, the back's overhang.
const UNDER := 0.003
const BLOCK_TOP := 0.060
const OVERHANG := 0.037
## The side profile, (f behind the front, height), mm.
const PROFILE_MM: Array[Vector2] = [
	Vector2(0.0, 11.0), Vector2(0.0, 18.5), Vector2(1.2, 21.0), Vector2(4.0, 22.74),
	Vector2(148.0, 49.5), Vector2(148.0, 51.0), Vector2(168.0, 52.5), Vector2(176.0, 60.0),
	Vector2(287.0, 60.0), Vector2(306.0, 56.0), Vector2(320.0, 37.0), Vector2(320.0, 3.0),
	Vector2(22.0, 3.0),
]
## The rear block's ends, let in 9 from the case's (the drive's slot is in the right one).
const BLOCK_END := 0.226
const BLOCK_F := 172.0
## The back's port panel: let in 8, between the sill and the overhang's underside.
const PANEL_IN := 8.0
const PANEL_Y := Vector2(4.5, 33.0)
## The deck: 22 high at the front edge's top, rising 0.18581 a unit back (10.5 degrees).
const DECK_Y0 := 22.0
const DECK_TAN := 0.18581

const A500_CASE := Color8(200, 192, 172)
const A500_KEY := Color8(204, 197, 178)
const A500_GRAY_KEY := Color8(175, 168, 149)
const KEY_PLATE := Color8(30, 29, 27)
const PORT_BLACK := Color8(22, 22, 22)
const RCA_RED := Color8(112, 28, 26)
const PORT_METAL := Color8(176, 176, 170)
const FOOT := Color8(176, 170, 152)
const LAMP := Color8(106, 106, 98)
## The DRIVE lamp lit: green, an early A500's (red POWER, green DRIVE; later boards green POWER, amber DRIVE: Retro Isle, the Big Book of Amiga Hardware).
const DRIVE_LED_COLOR := Color(0.1, 1.0, 0.15)
const INK := Color(0.25, 0.24, 0.22)

const A500_PRESS_DIR := Vector3(0.0, -0.98317, -0.18268)
const A500_TRAVEL := 0.0035

## The panel's windows the D-subs and POWER sit in (params.py `panel`/`ports`: 15.5 tall,
## 31 wide for a DE-9 and 53.5 for the others, 2 deep; POWER's 17.5 square, its socket's
## mouth 1.5 in, cut 5 deep so its insert shows; each phono's round boss 12.2, its corners
## filled at the face): [x, width, y, height, depth], mm.
const PORT_WINDOWS := [[133.9, 31.0, 20.4, 15.5, 2.0], [97.0, 31.0, 20.4, 15.5, 2.0], [22.3, 53.5, 20.4, 15.5, 2.0],
	[-35.0, 53.5, 20.4, 15.5, 2.0], [-94.0, 53.5, 20.4, 15.5, 2.0], [-134.7, 17.5, 21.6, 17.5, 5.0],
	[-173.8, 53.5, 20.4, 15.5, 2.0], [73.2, 12.2, 20.4, 12.2, 3.0], [58.0, 12.2, 20.4, 12.2, 3.0], [-208.3, 12.2, 20.4, 12.2, 3.0]]
## The phono jacks' round bosses (params `ports` rca_boss), and how far each stands.
const RCA_BOSS := 12.2
const FLANGE_T_MM := 0.8

## The anchors (README "Empties", mm there): a plug goes in along +Z (into the back).
const CP1 := Vector3(133.9, 20.4, -156.9)
const CP2 := Vector3(97.0, 20.4, -156.9)
const AUDIO_R := Vector3(73.2, 20.4, -152.6)
const AUDIO_L := Vector3(58.0, 20.4, -152.6)
const DISK_DRIVE := Vector3(22.3, 20.4, -157.07)
const SERIAL := Vector3(-35.0, 20.4, -156.9)
const PARALLEL := Vector3(-94.0, 20.4, -157.07)
const POWER := Vector3(-134.7, 21.6, -150.5)
const RGB := Vector3(-173.8, 20.4, -156.9)
const VIDEO := Vector3(-208.3, 20.4, -152.6)
const EXPANSION := Vector3(-226.0, 11.815, 7.5)
const EJECT_AT := Vector3(238.0, 33.55, -116.25)
const TRAPDOOR_AT := Vector3(6.6, 3.0, 66.35)
const EXPANSION_COVER_AT := Vector3(-235.0, 12.25, 7.5)
## The drive's slot in the block's right end: along the case from f 190 to 285, its middle
## 48.4 up, 5 tall.
const SLOT_Z := Vector2(-125.0, -30.0)
const SLOT_Y := 48.4
## A seated disk's middle: in along -X, 70 of its 94 inside the end (24 left out to take
## hold of). The basis's columns: the disk's +X toward the back, its +Y (the shutter) in
## (-X), its +Z (the label) up.
const DISK_BITE := 70.0
const DISK_BASIS := Basis(Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0))
## EJECT pushes a disk back out this far (the A500's spring), along +X.
const EJECT_POP := 0.030
## The trapdoor (the A501's cover): its plate under the bay, x 6.2 to 186.6, z 18.6 to
## 114.1, 2 thick, let into the underside flush (params `trapdoor`).
const TRAPDOOR_X := Vector2(6.2, 186.6)
const TRAPDOOR_Z := Vector2(18.6, 114.1)
## The bay behind it (built in _build_case and _build_bay; a model that brings its own shell
## overrides both and draws none of it): the cover's seat, a recess 2.05 deep the plate's
## size (the 0.05 keeps the ledge off the cover's inside face); above it the pocket, its
## ceiling 19.5 up (the model's 16 deep plus 0.5: the seated card's tray is 19.3 up), its
## walls in 1.0 from the seat's along the front and back and 2.0 at the outer end (the
## ledges the cover rests on), flush with the seat at the inner end, where the card's end
## meets the wall. Its ceiling is the RF shield (a sheet 0.05 proud of it, in METAL).
const BAY_SEAT := 5.05
const COVER_GAP := 0.4
const BAY_TOP := 19.5
const BAY_IN := Vector3(0.0, 2.0, 1.0)
## The 56-pin header (params trapdoor.header): 2 x 28 at 2.54 along the bay's inner side,
## the pins out along +X from its face at x 12.2 (A501Seat, the rows' middle), the body
## 5 deep, 73 long, from 9 up into the shield.
const HEADER_LEN := 73.0
const HEADER_DEPTH := 5.0
const HEADER_Y := Vector2(9.0, 19.55)
## The A501 seated: the zone at the card's foot (its underside's middle, the card lying
## label down so its "underside" faces up), the card's +Z (its edge connector) toward -X
## (the mainboard's connector at the bay's left end), its +X toward the back, its +Y down.
## 19.3 up, not the model's 18.5: the card is 14.2 thick and the cover's inside face 5.0
## up, so at 18.5 its lid stood 0.7 into the cover put back over it; at 19.3 it clears it
## by 0.1 (its receptacle's axis 0.8 over A501Seat's, inside the header's pins still).
const A501_FOOT := Vector3(81.85, 19.3, 66.3)
const A501_BASIS := Basis(Vector3(0, 0, -1), Vector3(0, -1, 0), Vector3(-1, 0, 0))
## The A520 seated on RGB: its foot (the underside's middle: x 1.25, z 1.235 in its own
## frame) where its RGBAnchor (0, 14, 66.87) lands on the RGB socket's mouth, unturned.
const A520_RGB_ANCHOR := Vector3(0.0, 14.0, 66.87)
const A520_FOOT := Vector3(1.25, 0.0, 1.235)

## CAPS LOCK's code (PUAE's toggle), and its lamp.
const TOGGLES: Array[int] = [AmigaKeycaps.CAPS_LOCK]

const KEYS_A500: Array = [
	["Esc", "Esc", 27, Vector3(-0.213741, 0.056153, 0.023271), 1.0, 1.0, true, false],
	["F1", "F1", 282, Vector3(-0.182785, 0.056153, 0.023271), 1.25, 1.0, true, false],
	["F2", "F2", 283, Vector3(-0.158972, 0.056153, 0.023271), 1.25, 1.0, true, false],
	["F3", "F3", 284, Vector3(-0.135160, 0.056153, 0.023271), 1.25, 1.0, true, false],
	["F4", "F4", 285, Vector3(-0.111347, 0.056153, 0.023271), 1.25, 1.0, true, false],
	["F5", "F5", 286, Vector3(-0.087535, 0.056153, 0.023271), 1.25, 1.0, true, false],
	["F6", "F6", 287, Vector3(-0.052768, 0.056153, 0.023271), 1.25, 1.0, true, false],
	["F7", "F7", 288, Vector3(-0.028956, 0.056153, 0.023271), 1.25, 1.0, true, false],
	["F8", "F8", 289, Vector3(-0.005143, 0.056153, 0.023271), 1.25, 1.0, true, false],
	["F9", "F9", 290, Vector3(0.018669, 0.056153, 0.023271), 1.25, 1.0, true, false],
	["F10", "F10", 291, Vector3(0.042482, 0.056153, 0.023271), 1.25, 1.0, true, false],
	["Grave", "~\n`", 96, Vector3(-0.207073, 0.050174, 0.052161), 1.5, 1.0, true, false],
	["1", "!\n1", 49, Vector3(-0.183261, 0.050174, 0.052161), 1.0, 1.0, false, false],
	["2", "@\n2", 50, Vector3(-0.164211, 0.050174, 0.052161), 1.0, 1.0, false, false],
	["3", "#\n3", 51, Vector3(-0.145161, 0.050174, 0.052161), 1.0, 1.0, false, false],
	["4", "$\n4", 52, Vector3(-0.126111, 0.050174, 0.052161), 1.0, 1.0, false, false],
	["5", "%\n5", 53, Vector3(-0.107061, 0.050174, 0.052161), 1.0, 1.0, false, false],
	["6", "^\n6", 54, Vector3(-0.088011, 0.050174, 0.052161), 1.0, 1.0, false, false],
	["7", "&\n7", 55, Vector3(-0.068961, 0.050174, 0.052161), 1.0, 1.0, false, false],
	["8", "*\n8", 56, Vector3(-0.049911, 0.050174, 0.052161), 1.0, 1.0, false, false],
	["9", "(\n9", 57, Vector3(-0.030861, 0.050174, 0.052161), 1.0, 1.0, false, false],
	["0", ")\n0", 48, Vector3(-0.011811, 0.050174, 0.052161), 1.0, 1.0, false, false],
	["Minus", "_\n-", 45, Vector3(0.007239, 0.050174, 0.052161), 1.0, 1.0, false, false],
	["Equals", "+\n=", 61, Vector3(0.026289, 0.050174, 0.052161), 1.0, 1.0, false, false],
	["Backslash", "|\n\\", 92, Vector3(0.045339, 0.050174, 0.052161), 1.0, 1.0, false, false],
	["Backspace", "<-", 8, Vector3(0.064389, 0.050174, 0.052161), 1.0, 1.0, true, false],
	["Del", "Del", 127, Vector3(0.096774, 0.050174, 0.052161), 1.5, 1.0, true, false],
	["Help", "Help", 277, Vector3(0.125349, 0.050174, 0.052161), 1.5, 1.0, true, false],
	["KPLeftParen", "(", 278, Vector3(0.159639, 0.050174, 0.052161), 1.0, 1.0, true, false],
	["KPRightParen", ")", 279, Vector3(0.178689, 0.050174, 0.052161), 1.0, 1.0, true, false],
	["KPSlash", "/", 267, Vector3(0.197739, 0.050174, 0.052161), 1.0, 1.0, true, false],
	["KPAsterisk", "*", 268, Vector3(0.216789, 0.050174, 0.052161), 1.0, 1.0, true, false],
	["Tab", "Tab", 9, Vector3(-0.201739, 0.045661, 0.070979), 2.06, 1.0, true, false],
	["Q", "Q", 113, Vector3(-0.172593, 0.045661, 0.070979), 1.0, 1.0, false, false],
	["W", "W", 119, Vector3(-0.153543, 0.045661, 0.070979), 1.0, 1.0, false, false],
	["E", "E", 101, Vector3(-0.134493, 0.045661, 0.070979), 1.0, 1.0, false, false],
	["R", "R", 114, Vector3(-0.115443, 0.045661, 0.070979), 1.0, 1.0, false, false],
	["T", "T", 116, Vector3(-0.096393, 0.045661, 0.070979), 1.0, 1.0, false, false],
	["Y", "Y", 121, Vector3(-0.077343, 0.045661, 0.070979), 1.0, 1.0, false, false],
	["U", "U", 117, Vector3(-0.058293, 0.045661, 0.070979), 1.0, 1.0, false, false],
	["I", "I", 105, Vector3(-0.039243, 0.045661, 0.070979), 1.0, 1.0, false, false],
	["O", "O", 111, Vector3(-0.020193, 0.045661, 0.070979), 1.0, 1.0, false, false],
	["P", "P", 112, Vector3(-0.001143, 0.045661, 0.070979), 1.0, 1.0, false, false],
	["LeftBracket", "{\n[", 91, Vector3(0.017907, 0.045661, 0.070979), 1.0, 1.0, false, false],
	["RightBracket", "}\n]", 93, Vector3(0.036957, 0.045661, 0.070979), 1.0, 1.0, false, false],
	["KP7", "7", 263, Vector3(0.159639, 0.045661, 0.070979), 1.0, 1.0, false, false],
	["KP8", "8", 264, Vector3(0.178689, 0.045661, 0.070979), 1.0, 1.0, false, false],
	["KP9", "9", 265, Vector3(0.197739, 0.045661, 0.070979), 1.0, 1.0, false, false],
	["KPMinus", "-", 269, Vector3(0.216789, 0.045661, 0.070979), 1.0, 1.0, true, false],
	["Ctrl", "Ctrl", 306, Vector3(-0.207931, 0.041522, 0.089969), 1.25, 1.0, true, false],
	["CapsLock", "Caps\nLock", 301, Vector3(-0.186499, 0.041522, 0.089969), 1.0, 1.0, true, true],
	["A", "A", 97, Vector3(-0.167450, 0.041522, 0.089969), 1.0, 1.0, false, false],
	["S", "S", 115, Vector3(-0.148399, 0.041522, 0.089969), 1.0, 1.0, false, false],
	["D", "D", 100, Vector3(-0.129349, 0.041522, 0.089969), 1.0, 1.0, false, false],
	["F", "F", 102, Vector3(-0.110299, 0.041522, 0.089969), 1.0, 1.0, false, false],
	["G", "G", 103, Vector3(-0.091249, 0.041522, 0.089969), 1.0, 1.0, false, false],
	["H", "H", 104, Vector3(-0.072199, 0.041522, 0.089969), 1.0, 1.0, false, false],
	["J", "J", 106, Vector3(-0.053149, 0.041522, 0.089969), 1.0, 1.0, false, false],
	["K", "K", 107, Vector3(-0.034099, 0.041522, 0.089969), 1.0, 1.0, false, false],
	["L", "L", 108, Vector3(-0.015049, 0.041522, 0.089969), 1.0, 1.0, false, false],
	["Semicolon", ":\n;", 59, Vector3(0.004001, 0.041522, 0.089969), 1.0, 1.0, false, false],
	["Apostrophe", "\"\n'", 39, Vector3(0.023051, 0.041522, 0.089969), 1.0, 1.0, false, false],
	["Up", "^", 273, Vector3(0.111062, 0.041522, 0.089969), 1.0, 1.0, false, false],
	["KP4", "4", 260, Vector3(0.159639, 0.041522, 0.089969), 1.0, 1.0, false, false],
	["KP5", "5", 261, Vector3(0.178689, 0.041522, 0.089969), 1.0, 1.0, false, false],
	["KP6", "6", 262, Vector3(0.197739, 0.041522, 0.089969), 1.0, 1.0, false, false],
	["KPPlus", "+", 270, Vector3(0.216789, 0.041522, 0.089969), 1.0, 1.0, true, false],
	["LShift", "Shift", 304, Vector3(-0.192595, 0.038066, 0.108569), 2.72, 1.0, true, false],
	["Z", "Z", 122, Vector3(-0.157162, 0.038066, 0.108569), 1.0, 1.0, false, false],
	["X", "X", 120, Vector3(-0.138112, 0.038066, 0.108569), 1.0, 1.0, false, false],
	["C", "C", 99, Vector3(-0.119062, 0.038066, 0.108569), 1.0, 1.0, false, false],
	["V", "V", 118, Vector3(-0.100012, 0.038066, 0.108569), 1.0, 1.0, false, false],
	["B", "B", 98, Vector3(-0.080962, 0.038066, 0.108569), 1.0, 1.0, false, false],
	["N", "N", 110, Vector3(-0.061912, 0.038066, 0.108569), 1.0, 1.0, false, false],
	["M", "M", 109, Vector3(-0.042862, 0.038066, 0.108569), 1.0, 1.0, false, false],
	["Comma", "<\n,", 44, Vector3(-0.023812, 0.038066, 0.108569), 1.0, 1.0, false, false],
	["Period", ">\n.", 46, Vector3(-0.004762, 0.038066, 0.108569), 1.0, 1.0, false, false],
	["Slash", "?\n/", 47, Vector3(0.014288, 0.038066, 0.108569), 1.0, 1.0, false, false],
	["RShift", "Shift", 303, Vector3(0.048101, 0.038066, 0.108569), 2.55, 1.0, true, false],
	["Left", "<", 276, Vector3(0.092011, 0.038066, 0.108569), 1.0, 1.0, false, false],
	["Down", "v", 274, Vector3(0.111062, 0.038066, 0.108569), 1.0, 1.0, false, false],
	["Right", ">", 275, Vector3(0.130112, 0.038066, 0.108569), 1.0, 1.0, false, false],
	["KP1", "1", 257, Vector3(0.159639, 0.038066, 0.108569), 1.0, 1.0, false, false],
	["KP2", "2", 258, Vector3(0.178689, 0.038066, 0.108569), 1.0, 1.0, false, false],
	["KP3", "3", 259, Vector3(0.197739, 0.038066, 0.108569), 1.0, 1.0, false, false],
	["LAlt", "Alt", 308, Vector3(-0.192786, 0.033656, 0.127923), 1.25, 1.0, true, false],
	["LAmiga", "A", 311, Vector3(-0.168974, 0.033656, 0.127923), 1.25, 1.0, true, false],
	["Space", "", 32, Vector3(-0.072533, 0.033656, 0.127923), 8.875, 1.0, false, false],
	["RAmiga", "A", 312, Vector3(0.023908, 0.033656, 0.127923), 1.25, 1.0, true, false],
	["RAlt", "Alt", 307, Vector3(0.047720, 0.033656, 0.127923), 1.25, 1.0, true, false],
	["KP0", "0", 256, Vector3(0.169164, 0.033656, 0.127923), 2.0, 1.0, false, false],
	["KPPeriod", ".", 266, Vector3(0.197739, 0.033656, 0.127923), 1.0, 1.0, false, false],
	["KPEnter", "Enter", 271, Vector3(0.216789, 0.036296, 0.118094), 1.0, 2.0, true, false],
	["Return", "Return", 13, Vector3(0.053245, 0.043891, 0.080504), 2.17, 2.0, true, false],
]

var _toggled: Dictionary = {}
var _caps_led: MeshInstance3D = null
var _eject_cap: MeshInstance3D = null
var _lamp_frame: MeshInstance3D = null
## The left edge of the word POWER beside the lamp, and a little over (m).
const POWER_WORD_LEFT := 0.187


func _init() -> void:
	hw = HALF_W
	hd = FRONT_Z
	floor_h = UNDER
	seam = PANEL_Y.y * MM
	band_top = BLOCK_TOP
	case_color = A500_CASE
	port_anchors = [CP1 * MM, CP2 * MM]
	power_anchor = POWER * MM
	av_anchor = VIDEO * MM
	press_dir = A500_PRESS_DIR
	keys = []
	key_meta = &"amiga_key"
	log_tag = "Amiga500"
	led_at = Vector3(211.3, deck_y(141.5), FRONT_Z * 1000.0 - 141.5) * MM
	led_lit = 1.6


## The deck's height (mm) `f` mm behind the front.
static func deck_y(f: float) -> float:
	return DECK_Y0 + DECK_TAN * f


func top_at(z: float) -> float:
	var f := (FRONT_Z - z) / MM
	return (deck_y(f) if f <= 148.0 else BLOCK_TOP / MM) * MM


func press() -> Vector3:
	return press_dir.normalized() * A500_TRAVEL


## The keyboard's table (AmigaKeycaps' rows).
func key_rows() -> Array:
	return KEYS_A500


## The caps' colors: the light ones, the gray ones.
func key_colors() -> Array[Color]:
	return [A500_KEY, A500_GRAY_KEY]


## The deck under a key at z `z` (mm), and its slope: where the wells' dark plate lies.
func deck_under(z: float) -> float:
	return deck_y(FRONT_Z / MM - z)


func deck_tan() -> float:
	return DECK_TAN


## The Amiga this is to PUAE (ForcedCoreOptions.puae_machine).
func amiga_machine() -> String:
	return "a500"


# --- the case -------------------------------------------------------------------

func _profile(cuts_mm: Array) -> Array:
	var pts := PackedVector2Array()
	for q: Vector2 in PROFILE_MM:
		pts.append(q * MM)
	var out: Array = [pts]
	for cut: PackedVector2Array in cuts_mm:
		var scaled := PackedVector2Array()
		for q in cut:
			scaled.append(q * MM)
		var next: Array = []
		for piece: PackedVector2Array in out:
			next.append_array(Geometry2D.clip_polygons(piece, scaled))
		out = next
	return out


func _slab(st: SurfaceTool, x0: float, x1: float, cuts_mm: Array) -> void:
	for piece: PackedVector2Array in _profile(cuts_mm):
		var pts: Array[Vector2] = []
		for p in piece:
			pts.append(p)
		_prism(st, pts, x0, x1)


func _build_case() -> void:
	var b := {}
	var shell := _st(b, case_color)
	var end_cut := PackedVector2Array([Vector2(BLOCK_F, OVERHANG / MM), Vector2(330.0, OVERHANG / MM),
		Vector2(330.0, 80.0), Vector2(BLOCK_F, 80.0)])
	var panel_cut := PackedVector2Array([Vector2(320.0 - PANEL_IN, PANEL_Y.x), Vector2(330.0, PANEL_Y.x),
		Vector2(330.0, PANEL_Y.y), Vector2(320.0 - PANEL_IN, PANEL_Y.y)])
	_slab(shell, -HALF_W, -BLOCK_END, [end_cut, panel_cut])
	# The panel's windows (params `ports`): each D-sub's 2 deep, POWER's 1.6.
	var windows: Array = []
	for w: Array in PORT_WINDOWS:
		var cut := PackedVector2Array([Vector2(320.0 - PANEL_IN - float(w[4]), float(w[2]) - float(w[3]) * 0.5),
			Vector2(330.0, float(w[2]) - float(w[3]) * 0.5), Vector2(330.0, float(w[2]) + float(w[3]) * 0.5),
			Vector2(320.0 - PANEL_IN - float(w[4]), float(w[2]) + float(w[3]) * 0.5)])
		windows.append([(float(w[0]) - float(w[1]) * 0.5) * MM, (float(w[0]) + float(w[1]) * 0.5) * MM, cut])
	windows.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
	for piece: Array in _window_slabs(-BLOCK_END, BLOCK_END, windows):
		for part: Array in _bay_slabs(float(piece[0]), float(piece[1])):
			var cuts: Array = [panel_cut]
			cuts.append_array(piece[2])
			cuts.append_array(part[2])
			_slab(shell, float(part[0]), float(part[1]), cuts)
	_slab(shell, BLOCK_END, HALF_W, [end_cut, panel_cut])
	# The four feet: pads at the corners, under the underside.
	var feet := _st(b, FOOT)
	for at: Vector2 in [Vector2(-0.205, 0.135), Vector2(0.205, 0.135), Vector2(-0.205, -0.135), Vector2(0.205, -0.135)]:
		_tube(feet, Vector3(at.x, 0.0, at.y), Vector3.UP, 0.007, UNDER, 12)
	_commit(b, "Case")


## [x0, x1] (m) cut where the trapdoor's bay starts and ends: [[a, b, the bay's profile cuts
## over it]] -- the cover's seat over the whole plate, the pocket over all but the outer
## ledge. Cuts start under the underside, so each is a notch, never a hole.
func _bay_slabs(x0: float, x1: float) -> Array:
	var seat_f := Vector2(FRONT_Z / MM - TRAPDOOR_Z.y, FRONT_Z / MM - TRAPDOOR_Z.x)
	var seat := PackedVector2Array([Vector2(seat_f.x, 0.0), Vector2(seat_f.y, 0.0), Vector2(seat_f.y, BAY_SEAT),
		Vector2(seat_f.x, BAY_SEAT)])
	var pf := Vector2(seat_f.x + BAY_IN.z, seat_f.y - BAY_IN.z)
	var pocket := PackedVector2Array([Vector2(pf.x, 0.0), Vector2(pf.y, 0.0), Vector2(pf.y, BAY_TOP), Vector2(pf.x, BAY_TOP)])
	var spans := [[-INF, TRAPDOOR_X.x, []], [TRAPDOOR_X.x, TRAPDOOR_X.y - BAY_IN.y, [seat, pocket]],
		[TRAPDOOR_X.y - BAY_IN.y, TRAPDOOR_X.y, [seat]], [TRAPDOOR_X.y, INF, []]]
	var out: Array = []
	for span: Array in spans:
		var a := maxf(x0, float(span[0]) * MM)
		var c := minf(x1, float(span[1]) * MM)
		if c - a > 1e-7:
			out.append([a, c, span[2]])
	return out


# --- the details ------------------------------------------------------------------

func _build_details() -> void:
	var b := {}
	var black := _st(b, PORT_BLACK)
	var groove := _st(b, Color8(150, 143, 126))
	var cavity := _st(b, Color(0.02, 0.02, 0.02))
	var tilt := Basis(Vector3.RIGHT, atan(DECK_TAN))
	# The ribs down the rear slope and the eight vent slots on the block's top.
	for i in 9:
		var f := 289.0 + 2.0 * float(i)
		var y := 60.0 - (f - 287.0) * (4.0 / 19.0)
		_box(groove, Vector3(-BLOCK_END + 0.004, y * MM - 0.0004, (FRONT_Z / MM - f - 0.5) * MM),
			Vector3(BLOCK_END - 0.004, y * MM + 0.0002, (FRONT_Z / MM - f + 0.5) * MM))
	for i in 8:
		var f := 233.6 + 6.26 * float(i)
		_box(cavity, Vector3(-0.226, BLOCK_TOP - 0.0002, (FRONT_Z / MM - f - 1.3) * MM),
			Vector3(0.218, BLOCK_TOP + 0.0002, (FRONT_Z / MM - f + 1.3) * MM))
	_build_ports(b)
	# The drive's slot in the right end and EJECT's well under it.
	var sx := BLOCK_END + 0.00002
	_box(black, Vector3(sx - 0.0001, (SLOT_Y - 4.0) * MM, SLOT_Z.x * MM - 0.002), Vector3(sx + 0.0001, (SLOT_Y + 4.0) * MM, SLOT_Z.y * MM + 0.002))
	_box(cavity, Vector3(sx, (SLOT_Y - 2.5) * MM, SLOT_Z.x * MM), Vector3(sx + 0.0002, (SLOT_Y + 2.5) * MM, SLOT_Z.y * MM))
	# The expansion cover's seam in the left end (the trapdoor's is its seat's edge).
	_box(groove, Vector3(-HALF_W - 0.0002, 0.0045, (EXPANSION_COVER_AT.z - 67.5) * MM), Vector3(-HALF_W - 0.0001, 0.020, (EXPANSION_COVER_AT.z + 67.5) * MM))
	_commit(b, "Details", {PORT_METAL.to_html(): 0.4})
	_build_bay()
	# The lamps on the deck: POWER (the machine's lamp, and its POWER button) and DRIVE.
	var lens := MeshInstance3D.new()
	lens.name = "PowerLed"
	var window := BoxMesh.new()
	window.size = Vector3(0.0156, 0.0004, 0.0022)
	lens.mesh = window
	lens.set_surface_override_material(0, _mat(LAMP, 0.15))
	add_child(lens)
	lens.transform = Transform3D(tilt, led_at + tilt * Vector3(0.0, 0.0002, 0.0))
	_power_light_mesh = lens
	prep_power_light(LED_COLOR, LED_GLOW_COLOR, led_glow_energy(), led_lit)
	lift_power_glow(tilt * Vector3.UP)
	_lamp_frame = MeshInstance3D.new()
	_lamp_frame.name = "PowerLampFrame"
	var frame := BoxMesh.new()
	frame.size = Vector3(0.0176, 0.0002, 0.0040)
	_lamp_frame.mesh = frame
	_lamp_frame.set_surface_override_material(0, _mat(KEY_PLATE, 0.5))
	add_child(_lamp_frame)
	_lamp_frame.transform = Transform3D(tilt, led_at)
	build_drive_lamp(0.0002)
	# EJECT, under the slot: a cap standing 3 out of the right end.
	_eject_cap = MeshInstance3D.new()
	_eject_cap.name = "EjectButton"
	var cap := BoxMesh.new()
	cap.size = Vector3(0.006, 0.006, 0.012)
	_eject_cap.mesh = cap
	_eject_cap.set_surface_override_material(0, _mat(A500_GRAY_KEY, 0.45))
	add_child(_eject_cap)
	_eject_cap.position = EJECT_AT * MM + Vector3(-0.003, 0.0, 0.0)
	# The printing: the name on the block, the C= badge, POWER and DRIVE beside the lamps.
	var flat := Basis(Vector3.RIGHT, -PI * 0.5)
	_print("Badge", "AMIGA 500", Vector3(0.168, BLOCK_TOP + 0.0003, FRONT_Z - 0.2015), flat, 0.012, Color(0.18, 0.17, 0.16))
	var badge := MeshInstance3D.new()
	badge.name = "CommodoreBadge"
	var plate_mesh := BoxMesh.new()
	plate_mesh.size = Vector3(0.0146, 0.0004, 0.0146)
	badge.mesh = plate_mesh
	badge.set_surface_override_material(0, _mat(Color8(60, 60, 64), 0.4))
	add_child(badge)
	var badge_f := 162.0
	var band_y := 51.0 + (badge_f - 148.0) * (1.5 / 20.0)
	badge.position = Vector3(0.213, band_y * MM + 0.0002, FRONT_Z - badge_f * MM)
	_print("BadgeMark", "C=", badge.position + Vector3(0, 0.0003, 0), flat, 0.007, Color(0.85, 0.85, 0.88))
	for row: Array in [["POWER", 141.5], ["DRIVE", 133.4]]:
		var f := float(row[1])
		_print("Legend_" + str(row[0]), str(row[0]), Vector3(0.193, deck_y(f) * MM + 0.0003, FRONT_Z - f * MM),
			tilt * flat, 0.0022, INK)
	_build_markers()


## What is in the trapdoor's bay (its pocket is the case's, _build_case): the RF shield over
## its ceiling with two of its screws past the card's end, the 56-pin header on the inner
## wall (ConnectorShapes.pin_header), and the latch's catch on the outer wall that the
## cover's tab (its finger notch's end) snaps under. Clear of the seated card (x 6.2 to
## 157.5, 4.5 up from the cover to 19.3), but the header, whose pins go into its receptacle.
func _build_bay() -> void:
	var b := {}
	var shield := _st(b, METAL)
	var plastic := _st(b, case_color)
	var screw := _st(b, PORT_METAL)
	var black := _st(b, PORT_BLACK)
	var z0 := TRAPDOOR_Z.x + BAY_IN.z
	var z1 := TRAPDOOR_Z.y - BAY_IN.z
	var x1 := TRAPDOOR_X.y - BAY_IN.y
	# The shield: a sheet 0.05 under the ceiling, its edges 0.05 into the pocket's walls.
	_box(shield, Vector3(TRAPDOOR_X.x - 0.05, BAY_TOP - 0.05, z0 - 0.05) * MM, Vector3(x1 + 0.05, BAY_TOP + 0.1, z1 + 0.05) * MM)
	for z: float in [z0 + 14.0, z1 - 14.0]:
		_tube(screw, Vector3(172.0, BAY_TOP - 0.05, z) * MM, Vector3.DOWN, 2.6 * MM, 0.9 * MM, 12)
		_box(black, Vector3(170.4, BAY_TOP - 1.0, z - 0.3) * MM, Vector3(173.6, BAY_TOP - 0.9, z + 0.3) * MM)
	# The latch's catch: a block on the outer wall, the finger notch's width (f 85 to 102).
	var cf := Vector2(FRONT_Z / MM - 102.0, FRONT_Z / MM - 85.0)
	_box(plastic, Vector3(x1 - 3.0, BAY_SEAT + 0.4, cf.x) * MM, Vector3(x1 + 0.1, BAY_SEAT + 3.4, cf.y) * MM)
	# The header: its face at A501Seat looking along +X, the rows along Z, +Y up.
	var seat := Vector3(12.2, 12.0, 66.3)
	var s := _connector_sink(b, Transform3D(Basis(Vector3(0, 0, -1), Vector3.UP, Vector3.RIGHT), seat * MM),
		{"core": PORT_BLACK, "gold": GOLD})
	ConnectorShapes.pin_header(s, 2, 28, 2.54, Rect2(-HEADER_LEN * 0.5, HEADER_Y.x - seat.y, HEADER_LEN, HEADER_Y.y - HEADER_Y.x),
		HEADER_DEPTH)
	_commit(b, "TrapdoorBay", {METAL.to_html(): 0.45, PORT_METAL.to_html(): 0.4, GOLD.to_html(): 0.3})
	print("[%s] built the trapdoor's bay: %d tris in the header" % [log_tag, s.tris])


## The back's sockets (commodore/amiga/common/amiga_ports.py through ConnectorShapes), each
## mouth on its anchor: the D-subs on their flanges at their windows' floors (2 in: the
## flange's front 2.8 in), the phono jacks on their round bosses, POWER's square DIN.
func _build_ports(b: Dictionary) -> void:
	_build_sockets(b, -FRONT_Z / MM + PANEL_IN, [[CP1, "E", true, false], [CP2, "E", true, false], [DISK_DRIVE, "B23", false, true],
		[SERIAL, "B", true, true], [PARALLEL, "B", false, true], [RGB, "B23", true, true]],
		[[AUDIO_R, RCA_RED], [AUDIO_L, RCA_RED], [VIDEO, RCA_RED]], POWER)


## The sockets of a wedge Amiga's back (the A1200's too): `panel` the port wall's z (mm); `dsubs` [mouth, shell, male, wide];
## `phonos` [tip, insulator color]; `power` the square DIN's mouth.
func _build_sockets(b: Dictionary, panel: float, dsubs: Array, phonos: Array, power: Vector3) -> void:
	var roles := {"metal": PORT_METAL, "core": PORT_BLACK, "cavity": Color(0.02, 0.02, 0.02), "insulator": RCA_RED,
		"boss": Color8(190, 182, 162), "shell": case_color}
	var flange_front := panel + 2.0 - FLANGE_T_MM
	for row: Array in dsubs:
		var at: Vector3 = row[0]
		var s := _connector_sink(b, _rear_frame(at * MM), roles)
		ConnectorShapes.dsub_socket(s, row[1], row[2], at.z - flange_front, row[3])
	for row: Array in phonos:
		var at: Vector3 = row[0]
		var own := roles.duplicate()
		own["insulator"] = row[1]
		var s := _connector_sink(b, _rear_frame(at * MM), own)
		var face := -(panel - at.z)
		# The round boss sunk 1.0 into the panel, the barrel standing 1.6 out of its floor to
		# the tip (amiga_ports.rca_jack's RCA_PROUD), the red insulator 0.8 under the tip.
		ConnectorShapes.square_to_circle(s, "shell", RCA_BOSS, RCA_BOSS * 0.5, face)
		ConnectorShapes.walls(s, "shell", ConnectorShapes.circle(RCA_BOSS * 0.5, 16), -1.6, face, true)
		ConnectorShapes.band(s, "boss", ConnectorShapes.circle(RCA_BOSS * 0.5, 16), ConnectorShapes.circle(4.15, 16), -1.6)
		ConnectorShapes.rca_jack(s, 1.6, 5.6, 2.5)
	var ps := _connector_sink(b, _rear_frame(power * MM), roles)
	ConnectorShapes.square_din_socket(ps, 3.4)
	print("[%s] built its ports' sockets" % log_tag)


func _build_markers() -> void:
	var dc := Marker3D.new()
	dc.name = "DCInPort"
	# The square DIN is in the back's recessed panel, inside the body's outline: it looks
	# straight out of the back.
	dc.set_meta(&"out", Vector3.FORWARD)
	add_child(dc)
	dc.position = POWER * MM
	var marks: Array = [["ControlPort1Anchor", CP1], ["ControlPort2Anchor", CP2],
		["AudioRightAnchor", AUDIO_R], ["AudioLeftAnchor", AUDIO_L], ["VideoAnchor", VIDEO],
		["DiskDriveAnchor", DISK_DRIVE], ["SerialAnchor", SERIAL], ["ParallelAnchor", PARALLEL],
		["PowerAnchor", POWER], ["RGBAnchor", RGB], ["ExpansionPortAnchor", EXPANSION],
		["A501Seat", Vector3(12.2, 12.0, 66.3)], ["EjectButtonPivot", EJECT_AT], ["TrapdoorPivot", TRAPDOOR_AT],
		["ExpansionCoverPivot", EXPANSION_COVER_AT]]
	for pair: Array in marks:
		var m := Marker3D.new()
		m.name = str(pair[0])
		add_child(m)
		m.position = (pair[1] as Vector3) * MM
	var seat := Marker3D.new()
	seat.name = "FloppySeat"
	add_child(seat)
	seat.transform = Transform3D(DISK_BASIS, Vector3(BLOCK_END + (47.0 - DISK_BITE) * MM, SLOT_Y * MM, (SLOT_Z.x + SLOT_Z.y) * 0.5 * MM))


# --- the keyboard -------------------------------------------------------------------

## Each cap Key_<name> on its empty Key_<name>Pivot (the GLB's), light with dark legends,
## the gray ones (the function row, the modifiers) a shade darker.
func _build_keyboard() -> void:
	var holder := Node3D.new()
	holder.name = "Keys"
	add_child(holder)
	var basis := AmigaKeycaps.cap_basis(press_dir)
	var meshes := {}
	for row: Array in key_rows():
		var key_name := str(row[0])
		var units := float(row[4])
		var depth := float(row[5])
		var upper := float(AmigaKeycaps.RETURN_UPPER_U[amiga_machine()]) if key_name == "Return" else 0.0
		var mesh_key := "%s|%s|%s" % [units, depth, upper]
		if not meshes.has(mesh_key):
			meshes[mesh_key] = AmigaKeycaps.cap_mesh(units, depth, upper)
		var pivot := Node3D.new()
		pivot.name = "Key_%sPivot" % key_name
		holder.add_child(pivot)
		pivot.position = row[3]
		var cap := MeshInstance3D.new()
		cap.name = "Key_%s" % key_name
		cap.mesh = meshes[mesh_key]
		cap.material_override = AmigaKeycaps.material(key_colors()[1 if bool(row[6]) else 0], 0.62)
		pivot.add_child(cap)
		cap.transform = Transform3D(basis, Vector3.ZERO)
		var legend := str(row[1])
		if not legend.is_empty():
			var label := AmigaKeycaps.legend(legend, minf(units, upper) if upper > 0.0 else units, depth, AmigaKeycaps.LEGEND_DARK)
			if upper > 0.0:
				label.position += AmigaKeycaps.return_legend_at(units, depth, upper)
			cap.add_child(label)
		if bool(row[7]):
			_caps_led = AmigaKeycaps.caps_led(depth)
			cap.add_child(_caps_led)
		var code := int(row[2])
		_caps[code] = [cap, cap.position]
		if TOGGLES.has(code):
			_toggled[code] = false
		_add_key(cap, code, units)
		var key: VRButton = _keys[_keys.size() - 1]
		key.transform = Transform3D(basis, row[3])
		var col := key.get_node("CollisionShape3D") as CollisionShape3D
		var footprint := AmigaKeycaps.base_size(units, depth)
		(col.shape as BoxShape3D).size = Vector3(footprint.x - 0.002, 0.006, footprint.y - 0.002)
	_build_wells()
	print("[%s] keyboard: %d keys wired, %d toggling" % [log_tag, _caps.size(), _toggled.size()])


## The wells the keys stand in: the model's dark plate shows only round each function
## group (shell.py cuts a well per group into the deck), so each cap gets a dark pad its
## base plus the pitch's gap, flat on the deck. Neighbours in a group overlap into one
## floor; the deck between groups stays the case's colour.
func _build_wells() -> void:
	var b := {}
	var plate := _st(b, KEY_PLATE)
	var tilt := Basis(Vector3.RIGHT, atan(deck_tan()))
	var pad := 0.0013
	for row: Array in key_rows():
		var at: Vector3 = row[3]
		var footprint := AmigaKeycaps.base_size(float(row[4]), float(row[5]))
		var mid := Vector3(at.x, (deck_under(at.z / MM) + 0.15) * MM, at.z)
		_box_turned(plate, mid, Vector3(footprint.x + pad, 0.0006, footprint.y + pad), tilt)
	_commit(b, "KeyWells")


## To the machine. CAPS LOCK's cap is not moved here: it moves on the core's word that the
## key went down (on_core_key), which is also how a physical keyboard's CAPS moves it.
func _send(code: int, down: bool) -> void:
	if not TOGGLES.has(code):
		_show_key(code, down)
	if _host != null and is_instance_valid(_host) and _host.has_method("_core_key"):
		_host.call("_core_key", code, down)


## CAPS LOCK flips on each key-down (its cap down and its lamp lit while on); every other
## key is the wedge's.
func on_core_key(retrok: int, down: bool) -> void:
	if TOGGLES.has(retrok):
		if down:
			var on := not bool(_toggled.get(retrok, false))
			_toggled[retrok] = on
			_show_key(retrok, on)
			AmigaKeycaps.set_caps_led(_caps_led, on)
		return
	super(retrok, down)


## Whether CAPS LOCK is down on the case now.
func is_toggled(code: int) -> bool:
	return bool(_toggled.get(code, false))


## Off, CAPS LOCK comes back up with every other key: PUAE starts with it off.
func on_power_off() -> void:
	super()
	for code: int in _toggled.keys():
		_toggled[code] = false
		_show_key(code, false)
	AmigaKeycaps.set_caps_led(_caps_led, false)


## The DRIVE lamp, a lens `proud` over the deck right of POWER: lit by PUAE while DF0:'s
## motor runs (its LED interface, PUAE_LED_DF0). A model's own case (xenu.amiga500)
## calls it too, over its window.
func build_drive_lamp(proud: float) -> MeshInstance3D:
	var tilt := Basis(Vector3.RIGHT, atan(DECK_TAN))
	var drive := MeshInstance3D.new()
	drive.name = "DriveLed"
	var window := BoxMesh.new()
	window.size = Vector3(0.0156, 0.0004, 0.0022)
	drive.mesh = window
	drive.set_surface_override_material(0, _mat(LAMP, 0.15))
	add_child(drive)
	var drive_at := Vector3(211.3, deck_y(133.4), FRONT_Z / MM - 133.4) * MM
	drive.transform = Transform3D(tilt, drive_at + tilt * Vector3(0.0, proud, 0.0))
	drive_light_led = PUAE_LED_DF0
	prep_drive_light(drive, DRIVE_LED_COLOR, led_lit)
	return drive


# --- the buttons ------------------------------------------------------------------

## POWER is the POWER lamp's window (the real A500 has no switch, nor has its supply); EJECT is the
## drive's button under the slot; there is no RESET (CTRL + both Amiga keys, on the keys).
func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	if reset_btn != null:
		reset_btn.set_active(false)
	if power_btn != null and _lamp_frame != null:
		power_btn.depress_depth = 0.0005
		power_btn.set_latched_pressed(false)
		power_btn.transform = _lamp_frame.transform
		power_btn.set_button_mesh(_lamp_frame)
		power_btn.depress_axis = Vector3.DOWN
		_fit_power_box(power_btn)
	if eject_btn != null and _eject_cap != null:
		eject_btn.set_active(true)
		eject_btn.depress_depth = 0.003
		eject_btn.set_latched_pressed(false)
		eject_btn.position = _eject_cap.position
		eject_btn.set_button_mesh(_eject_cap)
		eject_btn.depress_axis = Vector3.LEFT
	for btn: VRButton in [power_btn, reset_btn, eject_btn]:
		if btn == null:
			continue
		var lbl := btn.get_node_or_null("ButtonLabel") as Label3D
		if lbl != null:
			lbl.hide()


## The button's box over the word POWER too, printed left of the lamp: the scene's own ended at the lamp's edge, and
## aimed at the word the desktop pointer took the computer.
func _fit_power_box(power_btn: VRButton) -> void:
	var col := power_btn.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col == null or not (col.shape is BoxShape3D):
		push_warning("[%s] the POWER button has no box to fit" % log_tag)
		return
	var size := (col.shape as BoxShape3D).size
	var left := _power_word_left() - led_at.x
	var right := size.x * 0.5
	var box := BoxShape3D.new()
	box.size = Vector3(right - left, size.y, size.z)
	col.shape = box
	col.position = Vector3((left + right) * 0.5, 0.0, 0.0)


func _power_word_left() -> float:
	return POWER_WORD_LEFT


# --- the drive ----------------------------------------------------------------------

## DF0:, the internal drive: it takes 3.5-inch disks only.
func accepted_media_kinds() -> Array:
	return [MediaForm.KIND_FLOPPY]


func has_eject_button() -> bool:
	return true


## The drive's EJECT pushes the disk back out of the slot.
func has_cartridge_eject() -> bool:
	return true


## Out along +X by EJECT_POP, held there until a hand takes it (CartridgeEjector).
func eject_cartridge(slot: XRToolsSnapZone) -> RigidBody3D:
	var ej := CartridgeEjector.of(self)
	ej.direction = Vector3.RIGHT
	ej.lift = EJECT_POP
	ej.clear = 0.12
	var disk := ej.eject(slot)
	print("[%s] EJECT: %s" % [log_tag, str(disk.name) + " pushed out of DF0:" if disk != null else "no disk in DF0:"])
	return disk


func configure_cartridge_slot(slot: Node3D) -> void:
	var seat := get_node_or_null("FloppySeat") as Node3D
	if seat != null:
		slot.transform = seat.transform
	var zone := slot as XRToolsSnapZone
	if zone != null:
		# A disk is pushed into a slot in the end, not lowered from across the table.
		zone.grab_distance = 0.08
	var visual := slot.get_node_or_null("SlotVisual") as MeshInstance3D
	if visual != null:
		visual.hide()


func cartridge_middle() -> Vector3:
	var seat := get_node_or_null("FloppySeat") as Node3D
	return seat.position if seat != null else Vector3.ZERO


## Into the right end: -X.
func get_cartridge_insert_direction() -> Vector3:
	return -global_transform.basis.x.normalized()


# --- the leads and the units ----------------------------------------------------------

## DISK DRIVE (the 1010's lead) is on the back, its plug in along +Z; there is no KYBD jack.
func configure_lead_socket(connector: String, socket: Node3D, index := 0, count := 1) -> void:
	if connector == "amiga_disk_plug":
		var anchor := get_node_or_null("DiskDriveAnchor") as Node3D
		if anchor != null:
			place_lead_socket_at(socket, anchor)
			return
	super(connector, socket, index, count)


func has_lead_socket(connector: String) -> bool:
	return connector != "amiga1000_keyboard_plug"


func has_unit_socket(socket_id: String) -> bool:
	return socket_id in ["amiga_trapdoor", "amiga_rgb"]


## The trapdoor bay (the A501) and the RGB port (the A520), each where the real one is;
## the trapdoor's cover is a PortCover in its own slot under the bay.
func configure_unit_socket(socket_id: String, socket: Node3D) -> void:
	var zone := socket as XRToolsSnapZone
	if zone == null:
		return
	match socket_id:
		"amiga_trapdoor":
			zone.transform = _in_host(socket, Transform3D(A501_BASIS, A501_FOOT * MM))
			zone.grab_distance = 0.08
			_hide_plate(zone)
			var mid := Vector3((TRAPDOOR_X.x + TRAPDOOR_X.y) * 0.5, UNDER / MM + 1.0, (TRAPDOOR_Z.x + TRAPDOOR_Z.y) * 0.5) * MM
			# The plate 0.4 in from its seat's walls all round (params trapdoor.gap): the seam.
			var slot := build_port_cover_slot(socket_id, zone, Transform3D(Basis(Vector3.RIGHT, PI), mid),
				Vector3(TRAPDOOR_X.y - TRAPDOOR_X.x - 2.0 * COVER_GAP, 2.0, TRAPDOOR_Z.y - TRAPDOOR_Z.x - 2.0 * COVER_GAP) * MM)
			if not slot.has_picked_up.is_connected(_case_colored_cover):
				slot.has_picked_up.connect(_case_colored_cover)
		"amiga_rgb":
			var foot := RGB - A520_RGB_ANCHOR + A520_FOOT
			zone.transform = _in_host(socket, Transform3D(Basis.IDENTITY, foot * MM))
			zone.grab_distance = 0.08
			_hide_plate(zone)
		_:
			super(socket_id, socket)
			return
	print("[%s] %s socket at %s" % [log_tag, socket_id, zone.position])


## The trapdoor's cover, seated, in the case's plastic: the plain stand-in block is a
## neutral gray, which once the bay was let into the underside (it used to sit hidden in
## the solid case) read as a gray plate. A cover a mod dresses in a part (its Shell) keeps
## its own; a cover keeps the color once it is off, as a lid does.
func _case_colored_cover(what: Node3D) -> void:
	var cover := what as PortCover
	if cover == null or cover.has_node("Shell"):
		return
	var block := cover.get_node_or_null("Mesh") as MeshInstance3D
	if block != null:
		block.material_override = _mat(case_color)


## A transform in this model's frame, in the frame of `socket`'s parent (the host).
func _in_host(socket: Node3D, xf: Transform3D) -> Transform3D:
	var host := socket.get_parent() as Node3D
	if host == null or not is_inside_tree() or not host.is_inside_tree():
		return transform * xf
	return host.global_transform.affine_inverse() * global_transform * xf


static func _hide_plate(zone: Node3D) -> void:
	for part: String in ["ConnectorPlate", "ConnectorPins"]:
		var n := zone.get_node_or_null(part) as Node3D
		if n != null:
			n.visible = false


# --- the joystick ports ---------------------------------------------------------------

## CONTROL PORT 1 and 2 on the back, plugs in along +Z wide side up: the zone's +Z out of
## the back, turned half round about X.
func configure_controller_ports(port_zones: Array) -> void:
	for i in range(mini(port_zones.size(), port_anchors.size())):
		var zone: Node3D = port_zones[i]
		if zone != null:
			zone.transform = Transform3D(Basis(Vector3.RIGHT, PI), port_anchors[i])
	hide_port_placeholders(port_zones)


## CONTROL PORT 1 is PUAE's libretro port 1 (the Amiga's port 1, the mouse port) and
## CONTROL PORT 2 its port 0 (the Amiga's port 2, the joystick port).
func joypad_libretro_port(socket: int) -> int:
	match socket:
		0:
			return 1
		1:
			return 0
	return -1


func mouse_claims_port() -> bool:
	return false


## Mouse 1 is CONTROL PORT 1 (libretro port 0), mouse 2 CONTROL PORT 2 (port 1).
func mouse_libretro_port(socket: int) -> int:
	return socket if socket in [0, 1] else -1


# --- A/V --------------------------------------------------------------------------

## RGB as a lead socket too (SystemAvPorts.build_rgb_out): the analog RGB to a Commodore
## 1080 or 1084 by its cable, on the model's RGBAnchor (a mod's model has its own), the
## DB-23's rim, a plug in along +Z from behind. Shared with the A520's "amiga_rgb".
func rgb_out_jack() -> Dictionary:
	var anchor := get_node_or_null("RGBAnchor") as Node3D
	var at: Vector3 = anchor.position if anchor != null else RGB * MM
	return {"position": at, "normal": Vector3.FORWARD, "up": Vector3.UP, "unit_socket": "amiga_rgb"}


## The mono VIDEO phono and the stereo AUDIO pair, each its own socket.
func av_port_channels() -> Array:
	return [RcaPort.Channel.VIDEO, RcaPort.Channel.AUDIO_L, RcaPort.Channel.AUDIO_R]


func av_ports_are_multi_way() -> bool:
	return false


## Each phono at its jack, facing out of the back (a plug goes on along +Z).
func configure_av_ports(ports: Array) -> void:
	var at := [VIDEO, AUDIO_L, AUDIO_R]
	for i in mini(ports.size(), at.size()):
		var port := ports[i] as Node3D
		port.position = (at[i] as Vector3) * MM
		port.rotation = Vector3(PI, 0.0, 0.0)
		if "show_jack" in port:
			port.set("show_jack", false)


func configure_cable_attach(attach_point: Node3D) -> void:
	attach_point.position = VIDEO * MM
	var v := attach_point.get_node_or_null("PortVisual") as MeshInstance3D
	if v != null:
		v.visible = false


# --- placement ----------------------------------------------------------------------

## The case under the keys in front (they are buttons of their own), the rear block
## behind them; the block's ends let in, so the slot's end is the block's.
func collision_boxes() -> Array[AABB]:
	var split := FRONT_Z - 0.150
	return [AABB(Vector3(-HALF_W, 0.0, split), Vector3(HALF_W * 2.0, 0.022, FRONT_Z - split)),
		AABB(Vector3(-BLOCK_END, 0.0, -FRONT_Z), Vector3(BLOCK_END * 2.0, BLOCK_TOP, split + FRONT_Z))]


func configure_collision(host: Node3D) -> void:
	var boxes := collision_boxes()
	var front := boxes[0]
	var rear := boxes[1]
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
