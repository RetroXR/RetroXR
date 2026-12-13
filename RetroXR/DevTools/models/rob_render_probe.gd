## Stills of R.O.B. and its two sets: an NES R.O.B. with the Gyro Set keyed in (a
## gyro in its hands over the spinner), a Family Computer Robot with the Block Set,
## and close views of the head, the tray and the hands. The stand-ins, or with --mod
## the xenu.rob models (RetroXR/mods/xenu.rob.zip, mounted in-process). Windowed: a
## picture is the check.
##
##   "$godot" --path RetroXR --resolution 1280x720 --position 20,20 \
##       res://DevTools/models/rob_render_probe.tscn -- --out=<dir> [--mod] [--details]
##
## --details instead: R.O.B. raised with its battery cover off and four AA in, seen
## from below; the spinner's D bay the same way; the coiled cord at the top and the
## bottom lift stop; the head tilted up and down; the OFF/ON slide on the back.
extends Node3D

const ROB_SCENE := preload("res://Scenes/Objects/peripherals/rob/nes_rob.tscn")

var _out := ""
var _mod := false
var _cam: Camera3D = null
var _details := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6).replace("\\", "/")
		elif a == "--mod":
			_mod = true
		elif a == "--details":
			_details = true
	get_tree().create_timer(120.0).timeout.connect(func() -> void: get_tree().quit(1))
	if _out.is_empty():
		print("[robrender] need --out=")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	if _mod and not preload("res://DevTools/room/rob_game_probe.gd").mount_rob_mod(get_tree()):
		print("[robrender] FAIL: xenu.rob did not mount")
		get_tree().quit(1)
		return
	if _details:
		await _run_details()
	else:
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


func _stage() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.20, 0.21, 0.23)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.7, 0.72)
	e.ambient_light_energy = 0.8
	env.environment = e
	add_child(env)
	for r: Vector3 in [Vector3(-50, 35, 0), Vector3(40, -140, 0), Vector3(60, 0, 0)]:
		var l := DirectionalLight3D.new()
		l.rotation = Vector3(deg_to_rad(r.x), deg_to_rad(r.y), 0)
		l.light_energy = 0.8 if r.x < 0 else 0.45
		add_child(l)
	_cam = Camera3D.new()
	_cam.fov = 40
	add_child(_cam)
	_cam.current = true


func _run_details() -> void:
	_stage()
	var tag := "mod" if _mod else "prim"
	var rob := ROB_SCENE.instantiate() as NesRob
	add_child(rob)
	rob.add_to_group("spawned")
	rob.freeze = true
	rob.global_position = Vector3(0, 0.6, 0)
	var spinner := RobSets.make("rob_gyro_spinner", {})
	add_child(spinner)
	spinner.add_to_group("spawned")
	spinner.freeze = true
	spinner.global_position = Vector3(0.4, 0.6, 0)
	await _frames(6)
	BatteryBay.fill(rob)
	BatteryBay.fill(spinner)
	await _frames(6)
	# The covers off, set aside.
	for host: Node in [rob, spinner]:
		var slots := CoverSlots.of(host)
		for sock: String in slots.covers():
			var zone := slots.slot(sock)
			var cover := zone.picked_up_object as Node3D
			zone.drop_object()
			if cover is RigidBody3D:
				(cover as RigidBody3D).freeze = true
				cover.global_position = (host as Node3D).global_position + Vector3(0, -0.15, 0.25)
	for n: Node in get_tree().get_nodes_in_group("spawned"):
		if n is RigidBody3D:
			(n as RigidBody3D).freeze = true
	await _frames(6)
	await _shot("%s_bay_aa" % tag, Vector3(0.10, 0.36, 0.12), Vector3(0, 0.6, -0.006))
	await _shot("%s_bay_d" % tag, Vector3(0.48, 0.42, 0.10), Vector3(0.4, 0.6, -0.0146))
	# The cord, from behind and to the side, at the top stop and the bottom one.
	rob.global_position = Vector3(0, 0, 0)
	spinner.global_position = Vector3(2, 0, 0)
	await _frames(4)
	await _shot("%s_cord_top" % tag, Vector3(0.30, 0.20, -0.36), Vector3(0, 0.10, -0.04))
	rob.drive.set_pose(2, 5, true, false)
	rob._apply_pose()
	await _shot("%s_cord_bottom" % tag, Vector3(0.30, 0.20, -0.36), Vector3(0, 0.08, -0.04))
	rob.drive.set_pose(0, 2, true, false)
	rob._apply_pose()
	await _shot("%s_cord_turned" % tag, Vector3(0.30, 0.20, -0.36), Vector3(0, 0.10, -0.02))
	# The head tilted down and up, side on; the slide on the back.
	rob.drive.set_pose(2, 0, true, false)
	rob._apply_pose()
	var tilt := rob.rig("HeadPivot").get_node("TiltGrab") as VRHinge
	for deg: float in [22.5, -22.5]:
		tilt.set_rotation_deg_no_signal(deg)
		await _shot("%s_head_%s" % [tag, "down" if deg > 0 else "up"], Vector3(0.36, 0.24, 0.02), Vector3(0, 0.21, 0.0))
	tilt.set_rotation_deg_no_signal(0.0)
	rob.switch_slider().set_value(1.0)
	await _frames(10)
	# The LED lit (as LED_ON leaves it), close, from above the visor.
	rob.drive.led_on = true
	await _shot("%s_led" % tag, Vector3(0.05, 0.30, 0.13), Vector3(0, 0.235, 0.02))
	await _shot("%s_switch" % tag, Vector3(-0.10, 0.12, -0.20), Vector3(-0.024, 0.042, -0.07))
	print("[robrender] detail stills in %s" % _out)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _shot(shot_name: String, eye: Vector3, at: Vector3) -> void:
	_cam.global_position = eye
	_cam.look_at(at)
	await _frames(6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(shot_name + ".png"))
