## The Commodore units' built bodies (UnitBody), with no mods: the C64's and the VIC-20's
## Datasette and 1541 stood side by side, and stills of each from the front three-quarter,
## its door or lid open and shut, and its back.
## Windowed (the pictures are the point):
##
##   "$godot" --path RetroXR --resolution 1280x720 res://DevTools/models/commodore_units_probe.tscn \
##       -- --no-mods --out=<folder>
##
## Prints [units] PASS/FAIL lines, then writes units_<id>_<view>.png.
extends Node3D

const EXPANSION_SCENE := preload("res://Scenes/Objects/expansion.tscn")
const UNITS := ["c64_datasette", "vic20_datasette", "c1541", "vic20_1541"]

var _failures: Array[String] = []
var _cam: Camera3D = null
var _out := ""


func _ok(cond: bool, msg: String) -> void:
	print("[units] %s  %s" % ["PASS" if cond else "FAIL", msg])
	if not cond:
		_failures.append(msg)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _ready() -> void:
	get_tree().create_timer(180.0).timeout.connect(func() -> void:
		print("[units] TIMEOUT")
		_finish())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	await _frames(5)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	_stage()
	var units := {}
	var x := -0.9
	for id: String in UNITS:
		var unit := EXPANSION_SCENE.instantiate() as RetroExpansion
		unit.expansion_id = id
		unit.freeze = true
		add_child(unit)
		unit.global_position = Vector3(x, unit.size().y * 0.5, 0.0)
		x += 0.6
		units[id] = unit
	await _frames(20)
	for id: String in UNITS:
		var unit := units[id] as RetroExpansion
		var shell := unit.get_node_or_null("Shell") as Node3D
		_ok(shell != null and shell.scene_file_path.is_empty(), "%s wears its built body, no mod's shell" % id)
		print("[units] %s: %d triangles" % [id, UnitBody.triangle_count(str(ExpansionCatalog.field_of(id, "body")))])
	await _wait(0.5)
	for id: String in UNITS:
		var unit := units[id] as RetroExpansion
		var c := unit.global_position
		var s := unit.size()
		var r := maxf(s.x, s.z)
		var tape := id.ends_with("datasette")
		var eye := c + (Vector3(-0.55, 0.55, 1.0).normalized() * r * (2.0 if tape else 1.55))
		await _shoot(id, "front34", eye, c, 40.0)
		await _shoot(id, "front", c + Vector3(0.0, s.y * 0.6, r * 1.6), c + Vector3(0.0, 0.0, s.z * 0.3), 38.0)
		await _shoot(id, "back34", c + Vector3(0.6, 0.5, -1.0).normalized() * r * (2.0 if tape else 1.55), c, 40.0)
		if tape:
			unit.call("_on_open_pressed")
			await _wait(1.2)
			_ok(unit.is_tray_open(), "%s: OPEN opens its door" % id)
			await _shoot(id, "lid_open", eye, c, 40.0)
			await _shoot(id, "lid_open_top", c + Vector3(0.0, 0.35, 0.22), c, 40.0)
		else:
			var face := c + Vector3(0.0, 0.0, s.z * 0.5)
			var close_eye := face + Vector3(-0.12, 0.08, 0.26)
			await _shoot(id, "door_open", close_eye, face, 36.0)
			unit.call("_turn_lever", true)
			await _wait(0.4)
			_ok(unit.lever_closed(), "%s: its door shut" % id)
			await _shoot(id, "door_closed", close_eye, face, 36.0)
			unit.call("_turn_lever", false)
			await _wait(0.4)
	_finish()


func _stage() -> void:
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(20, 20)
	floor_mesh.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.36, 0.37, 0.39)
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
	key.rotation_degrees = Vector3(-50.0, -30.0, 0.0)
	key.shadow_enabled = true
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25.0, 150.0, 0.0)
	fill.light_energy = 0.5
	add_child(fill)
	_cam = Camera3D.new()
	_cam.near = 0.005
	add_child(_cam)
	_cam.make_current()


func _shoot(id: String, view: String, eye: Vector3, target: Vector3, fov := 40.0) -> void:
	if _out.is_empty():
		return
	_cam.fov = fov
	_cam.position = eye
	_cam.look_at(target)
	DirAccess.make_dir_recursive_absolute(_out)
	await _frames(20)
	await RenderingServer.frame_post_draw
	var path := _out.path_join("units_%s_%s.png" % [id, view])
	var err := get_viewport().get_texture().get_image().save_png(path)
	print("[units] wrote %s (%s)" % [path, err])


func _finish() -> void:
	print("[units] %s (%d failed)" % ["ALL CHECKS PASSED" if _failures.is_empty() else "FAILURES", _failures.size()])
	for f in _failures:
		print("[units]   failed: %s" % f)
	get_tree().quit(0 if _failures.is_empty() else 1)
