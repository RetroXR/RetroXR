## kavita_tests — KavitaConfig's OPDS URL reading and KavitaClient's sign-in,
## against a scripted local server (no Kavita, no network).
##
##   opds/     an OPDS URL is cut into server + Auth Key; anything else is not one
##   config/   normalising, the header, a save/load round trip (the real file is
##             snapshotted and restored byte for byte)
##   client/   x-api-key on every call; a 401 falls back to /api/Plugin/authenticate
##             ONCE and its token is used after; a redirect is never followed
##   comic/    a CBR from Kavita is saved as a CBZ of its page images, in order
##   browser/  which chapters get a row, what they are named, what they save as
##   profile/  which way a book reads: series profile, library profile, default, Manga
##   tiles/    a book's tile says where it is, and a copy on the device stands in it
##   cache/    the download budget removes the least recently used, never a kept one;
##             covers count against it and go first
##   stream/   a kavita://chapter/<id> book opens off the server with nothing downloaded
extends "res://Tests/test_suite.gd"


func _ready() -> void:
	suite_tag = "kavita"
	_opds()
	_config()
	# Not while the boot is still warming: a request sent then timed out at once
	# (result 13, against a 30 s timeout), on the same frame as the boot's own
	# RetroAchievements sign-in; an HTTPRequest's Timer counts the engine's raw step.
	# 3 runs of 3 failed, 3 of 3 pass after this. The other suites wait the same way.
	for i in 1200:
		if ModelWarmer.is_warmed():
			break
		await get_tree().process_frame
	await _client()
	await _sign_in()
	await _comic()
	_browser()
	_profiles()
	_cache()
	_art()
	await _art_retry()
	await _tiles()
	await _stream()
	_finish()


func _opds() -> void:
	var p := KavitaConfig.parse_opds_url("https://kavita.example.com/api/opds/abc123")
	_eq(p.get("base_url"), "https://kavita.example.com", "opds/ server from a plain OPDS URL")
	_eq(p.get("auth_key"), "abc123", "opds/ key from a plain OPDS URL")
	p = KavitaConfig.parse_opds_url("  http://10.0.0.5:5000/kavita/api/opds/K3y-9/  ")
	_eq(p.get("base_url"), "http://10.0.0.5:5000/kavita", "opds/ a sub-path stays part of the server")
	_eq(p.get("auth_key"), "K3y-9", "opds/ trailing slash and spaces are not the key")
	p = KavitaConfig.parse_opds_url("https://h/api/opds/key/libraries?x=1")
	_eq(p.get("auth_key"), "key", "opds/ a deeper OPDS path still gives the key alone")
	p = KavitaConfig.parse_opds_url("kavita.lan/api/opds/zz")
	_eq(p.get("base_url"), "https://kavita.lan", "opds/ a bare host gets https, as RomM's")
	_ok(KavitaConfig.parse_opds_url("https://kavita.example.com").is_empty(), "opds/ a server URL is not an OPDS URL")
	_ok(KavitaConfig.parse_opds_url("https://h/api/opds/").is_empty(), "opds/ no key, no OPDS URL")
	_ok(KavitaConfig.parse_opds_url("abc123").is_empty(), "opds/ a bare key is not an OPDS URL")
	var cfg := KavitaConfig.new()
	_ok(not cfg.apply_opds_url("https://h"), "opds/ apply refuses a non-OPDS URL")
	_ok(cfg.base_url.is_empty() and cfg.auth_key.is_empty(), "opds/ and leaves the fields alone")
	_ok(cfg.apply_opds_url("https://h/api/opds/kk"), "opds/ apply takes an OPDS URL")
	_ok(cfg.base_url == "https://h" and cfg.auth_key == "kk", "opds/ and fills both fields")


func _config() -> void:
	_eq(KavitaConfig.normalize_url("kavita.lan/"), "https://kavita.lan", "config/ bare host normalised")
	_eq(KavitaConfig.normalize_url("https://h/api/opds/k"), "https://h", "config/ an OPDS URL in the URL field is cut back to the server")
	var cfg := KavitaConfig.new()
	_eq(cfg.auth_headers(), PackedStringArray(), "config/ no key, no header")
	cfg.auth_key = "abc"
	_eq(cfg.auth_headers(), PackedStringArray(["x-api-key: abc"]), "config/ the key goes in x-api-key")
	cfg.base_url = "https://h"
	_ok(not cfg.is_configured(), "config/ not configured while switched off")
	cfg.enabled = true
	_ok(cfg.is_configured(), "config/ configured with server, key and the switch")
	cfg.base_url = "http://h"
	_ok(not cfg.is_encrypted(), "config/ http is flagged as unencrypted")

	var path := KavitaConfig.config_path()
	var saved: Variant = _snapshot_file(path)
	cfg.save_config()
	var back := KavitaConfig.new()
	back.load_config()
	_ok(back.base_url == "http://h" and back.auth_key == "abc" and back.enabled, "config/ save/load round trip")
	var text := FileAccess.get_file_as_string(path)
	_ok(not text.contains("password"), "config/ no password is written")
	_restore_file(path, saved)


