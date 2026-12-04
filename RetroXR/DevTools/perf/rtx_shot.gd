extends Node
## The RTX test copy's screenshot and camera hooks (docs/dev/nvidia-rtx.md, "Running RetroXR on it").
## An AUTOLOAD in that copy only (`RtxShot="*res://DevTools/perf/rtx_shot.gd"` in its project.godot),
## never in this project's: everything here is driven by environment variables and does nothing
## without them. RTX_SHOT="secs,secs,..." saves the root viewport at each time to
## RTX_SHOT_DIR/shot_<secs>.png, logs mean luma, then quits. The other RTX_* switches are documented
## at each function below. Kept in the repo (2026-12-04) because it lived only in that untracked
## copy; RTX-only engine features are reached by name, so it compiles on the shipped engine too.

func _ready() -> void:
	print("[rtx] max_transparency_layers=%s" % ProjectSettings.get_setting("rendering/pathtracing/max_transparency_layers", "<unset>"))
	var spec := OS.get_environment("RTX_SHOT")
	if spec.is_empty():
		return
	var dir := OS.get_environment("RTX_SHOT_DIR")
	var env_spec := OS.get_environment("RTX_ENV")
	if not env_spec.is_empty():
		get_tree().create_timer(30.0, true, false, true).timeout.connect(_apply_env.bind(env_spec))
	var room := OS.get_environment("RTX_ROOM")
	if not room.is_empty():
		get_tree().create_timer(12.0, true, false, true).timeout.connect(func() -> void:
			print("[rtx] changing to room %s" % room)
			get_node("/root/SceneManager").change_scene(room))
	if OS.get_environment("RTX_NO_MSAA") == "1":
		get_tree().create_timer(30.0, true, false, true).timeout.connect(func() -> void:
			get_tree().root.msaa_3d = Viewport.MSAA_DISABLED
			print("[rtx] MSAA off"))
	if OS.get_environment("RTX_NO_DLSS") == "1":
		get_tree().create_timer(30.0, true, false, true).timeout.connect(func() -> void:
			get_tree().root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			get_tree().root.scaling_3d_scale = 1.0
			print("[rtx] DLSS off"))
	if not OS.get_environment("RTX_LOOK").is_empty() or not OS.get_environment("RTX_HOVER").is_empty():
		get_tree().create_timer(35.0, true, false, true).timeout.connect(_look_and_hover)
	if not OS.get_environment("RTX_LOOKNODE").is_empty():
		get_tree().create_timer(35.0, true, false, true).timeout.connect(_look_node.bind(OS.get_environment("RTX_LOOKNODE")))
	if OS.has_environment("RTX_DEBUGDRAW"):
		get_tree().create_timer(30.0, true, false, true).timeout.connect(func() -> void:
			get_tree().root.debug_draw = int(OS.get_environment("RTX_DEBUGDRAW")) as Viewport.DebugDraw
			print("[rtx] debug_draw %s" % OS.get_environment("RTX_DEBUGDRAW")))
	if OS.get_environment("RTX_HUD") == "1":
		get_tree().create_timer(35.0, true, false, true).timeout.connect(_hud_on)
	if OS.get_environment("RTX_FLOP") == "1":
		get_tree().create_timer(35.0, true, false, true).timeout.connect(_flop_setup)
	if OS.get_environment("RTX_BOOK") == "1":
		get_tree().create_timer(35.0, true, false, true).timeout.connect(_book_setup)
	if not OS.get_environment("RTX_GLB").is_empty():
		get_tree().create_timer(35.0, true, false, true).timeout.connect(_glb_setup)
	if OS.get_environment("RTX_DUMP") == "1":
		get_tree().create_timer(20.0, true, false, true).timeout.connect(_dump_set)
	var times := spec.split(",")
	for i in times.size():
		var t := float(times[i])
		get_tree().create_timer(t, true, false, true).timeout.connect(_shot.bind(dir, t, i == times.size() - 1))

