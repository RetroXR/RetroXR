## MeshArraysCache self-tests -- a mesh's geometry, read back once and then kept, is the geometry Godot gives.
##
##     "$godot" --headless --path RetroXR res://Tests/mesh_arrays_cache_tests.tscn
##
## Exits 0 when everything passes, 1 otherwise. appliance_model, cover_slots and the DVD and CD trays read their
## meshes through the cache instead of get_faces() / create_trimesh_shape() / surface_get_arrays(), each a GPU read
## back every launch (MeshArraysCache says why); what they get must be what those gave. ShadowMerge's own cache cases
## (metering, the disk across launches, a changed mesh) are in shadow_merge_tests.
extends "res://Tests/test_suite.gd"

const CACHE_DIR := "user://mesh_arrays_cache_tests"


func _ready() -> void:
	suite_tag = "mesh_arrays_cache"
	MeshArraysCache.cache_dir = CACHE_DIR
	_remove_dir(CACHE_DIR)
	MeshArraysCache.reset()
	_run()
	_remove_dir(CACHE_DIR)
	_finish()


func _same_faces(got: PackedVector3Array, want: PackedVector3Array) -> bool:
	if got.size() != want.size():
		return false
	for i in got.size():
		if got[i].distance_to(want[i]) > 1e-6:
			return false
	return true


func _run() -> void:
	var box := BoxMesh.new()
	box.size = Vector3(0.3, 0.2, 0.1)
	_ok(_same_faces(MeshArraysCache.faces(box), box.get_faces()), "faces/a primitive's are get_faces()'",
		"%d against %d" % [MeshArraysCache.faces(box).size(), box.get_faces().size()])

	# An ArrayMesh of two triangle surfaces (one indexed, one not) and a line surface between them.
	var am := ArrayMesh.new()
	var prism := PrismMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, prism.get_mesh_arrays())
	var lines := []
	lines.resize(Mesh.ARRAY_MAX)
	lines[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3(1, 0, 0)])
	am.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, lines)
	var tri := []
	tri.resize(Mesh.ARRAY_MAX)
	tri[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(0, 1, 1)])
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tri)
	_ok(_same_faces(MeshArraysCache.faces(am), am.get_faces()),
		"faces/a mesh of indexed and unindexed triangles and a line surface gives get_faces()'")
	_ok(_same_faces(MeshArraysCache.trimesh_shape(am).get_faces(), am.create_trimesh_shape().get_faces()),
		"faces/its trimesh shape has create_trimesh_shape()'s faces")
	_eq(MeshArraysCache.vertices(am, 2).size(), 3, "vertices/a surface's positions, each once")
	_ok(MeshArraysCache.faces(null).is_empty(), "faces/no mesh has none")
	_rays(box, am)
	_hulls()
	_worked_out_once()

	# Read once, then from memory, then (a new launch: memory gone) from disk, never from the GPU again.
	var kept := ArrayMesh.new()
	kept.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, prism.get_mesh_arrays())
	kept.resource_path = "res://Tests/__mesh_arrays_cache_probe.mesh"
	MeshArraysCache.reset()
	MeshArraysCache.faces(kept)
	MeshArraysCache.faces(kept)
	_eq(int(MeshArraysCache.counts["readbacks"]), 1, "cache/read back once, then kept in memory")
	MeshArraysCache.reset()
	var again := MeshArraysCache.faces(kept)
	_ok(int(MeshArraysCache.counts["readbacks"]) == 0 and int(MeshArraysCache.counts["disk_hits"]) == 1
		and _same_faces(again, kept.get_faces()), "cache/the next launch reads it from disk, the same faces",
		str(MeshArraysCache.counts))

	# Float index triples: the same indices back, and offset natively, the same as adding to each one.
	var idx: PackedInt32Array = MeshArraysCache.surface(kept, 0)[3]
	var tris := MeshArraysCache.triangles(kept, 0)
	_eq(tris.size() * 3, idx.size(), "triangles/one triple a triangle")
	_ok(MeshArraysCache.ints_of(tris) == idx, "triangles/back to the very indices")
	var shifted := PackedInt32Array()
	for i in idx: shifted.append(i + 1_000_003)
	var b := 1_000_003.0
	_ok(MeshArraysCache.ints_of(Transform3D(Basis.IDENTITY, Vector3(b, b, b)) * tris) == shifted,
		"triangles/offset natively, every index plus the offset")

	# A value worked out from a mesh, kept on disk under a tag: the next launch finds it; another tag does not.
	MeshArraysCache.keep_derived(kept, "test_tag", [PackedVector3Array([Vector3.UP])])
	MeshArraysCache.reset()
	var found: Variant = MeshArraysCache.derived(kept, "test_tag")
	_ok(found is Array and (found as Array)[0] == PackedVector3Array([Vector3.UP]), "derived/kept across a launch", str(found))
	_ok(MeshArraysCache.derived(kept, "other_tag") == null, "derived/another tag finds nothing")
	_ok(MeshArraysCache.derived(am, "test_tag") == null, "derived/a mesh made at run time keeps nothing on disk")

	# A mesh rebuilt in place is read again once forgotten.
	var live := ArrayMesh.new()
	live.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tri)
	MeshArraysCache.vertices(live, 0)
	var moved := tri.duplicate()
	moved[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(5, 1, 0), Vector3(6, 1, 0), Vector3(5, 1, 1)])
	live.clear_surfaces()
	live.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, moved)
	MeshArraysCache.forget(live)
	_eq(MeshArraysCache.vertices(live, 0)[0], Vector3(5, 1, 0), "forget/a mesh rebuilt in place is read again")


