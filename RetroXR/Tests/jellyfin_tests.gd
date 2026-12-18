## jellyfin_tests — Jellyfin's libraries as items a tab browses, and the carriers
## and pictures made of them, against a scripted local server (no Jellyfin, no
## network; replies shaped as a real 10.9 one: PascalCase fields, RunTimeTicks).
## The live run is DevTools/net/jellyfin_live_probe.
##
##   quick/     Quick Connect: a code is shown, the wait polls, the token is kept;
##              switched off, expired and cancelled each say so and keep the old token
##   catalog/   libraries, titles, seasons, episodes: kinds, lengths from ticks,
##              the pictures each has; paging; a refused token says to sign in
##   entries/   a series is every episode of every season in order; a song is audio
##   carriers/  a season is cut by time into tapes of one length, titled as a set,
##              each with a manifest the playlist code reads back
##   poster/    the Posters tab: an item's Primary or Backdrop written as a PNG once, a show's
##              picture for a season with none, nothing asked for when there is none
##   art/       each slot takes its first candidate the server has, falls to the
##              next when it will not hand it over, writes nothing when there is none;
##              a season with no picture wears its show's
extends "res://Tests/test_suite.gd"

const KT := preload("res://Tests/kavita_tests.gd")


func _ready() -> void:
	suite_tag = "jellyfin"
	# Not while the boot is still warming: a request sent then times out at once.
	for i in 1200:
		if ModelWarmer.is_warmed():
			break
		await get_tree().process_frame
	var saved: Variant = _snapshot_file(JellyfinConfig.config_path())
	var scratch_media := "user://jellyfin_tests_media_%d" % Time.get_ticks_usec()
	RemoteMedia.test_root = scratch_media
	await _catalog()
	await _entries()
	await _carriers()
	await _art()
	await _posters()
	await _downloads()
	await _quick_connect()
	RemoteMedia.test_root = ""
	_remove_tree(scratch_media)
	_restore_file(JellyfinConfig.config_path(), saved)
	RemoteMedia.forget_configs()
	_finish()


func _png_reply() -> String:
	var image := Image.create(64, 36, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.8, 0.2, 0.2))
	return "BYTES:200:" + Marshalls.raw_to_base64(image.save_png_to_buffer())


## A fake server holding: a Movies library (one film, one series), the series with two
## seasons, six episodes of 45 minutes, and pictures by item id and type.
func _answer(head: String) -> String:
	var line := head.get_slice("\r\n", 0)
	var target := line.get_slice(" ", 1)
	if not head.contains("Token=\"TOK\"") and not target.contains("api_key=TOK"):
		return KT._reply(401, "")
	var ticks := func(min: int) -> String: return str(min * 60 * 10000000)
	if target.contains("/Images/"):
		var id := target.get_slice("/Items/", 1).get_slice("/", 0)
		var type := target.get_slice("/Images/", 1).get_slice("?", 0)
		# Heat has a Primary only; the series has Primary and a Logo that the server refuses; SE2 has nothing.
		if id == "M1" and type == "Primary" or id == "S1" and type == "Primary" or id == "M2" and type in ["Backdrop", "Logo"] \
				or id == "S2" and type in ["Logo", "Backdrop"] or id == "M4" and type == "Logo":
			return _png_reply()
		return KT._reply(404, "")
	if target.contains("/Download"):
		return "BYTES:200:" + Marshalls.raw_to_base64(("FILE " + target.get_slice("/Items/", 1).get_slice("/", 0)).to_utf8_buffer())
	# Live TV plays only once opened: PlaybackInfo (a POST) answers with the ids the stream names.
	if target == "/Items/C1/PlaybackInfo" and line.begins_with("POST"):
		return KT._reply(200, '{"MediaSources":[{"Id":"MS1","LiveStreamId":"LS1"}],"PlaySessionId":"P1"}')
	if target == "/Items/C2/PlaybackInfo" and line.begins_with("POST"):
		return KT._reply(200, '{"MediaSources":[]}')
	if target.begins_with("/LiveTv/Channels?UserId=U1&Type=TV&Fields=Path,MediaSources"):
		return KT._reply(200, '{"Items":[{"Id":"C1","Name":"News","ChannelNumber":"4.2","MediaSources":[{"Path":"http://hd/4.2?token=secret"}]},{}]}')
	if target.begins_with("/Users/U1/Views"):
		return KT._reply(200, '{"Items":[{"Id":"L1","Name":"Movies","CollectionType":"movies","Type":"CollectionFolder"}]}')
	if target.begins_with("/Users/U1/Items?ParentId=L1"):
		return KT._reply(200, ('{"Items":['
			+ '{"Id":"M1","Name":"Heat","Type":"Movie","RunTimeTicks":%s,"ProductionYear":1995,"ImageTags":{"Primary":"t1","Thumb":"th"},"UserData":{"Played":false,"PlaybackPositionTicks":31200000000}},'
			+ '{"Id":"M2","Name":"Quiet Film","Type":"Movie","RunTimeTicks":%s,"ImageTags":{"Logo":"lg"},"BackdropImageTags":["bd"],"UserData":{"Played":true,"PlaybackPositionTicks":0}},'
			+ '{"Id":"S1","Name":"Some Show","Type":"Series","ImageTags":{"Primary":"s1"}}],"TotalRecordCount":450}')
			% [ticks.call(170), ticks.call(95)])
	if target.begins_with("/Shows/S1/Seasons"):
		return KT._reply(200, '{"Items":[{"Id":"SE1","Name":"Season 1","Type":"Season","IndexNumber":1,"SeriesId":"S1","SeriesName":"Some Show"},'
			+ '{"Id":"SE2","Name":"Season 2","Type":"Season","IndexNumber":2,"SeriesId":"S1","SeriesName":"Some Show"}],"TotalRecordCount":2}')
	if target.begins_with("/Shows/S1/Episodes") and target.contains("SeasonId=SE1"):
		return KT._reply(200, ('{"Items":[{"Id":"E1","Name":"Pilot","Type":"Episode","IndexNumber":1,"RunTimeTicks":%s},'
			+ '{"Id":"E2","Name":"Second","Type":"Episode","IndexNumber":2,"RunTimeTicks":%s},'
			+ '{"Id":"E3","Name":"Third","Type":"Episode","IndexNumber":3,"RunTimeTicks":%s}],"TotalRecordCount":3}')
			% [ticks.call(45), ticks.call(45), ticks.call(45)])
	if target.begins_with("/Shows/S1/Episodes") and target.contains("SeasonId=SE2"):
		return KT._reply(200, ('{"Items":[{"Id":"E4","Name":"Again","Type":"Episode","IndexNumber":1,"RunTimeTicks":%s},'
			+ '{"Id":"E5","Name":"More","Type":"Episode","IndexNumber":2,"RunTimeTicks":%s},'
			+ '{"Id":"E6","Name":"Last","Type":"Episode","IndexNumber":3,"RunTimeTicks":%s}],"TotalRecordCount":3}')
			% [ticks.call(45), ticks.call(45), ticks.call(45)])
	if target.begins_with("/Playlists/P1/Items"):
		return KT._reply(200, ('{"Items":[{"Id":"A1","Name":"Song one","Type":"Audio","RunTimeTicks":%s},'
			+ '{"Id":"A2","Name":"Song two","Type":"Audio","RunTimeTicks":%s}],"TotalRecordCount":2}')
			% [ticks.call(4), ticks.call(5)])
	return KT._reply(404, "")


