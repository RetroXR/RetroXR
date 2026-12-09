## progress_sync_tests — what the player read, watched or heard, told back to the server it
## came from (ProgressSync), against scripted local servers.
##
##   config/    every connector has a "send progress" switch, on by default, that survives a save
##   komga/     page turns are debounced to ONE PATCH with the last page, 1-based; the last page is
##              "completed"; a flush sends at once; the switch off sends nothing
##   kavita/    POST /api/Reader/progress with the chapter's whole place, 0-based; finished = the page
##              count; an unknown place sends nothing
##   book/      a real PDFBook's own turn reaches Kavita with the page the spread shows; a restore
##              (set_page) never reports
##   jellyfin/  Sessions/Playing, /Progress and /Stopped with one PlaySessionId and ticks; a local file
##              and a switched-off connector send nothing; a refused token stops reporting until it changes
##   subsonic/  scrobble "now playing" at the start and "played" ONCE at half the song (or four minutes);
##              a short listen is never played; a scan past the end is not listening
##   netplay/   a guest sends nothing
##   resume/    the page / second the server says, only with the switch on, never for a guest, a finished
##              or just-begun thing; bookmark/ a streamed book opens at its page the first time it is opened,
##              and not when it came back from a saved room
##   modapi/    a mod that is a whole client speaks to the server through ModMediaServers (the game signs the call,
##              the credential never leaves it): account, request, download, open_url
##   markers/   what a server says was read or watched shows on its rows (page 42 / 180, read, watched, stopped at)
extends "res://Tests/test_suite.gd"

const KT := preload("res://Tests/kavita_tests.gd")


func _ready() -> void:
	suite_tag = "progress"
	# Not while the boot is still warming: a request sent then times out at once.
	for i in 1200:
		if ModelWarmer.is_warmed():
			break
		await get_tree().process_frame
	_config()
	_markers()
	await _komga()
	await _kavita()
	await _book()
	await _jellyfin()
	await _subsonic()
	await _netplay()
	await _resume()
	await _bookmark()
	await _mod_api()
	_finish()


func _reporter() -> ProgressReporter:
	var ps := ProgressReporter.new()
	ps.book_debounce_msec = 80
	add_child(ps)
	return ps


## Wait until the server has seen `count` requests (or give up).
func _wait_heads(srv: Object, count: int, secs := 4.0) -> bool:
	return await _wait_until(func() -> bool: return srv.heads.size() >= count, secs)


## Time to let a request that must NOT happen show up.
func _settle(secs := 0.5) -> void:
	await get_tree().create_timer(secs).timeout


