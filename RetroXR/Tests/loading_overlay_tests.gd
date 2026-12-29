extends "res://Tests/test_suite.gd"

## The shared loading screen: who is waiting, what the bar says, and when the
## curtain comes down.
##
##   godot --headless --path RetroXR res://Tests/loading_overlay_tests.tscn
##   godot --headless --path RetroXR res://Tests/loading_overlay_tests.tscn -- --only=refcount
##
## Exits non-zero on failure, so it can gate a commit.
##
## Every case here is a way the screen can lie to the player: a curtain that
## comes down while something is still building, one that never comes down at
## all, a bar that walks backwards, or a room that flashes between two owners
## handing off.
##
## It does NOT drive a real transition — change_scene loads a room whose
## SubViewports render every frame, and a headless run has no GPU to service
## them, so that hangs rather than fails. The panel's own rendering is a question
## for Tools/loading_screen_probe.tscn, which has a display.

const GROUPS := ["refcount", "aggregate", "status", "failure", "panel", "place", "card", "layer", "netplay", "tracer"]

var _only := ""


func _ready() -> void:
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[test] TIMEOUT")
		get_tree().quit(1))
	get_tree().current_scene = self

	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=")

	_clear()
	if _want("refcount"):
		await _test_refcount()
	if _want("aggregate"):
		await _test_aggregate()
	if _want("status"):
		await _test_status()
	if _want("failure"):
		await _test_failure()
	if _want("panel"):
		_test_panel()
	if _want("place"):
		await _test_place()
	if _want("card"):
		_test_card()
	if _want("layer"):
		await _test_layer()
	if _want("netplay"):
		await _test_netplay()
	if _want("tracer"):
		await _test_tracer()
	if _want("glow"):
		await _test_screen_light()
	_clear()

	_finish()


## Screen Light rebuilds the lit surfaces' shaders: behind the card, and never left up by a second press meanwhile.
func _test_screen_light() -> void:
	_clear()
	var owner_id: StringName = QualityManager.GLOW_OWNER
	var was: bool = QualityManager.screen_lights_enabled
	var was_built := ScreenCastLight.glow_compiled()
	ScreenCastLight.compile_glow(false)
	_press_glow(true)
	_ok(LoadingOverlay.owners().has(owner_id) and not ScreenCastLight.glow_compiled(),
		"glow/the card is up before the shaders are touched")
	await _glow_done()
	_ok(ScreenCastLight.glow_compiled() and not LoadingOverlay.owners().has(owner_id), "glow/on: built, and the card is let go")
	_press_glow(false)
	QualityManager.set_screen_lights_enabled(true)
	await _glow_done()
	_ok(ScreenCastLight.glow_compiled() and not LoadingOverlay.owners().has(owner_id),
		"glow/pressed back while the card is up: the last press wins")
	_press_glow(false)
	await _glow_done()
	_ok(not ScreenCastLight.glow_compiled(), "glow/off: taken out")
	QualityManager.set_screen_lights_enabled(true)
	_ok(ScreenCastLight.glow_compiled() and not LoadingOverlay.owners().has(owner_id), "glow/off a headset there is no card")
	QualityManager.set_screen_lights_enabled(was)
	ScreenCastLight.compile_glow(was_built)
	_clear()


## The switch as a headset has it, whatever this machine is.
func _press_glow(on: bool) -> void:
	QualityManager.screen_lights_enabled = on
	QualityManager._glow_wanted = on
	QualityManager._switch_glow_behind_card()


func _glow_done() -> void:
	for i in 600:
		if not QualityManager._glow_switching:
			return
		await get_tree().process_frame


# ── Who is waiting ────────────────────────────────────────────────────────────

