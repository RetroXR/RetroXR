## remote_media_tests — a film or a song on Jellyfin / Subsonic as something a deck
## plays: its name in a scene, its manifest, and the URL made only at play time.
##
##   path/      which strings are remote, the id after the scheme, the server's name
##   manifest/  write -> read back through RomLibrary's own playlist code: the order,
##              the `#EXTINF` lengths, `#SIDE B`, one folder per carrier, safe names
##   library/   a streamed title kept in a library folder: listed by the tab "On this device" and deleted from it with
##              its pictures (and a download's episodes), never a file the player made
##   play/      the URL libVLC gets is made from the CURRENT configuration, holds the
##              credential, and is NEVER in the manifest or a saved string
##   lengths/   a tape's length and a tape side's layout come from the manifest
##   decks/     a disc plays a manifest's titles; a deck lists a remote track
##   modapi/    a mod that is a whole client speaks to the server through ModMediaServers (the game signs the call,
##              the credential never leaves it): account, request, download, open_url
##   posters/   a server's picture as a poster file: PNG under the posters folder, named for
##              the title, capped at the Poster's own size, nothing for what is no image
extends "res://Tests/test_suite.gd"

const KT := preload("res://Tests/kavita_tests.gd")


func _ready() -> void:
	suite_tag = "remote"
	MusicLengths.test_mode = true
	_paths()
	_manifest()
	_library()
	_play()
	_lengths()
	_decks()
	await _mod_api()
	_posters()
	_finish()


func _paths() -> void:
	_ok(RemoteMedia.is_remote("jellyfin://video/abc") and RemoteMedia.is_remote("jellyfin://audio/abc")
		and RemoteMedia.is_remote("subsonic://song/42"), "path/ the three schemes are remote")
	_ok(not RemoteMedia.is_remote("kavita://chapter/4") and not RemoteMedia.is_remote("komga://book/x")
		and not RemoteMedia.is_remote("/home/a/b.mp4") and not RemoteMedia.is_remote("https://x/y.mp4"),
		"path/ a book of Kavita or Komga, a file and a plain URL are not")
	_eq(RemoteMedia.id_of("jellyfin://video/abc-123"), "abc-123", "path/ the id after the scheme")
	_eq(RemoteMedia.id_of("/home/a/b.mp4"), "", "path/ a file has none")
	_eq([RemoteMedia.server_name("jellyfin://audio/x"), RemoteMedia.server_name("subsonic://song/1"),
		RemoteMedia.server_name("/a.mp3")], ["Jellyfin", "Subsonic", ""], "path/ each says its own name")
	_eq(RemoteMedia.video_path("v1"), "jellyfin://video/v1", "path/ the builders")
	_eq(RemoteMedia.audio_path("a1"), "jellyfin://audio/a1", "path/ for audio")
	_eq(RemoteMedia.song_path("s1"), "subsonic://song/s1", "path/ and a song")


