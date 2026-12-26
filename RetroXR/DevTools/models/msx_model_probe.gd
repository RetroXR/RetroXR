## The Sony Hit Bit HB-75P in primitives (sony_hb75p_primitive) with what goes with it, no mods:
## the computer from the front, over its keys and at its back, its lid open and shut; the HBD-50
## and its interface, the SDC-500; the JS-55 and the MOS-1; the KX-14CP1; and the whole set with
## both slots filled and every lead in. Windowed (the pictures are the point):
##
##   "$godot" --path RetroXR --resolution 1280x720 res://DevTools/models/msx_model_probe.tscn \
##       -- --no-mods --out=<folder> [--only=computer,units,controls,monitor,sets]
##
## Prints [msx] PASS/FAIL lines, then writes msx_<what>_<view>.png.
extends Node3D

const EXPANSION_SCENE := preload("res://Scenes/Objects/expansion.tscn")
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const UNITS := ["sony_hbd50_interface", "sony_hbd50", "sony_sdc500"]

var _failures: Array[String] = []
var _cam: Camera3D = null
var _out := ""
var _only: PackedStringArray = []


func _ok(cond: bool, msg: String) -> void:
	print("[msx] %s  %s" % ["PASS" if cond else "FAIL", msg])
	if not cond:
		_failures.append(msg)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _wants(part: String) -> bool:
	return _only.is_empty() or _only.has(part)


func _system(systemid: String, at: Vector3) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = systemid
	sys.freeze = true
	sys.position = at
	add_child(sys)
	return sys


func _unit(id: String, at: Vector3) -> RetroExpansion:
	var unit := EXPANSION_SCENE.instantiate() as RetroExpansion
	unit.expansion_id = id
	unit.freeze = true
	add_child(unit)
	unit.global_position = at + Vector3.UP * unit.size().y * 0.5
	return unit


func _media(systemid: String, rom: String, at: Vector3) -> RetroCartridge:
	var cart := CART_SCENE.instantiate() as RetroCartridge
	cart.systemid = systemid
	cart.rom_path = rom
	cart.game_label = "Test"
	cart.freeze = true
	cart.position = at
	add_child(cart)
	return cart


func _plug_unit(unit: RetroExpansion, zone: XRToolsSnapZone, end := 0) -> void:
	zone.pick_up_object((unit.get_lead() as UnitLead).plug_at(end))
	await _wait(0.4)


func _scene(path: String, at: Vector3) -> Node3D:
	var n := (load(path) as PackedScene).instantiate() as Node3D
	if n is RigidBody3D:
		(n as RigidBody3D).freeze = true
	n.position = at
	add_child(n)
	return n


func _monitor(shell: String, at: Vector3) -> RetroTV:
	var tv := (load("res://Scenes/Objects/tv.tscn") as PackedScene).instantiate() as RetroTV
	tv.tv_model = shell
	tv.freeze = true
	tv.position = at
	add_child(tv)
	return tv


## The set down on its feet: a set's origin is in its middle.
func _set_down(tv: RetroTV) -> void:
	var low := INF
	for m: MeshInstance3D in tv.shell().find_children("*", "MeshInstance3D", true, false):
		if m.is_visible_in_tree() and m.mesh != null:
			low = minf(low, (m.global_transform * m.get_aabb()).position.y)
	tv.global_position.y -= low


