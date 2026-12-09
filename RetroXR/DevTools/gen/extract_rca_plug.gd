## Bakes the RCA plug every composite, audio and speaker lead wears
## (Scenes/Objects/cables/rca_plug_yellow.res) out of its model.
##
##   godot --headless --path RetroXR --script res://DevTools/gen/extract_rca_plug.gd
##
## The model is RetroXR-models' generic/rca-plug, its clean LOD0
## (imported-assets/connectors/rca_plug/rca_plug.glb), built in the plug frame with
## the origin at the game's seat (10 mm in front of the jack's panel, rca_port.tscn).
##
## The lead colours its plugs with one instance parameter on the shared connector
## shader (CablePlug.plug_color: yellow, white, red, a second screen's blue), so the
## plug is ONE surface on that shader, its parts in the vertex classes
## plug_materials.gd names: the molding tinted satin (molded PVC, no lacquer:
## the photograph's broad soft highlights), the sleeve and pin plated, the
## bore's floor and the cord's mouth the dark socket class. The model's own
## materials say which part is which; their names are the contract.
##
## The cord exit goes with the mesh as metadata ("cord_exit", PlugExit).
extends SceneTree

const PlugMats := preload("res://DevTools/gen/plug_materials.gd")
const SRC := "res://imported-assets/connectors/rca_plug/rca_plug.glb"
const DST := "res://Scenes/Objects/cables/rca_plug_yellow.res"
## The bake's own yellow, where no lead sets the tint (RcaJack.COMPOSITE_YELLOW's).
const YELLOW := Color(0.95, 0.74, 0.02)


func _init() -> void:
	var ps := load(SRC) as PackedScene
	if ps == null:
		print("[extract] cannot load %s" % SRC)
		quit(1)
		return
	var root: Node3D = ps.instantiate()
	var mi := root.find_child("Plug", true, false) as MeshInstance3D
	var exit := root.find_child("CordExit", true, false) as Node3D
	if mi == null or exit == null:
		print("[extract] no Plug mesh or CordExit in %s" % SRC)
		quit(1)
		return
	var xf := _to_root(mi, root)
	var classes := {
		"RCAP_Body": PlugMats.satin_vertex(YELLOW),
		"RCAP_Metal": PlugMats.chrome_vertex(),
		"RCAP_Dark": PlugMats.socket_vertex(),
	}
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var counts := {}
	for i in mi.mesh.get_surface_count():
		var mat := mi.get_active_material(i)
		var name := mat.resource_name if mat != null else ""
		if not classes.has(name):
			print("[extract] REFUSING: surface %d wears %s, which is no RCA plug part" % [i, name])
			quit(1)
			return
		var arrays := mi.mesh.surface_get_arrays(i)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var order := idx if not idx.is_empty() else PackedInt32Array(range(v.size()))
		st.set_color(classes[name])
		for k in order:
			st.set_normal((xf.basis * n[k]).normalized())
			st.add_vertex(xf * v[k])
		counts[name] = order.size() / 3
	st.index()
	# With LODs: the bake used to save the full-detail mesh alone, so a plug behind the TV drew all its 5,410
	# triangles (plug_materials.gd with_lods).
	var mesh := PlugMats.with_lods(st.commit_to_arrays(), PlugMats.connector())
	mesh.set_meta("cord_exit", _to_root(exit, root).origin)
	root.free()
	var err := ResourceSaver.save(mesh, DST)
	var ab := mesh.get_aabb()
	print("[extract] %s err=%d  %.1f x %.1f x %.1f mm (z %.1f..%.1f)  triangles %s" % [DST, err,
		ab.size.x * 1000.0, ab.size.y * 1000.0, ab.size.z * 1000.0, ab.position.z * 1000.0, ab.end.z * 1000.0, counts])
	quit(0 if err == OK else 1)


func _to_root(node: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != root:
		xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf
