## tv_fullscreen_tests — the desktop overlay that takes a screen's picture to
## the window. Headless, no core, no headset: a real TV, a Game Boy, a DS and a
## 3DS from the shipped scenes, a camera, a LocomotionManager and the overlay,
## driven through open()/close() rather than the key.
extends "res://Tests/test_suite.gd"

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const TV_SCENE := preload("res://Scenes/Objects/tv.tscn")
const CABLE_SCENE := preload("res://Scenes/Objects/cables/composite_cable.tscn")
const VCR_SCENE := preload("res://Scenes/Objects/appliances/vcr_player.tscn")
const FULL := Rect2(0, 0, 1, 1)
## libretro.h RETROK_F11.
const RK_F11 := 292

var _only := ""
var _camera: Camera3D
var _turn: Node
var _reticle: CanvasLayer
var _loco: LocomotionManager
var _fs: TvFullscreen


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[test] TIMED OUT")
		get_tree().quit(1))
	await _run()
	# A freed emitter's Meta XR playback is handed back by later AudioServer
	# updates; quitting before then faults at exit.
	await _wait(60)
	_finish()


func _want(group: String) -> bool:
	return _only.is_empty() or _only == group


func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame


# ── fixtures ──────────────────────────────────────────────────────────────────


func _build_rig() -> void:
	_camera = Camera3D.new()
	_camera.position = Vector3(0, 1.5, 2.0)
	add_child(_camera)
	_camera.current = true
	_reticle = CanvasLayer.new()
	add_child(_reticle)
	_loco = LocomotionManager.new()
	add_child(_loco)
	_fs = TvFullscreen.new()
	add_child(_fs)
	_fs.configure(_camera, null, _turn_stub(), _reticle, _loco)


## A stand-in for the turn provider: anything with an `enabled` property.
func _turn_stub() -> Node:
	var script := GDScript.new()
	script.source_code = "extends Node\nvar enabled := true\n"
	script.reload()
	var node := Node.new()
	node.set_script(script)
	add_child(node)
	_turn = node
	return node


func _tv() -> RetroTV:
	var tv := TV_SCENE.instantiate() as RetroTV
	tv.position = Vector3(0, 1.5, 0)
	tv.freeze = true
	add_child(tv)
	await _wait(5)
	return tv


func _handheld(systemid: String) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = systemid
	sys.position = Vector3(0, 1.5, 0.5)
	sys.freeze = true
	add_child(sys)
	await _wait(30)
	return sys


func _view() -> Rect2:
	return get_viewport().get_visible_rect()


func _rect_of(i: int) -> Rect2:
	return _bounds(_fs._panels[i]["points"])


## Panel `i`'s picture corners on the window: top left, top right, bottom right,
## bottom left.
func _corners(i: int) -> PackedVector2Array:
	var p: PackedVector2Array = _fs._panels[i]["points"]
	var n := TvFullscreen.GRID
	return PackedVector2Array([p[0], p[n], p[(n + 1) * (n + 1) - 1], p[(n + 1) * n]])


## Where the camera sees the corners of the picture on `mesh`, in _corners order:
## the face's extent at the middle of its depth, cut down about the center by the fit.
func _glass_corners(mesh: MeshInstance3D, fit: Vector2) -> PackedVector2Array:
	var aabb := mesh.mesh.get_aabb()
	var c := aabb.get_center()
	var h := Vector2(aabb.size.x, aabb.size.y) * 0.5 * fit
	var out := PackedVector2Array()
	for k: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var p := mesh.global_transform * (c + Vector3(k.x * h.x, k.y * h.y, 0.0))
		out.append(_camera.unproject_position(p))
	return out


func _bounds(points: PackedVector2Array) -> Rect2:
	var rect := Rect2(points[0], Vector2.ZERO)
	for p: Vector2 in points:
		rect = rect.expand(p)
	return rect


func _near(a: Rect2, b: Rect2, tol := 0.5) -> bool:
	return a.position.distance_to(b.position) <= tol and a.size.distance_to(b.size) <= tol


func _near_corners(a: PackedVector2Array, b: PackedVector2Array, tol := 0.5) -> bool:
	for k in 4:
		if a[k].distance_to(b[k]) > tol:
			return false
	return true


func _rect_corners(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end,
		Vector2(r.position.x, r.end.y)])


## Left edge height over right edge height: 1 for a picture square to the camera.
func _edge_ratio(c: PackedVector2Array) -> float:
	return c[3].distance_to(c[0]) / maxf(c[2].distance_to(c[1]), 0.001)


func _settle() -> void:
	# Past DURATION with margin; the lerp is clamped so overshoot is harmless.
	for i in 40:
		_fs._step(0.05)


# ── cases ─────────────────────────────────────────────────────────────────────


