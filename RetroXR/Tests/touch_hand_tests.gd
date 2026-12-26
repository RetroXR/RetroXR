## The game's own hand where the runtime gives no hand mesh: on the runtime's joints
## when there are some (SteamVR: Index, Steam Frame), on the controller's touch
## sensors when there are none. No headset: the joints are made up.
##
##     "$godot" --headless --path RetroXR res://Tests/touch_hand_tests.tscn
##
## NOT covered: what SteamVR really sends for a Frame, and how it looks
## (DevTools/vr/touch_hand_probe).
extends "res://Tests/test_suite.gd"

const Fake := preload("res://DevTools/vr/fake_hand_joints.gd")
const CONTROLLER := XRHandTracker.HAND_TRACKING_SOURCE_CONTROLLER
const NAMES := ["thumb", "index", "middle", "ring", "little"]
const AT := Transform3D(Basis(Vector3(0.48, 0.6, 0.64), 1.1), Vector3(0.3, 1.2, -0.4))
const OPEN := [0.0, 0.0, 0.0, 0.0, 0.0]

var _origin: XROrigin3D
var _pad: XRControllerTracker
var _joints: XRHandTracker
var _ctrl: XRController3D
var _hand: CapsenseHand
var _saved_mode: int


func _ready() -> void:
	suite_tag = "touch_hand"
	_saved_mode = AppPrefs.xr_display_mode
	for hand in 2:
		_test_solver(hand)
	_test_no_hand()
	_build(1)
	await _test_wiring()
	await _test_sensors()
	AppPrefs.xr_display_mode = _saved_mode
	XRServer.remove_tracker(_pad)
	XRServer.remove_tracker(_joints)
	_finish()


func _skeleton(root: Node) -> Skeleton3D:
	return root.find_child("Skeleton3D", true, false) as Skeleton3D


## Degrees between each drawn bone of a finger and the runtime's, the worst.
func _off(skeleton: Skeleton3D, at: Transform3D, hand: int, points: Dictionary, finger: int) -> float:
	var worst := 0.0
	var first: int = Fake.FIRST_JOINT[finger]
	var side := "_L" if hand == 0 else "_R"
	for i in 3:
		var a := skeleton.get_bone_global_pose(skeleton.find_bone(JointHandPose.BONES[first + i] + side)).origin
		var b := skeleton.get_bone_global_pose(skeleton.find_bone(JointHandPose.BONES[first + i + 1] + side)).origin
		var want: Vector3 = points[first + i + 1] - points[first + i]
		worst = maxf(worst, rad_to_deg((at.basis * (b - a)).angle_to(want)))
	return worst


func _test_solver(hand: int) -> void:
	var side := "left" if hand == 0 else "right"
	var model := TouchHand.SCENES[hand].instantiate()
	add_child(model)   # a skeleton outside the tree never marks a moved bone
	model.process_mode = Node.PROCESS_MODE_DISABLED
	var skeleton := _skeleton(model)
	var solver := JointHandPose.of(skeleton, hand)
	_ok(solver != null, "%s/the hand model has every bone the joints name" % side)
	if solver == null:
		model.free()
		return
	solver.rest()
	var lengths := _lengths(skeleton)
	for f in 5:
		# One finger closed and four open: a hand that lumps them together cannot do it.
		var curls := OPEN.duplicate()
		curls[f] = 1.0
		var points := Fake.positions(hand, curls, AT, 1.15)
		var at := solver.apply(points)
		for g in 5:
			var off := _off(skeleton, at, hand, points, g)
			_ok(off < 0.5, "%s/%s closed: the %s goes its own way" % [side, NAMES[f], NAMES[g]], "%.2f deg off" % off)
	var fist := Fake.positions(hand, [1.0, 1.0, 1.0, 1.0, 1.0], AT, 1.15)
	var placed := solver.apply(fist)
	_ok(_lengths(skeleton).is_equal_approx(lengths), "%s/no bone is stretched to somebody's longer fingers" % side)
	var wrist := placed * skeleton.get_bone_global_pose(0).origin
	_ok(wrist.distance_to(fist[XRHandTracker.HAND_JOINT_WRIST]) < 0.0005, "%s/the wrist is on the runtime's" % side)
	var tip := placed * skeleton.get_bone_global_pose(skeleton.find_bone("Middle_Proximal" + ("_L" if hand == 0 else "_R"))).origin
	_ok(tip.distance_to(fist[XRHandTracker.HAND_JOINT_MIDDLE_FINGER_PHALANX_PROXIMAL]) < 0.001,
		"%s/and the middle knuckle, at this hand's size" % side, "%.1f mm" % (tip.distance_to(fist[12]) * 1000.0))
	# The palm the right way out: a closed fingertip is on the palm's side, by SIGN.
	var tip_bone := skeleton.get_bone_global_pose(skeleton.find_bone("Middle_Tip" + ("_L" if hand == 0 else "_R"))).origin
	var knuckle := skeleton.get_bone_global_pose(skeleton.find_bone("Middle_Proximal" + ("_L" if hand == 0 else "_R"))).origin
	_ok((tip_bone.x - knuckle.x) * (1.0 if hand == 0 else -1.0) > 0.02, "%s/a fist closes toward the palm" % side, str(tip_bone))
	# A finger the runtime lost holds its pose; the others go on.
	var lost := Fake.positions(hand, OPEN, AT)
	lost.erase(XRHandTracker.HAND_JOINT_RING_FINGER_TIP)
	placed = solver.apply(lost)
	_ok(_off(skeleton, placed, hand, lost, 1) < 0.5, "%s/with a joint missing the other fingers still move" % side)
	_ok(skeleton.get_bone_pose_rotation(skeleton.find_bone("Ring_Intermediate" + ("_L" if hand == 0 else "_R"))).get_angle() > 0.8,
		"%s/and the finger missing it stays as it was" % side)
	model.free()


