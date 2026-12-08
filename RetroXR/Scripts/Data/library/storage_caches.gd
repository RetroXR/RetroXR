## StorageCaches — what this device keeps only to save time, how much of it
## there is, and clearing it (OPTIONS > Storage > Caches).
##
## Everything here is made again by itself when it is next wanted; clearing one
## costs time (a page rendered again, a cover fetched again, a shader compiled
## again), never anything the player made. Saves, cards, BIOS, prints and saved
## rooms are the player's and are only ever MEASURED (`space_used`), never here.
##
## Pure files, like StorageCleanup: `measure_all`, `space_used` and `clear` walk
## folders of thousands of files and belong on a worker. What has to be read off
## the live room (the books open in it, a netplay session) is asked on the main
## thread first (`keep_for`, `busy_reason`) and handed in.
class_name StorageCaches
extends RefCounted


## Cache ids, in the order the page shows them.
const NETPLAY := "netplay"
const BOOK_PAGES := "book_pages"
const CORE_TEMP := "core_temp"
const MENU_PICTURES := "menu_pictures"
const MESHES := "meshes"
const KAVITA_COVERS := "kavita_covers"
const KOMGA_COVERS := "komga_covers"
const MOD_PICTURES := "mod_pictures"
const OTHER := "other"
const SHADERS := "shaders"
const LOGS := "logs"

const ORDER: Array[String] = [NETPLAY, BOOK_PAGES, CORE_TEMP, MENU_PICTURES, MESHES,
	KAVITA_COVERS, KOMGA_COVERS, MOD_PICTURES, OTHER, SHADERS, LOGS]

const LABELS := {
	NETPLAY: "Netplay files received",
	BOOK_PAGES: "Rendered book pages",
	CORE_TEMP: "Core copies and partial downloads",
	MENU_PICTURES: "Menu tile pictures",
	MESHES: "Model shape cache",
	KAVITA_COVERS: "Kavita covers",
	KOMGA_COVERS: "Komga covers",
	MOD_PICTURES: "mod.io pictures",
	OTHER: "Achievement badges and patched games",
	SHADERS: "Shader cache",
	LOGS: "Old logs",
}

const EXPLAIN := {
	NETPLAY: "Games, books, videos and music a netplay host sent this device. They are sent again "
		+ "the next time a session needs them.",
	BOOK_PAGES: "Every page of every book read, rendered once so it turns without a wait. Pages are "
		+ "rendered again as they are read. Books open in the room keep theirs.",
	CORE_TEMP: "Each core runs from a copy, deleted when it stops. Copies a crash left behind, and "
		+ "BIOS downloads that never finished. Also cleared each time RetroXR starts.",
	MENU_PICTURES: "The flat picture on each menu tile. Each is made again the next time its tile "
		+ "is on screen. The pictures that come with the game are kept.",
	MESHES: "The shapes of models, kept so they need not be read back from the graphics card. "
		+ "Read again the next time each is used, with a short stutter.",
	KAVITA_COVERS: "Series and book covers from your Kavita server. Fetched again as you browse.",
	KOMGA_COVERS: "Series and book covers from your Komga server. Fetched again as you browse.",
	MOD_PICTURES: "Preview pictures from mod.io. Fetched again when the MODS tab shows them.",
	OTHER: "RetroAchievements badge pictures and the patched copies of Satellaview games. Both are "
		+ "made again when wanted.",
	SHADERS: "Compiled shaders. Everything is compiled again: the next launch is slow and the first "
		+ "minutes stutter. Only worth clearing if something draws wrongly.",
	LOGS: "Log files from earlier runs. The current log is kept.",
}

## A core copy younger than this may be one being started right now: between its
## copy and its load it is a plain file nothing holds open (Core.cpp's sweep
## takes a mutex for the same window, which GDScript cannot share). A start is
## milliseconds; a minute is far past it.
const CORE_COPY_MIN_AGE := 60
## A partial BIOS download younger than this may still be coming in.
const PART_MIN_AGE := 3600
const CORE_EXTENSIONS: Array[String] = ["dll", "so", "dylib"]

## Godot's own folders, under user:// on every platform.
const SHADER_DIR := "user://shader_cache"
const LOG_DIR := "user://logs"
## The log this run is writing (project.godot `file_logging`); older runs are
## the dated copies beside it.
const CURRENT_LOG := "godot.log"
## RASession.BADGE_CACHE_DIR: the RA autoload has no class_name to read it through.
const RA_BADGE_DIR := "user://ra_badges"
const NET_DIR := "user://net_cache"
const PDF_DIR := "user://pdf_cache"


## The libretro temp folder (Wrapper.cpp: `<libretro root>/temp`).
static func core_temp_dir() -> String:
	return CoreDownloadManager.default_core_root().path_join("temp")


