extends Node

const SCENE := "res://Scenes/BedroomScene.tscn"
var _room: Node

func _ready() -> void:
	get_tree().create_timer(150.0).timeout.connect(func(): print("[probe] TIMEOUT"); get_tree().quit(1))
	var scene := SCENE
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--room="):
			scene = arg.trim_prefix("--room=")
	print("[probe] room %s" % scene)
	_room = (load(scene) as PackedScene).instantiate()
	# The room as the CURRENT SCENE, as the game has it: restored objects are parented to it, and PropLighting
	# converts only what is under the room (under this probe node instead, nothing restored was converted).
	get_tree().root.add_child.call_deferred(_room)
	await get_tree().process_frame
	get_tree().current_scene = _room
	for i in 30:
		await get_tree().process_frame
	var waited := 0
	while LoadingOverlay.is_active() and waited < 3000:
		await get_tree().process_frame
		waited += 1
	await get_tree().create_timer(4.0).timeout
	print("[probe] restore settled after %d frames; spawned=%d" % [waited, get_tree().get_nodes_in_group("spawned").size()])
	var groups := {}
	var tot := {"tris": 0, "draws": 0, "shadow_draws": 0, "hidden_tris": 0}
	_walk(get_tree().root, groups, tot)
	var keys := groups.keys()
	keys.sort_custom(func(a, b): return groups[a].tris > groups[b].tris)
	for k in keys:
		var g: Dictionary = groups[k]
		print("[probe] G %s|%d|%d|%d|%d" % [k, g.tris, g.draws, g.shadow, g.inst])
	print("[probe] TOTAL visible tris=%d draws=%d shadow_draws=%d hidden_tris=%d" % [tot.tris, tot.draws, tot.shadow_draws, tot.hidden_tris])
	_normal_census()
	if OS.get_cmdline_user_args().has("--lit"):
		_lit_census()
	if OS.get_cmdline_user_args().has("--viewports"):
		_viewport_census()
	if not OS.get_cmdline_user_args().has("--no-render"):
		await _rendered()
	get_tree().quit(0)


## What PropLighting would put on the headset's prop shader, and how much of it has a normal map: the shader
## asks Godot for tangents on every prop vertex, used or not (performance.md, "the props' vertex shader").
## PropLighting's own rules (skipped, _supported, the normal map test of _translate), on visible meshes on
## layer 1; vertices from the surfaces' lengths, which need no read back from the GPU.
func _normal_census() -> void:
	var pl := PropLighting.new()
	var over_kinds := {}
	var over_who := {}
	var c := {"map_s": 0, "map_v": 0, "flat_s": 0, "flat_v": 0, "kept_s": 0, "kept_v": 0, "over_s": 0, "over_v": 0}
	for node in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree() or mi.layers & 1 == 0 or PropLighting.skipped(mi):
			continue
		# ShadowMerge's shadow-only proxies: desktop Forward+ only, never seen.
		if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		for i in mi.mesh.get_surface_count():
			var verts: int = mi.mesh.surface_get_array_len(i) if mi.mesh is ArrayMesh else 0
			if mi.material_override != null or mi.get_surface_override_material(i) != null:
				c.over_s += 1
				c.over_v += verts
				var om: Material = mi.material_override if mi.material_override != null else mi.get_surface_override_material(i)
				var kind := om.get_class()
				if om is ShaderMaterial and (om as ShaderMaterial).shader != null:
					kind = (om as ShaderMaterial).shader.resource_path.get_file()
				if kind == "":
					kind = "ShaderMaterial (built in code)"
				over_kinds[kind] = over_kinds.get(kind, 0) + verts
				if om is BaseMaterial3D:
					var who := _key(mi).replace("spawned/", "") + " :: " + String(mi.name)
					over_who[who] = over_who.get(who, 0) + verts
				continue
			var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if not pl._supported(src):
				c.kept_s += 1
				c.kept_v += verts
			elif src.normal_texture != null and src.normal_enabled:
				c.map_s += 1
				c.map_v += verts
			else:
				c.flat_s += 1
				c.flat_v += verts
	pl.free()
	print("[probe] N prop shader, normal map:    %d surfaces, %d vertices" % [c.map_s, c.map_v])
	print("[probe] N prop shader, no normal map: %d surfaces, %d vertices" % [c.flat_s, c.flat_v])
	print("[probe] N own override (not counted): %d surfaces, %d vertices" % [c.over_s, c.over_v])
	print("[probe] N left on Godot's path:       %d surfaces, %d vertices" % [c.kept_s, c.kept_v])
	var ks := over_kinds.keys()
	ks.sort_custom(func(a, b): return over_kinds[a] > over_kinds[b])
	for k in ks:
		print("[probe] N   override %s: %d vertices" % [k, over_kinds[k]])
	var ws := over_who.keys()
	ws.sort_custom(func(a, b): return over_who[a] > over_who[b])
	for w in ws.slice(0, 15):
		print("[probe] N     %s: %d" % [w, over_who[w]])