var _shot_i := 0
func _shot(dir: String, t: float, last: bool) -> void:
	if OS.has_environment("RTX_YAWS"):
		_yaw_for(_shot_i)
		_shot_i += 1
		for _f in 20:
			await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_tree().root.get_texture().get_image()
	var lum := 0.0
	var n := 0
	for y in range(0, img.get_height(), 8):
		for x in range(0, img.get_width(), 8):
			lum += img.get_pixel(x, y).get_luminance()
			n += 1
	var path := dir.path_join("shot_%d.png" % int(t))
	img.save_png(path)
	var root := get_tree().root
	print("[rtx] t=%.0f luma=%.3f fps=%d mode=%d scale=%.2f -> %s" % [t, lum / n, Engine.get_frames_per_second(), root.scaling_3d_mode, root.scaling_3d_scale, path])
	for we in root.find_children("*", "WorldEnvironment", true, false):
		var e: Environment = we.environment
		if e:
			print("[rtx] env %s bg=%d tonemap=%d exposure=%.2f white=%.2f glow=%s pt=%s ambient_src=%d ambient_e=%.2f bg_energy=%.2f" % [we.get_path(), e.background_mode, e.tonemap_mode, e.tonemap_exposure, e.tonemap_white, e.glow_enabled, e.get(&"pathtracing_enabled"), e.ambient_light_source, e.ambient_light_energy, e.background_energy_multiplier])
	for c in root.find_children("*", "Camera3D", true, false):
		if (c as Camera3D).current:
			var a: CameraAttributes = (c as Camera3D).attributes
			print("[rtx] camera %s attrs=%s" % [c.get_path(), a])
	if last:
		get_tree().quit(0)


## RTX_ENV="key=value,...": tonemap, exposure, ambient (energy), glow (0/1),
## debug (pathtracing_debug_mode), applied to every WorldEnvironment.
func _apply_env(spec: String) -> void:
	for we in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		var e: Environment = we.environment
		if e == null:
			continue
		for kv in spec.split(","):
			var k := kv.get_slice("=", 0)
			var v := kv.get_slice("=", 1)
			match k:
				"tonemap": e.tonemap_mode = int(v) as Environment.ToneMapper
				"exposure": e.tonemap_exposure = float(v)
				"ambient": e.ambient_light_energy = float(v)
				"glow": e.glow_enabled = v == "1"
				"debug": e.set(&"pathtracing_debug_mode", int(v))
				"lamp_gain", "lamp_from", "bake_fill", "emit_gain":
					_set_pt_param(k, float(v))
				"light_scale":
					for l in get_tree().root.find_children("*", "Light3D", true, false):
						if not (l as Light3D).light_negative:
							(l as Light3D).light_energy *= float(v)
	print("[rtx] applied env %s" % spec)


## RTX_DUMP=1: every geometry instance under the room's Set node, at 20 s.
func _dump_set() -> void:
	var set_node := get_tree().root.find_child("Set", true, false)
	if set_node == null:
		print("[rtx] no Set node")
		return
	var counts := {}
	for n in set_node.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		var mat := ""
		if g is MeshInstance3D and (g as MeshInstance3D).mesh:
			var m := (g as MeshInstance3D).mesh
			var s0 = (g as MeshInstance3D).get_active_material(0)
			mat = "%s surf=%d mat0=%s%s" % [m.get_class(), m.get_surface_count(), s0.get_class() if s0 else "none", (" shader=" + (s0 as ShaderMaterial).shader.resource_path.get_file()) if s0 is ShaderMaterial and (s0 as ShaderMaterial).shader else ""]
		var key := "%s layers=%d gi=%d vis=%s range=%.1f/%.1f %s" % [g.get_class(), g.layers, g.gi_mode, g.is_visible_in_tree(), g.visibility_range_begin, g.visibility_range_end, mat]
		counts[key] = counts.get(key, 0) + 1
	for k in counts:
		print("[rtx] set x%d %s" % [counts[k], k])


## RTX_LOOK=<substr>: a camera of our own, 1.2 m in front (+Z) of the first
## spawned object whose name contains it. RTX_HOVER=<substr>: its PickableHighlight
## shown as a ray hover would. Both at 35 s; the spawned names are logged.
func _look_and_hover() -> void:
	var names := []
	var target: Node3D = null
	var look := OS.get_environment("RTX_LOOK")
	for n in get_tree().get_nodes_in_group("spawned"):
		names.append(n.name)
		if target == null and not look.is_empty() and look.to_lower() in String(n.name).to_lower() and n is Node3D:
			target = n
	print("[rtx] spawned: %s" % ", ".join(names))
	if target:
		var aabb := AABB()
		var first := true
		for m in target.find_children("*", "VisualInstance3D", true, false):
			var b: AABB = (m as VisualInstance3D).global_transform * (m as VisualInstance3D).get_aabb()
			aabb = b if first else aabb.merge(b)
			first = false
		var c := target.global_position + Vector3(0, float(OS.get_environment("RTX_LOOK_UP") if OS.has_environment("RTX_LOOK_UP") else "0.15"), 0)
		var fwd := target.global_transform.basis.z.normalized()
		var flip := OS.get_environment("RTX_LOOK_FLIP") == "1"
		var cam := Camera3D.new()
		get_tree().root.add_child(cam)
		cam.global_position = c + (-fwd if flip else fwd) * float(OS.get_environment("RTX_LOOK_DIST") if OS.has_environment("RTX_LOOK_DIST") else "0.9") + Vector3(0, 0.1, 0)
		cam.look_at(c, Vector3.UP)
		cam.current = true
		print("[rtx] looking at %s centre %s size %s" % [target.get_path(), c, aabb.size])
	var hover := OS.get_environment("RTX_HOVER")
	if not hover.is_empty():
		for h in get_tree().root.find_children("*", "", true, false):
			if h.get_script() and String(h.get_script().resource_path).ends_with("pickable_highlight.gd") \
					and hover.to_lower() in String(h.get_parent().name).to_lower():
				h.call("_on_highlight_updated", null, true)
				print("[rtx] hover on %s" % h.get_parent().get_path())


