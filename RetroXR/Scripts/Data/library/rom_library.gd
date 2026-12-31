## RomLibrary — manages the %USERPROFILE%/roms/{systemid}/ directory structure.
##
## ROM directories are created automatically at startup (via CoreDefaults.load_defaults())
## and on core download completion. scan_roms() filters by supported_extensions.
class_name RomLibrary
extends RefCounted


## Root directory for ROMs.
## On Android: app external files dir (no permission needed). On Windows: %USERPROFILE%/retroxr/roms.
static func default_roms_root() -> String:
	return DataPaths.media_root("roms")


static var _resolved_dirs: Dictionary = {}

## The folders in the ROM root as last listed, kept while the root's modified time says nothing came or went:
## { "root", "mtime", "msec", "names": { name: true }, "lower": { lower-case name: true } }, or empty.
static var _root_listing: Dictionary = {}
## Both of the above are asked for on workers too (an attract's media, ArcadeAttract).
static var _dirs_lock := Mutex.new()
## A listing is never trusted longer than this: exFAT does not move a folder's time when something is put in it.
const LISTING_MSEC := 5000
## Modified times are whole seconds (FAT's are two): a root touched this lately may change again under the same time.
const LISTING_SETTLED_SEC := 3.0


## Absolute path for a single system's ROM folder: where its gamelist, its
## scraped media and its RomM index live, and where a download lands.
##
## Composed, then resolved. The folder is named for the systemid, which is
## ES-DE's name for the machine -- but a library from before the rename still
## says "super_nes", and one laid out for ES-DE may say "sfc". So the first of
## SystemIds.folder_names() that EXISTS is the folder, and the systemid's own
## name is the answer when none does. SystemIdMigration moves an old folder to
## its new name, and cannot always: a folder adb created on a Quest is not the
## app's to rename. Nothing is lost when it fails, which is the point of asking
## the disk rather than the table.
static func rom_dir_for_system(systemid: String) -> String:
	var root := default_roms_root()
	var key := root + "|" + systemid
	_dirs_lock.lock()
	var known: String = _resolved_dirs.get(key, "")
	_dirs_lock.unlock()
	if not known.is_empty():
		return known
	var dir := resolve_rom_dir(root, systemid)
	_dirs_lock.lock()
	_resolved_dirs[key] = dir
	_dirs_lock.unlock()
	return dir


## The resolution itself, with nothing remembered and the root an argument.
static func resolve_rom_dir(root: String, systemid: String) -> String:
	for folder: String in SystemIds.folder_names(systemid):
		var candidate := root.path_join(folder)
		if DirAccess.dir_exists_absolute(candidate):
			return candidate
	return root.path_join(systemid)


## Every folder holding this system's ROMs: rom_dir_for_system() first, then any
## other name for the same machine that exists beside it (a `snes` and an `sfc`
## are one tile). Only the first is ever written to.
##
## The root is LISTED, not asked name by name: `arcade` goes by seventeen names, and on a Quest each
## question is about a millisecond (18 ms a call, five and more calls to switch one cabinet on).
static func rom_dirs_for_system(systemid: String) -> PackedStringArray:
	var primary := rom_dir_for_system(systemid)
	var dirs := PackedStringArray([primary])
	var root := default_roms_root()
	var names := SystemIds.folder_names(systemid)
	if names.size() == 1 and primary == root.path_join(names[0]):
		return dirs
	var listing := _root_folders(root)
	for folder: String in names:
		var candidate := root.path_join(folder)
		if candidate != primary and _in_listing(listing, folder, candidate):
			dirs.append(candidate)
	return dirs


## Is `folder` in the root? A name in another case is the disk's to answer: Windows and /sdcard say yes, Linux no.
static func _in_listing(listing: Dictionary, folder: String, path: String) -> bool:
	if listing.is_empty():
		return DirAccess.dir_exists_absolute(path)    # the root cannot be listed: ask, as before
	if (listing["names"] as Dictionary).has(folder):
		return true
	return (listing["lower"] as Dictionary).has(folder.to_lower()) and DirAccess.dir_exists_absolute(path)


## The folders in `root`, listed again only when they may have changed; empty when it cannot be listed. Any thread.
static func _root_folders(root: String) -> Dictionary:
	var mtime := FileAccess.get_modified_time(root)
	var now := Time.get_ticks_msec()
	_dirs_lock.lock()
	var kept := _root_listing
	_dirs_lock.unlock()
	if not kept.is_empty() and kept["root"] == root and kept["mtime"] == mtime and now - int(kept["msec"]) < LISTING_MSEC:
		return kept
	var d := DirAccess.open(root)
	if d == null:
		return {}
	d.include_hidden = true
	var names := {}
	var lower := {}
	for folder: String in d.get_directories():
		names[folder] = true
		lower[folder.to_lower()] = true
	var listing := {"root": root, "mtime": mtime, "msec": now, "names": names, "lower": lower}
	var settled := mtime > 0 and Time.get_unix_time_from_system() - mtime > LISTING_SETTLED_SEC
	_dirs_lock.lock()
	_root_listing = listing if settled else {}
	_dirs_lock.unlock()
	return listing