func _test_refcount() -> void:
	_clear()
	_ok(not LoadingOverlay.is_active(), "refcount/starts down")

	LoadingOverlay.begin(&"a", "A")
	_ok(LoadingOverlay.is_active(), "refcount/one owner puts it up")
	LoadingOverlay.begin(&"b", "B")
	_eq(LoadingOverlay.owners().size(), 2, "refcount/two owners are both counted")

	# The whole point: the first one finishing must not uncover a room the second
	# is still building.
	LoadingOverlay.end(&"a")
	_ok(LoadingOverlay.is_active(), "refcount/one owner ending leaves it up")
	LoadingOverlay.end(&"b")
	await _settle()
	_ok(not LoadingOverlay.is_active(), "refcount/the last owner takes it down")

	# Re-registering is how a coalesced room change arrives. It must refresh, not
	# double-count, or the curtain outlives its second end().
	LoadingOverlay.begin(&"a", "A")
	LoadingOverlay.begin(&"a", "A again")
	_eq(LoadingOverlay.owners().size(), 1, "refcount/re-registering does not double-count")
	LoadingOverlay.end(&"a")
	await _settle()
	_ok(not LoadingOverlay.is_active(), "refcount/one end is enough after a refresh")

	# Ending something that was never registered happens for real:
	# notify_scene_content_ready ends both the boot restore and a transition, and
	# only one of them exists.
	LoadingOverlay.begin(&"a", "A")
	LoadingOverlay.end(&"never_registered")
	_ok(LoadingOverlay.is_active(), "refcount/ending an unknown owner is a no-op")
	LoadingOverlay.end(&"a")
	await _settle()


func _test_status() -> void:
	_clear()
	# The hold is what stops a flash: the boot warm can finish a frame before the
	# restore registers, and the room must not appear in between.
	LoadingOverlay.begin(&"a", "A")
	var panel := _panel()
	_ok(panel != null, "status/a panel exists while an owner is waiting")
	# Compared by INSTANCE ID, not by reference. A freed Object compares equal to
	# null in GDScript, so `_panel() == panel` is true whether the panel survived
	# or was torn down and the handle went stale — an oracle that cannot fail.
	var panel_id := panel.get_instance_id()
	LoadingOverlay.end(&"a")
	LoadingOverlay.begin(&"b", "B")
	await _settle()
	_ok(LoadingOverlay.is_active(), "status/an owner arriving inside the hold keeps it up")
	_ok(_panel() != null and _panel().get_instance_id() == panel_id,
		"status/and reuses the same panel rather than flashing")
	LoadingOverlay.end(&"b")
	await _settle()
	_ok(not is_instance_valid(instance_from_id(panel_id)),
		"status/the panel is freed once nobody is waiting")


# ── What the bar says ─────────────────────────────────────────────────────────

func _test_aggregate() -> void:
	_clear()
	LoadingOverlay.begin(&"light", "L", 1.0)
	LoadingOverlay.begin(&"heavy", "H", 2.0)
	LoadingOverlay.set_phase(&"light", "", 0.0)
	LoadingOverlay.set_phase(&"heavy", "", 1.0)
	_close(LoadingOverlay.aggregate_progress(), 2.0 / 3.0,
		"aggregate/weights decide the mean")

	LoadingOverlay.set_phase(&"light", "", 1.0)
	_close(LoadingOverlay.aggregate_progress(), 1.0, "aggregate/all done is 1.0")

	# A late owner drops the raw mean. The bar must not follow it down — a bar
	# that goes backwards reads as a bug, so the status text carries the truth.
	var before: float = _shown()
	LoadingOverlay.begin(&"late", "X", 1.0)
	LoadingOverlay.set_phase(&"late", "", 0.0)
	_ok(LoadingOverlay.aggregate_progress() < before,
		"aggregate/a late owner really does lower the raw mean")
	_ok(_shown() >= before, "aggregate/but the drawn bar never moves backwards")

	LoadingOverlay.end(&"light")
	LoadingOverlay.end(&"heavy")
	LoadingOverlay.end(&"late")
	await _settle()

	# The floor is per-show, not for ever, or the next load starts full.
	LoadingOverlay.begin(&"fresh", "F")
	LoadingOverlay.set_phase(&"fresh", "", 0.0)
	_close(_shown(), 0.0, "aggregate/a new show starts from zero again")
	LoadingOverlay.end(&"fresh")
	await _settle()


# ── Failure ───────────────────────────────────────────────────────────────────

func _test_failure() -> void:
	_clear()
	LoadingOverlay.begin(&"boom", "B")
	LoadingOverlay.fail(&"boom", "IT BROKE")
	_ok(LoadingOverlay.is_active(), "failure/a failed owner keeps the screen up")
	# A failure the player never sees is the thing being fixed, so it takes an
	# explicit end to clear it.
	LoadingOverlay.end(&"boom")
	await _settle()
	_ok(not LoadingOverlay.is_active(), "failure/an explicit end clears it")

	# fail() on an owner nobody registered still has to show something, rather
	# than dropping the only report of the failure.
	LoadingOverlay.fail(&"ghost", "NO OWNER")
	_ok(LoadingOverlay.is_active(), "failure/fail registers an unknown owner")
	LoadingOverlay.end(&"ghost")
	await _settle()