func _manifest() -> void:
	var entries := [
		{"path": RemoteMedia.song_path("s1"), "seconds": 200.0, "title": "One"},
		{"path": RemoteMedia.song_path("s2"), "seconds": 185.5, "title": "Two, with a comma"},
		{"path": RemoteMedia.song_path("s3"), "seconds": 301.0, "title": "Three"},
	]
	var path := RemoteMedia.write_manifest("Some: Album/Title", entries, 2)
	_ok(not path.is_empty() and FileAccess.file_exists(path), "manifest/ is written", path)
	_ok(path.begins_with(RemoteMedia.ROOT) and path.ends_with(".m3u"), "manifest/ under the remote folder, as an m3u", path)
	_eq(path.get_file(), "Some Album Title.m3u", "manifest/ named from the title with no separator or colon")
	_eq(RemoteMedia.write_manifest("Some: Album/Title", entries, 2), path, "manifest/ the same carrier is the same path")
	_ok(RemoteMedia.write_manifest("Some: Album/Title", entries, -1) != path, "manifest/ another layout is another folder")
	var back := RomLibrary.playlist_entries(path, RomLibrary.MUSIC_EXTENSIONS)
	_eq(Array(back), [RemoteMedia.song_path("s1"), RemoteMedia.song_path("s2"), RemoteMedia.song_path("s3")],
		"manifest/ the playlist code reads the entries back, in order")
	_eq(RomLibrary.playlist_side_b_from(path, RomLibrary.MUSIC_EXTENSIONS), 2, "manifest/ and where side B begins")
	_eq([RemoteMedia.length_of(RemoteMedia.song_path("s1")), RemoteMedia.length_of(RemoteMedia.song_path("s2"))],
		[200.0, 185.0], "manifest/ the lengths come from #EXTINF (whole seconds)")
	_eq(RemoteMedia.length_of(RemoteMedia.song_path("nowhere")), -1.0, "manifest/ an entry nobody described has none")
	var text := FileAccess.get_file_as_string(path)
	_ok(text.contains("#PLAYLIST:Some: Album/Title") and text.contains("#EXTINF:185,Two, with a comma"),
		"manifest/ the title and each entry's title are kept as written", text)
	_eq(RemoteMedia.extinf_seconds("#EXTINF:123,x"), 123.0, "manifest/ #EXTINF parses")
	_eq(RemoteMedia.extinf_seconds("#EXTINF:-1,Live"), 0.0, "manifest/ -1 (unknown) is no length")
	_eq(RemoteMedia.extinf_seconds("#EXTINF:240 tvg-id=\"a\",x"), 240.0, "manifest/ attributes after the number are ignored")
	_eq(RemoteMedia.extinf_seconds("# comment"), 0.0, "manifest/ another comment says nothing")
	_eq(RemoteMedia.safe_name("  A/B\\C:D*E?F\"G<H>I|J  "), "A B C D E F G H I J", "manifest/ every character a file system refuses")
	_eq(RemoteMedia.safe_name("x".repeat(200)).length(), 80, "manifest/ a name is 80 characters at most")
	_eq(RemoteMedia.safe_name(" . "), "Untitled", "manifest/ and never empty")
	_eq(RemoteMedia.sidecar_path(path), path.get_basename() + ".png", "manifest/ its art sits beside it")
	_eq(RemoteMedia.sidecar_path(path, " spine"), path.get_basename() + " spine.png", "manifest/ and the spine's")
	# Side layout: the existing album code on a manifest.
	var sides := RomLibrary.music_sides(path)
	_eq([(sides["a"] as PackedStringArray).size(), (sides["b"] as PackedStringArray).size(), sides["marked"]],
		[2, 1, true], "manifest/ music_sides cuts it at #SIDE B")
	_eq(Array(RomLibrary.music_tracks(path)).size(), 3, "manifest/ an album that is a manifest has its tracks")
	# What a screen calls a track: its title from the manifest, never the id in its address.
	_eq([RemoteMedia.display_name(RemoteMedia.song_path("s2")), RemoteMedia.title_of(RemoteMedia.song_path("s3"))],
		["Two, with a comma", "Three"], "names/ a track is called by the title its manifest gave")
	_eq(RemoteMedia.display_name(RemoteMedia.song_path("never-described")), "Untitled", "names/ one no manifest named is not shown as its id")
	_eq(RemoteMedia.display_name("C:/music/Album/01 Song.flac"), "01 Song", "names/ a file keeps its name, with no extension")
	_eq(RemoteMedia.extinf_title("#EXTINF:240,Song, with a comma"), "Song, with a comma", "names/ #EXTINF's title is all after the first comma")
	_eq(RemoteMedia.extinf_title("#EXTINF:240"), "", "names/ and none when there is no comma")
	# A name a fresh run has not heard yet comes back with the playlist being read, as the CD player reads it.
	RemoteMedia._titles.clear()
	_eq(RemoteMedia.display_name(RemoteMedia.song_path("s1")), "Untitled", "names/ (a fresh run knows none)")
	RomLibrary.music_tracks(path)
	_eq(RemoteMedia.display_name(RemoteMedia.song_path("s1")), "One", "names/ reading the playlist names them")
	_eq(MediaDebug.file_rows(RemoteMedia.song_path("s1")), [["File", "One"], ["From", RemoteMedia.server_name(RemoteMedia.song_path("s1"))]],
		"names/ the debug rows show the title and the server, not the id")
	_eq(RetroAudioPlayer.track_rows(PackedStringArray([RemoteMedia.song_path("s2")]), 0, "x")[0][1].begins_with("Two, with a comma"), true,
		"names/ and so does the deck's track list")


