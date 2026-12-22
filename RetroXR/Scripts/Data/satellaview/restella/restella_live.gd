## ReStellaLive -- replaces the broadcast of a running BS-X town without a reset.
##
## Port of client/internal/livetown of reStella View (5e52cb9, 8dbe1e9, d0b8b81). Evidence (Go client/cmd/liveswap with
## the real BIOS and the RetroXR snes9x core): the core opens BSX<LCI>-<n>.bin by path every time the BIOS asks for a
## channel, never caching a file, and the BIOS reads the directory again whenever the player walks back into the town
## (leaving the home menu). It takes the new list only when the directory revision (export_id) differs from the one
## it holds. Inside the home menu the list is not refreshed until the player goes out and back in.
##
## So an update is: build the next generation in a staging folder (`<dir>.next`) with the next revision, then swap it
## in place of the folder the core reads (the folder name stays: the core keeps the path it was loaded from), so the
## core never sees files of two generations. Godot has no atomic folder exchange (Go uses RENAME_EXCHANGE on Linux),
## so this is Go's portable `renameSwap`: the old folder aside, the new one in, the old one back if that fails;
## between the two renames the folder is missing for an instant, and the core then finds no file (the BIOS retries),
## never a mix. Windows refuses to rename a folder with an open file in it: the swap then fails, the running folder
## is left exactly as it was, and the next tick tries again (a reboot of the BS-X always restages).
##
## Pure file work, no node: restella_tests drives it on temp folders.
class_name ReStellaLive
extends RefCounted

## The file in a broadcast folder that names its generation: {revision, fingerprint, files: {LCI hex: identity}}.
const MARKER := ".generation"


