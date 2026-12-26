## RetroSystemModelSonyHb75p -- a primitive Sony Hit Bit HB-75P (1984, the PAL MSX with English
## keys), at the sizes of RetroXR-models' sony/msx/console. Built in code; nothing is loaded. The
## keys, the sockets and the case's builders are RetroSystemModelAtariWedge's.
##
##   the case     405 x 245 x 67: a dark deck rising 6.7 degrees, a glossy black plate across the
##                front of the hood behind it, the hood flat to the back;
##   the keys     74 and RESET (the game's own), typing what blueMSX reads for their places
##                (translate_key). The two CODE keys move and send MsxCoreLimits.CODE_KEY, which is
##                nothing for the core as it ships; CAP's lamp follows MsxCoreLimits.LED_CAPS;
##   slot A       on top, under a sprung lid hinged at its front edge (SlotLidPivot, 0 to -90 about
##                X): a cartridge goes in along -Y, label to the front;
##   slot B       on the back, in the smoked receptacle: a cartridge, or a drive's interface, goes in
##                along +Z, label up (RetroSystem's second slot: Slot2Catalog);
##   POWER        the latching button at the plate's left end; the red lamp is at its right;
##   the right    controller ports A (nearer the front) and B;
##   the back     RF and PRINTER (drawn, not wired), VIDEO AUDIO (picture and mono sound), TAPE
##                (the recorder's lead, "msx_tape"), RGB on SCART, the earth screw, and the mains
##                lead, which is captive (PowerCordExit).
##
## The row yields to a mod's own HB-75P.
class_name RetroSystemModelSonyHb75p
extends RetroSystemModelAtariWedge

const HD_MM := 122.6
const HALF := 202.4
const TOP := 66.65
const DECK_TAN := 0.1167
const DECK_Y := 37.8
const LOWER_HALF := 199.0
## The plate's front face and its back edge, behind the case's front.
const PLATE_F := 139.2
const PLATE_BACK := 174.4

const CASE := Color8(41, 42, 46)
const PLATE := Color8(16, 16, 18)
const DARK_KEY := Color8(30, 31, 34)
const GRAY_KEY := Color8(116, 116, 111)
const RESET_RED := Color8(202, 62, 40)
const INK := Color8(232, 230, 222)
const ZINC := Color8(104, 106, 109)
const SMOKE := Color(0.095, 0.11, 0.125, 0.32)
const LOOK_GRAY := 2

## The two halves' side profiles, [f behind the front, y over the table].
const UPPER := [Vector2(11.0, 18.2), Vector2(6.6, 18.3), Vector2(3.5, 19.8), Vector2(1.4, 23.2), Vector2(0.0, 27.15),
	Vector2(0.6, 32.7), Vector2(2.2, 36.0), Vector2(5.6, 38.4), Vector2(PLATE_F, 54.04), Vector2(PLATE_F, TOP),
	Vector2(241.5, TOP), Vector2(245.2, 62.5), Vector2(245.2, 18.2)]
const LOWER := [Vector2(16.8, 2.4), Vector2(13.1, 6.4), Vector2(11.0, 18.2), Vector2(245.2, 18.2), Vector2(245.2, 2.4)]

const PORT_A := Vector3(190.9, 23.1, -16.5)
const PORT_B := Vector3(190.9, 23.1, -80.8)
const RF := Vector3(24.8, 50.1, -126.05)
const PRINTER := Vector3(31.45, 23.85, -125.35)
const AV := Vector3(-35.5, 48.6, -120.0)
const TAPE := Vector3(-35.5, 25.7, -120.0)
const RGB := Vector3(-80.15, 24.05, -122.75)
const EARTH := Vector3(-132.9, 25.9, -123.1)
const CORD := Vector3(-152.7, 23.95, -130.5)
const DIN_FLOOR := -116.0

## Where each slot takes a cartridge's board edge (CartridgeAnchorA, B), and the cartridge in its
## own GLB frame (sony/msx/cart): that edge, and its box's middle.
const SLOT_A := Vector3(103.7, 24.65, -31.35)
const SLOT_B := Vector3(133.9, 20.9, -114.0)
const CART_EDGE := Vector3(5.0, 2.0, 0.0)
const CART_MIDDLE := Vector3(0.0, 34.7, 0.0)
## Slot A's opening [x0, x1, z front, z back], and its lid's hinge.
const LID := [43.0, 154.0, -21.95, -40.5]
const LID_PIVOT := Vector3(98.5, 64.15, -20.0)
const LID_OPEN := 90.0
const LID_TIME := 0.15
## Slot B's opening [x0, x1, y0, y1], and the receptacle's hood round it [x0, x1, y0, y1].
const BACK_SLOT := [72.4, 190.0, 10.3, 33.1]
const HOOD := [72.0, 187.6, 10.9, 33.5]
const HOOD_OUT := 25.8
const HOOD_PIVOT := Vector3(128.9, 20.9, -122.6)

