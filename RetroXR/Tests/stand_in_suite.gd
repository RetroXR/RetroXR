## What the HyperScan's and the Arcadia 2001's suites share: spawning a console, its media and its
## accessories, saving a room and loading it back. No scene beside it: not a suite.
##
## Run windowed with `-- --shots=<folder>`, _shoot() also saves a picture.
extends "res://Tests/test_suite.gd"

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")

var platform := ""
var _spawned: Array = []
var _shots := ""


func _begin(tag: String, systemid: String) -> void:
	suite_tag = tag
	platform = systemid
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_shots = arg.trim_prefix("--shots=")
	get_tree().create_timer(200.0).timeout.connect(func() -> void:
		print("[%s] FAIL  timed out" % suite_tag)
		get_tree().quit(1))


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _spawn(model_id := "", at := Vector3(0, 1, 0)) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = platform
	sys.model_id = model_id
	sys.position = at
	sys.freeze = true
	add_child(sys)
	sys.add_to_group("spawned")
	_spawned.append(sys)
	await _wait(30)
	return sys


func _thing(scene: PackedScene, at := Vector3(0.5, 1, 0.6)) -> Node3D:
	var thing := scene.instantiate() as Node3D
	thing.position = at
	thing.set("freeze", true)
	add_child(thing)
	thing.add_to_group("spawned")
	_spawned.append(thing)
	await _wait(20)
	return thing


func _game(file: String) -> RetroCartridge:
	var cart := CART_SCENE.instantiate() as RetroCartridge
	cart.systemid = platform
	cart.rom_path = "/roms/%s/%s" % [platform, file]
	cart.game_label = file
	cart.position = Vector3(0.6, 2.5, 0)
	cart.freeze = true
	add_child(cart)
	cart.add_to_group("spawned")
	_spawned.append(cart)
	await _wait(10)
	return cart


## A disc from the menu's own maker, or a cartridge scene set as one.
func _disc(file: String) -> RetroCartridge:
	var disc := (load("res://Scenes/Objects/media/disc.tscn") as PackedScene).instantiate() as RetroCartridge
	disc.systemid = platform
	disc.rom_path = "/roms/%s/%s" % [platform, file]
	disc.game_label = file
	disc.position = Vector3(0.6, 2.5, 0)
	disc.freeze = true
	add_child(disc)
	disc.add_to_group("spawned")
	_spawned.append(disc)
	await _wait(10)
	return disc


## Every surface's triangles under `root`.
static func triangles(root: Node) -> int:
	var n := 0
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(i)
			var index: Variant = arrays[Mesh.ARRAY_INDEX]
			n += ((index as PackedInt32Array).size() if index is PackedInt32Array and not (index as PackedInt32Array).is_empty() else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return n


## The box the solids under `root` fill, in root's frame, mm.
static func bounds(root: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var at := root.global_transform.affine_inverse() * mi.global_transform * mi.get_aabb()
		box = at if first else box.merge(at)
		first = false
	return AABB(box.position * 1000.0, box.size * 1000.0)


func _save_and_load(room: String) -> void:
	var sp := ScenePersistence.new(room)
	sp.save_slot(self, "a")
	ScenePersistence.flush_pending_writes()
	await _wait(10)
	await _clear()
	sp.load_slot_async(self, "a")
	await _wait_until(func() -> bool:
		return get_tree().get_nodes_in_group("spawned").any(func(n: Node) -> bool: return n is RetroSystem and (n as RetroSystem).systemid == platform), 15.0)
	await _secs(2.0)
	for n in get_tree().get_nodes_in_group("spawned"):
		_spawned.append(n)


func _loaded(what: Callable) -> Node:
	for n in get_tree().get_nodes_in_group("spawned"):
		if not n.is_queued_for_deletion() and what.call(n):
			return n
	return null


func _forget(room: String) -> void:
	var dir := ProjectSettings.globalize_path("user://scenes/%s" % room)
	if DirAccess.dir_exists_absolute(dir):
		for f in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(f))
		DirAccess.remove_absolute(dir)


func _floor() -> StaticBody3D:
	var ground := StaticBody3D.new()
	var slab := CollisionShape3D.new()
	slab.shape = BoxShape3D.new()
	(slab.shape as BoxShape3D).size = Vector3(20.0, 0.2, 20.0)
	ground.add_child(slab)
	ground.position = Vector3(0.0, 0.9, 0.0)
	add_child(ground)
	return ground


func _clear() -> void:
	for n: Variant in _spawned:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_spawned.clear()
	await _wait(8)


func _shoot(shot: String, at: Vector3, from: Vector3, fov := 28.0) -> void:
	if _shots.is_empty():
		return
	if get_node_or_null("Studio") == null:
		var studio := Node3D.new()
		studio.name = "Studio"
		add_child(studio)
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color(0.46, 0.49, 0.53)
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color.WHITE
		env.environment.ambient_light_energy = 0.45
		studio.add_child(env)
		for turn: Vector3 in [Vector3(-50, 35, 0), Vector3(-25, -140, 0)]:
			var sun := DirectionalLight3D.new()
			sun.rotation_degrees = turn
			sun.light_energy = 0.9 if turn.y > 0.0 else 0.4
			studio.add_child(sun)
	var cam := Camera3D.new()
	cam.near = 0.01
	cam.fov = fov
	add_child(cam)
	cam.look_at_from_position(from, at)
	cam.current = true
	await _wait(8)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(shot + ".png"))
	cam.queue_free()
