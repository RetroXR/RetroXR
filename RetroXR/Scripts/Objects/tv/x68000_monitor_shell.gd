## X68000MonitorShell -- the Sharp CZ-600DE, the X68000's display monitor in office gray
## (RetroXR-models sharp/x68000/monitor): 15 inches, 349 x 349 x 390 mm.
##
## CommodoreMonitorShell's arrangement (the stand-in built here, or a mod's model on
## `model_levels`), with what this one does otherwise:
##   the inputs    on the ledge under the back: ANALOG RGB (the computer's DA-15, "x68000"), and the
##                 VIDEO and AUDIO phonos (composite, mono). The DIGITAL RGB socket, the television's
##                 and the monitor's outputs, VIDEO CUT, TV CONTROL and the antenna's posts are drawn
##                 only;
##   the bars      two push bars in a dish: red, the mains; gray, analog (in) or digital (out), which
##                 picks the lamp and nothing else: no machine here has a digital lead;
##   the door      over the controls under the screen, down about its lower edge. The knobs behind it
##                 are drawn only: volume and brightness are the remote's and the menu's;
##   the mains     its own cord, out of a notch in the back.
class_name X68000MonitorShell
extends CommodoreMonitorShell

const CABINET := Color8(124, 127, 125)
const SMOOTH := Color8(116, 119, 117)
const PANEL := Color8(139, 138, 129)
const BLACK := Color8(24, 24, 26)
const SEAM := Color8(34, 35, 35)
const METAL := Color8(186, 183, 174)
const RED := Color8(214, 62, 46)
const BAR_GRAY := Color8(104, 101, 91)
const KNOB := Color8(196, 192, 176)
const INK := Color8(18, 18, 19)

const LAMP_GREEN := Color(0.1, 1.0, 0.25)

const HEIGHT := 349.4
const TUBE_CENTER := Vector3(0.0, 200.0, 164.96)
const CORD := Vector3(129.58, 54.29, -190.0)
const DOOR_PIVOT := Vector3(-17.45, 23.7, 180.85)
const POWER_PIVOT := Vector3(155.4, 41.5, 176.58)
const INPUT_PIVOT := Vector3(142.9, 41.5, 178.28)
const SOCKETS := {"RgbAnchor": Vector3(-2.85, 100.55, -169.85), "TvControlAnchor": Vector3(41.9, 68.4, -171.85),
	"DigitalAnchor": Vector3(41.6, 101.1, -170.05), "VideoInAnchor": Vector3(104.4, 104.8, -182.65),
	"AudioInAnchor": Vector3(104.4, 85.8, -182.65), "VideoCutAnchor": Vector3(105.2, 66.0, -182.65),
	"VhfAnchor": Vector3(99.0, 252.9, -192.79)}
## The socket panel's face.
const PANEL_Z := -174.0
## The stand-in's dish is flat: its bars stand this much further out, to show when they are in.
const STAND_OUT := Vector3(0.0, 0.0, 3.4)
## The model's names for what CommodoreMonitorShell drives by its own.
const NAMES := {"DoorPivot": "ControlDoorPivot", "Door": "ControlDoor", "PowerBarPivot": "PowerButtonPivot",
	"PowerBar": "PowerButton"}

## The gray bar: in, analog.
var input_bar: VRButton = null
var analog := true


func _monitor_name() -> String:
	return "Sharp CZ-600DE"


func _height_mm() -> float:
	return HEIGHT


func _tube_center_mm() -> Vector3:
	return TUBE_CENTER


func _tube_scale() -> Vector3:
	return Vector3(0.811, 0.86, 1.0)


func _power_travel() -> float:
	return 0.0025


func _door_open_deg() -> float:
	return 95.0


func _pivots() -> Array:
	return ["ControlDoorPivot", "PowerButtonPivot", "InputBarPivot"]


## The levels are in by now and nothing has been looked for yet: the model's parts take the names the
## base class asks for.
func _place_markers(offset: Vector3) -> void:
	for level: Node3D in levels:
		for part: String in NAMES:
			var node := level.find_child(part, true, false)
			if node != null:
				node.name = NAMES[part]
	super(offset)


func _markers() -> Dictionary:
	# Its speaker is behind the slots low in the back.
	var speaker := Transform3D(Basis(), Vector3(-35.0, 80.0, -120.0))
	return {
		"AmbilightSeat": Transform3D(Basis(Vector3.UP, PI), TUBE_CENTER + Vector3(0, 0, 30)),
		"SpeakerLSeat": speaker,
		"SpeakerRSeat": speaker,
		"PowerCordExit": Transform3D(Basis(), CORD),
	}


