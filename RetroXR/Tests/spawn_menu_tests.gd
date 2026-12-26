## spawn_menu_tests — the spawn menu's logic, without its rendering.
##
## spawn_view.gd and options_view.gd are the two largest files in the project
## (2,875 and 2,130 lines) and had no coverage. Most of that is widget assembly
## that only means anything on a GPU, and this suite deliberately does not touch
## it: the menu lives in a Viewport2Din3D, and driving that headless hangs
## rather than fails — the same trap scene_tests avoids by never running a real
## transition.
##
## What IS covered is the part that decides what the player is shown: the
## drill-down browser's filter, which systems get a Cartridges tile, and the four
## formatters whose output is read off a panel and whose boundaries are easy to
## get wrong by one.
##
##   "$godot" --headless --path RetroXR res://Tests/spawn_menu_tests.tscn
##   "$godot" --headless --path RetroXR res://Tests/spawn_menu_tests.tscn -- --only=filter
extends "res://Tests/test_suite.gd"

var _only := ""
var _spawned: Array[Node] = []


func _ready() -> void:
	suite_tag = "menu"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			_only = arg.substr("--only=".length())
	get_tree().create_timer(60.0).timeout.connect(func() -> void:
		push_error("[menu] TIMEOUT")
		get_tree().quit(1))

	await _group_filter()
	await _group_refresh_detail()
	await _group_cartridges()
	_group_counts()
	_group_tokens()
	await _group_menu_grab()
	_group_stick_click()
	await _group_typing_hidden()
	_group_parse_token()
	await _group_colors()
	_group_formats()
	_group_fit()
	_group_tvs()
	await _group_hold()
	await _group_delete()
	_group_discs()
	await _group_variants()
	await _group_toasts()
	await _group_owed()
	await _group_rows()
	await _group_art()
	await _group_scroll()
	await _group_keep()
	_group_art_lookup()
	await _group_idle()
	await _group_tiles()
	await _group_makers()
	await _group_local_counts()
	_group_frame_cap()
	await _group_trash()
	await _group_item_delete()
	await _group_objects()
	await _group_locate()
	await _group_media_list()
	await _group_media_tiles()
	await _group_books_sides()
	await _group_media_sides()
	await _group_poster_sides()
	await _group_spawn_form()
	await _group_case_rows()
	_group_copy()
	_group_shipped()
	_group_previews()
	_group_screen_text()
	await _group_copy_fonts()
	_group_name_regions()
	_group_variant_meta()
	await _group_review()
	await _group_wanted()
	_group_cards()

	for n: Node in _spawned:
		if is_instance_valid(n):
			n.queue_free()
	_finish()


# ── Harness ───────────────────────────────────────────────────────────────────

## Group filter on the check's own name. TestSuite._ok asks it, so a check
## outside the --only group is neither run nor counted.
func _wanted(what: String) -> bool:
	return _only.is_empty() or what.begins_with(_only)

# ── cards/ — what a system's card offers (the owner's list, 2026-12-14) ──────

func _card_labels(systemid: String) -> Array:
	var out: Array = []
	for item: Dictionary in SpawnCatalog.items_for(systemid):
		out.append(str(item.get("label", "")))
	return out


func _group_cards() -> void:
	if not _wanted("cards/"):
		return
	# No Primitive Controller beside a pad of the card's own, a console wired to its
	# pads, or controls built into the console.
	for sid: String in ["virtualboy", "wii", "sega_pico"]:
		var labels := _card_labels(sid)
		_ok(not labels.is_empty() and not labels.has("Primitive Controller"),
			"cards/%s: no Primitive Controller beside its own controls" % sid, str(labels))
	_ok(_card_labels("genesis").has("Primitive Controller"),
		"cards/a card with no pad of its own still offers it (the control)")
	# A signal adapter is a piece of a lead: a system's page lists it under Cables, where an
	# accessory named "Adapter" (the Broadband Adapter) is not.
	var sec := func(label: String, token: String) -> String:
		return SpawnMenuSpawnView._system_section({"label": label, "spawn": token}, token, false)
	_eq([sec.call("Phono to S-Video Adapter", "rca_svideo_adapter"), sec.call("S-Video to Phono Adapter", "svideo_rca_adapter"),
			sec.call("Broadband Adapter", "expansion:gamecube_broadband_adapter")],
		["Cables", "Cables", "Controllers and Accessories"], "cards/signal adapters are under Cables, an accessory adapter is not")
	var wired_row := {"id": "t.wired", "script": "res://Scripts/Objects/system_models/famicom_model.gd"}
	_ok(SpawnCatalog._wired_to_pads(wired_row), "cards/a model wired to its pads (the Famicom's) is read as owning one")
	_ok(not SpawnCatalog._wired_to_pads({"id": "t.plain", "script": "res://Scripts/Objects/systems/system_model.gd"}),
		"cards/a model with none is not")
	# The LAN on every platform that played on one.
	for sid: String in ["xbox", "dreamcast"]:
		var labels := _card_labels(sid)
		_ok(labels.has("Ethernet Cable") and labels.has("Ethernet Hub"),
			"cards/%s: the Ethernet cable and hub" % sid, str(labels))
	# The Dreamcast's one socket is Sega's AV OUT: its own Stereo AV Cable, never the generic phono lead.
	var dc := _card_labels("dreamcast")
	_ok(dc.has("Stereo AV Cable") and not dc.has("Composite Cable"),
		"cards/dreamcast: Sega's AV cable and not the generic composite one", str(dc))
	# A figure shelf's library is no platform tile (as the VMU's and PocketStation's).
	for fid: String in [FigureShelves.AMIIBO, FigureShelves.INFINITY, FigureShelves.DIMENSIONS]:
		_ok(SpawnMenuSpawnView.NOT_SYSTEM_TILES.has(fid), "cards/%s has no system tile" % fid)
	# A R.O.B. set's tile says so when it will go onto the R.O.B. near the spawn point.
	var view := SpawnMenuSpawnView.new()
	view.set_rob_near(func(_t: String) -> bool: return true)
	_ok(not view._good_note("rob_gyro_set").is_empty() and not view._good_note("rob_block_set").is_empty(),
		"cards/a R.O.B. near: the Gyro and Block Set tiles say they go onto it")
	_ok(view._good_note("nes_controller").is_empty(), "cards/and no other tile does")
	view.set_rob_near(func(_t: String) -> bool: return false)
	_ok(view._good_note("rob_gyro_set").is_empty(), "cards/no R.O.B. near: no note")
	# Asked again after the page was built (the menu keeps its pages: a robot spawned
	# after it never lit the tile). A tile row carries its label hidden, and the
	# refresh shows and hides it; a list row's text gains and loses the line.
	var near := [false]
	view.set_rob_near(func(_t: String) -> bool: return near[0])
	var tile := Button.new()
	tile.set_meta(SpawnMenuSpawnView.META_SPAWN_TOKEN, "rob_gyro_set")
	tile.set_meta(SpawnMenuSpawnView.META_TILE_GOOD_CAN, true)
	var label := Label.new()
	label.name = "TileGoodNote"
	label.visible = false
	tile.add_child(label)
	view._set_good_note(tile, view._good_note("rob_gyro_set"), true)
	near[0] = true
	view._set_good_note(tile, view._good_note("rob_gyro_set"), true)
	_ok(label.visible and label.text == "Goes onto the R.O.B." and tile.tooltip_text == label.text,
		"cards/a robot arriving after the page was built lights the set's tile", "visible %s, '%s'" % [label.visible, label.text])
	near[0] = false
	view._set_good_note(tile, view._good_note("rob_gyro_set"), true)
	_ok(not label.visible and tile.tooltip_text.is_empty() and not tile.has_meta(SpawnMenuSpawnView.META_TILE_GOOD_NOTE),
		"cards/and the robot gone, the line goes off again")
	var row := Button.new()
	row.text = "Gyro Set (Gyromite)"
	near[0] = true
	view._set_good_note(row, view._good_note("rob_gyro_set"), false)
	view._set_good_note(row, view._good_note("rob_gyro_set"), false)
	near[0] = false
	view._set_good_note(row, view._good_note("rob_gyro_set"), false)
	_ok(row.text == "Gyro Set (Gyromite)", "cards/a list row's text takes the line on and off whole", "'%s'" % row.text)
	tile.free()
	row.free()
	view.free()


# ── copy/ — a tile's thing from a saved copy of what it draws ─────────────────

## MenuThumbBaker.make_twin: every drawn mesh where it stands in the thing's
## frame, nothing that runs or collides, nothing hidden, no rope or top_level
## part (a tile hides those), and it survives being saved as a scene.
func _group_copy() -> void:
	var thing := RigidBody3D.new()
	var box := BoxMesh.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.8, 0.1, 0.1)
	var arm := Node3D.new()
	arm.position = Vector3(0.1, 0.2, 0.0)
	arm.rotation = Vector3(0.0, 0.5, 0.0)
	thing.add_child(arm)
	var shown := MeshInstance3D.new()
	shown.mesh = box
	shown.material_override = mat
	shown.position = Vector3(0.0, 0.05, 0.0)
	arm.add_child(shown)
	shown.add_child(CollisionShape3D.new())
	var hidden_branch := Node3D.new()
	hidden_branch.visible = false
	thing.add_child(hidden_branch)
	var unseen := MeshInstance3D.new()
	unseen.mesh = box
	hidden_branch.add_child(unseen)
	var loose := MeshInstance3D.new()
	loose.mesh = box
	loose.top_level = true
	thing.add_child(loose)
	var empty := MeshInstance3D.new()
	thing.add_child(empty)
	var shape := CollisionShape3D.new()
	thing.add_child(shape)
	var label := Label3D.new()
	label.text = "copy"
	label.position = Vector3(0.0, 0.3, 0.0)
	thing.add_child(label)
	var plain_box := MenuThumbBaker.visual_box(thing)
	# A held thing's tooltip: a HeldHint (top_level, as it trails the hand) with its sprite, and one not top_level.
	# A captive pad's "Drop" hint was copied into the Intellivision's tile (2026-12-14).
	for trails: bool in [true, false]:
		var hint := HeldHint.new()
		hint.top_level = trails
		var sprite := Sprite3D.new()
		sprite.texture = PlaceholderTexture2D.new()
		sprite.position = Vector3(0.0, 3.0, 0.0)
		hint.add_child(sprite)
		arm.add_child(hint)
	var hint_box := MenuThumbBaker.visual_box(thing)
	_ok(hint_box.is_equal_approx(plain_box), "copy/no tooltip counts in the thing's box (%s, without %s)" % [str(hint_box), str(plain_box)])
	var copy := MenuThumbBaker.make_twin(thing)
	_ok(copy != null and copy.get_child_count() == 2,
		"copy/the drawn mesh and the label are copied; the hidden, top_level and empty ones, the tooltips' sprites and the shape are not",
		str(copy.get_children() if copy != null else []))
	if copy == null or copy.get_child_count() != 2:
		thing.free()
		return
	var part := copy.get_child(0) as MeshInstance3D
	var label_copy := copy.get_child(1) as Label3D
	_ok(part != null and part.transform.is_equal_approx(arm.transform * shown.transform) and part.mesh == box
			and part.material_override == mat,
		"copy/a part stands where it stood in the thing's frame, with its own mesh and material")
	_ok(part != null and part.get_child_count() == 0 and part.get_script() == null and part.owner == copy,
		"copy/nothing under a part (its shape is gone), no script, and owned by the copy")
	_ok(label_copy != null and label_copy.text == "copy" and label_copy.position.is_equal_approx(label.position),
		"copy/a label keeps its text and place")
	var packed := PackedScene.new()
	_ok(packed.pack(copy) == OK, "copy/it packs as a scene")
	var again := packed.instantiate() as Node3D
	_ok(again != null and again.get_child_count() == 2 and (again.get_child(0) as MeshInstance3D).mesh != null,
		"copy/and comes back from the scene with its parts")
	if again != null:
		again.free()
	copy.free()
	thing.free()
	_ok(MenuThumbBaker._twin_name("thing:abc") == MenuThumbBaker._twin_name("abc")
			and MenuThumbBaker._twin_name("abc") != MenuThumbBaker._twin_name("abd"),
		"copy/a tile's thing and its picture share a copy, and another key has its own")


# ── flags/ — a game with nothing scraped wears the region its file name says ──

# ── review/ — what a review of the shipped copies found ─────────────────────

func _group_review() -> void:
	# A kind proved slow still takes its SHIPPED copy: the check came first, and a
	# shipped NES controller was failed for the run without its scene being read.
	# Headset rules as they are with Build 3D Tiles Right Away off (it is on by default).
	var build_now_was := AppPrefs.tiles_build_now
	AppPrefs.tiles_build_now = false
	MenuThumbBaker.curtain_only = 1
	MenuThumbBaker.curtain_up = 0
	var baker := MenuThumbBaker.new()
	add_child(baker)
	var taken: Array = []
	baker.add_taker(func(_job: Dictionary, thing: Node3D) -> bool:
		taken.append(thing)
		return true)
	var token := "nes_controller"
	var kind := int(SpawnCatalog.parse_token(token)["kind"])
	baker._costs["token|%d" % kind] = [4, 4]
	var key := "thing:" + baker._token_key(token)
	var shipped := MenuThumbBaker.has_shipped_copy(token)
	_ok(shipped, "review/the NES controller ships a copy")
	if shipped:
		var done := [false]
		var run := func() -> void:
			await baker._bake({"key": key, "rom_path": "token:" + token, "systemid": "", "label": "",
				"as_case": false, "token": token, "only_thing": true})
			done[0] = true
		run.call()
		for i in 300:
			if done[0]:
				break
			await get_tree().process_frame
		_ok(done[0] and taken.size() == 1 and not baker._failed.has(key),
			"review/a slow kind still stands its shipped copy", "taken %d, failed %s" % [taken.size(), baker._failed.has(key)])
		for t: Variant in taken:
			if is_instance_valid(t):
				(t as Node).queue_free()
	# The outlet region is in a token's key, and a key kept from another region is
	# not handed out (a UK tile took a Japanese strip's copy).
	var saved_region := AppPrefs.mains_region
	AppPrefs.mains_region = "jpn"
	var japan := baker._token_key("power_strip")
	AppPrefs.mains_region = "ukv"
	var uk := baker._token_key("power_strip")
	AppPrefs.mains_region = saved_region
	_ok(japan != uk, "review/a token's key follows the outlet region")
	AppPrefs.tiles_build_now = build_now_was
	MenuThumbBaker.curtain_only = -1
	MenuThumbBaker.curtain_up = -1
	baker.queue_free()
	# A game's art changed: the stage lets go of the cartridge it held for it.
	var stage := MenuTileStage.new()
	add_child(stage)
	var cart := Node3D.new()
	stage.add_child(cart)
	var held_key := MenuTileStage.key_of("C:/roms/n64/Mario Kart 64 (USA).z64", false)
	stage._things[held_key] = {"thing": cart, "box": AABB(), "kind": "cartridge"}
	stage._things["C:/roms/n64/Other (USA).z64|false"] = {"thing": null, "box": AABB(), "kind": "cartridge"}
	stage._baker = MenuThumbBaker.new()
	stage.forget_rom("Mario Kart 64 (USA).z64")
	_ok(not stage._things.has(held_key) and cart.is_queued_for_deletion()
			and stage._things.has("C:/roms/n64/Other (USA).z64|false"),
		"review/a scraped label lets go of that game's held cartridge, and only that one")
	stage._baker.free()
	stage.queue_free()
	await get_tree().process_frame


func _group_variant_meta() -> void:
	# A thing with a model_variant of its own is given its color there AND as the
	# meta a mod's dress reads (docs/modding.md): with the property alone, an
	# orange GunCon came out gray.
	var owned := GDScript.new()
	owned.source_code = "extends Node3D
var model_variant := \"\"
"
	owned.reload()
	var gun := Node3D.new()
	gun.set_script(owned)
	SystemModelRegistry.set_variant_of(gun, "us_orange")
	_ok(str(gun.get("model_variant")) == "us_orange" and str(gun.get_meta("model_variant", "")) == "us_orange",
		"variants/a thing with its own model_variant gets the meta too")
	SystemModelRegistry.set_variant_of(gun, "")
	_ok(not gun.has_meta("model_variant"), "variants/and as it comes, none")
	gun.free()
	var plain := Node3D.new()
	SystemModelRegistry.set_variant_of(plain, "jp_black")
	_ok(SystemModelRegistry.variant_of(plain) == "jp_black", "variants/a plain thing keeps it as the meta")
	plain.free()


func _group_name_regions() -> void:
	_ok(MenuIcons.regions_in_name("Crash Bandicoot 3 (Japan).chd") == PackedStringArray(["japan"]),
		"flags/a Japanese file is Japan")
	_ok(MenuIcons.regions_in_name("Final Fantasy VII (USA) (Disc 2).chd") == PackedStringArray(["usa"]),
		"flags/the region group, not the disc's")
	_ok(MenuIcons.regions_in_name("Game (USA, Europe) (En,Fr,De).zip") == PackedStringArray(["usa", "europe"]),
		"flags/every region in the first group naming any")
	_ok(MenuIcons.regions_in_name("Game (En,Fr,De).zip").is_empty(),
		"flags/a languages group is not France and Germany")
	_ok(MenuIcons.regions_in_name("Game (Disc 1).chd").is_empty(), "flags/a name with no region says none")
	_ok(not MenuIcons.region_flags(MenuIcons.regions_in_name("Game (Japan).chd")).is_empty(),
		"flags/and the region it says has a flag")


# ── shipped/ — the game ships its things' copies, each mesh and texture once ─

