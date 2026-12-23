## MeshArraysCache — a mesh's geometry without a GPU read back, after the first time ever.
##
## Godot keeps no CPU copy of a mesh: surface_get_arrays(), get_faces(), create_trimesh_shape() and
## create_convex_shape() all read it back from the GPU, and RenderingDevice.buffer_get_data waits out every frame in
## flight to do it — 11-12 ms a surface on the desktop, 17 ms on a Quest 3 (Starlight Arcade, 2026-11-18;
## performance.md "Mesh reads"). Mesh.get_faces() keeps its triangles for the session only, so every launch paid
## again for every button cap, cover and tray a room's objects read.
##
## Here a surface is read back ONCE: kept in memory while the mesh lives, and on disk under a key that needs no GPU
## (_disk_key), so every later launch reads it from the file. ShadowMerge's proxies and the objects' own
## geometry (footprints, cover extents, tray shapes) share it. Meshes made at run time have no key and are read back
## every launch, as before (memory only).
class_name MeshArraysCache
extends RefCounted

## Where surfaces are kept. The folder ShadowMerge used, so caches it already wrote stay good.
static var cache_dir := "user://shadow_merge_cache"
## Where surfaces came from: read back from the GPU, from the disk cache, written to it.
static var counts := {"readbacks": 0, "disk_hits": 0, "disk_writes": 0}

## "mesh id:surface" -> [WeakRef mesh, PackedVector3Array verts, PackedVector3Array normals, PackedInt32Array indices]
## and, once asked for, [4] the float index triples (`triangles`).
static var _arrays: Dictionary = {}
## "mesh id:tag" -> [WeakRef mesh, what was worked out] (`answer`).
static var _answers: Dictionary = {}
## mesh id -> [WeakRef mesh, the shape every caller shares] (`hull_shape`, `trimesh_shape`; `drop_shapes`).
static var _hulls: Dictionary = {}
static var _exact_hulls: Dictionary = {}
static var _trimeshes: Dictionary = {}
## mesh id -> TriangleMesh, while a frame asks rays of it (`ray`).
static var _ray_trees: Dictionary = {}
static var _build_key := ""


## One surface's positions, normals and indices: from memory, the disk, or (only then) the GPU.
static func surface(mesh: Mesh, s: int) -> Array:
	var hit := known(mesh, s)
	return hit if not hit.is_empty() else read_back(mesh, s)


## The surface's positions.
static func vertices(mesh: Mesh, s: int) -> PackedVector3Array:
	return surface(mesh, s)[1]


## The surface's triangles as FLOAT index triples (one Vector3 a triangle), so a merge can add a vertex offset to
## every index natively (`Transform3D(Basis.IDENTITY, Vector3(o, o, o)) * triangles`) and turn the result back with
## `ints_of`. The same rebase as a GDScript loop cost ~0.3 us an index: 250 ms for a big console's 810k (ShadowMerge,
## 2026-12-05). Exact while every index stays under 2^24. Empty for a surface that is not whole triangles.
static func triangles(mesh: Mesh, s: int) -> PackedVector3Array:
	var arr := surface(mesh, s)
	if arr.size() > 4:
		return arr[4]
	var indices: PackedInt32Array = arr[3]
	var out := PackedVector3Array()
	if indices.size() % 3 == 0:
		out = PackedFloat32Array(Array(indices)).to_byte_array().to_vector3_array()
	else:
		push_warning("[MeshArraysCache] %s surface %d: %d indices are not whole triangles" % [mesh.resource_path, s, indices.size()])
	arr.append(out)
	return out


## Float index triples (`triangles`) back to the indices a mesh takes, natively.
static func ints_of(tris: PackedVector3Array) -> PackedInt32Array:
	return PackedInt32Array(Array(tris.to_byte_array().to_float32_array()))


