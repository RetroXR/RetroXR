## Compiles what a mesh made in code will be drawn with before it is drawn, on a worker (RenderingServer.mesh_prepare_materials,
## RetroXR's engine's; performance.md, "The freeze of ~1 s").
##
## A mesh built on a worker is not in the renderer when its maker returns: the calls that make it stand in the renderer's
## queue. Asked about there and then it was "Parameter mesh is null" and nothing compiled, or a mesh half made (2026-12-25).
## The queue runs in order, so a call put behind the mesh's own says when it is there, and only then is it asked about.
class_name ShaderAhead
extends RefCounted


static func available() -> bool:
	return ModelWarmer.loads_threaded() and RenderingServer.has_method(&"mesh_prepare_materials")


## Coroutine. `make` runs on a worker and returns [[mesh, material], ...], the material for the mesh's one surface; both
## are held until every pair is compiled. Returns those pairs.
static func compile(make: Callable, what: String) -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	var state := {}
	var land := func(key: String, value: Variant) -> void: state[key] = value
	BackgroundTask.start(func() -> void:
		var pairs: Array = make.call()
		for pair: Array in pairs:
			(pair[0] as Mesh).get_rid()
			(pair[1] as Material).get_rid()    # makes its shader, here and not on the renderer's thread
		land.call_deferred("pairs", pairs)
		RenderingServer.call_on_render_thread(func() -> void: land.call_deferred("there", true)), true, what)
	while not state.has("there"):
		await tree.process_frame
	var pairs: Array = state["pairs"]
	if RenderingServer.has_method(&"mesh_prepare_materials"):
		BackgroundTask.start(func() -> void:
			for pair: Array in pairs:
				RenderingServer.call(&"mesh_prepare_materials", (pair[0] as Mesh).get_rid(), [(pair[1] as Material).get_rid()])
			land.call_deferred("done", true), true, what + " shaders")
		while not state.has("done"):
			await tree.process_frame
	return pairs
