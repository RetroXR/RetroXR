## Windowed: one rocker switch thrown OFF -> ON -> OFF, close up, as numbered frames for
## a video (Tools: imageio, libx264). One subject per process:
##
##   "$godot" --path RetroXR --resolution 960x540 --position 20,20 \
##       res://DevTools/room/rocker_video_probe.tscn -- --out=<folder> <subject>
##
##   --system=<systemid> [--model=<model id>] [--main]   a machine's POWER rocker, or with
##                                                     --main its MAIN POWER (PS2, PS3)
##   --strip=<region>                                  a power strip's switch, plugged in
##   --sub                                             the subwoofer's rocker
##   --pack=<res:// .pck or .zip> --mods=<id,id>       mount a mod pack first and register
##                                                     those of its mods (as ModManager)
##
## A machine's POWER is moved without its signal (no core is started); MAIN POWER and a
## strip's switch are thrown for real at each end, so the caption's "power" line and the
## strip's lamp follow them. Prints [rockv] lines; frames are rockv_NNN.png.
extends Node3D

const SYSTEM_SCENE := "res://Scenes/Objects/system.tscn"
const STRIP_SCENE := "res://Scenes/Objects/appliances/power_strip.tscn"
const OUTLET_SCENE := "res://Scenes/Objects/room/wall_outlet.tscn"
const SUB_SCENE := "res://Scenes/Objects/appliances/subwoofer.tscn"

var _out := ""
var _cam: Camera3D
var _caption: Label
var _frame := 0
var _title := ""
var _input: PowerInput = null
var _strip: PowerStrip = null


func _ready() -> void:
	get_tree().create_timer(240.0).timeout.connect(func() -> void:
		print("[rockv] TIMEOUT")
		get_tree().quit(1))
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "true"
	_out = str(args.get("out", ""))
	await _frames(5)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	_stage()
	if args.has("pack") and not _mount(str(args["pack"]), str(args.get("mods", "")).split(",", false)):
		get_tree().quit(1)
		return
	var sw: RockerSwitch = null
	var emit := false
	if args.has("strip"):
		sw = await _strip_subject(str(args["strip"]))
		emit = true
	elif args.has("sub"):
		sw = await _sub_subject()
		emit = true
	elif args.has("system"):
		var main := args.has("main")
		sw = await _system_subject(str(args["system"]), str(args.get("model", "")), main)
		emit = main
	if sw == null:
		print("[rockv] FAIL no rocker for %s" % str(args))
		get_tree().quit(1)
		return
	await _film(sw, emit)
	print("[rockv] DONE %d frames" % _frame)
	get_tree().quit(0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _stage() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.16, 0.17, 0.19)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.55, 0.58)
	e.ambient_light_energy = 0.7
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_energy = 0.75
	add_child(sun)
	var floor_body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8, 0.1, 8)
	cs.shape = box
	cs.position.y = -0.05
	floor_body.add_child(cs)
	var fm := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(8, 8)
	fm.mesh = plane
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.32, 0.30, 0.28)
	fm.material_override = fmat
	floor_body.add_child(fm)
	add_child(floor_body)
	_cam = Camera3D.new()
	_cam.current = true
	add_child(_cam)
	var layer := CanvasLayer.new()
	add_child(layer)
	_caption = Label.new()
	_caption.position = Vector2(16, 12)
	_caption.add_theme_font_size_override("font_size", 26)
	_caption.add_theme_color_override("font_outline_color", Color.BLACK)
	_caption.add_theme_constant_override("outline_size", 6)
	layer.add_child(_caption)


## A mod pack, mounted, and the named mods in it registered, as ModManager does.
func _mount(pack: String, ids: PackedStringArray) -> bool:
	if not ProjectSettings.load_resource_pack(ProjectSettings.globalize_path(pack), false):
		print("[rockv] FAIL could not mount %s" % pack)
		return false
	for id: String in ids:
		ModUids.register(id)
		var json: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://mods/%s/mod.json" % id))
		if not json is Dictionary:
			print("[rockv] FAIL no mod.json for %s in %s" % [id, pack])
			return false
		var manifest := ModManifest.parse(json as Dictionary)
		var script := load(manifest.entry) as GDScript
		(script.new() as RetroMod).register(ModApi.new(manifest, ModHooks.new(get_tree())))
		print("[rockv] %s registered from %s" % [id, pack.get_file()])
	return true


