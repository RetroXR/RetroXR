## RetroSystemModelFmTowns20F -- a primitive Fujitsu FM TOWNS model 20F (1990), at the sizes and marker
## places of RetroXR-models' fujitsu/fmtowns/console: a gray tower 154 x 328 x 400.
##
##   the CD       stands upright behind a door in the front, hinged at its foot. OPEN lets it down 40
##                degrees; a hand can too. The drive reads it once the door is shut;
##   drive 0      the upper of two 3.5-inch drives: a second slot (secondary_media_zone). Its button
##                pushes the disk out. Drive 1 is drawn only. The machine reads one medium at a time,
##                a CD or a disk, as every machine in the game but the PC does;
##   the front    VOLUME (a rocker: the loudspeaker's own level, shown in the window over it), POWER,
##                KEYBOARD, MIC (drawn only), PHONES, and two PAD & MOUSE ports behind covers that
##                pull off;
##   the right    the loudspeaker's grid and RESET;
##   the back     ANALOG RGB (the monitor's lead), AUDIO OUT L and R, the mains cord that does not
##                come off; the other ports are drawn only.
##
## The sound is the machine's own loudspeaker's until a lead in PHONES or AUDIO OUT takes it somewhere.
## Geartowns says nothing about its drives, so their lamps and the CD window stay dark.
##
## The parts' names are the detailed model's (RetroSystemModelStandIn), which xenu.fmtowns20f puts in.
class_name RetroSystemModelFmTowns20F
extends RetroSystemModelStandIn

const DOOR_OPEN_DEG := 40.0
const POWER_PRESS := 0.002
const EJECT_PRESS := 0.0015
## With a disk in, the eject button stands out this much further.
const EJECT_OUT := 0.005
const EJECT_POP := 0.032
const FLAP_OPEN := 80.0
const FLAP_SEC := 0.14
const VOLUME_STEP := 0.1
const VOLUME_TILT := 3.0
const PAD_SOCKETS := ["fmtowns_pad_1", "fmtowns_pad_2"]
const COVER_SIZE := Vector3(0.0251, 0.002, 0.0137)
const RGB_SCENE := "res://Scenes/Objects/cables/fmtowns_rgb_port.tscn"
## A 3.5-inch disk in a drive: label up, its shutter's end (+Y) in first.
const DISK_BASIS := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))
## A disc on the upright spindle, its label to the front.
const DISC_BASIS := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))

const CASE := Color8(104, 104, 110)
const DRIVE := Color8(94, 90, 81)
const GLOSS := Color8(10, 10, 12)
const KEY := Color8(28, 30, 34)
const RIBBON := Color8(18, 36, 128)
const NICKEL := Color8(176, 172, 164)
const OUTLET := Color8(58, 58, 57)
const COVER := Color8(108, 107, 106)
const LAMP_OFF := Color8(48, 44, 40)
const DARK := Color8(14, 14, 15)
const INK := Color8(196, 198, 200)
const GREEN := Color8(60, 150, 96)

var _door: CdiSwing = null
var _told_open := false
## The door is telling the machine where a hand put it: the machine's answer moves nothing.
var _telling := false
var _floppy: XRToolsSnapZone = null
var _flap_tween: Tween = null
var _volume := 0.8
var _volume_buttons: Array[VRButton] = []
var _level_bar: MeshInstance3D = null
var _cover_parts: Dictionary = {}


func _init() -> void:
	name = "FmTowns20F"
	log_tag = "FM TOWNS 20F"


func get_controller_port_count() -> int:
	return 2


# ── the case ─────────────────────────────────────────────────────────────────

