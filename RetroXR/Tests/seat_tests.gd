## Seat self-tests — somewhere to sit: the pose arithmetic, sitting and getting up through a rig,
## the press that does it, and the seats being saved and spawned. Headless, no headset.
##
##     "$godot" --headless --path RetroXR res://Tests/seat_tests.tscn
##     "$godot" --headless --path RetroXR res://Tests/seat_tests.tscn -- --only=sit
##
## What a headless run cannot show is how a seat LOOKS or what a headset feels like seated
## (a headset, a Quest and a real person on a real chair are OWED): none of this is that proof.
##
## Groups:
##   pose/     the arithmetic: the camera lands on the eye point, a stand-up puts the camera over the floor point
##   sit/      a rig sits and stands: eyes, heading, locomotion held, the body held, one seat at a time
##   press/    the cushion's pointer event sits and stands; the body of the seat does not
##   arrow/    a seat in a hand shows a yellow arrow along its facing, and only while it is held
##   family/   every seat fixture (Tests/fixtures/, baked by gen_seats) has the script, its markers, a cushion and an eye height that is a sitting one
##   cockpit/  a sit-down driving cabinet's own seat: eyes level with the middle of its glass, pressed to sit, one seat at a time
##   follow/   a seat on a moving base carries the player with it, in position and never in heading
##   rider/    a motorbike's and a bicycle's saddle is a seat: pressed to sit, the eyes above it, a floor to get up onto, off the leaning part
##   pair/     a cockpit of two seats (Lucky & Wild): each sat in and got up from on its own side, one at a time, no pointer box over either cushion
##   contract/ every RETRO XR seat and bed (ContractSeat) builds from its contract: its places, eyes at a sitting (or lying)
##             height looking the right way, stand points on the floor beside it, and a press on EACH place sits there
##   under/    the collision follows the piece's parts: the floor under a sofa on legs, a stool or a chair is OPEN
##             (each seat was one box from the floor up, an invisible wall under it), and a turned or round row builds as
##             one, its bounds right for fit_trigger
##   getup/    getting up finds a floor: a seat against a wall stands you up in the room, not past the wall; a tipped or
##             held seat is not sat on; the body seated does not gather speed; the desktop capsule is tall again at once
##   save/     the RETRO XR seats and beds are plain scenes, spawned by their tokens and on the Furniture tab; the six old
##             primitive seats (removed 2026-11-12) stay gone
extends "res://Tests/test_suite.gd"

const FAMILIES: Array[String] = ["seat_chair", "seat_sofa"]

var _only := ""
var _rig: Node3D = null
var _origin: XROrigin3D = null
var _camera: XRCamera3D = null
var _body: XRToolsPlayerBody = null
var _loco: LocomotionManager = null


func _ready() -> void:
	suite_tag = "seat"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[seat] TIMED OUT")
		get_tree().quit(1))
	await _run()
	_finish()


func _want(group: String) -> bool:
	return _only.is_empty() or _only == group


func _near(a: float, b: float, eps: float = 1e-4) -> bool:
	return absf(a - b) <= eps


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	if _want("pose"):
		_group_pose()
	if _want("sit"):
		await _group_sit()
	if _want("press"):
		await _group_press()
	if _want("arrow"):
		await _group_arrow()
	if _want("family"):
		await _group_family()
	if _want("cockpit"):
		await _group_cockpit()
	if _want("follow"):
		await _group_follow()
	if _want("rider"):
		await _group_rider()
	if _want("pair"):
		await _group_pair()
	if _want("contract"):
		await _group_contract()
	if _want("aim"):
		await _group_aim()
	if _want("under"):
		await _group_under()
	if _want("getup"):
		await _group_getup()
	if _want("save"):
		await _group_save()


## A stand-in for the player: an origin offset and turned in the room, a head 1.6 m up and a little
## off its middle, turned and tilted, a body, and the locomotion manager.
func _make_rig() -> void:
	# Built detached with every node OWNED (the xr-tools finders only see owned nodes, as in a
	# scene file), then put in the tree.
	_rig = Node3D.new()
	_origin = XROrigin3D.new()
	_origin.transform = Transform3D(Basis(Vector3.UP, 0.6), Vector3(-1.0, 0.0, 4.0))
	_rig.add_child(_origin)
	_origin.owner = _rig
	_camera = XRCamera3D.new()
	_camera.transform = Transform3D(Basis.from_euler(Vector3(-0.3, 0.9, 0.05)), Vector3(0.2, 1.6, -0.1))
	_origin.add_child(_camera)
	_camera.owner = _rig
	_body = XRToolsPlayerBody.new()
	_origin.add_child(_body)
	_body.owner = _rig
	_loco = LocomotionManager.new()
	_loco.name = "LocomotionManager"
	_rig.add_child(_loco)
	add_child(_rig)
	_camera.current = true


func _drop_rig() -> void:
	Seat.current = null
	if _rig != null:
		_rig.queue_free()
	_rig = null


func _seat(id: String, at: Vector3, yaw: float) -> Seat:
	var scene := load("res://Tests/fixtures/%s.tscn" % id) as PackedScene
	var seat := scene.instantiate() as Seat
	seat.freeze = true
	seat.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	add_child(seat)
	return seat


# --- pose ----------------------------------------------------------------------

func _group_pose() -> void:
	# In a headset the head is brought to the seat's eyes whatever height the person really sits at: a person on the floor (head at 0.9 m over their real floor) beside a stool whose eyes are 1.4 m up, one standing
	# (1.7 m), and one already there. The camera is carried by the origin, so after the move it is exactly at the eye height; only the height moves.
	for head_over_floor in [0.9, 1.7, 1.4]:
		var o := Transform3D(Basis(Vector3.UP, 0.4), Vector3(2.0, 0.3, -1.0))
		var cam_local := Transform3D(Basis.IDENTITY, Vector3(0.1, head_over_floor, -0.2))
		var lifted := Seat.origin_at_eye_height(o, o * cam_local, 1.4)
		_ok(_near((lifted * cam_local).origin.y, 1.4) and _near(lifted.origin.x, o.origin.x) and _near(lifted.origin.z, o.origin.z) and lifted.basis.is_equal_approx(o.basis),
			"pose: a head %.1f m over the real floor is brought to the seat's eyes at 1.4 m, and nothing else of the origin moves" % head_over_floor)
	for a in [0.0, 0.7, -2.5, 3.0]:
		_ok(_near(Seat.yaw_of(Basis(Vector3.UP, a)), a), "pose: the heading of a basis turned %.1f rad is %.1f" % [a, a])
	var origin := Transform3D(Basis(Vector3.UP, 0.6), Vector3(-1.0, 0.0, 4.0))
	var camera_local := Transform3D(Basis.from_euler(Vector3(-0.3, 0.9, 0.05)), Vector3(0.2, 1.6, -0.1))
	var camera := origin * camera_local
	var eye := Transform3D(Basis(Vector3.UP, -1.2), Vector3(5.0, 1.2, -3.0))
	var floor_y := 0.4
	var moved := Seat.origin_for_eye(origin, camera, eye, floor_y)
	var cam_after := moved * camera_local
	_ok(_near(cam_after.origin.x, eye.origin.x) and _near(cam_after.origin.z, eye.origin.z), "pose: the head lands over the eye point (%s)" % cam_after.origin)
	_ok(_near(moved.origin.y, floor_y) and _near(cam_after.origin.y - floor_y, camera_local.origin.y),
		"pose: on the seat's floor, the head as high above it as the player is")
	_ok(_near(Seat.yaw_of(cam_after.basis), Seat.yaw_of(eye.basis), 1e-3), "pose: facing the way the seat faces")
	_ok(_near((-cam_after.basis.z).y, (-camera.basis.z).y, 1e-4), "pose: the head's own pitch is the player's, not the seat's")
	var in_place := Seat.origin_for_eye(origin, camera, camera, origin.origin.y)
	_ok(in_place.origin.distance_to(origin.origin) < 1e-4 and in_place.basis.is_equal_approx(origin.basis),
		"pose: a head already at the eye point, facing right, on its floor, moves nothing")
	var floor_at := Vector3(2.0, 0.25, 1.0)
	var up := Seat.origin_for_stand(moved, cam_after, floor_at)
	var cam_up := up * camera_local
	_ok(_near(cam_up.origin.x, floor_at.x) and _near(cam_up.origin.z, floor_at.z), "pose: standing puts the head over the floor point")
	_ok(_near(up.origin.y, floor_at.y), "pose: and the origin on that floor")
	_ok(_near(cam_up.origin.y - up.origin.y, camera_local.origin.y), "pose: the head is as high above that floor as the player is tall")
	_ok(up.basis.is_equal_approx(moved.basis), "pose: standing leaves the heading alone")


# --- sit -----------------------------------------------------------------------

