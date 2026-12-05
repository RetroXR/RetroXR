extends Node
## A REAL Kavita server through RetroXR's own client (needs the network): the
## connection test, the libraries, a library's series, a series' books, a page of
## a comic or PDF read as a stream, and an EPUB downloaded and laid out.
##
## The server and key come from the environment and are never saved or printed:
##   KAVITA_URL=http://host:5000 KAVITA_KEY=<auth key> godot --path RetroXR \
##     res://DevTools/net/kavita_live_probe.tscn
## The config stays in memory (KavitaConfig is never saved), downloads go to
## user://__kavita_live/ and are deleted at the end.

const OUT := "user://__kavita_live"
const PACKAGE := preload("res://Scripts/Data/epub/epub_package.gd")

var _cfg := KavitaConfig.new()
var _failed := 0


func _ready() -> void:
	get_tree().create_timer(300.0).timeout.connect(func() -> void:
		print("[kprobe] TIMEOUT")
		get_tree().quit(2))
	_cfg.enabled = true
	_cfg.base_url = KavitaConfig.normalize_url(OS.get_environment("KAVITA_URL"))
	_cfg.auth_key = OS.get_environment("KAVITA_KEY").strip_edges()
	if _cfg.base_url.is_empty() or _cfg.auth_key.is_empty():
		print("[kprobe] set KAVITA_URL and KAVITA_KEY")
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
	print("[kprobe] DONE, %d failed" % _failed)
	get_tree().quit(1 if _failed else 0)


func _check(ok: bool, what: String, detail := "") -> void:
	if not ok:
		_failed += 1
	print("[kprobe] %s  %s%s" % ["PASS" if ok else "FAIL", what, ("  -- " + detail) if detail else ""])


func _run() -> void:
	var t := await KavitaClient.test_connection(self, _cfg)
	_check(t.ok, "connection test", str(t.summary))
	if not t.ok:
		return
	var libs: Dictionary = await KavitaClient.request_json(self, _cfg, "/api/Library/libraries")
	_check(libs.ok and libs.data is Array, "libraries listed")
	var books: Array[Dictionary] = []
	for lib: Dictionary in libs.data:
		print("[kprobe] library %d '%s' type %d" % [int(lib.id), lib.name, int(lib.get("type", -1))])
		var filter := {"statements": [{"field": 19, "comparison": 0, "value": str(int(lib.id))}], "combination": 0}
		var series: Dictionary = await KavitaClient.request_json(self, _cfg,
			"/api/Series/all-v2?pageNumber=1&pageSize=20", HTTPClient.METHOD_POST, filter)
		_check(series.ok and series.data is Array, "series of '%s'" % lib.name,
			"%d series" % (series.data as Array).size() if series.data is Array else str(series))
		if not (series.data is Array):
			continue
		for s: Dictionary in (series.data as Array).slice(0, 6):
			var vols: Dictionary = await KavitaClient.request_json(self, _cfg, "/api/Series/volumes?seriesId=%d" % int(s.id))
			if not (vols.data is Array):
				continue
			for v: Dictionary in vols.data:
				for c: Dictionary in v.get("chapters", []):
					var files: Array = c.get("files", [])
					if files.is_empty():
						continue
					var ext := str((files[0] as Dictionary).get("extension", "")).trim_prefix(".").to_lower()
					books.append({"id": int(c.id), "ext": ext, "series": str(s.name), "pages": int(c.get("pages", 0)),
						"bytes": int((files[0] as Dictionary).get("bytes", 0))})
	var kinds := {}
	for b in books:
		kinds[b.ext] = int(kinds.get(b.ext, 0)) + 1
	print("[kprobe] books seen by format: %s" % str(kinds))
	await _stream_one(books, ["cbz", "cbr", "cb7", "zip", "rar"])
	await _stream_one(books, ["pdf"])
	await _comic_one(books)
	await _epub_one(books)


