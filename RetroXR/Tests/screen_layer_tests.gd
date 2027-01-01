extends "res://Tests/test_suite.gd"
## ScreenLayer without a headset: its sums, which pictures it refuses, who sees what, and
## that a handheld draws itself differently only while it is on a layer. What the headset
## shows is DevTools' and a person's to judge.

const GBA := "res://Scenes/Objects/system_models/game_boy_advance.tscn"


class FakeHost extends Node3D:
	var picture: Texture2D = null
	var on_tv := false

	func get_video_texture() -> Texture2D:
		return picture

	func picture_on_tv() -> bool:
		return on_tv


func _ready() -> void:
	suite_tag = "screen_layer"
	_sums()
	_in_view()
	await _redraws()
	_eyes()
	_corners()
	_masks()
	_setting()
	await _handheld()
	await _fronts()
	await _others()
	_added_light()
	_finish()


func _sums() -> void:
	var per := Vector2(656.0, 656.0)  # a Quest 3's recommended size
	var gba := ScreenLayer.pixels_for(Vector2(0.061, 0.041), 0.45, per, 2.0)
	_ok(absi(gba.x - 178) <= 8 and absi(gba.y - 120) <= 8, "sums/a GBA's picture is twice the room's pixels at 45 cm", str(gba))
	var card := ScreenLayer.pixels_for(Vector2(0.021, 0.021), ScreenLayer.NEAR_CARD, per, 2.0)
	_ok(card.x >= 32 * 4 and card.y >= 32 * 4, "sums/a PocketStation's dots are four pixels each", str(card))
	var even := 1 << (ScreenLayer.COPIES - 1)
	_ok(gba.x % even == 0 and gba.y % even == 0, "sums/every smaller copy is whole pixels", str(gba))
	var held := ScreenLayer.pixels_for(Vector2(0.061, 0.041), ScreenLayer.NEAR_HANDHELD, per, 2.0)
	_ok(held.x >= 240 * 1.5 and held.y >= 160 * 1.5, "sums/a GBA held to the face has more pixels than its game draws", str(held))
	_ok(held.x >> (ScreenLayer.COPIES - 1) <= 61, "sums/and its smallest copy will do from across the room", str(held))
	_eq(ScreenLayer.pixels_for(Vector2(0.122, 0.082), 0.9, per, 2.0), gba, "sums/twice as large and twice as far is the same picture")
	_sums_window()
	_steps()
	_played()
	_eq(ScreenLayer.full_size(LoweredEyes.new()), Vector2(1680, 1760), "sums/Eye Buffer lowered while playing makes no layer larger")
	_ok(ClassDB.class_has_method("OpenXRInterface", "get_recommended_target_size"), "sums/and the engine can be asked")
	var wall := ScreenLayer.pixels_for(Vector2(4.0, 2.0), 1.0, per, 2.0)
	_ok(wall.x <= ScreenLayer.LONGEST_SIDE + 3 and absf(wall.x / float(wall.y) - 2.0) < 0.01, "sums/a huge screen is held to a limit, its shape kept", str(wall))

	var eye := Transform3D.IDENTITY  # looking along -Z
	var size := Vector2(0.4, 0.3)
	var facing := Basis()
	var near := ScreenLayer.looks(eye, Transform3D(facing, Vector3(0, 0, -1)), size)
	var far := ScreenLayer.looks(eye, Transform3D(facing, Vector3(0, 0, -3)), size)
	_ok(near > far * 2.5 and far > 0.0, "looks/a nearer screen looks larger", "%f %f" % [near, far])
	_eq(ScreenLayer.looks(eye, Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -1)), size), 0.0, "looks/the back of a screen is nothing to show")
	var aside := ScreenLayer.looks(eye, Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 1)), size)
	_ok(aside > 0.0 and aside < near, "looks/one behind the player counts for less, not nothing", str(aside))


