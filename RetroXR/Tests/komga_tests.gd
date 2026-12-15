## komga_tests — Komga on the Books tab, against a scripted local server (no
## Komga, no network). Every reply is shaped as a real Komga 1.x one was read
## (see DevTools/net/komga_live_probe for the real server).
##
##   config/   the header, a save/load round trip (the real file is snapshotted and
##             restored byte for byte), no password anywhere
##   client/   X-API-Key on every call and never a key in the query; a 401 is the
##             key refused, once; a redirect is never followed; sign-in makes a key
##   browser/  which books get a row, what they are named and save as, which way
##             they read; the list pages; a book Komga has not analysed is left out
##             and the page says how to fix it
##   tiles/    a book's tile says where it is; string ids work through the whole
##             queue; a RAR is read off the server and not offered for download
##   cache/    Komga's own folder is counted apart from Kavita's
##   art/      covers come with the header alone
##   poster/   the Posters tab: a cover's own file written as a PNG once, fetched first when
##             it is not on disk; the browser in poster mode has rows only, a button that
##             hangs the cover and no book to read or download
##   stream/   a komga://book/<id> book opens off the server with nothing downloaded,
##             its shape measured when Komga lists none
extends "res://Tests/test_suite.gd"

## The scripted server and the reply helpers of kavita_tests, not written twice.
const KT := preload("res://Tests/kavita_tests.gd")
const BOOK_ID := "0R927AZ2YE46T"


func _ready() -> void:
	suite_tag = "komga"
	_config()
	# Not while the boot is still warming: a request sent then times out at once
	# (kavita_tests has the story).
	for i in 1200:
		if ModelWarmer.is_warmed():
			break
		await get_tree().process_frame
	await _client()
	await _sign_in()
	_browser()
	await _lists()
	await _tiles()
	_cache()
	await _art()
	await _poster_rows()
	await _stream()
	_remote()
	_finish()


## What a real Komga lists for a book (names and nesting as read off 1.x).
func _raw(id: String, profile: String, media_type: String, status := "READY", extra := {}) -> Dictionary:
	var raw := {
		"id": id, "name": "file %s" % id, "sizeBytes": 5000,
		"fileLastModified": "2026-01-01T00:00:00Z", "lastModified": "2026-12-08T21:18:35Z",
		"url": "/comics/Saga/file %s.cbz" % id,
		"media": {"status": status, "mediaType": media_type, "mediaProfile": profile, "pagesCount": 9},
		"metadata": {"title": "A Title %s" % id, "number": "3"},
	}
	raw.merge(extra, true)
	return raw


func _config() -> void:
	_eq(KomgaConfig.normalize_url("komga.lan/"), "https://komga.lan", "config/ bare host normalised, as RomM's")
	var cfg := KomgaConfig.new()
	_eq(cfg.auth_headers(), PackedStringArray(), "config/ no key, no header")
	cfg.auth_key = "abc"
	_eq(cfg.auth_headers(), PackedStringArray(["X-API-Key: abc"]), "config/ the key goes in X-API-Key")
	cfg.base_url = "https://h"
	_ok(not cfg.is_configured(), "config/ not configured while switched off")
	cfg.enabled = true
	_ok(cfg.is_configured(), "config/ configured with server, key and the switch")
	cfg.base_url = "http://h"
	_ok(not cfg.is_encrypted(), "config/ http is flagged as unencrypted")
	_ok(cfg.cache_dir().begins_with(KomgaConfig.CACHE_ROOT) and not cfg.cache_dir().begins_with(KavitaCache.ROOT),
		"config/ its books live in Komga's own folder, not Kavita's")
	var other := KomgaConfig.new()
	other.base_url = "http://h"
	other.auth_key = "def"
	_ok(cfg.cache_dir() != other.cache_dir(), "config/ and one folder per server and key")

	var path := KomgaConfig.config_path()
	_ok(path != KavitaConfig.config_path() and path.ends_with("komga_config.json"), "config/ its file is komga_config.json, beside Kavita's")
	var saved: Variant = _snapshot_file(path)
	cfg.username = "ryan"
	cfg.save_config()
	var back := KomgaConfig.new()
	back.load_config()
	_ok(back.base_url == "http://h" and back.auth_key == "abc" and back.enabled and back.username == "ryan",
		"config/ save/load round trip")
	_ok(not FileAccess.get_file_as_string(path).contains("password"), "config/ no password is written")
	_restore_file(path, saved)


