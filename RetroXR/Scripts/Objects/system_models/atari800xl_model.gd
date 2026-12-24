## RetroSystemModelAtari800XL -- a primitive Atari 800XL (1983, the US unit), at the sizes of
## RetroXR-models' atari/800xl/console. Built in code; nothing is loaded. What it shares with the
## 520ST is RetroSystemModelAtariWedge.
##
##   the case     379 x 220 x 62: the cream wedge, the dark brown keyboard panel rising 11 degrees,
##                the flat band behind it with the badge and the cartridge doors;
##   the keys     56 and the space bar, pressed 3.5, typing what atari800 reads for the key's own
##                character (translate_key); BREAK is the Pause key;
##   the console  RESET, OPTION, SELECT, START and HELP, pressed 1.5: atari800's F5, F2, F3, F4 and
##   keys         F6 (its keyboard map), so a physical keyboard's work them too. RESET is the
##                computer's warm start (its RAM kept), not the game's RESET;
##   the slot     on top, under two sprung doors: a cartridge goes in along -Y, label to the
##                front, and the doors stand open while it is in;
##   the right    controller ports 1 (nearer the front) and 2;
##   the back     from behind's left: PERIPHERAL (the SIO bus: the 1050's and the 1010's lead,
##                "atari_sio"), the parallel bus, MONITOR (the 5-pin DIN: picture and mono sound,
##                the VIC-20's plug), SWITCH BOX and the channel switch, POWER IN, POWER. The
##                parallel bus, SWITCH BOX and the channel switch are drawn, not wired.
##
## The row yields to a mod's own 800XL.
class_name RetroSystemModelAtari800XL
extends RetroSystemModelAtariWedge

const HD_MM := 109.6
const FT := 5.0
const SIO_CONNECTOR := "atari_sio"
const PANEL_TAN := 0.19902
const PANEL_FRONT := 28.69 + FT
const PANEL_END := 133.7
const TOP := 55.18 + FT
const TOP_HALF := 182.67
## Where the ends begin to lean: the controller ports' floor.
const END_X := 180.0
const PAD_X := 173.0
const PANEL_BACK := 212.8

const CASE := Color8(226, 214, 195)
const PANEL := Color8(56, 53, 50)
const KEY_PLATE := Color8(20, 19, 18)
const ALUMINUM := Color8(206, 204, 198)
const PHONO_RED := Color8(150, 48, 44)
const TIN := Color8(150, 142, 128)
const CREAM_INK := Color8(236, 228, 208)

## The case's side profile (f, y): params `case`, the underside's rim to the top.
const PROFILE := [Vector2(5.88, 5.0), Vector2(0.91, 11.3), Vector2(0.0, 20.64), Vector2(0.6, PANEL_FRONT),
	Vector2(133.7, TOP), Vector2(211.79, TOP), Vector2(216.89, 55.42), Vector2(219.23, 27.72), Vector2(217.83, 9.63), Vector2(212.6, 5.0)]
## The ends' outline (y, x).
const ENDS: Array[Vector2] = [Vector2(5.0, 182.76), Vector2(9.63, 187.51), Vector2(27.72, 189.66), Vector2(55.42, 187.57), Vector2(TOP, TOP_HALF)]
## The controller ports' recess in the right end: depths, heights.
const JOY := [78.8, 148.6, 9.0, 30.1]

const SIO := Vector3(137.1, 20.3, -102.6)
const MONITOR := Vector3(-11.9, 22.8, -100.5)
const RF := Vector3(-63.2, 22.6, -104.0)
const POWER := Vector3(-131.7, 22.9, -100.5)
const PARALLEL := Vector3(47.25, 13.7, -102.8)
const CHANNEL := Vector3(-103.5, 20.7, -105.8)
const SWITCH := Vector3(-161.5, 21.9, -101.2)
const PORT_1 := Vector3(186.5, 19.4, 16.4)
const PORT_2 := Vector3(186.5, 19.4, -24.1)