func _ready() -> void:
	get_tree().create_timer(280.0).timeout.connect(func() -> void:
		print("[msx] TIMEOUT")
		_finish())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--only="):
			_only = a.substr(7).split(",")
	await _frames(5)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	_stage()
	var sys := _system("msx", Vector3.ZERO)
	await _frames(30)
	var model := sys.get_model() as RetroSystemModelSonyHb75p
	_ok(model != null, "the MSX wears its primitive")
	if model == null:
		_finish()
		return
	print("[msx] computer: %d triangles" % _triangles(model))
	for k: String in UNITS:
		print("[msx] %s: %d triangles" % [k, UnitBody.triangle_count(k)])
	if _wants("computer"):
		await _computer(model)
	var units := {}
	for i in UNITS.size():
		units[UNITS[i]] = _unit(UNITS[i], Vector3(float(i), 0.0, 3.0))
	await _frames(20)
	if _wants("units"):
		for unit: RetroExpansion in units.values():
			var u := unit.global_position
			var r := unit.size().length()
			await _shoot(unit.expansion_id, "front34", u + Vector3(-0.55, 0.5, 0.85) * r * 1.3, u)
			await _shoot(unit.expansion_id, "front", u + Vector3(0.0, 0.1, 1.4) * r, u, 36.0)
			await _shoot(unit.expansion_id, "back34", u + Vector3(0.5, 0.45, -0.9) * r * 1.3, u)
			await _shoot(unit.expansion_id, "top", u + Vector3(0.0, 1.5, 0.1) * r, u, 36.0)
	if _wants("controls"):
		await _controls()
	if _wants("monitor"):
		await _monitor_views()
	if _wants("sets"):
		await _set_up(sys, units)
	_finish()


func _triangles(root: Node) -> int:
	var tris := 0
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if m.mesh != null:
			tris += m.mesh.get_faces().size() / 3
	return tris


func _computer(model: RetroSystemModelSonyHb75p) -> void:
	await _shoot("computer", "front34", Vector3(-0.35, 0.36, 0.48), Vector3(0.0, 0.02, 0.0))
	await _shoot("computer", "keys", Vector3(0.0, 0.42, 0.2), Vector3(0.0, 0.03, 0.02))
	await _shoot("computer", "keys_left", Vector3(-0.1, 0.2, 0.18), Vector3(-0.1, 0.04, 0.04), 36.0)
	await _shoot("computer", "keys_right", Vector3(0.12, 0.2, 0.18), Vector3(0.12, 0.04, 0.03), 36.0)
	await _shoot("computer", "power", Vector3(-0.2, 0.2, 0.12), Vector3(-0.15, 0.06, -0.03), 30.0)
	await _shoot("computer", "back34", Vector3(0.36, 0.25, -0.48), Vector3(0.0, 0.02, -0.03))
	await _shoot("computer", "back_l", Vector3(0.12, 0.05, -0.42), Vector3(0.12, 0.03, -0.1), 32.0)
	await _shoot("computer", "back_r", Vector3(-0.1, 0.05, -0.42), Vector3(-0.1, 0.03, -0.1), 32.0)
	await _shoot("computer", "right34", Vector3(0.45, 0.14, 0.18), Vector3(0.18, 0.03, -0.04), 32.0)
	await _shoot("computer", "left34", Vector3(-0.45, 0.14, -0.2), Vector3(-0.15, 0.02, 0.0), 36.0)
	model.show_lid(true, false)
	await _shoot("computer", "lid_open", Vector3(0.0, 0.3, 0.2), Vector3(0.1, 0.06, -0.03), 34.0)
	await _shoot("computer", "lid_well", Vector3(0.1, 0.32, -0.1), Vector3(0.1, 0.05, -0.03), 34.0)
	model.show_lid(false, false)


func _controls() -> void:
	var stick := _scene("res://Scenes/Objects/controllers/sony/sony_js55.tscn", Vector3(0.0, 0.03, 5.0))
	var mouse := _scene("res://Scenes/Objects/peripherals/msx_mouse.tscn", Vector3(1.0, 0.001, 5.0))
	await _frames(30)
	print("[msx] joystick: %d triangles, mouse: %d" % [_triangles(stick), _triangles(mouse)])
	for row: Array in [["joystick", stick, 0.2], ["mouse", mouse, 0.13]]:
		var c := (row[1] as Node3D).global_position + Vector3(0.0, 0.04 if row[0] == "joystick" else 0.015, 0.0)
		var d := float(row[2])
		await _shoot(row[0], "front34", c + Vector3(-0.9, 0.9, 1.2) * d, c)
		await _shoot(row[0], "back34", c + Vector3(0.9, 0.8, -1.2) * d, c)
		await _shoot(row[0], "side", c + Vector3(1.9, 0.1, 0.0) * d, c)
		await _shoot(row[0], "top", c + Vector3(0.0, 1.9, 0.1) * d, c)
	stick.queue_free()
	mouse.queue_free()