# ── The panel itself ──────────────────────────────────────────────────────────

func _test_panel() -> void:
	var scene: PackedScene = load("res://Scenes/UI/loading_panel.tscn")
	var panel: Node = scene.instantiate()
	add_child(panel)

	# A SubViewport set to update every frame hangs a headless run outright, with
	# no GPU to service it. This suite is meant to gate a commit, so the fence is
	# here rather than in a comment: turning DetailLabel into a viewport of
	# Controls must fail loudly instead of hanging CI for ever.
	_ok(panel.find_children("*", "SubViewport", true, false).is_empty(),
		"panel/carries no SubViewport, which would hang a headless run")

	# It has to be able to hang in a live room, which means bringing no camera
	# and no environment of its own — Tools/transition_matrix.gd fails the run if
	# a second one of either ever reaches the tree.
	_ok(panel.find_children("*", "XRCamera3D", true, false).is_empty(),
		"panel/brings no camera into a live room")
	_ok(panel.find_children("*", "XROrigin3D", true, false).is_empty(),
		"panel/brings no origin into a live room")
	_ok(panel.find_children("*", "WorldEnvironment", true, false).is_empty(),
		"panel/brings no environment to displace the room's")

	_ok(panel.get_node_or_null("Curtain") != null, "panel/has a curtain to occlude with")
	panel.set_progress(0.5)
	panel.set_progress(0.2)
	_eq(panel.get_node("Screen/PercentLabel").text, "50%",
		"panel/a backwards set_progress is ignored: the bar stays at 50%")
	panel.set_detail(PackedStringArray(["ROW ONE", "ROW TWO"]))
	_eq(panel.get_node("Screen/DetailLabel").text, "ROW ONE\nROW TWO",
		"panel/detail rows are shown one per line")
	# Not in a headset, so the screen is the flat one: centred over the picture, with the 3D
	# quads out of the way (hidden, not freed -- the rig and the overlay still drive them).
	_ok(panel.shows_2d(), "panel/off a headset the screen is the flat one")
	_ok(not (panel.get_node("Screen") as Node3D).visible, "panel/and the 3D screen is hidden then")
	_eq(panel._c_detail.text, "ROW ONE\nROW TWO", "panel/the flat screen shows the same detail rows")
	# A caller's ALL-CAPS title is written as the menu writes its titles, on both screens.
	panel.set_title("SOMEWHERE")
	_eq(panel._c_title.text, "Somewhere", "panel/and the same title, in sentence case")
	_eq((panel.get_node("Screen/TitleLabel") as Label3D).text, "Somewhere", "panel/the 3D title too")
	panel.set_title("LOADING  STARLIGHT ARCADE")
	_eq(panel._c_title.text, "Starlight Arcade", "panel/a room change's title is the room's name")
	panel.set_title("Starlight Arcade")
	_eq(panel._c_title.text, "Starlight Arcade", "panel/a title in mixed case is kept")
	panel.show_load_error("BROKEN")
	panel.set_progress(1.0)
	_eq(panel.get_node("Screen/PercentLabel").text, "",
		"panel/progress after a failure does not clear the failure (no percent comes back)")
	_eq(panel._c_title.text, "Load failed", "panel/a failure is said on the flat screen too")

	# Two panels can be alive at once — the rig's and the overlay's, mid-handoff.
	# The bar's material is a sub-resource, and sub-resources are SHARED between
	# instances unless marked local, so without that the two would drive each
	# other's bar.
	var other: Node = scene.instantiate()
	add_child(other)
	other.set_progress(0.0)
	panel.reset()
	panel.set_progress(0.75)
	var a: ShaderMaterial = panel.get_node("Screen/ProgressBar").get_surface_override_material(0)
	var b: ShaderMaterial = other.get_node("Screen/ProgressBar").get_surface_override_material(0)
	_ok(a != b, "panel/two panels do not share one progress material")
	_close(float(b.get_shader_parameter("progress")), 0.0,
		"panel/one panel's bar does not drive another's")

	# The curtain is welded to a camera while attached. If it is not reclaimed on
	# the way out it stays over the player's face for the rest of the session.
	var cam := XRCamera3D.new()
	var origin := Node3D.new()
	add_child(origin)
	add_child(cam)
	panel.attach_to(cam, origin)
	_ok(panel.get_node_or_null("Curtain") == null, "panel/attach moves the curtain to the camera")
	_eq(cam.get_child_count(), 1, "panel/the camera is holding it")
	panel.detach()
	_eq(cam.get_child_count(), 0, "panel/detach takes the curtain back off the camera")
	_ok(panel.get_node_or_null("Curtain") != null, "panel/and the panel has it again")

	panel.attach_to(cam, origin)
	remove_child(panel)
	_eq(cam.get_child_count(), 0, "panel/leaving the tree reclaims the curtain too")

	panel.free()
	other.free()
	cam.free()
	origin.free()


