## menu_on_top_probe — an open menu with the room in the way (MenuOnTop), as it LOOKS.
##
## In the bedroom, each thing is stood between the eye and an open menu and photographed
## twice from the same place: "off" (the option switched off, the control: the menu must be
## COVERED) and "on" (it must be whole). The thing's own part of the picture is compared, so a
## leg where the two look the same says FAIL. WINDOWED (headless draws nothing), and with a
## scratch APPDATA / XDG_DATA_HOME, as it runs a real room, and a scratch USERPROFILE / HOME, or
## the data root's own server settings are read and the servers asked:
##
##     APPDATA=<scratch> USERPROFILE=<scratch> "$godot" --path RetroXR --resolution 1280x720 \
##         res://DevTools/room/menu_on_top_probe.tscn -- --no-mods --out=<dir>
##
## `--rendering-method mobile` before the scene is the Quest's renderer.
##
## `--only=things` / `--only=menus` runs half of it (two at once: a minute each).
##
## `--time` takes no photos: it opens the menu again and again, covered and not, option on and
## off, and FAILS if a covered opening compiles a pipeline. Run it with an empty scratch
## APPDATA and no other Godot running (the counts hold anyway, the milliseconds do not).
extends Node

const SCENE := preload("res://Scenes/BedroomScene.tscn")
const CONSOLE := preload("res://Scenes/Objects/system.tscn")
const HAND := preload("res://Scenes/Objects/hand_poses/hand_rounded_right.tscn")

var _out := ""
var _cam: Camera3D
var _menu: Node3D
var _failed := false
var _worst := 0.0
var _last_frame := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	var timing := "--time" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(_out)
	get_tree().create_timer(150.0).timeout.connect(func() -> void:
		print("[ontop] TIMEOUT")
		get_tree().quit(1))
	add_child(SCENE.instantiate())
	await get_tree().create_timer(10.0).timeout
	for n: Node in get_tree().root.find_children("*", "Node3D", true, false):
		var sc: Script = n.get_script()
		if sc != null and sc.resource_path.ends_with("spawn_menu_controller.gd"):
			_menu = n
			break
	_cam = get_viewport().get_camera_3d()
	if _menu == null or _cam == null:
		print("[ontop] no controller (%s) or camera (%s)" % [_menu, _cam])
		get_tree().quit(1)
		return
	print("[ontop] renderer %s" % RenderingServer.get_current_rendering_method())

	if timing:
		await _time_openings()
		print("[ontop] RESULT: %s" % ("FAIL" if _failed else "PASS"))
		get_tree().quit(1 if _failed else 0)
		return
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	if only != "menus":
		await _things()
	if only != "things":
		await _object_menu()
		await _two_menus()
	print("[ontop] RESULT: %s" % ("FAIL" if _failed else "PASS"))
	get_tree().quit(1 if _failed else 0)


## The spawn menu, with nothing and then each thing in its way.
func _things() -> void:
	await _spawn_menu("clear", null, false)
	var wall := _slab(Vector3(0.5, 0.9, 0.05), Color(0.75, 0.55, 0.4))
	await _spawn_menu("wall", _place(wall, Vector3(-0.3, 0.0, -0.6)), true)
	var glass := _slab(Vector3(0.6, 0.5, 0.05), Color(0.2, 0.9, 0.4, 0.5))
	await _spawn_menu("glass", _place(glass, Vector3(0.1, 0.0, -0.6)), true)
	await _spawn_menu("console", _place(_console(), Vector3(0.1, -0.1, -0.5)), true)
	await _spawn_menu("console_hand_card", _place(_console(), Vector3(0.1, -0.1, -0.5)), true, true)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	_worst = maxf(_worst, (now - _last_frame) / 1000.0)
	_last_frame = now


## Pipelines a frame may have waited for, and the specialized ones, which the engine makes in
## the background for what it has drawn once and draws with the general one meanwhile.
static func _compiled() -> Vector2i:
	var sum := 0
	for kind: int in [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW]:
		sum += RenderingServer.get_rendering_info(kind)
	return Vector2i(sum, RenderingServer.get_rendering_info(
		RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION))


