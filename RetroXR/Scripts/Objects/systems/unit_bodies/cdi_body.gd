## CdiBody -- the CD-i family's cases in primitives: ten players, their controllers and the
## Digital Video Cartridge.
##
## Built the way UnitBody builds a unit, in the frame of the matching RetroXR-models item
## (millimeters, Y up from the table, +Z the front). The moving parts and the empties at the
## sockets are CdiParts', under the GLBs' own names, so the scripts that run a primitive
## (RetroSystemModelCdiPlayer, RetroSystemModelCdiPortable, CdiPad, CdiMouse) run a mod's model
## too. The root is "Primitive", never "Shell": that name says a mod's model is on.
class_name CdiBody
extends UnitBody

const DVC := "cdi_dvc"
## A kind that is another one's case with a few parts changed: [the case, the parts it lacks].
const SAME_CASE := {
	"cdi550": ["cdi450", ["ConnectorGuard"]],
	"cdi490": ["cdi470", ["DvcCover"]],
}

const BLACK := Color8(28, 28, 30)
const HOLE := [CAVITY, Color8(8, 8, 9)]
const DARK := [SOLID, Color8(22, 22, 22)]
const STEEL := [METAL, Color8(178, 178, 172)]
const ZINC := [METAL, Color8(167, 169, 171)]
## The cartridge bay's plate on the 210 and the 220.
const MAGENTA := Color8(190, 62, 100)

## The phono jacks this draws (the rest are the game's own sockets), and their insulators.
const PHONOS := {"RemoteIn": Color8(214, 100, 24), "DigitalOut": Color8(24, 24, 24), "EmulatorDoIn": Color8(24, 24, 24),
	"EmulatorNc": Color8(24, 24, 24), "EmulatorRsOut": Color8(24, 24, 24), "EmulatorSwitch": Color8(24, 24, 24)}
const PHONO_PROUD := 8.0

## The hi-fi players' cases. "front": [y0, y1, z, color], the front's bands from the floor up;
## "back": the rear panel's z; "tray": the tray's opening [x0, x1, y0, y1]; "niches": wells in the
## front [x0, x1, y0, y1, how deep]; "bay": the cartridge bay's mouth [x0, x1, y0, y1].
const HIFI := {
	"cdi910": {"x": 210.0, "top": 93.0, "back": -196.4, "cover": Color8(98, 98, 100), "rear": Color8(29, 29, 31),
		"front": [[4.0, 30.0, 194.9, Color8(28, 28, 30)], [30.0, 93.0, 201.4, Color8(72, 73, 74)]],
		"tray": [-195.0, -28.8, 46.6, 84.4], "inlet": "c18"},
	"cdi210": {"x": 210.0, "top": 90.0, "back": -141.9, "cover": Color8(48, 49, 51), "rear": Color8(27, 27, 28),
		"front": [[4.0, 90.0, 145.9, Color8(51, 51, 52)]], "niches": [[178.0, 200.0, 11.0, 33.0, 2.6]],
		"tray": [-179.2, -48.4, 49.2, 88.8], "bay": [-46.0, 104.0, 25.0, 79.0], "inlet": "c8p"},
	"cdi220": {"x": 210.0, "top": 90.0, "back": -141.9, "cover": Color8(92, 92, 93), "rear": Color8(27, 27, 28),
		"front": [[4.0, 90.0, 142.0, Color8(104, 105, 106)]], "niches": [[21.0, 164.0, 15.0, 39.5, 16.2]],
		"tray": [-186.0, -50.0, 43.0, 69.0], "bay": [-46.0, 104.0, 25.0, 79.0], "inlet": "c8p"},
	"cdi220mk1": {"x": 210.0, "top": 90.0, "back": -196.4, "cover": Color8(90, 89, 89), "rear": Color8(42, 42, 42),
		"front": [[4.0, 90.0, 198.1, Color8(101, 99, 97)]], "niches": [[21.0, 164.0, 15.0, 39.5, 16.2]],
		"tray": [-186.0, -50.0, 43.0, 69.0], "inlet": "c18", "roll": -90.0},
	"cdi470": {"x": 130.0, "top": 85.0, "back": -143.3, "cover": Color8(68, 70, 72), "rear": Color8(167, 169, 171),
		"front": [[4.0, 32.0, 138.7, Color8(68, 70, 72)], [32.0, 85.0, 143.5, Color8(68, 70, 72)]],
		"tray": [-128.0, 2.6, 50.2, 72.8], "bay": [1.5, 123.5, 31.8, 75.8], "inlet": "c8"},
	"cdi605": {"x": 210.0, "top": 99.0, "back": -188.7, "cover": Color8(203, 199, 185), "rear": Color8(203, 199, 185),
		"front": [[4.0, 33.0, 183.0, Color8(213, 207, 189)], [33.0, 99.0, 187.0, Color8(213, 207, 189)]],
		"niches": [[9.0, 102.0, 69.5, 84.0, 45.0]],
		"tray": [-192.4, -33.6, 55.6, 86.2], "inlet": "c14", "roll": -90.0},
	"cdi660": {"x": 217.5, "top": 104.9, "back": -138.2, "cover": Color8(40, 40, 42), "rear": Color8(173, 175, 176),
		"front": [[4.0, 14.0, 138.0, Color8(29, 29, 31)], [14.0, 47.0, 130.4, Color8(85, 89, 95)], [47.0, 104.9, 142.0, Color8(85, 89, 95)]],
		"tray": [-182.2, -58.8, 66.0, 91.8], "inlet": "c14"},
}

## The inlets' cutouts, from ConnectorShapes; the game's own inlet stands in the hole.
const INLET_DEEP := 24.0