## Clear of the bars, the door and the ledge with the sockets.
func _boxes_mm() -> Array:
	return [
		[Vector3(-174.5, 68.0, 68.0), Vector3(174.5, 349.0, 176.0)],
		[Vector3(-174.5, 23.0, 68.0), Vector3(174.5, 68.0, 164.0)],
		[Vector3(-164.0, 130.0, -30.0), Vector3(164.0, 330.0, 68.0)],
		[Vector3(-146.0, 130.0, -190.0), Vector3(146.0, 306.0, -30.0)],
		[Vector3(-150.0, 23.0, -150.0), Vector3(150.0, 130.0, 68.0)],
		[Vector3(-150.0, 0.0, -160.0), Vector3(150.0, 23.0, 164.0)],
	]


func input_layout() -> Array:
	var video := _port_pose("VideoInAnchor", PHONO_PROUD)
	return [{"kind": "x68000", "at": _port_pose("RgbAnchor", 0.0)},
		{"kind": "composite", "at": video, "osd": "VIDEO",
			"poses": [video, _port_pose("AudioInAnchor", PHONO_PROUD), _tucked(video)]}]


## One AUDIO phono: the group's right one is put away.
func _tucked_jacks() -> Array:
	return ["AudioRIn"]


func default_source() -> int:
	return RetroTV.Source.X68000


## The computer draws its text from the first dot of the first line, with no border of its own.
func picture_share(source: int) -> float:
	return 0.94 if source == RetroTV.Source.X68000 else 1.0


func cabinet_control_labels() -> Dictionary:
	return {"InputBarControl": {"label": "ANALOG / DIGITAL"}}


func _build_controls() -> void:
	_lit_lamp.albedo_color = Color(0.2, 0.9, 0.3)
	_lit_lamp.emission = LAMP_GREEN
	var drawn := get_node_or_null("InputBarPivot/InputBar") as MeshInstance3D
	if drawn == null:
		push_warning("[TV] %s: no InputBar" % _monitor_name())
		return
	var button := VRButton.new()
	button.name = "InputBarControl"
	button.transform = global_transform.affine_inverse() * drawn.global_transform
	button.contact_margin = 0.003
	button.depress_depth = _power_travel()
	button.depress_axis = Vector3(0, 0, -1)
	var cap := MeshInstance3D.new()
	cap.name = "ButtonMesh"
	cap.mesh = drawn.mesh
	button.add_child(cap)
	var bounds := cap.mesh.get_aabb()
	button.trigger_radius = bounds.end.z + 0.006
	var shape := BoxShape3D.new()
	shape.size = bounds.size + Vector3.ONE * 0.002
	var collider := CollisionShape3D.new()
	collider.name = "CollisionShape3D"
	collider.shape = shape
	collider.position = bounds.get_center()
	button.add_child(collider)
	add_child(button)
	button.set_button_mesh(cap)
	cap.show()
	drawn.hide()
	button.set_latched_pressed(analog)
	button.button_pressed.connect(func() -> void:
		analog = not analog
		button.set_latched_pressed(analog)
		print("[TV] %s: the gray bar %s" % [_monitor_name(), "in, analog" if analog else "out, digital"]))
	input_bar = button


# ── the stand-in ─────────────────────────────────────────────────────────────

## The front's own surface: bowed both ways.
static func _face(x: float, y: float) -> float:
	return 195.7 - 4.0e-4 * pow(y - 196.0, 2.0) - 4.7e-4 * x * x


## A rounded rectangle's outline (mm), its height off `z_of`: as many points whatever its size, a side's
## and then a corner's by turns.
static func _ring(half: float, y0: float, y1: float, radius: float, z_of: Callable) -> PackedVector3Array:
	var flat := PackedVector2Array()
	var corners := [Vector2(half - radius, y0 + radius), Vector2(half - radius, y1 - radius), Vector2(-half + radius, y1 - radius), Vector2(-half + radius, y0 + radius)]
	for c in 4:
		for i in 7:
			var a := -PI * 0.5 + PI * 0.5 * (float(c) + float(i) / 6.0)
			flat.append((corners[c] as Vector2) + Vector2(cos(a), sin(a)) * radius)
		var from := flat[-1]
		var turn := -PI * 0.5 + PI * 0.5 * float(c + 1)
		var to: Vector2 = (corners[(c + 1) % 4] as Vector2) + Vector2(cos(turn), sin(turn)) * radius
		for i in range(1, 12):
			flat.append(from.lerp(to, float(i) / 12.0))
	var out := PackedVector3Array()
	for p in flat:
		out.append(Vector3(p.x, p.y, z_of.call(p.x, p.y)))
	return out