func _build_case() -> void:
	var shell := Node3D.new()
	shell.name = "Shell"
	add_child(shell)
	var gray := StandInSolids.paint(CASE, 0.55)
	var gloss := StandInSolids.paint(GLOSS, 0.15)
	var key := StandInSolids.paint(KEY, 0.4)
	var hole := StandInSolids.paint(Color8(5, 5, 6), 1.0)
	var dark := StandInSolids.paint(DARK, 0.5)
	var drive := StandInSolids.paint(DRIVE, 0.5)
	var nickel := StandInSolids.paint(NICKEL, 0.35, 0.6)
	var unlit := StandInSolids.paint(LAMP_OFF, 0.3)
	# An outline seen from above is (x, z); heights go in negated.
	var flat := Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO)
	var s := StandInSolids.new()
	s.box(gray, Vector3(-71.5, 1.5, -190.0), Vector3(71.5, 304.0, 184.0))
	# The top, round the handle's recess.
	s.ring(gray, _rect(-71.5, 71.5, -200.0, 200.0), _rect(-22.2, 12.6, -76.0, 91.0), Vector2(-5.0, 7.0), -328.0, -310.0, flat)
	s.box(dark, Vector3(-22.2, 303.9, -76.0), Vector3(12.6, 304.2, 91.0))
	for i in 6:
		var z := lerpf(109.4, 139.9, float(i) / 5.0)
		s.box(hole, Vector3(-59.0, 328.0, z - 1.2), Vector3(55.4, 328.1, z + 1.2))
	# The front's skin, 184 to 200, round what is let into it.
	var front := func(x0: float, x1: float, y0: float, y1: float) -> void:
		s.box(gray, Vector3(x0, y0, 184.0), Vector3(x1, y1, 200.0))
	front.call(-71.5, 71.5, 1.5, 13.5)
	front.call(-71.5, 2.3, 13.5, 27.2)
	front.call(27.4, 34.5, 13.5, 27.2)
	front.call(60.7, 71.5, 13.5, 27.2)
	front.call(-71.5, 71.5, 27.2, 80.0)
	front.call(-71.5, -64.4, 80.0, 204.0)
	front.call(64.4, 71.5, 80.0, 204.0)
	front.call(-71.5, -63.5, 244.0, 310.0)
	front.call(63.6, 71.5, 244.0, 310.0)
	var arch := PackedVector2Array([Vector2(-71.5, 204.0)])
	arch.append_array(_arc_top(0.4))
	arch.append_array([Vector2(71.5, 204.0), Vector2(71.5, 244.0), Vector2(-71.5, 244.0)])
	s.slab(gray, arch, 184.0, 200.0)
	# The bay behind the door: its spindle, the disc's hub.
	s.box(dark, Vector3(-64.4, 80.0, 183.9), Vector3(64.4, 216.4, 184.2))
	s.post(key, Vector3(0.0, 152.7, 184.0), Vector3.BACK, 1.6, 15.0)
	s.post(nickel, Vector3(0.0, 152.7, 184.0), Vector3.BACK, 4.6, 7.2, 6.4)
	# The drives' recess, the black strip with 0 and 1, the two faces.
	s.box(gray, Vector3(-63.5, 244.0, 184.0), Vector3(63.6, 310.0, 191.4))
	s.box(gloss, Vector3(52.4, 249.0, 191.0), Vector3(56.8, 305.2, 191.7))
	for top: float in [279.5, 248.4]:
		s.box(drive, Vector3(-51.0, top, 184.0), Vector3(50.6, top + 25.1, 192.0))
		s.box(hole, Vector3(-46.7, top + 13.0, 191.0), Vector3(46.4, top + 19.5, 192.1))
		s.box(hole, Vector3(-17.3, top + 2.8, 191.0), Vector3(18.9, top + 13.05, 192.06))
	# OPEN's well, the windows, the microphone's slots.
	s.post(hole, Vector3(49.3, 219.2, 199.0), Vector3.BACK, 1.1, 7.0)
	for i in 6:
		var x := lerpf(-55.5, -46.6, float(i) / 5.0)
		s.box(hole, Vector3(x - 0.5, 37.2, 199.0), Vector3(x + 0.5, 42.0, 200.1))
	for r: Array in [[-20.6, 15.9, 46.4, 56.8], [26.3, 57.3, 45.7, 56.1]]:
		s.box(hole, Vector3(r[0], r[2], 199.0), Vector3(r[1], r[3], 200.1))
	# KEYBOARD: a round Hirose, its nickel ring, eight ways.
	var kb := Vector3(-51.2, 22.1, 200.0)
	s.ring(nickel, ConnectorShapes.circle(6.6, 24, Vector2(kb.x, kb.y)), ConnectorShapes.circle(5.35, 24, Vector2(kb.x, kb.y)), Vector2(kb.x, kb.y), 199.0, 201.0)
	s.post(hole, Vector3(kb.x, kb.y, 199.5), Vector3.BACK, 0.62, 5.4)
	s.post(dark, Vector3(kb.x, kb.y, 199.6), Vector3.BACK, 1.0, 4.0)
	for x: Array in [[-32.6, 20.4], [-17.5, 20.2]]:
		var c := Vector2(x[0], x[1])
		s.ring(dark, ConnectorShapes.circle(4.4, 20, c), ConnectorShapes.circle(1.9, 20, c), c, 199.0, 200.3)
		s.post(hole, Vector3(c.x, c.y, 199.5), Vector3.BACK, 0.6, 1.95)
	# PAD & MOUSE: two DE-9 males in their openings.
	var roles := {"metal": nickel, "core": dark, "cavity": hole, "pin": StandInSolids.paint(Color8(214, 178, 74), 0.3, 0.7)}
	for x: float in [14.85, 47.6]:
		ConnectorShapes.dsub_socket(s.sink(roles, Transform3D(Basis.IDENTITY, Vector3(x, 20.35, 196.0) * MM)), "E", true, -6.0, false)
		s.box(dark, Vector3(x - 12.55, 13.5, 183.9), Vector3(x + 12.6, 27.2, 184.3))
	# The raised sides: flush at the seam, 5.5 out over the flat field.
	for side: float in [1.0, -1.0]:
		var frame := Transform3D(Basis(Vector3.FORWARD * side, Vector3.UP, Vector3.RIGHT * side), Vector3(0.0, 164.9, 0.0))
		s.slab(gray, ConnectorShapes.rrect(309.0, 195.0, 9.0, 3), 71.4, 77.0, frame, Vector2(1.19, 1.4))
		for i in 6:
			var z := lerpf(121.5, 87.5, float(i) / 5.0)
			s.box(hole, Vector3(71.4 * side, 3.0, z - 1.5), Vector3(71.7 * side, 23.2, z + 1.5))
	for i in 11:
		for j in 11:
			var at := Vector3(77.0, lerpf(182.7, 235.6, float(j) / 10.0), lerpf(69.0, 124.0, float(i) / 10.0))
			s.quad(hole, at + Vector3(0.05, -1.1, -1.1), at + Vector3(0.05, 1.1, -1.1), at + Vector3(0.05, 1.1, 1.1), at + Vector3(0.05, -1.1, 1.1), Vector3.RIGHT)
	s.box(hole, Vector3(76.0, 70.8, 133.0), Vector3(77.1, 85.8, 148.0))
	_build_back(s, gray, hole, dark, nickel, roles)
	for x: float in [-52.0, 52.0]:
		for z: float in [-170.0, 170.0]:
			s.post(dark, Vector3(x, 0.0, z), Vector3.UP, 1.6, 8.0, -1.0, 12)
	s.commit(shell, "Body")
	_build_parts(shell, gray, gloss, key, dark, unlit, flat)
	_build_print(shell)
	_build_anchors(shell)
	print("[%s] built" % log_tag)


