## Compiles what the outlines are drawn with (PickableHighlight, WidgetOutline) on a worker once the room is up, before
## anything is aimed at.
##
## An outline overlay is made the first time it shows, and its shaders were compiled then, with the frame waiting: 252 ms of
## it on a Quest 3 after an install (2026-12-25), 20 pipelines for one cabinet. All outlines share the same few shaders, and
## a pipeline is made for a shader and a VERTEX LAYOUT, not for a mesh. These shaders read the position and the normal, and
## the engine lays those out two ways only (LAYOUTS), so two quads stand for every mesh there is.
class_name OutlineShaders
extends RefCounted

## Compressed or not: the two ways the engine lays out a position and a normal
## (MeshStorage::_mesh_surface_generate_vertex_format). A third, normals without tangents, is never met: the engine adds
## tangents to any surface that has normals.
const LAYOUTS: Array[bool] = [false, true]
const ROOM_WAIT_MSEC := 60000

static var _asked := false
static var _ready := false


## Asked by every outline as it is made; the first one starts it.
static func prepare() -> void:
	if _asked or not ShaderAhead.available():
		return
	_asked = true
	_compile()


static func is_ready() -> bool:
	return _ready


## Coroutine. Not before the room shows: which pipelines are wanted (stereo, foveated, how many samples) is only known to
## the renderer once it has drawn that way.
static func _compile() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var asked := Time.get_ticks_msec()
	await tree.process_frame
	while not SceneManager.is_scene_content_ready(SceneManager.current_scene_id) \
			and Time.get_ticks_msec() - asked < ROOM_WAIT_MSEC:
		await tree.process_frame
	await tree.process_frame
	var shaders := PickableHighlight.shaders_drawn()
	var began := Time.get_ticks_msec()
	await ShaderAhead.compile(func() -> Array:
		var pairs := []
		for compressed in LAYOUTS:
			var mesh := quad(compressed)
			for shader in shaders:
				var mat := ShaderMaterial.new()
				mat.shader = shader
				pairs.append([mesh, mat])
		return pairs, "outline")
	_ready = true
	print("[Highlight] the outline's %d shaders compiled for %d vertex layouts in %d ms, off the main thread" % [
		shaders.size(), LAYOUTS.size(), Time.get_ticks_msec() - began])


## A quad laid out as LAYOUTS has it. Its caller holds it for as long as its RID is used.
static func quad(compressed: bool) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3(0.01, 0, 0), Vector3(0.01, 0.01, 0), Vector3(0, 0.01, 0)])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
		Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES if compressed else 0)
	return mesh


## Which of LAYOUTS a surface of this format is drawn as, or -1: a shape the two do not stand for (no normals, 2D
## vertices, or skinned and compressed, which the engine unpacks).
static func layout_of(format: int) -> int:
	if not (format & Mesh.ARRAY_FORMAT_NORMAL) or not (format & Mesh.ARRAY_FORMAT_TANGENT) \
			or format & Mesh.ARRAY_FLAG_USE_2D_VERTICES:
		return -1
	if not (format & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES):
		return 0
	return -1 if format & Mesh.ARRAY_FORMAT_BONES else 1
