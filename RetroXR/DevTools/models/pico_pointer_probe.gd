## Does the desktop pointer reach the Sega Pico's buttons? For each VRButton on the Pico, aim
## InteractionResolver.resolve_desktop at its cap from a player's eye and print what wins, and every
## hit along the ray. `--mod` mounts the checkout's packed xenu.pico (res://mods/xenu.pico.zip).
##   godot --headless --path RetroXR res://DevTools/models/pico_pointer_probe.tscn -- --no-mods   (the game's Pico)
##   godot --headless --path RetroXR res://DevTools/models/pico_pointer_probe.tscn -- --no-mods --mod   (xenu.pico)
## `--shots --rom=<a Pico ROM with Storyware pictures> --out=<dir>` (WINDOWED, never --headless; with --mod it mounts
## xenu.picocart too): a d-pad key hovered by the desktop pointer, the book loose beside the Pico, then seated and
## turned to its last page.
extends Node3D

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
## Where the eye is, from the cap: up and toward the player (the pad's +Z is the player's side).
const EYE := Vector3(0.0, 0.40, 0.30)


func _ready() -> void:
	get_tree().create_timer(60.0).timeout.connect(func() -> void:
		print("[probe] TIMEOUT")
		get_tree().quit(2))
	var mod := "--mod" in OS.get_cmdline_user_args()
	if mod and not _mount("xenu.pico"):
		get_tree().quit(1)
		return
	var shots := "--shots" in OS.get_cmdline_user_args()
	if shots and mod:
		_mount("xenu.picocart")
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = "sega_pico"
	sys.freeze = true
	add_child(sys)
	sys.global_position = Vector3(0, 1, 0)
	for i in 60:
		await get_tree().physics_frame
	var model := sys.get_model()
	print("[probe] leg %s, model %s (%s)" % ["mod" if mod else "game", model, model.get_script().resource_path if model else ""])
	var space := get_world_3d().direct_space_state
	# What a press would pick up with: without one the console's own box means nothing and stops the walk.
	var grabber := Node3D.new()
	add_child(grabber)
	var buttons: Array = sys.find_children("*", "VRButton", true, false)
	var hit := 0
	var tried := 0
	for b: VRButton in buttons:
		if not b.is_visible_in_tree() or b.collision_layer == 0:
			continue
		var vol := b.desktop_aim_volume()
		if vol.is_empty():
			print("[probe] %s: no mesh" % b.name)
			continue
		var at: Vector3 = (vol["to_local"] as Transform3D).affine_inverse() * (vol["box"] as AABB).get_center()
		var from := at + EYE
		var to := from + (at - from) * 2.0
		var t := InteractionResolver.resolve_desktop(space, from, to, grabber)
		var won: Node = (t.pointer_event_target if t.pointer_event_target != null else t.action_node) if t.is_valid() else null
		var ok := won == b
		tried += 1
		hit += 1 if ok else 0
		print("[probe] %s %s at %s: winner %s (%s)" % ["OK  " if ok else "MISS", str(sys.get_path_to(b)), at,
				str(sys.get_path_to(won)) if won != null and sys.is_ancestor_of(won) else str(won), t.kind if t.is_valid() else "none"])
		_hits(space, from, to, at)
	if "--meshes" in OS.get_cmdline_user_args():
		for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			if not m.is_visible_in_tree() or m.mesh == null:
				continue
			var box := model.global_transform.affine_inverse() * m.global_transform * m.get_aabb()
			print("[probe] mesh %s: y %.4f..%.4f, x %.3f..%.3f, z %.3f..%.3f" % [model.get_path_to(m), box.position.y, box.end.y,
					box.position.x, box.end.x, box.position.z, box.end.z])
		for c: CollisionShape3D in sys.find_children("*", "CollisionShape3D", false, false):
			if c.shape is BoxShape3D:
				var bb := model.global_transform.affine_inverse() * c.global_transform * AABB(-(c.shape as BoxShape3D).size / 2.0, (c.shape as BoxShape3D).size)
				print("[probe] box %s: y %.4f..%.4f, x %.3f..%.3f, z %.3f..%.3f" % [sys.get_path_to(c), bb.position.y, bb.end.y, bb.position.x, bb.end.x, bb.position.z, bb.end.z])
	print("[probe] RESULT %d of %d buttons reached by the desktop pointer" % [hit, tried])
	if shots:
		await _shots(sys, space, grabber)
	get_tree().quit(0 if hit == tried else 1)


