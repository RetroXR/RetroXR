## A Commodore unit's cable with a plug at BOTH ends (UnitLead `lead_sockets`): the
## serial-bus drives' 6-pin DIN and the A1000 keyboard's 4P4C. One unit and its computer a
## process; the cable's far end seated in the computer, its unit end seated in the unit's
## own socket, then pulled out and laid down, then put back. Windowed:
##
##   "$godot" --path RetroXR --resolution 960x540 res://DevTools/models/serial_cable_probe.tscn \
##       -- --unit=c1541 --out=<folder> [--no-mods] [--film]
##
## --unit: c1541 (on a C64), c128_1571, c128_1581, vic20_1541, amiga1000_keyboard (on an
## A1000). Writes scp_<unit>_<tag>_{seated,unplugged,overview}.png (tag "stand" with
## --no-mods, "mods" without), and with --film scp_<unit>_<tag>_film_NNN.png: the unit end
## drawn out of its socket, laid down, and pushed back in. Prints [scp] PASS/FAIL.
extends Node3D

const SYSTEM_SCENE := "res://Scenes/Objects/system.tscn"
const EXPANSION_SCENE := "res://Scenes/Objects/expansion.tscn"
const HOSTS := {"c1541": ["c64", ""], "c128_1571": ["commodore_c128", ""], "c128_1581": ["commodore_c128", ""],
	"vic20_1541": ["vic20", ""], "amiga1000_keyboard": ["amiga", "amiga1000_desktop"]}

var _failures: Array[String] = []
var _cam: Camera3D = null
var _out := ""
var _unit_id := "c1541"
var _tag := "mods"
var _frame := 0


func _ok(cond: bool, msg: String) -> void:
	print("[scp] %s  %s" % ["PASS" if cond else "FAIL", msg])
	if not cond:
		_failures.append(msg)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	get_tree().create_timer(200.0).timeout.connect(func() -> void:
		print("[scp] TIMEOUT")
		_finish())
	var film := false
	var before := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--unit="):
			_unit_id = a.substr(7)
		elif a == "--no-mods":
			_tag = "stand"
		elif a == "--film":
			film = true
		elif a == "--before":
			before = true
	await _frames(5)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	_stage()
	var host: Array = HOSTS.get(_unit_id, ["c64", ""])
	var sys := (load(SYSTEM_SCENE) as PackedScene).instantiate() as RetroSystem
	sys.systemid = str(host[0])
	if not str(host[1]).is_empty():
		sys.model_id = str(host[1])
	sys.freeze = true
	add_child(sys)
	sys.add_to_group("spawned")
	await _frames(30)
	var unit := (load(EXPANSION_SCENE) as PackedScene).instantiate() as RetroExpansion
	unit.expansion_id = _unit_id
	unit.freeze = true
	UnitLead.probe_hardwired = before
	# Behind the computer and to its right, its back toward -Z like the computer's.
	var s := ExpansionCatalog.size_of(_unit_id)
	unit.position = Vector3(0.42, s.y * 0.5, -0.05) if _unit_id != "amiga1000_keyboard" else Vector3(0.1, s.y * 0.5, 0.55)
	if _unit_id == "amiga1000_keyboard":
		# Turned round, its back away from the computer, so the camera sees its jack clear.
		unit.rotation.y = PI
	add_child(unit)
	unit.add_to_group("spawned")
	await _frames(30)
	var lead := unit.get_lead()
	if before:
		_tag += "_before"
		sys.build_lead_sockets()
		await _frames(3)
		sys.lead_socket(ExpansionCatalog.lead_connector_of(_unit_id)).pick_up_object(lead.plug)
		await _frames(30)
		var ex := lead.exit
		await _shoot("seated", ex.global_position - ex.global_basis.z * 0.22 + Vector3(0.10, 0.09, 0.0), ex.global_position, 30.0)
		_finish()
		return
	var own := unit.own_lead_sockets()
	_ok(lead != null and lead.detachable() and not own.is_empty(), "%s: its cord is a cable, %d socket(s) of its own" % [_unit_id, own.size()])
	if lead == null or own.is_empty():
		_finish()
		return
	sys.build_lead_sockets()
	await _frames(3)
	var far := sys.lead_socket(ExpansionCatalog.lead_connector_of(_unit_id))
	if far != null:
		far.pick_up_object(lead.plug)
	await _frames(30)
	_ok(lead.unit_plug.seated_port() == own[0] and unit.get_host() == sys, "%s: both ends in, joined to its computer" % _unit_id)
	var sock: Port = own[0]
	var out := sock.global_basis.z.normalized()
	var at := sock.global_position
	var eye := at + out * 0.22 + Vector3(0.10, 0.09, 0.0)
	await _shoot("seated", eye, at, 30.0)
	await _shoot("overview", unit.global_position + Vector3(0.55, 0.45, -0.75), (unit.global_position + sys.global_position) * 0.5, 45.0)

	# The unit end out: drawn back along the socket's axis, then laid on the floor.
	sock.drop_object()
	await _frames(2)
	var p := lead.unit_plug
	p.freeze = true
	var seat_xf := Transform3D(sock.global_basis * Basis(Vector3.UP, PI), at)
	var lie := Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, 0.0), Vector3(at.x + 0.03, 0.012, at.z + out.z * 0.10))
	lie.basis = Basis.looking_at(Vector3(out.x, 0.0, out.z) * -1.0, Vector3.UP)
	if film:
		for i in 24:
			p.global_transform = Transform3D(seat_xf.basis, at + out * (0.05 * float(i + 1) / 24.0))
			await _film(eye, at)
		var from := p.global_transform
		for i in 24:
			p.global_transform = from.interpolate_with(lie, float(i + 1) / 24.0)
			await _film(eye, at)
		for i in 12:
			await _film(eye, at)
	p.global_transform = lie
	await _frames(20)
	_ok(unit.get_host() == null, "%s: its end out of its own socket, parted" % _unit_id)
	await _shoot("unplugged", at + out * 0.30 + Vector3(0.12, 0.16, 0.0), at.lerp(lie.origin, 0.5), 34.0)
	if film:
		var from := p.global_transform
		var near := Transform3D(seat_xf.basis, at + out * 0.05)
		for i in 24:
			p.global_transform = from.interpolate_with(near, float(i + 1) / 24.0)
			await _film(eye, at)
		for i in 24:
			p.global_transform = Transform3D(seat_xf.basis, at + out * (0.05 * (1.0 - float(i + 1) / 24.0)))
			await _film(eye, at)
		sock.pick_up_object(p)
		for i in 18:
			await _film(eye, at)
		_ok(unit.get_host() == sys, "%s: pushed back in, joined again" % _unit_id)
	_finish()


