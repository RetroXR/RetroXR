## HandRig: the xr-tools hand's fingers as joints with angles and limits, and where each fingertip comes to rest.
##
## Pure numbers, no nodes: read once off a hand (`of`), then usable on a worker thread. Everything is in the frame of
## the hand's root node: a hand held out to be shaken, fingers along -Z, thumb up (+Y), the right palm facing -X.
##
## A finger is an array of angles in degrees, 0 all the way = the model's "Straight" pose:
##   fingers  [spread, knuckle, middle joint]   (the end joint follows the middle one, as a tendon has it)
##   thumb    [across the palm, down, knuckle, end joint]
class_name HandRig
extends RefCounted

const THUMB := &"Thumb"
const INDEX := &"Index"
const MIDDLE := &"Middle"
const RING := &"Ring"
const LITTLE := &"Little"
const FINGERS: Array[StringName] = [THUMB, INDEX, MIDDLE, RING, LITTLE]
## The fingers with no button of their own on most pads.
const WRAPPERS: Array[StringName] = [INDEX, MIDDLE, RING, LITTLE]

const FINGER_MIN: Array[float] = [-14.0, -18.0, 2.0]
const FINGER_MAX: Array[float] = [14.0, 92.0, 108.0]
const FINGER_REST: Array[float] = [0.0, 32.0, 38.0]
const THUMB_MIN: Array[float] = [-22.0, -32.0, -8.0, -12.0]
const THUMB_MAX: Array[float] = [55.0, 34.0, 55.0, 78.0]
const THUMB_REST: Array[float] = [10.0, 0.0, 14.0, 18.0]
## The end joint's share of the middle joint's bend.
const DISTAL_SHARE := 0.62
## The thumb rolls to face the fingers as it crosses the palm.
const OPPOSE_SHARE := 0.6

## Skin to bone, measured off the model: fingertip pad, thumb pad, a finger's inside, the palm.
const PAD := 0.0080
const THUMB_PAD := 0.0092
const FINGER_FLESH := 0.0115
const PALM_FLESH := 0.0200
## How far along the last bone the pad is.
const PAD_ALONG := 0.68

const STRAIGHT := "res://addons/godot-xr-tools/hands/animations/%s/Straight.res"

var left := false
## finger -> {bones: PackedInt32Array, local: Array[Transform3D] (straight), base: Transform3D (its first joint's
## parent), tip: float (length of the last bone), flex: Vector3, across: Vector3, palmar: Vector3}
var chains := {}
## The palm's skin at the knuckles and half way to the wrist, by finger: points, root frame.
var palm: PackedVector3Array = []
## Out of the palm.
var palm_normal := Vector3.LEFT


## Read the hand under `root` (HeldToolHand.make_hand's).
static func of(root: Node3D, is_left: bool) -> HandRig:
	var rig := HandRig.new()
	rig.left = is_left
	var skeleton := root.find_child("Skeleton3D", true, false) as Skeleton3D
	var to_root := Transform3D.IDENTITY
	var up: Node = skeleton
	while up != root:
		to_root = (up as Node3D).transform * to_root
		up = up.get_parent()
	var straight := HeldToolHand.rotations_of(STRAIGHT, is_left, skeleton)
	var side := "_L" if is_left else "_R"
	var mirror := -1.0 if is_left else 1.0
	rig.palm_normal = Vector3(-mirror, 0.0, 0.0)
	var wrist := to_root * skeleton.get_bone_global_rest(skeleton.find_bone("Wrist" + side))
	for finger in FINGERS:
		var thumb := finger == THUMB
		var names := PackedStringArray(["Metacarpal", "Proximal", "Distal", "Tip"] if thumb
			else ["Metacarpal", "Proximal", "Intermediate", "Distal", "Tip"])
		var bones := PackedInt32Array()
		var local: Array[Transform3D] = []
		for n in names:
			var bone := skeleton.find_bone(finger + "_" + n + side)
			bones.append(bone)
			var rest := skeleton.get_bone_rest(bone)
			local.append(Transform3D(Basis(straight.get(bone, rest.basis.get_rotation_quaternion()) as Quaternion), rest.origin))
		var tip := local[-1].origin.length()
		local.remove_at(local.size() - 1)
		bones.remove_at(bones.size() - 1)
		var base := wrist
		if not thumb:
			# A finger's metacarpal is the palm: it does not move.
			base = wrist * local[0]
			for part: float in [0.45, 1.0]:
				rig.palm.append(base * (local[1].origin * part + Vector3(-mirror, 0.0, 0.0) * PALM_FLESH))
			local.remove_at(0)
			bones.remove_at(0)
		# A mirrored turn keeps its X and flips its Y and Z. "across" spreads a finger about its palm-to-back line;
		# the thumb crosses the palm about the line square to its bend.
		var flex := Vector3(-0.87, 0.0, 0.5 * mirror).normalized() if thumb else Vector3(0.0, 0.0, mirror)
		rig.chains[finger] = {"bones": bones, "local": local, "base": base, "tip": tip, "flex": flex,
			"across": Vector3(0.5, 0.0, 0.87 * mirror).normalized() if thumb else Vector3.RIGHT,
			"palmar": flex.cross(Vector3.UP).normalized()}
	return rig


