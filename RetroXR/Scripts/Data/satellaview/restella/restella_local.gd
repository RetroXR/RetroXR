## ReStellaLocal -- finds a station programme among the player's own files, by CONTENT.
##
## reStella View describes a programme by hashes (SHA-256 of the ROM with a 512-byte copier header stripped), never by
## file name, so a renamed dump, a headered dump or a ZIP all match. Everything here is local; nothing about the
## player's files leaves the machine.
class_name ReStellaLocal
extends RefCounted

const ROM_EXTENSIONS: PackedStringArray = ["sfc", "smc", "swc", "fig", "bs", "bsx", "st"]
## Same caps as the standalone client: a dump is at most 16 MiB, a ZIP is read for at most 64 members.
const MAX_ROM_BYTES := 16 * 1024 * 1024
const MAX_ZIP_MEMBERS := 64


## A ROM's bytes with the 512-byte copier header (size % 1024 == 512) removed.
static func normalize(data: PackedByteArray) -> PackedByteArray:
	if data.size() % 1024 == 512:
		return data.slice(512)
	return data


static func digest(data: PackedByteArray, algorithm: HashingContext.HashType) -> String:
	var ctx := HashingContext.new()
	ctx.start(algorithm)
	ctx.update(normalize(data))
	return ctx.finish().hex_encode()


static func stem(file_name: String) -> String:
	return file_name.get_file().get_basename().to_lower().strip_edges()


## {"by_hash": {sha256: {"path", "member", "sha1"}}, "by_stem": {stem: path}} over `dirs`, recursively.
## `by_stem` is what lets a FOUND-but-different file be told apart from a MISSING one.
##
## `memo` is optional: {path: {"size", "mtime", "hashes": [{sha256, sha1, member, name}]}}, read and REWRITTEN in place.
## A file whose size and mtime are the memo's is not read again, so a second scan of a 190-ROM folder costs a
## directory walk instead of 190 MB of hashing (the service keeps the memo in user://restella/hashes.json).
##
## `files` are single files read as well (not their folders): the games that run by themselves a schedule names, looked
## for by NAME in the console's own ROM folder, so a Super Famicom library of hundreds of games is not hashed for them.
static func scan(dirs: PackedStringArray, memo: Variant = null, files: PackedStringArray = PackedStringArray()) -> Dictionary:
	var by_hash := {}
	var by_stem := {}
	var seen := {}
	for dir: String in dirs:
		if not DirAccess.dir_exists_absolute(dir):
			# The folder is not there right now (an external drive not mounted yet, a share timing out; Go c47aeb0):
			# keep what the memo found in it last time instead of forgetting every ROM in it, which emptied the town.
			if memo is Dictionary:
				var prefix := dir.simplify_path().trim_suffix("/") + "/"
				for p: String in (memo as Dictionary).keys():
					if p.begins_with(prefix) and (memo as Dictionary)[p] is Dictionary:
						seen[p] = true
						_add_hits(p, ((memo as Dictionary)[p] as Dictionary).get("hashes", []), by_hash, by_stem)
			continue
		_walk(dir, by_hash, by_stem, memo, seen)
	for path: String in files:
		if not seen.has(path) and FileAccess.file_exists(path):
			_index_file(path, by_hash, by_stem, memo, seen)
	if memo is Dictionary:
		for p: String in (memo as Dictionary).keys():
			if not seen.has(p):
				(memo as Dictionary).erase(p)
	return {"by_hash": by_hash, "by_stem": by_stem}


static func _walk(dir: String, by_hash: Dictionary, by_stem: Dictionary, memo: Variant, seen: Dictionary) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	d.list_dir_begin()
	var name := d.get_next()
	while not name.is_empty():
		if not name.begins_with("."):
			var full := dir.path_join(name)
			if d.current_is_dir():
				_walk(full, by_hash, by_stem, memo, seen)
			else:
				_index_file(full, by_hash, by_stem, memo, seen)
		name = d.get_next()
	d.list_dir_end()


static func _index_file(path: String, by_hash: Dictionary, by_stem: Dictionary, memo: Variant, seen: Dictionary) -> void:
	var ext := path.get_extension().to_lower()
	if not ROM_EXTENSIONS.has(ext) and ext != "zip":
		return
	seen[path] = true
	var size := FileAccess.get_size(path)
	var mtime := FileAccess.get_modified_time(path)
	var hashes: Array = []
	var kept: Dictionary = (memo as Dictionary).get(path, {}) if memo is Dictionary else {}
	if not kept.is_empty() and int(kept.get("size", -1)) == size and int(kept.get("mtime", -1)) == mtime:
		hashes = kept.get("hashes", [])
	else:
		hashes = _hash_file(path, ext, size)
		if memo is Dictionary:
			(memo as Dictionary)[path] = {"size": size, "mtime": mtime, "hashes": hashes}
	_add_hits(path, hashes, by_hash, by_stem)


## Index the hashes of one file (`_hash_file`'s entries) by SHA-256 and by name stem; the first file found wins.
static func _add_hits(path: String, hashes: Variant, by_hash: Dictionary, by_stem: Dictionary) -> void:
	if not hashes is Array:
		return
	for h: Variant in hashes:
		if not h is Dictionary:
			continue
		var hd: Dictionary = h
		var sha := str(hd.get("sha256", ""))
		if not sha.is_empty() and not by_hash.has(sha):
			by_hash[sha] = {"path": path, "member": str(hd.get("member", "")), "sha1": str(hd.get("sha1", ""))}
		var st := stem(str(hd.get("name", path)))
		if not by_stem.has(st):
			by_stem[st] = path


## [{sha256, sha1, member, name}] for one file: one entry for a ROM, one per ROM member for a ZIP.
static func _hash_file(path: String, ext: String, size: int) -> Array:
	var out: Array = []
	if ext != "zip":
		if size <= MAX_ROM_BYTES:
			_add(out, FileAccess.get_file_as_bytes(path), "", path)
		return out
	var zip := ZIPReader.new()
	if zip.open(path) != OK:
		return out
	var n := 0
	for member: String in zip.get_files():
		if n >= MAX_ZIP_MEMBERS:
			break
		n += 1
		if not ROM_EXTENSIONS.has(member.get_extension().to_lower()):
			continue
		var data := zip.read_file(member)
		if data.size() <= MAX_ROM_BYTES:
			_add(out, data, member, member)
	zip.close()
	return out


static func _add(out: Array, data: PackedByteArray, member: String, name: String) -> void:
	if data.is_empty():
		return
	out.append({"sha256": digest(data, HashingContext.HASH_SHA256), "sha1": digest(data, HashingContext.HASH_SHA1),
		"member": member, "name": name})
