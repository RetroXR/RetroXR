## The Chicago High-Rise lit on a desktop against baked, photographed and timed. Windowed, never --headless:
##   godot --path RetroXR --resolution 1280x720 --position 20,20 res://DevTools/room/chicago_light_probe.tscn \
##     -- --out=<dir> [--dynamic=on|off] [--pt=on [--set-raster]] [--props] [--time] [--cams=spawn,sofa,...]
## `--states=room,off` keeps to those light states, `--bed=off` puts the bedroom's lamps out, `--door=<deg>` stands the
## bedroom's door open (shut, the room the camera is not in is not drawn: `--time` measures both). `--kitchen` stands
## the kitchenette open with things on its shelves (cameras `kit`, `kit_low`, `kit_fridge`).
## `--sweep=<frames>` films the bedroom's door from shut to open (sweep_000.png on, the first camera and state).
## `--volume` lights the doors and props as a headset does (RuntimePropVolume, with `--dynamic=off`).
## Builds the real set (not the room scene: its PlayerRig wants a headset), forces its lighting (`--dynamic`, the
## control `off` is the Quest's baked path), and shoots every light state through the data's review cameras and,
## with `--props`, a coffee table and a Genesis in the room and a NES on the balcony's table, from `table` and
## `bistro`. `--time` renders each state from the spawn for 240 frames with vsync off and prints the mean frame time
## and GPU time. `--pt=on` runs the game's path tracer (NVIDIA's engine fork with its Streamline DLLs, an RTX card):
## the set is path traced and the root viewport denoises through DLSS Ray Reconstruction, as the GRAPHICS tab's switch
## does, without saving the player's prefs; shots are named `traced`, each taken once the tracer says its frames are
## final (_wait_ready). `--set-raster` keeps the set on its raster shaders under the tracer, a control for the traced
## shell. Prints PASS when every shot was written.
extends Node3D

const SET_SCENE := "res://Scenes/Objects/room/chicago_set.tscn"
const TABLE := "res://imported-assets/furniture/living-room/coffee_table_midcentury_mobile.glb"
const GENESIS := "res://imported-assets/consoles/genesis/genesis_console.glb"
const NES := "res://imported-assets/consoles/nes/nes_console.glb"
## the probe's own cameras: eye, look at, fov
const EXTRA_CAMS := {
	"table": [Vector3(0.75, 1.25, -0.55), Vector3(-0.45, 0.35, 0.45), 60.0],
	"doorway": [Vector3(1.2, 1.55, 0.9), Vector3(5.6, 1.1, -0.9), 70.0],
	"from_bed": [Vector3(6.6, 1.55, 0.6), Vector3(2.4, 1.1, -0.9), 70.0],
	"bed_door": [Vector3(6.9, 1.55, 1.2), Vector3(3.8, 1.1, -0.7), 70.0],
	"sill": [Vector3(3.05, 1.6, -0.75), Vector3(3.7, 0.0, -0.75), 40.0],
	"sill_low": [Vector3(0.6, 0.25, -0.75), Vector3(3.7, 0.0, -0.75), 20.0],
	"sill_bed": [Vector3(4.35, 1.6, -0.75), Vector3(3.7, 0.0, -0.75), 40.0],
	"kit": [Vector3(0.1, 1.6, 0.3), Vector3(-0.1, 1.05, -2.9), 62.0],
	"kit_low": [Vector3(-0.2, 1.35, -1.05), Vector3(-0.35, 0.55, -2.8), 72.0],
	"kit_fridge": [Vector3(0.55, 1.45, -1.0), Vector3(0.98, 0.95, -2.8), 62.0],
	"bistro": [Vector3(-3.25, 1.3, 3.25), Vector3(-2.4, 0.75, 4.05), 62.0],
}

