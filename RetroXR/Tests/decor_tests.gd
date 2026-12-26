## decor_tests — the bedroom's lamps, plants and clocks (BedroomDecor).
##
## Every piece builds from its model's contract, stands on what it is put on, and is taken by its base; a lamp switches
## by its shade (a pointer) and by its own switch (a fingertip), alone among its kind, and comes back from a save as it
## was left; a clock shows the time it is told.
##
##   "$godot" --headless --path RetroXR res://Tests/decor_tests.tscn [-- --only=<group>]
extends "res://Tests/test_suite.gd"

const DIR := "res://Scenes/Objects/decor/"

var _grabber: Node3D = null


## A LampSwitch whose hand is a plain node: headless there is no tracked controller to be active.
class HandledSwitch extends LampSwitch:
	var holding := false
	func _qualified(_ctrl: XRController3D) -> bool:
		return not holding


func _ready() -> void:
	suite_tag = "decor"
	get_tree().create_timer(90.0).timeout.connect(func() -> void: get_tree().quit(1))
	_grabber = Node3D.new()
	add_child(_grabber)
	_registered()
	await _pieces()
	await _corners()
	await _lamps()
	await _finger()
	_poses()
	_clocks()
	await _walls()
	_finish()


func _spawn(id: String, at := Vector3.ZERO) -> BedroomDecor:
	var piece := (load(DIR + id + ".tscn") as PackedScene).instantiate() as BedroomDecor
	piece.position = at
	piece.freeze = true
	add_child(piece)
	return piece


func _registered() -> void:
	var offered := SpawnCatalog.shipped_tab_rows().map(func(r: Array) -> String: return r[1])
	var files := Array(DirAccess.get_files_at(DIR)).filter(func(f: String) -> bool: return f.ends_with(".tscn"))
	# The boomboxes stand among them, on a script of their own (boombox_tests).
	var ids: Array = ScenePersistence.BEDROOM_DECOR_IDS + ScenePersistence.BOOMBOX_IDS
	_ok(files.size() == ids.size(), "registry/one scene an id", str(files))
	for id: String in ids:
		_ok(offered.has(id), "registry/%s is on the spawn menu" % id)
		_ok(str(ScenePersistence.PLAIN_SCENES.get(id, "")) == DIR + id + ".tscn", "registry/%s loads its own scene" % id)


## Nothing solid stands beside a piece's foot where nothing is drawn: a floppy lay on the empty corner of the gooseneck
## lamp's round base (a box round it), 42 mm over the desk, and looked to be floating.
func _corners() -> void:
	for id: String in ScenePersistence.BEDROOM_DECOR_IDS:
		var piece := _spawn(id, Vector3(0, 0, -20))
		if piece.get_node_or_null("WallHanger") != null:
			piece.free()
			continue
		await get_tree().physics_frame
		await get_tree().physics_frame
		var foot := PackedVector2Array()
		for m: MeshInstance3D in (piece.get_node("Model") as ApplianceModel).levels[0].find_children("*", "MeshInstance3D", true, false):
			var to_piece := piece.global_transform.affine_inverse() * m.global_transform
			var tris := to_piece * MeshArraysCache.faces(m.mesh)
			for i in range(0, tris.size() - 2, 3):
				if minf(tris[i].y, minf(tris[i + 1].y, tris[i + 2].y)) < 0.012:
					for k in 3:
						foot.append(Vector2(tris[i + k].x, tris[i + k].z) * 1000.0)
		# In millimeters.
		var outline := Geometry2D.offset_polygon(Geometry2D.convex_hull(foot), 4.0)[0]
		var reach := Rect2()
		for p in outline:
			reach = reach.expand(p)
		var space := piece.get_world_3d().direct_space_state
		var q := PhysicsPointQueryParameters3D.new()
		q.collision_mask = piece.collision_layer
		var air := 0
		var met := 0
		for ix in range(floori(reach.position.x / 4.0), ceili(reach.end.x / 4.0) + 1):
			for iz in range(floori(reach.position.y / 4.0), ceili(reach.end.y / 4.0) + 1):
				var at := Vector2(ix, iz) * 4.0
				q.position = piece.to_global(Vector3(at.x * 0.001, 0.006, at.y * 0.001))
				var solid := space.intersect_point(q).any(func(h: Dictionary) -> bool: return h["collider"] == piece)
				met += 1 if solid else 0
				if solid and not Geometry2D.is_point_in_polygon(at, outline):
					air += 1
		_ok(met > 0 and air == 0, "corner/%s: nothing solid beside its foot" % id, "%d of %d points in the air" % [air, met])
		if id == "lamp_gooseneck":
			var ray := PhysicsRayQueryParameters3D.create(piece.to_global(Vector3(0, 0.1, 0.055)),
				piece.to_global(Vector3(0, -0.01, 0.055)), piece.collision_layer)
			var hit := space.intersect_ray(ray)
			var top := piece.to_local(hit["position"]).y if not hit.is_empty() else -1.0
			_ok(top > 0.02 and top < 0.032, "corner/the gooseneck's base is as low as it is drawn (28 mm)", "%.1f mm" % (top * 1000.0))
		piece.free()