func _client() -> void:
	var cfg := KavitaConfig.new()
	cfg.enabled = true
	cfg.auth_key = "KEY1"

	# 0.8.9: the header is enough.
	var srv := MultiServer.new()
	_ok(srv.start(func(head: String) -> String:
		if head.contains("x-api-key: KEY1"):
			return _reply(200, '[{"id":1,"name":"Books"},{"id":2,"name":"Comics"}]')
		return _reply(401, "")), "client/ fake server listens")
	cfg.base_url = "http://127.0.0.1:%d" % srv.port
	var res: Dictionary = await KavitaClient.test_connection(self, cfg)
	srv.stop()
	_ok(res.ok, "client/ x-api-key accepted", str(res))
	_eq(str(res.summary), "Kavita connected: 2 libraries", "client/ the test names what the key can see")
	_eq(srv.heads.size(), 1, "client/ one request, no key exchange")

	# An older server: 401 on the header, a JWT from Plugin/authenticate, then Bearer.
	srv = MultiServer.new()
	srv.start(func(head: String) -> String:
		if head.begins_with("POST /api/Plugin/authenticate?apiKey=KEY2&pluginName=RetroXR "):
			return _reply(200, '{"token":"JWT9"}')
		if head.contains("Authorization: Bearer JWT9"):
			return _reply(200, "[]")
		return _reply(401, ""))
	cfg.base_url = "http://127.0.0.1:%d" % srv.port
	cfg.auth_key = "KEY2"
	res = await KavitaClient.request_json(self, cfg, "/api/Library/libraries")
	_ok(res.ok, "client/ a 401 falls back to the key exchange", str(res))
	var again: Dictionary = await KavitaClient.request_json(self, cfg, "/api/Library/libraries")
	srv.stop()
	_ok(again.ok, "client/ the exchanged token is used after")
	_eq(srv.heads.size(), 4, "client/ header, exchange, retry, then the token straight away")
	_ok(not srv.heads[3].contains("x-api-key"), "client/ the token replaces the header")

	# A bad key: one exchange, refused, then no more exchanges.
	srv = MultiServer.new()
	srv.start(func(_head: String) -> String: return _reply(401, ""))
	cfg.base_url = "http://127.0.0.1:%d" % srv.port
	cfg.auth_key = "BAD"
	res = await KavitaClient.request_json(self, cfg, "/api/Library/libraries")
	again = await KavitaClient.request_json(self, cfg, "/api/Library/libraries")
	srv.stop()
	_ok(not res.ok and int(res.code) == 401, "client/ a refused key reports 401")
	_ok(KavitaClient.describe_error(res).contains("Auth Key"), "client/ and says it is the key")
	_eq(srv.heads.size(), 3, "client/ a refused key is exchanged once, not on every call")

	# A redirect is not followed, so the key never goes to another host.
	srv = MultiServer.new()
	srv.start(func(_head: String) -> String:
		return "HTTP/1.1 302 Found\r\nLocation: http://127.0.0.1:1/elsewhere\r\nContent-Length: 0\r\nConnection: close\r\n\r\n")
	cfg.base_url = "http://127.0.0.1:%d" % srv.port
	cfg.auth_key = "KEY3"
	res = await KavitaClient.request_json(self, cfg, "/api/Library/libraries")
	srv.stop()
	_ok(not res.ok and int(res.code) == 302, "client/ a redirect is refused, not followed", str(res))

	# Download lands in place, and a failed one leaves no file behind.
	srv = MultiServer.new()
	srv.start(func(head: String) -> String:
		return _reply(200, "EPUBDATA") if head.contains("chapterId=7 ") else _reply(403, ""))
	cfg.base_url = "http://127.0.0.1:%d" % srv.port
	cfg.auth_key = "KEY4"
	var out := "user://__kavita_test_download.epub"
	DirAccess.remove_absolute(out)
	res = await KavitaClient.download(self, cfg, "/api/Download/chapter?chapterId=7", out)
	_ok(res.ok and FileAccess.get_file_as_string(out) == "EPUBDATA", "client/ a download lands at its path", str(res))
	DirAccess.remove_absolute(out)
	res = await KavitaClient.download(self, cfg, "/api/Download/chapter?chapterId=8", out)
	srv.stop()
	_ok(not res.ok and not FileAccess.file_exists(out) and not FileAccess.file_exists(out + ".part"),
		"client/ a refused download leaves no file or .part")

	# A token runs out (a JWT; Kavita's last hours): the next 401 on it is a new
	# exchange. The first version never exchanged again for that server, so every
	# call failed until the app restarted.
	var state := {"n": 0, "valid": ""}
	srv = MultiServer.new()
	srv.start(func(head: String) -> String:
		if head.begins_with("POST /api/Plugin/authenticate?apiKey=KEY5&"):
			state.n += 1
			state.valid = "T%d" % state.n
			return _reply(200, '{"token":"%s"}' % state.valid)
		if not str(state.valid).is_empty() and head.contains("Authorization: Bearer %s" % state.valid):
			return _reply(200, "[]")
		return _reply(401, ""))
	cfg.base_url = "http://127.0.0.1:%d" % srv.port
	cfg.auth_key = "KEY5"
	res = await KavitaClient.request_json(self, cfg, "/api/Library/libraries")
	_ok(res.ok, "client/ an older server gives a token", str(res))
	state.valid = ""
	res = await KavitaClient.request_json(self, cfg, "/api/Library/libraries")
	srv.stop()
	_ok(res.ok and int(state.n) == 2, "client/ a token that ran out is exchanged for a new one",
		"%s, %d exchanges" % [str(res), int(state.n)])

	# An exchange that got no answer (a 5xx here) is not a refusal: the next call tries again.
	var tries := {"n": 0}
	srv = MultiServer.new()
	srv.start(func(head: String) -> String:
		if head.begins_with("POST /api/Plugin/authenticate?apiKey=KEY6&"):
			tries.n += 1
			return _reply(500, "") if int(tries.n) == 1 else _reply(200, '{"token":"U1"}')
		if head.contains("Authorization: Bearer U1"):
			return _reply(200, "[]")
		return _reply(401, ""))
	cfg.base_url = "http://127.0.0.1:%d" % srv.port
	cfg.auth_key = "KEY6"
	res = await KavitaClient.request_json(self, cfg, "/api/Library/libraries")
	_ok(not res.ok, "client/ a server error on the exchange fails that call")
	res = await KavitaClient.request_json(self, cfg, "/api/Library/libraries")
	srv.stop()
	_ok(res.ok, "client/ and the next call exchanges again, as it was no refusal", str(res))


