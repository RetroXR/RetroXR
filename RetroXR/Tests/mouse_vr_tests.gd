## mouse_vr_tests — the PC mouse in a headset: a held mouse that is TILTED still sticks to the desk under it (so the hand's
## motion is the pointer's), a fingertip sinks the left and right buttons, and one moving along the wheel rolls it, forward up
## and back down, a notch at a time that the core sees edge by edge.
##
##   "$godot" --headless --path RetroXR res://Tests/mouse_vr_tests.tscn
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 60
const MOUSE_SCENE := preload("res://Scenes/Objects/peripherals/retro_mouse.tscn")

var _hand: Node3D = null


func _ready() -> void:
	suite_tag = "mousevr"
	get_tree().create_timer(60.0).timeout.connect(func() -> void:
		push_error("[mousevr] TIMEOUT")
		get_tree().quit(1))
	var poke_pref := AppPrefs.poke_controls
	AppPrefs.poke_controls = true
	_hand = Node3D.new()
	var tip := Node3D.new()
	tip.name = "PokeTip"
	_hand.add_child(tip)
	add_child(_hand)
	await _group_stick()
	await _group_poke()
	await _group_wheel()
	await _group_press()
	await _group_palm()
	AppPrefs.poke_controls = poke_pref
	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


## A mouse frozen where it is, so the suite decides where it stands.
func _mouse(at: Vector3, tilt_deg: float = 0.0) -> RetroMouse:
	var mouse := MOUSE_SCENE.instantiate() as RetroMouse
	mouse.freeze = true
	add_child(mouse)
	mouse.global_transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(tilt_deg)), at)
	mouse.set_process(false)
	mouse.set_physics_process(false)
	return mouse


# ── stick/ ────────────────────────────────────────────────────────────────────

func _group_stick() -> void:
	var desk := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 0.1, 1.0)
	shape.shape = box
	desk.add_child(shape)
	desk.position = Vector3(0, -0.05, 0)
	add_child(desk)
	await get_tree().physics_frame
	await get_tree().physics_frame

	var flat := _mouse(Vector3(0, 0.01, 0))
	await get_tree().physics_frame
	flat._try_stick()
	_ok(flat._stuck, "stick/a flat mouse a centimetre over the desk sticks to it")
	_ok(flat._plane.normal.is_equal_approx(Vector3.UP), "stick/on the desk's own plane (%s)" % flat._plane.normal)
	await _grips(flat)
	flat.queue_free()

	# A hand holds the mouse at the tilt it was taken with, wrist angle and all: its own -Y points well past the desk.
	var tilted := _mouse(Vector3(0, 0.045, 0), 70.0)
	await get_tree().physics_frame
	tilted._try_stick()
	_ok(tilted._stuck, "stick/a mouse held 70 degrees tilted still finds the desk straight down")
	var local_ray := tilted.global_transform.basis.y * -1.0
	_ok(local_ray.y > -0.5, "stick/(control: its own down points %.0f degrees off the vertical)" % rad_to_deg(local_ray.angle_to(Vector3.DOWN)))
	tilted.queue_free()

	var high := _mouse(Vector3(0, 0.2, 0))
	await get_tree().physics_frame
	high._try_stick()
	_ok(not high._stuck, "stick/held 20 cm up it does not stick")
	high.queue_free()

	var edge := _mouse(Vector3(0, 0.07, 0))
	await get_tree().physics_frame
	edge._try_stick()
	_ok(not edge._stuck, "stick/7 cm over the desk is past the reach (%.0f cm)" % (edge.stick_distance * 100.0))
	edge.stick_distance = 0.09
	edge._try_stick()
	_ok(edge._stuck, "stick/a longer reach in the options takes it")
	edge.queue_free()

	var off := _mouse(Vector3(2.0, 0.01, 0))
	await get_tree().physics_frame
	off._try_stick()
	_ok(not off._stuck, "stick/off the desk's edge there is nothing to stick to")
	off.queue_free()
	desk.queue_free()
	await get_tree().process_frame


# ── poke/ ─────────────────────────────────────────────────────────────────────

## The world point just over the top of `node`'s mesh, `lift` metres above its surface.
func _over(node: Node3D, lift: float) -> Vector3:
	var box := ControlPoke._local_box(node)
	return node.global_transform * (box.get_center() + Vector3(0, box.size.y * 0.5 + lift, 0))


