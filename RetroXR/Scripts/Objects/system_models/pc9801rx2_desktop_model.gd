## RetroSystemModelPc9801Rx2 -- a primitive NEC PC-9801RX2 (1988), the desktop unit, at the sizes of
## RetroXR-models' nec/pc98/console (README "Nodes", params.py; the GLB frame: Y up from the table,
## +Z the front, the middle of the plan at x 0). Built in code; nothing is loaded.
##
##   the case    380 x 150 x 335 on four round feet: a cream plastic bezel 22 deep, a grayer steel
##               cover behind it, the top falling 6.4 to the front;
##   the front   two 5.25-inch drives at the right, the badge, thirteen grooves running out along a
##               wave, and under them a recess with KEYBOARD (8-pin mini-DIN) and MOUSE (DE-9), RESET
##               and the 12/10 MHz clock slide, the DIP switches' cover, POWER;
##   drive 1     the machine's: a disk goes in along -Z label up (Disk1Anchor, FloppySeat) and its
##               lever turns down behind it; the lever turned back up lets the disk out;
##   drive 2     drawn only: a machine has one slot in this game;
##   the back    ANALOG RGB (DA-15: the monitor's lead), the C14 inlet; DIGITAL RGB, the floppy,
##               RS-232C and PRINTER ports, two AC outlets, the fan and the card slots, drawn only.
##
## The keyboard is a unit of its own (ExpansionCatalog "pc98_keyboard"), typed through UnitKeyboard.
## np2kai reports no drive activity (it has no LED interface), so neither drive's lamp ever lights.
class_name RetroSystemModelPc9801Rx2
extends RetroSystemModelC64Wedge

const MM := 0.001
const HALF_W := 190.0
const FRONT := 167.5
const DEPTH := 335.0
const FOOT_H := 7.1
const TOP_FRONT := 143.6
const TOP_REAR := 150.0
const BEZEL := 22.0
## The back's plate, 1.5 inside the cover's rim.
const PLATE_Z := -166.0
const PLATE_IN := 1.5

const PLASTIC := Color8(212, 203, 182)
const STEEL := Color8(205, 203, 194)
const LEVER_C := Color8(226, 221, 206)
const TAN := Color8(206, 178, 134)
const GROOVE_C := Color8(58, 53, 45)
const SLOT_METAL := Color8(178, 182, 181)
const RIBBON_BLUE := Color8(18, 48, 128)
const DARK := Color8(14, 14, 15)
const INK_BLUE := Color8(52, 60, 78)
const INK_GRAY := Color8(150, 146, 134)
const PORT_NICKEL := Color8(176, 176, 170)
const PIN_C := Color8(205, 170, 80)
const INLET_KIND := "c14"

## The anchors (README "Nodes", mm there).
const KEYBOARD := Vector3(-141.1, 22.3, 156.0)
const MOUSE := Vector3(-105.7, 22.83, 159.0)
const ANALOG_RGB := Vector3(100.7, 22.6, -169.8)
const DIGITAL_RGB := Vector3(64.7, 26.7, -164.2)
const FLOPPY := Vector3(-14.8, 24.9, -169.7)
const SERIAL := Vector3(-88.8, 22.9, -169.8)
const PRINTER := Vector3(-145.3, 24.4, -169.7)
const POWER_IN := Vector3(154.1, 24.6, -167.2)
const OUTLETS := [Vector3(166.3, 47.7, -166.4), Vector3(133.0, 47.7, -166.4)]
const POWER_KEY := Vector3(169.1, 20.25, 167.2)
const RESET_KEY := Vector3(-57.45, 19.05, 160.0)
const CLOCK := Vector3(-37.05, 19.55, 160.0)
## Each drive: its lever's pivot, the disk's anchor (the disk all the way in), its lamp.
const LEVERS := [Vector3(130.4, 121.0, 167.65), Vector3(130.4, 78.2, 167.65)]
const DISKS := [Vector3(100.95, 109.7, 85.65), Vector3(100.95, 66.9, 85.65)]
const DRIVE_LAMPS := [Vector3(54.75, 122.25, 167.5), Vector3(54.75, 79.45, 167.5)]
const POWER_LAMP := Vector3(-167.85, 86.4, 167.5)
const DISK_LAMP := Vector3(-147.5, 86.4, 167.5)
## Label up, the disk's head window (-Y) into the drive.
const DISK_525_BASIS := Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0))
const DISK_ACROSS := 135.7
const EJECT_POP := 0.030
## A lever is level to let a disk in or out and turns down (clockwise, seen from the front) behind it.
const LOCK_TURN := -PI * 0.5
const LEVER_SEC := 0.18

