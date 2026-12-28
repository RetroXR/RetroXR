## What made a room restore fast, kept that way (DevTools/perf/restore_perf_probe measures it; this
## checks the behaviour each speed-up rests on still gives the answers the slow way gave):
##   controllers/  XrControllers.all() is what the whole-tree find_children it replaced said
##   hooks/        ModHooks' cached class matching agrees with _matches, and follows new watchers
##   outline/      a highlight traces its outline the first time it SHOWS, not when it is built
##   materials/    ModelMaterialFix copies the materials it changes, and no other
##   prefetch/     a restore asks for a system's model scene with its GLBs, before any spawn
##   godot --headless --path RetroXR res://Tests/restore_speed_tests.tscn
extends "res://Tests/test_suite.gd"


func _ready() -> void:
	suite_tag = "restore_speed"
	if _wanted("controllers/"):
		await _controllers()
	if _wanted("hooks/"):
		_hooks()
	if _wanted("outline/"):
		await _outline()
	if _wanted("looks/"):
		_looks()
	if _wanted("materials/"):
		_materials()
	if _wanted("prefetch/"):
		_prefetch()
	if _wanted("tvlevels/"):
		await _tv_levels()
	_finish()


func _walk() -> Array[Node]:
	return get_tree().root.find_children("*", "XRController3D", true, false)


func _controllers() -> void:
	_ok(XrControllers.all(get_tree()) == _walk(), "controllers/at the start: the same list as a tree walk")
	var origin := XROrigin3D.new()
	add_child(origin)
	var a := XRController3D.new()
	origin.add_child(a)
	_ok(XrControllers.all(get_tree()).has(a) and XrControllers.all(get_tree()) == _walk(),
		"controllers/a controller added is in the next answer")
	var b := XRController3D.new()
	origin.add_child(b)
	var listed := XrControllers.all(get_tree())
	_ok(listed == _walk() and listed.find(a) < listed.find(b), "controllers/two, in tree order")
	listed.clear()
	_ok(XrControllers.all(get_tree()).size() == _walk().size(), "controllers/the answer is a copy: clearing it changes nothing")
	origin.remove_child(a)
	_ok(not XrControllers.all(get_tree()).has(a) and XrControllers.all(get_tree()) == _walk(),
		"controllers/one taken out of the tree (not freed) is gone from the answer")
	a.free()
	b.queue_free()
	await get_tree().process_frame
	_ok(XrControllers.all(get_tree()) == _walk(), "controllers/one freed is gone too")
	# Moved while it stays in the tree: nothing to invalidate, and the order is still the walk's.
	var c := XRController3D.new()
	origin.add_child(c)
	var d := XRController3D.new()
	add_child(d)
	_ok(XrControllers.all(get_tree()) == _walk(), "controllers/controllers under different parents, as the walk orders them")
	origin.queue_free()
	d.queue_free()
	await get_tree().process_frame


func _script_with_connector(connector: String) -> GDScript:
	var gd := GDScript.new()
	gd.source_code = "extends Node3D\nvar connector := \"%s\"\n" % connector
	gd.reload()
	return gd


