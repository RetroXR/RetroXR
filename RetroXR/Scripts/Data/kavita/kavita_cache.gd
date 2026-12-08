## KavitaCache: the books downloaded from Kavita, kept under a size budget.
##
## Each server and key has its own folder (user://kavita_cache/<md5>/), and in it
## a `used.json` of when each book was last downloaded or opened. Over the budget,
## the least recently used go first. A book open in the room is never removed,
## nor the one just fetched, and only files in that folder are ever touched.
##
## The covers the Books tab fetched (KavitaArtCache, `covers/` inside the same
## folder) count against the same budget and go FIRST, oldest first: one is a
## few KB fetched again in a moment, a book is a download the player asked for.
## They were neither counted nor removed, so browsing a big server grew a folder
## no budget saw (2026-12-06).
class_name KavitaCache
extends RefCounted


const ROOT := "user://kavita_cache"
const USED_FILE := "used.json"
## Covers, in a server's folder (KavitaArtCache writes them).
const COVERS_DIR := "covers"


static func dir_for(config: KavitaConfig) -> String:
	return ROOT.path_join((config.base_url + "\n" + config.auth_key).md5_text())


## Every book file open in the room right now, which the budget never removes.
## Here and not on a browser: OPTIONS asks it too, and must not need a Books tab.
static func open_book_paths(any: Node) -> PackedStringArray:
	var out := PackedStringArray()
	if any == null or not any.is_inside_tree():
		return out
	for n: Node in any.get_tree().root.find_children("*", "RigidBody3D", true, false):
		if n is PDFBook:
			out.append(str((n as PDFBook).pdf_path))
	return out


## Mark a book as just used, so it is the last to go.
static func touch(path: String) -> void:
	var dir := path.get_base_dir()
	var used := _read_used(dir)
	used[path.get_file()] = Time.get_unix_time_from_system()
	JsonStore.write_dict(dir.path_join(USED_FILE), used, "KavitaCache")


## Bytes the downloaded books and their covers take, over every server's folder;
## the books alone with `with_covers` false (OPTIONS > Storage lists the covers
## as a cache of their own). `root` is Komga's folder (KomgaConfig.CACHE_ROOT)
## for Komga's own count: the rules are the same, the folders are not shared.
static func usage_bytes(with_covers := true, root := ROOT) -> int:
	var total := 0
	# A server never browsed has no folder yet: nothing to count, and no error to log.
	if not DirAccess.dir_exists_absolute(root):
		return 0
	for sub: String in DirAccess.get_directories_at(root):
		var dir := root.path_join(sub)
		for f: String in _books_in(dir):
			total += _size_of(dir.path_join(f))
		if not with_covers:
			continue
		for f: String in _covers_in(dir):
			total += _size_of(dir.path_join(COVERS_DIR).path_join(f))
	return total


## Remove the least recently used books in `dir` until it fits `budget_bytes`.
## `keep` are file paths never removed (open books, the one just fetched).
## Returns how many went.
static func evict(dir: String, budget_bytes: int, keep: PackedStringArray) -> int:
	var books := _books_in(dir)
	var used := _read_used(dir)
	var covers := _covers_in(dir)
	var total := 0
	for f: String in books:
		total += _size_of(dir.path_join(f))
	for f: String in covers:
		total += _size_of(dir.path_join(COVERS_DIR).path_join(f))
	if total <= budget_bytes:
		return 0
	var removed := 0
	# Covers first, the oldest written first.
	var cover_dir := dir.path_join(COVERS_DIR)
	var dated: Array = []
	for f: String in covers:
		dated.append([FileAccess.get_modified_time(cover_dir.path_join(f)), f])
	dated.sort()
	var covers_gone := 0
	var covers_freed := 0
	for pair: Array in dated:
		if total <= budget_bytes:
			break
		var path := cover_dir.path_join(str(pair[1]))
		var size := _size_of(path)
		if DirAccess.remove_absolute(path) == OK:
			total -= size
			covers_gone += 1
			covers_freed += size
	if covers_gone > 0:
		removed += covers_gone
		print("[KavitaCache] removed %d covers (%s), oldest first" % [covers_gone, ByteSize.human(covers_freed)])
	if total <= budget_bytes:
		return removed
	# Oldest first; a book with no record (from before the record) counts as oldest.
	books.sort_custom(func(a: String, b: String) -> bool:
		return float(used.get(a, 0.0)) < float(used.get(b, 0.0)))
	for f: String in books:
		if total <= budget_bytes:
			break
		var path := dir.path_join(f)
		if keep.has(path) or keep.has(ProjectSettings.globalize_path(path)):
			continue
		var size := _size_of(path)
		if DirAccess.remove_absolute(path) == OK:
			total -= size
			removed += 1
			used.erase(f)
			print("[KavitaCache] removed %s (%s), least recently used" % [f, ByteSize.human(size)])
	JsonStore.write_dict(dir.path_join(USED_FILE), used, "KavitaCache")
	if total > budget_bytes:
		print("[KavitaCache] still %s over the budget: the rest are open in the room" % ByteSize.human(total - budget_bytes))
	return removed


## Every book file in the folder: not the record, not a partial download.
static func _books_in(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f: String in DirAccess.get_files_at(dir):
		if f == USED_FILE or f.ends_with(".part") or f.ends_with(".page") or f.ends_with(".tmp"):
			continue
		out.append(f)
	return out


## Every finished cover in the folder: not a download in flight.
static func _covers_in(dir: String) -> Array[String]:
	var out: Array[String] = []
	var covers := dir.path_join(COVERS_DIR)
	if not DirAccess.dir_exists_absolute(covers):
		return out
	for f: String in DirAccess.get_files_at(covers):
		if not f.ends_with(".part") and not f.ends_with(".tmp"):
			out.append(f)
	return out


static func _read_used(dir: String) -> Dictionary:
	return JsonStore.read_dict(dir.path_join(USED_FILE), "KavitaCache")


static func _size_of(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_length() if f else 0
