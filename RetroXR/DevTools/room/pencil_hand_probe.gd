## Pencil hand probe: the hand drawn on a held stylus (HeldToolHand), in both hands and at several holds, from three
## sides, as one sheet each. Windowed. The red end is the tip; the gray bar is the controller's handle in the fist.
##
##   "$godot" --path RetroXR --disable-vsync res://DevTools/room/pencil_hand_probe.tscn -- --no-mods --out=<folder>
extends Node3D

## [tilt, turn, the index finger lifted]
const HOLDS := [[0.0, 0.0, false], [45.0, 0.0, false], [75.0, -60.0, false], [75.0, -60.0, true]]


func _ready() -> void:
	var out := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	var view := SubViewport.new()
	view.size = Vector2i(1600, 900)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.25, 0.27, 0.3)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	world.environment.ambient_light_energy = 0.5
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.5, 0.0)
	view.add_child(sun)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.56
	camera.position = Vector3(0.0, 0.0, 2.0)
	view.add_child(camera)
	var pivots: Array[Node3D] = []
	for i in HOLDS.size() * 2:
		var left := i >= HOLDS.size()
		var hold: Array = HOLDS[i % HOLDS.size()]
		var pivot := Node3D.new()
		pivot.position = Vector3((i % 4) * 0.24 - 0.36, 0.13 if not left else -0.14, 0.0)
		view.add_child(pivot)
		pivots.append(pivot)
		# The pivot is the grip pose stood up: its -Y ahead, the handle's bottom down.
		var grip := Node3D.new()
		grip.basis = Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP).inverse()
		pivot.add_child(grip)
		var length := 0.095
		var tip := Vector3(0.0, 0.0, length)
		var tool := Node3D.new()
		tool.transform = Stylus.hold_in_body(tip, Stylus.down_handle(Transform3D.IDENTITY, left, hold[0], hold[1]), Stylus.tip_reach(length)).affine_inverse()
		grip.add_child(tool)
		_bar(tool, Vector3.ZERO, tip * 0.96, 0.0025, Color(0.95, 0.95, 0.95))
		_bar(tool, tip * 0.96, tip, 0.0027, Color(0.9, 0.1, 0.1))
		_bar(grip, Vector3(0.0, 0.0, -0.05), Vector3(0.0, 0.0, 0.07), 0.002, Color(0.1, 0.1, 0.1))
		var hand := HeldToolHand.make_hand(left)
		var line := HeldToolHand.pencil_line(hand, left)
		tool.add_child(hand)
		hand.transform = HeldToolHand.seat(tip, length, line, left, hold[0], hold[1])
		if hold[2]:
			for bone: int in line["finger"]:
				(line["skeleton"] as Skeleton3D).set_bone_pose_rotation(bone, line["finger"][bone][1])
		print("[pencil] %s %s: back %s, hand turned %.0f deg from the real one" % ["left" if left else "right", hold, line["back"],
			rad_to_deg((grip.global_basis.inverse() * hand.global_basis * Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP).inverse()).get_rotation_quaternion().get_angle())])
		var label := Label3D.new()
		label.text = "%s tilt %d turn %d%s" % ["left" if left else "right", hold[0], hold[1], ", finger up" if hold[2] else ""]
		label.font_size = 44
		label.pixel_size = 0.0004
		label.position = pivot.position + Vector3(0.0, -0.125, 0.5)
		view.add_child(label)
	for side: Array in [["thumbside", Vector3(-1.0, 0.3, 0.0)], ["behind", Vector3(0.25, 0.7, 0.9)], ["front", Vector3(-0.5, 0.1, -0.9)]]:
		var look := Transform3D().looking_at(-(side[1] as Vector3)).basis
		for pivot: Node3D in pivots:
			pivot.basis = look.inverse()
		for k in 8:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_png("%s/pencil_%s.png" % [out, side[0]])
	get_tree().quit()


func _bar(parent: Node3D, from: Vector3, to: Vector3, radius: float, color: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = from.distance_to(to)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mi.material_override = mat
	mi.transform = Transform3D(Basis(Quaternion(Vector3.UP, (to - from).normalized())), (from + to) * 0.5)
	parent.add_child(mi)
