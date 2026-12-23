## GameRowModel -- the rows of one system's games page: the files on the disk and the RomM
## index, merged, filtered and with a game's variants folded into one row.
##
## The walk is about 25 us a row in GDScript, 60 ms for 2,740 games and 260 for 10,705, and it was
## made in the click that opened the page. It is plain data, so it runs on a worker: the view fills
## the fields below on the main thread (a snapshot: nothing here reads the catalog, the download
## manifest, the gamelist or RomLibrary's folder cache, none of which a worker may touch), starts
## `build` on the pool, and takes `rows` and `regions` when it has landed
## (SpawnMenuSpawnView._start_rows).
class_name GameRowModel
extends RefCounted

# ── What is asked for ─────────────────────────────────────────────────────────
var systemid := ""
## The search box's text, and the two dropdowns' ids.
var filter := ""
var source_filter := "all"
var region_filter := ""
## The extensions a local-only file must have one of; empty takes any.
var exts: Array[String] = []

# ── The snapshot ──────────────────────────────────────────────────────────────
## RommCatalog.columns(): the loaded index's sidecars, or empty with no index.
var index: Dictionary = {}
## key -> {path, label} (`by_name`), where it is known already. Read only. Otherwise `scan` is set:
## the folders are listed here, with what RomLibrary.list_dir asks for beside each.
var local_by_name: Dictionary = {}
var scan := false
var dirs := PackedStringArray()
var core_exts: Array[String] = []
var markers: Array[String] = []
## AdapterRoms.scan's answer for the shelf, or null: probed here then, which opens every candidate.
var adapters: Variant = null
## rom id -> local path of what has been downloaded.
var cached_by_rom: Dictionary = {}
## The files the download cache owns, by path relative to `rom_root` (RommCacheManifest.owned_files).
var owned: Dictionary = {}
var rom_root := ""
## GamelistManager.variant_sets.
var variant_sets: Array = []
## Only for an index from before the sidecars (`index.fast` false): RommCatalog.row, one seek and
## one JSON parse a row, off a file handle that is the catalog's. Never set for a worker.
var slow_row := Callable()
## The rows on the page now, to say whether anything changed (`same`). Read only.
var shown: Array[Dictionary] = []

# ── What comes back ───────────────────────────────────────────────────────────
var rows: Array[Dictionary] = []
## Every region the page's server games have, before the filters.
var regions: Array[String] = []
## The rows are what `shown` already holds.
var same := false
## Worked out here when the snapshot had none, for the catalog to keep (RommCatalog.adopt).
var hidden := PackedByteArray()
var discs := PackedInt32Array()
var folded := PackedStringArray()
var took_ms := 0.0
var scan_ms := 0.0

# ── The view's own ────────────────────────────────────────────────────────────
var serial := 0
var task := -1
var key := ""
var stamp := 0
var scan_epoch := 0


func build() -> void:
	var from := Time.get_ticks_usec()
	if scan:
		_list_files()
	scan_ms = (Time.get_ticks_usec() - from) / 1000.0
	var seen: Dictionary = {}
	var matched: Dictionary = {}
	if not index.is_empty():
		_server_rows(seen, matched)
	_local_rows(matched)
	# A downloaded game's variants are one row, the starred copy's. A disc not
	# downloaded yet is in no gamelist, so it keeps a row of its own.
	if not variant_sets.is_empty():
		rows.assign(GamelistManager.fold_variant_rows(rows, GamelistManager.group_variants(rom_root, variant_sets)))
	for r: String in seen:
		if not r.is_empty():
			regions.append(r)
	regions.sort()
	same = rows.size() == shown.size() and rows == shown
	took_ms = (Time.get_ticks_usec() - from) / 1000.0


## Scanned WITHOUT the extension filter: RomM stores ROMs as .zip, which is not in any core's
## supported_extensions, so a filtered scan cannot see a freshly downloaded file and every row
## stays stuck on "download me".
func _list_files() -> void:
	if adapters == null:
		adapters = AdapterRoms.probe(systemid, rom_root)
	var found: Array[Dictionary] = []
	for dir_path: String in dirs:
		found.append_array(RomLibrary.list_dir(dir_path, [] as Array[String],
			(adapters as Dictionary)["paths"], markers))
	RomLibrary.sort_by_label(found)
	local_by_name = by_name(systemid, found, core_exts)


## Scanned files by lowercase basename. Same-stem collisions are resolved by RomLibrary: a manifest
## beats its tracks, and a real game beats a save or savestate that happens to sit beside it.
static func by_name(sid: String, files: Array[Dictionary], rom_exts: Array[String]) -> Dictionary:
	if not MediaForm.has_rows(sid):
		return RomLibrary.index_by_basename(files, rom_exts)
	# A system whose games are more than one kind (the C64: Frogger's .crt and .nib share a
	# name): one index per kind, keyed MediaForm.match_key, so neither file stands in for the
	# other -- the .nib's row showed, and launched, the .crt.
	var by_kind: Dictionary = {}
	for rom: Dictionary in files:
		var kind := MediaForm.row_kind(sid, str(rom["path"]).get_extension().to_lower())
		if not by_kind.has(kind):
			by_kind[kind] = [] as Array[Dictionary]
		(by_kind[kind] as Array[Dictionary]).append(rom)
	var keyed: Dictionary = {}
	for kind: String in by_kind:
		var idx := RomLibrary.index_by_basename(by_kind[kind] as Array[Dictionary], rom_exts)
		for stem: String in idx:
			keyed[stem if kind.is_empty() else "%s|%s" % [stem, kind]] = idx[stem]
	return keyed


