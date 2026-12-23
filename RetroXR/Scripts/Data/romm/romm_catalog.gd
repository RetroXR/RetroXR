## RommCatalog — a browsable index of a RomM platform that scales to 100k+ ROMs.
##
## The library is never held in RAM as Dictionaries. Each platform is synced once
## into an on-disk JSON-lines file, plus three compact sidecars that make random
## access O(1):
##
##   roms/<systemid>/.romm/index.jsonl   one slim ROM object per line, server order
##   roms/<systemid>/.romm/index.off     int64 byte offset of each line
##   roms/<systemid>/.romm/index.ids     int32 RomM rom id of each row
##   roms/<systemid>/.romm/index.names   lowercased name per line, for local search
##   roms/<systemid>/.romm/index.exts    lowercased fs extension per line
##   roms/<systemid>/.romm/index.meta.json  {total, updated_after, synced_at, ...}
##
## At 100k rows the in-RAM cost is ~800 KB + 400 KB + a couple of MB of strings,
## and row N is one seek + one line parse. Sync runs on its own Thread with a
## blocking HTTPClient (see RommHttp) so neither the transfer nor the JSON parse
## ever touches the main thread.
class_name RommCatalog
extends Node


## sync_started(systemid, total) — total is 0 until the first page lands.
signal sync_started(systemid: String, total: int)
signal sync_progress(systemid: String, done: int, total: int)
## sync_finished(systemid, ok, added, removed, error)
signal sync_finished(systemid: String, ok: bool, added: int, removed: int, error: String)

## A cancelled sync is not a finished one — the worker returns without calling
## _finish, deliberately, so that a cancel raises no failure toast. That leaves
## nobody to take down the in-progress toast or to advance the sync queue, which
## is pumped by nothing except a sync finishing. Anyone who cares subscribes
## here rather than each cancel button cleaning up after itself.
signal sync_aborted(systemid: String)
## A platform's index gained stats it did not have — its badge is now wrong.
signal index_stats_ready(systemid: String)

## RomM caps `limit` at 10000. 1000 keeps each body around 3 MB — parseable
## off-thread without a hitch.
const PAGE_LIMIT := 1000

## A page is a database query, not a static file, and a grouped query over a very
## large platform measured 90-100 s of server think time before the first header
## byte. The 30 s default reported that as a lost connection, which is what made
## PlayStation impossible to sync at all.
##
## The *final* page is far worse than the rest — 271 s measured against 94 s for
## the page before it, on a fresh connection, so it is the tail rows themselves
## and not a deep OFFSET or a stale socket. This ceiling clears that with margin
## while staying low enough that two attempts at it are still a bounded wait.
const SYNC_RESPONSE_TIMEOUT_SEC := 360.0

## Attempts per page, including the first. A large platform is ~20 pages over
## half an hour, and one failure used to discard the entire run.
const PAGE_RETRIES := 3
## Timeouts are retried too: a page that overran a 480 s ceiling mid-sync answered
## in 86 s on its own moments later, so under sustained querying this server
## degrades transiently rather than deterministically. But each attempt costs a
## whole ceiling to discover, so they get fewer goes than a socket failure does.
const PAGE_TIMEOUT_ATTEMPTS := 2
## Multiplied by the attempt number, so 2 s then 4 s.
const PAGE_RETRY_BACKOFF_MS := 2000

## The deletion sweep pages smaller than a sync does: it asks for the rows the
## server has lost, and a healthy library holds none of them.
const MISSING_SWEEP_PAGE := 250
## Beyond this the answer is discarded and nothing is removed. A library does not
## lose a thousand files at once; a storage mount that dropped off reports every
## row it has as missing, and deleting on that would empty the index.
const MISSING_SWEEP_MAX := 1000

var config: RommConfig = null

# ── Loaded platform (one at a time — whichever the user is browsing) ──────────
var _loaded_systemid: String = ""
var _offsets := PackedInt64Array()
var _ids := PackedInt32Array()
var _names := PackedStringArray()
## _names through SearchFold, built on the first search().
var _search_names := PackedStringArray()
## Parallel sidecars, so filtering and dedupe never parse JSON.
var _fs_names := PackedStringArray()
var _regions := PackedStringArray()
var _exts := PackedStringArray()
## 1 where the row is a save beside its game rather than a game of its own.
## Built on first use because most platforms never ask.
var _hidden_flags := PackedByteArray()
## Arcade only: for each row, the row of the disc FOLDER that goes with it (ArcadeDiscs), else -1.
## Built with the hidden flags, which hide those folders.
var _disc_pairs := PackedInt32Array()
var _index_file: FileAccess = null

## Platforms whose sidecars have been pulled into the file cache this session.
var _prewarmed: Dictionary = {}
var _warm_queue: Array[String] = []
var _warm_thread: Thread = null
var _warming := false

# ── Sync thread ──────────────────────────────────────────────────────────────
var _thread: Thread = null
var _abort := false
var _syncing_systemid: String = ""


func setup(cfg: RommConfig) -> void:
	config = cfg


func _exit_tree() -> void:
	# Without this, quitting mid-sync hangs the app on the socket. Unannounced:
	# the one listener is the SPAWN tab of the menu this catalog is a child of,
	# and that menu is leaving with it. The tree exits children last-added
	# first, so its tabs and toasts are already out — a handler run now faulted
	# on the toasts' null get_tree() — while the menu itself still reads as
	# inside, and pumping the queue from here would start a sync on a catalog
	# that is going.
	abort_sync(false)
	if _warm_thread != null and _warm_thread.is_started():
		_warm_thread.wait_to_finish()
		_warm_thread = null


## Signal the sync thread to stop and join it. Safe to call when idle.
## `announce` false is the teardown path only (see _exit_tree).
func abort_sync(announce: bool = true) -> void:
	var was := _syncing_systemid
	# ALIVE, not merely present. _finish never joins, so a sync that ended on its
	# own leaves its Thread here until the next sync_platform joins it — and
	# announcing that as a stop flashed "Stopped syncing" at the start of every
	# sync after the first, and pumped the queue re-entrantly from inside
	# sync_platform: the next platform started within this call, then lost its
	# Thread to the outer one while still running.
	var stopped := is_syncing()
	_abort = true
	if _thread != null:
		if _thread.is_started():
			_thread.wait_to_finish()
		_thread = null
	_abort = false
	_syncing_systemid = ""
	if stopped and announce:
		sync_aborted.emit(was)


func is_syncing() -> bool:
	return _thread != null and _thread.is_alive()


func syncing_systemid() -> String:
	return _syncing_systemid


# ---------------------------------------------------------------------------
# Paths
# ---------------------------------------------------------------------------

static func index_dir(systemid: String) -> String:
	return RomLibrary.rom_dir_for_system(systemid).path_join(".romm")


static func index_path(systemid: String) -> String:
	return index_dir(systemid).path_join("index.jsonl")


static func meta_path(systemid: String) -> String:
	return index_dir(systemid).path_join("index.meta.json")


static func has_index(systemid: String) -> bool:
	return FileAccess.file_exists(index_path(systemid))


