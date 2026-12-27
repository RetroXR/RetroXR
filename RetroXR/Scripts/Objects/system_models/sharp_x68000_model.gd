## RetroSystemModelSharpX68000 -- a primitive Sharp X68000 EXPERT in office gray, at the sizes of
## RetroXR-models' sharp/x68000/console (its GLB frame: meters, Y up from the table, +Z the front, the
## middle of the plan at x 0). Built in code; nothing is loaded.
##
##   the case      two upright towers 67.5 wide, 10 to either side of the middle, on a darker base, the
##                 carrying handle between them (drawn pushed down);
##   the front     two upright 5.25-inch drives in the left tower, 0 at the left: a disk goes in along -Z
##                 with its label to the left, whole, and its EJECT below pushes it out to be taken. A lamp
##                 over each slot is lit with a disk in it, and the one in EJECT with it. In the right
##                 tower POWER's lamp: red with the mains on, green while the computer runs; HD BUSY and
##                 TIMER stay dark. POWER is the red bar in the base, with PHONES, JOYSTICK 1, VOLUME,
##                 KEYBOARD and MOUSE beside it;
##   the back      the mains rocker over its captive cord, ANALOG RGB OUT (the picture), JOYSTICK 2; TV
##                 CONTROL and the rest are drawn;
##   the top       RESET (wired) and INTERRUPT (it moves, the core has no such key).
##
## The two drives: drive 0 is the machine's own slot, drive 1 a SecondDrive beside it. The keyboard and
## the mouse are objects of their own (ExpansionCatalog "x68000_keyboard", X68000Mouse).
##
## The sound is the loudspeaker's between the towers, at VOLUME; a plug in PHONES takes it.
class_name RetroSystemModelSharpX68000
extends RetroSystemModelC64Wedge

const MM := 0.001
const TOWERS := [[-77.5, -10.0], [10.0, 77.5]]
const FRONT := 135.0
const BACK := -135.0
## The towers' back between its upper and lower bands.
const BACK_PANEL := -131.35
const TOWER_LO := 34.3
const TOP := 363.0
const CORNER := 12.0
## The hollow across each tower: a cylinder of this radius about z SCOOP_Z, at its own height.
const SCOOP_R := 11.0
const SCOOP_Z := 139.0
const SCOOP_AT := [133.0, 302.75]

const BASE_X := 76.2
const BASE_FRONT := 133.4
const BASE_BACK := -133.8
const BASE_TOP := 29.5
const BASE_PANEL := -129.5

const CASE := Color8(124, 127, 125)
const CASE_DARK := Color8(76, 76, 74)
const PORT_BLACK := Color8(24, 24, 25)
const PORT_METAL := Color8(178, 177, 172)
const CAVITY := Color(0.02, 0.02, 0.02)
const CONTACT := Color8(184, 152, 92)
const CREAM := Color8(190, 176, 134)
const KEY_CREAM := Color8(178, 174, 158)
const KNOB := Color8(126, 118, 98)
const BAR_RED := Color8(226, 74, 44)
const INK := Color8(18, 18, 20)
const PALE := Color8(232, 233, 229)
const RED_INK := Color8(176, 36, 44)

const LAMP_GREEN := Color(0.15, 1.0, 0.25)
const LAMP_RED := Color(1.0, 0.1, 0.05)

## The drives' slots: their middles, 136 tall and 2.7 wide.
const DRIVES: Array[Vector3] = [Vector3(-57.7, 133.0, 135.0), Vector3(-29.7, 133.0, 135.0)]
const SLOT := Vector2(2.7, 136.0)
const EJECTS: Array[Vector3] = [Vector3(-57.8, 50.0, 135.0), Vector3(-30.0, 50.0, 135.0)]
const DRIVE_LAMP_Y := 216.5
## A disk seated: its near edge this far inside the face; EJECT pushes it out by EJECT_POP.
const DISK_IN := 3.0
const EJECT_POP := 0.048
## The disk upright, its label to the left, its far edge first.
const DISK_BASIS := Basis(Vector3(0, 1, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0))

const POWER_BAR := Vector3(0.0, 16.25, 133.4)
const POWER_BAR_PRESS := 3.0
const LAMPS := {"HdBusy": 25.5, "Timer": 43.2, "Power": 61.0}
const RESET := Vector3(28.4, 363.0, 98.7)
const INTERRUPT := Vector3(28.3, 363.0, 73.2)
const PHONES := Vector3(-57.3, 17.7, 132.5)
const JOY1 := Vector3(-30.0, 16.85, 134.8)
const JOY2 := Vector3(-48.0, 17.5, -130.9)
const VOLUME := Vector3(22.2, 17.7, 133.4)
const KEYBOARD := Vector3(40.0, 17.7, 131.8)
const MOUSE := Vector3(57.9, 17.7, 131.8)
const RGB := Vector3(49.75, 84.5, -134.95)
const IMAGE_IN := Vector3(28.2, 91.2, -134.05)
const TV_CONTROL := Vector3(31.0, 138.0, -129.15)
const STEREOSCOPIC := Vector3(27.5, 158.0, -129.15)
const AUDIO_IN := Vector3(-5.8, 18.7, -128.6)
const AUDIO_OUT := Vector3(-23.7, 18.7, -128.6)
const SERIAL := Vector3(36.0, 18.7, -133.4)
const ROCKER := Vector3(-56.3, 184.7, -131.35)
const ROCKER_DEG := 10.0
const CORD := Vector3(-28.0, 156.0, -141.15)
const SPEAKER := Vector3(0.0, 239.5, 6.0)

const MODEL_MARKERS := {"PhonesAnchor": PHONES, "Joystick1Anchor": JOY1, "Joystick2Anchor": JOY2,
	"RgbAnchor": RGB, "TvControlAnchor": TV_CONTROL, "AudioInAnchor": AUDIO_IN, "AudioOutAnchor": AUDIO_OUT,
	"MouseAnchor": MOUSE, "SerialAnchor": SERIAL, "ImageInAnchor": IMAGE_IN, "StereoscopicAnchor": STEREOSCOPIC}

var _volume: VRKnob = null
var _power_bar: MeshInstance3D = null
var _mains_cap: MeshInstance3D = null
var _reset_cap: MeshInstance3D = null
var _eject_caps: Array[MeshInstance3D] = []
var _eject_button: VRButton = null
var _eject_lamps: Array[StandardMaterial3D] = []
var _drive_lamps: Array[StandardMaterial3D] = []
var _second: SecondDrive = null
var _disks := [false, false]
var _standby := false
var _looked := 0.0


func _init() -> void:
	hw = 0.0775
	hd = FRONT * MM
	floor_h = 0.0016
	seam = TOWER_LO * MM
	band_top = TOP * MM
	case_color = CASE
	port_anchors = [JOY1 * MM, JOY2 * MM]
	av_anchor = RGB * MM
	power_anchor = CORD * MM
	keys = []
	key_meta = &"x68000_key"
	log_tag = "X68000"
	led_at = Vector3(LAMPS["Power"], SCOOP_AT[1], SCOOP_Z - SCOOP_R) * MM
	led_lit = 1.6
	av_port_scene = "res://Scenes/Objects/cables/x68000_rgb_port.tscn"


