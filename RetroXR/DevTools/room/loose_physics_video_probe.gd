## Films a tossed and a dropped 32X cart, with the loose-object physics as shipped (`--leg=after`) or
## with the pre-2026-12-02 values put back on the same bodies (`--leg=before`: damping 5 / 8, 1 kg,
## bounce 0, friction 0.8, no CCD). Windowed, never --headless (frames would be blank):
##   godot --path RetroXR --resolution 960x540 --fixed-fps 60 res://DevTools/room/loose_physics_video_probe.tscn -- --leg=after --out=C:/tmp/frames
## Writes <out>/<leg>/%04d.png; encode with imageio (libx264, -crf 24).
extends Node3D

const SECONDS := 3.5
const TRAIL_EVERY := 3

var _leg := "after"
var _out := ""
var _carts: Array[RigidBody3D] = []
var _trail_mat := StandardMaterial3D.new()


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--leg="):
			_leg = a.trim_prefix("--leg=")
		elif a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	if _out.is_empty():
		push_error("[lpv] --out=<dir> is required")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_out.path_join(_leg))
	get_tree().create_timer(400.0).timeout.connect(func() -> void: get_tree().quit(1))
	# The boot's "Starting up" card is a canvas layer over everything: put it away, as other probes do.
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	LoadingOverlay.suspend()
	_build_stage()
	_trail_mat.albedo_color = Color(1.0, 0.75, 0.2) if _leg == "after" else Color(0.4, 0.75, 1.0)
	_trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# A toss: out of a hand at chest height, forward and up, tumbling.
	_carts.append(_spawn(Vector3(-1.6, 1.25, 0.15), Vector3(2.6, 1.6, 0.0), Vector3(0.0, 1.5, -9.0)))
	# A drop: let go of, still, at 1.2 m.
	_carts.append(_spawn(Vector3(1.6, 1.2, -0.35), Vector3.ZERO, Vector3.ZERO))
	print("[lpv] leg %s: mass %.3f kg, damp %.1f / %.1f" % [_leg, _carts[0].mass, _carts[0].linear_damp, _carts[0].angular_damp])
	await _film()
	get_tree().quit(0)


func _spawn(at: Vector3, v: Vector3, w: Vector3) -> RigidBody3D:
	var cart := (load("res://Scenes/Objects/media/cartridge.tscn") as PackedScene).instantiate() as RigidBody3D
	cart.set("systemid", "sega32x")
	add_child(cart)
	if _leg == "before":
		cart.linear_damp = 5.0
		cart.angular_damp = 8.0
		cart.mass = 1.0
		cart.continuous_cd = false
		var pm := PhysicsMaterial.new()
		pm.friction = 0.8
		pm.bounce = 0.0
		cart.physics_material_override = pm
	cart.global_position = at
	cart.rotation = Vector3(0.2, 0.4, 0.0)
	cart.freeze = false
	cart.sleeping = false
	cart.linear_velocity = v
	cart.angular_velocity = w
	return cart


func _build_stage() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.11, 0.12, 0.14)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.57, 0.62)
	e.ambient_light_energy = 0.7
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.shadow_enabled = true
	sun.light_energy = 1.2
	add_child(sun)
	# Floor: a 10 cm checker so speed reads at a glance.
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var odd := ((x / 32) + (y / 32)) % 2 == 1
			img.set_pixel(x, y, Color(0.32, 0.33, 0.36) if odd else Color(0.24, 0.25, 0.28))
	var tex := ImageTexture.create_from_image(img)
	var fm := StandardMaterial3D.new()
	fm.albedo_texture = tex
	fm.uv1_triplanar = true
	fm.uv1_scale = Vector3(5, 5, 5)
	fm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_box(Vector3(0, -0.5, 0), Vector3(12, 1, 6), fm)
	var wm := StandardMaterial3D.new()
	wm.albedo_texture = tex
	wm.uv1_triplanar = true
	wm.uv1_scale = Vector3(5, 5, 5)
	wm.albedo_color = Color(0.85, 0.85, 0.9)
	wm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_box(Vector3(0, 1.5, -1.2), Vector3(12, 3, 0.2), wm)
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 1.0, 3.6)
	cam.fov = 55.0
	add_child(cam)
	cam.look_at(Vector3(0.0, 0.55, -0.3))
	cam.current = true
	var layer := CanvasLayer.new()
	add_child(layer)
	var lbl := Label.new()
	lbl.text = ("BEFORE  (damping 5 / 8, 1 kg, no bounce)" if _leg == "before"
		else "AFTER  (no air drag, 70 g, plastic bounce)")
	lbl.position = Vector2(18, 12)
	lbl.add_theme_font_size_override("font_size", 26)
	lbl.add_theme_color_override("font_color", Color(1, 1, 1))
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	lbl.add_theme_constant_override("outline_size", 6)
	layer.add_child(lbl)
	var sub := Label.new()
	sub.text = "left: tossed     right: dropped from 1.2 m     floor squares 20 cm"
	sub.position = Vector2(18, 48)
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	layer.add_child(sub)


func _box(at: Vector3, size: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	body.add_child(mi)
	add_child(body)
	body.position = at


func _dot(at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.012
	s.height = 0.024
	s.radial_segments = 8
	s.rings = 4
	mi.mesh = s
	mi.material_override = _trail_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = at


func _film() -> void:
	var frames := int(SECONDS * 60.0)
	for i in frames:
		if i % TRAIL_EVERY == 0:
			for c in _carts:
				_dot(c.global_position)
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(_out.path_join(_leg).path_join("%04d.png" % i))
	print("[lpv] leg %s: %d frames; toss landed at x %.2f, drop at rest %s" % [_leg, frames,
		_carts[0].global_position.x, str(_carts[1].sleeping)])