## A lid's hull is the one Godot works out, point for point, and worked out once.
func _hulls() -> void:
	var lid := CylinderMesh.new()
	lid.radial_segments = 24
	var want := lid.create_convex_shape(true, true)
	var got := MeshArraysCache.hull_shape(lid, true)
	_ok(want.points.size() > 8 and got.points == want.points, "hull/the points create_convex_shape(true, true) gives",
		"%d against %d" % [got.points.size(), want.points.size()])
	MeshArraysCache.reset()
	var again := MeshArraysCache.hull_shape(lid, true)
	_ok(again.points == want.points and MeshArraysCache.counts["disk_hits"] == 1 and MeshArraysCache.counts["disk_writes"] == 0,
		"hull/a new launch has them off the disk", str(MeshArraysCache.counts))
	_ok(MeshArraysCache.hull_shape(lid, true) == again and MeshArraysCache.counts["disk_hits"] == 1,
		"hull/every caller shares the one shape")
	var other := CylinderMesh.new()
	other.radial_segments = 24
	other.height = 0.5
	_ok(MeshArraysCache.trimesh_shape(lid) == MeshArraysCache.trimesh_shape(lid)
		and MeshArraysCache.trimesh_shape(lid) != MeshArraysCache.trimesh_shape(other)
		and MeshArraysCache.hull_shape(lid, true) != MeshArraysCache.hull_shape(other, true),
		"shape/one mesh's callers share its shape, another mesh has its own")
	var was := MeshArraysCache.trimesh_shape(lid)
	MeshArraysCache.forget(lid)
	_ok(MeshArraysCache.trimesh_shape(lid) != was, "shape/a mesh that was changed gets a new shape")
	var kept := {}
	for i in 5:
		MeshArraysCache._remember(kept, i, QuadMesh.new(), i, 6)
	MeshArraysCache._remember(kept, 5, lid, 5, 6)
	MeshArraysCache._remember(kept, 6, lid, 6, 6)
	_ok(kept.keys() == [5, 6], "shape/what dead meshes left goes once there is too much of it", str(kept.keys()))
	_ok(MeshArraysCache.hull_shape(null, true) == null, "hull/no mesh, no hull")
	var bare := ArrayMesh.new()
	var tri := []
	tri.resize(Mesh.ARRAY_MAX)
	tri[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	bare.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tri)
	_ok(MeshArraysCache.has_normals(lid, 0) and not MeshArraysCache.has_normals(bare, 0),
		"normals/a surface given none is told from one that has them")


## Bounds, and anything else asked of a mesh that does not change: the same as going over its points, and worked out once.
func _worked_out_once() -> void:
	var model := (load("res://imported-assets/appliances/tv_remote/remote_mobile.glb") as PackedScene).instantiate()
	var turned := Transform3D(Basis.from_euler(Vector3(0.4, -1.1, 0.2)).scaled(Vector3.ONE * 0.013), Vector3(0.2, -3.0, 0.7))
	var worst := 0.0
	var seen := 0
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var lo := Vector3.INF
		var hi := -Vector3.INF
		for s in mi.mesh.get_surface_count():
			for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				lo = lo.min(turned * v)
				hi = hi.max(turned * v)
		var got := MeshArraysCache.bounds(mi.mesh, turned)
		worst = maxf(worst, maxf(got.position.distance_to(lo), got.end.distance_to(hi)))
		seen += 1
	model.free()
	_ok(seen >= 26 and worst < 1e-6, "bounds/of each of the remote's meshes, turned and scaled: as its points say",
		"%d meshes, %f m off at worst" % [seen, worst])
	var lid := CylinderMesh.new()
	lid.radial_segments = 24
	var box := MeshArraysCache.bounds(lid, turned)
	var before := MeshArraysCache.counts.duplicate()
	var off := turned
	off.origin += Vector3.ONE * 1e-9
	off.basis.x *= 1.0 + 1e-7
	_ok(MeshArraysCache.bounds(lid, off) == box and MeshArraysCache.counts == before,
		"bounds/placed a float's last bit apart: the same box, nothing worked out", "%s %s" % [box, MeshArraysCache.counts])
	_ok(not MeshArraysCache.bounds(lid, turned.scaled(Vector3.ONE * 1.01)).is_equal_approx(box), "bounds/...and a placing that differs has its own")
	_ok(MeshArraysCache.bounds(null, turned) == AABB(), "bounds/no mesh, an empty box")
	var worked := [0]
	var work := func() -> Array:
		worked[0] += 1
		return [PackedVector2Array([Vector2.ONE]), 7]
	var first: Variant = MeshArraysCache.answer(lid, "a", work)
	var second: Variant = MeshArraysCache.answer(lid, "a", work)
	MeshArraysCache.reset()
	var third: Variant = MeshArraysCache.answer(lid, "a", work)
	_ok(worked[0] == 1 and first == second and third == first, "answer/worked out once: then from memory, and on a new launch off the disk",
		"%d times, %s" % [worked[0], third])
	MeshArraysCache.answer(lid, "b", work)
	_ok(worked[0] == 2, "answer/another tag is another question")
	var none := [0]
	for i in 2:
		MeshArraysCache.answer(lid, "c", func() -> Variant:
			none[0] += 1
			return null)
	_ok(none[0] == 2, "answer/one that could not be given is asked again")
	var exact := MeshArraysCache.hull_shape(lid, false)
	_ok(exact.points == lid.create_convex_shape(true, false).points and exact != MeshArraysCache.hull_shape(lid, true),
		"hull/the exact one is create_convex_shape(true, false)'s, and not the simplified one")
	MeshArraysCache.trimesh_shape(lid)
	var kept: WeakRef = weakref(exact)
	exact = null
	_ok(get_tree().root.tree_exiting.is_connected(MeshArraysCache.drop_shapes), "shape/what is kept goes when the scene tree does")
	MeshArraysCache.drop_shapes()
	_ok(kept.get_ref() == null and MeshArraysCache._hulls.is_empty() and MeshArraysCache._trimeshes.is_empty(),
		"shape/...so that none is left for the physics server's end")