## Going over the room must cost no shader: it compiled 36-44 pipelines at EVERY covered
## opening (2026-12-24). The first openings, uncovered, are the menu's own.
func _time_openings() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	AppPrefs.menus_on_top = false
	for i in 2:
		await _time_one("first", false, false)
	var wall := _place(_slab(Vector3(0.5, 0.5, 0.05), Color(0.75, 0.55, 0.4)), Vector3(0.0, 0.0, 3.0))
	for i in 3:
		for leg: Array in [["covered, on", true, true], ["clear, on", true, false], ["covered, off", false, true]]:
			wall.global_position = _cam.global_transform * Vector3(0.0, 0.0, -0.5 if leg[2] else 3.0)
			await get_tree().create_timer(0.1).timeout
			AppPrefs.menus_on_top = leg[1]
			await _time_one("%d %s" % [i, leg[0]], leg[1], leg[2])
	wall.free()
	await _time_object_menu()


## A console's own menu, open, with a slab put before it and taken away.
func _time_object_menu() -> void:
	AppPrefs.menus_on_top = true
	var console := _place(_console(), Vector3(0.0, -0.45, -0.9))
	await get_tree().create_timer(0.5).timeout
	console.call("toggle_options_ui", _cam)
	await get_tree().create_timer(1.0).timeout
	var slab := _place(_slab(Vector3(0.25, 0.25, 0.04), Color(0.75, 0.55, 0.4)), Vector3(0.0, 0.0, 3.0))
	await get_tree().create_timer(0.5).timeout
	for i in 3:
		var before := _compiled()
		_worst = 0.0
		slab.global_position = _cam.global_transform * Vector3(0.0, 0.0, -0.4)
		await get_tree().create_timer(0.5).timeout
		var made := _compiled() - before
		var covered := _worst
		var engaged := MenuOnTop.is_engaged()
		_worst = 0.0
		slab.global_position = _cam.global_transform * Vector3(0.0, 0.0, 3.0)
		await get_tree().create_timer(0.8).timeout
		var ok := engaged and made.x == 0 and (made.y == 0 or i == 0)
		_failed = _failed or not ok
		print("[ontop] %s %d object menu, covered in %.1f ms, clear again in %.1f, %d pipelines compiled, %d in the background" % [
			"ok  " if ok else "FAIL", i, covered, _worst, made.x, made.y])


func _time_one(leg: String, on: bool, covered: bool) -> void:
	await get_tree().create_timer(0.4).timeout
	var before := _compiled()
	_worst = 0.0
	var began := Time.get_ticks_usec()
	_menu.call("_show_menu")
	var show_ms := (Time.get_ticks_usec() - began) / 1000.0
	await get_tree().create_timer(0.5).timeout
	var made := _compiled() - before
	var opened := _worst
	var engaged := MenuOnTop.is_engaged()
	_worst = 0.0
	_menu.call("_hide_menu")
	await get_tree().create_timer(0.4).timeout
	var ok := engaged == (on and covered) and (made.x == 0 and (made.y == 0 or leg.begins_with("0 ")) or leg == "first")
	_failed = _failed or not ok
	print("[ontop] %s %-14s opens in %.1f ms (script %.1f), closes in %.1f, %d pipelines compiled, %d in the background" % [
		"ok  " if ok else "FAIL", leg, opened, show_ms, _worst, made.x, made.y])


## `at` is from the eye: right, up, back.
func _place(thing: Node3D, at: Vector3) -> Node3D:
	add_child(thing)
	thing.global_transform = Transform3D(_cam.global_basis.orthonormalized(), _cam.global_transform * at)
	return thing


