## Cartridge-bay self-tests — how media is offered, how it goes in, and when the
## machine is actually wired to it. Headless, no core, no ROM, no headset.
##
##     "$godot" --headless --path RetroXR res://Tests/bay_tests.tscn
##     "$godot" --headless --path RetroXR res://Tests/bay_tests.tscn -- --only=tray
##
## Exits 0 when everything passes, 1 otherwise, so it can gate a commit.
##
## These need a REAL system in the tree — a hardware model, its GLB and its snap
## zones — which is exactly what system_tests.gd cannot have (it builds RetroSystem
## with .new() and never adds it). Hence a suite of their own.
##
## Groups:
##   perch/   what a held cart or plug is SHOWN as, and where a released one lands
##   tray/    the NES ZIF cradle: up, pushed home, lifted, and who is connected
##   plug/    a controller plug offered off its socket and slid in
##   restore/ a save comes back latched, without the slide
##   lid/     a room saved with a disc lid UP comes back with the machine agreeing
##   seat/    the heading a disc keeps from the hand that put it in the well
##   boot/    what a disc drive boots at power-on: the disc under a shut lid, else
##            nothing
##   umd/     a UMD put into a PSP whose XMB is running, and taken out
##   other/   a deck with no push tray is untouched by any of it
##   pak/     the expansion port on an N64 controller, and what each pak asks the
##            running core to fit to that port
##   floppy/  the PC tower's two floppy drives: a 5.25 in machine's disk and where
##            it seats, and a 3.5 in machine left as it was
extends "res://Tests/test_suite.gd"

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const PAD_SCENE := preload("res://Scenes/Objects/controllers/retro_controller.tscn")
const N64_PAD_SCENE := preload("res://Scenes/Objects/controllers/n64/n64_controller.tscn")
const RUMBLE_PAK_SCENE := preload("res://Scenes/Objects/controllers/n64/rumble_pak.tscn")
const CONTROLLER_PAK_SCENE := preload("res://Scenes/Objects/controllers/n64/controller_pak.tscn")
const TRANSFER_PAK_SCENE := preload("res://Scenes/Objects/controllers/n64/transfer_pak.tscn")
const EXPANSION_SCENE := preload("res://Scenes/Objects/expansion.tscn")
const WIIMOTE_SCENE := preload("res://Scenes/Objects/controllers/wii/wiimote.tscn")
const MOTION_PLUS_SCENE := preload("res://Scenes/Objects/controllers/wii/motion_plus.tscn")
const VMU_SCENE := preload("res://Scenes/Objects/controllers/dreamcast/vmu_card.tscn")

var _only := ""
var _spawned: Array[Node] = []


func _ready() -> void:
	suite_tag = "bay"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
	get_tree().create_timer(180.0).timeout.connect(func() -> void:
		print("[bay] TIMED OUT")
		get_tree().quit(1))
	await _run()
	_finish()


func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _want(group: String) -> bool:
	return _only.is_empty() or _only == group


## Angle between two nodes' orientations, in degrees. The cradle and the deck are
## authored in the same frame under pure-translation parents, so at rest this is
## zero — which makes the deck a free reference for how far the tray has swung,
## with no authored basis to write down.
func _basis_angle(a: Node3D, b: Node3D) -> float:
	return rad_to_deg(a.global_transform.basis.get_rotation_quaternion().angle_to(
		b.global_transform.basis.get_rotation_quaternion()))


func _box_aabb_in(frame: Node3D, shape: CollisionShape3D) -> AABB:
	var size: Vector3 = (shape.shape as BoxShape3D).size
	return (frame.global_transform.affine_inverse() * shape.global_transform) \
		* AABB(-size * 0.5, size)


## Wait for the tray to stop moving. The travel is a spring one way and a tween the
## other, and both scale with TRAY_UP_DEG — a fixed frame count reads mid-swing the
## moment the angle is retuned, which is a failure that says nothing about the bay.
func _settle_tray(sys: Node3D) -> void:
	var last := INF
	var still := 0
	for i in 150:
		await get_tree().physics_frame
		var deg: float = rad_to_deg(sys.get_model()._tray_pivot.rotation.x)
		still = (still + 1) if is_equal_approx(deg, last) else 0
		last = deg
		if still >= 4 and i >= 10:
			return


## A console in the tree, modelled and cabled up the way the room spawns one.
func _console(model_id: String, systemid: String) -> Node3D:
	var sys := SYSTEM_SCENE.instantiate() as Node3D
	sys.model_id = model_id
	sys.systemid = systemid
	sys.position = Vector3(_spawned.size() * 2.0, 1, 0)
	sys.freeze = true
	add_child(sys)
	sys.add_to_group("spawned")
	_spawned.append(sys)
	await _wait(90)          # the shell's GLB has to land before the bay is placed
	return sys


func _cart(systemid: String) -> Node3D:
	var cart := CART_SCENE.instantiate() as Node3D
	cart.systemid = systemid
	cart.position = Vector3(0, 3, 0)
	cart.freeze = true
	add_child(cart)
	_spawned.append(cart)
	await _wait(10)
	return cart


func _clear() -> void:
	for n in _spawned:
		if is_instance_valid(n):
			n.queue_free()
	_spawned.clear()
	await _wait(10)


# --- perch ----------------------------------------------------------------------

func _group_perch() -> void:
	var sys := await _console("nes", "nes")
	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	var cart := await _cart("nes")

	_ok(slot.preview_offset.length() > 0.02,
		"perch/the bay stands a held cart proud of the mouth")

	# The offer runs along the TRAY's axis, which is tilted up while the tray is
	# up — not along the console's level front.
	var seat := slot.snap_pose_for(cart)
	var ghost := slot.preview_pose_for(cart)
	var axis: Vector3 = sys.get_model().get_cartridge_insert_direction()
	var offer := ghost.origin - seat.origin
	var along := offer.dot(axis)
	_ok(along > 0.02, "perch/the offer is out of the machine, not into it")
	_ok((offer - axis * along).length() < 0.002, "perch/and square to the mouth")
	var level: Vector3 = sys.global_transform.basis.z.normalized()
	_ok(axis.dot(level) < 0.9995,
		"perch/the mouth is tilted up, so the offer is too")

	# The point of measuring the offer rather than writing one down: the ghost has to
	# reach the shell's front face, and this bay seats a cart well inside it, so a
	# stand-off quoted from the seat would leave the ghost buried in the machine.
	var deck := sys.find_child("NesDeck", true, false) as MeshInstance3D
	var to_model := sys.global_transform.affine_inverse()
	var front_z: float = ((to_model * deck.global_transform) * deck.get_aabb()).end.z
	var half: float = MediaDimensions.cart_size("nes").y * 0.5
	var face_z: float = (to_model * (ghost.origin + axis * half)).z
	_ok(face_z >= front_z - 0.001,
		"perch/the ghost's cart reaches the front face")

	slot.pick_up_object(cart)
	_ok(cart.freeze,
		"perch/the insertion keeps the snapped cart out of rigid-body physics")
	await _wait(40)
	_ok(cart.global_position.distance_to(slot.snap_pose_for(cart).origin) < 0.003,
		"perch/a released cart ends at the seat, not the perch")

	# Taking hold of it again pulls it back out to the mouth — as a SLIDE. The
	# stand-off is 30-odd mm, which flicked in one frame is a teleport.
	var hand := Node3D.new()
	hand.set_script(load("res://Scripts/Desktop/desktop_hand_pivot.gd"))
	add_child(hand)
	_spawned.append(hand)
	hand.global_transform = cart.global_transform
	await _wait(2)
	var seat_o := slot.snap_pose_for(cart).origin
	var stand: float = slot.preview_offset.length()
	# The socket has to let go first — a pickable it still holds refuses every
	# grab, which is why the grab paths drop before they take.
	slot.drop_object()
	cart.pick_up(hand)
	await _wait(1)
	var first: float = cart.global_position.distance_to(seat_o)
	_ok(first < stand * 0.5, "perch/taking hold of it eases it out, not flicks it")
	await _wait(30)
	_ok(cart.global_position.distance_to(seat_o) > stand * 0.9,
		"perch/and it does reach the mouth")
	await _clear()


# --- tray -----------------------------------------------------------------------

