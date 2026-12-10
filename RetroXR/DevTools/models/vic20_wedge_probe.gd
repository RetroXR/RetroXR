## The Commodore VIC-20's primitive wedge (vic20_wedge), spawned through the spawn
## menu's own code with no mods: a cartridge seated, the VIC-20's Datasette and 1541
## plugged into its lead sockets, a joystick in its one CONTROL PORT, the C64's power
## supply in POWER, and stills.
## Windowed (the pictures are the point):
##
##   "$godot" --path RetroXR --resolution 1280x720 res://DevTools/models/vic20_wedge_probe.tscn \
##       -- --no-mods --out=<folder>
##
## Prints [vic20w] PASS/FAIL lines for what it can check, then the pictures:
## vic20w_front.png, vic20w_back.png, vic20w_right.png, vic20w_key_pressed.png (and _rest).
extends Node3D

const CONSOLE := "vic20"
const MODEL_ID := "vic20_wedge"
const MENU_SCRIPT := "res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"
const BRICK_SCENE := "res://Scenes/Objects/power/power_brick.tscn"
const CX40_SCENE := "res://Scenes/Objects/controllers/atari/atari_2600_cx40.tscn"
const PIECES := "user://probe_vic20_wedge/"

var _failures: Array[String] = []
var _menu: Node3D = null
var _cam: Camera3D = null
var _out := ""


func _ok(cond: bool, msg: String) -> void:
	print("[vic20w] %s  %s" % ["PASS" if cond else "FAIL", msg])
	if not cond:
		_failures.append(msg)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _v(v: Vector3) -> String:
	return "(%.4f, %.4f, %.4f)" % [v.x, v.y, v.z]


func _ensure_menu() -> void:
	if _menu != null:
		return
	_menu = Node3D.new()
	_menu.name = "SpawnMenuStandIn"
	add_child(_menu)
	_menu.set_script(load(MENU_SCRIPT))
	_menu.set_process(false)
	_menu.set_physics_process(false)
	_menu.set_process_input(false)
	_menu.set_process_unhandled_input(false)


func _known() -> Dictionary:
	var known := {}
	for n in get_tree().get_nodes_in_group("spawned"):
		known[n] = true
	return known


func _new_spawned(known: Dictionary, want: Callable) -> Node3D:
	for waited in 300:
		for n in get_tree().get_nodes_in_group("spawned"):
			if not known.has(n) and want.call(n):
				return n as Node3D
		await get_tree().process_frame
	return null


func _spawn_token(token: String, want: Callable) -> Node3D:
	_ensure_menu()
	var known := _known()
	await _menu.call("_on_spawn_requested", token)
	var got := await _new_spawned(known, want)
	_ok(got != null, "the spawn menu spawns %s" % token)
	return got


func _spawn_piece(path: String, label: String) -> RetroCartridge:
	_ensure_menu()
	var known := _known()
	await _menu.call("_on_spawn_cartridge_requested", path, label, CONSOLE)
	return await _new_spawned(known, func(n: Node) -> bool: return n is RetroCartridge) as RetroCartridge


func _token_for(pred: Callable) -> String:
	for item: Dictionary in SpawnCatalog.items_for(CONSOLE):
		if pred.call(item):
			return SpawnCatalog.spawn_token(CONSOLE, item)
	return ""


func _place(body: Node3D, xf: Transform3D) -> void:
	if body is RigidBody3D:
		(body as RigidBody3D).freeze = true
	body.global_transform = xf