const POWER_AT := Vector3(-184.15, 70.35, -26.9)
const POWER_SIZE := Vector3(17.5, 6.0, 8.0)
const POWER_TRAVEL := 2.3
const RESET_AT := Vector3(101.2, 54.71, 1.01)
const RESET_SIZE := Vector3(16.6, 4.0, 6.8)
## A fingertip's reach to it: BS begins 6.5 mm in front of its middle.
const RESET_REACH := 0.006
const LAMP_AT := Vector3(171.45, 66.9, -23.76)

const LCODE := 313
const RCODE := 307
const CURSORS := [273, 274, 275, 276]

## [node name, legend, RETROK code, the middle of its top (mm), width, depth (mm), look].
const ROWS: Array = [
	["Esc", "ESC", 27, Vector3(-176.5, 54.4, 16.5), 18.3, 18, 2],
	["1", "!\n1", 49, Vector3(-157.2, 54.4, 16.5), 18.1, 18, 0],
	["2", "@\n2", 50, Vector3(-137.98, 54.4, 16.5), 18.1, 18, 0],
	["3", "#\n3", 51, Vector3(-118.76, 54.4, 16.5), 18.1, 18, 0],
	["4", "$\n4", 52, Vector3(-99.54, 54.4, 16.5), 18.1, 18, 0],
	["5", "%\n5", 53, Vector3(-80.32, 54.4, 16.5), 18.1, 18, 0],
	["6", "^\n6", 54, Vector3(-61.1, 54.4, 16.5), 18.1, 18, 0],
	["7", "&\n7", 55, Vector3(-41.88, 54.4, 16.5), 18.1, 18, 0],
	["8", "*\n8", 56, Vector3(-22.66, 54.4, 16.5), 18.1, 18, 0],
	["9", "(\n9", 57, Vector3(-3.44, 54.4, 16.5), 18.1, 18, 0],
	["0", ")\n0", 48, Vector3(15.78, 54.4, 16.5), 18.1, 18, 0],
	["Minus", "_\n-", 45, Vector3(35, 54.4, 16.5), 18.1, 18, 0],
	["Equals", "+\n=", 61, Vector3(54.22, 54.4, 16.5), 18.1, 18, 0],
	["Backslash", "|\n\\", 92, Vector3(73.44, 54.4, 16.5), 18.1, 18, 0],
	["BS", "BS", 8, Vector3(97.4, 54.4, 16.5), 27.7, 18, 2],
	["Tab", "TAB", 9, Vector3(-171.5, 52.5, 35.6), 27.8, 18, 2],
	["Q", "Q", 113, Vector3(-147.5, 52.5, 35.6), 18.1, 18, 0],
	["W", "W", 119, Vector3(-128.28, 52.5, 35.6), 18.1, 18, 0],
	["E", "E", 101, Vector3(-109.06, 52.5, 35.6), 18.1, 18, 0],
	["R", "R", 114, Vector3(-89.84, 52.5, 35.6), 18.1, 18, 0],
	["T", "T", 116, Vector3(-70.62, 52.5, 35.6), 18.1, 18, 0],
	["Y", "Y", 121, Vector3(-51.4, 52.5, 35.6), 18.1, 18, 0],
	["U", "U", 117, Vector3(-32.18, 52.5, 35.6), 18.1, 18, 0],
	["I", "I", 105, Vector3(-12.96, 52.5, 35.6), 18.1, 18, 0],
	["O", "O", 111, Vector3(6.26, 52.5, 35.6), 18.1, 18, 0],
	["P", "P", 112, Vector3(25.48, 52.5, 35.6), 18.1, 18, 0],
	["LBracket", "{\n[", 91, Vector3(44.7, 52.5, 35.6), 18.1, 18, 0],
	["RBracket", "}\n]", 93, Vector3(63.92, 52.5, 35.6), 18.1, 18, 0],
	["Return", "RETURN", 13, Vector3(94.8, 51.6, 45.4), 27.7, 37.3, 2],
	["Ctrl", "CTRL", 306, Vector3(-169.1, 50.7, 54.8), 32.7, 18, 2],
	["A", "A", 97, Vector3(-142.6, 50.7, 54.8), 18.1, 18, 0],
	["S", "S", 115, Vector3(-123.38, 50.7, 54.8), 18.1, 18, 0],
	["D", "D", 100, Vector3(-104.16, 50.7, 54.8), 18.1, 18, 0],
	["F", "F", 102, Vector3(-84.94, 50.7, 54.8), 18.1, 18, 0],
	["G", "G", 103, Vector3(-65.72, 50.7, 54.8), 18.1, 18, 0],
	["H", "H", 104, Vector3(-46.5, 50.7, 54.8), 18.1, 18, 0],
	["J", "J", 106, Vector3(-27.28, 50.7, 54.8), 18.1, 18, 0],
	["K", "K", 107, Vector3(-8.06, 50.7, 54.8), 18.1, 18, 0],
	["L", "L", 108, Vector3(11.16, 50.7, 54.8), 18.1, 18, 0],
	["Semicolon", ":\n;", 59, Vector3(30.38, 50.7, 54.8), 18.1, 18, 0],
	["Quote", "\"\n'", 39, Vector3(49.6, 50.7, 54.8), 18.1, 18, 0],
	["Pound", "~\n£", 96, Vector3(68.82, 50.7, 54.8), 18.1, 18, 0],
	["LShift", "SHIFT", 304, Vector3(-163.8, 48.7, 74), 42.2, 18, 2],
	["Z", "Z", 122, Vector3(-133, 48.7, 74), 18.1, 18, 0],
	["X", "X", 120, Vector3(-113.78, 48.7, 74), 18.1, 18, 0],
	["C", "C", 99, Vector3(-94.56, 48.7, 74), 18.1, 18, 0],
	["V", "V", 118, Vector3(-75.34, 48.7, 74), 18.1, 18, 0],
	["B", "B", 98, Vector3(-56.12, 48.7, 74), 18.1, 18, 0],
	["N", "N", 110, Vector3(-36.9, 48.7, 74), 18.1, 18, 0],
	["M", "M", 109, Vector3(-17.68, 48.7, 74), 18.1, 18, 0],
	["Comma", "<\n,", 44, Vector3(1.54, 48.7, 74), 18.1, 18, 0],
	["Period", ">\n.", 46, Vector3(20.76, 48.7, 74), 18.1, 18, 0],
	["Slash", "?\n/", 47, Vector3(39.98, 48.7, 74), 18.1, 18, 0],
	["RShift", "SHIFT", 303, Vector3(68, 48.7, 74), 37.4, 18, 2],
	["Dead", "´ ¨\n` ^", 95, Vector3(97.1, 48.7, 74), 18.1, 18, 0],
	["Cap", "CAP", 301, Vector3(-142.3, 46.3, 93.3), 18.1, 18, 2],
	["LCode", "CODE", 313, Vector3(-123.2, 46.3, 93.3), 18.1, 18, 2],
	["Space", "", 32, Vector3(-37.5, 46, 93.3), 151.9, 18, 0],
	["RCode", "CODE", 307, Vector3(49.1, 46.3, 93.3), 18.1, 18, 2],
	["Graph", "GRAPH", 308, Vector3(70.2, 46.3, 93.3), 22.9, 18, 2],
	["Select", "SELECT", 280, Vector3(94.2, 46.3, 93.3), 23.1, 18, 2],
	["F1", "F1  F6", 282, Vector3(-171, 54.71, 1.01), 25.4, 6.8, 1],
	["F2", "F2  F7", 283, Vector3(-142.6, 54.71, 1.01), 25.4, 6.8, 1],
	["F3", "F3  F8", 284, Vector3(-114, 54.71, 1.01), 25.4, 6.8, 1],
	["F4", "F4  F9", 285, Vector3(-85.3, 54.71, 1.01), 25.4, 6.8, 1],
	["F5", "F5  F10", 286, Vector3(-56.5, 54.71, 1.01), 25.4, 6.8, 1],
	["Home", "HOME", 278, Vector3(15, 54.71, 1.01), 16, 6.8, 1],
	["Stop", "STOP", 279, Vector3(34.4, 54.71, 1.01), 16, 6.8, 1],
	["Ins", "INS", 277, Vector3(53.6, 54.71, 1.01), 16, 6.8, 1],
	["Del", "DEL", 127, Vector3(72.4, 54.71, 1.01), 16, 6.8, 1],
	["Up", "△", 273, Vector3(155.72, 48.51, 34.3), 51.35, 18.02, 1],
	["Down", "▽", 274, Vector3(154.95, 43.88, 74), 51.3, 18.63, 1],
	["Left", "◁", 276, Vector3(135.65, 46.17, 54.32), 17.7, 51.09, 1],
	["Right", "▷", 275, Vector3(175.25, 46.15, 54.55), 17.9, 51.55, 1],
]