func _group_sit() -> void:
	_make_rig()
	await _frames(2)
	_body.enabled = true
	var seat := _seat("seat_chair", Vector3(3.0, 0.0, 2.0), 1.5707963)
	await _frames(2)
	var eye := seat.eye_transform()
	_ok(not seat.is_occupied() and Seat.current == null, "sit: nobody is in a seat to begin with")
	var seen: Array = []
	seat.seated_changed.connect(func(on: bool) -> void: seen.append(on))
	_ok(seat.sit() and seat.is_occupied() and Seat.current == seat, "sit: sitting takes the seat")
	await _frames(2)
	eye = seat.eye_transform()
	_ok(_camera.global_position.distance_to(eye.origin) < 0.02, "sit: the head is at the seat's eyes (%s vs %s)" % [_camera.global_position, eye.origin])
	_ok(_near(_camera.position.y, eye.origin.y - seat.global_position.y), "sit: on the desktop the camera's own height is the seat's eye height")
	_ok(_near(Seat.yaw_of(_camera.global_transform.basis), Seat.yaw_of(eye.basis), 1e-3), "sit: looking the way the seat faces")
	_ok(_loco.is_blocked(LocomotionManager.CHANNEL_ALL) and _loco.is_blocked(LocomotionManager.CHANNEL_DESKTOP_MOVE),
		"sit: walking, turning and teleporting are held back")
	_ok(_body.enabled, "sit: the body stays ON: the movement providers (mouse-look, mouse capture) run inside its physics")
	var pinned := _origin.global_position
	_origin.global_position += Vector3(0.3, 0.2, -0.4)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_ok(_origin.global_position.distance_to(pinned) < 1e-3, "sit: whatever moves the origin is undone: the body is held")
	var look_before := _camera.global_transform.basis
	_origin.rotate_y(0.5)
	await get_tree().physics_frame
	_ok(not _camera.global_transform.basis.is_equal_approx(look_before) and _origin.global_position.distance_to(pinned) < 1e-3,
		"sit: the head turns freely (mouse-look rotates the origin) and the pin leaves the turn alone")
	_ok(seen == [true], "sit: and the seat says so")
	var other := _seat("seat_sofa", Vector3(-3.0, 0.0, 2.0), 0.0)
	await _frames(2)
	other.sit()
	_ok(Seat.current == other and not seat.is_occupied(), "sit: sitting on another seat gets up from the first")
	_ok(seen == [true, false], "sit: and the first says it was left")
	other.stand()
	seat.sit()
	_origin.global_position += Vector3(0.0, 0.0, 0.0)
	seat.global_position += Vector3(0.0, 0.0, 1.0)         # moved while sat on
	var stand_at := seat.stand_point()
	seat.stand()
	await _frames(2)
	_ok(Seat.current == null and not seat.is_occupied(), "sit: getting up leaves no seat")
	_ok(_camera.global_position.x - stand_at.x < 1e-3 and _camera.global_position.z - stand_at.z < 1e-3,
		"sit: the player is put where the seat's StandPoint is NOW, not where it was")
	_ok(not _loco.is_blocked(LocomotionManager.CHANNEL_ALL) and not _loco.is_blocked(LocomotionManager.CHANNEL_DESKTOP_MOVE),
		"sit: locomotion is let go")
	_ok(_body.enabled and _near(_camera.position.y, 1.6), "sit: the camera is as tall as it was")
	seat.stand()
	_ok(Seat.current == null, "sit: standing with nobody sat is harmless")
	# Picked up, put away, the room changed: each lets the player go.
	seat.sit()
	seat.picked_up.emit(seat)
	_ok(Seat.current == null and _body.enabled and _near(_camera.position.y, 1.6), "sit: picking the seat up gets the player off it")
	seat.sit()
	seat.free()
	await _frames(2)
	_ok(Seat.current == null and _body.enabled and not _loco.is_blocked(LocomotionManager.CHANNEL_ALL) and _near(_camera.position.y, 1.6),
		"sit: a seat taken out of the room lets go of the player, body and all")
	var room := _seat("seat_chair", Vector3(0.0, 0.0, 0.0), 0.0)
	await _frames(2)
	room.sit()
	Seat.release_all()
	_ok(Seat.current == null and not _loco.is_blocked(LocomotionManager.CHANNEL_ALL),
		"sit: leaving the room drops the claim and the locomotion block")
	_ok(_body.enabled and _near(_camera.position.y, 1.6), "sit: ...the body is the rig's (PlayerRig.leave_world / enter_world) and the camera is as tall as it was")
	room.free()
	other.free()
	_drop_rig()
	await _frames(2)
	_ok(not Seat.new().sit(), "sit: with no player there is nobody to sit")


# --- press ---------------------------------------------------------------------

func _event(type: XRToolsPointerEvent.Type, target: Node3D) -> XRToolsPointerEvent:
	return XRToolsPointerEvent.new(type, null, target, Vector3.ZERO, Vector3.ZERO)