## A thing's drawn bounds in its own frame.
func _bounds(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for n in node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		var b := (node.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


func _plug_of(pad: Node) -> RigidBody3D:
	for attempt in 90:
		var plug := pad.get("_cable_plug") as RigidBody3D
		if plug != null:
			return plug
		await get_tree().process_frame
	return null


func _ready() -> void:
	get_tree().create_timer(240.0).timeout.connect(func() -> void:
		print("[vic20w] TIMEOUT")
		_finish())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PIECES))
	for ext in ["a0"]:
		var f := FileAccess.open(PIECES + "game." + ext, FileAccess.WRITE)
		f.store_string("probe")
		f.close()
	await _frames(5)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	_stage()

	var ids: Array = SystemModelRegistry.rows_for(CONSOLE).map(func(r: Dictionary) -> String: return str(r.get("id")))
	print("[vic20w] rows: %s" % str(ids))
	_ok(ids == [MODEL_ID], "the wedge is the VIC-20's one model, no tower offered (%s)" % str(ids))
	var sys_token := _token_for(func(i: Dictionary) -> bool:
		return str(i.get("kind", "")) == "system" and str(i.get("model_id", "")) == MODEL_ID)
	var sys := await _spawn_token(sys_token, func(n: Node) -> bool: return n is RetroSystem) as RetroSystem
	if sys == null:
		_finish()
		return
	_place(sys, Transform3D.IDENTITY)
	await _frames(30)
	var model := sys.get("_model") as RetroSystemModelVic20Wedge
	_ok(sys.model_id == MODEL_ID and model != null, "the spawned VIC-20 is the wedge (%s)" % sys.model_id)
	if model == null:
		_finish()
		return
	print("[vic20w] body %s" % str(sys.body_aabb()))

	# The cartridge.
	var crt := await _spawn_piece(PIECES + "game.a0", "PROBE CART")
	_ok(crt != null and crt.kind() == "cart", "an .a0 spawns as a cartridge")
	if crt != null:
		sys.restore_cartridge(crt)
		await _wait(0.8)
		var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
		_ok(slot.picked_up_object == crt, "the cartridge is seated in the expansion port")
		var b := sys.global_basis.inverse() * crt.global_basis
		_ok(b.z.dot(Vector3.UP) > 0.999 and (-b.y).dot(Vector3.BACK) > 0.999, "label up %s, edge in along +Z %s" % [_v(b.z), _v(-b.y)])
		print("[vic20w] cart at %s" % _v(sys.to_local(crt.global_position)))

	# The Datasette and the 1541.
	var tape_token := _token_for(func(i: Dictionary) -> bool: return "vic20_datasette" in SpawnCatalog.spawn_token(CONSOLE, i))
	var drive_token := _token_for(func(i: Dictionary) -> bool: return "vic20_1541" in SpawnCatalog.spawn_token(CONSOLE, i))
	var deck := await _spawn_token(tape_token, func(n: Node) -> bool: return n is RetroExpansion) as RetroExpansion
	var drive := await _spawn_token(drive_token, func(n: Node) -> bool: return n is RetroExpansion) as RetroExpansion
	if deck != null and drive != null:
		_place(deck, Transform3D(Basis.IDENTITY, Vector3(-0.30, 0.0, -0.32)))
		_place(drive, Transform3D(Basis.IDENTITY, Vector3(0.36, 0.0, -0.45)))
		await _frames(20)
		for unit: Node3D in [deck, drive]:
			unit.global_position.y -= _bounds(unit).position.y
		await _frames(5)
		sys.build_lead_sockets()
		for pair: Array in [[deck, "cbm_cassette", "CassetteAnchor"], [drive, "cbm_serial", "SerialAnchor"]]:
			var unit := pair[0] as RetroExpansion
			var socket := sys.lead_socket(str(pair[1]))
			var anchor := model.get_node(str(pair[2])) as Node3D
			_ok(socket != null and socket.global_position.distance_to(anchor.global_position) < 0.0006,
				"%s on %s" % [pair[1], pair[2]])
			var lead := unit.get_lead()
			if socket == null or lead == null:
				_ok(false, "%s has its lead" % pair[1])
				continue
			lead.plug.freeze = false
			socket.pick_up_object(lead.plug)
			await _frames(40)
			_ok(unit.get_host() == sys, "%s's plug seated joins it to the VIC-20" % pair[1])
			var pb := sys.global_basis.inverse() * lead.plug.global_basis
			_ok(pb.z.dot(Vector3.BACK) > 0.99 and pb.y.dot(Vector3.UP) > 0.99, "%s plug in along +Z %s, key up %s" % [pair[1], _v(pb.z), _v(pb.y)])

	# A joystick in CONTROL PORT 1.
	var cx := (load(CX40_SCENE) as PackedScene).instantiate() as RigidBody3D
	add_child(cx)
	cx.add_to_group("spawned")
	_place(cx, Transform3D(Basis.IDENTITY, Vector3(0.40, 0.02, 0.16)))
	await _frames(10)
	var cplug := await _plug_of(cx)
	if cplug != null:
		cplug.freeze = false
		sys.call("restore_controller_plug", 0, cplug)
		await _frames(40)
		var zone1 := sys.get_node("ControllerPort1") as XRToolsSnapZone
		_ok(zone1.picked_up_object == cplug, "an Atari CX40's plug in the CONTROL PORT")
		var pb := sys.global_basis.inverse() * cplug.global_basis
		print("[vic20w] joystick plug basis x %s y %s z %s at %s" % [_v(pb.x), _v(pb.y), _v(pb.z), _v(sys.to_local(cplug.global_position))])
	else:
		_ok(false, "the CX40 has a plug")

	# Its power supply in POWER.
	var inlet: XRToolsSnapZone = null
	for n in sys.find_children("*", "Port", true, false):
		if n is DcPort and str((n as Port).connector) == "c64_power_plug":
			inlet = n as XRToolsSnapZone
	_ok(inlet != null, "a DC inlet takes the 7-pin plug")
	if inlet != null:
		print("[vic20w] inlet at %s, +Z %s" % [_v(sys.to_local(inlet.global_position)), _v(sys.global_basis.inverse() * inlet.global_basis.z)])
		var brick := (load(BRICK_SCENE) as PackedScene).instantiate() as PowerBrick
		brick.brick_id = "c64_power_supply"
		brick.variant = "usa"
		add_child(brick)
		brick.add_to_group("spawned")
		await _frames(5)
		brick.global_position = Vector3(0.50, 0.04, -0.15)
		await _frames(5)
		if brick.dc_plug != null:
			brick.dc_plug.freeze = false
			inlet.pick_up_object(brick.dc_plug)
			await _frames(30)
			_ok(inlet.picked_up_object == brick.dc_plug, "the supply's 7-pin plug seats in POWER")
			var pb := sys.global_basis.inverse() * brick.dc_plug.global_basis
			_ok(pb.z.dot(Vector3.LEFT) > 0.99, "the DC plug goes in along -X (%s)" % _v(pb.z))

	await _stills(sys, model)
	_finish()


