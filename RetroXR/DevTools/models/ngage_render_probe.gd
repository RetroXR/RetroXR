## The two N-Gage stand-ins (ngage_primitive.tscn, ngage_qd_primitive.tscn), their batteries, game cards and headset,
## photographed into probe_out/ngage/: the face, the back shut and open, the edges, and the headset. What they must BE
## is ngage_tests; this is for the eye.
##
##   godot --path RetroXR --resolution 320x240 --position 20,20 res://DevTools/models/ngage_render_probe.tscn
##   ... -- --prefix=mod_       the same pictures under other names, for a mod's shells
extends Node3D

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const OUT_DIR := "res://probe_out/ngage"
const SHOT := Vector2i(1200, 900)

var _sv: SubViewport = null
var _cam: Camera3D = null
var _prefix := ""


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		print("[ngage] FAIL: this probe takes pictures; run it with a window")
		get_tree().quit(1)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--prefix="):
			_prefix = arg.get_slice("=", 1)
	get_tree().create_timer(150.0).timeout.connect(func() -> void:
		print("[ngage] TIMEOUT")
		get_tree().quit(1))
	get_tree().current_scene = self
	_run()


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_build_world()
	_camera()
	for row: Array in [["ngage_primitive", "original", "battery_bl5c"], ["ngage_qd_primitive", "qd", "battery_bl6c"]]:
		await _phone(row[0], row[1], row[2])
	await _headset()
	print("[ngage] DONE")
	get_tree().quit(0)


func _phone(model_id: String, tag: String, cell_type: String) -> void:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = "symbian"
	sys.model_id = model_id
	sys.position = Vector3(0, 1, 0)
	sys.ignore_gravity = true
	add_child(sys)
	sys.add_to_group("spawned")
	await _wait(40)
	var c := sys.global_position
	await _snap(c + Vector3(0, 0.33, 0.0001), c, Vector3.FORWARD, tag + "_face")
	await _snap(c + Vector3(-0.08, 0.21, 0.22), c, Vector3.UP, tag + "_front")
	await _snap(c + Vector3(0.10, -0.24, 0.16), c, Vector3.UP, tag + "_back_shut")
	await _snap(c + Vector3(-0.12, 0.08, -0.24), c, Vector3.UP, tag + "_top_left")
	var model := sys.get_model()
	var zone := CoverSlots.of(sys).slot(str(model.call("cover_socket")))
	var cover := zone.picked_up_object as RigidBody3D
	zone.drop_object()
	cover.freeze = true
	cover.global_position = c + Vector3(0, 0, -0.3)
	await _wait(6)
	await _snap(c + Vector3(0.0, -0.33, 0.0001), c, Vector3.FORWARD, tag + "_bay_empty")
	var cell := ScenePersistence.instantiate(cell_type) as BatteryCell
	add_child(cell)
	var slots := CellSlots.of(sys)
	slots.slot(slots.seats()[0]).pick_up_object(cell)
	var cart := CART_SCENE.instantiate() as RetroCartridge
	cart.systemid = "symbian"
	cart.game_label = "PROBE"
	cart.position = Vector3(0, 1.4, 0)
	add_child(cart)
	await _wait(10)
	sys.restore_cartridge(cart)
	await _wait(40)
	await _snap(c + Vector3(0.0, -0.33, 0.0001), c, Vector3.FORWARD, tag + "_bay_full")
	await _snap(c + Vector3(0.10, -0.22, 0.16), c, Vector3.UP, tag + "_bay_full_oblique")
	for n: Node in [cart, cell, cover, sys]:
		n.queue_free()
	await _wait(10)


func _headset() -> void:
	var lead := ScenePersistence.instantiate("ngage_headset") as Node3D
	add_child(lead)
	lead.global_position = Vector3(0, 1, 0)
	(lead.get_node("Body") as RigidBody3D).freeze = true
	var plug := lead.get_node("PlugB0") as RigidBody3D
	plug.freeze = true
	plug.global_position = Vector3(0.07, 1, 0.0)
	await _wait(90)
	var c := Vector3(0.02, 1.0, -0.04)
	await _snap(c + Vector3(0.05, 0.30, 0.2), c, Vector3.UP, "headset_bundle")
	await _snap(plug.global_position + Vector3(0.06, 0.05, 0.08), plug.global_position, Vector3.UP, "headset_plug")
	var head := Node3D.new()
	head.position = Vector3(0, 1, 0)
	add_child(head)
	lead.call("put_on", head)
	await _wait(30)
	c = Vector3(0, 0.88, 0)
	await _snap(c + Vector3(0.1, 0.05, -0.75), c, Vector3.UP, "headset_worn")


func _camera() -> void:
	_sv = SubViewport.new()
	_sv.size = SHOT
	_sv.own_world_3d = false
	_sv.msaa_3d = Viewport.MSAA_4X
	_sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_sv)
	_cam = Camera3D.new()
	_cam.near = 0.005
	_cam.far = 5.0
	_cam.fov = 28.0
	_sv.add_child(_cam)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)


func _snap(eye: Vector3, target: Vector3, up: Vector3, file: String) -> void:
	_cam.look_at_from_position(eye, target, up)
	_cam.current = true
	await _wait(6)
	await RenderingServer.frame_post_draw
	var img := _sv.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var path := ProjectSettings.globalize_path(OUT_DIR.path_join(_prefix + file + ".png"))
	print("[ngage] shot %s (%s)" % [path, error_string(img.save_png(path))])


func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.62, 0.64, 0.68)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.72, 0.74, 0.80)
	e.ambient_light_energy = 0.85
	env.environment = e
	add_child(env)
	for spec in [[Vector3(-46, -30, 0), 1.9], [Vector3(-12, 150, 0), 0.7], [Vector3(60, 20, 0), 1.2]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = spec[0]
		light.light_energy = spec[1]
		add_child(light)
