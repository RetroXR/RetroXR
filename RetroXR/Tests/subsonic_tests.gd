## subsonic_tests — a Subsonic-API server (Navidrome shaped) as items a tab
## browses, and the cassettes and CDs made of them, against a scripted local
## server. Replies are shaped as Navidrome's: `subsonic-response`, an error as
## HTTP 200 with status "failed", a one-element list as a bare object.
##
##   catalog/   artists, albums, playlists, search; a failed answer is an error
##   entries/   an album, a playlist and an artist are songs in order
##   carriers/  an album is one CD of 80 minutes, a long one two; cassettes in sides
##   art/       the cover is asked for by the server's own coverArt id, written as the
##              CD's front; an album with none writes none
##   poster/    the Posters tab: the cover written as a PNG once; nothing asked for when none
extends "res://Tests/test_suite.gd"

const KT := preload("res://Tests/kavita_tests.gd")


func _ready() -> void:
	suite_tag = "subsonic"
	for i in 1200:
		if ModelWarmer.is_warmed():
			break
		await get_tree().process_frame
	var saved: Variant = _snapshot_file(SubsonicConfig.config_path())
	# Left in the player's own folder they outlive the run, and the next one finds its
	# pictures made and asks the server nothing.
	var scratch_media := "user://subsonic_tests_media_%d" % Time.get_ticks_usec()
	RemoteMedia.test_root = scratch_media
	await _catalog()
	await _entries()
	_carriers()
	await _art()
	await _posters()
	RemoteMedia.test_root = ""
	_remove_tree(scratch_media)
	_restore_file(SubsonicConfig.config_path(), saved)
	RemoteMedia.forget_configs()
	_finish()


func _remove_tree(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_remove_tree(path.path_join(sub))
	for f in dir.get_files():
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)


func _ok_body(inner: String) -> String:
	return KT._reply(200, '{"subsonic-response":{"status":"ok","version":"1.16.1",%s}}' % inner)


func _png_reply() -> String:
	var image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.2, 0.4, 0.8))
	return "BYTES:200:" + Marshalls.raw_to_base64(image.save_png_to_buffer())


func _answer(head: String) -> String:
	var target := head.get_slice("\r\n", 0).get_slice(" ", 1)
	var method := target.get_slice("/rest/", 1).get_slice(".view", 0)
	if not target.contains("t=TOKEN") or not target.contains("u=ann"):
		return KT._reply(200, '{"subsonic-response":{"status":"failed","error":{"code":40,"message":"Wrong username or password"}}}')
	match method:
		"getArtists":
			# One artist in one index is a bare object in some servers' JSON.
			return _ok_body('"artists":{"index":[{"name":"B","artist":{"id":"ar1","name":"Band","coverArt":"ar-1"}}]}')
		"getAlbumList2":
			return _ok_body('"albumList2":{"album":[{"id":"al1","name":"First","artist":"Band","coverArt":"al-1","duration":2700,"year":1999},'
				+ '{"id":"al2","name":"Nothing On It","artist":"Band","duration":600}]}')
		"getPlaylists":
			return _ok_body('"playlists":{"playlist":[{"id":"pl1","name":"Road","coverArt":"pl-1","duration":500}]}')
		"getAlbum":
			var id := target.get_slice("id=", 1).get_slice("&", 0)
			if id == "al1":
				return _ok_body('"album":{"id":"al1","name":"First","song":[{"id":"s1","title":"Open","track":1,"duration":200,"album":"First","artist":"Band"},'
					+ '{"id":"s2","title":"Close","track":2,"duration":2500,"album":"First","artist":"Band"}]}')
			return _ok_body('"album":{"id":"al2","name":"Nothing On It","song":{"id":"s3","title":"Only","track":1,"duration":600}}')
		"getPlaylist":
			return _ok_body('"playlist":{"id":"pl1","name":"Road","entry":[{"id":"s2","title":"Close","duration":2500},{"id":"s1","title":"Open","duration":200}]}')
		"getArtist":
			return _ok_body('"artist":{"id":"ar1","name":"Band","album":[{"id":"al1","name":"First","coverArt":"al-1","duration":2700},{"id":"al2","name":"Nothing On It","duration":600}]}')
		"search3":
			return _ok_body('"searchResult3":{"artist":{"id":"ar1","name":"Band"},"song":[{"id":"s1","title":"Open","duration":200}]}')
		"getCoverArt":
			return _png_reply() if target.contains("id=al-1") else KT._reply(200, '{"subsonic-response":{"status":"failed","error":{"code":70,"message":"not found"}}}')
	return KT._reply(404, "")