## A layer has 2 to 2.8 pixels to each of the panel's that its screen covers, near and far, and a player who sways at the
## edge of a step does not get a new one a sway.
func _steps() -> void:
	var near := ScreenLayer.NEAR_SET
	var per := Vector2(758.0, 735.0)  # a Quest 3's recommended eye, and its panel is 943
	var glass := Vector2(0.4, 0.3)
	for away: float in [3.5, 2.5, 1.7, 1.2, 0.95, 0.7, 0.55]:
		var px := ScreenLayer.pixels_at(glass, near, ScreenLayer.steps_for(away, near), per, 2.0, 120)
		var by := px.x / (glass.x / away * 943.0)
		_ok(by > 1.95 and by < 3.0, "steps/at %.2f m it has %.2f pixels to each of the panel's" % [away, by], str(px))
	var edge := near * ScreenLayer.SPARE
	_eq(ScreenLayer.steps_for(edge, near), 0, "steps/one is made for a little nearer than the player is")
	_eq(ScreenLayer.steps_for(0.01, near), ScreenLayer.MOST_STEPS, "steps/an eye on the glass is held to a limit")
	_eq(ScreenLayer.steps_for(edge * 1.05, near, 1), 1, "steps/a sway back past the edge keeps it")
	_eq(ScreenLayer.steps_for(edge * 1.2, near, 1), 0, "steps/a step back does not")
	_eq(ScreenLayer.steps_for(edge * 1.35, near, 4), 0, "steps/and walking off drops every step at once")
	var made: Array = range(ScreenLayer.MOST_STEPS + 1).map(func(n: int) -> Vector2i: return ScreenLayer.pixels_at(glass, near, n, per, 2.0, 120))
	_eq(made[0], ScreenLayer.pixels_for(glass, near, per, 2.0), "steps/none is the size it is offered at")
	_ok(ScreenLayer.outgrown(made[0], made[1]) and ScreenLayer.outgrown(made[1], made[2]), "steps/one step is enough to make it again", str(made))
	_ok(made[-1].x <= ScreenLayer.NEARER_SIDE and made[-1].x > ScreenLayer.NEARER_SIDE * 0.9, "steps/a television's never costs more than its cap", str(made))
	_ok(not ScreenLayer.outgrown(made[-2], made[-1]), "steps/and is not made again for nothing past it", str(made))
	var huge := Vector2(2.0, 1.5)
	_eq(ScreenLayer.pixels_at(huge, near, 3, per, 2.0, 120), ScreenLayer.pixels_for(huge, near, per, 2.0), "steps/one larger than that already gets no smaller")
	# Six meters off, and its shader must still reach every pixel of what it shows.
	var video := StandardMaterial3D.new()
	video.albedo_texture = ImageTexture.create_from_image(Image.create(1920, 1080, false, Image.FORMAT_RGB8))
	var tube := _wearing("res://Shaders/crt_effect_mobile.gdshader")
	_eq(ScreenLayer.least_of(tube), 0, "steps/a dark screen shows no picture")
	tube.set_shader_parameter("source_tex", video.albedo_texture)
	_eq(ScreenLayer.least_of(tube), 480, "steps/a television's shader takes the mean of four a side")
	_eq(ScreenLayer.least_of(video), 960, "steps/one that is not known to, two")
	var small := _wearing("res://Shaders/screen_area.gdshader")
	small.set_shader_parameter("source_tex", video.albedo_texture)
	_eq(ScreenLayer.least_of(small), 640, "steps/a handheld's three")
	var far := ScreenLayer.steps_for(6.0, near)
	var px := ScreenLayer.pixels_at(glass, near, far, per, 2.0, 480)
	_ok(px.x >= 480 and px.x <= 488, "steps/a 1080p video's is as small across a long room as its shader can draw", str(px))
	var dvd := ScreenLayer.pixels_at(glass, near, far, per, 2.0, 180)
	var by := dvd.x / (glass.x / 6.0 * 943.0)
	_ok(by > 1.95 and by < 3.0, "steps/a DVD's is what the panel can show there (%.2f)" % by, str(dvd))
	_eq(ScreenLayer.pixels_at(glass, near, far, per, 2.0, 960), made[0], "steps/none is larger than up close for it")
	_eq(ScreenLayer.pixels_at(glass, near, far, per, 2.0, 0), made[0], "steps/a picture whose size is not known keeps the whole of it")
	for path: String in ScreenLayer.REACH:
		_ok(ResourceLoader.exists(path), "steps/%s is a shader" % path.get_file())


## A game being played keeps the one size however its player leans, and is made again only once they walk off.
func _played() -> void:
	var node := ScreenLayer.new()
	var runs := [true]
	var s := ScreenLayer.Slot.new()
	s.offer = ScreenLayer.Offer.new()
	s.offer.near_m = ScreenLayer.NEAR_CABINET
	node._slots.append(s)
	var at := func(away: float) -> int:
		s.steps = ScreenLayer._steps_from(s, away, s.steps, s.played)
		return s.steps
	var sizes := func() -> Dictionary:
		var out := {}
		for away: float in [0.5, 0.26, 0.36, 0.97, 0.7, 1.4, 0.3, 1.6, 0.5]:
			out[at.call(away)] = true
		return out
	_ok((sizes.call() as Dictionary).size() > 2, "played/a screen that is only on show follows the player")
	s.offer.played = func() -> bool: return runs[0]
	_eq((sizes.call() as Dictionary).keys(), [ScreenLayer.PLAYED_STEPS], "played/a game has the one size however its player leans")
	_ok(node._is_played(s.offer), "played/and is known as the one played at")
	_ok(at.call(3.0) < 0 and not node._is_played(s.offer), "played/until they walk off")
	_ok(at.call(1.7) < 0 and not s.played, "played/nobody that far off plays")
	runs[0] = false
	_ok(at.call(1.2) < ScreenLayer.PLAYED_STEPS and not s.played, "played/nor at a game that stopped")
	# As sharp as the headset can show it, or nearly, from a lean to a meter off (1.6 to 3.2 pixels to each of the panel's).
	var glass := Vector2(0.53, 0.398)
	var px := ScreenLayer.pixels_at(glass, s.offer.near_m, ScreenLayer.PLAYED_STEPS, Vector2(758.0, 735.0), 2.0, 0)
	for away: float in [0.5, 0.7, 1.0]:
		var by := px.x / (glass.x / away * 943.0)
		_ok(by > 1.5 and by < 3.2, "played/at %.1f m it has %.2f pixels to each of the panel's" % [away, by], str(px))
	node.free()


