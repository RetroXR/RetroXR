## Every kind of ConsoleTap with its plugs, from the front and from the cord's side. Windowed:
##
##   "$godot" --path RetroXR --resolution 1600x900 res://DevTools/models/console_tap_probe.tscn \
##       -- --no-mods --out=<folder>
##
## Without --no-mods it draws an installed mod's models the same way. Writes taps_<view>.png.
extends Node3D

const TAP := preload("res://Scenes/Objects/controllers/console_tap.tscn")


func _ready() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.42, 0.45, 0.5)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.5
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	LoadingOverlay.suspend()
	var cam := Camera3D.new()
	cam.near = 0.01
	cam.fov = 35
	add_child(cam)
	cam.make_current()
	var taps: Array[ConsoleTap] = []
	for kind: String in ConsoleTap.kinds():
		var tap := TAP.instantiate() as ConsoleTap
		tap.kind = kind
		tap.freeze = true
		tap.position = Vector3((taps.size() % 4 - 1.5) * 0.24, 0.0, (taps.size() / 4) * 0.26 - 0.1)
		add_child(tap)
		taps.append(tap)
	await get_tree().create_timer(1.2).timeout
	for tap in taps:
		var side := 0.0
		for plug: ControllerPlug in [tap.get_plug(), tap.second_plug()]:
			if plug != null:
				plug.freeze = true
				plug.global_position = tap.global_position + Vector3(0.05 - side, 0.02, -0.12)
				side += 0.07
	await get_tree().create_timer(0.5).timeout
	for v: Array in [["front", Vector3(0, 0.75, 0.95), Vector3(0, 0, 0.02)], ["back", Vector3(0.2, 0.6, -0.95), Vector3.ZERO], ["last", Vector3(0.1, 0.3, 0.6), Vector3(0.0, 0, 0.16)]]:
		cam.look_at_from_position(v[1], v[2])
		for f in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/taps_%s.png" % [out, v[0]])
	print("[taps] DONE %d" % taps.size())
	get_tree().quit()