func _stage() -> void:
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = BoxShape3D.new()
	(floor_shape.shape as BoxShape3D).size = Vector3(8.0, 0.2, 8.0)
	floor_shape.position = Vector3(0.0, -0.1, 0.0)
	floor_body.add_child(floor_shape)
	add_child(floor_body)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(20, 20)
	floor_mesh.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.36, 0.37, 0.39)
	mat.roughness = 0.9
	floor_mesh.material_override = mat
	add_child(floor_mesh)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.45, 0.47, 0.5)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.85, 0.9)
	env.environment.ambient_light_energy = 0.6
	add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
	key.shadow_enabled = true
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25.0, 150.0, 0.0)
	fill.light_energy = 0.5
	add_child(fill)
	_cam = Camera3D.new()
	_cam.fov = 40.0
	_cam.near = 0.005
	add_child(_cam)
	_cam.make_current()


func _shoot(file: String, eye: Vector3, target: Vector3, fov := 40.0) -> void:
	if _out.is_empty():
		return
	_cam.fov = fov
	_cam.position = eye
	_cam.look_at(target)
	DirAccess.make_dir_recursive_absolute(_out)
	await _frames(30)
	await RenderingServer.frame_post_draw
	var path := _out.path_join("vic20w_%s.png" % file)
	var err := get_viewport().get_texture().get_image().save_png(path)
	print("[vic20w] wrote %s (%s)" % [path, err])


func _stills(sys: RetroSystem, model: RetroSystemModelVic20Wedge) -> void:
	await _wait(1.0)
	await _shoot("front", Vector3(0.38, 0.42, 0.62), Vector3(0.0, 0.03, -0.03), 42.0)
	await _shoot("back", Vector3(-0.25, 0.32, -0.75), Vector3(0.0, 0.02, -0.12), 42.0)
	await _shoot("back_close", Vector3(0.02, 0.12, -0.42), Vector3(0.0, 0.02, -0.1), 45.0)
	await _shoot("right", Vector3(0.55, 0.16, 0.05), Vector3(0.2, 0.02, -0.04), 38.0)
	await _shoot("top", Vector3(0.0, 0.55, 0.12), Vector3(0.0, 0.06, 0.0), 45.0)
	# A key pressed: A held down from outside (on_core_key), and at rest beside it.
	var cap := model.cap_of(97)
	var at := cap.global_position
	model.on_core_key(97, true)
	await _wait(0.2)
	var depth := (sys.to_local(cap.global_position) - model.cap_rest(97)).length()
	_ok(absf(depth - 0.004) < 0.0002, "A held: its cap 4 mm down (%.2f mm)" % (depth * 1000.0))
	await _shoot("key_pressed", at + Vector3(-0.05, 0.035, 0.12), at, 30.0)
	model.on_core_key(97, false)
	await _wait(0.2)
	await _shoot("key_rest", at + Vector3(-0.05, 0.035, 0.12), at, 30.0)


func _finish() -> void:
	print("[vic20w] %s (%d failed)" % ["ALL CHECKS PASSED" if _failures.is_empty() else "FAILURES", _failures.size()])
	for f in _failures:
		print("[vic20w]   failed: %s" % f)
	get_tree().quit(0 if _failures.is_empty() else 1)
