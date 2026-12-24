## AtariStMonitorShell -- Atari's two monitors for the ST (RetroXR-models atari/520st/
## monitor-sm124 and monitor-sc1224): the SM124, 12 inches, black and white, 325 x 280 x 308 mm;
## the SC1224, 12 inches, color, 327 x 290 x 367 mm.
##
## CommodoreMonitorShell's arrangement (the stand-in built here, or a mod's model on
## `model_levels`), with what these two do otherwise:
##   the input     one, the computer's cable (TvInputKinds "atari_st": picture and sound in one
##                 plug), into the back where the real lead comes out (CordExit);
##   the knobs     three ribbed ones in the right side, turning about X: BrightnessKnob the
##                 options panel's brightness, ContrastKnob turns only, VolumeKnob the set's
##                 volume. On/Volume clicks at the start of its turn: at the end stop the set is
##                 off, off it on. There is no other power switch;
##   the lamp      green;
##   the mains     a C14 inlet, for a C13 kettle lead.
##
## The SM124 is what makes an ST monochrome (is_monochrome): the computer reads which monitor is
## on its cable as it starts (RetroSystem.atari_st_monitor).
class_name AtariStMonitorShell
extends CommodoreMonitorShell

const GRAY := Color8(190, 189, 178)
const BLACK := Color8(22, 22, 23)
const LAMP := Color8(44, 60, 44)
const LAMP_GREEN := Color(0.12, 1.0, 0.22)
## Below this the volume knob has clicked off.
const OFF_BELOW := 0.02
## Where the click leaves the volume on a set whose last volume is not known.
const FIRST_VOLUME := 0.4
const KNOBS := ["BrightnessKnobPivot", "ContrastKnobPivot", "VolumeKnobPivot"]

## The two, in the GLB's frame (mm): the cabinet's size; `front` is the bezel's own plane in the
## middle and `head` where the wide front part ends; `box` the narrower rear [half width, foot,
## top, back]; `base` the foot under it [half width, back]; `opening` the screen's [half width,
## foot, top]; the picture's middle, lean and share of the stock tube; the knobs; the lead and
## the inlet; the marks; the speaker in the left side.
const DATA := {
	"sm124": {"name": "Atari SM124", "size": Vector3(325.0, 279.88, 307.665), "front": 148.0, "head": 36.0,
		"box": [136.0, 48.0, 265.0, -150.0], "base": [128.0, -118.0], "opening": [120.5, 64.3, 237.8],
		"tube": Vector3(0.0, 151.7, 125.974), "lean": 6.0, "scale": Vector3(0.67, 0.7, 1.0),
		"knobs": [Vector3(148.4, 133.4, 35.4), Vector3(148.4, 96.3, 37.9), Vector3(148.4, 59.3, 41.2)], "knob_r": 12.7,
		"lead": Vector3(12.4, 50.0, -125.603), "inlet": Vector3(62.8, 50.4, -122.141), "bay": [94.0, 90.0],
		"lamp": Vector3(105.7, 44.1, 0.0), "title": "SM124", "speaker": Vector3(-150.0, 166.0, -62.0)},
	"sc1224": {"name": "Atari SC1224", "size": Vector3(327.0, 289.93, 366.871), "front": 176.0, "head": 52.0,
		"box": [139.0, 52.0, 277.0, -181.0], "base": [128.0, -142.0], "opening": [119.7, 68.75, 247.75],
		"tube": Vector3(0.0, 158.0, 155.671), "lean": 4.0, "scale": Vector3(0.67, 0.71, 1.0),
		"knobs": [Vector3(150.5, 113.65, 56.15), Vector3(150.5, 84.0, 58.2), Vector3(150.5, 54.9, 60.0)], "knob_r": 11.75,
		"lead": Vector3(-5.05, 48.5, -149.475), "inlet": Vector3(50.25, 44.95, -146.292), "bay": [90.0, 62.0],
		"lamp": Vector3(104.5, 45.4, 0.0), "title": "SC1224", "speaker": Vector3(-150.0, 157.0, -90.0)},
}

## "sm124" or "sc1224".
@export var kind := "sm124"

var _d: Dictionary = {}
## The volume it was at when it clicked off.
var _kept_volume := FIRST_VOLUME


func _ready() -> void:
	_d = DATA.get(kind, DATA["sm124"])
	super._ready()
	_lit_lamp.albedo_color = Color(0.2, 0.9, 0.3)
	_lit_lamp.emission = LAMP_GREEN


func is_monochrome() -> bool:
	return kind == "sm124"