var _out := ""
var _dynamic := "on"
var _props := false
var _kitchen := false
var _time := false
var _cams: PackedStringArray = []
var _pt := false
var _states: PackedStringArray = []
var _bed := true
var _door := 0.0
## With --pt=on: the tracer runs but the set keeps its raster shaders (a control for the traced shell's).
var _set_raster := false
var _volume := false
var _sweep := 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--dynamic="):
			_dynamic = a.trim_prefix("--dynamic=")
		elif a == "--pt=on":
			_pt = true
		elif a == "--set-raster":
			_set_raster = true
		elif a == "--props":
			_props = true
		elif a == "--kitchen":
			_kitchen = true
		elif a.begins_with("--sweep="):
			_sweep = int(a.trim_prefix("--sweep="))
		elif a == "--volume":
			_volume = true
		elif a == "--time":
			_time = true
		elif a.begins_with("--states="):
			_states = a.trim_prefix("--states=").split(",")
		elif a == "--bed=off":
			_bed = false
		elif a.begins_with("--door="):
			_door = float(a.trim_prefix("--door="))
		elif a.begins_with("--cams="):
			_cams = a.trim_prefix("--cams=").split(",")
	if _out.is_empty():
		_out = ProjectSettings.globalize_path("user://chicago_light_probe")
	DirAccess.make_dir_recursive_absolute(_out)
	get_tree().create_timer(240.0).timeout.connect(func() -> void:
		print("[probe] timed out"); get_tree().quit(1))
	_run.call_deferred()


func _run() -> void:
	if get_node_or_null("/root/LoadingOverlay") != null:
		get_node("/root/LoadingOverlay").call("suspend")
	var set_node := (load(SET_SCENE) as PackedScene).instantiate() as Node3D
	set_node.name = "Set"
	set_node.set("force_dynamic", _dynamic)
	if _set_raster:
		set_node.set("force_path_traced", "off")
	if _pt and not _start_path_tracer():
		get_tree().quit(1)
		return
	add_child(set_node)
	if _pt:
		get_node("/root/QualityManager").call("apply_path_tracing")
		print("[probe] path traced: set %s, env %s" % [set_node.get("path_traced"),
			(set_node.get("_env") as Environment).get(&"pathtracing_enabled")])
	if _props:
		_place_props()
	var cam := Camera3D.new()
	cam.near = 0.03
	add_child(cam)
	cam.current = true
	for i in 10:
		await get_tree().process_frame
	var data: Dictionary = set_node.get("data")
	if _states.is_empty():
		_states = PackedStringArray(data["states"].keys())
	set_node.call("set_bedroom", _bed)
	if _door > 0.0:
		set_node.get_node("BedroomDoor").call("open_to", _door, false)
	if _volume:
		var vol := RuntimePropVolume.new()
		vol.name = "RuntimePropVolume"
		vol.room = self
		add_child(vol)
		await get_tree().create_timer(8.0).timeout      # its states built, the ones ahead too
	if _kitchen:
		_open_kitchen(set_node, data)
		for i in 20:
			await get_tree().physics_frame
	for n: Node in set_node.get_children():
		if n is Light3D:
			var l := n as Light3D
			print("[probe] light %s: shadow %s, negative %s, energy %.2f" % [l.name, l.shadow_enabled, l.light_negative, l.light_energy])
	var cams := {}
	for k: String in data["review_cams"]:
		var c: Dictionary = data["review_cams"][k]
		cams[k] = [_v3(c["eye"]), _v3(c["look"]), float(c["fov"])]
	for k: String in EXTRA_CAMS:
		cams[k] = EXTRA_CAMS[k]
	var names: Array = Array(_cams) if not _cams.is_empty() else (["table", "bistro"] if _props else ["spawn", "sofa", "door"])
	var written := 0
	for st: String in _states:
		set_node.call("set_state_name", st)
		for n: String in names:
			if not cams.has(n):
				print("[probe] no camera %s" % n)
				continue
			var s: Array = cams[n]
			cam.fov = float(s[2])
			cam.look_at_from_position(s[0], s[1], Vector3.UP)
			# Ray Reconstruction is temporal: give a traced view time to settle after the camera jumps
			for i in (60 if _pt else 12):
				await get_tree().process_frame
			if _pt:
				await _wait_ready("%s %s" % [n, st])
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			var path := _out.path_join("%s_%s_%s.png" % [n, st, _mode()])
			if img.save_png(path) == OK:
				written += 1
			print("[probe] %s %s (%s) -> %s, mean %s" % [n, st, _mode(), path, _mean(img)])
	if _sweep > 0:
		await _film_door(set_node, cam, cams[names[0]])
	if _time:
		await _measure(set_node, cam, cams["spawn"])
	print("[probe] %s: %d shots" % ["PASS" if written > 0 else "FAIL", written])
	get_tree().quit(0 if written > 0 else 1)