## The keys that are no rectangle: [top, base] about the top's middle ([x, z] mm), then the height.
const SHAPES := {
	"Return": [[Vector2(-13.9, 16.2), Vector2(8.7, 16.2), Vector2(8.7, -16.2), Vector2(-8.7, -16.2), Vector2(-8.7, 3.2), Vector2(-13.9, 3.2)],
		[Vector2(-16.5, 20.4), Vector2(11.2, 20.4), Vector2(11.2, -16.9), Vector2(-11.2, -16.9), Vector2(-11.2, 1.0), Vector2(-16.5, 1.0)], 9.0],
	"Up": [[Vector2(-25.68, -9.01), Vector2(-7.78, 9.01), Vector2(7.77, 9.01), Vector2(25.67, -9.01)], [], 2.6],
	"Down": [[Vector2(-7.15, -9.31), Vector2(-25.65, 9.31), Vector2(25.65, 9.31), Vector2(7.15, -9.31)], [], 2.6],
	"Left": [[Vector2(-8.85, -25.55), Vector2(-8.85, 25.55), Vector2(8.85, 7.73), Vector2(8.85, -7.73)], [], 2.6],
	"Right": [[Vector2(8.95, -25.77), Vector2(-8.95, -7.75), Vector2(-8.95, 7.75), Vector2(8.95, 25.77)], [], 2.6],
}

var _lid: Node3D = null
var _lid_tween: Tween = null
var _reset_cap: MeshInstance3D = null
var _power_cap: MeshInstance3D = null
var _power_button: VRButton = null