func _hooks() -> void:
	var hooks := ModHooks.new(null)
	var noop := func(_n: Node) -> void: pass
	var watched: Array[StringName] = [&"Node3D", &"MeshInstance3D", &"VRButton", &"Area3D", &"n64_av_plug", &"RetroTV"]
	for cls: StringName in watched:
		hooks.watch_nodes("test", cls, noop)
	var plugged := Node3D.new()
	plugged.set_script(_script_with_connector("n64_av_plug"))
	var other_plug := Node3D.new()
	other_plug.set_script(_script_with_connector("snes_plug"))
	var nodes: Array[Node] = [Node.new(), Node3D.new(), MeshInstance3D.new(), VRButton.new(), Area3D.new(),
		plugged, other_plug, Control.new()]
	var agree := true
	var bad := ""
	# Twice: the second pass is answered from the caches the first filled.
	for round_i in 2:
		for node: Node in nodes:
			var hits: Dictionary = hooks._classes_of(node)
			for cls: StringName in watched:
				if hits.has(cls) != ModHooks._matches(node, cls):
					agree = false
					bad = "%s/%s" % [node.get_class(), cls]
	_ok(agree, "hooks/cached matches agree with _matches for every node and watched class", bad)
	_ok(hooks._classes_of(plugged).has(&"n64_av_plug") and not hooks._classes_of(other_plug).has(&"n64_av_plug"),
		"hooks/a connector is matched by its value, per node, though the two share a script shape")
	_ok(hooks._classes_of(nodes[3]).has(&"VRButton") and hooks._classes_of(nodes[3]).has(&"Area3D"),
		"hooks/a script class and its native base both match")
	# A watcher added once the caches are full must be seen.
	hooks.watch_nodes("late", &"Node", noop)
	_ok(hooks._classes_of(nodes[0]).has(&"Node"), "hooks/a class watched later matches a node class already cached")
	hooks.drop_owner("late")
	_ok(not hooks._classes_of(nodes[0]).has(&"Node"), "hooks/and is forgotten when its owner is dropped")
	for node: Node in nodes:
		node.free()


func _outline() -> void:
	var body := XRToolsPickable.new()
	var src := MeshInstance3D.new()
	src.mesh = BoxMesh.new()
	body.add_child(src)
	var unseen := MeshInstance3D.new()
	unseen.mesh = BoxMesh.new()
	unseen.visible = false
	body.add_child(unseen)
	var hl := PickableHighlight.new()
	body.add_child(hl)
	add_child(body)
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(hl.get_child_count() == 0, "outline/a pickable that is built makes no overlay node for its meshes")
	body.highlight_updated.emit(body, true)
	_ok(hl.get_child_count() == 1, "outline/...the first hover makes one, and none for a mesh that is not showing",
		str(hl.get_child_count()))
	var overlay := hl.overlay_of(src)
	_ok(hl.get_child_count() == 1 and overlay != null and overlay.mesh == src.mesh and overlay.visible,
		"outline/first hover shows the source immediately")
	unseen.visible = true
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(hl.get_child_count() == 2 and hl.overlay_of(unseen).visible, "outline/a mesh that shows while it is lit gets its own")
	unseen.visible = false
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(not hl.overlay_of(unseen).visible, "outline/...and loses it with the mesh")
	var refined := await _wait_until(func(): return overlay != null and overlay.mesh != src.mesh and overlay.mesh != null)
	_ok(refined and overlay.mesh == PickableHighlight._get_outline_mesh(src.mesh),
		"outline/visible outline switches to the shared smoothed mesh")
	body.highlight_updated.emit(body, false)
	_ok(overlay != null and not overlay.visible, "outline/and hidden again when the hover ends")
	# What OutlineShaders compiles ahead is what is drawn: its layouts are the meshes', its shaders the outlines'.
	for i in OutlineShaders.LAYOUTS.size():
		var quad := OutlineShaders.quad(OutlineShaders.LAYOUTS[i])
		_ok(OutlineShaders.layout_of(quad.surface_get_format(0)) == i, "outline/ahead: quad %d is laid out as it says" % i)
	if refined:
		_ok(OutlineShaders.layout_of((overlay.mesh as ArrayMesh).surface_get_format(0)) == 0, "outline/ahead: the smoothed copy is one of them")
	var cabinet := (load("res://Scenes/Objects/system_models/arcade_cabinet.tscn") as PackedScene).instantiate()
	var strange := PackedStringArray()
	var met := {}
	for node: MeshInstance3D in cabinet.find_children("*", "MeshInstance3D", true, false):
		var mesh := node.mesh as ArrayMesh
		for s in (mesh.get_surface_count() if mesh != null else 0):
			var at := OutlineShaders.layout_of(mesh.surface_get_format(s))
			met[at] = true
			if at < 0:
				strange.append("%s %d" % [node.name, s])
	cabinet.free()
	_ok(not met.is_empty() and strange.is_empty(), "outline/ahead: and so is all a cabinet is built of", ", ".join(strange))
	var worn: Array[Shader] = [hl._mask_material.shader, hl._outline_material.shader]
	_ok(worn.all(func(s: Shader) -> bool: return PickableHighlight.shaders_drawn().has(s)), "outline/ahead: with the shaders a highlight wears")
	# A control's outline: the same, through WidgetOutline.
	var cap := MeshInstance3D.new()
	cap.mesh = BoxMesh.new()
	add_child(cap)
	var holder := Node3D.new()
	add_child(holder)
	var wo := WidgetOutline.attach(holder)
	wo.set_source(cap)
	worn = [(wo.material_override as ShaderMaterial).shader, wo._outline_material.shader]
	_ok(worn.all(func(s: Shader) -> bool: return PickableHighlight.shaders_drawn().has(s)), "outline/ahead: ...and a control's outline")
	_ok(wo.mesh == null, "outline/a widget outline is not traced when it is given its source")
	wo.sync(false)
	_ok(wo.mesh == null and not wo.visible, "outline/...nor while it stays hidden")
	wo.sync(true)
	_ok(wo.mesh == cap.mesh and wo.visible, "outline/...and first shows immediately with its source")
	body.queue_free()
	cap.queue_free()
	holder.queue_free()
	await get_tree().process_frame