func _run() -> void:
	_build_rig()
	if _want("layout"):
		await _layout()
	if _want("turn"):
		await _turn_cases()
	if _want("tv"):
		await _tv_cases()
	if _want("freeze"):
		await _freeze_cases()
	if _want("handheld"):
		await _handheld_cases()
	if _want("dual"):
		await _dual_cases()
	if _want("audio"):
		await _audio_cases()
	if _want("lifetime"):
		await _lifetime_cases()
	if _want("arcade"):
		await _arcade_cases()
	if _want("ambience"):
		await _ambience_cases()
	if _want("console"):
		await _console_cases()


## Pointing at a CONSOLE (no screen of its own) is pointing at the set its picture is on, for F11 here and focus
## mode's right stick (TvFullscreen.picture_device). And F11 is the game's while the real keyboard types on a
## machine that keeps it (RetroSystem.f11_to_game); Ctrl+F11 is fullscreen whatever.
## Wait until `cond` holds, counting frames (a stalled frame must not end the wait before a queued key lands).
func _until(cond: Callable, frames := 300, seconds := 10.0) -> bool:
	# Both must run out: headless frames are fast (300 can pass before a queued key lands), and one stalled
	# frame (the periodic [Memory] report) can use up a deadline in seconds by itself.
	var start := Time.get_ticks_msec()
	var i := 0
	while not bool(cond.call()):
		if i >= frames and Time.get_ticks_msec() - start > int(seconds * 1000.0):
			return false
		i += 1
		await get_tree().process_frame
	return true


func _console_cases() -> void:
	var tv := await _tv()
	var c64 := SYSTEM_SCENE.instantiate() as RetroSystem
	c64.systemid = "c64"
	c64.position = Vector3(1.5, 1.5, 0.5)
	c64.freeze = true
	add_child(c64)
	await _wait(30)
	_ok(TvFullscreen.panels_for(c64).is_empty(), "console/a C64 has no screen of its own")
	_eq(TvFullscreen.picture_device(c64), c64, "console/with no set showing it, it stays itself (and has no picture)")
	c64.connected_tv = tv
	_eq(TvFullscreen.picture_device(c64), tv, "console/with its picture on a set, F11 / focus take that set")
	_eq(TvFullscreen.picture_device(tv), tv, "console/a set is itself")
	_ok(_fs.open(TvFullscreen.picture_device(c64)) and _fs._device.get_ref() == tv,
		"console/the overlay opens on the set the console shows on")
	_fs.close()
	_settle()

	var f11 := InputEventKey.new()
	f11.keycode = KEY_F11
	f11.physical_keycode = KEY_F11
	f11.pressed = true
	var ctrl_f11 := f11.duplicate() as InputEventKey
	ctrl_f11.ctrl_pressed = true
	_ok(not PhysicalKeyboard.f11_is_game(f11), "f11/no keyboard typing anywhere: F11 is fullscreen")
	var keys: Array = []
	c64.core_key_sink = func(code: int, down: bool) -> void: keys.append([code, down])
	c64.is_powered_on = true
	var pk := PhysicalKeyboard.bind_system(c64)
	pk._process(0.0)
	_ok(pk.is_live(), "f11/the keyboard bound and live on the C64")
	_ok(not PhysicalKeyboard.f11_is_game(f11), "f11/by default F11 stays fullscreen while the keyboard types there")
	c64.f11_to_game = true
	_ok(PhysicalKeyboard.f11_is_game(f11), "f11/with F11 Goes to the Game on, F11 is the game's")
	_ok(not PhysicalKeyboard.f11_is_game(ctrl_f11), "f11/Ctrl+F11 is fullscreen whatever")
	# The real key path, aimed at the CONSOLE (a stub hand whose crosshair is on it).
	var script := GDScript.new()
	script.source_code = "extends Node\nvar at: Node3D\nfunc aimed_target() -> InteractionTarget:\n\tvar t := InteractionTarget.new()\n\tt.hit_node = at\n\tt.action_node = at\n\treturn t\nfunc held_object() -> Node3D: return null\n"
	script.reload()
	var hand := Node.new()
	hand.set_script(script)
	hand.set("at", c64)
	add_child(hand)
	_fs._pickup = hand
	Input.parse_input_event(f11)
	await _until(func() -> bool: return keys.has([RK_F11, true]) or _fs.is_active())
	_ok(not _fs.is_active(), "f11/aimed at the console, the overlay does not take a game's F11")
	_ok(keys.has([RK_F11, true]), "f11/the game gets it, through the bound keyboard", str(keys))
	var up := f11.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	await _wait(2)
	keys.clear()
	c64.f11_to_game = false
	Input.parse_input_event(f11)
	await _until(func() -> bool: return _fs.is_active() or keys.has([RK_F11, true]))
	_ok(_fs.is_active() and _fs._device.get_ref() == tv,
		"f11/off (the default): F11 aimed at the console opens its set, keyboard bound and live")
	_ok(not keys.has([RK_F11, true]), "f11/and the bound keyboard leaves F11 alone", str(keys))
	_fs.close()
	_settle()
	c64.f11_to_game = true
	Input.parse_input_event(ctrl_f11)
	await _until(func() -> bool: return _fs.is_active())
	_ok(_fs.is_active(), "f11/on, Ctrl+F11 aimed at the console still opens its set")
	_fs.close()
	_settle()
	_fs._pickup = null
	hand.free()
	c64.is_powered_on = false
	pk._process(0.0)
	_ok(not PhysicalKeyboard.f11_is_game(f11), "f11/switched off (the keys are not the machine's): F11 is fullscreen again")
	PhysicalKeyboard.unbind(c64)
	c64.connected_tv = null
	c64.free()
	tv.free()
	await _wait(2)