## The programme files of a broadcast, includes too.
static func programmes(b: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for fo: Dictionary in b.get("folders", []):
		for f: Dictionary in fo.get("files", []):
			out.append(f)
			for c: Variant in f.get("includes", []):
				if c is Dictionary:
					out.append(c)
	return out


## What a programme file carries (Go identity, path + name): here its name and the SHA-256 of its bytes, since the
## broadcast holds the bytes rather than a path. A marker (Extended Broadcast) is its content id and token.
static func identity(f: Dictionary) -> String:
	if f.get("marker") is Dictionary:
		var m: Dictionary = f["marker"]
		return "%s|marker:%s" % [str(f.get("name", "")), str(m.get("content_id", ""))]
	return "%s|%s" % [str(f.get("name", "")), _sha(f.get("data", PackedByteArray()))]


static func _sha(data: Variant) -> String:
	if not data is PackedByteArray:
		return ""
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(data)
	return h.finish().hex_encode()


static func _lci_key(lci: int) -> String:
	return "%04X" % lci


## {LCI hex: identity} of every programme file of `b`.
static func file_map(b: Dictionary) -> Dictionary:
	var m := {}
	for f: Dictionary in programmes(b):
		m[_lci_key(int(f["lci"]))] = identity(f)
	return m


## Gives a programme a fresh LCI when the running generation used its LCI for something else (Go remap): a download
## running across the swap would otherwise mix fragments of two programmes.
static func remap_lcis(b: Dictionary, old: Dictionary) -> void:
	var used := {int(b["welcome"]["lci"]): true, int(b["town"]["lci"]): true, int(b["dir"]["lci"]): true}
	for c: Dictionary in b.get("extra", []):
		used[int(c.get("lci", 0))] = true
	for k: String in old.keys():
		used[k.hex_to_int()] = true
	var files := programmes(b)
	for f: Dictionary in files:
		used[int(f["lci"])] = true
	for f: Dictionary in files:
		var k := _lci_key(int(f["lci"]))
		if old.has(k) and str(old[k]) != identity(f):
			f["lci"] = ReStellaBsxExport.next_lci(used)
			used[int(f["lci"])] = true


## A hash of what a broadcast offers, its revision excluded, so two builds of the same schedule match (Go
## Fingerprint). Bytes count by their SHA-256.
static func fingerprint(b: Dictionary) -> String:
	var c: Dictionary = _plain(b)
	c.erase("export_id")
	return JSON.stringify(c, "", true).sha256_text()


static func _plain(v: Variant) -> Variant:
	if v is PackedByteArray:
		return "sha256:" + _sha(v)
	if v is Dictionary:
		var out := {}
		for k: Variant in (v as Dictionary).keys():
			out[str(k)] = _plain((v as Dictionary)[k])
		return out
	if v is Array:
		var out: Array = []
		for x: Variant in v:
			out.append(_plain(x))
		return out
	return v


## The generation of the broadcast folder `dir` ({} if it has none).
static func current(dir: String) -> Dictionary:
	var path := dir.path_join(MARKER)
	if not FileAccess.file_exists(path):
		return {}
	var g: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return g if g is Dictionary else {}


## Records the generation of a folder ReStellaTown.stage exported, so a later swap knows it (Go Stamp).
static func stamp(dir: String, b: Dictionary) -> bool:
	return _write_marker(dir, {"revision": int(b.get("export_id", 0)), "fingerprint": fingerprint(b), "files": file_map(b)})


static func _write_marker(dir: String, g: Dictionary) -> bool:
	var f := FileAccess.open(dir.path_join(MARKER), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(g))
	f.close()
	return true


## Links (copies: Godot has no hard link) into `staging` the fragments of the running generation's programmes the
## new one no longer offers, so a download that started before the swap still finds every fragment of the same data
## (Go carryOver). The new directory does not list them; they are dropped at the swap after this one.
static func _carry_over(dir: String, staging: String, old: Dictionary, next: Dictionary) -> bool:
	for k: String in old.keys():
		if next.has(k):
			continue
		for name: String in DirAccess.get_files_at(dir):
			if not (name.begins_with("BSX%s-" % k) and name.ends_with(".bin")):
				continue
			var dst := staging.path_join(name)
			if FileAccess.file_exists(dst):
				continue
			if DirAccess.copy_absolute(dir.path_join(name), dst) != OK:
				return false
	return true


## Removes a folder and everything in it, hidden files (the generation marker) included.
static func remove_tree(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	d.include_hidden = true
	for name: String in d.get_files():
		DirAccess.remove_absolute(dir.path_join(name))
	for sub: String in d.get_directories():
		remove_tree(dir.path_join(sub))
	DirAccess.remove_absolute(dir)


## Go renameSwap: `dir` aside, `staging` in its place, the old one back if that fails; afterwards `staging` holds the
## old generation. "" or why not (`dir` is then as it was).
static func _rename_swap(staging: String, dir: String) -> String:
	var aside := dir + ".old"
	remove_tree(aside)
	if not DirAccess.dir_exists_absolute(dir):
		return "" if DirAccess.rename_absolute(staging, dir) == OK else "cannot move %s into place" % staging
	var e := DirAccess.rename_absolute(dir, aside)
	if e != OK:
		return "cannot move the running broadcast aside (%s): a file in it is open" % error_string(e)
	e = DirAccess.rename_absolute(staging, dir)
	if e != OK:
		DirAccess.rename_absolute(aside, dir)
		return "cannot move the new broadcast into place (%s)" % error_string(e)
	DirAccess.rename_absolute(aside, staging)
	return ""


## Exports `b` as the next generation of the broadcast folder `dir` (Go Swap). `shell` is the BS-X shell's bytes,
## copied as ReStellaTown.CONTENT_NAME (the core holds it in memory, but a later reset must find it);
## `revision_path` is the rolling revision shared with ReStellaTown.stage. Returns {"changed": bool, "revision": int,
## "error": String}: changed false and nothing touched when `dir` already offers the same broadcast; on any error
## `dir` is left as it was.
static func swap(b: Dictionary, dir: String, shell: PackedByteArray, revision_path: String) -> Dictionary:
	var cur := current(dir)
	var fp := fingerprint(b)
	if str(cur.get("fingerprint", "")) == fp:
		return {"changed": false, "revision": int(cur.get("revision", 0)), "error": ""}
	var held := int(cur.get("revision", 0)) & 0xFF
	var rev := held
	if FileAccess.file_exists(revision_path):
		var prev := FileAccess.get_file_as_bytes(revision_path)
		if prev.size() == 1:
			rev = prev[0]
	rev = (rev + 1) & 0xFF
	if rev == held:   # never hand the BIOS the revision it already holds, it would ignore the change
		rev = (rev + 1) & 0xFF
	b["export_id"] = rev
	var old_files: Dictionary = cur.get("files", {}) if cur.get("files", {}) is Dictionary else {}
	remap_lcis(b, old_files)
	var next := {"revision": rev, "fingerprint": fp, "files": file_map(b)}
	var staging := dir + ".next"
	remove_tree(staging)
	var fail := func(why: String) -> Dictionary:
		remove_tree(staging)
		return {"changed": false, "revision": held, "error": why}
	var r := ReStellaBsxExport.export(b, staging)
	if not str(r["error"]).is_empty():
		return fail.call(str(r["error"]))
	if not _carry_over(dir, staging, old_files, next["files"]):
		return fail.call("cannot carry the running programmes over")
	var f := FileAccess.open(staging.path_join(ReStellaTown.CONTENT_NAME), FileAccess.WRITE)
	if f == null:
		return fail.call("cannot write the shell's copy")
	f.store_buffer(shell)
	f.close()
	if not _write_marker(staging, next):
		return fail.call("cannot write the generation marker")
	var why := _rename_swap(staging, dir)
	if not why.is_empty():
		return fail.call(why)
	remove_tree(staging)   # now holds the old generation
	DirAccess.make_dir_recursive_absolute(revision_path.get_base_dir())
	var rf := FileAccess.open(revision_path, FileAccess.WRITE)
	if rf == null:
		return {"changed": true, "revision": rev, "error": "cannot write %s" % revision_path}
	rf.store_8(rev)
	rf.close()
	return {"changed": true, "revision": rev, "error": ""}