## Forget which folder each system resolved to. For whoever renames one.
static func forget_rom_dirs() -> void:
	_dirs_lock.lock()
	_resolved_dirs.clear()
	_root_listing = {}
	_dirs_lock.unlock()


## Where a ROM recorded under another name for its folder is now. A saved room
## and a netplay peer both hold absolute paths, and the folder in one may since
## have been renamed (roms/super_nes/ to roms/snes/). Returns the path unchanged
## when it exists, when it is not under the ROM root, or when no folder has it.
static func relocate(rom_path: String) -> String:
	if rom_path.is_empty() or FileAccess.file_exists(rom_path) 			or DirAccess.dir_exists_absolute(rom_path):
		return rom_path
	var root := default_roms_root().simplify_path()
	var full := rom_path.simplify_path()
	if not full.begins_with(root + "/"):
		return rom_path
	var rest := full.substr(root.length() + 1)
	var cut := rest.find("/")
	if cut < 0:
		return rom_path
	var systemid := SystemIds.systemid_for_folder(rest.substr(0, cut))
	for dir: String in rom_dirs_for_system(systemid):
		var candidate := dir.path_join(rest.substr(cut + 1))
		if FileAccess.file_exists(candidate) or DirAccess.dir_exists_absolute(candidate):
			return candidate
	return rom_path


## Create just the top-level roms/ root (no systemid). Safe to call any time.
static func ensure_roms_root() -> void:
	_ensure_root("roms")


## Create the ROM folder for a system (idempotent — always calls make_dir_recursive).
static func ensure_rom_dir(systemid: String) -> void:
	if systemid.is_empty():
		return
	var path := rom_dir_for_system(systemid)
	if DirAccess.dir_exists_absolute(path):
		return
	var err := DirAccess.make_dir_recursive_absolute(path)
	if err == OK:
		print("[RomLibrary] Created rom dir: ", path)
	else:
		push_warning("[RomLibrary] Failed to create rom dir '%s' (err %d)" % [path, err])


## Scan a system's ROM folder and return all matching files.
## extensions: lowercase strings without dots, e.g. ["nes", "fds"].
## Returns Array of {path: String, label: String} sorted by label, or [] if folder missing.
##
## Multi-file disc images (bin/cue, img/ccd, mdf/mds) are collapsed to their
## descriptor file — the data-only companion is hidden when its descriptor exists.
static func scan_roms(systemid: String, extensions: Array[String]) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for dir_path: String in rom_dirs_for_system(systemid):
		results.append_array(_scan_dir(systemid, dir_path, extensions))
	sort_by_label(results)
	return results


static func sort_by_label(results: Array[Dictionary]) -> void:
	results.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a["label"] as String).naturalnocasecmp_to(b["label"] as String) < 0
	)


static func _scan_dir(systemid: String, dir_path: String,
		extensions: Array[String]) -> Array[Dictionary]:
	# A dotcode card is one to two strip files and belongs in the browser ONCE,
	# the same way a bin/cue pair does. It cannot go through SHADOWED_BY below:
	# that pairs by extension and both strips are .raw, so grouping is by name.
	if systemid == EReaderCards.SYSTEMID:
		return _scan_ereader_cards(dir_path)
	# A shelf of figures (amiibo, Skylanders, ...), each dump tested, through every
	# subfolder: a figure's series is its folder.
	if FigureShelves.handles(systemid):
		var figs: Array[Dictionary] = []
		for f: Dictionary in FigureShelves.figures(systemid, dir_path):
			figs.append({"path": f["path"], "label": f["label"]})
		return figs

	var info := SystemInfo.for_system(systemid)
	var markers: Array[String] = []
	if info != null and info.folder_content:
		markers = CoreInfoDatabase.extensions_for_systemid(systemid)
	return list_dir(dir_path, extensions, AdapterRoms.scan(systemid)["paths"], markers)


