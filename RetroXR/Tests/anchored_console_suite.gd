## What the suites of the RetroSystemModelAnchored consoles share: supracan_tests,
## gametank_tests, uzebox_tests. Not a suite itself.
extends "res://Tests/test_suite.gd"

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")

var systemid := ""
var model_row := ""
var cases := 0
var _spawned: Array = []


## The suite's own checks.
func _checks() -> void:
	pass


func _ready() -> void:
	get_tree().create_timer(150.0).timeout.connect(func() -> void:
		print("[%s] FAIL  timed out" % suite_tag)
		get_tree().quit(1))
	await _checks()
	await _shot()
	await _clear()
	_eq(_case_count(), cases, "suite/every case ran")
	_finish()


## Windowed, with `-- --shots=<folder>`: what the checks left standing, from the front and behind.
func _shot() -> void:
	var folder := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			folder = a.substr(8)
	if folder.is_empty():
		return
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.45, 0.47, 0.5)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.7
	add_child(env)
	var key := DirectionalLight3D.new()
	add_child(key)
	key.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
	var cam := Camera3D.new()
	cam.fov = 35.0
	cam.near = 0.005
	add_child(cam)
	cam.make_current()
	for view: Array in [["front", Vector3(-0.3, 0.45, 0.6), Vector3(0.0, 0.03, 0.05)], ["back", Vector3(0.2, 0.3, -0.45), Vector3(0.0, 0.03, 0.0)],
			["pad", Vector3(0.0, 0.25, 0.7), Vector3(0.0, 0.0, 0.5)]]:
		cam.position = Vector3(0.0, 1.0, 0.0) + (view[1] as Vector3)
		cam.look_at(Vector3(0.0, 1.0, 0.0) + (view[2] as Vector3))
		await _wait(60)
		get_viewport().get_texture().get_image().save_png(folder.path_join("%s_%s.png" % [suite_tag, view[0]]))


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _clear() -> void:
	for n: Variant in _spawned:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_spawned.clear()
	await _wait(8)


func _put(node: Node3D, at: Vector3) -> Node3D:
	if node is RigidBody3D:
		(node as RigidBody3D).freeze = true
	node.position = at
	add_child(node)
	node.add_to_group("spawned")
	_spawned.append(node)
	await _wait(12)
	return node


func _console() -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = systemid
	return await _put(sys, Vector3(0.0, 1.0, 0.0)) as RetroSystem


func _media(file: String) -> RigidBody3D:
	var cart := CART_SCENE.instantiate() as RigidBody3D
	cart.set("systemid", systemid)
	cart.set("rom_path", "/roms/%s/%s" % [systemid, file])
	cart.set("game_label", file.get_basename())
	return await _put(cart, Vector3(0.6, 1.0, 0.0)) as RigidBody3D


## The registry's row, the card, the supply.
func _registry(card_has: Array, brick: String) -> void:
	var rows := SystemModelRegistry.rows_for(systemid)
	_eq(rows.map(func(r: Dictionary) -> String: return str(r.get("id", ""))), [model_row], "registry/its own model alone")
	SystemModelRegistry.register_mod_row("t.anchored:m", {"platform": systemid, "label": "M", "replaces": model_row,
		"scene": "res://Scenes/Objects/system_models/%s.tscn" % model_row}, "t.anchored")
	var shown := SystemModelRegistry.rows_for(systemid).map(func(r: Dictionary) -> String: return str(r.get("id", "")))
	_eq(shown, ["t.anchored:m"], "registry/a mod's takes its place")
	SystemModelRegistry.drop_mod("t.anchored")
	var card := SpawnCatalog.items_for(systemid)
	var labels := card.map(func(i: Dictionary) -> String: return str(i.get("label", "")))
	_ok(card_has.all(func(l: String) -> bool: return labels.has(l)) and not labels.has("Primitive System"), "registry/its card", str(labels))
	var power := PowerProfiles.for_machine(model_row, systemid)
	_ok(str(power.get("brick", "")) == brick and PowerBrickCatalog.has(brick), "registry/its adapter is %s" % brick, str(power))


