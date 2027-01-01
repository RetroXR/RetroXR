## Stylus self-tests: a held stylus pokes in the hand's place (PokeTip.held_tool), and a model's baked
## stylus is docked as a pickable in a cradle at its silo (Stylus.dock).
##
##     "$godot" --headless --path RetroXR res://Tests/stylus_tests.tscn
##
## tool/   a hand holding a thing with poke_tool_tip() pokes from that tip, and still pokes;
##         a hand holding anything else does not poke; an empty hand pokes from its finger;
## dock/   a model with a `Stylus` mesh and a `StylusBay`: the mesh is hidden, a Stylus stands
##         where it was, its tip is the end away from the bay, it lies in its cradle, and
##         undock takes both away; a model with no stylus docks nothing.
##
## hold/   a hand holds it down the controller's handle (the grip pose's +Z, pitched down), through its middle, in either hand,
##         whatever way its body and the grip are turned; with no grip pose, along the hand's -Z; a snap zone
##         is not given the hand's hold.
## turn/   the holding hand's stick turns it in the hand, slowly, about the middle of the hold, the tip going the way the
##         stick is pushed in either hand; that stick stops walking the player; where it is left is saved, shown in
##         OPTIONS and is how it is taken again; a hand holding one is not drawn.
## hand/   the hand drawn on it: the stylus between the fingertips and over the web of the thumb at every hold, rolled as
##         near the real hand as that lets it; none with the option to hide it or with controllers drawn.
## finger/ the index finger off the trigger lifts and pokes from its own tip, and back on it the stylus does again; not
##         before that trigger has told a finger, nor while the stylus is pressed on something.
## prim/   the DS and 3DS primitives dock their stylus, its tip at the front, the bay at the back.
##
## Exits 0 when everything passes, 1 otherwise. The preferences file it saves to is put back.
extends "res://Tests/test_suite.gd"

const PICKUP_SCENE := preload("res://addons/godot-xr-tools/functions/function_pickup.tscn")
const PICKUP_STUB := "extends Node\nvar picked_up_object = null\n"


class ToolStub extends Node3D:
	var tip := Vector3(0.0, 0.0, -0.1)

	func poke_tool_tip() -> Vector3:
		return global_transform * tip


func _ready() -> void:
	suite_tag = "stylus"
	await _tool()
	await _dock()
	_hold()
	_plant()
	await _plant_cord()
	_turn_hold()
	_hand_seat()
	await _turn_in_hand()
	await _primitives()
	_finish()


func _hand() -> Node3D:
	var ctrl := Node3D.new()
	ctrl.name = "Hand"
	add_child(ctrl)
	var pk := Node.new()
	pk.name = "FunctionPickup"
	var script := GDScript.new()
	script.source_code = PICKUP_STUB
	script.reload()
	pk.set_script(script)
	ctrl.add_child(pk)
	var tip := Node3D.new()
	tip.name = "PokeTip"
	tip.position = Vector3(0.0, 0.0, -0.06)
	ctrl.add_child(tip)
	return ctrl


func _tool() -> void:
	var ctrl := _hand()
	ctrl.position = Vector3(1.0, 1.0, 1.0)
	await get_tree().process_frame
	_ok(PokeTip.is_poking(ctrl), "tool/empty hand pokes")
	_ok(not CapsenseHand.hand_is_full(ctrl), "turn/an empty hand is drawn")
	_ok(PokeTip.tip_of(ctrl).is_equal_approx(Vector3(1.0, 1.0, 0.94)), "tool/empty hand pokes from its finger",
			str(PokeTip.tip_of(ctrl)))
	var other := Node3D.new()
	add_child(other)
	ctrl.get_node("FunctionPickup").set("picked_up_object", other)
	await get_tree().process_frame
	_ok(not PokeTip.is_poking(ctrl), "tool/a hand holding a box does not poke")
	_ok(PokeTip.held_tool(ctrl) == null, "tool/a box is no tool")
	_ok(CapsenseHand.hand_is_full(ctrl), "turn/nor is one holding a box")
	var pen := ToolStub.new()
	add_child(pen)
	pen.position = Vector3(0.0, 2.0, 0.0)
	ctrl.get_node("FunctionPickup").set("picked_up_object", pen)
	await get_tree().process_frame
	_ok(PokeTip.held_tool(ctrl) == pen, "tool/the stylus is the held tool")
	_ok(CapsenseHand.hand_is_full(ctrl), "turn/a hand holding a stylus is not drawn, though it pokes")
	_ok(PokeTip.is_poking(ctrl), "tool/a hand holding a stylus pokes")
	_ok(PokeTip.tip_of(ctrl).is_equal_approx(Vector3(0.0, 2.0, -0.1)), "tool/it pokes from the stylus's tip",
			str(PokeTip.tip_of(ctrl)))
	ctrl.queue_free()
	other.queue_free()
	pen.queue_free()
	await get_tree().process_frame