func takes_kettle_lead() -> bool:
	return true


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


func _pivots() -> Array:
	return KNOBS


func _markers() -> Dictionary:
	var tube := _tube_center_mm()
	var lean := Basis(Vector3.RIGHT, -deg_to_rad(_tube_lean_deg()))
	var speaker: Vector3 = _d["speaker"]
	return {
		"AmbilightSeat": Transform3D(Basis(Vector3.UP, PI), tube + lean * Vector3(0, 0, 30)),
		# The one speaker, in the left side: both of the set's channels come out of it.
		"SpeakerLSeat": Transform3D(Basis(), speaker),
		"SpeakerRSeat": Transform3D(Basis(), speaker),
		"PowerCordExit": Transform3D(Basis(), _d["inlet"]),
	}


## Clear of the bay in the back and of the knobs in the right side's step.
func _boxes_mm() -> Array:
	var size: Vector3 = _d["size"]
	var half := size.x * 0.5
	var box_: Array = _d["box"]
	var base: Array = _d["base"]
	return [
		[Vector3(-half, 24.0, _d["head"]), Vector3(half, size.y, size.z * 0.5)],
		[Vector3(-box_[0], box_[1], base[1] + 20.0), Vector3(box_[0], box_[2], _d["head"])],
		[Vector3(-box_[0], _d["bay"][1], box_[3]), Vector3(box_[0], box_[2], base[1] + 20.0)],
		[Vector3(-base[0], 0.0, base[1] + 20.0), Vector3(base[0], box_[1], size.z * 0.5 - 14.0)],
	]


## The computer's cable alone, its zone +Y down as the computer's is (either end of the cable
## goes in either).
func input_layout() -> Array:
	var pose := _port_pose("CordExit", 0.0)
	pose.basis = pose.basis * Basis(Vector3.BACK, PI)
	return [{"kind": "atari_st", "at": pose}]


func default_source() -> int:
	return RetroTV.Source.ATARI_ST


func cabinet_control_labels() -> Dictionary:
	return {}


## On/Volume is the power switch: nothing to build here.
func _build_power(_travel := 0.0) -> void:
	pass


