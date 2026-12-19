extends "res://Tests/test_suite.gd"

## The desktop hand: how a handheld is held (screen to you, top edge up), how the hand trails
## your gaze, and how the pull-in / click-to-drop rules of DesktopPickup are laid out.
##
##   godot --headless --path RetroXR res://Tests/desktop_hold_tests.tscn
##
## Pure: no room, no console, no mouse. That a switch can be aimed at while a console is in the
## hand, and that pressing it does not drop the console, is `DevTools/room/hold_probe --scenario`
## (windowed).


func _ready() -> void:
	suite_tag = "hold"
	_facing()
	_follow()
	_focus()
	_bounds()
	_assist()
	await _assist_hidden()
	_stale_left()
	await _desktop_action()
	_turning()
	_held_turned()
	_screens()
	_rules()
	await _inspect()
	_capture_hides_reticle()
	_touch_tool()
	_reticle()
	await _offhand()
	await _book_hold()
	_finish()


func _near(a: float, b: float, eps := 0.0001) -> bool:
	return absf(a - b) <= eps


func _facing() -> void:
	for at: Vector3 in [Vector3(0, -0.07, -0.4), Vector3(0, 0, -0.5), Vector3(0.1, -0.2, -0.3),
			Vector3(0, -0.3, -0.05)]:
		var b := DesktopPickup.screen_facing_basis(at)
		var to_eye := (-at).normalized()
		_ok(_near(b.y.dot(to_eye), 1.0), "facing/the screen (+Y) points at the eye from %s" % at)
		_ok(_near(b.determinant(), 1.0), "facing/%s is a proper rotation, not a mirror" % at)
		_ok(b.is_conformal(), "facing/%s keeps its proportions" % at)
		# Up to as much as the line of sight allows: nearly straight down at it, "up" is a sliver.
		var allowed := sqrt(maxf(1.0 - to_eye.y * to_eye.y, 0.0))
		_ok(_near((-b.z).dot(Vector3.UP), allowed, 0.001), "facing/the top edge (-Z) is as upright as the view allows from %s" % at,
			str((-b.z).dot(Vector3.UP)))
		_ok(_near(b.x.dot(b.y), 0.0) and _near(b.x.dot(b.z), 0.0) and _near(b.y.dot(b.z), 0.0),
			"facing/%s axes are at right angles" % at)
	# Straight overhead: no "up" to choose, and it must not fall over.
	var over := DesktopPickup.screen_facing_basis(Vector3(0, 0.5, 0))
	_ok(over.is_finite() and _near(over.determinant(), 1.0), "facing/a thing straight above is still a rotation")
	# Directly in front at eye height the console is upright: its screen vertical, top edge up.
	var upright := DesktopPickup.screen_facing_basis(Vector3(0, 0, -0.4))
	_ok(_near((-upright.z).dot(Vector3.UP), 1.0), "facing/dead ahead it stands exactly upright")


func _follow() -> void:
	var dead := deg_to_rad(20.0)
	_ok(_near(DesktopPickup.follow_toward(0.0, deg_to_rad(15.0), dead, 1.0), 0.0),
		"follow/looking inside the dead zone moves nothing")
	_ok(_near(DesktopPickup.follow_toward(0.0, deg_to_rad(-20.0), dead, 1.0), 0.0),
		"follow/looking exactly at its edge moves nothing")
	var moved := DesktopPickup.follow_toward(0.0, deg_to_rad(50.0), dead, 1.0)
	_ok(_near(moved, deg_to_rad(30.0)), "follow/past the zone it ends at the zone's near edge (30, not 50)")
	var half := DesktopPickup.follow_toward(0.0, deg_to_rad(50.0), dead, 0.5)
	_ok(_near(half, deg_to_rad(15.0)), "follow/half a step goes half way to that edge")
	_ok(DesktopPickup.follow_toward(0.0, deg_to_rad(-50.0), dead, 1.0) < 0.0, "follow/it follows to the left too")
	# Across the wrap-around: from just under +180 deg to just past it is a short way, not 360.
	var across := DesktopPickup.follow_toward(deg_to_rad(170.0), deg_to_rad(-170.0), deg_to_rad(5.0), 1.0)
	_ok(absf(angle_difference(across, deg_to_rad(-175.0))) < 0.001, "follow/the wrap at 180 degrees is crossed the short way",
		str(rad_to_deg(across)))
	# Settling: repeated steps converge on the zone edge and stay.
	var a := 0.0
	for i in 200:
		a = DesktopPickup.follow_toward(a, deg_to_rad(80.0), dead, 0.2)
	_ok(_near(a, deg_to_rad(60.0), 0.001), "follow/it settles at target minus the zone", str(rad_to_deg(a)))
	_ok(_near(DesktopPickup.ease_in_out(0.0), 0.0) and _near(DesktopPickup.ease_in_out(1.0), 1.0)
		and _near(DesktopPickup.ease_in_out(0.5), 0.5), "follow/the catch blend starts, ends and passes the middle where it should")
	_ok(DesktopPickup.ease_in_out(0.1) < 0.1 and DesktopPickup.ease_in_out(0.9) > 0.9, "follow/and eases at both ends")


func _focus() -> void:
	# The GBA's screen is about 6 cm wide.
	var d_zoom2 := DesktopPickup.focus_distance(0.061, 42.0, 16.0 / 9.0)
	var d_zoom1 := DesktopPickup.focus_distance(0.061, 75.0, 16.0 / 9.0)
	_ok(d_zoom2 >= DesktopPickup.HAND_FOCUS_MIN and d_zoom2 <= DesktopPickup.HAND_FOCUS_MAX, "focus/stays between the limits", str(d_zoom2))
	_ok(d_zoom2 < 0.2, "focus/a GBA is held close, a hand's breadth or less away", str(d_zoom2))
	_ok(d_zoom2 >= d_zoom1, "focus/a narrower (zoomed) view needs it no nearer", "%s vs %s" % [d_zoom2, d_zoom1])
	_ok(DesktopPickup.focus_distance(0.12, 42.0, 16.0 / 9.0) > d_zoom2, "focus/a wider screen stands further off")
	_ok(DesktopPickup.focus_distance(5.0, 42.0, 16.0 / 9.0) == DesktopPickup.HAND_FOCUS_MAX, "focus/an enormous one is held at the far limit")
	_ok(DesktopPickup.focus_distance(0.001, 75.0, 16.0 / 9.0) == DesktopPickup.HAND_FOCUS_MIN, "focus/a tiny one at the near limit")
	# At the distance it picks the screen takes the fraction asked (when not clamped).
	var w := 0.08
	var dist := DesktopPickup.focus_distance(w, 42.0, 16.0 / 9.0)
	var shown := w / (2.0 * dist * tan(deg_to_rad(42.0) * 0.5) * (16.0 / 9.0))
	_ok(absf(shown - DesktopPickup.HAND_SCREEN_FRACTION) < 0.001, "focus/it fills the fraction of the width that was asked for", str(shown))
	_ok(is_finite(DesktopPickup.focus_distance(0.06, 0.0, 0.0)), "focus/a degenerate camera does not blow up")


