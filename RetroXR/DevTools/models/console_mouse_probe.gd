## Every kind of ConsoleMouse from in front and above, from the cord's end and from below, with its plug.
## Windowed:
##
##   "$godot" --path RetroXR --resolution 1600x900 res://DevTools/models/console_mouse_probe.tscn \
##       -- --no-mods --out=<folder>
##
## Without --no-mods it draws an installed mod's models the same way. Writes mice_<view>.png.
extends Node3D

const MOUSE := preload("res://Scenes/Objects/peripherals/console_mouse.tscn")
const PITCH := 0.11

var _cam: Camera3D = null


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
	env.environment.ambient_light_energy = 0.55
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	add_child(sun)
	_cam = Camera3D.new()
	_cam.near = 0.01
	_cam.fov = 35
	add_child(_cam)
	_cam.make_current()
	var kinds := ConsoleMouse.kinds()
	for i in kinds.size():
		var m := MOUSE.instantiate() as ConsoleMouse
		m.kind = kinds[i]
		m.freeze = true
		m.position = Vector3((i % 5 - 2) * PITCH, 0.0, (i / 5) * 0.2)
		add_child(m)
	await get_tree().create_timer(1.5).timeout
	for i in kinds.size():
		var m := get_child(3 + i) as ConsoleMouse
		var plug: ControllerPlug = m._cable_plug
		if plug != null:
			plug.freeze = true
			plug.global_position = m.global_position + Vector3(0.035, 0.0, -0.085)
			plug.rotation_degrees = Vector3(0, 90, 0)
	await get_tree().create_timer(0.5).timeout
	for v: Array in [["top", Vector3(0, 0.75, 0.45)], ["cord", Vector3(0.25, 0.4, -0.65)], ["palm", Vector3(-0.3, 0.22, 0.85)],
			["below", Vector3(0.1, -0.6, 0.5)]]:
		_cam.look_at_from_position(v[1], Vector3(0, 0, 0.08))
		for f in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/mice_%s.png" % [out, v[0]])
	print("[mice] DONE")
	get_tree().quit()