## Its keyboard is an object of its own on a lead.
func _build_keyboard() -> void:
	pass


# --- the case -------------------------------------------------------------------

func _build_case() -> void:
	var b := {}
	var shell := _st(b, CASE)
	var dark := _st(b, CASE_DARK)
	for i in 2:
		_tower(shell, float(TOWERS[i][0]), float(TOWERS[i][1]), float(SCOOP_AT[i]))
	_build_tops(b)
	# The base, with POWER's notch in the middle of its front, and the neck over it.
	var plan := _base_plan(BASE_X, BASE_FRONT, BASE_BACK, 10.0)
	_extrude(dark, plan, 1.6, BASE_TOP, [0, plan.size() - 1] + _long_front(plan))
	_plate(dark, plan, BASE_TOP, true)
	_plate(dark, plan, 1.6, false)
	var neck := _base_plan(BASE_X - 1.6, BASE_FRONT - 1.6, BASE_BACK + 1.6, 9.0)
	_extrude(_st(b, PORT_BLACK), neck, BASE_TOP, TOWER_LO + 0.2, [])
	_build_base_faces(b)
	for x: float in [-48.0, 48.0]:
		for z: float in [88.0, -86.5]:
			_tube(_st(b, PORT_BLACK), Vector3(x, 1.7, z) * MM, Vector3.DOWN, 6.25 * MM, 1.7 * MM, 14)
	_build_between(b)
	_commit(b, "Case")


## One tower: its plan (rounded front corners) carried up through every height at which the front or
## the back moves.
func _tower(st: SurfaceTool, x0: float, x1: float, scoop: float) -> void:
	var rows: Array = [[TOWER_LO, FRONT, BACK], [41.0, FRONT, BACK], [46.0, FRONT, BACK_PANEL]]
	var reach := sqrt(SCOOP_R * SCOOP_R - (SCOOP_Z - FRONT) * (SCOOP_Z - FRONT))
	for i in 13:
		var a := lerpf(-1.0, 1.0, float(i) / 12.0) * asin(reach / SCOOP_R)
		rows.append([scoop + SCOOP_R * sin(a), SCOOP_Z - SCOOP_R * cos(a), BACK_PANEL])
	rows.append_array([[354.0, FRONT, BACK_PANEL], [356.5, FRONT, BACK], [TOP, FRONT, BACK]])
	var last := _section(x0, x1, float(rows[0][1]), float(rows[0][2]))
	_plate(st, last, TOWER_LO, false)
	for i in range(1, rows.size()):
		var next := _section(x0, x1, float(rows[i][1]), float(rows[i][2]))
		var y0 := float(rows[i - 1][0])
		var y1 := float(rows[i][0])
		var mid := Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, 0.0) * MM
		for k in last.size():
			var a := last[k]
			var c := last[(k + 1) % last.size()]
			var d := next[(k + 1) % last.size()]
			var e := next[k]
			var pa := Vector3(a.x, y0, a.y) * MM
			var pc := Vector3(c.x, y0, c.y) * MM
			var pd := Vector3(d.x, y1, d.y) * MM
			var pe := Vector3(e.x, y1, e.y) * MM
			var n := (pd - pa).cross(pe - pc)
			if n.length_squared() < 1e-14:
				continue
			n = n.normalized()
			if n.dot((pa + pc + pd + pe) * 0.25 - mid) < 0.0:
				n = -n
			_quad(st, pa, pc, pd, pe, n)
		last = next


## The tower's plan where its front stands at `zf`, always the same points: the back's two, then each
## front corner's arc as far round as `zf` leaves it.
static func _section(x0: float, x1: float, zf: float, zb: float) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(x0, zb), Vector2(x1, zb)])
	var turn := asin(clampf((zf - (FRONT - CORNER)) / CORNER, 0.0, 1.0))
	for i in 6:
		var a := turn * float(i) / 5.0
		out.append(Vector2(x1 - CORNER + CORNER * cos(a), FRONT - CORNER + CORNER * sin(a)))
	for i in 6:
		var a := turn * float(5 - i) / 5.0
		out.append(Vector2(x0 + CORNER - CORNER * cos(a), FRONT - CORNER + CORNER * sin(a)))
	return out


## The base's plan: the front's two halves are its first and last edges.
static func _base_plan(x: float, zf: float, zb: float, r: float) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(11.3, zf)])
	for q: Array in [[x - r, zf - r, 90.0], [x - r, zb + r, 0.0], [-x + r, zb + r, -90.0], [-x + r, zf - r, -180.0]]:
		for i in 6:
			var a := deg_to_rad(float(q[2]) - 18.0 * float(i))
			out.append(Vector2(float(q[0]) + r * cos(a), float(q[1]) + r * sin(a)))
	out.append(Vector2(-11.3, zf))
	for i in 7:
		var a := deg_to_rad(180.0 + 30.0 * float(i))
		out.append(Vector2(11.3 * cos(a), 120.0 + 11.3 * sin(a) * 0.9))
	return out


## Which edges of the base's plan are its flat front and back: those faces have holes in them.
static func _long_front(plan: PackedVector2Array) -> Array:
	var out: Array = []
	for i in plan.size():
		var d := plan[(i + 1) % plan.size()] - plan[i]
		if absf(d.y) < 0.01 and absf(d.x) > 40.0:
			out.append(i)
	return out


## A plan (x, z in mm) drawn up from y0 to y1; `skip` names edges left out.
func _extrude(st: SurfaceTool, plan: PackedVector2Array, y0: float, y1: float, skip: Array) -> void:
	var area := 0.0
	for i in plan.size():
		area += plan[i].cross(plan[(i + 1) % plan.size()])
	for i in plan.size():
		if skip.has(i):
			continue
		var a := plan[i]
		var c := plan[(i + 1) % plan.size()]
		var d := c - a
		if d.length() < 1e-4:
			continue
		var out := Vector2(d.y, -d.x).normalized() * signf(area)
		_quad(st, Vector3(a.x, y0, a.y) * MM, Vector3(c.x, y0, c.y) * MM, Vector3(c.x, y1, c.y) * MM, Vector3(a.x, y1, a.y) * MM,
			Vector3(out.x, 0.0, out.y))


## A flat plan at height y, facing up or down.
func _plate(st: SurfaceTool, plan: PackedVector2Array, y: float, up: bool) -> void:
	var t := Geometry2D.triangulate_polygon(plan)
	var n := Vector3.UP if up else Vector3.DOWN
	for i in range(0, t.size(), 3):
		var p: Array[Vector3] = []
		for k in 3:
			p.append(Vector3(plan[t[i + k]].x, y, plan[t[i + k]].y) * MM)
		_tri(st, p[0], p[1], p[2], n)