## The listing itself, everything it needs of the catalogs handed in, so a worker may run it
## (GameRowModel). `adapters`: AdapterRoms' paths on this shelf, which are left out. `markers`:
## what a game that is a folder is known by, or empty on a system whose games are files.
static func list_dir(dir_path: String, extensions: Array[String], adapters: Dictionary,
		markers: Array[String]) -> Array[Dictionary]:
	var dir := DirAccess.open(dir_path)
	if not dir:
		return []
	# data ext -> descriptor ext that supersedes it
	const SHADOWED_BY := {"bin": "cue", "img": "ccd", "mdf": "mds"}

	# First pass: collect all filenames present in the directory. Key by lowercase
	# for case-insensitive descriptor lookups, but keep the ORIGINAL-case name as
	# the value — the real path must preserve case (Linux is case-sensitive, so a
	# lowercased path fails to open; that broke ROM loading + scraper hashing).
	var all_files: Dictionary = {}  # lowercase filename -> original filename
	var subdirs: Array[String] = []
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if dir.current_is_dir():
			subdirs.append(fname)
		else:
			all_files[fname.to_lower()] = fname
		fname = dir.get_next()
	dir.list_dir_end()

	# Second pass: build results, skipping data files whose descriptor exists
	var results: Array[Dictionary] = []
	for lower: String in all_files:
		var file: String = all_files[lower]   # original-case filename
		if file.begins_with("."):
			continue
		var ext := lower.get_extension()   # lowercase for case-insensitive matching
		if ext in SHADOWED_BY:
			var descriptor_ext: String = SHADOWED_BY[ext]
			var descriptor_lower := lower.get_basename() + "." + descriptor_ext
			if descriptor_lower in all_files and (extensions.is_empty() or descriptor_ext in extensions):
				continue  # hidden — the .cue/.ccd/.mds entry covers it
		if not extensions.is_empty() and ext not in extensions:
			continue
		var full_path := dir_path.path_join(file)   # original case preserved
		# An adapter's dump is HARDWARE, not a game. A reader's cartridge dump is
		# an ordinary Game Boy Advance ROM and lives on this shelf, but it is the
		# machine the e-Reader tile spawns -- listing it here too offers it as
		# something to play, and a player who deletes it from the list has
		# deleted their reader.
		#
		# Asked here rather than in the browser because a dump matched to a RomM
		# entry becomes a "both" row: filtering the local-only pass would leave it
		# showing anyway. This hides it from every consumer at once.
		#
		# Costs nothing on a platform with no adapter, and one cached directory
		# probe on one that has -- see AdapterRoms, which exists for that reason.
		if adapters.has(full_path):
			continue
		results.append({"path": full_path, "label": file.get_basename()})

	if not markers.is_empty():
		results.append_array(_scan_content_folders(dir_path, subdirs, markers, extensions))
	return results


## One row per CARD, carrying its first strip. A card finds its other strip from
## the library, so the path here is an identity rather than the whole medium.
##
## Cards whose dump is unusable are left out rather than offered: a strip of the
## wrong length is one GBACartEReaderScan drops silently, so spawning it would
## give a card that does nothing and says nothing about why.
static func _scan_ereader_cards(dir_path: String) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for card: Dictionary in EReaderCards.cards(dir_path):
		if str(card["shape"]) == EReaderCards.SHAPE_BROKEN:
			continue
		var strips: Array = card["strips"]
		if strips.is_empty():
			continue
		results.append({
			"path": str((strips[0] as Dictionary)["path"]),
			"label": str(card["label"]),
		})
	return results


## Disc descriptors a core is handed in place of the tracks they name.
const MANIFEST_EXTS := ["cue", "gdi", "m3u", "ccd"]


## Index scan results by lowercase basename, resolving same-stem collisions.
##
## The library keys on the stem rather than the filename so a row survives its
## file changing extension underneath it — a RomM .zip unpacking into .3ds, a
## .cue standing in for the .bin beside it. The cost is that every file sharing a
## stem competes for one key, and the loser is not shown at all.
##
## Highest score wins:
##   2  a manifest (cue/gdi/m3u/ccd) — the descriptor a core is handed, never a
##      raw track sitting beside it
##   1  an extension some core declares for this system: an actual game
##   0  everything else — a battery save, a savestate, a screenshot
##
## Tier 1 over 0 is the load-bearing one. Emulator front ends routinely keep
## `Game.srm` next to `Game.sfc`, and an imported library arrives that way; with
## last-one-wins whichever the directory happened to yield second took the key,
## and if that was the save then the GAME vanished from the library entirely.
## Nothing said so — the row was simply absent.
static func index_by_basename(roms: Array[Dictionary], rom_exts: Array[String]) -> Dictionary:
	var by_name: Dictionary = {}
	var score: Dictionary = {}
	for rom: Dictionary in roms:
		var path := str(rom["path"])
		var key := content_stem(path).to_lower()
		var ext := path.get_extension().to_lower()
		var rank := 0
		if ext in MANIFEST_EXTS:
			rank = 2
		elif ext in rom_exts:
			rank = 1
		# Strictly greater, so the first of an equal pair keeps the key and the
		# scan's own ordering decides — not the directory's.
		if by_name.has(key) and rank <= int(score[key]):
			continue
		by_name[key] = rom
		score[key] = rank
	return by_name


## Marker files whose NAME is the format's, not the game's: every PS3 disc dump
## is a folder holding `PS3_DISC.SFB`, every installed game a `PARAM.SFO`, and
## every one runs `USRDIR/EBOOT.BIN`. Keyed by their own stem, every PS3 game in
## a library is one row and one set of scraped art.
const GENERIC_MARKER_STEMS: PackedStringArray = ["ps3_disc", "param", "eboot"]

## Folders INSIDE a PS3 game that a marker can sit in, climbed past to reach the
## folder that is named for the game.
const _GAME_INNER_DIRS: PackedStringArray = ["ps3_game", "usrdir"]


