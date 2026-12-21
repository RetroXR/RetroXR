## ReStellaHttps -- the one piece of the reStella client that talks to the network: a GET of one station file.
##
## Blocking, for a worker thread (ReStellaService runs it through BackgroundTask), on RommHttp's HTTPClient loop, the
## same one the RomM catalog and downloader use; nothing about RomM is involved. One connection per refresh, reused
## for every file. Protocol rule 8: HTTPS only (localhost excepted), timeouts (RommHttp's), a small retry with
## backoff, and a cap on the response size, enforced while the body streams rather than after it has arrived.
##
## `fetch(rel)` answers {"ok": bool, "bytes": PackedByteArray, "error": String}: the Callable ReStellaSync takes.
## No header carries anything about the player: the request is a plain GET of a public file.
class_name ReStellaHttps
extends RefCounted

const ATTEMPTS := 3
const BACKOFF_MS := 1000

var _base := ""
var _host_url := ""
var _prefix := ""
var _http: RommHttp = null
## Shared with whoever started the refresh: element 0 true means stop now (the app is quitting).
var _abort_box: Array = [false]
var _too_big := false


## `base` is the station's API root (ReStellaSchedule.BASE_URL). `abort_box` is a one-element Array whose first item
## is read between chunks; the service sets it on quit.
func _init(base: String, abort_box: Array = [false]) -> void:
	_base = base.strip_edges().trim_suffix("/")
	_abort_box = abort_box
	var scheme_end := _base.find("://")
	var path_at := _base.find("/", scheme_end + 3) if scheme_end >= 0 else -1
	_host_url = _base if path_at < 0 else _base.substr(0, path_at)
	_prefix = "" if path_at < 0 else _base.substr(path_at)


func fetch(rel: String) -> Dictionary:
	if not ReStellaCache.is_allowed_base(_base):
		return {"ok": false, "error": "refusing a station that is not HTTPS: %s" % _base}
	var last := ""
	for attempt in ATTEMPTS:
		if _aborted():
			return {"ok": false, "error": "cancelled"}
		if attempt > 0:
			OS.delay_msec(BACKOFF_MS * (1 << (attempt - 1)))
		var r := _request(rel)
		if bool(r["ok"]) or not bool(r.get("retry", true)):
			return r
		last = str(r["error"])
	return {"ok": false, "error": last}


func close() -> void:
	if _http != null:
		_http.close()
		_http = null


func _aborted() -> bool:
	return not _abort_box.is_empty() and bool(_abort_box[0])


func _request(rel: String) -> Dictionary:
	if _http == null or not _http.is_open():
		_http = RommHttp.new()
		if _http.open(_host_url, _aborted) != RommHttp.Result.OK:
			_http = null
			return {"ok": false, "error": "cannot reach %s" % _host_url, "retry": true}
	# Streamed into a scratch file, so the size cap stops a runaway body mid-transfer instead of holding it in memory.
	var scratch := OS.get_cache_dir().path_join("restella_%d.part" % Time.get_ticks_usec())
	var f := FileAccess.open(scratch, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "cannot write a scratch file", "retry": false}
	_too_big = false
	var res := _http.download_to_file(_prefix + "/" + rel, PackedStringArray(["Accept: application/json",
		"User-Agent: RetroXR reStella client"]), f, _on_progress, _stop)
	f.close()
	var bytes := FileAccess.get_file_as_bytes(scratch)
	DirAccess.remove_absolute(scratch)
	var result := int(res.get("result", RommHttp.Result.REQUEST_FAILED))
	if _too_big:
		return {"ok": false, "error": "the response is larger than %d bytes" % ReStellaCache.MAX_BYTES, "retry": false}
	if result == RommHttp.Result.OK:
		return {"ok": true, "bytes": bytes, "error": ""}
	var code := int(res.get("code", 0))
	# Whatever happened, the connection may be half-used: the next request opens a fresh one.
	close()
	if result == RommHttp.Result.HTTP_ERROR:
		# A 404 is an answer (a week not published), not a fault worth retrying; a 5xx may pass.
		return {"ok": false, "error": "HTTP %d" % code, "retry": code >= 500}
	if result == RommHttp.Result.ABORTED:
		return {"ok": false, "error": "cancelled", "retry": false}
	return {"ok": false, "error": RommHttp.describe_error(result, code), "retry": true}


func _on_progress(received: int, _total: int) -> void:
	if received > ReStellaCache.MAX_BYTES:
		_too_big = true


func _stop() -> bool:
	return _too_big or _aborted()
