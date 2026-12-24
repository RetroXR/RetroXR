## Sinclair's two computers in primitives (zx81_primitive, zxspectrum_primitive) with their
## units, no mods: each from the front, over its keys and at its back, the RAM pack and the
## Interface 2 alone and on their machines (a cartridge in, a joystick's ports), the cassette
## recorder shut and open, and the two sets. Windowed (the pictures are the point):
##
##   "$godot" --path RetroXR --resolution 1280x720 res://DevTools/models/sinclair_probe.tscn \
##       -- --no-mods --out=<folder> [--only=zx81,spectrum,units,sets]
##
## Prints [sinclair] PASS/FAIL lines, then writes sinclair_<what>_<view>.png.
extends Node3D

const EXPANSION_SCENE := preload("res://Scenes/Objects/expansion.tscn")
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")

var _failures: Array[String] = []
var _cam: Camera3D = null
var _out := ""
var _only: PackedStringArray = []


func _ok(cond: bool, msg: String) -> void:
	print("[sinclair] %s  %s" % ["PASS" if cond else "FAIL", msg])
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


func _zone(sys: RetroSystem, unit: RetroExpansion) -> XRToolsSnapZone:
	var zone := sys.get_node_or_null(SystemExpansions.unit_socket_name(ExpansionCatalog.socket_of(unit.expansion_id))) as XRToolsSnapZone
	return zone if zone != null and zone.enabled and bool(zone.snap_filter.call(unit)) else null