## A value worked out from every surface of `mesh` (the outline's smoothed normals), kept on disk beside the
## surfaces under `tag`, so it is worked out once per model and not once per launch. Null when none is kept, or the
## mesh cannot be named across launches (_disk_key).
static func derived(mesh: Mesh, tag: String) -> Variant:
	var key := _derived_key(mesh, tag)
	if key.is_empty():
		return null
	var f := FileAccess.open(_disk_file(key), FileAccess.READ)
	if f == null:
		return null
	var stored: Variant = f.get_var()
	f.close()
	if not (stored is Array) or (stored as Array).size() != 2 or not (stored[0] is String) or stored[0] != key:
		return null
	counts["disk_hits"] += 1
	return stored[1]


## Keep `value` (worked out from `mesh`) on disk under `tag`, for `derived`.
static func keep_derived(mesh: Mesh, tag: String, value: Variant) -> void:
	var key := _derived_key(mesh, tag)
	if key.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(cache_dir)
	var f := FileAccess.open(_disk_file(key), FileAccess.WRITE)
	if f == null:
		push_warning("[MeshArraysCache] cannot write %s (%s)" % [_disk_file(key), error_string(FileAccess.get_open_error())])
		return
	f.store_var([key, value])
	f.close()
	counts["disk_writes"] += 1


static func _derived_key(mesh: Mesh, tag: String) -> String:
	if mesh == null:
		return ""
	var parts := PackedStringArray([tag])
	for s in mesh.get_surface_count():
		var k := _disk_key(mesh, s)
		if k.is_empty():
			return ""
		parts.append(k)
	return "\n".join(parts)


## What Mesh.get_faces() gives — every triangle of every triangle surface, three positions each — from the cache.
static func faces(mesh: Mesh) -> PackedVector3Array:
	var out := PackedVector3Array()
	if mesh == null:
		return out
	for s in mesh.get_surface_count():
		# Lines and points have no faces (a primitive mesh is triangles throughout).
		if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var arr := surface(mesh, s)
		var verts: PackedVector3Array = arr[1]
		var indices: PackedInt32Array = arr[3]
		var at := out.size()
		out.resize(at + indices.size())
		for k in indices.size():
			out[at + k] = verts[indices[k]]
	return out


## A trimesh collision shape of the mesh, as Mesh.create_trimesh_shape() makes, from the cache. ONE shape for every
## caller: a remote has 26 keys and a deck a dozen, and each spawn built the physics engine's tree for all of them
## again. Never change it (its margin, its backface_collision): a caller that must takes a duplicate().
static func trimesh_shape(mesh: Mesh) -> ConcavePolygonShape3D:
	var have := _shape_of(_trimeshes, mesh)
	if have != null:
		return have as ConcavePolygonShape3D
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces(mesh))
	_keep_shape(_trimeshes, mesh, shape)
	return shape


## The hull Mesh.create_convex_shape(true, `simplify`) gives. Working one out reads the mesh back and, simplified, is a
## convex decomposition of the whole part, 11 ms on a desktop: every console and remote with a lid did it again on each
## spawn for a lid that never changes (cover_slots.wear). Its points are kept on disk; shared, as `trimesh_shape` is.
static func hull_shape(mesh: Mesh, simplify: bool) -> ConvexPolygonShape3D:
	if mesh == null:
		return null
	var into := _hulls if simplify else _exact_hulls
	var have := _shape_of(into, mesh)
	if have != null:
		return have as ConvexPolygonShape3D
	var points: Variant = answer(mesh, "simple_hull" if simplify else "exact_hull", func() -> Variant:
		var made := mesh.create_convex_shape(true, simplify)
		return made.points if made != null else null)
	if not points is PackedVector3Array:
		return null
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	_keep_shape(into, mesh, shape)
	return shape


