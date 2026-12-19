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
static func scan(dirs: PackedStringArray) -> Dictionary:
	var by_hash := {}
	var by_stem := {}
	for dir: String in dirs:
		_walk(dir, by_hash, by_stem)
	return {"by_hash": by_hash, "by_stem": by_stem}


static func _walk(dir: String, by_hash: Dictionary, by_stem: Dictionary) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	d.list_dir_begin()
	var name := d.get_next()
	while not name.is_empty():
		if not name.begins_with("."):
			var full := dir.path_join(name)
			if d.current_is_dir():
				_walk(full, by_hash, by_stem)
			else:
				_index_file(full, by_hash, by_stem)
		name = d.get_next()
	d.list_dir_end()


static func _index_file(path: String, by_hash: Dictionary, by_stem: Dictionary) -> void:
	var ext := path.get_extension().to_lower()
	if ROM_EXTENSIONS.has(ext):
		if FileAccess.get_size(path) > MAX_ROM_BYTES:
			return
		var data := FileAccess.get_file_as_bytes(path)
		_add(by_hash, by_stem, data, path, "", path)
	elif ext == "zip":
		var zip := ZIPReader.new()
		if zip.open(path) != OK:
			return
		var seen := 0
		for member: String in zip.get_files():
			if seen >= MAX_ZIP_MEMBERS:
				break
			seen += 1
			if not ROM_EXTENSIONS.has(member.get_extension().to_lower()):
				continue
			var data := zip.read_file(member)
			if data.size() > MAX_ROM_BYTES:
				continue
			_add(by_hash, by_stem, data, path, member, member)
		zip.close()


static func _add(by_hash: Dictionary, by_stem: Dictionary, data: PackedByteArray, path: String, member: String,
		name_for_stem: String) -> void:
	if data.is_empty():
		return
	var sha := digest(data, HashingContext.HASH_SHA256)
	if not by_hash.has(sha):
		by_hash[sha] = {"path": path, "member": member, "sha1": digest(data, HashingContext.HASH_SHA1)}
	var st := stem(name_for_stem)
	if not by_stem.has(st):
		by_stem[st] = path