func _set_pt_param(k: String, v: float) -> void:
	var n := 0
	for mi in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.get_surface_override_material_count():
			var sm := m.get_surface_override_material(i) as ShaderMaterial
			if sm and sm.shader and (sm.shader.resource_path.get_file() in ["pt_surface.gdshader", "pt_emissive.gdshader"]) and (k != "lamp_gain" or float(sm.get_shader_parameter("lamp_gain")) > 0.0):
				sm.set_shader_parameter(k, v)
				n += 1
	print("[rtx] %s=%.2f on %d pt_surface slots" % [k, v, n])


## RTX_LOOKNODE=<substr>: a camera at the player's eye aimed at the drawn centre of the first
## VisualInstance3D anywhere in the tree whose name contains it (all matches are logged).
func _look_node(sub: String) -> void:
	var hits: Array = []
	for n in get_tree().root.find_children("*", "VisualInstance3D", true, false):
		if sub.to_lower() in String(n.name).to_lower():
			hits.append(n)
	print("[rtx] looknode '%s': %s" % [sub, ", ".join(hits.map(func(n: Node) -> String: return String(n.name)))])
	if hits.is_empty():
		return
	var v := hits[0] as VisualInstance3D
	var c: Vector3 = (v.global_transform * v.get_aabb()).get_center()
	var eye := get_viewport().get_camera_3d().global_position
	var cam := Camera3D.new()
	get_tree().root.add_child(cam)
	var d := float(OS.get_environment("RTX_LOOK_DIST")) if OS.has_environment("RTX_LOOK_DIST") else 0.0
	cam.global_position = c + (eye - c).normalized() * d if d > 0.0 else eye
	cam.look_at(c, Vector3.UP)
	cam.current = true
	print("[rtx] looking at %s centre %s from %s" % [v.get_path(), c, cam.global_position])


## RTX_YAWS="a,b,...": a camera at the player's eye from 35 s; before shot i it turns to yaws[i] degrees.
var _yaw_cam: Camera3D = null
func _yaw_for(i: int) -> void:
	var yaws := OS.get_environment("RTX_YAWS").split(",")
	if i >= yaws.size():
		return
	if _yaw_cam == null:
		_yaw_cam = Camera3D.new()
		get_tree().root.add_child(_yaw_cam)
		_yaw_cam.global_position = get_viewport().get_camera_3d().global_position
		_yaw_cam.current = true
	_yaw_cam.rotation_degrees = Vector3(5.0, float(yaws[i]), 0.0)


## RTX_PAN="start,duration": from `start` seconds a camera at the player's eye turns a full circle over
## `duration`, timed by the frame deltas (fixed under --fixed-fps, so two takes match frame for frame).
var _pan_cam: Camera3D = null
var _pan_t := 0.0
var _pan_start := 0.0
var _pan_dur := 0.0

func _process(delta: float) -> void:
	if OS.has_environment("RTX_ORBIT"):
		_orbit_step(delta)
		return
	if not OS.has_environment("RTX_PAN"):
		set_process(false)
		return
	if _pan_dur == 0.0:
		var p := OS.get_environment("RTX_PAN").split(",")
		_pan_start = float(p[0])
		_pan_dur = float(p[1])
	_pan_t += delta
	if _pan_t < _pan_start:
		return
	if _pan_cam == null:
		_pan_cam = Camera3D.new()
		get_tree().root.add_child(_pan_cam)
		_pan_cam.global_position = get_viewport().get_camera_3d().global_position
		_pan_cam.current = true
		print("[rtx] pan starts at frame %d" % Engine.get_frames_drawn())
	_pan_cam.rotation_degrees = Vector3(4.0, -360.0 * clampf((_pan_t - _pan_start) / _pan_dur, 0.0, 1.0), 0.0)