## Built, standing upright where it is dropped, and no part of the drawn piece far from its collision.
func _pieces() -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(40, 1, 4)
	shape.shape = slab
	ground.add_child(shape)
	ground.position = Vector3(0, -0.5, -10)
	add_child(ground)
	var all: Array[BedroomDecor] = []
	for id: String in ScenePersistence.BEDROOM_DECOR_IDS:
		var piece := _spawn(id, Vector3(all.size() * 1.0 - 11.0, 0.02, -10))
		# A piece with a back lies down when it is let go of over a floor: it is hung in _walls.
		if piece.get_node_or_null("WallHanger") == null:
			all.append(piece)
		_ok(piece.type_id == id, "piece/%s is saved as itself" % id, piece.type_id)
		var solid := AABB()
		var n := 0
		for c in piece.get_children():
			var cs := c as CollisionShape3D
			if cs == null:
				continue
			var box := cs.transform * ShapeBounds.aabb(cs.shape)
			solid = box if n == 0 else solid.merge(box)
			n += 1
		var pointer := piece.get_node("PointerArea") as Node
		var leaves := 1 if id in ["plant_pothos", "plant_snake", "plant_rubber"] else 0
		_ok(n > 0 and pointer.get_child_count() == n + leaves,
			"piece/%s has a body, and the laser meets it (and a plant's leaves)" % id, "%d boxes" % n)
		if leaves > 0:
			var hard := 0
			for row: Dictionary in DeckFace.contract(piece.contract_path, "decor_tests")["collision"]:
				hard += 0 if bool(row.get("soft", false)) else 1
			_ok(n == hard, "piece/%s: nothing but a pointer meets its leaves" % id, "%d solid, %d meant" % [n, hard])
			var soft := pointer.get_child(-1) as CollisionShape3D
			var ssize := (soft.shape as BoxShape3D).size
			solid = solid.merge(AABB(soft.position - ssize * 0.5, ssize))
		var drawn := ApplianceModel.node_bounds((piece.get_node("Model") as ApplianceModel).levels[0], piece,
			["Antenna", "Switch"])
		var off := maxf((solid.position - drawn.position).abs()[(solid.position - drawn.position).abs().max_axis_index()],
			(solid.end - drawn.end).abs()[(solid.end - drawn.end).abs().max_axis_index()])
		_ok(off < 0.03, "piece/%s is as big as it is drawn" % id, "off by %.0f mm" % (off * 1000.0))
		if piece.get_node_or_null("WallHanger") != null:
			piece.free()
			continue
		piece.freeze = false
		piece.sleeping = false
	for i in 150:
		await get_tree().physics_frame
	for piece in all:
		_ok(piece.global_basis.y.dot(Vector3.UP) > 0.999 and absf(piece.global_position.y) < 0.004,
			"piece/%s stands where it is put" % piece.type_id, "up %.3f, %.1f mm" % [piece.global_basis.y.y,
			piece.global_position.y * 1000.0])
		piece.free()
	ground.free()


func _aim(from: Vector3, at: Vector3) -> InteractionTarget:
	return InteractionResolver.resolve_desktop(get_viewport().find_world_3d().direct_space_state, from,
		from + (at - from) * 2.0, _grabber)


func _glow_of(piece: BedroomDecor) -> float:
	var shade := (piece.get_node("Model") as ApplianceModel).part("Shade") as MeshInstance3D
	var most := 0.0
	for i in shade.mesh.get_surface_count():
		var mat := shade.get_active_material(i) as BaseMaterial3D
		if mat != null and mat.emission_enabled:
			most = maxf(most, mat.emission_energy_multiplier)
	return most


