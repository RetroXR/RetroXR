## What a cabinet built from a model (a candy cabinet) draws with every door shut, and which of it anybody can see.
## WINDOWED, never --headless (it reads pictures back). The mods must be installed.
##
##   "$godot" --path RetroXR --resolution 700x700 --position 20,20 res://DevTools/perf/cabinet_insides_probe.tscn \
##       -- --model=xenu.newnetcity:cabinet [--system=naomi] [--shots=<dir>]
##
## Every part drawn is painted a flat color of its own and the shut cabinet photographed from all round, near and far: a part
## with no pixel in any picture is out of sight. Then what ArcadeInsides hides is held against that: a part it hides that
## was SEEN is a failure (exit 1). Prints the draws and triangles saved.
extends Node3D

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
## Pixels of a hidden part let by in any one picture of 700 x 700 (0.02%): the seams round a panel are lines a pixel wide. Over
## NOTED they are printed with where they lie.
const MAX_SEEN := 100
const NOTED := 12
var _most := {}    # part -> its most pixels in one picture
var _where := {}   # part -> [that picture's number, the box of those pixels, the most of them in one row, in one column]
var _cam: Camera3D
var _sys: RetroSystem
var _shots := ""


func _ready() -> void:
	get_tree().create_timer(100.0).timeout.connect(func() -> void: get_tree().quit(2))
	var model_id := "xenu.newnetcity:cabinet"
	var systemid := "naomi"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--model="): model_id = a.substr(8)
		elif a.begins_with("--system="): systemid = a.substr(9)
		elif a.begins_with("--shots="): _shots = a.substr(8)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	LoadingOverlay.suspend()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_cam = Camera3D.new()
	_cam.fov = 60.0
	_cam.near = 0.02
	add_child(_cam)
	_cam.current = true
	_cam.position = Vector3(0, 1.5, 3)
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	get_viewport().scaling_3d_scale = 1.0
	_sys = SYSTEM_SCENE.instantiate() as RetroSystem
	_sys.model_id = model_id
	_sys.systemid = systemid
	_sys.freeze = true
	add_child(_sys)
	_sys.add_to_group("spawned")
	var longest := 0
	var last := Time.get_ticks_usec()
	var from := Time.get_ticks_msec()
	for i in 4000:
		if Time.get_ticks_msec() - from > 9000:
			break
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		if i > 60:
			longest = maxi(longest, now - last)
		last = now
	var insides := _sys.find_child("ArcadeInsides", true, false)
	var hidden: Array = insides.call("hidden_now") if insides != null else []
	print("[insides] %s: bay %s, hides %d parts shut; longest frame %.1f ms" % [model_id, str(_sys.get_bay() != null), hidden.size(), longest / 1000.0])
	var drawn := await _draws()
	if insides != null:
		insides.call("set_enabled", false)
	var parts: Array[GeometryInstance3D] = []
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if g.is_visible_in_tree() and g.get_viewport() == get_viewport() and _tris(g) > 0:
			parts.append(g)
	var all := await _draws()
	print("[insides] a view from the front: %d draws, %d triangles; with the insides drawn %d and %d" % [drawn[0], drawn[1], all[0], all[1]])
	var seen := await _seen(parts)
	var wrong := 0
	var unseen_surfaces := 0
	var unseen_tris := 0
	for i in parts.size():
		var g := parts[i]
		var px := int(seen.get(i, 0))
		var hid := hidden.has(g)
		if px == 0:
			unseen_surfaces += _surfaces(g)
			unseen_tris += _tris(g)
		var most := int(_most.get(i, 0))
		if hid and most > MAX_SEEN:
			wrong += 1
		print("[insides] %s %7d px (%d in one)  %2d surf %6d tris  %s%s" % ["HID " if hid else "    ", px, most, _surfaces(g), _tris(g),
			str(get_path_to(g)).right(120), "   <-- %s %s" % ["SEEN" if most > MAX_SEEN else "a crack", _where.get(i, [])] if hid and most > NOTED else ""])
	print("[insides] never seen: %d surfaces, %d triangles. %d hidden parts were seen" % [unseen_surfaces, unseen_tris, wrong])
	get_tree().quit(1 if wrong > 0 else 0)