static func _rect(x0: float, x1: float, y0: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])


## The CD door's top: level shoulders at 203.5 and an arc between, 73.4 across, 216 at its crown.
static func _arc_top(gap := 0.0) -> PackedVector2Array:
	var half := 36.7
	var rise := 12.5
	var r := (half * half + rise * rise) / (2.0 * rise)
	var out := PackedVector2Array()
	for i in 13:
		var x := lerpf(-half, half, float(i) / 12.0)
		out.append(Vector2(x, 216.0 + gap - r + sqrt(r * r - x * x)))
	return out


func _build_back(s: StandInSolids, gray: Material, hole: Material, dark: Material, nickel: Material, roles: Dictionary) -> void:
	var skin := func(x0: float, x1: float, y0: float, y1: float) -> void:
		s.box(gray, Vector3(x0, y0, -200.0), Vector3(x1, y1, -190.0))
	skin.call(-17.5, 71.5, 1.5, 310.0)
	skin.call(-71.5, -63.8, 1.5, 310.0)
	skin.call(-63.8, -17.5, 1.5, 18.3)
	skin.call(-63.8, -17.5, 293.6, 310.0)
	skin.call(-36.7, -17.5, 18.3, 177.0)
	s.box(nickel, Vector3(-63.8, 18.3, -190.6), Vector3(-17.5, 293.6, -190.0))
	# ANALOG RGB stands on end, its wide side to the left of one facing the front (-X).
	var rear := Basis(Vector3.UP, PI)
	var on_end := Basis(Vector3.DOWN, Vector3.LEFT, Vector3.FORWARD)
	ConnectorShapes.dsub_socket(s.sink(roles, Transform3D(on_end, Vector3(-49.1, 264.9, -197.6) * MM)), "A", false, -6.0, true)
	ConnectorShapes.dsub_socket(s.sink(roles, Transform3D(on_end, Vector3(-48.8, 143.7, -197.6) * MM)), "B", false, -6.0, true)
	s.box(dark, Vector3(-32.0, 245.0, -196.0), Vector3(-22.8, 287.0, -190.0))
	s.box(hole, Vector3(-29.4, 249.0, -196.1), Vector3(-25.4, 283.0, -195.0))
	var blue := StandInSolids.paint(RIBBON, 0.45)
	for r: Array in [[blue, -37.5, -27.1, 180.5, 233.5], [dark, -55.4, -45.0, 24.0, 105.0]]:
		s.box(r[0], Vector3(r[1], r[3], -197.0), Vector3(r[2], r[4], -190.0))
		s.box(hole, Vector3(float(r[1]) + 2.6, float(r[3]) + 3.5, -197.1), Vector3(float(r[2]) - 2.6, float(r[4]) - 3.5, -196.0))
	var tints := [Color8(214, 188, 134), Color8(150, 22, 26)]
	for i in 4:
		var jack := roles.duplicate()
		jack["insulator"] = StandInSolids.paint(tints[i % 2], 0.4)
		ConnectorShapes.rca_jack(s.sink(jack, Transform3D(rear, Vector3(-26.1, [83.0, 66.0, 49.3, 32.6][i], -201.6) * MM)), 1.6)
	# Three card slots' covers, the vents, the outlet, the cord's bushing.
	s.box(hole, Vector3(-10.6, 158.0, -200.1), Vector3(66.0, 303.0, -199.0))
	for x: float in [51.6, 26.2, 1.2]:
		s.box(nickel, Vector3(x - 11.3, 160.0, -200.9), Vector3(x + 11.3, 301.0, -199.0))
	for col: Array in [[28.4, 66.4], [-13.6, 24.4]]:
		for i in 11:
			var y := lerpf(142.5, 70.2, float(i) / 10.0)
			s.box(hole, Vector3(col[0], y - 1.85, -200.1), Vector3(col[1], y + 1.85, -199.0))
	var outlet := StandInSolids.paint(OUTLET, 0.5)
	s.box(outlet, Vector3(-10.5, 9.0, -201.0), Vector3(17.0, 36.2, -199.0))
	for x: float in [-3.1, 9.6]:
		s.box(hole, Vector3(x - 0.9, 24.0, -201.1), Vector3(x + 0.9, 32.0, -200.0))
	s.post(hole, Vector3(3.25, 17.0, -200.2), Vector3.FORWARD, 0.9, 2.4)
	s.box(dark, Vector3(17.6, 9.0, -200.6), Vector3(35.6, 36.2, -199.0))
	s.post(dark, Vector3(26.3, 10.3, -199.0), Vector3.FORWARD, 5.6, 5.0, 4.4)