## Which screens the player can see: by the eyes' own views, with a little to spare.
func _in_view() -> void:
	var p := Projection.create_perspective(90.0, 1.0, 0.05, 100.0)
	var views := [[Transform3D(Basis(), Vector3(-0.03, 0, 0)), p], [Transform3D(Basis(), Vector3(0.03, 0, 0)), p]]
	var tv := Vector2(0.4, 0.3)
	_ok(ScreenLayer.in_view(views, Transform3D(Basis(), Vector3(0, 0, -1.2)), tv), "view/a set in front is seen")
	_ok(not ScreenLayer.in_view(views, Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 1.2)), tv), "view/one behind is not")
	_ok(not ScreenLayer.in_view(views, Transform3D(Basis(), Vector3(2.5, 0, -1.2)), tv), "view/nor one well to the side")
	_ok(not ScreenLayer.in_view(views, Transform3D(Basis(), Vector3(0, -2.5, -1.2)), tv), "view/nor one at the feet")
	_ok(ScreenLayer.in_view(views, Transform3D(Basis(), Vector3(1.35, 0, -1.2)), tv), "view/one with an edge in it is")
	_ok(ScreenLayer.in_view(views, Transform3D(Basis(), Vector3(1.6, 0, -1.2)), tv), "view/and one a turn of the head would bring in this frame")
	_ok(ScreenLayer.in_view(views, Transform3D(Basis(), Vector3(0, 0, -0.1)), Vector2(4, 3)), "view/one so near that every corner is out of it is seen")
	_ok(ScreenLayer.in_view([], Transform3D(), tv), "view/with nothing to look through it counts as seen")


## When a layer's picture is drawn again: with its glass, the eye or the time, and never out of sight.
func _redraws() -> void:
	var node := ScreenLayer.new()
	add_child(node)
	node.set_process(false)
	var eye := Camera3D.new()
	add_child(eye)
	var s := ScreenLayer.Slot.new()
	s.offer = ScreenLayer.Offer.new()
	s.size = Vector2(0.4, 0.3)
	s.layer = Node3D.new()
	node.add_child(s.layer)
	s.layer.position = Vector3(0, 0, -1.2)
	var views := [[Transform3D(), Projection.create_perspective(90.0, 1.0, 0.05, 100.0)]]
	var draws := func() -> bool: return node._must_draw(s, eye, views)
	s.drawn = ScreenLayer.SETTLE_FRAMES
	s.layer.position.z = 1.2
	_ok(draws.call(), "redraw/a new layer is drawn wherever it is, or its hole would open on nothing")
	s.drawn += 1
	_ok(not draws.call(), "redraw/then not while it is behind the player")
	s.layer.position.z = -1.2
	_ok(draws.call() and draws.call(), "redraw/a screen that says nothing of its picture is drawn every frame")
	var glass := [1]
	s.offer.stamp = func() -> Variant: return glass[0]
	_ok(draws.call(), "redraw/one that does is drawn once")
	_ok(not draws.call() and not draws.call(), "redraw/and not again while its glass is the same")
	glass[0] = 2
	_ok(draws.call() and not draws.call(), "redraw/a new picture draws it once more")
	eye.position.x = 0.005
	_ok(not draws.call(), "redraw/a head that only sways does not")
	eye.position.x = 0.02
	_ok(draws.call() and not draws.call(), "redraw/one that moves does")
	s.layer.rotation.y = 0.1
	_ok(draws.call() and not draws.call(), "redraw/so does a set that is turned")
	OS.delay_msec(ScreenLayer.REFRESH_MSEC + 5)
	_ok(draws.call() and not draws.call(), "redraw/and the room's light, ten times a second")
	s.layer.position.z = 1.2
	_ok(not draws.call(), "redraw/turned away from, it rests")
	s.layer.position.z = -1.2
	_ok(draws.call(), "redraw/and is drawn the moment it is seen again")
	glass[0] = null
	_ok(draws.call() and draws.call(), "redraw/a glass that never keeps still is drawn every frame")
	glass[0] = 3
	draws.call()
	ScreenLayer.redraw_all = true
	_ok(draws.call(), "redraw/the measuring switch draws every frame")
	ScreenLayer.redraw_all = false
	eye.queue_free()
	node.queue_free()
	await get_tree().process_frame


