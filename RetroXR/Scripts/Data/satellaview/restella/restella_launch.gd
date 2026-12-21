## ReStellaLaunch -- the path a core is handed for an MSU-1 pack whose ROM is not named as the pack names it, the port
## of the Go client's `resolve.Launchable`.
##
## Snes9x finds a pack's music as `<rom name>.msu` and `<rom name>-<n>.pcm` beside the ROM it was handed. A ROM the
## player renamed, or one inside a ZIP, has the right content (it is VERIFIED by hash) but no tracks under its name, so
## it would play silent. For such a ROM a folder is made under the cache, `user://restella/msu/<sha256[:16]>-<key>`
## (key = the good companions' names: a track that failed its check is simply not in it), holding the ROM under the
## pack's name and every good companion linked under the names the pack uses, and the core boots that.
##
## Links, never copies of the tracks: they are gigabytes and the disk may be full. Godot has no hardlink API, so a
## companion is a SYMLINK (DirAccess.create_link); the ROM is a symlink too, or, from a ZIP, the member written out
## (at most 16 MiB). Where symlinks cannot be made (Android, a Windows account without the right), the tree is not
## built: the ROM alone -- small -- is copied BESIDE its tracks under the pack's name ("beside"), unless a file of
## that name is already there and is not this ROM. With a Bad track a beside copy would play it, so then the ROM
## boots as it is (silent, the bad track never handed over). The player's own files are never modified or moved.
class_name ReStellaLaunch
extends RefCounted

const CACHE_DIR := "user://restella/msu"


## What to boot for programme `manifest` whose ROM ReStellaStatus.check_rom found as `r`.
## `cache_root`: where trees go (CACHE_DIR, globalized). `link`: func(src, dst) -> Error, a symlink (tests inject a
## failing one to take the no-symlink path); invalid = DirAccess.create_link.
## Returns {"mode": "as_is" | "tree" | "beside", "path": what the core gets ("" with as_is: boot the ROM unchanged),
## "error": String (why a tree was wanted but not made)}.
static func launchable(r: Dictionary, cache_root: String, link: Callable = Callable()) -> Dictionary:
	var out := {"mode": "as_is", "path": "", "error": ""}
	var files: Array = r.get("files", [])
	if files.is_empty() or int((files[0] as Dictionary).get("state", -1)) == ReStellaStatus.State.MISSING \
			or int((files[0] as Dictionary).get("origin", -1)) != ReStellaStatus.Origin.LOCAL:
		return out
	var hit: Dictionary = files[0]
	var rom_name := ReStellaPack.safe_name(str(r.get("rom_name", "")))
	var comps: Array = r.get("companions", [])
	var bad: Array = r.get("audio_bad", [])
	var member := str(hit.get("member", ""))
	var src := str(hit.get("path", ""))
	var in_place := member.is_empty() and src.get_file() == rom_name and bad.is_empty()
	if str(r.get("rom_name", "")).is_empty() or (comps.is_empty() and bad.is_empty()) or in_place:
		return out
	if not link.is_valid():
		link = func(from: String, to: String) -> Error:
			var d := DirAccess.open(to.get_base_dir())
			return d.create_link(from, to) if d != null else ERR_CANT_OPEN
	var key := HashingContext.new()
	key.start(HashingContext.HASH_SHA256)
	for c: Dictionary in comps:
		key.update((str(c.get("name", "")) + "\u0000").to_utf8_buffer())
	var dir := cache_root.path_join("%s-%s" % [str(hit.get("sha256", "")).left(16), key.finish().hex_encode().left(12)])
	if DirAccess.make_dir_recursive_absolute(dir) != OK and not DirAccess.dir_exists_absolute(dir):
		out["error"] = "cannot make %s" % dir
		return out
	var rom_dst := dir.path_join(rom_name)
	var err := ""
	if member.is_empty():
		err = _link(link, src, rom_dst)
	else:
		err = _write_member(src, member, rom_dst)
	for c: Dictionary in comps:
		if not err.is_empty():
			break
		err = _link(link, str(c.get("path", "")), dir.path_join(ReStellaPack.safe_name(str(c.get("name", "")))))
	if err.is_empty():
		out["mode"] = "tree"
		out["path"] = rom_dst
		return out
	# No symlinks here: the ROM goes beside its tracks under the pack's name, if that is safe.
	if not bad.is_empty() or comps.is_empty():
		out["error"] = "%s; a bad MSU-1 track would be played from beside the ROM: booting it as it is" % err
		return out
	var beside := str((comps[0] as Dictionary).get("path", "")).get_base_dir().path_join(rom_name)
	var want := str(hit.get("sha256", ""))
	if FileAccess.file_exists(beside):
		if ReStellaLocal.digest(FileAccess.get_file_as_bytes(beside), HashingContext.HASH_SHA256) == want:
			return {"mode": "beside", "path": beside, "error": ""}
		out["error"] = "%s; %s is another file: booting the ROM as it is" % [err, beside]
		return out
	var copy_err := _write_member(src, member, beside) if not member.is_empty() else _copy(src, beside)
	if not copy_err.is_empty():
		out["error"] = "%s; %s" % [err, copy_err]
		return out
	return {"mode": "beside", "path": beside, "error": ""}


