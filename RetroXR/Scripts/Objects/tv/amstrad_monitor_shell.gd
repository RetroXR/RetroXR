## AmstradMonitorShell -- Amstrad's two monitors for the CPC (RetroXR-models amstrad/cpc/
## monitor-gt65 and monitor-ctm644): the GT65, 12 inches, green, 305 x 324 x 342 mm; the CTM644,
## 14 inches, color, 375 x 340 x 365 mm.
##
## CommodoreMonitorShell's arrangement (the stand-in built here, or a mod's model on
## `model_levels`), with what these two do otherwise:
##   the input     one, the picture plug of the computer's lead (TvInputKinds "amstrad_cpc"). On
##                 the real ones the lead is fixed, and comes out under the front: the sockets are
##                 where it comes out, facing the computer;
##   the 5 V       beside it, the outlet the CPC runs on (AmstradMonitorOutlet): live while the
##                 set has mains and is switched on;
##   the button    push-on/push-off, no lamp;
##   the knobs     BrightnessKnob the options panel's brightness; ContrastKnob (GT65) and
##                 VHoldKnob turn only. The GT65's are three thumbwheels under the screen; the
##                 CTM644's brightness is in its right side, its vertical hold in its back;
##   the handle    the CTM644's folds up out of its top;
##   the mains     its own cord, out of the back.
##
## Neither has a loudspeaker or a volume control. The GT65's tube is green (is_green_screen): the
## computer's core draws it so.
class_name AmstradMonitorShell
extends CommodoreMonitorShell

const PRINT := Color8(176, 178, 180)
const METAL := Color8(206, 208, 210)
const KNOB_BLACK := Color8(24, 24, 24)
const GROOVE := Color8(12, 12, 13)

## The two, in the GLB's frame (mm): the cabinet; the picture's middle, lean and share of the
## stock tube; the places where the lead's two cords come out, and how far from there their
## sockets stand on the front; the mains cord's exit; the moving parts.
const DATA := {
	"gt65": {"name": "Amstrad GT65", "size": Vector3(305.0, 324.0, 341.891), "color": Color8(64, 66, 71),
		"tube": Vector3(0.0, 196.493, 123.528), "lean": 11.6, "scale": Vector3(0.745, 0.88, 1.0),
		"video": Vector3(81.7, 3.0, 107.9), "power": Vector3(65.4, 3.0, 107.9), "socket": Vector3(0.0, 11.5, 24.6),
		"mains": Vector3(17.6, 31.0, -158.421), "cord": Vector3(17.6, 31.0, -158.421), "travel": 2.5,
		"pivots": {"PowerButton": Vector3(109.85, 57.364, 137.807), "BrightnessKnob": Vector3(-52.7, 58.8, 117.65),
			"ContrastKnob": Vector3(-17.3, 58.8, 117.65), "VHoldKnob": Vector3(18.35, 58.8, 117.65)}},
	"ctm644": {"name": "Amstrad CTM644", "size": Vector3(375.0, 340.0, 365.0), "color": Color8(84, 85, 84),
		"tube": Vector3(0.0, 187.35, 155.577), "lean": 0.0, "scale": Vector3(0.84, 0.875, 1.0),
		"video": Vector3(-56.0, 12.2, 175.5), "power": Vector3(-35.5, 12.2, 175.5), "socket": Vector3(0.0, -2.2, 0.0),
		"mains": Vector3(122.0, 20.8, -91.5), "cord": Vector3(122.0, 15.0, -112.0), "travel": 3.0,
		"pivots": {"PowerButton": Vector3(169.6, 26.7, 182.5), "BrightnessKnob": Vector3(191.5, 33.5, 88.0),
			"VHoldKnob": Vector3(-74.9, 64.005, -128.554), "Handle": Vector3(0.0, 333.0, 91.5)}},
}
## How far the handle stands up, and the V.HOLD knob's lean with the back (degrees).
const HANDLE_UP := 68.0
const BACK_LEAN := 5.0
## A plug's origin stands on the picture socket's rim, this far out of the panel (mm).
const DIN_PROUD := 0.6

## "gt65" or "ctm644".
@export var kind := "gt65"

var outlet: AmstradMonitorOutlet = null
var handle_hinge: VRHinge = null
var _d: Dictionary = {}


func _ready() -> void:
	_d = DATA.get(kind, DATA["gt65"])
	super._ready()
	# The item's PowerCordExit is where the 5 V lead comes out; the game looks for its own mains
	# cord's exit by that name (ApplianceMains), which is the marker placed above.
	for level: Node3D in levels:
		var hole := level.find_child("PowerCordExit", true, false)
		if hole != null:
			hole.name = "SupplyCordExit"


func is_green_screen() -> bool:
	return kind == "gt65"


func _monitor_name() -> String:
	return str(_d["name"])


func _height_mm() -> float:
	return (_d["size"] as Vector3).y


func _tube_center_mm() -> Vector3:
	return _d["tube"]


func _tube_lean_deg() -> float:
	return float(_d["lean"])


func _tube_scale() -> Vector3:
	return _d["scale"]


func _power_travel() -> float:
	return float(_d["travel"]) * MM


func _pivots() -> Array:
	var out: Array = []
	for part: String in _d["pivots"]:
		out.append(part + "Pivot")
	return out


