## RetroSystemModelApple2e -- a primitive Apple IIe, at the sizes of RetroXR-models'
## apple/apple2/console (README "Empties", params.py, exports/keymap.json; the GLB frame:
## meters, Y up from the table, +Z the front). Built in code; nothing is loaded.
##
## The C64's wedge (RetroSystemModelC64Wedge) supplies how a computer with its keyboard in
## its case behaves (a VRButton on every cap, sent to the core while the machine is on). What
## the IIe is, is built here:
##
##   the case       384 x 456 x 118: the nose, the raised keyboard deck sloped 13.6 degrees,
##                  the shelf and the step behind it, the lid's slope up to the ridge and its
##                  flat top (MonitorSeat: a monitor or two drives stand there);
##   the keys       63, pressed 3.6 along the plate's normal; CAPS LOCK latches; RESET is
##                  END, AppleWin's reset key (the real one needs CONTROL held);
##   the back       VIDEO (a phono, composite), the cassette jacks (drawn), the game port's
##                  DE-9, the supply's C14 inlet and its rocker, and the openings the Disk
##                  II drives' ribbons go in (Drive1CordAnchor, Drive2CordAnchor);
##   the sound      a speaker under the case and no jack for it: the machine is heard from
##                  itself, whatever its picture reaches (audio_gate, audio_speaker_positions).
##
## The computer has no slot of its own: its disks go in its drives. The row yields to a
## mod's own Apple IIe.
class_name RetroSystemModelApple2e
extends RetroSystemModelC64Wedge

const MM := 0.001
const FRONT_Z := 228.0
## The side profile, (f behind the front, height), mm.
const CASE_MM: Array[Vector2] = [
	Vector2(0.0, 49.5), Vector2(3.0, 57.0), Vector2(8.0, 61.0), Vector2(145.0, 91.0), Vector2(163.0, 94.0),
	Vector2(168.0, 100.8), Vector2(242.0, 118.0), Vector2(440.0, 114.3), Vector2(451.0, 112.0), Vector2(456.0, 104.0),
	Vector2(456.0, 10.0), Vector2(62.4, 8.0),
]
## The keyboard's opening, sunk to its dark plate, in plan: x, and f behind the front.
const OPENING_X := 138.3
const OPENING_F := Vector2(22.6, 118.4)
const PLATE_DROP := 8.0
const RESET_AT := Vector2(150.2, 107.8)
## The steel panel in the case's back, set in 3.
const PANEL_X := 149.0
const PANEL_TOP := 91.0
const PANEL_IN := 3.0

const VIDEO := Vector3(135.3, 26.0, -225.9)
const CASSETTE_OUT := Vector3(123.0, 24.7, -225.9)
const CASSETTE_IN := Vector3(113.1, 24.7, -225.9)
const GAME_PORT := Vector3(92.0, 24.2, -226.2)
const MAINS := Vector3(-100.2, 24.8, -226.6)
const DRIVE_1 := Vector3(16.1, 60.4, -226.1)
const DRIVE_2 := Vector3(-34.1, 60.4, -226.1)
const ROCKER := Vector3(-134.9, 29.0, -223.0)
const SEAT := Vector3(0.0, 115.34, -102.0)
## The slots over the speaker, under the case's front.
const SPEAKER := Vector3(-83.5, 8.0, 124.0)
## The openings' snap-in covers: x, height of the middle, width, height.
const COVERS := [[134.7, 58.5, 16.0, 44.0], [111.7, 58.5, 16.0, 44.0], [88.6, 58.5, 16.0, 44.0], [65.5, 58.5, 16.0, 44.0],
	[39.5, 65.9, 17.0, 30.0], [39.1, 29.5, 17.0, 30.5], [16.1, 54.4, 17.3, 53.0], [-7.1, 65.9, 17.0, 30.0],
	[-7.5, 29.5, 17.0, 30.5], [-34.1, 54.4, 17.3, 53.0], [-57.7, 54.4, 17.3, 53.0], [-110.1, 71.6, 53.0, 18.0]]

const BEIGE := Color8(206, 200, 180)
const PAN := Color8(84, 78, 70)
const KEY := Color8(116, 112, 98)
const SPACE_BAR := Color8(138, 134, 116)
const KEY_WELL := Color8(40, 37, 33)
const SUPPLY := Color8(176, 156, 96)
const PLUG_BLACK := Color8(24, 24, 24)
const PLUG_METAL := Color8(188, 188, 184)
const DARK := Color(0.02, 0.02, 0.02)