func _json(text: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(text)
	return parsed if parsed is Dictionary else {}


func _ok_server() -> Object:
	var srv := KT.MultiServer.new()
	srv.start(func(_head: String) -> String: return KT._reply(200, "{}"))
	return srv


# ───────────────────────────────── config ─────────────────────────────────

func _config() -> void:
	var paths := [KomgaConfig.config_path(), KavitaConfig.config_path(), JellyfinConfig.config_path(), SubsonicConfig.config_path()]
	var saved: Array = []
	for path: String in paths:
		saved.append(_snapshot_file(path))
	var configs: Array = [KomgaConfig.new(), KavitaConfig.new(), JellyfinConfig.new(), SubsonicConfig.new()]
	var names := ["komga", "kavita", "jellyfin", "subsonic"]
	for i in configs.size():
		var cfg: Variant = configs[i]
		_ok(cfg.send_progress, "config/ %s reports progress by default" % names[i])
		cfg.send_progress = false
		cfg.save_config()
		var back: Variant = (cfg.get_script() as GDScript).new()
		back.load_config()
		_ok(not back.send_progress, "config/ %s remembers the switch off" % names[i])
		var fresh: Variant = (cfg.get_script() as GDScript).new()
		# A file from before the switch existed has no such key: reporting is on.
		var path: String = paths[i]
		var data := _json(FileAccess.get_file_as_string(path))
		data.erase("send_progress")
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(JSON.stringify(data))
		f.close()
		fresh.send_progress = false
		fresh.load_config()
		_ok(fresh.send_progress, "config/ %s: an older file with no key means on" % names[i])
	for i in paths.size():
		_restore_file(paths[i], saved[i])


# ───────────────────────────────── komga ─────────────────────────────────

func _komga_pages(srv: Object) -> KomgaPages:
	var pages := KomgaPages.new()
	pages.config_given = true
	pages.config.enabled = true
	pages.config.base_url = "http://127.0.0.1:%d" % srv.port
	pages.config.auth_key = "KK"
	pages.book_id = "B1"
	pages.page_total = 10
	return pages


func _komga() -> void:
	var srv := _ok_server()
	var ps := _reporter()
	var pages := _komga_pages(srv)
	for page in 5:
		ps.book_page(pages, page)
	await _wait_heads(srv, 1)
	await _settle()
	_eq(srv.heads.size(), 1, "komga/ five quick turns are ONE request")
	var head: String = srv.heads[0]
	_ok(head.begins_with("PATCH /api/v1/books/B1/read-progress "), "komga/ a PATCH on the book's read-progress", head.get_slice("\r\n", 0))
	_ok(head.contains("X-API-Key: KK") and not head.contains("KK ") and not head.get_slice("\r\n", 0).contains("KK"),
		"komga/ the key is a header and never in the URL")
	var body := _json(srv.bodies[0])
	_eq([body.get("page"), body.get("completed")], [5.0, false], "komga/ the LAST page wins, counted from 1")

	ps.book_page(pages, 9)
	ps.book_flush(pages)
	await _wait_heads(srv, 2)
	body = _json(srv.bodies[1] if srv.bodies.size() > 1 else "")
	_eq([body.get("page"), body.get("completed")], [10.0, true], "komga/ the last page is completed, and a flush sends at once")
	ps.book_flush(pages)
	await _settle(0.2)
	_eq(srv.heads.size(), 2, "komga/ a flush with nothing waiting sends nothing")

	pages.config.send_progress = false
	ps.book_page(pages, 3)
	await _settle()
	_eq(srv.heads.size(), 2, "komga/ with the switch off nothing is sent")
	srv.stop()
	ps.queue_free()


# ───────────────────────────────── kavita ─────────────────────────────────

func _kavita_pages(srv: Object) -> KavitaPages:
	var pages := KavitaPages.new()
	pages.config.enabled = true
	pages.config.base_url = "http://127.0.0.1:%d" % srv.port
	pages.config.auth_key = "AK"
	pages.chapter_id = 7
	pages.library_id = 3
	pages.series_id = 4
	pages.volume_id = 5
	pages.page_total = 20
	return pages


func _kavita() -> void:
	var srv := _ok_server()
	var ps := _reporter()
	var pages := _kavita_pages(srv)
	ps.book_page(pages, 2)
	await _wait_heads(srv, 1)
	_ok(srv.heads.size() >= 1 and (srv.heads[0] as String).begins_with("POST /api/Reader/progress "), "kavita/ a POST on Reader/progress",
		str(srv.heads))
	var body := _json(srv.bodies[0] if not srv.bodies.is_empty() else "")
	_eq([body.get("libraryId"), body.get("seriesId"), body.get("volumeId"), body.get("chapterId"), body.get("pageNum")],
		[3.0, 4.0, 5.0, 7.0, 2.0], "kavita/ the chapter's whole place and the page, counted from 0")
	ps.book_page(pages, 19)
	ps.book_flush(pages)
	await _wait_heads(srv, 2)
	body = _json(srv.bodies[1] if srv.bodies.size() > 1 else "")
	_eq(body.get("pageNum"), 20.0, "kavita/ a finished chapter is told as its page count")

	var lost := _kavita_pages(srv)
	lost.series_id = 0
	var res: Dictionary = await lost.report_progress(self, 3, false)
	_ok(not res.ok and srv.heads.size() == 2, "kavita/ a chapter whose place is unknown sends nothing", str(res))
	srv.stop()
	ps.queue_free()


# ─────────────────────────────── a real book ───────────────────────────────

func _book() -> void:
	var srv := KT.MultiServer.new()
	srv.start(func(head: String) -> String:
		if head.contains("/api/Reader/chapter-info?chapterId=7 "):
			return KT._reply(200, '{"pages": 8, "fileName": "Batgirl v01.cbz", "libraryId": 3, "seriesId": 4, "volumeId": 5}')
		if head.contains("/api/Reader/file-dimensions?chapterId=7&"):
			return KT._reply(200, '[{"width": 400, "height": 600, "pageNumber": 0}]')
		return KT._reply(200, "{}"))
	var path := KavitaConfig.config_path()
	var saved: Variant = _snapshot_file(path)
	var cfg := KavitaConfig.new()
	cfg.enabled = true
	cfg.base_url = "http://127.0.0.1:%d" % srv.port
	cfg.auth_key = "SK"
	cfg.save_config()
	var was: int = ProgressSync.book_debounce_msec
	ProgressSync.book_debounce_msec = 80
	var book := (load("res://Scenes/Objects/media/pdf_book.tscn") as PackedScene).instantiate() as PDFBook
	book.freeze = true
	book.pdf_path = KavitaPages.path_for(7)
	add_child(book)
	var opened := await _wait_until(func() -> bool: return book._page_count > 0, 8.0)
	_ok(opened and book._page_count == 8, "book/ the streamed book opens with Kavita's page count", str(book._page_count))
	var before := _progress_posts(srv)
	book.turn_page_forward()
	await _wait_until(func() -> bool: return _progress_posts(srv) > before, 4.0)
	var last := _last_progress_body(srv)
	# Closed -> the first spread: book pages 1 and 2, so content page 2 (0-based).
	_eq([last.get("pageNum"), last.get("seriesId"), last.get("chapterId")], [2.0, 4.0, 7.0],
		"book/ a turn the reader made tells Kavita the page the spread shows, and where the chapter is")
	before = _progress_posts(srv)
	book.set_page(PDFBook.BookState.OPEN, 1)
	await _settle(0.5)
	_eq(_progress_posts(srv), before, "book/ a restore or a peer's page (set_page) is never reported")
	book.turn_page_forward()
	await _wait_until(func() -> bool: return _progress_posts(srv) > before, 4.0)
	_eq(_last_progress_body(srv).get("pageNum"), 6.0, "book/ the next turn is the next spread (leaf 2: book pages 5 and 6, content 6)")
	var cache_dir: String = book._cache_dir
	book.queue_free()
	ProgressSync.book_debounce_msec = was
	srv.stop()
	_restore_file(path, saved)
	for f: String in DirAccess.get_files_at(cache_dir):
		DirAccess.remove_absolute(cache_dir.path_join(f))
	DirAccess.remove_absolute(cache_dir)


func _progress_posts(srv: Object) -> int:
	var n := 0
	for head: String in srv.heads:
		if head.begins_with("POST /api/Reader/progress "):
			n += 1
	return n


func _last_progress_body(srv: Object) -> Dictionary:
	for i in range(srv.heads.size() - 1, -1, -1):
		if (srv.heads[i] as String).begins_with("POST /api/Reader/progress "):
			return _json(srv.bodies[i])
	return {}


# ───────────────────────────────── jellyfin ─────────────────────────────────

func _jellyfin_config(srv: Object, token := "TOK") -> JellyfinConfig:
	var cfg := JellyfinConfig.new()
	cfg.enabled = true
	cfg.base_url = "http://127.0.0.1:%d" % srv.port
	cfg.access_token = token
	cfg.user_id = "U1"
	cfg.device_id = "dev1"
	return cfg


func _jellyfin() -> void:
	var srv := _ok_server()
	var cfg := _jellyfin_config(srv)
	RemoteMedia.live_jellyfin = cfg
	var ps := _reporter()
	var state := {"pos": 30.0, "length": 1000.0, "paused": false}
	var reader := func() -> Dictionary: return state
	ps.media_started("deck", "jellyfin://video/V1", reader)
	await _wait_heads(srv, 1)
	_ok(srv.heads.size() == 1 and (srv.heads[0] as String).begins_with("POST /Sessions/Playing "), "jellyfin/ the start is POST /Sessions/Playing",
		str(srv.heads))
	var start := _json(srv.bodies[0] if not srv.bodies.is_empty() else "")
	_eq([start.get("ItemId"), start.get("PlayMethod"), start.get("PositionTicks"), start.get("IsPaused")],
		["V1", "DirectStream", 300000000.0, false], "jellyfin/ the item, how it plays and the position in 100 ns ticks")
	var session := str(start.get("PlaySessionId", ""))
	_ok(not session.is_empty(), "jellyfin/ a play session id")
	_ok(not (srv.heads[0] as String).contains("api_key") and (srv.heads[0] as String).contains('Token="TOK"'),
		"jellyfin/ the token rides the Authorization header, not the URL")

	state.pos = 95.0
	state.paused = true
	ps._progress("deck")
	await _wait_heads(srv, 2)
	var tick := _json(srv.bodies[1] if srv.bodies.size() > 1 else "")
	_ok((srv.heads[1] as String).begins_with("POST /Sessions/Playing/Progress "), "jellyfin/ a tick is /Sessions/Playing/Progress")
	_eq([tick.get("PlaySessionId"), tick.get("PositionTicks"), tick.get("IsPaused")], [session, 950000000.0, true],
		"jellyfin/ the same session, the new position and the pause")

	ps.media_stopped("deck")
	await _wait_heads(srv, 3)
	var stop := _json(srv.bodies[2] if srv.bodies.size() > 2 else "")
	_ok((srv.heads[2] as String).begins_with("POST /Sessions/Playing/Stopped "), "jellyfin/ the end is /Sessions/Playing/Stopped")
	_eq([stop.get("PlaySessionId"), stop.get("PositionTicks")], [session, 950000000.0], "jellyfin/ stopped where it stood")
	ps.media_stopped("deck")
	await _settle(0.2)
	_eq(srv.heads.size(), 3, "jellyfin/ a stop with nothing playing sends nothing")

	# Played to the end: the position is the length, so the server counts it watched.
	state.pos = 990.0
	state.paused = false
	ps.media_started("deck", "jellyfin://video/V2", reader)
	await _wait_heads(srv, 4)
	ps.media_stopped("deck", true)
	await _wait_heads(srv, 5)
	_eq(_json(srv.bodies[4] if srv.bodies.size() > 4 else "").get("PositionTicks"), 10000000000.0,
		"jellyfin/ played to its end reports the whole length")

	# Another film begun on the same deck ends the first.
	ps.media_started("deck", "jellyfin://video/V3", reader)
	ps.media_started("deck", "jellyfin://video/V4", reader)
	await _wait_heads(srv, 8)
	var tails: Array[String] = []
	for head: String in srv.heads.slice(5):
		tails.append(head.get_slice(" ", 1))
	# The three requests leave together and may reach the server in any order.
	tails.sort()
	_eq(tails, ["/Sessions/Playing", "/Sessions/Playing", "/Sessions/Playing/Stopped"], "jellyfin/ a new film on the deck ends the old one (and starts the new)")
	ps.media_stopped("deck")
	await _wait_heads(srv, 9)

	var count: int = srv.heads.size()
	ps.media_started("deck", "/home/x/movie.mp4", reader)
	ps.media_started("deck", "subsonic://song/s9", reader)
	cfg.send_progress = false
	ps.media_started("deck", "jellyfin://video/V5", reader)
	await _settle()
	_eq(srv.heads.size(), count, "jellyfin/ a local file, another server's entry and a switched-off connector send nothing")
	cfg.send_progress = true
	srv.stop()

	# A refused token stops the reporting until the sign-in changes.
	var refusing := KT.MultiServer.new()
	refusing.start(func(_head: String) -> String: return KT._reply(401, ""))
	cfg = _jellyfin_config(refusing, "OLD")
	RemoteMedia.live_jellyfin = cfg
	ps.media_started("deck", "jellyfin://video/V6", reader)
	await _wait_heads(refusing, 1)
	await _settle(0.2)
	ps.media_stopped("deck")
	ps.media_started("deck", "jellyfin://video/V7", reader)
	await _settle()
	_eq(refusing.heads.size(), 1, "jellyfin/ a 401 stops the reporting: no stop, no retry, no next start")
	cfg.access_token = "NEW"
	ps.media_started("deck", "jellyfin://video/V8", reader)
	await _wait_heads(refusing, 2)
	_eq(refusing.heads.size(), 2, "jellyfin/ a new sign-in is tried again")
	ps.media_stopped("deck")
	refusing.stop()
	RemoteMedia.live_jellyfin = null
	ps.queue_free()


# ───────────────────────────────── subsonic ─────────────────────────────────

func _subsonic() -> void:
	var srv := KT.MultiServer.new()
	srv.start(func(_head: String) -> String:
		return KT._reply(200, '{"subsonic-response":{"status":"ok","version":"1.16.1"}}'))
	var cfg := SubsonicConfig.new()
	cfg.enabled = true
	cfg.base_url = "http://127.0.0.1:%d" % srv.port
	cfg.username = "ann"
	cfg.salt = "SALT"
	cfg.token = "TOKEN"
	RemoteMedia.live_subsonic = cfg
	var ps := _reporter()
	# The clock is the test's: time listened is what it says it is.
	var now := {"ms": 1000000}
	ps.clock = func() -> int: return now.ms
	var state := {"pos": 0.0, "length": 200.0, "paused": false}
	var reader := func() -> Dictionary: return state
	ps.media_started("cd", "subsonic://song/s1", reader)
	await _wait_heads(srv, 1)
	var first: String = srv.heads[0]
	_ok(first.contains("/rest/scrobble.view?") and first.contains("id=s1") and first.contains("submission=false"),
		"subsonic/ the start is a scrobble with submission=false (now playing)", first.get_slice("\r\n", 0).get_slice("?", 0))

	for step in 2:
		now.ms += 30000
		state.pos += 30.0
		ps._progress("cd")
	await _settle(0.3)
	_eq(srv.heads.size(), 1, "subsonic/ under half the song is not played yet")
	now.ms += 25000
	state.pos = 85.0
	ps._progress("cd")
	now.ms += 25000
	state.pos = 110.0
	ps._progress("cd")
	await _wait_heads(srv, 2)
	_ok((srv.heads[1] as String).contains("submission=true") and (srv.heads[1] as String).contains("id=s1"),
		"subsonic/ half the song, listened to, is a played scrobble")
	ps._progress("cd")
	ps.media_stopped("cd")
	await _settle(0.3)
	_eq(srv.heads.size(), 2, "subsonic/ played ONCE, however many ticks and the stop follow")

	# Scanning to the end is not listening: the position is at the end, the time listened is seconds.
	state.pos = 5.0
	ps.media_started("cd", "subsonic://song/s2", reader)
	await _wait_heads(srv, 3)
	now.ms += 4000
	state.pos = 199.0
	ps.media_stopped("cd")
	await _settle(0.3)
	_eq(srv.heads.size(), 3, "subsonic/ a scan from the start to the end is not a play")
	_ok(not (srv.heads[2] as String).contains("submission=true"), "subsonic/ it was only ever 'now playing'")

	# Time spent paused is not time listened.
	state.pos = 0.0
	ps.media_started("cd", "subsonic://song/s2b", reader)
	await _wait_heads(srv, 4)
	state.paused = true
	now.ms += 1000
	ps._progress("cd")
	now.ms += 150000
	ps._progress("cd")
	now.ms += 1000
	state.paused = false
	ps.media_stopped("cd")
	await _settle(0.3)
	_eq(srv.heads.size(), 4, "subsonic/ a song left paused for minutes is not a play")
	state.paused = false

	# Four minutes of a long piece (each tick credits at most a few ticks of time).
	state.length = 3000.0
	ps.media_started("cd", "subsonic://song/s3", reader)
	await _wait_heads(srv, 5)
	var played := false
	for i in 9:
		now.ms += 30000
		ps._progress("cd")
		await _settle(0.05)
	await _wait_heads(srv, 6)
	played = srv.heads.size() >= 6 and (srv.heads[5] as String).contains("submission=true")
	_ok(played, "subsonic/ four minutes of a long piece is a play")
	ps.media_stopped("cd")

	# The player's own "finished" after a whole song listened to.
	state.length = 100.0
	ps.media_started("cd", "subsonic://song/s4", reader)
	await _wait_heads(srv, 7)
	now.ms += 30000
	ps._progress("cd")
	now.ms += 30000
	ps._progress("cd")
	await _wait_heads(srv, 8)
	_ok((srv.heads[7] as String).contains("submission=true") and (srv.heads[7] as String).contains("id=s4"),
		"subsonic/ a song listened to past half is a play, ticked in the middle of it")
	ps.media_stopped("cd", true)

	var count: int = srv.heads.size()
	cfg.send_progress = false
	ps.media_started("cd", "subsonic://song/s5", reader)
	await _settle()
	_eq(srv.heads.size(), count, "subsonic/ with the switch off nothing is sent")
	cfg.send_progress = true
	srv.stop()

	# The credential rides in Subsonic's query, so it is never in a log line: what is logged
	# names the song, not the URL.
	var said: Array = ps.sent_log
	var leaked := false
	for one: Dictionary in said:
		if str(one.what).contains("TOKEN") or str(one.what).contains("t="):
			leaked = true
	_ok(not said.is_empty() and not leaked, "subsonic/ what is logged names the song and never the credential")

	# A wrong login (Subsonic says so with HTTP 200 and error 40) stops the reporting.
	var refusing := KT.MultiServer.new()
	refusing.start(func(_head: String) -> String:
		return KT._reply(200, '{"subsonic-response":{"status":"failed","error":{"code":40,"message":"Wrong"}}}'))
	cfg.base_url = "http://127.0.0.1:%d" % refusing.port
	ps.media_started("cd", "subsonic://song/s6", reader)
	await _wait_heads(refusing, 1)
	await _settle(0.2)
	ps.media_started("cd", "subsonic://song/s7", reader)
	await _settle()
	_eq(refusing.heads.size(), 1, "subsonic/ a refused login stops the reporting")
	refusing.stop()
	RemoteMedia.live_subsonic = null
	ps.queue_free()


# ───────────────────────────────── netplay ─────────────────────────────────

func _netplay() -> void:
	var srv := _ok_server()
	var jf := _jellyfin_config(srv)
	RemoteMedia.live_jellyfin = jf
	var ps := _reporter()
	ps.force_guest = true
	var reader := func() -> Dictionary: return {"pos": 10.0, "length": 100.0, "paused": false}
	ps.media_started("deck", "jellyfin://video/V1", reader)
	ps.book_page(_komga_pages(srv), 3)
	await _settle()
	_eq(srv.heads.size(), 0, "netplay/ a guest in a session sends nothing: no film, no page")
	ps.force_guest = false
	ps.media_started("deck", "jellyfin://video/V1", reader)
	await _wait_heads(srv, 1)
	_eq(srv.heads.size(), 1, "netplay/ the same call from the host (or with no session) is sent")
	ps.media_stopped("deck")
	await _wait_heads(srv, 2)
	srv.stop()
	RemoteMedia.live_jellyfin = null
	ps.queue_free()


# ───────────────────────────────── markers ─────────────────────────────────

func _markers() -> void:
	var kavita := KavitaBrowser.new()
	kavita._identity = "https://h|K"
	var vol := {"name": "1"}
	var half := kavita._book_of(vol, {"id": 1, "pages": 180, "pagesRead": 42, "files": [{"extension": "cbz", "bytes": 5}]})
	_eq([half.read_page, half.read_done, MediaBrowser.progress_note(half)], [42, false, "page 42 / 180"], "markers/ Kavita: pages read of the whole")
	var done := kavita._book_of(vol, {"id": 2, "pages": 20, "pagesRead": 20, "files": [{"extension": "cbz", "bytes": 5}]})
	_eq([done.read_done, MediaBrowser.progress_note(done)], [true, "read"], "markers/ Kavita: every page read is read")
	var fresh := kavita._book_of(vol, {"id": 3, "pages": 20, "pagesRead": 0, "files": [{"extension": "cbz", "bytes": 5}]})
	_eq(MediaBrowser.progress_note(fresh), "", "markers/ Kavita: a book never opened says nothing")
	kavita.free()

	var komga := KomgaBrowser.new()
	komga._identity = "https://h|K"
	var raw := {"id": "B1", "name": "f", "sizeBytes": 5, "fileLastModified": "x", "url": "/a.cbz",
		"media": {"status": "READY", "mediaType": "application/zip", "mediaProfile": "DIVINA", "pagesCount": 9},
		"metadata": {"title": "T", "number": "3"}}
	var plain := {"id": "S1", "name": "Saga", "readingDirection": ""}
	var none := komga._book_of(raw, plain)
	_eq(MediaBrowser.progress_note(none), "", "markers/ Komga: a book with no readProgress (null) says nothing")
	raw["readProgress"] = {"page": 4, "completed": false, "readDate": "2026-12-09"}
	var part := komga._book_of(raw, plain)
	_eq([part.read_page, MediaBrowser.progress_note(part)], [4, "page 4 / 9"], "markers/ Komga: the page it says, counted from 1")
	raw["readProgress"] = {"page": 9, "completed": true}
	_eq(MediaBrowser.progress_note(komga._book_of(raw, plain)), "read", "markers/ Komga: completed is read")
	komga.free()

	_eq(MediaServerBrowser.progress_note({"played": true}), "watched", "markers/ Jellyfin: played is watched")
	_eq(MediaServerBrowser.progress_note({"played": false, "resume_seconds": 52 * 60}), "stopped at 52 min", "markers/ Jellyfin: where it stopped")
	_eq(MediaServerBrowser.progress_note({"resume_seconds": 3900}), "stopped at 1h 05m", "markers/ and past an hour in hours")
	_eq(MediaServerBrowser.progress_note({"resume_seconds": 20}), "", "markers/ a few seconds in is not worth saying")
	_eq(MediaServerBrowser.progress_note({}), "", "markers/ nothing known, nothing said")


# ───────────────────────────────── resume ─────────────────────────────────

func _komga_answer(progress: Variant) -> Callable:
	return func(_head: String) -> String:
		return KT._reply(200, JSON.stringify({"id": "B1", "readProgress": progress}))


func _resume() -> void:
	# A Komga book.
	var srv := KT.MultiServer.new()
	var progress := {"v": {"page": 5, "completed": false}}
	srv.start(func(_head: String) -> String:
		return KT._reply(200, JSON.stringify({"id": "B1", "readProgress": progress.v})))
	var ps := _reporter()
	var pages := _komga_pages(srv)
	pages.page_total = 10
	var page: int = await ps.book_resume_page(pages)
	_eq([page, srv.heads.size()], [-1, 0], "resume/ the switch is off by default: no answer, no request")
	pages.config.resume_from_server = true
	page = await ps.book_resume_page(pages)
	_eq(page, 4, "resume/ Komga: page 5 (from 1) is page index 4")
	_ok((srv.heads[0] as String).begins_with("GET /api/v1/books/B1 "), "resume/ asked with a plain GET of the book", str(srv.heads))
	progress.v = {"page": 10, "completed": true}
	_eq(await ps.book_resume_page(pages), -1, "resume/ a completed book starts over")
	progress.v = {"page": 1, "completed": false}
	_eq(await ps.book_resume_page(pages), -1, "resume/ page 1 is the start: nothing to bookmark")
	progress.v = null
	_eq(await ps.book_resume_page(pages), -1, "resume/ a book never opened (readProgress null)")
	progress.v = {"page": 9, "completed": false}
	_eq(await ps.book_resume_page(pages), 8, "resume/ the last but one page counts")
	progress.v = {"page": 10, "completed": false}
	_eq(await ps.book_resume_page(pages), -1, "resume/ the very last page does not (it is the end)")
	progress.v = {"page": 5, "completed": false}
	ps.force_guest = true
	var count: int = srv.heads.size()
	_eq([await ps.book_resume_page(pages), srv.heads.size()], [-1, count], "resume/ a guest in a session asks for nothing")
	ps.force_guest = false
	srv.stop()

	# A Kavita chapter.
	srv = KT.MultiServer.new()
	var got := {"pageNum": 7}
	srv.start(func(_head: String) -> String: return KT._reply(200, JSON.stringify(got)))
	var chapter := _kavita_pages(srv)
	chapter.config.resume_from_server = true
	_eq(await ps.book_resume_page(chapter), 7, "resume/ Kavita: pageNum is the 0-based page")
	_ok((srv.heads[0] as String).contains("/api/Reader/get-progress?chapterId=7"), "resume/ from get-progress of the chapter")
	got.pageNum = 19
	_eq(await ps.book_resume_page(chapter), -1, "resume/ Kavita: the last page is the end")
	got.pageNum = 0
	_eq(await ps.book_resume_page(chapter), -1, "resume/ Kavita: page 0 is the start")
	srv.stop()

	# A Jellyfin film.
	srv = KT.MultiServer.new()
	var item := {"v": {"RunTimeTicks": 100 * 60 * 10000000, "UserData": {"Played": false, "PlaybackPositionTicks": 52 * 60 * 10000000}}}
	srv.start(func(_head: String) -> String: return KT._reply(200, JSON.stringify(item.v)))
	var cfg := _jellyfin_config(srv)
	RemoteMedia.live_jellyfin = cfg
	_eq(await ps.media_resume_seconds("jellyfin://video/V1"), -1.0, "resume/ Jellyfin: the switch is off by default")
	_eq(srv.heads.size(), 0, "resume/ and nothing was asked")
	cfg.resume_from_server = true
	_eq(await ps.media_resume_seconds("jellyfin://video/V1"), 3120.0, "resume/ Jellyfin: where it stopped, in seconds")
	_ok((srv.heads[0] as String).begins_with("GET /Users/U1/Items/V1 "), "resume/ asked of the account's own item", str(srv.heads))
	item.v = {"RunTimeTicks": 100 * 60 * 10000000, "UserData": {"Played": true, "PlaybackPositionTicks": 52 * 60 * 10000000}}
	_eq(await ps.media_resume_seconds("jellyfin://video/V1"), -1.0, "resume/ a film watched to the end starts over")
	item.v = {"RunTimeTicks": 100 * 60 * 10000000, "UserData": {"Played": false, "PlaybackPositionTicks": 20 * 10000000}}
	_eq(await ps.media_resume_seconds("jellyfin://video/V1"), -1.0, "resume/ twenty seconds in is not worth resuming")
	item.v = {"RunTimeTicks": 100 * 60 * 10000000, "UserData": {"Played": false, "PlaybackPositionTicks": 98 * 60 * 10000000}}
	_eq(await ps.media_resume_seconds("jellyfin://video/V1"), -1.0, "resume/ past 95 % is the credits: start over")
	count = srv.heads.size()
	_eq(await ps.media_resume_seconds("subsonic://song/s1"), -1.0, "resume/ a song has no place to go back to")
	_eq(await ps.media_resume_seconds("/home/x/film.mp4"), -1.0, "resume/ a local file has none either")
	_eq(srv.heads.size(), count, "resume/ and neither asked the server")
	srv.stop()
	RemoteMedia.live_jellyfin = null
	ps.queue_free()


# ───────────────────────────────── bookmark ─────────────────────────────────

func _bookmark_server(page_num: int) -> Object:
	var srv := KT.MultiServer.new()
	srv.start(func(head: String) -> String:
		if head.contains("/api/Reader/chapter-info?chapterId=7 "):
			return KT._reply(200, '{"pages": 8, "fileName": "Batgirl v01.cbz", "libraryId": 3, "seriesId": 4, "volumeId": 5}')
		if head.contains("/api/Reader/file-dimensions?chapterId=7&"):
			return KT._reply(200, '[{"width": 400, "height": 600, "pageNumber": 0}]')
		if head.contains("/api/Reader/get-progress?chapterId=7 "):
			return KT._reply(200, '{"pageNum": %d}' % page_num)
		return KT._reply(200, "{}"))
	return srv


func _open_book(restored: bool) -> PDFBook:
	var book := (load("res://Scenes/Objects/media/pdf_book.tscn") as PackedScene).instantiate() as PDFBook
	book.freeze = true
	book.pdf_path = KavitaPages.path_for(7)
	if restored:
		# What a saved room does: the book's own place, set before it has loaded.
		book.set_page(PDFBook.BookState.CLOSED, 0)
	add_child(book)
	return book


func _bookmark() -> void:
	var srv := _bookmark_server(4)
	var path := KavitaConfig.config_path()
	var saved: Variant = _snapshot_file(path)
	var cfg := KavitaConfig.new()
	cfg.enabled = true
	cfg.base_url = "http://127.0.0.1:%d" % srv.port
	cfg.auth_key = "SK"
	cfg.resume_from_server = true
	cfg.save_config()
	var cache_dirs: Array[String] = []

	var book := _open_book(false)
	var opened := await _wait_until(func() -> bool: return book._page_count > 0, 8.0)
	var marked := await _wait_until(func() -> bool: return book._bookmark_page >= 0, 4.0)
	_ok(opened and marked and book._bookmark_page == 4, "bookmark/ a fresh book is told the page the server holds", str(book._bookmark_page))
	_eq(int(book._state), int(PDFBook.BookState.CLOSED), "bookmark/ and stays SHUT")
	book.turn_page_forward()
	_eq([int(book._state), book._current_leaf], [int(PDFBook.BookState.OPEN), 1], "bookmark/ the first opening lands on the spread with that page (leaf 1: pages 4 and 5)")
	_eq(book.visible_content_page(), 4, "bookmark/ and that page is on show")
	book.turn_page_forward()
	_eq(book._current_leaf, 2, "bookmark/ the next turn is the next spread: the bookmark is spent")
	cache_dirs.append(book._cache_dir)
	book.queue_free()

	# A book that came back from a saved room has its own place: the server's does not override it.
	book = _open_book(true)
	await _wait_until(func() -> bool: return book._page_count > 0, 8.0)
	await _settle(0.6)
	_eq(book._bookmark_page, -1, "bookmark/ a book restored from a saved room takes no bookmark")
	book.turn_page_forward()
	_eq(book._current_leaf, 0, "bookmark/ it opens on its first spread as it always did")
	cache_dirs.append(book._cache_dir)
	book.queue_free()

	# The switch off: the server is not even asked.
	cfg.resume_from_server = false
	cfg.save_config()
	var asked_before := 0
	for head: String in srv.heads:
		if head.contains("get-progress"):
			asked_before += 1
	book = _open_book(false)
	await _wait_until(func() -> bool: return book._page_count > 0, 8.0)
	await _settle(0.6)
	var asked_after := 0
	for head: String in srv.heads:
		if head.contains("get-progress"):
			asked_after += 1
	_eq([book._bookmark_page, asked_after], [-1, asked_before], "bookmark/ with the switch off there is no bookmark and no request")
	cache_dirs.append(book._cache_dir)
	book.queue_free()
	srv.stop()
	_restore_file(path, saved)
	for dir: String in cache_dirs:
		for f: String in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(f))
		DirAccess.remove_absolute(dir)


# ───────────────────────────────── mod api ─────────────────────────────────

func _mod_api() -> void:
	var ms := ModMediaServers.new()
	# The player's real connections are never touched: both kinds are an empty, unconfigured one first.
	RemoteMedia.live_jellyfin = JellyfinConfig.new()
	RemoteMedia.live_subsonic = SubsonicConfig.new()
	_eq(await ms.request("jellyfin", self, "/Users/U1/Views"), {"ok": false, "code": 0, "error": "jellyfin is not set up", "data": null},
		"modapi/ a connector that is not set up answers 'not set up', no request")
	_eq([ms.account("jellyfin"), ms.open_url("jellyfin", "/x"), ms.open_url("plex", "/x")], [{}, "", ""], "modapi/ and has no account and no address")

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