func _config_for(srv: Object) -> SubsonicConfig:
	var cfg := SubsonicConfig.new()
	cfg.enabled = true
	cfg.base_url = "http://127.0.0.1:%d" % srv.port
	cfg.username = "ann"
	cfg.salt = "SALT"
	cfg.token = "TOKEN"
	return cfg


func _catalog() -> void:
	var srv := KT.MultiServer.new()
	_ok(srv.start(_answer), "catalog/ fake server listens")
	var cfg := _config_for(srv)
	var artists: Dictionary = await SubsonicCatalog.artists(self, cfg)
	_ok(artists.ok and artists.items.size() == 1 and artists.items[0].kind == "artist" and artists.items[0].title == "Band",
		"catalog/ an artist that is one bare object in its index", str(artists))
	var albums: Dictionary = await SubsonicCatalog.albums(self, cfg)
	_ok(albums.ok and albums.items.size() == 2, "catalog/ a page of albums", str(albums))
	var first: Dictionary = albums.items[0]
	_eq([first.kind, first.title, first.seconds, first.year, first.artist], ["album", "First", 2700, 1999, "Band"],
		"catalog/ an album: its length is the server's own duration")
	_eq(first.art, {"cover": "al-1"}, "catalog/ the cover is the server's own coverArt id")
	_eq((albums.items[1] as Dictionary).art, {}, "catalog/ an album with none has none")
	var lists: Dictionary = await SubsonicCatalog.playlists(self, cfg)
	_ok(lists.ok and lists.items[0].kind == "playlist" and lists.items[0].title == "Road", "catalog/ playlists")
	var found: Dictionary = await SubsonicCatalog.search(self, cfg, "open")
	_eq(found.items.map(func(i: Dictionary) -> String: return str(i.kind)), ["artist", "song"], "catalog/ a search over artists and songs")
	_ok(srv.heads[0].contains("t=TOKEN") and srv.heads[0].contains("s=SALT") and not srv.heads[0].contains("p="),
		"catalog/ asked with a salt and a token, never a password")
	srv.stop()

	srv = KT.MultiServer.new()
	srv.start(_answer)
	cfg = _config_for(srv)
	cfg.token = "BAD"
	var bad: Dictionary = await SubsonicCatalog.albums(self, cfg)
	srv.stop()
	_ok(not bad.ok and not str(bad.error).is_empty(), "catalog/ a failed answer is an error, though HTTP said 200", str(bad))


func _entries() -> void:
	var srv := KT.MultiServer.new()
	srv.start(_answer)
	var cfg := _config_for(srv)
	var album := {"server": "subsonic", "id": "al1", "kind": "album", "title": "First", "art": {}}
	var res: Dictionary = await SubsonicCatalog.entries_of(self, cfg, album)
	_eq(res.entries.map(func(e: Dictionary) -> String: return str(e.path)), ["subsonic://song/s1", "subsonic://song/s2"],
		"entries/ an album's songs, as the scheme a deck resolves")
	_eq([str(res.entries[0].title), float(res.entries[1].seconds)], ["1. Open", 2500.0], "entries/ numbered, with their lengths")
	var single: Dictionary = await SubsonicCatalog.entries_of(self, cfg, {"server": "subsonic", "id": "al2", "kind": "album", "title": "N", "art": {}})
	_eq(single.entries.size(), 1, "entries/ one song, a bare object in the JSON, is one entry")
	var list: Dictionary = await SubsonicCatalog.entries_of(self, cfg, {"server": "subsonic", "id": "pl1", "kind": "playlist", "title": "Road", "art": {}})
	_eq(list.entries.map(func(e: Dictionary) -> String: return str(e.path)), ["subsonic://song/s2", "subsonic://song/s1"],
		"entries/ a playlist keeps ITS order")
	var artist: Dictionary = await SubsonicCatalog.entries_of(self, cfg, {"server": "subsonic", "id": "ar1", "kind": "artist", "title": "Band", "art": {}})
	_eq(artist.entries.size(), 3, "entries/ an artist is every album of theirs")
	srv.stop()


func _carriers() -> void:
	var songs: Array = []
	for i in 3:
		songs.append({"path": "subsonic://song/s%d" % i, "seconds": 1800.0, "title": "Long %d" % i})
	var cd := RemoteCarriers.plan("Double", songs, MediaSplitter.CD)
	_eq(cd.size(), 2, "carriers/ 90 minutes does not fit an 80-minute CD: a two-disc album")
	_eq(cd[0].title, "Double - Disc 1 of 2", "carriers/ the discs are numbered")
	_eq(cd[0].entries.size() + cd[1].entries.size(), 3, "carriers/ no track is lost")
	var tape := RemoteCarriers.plan("Double", songs, MediaSplitter.CASSETTE)
	_eq(tape.size(), 1, "carriers/ 90 minutes is one C120 cassette")
	_ok(int(tape[0].side_b_from) > 0 and int(tape[0].side_b_from) < 3, "carriers/ with a side B, cut between tracks", str(tape[0].side_b_from))
	_eq(RemoteCarriers.plan("One", [{"path": "subsonic://song/s9", "seconds": 200.0, "title": "One"}], MediaSplitter.CD).size(), 1,
		"carriers/ a single song is one CD")


