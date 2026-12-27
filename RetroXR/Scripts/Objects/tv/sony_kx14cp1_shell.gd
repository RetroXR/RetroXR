## SonyKx14cp1Shell -- the Sony KX-14CP1, the monitor sold beside the Hit Bit MSX computers in
## Europe (RetroXR-models sony/msx/monitor): a 14-inch Trinitron, 385 x 342 x 434 mm, its front
## leaning back 7.8 degrees over a black foot.
##
## CommodoreMonitorShell's arrangement (the stand-in built here, or a mod's model on
## `model_levels`), with what this one does otherwise:
##   the inputs    all in a deep dark well in the right side: SCART (RGB and its sound), and the
##                 VIDEO and AUDIO phonos (composite, mono). The BNC (the same input as the VIDEO
##                 phono) and the 8-pin DIGITAL block are drawn only: no machine here has a lead;
##   the keys      a column beside the screen: POWER, RGB/RVB and VIDEO. The two lower ones pick
##                 the input, and the lamp beside the one that shows is lit: ANALOG or VIDEO. The
##                 DIGITAL lamp never is;
##   the knobs     seven in the well's ceiling, turning about X: VolumeKnob the set's volume,
##                 BrightnessKnob the options panel's brightness, the rest turn only; three
##                 slides that only move;
##   the mains     its own cord, out of a notch in the foot's back.
class_name SonyKx14cp1Shell
extends CommodoreMonitorShell

const CABINET := Color8(203, 199, 188)
const KEYS := Color8(188, 186, 168)
const FRAME := Color8(92, 92, 94)
const PANEL := Color8(66, 63, 57)
const BLACK := Color8(15, 15, 15)
const FOOT := Color8(52, 51, 47)
const LAMP := Color8(38, 36, 34)
const LAMP_AMBER := Color(1.0, 0.55, 0.08)
const OLIVE := Color8(126, 113, 70)
const NICKEL := Color8(222, 220, 214)

const HEIGHT := 342.0
const LEAN := 7.8
const TUBE_CENTER := Vector3(-12.3, 197.73, 170.79)
## Half the picture's opening.
const PICTURE := Vector2(136.8, 97.4)
## The front face's own plane, at the picture's height.
const FACE_Z := 197.3
## The columns beside the screen stand this far behind it: the face is curved across.
const COLUMN_BACK := -19.5
## The opening in the face: [left, right, foot, top].
const OPENING := [-171.9, 148.1, 79.5, 316.6]
const HALF_W := 192.5
## The cover behind the face: its half width, its foot and its top, its back.
const COVER := [175.0, 44.0, 322.0, -217.0]
## The well in the right side: its floor's X, then Z from the front to the back, then Y.
const WELL := [144.0, 21.0, -142.6, 68.0, 170.0]
## The plate the phonos and the BNC stand on, so a phono's zone is the model's (PHONO_PROUD off
## its tip) and the game's own jack (TvInputKinds.RCA_PROUD) reaches the plate.
const PLATE_X := 153.4
const PRESS := Vector3(-0.202, -0.134, -0.970)
const BUTTONS := {"PowerButton": Vector3(169.8, 276.25, 169.594), "RgbButton": Vector3(177.35, 246.55, 172.142),
	"VideoButton": Vector3(177.15, 231.55, 174.25)}
const KNOBS := {"VolumeKnob": Vector3(172.108, 153.823, 3.7755), "ContrastKnob": Vector3(171.407, 153.823, -15.6118),
	"BrightnessKnob": Vector3(170.705, 153.823, -34.9991), "ColorKnob": Vector3(170.004, 153.823, -54.3864),
	"HueKnob": Vector3(169.309, 153.823, -73.5738), "HCentKnob": Vector3(168.622, 153.823, -92.5614),
	"VSizeKnob": Vector3(167.95, 153.823, -111.149)}
## The slides' middles, and how far each goes along Z.
const SWITCHES := {"IntensitySwitch": [Vector3(146.752, 120.335, -46.3733), 3.1],
	"RgbSwitch": [Vector3(145.399, 120.235, -83.7988), 6.8], "NtscSwitch": [Vector3(144.318, 120.585, -113.554), -3.2]}
