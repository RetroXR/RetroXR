## Komga on the Books tab: the pages MediaBrowser lays out, read from Komga.
## The connection (server and API key) is OPTIONS > Connectors > Komga's.
##
## Komga's shape is flatter than Kavita's: libraries hold series and series hold
## books, with no volumes between. A CBZ or a PDF opens straight off the server
## when it is pressed (KomgaPages, nothing downloaded) and its download button
## keeps a copy under OPTIONS > Connectors > Komga's budget (KavitaCache, in Komga's own
## folder). An EPUB has no page images on Komga: it is downloaded, then opened.
## Which way a book reads is the series' own setting (RIGHT_TO_LEFT).
##
## Komga only serves pages of a book it has ANALYSED (media status READY): a
## book it has not (OUTDATED, UNKNOWN, ERROR, UNSUPPORTED) answers 404 to
## /pages, so it is left out of the list and said, with the way to fix it. A
## READY RAR comic is read off the server but not downloadable: Komga has the
## page images and no ZIP of them, and nothing here packs one (Kavita's does).
class_name KomgaBrowser
extends MediaBrowser


## Series and books asked for a page at a time, the list filling as each lands.
const PAGE_SIZE := 100
const READING_RIGHT_TO_LEFT := "RIGHT_TO_LEFT"
## Komga's media profiles: pages as images (CBZ, RAR, PDF) or a document.
const PROFILE_DIVINA := "DIVINA"
const PROFILE_PDF := "PDF"
const PROFILE_EPUB := "EPUB"
## What a book needs from Komga before its pages can be asked for.
const STATUS_READY := "READY"


# ── MediaBrowser's hooks ─────────────────────────────────────────────────────

func _server_name() -> String:
	return "Komga"


func _key_name() -> String:
	return "API key"


func _make_config():
	return KomgaConfig.new()


func _make_art() -> KavitaArtCache:
	return KomgaArtCache.new()


func _mark() -> Texture2D:
	return MenuIcons.komga_mark()


func _cache_root() -> String:
	return KomgaConfig.CACHE_ROOT


func _series_revision(series: Dictionary) -> String:
	return str(series.get("fileLastModified", ""))


func _stream_path(book: Dictionary) -> String:
	return KomgaPages.path_for(str(book.id), str(book.revision))


func _download(book: Dictionary) -> Dictionary:
	return await KomgaClient.download(self, _config, "/api/v1/books/%s/file" % str(book.id).uri_encode(),
		str(book.path), _on_progress.bind(book, false))


func _describe_error(res: Dictionary) -> String:
	return KomgaClient.describe_error(res)


# ── Pages ────────────────────────────────────────────────────────────────────

func _show_home() -> void:
	_set_page("home", "Komga")
	if not _libraries.is_empty():
		_build_tiles()
		return
	var token := _load_token
	_say("Loading libraries…")
	var res: Dictionary = await KomgaClient.request_json(self, _config, "/api/v1/libraries")
	if token != _load_token:
		return
	if not res.ok or not (res.data is Array):
		_say("Could not load libraries: %s." % KomgaClient.describe_error(res))
		return
	_libraries = KomgaClient.libraries_of(res.data)
	_log("%d librar%s" % [_libraries.size(), "y" if _libraries.size() == 1 else "ies"])
	_build_tiles()


## Every series whose name matches, across the libraries this key can see.
func _show_search(query: String) -> void:
	var q := query.strip_edges()
	if q.is_empty():
		return
	_last_query = q
	_set_page("search", "Search: %s" % q)
	_make_list("series")
	_series_all.clear()
	var token := _load_token
	_say("Searching…")
	var ok := await _load_series("/api/v1/series?search=%s&sort=metadata.titleSort,asc" % q.uri_encode(), token)
	if token != _load_token or not ok:
		return
	_log("search '%s': %d series" % [q, _series_all.size()])
	_say("" if not _series_all.is_empty() else "Nothing on Komga matches.")


func _library_by_id(id: String) -> Dictionary:
	for library: Dictionary in _libraries:
		if _same(library.get("id", ""), id):
			return library
	return {}


func _open_library(library: Dictionary) -> void:
	_library = library
	_set_page("series", str(library.get("name", "Library")))
	_make_list("series")
	_series_all.clear()
	var token := _load_token
	_say("Loading series…")
	var ok := await _load_series("/api/v1/series?library_id=%s&sort=metadata.titleSort,asc"
		% str(library.get("id", "")).uri_encode(), token)
	if token != _load_token or not ok:
		return
	_log("%s: %d series" % [_title.text, _series_all.size()])
	_say("" if not _series_all.is_empty() else "No series in this library.")


## `endpoint` (with its query) a page at a time into `_series_all`, the list
## filling as each lands: a large library is thousands of series. False when a
## page failed (it said why) or the page was left meanwhile.
func _load_series(endpoint: String, token: int) -> bool:
	var page := 0
	while true:
		var res: Dictionary = await KomgaClient.request_json(self, _config,
			"%s&page=%d&size=%d" % [endpoint, page, PAGE_SIZE])
		if token != _load_token:
			return false
		if not res.ok or not (res.data is Dictionary):
			_say("Could not load series: %s." % KomgaClient.describe_error(res))
			return false
		var data: Dictionary = res.data
		for raw: Variant in data.get("content", []):
			if raw is Dictionary:
				_series_all.append(_series_of(raw as Dictionary))
		_apply_filter()
		if bool(data.get("last", true)):
			return true
		page += 1
	return true