func _eyes() -> void:
	_ok(ScreenLayer.same_for_both_eyes(StandardMaterial3D.new()), "eyes/a plain material")
	_ok(ScreenLayer.same_for_both_eyes(_wearing("res://Shaders/crt_effect_mobile.gdshader")), "eyes/a television's")
	_ok(not ScreenLayer.same_for_both_eyes(_wearing("res://Shaders/vb_stereo.gdshader")), "eyes/a Virtual Boy's is one for each eye")
	var window := _wearing("res://Shaders/screen_window_mobile.gdshader")
	_ok(ScreenLayer.same_for_both_eyes(window), "eyes/a DS screen")
	window.set_shader_parameter("eye_shift", 0.5)
	_ok(not ScreenLayer.same_for_both_eyes(window), "eyes/a 3DS's upper screen is one for each eye")
	window.set_shader_parameter("stereo_mode", 1)
	_ok(ScreenLayer.same_for_both_eyes(window), "eyes/a 3DS with its depth switched off")


## The player's Screen Eye Buffer: what it does to a layer, and its row's choices.
func _setting() -> void:
	var was: float = QualityManager.screen_buffer_scale
	var per := Vector2(656.0, 656.0)
	var one := ScreenLayer.pixels_for(Vector2(0.4, 0.3), 1.0, per, 1.0)
	var two := ScreenLayer.pixels_for(Vector2(0.4, 0.3), 1.0, per, 2.0)
	_ok(absi(two.x - one.x * 2) <= 4 and absi(two.y - one.y * 2) <= 4, "setting/200% is twice 100% each way", "%s %s" % [one, two])
	var glass := MeshInstance3D.new()
	glass.mesh = QuadMesh.new()
	glass.set_surface_override_material(0, StandardMaterial3D.new())
	add_child(glass)
	var tv := ScreenLayer.Offer.new()
	tv.mesh = glass
	tv.showing = func() -> bool: return true
	QualityManager.screen_buffer_scale = 1.5
	_ok(ScreenLayer._wants(tv), "setting/a screen that is on wants a layer")
	var out := ScreenLayer.Offer.new()
	out.mesh = MeshInstance3D.new()
	out.mesh.mesh = QuadMesh.new()
	out.showing = func() -> bool: return true
	_ok(not ScreenLayer._wants(out), "setting/one that has left the room does not")
	_ok(not ScreenLayer._why_not(out).is_empty(), "setting/and the log can say why")
	out.mesh.free()
	QualityManager.screen_buffer_scale = 0.0
	_ok(not ScreenLayer._wants(tv), "setting/off leaves the screens in the room")
	QualityManager.screen_buffer_scale = was
	glass.queue_free()
	_eq(SpawnMenuGraphicsView._percents([1.0, 1.5, 2.0], 1.5), [["100%", 1.0], ["150%", 1.5], ["200%", 2.0]], "setting/the row's choices")
	_eq(SpawnMenuGraphicsView._percents([1.0, 1.25], 1.229), [["100%", 1.0], ["123%", 1.229], ["125%", 1.25]], "setting/an older saved size keeps a name in the row")
	_eq(SpawnMenuGraphicsView._percents([1.0, 1.5], 0.0).size(), 2, "setting/off is not one of the sizes")


func _corners() -> void:
	_eq(ScreenLayer.corners_of(StandardMaterial3D.new()), Vector3.ZERO, "corners/a flat panel is square")
	var tube := _wearing("res://Shaders/crt_effect_mobile.gdshader")
	_ok(ScreenLayer.corners_of(tube).is_equal_approx(Vector3(0.04, 0.0, 1.0)), "corners/a tube's own default", str(ScreenLayer.corners_of(tube)))
	tube.set_shader_parameter("crt_corner_radius", 0.1)
	tube.set_shader_parameter("crt_curvature", 0.2)
	_ok(ScreenLayer.corners_of(tube).is_equal_approx(Vector3(0.1, 0.2, 1.0)), "corners/as the player set them", str(ScreenLayer.corners_of(tube)))
	tube.set_shader_parameter("crt_enabled", false)
	_eq(ScreenLayer.corners_of(tube), Vector3.ZERO, "corners/square with the tube off, as its shader draws it")
	var names: Array = (load("res://Shaders/screen_layer_hole.gdshader") as Shader).get_shader_uniform_list().map(func(u: Dictionary) -> String: return u["name"])
	_ok(names.has("rounded") and names.has("crt_corner_radius") and names.has("crt_curvature"), "corners/the hole is told all of it", str(names))