func _dock() -> void:
	var system := Node3D.new()
	system.name = "System"
	add_child(system)
	system.position = Vector3(0.0, 1.0, 0.0)
	var model := Node3D.new()
	model.name = "Model"
	system.add_child(model)
	# A stylus lying along +X: 80 mm long, 4 mm thick, its silo's mouth at its +X end.
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.002
	mesh.bottom_radius = 0.002
	mesh.height = 0.08
	var baked := MeshInstance3D.new()
	baked.name = "Stylus"
	baked.mesh = mesh
	baked.transform = Transform3D(Basis(Vector3.BACK, -PI / 2.0), Vector3(0.05, 0.0, 0.0))
	model.add_child(baked)
	var bay := Node3D.new()
	bay.name = "StylusBay"
	bay.position = Vector3(0.09, 0.0, 0.0)
	model.add_child(bay)
	await get_tree().process_frame

	var s := Stylus.dock(system, model)
	_ok(s != null, "dock/a model with a stylus docks one")
	if s == null:
		return
	await get_tree().physics_frame
	await get_tree().physics_frame
	_ok(not baked.visible, "dock/the baked mesh is hidden")
	_ok(s.is_in_group(Stylus.GROUP), "dock/it is a stylus")
	_ok(not s.is_in_group("spawned"), "dock/nothing saves it")
	var tip := s.poke_tool_tip()
	_ok(tip.distance_to(Vector3(0.01, 1.0, 0.0)) < 0.001, "dock/its tip is the end away from the bay", str(tip))
	_ok(s.global_position.distance_to(Vector3(0.09, 1.0, 0.0)) < 0.001, "dock/its origin is its head, by the bay",
			str(s.global_position))
	_ok(s.captive_well.global_position.distance_to(Vector3(0.09, 1.0, 0.0)) < 0.001,
			"dock/a hand takes it at its head, not its middle", str(s.captive_well.global_position))
	_ok(s.to_global(s.center_of_mass).distance_to(Vector3(0.05, 1.0, 0.0)) < 0.001, "dock/its mass stays in its middle")
	_ok(is_instance_valid(s.captive_well) and s.captive_well.picked_up_object == s, "dock/it lies in its cradle")
	_ok(s.captive_well.get_parent() == system, "dock/the cradle rides the machine")
	var well := s.captive_well
	Stylus.undock(s)
	await get_tree().process_frame
	_ok(not is_instance_valid(s) and not is_instance_valid(well), "dock/undock takes the stylus and its cradle away")

	var bare := Node3D.new()
	system.add_child(bare)
	_ok(Stylus.dock(system, bare) == null, "dock/a model with no stylus docks nothing")
	system.queue_free()
	await get_tree().process_frame


const PRIMITIVES := {
	"nds": "res://Scenes/Objects/system_models/nds_primitive.tscn",
	"dsi": "res://Scenes/Objects/system_models/dsi_primitive.tscn",
	"dsixl": "res://Scenes/Objects/system_models/dsi_xl_primitive.tscn",
	"n3ds": "res://Scenes/Objects/system_models/n3ds_primitive.tscn",
}