static func lowest(finger: StringName) -> Array[float]:
	return THUMB_MIN if finger == THUMB else FINGER_MIN


static func highest(finger: StringName) -> Array[float]:
	return THUMB_MAX if finger == THUMB else FINGER_MAX


static func resting(finger: StringName) -> Array[float]:
	return THUMB_REST if finger == THUMB else FINGER_REST


## Each joint's own rotation for these angles, in the order of the chain's bones.
func turns(finger: StringName, q: Array) -> Array[Quaternion]:
	var c: Dictionary = chains[finger]
	var local: Array[Transform3D] = c["local"]
	var flex: Vector3 = c["flex"]
	var across: Vector3 = c["across"]
	var out: Array[Quaternion] = []
	if finger == THUMB:
		var roll := Quaternion(Vector3.UP, deg_to_rad(-float(q[0]) * OPPOSE_SHARE) * (-1.0 if left else 1.0))
		out.append(local[0].basis.get_rotation_quaternion() * Quaternion(across, deg_to_rad(q[0]))
			* Quaternion(flex, deg_to_rad(q[1])) * roll)
		out.append(local[1].basis.get_rotation_quaternion() * Quaternion(flex, deg_to_rad(q[2])))
		out.append(local[2].basis.get_rotation_quaternion() * Quaternion(flex, deg_to_rad(q[3])))
	else:
		out.append(local[0].basis.get_rotation_quaternion() * Quaternion(across, deg_to_rad(q[0]))
			* Quaternion(flex, deg_to_rad(q[1])))
		out.append(local[1].basis.get_rotation_quaternion() * Quaternion(flex, deg_to_rad(q[2])))
		out.append(local[2].basis.get_rotation_quaternion() * Quaternion(flex, deg_to_rad(float(q[2]) * DISTAL_SHARE)))
	return out


## Each joint's place for these angles, root frame.
func joints(finger: StringName, q: Array) -> Array[Transform3D]:
	var c: Dictionary = chains[finger]
	var local: Array[Transform3D] = c["local"]
	var at: Transform3D = c["base"]
	var out: Array[Transform3D] = []
	var rot := turns(finger, q)
	for i in rot.size():
		at = at * Transform3D(Basis(rot[i]), local[i].origin)
		out.append(at)
	return out


## [where the fingertip's pad is, the way it faces], root frame.
func pad(finger: StringName, q: Array) -> Array[Vector3]:
	var last: Transform3D = joints(finger, q)[-1]
	var c: Dictionary = chains[finger]
	var palmar := last.basis * (c["palmar"] as Vector3)
	return [last * Vector3(0.0, float(c["tip"]) * PAD_ALONG, 0.0) + palmar * (THUMB_PAD if finger == THUMB else PAD), palmar]


