## RetroSystemModelAmiga1000 -- a primitive Commodore Amiga 1000, the desktop unit, at the
## sizes of RetroXR-models' commodore/amiga1000/console (README "Empties", params.py; the
## GLB frame: meters, Y up from the table, +Z the front, the middle of the plan at x 0).
## Built in code from boxes, prisms and tubes; nothing is loaded.
##
##   the case       451 x 108 x 330: the box (its underside at 37, the front panels hanging
##                  to 33.5 for their first 18) on two rails 12 wide, 7.5 in from the sides,
##                  from 33 behind the front to the back, standing on four 7 x 16 rubber feet
##                  under their ends; the keyboard GARAGE between the rails under the front,
##                  back to the stop rib (KeyboardGarageAnchor: the keyboard slides in there,
##                  nothing holds it); the power supply's lower block at the rear left with
##                  the IEC C14 inlet in its step (ConnectorShapes.iec_inlet, flush in the
##                  step's cutout; ACInPort: SystemPower seats its C14 there);
##   the front      the badge panel (the check and the AMIGA plate, "C= Commodore", the
##                  POWER lamp), the memory-expansion cover, the drive bezel (DF0:'s slot,
##                  its door, EJECT, the drive lamp), the groove across all three;
##   the drive      DF0:, a disk in along -Z label up, seated with 24 mm of it out for a hand
##                  (FloppySeat; the model's DiskAnchor is the disk all the way in); EJECT
##                  (pressed 2.5 along -Z) pushes it 30 mm back out;
##   the sides      the ON/OFF rocker in its bezel on the left (POWER: a switch that stays
##                  at I or O, RetroSystemModel.build_power_rocker); MOUSE/JOYSTICK 1 and 2 (DE-9, the C64 wedge's side ports) and the
##                  expansion port's cover on the right;
##   the back       KYBD (the 4P4C jack: the detached keyboard's lead, UnitLead connector
##                  "amiga1000_keyboard_plug"), PARALLEL and SERIAL (drawn), DISK DRIVE
##                  (DB-23: the 1010's lead), RIGHT and LEFT (phono), RGB (DB-23: the A520's
##                  socket, "amiga_rgb", as on the A500), TV MOD (8-pin DIN, drawn), VIDEO
##                  (phono); the fan's grille.
##
## The keyboard is its own object (ExpansionCatalog "amiga1000_keyboard": a unit on its
## coiled lead, typed through UnitKeyboard). PUAE has no Amiga 1000: the machine runs as
## an "A500OG" (Kickstart 1.3, 512K Chip: an A1000 with its front 256K card fitted;
## ForcedCoreOptions.puae_machine), said in the log at power-on.
##
## Markers carry the GLB's empties' names at their places: ControlPort1Anchor,
## ControlPort2Anchor, ExpansionAnchor, MemoryExpansionAnchor, DiskAnchor,
## KeyboardGarageAnchor, KeyboardAnchor, ParallelAnchor, DiskDriveAnchor, SerialAnchor,
## AudioRightAnchor, AudioLeftAnchor, RGBAnchor, TVModAnchor, VideoAnchor, PowerAnchor,
## PowerSwitchPivot, EjectPivot, MemoryCoverPivot, ExpansionCoverPivot, FloppySeat.
class_name RetroSystemModelAmiga1000
extends RetroSystemModelC64Wedge

const MM := 0.001
const HALF_W := 0.2255
const FRONT_Z := 0.165
const UNDER_Y := 37.0
const TOP_Y := 108.0
## The front panels hang this low for their first PANEL_HANG behind the face.
const HANG_Y := 33.5
const PANEL_HANG := 18.0
## The back's port panel: let in 2 from x -117 to 219, 40 to 102 up.
const REAR_PANEL := [-117.0, 219.0, 40.0, 102.0, 2.0]
## The rails: 12 wide, 7.5 in from the sides, from 33 behind the front (z 132) to 2 short of
## the back (the left one's end would lie on the power supply block's back face), their
## undersides 2 up (params `under`: rails, rail_z). Until 2026-12-16 they stopped 132 behind
## the front, and the front feet hung in the air under nothing.
const RAIL_X := Vector2(206.0, 218.0)
const RAIL_FRONT := 33.0
const RAIL_BACK := 2.0
const RAIL_Y := 2.0
## The rubber feet (params `under` feet): 7 x 16, corners R2.5, under each rail's ends,
## 43 and 318 behind the front, 0.2 up into the rail (no face of the two shared).
const FEET_Z := [122.0, -153.0]
const FOOT := Vector3(7.0, RAIL_Y + 0.2, 16.0)
const FOOT_R := 2.5
## The stop rib across the garage's back: its face at z -27, 6 thick, down to 30.
const RIB_Z := -27.0
## The power supply's block under the rear left: its rear part and the step forward.
const PSU_REAR := [-217.5, -118.0, -165.0, -121.0]
const PSU_FWD := [-217.5, -72.0, -121.0, -76.0]
## The mains inlet in the step (params psu.inlet; PowerProfiles gives the A1000 a "c14").
const INLET_KIND := "c14"

