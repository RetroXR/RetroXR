## NecKd854nShell -- NEC's PC-KD854n, the PC-9801RX2's monitor (RetroXR-models nec/pc98/monitor): a
## 14-inch analog RGB tube on a turntable, 350 x 337 x 393 mm.
##
## CommodoreMonitorShell's arrangement (the stand-in built here, or a mod's model on `model_levels`),
## with what this one does otherwise:
##   the input     one, the picture plug of the computer's lead (TvInputKinds "pc98_rgb"). On the real
##                 one the lead is fixed and comes out of the back: the socket is where it comes out;
##   the controls  in the top, behind the hood's edge: POWER, pressed down, and two flat wheels turned
##                 from above. Which wheel is brightness and which contrast is not known: the inner one
##                 is taken for brightness;
##   the lamp      under the screen, green;
##   the turntable drawn, and does not turn.
##
## It has no loudspeaker and no volume control.
class_name NecKd854nShell
extends CommodoreMonitorShell

const CREAM := Color8(208, 201, 182)
const GROOVE := Color8(20, 20, 20)
const TUBE_BLACK := Color8(38, 44, 46)
const LAMP_GREEN := Color(0.25, 1.0, 0.3)
## Where the picture lead and the mains cord come out of the back (GLB frame, mm).
const VIDEO_AT := Vector3(-9.0, 88.0, -201.0)
const MAINS_AT := Vector3(41.0, 88.0, -201.0)
## The picture socket's mouth stands this far out of the back (mm); a plug's origin stops there.
const DSUB_PROUD := 3.8
const POWER_AT := Vector3(138.6, 328.69, 59.4)
const BRIGHTNESS_AT := Vector3(84.5, 327.99, 53.9)
const CONTRAST_AT := Vector3(113.0, 327.99, 53.9)
const WHEEL_R := 12.0


func _ready() -> void:
	super._ready()
	_lit_lamp.albedo_color = Color(0.3, 0.9, 0.3)
	_lit_lamp.emission = LAMP_GREEN


func _monitor_name() -> String:
	return "NEC PC-KD854n"


func _height_mm() -> float:
	return 337.0


func _tube_center_mm() -> Vector3:
	return Vector3(0.0, 197.85, 161.32)


func _tube_scale() -> Vector3:
	return Vector3(0.8, 0.86, 1.0)


func _power_travel() -> float:
	return 0.0025


func _pivots() -> Array:
	return ["PowerButtonPivot", "BrightnessWheelPivot", "ContrastWheelPivot"]


func _markers() -> Dictionary:
	var middle := Transform3D(Basis(), Vector3(0.0, 197.85, 0.0))
	return {
		"AmbilightSeat": Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 197.85, 190.0)),
		"SpeakerLSeat": middle,
		"SpeakerRSeat": middle,
		"PowerCordExit": Transform3D(Basis(), MAINS_AT),
	}


## Clear of the well the controls are in, of the socket, and of the picture. The hood's top edge in front of
## the controls has no box: they stand behind it at its own height, and on the computer the monitor's top is
## level with a seated player's eyes, whose pointer would stop on the hood.
func _boxes_mm() -> Array:
	return [
		[Vector3(-172.0, 62.0, 36.0), Vector3(172.0, 322.0, 178.0)],
		[Vector3(-172.0, 322.0, 80.0), Vector3(20.0, 336.0, 160.0)],
		[Vector3(-168.0, 322.0, 40.0), Vector3(60.0, 331.0, 80.0)],
		[Vector3(-145.0, 66.0, -90.0), Vector3(145.0, 268.0, 36.0)],
		[Vector3(-122.0, 72.0, -200.0), Vector3(122.0, 260.0, -90.0)],
		[Vector3(-112.0, 0.0, -73.0), Vector3(112.0, 62.0, 150.0)],
	]


## Its zone +Y down as the computer's is: either end of the lead goes in either.
func input_layout() -> Array:
	return [{"kind": "pc98_rgb", "at": _socket_pose()}]


func _socket_pose() -> Transform3D:
	var at := VIDEO_AT - Vector3(0.0, _height_mm() * 0.5, DSUB_PROUD)
	return Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.BACK, PI), at * MM)


func default_source() -> int:
	return RetroTV.Source.PC98_RGB


func cabinet_control_labels() -> Dictionary:
	return {"ContrastWheelControl": {"label": "CONTRAST"}, "BrightnessWheelControl": {"label": "BRIGHTNESS"}}


func _build_controls() -> void:
	_top_wheel("BrightnessWheel")
	_top_wheel("ContrastWheel")
	_wire_knobs("", "BrightnessWheel")
	if power_button != null:
		# Pressed down into the top.
		power_button.depress_axis = power_button.basis.inverse() * Vector3.DOWN
	_draw_picture_socket()


