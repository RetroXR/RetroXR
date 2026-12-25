## SpawnAssets: what a thing reads while it is built is named, read and KEPT before it is built (the frozen frame of a
## spawn on a headset was a script compiled, or a shell read, inside _ready).
##   lists/  the lists come from the tables the builders read
##   build/  a thing built after its list is awaited reads no scene, model or script of its own: every file loaded
##           while it is built is recorded, so a builder that takes a file no list names fails here
##   kept/   and the next one of it reads nothing either, once the first is gone
##   ahead/  the materials compiled ahead for a cabinet are the ones it is drawn with
##   godot --headless --path RetroXR res://Tests/spawn_assets_tests.tscn
extends "res://Tests/test_suite.gd"

const SYSTEM := preload("res://Scenes/Objects/system.tscn")
const EXPANSION := preload("res://Scenes/Objects/expansion.tscn")
const TV := preload("res://Scenes/Objects/tv.tscn")
## What a build must not read for the first time.
const HEAVY := ["gd", "glb", "scn", "tscn"]


## First in line for every file that is really read (one in the cache never gets this far): notes it, and leaves it to
## the loader whose it is. Asking whether a file exists is not reading it.
class Recorder extends ResourceFormatLoader:
	var read: PackedStringArray = []

	func _recognize_path(_path: String, _type: StringName) -> bool:
		return true

	func _exists(_path: String) -> bool:
		return false

	func _load(path: String, _original: String, _sub_threads: bool, _cache_mode: int) -> Variant:
		read.append(path)
		return ERR_SKIP

	func taken() -> PackedStringArray:
		var out := PackedStringArray()
		for path in read:
			if path.get_extension() in HEAVY and not out.has(path):
				out.append(path)
		return out


var _recorder := Recorder.new()


func _ready() -> void:
	suite_tag = "spawn_assets"
	_lists()
	ResourceLoader.add_resource_format_loader(_recorder, true)
	_control()
	await _build("n64", _system.bind("nintendo_64", "n64"), SpawnAssets.of_system("nintendo_64", "n64"))
	await _build("arcade", _system.bind("arcade_cabinet_generic", "arcade"), SpawnAssets.of_system("arcade_cabinet_generic", "arcade"))
	await _build("dreamcast", _system.bind("", "dreamcast"), SpawnAssets.of_system("", "dreamcast"))
	await _build("fds_ram_adapter", _unit.bind("fds_ram_adapter"), SpawnAssets.of_expansion("fds_ram_adapter"))
	await _build("nintendo_64dd", _unit.bind("nintendo_64dd"), SpawnAssets.of_expansion("nintendo_64dd"))
	await _build_tv("retroxr_crt")
	await _mod_object()
	await _cash_box()
	_ahead()
	ResourceLoader.remove_resource_format_loader(_recorder)
	_finish()


func _lists() -> void:
	for id: String in SystemModelRegistry._ROWS:
		var row: Dictionary = SystemModelRegistry.row_for(id)
		var systemid := SystemModelRegistry.platform_of(id)
		if systemid.is_empty() or not SystemModelRegistry.is_available(id):
			continue
		var paths := SpawnAssets.of_system(id, systemid)
		var body := str(row.get("scene", ""))
		if body.is_empty():
			body = str(row.get("script", ""))
		_ok(paths.has(body) and (row.get("requires", []) as Array).all(func(p: String) -> bool: return paths.has(p)),
			"lists/%s: its own scene or script and all it requires" % id, str(paths))
	_eq(SpawnAssets.default_units("n64"), PackedStringArray(["jumper_pak"]), "lists/a new N64 comes with its Jumper Pak")
	_ok(not SpawnAssets.default_units("dreamcast").is_empty(), "lists/a unit in a socket of its own is found (the modem)")
	_ok(SpawnAssets.default_units("nes").is_empty(), "lists/a NES comes with nothing")
	# Every unit the game ships, whatever its row names: some wear a mod's shell and name nothing.
	var shelled := 0
	for id: String in ExpansionCatalog.ROWS:
		var paths := SpawnAssets.of_expansion(id)
		var want: Array = [ExpansionCatalog.shell_of(id), ExpansionCatalog.panel_of(id)]
		for level: Array in ExpansionCatalog.shell_lods_of(id):
			want.append(str(level[0]))
		want = want.filter(func(p: String) -> bool: return not p.is_empty())
		if want.is_empty():
			continue
		shelled += 1
		_ok(want.all(func(p: String) -> bool: return paths.has(p)), "lists/%s: its shell, levels and panel" % id, str(paths))
	_ok(shelled > 0, "lists/some unit ships a shell, or the lines above checked nothing")
	_ok(SpawnAssets.of_expansion("no_such_unit").is_empty() and SpawnAssets.of_expansion("").is_empty(),
		"lists/an unknown unit reads nothing")
	# With a mod's shell on the pak, a new console's list has it; one a save brings back lists its units by themselves.
	var shell := ExpansionCatalog.shell_of("nintendo_64dd")
	var refused := ExpansionCatalog.register_mod_shell("jumper_pak", {"shell": shell, "size": Vector3(0.04, 0.03, 0.05)}, "test.spawn_assets")
	_eq(str(refused), "", "lists/a mod's shell registered for the pak")
	_ok(SpawnAssets.of_system("nintendo_64", "n64").has(shell), "lists/a new N64 reads its pak's shell ahead")
	_ok(not SpawnAssets.of_system("nintendo_64", "n64", false).has(shell), "lists/one from a save does not")
	ExpansionCatalog.drop_mod("test.spawn_assets")
	_ok(not SpawnAssets.of_system("nintendo_64", "n64").has(shell), "lists/and the mod gone, neither does a new one")


