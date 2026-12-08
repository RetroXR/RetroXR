## The little worlds in the tiles' boxes (MenuTileStage's scenery), on their own:
## the eight scenes in boxes as a tile digs them, a block standing in each where a
## thing would, and the camera moving side to side as a head does, so the layers'
## parallax shows. The robot gamer walks through one. Checks that every card stands
## behind the thing's deepest point and inside its box, and writes every fourth frame for a video when given --out=DIR.
##
##   "$godot" --path RetroXR res://DevTools/room/tile_scenery_probe.tscn --resolution 960x540 -- --out=C:/tmp/frames
##
## Windowed, never --headless: the dummy renderer draws nothing.
extends Node3D

const TileScenes := preload("res://Scripts/UI/spawn_menu/tile_scene_variants.gd")
const WIDE := 0.176
const TALL := 0.178
const DEPTH := 0.075
const SECONDS := 16.0

var _stage: MenuTileStage
var _camera: Camera3D
var _t := 0.0
var _frame := 0
var _out := ""
var _fails := 0


func _ready() -> void:
	# The start-up card covers the view; nothing here loads.
	LoadingOverlay.suspend()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(_out)
	get_tree().create_timer(SECONDS + 20.0).timeout.connect(func() -> void:
		print("[probe] safety quit")
		get_tree().quit(2))
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.11, 0.12, 0.14)
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 25, 0)
	add_child(sun)
	MenuTileStage.prepare_shared()
	_stage = MenuTileStage.new()
	var count := TileScenes.ALL.size()
	for i in count:
		var flat := Vector2((i % 4 - 1.5) * (WIDE + 0.03), (0.5 - i / 4) * (TALL + 0.03))
		_make_box(i, flat)
	_camera = Camera3D.new()
	_camera.fov = 50.0
	add_child(_camera)
	_place_camera()
	print("[probe] %d scenes dressed, %d failures" % [count, _fails])


func _make_box(i: int, flat: Vector2) -> void:
	var key := "probe|%d" % i
	_stage._scene_of[key] = i
	var margin := _stage._scenery_margin(DEPTH)
	var cubby := MeshInstance3D.new()
	cubby.mesh = MenuTileStage._make_cubby_mesh()
	cubby.material_override = MenuTileStage._cubby_material
	cubby.transform = Transform3D(Basis.from_scale(Vector3(WIDE, TALL, DEPTH + margin)), Vector3(flat.x, flat.y, 0.0))
	add_child(cubby)
	_stage._cubbies[key] = cubby
	_stage._dress(key, cubby, WIDE, TALL, DEPTH, margin)
	# A block where a thing stands at rest, the size of a cartridge in its tile:
	# centered, its back at 80 % of the dug depth.
	var thing := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(WIDE * 0.62, TALL * 0.86, DEPTH * 0.8)
	thing.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.8, 0.86)
	thing.material_override = mat
	thing.position = Vector3(flat.x, flat.y, -(DEPTH * 0.8 * 0.5 + 0.006))
	_stage._things[key] = {"thing": thing, "kind": "cartridge",
		"box": AABB(-box.size * 0.5 / 0.88, box.size / 0.88)}
	add_child(thing)
	# Every card behind the thing's back and inside the box.
	var holder := cubby.get_node("Scenery") as Node3D
	var thing_back := DEPTH * 0.8 + 0.006
	for card: Node in holder.get_children():
		var z := -(card as Node3D).position.z * (DEPTH + margin)
		if z <= thing_back or z > DEPTH + margin:
			_fails += 1
			print("[probe] FAIL %s/%s at %.4f m, thing back %.4f, box %.4f" % [
				TileScenes.ALL[i]["name"], card.name, z, thing_back, DEPTH + margin])
	if i == 0:
		_stage._robot_stop = _stage._cameo_stop(key, holder)
		print("[probe] the robot stops %.3f of the way across" % _stage._robot_stop)
		if _stage._robot_stop < 0.0:
			_fails += 1
		_stage._robot_key = key
		_stage._robot = MeshInstance3D.new()
		_stage._robot.mesh = MenuTileStage._card_mesh
		_stage._robot.material_override = MenuTileStage._robot_material_made()
		holder.add_child(_stage._robot)


func _place_camera() -> void:
	# A head a little over half a meter out, moving 12 cm side to side and a little up and down.
	var a := _t / SECONDS * TAU
	_camera.position = Vector3(sin(a) * 0.12, cos(a * 2.0) * 0.03, 0.95)
	_camera.look_at(Vector3(0, 0, -0.05))


func _process(delta: float) -> void:
	_t += delta
	_place_camera()
	if not _stage._robot_key.is_empty():
		_stage._walk_robot(delta)
	if not _out.is_empty() and _frame % 4 == 0 and _t > 0.3:
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/f_%04d.png" % [_out, _frame / 4])
	_frame += 1
	if _t >= SECONDS:
		print("[probe] done: %d frames, %d failures" % [_frame, _fails])
		get_tree().quit(1 if _fails > 0 else 0)
