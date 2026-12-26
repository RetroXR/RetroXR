## Player body self-tests — the body under the view stays on the floor whatever the headset reports. Headless.
##
##     "$godot" --headless --path RetroXR res://Tests/player_body_tests.tscn
##     "$godot" --headless --path RetroXR res://Tests/player_body_tests.tscn -- --only=low
##
## Groups:
##   stand/   the controls: standing, crouching and the Height Offset keep the feet on the floor as before
##   low/     a head lower than the shortest body (a headset taken off and put down on the floor, a desk or a
##            lap, or one reporting a pose at the floor while it is off) does not put the feet under the
##            floor: it did, the body fell through it, and the view with it, for ever (2026-12-07, "whenever I
##            put the headset back on I fall to hell")
##   rescue/  a body that has fallen out of the world anyway is put back where it last stood, and one that has
##            not stood on a floor since the room opened at the spawn, wherever the headset says the head is
extends "res://Tests/test_suite.gd"

var _only := ""
var _rig: Node3D = null
var _origin: XROrigin3D = null
var _camera: XRCamera3D = null
var _body: XRToolsPlayerBody = null
var _floor: StaticBody3D = null


func _ready() -> void:
	suite_tag = "player_body"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[player_body] TIMED OUT")
		get_tree().quit(1))
	await _run()
	_finish()


func _want(group: String) -> bool:
	return _only.is_empty() or _only == group


func _ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _run() -> void:
	_floor = StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8.0, 0.2, 8.0)
	shape.shape = box
	shape.position = Vector3(0.0, -0.1, 0.0)
	_floor.add_child(shape)
	add_child(_floor)
	if _want("stand"):
		await _group_stand()
	if _want("low"):
		await _group_low()
	if _want("rescue"):
		await _group_rescue()


## The player rig's body as Scenes/player_rig.tscn sets it (shortest body 0.4 m, a head pushed away), on an
## origin at the floor, the head 1.6 m up.
func _make_rig(offset: float = 0.0, at := Vector3.ZERO, head := Vector3(0.0, 1.6, 0.0)) -> void:
	_rig = Node3D.new()
	_rig.position = at
	_origin = XROrigin3D.new()
	_rig.add_child(_origin)
	_origin.owner = _rig
	_camera = XRCamera3D.new()
	_camera.position = head
	_origin.add_child(_camera)
	_camera.owner = _rig
	_body = XRToolsPlayerBody.new()
	_body.player_height_min = 0.4
	_body.player_calibrate_height = false
	_body.head_behavior_mode = 0
	_origin.add_child(_body)
	_body.owner = _rig
	add_child(_rig)
	_camera.current = true
	_body.player_height_offset = offset
	# The capsule is made its height at once, as a seat's getting up does: grown from its 1.4 m it hangs and drops
	# the view a few mm, which is not what these cases measure.
	await get_tree().physics_frame
	_body.snap_height()
	await _ticks(60)


func _drop_rig() -> void:
	if _rig != null:
		_rig.free()
	_rig = null


## The lowest the origin went over n ticks.
func _lowest(n: int) -> float:
	var low := INF
	for i in n:
		await get_tree().physics_frame
		low = minf(low, _origin.global_position.y)
	return low


func _group_stand() -> void:
	await _make_rig()
	_ok(absf(_origin.global_position.y) < 0.002 and _body.on_ground,
		"stand: standing, the view is on the floor (origin y %.4f, on ground %s)" % [_origin.global_position.y, _body.on_ground])
	_camera.position.y = 0.6
	var low := await _lowest(60)
	_ok(low > -0.002 and absf(_origin.global_position.y) < 0.002,
		"stand: crouching to 0.6 m keeps the view on the floor (lowest %.4f)" % low)
	_drop_rig()
	# The Height Offset raises the view by standing the feet that far under the origin: the floor lifts it.
	await _make_rig(0.2)
	await _ticks(120)
	_ok(absf(_origin.global_position.y - 0.2) < 0.01,
		"stand: a Height Offset of +0.2 m stands the view 0.2 m up (origin y %.4f)" % _origin.global_position.y)
	_drop_rig()
	# The Options slider goes to +1.0 m: the deepest the feet are ever stood under the floor on purpose.
	for offset: float in [0.5, 1.0]:
		await _make_rig(offset)
		await _ticks(120)
		# xr-tools' tallest body (player_height_max, 2.5 m) caps it: a 1.6 m head goes up 0.8 m, not 1.0.
		var want := minf(offset, _body.player_height_max - 1.6 - _body.player_head_height)
		_ok(absf(_origin.global_position.y - want) < 0.02,
			"stand: a Height Offset of +%.1f m stands the view %.2f m up (origin y %.4f)" % [offset, want, _origin.global_position.y])
		_drop_rig()
	# Options' Apply raises it in one step on a body already standing: on a trimesh floor it went through
	# (2026-12-10). The body now glides to it.
	var box_floor := _floor
	_floor = StaticBody3D.new()
	var tri := CollisionShape3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(8.0, 8.0)
	tri.shape = plane.create_trimesh_shape()
	_floor.add_child(tri)
	add_child(_floor)
	box_floor.process_mode = Node.PROCESS_MODE_DISABLED
	for offset: float in [0.3, 0.8]:
		await _make_rig()
		await _ticks(30)
		_body.player_height_offset = offset
		var lowest := await _lowest(180)
		_ok(lowest > -0.01 and absf(_origin.global_position.y - offset) < 0.02,
			"stand: raising the Height Offset to +%.1f m at once lifts the view off a trimesh floor (lowest %.4f, origin y %.4f)"
				% [offset, lowest, _origin.global_position.y])
		_body.player_height_offset = 0.0
		lowest = await _lowest(180)
		_ok(lowest > -0.01 and absf(_origin.global_position.y) < 0.02,
			"stand: and back to 0 at once lowers it onto the floor (lowest %.4f, origin y %.4f)"
				% [lowest, _origin.global_position.y])
		_drop_rig()
	_floor.free()
	_floor = box_floor
	_floor.process_mode = Node.PROCESS_MODE_INHERIT