func _layout() -> void:
	var view := Rect2(0, 0, 1000, 600)
	var one := TvFullscreen.full_rects([4.0 / 3.0], view)
	_ok(one.size() == 1 and _near(one[0], Rect2(100, 0, 800, 600)),
		"layout/one 4:3 panel is height-fitted and centred in a wide window")
	var tall := TvFullscreen.full_rects([16.0 / 9.0], Rect2(0, 0, 400, 600))
	_ok(_near(tall[0], Rect2(0, 187.5, 400, 225)),
		"layout/one wide panel is width-fitted in a tall window")
	var two := TvFullscreen.full_rects([4.0 / 3.0, 4.0 / 3.0], view)
	_ok(two.size() == 2 and _near(two[0], Rect2(300, 0, 400, 300))
		and _near(two[1], Rect2(300, 300, 400, 300)),
		"layout/two panels stack top over bottom and share the window height")
	var mixed := TvFullscreen.full_rects([2.0, 1.0], Rect2(0, 0, 400, 600))
	_ok(_near(mixed[0], Rect2(0, 100, 400, 200)) and _near(mixed[1], Rect2(100, 300, 200, 200)),
		"layout/the widest panel sets the scale and narrower ones centre under it")
	_ok(TvFullscreen.full_rects([], view).is_empty(), "layout/no panels, no rects")

	var mesh := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.4, 0.3)
	mesh.mesh = quad
	mesh.position = Vector3(0, 1.5, 0)
	add_child(mesh)
	var whole := TvFullscreen.picture_frame(mesh, Vector2.ONE)
	_ok(whole.origin.is_equal_approx(mesh.global_position),
		"layout/the picture frame is centered on the quad")
	_ok(whole.basis.x.is_equal_approx(Vector3(0.2, 0, 0))
		and whole.basis.y.is_equal_approx(Vector3(0, 0.15, 0))
		and whole.basis.z.is_equal_approx(Vector3(0, 0, 1)),
		"layout/its axes are the half width to the right, the half height up and the normal")
	var fitted := TvFullscreen.picture_frame(mesh, Vector2(1.0, 0.5))
	_ok(fitted.origin.is_equal_approx(whole.origin)
		and fitted.basis.x.is_equal_approx(whole.basis.x)
		and fitted.basis.y.is_equal_approx(whole.basis.y * 0.5),
		"layout/the letterbox fit shrinks about the center")
	var flipped := TvFullscreen.picture_frame(mesh, Vector2.ONE, true, true)
	_ok(flipped.basis.x.is_equal_approx(-whole.basis.x)
		and flipped.basis.y.is_equal_approx(-whole.basis.y)
		and flipped.basis.z.is_equal_approx(whole.basis.z),
		"layout/a panel flipped both ways is turned half round and still faces out")
	mesh.free()


## A device with one 0.4 x 0.3 picture quad at 1.5 m, answering fullscreen_panels()
## as a VMU does: `flip` shows its picture turned half round.
func _quad_device(flip: bool) -> Node3D:
	var script := GDScript.new()
	script.source_code = """extends Node3D
var flip := false
var tex := ImageTexture.create_from_image(Image.create(4, 3, false, Image.FORMAT_RGB8))
func fullscreen_panels() -> Array:
	return [{
		"mesh": get_node("Glass"),
		"texture_fn": func() -> Texture2D: return tex,
		"region": Rect2(0, 0, 1, 1),
		"aspect_fn": func() -> float: return 4.0 / 3.0,
		"fit_fn": func() -> Vector2: return Vector2.ONE,
		"flip_h": flip,
		"flip_v": flip,
	}]
"""
	script.reload()
	var device := Node3D.new()
	device.set_script(script)
	device.set("flip", flip)
	device.position = Vector3(0, 1.5, 0)
	var glass := MeshInstance3D.new()
	glass.name = "Glass"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.4, 0.3)
	glass.mesh = quad
	device.add_child(glass)
	add_child(device)
	return device


