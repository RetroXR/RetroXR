## The Famicom 4 Players Adaptor dressed by RetroXR-models' xenu.hj17 (mounted
## in-process from RetroXR/mods/xenu.hj17.zip), its lead in a Famicom's front
## expansion connector (xenu.famicom's console, mounted the same way, unless
## --nofamicom), a pad in each of its four sockets. Prints where the parts landed
## (each socket zone against its anchor, the slide's knob at 2 and at 4, the lead
## in the console's accessory slot, the pads' ports) and saves stills, the back
## and the underside among them. Suites boot with no mods, so this is a probe.
##
##   "$godot" --path RetroXR --resolution 1280x720 --position 20,20 \
##       res://DevTools/models/hj17_mod_probe.tscn -- --out=<dir> [--nofamicom] [--stand-in]
##
## --stand-in mounts nothing (the control: the game's own primitive). Windowed: the
## headless renderer returns a blank image at the right size.
extends Node3D

const HJ17_PACK := "res://mods/xenu.hj17.zip"
const FAMICOM_PACK := "res://mods/xenu.famicom.zip"

static var _kept: Array = []

var _out := ""
var _famicom := true
var _stand_in := false
var _fails := 0
var _sv: SubViewport = null
var _cam: Camera3D = null


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6).replace("\\", "/")
		elif a == "--nofamicom":
			_famicom = false
		elif a == "--stand-in":
			_stand_in = true
	get_tree().create_timer(150.0).timeout.connect(func() -> void:
		print("[hj17probe] TIMEOUT")
		get_tree().quit(1))
	if _out.is_empty():
		print("[hj17probe] need --out=")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	get_tree().current_scene = self
	if not _stand_in:
		if _famicom and not _mount("xenu.famicom", FAMICOM_PACK):
			get_tree().quit(1)
			return
		if not _mount("xenu.hj17", HJ17_PACK):
			get_tree().quit(1)
			return
	await _run()
	print("[hj17probe] %s" % ("PASS" if _fails == 0 else "FAIL (%d)" % _fails))
	get_tree().quit(0 if _fails == 0 else 1)


## Mounts a mod pack in-process and registers it, as ModManager would.
func _mount(mod_id: String, path: String) -> bool:
	if FileAccess.file_exists("res://mods/%s/mod.json" % mod_id):
		print("[hj17probe] %s is already loaded (the player's installed mods): not mounted again" % mod_id)
		return true
	if not FileAccess.file_exists(path):
		print("[hj17probe] no %s: build it with RetroXR-models' mods/build_mod.py %s --zip" % [path, mod_id])
		return false
	if not ProjectSettings.load_resource_pack(ProjectSettings.globalize_path(path), false):
		print("[hj17probe] %s did not mount" % path)
		return false
	ModUids.register(mod_id)
	var json: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://mods/%s/mod.json" % mod_id))
	var manifest := ModManifest.parse(json as Dictionary)
	var script := load(manifest.entry) as GDScript
	var mod := script.new() as RetroMod
	var api := ModApi.new(manifest, ModHooks.new(get_tree()))
	mod.register(api)
	# Kept, as ModManager keeps a mod: a dropped RetroMod and its ModApi dress nothing.
	_kept.append_array([mod, api])
	print("[hj17probe] %s %s mounted" % [mod_id, manifest.version])
	return true


func _check(ok: bool, what: String) -> void:
	print("[hj17probe] %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _spawn(scene: String, at: Vector3, yaw := 0.0) -> Node3D:
	var obj := (load(scene) as PackedScene).instantiate() as Node3D
	add_child(obj)
	obj.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), at)
	return obj