## An upright face (x0..x1, y0..y1 at z, mm) with rectangular holes ([lo, hi]) through it.
func _wall(st: SurfaceTool, r: Rect2, z: float, n: Vector3, holes: Array) -> void:
	var sheet := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	for piece: PackedVector2Array in _cut_holes([sheet], holes):
		var t := Geometry2D.triangulate_polygon(piece)
		for i in range(0, t.size(), 3):
			var p: Array[Vector3] = []
			for k in 3:
				p.append(Vector3(piece[t[i + k]].x, piece[t[i + k]].y, z) * MM)
			_tri(st, p[0], p[1], p[2], n)


## A pocket behind such a hole: its four sides and its floor.
func _pocket(side: SurfaceTool, floor_st: SurfaceTool, hole: Array, z: float, floor_z: float) -> void:
	var lo: Vector2 = hole[0]
	var hi: Vector2 = hole[1]
	var n := Vector3(0.0, 0.0, signf(z - floor_z))
	var p := func(x: float, y: float, at: float) -> Vector3: return Vector3(x, y, at) * MM
	_quad(side, p.call(lo.x, lo.y, z), p.call(hi.x, lo.y, z), p.call(hi.x, lo.y, floor_z), p.call(lo.x, lo.y, floor_z), Vector3.UP)
	_quad(side, p.call(lo.x, hi.y, z), p.call(hi.x, hi.y, z), p.call(hi.x, hi.y, floor_z), p.call(lo.x, hi.y, floor_z), Vector3.DOWN)
	_quad(side, p.call(lo.x, lo.y, z), p.call(lo.x, hi.y, z), p.call(lo.x, hi.y, floor_z), p.call(lo.x, lo.y, floor_z), Vector3.RIGHT)
	_quad(side, p.call(hi.x, lo.y, z), p.call(hi.x, hi.y, z), p.call(hi.x, hi.y, floor_z), p.call(hi.x, lo.y, floor_z), Vector3.LEFT)
	_quad(floor_st, p.call(lo.x, lo.y, floor_z), p.call(hi.x, lo.y, floor_z), p.call(hi.x, hi.y, floor_z), p.call(lo.x, hi.y, floor_z), n)


static func _hole(at: Vector3, w: float, h: float) -> Array:
	return [Vector2(at.x - w * 0.5, at.y - h * 0.5), Vector2(at.x + w * 0.5, at.y + h * 0.5)]


## The tops: a sunk panel of slanted ribs in each, the right one's with slots between.
func _build_tops(b: Dictionary) -> void:
	var shell := _st(b, CASE)
	var shade := _st(b, Color8(150, 153, 151))
	var black := _st(b, CAVITY)
	for i in 2:
		var x0 := float(TOWERS[i][0])
		var x1 := float(TOWERS[i][1])
		var well := Rect2(-67.3, -122.5, 47.3, 230.5) if i == 0 else Rect2(20.0, -122.5, 47.5, 230.5)
		var plan := _section(x0, x1, FRONT, BACK)
		for r: Rect2 in [Rect2(-90, -200, well.position.x + 90, 400), Rect2(well.end.x, -200, 90 - well.end.x, 400),
				Rect2(well.position.x, -200, well.size.x, 200 + well.position.y), Rect2(well.position.x, well.end.y, well.size.x, 200)]:
			var box := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
			for piece: PackedVector2Array in Geometry2D.intersect_polygons(plan, box):
				_plate(shell, piece, TOP, true)
		var floor_y := TOP - 2.7
		var rim := PackedVector2Array([well.position, Vector2(well.end.x, well.position.y), well.end, Vector2(well.position.x, well.end.y)])
		_plate(shade, rim, floor_y, true)
		for e in 4:
			var a := rim[e]
			var c := rim[(e + 1) % 4]
			var inward := (well.get_center() - (a + c) * 0.5)
			var n := Vector3(signf(inward.x), 0, 0) if absf(a.x - c.x) < 0.01 else Vector3(0, 0, signf(inward.y))
			_quad(shell, Vector3(a.x, floor_y, a.y) * MM, Vector3(c.x, floor_y, c.y) * MM, Vector3(c.x, TOP, c.y) * MM, Vector3(a.x, TOP, a.y) * MM, n)
		var field := well.grow(-1.7)
		var clip := PackedVector2Array([field.position, Vector2(field.end.x, field.position.y), field.end, Vector2(field.position.x, field.end.y)])
		var way := Vector2(1, 1).normalized()
		var across := Vector2(1, -1).normalized()
		for k in 41:
			var mid := well.get_center() + across * (float(k) - 20.0) * 5.145
			var rib := PackedVector2Array([mid - way * 90 - across * 0.95, mid + way * 90 - across * 0.95, mid + way * 90 + across * 0.95, mid - way * 90 + across * 0.95])
			for piece: PackedVector2Array in Geometry2D.intersect_polygons(rib, clip):
				_plate(shell, piece, TOP - 0.1, true)
				_extrude(shell, piece, floor_y, TOP - 0.1, [])
			if i == 0:
				continue
			for s in 9:
				if (s + k) % 3 == 2:
					continue
				var at := mid + across * 2.57 + way * (float(s) - 4.0) * 17.2
				var slot := PackedVector2Array([at - way * 7.2 - across * 0.75, at + way * 7.2 - across * 0.75, at + way * 7.2 + across * 0.75, at - way * 7.2 + across * 0.75])
				for piece: PackedVector2Array in Geometry2D.intersect_polygons(slot, clip):
					_plate(black, piece, floor_y + 0.05, true)
	# RESET's and INTERRUPT's rings.
	for at: Vector3 in [RESET, INTERRUPT]:
		_tube(shell, Vector3(at.x, floor_height(), at.z) * MM, Vector3.UP, 5.65 * MM, 2.6 * MM, 20)


static func floor_height() -> float:
	return TOP - 2.7


## The base's front and back, their sockets in them, and the notch's.
func _build_base_faces(b: Dictionary) -> void:
	var dark := _st(b, CASE_DARK)
	var black := _st(b, PORT_BLACK)
	var y0 := 1.6
	var h := BASE_TOP - y0
	var phones := _hole(PHONES, 7.4, 7.4)
	var joy := [Vector2(-39.3, 11.8), Vector2(-20.7, 21.9)]
	_wall(dark, Rect2(-66.2, y0, 66.2 - 11.3, h), BASE_FRONT, Vector3.BACK, [phones, joy])
	var knob := _hole(VOLUME, 13.6, 13.6)
	var kb := _hole(KEYBOARD, 13.6, 13.6)
	var mouse := _hole(MOUSE, 13.6, 13.6)
	_wall(dark, Rect2(11.3, y0, 66.2 - 11.3, h), BASE_FRONT, Vector3.BACK, [knob, kb, mouse])
	for hole: Array in [phones, joy, knob, kb, mouse]:
		_pocket(dark if hole == knob else black, black, hole, BASE_FRONT, 123.0)
	var panel := [Vector2(-63.0, 5.0), Vector2(63.0, 27.5)]
	_wall(dark, Rect2(-66.2, y0, 132.4, h), BASE_BACK, Vector3.FORWARD, [panel])
	_pocket(dark, dark, [panel[0], panel[1]], BASE_BACK, BASE_PANEL + 0.0)


