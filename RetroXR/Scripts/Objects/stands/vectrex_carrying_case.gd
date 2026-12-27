## VectrexCarryingCase -- GCE's cloth carrying case, a primitive stand-in at the size and in the frame of
## RetroXR-models' gce/vectrex/carrying-case (406 x 380 x 329 mm): open at the top, the front to +Z.
##
## The look of the console stand "vectrex_carrying_case" (StandCatalog), which is what holds the console in
## it: carry the case and the machine comes along. Its flap swings on the back's top edge and its two
## handles hang from the sides; each is taken hold of and stays where it is left.
class_name VectrexCarryingCase
extends Node3D

const MM := 0.001
const CLOTH := Color8(158, 176, 174)
const LINING := Color8(84, 78, 108)
const FLAP_AT := Vector3(0.0, 357.2, -160.0)
const HANDLE_AT := Vector3(165.0, 274.0, 0.0)


func _ready() -> void:
	_build_shell()
	_hinge("FlapHinge", "FlapPivot", Basis.IDENTITY, -112.0, 0.0, Vector3(0.0, 372.0, 40.0), Vector3(320.0, 30.0, 150.0))
	# A handle turns about Z; a hinge turns its target about X, so each hangs in a holder that is turned.
	_hinge("HandleLeftHinge", "HandleLeftPivot", Basis(Vector3.UP, PI * 0.5), 0.0, 150.0, Vector3(-190.0, 200.0, 0.0), Vector3(40.0, 110.0, 180.0))
	_hinge("HandleRightHinge", "HandleRightPivot", Basis(Vector3.UP, -PI * 0.5), 0.0, 150.0, Vector3(190.0, 200.0, 0.0), Vector3(40.0, 110.0, 180.0))


## A hinge over `box` (its middle `at`, mm) that turns the model's `pivot_name` about the X axis of `axle`.
func _hinge(hinge_name: String, pivot_name: String, axle: Basis, low: float, high: float, at: Vector3, box: Vector3) -> void:
	var pivot := find_child(pivot_name, true, false) as Node3D
	if pivot == null:
		push_warning("[VectrexCase] the model has no %s" % pivot_name)
		return
	var turned := pivot
	if axle != Basis.IDENTITY:
		var holder := Node3D.new()
		holder.name = pivot_name + "Axle"
		var parent := pivot.get_parent()
		parent.add_child(holder)
		holder.transform = Transform3D(axle, pivot.position)
		turned = Node3D.new()
		turned.name = "Turn"
		holder.add_child(turned)
		pivot.owner = null
		for part: Node in pivot.find_children("*", "", true, false):
			part.owner = null
		parent.remove_child(pivot)
		turned.add_child(pivot)
		pivot.transform = Transform3D(axle.inverse(), Vector3.ZERO)
	var hinge := VRHinge.new()
	hinge.name = hinge_name
	hinge.target = turned
	hinge.min_deg = low
	hinge.max_deg = high
	hinge.engage_radius = 0.07
	hinge.box_engages = true
	hinge.collision_layer = 0
	hinge.collision_mask = 0
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box * MM
	col.shape = shape
	hinge.add_child(col)
	add_child(hinge)
	hinge.position = at * MM


## A mod's scene brings the model as a child named Shell; the stand-in is built when there is none.
func _build_shell() -> void:
	if has_node("Shell"):
		return
	var paint := {"cloth": CLOTH, "lining": LINING, "web": CLOTH.darkened(0.25)}
	var body := ConnectorShapes.mesh_of(func(s: ConnectorShapes.Sink) -> void:
		ConnectorShapes.box(s, "cloth", Vector3(-165.0, 0.0, -160.0), Vector3(165.0, 356.0, 160.0), ["+y"])
		# The inside, seen from within.
		for w: Array in [[Vector3(-159, 6, -154), Vector3(159, 6, -154), Vector3(159, 356, -154), Vector3(-159, 356, -154), Vector3.BACK],
				[Vector3(-159, 6, 154), Vector3(159, 6, 154), Vector3(159, 356, 154), Vector3(-159, 356, 154), Vector3.FORWARD],
				[Vector3(-159, 6, -154), Vector3(-159, 6, 154), Vector3(-159, 356, 154), Vector3(-159, 356, -154), Vector3.RIGHT],
				[Vector3(159, 6, -154), Vector3(159, 6, 154), Vector3(159, 356, 154), Vector3(159, 356, -154), Vector3.LEFT],
				[Vector3(-159, 6, -154), Vector3(159, 6, -154), Vector3(159, 6, 154), Vector3(-159, 6, 154), Vector3.UP]]:
			s.quad("lining", w[0], w[1], w[2], w[3], w[4])
		for r: Array in [[-165, -160, 165, -154], [-165, 154, 165, 160], [-165, -154, -159, 154], [159, -154, 165, 154]]:
			s.quad("cloth", Vector3(r[0], 356, r[1]), Vector3(r[2], 356, r[1]), Vector3(r[2], 356, r[3]), Vector3(r[0], 356, r[3]), Vector3.UP), paint)
	VectrexParts.hang(self, "Case", body["mesh"], Transform3D.IDENTITY)
	_part("FlapPivot", "Flap", FLAP_AT, func(s: ConnectorShapes.Sink) -> void:
		ConnectorShapes.box(s, "cloth", Vector3(-168.0, 0.0, 0.0), Vector3(168.0, 2.4, 322.0))
		ConnectorShapes.box(s, "cloth", Vector3(-168.0, -46.0, 321.6), Vector3(168.0, 2.4, 324.0)), paint)
	for side: float in [-1.0, 1.0]:
		_part("HandleLeftPivot" if side < 0.0 else "HandleRightPivot", "HandleLeft" if side < 0.0 else "HandleRight",
			Vector3(side * HANDLE_AT.x, HANDLE_AT.y, 0.0), func(s: ConnectorShapes.Sink) -> void:
				for z: float in [-88.0, 88.0]:
					ConnectorShapes.box(s, "web", Vector3(minf(0.0, side * 1.8), -100.0, z - 16.0), Vector3(maxf(0.0, side * 1.8), 44.0, z + 16.0))
				ConnectorShapes.box(s, "web", Vector3(minf(0.0, side * 22.0), -128.0, -104.0), Vector3(maxf(0.0, side * 22.0), -100.0, 104.0)), paint)


func _part(pivot_name: String, part: String, at: Vector3, draw: Callable, paint: Dictionary) -> void:
	var pivot := Node3D.new()
	pivot.name = pivot_name
	add_child(pivot)
	pivot.position = at * MM
	VectrexParts.hang(pivot, part, ConnectorShapes.mesh_of(draw, paint)["mesh"], Transform3D.IDENTITY)