## A new body of `kind`, its meshes built once and shared. Null for a kind not built here.
static func raise(kind: String) -> Node3D:
	if not has_body(kind):
		return null
	if not _specs.has(kind):
		var b := CdiBody.new(kind)
		b._build()
		_specs[kind] = {"offset": b.offset_mm, "nodes": b._nodes}
	var root := instantiate(kind)
	root.name = "Primitive"
	return root


static func has_body(kind: String) -> bool:
	return kind == DVC or CdiParts.KINDS.has(case_of(kind))


## The case `kind` wears: its own, or the one it shares.
static func case_of(kind: String) -> String:
	return str((SAME_CASE[kind] as Array)[0]) if SAME_CASE.has(kind) else kind


## Where a named socket or empty of `kind` is, in mm; Vector3.INF for one it has not got.
static func mark(kind: String, mark_name: String) -> Vector3:
	var row: Dictionary = CdiParts.KINDS.get(case_of(kind), {})
	var marks: Dictionary = row.get("marks", {})
	return marks[mark_name] if marks.has(mark_name) else Vector3.INF


var _kind := ""


func _init(kind := "") -> void:
	_kind = kind


func _build() -> void:
	if _kind == DVC:
		_cartridge()
		offset_mm = Vector3(0.0, -12.9, 0.0)
		return
	var case_kind := case_of(_kind)
	if HIFI.has(case_kind):
		_hifi(HIFI[case_kind])
	else:
		match case_kind:
			"cdi450": _compact()
			"cdi350": _portable_350()
			"discman": _discman()
			"touchpad": _touchpad()
			"paddle": _paddle()
			"gamepad": _gamepad()
			"commander": _commander()
			"thumbstick": _thumbstick()
			"mouse": _mouse(38.1, -98.0, 38.1, 32.5, 26.0, Color8(87, 89, 92))
			"sony_mouse": _mouse(31.0, -52.5, 50.0, 36.9, 24.0, Color8(94, 95, 98))
			"trackball": _trackball()
			"roller": _roller()
	node("Console_Body", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	_parts_and_marks(case_kind)


# ── the parts that move, and the empties ───────────────────────────────────────────


func _parts_and_marks(case_kind: String) -> void:
	var row: Dictionary = CdiParts.KINDS[case_kind]
	var lacks: Array = (SAME_CASE[_kind] as Array)[1] if SAME_CASE.has(_kind) else []
	var hung: Dictionary = row.get("pivots", {})
	var pivots := {}
	for part: Array in row["parts"]:
		if not str(part[1]).is_empty():
			pivots[str(part[1])] = part[2]
	# A pivot goes in before what hangs from it.
	for pivot: String in pivots:
		if not hung.has(pivot):
			node(pivot, "", pivots[pivot])
	for pivot: String in hung:
		if pivots.has(pivot):
			node(pivot, str(hung[pivot]), pivots[pivot])
	for part: Array in row["parts"]:
		if lacks.has(str(part[0])) or str(part[6]) == "w":
			continue
		_part(part)
	for mark_name: String in (row["marks"] as Dictionary):
		# The game's own inlet is drawn in the hole (power_inlet_transform), so the name the
		# game looks for on a model with an inlet of its own is left off.
		node("MainsInlet" if mark_name == "ACInPort" else mark_name, "", (row["marks"] as Dictionary)[mark_name])
	var riders: Dictionary = row.get("riders", {})
	for rider: String in riders:
		node(rider, str((riders[rider] as Array)[0]), (riders[rider] as Array)[1])


func _part(part: Array) -> void:
	var part_name := str(part[0])
	var at: Vector3 = part[2]
	var lo: Vector3 = at + (part[3] as Vector3)
	var hi: Vector3 = at + (part[4] as Vector3)
	var mid := (lo + hi) * 0.5
	var half := (hi - lo) * 0.5
	var paint := [SOLID, _part_color(part_name, part[5])]
	_at = at
	# The Roller Controller's buttons are discs.
	match "y" if _kind == "roller" and part_name.begins_with("Button") else str(part[6]):
		"x":
			tube(paint, Vector3(lo.x, mid.y, mid.z), Vector3.RIGHT, maxf(half.y, half.z), half.x * 2.0, 16)
			tube(paint, Vector3(hi.x, mid.y, mid.z), Vector3.LEFT, maxf(half.y, half.z), half.x * 2.0, 16)
		"y":
			tube(paint, Vector3(mid.x, lo.y, mid.z), Vector3.UP, maxf(half.x, half.z), half.y * 2.0, 20)
			if part_name in ["Turntable", "VolumeWheel", "BrightnessWheel"]:
				tube(paint, Vector3(mid.x, hi.y, mid.z), Vector3.DOWN, half.x, half.y * 2.0, 20)
		"z":
			tube(paint, Vector3(mid.x, mid.y, lo.z), Vector3.BACK, maxf(half.x, half.y), half.z * 2.0, 16)
			if part_name == "VolumeKnob":
				# A line across the knob, so its turning shows.
				face([SOLID, Color8(200, 200, 196)], mid.x - 0.4, mid.x + 0.4, mid.y, mid.y + half.y * 0.9, hi.z + 0.05)
		"s":
			_ball(paint, mid, half.y)
		"l":
			_lid(part_name, paint, lo, hi)
		"t":
			_tray(paint, lo, hi)
		"d":
			_picture(paint, lo, hi)
		"+":
			var arm := half.x * 0.36
			box(paint, Vector3(lo.x, lo.y, mid.z - arm), Vector3(hi.x, hi.y, mid.z + arm))
			box(paint, Vector3(mid.x - arm, lo.y, lo.z), Vector3(mid.x + arm, hi.y, mid.z - arm), ["+z"])
			box(paint, Vector3(mid.x - arm, lo.y, mid.z + arm), Vector3(mid.x + arm, hi.y, hi.z), ["-z"])
		_:
			_plain(part_name, paint, lo, hi)
	node(part_name, str(part[1]), at, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO


## The colors a GLB's figure for a part does not say (its first surface is another one's).
func _part_color(part_name: String, given: Color) -> Color:
	match part_name:
		"DiscTray":
			if _kind in ["cdi470", "cdi490"]:
				return Color8(68, 70, 72)
		"Cover":
			return Color8(89, 89, 89)
		"DvcCover":
			return MAGENTA if _kind in ["cdi210", "cdi220"] else ZINC[1]
		"PowerLight":
			return Color8(60, 120, 105)
	return given


func _plain(part_name: String, paint: Array, lo: Vector3, hi: Vector3) -> void:
	match part_name:
		"DiscFlap":
			box(paint, Vector3(lo.x, lo.y, hi.z - 3.2), hi)
			return
		"PortDoor":
			box(paint, Vector3(lo.x, lo.y, hi.z - 3.0), hi)
			return
		"Display_Housing":
			if _kind == "cdi350":
				box(paint, Vector3(lo.x, 24.4, lo.z), Vector3(hi.x, 54.6, -9.8))
				tube(paint, Vector3(-60.0, 44.3, 0.4), Vector3.RIGHT, 7.0, 120.0, 14)
				tube(paint, Vector3(60.0, 44.3, 0.4), Vector3.LEFT, 7.0, 120.0, 14)
			else:
				box(paint, Vector3(lo.x, 42.2, -76.0), Vector3(hi.x, 60.5, hi.z))
				tube(paint, Vector3(-58.0, 49.5, -84.3), Vector3.RIGHT, 8.4, 116.0, 14)
				tube(paint, Vector3(58.0, 49.5, -84.3), Vector3.LEFT, 8.4, 116.0, 14)
			return
		"Cover", "BatteryDoor":
			box(paint, Vector3(lo.x, hi.y - 1.6 if part_name == "Cover" else lo.y, lo.z), Vector3(hi.x, hi.y if part_name == "Cover" else lo.y + 1.6, hi.z))
			return
	box(paint, lo, hi)


## A tray: its front, the well's floor behind it and the well's rim.
func _tray(paint: Array, lo: Vector3, hi: Vector3) -> void:
	box(paint, Vector3(lo.x, lo.y, hi.z - 4.0), hi)
	var deck := lo.y + 7.0
	var z1 := hi.z - 4.0
	var well := [SOLID, Color8(20, 20, 21)]
	box(well, Vector3(lo.x + 2.0, lo.y + 2.0, lo.z), Vector3(hi.x - 2.0, deck, z1), ["+z"])
	for side: float in [lo.x + 2.0, hi.x - 5.0]:
		box(well, Vector3(side, deck, lo.z), Vector3(side + 3.0, deck + 2.2, z1), ["-y", "+z"])


## A lid as a shell: its top and the skirt round it.
func _lid(part_name: String, paint: Array, lo: Vector3, hi: Vector3) -> void:
	var t := 2.4
	if part_name == "DiscLid" and _kind == "cdi350":
		# The deck falls away toward the front, under the disc keys.
		box(paint, Vector3(lo.x, 45.6, lo.z), Vector3(hi.x, 47.9, 100.0))
		box(paint, Vector3(lo.x, 43.4, 100.0), Vector3(hi.x, 45.8, hi.z))
		_skirt(paint, Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, 45.6, hi.z), t)
		return
	if part_name == "DiscLid":
		box(paint, Vector3(lo.x, hi.y - 2.0, lo.z), hi)
		_skirt(paint, lo, Vector3(hi.x, hi.y - 2.0, hi.z), t)
		return
	box(paint, Vector3(lo.x, hi.y - t, lo.z), hi)
	_skirt(paint, lo, Vector3(hi.x, hi.y - t, hi.z), t)


func _skirt(paint: Array, lo: Vector3, hi: Vector3, t: float) -> void:
	box(paint, lo, Vector3(lo.x + t, hi.y, hi.z), ["+y"])
	box(paint, Vector3(hi.x - t, lo.y, lo.z), hi, ["+y"])
	box(paint, Vector3(lo.x + t, lo.y, lo.z), Vector3(hi.x - t, hi.y, lo.z + t), ["+y", "-x", "+x"])
	box(paint, Vector3(lo.x + t, lo.y, hi.z - t), Vector3(hi.x - t, hi.y, hi.z), ["+y", "-x", "+x"])


func _ball(paint: Array, at: Vector3, r: float) -> void:
	var rings := 10
	var segs := 20
	var p := func(i: int, j: int) -> Vector3:
		var th := PI * float(i) / rings
		var ph := TAU * float(j) / segs
		return Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
	var spot := [paint[0], (paint[1] as Color).darkened(0.35)]
	for i in rings:
		for j in segs:
			var a: Vector3 = p.call(i, j)
			var b: Vector3 = p.call(i + 1, j)
			var c: Vector3 = p.call(i + 1, j + 1)
			var d: Vector3 = p.call(i, j + 1)
			# Two darker bands, so a turning ball is seen to turn.
			var with: Array = spot if j % 10 == 0 else paint
			var out := (a + b + c + d).normalized()
			if i > 0:
				tri(with, at + a * r, at + b * r, at + d * r, a, b, d, out)
			if i < rings - 1:
				tri(with, at + b * r, at + c * r, at + d * r, b, c, d, out)


## The picture: one flat rectangle, its UVs a picture's (the core's frame goes on it).
func _picture(_paint: Array, lo: Vector3, hi: Vector3) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var up := _kind == "cdi350"
	var n := Vector3.UP if up else Vector3.DOWN
	var y := 54.9 if up else 41.9
	# Seen with its top edge at the hinge's far end: away from the hinge on the 350, which folds
	# flat behind its deck, and away from it again on the Discman, which folds down over the disc.
	var top_z := lo.z if up else hi.z
	var foot_z := hi.z if up else lo.z
	var left := lo.x
	var right := hi.x
	var pts := [Vector3(left, y, top_z), Vector3(right, y, top_z), Vector3(right, y, foot_z), Vector3(left, y, foot_z)]
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	var order := [0, 1, 2, 0, 2, 3] if ((pts[1] - pts[0]) as Vector3).cross(pts[2] - pts[0]).dot(n) < 0.0 else [0, 2, 1, 0, 3, 2]
	for i: int in order:
		st.set_normal(n)
		st.set_uv(uvs[i])
		st.add_vertex(_p(pts[i]))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color8(20, 20, 21)
	glass.roughness = 0.2
	_parts["picture"] = [st, glass]


# ── panels with holes ──────────────────────────────────────────────────────────────


## A flat panel facing `n` (one of the six axes) at `at` along it, u0..u1 by v0..v1 in the other
## two axes (x, y for a front or back; x, z for a top; z, y for a side), less `holes`
## [u0, u1, v0, v1, how deep, the floor's paint]: each a well with its own walls and floor.
func panel(paint: Array, n: Vector3, at: float, u0: float, u1: float, v0: float, v1: float, holes: Array) -> void:
	var us: Array[float] = [u0, u1]
	var vs: Array[float] = [v0, v1]
	for h: Array in holes:
		us.append_array([float(h[0]), float(h[1])])
		vs.append_array([float(h[2]), float(h[3])])
	us.sort()
	vs.sort()
	for j in vs.size() - 1:
		if vs[j + 1] - vs[j] < 0.01:
			continue
		var run := NAN
		for i in us.size() - 1:
			if us[i + 1] - us[i] < 0.01:
				continue
			var c := Vector2(us[i] + us[i + 1], vs[j] + vs[j + 1]) * 0.5
			var open := false
			for h: Array in holes:
				open = open or (c.x > float(h[0]) and c.x < float(h[1]) and c.y > float(h[2]) and c.y < float(h[3]))
			if open and not is_nan(run):
				_flat(paint, n, at, run, us[i], vs[j], vs[j + 1])
				run = NAN
			elif not open and is_nan(run):
				run = us[i]
		if not is_nan(run):
			_flat(paint, n, at, run, us[us.size() - 1], vs[j], vs[j + 1])
	for h: Array in holes:
		_well(n, at, h)


## A corner of a panel: u and v in the panel's own two axes, `d` along its normal.
static func _spot(n: Vector3, u: float, v: float, d: float) -> Vector3:
	if absf(n.z) > 0.5:
		return Vector3(u, v, d)
	return Vector3(u, d, v) if absf(n.y) > 0.5 else Vector3(d, v, u)


func _flat(paint: Array, n: Vector3, at: float, u0: float, u1: float, v0: float, v1: float) -> void:
	quad(paint, _spot(n, u0, v0, at), _spot(n, u1, v0, at), _spot(n, u1, v1, at), _spot(n, u0, v1, at), n)


func _well(n: Vector3, at: float, h: Array) -> void:
	var paint: Array = h[5] if h.size() > 5 else HOLE
	var floor_at := at - float(h[4]) * (n.x + n.y + n.z)
	var u := [float(h[0]), float(h[1])]
	var v := [float(h[2]), float(h[3])]
	_flat(paint, n, floor_at, u[0], u[1], v[0], v[1])
	for i in 2:
		var way := 1.0 if i == 0 else -1.0
		quad(paint, _spot(n, u[i], v[0], at), _spot(n, u[i], v[1], at), _spot(n, u[i], v[1], floor_at), _spot(n, u[i], v[0], floor_at),
			_spot(n, 1.0, 0.0, 0.0) * way)
		quad(paint, _spot(n, u[0], v[i], at), _spot(n, u[1], v[i], at), _spot(n, u[1], v[i], floor_at), _spot(n, u[0], v[i], floor_at),
			_spot(n, 0.0, 1.0, 0.0) * way)


# ── sockets ────────────────────────────────────────────────────────────────────────


func _sink(mouth: Vector3, out: Vector3, insulator := Color8(22, 22, 22)) -> ConnectorShapes.Sink:
	var paint := {"metal": STEEL, "core": DARK, "cavity": HOLE, "insulator": [SOLID, insulator]}
	var tools := {}
	var colors := {}
	for role: String in paint:
		tools[role] = _st(paint[role])
		colors[role] = (paint[role] as Array)[1]
	return ConnectorShapes.Sink.new(tools, _xf * Transform3D(facing(out), (mouth - _at) * MM), colors)


## +Z along `out`, +Y up.
static func facing(out: Vector3) -> Basis:
	var x := Vector3.UP.cross(out).normalized()
	return Basis(x, out.cross(x), out)


## A mini-DIN socket: its ring, the insert a little inside it and the holes (`pins` of them).
func mini_din(mouth: Vector3, out: Vector3, pins: int, proud := 1.0) -> void:
	var s := _sink(mouth, out)
	var ring := ConnectorShapes.circle(5.2, 16)
	var bore := ConnectorShapes.circle(4.6, 16)
	ConnectorShapes.walls(s, "metal", ring, -proud - 0.4, 0.0)
	ConnectorShapes.band(s, "metal", ring, bore, 0.0)
	ConnectorShapes.walls(s, "metal", bore, -0.6, 0.0, true)
	ConnectorShapes.face(s, "core", bore, -0.6)
	var spots: Array[Vector2] = []
	if pins == 4:
		spots = [Vector2(-1.7, -1.6), Vector2(1.7, -1.6), Vector2(-2.6, 1.1), Vector2(2.6, 1.1)]
	else:
		spots = [Vector2(-1.3, -2.8), Vector2(1.3, -2.8), Vector2(-2.9, -0.4), Vector2(0.0, -0.4), Vector2(2.9, -0.4),
			Vector2(-2.5, 2.2), Vector2(0.0, 2.6), Vector2(2.5, 2.2)]
	for c: Vector2 in spots:
		ConnectorShapes.dot(s, "cavity", c, 0.55, -0.55)
	ConnectorShapes.box(s, "cavity", Vector3(-1.0, 3.3 if pins == 4 else -4.4, -0.59), Vector3(1.0, 4.4 if pins == 4 else -3.6, -0.55), ["-z"])


func phono(tip: Vector3, out: Vector3, color: Color, proud := PHONO_PROUD) -> void:
	ConnectorShapes.rca_jack(_sink(tip, out, color), proud)


## An aerial socket on the back, its tip at `tip`: a threaded F stub, or the plain tube and pin of
## the round European one.
func aerial(tip: Vector3, face_z: float, f_type: bool) -> void:
	var length := face_z - tip.z
	var r := 4.75 if f_type else 4.6
	tube(STEEL, Vector3(tip.x, tip.y, face_z), Vector3.FORWARD, r, length, 14)
	_disc_back(HOLE, tip - Vector3(0.0, 0.0, 0.05), r - 1.0)
	tube(STEEL, tip + Vector3(0.0, 0.0, 0.5), Vector3.FORWARD, 0.6 if f_type else 1.2, 0.7, 8)


func _disc_back(paint: Array, at: Vector3, r: float) -> void:
	for i in 14:
		var a := TAU * float(i) / 14.0
		var b := TAU * float(i + 1) / 14.0
		var n := Vector3.FORWARD
		tri(paint, at, at + Vector3(cos(a), sin(a), 0.0) * r, at + Vector3(cos(b), sin(b), 0.0) * r, n, n, n, n)


## The sockets the case itself carries: every one the game does not draw for it.
func _sockets(case_kind: String, back: float) -> void:
	var marks: Dictionary = (CdiParts.KINDS[case_kind] as Dictionary)["marks"]
	for mark_name: String in marks:
		var at: Vector3 = marks[mark_name]
		if mark_name.begins_with("ControllerPort"):
			mini_din(at, Vector3.BACK if at.z > 0.0 else Vector3.FORWARD, 8)
		elif mark_name in ["SerialPort", "SerialPort3", "SerialPort4", "YCOut"]:
			if mark_name in ["SerialPort3", "SerialPort4"]:
				ConnectorShapes.dsub_socket(_sink(at, Vector3.FORWARD), "E", true, back - at.z, false)
			elif mark_name == "SerialPort":
				mini_din(at, Vector3.FORWARD, 8, back - at.z)
		elif mark_name == "RGBOut":
			ConnectorShapes.dsub_socket(_sink(at, Vector3.FORWARD), "E", false, back - at.z, false)
		elif mark_name in ["PrinterPort", "ScsiPort"]:
			var w := 27.0 if mark_name == "PrinterPort" else 33.0
			box(STEEL, at + Vector3(-w, -5.0, 0.0), Vector3(at.x + w, at.y + 5.0, back), ["+z"])
			face(HOLE, at.x - w + 2.0, at.x + w - 2.0, at.y - 3.0, at.y + 3.0, at.z - 0.05, Vector3.FORWARD)
		elif mark_name == "EthernetPort":
			tube(STEEL, Vector3(at.x, at.y, back), Vector3.FORWARD, 5.5, back - at.z, 14)
			_disc_back(HOLE, at - Vector3(0.0, 0.0, 0.05), 4.2)
		elif PHONOS.has(mark_name):
			phono(at, Vector3.FORWARD, PHONOS[mark_name])
		elif mark_name in ["RFOut", "AntennaIn"]:
			aerial(at, back, case_kind != "cdi210")
		elif mark_name == "DCOut":
			box(DARK, at + Vector3(-5.0, -5.0, 0.0), Vector3(at.x + 5.0, at.y + 5.0, back + 0.1), ["+z"])
			_disc_back(HOLE, at - Vector3(0.0, 0.0, 0.05), 3.0)


# ── the hi-fi players ──────────────────────────────────────────────────────────────


func _hifi(row: Dictionary) -> void:
	var case_kind := case_of(_kind)
	var hx: float = row["x"]
	var y1: float = row["top"]
	var back: float = row["back"]
	var cover := [SOLID, row["cover"]]
	var bands: Array = row["front"]
	var deepest := 1e6
	for band: Array in bands:
		deepest = minf(deepest, float(band[2]))
	# The sides, the top and the floor run to the shallowest band; each band makes up the rest.
	box(cover, Vector3(-hx, 4.0, back), Vector3(hx, y1, deepest), ["+z", "-z"])
	for i in bands.size():
		var band: Array = bands[i]
		var b0 := float(band[0])
		var b1 := float(band[1])
		var z := float(band[2])
		var paint := [SOLID, band[3]]
		var holes: Array = []
		var tray: Array = row["tray"]
		if float(tray[2]) >= b0 and float(tray[3]) <= b1:
			holes.append([tray[0], tray[1], tray[2], tray[3], minf(160.0, z - back - 20.0)])
		for niche: Array in row.get("niches", []):
			if float(niche[2]) >= b0 and float(niche[3]) <= b1:
				holes.append(niche)
		panel(paint, Vector3.BACK, z, -hx, hx, b0, b1, holes)
		if z > deepest:
			box(paint, Vector3(-hx, b0, deepest), Vector3(hx, b1, z), ["+z", "-z"])
	var window := _row_of(case_kind, "DisplayWindow")
	if not window.is_empty():
		var lo: Vector3 = window[3]
		var hi: Vector3 = window[4]
		box([GLOSS, window[5]], Vector3(lo.x, lo.y, hi.z - 3.0), Vector3(hi.x, hi.y, maxf(hi.z, float((bands[bands.size() - 1] as Array)[2]) + 0.6)), ["-z"])
	# The back, with the mains inlet's cutout and the cartridge bay's mouth.
	var rear_holes: Array = []
	var inlet := mark(case_kind, "ACInPort")
	var cut := ConnectorShapes.iec_cutout(str(row["inlet"]))
	if absf(float(row.get("roll", 0.0))) > 45.0:
		cut = Vector2(cut.y, cut.x)
	rear_holes.append([inlet.x - cut.x * 0.5, inlet.x + cut.x * 0.5, inlet.y - cut.y * 0.5, inlet.y + cut.y * 0.5, INLET_DEEP])
	if row.has("bay") and not _kind == "cdi490":
		var bay: Array = row["bay"]
		rear_holes.append([bay[0], bay[1], bay[2], bay[3], 112.0, [SOLID, Color8(34, 34, 35)]])
	panel([SOLID, row["rear"]], Vector3.FORWARD, back, -hx, hx, 4.0, y1, rear_holes)
	for at: Vector2 in [Vector2(-hx + 34.0, back + 34.0), Vector2(hx - 34.0, back + 34.0), Vector2(-hx + 34.0, deepest - 30.0), Vector2(hx - 34.0, deepest - 30.0)]:
		tube(DARK, Vector3(at.x, 4.0, at.y), Vector3.DOWN, 11.0, 4.0, 12)
	_sockets(case_kind, back)


static func _row_of(case_kind: String, part_name: String) -> Array:
	for part: Array in (CdiParts.KINDS[case_kind] as Dictionary)["parts"]:
		if str(part[0]) == part_name:
			return part
	return []


# ── the 450 and 550 ────────────────────────────────────────────────────────────────


func _compact() -> void:
	var tray := [SOLID, Color8(42, 42, 44)]
	var body := [SOLID, Color8(95, 95, 96)]
	var back := -78.7
	# The black tray, and the gray body on it with the disc's well and the cartridge's bay.
	box(tray, Vector3(-147.0, 3.0, back), Vector3(147.0, 38.0, 87.5), ["-z", "+y"])
	panel(tray, Vector3.FORWARD, back, -147.0, 147.0, 3.0, 38.0, [])
	box(body, Vector3(-149.5, 38.0, -90.0), Vector3(149.5, 49.0, 90.0), ["+y"])
	panel(body, Vector3.UP, 49.0, -149.5, 149.5, -90.0, 90.0, [
		[-127.0, -20.5, -73.0, 73.0, 19.6, [SOLID, Color8(34, 34, 36)]],
		[-10.0, 121.0, -64.5, 66.5, 3.4, [SOLID, Color8(25, 25, 26)]]])
	for post: Vector2 in [Vector2(-149.5, -95.0), Vector2(127.5, -95.0), Vector2(-149.5, 73.0), Vector2(127.5, 73.0)]:
		box(body, Vector3(post.x, 0.0, post.y), Vector3(post.x + 22.0, 55.2, post.y + 22.0))
	# The metal connector the cartridge goes down on.
	box(DARK, Vector3(-124.0, 29.4, -46.0), Vector3(-113.0, 38.0, 46.0), ["-y"])
	_sockets("cdi450", back)
	mini_din(mark("cdi450", "ControllerPort1"), Vector3.BACK, 8, 1.4)
	# DC IN: the supply's flat eight-pin socket.
	var dc := mark("cdi450", "DCIn")
	box(DARK, dc + Vector3(-7.0, -6.0, 0.0), Vector3(dc.x + 7.0, dc.y + 6.0, back), ["+z"])
	face(HOLE, dc.x - 5.9, dc.x + 5.9, dc.y - 3.6, dc.y + 3.2, dc.z - 0.05, Vector3.FORWARD)
	if _kind == "cdi550":
		# The cartridge it was sold with, in its bay under the cover.
		box(STEEL, Vector3(-124.4, 29.5, -63.0), Vector3(-23.4, 48.0, 66.0), ["-y"])


# ── the portables ──────────────────────────────────────────────────────────────────


func _portable_350() -> void:
	var black := [SOLID, Color8(40, 40, 42)]
	box(black, Vector3(-93.0, 0.0, -143.6), Vector3(93.0, 23.6, 143.0), ["+y"])
	top(black, -93.0, 93.0, -143.6, -9.0, 23.6)
	# The disc's well under the lid.
	box(black, Vector3(-93.0, 23.6, -9.0), Vector3(93.0, 29.0, 143.0), ["-y", "+y"])
	panel(black, Vector3.UP, 29.0, -93.0, 93.0, -9.0, 143.0, [[-84.0, 43.0, 15.0, 140.0, 1.2, [SOLID, Color8(58, 58, 60)]]])
	for side: float in [-93.0, 90.6]:
		box(black, Vector3(side, 29.0, -9.0), Vector3(side + 2.4, 38.6, 143.0), ["-y"])
	for port: String in ["ControllerPort1", "SVideoOut"]:
		mini_din(mark("cdi350", port), Vector3.RIGHT, 8 if port == "ControllerPort1" else 4)
	for jack: String in ["AudioOut", "VideoOut", "Headphones"]:
		_mini_jack(mark("cdi350", jack), Vector3.RIGHT, 2.2)
	_mini_jack(mark("cdi350", "DCIn"), Vector3.FORWARD, 1.0, 4.6)


func _discman() -> void:
	var black := [SOLID, Color8(32, 32, 33)]
	var gray := [SOLID, Color8(117, 117, 116)]
	box(black, Vector3(-66.6, 0.0, -95.0), Vector3(66.6, 22.0, 89.0), ["+y"])
	panel(black, Vector3.UP, 22.0, -66.6, 66.6, -95.0, 89.0, [])
	box(black, Vector3(-66.6, 22.0, -63.5), Vector3(66.6, 25.4, 69.4), ["-y"])
	box(gray, Vector3(-66.6, 22.0, 69.4), Vector3(66.6, 37.0, 89.0), ["-y"])
	box(gray, Vector3(-66.6, 22.0, -95.0), Vector3(66.6, 38.0, -73.0), ["-y"])
	mini_din(mark("discman", "ControllerPort1"), Vector3.RIGHT, 8)
	_mini_jack(mark("discman", "Headphones"), Vector3.LEFT, 1.6)


## A 3.5 mm jack's collar, its mouth at `mouth`.
func _mini_jack(mouth: Vector3, out: Vector3, proud: float, r := 3.4) -> void:
	tube([SOLID, Color8(18, 18, 18)], mouth - out * proud, out, r, proud, 14)
	var s := _sink(mouth + out * 0.05, out)
	ConnectorShapes.dot(s, "cavity", Vector2.ZERO, r * 0.52, 0.0, 12)


# ── the cartridge ──────────────────────────────────────────────────────────────────


func _cartridge() -> void:
	var paint := [SOLID, Color8(83, 82, 83)]
	box(STEEL, Vector3(-64.6, 0.0, -50.5), Vector3(64.6, 25.8, 48.5), ["+z"])
	box(paint, Vector3(-64.6, 0.0, 48.5), Vector3(64.6, 25.8, 50.5), ["-z"])
	for i in 7:
		for j in 3:
			var x := -51.0 + 17.0 * float(i)
			var z := -24.0 + 22.0 * float(j)
			top([CAVITY, Color8(28, 28, 27)], x - 5.0, x + 5.0, z - 1.5, z + 1.5, 25.85)
	box(DARK, Vector3(-44.0, -0.4, -49.0), Vector3(47.0, 0.0, -41.0), ["+y"])
	node("Body", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	node("ConnectorSeat", "", Vector3(1.6, 1.43, -44.9))


# ── the controllers ────────────────────────────────────────────────────────────────


func _touchpad() -> void:
	var paint := [SOLID, Color8(87, 89, 90)]
	loft(paint, rrect(-82.5, 82.5, -28.0, 28.0, [26.0, 26.0, 26.0, 26.0], 6), [Vector2(0.0, 2.5), Vector2(3.0, 0.0), Vector2(10.0, 0.0), Vector2(12.4, 2.2)])
	# The two lobes, the disc's with its well open in the middle.
	_ring(paint, Vector2(-50.0, -4.5), 27.0, 16.0, 12.0, 18.0)
	tube(paint, Vector3(46.0, 0.6, 4.5), Vector3.UP, 32.0, 17.6, 28)
	_cord_boot(Vector3(5.0, 8.0, -28.95), Vector3.FORWARD, [SOLID, Color8(40, 40, 42)])


## A raised ring round a well: its outer wall, its top and its inner wall.
func _ring(paint: Array, c: Vector2, r1: float, r0: float, y0: float, y1: float) -> void:
	for i in 28:
		var a := TAU * float(i) / 28.0
		var b := TAU * float(i + 1) / 28.0
		var da := Vector3(cos(a), 0.0, sin(a))
		var db := Vector3(cos(b), 0.0, sin(b))
		var o := Vector3(c.x, 0.0, c.y)
		var up := Vector3.UP
		quad(paint, o + da * r1 + up * y0, o + db * r1 + up * y0, o + db * r1 + up * y1, o + da * r1 + up * y1, (da + db).normalized())
		quad(paint, o + da * r1 + up * y1, o + db * r1 + up * y1, o + db * r0 + up * y1, o + da * r0 + up * y1, up)
		quad(paint, o + da * r0 + up * y0, o + db * r0 + up * y0, o + db * r0 + up * y1, o + da * r0 + up * y1, -(da + db).normalized())


## The strain relief behind a CordExit whose mouth is at `exit`.
func _cord_boot(exit: Vector3, out: Vector3, paint: Array, length := 6.0, r := 3.6) -> void:
	tube(paint, exit - out * length, out, r, length, 10)


func _paddle() -> void:
	var paint := [SOLID, Color8(92, 92, 94)]
	loft(paint, rrect(-31.7, 31.7, -31.8, 34.0, [26.0, 26.0, 22.0, 22.0], 6), [Vector2(0.0, 3.0), Vector2(4.0, 0.0), Vector2(23.0, 0.0), Vector2(26.0, 2.0)])
	_ring(paint, Vector2.ZERO, 27.0, 16.0, 24.0, 33.0)
	loft(paint, rrect(-19.0, 19.0, 26.0, 121.0, [6.0, 6.0, 12.0, 12.0], 4), [Vector2(0.0, 3.0), Vector2(4.0, 0.0), Vector2(31.0, 0.0), Vector2(35.4, 4.0)])


func _gamepad() -> void:
	var paint := [SOLID, Color8(75, 74, 73)]
	loft(paint, rrect(-79.5, 79.5, -50.0, 51.0, [46.0, 46.0, 40.0, 40.0], 6), [Vector2(4.0, 6.0), Vector2(12.0, 0.0), Vector2(27.0, 0.0), Vector2(34.0, 6.0)])
	_cord_boot(Vector3(0.0, 24.4, -51.52), Vector3.FORWARD, [SOLID, Color8(40, 40, 42)])


func _commander() -> void:
	var paint := [SOLID, Color8(89, 89, 89)]
	loft(paint, rrect(-28.9, 28.9, -42.0, 30.0, [14.0, 14.0, 8.0, 8.0], 5), [Vector2(4.0, 3.0), Vector2(8.0, 0.0), Vector2(24.0, 0.0), Vector2(26.5, 2.0)])
	_ring(paint, Vector2.ZERO, 21.0, 14.2, 25.0, 30.6)
	loft(paint, rrect(-21.5, 21.5, 26.0, 155.8, [2.0, 2.0, 12.0, 12.0], 4), [Vector2(2.4, 3.0), Vector2(6.0, 0.0), Vector2(26.0, 0.0), Vector2(28.0, 1.5)])
	face([GLOSS, Color8(40, 12, 16)], -12.0, 12.0, 5.0, 12.0, -42.3, Vector3.FORWARD)


func _thumbstick() -> void:
	var paint := [SOLID, Color8(58, 60, 62)]
	loft(paint, rrect(-31.8, 31.8, -39.4, 36.0, [18.0, 18.0, 8.0, 8.0], 5), [Vector2(0.0, 3.0), Vector2(4.0, 0.0), Vector2(26.0, 0.0), Vector2(29.0, 2.0)])
	loft(paint, rrect(-25.5, 25.5, 30.0, 140.5, [5.0, 5.0, 14.0, 14.0], 4), [Vector2(0.0, 3.0), Vector2(4.0, 0.0), Vector2(26.5, 0.0), Vector2(29.0, 2.0)])
	face([GLOSS, Color8(40, 12, 16)], -12.0, 12.0, 14.0, 23.0, -39.6, Vector3.FORWARD)


func _mouse(hx: float, z0: float, z1: float, high: float, low: float, color: Color) -> void:
	var paint := [SOLID, color]
	var step := z0 * 0.42
	loft(paint, rrect(-hx, hx, step, z1, [hx * 0.5, hx * 0.5, hx * 0.8, hx * 0.8], 6),
		[Vector2(0.0, 2.0), Vector2(3.0, 0.0), Vector2(high * 0.55, 0.0), Vector2(high * 0.82, 4.0), Vector2(high, 13.0)])
	loft(paint, rrect(-hx * 0.86, hx * 0.86, z0, step + 2.0, [hx * 0.4, hx * 0.4, 1.0, 1.0], 5),
		[Vector2(0.0, 2.0), Vector2(3.0, 0.0), Vector2(low * 0.62, 0.0), Vector2(low * 0.72, 1.5)])


func _trackball() -> void:
	var paint := [SOLID, Color8(89, 89, 89)]
	loft(paint, rrect(-57.1, 57.1, -87.0, 80.1, [22.0, 22.0, 40.0, 40.0], 6),
		[Vector2(0.0, 3.0), Vector2(4.0, 0.0), Vector2(14.0, 0.0), Vector2(20.0, 5.0)])
	loft(paint, rrect(-52.0, 52.0, 2.0, 74.0, [16.0, 16.0, 34.0, 34.0], 6), [Vector2(18.0, 0.0), Vector2(27.0, 3.0), Vector2(33.4, 12.0)])
	_ring([SOLID, Color8(40, 40, 42)], Vector2(-0.4, -48.34), 21.0, 18.0, 18.0, 26.0)


func _roller() -> void:
	var paint := [SOLID, Color8(221, 218, 210)]
	loft(paint, rrect(-104.0, 104.0, -62.0, 66.0, [20.0, 20.0, 20.0, 20.0], 4), [Vector2(0.0, 3.0), Vector2(4.0, 0.0), Vector2(42.0, 0.0)])
	loft(paint, rrect(-142.5, 142.5, -88.0, 83.4, [30.0, 30.0, 30.0, 30.0], 6),
		[Vector2(40.0, 6.0), Vector2(46.0, 0.0), Vector2(56.0, 0.0), Vector2(64.0, 7.0)])
	_ring([SOLID, Color8(250, 207, 20)], Vector2(0.0, 13.39), 64.0, 54.0, 60.0, 78.0)
	_cord_boot(Vector3(-1.0, 53.0, -93.62), Vector3.FORWARD, [SOLID, Color8(150, 148, 142)], 14.0, 5.0)


# ── the controllers' plug ──────────────────────────────────────────────────────────


## The CD-i controllers' plug, a round eight-pin mini-DIN, in ControllerPlug's frame: the stop at
## the origin, the skirt 6.3 out along +Z, the cord leaving 25.35 behind. {mesh, exit}.
static func plug_shape(color := Color8(30, 30, 31)) -> Dictionary:
	if not _plugs.has(color):
		var built := ConnectorShapes.mesh_of(func(s: ConnectorShapes.Sink) -> Dictionary:
			var skirt := ConnectorShapes.circle(4.5, 14)
			var bore := ConnectorShapes.circle(4.1, 14)
			ConnectorShapes.walls(s, "metal", skirt, 0.0, 6.3)
			ConnectorShapes.band(s, "metal", skirt, bore, 6.3)
			ConnectorShapes.walls(s, "metal", bore, 2.0, 6.3, true)
			ConnectorShapes.face(s, "core", bore, 2.0)
			for c: Vector2 in [Vector2(-1.3, -2.6), Vector2(1.3, -2.6), Vector2(-2.7, -0.3), Vector2(0.0, -0.3), Vector2(2.7, -0.3),
					Vector2(-2.3, 2.1), Vector2(0.0, 2.5), Vector2(2.3, 2.1)]:
				ConnectorShapes.post(s, "pin", c, 0.35, 2.0, 5.6, 5)
			var body := ConnectorShapes.circle(6.8, 16)
			ConnectorShapes.walls(s, "body", body, -16.0, 0.0)
			ConnectorShapes.face(s, "body", body, 0.0)
			ConnectorShapes.face(s, "body", body, -16.0, true)
			ConnectorShapes.post(s, "body", Vector2.ZERO, 4.2, -16.0, -25.35, 10, 2.8)
			return {"exit": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -25.35) * MM)}, {"body": color})
		_plugs[color] = {"mesh": built["mesh"], "exit": built["exit"]}
	return _plugs[color]


static var _plugs: Dictionary = {}
