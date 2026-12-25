## The Starlight Arcade, the game's arcade room (it was the xenu.starlightarcade mod until 2026-12-01), and the
## old arcade behind its STAFF ONLY door. The real set is built (its GLB, its doors); the room scene is read as
## text, because its PlayerRig would hang a headless run.
##   godot --headless --path RetroXR res://Tests/starlight_room_tests.tscn [-- --only=<group>]
extends "res://Tests/test_suite.gd"

const ROOM_SCENE := "res://Scenes/StarlightArcadeScene.tscn"
const SET_SCENE := "res://Scenes/Objects/room/starlight_set.tscn"
const BACKROOM_SCENE := "res://Scenes/Objects/room/old_arcade_backroom.tscn"
const ROOM_DATA := "res://imported-assets/starlight_arcade/room_data.json"
const BACKROOM_SCRIPT := preload("res://Scripts/Objects/room/starlight/old_arcade_backroom.gd")
const SET_SCRIPT := preload("res://Scripts/Objects/room/starlight/starlight_set.gd")


var _only := ""


func _wanted(what: String) -> bool:
	return _only.is_empty() or what.begins_with(_only)


func _ready() -> void:
	suite_tag = "starlight"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=")
	_catalog()
	_room_scene()
	_migration()
	await _backroom()
	await _flat()
	await _options()
	_finish()


# --- options/ -------------------------------------------------------------------

