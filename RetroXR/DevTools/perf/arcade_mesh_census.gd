## Where a cabinet's draw calls and triangles are: every MeshInstance3D of one cabinet, its bay and
## its board, with its triangles, surfaces, size, shadow mode and whether it is blended. Windowed or
## headless both work (nothing is rendered); it only reads the scene.
##
##   "$godot" --headless --path RetroXR res://DevTools/perf/arcade_mesh_census.tscn -- \
##       [--model=arcade_cabinet_generic] [--rom=<romset zip>] [--top=25]
##
## `--drawn` lists instead what a shut cabinet with its game's attract on really draws (what ArcadeInsides hides left out),
## each with its material's look and whether it can move, then the totals by look: what a merge could take.
## `--join[=<dir>]` (windowed) has ArcadeJoin draw it in a few pieces, and photographs it so and part by part.
##
## A mesh costs 1 draw per surface in the main pass and again in the shadow pass of EVERY shadow-casting
## light that reaches it (an omni up to 6 faces, a directional one per split), so `shadow` ON on a mesh
## that nobody can see the shadow of is the cheap thing to take away.
extends Node3D

const Common := preload("res://DevTools/perf/arcade_perf_common.gd")


func _ready() -> void:
	var a := Common.parse_args()
	var model_id := str(a.get("model", "arcade_cabinet_generic"))
	var rom := str(a.get("rom", ""))
	var top := int(a.get("top", 25))
	get_tree().create_timer(60.0).timeout.connect(func() -> void: get_tree().quit(2))
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	LoadingOverlay.suspend()
	var sys := Common.spawn_cabinet(self, 0, 1, model_id, "", rom)
	for i in 10:
		await get_tree().process_frame
	if not rom.is_empty() and FileAccess.file_exists(rom):
		await Common.seat_board(self, sys, rom)
	if a.has("join"):
		await _join_shots(sys, str(a["join"]))
		return
	if a.has("drawn"):
		await _drawn(sys)
		get_tree().quit(0)
		return
	var groups := {"cabinet": sys, "bay": sys.get_bay()}
	var cart: Node = null
	for c in get_children():
		if c is RetroCartridge:
			cart = c
	groups["board"] = cart
	var all_rows: Array = []
	for g: String in groups:
		var root: Node = groups[g]
		if root == null:
			continue
		var rows: Array = []
		var tris := 0
		var surfaces := 0
		var casters := 0
		for n in root.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.mesh == null:
				continue
			if g == "cabinet" and sys.get_bay() != null and sys.get_bay().is_ancestor_of(mi):
				continue
			if g == "cabinet" and cart != null and cart.is_ancestor_of(mi):
				continue
			var t := mi.mesh.get_faces().size() / 3
			var box := mi.get_aabb().size * mi.global_transform.basis.get_scale()
			var blended := false
			for s in mi.mesh.get_surface_count():
				var m := mi.get_active_material(s)
				if m is BaseMaterial3D and (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					blended = true
			var casts := mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and mi.is_visible_in_tree()
			tris += t
			surfaces += mi.mesh.get_surface_count()
			casters += mi.mesh.get_surface_count() if casts else 0
			rows.append({"name": str(root.get_path_to(mi)), "tris": t, "surf": mi.mesh.get_surface_count(),
				"size_cm": "%.0fx%.0fx%.0f" % [box.x * 100, box.y * 100, box.z * 100], "shadow": casts, "blend": blended,
				"max_cm": maxf(box.x, maxf(box.y, box.z)) * 100.0})
		rows.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["tris"] > y["tris"])
		print("[census] %s: %d meshes, %d surfaces (draws), %d triangles, %d surfaces cast shadows" % [g, rows.size(), surfaces, tris, casters])
		for r: Dictionary in rows.slice(0, top):
			print("[census]   %-58s %6d tris %2d surf %-11s shadow=%s%s" % [r["name"], r["tris"], r["surf"], r["size_cm"], "ON " if r["shadow"] else "off", " BLEND" if r["blend"] else ""])
		# What a size rule would take away: casters under a given largest dimension.
		for limit in [10.0, 20.0, 30.0, 50.0]:
			var n_s := 0
			var n_t := 0
			for r: Dictionary in rows:
				if r["shadow"] and float(r["max_cm"]) < limit:
					n_s += int(r["surf"])
					n_t += int(r["tris"])
			print("[census]   shadows off under %2.0f cm: -%d shadow draws, -%d shadow triangles per light" % [limit, n_s, n_t])
		all_rows.append_array(rows)
	get_tree().quit(0)