func _build_stand_in(root: Node3D) -> void:
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	var gray := mat(CABINET, 0.5)
	var smooth := mat(SMOOTH, 0.34)
	var black := mat(BLACK, 0.42)
	var dark := mat(SEAM, 0.7)
	_build_front(body, gray, dark)
	_build_rear(body, gray, dark)
	# The base, set back under both shells, and its feet.
	box(body, "Base", Vector3(-150.0, 5.0, -165.0), Vector3(150.0, 24.0, 158.0), gray)
	for x: float in [-99.0, 99.0]:
		for z: float in [140.0, -140.0]:
			cylinder(body, "Foot", Vector3(x, 2.6, z), 8.6, 5.2, Vector3.UP, black)
	_word(body, "Model", "CZ-600DE", Transform3D(Basis(), Vector3(134.0, 13.5, 158.3)), 0.0042, INK)
	_build_sockets(root, body, black, dark)
	_build_controls_panel(root, body, smooth, black, dark)


func _build_front(body: Node3D, gray: Material, dark: Material) -> void:
	var at := func(z: float) -> Callable:
		return func(_x: float, _y: float) -> float: return z
	var behind := func(by: float) -> Callable:
		return func(x: float, y: float) -> float: return _face(x, y) - by
	AmstradMonitorShell._loft(body, "Front", [
		_ring(174.5, 23.0, 349.2, 20.0, at.call(68.0)),
		_ring(174.5, 23.0, 345.6, 20.0, at.call(166.0)),
		_ring(172.5, 25.0, 343.6, 19.0, behind.call(3.0)),
		_ring(169.5, 28.0, 340.0, 18.0, behind.call(0.0)),
		_ring(150.0, 75.7, 319.1, 12.0, behind.call(0.0)),
		_ring(147.0, 78.7, 316.1, 10.0, behind.call(3.5)),
		_ring(138.6, 95.3, 304.7, 7.0, func(_x: float, _y: float) -> float: return 171.0),
		], gray, true)
	AmstradMonitorShell._loft(body, "Throat", [_ring(138.6, 95.3, 304.7, 7.0, func(_x: float, _y: float) -> float: return 171.0),
		_ring(137.0, 97.0, 303.0, 7.0, func(_x: float, _y: float) -> float: return 135.0)], mat(BLACK, 0.4))
	box(body, "Behind", Vector3(-142.0, 92.0, 128.0), Vector3(142.0, 308.0, 131.0), dark)