## The grooves: thirteen, 1.45 high, 3.83 apart, from the left end to the wave.
const GROOVES := 13
const GROOVE_TOP := 79.0 + FOOT_H
const GROOVE_PITCH := 3.83
const WAVE := [Vector2(-91.5, 87.5), Vector2(-72.1, 84.0), Vector2(-53.1, 75.3), Vector2(-27.9, 63.6), Vector2(-11.7, 56.2),
	Vector2(5.0, 50.7), Vector2(23.8, 48.7)]

var _levers: Array[MeshInstance3D] = []
var _lever_tween: Tween = null
var _power_cap: MeshInstance3D = null
var _reset_cap: MeshInstance3D = null


func _init() -> void:
	hw = HALF_W * MM
	hd = FRONT * MM
	floor_h = 0.0
	band_top = TOP_FRONT * MM
	case_color = PLASTIC
	port_anchors = [MOUSE * MM]
	power_anchor = POWER_IN * MM
	av_anchor = ANALOG_RGB * MM
	av_port_scene = "res://Scenes/Objects/cables/pc98_rgb_port.tscn"
	keys = []
	key_meta = &"pc98_key"
	log_tag = "PC-9801RX2"
	led_at = POWER_LAMP * MM
	led_lit = 1.6


## Its keyboard is its own object on a lead (ExpansionCatalog "pc98_keyboard").
func _build_keyboard() -> void:
	pass


# --- the case -------------------------------------------------------------------

static func _cut_mm(f0: float, f1: float, h0: float, h1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(f0, h0) * MM, Vector2(f1, h0) * MM, Vector2(f1, h1) * MM, Vector2(f0, h1) * MM])


## Every opening of the front and the back: [x0, x1, how far behind the front from, to, bottom, top], mm.
static func openings_mm() -> Array:
	var out: Array = [
		[-190.5, -24.6, -5.0, 6.0, -5.0, 32.6],              # the connectors' recess
		[KEYBOARD.x - 7.15, KEYBOARD.x + 7.15, 5.0, 16.0, KEYBOARD.y - 7.15, KEYBOARD.y + 7.15],
		[-122.3, -89.1, 5.0, 15.0, 14.6, 31.0],              # MOUSE's window
		[-65.0, -49.9, 5.0, 12.0, 15.4, 22.7],               # RESET's
		[-40.5, -30.0, 5.0, 12.0, 15.9, 23.2],               # the clock slide's
		[159.6, 178.6, -5.0, 6.0, 11.6, 28.9],               # POWER's
		[-188.4, 188.4, DEPTH - PLATE_IN, DEPTH + 5.0, FOOT_H + 1.6, 148.4],  # inside the cover's rim
	]
	var inlet := ConnectorShapes.iec_cutout(INLET_KIND) * 0.5
	out.append([POWER_IN.x - inlet.x, POWER_IN.x + inlet.x, DEPTH - 24.0, DEPTH + 5.0, POWER_IN.y - inlet.y, POWER_IN.y + inlet.y])
	for disk: Vector3 in DISKS:
		out.append([86.2, 161.6, -5.0, 4.0, disk.y - 17.8, disk.y + 33.8])    # the lever's band
		out.append([28.3, 187.2, -5.0, 8.0, disk.y - 7.0, disk.y + 4.2])      # the finger trough
		out.append([33.1, 168.8, -5.0, 152.0, disk.y - 1.8, disk.y + 1.8])    # the slot
	return out


