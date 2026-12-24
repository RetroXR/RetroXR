## KavitaArtCache: series and book covers for the Books tab's Kavita list.
##
## The RomM cache's arrangement, cut down: a cover is downloaded straight to disk
## (user://kavita_cache/<server+key>/covers/), decoded on WorkerThreadPool, and
## only the texture is made on the main thread, a few a frame. Covers on disk are
## kept for good; a book whose file changed gets a new name through `revision`.
##
## Kavita serves covers from /api/Image/*-cover and reads the key from the
## `apiKey` query parameter (an <img> tag cannot send a header), so the key goes
## in the URL as well as the header. Neither URL nor key is ever logged.
##
## KomgaArtCache extends this and answers the four things a server decides: its
## cover URL (`_url_for`), the folder covers go in (`_covers_root`), the headers
## (`_headers`) and what to call itself in the log (`_server_name`). An id is a
## Variant: Kavita's are ints, Komga's strings.
class_name KavitaArtCache
extends Node


## A cover is ready for a row: kind is "series" or "chapter" (a book, whatever
## the server calls it).
signal art_ready(kind: String, id: Variant, texture: Texture2D)

const MAX_CONCURRENT := 4
const DECODE_BUDGET_PER_FRAME := 4
const MAX_TEXTURES := 200
## How many goes a cover that did not arrive gets (a timeout, a 5xx), and how
## long one that used them all is left alone before a tile may ask again.
const MAX_TRIES := 3
const GIVE_UP_SECONDS := 60.0
## Covers asked for and not started. Past this the oldest ask is dropped: its
## tile has scrolled away, and asks again if it comes back.
const MAX_WAITING := 60

## Decoded covers outlive one browser (the Books tab is rebuilt on every visit).
static var _textures: Dictionary = {}   ## "<identity>|<kind>:<id>" -> Texture2D
static var _order: Array[String] = []

## KavitaConfig or KomgaConfig: base_url, auth_key and auth_headers() are all it asks.
var _config
var _queue: Array[Dictionary] = []
var _active: Dictionary = {}     ## key -> HTTPRequest
var _decoding: Dictionary = {}   ## key -> WorkerThreadPool task id
var _decoded: Array[Dictionary] = []
var _decoded_mutex := Mutex.new()
## key -> when it may be asked for again, in msec ticks; INF for a cover the
## server does not have. It was for good whatever went wrong, so one timeout
## (a small server busy with a download) left that tile blank until the menu
## was built again: a page of covers with holes in it (2026-12-06).
var _dead: Dictionary = {}
## Jobs waiting out a pause before their next go: each has `at`, msec ticks.
var _retries: Array[Dictionary] = []
## Seconds before the second go, doubled for the third. A suite shortens it.
var retry_delay := 2.0
var _failed_logged := false
var _gave_up := 0


func setup(config) -> void:
	_config = config


## An id the server could have given: not 0, not empty.
static func _is_id(id: Variant) -> bool:
	var text := id_text(id)
	return text != "" and text != "0" and not (id is int and int(id) < 0)


## An id as text: Kavita's ints, Komga's strings, and a JSON number parsed as a
## float (12.0) written as the int it is, never "12.0" (a URL Kavita refuses and
## a cache name that orphaned every cover kept as "series_12").
static func id_text(id: Variant) -> String:
	if id is float and is_finite(id) and float(id) == floorf(id):
		return str(int(id))
	return str(id)


## The cover if it is in memory, else null and a fetch starts; art_ready follows.
func get_or_request(kind: String, id: Variant, revision: String = "") -> Texture2D:
	if _config == null or not _is_id(id):
		return null
	var key := _key(kind, id)
	if _textures.has(key):
		return _textures[key]
	if _dead.has(key):
		if Time.get_ticks_msec() < float(_dead[key]):
			return null
		_dead.erase(key)
	if _active.has(key) or _decoding.has(key):
		return null
	for job: Dictionary in _retries:
		if job.key == key:
			return null
	var disk := _disk_path(kind, id, revision)
	if FileAccess.file_exists(disk):
		_start_decode(key, kind, id, disk)
		return null
	for job: Dictionary in _queue:
		if job.key == key:
			return null
	_queue.append({"key": key, "kind": kind, "id": id, "url": _url_for(kind, id), "path": disk, "tries": 0})
	if _queue.size() > MAX_WAITING:
		_queue.pop_front()
	return null