const APPLE_TRAVEL := 0.0036
## The lamp's window, lit green-white.
const LAMP_COLOR := Color(0.75, 1.0, 0.6)

const KEYS_APPLE2E: Array = [
	["ESC", "Esc", 27, Vector3(-0.1286, 0.095871, 0.1223), 1, false],
	["1", "!\n1", 49, Vector3(-0.1095, 0.095871, 0.1223), 1, false],
	["2", "@\n2", 50, Vector3(-0.0905, 0.095871, 0.1223), 1, false],
	["3", "#\n3", 51, Vector3(-0.0714, 0.095871, 0.1223), 1, false],
	["4", "$\n4", 52, Vector3(-0.0524, 0.095871, 0.1223), 1, false],
	["5", "%\n5", 53, Vector3(-0.0333, 0.095871, 0.1223), 1, false],
	["6", "^\n6", 54, Vector3(-0.0143, 0.095871, 0.1223), 1, false],
	["7", "&\n7", 55, Vector3(0.0048, 0.095871, 0.1223), 1, false],
	["8", "*\n8", 56, Vector3(0.0238, 0.095871, 0.1223), 1, false],
	["9", "(\n9", 57, Vector3(0.0429, 0.095871, 0.1223), 1, false],
	["0", ")\n0", 48, Vector3(0.0619, 0.095871, 0.1223), 1, false],
	["MINUS", "_\n-", 45, Vector3(0.0810, 0.095871, 0.1223), 1, false],
	["EQUALS", "+\n=", 61, Vector3(0.1000, 0.095871, 0.1223), 1, false],
	["DELETE", "Delete", 8, Vector3(0.1238, 0.095871, 0.1223), 1.5, false],
	["TAB", "Tab", 9, Vector3(-0.1238, 0.091392, 0.1408), 1.5, false],
	["Q", "Q", 113, Vector3(-0.1000, 0.091392, 0.1408), 1, false],
	["W", "W", 119, Vector3(-0.0810, 0.091392, 0.1408), 1, false],
	["E", "E", 101, Vector3(-0.0619, 0.091392, 0.1408), 1, false],
	["R", "R", 114, Vector3(-0.0429, 0.091392, 0.1408), 1, false],
	["T", "T", 116, Vector3(-0.0238, 0.091392, 0.1408), 1, false],
	["Y", "Y", 121, Vector3(-0.0048, 0.091392, 0.1408), 1, false],
	["U", "U", 117, Vector3(0.0143, 0.091392, 0.1408), 1, false],
	["I", "I", 105, Vector3(0.0333, 0.091392, 0.1408), 1, false],
	["O", "O", 111, Vector3(0.0524, 0.091392, 0.1408), 1, false],
	["P", "P", 112, Vector3(0.0714, 0.091392, 0.1408), 1, false],
	["LBRACKET", "{\n[", 91, Vector3(0.0905, 0.091392, 0.1408), 1, false],
	["RBRACKET", "}\n]", 93, Vector3(0.1095, 0.091392, 0.1408), 1, false],
	["BACKSLASH", "|\n\\", 92, Vector3(0.1286, 0.091392, 0.1408), 1, false],
	["CONTROL", "Control", 306, Vector3(-0.1214, 0.086913, 0.1593), 1.75, false],
	["A", "A", 97, Vector3(-0.0952, 0.086913, 0.1593), 1, false],
	["S", "S", 115, Vector3(-0.0762, 0.086913, 0.1593), 1, false],
	["D", "D", 100, Vector3(-0.0572, 0.086913, 0.1593), 1, false],
	["F", "F", 102, Vector3(-0.0381, 0.086913, 0.1593), 1, false],
	["G", "G", 103, Vector3(-0.0191, 0.086913, 0.1593), 1, false],
	["H", "H", 104, Vector3(0.0000, 0.086913, 0.1593), 1, false],
	["J", "J", 106, Vector3(0.0191, 0.086913, 0.1593), 1, false],
	["K", "K", 107, Vector3(0.0381, 0.086913, 0.1593), 1, false],
	["L", "L", 108, Vector3(0.0572, 0.086913, 0.1593), 1, false],
	["SEMICOLON", ":\n;", 59, Vector3(0.0762, 0.086913, 0.1593), 1, false],
	["QUOTE", "\"\n'", 39, Vector3(0.0952, 0.086913, 0.1593), 1, false],
	["RETURN", "Return", 13, Vector3(0.1214, 0.086913, 0.1593), 1.75, false],
	["LSHIFT", "Shift", 304, Vector3(-0.1167, 0.082410, 0.1779), 2.25, false],
	["Z", "Z", 122, Vector3(-0.0857, 0.082410, 0.1779), 1, false],
	["X", "X", 120, Vector3(-0.0667, 0.082410, 0.1779), 1, false],
	["C", "C", 99, Vector3(-0.0476, 0.082410, 0.1779), 1, false],
	["V", "V", 118, Vector3(-0.0286, 0.082410, 0.1779), 1, false],
	["B", "B", 98, Vector3(-0.0095, 0.082410, 0.1779), 1, false],
	["N", "N", 110, Vector3(0.0095, 0.082410, 0.1779), 1, false],
	["M", "M", 109, Vector3(0.0286, 0.082410, 0.1779), 1, false],
	["COMMA", "<\n,", 44, Vector3(0.0476, 0.082410, 0.1779), 1, false],
	["PERIOD", ">\n.", 46, Vector3(0.0667, 0.082410, 0.1779), 1, false],
	["SLASH", "?\n/", 47, Vector3(0.0857, 0.082410, 0.1779), 1, false],
	["RSHIFT", "Shift", 303, Vector3(0.1167, 0.082410, 0.1779), 2.25, false],
	["CAPSLOCK", "Caps\nLock", 301, Vector3(-0.1286, 0.077931, 0.1964), 1, true],
	["GRAVE", "~\n`", 96, Vector3(-0.1095, 0.077931, 0.1964), 1, false],
	["OPENAPPLE", "○", 308, Vector3(-0.0714, 0.077931, 0.1964), 1, false],
	["SPACE", "", 32, Vector3(-0.0095, 0.077931, 0.1964), 5.5, false],
	["CLOSEDAPPLE", "●", 307, Vector3(0.0524, 0.077931, 0.1964), 1, false],
	["LEFT", "←", 276, Vector3(0.0714, 0.077931, 0.1964), 1, false],
	["RIGHT", "→", 275, Vector3(0.0905, 0.077931, 0.1964), 1, false],
	["DOWN", "↓", 274, Vector3(0.1095, 0.077931, 0.1964), 1, false],
	["UP", "↑", 273, Vector3(0.1286, 0.077931, 0.1964), 1, false],
	["RESET", "Reset", 279, Vector3(0.1502, 0.091418, 0.1211), 0.75, false],
]