func _group_tray() -> void:
	var sys := await _console("nes", "nes")
	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	var cart := await _cart("nes")
	var model := sys.get_model() as RetroSystemModelNES
	var flap := model._flap_hinge as VRHinge
	var flap_shape := flap.find_child("LidActivationBox", false, false) as CollisionShape3D
	var lid := model._lid_mesh as MeshInstance3D
	var lid_box: AABB = (model.global_transform.affine_inverse() * lid.global_transform) \
		* lid.get_aabb()
	var flap_box := _box_aabb_in(model, flap_shape)
	_ok(flap.box_engages and flap_shape.shape is BoxShape3D,
		"tray/the flap uses its box for VR activation")
	_ok(absf(flap_box.position.z - lid_box.position.z) < 0.0001,
		"tray/the flap box stops at the lid's inward face")
	_ok(flap_box.end.y > lid_box.end.y + 0.015,
		"tray/the flap box reaches above the lid")
	_ok(flap_box.end.z > lid_box.end.z + 0.020,
		"tray/the flap box reaches out in front")
	var flap_half: Vector3 = (flap_shape.shape as BoxShape3D).size * 0.5
	var behind_flap: Vector3 = flap_shape.global_transform \
		* Vector3(0, 0, -flap_half.z - 0.005)
	_ok(not flap._tip_in_activation_region(behind_flap),
		"tray/a hand behind the flap box cannot activate it")
	var lid_poke_top := flap.find_child("LidPokeTop", false, false) as CollisionShape3D
	var lid_poke_front := flap.find_child("LidPokeFront", false, false) as CollisionShape3D
	var top_half: Vector3 = (lid_poke_top.shape as BoxShape3D).size * 0.5
	var front_half: Vector3 = (lid_poke_front.shape as BoxShape3D).size * 0.5
	_ok(lid_poke_top != flap_shape and lid_poke_front != flap_shape
		and flap._poke_shapes().size() == 2,
		"tray/the lid pokes use two surfaces separate from its trigger box")
	_ok(top_half.y < 0.002 and front_half.z < 0.004,
		"tray/the lid poke boxes are thin planes, not another volume")
	var lid_bottom: Vector3 = lid_poke_front.global_transform \
		* Vector3(0, -front_half.y, 0)
	var lid_top: Vector3 = lid_poke_top.global_transform \
		* Vector3(0, top_half.y, 0)
	var lid_front: Vector3 = lid_poke_front.global_transform \
		* Vector3(0, 0, front_half.z)
	var lid_front_bottom_seam: Vector3 = lid_poke_front.global_transform \
		* Vector3(0, -front_half.y, front_half.z)
	var top_front_corner: Vector3 = lid_poke_top.global_transform \
		* Vector3(0, top_half.y, top_half.z)
	var front_top_corner: Vector3 = lid_poke_front.global_transform \
		* Vector3(0, front_half.y, front_half.z)
	var lid_top_front_seam := top_front_corner.lerp(front_top_corner, 0.5)
	_ok(flap._face_at_tip(lid_bottom, 0.001) == VRHinge.FACE_Y_NEG
		and flap._face_at_tip(lid_front, 0.001) == VRHinge.FACE_Z_POS,
		"tray/the front plane's thin bottom and broad outward faces accept pokes")
	_ok((flap._shape_faces(lid_poke_front, &"poke_open_faces", 0)
			& VRHinge.FACE_Y_NEG) != 0
		and (flap._shape_faces(lid_poke_front, &"poke_torque_faces", 0)
			& VRHinge.FACE_Z_POS) != 0,
		"tray/the front bottom opens while its outward face follows torque")
	var front_approach: Vector3 = -flap._face_world_normal(
		VRHinge.FACE_Z_POS, lid_poke_front) * 0.005
	var top_approach: Vector3 = -flap._face_world_normal(
		VRHinge.FACE_Y_POS, lid_poke_top) * 0.005
	_ok(flap._face_at_tip(lid_front_bottom_seam, 0.001, -1, front_approach)
		== VRHinge.FACE_Z_POS,
		"tray/frontward intent wins the front/bottom seam")
	_ok(flap._face_at_tip(lid_top_front_seam, 0.002, -1, front_approach)
		== VRHinge.FACE_Z_POS,
		"tray/frontward approach selects +Z at the front/top seam")
	_ok(flap._face_at_tip(lid_top_front_seam, 0.002, -1, top_approach)
		== VRHinge.FACE_Y_POS,
		"tray/downward approach selects +Y at the front/top seam")
	_ok(flap._face_at_tip(lid_top, 0.001) == VRHinge.FACE_Y_POS,
		"tray/the lid's top face pokes it closed")
	var face_follow_ctrl := XRController3D.new()
	add_child(face_follow_ctrl)
	flap._poke_ctrl = face_follow_ctrl
	flap._poke_shape = lid_poke_front
	flap._poke_face = VRHinge.FACE_Z_POS
	flap._poke_mode = VRHinge.POKE_TORQUE
	flap._begin_track(lid_top_front_seam)
	flap._update_active_poke_face(lid_top, top_approach)
	_ok(flap._poke_shape == lid_poke_top
		and flap._poke_face == VRHinge.FACE_Y_POS
		and flap._poke_mode == VRHinge.POKE_CLOSE,
		"tray/an active lid poke follows onto the top face and changes to close")
	flap._update_active_poke_face(lid_front, front_approach)
	_ok(flap._poke_shape == lid_poke_front
		and flap._poke_face == VRHinge.FACE_Z_POS
		and flap._poke_mode == VRHinge.POKE_TORQUE,
		"tray/an active lid poke follows back onto the front face and changes to torque")
	flap._poke_ctrl = null
	flap._poke_shape = null
	flap._poke_face = 0
	flap._poke_mode = 0
	face_follow_ctrl.queue_free()
	var top_underside: Vector3 = lid_poke_top.global_transform \
		* Vector3(0, -top_half.y, 0)
	_ok(flap._face_at_tip(top_underside, 0.001) == VRHinge.FACE_Y_NEG
		and (flap._shape_faces(lid_poke_top, &"poke_open_faces", 0)
			& VRHinge.FACE_Y_NEG) != 0,
		"tray/the top plane's underside is explicitly open-only")
	flap._begin_track(lid_bottom)
	flap._on_poke_motion(lid_bottom + Vector3.UP * 0.03, VRHinge.POKE_OPEN)
	_ok(model.get_lid_angle_deg() > 40.0,
		"tray/an upward bottom-face poke lifts the lid")
	model.set_lid_angle_deg(0.0)
	var top_underside_lever: Vector3 = lid_poke_top.global_transform \
		* Vector3(0, -top_half.y, top_half.z - 0.002)
	flap._begin_track(top_underside_lever)
	flap._on_poke_motion(top_underside_lever + Vector3.UP * 0.03, VRHinge.POKE_OPEN)
	_ok(model.get_lid_angle_deg() > 40.0,
		"tray/an upward poke under the top plane lifts the lid")
	model.set_lid_angle_deg(0.0)
	lid_front = lid_poke_front.global_transform * Vector3(0, 0, front_half.z)
	flap._begin_track(lid_front)
	flap._on_poke_motion(lid_front + Vector3.UP * 0.03, VRHinge.POKE_TORQUE)
	_ok(model.get_lid_angle_deg() > 20.0,
		"tray/upward torque on the front face lifts the lid")
	_ok(flap.poke_release_momentum,
		"tray/the NES lid carries angular poke motion through release")
	var momentum_axis: Vector3 = model._flap_pivot.global_transform.basis.x.normalized()
	var momentum_origin: Vector3 = model._flap_pivot.global_position
	var momentum_next: Vector3 = momentum_origin + Basis(momentum_axis,
		deg_to_rad(4.0)) * (lid_front - momentum_origin)
	flap._poke_release_velocity_deg = 0.0
	flap._sample_poke_release_velocity(momentum_next, lid_front, 0.02)
	_ok(flap._poke_release_velocity_deg > flap.poke_momentum_min_deg_per_sec,
		"tray/a tangential pull-off gives the lid angular release momentum")
	model.set_lid_angle_deg(45.0)
	var momentum_before := rad_to_deg(model._flap_pivot.rotation.x)
	flap._release_angular_velocity_deg = flap._poke_release_velocity_deg
	flap._step_release_momentum(0.02)
	var momentum_after := rad_to_deg(model._flap_pivot.rotation.x)
	_ok((momentum_after - momentum_before) * flap._poke_release_velocity_deg > 0.0,
		"tray/the released lid coasts in the fingertip's angular direction")
	model.set_lid_angle_deg(105.0)
	lid_front = lid_poke_front.global_transform * Vector3(0, 0, front_half.z)
	var hinge_axis: Vector3 = model._flap_pivot.global_transform.basis.x.normalized()
	var hinge_origin: Vector3 = model._flap_pivot.global_position
	var close_arc: Vector3 = hinge_origin + Basis(hinge_axis, deg_to_rad(20.0)) \
		* (lid_front - hinge_origin)
	flap._begin_track(lid_front)
	flap._on_poke_motion(close_arc, VRHinge.POKE_TORQUE)
	_ok(model.get_lid_angle_deg() < 100.0,
		"tray/closing torque on the front face lowers the lid")
	model.set_lid_angle_deg(105.0)
	lid_top = lid_poke_top.global_transform * Vector3(0, top_half.y, 0)
	var top_inward: Vector3 = -flap._face_world_normal(VRHinge.FACE_Y_POS, lid_poke_top)
	flap._begin_track(lid_top)
	flap._on_poke_motion(lid_top + top_inward * 0.03, VRHinge.POKE_CLOSE)
	_ok(model.get_lid_angle_deg() < 90.0,
		"tray/an inward top-face poke lowers the lid")
	model.set_lid_angle_deg(0.0)

	var tray_hinge := model._tray_hinge as VRHinge
	var tray_shape := tray_hinge.find_child("CradleActivationBox", false, false) as CollisionShape3D
	var cradle_geom := model._cradle_mesh() as MeshInstance3D
	_ok(tray_hinge.box_engages and tray_shape.shape is BoxShape3D,
		"tray/the cradle uses its box for VR activation")
	var tray_size: Vector3 = (tray_shape.shape as BoxShape3D).size
	var want_size := Vector3(0.114543, 0.021835938, 0.037454814)
	_ok(tray_size.distance_to(want_size) < 0.000001,
		"tray/the authored cradle box size reaches runtime")
	var tray_in_cradle: Transform3D = cradle_geom.global_transform.affine_inverse() \
		* tray_shape.global_transform
	var want_origin := Vector3(-0.000053, 0.0150039685, 0.099778757)
	_ok(tray_in_cradle.origin.distance_to(want_origin) < 0.000001,
		"tray/the authored cradle box offset reaches runtime")
	var tray_half: Vector3 = (tray_shape.shape as BoxShape3D).size * 0.5
	var behind_tray: Vector3 = tray_shape.global_transform \
		* Vector3(0, 0, tray_half.z + 0.005)
	_ok(not tray_hinge._tip_in_activation_region(behind_tray),
		"tray/a hand deeper inside the shell cannot activate the cradle")
	var tray_top: Vector3 = tray_shape.global_transform \
		* Vector3(0, tray_half.y, 0)
	_ok(tray_hinge._face_at_tip(tray_top, 0.001) == VRHinge.FACE_Y_POS,
		"tray/only the cradle's top face accepts a poke")

	_ok(sys.has_push_tray_bay(), "tray/the NES bay is a push tray")
	_ok(not sys.get_model().is_tray_down(), "tray/an empty bay rests up")

	slot.pick_up_object(cart)
	await _wait(40)
	var up_pose := cart.global_transform
	# How far the mouth points up: sin(TRAY_UP_DEG) while the tray is sprung up,
	# nothing at all once it is home.
	var up_axis_rise: float = sys.get_model().get_cartridge_insert_direction().y
	_ok(sys.get_snapped_cartridge() == null,
		"tray/a cart laid in is not read yet")
	_ok(sys.get_tray_cartridge() == cart, "tray/but the bay knows it is lying there")

	var cradle_up: Transform3D = Transform3D.IDENTITY
	var cradle_node := sys.find_child("NesCradle", true, false) as MeshInstance3D
	if cradle_node != null:
		cradle_up = cradle_node.global_transform

	sys.toggle_cart_tray()
	await _settle_tray(sys)
	var down_axis_rise: float = sys.get_model().get_cartridge_insert_direction().y
	_ok(sys.get_model().is_tray_down(), "tray/a click pushes it home")
	_ok(sys.get_snapped_cartridge() == cart, "tray/and only then is it read")

	# Pushed home, the tray is LEVEL with the console — not merely "somewhere else
	# than it was". Measured absolutely, because a cradle inverted about its own
	# rest pose still travels the right number of degrees.
	var deck := sys.find_child("NesDeck", true, false) as MeshInstance3D
	var cradle_now := sys.find_child("NesCradle", true, false) as MeshInstance3D
	if deck != null and cradle_now != null:
		_ok(_basis_angle(cradle_now, deck) < 0.5,
			"tray/the cradle is level when it is pushed home")
	else:
		_ok(false, "tray/the cradle is level when it is pushed home")

	# The cart travels with the tray: its nose drops as the cradle levels out.
	var down_pose := cart.global_transform
	_ok(up_pose.origin.y - down_pose.origin.y > 0.0005,
		"tray/the cart comes down with the tray")
	_ok(down_axis_rise < up_axis_rise and absf(down_axis_rise) < 0.005,
		"tray/and levels out as it goes")

	# The tray the player can SEE moves, not just the cart riding an invisible frame.
	# The tray hinges about its own back edge, so the mesh's NODE origin barely
	# moves — its body is what travels.
	var cradle := sys.find_child("NesCradle", true, false) as MeshInstance3D
	if cradle != null:
		var now: Vector3 = (cradle.global_transform * cradle.get_aabb()).get_center()
		var was: Vector3 = (cradle_up * cradle.get_aabb()).get_center()
		_ok(now.distance_to(was) > 0.001, "tray/the cradle travels with it")
		var swung := rad_to_deg(cradle_up.basis.get_rotation_quaternion().angle_to(
			cradle.global_transform.basis.get_rotation_quaternion()))
		_ok(swung > 2.0, "tray/and swings through the tray's own angle")
	else:
		_ok(false, "tray/the cradle travels with it")

	# Clamped home: no hand, beam or drag takes it until the tray is let up.
	_ok(cart.is_clamped(), "tray/a cart pushed home cannot be taken")
	# A click means "push/lift" only while the cart is in the tray. Everywhere else
	# it has to mean "pick me up", or a cart lying on the floor cannot be taken by
	# clicking it at all — which is how every other object in the room behaves.
	_ok(cart.desktop_click_available(),
		"tray/a cart in the tray claims the click")
	# ...and the refusal happens before the socket lets go, so a grab that is
	# turned down leaves the cart where it was rather than loose in the machine.
	_ok(slot.picked_up_object == cart, "tray/a refused grab leaves it seated")

	sys.toggle_cart_tray()
	await _settle_tray(sys)
	_ok(not cart.is_clamped(), "tray/letting it up frees the cart again")
	_ok(not sys.get_model().is_tray_down(), "tray/a second click lifts it")
	_ok(sys.get_snapped_cartridge() == null,
		"tray/lifting takes the cart off the machine")
	_ok(slot.picked_up_object == cart, "tray/but leaves it lying in the tray")

	# ...and sprung back up it carries the cart at the cart's own angle. Both halves
	# matter: a tray that swings the right distance from the wrong rest pose ends up
	# flat here, with the cart's nose lifting out of the tray holding it.
	if deck != null and cradle_now != null:
		var tray_up := _basis_angle(cradle_now, deck)
		var cart_turned := rad_to_deg(cart.global_transform.basis.get_rotation_quaternion()
			.angle_to(down_pose.basis.get_rotation_quaternion()))
		var want: float = RetroSystemModelNES.TRAY_UP_DEG
		_ok(absf(tray_up - want) < 0.5 and absf(tray_up - cart_turned) < 0.5,
			"tray/and carries the cart at its own angle when up")

	# A direct top-face press must cross BELOW the normal locked rest angle before
	# the push-push latch catches. Releasing at home without that overtravel springs
	# back up; crossing it latches below home and then rebounds slightly to zero.
	var tray_axis: Vector3 = model._tray_pivot.global_transform.basis.x.normalized()
	var tray_origin: Vector3 = model._tray_pivot.global_position
	tray_top = tray_shape.global_transform * Vector3(0, tray_half.y, 0)
	tray_hinge._begin_track(tray_top)
	tray_hinge._on_poke_started(tray_top,
		tray_hinge._face_world_normal(VRHinge.FACE_Y_POS), VRHinge.POKE_CLOSE)
	var home_arc: Vector3 = tray_origin + Basis(tray_axis,
		deg_to_rad(-RetroSystemModelNES.TRAY_UP_DEG)) * (tray_top - tray_origin)
	tray_hinge._on_poke_motion(home_arc, VRHinge.POKE_CLOSE)
	tray_hinge._on_poke_ended()
	await _settle_tray(sys)
	_ok(not tray_hinge.is_latched_closed()
		and absf(rad_to_deg(model._tray_pivot.rotation.x)
			- RetroSystemModelNES.TRAY_UP_DEG) < 0.5,
		"tray/a top poke released at home has not crossed the latch")

	tray_top = tray_shape.global_transform * Vector3(0, tray_half.y, 0)
	tray_hinge._begin_track(tray_top)
	tray_hinge._on_poke_started(tray_top,
		tray_hinge._face_world_normal(VRHinge.FACE_Y_POS), VRHinge.POKE_CLOSE)
	var latch_arc: Vector3 = tray_origin + Basis(tray_axis, deg_to_rad(
		-(RetroSystemModelNES.TRAY_UP_DEG + tray_hinge.push_push_overtravel_deg + 0.5))) \
		* (tray_top - tray_origin)
	var held_latch_finger := XRController3D.new()
	add_child(held_latch_finger)
	tray_hinge._poke_ctrl = held_latch_finger
	tray_hinge._on_poke_motion(latch_arc, VRHinge.POKE_CLOSE)
	_ok(tray_hinge.is_latched_closed(),
		"tray/a top poke crossing below home catches the latch")
	_ok(rad_to_deg(model._tray_pivot.rotation.x) < -0.5,
		"tray/the first latch press visibly overtravels below home")
	_ok(tray_hinge._poke_ctrl == held_latch_finger and tray_hinge._poke_consumed,
		"tray/the caught latch keeps the same poke captured")
	_ok(tray_hinge._latch_feedback_ctrl == held_latch_finger,
		"tray/the latch remembers which controller receives its resting feedback")
	var held_latch_angle: float = rad_to_deg(model._tray_pivot.rotation.x)
	tray_hinge._on_poke_motion(latch_arc, VRHinge.POKE_CLOSE)
	_ok(is_equal_approx(rad_to_deg(model._tray_pivot.rotation.x), held_latch_angle),
		"tray/the caught latch does not rebound through a stationary fingertip")
	tray_hinge._on_poke_motion(home_arc, VRHinge.POKE_CLOSE)
	_ok(rad_to_deg(model._tray_pivot.rotation.x) > held_latch_angle,
		"tray/the caught latch follows the fingertip upward")
	_ok(tray_hinge._latch_feedback_ctrl == null,
		"tray/the resting latch consumes its pending light feedback once")
	# The test has no tracked hand to leave the face, so simulate that physical exit.
	tray_hinge._poke_ctrl = null
	tray_hinge._on_poke_ended()
	tray_hinge._skip_next_release = false
	held_latch_finger.queue_free()
	tray_hinge._icon.visible = true
	tray_hinge._update_icon()
	_ok(not tray_hinge._icon.visible,
		"tray/the latched cradle clears its poke glyph when the hand leaves")
	await _settle_tray(sys)
	_ok(absf(rad_to_deg(model._tray_pivot.rotation.x)) < 0.1,
		"tray/the caught latch rebounds up to its locked rest angle")
	_ok(cart.is_clamped() and model.is_tray_down(),
		"tray/the rebounded carriage is locked with the cart connected")

	# Pressing that same top face while latched uses linear overtravel to release;
	# once it trips, the spring owns the carriage all the way back up.
	tray_top = tray_shape.global_transform * Vector3(0, tray_half.y, 0)
	var poke_normal: Vector3 = tray_hinge._face_world_normal(VRHinge.FACE_Y_POS)
	tray_hinge._begin_track(tray_top)
	tray_hinge._on_poke_started(tray_top, poke_normal, VRHinge.POKE_CLOSE)
	var held_release_finger := XRController3D.new()
	add_child(held_release_finger)
	tray_hinge._poke_ctrl = held_release_finger
	tray_hinge._on_poke_motion(tray_top
		- poke_normal * (tray_hinge.push_push_unlatch_depth + 0.001), VRHinge.POKE_CLOSE)
	_ok(not tray_hinge.is_latched_closed(),
		"tray/a second top poke releases the push-push latch")
	_ok(rad_to_deg(model._tray_pivot.rotation.x) < -0.5,
		"tray/the release press visibly overtravels below home")
	_ok(tray_hinge._poke_ctrl == held_release_finger and tray_hinge._poke_consumed,
		"tray/the released latch follows the poke instead of dropping it")
	var held_release_angle: float = rad_to_deg(model._tray_pivot.rotation.x)
	var release_tip: Vector3 = tray_top \
		- poke_normal * (tray_hinge.push_push_unlatch_depth + 0.001)
	tray_hinge._on_poke_motion(release_tip, VRHinge.POKE_CLOSE)
	_ok(is_equal_approx(rad_to_deg(model._tray_pivot.rotation.x), held_release_angle),
		"tray/the released latch does not spring through a stationary fingertip")
	tray_hinge._on_poke_motion(tray_top, VRHinge.POKE_CLOSE)
	_ok(rad_to_deg(model._tray_pivot.rotation.x) > held_release_angle,
		"tray/the released latch follows the fingertip upward")
	tray_hinge._poke_ctrl = null
	tray_hinge._on_poke_ended()
	tray_hinge._skip_next_release = false
	held_release_finger.queue_free()
	model._set_tray_down(false)
	await _settle_tray(sys)
	_ok(absf(rad_to_deg(model._tray_pivot.rotation.x) - RetroSystemModelNES.TRAY_UP_DEG) < 0.5,
		"tray/the released poke springs the cradle all the way up")
	# Shut the bay for the move: a cart let go inside its own grab sphere is caught
	# straight back by it, which is the room's behaviour and not what this asks.
	slot.enabled = false
	slot.drop_object()
	cart.global_position += Vector3(0, 0.5, 0)
	await _wait(20)
	_ok(sys.get_tray_cartridge() == null, "tray/taking it out empties the bay")
	_ok(not cart.desktop_click_available(),
		"tray/and a loose cart goes back to click-to-take")

	await _clear()


