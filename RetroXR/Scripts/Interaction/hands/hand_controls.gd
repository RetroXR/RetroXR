## HandControls: every control on a held device that a finger can be drawn on, and where that finger touches it.
##
## Nothing here is written per device. A pad already says what moves on it (its ControlAnimator, its ControlPoke
## targets, a gun's trigger, a VRButton's cap), a mod's pad through the same members, so that is what is read. And
## whether a control is pressed is read off the control itself: a cap that has left its rest is down, whoever moved it.
##
## An entry: node, rest (its transform at rest), dir (into the shell), both in its parent's frame; kind (CAP, ROCKER,
## STICK, TRIGGER); slot (&"stick_l", &"stick_r", &"dpad", &"dpad2" or &""); contact (the point touched, node frame);
## radius (across the top), height (how far it stands along -dir, m).
class_name HandControls
extends RefCounted

enum { CAP, ROCKER, STICK, TRIGGER }

## A cap that has moved this far (m), or a rocker or stick turned this far (rad), is being used.
const MOVED := 0.0002
const TURNED := 0.026
## How far out from a rocker's middle the finger goes to push an arm, of its radius.
const ARM := 0.62


static func of(device: Node3D) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var anim := device.get(&"_anim") as ControlAnimator
	if anim != null:
		for e: Dictionary in anim.buttons:
			_add(out, device, e.get("node"), e.get("rest"), e.get("dir", anim.press_dir), CAP)
		for slot: StringName in [&"dpad", &"dpad2", &"stick_l", &"stick_r"]:
			var e: Dictionary = anim.get(slot)
			if not e.is_empty():
				_add(out, device, e.get("node"), e.get("rest"), anim.press_dir,
					ROCKER if slot in [&"dpad", &"dpad2"] else STICK, slot)
	var trigger := device.get(&"_trigger_pivot") as Node3D
	if trigger != null:
		var at: Variant = device.get(&"_trigger_rest")
		_add(out, device, trigger, at if at is Transform3D else trigger.transform, Vector3.BACK, TRIGGER)
	var lone: Variant = device.get(&"_stick")   # the Nunchuk's
	if lone is Node3D and device.get(&"_stick_rest") is Transform3D:
		var rest: Transform3D = device.get(&"_stick_rest")
		_add(out, device, lone, rest, -rest.basis.y.normalized(), STICK, &"stick_l")
	var knob: Variant = device.get(&"_knob")   # one that leans, twists and slides (the Channel F's)
	if knob is Node3D and device.get(&"_knob_rest") is Transform3D:
		_add(out, device, knob, device.get(&"_knob_rest"), Vector3.DOWN, STICK, &"stick_l")
	var cross: Variant = device.get(&"_dpad")   # a remote's or a gun's own (a pad's is a Dictionary, read above)
	if cross is Node3D and device.get(&"_dpad_rest") is Transform3D:
		_add(out, device, cross, device.get(&"_dpad_rest"),
			LightGun.DPAD_PRESS if device is LightGun else Vector3.DOWN, ROCKER, &"dpad")
	var poke := device.get(&"_poke") as ControlPoke
	if poke != null:
		for t: Dictionary in poke.targets:
			_add(out, device, t.get("node"), t.get("rest"), t.get("dir", Vector3.DOWN), ROCKER if t.has("rocker") else CAP)
	var caps: Variant = device.get(&"_anim_btns")   # guns and mice
	if caps is Array:
		for e: Variant in caps:
			if e is Dictionary:
				_add(out, device, e.get("node"), e.get("rest"), e.get("dir", Vector3.DOWN), CAP)
	for b: Node in device.find_children("*", "VRButton", true, false):
		var cap := (b as VRButton).cap_at_rest()
		if not cap.is_empty() and _own(device, b):
			_add(out, device, cap["node"], cap["rest"], cap["dir"], CAP)
	return out