## Where the stylus lands when the hand's grabber is at `hand` and the grab point is `hold`: the grab driver puts the
## object so the point's frame meets the grabber's.
func _held_at(hand: Transform3D, hold: Transform3D) -> Transform3D:
	return hand * hold.affine_inverse()


func _hold() -> void:
	var hand := Transform3D(Basis(Vector3(0.3, 1.0, 0.2).normalized(), 0.7), Vector3(0.4, 1.2, -0.3))
	# A Quest-like grip: tilted ~40 deg up off the aim ray and set back and down a little.
	var grip := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(40.0)), Vector3(0.0, -0.03, 0.05))
	# OpenXR: the grip's -Z runs from the little finger to the thumb, so the handle's bottom is its +Z.
	var down := Stylus.down_handle(grip)
	var handle := (hand.basis * -down.basis.z).normalized()
	var fist := hand * down.origin
	_ok(absf(handle.angle_to(hand.basis * grip.basis.z) - Stylus.TIP_PITCH) < 0.001, "hold/it is TIP_PITCH off the handle's axis")
	var level := -Stylus.down_handle(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(60.0)), Vector3.ZERO)).basis.z
	_ok(level.y < -sin(deg_to_rad(60.0)) - 0.05, "hold/pitched DOWN: steeper than a Quest's handle", str(level))
	_ok(is_equal_approx((grip.affine_inverse() * down.origin).x, Stylus.HANDLE_SIDE)
			and is_equal_approx((grip.affine_inverse() * Stylus.down_handle(grip, true).origin).x, -Stylus.HANDLE_SIDE),
			"hold/through the handle's middle, mirrored in the left hand")
	for length: float in [0.069, 0.075, 0.095, 0.175]:
		var reach := Stylus.tip_reach(length)
		_ok(reach > 0.06 and length - reach > 0.0, "hold/%.0f mm long: tip clear of the fingers, head past the middle of the fist" % (length * 1000.0), str(reach))
	# Stylus bodies whose tip lies along different axes and lengths (the docked ones' frames are the baked mesh's).
	for tip: Vector3 in [Vector3(0.0, 0.0, 0.085), Vector3(-0.075, 0.0, 0.0), Vector3(0.0, 0.1, 0.0), Vector3(0.03, -0.06, 0.04)]:
		var body := _held_at(hand, Stylus.hold_in_body(tip, down, Stylus.tip_reach(tip.length())))
		var head_w := body.origin
		var tip_w := body * tip
		var axis := (tip_w - head_w).normalized()
		_ok(axis.dot(handle) > 0.9999, "hold/tip %s: it lies along the handle, tip to its bottom" % str(tip),
				"axis %s handle %s" % [str(axis), str(handle)])
		_ok(tip_w.distance_to(fist + handle * Stylus.tip_reach(tip.length())) < 0.0005,
				"hold/tip %s: its tip stands tip_reach past the fist" % str(tip), str(tip_w))
		_ok(absf(body.basis.determinant() - 1.0) < 0.001, "hold/tip %s: held unscaled and unmirrored" % str(tip))
	# No grip pose: along the hand's own -Z (the desktop hand, hand tracking).
	var flat := _held_at(hand, Stylus.hold_in_body(Vector3(0.0, 0.0, 0.085), Transform3D.IDENTITY, Stylus.MIN_TIP_REACH))
	var flat_axis := (flat * Vector3(0.0, 0.0, 0.085) - flat.origin).normalized()
	_ok(flat_axis.dot(-hand.basis.z) > 0.9999, "hold/no grip pose: along the hand's -Z", str(flat_axis))
	_ok(flat_axis.dot(handle) < 0.95, "hold/the control: the handle is not the hand's -Z")
	# The cradle takes it by no hand hold (a snap zone is not a hand).
	var s := Stylus.new()
	s.tip_local = Vector3(0.0, 0.0, 0.085)
	add_child(s)
	var zone := Node3D.new()
	add_child(zone)
	_ok(s._get_grab_point(zone, null) == null, "hold/a snap zone takes it by no grab point")
	_ok(s.get_node_or_null("HandHold") == null, "hold/and no hand hold is made for it")
	s.queue_free()
	zone.queue_free()


