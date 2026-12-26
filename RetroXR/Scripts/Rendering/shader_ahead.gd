## Compiles what a mesh made in code will be drawn with before it is drawn, on a worker (RenderingServer.mesh_prepare_materials,
## RetroXR's engine's; performance.md, "The freeze of ~1 s").
##
## A mesh built on a worker is not in the renderer when its maker returns: the calls that make it stand in the renderer's
## queue. Asked about there and then it was "Parameter mesh is null" and nothing compiled, or a mesh half made (2026-12-25).
## The queue runs in order, so a call put behind the mesh's own says when it is there, and only then is it asked about.
class_name ShaderAhead
extends RefCounted

const ROOM_WAIT_MSEC := 60000


static func available() -> bool:
	return ModelWarmer.loads_threaded() and RenderingServer.has_method(&"mesh_prepare_materials")


## Coroutine: wait for the room to have been drawn. Which pipelines are wanted (stereo, foveated, how many samples) is only
## known to the renderer once it has drawn that way.
static func room_drawn() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var asked := Time.get_ticks_msec()
	await tree.process_frame
	while not SceneManager.is_scene_content_ready(SceneManager.current_scene_id) \
			and Time.get_ticks_msec() - asked < ROOM_WAIT_MSEC:
		await tree.process_frame
	await tree.process_frame


## What `root` and all under it are drawn with, for compile(): the materials an object puts over its mesh's own, and those
## drawn after them (an overlay, a next pass).
static func looks_of(root: Node) -> Array:
	var looks := []
	var nodes: Array[Node] = [root]
	nodes.append_array(root.find_children("*", "GeometryInstance3D", true, false))
	for node: Node in nodes:
		var single := node as MeshInstance3D
		var many := node as MultiMeshInstance3D
		var mesh: Mesh = single.mesh if single != null else null
		if many != null and many.multimesh != null:
			mesh = many.multimesh.mesh
		if mesh == null:
			continue
		var drawn := node as GeometryInstance3D
		var worn := []
		for i in mesh.get_surface_count():
			var own := single.get_surface_override_material(i) if single != null else null
			if own == null:
				own = mesh.surface_get_material(i)
			worn.append(drawn.material_override if drawn.material_override != null else own)
		while worn.any(func(m: Material) -> bool: return m != null):
			looks.append([mesh, worn])
			worn = worn.map(func(m: Material) -> Material: return m.next_pass if m != null else null)
		if drawn.material_overlay != null:
			worn.fill(drawn.material_overlay)
			looks.append([mesh, worn])
	return looks


## Coroutine. `make` runs on a worker and returns [[mesh, material], ...], the material for the mesh's one surface or an
## array of one for each; both are held until every pair is compiled. Returns those pairs.
static func compile(make: Callable, what: String) -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	var state := {}
	var land := func(key: String, value: Variant) -> void: state[key] = value
	BackgroundTask.start(func() -> void:
		var pairs: Array = make.call()
		for pair: Array in pairs:
			(pair[0] as Mesh).get_rid()
			_rids(pair[1])    # makes the shaders, here and not on the renderer's thread
		land.call_deferred("pairs", pairs)
		RenderingServer.call_on_render_thread(func() -> void: land.call_deferred("there", true)), true, what)
	while not state.has("there"):
		await tree.process_frame
	var pairs: Array = state["pairs"]
	if RenderingServer.has_method(&"mesh_prepare_materials"):
		BackgroundTask.start(func() -> void:
			prepare(pairs.map(func(pair: Array) -> Array: return [(pair[0] as Mesh).get_rid(), _rids(pair[1])]))
			land.call_deferred("done", true), true, what + " shaders")
		while not state.has("done"):
			await tree.process_frame
	return pairs


## Compile [[mesh RID, material RIDs], ...] and wait for it: on a WORKER only. One call for all of them, because each call
## waits until the renderer has caught up, which can be most of a frame; an engine from before 2026-12-25 has only the
## call for one mesh, which did not wait (and could crash on a mesh the room was using).
static func prepare(pairs: Array) -> void:
	if pairs.is_empty():
		return
	if RenderingServer.has_method(&"meshes_prepare_materials"):
		RenderingServer.call(&"meshes_prepare_materials",
			pairs.map(func(pair: Array) -> RID: return pair[0]), pairs.map(func(pair: Array) -> Array: return pair[1]))
	elif RenderingServer.has_method(&"mesh_prepare_materials"):
		for pair: Array in pairs:
			RenderingServer.call(&"mesh_prepare_materials", pair[0], pair[1])


static func _rids(worn: Variant) -> Array:
	var materials: Array = worn if worn is Array else [worn]
	return materials.map(func(m: Material) -> RID: return m.get_rid() if m != null else RID())