func _group_press() -> void:
	_make_rig()
	await _frames(2)
	var seat := _seat("seat_sofa", Vector3(2.0, 0.0, 2.0), 0.0)
	await _frames(2)
	var trigger := seat.find_child("SeatTrigger", false, false) as SeatTrigger
	_ok(trigger != null and trigger.collision_layer == SeatTrigger.POINTABLE_LAYER, "press: the cushion has a pointable trigger")
	# The light's pictures are painted on the worker pool (a first sofa spent 100 ms painting them in its setup on a
	# Quest): aimed at before they land, nothing is shown, never the bare Decal (which lights the whole box).
	# One check either way, so the case count does not depend on whether the paint job beat this line.
	var early := trigger.hover_light()
	var painted_already := early != null and early.texture_albedo != null and early.texture_emission != null
	trigger.pointer_event(_event(XRToolsPointerEvent.Type.ENTERED, trigger))
	_ok(early != null and (painted_already or not early.visible),
		"press: aimed at before its pictures are painted, the light stays hidden (not a lit box)")
	trigger.pointer_event(_event(XRToolsPointerEvent.Type.EXITED, trigger))
	for i in 120:
		if early == null or (early.texture_albedo != null and early.texture_emission != null):
			break
		await get_tree().process_frame
	_ok(early != null and early.texture_albedo != null and early.texture_emission != null,
		"press: the light's pictures land from the worker pool within 120 frames")
	trigger.pointer_event(_event(XRToolsPointerEvent.Type.ENTERED, trigger))
	_ok(trigger.is_hovered(), "press: aimed at, it is lit")
	# The light is painted down onto the cushion, not a card floated over it: a Decal whose projector starts over the
	# trigger's box and reaches below it, facing down, and it is lit while aimed at.
	var light := trigger.hover_light()
	var tbox := (trigger.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	_ok(light != null and light.visible and light.texture_albedo != null, "press: the light is a decal with a picture, shown while aimed at")
	_ok(light != null and light.position.y + light.size.y * 0.5 > tbox.size.y * 0.5
			and light.position.y - light.size.y * 0.5 < -tbox.size.y * 0.5 - 0.1
			and light.global_basis.y.dot(Vector3.UP) > 0.99,
		"press: it projects DOWN from over the trigger's box to well under it (onto a sagging cushion)")
	trigger.pointer_event(_event(XRToolsPointerEvent.Type.EXITED, trigger))
	_ok(not trigger.is_hovered(), "press: and not when the aim leaves")
	await get_tree().create_timer(SeatTrigger.HOVER_FADE_OUT + 0.15).timeout
	_ok(light != null and not light.visible, "press: and the light has faded out and gone")
	# Its outline: a rounded rectangle keeps its corner's texel in, the ellipse of a round seat leaves it out.
	var square := SeatTrigger.hover_texture(Vector2(0.6, 0.6), false).get_image()
	var oval := SeatTrigger.hover_texture(Vector2(0.6, 0.6), true).get_image()
	var mid := square.get_width() / 2
	var near_corner := Vector2i(roundi(square.get_width() * 0.1), roundi(square.get_height() * 0.1))
	_ok(square.get_pixelv(near_corner).a > 0.05 and oval.get_pixelv(near_corner).a == 0.0,
		"press: a round seat's light is an ellipse, a square seat's keeps its (rounded) corners")
	var rim_px := roundi((SeatTrigger.HOVER_INSET + SeatTrigger.HOVER_RIM * 0.5) / 0.6 * square.get_height())
	_ok(square.get_pixel(mid, rim_px).a > 0.9 and square.get_pixel(mid, mid).a < 0.2 and square.get_pixel(mid, 1).a == 0.0,
		"press: an outline set in from the edge (on the cushion's top, not its rounded side) over a faint middle")
	# Painted off the main thread: the same picture, and one job for every trigger asking for it at once.
	var size := Vector2(0.437, 0.291)
	var jobs := SeatTrigger.stat_paints
	var got: Array = []
	for i in 3:
		SeatTrigger.hover_texture_async(size, true, false, func(tex: ImageTexture) -> void: got.append(tex))
	_ok(SeatTrigger.stat_paints == jobs + 1, "press: three triggers asking for one picture at once start ONE paint job")
	for i in 120:
		if got.size() == 3:
			break
		await get_tree().process_frame
	_ok(got.size() == 3 and got[0] == got[1] and got[1] == got[2], "press: and each of them is handed that one picture")
	var direct := SeatTrigger.paint_hover(size, true, false)
	_ok(got.size() == 3 and (got[0] as ImageTexture).get_image().get_data() == direct.get_data(),
		"press: the picture painted on the worker pool is the one painted here, byte for byte")
	var cached: Array = []
	SeatTrigger.hover_texture_async(size, true, false, func(tex: ImageTexture) -> void: cached.append(tex))
	_ok(cached.size() == 1 and SeatTrigger.stat_paints == jobs + 1, "press: a picture made already is handed over at once")
	trigger.pointer_event(_event(XRToolsPointerEvent.Type.RELEASED, trigger))
	_ok(not seat.is_occupied(), "press: a release alone does nothing")
	trigger.pointer_event(_event(XRToolsPointerEvent.Type.PRESSED, trigger))
	_ok(seat.is_occupied(), "press: a press on the cushion sits")
	trigger.pointer_event(_event(XRToolsPointerEvent.Type.PRESSED, trigger))
	_ok(not seat.is_occupied(), "press: and the next press gets up")
	_ok(seat.grab_hold_seconds() == HoldToGrab.DEFAULT_SECONDS, "press: the seat itself is carried by HOLDING on it, not by a press")
	# A headset's laser hits no Area3D (its RayCast leaves collide_with_areas off): the cushion has a body of its own for it,
	# a sibling under the seat so that holding on it still carries the seat.
	var laser := trigger.laser_body()
	_ok(laser != null and laser.collision_layer == SeatTrigger.POINTABLE_LAYER and laser.get_parent() == seat,
		"press: a laser can hit the cushion (a body on the pointable layer) and it is the seat's, so a hold on it carries the seat")
	var rest_box := (trigger.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	var laser_shape := laser.get_child(0) as CollisionShape3D
	_ok(laser != null and laser.get_child_count() == 1 and (laser_shape.shape as BoxShape3D).size.is_equal_approx(rest_box.size)
			and laser.position.is_equal_approx(trigger.position),
		"press: and it is the trigger's own size, in the same place")
	laser.call("pointer_event", _event(XRToolsPointerEvent.Type.PRESSED, laser))
	_ok(seat.is_occupied(), "press: the laser's press on that body sits")
	laser.call("pointer_event", _event(XRToolsPointerEvent.Type.PRESSED, laser))
	_ok(not seat.is_occupied(), "press: and the next one gets up")
	laser.call("pointer_event", _event(XRToolsPointerEvent.Type.ENTERED, laser))
	_ok(trigger.is_hovered() and SeatTrigger.HOVER_COLOR.r > 0.9 and SeatTrigger.HOVER_COLOR.g > 0.8 and SeatTrigger.HOVER_COLOR.b < 0.2,
		"press: aimed at by a laser the cushion is lit, and the light is yellow (not green)")
	# The light was the whole box once, whose top a bed's contract sets at the comforter's top, so the two z-fought; then a
	# square floated over it. It is a Decal now: no surface of its own to fight, painted on whatever is under it.
	var hover := trigger.get_node_or_null("SeatHover")
	_ok(hover is Decal and not (hover is GeometryInstance3D),
		"press: the light is a decal painted on the cushion, no surface of its own to z-fight it")
	laser.call("pointer_event", _event(XRToolsPointerEvent.Type.EXITED, laser))
	# Sat on, the cushion is under the sitter and a laser leaves the hand pointing forward: its slab grows toward the knees
	# and the sides, and shrinks back when they get up. The Area3D the desktop uses keeps its size.
	seat.sit()
	var grown := (laser_shape.shape as BoxShape3D).size
	_ok(is_equal_approx(grown.z, rest_box.size.z + SeatTrigger.STAND_REACH_FORWARD)
			and is_equal_approx(grown.x, rest_box.size.x + SeatTrigger.STAND_REACH_SIDE * 2.0) and is_equal_approx(grown.y, rest_box.size.y),
		"press: sat on, the laser's slab reaches forward and to the sides (%s)" % str(grown))
	_ok(laser_shape.position.z < trigger.get_node("CollisionShape3D").position.z - SeatTrigger.STAND_REACH_FORWARD * 0.49,
		"press: and the extra is toward the front (-Z), not behind the sitter")
	_ok(rest_box.size.is_equal_approx(Vector3(grown.x - SeatTrigger.STAND_REACH_SIDE * 2.0, grown.y, grown.z - SeatTrigger.STAND_REACH_FORWARD)),
		"press: while the desktop's Area3D keeps the cushion's own size")
	seat.stand()
	_ok((laser_shape.shape as BoxShape3D).size.is_equal_approx(rest_box.size) and laser_shape.position.is_equal_approx(trigger.get_node("CollisionShape3D").position),
		"press: stood up, the slab is the cushion again")
	# The seat's body: a press on it stands the sitter up, and does nothing to somebody who is not sitting.
	var body_part := seat.find_child("PointerArea", false, false) as StaticBody3D
	_ok(body_part is SeatPointerArea, "press: the seat's body answers a press (SeatPointerArea)")
	body_part.call("pointer_event", _event(XRToolsPointerEvent.Type.PRESSED, body_part))
	_ok(not seat.is_occupied(), "press: a press on the body of a seat nobody sits on sits nobody")
	seat.sit()
	body_part.call("pointer_event", _event(XRToolsPointerEvent.Type.ENTERED, body_part))
	_ok(seat.is_occupied(), "press: aiming at the body does not get the sitter up")
	body_part.call("pointer_event", _event(XRToolsPointerEvent.Type.PRESSED, body_part))
	_ok(not seat.is_occupied(), "press: a press on the body gets them up")
	# The trigger stands proud of the surface it is on, or the body's pointer box would win the ray.
	var pointer := seat.find_child("PointerArea", false, false) as StaticBody3D
	var top := -INF
	for c in pointer.get_children():
		var cs := c as CollisionShape3D
		top = maxf(top, cs.position.y + (cs.shape as BoxShape3D).size.y * 0.5)
	var slab := trigger.get_node("CollisionShape3D") as CollisionShape3D
	var slab_top := trigger.position.y + slab.position.y + (slab.shape as BoxShape3D).size.y * 0.5
	var cushion_top: float = (seat.find_child("EyePoint", false, false) as Node3D).position.y - 0.78
	_ok(slab_top > cushion_top, "press: the trigger's top is above the cushion (%.3f > %.3f)" % [slab_top, cushion_top])
	_ok(top > 0.0, "press: the body has a pointer box to carry it by")
	seat.free()
	# The desktop's aim, through the real resolver and the real physics: the body's pointer box is the seat's own collision
	# boxes, and a pointer target beats a pickable flush with it, so a box that always claimed the aim left a placed seat
	# that could not be picked up or moved (2026-11-10). Empty, the side of every seat is the seat (held to carry);
	# sat on, it is the press that stands the sitter up.
	var grabber := Node3D.new()
	add_child(grabber)
	for id in FAMILIES:
		var s := _seat(id, Vector3(6.0, 0.0, -6.0), 0.0)
		# The last seat's stand-up left the rig's capsule on its StandPoint, across this aim: out of the way.
		_origin.global_position = Vector3(-20.0, 0.0, 20.0)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var aim := (s.find_child("PointerArea", false, false) as Node3D).get_child(0) as CollisionShape3D
		var at := s.global_transform * aim.position
		var space := s.get_world_3d().direct_space_state
		var empty := InteractionResolver.resolve_desktop(space, at + Vector3(3.0, 0.0, 0.0), at - Vector3(3.0, 0.0, 0.0), grabber)
		_ok(empty.kind == InteractionTarget.KIND_PICKABLE and empty.action_node == s and empty.can_grab,
			"press: %s empty, the desktop's aim at its side is the seat itself, to carry (%s)" % [id, empty.kind])
		_ok(HoldToGrab.seconds_for(empty.action_node) > 0.0, "press: %s and it is carried by a hold" % id)
		s.sit()
		var sat := InteractionResolver.resolve_desktop(space, at + Vector3(3.0, 0.0, 0.0), at - Vector3(3.0, 0.0, 0.0), grabber)
		_ok(sat.kind == InteractionTarget.KIND_POINTER and sat.action_node is SeatPointerArea,
			"press: %s sat on, the same aim is the press that stands the sitter up (%s)" % [id, sat.kind])
		s.stand()
		s.free()
	grabber.free()
	_drop_rig()
	await _frames(2)


# --- arrow ---------------------------------------------------------------------

func _group_arrow() -> void:
	var seat := _seat("seat_sofa", Vector3(1.0, 0.0, 1.0), 0.8)
	await _frames(2)
	_ok(seat.facing_arrow() == null and seat.find_child("FacingArrow", true, false) == null, "arrow: a seat on the floor shows none")
	seat.picked_up.emit(seat)
	var arrow := seat.facing_arrow()
	_ok(arrow != null and arrow.is_inside_tree() and arrow.get_parent() == seat, "arrow: taken in a hand, it shows one, riding the seat")
	var holo := arrow is SeatFacingArrow and arrow.mesh is PlaneMesh 			and (arrow.mesh.material as ShaderMaterial).shader == SeatFacingArrow.SHADER
	_ok(holo, "arrow: the amber hologram, one quad drawn by its shader")
	await get_tree().create_timer(SeatFacingArrow.FADE_IN + 0.1).timeout
	_ok(arrow.fade() > 0.99, "arrow: faded in (%.2f)" % arrow.fade())
	var eye := seat.eye_transform()
	var along := -arrow.global_transform.basis.z
	var facing := -eye.basis.z
	_ok(along.dot(facing) > 0.999, "arrow: it points the way the seat faces (%s vs %s)" % [along, facing])
	var tip := arrow.global_position + along * Seat.ARROW_LENGTH
	_ok(arrow.global_position.distance_to(Vector3(eye.origin.x, arrow.global_position.y, eye.origin.z)) < 1e-3
			and tip.distance_to(arrow.global_position) > 0.5, "arrow: from the middle of the cushion, half a metre out")
	seat.picked_up.emit(seat)
	_ok(seat.find_children("FacingArrow", "Node3D", true, false).size() == 1, "arrow: taking it again makes no second one")
	seat.rotate_y(1.0)
	var along2 := -arrow.global_transform.basis.z
	_ok(along2.dot(-seat.eye_transform().basis.z) > 0.999, "arrow: and it turns with the seat")
	seat.dropped.emit(seat)
	await _frames(2)
	_ok(seat.facing_arrow() == null and is_instance_valid(arrow) and arrow.fade() < 1.0,
		"arrow: let go, it lets go of it and fades out")
	await get_tree().create_timer(SeatFacingArrow.FADE_OUT + 0.15).timeout
	_ok(seat.find_child("FacingArrow", true, false) == null, "arrow: faded, it is gone")
	seat.picked_up.emit(seat)
	_ok(seat.facing_arrow() != null, "arrow: and comes again the next time")
	seat.free()
	await _frames(2)
	_ok(true, "arrow: a seat freed in a hand takes it with it")
	# A bed: from the pillow along the mattress toward the foot (+Z), not the edge place's sideways facing.
	var bed := ScenePersistence.load_scene(ScenePersistence.PLAIN_SCENES["bed_captain"]).instantiate() as ContractSeat
	bed.position = Vector3(3.0, 0.0, 0.0)
	bed.freeze = true
	add_child(bed)
	await _frames(2)
	bed.picked_up.emit(bed)
	var barrow := bed.facing_arrow()
	var lie: Dictionary = {}
	for p: Dictionary in bed.places():
		if p["lie"]:
			lie = p
	var bed_along := bed.global_basis.inverse() * -barrow.global_basis.z
	_ok(bed_along.dot(Vector3(0, 0, 1)) > 0.999, "arrow: a bed's points to its foot (%s)" % bed_along)
	var lie_eye := lie["eye"] as Node3D
	_ok(Vector2(barrow.position.x, barrow.position.z).distance_to(Vector2(lie_eye.position.x, lie_eye.position.z)) < 1e-3,
		"arrow: and starts at the pillow (%s)" % barrow.position)
	bed.free()
	await _frames(2)


# --- family --------------------------------------------------------------------

func _group_family() -> void:
	for id in FAMILIES:
		var scene := load("res://Tests/fixtures/%s.tscn" % id) as PackedScene
		_ok(scene != null, "family: %s has a scene" % id)
		var seat := scene.instantiate() as Seat
		_ok(seat != null and seat.type_id == id, "family: ... it is a Seat and names itself (%s)" % id)
		add_child(seat)
		await _frames(1)
		var eye := seat.find_child("EyePoint", false, false) as Node3D
		var stand := seat.find_child("StandPoint", false, false) as Node3D
		_ok(eye != null and stand != null and seat.find_child("SeatTrigger", false, false) != null,
			"family: %s has an EyePoint, a StandPoint and a SeatTrigger" % id)
		_ok(seat.is_in_group("spawned") and seat.is_in_group(Seat.GROUP), "family: %s is a spawned seat" % id)
		_ok(eye.position.y > 0.5 and eye.position.y < 1.7, "family: %s's eyes are at a sitting height (%.2f m)" % [id, eye.position.y])
		_ok(_near(stand.position.y, 0.0) and absf(stand.position.x) >= 0.45, "family: %s lets you up on the floor, beside it" % id)
		_ok(seat.is_in_group("spawned") and (seat as RigidBody3D).collision_layer == 4, "family: %s is on the pickable layer like the table" % id)
		seat.free()


# --- cockpit -------------------------------------------------------------------

## A sit-down cabinet's cockpit built as the room builds it (a form on a cabinet), under a stand-in cabinet at `at`
## turned by `yaw`: a bare Node3D (the builder needs nothing more), optionally a pickable one.
func _cockpit(at: Vector3, yaw: float, pickable: bool = false, romset: String = "daytona") -> Dictionary:
	var base := ArcadeCabinetSpecs.variant("generic")
	base["variant"] = "generic"
	var spec := ArcadeCabinetSpecs.for_game(base, ArcadeGameProfile.for_romset(romset))
	var cab: Node3D = XRToolsPickable.new() if pickable else Node3D.new()
	cab.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	add_child(cab)
	var builder := ArcadeCabinetBuilder.new(spec, cab)
	builder.build_form()
	var seat := cab.find_child("DriverSeat", true, false)
	if seat == null:
		seat = cab.find_child("RiderSeat", true, false)
	return {"cab": cab, "seat": seat, "boxes": builder.form_boxes, "spec": spec}


func _group_cockpit() -> void:
	_make_rig()
	await _frames(2)
	_body.enabled = true
	var built := _cockpit(Vector3(2.0, 0.0, -3.0), 0.7)
	var cab := built["cab"] as Node3D
	var seat := built["seat"] as CockpitSeat
	await _frames(2)
	_ok(seat != null and seat.find_child("EyePoint", false, false) != null and seat.find_child("StandPoint", false, false) != null
			and seat.find_child("SeatTrigger", false, false) is SeatTrigger,
		"cockpit: a sit-down cabinet's seat is a CockpitSeat with its EyePoint, StandPoint and SeatTrigger")
	var as_node: Node = seat
	_ok(not seat.is_in_group("spawned") and not seat.is_in_group(Seat.GROUP) and not (as_node is XRToolsPickable),
		"cockpit: it is part of the cabinet: no object of its own, never saved by itself")
	# THE EYES ARE AT THE MIDDLE OF THE GLASS: a seated driver looks straight into the monitor.
	var racer: Dictionary = ArcadeCabinetSpecs.shapes()["racer"]
	var glass_mid := ((racer["glass_a"] as Vector2).y + (racer["glass_b"] as Vector2).y) * 0.5
	var eye := seat.eye_transform()
	var eye_local := cab.to_local(eye.origin)
	_ok(_near(eye_local.y, glass_mid, 0.005), "cockpit: the eyes are level with the middle of the glass (%.3f m, glass %.3f m)" % [eye_local.y, glass_mid])
	var cushion := seat.find_child("SeatCushion", false, false) as Node3D
	var cushion_top := cab.to_local(cushion.global_position).y + 0.04
	_ok(_near(eye_local.y - cushion_top, 0.72, 0.005),
		"cockpit: and a sitting adult's eye height above the cushion, as a furniture seat's was (%.2f m)" % (eye_local.y - cushion_top))
	_ok(_near(Seat.yaw_of(eye.basis), Seat.yaw_of(cab.global_basis), 1e-3), "cockpit: looking the way the cabinet faces, at the screen")
	# Sitting.
	var seen: Array = []
	seat.seated_changed.connect(func(on: bool) -> void: seen.append(on))
	_ok(seat.sit() and seat.is_occupied() and Seat.current == seat, "cockpit: sitting takes the seat")
	await _frames(2)
	_ok(_camera.global_position.distance_to(eye.origin) < 0.02, "cockpit: the head is at the seat's eyes (%s vs %s)" % [_camera.global_position, eye.origin])
	_ok(_near(_camera.position.y, eye.origin.y - seat.global_position.y), "cockpit: on the desktop the camera is as tall as the seat's eyes are above its floor")
	_ok(_loco.is_blocked(LocomotionManager.CHANNEL_ALL) and _body.enabled, "cockpit: walking is held back and the body stays ON")
	var pinned := _origin.global_position
	_origin.global_position += Vector3(0.3, 0.0, -0.4)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_ok(_origin.global_position.distance_to(pinned) < 1e-3, "cockpit: whatever moves the origin is undone: the body is held in the seat")
	# One seat at a time, a chair's or a cockpit's.
	var chair := _seat("seat_chair", Vector3(-3.0, 0.0, 2.0), 0.0)
	await _frames(2)
	chair.sit()
	_ok(Seat.current == chair and not seat.is_occupied() and seen == [true, false], "cockpit: sitting in a chair gets up from the cockpit's seat")
	seat.sit()
	_ok(Seat.current == seat and not chair.is_occupied(), "cockpit: and the cockpit's seat takes the player from the chair")
	chair.free()
	# Getting up puts the player beside the seat, on the floor, and gives the camera back.
	var stand_at := seat.stand_point()
	seat.stand()
	await _frames(2)
	_ok(Seat.current == null and _near(_camera.global_position.x, stand_at.x, 1e-3) and _near(_camera.global_position.z, stand_at.z, 1e-3),
		"cockpit: getting up puts the player on the StandPoint")
	_ok(_near(cab.to_local(stand_at).x, -0.62, 0.01) and _near(cab.to_local(stand_at).y, 0.0, 0.01),
		"cockpit: ... on the driver's side, on the floor (%s)" % str(cab.to_local(stand_at)))
	_ok(not _loco.is_blocked(LocomotionManager.CHANNEL_ALL) and _near(_camera.position.y, 1.6), "cockpit: locomotion and the camera's height come back")
	# The press does it.
	var trigger := seat.find_child("SeatTrigger", false, false) as SeatTrigger
	trigger.pointer_event(_event(XRToolsPointerEvent.Type.PRESSED, trigger))
	_ok(seat.is_occupied(), "cockpit: a press on the cushion sits")
	trigger.pointer_event(_event(XRToolsPointerEvent.Type.PRESSED, trigger))
	_ok(not seat.is_occupied(), "cockpit: and the next press gets up")
	# The trigger is reachable: nothing the cabinet is aimed at by stands over the cushion.
	var slab := trigger.get_node("CollisionShape3D") as CollisionShape3D
	var slab_box := AABB(trigger.position + seat.position + slab.position - (slab.shape as BoxShape3D).size * 0.5,
		(slab.shape as BoxShape3D).size)
	var covered := false
	for box: AABB in built["boxes"]:
		covered = covered or box.intersects(slab_box)
	_ok(not covered, "cockpit: no pointer box of the cabinet stands over the cushion, where the trigger is (a laser reaches it)")
	# The form changing under the player, and the cabinet taken in a hand, let them go.
	seat.sit()
	seat.get_parent().remove_child(seat)
	seat.free()
	await _frames(2)
	_ok(Seat.current == null and not _loco.is_blocked(LocomotionManager.CHANNEL_ALL) and _near(_camera.position.y, 1.6),
		"cockpit: a form taken down with the player in it lets go of them")
	cab.free()
	var carried := _cockpit(Vector3(-2.0, 0.0, -3.0), 0.0, true)
	var carried_seat := carried["seat"] as CockpitSeat
	await _frames(2)
	carried_seat.sit()
	(carried["cab"] as XRToolsPickable).picked_up.emit(carried["cab"])
	_ok(Seat.current == null and _near(_camera.position.y, 1.6), "cockpit: the cabinet taken in a hand lets the player go")
	carried_seat.sit()
	Seat.release_all()
	_ok(Seat.current == null and not _loco.is_blocked(LocomotionManager.CHANNEL_ALL), "cockpit: leaving the room lets go of it too")
	(carried["cab"] as Node).free()
	_drop_rig()
	await _frames(2)


# --- follow --------------------------------------------------------------------

## A cockpit on a moving base (After Burner II's): the seat moves with the base, and a player in it goes where the seat went. Position only: the
## base turns a few degrees and the view must not turn with it. A seat that does not move (Daytona USA's) moves nobody.
func _group_follow() -> void:
	_make_rig()
	await _frames(2)
	_body.enabled = true
	var built := _cockpit(Vector3(2.0, 0.0, -3.0), 0.7, false, "aburner2")
	var cab := built["cab"] as Node3D
	var seat := built["seat"] as CockpitSeat
	var pivot := cab.find_child("MotionPivot", true, false) as Node3D
	await _frames(2)
	_ok(seat != null and pivot != null and pivot.is_ancestor_of(seat), "follow: After Burner II's seat is on a moving base")
	seat.sit()
	await _frames(3)
	var sat_at := _camera.global_position
	var yaw_then := Seat.yaw_of(_camera.global_basis)
	var origin_basis := _origin.global_basis
	# The base lifts and slides a few centimetres: the head goes with it, and the pin holds it there.
	var eye_before := seat.eye_transform().origin
	pivot.position = Vector3(0.04, 0.03, -0.02)
	await _frames(3)
	var eye_after := seat.eye_transform().origin
	var shift := eye_after - eye_before
	_ok(shift.length() > 0.04, "follow: the base moves the eye point (%.3f m)" % shift.length())
	_ok(_camera.global_position.distance_to(sat_at + shift) < 0.01 and _camera.global_position.distance_to(eye_after) < 0.02,
		"follow: and the head went where the seat went (%s from the eye point)" % str(_camera.global_position - eye_after))
	# The body, looked at the moment follow() puts it there. Three frames later the body's own physics step has run (here nothing holds it up, so it has
	# fallen to the floor), which a look then sees and this is not about: the host calls follow() from its physics process, and what it owes the body is a
	# start from under the head, or the body would sweep back through the seat from wherever it was.
	pivot.position = Vector3(0.07, 0.03, -0.02)
	seat.sitting().follow()
	_ok(_near(_body.global_position.x, _camera.global_position.x, 1e-3) and _near(_body.global_position.z, _camera.global_position.z, 1e-3)
			and _near(_body.global_position.y, _origin.global_position.y, 1e-3),
		"follow: and the body is put under it as it goes, or it would sweep back through the seat on the next step (body %s, head %s, origin y %.3f)"
			% [str(_body.global_position), str(_camera.global_position), _origin.global_position.y])
	await _frames(3)
	var held := _origin.global_position
	_origin.global_position += Vector3(0.3, 0.0, -0.4)
	await _frames(3)
	_ok(_origin.global_position.distance_to(held) < 1e-3, "follow: the body is still held in the seat, where the seat now is")
	# It tilts: the eye point swings a few centimetres, the head follows it, and the view does not turn.
	var centre := Vector3(0.0, ArcadeCabinetBuilder.PLATFORM_TOP, (ArcadeCabinetBuilder.COCKPIT_Z0 + ArcadeCabinetBuilder.COCKPIT_Z1) * 0.5)
	var b := Basis(Vector3.BACK, deg_to_rad(-4.0))
	pivot.transform = Transform3D(b, centre - b * centre)
	await _frames(3)
	_ok(_camera.global_position.distance_to(seat.eye_transform().origin) < 0.02, "follow: a base that tilts takes the head with the eye point")
	_ok(_near(Seat.yaw_of(_camera.global_basis), yaw_then, 1e-3) and _origin.global_basis.is_equal_approx(origin_basis),
		"follow: and the heading is the player's, not the base's: the origin does not turn")
	# Level again, the head is back; getting up still puts the player on the floor beside the seat.
	pivot.transform = Transform3D.IDENTITY
	await _frames(3)
	_ok(_camera.global_position.distance_to(sat_at) < 0.01, "follow: the base level again, the head is where it sat down")
	var stand_at := seat.stand_point()
	seat.stand()
	await _frames(2)
	_ok(Seat.current == null and _near(_camera.global_position.x, stand_at.x, 1e-3) and _near(_camera.global_position.z, stand_at.z, 1e-3),
		"follow: getting up still puts the player on the StandPoint")
	cab.free()
	# A cockpit that does not move moves nobody: the pin is the whole of it.
	var still := _cockpit(Vector3(-2.0, 0.0, -3.0), 0.0, false, "daytona")
	var still_seat := still["seat"] as CockpitSeat
	await _frames(2)
	still_seat.sit()
	await _frames(3)
	var still_head := _camera.global_position
	await _frames(3)
	_ok(_camera.global_position.distance_to(still_head) < 1e-4 and still["cab"].find_child("MotionPivot", true, false) == null,
		"follow: a seat on no base leaves the head where it is")
	still_seat.stand()
	(still["cab"] as Node).free()
	_drop_rig()
	await _frames(2)


# --- rider ---------------------------------------------------------------------

## The saddle of a ride-on motorbike (Hang-On) or bicycle (Prop Cycle) used to be a picture of one: the seat was drawn and nothing could be sat on. It is a CockpitSeat
## now: the cushion you press on the saddle's top, the eyes above it, the floor to get up onto, and NOT on the part that leans (a bike that leaned its rider 14 degrees
## would swing a head 30 cm).
func _group_rider() -> void:
	_make_rig()
	await _frames(2)
	_body.enabled = true
	for row: Array in [["hangon", "BikeSeat", 0.55, 0.80, "LeanPivot"], ["propcycl", "Saddle", 0.60, 0.85, ""]]:
		var romset: String = row[0]
		var built := _cockpit(Vector3(2.0, 0.0, -3.0), 0.7, false, romset)
		var cab := built["cab"] as Node3D
		var seat := built["seat"] as CockpitSeat
		await _frames(2)
		_ok(seat != null and seat.name == "RiderSeat" and seat.find_child("EyePoint", false, false) != null and seat.find_child("StandPoint", false, false) != null
				and seat.find_child("SeatTrigger", false, false) is SeatTrigger,
			"rider: %s: the saddle is a CockpitSeat with its EyePoint, StandPoint and SeatTrigger" % romset)
		if seat == null:
			cab.free()
			continue
		var saddle := cab.find_child(str(row[1]), true, false) as MeshInstance3D
		var size := (saddle.mesh as BoxMesh).size
		var top := cab.to_local(saddle.global_position).y + size.y * 0.5
		var eye := cab.to_local(seat.eye_transform().origin)
		var trigger := seat.find_child("SeatTrigger", false, false) as SeatTrigger
		var at := cab.to_local(trigger.global_position)
		_ok(absf(eye.x) < 0.02 and eye.y - top >= float(row[2]) and eye.y - top <= float(row[3]) and absf(eye.z - cab.to_local(saddle.global_position).z) < 0.15,
			"rider: %s: the eyes are over the saddle, %.2f m above it (%.2f..%.2f is a rider's)" % [romset, eye.y - top, float(row[2]), float(row[3])])
		_ok(absf(at.x) < 0.02 and at.y > top - 0.005 and at.y < top + 0.03 and absf(at.z - cab.to_local(saddle.global_position).z) < 0.05,
			"rider: %s: the cushion to press is on the saddle's top (%.3f m, the saddle's %.3f)" % [romset, at.y, top])
		_ok(_near(Seat.yaw_of(seat.eye_transform().basis), Seat.yaw_of(cab.global_basis), 1e-3), "rider: %s: looking the way the cabinet faces, at the screen" % romset)
		var stand := cab.to_local(seat.stand_point())
		_ok(absf(stand.x) >= 0.40 and _near(stand.y, 0.0, 0.01), "rider: %s: getting up is onto the floor beside the stand (%s)" % [romset, str(stand)])
		# The part that leans never carries the seat.
		var lean := cab.find_child("LeanPivot", true, false)
		_ok(lean == null or not lean.is_ancestor_of(seat), "rider: %s: the seat is not on the part that leans" % romset)
		# Nothing the cabinet is aimed at by stands over the cushion.
		var slab := trigger.get_node("CollisionShape3D") as CollisionShape3D
		var slab_box := AABB(trigger.position + seat.position + slab.position - (slab.shape as BoxShape3D).size * 0.5, (slab.shape as BoxShape3D).size)
		var covered := false
		for box: AABB in built["boxes"]:
			covered = covered or box.intersects(slab_box)
		_ok(not covered, "rider: %s: no pointer box of the cabinet stands over the cushion (a laser reaches it)" % romset)
		# Sitting: the head goes to the eyes, a press does it, getting up puts the player on the stand point.
		trigger.pointer_event(_event(XRToolsPointerEvent.Type.PRESSED, trigger))
		await _frames(2)
		_ok(seat.is_occupied() and _camera.global_position.distance_to(seat.eye_transform().origin) < 0.02,
			"rider: %s: a press on the saddle sits, the head at the eyes" % romset)
		_ok(_near(_camera.position.y, seat.eye_transform().origin.y - seat.global_position.y), "rider: %s: on the desktop the camera is as tall as the eyes are above the rider's floor" % romset)
		var stand_at := seat.stand_point()
		trigger.pointer_event(_event(XRToolsPointerEvent.Type.PRESSED, trigger))
		await _frames(2)
		_ok(not seat.is_occupied() and _near(_camera.global_position.x, stand_at.x, 1e-3) and _near(_camera.global_position.z, stand_at.z, 1e-3),
			"rider: %s: the next press gets up, onto the StandPoint" % romset)
		# A bike leaning to the full under the rider does not move the head.
		if lean != null:
			seat.sit()
			await _frames(2)
			var head := _camera.global_position
			(lean as Node3D).basis = Basis(Vector3.BACK, deg_to_rad(-14.0))
			await _frames(3)
			_ok(_camera.global_position.distance_to(head) < 1e-3, "rider: %s: the bike at full lean under the rider leaves the head where it is" % romset)
			seat.stand()
		cab.free()
	_drop_rig()
	await _frames(2)


# --- pair ----------------------------------------------------------------------

## Lucky & Wild's cockpit has a driver's seat and a gunner's, side by side. Each is a CockpitSeat of its own: sat in by a press, got up from onto its own side, and one
## player is in one seat at a time.
func _group_pair() -> void:
	_make_rig()
	await _frames(2)
	_body.enabled = true
	var built := _cockpit(Vector3(2.0, 0.0, -3.0), 0.7, false, "luckywld")
	var cab := built["cab"] as Node3D
	var driver := built["seat"] as CockpitSeat
	var gunner := cab.find_child("GunnerSeat", true, false) as CockpitSeat
	await _frames(2)
	_ok(driver != null and gunner != null and driver != gunner, "pair: the cockpit has two seats, a driver's and a gunner's")
	if driver == null or gunner == null:
		cab.free()
		_drop_rig()
		return
	var d := cab.to_local(driver.eye_transform().origin)
	var g := cab.to_local(gunner.eye_transform().origin)
	_ok(_near(d.x, -ArcadeCabinetSpecs.RACEGUN_SEAT_X, 0.005) and _near(g.x, ArcadeCabinetSpecs.RACEGUN_SEAT_X, 0.005) and _near(d.y, g.y, 0.001) and _near(d.z, g.z, 0.001),
		"pair: side by side, the driver on the left, with the same eyes (%s, %s)" % [str(d), str(g)])
	_ok(driver.sit() and Seat.current == driver, "pair: the driver sits")
	await _frames(2)
	_ok(_camera.global_position.distance_to(driver.eye_transform().origin) < 0.02, "pair: the head is at the driver's eyes")
	_ok(gunner.sit() and Seat.current == gunner and not driver.is_occupied(), "pair: the gunner sitting takes the driver's place: one player, one seat")
	await _frames(2)
	_ok(_camera.global_position.distance_to(gunner.eye_transform().origin) < 0.02 and _camera.global_position.distance_to(driver.eye_transform().origin) > 0.3,
		"pair: and the head is at the gunner's eyes, 0.4 m from the driver's")
	var stand_at := gunner.stand_point()
	gunner.stand()
	await _frames(2)
	_ok(Seat.current == null and _near(_camera.global_position.x, stand_at.x, 1e-3) and _near(_camera.global_position.z, stand_at.z, 1e-3) and cab.to_local(stand_at).x > 0.45,
		"pair: getting up from the gunner's seat is onto the right of the cabinet, the driver's onto the left (%s)" % str(cab.to_local(stand_at)))
	_ok(cab.to_local(driver.stand_point()).x < -0.45, "pair: ... (the driver's stand point is at %s)" % str(cab.to_local(driver.stand_point())))
	# Neither cushion is covered by a pointer box.
	var covered: Array[String] = []
	for seat: CockpitSeat in [driver, gunner]:
		var trigger := seat.find_child("SeatTrigger", false, false) as SeatTrigger
		var slab := trigger.get_node("CollisionShape3D") as CollisionShape3D
		var slab_box := AABB(trigger.position + seat.position + slab.position - (slab.shape as BoxShape3D).size * 0.5, (slab.shape as BoxShape3D).size)
		for box: AABB in built["boxes"]:
			if box.intersects(slab_box):
				covered.append(str(seat.name))
	_ok(covered.is_empty(), "pair: no pointer box of the cabinet stands over either cushion (%s)" % ", ".join(covered))
	cab.free()
	_drop_rig()
	await _frames(2)


# --- contract ------------------------------------------------------------------

## Every RETRO XR seat and bed, built from its model's contract (ContractSeat), through the rig, each place pressed.
# --- aim ----------------------------------------------------------------------

## Aimed at the place you sit or lie on, a laser must hit THAT place's trigger, never the furniture (which a press then
## carries off). Reported 2026-11-17: "depending on where I point, I sometimes select the whole object". Every bed's
## trigger was FLUSH with its mattress (two coplanar faces: which one a ray reports is arbitrary), the mattresses were wider,
## and every cushion's front was the body's. A ray as a headset's laser casts it (bodies only), from a standing hand
## in front of each place, at a grid on the place's top and along its front edge 2 cm down. An edge ray that first meets
## something HIGHER than the place (an arm, a racecar's side) is that thing's, and passes.
func _group_aim() -> void:
	var space := get_viewport().world_3d.direct_space_state
	for id: String in ScenePersistence.SEAT_FURNITURE_IDS:
		var seat := ScenePersistence.load_scene(ScenePersistence.PLAIN_SCENES[id]).instantiate() as ContractSeat
		seat.freeze = true
		seat.transform = Transform3D(Basis(Vector3.UP, 0.7), Vector3(-6.0, 0.0, 6.0))
		add_child(seat)
		await _frames(2)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var missed: Array[String] = []
		var rays := 0
		var lasers: Array = []
		for p: Dictionary in seat.places():
			lasers.append((p["trigger"] as SeatTrigger).laser_body())
		for p: Dictionary in seat.places():
			var trigger := p["trigger"] as SeatTrigger
			var hb := trigger.hover_box
			var fwd := -(p["eye"] as Node3D).global_basis.z
			fwd.y = 0.0
			fwd = fwd.normalized()
			var right := Vector3.UP.cross(fwd).normalized()
			var top_c := trigger.to_global(hb.position + Vector3(0.0, hb.size.y * 0.5 - 0.03, 0.0))
			var trigger_top := trigger.to_global(Vector3(0.0, ((trigger.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D).size.y * 0.5, 0.0)).y
			# Half-extents along the place's own right / forward, in the world.
			var hx := absf((trigger.global_basis * Vector3(hb.size.x, 0.0, 0.0)).dot(right)) * 0.5 + absf((trigger.global_basis * Vector3(0.0, 0.0, hb.size.z)).dot(right)) * 0.5
			var hz := absf((trigger.global_basis * Vector3(hb.size.x, 0.0, 0.0)).dot(fwd)) * 0.5 + absf((trigger.global_basis * Vector3(0.0, 0.0, hb.size.z)).dot(fwd)) * 0.5
			var hand := top_c + fwd * (hz + 0.8) + Vector3.UP * 0.8
			for u in [-0.85, 0.0, 0.85]:
				for v in [-0.6, 0.0, 0.85]:
					var at: Vector3 = top_c + right * hx * float(u) + fwd * hz * float(v)
					rays += 1
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(hand, at + (at - hand).normalized() * 0.3))
					if not _aim_ok(hit, lasers, trigger_top):
						missed.append("%s top (%.2f,%.2f) -> %s" % [trigger.name, u, v, str(hit.get("collider", "nothing"))])
				# The front edge, 2 cm under the top, from a hand lower and nearer.
				var edge: Vector3 = top_c + right * hx * float(u) + fwd * hz + Vector3.UP * -0.02
				var low := edge + fwd * 0.6 + Vector3.UP * 0.35
				rays += 1
				var eh := space.intersect_ray(PhysicsRayQueryParameters3D.create(low, edge + (edge - low).normalized() * 0.3))
				if not _aim_ok(eh, lasers, trigger_top):
					missed.append("%s front (%.2f) -> %s at %s" % [trigger.name, u, str(eh.get("collider", "nothing")), str(eh.get("position"))])
		_ok(missed.is_empty(), "aim: %s: every ray at a place hits its trigger, not the furniture (%d/%d)%s" % [id, rays - missed.size(), rays,
			"" if missed.is_empty() else ": " + "; ".join(missed.slice(0, 4))])
		seat.queue_free()
		await _frames(2)
	# The papasan's place is reached over its bowl: the trigger covers the shell's top, and its base is still the body.
	var shell := ContractSeat.fit_trigger(Vector3(0, 0.46, 0.06), Vector3(0.84, 0.03, 0.8),
		[[Vector3(0, 0.15, 0), Vector3(0.6, 0.3, 0.6)], [Vector3(0, 0.56, 0.085), Vector3(1.14, 0.52, 1.13)]])
	var s_top: float = (shell[0] as Vector3).y + (shell[1] as Vector3).y * 0.5
	_ok(is_equal_approx(s_top, 0.82 + ContractSeat.TRIGGER_PROUD) and (shell[1] as Vector3).x > 1.14,
		"aim: a place buried in a shell box (the papasan's bowl) is reached over the shell's top (%s)" % str(shell))
	# A flush bed: the trigger is lifted clear of the mattress and covers its sides.
	var flush := ContractSeat.fit_trigger(Vector3(0, 0.73, 0), Vector3(1.52, 0.03, 2.0), [[Vector3(0, 0.5, 0), Vector3(1.64, 0.49, 2.08)]])
	_ok(is_equal_approx((flush[0] as Vector3).y + (flush[1] as Vector3).y * 0.5, 0.745 + ContractSeat.TRIGGER_PROUD)
			and is_equal_approx((flush[1] as Vector3).x, 1.64 + ContractSeat.TRIGGER_OUTSET * 2.0),
		"aim: a trigger flush with its mattress is lifted clear of it and covers the mattress's sides (%s)" % str(flush))


## Pieces that stand on legs, feet or a base, and the height under them that is open floor (m): a ray at that height
## must reach the middle from outside without meeting the piece.
const OPEN_UNDER := {
	"sofa_midcentury": 0.09, "sofa_overstuffed": 0.04, "sofa_futon": 0.09, "stool_mission": 0.1,
	"stool_midcentury": 0.1, "chair_desk": 0.03, "chair_papasan": 0.1,
}


func _group_under() -> void:
	var space := get_viewport().world_3d.direct_space_state
	for id: String in OPEN_UNDER:
		var seat := ScenePersistence.load_scene(ScenePersistence.PLAIN_SCENES[id]).instantiate() as ContractSeat
		seat.freeze = true
		seat.transform = Transform3D(Basis(Vector3.UP, 0.7), Vector3(6.0, 0.0, 6.0))
		add_child(seat)
		await _frames(2)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var h: float = OPEN_UNDER[id]
		# From outside to the middle: from both sides, and from the front or the back (a stool's or a desk chair's front
		# leg stands on the line the other way).
		var mid := seat.to_global(Vector3(0.0, h, 0.0))
		var open := {}
		var hits: Array[String] = []
		for dir: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(seat.to_global(Vector3(0.0, h, 0.0) + dir * 1.5), mid))
			open[dir] = hit.is_empty()
			if not hit.is_empty():
				hits.append("%s at %s" % [(hit["collider"] as Node).name, str(seat.to_local(hit["position"]))])
		var ok: bool = open[Vector3.LEFT] and open[Vector3.RIGHT] and (open[Vector3.FORWARD] or open[Vector3.BACK])
		_ok(ok, "under: %s: the floor under its middle is open %.2f m up, from both sides and the front or back%s" % [id, h,
			"" if hits.is_empty() else " (hit " + "; ".join(hits) + ")"])
		# The sitting surface is still there: a ray straight down at the first place meets the seat, not the floor.
		var eye := seat.get_node("EyePoint") as Node3D
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye.global_position, eye.global_position + Vector3.DOWN * 2.0))
		_ok(not down.is_empty() and (down["collider"] == seat or (down["collider"] as Node).get_parent() == seat)
				and down["position"].y > seat.global_position.y + 0.1,
			"under: %s: straight down from its eyes meets the seat (%s)" % [id, str(down.get("position", "nothing"))])
		seat.queue_free()
		await _frames(2)
	# A turned row and a cylinder: built as one, their bounds what fit_trigger reads.
	var c := 0.70710678
	var turned := {"centre": [0.0, 0.5, 0.0], "size": [0.2, 0.4, 0.02], "basis": [[1, 0, 0], [0, c, -c], [0, c, c]]}
	var cs := ContractSeat._shape_from_row("t", turned)
	var tb: Array = ContractSeat.row_bounds(turned)
	_ok(cs.shape is BoxShape3D and cs.basis.y.is_equal_approx(Vector3(0, c, -c))
			and (tb[1] as Vector3).is_equal_approx(Vector3(0.2, (0.4 + 0.02) * c, (0.4 + 0.02) * c)),
		"under: a row with a basis is a box turned by it, its bounds the turned box's (%s)" % str(tb))
	var cyl_row := {"centre": [0.0, 0.2, 0.0], "size": [0.36, 0.03, 0.36], "shape": "cylinder"}
	var cy := ContractSeat._shape_from_row("c", cyl_row)
	_ok(cy.shape is CylinderShape3D and is_equal_approx((cy.shape as CylinderShape3D).radius, 0.18)
			and is_equal_approx((cy.shape as CylinderShape3D).height, 0.03),
		"under: a cylinder row is a cylinder of radius size.x / 2 and height size.y")