## The recorder hears a load that happens, or every "reads nothing" below says nothing.
func _control() -> void:
	var path := ExpansionCatalog.shell_of("nintendo_64dd")
	_recorder.read.clear()
	var there := ResourceLoader.exists(path)
	_ok(there and _recorder.taken().is_empty(), "build/control: asking whether a file exists is not reading it")
	load(path)
	_ok(not ResourceLoader.has_cached(path) and _recorder.taken().has(path),
		"build/control: a file read and dropped again at once is heard")


func _system(model_id: String, systemid: String) -> Node3D:
	var sys := SYSTEM.instantiate() as RetroSystem
	sys.systemid = systemid
	sys.model_id = model_id
	return sys


func _unit(expansion_id: String) -> Node3D:
	var unit := EXPANSION.instantiate() as RetroExpansion
	unit.expansion_id = expansion_id
	return unit


func _build(what: String, make: Callable, paths: PackedStringArray) -> void:
	await SpawnAssets.acquire(paths, what)
	_ok(not paths.is_empty() and Array(paths).all(func(p: String) -> bool: return ModelWarmer.is_held(p)),
		"kept/%s: every file on its list is held" % what)
	await _raise(what, make)


## An object a mod registered, through the menu controller's own spawn: read ahead and kept when it is put in the room,
## and not kept for a tile's picture of it. The stand-in scene is one nothing else here has read.
func _mod_object() -> void:
	const TYPE := "test.spawn_assets:thing"
	const SCENE := "res://Scenes/Objects/controllers/famicom/famicom_four_players_adaptor.tscn"
	_eq(ScenePersistence.register_mod_object(TYPE, SCENE, "test.spawn_assets"), "", "mod/ registered")
	_eq(SpawnAssets.of_mod_object(TYPE), PackedStringArray([SCENE]), "mod/ its scene is on its list")
	_ok(SpawnAssets.of_mod_object("nes_controller").is_empty(), "mod/ a shipped object is no mod's")
	_ok(not ModelWarmer.is_held(SCENE), "mod/control: nothing holds the scene yet")
	var ctl := Node3D.new()
	ctl.set_script(preload("res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"))
	var got: Array = []
	var take := func(obj: Node3D, _type: String) -> void: got.append(obj)
	await ctl.call("_on_spawn_requested", "mod:" + TYPE, take)
	_ok(got.size() == 1 and not ModelWarmer.is_held(SCENE), "mod/ a picture of it is built and its files are let go")
	for obj: Node in got:
		obj.free()
	# Not in a room, so a real spawn stops once the files are in: what it had read is what is asked here.
	await ctl.call("_on_spawn_requested", "mod:" + TYPE)
	_ok(ModelWarmer.is_held(SCENE), "mod/ a real spawn reads its files ahead and keeps them")
	_recorder.read.clear()
	var again := ScenePersistence._instantiate_mod_object(TYPE)
	_ok(again != null and _recorder.taken().is_empty(), "mod/ and building it reads nothing", str(_recorder.taken()))
	if again != null:
		again.free()
	ctl.free()
	var keeper := ScenePersistence.new()
	_ok(keeper._entry_asset_paths({"type": TYPE}).has(SCENE), "mod/ a room's restore reads it ahead too")
	ScenePersistence.drop_mod_objects("test.spawn_assets")


