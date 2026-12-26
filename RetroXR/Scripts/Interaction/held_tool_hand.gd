## HeldToolHand — the hand drawn on a held stylus or the Pico's pen: the xr-tools hand posed as one holds a pencil, the
## tool between the tips of thumb and index finger and back over the web of the thumb. It stands on the TOOL, so however
## its stick has turned it (HeldToolTurn) the fingers are round it, and it lies as near as that lets it to the way the
## real hand is turned.
##
## THE INDEX FINGER LIFTS: taken off the trigger (neither on it nor near it), it straightens off the tool, the thumb and
## the rest still round it, and the hand pokes from ITS tip instead of the tool's (PokeTip asks finger_of), until it
## comes back. Never while the tool's tip is pressed on something, so no stroke breaks off; never on a controller that
## has not yet told a finger on its trigger, which may have no sensor to tell one with.
##
## The hand that follows the controller is not drawn meanwhile (CapsenseHand).
##
## Not drawn with OPTIONS > General "Hide Hand Holding a Stylus" on, with XR Display on Controllers, or where there is
## no grip pose to hold it by (HeldToolTurn's `hand`).
class_name HeldToolHand
extends Node

const POSE := "res://addons/godot-xr-tools/hands/animations/%s/Pinch Tight.res"
## Where the index finger goes, lifted.
const LIFTED_POSE := "res://addons/godot-xr-tools/hands/animations/%s/Sign_Point.res"
## Off the trigger this long before it lifts (s), so that moving to the stick and back does not.
const LIFT_AFTER := 0.15
## The finger goes all the way in 1 / this many seconds.
const LIFT_SPEED := 9.0
## How far from its tip the fingers hold it (m).
const PINCH := 0.030

var _tool: XRToolsPickable = null
var _length := 0.0
var _holder: HeldToolTurn = null
## [left, right]: a plain Node3D on the tool, so that HeldToolPlant moves it with what else is drawn of the tool.
var _hands: Array[Node3D] = [null, null]
var _lines: Array[Dictionary] = [{}, {}]
var _seated := Vector3.INF
var _lift := 0.0
var _off_trigger := 0.0
## Trackers whose trigger has told a finger on it.
static var _senses: Dictionary = {}


## Put one on `tool` (once, from its _ready), `length` long, whose stick `turn` reads.
static func attach(tool: XRToolsPickable, length: float, turn: HeldToolTurn) -> HeldToolHand:
	var made := HeldToolHand.new()
	made.name = "HeldToolHand"
	made._tool = tool
	made._length = length
	made._holder = turn
	tool.add_child(made)
	return made


func _process(delta: float) -> void:
	var ctrl := _holder.hand if is_instance_valid(_holder) else null
	var wanted := ctrl != null and not AppPrefs.stylus_hide_hand \
		and ControllerArt.display_mode() != AppPrefs.XRDisplayMode.CONTROLLERS
	var side := 0 if ctrl != null and ctrl.tracker == &"left_hand" else 1
	for i in 2:
		if is_instance_valid(_hands[i]):
			_hands[i].visible = wanted and i == side
	if not wanted:
		_seated = Vector3.INF
		_off_trigger = 0.0
		_lift = 0.0
		return
	_move_finger(ctrl, delta)
	var now := Vector3(AppPrefs.stylus_tilt, AppPrefs.stylus_turn, side)
	# Pressed on something, HeldToolPlant moves the hand with the tool and puts it back where it found it.
	if now == _seated or (_seated != Vector3.INF and _pressed()):
		_pose_finger(side)
		return
	_seated = now
	if not is_instance_valid(_hands[side]):
		_hands[side] = make_hand(side == 0)
		_lines[side] = pencil_line(_hands[side], side == 0)
		_tool.add_child(_hands[side])
	var tip: Vector3 = _tool.get("tip_local")
	_hands[side].transform = seat(tip, _length, _lines[side], side == 0, AppPrefs.stylus_tilt, AppPrefs.stylus_turn)
	_pose_finger(side)


func _move_finger(ctrl: XRController3D, delta: float) -> void:
	var on := ctrl.is_button_pressed(&"trigger_touch") or ctrl.get_float(&"trigger") > 0.05
	if on:
		_senses[ctrl.tracker] = true
	if on or ctrl.is_button_pressed(&"trigger_proximity") or not _senses.has(ctrl.tracker):
		_off_trigger = 0.0
	else:
		_off_trigger += delta
	var up := _off_trigger >= LIFT_AFTER and (_lift > 0.0 or not _pressed())
	_lift = move_toward(_lift, 1.0 if up else 0.0, LIFT_SPEED * delta)


func _pressed() -> bool:
	var plant := _tool.get_node_or_null(^"HeldToolPlant") as HeldToolPlant
	return plant != null and plant.is_planted()


func _pose_finger(side: int) -> void:
	var fingers: Dictionary = _lines[side]["finger"]
	var skeleton: Skeleton3D = _lines[side]["skeleton"]
	for bone: int in fingers:
		skeleton.set_bone_pose_rotation(bone, (fingers[bone][0] as Quaternion).slerp(fingers[bone][1], smoothstep(0.0, 1.0, _lift)))