## Why `kind` cannot be cleared now, or "". Main thread.
static func busy_reason(kind: String, tree: SceneTree) -> String:
	if kind == NETPLAY and tree != null:
		var net := tree.root.get_node_or_null(^"NetworkManager")
		if net != null and net.has_method("is_active") and bool(net.call("is_active")):
			return "Not during a netplay session"
	return ""


## Folders (absolute) clearing `kind` must leave alone. Main thread: the open
## books are read off the room.
static func keep_for(kind: String, tree: SceneTree) -> PackedStringArray:
	var out := PackedStringArray()
	if kind == BOOK_PAGES and tree != null:
		for n: Node in tree.root.find_children("*", "RigidBody3D", true, false):
			if n is PDFBook:
				var dir := (n as PDFBook).page_cache_dir()
				if not dir.is_empty():
					out.append(ProjectSettings.globalize_path(dir))
	return out


## {kind: {bytes, files}} for every cache. Worker.
static func measure_all() -> Dictionary:
	var out := {}
	var now := int(Time.get_unix_time_from_system())
	for kind: String in ORDER:
		var bytes := 0
		var files := 0
		# Measured as what a press would take: a core copy just made, the log
		# being written, is in use (_clearable) and not offered.
		for path: String in _files_of(kind):
			if _clearable(kind, path, now, PackedStringArray()):
				bytes += _size_of(path)
				files += 1
		out[kind] = {"bytes": bytes, "files": files}
	return out


## Delete what `kind` holds, but nothing under `keep`. Worker.
## Returns {removed, freed, failed, kept}.
static func clear(kind: String, keep: PackedStringArray = PackedStringArray()) -> Dictionary:
	var res := {"removed": 0, "freed": 0, "failed": 0, "kept": 0}
	var now := int(Time.get_unix_time_from_system())
	for path: String in _files_of(kind):
		if not _clearable(kind, path, now, keep):
			res["kept"] = int(res["kept"]) + 1
			continue
		var size := _size_of(path)
		# On Windows a file still open (a running core's copy, the log) refuses;
		# that is the guard working, counted and left.
		if DirAccess.remove_absolute(path) == OK:
			res["removed"] = int(res["removed"]) + 1
			res["freed"] = int(res["freed"]) + size
		else:
			res["failed"] = int(res["failed"]) + 1
	# Folders a book or a received file had: the root stays for its owner to write into.
	if kind == BOOK_PAGES or kind == NETPLAY:
		var root := ProjectSettings.globalize_path(PDF_DIR if kind == BOOK_PAGES else NET_DIR)
		_prune_empty(root, false)
	print("[Storage] cleared %s: %d files, %s%s%s" % [kind, int(res["removed"]), ByteSize.human(int(res["freed"])),
		"" if int(res["kept"]) == 0 else ", %d kept (in use)" % int(res["kept"]),
		"" if int(res["failed"]) == 0 else ", %d would not delete" % int(res["failed"])])
	return res


## Every core copy in the temp folder, whatever its age: at launch no core of
## this process has started, so none can be in its copy-to-load window. A copy
## another RetroXR still runs is held open on Windows and refuses; on Linux and
## Android it is unlinked under the mapping, which keeps it. Core.cpp sweeps the
## same files at every core start, so this only gives the space back sooner, for
## a player who quits after a crash and never starts a core again. Main thread,
## before the room: a folder of a few files.
static func sweep_core_copies_at_launch() -> void:
	var dir := ProjectSettings.globalize_path(core_temp_dir())
	if not DirAccess.dir_exists_absolute(dir):
		return
	var gone := 0
	var freed := 0
	var refused := 0
	for f: String in DirAccess.get_files_at(dir):
		if not CORE_EXTENSIONS.has(f.get_extension().to_lower()):
			continue
		var path := dir.path_join(f)
		var size := _size_of(path)
		if DirAccess.remove_absolute(path) == OK:
			gone += 1
			freed += size
		else:
			refused += 1
	if gone > 0 or refused > 0:
		print("[Storage] launch: %d leftover core cop%s deleted (%s)%s" % [gone, "y" if gone == 1 else "ies",
			ByteSize.human(freed), "" if refused == 0 else ", %d in use by another RetroXR" % refused])