const SOCKETS := {"ScartAnchor": Vector3(147.268, 86.9179, -103.362), "DigitalAnchor": Vector3(155.325, 86.8019, -43.9143),
	"BncAnchor": Vector3(164.614, 118.914, 1.4129), "VideoInAnchor": Vector3(156.448, 102.796, 1.7166),
	"AudioInAnchor": Vector3(156.693, 85.5977, 1.7166)}
const CORD := Vector3(-122.0, 9.7, -195.356)
## The lamps by what lights them.
const LAMPS := {"LampAnalog": RetroTV.Source.SCART, "LampDigital": -1, "LampVideo": RetroTV.Source.COMPOSITE_1}

## RGB/RVB and VIDEO, by the part's name.
var keys: Dictionary = {}
var _amber: StandardMaterial3D = null
## The source the lamps were last set for, or -1 for all dark.
var _lamp_source := -2


func _monitor_name() -> String:
	return "Sony KX-14CP1"


func _height_mm() -> float:
	return HEIGHT


func _tube_center_mm() -> Vector3:
	return TUBE_CENTER


func _tube_lean_deg() -> float:
	return LEAN


func _tube_scale() -> Vector3:
	return Vector3(0.79, 0.79, 1.0)


func _power_travel() -> float:
	return 0.0025


func _pivots() -> Array:
	var out: Array = []
	for part: String in BUTTONS.keys() + KNOBS.keys() + SWITCHES.keys():
		out.append(part + "Pivot")
	return out


func _markers() -> Dictionary:
	var lean := Basis(Vector3.RIGHT, -deg_to_rad(LEAN))
	# The one speaker, behind the slots in the foot's front.
	var speaker := Vector3(0.0, 24.0, 205.0)
	return {
		"AmbilightSeat": Transform3D(Basis(Vector3.UP, PI), TUBE_CENTER + lean * Vector3(0, 0, 30)),
		"SpeakerLSeat": Transform3D(Basis(), speaker),
		"SpeakerRSeat": Transform3D(Basis(), speaker),
		"PowerCordExit": Transform3D(Basis(), CORD),
	}


## Clear of the well in the right side and of the keys beside the screen.
func _boxes_mm() -> Array:
	return [
		[Vector3(-HALF_W, 44.0, 60.0), Vector3(150.0, HEIGHT, FACE_Z)],
		[Vector3(150.0, 44.0, 60.0), Vector3(HALF_W, HEIGHT, 160.0)],
		[Vector3(-COVER[0], COVER[1], COVER[3]), Vector3(WELL[0] - 2.0, COVER[2], 60.0)],
		[Vector3(WELL[0] - 2.0, WELL[4] + 4.0, COVER[3]), Vector3(COVER[0], COVER[2], 60.0)],
		[Vector3(-152.0, 0.0, -185.0), Vector3(152.0, 44.0, 205.0)],
	]


## A socket in the right side: +Z out of it, +Y up. Its anchor gives the place alone (the
## model's anchors look out of their sockets, the Commodores' into theirs).
func _side_pose(anchor_name: String, proud: float) -> Transform3D:
	var pose := _port_pose(anchor_name, 0.0)
	pose.basis = Basis(Vector3.UP, PI * 0.5)
	pose.origin.x += proud
	return pose


func input_layout() -> Array:
	var video := _side_pose("VideoInAnchor", PHONO_PROUD)
	return [{"kind": "composite", "at": video, "osd": "VIDEO",
			"poses": [video, _side_pose("AudioInAnchor", PHONO_PROUD), _tucked(video)]},
		{"kind": "scart", "at": _side_pose("ScartAnchor", 0.0)}]


## One AUDIO phono: the group's right one is put away.
func _tucked_jacks() -> Array:
	return ["AudioRIn"]


func default_source() -> int:
	return RetroTV.Source.SCART


func cabinet_control_labels() -> Dictionary:
	return {
		"IntensitySwitchControl": {"label": "INTENSITY", "positions": ["1", "2"]},
		"RgbSwitchControl": {"label": "RGB/RVB", "positions": ["1", "2"]},
		"NtscSwitchControl": {"label": "NTSC", "positions": ["AUTO", "NTSC 3.58"]},
		"HCentKnobControl": {"label": "H CENT"},
		"VSizeKnobControl": {"label": "V SIZE"},
	}