const A1000_CASE := Color8(204, 195, 171)
const ROCKER := Color8(200, 200, 195)
## The rocker turns this far either side of flat (the model's README: 12 degrees in all).
const A1000_ROCKER_THROW_DEG := 6.0
const PORT_BLACK := Color8(22, 22, 22)
## The DRIVE lamp lit: green, as the early A500's: no source found for the A1000's own (2026-12-17).
const DRIVE_LED_COLOR := Color(0.1, 1.0, 0.15)
const PORT_METAL := Color8(176, 176, 170)
const RCA_RED := Color8(150, 30, 28)
const RCA_WHITE := Color8(225, 225, 220)
const RCA_YELLOW := Color8(214, 178, 40)
const FOOT_RUBBER := Color8(32, 30, 28)
const INK := Color(0.22, 0.24, 0.42)

## The back's windows (params `rear`): the D-subs' dark pockets 4.2 deep round their flanges,
## KYBD's housing, the phono jacks' 11.5 counterbores (2 deep) and TV MOD's 15 (1.5), cut
## deeper here so the floor lies behind every jack's insert and hole: [x, width, y, height,
## depth], mm.
const REAR_WINDOWS := [[211.0, 12.2, 57.5, 14.6, 6.0], [174.0, 54.5, 56.0, 14.0, 4.2], [116.5, 51.8, 56.0, 14.0, 4.2],
	[59.5, 54.5, 56.0, 14.0, 4.2], [19.1, 11.5, 57.5, 11.5, 3.5], [-1.5, 11.5, 57.5, 11.5, 3.5],
	[-40.0, 51.8, 56.0, 14.0, 4.2], [-85.0, 15.0, 58.5, 15.0, 4.0], [-112.0, 11.5, 57.5, 11.5, 3.5]]
## The right side's holes round the control ports' pin shells (their 17.4 x 8.8 D), (along, up).
const SIDE_HOLE := Vector2(18.0, 9.4)

## The anchors (README "Empties", mm there).
const CP1 := Vector3(225.5, 53.0, 123.0)
const CP2 := Vector3(225.5, 53.0, 83.0)
const EXPANSION := Vector3(219.5, 50.0, -52.5)
const MEMORY_EXPANSION := Vector3(-14.4, 45.0, 143.0)
const DISK_ANCHOR := Vector3(149.7, 78.7, 115.0)
const GARAGE := Vector3(0.0, 0.0, -27.0)
const KYBD := Vector3(211.0, 58.5, -163.0)
const PARALLEL := Vector3(174.0, 56.0, -164.8)
const DISK_DRIVE := Vector3(116.5, 56.0, -164.97)
const SERIAL := Vector3(59.5, 56.0, -164.97)
const AUDIO_R := Vector3(19.1, 57.5, -161.4)
const AUDIO_L := Vector3(-1.5, 57.5, -161.4)
const RGB := Vector3(-40.0, 56.0, -164.8)
const TV_MOD := Vector3(-85.0, 58.5, -161.5)
const VIDEO := Vector3(-112.0, 57.5, -161.4)
const POWER := Vector3(-98.0, 19.5, -121.0)
const SWITCH_AT := Vector3(-222.0, 62.0, 121.0)
const EJECT_AT := Vector3(187.55, 65.85, 164.98)
const MEMORY_COVER_AT := Vector3(-16.9, 68.75, 165.0)
const EXPANSION_COVER_AT := Vector3(225.5, 51.0, -52.5)
## The drive's slot, x 102 to 197.4, 75.8 to 81.6 up; a disk seated with this much of its
## 94 inside the face, its middle on the slot's line.
const SLOT_X := Vector2(102.0, 197.4)
const SLOT_Y := Vector2(75.8, 81.6)
const DISK_BITE := 70.0
const DISK_BASIS := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))
const EJECT_POP := 0.030
## The A520 on RGB, as on the A500 (RetroSystemModelAmiga500).
const A520_RGB_ANCHOR := Vector3(0.0, 14.0, 66.87)
const A520_FOOT := Vector3(1.25, 0.0, 1.235)

