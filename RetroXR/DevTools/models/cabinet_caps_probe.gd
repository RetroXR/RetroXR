## Which printed cap is a model cabinet's Button1: renders player 1's deck from above with a red ring over
## P1Button1 and a blue one over P1Button2, so the photo says which word each sits on. Windowed (never --headless).
##
##   "$godot" --path RetroXR --resolution 640x480 --position 20,20 res://DevTools/models/cabinet_caps_probe.tscn \
##       -- --no-mods --pack=<mods/xenu.tmnt.zip> --glb=res://mods/xenu.tmnt/model/tmnt.glb --out=<png> [--player=1]
extends Node3D


func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			args[a.get_slice("=", 0).substr(2)] = a.substr(a.find("=") + 1)
	get_tree().create_timer(30.0).timeout.connect(func() -> void: get_tree().quit(2))
	if args.has("pack") and not ProjectSettings.load_resource_pack(str(args["pack"]), true):
		print("[probe] could not mount ", args["pack"])
		get_tree().quit(1)
		return
	var scene := load(str(args.get("glb", ""))) as PackedScene
	if scene == null:
		print("[probe] no model at ", args.get("glb", ""))
		get_tree().quit(1)
		return
	# Its own viewport: the loading overlay covers the window's.
	var vp := SubViewport.new()
	vp.size = Vector2i(640, 480)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var model := scene.instantiate() as Node3D
	vp.add_child(model)
	var n := int(args.get("player", "1"))
	var stick := model.find_child("Stick%dPivot" % n, true, false) as Node3D
	var b1 := model.find_child("P%dButton1Pivot" % n, true, false) as Node3D
	var b2 := model.find_child("P%dButton2Pivot" % n, true, false) as Node3D
	if b1 == null or b2 == null:
		print("[probe] no P%dButton1Pivot/P%dButton2Pivot" % [n, n])
		get_tree().quit(1)
		return
	await get_tree().process_frame
	var p1 := b1.global_position
	var p2 := b2.global_position
	var ps := stick.global_position if stick != null else p1
	print("[probe] P%d stick %s  Button1 %s (%.0f mm from the stick)  Button2 %s (%.0f mm)" % [n, ps, p1,
		ps.distance_to(p1) * 1000.0, p2, ps.distance_to(p2) * 1000.0])
	for pair in [[p1, Color.RED], [p2, Color.BLUE]]:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.02
		torus.outer_radius = 0.024
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = pair[1]
		torus.material = mat
		ring.mesh = torus
		vp.add_child(ring)
		ring.global_position = (pair[0] as Vector3) + Vector3(0, 0.03, 0)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-70, 20, 0)
	vp.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.8)
	vp.add_child(env)
	var cam := Camera3D.new()
	vp.add_child(cam)
	var mid := (p1 + p2 + ps) / 3.0
	cam.global_position = mid + Vector3(0, 0.45, 0.12)
	cam.look_at(mid, Vector3(0, 0, -1))
	cam.current = true
	for i in 20:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	var out := str(args.get("out", "user://caps.png"))
	print("[probe] saved ", out, " err=", img.save_png(out))
	get_tree().quit(0)