## The cartridge opening [half width, f0, f1], where the doors part, and their hinges (y, z).
const SLOT := [38.8, 147.1, 172.0]
const DOORS_PART := 158.7
const DOOR_Y := 56.98
const DOOR_FRONT_Z := -39.4
const DOOR_REAR_Z := -60.5
const DOOR_OPEN := 85.0
const DOOR_TIME := 0.18
## The socket's slot, where a cartridge's board edge comes to (CartridgeAnchor).
const CART_AT := Vector3(0.0, 25.9, -48.8)
## The cartridge in its own GLB frame (atari/800xl/cart): its board's edge, its box's middle.
const CART_EDGE := Vector3(0.0, 9.6, 0.95)
const CART_MIDDLE := Vector3(0.0, 39.95, 0.0)

## The keyboard's well: [x0, x1, f0, f1], the rows and the space bar's part.
const WELLS := [[-167.8, 125.0, 44.6, 121.0], [-111.0, 64.2, 24.6, 44.6]]

const RESET := 286
const OPTION := 283
const SELECT := 284
const START := 285
const HELP := 287

## [node name, legend, RETROK code, the middle of its top (mm), width, depth (mm), look].
const ROWS: Array = [
	["Esc", "ESC", 27, Vector3(-155.22, 62, -1.6), 22.35, 17.65, 0],
	["1", "!\n1", 49, Vector3(-133.82, 62, -1.6), 17.65, 17.65, 0],
	["2", "\"\n2", 50, Vector3(-114.78, 62, -1.6), 17.65, 17.65, 0],
	["3", "#\n3", 51, Vector3(-95.72, 62, -1.6), 17.65, 17.65, 0],
	["4", "$\n4", 52, Vector3(-76.68, 62, -1.6), 17.65, 17.65, 0],
	["5", "%\n5", 53, Vector3(-57.63, 62, -1.6), 17.65, 17.65, 0],
	["6", "&\n6", 54, Vector3(-38.58, 62, -1.6), 17.65, 17.65, 0],
	["7", "'\n7", 55, Vector3(-19.53, 62, -1.6), 17.65, 17.65, 0],
	["8", "@\n8", 56, Vector3(-0.48, 62, -1.6), 17.65, 17.65, 0],
	["9", "(\n9", 57, Vector3(18.57, 62, -1.6), 17.65, 17.65, 0],
	["0", ")\n0", 48, Vector3(37.62, 62, -1.6), 17.65, 17.65, 0],
	["Less", "CLEAR\n<", 60, Vector3(56.67, 62, -1.6), 17.65, 17.65, 0],
	["Greater", "INSERT\n>", 62, Vector3(75.72, 62, -1.6), 17.65, 17.65, 0],
	["Backspace", "DELETE\nBACK SP", 8, Vector3(94.77, 62, -1.6), 17.65, 17.65, 0],
	["Break", "BREAK", 19, Vector3(113.82, 62, -1.6), 17.65, 17.65, 0],
	["Tab", "CLR SET\nTAB", 9, Vector3(-150.38, 58.45, 16.8), 32.05, 17.65, 0],
	["Q", "Q", 113, Vector3(-124.12, 58.45, 16.8), 17.65, 17.65, 0],
	["W", "W", 119, Vector3(-105.08, 58.45, 16.8), 17.65, 17.65, 0],
	["E", "E", 101, Vector3(-86.03, 58.45, 16.8), 17.65, 17.65, 0],
	["R", "R", 114, Vector3(-66.98, 58.45, 16.8), 17.65, 17.65, 0],
	["T", "T", 116, Vector3(-47.93, 58.45, 16.8), 17.65, 17.65, 0],
	["Y", "Y", 121, Vector3(-28.88, 58.45, 16.8), 17.65, 17.65, 0],
	["U", "U", 117, Vector3(-9.83, 58.45, 16.8), 17.65, 17.65, 0],
	["I", "I", 105, Vector3(9.22, 58.45, 16.8), 17.65, 17.65, 0],
	["O", "O", 111, Vector3(28.27, 58.45, 16.8), 17.65, 17.65, 0],
	["P", "P", 112, Vector3(47.32, 58.45, 16.8), 17.65, 17.65, 0],
	["Minus", "↑\n-", 45, Vector3(66.37, 58.45, 16.8), 17.65, 17.65, 0],
	["Equals", "↓\n=", 61, Vector3(85.42, 58.45, 16.8), 17.65, 17.65, 0],
	["Return", "RETURN", 13, Vector3(109.15, 58.45, 16.8), 27, 17.65, 0],
	["Control", "CONTROL", 306, Vector3(-148.06, 55.4, 35.5), 36.67, 17.65, 0],
	["A", "A", 97, Vector3(-119.5, 55.4, 35.5), 17.65, 17.65, 0],
	["S", "S", 115, Vector3(-100.46, 55.4, 35.5), 17.65, 17.65, 0],
	["D", "D", 100, Vector3(-81.41, 55.4, 35.5), 17.65, 17.65, 0],
	["F", "F", 102, Vector3(-62.36, 55.4, 35.5), 17.65, 17.65, 0],
	["G", "G", 103, Vector3(-43.31, 55.4, 35.5), 17.65, 17.65, 0],
	["H", "H", 104, Vector3(-24.26, 55.4, 35.5), 17.65, 17.65, 0],
	["J", "J", 106, Vector3(-5.21, 55.4, 35.5), 17.65, 17.65, 0],
	["K", "K", 107, Vector3(13.84, 55.4, 35.5), 17.65, 17.65, 0],
	["L", "L", 108, Vector3(32.89, 55.4, 35.5), 17.65, 17.65, 0],
	["Semicolon", ":\n;", 59, Vector3(51.94, 55.4, 35.5), 17.65, 17.65, 0],
	["Plus", "←\n+", 43, Vector3(70.99, 55.4, 35.5), 17.65, 17.65, 0],
	["Asterisk", "→\n*", 42, Vector3(90.04, 55.4, 35.5), 17.65, 17.65, 0],
	["Caps", "CAPS", 301, Vector3(111.46, 55.4, 35.5), 22.38, 17.65, 0],
	["LShift", "SHIFT", 304, Vector3(-143.35, 52.15, 54.1), 46.1, 17.65, 0],
	["Z", "Z", 122, Vector3(-110.07, 52.15, 54.1), 17.65, 17.65, 0],
	["X", "X", 120, Vector3(-91.03, 52.15, 54.1), 17.65, 17.65, 0],
	["C", "C", 99, Vector3(-71.97, 52.15, 54.1), 17.65, 17.65, 0],
	["V", "V", 118, Vector3(-52.93, 52.15, 54.1), 17.65, 17.65, 0],
	["B", "B", 98, Vector3(-33.88, 52.15, 54.1), 17.65, 17.65, 0],
	["N", "N", 110, Vector3(-14.83, 52.15, 54.1), 17.65, 17.65, 0],
	["M", "M", 109, Vector3(4.22, 52.15, 54.1), 17.65, 17.65, 0],
	["Comma", "[\n,", 44, Vector3(23.27, 52.15, 54.1), 17.65, 17.65, 0],
	["Period", "]\n.", 46, Vector3(42.32, 52.15, 54.1), 17.65, 17.65, 0],
	["Slash", "?\n/", 47, Vector3(61.37, 52.15, 54.1), 17.65, 17.65, 0],
	["RShift", "SHIFT", 303, Vector3(87.57, 52.15, 54.1), 31.94, 17.65, 0],
	["Inverse", "◪", 96, Vector3(113.79, 52.15, 54.1), 17.71, 17.65, 0],
	["Space", "", 32, Vector3(-23.3, 48.4, 73.82), 171, 16.45, 0],
	["Reset", "", RESET, Vector3(154.75, 56.407, -1.0438), 18.1, 17.5, 1],
	["Option", "", OPTION, Vector3(154.75, 52.6554, 17.8062), 18.1, 17.5, 1],
	["Select", "", SELECT, Vector3(154.75, 48.9138, 36.6062), 18.1, 17.5, 1],
	["Start", "", START, Vector3(154.75, 45.192, 55.3062), 18.1, 17.5, 1],
	["Help", "", HELP, Vector3(154.75, 41.53, 73.7062), 18.1, 17.5, 1],
]