var _eject_cap: MeshInstance3D = null


func _init() -> void:
	hw = HALF_W
	hd = FRONT_Z
	floor_h = 0.0
	seam = 0.062
	band_top = TOP_Y * MM
	case_color = A1000_CASE
	port_anchors = [CP1 * MM, CP2 * MM]
	power_anchor = POWER * MM
	av_anchor = VIDEO * MM
	rocker_at = SWITCH_AT * MM
	rocker_size = Vector3(0.0025, 0.011, 0.014)
	keys = []
	key_meta = &"amiga_key"
	log_tag = "Amiga1000"
	led_at = Vector3(-208.0, 52.6, 165.0) * MM
	led_lit = 1.6


## The Amiga this is to PUAE (ForcedCoreOptions.puae_machine).
func amiga_machine() -> String:
	return "a1000"


## Its keyboard is its own object on a lead; a physical keyboard is offered for binding
## all the same (the wedge's builtin_keyboard), as for any computer of the game's.
func _build_keyboard() -> void:
	pass


# --- the case -------------------------------------------------------------------

func _build_case() -> void:
	var b := {}
	var shell := _st(b, case_color)
	# The box's side profile, (f behind the front, height): the front panels hanging to
	# 33.5 for their first 18, the top's edges rolled over 3.
	var depth := FRONT_Z * 2.0 / MM
	var profile: Array[Vector2] = []
	for q: Vector2 in [Vector2(0.0, HANG_Y), Vector2(0.0, TOP_Y - 3.0), Vector2(3.0, TOP_Y), Vector2(depth - 3.0, TOP_Y),
			Vector2(depth, TOP_Y - 3.0), Vector2(depth, UNDER_Y), Vector2(PANEL_HANG, UNDER_Y), Vector2(PANEL_HANG, HANG_Y)]:
		profile.append(q * MM)
	var p: Array = REAR_PANEL
	var panel_cut := PackedVector2Array([Vector2(depth - float(p[4]), float(p[2])), Vector2(depth + 5.0, float(p[2])),
		Vector2(depth + 5.0, float(p[3])), Vector2(depth - float(p[4]), float(p[3]))])
	for i in panel_cut.size():
		panel_cut[i] *= MM
	_prism(shell, profile, -HALF_W, float(p[0]) * MM)
	# The panel's pockets and counterbores (params `rear`), and the right side's holes for
	# the two control ports' shells.
	var windows: Array = []
	for w: Array in REAR_WINDOWS:
		var f0 := depth - float(p[4]) - float(w[4])
		windows.append([(float(w[0]) - float(w[1]) * 0.5) * MM, (float(w[0]) + float(w[1]) * 0.5) * MM,
			_cut_mm(f0, depth + 5.0, float(w[2]) - float(w[3]) * 0.5, float(w[2]) + float(w[3]) * 0.5)])
	windows.sort_custom(func(a: Array, c: Array) -> bool: return float(a[0]) < float(c[0]))
	for piece: Array in _window_slabs(float(p[0]) * MM, float(p[1]) * MM, windows):
		var cuts: Array = [panel_cut]
		cuts.append_array(piece[2])
		_prism_cut(shell, profile, float(piece[0]), float(piece[1]), cuts)
	var holes: Array = []
	for at: Vector3 in [CP1, CP2]:
		var f := FRONT_Z / MM - at.z
		holes.append([Vector2(f - SIDE_HOLE.x * 0.5, at.y - SIDE_HOLE.y * 0.5) * MM, Vector2(f + SIDE_HOLE.x * 0.5, at.y + SIDE_HOLE.y * 0.5) * MM])
	_prism_holed(shell, profile, float(p[1]) * MM, HALF_W, [], holes)
	# The rails (the garage's walls) and the stop rib.
	for box: AABB in rail_boxes():
		_box(shell, box.position, box.end)
	_box(shell, Vector3(-RAIL_X.x * MM, 30.0 * MM, (RIB_Z - 6.0) * MM), Vector3(RAIL_X.x * MM, UNDER_Y * MM, RIB_Z * MM))
	# The power supply's block, its rear part and the step forward the inlet is in: the
	# step's back face (what of it the rear part leaves showing) drawn round the inlet's
	# cutout, in which ConnectorShapes.iec_inlet stands (_build_ports).
	_box(shell, Vector3(PSU_REAR[0], 0.8, PSU_REAR[2]) * MM, Vector3(PSU_REAR[1], UNDER_Y, PSU_REAR[3]) * MM)
	_box(shell, Vector3(PSU_FWD[0], 0.8, PSU_FWD[2]) * MM, Vector3(PSU_FWD[1], UNDER_Y, PSU_FWD[3]) * MM, ["-z"])
	var cut := ConnectorShapes.iec_cutout(INLET_KIND) * 0.5
	var x0 := float(PSU_REAR[1])
	var x1 := float(PSU_FWD[1])
	for r: Array in [[x0, x1, 0.8, POWER.y - cut.y], [x0, x1, POWER.y + cut.y, UNDER_Y],
			[x0, POWER.x - cut.x, POWER.y - cut.y, POWER.y + cut.y], [POWER.x + cut.x, x1, POWER.y - cut.y, POWER.y + cut.y]]:
		var z := float(PSU_FWD[2])
		var lo := Vector2(float(r[0]), float(r[2]))
		var hi := Vector2(float(r[1]), float(r[3]))
		_quad(shell, Vector3(lo.x, lo.y, z) * MM, Vector3(hi.x, lo.y, z) * MM, Vector3(hi.x, hi.y, z) * MM,
			Vector3(lo.x, hi.y, z) * MM, Vector3.FORWARD)
	# The feet: a rounded pad under each rail's ends, its top 0.2 up into the rail.
	var feet := _connector_sink(b, Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO), {"body": FOOT_RUBBER})
	for box: AABB in foot_boxes():
		var mid := box.get_center() / MM
		ConnectorShapes.slab(feet, "body", ConnectorShapes.rrect(FOOT.x, FOOT.z, FOOT_R, 2, Vector2(mid.x, mid.z)), -FOOT.y, 0.0)
	_commit(b, "Case")