## Everything that moves, and the lamps.
func _build_parts(shell: Node3D, gray: Material, gloss: Material, key: Material, dark: Material, unlit: Material, flat: Transform3D) -> void:
	var door := StandInSolids.empty(shell, "CdDoorPivot", Vector3(0.0, 82.0, 199.0))
	var down := Transform3D(Basis.IDENTITY, Vector3(0.0, -82.0, -199.0))
	var d := StandInSolids.new()
	var leaf := PackedVector2Array([Vector2(-64.0, 80.5), Vector2(-64.0, 203.5)])
	leaf.append_array(_arc_top())
	leaf.append_array([Vector2(64.0, 203.5), Vector2(64.0, 80.5)])
	d.slab(gray, leaf, 196.0, 200.0, down)
	var mid := Vector2(0.0, 152.7)
	d.ring(gloss, ConnectorShapes.circle(53.0, 40, mid), ConnectorShapes.circle(26.0, 40, mid), mid, 199.9, 200.3, down)
	d.commit(door, "CdDoor")
	StandInSolids.words(door, "FM TOWNS", Vector3(0.0, 70.7, 1.25), 7.0, GREEN, Basis.IDENTITY)
	StandInSolids.words(door, "COMPACT DISC", Vector3(-43.0, 8.0, 1.25), 2.6, INK, Basis.IDENTITY)

	var part := func(called: String, at: Vector3, mesh_name: String, draw: Callable) -> void:
		var pivot := StandInSolids.empty(shell, called, at)
		var p := StandInSolids.new()
		draw.call(p)
		p.commit(pivot, mesh_name)
	part.call("OpenPivot", Vector3(49.3, 219.2, 200.3), "OpenButton", func(p: StandInSolids) -> void:
		p.post(key, Vector3(0.0, 0.0, -4.0), Vector3.BACK, 4.0, 6.6))
	part.call("VolumePivot", Vector3(-2.35, 51.6, 197.0), "VolumeKey", func(p: StandInSolids) -> void:
		p.box(key, Vector3(-17.85, -4.8, -3.0), Vector3(17.85, 4.8, 3.6)))
	part.call("PowerPivot", Vector3(41.8, 50.9, 200.4), "PowerButton", func(p: StandInSolids) -> void:
		p.box(key, Vector3(-15.1, -4.8, -4.0), Vector3(15.1, 4.8, 0.0)))
	part.call("ResetPivot", Vector3(77.3, 78.3, 140.5), "ResetButton", func(p: StandInSolids) -> void:
		p.box(key, Vector3(-4.0, -7.0, -7.0), Vector3(0.0, 7.0, 7.0)))
	var tan := StandInSolids.paint(COVER, 0.55)
	for i in 2:
		part.call("PadCover%dPivot" % (i + 1), Vector3([14.85, 47.6][i], 20.35, 197.8), "PadCover%d" % (i + 1), func(p: StandInSolids) -> void:
			p.slab(tan, ConnectorShapes.rrect(24.7, 13.3, 1.0, 2), 0.2, 2.2))
	for i in 2:
		var top: float = [279.5, 248.4][i]
		part.call("Eject%dPivot" % i, Vector3(30.8, top + 5.775, 192.35), "Eject%d" % i, func(p: StandInSolids) -> void:
			p.box(dark, Vector3(-5.6, -2.875, -6.0), Vector3(5.6, 2.875, 1.4)))
		part.call("Flap%dPivot" % i, Vector3(-0.2, top + 19.2, 190.5), "Flap%d" % i, func(p: StandInSolids) -> void:
			p.box(StandInSolids.paint(DRIVE.darkened(0.25), 0.5), Vector3(-46.3, -5.9, 1.0), Vector3(46.3, 0.1, 1.75)))
		part.call("Drive%dLampPivot" % i, Vector3(-32.2, top + 3.65, 192.0), "Drive%dLamp" % i, func(p: StandInSolids) -> void:
			p.box(unlit, Vector3(-2.6, -1.05, -1.0), Vector3(2.6, 1.05, 0.2)))
	part.call("PowerLampPivot", Vector3(31.5, 58.9, 200.0), "PowerLamp", func(p: StandInSolids) -> void:
		p.post(unlit, Vector3(0.0, 0.0, -1.0), Vector3.BACK, 1.3, 1.3))
	part.call("LevelLampPivot", Vector3(15.55, 68.7, 200.0), "LevelLamp", func(p: StandInSolids) -> void:
		p.box(gloss, Vector3(-33.05, -1.15, -1.0), Vector3(33.05, 1.15, 0.2)))
	part.call("CdLampPivot", Vector3(-43.15, 68.1, 200.0), "CdLamp", func(p: StandInSolids) -> void:
		p.box(gloss, Vector3(-8.35, -2.6, -1.0), Vector3(8.35, 2.6, 0.2)))
	part.call("HandlePivot", Vector3(-5.8, 326.6, 90.4), "Handle", func(p: StandInSolids) -> void:
		p.slab(gray, ConnectorShapes.rrect(31.4, 164.0, 5.0, 3, Vector2(1.0, -82.8)), -1.2, 9.0, flat))