func _markers() -> Dictionary:
	var tube := _tube_center_mm()
	var lean := Basis(Vector3.RIGHT, -deg_to_rad(_tube_lean_deg()))
	var middle := Transform3D(Basis(), Vector3(0.0, tube.y, 0.0))
	return {
		"AmbilightSeat": Transform3D(Basis(Vector3.UP, PI), tube + lean * Vector3(0, 0, 30)),
		"SpeakerLSeat": middle,
		"SpeakerRSeat": middle,
		"PowerCordExit": Transform3D(Basis(), _d["cord"]),
	}


## Clear of the sockets, the wheels and the buttons, which stand in front of them.
func _boxes_mm() -> Array:
	if kind == "gt65":
		return [
			[Vector3(-150.0, 74.0, 4.0), Vector3(150.0, 324.0, 128.0)],
			[Vector3(-148.0, 74.0, 128.0), Vector3(148.0, 100.0, 155.0)],
			[Vector3(-147.0, 3.0, 4.0), Vector3(147.0, 74.0, 126.0)],
			[Vector3(-118.0, 3.0, -100.0), Vector3(118.0, 250.0, 4.0)],
			[Vector3(-95.0, 3.0, -160.0), Vector3(95.0, 211.0, -100.0)],
		]
	return [
		[Vector3(-187.0, 21.0, 24.0), Vector3(187.0, 340.0, 180.0)],
		[Vector3(-170.0, 24.0, -112.0), Vector3(170.0, 285.0, 24.0)],
		[Vector3(-62.0, 126.0, -182.0), Vector3(62.0, 240.0, -112.0)],
		[Vector3(-160.0, 0.0, -90.0), Vector3(165.0, 21.0, 172.0)],
	]


## A socket's pose in the set's frame where one of the lead's cords comes out, on the front: +Z
## toward the computer. The model's anchor gives the place alone.
func _front_pose(place: String) -> Transform3D:
	var at: Vector3 = (_d[place] as Vector3) + (_d["socket"] as Vector3)
	return Transform3D(Basis(), (at - Vector3(0.0, _height_mm() * 0.5, 0.0)) * MM)


## The lead's picture plug alone, its zone +Y down as the computer's is (either end goes in either).
func input_layout() -> Array:
	var pose := _front_pose("video")
	pose.basis = Basis(Vector3.BACK, PI)
	pose.origin.z += DIN_PROUD * MM
	return [{"kind": "amstrad_cpc", "at": pose}]


func default_source() -> int:
	return RetroTV.Source.AMSTRAD_CPC


func cabinet_control_labels() -> Dictionary:
	var out := {"VHoldKnobControl": {"label": "V-HOLD"}}
	if kind == "gt65":
		out["ContrastKnobControl"] = {"label": "CONTRAST"}
	return out


func _build_controls() -> void:
	if kind == "gt65":
		for part: String in ["BrightnessKnob", "ContrastKnob", "VHoldKnob"]:
			_wheel(part)
	else:
		_side_knob("BrightnessKnobPivot", Vector3(0.016, 0.016, 0.018))
		_back_knob("VHoldKnob")
		_build_handle()
	_wire_knobs("", "BrightnessKnob")
	outlet = AmstradMonitorOutlet.build(_tv, _front_pose("power"))
	_draw_picture_socket()


## A thumbwheel lying flat behind its slot. VRKnob turns its target about Z: the wheel hangs from a
## turner laid over.
func _wheel(part: String) -> void:
	var pivot := get_node_or_null(part + "Pivot") as Node3D
	if pivot == null:
		return
	var turner := Node3D.new()
	turner.name = part + "Turner"
	pivot.add_child(turner)
	turner.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	var wheel := pivot.get_node_or_null(part) as Node3D
	if wheel != null:
		wheel.reparent(turner, true)
	var knob := _knob(part + "Pivot", turner, true, pivot.position + Vector3(0.0, 0.0, 0.016))
	((knob.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D).size = Vector3(0.026, 0.009, 0.008)
	knob.engage_radius = 0.012


## The V.HOLD knob: about the back's own normal, out of it.
func _back_knob(part: String) -> void:
	var pivot := get_node_or_null(part + "Pivot") as Node3D
	if pivot == null:
		return
	var axle := Node3D.new()
	axle.name = part + "Axle"
	add_child(axle)
	axle.transform = Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -deg_to_rad(BACK_LEAN)), pivot.position)
	var turner := Node3D.new()
	turner.name = "Turner"
	axle.add_child(turner)
	pivot.reparent(turner, true)
	var knob := _knob(part + "Pivot", turner, false, axle.position)
	knob.transform = axle.transform
	knob.follow_roll = true


## The folding handle, a hinge about its feet.
func _build_handle() -> void:
	var pivot := get_node_or_null("HandlePivot") as Node3D
	var drawn := pivot.get_node_or_null("Handle") as MeshInstance3D if pivot != null else null
	if drawn == null:
		return
	var bounds := drawn.transform * drawn.get_aabb()
	var hinge := VRHinge.new()
	hinge.name = "HandleHinge"
	hinge.target = pivot
	hinge.min_deg = 0.0
	hinge.max_deg = HANDLE_UP
	hinge.box_engages = true
	hinge.collision_layer = POINTABLE
	hinge.state_log_name = "%s handle" % _monitor_name()
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = Vector3(bounds.size.x, bounds.size.y + 0.006, bounds.size.z)
	col.shape = shape
	hinge.add_child(col)
	pivot.add_child(hinge)
	hinge.position = bounds.get_center() + Vector3(0.0, 0.003, 0.0)
	hinge.place_hint(Vector3(0.0, 0.012, 0.0))
	handle_hinge = hinge


