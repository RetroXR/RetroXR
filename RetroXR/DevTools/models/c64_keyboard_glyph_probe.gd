## The C64 wedge bound to the real keyboard by pointing at it and pressing F3 (PhysicalKeyboard's desktop
## verb, the DesktopKeyboardBind autoload), and stills of the glyph that shows it is bound. Windowed:
##
##   "$godot" --path RetroXR --resolution 1280x720 res://DevTools/models/c64_keyboard_glyph_probe.tscn \
##       -- --no-mods --out=<folder>
##
## Prints [kglyph] PASS/FAIL lines, then kglyph_pointed.png (the hint), kglyph_bound.png, kglyph_bound_front.png.
extends Node3D

const CONSOLE := "c64"
const MODEL_ID := "c64_wedge"
const MENU_SCRIPT := "res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"

var _failures: Array[String] = []
var _cam: Camera3D = null
var _out := ""


func _ok(cond: bool, msg: String) -> void:
	print("[kglyph] %s  %s" % ["PASS" if cond else "FAIL", msg])
	if not cond:
		_failures.append(msg)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[kglyph] TIMEOUT")
		_finish())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	await _frames(5)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	_stage()
	# Hints on for the stills (the player's own choice may be off), and no use counted to their file.
	HeldHint.persist_uses = false
	AppPrefs.show_hints = true
	var menu := Node3D.new()
	menu.name = "SpawnMenuStandIn"
	add_child(menu)
	menu.set_script(load(MENU_SCRIPT))
	menu.set_process(false)
	menu.set_physics_process(false)
	menu.set_process_input(false)
	menu.set_process_unhandled_input(false)
	var token := ""
	for item: Dictionary in SpawnCatalog.items_for(CONSOLE):
		if str(item.get("kind", "")) == "system" and str(item.get("model_id", "")) == MODEL_ID:
			token = SpawnCatalog.spawn_token(CONSOLE, item)
	var known := {}
	for n in get_tree().get_nodes_in_group("spawned"):
		known[n] = true
	await menu.call("_on_spawn_requested", token)
	var sys: RetroSystem = null
	for waited in 300:
		for n in get_tree().get_nodes_in_group("spawned"):
			if not known.has(n) and n is RetroSystem:
				sys = n
		if sys != null:
			break
		await get_tree().process_frame
	_ok(sys != null and sys.model_id == MODEL_ID, "the spawn menu spawns the wedge")
	if sys == null:
		_finish()
		return
	sys.freeze = true
	sys.global_transform = Transform3D.IDENTITY
	await _frames(30)

	# The crosshair on it, as a player standing at the table.
	_aim(Vector3(0.0, 0.42, 0.55), Vector3(0.0, 0.03, 0.0))
	await get_tree().physics_frame
	await _frames(3)
	_ok(PhysicalKeyboard.pointed_computer(get_viewport()) == sys, "the crosshair on the 64 points at it")
	var hint := sys.get_node_or_null("HeldHint") as HeldHint
	_ok(hint != null and hint.visible, "pointing at it shows its hint")
	if hint != null:
		print("[kglyph] hint rows %s, show_hints %s, uses %s, at %s" % [str(hint._rows), str(AppPrefs.show_hints),
			str(AppPrefs.hint_uses), str(hint.global_position)])
	await _shoot("pointed")
	_press(KEY_F3)
	await _frames(4)
	_ok(PhysicalKeyboard.bound_to(sys), "F3 binds the keyboard to it")
	var glyph := sys.get_node_or_null(PhysicalKeyboard.GLYPH_NODE) as Label3D
	_ok(glyph != null and glyph.visible, "its glyph shows")
	if glyph != null:
		print("[kglyph] glyph at %s (local), alpha %.2f" % [str(glyph.position), glyph.modulate.a])
	await _shoot("bound")
	_aim(Vector3(0.12, 0.16, 0.42), Vector3(0.0, 0.03, 0.08))
	await _shoot("bound_front")
	_aim(Vector3(0.0, 0.42, 0.55), Vector3(0.0, 0.03, 0.0))
	await get_tree().physics_frame
	await _frames(3)
	_press(KEY_F3)
	await _frames(4)
	_ok(not PhysicalKeyboard.bound_to(sys), "F3 again unbinds it")
	await _frames(2)
	_ok(sys.get_node_or_null(PhysicalKeyboard.GLYPH_NODE) == null, "and the glyph goes")
	_finish()


func _press(keycode: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = keycode
		e.pressed = down
		Input.parse_input_event(e)


func _aim(eye: Vector3, at: Vector3) -> void:
	_cam.position = eye
	_cam.look_at(at)


func _stage() -> void:
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = BoxShape3D.new()
	(floor_shape.shape as BoxShape3D).size = Vector3(8.0, 0.2, 8.0)
	floor_shape.position = Vector3(0.0, -0.1, 0.0)
	floor_body.add_child(floor_shape)
	add_child(floor_body)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(20, 20)
	floor_mesh.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.36, 0.30, 0.24)
	mat.roughness = 0.9
	floor_mesh.material_override = mat
	add_child(floor_mesh)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.45, 0.47, 0.5)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.85, 0.9)
	env.environment.ambient_light_energy = 0.6
	add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
	key.shadow_enabled = true
	add_child(key)
	_cam = Camera3D.new()
	_cam.fov = 42.0
	_cam.near = 0.005
	add_child(_cam)
	_cam.make_current()


func _shoot(file: String) -> void:
	await _frames(30)
	if _out.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(_out)
	await RenderingServer.frame_post_draw
	var path := _out.path_join("kglyph_%s.png" % file)
	var err := get_viewport().get_texture().get_image().save_png(path)
	print("[kglyph] wrote %s (%s)" % [path, err])


func _finish() -> void:
	print("[kglyph] %s (%d failed)" % ["ALL CHECKS PASSED" if _failures.is_empty() else "FAILURES", _failures.size()])
	for f in _failures:
		print("[kglyph]   failed: %s" % f)
	get_tree().quit(0 if _failures.is_empty() else 1)
