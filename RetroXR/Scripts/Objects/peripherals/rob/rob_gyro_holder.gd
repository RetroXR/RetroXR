## The gyro holder (Gyro Set part 217): two posts with rubber cups a gyro is parked
## upright in, on a beam keyed into R.O.B.'s slots 4 and 5 (the manual). Its seats
## are GyroSeat4Anchor and GyroSeat5Anchor, each where the robot's hands come down
## facing that slot.
class_name RobGyroHolder
extends RobPiece

const SAVE_TYPE := "rob_gyro_holder"


func part() -> String:
	return "holder"


func save_type() -> String:
	return SAVE_TYPE


func seat_kind() -> String:
	return "gyro"


func seat_names() -> Array[String]:
	return ["GyroSeat4Anchor", "GyroSeat5Anchor"]


func key_anchor() -> String:
	return "Slot4Anchor"


func key_slot() -> int:
	return 4


func key_slots() -> Array[int]:
	return [4, 5]


func _build_primitive() -> void:
	var holder := rig("Holder")
	var light := RobPrim.mat(RobPrim.color(variant, "light"), 0.5)
	var rubber := RobPrim.mat(RobPrim.RUBBER, 0.85)
	var keys: Array[Vector3] = [anchor_local("Slot4Anchor").origin, anchor_local("Slot5Anchor").origin]
	var seats: Array[Vector3] = [anchor_local("GyroSeat4Anchor").origin, anchor_local("GyroSeat5Anchor").origin]
	# The beam between the posts' feet, each post up to its cup, an arm from each
	# post to its key.
	RobPrim.bar(holder, "Beam", Vector2(seats[0].x, seats[0].z), Vector2(seats[1].x, seats[1].z), 0.012, 0.009, 0.0165, light)
	for i in 2:
		var s := seats[i]
		RobPrim.cyl(holder, "Post", 0.007, 0.009, s.y - 0.004, Transform3D(Basis.IDENTITY, Vector3(s.x, (s.y - 0.004) * 0.5, s.z)), light)
		RobPrim.cyl(holder, "Cup", 0.012, 0.008, 0.0086, Transform3D(Basis.IDENTITY, Vector3(s.x, s.y + 0.0003, s.z)), rubber)
		RobPrim.bar(holder, "Arm", Vector2(s.x, s.z), Vector2(keys[i].x, keys[i].z), 0.009, 0.010, 0.030, light)
		RobPrim.box(holder, "Key", Vector3(0.0117, 0.020, 0.004), keys[i] + Vector3(0, -0.011, -0.002), light,
			anchor_local("Slot%dAnchor" % (4 + i)).basis)
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null:
		var shape := BoxShape3D.new()
		var a := RobPrim.aabb_of(rows(), "Holder")
		shape.size = Vector3(0.03, 0.02, a.size.z)
		col.shape = shape
		col.position = Vector3((seats[0].x + seats[1].x) * 0.5, 0.0165, 0)
		for i in 2:
			var post := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = 0.012
			cyl.height = seats[i].y
			post.shape = cyl
			add_child(post)
			post.position = Vector3(seats[i].x, seats[i].y * 0.5, seats[i].z)
