## Keeping a server's film, series or album on this device: the files come down into
## the library's own folders as ordinary local media (a downloaded item is then
## nothing special: deleting it, saving a scene with it and netplay work as for any
## file), laid out as the same CARRIERS a stream would be made of (RemoteCarriers.plan):
##
##   Videos / DVDs   a film: `<root>/<Title>.<ext>`; a season or series: a folder of its
##                   episodes and `<root>/<Carrier title>.m3u` naming them (a tape or
##                   disc of several recordings), one per carrier
##   Cassettes / CDs a single song: `<music>/<Title>.<ext>`; an album, a playlist: a
##                   folder `<music>/<Carrier title>/NN Title.<ext>` (what the library
##                   calls an album) with `cover.png`
##
## The original file is what comes down (Jellyfin `/Items/{id}/Download`, Subsonic
## `download`), so chapters, subtitles and menus a file holds are kept. A file's
## extension is the server's container name when the library lists it, else a name
## libVLC still opens by content.
class_name RemoteDownloads
extends RefCounted

const FALLBACK_VIDEO := "mkv"
const FALLBACK_AUDIO := "mp3"
## Less free space than this on the drive and a download does not start.
const MIN_FREE_VIDEO := 1 << 30
const MIN_FREE_AUDIO := 64 << 20


## A suite points the downloads at a scratch folder (it holds the three roots as subfolders).
static var test_root := ""
## And says how much room the drive has, in bytes; -1 asks the drive.
static var test_space := -1


static func root_for(kind: String) -> String:
	if not test_root.is_empty():
		return test_root.path_join("music" if is_audio(kind) else ("dvd" if kind == MediaSplitter.DVD else "videos"))
	match kind:
		MediaSplitter.VHS:
			return RomLibrary.default_videos_root()
		MediaSplitter.DVD:
			return RomLibrary.default_dvd_root()
	return RomLibrary.default_music_root()


static func is_audio(kind: String) -> bool:
	return kind == MediaSplitter.CD or kind == MediaSplitter.CASSETTE or kind == MediaSplitter.RECORD


## The extension a downloaded entry is kept under.
static func ext_for(entry: Dictionary, kind: String) -> String:
	var ext := str(entry.get("ext", "")).to_lower()
	var allowed: Array = RomLibrary.MUSIC_EXTENSIONS if is_audio(kind) else RomLibrary.VIDEO_EXTENSIONS
	if ext == "m4v":
		ext = "mp4"
	if ext in allowed:
		return ext
	var fallback := FALLBACK_AUDIO if is_audio(kind) else FALLBACK_VIDEO
	print("[RemoteDownloads] container '%s' is not one the library lists; kept as .%s (libVLC opens by content)" % [ext, fallback])
	return fallback


## Coroutine. Download `entries` of `item` as carriers of `kind`. `progress` is
## called as (entries_done, entries_total, file_done_bytes, file_total_bytes).
## {ok, error, paths: [the carriers' local paths, what the tab's list shows]}. A
## carrier that fails is left out, its partial file removed; `error` names the first.
static func download(host: Node, item: Dictionary, kind: String, entries: Array,
		progress: Callable = Callable()) -> Dictionary:
	var root := root_for(kind)
	DirAccess.make_dir_recursive_absolute(root)
	var dir := DirAccess.open(root)
	var need := MIN_FREE_AUDIO if is_audio(kind) else MIN_FREE_VIDEO
	var free := test_space
	if free < 0 and dir != null:
		free = int(dir.get_space_left())
	if free >= 0 and free < need:
		print("[RemoteDownloads] '%s' not started: %s free in %s, %s needed" % [
			RemoteCarriers.title_of(item), ByteSize.human(free), root, ByteSize.human(need)])
		return {"ok": false, "error": "not enough free space on this device (%s needed)" % ByteSize.human(need), "paths": []}
	var carriers := RemoteCarriers.plan(RemoteCarriers.title_of(item), entries, kind)
	var total := entries.size()
	# A lambda takes a copy of a plain variable: the count is read through this.
	var state := {"done": 0}
	var paths: Array[String] = []
	var first_error := ""
	for carrier: Dictionary in carriers:
		var res := await _one(host, item, kind, carrier, root, func(file_done: int, file_total: int) -> void:
			if progress.is_valid():
				progress.call(int(state.done), total, file_done, file_total))
		state.done = int(state.done) + (carrier.entries as Array).size()
		if res.ok:
			paths.append(str(res.path))
		elif first_error.is_empty():
			first_error = str(res.error)
	print("[RemoteDownloads] '%s': %d of %d carrier(s) kept in %s%s" % [RemoteCarriers.title_of(item), paths.size(),
		carriers.size(), root, (" (" + first_error + ")") if not first_error.is_empty() else ""])
	return {"ok": not paths.is_empty() and first_error.is_empty(), "error": first_error, "paths": paths}