func _ready() -> void:
	get_tree().create_timer(240.0).timeout.connect(func() -> void:
		print("[sinclair] TIMEOUT")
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
	var zx81 := _system("zx81", Vector3.ZERO)
	var spec := _system("zxspectrum", Vector3(2.0, 0.0, 0.0))
	var pack := _unit("zx81_ram_pack", Vector3(0.0, 0.0, 2.0))
	var if2 := _unit("zx_interface2", Vector3(2.0, 0.0, 2.0))
	var rec := _unit("zxspectrum_recorder", Vector3(4.0, 0.0, 0.0))
	await _frames(30)
	_ok(zx81.get_model() is RetroSystemModelZx81, "the ZX81 wears its primitive")
	_ok(spec.get_model() is RetroSystemModelZxSpectrum, "the Spectrum wears its primitive")
	for k: String in ["zx81_ram_pack", "zx_interface2", "cassette_recorder"]:
		print("[sinclair] %s: %d triangles" % [k, UnitBody.triangle_count(k)])
	if _wants("zx81"):
		var c := zx81.global_position
		await _shoot("zx81", "front34", c + Vector3(-0.2, 0.26, 0.3), c + Vector3(0.0, 0.01, 0.0))
		await _shoot("zx81", "keys", c + Vector3(0.0, 0.24, 0.13), c + Vector3(0.0, 0.02, 0.02))
		await _shoot("zx81", "left34", c + Vector3(-0.3, 0.12, -0.1), c + Vector3(-0.05, 0.015, 0.0), 32.0)
		await _shoot("zx81", "back34", c + Vector3(0.18, 0.18, -0.3), c + Vector3(0.0, 0.015, -0.03))
		await _shoot("zx81", "side", c + Vector3(0.45, 0.03, 0.0), c + Vector3(0.0, 0.02, 0.0), 28.0)
	if _wants("spectrum"):
		var c := spec.global_position
		await _shoot("spectrum", "front34", c + Vector3(-0.22, 0.26, 0.32), c + Vector3(0.0, 0.01, 0.0))
		await _shoot("spectrum", "keys", c + Vector3(0.0, 0.26, 0.12), c + Vector3(0.0, 0.02, 0.01))
		await _shoot("spectrum", "back34", c + Vector3(0.2, 0.15, -0.32), c + Vector3(0.0, 0.015, -0.03))
		await _shoot("spectrum", "back", c + Vector3(0.0, 0.04, -0.42), c + Vector3(0.0, 0.015, -0.07), 32.0)
		await _shoot("spectrum", "side", c + Vector3(0.45, 0.03, 0.0), c + Vector3(0.0, 0.015, 0.0), 28.0)
		await _shoot("spectrum", "low", c + Vector3(-0.2, 0.03, 0.26), c + Vector3(-0.04, 0.01, 0.04), 32.0)
	if _wants("units"):
		var p := pack.global_position
		await _shoot("rampack", "front34", p + Vector3(-0.14, 0.05, 0.2), p, 32.0)
		await _shoot("rampack", "back34", p + Vector3(0.16, 0.08, -0.18), p, 32.0)
		var i := if2.global_position
		await _shoot("if2", "front34", i + Vector3(-0.14, 0.14, 0.2), i, 36.0)
		await _shoot("if2", "back34", i + Vector3(0.14, 0.13, -0.2), i, 36.0)
		var r := rec.global_position
		await _shoot("recorder", "front34", r + Vector3(-0.2, 0.28, 0.32), r)
		await _shoot("recorder", "back34", r + Vector3(-0.2, 0.2, -0.32), r)
	if _wants("sets"):
		var zp := _zone(zx81, pack)
		var zi := _zone(spec, if2)
		_ok(zp != null and zi != null, "each unit's socket is on its machine")
		if zp != null and zi != null:
			zp.pick_up_object(pack)
			zi.pick_up_object(if2)
			await _wait(0.6)
			_ok(zx81.get_expansions().has(pack) and spec.get_expansions().has(if2), "both units are on")
			var cart := _media("zxspectrum", "/roms/zxspectrum/Test.rom", Vector3(2.0, 0.5, 2.0))
			await _frames(5)
			await _shoot("set_zx81", "back34", zx81.global_position + Vector3(0.24, 0.2, -0.36), zx81.global_position + Vector3(0.0, 0.03, -0.05))
			await _shoot("set_zx81", "side", zx81.global_position + Vector3(0.5, 0.05, -0.05), zx81.global_position + Vector3(0.0, 0.03, -0.05), 30.0)
			await _shoot("set_spectrum", "back34", spec.global_position + Vector3(-0.24, 0.24, -0.38), spec.global_position + Vector3(0.0, 0.01, -0.06))
			var bay := if2.get_node("MediaBay") as XRToolsSnapZone
			bay.pick_up_object(cart)
			await _wait(0.6)
			_ok(if2.lever_closed() and if2.get_loaded_media_path().ends_with("Test.rom"), "a cartridge is in and the door is up")
			await _shoot("set_spectrum", "cart", spec.global_position + Vector3(-0.2, 0.2, 0.2), spec.global_position + Vector3(0.0, 0.02, -0.07), 36.0)
			await _shoot("set_spectrum", "cart_side", spec.global_position + Vector3(0.45, 0.05, -0.1), spec.global_position + Vector3(0.0, 0.02, -0.08), 24.0)
		var tape := _media("zxspectrum", "/roms/zxspectrum/Test.tap", Vector3(4.0, 0.5, 2.0))
		await _frames(5)
		(rec.get_node("MediaBay") as XRToolsSnapZone).pick_up_object(tape)
		await _wait(0.6)
		_ok(rec.get_loaded_media_path().ends_with("Test.tap"), "a cassette is in the recorder")
		await _shoot("recorder", "loaded", rec.global_position + Vector3(-0.16, 0.26, 0.26), rec.global_position + Vector3(0.0, 0.0, 0.03))
	_finish()


func _stage() -> void:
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
	var path := _out.path_join("sinclair_%s_%s.png" % [id, view])
	var err := get_viewport().get_texture().get_image().save_png(path)
	print("[sinclair] wrote %s (%s)" % [path, err])


func _finish() -> void:
	print("[sinclair] %s (%d failed)" % ["ALL CHECKS PASSED" if _failures.is_empty() else "FAILURES", _failures.size()])
	for f in _failures:
		print("[sinclair]   failed: %s" % f)
	get_tree().quit(0 if _failures.is_empty() else 1)