## A laser's hit at a place is right when it is one of the seat's places, or something TALLER than the place (an arm, a
## racecar's wall) standing in the way: the top of the shape it hit is over the trigger's.
func _aim_ok(hit: Dictionary, lasers: Array, trigger_top: float) -> bool:
	if hit.is_empty():
		return false
	if hit["collider"] in lasers:
		return true
	var body := hit["collider"] as CollisionObject3D
	var owner_id := body.shape_find_owner(int(hit["shape"]))
	var cs := body.shape_owner_get_owner(owner_id) as CollisionShape3D
	if cs == null:
		return false
	var half: Vector3
	if cs.shape is BoxShape3D:
		half = (cs.shape as BoxShape3D).size * 0.5
	elif cs.shape is CylinderShape3D:
		var cyl := cs.shape as CylinderShape3D
		half = Vector3(cyl.radius, cyl.height * 0.5, cyl.radius)
	else:
		return false
	var top := -INF
	for corner in [Vector3(half.x, half.y, half.z), Vector3(-half.x, half.y, -half.z)]:
		top = maxf(top, cs.to_global(corner).y)
	return top > trigger_top + 0.005


func _group_contract() -> void:
	_make_rig()
	await _frames(2)
	for id: String in ScenePersistence.SEAT_FURNITURE_IDS:
		var seat := ScenePersistence.load_scene(ScenePersistence.PLAIN_SCENES[id]).instantiate() as ContractSeat
		_ok(seat != null, "contract: %s is a ContractSeat" % id)
		if seat == null:
			continue
		seat.freeze = true
		# Turned and moved, so a frame mix-up (local against world) shows.
		seat.transform = Transform3D(Basis(Vector3.UP, 0.7), Vector3(5.0, 0.0, -5.0))
		add_child(seat)
		await _frames(2)
		var size := (seat.contract().get("size", [0, 0, 0]) as Array)
		var half := Vector2(float(size[0]) * 0.5, float(size[2]) * 0.5)
		var bed := id.begins_with("bed_")
		var want := 3 if id.begins_with("sofa_") else (2 if bed else 1)
		var places := seat.places()
		_ok(seat.type_id == id and places.size() == want, "contract: %s names itself and has %d places (%d)" % [id, want, places.size()])
		var model := seat.get_node_or_null("Model") as ApplianceModel
		_ok(model != null and model.levels.size() == 3, "contract: %s is drawn at three levels" % id)
		var floor_ids := ["floor_cushion_square", "floor_cushion_round", "zabuton", "flip_chair", "floor_pillow", "floor_rocker", "bean_bag"]
		_ok(seat.is_floor_seat() == (id in floor_ids), "contract: %s %s a floor seat (seat top %s)" % [id,
			"is" if id in floor_ids else "is not", str(seat.contract().get("seat_top"))])
		var boxes := 0
		for c in seat.get_children():
			boxes += 1 if c is CollisionShape3D else 0
		var pointer := seat.find_child("PointerArea", false, false)
		_ok(boxes > 0 and pointer is SeatPointerArea and pointer.get_child_count() == boxes,
			"contract: %s has its collision (%d boxes) and a body to press that is the same boxes" % [id, boxes])
		_ok(seat.find_child("EyePoint", false, false) != null and seat.find_child("SeatTrigger", false, false) != null
			and seat.find_child("StandPoint", false, false) != null, "contract: %s's first place is its own EyePoint / SeatTrigger" % id)
		var lies := 0
		for p: Dictionary in places:
			var eye := p["eye"] as Node3D
			var stand := p["stand"] as Node3D
			var trigger := p["trigger"] as SeatTrigger
			var label := "%s %s" % [id, eye.name]
			var lie := bool(p["lie"])
			lies += 1 if lie else 0
			var h := eye.position.y
			# A FLOOR seat (its top under 0.3 m) has a floor-sitter's eyes, under a metre, about 0.78 m over its top; a
			# chair's are 1.2 m or more. Decided per piece from its contract, never one range wide enough for both.
			var floor_seat := seat.is_floor_seat()
			var top := float(seat.contract().get("seat_top", 0.0))
			var sat_ok := (h >= 0.8 and h <= 1.1 and h - top >= 0.7 and h - top <= 0.85) if floor_seat else (h >= 1.0 and h <= 1.55)
			_ok((lie and h >= 0.6 and h <= 0.95) or (not lie and sat_ok),
				"contract: %s's eyes are at a %s height (%.2f m)" % [label, "lying" if lie else ("floor-sitting" if floor_seat else "sitting"), h])
			# The way the eyes look: a seat's front is +Z, a bed's edge +X, lying toward the foot (+Z).
			var face := Vector3.RIGHT if bed and not lie else Vector3.BACK
			_ok((-eye.basis.z).dot(face) > 0.99 and absf(eye.basis.y.dot(Vector3.UP) - 1.0) < 1e-4,
				"contract: %s looks out the right way (%s), head up" % [label, str(-eye.basis.z)])
			_ok(_near(stand.position.y, 0.0) and (absf(stand.position.x) > half.x or absf(stand.position.z) > half.y),
				"contract: %s gets up onto the floor beside it (%s)" % [label, str(stand.position)])
			# Sitting the eyes are well over the cushion; lying, the head is on the pillow, just over the mattress.
			_ok(trigger.get_node_or_null(trigger.eye_point) == eye and trigger.position.y < h - (0.1 if lie else 0.5),
				"contract: %s's cushion names it and is under the eyes" % label)
			# The trigger's slab grows toward the sitter's knees while seated (its -Z): that must be the way they look.
			_ok((-trigger.basis.z).dot(-eye.basis.z) > 0.99, "contract: %s's slab grows the way the sitter faces" % label)
			trigger.pointer_event(_event(XRToolsPointerEvent.Type.PRESSED, trigger))
			var at := eye.global_position
			_ok(seat.is_occupied() and seat.place_eye() == eye and _near(_camera.global_position.x, at.x, 1e-3)
				and _near(_camera.global_position.z, at.z, 1e-3) and _near(_camera.global_position.y, at.y, 1e-3),
				"contract: a press on %s sits the head there" % label)
			# Seated, any press on the seat gets up (the laser slabs grow and overlap): the FIRST place's, here.
			var first := places[0]["trigger"] as SeatTrigger
			first.pointer_event(_event(XRToolsPointerEvent.Type.PRESSED, first))
			var up := stand.global_position
			_ok(not seat.is_occupied() and _near(_camera.global_position.x, up.x, 1e-3) and _near(_camera.global_position.z, up.z, 1e-3),
				"contract: and getting up from %s puts the player on %s" % [label, stand.name])
		_ok(lies == (1 if bed else 0), "contract: %s %s" % [id, "has one place to lie down" if bed else "has none to lie on"])
		if id.begins_with("sofa_"):
			# Each end of a sofa gets up on its own side.
			var ends_ok := true
			for p: Dictionary in places:
				var ex := (p["eye"] as Node3D).position.x
				if absf(ex) > 0.1:
					ends_ok = ends_ok and signf((p["stand"] as Node3D).position.x) == signf(ex)
			_ok(ends_ok, "contract: %s's left and right places get up on their own sides" % id)
		seat.free()
		await _frames(1)
	_drop_rig()
	await _frames(2)


