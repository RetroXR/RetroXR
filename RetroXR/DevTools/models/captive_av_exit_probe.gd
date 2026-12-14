extends Node3D
## Where a console's OWN A/V cable leaves it, and which way: the Atari 5200 4-port's fixed
## RF / power cable (a CaptiveRfLead seated in its hidden RfOut, xenu.a5200) and the Atari
## Jaguar's AV lead off its rear edge connector (CableAttachPoint, xenu.jaguar). Each console
## stands where it spawns, on a floor, its cord left to settle; the probe prints the exit node's
## global position and basis and the rope's first points, and checks by SIGN, in the console's
## own frame, that the cord leaves from the rear (the exit's local z behind the middle) and
## heads out of the BACK (the exit axis along the console's -Z, and the rope 10 cm on behind
## the rear face). Then it photographs each console from above, behind, both sides and below.
##
## Needs the installed packs (xenu.a5200, xenu.jaguar); windowed only:
##
##     godot --path RetroXR res://DevTools/models/captive_av_exit_probe.tscn --resolution 640x480 --position 20,20 -- --out=<dir> [--only=a5200|jaguar] [--tag=<prefix>]

const SYSTEM := preload("res://Scenes/Objects/system.tscn")

var _vp: SubViewport
var _cam: Camera3D
var _out := "user://captive_av_exit_probe"
var _only := ""
var _tag := "exit"
var _fails := 0


func _ready() -> void:
	get_tree().create_timer(240.0).timeout.connect(func(): print("[cordexit] timeout"); get_tree().quit(1))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--only="):
			_only = a.substr(7)
		elif a.begins_with("--tag="):
			_tag = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	_stage()
	await _frames(5)
	if _only.is_empty() or _only == "a5200":
		await _console("a5200", "atari5200", "xenu.a5200:4port", "RfOut")
	if _only.is_empty() or _only == "jaguar":
		await _console("jaguar", "atarijaguar", "xenu.jaguar:j8001", "CableAttachPoint")
	print("[cordexit] ---- %d failed ----" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)


func _console(tag: String, systemid: String, model_id: String, exit_name: String) -> void:
	var sys := SYSTEM.instantiate() as RetroSystem
	sys.systemid = systemid
	sys.model_id = model_id
	sys.freeze = true
	add_child(sys)
	sys.add_to_group("spawned")
	await _frames(30)
	print("[cordexit] %s wears %s" % [systemid, sys.model_id])
	if sys.model_id != model_id:
		_check(false, "%s: the mod's model is on (is %s installed?)" % [tag, model_id.get_slice(":", 0)])
		await _clear()
		return
	var exit := sys.find_child(exit_name, true, false) as Node3D
	if exit == null:
		_check(false, "%s: the console has %s" % [tag, exit_name])
		await _clear()
		return
	# The cord's anchor: the lead's console plug seated in RfOut (the 5200), else the attach
	# point itself (the Jaguar's lead hangs straight off it).
	var anchor := exit
	if exit is XRToolsSnapZone and (exit as XRToolsSnapZone).picked_up_object != null:
		anchor = (exit as XRToolsSnapZone).picked_up_object
	# Let the cord settle on the floor.
	await _frames(240)
	var inv := sys.global_transform.affine_inverse()
	var half := _rear(sys)
	var at := inv * anchor.global_position
	var way := (inv.basis * -anchor.global_basis.z).normalized()
	print("[cordexit] %s: %s at %s (console frame, mm %s), basis x %s y %s z %s" % [tag, anchor.name,
		anchor.global_position, at * 1000.0, anchor.global_basis.x, anchor.global_basis.y, anchor.global_basis.z])
	print("[cordexit] %s: the cord leaves along %s in the console's frame; the shell's rear face is %.1f mm behind its middle" % [tag, way, half * 1000.0])
	# Every cord in the room, so a second one (a power lead, a fray) is named too.
	for n in _all(get_tree().root):
		if n.get_class() != "VerletRope":
			continue
		var ps: PackedVector3Array = n.call("get_points")
		if ps.is_empty():
			continue
		var sn: Node = n.get("start_node")
		var en: Node = n.get("end_node")
		print("[cordexit] %s: cord %s (%d points) from %s [%s] to %s [%s]" % [tag, n.get_path(), ps.size(),
			Vector3i(inv * ps[0] * 1000.0), sn.name if sn != null else "-",
			Vector3i(inv * ps[ps.size() - 1] * 1000.0), en.name if en != null else "-"])
	var rope := _rope_at(anchor)
	var behind := false
	if rope != null:
		var pts: PackedVector3Array = rope.call("get_points")
		var near_start := pts[0].distance_to(anchor.global_position) < pts[pts.size() - 1].distance_to(anchor.global_position)
		var ordered: Array = []
		for i in pts.size():
			ordered.append(inv * pts[i if near_start else pts.size() - 1 - i])
		# The rope's first points must be clear of the console's body: one anchored inside
		# it is pushed out wherever is nearest, which on the 5200 was up through the top.
		var buried := 0
		for i in mini(4, ordered.size()):
			if _inside_body(sys, sys.global_transform * (ordered[i] as Vector3)):
				buried += 1
		_check(buried == 0, "%s: the cord's first four points are outside the console's body (%d inside)" % [tag, buried])
		var line := ""
		for i in mini(8, ordered.size()):
			line += " %s" % Vector3i((ordered[i] as Vector3) * 1000.0)
		print("[cordexit] %s: rope %s, first points (mm, console frame):%s" % [tag, rope.name, line])
		# 10 cm along the cord from the console end.
		var run := 0.0
		for i in range(1, ordered.size()):
			run += (ordered[i] as Vector3).distance_to(ordered[i - 1])
			if run >= 0.10:
				var p: Vector3 = ordered[i]
				print("[cordexit] %s: 10 cm along the cord it is at %s mm" % [tag, Vector3i(p * 1000.0)])
				behind = p.z < -half
				break
	else:
		print("[cordexit] %s: no rope found at the anchor" % tag)
	_check(at.z < 0.0, "%s: the cord leaves from the rear half (z %.1f mm)" % [tag, at.z * 1000.0])
	_check(way.z < -0.7, "%s: the cord's exit axis points out of the back (%s)" % [tag, way])
	_check(behind, "%s: 10 cm along, the cord is behind the console's rear face" % tag)
	await _shots(tag, sys)
	await _clear()


