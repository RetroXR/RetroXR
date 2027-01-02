## RetroSystemModelVFlash -- VTech's V.Flash (2006; V.Smile Pro in Europe) in primitives, at the sizes and
## marker places of RetroXR-models' vtech/vflash/console (docs/dev/vflash.md).
##
##   EJECT      swings the lid up 51 degrees and the tray after it: the tray rises first, then tips back and
##              comes forward. A hand can work the lid too. The V.Disc rides the tray.
##   ON, OFF    two buttons. OFF is this model's own; ON does nothing while the machine is on.
##   RESTART    switches off and on: the core has no reset.
##   the strip  PLAY, STOP, NEXT and the two volume keys are FlashEm's keyboard keys 5 to 9.
##   lamps      FlashEm's LED 0 is ON's, LED 1 PLAY's.
##
## The A/V OUT is a round 4-pin socket whose cord only this console used: it leaves by the game's own
## captive composite lead. The microphone, its level switch and the memory card are for show.
##
## The parts' names are the detailed model's (RetroSystemModelStandIn), which xenu.vflash puts in.
class_name RetroSystemModelVFlash
extends RetroSystemModelStandIn

const LID_OPEN_DEG := 51.0
## The tray's way up, by how far the lid is (0 to 1).
const TRAY_UP := 0.0328
const TRAY_OUT := 0.0131
const TRAY_TIP_DEG := 11.5
const PRESS := 0.0012
const LED_POWER := 0
const LED_PLAY := 1
const ON_GLOW := Color(0.25, 1.0, 0.12)
## The strip's buttons: part -> the RETROK code FlashEm reads for it.
const STRIP := {"Button_Play": 53, "Button_Stop": 54, "Button_Next": 55, "Button_VolumeDown": 56, "Button_VolumeUp": 57}

const SHELL := Color8(163, 166, 164)
const UNDER := Color8(150, 154, 152)
const PANEL := Color8(20, 32, 122)
const INSET := Color8(46, 46, 142)
const BEZEL := Color8(186, 189, 190)
const TRAY := Color8(228, 228, 222)
const DARK := Color8(24, 24, 26)
const HOLE := Color8(5, 5, 5)
const INK := Color8(236, 236, 240)
const PORTS: Array[Vector3] = [Vector3(-78.2, 49.55, 98.95), Vector3(-44.8, 49.55, 100.82)]
## The body's columns: the ends' rounding, then each edge of an opening.
const COLUMNS: Array[float] = [-164.8, -163.8, -161.0, -156.5, -150.5, -143.5, -141.0, -130.0, -115.0, -100.0, -85.0, -70.0, -55.0, -40.0, -33.5, -24.0,
	-10.0, 5.0, 20.0, 35.0, 50.0, 65.0, 80.0, 95.0, 110.0, 120.0, 131.8, 143.5, 150.5, 156.5, 161.0, 163.8, 164.8]
const FRONT: Array[Vector2] = [Vector2(-164.8, 88.0), Vector2(-160.0, 98.0), Vector2(-150.0, 103.5), Vector2(-120.0, 103.5), Vector2(-85.0, 102.5), Vector2(-50.0, 104.5),
	Vector2(-20.0, 107.5), Vector2(5.0, 108.7), Vector2(30.0, 107.5), Vector2(65.0, 104.0), Vector2(90.0, 103.5), Vector2(130.0, 104.5), Vector2(150.0, 103.5), Vector2(160.0, 98.0), Vector2(164.8, 88.0)]
const LID_X := Vector2(-33.5, 131.8)
const LID_FRONT := 79.0

var _lid: CdiSwing = null
var _told_open := false
var _telling := false
var _tray_rest := Transform3D.IDENTITY
var _tray_deg := 0.0
var _power_btn: VRButton = null
var _off_btn: VRButton = null
var _strip: Dictionary = {}
var _keys_down: Dictionary = {}
var _lamps: Dictionary = {}


func _init() -> void:
	name = "VFlash"
	log_tag = "VFlash"


func get_controller_port_count() -> int:
	return 2


# ── the case ─────────────────────────────────────────────────────────────────

static func _front_at(x: float) -> float:
	for i in range(1, FRONT.size()):
		if x <= FRONT[i].x:
			return lerpf(FRONT[i - 1].y, FRONT[i].y, (x - FRONT[i - 1].x) / (FRONT[i].x - FRONT[i - 1].x))
	return FRONT[-1].y