## The picture socket's face, drawn on a mod's model as well: the real monitor has a cord there.
func _draw_picture_socket() -> void:
	var drawn := MeshInstance3D.new()
	drawn.name = "MonitorSocket"
	drawn.mesh = ConnectorShapes.mesh_of(func(s: ConnectorShapes.Sink) -> Dictionary:
		ConnectorShapes.din_socket(s, "240-6", DIN_PROUD, DIN_PROUD - 0.1)
		return {})["mesh"]
	add_child(drawn)
	var pose := _front_pose("video")
	pose.origin.z += DIN_PROUD * MM
	drawn.transform = pose


# ── the stand-in ─────────────────────────────────────────────────────────────

func _build_stand_in(root: Node3D) -> void:
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	for anchor: Array in [["VideoCordExit", _d["video"]], ["PowerCordExit", _d["power"]], ["CordExit", _d["mains"]]]:
		empty(root, anchor[0], anchor[1])
	if kind == "gt65":
		_build_gt65(root, body)
	else:
		_build_ctm644(root, body)


# The GT65's surfaces. In the item's tables depth runs back from 165.5.

## The leaning, crowned face.
static func _gt_face(x: float, y: float) -> float:
	return 152.8 - 0.15916 * (y - 73.8) + 11.4 * (1.0 - pow(x / 148.0, 2.0))


## The seam of the two shells, leaning with the face.
static func _gt_joint(y: float) -> float:
	return 111.5 - 0.157 * (y - 3.0)


## The sunk panel under the chin.
static func _gt_panel(y: float) -> float:
	return 131.9 + 0.0309 * (y - 8.7)


## The roof behind its break.
static func _gt_roof(y: float) -> float:
	return -164.3 + 167.8 * (y - 209.2) / 98.2


func _build_gt65(root: Node3D, body: Node3D) -> void:
	var gray := mat(_d["color"], 0.52)
	var smooth := mat(Color8(60, 62, 67), 0.45)
	var black := mat(KNOB_BLACK, 0.45)
	var dark := mat(GROOVE, 0.9)
	var olive := mat(Color8(44, 45, 44), 0.45)
	var tube := mat(Color8(57, 62, 57), 0.1)
	# The front frame: from the seam round the face and in to the glass.
	var seam := _loop(10, func(u: float, v: float) -> Vector3:
		var y := lerpf(66.9, 324.0, v)
		return Vector3(u * 151.5, y, _gt_joint(y)))
	var side := _loop(10, func(u: float, v: float) -> Vector3:
		var y := lerpf(71.5, 323.0, v)
		return Vector3(u * 149.0, y, _gt_face(u * 148.0, y) - 5.0))
	var edge := _loop(10, func(u: float, v: float) -> Vector3:
		var y := lerpf(76.0, 317.5, v)
		return Vector3(u * 145.0, y, _gt_face(u * 145.0, y)))
	var ledge := _loop(10, func(u: float, v: float) -> Vector3:
		var y := lerpf(92.9, 307.0, v)
		return Vector3(u * 135.0, y, _gt_face(u * 135.0, y)))
	var opening := _loop(10, _gt_opening.bind(8.0, 7.0))
	var inside := _loop(10, _gt_opening.bind(32.0, 20.0))
	_loft(body, "Front", [seam, side, edge, ledge, opening], gray)
	_loft(body, "Throat", [opening, inside], tube)
	var behind := box(body, "Behind", Vector3(-132.0, -106.0, -30.0), Vector3(132.0, 106.0, -27.0), tube)
	behind.transform = Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(_tube_lean_deg())), _tube_center_mm() * MM) \
		* Transform3D(Basis(), Vector3(0.0, 0.0, -28.5) * MM)
	# The rear shell: from the seam to the roof's break, and down to the back.
	var rows := [[3.0, 148.7], [118.7, 151.8], [209.2, 152.5], [324.0, 151.5]]
	var mid_rows := [[3.0, 124.0], [118.7, 131.5], [209.2, 134.0], [307.4, 136.0]]
	var back_rows := [[3.0, 89.4, -148.5], [118.7, 93.5, -164.7], [209.0, 95.0, -164.3], [209.2, 95.0, -164.3]]
	var joint := _loop(3, func(u: float, v: float) -> Vector3:
		var row: Array = rows[roundi(v * 3.0)]
		return Vector3(u * float(row[1]), row[0], _gt_joint(row[0]) + 0.4))
	var break_ := _loop(3, func(u: float, v: float) -> Vector3:
		var row: Array = mid_rows[roundi(v * 3.0)]
		return Vector3(u * float(row[1]), row[0], 3.5))
	var back := _loop(3, func(u: float, v: float) -> Vector3:
		var row: Array = back_rows[roundi(v * 3.0)]
		return Vector3(u * float(row[1]), row[0], row[2]))
	_loft(body, "Rear", [back, break_, joint], gray, true)
	_build_gt65_panel(root, body, gray, black, dark, olive)
	_build_gt65_back(body, smooth, black, dark)
	# The words on the face.
	_badge(body, Transform3D(_gt_lean(0.0), Vector3(0.5, 84.75, _gt_face(0.0, 84.75) - 0.15)), Vector2(31.8, 10.9), 0.0052)
	_word(body, "Model", "GT 65  Monitor", Transform3D(_gt_lean(-99.0), Vector3(-99.0, 84.35, _gt_face(-99.0, 84.35) + 0.4)), 0.0062)