## The rails' boxes (m, the model's frame): their undersides at RAIL_Y, from RAIL_FRONT
## behind the front to the back, up to the case's underside.
func rail_boxes() -> Array[AABB]:
	var out: Array[AABB] = []
	for s: float in [-1.0, 1.0]:
		var x0 := minf(RAIL_X.x * s, RAIL_X.y * s)
		out.append(AABB(Vector3(x0, RAIL_Y, -FRONT_Z / MM + RAIL_BACK) * MM,
			Vector3(RAIL_X.y - RAIL_X.x, UNDER_Y - RAIL_Y, FRONT_Z * 2.0 / MM - RAIL_FRONT - RAIL_BACK) * MM))
	return out


## The feet's boxes (m): on the table, each under a rail's end, 0.2 up into it.
func foot_boxes() -> Array[AABB]:
	var out: Array[AABB] = []
	var xc := (RAIL_X.x + RAIL_X.y) * 0.5
	for s: float in [-1.0, 1.0]:
		for z: float in FEET_Z:
			out.append(AABB(Vector3(xc * s - FOOT.x * 0.5, 0.0, z - FOOT.z * 0.5) * MM, FOOT * MM))
	return out


## A rectangle in the side profile's (f, h) frame, given in mm, in metres.
static func _cut_mm(f0: float, f1: float, h0: float, h1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(f0, h0) * MM, Vector2(f1, h0) * MM, Vector2(f1, h1) * MM, Vector2(f0, h1) * MM])


# --- the details ------------------------------------------------------------------