func _build_controls() -> void:
	if power_button != null:
		power_button.depress_axis = power_button.basis.inverse() * PRESS.normalized()
	_key("RgbButton", RetroTV.Source.SCART)
	_key("VideoButton", RetroTV.Source.COMPOSITE_1)
	for part: String in KNOBS:
		_side_knob(part + "Pivot", Vector3(0.017, 0.017, 0.020))
	_wire_knobs("VolumeKnob", "BrightnessKnob")
	for part: String in SWITCHES:
		var throw := float(SWITCHES[part][1])
		_slider(part + "Pivot", Vector3(0, 0, signf(throw)), absf(throw) * MM, 2)
	# A model draws its own SCART socket: the set's would be a second one over it.
	var scart := _tv.get_node_or_null("ScartIn/ScartSocket") as Node3D
	if scart != null and not is_stand_in():
		scart.hide()


## RGB/RVB or VIDEO: a key that springs back and puts the set on `source`.
func _key(part: String, source: int) -> void:
	var drawn := get_node_or_null("%sPivot/%s" % [part, part]) as MeshInstance3D
	if drawn == null:
		push_warning("[TV] %s: no %s; that input is the menu's and the remote's only" % [_monitor_name(), part])
		return
	var button := VRButton.new()
	button.name = part + "Control"
	button.transform = global_transform.affine_inverse() * drawn.global_transform
	button.contact_margin = 0.003
	button.depress_depth = 0.0015
	button.depress_axis = button.basis.inverse() * PRESS.normalized()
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
	cap.show()          # it hides whatever was named ButtonMesh, which is this
	drawn.hide()
	button.button_pressed.connect(func() -> void:
		print("[TV] %s: %s pressed -> %s" % [_monitor_name(), part, TvInputKinds.osd_name(source)])
		_tv.set_source(source as RetroTV.Source))
	keys[part] = button


func _process(delta: float) -> void:
	super._process(delta)
	if _tv == null:
		return
	var showing := int(_tv.current_source) if _tv.is_on() else -1
	if showing != _lamp_source:
		_lamp_source = showing
		_light_lamps(showing)
	var knob := knobs.get("VolumeKnob") as VRKnob
	if knob != null and not knob.is_held() and not is_equal_approx(knob.value, _tv.audio().volume()):
		knob.set_value_no_signal(_tv.audio().volume())


func _light_lamps(source: int) -> void:
	if _amber == null:
		_amber = StandardMaterial3D.new()
		_amber.albedo_color = Color(0.9, 0.5, 0.1)
		_amber.emission_enabled = true
		_amber.emission = LAMP_AMBER
		_amber.emission_energy_multiplier = 3.0
	for part: String in LAMPS:
		var lit := source >= 0 and int(LAMPS[part]) == source
		for level: Node3D in levels:
			for lamp: Node in level.find_children(part, "MeshInstance3D", true, false):
				(lamp as MeshInstance3D).material_override = _amber if lit else null


## Which lamp is lit, or "" (tests).
func lit_lamp() -> String:
	for part: String in LAMPS:
		var lamp := _part(part) as MeshInstance3D
		if lamp != null and lamp.material_override != null:
			return part
	return ""


# ── the stand-in ─────────────────────────────────────────────────────────────

func _build_stand_in(root: Node3D) -> void:
	var cabinet := mat(CABINET, 0.5)
	var black := mat(BLACK, 0.5)
	var panel := mat(PANEL, 0.55)
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	_build_cover(body, cabinet, panel)
	_build_face(body, cabinet, black)
	# The foot, its front leaning with the face's foot; the speaker's grooves across it.
	box(body, "Foot", Vector3(-152.0, 6.0, -190.0), Vector3(152.0, COVER[1], 205.0), mat(FOOT, 0.6))
	for i in 7:
		var y := 11.0 + 4.4 * float(i)
		box(body, "Groove", Vector3(-120.0, y, 205.0), Vector3(120.0, y + 1.8, 205.3), black)
	for x: float in [-130.0, 130.0]:
		for z: float in [-165.0, 180.0]:
			cylinder(body, "Rubber", Vector3(x, 3.0, z), 9.0, 6.0, Vector3.UP, black)
	box(body, "CordNotch", Vector3(CORD.x - 8.0, 6.2, -190.4), Vector3(CORD.x + 8.0, 18.0, -190.0), black)
	cylinder(body, "CordGrip", Vector3(CORD.x, CORD.y, -192.7), 4.6, 5.4, Vector3.BACK, black)
	empty(root, "CordExit", CORD)
	_build_well(root, body, panel, black)
	_build_moving(root)