## What the player can change here (RoomOptionCatalog "arcade"), on the real set: it puts the finishes on itself.
func _options() -> void:
	if not _wanted("options/"):
		return
	var room := Node3D.new()
	add_child(room)
	var set_node := (load(SET_SCENE) as PackedScene).instantiate() as Node3D
	set_node.name = "Set"
	room.add_child(set_node)
	await get_tree().process_frame
	var mats: Dictionary = set_node.get("_mats")
	var at := func(part: String, param: String) -> Variant: return (mats[part] as ShaderMaterial).get_shader_parameter(param)
	var rows := {}
	for r: Dictionary in RoomOptionCatalog.rows_for("arcade"):
		rows[r["id"]] = r
	_eq(rows.keys(), SET_SCRIPT.OPTION_SURFACES.keys() + SET_SCRIPT.OPTION_SOUNDS.keys(), "options/the set acts on each option the room lists")
	var watched := ["albedo_tex", "tint", "finish_tile", "cove", "glow", "roughness"]
	var own := {}
	for part: String in SET_SCRIPT.OPTION_SURFACES.values():
		own[part] = watched.map(func(u: String) -> Variant: return at.call(part, u))
	var glow: float = at.call("carpet", "glow")
	_ok(glow > 0.0 and at.call("wall", "glow") > 0.0, "options/the room's own carpet and walls glow")

	var trim := set_node.get("_model").find_child("trim", true, false) as MeshInstance3D
	var whole := _surface_sizes(trim.mesh)
	_eq([whole.size(), trim.get_active_material(0)], [1, mats["trim"]], "options/the sign's board is a part of the trim")

	var options := RoomOptions.ensure(room, "arcade")
	options.pick("walls", "paper_stripes")
	_eq(_surface_sizes(trim.mesh), [whole[0] - 12, 12], "options/under a finish it is a surface of its own, a box of 12 triangles")
	_eq([trim.get_active_material(0), trim.get_active_material(1)], [mats["trim"], mats["wall"]], "options/which wears what the wall does")
	var face: AABB = _bounds(trim.mesh, 1)
	_ok(face.position.distance_to(SET_SCRIPT.SIGN_BOARD.position) < 0.002 and face.size.distance_to(SET_SCRIPT.SIGN_BOARD.size) < 0.004,
		"options/the whole of it", str(face))
	_ok(at.call("wall", "albedo_tex") == RoomFinishes.fit("paper_stripes", Color.WHITE)["texture"]
		and (at.call("wall", "finish_tile") as Vector2).is_equal_approx(Vector2.ONE * 0.6), "options/the walls are papered, at the paper's own size")
	_eq(at.call("wall", "cove"), SET_SCRIPT.COVE, "options/and keep the rubber base the room's own wall has painted in")
	_eq(at.call("wall", "glow"), 0.0, "options/plain paper does not glow: its alpha is 1 all over")
	_eq(at.call("carpet", "albedo_tex"), own["carpet"][0], "options/the floor is the room's own still")

	for c: Array in [["walls", "wall", "paint_sage"], ["ceiling", "ceiling", "paint_white"]]:
		options.pick(c[0], c[2])
		var under: Array = SET_SCRIPT.UNDERCOAT[c[1]]
		_ok(at.call(c[1], "albedo_tex") == load(under[0]), "options/%s: paint goes on plain ground, not on the pattern" % c[0])
		_eq(at.call(c[1], "finish_tile"), Vector2.ONE * float(under[1]), "options/%s: laid as it was drawn to be" % c[0])
		_eq(at.call(c[1], "tint"), RoomFinishes.fit(c[2], rows[c[0]]["base"])["tint"], "options/%s: tinted to the paint" % c[0])
		var mean := _mean(under[0])
		var base: Color = rows[c[0]]["base"]
		_ok(Vector3(mean.r - base.r, mean.g - base.g, mean.b - base.b).length() < 0.01, "options/%s: `base` is that ground's own color" % c[0], str(mean))

	# No paint the game ships is for a floor; a mod's may be.
	set_node.call("set_room_option", "floor", "x:paint", {"tint": Color.RED, "texture": null, "tile": Vector2.ZERO, "roughness": 0.9})
	_eq([at.call("carpet", "albedo_tex"), at.call("carpet", "tint")], [own["carpet"][0], Color.RED],
		"options/a mod's paint for the floor goes on the room's own carpet")
	options.pick("floor", "carpet_lasers")
	_eq(at.call("carpet", "glow"), glow, "options/an arcade carpet glows as the room's own does")
	options.pick("floor", "carpet_black")
	_eq(at.call("carpet", "glow"), 0.0, "options/a plain one does not")

	var playing := func() -> Dictionary:
		var out := {}
		for a: AudioStreamPlayer3D in set_node.get("_audio"):
			out[a.get_meta("sound")] = a.playing
		return out
	_ok(playing.call()["rain"] and playing.call()["neon_buzz"], "options/it rains and the neon buzzes", str(playing.call()))
	options.pick("rain", false)
	var wet := ["glass", "outside_bg", "outside_fg", "outside_baked"]
	_eq(wet.map(func(part: String) -> Variant: return at.call(part, "rain")), [0.0, 0.0, 0.0, 0.0], "options/no rain on the glass or over the lot")
	_ok(not playing.call()["rain"] and playing.call()["neon_buzz"], "options/nor the sound of it, and the neon still buzzes", str(playing.call()))
	options.pick("neon_buzz", false)
	set_node.call("set_spots", false)
	set_node.call("set_spots", true)
	_ok(not playing.call()["rain"] and not playing.call()["neon_buzz"], "options/a light switch does not bring either back", str(playing.call()))

	var deaf: Array = []
	for file: String in ["baked_surface", "baked_surface_shadowed", "pt_surface"]:
		var has := (load(SET_SCRIPT.SHADERS + file + ".gdshader") as Shader).get_shader_uniform_list().map(func(d: Dictionary) -> String: return d["name"])
		for u: String in ["tint", "finish_tile", "cove", "glow"] + (["roughness"] if file == "pt_surface" else []):
			if not has.has(u):
				deaf.append([file, u])
	for part: String in wet:
		if not (mats[part] as ShaderMaterial).shader.get_shader_uniform_list().any(func(d: Dictionary) -> bool: return d["name"] == "rain"):
			deaf.append([part, "rain"])
	_eq(deaf, [], "options/every shader the room swaps between draws them")

	options.reset()
	_eq([trim.get_active_material(0), trim.get_active_material(1)], [mats["trim"], mats["trim"]], "options/the sign's board is black again")
	var fresh := {"tint": Color.WHITE, "finish_tile": Vector2.ZERO, "cove": 0.0, "roughness": SET_SCRIPT.PT_ROUGHNESS}
	for part: String in own:
		var changed: Array = []
		for i in watched.size():
			# null: nobody had touched it, and the shader's default is the room's own.
			var was: Variant = own[part][i] if own[part][i] != null else fresh[watched[i]]
			if at.call(part, watched[i]) != was:
				changed.append([watched[i], at.call(part, watched[i]), was])
		_eq(changed, [], "options/%s is the room's own again" % part)
	_eq(wet.map(func(part: String) -> Variant: return at.call(part, "rain")), [null, null, null, null], "options/and it rains")
	_ok(playing.call()["rain"] and playing.call()["neon_buzz"], "options/and is heard", str(playing.call()))
	room.queue_free()
	await get_tree().process_frame