## What stands between the towers: the handle, the two blocks that join them, the spring's plate.
func _build_between(b: Dictionary) -> void:
	var gray := _st(b, CASE_DARK)
	var black := _st(b, PORT_BLACK)
	for z: float in [72.0, -72.0]:
		_tube(gray, Vector3(0.0, 40.0, z) * MM, Vector3.UP, 5.0 * MM, 283.0 * MM, 14)
	var arc: Array[Vector3] = []
	for i in 9:
		var a := deg_to_rad(90.0 * float(i) / 8.0)
		arc.append(Vector3(0.0, 323.0 + 32.0 * sin(a), 40.0 + 32.0 * cos(a)))
	for side: float in [1.0, -1.0]:
		for i in 8:
			var p := arc[i] * Vector3(1, 1, side)
			var q := arc[i + 1] * Vector3(1, 1, side)
			_tube(gray, p * MM, (q - p).normalized(), 5.0 * MM, (q - p).length() * MM, 14)
	_tube(gray, Vector3(0.0, 355.0, 40.0) * MM, Vector3.FORWARD, 5.0 * MM, 80.0 * MM, 14)
	for y: float in [104.0, 208.0]:
		_tube(gray, Vector3(0.0, y, 72.0) * MM, Vector3.FORWARD, 2.85 * MM, 144.0 * MM, 10)
	for y: float in [301.0, 94.0]:
		_box(_st(b, CASE), Vector3(-10.2, y - 10.0, -97.0) * MM, Vector3(10.2, y + 10.0, 97.0) * MM)
	_tube(black, SPEAKER * MM + Vector3(-0.0102, 0, 0), Vector3.RIGHT, 25.0 * MM, 4.0 * MM, 24)
	_box(black, Vector3(-10.1, 40.0, -104.0) * MM, Vector3(-9.9, 350.0, 100.0) * MM, ["-x"])
	_box(black, Vector3(9.9, 40.0, -104.0) * MM, Vector3(10.1, 350.0, 100.0) * MM, ["+x"])


# --- the details ------------------------------------------------------------------

func _build_details() -> void:
	var b := {}
	_build_front(b)
	_build_ports(b)
	_build_back(b)
	_commit(b, "Details", {PORT_METAL.to_html(): 0.4})
	_build_moving()
	_build_lamps()
	_build_volume()
	_build_print()
	_build_markers()


func _build_front(b: Dictionary) -> void:
	var cavity := _st(b, CAVITY)
	for at: Vector3 in DRIVES:
		# The slot runs down through the hollow: a strip on the face above and below it, one on its floor.
		var x0 := at.x - SLOT.x * 0.5
		var x1 := at.x + SLOT.x * 0.5
		_box(cavity, Vector3(x0, at.y - SLOT.y * 0.5, FRONT) * MM, Vector3(x1, at.y - 9.8, FRONT + 0.15) * MM, ["-z"])
		_box(cavity, Vector3(x0, at.y + 9.8, FRONT) * MM, Vector3(x1, at.y + SLOT.y * 0.5, FRONT + 0.15) * MM, ["-z"])
		var last := Vector2.ZERO
		for i in 13:
			var a := lerpf(-1.0, 1.0, float(i) / 12.0) * deg_to_rad(68.0)
			var r := SCOOP_R - 0.15
			var p := Vector2(SCOOP_Z - r * cos(a), at.y + r * sin(a))
			if i > 0:
				_quad(cavity, Vector3(x0, last.y, last.x) * MM, Vector3(x1, last.y, last.x) * MM, Vector3(x1, p.y, p.x) * MM, Vector3(x0, p.y, p.x) * MM,
					Vector3(0.0, -sin(a), cos(a)).normalized())
			last = p
	# The fascia's seam.
	for i in 2:
		for x: float in TOWERS[i]:
			if absf(x) > 20.0:
				_box(cavity, Vector3(x - 0.05, TOWER_LO, 103.8) * MM, Vector3(x + 0.05, TOP, 104.2) * MM)


## A socket's frame on the back with its D upright, the wide side toward -X (RGB, EXPANSION FDD) or +X.
static func _upright_rear(at: Vector3, wide: float) -> Transform3D:
	var y := Vector3(wide, 0, 0)
	return Transform3D(Basis(y.cross(Vector3.FORWARD), y, Vector3.FORWARD), at * MM)


func _build_ports(b: Dictionary) -> void:
	var roles := {"metal": PORT_METAL, "core": PORT_BLACK, "cavity": CAVITY, "pin": CONTACT, "gold": CONTACT, "shell": PORT_BLACK,
		"insulator": PORT_BLACK}
	# In front: JOYSTICK 1 (a DE-9's pins), KEYBOARD and MOUSE (7- and 5-pin mini-DINs), PHONES.
	ConnectorShapes.dsub_socket(_connector_sink(b, Transform3D(Basis.IDENTITY, (JOY1 - Vector3(0, 0, 1.0)) * MM), roles), "E", true, -6.0, false)
	_mini_din(_connector_sink(b, Transform3D(Basis.IDENTITY, KEYBOARD * MM), roles), 7)
	_mini_din(_connector_sink(b, Transform3D(Basis.IDENTITY, MOUSE * MM), roles), 5)
	_jack(_connector_sink(b, Transform3D(Basis.IDENTITY, PHONES * MM), roles))
	# Behind, in the base: JOYSTICK 2, RS-232C and the two AUDIO jacks.
	var pk := _connector_sink(b, _rear_frame((JOY2 - Vector3(0, 0, 2.2)) * MM), roles)
	ConnectorShapes.dsub_socket(pk, "E", true, -3.4, false)
	ConnectorShapes.dsub_socket(_connector_sink(b, _rear_frame(SERIAL * MM), roles), "B", true, -3.2, true)
	for at: Vector3 in [AUDIO_IN, AUDIO_OUT]:
		_jack(_connector_sink(b, _rear_frame(Vector3(at.x, at.y, BASE_PANEL - 0.3) * MM), roles))
	# The right tower's: RGB (holes), IMAGE IN (pins), TV CONTROL, STEREOSCOPIC, SEE THROUGH COLOR.
	ConnectorShapes.dsub_socket(_connector_sink(b, _upright_rear(RGB, -1.0), roles), "A", false, -2.8, true)
	ConnectorShapes.dsub_socket(_connector_sink(b, _upright_rear(IMAGE_IN, 1.0), roles), "B", true, -1.9, true)
	ConnectorShapes.din_socket(_connector_sink(b, _rear_frame(Vector3(TV_CONTROL.x, TV_CONTROL.y, BACK_PANEL - 0.6) * MM), roles), "262", 0.6)
	_mini_din(_connector_sink(b, _rear_frame(Vector3(STEREOSCOPIC.x, STEREOSCOPIC.y, BACK_PANEL - 0.4) * MM), roles), 7)
	ConnectorShapes.rca_jack(_connector_sink(b, _rear_frame(Vector3(49.2, 115.0, -135.85) * MM), roles), 4.5)
	print("[%s] built its ports' sockets" % log_tag)