## The case's lower and upper edge at `x`: flat, the ends round.
static func _span_at(x: float) -> Vector2:
	var out := maxf(absf(x) - 140.8, 0.0) / 24.0
	var drop := 1.0 - sqrt(maxf(1.0 - out * out, 0.0))
	return Vector2(12.0 + 22.0 * drop, 76.6 - 24.0 * drop)


static func _face_normal(x: float) -> Vector3:
	return Vector3(_front_at(x - 1.0) - _front_at(x + 1.0), 0.0, 2.0).normalized()


static func _edge_normal(x: float, up: float) -> Vector3:
	var lean := clampf((absf(x) - 140.8) / 24.0, 0.0, 1.0)
	return Vector3(signf(x) * lean, up * sqrt(1.0 - lean * lean), 0.0)


## A strip across two columns: bottom and top of it at each, by `at` (x, top: bool) -> Vector3.
static func _strip_quad(s: StandInSolids, mat: Material, a0: Vector3, b0: Vector3, b1: Vector3, a1: Vector3, na: Vector3, nb: Vector3) -> void:
	s.tri(mat, a0, b0, b1, na, nb, nb)
	s.tri(mat, a0, b1, a1, na, nb, na)


func _build_case() -> void:
	var shell := Node3D.new()
	shell.name = "Shell"
	add_child(shell)
	# An outline is (x, z) seen from above: this frame's +Z is the model's down, so heights go in negated.
	var flat := Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO)
	var upright := Transform3D.IDENTITY
	var silver := StandInSolids.paint(SHELL, 0.45, 0.35)
	var under := StandInSolids.paint(UNDER, 0.5, 0.35)
	var panel := StandInSolids.paint(PANEL, 0.2)
	var inset := StandInSolids.paint(INSET, 0.35)
	var bezel := StandInSolids.paint(BEZEL, 0.35, 0.45)
	var dark := StandInSolids.paint(DARK, 0.5)
	var hole := StandInSolids.paint(HOLE, 1.0)
	var white := StandInSolids.paint(TRAY, 0.45)

	var s := StandInSolids.new()
	_hull(s, silver, under, panel, bezel)
	# The bay under the lid: its floor and walls, the drive's hub.
	s.quad(white, Vector3(LID_X.x, 21.0, -103.0), Vector3(LID_X.y, 21.0, -103.0), Vector3(LID_X.y, 21.0, LID_FRONT), Vector3(LID_X.x, 21.0, LID_FRONT), Vector3.UP)
	s.quad(white, Vector3(LID_X.x, 21.0, -103.0), Vector3(LID_X.x, 76.6, -103.0), Vector3(LID_X.x, 76.6, LID_FRONT), Vector3(LID_X.x, 21.0, LID_FRONT), Vector3.RIGHT)
	s.quad(white, Vector3(LID_X.y, 21.0, -103.0), Vector3(LID_X.y, 76.6, -103.0), Vector3(LID_X.y, 76.6, LID_FRONT), Vector3(LID_X.y, 21.0, LID_FRONT), Vector3.LEFT)
	s.quad(white, Vector3(LID_X.x, 21.0, LID_FRONT), Vector3(LID_X.x, 76.6, LID_FRONT), Vector3(LID_X.y, 76.6, LID_FRONT), Vector3(LID_X.y, 21.0, LID_FRONT), Vector3.FORWARD)
	s.quad(white, Vector3(LID_X.x, 21.0, -102.9), Vector3(LID_X.x, 58.9, -102.9), Vector3(LID_X.y, 58.9, -102.9), Vector3(LID_X.y, 21.0, -102.9), Vector3.BACK)
	s.box(dark, Vector3(20.0, 21.0, -60.0), Vector3(110.0, 30.0, 30.0))
	s.post(dark, Vector3(49.5, 30.0, -18.3), Vector3.UP, 16.0, 15.0)
	# The feet and the battery's box under it.
	for x: float in [-118.0, 118.0]:
		for z: float in [-66.0, 76.0]:
			s.slab(under, ConnectorShapes.rrect(62.0, 34.0, 16.0, 5, Vector2(x, z)), -6.0, -0.0, flat)
			s.slab(under, ConnectorShapes.rrect(40.0, 24.0, 11.0, 4, Vector2(x, z)), -13.0, -6.0, flat)
	s.slab(under, ConnectorShapes.rrect(124.0, 96.0, 8.0, 3, Vector2(0.0, -10.0)), -13.0, -5.0, flat)
	# The front: the sockets' field is the hull's; each socket a dark mouth with its tongue.
	for at in PORTS:
		var mouth := Transform3D(Basis(Vector3.UP, -atan((PORTS[1].z - PORTS[0].z) / (PORTS[1].x - PORTS[0].x))), at)
		s.slab(hole, ConnectorShapes.rrect(22.8, 9.8, 2.5, 3), -1.0, 0.1, mouth)
		s.box(dark, Vector3(-6.7, -1.5, 0.0), Vector3(6.7, 1.5, 0.3), mouth)
	s.slab(silver, ConnectorShapes.rrect(33.0, 12.5, 2.5, 3, Vector2(-118.0, 49.5)), 95.0, 97.6, upright)
	s.ring(bezel, ConnectorShapes.circle(10.6, 24, Vector2(92.5, 50.6)), ConnectorShapes.circle(7.6, 24, Vector2(92.5, 50.6)), Vector2(92.5, 50.6), 101.0, 106.4, upright)
	s.ring(bezel, ConnectorShapes.circle(14.2, 28, Vector2(114.9, 50.7)), ConnectorShapes.circle(11.2, 28, Vector2(114.9, 50.7)), Vector2(114.9, 50.7), 101.0, 107.6, upright)
	# The right side: the microphone's field and the headphones'.
	var side := Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), Vector3.ZERO)
	s.slab(inset, ConnectorShapes.rrect(54.0, 22.0, 11.0, 5, Vector2(-31.0, 46.5)), 156.0, 165.1, side)
	s.slab(inset, ConnectorShapes.circle(11.4, 24, Vector2(9.0, 46.5)), 156.0, 165.1, side)
	for at: Vector3 in [Vector3(161.68, 47.5, 15.0), Vector3(161.68, 44.0, -9.0)]:
		s.post(bezel, Vector3(165.0, at.y, at.z), Vector3.RIGHT, 0.5, 3.9)
		s.post(hole, Vector3(165.1, at.y, at.z), Vector3.RIGHT, 0.5, 2.2)
	s.box(hole, Vector3(165.0, 41.0, 35.0), Vector3(165.3, 45.0, 52.0))
	# The back: the A/V socket, the DC jack, the speaker's holes.
	s.slab(silver, ConnectorShapes.rrect(52.0, 20.0, 4.0, 3, Vector2(21.5, 42.6)), -103.5, -100.0, upright)
	StandInSolids.mini_din_socket(s.sink({"metal": bezel, "core": dark, "cavity": hole}, Transform3D(Basis(Vector3.UP, PI), Vector3(38.0, 43.9, -103.6) * MM)))
	s.post(bezel, Vector3(5.1, 41.3, -103.4), Vector3.FORWARD, 0.4, 4.0)
	s.post(hole, Vector3(5.1, 41.3, -103.7), Vector3.FORWARD, 0.2, 2.8)
	for i in 9:
		for k in 4:
			s.post(hole, Vector3(-60.0 - 8.0 * i - (4.0 if k % 2 == 1 else 0.0), 48.0 + 5.0 * k, -102.9), Vector3.FORWARD, 0.2, 1.5, -1.0, 6)
	s.commit(shell, "Body")
	for i in 2:
		StandInSolids.words(shell, "PLAYER %d" % (i + 1), Vector3(PORTS[i].x, 62.0, _front_at(PORTS[i].x) + 1.0), 2.4, INK, Basis.IDENTITY)

	_build_lid(shell, silver, white, flat)
	_build_tray(shell, white)
	_build_buttons(shell, silver)
	for i in 2:
		StandInSolids.empty(shell, "Player%dAnchor" % (i + 1), PORTS[i])
	for row: Array in [["AVAnchor", Vector3(38.0, 43.9, -103.6)], ["PowerAnchor", Vector3(5.1, 41.3, -103.8)], ["HeadphoneAnchor", Vector3(165.6, 44.0, -9.0)],
			["MicrophoneAnchor", Vector3(165.6, 47.5, 15.0)], ["DiscAnchor", Vector3(49.5, 58.75, -18.3)]]:
		StandInSolids.empty(shell, row[0], row[1])
	print("[%s] built" % log_tag)