func _client() -> void:
	var cfg := KomgaConfig.new()
	cfg.enabled = true
	cfg.auth_key = "KEY1"
	var srv := KT.MultiServer.new()
	_ok(srv.start(func(head: String) -> String:
		if head.contains("X-API-Key: KEY1"):
			return KT._reply(200, '[{"id":"L1","name":"Comics","unavailable":false},{"id":"L2","name":"Gone","unavailable":true}]')
		return KT._reply(401, "")), "client/ fake server listens")
	cfg.base_url = "http://127.0.0.1:%d" % srv.port
	var res: Dictionary = await KomgaClient.test_connection(self, cfg)
	srv.stop()
	_ok(res.ok, "client/ X-API-Key accepted", str(res))
	_eq(str(res.summary), "Komga connected: 1 library", "client/ the test counts the libraries that are there, not the missing one")
	_eq(srv.heads.size(), 1, "client/ one request")
	_ok(not srv.heads[0].contains("apiKey") and not srv.heads[0].contains("KEY1 "),
		"client/ the key is in the header alone, never in the URL")

	# A bad key: said once, as the key's fault, and nothing else is tried (Kavita's
	# key exchange does not exist here).
	srv = KT.MultiServer.new()
	srv.start(func(_head: String) -> String: return KT._reply(401, ""))
	cfg.base_url = "http://127.0.0.1:%d" % srv.port
	cfg.auth_key = "BAD"
	res = await KomgaClient.request_json(self, cfg, "/api/v1/libraries")
	srv.stop()
	_ok(not res.ok and int(res.code) == 401, "client/ a refused key reports 401")
	_ok(KomgaClient.describe_error(res).contains("API key"), "client/ and says it is the key")
	_eq(srv.heads.size(), 1, "client/ a refused key is asked once")

	# A redirect is not followed, so the key never goes to another host.
	srv = KT.MultiServer.new()
	srv.start(func(_head: String) -> String:
		return "HTTP/1.1 302 Found\r\nLocation: http://127.0.0.1:1/elsewhere\r\nContent-Length: 0\r\nConnection: close\r\n\r\n")
	cfg.base_url = "http://127.0.0.1:%d" % srv.port
	cfg.auth_key = "KEY3"
	res = await KomgaClient.request_json(self, cfg, "/api/v1/libraries")
	srv.stop()
	_ok(not res.ok and int(res.code) == 302 and KomgaClient.describe_error(res).contains("redirect"),
		"client/ a redirect is refused, not followed", str(res))

	# A page is asked for as an image: without that Komga answers a PDF's page with a PDF.
	srv = KT.MultiServer.new()
	srv.start(func(head: String) -> String:
		return KT._reply(200, "PAGEDATA") if head.contains("/pages/3 ") else KT._reply(404, ""))
	cfg.base_url = "http://127.0.0.1:%d" % srv.port
	var out := "user://__komga_test_download.img"
	DirAccess.remove_absolute(out)
	res = await KomgaClient.download(self, cfg, "/api/v1/books/B/pages/3", out, Callable(), KomgaClient.PAGE_ACCEPT)
	_ok(res.ok and FileAccess.get_file_as_string(out) == "PAGEDATA", "client/ a download lands at its path", str(res))
	_ok(srv.heads[0].contains("Accept: image/jpeg, image/png, image/webp"), "client/ and a page is asked for as an image", srv.heads[0])
	DirAccess.remove_absolute(out)
	res = await KomgaClient.download(self, cfg, "/api/v1/books/B/pages/4", out)
	srv.stop()
	_ok(not res.ok and not FileAccess.file_exists(out) and not FileAccess.file_exists(out + ".part"),
		"client/ a failed download leaves no file or .part")

	# JSON nulls: a page's width and height are null until Komga analyses dimensions.
	_eq(KomgaClient.num(null), 0, "client/ a null is 0, not an error")
	_eq([KomgaClient.num(12.0), KomgaClient.num(7), KomgaClient.num("x")], [12, 7, 0], "client/ numbers are read, text is not")
	_eq(KomgaClient.libraries_of({"not": "a list"}), [], "client/ a reply that is no list has no libraries")


## Signing in makes an API key (Basic auth, once); only that key is kept.
func _sign_in() -> void:
	var basic := "Authorization: Basic " + Marshalls.utf8_to_base64("ryan:hunter2")
	var srv := KT.MultiServer.new()
	srv.start(func(head: String) -> String:
		if head.begins_with("POST /api/v2/users/me/api-keys ") and head.contains(basic) and head.contains("Content-Type: application/json"):
			return KT._reply(200, '{"id":"K1","userId":"U1","key":"MADE1","comment":"RetroXR"}')
		return KT._reply(401, ""))
	var cfg := KomgaConfig.new()
	cfg.enabled = true
	cfg.base_url = "http://127.0.0.1:%d" % srv.port
	var res: Dictionary = await KomgaClient.sign_in(self, cfg, "ryan", "hunter2")
	srv.stop()
	_ok(res.ok and cfg.auth_key == "MADE1" and cfg.username == "ryan", "signin/ the key Komga made is what is kept", str(res))
	_eq(srv.heads.size(), 1, "signin/ one request, no retry")

	var path := KomgaConfig.config_path()
	var saved: Variant = _snapshot_file(path)
	cfg.auth_mode = KomgaConfig.AUTH_PASSWORD
	cfg.save_config()
	var text := FileAccess.get_file_as_string(path)
	var back := KomgaConfig.new()
	back.load_config()
	_restore_file(path, saved)
	_ok(not text.contains("hunter2") and not text.contains("password"), "signin/ the password is written nowhere")
	_ok(back.auth_mode == KomgaConfig.AUTH_PASSWORD and back.username == "ryan" and back.auth_key == "MADE1",
		"signin/ the way in, the username and the key come back")

	srv = KT.MultiServer.new()
	srv.start(func(_head: String) -> String: return KT._reply(401, ""))
	cfg.base_url = "http://127.0.0.1:%d" % srv.port
	res = await KomgaClient.sign_in(self, cfg, "ryan", "wrong")
	srv.stop()
	_ok(not res.ok and str(res.error).contains("refused") and cfg.auth_key == "MADE1" and srv.heads.size() == 1,
		"signin/ a refused password says so, is not retried, and keeps the key", str(res))
	res = await KomgaClient.sign_in(self, cfg, "ryan", "")
	_ok(not res.ok, "signin/ no password, no request")
	srv = KT.MultiServer.new()
	srv.start(func(_head: String) -> String: return KT._reply(200, "{}"))
	cfg.base_url = "http://127.0.0.1:%d" % srv.port
	res = await KomgaClient.sign_in(self, cfg, "ryan", "pw")
	srv.stop()
	_ok(not res.ok and cfg.auth_key == "MADE1", "signin/ an answer with no key is an error and changes nothing", str(res))