## The name a game is known by in the library: the key it is indexed under, the
## stem its scraped media is written and found under, and what a RomM `fs_name`
## is matched against. That is the file's stem, except for a marker named for its
## FORMAT (GENERIC_MARKER_STEMS), where it is the game's folder:
## `Uncharted (USA)/PS3_DISC.SFB` -> `Uncharted (USA)`. Takes a filename, a
## relative or an absolute path; a bare marker with no folder keeps its stem.
static func content_stem(path: String) -> String:
	var stem := path.get_file().get_basename()
	# A Wii U NUS dump: every one is a folder with a title.tmd in it.
	var nus := path.get_file().to_lower() == "title.tmd"
	if stem.to_lower() not in GENERIC_MARKER_STEMS and not nus:
		return stem
	var dir := path.get_base_dir()
	while not dir.is_empty() and dir.get_file().to_lower() in _GAME_INNER_DIRS:
		dir = dir.get_base_dir()
	var folder := dir.get_file()
	return folder if not folder.is_empty() else stem


## Markers preferred when one game folder holds several a core declares, best
## first. A PS3 disc dump keeps a `PS3_DISC.SFB` beside `PS3_GAME/` and RPCS3's
## docs name it the file to load; a folder can also hold an update `.pkg` or a
## stray `.bin`, which the directory order would otherwise pick as often as not.
const _MARKER_PREFERENCE: PackedStringArray = ["sfb", "sfo", "tmd"]


## One game per subfolder: find the marker file the core is handed inside each.
##
## The folder name is the label, not the marker's basename — markers are named by
## ScummVM target id ("monkey", "atlantis-amiga"), while the folder carries the
## human title.
##
## Matches on what the core declares it can load, NOT the caller's filter, because
## the library is also scanned unfiltered (the RomM path does, to spot downloaded
## .zips); keying off the caller would mean picking an arbitrary data file
## (MONKEY.001, Track3.fla) out of the folder.
static func _scan_content_folders(dir_path: String, subdirs: Array[String],
		marker_exts: Array[String], extensions: Array[String]) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if marker_exts.is_empty():
		return found
	for sub: String in subdirs:
		if sub.begins_with("."):
			continue
		var sub_path := dir_path.path_join(sub)
		var inner := DirAccess.open(sub_path)
		if not inner:
			continue
		inner.list_dir_begin()
		var pick := ""
		var pick_rank := _MARKER_PREFERENCE.size()
		var f := inner.get_next()
		while f != "":
			var ext := f.get_extension().to_lower()
			if not inner.current_is_dir() and not f.begins_with(".") \
					and ext in marker_exts \
					and (extensions.is_empty() or ext in extensions):
				var rank := _MARKER_PREFERENCE.find(ext)
				if rank < 0:
					rank = _MARKER_PREFERENCE.size()
				# First of its rank wins, so a folder with no preferred marker
				# (every ScummVM game) picks what it always picked.
				if pick.is_empty() or rank < pick_rank:
					pick = f
					pick_rank = rank
				if pick_rank == 0:
					break
			f = inner.get_next()
		inner.list_dir_end()
		if not pick.is_empty():
			found.append({"path": sub_path.path_join(pick), "label": sub})
	return found


## Return the scraped manual path (in media/manual/ directory).
## Prefers .pdf; falls back to .cbz; returns .pdf path if neither exists.
static func scraped_manual_path(systemid: String, romname: String) -> String:
	var base := content_stem(romname)
	var dir := rom_dir_for_system(systemid).path_join("media/manual")
	for ext in ["pdf", "cbz"]:
		var path := dir.path_join(base + "." + ext)
		if DataPaths.could_exist(path) and FileAccess.file_exists(path):
			return path
	return dir.path_join(base + ".pdf")


## Root directory for books (PDFs).
## Sits alongside the roms/ folder in the same files root.
static func default_books_root() -> String:
	return DataPaths.media_root("books")


## Create the books root if it doesn't already exist.
static func ensure_books_root() -> void:
	_ensure_root("books")


## Scan the books root and return all PDF files sorted by name.
## Returns Array of {path: String, label: String}.
static func scan_books() -> Array[Dictionary]:
	var dir_path := default_books_root()
	var dir := DirAccess.open(dir_path)
	if not dir:
		return []
	var results: Array[Dictionary] = []
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		var ext := fname.get_extension().to_lower()
		if not dir.current_is_dir() and ext in ["pdf", "cbz", "epub"]:
			results.append({"path": dir_path.path_join(fname), "label": fname.get_basename()})
		fname = dir.get_next()
	dir.list_dir_end()
	results.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a["label"] as String).naturalnocasecmp_to(b["label"] as String) < 0
	)
	return results


## Playlist files: a plain list of paths, one a line, in the order they play. An
## album folder holding one plays in its order rather than by file name, and one
## loose in music/ or videos/ is an album, or a tape of several recordings, of
## its own.
const PLAYLIST_EXTENSIONS := ["m3u", "m3u8"]


static func is_playlist(path: String) -> bool:
	return path.get_extension().to_lower() in PLAYLIST_EXTENSIONS


## The entries of an M3U playlist that are existing files of one of `exts`, in
## its order, as absolute paths. Lines starting "#" (#EXTM3U, #EXTINF) are
## comments; an entry is relative to the playlist's own folder unless absolute,
## may use either slash, and may be a file:// URL. Anything else (a stream URL,
## a file that is not there, a kind the caller does not play) is left out, so a
## playlist that has gone stale plays what it still can. Read as UTF-8, which
## .m3u8 is by definition and most tools now write for .m3u too.
static func playlist_entries(path: String, exts: Array) -> PackedStringArray:
	return _parse_playlist(path, exts)["entries"]