var _doors: Array[Node3D] = []
var _door_tween: Tween = null


func _init() -> void:
	super()
	hw = 189.66 * MM
	hd = HD_MM * MM
	band_top = TOP * MM
	case_color = CASE
	port_anchors = [PORT_1 * MM, PORT_2 * MM]
	power_anchor = POWER * MM
	av_anchor = MONITOR * MM
	av_port_scene = "res://Scenes/Objects/cables/vic20_av_port.tscn"
	cart_anchor = CART_AT * MM
	lead_at = {SIO_CONNECTOR: "SioAnchor"}
	press_dir = Vector3(0.0, -0.98076, -0.19519)
	rows = ROWS
	key_meta = &"atari800xl_key"
	log_tag = "Atari800XL"
	special_color = ALUMINUM
	led_at = Vector3(173.1, panel_y(25.5), HD_MM - 25.5) * MM
	led_lit = 1.8
	var half := float(SLOT[0])
	cuts = [
		[-half, half, SLOT[1], SLOT[2], 15.8, 90.0],
		# The port panel, let in under the back's overhang, and the openings in it.
		[-173.5, 173.5, PANEL_BACK, 230.0, 5.0, 36.0 + FT],
		_back_cut(SIO, 32.2, 15.5, -90.0),
		_back_cut(MONITOR, 16.4, 16.4, -99.5),
		_back_cut(POWER, 18.0, 18.0, -99.5),
		_back_cut(RF, 11.0, 11.0, -99.0),
		_back_cut(SWITCH, 10.8, 19.2, -96.0),
		_back_cut(Vector3(-101.0, 20.7, 0.0), 11.0, 5.7, -99.0),
		[4.2, 93.4, 128.0, 230.0, 2.0, 22.1],
	]