## Points on the inside of the finger, from the knuckle to the tip: [point, joint it hangs from].
func inside(finger: StringName, q: Array) -> Array:
	var c: Dictionary = chains[finger]
	var local: Array[Transform3D] = c["local"]
	var out := []
	var js := joints(finger, q)
	for i in js.size():
		var last := i == js.size() - 1
		var length: float = float(c["tip"]) if last else local[i + 1].origin.length()
		var flesh := (THUMB_PAD if finger == THUMB else PAD) if last else FINGER_FLESH
		for part: float in [0.3, 0.75]:
			out.append([js[i] * (Vector3(0.0, length * part, 0.0) + (c["palmar"] as Vector3) * flesh), i])
	return out


## Bend `finger` until its pad lies at `target` facing against `normal` (both root frame), from the angles `q`.
## Returns the new angles; how near it came is `reach`.
func solve(finger: StringName, target: Vector3, normal: Vector3, q: Array, rounds := 9) -> Array:
	var low := lowest(finger)
	var high := highest(finger)
	var rest := resting(finger)
	var n := low.size()
	var now := q.duplicate()
	for _round in rounds:
		var at := pad(finger, now)
		var miss := target - at[0]
		var turn := -normal - at[1]
		# Damped least squares: position in units of 1 mm, facing and comfort far behind it.
		var jac: Array = []
		for k in n:
			var step := now.duplicate()
			step[k] = float(step[k]) + 0.5
			var there := pad(finger, step)
			jac.append([(there[0] - at[0]) * 2.0, (there[1] - at[1]) * 2.0])
		var a: Array = []
		var b: Array = []
		for r in n:
			var row: Array = []
			for k in n:
				row.append((jac[r][0] as Vector3).dot(jac[k][0]) * 1e6 + (jac[r][1] as Vector3).dot(jac[k][1]) * FACING
					+ ((COMFORT + 0.004) if r == k else 0.0))
			a.append(row)
			b.append((jac[r][0] as Vector3).dot(miss) * 1e6 + (jac[r][1] as Vector3).dot(turn) * FACING
				+ (rest[r] - float(now[r])) * COMFORT)
		var step_by := _linear(a.duplicate(true), b.duplicate())
		# A joint at its limit that would go on past it takes no part: the others are solved again without it, or they
		# count on a turn it never makes and the finger ends far from anything.
		for _again in n - 1:
			var held := false
			for k in n:
				var goes := float(now[k]) + float(step_by[k])
				if a[k][k] < STOPPED and ((goes < low[k] and float(now[k]) <= low[k] + 0.01) or (goes > high[k] and float(now[k]) >= high[k] - 0.01)):
					for r in n:
						a[k][r] = 0.0
						a[r][k] = 0.0
					a[k][k] = STOPPED
					b[k] = 0.0
					held = true
			if not held:
				break
			step_by = _linear(a.duplicate(true), b.duplicate())
		var moved := 0.0
		for k in n:
			var next := clampf(float(now[k]) + clampf(step_by[k], -25.0, 25.0), low[k], high[k])
			moved = maxf(moved, absf(next - float(now[k])))
			now[k] = next
		if moved < 0.05:
			break
	return now


## Weights of `solve`: how much the pad's facing counts, and each joint's wish to stay near its resting angle.
const FACING := 2.0
const COMFORT := 0.0004
## What `solve` puts on the diagonal for a joint that is out of it.
const STOPPED := 1e12


## How far `finger`'s pad is from `target` at these angles (m).
func reach(finger: StringName, target: Vector3, q: Array) -> float:
	return pad(finger, q)[0].distance_to(target)


## a x = b for a small symmetric positive a.
static func _linear(a: Array, b: Array) -> Array:
	var n := b.size()
	for i in n:
		var p: float = a[i][i]
		for r in range(i + 1, n):
			var f: float = float(a[r][i]) / p
			if f == 0.0:
				continue
			for k in range(i, n):
				a[r][k] -= f * float(a[i][k])
			b[r] -= f * float(b[i])
	var x := []
	x.resize(n)
	for i in range(n - 1, -1, -1):
		var s: float = b[i]
		for k in range(i + 1, n):
			s -= float(a[i][k]) * float(x[k])
		x[i] = s / float(a[i][i])
	return x