func _build_rear(body: Node3D, gray: Material, dark: Material) -> void:
	var at := func(z: float) -> Callable:
		return func(_x: float, _y: float) -> float: return z
	# Behind the joint: a level band, a step, then sides and top that draw in to a bowed back; the lower
	# part stands back over the ledge.
	AmstradMonitorShell._loft(body, "Rear", [
		_ring(141.0, 130.0, 302.0, 15.0, func(x: float, _y: float) -> float: return -195.3 + x * x * 6.6e-4),
		_ring(143.0, 128.0, 306.0, 18.0, at.call(-168.0)),
		_ring(160.5, 128.0, 329.5, 18.0, at.call(8.0)),
		_ring(165.0, 128.0, 337.0, 18.0, at.call(40.0)),
		_ring(173.5, 128.0, 348.4, 18.0, at.call(56.0)),
		_ring(173.5, 128.0, 348.4, 18.0, at.call(68.2))], gray, true)
	AmstradMonitorShell._loft(body, "Lower", [
		_ring(139.0, 22.0, 130.0, 4.0, at.call(PANEL_Z + 14.0)),
		_ring(160.0, 22.0, 130.0, 4.0, at.call(8.0)),
		_ring(173.0, 22.0, 130.0, 4.0, at.call(56.0)),
		_ring(173.0, 22.0, 130.0, 4.0, at.call(68.2))], gray, true)
	# The ledge's two cheeks, right and left of the sockets.
	box(body, "Cheek", Vector3(-139.0, 24.0, -186.0), Vector3(-52.0, 130.0, PANEL_Z), gray)
	box(body, "Cheek", Vector3(118.5, 62.0, -186.0), Vector3(139.0, 130.0, PANEL_Z), gray)
	# Forty-five grooves over the falling top; eleven and fifteen down each side.
	var fall := atan(7.6 / 55.0)
	for i in 45:
		var x := (float(i) - 22.0) * 5.22
		var vent := box(body, "Vent", Vector3(-1.3, -0.5, -42.0), Vector3(1.3, 0.3, 42.0), dark)
		vent.transform = Transform3D(Basis(Vector3.RIGHT, -fall), Vector3(x, 318.6, -78.0) * MM)
	for side: float in [-1.0, 1.0]:
		for row: Array in [[245.0, 11], [104.0, 15]]:
			for i in int(row[1]):
				var slot := box(body, "SideVent", Vector3(-0.5, -1.2, -72.0), Vector3(0.5, 1.2, 72.0), dark)
				slot.transform = Transform3D(Basis(Vector3.UP, side * atan(17.5 / 176.0)),
					Vector3(side * 151.6, float(row[0]) + 5.3 * float(i), -80.0) * MM)
	# The rating label, the empty frame beside it, the vents low at the right.
	box(body, "RatingLabel", Vector3(-51.4, 153.0, -196.3), Vector3(52.0, 218.0, -193.0), mat(INK, 0.4))
	_word(body, "LabelName", "シャープ株式会社", Transform3D(Basis(Vector3.UP, PI), Vector3(-20.0, 160.0, -196.6)), 0.006, Color8(214, 210, 190))
	for i in 12:
		for y: float in [96.0, 69.0]:
			var x := -63.9 - 5.2 * float(i)
			box(body, "LowVent", Vector3(x - 1.4, y - 8.5, -186.3), Vector3(x + 1.4, y + 8.5, -185.5), dark)
	# The antenna's recess.
	box(body, "AntennaPlate", Vector3(71.4, 233.0, -193.6), Vector3(124.9, 292.0, -186.0), mat(BLACK, 0.42))
	for x: float in [106.6, 89.4]:
		cylinder(body, "AntennaPost", Vector3(x, 275.0, -196.0), 4.0, 6.0, Vector3.BACK, mat(RED, 0.4))
	cylinder(body, "VhfSocket", SOCKETS["VhfAnchor"] + Vector3(0, 0, -2.0), 4.6, 8.0, Vector3.BACK, mat(METAL, 0.35, 0.8))
	box(body, "CordNotch", Vector3(116.0, 48.0, -187.0), Vector3(139.0, 62.0, -170.0), mat(BLACK, 0.5))


