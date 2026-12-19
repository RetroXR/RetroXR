## restella_tests -- the reStella View client inside RetroXR: schedule, local matching, statuses, the pamphlet.
##
##   "$godot" --headless --path RetroXR res://Tests/restella_tests.tscn
##
## Every number below was produced by Python's own isocalendar/timestamp, not by this code. Local files are built
## in a temp folder; nothing of the player's is read or written.
extends "res://Tests/test_suite.gd"

const SCHED := preload("res://Scripts/Data/satellaview/restella/restella_schedule.gd")
const LOCAL := preload("res://Scripts/Data/satellaview/restella/restella_local.gd")
const STATUS := preload("res://Scripts/Data/satellaview/restella/restella_status.gd")
const PAMPHLET := preload("res://Scripts/Data/satellaview/restella/restella_pamphlet.gd")
const EPUB := preload("res://Scripts/Data/epub/epub_package.gd")

const T_2026_W51 := 1797709200   # 2026-12-19T19:40:00Z
const MONDAY_W51 := 1797206400   # 2026-12-14T00:00:00Z


func _ready() -> void:
	suite_tag = "restella"
	get_tree().create_timer(60.0).timeout.connect(func() -> void:
		push_error("[restella] TIMEOUT")
		get_tree().quit(1))
	_schedule_cases()
	_local_cases()
	_status_cases()
	_pamphlet_cases()
	_finish()


# ---- schedule ----

func _entry(slot: String, start: int, end: int, title: String, extra: Dictionary = {}) -> Dictionary:
	var e := {"id": "%s-%d" % [slot, start], "start": SCHED.format_ts(start), "end": SCHED.format_ts(end), "slot": slot,
		"content_id": "c_" + title.to_lower().replace(" ", "_"), "title": title, "category": "x", "source": "auto"}
	e.merge(extra, true)
	return e