## Every front as far as it opens, and something standing on a wall shelf, a fridge shelf and in a drawer.
func _open_kitchen(set_node: Node3D, data: Dictionary) -> void:
	var rows: Dictionary = data["kitchen"]
	for part: String in rows:
		var node := set_node.get_node("Kitchen" + part)
		if rows[part]["kind"] == "drawer":
			node.call("slide_to", 1.0, false)
		else:
			node.call("open_to", float(rows[part]["open_deg"]), false)
	var wall := _v3(rows["WallDoor2"]["center"])
	var cold := _v3(rows["FridgeDoor"]["center"])
	var inner := _v3(rows["DrawerRight"]["inner_center"])
	for t: Array in [[GENESIS, Vector3(wall.x - 0.18, 1.761, wall.z - 0.16)], [NES, Vector3(cold.x, 0.841, cold.z - 0.34)]]:
		var m := (load(t[0]) as PackedScene).instantiate() as Node3D
		add_child(m)
		m.position = t[1]
	for i in 3:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.06, 0.05, 0.06)
		mi.mesh = box
		add_child(mi)
		mi.position = inner + Vector3(-0.09 + i * 0.09, -0.017, 0.36 - 0.05 * i)


func _measure(set_node: Node3D, cam: Camera3D, s: Array) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	cam.fov = float(s[2])
	cam.look_at_from_position(s[0], s[1], Vector3.UP)
	# with the bedroom's door open each state twice: with the light that comes through it, and without
	for leg: Array in _legs():
		var st: String = leg[0]
		set_node.call("set_state_name", st)
		if not leg[1]:
			for m: ShaderMaterial in set_node.get("_mats").values():
				if m.get_shader_parameter("spill_tex") != null:
					m.set_shader_parameter("spill", 0.0)
		for i in 60:
			await get_tree().process_frame
		var t0 := Time.get_ticks_usec()
		var gpu := 0.0
		var n := 240
		for i in n:
			await get_tree().process_frame
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		var ms := float(Time.get_ticks_usec() - t0) / 1000.0 / n
		print("[probe] time %s %s, door %s: %.3f ms a frame, %.3f ms GPU, %d draws" % [st, _mode(),
			"shut" if _door <= 0.0 else "open" if leg[1] else "open, no light through it",
			ms, gpu / n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])


func _film_door(set_node: Node3D, cam: Camera3D, s: Array) -> void:
	set_node.call("set_state_name", _states[0])
	cam.fov = float(s[2])
	cam.look_at_from_position(s[0], s[1], Vector3.UP)
	var door := set_node.get_node("BedroomDoor")
	for i in _sweep:
		door.call("open_to", 105.0 * smoothstep(0.0, 1.0, float(i) / maxf(_sweep - 1, 1.0)), false)
		for k in 2:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_out.path_join("sweep_%03d.png" % i))
	print("[probe] filmed %d frames" % _sweep)


func _legs() -> Array:
	var out: Array = []
	for st: String in _states:
		for lit: bool in ([true, false, true, false] if _door > 0.0 else [true]):
			out.append([st, lit])
	return out