func _init() -> void:
	super()
	hw = HALF * MM
	hd = HD_MM * MM
	band_top = TOP * MM
	case_color = CASE
	port_anchors = [PORT_A * MM, PORT_B * MM]
	av_anchor = AV * MM
	av_port_scene = "res://Scenes/Objects/cables/msx_av_port.tscn"
	cart_anchor = SLOT_A * MM
	lead_at = {"msx_tape": "TapeAnchor"}
	press_dir = Vector3.DOWN
	key_travel = 3.6
	special_travel = 1.6
	rows = ROWS
	key_meta = &"sony_hb75p_key"
	log_tag = "SonyHB75P"
	key_color = DARK_KEY
	key_ink = INK
	special_color = GRAY_KEY
	special_ink = INK
	cap_top_in = Vector2(5.2, 4.7)
	led_lit = 1.8
	drive_light_led = MsxCoreLimits.LED_CAPS
	cuts = [
		# Slot A: the opening in the plate, and the wider well under it that the open lid hangs in.
		[LID[0], LID[1], HD_MM - float(LID[2]), HD_MM - float(LID[3]), 21.6, 90.0],
		[39.5, 158.5, HD_MM + 19.0, HD_MM + 46.7, 21.6, 62.0],
		[BACK_SLOT[0], BACK_SLOT[1], HD_MM + 104.0, 260.0, BACK_SLOT[2], BACK_SLOT[3]],
		_back_cut(AV, 17.4, 17.4, DIN_FLOOR),
		_back_cut(TAPE, 17.4, 17.4, DIN_FLOOR),
		# The controllers' area, let in under the upper half, and the openings in it.
		[LOWER_HALF, HALF + 1.0, HD_MM + 2.6, HD_MM + 94.4, 0.0, 32.1],
	]
	for at: Vector3 in [PORT_A, PORT_B]:
		cuts.append([184.5, LOWER_HALF, HD_MM - at.z - 11.7, HD_MM - at.z + 11.7, at.y - 6.7, at.y + 6.7])
	# The keyboard's well, let down in steps: one to a row of keys, hidden under them.
	for f: float in [106.1, 87.0, 67.8, 48.6, 28.0]:
		var half := 9.6 if f > 30.0 else 11.0
		cuts.append([-187.2 if f > 40.0 else -153.2, 111.6 if f > 90.0 else 107.2, f - half, f + half, deck_y(f) - 11.0, 90.0])
	# And the cursor keys' shallow one, under a plate of its own (_build_details).
	for i in 8:
		var f := 36.2 + 7.93 * (float(i) + 0.5)
		cuts.append([107.4, 186.5, f - 3.97, f + 3.97, deck_y(f) - 3.4, 90.0])


## An opening `w` by `h` round `at` in the back, its floor at `floor_z`.
static func _back_cut(at: Vector3, w: float, h: float, floor_z: float) -> Array:
	return [at.x - w * 0.5, at.x + w * 0.5, HD_MM - floor_z, 260.0, at.y - h * 0.5, at.y + h * 0.5]


## The deck's height (mm) `f` behind the front.
static func deck_y(f: float) -> float:
	return DECK_Y + DECK_TAN * f


func top_at(z: float) -> float:
	var f := HD_MM - z / MM
	return (deck_y(f) if f < PLATE_F else TOP) * MM


static func _tilt() -> Basis:
	return Basis(Vector3.RIGHT, atan(DECK_TAN))


# --- the case -------------------------------------------------------------------

func _build_case() -> void:
	var b := {}
	var shell := _st(b, case_color)
	_solid(shell, PackedVector2Array(UPPER), -HALF, HALF)
	_solid(shell, PackedVector2Array(LOWER), -LOWER_HALF, LOWER_HALF)
	var pads := _st(b, PORT_BLACK)
	for at: Vector2 in [Vector2(-171.6, 84.7), Vector2(170.4, 84.7), Vector2(-170.7, -85.9), Vector2(171.4, -85.9)]:
		_tube(pads, Vector3(at.x, 2.5, at.y) * MM, Vector3.DOWN, 7.5 * MM, 2.5 * MM, 12)
	_commit(b, "Case")