# --- plug -----------------------------------------------------------------------

func _group_plug() -> void:
	var sys := await _console("nes", "nes")
	var port := sys.get_node("ControllerPort1") as XRToolsSnapZone
	_ok(port.preview_offset.length() > 0.005,
		"plug/a plug is offered off the socket, not inside it")

	var pad := PAD_SCENE.instantiate() as Node3D
	pad.position = Vector3(0, 2, 0)
	add_child(pad)
	_spawned.append(pad)
	await _wait(30)
	# RetroController hangs its cable off the current scene, not off itself.
	var plug := get_tree().current_scene.find_child("ControllerPlug", true, false) as Node3D
	if plug != null and is_instance_valid(plug.get_parent()):
		_spawned.append(plug.get_parent())
	if plug == null:
		_ok(false, "plug/the pad has a plug on its cord")
		await _clear()
		return

	var ghost := port.preview_pose_for(plug)
	var seat := port.snap_pose_for(plug)
	var out: Vector3 = port.global_transform.basis.z.normalized()
	_ok((ghost.origin - seat.origin).dot(out) > 0.005,
		"plug/the offer stands off the socket's own axis")

	port.pick_up_object(plug)
	_ok(plug.freeze,
		"plug/the insertion keeps the snapped plug out of rigid-body physics")
	await _wait(40)
	_ok(plug.global_position.distance_to(port.snap_pose_for(plug).origin) < 0.003,
		"plug/a released plug ends in the socket")
	await _clear()