## The cover behind the face, open in its right side for the well; the vents on its back.
func _build_cover(body: Node3D, cabinet: Material, panel: Material) -> void:
	var w := float(COVER[0])
	var foot := float(COVER[1])
	var top := float(COVER[2])
	var back := float(COVER[3])
	var front := 138.0
	box(body, "Cover", Vector3(-w, foot, back), Vector3(WELL[0], top, front), cabinet)
	box(body, "CoverOver", Vector3(WELL[0], WELL[4], back), Vector3(w, top, front), cabinet)
	box(body, "CoverUnder", Vector3(WELL[0], foot, back), Vector3(w, WELL[3], front), cabinet)
	box(body, "CoverFront", Vector3(WELL[0], WELL[3], WELL[1]), Vector3(w, WELL[4], front), cabinet)
	box(body, "CoverBack", Vector3(WELL[0], WELL[3], back), Vector3(w, WELL[4], WELL[2]), cabinet)
	# The well's lining: the floor and four thin walls just inside it.
	var x := float(WELL[0])
	var z1 := float(WELL[1])
	var z0 := float(WELL[2])
	var y0 := float(WELL[3])
	var y1 := float(WELL[4])
	box(body, "WellFloor", Vector3(x, y0, z0), Vector3(x + 0.1, y1, z1), panel)
	box(body, "WellFoot", Vector3(x + 0.1, y0, z0), Vector3(w - 0.3, y0 + 0.4, z1), panel)
	box(body, "WellTop", Vector3(x + 0.1, y1 - 0.4, z0), Vector3(w - 0.3, y1, z1), panel)
	box(body, "WellFront", Vector3(x + 0.1, y0 + 0.4, z1 - 0.4), Vector3(w - 0.3, y1 - 0.4, z1), panel)
	box(body, "WellBack", Vector3(x + 0.1, y0 + 0.4, z0), Vector3(w - 0.3, y1 - 0.4, z0 + 0.4), panel)
	var dark := mat(PANEL.darkened(0.5), 0.7)
	for row in 4:
		for i in 27:
			var vx := (float(i) - 13.0) * 9.0
			var vy := 170.0 + 34.0 * float(row)
			box(body, "Vent", Vector3(vx - 1.4, vy - 13.0, back - 0.3), Vector3(vx + 1.4, vy + 13.0, back), dark)
	AtariStMonitorShell._print(body, "BackName", "SONY", Vector3(0.0, 112.0, back - 0.4), 0.022, CABINET.darkened(0.25), Basis(Vector3.UP, PI))