# ── The headset's card ────────────────────────────────────────────────────────

const PANEL := preload("res://Scenes/UI/loading_panel.tscn")


## A panel as a headset has it, on a player's origin. The caller frees the origin.
func _headset_panel(origin: Node3D) -> LoadingPanel:
	LoadingPanel.force_3d = true
	var panel: LoadingPanel = PANEL.instantiate()
	origin.add_child(panel)
	panel.attach_to(origin.get_node("Camera") as XRCamera3D, origin)
	return panel


func _player() -> Node3D:
	var origin := Node3D.new()
	add_child(origin)
	var cam := XRCamera3D.new()
	cam.name = "Camera"
	cam.position = Vector3(0.2, 1.6, 0.1)
	origin.add_child(cam)
	return origin


func _yaw(panel: LoadingPanel) -> float:
	return rad_to_deg((panel.get_node("Screen") as Node3D).global_rotation.y)


## A card that follows the head stops with every frame the load holds up; one that stands still does not.
func _test_place() -> void:
	var origin := _player()
	var cam := origin.get_node("Camera") as XRCamera3D
	cam.rotation_degrees.y = 30.0
	var panel := _headset_panel(origin)
	panel.set_process(false)
	_close(_yaw(panel), 30.0, "place/the card goes up in front of the player", 0.1)
	cam.rotation_degrees.y = 50.0
	cam.position.x += 0.1
	for i in 40:
		panel._follow_player(0.05)
	_close(_yaw(panel), 30.0, "place/and stands still while the head turns 20 degrees", 0.1)
	_close(panel.global_position.x, 0.2, "place/or moves")
	origin.rotation_degrees.y = 90.0
	origin.position = Vector3(5, 1, 0)
	panel._follow_player(0.05)
	_close(_yaw(panel), 120.0, "place/it goes with the player when the player is moved", 0.1)
	_close(panel.global_position.y, 1.0, "place/up as well as round")
	cam.rotation_degrees.y = 85.0
	panel._follow_player(0.1)
	_close(_yaw(panel), 120.0, "place/a glance 55 degrees away does not bring it round", 0.1)
	for i in 4:
		panel._follow_player(0.1)
	_close(_yaw(panel), 175.0, "place/staying there does, all at once", 0.1)
	cam.rotation_degrees.y = 100.0
	panel._place_again()
	panel._follow_player(0.01)
	_close(absf(_yaw(panel)), 170.0, "place/a recentered view has it placed again", 0.1)

	# Before the headset knows where the head is, anything it says is wrong.
	var head := XRPositionalTracker.new()
	head.name = &"head"
	head.type = XRServer.TRACKER_HEAD
	XRServer.add_tracker(head)
	panel._place_again()
	panel._follow_player(0.01)
	_ok(not panel._placed, "place/it is not settled before the head is tracked")
	head.set_pose(&"default", Transform3D(Basis(Vector3.UP, deg_to_rad(-20.0)), Vector3(0, 1.7, 0)), Vector3.ZERO,
		Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)
	await get_tree().process_frame
	panel._follow_player(0.01)
	_ok(panel._placed, "place/and is once it is")
	XRServer.remove_tracker(head)
	origin.free()
	LoadingPanel.force_3d = false


