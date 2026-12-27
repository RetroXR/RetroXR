## The NEC PC-9801RX2 in primitives (pc9801rx2_desktop) with what goes with it, no mods: the computer
## from every side, its disk in and its lever; the keyboard, the PC-9871 mouse, the PC-KD854n; and the
## whole set with every lead in and a key pressed from the desktop pointer's side. Windowed (the
## pictures are the point):
##
##   "$godot" --path RetroXR --resolution 1280x720 res://DevTools/models/pc98_model_probe.tscn \
##       -- --no-mods --out=<folder> [--only=computer,keyboard,mouse,monitor,set]
##
## Without --no-mods it draws an installed mod's models the same way. Prints [pc98] PASS/FAIL lines,
## then writes pc98_<what>_<view>.png.
extends Node3D

const EXPANSION_SCENE := preload("res://Scenes/Objects/expansion.tscn")
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")

var _failures: Array[String] = []
var _cam: Camera3D = null
var _out := ""
var _only: PackedStringArray = []


func _ok(cond: bool, msg: String) -> void:
	print("[pc98] %s  %s" % ["PASS" if cond else "FAIL", msg])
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
		print("[pc98] TIMEOUT")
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
	var sys := _system("pc98", Vector3.ZERO)
	var keys := _unit("pc98_keyboard", Vector3(0.0, 0.0, 0.34))
	await _frames(40)
	_ok(sys.get_model() is RetroSystemModelPc9801Rx2, "the PC-98 is the PC-9801RX2")
	print("[pc98] computer: %d triangles, keyboard: %d" % [_triangles(sys.get_model()), _triangles(keys)])
	if _wants("computer"):
		keys.hide()
		await _computer()
		keys.show()
	if _wants("keyboard"):
		await _keyboard(keys)
	if _wants("mouse"):
		await _mouse_views()
	if _wants("monitor"):
		await _monitor_views()
	if _wants("set"):
		await _set_up(sys, keys)
	_finish()


func _triangles(root: Node) -> int:
	var tris := 0
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if m.mesh != null:
			tris += m.mesh.get_faces().size() / 3
	return tris


func _computer() -> void:
	var c := Vector3(0.0, 0.07, 0.0)
	await _shoot("computer", "front34", Vector3(-0.42, 0.4, 0.62), c)
	await _shoot("computer", "front", Vector3(0.0, 0.09, 0.8), c, 32.0)
	await _shoot("computer", "low", Vector3(-0.09, 0.03, 0.4), Vector3(-0.09, 0.03, 0.16), 34.0)
	await _shoot("computer", "drives", Vector3(0.1, 0.12, 0.42), Vector3(0.1, 0.09, 0.16), 32.0)
	await _shoot("computer", "power", Vector3(0.24, 0.06, 0.34), Vector3(0.14, 0.03, 0.16), 28.0)
	await _shoot("computer", "back34", Vector3(0.45, 0.35, -0.65), c)
	await _shoot("computer", "back", Vector3(0.0, 0.08, -0.8), c, 32.0)
	await _shoot("computer", "back_r", Vector3(0.1, 0.06, -0.4), Vector3(0.1, 0.03, -0.16), 34.0)
	await _shoot("computer", "back_l", Vector3(-0.1, 0.06, -0.4), Vector3(-0.1, 0.03, -0.16), 34.0)
	await _shoot("computer", "top", Vector3(0.0, 0.8, 0.02), c)


func _keyboard(unit: RetroExpansion) -> void:
	var at := unit.global_position
	print("[pc98] keyboard size %s, bottom at %.4f" % [unit.size(), at.y - unit.size().y * 0.5])
	await _shoot("keyboard", "front34", at + Vector3(-0.25, 0.3, 0.38), at)
	await _shoot("keyboard", "top", at + Vector3(0.0, 0.52, 0.02), at)
	await _shoot("keyboard", "left", at + Vector3(-0.12, 0.17, 0.12), at + Vector3(-0.12, 0.0, 0.0), 38.0)
	await _shoot("keyboard", "right", at + Vector3(0.12, 0.17, 0.12), at + Vector3(0.12, 0.0, 0.0), 38.0)
	await _shoot("keyboard", "side", at + Vector3(0.5, 0.04, 0.0), at, 26.0)
	await _shoot("keyboard", "back34", at + Vector3(0.2, 0.16, -0.28), at)


func _mouse_views() -> void:
	var mouse := _scene("res://Scenes/Objects/peripherals/pc98_mouse.tscn", Vector3(1.5, 0.001, 5.0))
	await _frames(30)
	print("[pc98] mouse: %d triangles" % _triangles(mouse))
	var c := mouse.global_position + Vector3(0.0, 0.015, 0.0)
	await _shoot("mouse", "front34", c + Vector3(-0.12, 0.12, 0.15), c)
	await _shoot("mouse", "back34", c + Vector3(0.12, 0.1, -0.15), c)
	await _shoot("mouse", "top", c + Vector3(0.0, 0.24, 0.01), c)
	var plug := mouse.get("_cable_plug") as Node3D
	await _shoot("mouse", "plug", plug.global_position + Vector3(0.05, 0.05, 0.07), plug.global_position)
	mouse.queue_free()