## A comic or PDF page through KavitaPages, as a streamed book asks for it.
func _stream_one(books: Array[Dictionary], exts: Array) -> void:
	for b in books:
		if not b.ext in exts:
			continue
		var pages := KavitaPages.new()
		pages.config = _cfg
		pages.chapter_id = int(b.id)
		pages.is_pdf = b.ext == "pdf"
		var info: Dictionary = await KavitaClient.request_json(self, _cfg, "/api/Reader/chapter-info?chapterId=%d" % b.id)
		_check(info.ok and int((info.data as Dictionary).get("pages", 0)) > 0, "chapter-info of %s (%s)" % [b.series, b.ext])
		var to := OUT.path_join("page.img")
		var res: Dictionary = await pages.fetch_page(self, 0, to)
		var bytes := FileAccess.get_file_as_bytes(to)
		var img := KavitaPages.decode(bytes)
		_check(res.ok and img != null, "first page streamed and decoded",
			"%s, %d bytes, %s" % [KavitaClient.image_extension(bytes), bytes.size(), "%dx%d" % [img.get_width(), img.get_height()] if img else "no image"])
		return
	print("[kprobe] no %s among the books seen: stream not tried" % str(exts))


## The smallest CBR saved as a CBZ from Kavita's page images, as a download does.
func _comic_one(books: Array[Dictionary]) -> void:
	var best: Dictionary = {}
	for b in books:
		if b.ext == "cbr" and int(b.pages) > 0 and (best.is_empty() or int(b.pages) < int(best.pages)):
			best = b
	if best.is_empty():
		print("[kprobe] no CBR among the books seen: CBR to CBZ not tried")
		return
	var path := OUT.path_join("comic.cbz")
	var t0 := Time.get_ticks_msec()
	var res: Dictionary = await KavitaClient.fetch_comic_as_cbz(self, _cfg, int(best.id), int(best.pages), path)
	var zip := ZIPReader.new()
	var n := zip.get_files().size() if zip.open(path) == OK else -1
	zip.close()
	_check(res.ok and n == int(best.pages) - int(res.get("skipped", 0)), "CBR saved as a CBZ (%s, %d pages)" % [best.series, int(best.pages)],
		"%d entries, %d left out, %d ms" % [n, int(res.get("skipped", 0)), Time.get_ticks_msec() - t0])


## An EPUB downloaded as the browser does, opened and every chapter converted.
func _epub_one(books: Array[Dictionary]) -> void:
	for b in books:
		if b.ext != "epub" or int(b.bytes) > 60 * 1024 * 1024:
			continue
		var path := OUT.path_join("book.epub")
		var res: Dictionary = await KavitaClient.download(self, _cfg, "/api/Download/chapter?chapterId=%d" % b.id, path)
		_check(res.ok and FileAccess.file_exists(path), "EPUB downloaded (%s, %d KB)" % [b.series, int(b.bytes) / 1024], str(res.get("error", "")))
		if not res.ok:
			return
		var epub = PACKAGE.new()
		_check(epub.open(path), "EPUB opened", "'%s', %d chapters, error '%s'" % [epub.title, epub.spine.size(), epub.error])
		var raw_entities := 0
		var headings := 0
		var chars := 0
		var re := RegEx.create_from_string("&[A-Za-z]+;")
		for i in epub.spine.size():
			var text: String = epub.chapter_text(i)
			chars += text.length()
			raw_entities += re.search_all(text).size()
			headings += text.count("[font_size=")
		_check(raw_entities == 0, "no raw named entities left in the text", "%d left, %d chars, %d headings" % [raw_entities, chars, headings])
		var first_text := ""
		for i in epub.spine.size():
			first_text = epub.chapter_text(i).strip_edges()
			if first_text.length() > 200:
				break
		print("[kprobe] a chapter begins: %s" % first_text.left(300).replace("\n", " / "))
		return
	print("[kprobe] no EPUB among the books seen: EPUB not tried")
