## KavitaPages: a comic or PDF read straight off a Kavita server, page by page,
## with nothing downloaded first. A PDFBook whose path is `kavita://chapter/<id>`
## opens one of these instead of a file.
##
## Kavita renders every page of any archive (CBR, CB7, CBZ) and of a PDF as an
## image through /api/Reader/image, and says each page's size through
## /api/Reader/file-dimensions, so the book knows its shape before the first page
## arrives. EPUBs are not streamed: Kavita's book reader serves HTML, not pages.
##
## A fetched page lands in the book's own page cache like any rendered one, so a
## page read once opens from disk after that.
class_name KavitaPages
extends RefCounted


const SCHEME := "kavita://chapter/"
## Pages fetched at once. A turn prefetches about fifteen, and every one is a
## full-size scan: four at a time keeps the server and a Quest's network busy
## without queueing fifteen requests behind each other.
const MAX_FETCHES := 4

var config := KavitaConfig.new()
var chapter_id := 0
var page_total := 0
## The first page's size in pixels, the book's page shape.
var page_size := Vector2i(2, 3)
## A PDF on the server: its pages are asked for as images (extractPdf).
var is_pdf := false
## Which version of the chapter this is (its size and modification time, from the
## browser's row), carried in the path so a changed file is a new cache.
var revision := ""
## Where the chapter sits on the server, from chapter-info: Kavita's progress call names all four.
var library_id := 0
var series_id := 0
var volume_id := 0
var _file_name := ""
var _active := 0


static func is_remote(path: String) -> bool:
	return path.begins_with(SCHEME)


## `revision` is the row's (bytes and lastModifiedUtc): a replaced file is a new
## path, so its pages are not the old file's cached ones.
static func path_for(chapter: int, revision := "") -> String:
	return SCHEME + str(chapter) + ("" if revision.is_empty() else "?rev=" + revision.md5_text().left(12))


static func revision_of(path: String) -> String:
	var query := path.get_slice("?", 1) if path.contains("?") else ""
	for pair: String in query.split("&", false):
		if pair.begins_with("rev="):
			return pair.trim_prefix("rev=")
	return ""


static func chapter_of(path: String) -> int:
	return path.trim_prefix(SCHEME).get_slice("/", 0).get_slice("?", 0).to_int() if is_remote(path) else 0


## What RemotePages' callers ask of either server's reader.
func server_name() -> String:
	return "Kavita"


func describe_error(res: Dictionary) -> String:
	return KavitaClient.describe_error(res)


## Learn the chapter's page count and shape. "" when it opened, else why not.
func open(host: Node, path: String) -> String:
	chapter_id = chapter_of(path)
	revision = revision_of(path)
	config.load_config()
	if chapter_id <= 0:
		return "Not a Kavita book"
	if not config.is_configured():
		return "Kavita is not set up"
	var info: Dictionary = await KavitaClient.request_json(host, config,
		"/api/Reader/chapter-info?chapterId=%d" % chapter_id)
	if not info.ok or not (info.data is Dictionary):
		return "Kavita: " + KavitaClient.describe_error(info)
	var data: Dictionary = info.data
	page_total = int(data.get("pages", 0))
	_file_name = str(data.get("fileName", ""))
	library_id = int(data.get("libraryId", 0))
	series_id = int(data.get("seriesId", 0))
	volume_id = int(data.get("volumeId", 0))
	is_pdf = _file_name.get_extension().to_lower() == "pdf"
	if page_total <= 0:
		return "Kavita lists no pages"
	var dims: Dictionary = await KavitaClient.request_json(host, config,
		"/api/Reader/file-dimensions?chapterId=%d&extractPdf=%s" % [chapter_id, "true" if is_pdf else "false"])
	if dims.ok and dims.data is Array and not (dims.data as Array).is_empty():
		var first: Dictionary = (dims.data as Array)[0]
		var w := int(first.get("width", 0))
		var h := int(first.get("height", 0))
		if w > 0 and h > 0:
			page_size = Vector2i(w, h)
	print("[Kavita] streaming chapter %d: %d pages, %dx%d%s" % [chapter_id, page_total,
		page_size.x, page_size.y, ", a PDF" if is_pdf else ""])
	return ""


## The book's page cache name: the SERVER, the chapter and its version. A chapter
## id is only unique on its server, and a file replaced there keeps its id, so the
## id alone gave a second server's chapter 12 the first one's pages. The file name
## and page count also part a chapter opened from an older path with no revision.
func cache_key() -> String:
	return ("%s\n%d\n%s\n%s\n%d" % [config.base_url, chapter_id, revision, _file_name, page_total]).md5_text()


## Fetch one page's image into `to_path`. {ok, code, error}. Waits its turn
## behind MAX_FETCHES others.
func fetch_page(host: Node, page: int, to_path: String) -> Dictionary:
	while _active >= MAX_FETCHES:
		if not is_instance_valid(host) or not host.is_inside_tree():
			return {"ok": false, "code": 0, "error": "book gone", "data": null}
		await host.get_tree().process_frame
	# A book freed while its pages were still being asked for (despawned mid-prefetch).
	if not is_instance_valid(host) or not host.is_inside_tree():
		return {"ok": false, "code": 0, "error": "book gone", "data": null}
	_active += 1
	# apiKey in the query as well as the header: Kavita's image endpoints read it there.
	var res: Dictionary = await KavitaClient.download(host, config,
		"/api/Reader/image?chapterId=%d&page=%d&extractPdf=%s&apiKey=%s" % [chapter_id, page,
		"true" if is_pdf else "false", config.auth_key.uri_encode()], to_path)
	_active -= 1
	return res


## A page's bytes as an image, on any thread. Null when they are not one the
## reader can show (KavitaClient.DECODABLE).
static func decode(bytes: PackedByteArray) -> Image:
	return KavitaClient.decode_image(bytes)


## The page (0-based) the account left this chapter on, or -1 for none: never opened, or read to the end.
func fetch_progress(host: Node) -> int:
	if chapter_id <= 0:
		return -1
	var res: Dictionary = await KavitaClient.request_json(host, config, "/api/Reader/get-progress?chapterId=%d" % chapter_id)
	if not res.ok or not (res.data is Dictionary):
		return -1
	var page := int((res.data as Dictionary).get("pageNum", 0))
	return page if page > 0 and page < page_total - 1 else -1


## Tell Kavita the reader is on `page` (0-based). {ok, code, error}. A finished chapter is told as
## the page count, which Kavita clamps to its last page and counts as read.
## `host` must outlive the book (ProgressSync's autoload): the request is a child of it.
func report_progress(host: Node, page: int, finished: bool) -> Dictionary:
	if series_id <= 0 or chapter_id <= 0:
		return {"ok": false, "code": 0, "error": "the chapter's place on the server is unknown", "data": null}
	return await KavitaClient.request_json(host, config, "/api/Reader/progress", HTTPClient.METHOD_POST, {
		"libraryId": library_id, "seriesId": series_id, "volumeId": volume_id, "chapterId": chapter_id,
		"pageNum": page_total if finished else page})