## The barrel-shaped opening, `deep` behind the face at its foot and `more` than that at its head.
static func _gt_opening(u: float, v: float, deep: float, more: float) -> Vector3:
	var w := v * 2.0 - 1.0
	var corner := 1.0 - 0.035 * pow(absf(u * w), 10.0)
	var x := u * 129.3 * (1.0 - 0.077 * w * w) * corner
	var y := 198.45 + w * 100.95 * (1.0 - (0.124 if w > 0.0 else 0.081) * u * u) * corner
	return Vector3(x, y, _gt_face(x, y) - deep - more * v + 2.0 * u * u)


## The way the face looks at `x` across: leaning back, and round with its crown.
static func _gt_lean(x: float) -> Basis:
	return Basis(Vector3.UP, atan(2.0 * 11.4 * x / (148.0 * 148.0))) * Basis(Vector3.RIGHT, -atan(0.15916))


## The panel under the chin, open round the three wheels: the 12 V socket, the wheels, the button.
func _build_gt65_panel(root: Node3D, body: Node3D, gray: Material, black: Material, dark: Material, olive: Material) -> void:
	var slot := 14.0
	_slab(body, "PanelFoot", -147.6, 147.6, 3.0, 55.6, gray)
	_slab(body, "PanelHead", -148.0, 148.0, 62.0, 72.6, gray)
	var from := -147.8
	for x: float in [-52.7, -17.3, 18.35, 1000.0]:
		_slab(body, "PanelRib", from, minf(x - slot, 147.8), 55.6, 62.0, gray)
		from = x + slot
	box(body, "WheelWell", Vector3(-68.0, 55.7, 99.0), Vector3(34.0, 61.9, 101.0), dark)
	var pivots: Dictionary = _d["pivots"]
	for row: Array in [["BrightnessKnob", "brightness"], ["ContrastKnob", "contrast"], ["VHoldKnob", "v-hold"]]:
		var at: Vector3 = pivots[row[0]]
		var pivot := empty(root, str(row[0]) + "Pivot", at)
		var wheel := cylinder(pivot, row[0], Vector3.ZERO, 15.0, 3.2, Vector3.UP, black, 48)
		# Its ribs, so a turn shows.
		var rib := mat(Color8(58, 58, 58), 0.5)
		for i in 36:
			var tick := box(wheel, "Rib", Vector3(-0.35, -1.5, 14.8), Vector3(0.35, 1.5, 15.15), rib)
			var turn := Basis(Vector3.UP, TAU * float(i) / 36.0)
			tick.transform = Transform3D(turn, turn * Vector3(0.0, 0.0, 14.98) * MM)
		_word(body, "Name", row[1], Transform3D(Basis(), Vector3(at.x, 48.3, _gt_panel(48.3) + 0.3)), 0.0046)
	# The 12 V socket in its hollow, for a CPC664's or a 6128's own lead.
	var z := _gt_panel(43.0)
	box(body, "JackHollow", Vector3(-126.5, 32.6, z - 1.0), Vector3(-104.7, 47.0, z + 0.15), dark)
	cylinder(body, "JackArch", Vector3(-115.6, 46.5, z - 0.4), 10.0, 1.1, Vector3.BACK, dark, 24)
	box(body, "JackBlock", Vector3(-124.7, 35.5, z), Vector3(-106.5, 49.0, z + 0.3), olive)
	cylinder(body, "Jack", Vector3(-115.6, 43.5, z + 0.2), 3.25, 0.5, Vector3.BACK, dark, 20)
	cylinder(body, "JackPin", Vector3(-115.6, 43.5, z + 0.3), 0.95, 0.6, Vector3.BACK, mat(METAL, 0.28, 0.85), 10)
	_word(body, "Name12V", "12V DC", Transform3D(Basis(), Vector3(-115.6, 28.9, _gt_panel(28.9) + 0.3)), 0.0034)
	empty(root, "Dc12VAnchor", Vector3(-115.6, 43.5, 132.976))
	# The button, and the mark under each of its places.
	var button: Vector3 = pivots["PowerButton"]
	box(body, "ButtonSlot", Vector3(104.4, 54.9, 131.0), Vector3(115.3, 60.3, _gt_panel(57.0) + 0.3), dark)
	var press := empty(root, "PowerButtonPivot", button)
	box(press, "PowerButton", Vector3(-4.45, -2.2, -9.0), Vector3(4.45, 2.2, 0.0), olive)
	var ink := mat(PRINT, 0.6)
	for row: Array in [["power", 109.9, 51.3], ["on", 102.6, 44.3], ["off", 117.6, 44.3]]:
		_word(body, "Name", row[0], Transform3D(Basis(), Vector3(row[1], row[2], _gt_panel(row[2]) + 0.3)), 0.0042)
	box(body, "MarkOn", Vector3(101.2, 47.4, 132.8), Vector3(104.0, 48.2, _gt_panel(48.0) + 0.3), ink)
	box(body, "MarkOff", Vector3(116.2, 46.9, 132.8), Vector3(119.0, 49.0, _gt_panel(48.0) + 0.3), ink)


