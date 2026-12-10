## Pictures from a server (Jellyfin, Subsonic / Navidrome, Kavita, Komga, RomM) as posters.
##
## A Poster reads a LOCAL image file (`Image.load_from_file`, so the extension must name the
## format), so a picture the player picks on a server is written once as a PNG under
## the player's `posters/` folder (`root()`, the one the Posters tab lists as local files: a poster is a
## single picture the player owns, not streamed data, so it can be renamed, replaced or deleted there)
## and that path goes to the spawn. The file is named from the server, the item, the picture's tag and a
## readable label, so the same picture picked twice is one file and a changed picture (a new tag) is a
## new one. Posters made before 2026-12-10 lived in `LEGACY_ROOT` (the app's cache) and still open from
## there (a room saved them by path); asked for again, one is COPIED into the folder, never moved.
##
##   Jellyfin  Primary (the poster / cover), Backdrop (the wide art), as the item has them;
##             a season or episode with none wears its show's (RemoteArt.source_of)
##   Subsonic  coverArt: an album's cover, a song's album's, an artist's picture
##   Kavita    a series' or a book's cover, as the Books tab's list already holds it on disk
##   Komga     the same
##   RomM      a game's cover (its large one), off the server's /assets
##
## Nothing here knows about the menu: a path comes back, "" when the server had no picture.
class_name RemotePosters
extends RefCounted

## Where posters were written before they went into the library; read, and copied from, never written.
const LEGACY_ROOT := "user://remote_media/posters"
## A poster is a sheet on a wall: the Poster object caps what it keeps resident at 2048 (1024 on a Quest).
const MAX_SIDE := 2048
## What a Jellyfin or Subsonic picture is asked for at: sharp on a wall, small enough for a Quest.
const FETCH_WIDTH := 1024
const TYPE_PRIMARY := "Primary"
const TYPE_BACKDROP := "Backdrop"


## The player's posters folder (<data root>/posters).
static func root() -> String:
	return RomLibrary.default_posters_root()