## Quick Connect as a 10.9 server answers it: Initiate makes a code, Connect says
## Authenticated after `polls` asks, AuthenticateWithQuickConnect hands the token over.
## `state` = {mode: "ok"|"off"|"expired", asks: int, need: int}. Nothing here carries a token.
func _quick_answer(state: Dictionary) -> Callable:
	return func(head: String) -> String:
		var line := head.get_slice("\r\n", 0)
		var target := line.get_slice(" ", 1)
		if head.contains("Token="):
			state.token_sent = true
		if target.begins_with("/QuickConnect/Initiate"):
			if state.mode == "off":
				return KT._reply(401, "")
			return KT._reply(200, '{"Secret":"SEC1","Code":"123456","Authenticated":false}')
		if target.begins_with("/QuickConnect/Connect"):
			if state.mode == "expired":
				return KT._reply(404, "")
			state.asks += 1
			return KT._reply(200, '{"Secret":"SEC1","Authenticated":%s}' % ("true" if state.asks >= state.need else "false"))
		if target.begins_with("/Users/AuthenticateWithQuickConnect") and line.begins_with("POST"):
			state.exchanged = true
			return KT._reply(200, '{"AccessToken":"QCTOK","User":{"Id":"U9","Name":"Dana"}}')
		return KT._reply(404, "")


func _quick_connect() -> void:
	var state := {"mode": "ok", "asks": 0, "need": 3}
	var srv := KT.MultiServer.new()
	_ok(srv.start(_quick_answer(state)), "quick/ fake server listens")
	var cfg := _config_for(srv, "OLD")
	var shown := {"code": ""}
	var res: Dictionary = await JellyfinClient.quick_connect(self, cfg,
		func(code: String) -> void: shown.code = code, 0.05, 20.0)
	_ok(res.ok and res.user == "Dana", "quick/ an approved code signs in, as the account's own name", str(res))
	_eq([cfg.access_token, cfg.user_id, cfg.username], ["QCTOK", "U9", "Dana"], "quick/ the token, account and name are kept")
	_eq(shown.code, "123456", "quick/ the code is handed over to be shown")
	_ok(state.asks == 3 and state.exchanged, "quick/ the server is asked again until the code is entered, then asked for the token")
	_ok(not state.has("token_sent"), "quick/ no token rides on any request of the exchange, though one was kept")
	srv.stop()

	state = {"mode": "off", "asks": 0, "need": 1}
	srv = KT.MultiServer.new()
	srv.start(_quick_answer(state))
	cfg = _config_for(srv, "OLD")
	res = await JellyfinClient.quick_connect(self, cfg, Callable(), 0.05, 5.0)
	_ok(not res.ok and str(res.error).contains("off") and cfg.access_token == "OLD",
		"quick/ a server with Quick Connect off says so and keeps the old token", str(res))
	srv.stop()

	state = {"mode": "expired", "asks": 0, "need": 1}
	srv = KT.MultiServer.new()
	srv.start(_quick_answer(state))
	cfg = _config_for(srv, "OLD")
	res = await JellyfinClient.quick_connect(self, cfg, Callable(), 0.05, 5.0)
	_ok(not res.ok and str(res.error).contains("expired") and cfg.access_token == "OLD",
		"quick/ a code the server forgot says it expired", str(res))
	srv.stop()

	state = {"mode": "ok", "asks": 0, "need": 1000}
	srv = KT.MultiServer.new()
	srv.start(_quick_answer(state))
	cfg = _config_for(srv, "OLD")
	var stop := {"now": false}
	get_tree().create_timer(0.3).timeout.connect(func() -> void: stop.now = true)
	res = await JellyfinClient.quick_connect(self, cfg, Callable(), 0.05, 20.0, func() -> bool: return stop.now)
	_ok(not res.ok and res.get("cancelled", false) and cfg.access_token == "OLD" and not state.has("exchanged"),
		"quick/ cancelling ends the wait with nothing exchanged", str(res))
	srv.stop()

	state = {"mode": "ok", "asks": 0, "need": 1000}
	srv = KT.MultiServer.new()
	srv.start(_quick_answer(state))
	cfg = _config_for(srv, "OLD")
	res = await JellyfinClient.quick_connect(self, cfg, Callable(), 0.05, 0.2)
	_ok(not res.ok and str(res.error).contains("in time") and cfg.access_token == "OLD",
		"quick/ a code nobody enters times out", str(res))
	srv.stop()

	var anon := JellyfinConfig.new()
	anon.access_token = "T"
	_ok(not anon.auth_header(false).contains("Token=") and anon.auth_header().contains("Token=\"T\""),
		"quick/ the header can be built without the kept token")
	var round := JellyfinConfig.new()
	round.auth_mode = JellyfinConfig.AUTH_QUICK
	_eq(round.auth_mode, JellyfinConfig.AUTH_QUICK, "quick/ the mode is a known one")


func _config_for(srv: Object, token := "TOK") -> JellyfinConfig:
	var cfg := JellyfinConfig.new()
	cfg.enabled = true
	cfg.base_url = "http://127.0.0.1:%d" % srv.port
	cfg.access_token = token
	cfg.user_id = "U1"
	cfg.device_id = "dev1"
	return cfg


