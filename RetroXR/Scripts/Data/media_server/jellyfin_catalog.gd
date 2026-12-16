## What a Jellyfin library holds, as the plain items the Videos / DVDs / Cassettes /
## CDs tabs browse (the shape is MediaServerItem's, below). Nothing here touches a
## node: `host` only parents the HTTPRequest, so a suite can drive it against a fake
## server and a probe against a real one.
##
## An item is a Dictionary:
##   server   "jellyfin"
##   id       the server's id
##   kind     library | movie | series | season | episode | artist | album | playlist | song | folder
##   title    what to show and to label the carrier with
##   seconds  its running time (0 for a container; its CONTENT is asked for with `entries_of`)
##   year     production year, 0 when unknown
##   art      {Primary: tag, Logo: tag, ...} the pictures it has (JellyfinClient.image_endpoint)
##   series   for a season or episode: the series' id and title, so a season wears the show's art
##   audio    true for the music kinds
class_name JellyfinCatalog
extends RefCounted

const FIELDS := "Container,RunTimeTicks,ImageTags,BackdropImageTags,ProductionYear,SeriesId,SeriesName,IndexNumber,ParentIndexNumber,ChildCount"
const PAGE := 200


## Only keep token-free station references. The tuner resolves them at playback.
## {ok, rows}: ok is false when the server did not answer, so a caller can keep the rows it
## had rather than read a timeout as "no Live TV". A server not set up is ok with no rows.
static func live_channels(host: Node, cfg: JellyfinConfig) -> Dictionary:
	var rows: Array[Dictionary] = []
	if not cfg.is_configured():
		return {"ok": true, "rows": rows}
	if not await JellyfinClient.resolve_user(host, cfg):
		return {"ok": false, "rows": rows}
	var endpoint := "/LiveTv/Channels?UserId=%s&Type=TV&Fields=Path,MediaSources" % cfg.user_id.uri_encode()
	var res := await JellyfinClient.request_json(host, cfg, endpoint)
	if not res.ok:
		return {"ok": false, "rows": rows}
	for item: Variant in JellyfinClient.items_of(res.data):
		if not item is Dictionary or not item.get("Id") is String or item.Id.is_empty():
			continue
		var row := {"source": "jellyfin", "number": str(item.get("ChannelNumber", "")),
			"name": str(item.get("Name", item.Id)), "url": RemoteMedia.JELLYFIN_LIVE + item.Id}
		# Upstream URLs may carry credentials. Only retain fingerprints for matching.
		var hashes: Array[String] = []
		_add_stream_hash(hashes, item)
		if item.get("MediaSources") is Array:
			for source: Variant in item.MediaSources:
				if source is Dictionary:
					_add_stream_hash(hashes, source)
		if not hashes.is_empty():
			row["stream_hashes"] = hashes
		rows.append(row)
	return {"ok": true, "rows": rows}


static func _add_stream_hash(hashes: Array[String], source: Dictionary) -> void:
	var path := str(source.get("Path", "")).strip_edges()
	if path.contains("://"):
		var key := path.sha256_text()
		if not hashes.has(key):
			hashes.append(key)


## The libraries (the user's views): movies, shows, music, playlists.
static func libraries(host: Node, cfg: JellyfinConfig) -> Dictionary:
	var res: Dictionary = await JellyfinClient.request_json(host, cfg, "/Users/%s/Views" % cfg.user_id)
	if not res.ok:
		return {"ok": false, "error": JellyfinClient.describe_error(res), "items": []}
	var out: Array = []
	for raw: Variant in JellyfinClient.items_of(res.data):
		if raw is Dictionary:
			var item := _item(raw as Dictionary)
			item.kind = "library"
			item["collection"] = str((raw as Dictionary).get("CollectionType", ""))
			out.append(item)
	return {"ok": true, "error": "", "items": out}


## What is in a container: a library's titles, a series' seasons, a season's
## episodes, an artist's albums, an album's songs, a playlist's songs. `page` is the
## 0-based page of PAGE items; `more` says there are further pages.
static func children(host: Node, cfg: JellyfinConfig, parent: Dictionary, page := 0) -> Dictionary:
	var endpoint := ""
	var id := str(parent.id)
	match str(parent.kind):
		"series":
			endpoint = "/Shows/%s/Seasons?UserId=%s&Fields=%s" % [id, cfg.user_id, FIELDS]
		"season":
			var show_id := str((parent.get("series", {}) as Dictionary).get("id", ""))
			endpoint = "/Shows/%s/Episodes?UserId=%s&SeasonId=%s&Fields=%s" % [show_id, cfg.user_id, id, FIELDS]
		"playlist":
			endpoint = "/Playlists/%s/Items?UserId=%s&Fields=%s" % [id, cfg.user_id, FIELDS]
		_:
			endpoint = "/Users/%s/Items?ParentId=%s&SortBy=SortName&SortOrder=Ascending&Fields=%s" % [
				cfg.user_id, id, FIELDS]
			# Songs and albums of an artist are in the library under it, whatever depth they sit at.
			if str(parent.kind) == "artist":
				endpoint = "/Users/%s/Items?ArtistIds=%s&IncludeItemTypes=MusicAlbum&Recursive=true&SortBy=SortName&Fields=%s" % [
					cfg.user_id, id, FIELDS]
	endpoint += "&StartIndex=%d&Limit=%d" % [page * PAGE, PAGE]
	var res: Dictionary = await JellyfinClient.request_json(host, cfg, endpoint)
	if not res.ok:
		return {"ok": false, "error": JellyfinClient.describe_error(res), "items": [], "more": false}
	var out: Array = []
	for raw: Variant in JellyfinClient.items_of(res.data):
		if not (raw is Dictionary):
			continue
		var item := _item(raw as Dictionary)
		# A season or episode of a show is told which show it is of (the show's art stands in).
		if str(parent.kind) == "series":
			item["series"] = {"id": str(parent.id), "title": str(parent.title), "art": parent.get("art", {})}
		elif str(parent.kind) == "season":
			item["series"] = parent.get("series", {})
		out.append(item)
	var total := JellyfinClient.num((res.data as Dictionary).get("TotalRecordCount")) if res.data is Dictionary else 0
	return {"ok": true, "error": "", "items": out, "more": total > (page + 1) * PAGE}