## The outer shell in strips across its columns: round at both ends, the front following its wave, the top
## open under the lid, the front stepped back where the sockets are.
func _hull(s: StandInSolids, silver: Material, under: Material, panel: Material, bezel: Material) -> void:
	for x: float in [COLUMNS[0], COLUMNS[-1]]:
		var y := _span_at(x)
		s.quad(silver, Vector3(x, y.x, -103.0), Vector3(x, y.y, -103.0), Vector3(x, y.y, _front_at(x)), Vector3(x, y.x, _front_at(x)), Vector3(signf(x), 0.0, 0.0))
	for i in COLUMNS.size() - 1:
		var a := COLUMNS[i]
		var b := COLUMNS[i + 1]
		var ya := _span_at(a)
		var yb := _span_at(b)
		var za := _front_at(a)
		var zb := _front_at(b)
		var mid := (a + b) * 0.5
		var lid := mid > LID_X.x and mid < LID_X.y
		var back := LID_FRONT if lid else -103.0
		_strip_quad(s, silver, Vector3(a, ya.y, back), Vector3(b, yb.y, back), Vector3(b, yb.y, zb), Vector3(a, ya.y, za), _edge_normal(a, 1.0), _edge_normal(b, 1.0))
		_strip_quad(s, under, Vector3(a, ya.x, -103.0), Vector3(b, yb.x, -103.0), Vector3(b, yb.x, zb), Vector3(a, ya.x, za), _edge_normal(a, -1.0), _edge_normal(b, -1.0))
		var top := 58.9 if lid else 0.0
		s.quad(silver, Vector3(a, ya.x, -103.0), Vector3(b, yb.x, -103.0), Vector3(b, top if lid else yb.y, -103.0), Vector3(a, top if lid else ya.y, -103.0), Vector3.FORWARD)
		var na := _face_normal(a)
		var nb := _face_normal(b)
		var bands := [[0.0, 24.0, silver], [24.0, 36.5, panel], [36.5, 62.5 - 4.0, panel], [58.5, 68.0, panel], [68.0, 100.0, silver]]
		var field := mid > -141.0 and mid < -24.0
		for band: Array in bands:
			var la := Vector3(a, maxf(ya.x, band[0]), za)
			var lb := Vector3(b, maxf(yb.x, band[0]), zb)
			var ha := Vector3(a, minf(ya.y, band[1]), za)
			var hb := Vector3(b, minf(yb.y, band[1]), zb)
			if ha.y <= la.y or hb.y <= lb.y:
				continue
			if field and is_equal_approx(float(band[0]), 36.5):
				_sockets_field(s, bezel, la, lb, ha, hb)
				continue
			var mat: Material = band[2] if absf(mid) < 152.0 else silver
			_strip_quad(s, mat, la, lb, hb, ha, na, nb)