func _schedule_cases() -> void:
	_eq(SCHED.parse_ts("2026-12-19T19:40:00Z"), T_2026_W51, "schedule/parse_ts reads a protocol timestamp")
	_eq(SCHED.parse_ts("2026-12-19 19:40:00"), -1, "schedule/parse_ts refuses another shape")
	_eq(SCHED.parse_ts("2026-12-19T19:40:00+01:00"), -1, "schedule/parse_ts refuses an offset (the protocol is UTC only)")
	_eq(SCHED.format_ts(T_2026_W51), "2026-12-19T19:40:00Z", "schedule/format_ts is parse_ts's inverse")
	_eq(SCHED.iso_week_id(T_2026_W51), "2026-W51", "schedule/ISO week of a Saturday")
	_eq(SCHED.iso_week_id(1797811199), "2026-W51", "schedule/Sunday 23:59:59 is still the same week")
	_eq(SCHED.iso_week_id(1797811200), "2026-W52", "schedule/Monday 00:00 starts the next")
	_eq(SCHED.iso_week_id(1798761600), "2026-W53", "schedule/1 Jan 2027 is week 53 of 2026 (the year of the Thursday)")
	_eq(SCHED.iso_week_id(1609675200), "2020-W53", "schedule/3 Jan 2021 is week 53 of 2020")
	_eq(SCHED.iso_week_id(1735516800), "2025-W01", "schedule/30 Dec 2024 is week 1 of 2025")
	_eq(SCHED.week_ids(T_2026_W51), PackedStringArray(["2026-W51", "2026-W52"]), "schedule/a client keeps this week and the next")
	_eq(SCHED.week_start("2026-W51"), MONDAY_W51, "schedule/week_start is Monday 00:00 UTC")
	_eq(SCHED.week_start("2027-W01"), 1799020800, "schedule/week 1 of 2027 starts on 4 Jan")
	_eq(SCHED.week_start("nonsense"), -1, "schedule/week_start refuses a bad id")
	for t: int in [T_2026_W51, 1798761600, 1609675200, 1735516800, 1609408800]:
		_eq(SCHED.iso_week_id(SCHED.week_start(SCHED.iso_week_id(t))), SCHED.iso_week_id(t), "schedule/week_start round-trips %d" % t)

	var doc := {"protocol_version": 1, "entries": [
		_entry("a", MONDAY_W51, MONDAY_W51 + 1200, "One"),
		_entry("a", MONDAY_W51 + 1200, MONDAY_W51 + 2400, "Two"),
		_entry("b", MONDAY_W51, MONDAY_W51 + 600, "Other"),
		{"start": "garbage", "end": "x", "title": "bad"},
		_entry("a", MONDAY_W51 + 5000, MONDAY_W51 + 4000, "Backwards"),
	]}
	var r: Dictionary = SCHED.resolve(MONDAY_W51 + 100, [doc], {})
	var entries: Array[Dictionary] = r["entries"]
	_eq(entries.size(), 3, "schedule/unreadable and backwards entries are dropped")
	_ok(not bool(r["fallback"]), "schedule/a covering week is not the fallback")
	_eq(str(SCHED.current(entries, "a", MONDAY_W51 + 100).get("title", "")), "One", "schedule/current in slot a")
	_eq(str(SCHED.current(entries, "b", MONDAY_W51 + 100).get("title", "")), "Other", "schedule/slots are parallel timelines")
	_eq(str(SCHED.current(entries, "a", MONDAY_W51 + 1200).get("title", "")), "Two", "schedule/an entry ends exclusively, the next starts")
	_ok(SCHED.current(entries, "b", MONDAY_W51 + 700).is_empty(), "schedule/off air after the last entry of a slot")
	_eq(SCHED.upcoming(entries, "a", MONDAY_W51 + 100, 5).size(), 1, "schedule/upcoming lists what starts later")
	_eq(SCHED.slots_in(entries), PackedStringArray(["a", "b"]), "schedule/slots in first-seen order")
	_eq(SCHED.content_ids(entries).size(), 3, "schedule/content ids once each")
	var other := {"protocol_version": 2, "entries": [_entry("z", MONDAY_W51, MONDAY_W51 + 60, "Future")]}
	_eq((SCHED.resolve(MONDAY_W51 + 10, [other], {})["entries"] as Array).size(), 0, "schedule/an unknown protocol version is ignored")

	# The looping fallback: a 7-day document anchored somewhere in the past, mapped onto the current seven days.
	var anchor := 1609459200 # 2021-01-01T00:00:00Z
	var fb := {"protocol_version": 1, "kind": "fallback", "loop": true, "start": SCHED.format_ts(anchor), "entries": [
		_entry("a", anchor + 3600, anchor + 7200, "Loop A"), _entry("a", anchor + 7200, anchor + 10800, "Loop B")]}
	var now := anchor + 5 * 7 * 86400 + 4000   # five loops later, 4000 s into the loop
	var f: Dictionary = SCHED.resolve(now, [], fb)
	_ok(bool(f["fallback"]), "schedule/no week covers now: the fallback is used")
	_eq(str(SCHED.current(f["entries"], "a", now).get("title", "")), "Loop A", "schedule/the loop is shifted onto the current week")
	_eq(SCHED.parse_ts(str((SCHED.current(f["entries"], "a", now))["start"])), anchor + 5 * 7 * 86400 + 3600, "schedule/the shifted start is the loop's offset")
	var stale := {"protocol_version": 1, "entries": [_entry("a", anchor, anchor + 60, "Old")]}
	_ok(bool(SCHED.resolve(now, [stale], fb)["fallback"]), "schedule/only past weeks cached: still the fallback")


# ---- local files ----