func _build_print(shell: Node3D) -> void:
	for row: Array in [["FUJITSU", -52.8, 316.0, 4.4], ["OPEN", 34.9, 219.2, 2.6], ["MIN", -25.0, 68.7, 2.0], ["MAX", 55.4, 68.7, 2.0],
			["VOLUME", -2.4, 59.5, 2.4], ["POWER", 41.4, 58.9, 2.4], ["KEYBOARD", -50.7, 31.7, 2.4], ["MIC", -32.6, 26.9, 2.2],
			["PHONES", -17.5, 26.9, 2.2], ["PAD & MOUSE", 31.2, 31.1, 2.2]]:
		StandInSolids.words(shell, row[0], Vector3(row[1], row[2], 200.25), row[3], INK, Basis.IDENTITY)
	for row: Array in [["0", 292.5], ["1", 261.4]]:
		StandInSolids.words(shell, row[0], Vector3(54.6, row[1], 191.9), 3.0, INK, Basis.IDENTITY)
	StandInSolids.words(shell, "FM TOWNS", Vector3(77.2, 165.4, -6.5), 18.0, GREEN, Basis(Vector3.UP, PI * 0.5))
	StandInSolids.words(shell, "FM TOWNS", Vector3(-77.2, 165.4, 2.5), 18.0, GREEN, Basis(Vector3.UP, -PI * 0.5))
	var back := Basis(Vector3.UP, PI)
	for row: Array in [["ANALOG RGB", -54.0, 298.0], ["EXT-FDD", -29.0, 298.0], ["PRINTER", -54.0, 204.0], ["RS-232C", -26.0, 145.0],
			["SCSI", -50.6, 14.5], ["AUDIO IN", -26.0, 95.5], ["AUDIO OUT", -26.0, 57.8]]:
		StandInSolids.words(shell, row[0], Vector3(row[1], row[2], -200.3), 2.4, INK, back)


func _build_anchors(shell: Node3D) -> void:
	for row: Array in [["DiscAnchor", Vector3(0.0, 152.7, 186.6)], ["Disk0Anchor", Vector3(-0.15, 295.35, 142.0)], ["Disk1Anchor", Vector3(-0.15, 264.25, 142.0)],
			["KeyboardAnchor", Vector3(-51.2, 22.1, 200.0)], ["MicAnchor", Vector3(-32.6, 20.4, 199.7)], ["PhonesAnchor", Vector3(-17.5, 20.2, 199.7)],
			["Pad1Anchor", Vector3(14.85, 20.35, 196.0)], ["Pad2Anchor", Vector3(47.6, 20.35, 196.0)], ["AnalogRGBAnchor", Vector3(-49.1, 264.9, -197.6)],
			["AudioOutLAnchor", Vector3(-26.1, 49.3, -198.2)], ["AudioOutRAnchor", Vector3(-26.1, 32.6, -198.2)],
			["MainsCordAnchor", Vector3(26.3, 10.29, -204.6)]]:
		StandInSolids.empty(shell, row[0], row[1])


# ── what the parts do ────────────────────────────────────────────────────────

func _wire_case() -> void:
	_power_light_mesh = _part("PowerLamp") as MeshInstance3D
	if _power_light_mesh != null:
		prep_power_light(Color(0.15, 1.0, 0.25), Color(0.1, 1.0, 0.2), 0.00003, 1.6)
		set_power_light(false)
	_door = CdiSwing.hang(self, _part("CdDoorPivot"), "CdDoor", DOOR_OPEN_DEG, 1.0, false,
		AABB(Vector3(-0.064, 0.068, -0.006), Vector3(0.128, 0.066, 0.012)))
	_door.hinge.grip_engages = true
	_door.swung.connect(_on_door_swung)
	# The places the game looks for by its own names.
	var cord := Marker3D.new()
	cord.name = "PowerCordExit"
	add_child(cord)
	cord.position = _at("MainsCordAnchor")
	var keyboard := Marker3D.new()
	keyboard.name = "KeyboardSeat"
	add_child(keyboard)
	keyboard.transform = Transform3D(Basis(Vector3.UP, PI), _at("KeyboardAnchor"))
	_make_eject()
	_build_volume()


# ── the CD door ──────────────────────────────────────────────────────────────

func disc_loader() -> int:
	return MediaDimensions.LOADER_TRAY


func has_eject_button() -> bool:
	return true


func has_spring_latched_lid() -> bool:
	return true


