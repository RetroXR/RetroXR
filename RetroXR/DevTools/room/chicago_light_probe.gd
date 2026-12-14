## The Chicago High-Rise lit on a desktop against baked, photographed and timed. Windowed, never --headless:
##   godot --path RetroXR --resolution 1280x720 --position 20,20 res://DevTools/room/chicago_light_probe.tscn \
##     -- --out=<dir> [--dynamic=on|off] [--props] [--time] [--cams=spawn,sofa,...]
## Builds the real set (not the room scene: its PlayerRig wants a headset), forces its lighting (`--dynamic`, the
## control `off` is the Quest's baked path), and shoots every light state through the data's review cameras and,
## with `--props`, a coffee table and a Genesis in the room and a NES on the balcony's table, from `table` and
## `bistro`. `--time` renders each state from the spawn for 240 frames with vsync off and prints the mean frame time
## and GPU time. Prints PASS when every shot was written.
extends Node3D

const SET_SCENE := "res://Scenes/Objects/room/chicago_set.tscn"
const TABLE := "res://imported-assets/furniture/living-room/coffee_table_midcentury_mobile.glb"
const GENESIS := "res://imported-assets/consoles/genesis/genesis_console.glb"
const NES := "res://imported-assets/consoles/nes/nes_console.glb"
## the probe's own cameras: eye, look at, fov
const EXTRA_CAMS := {
	"table": [Vector3(0.75, 1.25, -0.55), Vector3(-0.45, 0.35, 0.45), 60.0],
	"bistro": [Vector3(-3.25, 1.3, 3.25), Vector3(-2.4, 0.75, 4.05), 62.0],
}

var _out := ""
var _dynamic := "on"
var _props := false
var _time := false
var _cams: PackedStringArray = []


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--dynamic="):
			_dynamic = a.trim_prefix("--dynamic=")
		elif a == "--props":
			_props = true
		elif a == "--time":
			_time = true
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
	add_child(set_node)
	if _props:
		_place_props()
	var cam := Camera3D.new()
	cam.near = 0.03
	add_child(cam)
	cam.current = true
	for i in 10:
		await get_tree().process_frame
	var data: Dictionary = set_node.get("data")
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
	for st: String in data["states"]:
		set_node.call("set_state_name", st)
		for n: String in names:
			if not cams.has(n):
				print("[probe] no camera %s" % n)
				continue
			var s: Array = cams[n]
			cam.fov = float(s[2])
			cam.look_at_from_position(s[0], s[1], Vector3.UP)
			for i in 12:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			var path := _out.path_join("%s_%s_%s.png" % [n, st, "dynamic" if _dynamic == "on" else "baked"])
			if img.save_png(path) == OK:
				written += 1
			print("[probe] %s %s (%s) -> %s, mean %s" % [n, st, _dynamic, path, _mean(img)])
	if _time:
		await _measure(set_node, cam, cams["spawn"])
	print("[probe] %s: %d shots" % ["PASS" if written > 0 else "FAIL", written])
	get_tree().quit(0 if written > 0 else 1)


func _measure(set_node: Node3D, cam: Camera3D, s: Array) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	cam.fov = float(s[2])
	cam.look_at_from_position(s[0], s[1], Vector3.UP)
	var data: Dictionary = set_node.get("data")
	for st: String in data["states"]:
		set_node.call("set_state_name", st)
		for i in 60:
			await get_tree().process_frame
		var t0 := Time.get_ticks_usec()
		var gpu := 0.0
		var n := 240
		for i in n:
			await get_tree().process_frame
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		var ms := float(Time.get_ticks_usec() - t0) / 1000.0 / n
		print("[probe] time %s %s: %.3f ms a frame, %.3f ms GPU" % [st, _dynamic, ms, gpu / n])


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