func _assist() -> void:
	var box := AABB(Vector3(-0.005, -0.001, -0.002), Vector3(0.010, 0.002, 0.004))
	var identity := Transform3D.IDENTITY
	# A ray straight through the box: no gap.
	var through := InteractionResolver.ray_box_gap(Vector3(0, 0, 0.5), Vector3(0, 0, -1), identity, 1.0, box, 1.5)
	_ok(float(through["gap"]) < 0.0001, "assist/a ray through the box has no gap", str(through))
	# A ray passing 4 mm above it: the gap is 3 mm (the box is 1 mm tall) .
	var above := InteractionResolver.ray_box_gap(Vector3(0, 0.005, 0.5), Vector3(0, 0, -1), identity, 1.0, box, 1.5)
	_ok(absf(float(above["gap"]) - 0.004) < 0.0002, "assist/a ray passing above it is that far from it", str(above))
	_ok(absf(float(above["t"]) - 0.5) < 0.01, "assist/at the point where it passes", str(above["t"]))
	# The gap is in metres whatever the box's own scale.
	var scaled := InteractionResolver.ray_box_gap(Vector3(0, 0.05, 0.5), Vector3(0, 0, -1),
		Transform3D(Basis.from_scale(Vector3(0.1, 0.1, 0.1)), Vector3.ZERO), 10.0, box, 1.5)
	# In the box's space the world is shrunk 10x: the box is 10x bigger in the world.
	_ok(float(scaled["gap"]) < 0.06, "assist/a scaled box is measured in world metres", str(scaled))
	# Pointing away from it: the nearest the ray comes is where it starts.
	var away := InteractionResolver.ray_box_gap(Vector3(0, 0, 0.5), Vector3(0, 0, 1), identity, 1.0, box, 1.5)
	_ok(absf(float(away["gap"]) - 0.498) < 0.002 and float(away["t"]) < 0.05, "assist/a ray pointing away never gets nearer than its start", str(away))
	# Convexity: a long diagonal ray still finds its closest approach.
	var diag := InteractionResolver.ray_box_gap(Vector3(0.3, 0.3, 0.3), (Vector3(-0.3, -0.3, -0.3)).normalized(), identity, 1.0, box, 1.5)
	_ok(float(diag["gap"]) < 0.0005, "assist/an oblique ray that crosses it is found too", str(diag))


## A control the crosshair reaches only THROUGH the held object's body is out of sight. The held
## thing is a 4 cm deep box on the held layer; one control sits on its near face, one on its far.
func _assist_hidden() -> void:
	var control_src := GDScript.new()
	control_src.source_code = """extends Node3D
var box := AABB()
func pointer_event(_e: Variant) -> void:
	pass
func desktop_aim_volume() -> Dictionary:
	return {"to_local": global_transform.affine_inverse(), "box": box, "scale": 1.0}
"""
	control_src.reload()
	var held := StaticBody3D.new()
	held.collision_layer = 1 << 16
	var shape := CollisionShape3D.new()
	var cube := BoxShape3D.new()
	cube.size = Vector3(0.10, 0.10, 0.04)
	shape.shape = cube
	held.add_child(shape)
	var rear := Node3D.new()
	rear.set_script(control_src)
	rear.set("box", AABB(Vector3(-0.005, -0.005, -0.022), Vector3(0.01, 0.01, 0.002)))
	held.add_child(rear)
	add_child(held)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var from := Vector3(0, 0, 0.5)
	var to := Vector3(0, 0, -1.0)
	_ok(absf(InteractionResolver.held_body_distance(held, from, to) - 0.48) < 0.001,
		"assist/the ray meets the held body at its near face")
	var none := InteractionResolver.assist_held(held, from, to, InteractionTarget.none())
	_ok(not none.is_valid() or none.hit_node != rear,
		"assist/a control on the far side is not lit through the body")
	var through := InteractionResolver._make_target(InteractionTarget.KIND_POINTER, rear, rear, rear,
		rear, Vector3(0, 0, -0.02), 0.52, true, false)
	var kept := InteractionResolver.assist_held(held, from, to, through)
	_ok(not kept.is_valid() or kept.hit_node != rear,
		"assist/nor kept when the plain ray reached it through the body")
	var front := Node3D.new()
	front.set_script(control_src)
	front.set("box", AABB(Vector3(-0.005, -0.005, 0.020), Vector3(0.01, 0.01, 0.002)))
	held.add_child(front)
	InteractionResolver._assist_held_id = 0
	var lit := InteractionResolver.assist_held(held, from, to, InteractionTarget.none())
	_ok(lit.is_valid() and lit.hit_node == front, "assist/a control on the near face is lit")
	held.free()
	InteractionResolver._assist_held_id = 0