## The leaning front: the case round the opening, the columns beside it set back, the gray frame
## and the black border in to the glass, the lamps and the words.
func _build_face(body: Node3D, cabinet: Material, black: Material) -> void:
	var face := Node3D.new()
	face.name = "Front"
	face.transform = Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(LEAN)), Vector3(0.0, TUBE_CENTER.y, FACE_Z) * MM)
	body.add_child(face)
	var left := float(OPENING[0])
	var right := float(OPENING[1])
	var lo := float(OPENING[2]) - TUBE_CENTER.y
	var hi := float(OPENING[3]) - TUBE_CENTER.y
	var bottom := 43.0 - TUBE_CENTER.y
	var top := HEIGHT - TUBE_CENTER.y + 3.0
	var deep := -82.0
	box(face, "CaseTop", Vector3(left - 8.0, hi, deep), Vector3(right + 4.0, top, 0.0), cabinet)
	box(face, "CaseBottom", Vector3(left - 8.0, bottom, deep), Vector3(right + 4.0, lo, 0.0), cabinet)
	box(face, "CaseLeft", Vector3(left - 8.0, lo, deep), Vector3(left, hi, 0.0), cabinet)
	box(face, "CaseRight", Vector3(right, lo, deep), Vector3(right + 4.0, hi, 0.0), cabinet)
	box(face, "ColumnLeft", Vector3(-HALF_W, bottom, deep), Vector3(left - 8.0, top - 4.0, COLUMN_BACK), cabinet)
	box(face, "ColumnRight", Vector3(right + 4.0, bottom, deep), Vector3(HALF_W, top - 4.0, COLUMN_BACK), cabinet)
	var frame := mat(FRAME, 0.34, 0.45)
	_ring(face, "Frame", Vector2(left, lo), Vector2(right, hi), 7.0, -26.0, -3.0, frame)
	_ring(face, "Border", Vector2(left + 7.0, lo + 7.0), Vector2(right - 7.0, hi - 7.0), 6.0, -30.0, -12.0, black)
	# ... and on in to the picture's edge, over what the tube has beyond it.
	var picture := Vector2(TUBE_CENTER.x, (FACE_Z - TUBE_CENTER.z) * sin(deg_to_rad(LEAN)))
	_bars(face, "Mask", Vector2(left + 13.0, lo + 13.0), Vector2(right - 13.0, hi - 13.0), picture - PICTURE, picture + PICTURE, -30.0, -20.0, black)
	# Behind the tube's round corners.
	box(face, "Behind", Vector3(left + 13.0, lo + 13.0, -42.0), Vector3(right - 13.0, hi - 13.0, -36.0), black)
	var lamp := mat(LAMP, 0.2)
	for row: Array in [["LampAnalog", 250.8], ["LampDigital", 243.8], ["LampVideo", 232.1]]:
		var y := float(row[1]) - TUBE_CENTER.y
		box(face, row[0], Vector3(159.5, y - 1.1, COLUMN_BACK), Vector3(164.3, y + 1.1, COLUMN_BACK + 0.4), lamp)
	var ink := Color8(40, 40, 38)
	for row: Array in [["POWER", 170.0, 290.0], ["RGB/RVB", 171.0, 256.5], ["VIDEO", 171.0, 224.5]]:
		AtariStMonitorShell._print(face, "Name" + str(row[0]).replace("/", ""), row[0],
			Vector3(row[1], float(row[2]) - TUBE_CENTER.y, COLUMN_BACK + 0.3), 0.0034, ink)
	box(face, "EmblemPlate", Vector3(-34.0, bottom + 9.0, 0.0), Vector3(10.0, bottom + 21.0, 0.6), black)
	AtariStMonitorShell._print(face, "Emblem", "SONY", Vector3(-12.0, bottom + 15.0, 0.9), 0.010, NICKEL)
	AtariStMonitorShell._print(face, "Model", "KX-14CP1", Vector3(118.0, bottom + 15.0, 0.3), 0.0045, ink)


## Four bars round a rectangle, `wide` in from its edge.
static func _ring(parent: Node3D, part: String, lo: Vector2, hi: Vector2, wide: float, z0: float, z1: float,
		material: Material) -> void:
	_bars(parent, part, lo, hi, lo + Vector2.ONE * wide, hi - Vector2.ONE * wide, z0, z1, material)


## Four bars filling a rectangle from its edge (`lo` to `hi`) in to an opening (`in_lo` to `in_hi`).
static func _bars(parent: Node3D, part: String, lo: Vector2, hi: Vector2, in_lo: Vector2, in_hi: Vector2, z0: float, z1: float,
		material: Material) -> void:
	box(parent, part + "Top", Vector3(lo.x, in_hi.y, z0), Vector3(hi.x, hi.y, z1), material)
	box(parent, part + "Bottom", Vector3(lo.x, lo.y, z0), Vector3(hi.x, in_lo.y, z1), material)
	box(parent, part + "Left", Vector3(lo.x, in_lo.y, z0), Vector3(in_lo.x, in_hi.y, z1), material)
	box(parent, part + "Right", Vector3(in_hi.x, in_lo.y, z0), Vector3(hi.x, in_hi.y, z1), material)


