## The Commodore 128's primitive (c128_flat), no mods: its 310416 supply's square DIN
## in POWER, the A/V Cable's 8-pin DIN in VIDEO, the 1351 mouse in CONTROL PORT 1, the
## POWER lamp lit, and stills. Windowed (the pictures are the point):
##
##   "$godot" --path RetroXR --resolution 1280x720 res://DevTools/models/c128_flat_probe.tscn \
##       -- --no-mods --out=<folder>
##
## Prints [c128p] PASS/FAIL lines, then c128p_*.png.
extends Node3D

const SYSTEM_SCENE := "res://Scenes/Objects/system.tscn"
const BRICK_SCENE := "res://Scenes/Objects/power/power_brick.tscn"
const AV_SCENE := "res://Scenes/Objects/cables/c128_av_cable.tscn"
const MOUSE_SCENE := "res://Scenes/Objects/peripherals/c1351_mouse.tscn"

var _failures: Array[String] = []
var _cam: Camera3D = null
var _out := ""


func _ok(cond: bool, msg: String) -> void:
	print("[c128p] %s  %s" % ["PASS" if cond else "FAIL", msg])
	if not cond:
		_failures.append(msg)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _v(v: Vector3) -> String:
	return "(%.4f, %.4f, %.4f)" % [v.x, v.y, v.z]


func _ready() -> void:
	get_tree().create_timer(180.0).timeout.connect(func() -> void:
		print("[c128p] TIMEOUT")
		_finish())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	await _frames(5)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	_stage()

	var sys := (load(SYSTEM_SCENE) as PackedScene).instantiate() as RetroSystem
	sys.systemid = "commodore_c128"
	sys.freeze = true
	add_child(sys)
	sys.add_to_group("spawned")
	await _frames(30)
	var model := sys.get_model() as RetroSystemModelC128Flat
	_ok(model != null, "the 128 wears the flat primitive")
	if model == null:
		_finish()
		return

	# The supply, its square DIN in POWER.
	var inlet: DcPort = null
	for n in sys.find_children("*", "Port", true, false):
		if n is DcPort:
			inlet = n as DcPort
	var brick := (load(BRICK_SCENE) as PackedScene).instantiate() as PowerBrick
	brick.brick_id = "c128_power_supply"
	brick.variant = "usa"
	add_child(brick)
	brick.add_to_group("spawned")
	await _frames(5)
	brick.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.42, 0.0413, -0.08))
	if inlet != null and brick.dc_plug != null:
		brick.dc_plug.freeze = false
		inlet.pick_up_object(brick.dc_plug)
		await _frames(30)
		_ok(inlet.picked_up_object == brick.dc_plug, "the 310416's square DIN seats in POWER")
		var pb := sys.global_basis.inverse() * brick.dc_plug.global_basis
		print("[c128p] power plug x %s y %s z %s" % [_v(pb.x), _v(pb.y), _v(pb.z)])

	# The A/V Cable's DIN in VIDEO.
	var av := sys.get_node_or_null("AvMultiOut") as MultiAvPort
	var lead := (load(AV_SCENE) as PackedScene).instantiate()
	add_child(lead)
	lead.add_to_group("spawned")
	await _frames(5)
	var din := lead.get_node("PlugA0") as RigidBody3D
	if av != null:
		din.freeze = false
		av.pick_up_object(din)
		await _frames(30)
		_ok(av.picked_up_object == din, "the A/V Cable's 8-pin DIN seats in VIDEO")
	for i in 2:
		var phono := lead.get_node_or_null("PlugB%d" % i) as RigidBody3D
		if phono != null:
			phono.freeze = true
			phono.global_position = Vector3(-0.06 + 0.03 * i, 0.01, -0.42)

	# The 1351 in CONTROL PORT 1.
	var mouse := (load(MOUSE_SCENE) as PackedScene).instantiate() as RigidBody3D
	add_child(mouse)
	mouse.add_to_group("spawned")
	mouse.freeze = true
	mouse.global_position = Vector3(0.36, 0.013, 0.12)
	var plug: RigidBody3D = null
	for i in 90:
		plug = mouse.get("_cable_plug") as RigidBody3D
		if plug != null:
			break
		await get_tree().process_frame
	if plug != null:
		plug.freeze = false
		sys.call("restore_controller_plug", 0, plug)
		await _frames(40)
		var zone := sys.get_node("ControllerPort1") as XRToolsSnapZone
		_ok(zone.picked_up_object == plug, "the 1351's DE-9 seats in CONTROL PORT 1")

	model.set_power_light(true)
	await _stills()
	_finish()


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
	key.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
	key.shadow_enabled = true
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25.0, 150.0, 0.0)
	fill.light_energy = 0.5
	add_child(fill)
	_cam = Camera3D.new()
	_cam.fov = 40.0
	_cam.near = 0.005
	add_child(_cam)
	_cam.make_current()


func _shoot(file: String, eye: Vector3, target: Vector3, fov := 40.0) -> void:
	if _out.is_empty():
		return
	_cam.fov = fov
	_cam.position = eye
	_cam.look_at(target)
	DirAccess.make_dir_recursive_absolute(_out)
	await _frames(30)
	await RenderingServer.frame_post_draw
	var path := _out.path_join("c128p_%s.png" % file)
	var err := get_viewport().get_texture().get_image().save_png(path)
	print("[c128p] wrote %s (%s)" % [path, err])


func _stills() -> void:
	await _wait(1.0)
	await _shoot("overview", Vector3(0.55, 0.55, 0.75), Vector3(0.08, 0.02, -0.05), 45.0)
	await _shoot("back", Vector3(-0.15, 0.35, -0.85), Vector3(0.05, 0.02, -0.15), 45.0)
	await _shoot("video_din", Vector3(0.06, 0.10, -0.40), Vector3(0.0, 0.02, -0.17), 40.0)
	await _shoot("power", Vector3(0.50, 0.14, -0.30), Vector3(0.22, 0.03, -0.11), 40.0)
	await _shoot("brick", Vector3(0.70, 0.30, 0.15), Vector3(0.42, 0.04, -0.08), 45.0)
	await _shoot("mouse_port", Vector3(0.48, 0.12, 0.25), Vector3(0.22, 0.02, 0.05), 40.0)
	await _shoot("lamp", Vector3(0.30, 0.20, 0.35), Vector3(0.17, 0.03, 0.05), 30.0)


func _finish() -> void:
	print("[c128p] %s (%d failed)" % ["ALL CHECKS PASSED" if _failures.is_empty() else "FAILURES", _failures.size()])
	for f in _failures:
		print("[c128p]   failed: %s" % f)
	get_tree().quit(0 if _failures.is_empty() else 1)
