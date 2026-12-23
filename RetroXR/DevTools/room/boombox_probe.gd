## The boomboxes (Boombox) in the renderer a player has: shut and playing, open with a cassette and a CD standing in
## them, and from behind and below with the battery cover off.
##
##     "$godot" --path RetroXR --resolution 1600x900 --position 20,20 \
##         res://DevTools/room/boombox_probe.tscn -- --out=C:/path/to/stills [--frames]
##
## Windowed, never --headless. The keys are pressed as a hand presses them; a stand-in for libVLC says it plays.
## `--frames` also writes the run as numbered frames (frames/0000.png on), for a clip.
extends Node3D

const KINDS := ["silver", "cd", "red"]
const AT := {"silver": Vector3(-0.52, 0.0, 0.0), "cd": Vector3(0.0, 0.0, 0.0), "red": Vector3(0.44, 0.0, 0.0)}

var _out := ""
var _frames := false
var _n := 0
var _cam := Camera3D.new()
var _box := {}


class FakeVlc extends RefCounted:
	var _from := 0
	var _length := 180000
	func open(_path: String, _dvd: bool) -> bool:
		_from = Time.get_ticks_msec()
		return true
	func get_time() -> int: return Time.get_ticks_msec() - _from
	func get_length() -> int: return _length
	func set_position(_f: float) -> void: pass
	func play() -> void: pass
	func stop() -> void: pass
	func set_volume(_v: int) -> void: pass
	func set_paused(_p: bool) -> void: pass
	func update_frame() -> void: pass
	func read_audio(_c: int) -> PackedVector2Array: return PackedVector2Array()
	func get_texture() -> Texture2D: return null
	func shutdown() -> void: pass


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		_frames = _frames or a == "--frames"
	DirAccess.make_dir_recursive_absolute(_out.path_join("frames") if _frames else _out)
	get_tree().create_timer(100.0).timeout.connect(func() -> void: get_tree().quit(2))
	MusicLengths.test_mode = true
	_room()
	for kind: String in KINDS:
		var b := (load("res://Scenes/Objects/decor/boombox_%s.tscn" % kind) as PackedScene).instantiate() as Boombox
		b.freeze = true
		b.position = AT[kind]
		add_child(b)
		b._vlc = FakeVlc.new()
		_box[kind] = b
		b.restore_media(_medium("audio_cassette", "Mixtape"))
	_box["cd"].restore_media(_medium("audio_disc", "Greatest Hits"))
	_look(Vector3(0.0, 0.42, 1.25), Vector3(-0.02, 0.1, 0.0))
	await _wait(100)
	await _shot("shut")
	for kind: String in KINDS:
		_press(kind, "PlayButton")
		await _film(18)
	_press("cd", "CdPlayButton")
	await _film(60)
	await _shot("playing")
	var lcd: Vector3 = (_box["cd"].get_node("Lcd") as Node3D).global_position
	_look(lcd + Vector3(0.05, 0.12, 0.2), lcd)
	await _shot("lcd")
	_look(Vector3(0.0, 0.42, 1.25), Vector3(-0.02, 0.1, 0.0))
	for kind: String in KINDS:
		_press(kind, "StopButton")
		await _film(12)
	_press("silver", "StopButton")
	_press("red", "StopButton")
	_press("cd", "OpenButton")
	await _film(75)
	await _shot("open")
	for kind: String in KINDS:
		var c: Vector3 = AT[kind]
		_look(c + Vector3(0.12, 0.36, 0.52), c + Vector3(0, 0.1, 0))
		await _shot("open_%s" % kind)
	for kind: String in KINDS:
		var b: Boombox = _box[kind]
		if kind == "cd":
			_press("cd", "CdPlayButton")
			b.rotation_degrees.x = -90.0     # on its back, its bottom to the camera
			b.position.y = 0.14
		else:
			b.rotation_degrees.y = 180.0
		var part := b._model.part("BatteryCover")
		var zone := CoverSlots.of(b).slot(Boombox.BATTERY_COVER)
		for x: Node3D in [part, zone.picked_up_object]:
			if x != null:
				x.visible = false
		_cells(b)
	_look(Vector3(0.0, 0.42, 1.25), Vector3(-0.02, 0.1, 0.0))
	await _wait(20)
	await _shot("backs")
	for kind: String in ["silver", "red"]:
		var at: Vector3 = (_box[kind].get_node("PowerInlet") as Node3D).global_position
		_look(at + Vector3(0.05, 0.05, 0.16), at)
		await _shot("inlet_%s" % kind)
	(_box["cd"] as Node3D).rotation_degrees = Vector3(0, 180, 0)
	(_box["cd"] as Node3D).position.y = 0.0
	var cd_at: Vector3 = (_box["cd"].get_node("PowerInlet") as Node3D).global_position
	_look(cd_at + Vector3(0.05, 0.05, 0.16), cd_at)
	await _shot("inlet_cd")
	get_tree().quit(0)


func _cells(b: Boombox) -> void:
	var slots := CellSlots.of(b)
	var size := str((b._contract["battery"] as Dictionary)["cell"]).to_lower()
	for seat: String in slots.seats():
		var cell := (load("res://Scenes/Objects/batteries/battery_%s.tscn" % size) as PackedScene).instantiate() as Node3D
		add_child(cell)
		cell.global_transform = slots.slot(seat).global_transform
		slots.slot(seat).seat_cell(cell, 0.0)


func _press(kind: String, key: String) -> void:
	(_box[kind].get_node(key) as VRButton).button_pressed.emit()


func _medium(type: String, label: String) -> Node3D:
	var dir := "user://boombox_probe"
	DirAccess.make_dir_recursive_absolute(dir)
	for t in 3:
		var path := dir.path_join("%d.ogg" % t)
		FileAccess.open(path, FileAccess.WRITE).store_string("x")
		MusicLengths.remember(path, 180.0)
	var m := (load("res://Scenes/Objects/media/%s.tscn" % type) as PackedScene).instantiate() as Node3D
	m.set("album_path", dir)
	m.set("album_label", label)
	add_child(m)
	return m


func _look(from: Vector3, at: Vector3) -> void:
	_cam.look_at_from_position(from, at)


func _wait(frames: int) -> void:
	for i in frames:
		for layer in get_tree().root.find_children("*", "CanvasLayer", true, false):
			(layer as CanvasLayer).visible = false
		await get_tree().process_frame


func _film(frames: int) -> void:
	for i in frames:
		await _wait(1)
		if _frames:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(_out.path_join("frames/%04d.jpg" % _n), 0.92)
			_n += 1


func _shot(shot_name: String) -> void:
	await _wait(12)
	await RenderingServer.frame_post_draw
	var path := _out.path_join(shot_name + ".png")
	print("[probe] %s: %s" % [path, error_string(get_viewport().get_texture().get_image().save_png(path))])


func _room() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.32, 0.33, 0.36)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.62, 0.66)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-48, -32, 0)
	key.light_energy = 1.4
	key.shadow_enabled = true
	add_child(key)
	for slab: Array in [[Vector3(6, 0.1, 1.2), Vector3(0, -0.05, 0), Color(0.42, 0.29, 0.19)],
			[Vector3(6, 2.6, 0.1), Vector3(0, 0.6, -0.65), Color(0.66, 0.66, 0.62)]]:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = slab[0]
		mesh.mesh = box
		var mat := StandardMaterial3D.new()
		mat.albedo_color = slab[2]
		mat.roughness = 0.9
		mesh.material_override = mat
		mesh.position = slab[1]
		add_child(mesh)
	add_child(_cam)
	_cam.current = true
	_cam.fov = 40