## Coroutine. The cover's file on disk, fetched first if it is not there: "" when the server has
## none (or is not answering). A poster takes the original bytes, not the texture a row holds.
func cover_file(kind: String, id: Variant, revision: String = "", timeout := 20.0) -> String:
	if _config == null or not _is_id(id):
		return ""
	var disk := _disk_path(kind, id, revision)
	if FileAccess.file_exists(disk):
		return disk
	var key := _key(kind, id)
	# A texture kept in memory after its file went: forgotten, so the cover is fetched again.
	_textures.erase(key)
	get_or_request(kind, id, revision)
	var deadline := Time.get_ticks_msec() + int(timeout * 1000.0)
	while Time.get_ticks_msec() < deadline and is_inside_tree():
		if FileAccess.file_exists(disk):
			return disk
		if _dead.has(key):
			return ""
		await get_tree().process_frame
	return disk if FileAccess.file_exists(disk) else ""


func _process(_delta: float) -> void:
	_promote_decoded()
	var now := Time.get_ticks_msec()
	for i in range(_retries.size() - 1, -1, -1):
		if now >= int(_retries[i].at):
			_queue.append(_retries[i])
			_retries.remove_at(i)
	# The last asked for first: those are the tiles on screen now, and a list
	# scrolled through left them waiting behind every cover it had passed.
	while _active.size() < MAX_CONCURRENT and not _queue.is_empty():
		_start_fetch(_queue.pop_back())


## Torn down when FREED, never on leaving the tree: SpawnView takes the browser
## out and puts it back on every Books tab rebuild, and a teardown in _exit_tree
## cancelled the covers in flight each time, left their HTTPRequests and .part
## files behind, and kept those rows blank until they were bound again.
func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE:
		return
	# Every pool task is waited on: one left unclaimed outlives GDScript at quit.
	for key: String in _decoding.keys():
		WorkerThreadPool.wait_for_task_completion(_decoding[key])
	_decoding.clear()
	var cancelled := 0
	for http: HTTPRequest in _active.values():
		if is_instance_valid(http):
			http.cancel_request()
			DirAccess.remove_absolute(http.download_file)
			cancelled += 1
	if cancelled > 0 or not _queue.is_empty():
		print("[%s] cover cache freed: %d fetches cancelled, %d not started" % [_server_name(), cancelled, _queue.size()])
	_active.clear()
	_queue.clear()
	_retries.clear()


func _identity() -> String:
	return (_config.base_url + "\n" + _config.auth_key).md5_text()


## What the server decides, for a subclass to answer. The key goes in the URL as
## well as the header here, which Kavita's image endpoints read it from.
func _url_for(kind: String, id: Variant) -> String:
	var param := "seriesId" if kind == "series" else "chapterId"
	return "%s/api/Image/%s-cover?%s=%s&apiKey=%s" % [
		_config.base_url, kind, param, id_text(id), _config.auth_key.uri_encode()]


func _headers() -> PackedStringArray:
	return _config.auth_headers()


## The folder every server's cover folders are in.
func _covers_root() -> String:
	return KavitaCache.ROOT


func _server_name() -> String:
	return "Kavita"


func _key(kind: String, id: Variant) -> String:
	return "%s|%s|%s:%s" % [_covers_root(), _identity(), kind, id_text(id)]


func _disk_path(kind: String, id: Variant, revision: String) -> String:
	var name := "%s_%s" % [kind, id_text(id)]
	if not revision.is_empty():
		name += "_" + revision.md5_text().left(12)
	return _covers_root().path_join(_identity()).path_join(KavitaCache.COVERS_DIR).path_join(name + ".img")