func _build_details() -> void:
	var b := {}
	var dark := _st(b, PLATE)
	var cavity := _st(b, CAVITY)
	# The glossy plate: its face, its top round slot A's opening, its ends.
	var z0 := HD_MM - PLATE_F
	var z1 := HD_MM - PLATE_BACK
	_box(dark, Vector3(-HALF - 0.2, 48.9, z1) * MM, Vector3(-HALF, TOP + 0.2, z0 + 0.3) * MM, ["+x"])
	_box(dark, Vector3(HALF, 48.9, z1) * MM, Vector3(HALF + 0.2, TOP + 0.2, z0 + 0.3) * MM, ["-x"])
	_box(dark, Vector3(-HALF, 54.1, z0) * MM, Vector3(HALF, TOP + 0.2, z0 + 0.3) * MM, ["-z"])
	for r: Array in [[-HALF, LID[0], z1, z0], [LID[1], HALF, z1, z0], [LID[0], LID[1], LID[2], z0], [LID[0], LID[1], z1, LID[3]]]:
		_box(dark, Vector3(r[0], TOP, r[2]) * MM, Vector3(r[1], TOP + 0.2, r[3]) * MM, ["-y"])
	# The grooved strip behind the lid, POWER's tray, the cursor keys' floor and RESET's frame.
	for i in 10:
		var z := -41.2 - 1.0 * float(i)
		_box(_st(b, Color8(40, 40, 43)), Vector3(44.0, TOP + 0.2, z - 0.25) * MM, Vector3(153.0, TOP + 0.3, z + 0.25) * MM, ["-y"])
	_box(cavity, Vector3(-194.9, TOP + 0.2, -31.3) * MM, Vector3(-172.8, TOP + 0.3, -21.7) * MM, ["-y"])
	var tilt := _tilt()
	_plate(_st(b, CASE), Vector3(146.95, deck_y(67.9) - 2.6, HD_MM - 67.9), Vector3(79.0, 0.4, 63.8), tilt)
	_plate(dark, Vector3(RESET_AT.x, deck_y(HD_MM - 0.5) + 0.5, 0.5), Vector3(19.5, 1.6, 9.4), tilt)
	_build_back(b)
	_build_de9s(b)
	_build_connectors(b)
	_commit(b, "Details", {PORT_METAL.to_html(): 0.35, PLATE.to_html(): 0.12, ZINC.to_html(): 0.6})
	_build_hood()
	_build_lid()
	_build_power()
	_build_reset()
	var up := Basis(Vector3.RIGHT, -PI * 0.5)
	_print("Maker", "SONY", Vector3(-170.3, TOP + 0.1, -109.0) * MM, up, 0.0085, Color8(200, 200, 196))
	_print("Badge", "HiT BiT", Vector3(-132.7, TOP + 0.3, -27.2) * MM, up, 0.0105, INK)
	_print("Standard", "MSX", Vector3(28.0, TOP + 0.3, -39.6) * MM, up, 0.0055, INK)
	_print("Caution", "CAUTION\nPOWER OFF TO INSERT\nOR REMOVE CARTRIDGE", Vector3(177.2, TOP + 0.3, -37.2) * MM, up, 0.0032, Color8(246, 92, 58))
	_build_port_names()
	_build_markers({"CartridgeAnchorA": SLOT_A, "CartridgeAnchorB": SLOT_B, "RfAnchor": RF, "PrinterAnchor": PRINTER, "AvAnchor": AV,
		"TapeAnchor": TAPE, "RgbAnchor": RGB, "EarthAnchor": EARTH, "ControlPort1Anchor": PORT_A, "ControlPort2Anchor": PORT_B,
		"PowerCordExit": CORD})


## The empties, each with its +Z the way a plug goes in; the mains cord leaves along
## PowerCordExit's -Z. No DCInPort: the lead is captive.
func _build_markers(places: Dictionary) -> void:
	for key: String in places:
		var m := Marker3D.new()
		m.name = key
		add_child(m)
		m.position = (places[key] as Vector3) * MM


## The back's sockets, each mouth on its anchor. VIDEO AUDIO's key is down, TAPE's up. RGB's
## socket is ScartOut's own (scart_out_jack).
func _build_back(b: Dictionary) -> void:
	_back_din(b, TAPE, DIN_FLOOR, "262")
	var proud := DIN_FLOOR - AV.z
	ConnectorShapes.din_socket(_connector_sink(b, _rear_frame(AV * MM) * Transform3D(Basis(Vector3.BACK, PI), Vector3.ZERO), _port_roles()),
		"240-6", proud, minf(2.0, proud - 0.2))
	var face := -HD_MM
	ConnectorShapes.rca_jack(_connector_sink(b, _rear_frame(RF * MM), {"metal": PORT_METAL, "core": PORT_BLACK, "cavity": CAVITY,
		"insulator": Color8(126, 74, 66)}), face - RF.z)
	# PRINTER: a dull flange, the black block standing out of it, and its two rows of seven.
	var zinc := _st(b, ZINC)
	var black := _st(b, PORT_BLACK)
	var metal := _st(b, PORT_METAL)
	var cavity := _st(b, CAVITY)
	_box(zinc, Vector3(10.0, 15.9, face - 0.6) * MM, Vector3(53.3, 33.5, face) * MM, ["+z"])
	_box(black, Vector3(18.4, 18.4, PRINTER.z) * MM, Vector3(44.5, 29.3, face - 0.6) * MM, ["+z"])
	_box(cavity, Vector3(20.4, 20.4, PRINTER.z - 0.05) * MM, Vector3(42.5, 27.3, PRINTER.z) * MM, ["+z"])
	for i in 7:
		for y: float in [22.3, 25.4]:
			var x := PRINTER.x + (float(i) - 3.0) * 2.16
			_box(metal, Vector3(x - 0.6, y - 0.5, PRINTER.z - 0.12) * MM, Vector3(x + 0.6, y + 0.5, PRINTER.z - 0.05) * MM, ["+z"])
	# The earth plate and its screw, and the mains lead's bushing.
	_box(metal, Vector3(-164.5, 15.9, face - 0.4) * MM, Vector3(-128.2, 35.9, face) * MM, ["+z"])
	_tube(metal, Vector3(EARTH.x, EARTH.y, face - 0.4) * MM, Vector3.FORWARD, 3.9 * MM, 2.0 * MM, 14)
	_box(black, Vector3(-161.6, 18.2, face - 3.4) * MM, Vector3(-142.4, 33.2, face - 0.4) * MM, ["+z"])
	_tube(black, Vector3(CORD.x, CORD.y, face - 3.4) * MM, Vector3.FORWARD, 4.2 * MM, (face - 3.4 - CORD.z) * MM, 14)
	# The two rows of vents.
	for run: Array in [[194.8, 32], [-53.2, 23]]:
		for i in int(run[1]):
			var x := float(run[0]) - 5.02 * float(i)
			if absf(x - RF.x) < 7.0 or absf(x - AV.x) < 11.0:
				continue
			_box(cavity, Vector3(x - 1.15, 44.6, face - 0.05) * MM, Vector3(x + 1.15, 59.5, face) * MM, ["+z"])