## A mini-DIN's face at z 0: the metal ring round its black insert, the contacts' holes and the key.
static func _mini_din(s: ConnectorShapes.Sink, contacts: int) -> void:
	var ring := ConnectorShapes.circle(4.75, 20)
	var rim := ConnectorShapes.circle(6.7, 20)
	ConnectorShapes.band(s, "core", rim, ring, 0.0)
	ConnectorShapes.walls(s, "core", rim, -2.0, 0.0)
	ConnectorShapes.walls(s, "metal", ring, -2.0, 0.0, true)
	ConnectorShapes.face(s, "core", ring, -2.0)
	for i in contacts:
		var a := deg_to_rad(-60.0 + 300.0 * float(i) / float(contacts - 1) - 0.0)
		ConnectorShapes.dot(s, "cavity", Vector2(cos(a - PI * 0.5 + 0.5), sin(a - PI * 0.5 + 0.5)) * 2.9, 0.55, -1.95, 6)
	ConnectorShapes.box(s, "cavity", Vector3(-1.1, -0.9, -1.96), Vector3(1.1, 0.9, -1.93))


## A 3.5 mm jack's face at z 0.
static func _jack(s: ConnectorShapes.Sink) -> void:
	var rim := ConnectorShapes.circle(3.6, 16)
	var hole := ConnectorShapes.circle(1.8, 16)
	ConnectorShapes.band(s, "core", rim, hole, 0.0)
	ConnectorShapes.walls(s, "core", rim, -2.0, 0.0)
	ConnectorShapes.walls(s, "metal", hole, -2.0, 0.0, true)
	ConnectorShapes.face(s, "cavity", hole, -2.0)


func _build_back(b: Dictionary) -> void:
	var cavity := _st(b, CAVITY)
	var black := _st(b, PORT_BLACK)
	var cream := _st(b, CREAM)
	var metal := _st(b, PORT_METAL)
	var z := BACK_PANEL
	var flat := func(st: SurfaceTool, x0: float, x1: float, y0: float, y1: float, proud: float) -> void:
		_box(st, Vector3(x0, y0, z - proud) * MM, Vector3(x1, y1, z) * MM, ["+z"])
	# The left tower: the fan's slanted grille, the outlet, EXPANSION FDD and HARD DISK, the cord's relief.
	flat.call(cavity, -74.0, -21.3, 279.5, 338.0, 0.05)
	var grille := PackedVector2Array([Vector2(-74.0, 279.5), Vector2(-21.3, 279.5), Vector2(-21.3, 338.0), Vector2(-74.0, 338.0)])
	for run: Array in [[Vector2(1, 1), 4.45, 1.5, 9], [Vector2(1, -1), 16.8, 3.8, 2]]:
		var way := (run[0] as Vector2).normalized()
		var across := Vector2(-way.y, way.x)
		for k in range(-int(run[3]), int(run[3]) + 1):
			var mid := Vector2(-47.65, 308.75) + across * float(k) * float(run[1])
			var w := float(run[2]) * 0.5
			var bar := PackedVector2Array([mid - way * 60 - across * w, mid + way * 60 - across * w, mid + way * 60 + across * w, mid - way * 60 + across * w])
			for piece: PackedVector2Array in Geometry2D.intersect_polygons(bar, grille):
				var t := Geometry2D.triangulate_polygon(piece)
				for i in range(0, t.size(), 3):
					_tri(_st(b, CASE), Vector3(piece[t[i]].x, piece[t[i]].y, z - 0.3) * MM, Vector3(piece[t[i + 1]].x, piece[t[i + 1]].y, z - 0.3) * MM,
						Vector3(piece[t[i + 2]].x, piece[t[i + 2]].y, z - 0.3) * MM, Vector3.FORWARD)
	flat.call(black, -51.0, -23.5, 201.0, 217.5, 0.4)
	for x: float in [-43.5, -30.9]:
		flat.call(cavity, x - 0.9, x + 0.9, 205.3, 212.3, 0.5)
	flat.call(black, -62.2, -50.4, 171.6, 197.8, 0.2)
	_box(black, Vector3(-36.5, 158.0, -146.0) * MM, Vector3(-19.5, 184.5, z) * MM, ["+z"])
	flat.call(metal, -36.5, -25.0, 72.0, 142.0, 0.8)
	flat.call(black, -34.6, -26.9, 80.0, 134.0, 3.4)
	flat.call(metal, -61.5, -46.0, 55.0, 131.0, 0.8)
	flat.call(black, -58.4, -48.2, 62.0, 124.0, 3.6)
	# The right tower: the two expansion slots' covers, REMOTE, PRINTER.
	for r: Array in [[54.0, 74.2, 177.2, 354.0], [33.7, 53.7, 177.2, 354.0], [15.4, 75.0, 47.0, 177.0]]:
		for edge: Array in [[r[0], float(r[0]) + 0.4, r[2], r[3]], [float(r[1]) - 0.4, r[1], r[2], r[3]], [r[0], r[1], r[2], float(r[2]) + 0.4]]:
			flat.call(cavity, float(edge[0]), float(edge[1]), float(edge[2]), float(edge[3]), 0.04)
	flat.call(black, 20.4, 30.2, 206.8, 245.0, 0.3)
	flat.call(metal, 24.2, 26.6, 211.0, 241.0, 0.5)
	_tube(black, Vector3(26.0, 259.0, z) * MM, Vector3.FORWARD, 4.5 * MM, 0.4 * MM, 16)
	_tube(cavity, Vector3(26.0, 259.0, z - 0.4) * MM, Vector3.FORWARD, 1.8 * MM, 0.1 * MM, 12)
	# The ground screws and the plain ones.
	for at: Vector2 in [Vector2(45.0, 168.2), Vector2(-37.0, 231.5)]:
		_tube(cream, Vector3(at.x, at.y, z) * MM, Vector3.FORWARD, 5.5 * MM, 9.0 * MM, 16)
	for at: Vector2 in [Vector2(62.7, 348.4), Vector2(42.5, 349.0), Vector2(62.0, 183.0), Vector2(42.0, 183.3), Vector2(28.3, 349.2),
			Vector2(26.3, 53.5), Vector2(-35.1, 342.5), Vector2(-29.5, 194.0), Vector2(-28.6, 55.7)]:
		_tube(metal, Vector3(at.x, at.y, z) * MM, Vector3.FORWARD, 2.9 * MM, 0.8 * MM, 12)