static func _field_z(x: float) -> float:
	return PORTS[0].z + (x - PORTS[0].x) * (PORTS[1].z - PORTS[0].z) / (PORTS[1].x - PORTS[0].x)


## One column of the sockets' field: its floor at the sockets' mouths, a wall above and below, one at an end.
func _sockets_field(s: StandInSolids, bezel: Material, la: Vector3, lb: Vector3, ha: Vector3, hb: Vector3) -> void:
	var za := _field_z(la.x)
	var zb := _field_z(lb.x)
	s.quad(bezel, Vector3(la.x, la.y, za), Vector3(lb.x, lb.y, zb), Vector3(hb.x, hb.y, zb), Vector3(ha.x, ha.y, za), Vector3.BACK)
	s.quad(bezel, la, lb, Vector3(lb.x, lb.y, zb), Vector3(la.x, la.y, za), Vector3.UP)
	s.quad(bezel, ha, hb, Vector3(hb.x, hb.y, zb), Vector3(ha.x, ha.y, za), Vector3.DOWN)
	if la.x <= -141.0:
		s.quad(bezel, la, ha, Vector3(ha.x, ha.y, za), Vector3(la.x, la.y, za), Vector3.RIGHT)
	if lb.x >= -24.0:
		s.quad(bezel, lb, hb, Vector3(hb.x, hb.y, zb), Vector3(lb.x, lb.y, zb), Vector3.LEFT)