func _build_details() -> void:
	var b := {}
	var black := _st(b, PORT_BLACK)
	var groove := _st(b, Color8(150, 142, 122))
	var cavity := _st(b, Color(0.02, 0.02, 0.02))
	var fz := FRONT_Z + 0.00005
	# The front: the groove across, the panels' gaps, the drive's slot and door.
	_box(groove, Vector3(-HALF_W, 52.0 * MM, fz - 0.0002), Vector3(HALF_W, 53.2 * MM, fz))
	for x: float in [-106.4, 72.6]:
		_box(groove, Vector3((x - 0.3) * MM, HANG_Y * MM, fz - 0.0002), Vector3((x + 0.3) * MM, 104.0 * MM, fz))
	_box(groove, Vector3(127.0 * MM, 54.0 * MM, fz - 0.0002), Vector3(173.0 * MM, 94.0 * MM, fz - 0.0001))
	_box(black, Vector3(SLOT_X.x * MM, (SLOT_Y.x - 1.0) * MM, fz - 0.0001), Vector3(SLOT_X.y * MM, (SLOT_Y.y + 1.0) * MM, fz + 0.0001))
	_box(cavity, Vector3((SLOT_X.x + 1.0) * MM, SLOT_Y.x * MM, fz), Vector3((SLOT_X.y - 1.0) * MM, SLOT_Y.y * MM, fz + 0.0002))
	# The badge panel: the check's frame and the AMIGA plate.
	_box(groove, Vector3(-219.5 * MM, 78.7 * MM, fz - 0.0001), Vector3(-204.2 * MM, 93.4 * MM, fz + 0.0001))
	_box(_st(b, Color8(236, 233, 222)), Vector3(-199.1 * MM, 78.7 * MM, fz - 0.0001), Vector3(-164.1 * MM, 93.4 * MM, fz + 0.0002))
	# The back: every socket on the recessed panel (its face 2 in), the fan's grille.
	_build_ports(b)
	for r: Array in [[90.0, 98.5], [72.9, 87.7], [55.4, 69.9], [37.9, 52.4]]:
		for i in 22:
			var x := -120.8 - 4.6 * float(i)
			if x < -223.0:
				break
			_box(cavity, Vector3((x - 2.6) * MM, float(r[0]) * MM, -FRONT_Z - 0.0002), Vector3(x * MM, float(r[1]) * MM, -FRONT_Z))
	for r: Array in [[20.0, 34.9], [9.3, 17.5]]:
		for i in 17:
			var x := -130.3 - 4.6 * float(i)
			if x < -216.0:
				break
			_box(cavity, Vector3((x - 2.6) * MM, float(r[0]) * MM, -FRONT_Z - 0.0002), Vector3(x * MM, float(r[1]) * MM, -FRONT_Z))
	# The sides: the parting seam, the right side's DE-9 shells and expansion cover, the
	# left side's rocker bezel.
	for s: float in [-1.0, 1.0]:
		_box(groove, Vector3(HALF_W * s - 0.0002, 61.7 * MM, -FRONT_Z + 0.001), Vector3(HALF_W * s + 0.0002, 62.3 * MM, FRONT_Z - 0.022))
	_box(groove, Vector3(HALF_W, 40.0 * MM, (EXPANSION_COVER_AT.z - 50.0) * MM), Vector3(HALF_W + 0.0002, 62.0 * MM, (EXPANSION_COVER_AT.z + 50.0) * MM))
	_box(black, Vector3(-HALF_W - 0.0002, (SWITCH_AT.y - 11.0) * MM, (SWITCH_AT.z - 15.0) * MM),
		Vector3(-HALF_W + 0.0001, (SWITCH_AT.y + 11.0) * MM, (SWITCH_AT.z + 15.0) * MM))
	_commit(b, "Details", {PORT_METAL.to_html(): 0.4})
	# The lamps in the groove: POWER at its left end (the machine's), the drive's at its right.
	var lens := MeshInstance3D.new()
	lens.name = "PowerLed"
	var window := BoxMesh.new()
	window.size = Vector3(0.0076, 0.0014, 0.0004)
	lens.mesh = window
	lens.set_surface_override_material(0, _mat(PORT_BLACK, 0.2))
	add_child(lens)
	lens.position = led_at + Vector3(0.0, 0.0, 0.0002)
	_power_light_mesh = lens
	prep_power_light(LED_COLOR, LED_GLOW_COLOR, led_glow_energy(), led_lit)
	lift_power_glow(Vector3.BACK)
	build_drive_lamp(0.0)
	# The rocker (POWER) and the drive's EJECT, each a mesh of its own.
	_rocker = MeshInstance3D.new()
	_rocker.name = "PowerSwitch"
	var rocker_box := BoxMesh.new()
	rocker_box.size = rocker_size
	_rocker.mesh = rocker_box
	_rocker.set_surface_override_material(0, _mat(ROCKER, 0.5))
	add_child(_rocker)
	_rocker.position = Vector3(-HALF_W - rocker_size.x * 0.5, SWITCH_AT.y * MM, SWITCH_AT.z * MM)
	_eject_cap = MeshInstance3D.new()
	_eject_cap.name = "EjectButton"
	var cap := BoxMesh.new()
	cap.size = Vector3(0.012, 0.008, 0.003)
	_eject_cap.mesh = cap
	_eject_cap.set_surface_override_material(0, _mat(A1000_CASE, 0.45))
	add_child(_eject_cap)
	_eject_cap.position = EJECT_AT * MM + Vector3(0.0, 0.0, 0.0015)
	# The printing: "C= Commodore" under the badge, the AMIGA plate's name, the ports'.
	_print("Badge", "C= Commodore", Vector3(-0.1828, 0.0425, FRONT_Z + 0.0003), Basis.IDENTITY, 0.008, INK)
	_print("AmigaPlate", "AMIGA", Vector3(-0.1816, 0.0861, FRONT_Z + 0.0003), Basis.IDENTITY, 0.008, Color(0.12, 0.12, 0.14))
	_build_markers()