## A flat wheel in the top, twisted from above. A VRKnob turns its target about Z: the wheel rides on a
## turner whose Z is up.
func _top_wheel(part: String) -> void:
	var pivot := get_node_or_null(part + "Pivot") as Node3D
	if pivot == null:
		return
	var axle := Node3D.new()
	axle.name = part + "Axle"
	add_child(axle)
	axle.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), pivot.position)
	var turner := Node3D.new()
	turner.name = "Turner"
	axle.add_child(turner)
	pivot.reparent(turner, true)
	var knob := _knob(part + "Pivot", turner, false, axle.position)
	knob.transform = axle.transform
	knob.follow_roll = true
	((knob.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D).size = Vector3(0.023, 0.023, 0.010)


## The picture socket, drawn on a mod's model as well: the real monitor has a cord there.
func _draw_picture_socket() -> void:
	var drawn := MeshInstance3D.new()
	drawn.name = "MonitorSocket"
	drawn.mesh = ConnectorShapes.mesh_of(func(s: ConnectorShapes.Sink) -> Dictionary:
		ConnectorShapes.dsub_socket(s, "A", false, -DSUB_PROUD + 1.0, true)
		return {})["mesh"]
	add_child(drawn)
	var pose := _socket_pose()
	drawn.transform = Transform3D(Basis(Vector3.UP, PI), pose.origin)


# ── the stand-in ─────────────────────────────────────────────────────────────

## The front's bulge at `x`: 192 in the middle, 176 at the sides.
static func _face_z(x: float) -> float:
	return 192.0 - 16.1 * pow(x / 167.3, 2.0)


## The bowed face is lofted in flat pieces: its shading is the bow's own.
static func _round_face(front: MeshInstance3D) -> void:
	var arrays := front.mesh.surface_get_arrays(0)
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in at.size():
		if normals[i].z > 0.9:
			normals[i] = Vector3(2.0 * 16.1 * at[i].x * 1000.0 / (167.3 * 167.3), 0.0, 1.0).normalized()
	arrays[Mesh.ARRAY_NORMAL] = normals
	var paint := front.mesh.surface_get_material(0)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, paint)
	front.mesh = mesh