func _build_lid(shell: Node3D, silver: Material, white: Material, flat: Transform3D) -> void:
	var at := Vector3(48.5, 69.5, -99.0)
	var pivot := StandInSolids.empty(shell, "LidPivot", at)
	var l := StandInSolids.new()
	var outline := PackedVector2Array([Vector2(LID_X.x + 0.4, -102.6), Vector2(LID_X.y - 0.4, -102.6), Vector2(LID_X.y - 0.4, LID_FRONT - 0.4), Vector2(LID_X.x + 0.4, LID_FRONT - 0.4)])
	for i in outline.size():
		outline[i] -= Vector2(at.x, at.z)
	var middle := Vector2(50.95, 29.5) - Vector2(at.x, at.z)
	var rim := _three_lobes(middle, 0.0)
	var pane := _three_lobes(middle, 3.0)
	l.ring(silver, outline, rim, middle, -7.1, -4.6, flat)
	l.ring(white, outline, rim, middle, -4.6, -4.4, flat)
	l.ring(StandInSolids.paint(Color8(140, 142, 206), 0.3), rim, pane, middle, -7.3, -4.4, flat)
	# The back edge turns down between the hinge's arms.
	l.box(silver, Vector3(LID_X.x + 0.4, 58.9, -102.6) - at, Vector3(LID_X.y - 0.4, 74.2, -100.6) - at)
	l.post(StandInSolids.paint(Color8(38, 42, 110), 0.25), Vector3(50.0, 76.5, -72.0) - at, Vector3.UP, 0.3, 11.0, -1.0, 28)
	var glass := StandInSolids.paint(Color8(70, 74, 170, 150), 0.1)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	l.slab(glass, pane, -6.4, -5.2, flat)
	l.commit(pivot, "Lid")


## The window's outline: three circles run together, `inside` mm in from its edge.
static func _three_lobes(middle: Vector2, inside: float) -> PackedVector2Array:
	var upper := PackedVector2Array()
	var far := 58.0 - inside
	for i in 33:
		var x := -far * cos(PI * i / 32.0)
		var h := 17.0 + 3.0 * cos(TAU * x / 38.0) - inside
		if absf(x) > 38.0:
			h = (20.0 - inside) * sqrt(maxf(1.0 - pow((absf(x) - 38.0) / (20.0 - inside), 2.0), 0.0))
		upper.append(Vector2(x, h))
	var out := PackedVector2Array()
	for p in upper:
		out.append(middle + p)
	for i in range(upper.size() - 2, 0, -1):
		out.append(middle + Vector2(upper[i].x, -upper[i].y))
	return out


## A shallow dish the V.Disc lies in, its front wall cut down in the middle for a finger.
func _build_tray(shell: Node3D, white: Material) -> void:
	var at := Vector3(49.5, 63.5, -18.3)
	var pivot := StandInSolids.empty(shell, "TrayPivot", at)
	var t := StandInSolids.new()
	t.box(white, Vector3(-28.8, 50.5, -94.0) - at, Vector3(120.5, 53.0, 70.2) - at)
	t.box(white, Vector3(-28.8, 53.0, -94.0) - at, Vector3(-27.0, 60.5, 70.2) - at)
	t.box(white, Vector3(118.4, 53.0, -94.0) - at, Vector3(120.5, 60.5, 70.2) - at)
	t.box(white, Vector3(-27.0, 53.0, -94.0) - at, Vector3(118.4, 60.5, -92.0) - at)
	t.box(white, Vector3(-27.0, 53.0, 68.2) - at, Vector3(24.0, 63.0, 70.2) - at)
	t.box(white, Vector3(74.0, 53.0, 68.2) - at, Vector3(118.4, 63.0, 70.2) - at)
	t.commit(pivot, "Tray")


func _cap(shell: Node3D, part: String, at: Vector3) -> Node3D:
	return StandInSolids.empty(shell, part + "Pivot", at)