func _library() -> void:
	var root := "user://remote_media_tests_library"
	DirAccess.make_dir_recursive_absolute(root)
	var entries := [{"path": RemoteMedia.video_path("e1"), "seconds": 1500.0, "title": "1. Pilot"},
		{"path": RemoteMedia.video_path("e2"), "seconds": 1500.0, "title": "2. Next"}]
	var path := RemoteMedia.write_manifest("Show - Season 1", entries, -1, root, "vhs")
	_eq(path, root.path_join("Show - Season 1.m3u"), "library/ a kept stream is <folder>/<Title>.m3u, beside a download's files")
	_ok(RemoteMedia.is_manifest(path) and RemoteMedia.is_server_made(path), "library/ and is still a manifest (netplay sends it inline)")
	_eq(Array(RomLibrary.playlist_entries(path, RomLibrary.VIDEO_EXTENSIONS)), [RemoteMedia.video_path("e1"), RemoteMedia.video_path("e2")],
		"library/ the playlist code reads its items")
	_eq(RomLibrary.scan_videos(root).map(func(r: Dictionary) -> String: return str(r.label)), ["Show - Season 1"],
		"library/ the Videos tab lists it")
	_eq(RemoteMedia.write_manifest("Show - Season 1", entries, -1, root, "vhs"), path, "library/ the same carrier again is the same file")
	var other := RemoteMedia.write_manifest("Show - Season 1", entries, 1, root, "cassette")
	_eq(other.get_file(), "Show - Season 1 (cassette).m3u", "library/ other contents under the same title take the kind's name, the first kept")
	# A download of the same title (a playlist with no mark) is never overwritten by a stream.
	var plain := root.path_join("Mine.m3u")
	var h := FileAccess.open(plain, FileAccess.WRITE)
	h.store_string("#EXTM3U\nMine/01 a.mkv\n")
	h.close()
	var kept := RemoteMedia.write_manifest("Mine", entries, -1, root, "vhs")
	_eq(kept.get_file(), "Mine (vhs).m3u", "library/ a list of the player's with that title stays as it was")
	_ok(FileAccess.get_file_as_string(plain).contains("Mine/01 a.mkv") and not RemoteMedia.is_manifest(plain), "library/ and is no manifest")

	# Deleting it takes its pictures; a picture with no .artv is the player's and stays.
	for suffix: String in ["", " back", " spine", " disc"]:
		var png := FileAccess.open(root.path_join("Show - Season 1" + suffix + ".png"), FileAccess.WRITE)
		png.store_8(1)
		png.close()
	var artv := FileAccess.open(root.path_join("Show - Season 1.artv"), FileAccess.WRITE)
	artv.store_string("4")
	artv.close()
	var theirs := FileAccess.open(root.path_join("Mine.png"), FileAccess.WRITE)
	theirs.store_8(1)
	theirs.close()
	_ok(RomLibrary.delete_library_entry(path, root) and not FileAccess.file_exists(path), "library/ the stream is deleted from the tab")
	var left: Array = []
	for suffix: String in ["", " back", " spine", " disc"]:
		if FileAccess.file_exists(root.path_join("Show - Season 1" + suffix + ".png")):
			left.append(suffix)
	_eq(left, [], "library/ and its four pictures with it")
	_ok(not FileAccess.file_exists(root.path_join("Show - Season 1.artv")), "library/ and the mark that said they were ours")
	RomLibrary.delete_library_entry(plain, root)
	_ok(FileAccess.file_exists(root.path_join("Mine.png")), "library/ a picture the app did not make stays when the player's own list goes")

	# A downloaded set: its playlist is marked, its episodes are in a folder of the root, and they go too (the folder once empty).
	DirAccess.make_dir_recursive_absolute(root.path_join("Set"))
	for n: String in ["01 a.mkv", "02 b.mkv"]:
		var ep := FileAccess.open(root.path_join("Set").path_join(n), FileAccess.WRITE)
		ep.store_8(1)
		ep.close()
	var keep_other := FileAccess.open(root.path_join("Set").path_join("03 other.mkv"), FileAccess.WRITE)
	keep_other.store_8(1)
	keep_other.close()
	var list := root.path_join("Set.m3u")
	var lf := FileAccess.open(list, FileAccess.WRITE)
	lf.store_string("#EXTM3U\n%s\nSet/01 a.mkv\nSet/02 b.mkv\n" % RemoteMedia.MARKER)
	lf.close()
	RomLibrary.delete_library_entry(list, root)
	_ok(not FileAccess.file_exists(root.path_join("Set/01 a.mkv")) and not FileAccess.file_exists(root.path_join("Set/02 b.mkv")),
		"library/ a downloaded set's episodes go with its playlist")
	_ok(FileAccess.file_exists(root.path_join("Set/03 other.mkv")), "library/ a file in that folder the list does not name stays")
	# A list of the player's own, naming files in a folder, deletes none of them.
	var own := root.path_join("Own.m3u")
	var of := FileAccess.open(own, FileAccess.WRITE)
	of.store_string("#EXTM3U\nSet/03 other.mkv\n")
	of.close()
	RomLibrary.delete_library_entry(own, root)
	_ok(FileAccess.file_exists(root.path_join("Set/03 other.mkv")), "library/ a playlist the app did not mark takes no file with it")
	_remove_dir(root)


