## The 1541's serial cord ends in xenu.c1541's 6-pin DIN plug (RetroXR-models
## commodore/c64/serial-plug): the 1541 and the breadbin 64 (xenu.c64) spawned with
## the mods, the cord's plug seated in the 64's SERIAL socket, and a close-up still of
## the plug in its socket. With the mods (the Commodore 64 pack enabled), windowed:
##
##   "$godot" --path RetroXR --resolution 1280x720 res://DevTools/models/c1541_serial_plug_probe.tscn -- --out=<folder>
##
## Prints [c1541p] PASS/FAIL lines, then writes c1541_serial_plug_back.png and
## c1541_serial_plug_side.png into <folder>.
extends Node3D

const CONSOLE := "c64"
const MODEL_ID := "xenu.c64:breadbin"
const MENU_SCRIPT := "res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"
## The plug model's body stops on the socket's face plate, 2.8 mm out of the mouth.
const SEAT_BACK := 0.0028

var _failures: Array[String] = []
var _menu: Node3D = null
var _cam: Camera3D = null
var _out := ""


func _ok(cond: bool, msg: String) -> void:
	print("[c1541p] %s  %s" % ["PASS" if cond else "FAIL", msg])
	if not cond:
		_failures.append(msg)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _v(v: Vector3) -> String:
	return "(%.4f, %.4f, %.4f)" % [v.x, v.y, v.z]


func _known() -> Dictionary:
	var k := {}
	for n in get_tree().get_nodes_in_group("spawned"):
		k[n] = true
	return k


func _spawn(token: String, want: Callable) -> Node3D:
	var known := _known()
	await _menu.call("_on_spawn_requested", token)
	for w in 300:
		for n in get_tree().get_nodes_in_group("spawned"):
			if not known.has(n) and want.call(n):
				return n as Node3D
		await get_tree().process_frame
	return null


func _token_for(pred: Callable) -> String:
	for item: Dictionary in SpawnCatalog.items_for(CONSOLE):
		if pred.call(item):
			return SpawnCatalog.spawn_token(CONSOLE, item)
	return ""


func _place(body: Node3D, xf: Transform3D) -> void:
	if body is RigidBody3D:
		(body as RigidBody3D).freeze = true
	body.global_transform = xf


func _ready() -> void:
	get_tree().create_timer(180.0).timeout.connect(func() -> void:
		print("[c1541p] TIMEOUT")
		_finish())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	await _frames(5)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	_stage()
	_menu = Node3D.new()
	_menu.name = "SpawnMenuStandIn"
	add_child(_menu)
	_menu.set_script(load(MENU_SCRIPT))
	_menu.set_process(false)
	_menu.set_physics_process(false)
	_menu.set_process_input(false)
	_menu.set_process_unhandled_input(false)

	var sys_token := _token_for(func(i: Dictionary) -> bool:
		return str(i.get("kind", "")) == "system" and str(i.get("model_id", "")) == MODEL_ID)
	_ok(not sys_token.is_empty(), "the breadbin (%s) is offered" % MODEL_ID)
	var sys := await _spawn(sys_token, func(n: Node) -> bool: return n is RetroSystem) as RetroSystem
	_ok(sys != null and sys.model_id == MODEL_ID, "the 64 spawns as the breadbin")
	if sys == null:
		_finish()
		return
	_place(sys, Transform3D.IDENTITY)
	await _frames(30)
	var model := sys.get("_model") as Node3D
	var anchor := model.find_child("SerialAnchor", true, false) as Node3D if model != null else null
	_ok(anchor != null, "the breadbin has its SerialAnchor")

	var drive_token := _token_for(func(i: Dictionary) -> bool: return "c1541" in SpawnCatalog.spawn_token(CONSOLE, i))
	var drive := await _spawn(drive_token, func(n: Node) -> bool: return n is RetroExpansion) as RetroExpansion
	_ok(drive != null, "the 1541 spawns")
	if drive == null or anchor == null:
		_finish()
		return
	_place(drive, Transform3D(Basis.IDENTITY, Vector3(0.36, 0.05, -0.45)))
	await _frames(20)
	var lead := drive.get_lead()
	_ok(lead != null, "the 1541 has its cord")
	if lead == null:
		_finish()
		return
	var pm := lead.plug.get_node_or_null("PlugModel") as Node3D
	_ok(pm != null and pm.scene_file_path.ends_with("c64_serial_plug.glb"),
		"its plug wears c64_serial_plug.glb (%s)" % (pm.scene_file_path if pm != null else "none"))
	var tip := lead.plug.get_node_or_null("PlugTip") as Node3D
	_ok(tip == null or not tip.visible, "the stand-in block is hidden")
	if pm != null:
		_ok(pm.position.distance_to(Vector3(0, 0, -SEAT_BACK)) < 0.00005, "the model sits %s in the plug's frame" % _v(pm.position))
		var cord := pm.find_child("CordExit", true, false) as Node3D
		_ok(cord != null and lead.plug.cable_anchor.distance_to(pm.transform * cord.position) < 0.00001,
			"the cord leaves from its CordExit %s" % _v(lead.plug.cable_anchor))

	sys.build_lead_sockets()
	var socket := sys.lead_socket("cbm_serial")
	_ok(socket != null and socket.global_position.distance_to(anchor.global_position) < 0.0006, "cbm_serial's socket on SerialAnchor")
	if socket == null:
		_finish()
		return
	lead.plug.freeze = false
	socket.pick_up_object(lead.plug)
	await _frames(40)
	_ok(drive.get_host() == sys, "the plug seated joins the 1541 to the 64")
	var pb := sys.global_basis.inverse() * lead.plug.global_basis
	_ok(pb.z.dot(Vector3.BACK) > 0.99 and pb.y.dot(Vector3.UP) > 0.99, "the plug in along +Z %s, key up %s" % [_v(pb.z), _v(pb.y)])
	_ok(lead.plug.global_position.distance_to(anchor.global_position) < 0.001,
		"the plug's origin on SerialAnchor (%.2f mm off)" % (lead.plug.global_position.distance_to(anchor.global_position) * 1000.0))
	if pm != null:
		var face := pm.global_position
		print("[c1541p] the plug body's front face at %s in the 64's frame, SerialAnchor at %s"
			% [_v(sys.to_local(face)), _v(sys.to_local(anchor.global_position))])

	await _shoot("c1541_serial_plug_back.png", anchor, Vector3(0.05, 0.06, -0.16))
	await _shoot("c1541_serial_plug_side.png", anchor, Vector3(-0.13, 0.03, -0.07))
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
	key.rotation_degrees = Vector3(-40, 155, 0)
	add_child(key)
	_cam = Camera3D.new()
	_cam.fov = 40.0
	_cam.near = 0.005
	add_child(_cam)
	_cam.make_current()


## A still from `offset` (in the world, the 64 unturned) looking at the socket.
func _shoot(file: String, anchor: Node3D, offset: Vector3) -> void:
	if _out.is_empty():
		return
	var at := anchor.global_position + Vector3(0, 0, -0.03)
	_cam.position = at + offset
	_cam.look_at(at)
	for i in 10:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(_out)
	get_viewport().get_texture().get_image().save_png(_out.path_join(file))
	print("[c1541p] wrote %s" % _out.path_join(file))


func _finish() -> void:
	print("[c1541p] %s (%d failed)" % ["ALL CHECKS PASSED" if _failures.is_empty() else "FAILURES", _failures.size()])
	for f in _failures:
		print("[c1541p]   failed: %s" % f)
	get_tree().quit(0 if _failures.is_empty() else 1)
