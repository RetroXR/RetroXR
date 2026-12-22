## ReStellaCache -- what the reStella View client keeps on disk, and when each file is worth asking for again.
##
## The station is static JSON (wiki page "Protocol"): an index, one schedule per ISO week, a looping fallback, the
## station config and the catalog. Every response is kept under `user://restella/cache/` so the client works with
## the network down, and the decisions about it live here as plain functions over a meta record, so a suite can
## drive them with clocks and documents it builds itself (restella_tests `cache/`). Nothing here touches the network;
## ReStellaSync runs the fetches through a Callable it is handed.
##
## Cache file names are the resource path with `/` turned into `_` (`schedules_2026-W51.json`), as the Python
## reference client does, plus `meta.json`: {rel: {"fetched_at": unix, "failed_at": unix, "revision": int}}.
##
## Schedule VARIANTS (World / Japan, station.yml `variants`): an index that lists `variants` publishes each under
## `schedules/<variant>/` (`schedules_world_2026-W51.json` here); the unprefixed files are the legacy Japanese
## timeline for old clients. Only the variant the client follows is fetched (`effective_variant`); an index with no
## `variants` (an older station, the test fixtures) is the flat layout as before.
class_name ReStellaCache
extends RefCounted

const INDEX := "schedules/index.json"
const STATION := "station.json"
const CATALOG := "catalog.json"
const FALLBACK_DEFAULT := "fallback.json"
const META_FILE := "meta.json"

## Responses larger than this are refused (protocol rule 8, "cap response sizes"). A published week is ~1.1 MB.
const MAX_BYTES := 8 * 1024 * 1024
## How old a copy may be before it is asked for again. The index is what says a new week exists, so it is the one
## asked most often; a published week only changes through an override with a higher `revision` (rule 5).
const INDEX_EVERY := 30 * 60
const WEEK_EVERY := 3 * 3600
const STATIC_EVERY := 6 * 3600
## After a failed fetch, wait this long before trying that file again, so a dead network is not hammered.
const RETRY_AFTER := 10 * 60


static func default_dir() -> String:
	return "user://restella/cache"


## HTTPS only; plain HTTP is accepted for localhost development, as the protocol allows.
static func is_allowed_base(url: String) -> bool:
	var u := url.strip_edges().to_lower()
	if u.begins_with("https://"):
		return u.length() > "https://".length()
	for local: String in ["http://localhost", "http://127.0.0.1"]:
		if u == local or u.begins_with(local + "/") or u.begins_with(local + ":"):
			return true
	return false


static func file_for(dir: String, rel: String) -> String:
	return dir.path_join(rel.replace("/", "_"))


static func week_rel(week_id: String, variant: String = "") -> String:
	if variant.is_empty():
		return "schedules/%s.json" % week_id
	return "schedules/%s/%s.json" % [variant, week_id]


## A variant id the index may name: the station's own pattern, so a server cannot steer a path with it.
static func is_variant_id(v: String) -> bool:
	var re := RegEx.create_from_string("^[a-z0-9][a-z0-9_]{0,15}$")
	return re.search(v) != null


## The index's variants ({id: {name, languages, weeks, fallback}}), only the well-named ones; {} for a flat index.
static func variants(index: Dictionary) -> Dictionary:
	var out := {}
	var v: Variant = index.get("variants", {})
	if v is Dictionary:
		for id: Variant in (v as Dictionary).keys():
			if is_variant_id(str(id)) and (v as Dictionary)[id] is Dictionary:
				out[str(id)] = (v as Dictionary)[id]
	return out


## The variant actually followed: `wanted` when the index publishes it, else the index's `default`, else its first;
## "" for a flat index (no variants).
static func effective_variant(index: Dictionary, wanted_variant: String) -> String:
	var vs := variants(index)
	if vs.is_empty():
		return ""
	if vs.has(wanted_variant):
		return wanted_variant
	var d := str(index.get("default", ""))
	if vs.has(d):
		return d
	var ids: Array = vs.keys()
	ids.sort()
	return str(ids[0])