## Every row of a platform's index, in server order, read straight from disk.
## For a caller that wants a small platform's list without load_index, which
## would swap out whichever platform the spawn menu has loaded.
static func read_rows(systemid: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for line: String in _read_existing_rows(index_path(systemid)).values():
		var parsed: Variant = JSON.parse_string(line)
		if parsed is Dictionary:
			out.append(parsed)
	return out


static func read_meta(systemid: String) -> Dictionary:
	var path := meta_path(systemid)
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var json := JSON.new()
	if json.parse(f.get_as_text()) != OK:
		return {}
	return json.data if json.data is Dictionary else {}


## Rows the list will show for a synced platform, or -1 when that is not known
## yet — never synced, or synced before the count was recorded and not warmed
## since. Callers fall back to the server's own count, which is every row it
## holds including the saves the list hides.
static func shown_count(systemid: String) -> int:
	var meta := read_meta(systemid)
	return int(meta.get("shown", -1)) if meta.has("shown") else -1


# ---------------------------------------------------------------------------
# Reading a synced platform
# ---------------------------------------------------------------------------

## Read a platform's sidecar files on a worker thread, purely to pull them into
## the OS file cache. Nothing is kept — the point is that the load_index() the
## UI does moments later hits warm pages.
##
## Measured on desktop NVMe: cold 25-37 ms, warm 1.3-2.0 ms for 3-7k rows. The
## work is I/O, not parsing, so this is worth doing off-thread even though the
## parse itself is trivial. Quest internal storage is far slower again, which is
## where the stutter on opening a platform came from.
func prewarm_index(systemid: String) -> void:
	if systemid.is_empty() or _loaded_systemid == systemid:
		return
	if _prewarmed.has(systemid) or systemid in _warm_queue:
		return
	if not has_index(systemid):
		return
	_warm_queue.append(systemid)
	_warm_pump()


func _warm_pump() -> void:
	if _warming or _warm_queue.is_empty():
		return
	if _warm_thread != null and _warm_thread.is_started():
		_warm_thread.wait_to_finish()
	var sid: String = _warm_queue.pop_front()
	# Never the platform being synced: the shown-count backfill is a
	# read-modify-write of index.meta.json, and the sync writes that file too —
	# losing its updated_after would silently widen the next delta.
	if sid == _syncing_systemid:
		_warm_pump()
		return
	# Marked only once it is actually being read, so a platform dropped from a
	# busy queue is not remembered as warmed.
	_prewarmed[sid] = true
	_warming = true
	_warm_thread = Thread.new()
	_warm_thread.start(_warm_worker.bind(sid, index_dir(sid)))


func _warm_worker(sid: String, dir: String) -> void:
	# An index synced before the fsnames/regions sidecars existed still works,
	# but only through a fallback that parses one JSON line per row. Measured on
	# Quest that is 543 ms to open a 3.1k platform against ~10 ms with them —
	# the single biggest stutter in the menu, and invisible on a dev machine
	# whose indexes have all been re-synced. Everything needed is already in
	# index.jsonl, so rebuild them here rather than making the user re-sync.
	_backfill_sidecars(dir)

	for f: String in ["index.off", "index.ids", "index.names",
					  "index.fsnames", "index.regions", "index.exts"]:
		# Read and discarded: the file cache is the whole product.
		var _b := FileAccess.get_file_as_bytes(dir.path_join(f))

	# The grid needs a shown count for its badge and cannot load an index to get
	# one. Indexes synced before that count existed get it here, off the two
	# sidecars just warmed rather than from index.jsonl.
	var gained := _backfill_shown_count(sid, dir)
	_warm_done.call_deferred(sid, gained)


## Regenerate index.fsnames, index.regions and index.exts from index.jsonl. One
## pass, no network. Worker-thread only.
static func _backfill_sidecars(dir: String) -> void:
	var fs_path := dir.path_join("index.fsnames")
	var rg_path := dir.path_join("index.regions")
	var ex_path := dir.path_join("index.exts")
	if FileAccess.file_exists(fs_path) and FileAccess.file_exists(rg_path) \
			and FileAccess.file_exists(ex_path):
		return

	var offsets := _read_offsets(dir)
	if offsets.is_empty():
		return
	var jsonl := FileAccess.open(dir.path_join("index.jsonl"), FileAccess.READ)
	if jsonl == null:
		return

	var fsnames := ""
	var regions := ""
	var exts := ""
	for off: int in offsets:
		jsonl.seek(off)
		var parsed: Variant = JSON.parse_string(jsonl.get_line())
		var fs_base := ""
		var joined := ""
		var ext := ""
		if parsed is Dictionary:
			var pd := parsed as Dictionary
			var fs_name := str(pd.get("fs_name", ""))
			fs_base = fs_name.get_basename().to_lower()
			ext = fs_name.get_extension().to_lower()
			var rl: Array = pd.get("regions", []) if pd.get("regions") is Array else []
			var parts := PackedStringArray()
			for r: Variant in rl:
				parts.append(str(r))
			joined = REGION_SEP.join(parts)
		fsnames += fs_base + "\n"
		regions += joined + "\n"
		exts += ext + "\n"
	jsonl.close()

	# Written only once all three are built: a half-backfilled index would report
	# fast sidecars it does not have. Through a temp file and a rename, because
	# two catalog instances can each decide to backfill the same platform and a
	# reader must never see one of them mid-write.
	_write_text_atomic(fs_path, fsnames)
	_write_text_atomic(rg_path, regions)
	_write_text_atomic(ex_path, exts)
	print("[RommCatalog] backfilled sidecars for %d rows in %s" % [offsets.size(), dir])


## Record the shown count in index.meta.json when it is not there yet. True when
## it wrote, so the caller knows a badge changed. Worker-thread only.
static func _backfill_shown_count(systemid: String, dir: String) -> bool:
	var meta := read_meta(systemid)
	# An arcade index counted before the disc folders were hidden has a count that includes them.
	if meta.is_empty() or (meta.has("shown")
			and (meta.has("disc_folders") or not ArcadeDiscs.applies(systemid))):
		return false
	var fs_bases := _read_lines(dir.path_join("index.fsnames"))
	var exts := _read_lines(dir.path_join("index.exts"))
	if fs_bases.is_empty() or fs_bases.size() != exts.size():
		return false
	meta["shown"] = count_shown(fs_bases, exts, ArcadeDiscs.applies(systemid))
	meta["disc_folders"] = ArcadeDiscs.applies(systemid)
	_write_text_atomic(meta_path(systemid), JSON.stringify(meta, "\t"))
	return true


static func _read_offsets(dir: String) -> PackedInt64Array:
	var b := FileAccess.get_file_as_bytes(dir.path_join("index.off"))
	return b.to_int64_array() if not b.is_empty() else PackedInt64Array()


func _warm_done(systemid: String, stats_gained: bool) -> void:
	_warming = false
	if stats_gained:
		index_stats_ready.emit(systemid)
	_warm_pump()


## Load a platform's sidecars into memory. Cheap once warm: two binary reads and
## one text split. Cold, it is dominated by disk I/O — see prewarm_index().
## Returns false when that platform has never been synced.
func load_index(systemid: String) -> bool:
	if _loaded_systemid == systemid and _index_file != null:
		return true

	unload_index()

	var dir := index_dir(systemid)
	var jsonl := index_path(systemid)
	if not FileAccess.file_exists(jsonl):
		return false

	var off_bytes := _read_file_bytes(dir.path_join("index.off"))
	var id_bytes := _read_file_bytes(dir.path_join("index.ids"))
	if off_bytes.is_empty():
		return false

	_offsets = off_bytes.to_int64_array()
	_ids = id_bytes.to_int32_array() if not id_bytes.is_empty() else PackedInt32Array()

	var names_file := FileAccess.open(dir.path_join("index.names"), FileAccess.READ)
	if names_file != null:
		var text := names_file.get_as_text()
		_names = PackedStringArray(text.split("\n", false))
	else:
		_names = PackedStringArray()
		_fs_names = PackedStringArray()
		_regions = PackedStringArray()

	_fs_names = _read_lines(dir.path_join("index.fsnames"))
	_regions = _read_lines(dir.path_join("index.regions"))
	_exts = _read_lines(dir.path_join("index.exts"))

	_index_file = FileAccess.open(jsonl, FileAccess.READ)
	if _index_file == null:
		return false

	# A half-swapped index (offsets from one write, jsonl from another) produces
	# seeks into the middle of lines and rows that silently parse to nothing.
	if _names.size() != _offsets.size() or _ids.size() != _offsets.size():
		push_warning("[RommCatalog] %s index is inconsistent (%d offsets, %d names, %d ids) — needs a re-sync"
			% [systemid, _offsets.size(), _names.size(), _ids.size()])
		unload_index()
		return false

	_loaded_systemid = systemid
	return true


func unload_index() -> void:
	_index_file = null
	_loaded_systemid = ""
	_offsets = PackedInt64Array()
	_ids = PackedInt32Array()
	_names = PackedStringArray()
	_search_names = PackedStringArray()
	# Cleared too, or has_fast_sidecars() compares the previous platform's
	# arrays against the new one's offsets and can claim a fast path that is
	# not there.
	_fs_names = PackedStringArray()
	_regions = PackedStringArray()
	_exts = PackedStringArray()
	_hidden_flags = PackedByteArray()
	_disc_pairs = PackedInt32Array()


func loaded_systemid() -> String:
	return _loaded_systemid


## Number of rows in the loaded platform.
func count() -> int:
	return _offsets.size()


## Row N as a Dictionary — one seek and one line parse, microseconds.
## Only call for rows that are actually on screen.
func row(i: int) -> Dictionary:
	if _index_file == null or i < 0 or i >= _offsets.size():
		return {}
	_index_file.seek(_offsets[i])
	var line := _index_file.get_line()
	if line.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(line)
	return parsed if parsed is Dictionary else {}


## Display name, lowercase fs_name basename and regions for row i, all
## from sidecars already in RAM: a full rebuild costs no seeks, no parses.
func name_at(i: int) -> String:
	return _names[i] if i >= 0 and i < _names.size() else ""


func fs_basename_at(i: int) -> String:
	return _fs_names[i] if i >= 0 and i < _fs_names.size() else ""


## What parts one row's regions in the `regions` sidecar: a unit separator, invisible in an editor.
const REGION_SEP := "\u001f"


func regions_at(i: int) -> PackedStringArray:
	if i < 0 or i >= _regions.size() or _regions[i].is_empty():
		return PackedStringArray()
	return _regions[i].split(REGION_SEP, false)


func fs_ext_at(i: int) -> String:
	return _exts[i] if i >= 0 and i < _exts.size() else ""


## False for an index synced before these sidecars existed.
func has_fast_sidecars() -> bool:
	return _fs_names.size() == _offsets.size() and _regions.size() == _offsets.size()


# ---------------------------------------------------------------------------
# Saves beside games
# ---------------------------------------------------------------------------

## What a front end writes beside a game: battery saves, savestates and the N64
## and DS cores' per-chip saves. `auto` is the tail of `Game.state.auto`, whose
## stem still ends in `.state`; `state1`, `state2`… are matched by pattern.
const SAVE_EXTS := ["srm", "sav", "rtc", "eep", "sra", "fla", "mpk", "dsv", "state", "auto"]


## True when row i is not a game of its own but a save or savestate kept beside
## its game. A library scanned out of a front end's folder gives each save its
## own ROM id.
##
## Pairing is by name, never by extension alone: a save with no game of its
## name stays visible — showing a spare row is the safe way to be wrong.
func is_hidden_at(i: int) -> bool:
	if i < 0 or i >= _offsets.size():
		return false
	if _hidden_flags.size() != _offsets.size():
		_build_hidden_flags()
	return _hidden_flags[i] == 1


func _build_hidden_flags() -> void:
	var made := flags_for(_loaded_systemid, _fs_names, _exts, _offsets.size())
	_hidden_flags = made[0]
	_disc_pairs = made[1]


## [hidden flags, disc pairs] of an index of `count` rows. Pure, for a worker too (GameRowModel).
static func flags_for(systemid: String, fs_bases: PackedStringArray, exts: PackedStringArray, count: int) -> Array:
	if exts.size() != count or fs_bases.size() != count:
		var none := PackedByteArray()
		none.resize(count)
		return [none, PackedInt32Array()]
	var discs := ArcadeDiscs.applies(systemid)
	var pairs := PackedInt32Array()
	if discs:
		pairs = ArcadeDiscs.pair_folders(fs_bases, exts)
		var paired := 0
		for folder: int in pairs:
			if folder >= 0:
				paired += 1
		print("[RommCatalog] %s: %d of %d row(s) are boards paired with a disc folder" % [systemid, paired, count])
	return [compute_hidden_flags(fs_bases, exts, discs), pairs]


## The loaded index as plain arrays, for GameRowModel to walk on a worker. Every array here is
## replaced and never changed in place (load_index, unload_index), so what is handed out stands.
func columns() -> Dictionary:
	return {
		"count": _offsets.size(), "fast": has_fast_sidecars(), "names": _names, "fs_names": _fs_names,
		"regions": _regions, "exts": _exts, "ids": _ids, "hidden": _hidden_flags, "discs": _disc_pairs,
		"folded": _search_names,
	}


## Which rows the loaded index holds and where: two loads that answer the same number the same
## rows alike. 0 with nothing loaded.
func stamp() -> int:
	return hash([_loaded_systemid, _ids, _offsets]) if not _loaded_systemid.is_empty() else 0


## Keep what a walk had to work out for itself, when the index it walked is still the one loaded.
func adopt(of_stamp: int, hidden: PackedByteArray, discs: PackedInt32Array, folded: PackedStringArray) -> void:
	if of_stamp == 0 or of_stamp != stamp():
		return
	if _hidden_flags.size() != _offsets.size() and hidden.size() == _offsets.size():
		_hidden_flags = hidden
		_disc_pairs = discs
	if _search_names.size() != _names.size() and folded.size() == _names.size():
		_search_names = folded


## Arcade only: the row of the disc folder that goes with board row `i` (the folder RomM lists
## beside `thisgame.zip`, which the list hides), or -1 when the game has none. Its rom id is what
## a download, a cache lookup and a delete take along with the board's.
func disc_row_for(i: int) -> int:
	if i < 0 or i >= _offsets.size() or not ArcadeDiscs.applies(_loaded_systemid):
		return -1
	if _hidden_flags.size() != _offsets.size():
		_build_hidden_flags()
	return _disc_pairs[i] if i < _disc_pairs.size() else -1


## A save or savestate row whose stem some other, non-save row also carries.
## Static so the sync and the badge count reach the same verdict as the list
## does; a second implementation would drift. Returns early on a platform with
## no saves at all, which is most of them.
##
## `disc_folders` is true on the arcade platform only: a folder RomM lists beside its board's zip
## (`thisgame` next to `thisgame.zip`, the game's CHD) is that game's disc and is hidden too,
## because the board's row stands for both (ArcadeDiscs).
static func compute_hidden_flags(fs_bases: PackedStringArray, exts: PackedStringArray,
								 disc_folders := false) -> PackedByteArray:
	var flags := PackedByteArray()
	flags.resize(exts.size())
	if fs_bases.size() != exts.size():
		return flags
	if disc_folders:
		for folder: int in ArcadeDiscs.pair_folders(fs_bases, exts):
			if folder >= 0:
				flags[folder] = 1

	var saves_by_stem := {}
	for i in exts.size():
		if not _is_save_ext(exts[i]):
			continue
		var stem: String = fs_bases[i].trim_suffix(".state") if exts[i] == "auto" else fs_bases[i]
		if not saves_by_stem.has(stem):
			saves_by_stem[stem] = []
		(saves_by_stem[stem] as Array).append(i)
	if saves_by_stem.is_empty():
		return flags

	for i in exts.size():
		if saves_by_stem.has(fs_bases[i]) and not _is_save_ext(exts[i]):
			for j: int in saves_by_stem[fs_bases[i]]:
				flags[j] = 1
	return flags


static func _is_save_ext(ext: String) -> bool:
	if ext in SAVE_EXTS:
		return true
	return ext.begins_with("state") and ext.substr(5).is_valid_int()


## Rows the browse list will actually show: every row compute_hidden_flags keeps.
static func count_shown(fs_bases: PackedStringArray, exts: PackedStringArray,
						disc_folders := false) -> int:
	var flags := compute_hidden_flags(fs_bases, exts, disc_folders)
	var n := 0
	for f: int in flags:
		if f == 0:
			n += 1
	return n


func rom_id_at(i: int) -> int:
	if i < 0 or i >= _ids.size():
		return 0
	return _ids[i]


## Search one synced platform straight from its sidecars on disk, without
## load_index — which would swap out whichever platform the spawn menu has
## loaded — so it is safe on a worker and for the global game search.
## `needle` is already folded (SearchFold); empty lists the platform in order. Hits are {label, fs_base, rom_id,
## regions, entry}, saves kept beside a game left out, capped at `limit`.
static func search_dir(dir: String, needle: String, limit: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var names := PackedStringArray(
		_read_file_text(dir.path_join("index.names")).split("\n", false))
	var offsets := _read_offsets(dir)
	var ids_b := _read_file_bytes(dir.path_join("index.ids"))
	var ids := ids_b.to_int32_array() if not ids_b.is_empty() else PackedInt32Array()
	var fs_bases := _read_lines(dir.path_join("index.fsnames"))
	var exts := _read_lines(dir.path_join("index.exts"))
	var regions := _read_lines(dir.path_join("index.regions"))
	# The same consistency check load_index makes: a half-swapped index seeks into
	# the middle of lines.
	if names.is_empty() or names.size() != offsets.size() or ids.size() != offsets.size() \
			or fs_bases.size() != offsets.size() or exts.size() != offsets.size():
		return out

	var folded := SearchFold.fold("\n".join(names)).split("\n")
	if folded.size() != names.size():
		return out
	var hidden := compute_hidden_flags(fs_bases, exts)
	var jsonl: FileAccess = null
	for i in folded.size():
		# An empty needle lists the platform from its top (String.contains("") is false).
		if hidden[i] == 1 or (not needle.is_empty() and not folded[i].contains(needle)):
			continue
		if jsonl == null:
			jsonl = FileAccess.open(dir.path_join("index.jsonl"), FileAccess.READ)
			if jsonl == null:
				return out
		jsonl.seek(offsets[i])
		var parsed: Variant = JSON.parse_string(jsonl.get_line())
		if not parsed is Dictionary:
			continue
		var rl := regions[i].split("", false) if i < regions.size() \
			else PackedStringArray()
		out.append({
			"label": names[i], "fs_base": fs_bases[i], "rom_id": ids[i],
			"regions": rl, "entry": parsed,
		})
		if out.size() >= limit:
			break
	return out


static func _read_file_text(path: String) -> String:
	return _read_file_bytes(path).get_string_from_utf8()


## Case- and accent-insensitive substring search over the cached names (see
## SearchFold) — no server round trip, works offline, and instant even at 100k
## rows. Returns row indices.
## `limit` caps the result so a one-letter query can't build a huge array.
func search(term: String, limit: int = 5000) -> PackedInt32Array:
	if term.strip_edges().is_empty() or _names.is_empty():
		return PackedInt32Array()
	# Folded once per loaded platform, on the first search.
	if _search_names.size() != _names.size():
		_search_names = fold_names(_names)
	return search_names(_search_names, term, limit)


static func fold_names(names: PackedStringArray) -> PackedStringArray:
	return SearchFold.fold("\n".join(names)).split("\n")


static func search_names(folded: PackedStringArray, term: String, limit: int = 5000) -> PackedInt32Array:
	var out := PackedInt32Array()
	var needle := SearchFold.fold(term.strip_edges())
	if needle.is_empty():
		return out
	for i in folded.size():
		if folded[i].contains(needle):
			out.append(i)
			if out.size() >= limit:
				break
	return out


# ---------------------------------------------------------------------------
# Sync
# ---------------------------------------------------------------------------

## Start a full or delta sync of one platform on a worker thread.
## Only one sync runs at a time; a second call while busy is ignored.
func sync_platform(systemid: String, platform_id: int, full: bool = false) -> bool:
	if config == null or not config.is_configured():
		return false
	if is_syncing():
		return false

	abort_sync()  # joins any finished-but-unjoined thread

	# An index built while grouping existed holds one ROM per meta group, and the
	# regional releases it dropped are not "changed" on the server — their
	# updated_at is older than the watermark, so a delta asks for them and is
	# told nothing has moved. Only a full pass can bring them back. Self-limiting:
	# the rebuilt meta records false, so the next sync is a delta again.
	if not full and read_meta(systemid).get("group_by_meta_id", false):
		print("[RommCatalog] %s was synced grouped — forcing a full sync" % systemid)
		full = true

	# The worker replaces index.jsonl by rename. Windows will not rename over a
	# file we still hold open, and the failure is silent — leaving new sidecars
	# describing the old index, so every offset points at the wrong line.
	if _loaded_systemid == systemid:
		unload_index()

	_syncing_systemid = systemid
	_thread = Thread.new()
	var args := {
		"systemid": systemid,
		"platform_id": platform_id,
		# A system filled from another's platform by a name tag (the C128's from the
		# server's c64 platform): RommPlatforms.belongs_in keeps its rows only.
		"route_from": routed_from(systemid, platform_id, config.cached_platforms),
		"full": full,
		"base_url": config.base_url,
		"headers": config.auth_headers(),
		"updated_after": "" if full else str(config.get_sync_state(systemid).get("updated_after", "")),
	}
	var err := _thread.start(_sync_worker.bind(args))
	if err != OK:
		_thread = null
		_syncing_systemid = ""
		return false
	var watermark := str(args["updated_after"])
	print("[RommCatalog] %s: %s sync (platform id %d%s) into %s" % [systemid,
		"full" if watermark.is_empty() else "delta", platform_id,
		"" if watermark.is_empty() else ", since " + watermark, index_dir(systemid)])

	# Announce before the first request goes out. `total` is only known once
	# page one lands, and on a large platform that is several seconds of a ~3 MB
	# body — long enough to look like nothing is happening.
	sync_started.emit(systemid, 0)
	return true


# --- worker thread ---------------------------------------------------------

func _sync_worker(args: Dictionary) -> void:
	var systemid: String = args["systemid"]
	var platform_id: int = args["platform_id"]
	var headers: PackedStringArray = args["headers"]
	var updated_after: String = args["updated_after"]
	var is_delta := not updated_after.is_empty()

	var http := RommHttp.new()
	var opened := http.open(args["base_url"], func() -> bool: return _abort)
	if opened != RommHttp.Result.OK:
		# Same contract as the page loop below: a cancelled sync is not a failure,
		# and a cancel raised while the connection is still being made must not
		# surface as one either.
		if opened == RommHttp.Result.ABORTED or _abort:
			return
		_finish.call_deferred(systemid, false, 0, 0, "Could not reach the server")
		return

	var dir := index_dir(systemid)
	DirAccess.make_dir_recursive_absolute(dir)

	# A delta rewrites the whole index from the merged result, so both paths
	# build a fresh file and swap it in atomically at the end. Partial index
	# files must never be readable — a truncated .jsonl would desync the
	# offsets sidecar and show wrong rows.
	var tmp_jsonl := dir.path_join("index.jsonl.part")
	# Opened and closed straight away: this is a writability probe, so a folder
	# that cannot take the index fails before half an hour of paging rather than
	# after it. _write_index reopens it at the end.
	var probe := FileAccess.open(tmp_jsonl, FileAccess.WRITE)
	if probe == null:
		push_error("[RommCatalog] cannot write %s (error %d); %s not synced"
			% [tmp_jsonl, FileAccess.get_open_error(), systemid])
		http.close()
		_finish.call_deferred(systemid, false, 0, 0, "Cannot write to %s" % dir)
		return
	probe.close()

	# Existing rows, kept when this is a delta (id -> line).
	var existing: Dictionary = {}
	if is_delta:
		existing = _read_existing_rows(index_path(systemid))

	var fetched: Dictionary = {}     # id -> slim row line
	var offset := 0
	var total := 0
	var max_updated := updated_after
	var first_page := true
	var error := ""

	while true:
		if _abort:
			http.close()
			DirAccess.remove_absolute(tmp_jsonl)
			return

		var path := _page_path(platform_id, offset, updated_after, first_page, PAGE_LIMIT)
		var resp := _fetch_page_with_retry(http, args["base_url"], path, headers)
		var result := int(resp["result"])

		# A cancelled sync is not a failure — leave without a toast.
		if result == RommHttp.Result.ABORTED or _abort:
			http.close()
			DirAccess.remove_absolute(tmp_jsonl)
			return

		if result != RommHttp.Result.OK:
			var code := int(resp["code"])
			if code == 401 or code == 403:
				error = "Sign-in rejected by RomM"
			elif code > 0:
				error = "Server error (HTTP %d)" % code
			elif result == RommHttp.Result.TIMED_OUT:
				# Naming this "connection lost" sent a whole debugging session
				# after the network when the server was simply still working.
				error = "The server took too long on this list"
			else:
				error = "Connection lost during sync"
			break

		var page: Dictionary = resp["data"] if resp["data"] is Dictionary else {}
		var items: Array = page.get("items", []) if page.get("items") is Array else []
		if first_page:
			total = int(page.get("total", 0))
			_started.call_deferred(systemid, total)
			first_page = false

		if items.is_empty():
			break

		for item: Dictionary in items:
			if skips_item(item):
				continue
			var slim := _slim_row(item)
			var id := int(slim.get("id", 0))
			if id == 0:
				continue
			fetched[id] = JSON.stringify(slim)
			var upd := str(slim.get("updated_at", ""))
			if upd > max_updated:
				max_updated = upd

		offset += items.size()
		_progress.call_deferred(systemid, offset, total)

		if offset >= total or items.size() < PAGE_LIMIT:
			break

	# Deletions, on the one connection that is already open. A delta asks for
	# rows changed since a watermark, and a row whose file the server has lost is
	# not a change it reports — its updated_at can be older than the watermark,
	# so nothing ever brings it back to be corrected, and the merge below only
	# adds and overwrites. Asking outright is the only way to learn it. A full
	# sync needs none of this: it rebuilds from a fetch that already excludes
	# them and never consults `existing`.
	var ghosts := PackedInt32Array()
	if is_delta and error.is_empty() and not _abort:
		ghosts = _fetch_missing_ids(http, args, platform_id)

	http.close()

	if not error.is_empty():
		DirAccess.remove_absolute(tmp_jsonl)
		_finish.call_deferred(systemid, false, 0, 0, error)
		return

	# Merge: fetched rows win over existing ones with the same id.
	var merged: Dictionary = existing.duplicate()
	var added := 0
	for id: int in fetched:
		if not merged.has(id):
			added += 1
		merged[id] = fetched[id]

	var removed := drop_ghosts(merged, ghosts,
		RommCacheManifest.rom_ids_on_disk(systemid))

	# Rows that are another system's (a C128 title on a c64 platform) or no game at all.
	var strays := drop_unbelonging(merged, systemid, str(args.get("route_from", "")))
	if strays > 0:
		print("[RommCatalog] %s: %d rows left out (another system's, or not games)" % [systemid, strays])
	var rows := _rows_from_lines(merged)

	var written := _write_index(dir, rows, systemid)
	if not str(written["error"]).is_empty():
		_finish.call_deferred(systemid, false, 0, 0, str(written["error"]))
		return

	_write_text(meta_path(systemid), JSON.stringify({
		"total": int(written["total"]),
		"shown": int(written["shown"]),
		"disc_folders": ArcadeDiscs.applies(systemid),
		"updated_after": max_updated,
		"synced_at": Time.get_datetime_string_from_system(true),
		# Recorded, though nothing reads it, because it is the one way to tell an
		# index synced while grouping still existed — and therefore missing whole
		# regional releases — from a complete one.
		"group_by_meta_id": false,
		"platform_id": platform_id,
	}, "\t"))

	_finish.call_deferred(systemid, true, added, removed, "")


## The platform system `systemid` is filled from when its entry in `platforms` (the
## server's platforms by systemid, RommPlatforms.collapse_by_systemid's, as the config
## caches them) is a route's source platform (`routed_from`) with this id, else "".
## A platform id that is the route source's own platform is a route too, whatever the
## system's entry says (a list cached before the route existed).
static func routed_from(systemid: String, platform_id: int, platforms: Dictionary) -> String:
	var source := RommPlatforms.route_source_of(systemid)
	if source.is_empty():
		return ""
	var own: Variant = platforms.get(source)
	if own is Dictionary and int((own as Dictionary).get("id", -1)) == platform_id:
		return source
	var p: Variant = platforms.get(systemid)
	if not (p is Dictionary) or int((p as Dictionary).get("id", -1)) != platform_id:
		return ""
	return str((p as Dictionary).get("routed_from", ""))


## Take the rows out of an id -> line map that are not `systemid`'s
## (RommPlatforms.belongs_in), and report how many went.
static func drop_unbelonging(lines: Dictionary, systemid: String, route_from: String) -> int:
	if route_from.is_empty() and not RommPlatforms.NAME_TAG_ROUTES.has(systemid) \
			and not MediaForm.EXTENSIONS.has(systemid):
		return 0
	var gone: Array = []
	for id: Variant in lines:
		var parsed: Variant = JSON.parse_string(str(lines[id]))
		var fs_name := str((parsed as Dictionary).get("fs_name", "")) if parsed is Dictionary else ""
		if not fs_name.is_empty() and not RommPlatforms.belongs_in(systemid, route_from, fs_name):
			gone.append(id)
	for id: Variant in gone:
		lines.erase(id)
	return gone.size()


## Take the ghost ids out of an id -> line map, and report how many went.
##
## `protected` is every rom id this system already holds a download for, and
## they are kept. A ROM on disk is still a playable game whatever the server has
## since lost, and the browser's local-only pass skips cache-owned files whenever
## an index exists — so dropping the row would take the player's own game out of
## the list along with it, which is the one outcome worse than a row that 404s.
static func drop_ghosts(lines: Dictionary, ghosts: PackedInt32Array,
						protected: PackedInt64Array) -> int:
	if ghosts.is_empty():
		return 0
	var keep: Dictionary = {}
	for owned_id: int in protected:
		keep[owned_id] = true
	var removed := 0
	for ghost_id: int in ghosts:
		if keep.has(ghost_id):
			continue
		if lines.erase(ghost_id):
			removed += 1
	return removed


## A server row that must never become a browsable row. Static so the sync and
## the tests reach the same verdict.
##
##  - RomM happily scans dot-directories (".media", ".media2") as ROMs: 600 MB
##    entries with no name and no cover. RomLibrary.scan_roms already skips
##    dot-prefixed files locally; do the same here.
##  - A row the server has a record of but no longer holds the file for cannot
##    be fetched: RomM hands the transfer to its web server, which 404s on a
##    path that is not there. Same rule RommFirmware applies to a BIOS file.
##    The query already asks for missing=false, so this second one only bites on
##    a server too old for that filter.
static func skips_item(item: Dictionary) -> bool:
	if str(item.get("fs_name", "")).begins_with("."):
		return true
	# RomM sends null for a flag it leaves out, and bool(null) is a script error that aborted this check: only a real true is gone.
	if item.get("missing_from_fs", false) == true:
		return true
	return false


## The ids in one page of a missing-rows query, and whether the page can be
## trusted at all. A page is untrustworthy the moment it holds a row that is NOT
## flagged missing: a server too old for the `missing` filter ignores it and
## answers with the whole platform, and believing that would delete every row.
static func missing_ids_in_page(items: Array) -> Dictionary:
	var ids := PackedInt32Array()
	for item: Dictionary in items:
		if not bool(item.get("missing_from_fs", false)):
			return {"trusted": false, "ids": PackedInt32Array()}
		var id := int(item.get("id", 0))
		if id != 0:
			ids.append(id)
	return {"trusted": true, "ids": ids}


## Ids on one platform whose file the server no longer holds — a database row
## pointing at nothing, whose download 404s at the web server rather than at
## RomM's API.
##
## Returns nothing at all rather than a partial answer whenever the result
## cannot be trusted, because every id in it is about to be deleted from the
## index:
##
##  - a failed request. The sweep is an improvement on a list that is merely
##    stale, never a reason to fail the sync or to act on half a page.
##  - a row that is NOT flagged missing. A server too old for the `missing`
##    filter ignores it and answers with the whole platform; believing that
##    would empty a perfectly good index.
##  - more than the cap. A server whose storage is unmounted reports its entire
##    library as missing, which is a server fault, not a library that shrank.
func _fetch_missing_ids(http: RommHttp, args: Dictionary, platform_id: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var offset := 0

	while true:
		if _abort:
			return PackedInt32Array()

		var path := "/api/roms?limit=%d&offset=%d&order_by=name&order_dir=asc" \
			% [MISSING_SWEEP_PAGE, offset]
		if platform_id > 0:
			path += "&platform_ids=%d" % platform_id
		path += "&group_by_meta_id=false&with_char_index=false"
		path += "&with_rom_id_index=false&with_filter_values=false&with_files=false"
		path += "&missing=true"

		var resp := _fetch_page_with_retry(http, args["base_url"], path, args["headers"])
		if int(resp["result"]) != RommHttp.Result.OK:
			return PackedInt32Array()

		var page: Dictionary = resp["data"] if resp["data"] is Dictionary else {}
		var items: Array = page.get("items", []) if page.get("items") is Array else []
		if items.is_empty():
			break

		var page_ids := missing_ids_in_page(items)
		if not bool(page_ids["trusted"]):
			return PackedInt32Array()
		out.append_array(page_ids["ids"] as PackedInt32Array)

		if out.size() > MISSING_SWEEP_MAX:
			return PackedInt32Array()

		offset += items.size()
		if offset >= int(page.get("total", 0)) or items.size() < MISSING_SWEEP_PAGE:
			break

	return out


## Sort an id -> line map into the row model the index and its sidecars are
## written from. Sorted by name so the list reads alphabetically the way the
## server would order it (RomM sorts on an article-stripped name_sort_key; close
## enough locally, and it keeps delta merges stable).
static func _rows_from_lines(lines: Dictionary) -> Array:
	var rows: Array = []
	for id: int in lines:
		var line: String = lines[id]
		var parsed: Variant = JSON.parse_string(line)
		var sort_key := ""
		var display := ""
		if parsed is Dictionary:
			sort_key = str((parsed as Dictionary).get("sort_name", ""))
			display = str((parsed as Dictionary).get("name", ""))
		var fs_base := ""
		var fs_ext := ""
		var regions_joined := ""
		if parsed is Dictionary:
			var pd := parsed as Dictionary
			var fs_name := str(pd.get("fs_name", ""))
			fs_base = fs_name.get_basename().to_lower()
			fs_ext = fs_name.get_extension().to_lower()
			var rl: Array = pd.get("regions", []) if pd.get("regions") is Array else []
			var parts := PackedStringArray()
			for r: Variant in rl:
				parts.append(str(r))
			regions_joined = REGION_SEP.join(parts)
		rows.append({"sort": sort_key, "display": display, "line": line, "id": id,
			"fs_base": fs_base, "fs_ext": fs_ext, "regions": regions_joined})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a["sort"] as String).naturalnocasecmp_to(b["sort"] as String) < 0
	)
	return rows


## Write index.jsonl and its six sidecars, then swap the new index in. Shared by
## the sync and by remove_rows, so a row can never leave the index without every
## sidecar losing it in the same pass — a jsonl one line out of step with the
## offsets sidecar shows wrong rows rather than failing.
##
## Returns {error, total, shown}; `error` is empty on success. `systemid` is the platform the index is for: whether its rows can be disc folders
## (an arcade game's CHDs) is asked of IT, not of the folder's name, which is an alias (fba, cps2, stv...) as often as not. Empty: the folder's name is asked.
static func _write_index(dir: String, rows: Array, systemid: String = "") -> Dictionary:
	var tmp_jsonl := dir.path_join("index.jsonl.part")
	var out := FileAccess.open(tmp_jsonl, FileAccess.WRITE)
	if out == null:
		push_error("[RommCatalog] cannot write %s (error %d)"
			% [tmp_jsonl, FileAccess.get_open_error()])
		return {"error": "Cannot write to %s" % dir, "total": 0, "shown": 0}

	var offsets := PackedInt64Array()
	var ids := PackedInt32Array()
	var names_text := ""
	var fsnames_text := ""
	var exts_text := ""
	var regions_text := ""
	# Kept as arrays too: the badge count needs them paired, and building it here
	# costs one pass over data already in hand.
	var fs_bases := PackedStringArray()
	var fs_exts := PackedStringArray()
	var pos := 0
	for r: Dictionary in rows:
		var line: String = r["line"]
		offsets.append(pos)
		ids.append(int(r["id"]))
		# Search index is the lowercased DISPLAY name, not name_sort_key —
		# RomM's sort key zero-pads every number ("2in1" -> "000000000002in
		# 000000000001"), which sorts correctly but is unsearchable as text.
		names_text += str(r["display"]) + "\n"
		exts_text += str(r["fs_ext"]) + "\n"
		fs_bases.append(str(r["fs_base"]))
		fs_exts.append(str(r["fs_ext"]))
		fsnames_text += str(r["fs_base"]) + "\n"
		regions_text += str(r["regions"]) + "\n"
		var bytes := (line + "\n").to_utf8_buffer()
		out.store_buffer(bytes)
		pos += bytes.size()
	var stream_err := out.get_error()
	out.close()
	if stream_err != OK:
		push_error("[RommCatalog] write to %s failed (error %d)" % [tmp_jsonl, stream_err])
		DirAccess.remove_absolute(tmp_jsonl)
		return {"error": "Cannot write to %s" % dir, "total": 0, "shown": 0}

	# Every sidecar must land before the jsonl is swapped in: one that failed
	# would describe the old index beside the new one. Each write logs its own
	# failure with the path.
	var sidecars_ok := _write_bytes(dir.path_join("index.off"), _int64_bytes(offsets))
	sidecars_ok = _write_bytes(dir.path_join("index.ids"), _int32_bytes(ids)) and sidecars_ok
	sidecars_ok = _write_text(dir.path_join("index.names"), names_text) and sidecars_ok
	sidecars_ok = _write_text(dir.path_join("index.fsnames"), fsnames_text) and sidecars_ok
	sidecars_ok = _write_text(dir.path_join("index.exts"), exts_text) and sidecars_ok
	sidecars_ok = _write_text(dir.path_join("index.regions"), regions_text) and sidecars_ok
	if not sidecars_ok:
		DirAccess.remove_absolute(tmp_jsonl)
		return {"error": "Cannot write the index sidecars in %s" % dir,
			"total": 0, "shown": 0}

	# Atomic swap — readers never see a half-written index.
	if not AtomicFile.promote(tmp_jsonl, dir.path_join("index.jsonl"), "RommCatalog"):
		return {"error": "Could not replace the index (is it open?)",
			"total": 0, "shown": 0}

	var discs := ArcadeDiscs.applies(systemid if not systemid.is_empty() else dir.get_base_dir().get_file())
	return {"error": "", "total": rows.size(), "shown": count_shown(fs_bases, fs_exts, discs)}


## Drop rows by RomM id, rewriting the index and its sidecars. Returns how many
## rows actually went.
##
## Main thread. The loaded platform is unloaded first: Windows will not rename
## over a file this process still holds open, and the failure is silent, leaving
## new sidecars describing the old index — the same trap sync_platform documents.
func remove_rows(systemid: String, ids: Array) -> int:
	if ids.is_empty() or not has_index(systemid):
		return 0

	var lines := _read_existing_rows(index_path(systemid))
	var gone := 0
	for id: Variant in ids:
		if lines.erase(int(id)):
			gone += 1
	if gone == 0:
		return 0

	if _loaded_systemid == systemid:
		unload_index()

	var written := _write_index(index_dir(systemid), _rows_from_lines(lines), systemid)
	if not str(written["error"]).is_empty():
		push_warning("[RommCatalog] %s" % str(written["error"]))
		return 0

	# The watermark and platform id are the sync's to own — only the counts move.
	var meta := read_meta(systemid)
	meta["total"] = int(written["total"])
	meta["shown"] = int(written["shown"])
	meta["disc_folders"] = ArcadeDiscs.applies(systemid)
	_write_text(meta_path(systemid), JSON.stringify(meta, "\t"))
	return gone


## One page, retried on a fresh connection.
##
## A large platform is ~20 requests over half an hour on one keep-alive socket,
## and the whole sync is discarded if any single one of them fails. Reconnecting
## costs a round trip and covers both halves of that: a socket that went stale
## while held open, and a query that overran its deadline once.
##
## Auth rejections and aborts are returned immediately — neither improves by
## asking again.
func _fetch_page_with_retry(http: RommHttp, base_url: String, path: String,
							headers: PackedStringArray) -> Dictionary:
	var resp := {"result": RommHttp.Result.CONNECT_FAILED, "code": 0, "data": null}
	var timeouts := 0

	for attempt in PAGE_RETRIES:
		if attempt > 0:
			http.close()
			if not _sleep_abortable(PAGE_RETRY_BACKOFF_MS * attempt):
				return {"result": RommHttp.Result.ABORTED, "code": 0, "data": null}
			if http.open(base_url, func() -> bool: return _abort) != RommHttp.Result.OK:
				continue

		resp = http.get_json(path, headers, func() -> bool: return _abort,
			SYNC_RESPONSE_TIMEOUT_SEC)

		var result := int(resp["result"])
		if result == RommHttp.Result.OK or result == RommHttp.Result.ABORTED:
			return resp
		if result == RommHttp.Result.TIMED_OUT:
			timeouts += 1
			if timeouts >= PAGE_TIMEOUT_ATTEMPTS:
				return resp
			continue
		var code := int(resp["code"])
		if code == 401 or code == 403:
			return resp

	return resp


## Returns false if the sync was aborted while waiting.
func _sleep_abortable(msec: int) -> bool:
	var deadline := Time.get_ticks_msec() + msec
	while Time.get_ticks_msec() < deadline:
		if _abort:
			return false
		OS.delay_msec(100)
	return not _abort


## Build one page request. `with_char_index` only on the first page — after that
## it's pure payload. `with_filter_values`/`with_files` are always off.
##
## `with_rom_id_index` defaults to TRUE server-side and returns every id in the
## whole result set on every page — 475 KB per page on a 59k platform, 39% of the
## body, and nothing here reads it. Turning it off took a PlayStation page from
## 26.4 s to 2.5 s. It gained an opt-out in RomM 5.1.0; older servers ignore the
## parameter and simply keep sending it.
func _page_path(platform_id: int, offset: int,
				updated_after: String, first_page: bool, limit: int) -> String:
	var path := "/api/roms?limit=%d&offset=%d&order_by=name&order_dir=asc" % [limit, offset]
	if platform_id > 0:
		path += "&platform_ids=%d" % platform_id
	# Always ungrouped. Grouping returns one ROM per meta group and leaves the
	# rest in a `sibling_roms` array that _slim_row drops, so a regional release
	# the server holds — Paper Mario: TTYD (USA) against the Europe copy — simply
	# had no row to appear as. Sent explicitly rather than left to the server's
	# default, which is not ours to assume.
	path += "&group_by_meta_id=false"
	path += "&with_char_index=%s" % ("true" if first_page else "false")
	path += "&with_rom_id_index=false&with_filter_values=false&with_files=false"
	# Rows whose file the server has lost. Measured on a 64DD platform that had
	# been unpacked from archives: 32 rows without this, 16 with it, and the 16
	# it drops are exactly the ones whose download 404s. Older servers ignore an
	# unrecognised parameter the same way they ignore with_rom_id_index.
	path += "&missing=false"
	if not updated_after.is_empty():
		path += "&updated_after=" + updated_after.uri_encode()
	return path


## Keep only the fields the browser needs. The raw provider blobs
## (igdb_metadata, ss_metadata, …) are large and unused here; summary and the
## rest are fetched on demand from /api/roms/{id} when a detail panel opens.
static func _slim_row(item: Dictionary) -> Dictionary:
	var meta: Dictionary = item.get("metadatum", {}) if item.get("metadatum") is Dictionary else {}
	var title := _s(item, "name")
	if title.is_empty():
		title = _s(item, "fs_name_no_tags")
	if title.is_empty():
		title = _s(item, "fs_name")

	var sort_name := _s(item, "name_sort_key")
	if sort_name.is_empty():
		sort_name = title

	return {
		"id": _i(item, "id"),
		"name": title,
		"sort_name": sort_name.to_lower(),
		"fs_name": _s(item, "fs_name"),
		"fs_extension": _s(item, "fs_extension"),
		"fs_size_bytes": _i(item, "fs_size_bytes"),
		"md5_hash": _s(item, "md5_hash"),
		"sha1_hash": _s(item, "sha1_hash"),
		"crc_hash": _s(item, "crc_hash"),
		"regions": _a(item, "regions"),
		"languages": _a(item, "languages"),
		"revision": _s(item, "revision"),
		"cover_small": _s(item, "path_cover_small"),
		"cover_large": _s(item, "path_cover_large"),
		"has_manual": bool(item.get("has_manual", false)),
		"multi": bool(item.get("has_multiple_files", false)),
		"updated_at": _s(item, "updated_at"),
		"first_release_date": _i(meta, "first_release_date"),
		"genres": _a(meta, "genres"),
		"companies": _a(meta, "companies"),
	}


# JSON null is not the same as a missing key: Dictionary.get()'s default only
# applies when the key is ABSENT, so a field RomM sends as null comes back as a
# real null and int(null) / str(null) blow up or produce "<null>". Most nullable
# fields here (first_release_date, revision, name on unmatched ROMs, every
# metadatum member) are null in practice on a server with metadata providers
# disabled, so all server-derived reads go through these.

static func _s(src: Dictionary, key: String) -> String:
	var v: Variant = src.get(key)
	return "" if v == null else str(v)


static func _i(src: Dictionary, key: String) -> int:
	var v: Variant = src.get(key)
	if v == null:
		return 0
	if v is int or v is float:
		return int(v)
	if v is String and (v as String).is_valid_float():
		return int((v as String).to_float())
	return 0


static func _a(src: Dictionary, key: String) -> Array:
	var v: Variant = src.get(key)
	return v if v is Array else []


static func _read_existing_rows(path: String) -> Dictionary:
	var out: Dictionary = {}
	if not FileAccess.file_exists(path):
		return out
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return out
	while not f.eof_reached():
		var line := f.get_line()
		if line.is_empty():
			continue
		var parsed: Variant = JSON.parse_string(line)
		if parsed is Dictionary:
			var id := int((parsed as Dictionary).get("id", 0))
			if id != 0:
				out[id] = line
	return out


# --- main-thread signal marshalling ----------------------------------------

func _started(systemid: String, total: int) -> void:
	sync_started.emit(systemid, total)


func _progress(systemid: String, done: int, total: int) -> void:
	sync_progress.emit(systemid, done, total)


func _finish(systemid: String, ok: bool, added: int, removed: int, error: String) -> void:
	_syncing_systemid = ""
	# Drop any loaded view of this platform so the next open re-reads the new index.
	if _loaded_systemid == systemid:
		unload_index()
	sync_finished.emit(systemid, ok, added, removed, error)


# --- small file helpers -----------------------------------------------------

static func _read_lines(path: String) -> PackedStringArray:
	if not FileAccess.file_exists(path):
		return PackedStringArray()
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return PackedStringArray()
	# Keep empty entries: a row with no regions writes a blank line, and dropping
	# it would shift every later row. Only the trailing newline is discarded.
	var parts := f.get_as_text().split("\n")
	if parts.size() > 0 and parts[parts.size() - 1] == "":
		parts.remove_at(parts.size() - 1)
	return PackedStringArray(parts)


static func _read_file_bytes(path: String) -> PackedByteArray:
	if not FileAccess.file_exists(path):
		return PackedByteArray()
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return PackedByteArray()
	return f.get_buffer(f.get_length())


## Every catalog write goes through AtomicFile with a staging name of its own
## per thread: two catalog instances can each decide to write the same platform's
## files, and a reader must never see one of them mid-write. False on failure,
## which AtomicFile logs with the path.
static func _write_bytes(path: String, data: PackedByteArray) -> bool:
	return AtomicFile.write_bytes(path, data, "RommCatalog", _thread_part(path))


static func _write_text_atomic(path: String, text: String) -> bool:
	return AtomicFile.write_text(path, text, "RommCatalog", _thread_part(path))


## The same staged write; kept under its own name for the callers (and the
## suites and probes) that already use it. It wrote in place once.
static func _write_text(path: String, text: String) -> bool:
	return _write_text_atomic(path, text)


static func _thread_part(path: String) -> String:
	return "%s.%d.part" % [path, OS.get_thread_caller_id()]


static func _int64_bytes(arr: PackedInt64Array) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(arr.size() * 8)
	for i in arr.size():
		out.encode_s64(i * 8, arr[i])
	return out


static func _int32_bytes(arr: PackedInt32Array) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(arr.size() * 4)
	for i in arr.size():
		out.encode_s32(i * 4, arr[i])
	return out