func _turn_cases() -> void:
	var device := _quad_device(false)
	var glass := device.get_node("Glass") as MeshInstance3D
	device.rotation_degrees.y = 60.0
	_ok(_fs.open(device), "turn/open on a screen seen at 60 degrees")
	var start := _glass_corners(glass, Vector2.ONE)
	_ok(_near_corners(_corners(0), start),
		"turn/the first frame is the glass at its own angle, not squared up")
	_ok(_edge_ratio(_corners(0)) > 1.1, "turn/and so its near edge is the taller")
	_fs._step(TvFullscreen.DURATION * 0.1)
	var early := _edge_ratio(_corners(0))
	_ok(early > 1.05 and not _near_corners(_corners(0), start),
		"turn/early in the lerp it has moved and is still turning")
	_fs._step(TvFullscreen.DURATION * (TvFullscreen.TURN_SHARE - 0.1))
	var full := TvFullscreen.full_rects([4.0 / 3.0], _view())[0]
	_ok(absf(_edge_ratio(_corners(0)) - 1.0) < 0.001 and not _near(_rect_of(0), full),
		"turn/it faces the camera before it has finished growing")
	_settle()
	_ok(_near_corners(_corners(0), _rect_corners(full)),
		"turn/settled, it is square in the window")
	_fs.close()
	_fs._step(TvFullscreen.DURATION * 0.999)
	_ok(_fs.is_active() and _near_corners(_corners(0), start),
		"turn/on the way back it lands on the glass at its own angle")
	_settle()
	device.free()

	# A seated VMU is upside down and its panel says so with both flips: the picture
	# reads the right way up on the card and in the window, and never spins between.
	var card := _quad_device(true)
	card.rotation_degrees.z = 180.0
	_fs.open(card)
	var mid := _bounds(_fs._panels[0]["points"]).get_center()
	var first: Vector2 = _fs._panels[0]["points"][0]
	_ok(first.x < mid.x and first.y < mid.y, "turn/a flipped panel starts with its top left up and left")
	_ok(_fs._panels[0]["uvs"][0] == Vector2(1, 1),
		"turn/and that corner shows the texture's far corner, as a flipped rect would")
	var held := true
	for i in 10:
		_fs._step(TvFullscreen.DURATION * 0.1)
		mid = _bounds(_fs._panels[0]["points"]).get_center()
		first = _fs._panels[0]["points"][0]
		held = held and first.x < mid.x and first.y < mid.y
	_ok(held, "turn/and keeps it there through the lerp")
	_fs.close()
	_settle()
	card.free()
	await _wait(2)


func _tv_cases() -> void:
	var tv := await _tv()
	_ok(not _fs.is_active(), "tv/idle until asked")
	_ok(TvFullscreen.panels_for(tv).size() == 1, "tv/one panel")
	_ok(_fs.open(tv), "tv/open on a television")
	_ok(_fs.is_active() and _fs.visible, "tv/overlay shown")
	var glass := _glass_corners(tv.screen_mesh(), tv.display().aspect_fit())
	var start := _bounds(glass)
	_ok(_near_corners(_corners(0), glass),
		"tv/first frame sits on the glass, letterboxed like the picture")
	_ok(_fs._backdrop.color.a == 0.0, "tv/backdrop clear at the start")
	_ok(_fs._panels[0]["tex"] == tv.display().screen_texture(),
		"tv/the overlay samples what the glass samples")
	_settle()
	var full := TvFullscreen.full_rects([RetroTV.ASPECT_4_3], _view())[0]
	_ok(_near(_rect_of(0), full), "tv/after the lerp the picture fills the window at 4:3")
	_ok(is_equal_approx(_fs._backdrop.color.a, 1.0), "tv/backdrop opaque once up")
	tv.widescreen = true
	_fs._step(0.0)
	var wide := TvFullscreen.full_rects([RetroTV.ASPECT_16_9], _view())[0]
	_ok(_near(_rect_of(0), wide), "tv/the widescreen button reshapes the window picture")
	tv.widescreen = false
	_ok(not _fs.open(tv), "tv/a second open while up is refused")
	_fs.close()
	_ok(_fs.is_active(), "tv/close starts the return lerp rather than cutting")
	_fs._step(DURATION_HALF())
	_ok(_fs.is_active() and not _near(_rect_of(0), full) and not _near(_rect_of(0), start),
		"tv/mid-return the picture is between window and glass")
	_settle()
	_ok(not _fs.is_active() and _fs._panels.is_empty(), "tv/back on the glass, overlay gone")
	tv.free()
	await _wait(2)