## An opening `w` by `h` round `at` in the back, its floor at `floor_z`.
static func _back_cut(at: Vector3, w: float, h: float, floor_z: float) -> Array:
	return [at.x - w * 0.5, at.x + w * 0.5, HD_MM - floor_z, 230.0, at.y - h * 0.5, at.y + h * 0.5]


## The dark panel's height (mm) `f` behind the front.
static func panel_y(f: float) -> float:
	return PANEL_FRONT + PANEL_TAN * (f - 0.6)


func top_at(z: float) -> float:
	return minf(panel_y(HD_MM - z / MM), TOP) * MM


# --- the case -------------------------------------------------------------------

func _build_case() -> void:
	var b := {}
	var shell := _st(b, case_color)
	var profile := PackedVector2Array(PROFILE)
	_solid(shell, profile, -END_X, END_X)
	_side(shell, -1.0, profile, END_X, ENDS)
	_side(shell, 1.0, profile, END_X, ENDS, [[Vector2(JOY[0], JOY[2]), Vector2(JOY[1], JOY[3])]])
	# The underside's raised pad on its four feet.
	_solid(shell, PackedVector2Array([Vector2(14.6, 2.0), Vector2(10.9, FT), Vector2(198.0, FT), Vector2(194.7, 2.0)]), -PAD_X, PAD_X)
	var pads := _st(b, PORT_BLACK)
	for at: Vector2 in [Vector2(153.0, 26.8), Vector2(-153.0, 26.8), Vector2(153.0, 182.7), Vector2(-153.0, 182.7)]:
		_tube(pads, Vector3(at.x, 2.1, HD_MM - at.y) * MM, Vector3.DOWN, 4.8 * MM, 2.1 * MM, 12)
	_commit(b, "Case")