func get_disc_lid_pivot() -> Node3D:
	return null


func _on_door_swung(_deg: float) -> void:
	if _door.is_open() == _told_open:
		return
	_told_open = _door.is_open()
	var host := get_parent()
	if host != null and host.has_method("lid_reports_open"):
		_telling = true
		host.lid_reports_open(_told_open, _door.hinge)
		_telling = false


func play_open() -> void:
	if _telling or _door == null:
		return
	_told_open = true
	if not _door.is_open():
		_door.swing_to(DOOR_OPEN_DEG)


func play_close() -> void:
	if _telling or _door == null:
		return
	_told_open = false
	if _door.degrees() > 0.0:
		_door.swing_to(0.0)


func is_tray_moving() -> bool:
	return _door != null and _door.is_moving()


func get_lid_angle_deg() -> float:
	return _door.degrees() if _door != null else -1.0


func set_lid_angle_deg(open_deg: float) -> void:
	if _door != null:
		_door.swing_to(clampf(open_deg, 0.0, DOOR_OPEN_DEG), true)
		_told_open = _door.is_open()


func is_lid_open() -> bool:
	return _door != null and _door.is_open()


# ── the media ────────────────────────────────────────────────────────────────

func accepted_media_kinds() -> Array:
	return [MediaForm.KIND_DISC, MediaForm.KIND_FLOPPY]


## The CD's slot on the spindle; drive 0's beside it, a zone of its own made once.
func configure_cartridge_slot(slot: Node3D) -> void:
	slot.global_transform = global_transform * Transform3D(DISC_BASIS, _at("DiscAnchor"))
	var visual := slot.get_node_or_null("SlotVisual") as MeshInstance3D
	if visual != null:
		visual.hide()
	if _floppy != null:
		return
	# A plain copy of the slot, without the machine's own signals on it.
	_floppy = slot.duplicate(Node.DUPLICATE_SCRIPTS | Node.DUPLICATE_USE_INSTANTIATION) as XRToolsSnapZone
	_floppy.name = "FloppySlot"
	slot.get_parent().add_child(_floppy)
	_floppy.global_transform = global_transform * Transform3D(DISK_BASIS, _at("Disk0Anchor"))
	_floppy.enabled = true
	_floppy.grab_distance = 0.08
	var host := get_parent()
	if host != null and host.has_method("attach_secondary_slot"):
		host.call("attach_secondary_slot", _floppy)
	_floppy.has_picked_up.connect(_on_disk_in)
	_floppy.has_dropped.connect(_on_disk_out)


func floppy_zone() -> XRToolsSnapZone:
	return _floppy


func secondary_media_zone(media: Node3D) -> XRToolsSnapZone:
	if media == null:
		return null
	var kind := str(media.call("kind")) if media.has_method("kind") else str(media.get("media_kind"))
	return _floppy if kind == MediaForm.KIND_FLOPPY else null


func get_cartridge_insert_direction() -> Vector3:
	return -global_basis.z.normalized()


func _on_disk_in(_disk: Variant) -> void:
	_swing_flap(false, true)
	_stand_eject(true)


func _on_disk_out() -> void:
	_stand_eject(false)


## The flap swings in ahead of a disk and falls shut behind it. `past`: open and shut again.
func _swing_flap(open: bool, past := false) -> void:
	var flap := _part("Flap0Pivot")
	if flap == null:
		return
	if _flap_tween != null and _flap_tween.is_valid():
		_flap_tween.kill()
	if not is_inside_tree():
		flap.rotation.x = deg_to_rad(FLAP_OPEN) if open else 0.0
		return
	_flap_tween = create_tween()
	if past:
		_flap_tween.tween_property(flap, "rotation:x", deg_to_rad(FLAP_OPEN), FLAP_SEC)
	_flap_tween.tween_property(flap, "rotation:x", deg_to_rad(FLAP_OPEN) if open else 0.0, FLAP_SEC)


var _eject: VRButton = null
var _eject_rest := Vector3.ZERO


## Drive 0's own button: the machine's EJECT is the CD's OPEN.
func _make_eject() -> void:
	var cap := _part("Eject0") as MeshInstance3D
	if cap == null:
		push_warning("[%s] Eject0 is missing: drive 0 has no button" % log_tag)
		return
	_eject = _touch_button("Drive0Eject", cap, Vector3(0.013, 0.008, 0.010))
	_eject.depress_axis = Vector3.FORWARD
	_eject_rest = cap.position
	_eject.button_pressed.connect(eject_floppy)


## A button over `cap`, which it outlines and does not move.
func _touch_button(called: String, cap: MeshInstance3D, size: Vector3, off := Vector3.ZERO) -> VRButton:
	var b := VRButton.new()
	b.name = called
	b.state_tint = false
	b.depress_depth = 0.0001
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	b.add_child(col)
	var mark := MeshInstance3D.new()
	mark.name = "ButtonMesh"
	var speck := BoxMesh.new()
	speck.size = Vector3.ONE * MM
	mark.mesh = speck
	mark.visible = false
	b.add_child(mark)
	add_child(b)
	var box_of := _pose(cap) * cap.get_aabb()
	b.position = box_of.get_center() + off
	b.set_outline_mesh(cap)
	return b