func _browser() -> void:
	var b := KomgaBrowser.new()
	b._identity = "https://h|K"
	var plain := {"id": "S1", "name": "Saga", "readingDirection": ""}
	var zip := b._book_of(_raw("B1", "DIVINA", "application/zip"), plain)
	_ok(not bool(zip.comic) and bool(zip.streams) and bool(zip.downloadable), "browser/ a CBZ reads off the server and may be kept")
	_ok(str(zip.path).ends_with(".cbz"), "browser/ and saves as a CBZ")
	_eq(zip.id, "B1", "browser/ its id stays Komga's string")
	_eq(zip.name, "A Title B1", "browser/ the book's own title is its name")
	_eq(zip.where, "#3", "browser/ and its number says where it is")
	_eq(zip.pages, 9, "browser/ its page count is Komga's")
	var rar := b._book_of(_raw("B2", "DIVINA", "application/x-rar-compressed; version=4", "READY",
		{"url": "/comics/Topolino/file.cbr"}), plain)
	_ok(bool(rar.streams) and not bool(rar.downloadable), "browser/ a RAR comic is read off the server and not offered for download")
	var pdf := b._book_of(_raw("B3", "PDF", "application/pdf"), plain)
	_ok(bool(pdf.streams) and str(pdf.path).ends_with(".pdf"), "browser/ a PDF reads off the server")
	var epub := b._book_of(_raw("B4", "EPUB", "application/epub+zip"), plain)
	_ok(not bool(epub.streams) and bool(epub.downloadable) and str(epub.path).ends_with(".epub"),
		"browser/ an EPUB has no page images: it downloads, as itself")
	_eq(b._book_of(_raw("B5", "", ""), plain), {}, "browser/ a book with no media profile gets no row")
	_eq(b._book_of(_raw("", "PDF", "application/pdf"), plain), {}, "browser/ nor one with no id")

	# The path follows the FILE's time: a rescan rewrites lastModified on every
	# book and must not make every download a new, unseen copy.
	var rescanned := b._book_of(_raw("B1", "DIVINA", "application/zip", "READY", {"lastModified": "2027-01-01T00:00:00Z"}), plain)
	_eq(rescanned.path, zip.path, "browser/ a rescan of the library does not move a downloaded copy")
	var replaced := b._book_of(_raw("B1", "DIVINA", "application/zip", "READY", {"fileLastModified": "2027-01-01T00:00:00Z"}), plain)
	_ok(replaced.path != zip.path, "browser/ a replaced file is a new copy")

	var nulls := b._book_of(_raw("B6", "PDF", "application/pdf", "READY",
		{"sizeBytes": null, "media": {"status": "READY", "mediaType": "application/pdf", "mediaProfile": "PDF", "pagesCount": null}}), plain)
	_ok(not nulls.is_empty() and int(nulls.bytes) == 0 and int(nulls.pages) == 0, "browser/ nulls in the JSON are zeros, not errors")
	var untitled := b._book_of(_raw("B7", "PDF", "application/pdf", "READY", {"metadata": {"title": "", "number": ""}}), plain)
	_eq([untitled.name, untitled.where], ["file B7", ""], "browser/ no title, the file's name; no number, no place")
	_ok(not bool(zip.right_to_left) and bool(b._book_of(_raw("B8", "DIVINA", "application/zip"),
		{"id": "S2", "readingDirection": "RIGHT_TO_LEFT"}).right_to_left), "browser/ a series set to right to left reads that way")

	var series := KomgaBrowser._series_of({"id": "S9", "libraryId": "L1", "name": "folder name", "fileLastModified": "t",
		"metadata": {"title": "Saga (2012)", "readingDirection": "RIGHT_TO_LEFT"}})
	_eq([series.name, series.libraryId, series.readingDirection], ["Saga (2012)", "L1", "RIGHT_TO_LEFT"],
		"browser/ a series is named by its metadata title and carries its library and direction")
	_eq(KomgaBrowser._series_of({"id": "S9", "name": "folder name", "metadata": {"title": ""}}).name, "folder name",
		"browser/ with no title, by its folder")
	_eq(KomgaBrowser._series_of({"id": "S9", "name": "n"}).name, "n", "browser/ and a series with no metadata is still a series")
	b.free()


## A browser against a scripted Komga: the lists a page at a time, the unanalysed left out.
func _lists() -> void:
	var srv := KT.MultiServer.new()
	srv.start(func(head: String) -> String:
		if head.contains("/api/v1/series?library_id=L1") and head.contains("&page=0&"):
			return KT._reply(200, JSON.stringify({"content": [{"id": "S1", "libraryId": "L1", "name": "Saga",
				"metadata": {"title": "Saga (2012)", "readingDirection": "RIGHT_TO_LEFT"}}], "last": false}))
		if head.contains("/api/v1/series?library_id=L1") and head.contains("&page=1&"):
			return KT._reply(200, JSON.stringify({"content": [{"id": "S2", "libraryId": "L1", "name": "Akira"}], "last": true}))
		if head.contains("/api/v1/series?search=sag"):
			return KT._reply(200, JSON.stringify({"content": [{"id": "S1", "libraryId": "L1", "name": "Saga"}], "last": true}))
		if head.contains("/api/v1/series/S1/books") and head.contains("&page=0&"):
			return KT._reply(200, JSON.stringify({"content": [_raw("B1", "DIVINA", "application/zip"),
				_raw("B2", "DIVINA", "application/x-rar-compressed; version=4", "OUTDATED")], "last": false}))
		if head.contains("/api/v1/series/S1/books") and head.contains("&page=1&"):
			return KT._reply(200, JSON.stringify({"content": [_raw("B3", "PDF", "application/pdf")], "last": true}))
		return KT._reply(404, ""))
	var holder := Control.new()
	add_child(holder)
	var b := KomgaBrowser.new()
	holder.add_child(b)
	b._config.base_url = "http://127.0.0.1:%d" % srv.port
	b._config.auth_key = "LISTKEY"
	b._config.enabled = true
	b._identity = "http://127.0.0.1|lists"
	b._libraries = [{"id": "L1", "name": "Comics"}]

	await b._open_library({"id": "L1", "name": "Comics"})
	_eq(b._series_all.map(func(s: Dictionary) -> String: return str(s.name)), ["Saga (2012)", "Akira"],
		"lists/ a library's series come a page at a time, until the last")
	_ok(srv.heads.size() == 2 and srv.heads[0].contains("X-API-Key: LISTKEY") and srv.heads[0].contains("sort=metadata.titleSort"),
		"lists/ in title order, with the key in its header", str(srv.heads.size()))
	await b._show_search("sag")
	_eq(b._series_all.size(), 1, "lists/ a search lists the series that match")
	_ok(srv.heads.back().contains("search=sag"), "lists/ asked of the server")

	await b._open_series(b._series_all[0])
	_eq(b._books_all.map(func(k: Dictionary) -> String: return str(k.id)), ["B1", "B3"],
		"lists/ a series' books come a page at a time, the unanalysed one left out")
	_ok(b._status.visible and b._status.text.contains("1 book not shown") and b._status.text.contains("analysed"),
		"lists/ and the page says why, and what to do", b._status.text)
	_ok(not b._books_all.is_empty() and str(b._series.get("id")) == "S1", "lists/ the series is the one opened")
	holder.queue_free()
	srv.stop()