func _build_controls() -> void:
	for pivot_name: String in KNOBS:
		var pivot := get_node_or_null(pivot_name) as Node3D
		if pivot == null:
			continue
		# The knobs turn about X, a VRKnob its target about Z: the target is an axle with its Z
		# out of the side, the pivot riding on it.
		var axle := Node3D.new()
		axle.name = pivot_name.trim_suffix("Pivot") + "Axle"
		add_child(axle)
		axle.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), pivot.position)
		var turner := Node3D.new()
		turner.name = "Turner"
		axle.add_child(turner)
		pivot.reparent(turner, true)
		var knob := _knob(pivot_name, turner, false, axle.position)
		knob.transform = axle.transform
		knob.follow_roll = true
		knob.engage_radius = 0.02
		var shape := (knob.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
		shape.size = Vector3(0.027, 0.027, 0.026)
	_wire_knobs("", "BrightnessKnob")
	var volume := knobs.get("VolumeKnob") as VRKnob
	if volume != null:
		_volume_seen = _tv.audio().volume()
		volume.set_value_no_signal(_volume_seen if _tv.is_switched_on() else 0.0)
		volume.value_changed.connect(_turn_on_volume)


func _turn_on_volume(value: float) -> void:
	if value < OFF_BELOW:
		if _tv.is_switched_on():
			_kept_volume = maxf(_tv.audio().volume(), 0.05)
			print("[TV] %s: On/Volume clicks off" % _monitor_name())
			_tv.set_power(false)
		return
	if not _tv.is_switched_on():
		print("[TV] %s: On/Volume clicks on" % _monitor_name())
		_tv.set_power(true)
	_turn_volume(value)


func _process(delta: float) -> void:
	super._process(delta)
	# Switched by the remote, the menu or a peer: the knob stands where it says.
	var knob := knobs.get("VolumeKnob") as VRKnob
	if knob == null or _tv == null:
		return
	var on := _tv.is_switched_on()
	if not on and knob.value >= OFF_BELOW and not knob.is_held():
		_kept_volume = maxf(_tv.audio().volume(), 0.05)
		knob.set_value_no_signal(0.0)
	elif on and not knob.is_held() and not is_equal_approx(knob.value, _tv.audio().volume()):
		knob.set_value_no_signal(maxf(_tv.audio().volume(), OFF_BELOW))


# ── the stand-in ─────────────────────────────────────────────────────────────

func _build_stand_in(root: Node3D) -> void:
	var size: Vector3 = _d["size"]
	var half := size.x * 0.5
	var gray := mat(GRAY, 0.6)
	var black := mat(BLACK, 0.5)
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	var box_: Array = _d["box"]
	var base: Array = _d["base"]
	var head := float(_d["head"])
	var front := float(_d["front"])
	var bay: Array = _d["bay"]
	var tube := _tube_center_mm()
	# The narrower box behind, open at its back over the leads; the foot.
	box(body, "Box", Vector3(-box_[0], bay[1], box_[3]), Vector3(box_[0], box_[2], tube.z - 30.0), gray)
	box(body, "BoxLeft", Vector3(-box_[0], box_[1], box_[3]), Vector3(-bay[0], bay[1], head), gray)
	box(body, "BoxRight", Vector3(bay[0], box_[1], box_[3]), Vector3(box_[0], bay[1], head), gray)
	var panel_z := (_d["inlet"] as Vector3).z + 3.0
	var inner := panel_z + 18.0
	_box_round_inlet(body, "Panel", Vector3(-bay[0], 26.0, panel_z), Vector3(bay[0], bay[1], inner), gray)
	box(body, "PanelInner", Vector3(-bay[0], 26.0, inner), Vector3(bay[0], bay[1], head), gray)
	_box_round_inlet(body, "Foot", Vector3(-base[0], 1.0, base[1]), Vector3(base[0], box_[1], inner), gray)
	box(body, "FootInner", Vector3(-base[0], 1.0, inner), Vector3(base[0], box_[1], front - 30.0), gray)
	box(body, "Base", Vector3(-half + 26.0, 0.0, front - 70.0), Vector3(half - 26.0, 26.0, front - 12.0), gray)
	# The wide front, leaning back: a collar round the box and the bezel round the opening.
	var face := Node3D.new()
	face.name = "Front"
	var lean := Basis(Vector3.RIGHT, -deg_to_rad(_tube_lean_deg()))
	face.transform = Transform3D(lean, Vector3(0.0, tube.y, front) * MM)
	body.add_child(face)
	var opening: Array = _d["opening"]
	var ow := float(opening[0])
	var lo := float(opening[1]) - tube.y
	var hi := float(opening[2]) - tube.y
	var bottom := 24.7 - tube.y
	var top := size.y - tube.y - 1.0
	var deep := head - front
	box(face, "FrameLeft", Vector3(-half, bottom, deep), Vector3(-ow, top, 0.0), gray)
	box(face, "FrameTop", Vector3(-ow, hi, deep), Vector3(ow, top, 0.0), gray)
	box(face, "FrameBottom", Vector3(-ow, bottom, deep), Vector3(ow, lo, 0.0), gray)
	# The right side is let in at the knobs' height.
	var knob_at: Array = _d["knobs"]
	var r := float(_d["knob_r"])
	box(face, "FrameRight", Vector3(ow, bottom, deep + 26.0), Vector3(half, top, 0.0), gray)
	box(face, "FrameRightTop", Vector3(ow, (knob_at[0] as Vector3).y - tube.y + r + 6.0, deep), Vector3(half, top, deep + 26.0), gray)
	# The bezel's walls in to the glass.
	var wall := mat(GRAY.darkened(0.35), 0.7)
	for row: Array in [["WallTop", Vector3(-ow, hi - 2.0, -26.0), Vector3(ow, hi, -0.5)], ["WallBottom", Vector3(-ow, lo, -26.0), Vector3(ow, lo + 2.0, -0.5)],
			["WallLeft", Vector3(-ow, lo, -26.0), Vector3(-ow + 2.0, hi, -0.5)], ["WallRight", Vector3(ow - 2.0, lo, -26.0), Vector3(ow, hi, -0.5)]]:
		box(face, row[0], row[1], row[2], wall)
	_print(face, "Badge", "ATARI", Vector3(-85.0, 43.5 - tube.y, 0.3), 0.010, Color8(40, 64, 150))
	_print(face, "Model", str(_d["title"]), Vector3(80.0, 43.9 - tube.y, 0.3), 0.0055, Color8(240, 240, 236))
	var lamp_at: Vector3 = _d["lamp"]
	box(face, "PowerLamp", Vector3(lamp_at.x - 2.5, lamp_at.y - tube.y - 1.0, 0.0), Vector3(lamp_at.x + 2.5, lamp_at.y - tube.y + 1.0, 0.5), mat(LAMP, 0.2))
	# The slots: rows on the back, the speaker's in the left side.
	for row_y: float in [170.0, 195.0, 215.0]:
		for i in 18:
			for side: float in [-1.0, 1.0]:
				var x := side * (24.0 + 5.0 * float(i))
				box(body, "Slot", Vector3(x - 1.2, row_y - 8.0, box_[3] - 0.2), Vector3(x + 1.2, row_y + 8.0, box_[3] + 0.2), black)
	var speaker: Vector3 = _d["speaker"]
	for i in 12:
		var z := speaker.z + (float(i) - 5.5) * 5.0
		box(body, "Grille", Vector3(-box_[0] - 0.2, speaker.y - 32.0, z - 1.2), Vector3(-box_[0] + 0.2, speaker.y + 32.0, z + 1.2), black)
	_build_bay(root, body, panel_z, black)
	var knob_mat := mat(BLACK, 0.5)
	for i in KNOBS.size():
		var at: Vector3 = knob_at[i]
		var pivot := empty(root, KNOBS[i], at)
		var part := str(KNOBS[i]).trim_suffix("Pivot")
		var cap := cylinder(pivot, part, Vector3(-8.0, 0.0, 0.0), r, 16.0, Vector3.RIGHT, knob_mat, 24)
		# A pointer, so a turn shows.
		box(cap, "Mark", Vector3(-0.6, -8.2, 2.0), Vector3(0.6, -7.9, r - 1.0), mat(GRAY, 0.5))
		_print(body, part + "Name", ["Brightness", "Contrast", "On/Volume"][i], Vector3(half + 0.2, at.y, at.z + r + 24.0), 0.0042,
			Color8(70, 70, 68), Basis(Vector3.UP, PI * 0.5))


## A box with the C14 inlet's opening left through it (ConnectorShapes.iec_cutout; the set draws
## the inlet itself, at PowerCordExit).
func _box_round_inlet(parent: Node3D, part: String, lo: Vector3, hi: Vector3, material: Material) -> void:
	var at: Vector3 = _d["inlet"]
	var half := ConnectorShapes.iec_cutout("c14") * 0.5
	var x0 := at.x - half.x
	var x1 := at.x + half.x
	var y0 := at.y - half.y
	var y1 := minf(at.y + half.y, hi.y)
	box(parent, part + "Left", lo, Vector3(x0, hi.y, hi.z), material)
	box(parent, part + "Right", Vector3(x1, lo.y, lo.z), hi, material)
	box(parent, part + "Under", Vector3(x0, lo.y, lo.z), Vector3(x1, y0, hi.z), material)
	if y1 < hi.y:
		box(parent, part + "Over", Vector3(x0, y1, lo.z), Vector3(x1, hi.y, hi.z), material)


## The bay in the back: the C14 inlet, the cable's socket (where the real lead is fixed), and
## their names.
func _build_bay(root: Node3D, body: Node3D, panel_z: float, black: Material) -> void:
	var lead: Vector3 = _d["lead"]
	var inlet: Vector3 = _d["inlet"]
	box(body, "Bushing", Vector3(lead.x - 11.5, lead.y - 11.0, lead.z + 0.6), Vector3(lead.x + 11.5, lead.y + 11.0, panel_z), black)
	var socket := MeshInstance3D.new()
	socket.name = "MonitorSocket"
	socket.mesh = ConnectorShapes.mesh_of(func(s: ConnectorShapes.Sink) -> Dictionary:
		ConnectorShapes.din_socket(s, "13", 0.6, 0.5)
		return {}, {}, Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))["mesh"]
	body.add_child(socket)
	socket.position = lead * MM
	empty(root, "CordExit", lead)
	empty(root, "PowerInletAnchor", inlet)
	var back := Basis(Vector3.UP, PI)
	_print(body, "NameVideo", "Video", Vector3(lead.x, lead.y - 17.0, panel_z - 0.2), 0.0045, Color8(120, 119, 112), back)
	_print(body, "NamePower", "Power", Vector3(inlet.x, inlet.y - 21.0, panel_z - 0.2), 0.0045, Color8(120, 119, 112), back)


static func _print(parent: Node3D, part: String, text: String, at: Vector3, height: float, ink: Color, turn := Basis()) -> void:
	var l := Label3D.new()
	l.name = part
	l.text = text
	l.font_size = 64
	l.pixel_size = height / 64.0
	l.outline_size = 0
	l.modulate = ink
	l.shaded = true
	l.double_sided = false
	l.transform = Transform3D(turn, at * MM)
	parent.add_child(l)