func drive_eject_button() -> VRButton:
	return _eject


func _stand_eject(out: bool) -> void:
	var cap := _part("Eject0")
	if cap != null:
		cap.position = _eject_rest + (Vector3(0.0, 0.0, EJECT_OUT) if out else Vector3.ZERO)


func eject_floppy() -> void:
	var cap := _part("Eject0")
	if cap != null and is_inside_tree():
		var tw := create_tween()
		tw.tween_property(cap, "position", _eject_rest - Vector3(0.0, 0.0, EJECT_PRESS), 0.05)
		tw.tween_property(cap, "position", _eject_rest, 0.08)
	var ej := CartridgeEjector.of(self)
	ej.direction = Vector3.BACK
	ej.lift = EJECT_POP
	ej.clear = 0.12
	var disk := ej.eject(_floppy)
	print("[%s] drive 0 EJECT: %s" % [log_tag, str(disk.name) + " pushed out" if disk != null else "no disk in it"])
	if disk == null:
		return
	_swing_flap(true)
	if disk.has_signal("picked_up"):
		disk.connect("picked_up", func(_by: Variant) -> void: _swing_flap(false), CONNECT_ONE_SHOT)


# ── the buttons and the volume ───────────────────────────────────────────────

func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	_give_cap(power_btn, "PowerButton", POWER_PRESS, Vector3.FORWARD)
	_give_cap(reset_btn, "ResetButton", POWER_PRESS, Vector3.LEFT)
	_give_cap(eject_btn, "OpenButton", POWER_PRESS, Vector3.FORWARD)


## VOLUME: one key that rocks, down at its left end and up at its right, and the level in the window.
func _build_volume() -> void:
	var cap := _part("VolumeKey") as MeshInstance3D
	if cap == null:
		return
	for side: float in [-1.0, 1.0]:
		var b := _touch_button("VolumeUp" if side > 0.0 else "VolumeDown", cap, Vector3(0.016, 0.0096, 0.009), Vector3(0.009 * side, 0.0, 0.0))
		b.depress_axis = Vector3.FORWARD
		b.button_pressed.connect(_step_volume.bind(side))
		_volume_buttons.append(b)
	var window := _part("LevelLamp") as MeshInstance3D
	if window != null:
		var box := _pose(window) * window.get_aabb()
		_level_bar = MeshInstance3D.new()
		_level_bar.name = "LevelBar"
		var bar := BoxMesh.new()
		bar.size = Vector3(box.size.x - 0.0016, minf(box.size.y, 0.0023) * 0.5, 0.0001)
		_level_bar.mesh = bar
		var lit := StandardMaterial3D.new()
		lit.albedo_color = Color(0.2, 1.0, 0.35)
		lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_level_bar.material_override = lit
		_level_bar.set_meta(&"box", box)
		add_child(_level_bar)
	_show_level(false)


func volume_buttons() -> Array[VRButton]:
	return _volume_buttons


func _step_volume(side: float) -> void:
	var pivot := _part("VolumePivot")
	if pivot != null and is_inside_tree():
		var tw := create_tween()
		tw.tween_property(pivot, "rotation:y", deg_to_rad(VOLUME_TILT) * side, 0.05)
		tw.tween_interval(0.06)
		tw.tween_property(pivot, "rotation:y", 0.0, 0.08)
	set_volume(_volume + VOLUME_STEP * side)


func set_volume(v: float) -> void:
	_volume = clampf(snappedf(v, 0.01), 0.0, 1.0)
	_apply_volume()


func volume() -> float:
	return _volume


func _apply_volume() -> void:
	var host := get_parent()
	if host != null and host.has_method("set_audio_volume"):
		host.call("set_audio_volume", _volume)
	_show_level(host != null and bool(host.get("is_powered_on")))


func _show_level(on: bool) -> void:
	if _level_bar == null:
		return
	var box: AABB = _level_bar.get_meta(&"box")
	_level_bar.visible = on and _volume > 0.0
	_level_bar.scale.x = maxf(_volume, 0.001)
	_level_bar.position = Vector3(box.position.x + 0.0008 + (box.size.x - 0.0016) * _volume * 0.5, box.get_center().y, box.end.z + 0.0002)


## The machine's level is its own key's, whatever set shows its picture.
func sets_own_volume() -> bool:
	return true


func menu_rows() -> Array:
	return [{"id": "volume", "label": "Volume", "kind": "slider", "value": _volume, "min": 0.0, "max": 1.0, "step": 0.05}]


func set_menu_row(id: String, value: Variant) -> void:
	if id == "volume":
		set_volume(float(value))


func on_power_on() -> void:
	super()
	set_power_light(true)
	_apply_volume()
	_show_level(true)


func on_power_off() -> void:
	super()
	set_power_light(false)
	_show_level(false)


# ── the ports ────────────────────────────────────────────────────────────────