## Where side B begins in a playlist: the index (into playlist_entries' list, so an entry dropped as missing does
## not move it) of the first entry after a `#SIDE B` line, or -1 when it has none. `#SIDE A` may head side A and is
## read as nothing; the marker is matched trimmed and in any case. A cassette or an LP plays the entries before it on
## side A and the rest on side B (TapeSides).
static func playlist_side_b_from(path: String, exts: Array) -> int:
	return _parse_playlist(path, exts)["side_b_from"]


## A `#SIDE A` / `#SIDE B` line: "A", "B", or "" for any other line.
static func playlist_side_marker(line: String) -> String:
	var l := line.strip_edges().to_upper()
	if not l.begins_with("#SIDE"):
		return ""
	var rest := l.substr(5).strip_edges().trim_prefix(":").strip_edges()
	return rest if rest == "A" or rest == "B" else ""


static func _parse_playlist(path: String, exts: Array) -> Dictionary:
	var out := PackedStringArray()
	var side_b := -1
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"entries": out, "side_b_from": side_b}
	var base := path.get_base_dir()
	# The length an `#EXTINF` line gave the entry after it (a remote entry has no file to measure).
	var extinf := 0.0
	var extinf_name := ""
	# Any line ending: a playlist saved with old-Mac CRs alone is otherwise ONE line, the whole file read as one
	# file name (and on Android a name that long crashed the app, DataPaths.could_exist).
	for raw: String in f.get_as_text().replace("\r\n", "\n").replace("\r", "\n").split("\n"):
		var line := raw.strip_edges().trim_prefix(String.chr(0xFEFF))
		if line.begins_with("#EXTINF:"):
			extinf = RemoteMedia.extinf_seconds(line)
			extinf_name = RemoteMedia.extinf_title(line)
			continue
		# A film or a song on a media server: the name stays as it is (RemoteMedia plays it).
		if RemoteMedia.is_remote(line):
			RemoteMedia.note_length(line, extinf)
			RemoteMedia.note_title(line, extinf_name)
			extinf = 0.0
			extinf_name = ""
			out.append(line)
			continue
		if line.begins_with("#") and side_b < 0 and playlist_side_marker(line) == "B":
			side_b = out.size()
			continue
		if line.is_empty() or line.begins_with("#"):
			continue
		if line.begins_with("file://"):
			line = line.trim_prefix("file://").uri_decode()
			# file:///C:/x arrives here as /C:/x.
			if line.length() > 2 and line[0] == "/" and line[2] == ":":
				line = line.substr(1)
		elif line.contains("://"):
			continue
		line = line.replace("\\", "/")
		var full := (line if line.is_absolute_path() else base.path_join(line)).simplify_path()
		if full.get_extension().to_lower() not in exts:
			continue
		if not DataPaths.could_exist(full):
			push_warning("[Library] %s: an entry %d bytes long is no file name, skipped" % [
				path.get_file(), full.to_utf8_buffer().size()])
			continue
		if FileAccess.file_exists(full):
			out.append(full)
	# A marker after the last entry still found leaves side B empty, which is what it says.
	return {"entries": out, "side_b_from": side_b}


## Video file extensions playable via the VlcPlayer GDExtension.
const VIDEO_EXTENSIONS := ["mp4", "mkv", "avi", "webm", "mov"]


## Root directory for videos.
## Sits alongside the roms/ and books/ folders in the same files root.
static func default_videos_root() -> String:
	return DataPaths.media_root("videos")


## Create the videos root if it doesn't already exist.
static func ensure_videos_root() -> void:
	_ensure_root("videos")


## Scan the videos root and return every tape it holds, sorted by name: each
## video file, and each playlist naming at least one video, which is a tape of
## several recordings played in its order.
## Returns Array of {path: String, label: String}. `root` is for the tests.
## TODO (not now): a film found here has no scraper (TMDB) to give it a label picture; see MediaLabelArt's header.
static func scan_videos(root := "") -> Array[Dictionary]:
	var dir_path := root if root != "" else default_videos_root()
	var dir := DirAccess.open(dir_path)
	if not dir:
		return []
	var results: Array[Dictionary] = []
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		var ext := fname.get_extension().to_lower()
		var full := dir_path.path_join(fname)
		if not dir.current_is_dir() and (ext in VIDEO_EXTENSIONS or (ext in PLAYLIST_EXTENSIONS
				and not playlist_entries(full, VIDEO_EXTENSIONS).is_empty())):
			results.append({"path": full, "label": fname.get_basename()})
		fname = dir.get_next()
	dir.list_dir_end()
	results.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a["label"] as String).naturalnocasecmp_to(b["label"] as String) < 0
	)
	return results


## The recordings on a tape, in the order they play: the file itself, or a
## playlist's video entries. A playlist that names none is a blank tape.
static func video_recordings(video_path: String) -> PackedStringArray:
	if video_path.is_empty():
		return PackedStringArray()
	if is_playlist(video_path) and not DirAccess.dir_exists_absolute(video_path):
		return playlist_entries(video_path, VIDEO_EXTENSIONS)
	return PackedStringArray([video_path])


