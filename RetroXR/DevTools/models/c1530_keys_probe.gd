## The Datasette in xenu.c1530's shell: what a pointer aimed at its EJECT key and its
## lid reaches first, and what pressing EJECT does. With the mods:
##
##   "$godot" --path RetroXR --resolution 1280x720 res://DevTools/models/c1530_keys_probe.tscn -- --out=<folder>
extends Node3D

const CONSOLE := "c64"
const MENU_SCRIPT := "res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"

var _failures: Array[String] = []
var _menu: Node3D = null
var _cam: Camera3D = null
var _out := ""


func _ok(cond: bool, msg: String) -> void:
	print("[c1530] %s  %s" % ["PASS" if cond else "FAIL", msg])
	if not cond:
		_failures.append(msg)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _ready() -> void:
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[c1530] TIMEOUT")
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
		if "c64_datasette" in SpawnCatalog.spawn_token(CONSOLE, item):
			token = SpawnCatalog.spawn_token(CONSOLE, item)
	await _menu.call("_on_spawn_requested", token)
	var deck: RetroExpansion = null
	for w in 300:
		for n in get_tree().get_nodes_in_group("spawned"):
			if n is RetroExpansion:
				deck = n
		if deck != null:
			break
		await get_tree().process_frame
	_ok(deck != null, "the Datasette spawns")
	if deck == null:
		_finish()
		return
	(deck as RigidBody3D).freeze = true
	deck.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0))
	await _wait(0.6)
	var shell := deck.get("_shell") as Node3D
	print("[c1530] shell %s" % (shell.scene_file_path if shell != null else "none"))
	var eject := deck.get_node_or_null("EjectButton") as VRButton
	_ok(eject != null, "it has an EJECT control")
	if eject != null:
		var m := eject.get("_mesh") as Node3D
		print("[c1530] EjectButton at %s, mesh %s, layer %d, depress %s" % [deck.to_local(eject.global_position),
			m.name if m != null else "none", eject.collision_layer, str(eject.depress_axis)])
		for c in eject.get_children():
			if c is CollisionShape3D:
				print("[c1530]   its box %s at %s" % [((c as CollisionShape3D).shape as BoxShape3D).size, deck.to_local((c as CollisionShape3D).global_position)])
		var key_mesh := shell.find_child("EjectButton", true, false) as MeshInstance3D
		var kab := key_mesh.get_aabb()
		var top := key_mesh.global_transform * Vector3(kab.get_center().x, kab.end.y, kab.get_center().z)
		for dir: Vector3 in [Vector3(0, -1, 0), Vector3(0, -0.7, -0.7).normalized(), Vector3(0, -0.4, -0.9).normalized()]:
			_ok(_aim(top - dir * 0.4, top) == eject, "the pointer reaches the EJECT key from %s" % str(-dir))
	print("[c1530] --- EJECT pressed")
	var tray := deck.get("_tray") as MediaTray
	if eject != null:
		eject.button_pressed.emit()
	await _wait(1.0)
	_ok(tray != null and tray.is_open(), "EJECT opens the door")
	var hinge := deck.get("_lid_hinge") as Node3D
	var hbox: CollisionShape3D = null
	for ch in hinge.get_children():
		if ch is CollisionShape3D:
			hbox = ch
	var hc := hbox.global_position
	_ok(_aim(hc + Vector3(0, 0.4, 0.15), hc) == hinge, "open, the lid is in reach of a hand to push it shut")
	var lp := shell.find_child("LidPivot", true, false) as Node3D
	print("[c1530] LidPivot rotation %s" % (str(lp.rotation_degrees) if lp != null else "none"))
	if not _out.is_empty():
		_cam.position = Vector3(0.1, 0.3, 0.35)
		_cam.look_at(Vector3(0, 0.03, 0))
		for i in 10:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(_out)
		get_viewport().get_texture().get_image().save_png(_out.path_join("c1530_eject.png"))
	_finish()


func _aim(from: Vector3, to: Vector3) -> Node3D:
	var t := InteractionResolver.resolve_desktop(get_world_3d().direct_space_state, from, to + (to - from).normalized() * 0.2, null)
	var n: Node3D = t.action_node if t.action_node != null else t.hit_node
	print("[c1530]   aim hits %s (%s)" % [n.name if n != null else "nothing", t.kind])
	return n


func _report_ray(from: Vector3, to: Vector3, what: String) -> void:
	var space := get_world_3d().direct_space_state
	var exclude: Array[RID] = []
	var hits: Array[String] = []
	for i in 5:
		var q := PhysicsRayQueryParameters3D.create(from, to)
		q.collide_with_areas = true
		q.exclude = exclude
		var r := space.intersect_ray(q)
		if r.is_empty():
			break
		var col := r["collider"] as CollisionObject3D
		hits.append("%s(L%d)" % [col.name, col.collision_layer])
		exclude.append(r["rid"])
	print("[c1530] %s hits, in order: %s" % [what, ", ".join(hits)])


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


func _finish() -> void:
	print("[c1530] %s (%d failed)" % ["ALL CHECKS PASSED" if _failures.is_empty() else "FAILURES", _failures.size()])
	for f in _failures:
		print("[c1530]   failed: %s" % f)
	get_tree().quit(0 if _failures.is_empty() else 1)