func _stage() -> void:
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = BoxShape3D.new()
	(floor_shape.shape as BoxShape3D).size = Vector3(8.0, 0.2, 8.0)
	floor_shape.position = Vector3(0.0, -0.1, 0.0)
	floor_body.add_child(floor_shape)
	add_child(floor_body)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(20, 20)
	floor_mesh.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.36, 0.37, 0.39)
	mat.roughness = 0.9
	floor_mesh.material_override = mat
	add_child(floor_mesh)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.45, 0.47, 0.5)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.85, 0.9)
	env.environment.ambient_light_energy = 0.6
	add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-50.0, 200.0, 0.0)
	key.shadow_enabled = true
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25.0, 30.0, 0.0)
	fill.light_energy = 0.5
	add_child(fill)
	_cam = Camera3D.new()
	_cam.fov = 40.0
	_cam.near = 0.005
	add_child(_cam)
	_cam.make_current()


func _shoot(file: String, eye: Vector3, target: Vector3, fov := 40.0) -> void:
	if _out.is_empty():
		return
	_cam.fov = fov
	_cam.position = eye
	_cam.look_at(target)
	DirAccess.make_dir_recursive_absolute(_out)
	await _frames(30)
	await RenderingServer.frame_post_draw
	var path := _out.path_join("scp_%s_%s_%s.png" % [_unit_id, _tag, file])
	var err := get_viewport().get_texture().get_image().save_png(path)
	print("[scp] wrote %s (%s)" % [path, err])


func _film(eye: Vector3, target: Vector3) -> void:
	_cam.fov = 30.0
	_cam.position = eye
	_cam.look_at(target)
	await RenderingServer.frame_post_draw
	if _out.is_empty():
		return
	var path := _out.path_join("scp_%s_%s_film_%03d.png" % [_unit_id, _tag, _frame])
	get_viewport().get_texture().get_image().save_png(path)
	_frame += 1


func _finish() -> void:
	print("[scp] %s (%d failed)" % ["ALL CHECKS PASSED" if _failures.is_empty() else "FAILURES", _failures.size()])
	for f in _failures:
		print("[scp]   failed: %s" % f)
	get_tree().quit(0 if _failures.is_empty() else 1)