func _build_buttons(shell: Node3D, silver: Material) -> void:
	var flat := Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO)
	var print_ink := StandInSolids.paint(INSET, 0.5)
	var eject := StandInSolids.new()
	eject.slab(StandInSolids.paint(Color8(124, 120, 108), 0.35, 0.5), ConnectorShapes.rrect(32.4, 9.9, 4.0, 4, Vector2(-0.1, 0.45)), -0.0, 5.3, flat)
	eject.commit(_cap(shell, "Button_Eject", Vector3(49.3, 77.8, 88.0)), "Button_Eject")
	var restart := StandInSolids.new()
	var oval := PackedVector2Array()
	for i in 24:
		oval.append(Vector2(13.2 * cos(TAU * i / 24.0), 5.4 * sin(TAU * i / 24.0)))
	restart.slab(silver, oval, -0.1, 4.3, flat)
	StandInSolids.words(restart.commit(_cap(shell, "Button_Restart", Vector3(-119.4, 77.3, 87.8)), "Button_Restart"), "RESTART", Vector3(0.0, 0.3, 0.0), 2.2, Color8(90, 92, 90))
	for row: Array in [["Button_Off", Vector3(92.5, 50.6, 107.17), 7.4, 2.6, Color8(178, 60, 16), "OFF"], ["Button_On", Vector3(114.9, 50.7, 109.42), 11.1, 2.0, Color8(84, 150, 32), "ON"]]:
		var cap := StandInSolids.new()
		cap.post(StandInSolids.paint(row[4], 0.2), Vector3(0.0, 0.0, -4.0), Vector3.BACK, 4.0 + float(row[3]), float(row[2]), float(row[2]) * 0.7, 28)
		StandInSolids.words(cap.commit(_cap(shell, row[0], row[1]), row[0]), row[5], Vector3(0.0, 0.0, float(row[3]) + 0.1), 3.0, Color8(240, 210, 60), Basis.IDENTITY)
	for row: Array in [["Button_Play", 73.51, 50.2, 6.7], ["Button_Stop", 73.57, 28.5, 6.7], ["Button_Next", 73.63, 7.1, 6.7], ["Button_VolumeDown", 73.69, -13.3, 5.5], ["Button_VolumeUp", 73.74, -32.3, 5.5]]:
		var cap := StandInSolids.new()
		cap.post(silver, _STRIP_UP * -3.0, _STRIP_UP, 4.6, float(row[3]))
		_glyph(cap, print_ink, row[0])
		cap.commit(_cap(shell, row[0], Vector3(148.0, float(row[1]), float(row[2]))), row[0])
	var slide := StandInSolids.new()
	slide.box(StandInSolids.paint(BEZEL, 0.35, 0.45), Vector3(0.0, -1.7, -3.1), Vector3(5.6, 1.7, 3.1))
	slide.commit(_cap(shell, "Switch_MicLevel", Vector3(160.58, 43.0, 46.5)), "Switch_MicLevel")


## The strip lies on the top's round: its buttons look this way.
const _STRIP_UP := Vector3(0.3, 0.954, 0.0)


func _glyph(cap: StandInSolids, ink: Material, part: String) -> void:
	var out := Vector3(_STRIP_UP.y, -_STRIP_UP.x, 0.0)
	# Read from the console's right: a glyph's right is the model's back.
	var frame := Transform3D(Basis(Vector3.FORWARD, -out, _STRIP_UP), _STRIP_UP * 1.6)
	match part:
		"Button_Stop":
			cap.box(ink, Vector3(-1.4, -1.4, 0.0), Vector3(1.4, 1.4, 0.15), frame)
		"Button_Next":
			for x: float in [-2.0, 0.0]:
				cap.slab(ink, PackedVector2Array([Vector2(x, -1.5), Vector2(x + 1.9, 0.0), Vector2(x, 1.5)]), 0.0, 0.15, frame)
			cap.box(ink, Vector3(2.0, -1.5, 0.0), Vector3(2.6, 1.5, 0.15), frame)
		"Button_Play":
			cap.slab(ink, PackedVector2Array([Vector2(-1.3, -1.7), Vector2(1.7, 0.0), Vector2(-1.3, 1.7)]), 0.0, 0.15, frame)
		_:
			cap.slab(ink, PackedVector2Array([Vector2(-1.6, -0.6), Vector2(-0.4, -0.6), Vector2(0.8, -1.5), Vector2(0.8, 1.5), Vector2(-0.4, 0.6), Vector2(-1.6, 0.6)]), 0.0, 0.15, frame)
			if part == "Button_VolumeUp":
				cap.box(ink, Vector3(1.4, -1.0, 0.0), Vector3(1.8, 1.0, 0.15), frame)


# ── what the parts do ────────────────────────────────────────────────────────

