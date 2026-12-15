## A hand attachment: the Gyro Set's gyro hands (part 220) or the Block Set's block
## hands (NES-015), a left and a right. Each slips over one of R.O.B.'s black hand
## blocks (its HandSocketAnchor on the robot's GripLAnchor or GripRAnchor) and goes
## where the hand goes. The gyro claws meet at 8 degrees around
## the tube. Empty block pads meet at 2.5 degrees. NesRob stops them earlier
## when a block fills the gap.
class_name RobHandAttachment
extends RobPiece

const SAVE_TYPE := "rob_hand"

## "gyro" or "block".
@export var kind: String = "gyro"
## "l" (the robot's left, +X) or "r".
@export var side: String = "l"


func part() -> String:
	return "%shand_%s" % [kind, side]


func save_type() -> String:
	return SAVE_TYPE


func apply_identity(data: Dictionary) -> void:
	super(data)
	kind = "block" if str(data.get("kind", "gyro")) == "block" else "gyro"
	side = "r" if str(data.get("side", "l")) == "r" else "l"


func identity() -> Dictionary:
	var out := super()
	out["kind"] = kind
	out["side"] = side
	return out


## Where the closing arms stop with this hand on.
func arm_stop_deg() -> float:
	return 8.0 if kind == "gyro" else 2.5


## Where a held gyro's axis (the claw) or block's axis (between the pads) is, in the room.
func claw_global() -> Vector3:
	# Use the wrist's current pose on the contact tick, before the attachment follows.
	if kind == "block" and mode == ON_HAND:
		return (target_xform() * anchor_local("PadAnchor")).origin
	return anchor_global("ClawAnchor" if kind == "gyro" else "PadAnchor")


func _build_primitive() -> void:
	var s := 1.0 if side == "l" else -1.0
	var holder := rig("GyroHand" if kind == "gyro" else "BlockHand")
	var dark := RobPrim.mat(RobPrim.color(variant, "dark"), 0.55)
	# The sleeve over the robot's hand block (45 x 11.5 x 23.5, outward of its inner
	# face), then the claw or the pad toward the middle.
	# It starts 0.4 mm inward of the hand block's inner face (the socket's origin): flush
	# with it, the sleeve's end and the block's face were one plane and z-fought.
	var long := (0.0266 if kind == "gyro" else 0.016) + 0.0004
	RobPrim.box(holder, "Sleeve", Vector3(long, 0.0196 if kind == "gyro" else 0.016, 0.0408 if kind == "gyro" else 0.032),
		Vector3(s * (long * 0.5 - 0.0004), 0.0 if kind == "gyro" else 0.0006, 0), dark)
	if kind == "gyro":
		var claw := anchor_local("ClawAnchor").origin
		# Two prongs either side of the tube's notch.
		for z: float in [-0.011, 0.011]:
			RobPrim.box(holder, "Prong", Vector3(absf(claw.x), 0.006, 0.006), Vector3(claw.x * 0.5, 0, claw.z + z), dark)
	else:
		_build_block_hand(holder, s, dark)
		return
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null:
		var a := RobPrim.aabb_of(rows(), "GyroHand")
		var shape := BoxShape3D.new()
		shape.size = a.size
		col.shape = shape
		col.position = a.get_center()


# Match the NES-015 profile in rob-parts/geom.py. The sleeve stops well
# above the bottom of the head. A single box fills the space under the fan.
func _build_block_hand(holder: Node3D, s: float, dark: Material) -> void:
	var col := get_node("CollisionShape3D") as CollisionShape3D
	var sleeve := BoxShape3D.new()
	sleeve.size = Vector3(0.0164, 0.016, 0.032)
	col.shape = sleeve
	col.position = Vector3(s * 0.0078, 0.0006, 0)
	var pad := anchor_local("PadAnchor").origin
	var face := pad.x + s * 0.0198
	var pad_at := Vector3(face + s * 0.0015, pad.y, 0)
	var pad_size := Vector3(0.003, 0.0236, 0.0304)
	RobPrim.box(holder, "Pad", pad_size, pad_at, RobPrim.mat(Color(0.04, 0.04, 0.04), 0.85))
	RobPrim.collision_box(self, "PadCollision", AABB(pad_at - pad_size * 0.5, pad_size), Transform3D.IDENTITY)
	# Three convex sections follow the curved underside. Extrude the XY
	# profile through the width of the hand and use it for both mesh and hull.
	var head := face + s * 0.003
	var bottom := pad.y - 0.0126
	var profile := PackedVector2Array()
	for i in 4:
		var t := i / 3.0
		profile.append(Vector2(lerpf(0.013 * s, head, t), lerpf(-0.00805, bottom, t * t)))
	for i in 3:
		var a := profile[i]
		var b := profile[i + 1]
		var plan := PackedVector2Array([a, b, Vector2(b.x, 0.00805), Vector2(a.x, 0.00805)])
		if i == 2:
			# The flat foot of the head extends 2.5 mm behind the pad.
			plan.insert(1, Vector2(head + s * 0.0025, bottom))
		var fan := RobPrim.prism(holder, "Fan%d" % i, plan, -0.016, 0.016, dark)
		fan.rotation.x = -PI * 0.5
		var hull := CollisionShape3D.new()
		hull.name = "FanCollision%d" % i
		hull.shape = fan.mesh.create_convex_shape()
		hull.transform = fan.transform
		add_child(hull)


func _find_hand(at: Transform3D, quiet: bool) -> Dictionary:
	var socket := (at * anchor_local("HandSocketAnchor")).origin
	for n: Node in get_tree().get_nodes_in_group(NesRob.GROUP):
		var rob := n as NesRob
		if rob == null or rob.hand_on(side) != null:
			continue
		var grip := rob.grip_anchor(side)
		if grip == null or grip.global_position.distance_to(socket) > HAND_REACH:
			continue
		# The reach is generous, so it can span both hands: it goes on only where its
		# own hand is the nearer (a left one let go at the right hand goes on neither).
		var other := rob.grip_anchor("r" if side == "l" else "l")
		if other != null and other.global_position.distance_to(socket) < grip.global_position.distance_to(socket):
			if not quiet:
				print("[ROB] %s: let go nearer %s's other hand; a %s hand fits only its own" % [name, rob.name, side])
			continue
		return {"mode": ON_HAND, "host": rob, "pose": grip.global_transform * anchor_local("HandSocketAnchor").affine_inverse()}
	return {}


func _hand_at(rob: NesRob) -> void:
	attach_to(rob)


func put_on_rob() -> bool:
	var rob := nearest_rob()
	if rob == null:
		print("[ROB] %s: no R.O.B. within %.0f m" % [name, MENU_REACH])
		return false
	if rob.hand_on(side) != null:
		print("[ROB] %s: %s's %s hand already wears %s" % [name, rob.name, side, rob.hand_on(side).name])
		return false
	attach_to(rob)
	return true


func attach_to(rob: NesRob) -> void:
	_set_mode(ON_HAND, rob, "GripLAnchor" if side == "l" else "GripRAnchor")


func _mode_changed(was: int) -> void:
	if mode == ON_HAND:
		(host() as NesRob).attach_hand(self, side)
	elif was == ON_HAND:
		for n: Node in get_tree().get_nodes_in_group(NesRob.GROUP):
			(n as NesRob).detach_hand(self)


func can_be_taken() -> bool:
	return false