func _primitives() -> void:
	for key: String in PRIMITIVES:
		var system := Node3D.new()
		system.name = "System"
		add_child(system)
		var model := (load(PRIMITIVES[key]) as PackedScene).instantiate() as Node3D
		system.add_child(model)
		await get_tree().process_frame
		var s := Stylus.dock(system, model)
		_ok(s != null, "prim/%s docks its stylus" % key)
		if s != null:
			var tip := model.to_local(s.poke_tool_tip())
			var bay := model.get_node("StylusBay") as Node3D
			# A DSi's silo runs in from its right side, the others' from the back.
			if model is RetroSystemModelDSi:
				_ok(tip.x < bay.position.x - 0.06, "prim/%s: the tip is at the silo's far end" % key, str(tip))
			else:
				_ok(tip.z > 0.02, "prim/%s: the tip is at the front" % key, str(tip))
			_ok(s.global_position.distance_to(bay.global_position) < 0.05, "prim/%s: it lies by its bay" % key)
			# The reach ball is round its head at the bay, not mid-stylus over the face buttons / d-pad.
			var seat := model.to_local(s.captive_well.global_position)
			_ok(seat.distance_to(bay.position) < 0.01, "prim/%s: a hand takes it at its head, by the bay" % key,
					"%s vs bay %s" % [str(seat), str(bay.position)])
			Stylus.undock(s)
		system.queue_free()
		await get_tree().process_frame


## The way the tip points in the grip pose's frame (+X to the right in either hand, -Y forward, +Z the handle's bottom).
func _tip_way(left: bool, tilt: float, turn: float) -> Vector3:
	return -Stylus.down_handle(Transform3D.IDENTITY, left, tilt, turn).basis.z


func _turn_hold() -> void:
	var rest := _tip_way(false, 0.0, 0.0)
	_ok(_tip_way(false, 30.0, 0.0).y < rest.y - 0.2, "turn/tilted, the tip goes forward", str(_tip_way(false, 30.0, 0.0)))
	_ok(_tip_way(false, 0.0, 30.0).x > 0.4 and _tip_way(true, 0.0, 30.0).x < -0.4,
			"turn/turned, it goes right, and the other way in the left hand")
	_ok(Stylus.down_handle(Transform3D.IDENTITY, false, 80.0, -40.0).origin.is_equal_approx(Stylus.down_handle(Transform3D.IDENTITY).origin),
			"turn/about the middle of the hold")
	for left: bool in [false, true]:
		var by := HeldToolTurn.step(Vector2(1.0, 0.0), 1.0, left)
		_ok(_tip_way(left, by.y, by.x).x > 0.3, "turn/stick right moves the tip right, %s hand" % ("left" if left else "right"))
		_ok(_tip_way(left, HeldToolTurn.step(Vector2(0.0, 1.0), 1.0, left).y, 0.0).y < rest.y, "turn/stick up moves it forward")
	_eq(HeldToolTurn.step(Vector2(0.2, 0.0), 1.0, false), Vector2.ZERO, "turn/a resting stick turns nothing")
	_ok(is_equal_approx(HeldToolTurn.step(Vector2(0.0, 1.0), 1.0, false).y, HeldToolTurn.SPEED)
			and HeldToolTurn.step(Vector2(0.0, 0.5), 1.0, false).y < HeldToolTurn.SPEED * 0.5,
			"turn/slowly: SPEED at full stick, less than half of it at half")