## The ports (commodore/amiga/common/amiga_ports.py through ConnectorShapes), each mouth on
## its anchor: the D-subs' flanges on their dark pockets' floors (4.2 in), KYBD's 4P4C
## housing flush with the panel, the phono jacks and TV MOD's DIN in their counterbores, and
## the right side's two DE-9s behind their holes.
func _build_ports(b: Dictionary) -> void:
	var dark := Color(0.02, 0.02, 0.02)
	var roles := {"metal": PORT_METAL, "core": PORT_BLACK, "cavity": dark, "pin": Color8(205, 170, 80),
		"gold": Color8(205, 170, 80), "shell": A1000_CASE}
	var panel := -FRONT_Z / MM + float(REAR_PANEL[4])
	for row: Array in [[PARALLEL, "B", true, 54.5], [DISK_DRIVE, "B23", false, 51.8], [SERIAL, "B", false, 54.5], [RGB, "B23", true, 51.8]]:
		var at: Vector3 = row[0]
		var s := _connector_sink(b, _rear_frame(at * MM), roles)
		var bottom := at.z - (panel + 4.2)
		var face := at.z - panel
		ConnectorShapes.dsub_socket(s, row[1], row[2], bottom + ConnectorShapes.FLANGE_T, true)
		var pocket := ConnectorShapes.rrect(float(row[3]) - 0.1, 13.9, 0.0, 0)
		ConnectorShapes.walls(s, "cavity", pocket, bottom, face, true)
		ConnectorShapes.face(s, "cavity", pocket, bottom + 0.05)
	# KYBD: the housing's middle 1.0 under the opening's (the anchor, where the plug's axis is).
	var ks := _connector_sink(b, _rear_frame((KYBD - Vector3(0.0, ConnectorShapes.KBD_OPEN_Y, 0.0)) * MM), roles)
	ConnectorShapes.modular_jack(ks, 5.9)
	for pair: Array in [[AUDIO_R, RCA_RED], [AUDIO_L, RCA_WHITE], [VIDEO, RCA_YELLOW]]:
		var at: Vector3 = pair[0]
		var jr := roles.duplicate()
		jr["insulator"] = pair[1]
		var s := _connector_sink(b, _rear_frame(at * MM), jr)
		var face := at.z - panel
		ConnectorShapes.square_to_circle(s, "shell", 11.5, 5.75, face)
		ConnectorShapes.walls(s, "shell", ConnectorShapes.circle(5.75, 16), -0.4, face, true)
		ConnectorShapes.band(s, "insulator", ConnectorShapes.circle(5.75, 16), ConnectorShapes.circle(4.15, 16), -0.4)
		ConnectorShapes.rca_jack(s, 0.4, 5.6, 2.0)
	var ts := _connector_sink(b, _rear_frame(TV_MOD * MM), roles)
	var tv_face := TV_MOD.z - panel
	ConnectorShapes.square_to_circle(ts, "shell", 15.0, 7.5, tv_face)
	ConnectorShapes.walls(ts, "shell", ConnectorShapes.circle(7.5, 16), 0.0, tv_face, true)
	ConnectorShapes.din_socket(ts, "262", 0.0)
	# The mains inlet: a C14 flush in the power supply step's cutout, its chamfered corners up
	# (README PowerAnchor; SystemPower seats its C14 at ACInPort, the mouth).
	var inlet := ConnectorShapes.iec_inlet(_connector_sink(b, _rear_frame(POWER * MM), roles), INLET_KIND, 0.0, true)
	print("[%s] its %s inlet in the power supply's step: %d triangles" % [log_tag, INLET_KIND, int(inlet.get("tris", 0))])
	for at: Vector3 in [CP1, CP2]:
		var s := _connector_sink(b, _right_frame(at * MM), roles)
		ConnectorShapes.dsub_socket(s, "E", true, -6.0, false)
		ConnectorShapes.walls(s, "cavity", ConnectorShapes.rrect(SIDE_HOLE.x - 0.1, SIDE_HOLE.y - 0.1, 0.0, 0), -6.4, 0.0, true)
	print("[%s] built its ports' sockets" % log_tag)