static func _add(out: Array[Dictionary], device: Node3D, node: Variant, rest: Variant, dir: Variant, kind: int,
		slot := &"") -> void:
	if not is_instance_valid(node) or not node is Node3D or not rest is Transform3D or not dir is Vector3:
		return
	var part := node as Node3D
	if part == device or not device.is_ancestor_of(part) or (dir as Vector3).length() < 0.001:
		return
	for e: Dictionary in out:
		if e["node"] == part:
			return
	var box := ControlPoke.box_of(part)
	if box.size.length() < 0.0001:
		return
	var home: Transform3D = rest
	var into := (home.basis.inverse() * (dir as Vector3)).normalized()
	# The top of the control: the middle of its box's face, brought down onto the mesh where a ray meets it.
	var half := (box.size * 0.5 * into.abs()).length() if into.abs()[into.abs().max_axis_index()] > 0.999 \
		else (box.size * 0.5).dot(into.abs())
	var top := box.get_center() - into * half
	if part is MeshInstance3D and kind != STICK:
		var hit := MeshArraysCache.ray((part as MeshInstance3D).mesh, top - into * half * 0.5, into)
		if not hit.is_empty():
			top = hit["position"]
	var across := 0.0
	for i in 8:
		var d := box.get_endpoint(i) - box.get_center()
		across = maxf(across, (d - into * d.dot(into)).length())
	var size := (part.get_parent() as Node3D).global_basis.get_scale().x * home.basis.get_scale().x
	out.append({"node": part, "rest": home, "dir": (dir as Vector3).normalized(), "kind": kind, "slot": slot,
		"contact": top, "radius": across * 0.72 * size, "height": half * 2.0 * size, "name": str(part.name)})


## Whether `node` is the device's own, not part of something plugged into it.
static func _own(device: Node3D, node: Node) -> bool:
	var up := node.get_parent()
	while up != null and up != device:
		if up is XRToolsPickable:
			return false
		up = up.get_parent()
	return up == device


## [point touched, the way its surface faces] in the device's frame, at rest.
static func at_rest(device: Node3D, e: Dictionary) -> Array[Vector3]:
	var to_device := device.global_transform.affine_inverse() * ((e["node"] as Node3D).get_parent() as Node3D).global_transform
	return [to_device * ((e["rest"] as Transform3D) * (e["contact"] as Vector3)),
		-(to_device.basis * (e["dir"] as Vector3)).normalized()]


## How far the control is from its rest, 0 for not at all: metres for a cap, radians for a rocker or a stick.
static func moved(e: Dictionary) -> float:
	var node: Node3D = e["node"]
	var rest: Transform3D = e["rest"]
	var now := node.transform
	if now == rest:
		return 0.0
	if int(e["kind"]) in [ROCKER, STICK]:
		return now.basis.get_rotation_quaternion().angle_to(rest.basis.get_rotation_quaternion())
	var contact: Vector3 = e["contact"]
	return (now * contact - rest * contact).length() * (node.get_parent() as Node3D).global_basis.get_scale().x


static func in_use(e: Dictionary) -> bool:
	return moved(e) > (TURNED if int(e["kind"]) in [ROCKER, STICK] else MOVED)


## Where the finger on it belongs now, device frame: the cap as it has moved, or the arm of a rocker that is down.
static func touched(device: Node3D, e: Dictionary) -> Vector3:
	var node: Node3D = e["node"]
	var parent := (node.get_parent() as Node3D).global_transform
	var point := node.transform * (e["contact"] as Vector3)
	if int(e["kind"]) == ROCKER:
		var turn := (node.transform.basis.get_rotation_quaternion()
			* (e["rest"] as Transform3D).basis.get_rotation_quaternion().inverse()).normalized()
		var angle := turn.get_angle()
		if angle > PI:
			angle -= TAU
		if absf(angle) > 0.004:
			# The arm a turn sinks is the one it drives along `dir` (ControlPoke.rocker).
			var arm := (e["dir"] as Vector3).cross(turn.get_axis() * signf(angle)).normalized()
			var scale := parent.basis.get_scale().x
			point += turn * arm * (float(e["radius"]) / maxf(scale, 1e-6)) * ARM * clampf(absf(angle) / 0.07, 0.0, 1.0)
	return device.global_transform.affine_inverse() * (parent * point)