func _init() -> void:
	hw = 0.192
	hd = FRONT_Z * MM
	floor_h = 0.006
	band_top = 0.118
	case_color = BEIGE
	port_anchors = [GAME_PORT * MM]
	power_anchor = MAINS * MM
	av_anchor = VIDEO * MM
	press_dir = Vector3(0.0, -0.97192, -0.23531)
	keys = KEYS_APPLE2E
	key_meta = &"apple2_key"
	log_tag = "Apple2e"
	led_at = Vector3(-90.5, 71.2, 197.0) * MM
	led_lit = 1.2
	front_top = 0.062


## The deck's height (mm) `f` mm behind the front.
static func deck_y(f: float) -> float:
	return 67.0 + (f - 23.0) * (23.0 / 95.0)


func top_at(z: float) -> float:
	return deck_y(FRONT_Z - z / MM) * MM


func press() -> Vector3:
	return press_dir.normalized() * APPLE_TRAVEL


## Disks go in the drives, on the computer's ribbon connectors: "none", which no medium is
## (an empty list would take every kind).
func accepted_media_kinds() -> Array:
	return ["none"]


# --- the case -------------------------------------------------------------------

func _build_case() -> void:
	var b := {}
	var shell := _st(b, case_color)
	var body := PackedVector2Array()
	for q: Vector2 in CASE_MM:
		body.append(q * MM)
	# Let in for the steel panel, between the supply's side and the jacks'.
	var panel := PackedVector2Array([Vector2(456.0 - PANEL_IN, 0.0) * MM, Vector2(470.0, 0.0) * MM,
		Vector2(470.0, PANEL_TOP) * MM, Vector2(456.0 - PANEL_IN, PANEL_TOP) * MM])
	# The keyboard's opening, down to its plate.
	var well := PackedVector2Array([_deck(OPENING_F.x, -PLATE_DROP), _deck(OPENING_F.y, -PLATE_DROP),
		Vector2(OPENING_F.y, 200.0) * MM, Vector2(OPENING_F.x, 200.0) * MM])
	# The deck standing proud of the case: rising from the nose, falling to the shelf.
	var deck := PackedVector2Array([Vector2(3.0, 50.0) * MM, Vector2(8.0, 63.4) * MM, Vector2(130.0, 92.9) * MM,
		Vector2(138.0, 91.0) * MM, Vector2(138.0, 50.0) * MM])
	for row: Array in [[-192.0, -177.0, false, []], [-177.0, -PANEL_X, true, []], [-PANEL_X, -OPENING_X, true, [panel]],
			[-OPENING_X, OPENING_X, true, [panel, well]], [OPENING_X, PANEL_X, true, [panel]], [PANEL_X, 177.0, true, []],
			[177.0, 192.0, false, []]]:
		var whole: Array = Geometry2D.merge_polygons(body, deck) if bool(row[2]) else [body]
		for poly: PackedVector2Array in whole:
			if Geometry2D.is_polygon_clockwise(poly) and whole.size() > 1:
				continue
			var pts: Array[Vector2] = []
			for q in poly:
				pts.append(q)
			_prism_cut(shell, pts, float(row[0]) * MM, float(row[1]) * MM, row[3])
	var rubber := _st(b, PLUG_BLACK)
	for at: Vector2 in [Vector2(-164.0, 140.0), Vector2(164.0, 140.0), Vector2(-163.0, -185.0), Vector2(163.0, -185.0)]:
		_box(rubber, Vector3(at.x - 10.0, 0.0, at.y - 10.0) * MM, Vector3(at.x + 10.0, 12.0, at.y + 10.0) * MM)
	_commit(b, "Case")


