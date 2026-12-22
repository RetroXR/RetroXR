## decor_tests — the bedroom's lamps, boomboxes, plants and clocks (BedroomDecor).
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
	await _lamps()
	await _finger()
	_poses()
	_clocks()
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
	_ok(files.size() == ScenePersistence.BEDROOM_DECOR_IDS.size(), "registry/one scene an id", str(files))
	for id: String in ScenePersistence.BEDROOM_DECOR_IDS:
		_ok(offered.has(id), "registry/%s is on the spawn menu" % id)
		_ok(str(ScenePersistence.PLAIN_SCENES.get(id, "")) == DIR + id + ".tscn", "registry/%s loads its own scene" % id)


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
		var piece := _spawn(id, Vector3(all.size() - 7.0, 0.02, -10))
		all.append(piece)
		_ok(piece.type_id == id, "piece/%s is saved as itself" % id, piece.type_id)
		var solid := AABB()
		var n := 0
		for c in piece.get_children():
			var cs := c as CollisionShape3D
			if cs == null:
				continue
			var size := (cs.shape as BoxShape3D).size
			var box := AABB(cs.position - size * 0.5, size)
			solid = box if n == 0 else solid.merge(box)
			n += 1
		var pointer := piece.get_node("PointerArea") as Node
		var leaves := 1 if id in ["plant_pothos", "plant_snake"] else 0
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
		hit = _aim(base + Vector3(0, 0.0, 1), base)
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
