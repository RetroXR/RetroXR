## RommDiscArt — a RomM game's own pictures, filed as the labels of its disc or floppy.
##
## A CD-ROM or a floppy downloaded from RomM used to arrive bare: no cover on its case, a title in text on its
## disc or disk label, until ScreenScraper's scrape (rate-limited, and not every game is in it) got round to it.
## The server already holds pictures for the game, so the download takes them as it finishes, the way a Jellyfin
## film's cover, back and disc picture are written beside its tape (RemoteArt):
##
##   a disc    box_front (the cover), box_back, box_side, label (the disc itself)
##   a floppy  label
##
## into <roms>/<systemid>/media/<slot>/<rom stem>.<ext>, the slots the scraper writes and every consumer already
## reads. **Only a slot with no picture yet is written** (a scrape or a player's own file is never replaced here; a
## later scrape replaces ours as it replaces any, which is what it should: its disc scans are the real thing).
##
## What RomM holds, per slot, in the order tried (a candidate that is missing, will not download or will not decode
## is skipped and the next one is tried; the slot stays empty when none is left, and the object's own title text
## stands in, as a film's painted label does):
##
##   box_front  box2d of ScreenScraper / LaunchBox / ES-DE gamelist, then the cover (large, small)
##   box_back   box2d_back of the same three
##   box_side   box2d_side of the same three
##   label      the "physical" picture of the same three (the disc's or the cartridge's own scan), then
##              a DISC: the cover, cut to its centred square (a disc takes its picture full to the rim)
##              a FLOPPY: the cover only when it is landscape (a portrait cover on a label is a stamp)
##
## Only pictures the SERVER holds are used: a provider's own `*_url` points at ScreenScraper's / LaunchBox's host
## (or a file:// on the machine that scanned), and fetching those would hand a third party the player's IP for a
## picture the server has already kept.
##
## The server's records come from ONE GET /api/roms/{id} (the list the library is synced from keeps only the
## cover, deliberately: 59 000 rows of provider blobs bloat the index). Everything here is best effort and logs
## `[RommArt]`; nothing in it ever fails a download.
class_name RommDiscArt
extends RefCounted

## Where RomM serves its stored pictures; a provider's `*_path` is relative to it.
const RESOURCES := "/assets/romm/resources/"
## The providers whose records carry picture paths, best first.
const PROVIDERS: Array[String] = ["ss_metadata", "launchbox_metadata", "gamelist_metadata"]
## Smaller than this is an error page, not a picture.
const MIN_BYTES := 512
## A landscape picture on a floppy's label: at least this wide for its height.
const LANDSCAPE_ASPECT := 1.0
const EXTENSIONS: Array[String] = ["png", "jpg", "jpeg", "webp"]

const KIND_DISC := "disc"
const KIND_FLOPPY := "floppy"

## How a candidate is made fit for its slot.
const FIT_NONE := ""
const FIT_SQUARE := "square"
const FIT_LANDSCAPE := "landscape"

const _DISC_SLOTS: Array[String] = ["box_front", "box_back", "box_side", "label"]
const _FLOPPY_SLOTS: Array[String] = ["label"]


## "disc", "floppy" or "" for a game of `systemid` named `file_name` (RomM's fs_name: its extension, when it has
## one that names the medium). Arcade boards and their discs are the cabinet's, not a label's.
static func kind_of(systemid: String, file_name: String) -> String:
	if systemid.is_empty() or file_name.is_empty():
		return ""
	if ArcadeProfiles.is_cabinet_system(systemid) or ArcadeProfiles.is_arcade_system(systemid) \
			or ArcadeDiscs.applies(systemid):
		return ""
	match MediaForm.kind_for(systemid, file_name):
		MediaForm.KIND_DISC:
			return KIND_DISC
		MediaForm.KIND_FLOPPY, MediaForm.KIND_FLOPPY_525, MediaForm.KIND_FLOPPY_3:
			return KIND_FLOPPY
	return ""


## The slots a game of this kind gets pictures for.
static func slots_for(kind: String) -> Array[String]:
	match kind:
		KIND_DISC:
			return _DISC_SLOTS
		KIND_FLOPPY:
			return _FLOPPY_SLOTS
	var none: Array[String] = []
	return none


## A path on the RomM server for a path the server's record carries, or "": relative ones live under RESOURCES,
## absolute ones must already be the server's /assets, and anything addressed to another host (a scheme, `//`),
## walking up (`..`) or empty is nothing.
static func server_path(raw: Variant) -> String:
	if not raw is String:
		return ""
	var path := (raw as String).strip_edges()
	if path.is_empty() or path.contains("://") or path.begins_with("//") or path.begins_with("file:") \
			or path.contains(".."):
		return ""
	if path.begins_with("/"):
		if not path.begins_with("/assets/"):
			return ""
	else:
		path = RESOURCES + path.trim_prefix("./")
	return path.replace(" ", "%20")