## A tracked hand with a grip pose, a real pickup, and a real stylus in it.
func _turn_in_hand() -> void:
	var prefs_file: Variant = _snapshot_file(AppPrefs.PREFS_PATH)
	var was := [AppPrefs.stylus_tilt, AppPrefs.stylus_turn]
	AppPrefs.set_stylus_hold(0.0, 0.0)
	var loco := LocomotionManager.new()
	loco.name = SceneServices.LOCOMOTION_NAME
	add_child(loco)
	var origin := XROrigin3D.new()
	add_child(origin)
	var tracker := XRControllerTracker.new()
	tracker.name = &"right_hand"
	XRServer.add_tracker(tracker)
	var ctrl := XRController3D.new()
	ctrl.tracker = &"right_hand"
	ctrl.pose = &"default"
	origin.add_child(ctrl)
	var pickup := PICKUP_SCENE.instantiate() as XRToolsFunctionPickup
	ctrl.add_child(pickup)
	var grip := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(40.0)), Vector3(0.0, -0.03, 0.05))
	for pose: Array in [[&"default", Transform3D.IDENTITY], [&"grip", grip]]:
		tracker.set_pose(pose[0], pose[1], Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)
	var s := Stylus.new()
	s.tip_local = Vector3(0.0, 0.0, 0.085)
	s.freeze = true
	add_child(s)
	await get_tree().physics_frame
	pickup._pick_up_object(s)
	for i in 4:
		await get_tree().physics_frame
	await get_tree().process_frame
	var way := func() -> Vector3: return (grip.basis.inverse() * ctrl.global_basis.inverse() * (s.poke_tool_tip() - s.global_position)).normalized()
	_ok(s.is_picked_up() and (way.call() as Vector3).distance_to(_tip_way(false, 0.0, 0.0)) < 0.01, "turn/taken down the handle", str(way.call()))
	_ok(loco.is_blocked(LocomotionManager.CHANNEL_RIGHT) and not loco.is_blocked(LocomotionManager.CHANNEL_LEFT),
			"turn/its hand's stick no longer walks or turns the player, the other's does")
	_ok(not pickup._handoff_eligible(s), "turn/nor does trigger and stick push it out to the laser")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(AppPrefs.PREFS_PATH))
	tracker.set_input(&"primary", Vector2(0.6, 0.8))
	var waited := 0
	while AppPrefs.stylus_tilt < 8.0 and waited < 600:
		waited += 1
		await get_tree().process_frame
	_ok(AppPrefs.stylus_tilt >= 8.0 and AppPrefs.stylus_turn > 4.0, "turn/the stick turns it", "tilt %.1f turn %.1f" % [AppPrefs.stylus_tilt, AppPrefs.stylus_turn])
	_ok(not FileAccess.file_exists(AppPrefs.PREFS_PATH), "turn/not saved at every step")
	tracker.set_input(&"primary", Vector2.ZERO)
	for i in 4:
		await get_tree().physics_frame
	await get_tree().process_frame
	var kept := _tip_way(false, AppPrefs.stylus_tilt, AppPrefs.stylus_turn)
	_ok((way.call() as Vector3).distance_to(kept) < 0.01, "turn/and it moves in the hand with it", "%s, hold %s" % [str(way.call()), str(kept)])
	_ok(FileAccess.file_exists(AppPrefs.PREFS_PATH), "turn/saved once the stick is let go")
	await _drawn_hand(ctrl, tracker, s)
	await _turn_options()
	kept = _tip_way(false, AppPrefs.stylus_tilt, AppPrefs.stylus_turn)
	for i in 4:
		await get_tree().physics_frame
	_ok((way.call() as Vector3).distance_to(kept) < 0.01, "turn/set in OPTIONS it moves in the hand too", "%s, hold %s" % [str(way.call()), str(kept)])
	pickup.drop_object()
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(not loco.is_blocked(LocomotionManager.CHANNEL_RIGHT), "turn/let go, the stick is the player's again")
	pickup._pick_up_object(s)
	for i in 4:
		await get_tree().physics_frame
	_ok((way.call() as Vector3).distance_to(kept) < 0.01, "turn/taken again, it lies as it was left", "%s, hold %s" % [str(way.call()), str(kept)])
	pickup.drop_object()
	XRServer.remove_tracker(tracker)
	origin.queue_free()
	s.queue_free()
	loco.queue_free()
	await get_tree().process_frame
	AppPrefs.set_stylus_hold(was[0], was[1])
	_restore_file(AppPrefs.PREFS_PATH, prefs_file)


