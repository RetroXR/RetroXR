## ReStellaSchedule -- the reStella View station's schedule, read the way its protocol says.
##
## reStella View (https://github.com/XargonWan/reStella-View, wiki page "Protocol") publishes one global
## Satellaview-style schedule as static JSON, every timestamp UTC. This file is the pure part of RetroXR's client:
## ISO weeks, the entries on air, the looping fallback when no week covers `now`. It touches no network and no
## file, so a suite can drive it with documents it builds itself (restella_tests).
class_name ReStellaSchedule
extends RefCounted

const BASE_URL := "https://xargonwan.github.io/reStella-View/api/v1"
const PROTOCOL_VERSION := 1
const DAY := 86400
const WEEK := 7 * DAY


## "2026-12-24T18:00:00Z" -> unix seconds. -1 when it is not exactly that shape.
static func parse_ts(text: String) -> int:
	var rx := RegEx.new()
	rx.compile("^(\\d{4})-(\\d{2})-(\\d{2})T(\\d{2}):(\\d{2}):(\\d{2})Z$")
	var m := rx.search(text)
	if m == null:
		return -1
	return Time.get_unix_time_from_datetime_dict({
		"year": int(m.get_string(1)), "month": int(m.get_string(2)), "day": int(m.get_string(3)),
		"hour": int(m.get_string(4)), "minute": int(m.get_string(5)), "second": int(m.get_string(6)),
	})


static func format_ts(unix: int) -> String:
	var d := Time.get_datetime_dict_from_unix_time(unix)
	return "%04d-%02d-%02dT%02d:%02d:%02dZ" % [d["year"], d["month"], d["day"], d["hour"], d["minute"], d["second"]]


## ISO 8601 week of a UTC instant, "2026-W51": the week belongs to the year of its THURSDAY.
static func iso_week_id(unix: int) -> String:
	var day := floori(float(unix) / DAY)
	# 1970-01-01 was a Thursday, so with Monday = 0 the weekday is (day + 3) % 7.
	var weekday := posmod(day + 3, 7)
	var thursday := day - weekday + 3
	var year: int = Time.get_date_dict_from_unix_time(thursday * DAY)["year"]
	var jan1 := floori(float(Time.get_unix_time_from_datetime_dict({"year": year, "month": 1, "day": 1,
		"hour": 0, "minute": 0, "second": 0})) / DAY)
	return "%04d-W%02d" % [year, (thursday - jan1) / 7 + 1]


## The weeks a client keeps: the one `now` is in, and the one after it.
static func week_ids(now: int) -> PackedStringArray:
	return PackedStringArray([iso_week_id(now), iso_week_id(now + WEEK)])


## Monday 00:00 UTC of an ISO week id, or -1.
static func week_start(week_id: String) -> int:
	var rx := RegEx.new()
	rx.compile("^(\\d{4})-W(\\d{2})$")
	var m := rx.search(week_id)
	if m == null:
		return -1
	var year := int(m.get_string(1))
	# Jan 4th is always in week 1; back up to its Monday.
	var jan4 := floori(float(Time.get_unix_time_from_datetime_dict({"year": year, "month": 1, "day": 4,
		"hour": 0, "minute": 0, "second": 0})) / DAY)
	var monday1 := jan4 - posmod(jan4 + 3, 7)
	return (monday1 + (int(m.get_string(2)) - 1) * 7) * DAY


## One schedule document's entries with `s` / `e` (unix) added, bad ones dropped (a protocol client ignores
## what it cannot read). Entries are copied: a cached document is never edited.
static func entries_of(doc: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var raw: Variant = doc.get("entries", [])
	if not raw is Array:
		return out
	for item: Variant in raw:
		if not item is Dictionary:
			continue
		var e: Dictionary = (item as Dictionary).duplicate()
		var s := parse_ts(str(e.get("start", "")))
		var f := parse_ts(str(e.get("end", "")))
		if s < 0 or f <= s:
			continue
		e["s"] = s
		e["e"] = f
		out.append(e)
	return out


## What is on the clock: the entries of the weekly documents, or the fallback loop mapped onto the current
## seven days when no week covers `now`. {"entries": Array[Dictionary], "fallback": bool}
static func resolve(now: int, week_docs: Array, fallback_doc: Dictionary) -> Dictionary:
	var all: Array[Dictionary] = []
	for doc: Variant in week_docs:
		if doc is Dictionary and int((doc as Dictionary).get("protocol_version", PROTOCOL_VERSION)) == PROTOCOL_VERSION:
			all.append_array(entries_of(doc))
	var covers := false
	for e: Dictionary in all:
		if int(e["e"]) > now:
			covers = true
			break
	if covers or fallback_doc.is_empty():
		all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["s"]) < int(b["s"]))
		return {"entries": all, "fallback": not covers}
	var anchor := parse_ts(str(fallback_doc.get("start", "")))
	if anchor < 0:
		return {"entries": all, "fallback": true}
	var loop_start := anchor + floori(float(now - anchor) / WEEK) * WEEK
	var mapped: Array[Dictionary] = []
	for k in 2:
		for e: Dictionary in entries_of(fallback_doc):
			var shift := loop_start - anchor + k * WEEK
			var m: Dictionary = e.duplicate()
			m["s"] = int(e["s"]) + shift
			m["e"] = int(e["e"]) + shift
			m["start"] = format_ts(int(m["s"]))
			m["end"] = format_ts(int(m["e"]))
			mapped.append(m)
	mapped.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["s"]) < int(b["s"]))
	return {"entries": mapped, "fallback": true}


static func slot_of(entry: Dictionary) -> String:
	return str(entry.get("slot", "main"))


static func slots_in(entries: Array[Dictionary]) -> PackedStringArray:
	var seen := {}
	var out := PackedStringArray()
	for e: Dictionary in entries:
		var s := slot_of(e)
		if not seen.has(s):
			seen[s] = true
			out.append(s)
	return out


## The entry on air in a slot: `s <= now < e`. Empty when nothing is.
static func current(entries: Array[Dictionary], slot: String, now: int) -> Dictionary:
	for e: Dictionary in entries:
		if slot_of(e) == slot and int(e["s"]) <= now and now < int(e["e"]):
			return e
	return {}


## The next `count` entries of a slot that start after `now`, in order.
static func upcoming(entries: Array[Dictionary], slot: String, now: int, count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in entries:
		if slot_of(e) == slot and int(e["s"]) > now:
			out.append(e)
			if out.size() >= count:
				break
	return out


## Content ids that carry a game (every id the schedule can ask for, once), in first-air order.
static func content_ids(entries: Array[Dictionary]) -> PackedStringArray:
	var seen := {}
	var out := PackedStringArray()
	for e: Dictionary in entries:
		var id := str(e.get("content_id", ""))
		if not id.is_empty() and not seen.has(id):
			seen[id] = true
			out.append(id)
	return out
