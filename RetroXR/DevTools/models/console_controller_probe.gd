## Every kind of ConsoleController at rest and worked, with its plug. Windowed:
##
##   "$godot" --path RetroXR --resolution 1600x900 res://DevTools/models/console_controller_probe.tscn \
##       -- --no-mods --out=<folder> [--kinds=<kind>,<kind>]
##
## Without --no-mods it draws an installed mod's models the same way. Writes controllers_<n>_<view>.png, six kinds to a
## picture: `rest` and `back`, and `worked` with every button in and every stick, wheel and knob over to the right.
extends Node3D

const ALL := 0x0FFFFF0F
const PAGE := 6

var _cam := Camera3D.new()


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
	_cam.near = 0.01
	_cam.fov = 35
	add_child(_cam)
	_cam.make_current()
	var kinds := ConsoleController.kinds()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--kinds="):
			kinds.assign(a.trim_prefix("--kinds=").split(","))
	for page in ceili(kinds.size() / float(PAGE)):
		var pads: Array[ConsoleController] = []
		for kind: String in kinds.slice(page * PAGE, (page + 1) * PAGE):
			var pad := ConsoleController.make(kind)
			pad.freeze = true
			pad.position = Vector3((pads.size() % 3 - 1) * 0.42, 0.0, (pads.size() / 3) * 0.4 - 0.2)
			var t := Time.get_ticks_usec()
			add_child(pad)
			print("[controllers] %s ready in %.1f ms" % [kind, (Time.get_ticks_usec() - t) / 1000.0])
			pads.append(pad)
		await get_tree().create_timer(1.2).timeout
		for pad in pads:
			var plug: ControllerPlug = pad._cable_plug
			plug.freeze = true
			plug.global_position = pad.global_position + Vector3(0.17, 0.0, -0.17)
		await get_tree().create_timer(0.4).timeout
		await _shot("%s/controllers_%d_rest.png" % [out, page], Vector3(0, 1.1, 1.15), Vector3(0, 0, 0.02))
		await _shot("%s/controllers_%d_back.png" % [out, page], Vector3(0.3, 0.8, -1.3), Vector3(0, 0, 0))
		for pad in pads:
			pad.set_process(false)
			for h: ControlHandles.Handle in pad._handles.handles:
				h.turn(1.0)
			pad._l2 = 1.0
			pad._r2 = 1.0
			pad._throttle = 1.0
			pad._lean = Vector2(1, 0)
			pad._lean_r = Vector2(1, 0)
			pad._got_input = true
			pad._cur_btn = ALL
			for stem: String in pad.switches:
				pad.set_switch(stem, 1.0 if pad.switches[stem] is float else not pad.switches[stem])
			for i in 60:
				pad._animate(0.02)
		await _shot("%s/controllers_%d_worked.png" % [out, page], Vector3(0, 1.1, 1.15), Vector3(0, 0, 0.02))
		for pad in pads:
			pad.queue_free()
		await get_tree().create_timer(0.3).timeout
	print("[controllers] DONE")
	get_tree().quit()


func _shot(path: String, from: Vector3, to: Vector3) -> void:
	_cam.look_at_from_position(from, to)
	for f in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
