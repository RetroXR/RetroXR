## ModUids — the resource UIDs a mounted mod pack carries, made known.
##
## A scene a mod ships names its textures, and anything else it loads, by UID
## first and by path second. The game learns UIDs from res://.godot/uid_cache.bin,
## which a pack may never carry (it would replace the game's own: see
## ModManifest.FORBIDDEN), so every one of a mod's UIDs was unknown and each load
## logged "invalid UID ... using text path instead" before falling back to the
## path. Harmless, but one warning per texture per load, and noise that buried
## real ones.
##
## The pack does carry what the cache would have said: each imported file's
## .import names its UID ([remap] uid), and each script or shader beside its .uid
## file. Read after the pack is mounted and handed to ResourceUID, the UIDs
## resolve and the warnings stop. A UID the game already knows is left alone.
class_name ModUids
extends RefCounted

## Heads the cache file; a new number when what it holds changes shape.
const CACHE_FORMAT := 0x31495552


## Register the UIDs under a mounted mod's own folder, res://mods/<mod_id>/.
## Returns how many were added.
static func register(mod_id: String) -> int:
	return register_dir("res://mods/%s" % mod_id)


## Register the UIDs recorded under `root`: every *.import's [remap] uid for the
## file it imports, and every *.uid for the file it sits beside. Returns how many
## were added.
static func register_dir(root: String) -> int:
	return _add_all(scan_dir(root))


## register() for a boot: what `cache` holds for `mod_id` when it was read from
## this same container (`stamp`), else a walk of the folder, kept in `cache`.
## The walk opens every .import and .uid in the mod: ~3000 files for 57 packs,
## 1.5-2 s of a boot, for an answer that changes only when the pack does.
## Returns whether `cache` was changed.
static func register_cached(mod_id: String, stamp: String, cache: Dictionary) -> bool:
	var root := "res://mods/%s" % mod_id
	var held: Variant = cache.get(mod_id)
	if held is Dictionary and str((held as Dictionary).get("stamp", "")) == stamp \
			and _sound((held as Dictionary).get("uids"), root + "/"):
		_add_all((held as Dictionary)["uids"])
		return false
	var found := scan_dir(root)
	_add_all(found)
	cache[mod_id] = {"stamp": stamp, "uids": found}
	return true


## The cache file as written by write_cache, {} for none or one that is not ours.
static func read_cache(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 8 or f.get_32() != CACHE_FORMAT:
		return {}
	# The length first: get_var on a file cut short logs an error.
	if f.get_32() != f.get_length() - 8:
		return {}
	var data: Variant = bytes_to_var(f.get_buffer(f.get_length() - 8))
	return data if data is Dictionary else {}


static func write_cache(path: String, cache: Dictionary) -> bool:
	var data := var_to_bytes(cache)
	var head := PackedByteArray()
	head.resize(8)
	head.encode_u32(0, CACHE_FORMAT)
	head.encode_u32(4, data.size())
	return AtomicFile.write_bytes(path, head + data, "ModUids")


## Whether `uids` is UID -> path with every path in the mod's own folder.
static func _sound(uids: Variant, prefix: String) -> bool:
	if not (uids is Dictionary):
		return false
	for id: Variant in (uids as Dictionary):
		var to: Variant = (uids as Dictionary)[id]
		if not (id is int) or not (to is String) or not (to as String).begins_with(prefix):
			return false
	return true


## The UIDs recorded under `root`, UID -> the path it names. The first file to
## name a UID keeps it.
static func scan_dir(root: String) -> Dictionary:
	var found := {}
	_scan(root, found)
	return found


static func _scan(root: String, found: Dictionary) -> void:
	var dir := DirAccess.open(root)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while not entry.is_empty():
		var path := root.path_join(entry)
		if dir.current_is_dir():
			if not entry.begins_with("."):
				_scan(path, found)
		elif entry.ends_with(".import"):
			var cfg := ConfigFile.new()
			if cfg.load(path) == OK:
				_note(str(cfg.get_value("remap", "uid", "")), path.trim_suffix(".import"), found)
		elif entry.ends_with(".uid"):
			_note(FileAccess.get_file_as_string(path).strip_edges(), path.trim_suffix(".uid"), found)
		entry = dir.get_next()
	dir.list_dir_end()


static func _note(text: String, resource_path: String, found: Dictionary) -> void:
	if not text.begins_with("uid://"):
		return
	var id := ResourceUID.text_to_id(text)
	if id != ResourceUID.INVALID_ID and not found.has(id):
		found[id] = resource_path


## Make `found` known, leaving a UID the game already has alone. Returns how many
## were added.
static func _add_all(found: Dictionary) -> int:
	var added := 0
	for id: int in found:
		if not ResourceUID.has_id(id):
			ResourceUID.add_id(id, str(found[id]))
			added += 1
	return added