func _start_fetch(job: Dictionary) -> void:
	var disk := str(job.path)
	DirAccess.make_dir_recursive_absolute(disk.get_base_dir())
	var part := disk + ".part"
	var http := HTTPRequest.new()
	http.use_threads = true
	http.max_redirects = 0
	http.timeout = 30.0
	http.download_file = part
	add_child(http)
	_active[job.key] = http
	http.request_completed.connect(
		func(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
			_active.erase(job.key)
			http.queue_free()
			if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300 \
					or DirAccess.rename_absolute(part, disk) != OK:
				DirAccess.remove_absolute(part)
				_on_fetch_failed(job, result, code)
				return
			_start_decode(job.key, job.kind, job.id, disk))
	if http.request(job.url, _headers()) != OK:
		_active.erase(job.key)
		http.queue_free()
		_dead[job.key] = INF


## A cover did not arrive. No reply, a timeout, a 5xx or a 429 is the server
## being busy or away: tried again after a pause, and after MAX_TRIES left
## alone for a minute, then asked for again when a tile wants it. Anything else
## (a 404: the book has no cover) is not asked for again.
func _on_fetch_failed(job: Dictionary, result: int, code: int) -> void:
	var passing := result != HTTPRequest.RESULT_SUCCESS or code >= 500 or code == 429
	var tries := int(job.get("tries", 0)) + 1
	if passing and tries < MAX_TRIES:
		job["tries"] = tries
		job["at"] = Time.get_ticks_msec() + int(retry_delay * 1000.0 * tries)
		_retries.append(job)
	elif passing:
		_dead[job.key] = Time.get_ticks_msec() + GIVE_UP_SECONDS * 1000.0
		_gave_up += 1
	else:
		_dead[job.key] = INF
	# The first, and then every tenth given up on: a server with no covers
	# would say it 40 times a page.
	if not _failed_logged or (passing and tries >= MAX_TRIES and _gave_up % 10 == 0):
		_failed_logged = true
		print("[%s] %s cover %s not fetched (HTTP %d, result %d, go %d of %d): %s; %d given up on so far"
			% [_server_name(), job.kind, str(job.id), code, result, tries, MAX_TRIES,
			"tried again" if passing and tries < MAX_TRIES else ("left for %d s" % int(GIVE_UP_SECONDS) if passing else "the server has none"),
			_gave_up])


func _start_decode(key: String, kind: String, id: Variant, path: String) -> void:
	if _decoding.has(key):
		return
	_decoding[key] = BackgroundTask.add(_decode_task.bind(key, kind, id, path), false, "book cover decode")


## Pool thread. Kavita stores covers as PNG, JPEG or WebP, so the format is read
## from the bytes, never from a file name.
func _decode_task(key: String, kind: String, id: Variant, path: String) -> void:
	var img := KavitaClient.decode_image(FileAccess.get_file_as_bytes(path))
	_decoded_mutex.lock()
	_decoded.append({"key": key, "kind": kind, "id": id, "image": img})
	_decoded_mutex.unlock()


func _promote_decoded() -> void:
	for i in DECODE_BUDGET_PER_FRAME:
		_decoded_mutex.lock()
		if _decoded.is_empty():
			_decoded_mutex.unlock()
			return
		var item: Dictionary = _decoded.pop_front()
		_decoded_mutex.unlock()
		var key := str(item.key)
		if _decoding.has(key):
			WorkerThreadPool.wait_for_task_completion(_decoding[key])
			_decoding.erase(key)
		var img: Image = item.image
		if img == null or img.is_empty():
			_dead[key] = INF
			continue
		var tex := ImageTexture.create_from_image(img)
		_textures[key] = tex
		_order.append(key)
		while _order.size() > MAX_TEXTURES:
			_textures.erase(_order.pop_front())
		art_ready.emit(str(item.kind), item.id, tex)