func _lamps() -> void:
	for id: String in ScenePersistence.BEDROOM_DECOR_IDS:
		if not id.begins_with("lamp_"):
			continue
		var lamp := _spawn(id)
		var other := _spawn(id, Vector3(3, 0, 0))
		await get_tree().physics_frame
		await get_tree().physics_frame
		var sw := lamp.lamp_switch()
		_ok(sw != null and sw.is_on() and _glow_of(lamp) > 0.0, "lamp/%s comes on" % id)
		if sw == null:
			continue
		_ok((lamp.room_light() != null) == BedroomDecor.lights_the_room(), "lamp/%s lights a desktop's room only" % id)
		var light := lamp.room_light()
		if light is SpotLight3D:
			_ok((-light.global_basis.z).y < -0.3, "lamp/%s shines down" % id, str(-light.global_basis.z))
			_ok((light as SpotLight3D).spot_angle < 80.0, "lamp/%s: its cone is a cone" % id,
				"%.0f deg to a side" % (light as SpotLight3D).spot_angle)
		if light != null:
			var own := 0
			for g: GeometryInstance3D in lamp.find_children("*", "GeometryInstance3D", true, false):
				if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and g.layers & light.shadow_caster_mask:
					own += 1
			_ok(own == 0, "lamp/%s: nothing of it stands in its own light" % id, "%d meshes" % own)
		var model := lamp.get_node("Model") as ApplianceModel
		var shade := ApplianceModel.node_bounds(model.part("Shade"), lamp).get_center()
		var hit := _aim(shade + Vector3(0, 0.05, 1), shade)
		_ok(hit.action_node == sw, "lamp/%s: a pointer on the shade is on the switch" % id, str(hit.action_node))
		var base := Vector3(0, 0.012, 0)
		# The globe's button is in the front of its base, which is small: from the side.
		hit = _aim(base + (Vector3.RIGHT if id == "lamp_globe" else Vector3.BACK), base)
		_ok(hit.action_node == lamp, "lamp/%s: a pointer on the base picks it up" % id, str(hit.action_node))
		# Its own switch, seen from in front and above, as someone sitting by it does.
		if id in ["lamp_gooseneck", "lamp_halogen", "lamp_touch"]:
			var part := ApplianceModel.node_bounds(model.part("Switch"), lamp).get_center()
			hit = _aim(part + Vector3(0, 0.5, 0.5), part)
			_ok(hit.action_node == sw, "lamp/%s: a pointer on the switch itself" % id, str(hit.action_node))
		var levels: Array[float] = []
		var beams: Array[float] = []
		for i in sw.steps:
			sw.press("a test")
			levels.append(_glow_of(lamp))
			beams.append(light.light_energy if light != null else 0.0)
		var full: float = levels[-1]
		_ok(levels[0] == 0.0 and full > 0.0, "lamp/%s goes dark, then comes on again" % id, str(levels))
		if id == "lamp_halogen":
			_ok(levels.size() == 3 and levels[1] > 0.0 and levels[1] < full, "lamp/%s has a low between" % id, str(levels))
			if light != null:
				_ok(beams[1] > 0.0 and beams[1] < beams[2], "lamp/%s: and so does its light" % id, str(beams))
		else:
			_ok(levels.size() == 2, "lamp/%s is off or on" % id, str(levels))
		sw.press("a test")
		_ok(_glow_of(other) > 0.0, "lamp/%s: switching one leaves the next one on" % id)
		_ok(light == null or not light.visible, "lamp/%s: the room's light goes with it" % id)
		var sp := ScenePersistence.new()
		var saved: Array = sp._serialize_articulated_controls(lamp)
		sp._restore_articulated_controls(other, saved)
		_ok(saved.size() == 1 and not other.lamp_switch().is_on() and _glow_of(other) == 0.0,
			"lamp/%s comes back off from a save" % id, str(saved))
		lamp.free()
		other.free()