## Bytes the player's own data and the big caches take, for the Space used
## list: [[label, bytes], ...]. Worker; walks every system's media folder, the
## long part (minutes for a big library on a Quest's shared storage). `say`, if
## given, is called with (what, parts done, parts) before each part, on this
## thread.
static func space_used(say := Callable()) -> Array:
	var lib := CoreDownloadManager.default_core_root()
	var roms := ProjectSettings.globalize_path(RomLibrary.default_roms_root())
	var systems := DirAccess.get_directories_at(roms) if DirAccess.dir_exists_absolute(roms) else PackedStringArray()
	var parts := 6 + systems.size()
	var at := [0]
	var step := func(what: String) -> void:
		if say.is_valid():
			say.call(what, at[0], parts)
		at[0] += 1
	step.call("Cores")
	var cores := _dir_bytes(lib.path_join("cores"))
	step.call("BIOS and system files")
	var bios := _dir_bytes(lib.path_join("system"))
	step.call("Saves and memory cards")
	var saves := _dir_bytes(lib.path_join("save"))
	step.call("Save states")
	var states := _dir_bytes(StatePaths.states_root())
	var media := 0
	for sys: String in systems:
		step.call("Scraped art and videos: %s" % sys)
		media += _dir_bytes(roms.path_join(sys).path_join("media"))
	step.call("Kavita and Komga books")
	var servers := KavitaCache.usage_bytes(false) + KavitaCache.usage_bytes(false, KomgaConfig.CACHE_ROOT)
	step.call("Game Boy prints")
	var prints := _dir_bytes(DataPaths.media_root(GbPrinter.PRINTS_DIR))
	return [
		["Cores", cores],
		["BIOS and system files", bios],
		["Saves and memory cards", saves],
		["Save states", states],
		["Scraped art and videos", media],
		["Kavita and Komga books", servers],
		["Game Boy prints", prints],
	]


# ── What each cache is ───────────────────────────────────────────────────────

## Absolute paths of every file `kind` holds.
static func _files_of(kind: String) -> PackedStringArray:
	var out := PackedStringArray()
	match kind:
		NETPLAY:
			_walk(NET_DIR, out)
		BOOK_PAGES:
			_walk(PDF_DIR, out)
		CORE_TEMP:
			var dir := ProjectSettings.globalize_path(core_temp_dir())
			for f: String in _files_at(dir):
				var ext := f.get_extension().to_lower()
				if CORE_EXTENSIONS.has(ext) or ext == "part":
					out.append(dir.path_join(f))
		MENU_PICTURES:
			# The pictures alone: twins/ is the 3D tiles' own row above.
			var dir := ProjectSettings.globalize_path(MenuThumbBaker.DIR)
			for f: String in _files_at(dir):
				if f.get_extension() == "png":
					out.append(dir.path_join(f))
		MESHES:
			_walk(MeshArraysCache.cache_dir, out)
		KAVITA_COVERS:
			_walk_covers(KavitaCache.ROOT, out)
		KOMGA_COVERS:
			_walk_covers(KomgaConfig.CACHE_ROOT, out)
		MOD_PICTURES:
			_walk(ModArtCache.CACHE_DIR, out)
		OTHER:
			_walk(RA_BADGE_DIR, out)
			_walk(BsPatch.CACHE_DIR, out)
		SHADERS:
			_walk(SHADER_DIR, out)
		LOGS:
			_walk(LOG_DIR, out)
	return out


static func _clearable(kind: String, path: String, now: int, keep: PackedStringArray) -> bool:
	for k: String in keep:
		if path.begins_with(k + "/") or path == k:
			return false
	match kind:
		CORE_TEMP:
			var age := now - int(FileAccess.get_modified_time(path))
			if path.get_extension().to_lower() == "part":
				return age >= PART_MIN_AGE
			return age >= CORE_COPY_MIN_AGE
		LOGS:
			return path.get_file() != CURRENT_LOG
	return true


## Set to end every walk early (the view measuring went away): what is found
## after it is not wanted, and a walk of a big library takes minutes.
static var stop_walks := false


## Every cover of every server's folder under `root` (KavitaCache's layout).
static func _walk_covers(root_path: String, out: PackedStringArray) -> void:
	var root := ProjectSettings.globalize_path(root_path)
	if DirAccess.dir_exists_absolute(root):
		for sub: String in DirAccess.get_directories_at(root):
			_walk(root.path_join(sub).path_join(KavitaCache.COVERS_DIR), out)


static func _walk(dir: String, out: PackedStringArray) -> void:
	if stop_walks:
		return
	var abs_dir := ProjectSettings.globalize_path(dir)
	if not DirAccess.dir_exists_absolute(abs_dir):
		return
	for f: String in DirAccess.get_files_at(abs_dir):
		out.append(abs_dir.path_join(f))
	for sub: String in DirAccess.get_directories_at(abs_dir):
		_walk(abs_dir.path_join(sub), out)


static func _files_at(dir: String) -> PackedStringArray:
	return DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray()


static func _dir_bytes(dir: String) -> int:
	var files := PackedStringArray()
	_walk(dir, files)
	var total := 0
	for f: String in files:
		total += _size_of(f)
	return total


## Remove empty folders under `dir`, and `dir` itself only if `self_too`.
static func _prune_empty(dir: String, self_too: bool) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_prune_empty(dir.path_join(sub), true)
	if self_too and DirAccess.get_files_at(dir).is_empty() and DirAccess.get_directories_at(dir).is_empty():
		DirAccess.remove_absolute(dir)


## The static size, never an open: opening each file cost 16 ms a file on
## Windows (5264 mesh files, 84 s), this 0.2 ms (1.1 s).
static func _size_of(path: String) -> int:
	return maxi(FileAccess.get_size(path), 0)