## Triangles, by surface.
func _surface_sizes(mesh: Mesh) -> Array:
	return range(mesh.get_surface_count()).map(func(i: int) -> int: return (mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3)


## Of the points a surface's triangles use (it shares the other's arrays).
func _bounds(mesh: Mesh, surface: int) -> AABB:
	var arrays := mesh.surface_get_arrays(surface)
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var out := AABB(at[index[0]], Vector3.ZERO)
	for i in index:
		out = out.expand(at[i])
	return out


## A picture's average color, in linear light and written back as sRGB: gen_room_finishes.py --means.
func _mean(path: String) -> Color:
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	img.convert(Image.FORMAT_RGB8)
	var sum := Vector3.ZERO
	var n := 0
	for y in range(0, img.get_height(), 4):
		for x in range(0, img.get_width(), 4):
			var c := img.get_pixel(x, y).srgb_to_linear()
			sum += Vector3(c.r, c.g, c.b)
			n += 1
	sum /= n
	return Color(sum.x, sum.y, sum.z).linear_to_srgb()


# --- flat/ ----------------------------------------------------------------------

## Shadows off on a desktop: the shell from its bake alone, live both ways; the lights stay for what stands in the room.
func _flat() -> void:
	if not _wanted("flat/"):
		return
	var qm := get_node("/root/QualityManager")
	var was: int = qm.get("shadow_quality")
	qm.set("shadow_quality", 2)
	qm.call("apply_shadow_quality")
	var set_node := (load(SET_SCENE) as PackedScene).instantiate() as Node3D
	add_child(set_node)
	await get_tree().process_frame
	for step: Array in [[2, false, "Shadows on"], [0, true, "Shadows off, live"], [2, false, "Shadows back on"]]:
		qm.set("shadow_quality", step[0])
		qm.call("apply_shadow_quality")
		var flat: bool = step[1]
		var mats: Dictionary = set_node.get("_mats")
		var lit := 0
		for part: String in SET_SCRIPT.BAKED:
			lit += 1 if (mats[part] as ShaderMaterial).shader.resource_path.ends_with("_shadowed.gdshader") else 0
		_eq(lit, 0 if flat else SET_SCRIPT.BAKED.size(), "flat/%s: baked surfaces on the lit shader" % step[2])
		var twins := 0
		var lamps := 0
		for l: Light3D in set_node.get("_lights"):
			if l.visible:
				twins += int(l.has_meta("twin"))
				lamps += int(not l.has_meta("twin"))
		_ok((twins == 0) == flat, "flat/%s: the twins are %s" % [step[2], "off" if flat else "on"], str(twins))
		_ok(lamps > 0, "flat/%s: the lights still light what stands in the room" % step[2])
	set_node.queue_free()
	await get_tree().process_frame
	qm.set("shadow_quality", was)
	qm.call("apply_shadow_quality")


# --- catalog/ -------------------------------------------------------------------

func _catalog() -> void:
	if not _wanted("catalog/"):
		return
	_eq(RoomCatalog.path_of("arcade"), ROOM_SCENE, "catalog/the arcade is the Starlight Arcade")
	_eq(RoomCatalog.title_of("arcade"), "STARLIGHT ARCADE", "catalog/loading title")
	_ok(RoomCatalog.has_slots("arcade"), "catalog/keeps slots")
	_ok(not RoomCatalog.is_mod_room("arcade"), "catalog/a shipped room, not a mod's")
	_ok(ResourceLoader.exists(ROOM_SCENE), "catalog/the scene is there")
	_ok(not ResourceLoader.exists("res://Scenes/MainScene.tscn"), "catalog/the old room's scene is gone")


# --- scene/ ---------------------------------------------------------------------

func _room_scene() -> void:
	if not _wanted("scene/"):
		return
	var src := FileAccess.get_file_as_string(ROOM_SCENE)
	_ok(src.contains('scene_id = "arcade"'), "scene/its root says it is the arcade")
	_ok(src.contains('[node name="OldArcade" parent="."'), "scene/the old arcade stands in it")
	_ok(src.contains('door_path = NodePath("../Set/ExitDoor")'), "scene/behind the set's staff door")
	# A save names a plug's socket by Outlets/<name>/TopPort: the six outlets keep their names.
	for i in 6:
		_ok(src.contains('[node name="Outlet%d" parent="Outlets"' % i), "scene/outlet %d keeps its name" % i)
	_ok(src.contains('group = &"starlight_spots"') and src.contains('group = &"starlight_house"'),
		"scene/the two switch gangs drive the set's groups")


## A property the room scene gives one of its nodes, read off the packed scene without instancing it.
func _authored(node_name: String, prop: String) -> Variant:
	var state := (load(ROOM_SCENE) as PackedScene).get_state()
	for i in state.get_node_count():
		if state.get_node_name(i) != node_name:
			continue
		for p in state.get_node_property_count(i):
			if state.get_node_property_name(i, p) == prop:
				return state.get_node_property_value(i, p)
	return null


# --- migrate/ ------------------------------------------------------------------

const MIG_DIR := "user://__starlight_room_tests"


func _write_json(path: String, data: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()


func _rm_tree(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_rm_tree(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _migration() -> void:
	if not _wanted("migrate/"):
		return
	_eq(RoomMigration.current_id("xenu.starlightarcade:arcade"), "arcade", "migrate/the mod's room id means the arcade")
	_eq(RoomMigration.current_id("bedroom"), "bedroom", "migrate/any other id is itself")
	_rm_tree(MIG_DIR)
	var old := MIG_DIR.path_join("xenu.starlightarcade:arcade".uri_encode())
	var new := MIG_DIR.path_join("arcade")
	# The mod room: an autosave with a picture and a carry; the arcade: its own autosave, under an id the mod's
	# second slot also has.
	_write_json(old.path_join("manifest.json"), {"version": 2, "slots": [
		{"id": "aaaa0001", "name": "Autosave"}, {"id": "bbbb0002", "name": "Party"}]})
	_write_json(old.path_join("aaaa0001.json"), {"objects": [], "mark": "starlight autosave"})
	_write_json(old.path_join("aaaa0001.png"), {})
	_write_json(old.path_join("bbbb0002.json"), {"objects": [], "mark": "starlight party"})
	_write_json(old.path_join("_carry.json"), {"objects": []})
	_write_json(new.path_join("manifest.json"), {"version": 2, "slots": [{"id": "bbbb0002", "name": "Autosave"}]})
	_write_json(new.path_join("bbbb0002.json"), {"objects": [], "mark": "old arcade"})

	var report := RoomMigration.run(MIG_DIR)
	_eq((report["moved"] as Array).size(), 2, "migrate/both slots moved")
	_eq((report["failed"] as Array).size(), 0, "migrate/nothing failed")
	_ok(not DirAccess.dir_exists_absolute(old), "migrate/the old folder is gone once empty")
	var m := JsonStore.read_dict(new.path_join("manifest.json"))
	var by_name := {}
	for s: Variant in m.get("slots", []):
		by_name[str((s as Dictionary)["name"])] = str((s as Dictionary)["id"])
	_ok(by_name.has("Autosave") and by_name.has("Autosave" + RoomMigration.OLD_SUFFIX) and by_name.has("Party"),
		"migrate/merged, the old room's same-named slot marked", str(by_name))
	_eq(by_name.get("Autosave", ""), "aaaa0001", "migrate/a free id is kept")
	_eq(by_name.get("Autosave" + RoomMigration.OLD_SUFFIX, ""), "bbbb0002", "migrate/the arcade's own slot is untouched")
	var party := str(by_name.get("Party", ""))
	_ok(party != "bbbb0002" and party.length() == 8, "migrate/a taken id is renamed", party)
	_eq(str(JsonStore.read_dict(new.path_join(party + ".json")).get("mark", "")), "starlight party",
		"migrate/the renamed slot's file moved under its new id")
	_eq(str(JsonStore.read_dict(new.path_join("bbbb0002.json")).get("mark", "")), "old arcade",
		"migrate/the arcade's file was not overwritten")
	_ok(FileAccess.file_exists(new.path_join("aaaa0001.png")), "migrate/the slot's picture came with it")
	_ok(FileAccess.file_exists(new.path_join("_carry.json")), "migrate/the carry came with it")
	var again := RoomMigration.run(MIG_DIR)
	_eq((again["moved"] as Array).size(), 0, "migrate/a second run does nothing")
	_rm_tree(MIG_DIR)


# --- backroom/ ------------------------------------------------------------------

func _backroom() -> void:
	if not _wanted("backroom/"):
		return
	var room := Node3D.new()
	room.name = "Room"
	add_child(room)
	var set_node := (load(SET_SCENE) as PackedScene).instantiate() as Node3D
	set_node.name = "Set"
	room.add_child(set_node)
	var back := (load(BACKROOM_SCENE) as PackedScene).instantiate() as Node3D
	back.set("door_path", NodePath("../Set/ExitDoor"))
	back.transform = _authored("OldArcade", "transform") as Transform3D
	room.add_child(back)
	await get_tree().process_frame
	await get_tree().process_frame

	var door := set_node.get_node_or_null("ExitDoor")
	_ok(door != null and door.has_method("open_to"), "backroom/the set builds the staff door")
	# The glass blends and is drawn BEFORE what stands in the room: at a priority above 0 its rain and reflection
	# lay over the spawn menu opened in front of the doors (the menu's panel blends too, and writes no depth).
	var set_mats: Dictionary = set_node.get("_mats")
	_ok(set_mats.has("glass") and (set_mats["glass"] as ShaderMaterial).render_priority < 0,
		"backroom/the glass is drawn before the room's own blended things")
	_ok(not back.visible, "backroom/hidden while the door is shut")

	# Its own layer, and nothing of the Starlight's lights reaches it.
	var stray := 0
	var meshes := 0
	for n: Node in back.find_children("*", "GeometryInstance3D", true, false):
		meshes += 1
		if (n as GeometryInstance3D).layers != BACKROOM_SCRIPT.LAYER:
			stray += 1
	_ok(meshes > 20 and stray == 0, "backroom/every mesh on its own layer", "%d meshes, %d off it" % [meshes, stray])
	var lamps := 0
	for n: Node in back.find_children("*", "Light3D", true, false):
		lamps += 1
		_eq((n as Light3D).light_cull_mask, BACKROOM_SCRIPT.LAYER, "backroom/lamp %s lights only the old room" % n.name)
	_ok(lamps >= 7, "backroom/its four ceiling lamps and three neon", str(lamps))
	var reaching := 0
	for n: Node in set_node.get_children():
		if n is Light3D and ((n as Light3D).light_cull_mask & SET_SCRIPT.BACKROOM_LAYER) != 0:
			reaching += 1
	_eq(reaching, 0, "backroom/no Starlight lamp reaches the old room")
	_eq(SET_SCRIPT.BACKROOM_LAYER, BACKROOM_SCRIPT.LAYER, "backroom/the set and the old room agree on its layer")

	# The doorway: the old room's own (1.2 m wide, centered) faces the staff door, its wall behind ours.
	var gap := back.global_transform * Vector3(0, 1.0, -5.0)
	_ok(absf(gap.x - door.global_position.x) < 0.01, "backroom/its doorway lines up with the staff door",
		"doorway x %.3f, door x %.3f" % [gap.x, door.global_position.x])
	_ok(gap.z < door.global_position.z, "backroom/it stands behind the door", "%.3f vs %.3f" % [gap.z, door.global_position.z])
	# Its north wall stands BEHIND ours, never in the same slab: its outer face once lay on our wall's own face,
	# and the two z-fought across the whole back wall whenever the door was open. Our wall's face is the room side
	# of the collider over the door; the old wall's face toward us is the max z of its north wall pieces.
	var head: Array = []
	for c: Variant in (JSON.parse_string(FileAccess.get_file_as_string(ROOM_DATA)) as Dictionary)["colliders"]:
		if (c as Array)[0] == "wall_n_head":
			head = c
	_ok(not head.is_empty(), "backroom/the room data has the wall over the staff door")
	if not head.is_empty():
		var our_face := float(head[1][2]) + float(head[2][2]) / 2.0
		var their_face := -INF
		for wall_name: String in ["NorthWallL", "NorthWallR", "NorthWallTop"]:
			var mi := back.get_node_or_null("Room/" + wall_name) as MeshInstance3D
			if mi != null:
				their_face = maxf(their_face, (mi.global_transform * mi.get_aabb()).end.z)
		_ok(their_face < our_face - 0.1, "backroom/its north wall stands behind ours, never on our wall's face",
			"their face z %.3f, ours %.3f" % [their_face, our_face])
		# ...and its carpet reaches our wall's face, so the threshold behind the door is not a hole.
		var floor_mi := back.get_node_or_null("Floor/MeshInstance3D") as MeshInstance3D
		var floor_end := (floor_mi.global_transform * floor_mi.get_aabb()).end.z if floor_mi != null else -INF
		_ok(absf(floor_end - our_face) < 0.01, "backroom/its carpet reaches the staff door's threshold",
			"floor z %.3f, wall face %.3f" % [floor_end, our_face])

	if door != null:
		door.call("open_to", 30.0, false)
		await _wait_until(func() -> bool: return back.visible, 2.0)
		_ok(back.visible, "backroom/shown once the door opens")
		door.call("close", false)
		await _wait_until(func() -> bool: return not back.visible, 2.0)
		_ok(not back.visible, "backroom/hidden again once it is shut")
	room.queue_free()
	await get_tree().process_frame