## The body: its parts, its size, its cost.
func _body(body: Node3D, parts: Array, lo_mm: Vector3, hi_mm: Vector3, most: int) -> void:
	add_child(body)
	_spawned.append(body)
	var missing := parts.filter(func(p: String) -> bool: return body.find_child(p, true, false) == null)
	_ok(missing.is_empty(), "body/%s has every part and empty" % body.get_child(0).name, str(missing))
	var box := AABB()
	var tris := 0
	var draws := 0
	var first := true
	for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		var b := mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
		draws += mi.mesh.get_surface_count()
		for s in mi.mesh.get_surface_count():
			tris += (mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	_ok((box.position * 1000.0).distance_to(lo_mm) < 3.0 and (box.end * 1000.0).distance_to(hi_mm) < 3.0,
		"body/it is the real one's size", "%s .. %s" % [box.position * 1000.0, box.end * 1000.0])
	_ok(tris <= most and draws <= 16, "body/it is cheap", "%d triangles, %d surfaces" % [tris, draws])


## The sockets, each on its empty and facing out.
func _sockets(sys: RetroSystem, model: RetroSystemModelAnchored) -> void:
	var off: Array = []
	for i in model.port_marks.size():
		var port := sys.get_node_or_null("ControllerPort%d" % (i + 1)) as XRToolsSnapZone
		if port == null or not port.enabled or port.global_position.distance_to(model.part(model.port_marks[i]).global_position) > 0.0005 \
				or port.global_basis.z.normalized().dot(sys.global_basis.z) < 0.999:
			off.append(model.port_marks[i])
	_ok(off.is_empty(), "system/two controller ports, on the front", str(off))
	# The S-Video jack is one of these too.
	var jacks := sys.find_children("*", "RcaPort", true, false).filter(func(j: Node) -> bool: return j.name != &"SvideoOut")
	for row: Array in model.jack_marks:
		var at := model.part(str(row[1])).global_position
		var found := false
		for j: Node3D in jacks:
			if int(j.get("channel")) == int(row[0]) and j.global_position.distance_to(at) < 0.0005 \
					and j.global_basis.z.normalized().dot(-sys.global_basis.z) > 0.999:
				found = true
		if not found:
			off.append(row[1])
	_ok(off.is_empty() and jacks.size() == model.jack_marks.size(), "system/its phono jacks are on the back, one plug each", "%s %d" % [off, jacks.size()])
	var dc := sys.find_children("*", "DcPort", true, false)
	_ok(dc.size() == 1 and (dc[0] as Node3D).global_position.distance_to(model.part(model.dc_mark).global_position) < 0.015
			and (dc[0] as Node3D).global_basis.z.normalized().dot(-sys.global_basis.z) > 0.999 and str(dc[0].get("connector")) == "barrel_5_5x2_1",
		"system/its power jack is on the back", str(dc))


func _media_seat(sys: RetroSystem, model: RetroSystemModelAnchored, file: String, up: Vector3, face: Vector3) -> RigidBody3D:
	var cart := await _media(file)
	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	slot.pick_up_object(cart)
	await _secs(0.8)
	var want := model.to_global(model.seat.origin * 0.001)
	_ok(slot.picked_up_object == cart and cart.global_position.distance_to(want) < 0.001
			and cart.global_basis.y.normalized().dot(sys.global_basis * up) > 0.999 and cart.global_basis.z.normalized().dot(sys.global_basis * face) > 0.999,
		"system/its media seats where the real one does", "%s want %s" % [sys.to_local(cart.global_position) * 1000.0, sys.to_local(want) * 1000.0])
	return cart


func _lamp(model: RetroSystemModelAnchored) -> void:
	var was := model.lamp_lit()
	model.on_power_on()
	var lit := model.lamp_lit()
	model.on_power_off()
	_eq([was, lit, model.lamp_lit()], [false, true, false], "system/the lamp is lit while it runs")


## A pad plugged into port 1, its cap for each bit moving, and its frame reaching the core.
func _pad_checks(sys: RetroSystem, scene: String, wanted: Dictionary) -> AnimatedController:
	var pad := await _put((load(scene) as PackedScene).instantiate() as Node3D, Vector3(0.0, 1.0, 0.5)) as AnimatedController
	await _wait(10)
	var bits := {}
	for b: Dictionary in pad.get("_buttons"):
		bits[str((b["node"] as Node).name)] = int(b["bit"])
	_eq(bits, wanted, "pad/each button is the one the core reads there")
	var plug := pad.call("get_plug") as Node3D
	_ok(plug != null and sys.call("_accepts_plug", plug), "pad/its plug fits")
	var port := sys.get_node("ControllerPort1") as XRToolsSnapZone
	port.pick_up_object(plug)
	await _secs(0.4)
	_ok(sys.port_holder(0) == pad and plug.global_position.distance_to(port.global_position) < 0.001, "pad/it goes in port 1")
	_ok(ScenePersistence.is_known_controller_scene(scene), "pad/a save may name it")
	return pad