# --- restore --------------------------------------------------------------------

func _group_restore() -> void:
	var sys := await _console("nes", "nes")
	var cart := await _cart("nes")

	sys.restore_cartridge(cart)
	await _wait(4)
	# Four frames is far inside the 0.25 s slide: a restore that animated would
	# still be out at the perch here.
	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	_ok(cart.global_position.distance_to(slot.snap_pose_for(cart).origin) < 0.003,
		"restore/a restored cart does not slide in")
	_ok(sys.get_model().is_tray_down(), "restore/it comes back with the tray home")
	_ok(sys.get_snapped_cartridge() == cart, "restore/and the machine reading it")

	# The cradle is ALSO persisted as an articulated control, and that half of the
	# reload runs before the media half — outside _restoring_media, writing the
	# latch back with the same rotation_changed a push emits. Driven through the
	# real ScenePersistence calls, on the real record, because the shape of that
	# record is what decides whether the latch comes back at all.
	var persistence := ScenePersistence.new()
	var records: Array = persistence._serialize_articulated_controls(sys)
	sys.get_model().lift_tray()
	await _wait(30)
	_ok(not sys.get_model().is_tray_down(), "restore/the tray lifts before the reload")
	# Without a bank there is nothing to catch playing and the case below is green
	# whatever the model does, so say so here rather than let it pass silently.
	_ok(not sys.get_model()._sfx_tray_down.is_empty(),
		"restore/the cradle has a tray sound that could be heard")
	sys.get_model()._sfx_last.erase("tray")
	persistence._restore_articulated_controls(sys, records)
	_ok(sys.get_model().is_tray_down(), "restore/a saved cradle comes back latched")
	_ok(not sys.get_model()._sfx_last.has("tray"),
		"restore/and lands without clicking the tray shut")
	await _clear()

	# The other side of the same guard: what a HAND does is heard. The cases above are
	# green whatever a live insert does, which is how the guard ran backwards for two
	# months (110f65db) with every one of them passing.
	var live := await _console("nes", "nes")
	var live_cart := await _cart("nes")
	var live_slot := live.get_node("CartridgeSlot") as XRToolsSnapZone
	var model: Variant = live.get_model()
	_ok(not model._sfx_cart_insert.is_empty() and not model._sfx_tray_down.is_empty(),
		"restore/the cart and the cradle have sounds that could be heard")
	model._sfx_last.erase("cart_insert")
	model._sfx_last.erase("tray")
	live_slot.pick_up_object(live_cart)
	await _wait(4)
	_ok(model._hand_did_it() and model._sfx_last.has("cart_insert"),
		"restore/a hand's cart is heard going in", "sounds %s" % model._sfx_last)
	model.push_tray_down()
	await _wait(30)
	_ok(model.is_tray_down() and model._sfx_last.has("tray"),
		"restore/and a hand's push clicks the cradle down", "sounds %s" % model._sfx_last)
	await _clear()


# --- other ----------------------------------------------------------------------

func _group_other() -> void:
	var sys := await _console("atari_2600", "atari2600")
	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	var cart := await _cart("atari2600")

	_ok(not sys.has_push_tray_bay(), "other/a plain deck has no push tray")
	_ok(slot.preview_offset == Vector3.ZERO,
		"other/and offers its cart at the seat, as before")

	slot.pick_up_object(cart)
	await _wait(40)
	_ok(sys.get_snapped_cartridge() == cart,
		"other/a cart it takes is read straight away")
	await _clear()


# --- lid ------------------------------------------------------------------------

## A room saved with a disc lid standing open has to come back with the MACHINE
## open too, not just the shell. The lid pose and the machine's tray state are
## separate things and each console carries the pose home by its own route: a
## procedural spring lid (GameCube, Dreamcast) rides the saved hinge angle and
## latch, the PlayStation's bespoke lid rides the saved lid_angle. Both used to
## arrive with the lid drawn open over a machine that still believed it was shut,
## and its bay then refused every disc until the lid was pushed home and reopened.
##
## Its own throwaway room id, so the player's arcade slot is never touched.
const LID_ROOM := "__bay_tests_lid"
const LID_SLOT := "lid"


func _saved_lid_room(model_id: String, systemid: String, open := true) -> Node3D:
	var sp := ScenePersistence.new(LID_ROOM)
	var sys := await _console(model_id, systemid)
	if open:
		sys.disc_tray().on_eject_pressed()
		await _wait(80)
	sp.save_slot(self, LID_SLOT)
	ScenePersistence.flush_pending_writes()
	await _wait(10)
	sp.load_slot_async(self, LID_SLOT)
	await _wait(150)
	# The console the load built, not the one that was saved.
	for n in get_tree().get_nodes_in_group("spawned"):
		if n is RetroSystem:
			_spawned.append(n)
			return n
	return null


func _drop_lid_room() -> void:
	var dir := "user://scenes/%s" % LID_ROOM
	var d := DirAccess.open(dir)
	if d != null:
		for f in d.get_files():
			d.remove(f)
	var rooms := DirAccess.open("user://scenes")
	if rooms != null:
		rooms.remove(LID_ROOM)


func _group_lid() -> void:
	# A procedural spring lid: the saved HINGE carries the pose home.
	var gc := await _saved_lid_room("gamecube_primitive", "gc")
	_ok(gc != null, "lid/the saved room comes back")
	if gc != null:
		_ok(gc.disc_tray().disc_bay.lid_hinge.get_rotation_deg() > 1.0,
			"lid/a spring lid comes back standing open")
		_ok(gc.disc_tray().open, "lid/and the machine says it is open")
		_ok(gc.disc_tray().media_tray.is_open(), "lid/so does the well")
		_ok((gc.get_node("CartridgeSlot") as XRToolsSnapZone).enabled,
			"lid/which is what lets a disc go in")
	await _clear()

	# A bespoke lid: the saved lid_angle carries the pose home instead.
	var ps := await _saved_lid_room("playstation", "psx")
	if ps != null:
		_ok(ps.get_lid_angle_deg() > 1.0,
			"lid/a bespoke lid comes back standing open")
		_ok(ps.disc_tray().open, "lid/and that machine says it is open too")
		_ok(ps.disc_tray().media_tray.is_open(), "lid/well included")
		# The pose and the machine are not the whole lid: the hinge that booted
		# latched shut has to be let go too, or the lid is drawn open with a dead
		# grab box — no glyph, and no wheel to close it.
		var lid: VRSpringLatchedHinge = ps.get_model()._lid_hinge
		_ok(not lid.is_latched_closed(), "lid/and its hinge is unlatched")
		var live := false
		for c in lid.get_children():
			if c is CollisionShape3D and not (c as CollisionShape3D).disabled:
				live = true
		_ok(live, "lid/so its grab box is live")
		var at := lid.global_position
		lid.pointer_event(XRToolsPointerEvent.new(
			XRToolsPointerEvent.Type.ENTERED, null, lid, at, at))
		_ok(lid._icon.visible, "lid/pointing at it shows the hand glyph")
		lid.pointer_event(XRToolsPointerEvent.new(
			XRToolsPointerEvent.Type.PRESSED, null, lid, at, at))
		var before := lid.get_rotation_deg()
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
		wheel.pressed = true
		lid._unhandled_input(wheel)
		_ok(lid.get_rotation_deg() < before - 1.0, "lid/and the wheel rolls it toward shut")
		lid.pointer_event(XRToolsPointerEvent.new(
			XRToolsPointerEvent.Type.RELEASED, null, lid, at, at))
	await _clear()

	# The controls. Without them every check above passes on a machine that simply
	# always reports open, which would be a worse bug than the one being tested.
	var back := await _saved_lid_room("gamecube_primitive", "gc", false)
	if back != null:
		_ok(not back.disc_tray().open, "lid/a lid saved SHUT comes back shut")
		_ok(not (back.get_node("CartridgeSlot") as XRToolsSnapZone).enabled,
			"lid/with its bay closed")
	await _clear()
	var ps_shut := await _saved_lid_room("playstation", "psx", false)
	if ps_shut != null:
		_ok(ps_shut.get_model()._lid_hinge.is_latched_closed(),
			"lid/a bespoke lid saved SHUT comes back latched")
	await _clear()
	_drop_lid_room()


# --- seat -------------------------------------------------------------------------

## A disc is round, so the well can seat it at any spin and still be right. It
## takes the one the hand let go at, rather than snapping every disc to the same
## heading. Two traps this group exists for, both of which shipped once:
##   * the snap zone re-poses the body to its own grab point BEFORE the well ever
##     hears about it, so a well reading the disc's pose when it accepts one
##     reads the zone's heading;
##   * the socket PREVIEW re-poses the body onto the zone while the hand is still
##     holding it, so even the pose at let-go is the zone's, and a test that
##     hands the disc straight to the zone without a grab driver never sees it.
## So the by-hand path here holds the disc over the well through a real grab
## driver, lets the preview engage and blend all the way, and only then lets go.
const DISC_SCENE := preload("res://Scenes/Objects/media/disc.tscn")

## The spin the well reported for the last disc _seat_disc seated, in radians.
var _last_seat_yaw := 0.0


## Put a disc into `sys`'s open well and hand back where it ended up. `offer` is
## the hand's pose for the disc relative to a square, flat seat: a yaw, or a yaw
## with a tilt or a flip on top of it. `by_hand` false takes the restore path
## instead, at `restore_yaw`.
func _seat_disc(sys: Node3D, offer: Basis, by_hand: bool,
		restore_yaw: float = 0.0) -> Basis:
	var disc: Node3D = DISC_SCENE.instantiate()
	disc.systemid = sys.systemid
	add_child(disc)
	_spawned.append(disc)
	await _wait(5)
	var zone := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	if by_hand:
		# Over the well, inside the zone's reach, so the preview engages; a
		# little above the seat so it has a blend to run rather than seeding.
		var pose := Transform3D(zone.global_basis.orthonormalized() * offer,
			zone.global_position + Vector3(0.0, 0.04, 0.0))
		var hand := Node3D.new()
		hand.set_script(load("res://Scripts/Desktop/desktop_hand_pivot.gd"))
		add_child(hand)
		_spawned.append(hand)
		hand.global_transform = pose
		disc.global_transform = pose
		disc.pick_up(hand)
		# PREVIEW_BLEND_SPEED is 8/s: well past a full blend at 60 Hz.
		await _wait(40)
		disc.let_go(hand, Vector3.ZERO, Vector3.ZERO)
		# The zone's own dropped hook captures it; if the filter turned it away
		# the zone is handed it directly, which reads the same recorded pose.
		await _wait(5)
		if not sys.disc_tray().media_tray.has_media():
			zone.pick_up_object(disc)
	else:
		disc.global_transform = Transform3D(offer, sys.global_position + Vector3.UP * 0.3)
		sys.disc_tray().media_tray.restore(disc, restore_yaw)
	await _wait(10)
	var got := disc.global_basis.orthonormalized()
	_last_seat_yaw = sys.cartridge_seat_yaw()
	sys.disc_tray().media_tray.release()
	await _wait(5)
	disc.queue_free()
	await _wait(5)
	return got


