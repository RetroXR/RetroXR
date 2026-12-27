## VectrexImager -- GCE's 3-D Imager (1984), a primitive stand-in at the size and in the frame of
## RetroXR-models' gce/vectrex/imager (206.6 x 166.4 x 194.5 mm): the window toward +Z, the way the
## wearer looks; the headband and strap run back along -Z.
##
## A color wheel (VectrexImagerWheel) seats on its shaft (WheelSeat). The button between the eyes lets
## the wheel go, and the latch across the chin swings down. The motor never turns: the console's own
## sound chip timed it, and the core that plays the Vectrex knows nothing of it (VectrexLeadGear).
class_name VectrexImager
extends VectrexLeadGear

const MM := 0.001
const WHEEL_AT := Vector3(0.0, 0.0, -14.0)
const BUTTON_AT := Vector3(0.5, -1.35, -43.0)
const BUTTON_TRAVEL := 3.0
const LATCH_AT := Vector3(0.0, -58.4262, -8.2567)
const LATCH_OPEN := 100.0
const WHEEL_SEAT := "WheelSeat"

var _shaft: XRToolsSnapZone = null
var _release: VRButton = null
var _chin: VRHinge = null


func _ready() -> void:
	super._ready()
	var model := get_node_or_null("Model") as Node3D
	_shaft = CoverSlots.make_zone(WHEEL_SEAT, VectrexImagerWheel.GROUP, 0.05, self)
	_shaft.position = model.transform * (WHEEL_AT * MM)
	_shaft.add_to_group(ScenePersistence.MOD_ZONE_GROUP)
	_shaft.has_picked_up.connect(func(_what: Node3D) -> void: print("[VectrexImager] %s: wheel on" % name))
	_shaft.has_dropped.connect(func() -> void: print("[VectrexImager] %s: wheel off" % name))
	_build_button(model)
	_build_latch(model)


func wheel() -> VectrexImagerWheel:
	return _shaft.picked_up_object as VectrexImagerWheel if is_instance_valid(_shaft.picked_up_object) else null


func wheel_button() -> VRButton:
	return _release


func latch() -> VRHinge:
	return _chin


func _build_button(model: Node3D) -> void:
	var cap := model.find_child("WheelButton", true, false) as MeshInstance3D
	if cap == null:
		push_warning("[VectrexImager] no WheelButton in the model")
		return
	_release = VRButton.new()
	_release.name = "WheelRelease"
	_release.collision_layer = 0
	_release.collision_mask = 0
	_release.require_trigger = true
	_release.trigger_radius = 0.015
	_release.depress_depth = BUTTON_TRAVEL * MM
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(17.0, 16.0, 8.0) * MM
	col.shape = box
	_release.add_child(col)
	add_child(_release)
	_release.position = model.transform * (BUTTON_AT * MM)
	_release.set_button_mesh(cap)
	_release.set_depress_axis_world(global_basis.z)
	_release.button_pressed.connect(func() -> void:
		if wheel() != null:
			_shaft.drop_object())


func _build_latch(model: Node3D) -> void:
	var pivot := model.find_child("LatchPivot", true, false) as Node3D
	if pivot == null:
		return
	_chin = VRHinge.new()
	_chin.name = "ChinLatch"
	_chin.target = pivot
	_chin.min_deg = 0.0
	_chin.max_deg = LATCH_OPEN
	_chin.engage_radius = 0.025
	_chin.collision_layer = 0
	_chin.collision_mask = 0
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(38.0, 10.0, 30.0) * MM
	col.shape = box
	_chin.add_child(col)
	add_child(_chin)
	_chin.position = model.transform * ((LATCH_AT + Vector3(0.0, 4.0, -14.0)) * MM)