## Writes down what LoadingCardArt draws.
class Paper extends RefCounted:
	var boxes: Array[Dictionary] = []
	var said := {}
	var pictures: Array[Dictionary] = []

	func plate(_key: String, draw: Callable) -> void:
		draw.call()

	func box(rect: Rect2, radius: float, color: Color) -> void:
		boxes.append({"rect": rect, "radius": radius, "color": color})

	func words(text: String, x: float, middle: float, size: float, _color: Color) -> void:
		said[text] = {"x": x, "middle": middle, "size": size}

	func width_of(text: String, size: float) -> float:
		return text.length() * size * 0.5

	func picture(path: String, from: Rect2i, to: Rect2, _smooth: bool) -> void:
		pictures.append({"path": path, "from": from, "to": to})


func _painted(state: Dictionary, now: int) -> Paper:
	var paper := Paper.new()
	LoadingCardArt.paint(paper, state, now)
	return paper


## The layer's card is the room's card: the same words in the same places, and moving with nobody to move it.
func _test_card() -> void:
	var origin := _player()
	var panel := _headset_panel(origin)
	panel.set_title("LOADING  CHICAGO HIGH-RISE")
	panel.set_status("RESTORING OBJECTS")
	panel.set_progress(0.5)
	panel.set_detail(PackedStringArray(["ROW ONE"]))
	_eq(LoadingCardArt.PIXEL_M, LoadingPanel.CARD_PIXEL_M, "card/a pixel of the picture is a pixel of the card")
	var state := panel._card_state()
	var t0 := int(state["up_ms"])
	var a := _painted(state, t0)
	for text in ["Chicago High-rise", "50%", "ROW ONE", "R E T R O   X R"]:
		_ok(a.said.has(text), "card/says '%s'" % text, str(a.said.keys()))
	var title: Dictionary = a.said.get("Chicago High-rise", {"x": 0.0, "size": 0.0, "middle": 0.0})
	_close(float(title["x"]) * 2.0 + 17 * float(title["size"]) * 0.5, LoadingCardArt.SIZE_PX.x, "card/in the middle", 0.01)
	var label := panel.get_node("Screen/TitleLabel") as Label3D
	_close(LoadingCardArt.TOP_M - float(title["middle"]) * LoadingCardArt.PIXEL_M, label.position.y, "card/at the label's height")
	var paper := Rect2(Vector2.ZERO, LoadingCardArt.SIZE_PX)
	var outside := 0
	for b in a.boxes:
		outside += 0 if paper.encloses(b["rect"]) else 1
	for p in a.pictures:
		outside += 0 if paper.encloses(p["to"]) else 1
	_eq(outside, 0, "card/all of it is on the picture")
	var card: Rect2 = state["layout"]["card"]
	var shade := 0.0
	for b in a.boxes:
		if (b["rect"] as Rect2).size.x > card.size.x + 0.5:
			shade += (1.0 - shade) * (b["color"] as Color).a
	_close(shade, 0.55, "card/the shadow is as dark at the card's edge as the room's card has it", 0.02)
	var bar: Rect2 = state["layout"]["bar"]
	var fill: Color = state["tones"]["fill"]
	var filled := a.boxes.filter(func(b: Dictionary) -> bool: return b["color"] == fill)
	_ok(filled.size() == 1 and is_equal_approx((filled[0]["rect"] as Rect2).size.x, bar.size.x * 0.5), "card/the bar is half full",
		str(filled))
	_ok(a.pictures.size() == 2, "card/the logo and the robot are on it", str(a.pictures))

	# Nothing said again, only the clock.
	var xs := {}
	var frames := {}
	var sheens := {}
	for i in 30:
		var later := _painted(state, t0 + i * 200)
		for text: String in later.said:
			if text.begins_with("RESTORING OBJECTS"):
				xs[text] = later.said[text]["x"]
		frames[(later.pictures.back()["from"] as Rect2i).position.x] = true
		sheens[str(later.boxes.back()["rect"])] = true
	_eq(xs.size(), 4, "card/the dots walk with the state unchanged")
	_eq(xs.values().max(), xs.values().min(), "card/and do not move the words")
	_ok(frames.size() > 1, "card/the robot moves", str(frames.size()))
	_ok(sheens.size() > 5, "card/and the bar's sheen", str(sheens.size()))

	panel.set_detail(PackedStringArray())
	var short: Rect2 = panel._card_state()["layout"]["card"]
	_close(card.size.y - short.size.y, 44.0, "card/without a detail it is a row shorter", 0.01)
	_close(short.position.y, card.position.y, "card/from the foot", 0.01)
	origin.free()
	LoadingPanel.force_3d = false


