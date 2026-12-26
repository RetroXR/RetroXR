## Device hand self-tests: the hand drawn on a held controller (HeldDeviceHand, HandGripSolver) has its joints where a
## hand holding that controller has them, and its fingers go where the controls go.
##
##     "$godot" --headless --path RetroXR res://Tests/device_hand_tests.tscn [-- --only=home,hook]
##
## Per shipped device and hand:
##   fit/    a hold is found;
##   home/   every resting fingertip is on its control;
##   joint/  no joint is bent past what a hand can do, at rest or reaching;
##   palm/   the palm is not sunk in the shell;
##   press/  a control that moves takes its finger along: the model's node is moved here, as a button, netplay or a
##           mod's own code would, and the finger is read back;
##   follow/ and goes down with it: sunk 2.5 mm, a fingertip that stayed where the cap was is caught;
##   arm/ each of a cross's four arms has the thumb on it;
##   anchor/ the scene's own HandLeft / HandRight (where a REAL hand grips it) is hidden, and not moved.
## And: hook/ what `_hand_grip()` may say, turned/ a Wii Remote on its side, off/ the option switched off mid-hold.
##
## Writes nothing (`keep_on_disk` is off). How the hands LOOK is DevTools/models/device_hand_probe (windowed).
extends "res://Tests/test_suite.gd"

const DEVICES := {
	"retro": "controllers/retro_controller", "nes": "controllers/nes/nes_controller",
	"famicom1": "controllers/famicom/famicom_controller_i", "famicom2": "controllers/famicom/famicom_controller_ii",
	"n64": "controllers/n64/n64_controller", "ps1": "controllers/playstation/ps1_controller",
	"dualshock": "controllers/playstation/ps1_dualshock", "vb": "controllers/vb/vb_controller",
	"gamepad": "controllers/wiiu/wiiu_gamepad", "wiiupro": "controllers/wiiu/wiiu_pro_controller",
	"cx40": "controllers/atari/atari_2600_cx40", "cx30": "controllers/atari/atari_2600_cx30",
	"bongos": "controllers/gamecube/dk_bongos", "vmu": "controllers/dreamcast/vmu_card",
}
const ONE_HANDED := {
	"wiimote": "controllers/wii/wiimote", "nunchuk": "controllers/wii/nunchuk", "lightgun": "peripherals/light_gun",
	"arcadegun": "peripherals/arcade_light_gun", "blaster": "peripherals/arcade_light_blaster",
	"rifle": "peripherals/arcade_light_rifle", "stick": "peripherals/arcade_light_stick",
	"mouse": "peripherals/retro_mouse", "snesmouse": "peripherals/snes_mouse", "n64mouse": "peripherals/n64_mouse",
	"amiga": "peripherals/amiga500_mouse", "atarist": "peripherals/atari_st_mouse", "c1351": "peripherals/c1351_mouse",
	"tvremote": "appliances/tv_remote", "superscope": "peripherals/super_scope", "menacer": "peripherals/menacer",
}
## A resting fingertip this near its control (m) is on it: about what the flesh of one gives.
const ON := 0.0035
## One reached by moving the hand: half a thumb's width.
const REACHED := 0.008
## An arm of a cross: the thumb rolls onto it, and is on it anywhere along its length.
const ARM_REACHED := 0.0055
## How far a cap is sunk to see its finger go down with it, and how near the finger must stay to it.
const SUNK := 0.0025
const WITH := 0.002

var _only := PackedStringArray()


## A thing of a mod's own: a box with one cap, and whatever it says about hands.
class ModThing extends Node3D:
	var says := {}
	func _hand_grip() -> Dictionary:
		return says


func _ready() -> void:
	suite_tag = "hands"
	quiet_passes = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=").split(",")
	HeldDeviceHand.keep_on_disk = false
	await _devices()
	await _hook()
	await _turned()
	print("[hands] RESULT %d passed, %d failed: %s" % [_pass_count, _fail_count, "PASS" if _fail_count == 0 else "FAIL"])
	get_tree().quit(0 if _fail_count == 0 else 1)


func _wanted(what: String) -> bool:
	return _only.is_empty() or Array(_only).any(func(o: String) -> bool: return what.contains(o))


func _make(path: String, at: int) -> Node3D:
	var device := (load("res://Scenes/Objects/%s.tscn" % path) as PackedScene).instantiate() as Node3D
	if device is RigidBody3D:
		(device as RigidBody3D).freeze = true
	device.position = Vector3(at * 2.0, 1.0, 0.0)
	add_child(device)
	return device


