## touch_hand_probe - a photo of the game's own hand on made-up hand joints (what SteamVR
## gives for an Index or a Steam Frame), the joints drawn over it as dots.
##
## Windowed, never --headless:
##   godot --path RetroXR --resolution 320x240 --position 20,20 res://DevTools/vr/touch_hand_probe.tscn -- --out=C:/some/folder
extends Node3D

const Fake := preload("res://DevTools/vr/fake_hand_joints.gd")
const POSES := {
	"open": [0.0, 0.0, 0.0, 0.0, 0.0], "resting": [0.3, 0.35, 0.45, 0.45, 0.5],
	"point": [0.7, 0.0, 0.9, 0.9, 0.9], "V": [0.9, 0.0, 0.0, 0.9, 0.9],
	"thumb up": [0.0, 0.85, 0.9, 0.9, 0.9], "little out": [0.8, 0.85, 0.85, 0.85, 0.0],
}


func _ready() -> void:
	get_tree().create_timer(40.0).timeout.connect(func() -> void: get_tree().quit(1))
	var view := SubViewport.new()
	view.size = Vector2i(1500, 1000)
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.16, 0.18, 0.22)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.45
	view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	view.add_child(sun)
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = 1.0
	eye.position = Vector3(0, 0, 2)
	view.add_child(eye)
	eye.current = true
	var i := 0
	for pose: String in POSES:
		for hand in 2:
			# Fingers up, the palm turned three quarters to the camera.
			var at := Transform3D(Basis(Vector3.UP, deg_to_rad(-125.0 if hand == 1 else 125.0)) * Basis(Vector3.RIGHT, PI / 2),
				Vector3(-0.62 + 0.25 * (i % 6), 0.18 if i < 6 else -0.36, 0))
			_stand(view, hand, Fake.positions(hand, POSES[pose], at, 1.1))
			i += 1
	for f in 20:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var out := "user://"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	var path := out.path_join("touch_hand.png")
	print("[probe] saved %s: %s (poses in order: %s, left then right)" % [path,
		error_string(view.get_texture().get_image().save_png(path)), ", ".join(POSES.keys())])
	get_tree().quit(0)


func _stand(view: Node, hand: int, points: Dictionary) -> void:
	var touch := TouchHand.new()
	touch.hand = hand
	view.add_child(touch)
	touch.visible = true
	print("[probe] hand %d on joints: %s" % [hand, touch.follow_joints(points)])
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color(1, 0.35, 0.1)
	paint.no_depth_test = true
	for joint: int in points:
		var dot := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.0025
		ball.height = 0.005
		dot.mesh = ball
		dot.material_override = paint
		dot.position = points[joint]
		view.add_child(dot)