func _build_sockets(root: Node3D, body: Node3D, black: Material, dark: Material) -> void:
	for anchor: String in SOCKETS:
		empty(root, anchor, SOCKETS[anchor])
	empty(root, "CordExit", CORD)
	# Round the well the DA-15 is sunk in.
	var plate := mat(PANEL, 0.5)
	for piece: Array in [[-51.0, 118.0, 52.0, 88.5], [-51.0, 118.0, 112.6, 121.0], [-51.0, -26.0, 88.5, 112.6], [20.3, 118.0, 88.5, 112.6]]:
		box(body, "SocketPanel", Vector3(piece[0], piece[2], PANEL_Z - 0.2), Vector3(piece[1], piece[3], PANEL_Z + 14.0), plate)
	var metal := mat(METAL, 0.35, 0.8)
	var rgb: Vector3 = SOCKETS["RgbAnchor"]
	box(body, "RgbWell", Vector3(-26.0, 88.5, rgb.z + 4.0), Vector3(20.3, 112.6, rgb.z + 5.0), dark)
	var drawn := MeshInstance3D.new()
	drawn.name = "RgbSocket"
	drawn.mesh = ConnectorShapes.mesh_of(func(s: ConnectorShapes.Sink) -> Dictionary:
		ConnectorShapes.dsub_socket(s, "A", false, -3.6, true)
		return {})["mesh"]
	body.add_child(drawn)
	drawn.transform = Transform3D(Basis(Vector3.UP, PI), rgb * MM)
	# DIGITAL under its cap, TV CONTROL, the plate with its thumb screw.
	var digital: Vector3 = SOCKETS["DigitalAnchor"]
	box(body, "DigitalWell", Vector3(digital.x - 19.0, digital.y - 12.0, PANEL_Z - 0.4), Vector3(digital.x + 19.0, digital.y + 12.0, PANEL_Z), dark)
	box(body, "DigitalCap", Vector3(24.5, 91.5, -176.0), Vector3(58.7, 110.7, PANEL_Z), mat(Color8(120, 112, 100), 0.12))
	var din: Vector3 = SOCKETS["TvControlAnchor"]
	cylinder(body, "TvControl", Vector3(din.x, din.y, PANEL_Z - 0.4), 9.2, 1.2, Vector3.BACK, black, 24)
	box(body, "CoverPlate", Vector3(-28.0, 54.0, PANEL_Z - 1.6), Vector3(23.2, 79.0, PANEL_Z), mat(PANEL, 0.5))
	cylinder(body, "ThumbScrew", Vector3(-4.6, 67.8, PANEL_Z - 5.0), 5.2, 7.5, Vector3.BACK, mat(KNOB, 0.45))
	# The phonos the set does not build, and the VIDEO CUT jack.
	for x: float in [90.4, 76.3]:
		for row: Array in [["VideoOut", 104.8, Color8(222, 178, 52)], ["AudioOut", 85.8, Color8(225, 224, 215)]]:
			cylinder(body, str(row[0]) + "Collar", Vector3(x, row[1], PANEL_Z - 1.0), 4.9, 2.0, Vector3.BACK, mat(row[2], 0.45))
			cylinder(body, row[0], Vector3(x, row[1], PANEL_Z - 4.3), 4.15, 8.6, Vector3.BACK, metal)
			cylinder(body, "Hole", Vector3(x, row[1], PANEL_Z - 8.6), 1.7, 0.2, Vector3.BACK, dark, 12)
	cylinder(body, "VideoCut", Vector3(105.2, 66.0, PANEL_Z - 4.3), 4.4, 8.6, Vector3.BACK, metal)
	cylinder(body, "Hole", Vector3(105.2, 66.0, PANEL_Z - 8.6), 2.0, 0.2, Vector3.BACK, dark, 12)
	var back := Basis(Vector3.UP, PI)
	for row: Array in [["映像", 90.4, 114.6], ["音声", 90.4, 75.6], ["RGB(15P)アナログ", -3.0, 86.0], ["RGB(8P)デジタル", 41.6, 84.4],
			["テレビコントロール", 70.0, 61.0]]:
		_word(body, "Name", row[0], Transform3D(back, Vector3(row[1], row[2], PANEL_Z - 0.6)), 0.0036, INK)
	# Two case screws over the panel.
	for x: float in [79.5, -7.4]:
		cylinder(body, "CaseScrew", Vector3(x, 125.0, PANEL_Z + 3.6), 3.4, 1.0, Vector3.BACK, black, 16)


