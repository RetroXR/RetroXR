## What a Subsonic-API server (Navidrome, Airsonic, gonic) holds, as the same plain
## items JellyfinCatalog gives (see its header for the shape; kinds here are
## artist | album | playlist | song, and `art` is {cover: <coverArt id>} -- the id
## is the server's own, never made up).
class_name SubsonicCatalog
extends RefCounted

const PAGE := 100


## The artists, flattened out of the server's alphabetical indexes.
static func artists(host: Node, cfg: SubsonicConfig) -> Dictionary:
	var res: Dictionary = await SubsonicClient.request_json(host, cfg, "getArtists")
	if not res.ok:
		return {"ok": false, "error": SubsonicClient.describe_error(res), "items": [], "more": false}
	var out: Array = []
	var indexes: Variant = (res.data as Dictionary).get("artists", {})
	if indexes is Dictionary:
		for index: Variant in SubsonicClient.list_of((indexes as Dictionary).get("index")):
			for raw: Variant in SubsonicClient.list_of((index as Dictionary).get("artist")):
				if raw is Dictionary:
					out.append(_artist(raw as Dictionary))
	return {"ok": true, "error": "", "items": out, "more": false}


## Albums, newest-first-agnostic: alphabetical by name, a page of PAGE at a time.
static func albums(host: Node, cfg: SubsonicConfig, page := 0) -> Dictionary:
	var res: Dictionary = await SubsonicClient.request_json(host, cfg, "getAlbumList2",
		{"type": "alphabeticalByName", "size": PAGE, "offset": page * PAGE})
	if not res.ok:
		return {"ok": false, "error": SubsonicClient.describe_error(res), "items": [], "more": false}
	var out: Array = []
	var list: Variant = (res.data as Dictionary).get("albumList2", {})
	if list is Dictionary:
		for raw: Variant in SubsonicClient.list_of((list as Dictionary).get("album")):
			if raw is Dictionary:
				out.append(_album(raw as Dictionary))
	return {"ok": true, "error": "", "items": out, "more": out.size() >= PAGE}


static func playlists(host: Node, cfg: SubsonicConfig) -> Dictionary:
	var res: Dictionary = await SubsonicClient.request_json(host, cfg, "getPlaylists")
	if not res.ok:
		return {"ok": false, "error": SubsonicClient.describe_error(res), "items": [], "more": false}
	var out: Array = []
	var holder: Variant = (res.data as Dictionary).get("playlists", {})
	if holder is Dictionary:
		for raw: Variant in SubsonicClient.list_of((holder as Dictionary).get("playlist")):
			if raw is Dictionary:
				out.append(_playlist(raw as Dictionary))
	return {"ok": true, "error": "", "items": out, "more": false}


## A search over artists, albums and songs.
static func search(host: Node, cfg: SubsonicConfig, query: String) -> Dictionary:
	var res: Dictionary = await SubsonicClient.request_json(host, cfg, "search3",
		{"query": query, "artistCount": 20, "albumCount": 40, "songCount": 40})
	if not res.ok:
		return {"ok": false, "error": SubsonicClient.describe_error(res), "items": [], "more": false}
	var out: Array = []
	var found: Variant = (res.data as Dictionary).get("searchResult3", {})
	if found is Dictionary:
		for raw: Variant in SubsonicClient.list_of((found as Dictionary).get("artist")):
			if raw is Dictionary:
				out.append(_artist(raw as Dictionary))
		for raw: Variant in SubsonicClient.list_of((found as Dictionary).get("album")):
			if raw is Dictionary:
				out.append(_album(raw as Dictionary))
		for raw: Variant in SubsonicClient.list_of((found as Dictionary).get("song")):
			if raw is Dictionary:
				out.append(_song(raw as Dictionary))
	return {"ok": true, "error": "", "items": out, "more": false}