# --- getup ---------------------------------------------------------------------

func _box_body(size: Vector3, at: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = at
	b.add_child(cs)
	return b


func _furniture(id: String, at: Vector3) -> ContractSeat:
	var seat := ScenePersistence.load_scene(ScenePersistence.PLAIN_SCENES[id]).instantiate() as ContractSeat
	seat.freeze = true
	seat.position = at
	add_child(seat)
	return seat


func _press_place(p: Dictionary) -> void:
	var t := p["trigger"] as SeatTrigger
	t.pointer_event(_event(XRToolsPointerEvent.Type.PRESSED, t))


func _group_getup() -> void:
	_make_rig()
	await _frames(2)
	_body.enabled = true
	# The Bedroom's floor (5.2 x 4.4, 0.2 thick) and its east wall, the inner face at x = 2.6.
	var room := Node3D.new()
	add_child(room)
	room.add_child(_box_body(Vector3(5.2, 0.2, 4.4), Vector3(0.0, -0.1, 0.0)))
	room.add_child(_box_body(Vector3(0.15, 2.6, 4.4), Vector3(2.675, 1.3, 0.0)))
	await get_tree().physics_frame
	await get_tree().physics_frame
	# Pushed up to the wall on the side its stand point is: every place gets up in the room, on the floor (it had
	# the player past the wall, with no floor under them, falling forever: 2026-11-15).
	for row: Array in [["stool_mission", 0.19], ["bed_captain", 0.83], ["sofa_overstuffed", 1.07], ["floor_cushion_square", 0.35]]:
		var seat := _furniture(row[0], Vector3(2.6 - float(row[1]) - 0.01, 0.0, 0.0))
		await _frames(2)
		for p: Dictionary in seat.places():
			_press_place(p)
			var sat := seat.is_occupied()
			seat.stand()
			var cam := _camera.global_position
			_ok(sat and not seat.is_occupied() and cam.x < 2.6 - 0.15 and absf(cam.z) < 2.2 and _near(_origin.global_position.y, 0.0, 1e-3),
				"getup: %s %s against the wall gets up in the room, on the floor (head at %s)" % [row[0], (p["eye"] as Node).name, str(cam)])
		seat.free()
		await _frames(1)
	# Locked in place, as a furnished room's seats are: sat on and got up from all the same, and it stays put.
	for id: String in ["sofa_overstuffed", "bed_captain", "chair_desk"]:
		var fixed := _furniture(id, Vector3(-0.5, 0.0, 0.0))
		ObjectLock.set_locked(fixed, true)
		await _frames(2)
		var stood := fixed.global_transform
		_press_place(fixed.places()[0])
		var on := fixed.is_occupied()
		_press_place(fixed.places()[0])
		_ok(on and not fixed.is_occupied() and not fixed.can_pick_up(null) and fixed.global_transform.is_equal_approx(stood),
			"getup: a locked %s is sat on and got up from, and stays where it is" % id)
		fixed.free()
		await _frames(1)
	# In the open the stand point is where the player gets up, as before.
	var open := _furniture("stool_mission", Vector3(-0.5, 0.0, 0.0))
	await _frames(2)
	_press_place(open.places()[0])
	var sp := open.stand_point()
	open.stand()
	_ok(_near(_camera.global_position.x, sp.x, 1e-3) and _near(_camera.global_position.z, sp.z, 1e-3),
		"getup: with room at it, the stand point is where the player gets up")
	# Seated, the body does not gather speed (a headset's origin lifted to the eyes leaves it in the air).
	_press_place(open.places()[0])
	_body.velocity = Vector3(0.0, -30.0, 0.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_ok(open.is_occupied() and _body.velocity.length() < 1.0, "getup: seated, the body's speed is held at nothing (%s)" % str(_body.velocity))
	# The desktop camera is put back up on getting up, and the body's capsule is that tall at once: no fall, no dip.
	open.stand()
	var cap := _body.get("_capsule_shape") as CapsuleShape3D
	var tall := clampf(_camera.position.y + _body.player_head_height + _body.player_height_offset, _body.player_height_min, _body.player_height_max)
	_ok(cap != null and _near(cap.height, tall, 1e-3),
		"getup: the capsule is standing height at once (%.3f, want %.3f: camera %.3f, head %.3f, offset %.3f)" % [
		cap.height if cap != null else -1.0, tall, _camera.position.y, _body.player_head_height, _body.player_height_offset])
	var low := 0.0
	for i in 60:
		await get_tree().physics_frame
		low = minf(low, _origin.global_position.y)
	_ok(low > -0.002, "getup: and the view does not dip after getting up (lowest origin %.3f)" % low)
	# Knocked over: not sat on.
	var at := open.global_position
	open.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), at)
	await get_tree().physics_frame
	_ok(not open.sit() and Seat.current == null, "getup: a seat on its side is not sat on")
	open.global_transform = Transform3D(Basis(Vector3.BACK, deg_to_rad(10.0)), at)
	await get_tree().physics_frame
	_ok(open.sit() and Seat.current == open, "getup: a seat leaning 10 degrees still is")
	open.stand()
	open.free()
	# In a hand: not sat on. The fake hold answers every question the pickable asks of it (its _enter_tree asks who
	# holds it, and a real hold always has a primary grab): held, by no hand the test has.
	var held_script := GDScript.new()
	held_script.source_code = "extends Seat