## What the server holds for a game, as {slot: [{path, via, fit}]}: the candidates of each slot of `kind` in the
## order they are tried. A slot with none is left out. `rom` is the server's record of the game. A Wii disc's label
## takes no cover: with no scan of its own it wears WiiDiscLabel's print template (Disc._show_label_art).
static func plan(rom: Dictionary, kind: String, systemid: String = "") -> Dictionary:
	var out := {}
	var slots := slots_for(kind)
	if slots.is_empty():
		return out
	var covers := _covers(rom)
	var want: Dictionary = {}
	want["box_front"] = _from_providers(rom, "box2d_path") + covers
	want["box_back"] = _from_providers(rom, "box2d_back_path")
	want["box_side"] = _from_providers(rom, "box2d_side_path")
	var label := _from_providers(rom, "physical_path")
	for cover: Dictionary in (covers if systemid != "wii" else []):
		var c: Dictionary = cover.duplicate()
		c["fit"] = FIT_SQUARE if kind == KIND_DISC else FIT_LANDSCAPE
		label.append(c)
	want["label"] = label
	for slot: String in slots:
		var found := _unique(want.get(slot, []))
		if not found.is_empty():
			out[slot] = found
	return out


static func _from_providers(rom: Dictionary, key: String) -> Array:
	var out: Array = []
	for provider: String in PROVIDERS:
		var record: Variant = rom.get(provider)
		if not record is Dictionary:
			continue
		var path := server_path((record as Dictionary).get(key))
		if not path.is_empty():
			out.append({"path": path, "via": provider.trim_suffix("_metadata"), "fit": FIT_NONE})
	return out


static func _covers(rom: Dictionary) -> Array:
	var out: Array = []
	for key: String in ["path_cover_large", "path_cover_small"]:
		var path := server_path(rom.get(key))
		if not path.is_empty():
			out.append({"path": path, "via": "cover", "fit": FIT_NONE})
	return out


## The candidates with the same picture once (RomM's large and small cover can be one path).
static func _unique(candidates: Array) -> Array:
	var seen := {}
	var out: Array = []
	for item: Variant in candidates:
		var candidate := item as Dictionary
		var key := "%s|%s" % [str(candidate["path"]).get_slice("?", 0), str(candidate.get("fit", ""))]
		if seen.has(key):
			continue
		seen[key] = true
		out.append(candidate)
	return out


## "png", "jpg" or "webp" for a picture's first bytes, "" for anything else (an error page, a video).
static func sniff_ext(bytes: PackedByteArray) -> String:
	if bytes.size() >= 8 and bytes[0] == 0x89 and bytes[1] == 0x50 and bytes[2] == 0x4E and bytes[3] == 0x47:
		return "png"
	if bytes.size() >= 3 and bytes[0] == 0xFF and bytes[1] == 0xD8 and bytes[2] == 0xFF:
		return "jpg"
	if bytes.size() >= 12 and bytes.slice(0, 4).get_string_from_ascii() == "RIFF" \
			and bytes.slice(8, 12).get_string_from_ascii() == "WEBP":
		return "webp"
	return ""


## The picture in `bytes` made fit for its slot, as {"ext", "bytes"} (the original bytes untouched unless the fit
## cuts it), or {} when it will not decode or does not suit (a portrait cover for a floppy's label).
static func prepare(bytes: PackedByteArray, fit: String) -> Dictionary:
	var ext := sniff_ext(bytes)
	if ext.is_empty():
		return {}
	var img := Image.new()
	var err := ERR_FILE_UNRECOGNIZED
	match ext:
		"png":
			err = img.load_png_from_buffer(bytes)
		"jpg":
			err = img.load_jpg_from_buffer(bytes)
		"webp":
			err = img.load_webp_from_buffer(bytes)
	if err != OK or img.is_empty():
		return {}
	match fit:
		FIT_LANDSCAPE:
			if float(img.get_width()) < float(img.get_height()) * LANDSCAPE_ASPECT:
				return {}
		FIT_SQUARE:
			var side := mini(img.get_width(), img.get_height())
			if img.get_width() != img.get_height():
				var cut := img.get_region(Rect2i((img.get_width() - side) / 2, (img.get_height() - side) / 2, side, side))
				return {"ext": "png", "bytes": cut.save_png_to_buffer()}
	return {"ext": ext, "bytes": bytes}


## Is there a picture in this slot for the game already (any extension)?
static func slot_filled(rom_dir: String, slot: String, stem: String) -> bool:
	for ext: String in EXTENSIONS:
		if FileAccess.file_exists(rom_dir.path_join("media").path_join(slot).path_join("%s.%s" % [stem, ext])):
			return true
	return false