func _group_low() -> void:
	# The headset on the floor, on its side, and reporting a pose at the floor or under it.
	for head: float in [0.05, 0.0, -0.3]:
		await _make_rig()
		_camera.position.y = head
		var low := await _lowest(180)
		_camera.position.y = 1.6
		var after := await _lowest(120)
		_ok(low > -0.01 and after > -0.01 and absf(_origin.global_position.y) < 0.01,
			"low: a head at %.2f m for 3 s leaves the feet on the floor (lowest %.3f, then %.3f, back on at %.3f)" % [
			head, low, after, _origin.global_position.y])
		_drop_rig()
	# A tall player who lowered themselves with the Height Offset (-0.4 m) and put the headset on a desk (0.75 m):
	# 0.75 + 0.1 - 0.4 is under the shortest body too.
	await _make_rig(-0.4)
	var start := _origin.global_position.y
	_camera.position.y = 0.75
	var low := await _lowest(180)
	_camera.position.y = 1.6
	var after := await _lowest(120)
	_ok(low > start - 0.01 and after > start - 0.01,
		"low: offset -0.4 m and the headset on a desk keeps the view where it was (start %.3f, lowest %.3f, then %.3f)" % [
		start, low, after])
	_drop_rig()


func _group_rescue() -> void:
	await _make_rig()
	# Walk a little so the last place stood on is not the origin's start, then knock the floor away.
	_origin.global_position = Vector3(1.0, 0.0, -0.5)
	await _ticks(30)
	_floor.process_mode = Node.PROCESS_MODE_DISABLED
	# The floor comes back once the fall is well past it, before the rescue, so there is one to be put back on.
	var fell := 0.0
	for i in 60 * 6:
		await get_tree().physics_frame
		fell = minf(fell, _origin.global_position.y)
		if fell < -25.0 and _floor.process_mode == Node.PROCESS_MODE_DISABLED:
			_floor.process_mode = Node.PROCESS_MODE_INHERIT
		if fell < -25.0 and _origin.global_position.y > -1.0:
			break
	_floor.process_mode = Node.PROCESS_MODE_INHERIT
	await _ticks(30)
	var p := _origin.global_position
	_ok(fell < -XRToolsPlayerBody.FELL_OUT_DISTANCE + 5.0 and absf(p.y) < 0.05 and absf(p.x - 1.0) < 0.3 and absf(p.z + 0.5) < 0.3,
		"rescue: fallen %.1f m out of the world, the player is put back where they last stood (%s)" % [-fell, str(p)])
	_ok(_body.velocity.length() < 1.0, "rescue: and arrives at rest (%s)" % str(_body.velocity))
	_drop_rig()
	await _group_rescue_spawn()


## Waits out a fall and says where it ended: how far down the origin went, and where the body then stands. The
## floor, when it is off, comes back once the fall is well past it.
func _fall_and_land() -> Dictionary:
	var fell := 0.0
	for i in 60 * 8:
		await get_tree().physics_frame
		fell = minf(fell, _origin.global_position.y)
		if fell < -25.0:
			_floor.process_mode = Node.PROCESS_MODE_INHERIT
			if _origin.global_position.y > -1.0:
				break
	_floor.process_mode = Node.PROCESS_MODE_INHERIT
	await _ticks(60)
	return {"fell": -fell, "feet": _body.global_position, "ground": _body.on_ground}


func _stands_at(got: Dictionary, want: Vector3, near: float = 0.05) -> bool:
	return float(got["fell"]) > 25.0 and bool(got["ground"]) and (got["feet"] as Vector3).distance_to(want) < near


func _group_rescue_spawn() -> void:
	# No floor under the player as the room opens: they never stand, so there is no last place to go back to.
	var spawn := Vector3(1.0, 0.0, -0.5)
	_floor.process_mode = Node.PROCESS_MODE_DISABLED
	await _make_rig(0.0, spawn)
	var got := await _fall_and_land()
	_ok(_stands_at(got, spawn), "rescue: a player who never stood on a floor is put back at the spawn (%s)" % str(got))
	# The rig is carried into the next room: its spawn is that room's, not the first one's.
	var next := Vector3(-1.5, 0.0, 2.0)
	_body.enabled = false
	_origin.global_position = next
	_floor.process_mode = Node.PROCESS_MODE_DISABLED
	_body.reset_for_new_world()
	_body.enabled = true
	got = await _fall_and_land()
	_ok(_stands_at(got, next), "rescue: and in the next room at that room's spawn (%s)" % str(got))
	_drop_rig()
	# Tracking that starts with the head 10 m from the origin: over the room's edge, with the floor there all along.
	await _make_rig(0.0, spawn, Vector3(10.0, 1.6, 0.0))
	got = await _fall_and_land()
	_ok(_stands_at(got, spawn), "rescue: a head 10 m from the origin is put over the spawn, not over the edge again (%s)" % str(got))
	_drop_rig()
	# The same jump on a player who stood: back where they stood (or the step the body took after the head).
	await _make_rig(0.0, spawn)
	_ok(_body.on_ground, "rescue: (standing before the head jumps)")
	_camera.position = Vector3(0.0, 1.6, 10.0)
	got = await _fall_and_land()
	_ok(_stands_at(got, spawn, 0.3), "rescue: a head that jumps 10 m away goes back where the player stood (%s)" % str(got))
	_drop_rig()