func _catalog() -> void:
	var srv := KT.MultiServer.new()
	_ok(srv.start(_answer), "catalog/ fake server listens")
	var cfg := _config_for(srv)
	var live: Dictionary = await JellyfinCatalog.live_channels(self, cfg)
	_ok(live.ok, "catalog/ Live TV answers", str(live))
	_eq(live.rows, [{"source": "jellyfin", "name": "News", "number": "4.2", "url": "jellyfin://live/C1",
		"stream_hashes": ["http://hd/4.2?token=secret".sha256_text()]}],
		"catalog/ Live TV keeps channel numbers and stores no credentials")
	var refused: Dictionary = await JellyfinCatalog.live_channels(self, _config_for(srv, "BAD"))
	_ok(not refused.ok and refused.rows.is_empty(),
		"catalog/ a failed Live TV request says so, not \"no channels\"", str(refused))
	var live_url: String = await JellyfinClient.open_live(self, cfg, "C1")
	_ok(live_url.contains("/Videos/C1/stream.ts?") and live_url.contains("MediaSourceId=MS1")
		and live_url.contains("LiveStreamId=LS1") and live_url.contains("PlaySessionId=P1")
		and live_url.contains("api_key=TOK"),
		"catalog/ a live channel is opened first, and its transport stream names the live stream", live_url)
	_eq(await JellyfinClient.open_live(self, cfg, "C2"), "",
		"catalog/ a live channel the server offers no source for does not tune")
	_eq(RemoteMedia.playable("jellyfin://live/C1"), "",
		"catalog/ a live channel is never played without opening it")
	var libs: Dictionary = await JellyfinCatalog.libraries(self, cfg)
	_ok(libs.ok and libs.items.size() == 1 and libs.items[0].kind == "library" and libs.items[0].collection == "movies",
		"catalog/ the library list, with what it holds", str(libs))
	var lib: Dictionary = libs.items[0]
	var res: Dictionary = await JellyfinCatalog.children(self, cfg, lib)
	_ok(res.ok and res.items.size() == 3, "catalog/ a library's titles", str(res))
	var heat: Dictionary = res.items[0]
	_eq([heat.kind, heat.title, heat.seconds, heat.year, heat.audio], ["movie", "Heat", 170 * 60, 1995, false],
		"catalog/ a film: kind, title, running time from ticks, year")
	_eq(heat.art, {"Primary": "t1", "Thumb": "th"}, "catalog/ the pictures it has, with their tags")
	_eq([heat.played, heat.resume_seconds, (res.items[1] as Dictionary).played], [false, 52 * 60, true],
		"catalog/ the account's own place: where Heat stopped, that Quiet Film was watched")
	_ok(not (res.items[2] as Dictionary).has("played"), "catalog/ a series carries no played mark of its own")
	_eq((res.items[1] as Dictionary).art, {"Logo": "lg", "Backdrop": "bd"}, "catalog/ the first backdrop's tag counts as Backdrop")
	_eq([(res.items[2] as Dictionary).kind, (res.items[2] as Dictionary).seconds], ["series", 0], "catalog/ a series has no length of its own")
	_ok(res.more, "catalog/ a total past one page says there is more")
	var seasons: Dictionary = await JellyfinCatalog.children(self, cfg, res.items[2])
	_ok(seasons.ok and seasons.items.size() == 2 and seasons.items[0].kind == "season", "catalog/ a series' seasons", str(seasons))
	_eq(str((seasons.items[0] as Dictionary).series.title), "Some Show", "catalog/ a season knows its show")
	var episodes: Dictionary = await JellyfinCatalog.children(self, cfg, seasons.items[0])
	_ok(episodes.ok and episodes.items.size() == 3 and episodes.items[0].kind == "episode"
		and episodes.items[0].index == 1 and episodes.items[0].seconds == 45 * 60, "catalog/ a season's episodes", str(episodes))
	_eq(str((episodes.items[0] as Dictionary).series.id), "S1", "catalog/ an episode knows its show too")
	_ok(srv.heads[0].contains("Token=\"TOK\""), "catalog/ the token rides in the Authorization header")
	srv.stop()

	srv = KT.MultiServer.new()
	srv.start(_answer)
	cfg = _config_for(srv, "WRONG")
	var bad: Dictionary = await JellyfinCatalog.libraries(self, cfg)
	srv.stop()
	_ok(not bad.ok and str(bad.error).contains("sign in"), "catalog/ a refused token says to sign in", str(bad))


func _entries() -> void:
	var srv := KT.MultiServer.new()
	srv.start(_answer)
	var cfg := _config_for(srv)
	var series := {"server": "jellyfin", "id": "S1", "kind": "series", "title": "Some Show", "art": {}}
	var res: Dictionary = await JellyfinCatalog.entries_of(self, cfg, series)
	_ok(res.ok and res.entries.size() == 6, "entries/ a series is every episode of every season", str(res))
	_eq(res.entries.map(func(e: Dictionary) -> String: return str(e.path)),
		["jellyfin://video/E1", "jellyfin://video/E2", "jellyfin://video/E3", "jellyfin://video/E4", "jellyfin://video/E5", "jellyfin://video/E6"],
		"entries/ in order, as the scheme a deck resolves when it plays")
	_eq(str(res.entries[1].title), "2. Second", "entries/ an episode says which it is")
	_eq(float(res.entries[0].seconds), 2700.0, "entries/ with its running time")
	var playlist := {"server": "jellyfin", "id": "P1", "kind": "playlist", "title": "Mix", "art": {}}
	var songs: Dictionary = await JellyfinCatalog.entries_of(self, cfg, playlist)
	_eq(songs.entries.map(func(e: Dictionary) -> String: return str(e.path)),
		["jellyfin://audio/A1", "jellyfin://audio/A2"], "entries/ a playlist's songs go through Audio")
	var film := {"server": "jellyfin", "id": "M1", "kind": "movie", "title": "Heat", "seconds": 10200, "art": {}}
	var one: Dictionary = await JellyfinCatalog.entries_of(self, cfg, film)
	_eq(one.entries.size(), 1, "entries/ a film is one entry, and no request is made for it")
	srv.stop()
	# series: 1 seasons + 2 episodes; playlist: 1; the film: none.
	_eq(srv.heads.size(), 4, "entries/ a series cost its seasons and each season's episodes, the film nothing")