func _build_markers() -> void:
	var ac := Marker3D.new()
	ac.name = "ACInPort"
	# In the power supply block's step, inside the body's outline: it looks straight back.
	ac.set_meta(&"out", Vector3.FORWARD)
	add_child(ac)
	ac.position = POWER * MM
	var marks: Array = [["ControlPort1Anchor", CP1], ["ControlPort2Anchor", CP2], ["ExpansionAnchor", EXPANSION],
		["MemoryExpansionAnchor", MEMORY_EXPANSION], ["KeyboardGarageAnchor", GARAGE],
		["ParallelAnchor", PARALLEL], ["DiskDriveAnchor", DISK_DRIVE], ["SerialAnchor", SERIAL],
		["AudioRightAnchor", AUDIO_R], ["AudioLeftAnchor", AUDIO_L], ["RGBAnchor", RGB],
		["TVModAnchor", TV_MOD], ["VideoAnchor", VIDEO], ["PowerAnchor", POWER],
		["PowerSwitchPivot", SWITCH_AT], ["EjectPivot", EJECT_AT], ["MemoryCoverPivot", MEMORY_COVER_AT],
		["ExpansionCoverPivot", EXPANSION_COVER_AT]]
	for pair: Array in marks:
		var m := Marker3D.new()
		m.name = str(pair[0])
		add_child(m)
		m.position = (pair[1] as Vector3) * MM
	# KYBD's mouth: the plug in along +Z, its latch DOWN (turned half round about Z).
	var kb := Marker3D.new()
	kb.name = "KeyboardAnchor"
	add_child(kb)
	kb.transform = Transform3D(Basis(Vector3.BACK, PI), KYBD * MM)
	var disk := Marker3D.new()
	disk.name = "DiskAnchor"
	add_child(disk)
	disk.transform = Transform3D(DISK_BASIS, DISK_ANCHOR * MM)
	var seat := Marker3D.new()
	seat.name = "FloppySeat"
	add_child(seat)
	seat.transform = Transform3D(DISK_BASIS, Vector3(DISK_ANCHOR.x, DISK_ANCHOR.y, FRONT_Z / MM + 47.0 - DISK_BITE) * MM)


# --- power ------------------------------------------------------------------------

func on_power_on() -> void:
	super()
	print("[%s] on: PUAE has no Amiga 1000; it runs as an A500 (Kickstart 1.3, 512K Chip RAM)" % log_tag)


## The drive lamp in the drive bezel's groove, a lens `proud` out of its window: lit by
## PUAE while DF0:'s motor runs (its LED interface, PUAE_LED_DF0). A model's own case
## (xenu.amiga1000) calls it too.
func build_drive_lamp(proud: float) -> MeshInstance3D:
	var drive := MeshInstance3D.new()
	drive.name = "DriveLed"
	var drive_window := BoxMesh.new()
	drive_window.size = Vector3(0.0067, 0.0014, 0.0004)
	drive.mesh = drive_window
	drive.set_surface_override_material(0, _mat(PORT_BLACK, 0.2))
	add_child(drive)
	drive.position = Vector3(206.65, 52.6, 165.2 + proud * 1000.0) * MM
	drive_light_led = PUAE_LED_DF0
	prep_drive_light(drive, DRIVE_LED_COLOR, led_lit)
	return drive


## The rocker on the left side is POWER, a switch (I/O); EJECT is the drive's; no
## RESET (CTRL + both Amiga keys, on the keyboard).
func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	if reset_btn != null:
		reset_btn.set_active(false)
	# POWER is the ON/OFF rocker, a switch that stays where it is thrown: it rocks about
	# the upright, 6 degrees either way (the model's README: 12), its face out of the
	# left side, I (toward the front) pressed in for ON, O (toward the back) for OFF. The
	# GLB's cap (on its PowerSwitchPivot) is drawn OFF; this primitive's flat.
	if _rocker != null:
		var on_glb := _rocker.get_parent() != null and String(_rocker.get_parent().name) == "PowerSwitchPivot"
		build_power_rocker(power_btn, _rocker, Vector3.LEFT, Vector3.BACK, A1000_ROCKER_THROW_DEG,
			-A1000_ROCKER_THROW_DEG if on_glb else 0.0)
	if eject_btn != null and _eject_cap != null:
		eject_btn.set_active(true)
		eject_btn.depress_depth = 0.0025
		eject_btn.set_latched_pressed(false)
		eject_btn.position = _eject_cap.position
		eject_btn.set_button_mesh(_eject_cap)
		eject_btn.depress_axis = Vector3.FORWARD
	for btn: VRButton in [power_btn, reset_btn, eject_btn]:
		if btn == null:
			continue
		var lbl := btn.get_node_or_null("ButtonLabel") as Label3D
		if lbl != null:
			lbl.hide()