## A point (f, h), in meters, `up` mm over the deck.
static func _deck(f: float, up: float) -> Vector2:
	return Vector2(f, deck_y(f) + up) * MM


# --- the details ------------------------------------------------------------------

func _build_details() -> void:
	var b := {}
	var cavity := _st(b, DARK)
	var plate := _st(b, KEY_WELL)
	var pan := _st(b, PAN)
	var tilt := Basis(Vector3.RIGHT, atan(23.0 / 95.0))
	# The key plate, and RESET's own hole in the deck.
	var mid_f := (OPENING_F.x + OPENING_F.y) * 0.5
	_box_turned(plate, Vector3(0.0, deck_y(mid_f) - PLATE_DROP + 0.1, FRONT_Z - mid_f) * MM,
		Vector3(OPENING_X * 2.0 - 0.2, 0.4, (OPENING_F.y - OPENING_F.x) / cos(atan(23.0 / 95.0)) - 0.4) * MM, tilt)
	_box_turned(plate, Vector3(RESET_AT.x, deck_y(RESET_AT.y) + 0.3, FRONT_Z - RESET_AT.y) * MM, Vector3(17.6, 0.6, 18.2) * MM, tilt)
	# Eighteen vent slots a side, from the top over the edge.
	for i in 18:
		var f := 257.8 + 10.576 * float(i)
		var z := FRONT_Z - f
		var y := 118.0 - (f - 242.0) * (3.7 / 198.0)
		for s: float in [-1.0, 1.0]:
			_box(cavity, Vector3(minf(174.0 * s, 192.0 * s), y - 0.4, z - 1.75) * MM, Vector3(maxf(174.0 * s, 192.0 * s), y + 0.1, z + 1.75) * MM)
			_box(cavity, Vector3(minf(191.6 * s, 192.1 * s), 77.5, z - 1.75) * MM, Vector3(maxf(191.6 * s, 192.1 * s), y, z + 1.75) * MM)
	_build_rear(b, cavity, pan)
	_commit(b, "Details", {PLUG_METAL.to_html(): 0.35})
	_build_lamp(tilt)
	_build_rocker()
	# The badge plate on the lid's slope: the name in letters, no mark.
	var slope := Basis(Vector3.RIGHT, atan(17.2 / 74.0))
	var badge := MeshInstance3D.new()
	badge.name = "BadgePlate"
	var slab := BoxMesh.new()
	slab.size = Vector3(88.0, 0.4, 23.0) * MM
	badge.mesh = slab
	badge.set_surface_override_material(0, _mat(Color8(34, 33, 32), 0.4))
	add_child(badge)
	badge.transform = Transform3D(slope, Vector3(-95.0, 106.4, FRONT_Z - 191.75) * MM)
	_print("Badge", "apple IIe", badge.position + slope * Vector3(0.0, 0.0004, 0.0), slope * Basis(Vector3.RIGHT, -PI * 0.5), 0.011, Color(0.86, 0.85, 0.8))
	_build_markers()


