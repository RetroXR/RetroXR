## The 1541 in xenu.c1541's shell: no stand-in EJECT box hangs off its front, and its
## own door lever is the eject -- pressed, the disk comes out and the lever turns open;
## pressed again (the disk still at the mouth), it goes back in and the lever shuts.
## With the mods (xenu.c1541 enabled), windowed for the pictures:
##
##   "$godot" --path RetroXR --resolution 1280x720 res://DevTools/models/c1541_lever_probe.tscn -- --out=<folder>
extends Node3D

const CONSOLE := "c64"
const MENU_SCRIPT := "res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"
const DISK := "C:/Users/rymcc/retroxr/roms/c64/Viking Raider (USA, Europe).d64"

var _failures: Array[String] = []
var _menu: Node3D = null
var _cam: Camera3D = null
var _out := ""


func _ok(cond: bool, msg: String) -> void:
	print("[c1541] %s  %s" % ["PASS" if cond else "FAIL", msg])
	if not cond:
		_failures.append(msg)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _spawned(known: Dictionary, want: Callable) -> Node3D:
	for w in 300:
		for n in get_tree().get_nodes_in_group("spawned"):
			if not known.has(n) and want.call(n):
				return n as Node3D
		await get_tree().process_frame
	return null


func _known() -> Dictionary:
	var k := {}
	for n in get_tree().get_nodes_in_group("spawned"):
		k[n] = true
	return k


func _ready() -> void:
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[c1541] TIMEOUT")
		_finish())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	await get_tree().process_frame
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	_stage()
	_menu = Node3D.new()
	add_child(_menu)
	_menu.set_script(load(MENU_SCRIPT))
	_menu.set_process(false)
	_menu.set_physics_process(false)
	_menu.set_process_input(false)
	_menu.set_process_unhandled_input(false)

	var token := ""
	for item: Dictionary in SpawnCatalog.items_for(CONSOLE):
		if "c1541" in SpawnCatalog.spawn_token(CONSOLE, item):
			token = SpawnCatalog.spawn_token(CONSOLE, item)
	var known := _known()
	await _menu.call("_on_spawn_requested", token)
	var drive := await _spawned(known, func(n: Node) -> bool: return n is RetroExpansion) as RetroExpansion
	_ok(drive != null, "the 1541 spawns")
	if drive == null:
		_finish()
		return
	(drive as RigidBody3D).freeze = true
	drive.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.0485, 0))
	await _wait(0.5)
	var shell := drive.get("_shell") as Node3D
	_ok(shell != null and str(shell.scene_file_path).contains("xenu.c1541"), "it wears xenu.c1541's shell (%s)" % (shell.scene_file_path if shell != null else "none"))
	var eject := drive.get_node_or_null("EjectButton") as VRButton
	_ok(eject != null, "it has an eject control")
	var stand_in := eject.get_node_or_null("ButtonMesh") as MeshInstance3D if eject != null else null
	_ok(stand_in == null or not stand_in.visible, "no stand-in EJECT box is drawn")
	var legends := 0
	if eject != null:
		for c in eject.get_children():
			if c is Label3D and (c as Label3D).visible:
				legends += 1
	_ok(legends == 0, "no EJECT legend is drawn")
	var lever := shell.find_child("LeverPivot", true, false) as Node3D if shell != null else null
	var btn_mesh := eject.get("_mesh") as Node3D if eject != null else null
	_ok(lever != null and btn_mesh != null and (btn_mesh == lever or lever.is_ancestor_of(btn_mesh)),
		"the eject control is the shell's door lever (%s)" % (btn_mesh.name if btn_mesh != null else "none"))

	known = _known()
	await _menu.call("_on_spawn_cartridge_requested", DISK, "Viking Raider", CONSOLE)
	var disk := await _spawned(known, func(n: Node) -> bool: return n is RetroCartridge) as RetroCartridge
	drive.restore_media_in_slot(disk)
	await _wait(0.8)
	_ok(drive.get_loaded_media_path() == DISK and drive.lever_closed(), "the disk in, the lever turned shut")
	await _shoot("c1541_lever_shut.png", drive)

	eject.button_pressed.emit()
	await _wait(0.8)
	_ok(drive.get_loaded_media_path().is_empty() and not drive.lever_closed(), "the lever pressed: the disk out, the lever open")
	await _shoot("c1541_lever_open.png", drive)
	eject.button_pressed.emit()
	await _wait(0.8)
	_ok(drive.get_loaded_media_path() == DISK and drive.lever_closed(), "pressed again: the disk back in, the lever shut")
	_finish()


func _stage() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.45, 0.47, 0.5)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.9, 0.9, 0.92)
	env.environment.ambient_light_energy = 0.6
	add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-40, 25, 0)
	add_child(key)
	_cam = Camera3D.new()
	_cam.fov = 40.0
	add_child(_cam)
	_cam.make_current()


func _shoot(file: String, drive: Node3D) -> void:
	if _out.is_empty():
		return
	_cam.position = drive.global_position + Vector3(0.12, 0.25, 0.55)
	_cam.look_at(drive.global_position + Vector3(0, 0.0, 0.15))
	for i in 10:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(_out)
	get_viewport().get_texture().get_image().save_png(_out.path_join(file))


func _finish() -> void:
	print("[c1541] %s (%d failed)" % ["ALL CHECKS PASSED" if _failures.is_empty() else "FAILURES", _failures.size()])
	for f in _failures:
		print("[c1541]   failed: %s" % f)
	get_tree().quit(0 if _failures.is_empty() else 1)