## The headset, as far as the layer needs one: a surface after a few frames, and a canvas that counts.
class FakeHeadset extends RefCounted:
	var has_surface := true
	var layers: Array[Node3D] = []
	var canvas := FakeCanvas.new()

	func make_layer() -> Node3D:
		var layer := Node3D.new()
		layers.append(layer)
		return layer

	func surface_of(_layer: Node3D) -> Object:
		return RefCounted.new() if has_surface else null

	func make_canvas() -> Object:
		return canvas


class FakeCanvas extends RefCounted:
	var lock := Mutex.new()
	var opaque := false
	var behind := Color.BLACK
	var why_not := ""
	var _posts := 0
	var _said := PackedStringArray()
	var _saying := PackedStringArray()

	func start(_surface: Object, _font: FontFile) -> String:
		return why_not

	func begin() -> bool:
		_saying = PackedStringArray()
		return true

	func end() -> void:
		lock.lock()
		_posts += 1
		_said = _saying
		lock.unlock()

	func posts() -> int:
		lock.lock()
		var n := _posts
		lock.unlock()
		return n

	func says(text: String) -> bool:
		lock.lock()
		var on := _said
		lock.unlock()
		for line in on:
			if line.begins_with(text):
				return true
		return false

	func plate(_key: String, draw: Callable) -> void:
		draw.call()

	func box(_rect: Rect2, _radius: float, _color: Color) -> void:
		pass

	func words(text: String, _x: float, _middle: float, _size: float, _color: Color) -> void:
		_saying.append(text)

	func width_of(text: String, size: float) -> float:
		return text.length() * size

	func picture(_path: String, _from: Rect2i, _to: Rect2, _smooth: bool) -> void:
		pass


func _new_layer(headset: FakeHeadset) -> void:
	if is_instance_valid(LoadingCardLayer._shared):
		LoadingCardLayer._shared.free()
	LoadingCardLayer.stand_in = headset