# --- the drive ----------------------------------------------------------------------

func accepted_media_kinds() -> Array:
	return [MediaForm.KIND_FLOPPY]


func has_eject_button() -> bool:
	return true


func has_cartridge_eject() -> bool:
	return true


## Out of the front by EJECT_POP (CartridgeEjector).
func eject_cartridge(slot: XRToolsSnapZone) -> RigidBody3D:
	var ej := CartridgeEjector.of(self)
	ej.direction = Vector3.BACK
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
		zone.grab_distance = 0.08
	var visual := slot.get_node_or_null("SlotVisual") as MeshInstance3D
	if visual != null:
		visual.hide()


func cartridge_middle() -> Vector3:
	var seat := get_node_or_null("FloppySeat") as Node3D
	return seat.position if seat != null else Vector3.ZERO


## Into the front: -Z.
func get_cartridge_insert_direction() -> Vector3:
	return -global_transform.basis.z.normalized()


# --- the leads and the units ----------------------------------------------------------

## KYBD (the keyboard's lead) and DISK DRIVE (the 1010's), both on the back.
func configure_lead_socket(connector: String, socket: Node3D, index := 0, count := 1) -> void:
	var anchor: Node3D = null
	match connector:
		"amiga_disk_plug":
			anchor = get_node_or_null("DiskDriveAnchor") as Node3D
		"amiga1000_keyboard_plug":
			anchor = get_node_or_null("KeyboardAnchor") as Node3D
	if anchor == null:
		super(connector, socket, index, count)
		return
	place_lead_socket_at(socket, anchor)


## RGB takes the A520 as the A500's does; there is no trapdoor.
func has_unit_socket(socket_id: String) -> bool:
	return socket_id == "amiga_rgb"


func configure_unit_socket(socket_id: String, socket: Node3D) -> void:
	var zone := socket as XRToolsSnapZone
	if zone == null or socket_id != "amiga_rgb":
		super(socket_id, socket)
		return
	var foot := RGB - A520_RGB_ANCHOR + A520_FOOT
	var host := socket.get_parent() as Node3D
	var xf := Transform3D(Basis.IDENTITY, foot * MM)
	zone.transform = host.global_transform.affine_inverse() * global_transform * xf \
		if host != null and host.is_inside_tree() and is_inside_tree() else transform * xf
	zone.grab_distance = 0.08
	RetroSystemModelAmiga500._hide_plate(zone)
	print("[%s] %s socket at %s" % [log_tag, socket_id, zone.position])


# --- the joystick ports ---------------------------------------------------------------

## As the A500's: CONTROL PORT 1 is PUAE's libretro port 1, CONTROL PORT 2 its port 0.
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


func av_port_channels() -> Array:
	return [RcaPort.Channel.VIDEO, RcaPort.Channel.AUDIO_L, RcaPort.Channel.AUDIO_R]


func av_ports_are_multi_way() -> bool:
	return false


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

## The box over the garage, each rail and the power supply's block: the keyboard slides
## into the garage between the rails.
func configure_collision(host: Node3D) -> void:
	var box := AABB(Vector3(-HALF_W, UNDER_Y * MM, -FRONT_Z), Vector3(HALF_W * 2.0, (TOP_Y - UNDER_Y) * MM, FRONT_Z * 2.0))
	var parts := {
		"RailLeftShape3D": AABB(Vector3(-RAIL_X.y * MM, 0.0, -FRONT_Z), Vector3((RAIL_X.y - RAIL_X.x) * MM, UNDER_Y * MM, FRONT_Z * 2.0 - RAIL_FRONT * MM)),
		"RailRightShape3D": AABB(Vector3(RAIL_X.x * MM, 0.0, -FRONT_Z), Vector3((RAIL_X.y - RAIL_X.x) * MM, UNDER_Y * MM, FRONT_Z * 2.0 - RAIL_FRONT * MM)),
		"PsuBlockShape3D": AABB(Vector3(PSU_REAR[0], 0.0, PSU_REAR[2]) * MM, Vector3(PSU_FWD[1] - PSU_REAR[0], UNDER_Y, PSU_FWD[3] - PSU_REAR[2]) * MM),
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