## What stands in the well: the phonos' plate with the BNC (the phonos and the SCART are the set's
## own), the DIGITAL block, the words.
func _build_well(root: Node3D, body: Node3D, panel: Material, black: Material) -> void:
	var floor_x := float(WELL[0]) + 0.1
	var nickel := mat(NICKEL, 0.27, 0.8)
	box(body, "Plate", Vector3(floor_x, 76.0, -11.0), Vector3(PLATE_X, 128.0, 14.0), black)
	var bnc: Vector3 = SOCKETS["BncAnchor"]
	cylinder(body, "Bnc", Vector3((PLATE_X + bnc.x) * 0.5, bnc.y, bnc.z), 4.8, bnc.x - PLATE_X, Vector3.RIGHT, nickel)
	cylinder(body, "BncInsulator", Vector3(bnc.x - 0.3, bnc.y, bnc.z), 3.4, 1.0, Vector3.RIGHT, mat(KEYS, 0.5))
	var digital: Vector3 = SOCKETS["DigitalAnchor"]
	box(body, "Digital", Vector3(floor_x, digital.y - 5.0, digital.z - 13.0), Vector3(digital.x, digital.y + 5.0, digital.z + 13.0), mat(OLIVE, 0.5))
	for i in 4:
		for row: float in [-2.2, 2.2]:
			var z := digital.z + (float(i) - 1.5) * 5.0
			box(body, "Contact", Vector3(digital.x, digital.y + row - 0.6, z - 0.9), Vector3(digital.x + 0.2, digital.y + row + 0.6, z + 0.9), nickel)
	for anchor_name: String in SOCKETS:
		var anchor := empty(root, anchor_name, SOCKETS[anchor_name])
		anchor.basis = Basis(Vector3.UP, PI * 0.5)
	var out := Basis(Vector3.UP, PI * 0.5)
	var ink := Color8(225, 223, 215)
	for row: Array in [["VIDEO IN", 111.0, -20.0], ["AUDIO IN", 85.6, -20.0], ["DIGITAL", 98.0, digital.z],
			["ANALOG RGB/RVB", 104.0, -103.4]]:
		AtariStMonitorShell._print(body, "Name", row[0], Vector3(floor_x + 0.3, row[1], row[2]), 0.0034, ink, out)
	for part: String in KNOBS:
		var at: Vector3 = KNOBS[part]
		AtariStMonitorShell._print(body, part + "Name", part.trim_suffix("Knob").to_upper().replace("HCENT", "H CENT").replace("VSIZE", "V SIZE"),
			Vector3(floor_x + 0.3, at.y - 13.0, at.z), 0.0026, ink, out)


func _build_moving(root: Node3D) -> void:
	var lean := Basis(Vector3.RIGHT, -deg_to_rad(LEAN))
	var key := mat(KEYS, 0.45)
	for part: String in BUTTONS:
		var pivot := empty(root, part + "Pivot", BUTTONS[part])
		pivot.basis = lean
		var half := Vector2(9.0, 5.0) if part == "PowerButton" else Vector2(8.8, 3.0)
		box(pivot, part, Vector3(-half.x, -half.y, -6.0), Vector3(half.x, half.y, 0.0), key)
	var black := mat(BLACK, 0.5)
	for part: String in KNOBS:
		var pivot := empty(root, part + "Pivot", KNOBS[part])
		var stem: float = pivot.position.x / MM - float(WELL[0]) - 0.1
		var cap := cylinder(pivot, part, Vector3(-stem * 0.5, 0.0, 0.0), 7.5, stem, Vector3.RIGHT, black, 20)
		# A pointer on its end (the cylinder's -Y is +X here), so a turn shows.
		box(cap, "Mark", Vector3(-0.5, -stem * 0.5 - 0.3, 1.5), Vector3(0.5, -stem * 0.5, 6.5), mat(CABINET, 0.5))
	for part: String in SWITCHES:
		var pivot := empty(root, part + "Pivot", SWITCHES[part][0])
		box(pivot, part, Vector3(-1.5, -2.5, -2.0), Vector3(3.0, 2.5, 2.0), key)