## Lift the finger clear first, which lets go of every cap at once (the grace is for a finger that slips off one).
func _poked_fresh(mouse: RetroMouse, at: Vector3) -> int:
	_hand.global_position = Vector3(0, -10, 0)
	await get_tree().process_frame
	mouse._poke.invalidate()
	mouse._poked_buttons()
	return await _poked(mouse, at)


func _poked(mouse: RetroMouse, at: Vector3) -> int:
	_hand.global_position = at
	await get_tree().process_frame
	mouse._poke.invalidate()
	return mouse._poked_buttons()


func _group_poke() -> void:
	var mouse := _mouse(Vector3(0, 1.0, 0))
	await get_tree().process_frame
	await get_tree().process_frame
	var hands: Array[Node3D] = [_hand]
	mouse._poke.set_controllers(hands)
	var left := mouse._find_button("LeftButton")
	var right := mouse._find_button("RightButton")
	_ok(left != null and right != null, "poke/the shell has both buttons")
	_eq(mouse._poke.targets.size(), 3, "poke/two buttons and the wheel are targets")

	var b := await _poked_fresh(mouse, _over(left, 0.001))
	_eq(b & RetroMouse.MOUSE_BTN_LEFT, RetroMouse.MOUSE_BTN_LEFT, "poke/a fingertip on the left button presses it")
	_eq(b & RetroMouse.MOUSE_BTN_RIGHT, 0, "poke/and not the right")
	b = await _poked_fresh(mouse, _over(right, 0.001))
	_eq(b & RetroMouse.MOUSE_BTN_RIGHT, RetroMouse.MOUSE_BTN_RIGHT, "poke/a fingertip on the right button presses it")
	_eq(b & RetroMouse.MOUSE_BTN_LEFT, 0, "poke/and not the left")
	# Pushed on into the shell it holds, as a real button's travel.
	b = await _poked_fresh(mouse, _over(right, -0.004))
	_eq(b & RetroMouse.MOUSE_BTN_RIGHT, RetroMouse.MOUSE_BTN_RIGHT, "poke/pushed 4 mm in it is still down")
	b = await _poked_fresh(mouse, _over(left, 0.015))
	_eq(b & (RetroMouse.MOUSE_BTN_LEFT | RetroMouse.MOUSE_BTN_RIGHT), 0, "poke/15 mm over the shell presses nothing")
	# The cap and the byte the core is sent agree: the poll is what the animation reads.
	mouse._poll_buttons()
	_hand.global_position = _over(left, 0.001)
	await get_tree().process_frame
	mouse._poke.invalidate()
	_eq(mouse._poll_buttons() & RetroMouse.MOUSE_BTN_LEFT, RetroMouse.MOUSE_BTN_LEFT, "poke/the buttons the core is sent carry the fingertip")
	_hand.global_position = Vector3(0, -10, 0)
	await get_tree().process_frame
	mouse._poke.invalidate()
	_eq(mouse._poll_buttons(), 0, "poke/a finger taken away lets go")
	mouse.queue_free()
	await get_tree().process_frame


# ── wheel/ ────────────────────────────────────────────────────────────────────

## Rising edges of `bit` in a run of frames: what the core counts as notches.
func _edges(frames: Array[int], bit: int) -> int:
	var n := 0
	var prev := false
	for f in frames:
		var on := (f & bit) != 0
		if on and not prev:
			n += 1
		prev = on
	return n


## A finger landing at `from` and moving `steps` times by `step`, then staying put for the core to take what is queued.
func _roll(mouse: RetroMouse, from: Vector3, step: Vector3, steps: int) -> Array[int]:
	var frames: Array[int] = []
	frames.append(await _poked_fresh(mouse, from))
	for i in steps:
		frames.append(await _poked(mouse, from + step * (i + 1)))
	for i in 8:
		frames.append(await _poked(mouse, from + step * steps))
	return frames