func _monitor_views() -> void:
	var at := Vector3(5.0, 0.0, 0.0)
	var tv := _monitor("nec_kd854n", at)
	await _frames(30)
	_ok(tv.shell() is NecKd854nShell, "the PC-KD854n has its cabinet")
	_set_down(tv)
	print("[pc98] monitor: %d triangles" % _triangles(tv.shell()))
	await _shoot("monitor", "front34", at + Vector3(-0.46, 0.44, 0.8), at + Vector3(0.0, 0.16, 0.0))
	await _shoot("monitor", "front", at + Vector3(0.0, 0.18, 1.0), at + Vector3(0.0, 0.165, 0.0), 30.0)
	await _shoot("monitor", "controls", at + Vector3(0.12, 0.52, 0.2), at + Vector3(0.1, 0.33, 0.055), 34.0)
	await _shoot("monitor", "back34", at + Vector3(-0.44, 0.44, -0.8), at + Vector3(0.0, 0.15, 0.0))
	await _shoot("monitor", "socket", at + Vector3(-0.05, 0.14, -0.4), at + Vector3(0.0, 0.09, -0.2), 30.0)
	await _shoot("monitor", "right", at + Vector3(0.95, 0.2, 0.0), at + Vector3(0.0, 0.16, 0.0), 32.0)
	tv.queue_free()


func _set_up(sys: RetroSystem, keys: RetroExpansion) -> void:
	sys.build_lead_sockets()
	var jack := sys.lead_socket("pc98_keyboard_plug")
	_ok(jack != null, "the computer has its KEYBOARD jack")
	if jack != null:
		await _plug_unit(keys, jack)
	_ok(sys.get_expansions().has(keys), "the keyboard is on the computer")
	var disk := _media("pc98", "/roms/pc98/Test.d88", Vector3(0.3, 0.5, 0.5))
	await _frames(10)
	(sys.get_node("CartridgeSlot") as XRToolsSnapZone).pick_up_object(disk)
	var mouse := _scene("res://Scenes/Objects/peripherals/pc98_mouse.tscn", Vector3(0.3, 0.001, 0.34))
	var tv := _monitor("nec_kd854n", Vector3(0.0, 0.0, 0.0))
	await _frames(30)
	_set_down(tv)
	tv.global_position.y += 0.15
	sys.restore_controller_plug(0, mouse.get("_cable_plug"))
	var lead := _scene("res://Scenes/Objects/cables/pc98_rgb_cable.tscn", Vector3(0.0, 0.4, -0.5))
	await _frames(10)
	var out := _port(sys, "pc98_rgb_plug")
	var into := tv.get_node_or_null("Pc98RgbIn") as RcaPort
	_ok(out != null and into != null, "ANALOG RGB on the computer and the lead's socket on the monitor")
	if out != null and into != null:
		out.pick_up_object(lead.get_node("PlugA0") as Node3D)
		into.pick_up_object(lead.get_node("PlugB0") as Node3D)
	await _wait(1.8)
	_ok(sys.sends_video_to(tv), "the computer's picture is on its monitor")
	_ok(sys.rom_path.get_file() == "Test.d88", "the disk is in drive 1")
	await _shoot("set", "front", Vector3(-0.45, 0.75, 1.15), Vector3(0.0, 0.2, 0.05), 48.0)
	await _shoot("set", "seat", Vector3(0.0, 0.62, 1.05), Vector3(0.0, 0.2, 0.0), 52.0)
	await _shoot("set", "plugs", Vector3(-0.2, 0.1, 0.36), Vector3(-0.12, 0.02, 0.17), 36.0)
	await _shoot("set", "disk", Vector3(0.0, 0.2, 0.42), Vector3(0.1, 0.1, 0.16), 34.0)
	await _shoot("set", "back", Vector3(0.35, 0.45, -0.85), Vector3(0.0, 0.15, -0.1), 46.0)
	await _shoot("set", "rgb_low", Vector3(0.2, 0.1, -0.4), Vector3(0.1, 0.03, -0.18), 34.0)
	await _shoot("set", "rgb_high", Vector3(-0.15, 0.32, -0.46), Vector3(0.0, 0.24, -0.21), 34.0)
	lead.queue_free()
	await _frames(5)
	var vga := _scene("res://Scenes/Objects/cables/pc98_vga_cable.tscn", Vector3(0.0, 0.4, -0.5))
	await _frames(10)
	if out != null:
		out.pick_up_object(vga.get_node("PlugA0") as Node3D)
	await _wait(1.2)
	await _shoot("set", "vga", Vector3(0.25, 0.2, -0.5), Vector3(0.08, 0.04, -0.2), 44.0)


func _port(root: Node, connector: String) -> MultiAvPort:
	for p: Node in root.find_children("*", "MultiAvPort", true, false):
		if str(p.get("connector")) == connector:
			return p as MultiAvPort
	return null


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
	var path := _out.path_join("pc98_%s_%s.png" % [id, view])
	var err := get_viewport().get_texture().get_image().save_png(path)
	print("[pc98] wrote %s (%s)" % [path, err])


func _finish() -> void:
	print("[pc98] %s (%d failed)" % ["ALL CHECKS PASSED" if _failures.is_empty() else "FAILURES", _failures.size()])
	for f in _failures:
		print("[pc98]   failed: %s" % f)
	get_tree().quit(0 if _failures.is_empty() else 1)