## A piece of the panel, from the seam forward.
func _slab(body: Node3D, part: String, x0: float, x1: float, y0: float, y1: float, material: Material) -> void:
	var ring := func(z_of: Callable) -> PackedVector3Array:
		return _loop(1, func(u: float, v: float) -> Vector3:
			var y := lerpf(y0, y1, v)
			return Vector3(x0 if u < 0.0 else x1, y, z_of.call(y)))
	_loft(body, part, [ring.call(func(y: float) -> float: return _gt_joint(y) - 4.0), ring.call(_gt_panel)], material, false, true)


## The roof's vents and hand recesses, and what is on the back.
func _build_gt65_back(body: Node3D, smooth: Material, black: Material, dark: Material) -> void:
	var slope := atan(98.2 / 167.8)
	var roof := Basis(Vector3.RIGHT, -slope)
	# Channels down the roof: eleven run up between the recesses.
	for i in 27:
		var x := (float(i) - 13.0) * 6.17
		var top := 286.0 if absf(x) < 33.0 else 252.0
		var low := Vector3(x, 209.2, _gt_roof(209.2))
		var high := Vector3(x, top, _gt_roof(top))
		var channel := box(body, "Vent", Vector3(-1.5, -0.4, -0.5) , Vector3(1.5, 0.25, 0.5), dark)
		channel.transform = Transform3D(roof * Basis.from_scale(Vector3(1.0, 1.0, low.distance_to(high))), (low + high) * 0.5 * MM)
		for y: float in [203.5, 196.5]:
			box(body, "VentHole", Vector3(x - 1.5, y - 2.3, -164.9), Vector3(x + 1.5, y + 2.3, -164.0), dark)
	# The bars across them.
	for j in 11:
		var t := (float(j) + 0.5) / 11.5
		var y := lerpf(212.0, 286.0, t)
		var wide := 33.9 if y > 252.0 else 82.0
		var bar := box(body, "VentBar", Vector3(-wide, -0.2, -1.6), Vector3(wide, 0.4, 1.6), smooth)
		bar.transform = Transform3D(roof, Vector3(0.0, y, _gt_roof(y)) * MM)
	for sx: float in [-1.0, 1.0]:
		var y := 277.0
		var recess := box(body, "HandRecess", Vector3(-32.4, -0.4, -21.0), Vector3(32.4, 0.3, 21.0), smooth)
		recess.transform = Transform3D(roof, Vector3(sx * 76.4, y, _gt_roof(y)) * MM)
		var wall := box(body, "HandWall", Vector3(-31.0, -0.4, -11.0), Vector3(31.0, 0.5, 11.0), dark)
		wall.transform = Transform3D(roof, Vector3(sx * 76.4, 282.0, _gt_roof(282.0)) * MM)
		# Two forked hooks the mains cord is wound on.
		box(body, "HookSlot", Vector3(minf(sx * 54.0, sx * 82.3), 57.0, -159.0), Vector3(maxf(sx * 54.0, sx * 82.3), 64.2, -156.2), dark)
		box(body, "Hook", Vector3(minf(sx * 46.0, sx * 54.0), 52.0, -178.3), Vector3(maxf(sx * 46.0, sx * 54.0), 63.0, -154.0), smooth)
	# The rating label, the two blocks of vents, the hole onto the chassis, the cord's grip.
	box(body, "RatingLabel", Vector3(-46.8, 124.4, -165.2), Vector3(48.8, 179.7, -164.0), mat(Color8(18, 18, 19), 0.35))
	for block: float in [62.9, -11.2]:
		for i in 9:
			for y: float in [110.8, 104.7, 98.3, 90.8, 84.6, 78.4]:
				var x := block - 6.17 * float(i)
				var z := lerpf(-148.5, -164.7, (y - 3.0) / 115.7)
				box(body, "Slot", Vector3(x - 1.5, y - 2.2, z - 0.6), Vector3(x + 1.5, y + 2.2, z + 0.5), dark)
	box(body, "Chassis", Vector3(1.0, 12.0, -153.9), Vector3(45.5, 37.5, -149.0), dark)
	box(body, "ChassisSteel", Vector3(1.0, 14.7, -154.2), Vector3(45.5, 22.0, -150.0), mat(Color8(150, 152, 150), 0.45, 0.7))
	cylinder(body, "CordGrip", Vector3(17.6, 31.0, -154.0), 4.6, 9.0, Vector3.BACK, black, 16)


## The CTM644's face in the recess, curved like the tube.
static func _ctm_surround(x: float, y: float, deep: float) -> float:
	return 182.5 + 1.43 - x * x / 1484.0 - pow(y - 186.0, 2.0) / 1288.0 - deep


