## PokeTip.engage: one press, one thing. A hand whose fingertip is on a control (a page, a
## lid, a knob, a slider, a button) has no laser: the trigger that takes the control is
## also the laser's press, and the laser sees no Area3D, so it went through the control
## and pressed whatever stood behind it (2026-12-10: a page taken from a book on a sofa
## sat the player down on the cushion).
##
##   scan/    every script that reads the trigger at a fingertip claims the hand (or says
##            why it need not) -- the guard for controls written later
##   laser/   the real XRToolsFunctionPointer: an engaged hand neither presses nor shows
##   widget/  a fingertip on each control engages its hand; off it, it does not
##   godot --headless --path RetroXR res://Tests/poke_engage_tests.tscn
extends "res://Tests/test_suite.gd"

const POINTER_SCENE := preload("res://addons/godot-xr-tools/functions/function_pointer.tscn")
const POINTABLE_LAYER := 1 << 20
## A script may opt out with this on a line of its own, followed by its reason.
const EXEMPT := "# poke-engage: exempt"
const TRIGGER_READ := "get_float\\((TRIGGER_ACTION|&?\"trigger\")"
const CLAIMS := ["PokeTip.engage(", "PokeTip.set_contact(", "PokeTip.claim_box_face("]

var _origin: XROrigin3D
var _ctrl: XRController3D
var _tracker: XRControllerTracker


func _ready() -> void:
	get_tree().create_timer(90.0).timeout.connect(func() -> void:
		print("[test] FAIL suite/timed out")
		get_tree().quit(1))
	_scan()
	_hand()
	await _laser()
	_freed_in_hand()
	await _widgets()
	XRServer.remove_tracker(_tracker)
	_finish()


# ── scan ──────────────────────────────────────────────────────────────────────

func _scan() -> void:
	var trigger := RegEx.create_from_string(TRIGGER_READ)
	var checked := 0
	var missing: Array[String] = []
	for path in _scripts("res://Scripts"):
		var src := FileAccess.get_file_as_string(path)
		if trigger.search(src) == null or not src.contains("PokeTip.tip_of("):
			continue
		checked += 1
		if src.contains(EXEMPT):
			continue
		var claims := false
		for c: String in CLAIMS:
			claims = claims or src.contains(c)
		if not claims:
			missing.append(path)
	_ok(checked >= 6, "scan/the scripts that take a trigger at a fingertip are found", "%d" % checked)
	_ok(missing.is_empty(), "scan/each one claims the hand it works (PokeTip.engage)",
		"none of %s in: %s. Call PokeTip.engage(ctrl) where the tip is on the control and while it is held, or add '%s (why)'" % [
			CLAIMS, ", ".join(missing), EXEMPT])


func _scripts(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(d)))
	return out


# ── the hand ──────────────────────────────────────────────────────────────────

## An XRController3D on a tracker of its own, its pose the identity, so its fingertip is
## PokeTip.TIP_FORWARD ahead of it along -Z (no PokeTip node: is_engaged must not need one).
func _hand() -> void:
	_origin = XROrigin3D.new()
	add_child(_origin)
	_ctrl = XRController3D.new()
	_ctrl.tracker = &"right_hand"
	_ctrl.pose = &"default"
	_origin.add_child(_ctrl)
	_tracker = XRControllerTracker.new()
	_tracker.name = &"right_hand"
	XRServer.add_tracker(_tracker)
	_tracker.set_pose(&"default", Transform3D.IDENTITY, Vector3.ZERO, Vector3.ZERO,
		XRPose.XR_TRACKING_CONFIDENCE_HIGH)


func _tip_at(world: Vector3) -> void:
	_origin.global_position = world + Vector3(0, 0, PokeTip.TIP_FORWARD)
	PokeTip._cache_frame = -1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
		await get_tree().physics_frame


# ── laser ─────────────────────────────────────────────────────────────────────

class Pressable extends StaticBody3D:
	var presses := 0
	func pointer_event(event: XRToolsPointerEvent) -> void:
		if event.event_type == XRToolsPointerEvent.Type.PRESSED:
			presses += 1