func _build_controls_panel(root: Node3D, body: Node3D, smooth: Material, black: Material, dark: Material) -> void:
	var chin := func(x: float) -> float: return _face(x, 42.0)
	# The door, bowed as the front is, in one mesh about the pivot's axis.
	var pivot := empty(root, "ControlDoorPivot", DOOR_PIVOT)
	var door := _bowed(pivot, "ControlDoor", [-130.6, 95.7], [23.2, 62.8], [-2.2, 0.8], DOOR_PIVOT, smooth)
	var lie := func(x: float) -> Basis: return Basis(Vector3.UP, atan(2.0 * 4.7e-4 * x))
	_word(door, "Sharp", "SHARP", Transform3D(lie.call(-106.0), Vector3(-106.0, 51.0, chin.call(-106.0) + 1.3) - DOOR_PIVOT), 0.0052, INK)
	_word(door, "Open", "▲", Transform3D(Basis(), Vector3(-17.45, 57.5, chin.call(-17.45) + 1.3) - DOOR_PIVOT), 0.003, INK)
	# Behind it.
	_bowed(body, "ControlPlate", [-126.0, 91.0], [27.0, 59.0], [-1.0, 0.0], Vector3.ZERO, dark)
	for x: float in [-93.3, -75.1, -57.0, -37.4, -19.4, -1.5]:
		cylinder(body, "Knob", Vector3(x, 42.3, chin.call(x) - 3.6), 3.4, 7.4, Vector3.BACK, mat(KNOB, 0.45), 16)
	for x: float in [19.2, 28.2, 37.0, 46.0, 54.9]:
		box(body, "Key", Vector3(x - 3.0, 40.0, chin.call(x) - 5.0), Vector3(x + 3.0, 43.4, chin.call(x) + 0.35), mat(KNOB, 0.45))
	cylinder(body, "Earphone", Vector3(-111.0, 41.1, chin.call(-111.0) - 0.7), 4.4, 1.6, Vector3.BACK, dark, 16)
	# The infrared window; the lamps' panel; the bars' dish.
	var window := box(body, "InfraredWindow", Vector3(-8.4, -5.2, -1.0), Vector3(8.4, 5.2, 0.5), mat(Color8(10, 10, 12), 0.15))
	window.transform = Transform3D(lie.call(-144.6), Vector3(-144.6, 40.9, _face(-144.6, 40.9)) * MM)
	for row: Array in [["31kHz", 106.2, 55.3, 50.5], ["24kHz", 106.2, 46.5, 41.7], ["15kHz", 106.2, 38.1, 33.4],
			["アナログ", 120.6, 55.3, 50.5], ["デジタル", 120.6, 46.5, 41.7], ["電源", 120.6, 38.1, 33.1]]:
		var x := float(row[1])
		_word(body, "Name", row[0], Transform3D(lie.call(x), Vector3(x, row[2], _face(x, row[2]) + 0.4)), 0.0031, INK)
		var power: bool = row[0] == "電源"
		cylinder(body, "PowerLamp" if power else "Lamp", Vector3(x, row[3], _face(x, row[3])), 0.8, 0.9, Vector3.BACK,
			mat(Color8(58, 122, 74), 0.15) if power else black, 12)
	for x: float in [97.0, 130.4]:
		box(body, "LampJoint", Vector3(x - 0.3, 23.6, _face(x, 42.0) - 1.6), Vector3(x + 0.3, 63.0, _face(x, 42.0) + 0.15), dark)
	for row: Array in [["アナログ/デジタル", 141.5, 56.0], ["主電源", 156.5, 60.5]]:
		_word(body, "Name", row[0], Transform3D(lie.call(row[1]), Vector3(row[1], row[2], _face(row[1], row[2]) + 0.5)), 0.0026, INK)
	var dish := box(body, "Dish", Vector3(-15.0, -8.1, -0.6), Vector3(15.0, 8.1, 0.25), dark)
	dish.transform = Transform3D(lie.call(150.6), Vector3(150.6, 41.5, _face(150.6, 41.5)) * MM)
	box(empty(root, "PowerButtonPivot", POWER_PIVOT + STAND_OUT), "PowerButton", Vector3(-1.7, -6.7, -9.0), Vector3(1.7, 6.7, 0.0), mat(RED, 0.4))
	box(empty(root, "InputBarPivot", INPUT_PIVOT + STAND_OUT), "InputBar", Vector3(-1.3, -6.7, -9.0), Vector3(1.3, 6.7, 0.0), mat(BAR_GRAY, 0.42))


## A strip of the chin, bowed with it: across, up, and from and to how far off its face (mm), about `from`.
static func _bowed(parent: Node3D, part: String, across: Array, up: Array, off: Array, from: Vector3, material: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var a := Vector3(lerpf(across[0], across[1], float(i) / 8.0), 0.0, 0.0)
		var b := Vector3(lerpf(across[0], across[1], float(i + 1) / 8.0), 0.0, 0.0)
		a.z = _face(a.x, 42.0)
		b.z = _face(b.x, 42.0)
		var piece := BoxMesh.new()
		piece.size = Vector3(a.distance_to(b), float(up[1]) - float(up[0]), float(off[1]) - float(off[0])) * MM
		var at := (a + b) * 0.5 + Vector3(0.0, (float(up[0]) + float(up[1])) * 0.5, (float(off[0]) + float(off[1])) * 0.5)
		st.append_from(piece, 0, Transform3D(Basis(Vector3.UP, -atan2(b.z - a.z, b.x - a.x)), (at - from) * MM))
	st.set_material(material)
	var strip := MeshInstance3D.new()
	strip.name = part
	strip.mesh = st.commit()
	parent.add_child(strip)
	return strip


static func _word(parent: Node3D, part: String, text: String, at: Transform3D, height: float, ink := INK) -> void:
	AtariStMonitorShell._print(parent, part, text, at.origin, height, ink, at.basis)
