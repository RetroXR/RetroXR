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
	await _komga()
	await _kavita()
	await _book()
	await _jellyfin()
	await _subsonic()
	await _netplay()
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