func _carriers() -> void:
	# Pure: six 45-minute episodes on VHS. 270 minutes cannot go on one tape, 3 each fits a T-160 (155 free) and
	# a T-120 (115 free) holds two: the fewest tapes, then the least tape.
	var entries: Array = []
	for i in 6:
		entries.append({"path": "jellyfin://video/E%d" % (i + 1), "seconds": 2700.0, "title": "Ep %d" % (i + 1)})
	var plan := RemoteCarriers.plan("Some Show - Season 1", entries, MediaSplitter.VHS)
	_eq(plan.size(), 2, "carriers/ six 45-minute episodes are two tapes")
	_eq(plan.map(func(c: Dictionary) -> int: return int(c.capacity)), [160, 160], "carriers/ of one length, as a boxed set matches")
	_eq(plan[0].title, "Some Show - Season 1 - Tape 1 of 2", "carriers/ each titled with its place in the set")
	_eq([plan[0].entries.size(), plan[1].entries.size()], [3, 3], "carriers/ no episode is cut")
	# An album over an LP's length: two records, side B cut between tracks, each named for its place.
	var tracks: Array = []
	for i in 12:
		tracks.append({"path": "jellyfin://audio/t%d" % i, "seconds": 240.0, "title": "Track %d" % i})
	var lps := RemoteCarriers.plan("Some Band - Album", tracks, MediaSplitter.RECORD)
	_eq([lps.size(), lps[0].title, lps[1].title, lps[0].capacity], [2, "Some Band - Album - Record 1 of 2",
		"Some Band - Album - Record 2 of 2", 44], "carriers/ an album over 44 minutes is two LPs, named for their place")
	var made := RemoteMedia.write_manifest(str(lps[0].title), lps[0].entries, int(lps[0].side_b_from))
	_eq(RomLibrary.playlist_side_b_from(made, RomLibrary.MUSIC_EXTENSIONS), int(lps[0].side_b_from),
		"carriers/ an LP's manifest marks where its side B begins")
	var disc := RemoteCarriers.plan("Some Show - Season 1", entries, MediaSplitter.DVD)
	_eq(disc.size(), 2, "carriers/ the same six episodes are 270 minutes: two DVDs of 180")
	_eq(RemoteCarriers.plan("Heat", [{"path": "jellyfin://video/M1", "seconds": 10200.0, "title": "Heat"}], MediaSplitter.VHS).size(),
		1, "carriers/ a film is one tape")
	_eq(RemoteCarriers.plan("Heat", [], MediaSplitter.VHS).size(), 0, "carriers/ nothing is no carrier")
	_eq(RemoteCarriers.title_of({"kind": "season", "title": "Season 2", "series": {"title": "Some Show"}}),
		"Some Show - Season 2", "carriers/ a season is named for its show")
	_eq(RemoteCarriers.title_of({"kind": "movie", "title": "Heat"}), "Heat", "carriers/ a film is its own name")
	_eq(RemoteCarriers.title_of({"kind": "album", "title": "1986", "artist": "Some Band"}), "Some Band - 1986",
		"carriers/ an album wears its artist, a bare year says nothing")
	_eq(RemoteCarriers.title_of({"kind": "song", "title": "Open", "artist": "Some Band"}), "Some Band - Open",
		"carriers/ a song wears its artist")
	_eq(RemoteCarriers.title_of({"kind": "album", "title": "Some Band Live", "artist": "Some Band"}), "Some Band Live",
		"carriers/ an album already named for its artist is not named twice")
	_eq(RemoteCarriers.title_of({"kind": "playlist", "title": "Road", "artist": "Various"}), "Road",
		"carriers/ a playlist is its own name")
	_eq(JellyfinCatalog._item({"Id": "A", "Name": "1986", "Type": "MusicAlbum", "AlbumArtist": "Some Band"}).artist, "Some Band",
		"carriers/ Jellyfin's album artist")
	_eq(JellyfinCatalog._item({"Id": "S", "Name": "Open", "Type": "Audio", "Artists": ["Solo", "Guest"]}).artist, "Solo",
		"carriers/ a song with no album artist takes the first performer")
	# The picture a row wears until it has a cover, and when the server has none.
	_eq([MediaServerBrowser.glyph_of({"kind": "library", "id": "artists"}) == MenuIcons.MEDIA_ARTIST,
		MediaServerBrowser.glyph_of({"kind": "library", "id": "albums"}) == MenuIcons.MEDIA_ALBUM,
		MediaServerBrowser.glyph_of({"kind": "library", "id": "playlists"}) == MenuIcons.MEDIA_PLAYLIST,
		MediaServerBrowser.glyph_of({"kind": "library", "id": "L1", "collection": "movies"}) == MenuIcons.MEDIA_MOVIE,
		MediaServerBrowser.glyph_of({"kind": "season"}) == MenuIcons.MEDIA_SEASON,
		MediaServerBrowser.glyph_of({"kind": "folder"}) == MenuIcons.MEDIA_FOLDER],
		[true, true, true, true, true, true], "carriers/ every row has a glyph for what it is")


