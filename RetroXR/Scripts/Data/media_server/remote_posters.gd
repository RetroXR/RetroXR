## Pictures from a server (Jellyfin, Subsonic / Navidrome, Kavita, Komga) as posters.
##
## A Poster reads a LOCAL image file (`Image.load_from_file`, so the extension must name the
## format), so a picture the player picks on a server is written once as a PNG under
## `user://remote_media/posters/` and that path goes to the spawn. The file is named from the
## server, the item, the picture's tag and a readable label, so the same picture picked twice
## is one file and a changed picture (a new tag) is a new one.
##
##   Jellyfin  Primary (the poster / cover), Backdrop (the wide art), as the item has them;
##             a season or episode with none wears its show's (RemoteArt.source_of)
##   Subsonic  coverArt: an album's cover, a song's album's, an artist's picture
##   Kavita    a series' or a book's cover, as the Books tab's list already holds it on disk
##   Komga     the same
##
## Nothing here knows about the menu: a path comes back, "" when the server had no picture.
class_name RemotePosters
extends RefCounted

const ROOT := "user://remote_media/posters"
## A poster is a sheet on a wall: the Poster object caps what it keeps resident at 2048 (1024 on a Quest).
const MAX_SIDE := 2048
## What a Jellyfin or Subsonic picture is asked for at: sharp on a wall, small enough for a Quest.
const FETCH_WIDTH := 1024
const TYPE_PRIMARY := "Primary"
const TYPE_BACKDROP := "Backdrop"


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
	if FileAccess.file_exists(file):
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
	if FileAccess.file_exists(file):
		return file
	var image := RemoteArt.decode(FileAccess.get_file_as_bytes(source))
	if image == null:
		print("[RemotePosters] %s: the cover of '%s' is not an image Godot reads" % [server, label])
		return ""
	return _write(image, file)


## `<server>_<readable>_<hash>.png`: the label makes the file findable by a person, the hash makes it unique.
static func _file_for(server: String, identity: String, label: String) -> String:
	var readable := label.validate_filename().strip_edges().left(40).strip_edges()
	if readable.is_empty():
		readable = "poster"
	return ROOT.path_join("%s_%s_%s.png" % [server, readable, identity.md5_text().left(10)])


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