func _remove_dir(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.include_hidden = true
	for f: String in dir.get_files():
		DirAccess.remove_absolute(path.path_join(f))
	for d: String in dir.get_directories():
		_remove_dir(path.path_join(d))
	DirAccess.remove_absolute(path)


func _play() -> void:
	var jf_path := JellyfinConfig.config_path()
	var sb_path := SubsonicConfig.config_path()
	var jf_saved: Variant = _snapshot_file(jf_path)
	var sb_saved: Variant = _snapshot_file(sb_path)
	# Not set up: nothing plays and the player is told where to fix it.
	JellyfinConfig.new().save_config()
	SubsonicConfig.new().save_config()
	RemoteMedia.forget_configs()
	_eq(RemoteMedia.playable("jellyfin://video/v1"), "", "play/ Jellyfin not set up: no URL")
	_ok(RemoteMedia.problem("jellyfin://video/v1").contains("OPTIONS > Connectors > Jellyfin"),
		"play/ and the message says where", RemoteMedia.problem("jellyfin://video/v1"))
	_ok(RemoteMedia.problem("subsonic://song/s").contains("Subsonic"), "play/ the same for Subsonic")
	_eq(RemoteMedia.problem("/home/a/b.mp4"), "", "play/ a file has no problem")
	_eq(RemoteMedia.playable("/home/a/b.mp4"), "/home/a/b.mp4", "play/ a file is handed on as it is")

	var jf := JellyfinConfig.new()
	jf.enabled = true
	jf.base_url = "http://jf.lan:8096"
	jf.access_token = "TOKEN+1"
	jf.user_id = "U1"
	jf.device_id = "dev1"
	jf.save_config()
	RemoteMedia.forget_configs()
	var film := RemoteMedia.playable("jellyfin://video/v1")
	_eq(film, "http://jf.lan:8096/Videos/v1/stream?static=true&MediaSourceId=v1&api_key=TOKEN%2B1",
		"play/ a film streams as the server holds it, the token as api_key (encoded)")
	_eq(RemoteMedia.playable("jellyfin://audio/a1"),
		"http://jf.lan:8096/Audio/a1/stream?static=true&MediaSourceId=a1&api_key=TOKEN%2B1", "play/ a song through Audio/")
	jf.quality = JellyfinConfig.QUALITY_720
	jf.save_config()
	# The file's time is whole seconds: a changed config in the same second is read by forgetting.
	RemoteMedia.forget_configs()
	var low := RemoteMedia.playable("jellyfin://video/v1")
	_ok(low.contains("/Videos/v1/stream.ts?") and low.contains("MaxHeight=720") and low.contains("VideoCodec=h264")
		and low.contains("DeviceId=dev1"), "play/ 720p asks the server to transcode down", low)

	var sb := SubsonicConfig.new()
	sb.enabled = true
	sb.base_url = "http://nd.lan:4533"
	sb.username = "ann marie"
	sb.salt = "abc123"
	sb.token = SubsonicConfig.token_for("secret", "abc123")
	sb.save_config()
	RemoteMedia.forget_configs()
	var song := RemoteMedia.playable("subsonic://song/s 9")
	_ok(song.begins_with("http://nd.lan:4533/rest/stream.view?u=ann%20marie&t=" + sb.token
		+ "&s=abc123&v=1.16.1&c=RetroXR&f=json") and song.ends_with("&id=s%209&format=raw"), "play/ a song: the API's own query, the id encoded, as the server holds it", song)
	sb.max_bitrate = 128
	sb.save_config()
	RemoteMedia.forget_configs()
	_ok(RemoteMedia.playable("subsonic://song/s1").ends_with("&id=s1&maxBitRate=128"), "play/ a bitrate cap makes the server transcode")
	_eq(SubsonicConfig.token_for("secret", "abc123"), ("secretabc123").md5_text(), "play/ the token is md5(password + salt)")

	# The credential reaches a libVLC URL and nothing that is kept.
	var entries := [{"path": "jellyfin://video/v1", "seconds": 60.0, "title": "T"}, {"path": "subsonic://song/s1", "seconds": 5.0, "title": "S"}]
	var manifest := RemoteMedia.write_manifest("Secret check", entries)
	var kept := FileAccess.get_file_as_string(manifest)
	_ok(not kept.contains("TOKEN") and not kept.contains(sb.token) and not kept.contains("api_key") and not kept.contains("secret"),
		"play/ no credential in a manifest", kept)
	var cfg_text := FileAccess.get_file_as_string(sb_path)
	_ok(not cfg_text.contains("password") and not cfg_text.contains("\"secret\""), "play/ no password in the configuration file")

	_restore_file(jf_path, jf_saved)
	_restore_file(sb_path, sb_saved)
	RemoteMedia.forget_configs()


func _lengths() -> void:
	var entries := [
		{"path": RemoteMedia.video_path("e1"), "seconds": 1320.0, "title": "E1"},
		{"path": RemoteMedia.video_path("e2"), "seconds": 1290.0, "title": "E2"},
		{"path": RemoteMedia.video_path("e3"), "seconds": 1350.0, "title": "E3"}]
	var tape := RemoteMedia.write_manifest("Lengths Tape", entries)
	_eq(VCRTape.recording_length(tape), 3960.0, "lengths/ a tape of a manifest is as long as its entries added up")
	_eq(VCRTape.cassette_for(3960.0), 90, "lengths/ and goes on the cassette that holds it (66 minutes: T-90)")
	_eq(VCRTape.file_length(RemoteMedia.video_path("e2")), 1290.0, "lengths/ a remote entry's length")
	_eq(VCRTape.file_length(RemoteMedia.video_path("unheard")), 0.0, "lengths/ one nobody described is unknown, not an error")
	_eq(RemoteMedia.weight_of(RemoteMedia.video_path("e1")), 1320000000, "lengths/ a deck weighs it by its seconds")
	_eq(RemoteMedia.weight_of(RemoteMedia.video_path("unheard")), 0, "lengths/ and an unknown one by nothing")
	var songs := PackedStringArray([RemoteMedia.song_path("l1"), RemoteMedia.song_path("l2")])
	RemoteMedia.note_length(songs[0], 100.0)
	RemoteMedia.note_length(songs[1], 250.0)
	_eq(Array(MusicLengths.lengths_now(songs)), [100.0, 250.0], "lengths/ the cassette's side layout asks MusicLengths and gets the server's seconds")
	_ok(MusicLengths.all_known(songs), "lengths/ so they are all known: nothing is probed")
	MusicLengths.remember(songs[0], 111.0)
	_eq(MusicLengths.lengths_now(PackedStringArray([songs[0]]))[0], 111.0, "lengths/ remember() reaches the same place")
	var asked := [false]
	MusicLengths.request(PackedStringArray([RemoteMedia.song_path("never-measured")]), func() -> void: asked[0] = true)
	_ok(not asked[0], "lengths/ a track on a server is never sent to the probe")


func _decks() -> void:
	var entries := [
		{"path": RemoteMedia.video_path("t1"), "seconds": 1300.0, "title": "T1"},
		{"path": RemoteMedia.video_path("t2"), "seconds": 1300.0, "title": "T2"}]
	var disc := RemoteMedia.write_manifest("Disc of two", entries)
	_eq(Array(DVDPlayer._titles_of(disc)), [RemoteMedia.video_path("t1"), RemoteMedia.video_path("t2")],
		"decks/ a disc that is a manifest has a title for each entry")
	_eq(Array(DVDPlayer._titles_of("/dvd/Movie.iso")), ["/dvd/Movie.iso"], "decks/ a disc image is its own one title")
	_ok(DVDPlayer._is_disc_image("/dvd/Movie.iso") and DVDPlayer._is_disc_image("/dvd/x.IMG"), "decks/ an image is played by dvdnav")
	_ok(not DVDPlayer._is_disc_image("/dvd/Movie.mkv"), "decks/ a plain video (a download) is played as a video")
	var rows := RetroAudioPlayer.track_rows(PackedStringArray([RemoteMedia.song_path("r1")]), 0, "Album")
	_ok(str(rows[0][1]).contains("Subsonic") and not str(rows[0][1]).contains("MISSING"),
		"decks/ a remote track is listed by its server and is not MISSING", str(rows))


# ───────────────────────────────── mod api ─────────────────────────────────

func _jellyfin_config(srv: Object, token := "TOK") -> JellyfinConfig:
	var cfg := JellyfinConfig.new()
	cfg.enabled = true
	cfg.base_url = "http://127.0.0.1:%d" % srv.port
	cfg.access_token = token
	cfg.user_id = "U1"
	cfg.device_id = "dev1"
	return cfg



func _mod_api() -> void:
	var ms := ModMediaServers.new()
	# The player's real connections are never touched: both kinds are an empty, unconfigured one first.
	RemoteMedia.live_jellyfin = JellyfinConfig.new()
	RemoteMedia.live_subsonic = SubsonicConfig.new()
	_eq(await ms.request("jellyfin", self, "/Users/U1/Views"), {"ok": false, "code": 0, "error": "jellyfin is not set up", "data": null},
		"modapi/ a connector that is not set up answers 'not set up', no request")
	_eq([ms.account("jellyfin"), ms.open_url("jellyfin", "/x"), ms.open_url("plex", "/x")], [{}, "", ""], "modapi/ and has no account and no address")

	# Two fresh frames before the first request: every group before this one runs in ONE frame (tens of
	# seconds with the whole run in parallel), and an HTTPRequest's timeout Timer is charged the current frame's
	# delta on its first tick, time spent before it started included. Past 30 s the request "timed out"
	# (result 13) before it was sent, although the server answered in 4 ms. One frame is not enough: the frame
	# after the long one has the long one as its delta.
	await get_tree().process_frame
	await get_tree().process_frame
	var srv := KT.MultiServer.new()
	srv.start(func(head: String) -> String:
		var target := head.get_slice("\r\n", 0).get_slice(" ", 1)
		if target.begins_with("/Users/U1/Views"):
			return KT._reply(200, '{"Items":[{"Id":"L1","Name":"Movies"}]}')
		if target.begins_with("/Items/V1/Subtitles"):
			return "BYTES:200:" + Marshalls.raw_to_base64("WEBVTT\n".to_utf8_buffer())
		return KT._reply(404, ""))
	var cfg := _jellyfin_config(srv)
	cfg.username = "dana"
	RemoteMedia.live_jellyfin = cfg
	_eq(ms.account("jellyfin"), {"user_id": "U1", "user": "dana", "device_id": "dev1"}, "modapi/ Jellyfin: who the connection is, no secret in it")
	var res: Dictionary = await ms.request("jellyfin", self, "/Users/U1/Views")
	_ok(res.ok and (res.data as Dictionary).Items.size() == 1, "modapi/ Jellyfin: a call is made and answered", str(res))
	_ok((srv.heads[0] as String).contains('Token="TOK"'), "modapi/ and signed by the game, with the player's own token")
	res = await ms.request("jellyfin", self, "/Users/U1/Nothing")
	_ok(not res.ok and int(res.code) == 404, "modapi/ a refusal or a miss comes back as it is (404)", str(res))
	var file := "user://progress_sync_modapi.vtt"
	res = await ms.download("jellyfin", self, "/Items/V1/Subtitles/1/0/Stream.vtt", file)
	_ok(res.ok and FileAccess.get_file_as_string(file).begins_with("WEBVTT"), "modapi/ Jellyfin: a file is saved where asked", str(res))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	var url := ms.open_url("jellyfin", "/Videos/V1/stream?static=true", {"MediaSourceId": "M 1"})
	_ok(url.begins_with("%s/Videos/V1/stream?static=true&MediaSourceId=M%%201&api_key=TOK" % cfg.base_url),
		"modapi/ Jellyfin: the address to open now carries the credential and the parameters", url.replace("TOK", "***"))
	var bare_url := ms.open_url("jellyfin", "/Videos/V1/stream", {"static": "true"})
	_eq(bare_url, "%s/Videos/V1/stream?static=true&api_key=TOK" % cfg.base_url,
		"modapi/ Jellyfin: with no query in the endpoint the first parameter opens one")
	srv.stop()
	RemoteMedia.live_jellyfin = null

	srv = KT.MultiServer.new()
	srv.start(func(head: String) -> String:
		if head.contains("/rest/getAlbum.view?") and head.contains("id=al1"):
			return KT._reply(200, '{"subsonic-response":{"status":"ok","album":{"id":"al1","name":"First"}}}')
		return KT._reply(200, '{"subsonic-response":{"status":"failed","error":{"code":70,"message":"nope"}}}'))
	var sb := SubsonicConfig.new()
	sb.enabled = true
	sb.base_url = "http://127.0.0.1:%d" % srv.port
	sb.username = "ann"
	sb.salt = "SALT"
	sb.token = "TOKEN"
	RemoteMedia.live_subsonic = sb
	_eq(ms.account("subsonic"), {"user": "ann"}, "modapi/ Subsonic: who, and no salt or token")
	res = await ms.request("subsonic", self, "getAlbum", HTTPClient.METHOD_GET, {"id": "al1"})
	_ok(res.ok and (res.data as Dictionary).album.name == "First", "modapi/ Subsonic: a method with its parameters", str(res))
	res = await ms.request("subsonic", self, "getAlbum", HTTPClient.METHOD_GET, {"id": "zz"})
	_ok(not res.ok and int(res.code) == 70, "modapi/ and a server-side error is its own code", str(res))
	var song := ms.open_url("subsonic", "stream", {"id": "s1"})
	_ok(song.contains("/rest/stream.view?") and song.contains("id=s1") and song.contains("t=TOKEN"), "modapi/ Subsonic: the address to open now is signed")
	srv.stop()
	RemoteMedia.live_subsonic = null
	var leaky: Array = []
	for method: Dictionary in ms.get_method_list():
		if str(method.name).contains("token") or str(method.name).contains("password") or str(method.name).contains("secret"):
			leaky.append(method.name)
	_eq(leaky, [], "modapi/ still no method that hands out a token, a password or a secret")


func _posters() -> void:
	var before := DirAccess.get_files_at(RemotePosters.root())
	var scratch := "user://remote_media/tmp_poster_test"
	DirAccess.make_dir_recursive_absolute(scratch)
	# A cover is kept as the server sent it, under a name that says nothing of its format.
	var big := Image.create(3000, 100, false, Image.FORMAT_RGBA8)
	big.fill(Color(0.1, 0.5, 0.9))
	var jpg := scratch.path_join("cover.img")
	var f := FileAccess.open(jpg, FileAccess.WRITE)
	f.store_buffer(big.save_jpg_to_buffer(0.9))
	f.close()
	var made := RemotePosters.from_cover_file(jpg, "kavita", "series_1", "A / Title: with <odd> chars?")
	_ok(not made.is_empty() and made.get_extension() == "png" and made.begins_with(RemotePosters.root()),
		"posters/ a JPEG cover is written as a PNG", made)
	_ok(not made.get_file().contains("/") and not made.get_file().contains(":") and not made.get_file().contains("?"),
		"posters/ the title is made safe in the file's name", made.get_file())
	var back := Image.load_from_file(made)
	_eq(Vector2i(back.get_width(), back.get_height()), Vector2i(RemotePosters.MAX_SIDE, 68),
		"posters/ a picture past the Poster's cap is scaled to it, in proportion")
	var a := RemotePosters.from_cover_file(jpg, "kavita", "series_2", "Same Title")
	var b := RemotePosters.from_cover_file(jpg, "kavita", "series_3", "Same Title")
	_ok(a != b, "posters/ two covers with one title are two files")
	_eq(RemotePosters.from_cover_file(jpg, "komga", "series_2", "Same Title").get_file().begins_with("komga_"), true,
		"posters/ and the server's name leads the file's")
	# What is no picture, or is not there: none, nothing written.
	var junk := scratch.path_join("junk.img")
	f = FileAccess.open(junk, FileAccess.WRITE)
	f.store_string("<html>not found</html> and then a few more bytes")
	f.close()
	var files := DirAccess.get_files_at(RemotePosters.root()).size()
	_eq(RemotePosters.from_cover_file(junk, "kavita", "series_9", "Junk"), "", "posters/ a page that is no image gives none")
	_eq(RemotePosters.from_cover_file(scratch.path_join("missing.img"), "kavita", "series_9", "Missing"), "", "posters/ a file that is not there gives none")
	_eq(RemotePosters.from_cover_file("", "kavita", "series_9", "Empty"), "", "posters/ and no path gives none")
	_eq(DirAccess.get_files_at(RemotePosters.root()).size(), files, "posters/ none of them leaves a file")
	# A poster made before they went into the library (the app's cache) still opens, and asked for again it is
	# COPIED into the folder -- the old file stays, a saved room may name it.
	var old_src := scratch.path_join("old.img")
	f = FileAccess.open(old_src, FileAccess.WRITE)
	f.store_buffer(big.save_jpg_to_buffer(0.9))
	f.close()
	var key := "series_old_%d" % FileAccess.get_modified_time(old_src)
	var wanted := RemotePosters._file_for("kavita", key, "Old Title")
	DirAccess.make_dir_recursive_absolute(RemotePosters.LEGACY_ROOT)
	var legacy := RemotePosters.LEGACY_ROOT.path_join(wanted.get_file())
	# A picture of its own size, so a COPY of it is told from a fresh one made from the cover.
	var tiny := Image.create(7, 7, false, Image.FORMAT_RGBA8)
	tiny.fill(Color.RED)
	tiny.save_png(legacy)
	_ok(not FileAccess.file_exists(wanted), "posters/ an old poster is not in the folder yet")
	var copied := RemotePosters.from_cover_file(old_src, "kavita", "series_old", "Old Title")
	_eq(copied, wanted, "posters/ asked for again, an old poster is the folder's file")
	_ok(FileAccess.file_exists(wanted) and FileAccess.file_exists(legacy), "posters/ copied in, the old one left where a room names it")
	_eq(Image.load_from_file(wanted).get_size(), Vector2i(7, 7), "posters/ and it is the old file itself, not a new one made from the cover")
	DirAccess.remove_absolute(legacy)
	for file: String in DirAccess.get_files_at(RemotePosters.root()):
		if not before.has(file):
			DirAccess.remove_absolute(RemotePosters.root().path_join(file))
	for file: String in DirAccess.get_files_at(scratch):
		DirAccess.remove_absolute(scratch.path_join(file))
	DirAccess.remove_absolute(scratch)