## A cap of its own, its middle at `at`.
func _cap(node_name: String, mesh: Mesh, at: Vector3, color: Color, roughness := 0.45) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.set_surface_override_material(0, _mat(color, roughness))
	add_child(mi)
	mi.position = at * MM
	return mi


static func _brick(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size * MM
	return m


static func _disc(r: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = r * MM
	m.bottom_radius = r * MM
	m.height = h * MM
	m.radial_segments = 24
	return m


func _build_moving() -> void:
	_power_bar = _cap("PowerBar", _brick(Vector3(2.7, 20.5, 9.8)), POWER_BAR - Vector3(0, 0, 4.9), BAR_RED, 0.4)
	_mains_cap = _cap("MainsRocker", _brick(Vector3(10.4, 25.0, 6.0)), ROCKER - Vector3(0, 0, 0.5), PORT_BLACK, 0.4)
	_reset_cap = _cap("ResetButton", _disc(4.5, 4.0), RESET - Vector3(0, 1.8, 0), CREAM)
	_cap("InterruptButton", _disc(4.5, 4.0), INTERRUPT - Vector3(0, 1.8, 0), CREAM)
	for i in 2:
		_eject_caps.append(_cap("Eject%d" % i, _brick(Vector3(3.5, 7.4, 3.0)), EJECTS[i] - Vector3(0, 0, 1.1), KEY_CREAM))


## A lens `r` across at `at`, facing the front; its own material, dark until lit.
func _lens(node_name: String, at: Vector3, r: float, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _disc(r, 0.4)
	mi.set_surface_override_material(0, _mat(PORT_BLACK, 0.2))
	(parent if parent != null else self).add_child(mi)
	mi.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at * MM)
	return mi


func _build_lamps() -> void:
	for key: String in LAMPS:
		var lens := _lens("Lamp%s" % key, Vector3(LAMPS[key], SCOOP_AT[1], SCOOP_Z - SCOOP_R + 0.1), 0.95)
		if key == "Power":
			_power_light_mesh = lens
	prep_power_light(LAMP_GREEN, LAMP_GREEN, led_glow_energy(), led_lit)
	lift_power_glow(Vector3.BACK)
	for i in 2:
		_drive_lamps.append(_lamp(_lens("LampDrive%d" % i, Vector3(DRIVES[i].x, DRIVE_LAMP_Y, FRONT + 0.1), 1.0)))
		_eject_lamps.append(_lamp(_lens("LampEject%d" % i, Vector3(0.0, 0.0, 1.6), 0.85, _eject_caps[i])))


static func _lamp(lens: MeshInstance3D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = PORT_BLACK
	m.roughness = 0.2
	m.emission_enabled = true
	m.emission = LAMP_GREEN
	m.emission_energy_multiplier = 0.0
	lens.set_surface_override_material(0, m)
	return m


func _build_volume() -> void:
	_volume = VRKnob.new()
	_volume.name = "VolumeKnob"
	_volume.follow_roll = true
	_volume.engage_radius = 0.016
	_volume.icon_size = 0.016
	_volume.value = 0.8
	_volume.haptics = true
	_volume.detents = 10
	_volume.position = VOLUME * MM
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(13.0, 13.0, 6.0) * MM
	col.shape = box
	_volume.add_child(col)
	var pivot := Node3D.new()
	pivot.name = "KnobPivot"
	_volume.add_child(pivot)
	var cap := MeshInstance3D.new()
	cap.name = "Volume"
	cap.mesh = _disc(5.6, 9.0)
	cap.material_override = _mat(KNOB, 0.5)
	cap.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -4.4) * MM)
	pivot.add_child(cap)
	var line := MeshInstance3D.new()
	line.name = "Mark"
	line.mesh = _brick(Vector3(0.7, 4.0, 0.3))
	line.material_override = _mat(PALE, 0.5)
	line.position = Vector3(0.0, 3.2, 0.15) * MM
	pivot.add_child(line)
	add_child(_volume)
	_volume.value_changed.connect(func(_v: float) -> void: _apply_volume())


func _apply_volume() -> void:
	if _host != null and is_instance_valid(_host) and _host.has_method("set_audio_volume"):
		_host.call("set_audio_volume", _volume.value)


func sets_own_volume() -> bool:
	return true


func volume_knob() -> VRKnob:
	return _volume


func _build_print() -> void:
	var face := FRONT + 0.25
	var on := func(node_name: String, text: String, x: float, y: float, h: float, ink: Color, z := face) -> void:
		_print(node_name, text, Vector3(x, y, z) * MM, Basis.IDENTITY, h * MM, ink)
	on.call("Badge", "X68000", -43.7, 305.3, 9.0, INK)
	on.call("Workstation", "PERSONAL WORKSTATION", -42.7, 300.4, 2.2, INK)
	on.call("Edition", "EXPERT", -44.0, 297.2, 4.4, RED_INK)
	on.call("Zero", "0", -57.8, 209.0, 3.2, INK)
	on.call("One", "1", -29.6, 209.0, 3.2, INK)
	on.call("EjectWord", "EJECT", -44.2, 50.0, 3.2, INK)
	on.call("HdBusy", "HD BUSY", 26.8, 316.2, 3.0, INK)
	on.call("Timer", "TIMER", 44.0, 316.2, 3.0, INK)
	on.call("PowerWord", "POWER", 61.7, 316.2, 3.0, INK)
	on.call("Maker", "SHARP", 43.2, 49.3, 5.4, INK)
	var low := BASE_FRONT + 0.2
	for row: Array in [["PHONES", -57.2], ["JOY STICK 1", -30.2], ["VOLUME", 21.3], ["KEYBOARD", 39.2], ["MOUSE", 56.9]]:
		on.call(str(row[0]).replace(" ", ""), str(row[0]), float(row[1]), 6.6, 3.0, PALE, low)
	on.call("PowerBarWord", "POWER", -21.7, 25.9, 2.8, PALE, low)
	var rear := Basis(Vector3.UP, PI)
	for row: Array in [["REMOTE", 26.0, 265.5], ["PRINTER", 25.8, 248.0], ["STEREOSCOPIC", 54.0, 158.3], ["TV CONTROL", 55.5, 137.2],
			["SEE THROUGH\nCOLOR", 55.0, 126.2], ["ANALOG\nRGB OUT", 48.8, 60.0], ["IMAGE IN", 26.9, 61.0],
			["AC100V OUT(MAX300W)", -42.6, 220.1], ["POWER", -56.0, 200.2], ["ON", -47.0, 196.0], ["OFF", -46.3, 173.7],
			["EXPANSION\nFDD", -31.0, 148.5], ["HARD DISK", -53.6, 136.0]]:
		_print(str(row[0]).replace("\n", "").replace(" ", "") + "Back", str(row[0]), Vector3(row[1], row[2], BACK_PANEL - 0.2) * MM, rear, 0.003, INK)
	for row: Array in [["RS-232C", 36.0], ["AUDIO IN", -5.8], ["OUT", -23.7], ["JOY STICK 2", -48.0]]:
		_print(str(row[0]).replace(" ", "") + "Back", str(row[0]), Vector3(row[1], 8.0, BASE_PANEL - 0.2) * MM, rear, 0.0028, PALE)
	var up := Basis(Vector3.RIGHT, -PI * 0.5) * Basis(Vector3.BACK, PI * 0.5)
	_print("ResetWord", "RESET", Vector3(16.0, TOP + 0.2, 97.0) * MM, up, 0.0034, INK)
	_print("InterruptWord", "INTERRUPT", Vector3(16.0, TOP + 0.2, 73.0) * MM, up, 0.0034, INK)


func _build_markers() -> void:
	for key: String in MODEL_MARKERS:
		_marker(key, Transform3D(Basis.IDENTITY, (MODEL_MARKERS[key] as Vector3) * MM))
	# A plug goes in along each of these's +Z, its key up.
	_marker("KeyboardAnchor", Transform3D(Basis(Vector3.UP, PI), KEYBOARD * MM))
	# The cord leaves its relief downward, along this one's -Z.
	_marker("PowerCordExit", Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), CORD * MM))
	for i in 2:
		_marker("Drive%dAnchor" % i, Transform3D(DISK_BASIS, disk_seat(i)))