## A cabinet's cash box is made in code, so no cache knows it: every cabinet draws one mesh, and its hull is the exact one.
func _cash_box() -> void:
	var trays: Array[Mesh] = []
	for i in 2:
		var cab := _system("arcade_cabinet_generic", "arcade")
		add_child(cab)
		for f in 4:
			await get_tree().process_frame
		var tray := cab.find_child(ArcadeCashBox.CASH_BOX, true, false) as MeshInstance3D
		if tray != null:
			trays.append(tray.mesh)
		cab.queue_free()
		await get_tree().process_frame
	_ok(trays.size() == 2 and trays[0] == trays[1], "cash/ two cabinets draw one cash box", str(trays))
	if trays.is_empty():
		return
	_ok(not CoverSlots._is_detailed(trays[0]), "cash/ six flat sheets are not simplified")
	var hull := MeshArraysCache.hull_shape(trays[0], CoverSlots._is_detailed(trays[0]))
	var box := AABB(hull.points[0], Vector3.ZERO)
	for p in hull.points:
		box = box.expand(p)
	var want := trays[0].get_aabb()
	_ok((box.position - want.position).length() < 0.0005 and (box.size - want.size).length() < 0.0005,
		"cash/ and its hull is as big as it is drawn", "%s / %s" % [box, want])


## A shader compiled ahead of a cabinet is for nothing unless it is the very one the cabinet is drawn with. Nothing is
## compiled headless, so what is compared is what picks the shader.
func _ahead() -> void:
	var bake := PropLighting.new()
	var steel := ArcadeCashBox.steel()
	_ok(not bake._supported(steel) and not steel.emission_enabled and steel.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL,
		"ahead/ a room on the bake draws the steel unshaded, as ArcadeCashBox.prepare has it")
	bake.free()
	var glow := ArcadePanelGlow.new()
	add_child(glow)
	var glyph := glow._glyph
	var look := ArcadePanelGlow._glyph_look()
	_eq([look.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL, look.cull_mode == BaseMaterial3D.CULL_DISABLED,
			look.billboard_mode, look.no_depth_test, look.fixed_size, look.texture_filter, look.transparency],
		[glyph.shaded, glyph.double_sided, glyph.billboard, glyph.no_depth_test, glyph.fixed_size, glyph.texture_filter,
			BaseMaterial3D.TRANSPARENCY_ALPHA if glyph.alpha_cut == Label3D.ALPHA_CUT_DISABLED else -1],
		"ahead/ the 1P's material is set as its label is")
	var font := glyph.font as FontFile
	_ok(font == null or not font.multichannel_signed_distance_field, "ahead/ and its font is no distance field, which has a shader of its own")
	var quad := ArrayMesh.new()
	quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, (glow._quad.mesh as QuadMesh).get_mesh_arrays())
	_eq(ArcadePanelGlow._quad_like(false).surface_get_format(0), quad.surface_get_format(0),
		"ahead/ the quad compiled for is laid out as the glow's own")
	glow.queue_free()


func _build_tv(shell: String) -> void:
	var scene := RetroTV.shell_scene_path(shell)
	await SpawnAssets.acquire_tv(scene)
	var levels := SpawnAssets.tv_levels(scene)
	_ok(levels.size() == 3 and Array(levels).all(func(p: String) -> bool: return ModelWarmer.is_held(p)),
		"kept/%s: its three levels are held" % shell, str(levels))
	await _raise(shell, func() -> Node3D:
		var tv := TV.instantiate() as RetroTV
		tv.tv_model = shell
		return tv)


## Build it twice, the first one freed before the second: the first may still take a socket's scene no table names
## (printed), never a model, a script or a shell; the second takes nothing at all.
func _raise(what: String, make: Callable) -> void:
	for turn in 2:
		var before := get_tree().get_nodes_in_group("spawned")
		var thing: Node3D = make.call()
		_recorder.read.clear()
		add_child(thing)
		# Its deferred halves too: jacks, labels and what a new one comes with are built after the frame.
		await get_tree().process_frame
		await get_tree().process_frame
		var taken := _recorder.taken()
		if turn == 0:
			var heavy := Array(taken).filter(func(p: String) -> bool: return p.get_extension() != "tscn")
			_ok(heavy.is_empty(), "build/%s: no model, script or shell is read while it is built" % what, str(heavy))
			if not taken.is_empty():
				print("[spawn_assets] %s took on its first build: %s" % [what, taken])
		else:
			_ok(taken.is_empty(), "kept/%s: a second one reads nothing" % what, str(taken))
		for node in get_tree().get_nodes_in_group("spawned"):
			if not before.has(node):
				node.queue_free()
		if is_instance_valid(thing):
			thing.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