static func is_week_rel(rel: String) -> bool:
	return rel.begins_with("schedules/") and rel != INDEX and ReStellaSchedule.week_start(
		rel.get_file().get_basename()) >= 0


## The fallback the index names. A name that is not a plain `*.json` file (a path, `..`) is ignored: the index is
## data from a server and must not steer a write outside the cache.
static func fallback_rel(index: Dictionary, variant: String = "") -> String:
	var src: Dictionary = variants(index).get(variant, index) if not variant.is_empty() else index
	var name := str(src.get("fallback", FALLBACK_DEFAULT))
	if name.contains("/") or name.contains("\\") or name.contains("..") or not name.ends_with(".json"):
		name = FALLBACK_DEFAULT
	return "schedules/" + (variant + "/" if not variant.is_empty() else "") + name


## Everything a client wants besides the index: the station, the catalog, the fallback, and this week and the next
## when the index lists them (an unlisted week is not published yet and would only 404).
## `variant` is the one followed (effective_variant); "" for a flat index.
static func wanted(now: int, index: Dictionary, variant: String = "") -> PackedStringArray:
	var out := PackedStringArray([STATION, CATALOG, fallback_rel(index, variant)])
	var src: Dictionary = variants(index).get(variant, index) if not variant.is_empty() else index
	var listed: Variant = src.get("weeks", [])
	for week: String in ReStellaSchedule.week_ids(now):
		if listed is Array and (listed as Array).has(week):
			out.append(week_rel(week, variant))
	return out


static func period(rel: String) -> int:
	if rel == INDEX:
		return INDEX_EVERY
	if is_week_rel(rel):
		return WEEK_EVERY
	return STATIC_EVERY


## Whether `rel` should be fetched now, given the meta record. A copy never fetched is due; one that failed recently
## waits RETRY_AFTER; otherwise it is due once older than its period. `force` skips the age test, not the backoff.
static func is_due(rel: String, meta: Dictionary, now: int, force: bool = false) -> bool:
	var rec: Dictionary = meta.get(rel, {}) if meta.get(rel) is Dictionary else {}
	var failed := int(rec.get("failed_at", 0))
	var fetched := int(rec.get("fetched_at", 0))
	if failed > fetched and now - failed < RETRY_AFTER:
		return false
	if fetched <= 0 or force:
		return true
	return now - fetched >= period(rel)


## "" when `data` is a usable document for `rel`, else why not. Unknown optional fields are ignored (rule 1).
static func validate(rel: String, data: Variant) -> String:
	if not data is Dictionary:
		return "not a JSON object"
	var d: Dictionary = data
	if d.has("protocol_version") and int(d["protocol_version"]) != ReStellaSchedule.PROTOCOL_VERSION:
		return "unsupported protocol version %s" % str(d["protocol_version"])
	if rel == INDEX:
		if not d.has("protocol_version"):
			return "the index carries no protocol_version"
		if not d.get("weeks") is Array:
			return "the index lists no weeks"
	elif rel == CATALOG:
		if not d.get("items") is Array:
			return "the catalog has no items"
	elif rel == STATION:
		if not d.get("name") is String:
			return "the station has no name"
	elif rel == ReStellaPlaza.INDEX:
		if not d.get("plazas") is Array:
			return "the plaza index lists no plazas"
	elif rel.begins_with("schedules/"):
		if not d.get("entries") is Array:
			return "the schedule has no entries"
	return ""


## Whether a fresh copy of a weekly schedule replaces the cached one: not when the cache holds a HIGHER revision
## (rule 5: a higher revision replaces; a stale mirror must not roll one back).
static func accept(rel: String, cached: Dictionary, fresh: Dictionary) -> bool:
	if not is_week_rel(rel) or cached.is_empty():
		return true
	return int(fresh.get("revision", 0)) >= int(cached.get("revision", 0))


