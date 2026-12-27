## Cbm1942Shell -- the Commodore 1942, the bi-sync monitor sold for the Amiga 1200 and 4000 in 1992
## (RetroXR-models commodore/amiga/monitor-1942): a 14-inch tube on a tilt and swivel stand,
## 355 x 368 x 386 mm.
##
## CommodoreMonitorShell's arrangement (the stand-in built here, or a mod's model on `model_levels`),
## with what this one does otherwise:
##   the input     one, VGA (TvInputKinds "vga" with its AUDIO phonos). On the real one the lead is
##                 fixed and ends in an HD-15 plug: the socket is where it comes out (on a mod's
##                 model, at the end of the lead's boot, CableAnchor). An Amiga reaches
##                 it by the 390682-01 adapter on its video port;
##   the controls  behind the door under the screen: six wheels that turn about Z and show their
##                 lower edges (VOLUME the set's volume, BRIGHTNESS its brightness, V-SIZE, V-SHIFT,
##                 CONTRAST and H-PHASE turn only) and the H-WIDTH push button, which only moves;
##   POWER         a push button in the back, beside the mains inlet;
##   the lamp      a slit at the frame's lower right.
## The stand is drawn and does not turn; HEADPHONES are the set's own, in the left side.
class_name Cbm1942Shell
extends CommodoreMonitorShell

const CABINET := Color8(214, 208, 194)
const BEZEL := Color8(150, 147, 138)
const GROOVE := Color8(34, 33, 31)
const TUBE_BLACK := Color8(38, 42, 44)
const KNOB := Color8(176, 172, 160)
const LAMP_GREEN := Color(0.25, 1.0, 0.3)

const HEIGHT := 368.3
const TUBE_CENTER := Vector3(0.0, 228.4, 155.0)
## The picture's opening: half its width, its foot and its top.
const GLASS := [135.7, 129.2, 327.6]
const HALF_W := 174.5
## The frame's foot and top; the cabinet behind it.
const FRAME := [86.3, 366.5]
const BACK_Z := -184.5
const LOW_BACK_Z := -176.9
const DOOR_AT := Vector3(0.0, 51.8, 159.5)
const PANEL_Z := 150.0
const WHEELS := {"VolumeWheel": -72.5, "VSizeWheel": -22.8, "VShiftWheel": 1.0, "ContrastWheel": 24.8,
	"BrightnessWheel": 47.8, "HPhaseWheel": 71.0}
const WHEEL_AT := Vector2(73.8, 160.5)
const WHEEL_R := 8.2
const HWIDTH_AT := Vector3(-49.6, 65.9, 150.0)
const POWER_AT := Vector3(101.6, 96.2, -178.0)
const LAMP_AT := Vector3(123.7, 94.6, 177.0)
## Where the picture lead comes out of the back, the inlet, the phonos' tips and the headphone jack.
const VIDEO_AT := Vector3(-67.3, 104.6, LOW_BACK_Z)
const DSUB_PROUD := 3.0
const ANCHORS := {"MainsAnchor": Vector3(61.2, 96.2, -177.2), "AudioRightAnchor": Vector3(-109.4, 107.3, -184.9),
	"AudioLeftAnchor": Vector3(-109.4, 92.4, -184.9), "HeadphonesAnchor": Vector3(-177.2, 77.3, 133.1)}

var _hwidth: VRButton = null
var _hwidth_in := false


func _ready() -> void:
	super._ready()
	_lit_lamp.albedo_color = Color(0.3, 0.9, 0.3)
	_lit_lamp.emission = LAMP_GREEN


func _monitor_name() -> String:
	return "Commodore 1942"


func _height_mm() -> float:
	return HEIGHT


func _tube_center_mm() -> Vector3:
	return TUBE_CENTER


func _tube_scale() -> Vector3:
	return Vector3(0.784, 0.79, 1.0)


func _power_travel() -> float:
	return 0.003


func _door_open_deg() -> float:
	return 80.0


func _door_reach_deg() -> float:
	return 50.0


func _pivots() -> Array:
	var out: Array = ["DoorPivot", "HWidthButtonPivot", "PowerButtonPivot"]
	for wheel: String in WHEELS:
		out.append(_axle(wheel))
	return out


## The pivot a wheel turns on, by the model's name: VolumePivot holds VolumeWheel.
static func _axle(wheel: String) -> String:
	return wheel.trim_suffix("Wheel") + "Pivot"