func _run() -> void:
	_stage()
	var fc := preload("res://Scenes/Objects/system.tscn").instantiate() as RetroSystem
	fc.systemid = "famicom"
	add_child(fc)
	fc.global_position = Vector3(0.0, 0.0, -0.12)
	fc.freeze = true
	for i in 10:
		await get_tree().process_frame
	var hori := _spawn("res://Scenes/Objects/controllers/famicom/famicom_four_players_adaptor.tscn",
		Vector3(0.0, 0.01, 0.26)) as FamicomFourPlayersAdaptor
	var pads: Array = []
	for i in 4:
		pads.append(_spawn("res://Scenes/Objects/controllers/retro_controller.tscn", Vector3(-0.36 + 0.24 * i, 0.04, 0.62)))
	# A second one turned over on a stand, for its underside.
	var under := _spawn("res://Scenes/Objects/controllers/famicom/famicom_four_players_adaptor.tscn",
		Vector3(0.6, 0.12, 0.2)) as FamicomFourPlayersAdaptor
	under.freeze = true
	under.global_basis = Basis(Vector3.BACK, PI)
	for i in 6:
		await get_tree().physics_frame
	hori.freeze = true
	fc.restore_controller_plug(RetroSystem.ACCESSORY_SLOT, hori.get_plug())
	for i in 4:
		hori.restore_socket(i, pads[i])
	for i in 200:
		await get_tree().physics_frame

	var dressed := hori.has_node("Shell")
	_check(dressed == not _stand_in, "the adaptor %s the shell" % ("wears" if dressed else "does not wear"))
	if dressed:
		var shell := hori.get_node("Shell") as Node3D
		for i in 4:
			var zone := hori.get_node("Ports/Socket%d" % (i + 1)) as Node3D
			var anchor := shell.find_child("Port%dAnchor" % (i + 1), true, false) as Node3D
			var d := zone.global_position.distance_to(anchor.global_position)
			var out_dot := zone.global_basis.z.normalized().dot(anchor.global_basis.z.normalized())
			_check(d < 0.0005 and out_dot > 0.999, "socket %d zone on Port%dAnchor (%.2f mm off, facing %.3f)" % [i + 1, i + 1, d * 1000.0, out_dot])
		var knob := hori.get_node("ModeSwitch").get("_knob") as Node3D
		var plug := hori.get_plug()
		var pm := plug.get_node_or_null("PlugModel") as MeshInstance3D
		_check(pm != null and pm.mesh != null and pm.mesh.get_aabb().size.z > 0.03, "the lead wears the expansion plug (%s)" % [pm.mesh.get_aabb().size if pm != null and pm.mesh != null else "none"])
		hori.set_mode(FourPlayerAdapter.MODE_2P)
		await get_tree().process_frame
		var x2 := knob.global_position.x
		hori.set_mode(FourPlayerAdapter.MODE_4P)
		await get_tree().process_frame
		var x4 := knob.global_position.x
		_check(absf((x4 - x2) - 0.004) < 0.0005, "the knob slides %.2f mm toward +X from 2 to 4" % ((x4 - x2) * 1000.0))
		hori.set_mode(FourPlayerAdapter.MODE_2P)
		await get_tree().process_frame
	var in_slot := fc.controller_ports().accessory_plug == hori.get_plug()
	_check(in_slot, "the lead is in the Famicom's front connector")
	var ports: Array = pads.map(func(p: Node) -> int: return int(p.call("get_port_index")))
	print("[hj17probe] pads on ports %s (sockets 1 and 2 are players 3 and 4; 3 and 4 reach nothing)" % str(ports))
	_check(ports[0] == 2 and ports[1] == 3, "sockets 1 and 2 are libretro ports 2 and 3")

	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	for i in 20:
		await get_tree().process_frame
	var tag := "stand_in" if _stand_in else ("mod" if _famicom else "mod_nofc")
	var h := hori.global_position
	await _shot(Vector3(0.0, 0.55, 0.85), Vector3(0.0, 0.02, 0.15), "%s_overview.png" % tag)
	await _shot(h + Vector3(0.0, 0.30, 0.18), h + Vector3(0.0, 0.0, 0.0), "%s_top.png" % tag)
	await _shot(h + Vector3(0.14, 0.12, 0.26), h + Vector3(0.0, 0.015, 0.0), "%s_front_right.png" % tag)
	await _shot(h + Vector3(-0.16, 0.10, 0.22), h + Vector3(0.0, 0.015, 0.0), "%s_front_left.png" % tag)
	await _shot(h + Vector3(0.10, 0.16, -0.26), h + Vector3(0.0, 0.015, 0.0), "%s_behind.png" % tag)
	var fcz := fc.controller_ports().accessory_zone.global_position
	await _shot(fcz + Vector3(-0.13, 0.07, 0.17), fcz, "%s_plug_in_famicom.png" % tag)
	await _shot(fcz + Vector3(0.12, 0.10, 0.10), fcz + Vector3(0, 0, 0.02), "%s_plug_side.png" % tag)
	var u := under.global_position
	await _shot(u + Vector3(0.05, -0.02, 0.30), u, "%s_underside.png" % tag)
	await _shot(u + Vector3(0.0, 0.25, 0.20), u, "%s_underside_top.png" % tag)
	hori.set_mode(FourPlayerAdapter.MODE_4P)
	await _shot(h + Vector3(0.03, 0.12, 0.06), h + Vector3(0.0, 0.03, -0.02), "%s_switch_at_4.png" % tag)
	hori.set_mode(FourPlayerAdapter.MODE_2P)
	await _shot(h + Vector3(0.03, 0.12, 0.06), h + Vector3(0.0, 0.03, -0.02), "%s_switch_at_2.png" % tag)


func _stage() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.30, 0.31, 0.34)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.55, 0.58)
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 25, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, -150, 0)
	fill.light_energy = 0.45
	add_child(fill)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 0.06, 1.6)
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = box.size
	mesh.mesh = cube
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.34, 0.26)
	mat.roughness = 0.9
	mesh.material_override = mat
	body.add_child(mesh)
	add_child(body)
	body.global_position = Vector3(0.2, -0.03, 0.3)
	# A stand for the turned-over one.
	var post := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.01
	cyl.bottom_radius = 0.01
	cyl.height = 0.08
	post.mesh = cyl
	post.material_override = mat
	add_child(post)
	post.global_position = Vector3(0.6, 0.04, 0.2)
	_sv = SubViewport.new()
	_sv.size = Vector2i(1600, 1000)
	_sv.msaa_3d = Viewport.MSAA_4X
	_sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_sv)
	_cam = Camera3D.new()
	_cam.fov = 38.0
	_sv.add_child(_cam)


func _shot(eye: Vector3, target: Vector3, file: String) -> void:
	_cam.look_at_from_position(eye, target, Vector3.UP)
	_cam.current = true
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	var img := _sv.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var path := _out.path_join(file)
	img.save_png(path)
	print("[hj17probe] wrote %s" % path)