## Every playable thing under `item`, in order, as {path, seconds, title}: a movie
## or an episode or a song is itself; a series is every episode of every season; a
## season its episodes; an album its songs; a playlist its songs. The path is the
## scheme a deck resolves when it plays (RemoteMedia), never a URL.
static func entries_of(host: Node, cfg: JellyfinConfig, item: Dictionary) -> Dictionary:
	var kind := str(item.kind)
	match kind:
		"movie", "episode":
			return {"ok": true, "error": "", "entries": [_entry(item, false)]}
		"song":
			return {"ok": true, "error": "", "entries": [_entry(item, true)]}
	var entries: Array = []
	var queue: Array = [item]
	while not queue.is_empty():
		var node: Dictionary = queue.pop_front()
		var page := 0
		while true:
			var res := await children(host, cfg, node, page)
			if not res.ok:
				return {"ok": false, "error": res.error, "entries": []}
			for child: Dictionary in res.items:
				match str(child.kind):
					"movie", "episode":
						entries.append(_entry(child, false))
					"song":
						entries.append(_entry(child, true))
					"series", "season", "album", "folder", "artist", "playlist":
						queue.append(child)
			if not res.more:
				break
			page += 1
	return {"ok": true, "error": "", "entries": entries}


static func _entry(item: Dictionary, audio: bool) -> Dictionary:
	var title := str(item.title)
	# An episode says which one it is in the label of a tape's side.
	if str(item.kind) == "episode" and int(item.get("index", 0)) > 0:
		title = "%d. %s" % [int(item.index), title]
	var entry := {
		"path": RemoteMedia.audio_path(str(item.id)) if audio else RemoteMedia.video_path(str(item.id)),
		"seconds": float(item.get("seconds", 0)),
		"title": title,
		"ext": str(item.get("ext", "")),
	}
	# Which season and episode it is, for the disc to say what it holds (RemoteCarriers.disc_lines).
	if str(item.kind) == "episode":
		entry["season"] = int(item.get("season", 0))
		entry["episode"] = int(item.get("index", 0))
	return entry


## One server item as the shared shape (see the header).
static func _item(raw: Dictionary) -> Dictionary:
	var tags: Dictionary = {}
	if raw.get("ImageTags") is Dictionary:
		for key: Variant in (raw.get("ImageTags") as Dictionary):
			tags[str(key)] = str((raw.get("ImageTags") as Dictionary)[key])
	# The first backdrop is the one the server's own pages show.
	if raw.get("BackdropImageTags") is Array and not (raw.get("BackdropImageTags") as Array).is_empty():
		tags["Backdrop"] = str((raw.get("BackdropImageTags") as Array)[0])
	var kind := "folder"
	match str(raw.get("Type", "")):
		"Movie", "Video", "MusicVideo":
			kind = "movie"
		"Series":
			kind = "series"
		"Season":
			kind = "season"
		"Episode":
			kind = "episode"
		"MusicArtist":
			kind = "artist"
		"MusicAlbum":
			kind = "album"
		"Playlist":
			kind = "playlist"
		"Audio":
			kind = "song"
		"CollectionFolder", "UserView":
			kind = "library"
	var title := str(raw.get("Name", "Untitled"))
	var item := {
		"server": "jellyfin",
		"id": str(raw.get("Id", "")),
		"kind": kind,
		"title": title,
		"seconds": JellyfinClient.seconds_of(raw),
		"year": JellyfinClient.num(raw.get("ProductionYear")),
		"index": JellyfinClient.num(raw.get("IndexNumber")),
		"season": JellyfinClient.num(raw.get("ParentIndexNumber")),
		"art": tags,
		"audio": kind in ["artist", "album", "playlist", "song"],
		# The container the file is kept in (a download's extension): "mkv,mp4" is its first name.
		"ext": str(raw.get("Container", "")).get_slice(",", 0).strip_edges().to_lower(),
	}
	if kind in ["album", "song"]:
		# An album's artist is its AlbumArtist; a song may only list who performs it.
		var artist := str(raw.get("AlbumArtist", "")).strip_edges()
		if artist.is_empty() and raw.get("Artists") is Array and not (raw.get("Artists") as Array).is_empty():
			artist = str((raw.get("Artists") as Array)[0]).strip_edges()
		item["artist"] = artist
	# The account's own place in it. UserData comes with every item asked for as a user (it is not a
	# `Fields` name, and asking for it as one is a 400 on some servers).
	var user_data: Variant = raw.get("UserData")
	if user_data is Dictionary and kind in ["movie", "episode", "song"]:
		item["played"] = bool((user_data as Dictionary).get("Played", false))
		item["resume_seconds"] = int(JellyfinClient.num((user_data as Dictionary).get("PlaybackPositionTicks")) / JellyfinClient.TICKS_PER_SECOND)
	if raw.get("SeriesId") != null:
		item["series"] = {"id": str(raw.get("SeriesId")), "title": str(raw.get("SeriesName", "")), "art": {}}
	return item