func _devices() -> void:
	var all := DEVICES.merged(ONE_HANDED)
	var hands: Array[Array] = []
	var n := 0
	for id: String in all:
		var device := _make(all[id], n)
		n += 1
		await get_tree().process_frame
		for left: bool in [true, false]:
			if left and ONE_HANDED.has(id):
				continue
			var name_ := "%s/%s" % [id, "left" if left else "right"]
			var anchor := HeldDeviceHand.anchor_of(device, left)
			_ok(anchor != null, "fit/%s says where a hand goes" % name_)
			if anchor != null:
				hands.append([name_, device, anchor, anchor.transform, HeldDeviceHand.show_on(device, anchor, left)])
	# They are worked out side by side, on the pool.
	await _wait_until(func() -> bool: return hands.all(func(h: Array) -> bool: return not (h[4] as HeldDeviceHand).fit.is_empty()), 120.0)
	for h in hands:
		_check(h[0], h[1], h[2], h[3], h[4])
	for h in hands:
		if is_instance_valid(h[1]):
			(h[1] as Node).queue_free()
	await get_tree().process_frame


func _check(id: String, device: Node3D, anchor: Node3D, was: Transform3D, hand: HeldDeviceHand) -> void:
	_ok(not hand.fit.is_empty(), "fit/%s" % id)
	if hand.fit.is_empty():
		return
	# From here on only this suite moves its controls.
	device.set_process(false)
	device.set_physics_process(false)
	_step(hand, 40)
	for finger: StringName in hand.fit["home"]:
		var on := hand.control_under(finger)
		var off := hand.pad_of(finger).distance_to(HandControls.touched(device, hand.controls[on]))
		_ok(off < ON, "home/%s %s on %s" % [id, finger, hand.controls[on]["name"]], "%.1f mm off" % (off * 1000.0))
	_joints(id + " at rest", hand)
	var body := HandGripBody.of(hand._shell(hand._frame.affine_inverse()))
	var deepest := 0.0
	for p in HeldDeviceHand.rig_of(hand.left).palm:
		deepest = maxf(deepest, body.depth((hand.fit["wrist"] as Transform3D) * p))
	_ok(deepest < 0.006, "palm/%s" % id, "%.1f mm in the shell" % (deepest * 1000.0))
	_ok(anchor.transform.is_equal_approx(was) and not anchor.visible, "anchor/%s" % id)
	for on: int in hand.fit["finger"]:
		_press(id, device, hand, on)
	if device is SuperScope:
		_eq(hand.controls[hand.fit["home"][HandRig.THUMB]]["name"], "CursorButton", "home/%s is on the grip, not back at Fire" % id)
	hand.put_away()
	_ok(not hand.visible and not anchor.visible, "off/%s" % id)


## Move one control as its owner would, and see its finger come with it.
func _press(id: String, device: Node3D, hand: HeldDeviceHand, on: int) -> void:
	var e := hand.controls[on]
	var finger: StringName = hand.fit["finger"][on]
	if float(hand.fit["miss"][on]) >= HeldDeviceHand.TOO_FAR:
		return
	var node: Node3D = e["node"]
	var found := node.transform
	var rest: Transform3D = e["rest"]
	if int(e["kind"]) == HandControls.CAP:
		node.transform = Transform3D(rest.basis, rest.origin + (e["dir"] as Vector3).normalized() * SUNK / maxf(rest.basis.get_scale().x, 0.001))
	else:
		node.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(9.0)) * rest.basis, rest.origin)
	_step(hand, 60)
	var what := "press/%s %s" % [id, e["name"]]
	_ok(hand.control_under(finger) == on, what + " is taken up", "%s is on %d" % [finger, hand.control_under(finger)])
	var off := hand.pad_of(finger).distance_to(HandControls.touched(device, e))
	_ok(off < REACHED, what, "%s %.1f mm off" % [finger, off * 1000.0])
	if int(e["kind"]) == HandControls.CAP and float(hand.fit["miss"][on]) < 0.0005:
		_ok(off < WITH, "follow/%s %s" % [id, e["name"]], "%s %.1f mm off" % [finger, off * 1000.0])
	_joints("%s on %s" % [id, e["name"]], hand)
	if int(e["kind"]) == HandControls.ROCKER:
		var into := (e["dir"] as Vector3).normalized()
		var across := into.cross(Vector3.RIGHT if absf(into.x) < 0.7 else Vector3.UP).normalized()
		for arm in 4:
			node.transform = Transform3D(Basis(across.rotated(into, arm * PI / 2.0), deg_to_rad(9.0)) * rest.basis, rest.origin)
			_step(hand, 60)
			off = hand.pad_of(finger).distance_to(HandControls.touched(device, e))
			_ok(off < ARM_REACHED, "arm/%s %s %d" % [id, e["name"], arm], "%s %.1f mm off" % [finger, off * 1000.0])
	node.transform = found if not HandControls.in_use(e) else rest
	hand._slid_for = [-1, 0]
	for f: StringName in hand.fit["home"]:
		hand._rest_on(f, hand.fit["home"][f])
	_step(hand, 60)


