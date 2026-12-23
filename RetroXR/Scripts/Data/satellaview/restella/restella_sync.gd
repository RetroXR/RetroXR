## ReStellaSync -- one refresh of the cache: the index first, then whatever it says is worth having.
##
## The order is the protocol's (wiki page "Protocol", client rules 1-5): the index, refused when its
## `protocol_version` is unknown; the station, the catalog and the fallback; this ISO week and the next when the
## index lists them. A file is fetched only when ReStellaCache says it is due, and a weekly schedule never replaces a
## cached one of a higher `revision`.
##
## The cache is the last GOOD snapshot (Go station.loader, e325a8d): what a refresh fetches is kept in memory and
## written to the cache only when nothing it needed failed and every programme on air is in the catalog it would
## leave behind; otherwise nothing of it is written and the client goes on from the previous snapshot (offline). A
## Pages deploy serves 404 for some files and the new version of others for a while: mixing such a generation into
## the cache once emptied the town.
##
## `fetch` is handed in: `func(rel: String) -> {"ok": bool, "bytes": PackedByteArray, "error": String}`. The
## service gives it an HTTPS client on a worker thread; restella_tests gives it a dictionary of documents. Nothing
## here touches the scene tree, so it runs on a worker as it is.
class_name ReStellaSync
extends RefCounted


## {"ok": bool, "error": String, "fetched": [rel], "failed": {rel: why}, "kept": [rel], "offline": bool,
##  "changed": bool, "pruned": int}
## The Event Plaza files come last and are optional (_plazas): they never change `ok`, `offline` or `failed`.
## `ok` is false only when nothing usable is left (no index at all, or an unsupported protocol). `offline` means the
## refresh could not be committed (a file failed, or the set was not consistent) and the cached snapshot is what the
## client goes on with; `fetched` lists only what was committed.
## `variant` is the schedule the client follows (ReStellaBios.variant_for); the index decides whether it is published
## (ReStellaCache.effective_variant), and the report says which one was fetched (`variant`, "" on a flat index).
static func run(dir: String, now: int, fetch: Callable, force: bool = false, variant: String = "") -> Dictionary:
	var report := {"ok": true, "error": "", "fetched": [], "failed": {}, "kept": [], "offline": false,
		"changed": false, "pruned": 0, "variant": ""}
	var meta := ReStellaCache.load_meta(dir)
	var staged := {}   # rel -> {"bytes", "doc"}: fetched this time, not yet in the cache

	if ReStellaCache.is_due(ReStellaCache.INDEX, meta, now, force):
		_one(ReStellaCache.INDEX, now, fetch, meta, report, staged)
	var index := _doc(dir, ReStellaCache.INDEX, staged)
	var why := ReStellaCache.validate(ReStellaCache.INDEX, index) if not index.is_empty() \
		else str((report["failed"] as Dictionary).get(ReStellaCache.INDEX, "no index received yet"))
	if not why.is_empty():
		ReStellaCache.save_meta(dir, meta)
		report["ok"] = false
		report["error"] = why
		return report

	var followed := ReStellaCache.effective_variant(index, variant)
	report["variant"] = followed
	var failed: Dictionary = report["failed"]
	var index_down := failed.has(ReStellaCache.INDEX) or (not staged.has(ReStellaCache.INDEX)
		and _failing(meta, ReStellaCache.INDEX))
	if index_down:
		# The index was unreachable (now or within its backoff): nothing else could be committed, so the rest is not
		# asked for, and the client goes on from the cached snapshot.
		report["offline"] = true
	elif failed.is_empty():
		for rel: String in ReStellaCache.wanted(now, index, followed):
			if ReStellaCache.is_due(rel, meta, now, force):
				_one(rel, now, fetch, meta, report, staged)
			elif not staged.has(rel) and _failing(meta, rel):
				# Failed lately and waiting out its backoff: the set is still incomplete, so nothing is committed.
				failed[rel] = "failed lately, asked again after %d s" % ReStellaCache.RETRY_AFTER
	if failed.is_empty() and not index_down:
		var missing := _not_in_catalog(dir, now, index, followed, staged)
		if not missing.is_empty():
			failed[ReStellaCache.CATALOG] = "the catalog does not know %s, on air now: the set is not consistent" % missing
	if failed.is_empty() and not index_down:
		_commit(dir, now, meta, report, staged)
	if not failed.is_empty():
		report["offline"] = true
		report["changed"] = false
		report["fetched"] = []
	_plazas(dir, now, fetch, meta, force)
	report["pruned"] = ReStellaCache.prune(dir, now)
	ReStellaCache.save_meta(dir, meta)
	return report


