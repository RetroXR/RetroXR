## wiiu_stylus_probe — the Wii U GamePad's stylus: in its silo in the top edge, and out of it, held over the screen
## by its tip (Stylus, WiiUGamePad._dock_stylus). Windowed (no core):
##
##   "$godot" --path RetroXR --resolution 960x540 --position 20,20 \
##     res://DevTools/models/wiiu_stylus_probe.tscn -- [--out=<dir>] [--mod]
##
## `--mod` mounts the checkout's xenu.wiiugamepad pack (RetroXR/mods/xenu.wiiugamepad.zip) first, as ModManager does,
## so the GamePad wears the scan and the stylus is the scan's own; without it, the stand-in's. Writes
## wiiu_stylus_<leg>_docked.png, _edge.png and _out.png.
extends Node3D

const PACK := "res://mods/xenu.wiiugamepad.zip"
const GAMEPAD := "res://Scenes/Objects/controllers/wiiu/wiiu_gamepad.tscn"

var _out := ""
var _mod := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a == "--mod":
			_mod = true
	if _out.is_empty():
		_out = OS.get_user_data_dir()
	get_tree().create_timer(60.0).timeout.connect(func() -> void:
		print("[stylus-probe] TIMEOUT")
		get_tree().quit(1))
	var leg := "mod" if _mod else "standin"
	if _mod and not _mount():
		get_tree().quit(1)
		return
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.2, 0.21, 0.24)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.85)
	add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50, 30, 0)
	add_child(light)
	var pad := (load(GAMEPAD) as PackedScene).instantiate() as WiiUGamePad
	pad.freeze = true
	add_child(pad)
	await _frames(30)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	var s := pad.stylus()
	print("[stylus-probe] %s: stylus %s, dressed %s" % [leg, s != null, pad.get_node("Model").has_node("ModShell")])
	if s == null:
		get_tree().quit(1)
		return
	print("[stylus-probe] tip in the pad's frame %s" % str(pad.to_local(s.poke_tool_tip())))
	var cam := Camera3D.new()
	cam.fov = 40.0
	cam.near = 0.005
	add_child(cam)
	cam.make_current()
	await _frames(60)
	# The whole pad from in front and above, the stylus's head in the top edge's right end.
	await _shoot(cam, "%s_docked" % leg, Vector3(0.0, 0.28, 0.24), Vector3(0.0, 0.0, -0.01))
	# The top edge close, from behind and above: the silo's mouth and the head standing in it.
	await _shoot(cam, "%s_edge" % leg, Vector3(0.12, 0.07, -0.16), Vector3(0.083, -0.004, -0.066))
	# Out of the silo, held over the glass, its tip on the screen.
	s.captive_well.drop_object()
	s.freeze = true
	await _frames(2)
	var tip_local := s.tip_local
	var lean := Basis(Vector3.RIGHT, deg_to_rad(-35.0))
	var aim := Basis.looking_at(Vector3.DOWN, Vector3.FORWARD)
	# The stylus's own long axis is whichever its tip lies along; point that axis down at the glass.
	var axis := tip_local.normalized()
	var onto := Basis(Quaternion(axis, Vector3.DOWN)) * Basis.IDENTITY
	s.global_basis = lean * onto
	s.global_position = pad.global_position + Vector3(0.03, WiiUGamePad.SCREEN_Y + 0.001, 0.0) - s.global_basis * tip_local
	print("[stylus-probe] tip on the glass at %s" % str(pad.to_local(s.poke_tool_tip())))
	await _frames(4)
	await _shoot(cam, "%s_out" % leg, Vector3(0.05, 0.22, 0.26), Vector3(0.02, 0.03, 0.0))
	get_tree().quit(0)


func _shoot(cam: Camera3D, shot: String, at: Vector3, look: Vector3) -> void:
	cam.global_position = at
	cam.look_at(look)
	await _frames(4)
	await RenderingServer.frame_post_draw
	var path := _out.path_join("wiiu_stylus_%s.png" % shot)
	get_viewport().get_texture().get_image().save_png(path)
	print("[stylus-probe] wrote %s" % path)


## The xenu.wiiugamepad mod, mounted and registered the way ModManager does.
func _mount() -> bool:
	if not FileAccess.file_exists(PACK):
		print("[stylus-probe] no %s" % PACK)
		return false
	if not ProjectSettings.load_resource_pack(ProjectSettings.globalize_path(PACK), false):
		print("[stylus-probe] could not mount %s" % PACK)
		return false
	ModUids.register("xenu.wiiugamepad")
	var json: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://mods/xenu.wiiugamepad/mod.json"))
	var manifest := ModManifest.parse(json as Dictionary)
	var script := load(manifest.entry) as GDScript
	var api := ModApi.new(manifest, ModHooks.new(get_tree()))
	(script.new() as RetroMod).register(api)
	print("[stylus-probe] xenu.wiiugamepad mounted")
	return true


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