## Image extensions a poster can be made from.
const POSTER_EXTENSIONS := ["png", "jpg", "jpeg", "webp"]


## Root directory for posters.
## Sits alongside the roms/ and books/ folders in the same files root.
static func default_posters_root() -> String:
	return DataPaths.media_root("posters")


## Create the posters root if it doesn't already exist.
static func ensure_posters_root() -> void:
	_ensure_root("posters")


## Scan the posters root and return all image files sorted by name.
## Returns Array of {path: String, label: String}.
static func scan_posters() -> Array[Dictionary]:
	var dir_path := default_posters_root()
	var dir := DirAccess.open(dir_path)
	if not dir:
		return []
	var results: Array[Dictionary] = []
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		var ext := fname.get_extension().to_lower()
		if not dir.current_is_dir() and ext in POSTER_EXTENSIONS:
			results.append({"path": dir_path.path_join(fname), "label": fname.get_basename()})
		fname = dir.get_next()
	dir.list_dir_end()
	results.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a["label"] as String).naturalnocasecmp_to(b["label"] as String) < 0
	)
	return results


## The player's own pictures for a room's walls and floors (RoomTextures).
static func default_textures_root() -> String:
	return DataPaths.media_root("textures")


static func ensure_textures_root() -> void:
	_ensure_root("textures")


## Path to the TV root — the set's channel list (channels.json) lives here, and
## it is where a guide cache or channel logos would go later.
static func default_tv_root() -> String:
	return DataPaths.media_root("tv")


## Create the tv root if it doesn't already exist.
static func ensure_tv_root() -> void:
	_ensure_root("tv")


## Path to the DVDs root — real DVD images (a VIDEO_TS/ folder, or an .iso/.img
## file) live here, played by the libVLC-backed DVDPlayer.
static func default_dvd_root() -> String:
	return DataPaths.media_root("dvd")


## Create the dvd root if it doesn't already exist.
static func ensure_dvd_root() -> void:
	_ensure_root("dvd")


## Scan the dvd root. Each disc is a subfolder containing a VIDEO_TS/ dir, a standalone
## .iso/.img image, or a plain video file (a film downloaded from a media server: the
## player plays it as a video, with no menu), or a playlist of videos that names at least
## one that is there. Returns Array of {path: String, label: String}.
static func scan_dvds() -> Array[Dictionary]:
	var root := default_dvd_root()
	var dir := DirAccess.open(root)
	if not dir:
		return []
	var results: Array[Dictionary] = []
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		var full: String = root.path_join(fname)
		if dir.current_is_dir():
			if DirAccess.dir_exists_absolute(full.path_join("VIDEO_TS")):
				results.append({"path": full, "label": fname})
		elif fname.get_extension().to_lower() in ["iso", "img"] \
				or fname.get_extension().to_lower() in VIDEO_EXTENSIONS:
			results.append({"path": full, "label": fname.get_basename()})
		elif is_playlist(fname) and not playlist_entries(full, VIDEO_EXTENSIONS).is_empty():
			results.append({"path": full, "label": fname.get_basename()})
		fname = dir.get_next()
	dir.list_dir_end()
	results.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a["label"] as String).naturalnocasecmp_to(b["label"] as String) < 0
	)
	return results


## Audio file extensions playable via libVLC (used by the CD/cassette players).
const MUSIC_EXTENSIONS := ["mp3", "flac", "ogg", "wav", "m4a", "aac", "opus", "wma"]


## Root directory for music. Each subfolder is an album (multi-track); loose
## audio files are single-track albums, and a loose playlist is an album of what
## it lists. Sits alongside roms/, videos/, dvd/.
static func default_music_root() -> String:
	return DataPaths.media_root("music")


## Create the music root if it doesn't already exist.
static func ensure_music_root() -> void:
	_ensure_root("music")


## True when the folder contains at least one playable audio file.
static func _dir_has_audio(dir_path: String) -> bool:
	var dir := DirAccess.open(dir_path)
	if not dir:
		return false
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.get_extension().to_lower() in MUSIC_EXTENSIONS:
			dir.list_dir_end()
			return true
		fname = dir.get_next()
	dir.list_dir_end()
	return false


## Scan the music root and return all albums. Each album is either a subfolder
## containing audio files (or a playlist naming some elsewhere), a standalone
## audio file (a single-track album), or a playlist naming at least one track.
## Returns Array of {path: String, label: String}. `music_root` is for the tests.
static func scan_music(music_root := "") -> Array[Dictionary]:
	var root := music_root if music_root != "" else default_music_root()
	var dir := DirAccess.open(root)
	if not dir:
		return []
	var results: Array[Dictionary] = []
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		var full: String = root.path_join(fname)
		if dir.current_is_dir():
			if _dir_has_audio(full) or not music_tracks(full).is_empty():
				results.append({"path": full, "label": fname})
		elif fname.get_extension().to_lower() in MUSIC_EXTENSIONS:
			results.append({"path": full, "label": fname.get_basename()})
		elif is_playlist(fname) and not playlist_entries(full, MUSIC_EXTENSIONS).is_empty():
			results.append({"path": full, "label": fname.get_basename()})
		fname = dir.get_next()
	dir.list_dir_end()
	results.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a["label"] as String).naturalnocasecmp_to(b["label"] as String) < 0
	)
	return results