func _posters() -> void:
	var srv := KT.MultiServer.new()
	srv.start(_answer)
	var cfg := _config_for(srv)
	cfg.save_config()
	RemoteMedia.forget_configs()
	var heat := {"server": "jellyfin", "id": "M1", "kind": "movie", "title": "Heat", "art": {"Primary": "t1"}}
	var quiet := {"server": "jellyfin", "id": "M2", "kind": "movie", "title": "Quiet Film", "art": {"Primary": "p2", "Backdrop": "bd"}}
	var season := {"server": "jellyfin", "id": "SE1", "kind": "season", "title": "Season 1", "art": {},
		"series": {"id": "S1", "title": "Some Show", "art": {"Primary": "s1"}}}
	var bare := {"server": "jellyfin", "id": "X9", "kind": "movie", "title": "Bare", "art": {}}
	_eq(RemotePosters.types_of(quiet), ["Primary", "Backdrop"], "poster/ a film with both offers its poster, then its backdrop")
	_eq(RemotePosters.types_of(heat), ["Primary"], "poster/ one with a poster only offers that")
	_eq(RemotePosters.types_of(season), ["Primary"], "poster/ a season with none offers its show's")
	_eq(RemotePosters.types_of(bare), [], "poster/ an item with no picture offers none")

	var made: Array[String] = []
	var path := await RemotePosters.from_item(self, heat)
	made.append(path)
	_ok(path.begins_with(RemotePosters.root()) and path.get_extension() == "png" and FileAccess.file_exists(path),
		"poster/ the Primary is written as a PNG under the posters folder", path)
	var img := Image.load_from_file(path)
	_ok(img != null and img.get_width() == 64 and img.get_height() == 36, "poster/ and reads back as the picture the server sent")
	_ok(srv.heads.any(func(h: String) -> bool:
		return h.contains("/Items/M1/Images/Primary") and h.contains("maxWidth=%d" % RemotePosters.FETCH_WIDTH)),
		"poster/ asked for at the poster's width")
	var asked := srv.heads.size()
	_eq(await RemotePosters.from_item(self, heat), path, "poster/ the same picture picked twice is one file")
	_eq(srv.heads.size(), asked, "poster/ and the second asks the server for nothing")

	var wide := await RemotePosters.from_item(self, quiet, RemotePosters.TYPE_BACKDROP)
	made.append(wide)
	_ok(not wide.is_empty() and wide != path, "poster/ the backdrop is a file of its own")
	_ok(srv.heads.any(func(h: String) -> bool: return h.contains("/Items/M2/Images/Backdrop")), "poster/ asked as a Backdrop")

	var shows := await RemotePosters.from_item(self, season)
	made.append(shows)
	_ok(srv.heads.any(func(h: String) -> bool: return h.contains("/Items/S1/Images/Primary")),
		"poster/ a season with no picture of its own hangs its show's")

	# RomM: a game's large cover off /assets with no sign-in, written once (the query's ?ts= is encoded).
	var rsrv := KT.MultiServer.new()
	rsrv.start(func(head: String) -> String:
		return _png_reply() if head.get_slice("\r\n", 0).contains("/assets/romm/resources/roms/1/cover/big.png") else KT._reply(404, ""))
	var base := "http://127.0.0.1:%d" % rsrv.port
	var game := {"id": 7, "cover_large": "/assets/romm/resources/roms/1/cover/big.png?ts=2026-12-09 10:11:12", "cover_small": "/x/small.png"}
	var romm := await RemotePosters.from_romm(self, base, game, "Super Game")
	made.append(romm)
	_ok(romm.begins_with(RemotePosters.root()) and romm.get_file().begins_with("romm_Super Game_") and FileAccess.file_exists(romm),
		"poster/ a RomM game's cover is a PNG named for the game", romm)
	_ok(rsrv.heads.size() == 1 and not rsrv.heads[0].to_lower().contains("authorization") and rsrv.heads[0].contains("%2010%3A11%3A12"),
		"poster/ asked with no sign-in and the query encoded", str(rsrv.heads))
	_eq(await RemotePosters.from_romm(self, base, game, "Super Game"), romm, "poster/ the same cover twice is one file")
	_eq(rsrv.heads.size(), 1, "poster/ and the second asks the server for nothing")
	_eq(await RemotePosters.from_romm(self, base, {"id": 8, "cover_large": "", "cover_small": ""}, "Bare Game"), "", "poster/ a game with no cover gives none")
	_eq(await RemotePosters.from_romm(self, base, {"id": 9, "cover_large": "/assets/missing.png"}, "Gone"), "", "poster/ a cover the server lacks gives none")
	rsrv.stop()

	asked = srv.heads.size()
	_eq(await RemotePosters.from_item(self, bare), "", "poster/ an item with no picture gives none")
	_eq(await RemotePosters.from_item(self, heat, RemotePosters.TYPE_BACKDROP), "", "poster/ and a type it lacks gives none")
	_eq(srv.heads.size(), asked, "poster/ without asking the server")
	# The server has the tag listed and refuses it (404): none, and no file.
	var gone := {"server": "jellyfin", "id": "M7", "kind": "movie", "title": "Gone", "art": {"Primary": "x"}}
	_eq(await RemotePosters.from_item(self, gone), "", "poster/ a picture the server refuses gives none")
	srv.stop()
	for file: String in made:
		DirAccess.remove_absolute(file)