## MenuCopyShipper: two copies drawing the same mesh refer to ONE file of it,
## a painted texture with no file of its own is written as a part too, and a
## copy read back draws what it drew. Written to a scratch folder in user://.
func _group_shipped() -> void:
	var scratch := "user://menu_ship_test"
	var dir := ProjectSettings.globalize_path(scratch)
	DirAccess.make_dir_recursive_absolute(dir.path_join("parts"))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.add_vertex(Vector3.ZERO)
	st.add_vertex(Vector3.RIGHT)
	st.add_vertex(Vector3.UP)
	var mesh := st.commit()
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.6, 0.9))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mesh.surface_set_material(0, mat)
	var copies: Array[Node3D] = []
	for i in 2:
		var root := Node3D.new()
		var part := MeshInstance3D.new()
		part.mesh = mesh
		root.add_child(part)
		part.owner = root
		copies.append(root)
	var shipper := MenuCopyShipper.new()
	shipper.parts = scratch.path_join("parts")
	var a_ok := shipper.ship(copies[0], scratch.path_join("a.scn")) == OK
	var b_ok := shipper.ship(copies[1], scratch.path_join("b.scn")) == OK
	var files := DirAccess.get_files_at(dir.path_join("parts"))
	_ok(a_ok and b_ok and files.size() == 2 and shipper.wrote_parts == 2,
		"shipped/two copies of one mesh write it once, and its painted texture once", str(files))
	var back := (ResourceLoader.load(scratch.path_join("b.scn"), "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene)
	var made := back.instantiate() if back != null else null
	var drawn := made.get_child(0) as MeshInstance3D if made != null and made.get_child_count() > 0 else null
	_ok(drawn != null and drawn.mesh != null and drawn.mesh.resource_path.begins_with(scratch.path_join("parts"))
			and drawn.mesh.get_surface_count() == 1,
		"shipped/a copy read back draws the mesh from its part file")
	var tex := (drawn.mesh.surface_get_material(0) as StandardMaterial3D).albedo_texture if drawn != null else null
	_ok(tex is PortableCompressedTexture2D and tex.get_width() == 8,
		"shipped/a painted texture comes back from its part, the size it was")
	if made != null:
		made.free()
	for c in copies:
		c.free()
	for sub in ["parts", ""]:
		for f in DirAccess.get_files_at(dir.path_join(sub)):
			DirAccess.remove_absolute(dir.path_join(sub).path_join(f))
	DirAccess.remove_absolute(dir.path_join("parts"))
	DirAccess.remove_absolute(dir)
	# A mod that changes a shipped thing's look takes its shipped copy and picture
	# away: by a hook on one of its classes, an id its token names, or a file it
	# loads. Its copy of this machine is keyed by those mods alone.
	var saved_manifest := MenuThumbBaker._manifest
	var saved_read := MenuThumbBaker._manifest_read
	MenuThumbBaker._manifest = {
		"nes_controller": {"c": PackedStringArray(["Node3D", "NesController"]), "l": PackedStringArray(["res://pad.glb"])},
		"as:usa:power_brick:nes_ac_adapter": {"c": PackedStringArray(["Node3D"]), "l": PackedStringArray()},
		"table": {"c": PackedStringArray(["Node3D", "Table"]), "l": PackedStringArray(["res://table.glb"])}}
	MenuThumbBaker._manifest_read = true
	MenuThumbBaker.touch_override = {"classes": {"NesController": {"xenu.nespad": true}},
		"ids": {"nes_ac_adapter": "xenu.bricks"}, "shadowed": {"res://table.glb": "xenu.files"},
		"versions": {"xenu.nespad": "xenu.nespad@1.2.0", "xenu.bricks": "xenu.bricks@0.1.0"}}
	_ok(MenuThumbBaker.mods_touching("nes_controller") == PackedStringArray(["xenu.nespad@1.2.0"]),
		"shipped/a mod hooking one of a thing's classes changes it", str(MenuThumbBaker.mods_touching("nes_controller")))
	_ok(MenuThumbBaker.mods_touching("as:usa:power_brick:nes_ac_adapter") == PackedStringArray(["xenu.bricks@0.1.0"]),
		"shipped/a mod overriding an id its token names changes it")
	_ok(MenuThumbBaker.mods_touching("table") == PackedStringArray(["xenu.files"]),
		"shipped/a mod replacing a file it loads changes it")
	_ok(MenuThumbBaker.mods_touching("power_strip").is_empty(),
		"shipped/a thing no mod touches keeps its shipped copy")
	MenuThumbBaker.touch_override = {"classes": {"RetroSystem": {"xenu.other": true}}, "ids": {}, "shadowed": {},
		"versions": {"xenu.other": "xenu.other@1.0.0"}}
	_ok(MenuThumbBaker.mods_touching("nes_controller").is_empty(),
		"shipped/a mod hooking another class leaves it alone")
	var keyer := MenuThumbBaker.new()
	var alone := keyer._token_key("nes_controller")
	MenuThumbBaker.touch_override = {"classes": {"RetroSystem": {"xenu.other": true}, "Table": {"xenu.more": true}},
		"ids": {}, "shadowed": {}, "versions": {}}
	_ok(keyer._token_key("nes_controller") == alone,
		"shipped/a mod that does not touch a thing leaves its copy's key as it was")
	MenuThumbBaker.touch_override = {"classes": {"NesController": {"xenu.nespad": true}}, "ids": {}, "shadowed": {},
		"versions": {}}
	_ok(keyer._token_key("nes_controller") != alone, "shipped/one that touches it gives it a key of its own")
	keyer.free()
	var thing := Node3D.new()
	var named := MenuThumbBaker.hook_names(thing)
	_ok(named.has("Node3D") and named.has("Node") and named.has("Object"),
		"shipped/a thing is written down by its engine classes too")
	thing.free()
	# A thing whose look takes the outlet region is built here when the player's is
	# not the one it was shipped for; a token naming its own region never is.
	var saved_region := MenuThumbBaker._manifest_region
	MenuThumbBaker.touch_override = {"classes": {}, "ids": {}, "shadowed": {}, "versions": {}}
	MenuThumbBaker._manifest["power_strip"] = {"c": PackedStringArray(), "l": PackedStringArray(), "r": true}
	MenuThumbBaker._manifest["as:jpn:power_brick:hvc_ac_adapter"] = {"c": PackedStringArray(), "l": PackedStringArray(), "r": true}
	MenuThumbBaker._manifest_region = AppPrefs.mains_region
	_ok(not MenuThumbBaker.region_bound("power_strip"), "shipped/a region-bound thing in its own region is shipped")
	MenuThumbBaker._manifest_region = "not-" + AppPrefs.mains_region
	_ok(MenuThumbBaker.region_bound("power_strip") and MenuThumbBaker.needs_own_build("power_strip"),
		"shipped/in another region it is built here")
	_ok(not MenuThumbBaker.region_bound("as:jpn:power_brick:hvc_ac_adapter"),
		"shipped/a token naming its own region is not region-bound")
	_ok(not MenuThumbBaker.region_bound("table"), "shipped/a thing that never reads the region is not")
	MenuThumbBaker._manifest_region = saved_region
	var reader := Node3D.new()
	var region_script := GDScript.new()
	region_script.source_code = "extends Node3D
func f() -> String:
	return AppPrefs.mains_region
"
	region_script.reload()
	var inner := Node3D.new()
	inner.set_script(region_script)
	reader.add_child(inner)
	_ok(MenuThumbBaker.reads_region(reader), "shipped/a thing with a script reading the region is found")
	inner.set_script(null)
	_ok(not MenuThumbBaker.reads_region(reader), "shipped/and one without is not")
	reader.free()
	MenuThumbBaker.touch_override = null
	MenuThumbBaker._manifest = saved_manifest
	MenuThumbBaker._manifest_read = saved_read
	MenuThumbBaker._touch_stamp = "-"
	MenuThumbBaker._touching.clear()
	_ok(MenuThumbBaker.shipped_copy_path("power_strip").begins_with(MenuThumbBaker.SHIPPED_COPIES)
			and MenuThumbBaker.shipped_copy_path("power_strip").ends_with(".scn")
			and MenuThumbBaker.shipped_copy_path("power_strip") != MenuThumbBaker.shipped_copy_path("power_strip2"),
		"shipped/a token's copy is filed under its own name")


# ── fonts/ — a copy carries no live font ─────────────────────────────────────

## A copy is packed and saved on a worker thread. A label in TransportGlyphs' font
## (a variation over the engine's built-in font, which has no file) was saved with
## that live font in it, its glyph cache read on the worker while the main thread
## drew with it: a Quest crashed in Label3D's glyph copy (2026-11-29).
func _group_copy_fonts() -> void:
	var thing := Node3D.new()
	var label := Label3D.new()
	label.text = TransportGlyphs.glyph("play") + " Play"
	label.font = TransportGlyphs.font()
	thing.add_child(label)
	var twin := MenuThumbBaker.make_twin(thing)
	var copied := twin.get_child(0) as Label3D if twin != null and twin.get_child_count() > 0 else null
	var font := copied.font as FontVariation if copied != null else null
	_ok(font != null and font.base_font == null,
		"fonts/a copy's label keeps its variation, with no live base font", str(copied.font if copied else null))
	_ok(font != null and font.fallbacks.size() == (TransportGlyphs.font() as FontVariation).fallbacks.size(),
		"fonts/and its symbol fallbacks, which have files")
	_ok(label.font == TransportGlyphs.font() and (label.font as FontVariation).base_font == ThemeDB.fallback_font,
		"fonts/the thing's own label is left as it was")
	var packed := PackedScene.new()
	var file := "user://copy_font_test.scn"
	var ok := packed.pack(twin) == OK and ResourceSaver.save(packed, file) == OK
	var size := FileAccess.get_file_as_bytes(file).size()
	_ok(ok and size > 0 and size < 64 * 1024,
		"fonts/saved, the copy is small: no font data in it", "%d bytes" % size)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	_ok(MenuThumbBaker.portable_font(ThemeDB.fallback_font) == null,
		"fonts/the built-in font itself is left for the default")
	# Drawn, the copy's words and symbols take the same room as the thing's: the
	# same font, by the default instead of by name.
	add_child(thing)
	add_child(twin)
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(copied.get_aabb().size.is_equal_approx(label.get_aabb().size) and label.get_aabb().size.x > 0.0,
		"fonts/the copy's label is shaped the same as the thing's", "%s vs %s" % [copied.get_aabb().size, label.get_aabb().size])
	twin.free()
	thing.free()


# ── previews/ — the copies a mod's pack ships of what it adds and changes ────

## ModPreviews: a pack's copy is taken only when the mods that shape the thing here
## are the ones it was baked with; a mod measured not to change a thing it matches
## leaves the game's copy standing; an old pack changes nothing.
func _group_previews() -> void:
	var saved_manifest := MenuThumbBaker._manifest
	var saved_read := MenuThumbBaker._manifest_read
	MenuThumbBaker._manifest = {
		"pad": {"c": PackedStringArray(["Pad", "Jack"]), "l": PackedStringArray(), "s": "game1"}}
	MenuThumbBaker._manifest_read = true
	var head := {"format": ModPreviews.FORMAT, "twin": MenuThumbBaker.TWIN_VERSION,
		"picture": MenuThumbBaker.VERSION, "region": AppPrefs.mains_region, "names": ["Pad", "Own"]}
	var shell := head.duplicate()
	shell.merge({"noop": {}, "copies": [
		{"token": "pad", "with": ["a.shell@1.0.0"], "needs": ["a.shell@1.0.0"], "file": "pad.scn",
			"picture": "pad.pic", "base": "game1", "c": [0], "l": []},
		{"token": "mod:a.shell:thing", "with": ["a.shell@1.0.0"], "needs": ["a.shell@1.0.0"], "file": "own.scn",
			"picture": "", "base": "", "c": [1], "l": []}]})
	var phones := head.duplicate()
	phones.merge({"noop": {"pad": "game1"}, "copies": []})
	var classes := {"Pad": {"a.shell": true}, "Jack": {"a.phones": true}}
	var run := func(versions: Dictionary, previews: Dictionary, hooks: Dictionary = classes) -> void:
		MenuThumbBaker.touch_override = {"classes": hooks, "ids": {}, "shadowed": {}, "versions": versions,
			"previews": previews}
	var both := {"a.shell": "a.shell@1.0.0", "a.phones": "a.phones@2.0.0"}

	run.call({"a.shell": "a.shell@1.0.0"}, {"a.shell": shell}, {"Pad": {"a.shell": true}})
	_ok(str(MenuThumbBaker.mod_copy_of("pad").get("file", "")) == "res://mods/a.shell/menu_copies/pad.scn"
			and MenuThumbBaker.has_shipped_copy("pad"),
		"previews/a pack's copy is taken when its mod alone shapes the thing", str(MenuThumbBaker.mod_copy_of("pad")))
	_ok(not MenuThumbBaker.mod_copy_of("mod:a.shell:thing").is_empty(), "previews/and of the mod's own thing")
	_ok(ModPreviews.unbaked().is_empty(), "previews/every running mod ships previews: none is legacy")

	run.call(both, {"a.shell": shell, "a.phones": phones})
	_ok(not MenuThumbBaker.mod_copy_of("pad").is_empty(),
		"previews/a mod that matches the thing and says it does not change it is no obstacle")
	run.call({"a.phones": "a.phones@2.0.0"}, {"a.phones": phones}, {"Jack": {"a.phones": true}})
	_ok(MenuThumbBaker.mods_touching("pad").is_empty() and not MenuThumbBaker.needs_own_build("pad"),
		"previews/with only such a mod the game's own copy stands", str(MenuThumbBaker.mods_touching("pad")))

	run.call(both, {"a.shell": shell})
	_ok(MenuThumbBaker.mod_copy_of("pad").is_empty() and MenuThumbBaker.needs_own_build("pad"),
		"previews/an old pack that matches the thing too: no copy fits, it is built here")
	_ok(ModPreviews.unbaked() == PackedStringArray(["a.phones"]), "previews/and the old pack is named as legacy")

	# A version is a label: the copy names WHICH mods it was baked with, and that is what is matched.
	run.call({"a.shell": "a.shell@1.1.0"}, {"a.shell": shell}, {"Pad": {"a.shell": true}})
	_ok(not MenuThumbBaker.mod_copy_of("pad").is_empty(),
		"previews/a copy is taken whatever version its mods are at now: a bump is not another look")
	var by_id := shell.duplicate(true)
	for row: Dictionary in by_id["copies"]:
		row["with"] = ["a.shell"]
		row["needs"] = ["a.shell"]
	run.call({"a.shell": "a.shell@3.0.0"}, {"a.shell": by_id}, {"Pad": {"a.shell": true}})
	_ok(not MenuThumbBaker.mod_copy_of("pad").is_empty(), "previews/and so is one that names its mods by id alone")
	var needs_other := shell.duplicate(true)
	(needs_other["copies"][0] as Dictionary)["needs"] = ["a.shell", "a.gone"]
	run.call({"a.shell": "a.shell@1.0.0"}, {"a.shell": needs_other}, {"Pad": {"a.shell": true}})
	_ok(MenuThumbBaker.mod_copy_of("pad").is_empty(), "previews/a copy that needs a mod that is not running is refused")

	# A mod that changes the thing by a way the menu cannot see (a board inside a cabinet): the copy made
	# with it needs it, the one made without names it in `not`.
	var unseen := shell.duplicate(true)
	var plain_row := (unseen["copies"][0] as Dictionary).duplicate(true)
	plain_row["not"] = ["a.board"]
	var board_row := plain_row.duplicate(true)
	board_row.erase("not")
	board_row["needs"] = ["a.shell", "a.board"]
	board_row["file"] = "pad_board.scn"
	unseen["copies"] = [plain_row, board_row]
	run.call({"a.shell": "a.shell@1.0.0"}, {"a.shell": unseen}, {"Pad": {"a.shell": true}})
	_ok(str(MenuThumbBaker.mod_copy_of("pad").get("file", "")).ends_with("/pad.scn"),
		"previews/without the mod the menu cannot see, the copy made without it is taken", str(MenuThumbBaker.mod_copy_of("pad")))
	run.call({"a.shell": "a.shell@1.0.0", "a.board": "a.board@1.0.0"}, {"a.shell": unseen}, {"Pad": {"a.shell": true}})
	_ok(str(MenuThumbBaker.mod_copy_of("pad").get("file", "")).ends_with("/pad_board.scn"),
		"previews/and with it running that copy is refused for the one made with it", str(MenuThumbBaker.mod_copy_of("pad")))

	var other_format := shell.duplicate()
	other_format["twin"] = MenuThumbBaker.TWIN_VERSION + 1
	run.call({"a.shell": "a.shell@1.0.0"}, {"a.shell": other_format}, {"Pad": {"a.shell": true}})
	_ok(MenuThumbBaker.mod_copy_of("pad").is_empty() and ModPreviews.unbaked().size() == 1,
		"previews/a pack baked for another copy format counts as an old pack")

	# The packer's gate (pack_mod.gd --check, ModPreviewCheck): a pack is not ready to ship
	# until previews of THIS format, baked from the files it holds NOW, are in it.
	_eq([ModPreviewCheck.FORMAT, ModPreviewCheck.TWIN, ModPreviewCheck.PICTURE, ModPreviewCheck.DIR],
		[ModPreviews.FORMAT, MenuThumbBaker.TWIN_VERSION, MenuThumbBaker.VERSION, ModPreviews.DIR],
		"previews/the packer's check knows the formats the menu reads (it restates them: it runs before any autoload)")
	var pack_root := "res://mods/a.shell/"
	var own_files := [[pack_root + "pad.glb", 120, "aa"], [pack_root + "mod_main.gd", 40, "bb"]]
	var as_baked := ModPreviewCheck.fingerprint(own_files)
	_eq(ModPreviewCheck.fingerprint([["mods/a.shell/mod_main.gd", 40, "bb"], ["mods/a.shell/pad.glb", 120, "aa"]]), as_baked,
		"previews/a pack's fingerprint is of its files, in whatever order and with or without res://")
	_ok(ModPreviewCheck.counted(pack_root + "pad.glb", "a.shell") and not ModPreviewCheck.counted(pack_root + "mod.json", "a.shell")
		and not ModPreviewCheck.counted(pack_root + "thumbnail.png", "a.shell")
		and not ModPreviewCheck.counted(pack_root + "menu_copies/pad.scn", "a.shell")
		and not ModPreviewCheck.counted("res://mods/b.other/pad.glb", "a.shell"),
		"previews/it leaves out the previews themselves, the mod.json (the version lives there) and another mod's files")
	var baked := {"format": ModPreviews.FORMAT, "twin": MenuThumbBaker.TWIN_VERSION, "picture": MenuThumbBaker.VERSION,
		"mod": "a.shell@1.0.0", "content": as_baked, "copies": [{"token": "pad", "file": "pad.scn", "picture": "pad.pic"}]}
	var members := PackedStringArray([pack_root + "mod.json", pack_root + "menu_copies/manifest.json",
		pack_root + "menu_copies/pad.scn", pack_root + "menu_copies/pad.pic"])
	_eq(ModPreviewCheck.pack_problem(baked, members, pack_root, as_baked), "",
		"previews/a pack whose previews were baked from the files it holds is ready to ship, at any version")
	_ok(ModPreviewCheck.pack_problem({}, members, pack_root, as_baked).contains("ships no menu previews"),
		"previews/a pack with none is refused")
	var changed := ModPreviewCheck.fingerprint([[pack_root + "pad.glb", 121, "cc"], [pack_root + "mod_main.gd", 40, "bb"]])
	_ok(changed != as_baked and ModPreviewCheck.pack_problem(baked, members, pack_root, changed).contains("have changed since"),
		"previews/and so is one whose files have changed since its previews were baked")
	var unstamped: Dictionary = baked.duplicate(true)
	unstamped.erase("content")
	_ok(ModPreviewCheck.pack_problem(unstamped, members, pack_root, as_baked).contains("do not say what they were baked from"),
		"previews/and one whose previews do not say what they were baked from")
	var stale: Dictionary = baked.duplicate(true)
	stale["twin"] = MenuThumbBaker.TWIN_VERSION - 1
	_ok(ModPreviewCheck.pack_problem(stale, members, pack_root, as_baked).contains("another format"),
		"previews/and previews of a format this build would not use")
	_ok(ModPreviewCheck.pack_problem(baked, members.slice(0, 3), pack_root, as_baked).contains("not in the pack"),
		"previews/and a manifest naming a file the pack does not hold")

	MenuThumbBaker._manifest["pad"]["s"] = "game2"
	run.call({"a.shell": "a.shell@1.0.0", "x": "x@1"}, {"a.shell": shell}, {"Pad": {"a.shell": true}})
	_ok(MenuThumbBaker.mod_copy_of("pad").is_empty(), "previews/the game's own thing changed since: refused")
	run.call({"a.phones": "a.phones@2.0.0", "x": "x@1"}, {"a.phones": phones}, {"Jack": {"a.phones": true}})
	_ok(MenuThumbBaker.mods_touching("pad").size() == 1, "previews/and a word of no change about the old one is not taken")
	MenuThumbBaker._manifest["pad"]["s"] = "game1"

	var needy := shell.duplicate(true)
	needy["copies"][0]["needs"] = ["a.shell@1.0.0", "a.plug@3.0.0"]
	run.call({"a.shell": "a.shell@1.0.0", "a.plug": "a.plug@3.0.1"}, {"a.shell": needy}, {"Pad": {"a.shell": true}})
	_ok(not MenuThumbBaker.mod_copy_of("pad").is_empty(),
		"previews/what the mod depends on is running, at whatever version: the copy is taken")
	run.call({"a.shell": "a.shell@1.0.0"}, {"a.shell": needy}, {"Pad": {"a.shell": true}})
	_ok(MenuThumbBaker.mod_copy_of("pad").is_empty(), "previews/and refused when what it depends on is not running")

	var regional := shell.duplicate(true)
	regional["copies"][0]["r"] = 1
	regional["region"] = "not-" + AppPrefs.mains_region
	run.call({"a.shell": "a.shell@1.0.0"}, {"a.shell": regional}, {"Pad": {"a.shell": true}})
	_ok(MenuThumbBaker.mod_copy_of("pad").is_empty(), "previews/a thing that takes the outlet region, baked for another: refused")

	# A mod hooking a part only the other mod's copy has (its "Own" class).
	run.call(both, {"a.shell": shell, "a.phones": phones}, {"Own": {"a.phones": true}})
	_ok(MenuThumbBaker.mod_copy_of("mod:a.shell:thing").is_empty(),
		"previews/a mod hooking a part of another mod's thing is an obstacle until baked with it")

	MenuThumbBaker.touch_override = null
	MenuThumbBaker._manifest = saved_manifest
	MenuThumbBaker._manifest_read = saved_read
	MenuThumbBaker._touch_stamp = "-"
	MenuThumbBaker._touch_dirty = true
	MenuThumbBaker._touching.clear()
	ModPreviews.index({})


## A television's glass holds the OSD's live picture: a copy keeps none of it, and the set keeps its own.
func _group_screen_text() -> void:
	var set_ := Node3D.new()
	var glass := MeshInstance3D.new()
	glass.mesh = QuadMesh.new()
	var lit := ShaderMaterial.new()
	lit.shader = load("res://Shaders/crt_effect.gdshader")
	lit.set_shader_parameter("osd_tex", PlaceholderTexture2D.new())
	lit.set_shader_parameter("osd_enabled", true)
	glass.set_surface_override_material(0, lit)
	set_.add_child(glass)
	add_child(set_)
	var copy := MenuThumbBaker.make_twin(set_)
	var kept := (copy.get_child(0) as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
	_ok(kept != null and kept.shader == lit.shader and kept.get_shader_parameter("osd_tex") == null
			and kept.get_shader_parameter("osd_enabled") == false,
		"screen_text/a television's copy keeps its glass and none of its on-screen text")
	_ok(lit.get_shader_parameter("osd_tex") != null and lit.get_shader_parameter("osd_enabled") == true,
		"screen_text/and the set itself still shows its own")
	copy.free()
	set_.free()


# ── wanted/ — on a headset a thing with no copy is built behind a curtain ───

## Asked for with no copy, on a headset with no loading curtain up, a thing is
## not built where the player can see (its _ready was a late frame or several):
## it is WANTED, kept for prebuild behind the next curtain, and not asked again.
func _group_wanted() -> void:
	var saved: Variant = _snapshot_file(MenuThumbBaker.WANTED_FILE)
	var had_no_twins := OS.has_environment("XENU_NO_TWINS")
	OS.set_environment("XENU_NO_TWINS", "1")
	# The wanted list is kept only with Build 3D Tiles Right Away off (on by default).
	var build_now_was := AppPrefs.tiles_build_now
	AppPrefs.tiles_build_now = false
	MenuThumbBaker.curtain_only = 1
	MenuThumbBaker.curtain_up = 0
	var baker := MenuThumbBaker.new()
	add_child(baker)
	var built: Array = []
	baker.token_builder = func(token: String) -> Node3D:
		built.append(token)
		return Node3D.new()
	baker.add_taker(func(_job: Dictionary, _thing: Node3D) -> bool: return false)
	baker._wanted_read = true
	# Straight to the bake: the suite is headless, where the baker asks for nothing by itself (enabled()).
	var key := "thing:" + baker._token_key("table")
	var job := {"key": key, "rom_path": "token:table", "systemid": "", "label": "", "as_case": false,
		"token": "table", "only_thing": true}
	if true:
		var done := [false]
		var run := func() -> void:
			await baker._bake(job.duplicate())
			done[0] = true
		run.call()
		for i in 120:
			if done[0]:
				break
			await get_tree().process_frame
		_ok(done[0] and baker.wanted_count() == 1 and built.is_empty(),
			"wanted/with no copy and no curtain, a headset does not build the thing: it is wanted", str(built))
		_ok(baker._deferred.has(key) and not baker._queued.has(key) and not baker._busy,
			"wanted/kept off the queue, and the baker free for the next")
		MenuThumbBaker.curtain_only = 0
		_ok(baker.may_build_now(), "wanted/on a desk a thing is built as it is asked for")
	MenuThumbBaker.curtain_up = 1
	MenuThumbBaker.curtain_only = 1
	_ok(baker.may_build_now(), "wanted/behind a loading curtain a headset builds")
	# A wanted thing keeps its tile's name for the loading screen of a later launch
	# ("Legacy mod - Wii Remote"), and one with no tile's has one read off it.
	MenuThumbBaker.name_token("wiimote", "Wii Remote")
	baker._want({"key": "thing:named", "rom_path": "token:wiimote", "systemid": "", "label": "",
		"as_case": false, "token": "wiimote", "only_thing": true})
	_ok(str((baker._wanted.get("thing:named", {}) as Dictionary).get("label", "")) == "Wii Remote",
		"wanted/kept with its tile's name for the loading screen")
	_ok(MenuThumbBaker.token_name("as:jpn:power_brick:hvc_ac_adapter") == "Hvc Ac Adapter",
		"wanted/a token no tile named is called by its last part")
	baker._wanted.erase("thing:named")
	# One curtain builds only so many: every one at once ran a Quest out of memory.
	var asked := baker._wanted.duplicate()
	baker._wanted.clear()
	for i in MenuThumbBaker.PREBUILD_MOST + 30:
		var many := "zz_many_%d" % i
		var many_key := "thing:" + baker._token_key(many)
		baker._wanted[many_key] = {"key": many_key, "rom_path": "token:" + many, "token": many}
	_ok(baker._curtain_jobs().size() == MenuThumbBaker.PREBUILD_MOST and baker._wanted.size() == MenuThumbBaker.PREBUILD_MOST + 30,
		"wanted/a curtain builds its share and the rest stay wanted for the next launch",
		"%d of %d" % [baker._curtain_jobs().size(), baker._wanted.size()])
	# One built by a run that died has its copy: read, not built, so not counted.
	var saved_key := str(baker._wanted.keys()[MenuThumbBaker.PREBUILD_MOST + 5])
	var saved_copy := MenuThumbBaker.TWIN_DIR.path_join(MenuThumbBaker._twin_name(saved_key) + ".scn")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MenuThumbBaker.TWIN_DIR))
	FileAccess.open(saved_copy, FileAccess.WRITE).close()
	_ok(baker._curtain_jobs().size() == MenuThumbBaker.PREBUILD_MOST + 1,
		"wanted/a thing whose copy is already saved does not use up the share", str(baker._curtain_jobs().size()))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(saved_copy))
	# A thing asked for under another mod list has another key: let go, not built beside the new one.
	baker._wanted.clear()
	var now_key := baker._token_key("zz_table")
	baker._wanted["thing:of_other_mods"] = {"key": "thing:of_other_mods", "rom_path": "token:zz_table", "token": "zz_table"}
	baker._wanted[now_key] = {"key": now_key, "rom_path": "token:zz_table", "token": "zz_table"}
	baker._wanted["thing:rom"] = {"key": "thing:rom", "rom_path": "C:/roms/psx/air.chd"}
	_eq([baker._curtain_jobs().size(), baker._wanted.keys()], [2, [now_key, "thing:rom"]],
		"wanted/one asked for under another mod list is let go, a game's is kept")
	baker._wanted = asked
	# Under the bar, why it is built here and its name.
	var remote_job := {"label": "Wii Remote", "token": "wiimote", "rom_path": "token:wiimote"}
	MenuThumbBaker.touch_override = {"classes": {}, "ids": {"wiimote": "a.remote"}, "shadowed": {},
		"versions": {"a.remote": "a.remote@1.0.0"}, "previews": {}}
	_ok(MenuThumbBaker.build_line(remote_job) == "Legacy mod - Wii Remote",
		"wanted/a thing a mod with no previews changes is a legacy mod's", MenuThumbBaker.build_line(remote_job))
	MenuThumbBaker.touch_override = {"classes": {}, "ids": {}, "shadowed": {}, "versions": {}, "previews": {}}
	_ok(MenuThumbBaker.build_line(remote_job) == "Game - Wii Remote", "wanted/one no mod changes is the game's")
	_ok(MenuThumbBaker.build_line({"label": "Air Combat", "rom_path": "C:/roms/psx/air.chd"}) == "Game - Air Combat",
		"wanted/and so is a game's cartridge or disc")
	MenuThumbBaker.touch_override = null
	MenuThumbBaker._touch_stamp = "-"
	MenuThumbBaker._touch_dirty = true
	MenuThumbBaker._touching.clear()
	ModPreviews.index({})
	# A kind proved slow is skipped in front of the player, never behind a
	# curtain: there it was skipped and counted built (about 300 of 400, 2026-11-28).
	baker._costs["token|7"] = [4, 4]
	_ok(not baker.skips_slow("token|7"), "wanted/behind a curtain a slow kind is still built")
	MenuThumbBaker.curtain_up = 0
	_ok(baker.skips_slow("token|7") and not baker.skips_slow("token|8"),
		"wanted/in front of the player a slow kind is skipped, another is not")
	MenuThumbBaker.curtain_up = 1
	# Every thing has a copy, so nothing is built and the picture stage is never
	# made: a copy is handed to its tile all the same (it was refused for ever).
	var fresh := MenuThumbBaker.new()
	add_child(fresh)
	var taken: Array = []
	fresh.add_taker(func(_job: Dictionary, thing: Node3D) -> bool:
		taken.append(thing)
		return true)
	var copy := Node3D.new()
	copy.set_meta(MenuThumbBaker.META_COPY, true)
	fresh._hand_over({"key": "thing:x", "rom_path": "token:x", "as_case": false}, copy)
	_ok(fresh._stage == null and taken.size() == 1 and taken[0] == copy,
		"wanted/a copy is handed to its tile with no picture stage made")
	copy.free()
	fresh.queue_free()
	# What waits to be BUILT is a job on the Activity page: how many, which, and
	# Cancel lets them go; an empty line takes the job off the page.
	var line := MenuThumbBaker.new()
	for name: String in ["Alpha", "Beta", "Gamma"]:
		var waits := {"key": "thing:t_" + name, "rom_path": "token:zz_" + name, "systemid": "", "label": name,
			"as_case": false, "token": "zz_" + name.to_lower(), "only_thing": true}
		line._queue.append(waits)
		line._queued[waits["key"]] = true
	line._say_activity(1)
	var building := Activity.job(MenuThumbBaker.ACTIVITY_KEY)
	_ok(ActivityLog.is_live(building) and str(building["figure"]) == "3 waiting" and (building["parts"] as Array).size() == 3
		and str((building["parts"] as Array)[0]["title"]).ends_with("Alpha"),
		"wanted/things waiting to be built are a job on the Activity page, each named in its Details", str(building))
	line.drop_builds()
	_ok(line._queue.is_empty() and line._queued.is_empty(), "wanted/its Cancel lets every waiting build go")
	line._say_activity(1)
	_ok(not Activity.has_job(MenuThumbBaker.ACTIVITY_KEY), "wanted/with nothing left to build the job leaves the page")
	line.free()
	MenuThumbBaker.curtain_only = -1
	MenuThumbBaker.curtain_up = -1
	if not had_no_twins:
		OS.unset_environment("XENU_NO_TWINS")
	baker.queue_free()
	await get_tree().create_timer(2.3).timeout
	AppPrefs.tiles_build_now = build_now_was
	_restore_file(MenuThumbBaker.WANTED_FILE, saved)


# ── local_counts/ — a tile with no RomM badge still says what is on the device ─

const LOCAL_COUNT_ROOT := "user://__spawn_menu_local_count_selftest"


## With no server to pair a number with, the Cartridges tile shows the games in
## its own ROM folders. Counted the way the page lists them: one per stem a core
## loads, so a save beside its game, a .bin beside its .cue and the gamelist are
## not games.
func _group_local_counts() -> void:
	var root := ProjectSettings.globalize_path(LOCAL_COUNT_ROOT)
	var one := root.path_join("snes")
	var two := root.path_join("sfc")
	DirAccess.make_dir_recursive_absolute(one.path_join("Folder Game"))
	DirAccess.make_dir_recursive_absolute(two)
	for path: String in [
			one.path_join("Alpha.sfc"), one.path_join("Alpha.srm"),
			one.path_join("Beta.cue"), one.path_join("Beta.bin"),
			one.path_join("gamelist.json"), one.path_join(".hidden.sfc"),
			one.path_join("Folder Game/inner.sfc"),
			two.path_join("Gamma.SFC"), two.path_join("alpha.sfc")]:
		FileAccess.open(path, FileAccess.WRITE).close()
	var exts: Array[String] = ["sfc", "cue", "bin"]
	var dirs := PackedStringArray([one, two])
	_eq(SpawnMenuSpawnView._count_local_games(dirs, exts, false), 3,
		"local_counts/one per game stem across both folders")
	_eq(SpawnMenuSpawnView._count_local_games(dirs, exts, true), 4,
		"local_counts/a folder-content system also counts a folder holding a game")
	_eq(SpawnMenuSpawnView._count_local_games(PackedStringArray([root.path_join("none")]),
		exts, false), 0, "local_counts/a missing folder is no games")
	_remove_local_count_tree(root)

	# The count runs on a worker and comes back on the main thread. Read-only on
	# the real roms root: the number is the player's, its arrival is the check.
	var view := SpawnMenuSpawnView.new()
	add_child(view)
	_spawned.append(view)
	view._request_local_counts(["nes"] as Array[String])
	_ok(view._local_count_task >= 0, "local_counts/a count is handed to a worker")
	for i in 120:
		if view._local_counts.has("nes"):
			break
		await get_tree().process_frame
	_ok(view._local_counts.has("nes") and view._local_count_task == -1,
		"local_counts/and its number lands back on the view")
	# A tile that is held for more and has no colors to show (the speaker cable's
	# length and plugs) wears the palette mark; a plain one does not.
	var speaker := view._spawn_tab_button(["RCA Speaker Cable", "speaker_cable"])
	var plain := view._spawn_tab_button(["Ethernet Hub", "ethernet_hub"])
	for btn: Button in [speaker, plain]:
		view.add_child(btn)
		view._as_spawn_tile(btn)
	_ok(speaker.has_node("HoldMark") and speaker.tooltip_text.contains("Hold") and not plain.has_node("HoldMark"),
		"local_counts/a tile that can be held says so with the palette, one that cannot does not", speaker.tooltip_text)

	var browser := SystemGridBrowser.new()
	add_child(browser)
	_spawned.append(browser)
	await get_tree().process_frame
	var mark := PlaceholderTexture2D.new()
	browser.set_systems([
		{"systemid": "nes", "name": "NES", "badge_local": 7},
		{"systemid": "snes", "name": "SNES", "badge_local": 5,
			"badge_icon": mark, "badge_count": 40, "badge_here": 2},
		{"systemid": "gb", "name": "Game Boy", "badge_local": 0},
	])
	# Sorted by name: Game Boy, NES, SNES.
	_eq(_badge_texts(browser._tile_nodes[1]), ["7"],
		"local_counts/no RomM badge: the corner shows the local count")
	_eq(_badge_texts(browser._tile_nodes[2]), ["2", " / ", "40"],
		"local_counts/a RomM badge keeps its pair and the local count stays out")
	_eq(_badge_texts(browser._tile_nodes[0]), [],
		"local_counts/nothing on the device: no corner number")


## The corner badge's numbers on one tile, in drawing order.
func _badge_texts(tile: Control) -> Array:
	var out: Array = []
	for node: Node in tile.find_children("*", "Label", true, false):
		var lbl := node as Label
		if lbl.has_theme_font_size_override("font_size") \
				and lbl.get_theme_font_size("font_size") == 14:
			out.append(lbl.text)
	return out


func _remove_local_count_tree(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for sub: String in dir.get_directories():
		_remove_local_count_tree(path.path_join(sub))
	for f: String in dir.get_files():
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)