## The back's panel: the openings' covers, the jacks in their window, the supply's own face.
func _build_rear(b: Dictionary, cavity: SurfaceTool, pan: SurfaceTool) -> void:
	var z := -FRONT_Z + PANEL_IN
	_box(pan, Vector3(-PANEL_X, 8.0, z - 0.2) * MM, Vector3(PANEL_X, PANEL_TOP - 0.2, z) * MM, ["+z"])
	for c: Array in COVERS:
		var x := float(c[0])
		var y := float(c[1]) + 6.0
		_box(pan, Vector3(x - float(c[2]) * 0.5, y - float(c[3]) * 0.5, z - 1.1) * MM, Vector3(x + float(c[2]) * 0.5, y + float(c[3]) * 0.5, z) * MM, ["+z"])
	for i in 7:
		var x := -73.5 + 24.5 * float(i)
		_box(cavity, Vector3(x - 10.5, 86.2, z - 0.25) * MM, Vector3(x + 10.5, 88.6, z) * MM, ["+z"])
	_box(_st(b, SUPPLY), Vector3(-144.2, 6.2, z - 0.5) * MM, Vector3(-74.4, 54.0, z) * MM, ["+z"])
	_box(cavity, Vector3(74.0, 18.3, z - 0.3) * MM, Vector3(143.4, 31.8, z) * MM, ["+z"])
	var roles := {"metal": PLUG_METAL, "core": PLUG_BLACK, "cavity": DARK, "insulator": PLUG_BLACK, "shell": PLUG_BLACK, "gold": GOLD, "pin": PLUG_METAL}
	var panel := z - 0.5
	ConnectorShapes.rca_jack(_connector_sink(b, _rear_frame(VIDEO * MM), roles), panel - VIDEO.z, 5.6, 2.5)
	for at: Vector3 in [CASSETTE_OUT, CASSETTE_IN]:
		var s := _connector_sink(b, _rear_frame(at * MM), roles)
		ConnectorShapes.walls(s, "core", ConnectorShapes.circle(4.0, 16), panel - at.z - 1.0, 0.0)
		ConnectorShapes.band(s, "core", ConnectorShapes.circle(4.0, 16), ConnectorShapes.circle(1.8, 16), 0.0)
		ConnectorShapes.dot(s, "cavity", Vector2.ZERO, 1.8, -0.1, 16)
	ConnectorShapes.dsub_socket(_connector_sink(b, _rear_frame(GAME_PORT * MM), roles), "E", false, GAME_PORT.z - (z - 0.8), true)
	# The inlet stands on the supply's face (SystemPower seats its C14 at ACInPort, the mouth).
	ConnectorShapes.iec_inlet(_connector_sink(b, _rear_frame(MAINS * MM), roles), "c14", MAINS.z * -1.0 + panel, false)
	_box(cavity, Vector3(ROCKER.x - 7.0, ROCKER.y - 14.5, panel - 0.3) * MM, Vector3(ROCKER.x + 7.0, ROCKER.y + 14.5, panel) * MM, ["+z"])


## The power light: a pale window in its beige frame, left of the space bar.
func _build_lamp(tilt: Basis) -> void:
	var frame := MeshInstance3D.new()
	frame.name = "PowerLightFrame"
	var fm := BoxMesh.new()
	fm.size = Vector3(18.7, 12.0, 18.7) * MM
	frame.mesh = fm
	frame.set_surface_override_material(0, _mat(case_color))
	add_child(frame)
	frame.transform = Transform3D(tilt, led_at + tilt * Vector3(0.0, -0.0065, 0.0))
	var lens := MeshInstance3D.new()
	lens.name = "PowerLed"
	var window := BoxMesh.new()
	window.size = Vector3(14.0, 0.6, 15.6) * MM
	lens.mesh = window
	lens.set_surface_override_material(0, _mat(Color8(206, 214, 186), 0.3))
	add_child(lens)
	lens.transform = Transform3D(tilt, led_at + tilt * Vector3(0.0, -0.0004, 0.0))
	_power_light_mesh = lens
	prep_power_light(LAMP_COLOR, LAMP_COLOR, led_glow_energy(), led_lit)
	lift_power_glow(tilt * Vector3.UP)


func _build_rocker() -> void:
	_rocker = MeshInstance3D.new()
	_rocker.name = "PowerSwitch"
	var cap := BoxMesh.new()
	cap.size = Vector3(10.7, 18.4, 6.0) * MM
	_rocker.mesh = cap
	_rocker.set_surface_override_material(0, _mat(PLUG_BLACK, 0.45))
	add_child(_rocker)
	_rocker.position = ROCKER * MM + Vector3(0.0, 0.0, -0.0015)