func _laser() -> void:
	_tip_at(Vector3(20, 1, 0))
	var pointer := POINTER_SCENE.instantiate() as XRToolsFunctionPointer
	_ctrl.add_child(pointer)
	# A cushion 1 m down the laser.
	var cushion := Pressable.new()
	cushion.collision_layer = POINTABLE_LAYER
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 0.5, 0.1)
	shape.shape = box
	cushion.add_child(shape)
	add_child(cushion)
	cushion.global_position = pointer.global_position + Vector3(0, 0, -1.0)
	var laser := pointer.get_node("Laser") as Node3D
	await _frames(3)

	_ctrl.button_pressed.emit(pointer.active_button_action)
	_ctrl.button_released.emit(pointer.active_button_action)
	_ok(cushion.presses == 1 and laser.visible, "laser/a free hand's laser shows and presses",
		"%d presses" % cushion.presses)

	# Engaged every frame, as a control under the fingertip does.
	# A Dictionary: a lambda captures a local bool by value.
	var state := {"engaged": true}
	var keep := func() -> void:
		if state.engaged:
			PokeTip.engage(_ctrl)
	get_tree().process_frame.connect(keep)
	await _frames(2)
	_ok(not laser.visible, "laser/a hand on a control hides its laser")
	_ctrl.button_pressed.emit(pointer.active_button_action)
	_ctrl.button_released.emit(pointer.active_button_action)
	_ok(cushion.presses == 1, "laser/and its trigger presses nothing behind the control",
		"%d presses" % cushion.presses)

	state.engaged = false
	await _frames(3)
	_ok(laser.visible and not PokeTip.is_engaged(_ctrl), "laser/off the control, the laser is back")
	_ctrl.button_pressed.emit(pointer.active_button_action)
	_ctrl.button_released.emit(pointer.active_button_action)
	_ok(cushion.presses == 2, "laser/and presses again", "%d presses" % cushion.presses)

	get_tree().process_frame.disconnect(keep)
	pointer.free()
	cushion.free()


# ── a freed object ────────────────────────────────────────────────────────────

class FakePickup extends Node:
	var picked_up_object: Variant = null


## An object freed in the hand leaves the pickup a dead reference: the hand is empty, and asking is no script error.
func _freed_in_hand() -> void:
	var pickup := FakePickup.new()
	pickup.name = "FunctionPickup"
	_ctrl.add_child(pickup)
	var thing := Node3D.new()
	pickup.picked_up_object = thing
	_ok(not PokeTip._is_poking_now(_ctrl), "freed/a hand that holds a thing does not poke")
	thing.free()
	_ok(PokeTip.held_tool(_ctrl) == null and PokeTip._is_poking_now(_ctrl), "freed/the thing freed in it, it pokes again")
	pickup.free()


# ── widgets ───────────────────────────────────────────────────────────────────

## `on` is a point on the control; each case checks a tip there engages the hand and a
## tip 0.5 m off does not. `held` (optional) latches it with the trigger and moves away.
func _widget_case(what: String, node: Node3D, on: Vector3, latch := true) -> void:
	_tip_at(on + Vector3(0, 0.5, 0))
	_tracker.set_input(&"trigger", 0.0)
	await _frames(3)
	_ok(not PokeTip.is_engaged(_ctrl), "widget/%s: a hand away from it is free" % what)
	_tip_at(on)
	await _frames(2)
	_ok(PokeTip.is_engaged(_ctrl), "widget/%s: a fingertip on it engages the hand" % what)
	if latch:
		_tracker.set_input(&"trigger", 1.0)
		await _frames(2)
		_tip_at(on + Vector3(0, 0.5, 0))
		await _frames(2)
		_ok(PokeTip.is_engaged(_ctrl), "widget/%s: held by the trigger, off it, still engaged" % what)
		_tracker.set_input(&"trigger", 0.0)
		await _frames(3)
		_ok(not PokeTip.is_engaged(_ctrl), "widget/%s: let go off it, free again" % what)
	node.queue_free()
	await _frames(2)


func _box_child(parent: Node3D, size: float) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * size
	shape.shape = box
	parent.add_child(shape)


func _widgets() -> void:
	var at := Vector3(0, 1.5, 3)

	var knob := VRKnob.new()
	var pivot := Node3D.new()
	pivot.name = VRKnob.PIVOT_NAME
	knob.add_child(pivot)
	knob.target = pivot
	_box_child(knob, 0.03)
	add_child(knob)
	knob.global_position = at
	await _widget_case("knob", knob, at)

	var panel := Node3D.new()
	add_child(panel)
	panel.global_position = at
	var hinge := VRHinge.new()
	hinge.target = panel
	hinge.max_deg = 120.0
	_box_child(hinge, 0.03)
	panel.add_child(hinge)
	await _widget_case("hinge", panel, at)

	var button := VRButton.new()
	button.require_trigger = true
	var cap := MeshInstance3D.new()
	cap.name = "ButtonMesh"
	var cap_mesh := BoxMesh.new()
	cap_mesh.size = Vector3.ONE * 0.02
	cap.mesh = cap_mesh
	button.add_child(cap)
	_box_child(button, 0.02)
	add_child(button)
	button.global_position = at
	await _widget_case("button", button, at)

	var slider := VRSlider.new()
	slider.require_trigger = true
	var kmesh := MeshInstance3D.new()
	kmesh.name = "KnobMesh"
	var kbox := BoxMesh.new()
	kbox.size = Vector3.ONE * 0.02
	kmesh.mesh = kbox
	slider.add_child(kmesh)
	_box_child(slider, 0.03)
	add_child(slider)
	slider.global_position = at
	await _widget_case("slider", slider, at)

	var page := PageGrab.new()
	_box_child(page, 0.05)
	add_child(page)
	page.global_position = at
	await _frames(2)
	page.set_enabled(true)
	await _widget_case("page", page, at)
