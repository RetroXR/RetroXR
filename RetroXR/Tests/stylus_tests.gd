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
## prim/   the DS and 3DS primitives dock their stylus, its tip at the front, the bay at the back.
##
## Exits 0 when everything passes, 1 otherwise. Writes nothing.
extends "res://Tests/test_suite.gd"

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
	_ok(PokeTip.tip_of(ctrl).is_equal_approx(Vector3(1.0, 1.0, 0.94)), "tool/empty hand pokes from its finger",
			str(PokeTip.tip_of(ctrl)))
	var other := Node3D.new()
	add_child(other)
	ctrl.get_node("FunctionPickup").set("picked_up_object", other)
	await get_tree().process_frame
	_ok(not PokeTip.is_poking(ctrl), "tool/a hand holding a box does not poke")
	_ok(PokeTip.held_tool(ctrl) == null, "tool/a box is no tool")
	var pen := ToolStub.new()
	add_child(pen)
	pen.position = Vector3(0.0, 2.0, 0.0)
	ctrl.get_node("FunctionPickup").set("picked_up_object", pen)
	await get_tree().process_frame
	_ok(PokeTip.held_tool(ctrl) == pen, "tool/the stylus is the held tool")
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
			_ok(tip.z > 0.02, "prim/%s: the tip is at the front" % key, str(tip))
			var bay := model.get_node("StylusBay") as Node3D
			_ok(s.global_position.distance_to(bay.global_position) < 0.05, "prim/%s: it lies by its bay" % key)
			# The reach ball is round its head at the bay, not mid-stylus over the face buttons / d-pad.
			var seat := model.to_local(s.captive_well.global_position)
			_ok(seat.distance_to(bay.position) < 0.01, "prim/%s: a hand takes it at its head, by the bay" % key,
					"%s vs bay %s" % [str(seat), str(bay.position)])
			Stylus.undock(s)
		system.queue_free()
		await get_tree().process_frame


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

