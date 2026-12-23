## SunDust self-tests: the bedroom's own sun, blinds and dust, lifted out of BedroomScene (the whole room hangs a
## headless run), so what is checked is what the scene wires together. How it looks is
## DevTools/models/bedroom_probe `--stills=dust,dust_side --clip=N`.
##
##     "$godot" --headless --path RetroXR res://Tests/sun_dust_tests.tscn
##
## Exits 0 when everything passes, 1 otherwise.
extends "res://Tests/test_suite.gd"

var _sun: SpotLight3D
var _blinds: WindowBlinds
var _dust: SunDust


func _ready() -> void:
	suite_tag = "sun_dust"
	var room := (load("res://Scenes/BedroomScene.tscn") as PackedScene).instantiate()
	var at := Node3D.new()
	at.name = "Room"
	var furniture := Node3D.new()
	furniture.name = "Furniture"
	at.add_child(furniture)
	_sun = room.get_node("WindowSun") as SpotLight3D
	_blinds = room.get_node("Furniture/Blinds") as WindowBlinds
	_dust = room.get_node_or_null("SunDust") as SunDust
	_ok(_dust != null, "scene/the bedroom has its dust")
	if _dust == null:
		_finish()
		return
	for pair: Array in [[_blinds, furniture], [_sun, at], [_dust, at]]:
		var n := pair[0] as Node
		n.owner = null
		n.get_parent().remove_child(n)
		(pair[1] as Node).add_child(n)
	room.free()
	add_child(at)
	_mesh_cases()
	_beam_cases()
	_light_cases()
	_finish()


func _finish() -> void:
	print("[%s] RESULT %d passed, %d failed: %s" % [suite_tag, _pass_count, _fail_count, "PASS" if _fail_count == 0 else "FAIL"])
	get_tree().quit(0 if _fail_count == 0 else 1)


func _param(key: String) -> Variant:
	return (_specks().material_override as ShaderMaterial).get_shader_parameter(key)


func _specks() -> MeshInstance3D:
	return _dust.get_node("Specks") as MeshInstance3D


## The whole of it is one draw with nothing on the CPU: that is what a Quest can afford.
func _mesh_cases() -> void:
	_eq(_dust.find_children("*", "GeometryInstance3D", true, false).size(), 1, "mesh/one mesh")
	_eq(_specks().mesh.get_surface_count(), 1, "mesh/one surface, so one draw")
	var verts: PackedVector3Array = _specks().mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	_eq(verts.size(), _dust.count * 4, "mesh/four corners a speck")
	var out := 0
	for v in verts:
		if not _dust.box.grow(0.001).has_point(v):
			out += 1
	_eq(out, 0, "mesh/every speck starts in its box")
	_eq(_specks().cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "mesh/casts nothing")
	_ok(not _dust.is_processing() and not _dust.is_physics_processing(), "mesh/nothing runs per frame")


## The shader lights a speck on a line from the sun through the window: those numbers must be this room's.
func _beam_cases() -> void:
	var from := _param("sun_pos") as Vector3
	var dir := _param("sun_dir") as Vector3
	_ok(from.is_equal_approx(_sun.global_position), "beam/starts at the sun", str(from))
	_ok(dir.is_equal_approx(-_sun.global_basis.z.normalized()), "beam/goes the way the sun shines", str(dir))
	var hole := from + dir * ((_dust.window_z - from.z) / dir.z)
	_ok(_dust.opening.has_point(Vector2(hole.x, hole.y)), "beam/comes through the window", str(hole))
	var spot := from + dir * (from.y / -dir.y)
	_ok(_dust.box.grow(0.05).has_point(spot), "beam/reaches the floor inside the box", str(spot))
	var middle := _dust.opening.get_center().x
	_ok(absf(middle - _blinds.global_position.x) < 0.03, "beam/the hole is behind the blinds", str(middle))


func _light_cases() -> void:
	_blinds.apply_state(0.0, 0.0)
	_day(4.2, Color(1.0, 0.9, 0.74))
	_ok(_specks().visible, "light/shown in the afternoon")
	var noon := _param("light") as Vector3
	_ok(noon.x > noon.z and noon.z > 0.0, "light/takes the sun's color", str(noon))
	var raised := float(_param("bare_y"))
	_day(3.0, Color(1.0, 0.9, 0.74))
	_ok((_param("light") as Vector3).x < noon.x, "light/weaker with a weaker sun")

	_blinds.apply_state(0.5, 0.0)
	var half := float(_param("bare_y"))
	_ok(half < raised - 0.2, "light/the beam shortens as the blinds come down", "%.2f -> %.2f" % [raised, half])
	_blinds.apply_state(1.0, 0.0)
	_ok(_specks().visible and float(_param("leak")) > 0.2, "light/level slats still let some through")
	_blinds.apply_state(1.0, 1.0)
	_ok(not _specks().visible, "light/hidden behind shut blinds", "leak %.3f" % float(_param("leak")))
	_blinds.apply_state(0.5, 1.0)
	_ok(_specks().visible, "light/shown under half-lowered shut blinds")

	_blinds.apply_state(0.0, 0.0)
	_day(0.5, Color(0.6, 0.7, 1.0))
	_ok(not _specks().visible, "light/hidden at night, by the moon patch")
	_day(3.6, Color(1.0, 0.83, 0.62))
	_ok(_specks().visible, "light/back at the authored dusk")


## The time of day as TimeOfDay hands it over: the color first, then the energies through the blinds.
func _day(energy: float, color: Color) -> void:
	_sun.light_color = color
	_blinds.set_daylight_base(energy, 0.2, 0.05, 0.3, 0.1)