## A PSP in its XMB: a core with disc control is handed the UMD as it runs, any other is
## restarted on it.
func _test_umd_in_the_xmb() -> void:
	var calls: Array = []
	var iso := "/roms/psp/Selftest.iso"
	for leg: Array in [["live", true, iso], ["stock", false, iso], ["zip", true, "/roms/psp/Selftest.zip"]]:
		var path := str(leg[2])
		# One console a leg: a restart's failed load is reported some frames later.
		var psp := await _console("psp_primitive", "psp")
		psp.core_name = "ppsspp"
		var tray: SystemTray = psp.disc_tray()
		tray.disk_call_sink = func(method: String, args: Array) -> void: calls.append([method] + args)
		psp.rom_path = BiosBoot.save_media_file("ppsspp", "psp")
		psp.is_powered_on = true
		tray.bios_run = true
		tray.has_disk_control = false
		tray.disc_ejected = false
		tray.set_open(true)
		calls.clear()
		# The answer comes after the door was opened, or after a start with it open.
		if leg[1]:
			tray.on_disk_control_ready(true, 1, 0, false)
			_eq(calls, [["SetDiskEjectState", true], ["RequestDiskInfo"]],
				"umd/%s: the door already open is told to the core once it can hear it" % leg[0])
		calls.clear()
		var disc: Node3D = DISC_SCENE.instantiate()
		disc.systemid = "psp"
		disc.rom_path = path
		add_child(disc)
		_spawned.append(disc)
		await _wait(5)
		tray.media_tray.restore(disc, 0.0)
		await _wait(10)
		_eq(tray.seated_disc_path(), path, "umd/%s: the UMD is seated" % leg[0])
		tray.set_open(false)
		tray.sync_core()
		if leg[0] == "live":
			await _wait(3)
			_ok(psp.is_powered_on, "umd/live: the PSP keeps running")
			_eq(calls[0] if calls.size() > 0 else [], ["ReplaceDiskImage", 0, iso], "umd/live: the core is handed the UMD")
			_ok(calls.has(["SetDiskEjectState", false]), "umd/live: and its drive shut", str(calls))
			calls.clear()
			tray.set_open(true)
			tray.sync_core()
			_ok(calls.has(["SetDiskEjectState", true]) and psp.is_powered_on,
				"umd/live: the door opened again takes it out", str(calls))
		else:
			_ok(not calls.any(func(c: Array) -> bool: return c[0] == "ReplaceDiskImage"),
				"umd/%s: nothing is swapped in live" % leg[0], str(calls))
			await _wait(3)
			_ok(not psp.is_powered_on, "umd/%s: the PSP is restarted on it instead" % leg[0])
		await _wait(20)
		psp.is_powered_on = false
		tray.disk_call_sink = Callable()
		await _clear()


## The spin from `a` to `b` about the disc's own axis, in degrees.
func _spin_between(a: Basis, b: Basis) -> float:
	return rad_to_deg(RetroDisc.spin_of(a, b))


func _group_seat() -> void:
	# The math on its own first: a yaw reads back whether the disc is flat,
	# tipped or flipped, and the seat it builds is always flat and label-up.
	var seat := Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, 0.2)
	var yaw := deg_to_rad(55.0)
	var flat := seat * Basis(Vector3.UP, yaw)
	var tipped := flat * Basis(Vector3.RIGHT, deg_to_rad(40.0))
	var flipped := flat * Basis(Vector3.RIGHT, PI)
	_ok(absf(RetroDisc.spin_of(seat, flat) - yaw) < 0.001,
		"seat/spin_of reads a flat disc's yaw")
	_ok(absf(RetroDisc.spin_of(seat, tipped) - yaw) < 0.001,
		"seat/spin_of reads the same yaw off a disc tipped 40 degrees")
	_ok(absf(RetroDisc.spin_of(seat, flipped) - yaw) < 0.001,
		"seat/spin_of reads the same yaw off a disc offered label-down")
	var built := RetroDisc.spin_basis(seat, tipped)
	_ok(built.y.dot(seat.y) > 0.9999 and built.is_equal_approx(flat),
		"seat/spin_basis lies flat in the seat at that yaw")
	_ok(absf(RetroDisc.spin_of(seat, seat * Basis(Vector3.UP, deg_to_rad(350.0)))
		- deg_to_rad(-10.0)) < 0.001,
		"seat/spin_of wraps: 350 degrees round is -10")

	var gc := await _console("gamecube_primitive", "gc")
	gc.disc_tray().on_eject_pressed()
	await _wait(80)
	_ok(gc.disc_tray().media_tray != null and gc.disc_tray().media_tray.is_open(), "seat/the well is open")
	if gc.disc_tray().media_tray == null:
		await _clear()
		return

	var square := await _seat_disc(gc, Basis.IDENTITY, true)
	for deg: float in [55.0, -110.0]:
		var turned := await _seat_disc(gc, Basis(Vector3.UP, deg_to_rad(deg)), true)
		_ok(absf(angle_difference(deg_to_rad(_spin_between(square, turned)),
			deg_to_rad(deg))) < 0.02,
			"seat/a disc handed in at %+.0f seats at %+.0f" % [deg, deg])
		# ...and it is no less flat in the well for it. A seat that took the
		# whole hand pose would pass the line above and leave the disc tilted.
		_ok(turned.y.dot(square.y) > 0.9999,
			"seat/and lies exactly as flat as a square one")
		_ok(absf(angle_difference(_last_seat_yaw, deg_to_rad(deg))) < 0.02,
			"seat/and the console reports that spin for the save")

	# Held tipped: the yaw still comes through, and the seat is still flat.
	var tipped_in := await _seat_disc(gc,
		Basis(Vector3.UP, deg_to_rad(55.0)) * Basis(Vector3.RIGHT, deg_to_rad(40.0)), true)
	_ok(absf(angle_difference(deg_to_rad(_spin_between(square, tipped_in)),
		deg_to_rad(55.0))) < 0.02 and tipped_in.y.dot(square.y) > 0.9999,
		"seat/a disc handed in tipped 40 degrees seats flat at its yaw")
	# Offered label-down: righted, at the same yaw.
	var flipped_in := await _seat_disc(gc,
		Basis(Vector3.UP, deg_to_rad(55.0)) * Basis(Vector3.RIGHT, PI), true)
	_ok(absf(angle_difference(deg_to_rad(_spin_between(square, flipped_in)),
		deg_to_rad(55.0))) < 0.02 and flipped_in.y.dot(square.y) > 0.9999,
		"seat/a disc handed in label-down seats label-up at its yaw")

	# A restore seats at the yaw it is GIVEN, not the pose the disc happens to
	# have: that is what a save and a peer's insert event carry.
	var r0 := await _seat_disc(gc, Basis.IDENTITY, false)
	var r1 := await _seat_disc(gc, Basis(Vector3.UP, deg_to_rad(20.0)), false)
	_ok(absf(_spin_between(r0, r1)) < 0.02,
		"seat/a restore ignores the disc's own pose")
	var r2 := await _seat_disc(gc, Basis.IDENTITY, false, deg_to_rad(55.0))
	_ok(absf(angle_difference(deg_to_rad(_spin_between(r0, r2)), deg_to_rad(55.0))) < 0.02
		and absf(angle_difference(_last_seat_yaw, deg_to_rad(55.0))) < 0.02,
		"seat/a restore at 55 degrees seats there and reads back 55")

	# And the spin survives a room save: the console writes it, the load seats
	# the disc back at it. Left seated for the save, unlike every disc above.
	var kept: Node3D = DISC_SCENE.instantiate()
	kept.systemid = gc.systemid
	add_child(kept)
	kept.add_to_group("spawned")
	_spawned.append(kept)
	await _wait(5)
	gc.disc_tray().media_tray.restore(kept, deg_to_rad(-70.0))
	await _wait(5)
	var sp := ScenePersistence.new(LID_ROOM)
	sp.save_slot(self, LID_SLOT)
	ScenePersistence.flush_pending_writes()
	await _wait(10)
	await _clear()
	sp.load_slot_async(self, LID_SLOT)
	await _wait(150)
	var back: RetroSystem = null
	for n in get_tree().get_nodes_in_group("spawned"):
		_spawned.append(n)
		if n is RetroSystem:
			back = n
	_ok(back != null and back.get_snapped_cartridge() != null,
		"seat/the saved room comes back with its disc in the well")
	if back != null:
		_ok(absf(angle_difference(back.cartridge_seat_yaw(), deg_to_rad(-70.0))) < 0.02,
			"seat/and the disc is at the spin it was saved at")
	await _clear()
	_drop_lid_room()


# --- boot -------------------------------------------------------------------------

func _group_boot() -> void:
	const GAME := "/roms/gc/game.rvz"
	var gc := await _console("gamecube_primitive", "gc")
	var disc: Node3D = DISC_SCENE.instantiate()
	disc.systemid = gc.systemid
	disc.rom_path = GAME
	add_child(disc)
	_spawned.append(disc)
	await _wait(5)
	gc.restore_cartridge(disc)
	await _wait(10)
	_ok(gc.disc_tray().boot_disc_path() == GAME, "boot/a disc under a shut lid boots")
	_ok(gc.disc_tray().open_over_disc().is_empty(), "boot/and nothing stands open over it")

	gc.disc_tray().on_eject_pressed()
	await _wait(80)
	_ok(gc.disc_tray().open and gc.disc_tray().boot_disc_path().is_empty(),
		"boot/the same disc under an open lid does not")
	_ok(gc.disc_tray().open_over_disc() == "lid", "boot/and the refusal names the lid")
	gc.request_tray_state(false)
	await _wait(80)
	_ok(not gc.disc_tray().open and gc.disc_tray().boot_disc_path() == GAME,
		"boot/shutting the lid boots it again")

	# Taken out while its core runs it: rom_path keeps naming the running image.
	gc.is_powered_on = true
	gc.disc_tray().on_eject_pressed()
	await _wait(80)
	gc.disc_tray().media_tray.release()
	await _wait(10)
	gc.request_tray_state(false)
	await _wait(80)
	gc.is_powered_on = false
	_ok(gc.get_snapped_cartridge() == null and gc.rom_path == GAME,
		"boot/a disc taken out mid-game leaves the running image mounted")
	_ok(gc.disc_tray().boot_disc_path().is_empty(), "boot/but the next power-on does not boot it")
	await _clear()

	var ps := await _console("playstation", "psx")
	ps.rom_path = BiosBoot.empty_media_file("cue")
	_ok(ps.disc_tray().boot_disc_path().is_empty(), "boot/a BIOS run's blank image is not booted again")
	ps.rom_path = "/roms/psx/game.cue"
	_ok(ps.disc_tray().boot_disc_path() == "/roms/psx/game.cue",
		"boot/a path set with no disc in the room stands")
	await _clear()