func _build_details() -> void:
	var b := {}
	var tilt := Basis(Vector3.RIGHT, atan(PANEL_TAN))
	var cavity := _st(b, CAVITY)
	# The dark panel on the slope, and the keyboard's well in it.
	var slope := func(color: Color, x0: float, x1: float, f0: float, f1: float, over: float, thick: float) -> void:
		var f := (f0 + f1) * 0.5
		_plate(_st(b, color), Vector3((x0 + x1) * 0.5, panel_y(f), HD_MM - f) + tilt * Vector3(0.0, over - thick * 0.5, 0.0),
			Vector3(x1 - x0, thick, (f1 - f0) / cos(atan(PANEL_TAN))), tilt)
	slope.call(PANEL, -TOP_HALF, TOP_HALF, 1.2, 133.2, 0.2, 0.6)
	for w: Array in WELLS:
		slope.call(KEY_PLATE, w[0], w[1], w[2], w[3], 0.3, 0.4)
	# The console keys' channel, its two fixed plates, and the smoked strip with their names.
	slope.call(KEY_PLATE, 144.7, 165.35, 2.0, 132.9, 0.3, 0.4)
	slope.call(ALUMINUM, 145.7, 163.8, 2.0, 25.6, 1.0, 1.4)
	slope.call(ALUMINUM, 145.7, 163.8, 121.1, 132.4, 1.0, 1.4)
	slope.call(KEY_COLOR_DARK, 165.5, 182.6, 1.4, 132.4, 0.8, 1.0)
	var flat := tilt * Basis(Vector3.RIGHT, -PI * 0.5)
	for word: Array in [["RESET", 111.2], ["OPTION", 92.6], ["SELECT", 74.2], ["START", 55.3], ["HELP", 37.0], ["POWER", 15.4]]:
		var f := float(word[1])
		_print("Word_%s" % str(word[0]), str(word[0]), (Vector3(173.8, panel_y(f), HD_MM - f) + tilt * Vector3(0.0, 0.9, 0.0)) * MM, flat, 0.0032, CREAM_INK)
	# The vents: a row of notches along the top's back edge and down each end.
	for i in 46:
		var x := -170.8 + 7.59 * float(i)
		_box(cavity, Vector3(x - 1.8, TOP - 2.0, -103.0) * MM, Vector3(x + 1.8, TOP + 0.1, -100.2) * MM)
	for i in 9:
		var z := HD_MM - 200.0 + 7.55 * float(i)
		for side: float in [-1.0, 1.0]:
			_plate(cavity, Vector3(side * 185.3, 57.7, z), Vector3(7.4, 0.3, 3.6), Basis(Vector3.BACK, -side * deg_to_rad(44.2)))
	# The badge.
	_box(_st(b, ALUMINUM), Vector3(-163.8, TOP, HD_MM - 154.1) * MM, Vector3(-116.0, TOP + 0.3, HD_MM - 144.8) * MM, ["-y"])
	_print("Badge", "ATARI 800XL", Vector3(-139.9, TOP + 0.45, HD_MM - 149.45) * MM, Basis(Vector3.RIGHT, -PI * 0.5), 0.0062, Color8(24, 24, 24))
	_build_back(b)
	_build_de9s(b)
	_build_slot(b)
	_commit(b, "Details", {PORT_METAL.to_html(): 0.35, ALUMINUM.to_html(): 0.4})
	var dome := SphereMesh.new()
	dome.radius = 2.6 * MM
	dome.height = 1.6 * MM
	dome.radial_segments = 16
	dome.rings = 4
	dome.is_hemisphere = true
	var up := tilt * Vector3.UP
	_build_lamp(dome, Transform3D(tilt * Basis.from_scale(Vector3(1.8, 1.0, 1.0)), led_at + up * 0.8 * MM), up)
	_build_rocker(Vector3(SWITCH.x, SWITCH.y, SWITCH.z), Vector2(9.8, 18.2))
	_build_doors()
	_build_port_names()
	_build_markers({"CartridgeAnchor": CART_AT, "SioAnchor": SIO, "ParallelBusAnchor": PARALLEL, "MonitorAnchor": MONITOR,
		"RfAnchor": RF, "PowerAnchor": POWER, "ControlPort1Anchor": PORT_1, "ControlPort2Anchor": PORT_2})