func _monitor_views() -> void:
	var at := Vector3(5.0, 0.0, 0.0)
	var tv := _monitor("sony_kx14cp1", at)
	await _frames(30)
	var shell := tv.shell() as SonyKx14cp1Shell
	_ok(shell != null, "the KX-14CP1 has its cabinet")
	_set_down(tv)
	print("[msx] monitor: %d triangles, lamp %s" % [_triangles(tv.shell()), shell.lit_lamp()])
	await _shoot("monitor", "front34", at + Vector3(-0.42, 0.4, 0.74), at + Vector3(0.0, 0.17, 0.0))
	await _shoot("monitor", "front", at + Vector3(0.0, 0.18, 0.95), at + Vector3(0.0, 0.17, 0.0), 30.0)
	await _shoot("monitor", "keys", at + Vector3(0.05, 0.12, 0.45), at + Vector3(0.05, 0.03, 0.15), 40.0)
	await _shoot("monitor", "back34", at + Vector3(-0.4, 0.4, -0.76), at + Vector3(0.0, 0.15, 0.0))
	await _shoot("monitor", "right", at + Vector3(0.75, 0.2, 0.0), at + Vector3(0.0, 0.15, 0.0))
	await _shoot("monitor", "left", at + Vector3(-0.75, 0.2, 0.0), at + Vector3(0.0, 0.15, 0.0))
	tv.queue_free()


func _set_up(sys: RetroSystem, units: Dictionary) -> void:
	var interface: RetroExpansion = units["sony_hbd50_interface"]
	var drive: RetroExpansion = units["sony_hbd50"]
	var recorder: RetroExpansion = units["sony_sdc500"]
	interface.global_position = Vector3(0.13, 0.1, -0.3)
	drive.global_position = Vector3(0.42, drive.size().y * 0.5, -0.1)
	recorder.global_position = Vector3(-0.4, recorder.size().y * 0.5, 0.0)
	sys.build_lead_sockets()
	var port: UnitLeadPort = drive.find_children("*", "UnitLeadPort", true, false)[0]
	await _plug_unit(interface, port)
	(sys.get("_slot2") as XRToolsSnapZone).pick_up_object(interface)
	await _wait(0.5)
	await _plug_unit(recorder, sys.lead_socket("msx_tape"))
	_ok(sys.get_expansions().size() == 3, "the drive, by its interface, and the recorder are on the computer")
	var cart := _media("msx", "/roms/msx/Test.rom", Vector3(0.0, 0.5, 0.5))
	var disk := _media("msx", "/roms/msx/Test.dsk", Vector3(0.3, 0.5, 0.5))
	var tape := _media("msx", "/roms/msx/Test.cas", Vector3(-0.3, 0.5, 0.5))
	await _frames(10)
	(sys.get_node("CartridgeSlot") as XRToolsSnapZone).pick_up_object(cart)
	(drive.get_node("MediaBay") as XRToolsSnapZone).pick_up_object(disk)
	(recorder.get_node("MediaBay") as XRToolsSnapZone).pick_up_object(tape)
	await _wait(1.2)
	var stick := _scene("res://Scenes/Objects/controllers/sony/sony_js55.tscn", Vector3(0.36, 0.03, 0.22))
	var mouse := _scene("res://Scenes/Objects/peripherals/msx_mouse.tscn", Vector3(0.3, 0.001, 0.4))
	var tv := _monitor("sony_kx14cp1", Vector3(0.0, 0.0, -0.75))
	await _frames(30)
	_set_down(tv)
	sys.restore_controller_plug(0, stick.call("get_plug"))
	sys.restore_controller_plug(1, mouse.get("_cable_plug"))
	var lead := _scene("res://Scenes/Objects/cables/scart_cable.tscn", Vector3(0.0, 0.4, -0.4))
	await _frames(10)
	(sys.get_node("ScartOut") as MultiAvPort).pick_up_object(lead.get_node("PlugA0") as Node3D)
	(tv.get_node("ScartIn") as RcaPort).pick_up_object(lead.get_node("PlugB0") as Node3D)
	await _wait(1.5)
	_ok(sys.sends_video_to(tv), "RGB is on the monitor")
	await _shoot("set", "front", Vector3(-0.1, 0.75, 1.0), Vector3(0.0, 0.05, -0.2), 52.0)
	await _shoot("set", "monitor_side", Vector3(0.75, 0.45, -0.7), Vector3(0.15, 0.12, -0.7), 45.0)
	await _shoot("set", "recorder", Vector3(-0.42, 0.42, 0.28), recorder.global_position, 40.0)
	await _shoot("set", "drive", Vector3(0.3, 0.2, 0.35), drive.global_position, 36.0)
	await _shoot("set", "cart", Vector3(-0.05, 0.26, 0.22), Vector3(0.1, 0.07, -0.04), 36.0)
	await _shoot("set", "ports", Vector3(0.48, 0.2, 0.1), Vector3(0.2, 0.03, -0.05), 34.0)
	tv.hide()
	await _shoot("set", "back", Vector3(0.1, 0.4, -0.7), Vector3(0.0, 0.02, -0.12), 50.0)
	await _shoot("set", "slot2", Vector3(0.3, 0.2, -0.42), Vector3(0.13, 0.03, -0.14), 36.0)
	await _shoot("set", "sockets", Vector3(-0.12, 0.16, -0.42), Vector3(-0.06, 0.03, -0.13), 40.0)
	lead.queue_free()
	await _frames(5)
	var av := _scene("res://Scenes/Objects/cables/msx_av_cable.tscn", Vector3(0.0, 0.4, -0.4))
	await _frames(10)
	for p: Node in sys.find_children("*", "MultiAvPort", true, false):
		if str(p.get("connector")) == "msx_av_plug":
			(p as MultiAvPort).pick_up_object(av.get_node("PlugA0") as Node3D)
	await _wait(1.0)
	await _shoot("set", "av", Vector3(-0.12, 0.16, -0.42), Vector3(-0.06, 0.03, -0.13), 40.0)