## Write a picture into a slot as `stem`.`ext`, whole or not at all. Returns the path, or "".
static func write_slot(rom_dir: String, slot: String, stem: String, ext: String, bytes: PackedByteArray) -> String:
	var dir := rom_dir.path_join("media").path_join(slot)
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		push_warning("[RommArt] cannot make the %s folder" % slot)
		return ""
	var dest := dir.path_join("%s.%s" % [stem, ext])
	var part := dest + ".part"
	var file := FileAccess.open(part, FileAccess.WRITE)
	if file == null:
		push_warning("[RommArt] cannot write the %s picture (error %d)" % [slot, FileAccess.get_open_error()])
		return ""
	file.store_buffer(bytes)
	var failed := file.get_error() != OK
	file.close()
	if failed or DirAccess.rename_absolute(part, dest) != OK:
		DirAccess.remove_absolute(part)
		push_warning("[RommArt] the %s picture could not be saved" % slot)
		return ""
	return dest


## Worker thread. Fetch what the server holds for game `rom_id` and file it into the empty slots of `kind` under
## `rom_dir`, named after `launch_path`. A slot counts as filled when ANY of `look_in` (every folder the system's
## games live under, RomLibrary.rom_dirs_for_system, read on the main thread) has a picture in it: the readers search
## them all with the primary first, so a picture written beside a scrape in an alias folder would win over it. Returns {slot: via} for every slot written (empty when there is nothing
## to do, the server would not say, or every slot was filled). Never fails the download that called it.
static func fetch(base_url: String, headers: PackedStringArray, rom_id: int, kind: String, rom_dir: String,
		launch_path: String, abort: Callable = Callable(), systemid: String = "",
		look_in: PackedStringArray = PackedStringArray()) -> Dictionary:
	var written := {}
	var stem := RomLibrary.content_stem(launch_path)
	if stem.is_empty() or rom_dir.is_empty():
		return written
	if slots_for(kind).is_empty():
		return written
	var empty: Array[String] = []
	var dirs := PackedStringArray([rom_dir])
	for dir: String in look_in:
		if not dirs.has(dir):
			dirs.append(dir)
	for slot: String in slots_for(kind):
		var filled := false
		for dir: String in dirs:
			if slot_filled(dir, slot, stem):
				filled = true
				break
		if not filled:
			empty.append(slot)
	if empty.is_empty():
		print("[RommArt] %s: its pictures are there already" % stem)
		return written
	var http := RommHttp.new()
	if http.open(base_url, abort) != RommHttp.Result.OK:
		push_warning("[RommArt] %s: cannot reach the server for its pictures" % stem)
		return written
	var resp := http.get_json("/api/roms/%d" % rom_id, headers, abort)
	if int(resp["result"]) != RommHttp.Result.OK or not resp["data"] is Dictionary:
		http.close()
		push_warning("[RommArt] %s: the server did not give the game's record (result %d)" % [stem, int(resp["result"])])
		return written
	var candidates := plan(resp["data"] as Dictionary, kind, systemid)
	var tried := {}
	for slot: String in empty:
		var list: Array = candidates.get(slot, [])
		if list.is_empty():
			print("[RommArt] %s: the server has no picture for %s" % [stem, slot])
			continue
		for item: Variant in list:
			if abort.is_valid() and abort.call():
				http.close()
				return written
			var candidate := item as Dictionary
			var path := str(candidate["path"])
			var got: PackedByteArray = tried.get(path, PackedByteArray())
			if not tried.has(path):
				got = _download(http, base_url, path, abort)
				tried[path] = got
			var made: Dictionary = {}
			if got.size() >= MIN_BYTES:
				made = prepare(got, str(candidate.get("fit", "")))
			if made.is_empty():
				print("[RommArt] %s: %s from %s is no use for %s, next" % [stem, path.get_file().get_slice("?", 0),
					candidate["via"], slot])
				continue
			var saved := write_slot(rom_dir, slot, stem, str(made["ext"]), made["bytes"])
			if saved.is_empty():
				continue
			written[slot] = str(candidate["via"])
			print("[RommArt] %s: %s <- %s (%s, %d KB)" % [stem, slot, candidate["via"], made["ext"],
				(made["bytes"] as PackedByteArray).size() / 1024])
			break
	http.close()
	return written


## One picture off the server's /assets (no authorization: nginx serves them straight off disk), or empty.
## A redirect, an error code or a dropped connection is empty too, and the connection is opened again when a
## failure left it unusable.
static func _download(http: RommHttp, base_url: String, path: String, abort: Callable) -> PackedByteArray:
	var part := "user://romm_art_%d.part" % OS.get_thread_caller_id()
	var file := FileAccess.open(part, FileAccess.WRITE_READ)
	if file == null:
		return PackedByteArray()
	var out := http.download_to_file(path, PackedStringArray(), file, Callable(), abort)
	var bytes := PackedByteArray()
	if int(out["result"]) == RommHttp.Result.OK:
		file.seek(0)
		bytes = file.get_buffer(file.get_length())
	file.close()
	DirAccess.remove_absolute(part)
	if int(out["result"]) != RommHttp.Result.OK and not http.is_open():
		http.open(base_url, abort)
	return bytes