func _build_case() -> void:
	var b := {}
	# The side's profile (f behind the front, height): the bezel and the cover, one line on top.
	var top := func(f: float) -> float: return lerpf(TOP_FRONT, TOP_REAR, f / DEPTH)
	var bezel: Array[Vector2] = [Vector2(0.0, FOOT_H + 2.0) * MM]
	for i in 6:
		var a := PI * 0.5 * float(i) / 5.0
		bezel.append(Vector2(7.0 - 7.0 * cos(a), TOP_FRONT - 7.0 + 7.0 * sin(a)) * MM)
	bezel.append(Vector2(BEZEL, top.call(BEZEL)) * MM)
	bezel.append(Vector2(BEZEL, FOOT_H) * MM)
	bezel.append(Vector2(2.0, FOOT_H) * MM)
	var cover: Array[Vector2] = [Vector2(BEZEL, FOOT_H) * MM, Vector2(BEZEL, top.call(BEZEL)) * MM,
		Vector2(DEPTH - 2.0, TOP_REAR) * MM, Vector2(DEPTH, TOP_REAR - 2.0) * MM, Vector2(DEPTH, FOOT_H) * MM]
	# Slab by slab across, each with the openings that pass through it.
	var holes := openings_mm()
	var xs: Array[float] = [-HALF_W, HALF_W]
	for h: Array in holes:
		for x: float in [float(h[0]), float(h[1])]:
			if x > -HALF_W and x < HALF_W and not xs.has(x):
				xs.append(x)
	xs.sort()
	for i in xs.size() - 1:
		var mid := (xs[i] + xs[i + 1]) * 0.5
		var cuts: Array = []
		for h: Array in holes:
			if mid > float(h[0]) and mid < float(h[1]):
				cuts.append(_cut_mm(float(h[2]), float(h[3]), float(h[4]), float(h[5])))
		_prism_cut(_st(b, PLASTIC), bezel, xs[i] * MM, xs[i + 1] * MM, cuts)
		_prism_cut(_st(b, STEEL), cover, xs[i] * MM, xs[i + 1] * MM, cuts)
	for sx: float in [-1.0, 1.0]:
		for z: float in [135.0, -135.0]:
			_tube(_st(b, DARK), Vector3(140.0 * sx, FOOT_H + 0.2, z) * MM, Vector3.DOWN, 8.0 * MM, (FOOT_H + 0.2) * MM)
	_commit(b, "Case")


## How far right the groove at height `h` runs: to the wave, or past its foot to the right end.
static func groove_end(h: float) -> float:
	for i in WAVE.size() - 1:
		var a: Vector2 = WAVE[i]
		var c: Vector2 = WAVE[i + 1]
		if h <= a.y and h >= c.y:
			return lerpf(a.x, c.x, (a.y - h) / (a.y - c.y))
	return 185.8 if h < 48.7 else -91.5


# --- the details ------------------------------------------------------------------