func _build_shell() -> void:
	var model := _empty_model()
	if model == null:
		return
	var paint := {"case": Color8(38, 38, 40), "plate": Color8(24, 24, 26), "strap": Color8(28, 28, 30), "pad": Color8(52, 52, 55),
		"white": Color8(206, 206, 200), "clear": Color(0.08, 0.085, 0.085, 0.16)}
	var built := ConnectorShapes.mesh_of(_draw_body, paint)
	VectrexParts.hang(model, "Body", built["mesh"], Transform3D.IDENTITY)
	var strap := ConnectorShapes.mesh_of(_draw_strap, paint)
	VectrexParts.hang(model, "Strap", strap["mesh"], Transform3D.IDENTITY)
	for row: Array in [["WheelButtonPivot", "WheelButton", BUTTON_AT, Vector3(-8.5, -8.0, 0.0), Vector3(8.5, 8.0, 5.0)],
			["LatchPivot", "Latch", LATCH_AT, Vector3(-19.0, 0.0, -28.0), Vector3(19.0, 5.0, 2.0)]]:
		var pivot := Node3D.new()
		pivot.name = row[0]
		model.add_child(pivot)
		pivot.position = (row[2] as Vector3) * MM
		var part := ConnectorShapes.mesh_of(func(s: ConnectorShapes.Sink) -> void:
			ConnectorShapes.box(s, "plate" if row[1] == "WheelButton" else "case", row[3], row[4]), paint)
		VectrexParts.hang(pivot, row[1], part["mesh"], Transform3D.IDENTITY)
	print("[VectrexImager] %s: built, %d triangles" % [name, int(built["tris"])])


## The hood as walls round the wheel's room, the plate with the two eye holes behind it, the clear window
## in front, and the snout down its middle.
static func _draw_body(s: ConnectorShapes.Sink) -> void:
	for b: Array in [[-83.0, 50.0, -46.0, 83.0, 53.0, 2.0], [-83.0, -40.0, -46.0, 83.0, -37.0, 2.0],
			[-83.0, -37.0, -46.0, -80.0, 50.0, 2.0], [80.0, -37.0, -46.0, 83.0, 50.0, 2.0],
			[-45.0, 53.0, -58.0, 45.0, 60.0, -8.0], [-19.0, -58.0, -46.0, 19.0, -40.0, -30.0],
			[-83.0, -60.0, -26.0, -39.0, -37.0, 0.0]]:
		ConnectorShapes.box(s, "case", Vector3(b[0], b[1], b[2]), Vector3(b[3], b[4], b[5]))
	# The plate, open at the two eyes.
	for b: Array in [[-80.0, 13.0, 80.0, 50.0], [-80.0, -37.0, 80.0, -11.0], [-80.0, -11.0, -46.0, 13.0], [46.0, -11.0, 80.0, 13.0], [-20.0, -11.0, 20.0, 13.0]]:
		ConnectorShapes.box(s, "plate", Vector3(b[0], b[1], -33.4), Vector3(b[2], b[3], -31.0))
	ConnectorShapes.box(s, "clear", Vector3(-80.0, -37.0, 0.0), Vector3(80.0, 50.0, 1.2))
	ConnectorShapes.box(s, "case", Vector3(-11.0, -40.0, 1.2), Vector3(11.0, 10.0, 15.0))
	ConnectorShapes.box(s, "white", Vector3(-4.0, 8.6, -40.0), Vector3(5.5, 15.0, -33.4))
	ConnectorShapes.post(s, "plate", Vector2.ZERO, 4.5, -31.0, -15.0, 12)
	ConnectorShapes.box(s, "plate", Vector3(-65.0, -73.0, -18.0), Vector3(-57.0, -60.0, -10.0))


## The stiff band over the forehead, its pad, and the strap round the back of the head.
static func _draw_strap(s: ConnectorShapes.Sink) -> void:
	ConnectorShapes.box(s, "case", Vector3(-88.0, 55.0, -52.0), Vector3(88.0, 93.0, -49.4))
	ConnectorShapes.box(s, "pad", Vector3(-44.0, 63.0, -59.0), Vector3(44.0, 84.6, -52.0))
	var last := Vector2(88.0, -50.0)
	for i in range(1, 13):
		var a := PI * float(i) / 12.0
		var next := Vector2(cos(a) * 88.0, -50.0 - sin(a) * 128.0)
		var out := Vector3(cos(a - PI / 24.0), 0.0, -sin(a - PI / 24.0))
		for way: float in [1.0, -1.0]:
			var skin := out * (0.8 * way)
			s.quad("strap", Vector3(last.x, 60.0, last.y) + skin, Vector3(next.x, 60.0, next.y) + skin,
				Vector3(next.x, 87.0, next.y) + skin, Vector3(last.x, 87.0, last.y) + skin, out * way)
		last = next
