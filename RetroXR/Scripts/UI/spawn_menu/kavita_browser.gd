## Kavita on the Books tab: the pages MediaBrowser lays out, read from Kavita.
## The connection (server and Auth Key) is OPTIONS > Connectors > Kavita's.
##
## A comic or PDF opens straight off the server when it is pressed
## (KavitaPages, nothing downloaded); its download button keeps a copy on the
## device, under OPTIONS > Connectors > Kavita's budget (KavitaCache). Which way a book reads
## is Kavita's: its reading profile for the series or library, else a Manga
## library reads right to left.
class_name KavitaBrowser
extends MediaBrowser


const SERIES_PAGE := 100
## What Kavita can hand over as one file the reader opens.
const FILE_FORMATS := ["epub", "pdf", "cbz"]
## Comic archives saved as CBZ from Kavita's page images (no RAR or 7z here).
const COMIC_ARCHIVES := ["cbr", "cb7", "cbt", "rar", "7z", "zip"]
## Kavita's LibraryType for Manga (its LibraryDto "type"; Comic is 1, Book 2).
const LIBRARY_MANGA := 0
## Kavita's ReadingDirection (a reading profile's "readingDirection").
const PROFILE_RIGHT_TO_LEFT := 1
## Kavita's reading profiles (/api/reading-profile/all); empty on a server without them.
var _profiles: Array = []


# ── MediaBrowser's hooks ─────────────────────────────────────────────────────

func _server_name() -> String:
	return "Kavita"


func _key_name() -> String:
	return "Auth Key"


func _make_config():
	return KavitaConfig.new()


func _make_art() -> KavitaArtCache:
	return KavitaArtCache.new()


func _mark() -> Texture2D:
	return MenuIcons.kavita_mark()


func _cache_root() -> String:
	return KavitaCache.ROOT


func _series_revision(series: Dictionary) -> String:
	return str(series.get("lastChapterAddedUtc", series.get("lastChapterAdded", "")))


func _stream_path(book: Dictionary) -> String:
	return KavitaPages.path_for(int(book.id), str(book.revision))


## A comic is saved as a CBZ of its page images (Kavita serves every page as one,
## so a RAR or 7z is never opened here); anything else is its file.
func _download(book: Dictionary) -> Dictionary:
	var id := int(book.id)
	if bool(book.comic):
		return await KavitaClient.fetch_comic_as_cbz(self, _config, id, int(book.pages),
			str(book.path), _on_progress.bind(book, true))
	return await KavitaClient.download(self, _config, "/api/Download/chapter?chapterId=%d" % id,
		str(book.path), _on_progress.bind(book, false))


func _describe_error(res: Dictionary) -> String:
	return KavitaClient.describe_error(res)


func _show_home() -> void:
	_set_page("home", "Kavita")
	if not _libraries.is_empty():
		_build_tiles()
		return
	var token := _load_token
	_say("Loading libraries…")
	var res: Dictionary = await KavitaClient.request_json(self, _config, "/api/Library/libraries")
	if token != _load_token:
		return
	if not res.ok or not (res.data is Array):
		_say("Could not load libraries: %s." % KavitaClient.describe_error(res))
		return
	_libraries = res.data
	_log("%d librar%s" % [_libraries.size(), "y" if _libraries.size() == 1 else "ies"])
	_build_tiles()
	# Reading profiles say which way a series or a library reads. A server
	# without them (before Kavita 0.8.7) answers 404 and Manga libraries decide.
	var profiles: Dictionary = await KavitaClient.request_json(self, _config, "/api/reading-profile/all")
	_profiles = profiles.data if profiles.ok and profiles.data is Array else []
	_log("%d reading profile(s)" % _profiles.size())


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
	var res: Dictionary = await KavitaClient.request_json(self, _config,
		"/api/Search/search?queryString=%s&includeChapterAndFiles=false" % q.uri_encode())
	if token != _load_token:
		return
	if not res.ok or not (res.data is Dictionary):
		_say("Search failed: %s." % KavitaClient.describe_error(res))
		return
	# A search result names its series as seriesId; the series page reads id.
	for hit: Dictionary in (res.data as Dictionary).get("series", []):
		_series_all.append({"id": int(hit.get("seriesId", 0)), "name": str(hit.get("name", "")),
			"libraryId": int(hit.get("libraryId", 0)), "libraryName": str(hit.get("libraryName", ""))})
	_log("search '%s': %d series" % [q, _series_all.size()])
	_apply_filter()
	_say("" if not _series_all.is_empty() else "Nothing on Kavita matches.")


func _library_by_id(id: int) -> Dictionary:
	for library: Dictionary in _libraries:
		if int(library.get("id", 0)) == id:
			return library
	return {}


## Whether Kavita reads a series right to left: a reading profile bound to the
## series, else one bound to its library, else the default profile when it says
## right to left, else whether the library is of the Manga type.
func _right_to_left_for(series_id: int, library: Dictionary) -> bool:
	var library_id := int(library.get("id", 0))
	for key: String in ["seriesIds", "libraryIds"]:
		var want := series_id if key == "seriesIds" else library_id
		if want <= 0:
			continue
		for profile: Dictionary in _profiles:
			var ids: Array = profile.get(key, [])
			# JSON numbers arrive as floats.
			if ids.has(want) or ids.has(float(want)):
				return int(profile.get("readingDirection", 0)) == PROFILE_RIGHT_TO_LEFT
	for profile: Dictionary in _profiles:
		if int(profile.get("kind", -1)) == 0 and int(profile.get("readingDirection", 0)) == PROFILE_RIGHT_TO_LEFT:
			return true
	return int(library.get("type", -1)) == LIBRARY_MANGA