func _drawn(sys: RetroSystem) -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, 1.4, 3)
	cam.current = true
	(sys.get_model() as RetroSystemModelArcadeCabinet).set_lid_angle_deg(0.0)
	AppPrefs.arcade_attract_mode = true
	sys.power_on()
	await get_tree().create_timer(6.0).timeout
	var insides := sys.find_child("ArcadeInsides", true, false) as ArcadeInsides
	var hidden := insides.hidden_now() if insides != null else ([] as Array[GeometryInstance3D])
	print("[census] attract %s, insides hidden %d (%s)" % [sys.attracting, hidden.size(), insides.what_is_open() if insides != null else "none"])
	var looks := {}
	var total := 0
	for n in find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		var mi := g as MeshInstance3D
		if not g.is_visible_in_tree() or hidden.has(g) or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or (mi != null and mi.mesh == null):
			continue
		var mover := false
		var up: Node = g
		while up != null and up != sys:
			var low := String(up.name).to_lower()
			for w in ShadowMerge.MOVER_WORDS:
				mover = mover or low.contains(w)
			up = up.get_parent()
		for s in (mi.mesh.get_surface_count() if mi != null else 1):
			total += 1
			var look := g.get_class()
			if mi != null:
				var m := mi.get_active_material(s)
				look = "none" if m == null else m.get_class()
				if m is BaseMaterial3D:
					var b := m as BaseMaterial3D
					look = "%s #%s m%.2f r%.2f%s%s%s id%d" % ["TEX" if b.albedo_texture != null or b.normal_texture != null else "plain", b.albedo_color.to_html(), b.metallic, b.roughness,
						" emis" if b.emission_enabled else "", " BLEND" if b.transparency != 0 else "", " unshaded" if b.shading_mode == 0 else "", b.get_instance_id() % 100000]
				elif m is ShaderMaterial:
					look = "shader " + (m as ShaderMaterial).shader.resource_path.get_file()
			print("[drawn] %-74s %-6s %s" % [str(get_path_to(g)).right(74), "mover" if mover else "still", look])
			var key := look.get_slice(" id", 0) + (" | mover" if mover else " | still")
			looks[key] = int(looks.get(key, 0)) + 1
	for k: String in looks:
		print("[looks] %3d  %s" % [looks[k], k])
	print("[census] drawn: %d surfaces, %d looks" % [total, looks.size()])


## `--join[=<dir>]`: the shut cabinet photographed drawn part by part and drawn joined (ArcadeJoin), from several places, windowed.
## Prints the draws of each and how far the pictures differ; exit 1 when a picture differs by more than a few levels anywhere.
func _join_shots(sys: RetroSystem, dir: String) -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	(sys.get_model() as RetroSystemModelArcadeCabinet).set_lid_angle_deg(0.0)
	cam.position = Vector3(0, 1.4, 3)
	await get_tree().create_timer(6.0).timeout
	var join := (sys.find_child("ArcadeInsides", true, false) as ArcadeInsides).join()
	var from: Array[Vector3] = [Vector3(0, 1.4, 2.2), Vector3(1.4, 1.6, 1.4), Vector3(-1.2, 1.1, 1.0), Vector3(0, 1.35, 0.95), Vector3(1.0, 1.7, -1.8), Vector3(0.1, 0.8, 1.0)]
	print("[join] %d parts in %d pieces" % [join.joined().size(), join.pieces().size()])
	var bad := 0
	for i in from.size():
		cam.look_at_from_position(from[i], Vector3(0, 0.95 if i != 5 else 0.65, 0))
		var shots: Array[Image] = []
		var draws: Array[int] = []
		for on in [true, false]:
			for p in join._parts:
				RenderingServer.instance_set_visible((instance_from_id(p["id"]) as MeshInstance3D).get_instance(), not on)
			for piece in join.pieces():
				piece.visible = on
			for f in 4:
				await RenderingServer.frame_post_draw
			draws.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
			shots.append(get_viewport().get_texture().get_image())
		var most := 0
		var off := 0
		for y in shots[0].get_height():
			for x in shots[0].get_width():
				var a := shots[0].get_pixel(x, y)
				var b := shots[1].get_pixel(x, y)
				var d := int(round(maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b))) * 255.0))
				most = maxi(most, d)
				off += int(d > 4)
		print("[join] view %d: %d draws joined, %d part by part; most any pixel differs %d of 255, %d pixels by more than 4" % [i, draws[0], draws[1], most, off])
		bad += int(off > 60)
		if not dir.is_empty():
			shots[0].save_png("%s/join_%d_joined.png" % [dir, i])
			shots[1].save_png("%s/join_%d_parts.png" % [dir, i])
	print("[join] %s" % ("ALL ALIKE" if bad == 0 else "%d VIEWS DIFFER" % bad))
	get_tree().quit(0 if bad == 0 else 1)
