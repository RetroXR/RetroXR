## KomgaPages: a comic or PDF read straight off a Komga server, page by page,
## with nothing downloaded first. A PDFBook whose path is `komga://book/<id>`
## opens one of these instead of a file (KavitaPages' arrangement; RemotePages
## picks between them).
##
## Komga hands over every page of a CBZ and of a PDF as an image through
## /api/v1/books/{id}/pages/{n} (n from 1), listing them with
## /api/v1/books/{id}/pages. The list's width and height are null until the
## library has analysed its page dimensions (a default Komga library has not), so
## the book's shape is read off the FIRST page, fetched while the book opens and
## handed back to the first request for it instead of being fetched twice.
## An EPUB is not streamed: Komga has no page images for it.
##
## A fetched page lands in the book's own page cache like any rendered one, so a
## page read once opens from disk after that. **So does the book's SHAPE** (its page count and its
## first page's size, `shape_path`): a book opened before opens with NO request at all, where it used
## to ask for the page list and, on a library that has not analysed its dimensions (Komga's default),
## fetch and decode page 1 again just to learn its size, on every entry (2026-12-10). Kept only for a
## book whose path names a revision, so a replaced file is never read with the old one's shape.
class_name KomgaPages
extends RefCounted


const SCHEME := "komga://book/"
## Pages fetched at once: KavitaPages' number, for the same reason.
const MAX_FETCHES := 4

var config := KomgaConfig.new()
## True when `config` was handed in (a probe, a suite) and is not to be replaced by
## the saved one at open().
var config_given := false
var book_id := ""
var page_total := 0
## The first page's size in pixels, the book's page shape.
var page_size := Vector2i(2, 3)
## Which version of the book this is (its size and modification time, from the
## browser's row), carried in the path so a changed file is a new cache.
var revision := ""
var _active := 0
## The first page's bytes, kept from the measure for the first request for it.
var _first := PackedByteArray()


static func is_remote(path: String) -> bool:
	return path.begins_with(SCHEME)


## `revision` is the row's (bytes and lastModified): a replaced file is a new
## path, so its pages are not the old file's cached ones.
static func path_for(book: String, revision := "") -> String:
	return SCHEME + book + ("" if revision.is_empty() else "?rev=" + revision.md5_text().left(12))


static func revision_of(path: String) -> String:
	var query := path.get_slice("?", 1) if path.contains("?") else ""
	for pair: String in query.split("&", false):
		if pair.begins_with("rev="):
			return pair.trim_prefix("rev=")
	return ""


static func book_of(path: String) -> String:
	return path.trim_prefix(SCHEME).get_slice("/", 0).get_slice("?", 0) if is_remote(path) else ""


func server_name() -> String:
	return "Komga"


func describe_error(res: Dictionary) -> String:
	return KomgaClient.describe_error(res)


## Learn the book's page count and shape. "" when it opened, else why not.
func open(host: Node, path: String) -> String:
	book_id = book_of(path)
	revision = revision_of(path)
	if not config_given:
		config.load_config()
	if book_id.is_empty():
		return "Not a Komga book"
	if not config.is_configured():
		return "Komga is not set up"
	if _load_shape():
		print("[Komga] opened book %s from its saved shape: %d pages, %dx%d, no request" % [book_id, page_total,
			page_size.x, page_size.y])
		return ""
	var info: Dictionary = await KomgaClient.request_json(host, config, "/api/v1/books/%s/pages" % book_id.uri_encode())
	if int(info.get("code", 0)) == 404:
		# A book Komga has not (re)analysed: its pages are not known to it yet.
		return "Komga has not analysed this book yet; scan its library in Komga"
	if not info.ok or not (info.data is Array):
		return "Komga: " + KomgaClient.describe_error(info)
	var pages: Array = info.data
	page_total = pages.size()
	if page_total <= 0:
		return "Komga lists no pages"
	var first: Dictionary = pages[0] if pages[0] is Dictionary else {}
	var w := KomgaClient.num(first.get("width"))
	var h := KomgaClient.num(first.get("height"))
	var measured := "listed"
	if w <= 0 or h <= 0:
		var shape := await _measure_first_page(host)
		if shape.x > 0:
			w = shape.x
			h = shape.y
			measured = "measured on page 1"
		else:
			measured = "unknown, default shape"
	if w > 0 and h > 0:
		page_size = Vector2i(w, h)
		_save_shape()
	print("[Komga] streaming book %s: %d pages, %dx%d (%s)" % [book_id, page_total, page_size.x, page_size.y, measured])
	return ""


## Where this version of this book's shape is kept, or "" with no revision to key it by.
func shape_path() -> String:
	if book_id.is_empty() or revision.is_empty():
		return ""
	return config.cache_dir().path_join("shape").path_join("%s-%s.json" % [book_id, revision])


