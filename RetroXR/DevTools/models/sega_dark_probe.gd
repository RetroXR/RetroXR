## Why do the Genesis and the Sega CD read black on a Quest when the spawn menu's
## 3D tile shows them fine? Stands both in the empty bedroom and takes stills.
## Run twice, windowed: once plain (Godot's lighting, the desktop) and once with
## `--shell-unshaded` (the headset's PropLighting path):
##
##     "$godot" --path RetroXR --resolution 320x240 --position 20,20 \
##         res://DevTools/models/sega_dark_probe.tscn -- --empty-room [--shell-unshaded] --out=<dir>
##
## `--pack=<zip>` (repeatable) mounts a mod pack in-process and `--models=<scene>,<scene>`
## stands those scenes in place of the shipped Genesis and Sega CD stand-in: the
## players' consoles are the `xenu.genesis1/2` and `xenu.segacd` models.
extends Node3D

const SCENE := preload("res://Scenes/BedroomScene.tscn")
const GENESIS_GLB := "res://imported-assets/consoles/genesis/genesis_console.glb"

## name, camera position, look-at target, fov.
const SHOTS: Array = [
	["front", Vector3(0.30, 1.05, 0.25), Vector3(0.30, 0.78, -0.55), 40.0],
	["side", Vector3(-0.35, 1.10, 0.05), Vector3(0.30, 0.78, -0.55), 40.0],
]

var _sv: SubViewport
var _cam: Camera3D
var _out := "res://probe_out/sega_dark"


func _ready() -> void:
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[probe] TIMEOUT"); get_tree().quit(1))
	_run()


func _run() -> void:
	var models := PackedStringArray()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.get_slice("=", 1)
		elif arg.begins_with("--pack="):
			print("[probe] mounted %s: %s" % [arg.get_slice("=", 1),
				ProjectSettings.load_resource_pack(arg.get_slice("=", 1))])
		elif arg.begins_with("--models="):
			models = arg.get_slice("=", 1).split(",")
	DirAccess.make_dir_recursive_absolute(_out)
	var room := SCENE.instantiate()
	var rig := room.get_node_or_null("PlayerRig")
	if rig != null:
		room.remove_child(rig)
		rig.free()
	add_child(room)
	_sv = SubViewport.new()
	_sv.size = Vector2i(900, 600)
	_sv.own_world_3d = false
	_sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_sv)
	_cam = Camera3D.new()
	_cam.near = 0.02
	_sv.add_child(_cam)
	_cam.current = true
	for i in 30:
		await get_tree().process_frame
	var waited := 0
	while LoadingOverlay.is_active() and waited < 600:
		await get_tree().process_frame
		waited += 1
	LoadingOverlay.suspend()
	var globe := get_tree().root.find_child("FanGlobeLight", true, false) as OmniLight3D
	if globe != null:
		globe.light_energy = 0.6

	# Added under the ROOM, as a spawned machine is, so PropLighting sees them.
	var genesis := (load(models[0] if models.size() > 0 else GENESIS_GLB) as PackedScene).instantiate() as Node3D
	genesis.name = "ProbeGenesis"
	room.add_child(genesis)
	genesis.global_position = Vector3(0.10, 0.70, -0.55)
	genesis.rotation_degrees.y = 15.0
	var scd: Node3D = SegaCd2Primitive.new()
	if models.size() > 1:
		scd.free()
		scd = (load(models[1]) as PackedScene).instantiate() as Node3D
	scd.name = "ProbeSegaCd"
	room.add_child(scd)
	scd.global_position = Vector3(0.50, 0.70, -0.60)
	scd.rotation_degrees.y = -15.0
	# A mid-grey reference, so a dark console can be told from a dark render.
	var ref := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.06, 0.06, 0.06)
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.5, 0.5, 0.5)
	box.material = grey
	ref.mesh = box
	ref.name = "ProbeGrey"
	room.add_child(ref)
	ref.global_position = Vector3(0.30, 0.73, -0.35)
	await get_tree().create_timer(0.6).timeout
	_report(genesis, "genesis")
	_report(scd, "segacd")
	for shot: Array in SHOTS:
		_cam.fov = shot[3]
		_cam.look_at_from_position(shot[1], shot[2])
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var path: String = "%s/%s.png" % [_out, shot[0]]
		_sv.get_texture().get_image().save_png(path)
		print("[probe] wrote %s" % path)
	get_tree().quit(0)


## Which shader each surface ended up on.
func _report(root: Node, label: String) -> void:
	var counts := {}
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var m: Material = mi.material_override
			if m == null:
				m = mi.get_surface_override_material(s)
			if m == null:
				m = mi.mesh.surface_get_material(s)
			var kind := "none"
			if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
				kind = "shader:" + (m as ShaderMaterial).shader.resource_path.get_file()
			elif m != null:
				kind = m.get_class()
			counts[kind] = int(counts.get(kind, 0)) + 1
	print("[probe] %s surfaces: %s" % [label, counts])