## The room's own sound (rain, wind) is silenced while the picture fills the window.
func _ambience_cases() -> void:
	var tv := await _tv()
	var bus := RoomAmbience.bus_index()
	_ok(not AudioServer.is_bus_mute(bus), "ambience/heard before fullscreen")
	_fs.open(tv)
	_ok(AudioServer.is_bus_mute(bus), "ambience/silenced from the moment it opens")
	_settle()
	_fs.close()
	_ok(AudioServer.is_bus_mute(bus), "ambience/still silent on the way back")
	_settle()
	_ok(not _fs.is_active() and not AudioServer.is_bus_mute(bus), "ambience/heard again once closed")
	_fs.open(tv)
	tv.free()
	_fs._process(0.0)
	_ok(not AudioServer.is_bus_mute(bus), "ambience/a device freed mid-fullscreen gives it back")
	await _wait(2)


func DURATION_HALF() -> float:
	return TvFullscreen.DURATION * 0.5


func _freeze_cases() -> void:
	var tv := await _tv()
	_reticle.visible = true
	_turn.set("enabled", true)
	_ok(not _loco.is_blocked(LocomotionManager.CHANNEL_DESKTOP_MOVE), "freeze/walking free before")
	_fs.open(tv)
	_ok(_loco.is_blocked(LocomotionManager.CHANNEL_DESKTOP_MOVE), "freeze/walking blocked while up")
	_ok(_turn.get("enabled") == false, "freeze/mouse-look off while up")
	_ok(not _reticle.visible, "freeze/crosshair hidden while up")
	_fs.close()
	_ok(_loco.is_blocked(LocomotionManager.CHANNEL_DESKTOP_MOVE),
		"freeze/still blocked during the return lerp")
	_settle()
	_ok(not _loco.is_blocked(LocomotionManager.CHANNEL_DESKTOP_MOVE), "freeze/walking free after")
	_ok(_turn.get("enabled") == true, "freeze/mouse-look back after")
	_ok(_reticle.visible, "freeze/crosshair back after")
	tv.free()
	await _wait(2)


func _handheld_cases() -> void:
	var gb := await _handheld("gb")
	var model := gb.get_model()
	_ok(model != null and model.is_handheld(), "handheld/the Game Boy is a handheld")
	var panels := TvFullscreen.panels_for(gb)
	_ok(panels.size() == 1, "handheld/one panel")
	if panels.is_empty():
		gb.free()
		return
	var screen := model.get_builtin_screen()
	_ok(panels[0]["mesh"] == screen, "handheld/the panel is the HandheldScreen quad")
	_ok(panels[0]["region"] == FULL, "handheld/whole frame")
	var quad := screen.mesh as QuadMesh
	var want := quad.size.x * absf(screen.scale.x) / (quad.size.y * absf(screen.scale.y))
	_ok(is_equal_approx(panels[0]["aspect_fn"].call(), want),
		"handheld/aspect is the authored quad's, no letterbox")
	_ok(panels[0]["fit_fn"].call() == Vector2.ONE, "handheld/no letterbox fit")
	_ok(_fs.open(gb), "handheld/open on a Game Boy")
	_ok(_near_corners(_corners(0), _glass_corners(screen, Vector2.ONE)),
		"handheld/starts on the panel")
	_ok(_fs._panels[0]["tex"] == null, "handheld/nothing running, nothing drawn")
	_settle()
	_ok(_near(_rect_of(0), TvFullscreen.full_rects([want], _view())[0]),
		"handheld/fills the window at the panel's aspect")
	_fs.close()
	_settle()
	_ok(not _fs.is_active(), "handheld/back on the panel")

	# A pickable hit deep inside the shell resolves to the machine.
	var target := InteractionTarget.new()
	target.kind = InteractionTarget.KIND_POINTER
	target.hit_node = screen
	_ok(TvFullscreen.device_from_target(target) == gb,
		"handheld/a hit on the screen quad resolves to the machine")
	_ok(TvFullscreen.device_from_target(InteractionTarget.none()) == null,
		"handheld/an empty target resolves to nothing")
	_ok(not _fs.open(null), "handheld/open on nothing is refused")

	# The picture on a TV: the panel is dark, so there is nothing to take.
	var script := GDScript.new()
	script.source_code = "extends RetroSystemModel\nfunc is_handheld() -> bool: return true\nfunc host_picture_on_tv() -> bool: return true\nfunc channel_screens() -> Array[MeshInstance3D]: return []\n"
	script.reload()
	var away := RetroSystemModel.new()
	away.set_script(script)
	var host := SYSTEM_SCENE.instantiate() as RetroSystem
	host.systemid = "gb"
	host.freeze = true
	add_child(host)
	await _wait(30)
	host._model = away
	_ok(TvFullscreen.panels_for(host).is_empty(),
		"handheld/cabled to a television, the handheld has no picture to take")
	away.free()
	host._model = null
	host.free()
	gb.free()
	await _wait(2)