## The GRAPHICS tab's desktop frame cap: offered on the desktop and nowhere else,
## and picking it caps the engine and survives a launch. graphics_prefs.json is
## the player's own, so it is put back byte for byte.
func _group_frame_cap() -> void:
	var prefs := ProjectSettings.globalize_path(QualityManager.PREFS_PATH)
	var had := FileAccess.file_exists(prefs)
	var before := FileAccess.get_file_as_bytes(prefs) if had else PackedByteArray()
	var was_cap := QualityManager.frame_cap
	var was_max := Engine.max_fps

	var desk := SpawnMenuGraphicsView.create(false)
	var cap := _dropdown(desk, "Frame Rate Cap")
	_ok(cap != null, "frame_cap/the desktop GRAPHICS tab offers a frame cap")
	if cap != null:
		_eq(cap.get_selected_id(), QualityManager.frame_cap, "frame_cap/it opens on the saved cap")
		cap.item_selected.emit(60)
		_eq(Engine.max_fps, 60, "frame_cap/picking 60 caps the engine at 60")
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(prefs))
		_eq(int((saved as Dictionary).get("frame_cap", -1)) if saved is Dictionary else -1, 60,
			"frame_cap/and it is saved with the other graphics settings")
		cap.item_selected.emit(0)
		_eq(Engine.max_fps, 0, "frame_cap/Off takes the cap away")
	desk.free()

	var vr := SpawnMenuGraphicsView.create(true)
	_ok(_dropdown(vr, "Frame Rate Cap") == null, "frame_cap/a headset's GRAPHICS tab has no frame cap")
	vr.free()

	QualityManager.frame_cap = was_cap
	Engine.max_fps = was_max
	if had:
		var f := FileAccess.open(prefs, FileAccess.WRITE)
		f.store_buffer(before)
		f.close()
	elif FileAccess.file_exists(prefs):
		DirAccess.remove_absolute(prefs)


func _dropdown(root: Node, title: String) -> VRDropdown:
	for node: Node in root.find_children("*", "VRDropdown", true, false):
		var dd := node as VRDropdown
		if dd._label != null and dd._label.text == title:
			return dd
	return null


## Build only the actual TVs tab, without the menu's rendered viewport.
func _group_tvs() -> void:
	const OWNER := "menu.tv_fixture"
	const SHELL := "menu.tv_fixture:panasonic"
	var view := SpawnMenuSpawnView.new()
	var tabs := TabContainer.new()
	view.add_child(tabs)
	# The registered cabinets, and the game's own named ones (the Commodore monitors).
	var baseline := RetroTV.mod_shells().size() + RetroTV.SHELL_LABELS.size()
	_eq(RetroTV.register_mod_shell(SHELL, "res://Scenes/Objects/tv.tscn",
		"Panasonic fixture", OWNER), "", "tvs/register a cabinet")
	var rows := view._add_tv_spawn_tab(tabs)
	var buttons: Array[Button] = []
	for child: Node in rows.get_children():
		if child is Button:
			buttons.append(child as Button)
	_eq(tabs.get_tab_title(0), "TVs", "tvs/tab title")
	_eq(buttons.size(), baseline + 5, "tvs/stock TVs plus every registered cabinet")
	_eq(buttons[0].text.strip_edges(), "+  TV", "tvs/stock TV remains")
	_eq(buttons[1].text.strip_edges(), "+  27-inch TV", "tvs/the 27-inch set beside it")
	_eq(buttons[2].text.strip_edges(), "+  Debug TV", "tvs/the classic box remains, as the Debug TV")
	_eq(buttons[3].text.strip_edges(), "+  Plain Monitor", "tvs/stock monitor remains")
	var named: Array[String] = []
	for b: Button in buttons:
		named.append(b.text.strip_edges())
	_ok(named.has("+  Amiga 1080 Monitor") and named.has("+  Commodore 1084S Monitor"),
		"tvs/the Commodore monitors are offered", str(named))
	var emitted: Array[String] = []
	view.spawn_requested.connect(func(token: String) -> void: emitted.append(token))
	buttons[-1].pressed.emit()
	_eq(buttons[-1].text.strip_edges(), "+  Panasonic fixture", "tvs/registration label shown")
	_eq(emitted, ["tv:" + SHELL], "tvs/press emits the namespaced cabinet token")
	RetroTV.drop_mod_shells(OWNER)
	var rebuilt := view._add_tv_spawn_tab(tabs)
	var count := 0
	for child: Node in rebuilt.get_children():
		if child is Button:
			count += 1
	_eq(count, baseline + 4, "tvs/removed cabinet absent from a rebuilt menu")

	# A mod applied mid-session (ModManager.apply_live) registers AFTER the tab
	# was built, and the menu is built once a session. The tab is rebuilt in place
	# when the loader says mods were applied.
	_eq(RetroTV.register_mod_shell(SHELL, "res://Scenes/Objects/tv.tscn",
		"Late fixture", OWNER), "", "tvs/register a cabinet after the build")
	view._on_mods_applied()
	var labels: Array[String] = []
	for child: Node in rebuilt.get_children():
		if child is Button and not child.is_queued_for_deletion():
			labels.append((child as Button).text.strip_edges())
	_ok(labels.has("+  Late fixture"), "tvs/a cabinet applied after the build is offered",
		str(labels))
	_eq(labels.size(), baseline + 5, "tvs/and the rows are replaced, not doubled")
	RetroTV.drop_mod_shells(OWNER)
	view.free()


# ── filter/ — the drill-down browser's search box ─────────────────────────────

## SystemGridBrowser is a plain VBoxContainer with a documented `.new()` usage
## and no viewport of its own, so the real widget can be built and driven here.
## The filter is what a player types to find one machine among sixty; it hides
## tiles rather than rebuilding the grid, so a tile left visible is a wrong hit
## and a tile hidden is a machine the player cannot reach.
func _group_filter() -> void:
	var browser := SystemGridBrowser.new()
	add_child(browser)
	_spawned.append(browser)
	await get_tree().process_frame
	browser.set_systems([
		{"systemid": "nes", "name": "Nintendo (NES)", "badge": "3 cores"},
		{"systemid": "snes", "name": "Super Nintendo", "badge": "2 cores"},
		{"systemid": "gb", "name": "Game Boy", "badge": "4 cores"},
		{"systemid": "genesis", "name": "Mega Drive", "badge": "1 core"},
	])
	await get_tree().process_frame

	_eq(_visible_names(browser).size(), 4, "filter/every system shows with no filter")

	browser._on_filter_changed("nintendo")
	var nintendo := _visible_names(browser)
	_eq(nintendo.size(), 2, "filter/a word matches both Nintendo machines")

	# Case is the player's business, not the grid's.
	browser._on_filter_changed("NINTENDO")
	_eq(_visible_names(browser).size(), 2, "filter/matching ignores case")

	# A substring anywhere, not just a prefix — "boy" has to find the Game Boy.
	browser._on_filter_changed("boy")
	_eq(_visible_names(browser).size(), 1, "filter/matches inside the name, not only its start")

	browser._on_filter_changed("   nes   ")
	_ok(_visible_names(browser).size() >= 1,
		"filter/surrounding whitespace is trimmed rather than searched for")

	browser._on_filter_changed("zzzz no such machine")
	_eq(_visible_names(browser).size(), 0, "filter/a miss hides everything")

	# Clearing has to bring them ALL back: this is the state the player is left
	# in after backspacing, and a grid that stays filtered looks like a library
	# that lost half its systems.
	browser._on_filter_changed("")
	_eq(_visible_names(browser).size(), 4, "filter/clearing restores every tile")


## A refresh of the open system page (a scrape landing, a download finishing) builds the page again in the same call.
## The old page must be OUT of it before the new one is laid out: only queued, it stood in the page until the frame's
## end and the new list was laid out under the old one's whole height, its rows bound for the wrong place, and the
## page went blank (2026-12-03, a GBC game downloaded from RomM then auto-scraped).
func _group_refresh_detail() -> void:
	var browser := SystemGridBrowser.new()
	add_child(browser)
	_spawned.append(browser)
	await get_tree().process_frame
	browser.set_systems([{"systemid": "gbc", "name": "Game Boy Color"}])
	var built: Array = []
	browser.set_detail_populator(func(_sid: String, vbox: VBoxContainer) -> void:
		var tall := Control.new()
		tall.custom_minimum_size = Vector2(10, 4000)
		vbox.add_child(tall)
		built.append(tall))
	browser.open_system("gbc")
	await get_tree().process_frame
	_eq(browser._detail_vbox.get_child_count(), 1, "refresh/an opened page holds its rows")
	browser.refresh_detail()
	_eq(browser._detail_vbox.get_child_count(), 1,
		"refresh/a refreshed page holds only its new rows, the old ones already out of it")
	_ok(browser._detail_vbox.get_child(0) == built[1], "refresh/and those are the rows the refresh built")
	_ok((built[0] as Node).get_parent() == null, "refresh/the old rows left the page in the same call")


## The tiles the grid is currently showing.
func _visible_names(browser: SystemGridBrowser) -> Array:
	var out: Array = []
	for tile: Node in browser._tiles_grid.get_children():
		if tile is Button and (tile as Button).visible:
			out.append(str(tile.get_meta("filter_name", "")))
	return out


# ── makers/ — the system grids grouped under who made each machine ────────────

## Every tile's filter name, in the order the page draws them, across every grid.
func _all_visible_names(browser: SystemGridBrowser) -> Array:
	var out: Array = []
	for grid: GridContainer in browser._grids:
		if not grid.visible:
			continue
		for tile: Node in grid.get_children():
			if tile is Button and (tile as Button).visible:
				out.append(str(tile.get_meta("filter_name", "")))
	return out


func _maker_headings(browser: SystemGridBrowser) -> Array:
	var out: Array = []
	for c: Node in browser._tiles_box.get_children():
		if c is Button:
			out.append((c as Button).text.substr(1).strip_edges())
	return out