func _hand_seat() -> void:
	var tip := Vector3(0.0, 0.0, 0.095)
	for left: bool in [false, true]:
		var hand := HeldToolHand.make_hand(left)
		var line := HeldToolHand.pencil_line(hand, left)
		var side := "left" if left else "right"
		var natural := Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
		for hold: Array in [[0.0, 0.0], [75.0, -60.0], [165.0, 90.0], [-75.0, 30.0]]:
			var xf := HeldToolHand.seat(tip, 0.095, line, left, hold[0], hold[1])
			_ok((xf * (line["pinch"] as Vector3)).distance_to(Vector3(0.0, 0.0, 0.095 - HeldToolHand.PINCH)) < 0.0001
					and (xf.basis * (line["back"] as Vector3)).distance_to(Vector3.FORWARD) < 0.0001 and absf(xf.basis.determinant() - 1.0) < 0.001,
					"hand/%s at %s: the stylus runs between its fingertips and over the thumb's web" % [side, hold], str(xf))
			# How far it is turned from the real hand, and with it rolled a little either way about the shaft.
			var real := Stylus.hold_in_body(tip, Transform3D.IDENTITY, 0.065).basis * Stylus.down_handle(Transform3D.IDENTITY, left, hold[0], hold[1]).basis.inverse() * natural
			var off := func(by: float) -> float:
				var turned: float = (real.inverse() * Basis(Vector3.FORWARD, by) * xf.basis).get_rotation_quaternion().get_angle()
				return minf(turned, TAU - turned)
			_ok(off.call(0.0) <= off.call(0.1) and off.call(0.0) <= off.call(-0.1),
					"hand/%s at %s: rolled the nearest it can be to the real hand" % [side, hold], "%.1f deg" % rad_to_deg(off.call(0.0)))
		hand.free()


func _drawn_hand(ctrl: XRController3D, tracker: XRControllerTracker, s: Stylus) -> void:
	var mode := AppPrefs.xr_display_mode
	var hide := AppPrefs.stylus_hide_hand
	AppPrefs.xr_display_mode = AppPrefs.XRDisplayMode.HANDS
	AppPrefs.stylus_hide_hand = false
	HeldToolHand._senses.clear()
	await get_tree().process_frame
	await get_tree().process_frame
	var drawn := s.get_node_or_null("PencilHandRight") as Node3D
	_ok(drawn != null and drawn.visible and s.get_node_or_null("PencilHandLeft") == null, "hand/the hand that holds it is drawn on it, the other not")
	var tip_is := func(of: Vector3) -> bool:
		PokeTip._cache_frame = -1
		return PokeTip.tip_of(ctrl).distance_to(of) < 0.0005
	await get_tree().create_timer(HeldToolHand.LIFT_AFTER + 0.4).timeout
	_ok(tip_is.call(s.poke_tool_tip()), "finger/a trigger that has told no finger yet lifts none")
	tracker.set_input(&"trigger_touch", true)
	await get_tree().process_frame
	await get_tree().process_frame
	var plant := s.get_node("HeldToolPlant") as HeldToolPlant
	plant.set_physics_process(false)
	plant._planted = true
	tracker.set_input(&"trigger_touch", false)
	await get_tree().create_timer(HeldToolHand.LIFT_AFTER + 0.4).timeout
	_ok(tip_is.call(s.poke_tool_tip()), "finger/nor does it lift while the stylus is pressed on something")
	plant._planted = false
	plant.set_physics_process(true)
	await get_tree().create_timer(0.4).timeout
	var finger: Variant = HeldToolHand.finger_of(s)
	_ok(finger is Vector3 and tip_is.call(finger) and (finger as Vector3).distance_to(s.poke_tool_tip()) > 0.03,
			"finger/off the trigger it lifts, and the hand pokes from its tip", str(finger))
	tracker.set_input(&"trigger_proximity", true)
	await get_tree().create_timer(0.3).timeout
	_ok(tip_is.call(s.poke_tool_tip()), "finger/back by the trigger, the stylus pokes again")
	tracker.set_input(&"trigger_proximity", false)
	await get_tree().create_timer(HeldToolHand.LIFT_AFTER + 0.4).timeout
	AppPrefs.stylus_hide_hand = true
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(not drawn.visible and HeldToolHand.finger_of(s) == null and tip_is.call(s.poke_tool_tip()),
			"hand/hidden by the option, and the stylus pokes: no finger nobody can see")
	AppPrefs.stylus_hide_hand = hide
	AppPrefs.xr_display_mode = mode