func _until(what: Callable, seconds := 6.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not bool(what.call()):
		if Time.get_ticks_msec() > deadline:
			return false
		await get_tree().process_frame
	return true


func _test_layer() -> void:
	var headset := FakeHeadset.new()
	_new_layer(headset)
	var origin := _player()
	var panel := _headset_panel(origin)
	var screen := panel.get_node("Screen") as Node3D
	_ok(screen.visible, "layer/the card in the room stands in until the layer has a picture")
	_ok(await _until(func() -> bool: return not screen.visible), "layer/and is hidden once it has")
	_ok(headset.canvas.posts() > 0 and headset.layers.size() == 1, "layer/which it was")
	var layer := headset.layers[0]
	_ok(layer.visible and layer.get_parent() == origin, "layer/the layer stands in the player's origin")
	_ok(layer.global_position.distance_to(screen.global_transform * LoadingCardArt.middle_m()) < 0.001,
		"layer/where the card in the room stands", str(layer.global_position))

	# The main thread is held from the line after the words change.
	panel.set_status("RESTORING OBJECTS")
	var before := headset.canvas.posts()
	OS.delay_msec(500)
	_ok(headset.canvas.posts() - before >= 4, "layer/it goes on being drawn while the main thread is held",
		"%d pictures in 500 ms" % (headset.canvas.posts() - before))
	_ok(headset.canvas.says("RESTORING OBJECTS"), "layer/with the last thing said before that")

	# A room change: one panel goes and another comes, in one frame.
	panel.free()
	var next := _headset_panel(origin)
	_ok(not (next.get_node("Screen") as Node3D).visible, "layer/the next panel has the picture at once")
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(headset.layers.size() == 1 and layer.visible, "layer/on the same layer, which was not hidden")

	next.show_load_error("BROKEN")
	_ok((next.get_node("Screen") as Node3D).visible, "layer/a failed load is shown in the room, behind the menu")
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(not layer.visible, "layer/and the layer is gone")
	next.reset()
	next.set_progress(0.1)
	_ok(layer.visible and not (next.get_node("Screen") as Node3D).visible, "layer/a retry has it again")
	next.visible = false
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(not layer.visible, "layer/a panel that steps aside takes it down")
	next.free()
	var layer_id := layer.get_instance_id()
	_ok(await _until(func() -> bool: return not is_instance_id_valid(layer_id)), "layer/unused, it is given back")
	_ok(LoadingCardLayer._shared._thread == null, "layer/with its thread ended")

	# The origin it stands in is freed under it.
	var again := _headset_panel(origin)
	_ok(await _until(func() -> bool: return not (again.get_node("Screen") as Node3D).visible), "layer/it comes back for the next load")
	_eq(headset.layers.size(), 2, "layer/as a new one")
	origin.free()
	_ok(LoadingCardLayer._shared._thread == null, "layer/freed with its origin, its thread was ended first")

	# No surface, or no canvas: the card in the room, for good.
	for why in ["no surface", "no canvas"]:
		var poor := FakeHeadset.new()
		poor.has_surface = why != "no surface"
		poor.canvas.why_not = "a reason" if why == "no canvas" else ""
		_new_layer(poor)
		origin = _player()
		panel = _headset_panel(origin)
		var cards := LoadingCardLayer._shared
		_ok(await _until(func() -> bool: return not cards._why_not.is_empty(), 15.0), "layer/%s is given up on" % why)
		await get_tree().process_frame
		_ok((panel.get_node("Screen") as Node3D).visible, "layer/%s leaves the card in the room" % why)
		origin.free()

	LoadingCardLayer._shared.free()
	LoadingCardLayer.stand_in = null
	LoadingPanel.force_3d = false
	_ok(LoadingCardLayer.shared() == null, "layer/off a headset there is none")


# ── Netplay ───────────────────────────────────────────────────────────────────

func _test_netplay() -> void:
	_clear()
	# A joiner tags its own progress with the HOST's id, 1 — not its own. Reading
	# that as "somebody else's join" is how the rows silently never appear.
	LoadingOverlay.begin(&"netplay", "JOINING ROOM")
	LoadingOverlay._on_net_state_progress(1, "transferring", 1048576, 4194304)
	var shown: String = _panel().get_node("Screen/DetailLabel").text
	_ok(shown.contains("RECEIVING STATE"), "netplay/the host-tagged id is my own join")
	_ok(shown.contains("1.0") and shown.contains("4.0"), "netplay/byte counts are reported in MB")

	# The other peers' rows belong to the host's screen, not this one.
	LoadingOverlay._on_net_state_progress(7, "capturing", 0, 0)
	_eq(_panel().get_node("Screen/DetailLabel").text, shown,
		"netplay/another peer's progress is ignored")

	# The transfer is not what the curtain is waiting on — a join into a room
	# with no running game reports none of it — so it must never end the wait.
	LoadingOverlay._on_net_state_progress(1, "loading", 0, 0)
	_ok(LoadingOverlay.is_active(), "netplay/a finished transfer does not lift the curtain")
	LoadingOverlay.end(&"netplay")
	await _settle()

	# The join wait counts from the joiner's room being READY. Started at the
	# accept, it ran through loading the host's room and told players the host
	# "did not respond" mid-load (2026-11-03, a player on Discord).
	var saved_timeout: float = LoadingOverlay.join_timeout_s
	LoadingOverlay.join_timeout_s = 0.3
	var room: String = SceneManager.current_scene_id
	LoadingOverlay._begin_join(false)
	await get_tree().create_timer(0.6).timeout
	_ok(not _join_failed(), "netplay/no timeout while the host's room is still loading")
	_ok(_join_text().contains("LOADING THE HOST'S ROOM"), "netplay/and it says that is what it is doing")
	LoadingOverlay._on_join_room_ready(room + "_stale")
	await get_tree().create_timer(0.6).timeout
	_ok(not _join_failed(), "netplay/a stale room's completion does not start the clock")
	LoadingOverlay._on_join_room_ready(room)
	_ok(_join_text().contains("WAITING FOR THE HOST"), "netplay/the room ready, it waits for the host")
	await get_tree().create_timer(0.6).timeout
	_ok(_join_failed(), "netplay/and times out once the room is ready and nothing came")
	LoadingOverlay.end(&"netplay")
	await _settle()

	# A room change mid-wait (the host moved) stops the clock again.
	LoadingOverlay._begin_join(true)
	await get_tree().create_timer(0.1).timeout
	LoadingOverlay._on_join_room_changed()
	await get_tree().create_timer(0.6).timeout
	_ok(not _join_failed(), "netplay/a room change mid-wait pauses the clock")
	LoadingOverlay.end(&"netplay")
	await _settle()
	LoadingOverlay.join_timeout_s = saved_timeout


## Path traced, the room stood without walls, floor and ceiling for 30 s after the card had
## gone (2026-12-26).
func _test_tracer() -> void:
	_clear()
	await get_tree().process_frame
	var state := [PathTracerHold.NOT_READY_COMPILING | PathTracerHold.NOT_READY_PENDING]
	var hold := PathTracerHold.new()
	hold.reasons = func() -> int: return state[0]
	add_child(hold)
	hold.watch(LoadingOverlay)
	_ok(not LoadingOverlay.is_active(), "tracer/watching alone puts no card up")

	LoadingOverlay.begin(&"room", "LOADING")
	LoadingOverlay.set_phase(&"room", "RESTORING OBJECTS", 0.2)
	_ok(LoadingOverlay.owners().has(PathTracerHold.OWNER), "tracer/a card that goes up is held")
	_ok(_panel().get_node("Screen/StatusLabel").text.begins_with("RESTORING OBJECTS"), "tracer/the words stay the restore's")
	LoadingOverlay.end(&"room")
	await get_tree().create_timer(1.5).timeout
	_ok(LoadingOverlay.is_active() and LoadingOverlay.is_up(), "tracer/the room done, the card stays while surfaces are missing")
	_ok(_panel().get_node("Screen/StatusLabel").text.begins_with(PathTracerHold.TEXT), "tracer/and says what it waits for")
	state[0] = PathTracerHold.NOT_READY_COMPILING
	_ok(await _until(func() -> bool: return not LoadingOverlay.is_up(), 3.0), "tracer/every surface traced, the card goes")

	# While the restore still runs, whole frames say nothing: its objects are not there yet.
	state[0] = 0
	LoadingOverlay.begin(&"room", "LOADING")
	await get_tree().create_timer(1.0).timeout
	_ok(LoadingOverlay.owners().has(PathTracerHold.OWNER), "tracer/not let go before the room is done")
	state[0] = PathTracerHold.NOT_READY_COMPILING | PathTracerHold.NOT_READY_PENDING
	LoadingOverlay.end(&"room")
	await get_tree().create_timer(1.0).timeout
	_ok(LoadingOverlay.is_active(), "tracer/so what the restore brought is waited for")

	# A shader that failed leaves its surface out for good.
	state[0] = PathTracerHold.NOT_READY_PENDING
	await get_tree().create_timer(1.0).timeout
	_ok(LoadingOverlay.is_active(), "tracer/nothing compiling for a moment is not the end")
	_ok(await _until(func() -> bool: return not LoadingOverlay.is_up(), 6.0), "tracer/a surface that never comes does not hold it for ever")

	# Switched on in a running room.
	state[0] = PathTracerHold.NOT_READY_PENDING | PathTracerHold.NOT_READY_COMPILING
	hold.hold()
	_ok(LoadingOverlay.is_up(), "tracer/switched on in the room, a card goes up")
	hold.queue_free()
	await _settle()
	_ok(not LoadingOverlay.is_up(), "tracer/switched off again, it goes")


func _join_failed() -> bool:
	var owners: Dictionary = LoadingOverlay._owners
	return owners.has(&"netplay") and bool(owners[&"netplay"].get("failed", false))


func _join_text() -> String:
	var owners: Dictionary = LoadingOverlay._owners
	return str(owners[&"netplay"].get("text", "")) if owners.has(&"netplay") else ""


# ── Helpers ───────────────────────────────────────────────────────────────────

func _panel() -> Node:
	return LoadingOverlay._panel


func _shown() -> float:
	return LoadingOverlay._shown_progress


## Past the hide grace period, so a teardown has actually happened.
func _settle() -> void:
	await get_tree().create_timer(LoadingOverlay.HOLD_S + 0.15).timeout


func _clear() -> void:
	for owner: Variant in LoadingOverlay.owners():
		LoadingOverlay.end(owner)
	LoadingOverlay._teardown()


func _want(group: String) -> bool:
	return _only.is_empty() or _only == group


func _close(got: float, want: float, what: String, tol: float = 0.001) -> void:
	_ok(absf(got - want) <= tol,
		what if absf(got - want) <= tol else "%s (got %f, want %f)" % [what, got, want])