## The lifted index fingertip of the hand drawn on `tool`, in the world, or null while the tool itself pokes.
static func finger_of(tool: Node3D) -> Variant:
	var drawn := tool.get_node_or_null(^"HeldToolHand") as HeldToolHand
	if drawn == null or drawn._lift < 0.5:
		return null
	for i in 2:
		if is_instance_valid(drawn._hands[i]) and drawn._hands[i].visible:
			var skeleton: Skeleton3D = drawn._lines[i]["skeleton"]
			return skeleton.global_transform * skeleton.get_bone_global_pose(drawn._lines[i]["tip"]).origin
	return null


## The posed hand under a plain Node3D.
static func make_hand(left: bool) -> Node3D:
	var root := Node3D.new()
	root.name = "PencilHandLeft" if left else "PencilHandRight"
	# The model alone, out of the xr-tools hand: that one's script places it at the controller and plays its own poses.
	var scene := TouchHand.SCENES[0 if left else 1].instantiate() as Node3D
	var skeleton := scene.find_child("Skeleton3D", true, false) as Skeleton3D
	var model: Node = skeleton
	while model.get_parent() != scene:
		model = model.get_parent()
	scene.remove_child(model)
	scene.free()
	model.propagate_call("set_owner", [null])
	for player: Node in model.find_children("*", "AnimationPlayer", true, false):
		player.free()
	root.add_child(model)
	skeleton.reset_bone_poses()
	var pose := rotations_of(POSE, left, skeleton)
	for bone: int in pose:
		skeleton.set_bone_pose_rotation(bone, pose[bone])
	for mesh: Node in model.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_override = TouchHand.MATERIAL
		mesh.add_to_group("outline_exclude")
	return root


## Each bone's rotation in a pose of the xr-tools hand: {bone: Quaternion}.
static func rotations_of(path: String, left: bool, skeleton: Skeleton3D) -> Dictionary:
	var out := {}
	var pose := load(path % ("left" if left else "right")) as Animation
	for t in pose.get_track_count():
		var bone := skeleton.find_bone(str(pose.track_get_path(t)).get_slice(":", 1))
		if bone >= 0 and pose.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			out[bone] = pose.track_get_key_value(t, 0)
	return out


## Where a pencil lies in a hand of make_hand's, in that hand's frame: {"pinch": between the fingertips, "back": the way
## its blunt end points, over the web of the thumb, "skeleton", "tip": the index tip's bone, "finger": {index bone:
## [its rotation round the tool, lifted]}}.
static func pencil_line(root: Node3D, left: bool) -> Dictionary:
	var skeleton := root.find_child("Skeleton3D", true, false) as Skeleton3D
	var to_root := Transform3D.IDENTITY
	var up: Node = skeleton
	while up != root:
		to_root = (up as Node3D).transform * to_root
		up = up.get_parent()
	var at := func(bone: String) -> Vector3:
		return to_root * skeleton.get_bone_global_pose(skeleton.find_bone(bone + ("_L" if left else "_R"))).origin
	var pinch: Vector3 = ((at.call("Thumb_Tip") as Vector3) + (at.call("Index_Tip") as Vector3)) * 0.5
	var web: Vector3 = (at.call("Thumb_Proximal") as Vector3).lerp(at.call("Index_Proximal"), 0.5) + Vector3.UP * WEB_LIFT
	var finger := {}
	var lifted := rotations_of(LIFTED_POSE, left, skeleton)
	for bone: int in lifted:
		if skeleton.get_bone_name(bone).begins_with("Index_"):
			finger[bone] = [skeleton.get_bone_pose_rotation(bone), lifted[bone]]
	return {"pinch": pinch, "back": (web - pinch).normalized(), "skeleton": skeleton,
		"tip": skeleton.find_bone("Index_Tip" + ("_L" if left else "_R")), "finger": finger}


## The shaft lies ON the web, this far over the line of the bones (m).
const WEB_LIFT := 0.018


## The pencil hand's transform in the tool's frame: its pencil line on the tool's axis, PINCH from the tip, turned
## the least it can be from the real hand. That one is round the controller's handle as the grip pose has
## it: across the palm X, the thumb's side its -Z, the knuckles' way its -Y.
static func seat(tip: Vector3, length: float, line: Dictionary, left: bool, tilt: float, turn: float) -> Transform3D:
	var along := tip.normalized()
	var held := Stylus.hold_in_body(tip, Transform3D.IDENTITY, Stylus.tip_reach(length))
	var grip := held.basis * Stylus.down_handle(Transform3D.IDENTITY, left, tilt, turn).basis.inverse()
	var real := grip * Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
	var back: Vector3 = real * (line["back"] as Vector3)
	# Onto the shaft the shortest way, which is also the least it can be turned from `real`.
	var basis := Basis(Quaternion(back, -along)) * real if back.dot(-along) > -0.9999 \
		else Basis(along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized(), PI) * real
	return Transform3D(basis, tip - along * minf(PINCH, length * 0.5) - basis * (line["pinch"] as Vector3))