func _masks() -> void:
	var cam := Camera3D.new()
	_ok(cam.cull_mask & ScreenLayer.EYE_ONLY == 0, "masks/no other camera sees a hole")
	var eye := ScreenLayer.eye_mask(cam.cull_mask)
	_ok(eye & ScreenCastLight.SCREEN_LAYER == 0 and eye & ScreenLayer.EYE_ONLY != 0 and eye & 1 != 0, "masks/the player sees the hole and not the screen behind it")
	_eq(ScreenLayer.room_mask(eye), cam.cull_mask, "masks/a save's picture sees the screens again")
	_eq(ScreenLayer.room_mask(cam.cull_mask), cam.cull_mask, "masks/and is left alone when no layer is in use")
	cam.free()
	_eq(ScreenLayer.GLASS_PRIORITY, TvDisplay.GLASS_RENDER_PRIORITY, "masks/the hole is drawn when the glass is")
	var glow := ScreenCastLight.new()
	add_child(glow)
	var kept := not ScreenCastLight.screens_on_own_layer() or glow.light_cull_mask & (ScreenCastLight.SCREEN_LAYER | ScreenLayer.EYE_ONLY) == 0
	_ok(kept, "masks/a screen's own glow does not light it")
	glow.queue_free()


func _handheld() -> void:
	var host := FakeHost.new()
	add_child(host)
	var model := (load(GBA) as PackedScene).instantiate() as RetroSystemModelHandheld
	host.add_child(model)
	await get_tree().process_frame
	var screen: MeshInstance3D = model.get("_screen")
	_ok(screen != null, "handheld/the GBA has a screen")
	_ok(not model.call("_screen_showing", screen), "handheld/no layer while it is off")
	host.picture = ImageTexture.create_from_image(Image.create(240, 160, false, Image.FORMAT_RGB8))
	_ok(model.call("_screen_showing", screen), "handheld/one while it plays")
	host.on_tv = true
	_ok(not model.call("_screen_showing", screen), "handheld/none while a television has the picture")
	host.on_tv = false

	model.call("_update_screen")
	_ok(screen.get_surface_override_material(0) is StandardMaterial3D, "handheld/drawn in the room it is point-sampled")
	# On a layer, with no headset to make one: the bookkeeping alone.
	var node := ScreenLayer.new()
	ScreenLayer._node = node
	var offer := ScreenLayer.Offer.new()
	offer.mesh = screen
	offer.layers = 512 | ScreenLayer.EYE_ONLY
	var slot := ScreenLayer.Slot.new()
	slot.offer = offer
	node._slots.append(slot)
	screen.layers = 512
	_ok(ScreenLayer.carries(screen), "handheld/known to be on a layer")
	model.call("_update_screen")
	var mat := screen.get_surface_override_material(0) as ShaderMaterial
	_ok(mat != null and mat.shader.resource_path.contains("screen_area") and mat.get_shader_parameter("source_tex") == host.picture,
		"handheld/on a layer every pixel counts by its area")
	_debug_rows(node, slot, model)
	await _made_again(node, slot, model)
	slot = node._slots[0]
	node._take_down(slot, "the test is over")
	_eq(screen.layers, 512 | ScreenLayer.EYE_ONLY, "handheld/taken down, the player sees the screen itself again")
	model.call("_update_screen")
	_ok(screen.get_surface_override_material(0) is StandardMaterial3D, "handheld/and it is drawn as before")
	ScreenLayer._node = null
	node.free()
	host.queue_free()
	await get_tree().process_frame


## The menu's Debug tab says how large the layer is.
func _debug_rows(node: ScreenLayer, slot: ScreenLayer.Slot, model: RetroSystemModelHandheld) -> void:
	slot.view = SubViewport.new()
	slot.view.size = Vector2i(464, 304)
	slot.density = 2.0
	slot.near = 0.2
	node.add_child(slot.view)
	var machine := FakeMachine.new()
	machine.panel = model
	var rows := SystemDebugReport.screen_rows(machine)
	_eq(rows, [["Screen layer", "464 × 304 (200% at 20 cm)"]], "debug/the menu says what size it is")
	node._slots.clear()
	_eq(SystemDebugReport.screen_rows(machine), [["Screen layer", "none, drawn in the room"]], "debug/and when it has none")
	node._slots.append(slot)
	machine.free()


func _checked(node: ScreenLayer) -> void:
	node._check_holes()
	var until := Time.get_ticks_msec() + 5000
	while node._checking and Time.get_ticks_msec() < until:
		await get_tree().process_frame