func _marker(node_name: String, xf: Transform3D) -> void:
	var m := Marker3D.new()
	m.name = node_name
	add_child(m)
	m.transform = xf


# --- power ------------------------------------------------------------------------

func on_power_on() -> void:
	super()
	_apply_volume()
	_show_lamps()


func on_power_off() -> void:
	super()
	_show_lamps()


## POWER's lamp is red while the computer is off and has its mains.
func _process(delta: float) -> void:
	super(delta)
	_looked += delta
	if _looked < 0.25:
		return
	_looked = 0.0
	var live := false
	if _host != null and is_instance_valid(_host) and _host.is_inside_tree():
		var input := PowerInput.of(_host)
		live = input != null and input.supplied()
	if live != _standby:
		_standby = live
		_show_lamps()


func _show_lamps() -> void:
	var on: bool = is_instance_valid(_host) and _host.is_powered_on
	set_power_light(on or _standby)
	for m in _power_light_mats:
		m.emission = LAMP_GREEN if on else LAMP_RED
	if _power_light_glow != null:
		_power_light_glow.light_color = LAMP_GREEN if on else LAMP_RED
	for i in 2:
		var lit := 1.4 if on and bool(_disks[i]) else 0.0
		_drive_lamps[i].emission_energy_multiplier = lit
		_eject_lamps[i].emission_energy_multiplier = lit


## POWER is the bar in front, pressed and let go; the rocker behind is the mains'.
func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	super(power_btn, reset_btn, eject_btn)
	build_main_power_rocker(_mains_cap, Vector3.FORWARD, Vector3.UP, ROCKER_DEG)
	_wire(power_btn, _power_bar, Vector3.FORWARD, POWER_BAR_PRESS, Vector3(19.8, 20.4, 10.0))
	_wire(reset_btn, _reset_cap, Vector3.DOWN, 1.5, Vector3(9.0, 4.0, 9.0))
	_wire(eject_btn, _eject_caps[0], Vector3.FORWARD, 1.2, Vector3(8.0, 9.0, 4.0))


## A button of the game's on one of the caps: its box is the cap's.
func _wire(button: VRButton, cap: MeshInstance3D, way: Vector3, travel: float, size: Vector3) -> void:
	if button == null:
		return
	var col := button.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col == null:
		col = CollisionShape3D.new()
		col.name = "CollisionShape3D"
		button.add_child(col)
	var box := BoxShape3D.new()
	box.size = size * MM
	col.shape = box
	# Out of the case's own box, which a pointer would meet first.
	col.transform = Transform3D(Basis.IDENTITY, -way * 1.0 * MM)
	button.set_active(true)
	button.trigger_radius = 0.009
	button.depress_depth = travel * MM
	button.set_latched_pressed(false)
	button.position = cap.position
	button.set_button_mesh(cap)
	button.depress_axis = way


# --- the drives -------------------------------------------------------------------

func accepted_media_kinds() -> Array:
	return [MediaForm.KIND_FLOPPY_525]


func has_eject_button() -> bool:
	return true


func has_cartridge_eject() -> bool:
	return true


## A seated disk's middle in drive `i`, in this model's frame.
func disk_seat(i: int) -> Vector3:
	return Vector3(DRIVES[i].x, DRIVES[i].y, FRONT - DISK_IN - MediaDimensions.FLOPPY_525_SIZE.y * 500.0) * MM


func configure_cartridge_slot(slot: Node3D) -> void:
	slot.transform = Transform3D(DISK_BASIS, cartridge_middle())
	var visual := slot.get_node_or_null("SlotVisual") as MeshInstance3D
	if visual != null:
		visual.hide()
	var host := slot.get_parent() as RetroSystem
	if host != null and _second == null:
		_second = SecondDrive.build(host, slot as XRToolsSnapZone, Transform3D(DISK_BASIS, disk_seat(1)))
		add_child(_second)
		_build_second_eject()


func cartridge_middle() -> Vector3:
	return disk_seat(0)


## Into the front: -Z.
func get_cartridge_insert_direction() -> Vector3:
	return -global_transform.basis.z.normalized()


## Drive 0's EJECT.
func eject_cartridge(slot: XRToolsSnapZone) -> RigidBody3D:
	return _push_out(CartridgeEjector.of(self), slot, 0)


func _push_out(ejector: CartridgeEjector, slot: XRToolsSnapZone, drive: int) -> RigidBody3D:
	ejector.direction = Vector3.BACK
	ejector.lift = EJECT_POP
	ejector.clear = 0.14
	var disk := ejector.eject(slot)
	print("[%s] EJECT %d: %s" % [log_tag, drive, str(disk.name) + " pushed out" if disk != null else "no disk in it"])
	return disk


func _build_second_eject() -> void:
	_eject_button = VRButton.new()
	_eject_button.name = "EjectButton1"
	var mark := MeshInstance3D.new()
	mark.name = "ButtonMesh"
	mark.mesh = _brick(Vector3.ONE)
	mark.visible = false
	_eject_button.add_child(mark)
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	_eject_button.add_child(col)
	add_child(_eject_button)
	_wire(_eject_button, _eject_caps[1], Vector3.FORWARD, 1.2, Vector3(8.0, 9.0, 4.0))
	# An ejector of its own: each holds one disk.
	var ejector := CartridgeEjector.new()
	ejector.name = "CartridgeEjector1"
	add_child(ejector)
	_eject_button.button_pressed.connect(func() -> void: _push_out(ejector, _second.zone, 1))


