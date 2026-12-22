## The Apple IIe's primitive (apple2e_primitive) with its two Disk II drives, no mods: the
## computer from the front, over its keys and at its back, a drive with its door up and shut,
## and the set together. Windowed (the pictures are the point):
##
##   "$godot" --path RetroXR --resolution 1280x720 res://DevTools/models/apple2e_probe.tscn \
##       -- --no-mods --out=<folder>
##
## Prints [apple2e] PASS/FAIL lines, then writes apple2e_<what>_<view>.png.
extends Node3D

const EXPANSION_SCENE := preload("res://Scenes/Objects/expansion.tscn")
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const UNITS := ["apple2_disk2", "apple2_disk2_second"]

var _failures: Array[String] = []
var _cam: Camera3D = null
var _out := ""


func _ok(cond: bool, msg: String) -> void:
	print("[apple2e] %s  %s" % ["PASS" if cond else "FAIL", msg])
	if not cond:
		_failures.append(msg)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _ready() -> void:
	get_tree().create_timer(180.0).timeout.connect(func() -> void:
		print("[apple2e] TIMEOUT")
		_finish())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	await _frames(5)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	_stage()
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = "apple2"
	sys.freeze = true
	add_child(sys)
	var units := {}
	for id: String in UNITS:
		var unit := EXPANSION_SCENE.instantiate() as RetroExpansion
		unit.expansion_id = id
		unit.freeze = true
		add_child(unit)
		unit.global_position = Vector3(1.4 + 0.5 * units.size(), unit.size().y * 0.5, 0.0)
		units[id] = unit
	await _frames(30)
	_ok(sys.get_model() is RetroSystemModelApple2e, "the Apple II wears the IIe")
	print("[apple2e] disk_ii: %d triangles" % UnitBody.triangle_count("disk_ii"))
	var c := sys.global_position
	await _shoot("iie", "front34", c + Vector3(-0.42, 0.42, 0.72), c + Vector3(0.0, 0.05, 0.0))
	await _shoot("iie", "keys", c + Vector3(0.0, 0.42, 0.36), c + Vector3(0.0, 0.08, 0.13))
	await _shoot("iie", "side", c + Vector3(0.95, 0.09, 0.0), c + Vector3(0.0, 0.06, 0.0), 32.0)
	await _shoot("iie", "back", c + Vector3(0.0, 0.16, -0.62), c + Vector3(0.0, 0.05, -0.2))
	await _shoot("iie", "jacks", c + Vector3(-0.11, 0.07, -0.44), c + Vector3(0.115, 0.03, -0.22) * Vector3(1, 1, 1), 30.0)
	var unit := units[UNITS[0]] as RetroExpansion
	var u := unit.global_position
	var face := u + Vector3(0.0, 0.0, 0.11)
	await _shoot("disk2", "front34_open", u + Vector3(-0.2, 0.16, 0.38), u)
	await _shoot("disk2", "back34", u + Vector3(-0.24, 0.16, -0.36), u)
	unit.call("_turn_lever", true)
	await _wait(0.4)
	_ok(unit.lever_closed(), "the drive's door shuts")
	await _shoot("disk2", "front_shut", face + Vector3(-0.09, 0.06, 0.26), face)
	# As it stood: the drives on the lid, beside each other.
	sys.position = Vector3(-1.2, 0.0, 0.0)
	await _frames(3)
	for id: String in UNITS:
		var d := units[id] as RetroExpansion
		d.global_position = sys.global_position + Vector3(-0.08 if id == UNITS[0] else 0.08, 0.11534 + d.size().y * 0.5, -0.102)
	await _frames(10)
	await _shoot("set", "front34", sys.global_position + Vector3(-0.45, 0.5, 0.85), sys.global_position + Vector3(0.0, 0.1, 0.0))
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
	var path := _out.path_join("apple2e_%s_%s.png" % [id, view])
	var err := get_viewport().get_texture().get_image().save_png(path)
	print("[apple2e] wrote %s (%s)" % [path, err])


func _finish() -> void:
	print("[apple2e] %s (%d failed)" % ["ALL CHECKS PASSED" if _failures.is_empty() else "FAILURES", _failures.size()])
	for f in _failures:
		print("[apple2e]   failed: %s" % f)
	get_tree().quit(0 if _failures.is_empty() else 1)