## A layer made again at another size takes over only once it has been drawn, so the glass is never empty.
func _made_again(node: ScreenLayer, was: ScreenLayer.Slot, model: RetroSystemModelHandheld) -> void:
	add_child(node)
	node.set_process(false)
	var eye := Camera3D.new()
	add_child(eye)
	var now := ScreenLayer.Slot.new()
	now.offer = was.offer
	now.before = was
	for s: ScreenLayer.Slot in [was, now]:
		if s.view == null:
			s.view = SubViewport.new()
			s.view.size = Vector2i(656, 432)
			node.add_child(s.view)
		s.camera = Camera3D.new()
		s.view.add_child(s.camera)
		s.layer = Node3D.new()
		node.add_child(s.layer)
		s.hole = MeshInstance3D.new()
		s.hole.visible = s == was
		node.add_child(s.hole)
		s.cut = ShaderMaterial.new()
	node._slots.append(now)
	var screen: MeshInstance3D = model.get("_screen")
	var worn := screen.layers
	for i in ScreenLayer.SETTLE_FRAMES - 1:
		node._follow(now, eye, [])
	_ok(node._slots.has(was) and was.hole.visible and not now.hole.visible, "again/the old one is on show until the new one is drawn")
	_ok(ScreenLayer.report(screen).begins_with("464"), "again/which the menu still names")
	was.hole.mesh = BoxMesh.new()
	was.hole.custom_aabb = AABB(Vector3.ONE * -0.5, Vector3.ONE)
	await _checked(node)
	_ok(was.gone_msec == 0, "gone/a hole that is drawn is not reported")
	RenderingServer.instance_set_visible(was.hole.get_instance(), false)
	await _checked(node)
	_ok(was.hole.visible and was.gone_msec > 0, "gone/one hidden at the server is, though its node says visible")
	RenderingServer.instance_set_visible(was.hole.get_instance(), true)
	await _checked(node)
	_ok(was.gone_msec == 0, "gone/and that it is back")
	node._follow(now, eye, [])
	_ok(ScreenLayer.report(screen).begins_with("656"), "again/then it names the new one")
	_ok(node._slots == [now] and now.hole.visible and now.before == null and was.hole.is_queued_for_deletion(), "again/and then gives way")
	_ok(now.offer.layers == (512 | ScreenLayer.EYE_ONLY) and screen.layers == worn, "again/the screen's own layers are still remembered")
	eye.queue_free()
	await get_tree().process_frame


## A headset whose Eye Buffer went from 200% to 125%: its picture is still the larger one.
class LoweredEyes:
	extends RefCounted

	var render_target_size_multiplier := 1.25

	func get_render_target_size() -> Vector2:
		return Vector2(3360, 3520)

	func get_recommended_target_size() -> Vector2:
		return Vector2(2100, 2200)


class FakeMachine:
	extends RetroSystem

	var panel: RetroSystemModel = null

	func get_model() -> RetroSystemModel:
		return panel

	func get_channel_count() -> int:
		return 0


## The offer made for `mesh`, answering whether it would be on a layer now. Off a headset renderer nothing is offered,
## so the rule is asked for as the screens hand it over.
func _shows(mesh: MeshInstance3D, mats: Callable) -> bool:
	return (mats.call() as Array).has(mesh.get_active_material(0))


func _others() -> void:
	_ok(ScreenLayer.outgrown(Vector2i(100, 80), Vector2i(130, 104)) and ScreenLayer.outgrown(Vector2i(130, 104), Vector2i(100, 80)),
		"resized/a glass a third larger or smaller wants a new layer")
	_ok(not ScreenLayer.outgrown(Vector2i(100, 80), Vector2i(112, 90)), "resized/a little more does not")

	var tex := ImageTexture.create_from_image(Image.create(384, 224, false, Image.FORMAT_RGB8))
	var cabinet := (load("res://Scenes/Objects/system_models/arcade_cabinet.tscn") as PackedScene).instantiate() as RetroSystemModel
	add_child(cabinet)
	# Driven by hand: its own frame asks a machine, and here there is none.
	cabinet.set_process(false)
	await get_tree().process_frame
	var found := cabinet.find_children("*", "ArcadeScreenModule", true, false)
	_ok(found.size() == 1, "arcade/the cabinet has a monitor", str(found.size()))
	if found.size() == 1:
		var module := found[0] as ArcadeScreenModule
		var glass := module.get_screen()
		_ok(not _shows(glass, module._picture_materials), "arcade/no layer while the tube is dark")
		module.present(tex, false, false, 0.0)
		_ok(_shows(glass, module._picture_materials), "arcade/one while the board plays")
		_ok(ScreenLayer.same_for_both_eyes(glass.get_active_material(0)), "arcade/its tube is the same for both eyes")
		module.present(tex, false, true, 0.0)
		# A video that only shows the game has one for somebody standing at the cabinet, not from across the room.
		var cam := Camera3D.new()
		add_child(cam)
		cam.current = true
		var middle := glass.global_transform * glass.get_aabb().get_center()
		cam.global_position = middle + Vector3(0, 0, 1.0)
		_ok(_shows(glass, module._picture_materials), "arcade/and while a video shows the game to somebody at it")
		cam.global_position = middle + Vector3(0, 0, 4.0)
		_ok(not _shows(glass, module._picture_materials), "arcade/none for that video from across the room")
		cam.free()
	cabinet.queue_free()

	for row: Array in [["wiiu", "res://Scripts/Objects/controllers/wiiu_gamepad.gd"], ["vmu", "res://Scripts/Objects/peripherals/vmu_card.gd"],
			["pocketstation", "res://Scripts/Objects/peripherals/pocketstation.gd"]]:
		_ok(FileAccess.get_file_as_string(row[1]).contains("ScreenLayer.offer_wearing("), "%s/its screen is offered a layer" % row[0])
	var monitor := FileAccess.get_file_as_string("res://Scripts/Objects/arcade/arcade_screen_module.gd")
	for mesh: String in ["_screen", "wing", "_lens"]:
		_ok(monitor.contains("ScreenLayer.offer_wearing(%s," % mesh), "arcade/%s is offered a layer" % mesh)
	await get_tree().process_frame


