## The PS Vita stand-in (psvita_primitive.tscn): that the psvita row wears it, that
## its two touch surfaces face the way they should and feed the pointers they
## should, and that the game card goes in where a Vita's does.
##
## Touch is checked through a recording host rather than a core: each surface is
## touched at a point RIGHT of and ABOVE its middle as seen from the front, which a
## mirrored or flipped surface would report on the other side (a touch at the
## middle could not tell). The rear pad must report the front's orientation, as
## the Vita does.
##
##   godot --headless --path RetroXR res://DevTools/models/psvita_render_probe.tscn
##
## Windowed (no --headless, `--resolution 320x240 --position 20,20`) it also
## photographs the machine into probe_out/psvita/.
extends Node3D

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const OUT_DIR := "res://probe_out/psvita"
const SHOT := Vector2i(1200, 900)

var _fail := false
var _sv: SubViewport = null
var _cam: Camera3D = null


## Stands in for the RetroSystem the pads feed: records feed_touch_point.
class TouchRecorder extends Node:
	var calls: Array = []
	func feed_touch_point(port: int, index: int, uv: Vector2, pressed: bool) -> void:
		calls.append({"port": port, "index": index, "uv": uv, "pressed": pressed})


func _check(ok: bool, what: String) -> void:
	print("[psvita] %s: %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_fail = true


func _ready() -> void:
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[psvita] TIMEOUT")
		get_tree().quit(1))
	get_tree().current_scene = self
	_run()


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _run() -> void:
	var made := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_check(made == OK, "probe_out/psvita is there to write to (%s)" % error_string(made))
	_build_world()
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = "psvita"
	sys.position = Vector3(0, 1, 0)
	sys.ignore_gravity = true
	add_child(sys)
	sys.add_to_group("spawned")
	await _wait(40)

	var model := sys.get("_model") as RetroSystemModelPSVita
	var got := (sys.get("_model") as Node).scene_file_path.get_file() if sys.get("_model") != null else "none"
	_check(model != null and got == "psvita_primitive.tscn", "the psvita row wears the Vita stand-in: %s" % got)
	if model == null:
		get_tree().quit(1)
		return
	var to_sys := sys.global_transform.affine_inverse()
	var half := model.body_size * 0.5
	_check(_near(model.body_size, Vector3(0.182, 0.0186, 0.0835), 0.00001), "body 182 x 18.6 x 83.5 mm: %s" % (model.body_size * 1000.0))
	var quad := model.get_node("HandheldScreen") as MeshInstance3D
	var quad_b := to_sys.basis * quad.global_basis
	_check(_near(quad_b * Vector3.BACK, Vector3.UP), "the screen faces up (+Y)")
	_check(_near(quad_b * Vector3.UP, Vector3.FORWARD), "its picture's top is toward the top edge (-Z)")
	_check(absf(model.screen_size.x / model.screen_size.y - 960.0 / 544.0) < 0.01,
		"960:544, %.1f x %.1f mm" % [model.screen_size.x * 1000.0, model.screen_size.y * 1000.0])

	# --- the two surfaces ----------------------------------------------------------
	var front := model.get_node("FrontTouch") as HandheldTouchPad
	var rear := model.get_node("RearTouch") as HandheldTouchPad
	_check(front != null and rear != null, "both touch surfaces are there")
	var front_at := to_sys * front.global_position
	var rear_at := to_sys * rear.global_position
	_check(front.port == 0 and front.index == 0, "the screen is port 0's pointer, index 0")
	_check(rear.port == 1 and rear.index == RetroSystemModelPSVita.REAR_POKE_INDEX,
		"the rear pad is port 1's pointer, index %d for a fingertip" % rear.index)
	_check(front_at.y > half.y - 0.001 and front.facing > 0.0, "the screen's surface is on the face: y %.1f mm" % (front_at.y * 1000.0))
	_check(rear_at.y < 0.0 and rear.facing < 0.0, "the rear pad is on the back, touched from behind: y %.1f mm" % (rear_at.y * 1000.0))
	var pad_mesh := _box(to_sys, model.get_node("RearPad") as MeshInstance3D)
	for side: String in ["GripL", "GripR"]:
		var grip := _box(to_sys, model.get_node(side) as MeshInstance3D)
		_check(not grip.intersects(pad_mesh), "the rear pad clears the %s finger rest" % side)
	_check(absf(pad_mesh.position.x) < half.x and pad_mesh.end.z < half.z and pad_mesh.position.z > -half.z,
		"and lies inside the body")

	var rec := TouchRecorder.new()
	add_child(rec)
	var right_up := Vector3(0.02, 0.0, -0.01)    # right of and above the middle, seen from the front
	front.host = rec
	rear.host = rec
	front.send_local(0, Vector2(right_up.x, right_up.z), true)
	var c: Dictionary = rec.calls[-1]
	_check(int(c["port"]) == 0 and (c["uv"] as Vector2).x > 0.5 and (c["uv"] as Vector2).y < 0.5,
		"a touch right of and above the screen's middle reads right and up: %s" % c["uv"])
	# A point on the BACK, right of the middle as seen from the front, through the
	# pad's own world frame: the device-right of the world.
	var world_right := sys.global_transform * (rear_at + right_up)
	rear.send_local(2, rear.clamped_local(world_right), true)
	c = rec.calls[-1]
	_check(int(c["port"]) == 1 and int(c["index"]) == 2 and (c["uv"] as Vector2).x > 0.5 and (c["uv"] as Vector2).y < 0.5,
		"a touch on the back, right of and above its middle seen from the front, reads right and up: %s" % c["uv"])
	front.host = sys
	rear.host = sys

	# --- the trigger's rest spots --------------------------------------------------
	# A controller far from the pad, whose "tip" is nowhere near it: the rest spots.
	var far := XRController3D.new()
	far.position = Vector3(0, 3, 0)
	add_child(far)
	var left_rest: Vector2 = model.call("_trigger_spot", far, true)
	var right_rest: Vector2 = model.call("_trigger_spot", far, false)
	far.queue_free()
	_check(rear.uv_of(left_rest).x < 0.5 and rear.uv_of(right_rest).x > 0.5,
		"a held left hand's finger lands on the pad's left, the right hand's on its right: %s %s"
		% [rear.uv_of(left_rest), rear.uv_of(right_rest)])

	# --- buttons the Vita has not --------------------------------------------------
	var mask := model.get_unsupported_button_mask()
	for bit: int in [ControllerBindings.JOYPAD_L2, ControllerBindings.JOYPAD_R2, ControllerBindings.JOYPAD_L3, ControllerBindings.JOYPAD_R3]:
		_check((mask >> bit) & 1 == 1, "joypad bit %d never reaches the core (the trigger is the back)" % bit)

	var jack := model.headphone_jack()
	_check((jack["position"] as Vector3).z > half.z - 0.0001 and (jack["normal"] as Vector3).z > 0.99,
		"the headset jack is on the bottom edge, facing out: %s" % (jack["position"] as Vector3))

	if DisplayServer.get_name() != "headless":
		await _shots(sys, "")

	# --- the game card -------------------------------------------------------------
	var cart := CART_SCENE.instantiate() as RetroCartridge
	cart.systemid = "psvita"
	cart.game_label = "PROBE"
	cart.position = Vector3(0, 1.3, 0)
	add_child(cart)
	cart.add_to_group("spawned")
	await _wait(20)
	sys.restore_cartridge(cart)
	await _wait(40)
	var rel := to_sys * cart.global_transform
	print("[psvita] card basis x %s y %s z %s at %s mm" % [rel.basis.x, rel.basis.y, rel.basis.z, rel.origin * 1000.0])
	_check((rel.basis * Vector3.UP).z < -0.99, "the card's grip end is out of the top edge")
	_check((rel.basis * Vector3.BACK).y < -0.99, "its label toward the back")
	_check(absf(rel.origin.x - RetroSystemModelPSVita.CARD_X) < 0.0005, "left of centre, at %.1f mm" % (rel.origin.x * 1000.0))
	_check(rel.origin.z > -half.z, "mostly inside the body")
	if DisplayServer.get_name() != "headless":
		await _shots(sys, "card_")

	print("[psvita] %s" % ("ALL PASS" if not _fail else "FAILED"))
	get_tree().quit(1 if _fail else 0)