class FakeTileHost:
	extends RefCounted
	var stood: Array[String] = []

	func stand_on_tile(_tile: Control, _hole: Control, _art: TextureRect, token: String) -> Texture2D:
		stood.append(token)
		return null

	func tile_stage(_tile: Control) -> MenuTileStage:
		return null


func _tiles() -> void:
	var config_path := KomgaConfig.config_path()
	var saved: Variant = _snapshot_file(config_path)
	var kavita_path := KavitaConfig.config_path()
	var kavita_saved: Variant = _snapshot_file(kavita_path)
	# Switched off: a browser in the tree then asks no server for anything.
	KomgaConfig.new().save_config()
	MenuTheme.use(MenuThemeTokens.DEFAULT_ID)
	var holder := ScrollContainer.new()
	holder.size = Vector2(800, 600)
	add_child(holder)
	var host := FakeTileHost.new()
	var b := KomgaBrowser.new()
	b.tile_host = host
	holder.add_child(b)
	_ok(not b.visible, "tiles/ a browser with Komga switched off is hidden")
	b._identity = "https://h|komga-tiles"
	b._config.base_url = "http://127.0.0.1:9"
	b._config.auth_key = "TK"
	b._config.enabled = true
	b._series = {"id": "S1", "name": "Saga", "readingDirection": "RIGHT_TO_LEFT"}
	b._page = "books"
	var comic := b._book_of(_raw("BOOKA", "DIVINA", "application/zip"), b._series)
	var epub := b._book_of(_raw("BOOKB", "EPUB", "application/epub+zip"), b._series)
	var kept := b._book_of(_raw("BOOKC", "PDF", "application/pdf"), b._series)
	var rar := b._book_of(_raw("BOOKD", "DIVINA", "application/x-rar-compressed; version=4"), b._series)
	b._rows = [comic, epub, kept, rar]
	b._make_list("book")
	var tile := b._build_tile() as Button
	b.add_child(tile)
	var state := tile.get_node("State") as Label
	var art := tile.get_node("Art") as TextureRect
	var keep := tile.get_node("Keep") as Button
	var del := tile.get_node("Delete") as Button
	var opened: Array = []
	b.book_selected.connect(func(path: String, rtl: bool) -> void: opened.append([path, rtl]))

	b._bind_book_tile(tile, 0)
	_ok(keep.visible and not del.visible and state.text.is_empty(), "tiles/ a CBZ read off the server offers to keep a copy")
	tile.pressed.emit()
	_ok(opened.size() == 1 and KomgaPages.is_remote(str(opened[0][0])) and bool(opened[0][1]),
		"tiles/ pressed, it is read from Komga, right to left as the series says", str(opened))
	_eq(KomgaPages.book_of(str(opened[0][0])), "BOOKA", "tiles/ by its string id")

	b._bind_book_tile(tile, 1)
	_eq(state.text, String.chr(MenuIcons.DOWNLOAD), "tiles/ an EPUB on the server wears the download glyph")
	_ok(art.modulate.a < 1.0 and not keep.visible, "tiles/ over a dimmed cover, with no second download button")
	var press := tile.pressed.get_connections()
	_ok(press.size() == 1 and (press[0]["callable"] as Callable).get_method() == &"_enqueue", "tiles/ and a press downloads it")

	# A string id works through the queue's comparisons.
	b._active_id = "BOOKB"
	b._active_pct = 42
	b._bind_book_tile(tile, 1)
	_eq(state.text, "42%", "tiles/ a book coming down says how far, found by its string id")
	_ok(tile.pressed.get_connections().is_empty(), "tiles/ and a press on it does nothing")
	b._active_id = 0
	b._queue.append(epub)
	b._bind_book_tile(tile, 1)
	_eq(state.text, String.chr(MenuIcons.PAUSED), "tiles/ queued, it says it is waiting")
	b._queue.clear()

	# A RAR: readable, never downloadable.
	b._bind_book_tile(tile, 3)
	_ok(not keep.visible and tile.pressed.get_connections().size() == 1, "tiles/ a RAR comic is read off the server and has no keep button")
	# Nor in a list row (Classic, or tiles off): its download glyph kept a .cbr
	# the reader cannot open, which then opened in place of the stream.
	var row := b._build_book_row()
	b.add_child(row)
	b._bind_book_row(row, 3)
	var row_state := row.get_node("State") as Button
	_ok(row_state.text.is_empty() and row_state.pressed.get_connections().is_empty(),
		"tiles/ a RAR comic's list row offers no download", row_state.text)
	var row_main := row.get_node("Main") as Button
	_ok(row_main.pressed.get_connections().size() == 1
		and (row_main.pressed.get_connections()[0]["callable"] as Callable).get_method() == &"_open_book",
		"tiles/ and pressed, it is read off the server")
	b._enqueue(rar)
	_ok(b._queue.is_empty() and not KavitaArtCache._is_id(b._active_id), "tiles/ and the queue refuses it")
	b._bind_book_row(row, 1)
	_eq(row_state.text, String.chr(MenuIcons.DOWNLOAD), "tiles/ an EPUB's row still offers its download")
	row.free()

	# A copy on this device stands in the tile.
	DirAccess.make_dir_recursive_absolute(str(kept.path).get_base_dir())
	var f := FileAccess.open(str(kept.path), FileAccess.WRITE)
	f.store_string("%PDF-")
	f.close()
	b._bind_book_tile(tile, 2)
	_eq(host.stood.back() if not host.stood.is_empty() else "-", MediaTokens.make(MediaTokens.BOOK, str(kept.path)),
		"tiles/ a downloaded book stands in its tile as a book of the Books tab does")
	_ok(del.visible and not keep.visible, "tiles/ with delete in its corner")
	b._on_delete_pressed(kept)
	_ok(FileAccess.file_exists(str(kept.path)), "tiles/ one press on delete removes nothing")
	b._on_delete_pressed(kept)
	_ok(not FileAccess.file_exists(str(kept.path)), "tiles/ the second deletes the copy")

	# A download of a string-id book, through the real queue and pump.
	var srv := KT.MultiServer.new()
	srv.start(func(head: String) -> String:
		return KT._reply(200, "EPUBDATA") if head.contains("/api/v1/books/BOOKB/file ") else KT._reply(404, ""))
	b._config.base_url = "http://127.0.0.1:%d" % srv.port
	b._enqueue(epub)
	_eq(b._queue.size() + (0 if not KavitaArtCache._is_id(b._active_id) else 1), 1, "tiles/ a book is queued once")
	b._enqueue(epub)
	var done := await _wait_until(func() -> bool: return FileAccess.file_exists(str(epub.path)) and not KavitaArtCache._is_id(b._active_id), 8.0)
	srv.stop()
	_ok(done and FileAccess.get_file_as_string(str(epub.path)) == "EPUBDATA", "tiles/ the queue downloads a book by its string id")
	_ok(srv.heads.size() == 1 and srv.heads[0].contains("X-API-Key: TK"), "tiles/ with the key in its header, and once", str(srv.heads.size()))
	# A download the player asked for is a book of theirs: in the library's books folder, named so a person can
	# read it, and no cache budget decides about it.
	_ok(str(epub.path).get_base_dir() == RomLibrary.default_books_root() and str(epub.path).get_file().begins_with("Komga - ")
		and str(epub.path).contains("[BOOKB "), "tiles/ it lands in the books folder under a readable name", str(epub.path))
	_ok(not FileAccess.file_exists(RomLibrary.default_books_root().path_join(KavitaCache.USED_FILE)),
		"tiles/ and the library gets no cache bookkeeping beside it")
	# A copy an earlier build left in the cache is still the book's path while it is there.
	var old_dir: String = b._cache_dir()
	DirAccess.make_dir_recursive_absolute(old_dir)
	var old_copy := old_dir.path_join("BOOKB-%s.epub" % str(epub.revision).md5_text())
	var old_file := FileAccess.open(old_copy, FileAccess.WRITE)
	old_file.store_string("OLD")
	old_file.close()
	_eq(b._book_path("BOOKB", str(epub.revision), "epub", "Whatever"), old_copy, "tiles/ a copy in the old cache folder is still found there")
	DirAccess.remove_absolute(old_copy)
	DirAccess.remove_absolute(old_dir)
	DirAccess.remove_absolute(str(epub.path))
	b.free()
	holder.queue_free()
	_restore_file(config_path, saved)
	_restore_file(kavita_path, kavita_saved)


