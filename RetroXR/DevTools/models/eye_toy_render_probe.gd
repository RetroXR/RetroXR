## Renders the EyeToy stand-in on its own and plugged into a PlayStation 2's front
## USB socket, its head level and tilted, and prints where its lens looks -- so the
## build is checked by numbers as well as by eye.
##
##     "$godot" --path RetroXR --resolution 320x240 --position 20,20 \
##         res://DevTools/models/eye_toy_render_probe.tscn -- --out=<dir>
##
## Windowed: the headless renderer returns a blank image at the right size.
extends Node

var out_dir := ""


func _ready() -> void:
	out_dir = OS.get_user_data_dir()
	for arg in OS.get_cmdline_user_args():
		if str(arg).begins_with("--out="):
			out_dir = str(arg).trim_prefix("--out=").replace("\\", "/")
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[eyetoyrender] TIMEOUT")
		get_tree().quit(1))
	get_tree().current_scene = self
	_run()


func _run() -> void:
	AppPrefs.power_simulation = false
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.30, 0.31, 0.34)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.55, 0.58)
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	add_child(sun)
	_add_floor()

	var ps2 := preload("res://Scenes/Objects/system.tscn").instantiate() as RetroSystem
	ps2.systemid = "ps2"
	add_child(ps2)
	ps2.global_position = Vector3(0.0, 0.0, 0.0)
	ps2.freeze = true
	var cam := (load("res://Scenes/Objects/peripherals/eye_toy.tscn") as PackedScene).instantiate() as EyeToy
	add_child(cam)
	cam.freeze = true
	for i in range(10):
		await get_tree().process_frame
	# On the floor in front of the console, looking out the way the console does.
	cam.global_position = Vector3(0.25, 0.0, 0.25)
	ps2.restore_controller_plug(RetroSystem.USB_SLOT_BASE, cam.get_plug())
	for i in range(90):
		await get_tree().physics_frame
	print("[eyetoyrender] plugged: host %s, socket %d" % [cam.host != null, cam.socket_index() + 1])
	var eye := cam.eye()
	print("[eyetoyrender] lens looks along %s (the camera's +Z is %s)" % [
		-eye.global_basis.z, cam.global_basis.z])

	var sv := SubViewport.new()
	sv.size = Vector2i(1400, 900)
	sv.own_world_3d = false
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var view := Camera3D.new()
	view.fov = 40.0
	sv.add_child(view)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	for i in range(20):
		await get_tree().process_frame

	var mid := cam.global_position + Vector3(0, 0.025, 0)
	await _shot(sv, view, mid + Vector3(0.12, 0.08, 0.22), mid, "eyetoy_front.png")
	await _shot(sv, view, mid + Vector3(-0.22, 0.06, 0.02), mid, "eyetoy_side.png")
	await _shot(sv, view, mid + Vector3(0.06, 0.16, -0.18), mid, "eyetoy_back.png")
	await _shot(sv, view, Vector3(0.6, 0.45, 0.8), Vector3(0.05, 0.05, 0.05), "eyetoy_plugged.png")
	cam.set_tilt_degrees(EyeToy.TILT_UP_DEG)
	print("[eyetoyrender] tilted up: lens looks along %s" % -eye.global_basis.z)
	await _shot(sv, view, mid + Vector3(-0.22, 0.06, 0.02), mid, "eyetoy_side_tilted.png")
	get_tree().quit(0)


func _add_floor() -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8, 0.06, 8)
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = box.size
	mesh.mesh = cube
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.62, 0.6, 0.56)
	mat.roughness = 0.9
	mesh.material_override = mat
	body.add_child(mesh)
	add_child(body)
	body.global_position = Vector3(0, -0.03, 0)


func _shot(sv: SubViewport, view: Camera3D, eye: Vector3, target: Vector3, file: String) -> void:
	view.look_at_from_position(eye, target, Vector3.UP)
	view.current = true
	for i in range(8):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	var path := out_dir.path_join(file)
	var img := sv.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(path)
	print("[eyetoyrender] wrote %s" % path)