func _lengths(skeleton: Skeleton3D) -> Vector3:
	var sum := Vector3.ZERO
	for bone in range(1, skeleton.get_bone_count()):
		sum[bone % 3] += skeleton.get_bone_global_pose(bone).origin.distance_to(
			skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).origin)
	return sum


func _test_no_hand() -> void:
	var points := Fake.positions(1, OPEN, Transform3D.IDENTITY)
	_ok(JointHandPose.places_a_hand(points), "bad/a hand square to the room is a hand")
	var gone := points.duplicate()
	gone.erase(XRHandTracker.HAND_JOINT_PINKY_FINGER_PHALANX_PROXIMAL)
	_ok(not JointHandPose.places_a_hand(gone), "bad/no little knuckle, no hand")
	var heap := {}
	for joint: int in points:
		heap[joint] = Vector3.ZERO
	_ok(not JointHandPose.places_a_hand(heap), "bad/every joint at one point is no hand")
	points[XRHandTracker.HAND_JOINT_WRIST] = Vector3(NAN, 0, 0)
	_ok(not JointHandPose.places_a_hand(points), "bad/a wrist that is not a number is no hand")


func _build(hand: int) -> void:
	_origin = XROrigin3D.new()
	add_child(_origin)
	_pad = XRControllerTracker.new()
	_pad.name = &"right_hand"
	XRServer.add_tracker(_pad)
	_joints = XRHandTracker.new()
	_joints.name = &"/user/hand_tracker/right"
	_joints.type = XRServer.TRACKER_HAND
	XRServer.add_tracker(_joints)
	_ctrl = XRController3D.new()
	_ctrl.name = "Controller"
	_ctrl.tracker = &"right_hand"
	_ctrl.set_script(load("res://Scripts/XR/controller_model.gd"))
	var poke := PokeTip.new()
	poke.name = "PokeTip"
	_ctrl.add_child(poke)
	_origin.add_child(_ctrl)
	_hand = CapsenseHand.new()
	_hand.tracker = &"/user/hand_tracker/right"
	_hand.controller_path = NodePath("../Controller")
	_hand.hand = hand
	_origin.add_child(_hand)
	_pad.set_pose(&"default", Transform3D(Basis.IDENTITY, Vector3(0, 1, 0)), Vector3.ZERO, Vector3.ZERO,
		XRPose.XR_TRACKING_CONFIDENCE_HIGH)


func _settle(seconds := 0.0) -> void:
	if seconds > 0.0:
		await get_tree().create_timer(seconds).timeout
	for i in 3:
		await get_tree().physics_frame
		await get_tree().process_frame