## What the renderer actually drew (LODs and culling included), from a standing player's eye in five views,
## summed over each frame's passes (shadow maps included).
const VIEWS := [
	["centre_n", Vector3(0.0, 1.6, 0.3), Vector3(0.0, 1.2, -2.0)],
	["centre_e", Vector3(0.0, 1.6, 0.0), Vector3(-2.5, 1.2, 0.0)],
	["centre_s", Vector3(0.0, 1.6, -0.3), Vector3(0.0, 1.2, 2.0)],
	["centre_w", Vector3(0.0, 1.6, 0.0), Vector3(2.5, 1.2, 0.0)],
	["corner", Vector3(-2.25, 1.6, 1.95), Vector3(1.4, 0.8, -1.5)],
]


func _rendered() -> void:
	var cam := Camera3D.new()
	cam.fov = 90.0
	cam.near = 0.05
	add_child(cam)
	cam.make_current()
	get_viewport().size = Vector2i(1280, 1024)
	var sum_p := 0
	var sum_d := 0
	for v in VIEWS:
		cam.look_at_from_position(v[1], v[2], Vector3.UP)
		for i in 8:
			await get_tree().process_frame
		var prims := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		sum_p += prims
		sum_d += draws
		print("[probe] R %s primitives=%d draw_calls=%d" % [v[0], prims, draws])
	print("[probe] R mean primitives=%d draw_calls=%d" % [sum_p / VIEWS.size(), sum_d / VIEWS.size()])

func _key(n: Node) -> String:
	var a := n
	while a != null and a != get_tree().root:
		if a.is_in_group("spawned"):
			var label := String(a.name)
			if a.scene_file_path != "":
				label += " (" + a.scene_file_path.get_file().get_basename() + ")"
			return "spawned/" + label
		a = a.get_parent()
	if _room.is_ancestor_of(n):
		var parts := String(_room.get_path_to(n)).split("/")
		return "room/" + "/".join(parts.slice(0, mini(2, parts.size())))
	return "other/" + String(get_tree().root.get_path_to(n)).split("/")[0]

func _walk(n: Node, groups: Dictionary, tot: Dictionary) -> void:
	if n is GeometryInstance3D:
		var gi := n as GeometryInstance3D
		var mesh: Mesh = null
		var mult := 1
		if gi is MeshInstance3D:
			mesh = (gi as MeshInstance3D).mesh
		elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh:
			var mm := (gi as MultiMeshInstance3D).multimesh
			mesh = mm.mesh
			mult = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		if mesh != null:
			var tris: int = (mesh.get_faces().size() / 3) * mult
			var surf := mesh.get_surface_count()
			if gi.is_visible_in_tree():
				var k := _key(n)
				var g: Dictionary = groups.get(k, {"tris": 0, "draws": 0, "shadow": 0, "inst": 0})
				g.tris += tris
				g.draws += surf
				g.inst += 1
				if gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
					g.shadow += surf
					tot.shadow_draws += surf
				groups[k] = g
				if tris >= 1500 or k.begins_with("other/") or k.contains("(tv)"):
					print("[probe] M %d|%d|%s|%s|%s|%s" % [tris, surf, k, String(get_tree().root.get_path_to(n)).right(90), mesh.resource_path.get_file(), mesh.get_class()])
				tot.tris += tris
				tot.draws += surf
			else:
				tot.hidden_tris += tris
	for c in n.get_children():
		_walk(c, groups, tot)