func _tmp_dir() -> String:
	var d := OS.get_cache_dir().path_join("restella_tests_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(d)
	return d


func _write(path: String, data: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(data)
	f.close()


func _rom(seed_byte: int, size: int = 4096) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(size)
	for i in size:
		b[i] = (i * 7 + seed_byte) & 0xFF
	return b


func _sha(data: PackedByteArray) -> String:
	return LOCAL.digest(data, HashingContext.HASH_SHA256)


func _local_cases() -> void:
	var rom := _rom(3)
	var headered := PackedByteArray()
	headered.resize(512)
	headered.append_array(rom)
	_eq(LOCAL.normalize(headered), rom, "local/a 512-byte copier header is stripped")
	_eq(LOCAL.normalize(rom), rom, "local/a headerless dump is left alone")
	_eq(_sha(headered), _sha(rom), "local/headered and headerless dumps hash the same")

	var dir := _tmp_dir()
	_write(dir.path_join("sub/whatever name.sfc"), rom)
	_write(dir.path_join("other.bs"), _rom(9))
	_write(dir.path_join("notes.txt"), PackedByteArray([1, 2, 3]))
	var zp := dir.path_join("pack.zip")
	var z := ZIPPacker.new()
	z.open(zp)
	z.start_file("inside/Zipped Game.smc")
	z.write_file(headered_of(_rom(5)))
	z.close_file()
	z.close()
	var found: Dictionary = LOCAL.scan(PackedStringArray([dir]))
	var by_hash: Dictionary = found["by_hash"]
	_ok(by_hash.has(_sha(rom)), "local/a renamed ROM in a sub folder is found by hash")
	_ok(by_hash.has(_sha(_rom(5))), "local/a headered ROM inside a ZIP is found by hash, header ignored")
	_eq(str((by_hash[_sha(_rom(5))] as Dictionary).get("member", "")), "inside/Zipped Game.smc", "local/the ZIP member is remembered")
	_ok(not by_hash.has(_sha(PackedByteArray([1, 2, 3]))), "local/a .txt is never read as a ROM")
	_ok((found["by_stem"] as Dictionary).has("whatever name"), "local/names are indexed too, for the found-but-different verdict")
	_eq(LOCAL.scan(PackedStringArray([dir.path_join("nope")]))["by_hash"].size(), 0, "local/a missing folder is an empty scan")
	_rm(dir)


func headered_of(rom: PackedByteArray) -> PackedByteArray:
	var h := PackedByteArray()
	h.resize(512)
	h.append_array(rom)
	return h


func _rm(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	d.list_dir_begin()
	var n := d.get_next()
	while not n.is_empty():
		var p := dir.path_join(n)
		if d.current_is_dir():
			_rm(p)
		else:
			DirAccess.remove_absolute(p)
		n = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(dir)


# ---- statuses ----

func _manifest(id: String, name: String, data: PackedByteArray) -> Dictionary:
	return {"id": id, "title": name, "region": "NTSC-J", "revision": "1",
		"files": [{"role": "rom", "name": name + ".sfc", "sha256": _sha(data),
			"sha1": LOCAL.digest(data, HashingContext.HASH_SHA1), "crc32": "00000000", "source": "user_provided"}]}


func _status_cases() -> void:
	var have := _rom(11)
	var other := _rom(12)
	var dir := _tmp_dir()
	_write(dir.path_join("Have.sfc"), have)
	_write(dir.path_join("Different.sfc"), _rom(99))   # same NAME as a manifest, other hash
	var local: Dictionary = LOCAL.scan(PackedStringArray([dir]))

	var ok_r: Dictionary = STATUS.check_rom(_manifest("have", "Have", have), local)
	_eq(int(ok_r["state"]), STATUS.State.VERIFIED, "status/a file with the published hash is VERIFIED")
	_eq(str((ok_r["files"][0] as Dictionary)["path"]).get_file(), "Have.sfc", "status/the verified file's path is kept")
	var diff_r: Dictionary = STATUS.check_rom(_manifest("diff", "Different", other), local)
	_eq(int(diff_r["state"]), STATUS.State.FOUND, "status/same name, other hash: FOUND but not VERIFIED")
	var miss_r: Dictionary = STATUS.check_rom(_manifest("gone", "Nowhere", _rom(13)), local)
	_eq(int(miss_r["state"]), STATUS.State.MISSING, "status/nothing like it: MISSING")
	_eq(str(miss_r["region"]), "NTSC-J", "status/a missing programme is described by its region")

	var m3 := _manifest("both", "Have", have)
	(m3["files"] as Array).append((_manifest("x", "Nowhere", _rom(14))["files"] as Array)[0])
	_eq(int(STATUS.check_rom(m3, local)["state"]), STATUS.State.MISSING, "status/a programme is as bad as its worst file")

	var interlude := {"id": "int", "title": "Station Interlude", "files": []}
	_ok((STATUS.check_schedule(PackedStringArray(["int"]), {"int": interlude}, local)).is_empty(), "status/an interlude needs no file and is not listed")

	var m_romm := _manifest("remote", "Remote", _rom(15))
	var sha1 := str((m_romm["files"][0] as Dictionary)["sha1"])
	var rr: Dictionary = STATUS.check_rom(m_romm, local, {sha1: 77})
	_eq(int(rr["state"]), STATUS.State.VERIFIED, "status/a hash RomM holds is VERIFIED")
	_eq(int(rr["origin"]), STATUS.Origin.ROMM, "status/and its origin says RomM")

	var results: Array[Dictionary] = STATUS.check_schedule(PackedStringArray(["have", "diff", "gone", "remote"]),
		{"have": _manifest("have", "Have", have), "diff": _manifest("diff", "Different", other),
		"gone": _manifest("gone", "Nowhere", _rom(13)), "remote": m_romm}, local, {sha1: 77})
	var s: Dictionary = STATUS.summary(results)
	_eq([s["verified"], s["found"], s["missing"], s["total"]], [2, 1, 1, 4], "status/summary counts each verdict")
	_eq(STATUS.boot_warning(results), "Some ROMs required for this schedule are missing. The program will still start, but some content may be unavailable.",
		"status/the boot line is the one sentence, with no list")
	_ok(not STATUS.boot_warning(results).contains("Nowhere"), "status/the boot line names no ROM")
	var only_ok: Array[Dictionary] = [ok_r, diff_r, rr]
	_eq(STATUS.boot_warning(only_ok), "", "status/nothing missing: no warning (found and RomM-served count as present)")
	var plan: Dictionary = STATUS.plan(results)
	_eq(plan["romm"], [77], "status/plan: RomM-held programmes are on-demand downloads")
	_eq((plan["describe"] as Array).size(), 1, "status/plan: the rest is described, never located")
	_eq(str((plan["describe"][0] as Dictionary)["title"]), "Nowhere", "status/the description carries the programme title")

	# BIOS
	var sys := _tmp_dir()
	_eq(int(STATUS.check_bios(sys)["state"]), STATUS.State.MISSING, "bios/no file: MISSING")
	var bios := PackedByteArray()
	bios.resize(0x100000)
	var title := "Satellaview BS-X".to_ascii_buffer()
	for i in title.size():
		bios[0x7FC0 + i] = title[i]
	_write(sys.path_join("BS-X.bin"), bios)
	_eq(int(STATUS.check_bios(sys)["state"]), STATUS.State.VERIFIED, "bios/1 MiB with the BS-X header: VERIFIED")
	_eq(int(STATUS.check_bios(sys, _sha(bios))["state"]), STATUS.State.VERIFIED, "bios/a pinned hash that matches: VERIFIED")
	_eq(int(STATUS.check_bios(sys, "00".repeat(32))["state"]), STATUS.State.FOUND, "bios/a pinned hash that differs: FOUND, not verified")
	_write(sys.path_join("BS-X.bin"), _rom(1, 2048))
	_eq(int(STATUS.check_bios(sys)["state"]), STATUS.State.FOUND, "bios/the wrong file under the right name: FOUND")
	_write(sys.path_join("BS-X.bin"), headered_of(bios))
	_eq(int(STATUS.check_bios(sys)["state"]), STATUS.State.VERIFIED, "bios/a copier header is ignored")
	_rm(sys)
	_rm(dir)


# ---- the pamphlet ----

func _pamphlet_cases() -> void:
	var station := {"name": "reStella View", "slogan": "One station. One sky. One community.",
		"slots": [{"id": "a", "name": "Broadcast <Station> & Co"}, {"id": "b", "name": "News Wall"}]}
	var now := MONDAY_W51 + 3600
	var entries: Array[Dictionary] = []
	entries.append(_entry("a", now - 600, now + 600, "Now Playing"))
	entries.append(_entry("a", now + 600, now + 1200, "Up Next"))
	entries.append(_entry("b", now - 100, now + 900, "Wall Show"))
	entries.append(_entry("a", MONDAY_W51 + 86400 + 7200, MONDAY_W51 + 86400 + 9000, "Christmas Marathon", {"source": "event"}))
	entries.append(_entry("a", MONDAY_W51 + 86400 + 9000, MONDAY_W51 + 86400 + 10800, "Zelda Part", {"source": "series", "series": {"id": "z", "part": 2, "parts": 4}}))
	entries.append(_entry("b", MONDAY_W51 + 2 * 86400 + 32400, MONDAY_W51 + 2 * 86400 + 36000, "Live Game", {"daypart": "soundlink"}))
	entries.append(_entry("a", MONDAY_W51 + 3 * 86400, MONDAY_W51 + 3 * 86400 + 1200, "Ordinary Filler"))
	entries.append(_entry("a", MONDAY_W51 + 7 * 86400 + 3600, MONDAY_W51 + 7 * 86400 + 7200, "Next Week Premiere", {"source": "premiere"}))

	entries = SCHED.entries_of({"entries": entries})
	var ch: Array[Dictionary] = PAMPHLET.chapters(station, entries, now, 0)
	_eq(ch.size(), 3, "pamphlet/a front page, this week and next week")
	_eq(str(ch[1]["title"]), "This week: week 51", "pamphlet/the second chapter is this week")
	_eq(str(ch[2]["title"]), "Next week: week 52", "pamphlet/the third is the week behind it")
	var front := str(ch[0]["xhtml"])
	_ok(front.contains("<b>Now Playing</b> until 01:10"), "pamphlet/each building shows what is on air and when it ends")
	_ok(front.contains("01:10  Up Next"), "pamphlet/and what comes next")
	_ok(front.contains("Broadcast &lt;Station&gt; &amp; Co"), "pamphlet/building names are XML-escaped")
	var wk := str(ch[1]["xhtml"])
	_ok(wk.contains("Christmas Marathon"), "pamphlet/an event is listed")
	_ok(wk.contains("Zelda Part") and wk.contains("[part 2 of 4]"), "pamphlet/a series part says which part")
	_ok(wk.contains("Live Game") and wk.contains("[SoundLink]"), "pamphlet/the SoundLink hour is listed")
	_ok(not wk.contains("Ordinary Filler"), "pamphlet/ordinary programming is not (it is ~400 entries a day)")
	_ok(wk.contains("Tuesday 15 Dec"), "pamphlet/days are named")
	_ok(str(ch[2]["xhtml"]).contains("Next Week Premiere") and str(ch[2]["xhtml"]).contains("[premiere]"), "pamphlet/next week's premiere is on the last page")
	_ok(not str(ch[2]["xhtml"]).contains("Christmas Marathon"), "pamphlet/and this week's event is not repeated there")

	var plus1: Array[Dictionary] = PAMPHLET.chapters(station, entries, now, 60)
	_ok(str(plus1[0]["xhtml"]).contains("until 02:10") and str(plus1[0]["xhtml"]).contains("UTC+1"), "pamphlet/times follow the reader's zone and say which")
	_eq(PAMPHLET.zone_label(-330), "UTC-5:30", "pamphlet/a half-hour zone is spelled out")
	_eq(PAMPHLET.zone_label(0), "UTC", "pamphlet/UTC is UTC")
	_ok(str(PAMPHLET.chapters(station, entries, now, 0, {"fallback": true})[0]["xhtml"]).contains("fallback loop"), "pamphlet/the fallback is declared on the front page")
	_ok(str(PAMPHLET.chapters(station, entries, now, 0, {"offline": true})[0]["xhtml"]).contains("Offline"), "pamphlet/an offline guide says so")
	_ok(str(PAMPHLET.chapters(station, [] as Array[Dictionary], now, 0)[1]["xhtml"]).contains("Nothing special is announced yet"), "pamphlet/an empty week says nothing is announced")

	# The file: a real EPUB, read back by the book pipeline's own reader.
	var dir := _tmp_dir()
	var path := dir.path_join("guide.epub")
	_ok(PAMPHLET.refresh(station, entries, now, 0, {}, path), "pamphlet/refresh writes the file")
	var pkg := EPUB.new()
	_ok(pkg.open(path), "pamphlet/the EpubPackage reads it back", str(pkg.error))
	_eq(pkg.spine.size(), 3, "pamphlet/three chapters in reading order")
	_ok(pkg.title.contains("programme guide"), "pamphlet/the book has a title")
	_ok(pkg.chapter_text(0).contains("Now Playing"), "pamphlet/the first chapter's text is the front page")
	var before := FileAccess.get_modified_time(path)
	_ok(PAMPHLET.refresh(station, entries, now + 600, 0, {}, path), "pamphlet/a refresh over an existing guide succeeds")
	_ok(not FileAccess.file_exists(path + ".part"), "pamphlet/no half-written file is left")
	_ok(FileAccess.get_modified_time(path) >= before, "pamphlet/the guide is rewritten in place (the book's page cache keys on its mtime)")
	_ok(not PAMPHLET.write_epub(dir.path_join("empty.epub"), "t", [] as Array[Dictionary]), "pamphlet/no chapters, no file")
	_ok(not PAMPHLET.write_epub("/proc/nope/guide.epub", "t", ch), "pamphlet/an unwritable place fails cleanly")
	_rm(dir)
	_eq(PAMPHLET.default_path(), "user://restella/restella_programme_guide.epub", "pamphlet/one path, so a saved room finds its guide again")