## Bytes as JSON, or null when too big or not JSON.
static func parse(bytes: PackedByteArray) -> Variant:
	if bytes.is_empty() or bytes.size() > MAX_BYTES:
		return null
	var json := JSON.new()
	if json.parse(bytes.get_string_from_utf8()) != OK:
		return null
	return json.data


## Write one response, atomically (rule 2): a torn write would leave the next offline start with no schedule.
static func store(dir: String, rel: String, bytes: PackedByteArray) -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	return AtomicFile.write_bytes(file_for(dir, rel), bytes, "ReStellaCache")


static func load_doc(dir: String, rel: String) -> Dictionary:
	var path := file_for(dir, rel)
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = parse(FileAccess.get_file_as_bytes(path))
	return data if data is Dictionary else {}


static func load_meta(dir: String) -> Dictionary:
	var path := dir.path_join(META_FILE)
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


static func save_meta(dir: String, meta: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	return AtomicFile.write_text(dir.path_join(META_FILE), JSON.stringify(meta, "\t"), "ReStellaCache")


## Drop the cached weeks that ended before this one. Returns how many were removed.
static func prune(dir: String, now: int) -> int:
	var this_week := ReStellaSchedule.week_start(ReStellaSchedule.iso_week_id(now))
	var n := 0
	for f: String in DirAccess.get_files_at(dir):
		if not f.begins_with("schedules_"):
			continue
		# The week is the last part of the name, after a variant's prefix ("schedules_world_2026-W51.json").
		var start := ReStellaSchedule.week_start(f.get_basename().get_slice("_", f.get_basename().get_slice_count("_") - 1))
		if start >= 0 and start < this_week:
			if DirAccess.remove_absolute(dir.path_join(f)) == OK:
				n += 1
	return n


## Everything the cache holds that a client reads, for `now`, in the variant asked for (effective_variant decides
## which one that is): {"index", "station", "catalog": {id: manifest}, "weeks": [docs], "fallback",
## "has_schedule": bool, "variant": String, "plazas": [{id, start, end, xml}]}
## `has_schedule` is false when no week and no fallback is cached: the pamphlet then says nothing was received yet.
static func bundle(dir: String, now: int, wanted_variant: String = "") -> Dictionary:
	var index := load_doc(dir, INDEX)
	var variant := effective_variant(index, wanted_variant)
	var catalog := {}
	for m: Variant in load_doc(dir, CATALOG).get("items", []):
		if m is Dictionary and not str((m as Dictionary).get("id", "")).is_empty():
			catalog[str((m as Dictionary)["id"])] = m
	var weeks: Array = []
	for week: String in ReStellaSchedule.week_ids(now):
		var doc := load_doc(dir, week_rel(week, variant))
		if not doc.is_empty():
			weeks.append(doc)
	var fallback := load_doc(dir, fallback_rel(index, variant))
	return {"index": index, "station": load_doc(dir, STATION), "catalog": catalog, "weeks": weeks,
		"fallback": fallback, "has_schedule": not weeks.is_empty() or not fallback.is_empty(), "variant": variant,
		"plazas": plazas(dir, now)}


## The Event Plaza buildings the cache holds for `now` (Go Data.Plazas): every plaza of the cached plaza index still
## wanted (ReStellaPlaza.wanted), as {id, start, end, xml, ...}; `xml` is the cached file only when it hashes to the
## index's sha256, else empty: such a building is never shown (ReStellaPlaza.on_air), its organiser lines still are.
static func plazas(dir: String, now: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Dictionary in ReStellaPlaza.wanted(load_doc(dir, ReStellaPlaza.INDEX), now):
		var path := file_for(dir, str(p["url"]))
		var xml := FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
		p["xml"] = xml if ReStellaPlaza.verified(xml, str(p["sha256"])) else PackedByteArray()
		out.append(p)
	return out