func _run() -> void:
	if _want("perch"):
		await _group_perch()
	if _want("tray"):
		await _group_tray()
	if _want("plug"):
		await _group_plug()
	if _want("restore"):
		await _group_restore()
	if _want("lid"):
		await _group_lid()
	if _want("seat"):
		await _group_seat()
	if _want("umd"):
		await _test_umd_in_the_xmb()
	if _want("boot"):
		await _group_boot()
	if _want("other"):
		await _group_other()
	if _want("pak"):
		await _group_pak()
	if _want("floppy"):
		await _group_floppy()
	if _want("cartdrop"):
		await _group_cartdrop()


# --- floppy ---------------------------------------------------------------------

## A machine whose disk was the 5.25-inch one (MediaDimensions.FLOPPY_525_SYSTEMS)
## gets that disk, printed the way ECMA-70 draws it, and the tower seats it in its
## 5.25-inch drive: flat, label up, head window leading, the label strip standing
## out of the slit and the hub inside it. Every other floppy machine keeps the
## 3.5-inch disk and its drive.
func _group_floppy() -> void:
	for sid: String in MediaDimensions.FLOPPY_525_SYSTEMS:
		_ok(MediaDimensions.uses_floppy(sid)
				and MediaDimensions.cart_size(sid) == MediaDimensions.FLOPPY_525_SIZE,
			"floppy/%s is a 5.25 in floppy machine" % sid)
	for sid: String in ["dos", "x1", "amiga"]:
		_ok(MediaDimensions.cart_size(sid) == MediaDimensions.FLOPPY_SIZE,
			"floppy/%s keeps the 3.5 in disk" % sid)

	var disk := await _cart("c64")
	var worn := disk.get_node_or_null("CartModel") as Node3D
	_ok(worn != null and worn.scene_file_path == FloppyShell.BODY_525,
		"floppy/a C64 game wears the 5.25 in disk (generic/floppy-5.25)",
		worn.scene_file_path if worn != null else "none")
	_ok(not disk.has_node("Shutter") and not (disk.get_node("CartridgeMesh") as Node3D).visible,
		"floppy/with no shutter, and the stand-in slab hidden")
	_ok(MediaDimensions.cart_size("c64", "", FloppyShell.BODY_525).is_equal_approx(FloppyShell.SIZE_525),
		"floppy/sized as the model, 2.11 mm through its flaps")
	var paper := worn.find_child("Label", true, false) as Node3D if worn != null else null
	_ok(paper != null and paper.is_visible_in_tree()
			and (disk.global_transform.affine_inverse() * paper.global_position).y > 0.04,
		"floppy/its paper label strip across the top, shown")
	# The sizing pass runs again on every drop; nothing may pile up.
	disk._apply_system_size()
	disk._apply_system_size()
	_ok(disk.get_children().filter(func(n: Node) -> bool: return n.name.begins_with("CartModel")).size() == 1,
		"floppy/and sizing it again builds nothing twice")

	# The machines with a body of their own have no tower: a PC-88's tower takes its
	# 5.25 in disk.
	var sys := await _console("pc_tower", "pc88")
	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	var model := sys.get_model() as Node3D
	disk.queue_free()
	disk = await _cart("pc88")
	slot.pick_up_object(disk)
	await _wait(40)
	_ok(sys.get_snapped_cartridge() == disk, "floppy/the tower takes the disk")
	var t := model.global_transform.affine_inverse() * disk.global_transform
	_ok(t.basis.z.dot(Vector3.UP) > 0.99, "floppy/seated flat, label up")
	_ok(t.basis.y.dot(Vector3.BACK) > 0.99, "floppy/its head window leading into the drive")
	var drive := model.get_node("Front/Floppy525") as MeshInstance3D
	var slit := (drive.mesh as BoxMesh).size
	var face := drive.position.z + slit.z * 0.5
	var s := MediaDimensions.FLOPPY_525_SIZE
	_ok(absf(t.origin.y - drive.position.y) < 0.001 and s.x < slit.x,
		"floppy/in the 5.25 in drive's slit, which is wide enough for it")
	_ok((t * Vector3(0.0, s.y * 0.5, 0.0)).z > face + 0.04,
		"floppy/its label edge standing out of the drive")
	_ok((t * Vector3(0.0, 0.01985, 0.0)).z < face,
		"floppy/and its hub window inside it")
	await _clear()

	var dos := await _console("pc_tower", "dos")
	var dslot := (dos.get_model() as RetroSystemModelPCModular).floppy_zone()
	var dseat := (dos.get_model() as Node3D).get_node("Front/FloppySeat") as Node3D
	_ok(dslot != null and is_equal_approx(dslot.global_position.y, dseat.global_position.y)
			and dslot != dos.get_node("CartridgeSlot"),
		"floppy/a DOS machine still seats in the 3.5 in drive")
	var floppy := await _cart("dos")
	var model35 := floppy.get_node_or_null("CartModel") as Node3D
	_ok(model35 != null and model35.scene_file_path == FloppyShell.BODY_35
			and not floppy.has_node("CartridgeMesh/Minifloppy"),
		"floppy/and its disk is the 3.5 in one (generic/floppy-3.5)")
	_ok(MediaDimensions.cart_size("dos", "", FloppyShell.BODY_35) == MediaDimensions.FLOPPY_SIZE,
		"floppy/at the game's 3.5 in size")
	# A disk's label is paper: art laid over it leaves it showing.
	floppy._apply_label_art()
	var paper35 := model35.find_child("Label", true, false) as Node3D if model35 != null else null
	_ok(paper35 != null and paper35.is_visible_in_tree(), "floppy/its paper label stays under any art")
	await _clear()
	# The Amiga 500's drive is in its right side, the 1000's in its front: both take
	# the 3.5 in disk, label edge out of the slot so a hand can take it back.
	for model_id: String in ["amiga500_wedge", "amiga1200_wedge", "amiga1000_desktop"]:
		var amiga := await _console(model_id, "amiga")
		var adf := await _cart_rom("amiga", "/roms/amiga/Game.adf")
		var aslot := amiga.get_node("CartridgeSlot") as XRToolsSnapZone
		var aworn := adf.get_node_or_null("CartModel") as Node3D
		_ok(aworn != null and aworn.scene_file_path == FloppyShell.BODY_35,
			"floppy/an .adf is the 3.5 in disk (%s)" % model_id)
		aslot.pick_up_object(adf)
		await _wait(40)
		_ok(amiga.get_snapped_cartridge() == adf, "floppy/the %s takes it" % model_id)
		await _clear()
	await _floppy_media_kinds()


