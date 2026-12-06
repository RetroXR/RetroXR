## storage_caches_tests — OPTIONS > Storage's CACHES rows (StorageCaches).
##
##   rows/     every cache has a name and an explanation, and measuring lists each
##   inuse/    what a press leaves: a core copy that may be starting, a partial
##             download that may still be coming, the log being written, the pages
##             of a book open in the room
##   prune/    clearing leaves no empty folders under a cache, but keeps its root
##   busy/     the netplay files are not cleared in a session
##
## Nothing here clears a real cache: the rules are asked of paths in a scratch
## folder, and `measure_all` only reads.
extends "res://Tests/test_suite.gd"


const SCRATCH := "user://__storage_caches_test"


func _ready() -> void:
	suite_tag = "storage_caches"
	_rows()
	_in_use()
	_prune()
	_busy()
	_finish()


func _rows() -> void:
	for kind: String in StorageCaches.ORDER:
		_ok(StorageCaches.LABELS.has(kind) and not str(StorageCaches.LABELS[kind]).is_empty(), "rows/ %s has a name" % kind)
		_ok(StorageCaches.EXPLAIN.has(kind) and not str(StorageCaches.EXPLAIN[kind]).is_empty(), "rows/ %s says what it is" % kind)
	var sizes := StorageCaches.measure_all()
	_eq(sizes.size(), StorageCaches.ORDER.size(), "rows/ measuring gives every cache a figure")
	for kind: String in StorageCaches.ORDER:
		var c: Dictionary = sizes.get(kind, {})
		_ok(c.has("bytes") and c.has("files") and int(c["bytes"]) >= 0, "rows/ %s measured" % kind)
	var used := StorageCaches.space_used()
	_ok(used.size() >= 6, "rows/ space used lists the player's data", str(used))


func _in_use() -> void:
	var now := int(Time.get_unix_time_from_system())
	var temp := ProjectSettings.globalize_path(StorageCaches.core_temp_dir())
	# _clearable asks the file's own age; a file that is not there is 0 (1970),
	# so "now" is moved instead of the file: a just-made copy is one dated `now`.
	var copy := _make(SCRATCH.path_join("mupen64plus_next_libretro0123456789.dll"))
	var mtime := int(FileAccess.get_modified_time(copy))
	_ok(not StorageCaches._clearable(StorageCaches.CORE_TEMP, copy, mtime + 5, PackedStringArray()),
		"inuse/ a core copy seconds old may be starting: kept")
	_ok(StorageCaches._clearable(StorageCaches.CORE_TEMP, copy, mtime + StorageCaches.CORE_COPY_MIN_AGE, PackedStringArray()),
		"inuse/ a core copy a minute old is a leftover")
	var part := _make(SCRATCH.path_join("ps2_bios.part"))
	mtime = int(FileAccess.get_modified_time(part))
	_ok(not StorageCaches._clearable(StorageCaches.CORE_TEMP, part, mtime + 600, PackedStringArray()),
		"inuse/ a BIOS download ten minutes old may still be coming")
	_ok(StorageCaches._clearable(StorageCaches.CORE_TEMP, part, mtime + StorageCaches.PART_MIN_AGE, PackedStringArray()),
		"inuse/ one an hour old is abandoned")
	_ok(not StorageCaches._clearable(StorageCaches.LOGS, "C:/x/logs/" + StorageCaches.CURRENT_LOG, now, PackedStringArray()),
		"inuse/ the log being written is kept")
	_ok(StorageCaches._clearable(StorageCaches.LOGS, "C:/x/logs/godot2026-12-01T10.00.00.log", now, PackedStringArray()),
		"inuse/ an older run's log goes")
	var book := ProjectSettings.globalize_path("user://pdf_cache/abc123")
	var keep := PackedStringArray([book])
	_ok(not StorageCaches._clearable(StorageCaches.BOOK_PAGES, book + "/page_0003.png", now, keep),
		"inuse/ a book open in the room keeps its pages")
	_ok(StorageCaches._clearable(StorageCaches.BOOK_PAGES, book + "x/page_0003.png", now, keep),
		"inuse/ a folder that only starts with the same name is not kept")
	_ok(StorageCaches._clearable(StorageCaches.BOOK_PAGES, ProjectSettings.globalize_path("user://pdf_cache/other/p.png"), now, keep),
		"inuse/ a closed book's pages go")
	# The temp folder's own files are listed by extension: a no-disc image is reused, never offered.
	_ok(temp.ends_with("/temp"), "inuse/ the core temp folder is libretro's temp", temp)
	_clean()


func _prune() -> void:
	var root := ProjectSettings.globalize_path(SCRATCH)
	DirAccess.make_dir_recursive_absolute(root.path_join("a/b"))
	DirAccess.make_dir_recursive_absolute(root.path_join("c"))
	_make(SCRATCH.path_join("c/keep.png"))
	StorageCaches._prune_empty(root, false)
	_ok(not DirAccess.dir_exists_absolute(root.path_join("a")), "prune/ an emptied book folder is removed")
	_ok(DirAccess.dir_exists_absolute(root.path_join("c")), "prune/ a folder with a file stays")
	_ok(DirAccess.dir_exists_absolute(root), "prune/ the cache's root stays for its owner to write into")
	var files := PackedStringArray()
	StorageCaches._walk(SCRATCH, files)
	_eq(files.size(), 1, "prune/ walking finds the file in a sub-folder")
	_clean()


func _busy() -> void:
	var net := get_tree().root.get_node_or_null(^"NetworkManager")
	_ok(net != null, "busy/ NetworkManager is there to ask")
	if net != null:
		var was: bool = net.get("_active")
		net.set("_active", true)
		_ok(not StorageCaches.busy_reason(StorageCaches.NETPLAY, get_tree()).is_empty(),
			"busy/ netplay files are not cleared in a session")
		net.set("_active", false)
		_ok(StorageCaches.busy_reason(StorageCaches.NETPLAY, get_tree()).is_empty(), "busy/ and are out of one")
		net.set("_active", was)
	_ok(StorageCaches.busy_reason(StorageCaches.BOOK_PAGES, get_tree()).is_empty(), "busy/ book pages are never busy (open ones are kept)")


func _make(path: String) -> String:
	var abs_path := ProjectSettings.globalize_path(path)
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	f.store_string("x")
	f.close()
	return abs_path


func _clean() -> void:
	var root := ProjectSettings.globalize_path(SCRATCH)
	var files := PackedStringArray()
	StorageCaches._walk(SCRATCH, files)
	for f: String in files:
		DirAccess.remove_absolute(f)
	StorageCaches._prune_empty(root, true)