## The same, from a ROM path alone: `rom_path` (the cartridge's file, a ROM or a ZIP) hashed through `memo` (a
## ReStellaLocal.scan memo, one file read at most), matched against the catalog `items` that are MSU-1 packs, with the
## companions' states from `companion_memo`. {"mode": "as_is", ...} when it is no pack's ROM.
static func for_rom(rom_path: String, items: Array, memo: Dictionary, companion_memo: Dictionary, cache_root: String,
		link: Callable = Callable()) -> Dictionary:
	var none := {"mode": "as_is", "path": "", "error": ""}
	var packs: Array[Dictionary] = []
	for m: Variant in items:
		if not m is Dictionary:
			continue
		var fl: Array = (m as Dictionary).get("files", [])
		if fl.any(func(f: Variant) -> bool: return f is Dictionary and ReStellaStatus.is_companion(f as Dictionary)):
			packs.append(m as Dictionary)
	if packs.is_empty() or rom_path.is_empty() or not FileAccess.file_exists(rom_path):
		return none
	var local := ReStellaLocal.scan(PackedStringArray(), memo, PackedStringArray([rom_path]))
	for m: Dictionary in packs:
		var r := ReStellaStatus.check_rom(m, local, {}, companion_memo)
		if int(r["state"]) == ReStellaStatus.State.VERIFIED and not (r["files"] as Array).is_empty() \
				and str((r["files"][0] as Dictionary).get("path", "")) == rom_path:
			return launchable(r, cache_root, link)
	return none


## `dst` made a link to `src`; one already there (a link or a file of an earlier boot) is kept. "" or why not.
static func _link(link: Callable, src: String, dst: String) -> String:
	# A link left dangling (its file moved away since) is made again; anything else already there is kept.
	if _is_link(dst) and not FileAccess.file_exists(dst):
		DirAccess.remove_absolute(dst)
	elif FileAccess.file_exists(dst) or DirAccess.dir_exists_absolute(dst):
		return ""
	var e: Error = link.call(src, dst)
	return "" if e == OK else "cannot link %s (%s)" % [dst.get_file(), error_string(e)]


static func _is_link(path: String) -> bool:
	var d := DirAccess.open(path.get_base_dir())
	return d != null and d.is_link(path.get_file())


## The ZIP member written out at `dst` (bounded like a scan: 16 MiB), via a .part then renamed.
static func _write_member(zip_path: String, member: String, dst: String) -> String:
	if FileAccess.file_exists(dst):
		return ""
	var z := ZIPReader.new()
	if z.open(zip_path) != OK:
		return "cannot open %s" % zip_path.get_file()
	var data := z.read_file(member)
	z.close()
	if data.is_empty() or data.size() > ReStellaPack.MAX_ROM:
		return "cannot read %s from %s" % [member, zip_path.get_file()]
	return _store(data, dst)


static func _copy(src: String, dst: String) -> String:
	if FileAccess.get_size(src) > ReStellaPack.MAX_ROM:
		return "%s is too big to copy" % src.get_file()
	return _store(FileAccess.get_file_as_bytes(src), dst)


static func _store(data: PackedByteArray, dst: String) -> String:
	var part := dst + ".part"
	var f := FileAccess.open(part, FileAccess.WRITE)
	if f == null:
		return "cannot write %s" % part
	f.store_buffer(data)
	f.close()
	if DirAccess.rename_absolute(part, dst) != OK:
		DirAccess.remove_absolute(part)
		return "cannot write %s" % dst
	return ""