func _build_details() -> void:
	var b := {}
	var z := FRONT + 0.05
	var strip := func(color: Color, x0: float, x1: float, y0: float, y1: float, at := z, thick := 0.15) -> void:
		_box(_st(b, color), Vector3(x0, y0, at - 0.1) * MM, Vector3(x1, y1, at + thick) * MM)
	for i in GROOVES:
		var y := GROOVE_TOP - GROOVE_PITCH * float(i)
		var end := groove_end(y)
		# POWER's and DISK's lamps stand in the first groove.
		strip.call(GROOVE_C, -185.8, end, y - 0.72, y + 0.72)
	# The drives: the slot's dark lining, the lever.
	for i in 2:
		var disk: Vector3 = DISKS[i]
		var cavity := _st(b, Color(0.03, 0.03, 0.03))
		for s: float in [-1.0, 1.0]:
			var y := disk.y + 1.75 * s
			_quad(cavity, Vector3(33.2, y, 17.0) * MM, Vector3(168.7, y, 17.0) * MM, Vector3(168.7, y, 158.0) * MM,
				Vector3(33.2, y, 158.0) * MM, Vector3.DOWN * s)
		var lamp: Vector3 = DRIVE_LAMPS[i]
		strip.call(Color8(70, 22, 20), lamp.x - 2.55, lamp.x + 2.55, lamp.y - 0.95, lamp.y + 0.95)
		_print("DriveNumber%d" % (i + 1), str(i + 1), Vector3(47.8, lamp.y, z + 0.3) * MM, Basis.IDENTITY, 0.0055, INK_BLUE)
		var lever := MeshInstance3D.new()
		lever.name = "Lever%d" % (i + 1)
		lever.mesh = _lever_mesh()
		lever.set_surface_override_material(0, _mat(LEVER_C, 0.45))
		add_child(lever)
		lever.position = (LEVERS[i] as Vector3) * MM
		_levers.append(lever)
	strip.call(Color8(70, 22, 20), DISK_LAMP.x - 2.9, DISK_LAMP.x + 2.9, DISK_LAMP.y - 0.65, DISK_LAMP.y + 0.65, z + 0.1)
	# The DIP switches' cover: a line round it and its finger mark.
	for r: Array in [[-20.3, 107.0, 32.0, 32.4], [-20.3, -19.9, 8.7, 32.0], [106.6, 107.0, 8.7, 32.0]]:
		strip.call(INK_GRAY, r[0], r[1], r[2], r[3])
	_box(_st(b, TAN), Vector3(CLOCK.x - 2.45, CLOCK.y - 3.35, 155.6) * MM, Vector3(CLOCK.x + 2.45, CLOCK.y + 3.35, 160.0) * MM)
	_build_front_ports(b)
	_build_back(b)
	_commit(b, "Details", {PORT_NICKEL.to_html(): 0.4, SLOT_METAL.to_html(): 0.45})
	_power_cap = _cap("PowerButton", Vector3(17.8, 16.1, 5.0), POWER_KEY, PLASTIC)
	_reset_cap = _cap("ResetButton", Vector3(13.9, 6.3, 4.0), RESET_KEY, LEVER_C)
	var lens := MeshInstance3D.new()
	lens.name = "PowerLed"
	var window := BoxMesh.new()
	window.size = Vector3(0.0053, 0.0013, 0.0004)
	lens.mesh = window
	lens.set_surface_override_material(0, _mat(Color8(20, 60, 26), 0.2))
	add_child(lens)
	lens.position = led_at + Vector3(0.0, 0.0, 0.0003)
	_power_light_mesh = lens
	prep_power_light(Color(0.1, 1.0, 0.2), Color(0.1, 1.0, 0.2), led_glow_energy(), led_lit)
	lift_power_glow(Vector3.BACK)
	# The printing.
	_print("Badge", "NEC  PC-9801RX", Vector3(-142.35, 121.5, z + 0.3) * MM, Basis.IDENTITY, 0.0093, INK_BLUE)
	_print("BadgeSub", "PERSONAL COMPUTER", Vector3(-131.0, 114.8, z + 0.3) * MM, Basis.IDENTITY, 0.0036, INK_BLUE)
	_print("PowerName", "POWER", Vector3(POWER_LAMP.x, 92.0, z + 0.3) * MM, Basis.IDENTITY, 0.0038, INK_BLUE)
	_print("DiskName", "DISK", Vector3(DISK_LAMP.x, 92.0, z + 0.3) * MM, Basis.IDENTITY, 0.0038, INK_BLUE)
	for row: Array in [["KEYBOARD", KEYBOARD.x], ["MOUSE", MOUSE.x], ["RESET", RESET_KEY.x], ["12", -39.2], ["10", -31.1]]:
		_print("Name%s" % row[0], row[0], Vector3(float(row[1]), 10.9, FRONT - 6.0 + 0.3) * MM, Basis.IDENTITY, 0.0034, INK_GRAY)
	_print("NamePower", "POWER", Vector3(148.5, 13.5, z + 0.3) * MM, Basis.IDENTITY, 0.0034, INK_GRAY)
	_build_markers()


## A lever, level: 33.4 long from the rod it turns about, which is near its left end.
static func _lever_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(-4.8, -6.7, 0.0) * MM, Vector3(28.6, 4.8, 3.3) * MM)
	return st.commit()