## A ray's answer is the nearest triangle's, and is worked out once: again from memory, and on a new launch from disk.
func _rays(box: BoxMesh, am: ArrayMesh) -> void:
	var met := MeshArraysCache.ray(box, Vector3(0.05, 0.02, -1.0), Vector3(0, 0, 3.0))
	_ok(not met.is_empty() and (met["position"] as Vector3).distance_to(Vector3(0.05, 0.02, -0.05)) < 1e-4
		and absf((met["normal"] as Vector3).z) > 0.999, "ray/it stops on the near face, square to it", str(met))
	_ok(MeshArraysCache.ray(box, Vector3(0.4, 0.0, -1.0), Vector3.BACK).is_empty(), "ray/one past the edge meets nothing")
	_ok(MeshArraysCache.ray(null, Vector3.ZERO, Vector3.BACK).is_empty(), "ray/no mesh, nothing met")
	# Along x through the prism and the lone triangle: the nearest of all the surfaces, as every triangle tested says.
	var from := Vector3(-2.0, -0.2, 0.1)
	var nearest := INF
	var tris := am.get_faces()
	for i in range(0, tris.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, Vector3.RIGHT, tris[i], tris[i + 1], tris[i + 2])
		if hit is Vector3:
			nearest = minf(nearest, (hit as Vector3).x)
	var got := MeshArraysCache.ray(am, from, Vector3.RIGHT)
	_ok(nearest < INF and not got.is_empty() and absf((got["position"] as Vector3).x - nearest) < 1e-4,
		"ray/of several surfaces, the nearest triangle", "%s against %f" % [got, nearest])
	var before := MeshArraysCache.counts.duplicate()
	_ok(MeshArraysCache.ray(box, Vector3(0.05, 0.02, -1.0 + 1e-8), Vector3.BACK) == met and MeshArraysCache.counts == before,
		"ray/asked again, a float's last bit apart: the same answer, nothing read")
	var middle := Vector3(0.05, 0.02, 0.0)
	var ahead := MeshArraysCache.ray(box, middle, Vector3.BACK)
	var behind := MeshArraysCache.ray(box, middle, Vector3.FORWARD)
	_ok(not ahead.is_empty() and not behind.is_empty() and (ahead["position"] as Vector3).z > 0.049
		and (behind["position"] as Vector3).z < -0.049, "ray/two directions from one point are two answers",
		"%s and %s" % [ahead, behind])
	MeshArraysCache.reset()
	_ok(MeshArraysCache.ray(box, Vector3(0.05, 0.02, -1.0), Vector3.BACK) == met
		and MeshArraysCache.counts["readbacks"] == 0 and MeshArraysCache._ray_trees.is_empty(),
		"ray/on a new launch it comes off the disk: no triangles read, no tree built", str(MeshArraysCache.counts))
	# A mesh made at run time has no name on disk; one rebuilt in place is asked again.
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, box.get_mesh_arrays())
	var first := MeshArraysCache.ray(made, Vector3(0, 0, -1), Vector3.BACK)
	made.clear_surfaces()
	var deep := BoxMesh.new()
	deep.size = Vector3(0.3, 0.2, 0.6)
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, deep.get_mesh_arrays())
	MeshArraysCache.forget(made)
	var second := MeshArraysCache.ray(made, Vector3(0, 0, -1), Vector3.BACK)
	_ok(absf((first["position"] as Vector3).z + 0.05) < 1e-4 and absf((second["position"] as Vector3).z + 0.3) < 1e-4,
		"ray/a mesh rebuilt in place and forgotten answers for its new shape", "%s then %s" % [first, second])


func _remove_dir(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
