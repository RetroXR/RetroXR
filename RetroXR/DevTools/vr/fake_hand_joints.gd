## Hand joints as an OpenXR runtime reports them, for a hand of its own size (not the
## game's model): each finger curled by its own amount. For touch_hand_tests and
## touch_hand_probe.
extends RefCounted

## [knuckle or thumb base, segment lengths] in metres, for a right hand held out to be
## shaken: fingers along -Z, thumb side +Y, the palm facing -X.
const FINGERS := [
	[Vector3(-0.012, 0.024, -0.026), [0.046, 0.034, 0.024]],
	[Vector3(0.004, 0.026, -0.098), [0.044, 0.025, 0.021]],
	[Vector3(0.006, 0.003, -0.102), [0.049, 0.030, 0.022]],
	[Vector3(0.003, -0.018, -0.096), [0.044, 0.028, 0.022]],
	[Vector3(-0.003, -0.037, -0.086), [0.034, 0.020, 0.020]],
]
const FIRST_JOINT := [2, 7, 12, 17, 22]


## `curls`: 0 straight to 1 closed, for thumb, index, middle, ring, little.
## {XRHandTracker joint: position in `at`}.
static func positions(hand: int, curls: Array, at: Transform3D, longer := 1.0) -> Dictionary:
	var out := {XRHandTracker.HAND_JOINT_WRIST: Vector3.ZERO, XRHandTracker.HAND_JOINT_PALM: Vector3(0, 0, -0.06)}
	for f in 5:
		var p: Vector3 = FINGERS[f][0]
		var way := Vector3(-0.25, 0.6, -0.75).normalized() if f == 0 else Vector3.FORWARD
		var hinge := Vector3(-0.585, 0.5, 0.595).normalized() if f == 0 else Vector3.UP
		var most: Array = [15.0, 45.0, 60.0] if f == 0 else [80.0, 95.0, 60.0]
		if f > 0:
			out[int(FIRST_JOINT[f]) - 1] = Vector3(p.x * 0.5, p.y * 0.6, -0.03)
		for i in 3:
			out[int(FIRST_JOINT[f]) + i] = p
			way = way.rotated(hinge, deg_to_rad(float(most[i]) * float(curls[f])))
			p += way * float(FINGERS[f][1][i]) * longer
		out[int(FIRST_JOINT[f]) + 3] = p
	for joint: int in out:
		var v: Vector3 = out[joint]
		out[joint] = at * (Vector3(-v.x, v.y, v.z) if hand == 0 else v)
	return out


## The same, put on `tracker` the way the engine fills it.
static func fill(tracker: XRHandTracker, points: Dictionary, source: int) -> void:
	var flags := XRHandTracker.HAND_JOINT_FLAG_POSITION_VALID | XRHandTracker.HAND_JOINT_FLAG_ORIENTATION_VALID
	for joint in XRHandTracker.HAND_JOINT_MAX:
		tracker.set_hand_joint_flags(joint, flags if points.has(joint) else 0)
		if points.has(joint):
			# A turn that means nothing: only positions may be read.
			tracker.set_hand_joint_transform(joint,
				Transform3D(Basis(Vector3(1, 2, 3).normalized(), joint * 0.7), points[joint]))
	tracker.hand_tracking_source = source as XRHandTracker.HandTrackingSource
	tracker.has_tracking_data = true
	tracker.set_pose(&"default", tracker.get_hand_joint_transform(XRHandTracker.HAND_JOINT_PALM),
		Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)