## `--lit` (with `--shell-unshaded`, the headset's lighting path): every visible surface still on a LIT material once
## PropLighting has converted what it will, by object, with what kept it lit (QualityManager's census reasons).
func _lit_census() -> void:
	var by_owner := {}
	var reasons := {}
	var total := 0
	for node in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree() or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i) as BaseMaterial3D
			if m == null or m.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL:
				continue
			var r: Array[String] = []
			if PropLighting.skipped(mi): r.append("skip_meta")
			if mi.material_override != null: r.append("material_override")
			if mi.get_surface_override_material(i) != null: r.append("surface_override")
			if not (mi.layers & 1): r.append("layer")
			if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: r.append("transparency")
			if m.cull_mode == BaseMaterial3D.CULL_FRONT: r.append("cull_front")
			if m.no_depth_test: r.append("no_depth_test")
			if m.depth_draw_mode != BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY: r.append("depth_draw")
			if m.texture_filter != BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS: r.append("filter")
			if not m.texture_repeat: r.append("repeat")
			if m.uv1_triplanar or m.uv2_triplanar: r.append("triplanar")
			if m.vertex_color_use_as_albedo: r.append("vertex_color")
			if m.emission_enabled: r.append("emission")
			if m.grow: r.append("grow")
			if m.next_pass != null: r.append("next_pass")
			var why := "+".join(r) if not r.is_empty() else "(none)"
			var who := _key(mi).replace("spawned/", "")
			var owner_row: Dictionary = by_owner.get(who, {})
			var leaf := "%s [%s]" % [String(mi.name), why]
			owner_row[leaf] = int(owner_row.get(leaf, 0)) + 1
			by_owner[who] = owner_row
			reasons[why] = int(reasons.get(why, 0)) + 1
			total += 1
	print("[probe] L %d lit surfaces" % total)
	var rk := reasons.keys()
	rk.sort_custom(func(a, b): return reasons[a] > reasons[b])
	for k in rk:
		print("[probe] L   reason %-48s %d" % [k, reasons[k]])
	var ok := by_owner.keys()
	ok.sort_custom(func(a, b): return _sum(by_owner[a]) > _sum(by_owner[b]))
	for o in ok:
		print("[probe] L owner %s: %d" % [o, _sum(by_owner[o])])
		var leaves: Dictionary = by_owner[o]
		var lk := leaves.keys()
		lk.sort_custom(func(a, b): return leaves[a] > leaves[b])
		for l in lk.slice(0, 6):
			print("[probe] L     %d x %s" % [leaves[l], l])


func _sum(d: Dictionary) -> int:
	var n := 0
	for v in d.values():
		n += int(v)
	return n


## `--viewports`: every SubViewport, its size, when it redraws, and whether the node it hangs from is visible: an
## off-screen surface redrawn every few frames showed in a Quest trace (2200x1653, ~0.24 ms a frame) with no name.
func _viewport_census() -> void:
	const MODES := ["DISABLED", "ONCE", "WHEN_VISIBLE", "WHEN_PARENT_VISIBLE", "ALWAYS"]
	for node in get_tree().root.find_children("*", "SubViewport", true, false):
		var vp := node as SubViewport
		var holder := vp.get_parent()
		var shown := "?"
		if holder is Node3D:
			shown = str((holder as Node3D).is_visible_in_tree())
		elif holder is CanvasItem:
			shown = str((holder as CanvasItem).is_visible_in_tree())
		print("[probe] V %dx%d  %-19s  holder visible %-5s  3d %s  %s" % [vp.size.x, vp.size.y,
			MODES[vp.render_target_update_mode], shown, str(not vp.disable_3d), String(get_tree().root.get_path_to(vp)).right(110)])