## A key of the front: its middle at `at`'s x and y, its face at `at`'s z.
func _cap(cap_name: String, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var cap := MeshInstance3D.new()
	cap.name = cap_name
	var box := BoxMesh.new()
	box.size = size * MM
	cap.mesh = box
	cap.set_surface_override_material(0, _mat(color, 0.5))
	add_child(cap)
	cap.position = (at - Vector3(0.0, 0.0, size.z * 0.5)) * MM
	return cap


## The sockets' colors. KEYBOARD's mini-DIN and MOUSE's DE-9 in their windows.
func _build_front_ports(b: Dictionary) -> void:
	var roles := {"metal": PORT_NICKEL, "core": DARK, "cavity": Color(0.02, 0.02, 0.02), "pin": PIN_C, "gold": PIN_C, "shell": PLASTIC}
	var ks := _connector_sink(b, Transform3D(Basis.IDENTITY, KEYBOARD * MM), roles)
	var out := FRONT - 6.0 - KEYBOARD.z
	ConnectorShapes.square_to_circle(ks, "shell", 14.3, 7.1, out)
	ConnectorShapes.walls(ks, "cavity", ConnectorShapes.circle(7.1, 24), -4.0, out, true)
	ConnectorShapes.mini_din_socket(ks, 7.1)
	var ms := _connector_sink(b, Transform3D(Basis.IDENTITY, MOUSE * MM), roles)
	ConnectorShapes.dsub_socket(ms, "E", false, -4.6, true)
	ConnectorShapes.face(ms, "cavity", ConnectorShapes.rrect(33.1, 16.3, 0.0, 0, Vector2(0.0, -0.03)), -5.6)


func _build_back(b: Dictionary) -> void:
	var roles := {"metal": PORT_NICKEL, "core": DARK, "cavity": Color(0.02, 0.02, 0.02), "pin": PIN_C, "gold": PIN_C, "shell": STEEL}
	var plate := func(color: Color, x0: float, x1: float, y0: float, y1: float, proud := 0.2) -> void:
		_box(_st(b, color), Vector3(x0, y0, PLATE_Z - proud) * MM, Vector3(x1, y1, PLATE_Z + 0.1) * MM)
	# ANALOG RGB (DA-15) and RS-232C (DB-25), their shells 3.8 out of the plate.
	plate.call(SLOT_METAL, 78.8, 121.6, 14.7, 30.1)
	plate.call(SLOT_METAL, -116.6, -59.4, 14.7, 29.9)
	for row: Array in [[ANALOG_RGB, "A"], [SERIAL, "B"]]:
		var s := _connector_sink(b, _rear_frame((row[0] as Vector3) * MM), roles)
		ConnectorShapes.dsub_socket(s, row[1], false, -2.8, true)
	ConnectorShapes.din_socket(_connector_sink(b, _rear_frame((DIGITAL_RGB + Vector3(0.0, 0.0, -2.8)) * MM), roles), "262", 1.0, 0.8)
	# The two ribbon ports: a blue mouth on a metal plate.
	for row: Array in [[FLOPPY, 83.2, 17.7, 63.0], [PRINTER, 44.8, 18.1, 23.0]]:
		var at: Vector3 = row[0]
		plate.call(SLOT_METAL, at.x - float(row[1]) * 0.5, at.x + float(row[1]) * 0.5, at.y - float(row[2]) * 0.5, at.y + float(row[2]) * 0.5)
		var half := float(row[3]) * 0.5
		plate.call(RIBBON_BLUE, at.x - half, at.x + half, at.y - 5.4, at.y + 5.4, 3.7)
		plate.call(DARK, at.x - half + 3.0, at.x + half - 3.0, at.y - 2.7, at.y + 2.7, 3.8)
	ConnectorShapes.iec_inlet(_connector_sink(b, _rear_frame(POWER_IN * MM), roles), INLET_KIND, 0.0, true)
	for at: Vector3 in OUTLETS:
		plate.call(DARK, at.x - 12.4, at.x + 12.4, at.y - 7.85, at.y + 7.85, 1.5)
		for sx: float in [-6.35, 6.35]:
			plate.call(Color(0.0, 0.0, 0.0), at.x + sx - 0.9, at.x + sx + 0.9, at.y - 4.0, at.y + 4.0, 1.6)
	# The fan's slots, the card slots' covers, the memory slot's blank.
	for row: Array in [[105.5, 130.2], [77.3, 102.2], [49.4, 74.2]]:
		for i in 14:
			var x := 31.5 + 5.7 * float(i)
			plate.call(DARK, x, x + 3.7, row[0], row[1], 0.15)
	plate.call(DARK, -138.2, 28.9, 36.7, 139.3, 0.1)
	for i in 4:
		var top := 138.3 - 25.4 * float(i)
		plate.call(STEEL, -137.2, 27.9, top - 24.4, top, 1.0)
		plate.call(SLOT_METAL, -137.2, 27.9, top - 17.4, top - 16.6, 1.1)
	for r: Array in [[-174.8, -147.6, 146.9, 147.5], [-174.8, -147.6, 42.1, 42.7], [-174.8, -174.2, 42.1, 147.5], [-148.2, -147.6, 42.1, 147.5]]:
		plate.call(INK_GRAY, r[0], r[1], r[2], r[3])
	var back := Basis(Vector3.UP, PI)
	for row: Array in [["AnalogRgb", "ANALOG RGB", ANALOG_RGB.x], ["DigitalRgb", "DIGITAL RGB", DIGITAL_RGB.x], ["FloppyDisk", "1MB FLOPPY DISK", FLOPPY.x],
			["Rs232", "RS-232C", SERIAL.x], ["Printer", "PRINTER", PRINTER.x], ["Ac", "AC100V", POWER_IN.x]]:
		_print("Name%s" % row[0], row[1], Vector3(float(row[2]), 11.5, PLATE_Z - 0.3) * MM, back, 0.0034, INK_GRAY)


func _build_markers() -> void:
	var ac := Marker3D.new()
	ac.name = "ACInPort"
	ac.set_meta(&"out", Vector3.FORWARD)
	add_child(ac)
	ac.position = POWER_IN * MM
	# KEYBOARD: the plug in along -Z, its key up.
	var turned := Basis(Vector3.UP, PI)
	for row: Array in [["KeyboardAnchor", KEYBOARD, turned], ["MouseAnchor", MOUSE, turned], ["AnalogRGBAnchor", ANALOG_RGB, Basis.IDENTITY],
			["DigitalRGBAnchor", DIGITAL_RGB, Basis.IDENTITY], ["FloppyAnchor", FLOPPY, Basis.IDENTITY], ["SerialAnchor", SERIAL, Basis.IDENTITY],
			["PrinterAnchor", PRINTER, Basis.IDENTITY], ["PowerAnchor", POWER_IN, Basis.IDENTITY], ["Disk1Anchor", DISKS[0], DISK_525_BASIS],
			["Disk2Anchor", DISKS[1], DISK_525_BASIS], ["FloppySeat", DISKS[0], DISK_525_BASIS]]:
		var m := Marker3D.new()
		m.name = str(row[0])
		add_child(m)
		m.transform = Transform3D(row[2], (row[1] as Vector3) * MM)


# --- the buttons ---------------------------------------------------------------------

## POWER latches in; RESET is the machine's own; EJECT is drive 1's lever.
func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	for row: Array in [[power_btn, _power_cap, 0.0025], [reset_btn, _reset_cap, 0.002], [eject_btn, drive_lever(0), 0.0008]]:
		var btn := row[0] as VRButton
		var cap := row[1] as MeshInstance3D
		if btn == null or cap == null:
			continue
		btn.set_active(true)
		btn.depress_depth = float(row[2])
		btn.set_latched_pressed(false)
		btn.position = cap.position
		btn.set_button_mesh(cap)
		btn.depress_axis = Vector3.FORWARD
		var lbl := btn.get_node_or_null("ButtonLabel") as Label3D
		if lbl != null:
			lbl.hide()


# --- the drives ----------------------------------------------------------------------

func accepted_media_kinds() -> Array:
	return [MediaForm.KIND_FLOPPY_525]


func has_eject_button() -> bool:
	return true


func has_cartridge_eject() -> bool:
	return true


## Drive `i`'s lever, whatever has taken it in hand.
func drive_lever(i: int) -> MeshInstance3D:
	return _levers[i] if i < _levers.size() and is_instance_valid(_levers[i]) else null


## Drive 1's lever down behind a disk, or level.
func turn_lever(down: bool) -> void:
	var lever := drive_lever(0)
	if lever == null:
		return
	if _lever_tween != null and _lever_tween.is_valid():
		_lever_tween.kill()
	var to := LOCK_TURN if down else 0.0
	if not is_inside_tree():
		lever.rotation.z = to
		return
	_lever_tween = create_tween()
	_lever_tween.tween_property(lever, "rotation:z", to, LEVER_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func on_media_inserted(_cartridge: Node) -> void:
	turn_lever(true)


func on_media_cleared() -> void:
	turn_lever(false)


## The lever turned up: the disk comes out of the front by EJECT_POP (CartridgeEjector).
func eject_cartridge(slot: XRToolsSnapZone) -> RigidBody3D:
	turn_lever(false)
	var ej := CartridgeEjector.of(self)
	ej.direction = Vector3.BACK
	ej.lift = EJECT_POP
	ej.clear = 0.16
	var disk := ej.eject(slot)
	print("[%s] drive 1's lever up: %s" % [log_tag, str(disk.name) + " let out" if disk != null else "no disk in it"])
	return disk


func configure_cartridge_slot(slot: Node3D) -> void:
	var seat := get_node_or_null("FloppySeat") as Node3D
	if seat != null:
		slot.transform = seat.transform
	var zone := slot as XRToolsSnapZone
	if zone != null:
		zone.grab_distance = 0.1
	var visual := slot.get_node_or_null("SlotVisual") as MeshInstance3D
	if visual != null:
		visual.hide()


func cartridge_middle() -> Vector3:
	var seat := get_node_or_null("FloppySeat") as Node3D
	return seat.position if seat != null else Vector3.ZERO


func get_cartridge_insert_direction() -> Vector3:
	return -global_transform.basis.z.normalized()


# --- the leads and the ports ------------------------------------------------------------

func configure_lead_socket(connector: String, socket: Node3D, index := 0, count := 1) -> void:
	var anchor := get_node_or_null("KeyboardAnchor") as Node3D if connector == "pc98_keyboard_plug" else null
	if anchor == null:
		super(connector, socket, index, count)
		return
	place_lead_socket_at(socket, anchor)


## Only a key the keyboard has reaches the core, from whatever keyboard: F12 opens np2kai's own menu.
## A PC keyboard has no @ of its own: its ` is where the PC-9800's is not, and types it.
func core_key_code(code: int, _down: bool) -> int:
	if code == 96:
		return 64
	for row: Array in Pc98KeyboardBody.KEYS:
		if int(row[2]) == code:
			return code
	return -1


## MOUSE looks out of the front, its wide side up.
func configure_controller_ports(port_zones: Array) -> void:
	for i in mini(port_zones.size(), port_anchors.size()):
		var zone: Node3D = port_zones[i]
		if zone != null:
			zone.transform = Transform3D(Basis(Vector3.BACK, PI), port_anchors[i])
	hide_port_placeholders(port_zones)


func mouse_claims_port() -> bool:
	return false


func mouse_libretro_port(socket: int) -> int:
	return 0 if socket == 0 else -1


## Picture only: the machine's sound is its own loudspeaker's.
func av_port_channels() -> Array:
	return [RcaPort.Channel.VIDEO]


func audio_gate() -> Dictionary:
	return {"gated": true, "left": true, "right": true}


## Behind the grooves of the front (where the loudspeaker is was not found).
func audio_speaker_positions() -> PackedVector3Array:
	return PackedVector3Array([Vector3(-0.12, 0.06, 0.16), Vector3(-0.10, 0.06, 0.16)])


# --- placement ----------------------------------------------------------------------

## The case above the connectors' recess, and under it the recess's floor and the rest: a hand and
## the desktop pointer reach what stands in the recess.
func configure_collision(host: Node3D) -> void:
	var box := AABB(Vector3(-HALF_W, 32.6, -FRONT) * MM, Vector3(HALF_W * 2.0, TOP_FRONT - 32.6, DEPTH - 3.5) * MM)
	var parts := {
		"RecessShape3D": AABB(Vector3(-HALF_W, 0.0, -FRONT) * MM, Vector3(HALF_W - 24.6, 32.6, DEPTH - 10.0) * MM),
		"FootShape3D": AABB(Vector3(-24.6, 0.0, -FRONT) * MM, Vector3(HALF_W + 24.6, 32.6, DEPTH - 2.0) * MM),
	}
	for path in ["CollisionShape3D", "PointerArea/CollisionShape3D"]:
		var col := host.get_node_or_null(path) as CollisionShape3D
		if col == null or not (col.shape is BoxShape3D):
			continue
		col.shape = col.shape.duplicate()
		(col.shape as BoxShape3D).size = box.size
		col.position = box.get_center()
		var body := col.get_parent()
		if body == null:
			continue
		for part: String in parts:
			if body.has_node(part):
				continue
			var extra := CollisionShape3D.new()
			extra.name = part
			var shape := BoxShape3D.new()
			shape.size = (parts[part] as AABB).size
			extra.shape = shape
			body.add_child(extra)
			extra.position = (parts[part] as AABB).get_center()