func _box(to_sys: Transform3D, mesh: MeshInstance3D) -> AABB:
	return (to_sys * mesh.global_transform) * mesh.get_aabb()


func _near(a: Vector3, b: Vector3, tol: float = 0.001) -> bool:
	return a.distance_to(b) < tol


# --- windowed: pictures --------------------------------------------------------

func _camera() -> void:
	if _cam != null:
		return
	_sv = SubViewport.new()
	_sv.size = SHOT
	_sv.own_world_3d = false
	_sv.msaa_3d = Viewport.MSAA_4X
	_sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_sv)
	_cam = Camera3D.new()
	_cam.near = 0.005
	_cam.far = 5.0
	_cam.fov = 28.0
	_sv.add_child(_cam)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)


func _shots(sys: Node3D, tag: String) -> void:
	_camera()
	var c := sys.global_position
	var top := c + Vector3(0, 0, -0.04175)
	var bottom := c + Vector3(0, 0, 0.04175)
	for spec: Array in [[c + Vector3(0, 0.50, 0.0001), c, Vector3.FORWARD, "face"],
			[c + Vector3(0, -0.50, 0.0001), c, Vector3.FORWARD, "back"],
			[top + Vector3(0, 0.04, -0.32), top, Vector3.UP, "top_edge"],
			[bottom + Vector3(0, 0.04, 0.32), bottom, Vector3.UP, "bottom_edge"],
			[c + Vector3(-0.12, 0.32, 0.30), c, Vector3.UP, "front"],
			[c + Vector3(0.14, -0.28, -0.30), c, Vector3.UP, "rear_three_quarter"]]:
		await _snap(spec[0], spec[1], spec[2], "%s%s" % [tag, spec[3]])


func _snap(eye: Vector3, target: Vector3, up: Vector3, file: String) -> void:
	_cam.look_at_from_position(eye, target, up)
	_cam.current = true
	await _wait(8)
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	var img := _sv.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var path := ProjectSettings.globalize_path(OUT_DIR.path_join(file + ".png"))
	var err := img.save_png(path)
	print("[psvita] shot %s (%s)" % [path, error_string(err)])


func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.62, 0.64, 0.68)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.72, 0.74, 0.80)
	e.ambient_light_energy = 0.85
	env.environment = e
	add_child(env)
	for spec in [[Vector3(-46, -30, 0), 1.9], [Vector3(-12, 150, 0), 0.7], [Vector3(60, 20, 0), 1.2]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = spec[0]
		light.light_energy = spec[1]
		add_child(light)