## The two 50-contact connectors: each a black block with its slot, a cartridge's edge in it.
func _build_connectors(b: Dictionary) -> void:
	var black := _st(b, PORT_BLACK)
	var cavity := _st(b, CAVITY)
	var x := SLOT_A.x - CART_EDGE.x
	_box(black, Vector3(x - 35.15, 21.6, SLOT_A.z - 4.35) * MM, Vector3(x + 35.15, SLOT_A.y + 1.5, SLOT_A.z + 4.35) * MM, ["-y"])
	_box(cavity, Vector3(x - 33.2, SLOT_A.y + 1.5, SLOT_A.z - 1.15) * MM, Vector3(x + 33.2, SLOT_A.y + 1.6, SLOT_A.z + 1.15) * MM, ["-y"])
	x = SLOT_B.x - CART_EDGE.x
	_box(black, Vector3(x - 35.15, SLOT_B.y - 4.35, SLOT_B.z - 1.5) * MM, Vector3(x + 35.15, SLOT_B.y + 4.35, -104.0) * MM, ["+z"])
	_box(cavity, Vector3(x - 33.2, SLOT_B.y - 1.15, SLOT_B.z - 1.6) * MM, Vector3(x + 33.2, SLOT_B.y + 1.15, SLOT_B.z - 1.5) * MM, ["+z"])


## The smoked receptacle round slot B, open to the back.
func _build_hood() -> void:
	var pivot := Node3D.new()
	pivot.name = "SlotReceptaclePivot"
	add_child(pivot)
	pivot.position = HOOD_PIVOT * MM
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var out := -HD_MM - HOOD_OUT
	var lo := Vector3(HOOD[0], HOOD[2], out) - HOOD_PIVOT
	var hi := Vector3(HOOD[1], HOOD[3], -HD_MM - 0.1) - HOOD_PIVOT
	_box(st, Vector3(lo.x, hi.y - 1.3, lo.z) * MM, hi * MM, ["+z"])
	_box(st, lo * MM, Vector3(hi.x, lo.y + 1.2, hi.z) * MM, ["+z"])
	for side: Array in [[lo.x, lo.x + 1.3], [hi.x - 1.3, hi.x]]:
		_box(st, Vector3(side[0], lo.y + 1.2, lo.z + 5.0) * MM, Vector3(side[1], hi.y - 1.3, hi.z) * MM, ["+z", "-y", "+y"])
	var hood := MeshInstance3D.new()
	hood.name = "SlotReceptacle"
	hood.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = SMOKE
	mat.roughness = 0.12
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	hood.material_override = mat
	pivot.add_child(hood)


## Slot A's lid on its hinge at the opening's front edge.
func _build_lid() -> void:
	_lid = Node3D.new()
	_lid.name = "SlotLidPivot"
	add_child(_lid)
	_lid.position = LID_PIVOT * MM
	var leaf := MeshInstance3D.new()
	leaf.name = "SlotLid"
	var plate := BoxMesh.new()
	plate.size = Vector3(float(LID[1]) - float(LID[0]) - 0.6, 2.0, float(LID[2]) - float(LID[3]) - 3.0) * MM
	leaf.mesh = plate
	leaf.material_override = _mat(PLATE, 0.12)
	_lid.add_child(leaf)
	leaf.position = (Vector3(98.5, TOP - 1.2, (float(LID[2]) + float(LID[3])) * 0.5 - 1.2) - LID_PIVOT) * MM
	var word := _label("CARTRIDGE", 3.2 * MM, INK)
	word.name = "Word"
	leaf.add_child(word)
	word.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 1.05, 0.0) * MM)


## Open (a cartridge is in slot A) or sprung shut.
func show_lid(open: bool, animate := true) -> void:
	if _lid == null:
		return
	if _lid_tween != null and _lid_tween.is_valid():
		_lid_tween.kill()
	var angle := -deg_to_rad(LID_OPEN) if open else 0.0
	if not animate or not is_inside_tree():
		_lid.rotation.x = angle
		return
	_lid_tween = create_tween()
	_lid_tween.tween_property(_lid, "rotation:x", angle, LID_TIME)