## A left press whose release went somewhere else (a menu opened mid-press) ends anyway once the
## button is not down, or every later mouse motion would turn the held object.
## Held by its screens, found as F11 finds them -- for everything with one, not only consoles
## (a VMU's LCD used to count for nothing, so the card sat 40 cm out like a pad).
func _screens() -> void:
	# A handheld's screen: a quad turned so its face is the body's +Y and its top edge -Z,
	# exactly as every handheld shell builds it (game_boy_color_primitive's HandheldScreen).
	var root := Node3D.new()
	add_child(root)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.044, 0.040)
	var shell_screen := MeshInstance3D.new()
	shell_screen.mesh = quad
	shell_screen.transform = Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)),
		Vector3(0, 0.0151, -0.0347))
	root.add_child(shell_screen)
	var hold := DesktopPickup.screen_hold(root, [shell_screen] as Array[MeshInstance3D])
	_ok((hold["normal"] as Vector3).is_equal_approx(Vector3.UP) and (hold["up"] as Vector3).is_equal_approx(Vector3.FORWARD),
		"screens/a handheld's screen is read off its quad: face +Y, top -Z", str(hold))
	_ok(absf(float(hold["width"]) - 0.044) < 0.0001 and (hold["center"] as Vector3).is_equal_approx(Vector3(0, 0.0151, -0.0347)),
		"screens/its width and middle", str(hold))
	# The old hand's rule, written out as it was, for every handheld: unchanged.
	for at: Vector3 in [Vector3(0, 0, -0.14), Vector3(0.05, -0.08, -0.2), Vector3(-0.1, 0.1, -0.3)]:
		var eye := (-at).normalized()
		var up := (Vector3.UP - eye * Vector3.UP.dot(eye)).normalized()
		var old := Basis(eye.cross(-up), eye, -up)
		var now := DesktopPickup.screen_hold_basis(at, hold["normal"], hold["up"])
		_ok(now.x.is_equal_approx(old.x) and now.y.is_equal_approx(old.y) and now.z.is_equal_approx(old.z),
			"screens/a handheld is turned exactly as before at %s" % at, "%s vs %s" % [now, old])

	# A clamshell: the base's screen faces +Y, the lid's leans back. Held by its base.
	var lid := MeshInstance3D.new()
	lid.mesh = quad
	lid.transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-20), 0, 0)), Vector3(0, 0.06, -0.05))
	root.add_child(lid)
	var both := DesktopPickup.screen_hold(root, [lid, shell_screen] as Array[MeshInstance3D])
	_ok((both["normal"] as Vector3).is_equal_approx(Vector3.UP),
		"screens/a clamshell is held by its base, its lid leaning back", str(both["normal"]))
	root.free()

	# The VMU: its LCD faces +Z, top +Y. Found through the F11 query even while it is dark.
	var vmu := (load("res://Scenes/Objects/controllers/dreamcast/vmu_card.tscn") as PackedScene).instantiate() as Node3D
	add_child(vmu)
	_ok(TvFullscreen.panels_for(vmu).size() == 1,
		"screens/a dark VMU lists its LCD, as a switched-off handheld lists its screen")
	var lcd := DesktopPickup.screens_of(vmu)
	_ok(lcd.size() == 1, "screens/and the hand finds it", str(lcd.size()))
	var card := DesktopPickup.screen_hold(vmu, lcd)
	_ok(not card.is_empty() and absf(float(card["width"]) - 0.037) < 0.0005
		and (card["center"] as Vector3).is_equal_approx(Vector3(0, 0.0105, 0.0089)),
		"screens/the LCD's real 37 mm and its middle", str(card))
	_ok(not card.is_empty() and (card["normal"] as Vector3).is_equal_approx(Vector3.BACK)
		and (card["up"] as Vector3).is_equal_approx(Vector3.UP), "screens/read as facing +Z, top +Y")
	if not card.is_empty():
		var turned := DesktopPickup.screen_hold_basis(Vector3(0, 0, -0.14), card["normal"], card["up"])
		_ok((turned * Vector3.BACK).is_equal_approx(Vector3.BACK) and (turned * Vector3.UP).is_equal_approx(Vector3.UP),
			"screens/and turned with its LCD toward the eye, connector end up", str(turned))
		_ok(is_equal_approx(DesktopPickup.focus_distance(float(card["width"]), 75.0, 16.0 / 9.0),
			DesktopPickup.HAND_FOCUS_MIN), "screens/held as close as a handheld")
	vmu.free()

	# Nothing with a screen: a small thing comes in, a big one stays where it was.
	var near := DesktopPickup.object_distance(0.06, 75.0, 16.0 / 9.0)
	var mid := DesktopPickup.object_distance(0.30, 75.0, 16.0 / 9.0)
	var far := DesktopPickup.object_distance(2.0, 75.0, 16.0 / 9.0)
	_ok(is_equal_approx(near, DesktopPickup.HAND_FOCUS_MIN), "screens/something small with no screen comes in close", str(near))
	_ok(mid > near and mid < -DesktopPickup.HAND_LOCAL.z, "screens/something mid-sized in between", str(mid))
	_ok(is_equal_approx(far, -DesktopPickup.HAND_LOCAL.z), "screens/and nothing is held further out than before", str(far))


func _stale_left() -> void:
	var pickup := DesktopPickup.new()
	DesktopPickup.left_drag = true
	pickup._drop_armed = true
	pickup._left_turning = true
	pickup._clear_stale_left()
	_ok(not DesktopPickup.left_drag and not pickup._drop_armed and not pickup._left_turning,
		"left/a release that never arrived: the drag and the turn end with the button up")
	pickup.free()


## A pickable whose script sets the given properties (desktop_fps_snap and the like).
func _pickable_with(props: String) -> XRToolsPickable:
	var src := GDScript.new()
	src.source_code = "extends XRToolsPickable\n" + props
	src.reload()
	var p := RigidBody3D.new()
	p.set_script(src)
	(p as RigidBody3D).freeze = true
	add_child(p)
	return p as XRToolsPickable