func _stage() -> void:
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 40)
	floor_mesh.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.36, 0.37, 0.39)
	mat.roughness = 0.9
	floor_mesh.material_override = mat
	add_child(floor_mesh)
	var ground := StaticBody3D.new()
	var slab := CollisionShape3D.new()
	slab.shape = BoxShape3D.new()
	(slab.shape as BoxShape3D).size = Vector3(40.0, 0.2, 40.0)
	ground.add_child(slab)
	ground.position.y = -0.1
	add_child(ground)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.45, 0.47, 0.5)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.85, 0.9)
	env.environment.ambient_light_energy = 0.6
	add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-50.0, -30.0, 0.0)
	key.shadow_enabled = true
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25.0, 150.0, 0.0)
	fill.light_energy = 0.5
	add_child(fill)
	_cam = Camera3D.new()
	_cam.near = 0.005
	add_child(_cam)
	_cam.make_current()


func _shoot(id: String, view: String, eye: Vector3, target: Vector3, fov := 40.0) -> void:
	if _out.is_empty():
		return
	_cam.fov = fov
	_cam.position = eye
	_cam.look_at(target)
	DirAccess.make_dir_recursive_absolute(_out)
	await _frames(20)
	await RenderingServer.frame_post_draw
	var path := _out.path_join("msx_%s_%s.png" % [id, view])
	var err := get_viewport().get_texture().get_image().save_png(path)
	print("[msx] wrote %s (%s)" % [path, err])


func _finish() -> void:
	print("[msx] %s (%d failed)" % ["ALL CHECKS PASSED" if _failures.is_empty() else "FAILURES", _failures.size()])
	for f in _failures:
		print("[msx]   failed: %s" % f)
	get_tree().quit(0 if _failures.is_empty() else 1)
