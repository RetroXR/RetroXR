## Every kind of ConsoleKeyboard from above, from the cord's side and low from the side, with its plug. Windowed:
##
##   "$godot" --path RetroXR --resolution 1600x900 res://DevTools/models/console_keyboard_probe.tscn \
##       -- --no-mods --out=<folder>
##
## Without --no-mods it draws an installed mod's models the same way. Writes keyboards_<view>.png.
extends Node3D

const BOARD := preload("res://Scenes/Objects/peripherals/console_keyboard.tscn")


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
	add_child(sun)
	var cam := Camera3D.new()
	cam.near = 0.01
	cam.fov = 35
	add_child(cam)
	cam.make_current()
	LoadingOverlay.suspend()
	var boards: Array[ConsoleKeyboard] = []
	for kind: String in ConsoleKeyboard.kinds():
		var b := BOARD.instantiate() as ConsoleKeyboard
		b.kind = kind
		b.freeze = true
		b.position = Vector3((boards.size() % 3 - 1) * 0.54, 0.0, (boards.size() / 3 - 1) * 0.28)
		var t := Time.get_ticks_usec()
		add_child(b)
		print("[keyboards] %s ready in %.1f ms" % [kind, (Time.get_ticks_usec() - t) / 1000.0])
		boards.append(b)
	await get_tree().create_timer(1.5).timeout
	for b in boards:
		var plug: ControllerPlug = b._cable_plug
		if plug != null:
			plug.freeze = true
			plug.global_position = b.global_position + Vector3(0.0, 0.0, -0.125)
			plug.rotation_degrees = Vector3(0, 90, 0)
	# A key down on the first, to see it.
	boards[0]._set_cap_pressed(boards[0]._keys[boards[0]._key_index_by_code[32]], true)
	await get_tree().create_timer(0.5).timeout
	for v: Array in [["top", Vector3(0, 1.5, 0.5), Vector3.ZERO], ["close", Vector3(-0.54, 0.35, 0.05), Vector3(-0.54, 0, -0.28)],
			["cord", Vector3(0.4, 0.5, -1.1), Vector3(0.1, 0, -0.1)], ["side", Vector3(-1.1, 0.1, -0.2), Vector3(-0.54, 0.02, -0.28)],
			["black", Vector3(-0.1, 0.4, 0.35), Vector3(0.0, 0, 0.02)]]:
		cam.look_at_from_position(v[1], v[2])
		for f in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/keyboards_%s.png" % [out, v[0]])
	print("[keyboards] DONE")
	get_tree().quit()