func _surfaces(g: GeometryInstance3D) -> int:
	return (g as MeshInstance3D).mesh.get_surface_count() if g is MeshInstance3D and (g as MeshInstance3D).mesh != null else 1


func _tris(g: GeometryInstance3D) -> int:
	if not g is MeshInstance3D:
		return 2 if g is Label3D or g is Sprite3D else (1 if g is MultiMeshInstance3D else 0)
	var m := (g as MeshInstance3D).mesh
	return int(m.get_faces().size() / 3.0) if m != null else 0


## [draw calls, primitives] of the picture from the front.
func _draws() -> Array:
	_cam.look_at_from_position(Vector3(0.6, 1.5, 2.2), Vector3(0, 0.8, 0))
	for i in 6:
		await RenderingServer.frame_post_draw
	return [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]


## Pixels of each part over every picture: { index: pixels }.
func _seen(parts: Array[GeometryInstance3D]) -> Dictionary:
	var shader := Shader.new()
	# Written as it is: the color's bytes are the part's number.
	shader.code = "shader_type spatial; render_mode unshaded, cull_disabled, fog_disabled; uniform vec3 id; void fragment() { ALBEDO = id; }"
	for i in parts.size():
		var m := ShaderMaterial.new()
		m.shader = shader
		var k := i + 1
		# sRGB values wide apart, given linear.
		m.set_shader_parameter("id", _linear(k))
		parts[i].material_override = m
		parts[i].material_overlay = null
	var out := {}
	var shot := 0
	for r: Array in [[1.1, 0.25], [1.1, 0.9], [1.1, 1.6], [2.2, 0.05], [2.2, 1.6], [1.5, 2.4]]:
		for a in 16:
			var ang := TAU * a / 16.0
			_cam.look_at_from_position(Vector3(sin(ang) * r[0], r[1], cos(ang) * r[0]), Vector3(0, clampf(r[1], 0.4, 1.2), 0))
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			if not _shots.is_empty():
				img.save_png("%s/insides_%02d.png" % [_shots, shot])
			shot += 1
			var d := img.get_data()
			var here := {}
			for p in range(0, d.size(), 3):
				var k := _number(d, p)
				if k > 0:
					here[k - 1] = int(here.get(k - 1, 0)) + 1
			for i: int in here:
				out[i] = int(out.get(i, 0)) + int(here[i])
				if int(here[i]) > int(_most.get(i, 0)):
					_most[i] = int(here[i])
					if int(here[i]) < 400:
						_where[i] = [shot - 1] + _spread(d, img.get_width(), i + 1)
	return out


func _number(d: PackedByteArray, p: int) -> int:
	return roundi(d[p] / 36.0) + 8 * roundi(d[p + 1] / 36.0) + 64 * roundi(d[p + 2] / 36.0)


## Where the pixels of part `k` lie: a crack is a line one or two wide.
func _spread(d: PackedByteArray, w: int, k: int) -> Array:
	var box := Rect2i()
	var rows := {}
	var cols := {}
	for p in range(0, d.size(), 3):
		if _number(d, p) == k:
			var at := Vector2i(int(p / 3.0) % w, int(p / 3.0 / w))
			box = Rect2i(at, Vector2i.ONE) if rows.is_empty() else box.merge(Rect2i(at, Vector2i.ONE))
			rows[at.y] = int(rows.get(at.y, 0)) + 1
			cols[at.x] = int(cols.get(at.x, 0)) + 1
	return [box, rows.values().max(), cols.values().max()]


func _linear(k: int) -> Vector3:
	var c := Color8((k % 8) * 36, (int(k / 8.0) % 8) * 36, (int(k / 64.0) % 8) * 36).srgb_to_linear()
	return Vector3(c.r, c.g, c.b)