## Whether the last fetch of `rel` failed (its meta's failed_at is newer than its fetched_at).
static func _failing(meta: Dictionary, rel: String) -> bool:
	var rec: Dictionary = meta.get(rel, {}) if meta.get(rel) is Dictionary else {}
	return int(rec.get("failed_at", 0)) > int(rec.get("fetched_at", 0))


## Fetch and check one file into `staged`. False when it failed (recorded in the report and the meta's failed_at).
static func _one(rel: String, now: int, fetch: Callable, meta: Dictionary, report: Dictionary,
		staged: Dictionary) -> bool:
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
	staged[rel] = {"bytes": bytes, "doc": data}
	return true


## `rel` as the refresh would leave it: the staged copy when one was fetched (and would be accepted), else the cache's.
static func _doc(dir: String, rel: String, staged: Dictionary) -> Dictionary:
	var cached := ReStellaCache.load_doc(dir, rel)
	if staged.has(rel) and ReStellaCache.accept(rel, cached, (staged[rel] as Dictionary)["doc"]):
		return (staged[rel] as Dictionary)["doc"]
	return cached


## The content ids on air at `now` in the snapshot the refresh would leave (staged over cached) that its catalog does
## not know (Go Data.consistent), comma-separated; "" when the set is consistent.
static func _not_in_catalog(dir: String, now: int, index: Dictionary, variant: String, staged: Dictionary) -> String:
	var known := {}
	for m: Variant in _doc(dir, ReStellaCache.CATALOG, staged).get("items", []):
		if m is Dictionary:
			known[str((m as Dictionary).get("id", ""))] = true
	var weeks: Array = []
	for week: String in ReStellaSchedule.week_ids(now):
		var doc := _doc(dir, ReStellaCache.week_rel(week, variant), staged)
		if not doc.is_empty():
			weeks.append(doc)
	var missing := PackedStringArray()
	var fallback := _doc(dir, ReStellaCache.fallback_rel(index, variant), staged)
	for e: Dictionary in ReStellaSchedule.resolve(now, weeks, fallback)["entries"]:
		var id := str(e.get("content_id", ""))
		if int(e["s"]) <= now and now < int(e["e"]) and not id.is_empty() and not known.has(id) and not missing.has(id):
			missing.append(id)
	return ", ".join(missing)


## Writes every staged file into the cache (each atomically) and records it in the meta. A weekly schedule older than
## the cached revision is not written (only "kept": asked and answered, not news).
static func _commit(dir: String, now: int, meta: Dictionary, report: Dictionary, staged: Dictionary) -> void:
	for rel: String in staged.keys():
		var rec: Dictionary = meta.get(rel, {}) if meta.get(rel) is Dictionary else {}
		var fresh: Dictionary = (staged[rel] as Dictionary)["doc"]
		if not ReStellaCache.accept(rel, ReStellaCache.load_doc(dir, rel), fresh):
			rec["fetched_at"] = now
			meta[rel] = rec
			(report["kept"] as Array).append(rel)
			continue
		if not ReStellaCache.store(dir, rel, (staged[rel] as Dictionary)["bytes"]):
			rec["failed_at"] = now
			meta[rel] = rec
			(report["failed"] as Dictionary)[rel] = "cannot write the cache"
			continue
		rec["fetched_at"] = now
		rec.erase("failed_at")
		if fresh.has("revision"):
			rec["revision"] = int(fresh["revision"])
		meta[rel] = rec
		(report["fetched"] as Array).append(rel)
		report["changed"] = true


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