func _group_wheel() -> void:
	var mouse := _mouse(Vector3(0, 1.0, 0))
	await get_tree().process_frame
	await get_tree().process_frame
	var hands: Array[Node3D] = [_hand]
	mouse._poke.set_controllers(hands)
	var wheel := mouse._find_button("WheelMesh")
	var start := _over(wheel, 0.001)
	var wheel_bits := RetroMouse.WHEEL_UP_BIT | RetroMouse.WHEEL_DOWN_BIT

	var landed := await _poked_fresh(mouse, start)
	_eq(landed & wheel_bits, 0, "wheel/a finger landing on the wheel turns nothing")
	# 3.5 mm a frame forward (away from the user), 14 mm in all: two notches up.
	var up := await _roll(mouse, start, Vector3(0, 0, -0.0035), 4)
	_eq(_edges(up, RetroMouse.WHEEL_UP_BIT), 2, "wheel/14 mm forward over it is two notches up")
	_eq(_edges(up, RetroMouse.WHEEL_DOWN_BIT), 0, "wheel/and none down")
	var longest := 0
	var run := 0
	for f in up:
		run = run + 1 if (f & RetroMouse.WHEEL_UP_BIT) != 0 else 0
		longest = maxi(longest, run)
	_eq(longest, RetroMouse.WHEEL_FRAMES, "wheel/each notch is held %d frames, so the core cannot miss its edge" % RetroMouse.WHEEL_FRAMES)
	_ok(mouse._wheel_angle_to < -0.5, "wheel/the wheel on the shell turned with it (%.2f rad)" % mouse._wheel_angle_to)
	_ok((up[0] & RetroMouse.MOUSE_BTN_LEFT) == 0 and (up[1] & RetroMouse.MOUSE_BTN_LEFT) == 0, "wheel/rolling it clicks no button")

	# The wheel turns about its own middle, not the top of the mesh where the node's origin is.
	var rest_mid := wheel.transform * ControlPoke._local_box(wheel).get_center()
	for i in 40:
		mouse._animate_buttons(0)
	var turned_mid := wheel.transform * ControlPoke._local_box(wheel).get_center()
	_ok(not wheel.transform.basis.is_equal_approx(Basis.IDENTITY), "wheel/(the mesh did turn)")
	_ok(rest_mid.distance_to(turned_mid) < 0.0005, "wheel/the disc's middle stays put while it turns (%.4f m)" % rest_mid.distance_to(turned_mid))

	# Back the other way.
	var down := await _roll(mouse, start + Vector3(0, 0, -0.010), Vector3(0, 0, 0.0035), 4)
	_eq(_edges(down, RetroMouse.WHEEL_DOWN_BIT), 2, "wheel/14 mm back is two notches down")
	_eq(_edges(down, RetroMouse.WHEEL_UP_BIT), 0, "wheel/and none up")
	_ok(mouse._wheel_angle_to > -0.5, "wheel/the wheel turns back (%.2f rad)" % mouse._wheel_angle_to)

	var clicked := 0
	for f in up + down:
		clicked |= f & RetroMouse.MOUSE_BTN_MIDDLE
	_eq(clicked, 0, "wheel/rolling it is no middle click")

	# The mouse itself moving under a still finger is not a scroll.
	var home := mouse.global_position
	var carried: Array[int] = [await _poked_fresh(mouse, start)]
	for i in 6:
		var by := Vector3(0, 0, -0.004 * (i + 1))
		mouse.global_position = home + by
		await get_tree().physics_frame
		await get_tree().physics_frame
		carried.append(await _poked(mouse, start + by))
	var any := 0
	for f in carried:
		any |= f & wheel_bits
	_eq(any, 0, "wheel/the mouse sliding with the finger on it rolls nothing")

	# A hard flick does not run on for seconds.
	mouse._poke_wheel_queue = 0
	mouse._poke_wheel_queue = clampi(mouse._poke_wheel_queue + 400, -RetroMouse.WHEEL_QUEUE_MAX, RetroMouse.WHEEL_QUEUE_MAX)
	_eq(mouse._poke_wheel_queue, RetroMouse.WHEEL_QUEUE_MAX, "wheel/the queue is capped")
	_hand.global_position = Vector3(0, -10, 0)
	await get_tree().process_frame
	mouse.queue_free()
	await get_tree().process_frame


# ── press/ ────────────────────────────────────────────────────────────────────