func _cache() -> void:
	var root := "user://__komga_cache_test"
	var server := root.path_join("srv")
	DirAccess.make_dir_recursive_absolute(server.path_join(KavitaCache.COVERS_DIR))
	for pair: Array in [[server.path_join("a.cbz"), 300], [server.path_join(KavitaCache.COVERS_DIR).path_join("c.img"), 100]]:
		var fa := FileAccess.open(str(pair[0]), FileAccess.WRITE)
		var bytes := PackedByteArray()
		bytes.resize(int(pair[1]) * 1024)
		fa.store_buffer(bytes)
		fa.close()
	_eq(KavitaCache.usage_bytes(true, root), 400 * 1024, "cache/ Komga's folder counts its books and covers")
	_eq(KavitaCache.usage_bytes(false, root), 300 * 1024, "cache/ the books alone without the covers")
	_eq(KavitaCache.usage_bytes(true, "user://__komga_nowhere"), 0, "cache/ a server never browsed has nothing to count")
	DirAccess.remove_absolute(server.path_join(KavitaCache.COVERS_DIR).path_join("c.img"))
	DirAccess.remove_absolute(server.path_join(KavitaCache.COVERS_DIR))
	DirAccess.remove_absolute(server.path_join("a.cbz"))
	DirAccess.remove_absolute(server)
	DirAccess.remove_absolute(root)
	# The Storage page lists Komga's covers as a cache of their own.
	_ok(StorageCaches.ORDER.has(StorageCaches.KOMGA_COVERS) and StorageCaches.LABELS.has(StorageCaches.KOMGA_COVERS)
		and StorageCaches.EXPLAIN.has(StorageCaches.KOMGA_COVERS), "cache/ Storage names Komga's covers")