## Drive 1, or null before the machine is in a room.
func second_drive() -> SecondDrive:
	return _second


## Drive 1's EJECT, for tests.
func second_eject_button() -> VRButton:
	return _eject_button


func on_media_inserted(_cartridge: Node) -> void:
	_disks[0] = true
	_show_lamps()


func on_media_cleared() -> void:
	_disks[0] = false
	_show_lamps()


## Drive 1 took a disk or let one go (SecondDrive).
func on_second_media(inside: bool) -> void:
	_disks[1] = inside
	_show_lamps()


# --- the keyboard -------------------------------------------------------------------

const RETROK_LSHIFT := 304
const RETROK_RSHIFT := 303
const RETROK_COMPOSE := 314
## COMPOSE is let go this long after the key it was held for: px68k polls its keys once a frame, and
## one that sees both go up together leaves the X68000's key down.
const COMPOSE_TAIL := 0.05
## The keyboard's keys with no key of px68k's own (X68000KeyboardBody.OWN plus the scan code) and what
## it reads for them: COMPOSE and a function key, SHIFT and 0, the comma. COPY has nothing.
const OWN_KEYS := {
	0x5855: [RETROK_COMPOSE, 282], 0x5856: [RETROK_COMPOSE, 283], 0x5857: [RETROK_COMPOSE, 284],
	0x5858: [RETROK_COMPOSE, 285], 0x5859: [RETROK_COMPOSE, 286], 0x585a: [RETROK_COMPOSE, 287],
	0x585b: [RETROK_COMPOSE, 288], 0x585c: [RETROK_COMPOSE, 289], 0x585f: [RETROK_COMPOSE, 290],
	0x5860: [RETROK_COMPOSE, 291], 0x5834: [RETROK_LSHIFT, 48], 0x5850: [44],
}
## The own keys held, and the SHIFTs held by hand.
var _own_down: Dictionary = {}
var _shifts: Dictionary = {}


## An own key is typed from here, inside the hook, so that the caps of the keys it borrows stay up.
func on_core_key(code: int, down: bool) -> void:
	super(code, down)
	if code == RETROK_LSHIFT or code == RETROK_RSHIFT:
		if down:
			_shifts[code] = true
		else:
			_shifts.erase(code)
	if not OWN_KEYS.has(code) or _host == null or _own_down.has(code) == down:
		return
	var keys: Array = OWN_KEYS[code]
	var hold := int(keys[0]) if keys.size() > 1 else 0
	if down:
		_own_down[code] = true
		if hold != 0 and not _shifts.has(hold):
			_host._core_key(hold, true)
		_host._core_key(int(keys[-1]), true)
		return
	_own_down.erase(code)
	_host._core_key(int(keys[-1]), false)
	if hold == RETROK_COMPOSE:
		get_tree().create_timer(COMPOSE_TAIL).timeout.connect(_let_compose_go)
	elif hold != 0 and _shifts.is_empty():
		_host._core_key(hold, false)


func _let_compose_go() -> void:
	for code: int in _own_down:
		if int((OWN_KEYS[code] as Array)[0]) == RETROK_COMPOSE:
			return
	if _host != null and is_instance_valid(_host):
		_host._core_key(RETROK_COMPOSE, false)


## None of the own codes means anything to the core.
func core_key_code(retrok: int, _down: bool) -> int:
	return -1 if retrok >= X68000KeyboardBody.OWN and retrok < X68000KeyboardBody.OWN + 0x80 else retrok


# --- the ports ----------------------------------------------------------------------

## JOYSTICK 1 in front, 2 behind, their wide sides up.
## JOY STICK 1 in front and 2 behind, whatever SystemInfo counts.
func port_count_is_fixed() -> bool:
	return true


func configure_controller_ports(port_zones: Array) -> void:
	for i in mini(port_zones.size(), 2):
		var zone := port_zones[i] as Node3D
		if zone != null:
			zone.transform = Transform3D((Basis.IDENTITY if i == 0 else Basis(Vector3.UP, PI)) * Basis(Vector3.BACK, PI), port_anchors[i])
	hide_port_placeholders(port_zones)


## The mouse has a socket of its own: libretro port 0 stays JOYSTICK 1's.
func mouse_claims_port() -> bool:
	return false


func configure_accessory_port(zone: Node3D) -> void:
	zone.transform = Transform3D(Basis(Vector3.BACK, PI), MOUSE * MM)
	hide_port_placeholders([zone])


func configure_lead_socket(connector: String, socket: Node3D, index := 0, count := 1) -> void:
	if connector != "x68000_keyboard_plug":
		super(connector, socket, index, count)
		return
	place_lead_socket_at(socket, get_node("KeyboardAnchor") as Node3D)


## ANALOG RGB OUT carries the picture alone.
func av_port_channels() -> Array:
	return [RcaPort.Channel.VIDEO]


## The socket stands on end, a plug's wide side toward -X.
func configure_av_ports(ports: Array) -> void:
	for port: Node3D in ports:
		port.transform = Transform3D(Basis(Vector3.DOWN, Vector3.LEFT, Vector3.FORWARD), RGB * MM)


func headphone_jack() -> Dictionary:
	return {"position": Vector3(PHONES.x, PHONES.y, BASE_FRONT) * MM, "normal": Vector3.BACK, "drawn": true}


func phones_with_av_ports() -> bool:
	return true


## The machine's own loudspeaker plays both channels, whatever the picture's lead reaches.
func audio_gate() -> Dictionary:
	return {"gated": true, "left": true, "right": true}


func audio_speaker_positions() -> PackedVector3Array:
	return PackedVector3Array([SPEAKER * MM, SPEAKER * MM])


# --- placement ----------------------------------------------------------------------

func body_boxes() -> Array[AABB]:
	return [AABB(Vector3(-BASE_X, 0.0, BASE_BACK), Vector3(BASE_X * 2.0, TOWER_LO, BASE_FRONT - 0.4 - BASE_BACK)),
		AABB(Vector3(-77.5, TOWER_LO, BACK), Vector3(155.0, TOP - TOWER_LO, FRONT - BACK))]


func configure_collision(host: Node3D) -> void:
	var boxes := body_boxes()
	for path in ["CollisionShape3D", "PointerArea/CollisionShape3D"]:
		var col := host.get_node_or_null(path) as CollisionShape3D
		if col == null or not (col.shape is BoxShape3D):
			continue
		col.shape = col.shape.duplicate()
		(col.shape as BoxShape3D).size = boxes[0].size * MM
		col.position = boxes[0].get_center() * MM
		var body := col.get_parent()
		if body == null or body.has_node("TowersShape3D"):
			continue
		var more := CollisionShape3D.new()
		more.name = "TowersShape3D"
		var shape := BoxShape3D.new()
		shape.size = boxes[1].size * MM
		more.shape = shape
		body.add_child(more)
		more.position = boxes[1].get_center() * MM
