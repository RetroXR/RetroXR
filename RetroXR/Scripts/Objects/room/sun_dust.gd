## Dust floating in the sunlight that comes through a window.
##
## One mesh, one additive draw: the specks drift, turn and are lit in sun_dust.gdshader, so nothing here runs per
## frame. A speck shows only where the sun reaches it, through what the blinds leave open, which is what draws the
## beam without a slab of haze over half the view (fill a Quest cannot afford).
##
## It hears the blinds' `daylight_changed`, which covers their height, their tilt and the time of day (TimeOfDay
## goes through them), and is hidden when there is no sun to show it. Cosmetic and local: never saved or sent.
class_name SunDust
extends Node3D

const SHADER: Shader = preload("res://Shaders/sun_dust.gdshader")

## The blinds' sun energy at which the dust is gone (blue hour) and at which it is at full strength (the authored
## dusk). The spot stays on at night as the moon patch, and moonlit dust is not seen.
const ENERGY_NONE := 1.6
const ENERGY_FULL := 3.6

@export var sun_path: NodePath
@export var blinds_path: NodePath

## The air the dust floats in, in this node's space: the beam from the window to the floor.
@export var box := AABB(Vector3(-2.5, 0.02, -2.08), Vector3(2.5, 2.05, 3.9))
## The window's hole on the plane z = `window_z`, in this node's space.
@export var opening := Rect2(-1.61, 0.87, 1.42, 1.13)
@export var window_z := -2.2
@export var count: int = 600
@export var strength: float = 1.8

var _sun: SpotLight3D = null
var _blinds: WindowBlinds = null
var _mesh: MeshInstance3D = null
var _mat: ShaderMaterial = null


func _ready() -> void:
	_sun = get_node_or_null(sun_path) as SpotLight3D
	_blinds = get_node_or_null(blinds_path) as WindowBlinds
	if _sun == null or _blinds == null:
		push_warning("[SunDust] no sun (%s) or no blinds (%s): no dust" % [sun_path, blinds_path])
		return
	_build()
	_blinds.daylight_changed.connect(refresh)
	refresh()
	print("[SunDust] %d specks, shown %s" % [count, _mesh.visible])


func _build() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("box_min", box.position)
	_mat.set_shader_parameter("box_size", box.size)
	_mat.set_shader_parameter("opening", Vector4(opening.position.x, opening.position.y, opening.end.x, opening.end.y))
	_mat.set_shader_parameter("window_z", window_z)
	_mesh = MeshInstance3D.new()
	_mesh.name = "Specks"
	_mesh.mesh = _specks()
	_mesh.material_override = _mat
	_mesh.custom_aabb = box
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_mesh.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_mesh)


## Four corners a speck, all at its place: the shader opens the quad. UV is the corner, UV2 two random numbers.
func _specks() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1995
	var verts := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in count:
		var at := box.position + box.size * Vector3(rng.randf(), rng.randf(), rng.randf())
		var luck := Vector2(rng.randf(), rng.randf())
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			verts.append(at)
			uv.append(c)
			uv2.append(luck)
		for k: int in [0, 1, 2, 0, 2, 3]:
			idx.append(i * 4 + k)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Take the sun and the blinds as they stand now.
func refresh() -> void:
	if _mat == null:
		return
	var to_local := global_transform.affine_inverse()
	var sun := to_local * _sun.global_transform
	var gain := maxf((_blinds.sun_energy - ENERGY_NONE) / (ENERGY_FULL - ENERGY_NONE), 0.0)
	var bare_y := (to_local * _blinds.bottom_position()).y
	var leak := _blinds.slat_leak()
	var color := _sun.light_color.srgb_to_linear()
	_mat.set_shader_parameter("sun_pos", sun.origin)
	_mat.set_shader_parameter("sun_dir", -sun.basis.z.normalized())
	_mat.set_shader_parameter("cone_tan", tan(deg_to_rad(_sun.spot_angle)))
	_mat.set_shader_parameter("bare_y", bare_y)
	_mat.set_shader_parameter("leak", leak)
	_mat.set_shader_parameter("light", Vector3(color.r, color.g, color.b) * gain * strength)
	# hidden costs nothing at all; a speck collapsed to a point still costs its vertices
	var lit := gain > 0.01 and (bare_y > opening.position.y + 0.02 or leak > 0.02)
	if lit != _mesh.visible:
		_mesh.visible = lit
		print("[SunDust] %s: sun %.2f, blind down to %.2f, leak %.2f" % ["shown" if lit else "hidden",
			_blinds.sun_energy, bare_y, leak])