func _markers() -> Dictionary:
	return {
		"AmbilightSeat": Transform3D(Basis(Vector3.UP, PI), TUBE_CENTER + Vector3(0, 0, 30)),
		# A speaker each side, behind the grooves toward the front.
		"SpeakerLSeat": Transform3D(Basis(), Vector3(-172.0, 230.0, 60.0)),
		"SpeakerRSeat": Transform3D(Basis(), Vector3(172.0, 230.0, 60.0)),
		"PhonesSeat": Transform3D(Basis(Vector3.UP, -PI * 0.5), ANCHORS["HeadphonesAnchor"] + Vector3(-2, 0, 0)),
		# The C14 inlet (takes_kettle_lead), looking straight back.
		"PowerCordExit": Transform3D(Basis(), ANCHORS["MainsAnchor"]),
	}


func takes_kettle_lead() -> bool:
	return true


## Clear of the panel behind the door and of the sockets in the back.
func _boxes_mm() -> Array:
	return [
		[Vector3(-107.3, 0, -93.5), Vector3(107.3, 21, 131.5)],
		[Vector3(-62, 21, -20), Vector3(62, 45, 108)],
		[Vector3(-140, 43, LOW_BACK_Z + 5), Vector3(140, 118, PANEL_Z)],
		[Vector3(-HALF_W, 90, 60), Vector3(HALF_W, FRAME[1], 178)],
		[Vector3(-140, 118, BACK_Z), Vector3(140, 300, 60)],
	]


func default_source() -> int:
	return RetroTV.Source.VGA


func input_layout() -> Array:
	var video := Transform3D(Basis(Vector3.UP, PI), (VIDEO_AT - Vector3(0.0, HEIGHT * 0.5, DSUB_PROUD)) * MM)
	# A model has the fixed lead's boot there: the socket is at the end of it.
	var boot := _part("CableAnchor")
	if not _stand_in and boot != null and _tv != null:
		video.origin = _tv.global_transform.affine_inverse() * boot.global_position
	return [{"kind": "vga", "at": video, "with": ["audio"],
		"poses": [video, _port_pose("AudioLeftAnchor", PHONO_PROUD), _port_pose("AudioRightAnchor", PHONO_PROUD)]}]


func cabinet_control_labels() -> Dictionary:
	return {"VolumeWheelControl": {"label": "VOLUME"}, "BrightnessWheelControl": {"label": "BRIGHTNESS"},
		"VSizeWheelControl": {"label": "V-SIZE"}, "VShiftWheelControl": {"label": "V-SHIFT"},
		"ContrastWheelControl": {"label": "CONTRAST"}, "HPhaseWheelControl": {"label": "H-PHASE"}}


## The model's door is `Door` on `DoorPivot`; the base class looks for the others' names.
func _build_door(open_deg := 90.0) -> void:
	_door = get_node_or_null("DoorPivot") as Node3D
	if _door != null:
		var leaf := _door.get_node_or_null("Door")
		if leaf != null:
			leaf.name = "ControlDoor"
	super._build_door(open_deg)


func _build_controls() -> void:
	for wheel: String in WHEELS:
		var pivot := get_node_or_null(_axle(wheel)) as Node3D
		if pivot != null:
			# Taken from in front, over the edge that shows.
			_knob(wheel + "Pivot", pivot, false, pivot.position + Vector3(0.0, -4.0, 5.0) * MM)
	_wire_knobs("VolumeWheel", "BrightnessWheel")
	if power_button != null:
		# In the back: it goes in toward the front.
		power_button.depress_axis = power_button.basis.inverse() * Vector3.BACK
		var cap := power_button.get_node("ButtonMesh") as MeshInstance3D
		power_button.trigger_radius = -cap.mesh.get_aabb().position.z + 0.006
	_build_hwidth()


## H-WIDTH: in and out, and nothing more (the picture's width is the game's).
func _build_hwidth() -> void:
	var drawn := get_node_or_null("HWidthButtonPivot/HWidthButton") as MeshInstance3D
	if drawn == null:
		return
	var button := VRButton.new()
	button.name = "HWidthButtonControl"
	button.transform = global_transform.affine_inverse() * drawn.global_transform
	button.contact_margin = 0.002
	button.depress_depth = 0.003
	button.depress_axis = Vector3(0, 0, -1)
	var cap := MeshInstance3D.new()
	cap.name = "ButtonMesh"
	cap.mesh = drawn.mesh
	button.add_child(cap)
	var bounds := cap.mesh.get_aabb()
	button.trigger_radius = bounds.end.z + 0.004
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
	button.button_pressed.connect(func() -> void:
		_hwidth_in = not _hwidth_in
		button.set_latched_pressed(_hwidth_in))
	_hwidth = button


## Behind the door like the wheels: it answers only with the door open.
func _reach_knobs(open: bool) -> void:
	super._reach_knobs(open)
	if _hwidth != null:
		_hwidth.set_active(open)


# ── the stand-in ─────────────────────────────────────────────────────────────

