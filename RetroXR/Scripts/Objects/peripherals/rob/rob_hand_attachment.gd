## A hand attachment: the Gyro Set's gyro hands (part 220) or the Block Set's block
## hands (NES-015), a left and a right. Each slips over one of R.O.B.'s black hand
## blocks (its HandSocketAnchor on the robot's GripLAnchor or GripRAnchor) and goes
## where the hand goes. With a matched pair on, the closing arms stop where the claws
## or pads meet (the model's ArmStopAnchor: 8 degrees open for the gyro hands, 2.5
## for the block hands) and whatever is between them is held: a gyro by its tube, a
## block by its sides.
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


## Where a held gyro's axis (the claw) or block's side (the pad) is, in the room.
func claw_global() -> Vector3:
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
		var pad := anchor_local("PadAnchor").origin
		RobPrim.box(holder, "Hanger", Vector3(0.004, absf(pad.y) + 0.008, 0.012), Vector3(s * -0.004, pad.y * 0.5, 0), dark)
		RobPrim.box(holder, "Pad", Vector3(0.003, 0.016, 0.030), Vector3(pad.x * 0.72, pad.y, 0), dark)
		RobPrim.bar(holder, "Reach", Vector2(s * -0.004, 0), Vector2(pad.x * 0.72, 0), 0.010, 0.003, pad.y, dark)
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null:
		var a := RobPrim.aabb_of(rows(), "GyroHand" if kind == "gyro" else "BlockHand")
		var shape := BoxShape3D.new()
		shape.size = a.size
		col.shape = shape
		col.position = a.get_center()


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