func _turn_options() -> void:
	var view := SpawnMenuOptionsView.new()
	var page := VBoxContainer.new()
	add_child(page)
	view._stylus_rows(page)
	var sliders := page.find_children("*", "HSlider", true, false)
	_ok(sliders.size() == 2 and absf((sliders[0] as HSlider).value - AppPrefs.stylus_tilt) <= 0.5
			and absf((sliders[1] as HSlider).value - AppPrefs.stylus_turn) <= 0.5, "turn/OPTIONS shows the hold")
	# Laid out as the menu does it: every row moved into its group, out of the tree and back.
	for row: Node in page.get_children():
		page.remove_child(row)
		page.add_child(row)
	var figures := func() -> Array:
		var out: Array = []
		for s: Node in sliders:
			out.append((s.get_parent().get_child(s.get_index() + 1) as Label).text if s.get_index() + 1 < s.get_parent().get_child_count()
				else (s.get_parent().get_parent().get_child(s.get_parent().get_index() - 1).get_child(1) as Label).text)
		return out
	AppPrefs.set_stylus_hold(40.0, -20.0)
	_eq([(sliders[0] as HSlider).value, (sliders[1] as HSlider).value, figures.call()], [40.0, -20.0, ["40°", "-20°"]],
		"turn/and follows the stick, its figures too, after the page is laid out")
	(sliders[0] as HSlider).value = 55.0
	_eq([AppPrefs.stylus_tilt, AppPrefs.stylus_turn, figures.call()], [55.0, -20.0, ["55°", "-20°"]], "turn/and sets it, its figure with it")
	var reset := page.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return (b as Button).text == "Reset")
	_ok(reset.size() == 1, "turn/it has a Reset")
	(reset[0] as Button).pressed.emit()
	_eq([AppPrefs.stylus_tilt, AppPrefs.stylus_turn, (sliders[0] as HSlider).value], [75.0, -60.0, 75.0], "turn/which puts the first hold back")
	_eq(page.get_children().filter(func(row: Node) -> bool: return (row as Control).tooltip_text.is_empty()), [],
			"turn/every row explains itself in the bar under the page")
	page.free()
	AppPrefs.set_stylus_hold(50.0, -20.0)   # with the page gone: nothing left listening
	_ok(AppPrefs.stylus_hold_changed.get_connections().is_empty(), "turn/a closed page lets go")
	view.free()


## Pushed past a surface, the drawn tool is put back with its tip on it, turned about the tip so its shaft still runs
## through the hand (HeldToolPlant.planted_pose).
func _plant() -> void:
	# A pen 14 cm long whose tip is 12 cm down its -Z, held tilted, pushed 3 cm through a pad at y = 0.
	var tool_xf := Transform3D(Basis(Vector3(1, 0.2, 0).normalized(), deg_to_rad(35.0)), Vector3(0.02, 0.09, 0.01))
	var tip_local := Vector3(0.0, 0.0, -0.12)
	var tip := tool_xf * tip_local
	var hand := tool_xf * Vector3(0.0, 0.0, 0.02)
	var contact := Vector3(tip.x, 0.0, tip.z) + Vector3(0.004, 0.0, -0.002)
	var xf := HeldToolPlant.planted_pose(tool_xf, tip_local, hand, contact)
	_ok((xf * tip_local).distance_to(contact) < 1e-5, "plant/the tip lands on the contact", str(xf * tip_local))
	var shaft := (xf * Vector3(0.0, 0.0, 0.02) - xf * tip_local).normalized()
	_ok(shaft.dot((hand - contact).normalized()) > 0.9999, "plant/its shaft runs from the contact through the hand", str(shaft))
	_ok(is_equal_approx(xf.basis.determinant(), 1.0), "plant/a rotation, no stretch or mirror")
	# The least turn: the axis the shaft turns about is the only one left where it was, so the pen keeps its roll.
	var was := (hand - tip).normalized()
	var now := (hand - contact).normalized()
	var axis := was.cross(now).normalized()
	_ok(((xf.basis * tool_xf.basis.inverse()) * axis).distance_to(axis) < 1e-5, "plant/turned the least way, keeping its roll")
	var same := HeldToolPlant.planted_pose(tool_xf, tip_local, hand, tip)
	_ok(same.is_equal_approx(tool_xf), "plant/with the tip already on the contact, nothing moves")


