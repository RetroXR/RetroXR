extends Node
## A REAL Komga server through RetroXR's own client (needs the network): the
## connection test, a refused key, the libraries, a library's series, a series'
## books, a CBZ and a PDF streamed page by page through KomgaPages (the page's
## shape measured when Komga lists none), a book Komga has not analysed, a CBZ
## downloaded, and a cover.
##
## The server and key come from the environment and are never saved or printed:
##   KOMGA_URL=http://host:25600 KOMGA_KEY=<api key> godot --path RetroXR \
##     res://DevTools/net/komga_live_probe.tscn
## Only reads, unless KOMGA_USER and KOMGA_PASS are also set: then the sign-in
## leg MAKES an API key named RetroXR on the server (revoke it in Komga after).
## The config stays in memory: KomgaConfig is never saved, and the pages are handed
## it (`config_given`) rather than reading the player's saved one.

const OUT := "user://__komga_live"

var _cfg := KomgaConfig.new()
var _failed := 0


func _ready() -> void:
	get_tree().create_timer(300.0).timeout.connect(func() -> void:
		print("[kgprobe] TIMEOUT")
		get_tree().quit(2))
	_cfg.enabled = true
	_cfg.base_url = KomgaConfig.normalize_url(OS.get_environment("KOMGA_URL"))
	_cfg.auth_key = OS.get_environment("KOMGA_KEY").strip_edges()
	if _cfg.base_url.is_empty() or _cfg.auth_key.is_empty():
		print("[kgprobe] set KOMGA_URL and KOMGA_KEY")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(OUT)
	# After the boot's warm: a request sent during it times out at once (kavita_tests).
	for i in 1200:
		if ModelWarmer.is_warmed():
			break
		await get_tree().process_frame
	await _run()
	for f: String in DirAccess.get_files_at(OUT):
		DirAccess.remove_absolute(OUT.path_join(f))
	DirAccess.remove_absolute(OUT)
	print("[kgprobe] DONE, %d failed" % _failed)
	get_tree().quit(1 if _failed else 0)


func _check(ok: bool, what: String, detail := "") -> void:
	if not ok:
		_failed += 1
	print("[kgprobe] %s  %s%s" % ["PASS" if ok else "FAIL", what, ("  -- " + detail) if detail else ""])


func _run() -> void:
	var t := await KomgaClient.test_connection(self, _cfg)
	_check(t.ok, "connection test", str(t.summary))
	if not t.ok:
		return
	# The control: a wrong key must be refused, or "connected" above says nothing.
	var wrong := KomgaConfig.new()
	wrong.base_url = _cfg.base_url
	wrong.auth_key = "not-a-key-" + _cfg.auth_key.left(6)
	var refused := await KomgaClient.test_connection(self, wrong)
	_check(not refused.ok, "a wrong key is refused", str(refused.summary))

	var libs: Dictionary = await KomgaClient.request_json(self, _cfg, "/api/v1/libraries")
	var libraries := KomgaClient.libraries_of(libs.data)
	_check(libs.ok and not libraries.is_empty(), "libraries listed", "%d" % libraries.size())
	var books: Array[Dictionary] = []
	for lib: Dictionary in libraries:
		print("[kgprobe] library %s '%s'" % [lib.id, lib.name])
		var series: Dictionary = await KomgaClient.request_json(self, _cfg,
			"/api/v1/series?library_id=%s&sort=metadata.titleSort,asc&page=0&size=40" % str(lib.id).uri_encode())
		_check(series.ok and series.data is Dictionary and (series.data as Dictionary).get("content") is Array,
			"series of '%s'" % lib.name, "%d of %d" % [((series.data as Dictionary).get("content", []) as Array).size(),
			int((series.data as Dictionary).get("totalElements", 0))] if series.ok else str(series.get("error")))
		if not series.ok:
			continue
		for raw: Dictionary in (series.data as Dictionary).get("content", []):
			var res: Dictionary = await KomgaClient.request_json(self, _cfg,
				"/api/v1/series/%s/books?size=3" % str(raw.id).uri_encode())
			if not res.ok:
				continue
			for b: Dictionary in (res.data as Dictionary).get("content", []):
				var media: Dictionary = b.get("media", {})
				books.append({"id": str(b.id), "series_id": str(raw.id), "name": str(b.name),
					"profile": str(media.get("mediaProfile", "")), "type": str(media.get("mediaType", "")),
					"status": str(media.get("status", "")), "pages": int(media.get("pagesCount", 0)),
					"bytes": int(b.get("sizeBytes", 0))})
	var kinds := {}
	for b in books:
		var k := "%s/%s" % [b.profile, b.status]
		kinds[k] = int(kinds.get(k, 0)) + 1
	print("[kgprobe] books seen by profile/status: %s" % str(kinds))

	await _stream_one(books, "DIVINA")
	await _stream_one(books, "PDF")
	await _unscanned_one()
	await _download_one(books)
	await _cover_one(books)
	await _sign_in()