func _art() -> void:
	var srv := KT.MultiServer.new()
	srv.start(_answer)
	var cfg := _config_for(srv)
	cfg.save_config()
	RemoteMedia.forget_configs()

	# A film with a Thumb the server has not got and a Primary it has: the slot falls through to the next.
	var heat := {"server": "jellyfin", "id": "M1", "kind": "movie", "title": "Heat", "art": {"Thumb": "th", "Primary": "t1"}}
	var made: Array[Dictionary] = await RemoteCarriers.build(self, heat, MediaSplitter.VHS,
		[{"path": "jellyfin://video/M1", "seconds": 10200.0, "title": "Heat"}])
	_eq(made.size(), 1, "art/ the carrier is made")
	var face := RemoteMedia.sidecar_path(made[0].path)
	_ok(FileAccess.file_exists(face), "art/ Thumb refused, the face wears the Primary", face)
	_ok(not FileAccess.file_exists(RemoteMedia.sidecar_path(made[0].path, " spine")),
		"art/ a spine with no Logo or Banner is not written (the painted label stands in)")
	var img := Image.load_from_file(face)
	_eq(Vector2i(img.get_width(), img.get_height()), Vector2i(1024, 604), "art/ a poster is set on a face of the sticker's shape")
	_ok(MediaLabelArt.sidecar(made[0].path) == face, "art/ and the object's own lookup finds it")
	var thumb_first := false
	for head in srv.heads:
		var t := (head as String).get_slice(" ", 1)
		if t.contains("/Images/Thumb"):
			thumb_first = true
		if t.contains("/Images/Banner") or t.contains("/Images/Logo"):
			thumb_first = false
	_ok(thumb_first, "art/ the Thumb was asked for first")

	# A season with no picture of its own wears the show's.
	var season := {"server": "jellyfin", "id": "SE1", "kind": "season", "title": "Season 1", "art": {},
		"series": {"id": "S1", "title": "Some Show", "art": {"Primary": "s1"}}}
	var before := srv.heads.size()
	var set_made: Array[Dictionary] = await RemoteCarriers.build(self, season, MediaSplitter.DVD,
		[{"path": "jellyfin://video/E1", "seconds": 2700.0, "title": "1. Pilot"}])
	var asked: Array = srv.heads.slice(before).map(func(h: String) -> String: return h.get_slice(" ", 1))
	_ok(asked.any(func(t: String) -> bool: return t.contains("/Items/S1/Images/Box") or t.contains("/Items/S1/Images/Primary")),
		"art/ a season with none asks for its show's", str(asked))
	_ok(FileAccess.file_exists(RemoteMedia.sidecar_path(set_made[0].path)), "art/ and wears it on the DVD's front")
	_eq(set_made[0].title, "Some Show - Season 1", "art/ named for its show")

	# Backdrop and Logo only: the face is made of both.
	var quiet := {"server": "jellyfin", "id": "M2", "kind": "movie", "title": "Quiet Film", "art": {"Logo": "lg", "Backdrop": "bd"}}
	var qmade: Array[Dictionary] = await RemoteCarriers.build(self, quiet, MediaSplitter.VHS,
		[{"path": "jellyfin://video/M2", "seconds": 5700.0, "title": "Quiet Film"}])
	_ok(FileAccess.file_exists(RemoteMedia.sidecar_path(qmade[0].path)), "art/ a Backdrop with a Logo makes the face")
	_ok(FileAccess.file_exists(RemoteMedia.sidecar_path(qmade[0].path, " spine")), "art/ and the Logo makes the spine")
	var vspine := Image.load_from_file(RemoteMedia.sidecar_path(qmade[0].path, " spine"))
	_eq(Vector2i(vspine.get_width(), vspine.get_height()), Vector2i(RemoteArt.SPINE_LONG, 131),
		"art/ a tape's spine is the label's shape, laid flat: [logo] title")

	# A DVD of a season: the show's logo and backdrop are the show's even though the season has a poster of its own.
	# The spine is that logo with the title, turned down the case; the disc wears the backdrop with the logo in its ring.
	var dvd_season := {"server": "jellyfin", "id": "SE9", "kind": "season", "title": "Season 1", "art": {"Primary": "p"},
		"series": {"id": "S2", "title": "Adventure Time", "art": {"Logo": "lg", "Backdrop": "bd"}}}
	before = srv.heads.size()
	var smade: Array[Dictionary] = await RemoteCarriers.build(self, dvd_season, MediaSplitter.DVD,
		[{"path": "jellyfin://video/E1", "seconds": 2700.0, "title": "1. Pilot", "season": 1, "episode": 1},
		{"path": "jellyfin://video/E2", "seconds": 2700.0, "title": "2. Next", "season": 1, "episode": 2}])
	asked = srv.heads.slice(before).map(func(h: String) -> String: return h.get_slice(" ", 1))
	_ok(asked.any(func(t: String) -> bool: return t.contains("/Items/S2/Images/Logo")) and not asked.any(func(t: String) -> bool: return t.contains("/Items/SE9/Images/Logo")),
		"art/ the logo asked for is the show's, not the season's", str(asked))
	var spine_file := RemoteMedia.sidecar_path(smade[0].path, " spine")
	_ok(FileAccess.file_exists(spine_file), "art/ a DVD of a season with no spine picture gets [logo] title", spine_file)
	var dspine := Image.load_from_file(spine_file)
	_eq(Vector2i(dspine.get_width(), dspine.get_height()), Vector2i(78, RemoteArt.SPINE_LONG),
		"art/ and it stands as a keep case's spine does: 14 mm by 183, the row turned to read down it")
	var disc_file := RemoteMedia.sidecar_path(smade[0].path, RemoteArt.DISC_SUFFIX)
	_ok(FileAccess.file_exists(disc_file), "art/ the disc has a face of the show's backdrop and logo", disc_file)
	var dimg := Image.load_from_file(disc_file)
	_eq(Vector2i(dimg.get_width(), dimg.get_height()), Vector2i(RemoteArt.DISC_SIDE, RemoteArt.DISC_SIDE), "art/ square")

	# The pictures of one build are fetched once, not once a disc: the show's logo and backdrop for every disc of a season set.
	var six := []
	for n in 6:
		six.append({"path": "jellyfin://video/Q%d" % n, "seconds": 9000.0, "title": "%d. Long" % (n + 1), "season": 1, "episode": n + 1})
	var before_six := srv.heads.size()
	var many: Array[Dictionary] = await RemoteCarriers.build(self, dvd_season, MediaSplitter.DVD, six)
	var logos := srv.heads.slice(before_six).filter(func(h: String) -> bool: return h.contains("/Items/S2/Images/Logo"))
	_ok(many.size() >= 3 and logos.size() <= 1, "speed/ the show's logo is fetched once for all %d discs, not once each" % many.size(), str(logos.size()))

	# A stream the player keeps: its manifest and pictures are written into the library folder, where the tab lists them.
	var kept_root := "user://jf_kept_library"
	var kept: Array[Dictionary] = await RemoteCarriers.build(self, dvd_season, MediaSplitter.DVD,
		[{"path": "jellyfin://video/E1", "seconds": 2700.0, "title": "1. Pilot", "season": 1, "episode": 1}], true, Callable(), kept_root)
	_ok(not kept.is_empty() and str(kept[0].path).get_base_dir() == kept_root and FileAccess.file_exists(str(kept[0].path)),
		"kept/ a streamed carrier's manifest is in the library folder", str(kept))
	_ok(FileAccess.file_exists(RemoteMedia.sidecar_path(str(kept[0].path), " spine")) and FileAccess.file_exists(str(kept[0].path).get_basename() + ".artv"),
		"kept/ with its pictures beside it")
	_ok(RomLibrary.delete_library_entry(str(kept[0].path), kept_root) and not FileAccess.file_exists(RemoteMedia.sidecar_path(str(kept[0].path), " spine")),
		"kept/ and deleting it from the library takes the pictures too")
	DirAccess.remove_absolute(kept_root)

	# Pictures made by an older layout are made again: the spine is overwritten with a stub and its version removed.
	var stub := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	stub.save_png(spine_file)
	DirAccess.remove_absolute(smade[0].path.get_basename() + ".artv")
	await RemoteArt.write_sidecars(self, MediaSplitter.DVD, dvd_season, smade[0].path, "Adventure Time - Season 1")
	_eq(Image.load_from_file(spine_file).get_height(), RemoteArt.SPINE_LONG, "art/ a carrier with no version marker has its pictures made again")
	_ok(FileAccess.file_exists(smade[0].path.get_basename() + ".artv"), "art/ and is marked as made by this layout")

	# The disc says which season and episodes it holds (the lines are pure; how they look is a windowed probe's).
	var eps := func(season: int, from: int, to: int) -> Array:
		var l: Array = []
		for n in range(from, to + 1):
			l.append({"path": "jellyfin://video/x%d_%d" % [season, n], "seconds": 1.0, "title": "%d. x" % n, "season": season, "episode": n})
		return l
	_eq(Array(RemoteCarriers.disc_lines(dvd_season, eps.call(1, 1, 6))), ["Season 1", "Episodes 1-6"], "disc/ one season: its number and its run")
	_eq(Array(RemoteCarriers.disc_lines(dvd_season, eps.call(2, 7, 7))), ["Season 2", "Episode 7"], "disc/ a single episode")
	_eq(Array(RemoteCarriers.disc_lines({"kind": "series"}, eps.call(1, 11, 12) + eps.call(2, 1, 3))),
		["S1 - Episodes 11-12", "S2 - Episodes 1-3"], "disc/ a disc spanning two seasons has a line each")
	_eq(Array(RemoteCarriers.disc_lines({"kind": "season", "title": "Specials"}, [{"episode": 0, "title": "a"}, {"episode": 0, "title": "b"}])),
		["Specials", "Episodes 1-2"], "disc/ unnumbered episodes are numbered by place, never a bare count")
	_eq(Array(RemoteCarriers.disc_lines({"kind": "season", "title": "Season 1"}, [{"episode": 0, "title": "a"}, {"episode": 0, "title": "b"}], 6)),
		["Season 1", "Episodes 7-8"], "disc/ and a later disc of the set carries on from where the one before ended")
	_eq(RemoteCarriers.disc_lines({"kind": "movie"}, [{"path": "jellyfin://video/M1", "seconds": 1.0, "title": "Heat"}]).size(), 0,
		"disc/ a film says nothing")
	_eq(JellyfinCatalog._entry({"kind": "episode", "id": "E", "title": "Pilot", "index": 3, "season": 2, "seconds": 5}, false).get("season"), 2,
		"disc/ an episode entry knows its season")

	# The disc takes its picture where it is: no Disc picture, no backdrop: the cover fills it; a logo alone is its next.
	var cover_film := {"server": "jellyfin", "id": "M1", "kind": "movie", "title": "Heat", "art": {"Primary": "t1"}}
	var cmade: Array[Dictionary] = await RemoteCarriers.build(self, cover_film, MediaSplitter.DVD,
		[{"path": "jellyfin://video/M1", "seconds": 10200.0, "title": "Heat"}])
	var cdisc := Image.load_from_file(RemoteMedia.sidecar_path(cmade[0].path, RemoteArt.DISC_SUFFIX))
	_ok(cdisc != null and cdisc.get_width() == 64, "art/ with only a poster the disc wears it (the disc cuts it to a square)")
	var logo_film := {"server": "jellyfin", "id": "M4", "kind": "movie", "title": "Logo Film", "art": {"Logo": "lg"}}
	var lmade: Array[Dictionary] = await RemoteCarriers.build(self, logo_film, MediaSplitter.DVD,
		[{"path": "jellyfin://video/M4", "seconds": 6000.0, "title": "Logo Film"}])
	var ldisc := Image.load_from_file(RemoteMedia.sidecar_path(lmade[0].path, RemoteArt.DISC_SUFFIX))
	_ok(ldisc != null and ldisc.get_width() == RemoteArt.DISC_SIDE, "art/ with a logo alone it sits on a dark ground")
	# The disc object wears what is beside its media.
	var disc := (load("res://Scenes/Objects/media/dvd_disc.tscn") as PackedScene).instantiate() as DVDDisc
	disc.dvd_path = smade[0].path
	add_child(disc)
	var worn := false
	for f in 240:
		if disc._mat != null and disc._mat.get_shader_parameter("label_tex") != null:
			worn = true
			break
		await get_tree().process_frame
	_ok(worn, "art/ a DVD disc wears the disc picture beside its manifest")
	_ok(not disc._label.visible, "art/ and its floating title steps aside for it")
	disc.queue_free()
	var plain_disc := (load("res://Scenes/Objects/media/dvd_disc.tscn") as PackedScene).instantiate() as DVDDisc
	plain_disc.dvd_path = "user://no_such_dvd.iso"
	add_child(plain_disc)
	for f in 5:
		await get_tree().process_frame
	_ok(plain_disc._label.visible and plain_disc._mat.get_shader_parameter("label_tex") == null, "art/ a disc with no picture keeps its title text")
	plain_disc.queue_free()

	# Nothing at all: no file, and no picture is asked for.
	var bare := {"server": "jellyfin", "id": "X9", "kind": "movie", "title": "Bare", "art": {}}
	before = srv.heads.size()
	var bmade: Array[Dictionary] = await RemoteCarriers.build(self, bare, MediaSplitter.VHS,
		[{"path": "jellyfin://video/X9", "seconds": 1000.0, "title": "Bare"}])
	_eq(srv.heads.size(), before, "art/ an item with no pictures asks for none")
	_ok(not FileAccess.file_exists(RemoteMedia.sidecar_path(bmade[0].path)), "art/ and writes none")
	srv.stop()

	# What the slot table says, with no server.
	_eq(RemoteArt.pick({"Primary": "a", "Box": "b"}, ["Box", "Primary"]), "Box", "art/ a DVD front takes the Box before the Primary")
	_eq(RemoteArt.pick({"Primary": "a"}, ["Box", "Primary"]), "Primary", "art/ and the Primary without one")
	_eq(RemoteArt.pick({"Backdrop": "a"}, ["Thumb", "Backdrop+Logo", "Primary"]), "", "art/ a backdrop with no logo is not a face of its own")
	_eq(RemoteArt.pick({"Backdrop": "a", "Logo": "b"}, ["Thumb", "Backdrop+Logo", "Primary"]), "Backdrop+Logo", "art/ with its logo it is")
	_ok(RemoteArt.decode(PackedByteArray([0x3c, 0x68, 0x74, 0x6d, 0x6c, 0x3e, 0, 0, 0, 0, 0, 0, 0])) == null,
		"art/ an HTML error page is not an image")