func _art() -> void:
	var srv := KT.MultiServer.new()
	srv.start(_answer)
	var cfg := _config_for(srv)
	cfg.save_config()
	RemoteMedia.forget_configs()
	var album := {"server": "subsonic", "id": "al1", "kind": "album", "title": "First", "art": {"cover": "al-1"}}
	var made: Array[Dictionary] = await RemoteCarriers.build(self, album, MediaSplitter.CD,
		[{"path": "subsonic://song/s1", "seconds": 200.0, "title": "Open"}])
	var cover := RemoteMedia.sidecar_path(made[0].path)
	_ok(FileAccess.file_exists(cover), "art/ the cover is written as the CD's front", cover)
	_eq(MediaLabelArt.album_side(made[0].path, "a"), cover, "art/ and the disc's own lookup finds it for side A")
	_ok(srv.heads.any(func(h: String) -> bool: return h.contains("getCoverArt") and h.contains("id=al-1")),
		"art/ asked by the server's coverArt id")
	var none := {"server": "subsonic", "id": "al2", "kind": "album", "title": "Nothing On It", "art": {}}
	var before := srv.heads.size()
	var nmade: Array[Dictionary] = await RemoteCarriers.build(self, none, MediaSplitter.CD,
		[{"path": "subsonic://song/s3", "seconds": 600.0, "title": "Only"}])
	_eq(srv.heads.size(), before, "art/ an album with no cover asks for none")
	_ok(not FileAccess.file_exists(RemoteMedia.sidecar_path(nmade[0].path)), "art/ and writes none")
	# The server answers "not found" as a 200 document: not an image, no file.
	var gone := {"server": "subsonic", "id": "al3", "kind": "album", "title": "Gone Cover", "art": {"cover": "al-9"}}
	var gmade: Array[Dictionary] = await RemoteCarriers.build(self, gone, MediaSplitter.CD,
		[{"path": "subsonic://song/s3", "seconds": 600.0, "title": "Only"}])
	_ok(not FileAccess.file_exists(RemoteMedia.sidecar_path(gmade[0].path)), "art/ an error document is not a cover")
	srv.stop()


func _posters() -> void:
	var before := DirAccess.get_files_at(RemotePosters.root())
	var srv := KT.MultiServer.new()
	srv.start(_answer)
	var cfg := _config_for(srv)
	cfg.save_config()
	RemoteMedia.forget_configs()
	var album := {"server": "subsonic", "id": "al1", "kind": "album", "title": "First", "art": {"cover": "al-1"}}
	_eq(RemotePosters.types_of(album), ["Primary"], "poster/ an album's cover is its poster")
	_eq(RemotePosters.types_of({"server": "subsonic", "id": "al2", "kind": "album", "title": "Bare", "art": {}}), [],
		"poster/ an album with no cover offers none")
	var path := await RemotePosters.from_item(self, album)
	_ok(path.begins_with(RemotePosters.root()) and FileAccess.file_exists(path) and Image.load_from_file(path) != null,
		"poster/ the cover is written as a PNG", path)
	_ok(srv.heads.any(func(h: String) -> bool:
		return h.contains("getCoverArt") and h.contains("id=al-1") and h.contains("size=%d" % RemotePosters.FETCH_WIDTH)),
		"poster/ asked by the server's coverArt id at the poster's size")
	var asked := srv.heads.size()
	_eq(await RemotePosters.from_item(self, album), path, "poster/ picked twice it is one file")
	_eq(srv.heads.size(), asked, "poster/ and the second asks for nothing")
	# An artist's picture is the same call.
	var artist := {"server": "subsonic", "id": "ar1", "kind": "artist", "title": "Band", "art": {"cover": "al-1"}}
	_ok(not (await RemotePosters.from_item(self, artist)).is_empty(), "poster/ an artist's picture too")
	# "Not found" arrives as a 200 document, not an image.
	var gone := {"server": "subsonic", "id": "al3", "kind": "album", "title": "Gone Cover", "art": {"cover": "al-9"}}
	_eq(await RemotePosters.from_item(self, gone), "", "poster/ a cover the server says is not found gives none")
	srv.stop()
	# Only what this run wrote: the folder is the player's own posters cache.
	for f in DirAccess.get_files_at(RemotePosters.root()):
		if not before.has(f):
			DirAccess.remove_absolute(RemotePosters.root().path_join(f))