## Pushed on past a surface, the pen's cord stays tied to the pen as it is drawn, and does not go down with the hand.
func _plant_cord() -> void:
	var at := Vector3(6.0, 0.0, 0.0)
	var pad := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 0.4, 1.0)
	shape.shape = box
	pad.add_child(shape)
	pad.position = at + Vector3.DOWN * 0.2
	add_child(pad)
	var origin := XROrigin3D.new()
	add_child(origin)
	var tracker := XRControllerTracker.new()
	tracker.name = &"right_hand"
	XRServer.add_tracker(tracker)
	var ctrl := XRController3D.new()
	ctrl.tracker = &"right_hand"
	ctrl.pose = &"default"
	origin.add_child(ctrl)
	var pickup := PICKUP_SCENE.instantiate() as XRToolsFunctionPickup
	ctrl.add_child(pickup)
	var entry := Node3D.new()
	entry.position = at + Vector3(0.2, 0.02, 0.0)
	add_child(entry)
	var pen := (load("res://Scenes/Objects/peripherals/pico_pen.tscn") as PackedScene).instantiate() as PicoPen
	pen.captive = true
	pen.cord_length = 0.75
	pen.cord_anchor = entry
	pen.position = at + Vector3.UP * 0.3
	add_child(pen)
	# The hand's -Z, and so the pen, points 60 degrees down (no grip pose is told).
	var lay := Basis(Vector3.RIGHT, deg_to_rad(-60.0))
	var hand_at := func(height: float) -> void:
		tracker.set_pose(&"default", Transform3D(lay, at + Vector3.UP * height), Vector3.ZERO, Vector3.ZERO,
				XRPose.XR_TRACKING_CONFIDENCE_HIGH)
	hand_at.call(0.3)
	for i in 5:
		await get_tree().physics_frame
	pickup._pick_up_object(pen)
	for i in 5:
		await get_tree().physics_frame
	var plant := pen.get_node("HeldToolPlant") as HeldToolPlant
	var body := pen.get_node("Body") as Node3D
	var tie := pen.get_node("CableAttachPoint") as Node3D
	var rest := body.transform.affine_inverse() * tie.position
	var height := 0.3 - (pen.poke_tool_tip().y - at.y)
	var sunk := 0.0
	var gap := 0.0
	# On down through the pad at 0.4 m a second or so, the cord looked at after every tick.
	for i in 14:
		hand_at.call(height - i * 0.004)
		await get_tree().physics_frame
		if i > 3 and pen.cord() != null and plant.is_planted():
			sunk = at.y - pen.poke_tool_tip().y
			gap = maxf(gap, (pen.cord().get_points()[0] as Vector3).distance_to(body.global_transform * rest))
	_ok(sunk > 0.03 and pen.cord() != null, "plant/a pen on a cord is pushed through a pad", "%.0f mm" % (sunk * 1000.0))
	_ok(sunk > 0.03 and gap < 0.001, "plant/its cord stays on the drawn pen's tail", "%.1f mm off it" % (gap * 1000.0))
	hand_at.call(0.3)
	for i in 4:
		await get_tree().physics_frame
	_ok(not plant.is_planted() and tie.position.is_equal_approx(body.transform * rest), "plant/and is back at rest once lifted", str(tie.position))
	pickup.drop_object()
	XRServer.remove_tracker(tracker)
	for n: Node in [pen, origin, pad, entry]:
		n.queue_free()
	await get_tree().process_frame