## Resolve an album path into an ordered list of track file paths. A playlist is
## its audio entries. A folder holding a playlist plays in that playlist's order,
## and otherwise is expanded to its audio files (natural sort); a single file
## yields itself.
static func music_tracks(album_path: String) -> PackedStringArray:
	var tracks := PackedStringArray()
	if album_path.is_empty():
		return tracks
	if DirAccess.dir_exists_absolute(album_path):
		var dir := DirAccess.open(album_path)
		if dir:
			var names: Array[String] = []
			var lists: Array[String] = []
			dir.list_dir_begin()
			var fname := dir.get_next()
			while fname != "":
				if not dir.current_is_dir():
					var ext := fname.get_extension().to_lower()
					if ext in MUSIC_EXTENSIONS:
						names.append(fname)
					elif ext in PLAYLIST_EXTENSIONS:
						lists.append(fname)
				fname = dir.get_next()
			dir.list_dir_end()
			# The first playlist by name that still names a track decides the order.
			# One gone wholly stale falls back to the file names rather than leaving
			# the album silent.
			lists.sort_custom(func(a: String, b: String) -> bool:
				return a.naturalnocasecmp_to(b) < 0)
			for list: String in lists:
				var listed := playlist_entries(album_path.path_join(list), MUSIC_EXTENSIONS)
				if not listed.is_empty():
					return listed
			names.sort_custom(func(a: String, b: String) -> bool:
				return a.naturalnocasecmp_to(b) < 0)
			for n in names:
				tracks.append(album_path.path_join(n))
	elif is_playlist(album_path):
		return playlist_entries(album_path, MUSIC_EXTENSIONS)
	elif FileAccess.file_exists(album_path):
		tracks.append(album_path)
	return tracks


## The playlist (.m3u / .m3u8) that decides an album's tracks, by music_tracks' rule, or
## "" when there is none (the folder's own files, or a single file). For the Debug tab.
static func music_playlist(album_path: String) -> String:
	if album_path.is_empty():
		return ""
	if is_playlist(album_path) and not DirAccess.dir_exists_absolute(album_path):
		return album_path
	if not DirAccess.dir_exists_absolute(album_path):
		return ""
	var lists: Array[String] = []
	for fname in DirAccess.get_files_at(album_path):
		if fname.get_extension().to_lower() in PLAYLIST_EXTENSIONS:
			lists.append(fname)
	lists.sort_custom(func(a: String, b: String) -> bool:
		return a.naturalnocasecmp_to(b) < 0)
	for list: String in lists:
		if not playlist_entries(album_path.path_join(list), MUSIC_EXTENSIONS).is_empty():
			return album_path.path_join(list)
	return ""


## An album's two sides, as a cassette or an LP holds it: the tracks music_tracks plays, cut where the deciding
## playlist (music_playlist) has a `#SIDE B` line. With no playlist, or none with a marker, every track is on side A
## and side B is blank. {a, b: PackedStringArray, playlist: String, marked: bool}. The CD reads music_tracks and
## plays the whole album.
static func music_sides(album_path: String) -> Dictionary:
	var tracks := music_tracks(album_path)
	var playlist := music_playlist(album_path)
	var cut := playlist_side_b_from(playlist, MUSIC_EXTENSIONS) if not playlist.is_empty() else -1
	var marked := cut >= 0
	if not marked:
		cut = tracks.size()
	cut = clampi(cut, 0, tracks.size())
	var out := {"a": tracks.slice(0, cut), "b": tracks.slice(cut), "playlist": playlist, "marked": marked}
	print("[Music] %s: side A %d tracks, side B %d (%s)" % [album_path.get_file(), (out["a"] as PackedStringArray).size(),
		(out["b"] as PackedStringArray).size(), "#SIDE B in %s" % playlist.get_file() if marked else "no #SIDE B marker"])
	return out


## Find a local album (folder or file) in the music root whose basename matches
## `name`, for verify-by-name netplay resolution (albums have no single hash).
## Returns the local path, or "" if the peer doesn't have that album.
static func find_music_album(name: String) -> String:
	if name.is_empty():
		return ""
	var root := default_music_root()
	var dir := DirAccess.open(root)
	if not dir:
		return ""
	var result := ""
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if fname == name:
			result = root.path_join(fname)
			break
		fname = dir.get_next()
	dir.list_dir_end()
	return result


## True when `path` names one entry DIRECTLY inside `root` — the only shape a
## library delete accepts. Everything the media scans list is a direct child of
## its root (a file, an album folder, a VIDEO_TS disc folder), so a path that is
## the root itself, climbs out of it with "..", or reaches into a subfolder is a
## bug upstream and must never reach a recursive remove.
static func is_library_entry(path: String, root: String) -> bool:
	if path.is_empty() or root.is_empty():
		return false
	var entry := path.simplify_path()
	return not entry.get_file().is_empty() \
		and entry.get_base_dir() == root.simplify_path()