## What `work` makes of a mesh: worked out once, then kept in memory and on disk under `tag`. For what a script asks of
## a mesh that never changes (its extent, a hull, a key's outline): GDScript over every vertex, on every spawn, was
## 6-15 ms of a desktop frame for one console and some five times that on a Quest 3 (2026-12-22). `tag` must name all
## the answer depends on besides the mesh. The answer is shared: a caller does not change an array it is given.
static func answer(mesh: Mesh, tag: String, work: Callable) -> Variant:
	var key := "%d:%s" % [mesh.get_instance_id(), tag]
	var hit: Array = _answers.get(key, [])
	if not hit.is_empty() and (hit[0] as WeakRef).get_ref() == mesh:
		return hit[1]
	var got: Variant = derived(mesh, tag)
	if got == null:
		got = work.call()
		if got == null:
			return null
		keep_derived(mesh, tag, got)
	_remember(_answers, key, mesh, got, 4096)
	return got


## The box round a mesh's own points once `xf` has placed them, tight (`xf * mesh.get_aabb()` boxes the box's corners).
## {} positions in, an empty box out.
static func bounds(mesh: Mesh, xf: Transform3D) -> AABB:
	if mesh == null:
		return AABB()
	# Two copies are placed alike but for the last bits of a float: ask both as one. A power of two for the step, so
	# that the step itself does not differ.
	var most := maxf(xf.basis.x.abs()[xf.basis.x.abs().max_axis_index()], maxf(
		xf.basis.y.abs()[xf.basis.y.abs().max_axis_index()], xf.basis.z.abs()[xf.basis.z.abs().max_axis_index()]))
	var step := pow(2.0, roundf(log(maxf(most, 1e-9)) / log(2.0)) - 20.0)
	var at := Transform3D(Basis(xf.basis.x.snappedf(step), xf.basis.y.snappedf(step), xf.basis.z.snappedf(step)),
		xf.origin.snappedf(maxf(step * mesh.get_aabb().get_longest_axis_size(), 1e-9)))
	return answer(mesh, "bounds %s" % var_to_str(at), func() -> AABB:
		var box := AABB()
		var first := true
		for s in mesh.get_surface_count():
			for p: Vector3 in at * vertices(mesh, s):
				box = AABB(p, Vector3.ZERO) if first else box.expand(p)
				first = false
		return box)


## Keep `what` for this mesh; past `most` entries, those of meshes that are gone go first.
static func _remember(into: Dictionary, key: Variant, mesh: Mesh, what: Variant, most: int) -> void:
	into[key] = [weakref(mesh), what]
	if into.size() > most:
		for k: Variant in into.keys():
			if ((into[k] as Array)[0] as WeakRef).get_ref() == null:
				into.erase(k)


## The shape kept for this mesh in `from`, or null (an id a dead mesh left behind is not this one's).
static func _shape_of(from: Dictionary, mesh: Mesh) -> Shape3D:
	var hit: Array = from.get(mesh.get_instance_id(), [])
	return hit[1] as Shape3D if not hit.is_empty() and (hit[0] as WeakRef).get_ref() == mesh else null


## Keep a shape for the next caller, until the scene tree goes: one still held by a static when the physics server is
## gone crashed the exit (tv_remote's, 2026).
static func _keep_shape(into: Dictionary, mesh: Mesh, shape: Shape3D) -> void:
	_remember(into, mesh.get_instance_id(), mesh, shape, 512)
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and not tree.root.tree_exiting.is_connected(drop_shapes):
		tree.root.tree_exiting.connect(drop_shapes)


## Let every kept shape go; the next caller has them made again.
static func drop_shapes() -> void:
	for kept: Dictionary in [_hulls, _exact_hulls, _trimeshes]:
		kept.clear()


## Whether a surface was given normals. Asked of its format, not of its arrays (`surface` makes missing ones up).
static func has_normals(mesh: Mesh, s: int) -> bool:
	return not mesh is ArrayMesh or (mesh as ArrayMesh).surface_get_format(s) & Mesh.ARRAY_FORMAT_NORMAL != 0