func _test_wiring() -> void:
	AppPrefs.xr_display_mode = AppPrefs.XRDisplayMode.HANDS
	var pointing := Fake.positions(1, [1.0, 0.0, 1.0, 1.0, 1.0], AT)
	Fake.fill(_joints, pointing, CONTROLLER)
	await _settle(CapsenseHand.TOUCH_HAND_DELAY + 0.1)
	var touch := _hand.touch_hand()
	var skeleton := _skeleton(touch)
	_ok(touch.is_visible_in_tree() and touch.on_joints(), "joints/with no mesh the game's hand is drawn on the joints")
	_ok(not bool(_ctrl.get("_display_visible")), "joints/Hands shows it in the controller's place")
	for f in 5:
		var off := _off(skeleton, skeleton.global_transform, 1, pointing, f)
		_ok(off < 0.5, "joints/pointing: the drawn %s is the runtime's" % NAMES[f], "%.2f deg off" % off)
	var wrist := skeleton.global_transform * skeleton.get_bone_global_pose(0).origin
	_ok(wrist.distance_to(pointing[XRHandTracker.HAND_JOINT_WRIST]) < 0.001, "joints/drawn at the runtime's wrist",
		"%.1f mm" % (wrist.distance_to(pointing[XRHandTracker.HAND_JOINT_WRIST]) * 1000.0))
	var drawn := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Index_Tip_R")).origin
	var tip := PokeTip.tip_of(_ctrl)
	_ok(tip.distance_to(drawn) < 0.0005, "joints/the fingertip that is seen is the one that pokes")
	_ok(tip.distance_to(pointing[XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP]) < 0.02, "joints/near the runtime's own",
		"%.1f mm" % (tip.distance_to(pointing[XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP]) * 1000.0))

	AppPrefs.xr_display_mode = AppPrefs.XRDisplayMode.BOTH
	_hand.apply_display_mode()
	_ok(touch.is_visible_in_tree() and bool(_ctrl.get("_display_visible")), "joints/Both shows the controller in it")
	_joints.hand_tracking_source = XRHandTracker.HAND_TRACKING_SOURCE_UNKNOWN
	_hand.apply_display_mode()
	_ok(bool(_ctrl.get("_display_visible")), "joints/also when the runtime does not say where they come from")
	_joints.hand_tracking_source = XRHandTracker.HAND_TRACKING_SOURCE_UNOBSTRUCTED
	_hand.apply_display_mode()
	_ok(not bool(_ctrl.get("_display_visible")), "joints/a camera's hand holds no controller")
	AppPrefs.xr_display_mode = AppPrefs.XRDisplayMode.CONTROLLERS
	await _settle()
	_ok(not touch.is_visible_in_tree(), "joints/Controllers draws no hand")
	AppPrefs.xr_display_mode = AppPrefs.XRDisplayMode.HANDS
	_hand.set_mesh_ready_override(true)
	await _settle()
	_ok(_hand.visible and not touch.visible and not touch.on_joints(), "joints/a runtime with a mesh keeps its own hand")
	_hand.set_mesh_ready_override(null)


func _test_sensors() -> void:
	_joints.has_tracking_data = false
	await _settle(CapsenseHand.TOUCH_HAND_DELAY + 0.1)
	var touch := _hand.touch_hand()
	var skeleton := _skeleton(touch)
	_ok(touch.is_visible_in_tree() and not touch.on_joints(), "sensors/joints gone, the sensors have the hand again")
	var root := touch.get_child(0) as Node3D
	_ok(root.global_position.distance_to(_ctrl.global_position) < 0.15, "sensors/and it is back on the controller",
		"%.0f mm" % (root.global_position.distance_to(_ctrl.global_position) * 1000.0))
	var thumb := skeleton.find_bone("Thumb_Distal_R")
	var index := skeleton.find_bone("Index_Intermediate_R")
	for sensor: Array in [["by_touch", thumb], ["menu_touch", thumb], ["shoulder_touch", index]]:
		await _settle(0.15)
		var free := skeleton.get_bone_pose_rotation(sensor[1])
		_pad.set_input(sensor[0], true)
		await _settle(0.15)
		var moved := rad_to_deg(free.angle_to(skeleton.get_bone_pose_rotation(sensor[1])))
		_ok(moved > 3.0, "sensors/%s bends its finger" % sensor[0], "%.1f deg" % moved)
		_pad.set_input(sensor[0], false)