## A series as the pages and tiles read it: id, name, libraryId, a cover revision
## and the way it reads. Komga names a series by its folder; its metadata title
## is the one the book says (a ComicInfo's), so that wins when there is one.
static func _series_of(raw: Dictionary) -> Dictionary:
	var metadata: Dictionary = raw.get("metadata", {}) if raw.get("metadata", {}) is Dictionary else {}
	var title := str(metadata.get("title", "")).strip_edges()
	return {
		"id": str(raw.get("id", "")),
		"name": title if not title.is_empty() else str(raw.get("name", "Series")),
		"libraryId": str(raw.get("libraryId", "")),
		"fileLastModified": str(raw.get("fileLastModified", "")),
		"readingDirection": str(metadata.get("readingDirection", "")),
	}


func _open_series(series: Dictionary) -> void:
	_books_from_search = _page == "search"
	if series.has("libraryId"):
		var library := _library_by_id(str(series["libraryId"]))
		if not library.is_empty():
			_library = library
	_series = series
	_set_page("books", str(series.get("name", "Series")))
	_make_list("book")
	_books_all.clear()
	var token := _load_token
	_say("Loading books…")
	var skipped := 0
	var unscanned := 0
	var page := 0
	while true:
		var res: Dictionary = await KomgaClient.request_json(self, _config,
			"/api/v1/series/%s/books?sort=metadata.numberSort,asc&page=%d&size=%d"
			% [str(series.get("id", "")).uri_encode(), page, PAGE_SIZE])
		if token != _load_token:
			return
		if not res.ok or not (res.data is Dictionary):
			_say("Could not load books: %s." % KomgaClient.describe_error(res))
			return
		var data: Dictionary = res.data
		for raw: Variant in data.get("content", []):
			if not (raw is Dictionary):
				continue
			var media: Dictionary = (raw as Dictionary).get("media", {}) if (raw as Dictionary).get("media", {}) is Dictionary else {}
			if str(media.get("status", "")) != STATUS_READY:
				unscanned += 1
				continue
			var book := _book_of(raw as Dictionary, series)
			if book.is_empty():
				skipped += 1
			else:
				_books_all.append(book)
		if bool(data.get("last", true)):
			break
		page += 1
	_log("%s: %d books, %d in a format the reader cannot open, %d not analysed by Komga yet"
		% [_title.text, _books_all.size(), skipped, unscanned])
	_name_apart(_books_all)
	_apply_filter()
	# It said "Loading books…" for as long as the page was open.
	if not _books_all.is_empty() and unscanned == 0:
		_say("")
	elif unscanned > 0:
		_say("%d book%s not shown: Komga has not analysed %s yet. Scan the library in Komga (Analyze) and reload here."
			% [unscanned, "" if unscanned == 1 else "s", "it" if unscanned == 1 else "them"])
	else:
		_say("No books here that RetroXR can open.")


## One row's worth of a READY book, or {} for a format the reader cannot open.
func _book_of(raw: Dictionary, series: Dictionary) -> Dictionary:
	var media: Dictionary = raw.get("media", {}) if raw.get("media", {}) is Dictionary else {}
	var profile := str(media.get("mediaProfile", ""))
	var media_type := str(media.get("mediaType", "")).to_lower()
	var ext := ""
	var streams := false
	var downloadable := true
	match profile:
		PROFILE_PDF:
			ext = "pdf"
			streams = true
		PROFILE_EPUB:
			ext = "epub"
		PROFILE_DIVINA:
			# Pages as images. A ZIP downloads as the CBZ it is; any other archive
			# is only ever read page by page, off the server.
			streams = true
			if media_type == "application/zip":
				ext = "cbz"
			else:
				ext = str(raw.get("url", "")).get_extension().to_lower()
				downloadable = false
		_:
			return {}
	var id := str(raw.get("id", ""))
	if id.is_empty():
		return {}
	var bytes := KomgaClient.num(raw.get("sizeBytes"))
	# The FILE's modification time, never the record's: a rescan rewrites that on
	# every book, and a new revision is a new copy on disk.
	var revision := "%d:%s" % [bytes, str(raw.get("fileLastModified", raw.get("lastModified", "")))]
	var metadata: Dictionary = raw.get("metadata", {}) if raw.get("metadata", {}) is Dictionary else {}
	var title := str(metadata.get("title", "")).strip_edges()
	var number := str(metadata.get("number", raw.get("number", ""))).strip_edges()
	# What Komga says the account has read (null for a book never opened): page counted from 1.
	var progress: Dictionary = raw.get("readProgress", {}) if raw.get("readProgress", {}) is Dictionary else {}
	return {
		"id": id,
		"name": title if not title.is_empty() else str(raw.get("name", "Book")),
		"where": ("#" + number) if not number.is_empty() else "",
		"comic": false,
		"source_ext": ext,
		"bytes": bytes,
		"pages": KomgaClient.num(media.get("pagesCount")),
		"read_page": KomgaClient.num(progress.get("page")),
		"read_done": bool(progress.get("completed", false)),
		"revision": revision,
		"right_to_left": str(series.get("readingDirection", "")) == READING_RIGHT_TO_LEFT,
		"streams": streams,
		"downloadable": downloadable,
		"path": _book_path(id, revision, ext, title if not title.is_empty() else str(raw.get("name", "Book"))),
	}
