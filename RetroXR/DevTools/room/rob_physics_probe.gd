## R.O.B.'s pieces as things in the room, filmed (windowed: a picture is the check).
##   --leg=top    a gyro let go spinning on the table: it stands on its point,
##                precessing wider as it slows, then falls over onto its rim
##   --leg=knock  R.O.B. with the Block Set, turned low from slot 4 into tray 3's
##                stack: the hand sweeps blue and everything on it off; yellow and
##                green stay
##
##   "$godot" --path RetroXR --resolution 960x540 --position 20,20 \
##       res://DevTools/room/rob_physics_probe.tscn -- --leg=top --out=<dir> [--mod]
extends Node3D

const ROB_SCENE := preload("res://Scenes/Objects/peripherals/rob/nes_rob.tscn")

var _out := ""
var _leg := "top"
var _mod := false
var _cam: Camera3D = null
var _frame := 0
var _shot := 0
var _fails: Array[String] = []


func _ok(c: bool, what: String) -> void:
	print("[robphys] %s  %s" % ["PASS" if c else "FAIL", what])
	if not c:
		_fails.append(what)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6).replace("\\", "/")
		elif a.begins_with("--leg="):
			_leg = a.substr(6)
		elif a == "--mod":
			_mod = true
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[robphys] TIMEOUT")
		get_tree().quit(1))
	if _out.is_empty():
		print("[robphys] need --out=")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	if _mod:
		_ok(preload("res://DevTools/room/rob_game_probe.gd").mount_rob_mod(get_tree()), "xenu.rob is mounted")
	_stage()
	if _leg == "knock":
		await _knock()
	else:
		await _top()
	print("[robphys] %d frames in %s; %s" % [_shot, _out, "PASS" if _fails.is_empty() else "FAIL: " + ", ".join(_fails)])
	get_tree().quit(0 if _fails.is_empty() else 1)


func _process(_d: float) -> void:
	_frame += 1
	if _cam != null and _frame % 2 == 0:
		get_viewport().get_texture().get_image().save_jpg(_out.path_join("f%05d.jpg" % _shot), 0.9)
		_shot += 1


func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _stage() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.17, 0.18, 0.2)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.6, 0.62)
	e.ambient_light_energy = 0.8
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-55), deg_to_rad(30), 0)
	sun.shadow_enabled = true
	add_child(sun)
	var floor_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3, 0.1, 3)
	col.shape = box
	floor_body.add_child(col)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box.size
	mesh.mesh = bm
	mesh.material_override = RobPrim.mat(Color(0.36, 0.29, 0.23), 0.8)
	floor_body.add_child(mesh)
	add_child(floor_body)
	floor_body.position = Vector3(0, -0.05, 0)
	_cam = Camera3D.new()
	_cam.fov = 40
	add_child(_cam)
	_cam.current = true


func _top() -> void:
	var gyro := RobSets.make("rob_gyro", {}) as RobGyro
	add_child(gyro)
	gyro.add_to_group("spawned")
	gyro.global_position = Vector3(0, 0.002, 0)
	_cam.global_position = Vector3(0.0, 0.10, 0.26)
	_cam.look_at(Vector3(0, 0.025, 0))
	await _wait(4)
	# Let go at a speed that stands it for a few seconds of film.
	gyro.rpm = RobGyro.STAND_RPM + 180.0
	gyro.freeze = false
	var stood := false
	var fell := false
	for i in 900:
		await get_tree().physics_frame
		stood = stood or gyro.is_standing()
		if stood and not gyro.is_standing() and not gyro.freeze:
			fell = true
			break
	await _wait(120)
	_ok(stood, "spinning, it stood on its point")
	_ok(fell, "slowed, it fell over")


func _knock() -> void:
	var rob := ROB_SCENE.instantiate() as NesRob
	add_child(rob)
	rob.add_to_group("spawned")
	rob.freeze = true
	await _wait(4)
	var pieces := RobSets.spawn("rob_block_set", self, rob.global_transform)
	await _wait(6)
	rob.restore_fields({"turn": 1, "lift": 3, "arms_open": true, "led": false})
	_cam.global_position = Vector3(0.10, 0.26, 0.46)
	_cam.look_at(Vector3(0, 0.07, 0.09))
	rob.switch_slider().set_value(1.0)
	await _wait(60)
	rob.drive.command(RobDecoder.LEFT)
	for i in 240:
		await get_tree().physics_frame
	var loose := 0
	for p: RobPiece in pieces:
		if p is RobBlock and p.mode == RobPiece.FREE:
			loose += 1
	_ok(loose == 3, "turned into the stack at lift 3, three blocks were knocked off (%d)" % loose)