func _comic() -> void:
	var png := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	png.fill(Color.BLUE)
	var png_bytes := png.save_png_to_buffer()
	var jpg_bytes := png.save_jpg_to_buffer()
	_eq(KavitaClient.image_extension(png_bytes), "png", "comic/ a PNG is known by its bytes")
	_eq(KavitaClient.image_extension(jpg_bytes), "jpg", "comic/ a JPEG is known by its bytes")
	_eq(KavitaClient.image_extension("not an image at all".to_utf8_buffer()), "", "comic/ text is no image")
	var gif_bytes := PackedByteArray([0x47, 0x49, 0x46, 0x38, 0x39, 0x61, 2, 0, 2, 0, 0, 0, 0, 0x3B])
	_eq(KavitaClient.image_extension(gif_bytes), "gif", "comic/ a GIF is known by its bytes")
	_eq(KavitaClient.image_extension("BM------------".to_ascii_buffer()), "bmp", "comic/ a BMP is known by its bytes")
	_eq(KavitaClient.image_extension(PackedByteArray([0, 0, 0, 0x1C]) + "ftypavif----".to_ascii_buffer()), "avif", "comic/ an AVIF is known by its bytes")

	# Ten pages, each its own colour: several are in flight at once.
	var many: Array[PackedByteArray] = []
	for k in 10:
		var im := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		im.fill(Color(k / 10.0, 0.5, 0.5))
		many.append(im.save_png_to_buffer())
	var cfg := KavitaConfig.new()
	cfg.enabled = true
	cfg.auth_key = "CK"
	var srv := MultiServer.new()
	srv.start(func(head: String) -> String:
		if head.contains("chapterId=5&page=0&") and head.contains("apiKey=CK"):
			return _reply_bytes(200, png_bytes)
		if head.contains("chapterId=5&page=1&") and head.contains("apiKey=CK"):
			return _reply_bytes(200, jpg_bytes)
		for k in 10:
			if head.contains("chapterId=9&page=%d&" % k):
				return _reply_bytes(200, many[k])
		if head.contains("chapterId=6&page=0&"):
			return _reply_bytes(200, png_bytes)
		if head.contains("chapterId=6&page=1&"):
			return _reply_bytes(200, gif_bytes)
		if head.contains("chapterId=6&page=2&"):
			return _reply_bytes(200, jpg_bytes)
		return _reply(404, ""))
	cfg.base_url = "http://127.0.0.1:%d" % srv.port
	var out := "user://__kavita_test_comic.cbz"
	DirAccess.remove_absolute(out)
	var seen: Array = []
	var res: Dictionary = await KavitaClient.fetch_comic_as_cbz(self, cfg, 5, 2, out,
		func(done: int, total: int) -> void: seen.append([done, total]))
	_ok(res.ok, "comic/ two pages fetched", str(res))
	var zip := ZIPReader.new()
	_ok(zip.open(out) == OK, "comic/ the result is a ZIP")
	_eq(zip.get_files(), PackedStringArray(["0001.png", "0002.jpg"]), "comic/ pages in order, named by their own format")
	_eq(zip.read_file("0001.png"), png_bytes, "comic/ a page's bytes as served")
	zip.close()
	_eq(seen, [[1, 2], [2, 2]], "comic/ progress after each page")
	DirAccess.remove_absolute(out)
	# Fetched four at a time, written in page order, every page its own bytes.
	res = await KavitaClient.fetch_comic_as_cbz(self, cfg, 9, 10, out)
	zip = ZIPReader.new()
	var in_order: bool = res.ok and zip.open(out) == OK and zip.get_files().size() == 10
	if in_order:
		for k in 10:
			in_order = in_order and zip.get_files()[k] == "%04d.png" % (k + 1) and zip.read_file(zip.get_files()[k]) == many[k]
	zip.close()
	_ok(in_order, "comic/ ten pages fetched several at a time land in order, each its own", str(res))
	DirAccess.remove_absolute(out)
	# A page the reader cannot draw (a GIF) is left out, and the rest kept: the
	# first version failed the whole download on it.
	res = await KavitaClient.fetch_comic_as_cbz(self, cfg, 6, 3, out)
	_ok(res.ok and int(res.get("skipped", 0)) == 1, "comic/ a GIF page does not fail the download", str(res))
	zip = ZIPReader.new()
	_ok(zip.open(out) == OK and zip.get_files() == PackedStringArray(["0001.png", "0003.jpg"]),
		"comic/ and is left out, the pages either side kept")
	zip.close()
	DirAccess.remove_absolute(out)
	# A missing page fails the whole book, and leaves nothing behind.
	res = await KavitaClient.fetch_comic_as_cbz(self, cfg, 5, 3, out)
	srv.stop()
	_ok(not res.ok and not FileAccess.file_exists(out) and not FileAccess.file_exists(out + ".part")
		and not FileAccess.file_exists(out + ".page"), "comic/ a page that fails leaves no file")


func _browser() -> void:
	var b := KavitaBrowser.new()
	b._identity = "https://h|K"
	b._series = {"name": "Saga"}
	var vol := {"name": "-100000"}
	var cbr := b._book_of(vol, {"id": 9, "pages": 30, "range": "3", "files": [{"extension": ".cbr", "bytes": 5000}]})
	_ok(bool(cbr.get("comic", false)), "browser/ a CBR is a comic to fetch page by page")
	_ok(str(cbr.get("path", "")).ends_with(".cbz"), "browser/ and saves as a CBZ")
	_eq(cbr.get("name"), "Chapter 3", "browser/ Kavita's loose volume number is left out of the name")
	var epub := b._book_of({"name": "2"}, {"id": 4, "titleName": "The Return", "files": [{"extension": "epub", "bytes": 1}]})
	_ok(not bool(epub.get("comic", true)) and str(epub.get("path", "")).ends_with(".epub"), "browser/ an EPUB downloads as itself")
	_eq(epub.get("name"), "The Return", "browser/ a chapter's own title wins")
	_eq(b._book_of({"name": "1"}, {"id": 2, "files": [{"extension": "mobi", "bytes": 1}]}), {}, "browser/ a format the reader cannot open gets no row")
	var two := b._book_of({"name": "1"}, {"id": 3, "files": [{"extension": "pdf"}, {"extension": "pdf"}]})
	_eq(two, {}, "browser/ a PDF chapter of two files gets no row")
	_eq(b._book_of({"name": "1"}, {"id": 3, "files": []}), {}, "browser/ a chapter with no file gets no row")
	# A comic trade as Kavita lists it (Batgirl v01): one stand-in chapter whose
	# title and number are -100000.
	var trade := b._book_of({"name": "1"}, {"id": 100, "title": "-100000", "titleName": "", "range": "-100000",
		"number": "-100000", "files": [{"extension": ".cbr", "bytes": 1}]})
	_eq(trade.get("name"), "Volume 1", "browser/ a volume-only book is named by its volume, not -100000")
	var special := b._book_of({"name": "100000"}, {"id": 101, "title": "Annual", "files": [{"extension": "cbz"}]})
	_eq(special.get("name"), "Annual", "browser/ a real title still wins")
	# Five volumes that Kavita names for their collection (Captain N on a real server).
	var same: Array = []
	for n in [1, 2]:
		same.append(b._book_of({"name": str(n)}, {"id": 200 + n, "titleName": "Book Collection", "files": [{"extension": "pdf"}]}))
	same.append(b._book_of({"name": "3"}, {"id": 210, "titleName": "The Finale", "files": [{"extension": "pdf"}]}))
	KavitaBrowser._name_apart(same)
	_eq(same[1].get("name"), "Volume 2 · Book Collection", "browser/ books sharing a title are told apart by their volume")
	_eq(same[2].get("name"), "The Finale", "browser/ and a title of its own is left alone")
	b._library = {"name": "Manga", "type": KavitaBrowser.LIBRARY_MANGA}
	_ok(bool(b._book_of(vol, {"id": 11, "files": [{"extension": "cbz"}]}).get("right_to_left")),
		"browser/ a book from a Manga library reads right to left")
	b._library = {"name": "Comics", "type": 1}
	_ok(not bool(b._book_of(vol, {"id": 12, "files": [{"extension": "cbz"}]}).get("right_to_left", true)),
		"browser/ a book from a Comic library reads left to right")
	b.free()


