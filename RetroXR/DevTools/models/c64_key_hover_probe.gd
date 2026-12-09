## A C64's key outlines its cap while a pointer hovers it, as a RetroKeyboard's key does.
## The wedge always; with the mods (xenu.c64 enabled) the breadbin too, when its pack has
## set_outline_mesh. Windowed, for the picture:
##
##   "$godot" --path RetroXR --resolution 1280x720 res://DevTools/models/c64_key_hover_probe.tscn -- --out=<folder>
extends Node3D

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")

var _failures: Array[String] = []
var _out := ""
var _cam: Camera3D = null


func _ok(cond: bool, msg: String) -> void:
	print("[c64hover] %s  %s" % ["PASS" if cond else "FAIL", msg])
	if not cond:
		_failures.append(msg)


func _ready() -> void:
	get_tree().create_timer(90.0).timeout.connect(func() -> void:
		print("[c64hover] TIMEOUT")
		_finish())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	await get_tree().process_frame
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	_stage()
	var models: Array[String] = ["c64_wedge"]
	for row: Dictionary in SystemModelRegistry.rows_for("c64"):
		var id := str(row.get("id", ""))
		if id.contains(":") and not models.has(id):
			models.append(id)
	var x := 0.0
	for model_id: String in models:
		await _check(model_id, Vector3(x, 0.0, 0.0))
		x += 0.6
	_finish()


func _check(model_id: String, at: Vector3) -> void:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = "c64"
	sys.model_id = model_id
	sys.freeze = true
	sys.position = at
	add_child(sys)
	for i in 120:
		await get_tree().process_frame
	var buttons: Array = []
	for n in sys.find_children("KeyButton_*", "VRButton", true, false):
		buttons.append(n)
	_ok(not buttons.is_empty(), "%s: has key buttons (%d)" % [model_id, buttons.size()])
	if buttons.is_empty():
		return
	var key: VRButton = null
	for b: VRButton in buttons:
		if str(b.name).ends_with("_A") or str(b.name).to_upper().ends_with("KEYBUTTON_A"):
			key = b
	if key == null:
		key = buttons[buttons.size() / 2]
	var pointer := Node3D.new()
	add_child(pointer)
	key.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.ENTERED, pointer, key, key.global_position, key.global_position))
	for i in 3:
		await get_tree().process_frame
	var outline := key.get("_outline") as Node3D
	var src := outline.get("_source") as MeshInstance3D if outline != null else null
	_ok(outline != null and outline.visible, "%s: hovering %s shows its outline" % [model_id, key.name])
	_ok(src != null and src.visible and src.get_aabb().size.x > 0.005,
		"%s: and the outline is the cap's (%s, %.0f mm across)" % [model_id, src.name if src != null else "none",
		src.get_aabb().size.x * 1000.0 if src != null else 0.0])
	if not _out.is_empty():
		_cam.position = key.global_position + Vector3(0.05, 0.14, 0.12)
		_cam.look_at(key.global_position)
		for i in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(_out)
		get_viewport().get_texture().get_image().save_png(_out.path_join("hover_%s.png" % model_id.replace(":", "_")))
	key.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.EXITED, pointer, key, key.global_position, key.global_position))
	for i in 3:
		await get_tree().process_frame
	_ok(outline != null and not outline.visible, "%s: and hides it when the pointer leaves" % model_id)


func _stage() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.45, 0.47, 0.5)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.9, 0.9, 0.92)
	env.environment.ambient_light_energy = 0.6
	add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-50, 25, 0)
	add_child(key)
	_cam = Camera3D.new()
	_cam.fov = 40.0
	add_child(_cam)
	_cam.make_current()


func _finish() -> void:
	print("[c64hover] %s (%d failed)" % ["ALL CHECKS PASSED" if _failures.is_empty() else "FAILURES", _failures.size()])
	for f in _failures:
		print("[c64hover]   failed: %s" % f)
	get_tree().quit(0 if _failures.is_empty() else 1)