func _build_power() -> void:
	_power_cap = MeshInstance3D.new()
	_power_cap.name = "PowerButton"
	var cap := BoxMesh.new()
	cap.size = POWER_SIZE * MM
	_power_cap.mesh = cap
	_power_cap.set_surface_override_material(0, _mat(PORT_BLACK, 0.35))
	add_child(_power_cap)
	_power_cap.position = (POWER_AT - Vector3(0.0, POWER_SIZE.y * 0.5, 0.0)) * MM
	var lens := MeshInstance3D.new()
	lens.name = "PowerLed"
	var window := BoxMesh.new()
	window.size = Vector3(15.1, 0.2, 2.0) * MM
	lens.mesh = window
	lens.set_surface_override_material(0, _mat(Color8(150, 153, 150), 0.35))
	add_child(lens)
	lens.position = LAMP_AT * MM
	_power_light_mesh = lens
	prep_power_light(LED_COLOR, LED_GLOW_COLOR, led_glow_energy(), led_lit)
	lift_power_glow(Vector3.UP)
	_print("PowerWord", "POWER", Vector3(POWER_AT.x, TOP + 0.3, -34.0) * MM, Basis(Vector3.RIGHT, -PI * 0.5), 0.0024, INK)


func _build_reset() -> void:
	_reset_cap = MeshInstance3D.new()
	_reset_cap.name = "Key_Reset"
	_reset_cap.mesh = _cap_block(Vector2(RESET_SIZE.x, RESET_SIZE.z), Vector2(0.6, 0.6), RESET_SIZE.y)
	_reset_cap.set_surface_override_material(0, _mat(RESET_RED, 0.5))
	add_child(_reset_cap)
	_reset_cap.transform = Transform3D(_tilt(), RESET_AT * MM)
	var word := _label("RESET", 3.0 * MM, INK)
	word.name = "Legend"
	_reset_cap.add_child(word)
	word.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 0.2, 0.0) * MM)


## The names molded over the sockets.
func _build_port_names() -> void:
	var back := Basis(Vector3.UP, PI)
	var ink := Color8(120, 121, 125)
	for word: Array in [["CARTRIDGE", 129.0, 38.4], ["PRINTER", 31.5, 38.4], ["RF", 13.4, 51.5], ["VIDEO", -19.7, 51.7], ["AUDIO", -19.7, 48.6],
			["TAPE", -20.7, 30.6], ["RGB", -81.4, 38.4]]:
		_print("Name_%s" % str(word[0]), str(word[0]), Vector3(word[1], word[2], -HD_MM - 0.1) * MM, back, 0.0028, ink)
	var side := Basis(Vector3.UP, PI * 0.5)
	for i in 2:
		_print("Name_Port%d" % (i + 1), "AB"[i], Vector3(LOWER_HALF + 0.1, 12.6, port_anchors[i].z / MM) * MM, side, 0.0036, ink)


# --- the keyboard -------------------------------------------------------------------

## The block's tops are level; the function row and the cursor keys lie with the deck.
func cap_frame(row: Array) -> Basis:
	return _tilt() if is_special(row) else Basis.IDENTITY


func press_of(code: int) -> Vector3:
	return special_press() * (0.75 if code in CURSORS else 1.0) if _special.has(code) else press()


func special_press() -> Vector3:
	return _tilt() * Vector3.DOWN * special_travel * MM


func cap_mesh_of(row: Array) -> Mesh:
	var shape: Array = SHAPES.get(str(row[0]), [])
	if not shape.is_empty():
		return _shaped_cap(shape[0], shape[1] if not (shape[1] as Array).is_empty() else shape[0], shape[2])
	if is_special(row):
		return _cap_block(Vector2(row[4], row[5]), Vector2(0.4, 0.4), 4.0)
	return super(row)