## An artist's albums, an album's songs or a playlist's songs.
static func children(host: Node, cfg: SubsonicConfig, parent: Dictionary) -> Dictionary:
	var method := ""
	var holder_key := ""
	match str(parent.kind):
		"artist":
			method = "getArtist"
			holder_key = "artist"
		"album":
			method = "getAlbum"
			holder_key = "album"
		"playlist":
			method = "getPlaylist"
			holder_key = "playlist"
		_:
			return {"ok": true, "error": "", "items": [], "more": false}
	var res: Dictionary = await SubsonicClient.request_json(host, cfg, method, {"id": str(parent.id)})
	if not res.ok:
		return {"ok": false, "error": SubsonicClient.describe_error(res), "items": [], "more": false}
	var out: Array = []
	var holder: Variant = (res.data as Dictionary).get(holder_key, {})
	if holder is Dictionary:
		var rows: Variant = (holder as Dictionary).get("album" if holder_key == "artist" else "entry" if holder_key == "playlist" else "song")
		for raw: Variant in SubsonicClient.list_of(rows):
			if not (raw is Dictionary):
				continue
			out.append(_album(raw as Dictionary) if holder_key == "artist" else _song(raw as Dictionary))
	return {"ok": true, "error": "", "items": out, "more": false}


## Every song under `item`, in order, as {path, seconds, title}.
static func entries_of(host: Node, cfg: SubsonicConfig, item: Dictionary) -> Dictionary:
	match str(item.kind):
		"song":
			return {"ok": true, "error": "", "entries": [_entry(item)]}
		"artist":
			# An artist is every album of theirs, one after another.
			var albums_res := await children(host, cfg, item)
			if not albums_res.ok:
				return {"ok": false, "error": albums_res.error, "entries": []}
			var all: Array = []
			for album: Dictionary in albums_res.items:
				var sub := await entries_of(host, cfg, album)
				if not sub.ok:
					return sub
				all.append_array(sub.entries)
			return {"ok": true, "error": "", "entries": all}
	var res := await children(host, cfg, item)
	if not res.ok:
		return {"ok": false, "error": res.error, "entries": []}
	var out: Array = []
	for song: Dictionary in res.items:
		out.append(_entry(song))
	return {"ok": true, "error": "", "entries": out}


static func _entry(song: Dictionary) -> Dictionary:
	var title := str(song.title)
	if int(song.get("index", 0)) > 0 and str(song.get("album_title", "")) != "":
		title = "%d. %s" % [int(song.index), title]
	return {"path": RemoteMedia.song_path(str(song.id)), "seconds": float(song.get("seconds", 0)), "title": title,
		"ext": str(song.get("ext", ""))}


static func _base(raw: Dictionary, kind: String) -> Dictionary:
	var art := {}
	if raw.get("coverArt") != null and str(raw.get("coverArt")) != "":
		art["cover"] = str(raw.get("coverArt"))
	return {
		"server": "subsonic",
		"id": str(raw.get("id", "")),
		"kind": kind,
		"title": str(raw.get("name", raw.get("title", "Untitled"))),
		"seconds": SubsonicClient.seconds_of(raw),
		"year": SubsonicClient.num(raw.get("year")),
		"index": SubsonicClient.num(raw.get("track")),
		"art": art,
		"audio": true,
		"ext": str(raw.get("suffix", "")).to_lower(),
	}


static func _artist(raw: Dictionary) -> Dictionary:
	var item := _base(raw, "artist")
	if raw.get("artistImageUrl") != null:
		item["image_url"] = str(raw.get("artistImageUrl"))
	return item


static func _album(raw: Dictionary) -> Dictionary:
	var item := _base(raw, "album")
	item["artist"] = str(raw.get("artist", ""))
	# `duration` of an album is its whole length in seconds.
	return item


static func _playlist(raw: Dictionary) -> Dictionary:
	return _base(raw, "playlist")


static func _song(raw: Dictionary) -> Dictionary:
	var item := _base(raw, "song")
	item["artist"] = str(raw.get("artist", ""))
	item["album_title"] = str(raw.get("album", ""))
	return item