## Where a ray from `from` along `dir` (the mesh's own frame) first meets it: {position, normal}, or {} for a miss.
## Worked out once per mesh and ray, then kept in memory and on disk: whoever asks where a shell's back is asks the
## same of every copy of it, and testing its triangles one at a time in GDScript was 25 ms of each NES spawned on a
## desktop (ApplianceMains.back_surface, twice a console).
static func ray(mesh: Mesh, from: Vector3, dir: Vector3) -> Dictionary:
	if mesh == null:
		return {}
	# The same spot on two copies differs in the last bits of a float: ask both as one ray.
	var step := maxf(mesh.get_aabb().get_longest_axis_size() * 1e-5, 1e-9)
	var at := from.snappedf(step)
	var along := dir.normalized().snappedf(1e-5)
	return answer(mesh, "ray %s %s" % [var_to_str(at), var_to_str(along)], func() -> Dictionary:
		var tree := _ray_tree(mesh)
		return {} if tree == null else tree.intersect_ray(at, along))


## The engine's tree of the mesh's triangles, for this frame's rays only: the answers are what is kept.
static func _ray_tree(mesh: Mesh) -> TriangleMesh:
	var key := mesh.get_instance_id()
	if not _ray_trees.has(key):
		if _ray_trees.is_empty():
			(func() -> void: _ray_trees.clear()).call_deferred()
		var tris := faces(mesh)
		var made := TriangleMesh.new()
		_ray_trees[key] = made if not tris.is_empty() and made.create_from_faces(tris) else null
	return _ray_trees[key]


## One surface's arrays without touching the GPU: from memory or from the disk cache. Empty if only a read back
## would do. (A primitive is no exception: PrimitiveMesh.get_mesh_arrays() is surface_get_arrays(0), a read back.)
static func known(mesh: Mesh, s: int) -> Array:
	var key := "%d:%d" % [mesh.get_instance_id(), s]
	if _arrays.has(key):
		var hit: Array = _arrays[key]
		if (hit[0] as WeakRef).get_ref() == mesh:
			return hit
	var disk_key := _disk_key(mesh, s)
	if disk_key.is_empty():
		return []
	var f := FileAccess.open(_disk_file(disk_key), FileAccess.READ)
	if f == null:
		return []
	var stored: Variant = f.get_var()
	f.close()
	# A file from another key that hashed alike, or one cut short, is a miss: it is rewritten after the read.
	if not (stored is Array) or (stored as Array).size() != 4 or not (stored[0] is String) or stored[0] != disk_key \
			or not (stored[1] is PackedVector3Array) or not (stored[2] is PackedVector3Array) \
			or not (stored[3] is PackedInt32Array):
		return []
	counts["disk_hits"] += 1
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = stored[1]
	arr[Mesh.ARRAY_NORMAL] = stored[2]
	arr[Mesh.ARRAY_INDEX] = stored[3]
	return _keep(mesh, s, arr)


## Read one surface back from the GPU (the stall) and keep it, on disk too if it can be found again next launch.
static func read_back(mesh: Mesh, s: int) -> Array:
	counts["readbacks"] += 1
	var out := _keep(mesh, s, mesh.surface_get_arrays(s))
	var disk_key := _disk_key(mesh, s)
	if not disk_key.is_empty():
		DirAccess.make_dir_recursive_absolute(cache_dir)
		var f := FileAccess.open(_disk_file(disk_key), FileAccess.WRITE)
		if f != null:
			f.store_var([disk_key, out[1], out[2], out[3]])
			f.close()
			counts["disk_writes"] += 1
	return out