## Covers come with the header alone, and a cover that is not there is not asked for again.
func _art() -> void:
	var img := Image.create(4, 6, false, Image.FORMAT_RGB8)
	img.fill(Color.RED)
	var png := img.save_png_to_buffer()
	var srv := KT.MultiServer.new()
	srv.start(func(head: String) -> String:
		if head.contains("/api/v1/books/NOCOVER/thumbnail"):
			return KT._reply(404, "")
		return KT._reply_bytes(200, png))
	var cfg := KomgaConfig.new()
	cfg.base_url = "http://127.0.0.1:%d" % srv.port
	cfg.auth_key = "art-%d" % Time.get_ticks_usec()
	var art := KomgaArtCache.new()
	art.setup(cfg)
	add_child(art)
	var got: Array = []
	art.art_ready.connect(func(kind: String, id: Variant, _tex: Texture2D) -> void: got.append("%s:%s" % [kind, id]))
	_ok(art.get_or_request("chapter", "") == null and art.get_or_request("chapter", 0) == null, "art/ no id, no cover, no request")
	art.get_or_request("chapter", BOOK_ID)
	art.get_or_request("series", "SER1")
	art.get_or_request("chapter", "NOCOVER")
	for i in 600:
		if got.size() == 2 and art._dead.size() == 1:
			break
		await get_tree().process_frame
	_ok(got.has("chapter:" + BOOK_ID) and got.has("series:SER1"), "art/ a book's and a series' cover arrive", str(got))
	var all := "\n".join(srv.heads)
	_ok(all.contains("GET /api/v1/books/%s/thumbnail " % BOOK_ID) and all.contains("GET /api/v1/series/SER1/thumbnail "),
		"art/ from Komga's thumbnail endpoints", all.left(300))
	_ok(not all.contains("apiKey") and all.contains("X-API-Key: " + cfg.auth_key), "art/ with the key in the header and never in the URL")
	_ok(art.get_or_request("chapter", BOOK_ID) != null, "art/ and a cover that arrived is in memory")
	_ok(art._dead.size() == 1 and is_inf(float(art._dead.values()[0])), "art/ a book with no cover is not asked for again", str(art._dead))
	# The Posters tab takes the cover's own file: kept as the server sent it, so a poster is made from it.
	var cover_file: String = await art.cover_file("chapter", BOOK_ID)
	_ok(not cover_file.is_empty() and FileAccess.file_exists(cover_file), "poster/ a cover on disk is its file", cover_file)
	var poster := RemotePosters.from_cover_file(cover_file, "komga", "chapter_" + BOOK_ID, "A Book")
	var before_posters := DirAccess.get_files_at(RemotePosters.root())
	_ok(poster.begins_with(RemotePosters.root()) and poster.get_extension() == "png" and Image.load_from_file(poster) != null,
		"poster/ written as a PNG under the posters folder", poster)
	_eq(RemotePosters.from_cover_file(cover_file, "komga", "chapter_" + BOOK_ID, "A Book"), poster, "poster/ the same cover is one file")
	_eq(DirAccess.get_files_at(RemotePosters.root()).size(), before_posters.size(), "poster/ and made no second")
	var fetched: String = await art.cover_file("series", "SER2")
	_ok(not fetched.is_empty() and FileAccess.file_exists(fetched), "poster/ a cover not on disk is fetched first", fetched)
	_eq(await art.cover_file("chapter", "NOCOVER"), "", "poster/ a book the server has no cover for gives none")
	_eq(await art.cover_file("chapter", ""), "", "poster/ and no id gives none")
	DirAccess.remove_absolute(poster)
	DirAccess.remove_absolute(fetched)
	srv.stop()
	var path := art._disk_path("chapter", BOOK_ID, "")
	_ok(path.begins_with(KomgaConfig.CACHE_ROOT), "art/ covers are kept in Komga's folder, not Kavita's", path)
	for p: String in [path, art._disk_path("series", "SER1", "")]:
		DirAccess.remove_absolute(p)
	var covers := path.get_base_dir()
	DirAccess.remove_absolute(covers)
	DirAccess.remove_absolute(covers.get_base_dir())
	art.free()


## The Posters tab's browser: the same list with a button that hangs the cover, never a book to read.
func _poster_rows() -> void:
	var config_path := KomgaConfig.config_path()
	var saved: Variant = _snapshot_file(config_path)
	KomgaConfig.new().save_config()
	var holder := Control.new()
	add_child(holder)
	var b := KomgaBrowser.new()
	b.poster_mode = true
	holder.add_child(b)
	_ok(not b._tiled and not b._view_btn.visible, "poster/ a poster browser is rows only: no tiles, no tiles button")
	var series := {"id": "S1", "name": "Saga"}
	b._rows = [series]
	var row := b._build_series_row()
	b.add_child(row)
	_ok(row.get_node_or_null("Poster") != null, "poster/ a series row has a poster button")
	b._bind_series_row(row, 0)
	var main := row.get_node("Main") as Button
	var hang := row.get_node("Poster") as Button
	_eq(hang.text, String.chr(MenuIcons.POSTER), "poster/ wearing the poster glyph")
	_eq(hang.pressed.get_connections().size(), 1, "poster/ which hangs the cover")
	_eq((main.pressed.get_connections()[0]["callable"] as Callable).get_method(), &"_open_series", "poster/ while the title still opens the series")
	b._bind_series_row(row, 0)
	_eq(hang.pressed.get_connections().size(), 1, "poster/ and rebinding a row does not stack presses")
	var book := b._book_of(_raw("BOOKA", "DIVINA", "application/zip"), {"id": "S1", "name": "Saga", "readingDirection": "LEFT_TO_RIGHT"})
	b._rows = [book]
	var brow := b._build_book_row()
	b.add_child(brow)
	b._bind_book_row(brow, 0)
	var state := brow.get_node("State") as Button
	var bmain := brow.get_node("Main") as Button
	_ok(state.text == String.chr(MenuIcons.POSTER) and state.pressed.get_connections().size() == 1
		and bmain.pressed.get_connections().size() == 1, "poster/ a book row's buttons both hang its cover, with nothing to download or delete")
	# Not asked of a server: nothing is signed in, so the cover is none and the tab says so.
	var got: Array = []
	b.poster_requested.connect(func(path: String) -> void: got.append(path))
	await b._poster("chapter", "BOOKA", "", "A Book")
	_ok(got.is_empty() and b._status.visible and b._status.text.contains("no cover"), "poster/ a book with no cover says so and spawns nothing", b._status.text)
	var plain := KomgaBrowser.new()
	holder.add_child(plain)
	_ok(plain._view_btn.visible == MenuTheme.flag(&"spawn_tiles"), "poster/ the Books tab's browser keeps its tiles button")
	holder.queue_free()
	_restore_file(config_path, saved)