## The front's bulge at `x`: 184.5 in the middle, 169.5 at the corners.
static func _face_z(x: float) -> float:
	return 184.5 - 15.0 * pow(x / HALF_W, 2.0)


func _build_stand_in(root: Node3D) -> void:
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	var cabinet := mat(CABINET, 0.55)
	var bezel := mat(BEZEL, 0.55)
	var dark := mat(GROOVE, 0.9)
	var tube := mat(TUBE_BLACK, 0.2)
	var flat := func(half: float, y0: float, y1: float, z: float) -> PackedVector3Array:
		return AmstradMonitorShell._loop(8, func(u: float, v: float) -> Vector3: return Vector3(u * half, lerpf(y0, y1, v), z))
	var bowed := func(half: float, y0: float, y1: float, deep: float) -> PackedVector3Array:
		return AmstradMonitorShell._loop(8, func(u: float, v: float) -> Vector3:
			var x := u * half
			return Vector3(x, lerpf(y0, y1, v), _face_z(x) - deep))
	# The frame, the gray bezel in it, and the walls back to the glass.
	var mouth: PackedVector3Array = bowed.call(149.8, 113.5, 343.6, 0.8)
	AmstradMonitorShell._loft(body, "Frame", [flat.call(177.0, FRAME[0], 368.0, 134.5), bowed.call(HALF_W, FRAME[0], FRAME[1], 2.0),
		bowed.call(HALF_W - 1.5, FRAME[0] + 1.0, FRAME[1] - 1.5, 0.0), bowed.call(149.8, 113.5, 343.6, 0.0), mouth], cabinet, true)
	var opening: PackedVector3Array = bowed.call(GLASS[0], GLASS[1], GLASS[2], 13.0)
	AmstradMonitorShell._loft(body, "Bezel", [mouth, bowed.call(140.5, 123.9, 333.0, 2.4), opening], bezel)
	AmstradMonitorShell._loft(body, "Throat", [opening, bowed.call(GLASS[0], GLASS[1], GLASS[2], 40.0)], tube)
	# The blocks beside the door, the panel behind it and what stands over and under that.
	for s: float in [-1.0, 1.0]:
		box(body, "Block", Vector3(minf(s * 143.4, s * HALF_W), 66.5, 130.0), Vector3(maxf(s * 143.4, s * HALF_W), FRAME[0], 169.0), cabinet)
	box(body, "Panel", Vector3(-143.4, 43.0, 130.0), Vector3(143.4, FRAME[0], PANEL_Z), cabinet)
	# The rear shell: as wide as the front, then the fall to the narrower body.
	AmstradMonitorShell._loft(body, "Box", [flat.call(171.0, 72.5, 363.2, 62.0), flat.call(172.0, 71.5, 364.2, 65.0),
		flat.call(172.0, 71.5, 364.2, 135.0)], cabinet, true, true)
	AmstradMonitorShell._loft(body, "Rear", [flat.call(119.0, 118.0, 276.0, BACK_Z), flat.call(131.0, 116.0, 278.6, BACK_Z + 12.0),
		flat.call(152.0, 100.8, 311.5, 23.7), flat.call(165.0, 98.0, 363.6, 58.2), flat.call(165.0, 98.0, 363.6, 63.0)], cabinet, true)
	AmstradMonitorShell._loft(body, "Low", [flat.call(126.1, 70.8, 117.5, LOW_BACK_Z), flat.call(151.0, 42.8, 100.0, 138.5)], cabinet, true, true)
	# The hump over the tube's neck, down the fall.
	var hump := box(body, "Hump", Vector3(-50.0, -8.0, -36.0), Vector3(50.0, 8.0, 36.0), cabinet)
	hump.transform = Transform3D(Basis(Vector3.RIGHT, -atan2(58.0, 37.4)), Vector3(0.0, 334.0, 22.0) * MM)
	# Fifteen grooves in each side, twelve across the top, thirteen down each side of the fall.
	for i in 15:
		var u := float(i) / 14.0
		for s: float in [-1.0, 1.0]:
			box(body, "SideGroove", Vector3(s * 172.0 - 0.3, lerpf(359.7, 217.0, u), 22.0 + 42.0), Vector3(s * 172.0 + 0.3, lerpf(362.0, 219.3, u), 132.0), dark)
	for i in 12:
		var z := 169.5 - 41.0 - 5.66 * float(i)
		box(body, "TopGroove", Vector3(-120.0, 364.0, z - 1.4), Vector3(120.0, 364.5, z + 1.4), dark)
	for i in 13:
		for s: float in [-1.0, 1.0]:
			var slot := box(body, "FallSlot", Vector3(-1.6, -24.0, -0.4), Vector3(1.6, 24.0, 0.4), dark)
			slot.transform = Transform3D(Basis(Vector3.RIGHT, atan2(34.5, 52.1)), Vector3(s * (58.6 + 6.05 * float(i)), 337.5, 40.8) * MM)
	# The badge, the latch, the lamp.
	var badge := box(body, "Badge", Vector3(-31.6, -6.4, -1.0), Vector3(31.6, 6.4, 0.4), mat(Color8(226, 222, 212), 0.4))
	badge.transform = Transform3D(Basis(Vector3.UP, -atan2(9.0, 91.0)), Vector3(-111.2, 99.1, _face_z(111.2)) * MM)
	box(empty(root, "PowerLampPivot", LAMP_AT), "PowerLamp", Vector3(-2.5, -0.6, -1.0), Vector3(2.5, 0.6, 0.6), mat(Color8(40, 48, 42), 0.3))
	# The door, bowed as the front is, hung low; its face leans back under the crease.
	var door := empty(root, "DoorPivot", DOOR_AT)
	var slices: Array = []
	for i in 17:
		var x := lerpf(-142.4, 142.4, float(i) / 16.0)
		var z := _face_z(x) - DOOR_AT.z
		slices.append(PackedVector3Array([Vector3(x, 13.2, z - 3.0), Vector3(x, -9.2, z - 14.0), Vector3(x, -9.2, z - 12.0),
			Vector3(x, 13.2, z), Vector3(x, 33.6, z), Vector3(x, 33.6, z - 3.0)]))
	slices.reverse()
	for i in slices.size():
		(slices[i] as PackedVector3Array).reverse()
	var leaf := AmstradMonitorShell._loft(door, "Door", slices, cabinet, true, true)
	box(leaf, "Latch", Vector3(-53.5, 27.4, 176.0 - DOOR_AT.z), Vector3(-43.0, 34.0, 184.3 - DOOR_AT.z), dark)
	# Behind it: the wheels and H-WIDTH.
	var knob := mat(KNOB, 0.5)
	for wheel: String in WHEELS:
		var pivot := empty(root, _axle(wheel), Vector3(WHEELS[wheel], WHEEL_AT.x, WHEEL_AT.y))
		var disc := cylinder(pivot, wheel, Vector3.ZERO, WHEEL_R, 9.6, Vector3.BACK, knob, 24)
		for i in 12:
			var turn := TAU * float(i) / 12.0
			var rib := box(disc, "Rib", Vector3(-0.4, -4.9, -0.4), Vector3(0.4, 4.9, 0.4), dark)
			rib.position = Vector3(cos(turn), 0.0, sin(turn)) * WHEEL_R * MM
		box(body, "WheelSlot", Vector3(WHEELS[wheel] - 8.9, 62.0, PANEL_Z), Vector3(WHEELS[wheel] + 8.9, 83.0, PANEL_Z + 0.3), dark)
	box(empty(root, "HWidthButtonPivot", HWIDTH_AT), "HWidthButton", Vector3(-2.7, -4.2, 0.0), Vector3(2.7, 4.2, 11.5), knob)
	# The back: POWER, the inlet's surround, the labels' place.
	box(empty(root, "PowerButtonPivot", POWER_AT), "PowerButton", Vector3(-11.7, -8.3, -5.0), Vector3(11.7, 8.3, 2.0), bezel)
	box(body, "PowerWell", Vector3(89.2, 87.2, LOW_BACK_Z - 0.3), Vector3(114.0, 105.2, LOW_BACK_Z + 1.0), dark)
	box(body, "PhonoPlate", Vector3(-117.0, 84.5, LOW_BACK_Z - 0.3), Vector3(-98.0, 115.0, LOW_BACK_Z + 1.0), bezel)
	box(body, "RatingLabel", Vector3(-72.6, 160.3, BACK_Z - 0.3), Vector3(73.0, 231.5, BACK_Z + 1.0), mat(Color8(206, 210, 204), 0.35))
	cylinder(body, "Phones", ANCHORS["HeadphonesAnchor"], 3.4, 1.0, Vector3.RIGHT, dark)
	for anchor_name: String in ANCHORS:
		empty(root, anchor_name, ANCHORS[anchor_name])
	# The stand: a rectangular foot and a round neck.
	var stand := Node3D.new()
	stand.name = "Stand"
	root.add_child(stand)
	box(stand, "Foot", Vector3(-107.3, 0.0, -93.5), Vector3(107.3, 21.0, 131.5), cabinet)
	var neck := cylinder(stand, "Neck", Vector3(0.0, 33.0, 45.5), 66.0, 26.0, Vector3.UP, cabinet, 40)
	(neck.mesh as CylinderMesh).bottom_radius = 58.0 * MM