## One press for one touch, none for a hand that has just let go of the lamp by its stand.
func _finger() -> void:
	var sw := HandledSwitch.new()
	var spot: Array[AABB] = [AABB(Vector3(-0.01, -0.01, -0.01), Vector3(0.02, 0.02, 0.02))]
	sw.set_up(spot, spot, 2)
	add_child(sw)
	await get_tree().process_frame
	var hand := XRController3D.new()
	add_child(hand)
	sw._controllers = [hand] as Array[XRController3D]
	var tip_off := PokeTip.tip_of(hand) - hand.global_position
	var touch := func(at: Vector3) -> int:
		hand.global_position = at - tip_off
		await get_tree().process_frame
		sw._process_touch_mode(0.01)
		return sw.step()
	sw.set_process(false)
	_ok(await touch.call(Vector3(0.2, 0, 0)) == 0, "finger/nothing from a hand beside it")
	_ok(await touch.call(Vector3.ZERO) == 1, "finger/a touch switches it")
	_ok(await touch.call(Vector3(0.002, 0, 0)) == 1, "finger/staying on it does not switch it back")
	_ok(await touch.call(Vector3(0.02, 0, 0)) == 1, "finger/nor does trembling at its edge")
	await touch.call(Vector3(0.2, 0, 0))
	_ok(await touch.call(Vector3.ZERO) == 0, "finger/the next touch does")
	await touch.call(Vector3(0.2, 0, 0))
	sw.holding = true
	await touch.call(Vector3(0.2, 0, 0))
	sw.holding = false
	_ok(await touch.call(Vector3.ZERO) == 0, "finger/a hand letting go of the lamp there does not")
	hand.free()
	sw.free()


func _poses() -> void:
	var push := BedroomDecor.switch_pose({"kind": "push", "axis": [-1, 0, 0], "travel_mm": 3}, 1)
	_ok(push.origin.is_equal_approx(Vector3(-0.003, 0, 0)), "pose/a push button is in while on", str(push.origin))
	var slide := BedroomDecor.switch_pose({"kind": "slide", "axis": [1, 0, 0], "positions_mm": [0, 9, 18]}, 2)
	_ok(slide.origin.is_equal_approx(Vector3(0.018, 0, 0)), "pose/a slide goes to its mark", str(slide.origin))
	# The gooseneck's rocker is modeled on, its +X end high: off, that end is the low one.
	var rock := BedroomDecor.switch_pose({"kind": "rocker", "axis": [0, 0, 1], "tilt_deg": 9}, 0)
	_ok((rock.basis * Vector3.RIGHT).y < -0.2, "pose/a rocker's other end is down when off", str(rock.basis.x))
	_ok(BedroomDecor.switch_pose({"kind": "rocker", "axis": [0, 0, 1], "tilt_deg": 9}, 1).is_equal_approx(
		Transform3D.IDENTITY), "pose/and as modeled when on")


## What hangs: on a wall it is let go against, level, by its back, and again from a save; the string glows and lights
## nothing; a poster let go against a frame is the picture in it.
func _walls() -> void:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(12, 6, 0.2)
	shape.shape = slab
	wall.add_child(shape)
	wall.position = Vector3(20, 0, -0.1)
	add_child(wall)
	for id: String in ["string_lights", "frame_small", "frame_wide", "corkboard"]:
		var piece := _spawn(id, Vector3(20, 1, 0.12))
		piece.rotation = Vector3(0.1, 0.12, 0.15)      # as a hand holds it, not square
		await _ticks(3)
		piece.freeze = false
		await _ticks(3)
		_ok(piece.is_stuck() and piece.freeze and piece.get_parent() == wall, "wall/%s hangs where it is let go" % id)
		_ok(piece.global_basis.is_equal_approx(Basis.IDENTITY) and absf(piece.global_position.z - 0.002) < 0.0005,
			"wall/%s is level, its back on the wall" % id, str(piece.global_transform))
		var entry: Dictionary = ScenePersistence.new()._serialize_kind(piece, 1, {})
		_ok(bool(entry.get("stuck", false)), "wall/%s is saved hanging" % id, str(entry))
		var beside := _spawn(id, Vector3(20, 1, 0.8))
		await _ticks(3)
		_ok(not beside.is_stuck() and not ScenePersistence.new()._serialize_kind(beside, 1, {}).has("stuck"),
			"wall/%s, one that is held is not" % id)
		beside.free()
		# Off a beam, held near enough a quarter turn: a quarter turn exactly.
		(piece.get_node("SurfaceStick") as SurfaceStick).peel()
		piece.global_transform = Transform3D(Basis(Vector3.BACK, 1.45), Vector3(20, 1, 1.5))
		piece.freeze = true
		(piece.get_node("SurfaceStick") as SurfaceStick).aim_direction = Vector3.FORWARD
		await _ticks(3)
		piece.freeze = false
		await _ticks(3)
		_ok(piece.is_stuck() and piece.global_basis.y.dot(Vector3.LEFT) > 0.9999, "wall/%s: a beam hangs it a quarter turn round" % id,
			str(piece.global_basis.y))
		var again := (load(DIR + id + ".tscn") as PackedScene).instantiate() as BedroomDecor
		again.stuck_from_save = true
		again.transform = piece.global_transform
		piece.free()
		add_child(again)
		await _ticks(4)
		_ok(again.is_stuck() and again.global_basis.y.dot(Vector3.LEFT) > 0.9999, "wall/%s comes back hanging as it was" % id,
			str(again.global_basis.y))
		if id == "string_lights":
			_ok(again.room_light() == null and _glow_of(again) > 0.0, "wall/the string glows, and lights no room")
			again.lamp_switch().press("a test")
			_ok(_glow_of(again) == 0.0, "wall/its switch puts it out")
		again.free()
	await _pictures()
	await _pinned(wall)
	wall.free()