## Drop what memory holds of `mesh`, whose geometry was rebuilt in place (same resource, new arrays): the next ask
## reads it again. The disk is left alone; a mesh with a disk key changes its key when its arrays change.
static func forget(mesh: Mesh) -> void:
	if mesh == null:
		return
	for s in mesh.get_surface_count():
		_arrays.erase("%d:%d" % [mesh.get_instance_id(), s])
	for kept: Dictionary in [_ray_trees, _hulls, _exact_hulls, _trimeshes]:
		kept.erase(mesh.get_instance_id())
	var mine := "%d:" % mesh.get_instance_id()
	for key: String in _answers.keys():
		if key.begins_with(mine):
			_answers.erase(key)


## Forget what is in memory (the disk cache stays): meshes were replaced in place, by a mod updated while it runs.
static func forget_all() -> void:
	_arrays.clear()
	_answers.clear()
	_ray_trees.clear()
	drop_shapes()


## Forget what is in memory and the counts, as a new launch would. For the tests.
static func reset() -> void:
	forget_all()
	counts = {"readbacks": 0, "disk_hits": 0, "disk_writes": 0}


## What names a surface across launches without asking the GPU, or "" for a mesh that cannot be found again (one
## made at run time). A primitive is its class and stored properties under this engine. An ArrayMesh is its path
## and what it keeps on the CPU — the surface's lengths and format, the mesh's box — and the build: an export's
## own name, or in a checkout the time of the file the mesh came from, which a re-import changes.
static func _disk_key(mesh: Mesh, s: int) -> String:
	if mesh is PrimitiveMesh:
		return _primitive_key(mesh as PrimitiveMesh)
	var am := mesh as ArrayMesh
	if am == null or am.resource_path.is_empty():
		return ""
	if _build_key.is_empty():
		_build_key = BuildInfo.describe() if OS.has_feature("template") else "dev"
	var path := am.resource_path
	var stamp := _build_key
	if stamp == "dev":
		var file := path.get_slice("::", 0)
		stamp = str(FileAccess.get_modified_time(file)) if FileAccess.file_exists(file) else "0"
	return "%s|%d|%d|%d|%d|%s|%s" % [path, s, am.surface_get_array_len(s), am.surface_get_array_index_len(s),
		am.surface_get_format(s), am.get_aabb(), stamp]


## Everything a primitive's triangles are made from: its class (and script), each stored property but its
## material and the resource's own, and the engine that generates them.
static func _primitive_key(mesh: PrimitiveMesh) -> String:
	var script := mesh.get_script() as Script
	var parts := PackedStringArray(["primitive", Engine.get_version_info()["hash"], mesh.get_class(),
		script.resource_path if script != null else ""])
	for p: Dictionary in mesh.get_property_list():
		var name: String = p["name"]
		if not (int(p["usage"]) & PROPERTY_USAGE_STORAGE) or name == "material" or name.begins_with("resource_") \
				or name == "script":
			continue
		parts.append("%s=%s" % [name, var_to_str(mesh.get(name))])
	return "|".join(parts)


static func _disk_file(disk_key: String) -> String:
	return cache_dir.path_join(disk_key.sha256_text().substr(0, 32) + ".bin")


## Keep one surface's positions, normals and indices (made whole: an unindexed surface gets its own, missing
## normals point up).
static func _keep(mesh: Mesh, s: int, arr: Array) -> Array:
	var key := "%d:%d" % [mesh.get_instance_id(), s]
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX] if arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] != null \
		else PackedVector3Array()
	var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr.size() > Mesh.ARRAY_NORMAL and arr[Mesh.ARRAY_NORMAL] != null \
		else PackedVector3Array()
	var indices: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] != null \
		else PackedInt32Array()
	if indices.is_empty():
		indices.resize(verts.size())
		for i in verts.size():
			indices[i] = i
	if normals.size() != verts.size():
		normals.resize(verts.size())
		normals.fill(Vector3.UP)
	var out := [weakref(mesh), verts, normals, indices]
	_arrays[key] = out
	if _arrays.size() > 4096:
		for k: String in _arrays.keys():
			if ((_arrays[k] as Array)[0] as WeakRef).get_ref() == null:
				_arrays.erase(k)
	return out