## Two DE-9s, a plug in along -Z, wide side up, each behind a cover that pulls off (PortCover).
func configure_controller_ports(port_zones: Array) -> void:
	for i in mini(port_zones.size(), 2):
		(port_zones[i] as Node3D).transform = Transform3D(Basis(Vector3.BACK, PI), _at("Pad%dAnchor" % (i + 1)))
	hide_port_placeholders(port_zones)
	for i in mini(port_zones.size(), 2):
		_build_pad_cover(i, port_zones[i] as XRToolsSnapZone)


func _build_pad_cover(i: int, zone: XRToolsSnapZone) -> void:
	var part := _part("PadCover%d" % (i + 1)) as MeshInstance3D
	if part == null or zone == null or port_cover_slot(PAD_SOCKETS[i]) != null:
		return
	# The case's own cover is what the loose one wears; the case keeps none.
	_cover_parts[PAD_SOCKETS[i]] = [part.mesh, _pose(part)]
	part.visible = false
	var box := _pose(part) * part.get_aabb()
	var seat := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(box.get_center().x, box.get_center().y, box.end.z - COVER_SIZE.y * 0.5))
	var slot := build_port_cover_slot(PAD_SOCKETS[i], zone, seat, COVER_SIZE)
	slot.grab_distance = 0.03
	slot.has_picked_up.connect(_dress_cover.bind(PAD_SOCKETS[i], seat))


func _dress_cover(what: Variant, socket_id: String, seat: Transform3D) -> void:
	var cover := what as PortCover
	if cover == null or cover.has_node("Shell"):
		return
	var from: Array = _cover_parts[socket_id]
	var shell := Node3D.new()
	shell.name = "Shell"
	var mesh := MeshInstance3D.new()
	mesh.name = "Cover"
	mesh.mesh = from[0]
	mesh.transform = seat.affine_inverse() * (from[1] as Transform3D)
	shell.add_child(mesh)
	cover.add_child(shell)
	var plain := cover.get_node_or_null("Mesh") as Node3D
	if plain != null:
		plain.hide()


## Geartowns hears of a mouse on the port its socket is, and reads its moves from port 0.
func mouse_device_port(socket: int) -> int:
	return socket if socket in [0, 1] else -1


func configure_lead_socket(connector: String, socket: Node3D, index := 0, count := 1) -> void:
	var anchor := get_node_or_null("KeyboardSeat") as Node3D if connector == "fmtowns_keyboard_plug" else null
	if anchor == null:
		super(connector, socket, index, count)
		return
	place_lead_socket_at(socket, anchor)


## Only a key the machine's keyboard has reaches the core, by the RETROK Geartowns reads for it under its
## "jis" layout. It keeps its own names for some: the TOWNS' ESC is its backquote, [ its ] and ] its hash.
func core_key_code(code: int, _down: bool) -> int:
	return FmTownsKeyboardBody.core_code(code)


# ── picture and sound ────────────────────────────────────────────────────────

func av_port_channels() -> Array:
	return [RcaPort.Channel.AUDIO_L, RcaPort.Channel.AUDIO_R]


func configure_av_ports(ports: Array) -> void:
	for i in mini(ports.size(), 2):
		var port := ports[i] as Node3D
		port.position = _at(["AudioOutLAnchor", "AudioOutRAnchor"][i])
		port.rotation = Vector3(PI, 0.0, 0.0)
		if "show_jack" in port:
			port.set("show_jack", false)


## ANALOG RGB, picture only. The socket stands on end; a zone's +Y is the D's narrow side, which is +X.
func rgb_out_jack() -> Dictionary:
	return {"position": _at("AnalogRGBAnchor"), "normal": Vector3.FORWARD, "up": Vector3.RIGHT, "scene": RGB_SCENE, "name": "FmTownsRgbOut"}


func phones_with_av_ports() -> bool:
	return true


func headphone_jack() -> Dictionary:
	return {"position": _at("PhonesAnchor"), "normal": Vector3.BACK, "drawn": true}


## The loudspeaker, behind the right side's grid, until a lead carries the sound somewhere.
func audio_gate() -> Dictionary:
	var host := get_parent() as RetroSystem
	var led_away := host != null and (host._av_speaker_l >= 0 or host._av_speaker_r >= 0)
	return {"gated": not led_away, "left": true, "right": true}


func audio_speaker_positions() -> PackedVector3Array:
	return PackedVector3Array([Vector3(0.079, 0.209, 0.090), Vector3(0.079, 0.209, 0.103)])


func configure_cable_attach(attach_point: Node3D) -> void:
	attach_point.position = _at("AnalogRGBAnchor")
	var v := attach_point.get_node_or_null("PortVisual") as MeshInstance3D
	if v != null:
		v.hide()


# ── placement ────────────────────────────────────────────────────────────────

## The front stands back where something is let into it, so a hand and the desktop pointer reach it.
func configure_collision(host: Node3D) -> void:
	_box_shapes(host, [
		AABB(Vector3(-0.0755, 0.0, -0.199), Vector3(0.151, 0.080, 0.393)),
		AABB(Vector3(-0.0755, 0.080, -0.199), Vector3(0.151, 0.136, 0.382)),
		AABB(Vector3(-0.0755, 0.216, -0.199), Vector3(0.151, 0.112, 0.388)),
	])