func _stream() -> void:
	_eq(KomgaPages.book_of(KomgaPages.path_for(BOOK_ID)), BOOK_ID, "stream/ a book id round trips through its path")
	_ok(not KomgaPages.is_remote("C:/books/a.cbz") and not KomgaPages.is_remote("kavita://chapter/4"), "stream/ a file and Kavita's path are not Komga's")
	_eq(KomgaPages.revision_of(KomgaPages.path_for(BOOK_ID, "1234:t")), "1234:t".md5_text().left(12), "stream/ the revision rides in the path")
	var on_a := KomgaPages.new()
	on_a.config.base_url = "http://a.example"
	on_a.book_id = "X1"
	var on_b := KomgaPages.new()
	on_b.config.base_url = "http://b.example"
	on_b.book_id = "X1"
	_ok(on_a.cache_key() != on_b.cache_key(), "stream/ book X1 on two servers is two page caches")
	var newer := KomgaPages.new()
	newer.config.base_url = "http://a.example"
	newer.book_id = "X1"
	newer.revision = "changed"
	_ok(on_a.cache_key() != newer.cache_key(), "stream/ and a replaced file is a new one")
	var kavita_pages := KavitaPages.new()
	kavita_pages.config.base_url = "http://a.example"
	_ok(kavita_pages.cache_key() != on_a.cache_key(), "stream/ and Komga's cache is never Kavita's")

	var red := Image.create(20, 30, false, Image.FORMAT_RGBA8)
	red.fill(Color.RED)
	var blue := Image.create(20, 30, false, Image.FORMAT_RGBA8)
	blue.fill(Color.BLUE)
	var pages := [red.save_png_to_buffer(), blue.save_png_to_buffer()]
	# Komga lists a page's width and height as null until its library analyses
	# dimensions (a default library has not): the shape is page 1's.
	var listing := JSON.stringify([
		{"number": 1, "fileName": "a.png", "mediaType": "image/png", "width": null, "height": null},
		{"number": 2, "fileName": "b.png", "mediaType": "image/png", "width": null, "height": null}])
	var srv := KT.MultiServer.new()
	srv.start(func(head: String) -> String:
		if head.contains("/api/v1/books/%s/pages " % BOOK_ID):
			return KT._reply(200, listing)
		for i in 2:
			if head.contains("/api/v1/books/%s/pages/%d " % [BOOK_ID, i + 1]):
				return KT._reply_bytes(200, pages[i])
		if head.contains("/api/v1/books/OUTDATED/pages "):
			return KT._reply(404, '{"message":"Book is outdated and must be re-analyzed"}')
		return KT._reply(404, ""))
	var cfg := KomgaConfig.new()
	cfg.enabled = true
	cfg.base_url = "http://127.0.0.1:%d" % srv.port
	cfg.auth_key = "SK"
	var reader := KomgaPages.new()
	reader.config = cfg
	reader.config_given = true
	var why := await reader.open(self, KomgaPages.path_for(BOOK_ID, "r1"))
	_ok(why.is_empty() and reader.page_total == 2, "stream/ the pages are counted from Komga's list", why)
	_eq(reader.page_size, Vector2i(20, 30), "stream/ and the shape is measured off page 1 when Komga lists none")
	var to := "user://__komga_stream_page.img"
	var res: Dictionary = await reader.fetch_page(self, 0, to)
	_ok(res.ok and KavitaClient.decode_image(FileAccess.get_file_as_bytes(to)).get_pixel(1, 1).is_equal_approx(Color.RED),
		"stream/ page 1 is the one measured, handed over", str(res))
	var page_one := srv.heads.filter(func(h: String) -> bool: return h.contains("/pages/1 "))
	_eq(page_one.size(), 1, "stream/ and fetched once, not once to measure and again to show")
	res = await reader.fetch_page(self, 1, to)
	_ok(res.ok and KavitaClient.decode_image(FileAccess.get_file_as_bytes(to)).get_pixel(1, 1).is_equal_approx(Color.BLUE),
		"stream/ page 2 is fetched from Komga's 2", str(res))
	_ok(srv.heads.back().contains("Accept: image/jpeg, image/png, image/webp") and srv.heads.back().contains("X-API-Key: SK"),
		"stream/ asked for as an image, with the key in its header")
	DirAccess.remove_absolute(to)

	# A book opened before opens with no request at all: its shape was kept.
	var shape_file := reader.shape_path()
	_ok(not shape_file.is_empty() and FileAccess.file_exists(shape_file), "shape/ the first open keeps the book's page count and shape", shape_file)
	var asked := srv.heads.size()
	var again := KomgaPages.new()
	again.config = cfg
	again.config_given = true
	why = await again.open(self, KomgaPages.path_for(BOOK_ID, "r1"))
	_ok(why.is_empty() and again.page_total == 2 and again.page_size == Vector2i(20, 30),
		"shape/ a second open has the same pages and shape", why)
	_eq(srv.heads.size(), asked, "shape/ and asks the server for nothing: no list, no page 1")
	_eq(again.cache_key(), reader.cache_key(), "shape/ and lands in the same page cache as the first open")
	var newer_rev := KomgaPages.new()
	newer_rev.config = cfg
	newer_rev.config_given = true
	await newer_rev.open(self, KomgaPages.path_for(BOOK_ID, "r2"))
	_ok(srv.heads.size() > asked, "shape/ a replaced file (another revision) asks the server again")
	var no_rev := KomgaPages.new()
	no_rev.config = cfg
	no_rev.config_given = true
	_eq(no_rev.shape_path(), "", "shape/ with no book there is nothing to key it by")
	no_rev.book_id = BOOK_ID
	_eq(no_rev.shape_path(), "", "shape/ and with no revision a shape is never kept")
	var broken := FileAccess.open(shape_file, FileAccess.WRITE)
	broken.store_string("{\"pages\": 0}")
	broken.close()
	asked = srv.heads.size()
	var fixed := KomgaPages.new()
	fixed.config = cfg
	fixed.config_given = true
	why = await fixed.open(self, KomgaPages.path_for(BOOK_ID, "r1"))
	_ok(why.is_empty() and fixed.page_total == 2 and srv.heads.size() > asked,
		"shape/ a saved shape that makes no sense is not believed: the server is asked", why)
	_rm_dir(cfg.cache_dir())

	var gone := KomgaPages.new()
	gone.config = cfg
	gone.config_given = true
	why = await gone.open(self, KomgaPages.path_for("OUTDATED"))
	_ok(why.contains("analysed"), "stream/ a book Komga has not analysed says so and what to do", why)
	gone = KomgaPages.new()
	gone.config = cfg
	gone.config_given = true
	_ok((await gone.open(self, "komga://book/")).contains("Not a Komga book"), "stream/ a path with no book is not one")

	# The book itself, through PDFBook, reading the saved config as a player's does.
	var path := KomgaConfig.config_path()
	var saved: Variant = _snapshot_file(path)
	cfg.save_config()
	var book := (load("res://Scenes/Objects/media/pdf_book.tscn") as PackedScene).instantiate() as PDFBook
	book.freeze = true
	book.pdf_path = KomgaPages.path_for(BOOK_ID)
	add_child(book)
	var ok := await _wait_until(func() -> bool: return book._page_count > 0, 8.0)
	_ok(ok and book._page_count == 2, "stream/ the book opens with Komga's page count", "pages %d" % book._page_count)
	_ok(absf(book._page_width / book._page_height - 20.0 / 30.0) < 1e-3, "stream/ and the first page's shape")
	book._get_page_texture(1)
	var landed := await _wait_until(func() -> bool:
		var t := book._texture_cache.get(1) as ImageTexture
		return t != null, 8.0)
	_ok(landed and (book._texture_cache[1] as ImageTexture).get_image().get_pixel(1, 1).is_equal_approx(Color.BLUE),
		"stream/ a page is fetched, decoded and shown")
	_ok(book._cache_dir.begins_with("user://pdf_cache/" + book._remote.cache_key()),
		"stream/ under the server's and version's name, not the book id's", book._cache_dir)
	var cache_dir := book._cache_dir
	book.queue_free()
	srv.stop()
	_restore_file(path, saved)
	_remove_cache_dir(cache_dir)

	# A path no server owns fails to open, in words, not by crashing.
	var stray := (load("res://Scenes/Objects/media/pdf_book.tscn") as PackedScene).instantiate() as PDFBook
	stray.freeze = true
	_eq(RemotePages.for_path("C:/books/a.cbz"), null, "stream/ a plain file belongs to no server")
	stray.free()