## How far behind the console's middle its shell's rear face is: the deepest -z of the
## shell's meshes, in the console's frame, as a positive distance.
func _rear(sys: RetroSystem) -> float:
	var inv := sys.global_transform.affine_inverse()
	var shell := sys.find_child("Shell", true, false) as Node3D
	var lo := 0.0
	for m in (shell.find_children("*", "MeshInstance3D", true, false) if shell != null else []):
		var mi := m as MeshInstance3D
		if not mi.is_visible_in_tree():
			continue
		var box := inv * mi.global_transform * mi.get_aabb()
		lo = minf(lo, box.position.z)
	return -lo if lo < 0.0 else 0.15


## Whether `p` (world) is inside one of the console's own collision shapes.
func _inside_body(sys: RetroSystem, p: Vector3) -> bool:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = p
	q.collision_mask = 0xFFFFFFFF
	for hit in get_world_3d().direct_space_state.intersect_point(q, 16):
		if hit.collider == sys:
			return true
	return false


## The rope with an end on `anchor` (or on a node under it).
func _rope_at(anchor: Node3D) -> Node3D:
	var best: Node3D = null
	var best_d := 0.05
	for n in _all(get_tree().root):
		if n.get_class() != "VerletRope":
			continue
		var pts: PackedVector3Array = n.call("get_points")
		if pts.is_empty():
			continue
		for p in [pts[0], pts[pts.size() - 1]]:
			var d: float = (p as Vector3).distance_to(anchor.global_position)
			if d < best_d:
				best_d = d
				best = n
	return best


func _all(n: Node) -> Array:
	var out: Array = [n]
	for c in n.get_children():
		out.append_array(_all(c))
	return out


func _shots(tag: String, sys: RetroSystem) -> void:
	var c := sys.global_position + Vector3(0, 0.05, 0)
	var views := {
		"above": [c + Vector3(0.001, 1.6, 0.0), c],
		"behind": [c + Vector3(0.0, 0.35, -0.9), c],
		"left": [c + Vector3(-0.9, 0.35, -0.1), c],
		"right": [c + Vector3(0.9, 0.35, -0.1), c],
		"below": [c + Vector3(0.0, -0.8, -0.05), c],
		"back_close": [c + Vector3(0.12, 0.18, -0.45), c + Vector3(0.05, -0.02, -0.12)],
	}
	# The underside is in the console's own shadow: a lamp under the floor for that view.
	var under := OmniLight3D.new()
	under.omni_range = 3.0
	under.light_energy = 0.0
	add_child(under)
	under.global_position = c + Vector3(0.1, -0.6, -0.3)
	for k: String in views:
		var v: Array = views[k]
		under.light_energy = 3.0 if k == "below" else 0.0
		_cam.look_at_from_position(v[0], v[1], Vector3.UP if k != "above" and k != "below" else Vector3.FORWARD)
		await _shot("%s_%s_%s" % [_tag, tag, k])


func _clear() -> void:
	for n in get_tree().get_nodes_in_group("spawned"):
		n.queue_free()
	await _frames(6)


func _stage() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.3, 0.31, 0.33)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.62)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, -30, 0)
	sun.light_energy = 1.8
	sun.shadow_enabled = true
	add_child(sun)
	# The floor: a body the cord rests on, drawn from above only (the plane is one-sided),
	# so the view from below sees the console's underside through it.
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	var fcol := CollisionShape3D.new()
	fcol.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(fcol)
	var fmesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(6, 6)
	fmesh.mesh = plane
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.85, 0.82, 0.74)
	fmesh.material_override = fmat
	floor_body.add_child(fmesh)
	add_child(floor_body)
	_vp = SubViewport.new()
	_vp.size = Vector2i(640, 480)
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	_cam = Camera3D.new()
	_cam.fov = 40
	_cam.near = 0.005
	_vp.add_child(_cam)


func _check(ok: bool, what: String) -> void:
	print("[cordexit] %s %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _frames(k: int) -> void:
	for i in k:
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	await _frames(8)
	var path := _out.path_join(shot_name + ".png")
	_vp.get_texture().get_image().save_png(path)
	print("[cordexit] wrote ", path)