const KEY_COLOR_DARK := Color8(38, 35, 33)


## The back's sockets, each mouth on its anchor.
func _build_back(b: Dictionary) -> void:
	_back_din(b, MONITOR, -99.5, "180")
	_back_din(b, POWER, -99.5, "270-7")
	ConnectorShapes.rca_jack(_connector_sink(b, _rear_frame(RF * MM), {"metal": PORT_METAL, "core": PORT_BLACK, "cavity": CAVITY, "insulator": PHONO_RED}), 5.0)
	# PERIPHERAL, the row of six up.
	ConnectorShapes.sio_socket(_connector_sink(b, _rear_frame(SIO * MM), _port_roles()), 12.0, 12.4)
	var black := _st(b, PORT_BLACK)
	# The channel switch's knob, and the parallel bus: the mainboard's edge and its contacts.
	_box(black, Vector3(CHANNEL.x - 1.95, CHANNEL.y - 2.6, -106.4) * MM, Vector3(CHANNEL.x + 1.95, CHANNEL.y + 2.6, -99.0) * MM)
	var board := _st(b, Color8(166, 160, 146))
	var tin := _st(b, TIN)
	_box(board, Vector3(15.2, 12.9, HD_MM - 212.4) * MM, Vector3(79.3, 14.5, -18.5) * MM)
	for i in 25:
		var x := 47.25 + (float(i) - 12.0) * 2.54
		_box(tin, Vector3(x - 0.8, 12.82, -102.4) * MM, Vector3(x + 0.8, 14.58, -94.0) * MM)


## The cartridge socket in the opening: the cream tub's block with the slot along its top.
func _build_slot(b: Dictionary) -> void:
	var block := _st(b, Color8(222, 212, 190))
	var cavity := _st(b, CAVITY)
	var f := HD_MM - CART_AT.z
	_box(block, Vector3(-27.5, 15.8, HD_MM - f - 5.6) * MM, Vector3(27.5, 31.0, HD_MM - f + 6.8) * MM, ["-y"])
	_box(cavity, Vector3(-20.7, 31.0, CART_AT.z - 1.05) * MM, Vector3(20.7, 31.1, CART_AT.z + 1.05) * MM)
	_box(_st(b, KEY_PLATE), Vector3(-38.7, 15.8, HD_MM - 171.9) * MM, Vector3(38.7, 15.9, HD_MM - 147.2) * MM)


## The two aluminum doors on their hinges at the opening's front and back edges.
func _build_doors() -> void:
	var gap := 0.25
	for row: Array in [["DoorFront", DOOR_FRONT_Z, HD_MM - DOORS_PART + gap], ["DoorRear", DOOR_REAR_Z, HD_MM - DOORS_PART - gap]]:
		var pivot := Node3D.new()
		pivot.name = "%sPivot" % row[0]
		add_child(pivot)
		pivot.position = Vector3(0.0, DOOR_Y, row[1]) * MM
		var reach := float(row[2]) - float(row[1])
		var edge := (HD_MM - float(SLOT[1]) if reach < 0.0 else HD_MM - float(SLOT[2])) - float(row[1])
		var leaf := MeshInstance3D.new()
		leaf.name = str(row[0])
		var plate := BoxMesh.new()
		plate.size = Vector3(77.0, 1.0, absf(reach - edge) - 0.3) * MM
		leaf.mesh = plate
		leaf.material_override = _mat(ALUMINUM, 0.4, 0.6)
		pivot.add_child(leaf)
		leaf.position = Vector3(0.0, 0.0, (reach + edge) * 0.5) * MM
		_doors.append(pivot)