func _dual_cases() -> void:
	var ds := await _handheld("nds")
	var model := ds.get_model()
	_ok(model is RetroSystemModelDualScreen, "dual/the DS is a dual-screen model")
	var panels := TvFullscreen.panels_for(ds)
	_ok(panels.size() == 2, "dual/two panels")
	if panels.size() < 2:
		ds.free()
		return
	var screens: Array[MeshInstance3D] = model.channel_screens()
	_ok(panels[0]["mesh"] == screens[0] and panels[1]["mesh"] == screens[1],
		"dual/top then bottom, the order the channels are described in")
	_ok(panels[0]["region"] == Rect2(0, 0, 1, 0.5) and panels[1]["region"] == Rect2(0, 0.5, 1, 0.5),
		"dual/each panel shows its half of the composite")
	_ok(_fs.open(ds), "dual/open on a DS")
	_ok(_near_corners(_corners(0), _glass_corners(screens[0], Vector2.ONE))
		and _near_corners(_corners(1), _glass_corners(screens[1], Vector2.ONE)),
		"dual/each panel starts on its own quad")
	_settle()
	var aspects: Array[float] = [panels[0]["aspect_fn"].call(), panels[1]["aspect_fn"].call()]
	var full := TvFullscreen.full_rects(aspects, _view())
	_ok(_near(_rect_of(0), full[0]) and _near(_rect_of(1), full[1]),
		"dual/top over bottom, both inside the window")
	_ok(_rect_of(0).end.y <= _rect_of(1).position.y + 0.5, "dual/top panel sits above the bottom")

	# Region cropping is in the texture coordinates over the live texture.
	var tex := ImageTexture.create_from_image(Image.create(256, 384, false, Image.FORMAT_RGB8))
	_fs._panels[1]["texture_fn"] = func() -> Texture2D: return tex
	_fs._step(0.0)
	var uvs: PackedVector2Array = _fs._panels[1]["uvs"]
	_ok(_fs._panels[1]["tex"] == tex and uvs[0] == Vector2(0, 0.5) and uvs[-1] == Vector2(1, 1),
		"dual/the bottom panel is the lower half of the frame")
	_fs.close()
	_settle()
	ds.free()
	await _wait(2)

	var n3ds := await _handheld("n3ds")
	var stereo := TvFullscreen.panels_for(n3ds)
	_ok(stereo.size() == 2 and stereo[0]["region"] == Rect2(0, 0, 0.5, 0.5),
		"dual/a stereo top screen shows the left eye as its channel already describes")
	n3ds.free()
	await _wait(2)