func _remote() -> void:
	_ok(RemotePages.for_path("kavita://chapter/4") is KavitaPages, "remote/ a kavita:// path is Kavita's")
	_ok(RemotePages.for_path("komga://book/ABC") is KomgaPages, "remote/ a komga:// path is Komga's")
	_ok(RemotePages.is_remote("komga://book/ABC") and RemotePages.is_remote("kavita://chapter/4") and not RemotePages.is_remote("/a/b.pdf"),
		"remote/ either server's path is a stream, a file is not")
	_eq([KomgaPages.new().server_name(), KavitaPages.new().server_name()], ["Komga", "Kavita"], "remote/ each says its own name")


## A scratch folder and what is in it.
func _rm_dir(path: String) -> void:
	# Recursive: an empty or res:// path would be the project folder (see _remove_cache_dir).
	if not path.begins_with("user://") or path.length() <= "user://".length():
		print("[komga_tests] not removing '%s': not under user://" % path)
		return
	if not DirAccess.dir_exists_absolute(path):
		return
	for sub in DirAccess.get_directories_at(path):
		_rm_dir(path.path_join(sub))
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)


## A book's page cache, and nothing else. A book that had not loaded yet has no
## `_cache_dir` (""), and get_files_at("") lists the WORKING directory: the project
## folder, whose project.godot, export presets and action map a cleanup without this
## deleted (seen in progress_sync_tests, which had the same loop).
func _remove_cache_dir(dir: String) -> void:
	if not dir.begins_with("user://pdf_cache/") or dir.length() <= "user://pdf_cache/".length():
		print("[komga_tests] not removing '%s': not a book's page cache" % dir)
		return
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