func _system_subject(systemid: String, model_id: String, main: bool) -> RockerSwitch:
	var sys := (load(SYSTEM_SCENE) as PackedScene).instantiate() as RetroSystem
	sys.systemid = systemid
	sys.model_id = model_id
	sys.freeze = true
	sys.position = Vector3(0, 0, 0)
	add_child(sys)
	sys.add_to_group("spawned")
	await _frames(40)
	var model := sys.get_model()
	_input = PowerInput.of(sys)
	_title = "%s %s" % [model_id if not model_id.is_empty() else systemid, "MAIN POWER" if main else "POWER"]
	print("[rockv] %s: model %s" % [_title, model.get_script().resource_path if model != null else "none"])
	if model == null:
		return null
	return model.main_power_rocker() if main else model.power_rocker()


func _strip_subject(region: String) -> RockerSwitch:
	AppPrefs.power_simulation = true
	AppPrefs.mains_region = region
	var plate := (load(OUTLET_SCENE) as PackedScene).instantiate() as WallOutlet
	plate.position = Vector3(0.35, 0.3, -0.25)
	add_child(plate)
	_strip = (load(STRIP_SCENE) as PackedScene).instantiate() as PowerStrip
	add_child(_strip)
	await _frames(10)
	var port := plate.get_node_or_null("BottomPort") as PowerPort
	if port != null and _strip.wall_plug.is_in_group(port.snap_require):
		port.pick_up_object(_strip.wall_plug)
	await _frames(20)
	_title = "Power strip (%s)" % MainsRegions.of(region).get("label", region)
	return _strip.rocker()


func _sub_subject() -> RockerSwitch:
	var sub := (load(SUB_SCENE) as PackedScene).instantiate() as Node3D
	add_child(sub)
	await _frames(30)
	_title = "Subwoofer"
	return sub.call("power_switch") as RockerSwitch


## Frame the cap from off its face, a little along its axle so the tilt shows, then throw it.
func _film(sw: RockerSwitch, emit: bool) -> void:
	var cap: MeshInstance3D = null
	for c: Node in sw.target.get_children():
		if c is MeshInstance3D:
			cap = c
	var frame := (sw.target.get_parent() as Node3D).global_basis.orthonormalized()
	var box := cap.global_transform * cap.get_aabb()
	var c := box.get_center()
	var size := maxf(box.size.x, maxf(box.size.y, box.size.z))
	var dist := size * 5.0 + 0.05
	var out := -frame.z
	# Off the face and to its side in the room's horizontal, a little above: along the
	# axle only for a face looking straight up (a strip's), else an upright axle put the
	# camera over the case or under the floor.
	var side := out.cross(Vector3.UP)
	side = frame.x if side.length() < 0.3 else side.normalized()
	var eye := c + (out * 0.7 + side * 0.6 + Vector3.UP * 0.25).normalized() * dist
	_cam.fov = 32.0
	_cam.global_position = eye
	var up := Vector3.UP if absf((c - eye).normalized().y) < 0.95 else frame.y
	_cam.look_at(c, up)
	# A lamp beside the camera: a black rocker on a black panel reads as nothing otherwise.
	var lamp := OmniLight3D.new()
	lamp.light_energy = 0.35
	lamp.omni_range = dist * 2.0
	add_child(lamp)
	lamp.global_position = eye + _cam.global_basis.y * dist * 0.3
	print("[rockv] %s: cap %.1f mm, camera %.2f m off" % [_title, size * 1000.0, dist])
	_current = sw
	sw.set_on(false, emit)
	await _frames(20)
	await _hold(18)
	await _sweep(sw, 0.0, 1.0, emit)
	await _hold(36)
	await _sweep(sw, 1.0, 0.0, emit)
	await _hold(24)


func _hold(n: int) -> void:
	for i in n:
		await _shot()


## Through the throw a frame at a time; at the end it is thrown (with its signal when `emit`).
func _sweep(sw: RockerSwitch, from: float, to: float, emit: bool) -> void:
	var steps := 10
	for i in range(1, steps + 1):
		var v := lerpf(from, to, float(i) / steps)
		if i == steps:
			sw.set_on(to > 0.5, emit)
		else:
			sw.set_value_no_signal(v)
		await _shot()


func _shot() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var state := "ON" if _sw_on() else "OFF"
	var power := ""
	if _strip != null:
		power = "   sockets: %s" % ("live" if MainsPower.socket_live(_strip.sockets()[0]) else "dead")
	elif _input != null:
		power = "   power: %s" % ("yes" if _input.is_live() else "NO")
	_caption.text = "%s   %s%s" % [_title, state, power]
	await RenderingServer.frame_post_draw
	if _out.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(_out)
	get_viewport().get_texture().get_image().save_png(_out.path_join("rockv_%03d.png" % _frame))
	_frame += 1


var _current: RockerSwitch = null


func _sw_on() -> bool:
	return _current != null and _current.get_value() > 0.5