func _build_stand_in(root: Node3D) -> void:
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	empty(root, "VideoCordExit", VIDEO_AT)
	empty(root, "CordExit", MAINS_AT)
	var cream := mat(CREAM, 0.5)
	var dark := mat(GROOVE, 0.9)
	var tube := mat(TUBE_BLACK, 0.15)
	# The front: from the seam round the face and in to the glass.
	var flat := func(half: float, y0: float, y1: float, z: float) -> PackedVector3Array:
		return AmstradMonitorShell._loop(8, func(u: float, v: float) -> Vector3: return Vector3(u * half, lerpf(y0, y1, v), z))
	var bowed := func(half: float, y0: float, y1: float, deep: float) -> PackedVector3Array:
		return AmstradMonitorShell._loop(8, func(u: float, v: float) -> Vector3:
			var x := u * half
			return Vector3(x, lerpf(y0, y1, v), _face_z(x) - deep))
	var opening: PackedVector3Array = bowed.call(137.8, 96.6, 299.1, 9.0)
	var front := AmstradMonitorShell._loft(body, "Front", [flat.call(174.6, 60.5, 335.5, 132.3), flat.call(175.0, 60.5, 335.5, 143.0), bowed.call(168.5, 61.5, 333.5, 2.0),
		bowed.call(166.5, 63.0, 332.0, 0.0), bowed.call(144.3, 90.7, 309.9, 0.0), opening], cream)
	_round_face(front)
	AmstradMonitorShell._loft(body, "Throat", [opening, bowed.call(137.8, 96.6, 299.1, 40.0)], tube)
	box(body, "Behind", Vector3(-139.0, 95.0, 126.0), Vector3(139.0, 300.0, 129.0), tube)
	AmstradMonitorShell._loft(body, "Seam", [flat.call(172.6, 62.0, 335.0, 130.0), flat.call(172.6, 62.0, 335.0, 133.0)], dark)
	# The hood, its top open at the back for the well of the controls; the rear box.
	AmstradMonitorShell._loft(body, "Hood", [flat.call(168.0, 63.0, 276.0, 35.9), flat.call(168.5, 62.5, 331.5, 40.0), flat.call(172.1, 61.0, 337.0, 131.5)], cream, true)
	AmstradMonitorShell._loft(body, "RearBox", [flat.call(119.0, 75.0, 257.0, -201.0), flat.call(122.0, 72.0, 260.0, -197.0),
		flat.call(168.0, 63.0, 276.0, 36.0)], cream, true)
	for i in 20:
		# Down the rear box's top, which falls 16 in 233.
		var x := -95.0 + 10.0 * float(i)
		var vent := box(body, "Vent", Vector3(-1.5, -0.6, -40.0), Vector3(1.5, 0.3, 40.0), dark)
		vent.transform = Transform3D(Basis(Vector3.RIGHT, -atan(16.0 / 233.0)), Vector3(x, 270.05, -54.0) * MM)
	for s: float in [-1.0, 1.0]:
		box(body, "SideSlot", Vector3(minf(s * 171.0, s * 174.9), 309.0, 127.3), Vector3(maxf(s * 171.0, s * 174.9), 318.5, 130.3), dark)
	# The well: its floor lies on the hood, the wheels and the button on it.
	var slope := Basis(Vector3.RIGHT, -atan(5.5 / 91.5))
	var well := box(body, "Well", Vector3(-32.5, -1.0, -17.3), Vector3(32.5, 0.15, 17.3), mat(CREAM.darkened(0.22), 0.55))
	well.transform = Transform3D(slope, Vector3(94.0, 332.4, 59.0) * MM)
	var frame := box(body, "WellEdge", Vector3(-46.0, -1.0, -18.0), Vector3(46.0, 0.05, 18.0), dark)
	frame.transform = Transform3D(slope, Vector3(107.0, 332.4, 59.0) * MM)
	for row: Array in [["BrightnessWheel", BRIGHTNESS_AT], ["ContrastWheel", CONTRAST_AT]]:
		# On the hood's skin, which is closed here; the real ones lie 4 lower in an open well.
		var pivot := empty(root, str(row[0]) + "Pivot", row[1])
		var wheel := cylinder(pivot, row[0], Vector3(0.0, 3.6, 0.0), WHEEL_R, 5.4, Vector3.UP, cream, 40)
		cylinder(wheel, "Boss", Vector3(0.0, 2.8, 0.0), 4.2, 0.4, Vector3.UP, cream, 20)
		for i in 24:
			var turn := Basis(Vector3.UP, TAU * float(i) / 24.0)
			var tick := box(wheel, "Rib", Vector3(-0.35, -2.7, -0.2), Vector3(0.35, 2.7, 0.2), dark)
			tick.transform = Transform3D(turn, turn * Vector3(0.0, 0.0, WHEEL_R) * MM)
	var button_well := box(body, "ButtonWell", Vector3(-8.9, -1.0, -17.3), Vector3(8.9, 0.15, 17.3), dark)
	button_well.transform = Transform3D(slope, Vector3(138.6, 332.4, 59.0) * MM)
	box(empty(root, "PowerButtonPivot", POWER_AT), "PowerButton", Vector3(-6.4, -4.0, -6.5), Vector3(6.4, 8.2, 6.5), cream)
	var lamp_at := Vector3(117.6, 73.8, _face_z(117.6))
	box(empty(root, "PowerLampPivot", lamp_at), "PowerLamp", Vector3(-4.3, -1.4, -2.0), Vector3(4.3, 1.4, 0.5), mat(Color8(40, 62, 42), 0.3))
	# The turntable: a plate under the case, the turned bowl, the foot.
	box(body, "Plate", Vector3(-100.0, 53.5, -74.0), Vector3(100.0, 63.0, 131.0), cream)
	var stand := Node3D.new()
	stand.name = "Stand"
	empty(root, "StandPivot", Vector3(0.0, 0.0, 25.9)).add_child(stand)
	cylinder(stand, "Neck", Vector3(0.0, 43.5, 0.0), 56.0, 20.0, Vector3.UP, cream, 32)
	cylinder(stand, "Rim", Vector3(0.0, 29.5, 0.0), 64.5, 3.5, Vector3.UP, cream, 32)
	var bowl := cylinder(stand, "Bowl", Vector3(0.0, 17.0, 0.0), 64.5, 22.0, Vector3.UP, cream, 32)
	(bowl.mesh as CylinderMesh).bottom_radius = 44.0 * MM
	AmstradMonitorShell._loft(stand, "Foot", [flat.call(112.8, 1.0, 5.5, -99.0), flat.call(112.8, 1.0, 5.5, 95.0),
		AmstradMonitorShell._loop(8, func(u: float, v: float) -> Vector3: return Vector3(u * 103.0, lerpf(1.0, 5.5, v), 127.0 - 32.0 * u * u))], cream, true, true)
	for at: Vector2 in [Vector2(-90.0, 80.0), Vector2(90.0, 80.0), Vector2(-90.0, -86.0), Vector2(90.0, -86.0)]:
		cylinder(stand, "Pad", Vector3(at.x, 0.6, at.y), 7.0, 1.2, Vector3.UP, dark, 16)