## A piece of a C64 game is the medium its file is (MediaForm): a .crt a
## cartridge-shaped box, a .tap the compact cassette, a .d64 the 5.25 in disk, each
## carrying its kind. A console model whose slot takes only cartridges refuses the
## other two.
func _floppy_media_kinds() -> void:
	var tape := await _cart_rom("c64", "/roms/c64/Game.tap")
	var cass := tape.get_node_or_null("TapeShell") as Node3D
	_ok(tape.media_kind == MediaForm.KIND_TAPE and cass is CompactCassette and cass.visible,
		"floppy/a C64 .tap is a tape, wearing the compact cassette", tape.media_kind)
	_ok(tape.get_node_or_null("CartModel") == null and not (tape.get_node("CartridgeMesh") as Node3D).visible,
		"floppy/with no disk on it, and the stand-in box hidden")
	var box := (tape.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	_ok(box != null and box.size.is_equal_approx(MediaForm.TAPE_SIZE),
		"floppy/its box the cassette's 100.4 x 63.8 x 12 mm", str(box.size if box != null else Vector3.ZERO))
	var title := tape.get_node_or_null("GameLabel") as Label3D
	_ok(title != null and title.position.is_equal_approx(CompactCassette.TITLE_AT),
		"floppy/its title written on side A's label")
	var crt := await _cart_rom("c64", "/roms/c64/Game.crt")
	_ok(crt.media_kind == MediaForm.KIND_CART and crt.get_node_or_null("CartModel") == null
			and crt.get_node_or_null("TapeShell") == null and (crt.get_node("CartridgeMesh") as Node3D).visible,
		"floppy/a .crt is a cartridge, the box")
	var crt_box := (crt.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	_ok(crt_box != null and crt_box.size.is_equal_approx(MediaForm.CART_SIZES["c64"]),
		"floppy/a C64 cartridge's size", str(crt_box.size if crt_box != null else Vector3.ZERO))
	var d64 := await _cart_rom("c64", "/roms/c64/Game.d64")
	var worn := d64.get_node_or_null("CartModel") as Node3D
	_ok(d64.media_kind == MediaForm.KIND_FLOPPY_525 and worn != null
			and worn.scene_file_path == FloppyShell.BODY_525,
		"floppy/a .d64 the 5.25 in disk")

	# A slot for one medium (a C64 model's cartridge port). The tower stand-in (an
	# PC-88's) takes every medium of a machine whose model has no say.
	var sys := await _console("pc_tower", "pc88")
	_ok(sys.model_id == "pc_tower" and sys.get_model().accepted_media_kinds().is_empty(),
		"floppy/the tower stand-in takes every medium", str(sys.get_model().accepted_media_kinds()))
	# The 64's own wedge: its expansion port takes the cartridge only.
	var wedge := await _console("c64_wedge", "c64")
	_ok(wedge.accepts_media(crt) and not wedge.accepts_media(tape) and not wedge.accepts_media(d64),
		"floppy/a model whose slot takes cartridges refuses the tape and the disk")
	await _clear()


func _cart_rom(systemid: String, rom: String) -> Node3D:
	var cart := CART_SCENE.instantiate() as Node3D
	cart.systemid = systemid
	cart.rom_path = rom
	cart.game_label = "Game"
	cart.position = Vector3(_spawned.size() * 0.3, 3, 0)
	cart.freeze = true
	add_child(cart)
	_spawned.append(cart)
	await _wait(10)
	return cart


# --- pak/ : the expansion port on the back of an N64 controller ----------------

func _n64_pad() -> Node3D:
	var pad := N64_PAD_SCENE.instantiate() as Node3D
	pad.position = Vector3(_spawned.size() * 2.0, 1, 0)
	add_child(pad)
	_spawned.append(pad)
	return pad


func _pak(scene: PackedScene) -> Node3D:
	var pak := scene.instantiate() as Node3D
	pak.position = Vector3(_spawned.size() * 2.0, 1.4, 0)
	add_child(pak)
	_spawned.append(pak)
	return pak


## A seated pak is frozen with no collision mask, so the PAD has to carry its box
## (SeatedCollision), and the cartridge's through it. Without that a pad dropped
## pak-down settled on its own shell and the pak went through the table.
func _check_pak_collision(pad: Node3D, port: XRToolsSnapZone, tpak: Node3D,
		bay: XRToolsSnapZone, gb: Node3D) -> void:
	# Held still, or the pak's driver trails a falling pad by a tick.
	(pad as RigidBody3D).freeze = true
	await _wait(4)
	var pak_box := tpak.get_node("CollisionShape3D") as CollisionShape3D
	var lent_pak := SeatedCollision.lent_shapes(pad, tpak)
	var from_pak: CollisionShape3D = null
	var from_cart: CollisionShape3D = null
	for s in lent_pak:
		if s.get_meta(SeatedCollision._ORIGIN) == tpak.get_instance_id():
			from_pak = s
		elif s.get_meta(SeatedCollision._ORIGIN) == gb.get_instance_id():
			from_cart = s
	_ok(from_pak != null, "pak/the pad carries the seated pak's box")
	_ok(from_cart != null, "pak/and the cartridge's, passed on through the pak")
	if from_pak != null:
		var own := _box_aabb_in(pad, pak_box)
		var lent := _box_aabb_in(pad, from_pak)
		_ok(own.get_center().distance_to(lent.get_center()) < 0.001,
			"pak/where the pak really is (%s vs %s)" % [lent.get_center(), own.get_center()])
		_ok(own.encloses(lent) and own.size.x - lent.size.x < 0.003,
			"pak/a hair inside the pak's own box, so a ray meets the pak first")
	if from_cart != null:
		var cart_box := gb.get_node("CollisionShape3D") as CollisionShape3D
		_ok(_box_aabb_in(pad, cart_box).get_center().distance_to(
				_box_aabb_in(pad, from_cart).get_center()) < 0.001,
			"pak/and where the cartridge really is")
	var body := pad as PhysicsBody3D
	_ok((pad as RigidBody3D).max_contacts_reported > 0,
		"pak/the pad reports contacts while lending, so Jolt keeps the pak's")
	var own_contacts := 0
	_ok(tpak in body.get_collision_exceptions() and gb in body.get_collision_exceptions(),
		"pak/the pad ignores the frozen pak and cartridge its copies overlap")

	# Dropped pak-down onto a floor: the pak has to end up ON it.
	var rb := pad as RigidBody3D
	await _drop_part_down(rb, pak_box, "pak/a pad dropped pak-down")

	bay.drop_object()
	await _wait(4)
	var left := SeatedCollision.lent_shapes(pad, tpak)
	var cart_gone := true
	for s in left:
		if s.get_meta(SeatedCollision._ORIGIN) == gb.get_instance_id():
			cart_gone = false
	_ok(cart_gone and left.size() == 1, "pak/pulling the cartridge takes its box off the pad")
	_ok(not gb in body.get_collision_exceptions(), "pak/and the pad collides with it again")
	port.drop_object()
	await _wait(4)
	_ok(SeatedCollision.lent_shapes(pad, tpak).is_empty(),
		"pak/pulling the pak leaves the pad its own shapes alone")
	_ok(not tpak in body.get_collision_exceptions(), "pak/and the pad collides with the pak again")
	_ok(rb.max_contacts_reported == own_contacts,
		"pak/and has its own contact reporting back (Jolt reduces again)")
	# Put things back the way the rest of the group expects them.
	rb.freeze = true
	port.pick_up_object(tpak)
	await _wait(6)


## Drop `body` onto a fresh floor turned so `part` (a box on something seated in
## it) hangs straight under it, and check the part comes to rest ON the floor.
## Only the body is solved: what is seated in it is frozen and collides with
## nothing, so this passes only if the body carries the part's shape.
func _drop_part_down(body: RigidBody3D, part: CollisionShape3D, what: String) -> void:
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(1, 0.1, 1)
	floor_shape.shape = slab
	floor_body.add_child(floor_shape)
	add_child(floor_body)
	_spawned.append(floor_body)
	floor_body.global_position = body.global_position + Vector3(0, -0.25, 0)
	var floor_top := floor_body.global_position.y + 0.05
	var down := (part.global_position - body.global_position).normalized()
	body.freeze = false
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.global_transform = Transform3D(Basis(Quaternion(down, Vector3.DOWN)) * body.global_transform.basis,
		Vector3(floor_body.global_position.x, floor_top + 0.3, floor_body.global_position.z))
	await _wait(1)
	_ok(_world_aabb(part).position.y > floor_top + 0.1, "%s starts well clear of the floor" % what)
	await _wait(150)
	var bottom := _world_aabb(part).position.y
	_ok(bottom > floor_top - 0.004,
		"%s rests it on the floor (bottom %.4f, floor %.4f)" % [what, bottom, floor_top])
	body.freeze = true


func _world_aabb(shape: CollisionShape3D) -> AABB:
	var size: Vector3 = (shape.shape as BoxShape3D).size
	return shape.global_transform * AABB(-size * 0.5, size)


# --- cartdrop/ : a cartridge standing out of a machine that falls ----------------

## A seated cartridge is frozen and collides with nothing, so the machine carries
## its box (SeatedCollision): a handheld dropped cartridge-down rests on the
## cartridge's stub instead of pushing it into the table.
func _group_cartdrop() -> void:
	for row: Array in [["game_boy_primitive", "gb"], ["game_boy_advance", "gba"]]:
		var sys := await _console(row[0], row[1])
		var own_contacts := (sys as RigidBody3D).max_contacts_reported
		var slot := sys.get("_cartridge_slot") as XRToolsSnapZone
		var cart := await _cart(row[1])
		slot.pick_up_object(cart)
		await _wait(6)
		var lent := SeatedCollision.lent_shapes(sys, cart)
		_ok(not lent.is_empty(), "cartdrop/%s carries its seated cartridge's box" % row[0])
		var part := cart.get_node("CollisionShape3D") as CollisionShape3D
		await _drop_part_down(sys as RigidBody3D, part, "cartdrop/%s dropped cartridge-down" % row[0])
		slot.drop_object()
		await _wait(4)
		_ok(SeatedCollision.lent_shapes(sys, cart).is_empty(),
			"cartdrop/%s gives the box back when the cartridge comes out" % row[0])
		_ok((sys as RigidBody3D).max_contacts_reported == own_contacts,
			"cartdrop/%s and its own contact reporting" % row[0])
		await _clear()

	# A Super Game Boy in a Super Famicom, a Game Boy cartridge in it, the whole
	# stack turned over: the console carries the adapter, and through it the
	# cartridge standing out of the adapter's roof.
	var sfc := await _console("", "snes")
	var sgb := await _unit("super_game_boy")
	var gb := await _cart("gb")
	sfc.call("restore_cartridge", sgb)
	sgb.call("restore_media_in_slot", gb)
	await _wait(6)
	_ok(_carries(sfc, sgb), "cartdrop/a Super Famicom carries its Super Game Boy's box")
	_ok(_carries(sfc, gb), "cartdrop/and the Game Boy cartridge's, passed on through it")
	await _drop_part_down(sfc as RigidBody3D, gb.get_node("CollisionShape3D") as CollisionShape3D,
		"cartdrop/a Super Famicom turned over with a Super Game Boy in it")
	(sgb.get_node("MediaBay") as XRToolsSnapZone).drop_object()
	await _wait(4)
	_ok(not _carries(sfc, gb) and _carries(sfc, sgb),
		"cartdrop/pulling the cartridge takes its box off the console, the adapter's stays")
	await _clear()

	# A 32X stands its bay on its slot's floor at the height of the cartridge that
	# went in, and a Genesis cartridge is shorter than the 32X's own: the box is
	# lent where the cartridge ends up, not where the bay stood before it. Lent
	# early it stuck out of the top, and a ray from above took the 32X instead.
	for media: String in ["genesis", "sega32x"]:
		var unit := await _unit("sega_32x")
		var game := await _cart(media)
		(unit.get_node("MediaBay") as XRToolsSnapZone).pick_up_object(game)
		await _wait(8)
		var copies := SeatedCollision.lent_shapes(unit, game)
		_ok(not copies.is_empty(), "cartdrop/a 32X carries a %s cartridge's box" % media)
		for copy in copies:
			var own := game.get_node(String(copy.name).trim_prefix("Lent")) as CollisionShape3D
			var off := copy.global_position.distance_to(own.global_position)
			_ok(off < 0.0005, "cartdrop/and it is where the %s cartridge is (%.2f mm off)" % [media, off * 1000.0])
		await _clear()

	# A console standing on its 64DD: the unit carries the console.
	var dd := await _unit("nintendo_64dd")
	var n64 := await _console("nintendo_64", "n64")
	(dd.call("get_socket") as XRToolsSnapZone).pick_up_object(n64)
	await _wait(6)
	_ok(_carries(dd, n64), "cartdrop/a 64DD carries the console standing on it")
	await _drop_part_down(dd as RigidBody3D, n64.get_node("CollisionShape3D") as CollisionShape3D,
		"cartdrop/a 64DD turned over with its console on")
	(dd.call("get_socket") as XRToolsSnapZone).drop_object()
	await _wait(4)
	_ok(not _carries(dd, n64), "cartdrop/lifting the console off gives its box back")
	await _clear()

	# A MotionPlus in a Wii Remote.
	var remote := WIIMOTE_SCENE.instantiate() as RigidBody3D
	remote.freeze = true
	add_child(remote)
	_spawned.append(remote)
	remote.global_position = Vector3(8, 1, 0)
	var mp := MOTION_PLUS_SCENE.instantiate() as RigidBody3D
	mp.freeze = true
	add_child(mp)
	_spawned.append(mp)
	await _wait(6)
	(remote.get_node("ExpansionPort") as XRToolsSnapZone).pick_up_object(mp)
	await _wait(6)
	_ok(_carries(remote, mp), "cartdrop/a Wii Remote carries its MotionPlus")
	await _drop_part_down(remote, mp.get_node("CollisionShape3D") as CollisionShape3D,
		"cartdrop/a Wii Remote dropped dongle-down")
	(remote.get_node("ExpansionPort") as XRToolsSnapZone).drop_object()
	await _wait(4)
	_ok(not _carries(remote, mp), "cartdrop/pulling the MotionPlus gives its box back")
	await _clear()

	# A VMU in a Dreamcast pad.
	var dc := PAD_SCENE.instantiate() as RigidBody3D
	dc.set("systemid", "dreamcast")
	dc.freeze = true
	add_child(dc)
	_spawned.append(dc)
	dc.global_position = Vector3(10, 1, 0)
	var vmu := VMU_SCENE.instantiate() as RigidBody3D
	vmu.freeze = true
	add_child(vmu)
	_spawned.append(vmu)
	await _wait(6)
	var vmu_slot := dc.get_node_or_null("VmuSlot1") as XRToolsSnapZone
	_ok(vmu_slot != null, "cartdrop/a Dreamcast pad has a VMU slot")
	if vmu_slot != null:
		vmu_slot.pick_up_object(vmu)
		await _wait(6)
		_ok(_carries(dc, vmu), "cartdrop/a Dreamcast pad carries its VMU")
		await _drop_part_down(dc, vmu.get_node("CollisionShape3D") as CollisionShape3D,
			"cartdrop/a Dreamcast pad dropped VMU-down")
		# Slot 2 sits beside slot 1 in RANGE mode and takes a card let go next to
		# it, which is the port working, not the box staying behind.
		(dc.get_node("VmuSlot2") as XRToolsSnapZone).enabled = false
		vmu_slot.drop_object()
		await _wait(4)
		_ok(not _carries(dc, vmu), "cartdrop/pulling the VMU gives its box back")
	await _clear()


## Does `host` carry a lent copy of a shape that is really `body`'s?
func _carries(host: Node, body: Node) -> bool:
	for child in host.get_children():
		if child.has_meta(SeatedCollision._LENT_FROM) 				and child.get_meta(SeatedCollision._ORIGIN, 0) == body.get_instance_id():
			return true
	return false


func _unit(expansion_id: String) -> Node3D:
	var unit := EXPANSION_SCENE.instantiate() as RigidBody3D
	unit.set("expansion_id", expansion_id)
	unit.position = Vector3(_spawned.size() * 2.0, 1, 0)
	unit.freeze = true
	add_child(unit)
	_spawned.append(unit)
	await _wait(10)
	return unit


func _group_pak() -> void:
	var pad := _n64_pad()
	await _wait(4)
	var port := pad.get_node_or_null("ExpansionPort") as XRToolsSnapZone
	_ok(port != null, "pak/the pad has an expansion port")
	if port == null:
		return

	# A pad that HAS a port and nothing in it says so. A pad with no port at all
	# must stay silent instead, or it would pull out the Controller Pak
	# mupen64plus-next fits to port 1 by default.
	_ok(pad.pak_option_value() == "none", "pak/an empty port reports none")
	var plain := PAD_SCENE.instantiate() as Node3D
	add_child(plain)
	_spawned.append(plain)
	await _wait(4)
	_ok(plain.pak_option_value() == "", "pak/a pad with no port reports nothing at all")

	var rumble := _pak(RUMBLE_PAK_SCENE)
	var cpak := _pak(CONTROLLER_PAK_SCENE)
	var tpak := _pak(TRANSFER_PAK_SCENE)
	await _wait(4)

	_ok(port.snap_filter.call(rumble), "pak/the port takes a Rumble Pak")
	_ok(port.snap_filter.call(cpak), "pak/and a Controller Pak")
	_ok(port.snap_filter.call(tpak), "pak/and a Transfer Pak")

	# snap_require alone would take any cable end — every ControllerPlug is in the
	# same group. The pak group is what makes this socket the paks' and nothing
	# else's.
	var cart := CART_SCENE.instantiate() as Node3D
	cart.systemid = "n64"
	add_child(cart)
	_spawned.append(cart)
	await _wait(4)
	_ok(not port.snap_filter.call(cart), "pak/but refuses a cartridge")

	port.pick_up_object(rumble)
	await _wait(6)
	_ok(pad.get_pak() == rumble, "pak/a seated Rumble Pak is the pad's pak")
	_ok(pad.pak_option_value() == "rumble", "pak/and asks the port for rumble")

	port.drop_object()
	await _wait(6)
	_ok(pad.get_pak() == null, "pak/pulling it leaves the port empty")
	_ok(pad.pak_option_value() == "none", "pak/reporting none again")

	port.pick_up_object(cpak)
	await _wait(6)
	_ok(pad.pak_option_value() == "memory", "pak/a Controller Pak asks for memory")
	port.drop_object()
	await _wait(6)

	port.pick_up_object(tpak)
	await _wait(6)
	_ok(pad.pak_option_value() == "transfer", "pak/a Transfer Pak asks for transfer")

	# The Transfer Pak's own bay. A Game Boy cartridge and nothing else.
	var bay := tpak.get_node_or_null("CartridgeBay") as XRToolsSnapZone
	_ok(bay != null, "pak/the Transfer Pak has a cartridge bay")
	if bay != null:
		var gb := CART_SCENE.instantiate() as Node3D
		gb.systemid = "gb"
		add_child(gb)
		_spawned.append(gb)
		var snes := CART_SCENE.instantiate() as Node3D
		snes.systemid = "snes"
		add_child(snes)
		_spawned.append(snes)
		await _wait(4)
		_ok(bay.snap_filter.call(gb), "pak/the bay takes a Game Boy cartridge")
		_ok(not bay.snap_filter.call(snes), "pak/and refuses a Super Famicom one")
		# The Color library's cartridges fit too: Pokemon Gold and Crystal (Color
		# only) are what Stadium 2 reads through this pak.
		var color := await _cart("gbc")
		_ok(bay.snap_filter.call(color), "pak/the bay takes a Game Boy Color cartridge")

		# snap_filter and pick_up_object are BOTH blind to snap_require, so a bay
		# missing it passes every case above and cannot be loaded by hand: no ghost
		# lights, and a ray grab -- which seats through the ghost and nothing else --
		# drops the cartridge on the floor. can_preview is the gate a player meets.
		_ok(bay.can_preview(gb), "pak/a Game Boy cartridge previews in the bay")
		_ok(not bay.can_preview(snes), "pak/a Super Famicom one does not")
		_ok(XRToolsSnapZone.find_preview_zone(gb, bay.global_position, 0.033) == bay,
			"pak/and the bay is the zone a held cartridge finds")

		bay.pick_up_object(gb)
		await _wait(6)
		_ok(tpak.get_cart() == gb, "pak/a seated cartridge is the pak's cartridge")

		# WHICH WAY it seats, and this is about the real accessory rather than
		# about tidiness. A Transfer Pak takes its cartridge FLAT, sliding in
		# across the back of the unit -- Wikipedia describes the back as holding
		# "a receptacle slot for a Game Boy game cartridge to slide in parallel
		# to the back", and the retail copy has you slide the cartridge in
		# before plugging the Pak into the controller. It does NOT swallow the
		# cartridge lengthways in line with its own plug.
		#
		# A cartridge is authored standing up, label on +Z and edge connector
		# at -Y, so seating it flat means a quarter turn: contacts toward the
		# pak's +Z, broad faces up and down.
		var pak_basis: Basis = tpak.global_transform.basis
		var cart_basis: Basis = gb.global_transform.basis
		# The connector is the cartridge's -Y end.
		_ok((-cart_basis.y).dot(pak_basis.z) > 0.9,
			"pak/a seated cartridge goes in contacts-first, from the back")
		# Its broad face is +Z in its own frame, and must end up facing up or
		# down. A half turn leaves it facing sideways and fails here, which is
		# the point: a half turn is its own transpose, so it could never catch a
		# row/column mix-up in the .tscn either.
		_ok(absf(cart_basis.z.dot(pak_basis.y)) > 0.9,
			"pak/and lies flat in the pak rather than standing upright")
		# And WHICH way up: label side OUT, away from the controller, under the
		# real pak's clear cover (RetroXR-models' transfer-pak photos). Flat
		# passes either way up; the bay once had the label facing in.
		_ok(cart_basis.z.dot(-pak_basis.y) > 0.9,
			"pak/with its label facing out of the pak, away from the controller")

		await _check_pak_collision(pad, port, tpak, bay, gb)

	# The decision itself, against both N64 cores' real vocabularies. A pak the
	# running core cannot serve must leave the port alone rather than fit
	# something the player did not ask for.
	const MUPEN := ["none", "memory", "rumble", "transfer"]
	const PARALLEL := ["none", "memory", "rumble", "biosensor"]
	_ok(SystemPorts.decide_pak(MUPEN, "transfer", "memory") == "transfer",
		"pak/mupen64plus takes a Transfer Pak")
	_ok(SystemPorts.decide_pak(PARALLEL, "transfer", "memory") == "",
		"pak/parallel_n64 has no transfer value, so the port is left alone")
	_ok(SystemPorts.decide_pak(PARALLEL, "rumble", "none") == "rumble",
		"pak/but it does take a Rumble Pak")
	_ok(SystemPorts.decide_pak(MUPEN, "memory", "memory") == "",
		"pak/an unchanged value is not rewritten")
	_ok(SystemPorts.decide_pak(MUPEN, "", "memory") == "",
		"pak/a pad with no port never writes the option")
	_ok(SystemPorts.decide_pak([], "rumble", "") == "",
		"pak/nor does a core that has no such option")

	# Where each pak's 32 KiB sits inside the one SAVE_RAM block both N64 cores
	# publish. Written as literals rather than recomputed from the consts: this is
	# a measurement of somebody else's struct, and checking the arithmetic against
	# the same constants it used would pass however wrong they are.
	#
	# A slip here does not error — it writes a perfectly valid pak image over the
	# EEPROM, or over the pak next door.
	_ok(RetroSystem.MEMPAK_BASE_OFFSET == 0x800, "pak/the paks begin after the eeprom")
	_ok(RetroSystem.MEMPAK_SIZE == 0x8000, "pak/and are 32 KiB each")
	var want := [0x00800, 0x08800, 0x10800, 0x18800]
	var offsets_ok := true
	for slot in 4:
		if RetroSystem.MEMPAK_BASE_OFFSET + slot * RetroSystem.MEMPAK_SIZE != want[slot]:
			offsets_ok = false
	_ok(offsets_ok, "pak/so port N starts at 0x800 + N * 0x8000")
	_ok(N64Card.CARD_SIZE == RetroSystem.MEMPAK_SIZE,
		"pak/and a pak image is exactly one port's worth")

	# The round trip a saved room puts a pak through. A Controller Pak is a
	# PLAIN_SCENES row — so the spawn menu can build one from its token — and
	# that branch of _deserialize_object runs BEFORE the type match, which is
	# why the card fields have to be carried across there. Restored without
	# them, the pak reaches _ready with an empty card_id, mints itself a fresh
	# one and reads exactly like a wiped set of notes.
	var sp := ScenePersistence.new()
	var saved := _pak(CONTROLLER_PAK_SCENE) as ControllerPak
	await _wait(4)
	saved.card_id = "PAK_ROUNDTRIP"
	saved.card_label = "ROUNDTRIP"
	var rec: Dictionary = sp.serialize_node(saved, 0, {})
	_ok(str(rec.get("type", "")) == "controller_pak",
		"pak/a saved pak is recorded as a controller_pak")
	_ok(str(rec.get("card_id", "")) == "PAK_ROUNDTRIP",
		"pak/carrying the card id its notes live under")
	var back := sp.deserialize_object(rec) as ControllerPak
	_ok(back != null, "pak/and is rebuilt from that record")
	if back != null:
		_ok(back.card_id == "PAK_ROUNDTRIP",
			"pak/as the same pak, not a freshly minted blank")
		_ok(back.card_label == "ROUNDTRIP", "pak/keeping the label on its face")
		back.free()