func _build_ctm644(root: Node3D, body: Node3D) -> void:
	var gray := mat(_d["color"], 0.52)
	var gloss := mat(_d["color"], 0.32)
	var key := mat(Color8(80, 81, 80), 0.45)
	var dark := mat(GROOVE, 0.8)
	var black := mat(Color8(20, 20, 21), 0.5)
	var rect := func(half: float, y0: float, y1: float, z: float) -> PackedVector3Array:
		return _loop(8, func(u: float, v: float) -> Vector3: return Vector3(u * half, lerpf(y0, y1, v), z))
	var window := func(half: float, y0: float, y1: float, bow: float, deep: float) -> PackedVector3Array:
		return _loop(8, func(u: float, v: float) -> Vector3:
			var w := v * 2.0 - 1.0
			var corner := 1.0 - 0.02 * pow(absf(u * w), 10.0)
			var x := u * half * corner + u * bow * (1.0 - w * w)
			var y := (y0 + y1) * 0.5 + w * (y1 - y0) * 0.5 * corner + w * bow * (1.0 - u * u)
			return Vector3(x, y, _ctm_surround(x, y, deep)))
	# The front cabinet's box, the bevelled front and the screen's deep frame.
	_loft(body, "Case", [rect.call(187.5, 12.8, 340.0, 31.5), rect.call(187.5, 12.8, 340.0, 165.6), rect.call(185.2, 14.4, 338.0, 168.0)], gloss, true)
	_loft(body, "Gap", [rect.call(183.6, 14.6, 336.4, 166.0), rect.call(183.6, 14.6, 336.4, 169.8)], dark)
	_loft(body, "Bevel", [rect.call(184.3, 13.6, 337.0, 169.0), rect.call(180.2, 18.8, 327.5, 182.5)], gloss)
	_loft(body, "Front", [rect.call(180.2, 18.8, 327.5, 182.5), rect.call(169.5, 57.9, 316.7, 182.5), window.call(148.35, 76.0, 298.7, 2.2, 0.0),
		window.call(143.55, 80.8, 293.9, 2.2, 4.8)], gray)
	_loft(body, "TubeBorder", [window.call(143.55, 80.8, 293.9, 2.2, 4.8), window.call(142.0, 82.3, 292.4, 2.2, 7.4), window.call(142.0, 82.3, 292.4, 2.2, 30.0)], black)
	box(body, "Behind", Vector3(-148.0, 76.0, 118.0), Vector3(148.0, 299.0, 121.0), black)
	# Two grooves across the front, two seams under them.
	for y: float in [50.3, 41.9]:
		box(body, "Groove", Vector3(-181.0, y - 0.6, 181.5), Vector3(181.0, y + 0.6, 182.6), dark)
	for x: float in [13.5, 152.8]:
		box(body, "Seam", Vector3(x - 0.35, 19.2, 181.5), Vector3(x + 0.35, 41.5, 182.6), dark)
	_badge(body, Transform3D(Basis(), Vector3(-129.75, 29.35, 182.5)), Vector2(85.5, 17.7), 0.0118, Color8(76, 80, 84))
	box(body, "TypePlate", Vector3(-75.7, 25.5, 182.0), Vector3(-42.7, 34.0, 182.6), key)
	_word(body, "Model", "CTM 644", Transform3D(Basis(), Vector3(-59.0, 31.0, 182.9)), 0.0044)
	_word(body, "Model2", "Colour Monitor", Transform3D(Basis(), Vector3(-59.2, 27.5, 182.9)), 0.0027)
	# The 12 V socket, for a CPC664's or a 6128's own lead.
	box(body, "JackArch", Vector3(-36.8, 26.0, 182.0), Vector3(-27.6, 38.3, 182.7), key)
	cylinder(body, "Jack", Vector3(-32.2, 33.4, 182.6), 2.9, 0.4, Vector3.BACK, black, 20)
	cylinder(body, "JackPin", Vector3(-32.2, 33.4, 182.7), 0.75, 0.5, Vector3.BACK, mat(METAL, 0.35, 0.8), 10)
	_word(body, "Name12V", "12V DC", Transform3D(Basis(), Vector3(-31.1, 21.6, 182.9)), 0.003)
	empty(root, "Dc12VAnchor", Vector3(-32.2, 33.4, 182.6))
	var pivots: Dictionary = _d["pivots"]
	box(body, "ButtonGap", Vector3(164.7, 21.4, 181.5), Vector3(174.5, 32.0, 182.7), dark)
	_word(body, "NamePower", "power", Transform3D(Basis(), Vector3(169.6, 36.2, 182.8)), 0.0034)
	box(empty(root, "PowerButtonPivot", pivots["PowerButton"]), "PowerButton", Vector3(-3.9, -4.3, -4.5), Vector3(3.9, 4.3, 3.2), key)
	# The brightness knob in the right side, its wedge of hatching over it.
	cylinder(body, "KnobHole", Vector3(187.4, 33.5, 88.0), 8.0, 0.6, Vector3.RIGHT, dark, 24)
	var knob := cylinder(empty(root, "BrightnessKnobPivot", pivots["BrightnessKnob"]), "BrightnessKnob", Vector3(-5.0, 0.0, 0.0), 6.3, 10.0, Vector3.RIGHT, key, 24)
	# The cylinder's -Y is +X here.
	box(knob, "Mark", Vector3(-0.5, -5.25, 1.0), Vector3(0.5, -4.95, 6.0), mat(PRINT, 0.5))
	for i in 20:
		var z := 109.0 - 1.55 * float(i)
		box(body, "Wedge", Vector3(187.4, 43.5, z - 0.35), Vector3(187.7, 43.8 + 6.2 * float(i) / 19.0, z + 0.35), black)
	_build_ctm644_rear(root, body, gray, dark, black)
	# The set-back base, the round feet.
	box(body, "Base", Vector3(-162.0, 0.8, 31.0), Vector3(172.0, 17.5, 174.9), gray)
	for at: Vector2 in [Vector2(-139.0, 162.5), Vector2(150.0, 162.5), Vector2(133.0, -85.5), Vector2(-141.0, -85.5)]:
		var tall := 8.0 if at.y > 0.0 else 26.0
		cylinder(body, "Foot", Vector3(at.x, tall * 0.5, at.y), 9.7, tall, Vector3.UP, black, 24)
	_build_ctm644_handle(root, body, gray, dark)


