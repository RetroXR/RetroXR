## The Nintendo 64 in the game: its keys, dust flaps, lamp, sockets and seats, and
## (windowed) what it looks like from every side into probe_out/n64_console/.
##
##   godot --path RetroXR --resolution 320x240 --position 20,20 res://DevTools/models/n64_console_render_probe.tscn -- --no-mods
##
## Without --no-mods the xenu.n64 mod's shell is what the row wears, where it is installed:
## the same pictures (as mod_*.png) of a shell that extends this model's class.
extends Node3D

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const EXPANSION_SCENE := preload("res://Scenes/Objects/expansion.tscn")
const BRICK_SCENE := preload("res://Scenes/Objects/power/power_brick.tscn")
const OUT_DIR := "res://probe_out/n64_console"
const SHOT := Vector2i(1200, 860)

var _fail := false
var _sv: SubViewport = null
var _cam: Camera3D = null
var _tag := ""


func _check(ok: bool, what: String) -> void:
	print("[n64] %s: %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_fail = true


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _ready() -> void:
	get_tree().create_timer(90.0).timeout.connect(func() -> void:
		print("[n64] TIMEOUT")
		get_tree().quit(1))
	get_tree().current_scene = self
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_build_world()
	_run()


func _run() -> void:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = "n64"
	sys.position = Vector3(0, 1, 0)
	sys.freeze = true
	add_child(sys)
	sys.add_to_group("spawned")
	await _wait(30)
	var model := sys.get_model() as RetroSystemModelNintendo64
	_check(model != null, "the n64 row wears a Nintendo 64")
	if model == null:
		get_tree().quit(1)
		return
	var own := model._own_shell() != null
	_tag = "" if own else "mod_"
	print("[n64] the shell is %s" % ("the game's own" if own else (model.get_script() as Script).resource_path))
	if own:
		await _check_parts(sys, model)

	await _shoot({"three_quarter": [Vector3(-0.20, 0.24, 0.38), Vector3(0, 0.035, 0)], "front": [Vector3(0, 0.08, 0.56), Vector3(0, 0.036, 0)],
		"top": [Vector3(0, 0.56, 0.04), Vector3(0, 0.03, 0)], "rear": [Vector3(0.20, 0.17, -0.40), Vector3(0, 0.03, 0)],
		"underneath": [Vector3(0.10, -0.38, 0.24), Vector3(0, 0.03, 0)], "sockets": [Vector3(0.09, 0.08, 0.26), Vector3(0.02, 0.04, 0.08)]})

	# The lid off, the Jumper Pak in its shaft.
	var slot := model.expansion_cover_slot()
	var lid := sys.get_expansion_cover()
	_check(lid != null, "a fresh console wears its lid")
	if lid != null:
		slot.forget_object(lid)
		slot.drop_object()
		(lid as RigidBody3D).freeze = true
		lid.global_position = sys.global_position + Vector3(0.19, 0.003, 0.09)
		await _wait(8)
	await _shoot({"bay_open": [Vector3(0.14, 0.26, 0.30), Vector3(0.06, 0.05, 0.05)]})

	# Switched on with a cartridge in, its power supply docked.
	var cart := CART_SCENE.instantiate() as RetroCartridge
	cart.systemid = "n64"
	cart.game_label = "PROBE"
	add_child(cart)
	cart.add_to_group("spawned")
	await _wait(10)
	sys.restore_cartridge(cart)
	var brick := BRICK_SCENE.instantiate() as PowerBrick
	brick.brick_id = "n64_psu"
	brick.variant = "usa"
	brick.position = Vector3(0.0, 1.0, -0.6)
	add_child(brick)
	brick.add_to_group("spawned")
	await _wait(10)
	var dock := sys.get_node_or_null("PowerInlet") as DcPort
	_check(dock != null, "the case has a dock for the NUS-002")
	if dock != null:
		dock.pick_up_object(brick.dc_plug)
	model.on_power_on()
	await get_tree().create_timer(0.4).timeout
	if own:
		var front := model.get_node("Shell/CartridgeFlapFront") as Node3D
		var rear := model.get_node("Shell/CartridgeFlapRear") as Node3D
		_check(front.rotation.x < -1.2 and rear.rotation.x > 1.2, "a cartridge pushes both flaps down: %.0f, %.0f deg" % [
			rad_to_deg(front.rotation.x), rad_to_deg(rear.rotation.x)])
		var foot := (sys.global_transform.affine_inverse() * cart.global_position).y - MediaDimensions.cart_size("n64").y * 0.5
		_check(absf(foot - 0.0408) < 0.001, "the cartridge's foot rests at 40.8 mm: %.1f" % (foot * 1000.0))
		var lens := (model.get_node("Shell/PowerLED") as MeshInstance3D).get_active_material(0) as StandardMaterial3D
		_check(lens.emission_energy_multiplier > 1.0, "the lamp is lit")
	await _shoot({"playing": [Vector3(-0.22, 0.25, 0.42), Vector3(0, 0.055, 0)], "docked": [Vector3(0.22, 0.20, -0.44), Vector3(0, 0.03, -0.04)]})
	if own:
		model.on_power_off()
		model.play_cartridge_eject(cart, null)
		await get_tree().create_timer(0.3).timeout
		_check(absf((model.get_node("Shell/CartridgeFlapFront") as Node3D).rotation.x) < 0.01, "and they shut again")

	# On the 64DD.
	if dock != null:
		dock.forget_object(brick.dc_plug)
		dock.drop_object()
		brick.queue_free()
	var dd := EXPANSION_SCENE.instantiate() as RetroExpansion
	dd.expansion_id = "nintendo_64dd"
	dd.position = Vector3(0, 1, 0)
	dd.freeze = true
	add_child(dd)
	dd.add_to_group("spawned")
	await _wait(10)
	dd.get_socket().pick_up_object(sys)
	await _wait(15)
	if own:
		_check(not (model.get_node("Shell/EXTCover") as Node3D).visible, "on the drive, the cover over EXT is off")
	await _shoot({"on_64dd": [Vector3(-0.24, 0.28, 0.46), Vector3(0, 0.06, 0)], "on_64dd_side": [Vector3(0.50, 0.10, 0.10), Vector3(0, 0.06, 0)]})
	# The drive by itself, from the front, the back and underneath; a disk in it; the development unit.
	dd.get_socket().forget_object(sys)
	dd.get_socket().drop_object()
	sys.global_position = Vector3(3, 1, 0)
	await _wait(10)
	if own:
		_check((model.get_node("Shell/EXTCover") as Node3D).visible, "and off the drive it is on again")
	await _shoot({"dd_front": [Vector3(-0.20, 0.22, 0.40), Vector3(0, 0.0, 0)], "dd_rear": [Vector3(0.24, 0.20, -0.38), Vector3(0, 0, 0)],
		"dd_underneath": [Vector3(0.10, -0.38, 0.22), Vector3(0, 0, 0)]})
	var disk := CART_SCENE.instantiate() as RetroCartridge
	disk.systemid = "n64dd"
	disk.game_label = "PROBE"
	add_child(disk)
	disk.add_to_group("spawned")
	await _wait(10)
	dd.restore_media_in_slot(disk)
	await get_tree().create_timer(0.6).timeout
	var dev := EXPANSION_SCENE.instantiate() as RetroExpansion
	dev.expansion_id = "nintendo_64dd"
	dev.set_meta(&"model_variant", "dev")
	dev.position = Vector3(0.3, 1, 0)
	dev.freeze = true
	add_child(dev)
	await _wait(10)
	await _shoot({"dd_disk_and_dev": [Vector3(0.15, 0.20, 0.60), Vector3(0.15, 0, 0.0)]})

	print("[n64] %s" % ("ALL PASS" if not _fail else "FAILED"))
	get_tree().quit(1 if _fail else 0)


func _check_parts(sys: RetroSystem, model: RetroSystemModelNintendo64) -> void:
	var to_sys := sys.global_transform.affine_inverse()
	for row: Array in [["PowerButton", "Shell/PowerSwitch", Vector3(0, 0, -0.003)], ["ResetButton", "Shell/ResetButton", Vector3(0, -0.002, 0)]]:
		var btn := sys.get_node(row[0]) as VRButton
		var cap := model.get_node(row[1]) as MeshInstance3D
		_check(not (btn.get_node("ButtonMesh") as Node3D).visible, "%s: the cabinet's cap is put away" % row[0])
		var box := (to_sys * cap.global_transform) * cap.get_aabb()
		var col := btn.get_node("CollisionShape3D") as CollisionShape3D
		var at := to_sys * col.global_position
		_check(absf(at.x - box.get_center().x) < 0.001 and absf(at.z - box.get_center().z) < 0.001 and at.y > 0.05 and at.y < box.end.y,
			"%s: its box is on its key, at %s mm" % [row[0], (at * 1000.0).snappedf(0.1)])
		var rest := cap.position
		btn.set_latched_pressed(true)
		await get_tree().create_timer(0.3).timeout
		_check((cap.position - rest).distance_to(row[2]) < 0.0004, "%s: pressed, the key goes %s mm" % [row[0], ((cap.position - rest) * 1000.0).snappedf(0.1)])
		btn.set_latched_pressed(false)
		await get_tree().create_timer(0.3).timeout
		_check(cap.position.distance_to(rest) < 0.0002, "%s: and comes back" % row[0])
	var n := 0
	for zone: Node3D in sys.find_children("*Port*", "XRToolsSnapZone", true, false):
		var recess := zone.get_node_or_null("PortRecess") as Node3D
		if recess == null:
			continue
		n += 1
		_check(not recess.visible, "%s: the grey stand-in socket is put away" % zone.name)
	_check(n == 4, "four pad sockets: %d" % n)
	_check(sys.get_node_or_null("NameLabel") == null or not (sys.get_node("NameLabel") as Node3D).visible, "the cabinet lays no nameplate over the badge")


# --- windowed: pictures --------------------------------------------------------

func _shoot(views: Dictionary) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _sv == null:
		_sv = SubViewport.new()
		_sv.size = SHOT
		_sv.own_world_3d = false
		_sv.msaa_3d = Viewport.MSAA_4X
		_sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(_sv)
		_cam = Camera3D.new()
		_cam.near = 0.005
		_cam.far = 5.0
		_cam.fov = 32.0
		_sv.add_child(_cam)
		for o in LoadingOverlay.owners():
			LoadingOverlay.end(o)
	for file: String in views:
		var c := Vector3(0, 1, 0)
		_cam.look_at_from_position(c + (views[file][0] as Vector3), c + (views[file][1] as Vector3), Vector3.UP if file != "top" else Vector3.FORWARD)
		_cam.current = true
		await _wait(5)
		await RenderingServer.frame_post_draw
		var img := _sv.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		var err := img.save_png(ProjectSettings.globalize_path(OUT_DIR.path_join(_tag + file + ".png")))
		if err != OK:
			_check(false, "saved %s (%s)" % [file, error_string(err)])


func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.50, 0.52, 0.55)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.72, 0.74, 0.80)
	e.ambient_light_energy = 0.5
	env.environment = e
	add_child(env)
	for spec in [[Vector3(-46, -30, 0), 1.3], [Vector3(-12, 150, 0), 0.5], [Vector3(60, 20, 0), 0.5]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = spec[0]
		light.light_energy = spec[1]
		light.shadow_enabled = light.light_energy > 1.0
		light.directional_shadow_max_distance = 3.0
		add_child(light)