## Open (a cartridge is in) or shut.
func show_doors(open: bool, animate := true) -> void:
	if _door_tween != null and _door_tween.is_valid():
		_door_tween.kill()
	var angle := deg_to_rad(DOOR_OPEN) if open else 0.0
	if not animate or not is_inside_tree():
		_doors[0].rotation.x = -angle
		_doors[1].rotation.x = angle
		return
	_door_tween = create_tween().set_parallel(true)
	_door_tween.tween_property(_doors[0], "rotation:x", -angle, DOOR_TIME)
	_door_tween.tween_property(_doors[1], "rotation:x", angle, DOOR_TIME)


## The names over the sockets, molded in the case's plastic.
func _build_port_names() -> void:
	var back := Basis(Vector3.UP, PI)
	var ink := Color8(150, 140, 122)
	for word: Array in [["PERIPHERAL", SIO.x], ["PARALLEL BUS", 48.8], ["MONITOR", MONITOR.x], ["SWITCH BOX", RF.x], ["2-CHAN-3", -101.0],
			["POWER IN", POWER.x], ["OFF-ON", SWITCH.x]]:
		_print("Name_%s" % str(word[0]).replace(" ", ""), str(word[0]), Vector3(float(word[1]), 36.5, -103.4) * MM, back, 0.003, ink)
	var side := Basis(Vector3.UP, PI * 0.5)
	for i in 2:
		_print("Name_Port%d" % (i + 1), "CONTROLLER %d" % (i + 1), Vector3(189.6, 33.5, port_anchors[i].z / MM) * MM,
			side * Basis(Vector3.RIGHT, -0.075), 0.003, ink)


# --- the keyboard -------------------------------------------------------------------

## The caps' tops are level; the panel's normal is only the way they go.
func cap_frame(row: Array) -> Basis:
	return Basis(Vector3.RIGHT, atan(PANEL_TAN)) if is_special(row) else Basis.IDENTITY


func cap_mesh_of(row: Array) -> Mesh:
	if is_special(row):
		return _cap_block(Vector2(row[4], row[5]), Vector2(0.3, 0.3), 4.0)
	return super(row)


func special_metal() -> float:
	return 0.6


## atari800 reads its keys by the characters they type, and names some of them otherwise than a
## keyboard does (its platform.c): both SHIFTs are the right one; the CLEAR, INSERT and DELETE on
## the shifted <, > and DELETE keys are HOME, INSERT and DELETE; the shifted - is the code of the
## arrow over it, and - with CONTROL (the cursor up) the underscore's.
func translate_key(retrok: int) -> int:
	var shift := is_key_held(304) or is_key_held(303)
	var control := is_key_held(306) or is_key_held(305)
	match retrok:
		304:
			return 303
		306:
			return 305
		60:
			return 278 if shift or control else 60
		62:
			return 277 if shift or control else 62
		8:
			return 127 if shift or control else 8
		45:
			return 273 if shift else (95 if control else 45)
	return retrok


# --- the cartridge ------------------------------------------------------------------

func configure_cartridge_slot(slot: Node3D) -> void:
	slot.transform = Transform3D(Basis.IDENTITY, cartridge_middle())
	var visual := slot.get_node_or_null("SlotVisual") as MeshInstance3D
	if visual != null:
		visual.hide()


func cartridge_middle() -> Vector3:
	return (CART_AT - CART_EDGE + CART_MIDDLE) * MM


## Down into the top.
func get_cartridge_insert_direction() -> Vector3:
	return -global_transform.basis.y.normalized()


## The doors stand open round a seated cartridge (RetroSystem calls these).
func on_media_inserted(_cartridge: Node) -> void:
	show_doors(true)


func on_media_cleared() -> void:
	show_doors(false)


func body_boxes() -> Array[AABB]:
	var split := HD_MM - 125.0
	return [AABB(Vector3(-189.0, 0.0, split), Vector3(378.0, 36.0, HD_MM - split)),
		AABB(Vector3(-189.0, 0.0, -HD_MM), Vector3(378.0, TOP, split + HD_MM))]