func _profiles() -> void:
	var b := KavitaBrowser.new()
	var manga := {"id": 4, "type": KavitaBrowser.LIBRARY_MANGA}
	var comics := {"id": 2, "type": 1}
	_ok(b._right_to_left_for(10, manga), "profile/ no profiles: a Manga library reads right to left")
	_ok(not b._right_to_left_for(10, comics), "profile/ no profiles: a Comic library reads left to right")
	b._profiles = [{"kind": 0, "readingDirection": 0, "seriesIds": [], "libraryIds": []},
		{"kind": 1, "readingDirection": 1, "seriesIds": [58.0], "libraryIds": []},
		{"kind": 1, "readingDirection": 0, "seriesIds": [], "libraryIds": [4.0]}]
	_ok(b._right_to_left_for(58, comics), "profile/ a series profile set right to left wins")
	_ok(not b._right_to_left_for(10, manga), "profile/ a library profile set left to right beats the Manga type")
	_ok(not b._right_to_left_for(11, comics), "profile/ the default profile left to right leaves a Comic library alone")
	b._profiles = [{"kind": 0, "readingDirection": 1, "seriesIds": [], "libraryIds": []}]
	_ok(b._right_to_left_for(11, comics), "profile/ a default profile set right to left reads everything that way")
	b.free()


## Stands in for the view the browser's tiles are among: it records what each
## tile was asked to stand, "" for a tile that shows only its picture.
class FakeTileHost:
	extends RefCounted
	var stood: Array[String] = []

	func stand_on_tile(_tile: Control, _hole: Control, _art: TextureRect, token: String) -> Texture2D:
		stood.append(token)
		return null

	func tile_stage(_tile: Control) -> MenuTileStage:
		return null