## RTX_BOOK=1: at 35 s a camera 0.6 m above the first PDFBook looking down, then a page forward every 2 s.
var _book: Node3D = null
func _book_setup() -> void:
	for n in get_tree().root.find_children("*", "", true, false):
		if n.get_script() and String(n.get_script().resource_path).ends_with("pdf_book.gd"):
			_book = n
			break
	if _book == null:
		print("[rtx] no book")
		return
	var c := _book.global_position
	var cam := Camera3D.new()
	get_tree().root.add_child(cam)
	cam.global_position = c + Vector3(0.0, 0.32, 0.12)
	cam.look_at(c, Vector3.UP)
	cam.fov = 55
	cam.current = true
	print("[rtx] book %s at %s" % [_book.get_path(), c])
	for i in 6:
		get_tree().create_timer(1.0 + 2.0 * i, true, false, true).timeout.connect(func() -> void:
			_book.call("set_page", 1, i + 2)
			print("[rtx] turn %d" % i))


## RTX_RTINFO="from,to": every frame between the two times, the path tracer's dynamic-geometry counters.
var _rti_t := 0.0
func _physics_process(delta: float) -> void:
	if OS.get_environment("RTX_FLOP") == "1":
		_flop_step(delta)
	if not OS.has_environment("RTX_RTINFO"):
		return
	_rti_t += delta
	var r := OS.get_environment("RTX_RTINFO").split(",")
	if _rti_t < float(r[0]) or _rti_t > float(r[1]):
		return
	var vp := get_tree().root.get_viewport_rid()
	var parts := []
	for nm in ["RT_DYNAMIC_UPDATED", "RT_DYNAMIC_HELD", "RT_DYNAMIC_BUDGET_LIMITED", "RT_CAPTURED_MESHES", "RT_BLAS_REFITS", "RT_BLAS_BUILDS", "RT_PENDING_SURFACES"]:
		var c: String = "VIEWPORT_RENDER_INFO_" + str(nm)
		if ClassDB.class_has_integer_constant(&"RenderingServer", c):
			parts.append("%s=%d" % [str(nm).trim_prefix("RT_"), RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, ClassDB.class_get_integer_constant(&"RenderingServer", c) as RenderingServer.ViewportRenderInfo)])
	print("[rtx] t=%.3f %s" % [_rti_t, " ".join(parts)])


## RTX_ORBIT="secs": once RTX_LOOK's camera exists, it circles its target over `secs` (fixed-fps timed).
var _orbit_t := 0.0
var _orbit_cam: Camera3D = null
var _orbit_c := Vector3.ZERO
var _orbit_r := 0.0
var _orbit_y := 0.0
var _orbit_a0 := 0.0
func _orbit_step(delta: float) -> void:
	if _orbit_cam == null:
		var cam := get_viewport().get_camera_3d()
		if cam == null or cam.get_parent() != get_tree().root:
			return
		_orbit_cam = cam
		var fwd := -cam.global_transform.basis.z
		_orbit_c = cam.global_position + fwd * float(OS.get_environment("RTX_LOOK_DIST") if OS.has_environment("RTX_LOOK_DIST") else "0.9")
		var off := cam.global_position - _orbit_c
		_orbit_y = off.y
		_orbit_r = Vector2(off.x, off.z).length()
		_orbit_a0 = atan2(off.z, off.x)
	_orbit_t += delta
	var a := _orbit_a0 + 0.9 * sin(TAU * _orbit_t / float(OS.get_environment("RTX_ORBIT")))
	_orbit_cam.global_position = _orbit_c + Vector3(cos(a) * _orbit_r, _orbit_y, sin(a) * _orbit_r)
	_orbit_cam.look_at(_orbit_c, Vector3.UP)


## RTX_FLOP=1: at 35 s the first book is opened, frozen in the air before a fixed camera and held at its spine
## the way PDFBook._physics_process holds it in a hand (set_support / drive_from_pose / _push_flop), rolling
## +-40 degrees over 6 s so the pages flop one way, then the other.
var _flop_book: RigidBody3D = null
var _flop_t := 0.0
var _flop_base: Transform3D
func _flop_setup() -> void:
	for n in get_tree().root.find_children("*", "", true, false):
		if n.get_script() and String(n.get_script().resource_path).ends_with("pdf_book.gd"):
			_flop_book = n
			break
	if _flop_book == null:
		print("[rtx] no book")
		return
	_flop_book.call("set_page", 1, 3)
	_flop_book.freeze = true
	var eye := Vector3(1.0, 1.2, 0.2)
	_flop_base = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-60), 0, 0)), eye + Vector3(0, -0.15, -0.45))
	_flop_book.global_transform = _flop_base
	var cam := Camera3D.new()
	get_tree().root.add_child(cam)
	cam.global_position = eye
	cam.look_at(_flop_base.origin, Vector3.UP)
	cam.fov = 50
	cam.current = true
	print("[rtx] flop book %s" % _flop_book.get_path())