## What ShaderAhead.looks_of says a model is drawn with: missed here, it is compiled with the picture waiting.
func _looks() -> void:
	var own := StandardMaterial3D.new()
	var after := StandardMaterial3D.new()
	own.next_pass = after
	var put_on := StandardMaterial3D.new()
	var over := StandardMaterial3D.new()
	var mesh := ArrayMesh.new()
	for i in 2:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, BoxMesh.new().get_mesh_arrays())
		mesh.surface_set_material(i, own)
	var root := Node3D.new()
	var plain := MeshInstance3D.new()
	plain.mesh = mesh
	root.add_child(plain)
	root.add_child(MeshInstance3D.new())
	_ok(ShaderAhead.looks_of(root) == [[mesh, [own, own]], [mesh, [after, after]]],
		"looks/a mesh's own materials, then their next passes; nothing for a node with no mesh")
	plain.set_surface_override_material(1, put_on)
	var looks := ShaderAhead.looks_of(plain)
	_ok(looks.size() == 2 and looks[0] == [mesh, [own, put_on]] and looks[1][1][0] == after and looks[1][1][1] == null,
		"looks/one put over a surface, by surface", str(looks))
	plain.material_override = put_on
	plain.material_overlay = over
	_ok(ShaderAhead.looks_of(plain) == [[mesh, [put_on, put_on]], [mesh, [over, over]]], "looks/one put over the whole, and an overlay")
	var many := MultiMeshInstance3D.new()
	many.multimesh = MultiMesh.new()
	many.multimesh.mesh = mesh
	_ok(ShaderAhead.looks_of(many) == [[mesh, [own, own]], [mesh, [after, after]]], "looks/a multimesh's mesh")
	many.free()
	root.free()