## Everything here comes from sidecars already in RAM -- no seek and no JSON parse per row. The
## row's real data is read on demand in _bind_rom_row, for the dozen rows on screen.
func _server_rows(seen: Dictionary, matched: Dictionary) -> void:
	var names: PackedStringArray = index["names"]
	var fs_names: PackedStringArray = index["fs_names"]
	var row_regions: PackedStringArray = index["regions"]
	var row_exts: PackedStringArray = index["exts"]
	var ids: PackedInt32Array = index["ids"]
	var fast := bool(index["fast"])
	var count := int(index["count"])
	hidden = index["hidden"]
	discs = index["discs"]
	if hidden.size() != count:
		var made := RommCatalog.flags_for(systemid, fs_names, row_exts, count)
		hidden = made[0]
		discs = made[1]

	var indices := PackedInt32Array()
	if filter.is_empty():
		indices.resize(count)
		for i in count:
			indices[i] = i
	else:
		folded = index["folded"]
		if folded.size() != names.size():
			folded = RommCatalog.fold_names(names)
		indices = RommCatalog.search_names(folded, filter)

	for i: int in indices:
		# Not a game, so never in the list: a save or savestate kept beside
		# its game, which would otherwise claim that game's local file as a
		# row of its own.
		if hidden[i] == 1:
			continue
		var stem := ""
		var label := ""
		var ext := ""
		var where := PackedStringArray()
		if fast:
			stem = fs_names[i]
			label = names[i]
			ext = row_exts[i] if i < row_exts.size() else ""
			if not row_regions[i].is_empty():
				where = row_regions[i].split(RommCatalog.REGION_SEP, false)
		else:
			# Index predates the sidecars; the slow path keeps an un-resynced platform working.
			var entry: Dictionary = slow_row.call(i)
			if entry.is_empty():
				continue
			var fs_name := str(entry.get("fs_name", ""))
			stem = fs_name.get_basename().to_lower()
			ext = fs_name.get_extension()
			label = str(entry.get("name", stem))
			var listed: Array = entry.get("regions", []) if entry.get("regions") is Array else []
			for r: Variant in listed:
				where.append(str(r))

		# A multi-file server ROM is keyed by its deleted source archive in the
		# cache but launches an m3u/cue below it. Resolve by stable RomM id before
		# falling back to basename matching.
		var path := str(cached_by_rom.get(ids[i] if i < ids.size() else 0, ""))
		if path.is_empty() and not local_by_name.is_empty():
			path = str(SpawnMenuSpawnView._local_for(systemid, local_by_name, stem, ext).get("path", ""))
		if not path.is_empty():
			matched[stem] = true
			matched[MediaForm.match_key(systemid, RomLibrary.content_stem(path), path.get_extension())] = true

		for r: String in where:
			seen[r] = true

		var source := "both" if not path.is_empty() else "server"
		if not passes(source, where, source_filter, region_filter):
			continue
		rows.append({
			"source": source,
			"index": i,
			"path": path,
			"label": label,
			# Arcade: the folder of CHDs RomM lists beside this board's zip, which is hidden
			# from the list and downloaded, shown and deleted with the board.
			"disc_index": discs[i] if i < discs.size() else -1,
		})


## Local-only files the server doesn't know about. The scan is unfiltered (a RomM .zip is in no
## core's extensions), so the extension filter applies here, or gamelist.json lists itself as a ROM.
func _local_rows(matched: Dictionary) -> void:
	var needle := SearchFold.fold(filter)
	for at: String in local_by_name:
		if matched.has(at):
			continue
		var rom: Dictionary = local_by_name[at]
		var path := str(rom["path"])
		# Skipping a cache-owned file is only safe when there was an index to
		# match it against -- the server rows are where it earns its row back. With no
		# index the row never comes, and a game sitting on disk is listed
		# nowhere at all.
		if not index.is_empty() and not owned.is_empty() \
				and owned.has(RommCacheManifest.relative_to(rom_root, path)):
			continue
		var ext := path.get_extension().to_lower()
		if not exts.is_empty() and ext not in exts:
			continue
		var label := str(rom["label"])
		if not needle.is_empty() and not SearchFold.fold(label).contains(needle):
			continue
		# A local-only file has no server metadata, so it has no region to match.
		if not passes("local", PackedStringArray(), source_filter, region_filter):
			continue
		rows.append({
			"source": "local",
			"index": -1,
			"path": path,
			"label": label,
		})


static func passes(source: String, where: PackedStringArray, by_source: String, by_region: String) -> bool:
	match by_source:
		"downloaded":
			if source != "both":
				return false
		"on_disk":
			if source == "server":
				return false
		"server":
			if source != "server":
				return false
		"local":
			if source != "local":
				return false

	# Local-only rows are exempt. The dropdown's options are built from server
	# rows alone, and a local file carries no region at all -- so it can never match
	# any option, and picking a region silently emptied the list of the files the
	# player actually owns.
	if source != "local" and not by_region.is_empty() and by_region not in where:
		return false
	return true