## Delete one poster / video / DVD / album from its media root, for good. A
## folder (an album, a VIDEO_TS disc) goes with everything in it — cover art and
## cue sheets included, since nothing else would ever list them again. Returns
## true when the entry is gone afterwards.
static func delete_library_entry(path: String, root: String) -> bool:
	if not is_library_entry(path, root):
		push_warning("[RomLibrary] refusing to delete '%s' — not an entry of '%s'" % [path, root])
		return false
	if DirAccess.dir_exists_absolute(path):
		_remove_tree(path)
		return not DirAccess.dir_exists_absolute(path)
	if FileAccess.file_exists(path):
		_remove_server_leftovers(path, root)
		DirAccess.remove_absolute(path)
	return not FileAccess.file_exists(path)


## What a title kept from a media server leaves beside its entry: the pictures written with it (`Name.png`, ` back`,
## ` spine`, ` disc`, and the `.artv` that says they are ours), and for a downloaded set the episodes its playlist names
## in a folder of this root (the folder too, once empty). Only what the app made: a playlist without
## RemoteMedia.MARKER, or pictures with no `.artv`, belong to the player and stay.
static func _remove_server_leftovers(path: String, root: String) -> void:
	var stem := path.get_basename()
	if is_playlist(path) and RemoteMedia.is_server_made(path):
		var base := path.get_base_dir()
		var folders := {}
		for entry: String in playlist_entries(path, VIDEO_EXTENSIONS + MUSIC_EXTENSIONS):
			if RemoteMedia.is_remote(entry):
				continue
			var file := entry if entry.is_absolute_path() else base.path_join(entry)
			file = file.simplify_path()
			# Only files in a folder of this root: never the root's own files, never one outside it.
			if file.get_base_dir().get_base_dir() == root.simplify_path() and FileAccess.file_exists(file):
				DirAccess.remove_absolute(file)
				folders[file.get_base_dir()] = true
		for folder: String in folders:
			var dir := DirAccess.open(folder)
			if dir != null and dir.get_files().is_empty() and dir.get_directories().is_empty():
				DirAccess.remove_absolute(folder)
	if FileAccess.file_exists(stem + ".artv"):
		for suffix: String in ["", " back", " spine", " disc"]:
			if FileAccess.file_exists(stem + suffix + ".png"):
				DirAccess.remove_absolute(stem + suffix + ".png")
		DirAccess.remove_absolute(stem + ".artv")


## A linked folder is unlinked, never walked: the music it points at lives
## somewhere this library does not own.
static func _remove_tree(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	if dir.is_link(path):
		DirAccess.remove_absolute(path)
		return
	dir.include_hidden = true
	for f: String in dir.get_files():
		DirAccess.remove_absolute(path.path_join(f))
	for d: String in dir.get_directories():
		_remove_tree(path.path_join(d))
	DirAccess.remove_absolute(path)


## Root directory for mod packs, beside roms/ and books/ in the same files root.
##
## On Android this is the EXTERNAL tree on purpose, so a mod can be `adb push`ed
## like a ROM. The app only ever reads from here — see ensure_mods_root.
static func default_mods_root() -> String:
	return DataPaths.media_root("mods")


## Create the mods root if it doesn't already exist, and report whether it is
## there afterwards.
##
## Unlike its siblings this one TOLERATES failure rather than warning about it.
## A directory created by `adb push` under Android/data is 0770 owned by shell,
## with a group the app is not in, so the app cannot create anything inside one
## and make_dir_recursive_absolute can fail on a folder that is perfectly
## readable. Since mods are only ever read, that is not an error worth shouting
## about — the scan below works fine either way.
static func ensure_mods_root() -> bool:
	return _ensure_root("mods")


## Create one of the player's folders if it is not already there.
##
## Quiet when it exists, which is the common case and was not the old
## behaviour: make_dir_recursive_absolute answers OK for a directory that is
## already present, so seven copies of this printed "Ensured <x> root" every
## time anything asked, whether or not anything had happened.
##
## Returns whether the folder is now usable. Only the mods caller reads it --
## the rest are called at startup for their effect -- but a helper that
## swallowed the answer would have to be rewritten the first time another one
## cared.
static func _ensure_root(sub: String) -> bool:
	var path := DataPaths.media_root(sub)
	if DirAccess.dir_exists_absolute(path):
		return true
	var err := DirAccess.make_dir_recursive_absolute(path)
	if err == OK:
		print("[RomLibrary] Created %s root: %s" % [sub, path])
		return true
	push_warning("[RomLibrary] Failed to create %s root '%s' (err %d)"
		% [sub, path, err])
	return false


## Every mod container in the mods root, sorted by name.
## Returns Array of {path: String, label: String}.
static func scan_mods() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var root := default_mods_root()
	var dir := DirAccess.open(root)
	if dir == null:
		return out
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir():
			var ext := fname.get_extension().to_lower()
			if ext == "zip" or ext == "pck":
				out.append({"path": root.path_join(fname), "label": fname})
		fname = dir.get_next()
	dir.list_dir_end()
	out.sort_custom(func(a, b): return str(a["label"]).naturalnocasecmp_to(str(b["label"])) < 0)
	return out