## Light added over a screen must leave the hole its layer shows through alone. blend_add adds to the alpha as well, so
## each speck of it was solid there and drawn black over the picture (the Chicago room's snow in front of a TV).
func _added_light() -> void:
	var adds: PackedStringArray = []
	var asked := 0
	for path in _shaders_in("res://Shaders"):
		var code := FileAccess.get_file_as_string(path)
		asked += int(code.contains("render_mode"))
		if RegEx.create_from_string("render_mode[^;]*blend_add").search(code) != null:
			adds.append(path)
	_ok(asked > 50 and adds.is_empty(), "added/no shader fills a screen's hole with the light it adds (%d asked)" % asked, str(adds))
	var glow := FileAccess.get_file_as_string("res://Scripts/Objects/arcade/arcade_panel_glow.gd")
	_ok(glow.contains("render_mode") and RegEx.create_from_string("render_mode[^;]*blend_add").search(glow) == null, "added/nor does the arcade panel's glow")
	for path: String in ["chicago/snow_flakes", "chicago/city_lights", "sun_dust", "cartridge_clear_plastic_surface"]:
		var code := FileAccess.get_file_as_string("res://Shaders/%s.gdshader" % path)
		_ok(code.contains("blend_premul_alpha") and code.contains("ALPHA = 0.0;"), "added/%s adds and covers nothing" % path)


func _shaders_in(dir: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() == "gdshader":
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_shaders_in(dir.path_join(d)))
	return out


## A glass is measured the way it faces, whichever side of its own mesh that is.
func _fronts() -> void:
	for d: Array in [["PlaneMesh", Vector3(0.021, 0.0, 0.03), Vector3.UP], ["QuadMesh", Vector3(0.021, 0.03, 0.0), Vector3.BACK],
			["a side", Vector3(0.0, 0.03, 0.021), Vector3.RIGHT], ["a tube", Vector3(0.35, 0.25, 0.009), Vector3.BACK]]:
		var box := AABB(-(d[1] as Vector3) * 0.5, d[1])
		var turn := ScreenLayer.front(box)
		_ok(turn.z.is_equal_approx(d[2]) and is_equal_approx(turn.determinant(), 1.0), "front/%s faces its own way" % d[0])
		var lies := ScreenLayer.lying(box).size
		_ok(lies.z <= minf(lies.x, lies.y) and lies.z == box.size[box.size.min_axis_index()], "front/and %s is its thin side deep" % d[0])
	var pocket := (load("res://Scenes/Objects/peripherals/pocketstation.tscn") as PackedScene).instantiate() as Node3D
	pocket.set("freeze", true)
	add_child(pocket)
	pocket.rotation = Vector3(0.4, 0.9, 0.2)
	await get_tree().process_frame
	var screen := pocket.get("_screen") as MeshInstance3D
	var glass := ScreenLayer._front_of(screen)
	var size := ScreenLayer._size_of(glass, ScreenLayer.lying(screen.mesh.get_aabb()))
	_ok(size.distance_to(Vector2(0.021, 0.021)) < 0.0005, "front/the PocketStation's screen is 21 mm square (%.1f x %.1f)" % [size.x * 1000.0, size.y * 1000.0])
	_ok(glass.basis.z.normalized().dot(screen.global_basis.y.normalized()) > 0.999, "front/and faces out of its lid")
	pocket.queue_free()
	_leaning()