func _pictures() -> void:
	for turn: float in [0.0, PI * 0.5]:
		var frame := _spawn("frame_wide", Vector3(20, 1, 0.002))
		frame.stuck_from_save = true
		frame.basis = Basis(Vector3.BACK, turn)
		await _ticks(2)
		var poster := (load(ScenePersistence.POSTER_SCENE) as PackedScene).instantiate() as Poster
		poster.image_path = "res://imported-assets/room_layouts/bedroom_90s/90s_bedroom_sun.jpg"
		poster.position = Vector3(20.1, 1.06, 0.1)
		add_child(poster)
		poster.freeze = true
		await _ticks(3)
		poster.freeze = false
		await _ticks(3)
		var tag := "picture/%s frame: a poster" % ("a level" if turn == 0.0 else "an upended")
		var sheet := poster.get_sheet_size()
		var opening := frame.picture_size() if turn == 0.0 else Vector2(frame.picture_size().y, frame.picture_size().x)
		_ok(poster.stick_target() == frame, tag + " is in it", str(poster.stick_target()))
		_ok(poster.global_position.distance_to(frame.picture_pose() * Vector3(0, 0, 0.002)) < 0.0005, tag + " is in its middle",
			str(poster.global_position))
		_ok(sheet.x <= opening.x + 0.0005 and sheet.y <= opening.y + 0.0005
			and (absf(sheet.x - opening.x) < 0.001 or absf(sheet.y - opening.y) < 0.001), tag + " fills it and no more",
			"%s in %s" % [sheet, opening])
		var drawn := ApplianceModel.node_bounds((frame.get_node("Model") as ApplianceModel).levels[0], frame).size
		var inside := Vector2(drawn.x, drawn.y) - Vector2(0.04, 0.04)      # two 20 mm rails
		if turn != 0.0:
			inside = Vector2(inside.y, inside.x)
		_ok(sheet.x > inside.x or sheet.y > inside.y, tag + " goes under the rails the way it fills",
			"%s in %s" % [sheet, inside])
		_ok(poster.global_basis.y.y > 0.999, tag + " is upright", str(poster.global_basis.y))
		# Taken up and hung again with the picture in it, the frame meets the wall and not its own picture.
		(frame.get_node("SurfaceStick") as SurfaceStick).peel(true)
		frame.freeze = true
		frame.global_transform = Transform3D(Basis(Vector3.BACK, turn), Vector3(21, 1.2, 0.2))
		await _ticks(3)
		frame.freeze = false
		await _ticks(3)
		_ok(frame.is_stuck() and frame.stick_host() is StaticBody3D and poster.stick_target() == frame
			and absf(poster.global_position.z - 0.010) < 0.0005, tag + " goes with it to another place on the wall",
			"%s, poster at %s" % [frame.stick_host(), poster.global_position])
		frame.free()