func _tiles() -> void:
	var config_path := KavitaConfig.config_path()
	var saved: Variant = _snapshot_file(config_path)
	# Switched off: a browser in the tree then asks no server for anything.
	KavitaConfig.new().save_config()
	MenuTheme.use(MenuThemeTokens.DEFAULT_ID)
	var holder := ScrollContainer.new()
	holder.size = Vector2(800, 600)
	add_child(holder)
	var host := FakeTileHost.new()
	var b := KavitaBrowser.new()
	b.tile_host = host
	holder.add_child(b)
	_ok(not b.visible, "tiles/ a browser with Kavita switched off is hidden")
	b._identity = "https://h|tiles"
	b._series = {"id": 3, "name": "Saga"}
	b._library = {"id": 2, "type": KavitaBrowser.LIBRARY_MANGA}
	b._page = "books"
	var vol := {"name": "1"}
	var comic := b._book_of(vol, {"id": 21, "titleName": "Comic", "pages": 9, "files": [{"extension": "cbz", "bytes": 5000}]})
	var epub := b._book_of(vol, {"id": 22, "titleName": "Prose", "files": [{"extension": "epub", "bytes": 700}]})
	var kept := b._book_of(vol, {"id": 23, "titleName": "Kept", "pages": 4, "files": [{"extension": "pdf", "bytes": 900}]})
	b._rows = [comic, epub, kept]

	b._make_list("book")
	_ok(b._list.gap.x > 0.0 and b._list.row_height > int(SpawnMenuSpawnView.SPAWN_TILE.y),
		"tiles/ in a theme with tiles a series' books are a grid of tiles")
	var tile := b._build_tile() as Button
	b.add_child(tile)
	_eq(tile.theme_type_variation, &"Tile", "tiles/ a tile wears the theme's Tile")
	var state := tile.get_node("State") as Label
	var art := tile.get_node("Art") as TextureRect
	var keep := tile.get_node("Keep") as Button
	var del := tile.get_node("Delete") as Button
	var opened: Array = []
	b.book_selected.connect(func(path: String, rtl: bool) -> void: opened.append([path, rtl]))

	# On the server, and its pages can be read from there.
	b._bind_book_tile(tile, 0)
	_eq((tile.get_node("TileName") as Label).text, "Comic", "tiles/ a book's name is under its picture")
	_ok(keep.visible and not del.visible and state.text.is_empty(),
		"tiles/ a book read off the server offers to keep a copy, and wears no download glyph")
	_ok(not host.stood.has(MediaTokens.make(MediaTokens.BOOK, str(comic.path))),
		"tiles/ and no book stands in the tile of one that is not on this device")
	tile.pressed.emit()
	_ok(opened.size() == 1 and KavitaPages.is_remote(str(opened[0][0])) and bool(opened[0][1]),
		"tiles/ pressed, it is read from Kavita, right to left in a Manga library", str(opened))

	# On the server, in a format that has to come down first.
	b._bind_book_tile(tile, 1)
	_eq(state.text, String.chr(MenuIcons.DOWNLOAD), "tiles/ an EPUB on the server wears the download glyph")
	_ok(art.modulate.a < 1.0 and not keep.visible, "tiles/ over a dimmed cover, with no second download button")
	var press := tile.pressed.get_connections()
	_ok(press.size() == 1 and (press[0]["callable"] as Callable).get_method() == &"_enqueue",
		"tiles/ and a press downloads it")

	# Coming down.
	b._active_id = 22
	b._active_pct = 42
	b._bind_book_tile(tile, 1)
	_eq(state.text, "42%", "tiles/ a book coming down says how far")
	_ok(is_equal_approx((tile.get_node("Ring") as ProgressRing).fraction, 0.42), "tiles/ in a ring filled that far")
	_ok(tile.pressed.get_connections().is_empty(), "tiles/ and a press on it does nothing")
	b._active_id = 0

	# A copy on this device: the book itself stands in the tile.
	DirAccess.make_dir_recursive_absolute(str(kept.path).get_base_dir())
	var f := FileAccess.open(str(kept.path), FileAccess.WRITE)
	f.store_string("%PDF-")
	f.close()
	b._bind_book_tile(tile, 2)
	_eq(host.stood.back() if not host.stood.is_empty() else "-", MediaTokens.make(MediaTokens.BOOK, str(kept.path)),
		"tiles/ a downloaded book stands in its tile as a book of the Books tab does")
	_ok(del.visible and not keep.visible and state.text.is_empty() and is_equal_approx(art.modulate.a, 1.0),
		"tiles/ with delete in its corner and nothing over it")
	_ok(not bool(tile.get_meta(&"flies_as_shown", true)),
		"tiles/ a right-to-left book leaves as a copy of what was made, not the one standing")
	opened.clear()
	tile.pressed.emit()
	_ok(opened.size() == 1 and str(opened[0][0]) == str(kept.path), "tiles/ pressed, the copy on the device opens")

	# The pooled tile scrolls onto a book that is not here: nothing stands.
	b._bind_book_tile(tile, 0)
	_eq(host.stood.back(), "", "tiles/ rebound to a book on the server, the standing book leaves")
	_ok(not del.visible and is_equal_approx(art.modulate.a, 1.0), "tiles/ and takes its delete button with it")

	# Delete is two presses, the first only arms it.
	b._bind_book_tile(tile, 2)
	b._on_delete_pressed(kept)
	_ok(FileAccess.file_exists(str(kept.path)), "tiles/ one press on delete removes nothing")
	b._bind_book_tile(tile, 2)
	_eq(del.text, String.chr(MenuIcons.ERROR), "tiles/ and the button says it is armed")
	b._on_delete_pressed(kept)
	_ok(not FileAccess.file_exists(str(kept.path)), "tiles/ the second deletes the copy")
	b._bind_book_tile(tile, 2)
	_ok(keep.visible and not del.visible and host.stood.back() == "",
		"tiles/ and the tile is a book on the server again")

	# A library and a series are the same tile, with nothing laid over it.
	b._rows = [{"id": 1, "name": "Comics"}]
	b._bind_library_tile(tile, 0)
	_eq((tile.get_node("TileName") as Label).text, "Comics", "tiles/ a library is a tile under its name")
	_ok(state.text.is_empty() and not keep.visible and not del.visible, "tiles/ with nothing left on it of the book it showed")
	b._rows = [{"id": 5, "name": "Saga"}]
	b._bind_series_tile(tile, 0)
	_ok((tile.pressed.get_connections()[0]["callable"] as Callable).get_method() == &"_open_series",
		"tiles/ a series' tile opens the series")

	# The header's button: rows in place of tiles, from what the page holds.
	var was_tiles := AppPrefs.book_tiles
	b._page = "books"
	b._books_all = [comic, epub, kept]
	b._make_list("book")
	b._set_tiled(false)
	_ok(b._list.row_height == KavitaBrowser.ROW_HEIGHT and is_zero_approx(b._list.gap.x) and b._list.get_row_count() == 3
		and not AppPrefs.book_tiles, "tiles/ the header's button shows the same books as rows, and that is remembered")
	_eq(b._view_btn.text, String.chr(MenuIcons.VIEW_TILES), "tiles/ and then offers the tiles")
	b._set_tiled(true)
	_ok(b._list.gap.x > 0.0 and b._list.get_row_count() == 3, "tiles/ pressed again, they are tiles")
	AppPrefs.set_book_tiles(was_tiles)
	# The header can be kept somewhere that does not scroll with the list.
	var pinned := VBoxContainer.new()
	add_child(pinned)
	b.pin_head(pinned)
	_ok(b._filter.is_inside_tree() and pinned.is_ancestor_of(b._filter) and not b.is_ancestor_of(b._filter),
		"tiles/ a pinned header is out of the browser, in the box it was given")
	b.free()
	await get_tree().process_frame
	_eq(pinned.get_child_count(), 0, "tiles/ and goes when the browser does")
	pinned.queue_free()

	holder.queue_free()

	# A theme without tiles keeps the rows.
	MenuTheme.use(MenuThemeTokens.CLASSIC_ID)
	var holder2 := ScrollContainer.new()
	add_child(holder2)
	var c := KavitaBrowser.new()
	holder2.add_child(c)
	c._make_list("book")
	_ok(c._list.row_height == KavitaBrowser.ROW_HEIGHT and is_zero_approx(c._list.gap.x),
		"tiles/ in a theme without tiles the books are rows, as they were")
	holder2.queue_free()
	MenuTheme.use(MenuThemeTokens.DEFAULT_ID)
	_restore_file(config_path, saved)