func _step(hand: HeldDeviceHand, times: int) -> void:
	for i in times:
		hand._process(1.0 / 72.0)


func _joints(what: String, hand: HeldDeviceHand) -> void:
	var bad := PackedStringArray()
	for finger in HandRig.FINGERS:
		var q: Array = hand._fingers[finger]["q"]
		for k in q.size():
			if float(q[k]) < HandRig.lowest(finger)[k] - 0.5 or float(q[k]) > HandRig.highest(finger)[k] + 0.5:
				bad.append("%s[%d] %.0f" % [finger, k, q[k]])
	_ok(bad.is_empty(), "joint/" + what, ", ".join(bad))


func _hook() -> void:
	var plain := await _thing({})
	_eq(plain.fit.get("style"), HandGripSolver.PAD, "hook/a wide box with nothing said is a pad")
	var fist := await _thing({"style": "grip"})
	_eq(fist.fit.get("style"), HandGripSolver.GRIP, "hook/style is what the device says")
	var odd := await _thing({"style": "claw"})
	_eq(odd.fit.get("style"), HandGripSolver.PAD, "hook/a style there is none of is ignored")
	var names := {}
	for id: int in plain.controls.size():
		names[plain.controls[id]["name"]] = id
	_eq(names.size(), 2, "hook/its own controls are read")
	for want: String in ["CapA", "CapB"]:
		var told := await _thing({"home": ["", want]})
		_eq(told.control_under(HandRig.THUMB), names.get(want, -2), "hook/the thumb rests on %s" % want)
	var own := await _thing({"skip": true})
	_ok(own.fit.is_empty() and own._anchor.visible, "hook/skip keeps the scene's own hand")


func _thing(says: Dictionary) -> HeldDeviceHand:
	var thing := ModThing.new()
	var shell := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.14, 0.024, 0.07)
	shell.mesh = box
	thing.add_child(shell)
	var controls := []
	for k in 2:
		var cap := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 0.005
		disc.bottom_radius = 0.005
		disc.height = 0.004
		cap.mesh = disc
		cap.name = "CapA" if k == 0 else "CapB"
		cap.position = Vector3(0.035 + 0.017 * k, 0.014, 0.004)
		thing.add_child(cap)
		controls.append({"node": cap, "rest": cap.transform, "dir": Vector3.DOWN, "kind": "cap"})
	var anchor := Node3D.new()
	anchor.name = "HandRight"
	anchor.position = Vector3(0.06, 0.0, 0.06)
	thing.add_child(anchor)
	thing.says = {"controls": controls}.merged(says)
	add_child(thing)
	var hand := HeldDeviceHand.show_on(thing, anchor, false)
	if not says.get("skip", false):
		await _wait_until(func() -> bool: return not hand.fit.is_empty(), 30.0)
	return hand


func _turned() -> void:
	var remote := _make("controllers/wii/wiimote", 60)
	await get_tree().process_frame
	var anchor := HeldDeviceHand.anchor_of(remote, false)
	var hand := HeldDeviceHand.show_on(remote, anchor, false)
	await _wait_until(func() -> bool: return not hand.fit.is_empty(), 30.0)
	var before := hand._asked
	anchor.transform = Transform3D(Basis(Vector3.UP, PI * 0.5) * anchor.transform.basis, Vector3(0.0, 0.0, 0.05))
	hand._process(0.0)
	_ok(hand._asked != before, "turned/held another way, it is fitted again")
	await _wait_until(func() -> bool: return not hand.fit.is_empty(), 30.0)
	_ok(not hand.fit.is_empty(), "turned/and the new hold is worn")
	remote.queue_free()