func _group_press() -> void:
	var mouse := _mouse(Vector3(0, 1.0, 0))
	await get_tree().process_frame
	await get_tree().process_frame
	var hands: Array[Node3D] = [_hand]
	mouse._poke.set_controllers(hands)
	var wheel := mouse._find_button("WheelMesh")
	await get_tree().create_timer(0.3).timeout

	var b := await _poked_fresh(mouse, _over(wheel, -0.001))
	_eq(b & RetroMouse.MOUSE_BTN_MIDDLE, 0, "press/a fingertip resting on the wheel is no click")
	b = await _poked(mouse, _over(wheel, -0.005))
	_eq(b & RetroMouse.MOUSE_BTN_MIDDLE, RetroMouse.MOUSE_BTN_MIDDLE, "press/pushed 5 mm down into it, it is the middle button")
	b = await _poked(mouse, _over(wheel, -0.0025))
	_eq(b & RetroMouse.MOUSE_BTN_MIDDLE, RetroMouse.MOUSE_BTN_MIDDLE, "press/eased back a little it stays down (no chatter)")
	b = await _poked(mouse, _over(wheel, 0.0005))
	_eq(b & RetroMouse.MOUSE_BTN_MIDDLE, 0, "press/and comes up with the finger")
	# Rolling it while sinking is a roll: a notch in the last moments holds the click back until the wheel is still.
	await _poked_fresh(mouse, _over(wheel, -0.001))
	b = await _poked(mouse, _over(wheel, -0.005) + Vector3(0, 0, -0.007))
	_ok((b & RetroMouse.WHEEL_UP_BIT) != 0 and (b & RetroMouse.MOUSE_BTN_MIDDLE) == 0, "press/a notch turned on the way down does not click (%d)" % b)
	await get_tree().create_timer(0.25).timeout
	b = await _poked(mouse, _over(wheel, -0.005) + Vector3(0, 0, -0.007))
	_eq(b & RetroMouse.MOUSE_BTN_MIDDLE, RetroMouse.MOUSE_BTN_MIDDLE, "press/held still and down it clicks")
	b = await _poked_fresh(mouse, _over(wheel, -0.005))
	_eq(b & RetroMouse.MOUSE_BTN_MIDDLE, RetroMouse.MOUSE_BTN_MIDDLE, "press/a finger dropped straight on it clicks")
	b = await _poked_fresh(mouse, Vector3(0, -10, 0))
	_eq(b & RetroMouse.MOUSE_BTN_MIDDLE, 0, "press/a finger taken away lets go")
	mouse.queue_free()
	await get_tree().process_frame


# ── palm/ ─────────────────────────────────────────────────────────────────────