## The rear cabinet, the box over the tube's neck, the vents, the label, the hooks.
func _build_ctm644_rear(root: Node3D, body: Node3D, gray: Material, dark: Material, black: Material) -> void:
	var ring := func(low: float, high: float, y0: float, y1: float, z0: float, z1: float) -> PackedVector3Array:
		return _loop(1, func(u: float, v: float) -> Vector3:
			return Vector3(u * lerpf(low, high, v), lerpf(y0, y1, v), lerpf(z0, z1, v)))
	_loft(body, "RearCabinet", [ring.call(155.7, 158.0, 23.9, 277.7, -125.1, -102.5), ring.call(183.0, 184.4, 14.0, 315.5, 24.5, 24.5),
		ring.call(186.0, 186.0, 14.0, 338.8, 24.6, 24.6), ring.call(186.0, 186.0, 14.0, 338.8, 31.6, 31.6)], gray, true)
	_loft(body, "NeckBox", [ring.call(60.4, 60.4, 129.6, 232.4, -182.5, -174.8), ring.call(69.0, 69.0, 115.5, 254.6, -108.0, -98.0)], gray, true)
	# Fifty slots down the falling top and over its edge.
	var fall := atan(37.8 / 127.0)
	var roof := Basis(Vector3.RIGHT, fall)
	for i in 50:
		var x := 148.0 - 6.04 * float(i)
		for row: float in [-12.0, -31.0, -50.0, -68.0, -86.0]:
			var slot := box(body, "Vent", Vector3(x - 1.15, -0.4, -6.0), Vector3(x + 1.15, 0.25, 6.0), dark)
			slot.transform = Transform3D(roof, Vector3(x, 315.5 + (row - 24.5) * 0.2976, row) * MM)
		box(body, "VentEdge", Vector3(x - 1.15, 265.0, -104.4), Vector3(x + 1.15, 277.0, -102.6), dark)
	for i in 18:
		var x := 48.1 - 5.655 * float(i)
		box(body, "NeckVent", Vector3(x - 1.3, 225.0, -175.9), Vector3(x + 1.3, 232.0, -175.0), dark)
	for i in 21:
		var x := 30.95 - 5.925 * float(i)
		box(body, "LowVent", Vector3(x - 1.2, 70.2, -121.6), Vector3(x + 1.2, 76.7, -120.3), dark)
	# What the label prints first; the rest of it is too small to read at a set's distance.
	var plate := Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -deg_to_rad(4.3))
	var label := box(body, "RearLabel", Vector3(-42.0, -23.1, -0.3), Vector3(42.0, 23.1, 0.3), mat(Color8(18, 18, 19), 0.4))
	label.transform = Transform3D(plate, Vector3(-0.6, 177.4, -179.1) * MM)
	_word(label, "Warning", "WARNING HIGH VOLTAGE", Transform3D(Basis(), Vector3(0.0, 15.0, 0.6)), 0.0042)
	_word(label, "Mains", "DISCONNECT FROM MAINS", Transform3D(Basis(), Vector3(0.0, 6.0, 0.6)), 0.003)
	var approved := box(body, "Approved", Vector3(-14.0, -10.4, -0.3), Vector3(14.0, 10.4, 0.3), mat(Color8(214, 214, 208), 0.6))
	approved.transform = Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -deg_to_rad(BACK_LEAN)), Vector3(-99.3, 243.5, -105.8) * MM)
	_word(approved, "Beab", "BEAB", Transform3D(Basis(), Vector3(0.0, 2.0, 0.6)), 0.007, Color8(40, 40, 42))
	_word(approved, "BeabText", "Approved", Transform3D(Basis(), Vector3(0.0, -5.0, 0.6)), 0.0042, Color8(40, 40, 42))
	for sx: float in [-1.0, 1.0]:
		box(body, "Hook", Vector3(minf(sx * 109.7, sx * 146.2), 73.7, -135.0), Vector3(maxf(sx * 109.7, sx * 146.2), 79.8, -119.5), gray)
	# V.HOLD, out of the back by its normal, a pointer on its end.
	var hold := empty(root, "VHoldKnobPivot", (_d["pivots"] as Dictionary)["VHoldKnob"])
	var knob := cylinder(hold, "VHoldKnob", Vector3(0.0, -0.3, 4.0), 5.0, 8.0, Vector3.BACK, black, 20)
	knob.rotate_object_local(Vector3.RIGHT, -deg_to_rad(BACK_LEAN))
	box(knob, "Mark", Vector3(-0.5, -4.25, -4.4), Vector3(0.5, -3.95, 0.0), mat(PRINT, 0.5))