## The picture types `item` can give as a poster, best first: ["Primary", "Backdrop"] for a
## Jellyfin film with both, ["Primary"] for a Subsonic album (its cover), [] for none.
static func types_of(item: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var art: Dictionary = RemoteArt.source_of(item).art
	if art.has("Primary") or art.has("cover"):
		out.append(TYPE_PRIMARY)
	if art.has("Backdrop"):
		out.append(TYPE_BACKDROP)
	return out


## Coroutine. The poster file for `item`'s picture of `type`, written if it is not on disk yet.
## "" when the item has none or the server will not hand it over. `host` parents the HTTP requests.
static func from_item(host: Node, item: Dictionary, type := TYPE_PRIMARY) -> String:
	var src := RemoteArt.source_of(item)
	var art: Dictionary = src.art
	var subsonic := str(item.get("server", "")) == "subsonic"
	var tag := str(art.get("cover", "")) if subsonic else str(art.get(type, ""))
	if tag.is_empty():
		print("[RemotePosters] '%s' has no %s picture" % [item.get("title", "?"), type])
		return ""
	var server := "subsonic" if subsonic else "jellyfin"
	var file := _file_for(server, "%s_%s_%s" % [src.id, type, tag], str(item.get("title", "")))
	if _have(file):
		return file
	var tmp := RemoteArt._tmp_path()
	var res: Dictionary
	if subsonic:
		res = await SubsonicClient.download(host, RemoteMedia.subsonic_config(), "getCoverArt",
			{"id": tag, "size": FETCH_WIDTH}, tmp)
	else:
		res = await JellyfinClient.download(host, RemoteMedia.jellyfin_config(),
			JellyfinClient.image_endpoint(str(src.id), type, tag, FETCH_WIDTH), tmp)
	var image := RemoteArt._take(tmp, res)
	if image == null:
		print("[RemotePosters] %s gave no %s picture for '%s'" % [server, type, item.get("title", "?")])
		return ""
	return _write(image, file)


## The poster file for a cover a browser already holds on disk (Kavita's and Komga's `.img`,
## whatever format the server sent): decoded and written as a PNG. "" for a file that is no image.
static func from_cover_file(source: String, server: String, key: String, label: String) -> String:
	if source.is_empty() or not FileAccess.file_exists(source):
		print("[RemotePosters] %s: no cover file for '%s'" % [server, label])
		return ""
	var file := _file_for(server, "%s_%d" % [key, FileAccess.get_modified_time(source)], label)
	if _have(file):
		return file
	var image := RemoteArt.decode(FileAccess.get_file_as_bytes(source))
	if image == null:
		print("[RemotePosters] %s: the cover of '%s' is not an image Godot reads" % [server, label])
		return ""
	return _write(image, file)


## Coroutine. The poster file for a RomM game's cover (`entry` is its index row: id, cover_large, cover_small), written
## as a PNG; "" when the game has no cover or the server will not hand it over. RomM serves covers off /assets with
## no sign-in (RommArtCache), so none is sent. `host` parents the request.
static func from_romm(host: Node, base_url: String, entry: Dictionary, label: String) -> String:
	var cover := str(entry.get("cover_large", ""))
	if cover.is_empty():
		cover = str(entry.get("cover_small", ""))
	if cover.is_empty() or base_url.is_empty():
		print("[RemotePosters] romm: '%s' has no cover" % label)
		return ""
	var file := _file_for("romm", "%d_%s" % [int(entry.get("id", 0)), cover], label)
	if _have(file):
		return file
	var tmp := RemoteArt._tmp_path()
	var http := HTTPRequest.new()
	http.use_threads = true
	http.timeout = 30.0
	http.download_file = tmp
	host.add_child(http)
	var url := RommArtCache.cover_url(base_url, cover)
	if http.request(url) != OK:
		http.queue_free()
		print("[RemotePosters] romm: could not ask for the cover of '%s' (%s)" % [label, url])
		return ""
	var res: Array = await http.request_completed
	http.queue_free()
	if int(res[0]) != HTTPRequest.RESULT_SUCCESS or int(res[1]) < 200 or int(res[1]) >= 300:
		DirAccess.remove_absolute(tmp)
		print("[RemotePosters] romm: the cover of '%s' came back result %d, HTTP %d" % [label, int(res[0]), int(res[1])])
		return ""
	var image := RemoteArt._take(tmp, {"ok": true})
	if image == null:
		print("[RemotePosters] romm: the cover of '%s' is not an image Godot reads" % label)
		return ""
	return _write(image, file)


## `<server>_<readable>_<hash>.png`: the label makes the file findable by a person, the hash makes it unique.
static func _file_for(server: String, identity: String, label: String) -> String:
	var readable := label.validate_filename().strip_edges().left(40).strip_edges()
	if readable.is_empty():
		readable = "poster"
	return root().path_join("%s_%s_%s.png" % [server, readable, identity.md5_text().left(10)])


## Is the poster `file` in the folder: there, or copied in now from LEGACY_ROOT (same name)?
static func _have(file: String) -> bool:
	if FileAccess.file_exists(file):
		return true
	var legacy := LEGACY_ROOT.path_join(file.get_file())
	if not FileAccess.file_exists(legacy):
		return false
	DirAccess.make_dir_recursive_absolute(file.get_base_dir())
	if DirAccess.copy_absolute(legacy, file) != OK:
		print("[RemotePosters] could not copy %s into the posters folder" % file.get_file())
		return false
	print("[RemotePosters] %s copied into the posters folder" % file.get_file())
	return true


static func _write(image: Image, file: String) -> String:
	if image.get_width() > MAX_SIDE or image.get_height() > MAX_SIDE:
		var factor := float(MAX_SIDE) / float(maxi(image.get_width(), image.get_height()))
		image.resize(maxi(1, int(round(image.get_width() * factor))), maxi(1, int(round(image.get_height() * factor))),
			Image.INTERPOLATE_LANCZOS)
	DirAccess.make_dir_recursive_absolute(file.get_base_dir())
	if image.save_png(file) != OK:
		push_warning("[RemotePosters] could not write %s" % file)
		return ""
	print("[RemotePosters] wrote %s (%dx%d)" % [file.get_file(), image.get_width(), image.get_height()])
	return file