func _cache() -> void:
	var dir := "user://__kavita_cache_test"
	DirAccess.make_dir_recursive_absolute(dir)
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	var write := func(name: String, kb: int) -> String:
		var path := dir.path_join(name)
		var fa := FileAccess.open(path, FileAccess.WRITE)
		var bytes := PackedByteArray()
		bytes.resize(kb * 1024)
		fa.store_buffer(bytes)
		fa.close()
		return path
	var old: String = write.call("1-old.cbz", 400)
	var mid: String = write.call("2-mid.epub", 400)
	var open_book: String = write.call("3-open.pdf", 400)
	var fresh: String = write.call("4-new.cbz", 400)
	write.call("5-partial.cbz.part", 900)
	JsonStore.write_dict(dir.path_join(KavitaCache.USED_FILE), {"1-old.cbz": 100.0, "2-mid.epub": 200.0,
		"3-open.pdf": 50.0, "4-new.cbz": 300.0})
	# 1600 KB of books under a 900 KB budget: the open one and the new one are kept.
	var removed := KavitaCache.evict(dir, 900 * 1024, PackedStringArray([open_book, fresh]))
	_eq(removed, 2, "cache/ two books go to fit the budget")
	_ok(not FileAccess.file_exists(old) and not FileAccess.file_exists(mid), "cache/ the least recently used go first")
	_ok(FileAccess.file_exists(open_book), "cache/ a book open in the room is never removed, however old")
	_ok(FileAccess.file_exists(fresh), "cache/ the book just fetched is kept")
	_ok(FileAccess.file_exists(dir.path_join("5-partial.cbz.part")), "cache/ a partial download is not a book")
	KavitaCache.touch(open_book)
	var used := JsonStore.read_dict(dir.path_join(KavitaCache.USED_FILE))
	_ok(float(used.get("3-open.pdf", 0.0)) > 300.0 and not used.has("1-old.cbz"), "cache/ opening a book marks it used; removed ones leave the record")
	# Covers count against the budget and go before any book (2026-12-06: they
	# were neither counted nor removed). 800 KB of books + 300 KB of covers under
	# 900 KB: the covers alone are enough, so every book stays.
	var covers := dir.path_join(KavitaCache.COVERS_DIR)
	DirAccess.make_dir_recursive_absolute(covers)
	for i in 3:
		var fa := FileAccess.open(covers.path_join("series_%d.img" % i), FileAccess.WRITE)
		var b := PackedByteArray()
		b.resize(100 * 1024)
		fa.store_buffer(b)
		fa.close()
	write.call("covers/series_9.img.part", 500)
	removed = KavitaCache.evict(dir, 900 * 1024, PackedStringArray())
	_eq(removed, 2, "cache/ covers: two covers go to fit, no book")
	_ok(FileAccess.file_exists(open_book) and FileAccess.file_exists(fresh), "cache/ covers go before any book")
	_eq(DirAccess.get_files_at(covers).size(), 2, "cache/ one cover and the partial one are left")
	_ok(FileAccess.file_exists(covers.path_join("series_9.img.part")), "cache/ a cover being fetched is not removed")
	for f: String in DirAccess.get_files_at(covers):
		DirAccess.remove_absolute(covers.path_join(f))
	DirAccess.remove_absolute(covers)
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _stream() -> void:
	_eq(KavitaPages.chapter_of(KavitaPages.path_for(42)), 42, "stream/ a chapter id round trips through its path")
	_ok(not KavitaPages.is_remote("C:/books/a.cbz"), "stream/ a file is not a stream")
	_eq(KavitaPages.chapter_of(KavitaPages.path_for(42, "1234:2026-01-01")), 42, "stream/ and with its revision")
	_eq(KavitaPages.revision_of(KavitaPages.path_for(42, "1234:2026-01-01")), "1234:2026-01-01".md5_text().left(12),
		"stream/ the revision rides in the path")
	var on_a := KavitaPages.new()
	on_a.config.base_url = "http://a.example"
	on_a.chapter_id = 12
	var on_b := KavitaPages.new()
	on_b.config.base_url = "http://b.example"
	on_b.chapter_id = 12
	_ok(on_a.cache_key() != on_b.cache_key(), "stream/ chapter 12 on two servers is two page caches")
	var newer := KavitaPages.new()
	newer.config.base_url = "http://a.example"
	newer.chapter_id = 12
	newer.revision = "changed"
	_ok(on_a.cache_key() != newer.cache_key(), "stream/ and a replaced file is a new one")
	var red := Image.create(20, 30, false, Image.FORMAT_RGBA8)
	red.fill(Color.RED)
	var blue := Image.create(20, 30, false, Image.FORMAT_RGBA8)
	blue.fill(Color.BLUE)
	var pages := [red.save_png_to_buffer(), blue.save_png_to_buffer()]
	var srv := MultiServer.new()
	srv.start(func(head: String) -> String:
		if head.contains("/api/Reader/chapter-info?chapterId=7 "):
			return _reply(200, '{"pages": 2, "fileName": "Batgirl v01.cbr"}')
		if head.contains("/api/Reader/file-dimensions?chapterId=7&"):
			return _reply(200, '[{"width": 400, "height": 600, "pageNumber": 0}]')
		for i in 2:
			if head.contains("/api/Reader/image?chapterId=7&page=%d&" % i):
				return _reply_bytes(200, pages[i])
		return _reply(404, ""))
	# The book reads the real config, which is put back byte for byte after.
	var path := KavitaConfig.config_path()
	var saved: Variant = _snapshot_file(path)
	var cfg := KavitaConfig.new()
	cfg.enabled = true
	cfg.base_url = "http://127.0.0.1:%d" % srv.port
	cfg.auth_key = "SK"
	cfg.save_config()
	var book := (load("res://Scenes/Objects/media/pdf_book.tscn") as PackedScene).instantiate() as PDFBook
	book.freeze = true
	book.pdf_path = KavitaPages.path_for(7)
	add_child(book)
	var ok := await _wait_until(func() -> bool: return book._page_count > 0, 8.0)
	_ok(ok and book._page_count == 2, "stream/ the book opens with Kavita's page count", "pages %d" % book._page_count)
	_ok(absf(book._page_width / book._page_height - 400.0 / 600.0) < 1e-3, "stream/ and the first page's shape")
	book._get_page_texture(1)
	var landed := await _wait_until(func() -> bool:
		var t := book._texture_cache.get(1) as ImageTexture
		return t != null, 8.0)
	_ok(landed and (book._texture_cache[1] as ImageTexture).get_image().get_pixel(1, 1).is_equal_approx(Color.BLUE),
		"stream/ a page is fetched, decoded and shown")
	var cached := FileAccess.file_exists(book._cache_dir + "page_001.png") or FileAccess.file_exists(book._cache_dir + "page_001.etc2")
	_ok(cached, "stream/ and kept in the page cache for next time")
	_ok(book._cache_dir.begins_with("user://pdf_cache/" + book._remote.cache_key()),
		"stream/ under the server's and version's name, not the chapter id's", book._cache_dir)
	var cache_dir := book._cache_dir
	book.queue_free()
	srv.stop()
	_restore_file(path, saved)
	_remove_cache_dir(cache_dir)


