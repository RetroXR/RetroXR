## The bedroom's lamps, boomboxes, plants and clocks (BedroomDecor) in the renderer a player has: all fifteen on a shelf,
## then the lamps in a dim corner switched on, off and (the halogen) low.
##
##     "$godot" --path RetroXR --resolution 1600x900 --position 20,20 \
##         res://DevTools/room/decor_probe.tscn -- --out=C:/path/to/stills
##
## Windowed, never --headless: the dummy renderer draws nothing. `--rendering-method mobile` is the Quest's look (the
## lamps only glow). An APPDATA of its own keeps the player's mods out of it.
extends Node3D

var _out := ""
var _env := Environment.new()
var _key := DirectionalLight3D.new()
var _cam := Camera3D.new()


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(_out)
	get_tree().create_timer(90.0).timeout.connect(func() -> void: get_tree().quit(2))
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.32, 0.33, 0.36)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.62, 0.62, 0.66)
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	_key.rotation_degrees = Vector3(-48, -32, 0)
	_key.shadow_enabled = true
	add_child(_key)
	_slab(Vector3(6, 0.1, 1.2), Vector3(0, -0.05, 0), Color(0.42, 0.29, 0.19))
	_slab(Vector3(6, 2.6, 0.1), Vector3(0, 0.6, -0.65), Color(0.66, 0.66, 0.62))
	add_child(_cam)
	_cam.current = true
	_cam.fov = 40
	var groups := {"lamps": [], "boomboxes_clocks": [], "plants": []}
	for id: String in ScenePersistence.BEDROOM_DECOR_IDS:
		var g := "lamps" if id.begins_with("lamp") else ("plants" if id.begins_with("plant") else "boomboxes_clocks")
		(groups[g] as Array).append(id)
	for g: String in groups:
		_light(0.7, 1.4)
		var ids: Array = groups[g]
		var pieces: Array[BedroomDecor] = []
		for i in ids.size():
			var p := (load("res://Scenes/Objects/decor/%s.tscn" % ids[i]) as PackedScene).instantiate() as BedroomDecor
			p.position = Vector3((i - (ids.size() - 1) * 0.5) * 0.42, 0.01, 0)
			add_child(p)
			pieces.append(p)
		_cam.look_at_from_position(Vector3(0, 0.5, 0.75 + ids.size() * 0.3), Vector3(0, 0.17, 0))
		await _shot(g)
		if g == "lamps":
			_light(0.12, 0.0)
			await _shot("lamps_dim_on")
			for p in pieces:
				p.lamp_switch().press("the probe")
			await _shot("lamps_dim_off")
			pieces[-1].lamp_switch().press("the probe")
			await _shot("halogen_low")
		for p in pieces:
			p.free()
	get_tree().quit(0)


func _light(ambient: float, key: float) -> void:
	_env.ambient_light_energy = ambient
	_env.background_energy_multiplier = ambient
	_key.light_energy = key
	_key.visible = key > 0.0


func _slab(size: Vector3, at: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	mesh.material_override = mat
	body.add_child(mesh)
	body.position = at
	add_child(body)


func _shot(shot_name: String) -> void:
	# Off a headset the loading screen is a flat CanvasLayer over everything.
	for layer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	# Long enough for the streamed textures to arrive.
	for i in 90:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var path := _out.path_join(shot_name + ".png")
	var err := get_viewport().get_texture().get_image().save_png(path)
	print("[probe] %s: %s" % [path, error_string(err)])