## The sound follows the picture. A machine is the thing that makes noise, so a
## television's audio case is about the machine on its selected input.
func _audio_cases() -> void:
	var cam := _camera.global_transform
	var at := SpatialAudioEmitter.head_lock_positions(cam)
	var centre := (at[0] + at[1]) * 0.5
	_ok(at.size() == 2, "audio/two points, one per channel")
	_ok(absf(centre.distance_to(cam.origin) - SpatialAudioEmitter.HEAD_LOCK_AHEAD) < 0.001,
		"audio/the pair sits a fixed step in front of the head")
	_ok(absf(at[0].distance_to(at[1]) - SpatialAudioEmitter.HEAD_LOCK_SEPARATION) < 0.001,
		"audio/the two channels keep their separation")
	_ok((at[1] - at[0]).normalized().dot(cam.basis.x.normalized()) > 0.99,
		"audio/right channel is on the head's right")
	_ok(centre.distance_to(cam.origin) > SpatialAudioEmitter.MIN_LISTENER_DISTANCE,
		"audio/clear of the hold-off distance, so nothing pushes the pair about")
	# The falloff has to be gone by construction rather than by a second switch:
	# inside unit_size the shared law is a flat 1.0, so a machine's own numbers
	# are what this is asserted against.
	var sys := await _handheld("gb")
	_ok(is_equal_approx(SpatialAudioEmitter.distance_gain(
		centre, cam.origin, sys.audio_unit_size, sys.audio_max_distance), 1.0),
		"audio/held at the head, the distance law stops attenuating")

	var spy := _spy()
	add_child(spy)
	_ok(_fs.open(sys), "audio/open on a handheld")
	_ok(_fs.audio_source() == sys, "audio/a handheld makes its own sound")
	_fs._step(0.0)
	_ok(sys._audio._head_lock, "audio/the machine is holding its sound at the head")
	# What the two backends are actually handed. Neither exists without a running
	# core, so the rule is asserted where it is decided.
	var route_l := Vector3(9, 9, 9)
	var route_r := Vector3(9, 9, 8)
	var normal := Vector3(0, 0, -1)
	var held: Dictionary = sys._audio.resolve_emission(route_l, route_r, normal)
	_ok(held["left"].distance_to(at[0]) < 0.001 and held["right"].distance_to(at[1]) < 0.001,
		"audio/the cabling's speaker positions are discarded for the pair at the head")
	_ok(held["forward"] == Vector3.ZERO,
		"audio/and the sound stops being aimed, so looking away cannot quieten it")
	sys._audio.clear_head_lock()
	var free_route: Dictionary = sys._audio.resolve_emission(route_l, route_r, normal)
	_ok(free_route["left"] == route_l and free_route["right"] == route_r
		and free_route["forward"] == normal,
		"audio/released, the cabling decides again")
	sys._audio.set_head_lock(at[0], at[1])
	_fs._audio_locked = weakref(spy)
	_fs._step(0.0)
	_ok(spy.cleared == 1, "audio/a source that stops being the source is handed back")
	_fs.close()
	_settle()
	_ok(not sys._audio._head_lock, "audio/closing gives the machine back to the room")
	sys.free()
	await _wait(2)

	# A television makes no sound of its own, so this needs a real machine on a
	# real lead: with nothing cabled the answer is null either way and the case
	# could not fail.
	var tv := await _tv()
	var console := await _handheld("nes")
	await _cable(console, tv)
	_ok(_fs.open(tv), "audio/open on the set")
	_ok(_fs.audio_source() == console,
		"audio/a set speaks for the machine on the input it is showing")
	_fs._step(0.0)
	_ok(console._audio._head_lock, "audio/the machine behind the picture is held, not the set")
	_fs._teardown()
	_ok(not console._audio._head_lock, "audio/closing hands the room back")
	spy.free()

	# A deck answers the same two names, so a fullscreened tape or disc moves its
	# sound too. It needs media to make any, but where it radiates from does not.
	var deck := VCR_SCENE.instantiate() as VCRPlayer
	deck.freeze = true
	deck.position = Vector3(0, 1.2, 0.6)
	add_child(deck)
	await _wait(20)
	deck.set_audio_head_lock(at[0], at[1])
	_ok(deck._emitter._speaker_override
		and deck._emitter._speaker_l_pos.distance_to(at[0]) < 0.001,
		"audio/a deck takes the hold as a machine does")
	deck._emit_through(tv)
	_ok(deck._emitter._speaker_l_pos.distance_to(at[0]) < 0.001,
		"audio/and keeps it when its routing is rewritten the next frame")
	deck.clear_audio_head_lock()
	deck._emit_through(tv)
	var sp: PackedVector3Array = tv.get_speaker_positions()
	_ok(deck._emitter._speaker_l_pos.distance_to(sp[0]) < 0.001,
		"audio/released, the deck goes back to the set's own speakers")
	deck.free()
	# The set first: it holds the cabled machine in its input list, and freeing
	# that machine while the set is still reading the list is a dangling entry
	# no room produces (a real despawn goes through source_lost).
	tv.free()
	await _wait(2)
	console.free()
	await _wait(2)


## The lead a player plugs in: video out of the machine into the set's first
## composite socket, which is what makes the set speak for it.
func _cable(sys: RetroSystem, tv: RetroTV) -> void:
	var cable := CABLE_SCENE.instantiate() as Node3D
	cable.position = Vector3(0, 1.5, 0.8)
	add_child(cable)
	await _wait(20)
	var from := sys.get_node_or_null("VideoOut") as RcaPort
	var to := tv.get_node_or_null("CompositePort") as RcaPort
	if from == null or to == null:
		return
	from.pick_up_object(cable.get_node("PlugA0") as RcaPlug)
	to.pick_up_object(cable.get_node("PlugB0") as RcaPlug)
	await _wait(30)


## Stands in for a machine or a deck: anything answering the two names the
## overlay calls is enough, and a real one needs a core to make a sound.
func _spy() -> Node:
	var script := GDScript.new()
	script.source_code = """extends Node
var cleared := 0
var locked := 0
var at_l := Vector3.ZERO
func set_audio_head_lock(l: Vector3, r: Vector3) -> void:
	locked += 1
	at_l = l
func clear_audio_head_lock() -> void:
	cleared += 1
"""
	script.reload()
	var node := Node.new()
	node.set_script(script)
	return node