## A READY book of `profile` through KomgaPages, as a streamed book asks for it.
func _stream_one(books: Array[Dictionary], profile: String) -> void:
	for b in books:
		if b.profile != profile or b.status != "READY" or int(b.pages) <= 0:
			continue
		var pages := KomgaPages.new()
		_give(pages)
		var why := await pages.open(self, KomgaPages.path_for(str(b.id), "probe"))
		_check(why.is_empty() and pages.page_total == int(b.pages), "%s book opens as a stream (%s)" % [profile, b.name],
			"%d pages of %d, shape %dx%d, why '%s'" % [pages.page_total, int(b.pages), pages.page_size.x, pages.page_size.y, why])
		var to := OUT.path_join("page.img")
		var res: Dictionary = await pages.fetch_page(self, 0, to)
		var bytes := FileAccess.get_file_as_bytes(to)
		var img := KavitaClient.decode_image(bytes)
		_check(res.ok and img != null, "%s: page 1 is an image the reader draws" % profile,
			"%s, %d bytes, %s" % [KavitaClient.image_extension(bytes), bytes.size(), "%dx%d" % [img.get_width(), img.get_height()] if img else "no image"])
		if img != null:
			_check(img.get_size() == pages.page_size, "%s: the shape taken for the book is page 1's" % profile)
		var later: Dictionary = await pages.fetch_page(self, mini(2, pages.page_total - 1), OUT.path_join("page2.img"))
		_check(later.ok and KavitaClient.image_extension(FileAccess.get_file_as_bytes(OUT.path_join("page2.img"))) != "",
			"%s: a later page is an image too" % profile)
		return
	print("[kgprobe] no READY %s book among those seen: stream not tried" % profile)


## A book Komga has not analysed answers 404 to /pages: KomgaPages must say why.
## Found by asking for books whose media is OUTDATED, not among those listed above.
func _unscanned_one() -> void:
	var res: Dictionary = await KomgaClient.request_json(self, _cfg, "/api/v1/books?media_status=OUTDATED&size=1")
	var found: Array = (res.data as Dictionary).get("content", []) if res.ok and res.data is Dictionary else []
	if found.is_empty():
		print("[kgprobe] no OUTDATED book on the server: the unanalysed case is not tried")
		return
	var b: Dictionary = found[0]
	var pages := KomgaPages.new()
	_give(pages)
	var why := await pages.open(self, KomgaPages.path_for(str(b.id)))
	_check(why.contains("analysed"), "an OUTDATED book says Komga has not analysed it (%s)" % str(b.name), why)


## The smallest CBZ (up to 60 MB) downloaded as the browser does: a ZIP of its pages.
func _download_one(books: Array[Dictionary]) -> void:
	var best: Dictionary = {}
	for b in books:
		if b.profile == "DIVINA" and b.type == "application/zip" and b.status == "READY" and int(b.bytes) < 60 * 1024 * 1024 \
				and (best.is_empty() or int(b.bytes) < int(best.bytes)):
			best = b
	if best.is_empty():
		print("[kgprobe] no small CBZ among the books seen: download not tried")
		return
	var path := OUT.path_join("book.cbz")
	var t0 := Time.get_ticks_msec()
	var res: Dictionary = await KomgaClient.download(self, _cfg, "/api/v1/books/%s/file" % str(best.id).uri_encode(), path)
	var zip := ZIPReader.new()
	var n := zip.get_files().size() if zip.open(path) == OK else -1
	zip.close()
	_check(res.ok and n >= int(best.pages), "CBZ downloaded and opens as a ZIP (%s, %d KB)" % [best.name, int(best.bytes) / 1024],
		"%d entries for %d pages, %d ms" % [n, int(best.pages), Time.get_ticks_msec() - t0])


## A series' and a book's cover through KomgaArtCache's own URLs and headers.
func _cover_one(books: Array[Dictionary]) -> void:
	if books.is_empty():
		return
	var art := KomgaArtCache.new()
	add_child(art)
	art.setup(_cfg)
	for pair: Array in [["series", books[0].series_id], ["chapter", books[0].id]]:
		var to := OUT.path_join("cover_%s.img" % pair[0])
		var res: Dictionary = await KomgaClient.download(self, _cfg, art._url_for(pair[0], pair[1]).trim_prefix(_cfg.base_url), to)
		var img := KavitaClient.decode_image(FileAccess.get_file_as_bytes(to))
		_check(res.ok and img != null, "%s cover fetched and decoded" % pair[0], str(res.get("error", "")))
	art.queue_free()


## The sign-in leg, only when asked: it MAKES a key on the server.
func _sign_in() -> void:
	var user := OS.get_environment("KOMGA_USER")
	var password := OS.get_environment("KOMGA_PASS")
	if user.is_empty() or password.is_empty():
		print("[kgprobe] KOMGA_USER / KOMGA_PASS not set: the sign-in leg (it makes a key) is not tried")
		return
	var fresh := KomgaConfig.new()
	fresh.base_url = _cfg.base_url
	var res := await KomgaClient.sign_in(self, fresh, user, password)
	_check(res.ok and not fresh.auth_key.is_empty(), "signed in and a key was made", str(res.get("error", "")))
	if res.ok:
		var t := await KomgaClient.test_connection(self, fresh)
		_check(t.ok, "the key it made works", str(t.summary))
		print("[kgprobe] a key named %s was created on the server: revoke it in Komga" % KomgaClient.KEY_COMMENT)


## The pages read this probe's config, not the player's saved one.
func _give(pages: KomgaPages) -> void:
	pages.config = _cfg
	pages.config_given = true