func _group_makers() -> void:
	if not _wanted("makers/"):
		return
	# A shipped system left out of the table would file under Other, where
	# nobody looks for a Nintendo: every SystemInfo names its maker.
	var missing := PackedStringArray()
	for file: String in DirAccess.get_files_at("res://SystemInfo"):
		var sid := file.trim_suffix(".remap").trim_suffix(".tres")
		if file.trim_suffix(".remap").ends_with(".tres") and not SystemMakers.is_listed(sid):
			missing.append(sid)
	_eq(missing, PackedStringArray(), "makers/every shipped system names its maker")
	# The grids also show every system a CORE names, and those are most of the
	# tiles: the Dreamcast's VMU and Sega's Model 3 sat under Other for want of
	# a row. Every core's own systemid has one, and so does each system the
	# game recommends a core for.
	var unlisted := PackedStringArray()
	var named := {"vmu": true, "model2": true, "model3": true}
	for file: String in DirAccess.get_files_at("res://libretro-core-info"):
		if not file.ends_with(".info"):
			continue
		for line: String in FileAccess.get_file_as_string("res://libretro-core-info/" + file).split("
"):
			if line.begins_with("systemid"):
				named[line.get_slice("=", 1).strip_edges().trim_prefix("\"").trim_suffix("\"")] = true
	for sid: String in named:
		if not sid.is_empty() and not SystemMakers.is_listed(SystemIds.canonical(sid)):
			unlisted.append(sid)
	unlisted.sort()
	_eq(unlisted, PackedStringArray(), "makers/and so does every system a core names")
	_eq(SystemMakers.maker_of("vmu"), "sega", "makers/the VMU is Sega's")
	_eq(SystemMakers.maker_of("model3"), "arcade", "makers/a Model 3 is an arcade board, not Sega's console")
	var strays := PackedStringArray()
	for sid: String in SystemMakers._MAKERS:
		if not SystemMakers.LABELS.has(SystemMakers._MAKERS[sid]):
			strays.append(sid)
	_eq(strays, PackedStringArray(), "makers/and every maker named has a heading")
	_eq(SystemMakers.maker_of("no_such_system"), SystemMakers.OTHER, "makers/an unknown system is Other")

	_eq(SystemMakers.register_mod_maker("t.one:console", "sega", "t.one"), "", "makers/a mod names its platform's maker")
	_eq(SystemMakers.maker_of("t.one:console"), "sega", "makers/and the platform files under it")
	_ok(not SystemMakers.register_mod_maker("t.one:other", "segga", "t.one").is_empty(),
		"makers/a maker that is no heading is refused, not filed under Other")
	SystemMakers.drop_mod("t.one")
	_eq(SystemMakers.maker_of("t.one:console"), SystemMakers.OTHER, "makers/a withdrawn mod's maker is gone")

	var was_grouped := AppPrefs.group_by_maker
	var was_shut := AppPrefs.collapsed_makers.duplicate()
	AppPrefs.group_by_maker = true
	AppPrefs.collapsed_makers = PackedStringArray()
	var browser := SystemGridBrowser.new()
	browser.allow_grouping = true
	add_child(browser)
	_spawned.append(browser)
	await get_tree().process_frame
	browser.set_systems([
		{"systemid": "psx", "name": "PlayStation"},
		{"systemid": "nes", "name": "NES"},
		{"systemid": "genesis", "name": "Genesis"},
		{"systemid": "gba", "name": "Game Boy Advance"},
	])
	_eq(_all_visible_names(browser), ["game boy advance", "nes", "genesis", "playstation"],
		"makers/tiles stand in maker order, by name within a maker")
	_eq(_maker_headings(browser), ["Nintendo   2", "Sega   1", "Sony   1"],
		"makers/one heading a maker, with how many it holds")
	_eq(browser._grids.size(), 3, "makers/and a grid under each")

	AppPrefs.collapsed_makers = PackedStringArray(["nintendo"])
	browser.refresh()
	_eq(_all_visible_names(browser), ["genesis", "playstation"], "makers/a folded maker shows no tiles")
	_eq(_maker_headings(browser).size(), 3, "makers/but keeps its heading, to open it again")
	AppPrefs.collapsed_makers = PackedStringArray()
	browser.refresh()

	# A search answers in one run: a folded or far-off heading must not hide a hit.
	browser._filter_edit.text = "e"
	browser._on_filter_changed("e")
	_eq([browser._grids.size(), _maker_headings(browser).size()], [1, 0],
		"makers/a search is one grid with no headings")
	_eq(_all_visible_names(browser), ["game boy advance", "genesis", "nes"],
		"makers/holding what matched, by name")
	browser._filter_edit.text = ""
	browser._on_filter_changed("")
	_eq(browser._grids.size(), 3, "makers/and clearing it brings the headings back")

	AppPrefs.group_by_maker = false
	browser.refresh()
	_eq([browser._grids.size(), _maker_headings(browser).size()], [1, 0],
		"makers/switched off, the grid is one run again")
	_eq(_all_visible_names(browser), ["game boy advance", "genesis", "nes", "playstation"],
		"makers/in name order")
	AppPrefs.group_by_maker = was_grouped
	AppPrefs.collapsed_makers = was_shut


# ── cartridges/ — which systems the Cartridges grid has a tile for ────────────

## The view's own populator over a view that is never added to the tree, so none
## of its widget assembly runs. A tile comes from a default core or a RomM
## platform, and the VMU has both.
func _group_cartridges() -> void:
	var browser := SystemGridBrowser.new()
	add_child(browser)
	_spawned.append(browser)
	await get_tree().process_frame

	var view := SpawnMenuSpawnView.new()
	view._cartridges_browser = browser
	view.core_db = CoreInfoDatabase.new()
	view.core_defaults = CoreDefaults.new()
	view.core_defaults.set_default_core("dreamcast", "flycast")
	view.core_defaults.set_default_core("vmu", "vemulator")
	# RomM switched off hides its tiles, so the platform tiles need it on.
	view.romm_config = RommConfig.new()
	view.romm_config.enabled = true
	view.romm_config.base_url = "http://romm.test"
	view._romm_platforms = {
		"nes": {"id": 1, "rom_count": 3, "systemid": "nes"},
		"vmu": {"id": 2, "rom_count": 3, "systemid": "vmu"},
	}
	view._populate_cartridges_tab()
	var ids: Array = []
	for s: Dictionary in browser._systems:
		ids.append(str(s["systemid"]))

	_ok(ids.has("dreamcast"), "cartridges/a system with a default core has a tile", str(ids))
	_ok(ids.has("nes"), "cartridges/a RomM platform has a tile", str(ids))
	_ok(not ids.has("vmu"),
		"cartridges/the VMU has no tile from its default core or its RomM platform", str(ids))
	# The card's Games tab finds the platform to sync through this dictionary.
	_ok(view._romm_platforms.has("vmu"),
		"cartridges/the VMU's RomM platform is still known to the menu")
	view.free()


# ── counts/ — the badge on a tile ─────────────────────────────────────────────

## Both of these are read off a panel at arm's length, and both change shape at
## a power of ten, which is exactly where an off-by-one hides.
func _group_counts() -> void:
	_eq(SystemGridBrowser._compact_count(0), "0", "counts/zero is plain")
	_eq(SystemGridBrowser._compact_count(999), "999", "counts/under a thousand is plain")
	_eq(SystemGridBrowser._compact_count(1000), "1.0k", "counts/a thousand gains one decimal")
	_eq(SystemGridBrowser._compact_count(9999), "10.0k", "counts/just under ten thousand")
	_eq(SystemGridBrowser._compact_count(10000), "10k",
		"counts/ten thousand drops the decimal")
	_eq(SystemGridBrowser._compact_count(999999), "1000k",
		"counts/just under a million is still thousands")
	_eq(SystemGridBrowser._compact_count(1000000), "1.0M",
		"counts/a million becomes millions")


# ── typing/ — a field on a panel that is put away lets the keyboard go ───────

## Typing into a field and putting its panel away left the field focused behind
## it: walking stayed blocked and W, A, S and D went in as text (2026-11-29).
## TypingGuard asks the field's QUAD whether it is shown, which the field itself,
## inside its SubViewport, cannot say.
func _group_typing_hidden() -> void:
	var guard := get_tree().root.get_node_or_null(^"Typing")
	if guard == null:
		_ok(false, "typing/the Typing autoload is there")
		return
	var quad := Node3D.new()
	add_child(quad)
	var sub := SubViewport.new()
	sub.size = Vector2i(200, 100)
	quad.add_child(sub)
	var field := LineEdit.new()
	sub.add_child(field)
	await get_tree().process_frame
	field.grab_focus()
	await get_tree().process_frame
	_ok(guard.get("_field") == field, "typing/a field being typed into holds the keyboard")
	quad.visible = false
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(not field.has_focus() and guard.get("_field") == null,
		"typing/its panel put away, the field lets the keyboard go", "focus %s" % field.has_focus())
	quad.queue_free()
	await get_tree().process_frame


# ── grab/ — the menu is taken by a grip PRESSED on it, by an empty hand ──────

## The left stick click: while a held device owns it (`disabled`: a TV remote's OK,
## a pad's SELECT) it opens NO menu, not even the pointed object's. The object
## branch used to run first, so a remote aimed at a set opened the set's menu on
## every OK. Driven through a subclass recording what the click would open.
func _group_stick_click() -> void:
	var src := GDScript.new()
	src.source_code = """extends "res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"
var host: Node3D = null
var opened: Array = []
func _get_pointed_options_host(_p) -> Node3D:
	return host
func _open_options_for(h: Node3D) -> void:
	opened.append("options:" + str(h.name))
func _toggle_menu() -> void:
	opened.append("menu")
func _hide_menu() -> void:
	pass
func _note_menu_verb_used() -> void:
	pass
"""
	_ok(src.reload() == OK, "stickclick/the recording controller compiles")
	var menu := Node3D.new()
	menu.set_script(src)
	var tv := Node3D.new()
	tv.name = &"TV"
	menu.set("host", tv)
	menu.call("_on_controller_button", "primary_click")
	_eq(menu.get("opened"), ["options:TV"], "stickclick/free hand: the click opens the pointed object's menu")
	menu.set("host", null)
	menu.call("_on_controller_button", "primary_click")
	_eq(menu.get("opened"), ["options:TV", "menu"], "stickclick/pointing at nothing: the spawn menu")
	menu.set("opened", [])
	menu.set("disabled", true)
	menu.set("host", tv)
	menu.call("_on_controller_button", "primary_click")
	menu.set("host", null)
	menu.call("_on_controller_button", "primary_click")
	_eq(menu.get("opened"), [], "stickclick/held device owns the click: no object menu, no spawn menu")
	tv.free()
	menu.free()


## A hand carrying a console with its grip held grabbed the menu as soon as its
## ray crossed it, and dragged the menu off with the console (2026-11-29): the
## grab started on a grip HELD, and only a ray grab in progress was let off.
func _group_menu_grab() -> void:
	var origin := XROrigin3D.new()
	add_child(origin)
	var ctrl := XRController3D.new()
	ctrl.tracker = &"grab_test_hand"
	origin.add_child(ctrl)
	var pickup := XRToolsFunctionPickup.new()
	pickup.enabled = false
	ctrl.add_child(pickup)
	var tracker := XRControllerTracker.new()
	tracker.name = &"grab_test_hand"
	XRServer.add_tracker(tracker)
	# The menu's controller, its grab alone: kept out of the tree (its _ready builds the menu).
	var menu := Node3D.new()
	menu.set_script(load("res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"))
	menu.set("_right_ctrl", ctrl)
	var frame := func(grip: float) -> void:
		tracker.set_input(&"grip", grip)
		await get_tree().process_frame
		menu.call("_process_grab", 0.016, true, false)
	await frame.call(0.0)
	await frame.call(1.0)
	_ok(bool(menu.get("_grab_active")), "grab/a grip pressed on the menu by an empty hand takes it")
	await frame.call(0.0)
	_ok(not bool(menu.get("_grab_active")), "grab/and letting go lets it go")

	# Held from before the ray reached the menu: no press, no grab.
	menu.set("_grip_was", {ctrl: true})
	await frame.call(1.0)
	_ok(not bool(menu.get("_grab_active")), "grab/a grip held from before is not a press on the menu")
	await frame.call(0.0)

	# Pressed while the hand holds something.
	var held := Node3D.new()
	add_child(held)
	pickup.picked_up_object = held
	await frame.call(1.0)
	_ok(not bool(menu.get("_grab_active")), "grab/a hand holding something never takes the menu")
	pickup.picked_up_object = null
	held.queue_free()
	XRServer.remove_tracker(tracker)
	menu.free()
	origin.queue_free()
	await get_tree().process_frame


# ── tokens/ — what a console row asks SpawnMenuController for ─────────────────

## A row's token is written by SpawnCatalog.spawn_token and read back by
## model_of_token, and the two have to agree for EVERY id a row can carry. A
## mod's model id has a colon in it. Read with a split at every colon it lost
## everything after that colon, the game knew no such model, and the platform's
## first row was spawned whichever one was picked: the Super Famicom beside the
## Super NES, a PS one beside the PlayStation.
func _group_tokens() -> void:
	for row: Array in [
			["nes", "nes", "tokens/a shipped console"],
			["snes", "xenu.sfc:shvc001", "tokens/a mod's console keeps the whole of its id"],
			["psx", "xenu.psone:scph101", "tokens/a mod's console beside the game's own"],
			["x68000", "", "tokens/a row with no model still says its system"],
	]:
		var token := SpawnCatalog.spawn_token(str(row[0]), {"model_id": str(row[1])})
		var asked := SpawnCatalog.model_of_token(token)
		_eq(asked.size(), 2, "%s: two answers" % row[2])
		_eq(asked[0], str(row[0]), "%s: the system" % row[2])
		_eq(asked[1], str(row[1]), "%s: the model" % row[2])
	var short := SpawnCatalog.model_of_token("model:")
	_ok(short.size() == 2 and short[0].is_empty() and short[1].is_empty(),
		"tokens/a token cut short answers with nothing, and does not throw")
	# A computer's card offers the keyboard and mouse, but not one whose case is the
	# keyboard (the C64's and the VIC-20's wedges).
	var kb := {}
	for sys: String in ["dos", "c64", "vic20"]:
		var spawns: Array = SpawnCatalog.items_for(sys).map(func(i: Dictionary) -> String: return str(i.get("spawn", "")))
		kb[sys] = [spawns.has("retro_keyboard"), spawns.has("retro_mouse")]
	_eq(kb, {"dos": [true, true], "c64": [false, false], "vic20": [false, false]},
		"tokens/keyboard and mouse rows on a computer's card, not on the C64's or the VIC-20's")

	# Asked for in one of its colors, the color is a field of its own in front
	# and the rest reads back as it did.
	var item := {"model_id": "xenu.n64:nus001"}
	var plain := SpawnCatalog.spawn_token("n64", item)
	var green := SpawnCatalog.spawn_token("n64", item, "jungle_green")
	_eq(plain, "model:n64:xenu.n64:nus001", "tokens/a console as it comes is asked for as before")
	_eq(green, "model_as:jungle_green:n64:xenu.n64:nus001", "tokens/a color goes in front, under a prefix of its own")
	_eq([SpawnCatalog.variant_of_token(plain), SpawnCatalog.variant_of_token(green)], ["", "jungle_green"],
		"tokens/and reads back: nothing for the plain one")
	var back := SpawnCatalog.model_of_token(green)
	_eq([back[0], back[1]], ["n64", "xenu.n64:nus001"], "tokens/with the system and the whole of the model id behind it")
	_ok(SpawnCatalog.is_model_token(plain) and SpawnCatalog.is_model_token(green)
		and not SpawnCatalog.is_model_token("speaker_cable:red:"),
		"tokens/both are a console's token, and a lead's is not")
	# Any other row asked for in a color keeps its own token whole, colons and
	# all, behind the color.
	var pad_row := {"kind": "peripheral", "spawn": "mod:xenu.pads:six"}
	var pad_plain := SpawnCatalog.spawn_token("genesis", pad_row)
	var pad_red := SpawnCatalog.spawn_token("genesis", pad_row, "red")
	_eq([pad_plain, pad_red], ["mod:xenu.pads:six", "as:red:mod:xenu.pads:six"],
		"tokens/a peripheral's token is its own, with the color in front when one is asked for")
	_eq([SpawnCatalog.variant_of_token(pad_plain), SpawnCatalog.variant_of_token(pad_red)], ["", "red"],
		"tokens/and its color reads back")
	_eq([SpawnCatalog.plain_token(pad_plain), SpawnCatalog.plain_token(pad_red), SpawnCatalog.plain_token("as:")],
		["mod:xenu.pads:six", "mod:xenu.pads:six", ""],
		"tokens/and what is left is the token to spawn")
	_ok(not SpawnCatalog.is_model_token(pad_red), "tokens/a peripheral in a color is not a console's token")
	var cut := SpawnCatalog.model_of_token("model_as:")
	_ok(cut.size() == 2 and cut[0].is_empty() and cut[1].is_empty() and SpawnCatalog.variant_of_token("model_as:").is_empty(),
		"tokens/a colored token cut short answers with nothing too")


## SpawnCatalog.parse_token is the one reader of every prefixed token the
## controller is sent. Each prefix has to be caught BEFORE the token is compared
## whole: one that fell through spawned a console with the token as its systemid.
func _group_parse_token() -> void:
	var model := SpawnCatalog.parse_token("model_as:jungle_green:n64:xenu.n64:nus001")
	_eq([model["kind"], model["systemid"], model["model_id"], model["model_variant"], model["variant"]],
		[SpawnCatalog.TokenKind.MODEL, "n64", "xenu.n64:nus001", "jungle_green", ""],
		"parse/a console in a color: system, whole model id, and its color")
	var red_pad := SpawnCatalog.parse_token("as:red:mod:xenu.pads:six")
	_eq([red_pad["kind"], red_pad["mod_type"], red_pad["variant"], red_pad["token"]],
		[SpawnCatalog.TokenKind.MOD, "xenu.pads:six", "red", "mod:xenu.pads:six"],
		"parse/a peripheral in a color: the color off the front, the rest read as its own token")
	var lead := SpawnCatalog.parse_token("speaker_cable:red:2.5")
	_eq([lead["kind"], lead["color"], lead["has_length"], lead["length"]], [SpawnCatalog.TokenKind.SPEAKER_CABLE, "red", true, 2.5],
		"parse/a lead's color and length")
	var old_lead := SpawnCatalog.parse_token("speaker_cable:")
	_eq([old_lead["color"], old_lead["has_length"]], ["", false],
		"parse/a lead token from before lengths says it has none")
	var card := SpawnCatalog.parse_token("memcard:ps2:My Card")
	_eq([card["kind"], card["family"], card["card_id"]], [SpawnCatalog.TokenKind.MEMCARD, "ps2", "My Card"],
		"parse/an existing card: family, then the id after the FIRST colon")
	var bare_card := SpawnCatalog.parse_token("memcard:Old Card")
	_eq([bare_card["family"], bare_card["card_id"]], ["playstation", "Old Card"],
		"parse/a card token with no family is a PlayStation card")
	var blank := SpawnCatalog.parse_token("n64_memory_card")
	_eq([blank["kind"], blank["family"]], [SpawnCatalog.TokenKind.BLANK_MEMCARD, "n64"], "parse/a blank card of a family")
	var rx := SpawnCatalog.parse_token("pad_receiver:abc123:2")
	_eq([rx["kind"], rx["guid"], rx["ordinal"]], [SpawnCatalog.TokenKind.PAD_RECEIVER, "abc123", 2], "parse/a pad receiver's pad")
	_eq([SpawnCatalog.parse_token("expansion:sega32x")["expansion_id"],
		SpawnCatalog.parse_token("tv:pvm")["shell"]], ["sega32x", "pvm"],
		"parse/an expansion's id and a set's shell")
	for literal: String in ["tv", "cartridge", "snes", "light_gun"]:
		var plain := SpawnCatalog.parse_token(literal)
		_eq([plain["kind"], plain["token"]], [SpawnCatalog.TokenKind.PLAIN, literal], "parse/'%s' is read whole" % literal)


# ── colors/ — a console that comes in several ───────────────────────────────

## A model row may list the colors its shell comes in. The card's row for it is
## then held to pick one, as a ROM's row is held to pick a cartridge's shell, and
## pressed to spawn the first, which is the row as it comes.
func _group_colors() -> void:
	const OWNER := "menu.colors"
	const MODEL := "menu.colors:box"
	const SYS := "zz_colors"
	const SCRIPT := "res://Tests/variant_model_fixture.gd"
	var row := {"platform": SYS, "label": "Box", "script": SCRIPT,
		"variants": [{"id": "gray", "label": "Gray", "color": Color(0.2, 0.2, 0.2)},
			{"id": "green", "label": "Jungle", "color": "#1e8e3e"}]}
	_eq(SystemModelRegistry.register_mod_row(MODEL, row, OWNER), "", "colors/a row that lists its colors registers")
	_eq(SystemModelRegistry.variants_of(MODEL).size(), 2, "colors/and says which they are")
	_eq(SystemModelRegistry.variants_of("nes").size(), 0, "colors/a model with one color lists none")
	_eq(SystemModelRegistry.variant_color({"color": "#1e8e3e"}).to_html(false), "1e8e3e",
		"colors/a swatch is given as '#rrggbb'")
	_eq(SystemModelRegistry.variant_color({"color": Color(0.2, 0.2, 0.2)}), Color(0.2, 0.2, 0.2),
		"colors/or as a Color")
	for bad: Array in [
			["not a list", "gray"],
			["an entry that is not a dictionary", ["gray"]],
			["no id", [{"label": "Gray"}]],
			["a colon in an id", [{"id": "a:b"}]],
			["the same id twice", [{"id": "gray"}, {"id": "gray"}]],
			["a color that is not one", [{"id": "gray", "color": "grayish"}]],
	]:
		var broken := {"platform": SYS, "label": "X", "script": SCRIPT, "variants": bad[1]}
		_ok(not SystemModelRegistry.register_mod_row("menu.colors:bad", broken, OWNER).is_empty(),
			"colors/refused: %s" % bad[0])

	var found := {}
	var plain_rows := 0
	for item: Dictionary in SpawnCatalog.items_for(SYS):
		if str(item.get("model_id", "")) == MODEL:
			found = item
		elif not item.has("variants"):
			plain_rows += 1
	_eq((found.get("variants", []) as Array).size(), 2, "colors/the card's item for that console carries them")
	# A row kept only so that rooms saved naming it still load.
	_eq(SystemModelRegistry.register_mod_row("menu.colors:old", {"platform": SYS, "label": "Box (Green)", "script": SCRIPT,
		"unlisted": true}, OWNER), "", "colors/a row may be kept off the card")
	var offered: Array = []
	for item: Dictionary in SpawnCatalog.items_for(SYS):
		offered.append(str(item.get("model_id", "")))
	_ok(not offered.has("menu.colors:old") and offered.has(MODEL)
		and str(SystemModelRegistry.resolve("menu.colors:old", SYS).get("id", "")) == "menu.colors:old",
		"colors/the card does not offer it, and a save that names it still resolves to it")
	_ok(plain_rows > 0, "colors/and the card's other rows carry none")

	# The card itself. Its page is a plain column, built with no menu round it.
	var holder := Control.new()
	add_child(holder)
	_spawned.append(holder)
	var view := SpawnMenuSpawnView.new()
	holder.add_child(view)
	var page := VBoxContainer.new()
	holder.add_child(page)
	var sent: Array[String] = []
	view.spawn_requested.connect(func(token: String) -> void: sent.append(token))
	view._populate_systems_detail(SYS, page)
	await get_tree().process_frame
	var console: Button = null
	var others_hold := 0
	# A row of the column, or (a theme with spawn tiles) a tile in a section's
	# flow, its name then kept on it.
	for child in page.find_children("*", "Button", true, false):
		var btn := child as Button
		var row_name := str(btn.get_meta(SpawnMenuSpawnView.META_TILE_TITLE, btn.text))
		if row_name.contains("Box"):
			console = btn
		elif btn.has_node("HoldPress") and not row_name.contains("Controller") and not row_name.contains("Light Gun"):
			# The RETRO XR pad and gun come in colours of their own, so their rows are held too.
			others_hold += 1
	var hold := console.get_node_or_null("HoldPress") as HoldPress if console != null else null
	_ok(hold != null, "colors/the console's row can be held")
	_eq(others_hold, 0, "colors/and no other row on the card can")
	if hold == null:
		SystemModelRegistry.drop_mod(OWNER)
		return
	var plain := "model:%s:%s" % [SYS, MODEL]

	console.button_down.emit()
	hold.advance(0.3)
	console.pressed.emit()
	console.button_up.emit()
	_eq(sent, [plain] as Array[String], "colors/pressed, it spawns the console as it comes")
	_ok(view._spawn_options_panel == null, "colors/and opens nothing")

	sent.clear()
	console.button_down.emit()
	hold.advance(HoldPress.HOLD_SECONDS + 0.1)
	console.pressed.emit()
	console.button_up.emit()
	var panel := view._spawn_options_panel
	_ok(panel != null and sent.is_empty(), "colors/held for a second, it opens the panel and spawns nothing")
	var grid := panel.find_child("Variants", true, false) as GridContainer if panel != null else null
	var swatches: Array = grid.get_children() if grid != null else []
	_eq(swatches.size(), 2, "colors/with a swatch for each color")
	if swatches.size() == 2:
		var first := swatches[0] as Button
		var second := swatches[1] as Button
		_eq([first.text, second.text], ["Gray", "Jungle"], "colors/each under its own name")
		_ok(first.button_pressed and not second.button_pressed, "colors/open on the first, which is the row's own")
		var fill := second.get_theme_stylebox("normal") as StyleBoxFlat
		_ok(fill != null and fill.bg_color.is_equal_approx(Color.html("#1e8e3e")), "colors/each painted its color")
		(panel.find_child("SpawnVariant", true, false) as Button).pressed.emit()
		_eq(sent, [plain] as Array[String], "colors/SPAWN on the first asks for no color at all")
		_ok(view._spawn_options_panel == null, "colors/and closes the panel")

		sent.clear()
		console.button_down.emit()
		hold.advance(HoldPress.HOLD_SECONDS + 0.1)
		console.pressed.emit()
		console.button_up.emit()
		panel = view._spawn_options_panel
		grid = panel.find_child("Variants", true, false) as GridContainer if panel != null else null
		if grid != null and grid.get_child_count() == 2:
			(grid.get_child(1) as Button).pressed.emit()
			(panel.find_child("SpawnVariant", true, false) as Button).pressed.emit()
		_eq(sent, ["model_as:green:%s:%s" % [SYS, MODEL]] as Array[String],
			"colors/a swatch picked, SPAWN asks for the console in that color")
	await get_tree().process_frame

	# A row that is not a console's. One a mod adds lists its colors on the item;
	# one of the game's own is offered them by its token.
	var pad_colors := [{"id": "gray", "label": "Gray", "color": "#888888"}, {"id": "red", "label": "Red", "color": "#cc2222"}]
	_eq(SpawnCatalog.register_mod_peripherals(SYS, [{"label": "Mod Pad", "spawn": "mod:menu.colors:pad", "variants": pad_colors}], OWNER),
		"", "colors/a mod's own row may list colors")
	_ok(not SpawnCatalog.register_mod_peripherals(SYS, [{"label": "Bad Pad", "spawn": "x", "variants": [{"id": "a:b"}]}], OWNER).is_empty(),
		"colors/and is refused when they are malformed")
	_eq(SpawnCatalog.register_mod_row_variants("light_gun", pad_colors, OWNER), "", "colors/a row of the game's own can be offered colors by its token")
	_ok(not SpawnCatalog.register_mod_row_variants("light_gun", pad_colors, "menu.other").is_empty(),
		"colors/a color another mod already offered there is refused")
	_ok(not SpawnCatalog.register_mod_row_variants("light_gun2", [{"id": ""}], OWNER).is_empty(),
		"colors/and not malformed ones")
	var mod_pad := {}
	for item: Dictionary in SpawnCatalog.items_for(SYS):
		if str(item.get("spawn", "")) == "mod:menu.colors:pad":
			mod_pad = item
	_eq((mod_pad.get("variants", []) as Array).size(), 2, "colors/the card's item for the mod's row carries them")
	var gun := {}
	for item: Dictionary in SpawnCatalog.items_for("nes"):
		if str(item.get("spawn", "")) == "light_gun":
			gun = item
	_eq((gun.get("variants", []) as Array).size(), 2, "colors/and so does the game's own row, wherever it is carded")
	# A token several cards share, each row spawning its own console's thing: offered
	# on one card, the others' rows are left as they were.
	_eq(SpawnCatalog.register_mod_row_variants("memory_card", pad_colors, OWNER, "ps2"), "",
		"colors/a shared token can be offered colors on one card")
	var card_colors := {}
	for card_sys: String in ["ps2", "psx", "gc"]:
		for item: Dictionary in SpawnCatalog.items_for(card_sys):
			if str(item.get("spawn", "")) == "memory_card":
				card_colors[card_sys] = (item.get("variants", []) as Array).size()
	_eq(card_colors, {"ps2": 2, "psx": 0, "gc": 0}, "colors/and only that card's row carries them")
	var pad_page := VBoxContainer.new()
	holder.add_child(pad_page)
	view._populate_systems_detail(SYS, pad_page)
	await get_tree().process_frame
	var pad_btn: Button = null
	for child in pad_page.find_children("*", "Button", true, false):
		var pad_row := child as Button
		if str(pad_row.get_meta(SpawnMenuSpawnView.META_TILE_TITLE, pad_row.text)).contains("Mod Pad"):
			pad_btn = pad_row
	var pad_hold := pad_btn.get_node_or_null("HoldPress") as HoldPress if pad_btn != null else null
	_ok(pad_hold != null, "colors/a peripheral's row with colors can be held too")
	if pad_hold != null:
		sent.clear()
		pad_btn.button_down.emit()
		pad_hold.advance(0.3)
		pad_btn.pressed.emit()
		pad_btn.button_up.emit()
		_eq(sent, ["mod:menu.colors:pad"] as Array[String], "colors/pressed, it spawns as it comes")
		sent.clear()
		pad_btn.button_down.emit()
		pad_hold.advance(HoldPress.HOLD_SECONDS + 0.1)
		pad_btn.pressed.emit()
		pad_btn.button_up.emit()
		var pad_panel := view._spawn_options_panel
		var pad_grid := pad_panel.find_child("Variants", true, false) as GridContainer if pad_panel != null else null
		if pad_grid != null and pad_grid.get_child_count() == 2:
			(pad_grid.get_child(1) as Button).pressed.emit()
			(pad_panel.find_child("SpawnVariant", true, false) as Button).pressed.emit()
		_eq(sent, ["as:red:mod:menu.colors:pad"] as Array[String], "colors/held and picked, it asks for itself in that color")
		# The row says it can be held, and with what a press gives; held, a color
		# can be made that press's color, and is kept.
		# A row wears one swatch; a tile wears a strip of the colors it comes in.
		var strip := pad_btn.get_node_or_null("TileVariants")
		_ok(pad_btn.icon != null or (strip != null and strip.find_children("*", "TextureRect", true, false).size() == 2),
			"colors/a row that can be held wears a swatch")
		var pad_key := "%s|%s" % [SYS, "mod:menu.colors:pad"]
		var pad_was := AppPrefs.spawn_default(pad_key)
		AppPrefs.set_spawn_default(pad_key, "")
		pad_btn.button_down.emit()
		pad_hold.advance(HoldPress.HOLD_SECONDS + 0.1)
		pad_btn.pressed.emit()
		pad_btn.button_up.emit()
		pad_panel = view._spawn_options_panel
		pad_grid = pad_panel.find_child("Variants", true, false) as GridContainer if pad_panel != null else null
		var make := pad_panel.find_child("MakeDefault", true, false) as Button if pad_panel != null else null
		_ok(make != null and make.disabled, "colors/held, the panel opens on the row's default, as it comes")
		if pad_grid != null and make != null:
			(pad_grid.get_child(1) as Button).pressed.emit()
			_ok(not make.disabled, "colors/another color picked can be made the default")
			make.pressed.emit()
			_eq(AppPrefs.spawn_default(pad_key), "red", "colors/and is kept for this row")
			_ok(make.disabled, "colors/and the button then says it is the default")
		view._close_spawn_options_panel()
		sent.clear()
		pad_btn.button_down.emit()
		pad_hold.advance(0.3)
		pad_btn.pressed.emit()
		pad_btn.button_up.emit()
		_eq(sent, ["as:red:mod:menu.colors:pad"] as Array[String], "colors/pressed now, the row spawns its default")
		pad_btn.button_down.emit()
		pad_hold.advance(HoldPress.HOLD_SECONDS + 0.1)
		pad_btn.pressed.emit()
		pad_btn.button_up.emit()
		pad_panel = view._spawn_options_panel
		pad_grid = pad_panel.find_child("Variants", true, false) as GridContainer if pad_panel != null else null
		_ok(pad_grid != null and (pad_grid.get_child(1) as Button).button_pressed
			and not (pad_grid.get_child(0) as Button).button_pressed,
			"colors/and held again, the panel opens on it")
		view._close_spawn_options_panel()
		_eq(SpawnMenuSpawnView._row_default(pad_key, pad_colors), "red", "colors/a kept default the row still lists is read back")
		_eq(SpawnMenuSpawnView._row_default(pad_key, [pad_colors[0]]), "", "colors/one the row no longer lists is ignored")
		# Turned where it stands (Q / E, a pointing controller's face buttons):
		# the next color becomes the default and is what the tile is pictured as.
		_ok(not view.turn_pointed_tile(1), "turn/with no tile pointed at, the key is not the menu's")
		var first_id := str((pad_colors[0] as Dictionary).get("id", ""))
		pad_btn.set_meta(SpawnMenuSpawnView.META_HOLD_SHOWN, first_id)
		_ok(view._turn_tile(pad_btn, 1), "turn/a tile with colors turns")
		_eq(AppPrefs.spawn_default(pad_key), "red", "turn/the next color is made the row's default")
		_eq(str(pad_btn.get_meta(SpawnMenuSpawnView.META_SPAWN_TOKEN, "")), "as:red:mod:menu.colors:pad",
			"turn/and is what the tile is pictured as")
		_ok(view._turn_tile(pad_btn, 1), "turn/turned past the last, it comes round to the first")
		_eq(AppPrefs.spawn_default(pad_key), first_id, "turn/the first is kept by its id, not as never chosen")
		_eq(str(pad_btn.get_meta(SpawnMenuSpawnView.META_SPAWN_TOKEN, "")), "mod:menu.colors:pad",
			"turn/and the first is pictured as the row comes")
		sent.clear()
		pad_btn.button_down.emit()
		pad_hold.advance(0.3)
		pad_btn.pressed.emit()
		pad_btn.button_up.emit()
		_eq(sent, ["mod:menu.colors:pad"] as Array[String], "turn/a press then spawns what it was turned to")
		_ok(view._turn_tile(pad_btn, -1), "turn/and back the other way")
		_eq(AppPrefs.spawn_default(pad_key), "red", "turn/back from the first is the last")
		var colorless := Button.new()
		_ok(not view._turn_tile(colorless, 1), "turn/a tile with no colors does not turn")
		colorless.free()
		AppPrefs.set_spawn_default(pad_key, pad_was)
	await get_tree().process_frame

	SystemModelRegistry.drop_mod(OWNER)
	SpawnCatalog.drop_mod(OWNER)
	_eq(SystemModelRegistry.variants_of(MODEL).size(), 0, "colors/with the row gone there is nothing to pick")
	var gun_after := {}
	for item: Dictionary in SpawnCatalog.items_for("nes"):
		if str(item.get("spawn", "")) == "light_gun":
			gun_after = item
	_ok(not gun_after.is_empty() and gun_after.get("variants", []) == SpawnCatalog.RETROPAD_VARIANTS,
		"colors/and the game's own row is as it was once the mod is gone: its own colours")


# ── formats/ — the strings the options panel prints ───────────────────────────

func _group_formats() -> void:
	_eq(RommSpawnSync._commas(0), "0", "formats/zero needs no separator")
	_eq(RommSpawnSync._commas(999), "999", "formats/three digits need no separator")
	_eq(RommSpawnSync._commas(1000), "1,000", "formats/four digits gain one")
	_eq(RommSpawnSync._commas(1234567), "1,234,567", "formats/seven digits gain two")

	# The mixer rate, printed beside a switch. 48000 must not read "48.0".
	_eq(SpawnMenuOptionsView._khz(48000.0), "48", "formats/a whole rate drops its decimal")
	_eq(SpawnMenuOptionsView._khz(44100.0), "44.1", "formats/a fractional rate keeps one")


# ── fit/ — cover art scaled into its box ──────────────────────────────────────

## _fit_within is the one piece of image handling here that is pure arithmetic,
## and it runs on every piece of downloaded art. Two rules matter: it never
## enlarges (an upscaled thumbnail is worse than a small one), and it preserves
## aspect, since a stretched box render is the visible symptom.
func _group_fit() -> void:
	var small := Image.create(40, 30, false, Image.FORMAT_RGB8)
	SpawnMenuSpawnView._fit_within(small, Vector2i(200, 200))
	_eq(Vector2i(small.get_width(), small.get_height()), Vector2i(40, 30),
		"fit/an image already inside the box is left alone")

	var wide := Image.create(400, 100, false, Image.FORMAT_RGB8)
	SpawnMenuSpawnView._fit_within(wide, Vector2i(200, 200))
	_eq(Vector2i(wide.get_width(), wide.get_height()), Vector2i(200, 50),
		"fit/a wide image is bounded by its width")

	var tall := Image.create(100, 400, false, Image.FORMAT_RGB8)
	SpawnMenuSpawnView._fit_within(tall, Vector2i(200, 200))
	_eq(Vector2i(tall.get_width(), tall.get_height()), Vector2i(50, 200),
		"fit/a tall image is bounded by its height")

	# A sliver must not round to zero: a 0-pixel image is not a valid texture.
	var sliver := Image.create(4000, 3, false, Image.FORMAT_RGB8)
	SpawnMenuSpawnView._fit_within(sliver, Vector2i(200, 200))
	_ok(sliver.get_width() >= 1 and sliver.get_height() >= 1,
		"fit/an extreme aspect never rounds a side to zero",
		"%dx%d" % [sliver.get_width(), sliver.get_height()])


# ── hold/ — a press held for a second opens a sub-menu instead ─────────────

## HoldPress is driven through the button's own signals and its public advance(),
## so the wait costs nothing. Every case counts BOTH signals: a hold that also
## clicks spawns the thing the player was trying to choose a colour for.
func _group_hold() -> void:
	var btn := Button.new()
	add_child(btn)
	_spawned.append(btn)
	var hold := HoldPress.attach(btn)
	var seen := {"clicked": 0, "held": 0}
	hold.clicked.connect(func() -> void: seen["clicked"] += 1)
	hold.held.connect(func() -> void: seen["held"] += 1)
	await get_tree().process_frame

	btn.button_down.emit()
	hold.advance(0.3)
	btn.pressed.emit()
	btn.button_up.emit()
	_eq([seen["clicked"], seen["held"]], [1, 0], "hold/a short press clicks and opens nothing")

	seen["clicked"] = 0
	btn.button_down.emit()
	hold.advance(HoldPress.HOLD_SECONDS - 0.1)
	_eq(seen["held"], 0, "hold/nothing opens before the hold time")
	hold.advance(0.2)
	_eq(seen["held"], 1, "hold/the hold time opens the sub-menu, pointer still down")
	hold.advance(5.0)
	_eq(seen["held"], 1, "hold/and only once however long it stays down")
	btn.pressed.emit()
	btn.button_up.emit()
	_eq(seen["clicked"], 0, "hold/the release after a hold does not click")

	btn.button_down.emit()
	btn.pressed.emit()
	btn.button_up.emit()
	_eq(seen["clicked"], 1, "hold/the next press clicks again")

	seen["clicked"] = 0
	seen["held"] = 0
	btn.button_down.emit()
	hold.advance(HoldPress.HOLD_SECONDS * 0.6)
	btn.mouse_exited.emit()
	hold.advance(HoldPress.HOLD_SECONDS * 0.6)
	_eq(seen["held"], 0, "hold/leaving the button gives the hold up")

	hold.hold_enabled = false
	btn.button_down.emit()
	hold.advance(HoldPress.HOLD_SECONDS * 2.0)
	btn.pressed.emit()
	btn.button_up.emit()
	_eq([seen["clicked"], seen["held"]], [1, 0], "hold/switched off, a long press is a click")

	# A pooled row: every listener swept off `pressed`, then rebound mid-hold.
	hold.hold_enabled = true
	btn.button_down.emit()
	hold.advance(HoldPress.HOLD_SECONDS + 0.5)
	for c: Dictionary in btn.pressed.get_connections():
		btn.pressed.disconnect(c["callable"])
	hold.reset()
	hold.ensure_connected()
	seen["clicked"] = 0
	btn.pressed.emit()
	_eq(seen["clicked"], 1, "hold/a rebound row forgets the last entry's hold")

	_ok(SpawnMenuSpawnView._has_spawn_options("n64")
		and SpawnMenuSpawnView._has_spawn_options("gb")
		and SpawnMenuSpawnView._has_spawn_options("nes")
		and not SpawnMenuSpawnView._has_spawn_options("genesis"),
		"hold/an N64, Game Boy or NES ROM row opens one, a Genesis row does not")

	# The sub-menu itself: what SPAWN hands on for the palette, and for a colour
	# mixed on the Custom sliders. It opens beside the view, so the view has a parent.
	var holder := Control.new()
	add_child(holder)
	_spawned.append(holder)
	var view := SpawnMenuSpawnView.new()
	holder.add_child(view)
	var sent := {"options": null}
	var spawn := func(options: Dictionary) -> void: sent["options"] = options
	var panel_part := func(part: String) -> Control:
		return view._spawn_options_panel.find_child(part, true, false) as Control
	var press_text := func(text: String) -> void:
		for b: Node in view._spawn_options_panel.find_children("*", "Button", true, false):
			if (b as Button).text.strip_edges() == text:
				(b as Button).pressed.emit()
				return
		_ok(false, "hold/no button reads %s" % text)

	view._show_cart_spawn_options("n64", "Selftest", spawn)
	var custom := panel_part.call("ShellCustom") as Button
	var hue := panel_part.call("ShellHue") as HSlider
	_ok(custom != null and hue != null and panel_part.call("ShellSaturation") != null
		and panel_part.call("ShellBrightness") != null and panel_part.call("ShellFlake") != null,
		"hold/the shell list ends in a Custom swatch, its three sliders and a flake switch")
	_ok(custom != null and not custom.button_pressed, "hold/Custom is not chosen until it is touched")
	press_text.call("+  SPAWN")
	_eq(sent["options"], {}, "hold/untouched, SPAWN forces nothing")

	view._show_cart_spawn_options("n64", "Selftest", spawn)
	custom = panel_part.call("ShellCustom") as Button
	hue = panel_part.call("ShellHue") as HSlider
	hue.value = 10.0
	var want := "#" + Color.from_hsv(10.0 / 360.0, SpawnMenuSpawnView.CUSTOM_SHELL_START.s,
		SpawnMenuSpawnView.CUSTOM_SHELL_START.v).to_html(false)
	_ok(custom.button_pressed and custom.text.contains(want),
		"hold/moving a slider picks Custom and shows its colour", custom.text)
	press_text.call("+  SPAWN")
	_eq(sent["options"], {"shell_color": want}, "hold/SPAWN hands on the mixed colour alone")

	view._show_cart_spawn_options("n64", "Selftest", spawn)
	(panel_part.call("ShellFlake") as BaseButton).button_pressed = true
	custom = panel_part.call("ShellCustom") as Button
	_ok(custom.button_pressed and custom.text.contains("metal flakes"),
		"hold/the flake switch picks Custom too", custom.text)
	press_text.call("+  SPAWN")
	var flaked: Dictionary = sent["options"]
	_ok(flaked.get("shell_flake", false) == true and str(flaked.get("shell_color", "")).begins_with("#")
		and not flaked.has("shell_preset"), "hold/and SPAWN hands on the flake with the colour", str(flaked))

	view._show_cart_spawn_options("n64", "Selftest", spawn)
	(panel_part.call("ShellFlake") as BaseButton).button_pressed = true
	press_text.call("Blue")
	press_text.call("+  SPAWN")
	_eq(sent["options"], {"shell_preset": "blue"}, "hold/a palette swatch after mixing drops the mix")

	# The card's look: shells are squares of their plastic that name themselves on
	# the heading, bodies are chips, and the mixer is there only for Custom.
	view._show_cart_spawn_options("n64", "Selftest", spawn)
	var find_text := func(text: String) -> Button:
		for b: Node in view._spawn_options_panel.find_children("*", "Button", true, false):
			if (b as Button).text.strip_edges() == text:
				return b as Button
		return null
	var readout := panel_part.call("ShellName") as Label
	var mixer := panel_part.call("ShellMixer") as Control
	var blue := find_text.call("Blue") as ShellSwatch
	var two_tone := find_text.call("Gold front, silver back") as ShellSwatch
	_ok(blue != null and blue.custom_minimum_size == Vector2(ShellSwatch.SIDE, ShellSwatch.SIDE)
		and blue.get_parent() is HFlowContainer, "hold/a shell is a square swatch in a row that wraps")
	_ok(two_tone != null and two_tone.back.a > 0.0 and not two_tone.back.is_equal_approx(two_tone.color)
		and blue.back.a == 0.0, "hold/a two-tone shell's swatch is its two halves, a plain one's is one")
	_ok(readout != null and readout.text == SpawnMenuSpawnView.AUTO_SHELL_NAME,
		"hold/the Shell heading reads Auto while nothing else is chosen")
	two_tone.mouse_entered.emit()
	_eq(readout.text, "Gold front, silver back", "hold/a swatch pointed at reads its name out")
	two_tone.mouse_exited.emit()
	_eq(readout.text, SpawnMenuSpawnView.AUTO_SHELL_NAME, "hold/and the chosen one's again once the pointer leaves")
	blue.button_pressed = true
	two_tone.mouse_entered.emit()
	two_tone.mouse_exited.emit()
	_eq(readout.text, "Blue", "hold/a chosen swatch is the name the heading goes back to")
	_ok(mixer != null and not mixer.visible, "hold/the color mixer is put away while a palette shell is chosen")
	custom = panel_part.call("ShellCustom") as Button
	custom.button_pressed = true
	custom.pressed.emit()
	_ok(mixer.visible and readout.text == custom.text and custom.text.begins_with("Custom"),
		"hold/choosing Custom opens the mixer and the heading reads the mix", readout.text)
	(panel_part.call("ShellHue") as HSlider).value = 300.0
	_eq(readout.text, custom.text, "hold/and follows the color as it is mixed")
	blue.button_pressed = true
	_ok(not mixer.visible, "hold/a palette shell after it puts the mixer away again")
	var bodies_row := panel_part.call("Bodies") as Control
	var usa := find_text.call("USA / PAL") as Button
	_ok(bodies_row is HFlowContainer and usa != null and usa.get_parent() == bodies_row
		and usa.theme_type_variation == &"Chip" and not (usa is ShellSwatch),
		"hold/the bodies are chips in a row that wraps, however many there are")
	view._close_spawn_options_panel()

	# The colors go with the body: asked the way the cartridge decides what it paints.
	for takes: String in ["n64", "snes", "gb", "gbc", "gba", "nes"]:
		_ok(SpawnMenuSpawnView._body_takes_color(takes, "", ""), "hold/a %s cartridge's body takes a shell color" % takes)
	var untinted := {"bodies": [{"id": "t.notint:plain", "label": "Plain", "size": Vector3(0.116, 0.075, 0.018),
		"model": "res://imported-assets/carts/nintendo_64/n64_cartridge_usa.glb"}]}
	_eq(ModCartShells.register("n64", untinted, "t.notint"), "", "hold/(a mod's N64 body with no tint registers)")
	_ok(not SpawnMenuSpawnView._body_takes_color("n64", "", "t.notint:plain"),
		"hold/a mod's body that named no shell plastic takes none")
	ModCartShells.drop_mod("t.notint")
	# A body that takes none is offered none: the section goes, and a color picked before it with it.
	view._show_cart_spawn_options("n64", "Selftest", spawn)
	var section := panel_part.call(String(SpawnMenuSpawnView.SHELL_SECTION)) as Control
	var swatch_box := panel_part.call("ShellSwatches") as VBoxContainer
	var auto_swatch := panel_part.call("ShellAuto") as Button
	var picked := {"shell_preset": "blue", "shell_color": "", "shell_flake": false, "body_region": ""}
	_ok(section != null and section.visible and swatch_box.get_parent() == section,
		"hold/the shell's heading, swatches and mixer are one section, shown for a body that takes a color")
	ModCartShells.register("n64", untinted, "t.notint")
	SpawnMenuSpawnView._fill_shell_swatches(swatch_box, "n64", "", picked, auto_swatch)
	_ok(not section.visible and str(picked["shell_preset"]).is_empty() and auto_swatch.button_pressed,
		"hold/a body that takes no color puts the section away and drops the color picked", str(picked))
	ModCartShells.drop_mod("t.notint")
	SpawnMenuSpawnView._fill_shell_swatches(swatch_box, "n64", "", picked, auto_swatch)
	_ok(section.visible, "hold/and a body that takes one brings it back")
	view._close_spawn_options_panel()

	# Pictures of the bodies: each tile is the cartridge SPAWN would give, repainted as the shell is picked.
	view._thumbs = MenuThumbBaker.new()
	view.add_child(view._thumbs)
	CartBodyPictures.forced = 1
	view._show_cart_spawn_options("n64", "Selftest", spawn)
	var keeper := view.find_child("BodyPictures", false, false) as CartBodyPictures
	var japan_tile := find_text.call("Japan") as CartBodyTile
	_ok(keeper != null and japan_tile != null and japan_tile.get_parent() is HFlowContainer,
		"hold/with pictures on, a body is a tile in the wrapping row and still found by its name")
	for i in 240:
		await get_tree().process_frame
		if keeper.settled() and keeper.cartridge_of(N64CartShell.REGION_JPN) != null:
			break
	var jp := keeper.cartridge_of(N64CartShell.REGION_JPN)
	var us := keeper.cartridge_of(N64CartShell.REGION_USA)
	_ok(jp != null and us != null and keeper.cartridge_of("") != null, "hold/every body's cartridge is built for its tile")
	_ok(jp != null and us != null and jp._body_model() != us._body_model() and jp._body_model().contains("jpn"),
		"hold/each tile's cartridge is in its own body", "%s / %s" % [jp._body_model() if jp != null else "", us._body_model() if us != null else ""])
	_ok(jp != null and jp.get_parent() == japan_tile.stage() and not jp.is_in_group("spawned") and jp.freeze,
		"hold/it stands on the tile's own stage, frozen and out of the room's groups")
	var shell_of := func(cart: RetroCartridge) -> String:
		var said := PackedStringArray()
		for surface: Dictionary in CartridgeColor.shell_surfaces(cart.get_node("CartModel")):
			var mat := (surface["mesh"] as MeshInstance3D).get_surface_override_material(int(surface["surface"]))
			var std := mat as BaseMaterial3D
			said.append(str(std.albedo_color) if std != null else (str(mat.get_class()) if mat != null else "own"))
		return ",".join(said)
	var grey: String = shell_of.call(jp)
	(find_text.call("Red") as Button).button_pressed = true
	(find_text.call("Red") as Button).pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(keeper.cartridge_of(N64CartShell.REGION_JPN) == jp and jp.shell_preset == &"red" and shell_of.call(jp) != grey,
		"hold/a swatch repaints the cartridge already on the tile", "%s -> %s" % [grey, shell_of.call(jp)])
	var fresh := await view._thumbs.build_medium("n64", "", "Selftest", {"body_region": N64CartShell.REGION_JPN, "shell_preset": "red"})
	add_child(fresh)
	_eq(shell_of.call(jp), shell_of.call(fresh), "hold/and it is painted as one spawned in that shell is")
	(panel_part.call("ShellHue") as HSlider).value = 120.0
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(jp.shell_color.begins_with("#") and jp.shell_preset == &"" and shell_of.call(jp) != shell_of.call(fresh),
		"hold/a color being mixed is painted on it too", jp.shell_color)
	fresh.queue_free()
	view._close_spawn_options_panel()
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(not is_instance_valid(keeper) and not is_instance_valid(jp), "hold/closing the card frees its pictures and their cartridges")
	CartBodyPictures.forced = 0
	view._show_cart_spawn_options("n64", "Selftest", spawn)
	_ok(not ((find_text.call("Japan") as Button) is CartBodyTile) and view.find_child("BodyPictures", false, false) == null,
		"hold/with pictures off the bodies are chips and nothing is built")
	view._close_spawn_options_panel()
	CartBodyPictures.forced = -1

	# The card's foot: SPAWN stands under the scroll, and the card is that much taller.
	var card := (load("res://Scenes/UI/spawn_options_card.tscn") as PackedScene).instantiate() as SpawnOptionsCard
	holder.add_child(card)
	card.open("Selftest").add_child(MenuStyle.spacer(400))
	var bare := card.wanted_px(100000.0).y
	var foot_btn := Button.new()
	foot_btn.custom_minimum_size = Vector2(0, 54)
	card.foot().add_child(foot_btn)
	var scroll_of := func(n: Node) -> ScrollContainer:
		var at := n.get_parent()
		while at != null and not (at is ScrollContainer):
			at = at.get_parent()
		return at as ScrollContainer
	_ok(scroll_of.call(foot_btn) == null and scroll_of.call(card.content()) != null,
		"hold/the card's foot is outside the scroll its rows are in")
	_ok(card.wanted_px(100000.0).y >= bare + 54.0 * SpawnOptionsCard.UI_SCALE,
		"hold/and the card grows by what stands there", "%s then %s" % [bare, card.wanted_px(100000.0).y])
	card.clear()
	await get_tree().process_frame
	_ok(is_equal_approx(card.wanted_px(100000.0).y, SpawnOptionsCard.MIN_HEIGHT * SpawnOptionsCard.UI_SCALE)
		and not is_instance_valid(foot_btn),
		"hold/emptied, the card's foot is emptied with it")
	card.queue_free()

	# The colour wheel beside the sliders: each follows the other.
	view._show_cart_spawn_options("n64", "Selftest", spawn)
	await get_tree().process_frame
	var wheel := panel_part.call("ShellWheel") as HsvWheel
	hue = panel_part.call("ShellHue") as HSlider
	var sat := panel_part.call("ShellSaturation") as HSlider
	var bright := panel_part.call("ShellBrightness") as HSlider
	custom = panel_part.call("ShellCustom") as Button
	_ok(wheel != null and wheel.size.x > 0.0, "hold/a colour wheel sits beside the sliders")
	hue.value = 200.0
	_ok(is_equal_approx(wheel.hue, 200.0 / 360.0), "hold/the hue slider turns the wheel's marker")
	# The top of the disc is a quarter turn round from red: 90 degrees, full saturation.
	wheel.pick_at(Vector2(wheel.size.x * 0.5, HsvWheel.MARKER_RADIUS))
	_ok(is_equal_approx(hue.value, 90.0) and is_equal_approx(sat.value, 100.0) and custom.button_pressed,
		"hold/a pick on the wheel sets hue and saturation and picks Custom", "%s %s" % [hue.value, sat.value])
	var hover := InputEventMouseMotion.new()
	hover.position = Vector2(wheel.size.x - HsvWheel.MARKER_RADIUS, wheel.size.y * 0.5)
	wheel._gui_input(hover)
	_ok(is_equal_approx(hue.value, 90.0), "hold/the pointer passing over the wheel picks nothing")
	var drag := hover.duplicate() as InputEventMouseMotion
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	wheel._gui_input(drag)
	_ok(is_equal_approx(hue.value, 0.0) and is_equal_approx(sat.value, 100.0),
		"hold/dragging with the trigger held picks: the right-hand rim is red", str(hue.value))
	wheel.pick_at(wheel.size * 0.5)
	_ok(is_equal_approx(sat.value, 0.0), "hold/the centre of the wheel is unsaturated")
	press_text.call("Blue")
	wheel.pick_at(wheel.size * 0.5)
	press_text.call("+  SPAWN")
	_eq(sent["options"], {"shell_color": "#" + Color.from_hsv(0.0, 0.0, bright.value / 100.0).to_html(false)},
		"hold/a wheel pick that moves no slider still picks Custom over a swatch")

	view._show_cart_spawn_options("gb", "Selftest", spawn)
	_ok(panel_part.call("ShellCustom") != null, "hold/a Game Boy cartridge can be mixed too")
	view._close_spawn_options_panel()


# ── delete/ — the trash can on a poster, video, DVD or album row ────────────

const DELETE_ROOT := "user://__spawn_menu_delete_selftest"


## The delete takes its root as an argument, so this whole group runs against a
## scratch folder and never goes near the player's posters or music. The view has
## no _ready and tolerates a null menu, so the REAL row builder and the REAL press
## handler are what gets driven — only the toast goes nowhere.
func _group_delete() -> void:
	var root := ProjectSettings.globalize_path(DELETE_ROOT)
	RomLibrary._remove_tree(root)
	DirAccess.make_dir_recursive_absolute(root)

	# What the scans hand over: a loose file, and a folder with things inside it
	# that no scan lists (cover art, a nested VIDEO_TS).
	var song := root.path_join("song.mp3")
	var other := root.path_join("other.mp3")
	var album := root.path_join("Album")
	_touch(song)
	_touch(other)
	_touch(album.path_join("01.flac"))
	_touch(album.path_join("cover.jpg"))
	_touch(album.path_join("VIDEO_TS").path_join("VTS_01_1.VOB"))
	# And a neighbour OUTSIDE the root, which nothing may ever reach.
	var outside_dir := root + "_outside"
	var outside := outside_dir.path_join("keep.mp3")
	_touch(outside)

	_ok(RomLibrary.is_library_entry(song, root), "delete/a file in the root is an entry")
	_ok(RomLibrary.is_library_entry(album, root), "delete/so is an album folder")
	_ok(not RomLibrary.is_library_entry(root, root), "delete/the root itself is not")
	_ok(not RomLibrary.is_library_entry(root + "/", root), "delete/nor with a trailing slash")
	_ok(not RomLibrary.is_library_entry(album.path_join("01.flac"), root),
		"delete/nor is a track inside an album")
	_ok(not RomLibrary.is_library_entry(root.path_join("../" + outside_dir.get_file() + "/keep.mp3"), root),
		"delete/nor a path that climbs out with ..")
	_ok(not RomLibrary.is_library_entry("", root) and not RomLibrary.is_library_entry(song, ""),
		"delete/nor anything empty")

	_ok(not RomLibrary.delete_library_entry(outside, root), "delete/a path outside the root is refused")
	_ok(not RomLibrary.delete_library_entry(root, root), "delete/and so is the root")
	_ok(FileAccess.file_exists(outside) and FileAccess.file_exists(song),
		"delete/a refusal removes nothing")

	# The real row, the real handler.
	var view := SpawnMenuSpawnView.new()
	add_child(view)
	_spawned.append(view)
	var vbox := VBoxContainer.new()
	view.add_child(vbox)
	var dels := {}
	for path: String in [song, other, album]:
		var spawn_btn := Button.new()
		spawn_btn.custom_minimum_size = Vector2(0, 72)
		view._add_media_row(vbox, spawn_btn, path, root)
		dels[path] = spawn_btn.get_parent().get_node("Delete")
	await get_tree().process_frame
	var trash := String.chr(MenuIcons.DELETE_FOREVER)
	var warn := String.chr(MenuIcons.ERROR)
	_eq((dels[song] as Button).text, trash, "delete/a row starts as a trash can")

	(dels[song] as Button).pressed.emit()
	_ok(FileAccess.file_exists(song), "delete/one tap deletes nothing")
	_eq((dels[song] as Button).text, warn, "delete/it arms, and says so")

	(dels[other] as Button).pressed.emit()
	_ok(FileAccess.file_exists(song) and FileAccess.file_exists(other),
		"delete/a tap on a second row is that row's FIRST tap")
	_eq([(dels[song] as Button).text, (dels[other] as Button).text], [trash, warn],
		"delete/and stands the first row down")

	(dels[song] as Button).pressed.emit()
	_ok(FileAccess.file_exists(song), "delete/so the first row needs two taps again")
	(dels[song] as Button).pressed.emit()
	_ok(not FileAccess.file_exists(song), "delete/the second tap deletes the file")
	_ok(FileAccess.file_exists(other), "delete/and only that file")

	# A rebuild inside the arm window: the new button inherits the warning.
	(dels[other] as Button).pressed.emit()
	var rebuilt_spawn := Button.new()
	view._add_media_row(vbox, rebuilt_spawn, other, root)
	var rebuilt: Button = rebuilt_spawn.get_parent().get_node("Delete")
	_eq(rebuilt.text, warn, "delete/a row rebuilt while armed is still armed")
	view._disarm_media_delete()
	_eq(rebuilt.text, trash, "delete/and it is the rebuilt button the timeout stands down")
	rebuilt.pressed.emit()
	_ok(FileAccess.file_exists(other), "delete/after the timeout a tap only arms again")

	(dels[album] as Button).pressed.emit()
	(dels[album] as Button).pressed.emit()
	_ok(not DirAccess.dir_exists_absolute(album), "delete/an album folder goes with everything in it")
	_ok(FileAccess.file_exists(outside), "delete/the folder next door is untouched")

	# The poster thumbnail is memoized by path, misses included.
	view._poster_thumb_cache[other] = null
	view._poster_thumb_order.append(other)
	rebuilt.pressed.emit()
	rebuilt.pressed.emit()
	_ok(not FileAccess.file_exists(other), "delete/(the poster stand-in was deleted)")
	_ok(not view._poster_thumb_cache.has(other) and not view._poster_thumb_order.has(other),
		"delete/a deleted poster leaves the thumbnail cache")

	RomLibrary._remove_tree(root)
	RomLibrary._remove_tree(outside_dir)
	_ok(not DirAccess.dir_exists_absolute(root) and not DirAccess.dir_exists_absolute(outside_dir),
		"delete/the scratch folders are gone afterwards")


func _touch(path: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("x")
	f.close()


# ── discs/ — which disc a file is, and the glyph that says so ─────────────────

## The numerals are a TABLE because the font's run is not regular: the filled 5
## sits one codepoint past where the stride of three puts it, and what IS at the
## stride is the outlined 5 — a glyph that renders, so has_char cannot tell the
## two apart and the codepoints are pinned here instead.
func _group_discs() -> void:
	_eq(MenuIcons.disc_number("Final Fantasy VII (USA) (Disc 2).cue"), 2,
		"discs/Redump's (Disc N) is read")
	_eq(MenuIcons.disc_number("Riven (USA) (Disk 5 of 5).chd"), 5,
		"discs/so is (Disk N of M), and it is N")
	_eq(MenuIcons.disc_number("Some Game [CD3].bin"), 3, "discs/and a bracketed [CDN]")
	_eq(MenuIcons.disc_number("Some Game (Disc 12).chd"), 12, "discs/two digits are one number")
	_eq(MenuIcons.disc_number("Disc Station 98 (Japan).chd"), 0,
		"discs/the word in a TITLE names no disc")
	_eq(MenuIcons.disc_number("Final Fantasy VII (USA).m3u"), 0,
		"discs/a playlist of every disc is no one disc")

	_eq(MenuIcons.disc_badge(1), String.chr(0xF03A4), "discs/disc 1 is md-numeric_1_box")
	_eq(MenuIcons.disc_badge(2), String.chr(0xF03A7), "discs/disc 2 is md-numeric_2_box")
	_eq(MenuIcons.disc_badge(5), String.chr(0xF03B1),
		"discs/disc 5 is the FILLED box, one past the stride")
	_eq(MenuIcons.disc_badge(0), "", "discs/no disc draws nothing")
	_eq(MenuIcons.disc_badge(12), "12", "discs/past the font's last box it is the plain number")

	# The main list reads a row's disc off one of two names.
	_eq(MenuIcons.disc_number(SpawnMenuSpawnView._row_filename(
		"C:/roms/psx/Game (USA) (Disc 2).cue", {"fs_name": "Game (USA) (Disc 1).chd"})), 2,
		"discs/a downloaded row is numbered by its own file, not the server's")
	_eq(MenuIcons.disc_number(SpawnMenuSpawnView._row_filename(
		"", {"fs_name": "Game (USA) (Disc 3).chd"})), 3,
		"discs/a row still on the server is numbered by the name RomM holds")
	_eq(MenuIcons.disc_number(SpawnMenuSpawnView._row_filename(
		"C:/roms/psx/Game (USA) (Disc 4)/Game.cue", {})), 4,
		"discs/a disc nested in a folder is numbered by the folder")
	_eq(MenuIcons.disc_number(SpawnMenuSpawnView._row_filename(
		"C:/roms (Disc 9)/psx/Game.cue", {})), 0,
		"discs/but nothing above that folder is read")

	var font: Font = load(MenuIcons.FONT_PATH)
	var missing: Array = []
	for disc: int in MenuIcons.DISC_BOXES:
		if not font.has_char(MenuIcons.DISC_BOXES[disc]):
			missing.append(disc)
	_ok(missing.is_empty(), "discs/the shipped font holds every box in the table", str(missing))


# ── variants/ — the game info page and the ROM Variants panel over it ─────────

## The star handler saves and then reloads the list, which would be the player's
## real gamelist.json. Held in memory instead: the panels are what is under test.
class _MemoryGamelists extends GamelistManager:
	func save_gamelist(_systemid: String) -> void:
		pass

	func invalidate(_systemid: String) -> void:
		pass


## Both panels are plain Controls parented to the view's PARENT, so the real ones
## can be built under a holder with no viewport anywhere. The view itself has no
## _ready, which is why it can stand in the tree here without assembling a menu.
func _group_variants() -> void:
	const SYS := "zz_variants"
	var holder := Control.new()
	add_child(holder)
	_spawned.append(holder)
	var browser := SystemGridBrowser.new()
	holder.add_child(browser)
	var view := SpawnMenuSpawnView.new()
	holder.add_child(view)
	view._cartridges_browser = browser
	view.core_db = CoreInfoDatabase.new()
	view.core_defaults = CoreDefaults.new()
	view.gamelist_manager = _MemoryGamelists.new()

	var disc1 := "Two Discs (USA) (Disc 1).cue"
	var disc2 := "Two Discs (Japan) (Disc 2).cue"
	var game := {"game_id": "1", "name": "Two Discs", "roms": [
		{"path": "./" + disc1, "romname": disc1, "region": "USA", "preferred": true},
		{"path": "./" + disc2, "romname": disc2, "region": "Japan"},
	]}
	view.gamelist_manager._gamelists[SYS] = {"games": [game]}
	var abs1 := GamelistManager.to_absolute_path(SYS, "./" + disc1)
	var abs2 := GamelistManager.to_absolute_path(SYS, "./" + disc2)
	var usa := "%s  USA" % MenuIcons.region_flag("USA")
	var japan := "%s  Japan" % MenuIcons.region_flag("Japan")

	view._show_game_detail_panel(game, SYS, abs1)
	var texts := _label_texts(view._game_detail_panel)
	_ok(texts.has(abs1) and texts.has(usa),
		"variants/the info page names the file's region beside the file", str(texts))

	view._show_rom_variants_panel(game, SYS)
	await get_tree().process_frame
	var discs: Array = []
	for n: Node in view._rom_variants_panel.find_children("Disc", "Label", true, false):
		discs.append((n as Label).text)
	_eq(discs, [MenuIcons.disc_badge(1), MenuIcons.disc_badge(2)],
		"variants/each row carries its own disc's numeral")

	var spawned: Array = []
	view.spawn_cartridge_requested.connect(
		func(path: String, _label: String, _systemid: String, _options: Dictionary) -> void:
			spawned.append(path))
	var spawn_btns := view._rom_variants_panel.find_children("Spawn", "Button", true, false)
	_eq(spawn_btns.size(), 2, "variants/every row has a spawn button")
	if spawn_btns.size() == 2:
		(spawn_btns[1] as Button).pressed.emit()
	_eq(spawned, [abs2], "variants/and it spawns THAT row's file, once")

	# Star the other disc. The page underneath described disc 1.
	for n: Node in view._rom_variants_panel.find_children("*", "Button", true, false):
		if (n as Button).text == "☆":
			(n as Button).pressed.emit()
			break
	texts = _label_texts(view._game_detail_panel)
	_ok(texts.has(abs2) and texts.has(japan) and not texts.has(abs1),
		"variants/starring a file rewrites the info page under the panel", str(texts))
	_ok(view._rom_variants_panel != null and view._rom_variants_panel.is_inside_tree()
		and view._rom_variants_panel.get_index() > view._game_detail_panel.get_index(),
		"variants/and the variants panel is still open, on top of it")


func _label_texts(root: Node) -> Array:
	var out: Array = []
	for n: Node in root.find_children("*", "Label", true, false):
		out.append((n as Label).text)
	return out


# ── toasts/ — the bar stack's pop-out quad, under a download's updates ────────
#
# The real quad is a Viewport2Din3D, which hangs a headless run, so these count
# instead of drawing: a panel that counts refreshes, a curve that counts builds.

class _CountingToastPanel extends ToastPanel:
	var refreshes := 0

	func refresh() -> void:
		refreshes += 1


## A pickable whose grip the test holds: is_picked_up() is what a hand or desktop
## grab answers, without a grab driver behind it.
class _HeldPickable extends XRToolsPickable:
	var held := false

	func is_picked_up() -> bool:
		return held


## A laser that claims one object. Every lifecycle hook is stubbed — the real
## pickup wants a controller above it.
class _RayStub extends XRToolsFunctionPickup:
	var target: XRToolsPickable = null

	func _ready() -> void:
		pass

	func _enter_tree() -> void:
		pass

	func _process(_delta: float) -> void:
		pass

	func _physics_process(_delta: float) -> void:
		pass

	func is_ray_grabbing_target(t: XRToolsPickable) -> bool:
		return t != null and t == target


func _trash_body(at: Vector3, spawned: bool) -> _HeldPickable:
	var body := _HeldPickable.new()
	body.freeze = true
	body.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	body.collision_layer = 4
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.05, 0.05, 0.05)
	shape.shape = box
	body.add_child(shape)
	if spawned:
		body.add_to_group("spawned")
	add_child(body)
	_spawned.append(body)
	body.global_position = at
	return body


func _trash_settle() -> void:
	for i in 4:
		await get_tree().physics_frame
		await get_tree().process_frame


## The bin at the menu's corner: an object carried into it turns red, one carried
## out again is left alone, and one let go inside it is deleted — whether it came
## in by hand or on the laser. Things not spawned pass through, and a hidden menu
## takes no bin with it.
func _group_trash() -> void:
	var holder := Node3D.new()
	add_child(holder)
	_spawned.append(holder)
	var bin := MenuTrashBin.new()
	holder.add_child(bin)
	holder.global_position = Vector3(0, 50, 0)
	await _trash_settle()
	var at := bin.global_position
	var away := at + Vector3(1, 0, 0)

	_ok(bin.lid_openness() < 0.01, "trash/the lid rests shut")
	var hand := _trash_body(at, true)
	hand.held = true
	await _trash_settle()
	_ok(bin.is_armed(), "trash/a held object over the bin arms it")
	await _wait_until(func() -> bool: return bin.lid_openness() > 0.95, 3.0)
	_ok(bin.lid_openness() > 0.95, "trash/and the lid swings open", str(bin.lid_openness()))
	hand.global_position = away
	await _trash_settle()
	_ok(not bin.is_armed(), "trash/carried out again it disarms")
	await _wait_until(func() -> bool: return bin.lid_openness() < 0.05, 3.0)
	_ok(bin.lid_openness() < 0.05, "trash/and the lid shuts", str(bin.lid_openness()))
	hand.held = false
	await _trash_settle()
	_ok(is_instance_valid(hand) and not Vanish.is_vanishing(hand),
		"trash/and letting go outside deletes nothing")
	hand.held = true
	hand.global_position = at
	await _trash_settle()
	await get_tree().create_timer(0.5).timeout
	hand.held = false
	await _trash_settle()
	_ok(not is_instance_valid(hand) or Vanish.is_vanishing(hand),
		"trash/let go over the bin, it is deleted")
	_ok(bin.lid_openness() > 0.5, "trash/the lid stays open while it shrinks away",
		str(bin.lid_openness()))
	var mouth := bin.get_node("Mouth") as Node3D
	await get_tree().create_timer(0.26).timeout
	_ok(is_instance_valid(hand) and hand.global_position.distance_to(mouth.global_position) < 0.02
			and hand.scale.x < 0.6,
		"trash/it shrinks into the can's mouth rather than falling",
		str(hand.global_position - mouth.global_position) if is_instance_valid(hand) else "freed")
	_eq(Vanish._exit, Vanish.Exit.FALL, "trash/and other deletes fall as before")
	await _wait_until(func() -> bool: return bin.lid_openness() < 0.05, 5.0)
	_ok(bin.lid_openness() < 0.05, "trash/then shuts", str(bin.lid_openness()))

	var laser := _RayStub.new()
	laser.add_to_group(XRToolsFunctionPickup.PICKUP_GROUP)
	add_child(laser)
	_spawned.append(laser)
	var rayed := _trash_body(at, true)
	laser.target = rayed
	await _trash_settle()
	_ok(bin.is_armed(), "trash/a laser-carried object arms it too")
	laser.target = null
	await _trash_settle()
	_ok(not is_instance_valid(rayed) or Vanish.is_vanishing(rayed),
		"trash/and is deleted when the laser lets go")

	var fixture := _trash_body(at, false)
	fixture.held = true
	await _trash_settle()
	_ok(not bin.is_armed(), "trash/an object nobody spawned is not taken")
	fixture.held = false

	bin.visible = false
	await _trash_settle()
	_ok(not bin.get_node("TrashArea").monitoring, "trash/hidden, the bin stops watching")


## An item menu over whatever it belongs to, with the 2D page swapped for a bare
## box: the rows are built into whatever _lock_box hands back, and a real
## Viewport2Din3D hangs headless.
class _ItemPanel extends FloatingObjectPanel3D:
	var subject: Node3D = null
	var box: VBoxContainer = null

	func _target_node() -> Node3D:
		return subject

	func _lock_box() -> BoxContainer:
		return box


func _item_panel(subject: Node3D) -> _ItemPanel:
	var panel := _ItemPanel.new()
	panel.subject = subject
	panel.box = VBoxContainer.new()
	add_child(panel)
	panel.add_child(panel.box)
	_spawned.append(panel)
	panel._ensure_lock_row()
	return panel


func _row_names(box: BoxContainer) -> Array:
	var names: Array = []
	for c in box.get_children():
		names.append(str(c.name))
	return names


## Every item menu whose object a bin could take has Delete, just above Lock in
## place. One press only asks; a second within a few seconds deletes and closes
## the menu.
func _group_item_delete() -> void:
	var thing := _trash_body(Vector3(3, 50, 0), true)
	var panel := _item_panel(thing)
	_eq(_row_names(panel.box), ["DeleteRow", "LockRow"],
		"item_delete/a spawned object's menu has Delete just above the lock")
	panel.visible = true
	var btn: Button = panel._delete_btn
	_ok(btn.text.ends_with("Delete"), "item_delete/the row reads Delete", btn.text)
	btn.pressed.emit()
	_ok(is_instance_valid(thing) and not Vanish.is_vanishing(thing),
		"item_delete/one press deletes nothing")
	_ok(btn.text.ends_with("Tap again to delete"), "item_delete/it asks again", btn.text)
	panel._tick_delete_prompt(DELETE_WAIT)
	_ok(btn.text.ends_with("Delete") and panel._delete_confirm == 0.0,
		"item_delete/left alone, the question lapses", btn.text)
	btn.pressed.emit()
	btn.pressed.emit()
	_ok(not is_instance_valid(thing) or Vanish.is_vanishing(thing),
		"item_delete/two presses delete it")
	_ok(not panel.visible, "item_delete/and close its menu")
	var stood := Vector3(3, 50, 0)
	await get_tree().create_timer(0.26).timeout
	_ok(is_instance_valid(thing) and thing.global_position.distance_to(stood) < 0.001
			and thing.scale.x < 0.6,
		"item_delete/it shrinks where it stands rather than falling",
		str(thing.global_position - stood) if is_instance_valid(thing) else "freed")
	_eq(Vanish._exit, Vanish.Exit.FALL, "item_delete/and other deletes fall as before")

	var fixture := _trash_body(Vector3(4, 50, 0), false)
	var fixed_panel := _item_panel(fixture)
	_eq(_row_names(fixed_panel.box), ["LockRow"],
		"item_delete/the room's own furniture can be locked but not deleted")


const DELETE_WAIT := FloatingObjectPanel3D.DELETE_CONFIRM_SECONDS + 0.1


## The rows of `page` for `picks` only, in row order, as [pick, distance text].
## Other groups leave spawned bodies about, so a case reads only its own.
func _object_rows(page: SceneObjectsPage, picks: Array) -> Array:
	var out := []
	for id: int in page._ids:
		var r: Dictionary = page._rows[id]
		if r["pick"] in picks:
			out.append([r["pick"], (r["dist"] as Label).text])
	return out


func _object_row(page: SceneObjectsPage, pick: Node) -> Dictionary:
	for id: int in page._ids:
		if page._rows[id]["pick"] == pick:
			return page._rows[id]
	return {}


## SCENE > Objects: every deletable spawned object, nearest first, its distance
## to two places, and the item menu's two-tap Delete.
func _group_objects() -> void:
	var eye := Node3D.new()
	add_child(eye)
	_spawned.append(eye)
	eye.global_position = Vector3(20, 50, 0)
	var far := _trash_body(Vector3(22.5, 50, 0), true)
	var near := _trash_body(Vector3(21, 50, 0), true)
	var fixture := _trash_body(Vector3(20.5, 50, 0), false)
	# A lead: the node in "spawned" is not a pickable, the plug under it is.
	var lead := Node3D.new()
	lead.name = "CompositeCable"
	lead.add_to_group("spawned")
	add_child(lead)
	_spawned.append(lead)
	var plug := _HeldPickable.new()
	plug.freeze = true
	lead.add_child(plug)
	plug.global_position = Vector3(23, 50, 0)

	var page := SceneObjectsPage.create()
	page.camera_override = eye
	add_child(page)
	_spawned.append(page)
	page.refresh()
	var rows := _object_rows(page, [near, far, fixture, plug])
	_eq(rows.map(func(r: Array) -> Node: return r[0]), [near, far, plug],
		"objects/spawned objects listed nearest first, the furniture not at all")
	_eq(rows.map(func(r: Array) -> String: return r[1]), ["1.00 m", "2.50 m", "3.00 m"],
		"objects/distance in metres to two places")
	_eq(_object_row(page, plug).get("name", ""), "Composite Cable",
		"objects/a lead is one row, named for the lead and not its plug")
	# A device's captive cable: in "spawned" at the scene root, its end a CablePlug.
	# Deleting that would orphan the device's rope, so it is no row at all.
	var captive_cable := Node3D.new()
	captive_cable.add_to_group("spawned")
	add_child(captive_cable)
	_spawned.append(captive_cable)
	var captive := _StubCablePlug.new()
	captive.freeze = true
	captive_cable.add_child(captive)
	captive.global_position = Vector3(21.5, 50, 0)
	page.refresh()
	_ok(not SceneObjectsPage.collect(get_tree()).has(captive_cable.get_instance_id()),
		"objects/a device's captive cable is not listed")

	var far_row: Control = _object_row(page, far)["row"]
	far.global_position = Vector3(20.2, 50, 0)
	page.refresh()
	rows = _object_rows(page, [near, far, plug])
	_eq(rows.map(func(r: Array) -> Node: return r[0]), [far, near, plug],
		"objects/walking about re-sorts the list")
	_eq(rows[0][1], "0.20 m", "objects/and re-reads the distance")
	_ok(_object_row(page, far)["row"] == far_row,
		"objects/moving only re-orders rows, it does not rebuild them")

	var del: Button = _object_row(page, near)["delete"]
	var bin := String.chr(MenuIcons.DELETE_FOREVER)
	_eq(del.text, bin, "objects/Delete is the games list's bin glyph")
	_eq((del.get_parent().get_node("Locate") as Button).text, String.chr(MenuIcons.LOCATE),
		"objects/Locate is the concierge bell")
	del.pressed.emit()
	_ok(is_instance_valid(near) and not Vanish.is_vanishing(near),
		"objects/one press of Delete deletes nothing")
	_eq(del.text, String.chr(MenuIcons.ERROR), "objects/it asks again with the warning glyph")
	page._process(SceneObjectsPage.DELETE_CONFIRM_SECONDS + 0.1)
	del = _object_row(page, near)["delete"]
	_eq(del.text, bin, "objects/left alone, the question lapses")
	del.pressed.emit()
	del.pressed.emit()
	_ok(not is_instance_valid(near) or Vanish.is_vanishing(near),
		"objects/two presses delete it")
	_ok(_object_row(page, near).is_empty(), "objects/and its row goes")
	_ok(not _object_row(page, far).is_empty(), "objects/and nothing else's")

	_eq(SceneObjectsPage.name_of(_named_node("SuperThing")), "Super Thing",
		"objects/an unnamed kind of object reads as its node name")
	var labelled := _GameLabelled.new()
	labelled.game_label = "Super Mario World"
	_eq(SceneObjectsPage.name_of(labelled), "Super Mario World",
		"objects/a cartridge reads as its game")
	labelled.free()


func _named_node(n: String) -> Node:
	var node := Node.new()
	node.name = n
	add_child(node)
	_spawned.append(node)
	return node


## A CablePlug without its _ready, which wants a host to take a colour from.
class _StubCablePlug extends CablePlug:
	func _ready() -> void:
		pass


class _GameLabelled extends Node:
	var game_label := ""


## Locate's arrow: over the object pointing down while it is in view, at the
## edge pointing the way to turn otherwise, always left or right when it is
## behind, up for the whole timeout, and gone with the object.
func _group_locate() -> void:
	_eq(LocateArrow.place(Vector3(0, 0, -1))["over"], true,
		"locate/straight ahead, the arrow stands over it")
	var near_centre := LocateArrow.place(Vector3(0.3, 0, -1))
	_ok(near_centre["over"] and (near_centre["at"] as Vector3).x > 0.0
			and is_equal_approx((near_centre["at"] as Vector3).z, -LocateArrow.DEPTH),
		"locate/inside the cone, over the object where it crosses the arrow's plane",
		str(near_centre))
	var right := LocateArrow.place(Vector3(1, 0, -0.2))
	_ok(not right["over"] and absf(right["bearing"] - PI / 2.0) < 0.01,
		"locate/to the right, it points right", str(right))
	var up := LocateArrow.place(Vector3(0, 1, -0.3))
	_ok(not up["over"] and absf(up["bearing"]) < 0.01, "locate/above, it points up", str(up))
	var behind_left := LocateArrow.place(Vector3(-0.2, 0.5, 1))
	_ok(not behind_left["over"] and absf(behind_left["bearing"] + PI / 2.0) < 0.01,
		"locate/behind and to the left, it points left -- never up", str(behind_left))
	var behind := LocateArrow.place(Vector3(0, 0, 1))
	_ok(not behind["over"] and absf(absf(behind["bearing"]) - PI / 2.0) < 0.01,
		"locate/dead behind, it still says which way to turn", str(behind))

	var eye := Node3D.new()
	add_child(eye)
	_spawned.append(eye)
	eye.global_position = Vector3(30, 50, 0)
	var thing := _trash_body(Vector3(32, 50, 0), true)
	var arrow := LocateArrow.on(eye)
	_ok(LocateArrow.on(eye) == arrow, "locate/one arrow per camera")
	arrow.locate(thing, "thing")
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(arrow.visible and arrow.position.x > 0.0,
		"locate/the arrow is up, on the side the object is", str(arrow.position))
	thing.global_position = Vector3(30.3, 50, -2)
	await get_tree().process_frame
	_ok(arrow.visible and arrow.is_locating() and absf(arrow.rotation.z - PI) < 0.01
			and arrow.position.y > 0.0 and absf(arrow.position.x - 0.3 * LocateArrow.DEPTH / 2.0) < 0.002,
		"locate/facing it, the arrow stands over it pointing down",
		"%s rot %s" % [arrow.position, arrow.rotation])
	# Well past the old 2 s "found" end: in view, it stays up.
	arrow._process(LocateArrow.GIVE_UP_SECONDS * 0.5)
	_ok(arrow.visible and arrow.is_locating(),
		"locate/in view it stays up until the timeout")
	arrow._process(LocateArrow.GIVE_UP_SECONDS * 0.5 + 0.1)
	_ok(not arrow.is_locating() and not arrow.visible, "locate/and the timeout ends it")

	arrow.locate(thing, "thing")
	await get_tree().process_frame
	thing.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(not arrow.is_locating() and not arrow.visible,
		"locate/a deleted object ends the locate")


class _CountingCurve extends CurvedPanel:
	var builds := 0
	var radius := 1.4

	func set_curved(_on: bool, _animate := true) -> void:
		builds += 1

	func axis_radius() -> float:
		return radius

	func surface_pose(_flat_x: float, _y: float, _out: float) -> Transform3D:
		return Transform3D.IDENTITY


## A core download updates its bar every frame and a firmware fetch two or three
## times in one; each update used to queue a refresh of its own, and each
## refresh rebuilt the quad's arc mesh and collision whether anything moved.
func _group_toasts() -> void:
	var toasts := MenuToasts.create()
	add_child(toasts)
	_spawned.append(toasts)
	var counting := _CountingToastPanel.new()
	toasts._panel = counting
	for i in 5:
		toasts.notify("t:%d" % (i % 2), "", "bar %d" % i, i / 5.0)
	await get_tree().process_frame
	_eq(counting.refreshes, 1, "toasts/five updates in one frame refresh the quad once")
	toasts.notify("t:0", "", "again", 0.9)
	await get_tree().process_frame
	_eq(counting.refreshes, 2, "toasts/and the next frame's update refreshes it again")
	toasts._panel = null
	counting.free()

	var panel := ToastPanel.new()
	var host := XRToolsViewport2DIn3D.new()
	var quad := XRToolsViewport2DIn3D.new()
	var host_curve := _CountingCurve.new()
	var arc := _CountingCurve.new()
	panel._host = host
	panel._viewport = quad
	panel._host_curve = host_curve
	panel._curve = arc
	panel.visible = true
	for i in 5:
		panel._place()
	_eq(arc.builds, 1, "toasts/placing an unchanged quad five times builds its arc once")
	host_curve.radius = 2.0
	panel._place()
	_eq(arc.builds, 2, "toasts/a new host radius builds it again")
	host_curve.radius = 0.0
	panel._place()
	panel._place()
	_eq(arc.builds, 3, "toasts/flattening the host builds it once more")

	# The menu put away, the way the controller puts it away: nothing is
	# measured, and the refresh is owed for when it comes back. The stack has a
	# bar in it, so a refresh that ran would hand it a wrap width.
	var stack := MenuToasts.create()
	add_child(stack)
	stack._add("t", "", "a bar", -1.0)
	panel._stack = stack
	host.visible = false
	panel.refresh()
	_ok(panel._stale and is_zero_approx(stack._wrap_width),
		"toasts/a hidden host's quad is not measured, and a refresh is owed",
		"stale=%s wrap=%s" % [panel._stale, stack._wrap_width])
	host.visible = true
	panel._on_host_visibility_changed()
	_ok(not panel._stale and stack._wrap_width > 0.0,
		"toasts/and it is paid when the host is shown again",
		"stale=%s wrap=%s" % [panel._stale, stack._wrap_width])
	stack._panel = null
	for n: Node in [panel, host, quad, host_curve, arc, stack]:
		n.free()


# ── owed/ — rebuilds the spawn tab owes, and when it pays them ────────────────

class _CountingSpawnView extends SpawnMenuSpawnView:
	var systems := 0
	var cartridges := 0
	var detail_reruns := 0
	var rows := 0

	func _populate_systems_tab() -> void:
		systems += 1

	func _populate_cartridges_tab(rerun_detail: bool = true) -> void:
		cartridges += 1
		if rerun_detail:
			detail_reruns += 1

	func _rebuild_romm_rows(_now := false) -> void:
		rows += 1


## A core serving six systems reported each in one frame, and every report
## rebuilt both grids; a finished download rebuilt its list twice; and all of it
## ran with the menu put away, because the list's systemid outlives its page.
func _group_owed() -> void:
	var view := _CountingSpawnView.new()
	add_child(view)
	_spawned.append(view)
	var browser := SystemGridBrowser.new()
	view._cartridges_browser = browser
	view._menu_shown = true

	for i in 6:
		view.refresh_after_core_change()
	await get_tree().process_frame
	_eq([view.systems, view.cartridges], [1, 1],
		"owed/a core serving six systems rebuilds each grid once")

	view.on_menu_hidden()
	view.refresh_after_core_change()
	view.refresh_after_core_change()
	await get_tree().process_frame
	_eq([view.systems, view.cartridges], [1, 1],
		"owed/nothing is rebuilt while the menu is put away")
	view.on_menu_shown()
	_eq([view.systems, view.cartridges], [2, 2],
		"owed/and it is rebuilt once, as the menu comes back, not a frame later")

	view._romm_detail_systemid = "gba"
	browser._current_systemid = "gba"
	view._romm_sync._on_romm_cache_changed()
	view._romm_sync._on_romm_dl_finished(1, false, "", "probe")
	await get_tree().process_frame
	_eq(view.rows, 1, "owed/a finished download rebuilds the open list once, not twice")

	browser._current_systemid = ""
	view._romm_sync._on_romm_cache_changed()
	await get_tree().process_frame
	_eq(view.rows, 1, "owed/a list whose page has been closed is not rebuilt")

	# Another tab on screen: the CORES tab a core was just installed from.
	view.visible = false
	view.refresh_after_core_change()
	await get_tree().process_frame
	_eq([view.systems, view.cartridges], [2, 2],
		"owed/nothing is rebuilt while another tab is on screen")
	view.visibility_changed.connect(view._on_visibility_changed)
	view.visible = true
	_eq([view.systems, view.cartridges], [3, 3],
		"owed/and it is rebuilt once as its own tab comes back")

	# The open page is gba. A core for other systems redraws the tiles and leaves
	# the page; one for gba, or a scrape, re-runs it.
	browser._current_systemid = "gba"
	var reruns := view.detail_reruns
	view.refresh_after_core_change("genesis")
	view.refresh_after_core_change("segacd")
	await get_tree().process_frame
	_eq([view.cartridges, view.detail_reruns - reruns], [4, 0],
		"owed/a core for another system redraws the tiles, not the open page")
	view.refresh_after_core_change("genesis")
	view.refresh_after_core_change("gba")
	await get_tree().process_frame
	_eq(view.detail_reruns - reruns, 1, "owed/a core for the open system re-runs its page")
	view._owe_detail = true
	view._owe(false, true, false)
	await get_tree().process_frame
	_eq(view.detail_reruns - reruns, 2, "owed/and so does a scrape's refresh")
	browser.free()


# ── rows/ — the games page's list, made on a worker ──────────────────────────

class _IndexCatalog extends RommCatalog:
	## No file behind it: the index is what the test puts in.
	func load_index(systemid: String) -> bool:
		return _loaded_systemid == systemid

	func put(systemid: String, names: Array, regions: Array) -> void:
		_loaded_systemid = systemid
		_names = PackedStringArray(names)
		_fs_names = PackedStringArray()
		_exts = PackedStringArray()
		_ids = PackedInt32Array()
		_offsets = PackedInt64Array()
		for i in names.size():
			_fs_names.append(str(names[i]).to_lower())
			_exts.append("nes")
			_ids.append(100 + i)
			_offsets.append(i * 10 + str(names[i]).length())
		_regions = PackedStringArray(regions)
		_hidden_flags = PackedByteArray()
		_search_names = PackedStringArray()


func _labels(rows: Array) -> Array:
	return rows.map(func(r: Dictionary) -> String: return "%s:%s" % [r["source"], r["label"]])


## Opening a games page walked its whole library in the click: 60 ms for 2,740 games, 260 for 6,800.
## The walk is a worker's now, and a page opened before shows the rows it had while it runs.
func _group_rows() -> void:
	var sep := RommCatalog.REGION_SEP
	# The walk itself, on plain data.
	var catalog := _IndexCatalog.new()
	catalog.put("nes", ["Alpha", "Bravo", "Pokémon", "Delta"], ["USA", "Japan" + sep + "Europe", "Japan", ""])
	var make := func(filter: String, source: String, region: String) -> GameRowModel:
		var m := GameRowModel.new()
		m.systemid = "nes"
		m.filter = filter
		m.source_filter = source
		m.region_filter = region
		m.exts = ["nes"] as Array[String]
		m.index = catalog.columns()
		m.rom_root = "C:/roms/nes"
		m.cached_by_rom = {103: "C:/roms/nes/Delta.nes"}
		m.owned = {"Orphan.nes": true}
		m.local_by_name = {
			"bravo": {"path": "C:/roms/nes/Bravo.nes", "label": "Bravo"},
			"delta": {"path": "C:/roms/nes/Delta.nes", "label": "Delta"},
			"mine": {"path": "C:/roms/nes/Mine.nes", "label": "Mine"},
			"orphan": {"path": "C:/roms/nes/Orphan.nes", "label": "Orphan"},
			"gamelist": {"path": "C:/roms/nes/gamelist.json", "label": "gamelist"},
		}
		m.build()
		return m
	var all: GameRowModel = make.call("", "all", "")
	_eq(_labels(all.rows), ["server:Alpha", "both:Bravo", "server:Pokémon", "both:Delta", "local:Mine"],
		"rows/server and local are merged, a cache-owned file and a sidecar left out")
	_eq(all.regions, ["Europe", "Japan", "USA"], "rows/the regions are parted at their separator")
	_eq(_labels(make.call("", "all", "Europe").rows), ["both:Bravo", "local:Mine"],
		"rows/a region keeps its own server games and every local file")
	_eq(_labels(make.call("", "downloaded", "").rows), ["both:Bravo", "both:Delta"], "rows/downloaded only")
	_eq(_labels(make.call("", "server", "").rows), ["server:Alpha", "server:Pokémon"], "rows/not downloaded only")
	_eq(_labels(make.call("pokemon", "all", "").rows), ["server:Pokémon"], "rows/a search folds accents")
	var again := GameRowModel.new()
	again.index = catalog.columns()
	again.systemid = "nes"
	again.shown = [{"source": "server"}] as Array[Dictionary]
	again.build()
	_ok(not again.same, "rows/another list is not called the same")

	# A folder listed by the walk itself gives what the main thread's scan gives.
	var folder := GameRowModel.new()
	folder.systemid = "nes"
	folder.exts = ["nes"] as Array[String]
	folder.scan = true
	folder.core_exts = ["nes"] as Array[String]
	folder.dirs = PackedStringArray([ProjectSettings.globalize_path("res://DevTools/fixtures/roms")])
	folder.rom_root = folder.dirs[0]
	folder.build()
	_ok(folder.rows.size() > 0 and folder.rows.all(func(r: Dictionary) -> bool:
		return r["source"] == "local" and FileAccess.file_exists(r["path"])),
		"rows/the walk lists the folders itself", str(folder.rows))

	# The page around it.
	var scroll := ScrollContainer.new()
	scroll.size = Vector2(400, 300)
	add_child(scroll)
	_spawned.append(scroll)
	var list := VirtualRowList.new()
	list.row_height = 100
	list.set_row_builder(func() -> Control: return Control.new())
	list.set_row_binder(func(_row: Control, _i: int) -> void: pass)
	scroll.add_child(list)
	var view := SpawnMenuSpawnView.new()
	add_child(view)
	_spawned.append(view)
	var empty := Label.new()
	view.add_child(empty)
	var config := RommConfig.new()
	config.enabled = true
	config.base_url = "http://127.0.0.1:9"
	view.romm_config = config
	view.romm_catalog = catalog
	view._romm_list = list
	view._romm_empty_label = empty
	view._romm_detail_systemid = "nes"
	view._romm_detail_exts = ["nes"] as Array[String]
	view._local_scan_cache["nes"] = {}
	list.set_row_count(7)
	view._rebuild_romm_rows()
	_eq([view._romm_rows.size(), list.get_row_count(), empty.visible], [0, 0, false],
		"rows/a page never opened waits for the worker, without another system's tiles or 'no games'")
	await _until(func() -> bool: return view._rows_job == null)
	_eq([view._romm_rows.size(), list.get_row_count()], [4, 4], "rows/and has its rows when the walk lands")
	_eq(view._romm_region_options, ["Europe", "Japan", "USA"], "rows/and its regions")

	view._romm_rows = [] as Array[Dictionary]
	view._romm_region_options = [] as Array[String]
	view._rebuild_romm_rows()
	_eq([view._romm_rows.size(), list.get_row_count(), view._romm_region_options.size()], [4, 4, 3],
		"rows/a page opened before has its rows and regions at once")
	catalog.put("nes", ["Alpha"], [""])
	view._rebuild_romm_rows()
	_eq([view._romm_rows.size(), list.get_row_count()], [1, 1],
		"rows/rows of a replaced index do not stand while the walk runs")
	_eq(view._rows_job, null, "rows/nor does the walk they were waiting for land on them")
	await get_tree().process_frame
	await get_tree().process_frame

	view._romm_rows = [] as Array[Dictionary]
	view._rows_kept.clear()
	view._rebuild_romm_rows()
	view._drop_rows_job()
	await _until(func() -> bool: return view._rows_tasks.is_empty())
	_eq(view._romm_rows.size(), 0, "rows/a walk for a page that was left is dropped")

	view._rebuild_romm_rows()
	view.settle_rows()
	_eq(view._romm_rows.size(), 1, "rows/settle_rows waits for them")
	await get_tree().process_frame
	view._rows_kept.clear()
	view._romm_rows = [] as Array[Dictionary]
	view._rebuild_romm_rows()
	catalog.put("nes", ["Alpha", "Bravo"], ["", ""])
	await _until(func() -> bool: return view._rows_job == null)
	_eq(view._romm_rows.size(), 2, "rows/an index replaced under the walk is walked again")

	# The files: listed by the walk, kept, and not kept when something wrote there meanwhile.
	view._local_scan_cache.clear()
	view._rebuild_romm_rows()
	view.settle_rows()
	_ok(view._local_scan_cache.has("nes"), "rows/a listing is kept for the next filter change")
	view._invalidate_local_scan("nes")
	view._rebuild_romm_rows()
	view._invalidate_local_scan("nes")
	view.settle_rows()
	_ok(not view._local_scan_cache.has("nes"), "rows/one begun before a write is not")

	var many: Array[Dictionary] = []
	many.resize(SpawnMenuSpawnView.ROWS_KEPT)
	view._keep_rows("big", 1, many, [] as Array[String])
	_eq(view._rows_kept.size(), 1, "rows/kept rows are bounded")
	view.romm_catalog = null
	catalog.free()


func _until(done: Callable) -> void:
	var by := Time.get_ticks_msec() + 5000
	while not done.call() and Time.get_ticks_msec() < by:
		await get_tree().process_frame


# ── art/ — which rows a landed cover or scraped image re-binds ────────────────

class _StubCatalog extends RommCatalog:
	func rom_id_at(i: int) -> int:
		return 100 + i


## Up to six textures land in a frame, and each used to re-bind every row on
## screen. Now only the rows they belong to are, once each, at the frame's end.
func _group_art() -> void:
	var scroll := ScrollContainer.new()
	scroll.size = Vector2(400, 300)
	add_child(scroll)
	_spawned.append(scroll)
	var list := VirtualRowList.new()
	list.row_height = 100
	var bound: Array = []
	list.set_row_builder(func() -> Control: return Control.new())
	list.set_row_binder(func(_row: Control, i: int) -> void: bound.append(i))
	scroll.add_child(list)
	list.set_row_count(5)
	await get_tree().process_frame

	var view := SpawnMenuSpawnView.new()
	add_child(view)
	_spawned.append(view)
	var catalog := _StubCatalog.new()
	view.romm_catalog = catalog
	view._romm_list = list
	view._romm_rows = [
		{"path": "C:/roms/gba/Alpha (USA).gba", "index": -1},
		{"path": "", "index": 1},
		{"path": "", "index": 2},
		{"path": "C:/roms/gba/Beta (Europe).gba", "index": 3},
		{"path": "", "index": 4},
	]
	_eq(list.visible_indices().size(), 5, "art/all five rows are on screen")

	bound.clear()
	var tex := ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
	view._on_romm_art_ready(102, tex)
	view._on_scraped_art_ready("C:/roms/gba/media/wheel/Beta (Europe).png", tex)
	view._on_romm_art_ready(102, tex)
	_eq(bound, [], "art/nothing is re-bound until the frame ends")
	await get_tree().process_frame
	bound.sort()
	_eq(bound, [2, 3], "art/only the rows whose art landed are re-bound, once each")

	bound.clear()
	view._on_scrape_row_changed("C:/roms/gba/Alpha (USA).gba", "gba")
	await get_tree().process_frame
	_eq(bound, [0], "art/a scrape changing one ROM re-binds that ROM's row")

	bound.clear()
	view._on_romm_art_ready(999, tex)
	await get_tree().process_frame
	_eq(bound, [], "art/art for a row that is not on screen re-binds nothing")
	catalog.free()


# ── scroll/ — what one step of the ROM list costs ─────────────────────────────

## Every pooled row was re-bound whenever the first row on screen changed, so a
## one-row scroll bound fourteen rows on a headset, each parsing its JSON and
## asking the art caches. A row keeps its slot now, and only the rows that come
## into view are bound.
func _group_scroll() -> void:
	var scroll := ScrollContainer.new()
	scroll.size = Vector2(400, 300)
	add_child(scroll)
	_spawned.append(scroll)
	var list := VirtualRowList.new()
	list.row_height = 100
	var bound: Array = []
	list.set_row_builder(func() -> Control: return Control.new())
	list.set_row_binder(func(_row: Control, i: int) -> void: bound.append(i))
	scroll.add_child(list)
	list.set_row_count(50)
	await get_tree().process_frame
	await get_tree().process_frame
	_eq(list.visible_indices(), PackedInt32Array(range(0, 9)), "scroll/the window starts at row 0")

	# Three rows of overscan: the window starts moving at row 4.
	bound.clear()
	scroll.scroll_vertical = 400
	await get_tree().process_frame
	_eq(bound, [9], "scroll/a one-row step binds only the row that came into view")
	_eq(list.visible_indices(), PackedInt32Array(range(1, 10)), "scroll/and the window is rows 1 to 9")

	bound.clear()
	scroll.scroll_vertical = 1000
	await get_tree().process_frame
	bound.sort()
	_eq(bound, [10, 11, 12, 13, 14, 15], "scroll/a six-row jump binds six")

	bound.clear()
	list.rebind_visible()
	_eq(bound.size(), 9, "scroll/a re-bind still binds every row")
	bound.clear()
	list.rebind_index(12)
	list.rebind_index(40)
	_eq(bound, [12], "scroll/one row re-binds on its own, and one off screen not at all")


# ── keep/ — a refresh of the open page keeps its place on EVERY frame ─────────

## A scrape that lands re-runs the open page through refresh_detail(). It used to
## zero the scroll and put it back two frames later, so the list was drawn at row
## one for those frames: the jump a player saw whenever a game's art arrived.
func _group_keep() -> void:
	var browser := SystemGridBrowser.new()
	browser.size = Vector2(600, 400)
	add_child(browser)
	_spawned.append(browser)
	await get_tree().process_frame
	browser.set_systems([{"systemid": "nes", "name": "Nintendo (NES)"}])
	browser.set_detail_populator(func(_sid: String, vbox: VBoxContainer) -> void:
		var tall := Control.new()
		tall.custom_minimum_size = Vector2(10, 5000)
		vbox.add_child(tall))
	browser.open_system("nes")
	await get_tree().process_frame
	await get_tree().process_frame
	var scroll := browser._detail_scroll
	scroll.scroll_vertical = 1200
	await get_tree().process_frame
	_eq(scroll.scroll_vertical, 1200, "keep/the page scrolls (else the rest proves nothing)")

	browser.refresh_detail()
	var seen: Array = [scroll.scroll_vertical]
	for i in 3:
		await get_tree().process_frame
		seen.append(scroll.scroll_vertical)
	_eq(seen, [1200, 1200, 1200, 1200],
		"keep/a refresh never shows the page at the top, not even for a frame")

	# Opening a system is navigation, and that still starts at the top.
	browser.open_system("nes")
	_eq(scroll.scroll_vertical, 0, "keep/opening a system starts at the top")


# ── art lookup/ — scraped art is not looked for on disk at every bind ─────────

const ART_SYSTEM := "__art_selftest"

## resolve() is up to four file_exists calls a kind and a row asks for two, on
## every bind. Where the art is -- or that there is none -- is kept a while, and
## forget(), which a scrape calls when it writes, drops it at once.
func _group_art_lookup() -> void:
	var root := RomLibrary.rom_dir_for_system(ART_SYSTEM)
	RomLibrary._remove_tree(root)
	var wheel_dir := root.path_join("media").path_join("wheel")
	DirAccess.make_dir_recursive_absolute(wheel_dir)
	var rom := root.path_join("Probe (USA).gba")
	var cache := ScrapedArtCache.new()
	add_child(cache)

	_eq(cache.get_or_request(ART_SYSTEM, rom, "wheel"), null, "art lookup/no art, no texture")
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.save_png(wheel_dir.path_join("Probe (USA).png"))
	cache.get_or_request(ART_SYSTEM, rom, "wheel")
	_ok(cache._decoding.is_empty(), "art lookup/a miss is remembered, not looked for again at once")
	cache.forget(ART_SYSTEM, rom)
	cache.get_or_request(ART_SYSTEM, rom, "wheel")
	_eq(cache._decoding.size(), 1, "art lookup/forget() -- what a scrape calls -- finds it")

	for task: int in cache._decoding.values():
		WorkerThreadPool.wait_for_task_completion(task)
	cache._decoding.clear()
	cache.free()
	RomLibrary._remove_tree(root)


# ── idle/ — menu widgets that cost frames while nobody uses them ──────────────

## Three things that kept working after they stopped being seen: a dropdown's
## list outliving the dropdown, a panel's lock button rewritten every frame,
## and PS2 save icons rendering inside a panel that had been put away.
func _group_idle() -> void:
	var dd := VRDropdown.create("Probe", [["One", 1], ["Two", 2]], 1)
	add_child(dd)
	var popout := DropdownPanel.new()
	add_child(popout)
	dd._popout = popout
	popout.take(dd, func(_id: Variant) -> void: pass)
	popout.visible = true
	remove_child(dd)
	_ok(not popout.visible, "idle/a dropdown's list goes when the dropdown does")
	dd.free()
	popout.free()

	var panel := FloatingObjectPanel3D.new()
	panel._lock_btn = Button.new()
	panel._refresh_lock_row()
	panel._lock_btn.text = "left alone"
	panel._refresh_lock_row()
	_eq(panel._lock_btn.text, "left alone", "idle/an unchanged lock is not written to the button again")
	panel._lock_btn.free()
	panel.free()

	var host := Node3D.new()
	var vp := SubViewport.new()
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	host.add_child(vp)
	add_child(host)
	var icon := PS2IconView.new()
	vp.add_child(icon)
	icon.show_model({"shapes": [PackedVector3Array([Vector3.ZERO, Vector3.ONE, Vector3.UP])],
		"frames": []})
	host.visible = false
	icon._process(0.5)
	_eq(icon._time, 0.0, "idle/a PS2 icon in a panel that is put away does not move")
	_eq(icon._viewport.render_target_update_mode, SubViewport.UPDATE_DISABLED,
		"idle/nor render")
	host.visible = true
	icon._process(0.5)
	_eq(icon._time, 0.5, "idle/and turns again when the panel is back")
	host.free()


# ── tiles/ — a grid handed the same systems keeps the tiles that did not change ─

## A core finishing an install sends every grid in the menu through set_systems,
## and it rebuilt every tile of each: 126 ms for the CORES tab's Download grid
## and 75 ms for its Manager grid on a Quest 3, for one core. Unchanged tiles stay.
func _group_tiles() -> void:
	var browser := SystemGridBrowser.new()
	add_child(browser)
	_spawned.append(browser)
	await get_tree().process_frame
	var three := [
		{"systemid": "nes", "name": "NES", "badge": "2 cores"},
		{"systemid": "snes", "name": "SNES", "badge": "3 cores", "alt_tile": true},
		{"systemid": "gba", "name": "Game Boy Advance", "badge": "1 core"},
	]
	browser.set_systems(three)
	var before := browser._tile_nodes.duplicate()
	var changed := three.duplicate(true)
	(changed[2] as Dictionary)["alt_tile"] = false
	browser.set_systems(changed)
	var after := browser._tile_nodes.duplicate()
	# Sorted by name: Game Boy Advance, NES, SNES -- the changed one is first.
	_eq([after[0] == before[0], after[1] == before[1], after[2] == before[2]], [false, true, true],
		"tiles/one system changed: only its tile is rebuilt")
	_eq(browser._tiles_grid.get_children().size(), 3, "tiles/and the grid still holds three")
	_eq(_visible_names(browser), ["game boy advance", "nes", "snes"],
		"tiles/in the same order")
	# A tile still queued for deletion is a child until the frame ends, so the
	# grid has to be looked at a frame later: kept tiles must still be there.
	await get_tree().process_frame
	var alive := 0
	for n: Variant in browser._tile_nodes:
		if is_instance_valid(n) and (n as Node).get_parent() == browser._tiles_grid:
			alive += 1
	_eq([alive, browser._tiles_grid.get_children().size()], [3, 3],
		"tiles/and a frame later all three are alive and on the grid")

	var four := changed.duplicate(true)
	four.append({"systemid": "n64", "name": "Nintendo 64"})
	browser.set_systems(four)
	_ok(not browser._tile_nodes.has(after[0]), "tiles/a system added rebuilds the grid")

	var kept := browser._tile_nodes.duplicate()
	browser.allow_compact = true
	var was := AppPrefs.compact_tiles
	AppPrefs.compact_tiles = not was
	browser._rebuild_tiles()
	AppPrefs.compact_tiles = was
	_ok(not browser._tile_nodes.has(kept[0]), "tiles/and so does switching to compact")


# ── case_rows/ — OPTIONS > General puts every case on SPAWN > Objects ─────────

## Off by default: the Objects list is its own rows. On, it gains a row for every case there is a model of, each
## spawning that case empty; the list follows the switch at once.
func _group_case_rows() -> void:
	if not _wanted("case_rows/"):
		return
	var was := AppPrefs.cases_in_objects
	AppPrefs.cases_in_objects = false
	var rows := SpawnCatalog.case_rows()
	var want := GameCaseModel.variants_of("jewel").size() + GameCaseModel.variants_of("keep").size()
	_ok(want >= 29 and rows.size() == want, "case_rows/a row for every case there is a model of", "%d rows, %d cases" % [rows.size(), want])
	var labels := {}
	var all_parse := true
	for row: Array in rows:
		labels[str(row[0])] = true
		var parsed := SpawnCatalog.parse_token(str(row[1]))
		all_parse = all_parse and parsed["kind"] == SpawnCatalog.TokenKind.CASE \
			and not GameCaseModel.variant_contract(str(parsed["family"]), str(parsed["case_variant"])).is_empty()
	_ok(all_parse, "case_rows/each row's token names a case that exists")
	_eq(labels.size(), rows.size(), "case_rows/no two rows are called the same")
	_ok(labels.has("Jewel Case: Standard") and labels.has("Poly Case: Standard (DVD)") and labels.has("Poly Case: Xbox 360"),
		"case_rows/a row says which case it is", str(labels.keys().slice(0, 4)))
	var parsed_one := SpawnCatalog.parse_token("game_case:keep:multi5")
	_ok(parsed_one["kind"] == SpawnCatalog.TokenKind.CASE and parsed_one["family"] == "keep" and parsed_one["case_variant"] == "multi5",
		"case_rows/a case's token reads back as its family and variant")
	# The Objects list: its own rows with the option off, the cases after them with it on.
	var view := SpawnMenuSpawnView.new()
	_spawned.append(view)
	var plain := view._object_items()
	_ok(not AppPrefs.cases_in_objects and plain.size() == SpawnCatalog.tab_rows("objects").size(),
		"case_rows/off (the default): the Objects list has no cases")
	var vbox := VBoxContainer.new()
	add_child(vbox)
	_spawned.append(vbox)
	view._objects_vbox = vbox
	view.refresh_objects_tab()
	await get_tree().process_frame
	var before := vbox.get_child_count()
	if not AppPrefs.cases_in_objects_changed.is_connected(view._on_cases_in_objects_changed):
		AppPrefs.cases_in_objects_changed.connect(view._on_cases_in_objects_changed)
	var heard: Array = []
	var ear := func(on: bool) -> void: heard.append(on)
	AppPrefs.cases_in_objects_changed.connect(ear)
	AppPrefs.set_cases_in_objects(true)
	await get_tree().process_frame
	_eq(heard, [true], "case_rows/switching it on says so")
	_eq(view._object_items().size(), plain.size() + want, "case_rows/on: every case is listed after the list's own rows")
	_eq(vbox.get_child_count(), before + want, "case_rows/and the list on screen gains them at once")
	var asked: Array = []
	view.spawn_requested.connect(func(token: String) -> void: asked.append(token))
	var last := vbox.get_child(vbox.get_child_count() - 1) as Button
	_ok(last != null and last.text.contains("Poly Case"), "case_rows/a case's row is a button named for it", last.text if last != null else "none")
	if last != null:
		last.pressed.emit()
	_ok(asked.size() == 1 and str(asked[0]).begins_with(SpawnCatalog.CASE_TOKEN), "case_rows/pressed, it asks for that case", str(asked))
	AppPrefs.set_cases_in_objects(false)
	await get_tree().process_frame
	_eq(vbox.get_child_count(), before, "case_rows/switched off, they are gone again")
	AppPrefs.cases_in_objects_changed.disconnect(ear)
	AppPrefs.cases_in_objects_changed.disconnect(view._on_cases_in_objects_changed)
	AppPrefs.set_cases_in_objects(was)


# ── form/ — a tile shows what the press on it makes ───────────────────────────

## The press and the tile's picture each decided what a game spawns as, and
## parted: a CHD was a disc to the press and a board to the picture, and a tile
## showed a case by whether the game had case art while the press gave one by
## the games toolbar's button. SpawnForm is the one rule both ask.
func _group_spawn_form() -> void:
	if not _wanted("form/"):
		return
	_eq([SpawnForm.is_disc("psx", "/roms/psx/Game.chd"), SpawnForm.is_disc("snes", "/roms/snes/Game.sfc"),
		SpawnForm.is_disc("arcade", "/roms/arcade/kinst/kinst.chd"), SpawnForm.is_disc("arcade", "/roms/arcade/kinst.zip")],
		[true, false, true, false],
		"form/a disc system's game and an arcade game's CHD are discs; a cartridge and a board are not")
	_eq([SpawnForm.is_arcade_disc("arcade", "/roms/arcade/kinst/kinst.chd"), SpawnForm.is_arcade_disc("psx", "/roms/psx/Game.chd")],
		[true, false], "form/and only the arcade's CHD is an ARCADE disc, the kind with no cartridge body")
	# A game's medium by its file (MediaForm), for a system whose games came on
	# several: the C64's. Every other system keeps its one medium.
	var c64_kinds := {}
	for ext: String in ["crt", "tap", "t64", "d64", "d71", "d80", "d81", "d82", "g64", "g41", "x64",
			"nib", "nbz", "prg", "p00", "zip", "TAP"]:
		c64_kinds[ext] = MediaForm.kind_for("c64", "/roms/c64/Game." + ext)
	_eq(c64_kinds, {"crt": "cart", "tap": "tape", "t64": "tape", "d64": "floppy525", "d71": "floppy525",
			"d80": "floppy525", "d81": "floppy", "d82": "floppy525", "g64": "floppy525", "g41": "floppy525",
			"x64": "floppy525", "nib": "floppy525", "nbz": "floppy525", "prg": "floppy525", "p00": "floppy525",
			"zip": "floppy525", "TAP": "tape"},
		"form/a C64 game is the medium its file is; anything else a 5.25 in disk")
	# The raw cartridge dumps a RomM C64 library carries (VICE's .bin, No-Intro's
	# address-named images) are cartridges, not disks.
	var raw := {}
	for ext: String in ["bin", "20", "40", "60", "70", "80", "a0", "b0", "A0"]:
		raw[ext] = MediaForm.kind_for("c64", "/roms/c64/Alien Blitz (Japan, USA)." + ext)
	_eq(raw, {"bin": "cart", "20": "cart", "40": "cart", "60": "cart", "70": "cart", "80": "cart",
			"a0": "cart", "b0": "cart", "A0": "cart"},
		"form/a C64 raw cartridge dump (.bin, .a0, .60 ...) is a cartridge")
	_eq([MediaForm.kind_for("snes", "/roms/snes/Game.tap"), MediaForm.kind_for("psx", "/roms/psx/Game.crt"),
			MediaForm.kind_for("amiga", "/roms/amiga/Game.d64"), MediaForm.kind_for("atarist", "/roms/atarist/Game.tap")],
		["cart", "disc", "floppy", "floppy"], "form/other systems keep their one medium whatever the file")
	_eq([MediaForm.kind_for("vic20", "/roms/vic20/Gorf (USA).a0"), MediaForm.kind_for("vic20", "/roms/vic20/Game.crt"),
			MediaForm.kind_for("vic20", "/roms/vic20/Game.tap"), MediaForm.kind_for("vic20", "/roms/vic20/Game.d64"),
			MediaForm.kind_for("vic20", "/roms/vic20/Game.prg")],
		["cart", "cart", "tape", "floppy525", "floppy525"],
		"form/the VIC-20 reads its files as the 64 does: cartridge dumps, tapes, 1541 disks")
	_eq([SpawnForm.is_disc("c64", "/roms/c64/Game.d64"), SpawnForm.is_disc("c64", "/roms/c64/Game.tap")],
		[false, false], "form/no C64 piece is a disc")
	var m3u_dir := OS.get_user_data_dir().path_join("spawn_form_m3u")
	DirAccess.make_dir_recursive_absolute(m3u_dir)
	var m3u := m3u_dir.path_join("Game.m3u")
	var f := FileAccess.open(m3u, FileAccess.WRITE)
	f.store_string("# side list
Game (Side A).tap
Game (Side B).tap
")
	f.close()
	_eq(MediaForm.kind_for("c64", m3u), "tape", "form/a playlist is its first entry's medium")
	var was := AppPrefs.tile_spawns_disc
	AppPrefs.tile_spawns_disc = false
	_eq([SpawnForm.case_first(true), SpawnForm.case_first(false)], [true, false],
		"form/by default a game with a case is given, and shown, in it; one with none is not")
	AppPrefs.tile_spawns_disc = true
	_eq(SpawnForm.case_first(true), false, "form/with discs chosen its tile is the disc")
	AppPrefs.tile_spawns_disc = was
	# A headset builds nothing in front of the player, unless the player asked
	# for tiles to be built as they come on screen.
	var rules_was := MenuThumbBaker.curtain_only
	var now_was := AppPrefs.tiles_build_now
	MenuThumbBaker.curtain_only = 1
	AppPrefs.tiles_build_now = false
	var held_back := MenuThumbBaker.headset_rules()
	AppPrefs.tiles_build_now = true
	_eq([held_back, MenuThumbBaker.headset_rules()], [true, false],
		"form/a headset puts builds off to a loading screen, and builds them right away where the player asked")
	# And then nothing is kept to build behind a loading screen: the list is
	# cleared, in memory and on disk, and prebuild has nothing to hold one for.
	var list_baker := MenuThumbBaker.new()
	add_child(list_baker)
	var wanted_file := ProjectSettings.globalize_path(MenuThumbBaker.WANTED_FILE)
	var wanted_kept := FileAccess.get_file_as_bytes(wanted_file) if FileAccess.file_exists(wanted_file) else PackedByteArray()
	var had_file := FileAccess.file_exists(wanted_file)
	DirAccess.make_dir_recursive_absolute(wanted_file.get_base_dir())
	var wf := FileAccess.open(wanted_file, FileAccess.WRITE)
	wf.store_string(JSON.stringify({"k": {"key": "k", "rom_path": "token:tv", "token": "tv", "systemid": "", "label": "", "as_case": false}}))
	wf.close()
	list_baker._read_wanted()
	var prebuilt: int = await list_baker.prebuild()
	_eq([list_baker._wanted.size(), FileAccess.file_exists(wanted_file), prebuilt], [0, false, 0],
		"form/with tiles built right away the list kept for a loading screen is cleared and nothing is prebuilt")
	if had_file:
		var back := FileAccess.open(wanted_file, FileAccess.WRITE)
		back.store_buffer(wanted_kept)
		back.close()
	list_baker.free()
	# How many 3D copies are kept is the player's (OPTIONS > Storage), in bounds.
	var kept_was := AppPrefs.tile_copies_kept
	AppPrefs.tile_copies_kept = 400
	var asked_400 := MenuThumbBaker.twins_most()
	AppPrefs.tile_copies_kept = 3
	var asked_3 := MenuThumbBaker.twins_most()
	AppPrefs.tile_copies_kept = kept_was
	_eq([asked_400, asked_3, AppPrefs.TILE_COPIES_DEFAULT], [400, AppPrefs.TILE_COPIES_LEAST, 1500],
		"form/the copies kept are as many as the player says, never fewer than a page needs")
	_eq(SpawnMenuGraphicsView.saved_line({"copies": {"count": 3, "bytes": 2048}, "pictures": {"count": 10, "bytes": 1048576}}),
		"Saved on this device: 3 3D tiles (2 KB) and 10 2D pictures (1 MB).",
		"form/Graphics says how much the tiles have saved, 3D and 2D")
	AppPrefs.tiles_build_now = now_was
	MenuThumbBaker.curtain_only = rules_was
	# The tile and the picture ask that rule and nothing of their own: whether
	# the case has ART was the tile's private second opinion.
	var tiles := FileAccess.get_file_as_string("res://Scripts/UI/spawn_menu/views/spawn_game_tiles.gd")
	var baker := FileAccess.get_file_as_string("res://Scripts/UI/spawn_menu/menu_thumb_baker.gd")
	var ctl := FileAccess.get_file_as_string("res://Scripts/UI/spawn_menu/spawn_menu_controller.gd")
	_ok(tiles.count("SpawnForm.case_first(") == 3 and not tiles.contains("_has_case_art"),
		"form/a tile's picture, its standing thing and its press all ask SpawnForm, and art is not asked",
		"%d uses" % tiles.count("SpawnForm.case_first("))
	_ok(baker.contains("SpawnForm.is_disc(systemid, rom_path)") and ctl.contains("SpawnForm.is_disc(systemid, rom_path)"),
		"form/the picture and the press ask the same disc rule")


# ── books_sides/ — the Books tab's two sides: the folder, and Kavita ──────────

## With Kavita set up the Books tab has a row of two chips under the media's
## own, and each side has the page to itself. Kavita was under every book of
## the folder, a long scroll away.
func _group_books_sides() -> void:
	if not _wanted("books_sides/"):
		return
	var config_path := KavitaConfig.config_path()
	var saved: Variant = _snapshot_file(config_path)
	# A real komga_config.json must not change what the chips are.
	var komga_path := KomgaConfig.config_path()
	var komga_saved: Variant = _snapshot_file(komga_path)
	KomgaConfig.new().save_config()
	var was := AppPrefs.books_source
	AppPrefs.books_source = AppPrefs.BOOKS_LOCAL
	var scroll := ScrollContainer.new()
	scroll.size = Vector2(800, 900)
	add_child(scroll)
	_spawned.append(scroll)
	var view := SpawnMenuSpawnView.new()
	_spawned.append(view)
	view._books_vbox = VBoxContainer.new()
	scroll.add_child(view._books_vbox)
	# What the tab keeps above its scrolling list.
	view._books_head = VBoxContainer.new()
	add_child(view._books_head)
	_spawned.append(view._books_head)

	# Not set up: the tab is the folder's alone, as it was.
	KavitaConfig.new().save_config()
	view._populate_books_tab()
	_ok(view._books_head.get_node_or_null("BookSources") == null and not view._kavita_browser.visible,
		"books_sides/without Kavita set up there are no chips and no Kavita")

	# Set up (a server nothing listens on): two chips, the folder's side on.
	var cfg := KavitaConfig.new()
	cfg.enabled = true
	cfg.base_url = "http://127.0.0.1:9"
	cfg.auth_key = "sides"
	cfg.save_config()
	view._populate_books_tab()
	var chips := view._books_head.get_node_or_null("BookSources")
	var local := chips.get_node_or_null(AppPrefs.BOOKS_LOCAL) as Button if chips != null else null
	var kavita := chips.get_node_or_null(AppPrefs.BOOKS_KAVITA) as Button if chips != null else null
	if local == null or kavita == null:
		_ok(false, "books_sides/with Kavita set up the tab has a chip for each side")
	else:
		_ok(local.button_pressed and not kavita.button_pressed and local.theme_type_variation == &"Chip",
			"books_sides/with Kavita set up the tab has two chips, the folder's on")
		_ok(not view._kavita_browser.visible and view._kavita_browser._identity.is_empty(),
			"books_sides/on the folder's side Kavita is hidden and its server is asked for nothing")
		_ok(view._kavita_browser.get_parent() == view._books_vbox,
			"books_sides/but its browser is still in the tree, for a download to carry on")
		var browser := view._kavita_browser
		kavita.pressed.emit()
		for f in 3:
			await get_tree().process_frame
		chips = view._books_head.get_node_or_null("BookSources")
		var folder_things := 0
		for child: Node in view._books_vbox.get_children():
			# The folder's side is its tiles, its rows, or the line saying it is empty.
			if child != chips and child != view._kavita_browser and not child.is_queued_for_deletion() 					and (child is VirtualRowList or child is Label or child is Button):
				folder_things += 1
		_ok(AppPrefs.books_source == AppPrefs.BOOKS_KAVITA and view._kavita_browser == browser and browser.visible
			and folder_things == 0, "books_sides/the Kavita chip shows Kavita alone, in the same browser",
			"%d thing(s) of the folder left" % folder_things)
		_ok(chips != null and chips.get_parent() == view._books_head and browser._head.get_parent() == view._books_head
			and chips.get_index() < browser._head.get_index(),
			"books_sides/the chips and Kavita's header are above the list, not scrolled with it")
		_ok(chips != null and (chips.get_node(AppPrefs.BOOKS_KAVITA) as Button).button_pressed
			and not (chips.get_node(AppPrefs.BOOKS_LOCAL) as Button).button_pressed,
			"books_sides/and its chip is the one that is on")
		(chips.get_node(AppPrefs.BOOKS_LOCAL) as Button).pressed.emit()
		for f in 3:
			await get_tree().process_frame
		_ok(AppPrefs.books_source == AppPrefs.BOOKS_LOCAL and not browser.visible,
			"books_sides/the folder's chip puts Kavita away again")

		# Komga set up as well: a third chip, and each server alone on its side.
		var komga_cfg := KomgaConfig.new()
		komga_cfg.enabled = true
		komga_cfg.base_url = "http://127.0.0.1:9"
		komga_cfg.auth_key = "sides"
		komga_cfg.save_config()
		view._populate_books_tab()
		chips = view._books_head.get_node_or_null("BookSources")
		var komga := chips.get_node_or_null(AppPrefs.BOOKS_KOMGA) as Button if chips != null else null
		_ok(komga != null and chips.get_child_count() == 3 and not komga.button_pressed,
			"books_sides/with Kavita and Komga set up there are three chips, the folder's on")
		if komga != null:
			_ok(not view._komga_browser.visible and view._komga_browser._identity.is_empty(),
				"books_sides/Komga is hidden and asked for nothing on the folder's side")
			komga.pressed.emit()
			for f in 3:
				await get_tree().process_frame
			_ok(AppPrefs.books_source == AppPrefs.BOOKS_KOMGA and view._komga_browser.visible and not view._kavita_browser.visible,
				"books_sides/the Komga chip shows Komga alone")
			_ok(view._komga_browser.get_parent() == view._books_vbox,
				"books_sides/in a browser of its own, in the tree")
			(view._books_head.get_node("BookSources").get_node(AppPrefs.BOOKS_KAVITA) as Button).pressed.emit()
			for f in 3:
				await get_tree().process_frame
			_ok(AppPrefs.books_source == AppPrefs.BOOKS_KAVITA and view._kavita_browser.visible and not view._komga_browser.visible,
				"books_sides/and the Kavita chip puts Komga away and shows Kavita")
		# A server switched off loses its chip and the tab shows the folder, the
		# pick kept for when it is set up again.
		KomgaConfig.new().save_config()
		AppPrefs.books_source = AppPrefs.BOOKS_KOMGA
		view._populate_books_tab()
		chips = view._books_head.get_node_or_null("BookSources")
		_ok(chips != null and chips.get_node_or_null(AppPrefs.BOOKS_KOMGA) == null
			and (chips.get_node(AppPrefs.BOOKS_LOCAL) as Button).button_pressed and not view._komga_browser.visible,
			"books_sides/with Komga switched off its chip is gone and the tab shows the folder")
	for browser_name: StringName in [&"_kavita_browser", &"_komga_browser"]:
		var leftover: Variant = view.get(browser_name)
		if leftover != null and is_instance_valid(leftover):
			(leftover as Node).queue_free()
	AppPrefs.set_books_source(was)
	AppPrefs.books_source = was
	_restore_file(config_path, saved)
	_restore_file(komga_path, komga_saved)


# ── poster_sides/ — the Posters tab and the servers whose pictures it hangs ──

## With a media or book server set up the Posters tab has the media tabs' chips: the posters folder, and a side for each of
## Jellyfin, Subsonic, Kavita and Komga. A row of a side gives its picture to `spawn_poster_requested`.
func _group_poster_sides() -> void:
	if not _wanted("poster_sides/"):
		return
	var paths := [JellyfinConfig.config_path(), SubsonicConfig.config_path(), KavitaConfig.config_path(), KomgaConfig.config_path()]
	var saved: Array = paths.map(func(p: String) -> Variant: return _snapshot_file(p))
	var was: Dictionary = AppPrefs.media_sides.duplicate()
	AppPrefs.media_sides = {}
	for cfg: Object in [JellyfinConfig.new(), SubsonicConfig.new(), KavitaConfig.new(), KomgaConfig.new()]:
		cfg.save_config()
	var holder := Control.new()
	holder.size = Vector2(800, 900)
	add_child(holder)
	_spawned.append(holder)
	var view := SpawnMenuSpawnView.new()
	_spawned.append(view)
	view._posters_vbox = VBoxContainer.new()
	holder.add_child(view._posters_vbox)

	view._populate_posters_tab()
	_ok(view._posters_vbox.get_node_or_null("MediaSources") == null and view._media_browsers.is_empty(),
		"poster_sides/with no server set up the Posters tab is its folder alone")

	var jf := JellyfinConfig.new()
	jf.enabled = true
	jf.base_url = "http://127.0.0.1:9"
	jf.access_token = "tok"
	jf.user_id = "u"
	jf.save_config()
	var sb := SubsonicConfig.new()
	sb.enabled = true
	sb.base_url = "http://127.0.0.1:9"
	sb.username = "u"
	sb.salt = "s"
	sb.token = "t"
	sb.save_config()
	var kv := KavitaConfig.new()
	kv.enabled = true
	kv.base_url = "http://127.0.0.1:9"
	kv.auth_key = "k"
	kv.save_config()
	var kg := KomgaConfig.new()
	kg.enabled = true
	kg.base_url = "http://127.0.0.1:9"
	kg.auth_key = "k"
	kg.save_config()
	# Set up but not offered: the Posters tab's switch is each connector's own, off by default.
	view._populate_posters_tab()
	_ok(view._posters_vbox.get_node_or_null("MediaSources") == null and view._media_browsers.is_empty(),
		"poster_sides/servers set up with their Posters switch off (the default) leave the tab its folder alone")
	_ok(not jf.posters_enabled and not kv.posters_enabled and not RommConfig.new().posters_enabled,
		"poster_sides/a connector's Posters switch starts off")
	_eq(view._servers_set_up(MediaSplitter.VHS).map(func(srv: Dictionary) -> String: return str(srv.side)), ["jellyfin"],
		"poster_sides/the switch is the Posters tab's alone: Jellyfin is still on Videos")
	kv.posters_enabled = true
	kv.save_config()
	var kv_back := KavitaConfig.new()
	kv_back.load_config()
	_ok(kv_back.posters_enabled, "poster_sides/the switch is saved with the connector")
	view._populate_posters_tab()
	var only: Node = view._posters_vbox.get_node_or_null("MediaSources")
	_eq(only.get_children().map(func(c: Node) -> String: return str(c.name)) if only != null else [], ["local", "kavita"],
		"poster_sides/with Kavita's switch on, Kavita alone is offered")
	for cfg: Object in [jf, sb, kg]:
		cfg.set("posters_enabled", true)
		cfg.call("save_config")
	view._populate_posters_tab()
	var chips := view._posters_vbox.get_node_or_null("MediaSources")
	var names: Array = chips.get_children().map(func(c: Node) -> String: return str(c.name)) if chips != null else []
	_eq(names, ["local", "jellyfin", "subsonic", "kavita", "komga"], "poster_sides/the folder and every server set up are a chip each")
	var jbrowser := view._media_browsers.get("posters|jellyfin") as MediaServerBrowser
	var sbrowser := view._media_browsers.get("posters|subsonic") as MediaServerBrowser
	_ok(jbrowser != null and sbrowser != null and jbrowser.kind == MediaServerBrowser.POSTER and sbrowser.kind == MediaServerBrowser.POSTER,
		"poster_sides/Jellyfin's and Subsonic's browsers hang pictures")
	var kbrowser: Node = view._media_browsers.get("posters|komga")
	_ok(kbrowser is MediaBrowser and bool(kbrowser.poster_mode) and view._media_browsers.get("posters|kavita") is MediaBrowser,
		"poster_sides/Kavita's and Komga's are the Books tab's browsers in poster mode")
	_ok(view._media_browsers.get("posters|kavita") != view._kavita_browser, "poster_sides/and not the Books tab's own")

	# A picture a browser gives goes out as a poster.
	var seen: Array = []
	view.spawn_poster_requested.connect(func(path: String) -> void: seen.append(path))
	jbrowser.poster_requested.emit("user://remote_media/posters/a.png")
	kbrowser.poster_requested.emit("user://remote_media/posters/b.png")
	_eq(seen, ["user://remote_media/posters/a.png", "user://remote_media/posters/b.png"], "poster_sides/a picture from either kind of browser spawns a poster")

	(chips.get_node("subsonic") as Button).pressed.emit()
	for f in 3:
		await get_tree().process_frame
	_eq(AppPrefs.media_side("posters"), "subsonic", "poster_sides/a chip is remembered for the Posters tab")
	_ok(sbrowser.visible and not jbrowser.visible, "poster_sides/and shows that server alone")
	# The book servers' chips switch the tab to them too (they were refused as sides nobody knows).
	(view._posters_vbox.get_node("MediaSources").get_node("komga") as Button).pressed.emit()
	for f in 3:
		await get_tree().process_frame
	_eq(AppPrefs.media_side("posters"), "komga", "poster_sides/the Komga chip switches the tab to Komga")
	_ok(view._media_browsers.get("posters|komga").visible and not sbrowser.visible, "poster_sides/and shows its browser alone")
	_eq(AppPrefs.media_side("videos"), "local", "poster_sides/the other tabs keep their own side")

	# RomM: with it switched on (and no password: a basic sign-in is not kept after a restart) the tab has its chip, and its
	# browser holds the live connection. It does not read its file again, which would drop that password.
	var romm := RommConfig.new()
	romm.enabled = true
	romm.base_url = "http://127.0.0.1:9"
	view.romm_config = romm
	view.romm_art = RommArtCache.new()
	_spawned.append(view.romm_art)
	view._populate_posters_tab()
	_ok(not view._media_browsers.has("posters|romm"), "poster_sides/RomM switched on but its Posters switch off has no chip")
	romm.posters_enabled = true
	view._populate_posters_tab()
	var rbrowser := view._media_browsers.get("posters|romm") as RommPosterBrowser
	_ok(rbrowser != null and rbrowser.config == romm and rbrowser.art == view.romm_art,
		"poster_sides/RomM switched on has a browser holding the live connection")
	_ok(view._posters_vbox.get_node("MediaSources").get_node_or_null("romm") != null, "poster_sides/and a chip")
	(view._posters_vbox.get_node("MediaSources").get_node("romm") as Button).pressed.emit()
	for f in 3:
		await get_tree().process_frame
	_eq(AppPrefs.media_side("posters"), "romm", "poster_sides/the RomM chip switches the tab to RomM")
	_ok(rbrowser.visible, "poster_sides/and shows its browser")
	var romm_seen: Array = []
	view.spawn_poster_requested.connect(func(path: String) -> void: romm_seen.append(path))
	rbrowser.poster_requested.emit("user://remote_media/posters/c.png")
	_eq(romm_seen, ["user://remote_media/posters/c.png"], "poster_sides/a RomM cover spawns a poster")
	view.romm_config = null
	view._populate_posters_tab()
	_ok(not view._media_browsers.has("posters|romm"), "poster_sides/without RomM its chip and browser are gone")

	# A server switched off takes its chip and browser.
	KomgaConfig.new().save_config()
	view._populate_posters_tab()
	_ok(not view._media_browsers.has("posters|komga") and view._posters_vbox.get_node("MediaSources").get_node_or_null("komga") == null,
		"poster_sides/with Komga switched off its chip and browser are gone")

	# The rows of a media server's browser.
	var rows := MediaServerBrowser.new()
	rows.kind = MediaServerBrowser.POSTER
	var movie := {"server": "jellyfin", "id": "M1", "kind": "movie", "title": "Heat", "art": {"Primary": "t", "Backdrop": "b"}}
	var plain := {"server": "jellyfin", "id": "M2", "kind": "movie", "title": "Plain", "art": {"Primary": "t"}}
	var none := {"server": "jellyfin", "id": "M3", "kind": "movie", "title": "None", "art": {}}
	var album := {"server": "subsonic", "id": "al1", "kind": "album", "title": "First", "art": {"cover": "c"}}
	var library := {"server": "jellyfin", "id": "L1", "kind": "library", "title": "Movies", "art": {"Primary": "t"}}
	_ok(rows.can_spawn(movie) and rows.can_spawn(plain) and rows.can_spawn(album), "poster_sides/an item with a picture can be hung")
	_ok(not rows.can_spawn(none) and not rows.can_spawn(library), "poster_sides/one with none, or a library, cannot")
	var row := rows._build_row()
	var main := row.get_node("Main") as MarqueeButton
	var first := row.get_node("Stream") as Button
	var second := row.get_node("Keep") as Button
	rows._bind_poster_buttons(movie, main, first, second, false)
	_ok(first.visible and second.visible and first.text == String.chr(MenuIcons.POSTER) and second.text == String.chr(MenuIcons.BACKDROP),
		"poster_sides/a film with a backdrop has a poster button and a backdrop button")
	rows._bind_poster_buttons(plain, main, first, second, false)
	_ok(first.visible and not second.visible, "poster_sides/one without a backdrop has the poster button only")
	rows._bind_poster_buttons(none, main, first, second, false)
	_ok(not first.visible and not second.visible, "poster_sides/and one with no picture has neither")
	rows._bind_poster_buttons(album, main, first, second, false)
	_eq(first.pressed.get_connections().size() + main.pressed.get_connections().size(), 2, "poster_sides/pressing an album hangs its cover from the button and the title")
	rows._bind_poster_buttons(movie, main, first, second, true)
	_ok(first.disabled and second.disabled, "poster_sides/a picture on its way disables its buttons")
	rows.free()
	row.free()

	for stale: Variant in view._media_browsers.values():
		if is_instance_valid(stale):
			(stale as Node).queue_free()
	AppPrefs.media_sides = was
	AppPrefs.save_prefs()
	for i in paths.size():
		_restore_file(str(paths[i]), saved[i])


# ── media_sides/ — the Videos, DVDs, Cassettes and CDs tabs and a media server ──

## With Jellyfin (and, for music, Subsonic) set up each of the four tabs has a row of chips under the
## media's own: the folder, and each server that suits it. Each side has the tab to itself.
func _group_media_sides() -> void:
	if not _wanted("media_sides/"):
		return
	var jf_path := JellyfinConfig.config_path()
	var sb_path := SubsonicConfig.config_path()
	var jf_saved: Variant = _snapshot_file(jf_path)
	var sb_saved: Variant = _snapshot_file(sb_path)
	var was: Dictionary = AppPrefs.media_sides.duplicate()
	AppPrefs.media_sides = {}
	JellyfinConfig.new().save_config()
	SubsonicConfig.new().save_config()
	var holder := Control.new()
	holder.size = Vector2(800, 900)
	add_child(holder)
	_spawned.append(holder)
	var view := SpawnMenuSpawnView.new()
	_spawned.append(view)
	view._videos_vbox = VBoxContainer.new()
	view._cds_vbox = VBoxContainer.new()
	view._records_vbox = VBoxContainer.new()
	holder.add_child(view._videos_vbox)
	holder.add_child(view._cds_vbox)
	holder.add_child(view._records_vbox)

	# Not set up: the folder's list alone, as it was.
	view._populate_videos_tab()
	view._populate_cds_tab()
	_ok(view._videos_vbox.get_node_or_null("MediaSources") == null and view._cds_vbox.get_node_or_null("MediaSources") == null
		and view._media_browsers.is_empty(), "media_sides/with no server set up there are no chips and no browser")

	# Jellyfin set up (nothing listens): Videos has two chips, the folder's on.
	var jf := JellyfinConfig.new()
	jf.enabled = true
	jf.base_url = "http://127.0.0.1:9"
	jf.access_token = "tok"
	jf.user_id = "u"
	jf.save_config()
	view._populate_videos_tab()
	var chips := view._videos_vbox.get_node_or_null("MediaSources")
	_ok(chips != null and chips.get_child_count() == 2 and (chips.get_node("local") as Button).button_pressed
		and chips.get_node_or_null("jellyfin") != null, "media_sides/with Jellyfin set up Videos has the folder's chip and its own")
	var browser := view._media_browsers.get("videos|jellyfin") as MediaServerBrowser
	_ok(browser != null and not browser.visible and browser.get_parent() == view._videos_vbox,
		"media_sides/its browser is in the tree but hidden on the folder's side, for a download to carry on")
	_eq(browser.kind, MediaSplitter.VHS, "media_sides/Videos' browser makes tapes")
	(chips.get_node("jellyfin") as Button).pressed.emit()
	for f in 3:
		await get_tree().process_frame
	_eq(AppPrefs.media_side("videos"), "jellyfin", "media_sides/the Jellyfin chip is remembered for that tab")
	_ok(browser.visible and view._media_browsers.get("videos|jellyfin") == browser, "media_sides/and shows the same browser")
	_eq(AppPrefs.media_side("dvds"), "local", "media_sides/another tab keeps its own side")

	# Music: Subsonic is a side there and nowhere else.
	view._populate_cds_tab()
	chips = view._cds_vbox.get_node_or_null("MediaSources")
	_ok(chips != null and chips.get_child_count() == 2 and chips.get_node_or_null("subsonic") == null,
		"media_sides/Subsonic set up or not, it is no side of a video tab, and not yet of the CDs while not set up")
	var sb := SubsonicConfig.new()
	sb.enabled = true
	sb.base_url = "http://127.0.0.1:9"
	sb.username = "u"
	sb.salt = "s"
	sb.token = "t"
	sb.save_config()
	view._populate_cds_tab()
	view._populate_videos_tab()
	chips = view._cds_vbox.get_node_or_null("MediaSources")
	_eq(chips.get_child_count() if chips != null else -1, 3, "media_sides/with Subsonic set up the CDs tab has three chips")
	_eq(view._videos_vbox.get_node("MediaSources").get_child_count(), 2, "media_sides/and Videos still two")
	_eq(view._media_browsers.get("cds|subsonic").kind, MediaSplitter.CD, "media_sides/the CD tab's Subsonic browser makes CDs")
	view._populate_records_tab()
	chips = view._records_vbox.get_node_or_null("MediaSources")
	_eq(chips.get_child_count() if chips != null else -1, 3, "media_sides/the Records tab has the folder, Jellyfin and Subsonic too")
	_eq(view._media_browsers.get("records|subsonic").kind, MediaSplitter.RECORD, "media_sides/the Records tab's Subsonic browser makes LPs")

	# A server switched off loses its chip and its browser, and the tab shows the folder.
	JellyfinConfig.new().save_config()
	view._populate_videos_tab()
	_ok(view._videos_vbox.get_node_or_null("MediaSources") == null and not view._media_browsers.has("videos|jellyfin"),
		"media_sides/with Jellyfin switched off its chip and browser are gone")

	# What a streamed title becomes on each tab.
	var seen: Array = []
	view.spawn_video_requested.connect(func(p: String) -> void: seen.append(["video", p]))
	view.spawn_media_case_requested.connect(func(k: String, p: String) -> void: seen.append([k, p]))
	view.spawn_cassette_requested.connect(func(p: String) -> void: seen.append(["cassette", p]))
	view.spawn_record_requested.connect(func(p: String) -> void: seen.append(["record", p]))
	var carriers := [{"path": "a.m3u"}, {"path": "b.m3u"}]
	view._on_media_carriers(MediaSplitter.VHS, carriers)
	view._on_media_carriers(MediaSplitter.DVD, [{"path": "d.m3u"}])
	view._on_media_carriers(MediaSplitter.CD, [{"path": "c.m3u"}])
	view._on_media_carriers(MediaSplitter.CASSETTE, [{"path": "t.m3u"}])
	view._on_media_carriers(MediaSplitter.RECORD, [{"path": "r1.m3u"}, {"path": "r2.m3u"}])
	_eq(seen, [["video", "a.m3u"], ["video", "b.m3u"], ["dvd", "d.m3u"], ["cd", "c.m3u"], ["cassette", "t.m3u"],
		["record", "r1.m3u"], ["record", "r2.m3u"]],
		"media_sides/a tape per carrier; a DVD and a CD in their cases; a cassette; an LP each, loose")

	# A season of DVDs is a boxed set in one case; seven are two boxes. Tapes stay loose.
	var sets: Array = []
	view.spawn_media_set_requested.connect(func(k: String, p: PackedStringArray, l: String) -> void: sets.append([k, Array(p), l]))
	seen.clear()
	var three: Array = []
	for i in 3:
		three.append({"path": "d%d.m3u" % i, "set_title": "Show - Season 1"})
	view._on_media_carriers(MediaSplitter.DVD, three)
	var seven: Array = []
	for i in 7:
		seven.append({"path": "s%d.m3u" % i, "set_title": "Big"})
	view._on_media_carriers(MediaSplitter.DVD, seven)
	view._on_media_carriers(MediaSplitter.VHS, three)
	_eq(sets.map(func(r: Array) -> Array: return [r[0], (r[1] as Array).size(), r[2]]),
		[["dvd", 3, "Show - Season 1"], ["dvd", 4, "Big (Box 1 of 2)"], ["dvd", 3, "Big (Box 2 of 2)"]],
		"media_sides/discs of a set share a case, seven are two boxes")
	_eq(seen.size(), 3, "media_sides/and tapes of a set are loose, one each (and no disc went out singly)")

	# Switched on with no sign-in: no chip, but the tab says why. Signing in is seen when the tab is shown again.
	var half := JellyfinConfig.new()
	half.enabled = true
	half.base_url = "http://127.0.0.1:9"
	half.save_config()
	view._populate_videos_tab()
	_ok(view._videos_vbox.get_node_or_null("MediaHint") != null and view._videos_vbox.get_node_or_null("MediaSources") == null,
		"media_sides/Jellyfin on but not signed in: a hint says so and there is no chip")
	half.access_token = "tok"
	half.user_id = "u"
	half.save_config()
	view._refresh_media_sides()
	_ok(view._videos_vbox.get_node_or_null("MediaHint") == null and view._videos_vbox.get_node_or_null("MediaSources") != null
		and view._videos_vbox.get_node("MediaSources").get_node_or_null("jellyfin") != null,
		"media_sides/signing in in OPTIONS shows the chip when the tab is next shown, with no tab change")
	JellyfinConfig.new().save_config()

	# Prefs: a side nobody knows is the folder.
	AppPrefs.media_sides = {"videos": "plex"}
	_eq(AppPrefs.media_side("videos"), "local", "media_sides/a side nobody knows is the folder")
	for stale: Variant in view._media_browsers.values():
		if is_instance_valid(stale):
			(stale as Node).queue_free()
	AppPrefs.media_sides = was
	AppPrefs.save_prefs()
	_restore_file(jf_path, jf_saved)
	_restore_file(sb_path, sb_saved)


# ── media_tiles/ — a medium is a tile, named by a token of its own ────────────

## A book, a tape, a disc, a record and a poster had no spawn token: each was a
## path on one of eight signals, so its row could be nothing but a line of
## text. MediaTokens names one, and in a theme with tiles the lists are a pooled
## grid of spawn tiles.
func _group_media_tiles() -> void:
	if not _wanted("media_tiles/"):
		return
	var windows_path := "C:/Users/someone/retroxr/music/An Album: Live"
	var token := MediaTokens.make(MediaTokens.CD, windows_path)
	_eq(MediaTokens.parse(token), [MediaTokens.CD, windows_path],
		"media_tiles/a token reads back its kind and its path, colons and all")
	_ok(MediaTokens.is_token(token) and not MediaTokens.is_token("model:nes:nes_001"),
		"media_tiles/and is told from the catalog's tokens")
	_eq([MediaTokens.parse("media:hologram:/x"), MediaTokens.parse("media:cd:"), MediaTokens.parse("media:cd")], [[], [], []],
		"media_tiles/a kind nobody knows, or no path, is no medium")
	_eq([MediaTokens.case_of(MediaTokens.CD), MediaTokens.case_of(MediaTokens.DVD), MediaTokens.case_of(MediaTokens.RECORD),
		MediaTokens.bare_of(MediaTokens.CASE_DVD), MediaTokens.bare_of(MediaTokens.CD)],
		[MediaTokens.CASE_CD, MediaTokens.CASE_DVD, "", MediaTokens.DVD, ""],
		"media_tiles/a CD and a DVD have a case, and a case its disc; a record has none")
	_eq(MediaTokens.label_of(token), "An Album: Live", "media_tiles/a tile is called what the file is")

	# What a tile shows is what a press gives: the case by default, the bare
	# disc when the games toolbar says discs. One rule for games and media.
	var was := AppPrefs.tile_spawns_disc
	AppPrefs.tile_spawns_disc = false
	_eq([SpawnMenuSpawnView.media_tile_kind(MediaTokens.CD), SpawnMenuSpawnView.media_other_kind(MediaTokens.CD),
		SpawnMenuSpawnView.media_tile_kind(MediaTokens.RECORD), SpawnMenuSpawnView.media_other_kind(MediaTokens.RECORD)],
		[MediaTokens.CASE_CD, MediaTokens.CD, MediaTokens.RECORD, ""],
		"media_tiles/by default a CD's tile is its case and its corner the bare disc; a record is just a record")
	AppPrefs.tile_spawns_disc = true
	_eq([SpawnMenuSpawnView.media_tile_kind(MediaTokens.DVD), SpawnMenuSpawnView.media_other_kind(MediaTokens.DVD)],
		[MediaTokens.DVD, MediaTokens.CASE_DVD], "media_tiles/with discs chosen it is the other way about")
	AppPrefs.tile_spawns_disc = was

	# The grid is pooled, as the rows were: 5000 tapes are a few dozen tiles.
	var scroll := ScrollContainer.new()
	scroll.size = Vector2(800, 900)
	add_child(scroll)
	_spawned.append(scroll)
	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(vbox)
	var view := SpawnMenuSpawnView.new()
	_spawned.append(view)
	view._thumbs = MenuThumbBaker.new()
	var items: Array = []
	for i in 5000:
		items.append({"path": "/videos/clip_%04d.mp4" % i, "label": "clip_%04d" % i})
	view._add_media_tiles(vbox, items, MediaTokens.VIDEO, "/videos")
	for f in 4:
		await get_tree().process_frame
	var list := vbox.get_child(vbox.get_child_count() - 1) as VirtualRowList
	var built := list.get_child_count() if list != null else -1
	_ok(list != null and list.get_row_count() == 5000 and list.columns >= 3 and built > 0 and built < 80,
		"media_tiles/5000 tapes are one grid, several to a row, and only the tiles on screen are built",
		"%d controls, %d columns" % [built, list.columns if list != null else -1])
	var first: Button = null
	for c: Node in (list.get_children() if list != null else []):
		if c is Button and str(c.get_meta(&"path", "")) == "/videos/clip_0000.mp4":
			first = c
	if first == null:
		_ok(false, "media_tiles/the first tape has a tile")
		view._thumbs.free()
		return
	_eq([str(first.get_meta(SpawnMenuSpawnView.META_SPAWN_TOKEN, "")), (first.get_node("TileName") as Label).text],
		[MediaTokens.make(MediaTokens.VIDEO, "/videos/clip_0000.mp4"), "clip_0000"],
		"media_tiles/a tile stands for its tape's token and wears its name")
	_ok(first.get_node_or_null("Delete") != null and first.get_node_or_null("Other") == null,
		"media_tiles/a tape's tile has its delete and no other form")
	var asked: Array = []
	view.spawn_requested.connect(func(t: String) -> void: asked.append(t))
	first.pressed.emit()
	_eq(asked, [MediaTokens.make(MediaTokens.VIDEO, "/videos/clip_0000.mp4")], "media_tiles/pressed, it asks for its token")
	# Bound to another file, the same tile stands for that one.
	view._bind_media_tile(first, {"path": "/videos/other.mp4", "label": "other"}, MediaTokens.VIDEO)
	asked.clear()
	first.pressed.emit()
	_eq([asked, (first.get_node("TileName") as Label).text], [[MediaTokens.make(MediaTokens.VIDEO, "/videos/other.mp4")], "other"],
		"media_tiles/and bound to another file it is that file's")
	# A CD's tile has the other form in its corner.
	var cd_box := VBoxContainer.new()
	cd_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(cd_box)
	AppPrefs.tile_spawns_disc = false
	view._add_media_tiles(cd_box, [{"path": "/music/Album", "label": "Album"}], MediaTokens.CD, "/music")
	for f in 4:
		await get_tree().process_frame
	var cd_list := cd_box.get_child(cd_box.get_child_count() - 1) as VirtualRowList
	var cd_tile: Button = null
	for c: Node in cd_list.get_children():
		if c is Button and str(c.get_meta(&"path", "")) == "/music/Album":
			cd_tile = c
	asked.clear()
	if cd_tile != null:
		cd_tile.pressed.emit()
		(cd_tile.get_node("Other") as Button).pressed.emit()
	_eq(asked, [MediaTokens.make(MediaTokens.CASE_CD, "/music/Album"), MediaTokens.make(MediaTokens.CD, "/music/Album")],
		"media_tiles/a CD's tile gives it in its case, and its corner the bare disc")
	AppPrefs.tile_spawns_disc = was
	view._thumbs.free()


# ── media_list/ — a library tab costs the rows on screen, not the files ───────

## A videos folder of 1000+ files crashed a Quest (v0.14.0): the tab built three Controls per file, all at once, on every
## visit. The Videos, DVD and music tabs are now one pooled VirtualRowList each.
func _group_media_list() -> void:
	if not _wanted("media_list/"):
		return
	var scroll := ScrollContainer.new()
	scroll.size = Vector2(800, 900)
	add_child(scroll)
	_spawned.append(scroll)
	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(vbox)
	var view := SpawnMenuSpawnView.new()
	_spawned.append(view)
	var items: Array = []
	for i in 5000:
		items.append({"path": "/videos/clip_%04d.mp4" % i, "label": "clip_%04d" % i})
	view._add_media_list(vbox, items, "📼", view.spawn_video_requested, "/videos")
	for f in 3:
		await get_tree().process_frame
	var list := vbox.get_child(vbox.get_child_count() - 1) as VirtualRowList
	_ok(list != null and list.get_row_count() == 5000, "media_list/5000 files make one list of 5000 rows")
	var built := list.get_child_count() if list != null else -1
	_ok(built > 0 and built < 60, "media_list/and only the rows on screen are built", "%d controls" % built)
	if list == null or built <= 0:
		return
	var first: Control = null
	for c: Node in list.get_children():
		if c is Control and str(c.get_meta(&"path", "")) == "/videos/clip_0000.mp4":
			first = c
	_ok(first != null and (first.get_node("Spawn") as Button).text.ends_with("clip_0000"),
		"media_list/the first row shows the first file")
	if first == null:
		return
	var got: Array = []
	view.spawn_video_requested.connect(func(p: String) -> void: got.append(p))
	(first.get_node("Spawn") as Button).pressed.emit()
	_eq(got, ["/videos/clip_0000.mp4"], "media_list/pressing a row spawns ITS file")
	_ok(first.get_node_or_null("Case") == null, "media_list/a video's row has no case button")
	# A music CD's row and a DVD's have a case button: the thing in the case it comes in.
	var cased: Array = []
	view.spawn_media_case_requested.connect(func(kind: String, p: String) -> void: cased.append([kind, p]))
	for kind: String in ["cd", "dvd"]:
		var row := view._build_blank_media_row(view.spawn_cd_requested if kind == "cd" else view.spawn_dvd_requested, "/lib", kind)
		add_child(row)
		_spawned.append(row)
		view._bind_media_row(row, {"path": "/lib/Thing %s" % kind, "label": "Thing"}, "💿")
		var case_btn := row.get_node_or_null("Case") as Button
		_ok(case_btn != null and case_btn.get_index() == row.get_node("Spawn").get_index() - 1,
			"media_list/a %s's row has a case button just left of its name" % kind)
		if case_btn != null:
			case_btn.pressed.emit()
	_eq(cased, [["cd", "/lib/Thing cd"], ["dvd", "/lib/Thing dvd"]], "media_list/and it asks for that row's thing in its case")
