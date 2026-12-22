## ReStellaSync -- one refresh of the cache: the index first, then whatever it says is worth having.
##
## The order is the protocol's (wiki page "Protocol", client rules 1-5): the index, refused when its
## `protocol_version` is unknown; the station, the catalog and the fallback; this ISO week and the next when the
## index lists them. A file is fetched only when ReStellaCache says it is due, a weekly schedule never replaces a
## cached one of a higher `revision`, and a failed fetch keeps the old copy, so the client goes on from the cache.
##
## `fetch` is handed in: `func(rel: String) -> {"ok": bool, "bytes": PackedByteArray, "error": String}`. The
## service gives it an HTTPS client on a worker thread; restella_tests gives it a dictionary of documents. Nothing
## here touches the scene tree, so it runs on a worker as it is.
class_name ReStellaSync
extends RefCounted


## {"ok": bool, "error": String, "fetched": [rel], "failed": {rel: why}, "kept": [rel], "offline": bool,
##  "changed": bool, "pruned": int}
## The Event Plaza files come last and are optional (_plazas): they never change `ok`, `offline` or `failed`.
## `ok` is false only when nothing usable is left (no index at all, or an unsupported protocol). `offline` means
## the index could not be fetched this time and the cached copy is what the client goes on with.
## `variant` is the schedule the client follows (ReStellaBios.variant_for); the index decides whether it is published
## (ReStellaCache.effective_variant), and the report says which one was fetched (`variant`, "" on a flat index).
static func run(dir: String, now: int, fetch: Callable, force: bool = false, variant: String = "") -> Dictionary:
	var report := {"ok": true, "error": "", "fetched": [], "failed": {}, "kept": [], "offline": false,
		"changed": false, "pruned": 0, "variant": ""}
	var meta := ReStellaCache.load_meta(dir)

	if ReStellaCache.is_due(ReStellaCache.INDEX, meta, now, force):
		if not _one(dir, ReStellaCache.INDEX, now, fetch, meta, report):
			report["offline"] = true
	var index := ReStellaCache.load_doc(dir, ReStellaCache.INDEX)
	var why := ReStellaCache.validate(ReStellaCache.INDEX, index) if not index.is_empty() \
		else str((report["failed"] as Dictionary).get(ReStellaCache.INDEX, "no index received yet"))
	if not why.is_empty():
		ReStellaCache.save_meta(dir, meta)
		report["ok"] = false
		report["error"] = why
		return report

	var followed := ReStellaCache.effective_variant(index, variant)
	report["variant"] = followed
	for rel: String in ReStellaCache.wanted(now, index, followed):
		if ReStellaCache.is_due(rel, meta, now, force):
			_one(dir, rel, now, fetch, meta, report)
	_plazas(dir, now, fetch, meta, force)
	report["pruned"] = ReStellaCache.prune(dir, now)
	ReStellaCache.save_meta(dir, meta)
	return report


## Fetch, check and keep one file. True when the cache now holds a good copy of it from this fetch.
static func _one(dir: String, rel: String, now: int, fetch: Callable, meta: Dictionary, report: Dictionary) -> bool:
	var rec: Dictionary = meta.get(rel, {}) if meta.get(rel) is Dictionary else {}
	var got: Variant = fetch.call(rel)
	var res: Dictionary = got if got is Dictionary else {}
	var why := ""
	var data: Variant = null
	var bytes := PackedByteArray()
	if not bool(res.get("ok", false)):
		why = str(res.get("error", "fetch failed"))
	else:
		bytes = res.get("bytes", PackedByteArray())
		if bytes.size() > ReStellaCache.MAX_BYTES:
			why = "the response is larger than %d bytes" % ReStellaCache.MAX_BYTES
		else:
			data = ReStellaCache.parse(bytes)
			why = ReStellaCache.validate(rel, data)
	if not why.is_empty():
		rec["failed_at"] = now
		meta[rel] = rec
		(report["failed"] as Dictionary)[rel] = why
		return false
	var fresh: Dictionary = data
	if not ReStellaCache.accept(rel, ReStellaCache.load_doc(dir, rel), fresh):
		# Asked and answered: an older revision is not an error, only not news.
		rec["fetched_at"] = now
		meta[rel] = rec
		(report["kept"] as Array).append(rel)
		return true
	if not ReStellaCache.store(dir, rel, bytes):
		rec["failed_at"] = now
		meta[rel] = rec
		(report["failed"] as Dictionary)[rel] = "cannot write the cache"
		return false
	rec["fetched_at"] = now
	rec.erase("failed_at")
	if fresh.has("revision"):
		rec["revision"] = int(fresh["revision"])
	meta[rel] = rec
	(report["fetched"] as Array).append(rel)
	report["changed"] = true
	return true


## The Event Plaza files (Go loadPlazas): the plaza index, OPTIONAL (an older station has none, so a failure is never
## an error of the refresh and never makes the client offline), then every plaza on air now or within
## ReStellaPlaza.LOOKAHEAD whose cached copy does not hash to the index's sha256. A download is kept only when its
## hash matches; a mismatch is dropped and asked for again after RETRY_AFTER.
static func _plazas(dir: String, now: int, fetch: Callable, meta: Dictionary, force: bool) -> void:
	var rel := ReStellaPlaza.INDEX
	var rec: Dictionary = meta.get(rel, {}) if meta.get(rel) is Dictionary else {}
	var failed := int(rec.get("failed_at", 0))
	var fetched := int(rec.get("fetched_at", 0))
	var due := fetched <= 0 or force or now - fetched >= ReStellaPlaza.INDEX_EVERY
	if failed > fetched and now - failed < ReStellaCache.RETRY_AFTER:
		due = false
	if due:
		var bytes := _bytes_of(fetch.call(rel))
		if not bytes.is_empty() and ReStellaCache.validate(rel, ReStellaCache.parse(bytes)).is_empty() \
				and ReStellaCache.store(dir, rel, bytes):
			rec["fetched_at"] = now
			rec.erase("failed_at")
		else:
			rec["failed_at"] = now
		meta[rel] = rec
	for p: Dictionary in ReStellaPlaza.wanted(ReStellaCache.load_doc(dir, rel), now):
		var url := str(p["url"])
		var path := ReStellaCache.file_for(dir, url)
		if FileAccess.file_exists(path) and ReStellaPlaza.verified(FileAccess.get_file_as_bytes(path), str(p["sha256"])):
			continue
		var prec: Dictionary = meta.get(url, {}) if meta.get(url) is Dictionary else {}
		if int(prec.get("failed_at", 0)) > 0 and now - int(prec["failed_at"]) < ReStellaCache.RETRY_AFTER:
			continue
		var bytes := _bytes_of(fetch.call(url))
		if bytes.size() <= ReStellaCache.MAX_BYTES and ReStellaPlaza.verified(bytes, str(p["sha256"])) \
				and ReStellaCache.store(dir, url, bytes):
			meta[url] = {"fetched_at": now}
		else:
			meta[url] = {"failed_at": now}


## The bytes of a fetch result, empty when it failed.
static func _bytes_of(res: Variant) -> PackedByteArray:
	if res is Dictionary and bool((res as Dictionary).get("ok", false)) and (res as Dictionary).get("bytes") is PackedByteArray:
		return (res as Dictionary)["bytes"]
	return PackedByteArray()