func _downloads() -> void:
	var srv := KT.MultiServer.new()
	srv.start(_answer)
	var cfg := _config_for(srv)
	cfg.save_config()
	RemoteMedia.forget_configs()
	var scratch := "user://jellyfin_tests_%d" % Time.get_ticks_usec()
	RemoteDownloads.test_root = scratch
	# The room on this machine's own drive is not what is being tested.
	RemoteDownloads.test_space = RemoteDownloads.MIN_FREE_VIDEO
	# A film: one file in the videos folder, named for it, with its picture beside it.
	var heat := {"server": "jellyfin", "id": "M1", "kind": "movie", "title": "Heat", "art": {"Primary": "t1"}}
	var film := [{"path": "jellyfin://video/M1", "seconds": 10200.0, "title": "Heat", "ext": "mkv"}]
	RemoteDownloads.test_space = RemoteDownloads.MIN_FREE_VIDEO - 1
	var full: Dictionary = await RemoteDownloads.download(self, heat, MediaSplitter.VHS, film)
	_ok(not full.ok and str(full.error).contains("free space") and full.paths.is_empty(),
		"download/ a drive with too little room is refused, saying so", str(full))
	_ok(srv.heads.is_empty() and not FileAccess.file_exists(scratch + "/videos/Heat.mkv"),
		"download/ before the server is asked for anything")
	RemoteDownloads.test_space = RemoteDownloads.MIN_FREE_VIDEO
	var got: Dictionary = await RemoteDownloads.download(self, heat, MediaSplitter.VHS, film)
	_ok(got.ok and got.paths.size() == 1, "download/ a film comes down", str(got))
	_eq(str(got.paths[0]), scratch + "/videos/Heat.mkv", "download/ as <videos>/<Title>.<container>")
	_eq(FileAccess.get_file_as_string(scratch + "/videos/Heat.mkv"), "FILE M1", "download/ the original file's bytes")
	_ok(FileAccess.file_exists(scratch + "/videos/Heat.png"), "download/ with its picture beside it, where the tape finds it")
	_eq(MediaLabelArt.sidecar(scratch + "/videos/Heat.mkv"), scratch + "/videos/Heat.png", "download/ (the object's own lookup)")
	_ok(not FileAccess.file_exists(scratch + "/videos/Heat.mkv.part"), "download/ no .part is left")

	# Six episodes on tapes: a playlist and a folder each, read back by the library's own code.
	var season := {"server": "jellyfin", "id": "SE1", "kind": "season", "title": "Season 1", "art": {},
		"series": {"id": "S1", "title": "Some Show", "art": {}}}
	var entries: Array = []
	for i in 6:
		entries.append({"path": "jellyfin://video/E%d" % (i + 1), "seconds": 2700.0, "title": "Ep %d" % (i + 1), "ext": "mp4"})
	var many: Dictionary = await RemoteDownloads.download(self, season, MediaSplitter.VHS, entries)
	_ok(many.ok and many.paths.size() == 2, "download/ a season is a playlist per tape", str(many))
	_eq(str(many.paths[0]), scratch + "/videos/Some Show - Season 1 - Tape 1 of 2.m3u", "download/ named as the stream's carrier is")
	var back := RomLibrary.scan_videos(scratch + "/videos")
	_ok(back.any(func(v: Dictionary) -> bool: return str(v.path) == str(many.paths[0])), "download/ the Videos tab lists the playlist", str(back))
	_eq(RomLibrary.playlist_entries(str(many.paths[0]), RomLibrary.VIDEO_EXTENSIONS).size(), 3, "download/ naming its three episodes, found on disk")
	_eq(FileAccess.get_file_as_string(scratch + "/videos/Some Show - Season 1 - Tape 1 of 2/02 Ep 2.mp4"), "FILE E2", "download/ in order")

	# Music: an album is a folder of tracks with a cover.
	var album := {"server": "jellyfin", "id": "AL", "kind": "album", "title": "Mix", "art": {"Primary": "p"}}
	var tracks: Dictionary = await RemoteDownloads.download(self, album, MediaSplitter.CD,
		[{"path": "jellyfin://audio/A1", "seconds": 240.0, "title": "Song one", "ext": "flac"},
		 {"path": "jellyfin://audio/A2", "seconds": 300.0, "title": "Song two", "ext": "weird"}])
	_ok(tracks.ok and str(tracks.paths[0]) == scratch + "/music/Mix", "download/ an album is its folder", str(tracks))
	_ok(FileAccess.file_exists(scratch + "/music/Mix/01 Song one.flac") and FileAccess.file_exists(scratch + "/music/Mix/02 Song two.mp3"),
		"download/ numbered tracks; an unlisted container is kept under one the library lists")

	# A server that fails leaves nothing behind.
	srv.stop()
	var gone: Dictionary = await RemoteDownloads.download(self, heat, MediaSplitter.DVD,
		[{"path": "jellyfin://video/M1", "seconds": 10200.0, "title": "Heat", "ext": "mkv"}])
	_ok(not gone.ok and not FileAccess.file_exists(scratch + "/dvd/Heat.mkv") and not FileAccess.file_exists(scratch + "/dvd/Heat.mkv.part"),
		"download/ a failed one is an error and leaves no file", str(gone))
	# A retry that fails part-way keeps what an EARLIER try fetched: only its own files go.
	var tape1 := scratch + "/videos/Some Show - Season 1 - Tape 1 of 2"
	DirAccess.remove_absolute(tape1 + "/03 Ep 3.mp4")
	var retry: Dictionary = await RemoteDownloads.download(self, season, MediaSplitter.VHS, entries)
	_ok(not retry.ok and not FileAccess.file_exists(tape1 + "/03 Ep 3.mp4"), "download/ a retry with the server gone fails", str(retry))
	_ok(FileAccess.file_exists(tape1 + "/01 Ep 1.mp4") and FileAccess.file_exists(tape1 + "/02 Ep 2.mp4"),
		"download/ and leaves the episodes an earlier try kept")
	RemoteDownloads.test_root = ""
	RemoteDownloads.test_space = -1
	_remove_tree(scratch)


func _remove_tree(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_remove_tree(path.path_join(sub))
	for f in dir.get_files():
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)