## The tracer leaves a surface out until its hit shader has compiled in the background, so on a cold shader cache the
## first traced frames have no shell at all (2026-12-18: the walls missing for a whole run). The fork says when frames
## are final; asked by name, as an engine without it returns at once.
func _wait_ready(what: String) -> void:
	if not RenderingServer.has_method(&"get_rendering_not_ready_reasons"):
		return
	var t0 := Time.get_ticks_msec()
	var reasons := int(RenderingServer.call(&"get_rendering_not_ready_reasons"))
	var first := reasons
	while reasons != 0 and Time.get_ticks_msec() - t0 < 60000:
		await RenderingServer.frame_post_draw
		reasons = int(RenderingServer.call(&"get_rendering_not_ready_reasons"))
	if first != 0 or reasons != 0:
		print("[probe] %s: waited %d ms for the tracer (not ready 0x%x, now 0x%x)" % [what, Time.get_ticks_msec() - t0, first, reasons])
	# Ray Reconstruction settles over a few frames once the last surface is in
	if first != 0:
		for i in 30:
			await get_tree().process_frame


func _mode() -> String:
	return "traced" if _pt else "dynamic" if _dynamic == "on" else "baked"


## The GRAPHICS tab's Path Tracing switch, without its save: QualityManager's own state, so the environment, DLSS and
## MSAA come out as the game sets them. False (and why) where the engine or the card cannot.
func _start_path_tracer() -> bool:
	var qm := get_node_or_null("/root/QualityManager")
	if qm == null or not qm.has_method("supports_path_tracing"):
		print("[probe] FAIL: no QualityManager with a path tracer")
		return false
	if not bool(qm.call("supports_path_tracing")):
		print("[probe] FAIL: no path tracing here (NVIDIA's engine fork, its Streamline DLLs beside it, an RTX card)")
		return false
	qm.set("path_tracing", true)
	qm.call("apply_path_tracing")
	qm.call("apply_render_scale")
	get_tree().root.msaa_3d = qm.call("effective_msaa")
	print("[probe] path tracer on: bounces %s, samples %s, DLSS %s, scale %.2f" % [qm.get("pt_bounces"),
		qm.get("pt_samples"), qm.call("effective_dlss"), get_tree().root.scaling_3d_scale])
	return true


## A coffee table between the cans with a Genesis on it, a NES on the balcony's table: things the player brings,
## lit and shadowed by Godot (their own materials).
func _place_props() -> void:
	var table := (load(TABLE) as PackedScene).instantiate() as Node3D
	add_child(table)
	table.position = Vector3(-0.4, 0.0, 0.4)
	var top := _bounds(table).end.y
	var gen := (load(GENESIS) as PackedScene).instantiate() as Node3D
	add_child(gen)
	gen.rotation_degrees.y = 20.0
	gen.position = Vector3(-0.4, 0.0, 0.4)
	gen.position.y = top - _bounds(gen).position.y
	var nes := (load(NES) as PackedScene).instantiate() as Node3D
	add_child(nes)
	nes.rotation_degrees.y = -15.0
	nes.position = Vector3(-2.55, 0.0, 3.95)
	nes.position.y = 0.833 - _bounds(nes).position.y
	print("[probe] props: table top %.3f m, Genesis %s, NES %s" % [top, gen.position, nes.position])


func _bounds(root: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var b := mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


func _mean(img: Image) -> String:
	var small := img.duplicate() as Image
	small.resize(64, 36, Image.INTERPOLATE_BILINEAR)
	var sum := Vector3.ZERO
	for y in 36:
		for x in 64:
			var c := small.get_pixel(x, y)
			sum += Vector3(c.r, c.g, c.b)
	sum /= 64.0 * 36.0 / 255.0
	return "%.1f %.1f %.1f" % [sum.x, sum.y, sum.z]


static func _v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