## A username and password are sent once to /api/Account/login, and only the Auth
## Key Kavita answers with is kept; the password is written nowhere.
func _sign_in() -> void:
	var srv := MultiServer.new()
	srv.start(func(head: String) -> String:
		if head.begins_with("POST /api/Account/login ") and head.contains("Content-Type: application/json"):
			return _reply(200, '{"username":"ryan","apiKey":"SIGNED1","token":"jwt"}')
		return _reply(404, ""))
	var cfg := KavitaConfig.new()
	cfg.enabled = true
	cfg.base_url = "http://127.0.0.1:%d" % srv.port
	var res: Dictionary = await KavitaClient.sign_in(self, cfg, "ryan", "hunter2")
	srv.stop()
	_ok(res.ok and cfg.auth_key == "SIGNED1" and cfg.username == "ryan", "signin/ the account's Auth Key is what is kept", str(res))
	_ok(srv.heads.size() == 1, "signin/ one request, no retry")

	var path := KavitaConfig.config_path()
	var saved: Variant = _snapshot_file(path)
	cfg.auth_mode = KavitaConfig.AUTH_PASSWORD
	cfg.save_config()
	var text := FileAccess.get_file_as_string(path)
	var back := KavitaConfig.new()
	back.load_config()
	_restore_file(path, saved)
	_ok(not text.contains("hunter2") and not text.contains("password"), "signin/ the password is written nowhere")
	_ok(back.auth_mode == KavitaConfig.AUTH_PASSWORD and back.username == "ryan" and back.auth_key == "SIGNED1",
		"signin/ the way in, the username and the key come back")

	# A refusal (Kavita locks an account after a few) is said once and changes nothing.
	srv = MultiServer.new()
	srv.start(func(_head: String) -> String: return _reply(401, ""))
	cfg.base_url = "http://127.0.0.1:%d" % srv.port
	res = await KavitaClient.sign_in(self, cfg, "ryan", "wrong")
	srv.stop()
	_ok(not res.ok and str(res.error).contains("refused") and cfg.auth_key == "SIGNED1" and srv.heads.size() == 1,
		"signin/ a refused password says so, is not retried, and keeps the key", str(res))
	res = await KavitaClient.sign_in(self, cfg, "ryan", "")
	_ok(not res.ok, "signin/ no password, no request")


## The cover cache keeps its fetches when the Books tab takes the list out and puts
## it back (every rebuild), and lets go of them only when freed.
func _art() -> void:
	var cfg := KavitaConfig.new()
	cfg.base_url = "http://127.0.0.1:9"
	cfg.auth_key = "AK"
	var holder := Node.new()
	add_child(holder)
	var art := KavitaArtCache.new()
	art.setup(cfg)
	holder.add_child(art)
	var part := "user://__kavita_art_test.img.part"
	var f := FileAccess.open(part, FileAccess.WRITE)
	f.store_string("half a cover")
	f.close()
	var http := HTTPRequest.new()
	http.download_file = part
	art.add_child(http)
	art._active["k"] = http
	holder.remove_child(art)
	holder.add_child(art)
	_ok(art._active.has("k") and is_instance_valid(http), "art/ a tab rebuild keeps the covers in flight")
	art.free()
	_ok(not FileAccess.file_exists(part), "art/ freed, a cover in flight leaves no .part behind")
	DirAccess.remove_absolute(part)
	holder.free()

	# A library's series arrive as raw JSON, where 12 parses as 12.0: its cover is
	# still asked for and kept as series 12 (it was seriesId=12.0, series_12.0).
	var ids := KavitaArtCache.new()
	ids.setup(cfg)
	var parsed: Variant = (JSON.parse_string('{"id": 12}') as Dictionary).id
	_ok(parsed is float, "art/ (JSON parses a series id as a float)")
	_eq(KavitaArtCache.id_text(parsed), "12", "art/ a whole float id is written as its int")
	_ok(ids._url_for("series", parsed).contains("seriesId=12&"), "art/ its cover URL asks for the int", ids._url_for("series", parsed))
	_eq(ids._disk_path("series", parsed, "r"), ids._disk_path("series", 12, "r"), "art/ and its cover is the one kept for the int")
	_eq(ids._key("series", parsed), ids._key("series", 12), "art/ one cover in memory, not two")
	_ok(MediaBrowser._same(parsed, 12) and not MediaBrowser._same(12.5, 12) and MediaBrowser._same("B1", "B1"),
		"art/ and the browser takes the two for one book")
	ids.free()