func _slab(size: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	(mesh.mesh as BoxMesh).size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material_override = material
	body.add_child(mesh)
	return body


func _console() -> Node3D:
	var console := CONSOLE.instantiate() as Node3D
	console.set("freeze", true)
	return console


func _spawn_menu(leg: String, thing: Node3D, covered: bool, dressed := false) -> void:
	var shots: Array[Image] = []
	for on: bool in [false, true]:
		AppPrefs.menus_on_top = on
		_menu.call("_show_menu")
		var panel := _menu.get("_viewport_node") as XRToolsViewport2DIn3D
		var hand: Node3D = null
		var card: DropdownPanel = null
		if dressed:
			var controller := XRController3D.new()
			_cam.get_parent().add_child(controller)
			hand = controller
			controller.add_child(HAND.instantiate())
			controller.global_transform = _cam.global_transform * Transform3D(Basis.IDENTITY, Vector3(-0.15, -0.1, -0.45))
			card = DropdownPanel.new()
			panel.add_child(card)
			card.show_for(panel, Rect2(900, 300, 500, 80), [["First choice", 1], ["Second choice", 2], ["Third choice", 3]], 2)
		await get_tree().create_timer(1.5).timeout
		shots.append(await _shoot("%s_%s" % [leg, "on" if on else "off"]))
		if on and MenuOnTop.is_engaged() != covered:
			_failed = true
			print("[ontop] FAIL %s: engaged is %s" % [leg, MenuOnTop.is_engaged()])
		if card != null:
			card.free()
		if hand != null:
			hand.queue_free()
		_menu.call("_hide_menu")
		await get_tree().create_timer(0.5).timeout
	_compare(leg, shots, thing)
	if thing != null:
		thing.queue_free()


## The console's own menu, with a slab between it and the eye.
func _object_menu() -> void:
	var console := _place(_console(), Vector3(0.0, -0.45, -0.9))
	await get_tree().create_timer(0.5).timeout
	console.call("toggle_options_ui", _cam)
	await get_tree().create_timer(0.5).timeout
	var slab := _place(_slab(Vector3(0.25, 0.25, 0.04), Color(0.75, 0.55, 0.4)), Vector3(0.0, 0.0, -0.4))
	var shots: Array[Image] = []
	for on: bool in [false, true]:
		AppPrefs.menus_on_top = on
		await get_tree().create_timer(1.5).timeout
		shots.append(await _shoot("object_menu_%s" % ["on" if on else "off"]))
	_compare("object_menu", shots, slab)


## The spawn menu with its way clear, and a console's menu beside it behind a slab: only that
## one goes over the room, and the spawn menu's 3D tiles stay.
func _two_menus() -> void:
	AppPrefs.menus_on_top = true
	for body: Node in get_children():
		if body is StaticBody3D or body is XRToolsPickable:
			(body as Node3D).global_position.y -= 50.0
	_menu.call("_show_menu")
	var spawn := _menu.get("_viewport_node") as XRToolsViewport2DIn3D
	await get_tree().create_timer(1.0).timeout
	var other: XRToolsViewport2DIn3D = null
	for entry: XRToolsViewport2DIn3D in MenuOnTop._open():
		if entry != spawn:
			other = entry
	if other == null:
		_failed = true
		print("[ontop] FAIL two_menus: the console's menu is not open")
		return
	# Stood aside of the spawn menu, both in the picture.
	var panel := other.get_parent() as Node3D
	panel.set_process(false)
	panel.set_physics_process(false)
	spawn.global_transform = _cam.global_transform * Transform3D(Basis.IDENTITY, Vector3(-0.1, 0.0, -1.3))
	panel.global_transform = _cam.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.95, 0.0, -1.3))
	var slab := _place(_slab(Vector3(0.12, 0.12, 0.04), Color(0.75, 0.55, 0.4)), Vector3(0.6, 0.0, -0.75))
	(spawn.get_scene_instance().call("spawn_view"))._systems_browser.open_system("nes")
	await get_tree().create_timer(6.0).timeout
	await _shoot("two_menus")
	var tiles := 0
	for stage: Node in spawn.find_children("*", "MenuTileStage", true, false):
		for held: Dictionary in (stage as MenuTileStage)._things.values():
			var thing: Variant = held.get("thing")
			if is_instance_valid(thing) and (thing as Node3D).is_visible_in_tree():
				tiles += 1
	var ok := MenuOnTop.is_on_top(other) and not MenuOnTop.is_on_top(spawn) and tiles > 0
	_failed = _failed or not ok
	print("[ontop] %s two_menus: the console's over the room %s, the spawn menu %s, %d of its 3D tiles standing" % [
		"ok  " if ok else "FAIL", MenuOnTop.is_on_top(other), MenuOnTop.is_on_top(spawn), tiles])
	slab.queue_free()


func _shoot(shot: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png(_out.path_join(shot + ".png"))
	return image


## How far apart the two pictures are round the middle of the thing (0-1, mean of the channels).
func _compare(leg: String, shots: Array[Image], thing: Node3D) -> void:
	if thing == null:
		return
	var at := Vector2i(_cam.unproject_position(thing.global_position))
	var sum := 0.0
	var count := 0
	for y in range(at.y - 40, at.y + 40, 4):
		for x in range(at.x - 40, at.x + 40, 4):
			if x < 0 or y < 0 or x >= shots[0].get_width() or y >= shots[0].get_height():
				continue
			var a := shots[0].get_pixel(x, y)
			var b := shots[1].get_pixel(x, y)
			sum += (absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)) / 3.0
			count += 1
	var apart := sum / maxf(1.0, count)
	var ok := apart > 0.05
	_failed = _failed or not ok
	print("[ontop] %s %s: %.3f apart where the thing stands" % ["ok  " if ok else "FAIL", leg, apart])
