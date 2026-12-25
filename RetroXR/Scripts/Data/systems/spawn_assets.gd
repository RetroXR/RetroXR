## The files a thing reads while it is BUILT, named before it is built.
##
## A model's _ready takes its GLB, its own script, the units it comes with and their shells by a plain load(). One
## that is not in the cache yet is read, and a script compiled, where it stands: on the main thread, in the frame
## the object enters the room. Measured on a Quest 3 (2026-12-22): 77 of the 90 ms a first NES's building took was
## its model's script being compiled, 113 of 150 ms on an N64, and the N64's Jumper Pak was read from the package
## again on EVERY spawn (97 ms), because nothing kept it once the console before it was gone.
##
## So whoever builds a thing awaits these first: they are read on loader threads and kept (ModelWarmer), and the
## load() in the builder finds them. The lists come from the tables the builders themselves read (the model
## registry, ExpansionCatalog, RetroTV's cabinets): a new model or unit is on them without a line here. Something a
## builder reads that no table names is not; `DevTools/perf/stutter_probe -- --main-loads` prints those.
class_name SpawnAssets
extends RefCounted

## TV cabinet scene -> the files its levels of detail are, asked of the cabinet once (tv_levels).
static var _tv_levels: Dictionary = {}


## A console: its row's `requires`, its scene or its script, and what a new one comes with. `fresh` false for one
## a save brings back, whose units are entries of their own.
static func of_system(model_id: String, systemid: String, fresh := true) -> PackedStringArray:
	var row := SystemModelRegistry.resolve(model_id, systemid)
	var out := PackedStringArray()
	for path: String in row.get("requires", []):
		_add(out, path)
	var scene := str(row.get("scene", ""))
	_add(out, scene if not scene.is_empty() else str(row.get("script", "")))
	if fresh:
		for unit in default_units(systemid):
			for path in of_expansion(unit):
				_add(out, path)
	# An arcade cabinet deals a token out of each coin slot, and a new one comes with a coin entry unit in each door.
	if ArcadeProfiles.is_cabinet_system(SystemIds.canonical(systemid)):
		_add(out, ArcadeCoinModule.TOKEN_PATH)
		if fresh:
			_add(out, ArcadeCoinEntry.model_path(ArcadeCoins.TOKEN))
	return out


## The units a new console of this system is built with (the N64's Jumper Pak, the Dreamcast's modem).
static func default_units(systemid: String) -> PackedStringArray:
	var host := SystemIds.canonical(systemid)
	var out := PackedStringArray()
	for socket: String in [""] + ExpansionCatalog.unit_sockets_for_host(host):
		_add(out, ExpansionCatalog.default_occupant_for(host, socket))
	return out


## A unit: its shell, the shell's further levels, the colour map it wears and its front panel.
static func of_expansion(expansion_id: String, variant := "") -> PackedStringArray:
	var out := PackedStringArray()
	if not ExpansionCatalog.has(expansion_id):
		return out
	var shell := ExpansionCatalog.shell_key(expansion_id, variant)
	_add(out, ExpansionCatalog.shell_of(shell))
	for level: Array in ExpansionCatalog.shell_lods_of(shell):
		_add(out, str(level[0]))
	_add(out, ExpansionCatalog.shell_albedo_for(shell, variant))
	_add(out, ExpansionCatalog.panel_of(expansion_id))
	return out


## An object a mod registered (a pad, a gun, a lead): its scene, and with it every model and script the scene names.
## Read by a plain load() in the frame of the spawn, and dropped with the last copy, a DualShock 2 was 60 ms and 20 MB
## of video memory on a desktop EVERY time (2026-12-25).
static func of_mod_object(type: String) -> PackedStringArray:
	var out := PackedStringArray()
	_add(out, ScenePersistence.mod_object_scene(type))
	return out


## Coroutine. Read `paths` on loader threads, all at once, and wait for them a frame at a time. Never suspends when
## they are all held already. A path that is not in this build is left out: the builder has its own answer to that.
static func acquire(paths: PackedStringArray, what := "") -> void:
	var there: Array = []
	for path in paths:
		if not ModelWarmer.is_held(path) and ResourceLoader.exists(path):
			there.append(path)
	if there.is_empty():
		return
	var began := Time.get_ticks_msec()
	ModelWarmer.prefetch(there)
	for path: String in there:
		await ModelWarmer.acquire(path)
	print("[SpawnAssets] %s: %d files read ahead in %d ms, off the main thread" % [what, there.size(),
		Time.get_ticks_msec() - began])


## Coroutine. All that is made ahead of a console or an arcade cabinet: of_system's files, and a cabinet's cash box and
## panel glow, which are made in code and so are in no file.
static func acquire_system(model_id: String, systemid: String, what: String, fresh := true) -> void:
	await acquire(of_system(model_id, systemid, fresh), what)
	if ArcadeProfiles.is_cabinet_system(SystemIds.canonical(systemid)):
		# Both at once, each on its worker; the second call waits for the first's.
		ArcadePanelGlow.prepare()
		await ArcadeCashBox.prepare()
		await ArcadePanelGlow.prepare()


## Coroutine. A TV cabinet's scene, then the levels its shell builds itself from. `scene` is RetroTV.shell_scene_path's
## answer, "" for the stock set, which has none.
static func acquire_tv(scene: String) -> void:
	if scene.is_empty():
		return
	await acquire([scene], scene.get_file())
	await acquire(tv_levels(scene), scene.get_file() + " levels")


## The model files a cabinet names (its shell's level_paths()), or none. The scene must be in the cache already.
static func tv_levels(scene: String) -> PackedStringArray:
	if not _tv_levels.has(scene):
		var out := PackedStringArray()
		var packed := ModelWarmer.held(scene) as PackedScene
		if packed == null:
			return out
		var shell := packed.instantiate()
		if shell.has_method("level_paths"):
			for path: String in shell.call("level_paths"):
				_add(out, path)
		shell.free()
		_tv_levels[scene] = out
	return _tv_levels[scene]


## A pack was mounted: a cabinet at the same path may name other levels.
static func forget() -> void:
	_tv_levels.clear()


static func _add(out: PackedStringArray, path: String) -> void:
	if not path.is_empty() and not out.has(path):
		out.append(path)