## A cover that did not arrive (a busy server) is asked for again; one the
## server does not have is not.
func _art_retry() -> void:
	var img := Image.create(4, 6, false, Image.FORMAT_RGB8)
	img.fill(Color.RED)
	var png := img.save_png_to_buffer()
	var srv := MultiServer.new()
	var seen := {"cover": 0}
	_ok(srv.start(func(head: String) -> String:
		if head.contains("chapterId=404"):
			return _reply(404, "")
		seen.cover += 1
		return _reply(503, "") if int(seen.cover) == 1 else _reply_bytes(200, png)), "art/ fake server listens")
	var cfg := KavitaConfig.new()
	cfg.base_url = "http://127.0.0.1:%d" % srv.port
	cfg.auth_key = "retry-%d" % Time.get_ticks_usec()
	var art := KavitaArtCache.new()
	art.setup(cfg)
	art.retry_delay = 0.05
	add_child(art)
	var got: Array = []
	art.art_ready.connect(func(_kind: String, id: int, _tex: Texture2D) -> void: got.append(id))
	_ok(art.get_or_request("chapter", 7) == null, "art/ a cover not fetched yet is null")
	art.get_or_request("chapter", 404)
	for i in 600:
		if got.has(7) and art._dead.size() == 1:
			break
		await get_tree().process_frame
	_ok(got.has(7) and art.get_or_request("chapter", 7) != null,
		"art/ a cover the server was too busy for is asked for again, and arrives", "asked %d time(s)" % int(seen.cover))
	_ok(art._dead.size() == 1 and is_inf(float(art._dead.values()[0])) and art._retries.is_empty(),
		"art/ a cover the server does not have is not asked for again", str(art._dead))
	# Asked for in the order a list scrolled past them: the newest go first.
	for id in range(100, 100 + KavitaArtCache.MAX_WAITING + 5):
		art.get_or_request("chapter", id)
	_ok(art._queue.size() == KavitaArtCache.MAX_WAITING and int(art._queue.back().id) == 100 + KavitaArtCache.MAX_WAITING + 4
		and int(art._queue.front().id) == 105, "art/ the covers waiting are the last asked for, the oldest dropped")
	art._queue.clear()
	srv.stop()
	DirAccess.remove_absolute(art._disk_path("chapter", 7, ""))
	DirAccess.remove_absolute(art._disk_path("chapter", 7, "").get_base_dir())
	DirAccess.remove_absolute(art._disk_path("chapter", 7, "").get_base_dir().get_base_dir())
	art.free()
	_eq(KavitaClient.hush("/api/Reader/image?chapterId=1&apiKey=SECRET&page=0"), "/api/Reader/image?chapterId=1&apiKey=…&page=0",
		"client/ the Auth Key in a call's query is left out of the log")


static func _reply_bytes(code: int, body: PackedByteArray) -> String:
	# Raw bytes as a Latin-1 string, so _serve's to_utf8_buffer() is not used for these.
	return "BYTES:%d:%s" % [code, Marshalls.raw_to_base64(body)]


static func _reply(code: int, body: String) -> String:
	var text: String = {200: "OK", 401: "Unauthorized", 403: "Forbidden"}.get(code, "X")
	return "HTTP/1.1 %d %s\r\nContent-Type: application/json\r\nContent-Length: %d\r\nConnection: close\r\n\r\n%s" % [
		code, text, body.to_utf8_buffer().size(), body]


## Answers every connection from `answer(request_head) -> raw reply`, one request
## per connection, on its own thread. `heads` holds each request's head, in order;
## read it after stop().
class MultiServer extends RefCounted:
	var port := 0
	var heads: Array[String] = []
	## The body of each request (parallel to `heads`; "" for a GET).
	var bodies: Array[String] = []
	var _server := TCPServer.new()
	var _thread := Thread.new()
	var _stop := false

	func start(answer: Callable) -> bool:
		# From a random place in a wide range: suites run in parallel, and with every server counting up from one
		# port, a port a suite let go (to test a server that is gone) was taken at once by another suite's server,
		# which then answered it (jellyfin_tests' failed download came back ok; progress_sync_tests counted
		# another suite's requests).
		var from := 20000 + randi() % 40000
		for p in range(from, from + 200):
			if _server.listen(p, "127.0.0.1") == OK:
				port = p
				break
		if port == 0:
			return false
		_thread.start(_serve.bind(answer))
		return true

	func stop() -> void:
		_stop = true
		if _thread.is_started():
			_thread.wait_to_finish()
		_server.stop()

	func _serve(answer: Callable) -> void:
		while not _stop:
			if not _server.is_connection_available():
				OS.delay_msec(5)
				continue
			var peer := _server.take_connection()
			var got := PackedByteArray()
			var give_up := Time.get_ticks_msec() + 3000
			while Time.get_ticks_msec() < give_up and not _stop:
				peer.poll()
				var n := peer.get_available_bytes()
				if n > 0:
					got.append_array(peer.get_data(n)[1])
					if got.get_string_from_utf8().contains("\r\n\r\n"):
						break
				else:
					OS.delay_msec(2)
			var head := got.get_string_from_utf8().get_slice("\r\n\r\n", 0)
			# A POST/PATCH's body may arrive after the head: read as many bytes as it says.
			var body_bytes := got.slice(head.to_utf8_buffer().size() + 4) if got.size() > head.to_utf8_buffer().size() + 4 else PackedByteArray()
			var want := 0
			for line: String in head.split("\r\n"):
				if line.to_lower().begins_with("content-length:"):
					want = line.get_slice(":", 1).strip_edges().to_int()
			give_up = Time.get_ticks_msec() + 1000
			while body_bytes.size() < want and Time.get_ticks_msec() < give_up and not _stop:
				peer.poll()
				var more := peer.get_available_bytes()
				if more > 0:
					body_bytes.append_array(peer.get_data(more)[1])
				else:
					OS.delay_msec(2)
			bodies.append(body_bytes.get_string_from_utf8())
			heads.append(head)
			var reply := answer.call(head) as String
			if reply.begins_with("BYTES:"):
				var body := Marshalls.base64_to_raw(reply.get_slice(":", 2))
				var code := int(reply.get_slice(":", 1))
				peer.put_data(("HTTP/1.1 %d OK\r\nContent-Type: image/png\r\nContent-Length: %d\r\nConnection: close\r\n\r\n"
					% [code, body.size()]).to_utf8_buffer())
				peer.put_data(body)
			else:
				peer.put_data(reply.to_utf8_buffer())
			OS.delay_msec(20)
			peer.disconnect_from_host()


## A book's page cache, and nothing else. A book that had not loaded yet has no
## `_cache_dir` (""), and get_files_at("") lists the WORKING directory: the project
## folder, whose project.godot, export presets and action map a cleanup without this
## deleted (seen in progress_sync_tests, which had the same loop).
func _remove_cache_dir(dir: String) -> void:
	if not dir.begins_with("user://pdf_cache/") or dir.length() <= "user://pdf_cache/".length():
		print("[kavita_tests] not removing '%s': not a book's page cache" % dir)
		return
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