## A Poster let go against the cork is pinned up where it was let go, at its own size, and goes with the board; both come
## back from a save, the picture on the cork and not on the wall behind it.
func _pinned(wall: StaticBody3D) -> void:
	var board := _spawn("corkboard", Vector3(20, 1, 0.002))
	board.stuck_from_save = true
	board.basis = Basis.IDENTITY
	await _ticks(2)
	var cork := 0.009
	var photo := (load(ScenePersistence.POSTER_SCENE) as PackedScene).instantiate() as Poster
	photo.image_path = "res://imported-assets/room_layouts/bedroom_90s/90s_bedroom_sun.jpg"
	photo.size_scale = 0.3
	photo.position = Vector3(20.12, 1.08, 0.1)
	add_child(photo)
	photo.freeze = true
	await _ticks(3)
	photo.freeze = false
	await _ticks(3)
	_ok(photo.stick_target() == board and is_equal_approx(photo.size_scale, 0.3)
		and photo.global_position.distance_to(Vector3(20.12, 1.08, 0.002 + cork + 0.002)) < 0.001,
		"pinned/a picture is pinned to the cork where it is let go, at its own size", "%s on %s" % [photo.global_position,
		photo.stick_target()])
	(board.get_node("SurfaceStick") as SurfaceStick).peel(true)
	board.freeze = true
	board.global_position = Vector3(21, 1.2, 0.2)
	await _ticks(3)
	board.freeze = false
	await _ticks(3)
	_ok(board.stick_host() == wall and photo.stick_target() == board
		and photo.global_position.distance_to(Vector3(21.12, 1.28, 0.013)) < 0.001,
		"pinned/the board hung elsewhere takes it along", str(photo.global_position))
	var sp := ScenePersistence.new()
	var rows: Array = [sp._serialize_kind(board, 1, {}), sp._serialize_kind(photo, 2, {})]
	photo.free()
	board.free()
	var spawned := {}
	var held := {}
	for row: Dictionary in rows:
		sp._spawn_entry(self, row, spawned, {}, held)
	await _ticks(4)
	sp._let_go(held)
	await _ticks(4)
	var back: Array = [spawned[1], spawned[2]]
	_ok((back[0] as BedroomDecor).stick_host() == wall and (back[1] as Poster).stick_target() == back[0],
		"pinned/both come back from a save, the picture on the cork", "%s, %s" % [(back[0] as BedroomDecor).stick_host(),
		(back[1] as Poster).stick_target()])
	# The picture is the board's child now, and goes with it.
	(back[0] as Node).free()


func _ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
	await get_tree().process_frame


func _clocks() -> void:
	for v: Array in [[0, 5, "1205"], [7, 42, " 742"], [12, 0, "1200"], [13, 9, " 109"], [23, 59, "1159"]]:
		_ok(BedroomDecor.digits_for(v[0], v[1]) == v[2], "clock/%02d:%02d" % [v[0], v[1]], BedroomDecor.digits_for(v[0], v[1]))
	for id in ["clock_led_black", "clock_led_wood"]:
		var led := _spawn(id)
		led.time_source = func() -> Dictionary: return {"hour": 21, "minute": 30, "second": 0}
		led.tell_time()
		_ok(led.shown_time() == " 930", "clock/%s shows the time" % id, led.shown_time())
		var stand_in := (led.get_node("Model") as ApplianceModel).part("Display")
		_ok(stand_in != null and not stand_in.visible, "clock/%s: the model's 7:42 is put away" % id)
		led.free()
	var bell := _spawn("clock_twin_bell")
	bell.time_source = func() -> Dictionary: return {"hour": 15, "minute": 15, "second": 30}
	bell.tell_time()
	var model := bell.get_node("Model") as ApplianceModel
	# Seen from in front (+Z), +X is the reader's right: a quarter past points there, half a minute points down.
	_ok((model.part("MinuteHand").basis * Vector3.UP).x > 0.99, "clock/the minute hand is at the quarter",
		str(model.part("MinuteHand").basis.y))
	_ok((model.part("SecondHand").basis * Vector3.UP).y < -0.99, "clock/the second hand is at the half")
	var hour := model.part("HourHand").basis * Vector3.UP
	_ok(hour.x > 0.98 and hour.y < -0.05, "clock/the hour hand is a little past three", str(hour))
	_ok(model.parts("HourHand").size() == 3, "clock/every level has its hands")
	bell.free()