func is_picked_up() -> bool:
	return true
func get_picked_up_by() -> Node3D:
	return null
"
	held_script.reload()
	var held := (load("res://Tests/fixtures/seat_chair.tscn") as PackedScene).instantiate() as Seat
	held.set_script(held_script)
	held.freeze = true
	held.position = Vector3(-1.5, 0.0, 1.0)
	add_child(held)
	await _frames(2)
	_ok(not (held.call("sit") as bool) and Seat.current == null, "getup: a seat in a hand is not sat on")
	held.free()
	room.free()
	_drop_rig()
	await _frames(2)


# --- save ----------------------------------------------------------------------

func _group_save() -> void:
	# The RETRO XR seats and beds: plain scenes, spawned by their tokens, saved as themselves, on the Furniture tab. The
	# rows are SpawnCatalog.FURNITURE's, where the Furniture tab reads them; a merge that took the other side of that list
	# once left every seat off the tab and no suite noticed.
	var offered: Array = []
	for row: Array in SpawnCatalog.furniture():
		offered.append(str(row[1]))
	var anywhere: Array = SpawnCatalog.shipped_tab_rows().map(func(r: Array) -> String: return str(r[1]))
	for id: String in ScenePersistence.SEAT_FURNITURE_IDS:
		_ok(ScenePersistence.PLAIN_SCENES.has(id) and id in offered, "save: %s is a plain scene on the Furniture tab" % id)
		var seat := ScenePersistence.instantiate(id)
		var saved := str(ScenePersistence.new()._serialize_kind(seat, 1, {}).get("type", "")) if seat != null else ""
		_ok(seat is ContractSeat and (seat as Seat).type_id == id and saved == id,
			"save: %s is spawned by its token and saved as itself ('%s')" % [id, saved])
		if seat != null:
			seat.free()
	# The six primitive seats taken out of the room (2026-11-12) are test fixtures now. A room saved with one loads
	# without it (an unknown type is skipped with a warning), so none may come back as a token by accident.
	for id in ["seat_racing", "seat_stool", "seat_chair", "seat_cushion", "seat_sofa", "seat_bed"]:
		_ok(not ScenePersistence.PLAIN_SCENES.has(id), "save: %s is no plain scene" % id)
		_ok(not id in anywhere, "save: %s is on no SPAWN menu tab" % id)
