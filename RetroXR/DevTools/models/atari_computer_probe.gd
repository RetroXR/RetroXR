## Atari's two computers in primitives (atari800xl_primitive, atari520st_primitive) with what
## goes with them, no mods: each from the front, over its keys and at its back; the 1050, the
## 1010 and the SF354 alone; the 800XL with its chain and a cartridge; the ST with its drive,
## mouse and monitor; both monitors. Windowed (the pictures are the point):
##
##   "$godot" --path RetroXR --resolution 1280x720 res://DevTools/models/atari_computer_probe.tscn \
##       -- --no-mods --out=<folder> [--only=xl,st,units,monitors,bricks,sets]
##
## Prints [atari] PASS/FAIL lines, then writes atari_<what>_<view>.png.
extends Node3D

const EXPANSION_SCENE := preload("res://Scenes/Objects/expansion.tscn")
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")

var _failures: Array[String] = []
var _cam: Camera3D = null
var _out := ""
var _only: PackedStringArray = []


func _ok(cond: bool, msg: String) -> void:
	print("[atari] %s  %s" % ["PASS" if cond else "FAIL", msg])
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
	get_tree().create_timer(240.0).timeout.connect(func() -> void:
		print("[atari] TIMEOUT")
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
	var xl := _system("atari800", Vector3.ZERO)
	var st := _system("atarist", Vector3(3.0, 0.0, 0.0))
	await _frames(30)
	_ok(xl.get_model() is RetroSystemModelAtari800XL, "the 800XL wears its primitive")
	_ok(st.get_model() is RetroSystemModelAtari520ST, "the ST wears its primitive")
	for sys: RetroSystem in [xl, st]:
		var tris := 0
		for m: MeshInstance3D in sys.get_model().find_children("*", "MeshInstance3D", true, false):
			if m.mesh != null:
				for f in m.mesh.get_surface_count():
					var arrays := m.mesh.surface_get_arrays(f)
					var index: Variant = arrays[Mesh.ARRAY_INDEX]
					tris += ((index as PackedInt32Array).size() if index != null else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
		print("[atari] %s: %d triangles" % [sys.systemid, tris])
	for k: String in ["atari_1050", "atari_1010", "atari_sf354"]:
		print("[atari] %s: %d triangles" % [k, UnitBody.triangle_count(k)])
	for row: Array in [["xl", xl], ["st", st]]:
		if not _wants(row[0]):
			continue
		var c := (row[1] as RetroSystem).global_position
		await _shoot(row[0], "front34", c + Vector3(-0.35, 0.36, 0.48), c + Vector3(0.0, 0.02, 0.0))
		await _shoot(row[0], "keys", c + Vector3(0.0, 0.42, 0.2), c + Vector3(0.0, 0.03, 0.02))
		await _shoot(row[0], "keys_right", c + Vector3(0.12, 0.2, 0.18), c + Vector3(0.12, 0.04, 0.03), 36.0)
		await _shoot(row[0], "back34", c + Vector3(0.36, 0.25, -0.48), c + Vector3(0.0, 0.02, -0.03))
		await _shoot(row[0], "back_l", c + Vector3(0.1, 0.05, -0.38), c + Vector3(0.1, 0.02, -0.1), 32.0)
		await _shoot(row[0], "back_r", c + Vector3(-0.1, 0.05, -0.38), c + Vector3(-0.1, 0.02, -0.1), 32.0)
		await _shoot(row[0], "right34", c + Vector3(0.45, 0.14, 0.22), c + Vector3(0.18, 0.02, 0.0), 32.0)
		await _shoot(row[0], "left34", c + Vector3(-0.45, 0.14, -0.2), c + Vector3(-0.15, 0.02, 0.0), 36.0)
		await _shoot(row[0], "side", c + Vector3(0.7, 0.04, 0.0), c + Vector3(0.0, 0.03, 0.0), 24.0)
		await _shoot(row[0], "top_back", c + Vector3(0.0, 0.3, -0.12), c + Vector3(0.0, 0.05, -0.05), 40.0)
	var drive := _unit("atari_1050", Vector3(0.0, 0.0, 3.0))
	var recorder := _unit("atari_1010", Vector3(1.0, 0.0, 3.0))
	var sf354 := _unit("atari_sf354", Vector3(2.0, 0.0, 3.0))
	await _frames(20)
	if _wants("units"):
		for unit: RetroExpansion in [drive, recorder, sf354]:
			var u := unit.global_position
			var r := unit.size().length()
			await _shoot(unit.expansion_id, "front34", u + Vector3(-0.55, 0.5, 0.85) * r * 1.3, u)
			await _shoot(unit.expansion_id, "back34", u + Vector3(0.5, 0.45, -0.9) * r * 1.3, u)
			await _shoot(unit.expansion_id, "back", u + Vector3(0.0, 0.05, -1.4) * r, u, 36.0)
	if _wants("monitors"):
		var i := 0
		for id: String in ["atari_sm124", "atari_sc1224"]:
			var at := Vector3(5.0 + i, 0.0, 0.0)
			var tv := _monitor(id, at)
			i += 1
			await _frames(30)
			_ok(tv.shell() is AtariStMonitorShell, "%s has its cabinet" % id)
			_set_down(tv)
			await _shoot(id, "front34", at + Vector3(0.42, 0.36, 0.66), at + Vector3(0.0, 0.14, 0.0))
			await _shoot(id, "front", at + Vector3(0.0, 0.16, 0.8), at + Vector3(0.0, 0.14, 0.0), 34.0)
			await _shoot(id, "back34", at + Vector3(0.4, 0.34, -0.66), at + Vector3(0.0, 0.12, 0.0))
			await _shoot(id, "back", at + Vector3(0.0, 0.08, -0.5), at + Vector3(0.0, 0.06, -0.1), 32.0)
	if _wants("bricks"):
		var i := 0
		for id: String in ["atari800xl_power_supply", "atari1050_power_supply", "atari520st_power_supply", "atari_sf354_power_supply"]:
			var at := Vector3(8.0 + i, 0.0, 0.0)
			i += 1
			var brick := (load("res://Scenes/Objects/power/power_brick.tscn") as PackedScene).instantiate() as PowerBrick
			brick.brick_id = id
			brick.variant = "usa"
			add_child(brick)
			brick.global_position = at + Vector3(0.0, 0.05, 0.0)
			await _wait(0.4)
			await _shoot(id, "front34", at + Vector3(-0.25, 0.3, 0.4), at + Vector3(0.0, 0.03, 0.0))
			brick.queue_free()
	if _wants("sets"):
		await _sets(xl, st, drive, recorder, sf354)
	_finish()


func _sets(xl: RetroSystem, st: RetroSystem, drive: RetroExpansion, recorder: RetroExpansion, sf354: RetroExpansion) -> void:
	drive.global_position = Vector3(0.36, drive.size().y * 0.5, 0.0)
	recorder.global_position = Vector3(-0.36, recorder.size().y * 0.5, 0.0)
	sf354.global_position = Vector3(3.4, sf354.size().y * 0.5, 0.0)
	xl.build_lead_sockets()
	st.build_lead_sockets()
	await _plug_unit(drive, xl.lead_socket("atari_sio"))
	for port in drive.own_lead_sockets():
		if port.picked_up_object == null:
			await _plug_unit(recorder, port)
			break
	await _plug_unit(sf354, st.lead_socket("atari_st_floppy"))
	_ok(xl.get_expansions().size() == 2 and st.get_expansions().size() == 1, "the units are on their computers")
	var car := _media("atari800", "/roms/atari800/Test.car", Vector3(0.0, 0.5, 0.5))
	var disk := _media("atari800", "/roms/atari800/Test.atr", Vector3(0.3, 0.5, 0.5))
	var tape := _media("atari800", "/roms/atari800/Test.cas", Vector3(-0.3, 0.5, 0.5))
	var floppy := _media("atarist", "/roms/atarist/Test.st", Vector3(3.3, 0.5, 0.5))
	await _frames(10)
	(xl.get_node("CartridgeSlot") as XRToolsSnapZone).pick_up_object(car)
	(drive.get_node("MediaBay") as XRToolsSnapZone).pick_up_object(disk)
	(recorder.get_node("MediaBay") as XRToolsSnapZone).pick_up_object(tape)
	(sf354.get_node("MediaBay") as XRToolsSnapZone).pick_up_object(floppy)
	await _wait(1.2)
	_ok(drive.get_loaded_media_path().ends_with("Test.atr") and recorder.get_loaded_media_path().ends_with("Test.cas")
		and sf354.get_loaded_media_path().ends_with("Test.st"), "each unit has its medium")
	var c := xl.global_position
	await _shoot("set_xl", "front", c + Vector3(0.0, 0.5, 0.85), c + Vector3(0.0, 0.03, 0.0), 48.0)
	await _shoot("set_xl", "back", c + Vector3(0.1, 0.45, -0.8), c + Vector3(0.0, 0.02, -0.1), 48.0)
	await _shoot("set_xl", "cart", c + Vector3(-0.2, 0.26, 0.2), c + Vector3(0.0, 0.07, -0.05), 36.0)
	var pivot := recorder.find_child("LidPivot", true, false) as Node3D
	var r := recorder.global_position
	await _shoot("set_xl", "recorder", r + Vector3(0.05, 0.3, 0.2), r, 40.0)
	print("[atari] the recorder's lid %s" % (pivot.rotation_degrees if pivot != null else Vector3.INF))
	var tv := _monitor("atari_sc1224", Vector3(3.0, 0.0, -0.42))
	var mouse := _scene("res://Scenes/Objects/peripherals/atari_st_mouse.tscn", Vector3(3.35, 0.001, 0.25))
	await _frames(30)
	_set_down(tv)
	await _shoot("mouse", "front34", mouse.global_position + Vector3(-0.12, 0.13, -0.16), mouse.global_position + Vector3(0.0, 0.015, 0.0), 34.0)
	await _shoot("mouse", "side", mouse.global_position + Vector3(0.25, 0.03, 0.0), mouse.global_position + Vector3(0.0, 0.015, 0.0), 30.0)
	st.restore_controller_plug(0, mouse.get("_cable_plug"))
	var lead := _scene("res://Scenes/Objects/cables/atari_st_monitor_cable.tscn", Vector3(3.0, 0.4, -0.8))
	await _frames(10)
	for p in st.find_children("*", "RcaPort", true, false):
		(p as RcaPort).pick_up_object(lead.get_node("PlugA0"))
	(tv.get_node("AtariStIn") as RcaPort).pick_up_object(lead.get_node("PlugB0"))
	await _wait(1.5)
	_ok(st.sends_video_to(tv), "the ST is on its monitor")
	c = st.global_position
	await _shoot("set_st", "front", c + Vector3(0.0, 0.5, 0.9), c + Vector3(0.05, 0.1, -0.1), 48.0)
	await _shoot("set_st", "back", c + Vector3(0.35, 0.5, -1.1), c + Vector3(0.0, 0.05, -0.2), 48.0)
	await _shoot("set_st", "mouse_port", c + Vector3(0.42, 0.16, 0.12), c + Vector3(0.22, 0.02, 0.05), 34.0)
	tv.hide()
	await _shoot("set_st", "sockets", c + Vector3(-0.02, 0.1, -0.32), c + Vector3(-0.02, 0.02, -0.12), 50.0)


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
	var path := _out.path_join("atari_%s_%s.png" % [id, view])
	var err := get_viewport().get_texture().get_image().save_png(path)
	print("[atari] wrote %s (%s)" % [path, err])


func _finish() -> void:
	print("[atari] %s (%d failed)" % ["ALL CHECKS PASSED" if _failures.is_empty() else "FAILURES", _failures.size()])
	for f in _failures:
		print("[atari]   failed: %s" % f)
	get_tree().quit(0 if _failures.is_empty() else 1)