func _build_markers() -> void:
	var ac := Marker3D.new()
	ac.name = "ACInPort"
	ac.set_meta(&"out", Vector3.FORWARD)
	add_child(ac)
	ac.position = MAINS * MM
	for pair: Array in [["VideoAnchor", VIDEO], ["CassetteOutAnchor", CASSETTE_OUT], ["CassetteInAnchor", CASSETTE_IN],
			["GamePortAnchor", GAME_PORT], ["PowerAnchor", MAINS], ["Drive1CordAnchor", DRIVE_1], ["Drive2CordAnchor", DRIVE_2],
			["PowerSwitchPivot", ROCKER], ["MonitorSeat", SEAT], ["SpeakerAnchor", SPEAKER]]:
		var m := Marker3D.new()
		m.name = str(pair[0])
		add_child(m)
		m.position = (pair[1] as Vector3) * MM


## The caps in the IIe's gray-brown, the space bar a shade lighter.
func _build_keyboard() -> void:
	super()
	for code: int in _caps:
		(cap_of(code) as MeshInstance3D).material_override = _mat(SPACE_BAR if code == 32 else KEY, 0.62)


# --- hookups ----------------------------------------------------------------------

## The rocker beside the inlet, on the back: its upper half in for ON.
func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	for btn: VRButton in [reset_btn, eject_btn]:
		if btn != null:
			btn.set_active(false)
	if _rocker != null:
		build_power_rocker(power_btn, _rocker, Vector3.FORWARD, Vector3.UP, 6.0, rocker_drawn_deg)
	for btn: VRButton in [power_btn, reset_btn, eject_btn]:
		if btn == null:
			continue
		var lbl := btn.get_node_or_null("ButtonLabel") as Label3D
		if lbl != null:
			lbl.hide()


## The Disk II ribbons' two openings.
func configure_lead_socket(connector: String, socket: Node3D, index := 0, count := 1) -> void:
	var anchor := get_node_or_null({"apple2_disk_1": "Drive1CordAnchor", "apple2_disk_2": "Drive2CordAnchor"}.get(connector, "")) as Node3D
	if anchor == null:
		super(connector, socket, index, count)
		return
	place_lead_socket_at(socket, anchor)


## The game port on the back: a plug goes on along +Z, its wide side up.
func configure_controller_ports(port_zones: Array) -> void:
	if not port_zones.is_empty() and port_zones[0] != null:
		var at: Vector3 = port_anchors[0]
		(port_zones[0] as Node3D).transform = Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.BACK, PI), at)
	hide_port_placeholders(port_zones)


func configure_cartridge_slot(slot: Node3D) -> void:
	var visual := slot.get_node_or_null("SlotVisual") as MeshInstance3D
	if visual != null:
		visual.hide()


## A composite picture on one phono jack. The sound has no jack.
func av_port_channels() -> Array:
	return [RcaPort.Channel.VIDEO]


func av_ports_are_multi_way() -> bool:
	return false


func configure_av_ports(ports: Array) -> void:
	super(ports)
	for port: Node3D in ports:
		if "show_jack" in port:
			port.set("show_jack", false)


## The computer's own speaker plays both channels, whatever its video lead reaches.
func audio_gate() -> Dictionary:
	return {"gated": true, "left": true, "right": true}


func audio_speaker_positions() -> PackedVector3Array:
	var at := SPEAKER * MM
	return PackedVector3Array([at, at])


# --- placement ----------------------------------------------------------------------

## Under the keys in front, the shelf and the lid's block behind them.
func configure_collision(host: Node3D) -> void:
	var front := AABB(Vector3(-hw, 0.0, 0.100), Vector3(hw * 2.0, front_top, hd - 0.100))
	var rear := AABB(Vector3(-hw, 0.0, -hd), Vector3(hw * 2.0, 0.1153, 0.055 + hd))
	var shelf := AABB(Vector3(-hw, 0.0, 0.055), Vector3(hw * 2.0, 0.080, 0.045))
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
		for part: Array in [["RearBandShape3D", rear], ["ShelfShape3D", shelf]]:
			var extra := CollisionShape3D.new()
			extra.name = part[0]
			var shape := BoxShape3D.new()
			shape.size = (part[1] as AABB).size
			extra.shape = shape
			body.add_child(extra)
			extra.position = (part[1] as AABB).get_center()