func _wire_case() -> void:
	_mark_dc_jack("PowerAnchor")
	var tray := _part("TrayPivot")
	if tray != null:
		_tray_rest = tray.transform
	var lid := _part("LidPivot")
	if lid != null:
		_lid = CdiSwing.hang(self, lid, "Lid", LID_OPEN_DEG, -1.0, false, AABB(Vector3(-0.075, -0.002, 0.140), Vector3(0.150, 0.012, 0.042)))
		_lid.hinge.grip_engages = true
		_lid.swung.connect(_on_lid_swung)
	# ON's color is its first surface, PLAY's mark its last.
	_lamps[LED_POWER] = _lamp("Button_On", 0, ON_GLOW)
	_lamps[LED_PLAY] = _lamp("Button_Play", -1, ON_GLOW)
	_off_btn = _own_button("Button_Off", Vector3.FORWARD)
	if _off_btn != null:
		_off_btn.button_pressed.connect(_press_off)
	for part: String in STRIP:
		var btn := _own_button(part, -_STRIP_UP)
		if btn != null:
			btn.button_pressed.connect(_press_strip.bind(part))
			_strip[part] = btn


func _lamp(part: String, surface: int, glow: Color) -> StandardMaterial3D:
	var mi := _part(part) as MeshInstance3D
	if mi == null:
		push_warning("[%s] %s is missing" % [log_tag, part])
		return null
	var at := surface if surface >= 0 else mi.mesh.get_surface_count() + surface
	var src := mi.get_active_material(at) as BaseMaterial3D
	var m := StandardMaterial3D.new() if src == null else src.duplicate() as StandardMaterial3D
	m.emission_enabled = true
	m.emission = glow
	m.emission_energy_multiplier = 0.0
	mi.set_surface_override_material(at, m)
	return m


func set_lamp(led: int, on: bool) -> void:
	var m := _lamps.get(led) as StandardMaterial3D
	if m != null:
		m.emission_energy_multiplier = 1.2 if on else 0.0


func lamp_is_lit(led: int) -> bool:
	var m := _lamps.get(led) as StandardMaterial3D
	return m != null and m.emission_energy_multiplier > 0.0


func on_core_led(led: int, on: bool) -> void:
	set_lamp(led, on)


func on_power_on() -> void:
	super()
	set_lamp(LED_POWER, true)
	if _power_btn != null:
		_power_btn.set_interactive(false)


func on_power_off() -> void:
	super()
	_let_go_of_keys()
	set_lamp(LED_POWER, false)
	set_lamp(LED_PLAY, false)
	if _power_btn != null:
		_power_btn.set_interactive(true)


## A button the game has none for, on the cap `part`, going along `into` (this model's frame).
func _own_button(part: String, into: Vector3) -> VRButton:
	var cap := _part(part) as MeshInstance3D
	if cap == null:
		push_warning("[%s] %s is missing" % [log_tag, part])
		return null
	var btn := VRButton.new()
	btn.name = part.trim_prefix("Button_") + "Key"
	btn.trigger_radius = 0.008
	btn.interact_margin = 0.01
	btn.contact_margin = 0.005
	btn.collision_layer = VRButton.POINTABLE_LAYER
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = cap.get_aabb().size + Vector3.ONE * 0.002
	col.shape = box
	btn.add_child(col)
	var stub := MeshInstance3D.new()
	stub.name = "ButtonMesh"
	stub.hide()
	btn.add_child(stub)
	add_child(btn)
	btn.set("state_tint", false)
	_give_cap(btn, part, PRESS, into)
	return btn


func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	_power_btn = power_btn
	_give_cap(power_btn, "Button_On", PRESS, Vector3.FORWARD)
	_give_cap(reset_btn, "Button_Restart", PRESS, Vector3.DOWN)
	_give_cap(eject_btn, "Button_Eject", 0.0018, Vector3.DOWN)


func _press_off() -> void:
	var host := get_parent()
	if host != null and host.has_method("toggle_power") and (host.get("is_powered_on") == true or host.get("attracting") == true):
		host.toggle_power()


func reset_is_power_cycle() -> bool:
	return true


## The strip: a key down for as long as its button is held.
func _press_strip(part: String) -> void:
	if _keys_down.has(part):
		return
	_keys_down[part] = 0.1
	_send_key(part, true)
	print("[%s] %s" % [log_tag, part])


func _send_key(part: String, down: bool) -> void:
	var host := get_parent()
	if host != null and host.has_method("_core_key") and host.get("is_powered_on") == true:
		host._core_key(int(STRIP[part]), down)