func _flop_step(delta: float) -> void:
	if _flop_book == null:
		return
	_flop_t += delta
	var roll := deg_to_rad(40.0) * sin(TAU * _flop_t / 6.0)
	_flop_book.global_transform = Transform3D(_flop_base.basis * Basis(Vector3(0, 0, 1), roll), _flop_base.origin)
	var flop: Object = _flop_book.get("_flop")
	flop.call("set_support", true, Vector3.ZERO)
	flop.call("drive_from_pose", delta, _flop_book.global_transform, true)
	_flop_book.call("_push_flop", false)


## RTX_HUD=1: at 35 s the performance HUD's FRAME section comes up, as its menu toggle does.
func _hud_on() -> void:
	PerfHud.show_frame = true
	for n in get_tree().root.find_children("*", "", true, false):
		if n.has_method("_on_hud_changed"):
			n.call("_on_hud_changed")
			print("[rtx] hud on via %s" % n.get_path())
			return
	print("[rtx] no hud owner")


## RTX_GLB=res://...glb: that model placed 0.6 m ahead of the player's eye at table height, and a camera of
## our own RTX_LOOK_DIST (0.35) from it, looking down at RTX_GLB_PITCH (45) degrees. RTX_GLB_YAW turns it.
func _glb_setup() -> void:
	var ps := load(OS.get_environment("RTX_GLB")) as PackedScene
	var m := ps.instantiate() as Node3D
	var eye := get_viewport().get_camera_3d().global_position
	var fwd := -get_viewport().get_camera_3d().global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	get_tree().current_scene.add_child(m)
	var c := Vector3(eye.x, 1.0, eye.z) + fwd * 0.6
	m.global_position = c
	m.rotation.y = atan2(fwd.x, fwd.z) + deg_to_rad(float(OS.get_environment("RTX_GLB_YAW")) if OS.has_environment("RTX_GLB_YAW") else 180.0)
	var aabb := AABB()
	var first := true
	for v in m.find_children("*", "VisualInstance3D", true, false):
		var b: AABB = (v as VisualInstance3D).global_transform * (v as VisualInstance3D).get_aabb()
		aabb = b if first else aabb.merge(b)
		first = false
	var centre := aabb.get_center() + Vector3(0, aabb.size.y * 0.5, 0)
	var pitch := deg_to_rad(float(OS.get_environment("RTX_GLB_PITCH")) if OS.has_environment("RTX_GLB_PITCH") else 45.0)
	var d := float(OS.get_environment("RTX_LOOK_DIST")) if OS.has_environment("RTX_LOOK_DIST") else 0.35
	var cam := Camera3D.new()
	get_tree().root.add_child(cam)
	cam.global_position = centre - fwd * d * cos(pitch) + Vector3(0, d * sin(pitch), 0)
	cam.look_at(centre, Vector3.UP)
	cam.current = true
	print("[rtx] glb %s at %s size %s, camera %s" % [m.name, m.global_position, aabb.size, cam.global_position])
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var mm := mi as MeshInstance3D
		for si in mm.mesh.get_surface_count():
			var mat := mm.get_active_material(si)
			var info := "%s" % mat
			if mat is BaseMaterial3D:
				var bm := mat as BaseMaterial3D
				if OS.get_environment("RTX_SCISSOR") == "1" and bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
					bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					bm.alpha_scissor_threshold = 0.5
				info = "Base transp=%d blend=%d albedo_tex=%s uv1=%s depth_draw=%d priority=%d next=%s" % [bm.transparency, bm.blend_mode, bm.albedo_texture.resource_path.get_file() if bm.albedo_texture else "-", bm.uv1_scale, bm.depth_draw_mode, bm.render_priority, bm.next_pass]
			elif mat is ShaderMaterial:
				info = "Shader %s" % (mat as ShaderMaterial).shader.resource_path
			print("[rtx] mat %s/%d %s offset=%s" % [mm.name, si, info, mm.global_position.y])