func _lifetime_cases() -> void:
	var tv := await _tv()
	_fs.open(tv)
	_settle()
	_ok(_fs.is_active(), "lifetime/up")
	tv.free()
	await _wait(1)
	_ok(not _fs.is_active() and _fs._panels.is_empty(), "lifetime/device freed, overlay gone at once")
	_ok(not _loco.is_blocked(LocomotionManager.CHANNEL_DESKTOP_MOVE),
		"lifetime/device freed, walking released")

	get_viewport().use_xr = true
	var tv2 := await _tv()
	_ok(not _fs.open(tv2), "lifetime/no-op in XR")
	get_viewport().use_xr = false
	tv2.free()
	await _wait(2)


## An arcade cabinet's monitor: a RetroSystem that is no handheld, so panels_for found nothing and F11 did nothing.
## The panel reads what the glass shows (bound picture, the core's shape, the letterbox fit, a scope game's cut).
func _arcade_cases() -> void:
	var cab := SYSTEM_SCENE.instantiate() as RetroSystem
	cab.model_id = "arcade_cabinet_generic"
	cab.systemid = "arcade"
	cab.position = Vector3(0, 0, -0.5)
	cab.freeze = true
	add_child(cab)
	await _wait(10)
	var model := cab.get_model()
	_ok(model != null and not model.is_handheld(), "arcade/the cabinet is no handheld")
	if model == null:
		cab.free()
		return
	# Its own tick would bind the (absent) core's picture back over the one presented here.
	model.set_process(false)
	var mods: Array = model.call("modules_of_kind", ArcadeProfiles.KIND_SCREEN)
	var mon := mods[0] as ArcadeScreenModule if not mods.is_empty() else null
	var panels := TvFullscreen.panels_for(cab)
	_ok(panels.size() == 1, "arcade/one panel, the monitor")
	if panels.is_empty() or mon == null:
		cab.free()
		return
	_ok(panels[0]["mesh"] == model.get_builtin_screen(), "arcade/the panel is the CabinetScreen quad")
	_ok(panels[0]["texture_fn"].call() == null, "arcade/a dark tube gives no picture")
	_ok(is_equal_approx(panels[0]["aspect_fn"].call(), mon.glass_size.x / mon.glass_size.y),
		"arcade/dark, the glass's own shape")
	_ok(DesktopPickup.screens_of(cab).is_empty(),
		"arcade/the desktop hand does not hold a cabinet by its glass")

	# A vertical game: a portrait frame the core calls 3:4, on a 4:3 tube.
	var frame := ImageTexture.create_from_image(Image.create(224, 288, false, Image.FORMAT_RGB8))
	mon.aspect_override = 3.0 / 4.0
	mon.present(frame, false, false, 0.016)
	_ok(panels[0]["texture_fn"].call() == frame, "arcade/the picture bound to the tube")
	_ok(is_equal_approx(panels[0]["aspect_fn"].call(), 0.75), "arcade/the core's shape, not the glass's")
	_ok(panels[0]["fit_fn"].call() == mon.current_fit() and mon.current_fit().x < 1.0,
		"arcade/starts from the pillarboxed picture on the glass")
	_ok(_fs.open(cab), "arcade/F11 on a cabinet opens")
	_ok(_near_corners(_corners(0), _glass_corners(model.get_builtin_screen(), mon.current_fit())),
		"arcade/starts on the picture inside the glass")
	_settle()
	_ok(_fs._panels[0]["tex"] == frame, "arcade/the window draws the tube's picture")
	_ok(_near(_rect_of(0), TvFullscreen.full_rects([0.75], _view())[0]),
		"arcade/fills the window at the game's shape")

	# A scope game's frame arrives: the monitor shows its half, and so does the window, without reopening.
	mon.main_part = Rect2(0.0, 0.0, 0.5, 1.0)
	mon.scope_part = Rect2(0.5, 0.0, 0.5, 1.0)
	mon.scope_frame_aspect = 8.0 / 3.0
	mon.aspect_override = 8.0 / 3.0
	mon.present(frame, false, false, 0.016)
	_ok(mon.is_cut(), "arcade/the frame is cut for the scope")
	_fs._step(0.05)
	_ok(_fs._panels[0]["region"] == mon.main_part, "arcade/the window follows the cut")
	_ok(is_equal_approx(_fs._panels[0]["aspect_fn"].call(), 4.0 / 3.0), "arcade/at the monitor half's shape")

	# A morph rebuilds the monitor under the overlay: it follows the new quad rather than draw a freed one.
	var gone := MeshInstance3D.new()
	gone.free()
	_fs._panels[0]["mesh"] = gone
	_fs._step(0.05)
	_ok(_fs.is_active() and _fs._panels[0]["mesh"] == model.get_builtin_screen(),
		"arcade/a rebuilt screen is asked for again")
	_fs.close()
	_settle()
	_ok(not _fs.is_active(), "arcade/back on the glass")
	cab.free()
	await _wait(2)