## Take the page count and shape saved by an earlier open. False when there is none or it makes no sense
## (the caller then asks the server, as before).
func _load_shape() -> bool:
	var path := shape_path()
	if path.is_empty() or not FileAccess.file_exists(path):
		return false
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not saved is Dictionary:
		return false
	var pages := int((saved as Dictionary).get("pages", 0))
	var w := int((saved as Dictionary).get("w", 0))
	var h := int((saved as Dictionary).get("h", 0))
	if pages <= 0 or w <= 0 or h <= 0:
		print("[Komga] book %s: its saved shape is no use, asking the server" % book_id)
		return false
	page_total = pages
	page_size = Vector2i(w, h)
	return true


## Keep the page count and shape just learned from the server, whole or not at all. Never fails an open.
func _save_shape() -> void:
	var path := shape_path()
	if path.is_empty() or page_total <= 0:
		return
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var part := path + ".part"
	var f := FileAccess.open(part, FileAccess.WRITE)
	if f == null:
		print("[Komga] book %s: its shape could not be saved (error %d)" % [book_id, FileAccess.get_open_error()])
		return
	f.store_string(JSON.stringify({"pages": page_total, "w": page_size.x, "h": page_size.y}))
	f.close()
	if DirAccess.rename_absolute(part, path) != OK:
		DirAccess.remove_absolute(part)


## Page 1, fetched and decoded for its size. (0, 0) when it would not come.
func _measure_first_page(host: Node) -> Vector2i:
	var dir := config.cache_dir()
	DirAccess.make_dir_recursive_absolute(dir)
	# This reader's own file: two copies of a book opened at once shared one,
	# and one's rename or delete broke the other's measure.
	var tmp := dir.path_join("%s.%d.first.tmp" % [book_id, get_instance_id()])
	var res: Dictionary = await _fetch(host, 0, tmp)
	if not res.ok:
		print("[Komga] book %s: page 1 for its shape did not arrive: %s" % [book_id, KomgaClient.describe_error(res)])
		return Vector2i.ZERO
	_first = FileAccess.get_file_as_bytes(tmp)
	DirAccess.remove_absolute(tmp)
	var img := KavitaClient.decode_image(_first)
	if img == null:
		print("[Komga] book %s: page 1 is not an image the reader can show" % book_id)
		_first = PackedByteArray()
		return Vector2i.ZERO
	return img.get_size()


## The book's page cache name: the SERVER, the book and its version. A book id is
## only unique on its server, and a file replaced there keeps its id.
func cache_key() -> String:
	return ("komga\n%s\n%s\n%s\n%d" % [config.base_url, book_id, revision, page_total]).md5_text()


## Fetch one page's image (`page` from 0) into `to_path`. {ok, code, error}.
## Waits its turn behind MAX_FETCHES others.
func fetch_page(host: Node, page: int, to_path: String) -> Dictionary:
	if page == 0 and not _first.is_empty():
		var bytes := _first
		_first = PackedByteArray()
		var f := FileAccess.open(to_path, FileAccess.WRITE)
		if f != null:
			f.store_buffer(bytes)
			f.close()
			return {"ok": true, "code": 200, "error": "", "data": null}
	while _active >= MAX_FETCHES:
		if not is_instance_valid(host) or not host.is_inside_tree():
			return {"ok": false, "code": 0, "error": "book gone", "data": null}
		await host.get_tree().process_frame
	# A book freed while its pages were still being asked for (despawned mid-prefetch).
	if not is_instance_valid(host) or not host.is_inside_tree():
		return {"ok": false, "code": 0, "error": "book gone", "data": null}
	_active += 1
	var res: Dictionary = await _fetch(host, page, to_path)
	_active -= 1
	return res


func _fetch(host: Node, page: int, to_path: String) -> Dictionary:
	return await KomgaClient.download(host, config, "/api/v1/books/%s/pages/%d" % [book_id.uri_encode(), page + 1],
		to_path, Callable(), KomgaClient.PAGE_ACCEPT)


## The page (0-based) the account left this book on, or -1 for none: never opened, or completed.
func fetch_progress(host: Node) -> int:
	if book_id.is_empty():
		return -1
	var res: Dictionary = await KomgaClient.request_json(host, config, "/api/v1/books/%s" % book_id.uri_encode())
	if not res.ok or not (res.data is Dictionary):
		return -1
	var progress: Variant = (res.data as Dictionary).get("readProgress")
	if not (progress is Dictionary) or bool((progress as Dictionary).get("completed", false)):
		return -1
	var page := KomgaClient.num((progress as Dictionary).get("page")) - 1
	return page if page > 0 and page < page_total - 1 else -1


## Tell Komga the reader is on `page` (0-based; Komga counts from 1). {ok, code, error}.
## `host` must outlive the book (ProgressSync's autoload): the request is a child of it.
func report_progress(host: Node, page: int, finished: bool) -> Dictionary:
	if book_id.is_empty():
		return {"ok": false, "code": 0, "error": "no book", "data": null}
	return await KomgaClient.request_json(host, config, "/api/v1/books/%s/read-progress" % book_id.uri_encode(),
		HTTPClient.METHOD_PATCH, {"page": page + 1, "completed": finished})