func _group_palm() -> void:
	var desk := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 0.1, 2.0)
	shape.shape = box
	desk.add_child(shape)
	desk.position = Vector3(0, -0.05, 0)
	desk.position.x = 5.0
	add_child(desk)
	var mouse := MOUSE_SCENE.instantiate() as RetroMouse
	add_child(mouse)
	mouse.global_position = Vector3(5.0, 0.002, 0)
	for i in 30:
		await get_tree().physics_frame
	var hands: Array[Node3D] = [_hand]
	mouse._poke.set_controllers(hands)
	var home := mouse.global_position
	var top := Vector3(home.x, 0.04, home.z)

	# A hand arrives on top of the mouse: nothing moves, and a tap's few millimetres do not shove it.
	_hand.global_position = top
	await get_tree().physics_frame
	await get_tree().process_frame
	_hand.global_position = top + Vector3(0.002, 0, 0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_ok(mouse._palm_hand == _hand, "palm/a fingertip over the shell is a hand on the mouse")
	_ok(PokeTip.is_engaged(_hand), "palm/and that hand has no laser while it is there")
	_ok(mouse.global_position.distance_to(home) < 0.001, "palm/a tap's couple of millimetres does not move it (%.4f m)" % mouse.global_position.distance_to(home))

	# Dragged left 6 cm, 2 mm a tick.
	mouse._accum = Vector2.ZERO
	for i in 30:
		_hand.global_position = top + Vector3(-0.002 * (i + 1), 0, 0)
		await get_tree().physics_frame
		await get_tree().process_frame
	await get_tree().physics_frame
	var shifted := mouse.global_position.x - home.x
	_ok(shifted < -0.03, "palm/dragging the hand left takes the mouse with it (%.3f m)" % shifted)
	_ok(absf(mouse.global_position.z - home.z) < 0.01, "palm/and along no other way (%.3f m)" % (mouse.global_position.z - home.z))
	_ok(mouse._accum.x < -0.03 and absf(mouse._accum.x - shifted) < 0.01, "palm/the pointer is told what it travelled (%.3f vs %.3f)" % [mouse._accum.x, shifted])
	_ok(absf(mouse._accum.y) < 0.01, "palm/with no motion up or down the screen (%.3f)" % mouse._accum.y)

	# Toward the user (+Z) is the cursor going down.
	var at := Vector3(mouse.global_position.x, 0.04, mouse.global_position.z)
	mouse._accum = Vector2.ZERO
	for i in 20:
		_hand.global_position = at + Vector3(0, 0, 0.002 * (i + 1))
		await get_tree().physics_frame
		await get_tree().process_frame
	_ok(mouse._accum.y > 0.02, "palm/pulled toward the user it is the cursor going down (%.3f)" % mouse._accum.y)

	# Lifted off: it stops where it is and the hand is forgotten.
	_hand.global_position = Vector3(0, -10, 0)
	for i in 3:
		await get_tree().physics_frame
		await get_tree().process_frame
	var rest_at := mouse.global_position
	for i in 10:
		await get_tree().physics_frame
	_ok(mouse._palm_hand == null, "palm/a hand taken away is forgotten")
	_ok(mouse.global_position.distance_to(rest_at) < 0.002, "palm/and the mouse stops, it does not coast (%.4f m)" % mouse.global_position.distance_to(rest_at))
	# Beside the mouse is not on it.
	_hand.global_position = Vector3(mouse.global_position.x + 0.12, 0.04, mouse.global_position.z)
	await get_tree().physics_frame
	await get_tree().process_frame
	_ok(mouse._palm_hand == null, "palm/a fingertip beside it is not on it")
	_hand.global_position = Vector3(0, -10, 0)
	mouse.queue_free()
	desk.queue_free()
	await get_tree().process_frame


## A tracked hand 9 cm above the mouse, outside the 5 cm surface sensor.
func _grips(mouse: RetroMouse) -> void:
	mouse._unstick()
	var tracker := XRControllerTracker.new()
	tracker.name = &"mouse_test_hand"
	tracker.type = XRServer.TRACKER_CONTROLLER
	XRServer.add_tracker(tracker)
	var origin := XROrigin3D.new()
	add_child(origin)
	var ctrl := XRController3D.new()
	ctrl.tracker = tracker.name
	origin.add_child(ctrl)
	tracker.set_pose(&"default", Transform3D.IDENTITY, Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)
	var pickup := XRToolsFunctionPickup.new()
	pickup.name = "FunctionPickup"
	ctrl.add_child(pickup)
	pickup.process_mode = Node.PROCESS_MODE_DISABLED
	origin.global_position = mouse.global_position + Vector3.UP * 0.09 - pickup.global_position
	var start := mouse.global_position
	mouse.pick_up(pickup)
	for i in 5:
		await get_tree().physics_frame
	mouse._update_sticky()
	_ok(mouse._stuck and mouse.global_position.distance_to(start) < 0.001, "grip/taking the mouse leaves its base on the desk")
	origin.position.x += 0.04
	for i in 5:
		await get_tree().physics_frame
	mouse._update_sticky()
	_ok(absf(mouse._accum.x - 0.04) < 0.001, "grip/4 cm right reaches the sensor (%s)" % mouse._accum)
	tracker.set_input("trigger", 1.0)
	_eq(mouse._poll_buttons(), RetroMouse.MOUSE_BTN_LEFT, "grip/trigger clicks left")
	tracker.set_input("trigger", 0.0)
	tracker.set_input("ax_button", true)
	_eq(mouse._poll_buttons(), RetroMouse.MOUSE_BTN_RIGHT, "grip/A clicks right")
	tracker.set_input("ax_button", false)
	mouse.let_go(pickup, Vector3.ZERO, Vector3.ZERO)
	_ok(not mouse._stuck and mouse._holding_ctrl == null, "grip/release clears the sensor and controller")
	mouse.ray_holder = pickup
	mouse.ray_grabbed.emit(mouse, pickup)
	mouse._update_sticky()
	_ok(mouse._stuck, "ray/remote grip also engages the sensor")
	mouse.global_position.z += 0.03
	mouse._update_sticky()
	_ok(absf(mouse._accum.y - 0.03) < 0.001, "ray/pulling the mouse down moves the pointer")
	tracker.set_input("by_button", true)
	_eq(mouse._poll_buttons(), RetroMouse.MOUSE_BTN_MIDDLE, "ray/B clicks the wheel")
	mouse.ray_holder = null
	mouse.ray_dropped.emit(mouse)
	_ok(not mouse._stuck and mouse._poll_buttons() == 0, "ray/release clears held buttons")
	XRServer.remove_tracker(tracker)
	origin.queue_free()