func _left(pickup: DesktopPickup, pressed: bool, shift: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.shift_pressed = shift
	pickup._unhandled_input(ev)


## Shift + left-click on a held object is its action() and, on the way up, action_release() --
## what VR's trigger calls on any held pickable -- and it stays in the hand. A plain click drops
## it; an FPS-snap object (plain click is its own) keeps Shift + click as its drop.
func _desktop_action() -> void:
	var pickup := DesktopPickup.new()
	add_child(pickup)
	var robot := _pickable_with("")
	var pressed := [0]
	var released := [0]
	robot.action_pressed.connect(func(_p: Variant) -> void: pressed[0] += 1)
	robot.action_released.connect(func(_p: Variant) -> void: released[0] += 1)
	pickup._grab_target(robot)
	_ok(pickup._held_object == robot, "action/the desktop hand holds it")
	_left(pickup, true, true)
	_ok(pressed[0] == 1 and released[0] == 0 and pickup._held_object == robot,
		"action/Shift + press on a held object is its action, as VR's trigger, and it stays held",
		"%d/%d" % [pressed[0], released[0]])
	_left(pickup, false, true)
	_ok(released[0] == 1 and pickup._held_object == robot,
		"action/the release is its action_release, not a drop", str(released[0]))
	_left(pickup, true, false)
	_left(pickup, false, false)
	_ok(pickup._held_object == null and pressed[0] == 1,
		"action/a plain click still drops it, and is no action", str(pressed[0]))

	var mouse := _pickable_with("var desktop_shift_drop := true\n")
	var mouse_pressed := [0]
	mouse.action_pressed.connect(func(_p: Variant) -> void: mouse_pressed[0] += 1)
	pickup._grab_target(mouse)
	_left(pickup, true, true)
	_left(pickup, false, true)
	_ok(pickup._held_object == null and mouse_pressed[0] == 0,
		"action/a desktop_shift_drop object keeps Shift + click as its only drop")

	var gun := _pickable_with("var desktop_fps_snap := true\n")
	var gun_pressed := [0]
	gun.action_pressed.connect(func(_p: Variant) -> void: gun_pressed[0] += 1)
	pickup._grab_target(gun)
	_left(pickup, true, true)
	_left(pickup, false, true)
	_ok(pickup._held_object == null and gun_pressed[0] == 0,
		"action/an FPS-snap object keeps Shift + click as its only drop")
	# Picked up with Shift to INSPECT, an FPS-snap object is held as anything else -- but its
	# Shift + click is still its drop, as its hint says.
	pickup._grab_target(gun, true)
	_ok(pickup._held_object == gun and pickup._inspect, "action/the light gun is held to inspect")
	_left(pickup, true, true)
	_left(pickup, false, true)
	_ok(pickup._held_object == null and gun_pressed[0] == 0,
		"action/inspected, its Shift + click still drops it", str(gun_pressed[0]))

	var stuck := _pickable_with("")
	var stuck_released := [0]
	stuck.action_released.connect(func(_p: Variant) -> void: stuck_released[0] += 1)
	pickup._grab_target(stuck)
	_left(pickup, true, true)
	pickup._clear_stale_left()   # the button is not down in a headless run: its release was lost
	_ok(stuck_released[0] == 1 and not pickup._action_armed,
		"action/a release that never arrived still ends the action", str(stuck_released[0]))
	pickup._drop()

	# Left drag on a held object: a turn only with the option on, else the release drops it.
	var spun := _pickable_with("")
	var was_on := AppPrefs.left_drag_turn
	for on: bool in [false, true]:
		AppPrefs.left_drag_turn = on
		pickup._grab_target(spun)
		_left(pickup, true, false)
		var drag := InputEventMouseMotion.new()
		drag.relative = Vector2(40.0, 0.0)
		pickup._unhandled_input(drag)
		var turning := pickup._left_turning
		var camera_still := DesktopPickup.left_drag
		_left(pickup, false, false)
		if on:
			_ok(turning and camera_still and pickup._held_object == spun,
				"left drag/option on: the drag turns it and the release keeps it")
		else:
			_ok(not turning and not camera_still and pickup._held_object == null,
				"left drag/option off (default): no turn, the mouse still looks, the release drops it")
		pickup._drop()
	AppPrefs.left_drag_turn = was_on
	await get_tree().process_frame
	for n: Node in [robot, mouse, gun, stuck, spun, pickup]:
		n.queue_free()


func _turning() -> void:
	var pickup := DesktopPickup.new()
	var held := XRToolsPickable.new()
	_ok(not pickup.is_turning(), "turning/nothing held, a middle drag turns nothing")
	pickup._middle_held = true
	_ok(not pickup.is_turning(), "turning/and the pointer stays live for it")
	pickup._held_object = held
	_ok(pickup.is_turning(), "turning/held and middle-dragged: a turn, no press starts")
	pickup._middle_held = false
	_ok(not pickup.is_turning(), "turning/the drag ends: its controls can be aimed at again")
	pickup._left_turning = true
	_ok(pickup.is_turning(), "turning/a left drag past the click is a turn too")
	pickup._left_turning = false
	pickup._drop_armed = true
	_ok(not pickup.is_turning(), "turning/a left press short of the drag is still a click")
	pickup._drop_armed = false
	_ok(pickup.on_ray(), "ray/held out on the ray: its own controls are out of reach")
	pickup._hand_hold = true
	_ok(not pickup.on_ray(), "ray/caught in the hand: they can be aimed at")
	_ok(not pickup.aims_past_held(), "ray/caught, the pointer does not pass its controls by")
	pickup._hand_hold = false
	pickup._grab_dist = DesktopPickup.NEAR_CONTROLS_DIST + 0.5
	_ok(pickup.aims_past_held(), "ray/far out on the ray a click puts it down: its controls are passed by")
	pickup._grab_dist = DesktopPickup.NEAR_CONTROLS_DIST - 0.1
	_ok(not pickup.aims_past_held(), "ray/brought near the eye on the ray, its cartridge and switches are aimed at")
	pickup._grab_dist = 1.5
	_ok(not pickup.defers_press(InteractionTarget.none()), "ray/nothing aimed at: no press is held back")
	# A part seated in the held object: a pickable held by a snap zone inside it.
	var zone := XRToolsSnapZone.new()
	held.add_child(zone)
	var loose := Node3D.new()
	_ok(not DesktopPickup.part_of(held, zone), "part/an empty slot is not a part")
	_ok(not DesktopPickup.part_of(held, loose), "part/a node that is no zone nor seated pickable is not a part")
	_ok(not DesktopPickup.part_of(held, held), "part/the holder is not its own part")
	var inner := XRToolsPickable.new()
	held.add_child(inner)
	_ok(DesktopPickup.part_of(held, inner), "part/a pickable under the held object (a disc in its tray) is a part")
	var elsewhere := XRToolsPickable.new()
	_ok(not DesktopPickup.part_of(held, elsewhere), "part/a pickable elsewhere in the room is not")
	elsewhere.free()
	loose.free()

	var button := Node3D.new()
	held.add_child(button)
	var other := Node3D.new()
	var at_button := InteractionTarget.new()
	at_button.kind = InteractionTarget.KIND_POINTER
	at_button.hit_node = button
	at_button.pointer_event_target = button
	at_button.action_node = button
	_ok(InteractionResolver.on_held(held, at_button), "ray/a control on the held object is on it")
	var at_other := InteractionTarget.new()
	at_other.kind = InteractionTarget.KIND_POINTER
	at_other.hit_node = other
	at_other.pointer_event_target = other
	at_other.action_node = other
	_ok(not InteractionResolver.on_held(held, at_other), "ray/a switch elsewhere in the room is not")
	_ok(not InteractionResolver.on_held(held, InteractionTarget.none()), "ray/nor is nothing")
	pickup._grab_dist = DesktopPickup.NEAR_CONTROLS_DIST - 0.1
	_ok(pickup.defers_press(at_button), "ray/near the eye, a press on its own control waits: a click works it, a drag turns it")
	_ok(not pickup.defers_press(at_other), "ray/a control elsewhere in the room is pressed at once (its slider still drags)")
	pickup._grab_dist = DesktopPickup.NEAR_CONTROLS_DIST + 0.5
	_ok(not pickup.defers_press(at_button), "ray/far out its controls are not aimed at, so nothing is held back")
	pickup._grab_dist = 1.5
	other.free()
	pickup._held_object = null
	held.free()
	pickup.free()


## A handheld's Hold (SPAWN > Systems): turned a quarter, its top edge goes to the side the
## turn names, in the VR grip and in the desktop hand, and the hands take the new side edges.
func _held_turned() -> void:
	_ok(_near(AppPrefs.hold_turn(AppPrefs.HOLD_REGULAR), 0.0), "held turned/regular is no turn")
	_ok(AppPrefs.hold_turn(AppPrefs.HOLD_CW) < 0.0 and AppPrefs.hold_turn(AppPrefs.HOLD_CCW) > 0.0,
		"held turned/clockwise is negative about the eye, counter-clockwise positive")
	var model := RetroSystemModelHandheld.new()
	model.body_size = Vector3(0.09, 0.032, 0.148)
	for left: bool in [true, false]:
		var plain := model.get_grip_anchor(left)
		var none := model.get_turned_grip_anchor(left, 0.0)
		_ok(none.is_equal_approx(plain), "held turned/no turn grips as before (%s hand)" % ("left" if left else "right"))
	for hold: String in [AppPrefs.HOLD_CW, AppPrefs.HOLD_CCW]:
		var turn := AppPrefs.hold_turn(hold)
		var side := 1.0 if hold == AppPrefs.HOLD_CW else -1.0
		var l := model.get_turned_grip_anchor(true, turn)
		var r := model.get_turned_grip_anchor(false, turn)
		# The device in the hand's frame is the anchor's inverse: its top edge (-Z) to the side.
		var top := l.affine_inverse().basis * Vector3.FORWARD
		_ok(top.is_equal_approx(Vector3(side, 0, 0)), "held turned/%s: the top edge points %s in the hand"
			% [hold, "right" if side > 0 else "left"], str(top))
		_ok(_near(l.basis.determinant(), 1.0), "held turned/%s: the grip is a rotation" % hold)
		# Left hand on the bottom edge for clockwise, the top edge for counter-clockwise.
		_ok(_near(l.origin.z, side * model.body_size.z * 0.5) and _near(r.origin.z, -side * model.body_size.z * 0.5),
			"held turned/%s: the hands hold the short edges" % hold, "%s %s" % [l.origin, r.origin])
		var at := Vector3(0, 0, -0.4)
		var b := Basis((-at).normalized(), turn) * DesktopPickup.screen_facing_basis(at)
		_ok((-b.z).is_equal_approx(Vector3(side, 0, 0)), "held turned/%s: in the desktop hand too" % hold, str(-b.z))
		_ok(_near(b.y.dot((-at).normalized()), 1.0), "held turned/%s: the screen still faces the eye" % hold)
	model.free()


func _bounds() -> void:
	var root := Node3D.new()
	add_child(root)
	_ok(DesktopPickup.visual_bounds(root).size == Vector3.ZERO, "bounds/nothing to see gives no box")
	var a := MeshInstance3D.new()
	a.mesh = BoxMesh.new()
	(a.mesh as BoxMesh).size = Vector3(0.2, 0.2, 0.2)
	a.position = Vector3(1.0, 0.0, 0.0)
	root.add_child(a)
	var box := DesktopPickup.visual_bounds(root)
	_ok(box.get_center().is_equal_approx(Vector3(1.0, 0.0, 0.0)), "bounds/the middle is where the mesh is", str(box))
	_ok(box.size.is_equal_approx(Vector3(0.2, 0.2, 0.2)), "bounds/and its size is the mesh's", str(box.size))
	# A second mesh far off, then hidden: only what shows counts.
	var b := MeshInstance3D.new()
	b.mesh = BoxMesh.new()
	(b.mesh as BoxMesh).size = Vector3(0.2, 0.2, 0.2)
	b.position = Vector3(-1.0, 0.0, 0.0)
	root.add_child(b)
	_ok(DesktopPickup.visual_bounds(root).get_center().is_equal_approx(Vector3.ZERO), "bounds/two meshes are held by their common middle")
	b.visible = false
	_ok(DesktopPickup.visual_bounds(root).get_center().is_equal_approx(Vector3(1.0, 0.0, 0.0)), "bounds/a hidden mesh does not count")
	# Scale and turn are applied.
	a.scale = Vector3(2.0, 1.0, 1.0)
	_ok(absf(DesktopPickup.visual_bounds(root).size.x - 0.4) < 0.001, "bounds/a scaled mesh is measured as scaled")
	a.scale = Vector3.ONE
	a.rotation_degrees = Vector3(0, 0, 45)
	_ok(DesktopPickup.visual_bounds(root).size.x > 0.25, "bounds/a turned one is measured by its corners")
	# Measured from the root's own space, wherever the root is.
	root.global_position = Vector3(5, 5, 5)
	root.rotation_degrees = Vector3(0, 90, 0)
	a.rotation = Vector3.ZERO
	_ok(DesktopPickup.visual_bounds(root).get_center().is_equal_approx(Vector3(1.0, 0.0, 0.0)), "bounds/the box is in the root's space however the root sits")
	root.free()


func _capture_hides_reticle() -> void:
	# The crosshair hides while a held device has the keyboard (F3), and comes back with it.
	var host := Node3D.new()
	add_child(host)
	var eligible := [true]
	var cap := ScrollLockCapture.attach(host, func() -> bool: return eligible[0], 0xF11C)
	_ok(not ScrollLockCapture.any_active(), "reticle/nothing captured: the crosshair stays")
	cap.set_active(true)
	eligible[0] = false
	_ok(not ScrollLockCapture.any_active(),
		"reticle/the device stops being eligible with no refresh(): it is back")
	eligible[0] = true
	cap.set_active(false)
	cap.set_active(true)
	_ok(ScrollLockCapture.any_active(), "reticle/a device has the keyboard: the crosshair hides")
	ScrollLockCapture.set_suspended(true)
	_ok(not ScrollLockCapture.any_active(), "reticle/typing in a text field: it is back")
	ScrollLockCapture.set_suspended(false)
	cap.set_active(false)
	_ok(not ScrollLockCapture.any_active(), "reticle/capture off: it is back")
	cap.set_active(true)
	cap.release()
	_ok(not ScrollLockCapture.any_active(), "reticle/the device let go: it is back")
	host.free()


## Shift+click on a light gun or a Wii Remote picks it up to LOOK AT: on the ray like anything
## else, turnable, and not playing. A plain click still raises it to aim.
func _inspect() -> void:
	for path: String in ["res://Scenes/Objects/peripherals/light_gun.tscn",
			"res://Scenes/Objects/controllers/wii/wiimote.tscn"]:
		await _inspect_one(path)


func _inspect_one(path: String) -> void:
	var name := path.get_file().get_basename()
	var stage := Node3D.new()
	add_child(stage)
	var pickup := DesktopPickup.new()
	stage.add_child(pickup)
	var gun := (load(path) as PackedScene).instantiate() as XRToolsPickable
	stage.add_child(gun)
	gun.global_position = Vector3(0, 0, -1.0)
	await get_tree().physics_frame

	pickup._grab_target(gun, true)
	_ok(pickup.held_object() == gun, "inspect/%s: Shift+click picks it up" % name)
	_ok(not pickup._is_fps_snap(), "inspect/%s: held on the ray, not raised to the FPS slot" % name)
	_ok(DesktopPickup.inspecting(gun), "inspect/%s: it is told it is being looked at" % name)
	_ok(gun.get("_desktop_held") == false, "inspect/%s: it does not take the game's input" % name)
	_ok(not pickup._needs_shift_drop(), "inspect/%s: a plain click drops it" % name)
	var before := pickup._hand_pivot.global_basis
	var turn := InputEventMouseMotion.new()
	turn.relative = Vector2(40, 0)
	pickup._turn_held(turn)
	_ok(not pickup._hand_pivot.global_basis.is_equal_approx(before), "inspect/%s: it can be turned" % name)
	pickup._drop()
	_ok(not DesktopPickup.inspecting(gun) and not pickup._inspect, "inspect/%s: ends with the drop" % name)

	await get_tree().physics_frame
	pickup._grab_target(gun, false)
	_ok(pickup._is_fps_snap(), "inspect/%s: a plain click still raises it to aim" % name)
	_ok(gun.get("_desktop_held") == true and not DesktopPickup.inspecting(gun),
		"inspect/%s: and then it plays" % name)
	pickup._drop()
	stage.queue_free()
	await get_tree().process_frame


func _rules() -> void:
	var pickup := DesktopPickup.new()
	pickup._hand_hold = true
	pickup._grab_dist = 1.0
	pickup._release_to_ray()
	_ok(not pickup._hand_hold, "rules/a notch out of the hand puts it back on the ray")
	_ok(is_equal_approx(pickup._grab_dist, DesktopPickup.MIN_DIST),
		"rules/at the pull-in limit, one notch from catching it again", str(pickup._grab_dist))
	pickup.free()
	_ok(DesktopPickup.HAND_LOCAL.z < 0.0, "rules/the hand is in front of the camera")
	_ok(DesktopPickup.HAND_DEADZONE_YAW > 0.0 and DesktopPickup.HAND_DEADZONE_YAW <= 8.0
		and DesktopPickup.HAND_DEADZONE_PITCH > 0.0 and DesktopPickup.HAND_DEADZONE_PITCH <= 8.0,
		"rules/the dead zone is small: what is in the hand stays in front of you, not trailing")


## A held stylus over a touch screen is drawn AT the crosshair (DesktopPickup.touch_tool_pose): its tip on the glass
## while the click is down, lifted off it otherwise, its body out of the way toward the lower right of the view; and
## only a node that answers touch_surface_normal is a touch surface (a DS's body only where its screen was hit).
func _touch_tool() -> void:
	var eye := Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0))
	var hit := Vector3(0.05, 1.2, -0.5)
	var normal := Vector3(0, 0.6, 0.8).normalized()   # a screen tipped back toward the eye
	var tip_local := Vector3(0, 0, -0.12)             # a pen whose tip is 12 cm down its -Z
	var down := DesktopPickup.touch_tool_pose(tip_local, hit, normal, eye, true)
	_ok((down * tip_local).distance_to(hit) < 0.0001, "touch/pressed, the tip is on the glass at the crosshair", str(down * tip_local))
	var up := DesktopPickup.touch_tool_pose(tip_local, hit, normal, eye, false)
	var lift := (up * tip_local - hit).dot(normal)
	_ok(_near(lift, DesktopPickup.TOUCH_HOVER_LIFT) and (up * tip_local - hit).length() < DesktopPickup.TOUCH_HOVER_LIFT + 0.0001,
			"touch/not pressed, it hovers straight above the point", str(lift))
	var flipped := DesktopPickup.touch_tool_pose(tip_local, hit, -normal, eye, false)
	_ok((flipped * tip_local - hit).dot(normal) > 0.0, "touch/a normal given facing away is turned to the eye")
	# The body stands out of the glass on the eye's side and runs back toward the hand, low on the right of the view
	# (not between the eye and the point).
	var body := down.origin - hit
	_ok(body.dot(normal) > 0.1 * body.length(), "touch/the pen's body stands off the glass on the eye's side", str(body))
	# On screen: from the tip at the crosshair toward the lower right.
	var tip_eye := eye.affine_inverse() * hit
	var body_eye := eye.affine_inverse() * down.origin
	var tip_px := Vector2(tip_eye.x, tip_eye.y) / -tip_eye.z
	var body_px := Vector2(body_eye.x, body_eye.y) / -body_eye.z
	_ok(body_px.x > tip_px.x and body_px.y < tip_px.y, "touch/and runs toward the lower right of the view, where the hand is",
			"tip %s, body %s" % [tip_px, body_px])
	# What counts as a touch surface.
	var pad := HandheldTouchPad.new()
	var plain := Node3D.new()
	var t := InteractionTarget.new()
	t.kind = InteractionTarget.KIND_POINTER
	t.pointer_event_target = pad
	t.hit_node = pad
	_ok(DesktopPickup._touch_surface_of(t) == pad, "touch/a touch pad hit is a touch surface")
	t.pointer_event_target = plain
	t.hit_node = plain
	_ok(DesktopPickup._touch_surface_of(t) == null, "touch/a plain node is not")
	pad.free()
	plain.free()