func _materials() -> void:
	var glows := StandardMaterial3D.new()
	glows.emission_enabled = true
	glows.metallic = 1.0
	var lit := StandardMaterial3D.new()
	lit.emission_enabled = true
	lit.emission_texture = PlaceholderTexture2D.new()
	lit.metallic_texture = PlaceholderTexture2D.new()
	lit.metallic = 1.0
	var plain := StandardMaterial3D.new()
	var root := Node3D.new()
	var parts: Array[MeshInstance3D] = []
	for m: Material in [glows, lit, plain, ShaderMaterial.new(), glows]:
		var part := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.material = m
		part.mesh = box
		root.add_child(part)
		parts.append(part)
	_eq(ModelMaterialFix.strip_emission(root), 2, "materials/the two surfaces that glow with no picture of it")
	var fixed := parts[0].get_surface_override_material(0) as StandardMaterial3D
	_ok(fixed != null and not fixed.emission_enabled and fixed.metallic == 1.0 and glows.emission_enabled,
		"materials/...are fixed on a copy, the model's own left as it was")
	_ok(fixed != parts[4].get_surface_override_material(0), "materials/...each its own copy")
	var untouched := true
	for i in [1, 2, 3]:
		untouched = untouched and parts[i].get_surface_override_material(0) == null
	_ok(untouched and lit.emission_enabled, "materials/what needs nothing keeps the model's own material")
	_eq(ModelMaterialFix.demetal(root), 2, "materials/metal with no map of it")
	_ok((parts[0].get_active_material(0) as StandardMaterial3D).metallic == 0.0 and glows.metallic == 1.0 and lit.metallic == 1.0
		and not (parts[0].get_active_material(0) as StandardMaterial3D).emission_enabled, "materials/...is plastic, on top of the first fix")
	_eq(ModelMaterialFix.demetal(root) + ModelMaterialFix.strip_emission(root), 0, "materials/a second pass finds nothing left")
	root.free()


func _prefetch() -> void:
	var picked := ""
	var scene := ""
	for id: Variant in SystemModelRegistry.all_ids():
		var row := SystemModelRegistry.row_for(str(id))
		var path := str(row.get("scene", ""))
		if SystemModelRegistry.is_available(str(id)) and not path.is_empty() and ResourceLoader.exists(path):
			picked = str(id)
			scene = path
			break
	_ok(not picked.is_empty(), "prefetch/the registry has a model with a scene to test with")
	if picked.is_empty():
		return
	var sp := ScenePersistence.new("restore_speed_tests")
	var row := SystemModelRegistry.row_for(picked)
	var paths: Array = sp._entry_asset_paths({"type": "system", "model_id": picked})
	_ok(paths.has(scene), "prefetch/a system entry asks for its model's scene (%s)" % picked)
	var all_required := true
	for p: String in row.get("requires", []):
		all_required = all_required and paths.has(p)
	_ok(all_required, "prefetch/...and every GLB its row requires")
	_ok(sp._entry_asset_paths({"type": "battery_aa"}).is_empty() and sp._entry_asset_paths(42).is_empty(),
		"prefetch/an entry with no external model asks for nothing")
	var objects: Array = [{"type": "system", "model_id": picked}, {"type": "system", "model_id": picked}]
	_eq(sp.prefetch_assets(objects), paths.size(), "prefetch/two of the same model ask for its assets once")


# A TV's model files are named by its cabinet's scene alone. Asked for as the loop reached the TV, they waited behind
# every job the objects before it had put on the pool (eight seats' lights, 540 ms on four workers).
func _tv_levels() -> void:
	var cabinet := RetroTV.shell_scene_path("retroxr_crt27")
	SpawnAssets.forget()
	var root := Node3D.new()
	add_child(root)
	var known: Array[bool] = []
	root.child_entered_tree.connect(func(_n: Node) -> void: known.append(SpawnAssets._tv_levels.has(cabinet)))
	var sp := ScenePersistence.new("restore_speed_tests")
	var spawned: Dictionary = await sp.instantiate_objects_async(root, [
		{"type": "battery_aa", "id": 1}, {"type": "tv", "id": 2, "tv_model": "retroxr_crt27"}, "not an entry"])
	_eq(spawned.size(), 2, "tvlevels/both objects are restored")
	_ok(not known.is_empty() and known[0], "tvlevels/the TV's models are known before the first object stands in the room")
	_eq(SpawnAssets.tv_levels(cabinet).size(), 3, "tvlevels/...all three of them")
	root.free()