## An arcade cabinet's tube leans in its own mesh, bulging: the layer must lie on it, not along its box.
func _leaning() -> void:
	for lean: float in [0.0, 19.0, 42.0, 60.0]:
		var glass := MeshInstance3D.new()
		glass.mesh = _tube(Vector2(0.5, 0.375), 0.012, Basis(Vector3.RIGHT, -deg_to_rad(lean)))
		add_child(glass)
		glass.rotation = Vector3(0.0, 0.7, 0.0)
		var out := glass.global_basis * (Basis(Vector3.RIGHT, -deg_to_rad(lean)) * Vector3.BACK)
		var turned := ScreenLayer._front_of(glass)
		var box: AABB = ScreenLayer.glass_of(glass.mesh)[1]
		var size := ScreenLayer._size_of(turned, box)
		_ok(rad_to_deg(turned.basis.z.angle_to(out)) < 0.6, "lean/a tube leaning %d degrees is faced squarely" % lean, str(turned.basis.z))
		_ok(size.distance_to(Vector2(0.5, 0.375)) < 0.002 and box.size.z < 0.015, "lean/and is its own size at %d" % lean, str(box))
		_ok(is_equal_approx(turned.basis.determinant(), 1.0) and absf(turned.basis.x.y) < 0.001, "lean/its picture level at %d" % lean)
		glass.queue_free()
	var shut := BoxMesh.new()
	_eq(ScreenLayer.facing(MeshArraysCache.faces(shut)), Vector3.ZERO, "lean/a closed box looks no way")
	var away := _tube(Vector2(0.5, 0.375), 0.012, Basis(Vector3.UP, PI))
	_ok((ScreenLayer.glass_of(away)[0] as Basis).z.dot(Vector3.FORWARD) > 0.999, "lean/a glass facing the other way in its mesh is seen from its front")


## A tube's face: a grid bulging `deep` toward +Z in its middle, turned by `turn`.
func _tube(size: Vector2, deep: float, turn: Basis) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 8
	for y in n:
		for x in n:
			for c: Vector2 in [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(1, 0)]:
				var at := (Vector2(x, y) + c) / n - Vector2(0.5, 0.5)
				st.set_normal(turn * Vector3.BACK)
				st.add_vertex(turn * Vector3(at.x * size.x, at.y * size.y, deep * (1.0 - 2.0 * at.length_squared())))
	return st.commit()


func _wearing(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	return m


## The glass's edges come out on the edges of what the layer shows, wherever it is seen from.
func _sums_window() -> void:
	for px: Vector2i in [Vector2i(208, 136), Vector2i(136, 208)]:
		var glass := Vector2(0.061, 0.041)
		var shown := ScreenLayer.cover(glass, px)
		_ok(is_equal_approx(shown.x / shown.y, float(px.x) / px.y), "sums/a layer has the shape of its pixels %s" % px)
		_ok(shown.x >= glass.x - 0.00001 and shown.y >= glass.y - 0.00001, "sums/and covers the glass %s" % px)
		for from: Vector3 in [Vector3(0, 0, 0.45), Vector3(0.3, -0.2, 0.5), Vector3(0.1, 0.1, 0.001)]:
			var w := ScreenLayer.window_from(from, shown, 0.004)
			var view := Projection.create_frustum_aspect(w[3], float(px.x) / px.y, w[4], w[1], w[2], false)
			var worst := 0.0
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var at := Vector3(corner.x * shown.x * 0.5, corner.y * shown.y * 0.5, 0.0) - (w[0] as Vector3)
				var clip := view * Vector4(at.x, at.y, at.z, 1.0)
				worst = maxf(worst, (Vector2(clip.x, clip.y) / clip.w).distance_to(corner))
			_ok(worst < 0.001, "sums/seen from %s its corners stay put %s (%.5f)" % [from, px, worst])
			var cut := Projection.create_frustum_aspect(float(w[3]) * ScreenLayer.overfill(px), float(px.x) / px.y, w[4], w[1], w[2], false)
			var least := INF
			var most := 0.0
			for side: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1), Vector2(0, -1)]:
				var at := Vector3(side.x * shown.x * 0.5, side.y * shown.y * 0.5, 0.0) - (w[0] as Vector3)
				var clip := cut * Vector4(at.x, at.y, at.z, 1.0)
				var past := (absf(clip.x if side.x != 0.0 else clip.y) / clip.w - 1.0) * (px.x if side.x != 0.0 else px.y) * 0.5
				least = minf(least, past)
				most = maxf(most, past)
			_ok(least > 0.99 and most < 2.0, "sums/and the picture runs a pixel past every edge (%.2f to %.2f)" % [least, most])


## An open menu: its hole takes what the panel's own material says, and its layer is as large
## as the panel, not as the box round its bend.