## The crosshair: a pointing hand on a touch surface (DesktopReticle.set_touch_hand), and up while a capture that
## keeps it is on (the Sega Pico's: its keys play while its pen points), hidden by any other capture.
func _reticle() -> void:
	var reticle := (load("res://Scripts/Desktop/desktop_reticle.gd") as GDScript).new() as Control
	add_child(reticle)
	reticle.call("set_touch_hand", true)
	_ok(bool(reticle.call("is_touch_hand")), "reticle/on a touch surface it is a pointing hand")
	reticle.call("set_touch_hand", false)
	_ok(not bool(reticle.call("is_touch_hand")), "reticle/off it, the crosshair again")
	reticle.queue_free()
	var host := Node3D.new()
	add_child(host)
	var cap := ScrollLockCapture.attach(host, func() -> bool: return true, 0xEC17)
	cap.keeps_reticle = true
	cap.set_active(true)
	_ok(ScrollLockCapture.any_active() and not ScrollLockCapture.any_active_hiding_reticle(),
			"reticle/a capture that keeps it (the Pico's) leaves the crosshair up")
	cap.keeps_reticle = false
	_ok(ScrollLockCapture.any_active_hiding_reticle(), "reticle/any other capture still hides it")
	cap.release()
	host.queue_free()

func _right(pickup: DesktopPickup, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_RIGHT
	ev.pressed = pressed
	pickup._unhandled_input(ev)


func _tap(pickup: DesktopPickup) -> void:
	_right(pickup, true)
	_right(pickup, false)


func _script_of(source: String) -> GDScript:
	var src := GDScript.new()
	src.source_code = source
	src.reload()
	return src


## A stand-in for an input script that reads the desktop off hand's call.
const MUTE_SRC := "extends Node\nvar calls: Array = []\nfunc desktop_off_hand(on: bool) -> void:\n\tcalls.append(on)\n"


## The desktop OFF HAND (right click): a tap stows what is in the main hand to the side, leaving it free;
## a tap with something stowed swaps; an empty hand takes it back; holding peeks. Nothing is re-picked
## (the pivots swap roles), so every object's grab handlers run once.
func _offhand() -> void:
	var pickup := DesktopPickup.new()
	add_child(pickup)
	var a := _pickable_with("")
	var b := _pickable_with("")
	var events := {"grabbed": 0, "released": 0}
	for o: XRToolsPickable in [a, b]:
		o.grabbed.connect(func(_p: Variant, _by: Variant) -> void: events["grabbed"] += 1)
		o.released.connect(func(_p: Variant, _by: Variant) -> void: events["released"] += 1)
	var mute := Node.new()
	mute.set_script(_script_of(MUTE_SRC))
	a.add_child(mute)

	pickup._grab_target(a)
	var pivot_a := a.get_picked_up_by()
	_tap(pickup)
	_ok(pickup._held_object == null and pickup.off_held_object() == a and DesktopPickup.off_hand(a),
		"offhand/a tap stows what is in the hand: the main hand is empty, the off hand has it")
	_ok(not pickup.is_holding() and pickup.is_off_holding(),
		"offhand/is_holding() is the MAIN hand only, so a spawn goes to the free hand")
	_ok(a.get_picked_up_by() == pivot_a and a.is_picked_up(),
		"offhand/it stays picked up by the same pivot")
	_ok(mute.calls == [true], "offhand/its input is told it is stowed", str(mute.calls))
	pickup._tick_off(0.05)
	_ok(pickup._off_badge != null and pickup._off_badge.visible and pickup._off_badge.texture != null,
		"offhand/the stowed object wears the yellow off-hand badge")

	pickup._grab_target(a)
	_ok(pickup._held_object == null, "offhand/what is in the off hand cannot be grabbed a second time")
	pickup._grab_target(b)
	_ok(pickup._held_object == b and b.get_picked_up_by() != pivot_a,
		"offhand/the main hand takes something else, on the OTHER pivot")

	var grabbed := int(events["grabbed"])
	var released := int(events["released"])
	var pivot_b := b.get_picked_up_by()
	_tap(pickup)
	_ok(pickup._held_object == a and pickup.off_held_object() == b,
		"offhand/a tap with both hands full swaps them")
	pickup._tick_off(0.05)
	var at_b := pickup._off.pivot.global_transform * pickup._off.focus_local
	_ok(pickup._off_badge.visible and pickup._off_badge.global_position.distance_to(at_b) < 0.5,
		"offhand/the badge follows to the newly stowed object")
	_ok(a.get_picked_up_by() == pivot_a and b.get_picked_up_by() == pivot_b
		and int(events["grabbed"]) == grabbed and int(events["released"]) == released,
		"offhand/a swap re-picks nothing: no grabbed/released on either")
	_ok(mute.calls == [true, false], "offhand/taken back, its input is told so", str(mute.calls))
	_ok(pickup._hand_hold and not DesktopPickup.off_hand(a) and DesktopPickup.off_hand(b),
		"offhand/what comes back is caught in the hand")

	pickup._drop()
	_ok(pickup._held_object == null and pickup.off_held_object() == b,
		"offhand/dropping the main object leaves the off hand alone")
	_tap(pickup)
	_ok(pickup._held_object == b and not pickup.is_off_holding(),
		"offhand/a tap with an empty hand takes the stowed object back")
	_tap(pickup)
	_ok(pickup._held_object == null and pickup.off_held_object() == b,
		"offhand/and a second tap stows it again")
	pickup._tap_off_hand()
	pickup._drop()

	# The side: left by default, right when left-handed; in the middle while peeking.
	var was := AppPrefs.left_handed
	pickup._grab_target(a)
	_tap(pickup)
	for i in 80:
		pickup._tick_off(0.05)
	var x_default := pickup._off.pivot.global_position.x
	AppPrefs.left_handed = true
	for i in 80:
		pickup._tick_off(0.05)
	var x_left_handed := pickup._off.pivot.global_position.x
	AppPrefs.left_handed = was
	_ok(x_default < -0.05 and x_left_handed > 0.05,
		"offhand/the off hand is on the left, and on the right for a left-handed player",
		"%.3f / %.3f" % [x_default, x_left_handed])

	for i in 80:
		pickup._tick_off(0.05)
	# The main hand takes b, caught; the right button then peeks a into the view.
	pickup._grab_target(b)
	pickup._catch()
	pickup._hold_blend = 1.0
	var b_rest := pickup._hand_pose(1.0)
	_right(pickup, true)
	pickup._rmb_ms -= 1000
	for i in 80:
		pickup._tick_off(0.05)
	var x_peek := pickup._off.pivot.global_position.x
	_ok(pickup._peeking and absf(x_peek) < 0.02,
		"offhand/holding the button brings it to the middle of the view", "%.3f" % x_peek)
	_ok(pickup._hand_pose(1.0).is_equal_approx(b_rest),
		"offhand/the main hand's object does not move while the off hand peeks")
	# The mouse with the button down moves the STOWED object across the view, never what the main hand holds;
	# the look stays still.
	_ok(DesktopPickup.right_drag, "offhand/with the button down and something stowed the look-around is told to stand still")
	var y_peek := pickup._off.pivot.global_position.y
	var moved := InputEventMouseMotion.new()
	moved.relative = Vector2(6.0, -4.0)
	pickup._unhandled_input(moved)
	for i in 80:
		pickup._tick_off(0.05)
	var at_rest := pickup._off.pivot.global_position
	_ok(pickup._peek_off.x > 0.0 and pickup._peek_off.y > 0.0 and at_rest.x > x_peek and at_rest.y > y_peek,
		"offhand/the mouse moves the stowed object right and up in the view", str(pickup._peek_off))
	_ok(pickup._hand_pose(1.0).is_equal_approx(b_rest),
		"offhand/and what the main hand holds stays where it is")
	# Anywhere in the view: a long drag reaches the far edge, not a part of the way.
	var far := InputEventMouseMotion.new()
	far.relative = Vector2(100000.0, 0.0)
	pickup._unhandled_input(far)
	var cam_fov := 75.0
	var z := absf(pickup._point_for(pickup._off.focus_width, pickup._off.focus_radius).z + pickup._peek_dz)
	var half_w := z * tan(deg_to_rad(cam_fov) * 0.5) * pickup.get_viewport().get_visible_rect().size.x / pickup.get_viewport().get_visible_rect().size.y
	_ok(is_equal_approx(pickup._peek_off.x, half_w), "offhand/it can be taken all the way to the edge of the view", "%.3f / %.3f" % [pickup._peek_off.x, half_w])
	pickup._unhandled_input(moved)
	var dz_before := pickup._peek_dz
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	pickup._unhandled_input(wheel)
	_ok(pickup._peek_dz < dz_before, "offhand/the wheel sends the stowed object further off while peeking", str(pickup._peek_dz))
	# Left held as well (not on a control): the mouse TURNS the stowed object instead of moving it.
	var basis_before := pickup._off.cam_basis
	var off_at := pickup._peek_off
	_left(pickup, true, false)
	_ok(pickup._off_turning and pickup.is_turning(), "offhand/left with right held turns the stowed object; no press starts")
	pickup._unhandled_input(moved)
	_ok(not pickup._off.cam_basis.is_equal_approx(basis_before) and pickup._peek_off == off_at,
		"offhand/the left drag turns it in place, it does not move")
	_ok(pickup._hand_pose(1.0).is_equal_approx(b_rest) and pickup._held_object == b,
		"offhand/and the main hand's object neither turns nor drops")
	_left(pickup, false, false)
	_ok(not pickup._off_turning and pickup._held_object == b, "offhand/left up ends the turn and drops nothing")
	pickup._unhandled_input(moved)
	_ok(pickup._peek_off != off_at, "offhand/the mouse moves it again with only the right button down")
	_right(pickup, false)
	_ok(not DesktopPickup.right_drag, "offhand/the look-around is free again with the button up")
	var off_before := pickup._peek_off
	pickup._unhandled_input(moved)
	_ok(pickup._peek_off == off_before and not pickup._peeking,
		"offhand/without the button the mouse moves nothing here")
	for i in 80:
		pickup._tick_off(0.05)
	_ok(not pickup._peeking and pickup.off_held_object() == a and pickup._off.pivot.global_position.x < -0.05,
		"offhand/letting go of a peek puts it back at the side and swaps nothing")
	# An empty main hand: the view still stands still while the button is down, and the stowed object follows the mouse.
	pickup._drop()
	_right(pickup, true)
	_ok(DesktopPickup.right_drag, "offhand/with the main hand empty the view still stands still while the button is down")
	var before_empty := pickup._peek_off
	pickup._unhandled_input(moved)
	_ok(pickup._peek_off != before_empty, "offhand/and the stowed object follows the mouse then too")
	_right(pickup, false)

	_ok(pickup._fps_local(DesktopPickup.FPS_SNAP_LOCAL).origin.x > 0.0, "offhand/the light gun slot is lower right")
	AppPrefs.left_handed = true
	_ok(pickup._fps_local(DesktopPickup.FPS_SNAP_LOCAL).origin.x < 0.0
		and pickup._fps_local(DesktopPickup.FPS_SNAP_COMPANION_LOCAL).origin.x > 0.0,
		"offhand/left-handed mirrors the light gun slot and its companion's")
	AppPrefs.left_handed = was

	# An external release (a snap zone, a script) empties the hand without a ghost.
	a.drop()
	_ok(not pickup.is_off_holding() and not DesktopPickup.off_hand(a),
		"offhand/released from outside, the off hand forgets it")
	_ok(pickup._off_badge == null or not pickup._off_badge.visible, "offhand/and the badge goes with it")
	if pickup._off_badge != null:
		# Emptied without _clear_off (a tap taking the stowed thing back into the main hand sets _off to null).
		pickup._off_badge.visible = true
		pickup._off = null
		pickup._tick_off(0.05)
		_ok(not pickup._off_badge.visible, "offhand/an off hand emptied by any path shows no badge")

	# What keeps the right click for itself is never stowed, and the click is not taken.
	for props: String in ["var desktop_fps_snap := true\n", "var desktop_shift_drop := true\n"]:
		var own := _pickable_with(props)
		pickup._grab_target(own)
		_right(pickup, true)
		_ok(not pickup._rmb_down and pickup._held_object == own,
			"offhand/%s: the right click is its own, not the off hand's" % props.strip_edges())
		_right(pickup, false)
		pickup._drop()
		own.queue_free()
	_right(pickup, true)
	_ok(not pickup._rmb_down, "offhand/nothing held and nothing stowed: the right click goes on")
	_right(pickup, false)

	pickup.queue_free()
	a.queue_free()
	b.queue_free()
	await get_tree().process_frame


## A flat thing with a face to read (a book, a comic: desktop_hold_face) is held to FIT the view: as near as the
## view allows with a border all round, whichever of width and height fills first, its face to the eye.
const FACE_SRC := "var face := {\"center\": Vector3(0.1, 0.0, 0.0), \"width\": 0.5, \"height\": 0.3, \"normal\": Vector3.BACK, \"up\": Vector3.UP}\nvar stamp := 1\nfunc desktop_hold_face() -> Dictionary:\n\treturn face\nfunc desktop_hold_stamp() -> int:\n\treturn stamp\n"


func _book_hold() -> void:
	var vh := 2.0 * tan(deg_to_rad(75.0) * 0.5)
	var vw := vh * 16.0 / 9.0
	# Fits, with the border, on the side that limits it.
	var wide := DesktopPickup.fit_distance(0.8, 0.3, 75.0, 16.0 / 9.0)
	_ok(is_equal_approx(wide, 0.8 / (DesktopPickup.HAND_FIT_FRACTION * vw)),
		"book/a wide face is as near as its WIDTH allows", str(wide))
	var tall := DesktopPickup.fit_distance(0.2, 0.6, 75.0, 16.0 / 9.0)
	_ok(is_equal_approx(tall, 0.6 / (DesktopPickup.HAND_FIT_FRACTION * vh)),
		"book/a tall face is as near as its HEIGHT allows", str(tall))
	for d: float in [wide, tall]:
		_ok(d >= DesktopPickup.HAND_FOCUS_MIN and d <= DesktopPickup.HAND_FIT_MAX, "book/the distance is within the limits")
	_ok(is_equal_approx(DesktopPickup.fit_distance(0.01, 0.01, 75.0, 16.0 / 9.0), DesktopPickup.HAND_FOCUS_MIN)
		and is_equal_approx(DesktopPickup.fit_distance(9.0, 9.0, 75.0, 16.0 / 9.0), DesktopPickup.HAND_FIT_MAX),
		"book/a speck is no nearer than the near limit, a wall no further than the far one")

	var pickup := DesktopPickup.new()
	add_child(pickup)
	var book := _pickable_with(FACE_SRC)
	pickup._grab_target(book)
	pickup._catch()
	var size := pickup.get_viewport().get_visible_rect().size
	var want := DesktopPickup.fit_distance(0.5, 0.3, 75.0, size.x / maxf(size.y, 1.0))
	_ok(is_equal_approx(pickup._hand_focus_width, 0.5) and is_equal_approx(pickup._hand_focus_height, 0.3),
		"book/caught, it is held by its face: width and height both")
	_ok(is_equal_approx(-pickup._hand_point().z, want) and is_zero_approx(pickup._hand_point().x),
		"book/held in the middle of the view at the distance that fits it", str(pickup._hand_point()))
	var eye := (-pickup._hand_point()).normalized()
	_ok((pickup._hand_cam_basis * Vector3.BACK).dot(eye) > 0.999 and (pickup._hand_cam_basis * Vector3.UP).y > 0.9,
		"book/its face is to the eye and its top edge up")

	# The picture's field of view is the setting's, not the zoomed property the desktop camera carries.
	var xr_cam := XRCamera3D.new()
	xr_cam.fov = 39.0
	var plain_cam := Camera3D.new()
	plain_cam.fov = 39.0
	_ok(is_equal_approx(DesktopPickup.view_fov(xr_cam), AppPrefs.desktop_fov),
		"book/the desktop camera is drawn at the Field of View setting, whatever zoom set its property to")
	_ok(is_equal_approx(DesktopPickup.view_fov(plain_cam), 39.0), "book/any other camera is taken at its word")
	xr_cam.free()
	plain_cam.free()

	# A face read in the hand has no frame round it; a thing held as before keeps its outline.
	var outline := PickableHighlight.new()
	book.add_child(outline)
	pickup._dim_held_outline()
	_ok(pickup._dimmed == outline, "book/the outline round a face read in the hand is switched off")
	pickup._hand_face_stamp = -1
	pickup._dim_held_outline()
	_ok(pickup._dimmed == null, "book/a thing with no face keeps its outline")
	pickup._hand_face_stamp = 1

	# What the screen says about the fit scales the distance (a book that fills too little comes nearer).
	var z_before := -pickup._hand_point().z
	pickup._hand_fit_gain = 0.5
	_ok(is_equal_approx(-pickup._hand_point().z, maxf(z_before * 0.5, DesktopPickup.HAND_FOCUS_MIN)),
		"book/a measured gain scales the distance", "%.3f -> %.3f" % [z_before, -pickup._hand_point().z])
	pickup._hand_fit_gain = 1.0

	# Opened (or resized) in the hand: refitted, nothing jumps.
	var piv := pickup._hand_pivot.global_transform
	var held_before := piv * pickup._hand_focus_local
	book.set("face", {"center": Vector3(0.0, 0.0, 0.0), "width": 1.0, "height": 0.3, "normal": Vector3.BACK, "up": Vector3.UP})
	book.set("stamp", 2)
	pickup._refit_face()
	_ok(is_equal_approx(pickup._hand_focus_width, 1.0) and is_zero_approx(pickup._hold_blend),
		"book/opened in the hand it is fitted again and eases there")
	_ok((pickup._catch_from * pickup._hand_focus_local).is_equal_approx(held_before),
		"book/the refit starts from where the book is, so it does not jump")
	var stamp_now := pickup._hand_face_stamp
	pickup._refit_face()
	_ok(pickup._hand_face_stamp == stamp_now, "book/nothing changed, nothing refitted")

	# A plain thing keeps its old hold: no face, no fit.
	pickup._drop()
	var plain := _pickable_with("")
	pickup._grab_target(plain)
	pickup._catch()
	_ok(is_zero_approx(pickup._hand_focus_height) and pickup._hand_face_stamp == -1,
		"book/a thing with no face is held as before")
	pickup._drop()
	pickup.queue_free()
	book.queue_free()
	plain.queue_free()
	await get_tree().process_frame