## A cap whose top and base are outlines (mm, [x, z] about the top's middle).
static func _shaped_cap(top: Array, base: Array, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var flat := PackedVector2Array(top)
	var at := func(p: Vector2, y: float) -> Vector3: return Vector3(p.x, y, p.y) * MM
	var idx := Geometry2D.triangulate_polygon(flat)
	for t in range(0, idx.size(), 3):
		_tri(st, at.call(flat[idx[t]], 0.0), at.call(flat[idx[t + 1]], 0.0), at.call(flat[idx[t + 2]], 0.0), Vector3.UP)
	var way := -1.0 if Geometry2D.is_polygon_clockwise(flat) else 1.0
	for i in top.size():
		var j := (i + 1) % top.size()
		var a: Vector3 = at.call(top[i], 0.0)
		var b: Vector3 = at.call(top[j], 0.0)
		var c: Vector3 = at.call(base[j], -height)
		var d: Vector3 = at.call(base[i], -height)
		var edge: Vector2 = top[j] - top[i]
		var out := Vector3(edge.y, 0.0, -edge.x) * way
		var n := (b - a).cross(d - a).normalized()
		_quad(st, a, b, c, d, n if n.dot(out) > 0.0 else -n)
	return st.commit()


## The gray ones among the block's, and CAP's lamp window.
func _build_keyboard() -> void:
	super()
	for row: Array in rows:
		if int(row[6]) == LOOK_GRAY:
			(cap_of(int(row[2])) as MeshInstance3D).material_override = _mat(GRAY_KEY, 0.5)
	var lens := MeshInstance3D.new()
	lens.name = "CapsLed"
	var window := BoxMesh.new()
	window.size = Vector3(4.6, 0.2, 1.9) * MM
	lens.mesh = window
	lens.set_surface_override_material(0, _mat(Color8(44, 36, 32), 0.3))
	cap_of(301).add_child(lens)
	lens.position = Vector3(0.0, 0.05, -3.6) * MM
	prep_drive_light(lens, LED_COLOR, led_lit)


func legend_offset(row: Array) -> Vector3:
	match str(row[0]):
		"Cap":
			return Vector3(0.0, 0.0, 2.4)
		"Return":
			return Vector3(-1.0, 0.0, 8.0)
	return Vector3.ZERO


## blueMSX's key table is one place off for three keys (its `[` is the backquote's code, its `]`
## the left bracket's, its pound the right bracket's), reads the left CTRL alone, and has nothing
## for CODE.
func translate_key(retrok: int) -> int:
	match retrok:
		91:
			return 96
		93:
			return 91
		96:
			return 93
		305:
			return 306
		LCODE, RCODE:
			return MsxCoreLimits.CODE_KEY
	return retrok


## A PC keyboard's right CTRL moves the one CTRL there is.
func on_core_key(retrok: int, down: bool) -> void:
	super(306 if retrok == 305 else retrok, down)


# --- hookups ----------------------------------------------------------------------

func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	super(power_btn, reset_btn, eject_btn)
	_power_button = power_btn
	if power_btn == null:
		return
	power_btn.depress_depth = POWER_TRAVEL * MM
	power_btn.set_latched_pressed(false)
	power_btn.position = _power_cap.position
	power_btn.set_button_mesh(_power_cap)
	power_btn.depress_axis = Vector3.DOWN


func configure_reset(reset_btn: VRButton) -> void:
	reset_btn.set_active(true)
	reset_btn.depress_depth = special_travel * MM
	reset_btn.set_latched_pressed(false)
	reset_btn.position = _reset_cap.position
	reset_btn.set_button_mesh(_reset_cap)
	reset_btn.depress_axis = _tilt() * Vector3.DOWN
	reset_btn.trigger_radius = RESET_REACH
	# The console's stock box is 30 mm square: it lay over a third of BS, whose clicks reset the machine.
	var col := reset_btn.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null:
		var box := BoxShape3D.new()
		box.size = RESET_SIZE * MM
		col.shape = box
		col.transform = Transform3D(_tilt(), _tilt() * Vector3(0.0, -RESET_SIZE.y * 0.5, 0.0) * MM)


## POWER stays down while the computer is on.
func on_power_on() -> void:
	super()
	if _power_button != null:
		_power_button.set_latched_pressed(true)


func on_power_off() -> void:
	super()
	if _power_button != null:
		_power_button.set_latched_pressed(false)


func configure_cartridge_slot(slot: Node3D) -> void:
	slot.transform = Transform3D(Basis.IDENTITY, cartridge_middle())
	var visual := slot.get_node_or_null("SlotVisual") as MeshInstance3D
	if visual != null:
		visual.hide()


## Where a cartridge seated in slot A has its box's middle.
func cartridge_middle() -> Vector3:
	return (SLOT_A - CART_EDGE + CART_MIDDLE) * MM


func get_cartridge_insert_direction() -> Vector3:
	return -global_transform.basis.y.normalized()


func has_slot2() -> bool:
	return true


## Slot B: flat, the label up, the edge toward the front.
func configure_slot2(slot: Node3D) -> void:
	slot.transform = Transform3D(_CART, SLOT_B * MM + _CART * ((CART_MIDDLE - CART_EDGE) * MM))
	var visual := slot.get_node_or_null("SlotVisual") as MeshInstance3D
	if visual != null:
		visual.hide()


## Slot A's lid stands down in the well while a cartridge is in (RetroSystem calls these).
func on_media_inserted(_cartridge: Node) -> void:
	show_lid(true)


func on_media_cleared() -> void:
	show_lid(false)


## VIDEO AUDIO's key is at the bottom, so the socket is turned over from the other computers'.
func configure_av_ports(ports: Array) -> void:
	for port: Node3D in ports:
		port.position = av_anchor
		port.rotation = Vector3(0.0, PI, 0.0)


func scart_out_jack() -> Dictionary:
	return {"position": Vector3(RGB.x, RGB.y, -HD_MM) * MM, "normal": Vector3.FORWARD, "up": Vector3.UP}


func body_boxes() -> Array[AABB]:
	var split := -8.0
	return [AABB(Vector3(-HALF, 0.0, split), Vector3(HALF * 2.0, 40.0, HD_MM - split)),
		AABB(Vector3(-HALF, 0.0, -HD_MM), Vector3(HALF * 2.0, TOP, split + HD_MM))]