## The handle folded into the top: a wide U in a dark well, its feet at the front.
func _build_ctm644_handle(root: Node3D, body: Node3D, gray: Material, dark: Material) -> void:
	for row: Array in [[-88.5, -69.5, 30.0, 100.0], [69.5, 88.5, 30.0, 100.0], [-88.5, 88.5, 26.0, 56.5]]:
		box(body, "HandleWell", Vector3(row[0], 339.0, maxf(row[2], 31.6)), Vector3(row[1], 340.15, row[3]), dark)
	var pivot := empty(root, "HandlePivot", (_d["pivots"] as Dictionary)["Handle"])
	# One mesh, so the hinge and a mod's model are driven alike.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row: Array in [[-86.4, -71.0, -59.5, 6.5], [71.0, 86.4, -59.5, 6.5], [-71.0, 71.0, -59.5, -37.5]]:
		var piece := BoxMesh.new()
		piece.size = Vector3(float(row[1]) - float(row[0]), 13.0, float(row[3]) - float(row[2])) * MM
		st.append_from(piece, 0, Transform3D(Basis(), Vector3((float(row[0]) + float(row[1])) * 0.5, 1.6, (float(row[2]) + float(row[3])) * 0.5) * MM))
	st.set_material(gray)
	var handle := MeshInstance3D.new()
	handle.name = "Handle"
	handle.mesh = st.commit()
	pivot.add_child(handle)


# ── stand-in helpers ─────────────────────────────────────────────────────────

## AMSTRAD on its plate, let into a dark groove.
func _badge(body: Node3D, at: Transform3D, size: Vector2, height: float, plate := Color8(64, 65, 65)) -> void:
	var holder := Node3D.new()
	holder.name = "Badge"
	holder.transform = Transform3D(at.basis, at.origin * MM)
	body.add_child(holder)
	var half := size * 0.5
	box(holder, "Groove", Vector3(-half.x - 0.5, -half.y - 0.5, -1.0), Vector3(half.x + 0.5, half.y + 0.5, 0.2), mat(GROOVE, 0.9))
	box(holder, "Plate", Vector3(-half.x, -half.y, -1.0), Vector3(half.x, half.y, 0.35), mat(plate, 0.4))
	var word := _word(holder, "Name", "AMSTRAD", Transform3D(Basis(), Vector3(0.0, 0.0, 0.6)), height, METAL)
	word.outline_size = 6
	word.outline_modulate = METAL


## A printed word at `at` (its origin mm), `height` meters tall.
func _word(parent: Node3D, part: String, text: String, at: Transform3D, height: float, ink := PRINT) -> Label3D:
	AtariStMonitorShell._print(parent, part, text, at.origin, height, ink, at.basis)
	return parent.get_child(-1) as Label3D


## A closed outline, counterclockwise as seen from the front, off the unit square's edge: `at`
## (u -1 to 1 across, v 0 to 1 up) gives each point. `n` steps a side.
static func _loop(n: int, at: Callable) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in n:
		out.append(at.call(-1.0 + 2.0 * float(i) / float(n), 0.0))
	for i in n:
		out.append(at.call(1.0, float(i) / float(n)))
	for i in n:
		out.append(at.call(1.0 - 2.0 * float(i) / float(n), 1.0))
	for i in n:
		out.append(at.call(-1.0, 1.0 - float(i) / float(n)))
	return out


## The skin over `rings` (outlines of as many points each, mm, from the back forward and then in),
## flat-shaded, facing out; the first and the last closed off on request.
static func _loft(parent: Node3D, part: String, rings: Array, material: Material, cap_back := false, cap_front := false) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rings.size() - 1:
		var a: PackedVector3Array = rings[r]
		var b: PackedVector3Array = rings[r + 1]
		for i in a.size():
			var j := (i + 1) % a.size()
			_tri(st, a[i], a[j], b[j])
			_tri(st, a[i], b[j], b[i])
	for cap: Array in [[cap_back, rings[0], true], [cap_front, rings[-1], false]]:
		if not cap[0]:
			continue
		var ring: PackedVector3Array = cap[1]
		var middle := Vector3.ZERO
		for p in ring:
			middle += p / float(ring.size())
		for i in ring.size():
			var j := (i + 1) % ring.size()
			if cap[2]:
				_tri(st, ring[j], ring[i], middle)
			else:
				_tri(st, ring[i], ring[j], middle)
	st.set_material(material)
	var mi := MeshInstance3D.new()
	mi.name = part
	mi.mesh = st.commit()
	parent.add_child(mi)
	return mi


## A triangle counterclockwise from outside (Godot's front faces are clockwise).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-6:
		return
	n = n.normalized()
	for p: Vector3 in [a, c, b]:
		st.set_normal(n)
		st.add_vertex(p * MM)