func _let_go_of_keys() -> void:
	for part: String in _keys_down:
		_send_key(part, false)
	_keys_down.clear()


func _process(delta: float) -> void:
	if _lid != null and not is_equal_approx(_lid.degrees(), _tray_deg):
		_pose_tray(_lid.degrees())
	for part: String in _keys_down.keys():
		_keys_down[part] = float(_keys_down[part]) - delta
		if _keys_down[part] <= 0.0 and not (_strip[part] as VRButton).is_held():
			_keys_down.erase(part)
			_send_key(part, false)


# ── the lid and the tray ─────────────────────────────────────────────────────

func _pose_tray(deg: float) -> void:
	_tray_deg = deg
	var tray := _part("TrayPivot")
	if tray == null:
		return
	var q := clampf(deg / LID_OPEN_DEG, 0.0, 1.0)
	tray.transform = Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(TRAY_TIP_DEG) * pow(q, 4.0)) * _tray_rest.basis,
		_tray_rest.origin + Vector3(0.0, TRAY_UP * q, TRAY_OUT * pow(q, 6.0)))


func _on_lid_swung(_deg: float) -> void:
	_pose_tray(_lid.degrees())
	var open := _lid.is_open()
	if open == _told_open:
		return
	_told_open = open
	var host := get_parent()
	if host != null and host.has_method("lid_reports_open"):
		_telling = true
		host.lid_reports_open(open, _lid.hinge)
		_telling = false


func has_eject_button() -> bool:
	return true


func get_disc_lid_pivot() -> Node3D:
	return _part("TrayPivot")


func play_open() -> void:
	if _telling or _lid == null:
		return
	_told_open = true
	_lid.swing_to(LID_OPEN_DEG)


func play_close() -> void:
	if _telling or _lid == null:
		return
	_told_open = false
	_lid.swing_to(0.0)


func is_tray_moving() -> bool:
	return _lid != null and _lid.is_moving()


func get_lid_angle_deg() -> float:
	return _lid.degrees() if _lid != null else -1.0


func set_lid_angle_deg(open_deg: float) -> void:
	if _lid == null:
		return
	_lid.swing_to(clampf(open_deg, 0.0, LID_OPEN_DEG), true)
	_told_open = _lid.is_open()
	_pose_tray(_lid.degrees())


func is_lid_open() -> bool:
	return _lid != null and _lid.is_open()


func configure_cartridge_slot(slot: Node3D) -> void:
	slot.global_transform = global_transform * Transform3D(Basis.IDENTITY, _at("DiscAnchor"))
	var visual := slot.get_node_or_null("SlotVisual") as MeshInstance3D
	if visual != null:
		visual.hide()


func get_cartridge_insert_direction() -> Vector3:
	return -global_basis.y.normalized()


## The caddy stays still in the tray: the disc in it turns.
func spin_disc_mechanism(radians: float) -> void:
	var host := get_parent()
	var disc: Variant = host.get_snapped_cartridge() if host != null and host.has_method("get_snapped_cartridge") else null
	if disc is RetroVDisc:
		(disc as RetroVDisc).turn_platter(radians)


# ── the sockets ──────────────────────────────────────────────────────────────

## A plug goes in along -Z, its key up.
func configure_controller_ports(port_zones: Array) -> void:
	for i in mini(port_zones.size(), 2):
		(port_zones[i] as Node3D).transform = Transform3D(Basis(Vector3.BACK, PI), _at("Player%dAnchor" % (i + 1)) + Vector3(0.0, 0.0, 0.0003))
	hide_port_placeholders(port_zones)


func configure_cable_attach(attach_point: Node3D) -> void:
	attach_point.global_position = to_global(_at("AVAnchor"))
	aim_cable_exit(attach_point, Vector3(0.0, 0.0, -1.0))
	var v := attach_point.get_node_or_null("PortVisual") as MeshInstance3D
	if v != null:
		v.hide()


func headphone_jack() -> Dictionary:
	return {"position": _at("HeadphoneAnchor"), "normal": Vector3.RIGHT, "drawn": true}


# ── placement ────────────────────────────────────────────────────────────────

const CASE_BOX := AABB(Vector3(-0.1648, 0.0, -0.103), Vector3(0.3296, 0.0766, 0.208))


func configure_collision(host: Node3D) -> void:
	_box_shapes(host, [CASE_BOX])
