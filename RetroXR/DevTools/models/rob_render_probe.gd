## Stills of R.O.B. and its two sets: an NES R.O.B. with the Gyro Set keyed in (a
## gyro in its hands over the spinner), a Family Computer Robot with the Block Set,
## and close views of the head, the tray and the hands. The stand-ins, or with --mod
## the xenu.rob models (RetroXR/mods/xenu.rob.zip, mounted in-process). Windowed: a
## picture is the check.
##
##   "$godot" --path RetroXR --resolution 1280x720 --position 20,20 \
##       res://DevTools/models/rob_render_probe.tscn -- --out=<dir> [--mod]
extends Node3D

const ROB_SCENE := preload("res://Scenes/Objects/peripherals/rob/nes_rob.tscn")

var _out := ""
var _mod := false
var _cam: Camera3D = null


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6).replace("\\", "/")
		elif a == "--mod":
			_mod = true
	get_tree().create_timer(120.0).timeout.connect(func() -> void: get_tree().quit(1))
	if _out.is_empty():
		print("[robrender] need --out=")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	if _mod and not preload("res://DevTools/room/rob_gyromite_probe.gd").mount_rob_mod(get_tree()):
		print("[robrender] FAIL: xenu.rob did not mount")
		get_tree().quit(1)
		return
	await _run()
	get_tree().quit(0)


func _run() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.20, 0.21, 0.23)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.6, 0.62)
	e.ambient_light_energy = 0.7
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-50), deg_to_rad(35), 0)
	sun.shadow_enabled = true
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation = Vector3(deg_to_rad(-25), deg_to_rad(-140), 0)
	fill.light_energy = 0.35
	add_child(fill)
	var floor_mesh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(4, 4)
	floor_mesh.mesh = pm
	floor_mesh.material_override = RobPrim.mat(Color(0.36, 0.30, 0.25), 0.85)
	add_child(floor_mesh)
	_cam = Camera3D.new()
	_cam.fov = 40
	add_child(_cam)
	_cam.current = true

	var rob := ROB_SCENE.instantiate() as NesRob
	add_child(rob)
	rob.add_to_group("spawned")
	rob.freeze = true
	var fc := ROB_SCENE.instantiate() as NesRob
	fc.variant = "hvc"
	add_child(fc)
	fc.add_to_group("spawned")
	fc.freeze = true
	fc.global_position = Vector3(0.6, 0, 0)
	await _frames(4)
	var gyro_set := RobSets.spawn("rob_gyro_set", self, rob.global_transform)
	RobSets.spawn("rob_block_set_hvc", self, fc.global_transform)
	await _frames(6)
	# The NES robot holding a gyro over the spinner, the arms closed on it.
	var gyro: RobGyro = null
	var holder: RobGyroHolder = null
	for p: RobPiece in gyro_set:
		if p is RobGyroHolder:
			holder = p
	gyro = holder.occupant("GyroSeat4Anchor") as RobGyro
	rob.drive.arm_stop_deg = rob.arm_stop_deg()
	rob.drive.set_pose(4, 1, false, true)
	rob._apply_pose()
	gyro.rob_take(rob)
	rob.adopt_held(gyro)
	rob._led_glow.visible = true
	# The Famicom robot over block tray 3, a block in its hands.
	fc.drive.arm_stop_deg = fc.arm_stop_deg()
	fc.drive.set_pose(2, 3, true, false)
	fc._apply_pose()
	await _frames(10)
	var tag := "mod" if _mod else "prim"
	await _shot("%s_nes_gyro_set" % tag, Vector3(0.38, 0.32, 0.42), Vector3(0.0, 0.11, 0.0))
	await _shot("%s_nes_back" % tag, Vector3(-0.30, 0.30, -0.42), Vector3(0.0, 0.11, 0.0))
	await _shot("%s_hvc_block_set" % tag, Vector3(0.6 + 0.34, 0.30, 0.44), Vector3(0.6, 0.10, 0.0))
	await _shot("%s_head" % tag, Vector3(0.10, 0.27, 0.22), Vector3(0.0, 0.21, 0.02))
	await _shot("%s_hands" % tag, Vector3(-0.18, 0.22, -0.05), rob.hold_xform().origin)
	await _shot("%s_both" % tag, Vector3(0.3, 0.55, 0.95), Vector3(0.3, 0.08, 0.0))
	print("[robrender] stills in %s" % _out)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _shot(shot_name: String, eye: Vector3, at: Vector3) -> void:
	_cam.global_position = eye
	_cam.look_at(at)
	await _frames(6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(shot_name + ".png"))