static func _one(host: Node, item: Dictionary, kind: String, carrier: Dictionary, root: String,
		on_file: Callable) -> Dictionary:
	var title := str(carrier.title)
	var name := RemoteMedia.safe_name(title)
	var entries: Array = carrier.entries
	var audio := is_audio(kind)
	var single := entries.size() == 1
	var folder := root.path_join(name)
	var shown := ""      # what the tab lists
	var cover_stem := "" # the front picture's stem
	var files: Array[String] = []
	if single:
		var file := root.path_join("%s.%s" % [name, ext_for(entries[0], kind)])
		files.append(file)
		shown = file
		cover_stem = root.path_join(name)
	else:
		DirAccess.make_dir_recursive_absolute(folder)
		for i in entries.size():
			files.append(folder.path_join("%02d %s.%s" % [i + 1, RemoteMedia.safe_name(str(entries[i].title)),
				ext_for(entries[i], kind)]))
		# An album is its folder; a set of episodes is the playlist naming them.
		shown = folder if audio else root.path_join(name + ".m3u")
		cover_stem = folder.path_join("cover") if audio else root.path_join(name)
	# Only what THIS call fetched goes on a failure: an episode kept by an earlier try stays.
	var fetched: Array[String] = []
	for i in entries.size():
		if _has_bytes(files[i]):
			continue
		fetched.append(files[i])
		var res := await _fetch(host, item, entries[i], files[i], on_file)
		if not res.ok:
			# Nothing half-kept: this call's files go, the failed one's partial file with them.
			for f in fetched:
				DirAccess.remove_absolute(f)
			print("[RemoteDownloads] '%s' failed at %d of %d; removed %d file(s) of this try, kept %d from before" % [
				title, i + 1, entries.size(), fetched.size(), i + 1 - fetched.size()])
			return {"ok": false, "error": "%s: %s" % [title, res.error], "path": ""}
	if not audio and not single:
		var text := "#EXTM3U\n%s\n#PLAYLIST:%s\n" % [RemoteMedia.MARKER, title.replace("\n", " ")]
		for i in entries.size():
			if i == int(carrier.side_b_from):
				text += "#SIDE B\n"
			text += "#EXTINF:%d,%s\n%s\n" % [int(float(entries[i].seconds)), str(entries[i].title).replace("\n", " "),
				"%s/%s" % [name, files[i].get_file()]]
		var f := FileAccess.open(shown, FileAccess.WRITE)
		if f == null:
			return {"ok": false, "error": "%s: could not write the playlist" % title, "path": ""}
		f.store_string(text)
		f.close()
	# Pictures: beside the file or playlist, `cover.png` inside an album's folder.
	await RemoteArt.write_sidecars(host, kind, item, cover_stem + ".m3u")
	if audio and not single:
		for pair: Array in [[" back", "back"], [" spine", "spine"]]:
			var from: String = cover_stem + str(pair[0]) + ".png"
			if FileAccess.file_exists(from):
				DirAccess.rename_absolute(from, folder.path_join(str(pair[1]) + ".png"))
	return {"ok": true, "error": "", "path": shown}


## A file already there with something in it (opened, never read: an episode is gigabytes).
static func _has_bytes(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	return f != null and f.get_length() > 0


static func _fetch(host: Node, item: Dictionary, entry: Dictionary, file: String, on_file: Callable) -> Dictionary:
	var id := RemoteMedia.id_of(str(entry.path))
	var res: Dictionary
	if str(item.get("server", "")) == "subsonic":
		res = await SubsonicClient.download(host, RemoteMedia.subsonic_config(), "download", {"id": id}, file,
			func(received: int, total: int) -> void: on_file.call(received, total))
		return {"ok": res.ok, "error": SubsonicClient.describe_error(res)}
	res = await JellyfinClient.download(host, RemoteMedia.jellyfin_config(), "/Items/%s/Download" % id, file,
		func(received: int, total: int) -> void: on_file.call(received, total))
	return {"ok": res.ok, "error": JellyfinClient.describe_error(res)}