func _open_library(library: Dictionary) -> void:
	_library = library
	_set_page("series", str(library.get("name", "Library")))
	_make_list("series")
	_series_all.clear()
	var token := _load_token
	_say("Loading series…")
	# Pages of a hundred, the list filling as each lands: a large library is
	# thousands of series.
	var page := 1
	var filter := {"statements": [{"field": 19, "comparison": 0, "value": str(int(library.get("id", 0)))}],
		"combination": 0}
	while true:
		var res: Dictionary = await KavitaClient.request_json(self, _config,
			"/api/Series/all-v2?pageNumber=%d&pageSize=%d" % [page, SERIES_PAGE], HTTPClient.METHOD_POST, filter)
		if token != _load_token:
			return
		if not res.ok or not (res.data is Array):
			_say("Could not load series: %s." % KavitaClient.describe_error(res))
			return
		# Ids as ints, as search stores them: JSON parses 12 as 12.0.
		for series: Variant in res.data:
			if series is Dictionary:
				(series as Dictionary)["id"] = int((series as Dictionary).get("id", 0))
				_series_all.append(series)
		_apply_filter()
		if (res.data as Array).size() < SERIES_PAGE:
			break
		page += 1
	_log("%s: %d series (library type %s%s)" % [_title.text, _series_all.size(),
		str(library.get("type", "?")), ", manga: right to left" if int(library.get("type", -1)) == LIBRARY_MANGA else ""])
	_say("" if not _series_all.is_empty() else "No series in this library.")


func _open_series(series: Dictionary) -> void:
	_books_from_search = _page == "search"
	if series.has("libraryId"):
		var library := _library_by_id(int(series["libraryId"]))
		if not library.is_empty():
			_library = library
	_series = series
	_set_page("books", str(series.get("name", "Series")))
	_make_list("book")
	_books_all.clear()
	var token := _load_token
	_say("Loading books…")
	var res: Dictionary = await KavitaClient.request_json(self, _config,
		"/api/Series/volumes?seriesId=%d" % int(series.get("id", 0)))
	if token != _load_token:
		return
	if not res.ok or not (res.data is Array):
		_say("Could not load books: %s." % KavitaClient.describe_error(res))
		return
	var skipped := 0
	for volume: Dictionary in res.data:
		for chapter: Dictionary in volume.get("chapters", []):
			var book := _book_of(volume, chapter)
			if book.is_empty():
				skipped += 1
			else:
				_books_all.append(book)
	_log("%s: %d books, %d in a format the reader cannot open" % [_title.text, _books_all.size(), skipped])
	_name_apart(_books_all)
	_apply_filter()
	# It said "Loading books…" for as long as the page was open.
	_say("" if not _books_all.is_empty() else "No books here that RetroXR can open.")


## One row's worth of a chapter, or {} for a format the reader cannot open.
func _book_of(volume: Dictionary, chapter: Dictionary) -> Dictionary:
	var files: Array = chapter.get("files", [])
	if files.is_empty() or not (files[0] is Dictionary):
		return {}
	var ext := str((files[0] as Dictionary).get("extension", "")).trim_prefix(".").to_lower()
	var comic := ext in COMIC_ARCHIVES or (ext == "cbz" and files.size() > 1)
	if not comic and (ext not in FILE_FORMATS or files.size() != 1):
		return {}
	var bytes := 0
	for f: Variant in files:
		if f is Dictionary:
			bytes += int((f as Dictionary).get("bytes", 0))
	var id := int(chapter.get("id", 0))
	var revision := "%d:%s" % [bytes, str(chapter.get("lastModifiedUtc", ""))]
	var saved_ext := "cbz" if comic else ext
	return {
		"id": id,
		"name": _book_name(volume, chapter),
		"where": _book_place(volume, chapter),
		"comic": comic,
		"source_ext": ext,
		"bytes": bytes,
		"pages": int(chapter.get("pages", 0)),
		# What Kavita says the account has read: the page count when it is finished.
		"read_page": int(chapter.get("pagesRead", 0)),
		"read_done": int(chapter.get("pages", 0)) > 0 and int(chapter.get("pagesRead", 0)) >= int(chapter.get("pages", 0)),
		"revision": revision,
		"right_to_left": _right_to_left_for(int(_series.get("id", 0)), _library),
		# Kavita serves a comic's or a PDF's pages as images: those read without downloading.
		"streams": comic or ext == "cbz" or ext == "pdf",
		"path": _cache_dir().path_join("%d-%s.%s" % [id, revision.md5_text(), saved_ext]),
	}


func _book_name(volume: Dictionary, chapter: Dictionary) -> String:
	for key: String in ["titleName", "title"]:
		var t := str(chapter.get(key, "")).strip_edges()
		# A book that is a whole volume (a comic's trade) gets Kavita's stand-in
		# chapter, whose title is its number, -100000: that says nothing.
		if _says_something(t):
			return t
	var place := _book_place(volume, chapter)
	return place if not place.is_empty() else str(_series.get("name", "Book"))


## Where a book is in its series ("Volume 2 · Chapter 3"), "" when Kavita gives
## it neither number.
func _book_place(volume: Dictionary, chapter: Dictionary) -> String:
	var parts: PackedStringArray = []
	var vol := str(volume.get("name", "")).strip_edges()
	if _says_something(vol):
		parts.append("Volume " + vol)
	var number := str(chapter.get("range", chapter.get("number", ""))).strip_edges()
	if _says_something(number):
		parts.append("Chapter " + number)
	return " · ".join(parts)


## False for an empty name or one of Kavita's stand-in numbers: -100000 for a
## loose chapter or volume, 100000 for its specials, and 0.
static func _says_something(text: String) -> bool:
	if text.is_empty():
		return false
	if text.is_valid_float():
		var n := absf(text.to_float())
		return n > 0.0 and n < 100000.0
	return true