func _arg(key: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return a.get_slice("=", 1)
	return ""


func _shots(sys: RetroSystem, space: PhysicsDirectSpaceState3D, grabber: Node3D) -> void:
	var out := _arg("--out")
	# The boot's loading overlay is a CanvasLayer over everything: off, as the other model probes do.
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	LoadingOverlay.suspend()
	var light := DirectionalLight3D.new()
	add_child(light)
	light.rotation_degrees = Vector3(-60, 30, 0)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.35, 0.33, 0.3)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.6)
	add_child(env)
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.fov = 40.0
	var model := sys.get_model()
	# 1. A d-pad key under the pointer, as the desktop's would be: the resolver's answer is what is told ENTERED.
	var key: VRButton = null
	for b: VRButton in sys.find_children("*", "VRButton", true, false):
		if str(b.name) == "Key4":
			key = b
	if key != null:
		var vol := key.desktop_aim_volume()
		var at: Vector3 = (vol["to_local"] as Transform3D).affine_inverse() * (vol["box"] as AABB).get_center()
		var t := InteractionResolver.resolve_desktop(space, at + EYE, at - EYE, grabber)
		var target := t.pointer_event_target if t.pointer_event_target != null else t.action_node
		print("[probe] shot hover: the pointer on Key4 resolves to %s" % target)
		XRToolsPointerEvent.entered(grabber, target, at)
		await _shot(cam, out, "hover_key", at + Vector3(0.05, 0.16, 0.17), at)
		XRToolsPointerEvent.exited(grabber, target, at)
	# 2. The book loose beside the Pico, face up.
	var rom := _arg("--rom")
	if rom.is_empty():
		return
	var cart := (load("res://Scenes/Objects/media/cartridge.tscn") as PackedScene).instantiate() as RetroCartridge
	cart.systemid = "sega_pico"
	cart.rom_path = rom
	add_child(cart)
	cart.freeze = true
	cart.global_transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), sys.global_position + Vector3(0.45, 0.02, 0.0))
	for i in 120:
		await get_tree().process_frame
	print("[probe] shot loose: spreads %s, cover %s" % [cart.get_meta("pico_spreads", 0), cart.get("_storyware_cover")])
	await _shot(cam, out, "book_loose", cart.global_position + Vector3(0.0, 0.42, 0.12), cart.global_position)
	# 3. Seated, every leaf it has turned.
	sys.restore_cartridge(cart)
	for i in 30:
		await get_tree().physics_frame
	var pages: Array = cart.get_meta("pico_pages", [])
	for g: PicoPageHinge in pages:
		if not g.fixed:
			g._apply(179.0 - g.index, true)
	for i in 30:
		await get_tree().process_frame
	var seated := cart.global_position
	print("[probe] shot seated: page %d of %d leaves; fixed %s" % [model.call("get_page"), pages.size(),
			str(pages.map(func(g: PicoPageHinge) -> bool: return g.fixed))])
	await _shot(cam, out, "book_last_page", seated + cart.global_basis.z * 0.42 + Vector3(0, 0.05, 0.0), seated)


func _shot(cam: Camera3D, out: String, shot_name: String, from: Vector3, at: Vector3) -> void:
	cam.look_at_from_position(from, at, Vector3.UP if absf((at - from).normalized().y) < 0.99 else Vector3.FORWARD)
	for i in 8:
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := out.path_join(shot_name + ".png")
	img.save_png(path)
	print("[probe] shot %s -> %s" % [shot_name, path])


## Every hit along the ray, nearest first, with its depth from the cap's centre (negative: in front).
func _hits(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, at: Vector3) -> void:
	var exclude: Array[RID] = []
	for i in 8:
		var q := PhysicsRayQueryParameters3D.create(from, to, InteractionResolver.QUERY_MASK)
		q.collide_with_areas = true
		q.exclude = exclude
		var h := space.intersect_ray(q)
		if h.is_empty():
			return
		var c := h.collider as Node
		print("[probe]     %+.4f m  %s (layer %d, %s)" % [from.distance_to(h.position) - from.distance_to(at), c.get_path(),
				(c as CollisionObject3D).collision_layer, c.get_class()])
		exclude.append(h.rid)


func _mount(id: String) -> bool:
	var pack := "res://mods/%s.zip" % id
	if not FileAccess.file_exists(pack):
		print("[probe] no %s" % pack)
		return false
	if not ProjectSettings.load_resource_pack(ProjectSettings.globalize_path(pack), false):
		print("[probe] could not mount %s" % pack)
		return false
	ModUids.register(id)
	var json: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://mods/%s/mod.json" % id))
	var manifest := ModManifest.parse(json as Dictionary)
	var api := ModApi.new(manifest, ModHooks.new(get_tree()))
	((load(manifest.entry) as GDScript).new() as RetroMod).register(api)
	print("[probe] %s mounted" % id)
	return true
