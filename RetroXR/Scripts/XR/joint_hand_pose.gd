class_name JointHandPose
extends RefCounted

## Puts the xr-tools hand model where a runtime's hand joints are, each finger on
## its own. SteamVR gives joints for the Index and (expected) the Steam Frame
## controllers, but no hand mesh, which is Meta's extension.
##
## Only the joints' POSITIONS are read: which way a joint's axes point is a
## convention this model does not share, and a straight line between two joints is
## not. Bones are turned and never moved, so nobody's finger lengths stretch the
## mesh; the whole hand is sized once by the length of the palm.

const WRIST := XRHandTracker.HAND_JOINT_WRIST
const INDEX_KNUCKLE := XRHandTracker.HAND_JOINT_INDEX_FINGER_PHALANX_PROXIMAL
const MIDDLE_KNUCKLE := XRHandTracker.HAND_JOINT_MIDDLE_FINGER_PHALANX_PROXIMAL
const LITTLE_KNUCKLE := XRHandTracker.HAND_JOINT_PINKY_FINGER_PHALANX_PROXIMAL
## The joints that say where the palm is. Without all of them there is no hand.
const PALM_JOINTS: Array[int] = [WRIST, INDEX_KNUCKLE, MIDDLE_KNUCKLE, LITTLE_KNUCKLE]

## Joint to the model's bone, without its _L / _R.
const BONES := {
	WRIST: "Wrist",
	2: "Thumb_Metacarpal", 3: "Thumb_Proximal", 4: "Thumb_Distal", 5: "Thumb_Tip",
	7: "Index_Proximal", 8: "Index_Intermediate", 9: "Index_Distal", 10: "Index_Tip",
	12: "Middle_Proximal", 13: "Middle_Intermediate", 14: "Middle_Distal", 15: "Middle_Tip",
	17: "Ring_Proximal", 18: "Ring_Intermediate", 19: "Ring_Distal", 20: "Ring_Tip",
	22: "Little_Proximal", 23: "Little_Intermediate", 24: "Little_Distal", 25: "Little_Tip",
}
## Each finger from its knuckle to its tip. The four metacarpals stay in the palm.
const CHAINS: Array[PackedInt32Array] = [
	[2, 3, 4, 5], [7, 8, 9, 10], [12, 13, 14, 15], [17, 18, 19, 20], [22, 23, 24, 25],
]
## A palm this far off the model's size is a bad reading, not a hand.
const SCALE_MIN := 0.75
const SCALE_MAX := 1.3
## Joints closer than this (m) give no direction.
const TOO_CLOSE := 0.002
const NO_PALM := Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)

var _skeleton: Skeleton3D
var _bone := {}
var _rest := {}


## Null when the skeleton is not the hand this knows.
static func of(skeleton: Skeleton3D, hand: int) -> JointHandPose:
	var made := JointHandPose.new()
	made._skeleton = skeleton
	for joint: int in BONES:
		var bone_name := "%s_%s" % [BONES[joint], "L" if hand == 0 else "R"]
		var bone := skeleton.find_bone(bone_name)
		if bone < 0:
			push_warning("[Hands] the hand model has no bone %s: its fingers cannot follow hand joints" % bone_name)
			return null
		made._bone[joint] = bone
		made._rest[joint] = skeleton.get_bone_global_rest(bone)
	return made


## Whether `points` ({joint: position}) say enough to place a hand.
static func places_a_hand(points: Dictionary) -> bool:
	for joint in PALM_JOINTS:
		if not points.has(joint) or not (points[joint] as Vector3).is_finite():
			return false
	return _palm_frame(points[WRIST], points[INDEX_KNUCKLE], points[MIDDLE_KNUCKLE],
		points[LITTLE_KNUCKLE]) != NO_PALM


## Bends the fingers to `points` ({joint: world position}) and answers where the
## skeleton has to be. A finger with a joint missing keeps the pose it had.
func apply(points: Dictionary) -> Transform3D:
	var rest_wrist := _at(WRIST)
	var rest_palm := _palm_frame(rest_wrist, _at(INDEX_KNUCKLE), _at(MIDDLE_KNUCKLE), _at(LITTLE_KNUCKLE))
	var wrist: Vector3 = points[WRIST]
	var palm := _palm_frame(wrist, points[INDEX_KNUCKLE], points[MIDDLE_KNUCKLE], points[LITTLE_KNUCKLE])
	var size := clampf(wrist.distance_to(points[MIDDLE_KNUCKLE])
		/ rest_wrist.distance_to(_at(MIDDLE_KNUCKLE)), SCALE_MIN, SCALE_MAX)
	var placed := Transform3D((palm * rest_palm.transposed()).scaled(Vector3.ONE * size), Vector3.ZERO)
	placed.origin = wrist - placed.basis * rest_wrist

	var to_model := placed.affine_inverse()
	for chain in CHAINS:
		_bend(chain, points, to_model)
	return placed


func _bend(chain: PackedInt32Array, points: Dictionary, to_model: Transform3D) -> void:
	for joint in chain:
		if not points.has(joint) or not (points[joint] as Vector3).is_finite():
			return
	# How far the finger is turned from its rest so far; each bone adds its own bend.
	var turned := Quaternion.IDENTITY
	for i in chain.size() - 1:
		var before := turned
		var rest_way := _at(chain[i + 1]) - _at(chain[i])
		var way: Vector3 = to_model * (points[chain[i + 1]] as Vector3) - to_model * (points[chain[i]] as Vector3)
		if way.length() > TOO_CLOSE:
			turned = (Quaternion((turned * rest_way).normalized(), way.normalized()) * turned).normalized()
		var bone: int = _bone[chain[i]]
		var rest_turn := (_rest[chain[i]] as Transform3D).basis.get_rotation_quaternion()
		var parent := _skeleton.get_bone_global_rest(_skeleton.get_bone_parent(bone)).basis.get_rotation_quaternion()
		_skeleton.set_bone_pose_rotation(bone, (before * parent).inverse() * turned * rest_turn)


## Every bone to its rest, which `apply` takes the wrist and the metacarpals to be at.
func rest() -> void:
	_skeleton.reset_bone_poses()


func _at(joint: int) -> Vector3:
	return (_rest[joint] as Transform3D).origin


## A right-angled frame on the palm: -Z to the middle knuckle, X across the
## knuckles. NO_PALM when the points do not make a palm.
static func _palm_frame(wrist: Vector3, index: Vector3, middle: Vector3, little: Vector3) -> Basis:
	var back := wrist - middle
	var across := index - little
	if back.length() < 0.02 or across.length() < 0.01:
		return NO_PALM
	back = back.normalized()
	across = across - back * across.dot(back)
	if across.length() < 0.005:
		return NO_PALM
	across = across.normalized()
	return Basis(across, back.cross(across), back)
