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
const BIOSM := preload("res://Scripts/Data/satellaview/restella/restella_bios.gd")
const EPUB := preload("res://Scripts/Data/epub/epub_package.gd")
const XHTML := preload("res://Scripts/Data/epub/xhtml_to_bbcode.gd")
const CACHE := preload("res://Scripts/Data/satellaview/restella/restella_cache.gd")
const SYNC := preload("res://Scripts/Data/satellaview/restella/restella_sync.gd")
const ROMM := preload("res://Scripts/Data/satellaview/restella/restella_romm.gd")
const REFRESH := preload("res://Scripts/Data/satellaview/restella/restella_refresh.gd")
const SERVICE := preload("res://Scripts/Data/satellaview/restella/restella_service.gd")
const SJIS := preload("res://Scripts/Data/satellaview/restella/restella_sjis.gd")
const BSX := preload("res://Scripts/Data/satellaview/restella/restella_bsx_export.gd")
const TOWN := preload("res://Scripts/Data/satellaview/restella/restella_town.gd")
const PACK := preload("res://Scripts/Data/satellaview/restella/restella_pack.gd")
const LAUNCH := preload("res://Scripts/Data/satellaview/restella/restella_launch.gd")
const COMPANIONS := preload("res://Scripts/Data/satellaview/restella/restella_companions.gd")
const RECEIVE := preload("res://Scripts/Data/satellaview/restella/restella_receive.gd")
const PLAZA := preload("res://Scripts/Data/satellaview/restella/restella_plaza.gd")
const PLAZA_FIXTURES := "res://Tests/fixtures/restella_plaza"
const LIVE := preload("res://Scripts/Data/satellaview/restella/restella_live.gd")
const RECEIVE_SCREEN := preload("res://Scripts/Data/satellaview/restella/restella_receive_screen.gd")
const SVMEDIA := preload("res://Scripts/Data/satellaview/satellaview_media.gd")
const TOWN_FIXTURE := "res://Tests/fixtures/restella_town/town_fixture.json"
const TOWN_GOLDEN := "res://Tests/fixtures/restella_town/town_golden.json"
const EXPORT_FIXTURE := "res://Tests/fixtures/restella_town/export_fixture.json"
const EXPORT_GOLDEN := "res://Tests/fixtures/restella_town/export_golden.json"

## Every case below, counted: a group that stops running (a script error drops the rest of its function) fails here.
const EXPECTED_CASES := 885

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
	_bios_cases()
	_variant_cases()
	_cache_cases()
	_sync_cases()
	_memo_cases()
	_romm_cases()
	_panel_cases()
	_refresh_cases()
	_pack_cases()
	_msu_cases()
	_sjis_cases()
	_town_golden_cases()
	_six_buildings_cases()
	_export_golden_cases()
	_pack_dump_cases()
	_plaza_cases()
	_event_people_cases()
	_idle_cases()
	_bios_patch_cases()
	_bps_cases()
	_fan_bios_cases()
	_patched_cases()
	_plaza_line_cases()
	_end_clock_cases()
	_shop_cases()
	_live_cases()
	_town_cases()
	_receive_cases()
	_pick_cases()
	_media_cases()
	_clock_cases()
	await _service_cases()
	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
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
	var air: Array[Dictionary] = [{"content_id": "have", "s": 0, "e": 100}, {"content_id": "gone", "s": 0, "e": 100},
		{"content_id": "remote", "s": 0, "e": 100}, {"content_id": "diff", "s": 0, "e": 100}]
	_eq(STATUS.boot_warning(results, air, 50, true, true), "Not in your ROMs, so it can't be received now: Nowhere.",
		"status/the boot note names the programme on air that is missing")
	_eq(STATUS.boot_warning(results, air, 150, true, true), "", "status/nothing on air missing: no note (never the week)")
	var later: Array[Dictionary] = [{"content_id": "gone", "s": 200, "e": 300}]
	_eq(STATUS.boot_warning(results, later, 50, false, false), "", "status/a missing programme still to come says nothing")
	_ok(not STATUS.boot_warning(results, air, 50, true, true).contains("Remote"),
		"status/on demand: one on air only on RomM is left to its download row")
	_eq(STATUS.boot_warning(results, air, 50, false, true),
		"Not in your ROMs, so it can't be received now: Nowhere, Remote. Set RomM to On demand on the Satellaview card to fetch it.",
		"status/downloads off: the RomM one is named, with the hint to switch them on")
	_ok(STATUS.boot_warning(results, air, 50, false, false).ends_with("Connect RomM to fetch it from your own server."),
		"status/no RomM: the hint says to connect it")
	var many: Array[Dictionary] = []
	var many_air: Array[Dictionary] = []
	for i in 5:
		many.append({"id": "m%d" % i, "title": "T%d" % i, "state": STATUS.State.MISSING, "origin": STATUS.Origin.NONE})
		many_air.append({"content_id": "m%d" % i, "s": 0, "e": 100})
	_eq(STATUS.boot_warning(many, many_air, 50, true, true), "Not in your ROMs, so it can't be received now: T0, T1, T2 and 2 more.",
		"status/a long list is cut short")
	var only_ok: Array[Dictionary] = [ok_r, diff_r, rr]
	_eq(STATUS.boot_warning(only_ok, air, 50, true, true), "", "status/nothing missing: no warning (found and RomM-served count as present)")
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
	_ok(_plain(front).contains("Now Playing until 01:10"), "pamphlet/each building shows what is on air and when it ends")
	_ok(_plain(front).contains("01:10  Up Next"), "pamphlet/and what comes next")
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
	_ok(_plain(str(plus1[0]["xhtml"])).contains("until 02:10") and str(plus1[0]["xhtml"]).contains("UTC+1"), "pamphlet/times follow the reader's zone and say which")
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
	_theme_cases(station, entries, now)
	_stale_setting_cases()


# ---- a schedule chosen while a refresh is under way: the row says so, never the old schedule ----

func _stale_setting_cases() -> void:
	var rows := [["BIOS (required)", "ok"], ["Schedule", "World (the default)"]]
	_eq(STATUS.rows_for_setting(rows, "auto", "auto"), rows, "setting/rows made for the setting chosen are shown as they are")
	_eq(STATUS.rows_for_setting(rows, "auto", "jp"), [["BIOS (required)", "ok"], ["Schedule", "updating… (Japan)"]],
		"setting/a newer choice: the Schedule row says it is updating, to which schedule")
	_eq(STATUS.rows_for_setting(rows, "jp", "auto")[1], ["Schedule", "updating… (automatic)"], "setting/back to automatic too")


## The XHTML with its tags taken out: what a reader reads.
func _plain(xhtml: String) -> String:
	return RegEx.create_from_string("<[^>]+>").sub(xhtml, "", true)


# ---- the guide wears the station's look: night-blue paper, light ink, gold headings, the logo on the cover ----

func _theme_cases(station: Dictionary, entries: Array[Dictionary], now: int) -> void:
	var ch: Array[Dictionary] = PAMPHLET.chapters(station, entries, now, 0, {"variant_name": "World"})
	var front := str(ch[0]["xhtml"])
	_ok(front.contains("background-color:%s;color:%s" % [PAMPHLET.BG, PAMPHLET.FG]), "theme/the page is the site's night blue, in its light ink")
	_ok(front.contains("<h1 style=\"color:%s\">" % PAMPHLET.GOLD), "theme/headings are the site's gold")
	_ok(_plain(front).contains("World schedule"), "theme/the front page says which schedule it is")
	var bb := XHTML.convert(front)
	_ok(bb.contains("[color=%s]" % PAMPHLET.GOLD) and bb.contains("[color=%s]" % PAMPHLET.TIME), "theme/the book's reader draws the colours")
	_eq(bb.count("[color="), bb.count("[/color]"), "theme/every colour it opens it closes")
	_ok(not bb.contains("[color=%s]" % PAMPHLET.BG), "theme/the body's colours are the page, not a run of text")
	_eq(XHTML.style_color(" style=\"font-weight:bold; color: #FFF\""), "#ffffff", "theme/a three-digit colour is read, in any case")
	_eq(XHTML.style_color(" style=\"color: red\""), "", "theme/a named colour is left to the page's ink")
	_eq(XHTML.convert("<p><span style=\"color:#123456\">a<b>b</b></span>c</p>"), "[color=#123456]a[b]b[/b][/color]c",
		"theme/a colour wraps its element's content exactly")
	_eq(XHTML.convert("<h2 style=\"color:#ffdf53\">T</h2>", 10), "[font_size=14][color=#ffdf53]T[/color][/font_size]",
		"theme/a coloured heading nests inside its size")
	_eq(XHTML.convert("<p style=\"color:#111111\">open"), "[color=#111111]open[/color]", "theme/a colour left open is closed")
	_eq(XHTML.body_style("<html><body style=\"background-color:#090e27;color:#f5f6ff\"><p>x</p></body></html>"),
		{"background-color": "#090e27", "color": "#f5f6ff"}, "theme/the body's paper and ink are read")
	_eq(XHTML.body_style("<body><p>x</p></body>"), {}, "theme/a plain book sets neither")

	var dir := _tmp_dir()
	var path := dir.path_join("guide.epub")
	var cover := PAMPHLET.cover_png()
	_ok(cover.size() > 1000 and cover.slice(1, 4).get_string_from_ascii() == "PNG", "theme/the cover with the station's logo loads as a PNG")
	_ok(PAMPHLET.refresh(station, entries, now, 0, {}, path, cover), "theme/a guide with its cover is written")
	var pkg := EPUB.new()
	_ok(pkg.open(path), "theme/and read back", str(pkg.error))
	var img: Image = pkg.cover_image()
	_ok(img != null and img.get_width() > 0 and absf(float(img.get_width()) / img.get_height() - 0.65) < 0.01,
		"theme/the book's cover is the logo page, the EPUB page's shape")
	var colors: Dictionary = pkg.page_colors()
	_ok(colors.get("paper") == Color.html(PAMPHLET.BG) and colors.get("ink") == Color.html(PAMPHLET.FG),
		"theme/the reader prints it on the station's paper in its ink", str(colors))
	_ok(PAMPHLET.refresh(station, entries, now, 0, {}, dir.path_join("plain.epub")), "theme/no cover is still a guide")
	var plain := EPUB.new()
	_ok(plain.open(dir.path_join("plain.epub")) and plain.cover_image() == null, "theme/with no cover page")
	_rm(dir)


# ---- the cache: what is kept, and when it is asked for again ----

func _cache_cases() -> void:
	_ok(CACHE.is_allowed_base("https://xargonwan.github.io/reStella-View/api/v1"), "cache/https is allowed")
	_ok(not CACHE.is_allowed_base("http://xargonwan.github.io/reStella-View/api/v1"), "cache/plain http to a host is refused")
	_ok(CACHE.is_allowed_base("http://localhost:8000/api/v1"), "cache/plain http to localhost is allowed (development)")
	_ok(not CACHE.is_allowed_base("http://localhost.evil.example/api"), "cache/a host that only starts with localhost is not localhost")
	_ok(not CACHE.is_allowed_base("https://"), "cache/a scheme alone is no station")
	_eq(CACHE.file_for("/c", "schedules/2026-W51.json"), "/c/schedules_2026-W51.json", "cache/one flat file per resource")
	_ok(CACHE.is_week_rel("schedules/2026-W51.json"), "cache/a week file is recognised")
	_ok(not CACHE.is_week_rel(CACHE.INDEX) and not CACHE.is_week_rel("schedules/fallback.json"), "cache/the index and the fallback are not weeks")
	_eq(CACHE.fallback_rel({"fallback": "fallback.json"}), "schedules/fallback.json", "cache/the fallback the index names")
	_eq(CACHE.fallback_rel({"fallback": "../../evil.json"}), "schedules/fallback.json", "cache/an index cannot steer a write outside the cache")
	_eq(CACHE.fallback_rel({}), "schedules/fallback.json", "cache/no name: the protocol's default")

	var index := {"protocol_version": 1, "weeks": ["2026-W51", "2026-W52"], "fallback": "fallback.json"}
	_eq(CACHE.wanted(T_2026_W51, index), PackedStringArray(["station.json", "catalog.json", "schedules/fallback.json",
		"schedules/2026-W51.json", "schedules/2026-W52.json"]), "cache/station, catalog, fallback, this week and the next")
	var only_this := {"protocol_version": 1, "weeks": ["2026-W50", "2026-W51"]}
	_ok(not CACHE.wanted(T_2026_W51, only_this).has("schedules/2026-W52.json"), "cache/a week the index does not list is not asked for")

	var meta := {}
	_ok(CACHE.is_due(CACHE.INDEX, meta, T_2026_W51), "cache/never fetched: due")
	meta[CACHE.INDEX] = {"fetched_at": T_2026_W51 - 60}
	_ok(not CACHE.is_due(CACHE.INDEX, meta, T_2026_W51), "cache/the index a minute old: not due")
	_ok(CACHE.is_due(CACHE.INDEX, meta, T_2026_W51 + CACHE.INDEX_EVERY), "cache/the index past its period: due")
	_ok(CACHE.is_due(CACHE.INDEX, meta, T_2026_W51, true), "cache/forced: due whatever its age")
	meta[CACHE.STATION] = {"fetched_at": T_2026_W51 - CACHE.INDEX_EVERY}
	_ok(not CACHE.is_due(CACHE.STATION, meta, T_2026_W51), "cache/the station is asked for less often than the index")
	meta[CACHE.CATALOG] = {"fetched_at": T_2026_W51 - 9999, "failed_at": T_2026_W51 - 60}
	_ok(not CACHE.is_due(CACHE.CATALOG, meta, T_2026_W51, true), "cache/a recent failure backs off, even when forced")
	_ok(CACHE.is_due(CACHE.CATALOG, {CACHE.CATALOG: {"failed_at": T_2026_W51 - CACHE.RETRY_AFTER}}, T_2026_W51), "cache/the backoff ends")

	_eq(CACHE.validate(CACHE.INDEX, index), "", "cache/a good index validates")
	_ok(not CACHE.validate(CACHE.INDEX, {"weeks": []}).is_empty(), "cache/an index with no protocol_version is refused")
	_ok(CACHE.validate(CACHE.INDEX, {"protocol_version": 2, "weeks": []}).contains("unsupported"), "cache/an unknown protocol version is refused")
	_ok(not CACHE.validate("schedules/2026-W51.json", {"protocol_version": 1}).is_empty(), "cache/a schedule with no entries is refused")
	_ok(not CACHE.validate(CACHE.CATALOG, [1, 2]).is_empty(), "cache/a non-object is refused")
	_eq(CACHE.validate(CACHE.STATION, {"name": "x", "unknown_field": true}), "", "cache/unknown optional fields are ignored")
	var wk := "schedules/2026-W51.json"
	_ok(not CACHE.accept(wk, {"revision": 3}, {"revision": 2}), "cache/a lower revision never replaces a cached week")
	_ok(CACHE.accept(wk, {"revision": 2}, {"revision": 3}), "cache/a higher revision does")
	_ok(CACHE.accept(CACHE.STATION, {"revision": 3}, {"revision": 1}), "cache/revisions are a week's rule only")
	_ok(CACHE.parse(PackedByteArray()) == null, "cache/an empty body is not JSON")
	var big := PackedByteArray()
	big.resize(CACHE.MAX_BYTES + 1)
	_ok(CACHE.parse(big) == null, "cache/a body over the cap is refused")

	var dir := _tmp_dir()
	_ok(CACHE.store(dir, wk, JSON.stringify({"entries": []}).to_utf8_buffer()), "cache/store writes")
	_ok(not FileAccess.file_exists(CACHE.file_for(dir, wk) + ".part"), "cache/store leaves no staging file")
	CACHE.store(dir, "schedules/2026-W40.json", "{}".to_utf8_buffer())
	_eq(CACHE.prune(dir, T_2026_W51), 1, "cache/a week that has ended is pruned")
	_ok(FileAccess.file_exists(CACHE.file_for(dir, wk)), "cache/this week is kept")
	_ok(not CACHE.bundle(_tmp_dir(), T_2026_W51)["has_schedule"], "cache/an empty cache has no schedule")
	_rm(dir)


# ---- one refresh, against documents handed in (no network in a suite) ----

class FakeStation extends RefCounted:
	var docs := {}
	var asked: Array[String] = []
	var down := false
	func fetch(rel: String) -> Dictionary:
		asked.append(rel)
		if down:
			return {"ok": false, "error": "Connection lost"}
		if not docs.has(rel):
			return {"ok": false, "error": "HTTP 404"}
		var d: Variant = docs[rel]
		return {"ok": true, "bytes": d if d is PackedByteArray else JSON.stringify(d).to_utf8_buffer()}


## A console as ReStellaService sees it: only whether it is powered on.
class FakeHost extends RefCounted:
	var is_powered_on := true


## The player's RomM, faked: one entry (`record`, what /api/roms/<id> answers) and each file's bytes by file id. Every
## path asked is kept, so a case can say nothing but RomM API paths were requested.
class FakeRomm extends RefCounted:
	var rom_id := 0
	var record := {}
	var content := {}
	var asked: Array[String] = []
	func get_json(path: String) -> Dictionary:
		asked.append(path)
		if path != "/api/roms/%d" % rom_id:
			return {"ok": false, "error": "HTTP 404"}
		return {"ok": true, "data": record.duplicate(true), "error": ""}
	func download(path: String, dest: String, _limit: int) -> Dictionary:
		asked.append(path)
		var id := int(path.get_slice("file_ids=", 1))
		if not path.begins_with("/api/roms/%d/content/" % rom_id) or not content.has(id):
			return {"ok": false, "error": "HTTP 404"}
		var f := FileAccess.open(dest, FileAccess.WRITE)
		f.store_buffer(content[id])
		f.close()
		return {"ok": true, "error": ""}
	func api() -> Dictionary:
		return {"get_json": get_json, "download": download}


func _station_docs() -> Dictionary:
	return {
		CACHE.INDEX: {"protocol_version": 1, "weeks": ["2026-W51", "2026-W52"], "fallback": "fallback.json"},
		CACHE.STATION: {"protocol_version": 1, "name": "reStella View", "slots": []},
		CACHE.CATALOG: {"protocol_version": 1, "items": [{"id": "c_one", "title": "One", "files": []}]},
		"schedules/fallback.json": {"protocol_version": 1, "kind": "fallback", "start": "2021-01-01T00:00:00Z", "entries": []},
		"schedules/2026-W51.json": {"protocol_version": 1, "revision": 1, "entries": [_entry("a", MONDAY_W51, MONDAY_W51 + 60, "One")]},
		"schedules/2026-W52.json": {"protocol_version": 1, "revision": 1, "entries": []},
	}


func _sync_cases() -> void:
	var dir := _tmp_dir()
	var st := FakeStation.new()
	st.docs = _station_docs()
	var r: Dictionary = SYNC.run(dir, T_2026_W51, st.fetch)
	_ok(bool(r["ok"]), "sync/a first refresh succeeds", str(r))
	_eq(st.asked[0], CACHE.INDEX, "sync/the index is asked for first")
	_eq((r["fetched"] as Array).size(), 6, "sync/everything is fetched the first time")
	var b: Dictionary = CACHE.bundle(dir, T_2026_W51)
	_ok(bool(b["has_schedule"]) and (b["weeks"] as Array).size() == 2, "sync/both weeks are in the cache")
	_ok((b["catalog"] as Dictionary).has("c_one"), "sync/the catalog is keyed by manifest id")

	st.asked.clear()
	r = SYNC.run(dir, T_2026_W51 + 60, st.fetch)
	_eq(st.asked.size(), 0, "sync/a minute later nothing is asked for again")

	st.asked.clear()
	(st.docs["schedules/2026-W51.json"] as Dictionary)["revision"] = 0
	r = SYNC.run(dir, T_2026_W51 + CACHE.WEEK_EVERY, st.fetch)
	_ok((r["kept"] as Array).has("schedules/2026-W51.json"), "sync/a lower revision from the server is not taken")
	_eq(int(CACHE.load_doc(dir, "schedules/2026-W51.json")["revision"]), 1, "sync/the cached revision stays")

	st.down = true
	st.asked.clear()
	r = SYNC.run(dir, T_2026_W51 + CACHE.STATIC_EVERY + 1, st.fetch)
	_ok(bool(r["ok"]) and bool(r["offline"]), "sync/network down: still ok, from the cache, and says offline", str(r))
	_ok(bool(CACHE.bundle(dir, T_2026_W51)["has_schedule"]), "sync/offline, the cached schedule is still there")
	st.asked.clear()
	SYNC.run(dir, T_2026_W51 + CACHE.STATIC_EVERY + 60, st.fetch)
	_eq(st.asked.size(), 0, "sync/after a failure the network is not hammered")

	var bad := FakeStation.new()
	bad.docs = _station_docs()
	bad.docs[CACHE.INDEX] = {"protocol_version": 2, "weeks": []}
	var dir2 := _tmp_dir()
	r = SYNC.run(dir2, T_2026_W51, bad.fetch)
	_ok(not bool(r["ok"]) and str(r["error"]).contains("unsupported"), "sync/an unknown protocol stops the refresh")
	_eq(bad.asked.size(), 1, "sync/and nothing else is fetched")
	var junk := FakeStation.new()
	junk.docs = _station_docs()
	junk.docs[CACHE.CATALOG] = "not json at all".to_utf8_buffer()
	var dir3 := _tmp_dir()
	r = SYNC.run(dir3, T_2026_W51, junk.fetch)
	_ok((r["failed"] as Dictionary).has(CACHE.CATALOG), "sync/a body that is not JSON is a failure for that file")
	_ok(not FileAccess.file_exists(CACHE.file_for(dir3, CACHE.CATALOG)), "sync/and it is never written to the cache")
	_rm(dir)
	_rm(dir2)
	_rm(dir3)
	_snapshot_cases()


## The cache is the last good snapshot (Go e325a8d): a refresh is written only when nothing it needed failed and every
## programme on air is in the catalog; a mid-deploy mix (some files 404, others new) never reaches the cache.
func _snapshot_cases() -> void:
	var dir := _tmp_dir()
	var st := FakeStation.new()
	st.docs = _station_docs()
	var now := T_2026_W51
	_ok(bool(SYNC.run(dir, now, st.fetch)["changed"]), "snapshot/a first complete refresh is cached")
	# The next deploy: a new week airs "Two" now, and the catalog that knows it is still 404 for a while.
	st.docs["schedules/2026-W51.json"] = {"protocol_version": 1, "revision": 2, "entries": [_entry("a", now - 60, now + 3600, "Two")]}
	st.docs.erase(CACHE.CATALOG)
	var r: Dictionary = SYNC.run(dir, now + 60, st.fetch, true)
	_ok(bool(r["offline"]) and (r["fetched"] as Array).is_empty() and (r["failed"] as Dictionary).has(CACHE.CATALOG),
		"snapshot/a file failing mid-deploy: nothing of the new set is committed, the client goes on offline", str(r))
	_eq(int(CACHE.load_doc(dir, "schedules/2026-W51.json")["revision"]), 1, "snapshot/the cached week is the old good one")
	# Go e55718c (never replace the loaded schedule with a failed or poorer load) needs nothing more here: the town and
	# the status are built from the cache, which a failed refresh no longer touches.
	var on_air := func(at: int) -> Array:
		var bun: Dictionary = CACHE.bundle(dir, at)
		return SCHED.resolve(at, bun["weeks"], bun["fallback"])["entries"].filter(
			func(e: Dictionary) -> bool: return int(e["s"]) <= at and at < int(e["e"])).map(
			func(e: Dictionary) -> String: return str(e["content_id"]))
	var before: Array = on_air.call(MONDAY_W51 + 30)
	# The catalog answers again, but the old one, which does not know "Two": an inconsistent set.
	st.docs[CACHE.CATALOG] = _station_docs()[CACHE.CATALOG]
	r = SYNC.run(dir, now + 60 + CACHE.RETRY_AFTER, st.fetch, true)
	_ok(bool(r["offline"]) and str((r["failed"] as Dictionary).get(CACHE.CATALOG, "")).contains("c_two"),
		"snapshot/a programme on air that the catalog does not know keeps the set out of the cache", str(r))
	_eq(int(CACHE.load_doc(dir, "schedules/2026-W51.json")["revision"]), 1, "snapshot/still the old week")
	_eq([before, on_air.call(MONDAY_W51 + 30)], [["c_one"], ["c_one"]],
		"snapshot/after failed and inconsistent refreshes the loaded schedule is the same as before (Go e55718c)")
	# A file still waiting out its backoff keeps the set incomplete too.
	st.docs.erase(CACHE.STATION)
	SYNC.run(dir, now + 60 + 2 * CACHE.RETRY_AFTER, st.fetch, true)
	st.docs[CACHE.STATION] = _station_docs()[CACHE.STATION]
	(st.docs[CACHE.CATALOG]["items"] as Array).append({"id": "c_two", "title": "Two", "files": []})
	r = SYNC.run(dir, now + 120 + 2 * CACHE.RETRY_AFTER, st.fetch, true)
	_ok(bool(r["offline"]) and (r["failed"] as Dictionary).has(CACHE.STATION) and
		int(CACHE.load_doc(dir, "schedules/2026-W51.json")["revision"]) == 1,
		"snapshot/a file in its retry backoff holds the commit", str(r))
	# Deploy over: everything answers and agrees, so the whole new set is written.
	r = SYNC.run(dir, now + 60 + 3 * CACHE.RETRY_AFTER, st.fetch, true)
	_ok(not bool(r["offline"]) and bool(r["changed"]) and int(CACHE.load_doc(dir, "schedules/2026-W51.json")["revision"]) == 2
		and str(CACHE.load_doc(dir, CACHE.CATALOG)).contains("c_two"), "snapshot/a complete, consistent set is committed", str(r))
	_rm(dir)


# ---- the hash memo: a second scan reads nothing it has already read ----

func _memo_cases() -> void:
	var dir := _tmp_dir()
	var a := dir.path_join("a.sfc")
	_write(a, _rom(21))
	var memo := {}
	var first: Dictionary = LOCAL.scan(PackedStringArray([dir]), memo)
	_ok(memo.has(a), "memo/a hashed file is remembered")
	_ok((first["by_hash"] as Dictionary).has(_sha(_rom(21))), "memo/and found")
	# Poison the memo: if the file were read again, the poisoned hash would vanish.
	((memo[a] as Dictionary)["hashes"] as Array)[0]["sha256"] = "feed"
	var second: Dictionary = LOCAL.scan(PackedStringArray([dir]), memo)
	_ok((second["by_hash"] as Dictionary).has("feed"), "memo/an unchanged file is answered from the memo, not read")
	(memo[a] as Dictionary)["size"] = 1
	var third: Dictionary = LOCAL.scan(PackedStringArray([dir]), memo)
	_ok((third["by_hash"] as Dictionary).has(_sha(_rom(21))), "memo/a changed size is read again")
	# A ROM folder momentarily missing (Go c47aeb0: a drive not mounted yet) keeps what was found in it; one that is
	# there but emptied forgets it as before.
	var drive := dir.path_join("drive")
	DirAccess.make_dir_recursive_absolute(drive)
	_write(drive.path_join("b.sfc"), _rom(23))
	var dmemo := {}
	LOCAL.scan(PackedStringArray([drive]), dmemo)
	DirAccess.rename_absolute(drive, drive + ".away")
	var away: Dictionary = LOCAL.scan(PackedStringArray([drive]), dmemo)
	_ok((away["by_hash"] as Dictionary).has(_sha(_rom(23))) and dmemo.has(drive.path_join("b.sfc")),
		"memo/a folder that is not there right now keeps its ROMs and their memo entries")
	DirAccess.rename_absolute(drive + ".away", drive)
	DirAccess.remove_absolute(drive.path_join("b.sfc"))
	var gone: Dictionary = LOCAL.scan(PackedStringArray([drive]), dmemo)
	_ok(not (gone["by_hash"] as Dictionary).has(_sha(_rom(23))) and not dmemo.has(drive.path_join("b.sfc")),
		"memo/a ROM removed from a folder that is there is forgotten")
	DirAccess.remove_absolute(a)
	LOCAL.scan(PackedStringArray([dir]), memo)
	_ok(not memo.has(a), "memo/a file that is gone leaves the memo")
	_rm(dir)


# ---- RomM: matched by hash against the synced index, fetched on demand ----

func _romm_cases() -> void:
	var data := _rom(31)
	var m := _manifest("c_remote", "Remote", data)
	var sha1 := str((m["files"][0] as Dictionary)["sha1"])
	var rows := [{"id": 501, "sha1_hash": sha1.to_upper(), "crc_hash": "", "fs_size_bytes": data.size(), "fs_name": "Remote.sfc"},
		{"id": 502, "sha1_hash": "", "crc_hash": "deadbeef", "fs_size_bytes": 4096, "fs_name": "Crc.sfc"},
		{"id": 0, "sha1_hash": "00"}]
	var idx: Dictionary = ROMM.index_rows(rows)
	_eq(int(ROMM.row_for_file(idx, {"sha1": sha1}).get("id", 0)), 501, "romm/a file is matched by SHA-1, case-insensitively")
	_eq(int(ROMM.row_for_file(idx, {"crc32": "DEADBEEF", "size": 4096}).get("id", 0)), 502, "romm/else by CRC32 and size")
	_ok(ROMM.row_for_file(idx, {"crc32": "deadbeef", "size": 999}).is_empty(), "romm/a CRC with another size is no match")
	_ok(ROMM.row_for_file(idx, {"sha1": "00"}).is_empty(), "romm/a row with no id is never matched")
	var mm: Dictionary = ROMM.match_map({"c_remote": m}, PackedStringArray(["c_remote", "c_none"]), idx)
	_eq(mm, {sha1: 501}, "romm/the status map is manifest sha1 -> rom id")
	_eq(int(ROMM.row_by_id(idx, 502).get("id", 0)), 502, "romm/a row is found again by id")

	var results: Array[Dictionary] = STATUS.check_schedule(PackedStringArray(["c_remote"]), {"c_remote": m},
		{"by_hash": {}, "by_stem": {}}, mm)
	var entries: Array[Dictionary] = SCHED.entries_of({"entries": [
		_entry("a", MONDAY_W51 + 7200, MONDAY_W51 + 9000, "Remote", {"content_id": "c_remote"})]})
	_eq(ROMM.due_downloads(results, entries, MONDAY_W51, ROMM.HORIZON, false), [] as Array[int], "romm/nothing downloads until the player asks")
	_eq(ROMM.due_downloads(results, entries, MONDAY_W51, ROMM.HORIZON, true), [501] as Array[int], "romm/asked: a programme airing within the window is fetched")
	_eq(ROMM.due_downloads(results, entries, MONDAY_W51 - 86400, ROMM.HORIZON, true), [] as Array[int], "romm/one airing tomorrow is not fetched yet (on demand)")
	_eq(ROMM.due_downloads(results, entries, MONDAY_W51 + 9000, ROMM.HORIZON, true), [] as Array[int], "romm/nor one that has finished")
	_eq(ROMM.romm_count(results), 1, "romm/the panel can say how many RomM can supply")
	_eq(ROMM.due_downloads(results, entries, MONDAY_W51 + 7200, 0, true), [501] as Array[int], "romm/horizon 0: what is on air now")
	_eq(ROMM.due_downloads(results, entries, MONDAY_W51, 0, true), [] as Array[int], "romm/horizon 0: not what starts later")

	# A translation: RomM never holds the English ROM (it is made here); its Japanese original comes down instead.
	var ja := _rom(33)
	var en := _rom(34)
	var tr_m := _manifest("tr_ja", "Ja (English)", en)
	tr_m["translation_of"] = "c_ja"
	tr_m["patches"] = [{"id": "p", "format": "bps", "applies_to_sha256": _sha(ja), "result_sha256": _sha(en)}]
	var tcat := {"c_ja": _manifest("c_ja", "Ja", ja), "tr_ja": tr_m}
	var tidx: Dictionary = ROMM.index_rows([{"id": 601, "sha1_hash": LOCAL.digest(ja, HashingContext.HASH_SHA1),
		"fs_size_bytes": ja.size()}])
	var nothing := {"by_hash": {}, "by_stem": {}}
	var tids := PackedStringArray(["tr_ja"])
	var tres: Array[Dictionary] = STATUS.check_schedule(tids, tcat, nothing, ROMM.match_map(tcat, tids, tidx))
	var on_air: Array[Dictionary] = SCHED.entries_of({"entries": [
		_entry("a", MONDAY_W51 - 60, MONDAY_W51 + 600, "T", {"content_id": "tr_ja"})]})
	_eq(ROMM.due_originals(tres, on_air, MONDAY_W51, 0, true, tcat, nothing, tidx), [601] as Array[int],
		"romm/a translation on air with no original here: the original is due from RomM")
	_eq(ROMM.due_downloads(tres, on_air, MONDAY_W51, ROMM.HORIZON, true), [] as Array[int],
		"romm/the translation's own ROM is never asked of RomM")
	_eq(ROMM.due_originals(tres, on_air, MONDAY_W51, 0, false, tcat, nothing, tidx), [] as Array[int],
		"romm/originals: nothing with on demand off")
	_eq(ROMM.due_originals(tres, on_air, MONDAY_W51, 0, true, tcat, {"by_hash": {_sha(ja): {"path": "/x"}}}, tidx),
		[] as Array[int], "romm/the original already here: nothing to download")
	_eq(ROMM.due_originals(tres, on_air, MONDAY_W51 + 600, ROMM.HORIZON, true, tcat, nothing, tidx), [] as Array[int],
		"romm/a translation that has ended: nothing")
	_eq(ROMM.due_originals(tres, on_air, MONDAY_W51, 0, true, {"tr_ja": tr_m}, nothing, tidx), [] as Array[int],
		"romm/an original the catalog does not describe cannot be matched")
	var made_res: Array[Dictionary] = STATUS.check_schedule(tids, tcat, {"by_hash": {_sha(en): {"path": "/m"}}, "by_stem": {}})
	_eq(ROMM.due_originals(made_res, on_air, MONDAY_W51, 0, true, tcat, nothing, tidx), [] as Array[int],
		"romm/a translation already made: its original is not fetched")

	# BS-X saves under the BS-X cartridge's entry.
	var bios_rows := [{"id": 900, "sha1_hash": "abc123", "fs_size_bytes": 1048576}]
	var bidx: Dictionary = ROMM.index_rows(bios_rows)
	_eq(ROMM.bsx_rom_id(bidx, "ABC123"), 900, "romm/the BS-X cartridge's entry is found by the BIOS file's SHA-1")
	_eq(ROMM.bsx_rom_id(bidx, ""), 0, "romm/no BIOS, no entry")
	_eq(ROMM.save_owner(0, "/r/satellaview/MEMORY PACK 2.bs", 900), 900, "romm/a minted pack's saves go under the BS-X entry")
	_eq(ROMM.save_owner(44, "/r/satellaview/Game.bs", 900), 44, "romm/a medium with its own RomM id keeps it")
	_eq(ROMM.save_owner(0, "/r/snes/Game.sfc", 900), 0, "romm/an unknown cartridge is not synced under the BS-X")
	_ok(ROMM.pack_slot("/a/MEMORY PACK.bs") != ROMM.pack_slot("/a/MEMORY PACK 2.bs"), "romm/each pack has a slot of its own")
	var pack_r: Dictionary = ROMM.route_flush("/r/satellaview/MEMORY PACK 2.bs", true, 0, 900, "unit:bsx_cart")
	_eq([int(pack_r["rom_id"]), str(pack_r["slot"]), str(pack_r["ext"])], [900, "BS-X Memory Pack MEMORY PACK 2", "bs"],
		"romm/a flushed pack: the BS-X entry, a slot of its own, as a .bs (never the battery's slot)")
	var sram_r: Dictionary = ROMM.route_flush("/s/save/carts/snes/bsx_cart/bsx_cart.srm", true, 44, 900, "unit:bsx_cart")
	_eq([int(sram_r["rom_id"]), str(sram_r["slot"]), str(sram_r["ext"])], [900, "unit:bsx_cart", "srm"],
		"romm/the BS-X battery is always the cartridge's, whatever pack is in the bay")
	var served_r: Dictionary = ROMM.route_flush("/r/satellaview/Game (BS).bs", true, 44, 900, "unit:bsx_cart")
	_eq(int(served_r["rom_id"]), 44, "romm/a pack RomM served keeps its own entry")
	var game_r: Dictionary = ROMM.route_flush("/s/save/carts/snes/Mario/abc.srm", false, 12, 900, "abc")
	_eq([int(game_r["rom_id"]), str(game_r["slot"]), str(game_r["ext"])], [12, "abc", "srm"], "romm/any other game is as it was")
	_eq(int(ROMM.route_flush("/r/x.bs", true, 0, 0, "unit:bsx_cart")["rom_id"]), 0, "romm/no BS-X entry on the server: a minted pack is not synced")

	var dir := _tmp_dir()
	var jl := dir.path_join("index.jsonl")
	var f := FileAccess.open(jl, FileAccess.WRITE)
	f.store_line(JSON.stringify(rows[0]))
	f.store_line("")
	f.store_line("not json")
	f.close()
	var read: Array = ROMM.read_index_file(jl, "satellaview")
	_eq(read.size(), 1, "romm/the index file is read line by line, bad lines skipped")
	_eq(str((read[0] as Dictionary)["_systemid"]), "satellaview", "romm/each row says which platform it came from")
	_rm(dir)


# ---- the panel's BIOS section, in words ----

func _panel_cases() -> void:
	var bios_ok := {"name": "BS-X.bin", "state": STATUS.State.VERIFIED}
	var off: Array = STATUS.panel_rows(bios_ok, [] as Array[Dictionary], {"tuned": false})
	_eq(off[0], ["BIOS (required)", "BS-X.bin: Verified"], "panel/the BIOS row comes first, with its state")
	_ok(str(off[1][1]).contains("Not connected") and str(off[1][1]).contains("offline"), "panel/untuned: says how to tune in, and that BS ROMs still play")
	var miss: Array = STATUS.panel_rows({"name": "BS-X.bin", "state": STATUS.State.MISSING}, [] as Array[Dictionary], {"tuned": true})
	_ok(str(miss[0][1]).begins_with("BS-X.bin: Missing"), "panel/a missing BIOS says Missing")
	_ok(not str(miss[0][1]).contains("http"), "panel/and never where to download one")
	var found: Array = STATUS.panel_rows({"name": "BS-X.bin", "state": STATUS.State.FOUND, "why": "no Satellaview BS-X header"}, [] as Array[Dictionary], {})
	_ok(str(found[0][1]).contains("Found, not verified (no Satellaview BS-X header)"), "panel/a found BIOS says why it is not verified")
	var results: Array[Dictionary] = []
	results.append({"id": "a", "title": "Zeta", "state": STATUS.State.VERIFIED, "origin": STATUS.Origin.LOCAL, "files": []})
	results.append({"id": "b", "title": "Alpha", "state": STATUS.State.MISSING, "origin": STATUS.Origin.NONE, "region": "NTSC-J", "revision": "1", "files": []})
	results.append({"id": "c", "title": "Mid", "state": STATUS.State.FOUND, "origin": STATUS.Origin.LOCAL, "files": []})
	results.append({"id": "d", "title": "Beta", "state": STATUS.State.VERIFIED, "origin": STATUS.Origin.ROMM, "files": []})
	var rows: Array = STATUS.panel_rows(bios_ok, results, {"tuned": true, "has_schedule": true, "week": "2026-W51", "offline": true})
	_ok(str(rows[1][1]).contains("2026-W51") and str(rows[1][1]).contains("offline"), "panel/the schedule row says the week and that it is offline")
	_eq(rows[2], ["ROMs for this schedule", "4: 2 verified, 1 found but not verified, 1 missing"], "panel/the counts")
	_eq(rows[3], ["Alpha", "Missing (NTSC-J, rev 1)"], "panel/missing first, described by region and revision")
	_eq(rows[4], ["Mid", "Found, not verified; BS-X files ready"], "panel/then found")
	_eq(rows[5], ["Beta", "Verified, on your RomM server; BS-X files ready"], "panel/a RomM file says so")
	_eq(rows[6], ["Zeta", "Verified, local; BS-X files ready"], "panel/a local one says so")
	var many: Array[Dictionary] = []
	for i in STATUS.PANEL_LISTED + 5:
		many.append({"id": str(i), "title": "T%03d" % i, "state": STATUS.State.VERIFIED, "origin": STATUS.Origin.LOCAL, "files": []})
	var long: Array = STATUS.panel_rows(bios_ok, many, {"tuned": true, "has_schedule": true})
	_eq(long.size(), 3 + STATUS.PANEL_LISTED + 1, "panel/a long list is cut, and the rest counted in one row")
	_eq(str(long[-1][0]), "…and 5 more", "panel/the count row says how many")


# ---- the whole off-thread pipeline, against a fake station ----

func _refresh_cases() -> void:
	var root := _tmp_dir()
	var roms := root.path_join("roms")
	var sys := root.path_join("system")
	var have := _rom(41)
	var gone := _rom(42)
	_write(roms.path_join("Have.sfc"), have)
	var st := FakeStation.new()
	st.docs = _station_docs()
	var cat: Dictionary = st.docs[CACHE.CATALOG]
	cat["items"] = [_manifest("c_have", "Have", have), _manifest("c_gone", "Gone", gone)]
	var wk: Dictionary = st.docs["schedules/2026-W51.json"]
	wk["entries"] = [_entry("a", T_2026_W51 - 60, T_2026_W51 + 600, "Have", {"content_id": "c_have"}),
		_entry("a", T_2026_W51 + 600, T_2026_W51 + 1200, "Gone", {"content_id": "c_gone"})]
	var p := {"dir": root.path_join("cache"), "now": T_2026_W51, "bias": 0, "sync": true, "status": true, "pamphlet": true,
		"tuned": true, "armed": false, "rom_dirs": PackedStringArray([roms]), "system_dir": sys, "romm_files": [],
		"memo_path": root.path_join("hashes.json"), "pamphlet_path": root.path_join("restella/guide.epub")}
	var r: Dictionary = REFRESH.run(p, st.fetch)
	_ok(bool((r["sync"] as Dictionary).get("ok", false)), "refresh/tuned: the cache is refreshed", str(r["sync"]))
	var status: Dictionary = r["status"]
	_eq([int(status["summary"]["verified"]), int(status["summary"]["missing"])], [1, 1], "refresh/one programme verified, one missing")
	_eq(str(status["warning"]), "", "refresh/the boot note ignores a missing programme that is not on air yet")
	_eq(int((status["bios"] as Dictionary)["state"]), STATUS.State.MISSING, "refresh/no BIOS: Missing")
	_ok(bool((r["pamphlet"] as Dictionary).get("ok", false)) and FileAccess.file_exists(str(p["pamphlet_path"])), "refresh/the pamphlet is written")
	_ok(FileAccess.file_exists(str(p["memo_path"])), "refresh/the hash memo is kept")

	# Not tuned: no network at all, the cache answers.
	st.asked.clear()
	p["tuned"] = false
	p["now"] = T_2026_W51 + 3 * CACHE.STATIC_EVERY
	r = REFRESH.run(p, st.fetch)
	_eq(st.asked.size(), 0, "refresh/not tuned: not one request is made")
	_ok((r["sync"] as Dictionary).is_empty(), "refresh/and no sync is reported")
	_ok(bool((r["status"]["info"] as Dictionary)["has_schedule"]), "refresh/the cached schedule still answers")

	# RomM holds the missing one: armed, and it airs within the window, so it is due.
	var gone_sha1 := LOCAL.digest(gone, HashingContext.HASH_SHA1)
	var jl := root.path_join("satellaview.jsonl")
	var f := FileAccess.open(jl, FileAccess.WRITE)
	f.store_line(JSON.stringify({"id": 77, "sha1_hash": gone_sha1, "fs_name": "Gone.sfc", "fs_size_bytes": gone.size()}))
	f.close()
	p["now"] = T_2026_W51
	p["romm_files"] = [[jl, "satellaview"]]
	p["armed"] = true
	p["pamphlet"] = false
	r = REFRESH.run(p, st.fetch)
	_eq(str(r["status"]["warning"]), "", "refresh/a programme RomM can serve is not missing")
	_eq(r["status"]["due"], [77] as Array[int], "refresh/armed: the programme about to air is due from RomM")
	_eq(r["status"]["due_now"], [] as Array[int], "refresh/it is not on air yet: no power-on waits for it")
	p["now"] = T_2026_W51 + 700
	_eq(REFRESH.run(p, st.fetch)["status"]["due_now"], [77] as Array[int], "refresh/once on air it is due now")
	p["now"] = T_2026_W51
	_eq(int((r["status"]["due_rows"] as Dictionary)[77]["id"]), 77, "refresh/with the catalog row the downloader needs")
	p["now"] = T_2026_W51 + 700
	p["armed"] = false
	p["romm_configured"] = true
	_eq(str(REFRESH.run(p, st.fetch)["status"]["warning"]),
		"Not in your ROMs, so it can't be received now: Gone. Set RomM to On demand on the Satellaview card to fetch it.",
		"refresh/downloads off: the programme on air only on RomM is named, with the hint")
	p["armed"] = true
	_eq(str(REFRESH.run(p, st.fetch)["status"]["warning"]), "", "refresh/on demand: it is left to its download row")
	p["now"] = T_2026_W51
	p.erase("romm_configured")
	_ok(not r.has("x") and (r["pamphlet"] as Dictionary).is_empty(), "refresh/a step not asked for is not run")
	_eq((r["status"]["due_expect"] as Dictionary).get(77, {}), {"title": "Gone", "sha256": PackedStringArray([_sha(gone)])},
		"refresh/each due download carries the programme and the hash its file must have")
	# A RomM entry named for one programme whose file is another's (the player's rom 16465): matched by the FILE's hash.
	var fuyu := _manifest("fuyu", "Sutte Hakkun - 98 Fuyu Event Version", _rom(51))
	var event := _manifest("event", "Sutte Hakkun - Event Version", _rom(52))
	var ridx := ROMM.index_rows([{"id": 16465, "name": "Sutte Hakkun - 98 Fuyu Event Version",
		"sha1_hash": LOCAL.digest(_rom(52), HashingContext.HASH_SHA1)},
		{"id": 16462, "name": "Sutte Hakkun - 98 Fuyu Event Version", "sha1_hash": LOCAL.digest(_rom(51), HashingContext.HASH_SHA1)}])
	var ex: Dictionary = ROMM.expected_files(ridx, [16465, 16462, 5], {"fuyu": fuyu, "event": event})
	_eq([str((ex[16465] as Dictionary)["title"]), str((ex[16462] as Dictionary)["title"]), ex.has(5)],
		["Sutte Hakkun - Event Version", "Sutte Hakkun - 98 Fuyu Event Version", false],
		"romm verify: each id expects the programme its file's hash names, not the server's title")
	var vdir := _tmp_dir()
	_write(vdir.path_join("a.sfc"), _rom(52))
	_eq([ROMM.download_matches(vdir.path_join("a.sfc"), (ex[16465] as Dictionary)["sha256"]),
		ROMM.download_matches(vdir.path_join("a.sfc"), (ex[16462] as Dictionary)["sha256"]),
		ROMM.download_matches(vdir.path_join("a.sfc"), PackedStringArray())], [true, false, true],
		"romm verify: the file is checked by content hash (nothing to check accepts)")
	_rm(vdir)

	# No cache at all, not tuned: the guide says nothing was received yet.
	var empty := _tmp_dir()
	var q := {"dir": empty.path_join("cache"), "now": T_2026_W51, "pamphlet": true, "tuned": false,
		"pamphlet_path": empty.path_join("restella/guide.epub")}
	r = REFRESH.run(q, st.fetch)
	var pkg := EPUB.new()
	_ok(pkg.open(str(q["pamphlet_path"])) and pkg.chapter_text(0).contains("No schedule has been received yet"),
		"refresh/an empty cache still makes a guide, and it says so")
	_rm(empty)
	_rm(root)


# ---- the service: the satellite module gates the network, and the Activity record hears of it ----

func _service_cases() -> void:
	var root := _tmp_dir()
	var roms := root.path_join("roms")
	_write(roms.path_join("Have.sfc"), _rom(41))
	var st := FakeStation.new()
	st.docs = _station_docs()
	var cat: Dictionary = st.docs[CACHE.CATALOG]
	cat["items"] = [_manifest("c_gone", "Gone", _rom(42))]
	var now := int(Time.get_unix_time_from_system())
	var week := SCHED.iso_week_id(now)
	st.docs[CACHE.INDEX] = {"protocol_version": 1, "weeks": [week], "fallback": "fallback.json"}
	st.docs[CACHE.week_rel(week)] = {"protocol_version": 1, "revision": 1, "entries": [
		_entry("a", now - 60, now + 600, "Gone", {"content_id": "c_gone"})]}
	var svc := SERVICE.new()
	svc.cache_dir = root.path_join("cache")
	svc.pamphlet_path = root.path_join("restella/restella_programme_guide.epub")
	svc.memo_path = root.path_join("hashes.json")
	svc.companion_memo_path = root.path_join("companions.json")
	svc.rom_dirs_override = PackedStringArray([roms])
	svc.system_dir_override = root.path_join("system")
	svc.romm_files_override = []
	svc.fetch_override = st.fetch
	svc.romm_configured_override = false
	svc.settings_path_override = root.path_join("settings.json")
	svc.language_override = "en"
	svc.autostart_timer = false
	var heard := [0]
	svc.status_changed.connect(func() -> void: heard[0] += 1)
	add_child(svc)
	_ok(await _wait_until(func() -> bool: return heard[0] >= 1), "service/a status is computed with nothing tuned")
	_eq(st.asked.size(), 0, "service/no Satellaview tuned: not one request leaves the machine")
	_ok(str(svc.options_info()[1][1]).contains("Not connected"), "service/the panel says it is not connected")

	var unit := Node.new()
	svc.set_tuned(unit, true)
	_ok(svc.is_tuned(), "service/a unit bolted under a console tunes in")
	_ok(await _wait_until(func() -> bool: return heard[0] >= 2), "service/tuning in refreshes")
	_eq(st.asked[0], CACHE.INDEX, "service/and the refresh asked the station")
	_eq(int(Activity.job(SERVICE.ACTIVITY_KEY).get("state", -1)), ActivityLog.State.DONE, "service/the refresh is a finished job on the Activity record")
	_eq(str(svc.status()["warning"]), "Not in your ROMs, so it can't be received now: Gone. Connect RomM to fetch it from your own server.",
		"service/the programme on air the player has not got is named")

	svc.program_started()
	_eq(str(Activity.current_note().get("text", "")), "Not in your ROMs, so it can't be received now: Gone. Connect RomM to fetch it from your own server.",
		"service/the console starting shows the note")
	Activity.clear_note(SERVICE.WARNING_KEY)
	svc.program_started()
	_ok(Activity.current_note().is_empty() or str(Activity.current_note().get("key", "")) != SERVICE.WARNING_KEY, "service/once a session, not at every power-on")

	# While a BS-X town runs (it can only run tuned) the 15-minute tick keeps the schedule refreshed (Go 428f62d):
	# nothing waits for the game to stop, so the card's broadcast row can tell the town moved on.
	await _wait_until(func() -> bool: return not svc._busy)
	svc._on_tick()
	_ok(bool(svc._want.get("sync", false)), "service/tuned, the tick asks the station while a game runs")
	await _wait_until(func() -> bool: return not svc._busy and svc._want.is_empty())
	svc.set_tuned(unit, false)
	_ok(not svc.is_tuned(), "service/taken off the console it is offline")
	svc._on_tick()
	_ok(not bool(svc._want.get("sync", false)), "service/untuned, the tick never reaches the network")
	_ok(not bool(svc._params({"sync": true})["sync"]), "service/a refresh asked for while nothing is tuned is not handed a sync")

	# The schedule override: saved, handed to the worker with the player's language, one row on the card.
	_eq(svc.schedule_setting(), "auto", "service/the schedule is automatic until the player chooses")
	_eq(svc._params({})["setting"], "auto", "service/the worker is told the setting")
	_eq(svc._params({})["language"], "en", "service/and the player's language")
	var sched: Dictionary = svc.options_choices()[0]
	_eq([sched["caption"], sched["items"], sched["selected"]], ["Schedule", ["Automatic", "World", "Japan"], 0], "service/the card has a Schedule row first")
	svc.options_choose(0, 2)
	_eq(svc.schedule_setting(), "jp", "service/choosing Japan forces it")
	_eq(int(svc.options_choices()[0]["selected"]), 2, "service/and the row shows it")
	_eq(svc._params({})["setting"], "jp", "service/and the worker gets it")
	_eq(str(JSON.parse_string(FileAccess.get_file_as_string(root.path_join("settings.json")))["schedule"]), "jp", "service/it is saved")
	svc.options_choose(0, 9)
	_eq(svc.schedule_setting(), "jp", "service/an out-of-range choice changes nothing")
	svc.set_schedule_setting("nonsense")
	_eq(svc.schedule_setting(), "jp", "service/an unknown setting is refused")
	var again := SERVICE.new()
	again.settings_path_override = root.path_join("settings.json")
	again.autostart_timer = false
	add_child(again)
	_eq(again.schedule_setting(), "jp", "service/a new session starts with the saved choice")
	again.queue_free()
	st.asked.clear()
	svc.request_pamphlet()
	var ok: bool = await svc.pamphlet_written
	_ok(ok and FileAccess.file_exists(svc.the_pamphlet_path()), "service/the pamphlet is written from the cache")
	_eq(st.asked.size(), 0, "service/offline, writing it made no request")
	svc.set_tuned(unit, true)
	unit.free()
	_ok(not svc.is_tuned(), "service/a unit that is gone is not tuned")
	_eq(SERVICE._dl_key(7), "romm:dl:7", "service/RomM downloads share the SPAWN tab's Activity rows")
	_eq(svc.options_choices().size(), 4, "service/no RomM server: the schedule, seasons, BIOS fixes and English BIOS rows, no download row")
	# Town seasons (Go 1965530): a row beside the schedule, saved, handed to the town staging.
	var seasons: Dictionary = svc.options_choices()[1]
	_eq([seasons["caption"], seasons["selected"]], ["Town seasons", 0], "service/the Town seasons row, automatic at first")
	svc.options_choose(1, 2)
	_eq(svc.climate_setting(), "southern", "service/choosing Southern hemisphere sets it")
	_eq(svc._town_params("", 0)["climate"], "southern", "service/and the staged town is told")
	_eq(str(JSON.parse_string(FileAccess.get_file_as_string(root.path_join("settings.json")))["climate"]), "southern",
		"service/the seasons setting is saved")
	var again_c := SERVICE.new()
	again_c.settings_path_override = root.path_join("settings.json")
	again_c.autostart_timer = false
	add_child(again_c)
	_eq(again_c.climate_setting(), "southern", "service/a new session starts with the saved seasons")
	again_c.queue_free()
	svc.options_choose(1, 9)
	_eq(svc.climate_setting(), "southern", "service/an out-of-range seasons choice changes nothing")
	# BIOS text fixes (Go 5a33c48): on by default, a card row, saved, handed to the town staging.
	var fixes: Dictionary = svc.options_choices()[2]
	_eq([fixes["caption"], fixes["selected"], svc._town_params("", 0)["bios_patches"]], ["BIOS text fixes", 1, true],
		"service/BIOS text fixes are on by default")
	svc.options_choose(2, 0)
	_eq([svc.bios_patches_on(), svc._town_params("", 0)["bios_patches"],
		JSON.parse_string(FileAccess.get_file_as_string(root.path_join("settings.json")))["bios_patches"]],
		[false, false, false], "service/turning them off reaches the staging and is saved")
	svc.options_choose(2, 1)
	# English BIOS (Go d3d4851): Automatic / On / Off, automatic at first, saved, handed to the town and the worker.
	var english: Dictionary = svc.options_choices()[3]
	_eq([english["caption"], english["items"], english["selected"], svc._town_params("", 0)["bios_translation"]],
		["English BIOS (fan translation)", ["Automatic", "On", "Off"], 0, "auto"], "service/the English BIOS row, automatic at first")
	svc.options_choose(3, 2)
	_eq([svc.bios_translation_setting(), svc._town_params("", 0)["bios_translation"], svc._params({})["bios_translation"],
		str(JSON.parse_string(FileAccess.get_file_as_string(root.path_join("settings.json")))["bios_translation"])],
		["off", "off", "off", "off"], "service/choosing Off reaches the staging and the worker, and is saved")
	var again_t := SERVICE.new()
	again_t.settings_path_override = root.path_join("settings.json")
	again_t.autostart_timer = false
	add_child(again_t)
	_eq(again_t.bios_translation_setting(), "off", "service/a new session starts with the saved English BIOS setting")
	again_t.queue_free()
	svc.options_choose(3, 9)
	_eq(svc.bios_translation_setting(), "off", "service/an out-of-range English BIOS choice changes nothing")
	svc.options_choose(3, 0)
	svc.romm_configured_override = true
	var row: Array = svc.options_choices()
	_ok(row.size() == 5 and row[4]["items"] == ["Off", "On demand"], "service/with RomM: an Off / On demand row")
	_ok(str(row[4]["note"]).contains("shortly before it airs"), "service/and its text says the files are downloaded on demand")
	_ok(SERVICE.armed_from({}), "service/RomM: nothing saved means on demand")
	_ok(not SERVICE.armed_from({"romm_armed": false}), "service/RomM: the player's saved Off is kept")
	_ok(SERVICE.armed_from({"romm_armed": true}), "service/RomM: and a saved On too")
	var fresh_s := SERVICE.new()
	fresh_s.settings_path_override = root.path_join("none.json")
	fresh_s.autostart_timer = false
	fresh_s.romm_configured_override = true
	fresh_s.cache_dir = root.path_join("cache_fresh")
	fresh_s.memo_path = root.path_join("hashes_fresh.json")
	fresh_s.companion_memo_path = root.path_join("companions_fresh.json")
	fresh_s.rom_dirs_override = PackedStringArray()
	fresh_s.system_dir_override = root.path_join("system")
	fresh_s.satellaview_dir_override = root.path_join("system_sv")
	fresh_s.romm_files_override = []
	fresh_s.language_override = "en"
	add_child(fresh_s)
	_ok(fresh_s.is_romm_armed(), "service/RomM: a new player with no settings file downloads on demand")
	fresh_s.options_choose(4, 0)
	_ok(not fresh_s.is_romm_armed() and not SERVICE.armed_from(fresh_s._load_settings()), "service/RomM: Off is saved")
	fresh_s.queue_free()
	# An MSU-1 pack due from RomM: fetched on the worker through the injected RomM, said on the Activity record, once.
	var rom := _rom(61)
	var msu := _rom(62, 64)
	var fake := FakeRomm.new()
	fake.rom_id = 31
	fake.record = {"id": 31, "files": [{"id": 1, "file_name": "Game.smc", "file_size_bytes": rom.size()},
		{"id": 2, "file_name": "Game.msu", "file_size_bytes": msu.size()}]}
	fake.content = {1: rom, 2: msu}
	var pm := {"id": "tr_game", "title": "Game (English)", "files": [
		{"role": "rom", "name": "Game.smc", "sha256": _sha(rom), "source": "user_provided"},
		{"role": "data", "name": "Game.msu", "size": msu.size(), "sha256": _sha(msu), "source": "user_provided"}]}
	svc.pack_api_override = fake.api()
	svc.pack_dir_override = root.path_join("satellaview")
	var fetched := []
	svc.packs_fetched.connect(func(r: Array) -> void: fetched.append_array(r))
	svc._fetch_packs([{"id": "tr_game", "rom_id": 31, "manifest": pm}])
	_ok(await _wait_until(func() -> bool: return fetched.size() == 1), "service/pack: the due pack is fetched in the background")
	_ok(FileAccess.file_exists(root.path_join("satellaview/Game/Game.msu")),
		"service/pack: into the satellaview folder's <ROM name>/, one game a folder")
	_eq(int(Activity.job(SERVICE._pack_key("tr_game")).get("state", -1)), ActivityLog.State.DONE, "service/pack: a finished row on the Activity record")
	var asked_before := fake.asked.size()
	svc._fetch_packs([{"id": "tr_game", "rom_id": 31, "manifest": pm}])
	await get_tree().process_frame
	_eq(fake.asked.size(), asked_before, "service/pack: each pack is asked for once a session")
	await _boot_receive_cases(svc, st)
	svc.queue_free()
	await get_tree().process_frame
	_rm(root)


# ---- power-on: the broadcast received first, on the console's own screen ----

## A Satellaview unit as the service sees one: it names the console it is bolted under.
class FakeUnit extends Node:
	var host: Object = null
	func console() -> Object:
		return host


## The RomM downloader as the service sees one: it records what is asked; the case emits its signals.
class FakeDownloader extends Node:
	signal download_started(rom_id: int, label: String, total: int)
	signal download_progress(rom_id: int, received: int, total: int)
	signal download_finished(rom_id: int, ok: bool, path: String, error: String)
	var asked: Array[int] = []
	func enqueue(entry: Dictionary, _systemid: String) -> void:
		asked.append(int(entry.get("id", 0)))


func _pick_cases() -> void:
	_eq(SERVICE.pick_downloads([5], [5, 6, 7], {}, true, false), [5] as Array[int], "pick/power-on: only what is on air is asked")
	_eq(SERVICE.pick_downloads([], [6, 7], {}, true, false), [] as Array[int], "pick/power-on: nothing airing later while it waits")
	_eq(SERVICE.pick_downloads([], [6, 7], {}, false, false), [6] as Array[int], "pick/running: one airing later, in air order")
	_eq(SERVICE.pick_downloads([], [6, 7], {6: true}, false, false), [7] as Array[int], "pick/running: then the next")
	_eq(SERVICE.pick_downloads([], [6, 7], {}, false, true), [] as Array[int],
		"pick/the background one waits while any download is under way")
	_eq(SERVICE.pick_downloads([5], [6], {}, false, true), [5] as Array[int], "pick/what is on air never waits")
	_eq(SERVICE.pick_downloads([5, 5], [5, 6], {5: true}, false, false), [6] as Array[int], "pick/each id once a session")
	var miss := {"id": "t", "title": "T (English)", "state": STATUS.State.MISSING,
		"patched": {"patch": "p", "error": "its patch has not been downloaded yet"}}
	var made := {"id": "t", "title": "T (English)", "state": STATUS.State.VERIFIED, "patched": {"patch": "p", "error": ""}}
	_eq(SERVICE.made_changes([miss], [made]), [{"id": "t", "title": "T (English)", "ok": true, "error": ""}] as Array[Dictionary],
		"made/a translation made since the last status is said once")
	_eq(SERVICE.made_changes([made], [made]).size() + SERVICE.made_changes([], [made]).size(), 0,
		"made/one made before (or at start-up) is not said again")
	var broke := {"id": "t", "title": "T (English)", "state": STATUS.State.MISSING, "patched": {"patch": "p", "error": "bad"}}
	_eq([bool(SERVICE.made_changes([miss], [broke])[0]["ok"]), SERVICE.made_changes([broke], [broke]).size()], [false, 0],
		"made/a new failure is said once")


## A glyph strip with every cell lit, so any character drawn paints its whole 6 x 11 cell.
func _solid_font() -> Image:
	var img := Image.create_empty(RECEIVE_SCREEN.CELL.x * RECEIVE_SCREEN.GLYPHS.length(), RECEIVE_SCREEN.CELL.y, false,
		Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	return img


func _receive_cases() -> void:
	_ok(RECEIVE.BOOT_WAIT_SECONDS > 0.0 and RECEIVE.BOOT_WAIT_SECONDS <= 3.0, "receive/a power-on waits at most 3 seconds")
	_ok(RECEIVE.MIN_SHOW_SECONDS < RECEIVE.BOOT_WAIT_SECONDS, "receive/the shortest showing is inside the wait")
	_ok(RECEIVE.wants_boot_refresh("bsx", true, false), "receive/a BS-X under a tuned Satellaview waits for the broadcast")
	_ok(not RECEIVE.wants_boot_refresh("bsx", false, false), "receive/no tuned Satellaview on this console: no wait")
	_ok(not RECEIVE.wants_boot_refresh("", true, false), "receive/no BS-X: no wait")
	_ok(not RECEIVE.wants_boot_refresh("sufami", true, false), "receive/another pairing: no wait")
	_ok(not RECEIVE.wants_boot_refresh("bsx", true, true), "receive/netplay: every peer boots at once")
	_eq([RECEIVE.phase_of(CACHE.INDEX), RECEIVE.phase_of(CACHE.STATION)], [RECEIVE.SIGNAL, RECEIVE.SIGNAL],
		"receive/the index and the station are the signal")
	_eq(RECEIVE.phase_of("schedules/world/2026-W52.json"), RECEIVE.TOWN, "receive/a weekly schedule is the town news")
	_eq([RECEIVE.phase_of(CACHE.CATALOG), RECEIVE.phase_of("fallback.json")], [RECEIVE.PROGRAMS, RECEIVE.PROGRAMS],
		"receive/the catalog and the fallback are the programs")
	var st := RECEIVE.new_state()
	_eq(Array(RECEIVE.phase_states(st)), [RECEIVE.RUNNING, RECEIVE.WAITING, RECEIVE.WAITING], "receive/at first the signal is searched")
	_eq(RECEIVE.blocks(st), 2, "receive/and two blocks are lit")
	RECEIVE.note_fetch(st, CACHE.INDEX)
	RECEIVE.note_fetch(st, CACHE.CATALOG)
	_eq(Array(RECEIVE.phase_states(st)), [RECEIVE.DONE, RECEIVE.WAITING, RECEIVE.RUNNING],
		"receive/the catalog asked for: the signal is locked, the programs are coming")
	RECEIVE.note_fetch(st, "schedules/world/2026-W52.json")
	_eq(Array(RECEIVE.phase_states(st)), [RECEIVE.DONE, RECEIVE.RUNNING, RECEIVE.RUNNING], "receive/a week asked for: town news coming")
	_eq(RECEIVE.blocks(st), 9, "receive/the bar grows with the phases")
	RECEIVE.note_synced(st, {"ok": true, "offline": false})
	_eq(Array(RECEIVE.phase_states(st)), [RECEIVE.DONE, RECEIVE.DONE, RECEIVE.RUNNING],
		"receive/the fetch over: town news received, the programs still being read")
	_ok(not RECEIVE.should_boot(st, 2.9), "receive/still under way before the time is up: wait")
	_ok(RECEIVE.should_boot(st, RECEIVE.BOOT_WAIT_SECONDS), "receive/the time is up: boot on the cache")
	var v := RECEIVE.view(st, "WORLD SCHEDULE  WEEK 52")
	_eq((v["lines"] as Array).map(func(l: Dictionary) -> String: return str(l["text"])),
		["SIGNAL     LOCKED", "TOWN NEWS  RECEIVED", "PROGRAMS   RECEIVING..."], "receive/the three phase lines, as the mockup")
	_eq((v["lines"] as Array).map(func(l: Dictionary) -> bool: return bool(l["done"])), [true, true, false],
		"receive/done lines green, the running one gold")
	RECEIVE.note_finished(st)
	_eq(RECEIVE.blocks(st), RECEIVE.BLOCKS, "receive/everything received: the whole bar")
	_ok(not RECEIVE.should_boot(st, 0.1), "receive/finished at once: the screen still shows a moment")
	_ok(RECEIVE.should_boot(st, RECEIVE.MIN_SHOW_SECONDS), "receive/then the machine boots")
	var off := RECEIVE.new_state()
	RECEIVE.note_synced(off, {"ok": true, "offline": true})
	RECEIVE.note_finished(off)
	var ov := RECEIVE.view(off, "")
	_eq((ov["lines"] as Array).map(func(l: Dictionary) -> String: return str(l["text"])),
		["SIGNAL     NO SIGNAL", "TOWN NEWS  STORED", "PROGRAMS   STORED"], "receive/offline: said plainly, the stored broadcast airs")
	_ok(not bool((ov["lines"] as Array)[0]["done"]), "receive/offline lines are not green")
	var bad := RECEIVE.new_state()
	RECEIVE.note_synced(bad, {"ok": false})
	_ok(bool(bad["offline"]), "receive/a refresh that brought nothing usable counts as no signal")
	# The ROMs on air only the player's RomM holds: a longer wait, still bounded; the programs line counts them.
	_ok(RECEIVE.ROM_WAIT_SECONDS > RECEIVE.BOOT_WAIT_SECONDS and RECEIVE.ROM_WAIT_SECONDS <= 120.0,
		"receive/ROMs on air get a longer wait, still bounded")
	var rs := RECEIVE.new_state()
	RECEIVE.note_synced(rs, {"ok": true})
	RECEIVE.note_finished(rs)
	RECEIVE.note_rom_wanted(rs, "a")
	RECEIVE.note_rom_wanted(rs, "b")
	_ok(not RECEIVE.should_boot(rs, RECEIVE.BOOT_WAIT_SECONDS + 1.0), "receive/ROMs coming: the 3 seconds do not end the wait")
	_ok(RECEIVE.should_boot(rs, RECEIVE.ROM_WAIT_SECONDS), "receive/the ROM wait ends too: boot on what is there")
	var rv := RECEIVE.view(rs, "")
	_eq([str(rv["lines"][2]["text"]), bool(rv["lines"][2]["done"])], ["PROGRAMS   RECEIVING 1/2", false],
		"receive/the programs line counts the ROMs on air, gold")
	_eq(RECEIVE.blocks(rs), 12, "receive/the bar is not full while they come")
	RECEIVE.note_rom_progress(rs, "a", 1.0)
	RECEIVE.note_rom_progress(rs, "b", 1.0)
	_eq(RECEIVE.blocks(rs), RECEIVE.BLOCKS - 1, "receive/the bar grows with the downloads, never full before the end")
	RECEIVE.note_rom_ended(rs, "a")
	_eq(RECEIVE.rom_count_text(rs), "2/2", "receive/the first arrived: the second is being received")
	RECEIVE.note_roms_settled(rs)
	_ok(RECEIVE.fetching_roms(rs), "receive/not settled while one is still coming")
	RECEIVE.note_rom_ended(rs, "b")
	_ok(RECEIVE.fetching_roms(rs), "receive/all arrived: the wait goes on until the status that reads them")
	RECEIVE.note_roms_settled(rs)
	_ok(not RECEIVE.fetching_roms(rs) and RECEIVE.should_boot(rs, RECEIVE.MIN_SHOW_SECONDS), "receive/settled: the machine boots")
	_eq([RECEIVE.blocks(rs), str(RECEIVE.view(rs, "")["lines"][2]["text"])], [RECEIVE.BLOCKS, "PROGRAMS   RECEIVED"],
		"receive/with the bar full and the programs received")
	var cs := RECEIVE.new_state()
	RECEIVE.note_rom_wanted(cs, "a")
	RECEIVE.cancel(cs)
	_ok(RECEIVE.should_boot(cs, 0.0), "receive/power pressed again: the wait ends at once")
	_eq(RECEIVE.schedule_line(BIOSM.WORLD, "2026-W52"), "WORLD SCHEDULE  WEEK 52", "receive/the schedule line, World")
	_eq(RECEIVE.schedule_line(BIOSM.JAPAN, "2027-W01"), "JAPAN SCHEDULE  WEEK 1", "receive/the schedule line, Japan")
	_eq(RECEIVE.schedule_line("", ""), "SCHEDULE", "receive/nothing known yet: no week, no variant")
	for line: Dictionary in v["lines"]:
		for word: String in ["json", ".bin", "error", "http"]:
			_ok(not str(line["text"]).to_lower().contains(word), "receive/no technical word on screen: %s in %s" % [word, line["text"]])

	# The screen: the dynamic half drawn over the background, pixels read back.
	var img := RECEIVE_SCREEN.compose(null, _solid_font(), v)
	_eq(img.get_size(), RECEIVE_SCREEN.SIZE, "receive/screen: a 256x224 Super Famicom frame")
	var first := RECEIVE_SCREEN.BAR_AT + Vector2i(2, 2)
	var last := RECEIVE_SCREEN.BAR_AT + Vector2i(15 * RECEIVE_SCREEN.BLOCK_STEP + 2, 2)
	_eq(img.get_pixelv(first).to_html(false), RECEIVE_SCREEN.GOLD.to_html(false), "receive/screen: a lit block is gold")
	_eq(img.get_pixelv(last).to_html(false), RECEIVE_SCREEN.UNLIT.to_html(false), "receive/screen: an unlit one is dark")
	_eq(img.get_pixelv(RECEIVE_SCREEN.LINES_AT + Vector2i(1, 1)).to_html(false), RECEIVE_SCREEN.GREEN.to_html(false),
		"receive/screen: a line done is green")
	_eq(img.get_pixelv(RECEIVE_SCREEN.LINES_AT + Vector2i(1, 2 * RECEIVE_SCREEN.LINE_STEP + 1)).to_html(false),
		RECEIVE_SCREEN.GOLD.to_html(false), "receive/screen: the running line is gold")
	var screen := RECEIVE_SCREEN.new(Image.create_empty(256, 224, false, Image.FORMAT_RGBA8), _solid_font())
	_ok(screen.texture() == null, "receive/screen: no picture before the first frame")
	screen.show(v)
	var tex := screen.texture()
	_ok(tex != null and tex.get_size() == Vector2(256, 224), "receive/screen: a texture the console's screens can sample")
	screen.show(v)
	_ok(screen.texture() == tex, "receive/screen: the same picture is not redrawn into a new texture")
	# The committed pictures (Tools/gen/gen_restella_receiving_screen.py).
	var real := RECEIVE_SCREEN.new()
	_ok(real._bg != null and real._bg.get_size() == RECEIVE_SCREEN.SIZE, "receive/the committed background is 256x224")
	_ok(real._font != null and real._font.get_width() == RECEIVE_SCREEN.CELL.x * RECEIVE_SCREEN.GLYPHS.length(),
		"receive/the committed glyph strip holds every glyph")


## The service's side: which console waits, and the wait itself against the fake station.
func _boot_receive_cases(svc: Node, st: FakeStation) -> void:
	var console := Node.new()
	var other := Node.new()
	var unit := FakeUnit.new()
	unit.host = console
	# An empty cache: the index is due, so the power-on's refresh really asks the station.
	var kept_cache: String = svc.cache_dir
	svc.cache_dir = _tmp_dir()
	svc.set_tuned(unit, true)
	_ok(svc.tuned_on(console), "boot/the console the tuned Satellaview sits under is tuned")
	_ok(not svc.tuned_on(other), "boot/another console is not, though the network is open")
	await _wait_until(func() -> bool: return not svc._busy)
	# Tuning may already have refreshed into that cache (a race with the worker: the index then is not due and the
	# power-on would not ask for it). The boot gets an empty cache of its own, so the case does not depend on it.
	var tuned_cache: String = svc.cache_dir
	svc.cache_dir = _tmp_dir()
	st.asked.clear()
	var screen := RECEIVE_SCREEN.new(null, _solid_font())
	var t0 := Time.get_ticks_msec()
	var got: Dictionary = await svc.receive_for_boot(screen)
	var took := float(Time.get_ticks_msec() - t0) / 1000.0
	_ok(bool(got["finished"]), "boot/the station answered: the broadcast was received before the boot")
	_ok(st.asked.has(CACHE.INDEX), "boot/the power-on asked the station for the schedule")
	_ok(took < RECEIVE.BOOT_WAIT_SECONDS + 0.5, "boot/and did not wait past the limit (%.2f s)" % took)
	_eq(int(screen._last.get("blocks", 0)), RECEIVE.BLOCKS, "boot/the screen's bar ended full")
	_ok(svc._boot_watch.is_empty(), "boot/nothing is watched after the wait")
	# A station that never answers in time: the worker is kept busy, the clock runs out, the boot goes on.
	svc._busy = true
	var fake_clock := [0.0]
	var slow: Dictionary = await svc.receive_for_boot(null, func() -> float:
		fake_clock[0] += 0.5
		return fake_clock[0])
	_ok(not bool(slow["finished"]), "boot/no answer in time: the boot goes on with the cache")
	_ok(fake_clock[0] >= RECEIVE.BOOT_WAIT_SECONDS and fake_clock[0] < RECEIVE.BOOT_WAIT_SECONDS + 1.0,
		"boot/after exactly the time allowed")
	svc._busy = false
	svc._want.clear()
	# Offline: the fetch fails at once, the wait ends with the stored broadcast and no error is raised.
	st.down = true
	var fresh: String = svc.cache_dir
	svc.cache_dir = _tmp_dir()
	var off: Dictionary = await svc.receive_for_boot(null)
	_ok(bool(off["finished"]) and bool(off["offline"]), "boot/offline: the wait ends on the stored broadcast")
	st.down = false
	await _boot_rom_cases(svc, st)
	_rm(svc.cache_dir)
	_rm(fresh)
	_rm(tuned_cache)
	svc.cache_dir = kept_cache
	svc.set_tuned(unit, false)
	unit.free()
	console.free()
	other.free()


## Power-on with the programme on air only on the player's RomM (fake RomM index, fake downloader, fake clock): the
## wait goes on past the 3 seconds while it comes down, and ends once the status that reads it landed; the programme
## airing later is asked only after the boot, one at a time; the ROM wait is bounded and power ends it.
func _boot_rom_cases(svc: Node, st: FakeStation) -> void:
	var now := int(Time.get_unix_time_from_system())
	var later := _rom(43)
	(st.docs[CACHE.CATALOG]["items"] as Array).append(_manifest("c_later", "Later", later))
	(st.docs[CACHE.week_rel(SCHED.iso_week_id(now))]["entries"] as Array).append(
		_entry("b", now + 1800, now + 2400, "Later", {"content_id": "c_later"}))
	var jl: String = _tmp_dir().path_join("satellaview.jsonl")
	var f := FileAccess.open(jl, FileAccess.WRITE)
	for row: Dictionary in [{"id": 77, "sha1_hash": LOCAL.digest(_rom(42), HashingContext.HASH_SHA1), "fs_name": "Gone.sfc"},
			{"id": 78, "sha1_hash": LOCAL.digest(later, HashingContext.HASH_SHA1), "fs_name": "Later.sfc"}]:
		f.store_line(JSON.stringify(row))
	f.close()
	svc.romm_files_override = [[jl, "satellaview"]]
	svc.romm_configured_override = true
	var dl := FakeDownloader.new()
	add_child(dl)
	svc.downloader_override = dl
	var kept_cache: String = svc.cache_dir
	svc.cache_dir = _tmp_dir()
	var clk := [0.0]
	var waited: Array = []
	var boot := func() -> void:
		waited.append(await svc.receive_for_boot(null, func() -> float: return clk[0]))
	boot.call()
	_ok(await _wait_until(func() -> bool: return dl.asked.has(77)), "boot/rom: the programme on air is asked of RomM at once")
	_eq(dl.asked, [77] as Array[int], "boot/rom: and not the one airing later, while the console waits")
	clk[0] = RECEIVE.BOOT_WAIT_SECONDS + 1.0
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(waited.is_empty() and RECEIVE.fetching_roms(svc._boot_watch), "boot/rom: past the 3 seconds it still waits for it")
	dl.download_progress.emit(77, 50, 100)
	_eq(float((svc._boot_watch["roms"] as Dictionary).get(SERVICE._dl_key(77), -1.0)), 0.5, "boot/rom: the screen follows its download")
	var got_path: String = _tmp_dir().path_join("Gone.sfc")
	_write(got_path, _rom(42))
	dl.download_finished.emit(77, true, got_path, "")
	_ok(await _wait_until(func() -> bool: return not waited.is_empty()), "boot/rom: arrived and read: the machine boots")
	_ok(not waited.is_empty() and bool(waited[0]["settled"]) and not bool(waited[0]["cancelled"]),
		"boot/rom: settled by the status that came after it")
	_eq(dl.asked, [77, 78] as Array[int], "boot/rom: then the programme airing later is asked, in the background")
	_eq([int(Activity.job(SERVICE._dl_key(77)).get("state", -1)), int(Activity.job(SERVICE._dl_key(78)).get("state", -1))],
		[ActivityLog.State.DONE, ActivityLog.State.QUEUED], "boot/rom: both are rows on the Activity record, done and waiting")
	_ok(FileAccess.file_exists(got_path), "boot/rom: the file whose hash is the programme's is kept")
	_eq(str(Activity.job(SERVICE._dl_key(78)).get("title", "")), "Later",
		"boot/rom: the row is named for the programme, from the catalog")
	# RomM's entry holds another file than the programme (rom 16465 on the player's server): it is not kept.
	var wrong_path: String = got_path.get_base_dir().path_join("Later.sfc")
	_write(wrong_path, _rom(44))
	dl.download_finished.emit(78, true, wrong_path, "")
	_ok(not FileAccess.file_exists(wrong_path), "romm verify: a download whose content hash is not the programme's is removed")
	_eq(int(Activity.job(SERVICE._dl_key(78)).get("state", -1)), ActivityLog.State.FAILED,
		"romm verify: and its Activity row says it failed")
	_ok(svc._requested.has(78), "romm verify: it is not asked again this session")
	_rm(got_path.get_base_dir())
	svc._fetch_due(svc._status)
	_eq(dl.asked.size(), 2, "boot/rom: one background download at a time")
	# RomM too slow: the bounded wait ends and the machine boots on what is there.
	svc._requested.clear()
	svc._inflight.clear()
	dl.asked.clear()
	clk[0] = 0.0
	waited.clear()
	boot.call()
	await _wait_until(func() -> bool: return dl.asked.has(77))
	clk[0] = RECEIVE.ROM_WAIT_SECONDS
	_ok(await _wait_until(func() -> bool: return not waited.is_empty()) and RECEIVE.fetching_roms(waited[0]),
		"boot/rom: no ROM after the ROM wait: the machine boots on what is there")
	# Power pressed again: the wait ends at once.
	svc._requested.clear()
	svc._inflight.clear()
	dl.asked.clear()
	clk[0] = 0.0
	waited.clear()
	boot.call()
	await _wait_until(func() -> bool: return dl.asked.has(77))
	svc.cancel_boot_wait()
	_ok(await _wait_until(func() -> bool: return not waited.is_empty()) and bool(waited[0]["cancelled"]),
		"boot/rom: power pressed again while it comes: the wait is called off")
	# An MSU-1 pack on air at power-on: fetched while the screen waits for it; one airing later waits for the boot.
	# (The ROM download left running by the cancelled boot above is not this case's: a status landing during the
	# pack fetch would add it to this wait.)
	svc._inflight.clear()
	var bw := RECEIVE.new_state()
	svc._boot_watch = bw
	var done_packs: Array = []
	var on_packs := func(r: Array) -> void: done_packs.append_array(r)
	svc.packs_fetched.connect(on_packs)
	var pman := {"id": "p_now", "title": "Now", "files": [
		{"role": "rom", "name": "Game.smc", "sha256": _sha(_rom(61)), "source": "user_provided"}]}
	svc._fetch_packs([{"id": "p_now", "rom_id": 31, "manifest": pman}, {"id": "p_later", "rom_id": 31, "manifest": pman}],
		["p_now"])
	_eq([svc._packs_requested.has("p_now"), svc._packs_requested.has("p_later"),
		(bw["roms"] as Dictionary).has(SERVICE._pack_key("p_now"))], [true, false, true],
		"boot/pack: at power-on only the pack on air is fetched, and the screen waits for it")
	_ok(await _wait_until(func() -> bool: return done_packs.size() == 1, 15.0) and RECEIVE.roms_landed(bw),
		"boot/pack: its end is told to the wait")
	svc.packs_fetched.disconnect(on_packs)
	svc._boot_watch = {}
	await _wait_until(func() -> bool: return not svc._busy)
	svc._requested.clear()
	svc._inflight.clear()
	svc.downloader_override = null
	svc.romm_files_override = []
	dl.queue_free()
	_rm(svc.cache_dir)
	_rm(jl.get_base_dir())
	svc.cache_dir = kept_cache


# ---- several memory packs: each its own medium, each kept filled ----

func _pack_cases() -> void:
	var dir := _tmp_dir()
	var one := BsxPack.create_blank(dir)
	var two := BsxPack.create_blank(dir)
	var three := BsxPack.create_blank(dir)
	_eq([one.get_file(), two.get_file(), three.get_file()], ["MEMORY PACK.bs", "MEMORY PACK 2.bs", "MEMORY PACK 3.bs"],
		"packs/each new pack is a file of its own, never a second label on one medium")
	_ok(BsxPack.is_own_pack_path(two) and BsxPack.is_own_pack_path(three), "packs/every minted pack is one the Satellaview writes to")
	# A programme written onto pack 2 (a header at block 4, as a download leaves one), and pack 1 left alone.
	var img := FileAccess.get_file_as_bytes(two)
	var title := "BS ZELDA".to_ascii_buffer()
	var at := 4 * BsxPack.BLOCK_SIZE + BsxPack.HEADER_HI
	for i in BsxPack.TITLE_LEN:
		img[at + i] = title[i] if i < title.size() else 0x20
	img[at + BsxPack.OFF_BLOCK_ALLOC] = 0xF0
	img[at + BsxPack.OFF_MAP] = 0x80
	img[at + BsxPack.OFF_TYPE] = 0x10
	img[at + BsxPack.OFF_ROM_SIZE] = 0x00
	img[at + BsxPack.OFF_BANK] = 0x20
	img[at + BsxPack.OFF_FIXED] = 0x33
	_write(two, img)
	_eq(BsxPack.programme_titles(two), ["BS ZELDA"] as Array[String], "packs/a programme written onto one pack is on it")
	_eq(BsxPack.display_name(one), BsxPack.EMPTY_LABEL, "packs/and the others stay as they were")
	_eq(BsxPack.free_blocks(FileAccess.get_file_as_bytes(two)), 4, "packs/its blocks are spent, the rest free")
	_ok(ROMM.pack_slot(one) != ROMM.pack_slot(two) and ROMM.pack_slot(two) != ROMM.pack_slot(three),
		"packs/each pack backs up to a RomM slot of its own")
	# A pack whose header block an interrupted download erased (BIOS Error 08 at every start) is replaced, kept aside.
	var broken := BsxPack.blank_image()
	for i in 32:
		broken[BsxPack.HEADER + i] = 0xFF
	broken[0x1234] = 0x5A
	_write(three, broken)
	var backup := BsxPack.replace_unusable(three, 1700000000)
	_eq(backup, three + ".corrupt-1700000000", "packs/a pack the BIOS cannot accept is set aside under a dated name")
	_eq(FileAccess.get_file_as_bytes(backup), broken, "packs/the old pack is kept byte for byte, never destroyed")
	_eq(FileAccess.get_file_as_bytes(three), BsxPack.blank_image(), "packs/a blank formatted pack takes its place")
	_eq(BsxPack.replace_unusable(two), "", "packs/a pack with a programme on it is left alone")
	_eq(BsxPack.replace_unusable(one), "", "packs/a blank pack is usable and left alone")
	var carved := dir.path_join("carved.bs")
	_write(carved, PackedByteArray([0xFF, 0xFF, 0xFF, 0xFF]))
	_eq(BsxPack.replace_unusable(carved), "", "packs/an image that is not a whole pack is never judged")
	_rm(dir)


# ---- BS-X BIOS by hash, and which schedule follows ----

func _bsx_image(tag: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(BIOSM.SIZE)
	var title := "Satellaview BS-X".to_ascii_buffer()
	for i in title.size():
		b[STATUS.BIOS_HEADER_AT + i] = title[i]
	b[0] = tag
	return b


func _bios_cases() -> void:
	var rows: Array[Dictionary] = BIOSM.table({})
	var ids := PackedStringArray()
	for r: Dictionary in rows:
		ids.append(str(r["id"]))
	_eq(ids, PackedStringArray(["bsx_jp", "bsx_jp_sfc", "bsx_en", "bsx_en_drm_free"]), "bios/the built-in table has the four known dumps")
	for r: Dictionary in rows:
		_ok(str(r["sha256"]).length() == 64 and str(r["sha1"]).length() == 40, "bios/%s has full hashes" % r["id"])

	var jp := _bsx_image(1)
	var en := _bsx_image(2)
	var odd := _bsx_image(3)
	var station := {"bios": [
		{"id": "t_jp", "name": "BS-X.bin", "language": "ja", "sha256": _sha(jp)},
		{"id": "t_en", "name": "BS-X (En).bin", "language": "en", "sha256": _sha(en)},
		{"id": "broken", "language": "en", "sha256": "short"},
		{"id": "nolang", "sha256": "0".repeat(64)}]}
	var t: Array[Dictionary] = BIOSM.table(station)
	_eq(t.size(), 6, "bios/the station's usable rows are added; a row with a short hash or no language is ignored")
	_eq(str(BIOSM.identify(jp, t)["id"]), "t_jp", "bios/a dump is identified by its hash")
	_eq(str(BIOSM.identify(headered_of(en), t)["id"]), "t_en", "bios/a copier header does not change the answer")
	_ok(BIOSM.identify(odd, t).is_empty(), "bios/an unknown dump says nothing about its language")
	_ok(BIOSM.identify(PackedByteArray(), t).is_empty(), "bios/no data is no dump")
	_eq(BIOSM.kind_of({"language": "ja"}), "ja", "bios/a Japanese row is the Japanese cartridge")
	_eq(BIOSM.kind_of({"language": "en"}), "en", "bios/an English row is the English cartridge")
	_eq(BIOSM.kind_of({"language": "en", "drm_free": true}), "en_drm_free", "bios/the DRM-free build is a kind of its own")
	_eq(BIOSM.kind_of({}), "", "bios/an unknown dump has no kind")
	_eq(BIOSM.save_key("bsx_cart", "ja"), "bsx_cart", "bios/the Japanese battery keeps the path it always had")
	_eq(BIOSM.save_key("bsx_cart", ""), "bsx_cart", "bios/an unknown shell too: no save is orphaned")
	_eq(BIOSM.save_key("bsx_cart", "en"), "bsx_cart_en", "bios/a translation has a battery of its own")
	_eq(BIOSM.kind_of_variant("bios_en"), "en", "bios/a spawn variant names its kind")
	_eq(BIOSM.kind_of_variant("red"), "", "bios/another variant is not a kind")

	# The rule shared with the launcher and the Go client.
	var rule := [
		["world", "ja", "ja", "world", "forced"], ["jp", "en", "", "jp", "forced"],
		["auto", "ja", "", "jp", "language"], ["auto", "ja_JP", "", "jp", "language"], ["auto", "en", "ja", "jp", "bios"],
		["auto", "ja", "en", "jp", "language"], ["auto", "en", "en", "world", "default"], ["auto", "", "", "world", "default"],
		["auto", "it", "", "world", "default"], ["", "", "ja", "jp", "bios"]]
	for c: Array in rule:
		_eq(BIOSM.variant_for(c[0], c[1], c[2]), [c[3], c[4]], "bios/variant_for(%s, %s, %s)" % [c[0], c[1], c[2]])

	# Scanning a system folder: only BS-X shells, each identified; another machine's 1 MiB file is not listed.
	var dir := _tmp_dir()
	_write(dir.path_join("BS-X.bin"), jp)
	_write(dir.path_join("BS-X (En).bin"), en)
	_write(dir.path_join("mystery.sfc"), odd)
	var other := PackedByteArray()
	other.resize(BIOSM.SIZE)
	_write(dir.path_join("scph1001.bin"), other)
	_write(dir.path_join("notes.txt"), PackedByteArray([1]))
	var found: Array[Dictionary] = BIOSM.scan(PackedStringArray([dir]), t)
	var kinds_seen := {}
	for f: Dictionary in found:
		kinds_seen[str(f["name"])] = str(f["kind"])
	_eq(kinds_seen, {"BS-X.bin": "ja", "BS-X (En).bin": "en", "mystery.sfc": ""}, "bios/the scan lists the shells, the unknown BS-X with no kind, nothing else")
	var ks: Dictionary = BIOSM.kinds(found)
	_eq(ks.keys(), ["ja", "en"], "bios/one cartridge per known language, Japanese first")

	var v: Dictionary = STATUS.check_bios_file(dir.path_join("BS-X (En).bin"), t)
	_eq([int(v["state"]), str(v["kind"]), str(v["label"])], [STATUS.State.VERIFIED, "en", "BS-X (English)"], "bios/a known dump is VERIFIED with its language")
	var u: Dictionary = STATUS.check_bios_file(dir.path_join("mystery.sfc"), t)
	_eq([int(u["state"]), str(u["kind"])], [STATUS.State.FOUND, ""], "bios/a BS-X nobody knows is FOUND, not verified, with no language")
	_eq(int(STATUS.check_bios_file(dir.path_join("absent.bin"), t)["state"]), STATUS.State.MISSING, "bios/no file is MISSING")
	_eq(int(STATUS.check_bios_file("", t)["state"]), STATUS.State.MISSING, "bios/no path is MISSING")
	_cart_cases(dir, jp, en, t)
	_rm(dir)


# ---- one BS-X cartridge per BIOS language: its shell, its label, its battery ----

func _cart_cases(dir: String, jp: PackedByteArray, en: PackedByteArray, t: Array[Dictionary]) -> void:
	var en_path := dir.path_join("BS-X (En).bin")
	_eq(BIOSM.kind_of_file(en_path, t), "en", "carts/a shell file's kind, by hash")
	_eq(BIOSM.kind_of_file(dir.path_join("mystery.sfc"), t), "", "carts/an unknown dump has none")
	_eq(BIOSM.kind_of_file(dir.path_join("absent.bin"), t), "", "carts/no file has none")
	_eq(BIOSM.kind_of_file(dir.path_join("notes.txt"), t), "", "carts/a file that is not 1 MiB is not hashed")
	_ok(BIOSM._kind_memo.has("%s|%d" % [en_path, t.size()]), "carts/a shell is hashed once and remembered")
	_eq(BIOSM.unit_save_key("bsx_cart", en_path, t), "bsx_cart_en", "carts/an English cartridge keeps an English battery")
	_eq(BIOSM.unit_save_key("bsx_cart", dir.path_join("BS-X.bin"), t), "bsx_cart", "carts/a Japanese one the battery it always had")
	_eq(BIOSM.unit_save_key("bsx_cart", "", t), "bsx_cart", "carts/no shell of its own (BS-X.bin): the old battery, never orphaned")
	_eq(BIOSM.unit_save_key("ereader", en_path, t), "ereader", "carts/another unit is untouched")
	_eq(BIOSM.unit_label("bsx_cart", en_path, t), "BS-X (English)", "carts/the cartridge says which shell it runs")
	_eq(BIOSM.unit_label("bsx_cart", dir.path_join("mystery.sfc"), t), "", "carts/an unknown shell keeps the catalog label")
	# The Satellaview card lists every kind, the ones whose shell is missing too, saying which file to add.
	var rows: Array = BIOSM.cart_rows({"ja": "a"}, "ja", "BS-X", "put it in /sys")
	_eq(rows.map(func(r: Dictionary) -> String: return str(r["label"])), ["BS-X (Japanese)", "BS-X (English)", "BS-X (English, DRM-free)"],
		"carts/one row per language, the BS-X.bin one first, whether or not the others are there")
	_eq(rows.map(func(r: Dictionary) -> String: return str(r["variant"])), ["", "bios_en", "bios_en_drm_free"],
		"carts/the first is a plain press (BS-X.bin), the others ask for their language")
	_eq([rows[0].has("missing"), str(rows[1].get("missing", ""))], [false, "BIOS missing: BS-X (En).bin (put it in /sys)"],
		"carts/a language with no shell says which file to add, and where")
	rows = BIOSM.cart_rows({"ja": "a", "en": "b", "en_drm_free": "c"}, "en", "BS-X", "")
	_eq([str(rows[0]["label"]), str(rows[1]["variant"]), rows.any(func(r: Dictionary) -> bool: return r.has("missing"))],
		["BS-X (English)", "bios_ja", false], "carts/an English BS-X.bin heads the list; every shell found, nothing missing")
	rows = BIOSM.cart_rows({}, "", "BS-X", "")
	_eq([rows.size(), str(rows[0]["label"]), str(rows[1]["variant"])], [4, "BS-X", "bios_ja"],
		"carts/an unknown or absent BS-X.bin keeps the catalog name, and the Japanese shell gets a row of its own")
	var sub := dir.path_join("pack_folder")
	DirAccess.make_dir_recursive_absolute(sub)
	_write(sub.path_join("BS-X (En).bin"), en)
	_eq(BIOSM.kinds_in(PackedStringArray([dir, sub, dir.path_join("absent")]), t), {"ja": dir.path_join("BS-X.bin"), "en": en_path},
		"carts/on the main thread, the first shell of each kind across the folders, a missing folder skipped")
	_eq(BIOSM.kinds_in(PackedStringArray([sub]), t), {"en": sub.path_join("BS-X (En).bin")}, "carts/a shell in the satellaview folder counts")

	# The Satellaview's own BIOS tile: its three shells, from RomM's satellaview platform, into its own folder.
	var svdir := dir.path_join("system_satellaview")
	DirAccess.make_dir_recursive_absolute(svdir)
	_write(svdir.path_join("BS-X (En) (DRM-Free).bin"), jp)
	var fw: Array[Dictionary] = BIOSM.firmware_rows({"en": en_path}, svdir,
		[{"id": 7, "file_name": "bs-x.BIN", "size": 1, "md5": ""}, {"id": 8, "file_name": "other.bin"}])
	_eq(fw.map(func(r: Dictionary) -> String: return str(r["path"])), ["BS-X.bin", "BS-X (En).bin", "BS-X (En) (DRM-Free).bin"],
		"svbios/one row per BS-X shell")
	_eq(fw.map(func(r: Dictionary) -> int: return int(r["status"])), [FirmwareState.Status.MISSING_REQUIRED,
		FirmwareState.Status.PRESENT, FirmwareState.Status.MISMATCH],
		"svbios/Japanese required and missing, English found elsewhere, a wrong file under the DRM-free name")
	_eq([int(fw[0]["romm"].get("id", 0)), (fw[1]["romm"] as Dictionary).is_empty()], [7, true],
		"svbios/a shell RomM holds under satellaview is offered, matched by name in any case")
	_eq(str(fw[2]["dest"]), svdir.path_join("BS-X (En) (DRM-Free).bin"), "svbios/it installs into the Satellaview's own folder")
	var refreshed: Dictionary = REFRESH.run({"dir": dir.path_join("cache"), "now": T_2026_W51, "status": true,
		"system_dir": dir, "rom_dirs": PackedStringArray(), "romm_files": []}, Callable())
	var st: Dictionary = refreshed["status"]
	_eq([str(st["cart_default"]), (st["carts"] as Dictionary).keys()], ["", []],
		"carts/the built-in table knows none of the test dumps: no kinds, no choice offered")
	var station_rows := {"bios": [{"id": "t_jp", "language": "ja", "sha256": _sha(jp)}, {"id": "t_en", "language": "en", "sha256": _sha(en)}]}
	CACHE.store(dir.path_join("cache"), CACHE.STATION, JSON.stringify(station_rows).to_utf8_buffer())
	st = REFRESH.run({"dir": dir.path_join("cache"), "now": T_2026_W51, "status": true,
		"system_dir": dir, "rom_dirs": PackedStringArray(), "romm_files": []}, Callable())["status"]
	_eq([str(st["cart_default"]), (st["carts"] as Dictionary).keys()], ["ja", ["ja", "en"]],
		"carts/with the station's table: a cartridge per language, and BS-X.bin is the Japanese one")
	_eq(str((st["carts"] as Dictionary)["en"]).get_file(), "BS-X (En).bin", "carts/the English cartridge runs the English file")


# ---- the two schedules: the index lists variants, the client follows one ----

func _variant_docs() -> Dictionary:
	var d := _station_docs()
	d[CACHE.INDEX] = {"protocol_version": 1, "default": "world", "weeks": ["2026-W51"], "fallback": "fallback.json",
		"variants": {"world": {"name": "World", "languages": ["en"], "weeks": ["2026-W51", "2026-W52"], "fallback": "fallback.json"},
			"jp": {"name": "Japan", "languages": ["ja", "en"], "weeks": ["2026-W51", "2026-W52"], "fallback": "fallback.json"}}}
	for v: String in ["world", "jp"]:
		d["schedules/%s/2026-W51.json" % v] = {"protocol_version": 1, "revision": 1, "variant": v,
			"entries": [_entry("a", MONDAY_W51, MONDAY_W51 + 600, "Title in %s" % v)]}
		d["schedules/%s/2026-W52.json" % v] = {"protocol_version": 1, "revision": 1, "variant": v, "entries": []}
		d["schedules/%s/fallback.json" % v] = {"protocol_version": 1, "kind": "fallback", "start": "2021-01-01T00:00:00Z", "entries": []}
	return d


func _variant_cases() -> void:
	_eq(CACHE.week_rel("2026-W51"), "schedules/2026-W51.json", "variants/no variant: the flat path, as before")
	_eq(CACHE.week_rel("2026-W51", "world"), "schedules/world/2026-W51.json", "variants/a variant has its own folder")
	_eq(CACHE.fallback_rel({"fallback": "fallback.json"}, "jp"), "schedules/jp/fallback.json", "variants/and its own fallback")
	_ok(CACHE.is_variant_id("world") and CACHE.is_variant_id("jp") and not CACHE.is_variant_id("../x") and not CACHE.is_variant_id("A") and not CACHE.is_variant_id(""), "variants/a server cannot steer a path with a variant id")
	var idx: Dictionary = _variant_docs()[CACHE.INDEX]
	_eq(CACHE.effective_variant(idx, "jp"), "jp", "variants/a published variant is followed")
	_eq(CACHE.effective_variant(idx, "mars"), "world", "variants/an unknown one falls to the index's default")
	_eq(CACHE.effective_variant({"variants": {"zz": {}, "aa": {}}}, "x"), "aa", "variants/no default: the first by name")
	_eq(CACHE.effective_variant({"weeks": []}, "world"), "", "variants/a flat index has none")
	_eq(CACHE.variants({"variants": {"../evil": {}, "ok": {}}}).keys(), ["ok"], "variants/a badly named variant in the index is dropped")

	var st := FakeStation.new()
	st.docs = _variant_docs()
	var dir := _tmp_dir()
	var r: Dictionary = SYNC.run(dir, T_2026_W51, st.fetch, false, "jp")
	_ok(bool(r["ok"]) and str(r["variant"]) == "jp", "variants/a refresh following Japan succeeds", str(r))
	_ok(st.asked.has("schedules/jp/2026-W51.json") and not st.asked.has("schedules/world/2026-W51.json"), "variants/only the followed variant is fetched")
	var b: Dictionary = CACHE.bundle(dir, T_2026_W51, "jp")
	_eq(str(b["variant"]), "jp", "variants/the bundle says which one it holds")
	_eq(str((b["weeks"][0] as Dictionary)["entries"][0]["title"]), "Title in jp", "variants/and holds that variant's schedule")
	var other: Dictionary = CACHE.bundle(dir, T_2026_W51, "world")
	_ok(not bool(other["has_schedule"]), "variants/the other variant is not in the cache, so nothing is shown from it")
	_rm(dir)

	# End to end through the refresh: the setting, the language and the BIOS in use pick the schedule.
	var root := _tmp_dir()
	var sys := root.path_join("system")
	DirAccess.make_dir_recursive_absolute(root.path_join("roms"))
	var jp := _bsx_image(11)
	var docs := _variant_docs()
	(docs[CACHE.STATION] as Dictionary)["bios"] = [{"id": "t_jp", "name": "BS-X.bin", "language": "ja", "sha256": _sha(jp)}]
	var rs := FakeStation.new()
	rs.docs = docs
	var p := {"dir": root.path_join("cache"), "now": T_2026_W51, "bias": 0, "sync": true, "status": true, "tuned": true,
		"rom_dirs": PackedStringArray([root.path_join("roms")]), "system_dir": sys, "romm_files": [], "memo_path": root.path_join("h.json"),
		"setting": "auto", "language": "en"}
	var out: Dictionary = REFRESH.run(p, rs.fetch)
	_eq(str(out["variant"]), "world", "variants/English, no BIOS: World")
	_eq(str(out["status"]["info"]["variant_name"]), "World", "variants/and the panel says World")
	_write(sys.path_join("BS-X.bin"), jp)
	p["force"] = true
	out = REFRESH.run(p, rs.fetch)
	_eq(str(out["variant"]), "jp", "variants/a known Japanese BS-X in use: Japan")
	_ok(str(out["status"]["info"]["variant_why"]).contains("Japanese"), "variants/and the panel says why", str(out["status"]["info"]))
	p["setting"] = "world"
	out = REFRESH.run(p, rs.fetch)
	_eq(str(out["variant"]), "world", "variants/forcing World beats the Japanese BIOS")
	p["setting"] = "auto"
	p["language"] = "ja"
	_rm(sys)
	out = REFRESH.run(p, rs.fetch)
	_eq(str(out["variant"]), "jp", "variants/a Japanese system language: Japan")
	var rows: Array = out["status"]["rows"]
	var has_sched := false
	for row: Array in rows:
		has_sched = has_sched or str(row[0]) == "Schedule"
	_ok(has_sched, "variants/the card has a Schedule line")
	# A station with no variants (an older one): the flat files, no variant named.
	var flat := FakeStation.new()
	flat.docs = _station_docs()
	p["dir"] = root.path_join("cache_flat")
	out = REFRESH.run(p, flat.fetch)
	_eq(str(out["variant"]), "", "variants/an older station has none, and still works")
	_ok(bool(out["status"]["info"]["has_schedule"]), "variants/and its flat schedule is shown")
	_rm(root)


# ---- translations and MSU-1 packs: the ROM by hash, its music beside it by name and size ----

func _msu_manifest(rom: PackedByteArray) -> Dictionary:
	return {"id": "tr_game", "title": "Game (English)", "load_mode": "rom", "translation_of": "bs_game",
		"languages": ["en"], "files": [
		{"role": "rom", "name": "Game.smc", "size": rom.size(), "sha256": _sha(rom),
			"sha1": LOCAL.digest(rom, HashingContext.HASH_SHA1), "source": "user_provided"},
		{"role": "audio", "name": "Game-1.pcm", "size": 10, "sha256": "a".repeat(64), "sha1": "b".repeat(40), "source": "user_provided"},
		{"role": "audio", "name": "Game-2.pcm", "size": 0, "sha256": "c".repeat(64), "source": "user_provided"},
		{"role": "data", "name": "Game.msu", "size": 5, "sha256": "d".repeat(64), "source": "user_provided"}]}


func _msu_cases() -> void:
	var dir := _tmp_dir()
	var games := dir.path_join("snes")
	var rom := _rom(77)
	var m := _msu_manifest(rom)
	_write(games.path_join("Game.smc"), rom)
	_write(games.path_join("Game-1.pcm"), _rom(1, 10))
	_write(games.path_join("Game-2.pcm"), _rom(2, 3))
	_write(games.path_join("Game.msu"), _rom(3, 5))

	var named := REFRESH.named_files({"tr_game": m, "bs_x": {"load_mode": "bsx_rom", "files": [{"role": "rom", "name": "x.bs"}]}},
		PackedStringArray(["tr_game", "bs_x"]), PackedStringArray([games]))
	_eq(named, PackedStringArray([games.path_join("Game.smc"), games.path_join("tr_game/Game.smc")]),
		"msu/a game that runs by itself is looked for by name in the console's folder (and its RomM pack folder); BS data is not")
	var memo := {}
	var local := LOCAL.scan(PackedStringArray([dir.path_join("satellaview")]), memo, named)
	_ok(memo.has(games.path_join("Game.smc")) and memo.size() == 1, "msu/only the named ROM is read, never the .pcm/.msu")
	var r: Dictionary = STATUS.check_rom(m, local)
	_eq(int(r["state"]), STATUS.State.VERIFIED, "msu/the pack is VERIFIED by its ROM's hash alone")
	_eq((r["files"] as Array).size(), 1, "msu/the companions are not hash-checked")
	_eq([(r["companions"] as Array).size(), (r["audio_missing"] as Array).size()], [3, 0], "msu/every companion is found beside the ROM by name and size")
	_eq(STATUS.pack_note(r), "; standalone only: plays as a Super Famicom cartridge, not offered to the BS-X; MSU-1 music being verified", "msu/the panel says how it plays, and that its music is not hashed yet")
	_eq(STATUS.pack_note({"load_mode": "bsx_rom"}), "; BS-X files ready", "msu/a BS programme's files are ready for the BS-X town")

	DirAccess.remove_absolute(games.path_join("Game-1.pcm"))
	_write(games.path_join("Game.msu"), _rom(3, 6))
	r = STATUS.check_rom(m, local)
	_eq(r["audio_missing"], ["Game-1.pcm", "Game.msu"], "msu/a missing track, and one of the wrong size, are missing")
	_eq(int(r["state"]), STATUS.State.VERIFIED, "msu/the pack still plays, without its music")
	_ok(STATUS.pack_note(r).contains("MSU-1 music incomplete: 2 file(s) missing next to the ROM"), "msu/and the panel says so")
	_eq(STATUS.boot_warning([r] as Array[Dictionary], [{"content_id": str(r["id"]), "s": 0, "e": 9}] as Array[Dictionary], 1,
		false, false), "", "msu/missing music is not a missing ROM: no boot warning")

	_write(games.path_join("Game-1.pcm"), _rom(1, 10))
	_write(games.path_join("Game.msu"), _rom(3, 5))
	_write(games.path_join("Renamed.sfc"), rom)
	var renamed_local := LOCAL.scan(PackedStringArray(), {}, PackedStringArray([games.path_join("Renamed.sfc")]))
	r = STATUS.check_rom(m, renamed_local)
	_ok(bool(r["renamed"]) and STATUS.pack_note(r).contains("plays from a linked copy named Game.smc"), "msu/a renamed ROM is said to play its music from a copy under the pack's name")

	var zip_path := dir.path_join("satellaview").path_join("Game.zip")
	DirAccess.make_dir_recursive_absolute(zip_path.get_base_dir())
	var zp := ZIPPacker.new()
	zp.open(zip_path)
	zp.start_file("Game.smc")
	zp.write_file(rom)
	zp.close_file()
	zp.close()
	r = STATUS.check_rom(m, LOCAL.scan(PackedStringArray([zip_path.get_base_dir()])))
	_eq([int(r["state"]), (r["audio_missing"] as Array).size()], [STATUS.State.VERIFIED, 3], "msu/a ROM in a ZIP with no tracks beside the archive: its music is missing")
	r = STATUS.check_rom(m, {})
	_eq([int(r["state"]), (r["audio_missing"] as Array).size()], [STATUS.State.MISSING, 3], "msu/no ROM, no music")

	var idx := ROMM.index_rows([{"id": 5, "sha1_hash": LOCAL.digest(rom, HashingContext.HASH_SHA1), "systemid": "snes"},
		{"id": 6, "sha1_hash": "b".repeat(40), "systemid": "snes"}])
	_eq(ROMM.match_map({"tr_game": m}, PackedStringArray(["tr_game"]), idx), {LOCAL.digest(rom, HashingContext.HASH_SHA1): 5},
		"msu/RomM is matched on the ROM only, never on a companion")
	_verify_cases(dir)
	_romm_pack_cases()
	_launch_cases()

	_eq(REFRESH.translations({"tr_game": m, "bs_game": {"id": "bs_game"}}), {"tr_game": true}, "msu/the translations in the catalog")
	var station := {"name": "reStella View", "slots": [{"id": "a", "name": "Stadium"}]}
	var entries: Array[Dictionary] = SCHED.entries_of({"entries": [_entry("a", MONDAY_W51 + 3600, MONDAY_W51 + 7200, "Game (English)",
		{"source": "series", "series": {"id": "g", "part": 1, "parts": 4}, "content_id": "tr_game", "localized_from": "bs_game"})]})
	var ch: Array[Dictionary] = PAMPHLET.chapters(station, entries, MONDAY_W51, 0, {"translations": {"tr_game": true}})
	_ok(str(ch[1]["xhtml"]).contains("[part 1 of 4] [English translation]"), "msu/the guide marks a translation World airs in the original's place")
	_rm(dir)


## The pack whose companions carry their real SHA-256 (Game-2.pcm's published hash is deliberately another file's).
func _verified_manifest(rom: PackedByteArray, msu: PackedByteArray, t1: PackedByteArray, t2_published: PackedByteArray) -> Dictionary:
	return {"id": "tr_game", "title": "Game (English)", "load_mode": "rom", "files": [
		{"role": "rom", "name": "Game.smc", "size": rom.size(), "sha256": _sha(rom), "source": "user_provided"},
		{"role": "data", "name": "Game.msu", "size": msu.size(), "sha256": _sha(msu), "source": "user_provided"},
		{"role": "audio", "name": "Game-1.pcm", "size": t1.size(), "sha256": _sha(t1), "source": "user_provided"},
		{"role": "audio", "name": "Game-2.pcm", "size": t2_published.size(), "sha256": _sha(t2_published), "source": "user_provided"}]}


## Companions hashed in the background (resolve.VerifyCompanions): looked up, never computed by a status; one pass
## settles them; a bad one is refused.
func _verify_cases(dir: String) -> void:
	var games := dir.path_join("verify")
	var rom := _rom(91)
	var msu := _rom(92, 64)
	var t1 := _rom(93, 4000)
	var t2 := _rom(94, 4000)
	_write(games.path_join("Game.smc"), rom)
	_write(games.path_join("Game.msu"), msu)
	_write(games.path_join("Game-1.pcm"), t1)
	_write(games.path_join("Game-2.pcm"), t2)
	var m := _verified_manifest(rom, msu, t1, _rom(95, 4000))
	var local := LOCAL.scan(PackedStringArray(), {}, PackedStringArray([games.path_join("Game.smc")]))
	var memo := {}
	var r: Dictionary = STATUS.check_rom(m, local, {}, memo)
	_eq([(r["companions"] as Array).size(), int(r["audio_unverified"]), memo.size()], [3, 3, 0],
		"verify/a status only looks hashes up: three companions Unverified, nothing hashed")
	_ok(STATUS.pack_note(r).contains("MSU-1 music being verified"), "verify/the panel says the music is being verified")
	var results: Array[Dictionary] = [r]
	_eq(COMPANIONS.pending(results), 3, "verify/three are left for the background pass")
	_eq(COMPANIONS.verify(results, memo), 3, "verify/the pass hashes each pending companion once")
	r = STATUS.check_rom(m, local, {}, memo)
	_eq([(r["companions"] as Array).size(), r["audio_bad"], int(r["audio_unverified"])], [2, ["Game-2.pcm"], 0],
		"verify/checked again: two Verified, the one whose hash is not the published one is Bad")
	_ok((r["companions"] as Array).all(func(c: Dictionary) -> bool: return int(c["state"]) == COMPANIONS.State.VERIFIED),
		"verify/the companions left are all Verified")
	_ok(STATUS.pack_note(r).contains("1 file(s) are not the published ones and are left out"), "verify/the panel says one is refused")
	_eq(int(r["state"]), STATUS.State.VERIFIED, "verify/a bad track never makes the programme missing")
	# A file that changes is read again: its memo entry no longer matches its size.
	_write(games.path_join("Game-1.pcm"), _rom(93, 4001))
	_eq(COMPANIONS.lookup(memo, games.path_join("Game-1.pcm")), "", "verify/a changed file's remembered hash is not used")
	_write(games.path_join("Game-1.pcm"), t1)
	_eq(COMPANIONS.hash_file(games.path_join("Game-1.pcm"), {}, [true]), "", "verify/an abort stops a hash mid-file")
	var no_hash := m.duplicate(true)
	(no_hash["files"] as Array)[3]["sha256"] = ""
	r = STATUS.check_rom(no_hash, local, {}, {})
	_eq(int(r["audio_unverified"]), 2, "verify/a companion with no published hash is never queued for a pass")

	# The pipeline: the status lands with the companions pending, the service asks one pass, which settles them.
	var root := _tmp_dir()
	var st := FakeStation.new()
	st.docs = _station_docs()
	(st.docs[CACHE.CATALOG] as Dictionary)["items"] = [m]
	(st.docs["schedules/2026-W51.json"] as Dictionary)["entries"] = [
		_entry("a", T_2026_W51 - 60, T_2026_W51 + 600, "Game", {"content_id": "tr_game"})]
	var p := {"dir": root.path_join("cache"), "now": T_2026_W51, "bias": 0, "sync": true, "status": true, "tuned": true,
		"rom_dirs": PackedStringArray(), "game_dirs": PackedStringArray([games]), "system_dir": root.path_join("sys"),
		"romm_files": [], "memo_path": root.path_join("h.json"), "companion_memo_path": root.path_join("c.json")}
	var status: Dictionary = REFRESH.run(p, st.fetch)["status"]
	_eq([int(status["companions_pending"]), SERVICE.needs_verify(status)], [3, true],
		"verify/refresh: the first status reports three pending, and the service asks for a pass")
	_ok(not FileAccess.file_exists(str(p["companion_memo_path"])), "verify/refresh: the status itself hashed nothing")
	p["verify"] = true
	p["sync"] = false
	status = REFRESH.run(p, st.fetch)["status"]
	var res: Dictionary = (status["results"] as Array)[0]
	_eq([int(status["companions_pending"]), res["audio_bad"], SERVICE.needs_verify(status)], [0, ["Game-2.pcm"], false],
		"verify/refresh: the pass settles them, refuses the bad one, and asks for no other pass")
	_ok(FileAccess.file_exists(str(p["companion_memo_path"])), "verify/refresh: the hashes are kept for the next run")
	_eq(SERVICE.needs_verify({"companions_pending": 1, "verified_pass": true}), false,
		"verify/a file the pass could not read never asks for pass after pass")
	p["verify"] = false
	status = REFRESH.run(p, st.fetch)["status"]
	_eq(int(status["companions_pending"]), 0, "verify/refresh: the next status reads them back without hashing")
	_rm(root)


## An MSU-1 pack from the player's own RomM (romm.FetchPack): each file by id under the manifest's name, checked
## before it is kept, a bad or absent companion reported missing, a file already right never fetched again.
func _romm_pack_cases() -> void:
	var root := _tmp_dir()
	var rom := _rom(81)
	var msu := _rom(82, 64)
	var t1 := _rom(83, 300)
	var t2 := _rom(84, 300)
	var m := {"id": "tr_game", "title": "Game", "load_mode": "rom", "files": [
		{"role": "rom", "name": "Game.smc", "size": rom.size(), "sha256": _sha(rom), "sha1": LOCAL.digest(rom, HashingContext.HASH_SHA1), "source": "user_provided"},
		{"role": "data", "name": "Game.msu", "size": msu.size(), "sha256": _sha(msu), "source": "user_provided"},
		{"role": "audio", "name": "Game-1.pcm", "size": t1.size(), "sha256": _sha(t1), "source": "user_provided"},
		{"role": "audio", "name": "Game-2.pcm", "size": t2.size(), "sha256": _sha(t2), "source": "user_provided"},
		{"role": "audio", "name": "Game-3.pcm", "size": 300, "sha256": "e".repeat(64), "source": "user_provided"}]}
	var files := [{"id": 1, "file_name": "Renamed (Server).smc", "file_size_bytes": rom.size(), "sha1_hash": LOCAL.digest(rom, HashingContext.HASH_SHA1)},
		{"id": 2, "file_name": "game.MSU", "file_size_bytes": msu.size()},
		{"id": 3, "file_name": "Game-1.pcm", "file_size_bytes": t1.size()},
		{"id": 4, "file_name": "Game-2.pcm", "file_size_bytes": t2.size()},
		{"id": 5, "file_name": "Game-3.pcm", "file_size_bytes": 300, "missing_from_fs": true}]
	_eq(int(PACK.find(files, m["files"][0], true).get("id", 0)), 1, "romm_pack/the ROM is found by SHA-1 under another name")
	_eq(int(PACK.find(files, m["files"][1], false).get("id", 0)), 2, "romm_pack/a companion is found by name, any case, and size")
	_ok(PACK.find(files, {"name": "Game-1.pcm", "size": 299}, false).is_empty(), "romm_pack/a companion of another size is not it")
	_ok(PACK.find(files, m["files"][4], false).is_empty(), "romm_pack/a file RomM marks missing from its disk is skipped")
	_eq(PACK.safe_name("../../etc/x.pcm"), "x.pcm", "romm_pack/a name never leaves the pack's folder")

	var fake := FakeRomm.new()
	fake.rom_id = 9
	fake.record = {"id": 9, "files": files}
	# Track 2 is served with other bytes than the published ones.
	fake.content = {1: rom, 2: msu, 3: t1, 4: _rom(85, 300)}
	var r := PACK.fetch(m, 9, root, fake.api())
	var dir := root.path_join("Game")
	_eq([bool(r["ok"]), int(r["fetched"]), int(r["have"]), r["missing"]], [true, 3, 0, ["Game-2.pcm", "Game-3.pcm"]],
		"romm_pack/ROM, data and the good track are kept; the bad and the absent track are missing")
	_eq(str(r["rom"]), dir.path_join("Game.smc"), "romm_pack/the ROM is kept under the pack's name, the one Snes9x looks for")
	_eq(FileAccess.get_file_as_bytes(dir.path_join("Game.msu")), msu, "romm_pack/a companion is kept under the manifest's name")
	_ok(not FileAccess.file_exists(dir.path_join("Game-2.pcm")) and not FileAccess.file_exists(dir.path_join("Game-2.pcm.part")),
		"romm_pack/a file whose hash is not the published one is deleted, never kept")
	_ok(fake.asked.all(func(a: String) -> bool: return a.begins_with("/api/roms/9")),
		"romm_pack/only the player's RomM entry is asked, by API path")
	_ok(fake.asked.has("/api/roms/9/content/Game-1.pcm?file_ids=3"), "romm_pack/each file is asked for by its id, not as the entry's zip")
	fake.asked.clear()
	r = PACK.fetch(m, 9, root, fake.api())
	_eq([int(r["fetched"]), int(r["have"])], [0, 3], "romm_pack/again: what is there and right is not fetched again")
	fake.content[1] = _rom(86)
	DirAccess.remove_absolute(dir.path_join("Game.smc"))
	r = PACK.fetch(m, 9, root, fake.api())
	_ok(not bool(r["ok"]) and str(r["error"]).begins_with("the ROM") and not FileAccess.file_exists(dir.path_join("Game.smc")),
		"romm_pack/a ROM that is not the published dump fails the pack and is not kept")
	fake.record = {"id": 9, "files": []}
	r = PACK.fetch(m, 9, root, fake.api())
	_eq([bool(r["plain"]), (r["missing"] as Array).size()], [true, 4], "romm_pack/an entry with no files of its own is a plain ROM, no music")

	# Due: an armed pack on air with music missing, whose ROM RomM holds.
	var now := T_2026_W51
	var entries: Array[Dictionary] = SCHED.entries_of({"entries": [_entry("a", now - 60, now + 600, "Game", {"content_id": "tr_game"})]})
	var res := STATUS.check_rom(m, {})
	var sha1 := str(m["files"][0]["sha1"])
	var due := ROMM.due_packs([res] as Array[Dictionary], entries, now, ROMM.HORIZON, true, {"tr_game": m}, {sha1: 9})
	_eq(due.size(), 0, "romm_pack/a ROM missing everywhere is no pack to fetch")
	res = STATUS.check_rom(m, {}, {sha1: 9})
	due = ROMM.due_packs([res] as Array[Dictionary], entries, now, ROMM.HORIZON, true, {"tr_game": m}, {sha1: 9})
	_eq([due.size(), int(due[0]["rom_id"]) if due.size() > 0 else 0], [1, 9], "romm_pack/a pack only on RomM, airing now, is due as a pack")
	_eq(ROMM.due_packs([res] as Array[Dictionary], entries, now, ROMM.HORIZON, false, {"tr_game": m}, {sha1: 9}).size(), 0,
		"romm_pack/not armed: nothing")
	_eq(ROMM.due_packs([res] as Array[Dictionary], entries, now + 3600, ROMM.HORIZON, true, {"tr_game": m}, {sha1: 9}).size(), 0,
		"romm_pack/a pack that already aired is not fetched")
	_rm(root)


## A renamed or zipped pack's ROM boots from a tree linked under the pack's names (resolve.Launchable); a Bad track is
## left out; with no symlinks the small ROM is copied beside its tracks instead; the player's files are never changed.
func _launch_cases() -> void:
	var root := _tmp_dir()
	var lib := root.path_join("lib")
	var cache := root.path_join("msu")
	var rom := _rom(101)
	var msu := _rom(102, 64)
	var t1 := _rom(103, 500)
	var t2 := _rom(104, 500)
	_write(lib.path_join("Renamed.sfc"), rom)
	_write(lib.path_join("Game.msu"), msu)
	_write(lib.path_join("Game-1.pcm"), t1)
	_write(lib.path_join("Game-2.pcm"), t2)
	var good := _verified_manifest(rom, msu, t1, t2)
	var with_bad := _verified_manifest(rom, msu, t1, _rom(105, 500))
	var renamed := LOCAL.scan(PackedStringArray(), {}, PackedStringArray([lib.path_join("Renamed.sfc")]))
	var cmemo := {}
	COMPANIONS.verify([STATUS.check_rom(good, renamed)] as Array[Dictionary], cmemo)
	var r := STATUS.check_rom(with_bad, renamed, {}, cmemo)
	var plan := LAUNCH.launchable(r, cache)
	var tree := str(plan["path"]).get_base_dir()
	_eq([str(plan["mode"]), str(plan["path"]).get_file()], ["tree", "Game.smc"], "launch/a renamed ROM boots from a tree, under the pack's name")
	_eq(FileAccess.get_file_as_bytes(str(plan["path"])), rom, "launch/the tree's ROM is the player's ROM")
	var td := DirAccess.open(tree)
	_ok(td.is_link("Game.smc") and td.read_link("Game.smc") == lib.path_join("Renamed.sfc"), "launch/the ROM is linked, not copied")
	_ok(td.is_link("Game.msu") and td.is_link("Game-1.pcm"), "launch/each good companion is linked under the pack's name")
	_ok(not FileAccess.file_exists(tree.path_join("Game-2.pcm")) and not td.is_link("Game-2.pcm"), "launch/a Bad track is not in the tree")
	_eq(LAUNCH.launchable(r, cache)["path"], plan["path"], "launch/a second boot finds the same tree")
	_ok(FileAccess.file_exists(lib.path_join("Renamed.sfc")) and not FileAccess.file_exists(lib.path_join("Game.smc")), "launch/the player's files are not touched")

	# Named as the pack names it: as it is; with a Bad track beside it, a tree all the same, without that track.
	_write(lib.path_join("Game.smc"), rom)
	var named := LOCAL.scan(PackedStringArray(), {}, PackedStringArray([lib.path_join("Game.smc")]))
	_eq(LAUNCH.launchable(STATUS.check_rom(good, named, {}, cmemo), cache)["mode"], "as_is", "launch/a ROM under the pack's name with good tracks boots as it is")
	var bad_plan := LAUNCH.launchable(STATUS.check_rom(with_bad, named, {}, cmemo), cache)
	_ok(bad_plan["mode"] == "tree" and not FileAccess.file_exists(str(bad_plan["path"]).get_base_dir().path_join("Game-2.pcm")),
		"launch/in place but with a Bad track: a tree without it, so the bad track is never handed over")
	DirAccess.remove_absolute(lib.path_join("Game.smc"))

	# Zipped: the tracks beside the archive, the ROM written out of it into the tree.
	var zip_path := lib.path_join("Pack.zip")
	var zp := ZIPPacker.new()
	zp.open(zip_path)
	zp.start_file("whatever.sfc")
	zp.write_file(rom)
	zp.close_file()
	zp.close()
	var zr := STATUS.check_rom(good, LOCAL.scan(PackedStringArray(), {}, PackedStringArray([zip_path])), {}, cmemo)
	_eq([bool(zr["zipped"]), (zr["companions"] as Array).size()], [true, 3], "launch/a zipped ROM's tracks are found beside the archive")
	var zplan := LAUNCH.launchable(zr, cache)
	_ok(zplan["mode"] == "tree" and FileAccess.get_file_as_bytes(str(zplan["path"])) == rom
		and not DirAccess.open(str(zplan["path"]).get_base_dir()).is_link("Game.smc"), "launch/the zipped ROM is written out into its tree")
	DirAccess.remove_absolute(zip_path)

	# No symlinks (Android): only the small ROM is copied, beside its tracks, under the pack's name.
	var no_link := func(_a: String, _b: String) -> Error: return FAILED
	var bplan := LAUNCH.launchable(STATUS.check_rom(good, renamed, {}, cmemo), root.path_join("msu_nolink"), no_link)
	_eq([str(bplan["mode"]), str(bplan["path"])], ["beside", lib.path_join("Game.smc")], "launch/no symlinks: the ROM is copied beside its tracks")
	_eq(FileAccess.get_file_as_bytes(lib.path_join("Game.smc")), rom, "launch/the copy is the ROM; the tracks are never copied")
	_ok(not FileAccess.file_exists(root.path_join("msu_nolink").path_join("x")) and FileAccess.get_file_as_bytes(lib.path_join("Game-1.pcm")) == t1,
		"launch/no symlinks: the tracks stay where they are")
	DirAccess.remove_absolute(lib.path_join("Game.smc"))
	_eq(LAUNCH.launchable(STATUS.check_rom(with_bad, renamed, {}, cmemo), root.path_join("msu_nolink2"), no_link)["mode"], "as_is",
		"launch/no symlinks and a Bad track: the ROM boots as it is, the bad track never played")
	_write(lib.path_join("Game.smc"), _rom(106))
	var clash := LAUNCH.launchable(STATUS.check_rom(good, renamed, {}, cmemo), root.path_join("msu_nolink3"), no_link)
	_ok(clash["mode"] == "as_is" and FileAccess.get_file_as_bytes(lib.path_join("Game.smc")) == _rom(106),
		"launch/no symlinks: another file under the pack's name is never overwritten")
	DirAccess.remove_absolute(lib.path_join("Game.smc"))

	# From the cartridge's path alone, and through the service.
	_eq(LAUNCH.for_rom(lib.path_join("Renamed.sfc"), [with_bad], {}, cmemo, cache)["path"], plan["path"], "launch/a cartridge's file is matched to its pack by content")
	_write(lib.path_join("Other.sfc"), _rom(107))
	_eq(LAUNCH.for_rom(lib.path_join("Other.sfc"), [with_bad], {}, cmemo, cache)["mode"], "as_is", "launch/a ROM that is no pack's boots as it is")
	var svc := SERVICE.new()
	svc.autostart_timer = false
	svc.cache_dir = root.path_join("cache")
	svc.launch_dir_override = root.path_join("svc_msu")
	svc.companion_memo_path = root.path_join("c.json")
	AtomicFile.write_text(svc.companion_memo_path, JSON.stringify(cmemo), "")
	CACHE.store(svc.cache_dir, CACHE.CATALOG, JSON.stringify({"items": [with_bad]}).to_utf8_buffer())
	var booted := svc.launchable(lib.path_join("Renamed.sfc"))
	_ok(booted.begins_with(root.path_join("svc_msu")) and booted.get_file() == "Game.smc"
		and not FileAccess.file_exists(booted.get_base_dir().path_join("Game-2.pcm")), "launch/service: the cartridge boots its pack's tree")
	_eq(svc.launchable(lib.path_join("Other.sfc")), "", "launch/service: any other ROM boots unchanged")
	svc.free()
	_rm(root)


# ---- the BS-X broadcast (town) ----

## Shift-JIS as the Go exporter writes it: every expected value below was printed by client/internal/bsx itself.
func _sjis_cases() -> void:
	_eq(SJIS.encode("A～é😀\nx\r\nｱ").hex_encode(), "4181601a1a0d780db1",
		"sjis/ASCII, a wave dash, SUB for what Shift-JIS has not, newlines as CR, half-width kana in one byte")
	_eq(SJIS.encode("広場").hex_encode(), "8d4c8fea", "sjis/kanji are two bytes")
	_eq(ReStellaSjisTable.CHARS.length(), ReStellaSjisTable.COUNT, "sjis/the table has one code per character")
	_eq(ReStellaSjisTable.CODES.length(), 4 * ReStellaSjisTable.COUNT, "sjis/four hex digits per code")
	_eq(SJIS.cut("サテラビュー特別番組スペシャル", 20), "サテラビュー特別番組", "sjis/cut keeps whole two-byte glyphs")
	_eq(SJIS.cut("ab😀cd", 4), "ab😀c", "sjis/cut counts an unsupported character as its one SUB byte")
	_eq(SJIS.dialogue("Hello from the plaza! Today we have a lot of programmes for you, so stay tuned and enjoy them all.", 254),
		"Hello from the plaza! Today we\nhave a lot of programmes for\nyou, so stay tuned and enjoy\nthem all.",
		"sjis/dialogue wraps Latin words at 32 bytes")
	_eq(SJIS.dialogue(TOWN.WELCOME_JA, 99),
		"reStella Viewに接続しました！み\nんなで復活させるサテラビューだよ\n！", "sjis/dialogue wraps Japanese glyph by glyph (no gap before a glyph, Go ef276ae)")
	_eq(SJIS.dialogue("Supercalifragilisticexpialidocious-and-even-longer word", 254), "",
		"sjis/a word wider than a line ends the text (as Go)")
	_eq(SJIS.dialogue("one two three four five six seven eight nine ten", 20), "one two three four", "sjis/dialogue stops at the byte limit")
	_eq(SJIS.dialogue("a\n\nb", 254), "a\n\nb", "sjis/paragraphs are kept")
	_eq(SJIS.margin("one two three four five six seven eight nine", 254), " one two three four five six\n seven eight nine",
		"sjis/margin indents every line by one space within the 32-cell line")
	_eq(SJIS.margin("こんにちは", 254), "\u3000こんにちは", "sjis/margin indents Japanese text by a full-width space")
	_eq(SJIS.margin("  \n ", 254), "", "sjis/margin leaves blank text empty")
	_eq(SJIS.dialogue(" one two", 254), " one two", "sjis/dialogue keeps a paragraph's own indent")
	# Per-box wrap (Go 1db26bb boxCases, same strings): the door box 32x3 without paging, the description box 25x3.
	var box_cases := [
		["Now on air: BS Zelda no Densetsu - Map 2 (English)!", SJIS.DESC_WIDTH,
			" Now on air: BS Zelda no\n Densetsu - Map 2\n (English)!", true],
		["Saotome Girls School: after-school classics. Boys are welcome to receive, just this once!", SJIS.LINE_WIDTH,
			" Saotome Girls School:\n after-school classics. Boys are\n welcome to receive, just...", false],
		["いま放送中：ＢＳゼルダの伝説　古代の石盤　第１話！ぜひ見てね、おもしろいよ！", SJIS.DESC_WIDTH,
			"\u3000いま放送中：ＢＳゼルダ\n\u3000の伝説 古代の石盤 第１\n\u3000話！ぜひ見てね、おも…", false]]
	for c: Array in box_cases:
		_eq([SJIS.margin_box(c[0], 254, c[1], SJIS.BOX_LINES), SJIS.fits(c[0], c[1], SJIS.BOX_LINES)], [c[2], c[3]],
			"sjis/margin_box wraps for its box and ends an overflow at a whole word: %s" % str(c[0]).left(20))
	_ok(not SJIS.fits("かべ新聞：" + "x".repeat(40) + "。", SJIS.LINE_WIDTH, SJIS.BOX_LINES),
		"sjis/a Latin word wider than the box does not fit")
	_eq([SJIS.elide("Kid Klown no Crazy Chase", func(v: String) -> bool: return v.length() <= 15),
		SJIS.elide("ゼルダの伝説", func(v: String) -> bool: return SJIS.byte_len(v) <= 8)],
		["Kid Klown no...", "ゼルダ\u2026"], "sjis/elide drops whole words (glyphs for Japanese) and adds an ellipsis")
	_eq([SJIS.center_name("Abacus Building"), SJIS.center_name("12345678901234567890"), SJIS.center_name("そろばんビル")],
		["  Abacus Building", "12345678901234567890", "    そろばんビル"], "sjis/center_name centres in the 20-column label")
	var long_title := "Satellaview Picross Special Event Edition Volume Twelve Deluxe"
	var zelda := "Now on air: BS Zelda no Densetsu - Map 2 (English)!"
	_eq([TOWN.fit_desc("Now on air: " + long_title + "!", long_title),
		TOWN.fit_desc(zelda, "BS Zelda no Densetsu - Map 2 (English)")],
		["Now on air: Satellaview Picross Special Event Edition Volume...!", zelda],
		"sjis/fit_desc elides a long title, never mid-word, and keeps a text that fits")
	var used := {}
	var lcis: Array[int] = []
	for i in 5:
		var v := BSX.next_lci(used)
		used[v] = true
		lcis.append(v)
	_eq(lcis, [0x120, 0x125, 0x126, 0x127, 0x128] as Array[int], "bsx/next_lci skips the channel map's 0x0124")
	_eq([BSX.destination(0x20000), BSX.destination(0x80000), BSX.destination(0x80001)], [3, 3, 2],
		"bsx/downloads go to the Memory Pack (3, whole pack 2 above 512 KiB), never PSRAM (1)")


## The fixture's ROMs, made the way Tools/gen/restella_town_golden makes them. {name: bytes}
func _town_roms(fx: Dictionary) -> Dictionary:
	var out := {}
	for name: String in (fx["roms"] as Dictionary).keys():
		var r: Dictionary = fx["roms"][name]
		var b := PackedByteArray()
		b.resize(int(r["size"]))
		var seed := int(r["seed"])
		for i in b.size():
			b[i] = (i * seed + (i >> 8)) & 0xFF
		if bool(r["bs_header"]):
			var h := 0x7FB0
			b[h + 0x20] = 0x03
			b[h + 0x21] = 0
			b[h + 0x22] = 0
			b[h + 0x23] = 0
			b[h + 0x24] = 0
			b[h + 0x25] = 0x80
			b[h + 0x2A] = 0x33
			b[h + 0x2C] = 0x12
			b[h + 0x2E] = 0xED
			b[h + 0x2D] = 0x34
			b[h + 0x2F] = 0xCB
		if bool(r.get("pack_dump", false)):   # a combined Memory Pack dump: programmes in blocks 0,1,2,7 and 3-6
			for hb: Array in [[0xFFB0, 0x87], [0x67FB0, 0x78]]:
				var o: int = hb[0]
				b[o + 0x20] = hb[1]
				b[o + 0x21] = 0
				b[o + 0x22] = 0
				b[o + 0x23] = 0
				b[o + 0x2A] = 0x33
				b[o + 0x2C] = 0x34
				b[o + 0x2D] = 0x12
				b[o + 0x2E] = 0xCB
				b[o + 0x2F] = 0xED
		out[name] = b
	return out


## Byte for byte against the Go exporter: Tests/fixtures/restella_town/town_golden.json is what town.Build +
## bsx.Export wrote for town_fixture.json (Tools/gen/gen_restella_town_golden.sh).
func _town_golden_cases() -> void:
	var fx: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TOWN_FIXTURE))
	var golden: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TOWN_GOLDEN))
	var root := _tmp_dir()
	var roms := _town_roms(fx)
	var hashes := {}
	for name: String in roms.keys():
		_write(root.path_join(name), roms[name])
		hashes["@" + name] = _sha(roms[name])
	var catalog := {}
	for m: Dictionary in fx["catalog"]:
		var text := JSON.stringify(m)
		for k: String in hashes.keys():
			text = text.replace("\"%s\"" % k, "\"%s\"" % hashes[k])
		var md: Dictionary = JSON.parse_string(text)
		catalog[str(md["id"])] = md
	var now := SCHED.parse_ts(str(fx["now"]))
	var resolved := SCHED.resolve(now, [fx["schedule"]], {})
	var local := LOCAL.scan(PackedStringArray([root]))
	var plazas := []
	if fx.get("plaza") is Dictionary:
		plazas = [{"id": "fixture", "start": SCHED.parse_ts(str(fx["plaza"]["start"])), "end": SCHED.parse_ts(str(fx["plaza"]["end"])),
			"xml": FileAccess.get_file_as_bytes(TOWN_FIXTURE.get_base_dir().path_join(str(fx["plaza"]["file"])).simplify_path())}]
	for c: Dictionary in fx["cases"]:
		var name := str(c["name"])
		var case_plazas: Array = plazas if bool(c.get("plaza", false)) else []
		if not str(c.get("plaza_file", "")).is_empty():   # another plaza building for this case (Go harness plaza_file)
			var other: Dictionary = (plazas[0] as Dictionary).duplicate()
			other["xml"] = FileAccess.get_file_as_bytes(TOWN_FIXTURE.get_base_dir().path_join(str(c["plaza_file"])).simplify_path())
			case_plazas = [other]
		var b := TOWN.build({"station": fx["station"], "catalog": catalog, "entries": resolved["entries"],
			"towns": TOWN.town_states(now, [fx["schedule"]], {}), "now": now, "bias": int(fx["bias"]),
			"lang": str(c["lang"]), "variant": str(c["variant"]), "local": local, "system_dir": root,
			"plazas": case_plazas, "climate": str(c.get("climate", ""))})
		b["export_id"] = int(c.get("export_id", 0))   # the revision stage() would set
		var r := BSX.render(b)
		_eq(str(r["error"]), "", "town/%s renders" % name)
		var files: Dictionary = r["files"]
		var want: Dictionary = golden[name]
		var names := PackedStringArray(files.keys())
		names.sort()
		_eq(",".join(names), str(want[":files"]), "town/%s writes the same files as Go" % name)
		var same := true
		var detail := ""
		for f: String in names:
			var data: PackedByteArray = files[f]
			if _sha(data) != str(want.get(f, "")):
				same = false
				detail += " %s" % f
				if want.has(f + ":hex"):
					detail += " got %s want %s" % [data.hex_encode(), want[f + ":hex"]]
		_ok(same, "town/%s every file is byte-exact with the Go exporter" % name, detail)
		var listed := 0
		var at_home: Array[bool] = []
		var zero := 0
		for fo: Dictionary in b["folders"]:
			for f: Dictionary in fo["files"]:
				listed += 1
				at_home.append(bool(f["at_home"]))
				if int(f["program"]) >> 8 == 0:
					zero += 1
		_eq(zero, 0, "town/%s no file carries program number 0, which the BS-X BIOS never lists" % name)
		_eq(listed, 6, "town/%s lists the programmes on air the player owns, not the future, ROM or missing ones (the pack dump's three good selections, not the wrong one)" % name)
		_eq(at_home, [true, true, false, true, true, true] as Array[bool],
			"town/%s a SoundLink game is not bookable at home" % name)
	_rm(root)


## Event people (Go 5c62a9c): Mr. Money and Fisher Take raise their town flag from the schedule but get no dialogue
## folder; the script triggers 44/45 still raise nothing.
func _event_people_cases() -> void:
	var t0 := SCHED.parse_ts("2026-12-24T18:00:00Z")
	var towns := [{"start": "2026-12-24T00:00:00Z", "end": "2026-12-25T00:00:00Z", "fountain": 12, "season": 4,
		"npcs": [6, 46, 57, 44]}]
	var b := TOWN.build({"station": {"slots": [{"id": "main", "name": "Main", "building_id": 2}]}, "catalog": {},
		"entries": [], "towns": towns, "now": t0, "lang": "en", "local": {}, "system_dir": ""})
	_eq(b["town_npc"], [6, 46, 57] as Array[int], "town/event people raise their flag, a script trigger does not")
	var npc_folders: Array[int] = []
	for fo: Dictionary in b["folders"]:
		if int(fo["type"]) == 1:
			npc_folders.append(int(fo["id"]))
	_eq(npc_folders, [6] as Array[int], "town/event people get no dialogue folder: the BIOS runs them itself")


## Event Plaza organiser line (Go 36365df plazaLineFixture/TestPlazaLinePhases): next episode while on air,
## construction in the 2 days before the run, after-run for a day after it; a plaza kept that long after its window.
func _plaza_line_cases() -> void:
	var ts := func(s: String) -> int:
		return SCHED.parse_ts(s)
	var lines := func(en: String, ja: String) -> Dictionary:
		return {"en": en, "ja": ja}
	var first := {"id": "tent", "start": ts.call("2026-12-15T12:00:00Z"), "end": ts.call("2026-12-15T12:20:00Z"),
		"next": ts.call("2026-12-15T18:00:00Z"), "run_start": ts.call("2026-12-15T12:00:00Z"),
		"run_end": ts.call("2026-12-16T00:20:00Z"), "xml": "<x/>".to_utf8_buffer(),
		"message": lines.call("Organiser: next episode {next}.", "かかりいん：つぎは{next}！"),
		"construction": lines.call("Organiser: tent going up, opens {next}.", "かかりいん：テントは{next}から！"),
		"after": lines.call("Organiser: thanks, heroes!", "かかりいん：ありがとう！")}
	var last := first.duplicate()
	last["start"] = ts.call("2026-12-16T00:00:00Z")
	last["end"] = ts.call("2026-12-16T00:20:00Z")
	last["next"] = -1
	last["message"] = {}
	var plazas := [first, last]
	var cases := [
		["2026-12-15T12:05:00Z", "en", 0, "Organiser: next episode Dec 15 18:00."],
		["2026-12-15T12:05:00Z", "ja", 9, "かかりいん：つぎは12/16 03:00！"],
		["2026-12-15T14:00:00Z", "en", 0, ""],
		["2026-12-13T11:59:00Z", "en", 0, ""],
		["2026-12-13T12:00:00Z", "en", 0, "Organiser: tent going up, opens Dec 15 12:00."],
		["2026-12-15T11:59:00Z", "ja", 9, "かかりいん：テントは12/15 21:00から！"],
		["2026-12-16T00:10:00Z", "en", 0, ""],
		["2026-12-16T00:20:00Z", "en", 0, "Organiser: thanks, heroes!"],
		["2026-12-17T00:19:00Z", "ja", 9, "かかりいん：ありがとう！"],
		["2026-12-17T00:20:00Z", "en", 0, ""]]
	var got := []
	var want := []
	for c: Array in cases:
		got.append(PLAZA.line(plazas, ts.call(c[0]), c[1], int(c[2]) * 3600))
		want.append(c[3])
	_eq(got, want, "plaza/organiser line: next episode, nothing between episodes, construction 2 days before, after-run 1 day")
	# Build puts it into the Event Plaza folder; with nothing on air there is no Event Plaza folder at all.
	var station := {"slots": [{"id": "main", "name": "Main", "building_id": 2},
		{"id": "event_plaza", "name": "Event Plaza", "building_id": 15, "greeting": {"en": "Event Plaza greeting"}}]}
	var msgs := []
	for at: String in ["2026-12-15T12:05:00Z", "2026-12-14T12:00:00Z", "2026-12-16T10:00:00Z", "2026-12-20T10:00:00Z"]:
		var b := TOWN.build({"station": station, "catalog": {}, "entries": [], "towns": [], "now": ts.call(at), "lang": "en",
			"local": {}, "system_dir": "", "plazas": plazas})
		var m := ""
		for fo: Dictionary in b["folders"]:
			if int(fo["type"]) == 0 and int(fo["id"]) == 15:
				m = str(fo["message"])
		msgs.append(" ".join(m.replace("\n", " ").split(" ", false)))
	_eq(msgs, ["Organiser: next episode Dec 15 18:00.", "Organiser: tent going up, opens Dec 15 12:00.",
		"Organiser: thanks, heroes!", ""], "plaza/the Event Plaza folder shows the organiser line, none when nothing is on")
	# Go TestEndedPlazaWindowKeptWhileItsAfterRunLineShows: an ended window stays while its after-run line shows.
	var index := {"plazas": [
		{"id": "tent", "start": "2026-12-19T10:00:00Z", "end": "2026-12-19T11:00:00Z", "url": "plaza/tent.xml",
			"reconstructed": true, "run_start": "2026-12-19T10:00:00Z", "run_end": "2026-12-19T11:00:00Z",
			"after": {"en": "Thanks!"}},
		{"id": "tent", "start": "2026-12-18T10:00:00Z", "end": "2026-12-18T11:00:00Z", "url": "plaza/tent.xml",
			"reconstructed": true}]}
	var kept := PLAZA.wanted(index, ts.call("2026-12-20T10:59:00Z"))
	_ok(kept.size() == 1 and str(kept[0]["after"].get("en", "")) == "Thanks!" and int(kept[0]["run_end"]) > 0,
		"plaza/an ended window is kept while its run's after-run line shows", str(kept))
	_eq(PLAZA.wanted(index, ts.call("2026-12-20T11:00:00Z")).size(), 0, "plaza/and dropped a day after the run")


## BIOS text patches (Go biospatch, 5a33c48/4ca2ee7): IPS records applied in memory, only by hash.
func _bios_patch_cases() -> void:
	const BP := preload("res://Scripts/Data/satellaview/restella/restella_bios_patch.gd")
	var base := PackedByteArray([0, 1, 2, 3, 4, 5, 6, 7, 8, 9])
	# PATCH, record @2 "AB", RLE @6 x3 0xEE, EOF, truncate to 9.
	var ips := "PATCH".to_ascii_buffer() + PackedByteArray([0, 0, 2, 0, 2, 0x41, 0x42, 0, 0, 6, 0, 0, 0, 3, 0xEE]) \
		+ "EOF".to_ascii_buffer() + PackedByteArray([0, 0, 9])
	var r: Dictionary = BP.apply_ips(base, ips)
	_eq([r["error"], r["data"]], ["", PackedByteArray([0, 1, 0x41, 0x42, 4, 5, 0xEE, 0xEE, 0xEE])],
		"bios patch/IPS records, RLE records and the truncation size")
	_eq(base, PackedByteArray([0, 1, 2, 3, 4, 5, 6, 7, 8, 9]), "bios patch/the input is never changed in place")
	var past := "PATCH".to_ascii_buffer() + PackedByteArray([0, 0, 9, 0, 2, 1, 1]) + "EOF".to_ascii_buffer()
	_ok(not str(BP.apply_ips(base, past)["error"]).is_empty() and not str(BP.apply_ips(base, "NOPE0000".to_ascii_buffer())["error"]).is_empty(),
		"bios patch/a record past the end and a non-IPS file are refused")
	var good := {"id": "t", "target_sha256": BP.sha256(base), "patch_sha256": BP.sha256(ips), "ips": ips.hex_encode(),
		"result_sha256": BP.sha256(r["data"])}
	var bad_result := good.duplicate()
	bad_result["result_sha256"] = BP.sha256(base)
	var other := PackedByteArray([9, 9, 9])
	_eq([BP.apply_with(base, [good]), BP.apply_with(other, [good])["data"], BP.apply_with(base, [bad_result])["applied"]],
		[{"data": r["data"], "applied": PackedStringArray(["t"])}, other, PackedStringArray()],
		"bios patch/applied only to the BIOS it targets and only when the result hashes as the manifest says")
	# The embedded patch is the Go client's file, byte for byte (its manifest's patch_sha256), and parses as IPS.
	for p: Dictionary in BP.PATCHES:
		var raw := str(p["ips"]).hex_decode()
		_ok(BP.sha256(raw) == str(p["patch_sha256"]) and raw.size() == 141, "bios patch/%s is the manifest's file" % p["id"])
	_eq(BP.boot_bytes(other, true), other, "bios patch/an unknown BIOS boots as it is")


## A BPS number as the format writes it (Go bpsEncNum).
func _bps_enc(n: int) -> PackedByteArray:
	var out := PackedByteArray()
	while true:
		var x := n & 0x7f
		n >>= 7
		if n == 0:
			out.append(x | 0x80)
			return out
		out.append(x)
		n -= 1
	return out


## A BPS from `src` to `tgt` with the commands `body`: header, body, the three CRC-32s (Go makeBPS / bpsWhole).
func _bps_wrap(src: PackedByteArray, tgt: PackedByteArray, body: PackedByteArray) -> PackedByteArray:
	const BP := preload("res://Scripts/Data/satellaview/restella/restella_bios_patch.gd")
	var p := "BPS1".to_ascii_buffer() + _bps_enc(src.size()) + _bps_enc(tgt.size()) + _bps_enc(0) + body
	var tail := PackedByteArray()
	tail.resize(8)
	tail.encode_u32(0, BP.crc32(src))
	tail.encode_u32(4, BP.crc32(tgt))
	p += tail
	var own := PackedByteArray()
	own.resize(4)
	own.encode_u32(0, BP.crc32(p))
	return p + own


## A BPS that keeps `src` and replaces [at, at + repl.size()) with `repl` (Go makeBPS: SourceRead/TargetRead only).
func _make_bps(src: PackedByteArray, at: int, repl: PackedByteArray) -> PackedByteArray:
	var tgt := src.duplicate()
	for k in repl.size():
		tgt[at + k] = repl[k]
	var body := _bps_enc((at - 1) << 2) + _bps_enc((repl.size() - 1) << 2 | 1) + repl \
		+ _bps_enc((src.size() - at - repl.size() - 1) << 2)
	return _bps_wrap(src, tgt, body)


## The BPS applier (Go biospatch.ApplyBPS, f1cb277) and the header checksum fix (FixChecksum), with Go's cases: a
## synthetic 1 MiB "BIOS" (no real BIOS bytes), another source and a damaged patch refused; plus the copy commands
## Go's fixtures never write (SourceCopy both ways, an overlapping TargetCopy).
func _bps_cases() -> void:
	const BP := preload("res://Scripts/Data/satellaview/restella/restella_bios_patch.gd")
	_eq(BP.crc32("123456789".to_ascii_buffer()), 0xCBF43926, "bps/CRC-32 is the IEEE one")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var src := PackedByteArray()
	src.resize(1 << 20)
	for i in src.size():
		src[i] = rng.randi() & 0xFF
	var keep := src.duplicate()
	var bps := _make_bps(src, 0x40000, "Welcome to the town!".to_ascii_buffer())
	var r: Dictionary = BP.apply_bps(src, bps)
	var want := src.duplicate()
	for k in 20:
		want[0x40000 + k] = "Welcome to the town!".to_ascii_buffer()[k]
	_ok(str(r["error"]).is_empty() and r["data"] == want and src == keep,
		"bps/SourceRead + TargetRead give the target, the source is untouched")
	var zeros := PackedByteArray()
	zeros.resize(src.size())
	var damaged := bps.duplicate()
	damaged[10] ^= 1
	_ok(BP.apply_bps(zeros, bps)["error"] == "BPS patch is for another file" and not str(BP.apply_bps(src, damaged)["error"]).is_empty()
		and not str(BP.apply_bps(src, "IPS!".to_ascii_buffer())["error"]).is_empty(),
		"bps/another source, a damaged patch and a non-BPS file are refused")
	# SourceCopy +7 "H", SourceCopy -2 "G", TargetRead "A", TargetCopy 4 from target 2 (overlapping), SourceRead "H".
	var s8 := "ABCDEFGH".to_ascii_buffer()
	var t8 := "HGAAAAAH".to_ascii_buffer()
	var body := _bps_enc(2) + _bps_enc(14) + _bps_enc(2) + _bps_enc(5) + _bps_enc(1) + "A".to_ascii_buffer() \
		+ _bps_enc(3 << 2 | 3) + _bps_enc(4) + _bps_enc(0)
	_eq(BP.apply_bps(s8, _bps_wrap(s8, t8, body)), {"data": t8, "error": ""},
		"bps/SourceCopy both ways and an overlapping TargetCopy")
	var far := _bps_enc(2) + _bps_enc(14) + _bps_enc(3 << 2 | 3) + _bps_enc(8) + _bps_enc(5 << 2)
	_ok(not str(BP.apply_bps(s8, _bps_wrap(s8, t8, far))["error"]).is_empty(), "bps/a TargetCopy beyond the written target is refused")
	var img := PackedByteArray()
	img.resize(1 << 20)
	img.fill(0x5A)
	var fixed: PackedByteArray = BP.fix_checksum(img)
	var sum := ((img.size() - 4) * 0x5A + 0x1FE) & 0xFFFF
	_eq([fixed.decode_u16(0x7FDC), fixed.decode_u16(0x7FDE), img[0x7FDC]], [sum ^ 0xFFFF, sum, 0x5A],
		"bps/the header checksum fix writes the real 16-bit sum and its complement on a copy")


## A stand-in fan translation for a synthetic 1 MiB "Japanese BIOS" (Go fantr_test newFixture; no real BIOS bytes):
## the BPS, the author's ZIP (readme + patch), the expected result and its table row.
func _fan_fixture() -> Dictionary:
	const BP := preload("res://Scripts/Data/satellaview/restella/restella_bios_patch.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var src := PackedByteArray()
	src.resize(1 << 20)
	for i in src.size():
		src[i] = rng.randi() & 0xFF
	var bps := _make_bps(src, 0x40000, "Welcome to the town!".to_ascii_buffer())
	var zpath := _tmp_dir().path_join("archive.zip")
	var zp := ZIPPacker.new()
	zp.open(zpath)
	zp.start_file("readme.txt")
	zp.write_file("by the author".to_ascii_buffer())
	zp.close_file()
	zp.start_file("Patch.bps")
	zp.write_file(bps)
	zp.close_file()
	zp.close()
	var zipped := FileAccess.get_file_as_bytes(zpath)
	var out: PackedByteArray = BP.apply_bps(src, bps)["data"]
	var want: PackedByteArray = BP.fix_checksum(out)
	var t := {"id": "test", "name": "Test translation", "credit": "by Someone", "path": "test dir/Patch.bps",
		"url": "https://example.invalid/p.zip", "archive_sha256": BP.sha256(zipped), "member": "Patch.bps",
		"patch_sha256": BP.sha256(bps), "source_sha256": BP.sha256(src), "output_sha256": BP.sha256(out),
		"checksum_fixed_sha256": BP.sha256(want)}
	return {"src": src, "bps": bps, "zipped": zipped, "want": want, "t": t}


## A fetch serving `files` ({url: bytes}) and counting its calls in hits[0].
func _fake_fetch(files: Dictionary, hits: Array) -> Callable:
	return func(url: String) -> Dictionary:
		hits[0] = int(hits[0]) + 1
		if files.has(url):
			return {"ok": true, "bytes": files[url], "error": ""}
		return {"ok": false, "bytes": PackedByteArray(), "error": "HTTP 404"}


## The English BS-X BIOS from a fan translation (Go f1cb277 / a738e66 / d3d4851 fantr_test, biosboot_test,
## translation_test): the patch fetched from the station's copy or, failing that, the author's archive, every hash
## checked, the result cached by hash; any mismatch boots the original; the setting and the automatic variant.
func _fan_bios_cases() -> void:
	const BP := preload("res://Scripts/Data/satellaview/restella/restella_bios_patch.gd")
	const FP := preload("res://Scripts/Data/satellaview/restella/restella_fan_patch.gd")
	var f := _fan_fixture()
	var t: Dictionary = f["t"]
	var table: Array[Dictionary] = [t]
	var src: PackedByteArray = f["src"]
	var keep := src.duplicate()
	var archive := {"url": t["url"], "archive_sha256": t["archive_sha256"], "member": t["member"]}
	var station_url: String = FP.bios_patch_urls(t)[0]
	_eq(station_url, FP.PATCH_BASE + "test%20dir/Patch.bps", "fan bios/the station's copy is asked for by its path")
	# Station copy missing (404): the author's archive is used, its member kept as the patch.
	var pd := _tmp_dir().path_join("patches")
	var md := _tmp_dir().path_join("made")
	var hits := [0]
	var why: String = FP.fetch_patch(pd, str(t["patch_sha256"]), "bps", [station_url], _fake_fetch({t["url"]: f["zipped"]}, hits), archive)
	var r: Dictionary = FP.translate_bios(src, pd, md, table)
	_ok(why.is_empty() and r["error"] == "" and r["data"] == f["want"] and src == keep and hits[0] == 2,
		"fan bios/patch from the author's archive, BPS then checksum fix, by hash; the source is untouched")
	_ok(FP.has(pd, str(t["patch_sha256"])) and FileAccess.file_exists(md.path_join("bios").path_join(str(t["checksum_fixed_sha256"]) + ".bin")),
		"fan bios/the patch and the translated BIOS are cached by hash")
	hits[0] = 0
	why = FP.fetch_patch(pd, str(t["patch_sha256"]), "bps", [station_url], _fake_fetch({}, hits), archive)
	DirAccess.remove_absolute(pd.path_join(str(t["patch_sha256"]) + ".bps"))
	_ok(why.is_empty() and hits[0] == 0 and FP.translate_bios(src, pd, md, table)["data"] == f["want"],
		"fan bios/a cached patch is not fetched again, a cached translation needs no patch")
	# The station's copy is preferred: the archive is never asked for.
	var pd2 := _tmp_dir().path_join("patches2")
	hits[0] = 0
	why = FP.fetch_patch(pd2, str(t["patch_sha256"]), "bps", [station_url], _fake_fetch({station_url: f["bps"]}, hits), archive)
	_ok(why.is_empty() and hits[0] == 1 and FP.cached(pd2, str(t["patch_sha256"])) == f["bps"],
		"fan bios/the station's copy of the patch is used first")
	# Any mismatch: the original boots (Go TestTranslateFallsBackToTheOriginalOnAnyMismatch).
	var spoils := {"archive hash": "archive_sha256", "patch hash": "patch_sha256", "output hash": "output_sha256",
		"fixed hash": "checksum_fixed_sha256", "member": "member", "network": ""}
	for label: String in spoils.keys():
		var bad := t.duplicate()
		var key: String = spoils[label]
		if key == "member":
			bad[key] = "missing.bps"
		elif not key.is_empty():
			bad[key] = BP.sha256("x".to_ascii_buffer())
		var served := {} if key.is_empty() else {bad["url"]: f["zipped"]}
		var dirs := [_tmp_dir().path_join("p_" + label.replace(" ", "_")), _tmp_dir().path_join("m_" + label.replace(" ", "_"))]
		var bt: Array[Dictionary] = [bad]
		var w: String = FP.fetch_patch(dirs[0], str(bad["patch_sha256"]), "bps", [station_url], _fake_fetch(served, [0]),
			{"url": bad["url"], "archive_sha256": bad["archive_sha256"], "member": bad["member"]})
		var res: Dictionary = FP.translate_bios(src, dirs[0], dirs[1], bt)
		_ok(not (w.is_empty() and str(res["error"]).is_empty()) and res["data"] == src,
			"fan bios/%s wrong: the original BIOS boots" % label)
	_ok(not FP.store(_tmp_dir(), str(t["patch_sha256"]), "bps", "not it".to_ascii_buffer())
		and not FP.store(_tmp_dir(), str(t["patch_sha256"]), "zip", f["bps"]), "fan bios/only bytes that hash as published are kept, as BPS/IPS")
	var other := PackedByteArray()
	other.resize(1 << 20)
	var none: Dictionary = FP.translate_bios(other, pd, md, table)
	_ok(not str(none["error"]).is_empty() and none["translation"].is_empty() and none["data"] == other,
		"fan bios/a BIOS with no known fan translation is not translated")
	# Boot (Go TestBootBIOSFallsBackAndNeverWritesTheUserFile): no patch yet -> the original and a note; off -> silent.
	var empty := _tmp_dir().path_join("nothing")
	var b1: Dictionary = BP.boot(src, true, true, empty, empty, table)
	var b2: Dictionary = BP.boot(src, false, true, empty, empty, table)
	var b3: Dictionary = BP.boot(src, true, true, pd, md, table)
	_ok(b1["data"] == src and str(b1["note"]).contains("Japanese BIOS as it is") and b2["data"] == src
		and str(b2["note"]).is_empty() and b3["data"] == f["want"] and str(b3["note"]).begins_with("English BIOS: Test translation"),
		"fan bios/boot: translated when asked and ready, else the original with a note; off says nothing")
	# The real table chains into the text fixes (Go TestEmbeddedTranslationChainsIntoTheTextFixes).
	_ok(FP.BIOS_TRANSLATIONS.size() == 1 and FP.BIOS_TRANSLATIONS[0]["source_sha256"] == "3ce321496edc5d77038de2034eb3fb354d7724afd0bc7fd0319f3eb5d57b984d"
		and FP.BIOS_TRANSLATIONS[0]["checksum_fixed_sha256"] == BP.PATCHES[0]["target_sha256"],
		"fan bios/the translation's result is the dump the text fixes target")
	_eq(FP.raw_url("https://github.com/XargonWan/reStella-View/blob/main/station/x/a%20b.bps"),
		"https://raw.githubusercontent.com/XargonWan/reStella-View/main/station/x/a%20b.bps", "fan bios/a GitHub blob link is read raw")
	# Setting and automatic variant (Go TestBiosLanguageFollowsTheFanTranslationSetting).
	var jp := {"kind": BIOSM.KIND_JA, "sha256": "3ce321496edc5d77038de2034eb3fb354d7724afd0bc7fd0319f3eb5d57b984d"}
	var jp_other := {"kind": BIOSM.KIND_JA, "sha256": "00"}
	_eq([BIOSM.boot_language(jp, "auto"), BIOSM.boot_language(jp, "on"), BIOSM.boot_language(jp, "off"),
		BIOSM.boot_language(jp_other, "auto"), BIOSM.boot_language({}, "auto")], ["en", "en", "ja", "ja", ""],
		"fan bios/a translatable Japanese BIOS speaks English unless the translation is off")
	_ok(BIOSM.variant_for("auto", "it", BIOSM.boot_language(jp, "auto"))[0] == "world" and BIOSM.translation_on("auto", "world")
		and BIOSM.variant_for("auto", "it", BIOSM.boot_language(jp, "off"))[0] == "jp" and not BIOSM.translation_on("off", "jp")
		and not BIOSM.translation_on("auto", "jp") and BIOSM.translation_on("on", "jp"),
		"fan bios/auto: World and translated; off: Japan untranslated; on: everywhere")
	# The card says it (Go d3d4851 Settings row text): ready and applied, ready for another schedule, not ready.
	var jb := {"sha256": "aa", "kind": BIOSM.KIND_JA}
	_eq([STATUS.english_bios_text(jb, {"bios_translation": {"aa": ""}, "variant": "world"}).begins_with("Your Japanese BS-X boots in English"),
		STATUS.english_bios_text(jb, {"bios_translation": {"aa": ""}, "variant": "jp"}).begins_with("Ready"),
		STATUS.english_bios_text(jb, {"bios_translation": {"aa": ""}, "variant": "jp", "bios_translation_setting": "on"}).begins_with("Your Japanese"),
		STATUS.english_bios_text(jb, {"bios_translation": {"aa": "offline"}, "variant": "world"}),
		STATUS.english_bios_text(jb, {"bios_translation": {}}), STATUS.english_bios_text({}, {"bios_translation": {"aa": ""}})],
		[true, true, true, "Not ready (offline): your Japanese BS-X boots as it is.", "", ""],
		"fan bios/the English BIOS row: boots in English, ready, not ready; none for another BIOS")
	var rows_en: Array = STATUS.panel_rows(jb.merged({"state": STATUS.State.VERIFIED, "name": "BS-X.bin"}), [],
		{"bios_translation": {"aa": ""}, "variant": "world", "tuned": true})
	_eq(rows_en[1][0], "English BIOS", "fan bios/the row sits under the BIOS row")
	var carts: Array = BIOSM.cart_rows({BIOSM.KIND_JA: "/x/BS-X.bin"}, BIOSM.KIND_JA, "BS-X", "put it in /x", true)
	var plain: Array = BIOSM.cart_rows({BIOSM.KIND_JA: "/x/BS-X.bin"}, BIOSM.KIND_JA, "BS-X", "put it in /x")
	_ok(str(carts[1]["missing"]).contains("Not needed for English") and str(carts[2]["missing"]).contains("Not needed for English")
		and not str(plain[1]["missing"]).contains("Not needed"),
		"fan bios/a missing English shell says a translatable Japanese one is enough")


## Translations made from the player's own Japanese dump (Go a028537 patched_test): found through the original when
## the translated ROM is absent, the patch fetched (raw from the manifest's GitHub link) and applied to a copy, kept
## only at the published hash, cached and found again by a later scan; a wrong result or a missing patch leaves the
## programme missing; the status names the titles made from a patch.
func _patched_cases() -> void:
	const BP := preload("res://Scripts/Data/satellaview/restella/restella_bios_patch.gd")
	const FP := preload("res://Scripts/Data/satellaview/restella/restella_fan_patch.gd")
	var dir := _tmp_dir()
	var orig := PackedByteArray()
	orig.resize(4096)
	orig.fill(0x4A)
	var tr_rom := PackedByteArray()
	tr_rom.resize(4096)
	tr_rom.fill(0x45)
	# The original lives inside a ZIP, as in the player's collection.
	DirAccess.make_dir_recursive_absolute(dir.path_join("roms"))
	var zp := ZIPPacker.new()
	zp.open(dir.path_join("roms/orig.zip"))
	zp.start_file("orig.bs")
	zp.write_file(orig)
	zp.close_file()
	zp.close()
	var zip_before := FileAccess.get_file_as_bytes(dir.path_join("roms/orig.zip"))
	var whole := _bps_enc((tr_rom.size() - 1) << 2 | 1) + tr_rom
	var bps := _bps_wrap(orig, tr_rom, whole)
	var url := "https://github.com/XargonWan/reStella-View/blob/main/station/translation-patches/x/T%20(derived).bps"
	var raw := "https://raw.githubusercontent.com/XargonWan/reStella-View/main/station/translation-patches/x/T%20(derived).bps"
	var m := _manifest("tr_t", "T (Japan) (En) [T-En].bs", tr_rom)
	m["patches"] = [{"id": "t_patch", "format": "bps", "sha256": BP.sha256(bps), "url": url,
		"applies_to_sha256": BP.sha256(orig), "result_sha256": BP.sha256(tr_rom)}]
	var catalog := {"tr_t": m}
	var ids := PackedStringArray(["tr_t"])
	var pd := dir.path_join("patches")
	var md := dir.path_join("made")
	var local: Dictionary = LOCAL.scan(PackedStringArray([dir.path_join("roms"), md]))
	_eq(int(STATUS.check_rom(m, local)["state"]), STATUS.State.MISSING, "patched/the translated ROM itself is not there")
	var hits := [0]
	var made: Dictionary = FP.prepare_programmes(ids, catalog, local, pd, md, _fake_fetch({raw: bps}, hits))
	var path: String = FP.made_path(md, BP.sha256(tr_rom), str(m["files"][0]["name"]))
	_eq([made, FileAccess.get_file_as_bytes(path) == tr_rom, hits[0]], [{"tr_t": {"patch": "t_patch", "error": ""}}, true, 1],
		"patched/the patch is fetched raw and the translation made from the original, by hash")
	var r: Dictionary = STATUS.check_rom(m, local)
	_eq([int(r["state"]), str(r["files"][0]["path"]), FileAccess.get_file_as_bytes(dir.path_join("roms/orig.zip")) == zip_before],
		[STATUS.State.VERIFIED, path, true],
		"patched/the programme is verified from the made copy; the player's ZIP is untouched")
	_eq(TOWN.programme_data(m, local, ""), tr_rom, "patched/the town sends the translated ROM")
	# A later scan finds the made copy by itself: nothing fetched or patched again, still named as made.
	var later: Dictionary = LOCAL.scan(PackedStringArray([dir.path_join("roms"), md]))
	hits[0] = 0
	_eq([FP.prepare_programmes(ids, catalog, later, pd, md, _fake_fetch({}, hits)), hits[0]],
		[{"tr_t": {"patch": "t_patch", "error": ""}}, 0], "patched/a translation made earlier is found by the scan, not made again")
	r["patched"] = made["tr_t"]
	_ok(STATUS.pack_note(r).contains("made from your Japanese original with the t_patch patch")
		and str(STATUS.panel_rows({}, [r], {"tuned": true, "has_schedule": true})[2][1]).contains("1 of them made from your Japanese originals"),
		"patched/the card names the title made from a patch")
	# A patch whose result is not the published ROM: refused, nothing kept, still missing (Go TestAPatchWhoseResult...).
	var wrong := PackedByteArray()
	wrong.resize(4096)
	wrong.fill(0x57)
	var bad_bps := _bps_wrap(orig, wrong, _bps_enc((wrong.size() - 1) << 2 | 1) + wrong)
	var mb := m.duplicate(true)
	mb["patches"][0]["sha256"] = BP.sha256(bad_bps)
	var md2 := dir.path_join("made2")
	var l2: Dictionary = LOCAL.scan(PackedStringArray([dir.path_join("roms")]))
	var bad: Dictionary = FP.prepare_programmes(ids, {"tr_t": mb}, l2, dir.path_join("p2"), md2, _fake_fetch({raw: bad_bps}, [0]))
	_ok(str(bad["tr_t"]["error"]) == "the translated ROM has an unexpected hash" and not DirAccess.dir_exists_absolute(md2.path_join(BP.sha256(tr_rom)))
		and int(STATUS.check_rom(mb, l2)["state"]) == STATUS.State.MISSING, "patched/a wrong result is refused and never kept")
	# No patch (offline, never fetched): missing, and the card says it can be made.
	var l3: Dictionary = LOCAL.scan(PackedStringArray([dir.path_join("roms")]))
	var off: Dictionary = FP.prepare_programmes(ids, catalog, l3, dir.path_join("p3"), dir.path_join("m3"), Callable())
	var r3: Dictionary = STATUS.check_rom(m, l3)
	r3["patched"] = off["tr_t"]
	_ok(int(r3["state"]) == STATUS.State.MISSING and str(STATUS.panel_rows({}, [r3], {"tuned": true, "has_schedule": true})[3][1]).contains("can be made from your Japanese original"),
		"patched/without its patch the programme stays missing and the card says it can be made")
	# A status alone (no station refresh), as after RomM brought the original: `patches` lets it fetch the patch,
	# only while tuned.
	var fst := FakeStation.new()
	fst.docs = _station_docs()
	(fst.docs[CACHE.CATALOG] as Dictionary)["items"] = [m]
	(fst.docs["schedules/2026-W51.json"] as Dictionary)["entries"] = [
		_entry("a", T_2026_W51 - 60, T_2026_W51 + 600, "T", {"content_id": "tr_t"})]
	var rp := {"dir": dir.path_join("cache"), "now": T_2026_W51, "bias": 0, "sync": true, "status": false, "tuned": true,
		"rom_dirs": PackedStringArray([dir.path_join("roms")]), "system_dir": dir.path_join("sys"), "romm_files": [],
		"patch_dir": dir.path_join("p5"), "made_dir": dir.path_join("m5")}
	REFRESH.run(rp, fst.fetch)
	var served_hits := [0]
	var served := _fake_fetch({raw: bps}, served_hits)
	rp["sync"] = false
	rp["status"] = true
	_eq([int(REFRESH.run(rp, served)["status"]["summary"]["missing"]), served_hits[0]], [1, 0],
		"patched/a status alone fetches no patch")
	rp["patches"] = true
	rp["tuned"] = false
	_eq([int(REFRESH.run(rp, served)["status"]["summary"]["missing"]), served_hits[0]], [1, 0],
		"patched/untuned: no patch is fetched, even when asked")
	rp["tuned"] = true
	_eq(int(REFRESH.run(rp, served)["status"]["summary"]["missing"]), 0,
		"patched/tuned, asked after a RomM download: the patch comes down and the translation is made")
	# No original: nothing to make, nothing fetched.
	hits[0] = 0
	_eq([FP.prepare_programmes(ids, catalog, {"by_hash": {}, "by_stem": {}}, pd, md, _fake_fetch({raw: bps}, hits)), hits[0]], [{}, 0],
		"patched/without the original nothing is fetched")
	# IPS patches too (several station patches are IPS).
	var ips := "PATCH".to_ascii_buffer() + PackedByteArray([0, 0, 0, 0, 0, 0x10, 0x00, 0x45]) + "EOF".to_ascii_buffer()
	var mi := m.duplicate(true)
	mi["patches"][0]["format"] = "ips"
	mi["patches"][0]["sha256"] = BP.sha256(ips)
	var l4: Dictionary = LOCAL.scan(PackedStringArray([dir.path_join("roms")]))
	var ipsd: Dictionary = FP.prepare_programmes(ids, {"tr_t": mi}, l4, dir.path_join("p4"), dir.path_join("m4"), _fake_fetch({raw: ips}, [0]))
	_eq(str(ipsd["tr_t"]["error"]), "", "patched/an IPS patch is applied the same way")
	_placed_cases(dir, m, tr_rom, md)
	_rm(dir)


## Standalone translations (load_mode rom) are placed in the snes ROM folder for the library, idempotently, never over
## a file of the player's, and withdrawn only when the station drops the patch and the file is still our copy.
func _placed_cases(dir: String, m0: Dictionary, tr_rom: PackedByteArray, md: String) -> void:
	const FP := preload("res://Scripts/Data/satellaview/restella/restella_fan_patch.gd")
	var m := m0.duplicate(true)
	m["load_mode"] = "rom"
	var catalog := {"tr_t": m}
	var ids := PackedStringArray(["tr_t"])
	var gd := dir.path_join("snes")
	var name := str(m["files"][0]["name"])
	var dest: String = FP.placed_path(gd, name)
	var local: Dictionary = LOCAL.scan(PackedStringArray([md]))
	var sha := str(m["files"][0]["sha256"])
	_eq([FP.place_standalone(ids, catalog, local, md, PackedStringArray([gd])), FileAccess.get_file_as_bytes(dest) == tr_rom,
		str(local["by_hash"][sha]["path"])], [{"tr_t": dest}, true, dest],
		"placed/a standalone translation is copied loose into the snes ROM folder and played from there")
	var mtime := FileAccess.get_modified_time(dest)
	var again: Dictionary = LOCAL.scan(PackedStringArray([md]))
	_eq([FP.place_standalone(ids, catalog, again, md, PackedStringArray([gd])), FileAccess.get_modified_time(dest)],
		[{"tr_t": dest}, mtime], "placed/placing again keeps the copy already there")
	var bsx := m.duplicate(true)
	bsx["load_mode"] = "bsx_rom"
	var lb: Dictionary = LOCAL.scan(PackedStringArray([md]))
	_eq(FP.place_standalone(ids, {"tr_t": bsx}, lb, md, PackedStringArray([dir.path_join("snes_b")])), {},
		"placed/a BS-X programme is not placed in the snes folder (the town sends it)")
	# The player's own file at that path: never overwritten, the made copy stays the one played.
	var gd2 := dir.path_join("snes2")
	var dest2: String = FP.placed_path(gd2, name)
	DirAccess.make_dir_recursive_absolute(gd2)
	var mine := "mine".to_ascii_buffer()
	AtomicFile.write_bytes(dest2, mine)
	var l2: Dictionary = LOCAL.scan(PackedStringArray([md]))
	_eq([FP.place_standalone(ids, catalog, l2, md, PackedStringArray([gd2])), FileAccess.get_file_as_bytes(dest2) == mine,
		str(l2["by_hash"][sha]["path"]).begins_with(md)], [{}, true, true],
		"placed/a file of the player's at that path is never overwritten")
	# Withdrawn: the station's catalog no longer publishes the patch -> our copy goes, the player's file stays.
	var other := m.duplicate(true)
	other["patches"] = []
	var l3: Dictionary = LOCAL.scan(PackedStringArray([md]))
	FP.place_standalone(PackedStringArray(), {"tr_t": other}, l3, md, PackedStringArray([gd]))
	_eq([FileAccess.file_exists(dest), FileAccess.file_exists(dest2)],
		[false, true], "placed/a withdrawn translation's copy is removed, the player's file stays")
	# A copy the player replaced afterwards (another hash) is not removed when withdrawn.
	var l4: Dictionary = LOCAL.scan(PackedStringArray([md]))
	FP.place_standalone(ids, catalog, l4, md, PackedStringArray([gd]))
	AtomicFile.write_bytes(dest, mine)
	FP.place_standalone(PackedStringArray(), {"tr_t": other}, l4, md, PackedStringArray([gd]))
	FP.place_standalone(PackedStringArray(), {}, l4, md, PackedStringArray([gd]))
	_eq([FileAccess.get_file_as_bytes(dest) == mine, FP._load_placed(md)], [true, {}],
		"placed/a placed file the player replaced is kept when withdrawn, and forgotten")
	_migrate_cases(dir, catalog, ids, md, name, tr_rom, str(m["files"][0]["sha256"]))


## Copies an older build placed in the snes folder move to the satellaview folder (only ours, per placed.json).
func _migrate_cases(dir: String, catalog: Dictionary, ids: PackedStringArray, md: String, name: String,
		tr_rom: PackedByteArray, sha: String) -> void:
	const FP := preload("res://Scripts/Data/satellaview/restella/restella_fan_patch.gd")
	var old_dir := dir.path_join("mig_snes")
	var sv := dir.path_join("mig_satellaview")
	var old: String = FP.placed_path(old_dir, name)
	var dest: String = FP.placed_path(sv, name)
	var l1: Dictionary = LOCAL.scan(PackedStringArray([md]))
	FP.place_standalone(ids, catalog, l1, md, PackedStringArray([old_dir]))
	var l2: Dictionary = LOCAL.scan(PackedStringArray([md]))
	_eq([FP.place_standalone(ids, catalog, l2, md, PackedStringArray([sv])), FileAccess.file_exists(old),
		FileAccess.get_file_as_bytes(dest) == tr_rom, FP._load_placed(md)], [{"tr_t": dest}, false, true, {dest: sha}],
		"placed/our copy in the snes folder moves to the satellaview folder, and the ledger follows")
	# The player's file at the new path stays; our old copy then stays where it was.
	var sv2 := dir.path_join("mig_satellaview2")
	var mine := "mine".to_ascii_buffer()
	DirAccess.make_dir_recursive_absolute(sv2)
	AtomicFile.write_bytes(FP.placed_path(sv2, name), mine)
	var l3: Dictionary = LOCAL.scan(PackedStringArray([md]))
	FP.place_standalone(ids, catalog, l3, md, PackedStringArray([sv2]))
	_eq([FileAccess.get_file_as_bytes(FP.placed_path(sv2, name)) == mine, FileAccess.file_exists(dest)], [true, true],
		"placed/a player's file at the new path is never overwritten by a move")
	# A file in the old place that is no longer our copy is the player's: never moved, never removed.
	var placed := {old: sha}
	AtomicFile.write_bytes(old, mine)
	_eq([FP.migrate_placed(placed, sv), FileAccess.get_file_as_bytes(old) == mine, placed],
		[PackedStringArray(), true, {}], "placed/a replaced old copy is not ours any more: left alone and forgotten")
	# The station republished the translation (a newer patch, another result, the same ROM name; Go d5c98c1): our
	# old copy is replaced by the new translation in the same pass.
	var tr2 := tr_rom.duplicate()
	tr2[0] = tr2[0] ^ 0xFF
	var sha2 := _sha(tr2)
	_write(FP.made_path(md, sha2, name), tr2)
	var newer: Dictionary = (catalog["tr_t"] as Dictionary).duplicate(true)
	newer["files"][0]["sha256"] = sha2
	newer["patches"][0]["result_sha256"] = sha2
	var l5: Dictionary = LOCAL.scan(PackedStringArray([md]))
	_eq([FP.place_standalone(ids, {"tr_t": newer}, l5, md, PackedStringArray([sv])), FileAccess.get_file_as_bytes(dest) == tr2,
		FP._load_placed(md)], [{"tr_t": dest}, true, {dest: sha2}],
		"placed/a newer station patch: our old copy is replaced by the new translation at once")


## SatellaviewMedia: what a file of the satellaview folder is, from its content (fixtures built here: a stand-in shell
## header, a BS header, an ordinary Super Famicom header; never a real BIOS).
func _media_cases() -> void:
	var shelf := [{"label": "Game A", "k": SVMEDIA.STANDALONE}, {"label": "Pack 1", "k": SVMEDIA.PACK},
		{"label": "BS-X", "k": SVMEDIA.SHELL}, {"label": "Game B", "k": SVMEDIA.STANDALONE}, {"label": "Pack 2", "k": SVMEDIA.PACK}]
	var grouped: Array = SVMEDIA.grouped_rows(shelf, func(r: Dictionary) -> String: return str(r["k"]))
	_eq(grouped.map(func(r: Dictionary) -> String: return str(r["label"])), ["BS-X", "Pack 1", "Pack 2", "Game A", "Game B"],
		"media/shelf: the BS-X first, then the Memory Packs, then the games, each in its own order")
	_eq(grouped.map(func(r: Dictionary) -> String: return str(r["group"])), [SVMEDIA.GROUP_BSX, SVMEDIA.GROUP_BSX,
		SVMEDIA.GROUP_BSX, SVMEDIA.GROUP_GAMES, SVMEDIA.GROUP_GAMES], "media/shelf: two groups, BS-X and packs, then games")
	_eq(str(SVMEDIA.grouped_rows([{"k": "?"}], func(r: Dictionary) -> String: return str(r["k"]))[0]["kind"]),
		SVMEDIA.STANDALONE, "media/shelf: an unknown kind is listed with the games")
	var dir := _tmp_dir()
	SVMEDIA.forget()
	var shell := PackedByteArray()
	shell.resize(0x100000)
	shell.fill(0xFF)
	var title := STATUS.BIOS_TITLE.to_ascii_buffer()
	for i: int in title.size():
		shell[STATUS.BIOS_HEADER_AT + i] = title[i]
	var bs := PackedByteArray()
	bs.resize(0x80000)
	bs.fill(0xFF)
	var h := BsxPack.HEADER
	bs[h + BsxPack.OFF_MAP] = 0x80
	bs[h + BsxPack.OFF_TYPE] = 0x00
	bs[h + BsxPack.OFF_ROM_SIZE] = 0x00
	bs[h + BsxPack.OFF_BANK] = 0x20
	bs[h + BsxPack.OFF_FIXED] = 0x33
	var sfc := PackedByteArray()
	sfc.resize(0x80000)
	var name := "RADICAL DREAMERS     ".to_ascii_buffer()
	for i: int in name.size():
		sfc[0x7FC0 + i] = name[i]
	sfc[0x7FD5] = 0x20
	sfc[0x7FD6] = 0x02
	sfc[0x7FD7] = 0x0A
	sfc[0x7FD8] = 0x03
	sfc[0x7FDA] = 0x33
	var headered := PackedByteArray()
	headered.resize(512)
	headered.append_array(shell)
	var paths := {"shell": "BS-X (Hack).sfc", "shell_copier": "BS-X (Copier).smc", "pack": "Game (BS).sfc",
		"pack_ext": "Game.bs", "standalone": "Radical Dreamers (En).sfc"}
	var data := {"shell": shell, "shell_copier": headered, "pack": bs, "pack_ext": bs, "standalone": sfc}
	var got := {}
	for k: String in paths:
		var p := dir.path_join(str(paths[k]))
		_write(p, data[k])
		got[k] = SVMEDIA.kind_of(p)
	_eq(got, {"shell": SVMEDIA.SHELL, "shell_copier": SVMEDIA.SHELL, "pack": SVMEDIA.PACK, "pack_ext": SVMEDIA.PACK,
		"standalone": SVMEDIA.STANDALONE},
		"media/the BS-X header is the shell (copier header too), a BS header or .bs a pack, any other .sfc standalone")
	var sp := dir.path_join(str(paths["standalone"]))
	_eq([SVMEDIA.spawn_systemid("satellaview", sp), SVMEDIA.spawn_systemid("satellaview", dir.path_join(str(paths["shell"]))),
		SVMEDIA.spawn_systemid("snes", dir.path_join(str(paths["pack"])))], ["snes", "satellaview", "snes"],
		"media/a standalone BS game spawns and boots as a Super Famicom game; the shell and other systems keep theirs")
	_eq(MediaDimensions.cart_size("satellaview", sp), MediaDimensions.cart_size("snes"),
		"media/a standalone BS game is a Super Famicom-sized cartridge")
	_ok(MediaDimensions.cart_size("satellaview", dir.path_join(str(paths["pack"]))) != MediaDimensions.cart_size("snes"),
		"media/a .sfc with a BS header is sized as a Memory Pack")
	# Remembered per path + size + mtime: the same file is read once; another file there is read again.
	DirAccess.remove_absolute(sp)
	_eq(SVMEDIA.kind_of(sp), SVMEDIA.STANDALONE, "media/an absent .sfc is standalone (nothing to read)")
	_write(sp, shell)
	_eq(SVMEDIA.kind_of(sp), SVMEDIA.SHELL, "media/a file replaced under the same name is classified again")
	_rm(dir)


## Idle lines (Go 891cd7e, 6688661): an empty building shows its slot's `idle` line, rotating every 2 hours, saying
## it has no programme now and pointing at up to two titles other buildings air now and where; the greeting when it
## has none. Same fixture as Go idleFixture.
func _idle_cases() -> void:
	var t0 := SCHED.parse_ts("2026-12-21T12:00:00Z")
	var slots := [
		{"id": "robot", "name": "Robot Tower", "building_id": 3, "short": {"en": "Robot Tower", "ja": "ロボットビル"},
			"idle": {"en": ["Robot Tower: no programme now. {on_air}"], "ja": ["ロボットビル：いまは放送なし。{on_air}"]}},
		{"id": "temple", "name": "Bagpotamia Temple", "building_id": 21, "short": {"en": "Temple", "ja": "神殿"}},
		{"id": "stadium", "name": "Stadium", "building_id": 7}]
	var fixture := func(n: int, first: String) -> Array:
		var on := func(slot: String, title: String, source: String) -> Dictionary:
			return {"slot": slot, "title": title, "source": source, "s": t0 - 60, "e": t0 + 3600}
		var later: Dictionary = on.call("stadium", "Later", "")
		later["s"] = t0 + 3600
		later["e"] = t0 + 7200
		var all: Array = [on.call("temple", "Panel de Pon - Event '98", ""), on.call("temple", "Second at temple", ""),
			on.call("stadium", "Interlude", "filler"), on.call("robot", "Own", ""), later, on.call("stadium", "Excitebike", "")]
		var es := all.slice(0, n)
		if not first.is_empty():
			(es[0] as Dictionary)["title"] = first
		return es
	var cases := [
		["en", "", 6, "Robot Tower: no programme now. Try Panel de Pon - Event '98 at the Temple."],
		["en", "Tetris", 6, "Robot Tower: no programme now. Try Tetris at the Temple or Excitebike at the Stadium."],
		["en", "", 0, "Robot Tower: no programme now. Nothing is on air anywhere now."],
		["ja", "", 1, "ロボットビル：いまは放送なし。Panel de Pon - Event '98は神殿で放送中！"],
		["ja", "Tetris", 6, "ロボットビル：いまは放送なし。Tetrisは神殿、ExcitebikeはStadiumで放送中！"],
		["ja", "", 0, "ロボットビル：いまは放送なし。いまはどこも放送していません。"]]
	var got := []
	var want := []
	for c: Array in cases:
		got.append(TOWN.idle_message(slots[0], slots, fixture.call(c[2], c[1]), "robot", t0, c[0]))
		want.append(c[3])
	_eq(got, want, "town/idle says no programme here, then one or two titles and their buildings, or nothing anywhere")
	_eq(TOWN.idle_message(slots[1], slots, fixture.call(6, ""), "robot", t0, "en"), "",
		"town/idle is empty for a slot without lines (the greeting stays)")
	var long := TOWN.idle_message(slots[0], slots, fixture.call(1, "Very ".repeat(20) + "Long"), "robot", t0, "en")
	_ok(long.ends_with("... at the Temple.") and SJIS.fits(long, SJIS.LINE_WIDTH, SJIS.BOX_LINES),
		"town/idle elides a long title but keeps the building", long)
	_eq(TOWN.idle_message(slots[0], slots, fixture.call(1, "Odd {b1} title"), "robot", t0, "en"),
		"Robot Tower: no programme now. Try Odd {b1} title at the Temple.",
		"town/idle fills the pointer in one pass: a title holding {b1} is not replaced again (Go strings.Replacer)")
	var unknown := [{"slot": "nowhere", "title": "Ghost", "s": t0 - 60, "e": t0 + 60}]
	_eq(TOWN.idle_message(slots[0], slots, unknown, "robot", t0, "fr"),
		"Robot Tower: no programme now. Nothing is on air anywhere now.",
		"town/idle skips slots the station does not have, English for a language without pointer texts")


## A window crossing local midnight keeps its real end (Go 54b3488); only a day or more is clipped to 23:59.
func _end_clock_cases() -> void:
	var s0 := SCHED.parse_ts("2026-12-24T22:30:00Z")
	_eq(TOWN.end_clock(s0, s0 + 3600, 3600), [0, 30] as Array[int], "town/a window crossing local midnight ends at its real time")
	_eq(TOWN.end_clock(s0, s0 + 1800, 0), [23, 0] as Array[int], "town/a window within the day ends at its time")
	_eq(TOWN.end_clock(s0, s0 + 86400, 0), [23, 59] as Array[int], "town/a window of a day or more is clipped to 23:59")


## ROM item shops (Go a34b171): open in their JST windows with one souvenir each; Dr. Hiroshi is a person who sells,
## raising his flag in place of the last of five residents and getting no chat folder.
func _shop_cases() -> void:
	var dialogue := {"shop_b8_item": {"en": "Postcard"}, "shop_b8_greeting": {"en": "Hi"}, "shop_p1_item": {"en": "Badge", "ja": "バッジ"},
		"shop_p1_greeting": {"en": "Science!"}, "shop_b20_item": {"en": "Rat"}}
	var at := func(jst: int) -> int:
		return SCHED.parse_ts("2026-12-24T00:00:00Z") + (jst - 9 + 24) % 24 * 3600
	var open_at := func(jst: int, lang: String = "ja") -> Array[String]:
		var keys: Array[String] = []
		for fo: Dictionary in TOWN.shop_folders(dialogue, lang, at.call(jst), 0):
			keys.append(str(fo["name"]))
		return keys
	_eq(open_at.call(7), ["Convenience Center"] as Array[String], "shops/at 7 JST only the Convenience Center is open (no Beach House text)")
	_eq(open_at.call(14), ["Convenience Center", "Dr. Hiroshi"] as Array[String], "shops/Dr. Hiroshi sells 13-18 JST")
	_eq(open_at.call(2), ["Convenience Center", "Sewerage"] as Array[String],
		"shops/the Sewerage opens past midnight (21-3 JST), the Convenience Center around the clock (Go 3172a7b)")
	_eq([open_at.call(4), open_at.call(4, "en")], [["Convenience Center"] as Array[String],
		["Convenience Center", "Sewerage", "Dr. Hiroshi"] as Array[String]],
		"shops/the hours are Japan's only: outside the Japan schedule every shop is always open")
	var fo: Dictionary = TOWN.shop_folders(dialogue, "ja", at.call(14), 4)[1]
	_ok(int(fo["purpose"]) == 1 and int(fo["type"]) == 1 and int(fo["id"]) == 1 and (fo["items"] as Array).size() == 1
		and str(fo["items"][0]["name"]) == "バッジ" and int(fo["items"][0]["price"]) == TOWN.SOUVENIR_PRICE and int(fo["items"][0]["id"]) == 5,
		"shops/a shop folder (purpose 1) sells one souvenir, numbered after the previous items", str(fo))
	var towns := [{"start": "2026-12-24T00:00:00Z", "end": "2026-12-25T00:00:00Z", "fountain": 12, "season": 4, "npcs": [2, 5, 6, 7, 8]}]
	var b := TOWN.build({"station": {"slots": [{"id": "main", "name": "Main", "building_id": 2}], "dialogue": dialogue},
		"catalog": {}, "entries": [], "towns": towns, "now": at.call(14), "lang": "en", "local": {}, "system_dir": ""})
	var raised: Array = b["town_npc"]
	raised.sort()
	_eq(raised, [1, 2, 5, 6, 7], "shops/the shopkeeper replaces the last of five residents in the street")
	var chat: Array[int] = []
	for f: Dictionary in b["folders"]:
		if int(f["type"]) == 1 and int(f["purpose"]) == 0:
			chat.append(int(f["id"]))
	_eq(chat, [2, 5, 6, 7] as Array[int], "shops/the shopkeeper and the replaced resident get no chat folder")
	_eq(str(BSX.render(b)["error"]), "", "shops/the town with its shops renders")


## ReStellaLive (Go livetown, 5e52cb9/d0b8b81): a generation swap into the folder the core reads.
func _live_cases() -> void:
	var root := _tmp_dir()
	var dir := root.path_join("town")
	var rev_path := root.path_join("rev")
	var mk := func(files: Array) -> Dictionary:
		var ch := func(prog: int, lci: int, t: int) -> Dictionary:
			return {"service": 0x0101, "program": prog, "name": "c", "lci": lci, "timeout": 10, "type": t}
		var listed: Array = []
		for f: Array in files:
			var d := PackedByteArray()
			d.resize(0x8000)
			d.fill(int(f[2]))
			listed.append({"service": 0x0103, "program": (listed.size() + 1) << 8, "name": str(f[0]), "lci": int(f[1]),
				"timeout": 10, "type": BSX.TYPE_FILE, "id": listed.size(), "desc": "", "data": d, "autostart": 1, "dest": 3,
				"at_home": true, "streamed": false, "month": 1, "day": 1, "start_h": 0, "start_m": 0, "end_h": 1, "end_m": 0})
		return {"welcome": ch.call(4, 0x120, BSX.TYPE_MESSAGE), "welcome_text": "Hi", "town": ch.call(5, 0x125, BSX.TYPE_TOWN),
			"dir": ch.call(6, 0x126, BSX.TYPE_DIRECTORY), "town_apu": 3, "town_radio": 0, "town_npc": [], "fountain": 1, "season": 1,
			"folders": [{"name": "Main", "message": "", "type": 0, "id": 2, "mugshot": 16, "purpose": 0, "files": listed}], "extra": []}
	var first: Dictionary = mk.call([["A", 0x127, 1], ["B", 0x128, 2]])
	first["export_id"] = 5
	BSX.export(first, dir)
	LIVE.stamp(dir, first)
	_write(rev_path, PackedByteArray([5]))
	var shell := PackedByteArray([1, 2, 3])
	var same: Dictionary = mk.call([["A", 0x127, 1], ["B", 0x128, 2]])
	_ok(not bool(LIVE.swap(same, dir, shell, rev_path)["changed"]), "live/the same broadcast leaves the folder alone")
	# Next: A stays, B is dropped, C takes B's LCI with other data: C must move to a fresh LCI, B's fragments stay.
	var next: Dictionary = mk.call([["A", 0x127, 1], ["C", 0x128, 3]])
	var r := LIVE.swap(next, dir, shell, rev_path)
	_ok(bool(r["changed"]) and str(r["error"]).is_empty() and int(r["revision"]) == 6 and Array(FileAccess.get_file_as_bytes(rev_path)) == [6],
		"live/the next generation carries the next revision", str(r))
	var c_lci := int(next["folders"][0]["files"][1]["lci"])
	_ok(c_lci != 0x128, "live/a programme never reuses an LCI the running generation used for other data")
	_ok(FileAccess.file_exists(dir.path_join("BSX0128-0.bin")) and FileAccess.get_file_as_bytes(dir.path_join("BSX0128-0.bin"))[10] == 2,
		"live/a dropped programme's fragments are carried one generation, so a download under way completes")
	_ok(FileAccess.get_file_as_bytes(dir.path_join(TOWN.CONTENT_NAME)) == shell and int(LIVE.current(dir)["revision"]) == 6
		and not DirAccess.dir_exists_absolute(dir + ".next") and not DirAccess.dir_exists_absolute(dir + ".old"),
		"live/the folder holds the new generation, the shell's copy and no staging")
	var r2 := LIVE.swap(mk.call([["A", 0x127, 1]]), dir, shell, rev_path)
	_ok(bool(r2["changed"]) and not FileAccess.file_exists(dir.path_join("BSX0128-0.bin")),
		"live/carried fragments go at the swap after")
	# A swap that cannot finish (Windows: a file of the folder is open) leaves the running folder as it was.
	var before := DirAccess.get_files_at(dir)
	var gen := LIVE.current(dir)
	_write(dir + ".next", PackedByteArray([0]))   # a FILE where the staging folder goes: the export fails
	var bad := LIVE.swap(mk.call([["Z", 0x127, 9]]), dir, shell, rev_path)
	_ok(not bool(bad["changed"]) and not str(bad["error"]).is_empty() and DirAccess.get_files_at(dir) == before
		and LIVE.current(dir) == gen, "live/a failed swap leaves the running folder exactly as it was", str(bad))
	DirAccess.remove_absolute(dir + ".next")
	# Go c1c0339: the revision is one byte and wraps 255 -> 0; the BIOS takes any different value, so 0 is valid.
	_write(rev_path, PackedByteArray([254]))
	var r255 := LIVE.swap(mk.call([["W", 0x127, 4]]), dir, shell, rev_path)
	var r0 := LIVE.swap(mk.call([["W", 0x127, 5]]), dir, shell, rev_path)
	_ok(int(r255["revision"]) == 255 and bool(r0["changed"]) and int(r0["revision"]) == 0
		and int(LIVE.current(dir)["revision"]) == 0 and Array(FileAccess.get_file_as_bytes(rev_path)) == [0],
		"live/the revision wraps 255 -> 0", "%s %s" % [r255, r0])
	LIVE.remove_tree(root)
	# The card's broadcast row (ReStellaService.card_state).
	_eq([SERVICE.card_state(true, "b", "b", ""), SERVICE.card_state(false, "b", "a", "b"), SERVICE.card_state(true, "", "a", "")],
		[SERVICE.CardState.OFFERED, SERVICE.CardState.OFFERED, SERVICE.CardState.OFFERED],
		"card/the town holds what is on air, or no town runs: the offered row")
	_eq(SERVICE.card_state(true, "b", "a", ""), SERVICE.CardState.UPDATING, "card/a live swap is due: updating")
	_eq(SERVICE.card_state(true, "b", "a", "b"), SERVICE.CardState.FAILED, "card/the swap was tried and the town still holds the old one: failed")


## A Memory Pack dump (Go packdump_test.go, 1cbe3ba): 1 MiB, block i filled with 0x10 + i, a HiROM BS header in
## block 0 allocating blocks 0, 1, 2, 7 (Tamori no Picross 8-13 sharing the pack with another programme).
func _pack_dump() -> PackedByteArray:
	var d := PackedByteArray()
	for i in 8:
		var block := PackedByteArray()
		block.resize(0x20000)
		block.fill(0x10 + i)
		d.append_array(block)
	var h := 0xFFB0
	for k in 4:
		d[h + 0x20 + k] = [0x87, 0, 0, 0][k]
	d[h + 0x2A] = 0x33
	for k in 4:
		d[h + 0x2C + k] = [0x34, 0x12, 0xCB, 0xED][k]
	return d


## The payload a one-file broadcast of `data` sends on LCI 0x123: every fragment past its 10-byte header, in order.
func _one_file_payload(data: PackedByteArray, dest: int) -> Dictionary:
	var ch := func(prog: int, lci: int, t: int) -> Dictionary:
		return {"service": 0x0101, "program": prog, "name": "c", "lci": lci, "timeout": 10, "type": t}
	var f := {"service": 0x0103, "program": 0x0100, "name": "P", "lci": 0x123, "timeout": 10, "type": BSX.TYPE_FILE,
		"id": 0, "desc": "", "data": data, "autostart": 1, "dest": dest, "at_home": true, "streamed": false, "month": 1,
		"day": 1, "start_h": 0, "start_m": 0, "end_h": 1, "end_m": 0}
	var b := {"welcome": ch.call(4, 0x120, BSX.TYPE_MESSAGE), "welcome_text": "Hi", "town": ch.call(5, 0x121, BSX.TYPE_TOWN),
		"dir": ch.call(6, 0x122, BSX.TYPE_DIRECTORY), "town_apu": 3, "town_radio": 0, "town_npc": [], "fountain": 1, "season": 1,
		"folders": [{"name": "F", "message": "m", "type": 0, "id": 2, "mugshot": 16, "purpose": 0, "files": [f]}], "extra": []}
	var r := BSX.render(b)
	var files: Dictionary = r["files"]
	var out := PackedByteArray()
	var n := 0
	while files.has("BSX0123-%d.bin" % n):
		out.append_array((files["BSX0123-%d.bin" % n] as PackedByteArray).slice(10))
		n += 1
	return {"payload": out, "fragments": n, "error": str(r["error"])}


## Go 1cbe3ba: a pack dump's allocated blocks are gathered in pack order before export (Error 09 otherwise); a
## contiguous bitmap, an extracted file's old bitmap and a block outside the file keep the linear read.
func _pack_dump_cases() -> void:
	var r := _one_file_payload(_pack_dump(), BSX.destination(0x100000))
	var data: PackedByteArray = r["payload"]
	_ok(str(r["error"]).is_empty() and int(r["fragments"]) == 16 and data.size() == 0x80000,
		"packdump/the programme's four blocks are sent, 16 fragments", str(r))
	var blocks := []
	for i in 4:
		blocks.append(data[i * 0x20000 + 0x100] if data.size() >= 0x80000 else -1)
	_eq(blocks, [0x10, 0x11, 0x12, 0x17], "packdump/block 3 sent is pack block 7")
	_eq(_sha(data), "568ec7c7d45412a10ed5efa29d1b6a53774845803379792bc84d7a97d90ba6f5",
		"packdump/payload is byte-exact with Go's and Python's exporters")
	var d := _pack_dump()
	_ok(not BSX.program_blocks(d, 0xFFB0).is_empty(), "packdump/a non-contiguous dump is gathered")
	for bm: int in [0x0F, 0xF0]:
		d[0xFFD0] = bm
		_ok(BSX.program_blocks(d, 0xFFB0).is_empty(), "packdump/bitmap 0x%02x keeps the linear read" % bm)
	_ok(BSX.program_blocks(_pack_dump().slice(0, 0x80000), 0xFFB0).is_empty(),
		"packdump/block 7 outside the file keeps the linear read")
	_select_program_cases()


## _pack_dump plus a second programme (Go program_test.go combinedDump, a718561): a LoROM BS header at 0x67FB0
## allocating blocks 3-6 (Bakushow Mondai inside the Tamori no Picross 8-13 dump).
func _combined_dump() -> PackedByteArray:
	var d := _pack_dump()
	var h := 0x67FB0
	for k in 4:
		d[h + 0x20 + k] = [0x78, 0, 0, 0][k]
	d[h + 0x2A] = 0x33
	for k in 4:
		d[h + 0x2C + k] = [0x78, 0x56, 0x87, 0xA9][k]
	return d


## Go a718561: files[].program_header / program_blocks hand the BS-X one programme of a combined dump; a wrong
## selector makes the ROM missing (status and town alike).
func _select_program_cases() -> void:
	var sel := BSX.select_program(_combined_dump(), 0x67FB0, 0)
	var p: PackedByteArray = sel["data"]
	_ok(str(sel["error"]).is_empty() and p.size() == 0x80000, "program/the second programme is 4 blocks", str(sel["error"]))
	var got := []
	for i in 4:
		got.append(p[i * 0x20000 + 0x100] if p.size() >= 0x80000 else -1)
	_eq(got, [0x13, 0x14, 0x15, 0x16], "program/the second programme is blocks 3-6")
	_eq(BSX.find_bs_header(p), 0x7FB0, "program/the selected programme's header is the first one found")
	var r := _one_file_payload(p, BSX.destination(p.size()))
	_eq(_sha(r["payload"]), "11cb6d61016912786c1312386d68ec70fa4627ab47a4cc1f7aebcbdd3c7e7b10",
		"program/its export is byte-exact with Go's and Python's")
	var d := _combined_dump()
	for off: int in [0x7FB0, d.size()]:
		_ok(not str(BSX.select_program(d, off, 0)["error"]).is_empty(), "program/offset 0x%x is refused" % off)
	var w := _combined_dump()
	w[0x67FD0] = 0x70
	_ok(not str(BSX.select_program(w, 0x67FB0, 0)["error"]).is_empty(),
		"program/a header outside its first allocated block is refused")
	_ok(str(BSX.select_program(d, 0xFFB0, 0)["error"]).is_empty(), "program/the first programme is selectable too")
	_ok(not str(BSX.select_program(d.slice(0, 0xC0000), 0x67FB0, 0)["error"]).is_empty(),
		"program/a block beyond the file is refused")
	var all: PackedByteArray = BSX.select_program(_pack_dump(), 0, 0xFF)["data"]
	_ok(all.size() == 0x100000 and all[7 * 0x20000 + 0x100] == 0x17 and all[0xFFD0] == 0xFF,
		"program/program_blocks overrides a stale bitmap and the copy names all its blocks")
	var two: PackedByteArray = BSX.select_program(_pack_dump(), 0, 0x05)["data"]
	_ok(two.size() == 0x40000 and two[0x20100] == 0x12 and two[0xFFD0] == 0x03,
		"program/blocks 0 and 2 give a 2-block copy with bitmap 0x03")
	_ok(not str(BSX.select_program(_pack_dump(), 0, 0x06)["error"]).is_empty(),
		"program/blocks that leave out the header's block are refused")
	# resolve.Check: the dump in a ZIP, selected by the manifest; no selector = the whole dump, as before.
	var root := _tmp_dir()
	var dump := _combined_dump()
	dump[0xFFD0] = 0x07   # Go's twoProgrammeDump: programme A in blocks 0-2
	var zp := ZIPPacker.new()
	zp.open(root.path_join("dump.zip"))
	zp.start_file("dump.sfc")
	zp.write_file(dump)
	zp.close_file()
	zp.close()
	var local := LOCAL.scan(PackedStringArray([root]))
	var sha := LOCAL.digest(dump, HashingContext.HASH_SHA256)
	var m := {"id": "d", "title": "D", "load_mode": "bsx_rom", "files": [{"role": "rom", "name": "dump.sfc", "sha256": sha,
		"source": "user_provided"}]}
	_eq(TOWN.programme_data(m, local, root).size(), 0x100000, "program/no selector sends the whole dump, as before")
	m["files"][0]["program_header"] = 0x67FB0
	var data := TOWN.programme_data(m, local, root)
	_ok(data.size() == 0x80000 and data[0x100] == 0x13 and data[3 * 0x20000 + 0x100] == 0x16,
		"program/the town sends the selected programme alone, from a ZIP")
	_eq(STATUS.state_name(STATUS.check_rom(m, local)["state"]), "Verified", "program/a good selector is verified")
	m["files"][0]["program_header"] = 0x47FB0
	_ok(TOWN.programme_data(m, local, root).is_empty(), "program/a wrong selector sends nothing")
	_eq(STATUS.state_name(STATUS.check_rom(m, local)["state"]), "Missing", "program/a wrong selector makes the ROM missing")
	var hdr_dir := root.path_join("hdr")
	DirAccess.make_dir_recursive_absolute(hdr_dir)
	var headed := PackedByteArray()
	headed.resize(512)
	headed.append_array(dump)
	_write(hdr_dir.path_join("dump.sfc"), headed)
	m["files"][0]["program_header"] = 0x67FB0
	var hd := TOWN.programme_data(m, LOCAL.scan(PackedStringArray([hdr_dir])), root)
	_ok(hd.size() == 0x80000 and hd[0x100] == 0x13,
		"program/the offset counts in the content: a copier header is stripped first")
	LIVE.remove_tree(root)


## Byte for byte against Go's bsx.Export alone, for what station data cannot produce yet (include chains, shop
## items): Tests/fixtures/restella_town/export_golden.json is what Go wrote for export_fixture.json.
func _export_golden_cases() -> void:
	var fx: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(EXPORT_FIXTURE))
	var golden: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(EXPORT_GOLDEN))
	var roms := _town_roms(fx)
	for c: Dictionary in fx["cases"]:
		var name := str(c["name"])
		var r := BSX.render(_go_broadcast(c["broadcast"], roms))
		var want: Dictionary = golden[name]
		_eq(str(r["error"]), str(want.get(":error", "")), "export/%s fails exactly where Go fails" % name)
		var files: Dictionary = r["files"]
		var names := PackedStringArray(files.keys())
		names.sort()
		if not want.has(":error"):
			_eq(",".join(names), str(want[":files"]), "export/%s writes the same files as Go" % name)
		var detail := ""
		for f: String in names:
			if _sha(files[f]) != str(want.get(f, "")):
				detail += " %s" % f
				if want.has(f + ":hex"):
					detail += " got %s want %s" % [(files[f] as PackedByteArray).hex_encode(), want[f + ":hex"]]
		_ok(detail.is_empty() or want.has(":error"), "export/%s every file is byte-exact with the Go exporter" % name, detail)


## The Event Plaza: SatellaWave's own export of three synthetic plazas (Tests/fixtures/restella_plaza, the Go
## client's testdata), byte for byte; what SatellaWave refuses; the index fetched by hash; the town exporting the
## plaza only inside its window.
func _plaza_cases() -> void:
	var re := RegEx.create_from_string("(?s)<eventplaza .*?</eventplaza>")
	for c: String in ["basic", "padded", "still"]:
		var dir := PLAZA_FIXTURES.path_join(c)
		var src := FileAccess.get_file_as_string(dir.path_join("repo.xml"))
		var x := XMLParser.new()
		x.open_buffer(src.to_utf8_buffer())
		var welcome := ""
		var fo := {}
		var in_msg := false
		while x.read() == OK:
			if x.get_node_type() == XMLParser.NODE_ELEMENT:
				in_msg = x.get_node_name() == "message" and welcome.is_empty()
				if x.get_node_name() == "folder" and fo.is_empty():
					fo = {"name": x.get_named_attribute_value_safe("name"), "message": x.get_named_attribute_value_safe("message"),
						"type": 0, "id": int(x.get_named_attribute_value_safe("id")),
						"mugshot": int(x.get_named_attribute_value_safe("mugshot")), "purpose": 0, "files": []}
			elif x.get_node_type() == XMLParser.NODE_TEXT and in_msg:
				welcome = x.get_node_data()
				in_msg = false
		var b := {"welcome": {"service": 0x0101, "program": 0x0004, "name": "Welcome Message", "lci": 0x120, "timeout": 10,
				"type": BSX.TYPE_MESSAGE}, "welcome_text": welcome,
			"town": {"service": 0x0101, "program": 0x0005, "name": "Town Status", "lci": 0x121, "timeout": 10, "type": BSX.TYPE_TOWN},
			"town_apu": 3, "town_radio": 0, "fountain": 0, "season": 0, "town_npc": [],
			"dir": {"service": 0x0101, "program": 0x0006, "name": "Directory", "lci": 0x122, "timeout": 10, "type": BSX.TYPE_DIRECTORY},
			"folders": [fo], "extra": [{"service": 0x0101, "program": 0x0008, "name": "Time Channel [BS-X]", "lci": 0, "timeout": 10, "type": 0},
				{"service": 0x0102, "program": 0x0030, "name": "Time Channel [Game]", "lci": 0, "timeout": 10, "type": 0}],
			"plaza": re.search(src).get_string().to_utf8_buffer()}
		var r := BSX.render(b)
		var files: Dictionary = r["files"]
		var want := {}
		for f: String in DirAccess.get_files_at(dir):
			if f.ends_with(".bin.golden"):
				want[f.trim_suffix(".golden")] = FileAccess.get_file_as_bytes(dir.path_join(f))
		var bad := ""
		for f: String in want.keys():
			if not files.has(f) or files[f] != want[f]:
				bad += " " + f
		_ok(str(r["error"]).is_empty() and files.size() == want.size() and want.size() == 4 and bad.is_empty(),
			"plaza/%s: every file is byte-exact with SatellaWave's own export" % c, "%s%s" % [r["error"], bad])
	var good := FileAccess.get_file_as_bytes(PLAZA_FIXTURES.path_join("plaza.xml"))
	_ok(not PLAZA.encode(good, 0).is_empty(), "plaza/the synthetic plaza encodes")
	var text := good.get_string_from_utf8()
	var refused := 0
	for bad: String in [text.replace("<door>", "<door>2"), text.replace("<map>", "<map>00"),
			"<!DOCTYPE x><eventplaza/>", "<folder/>"]:
		if PLAZA.encode(bad.to_utf8_buffer(), 0).is_empty():
			refused += 1
	_eq(refused, 4, "plaza/a bad door, a bad map, a DOCTYPE and another root are refused, as SatellaWave does")
	_ok(not str(PLAZA.expansion_packet(good, false, 0)["error"]).is_empty(),
		"plaza/a plaza with no folder is refused, like SatellaWave warns")

	# The index, fetched by hash: a matching file is kept, a mismatching one never shown, a path outside plaza/ ignored.
	var now := SCHED.parse_ts("2026-12-19T09:00:00Z")
	var art := "<eventplaza name=\"Fest\"></eventplaza>".to_utf8_buffer()
	var sum := _sha(art)
	var st := FakeStation.new()
	st.docs = _station_docs()
	st.docs["plaza/fest.xml"] = art
	var worse := art.duplicate()
	worse.append(0x20)
	st.docs["plaza/bad.xml"] = worse
	st.docs[PLAZA.INDEX] = {"protocol_version": 1, "plazas": [
		{"id": "fest", "event_id": "e", "title": "E", "start": "2026-12-19T10:00:00Z", "end": "2026-12-19T12:00:00Z",
			"sha256": sum, "url": "plaza/fest.xml", "reconstructed": true},
		{"id": "bad", "event_id": "f", "title": "F", "start": "2026-12-19T12:00:00Z", "end": "2026-12-19T14:00:00Z",
			"sha256": sum, "url": "plaza/bad.xml", "reconstructed": true},
		{"id": "evil", "event_id": "g", "title": "G", "start": "2026-12-19T10:00:00Z", "end": "2026-12-19T14:00:00Z",
			"sha256": sum, "url": "../catalog.json", "reconstructed": true}]}
	var dir := _tmp_dir()
	var r: Dictionary = SYNC.run(dir, now, st.fetch)
	_ok(bool(r["ok"]) and not st.asked.has("../catalog.json"), "plaza/sync fetches the plaza index and never a path outside plaza/", str(st.asked))
	var seen: Array[String] = []
	for at: int in [now, now + 3600, now + 3 * 3600, now + 6 * 3600]:
		var on := PLAZA.on_air(CACHE.plazas(dir, at), at)
		seen.append(str(on.get("id", "")))
		if not on.is_empty() and on["xml"] != art:
			seen.append("wrong bytes")
	_eq(seen, ["", "fest", "", ""] as Array[String],
		"plaza/only inside its window, and a file whose hash does not match is never shown")
	_ok(not FileAccess.file_exists(CACHE.file_for(dir, "plaza/bad.xml")), "plaza/a mismatching download is not kept")
	st.down = true
	r = SYNC.run(dir, now + CACHE.STATIC_EVERY + 1, st.fetch)
	_ok(not PLAZA.on_air(CACHE.plazas(dir, now + 3600), now + 3600).is_empty() and not (r["failed"] as Dictionary).has(PLAZA.INDEX),
		"plaza/offline, the verified copy comes from the cache, and the optional index is no refresh failure")
	var old := FakeStation.new()
	old.docs = _station_docs()
	var dir2 := _tmp_dir()
	r = SYNC.run(dir2, now, old.fetch)
	_ok(bool(r["ok"]) and not bool(r["offline"]) and (r["failed"] as Dictionary).is_empty(),
		"plaza/a station with no plaza index refreshes cleanly", str(r))
	_rm(dir)
	_rm(dir2)

	# The town: the plaza building and its expansion only while its event is on air.
	var t0 := SCHED.parse_ts("2026-12-24T18:00:00Z")
	var station := {"slots": [{"id": "main", "name": "Main", "building_id": 2}, {"id": "event_plaza", "name": "Event Plaza",
		"building_id": 15}]}
	var plazas := [{"id": "fest", "start": t0, "end": t0 + 4 * 3600, "xml": good}]
	var got: Array[bool] = []
	for at: int in [t0 - 60, t0, t0 + 4 * 3600]:
		var b := TOWN.build({"station": station, "catalog": {}, "entries": [], "towns": [], "now": at, "lang": "en",
			"local": {}, "system_dir": "", "plazas": plazas})
		var folder := false
		for fo: Dictionary in b["folders"]:
			folder = folder or (int(fo["type"]) == 0 and int(fo["id"]) == 15)
		var files: Dictionary = BSX.render(b)["files"]
		var dir_bytes: PackedByteArray = files["BSX%04X-0.bin" % int(b["dir"]["lci"])]
		var carried := dir_bytes.hex_encode().contains("reStella Fest".to_ascii_buffer().hex_encode())
		got.append(b.has("plaza") and folder and carried)
		if not b.has("plaza") and (folder or carried):
			got.append(true)
	_eq(got, [false, true, false] as Array[bool], "plaza/the town exports the plaza building only inside its event window")


## A Go bsx.Broadcast as JSON (field names as Go marshals them) turned into ReStellaBsxExport's dictionary, with
## Go's zero values filled in and a Path "@name" replaced by that generated ROM's bytes.
func _go_broadcast(g: Dictionary, roms: Dictionary) -> Dictionary:
	var keys := {"ExportID": "export_id", "WelcomeTx": "welcome_text", "TownFountain": "fountain",
		"TownSeason": "season", "TownApu": "town_apu", "TownRadio": "town_radio"}
	var b := {"export_id": 0, "welcome_text": "", "town_apu": 0, "town_radio": 0, "fountain": 0, "season": 0,
		"folders": [], "extra": []}
	for k: String in g.keys():
		match k:
			"Welcome", "Town", "Dir":
				b[k.to_lower()] = _go_file(g[k], roms)
			"Extra":
				for ch: Dictionary in g[k]:
					b["extra"].append(_go_file(ch, roms))
			"Folders":
				for fo: Dictionary in g[k]:
					var out := {"name": str(fo.get("Name", "")), "message": str(fo.get("Message", "")),
						"type": int(fo.get("Type", 0)), "id": int(fo.get("ID", 0)), "mugshot": int(fo.get("Mugshot", 0)),
						"purpose": int(fo.get("Purpose", 0)), "files": [], "items": []}
					for f: Dictionary in fo.get("Files", []):
						out["files"].append(_go_file(f, roms))
					for it: Dictionary in fo.get("Items", []):
						out["items"].append({"id": int(it.get("ID", 0)), "name": str(it.get("Name", "")),
							"desc": str(it.get("Desc", "")), "usage": str(it.get("Usage", "")),
							"price": int(it.get("Price", 0)), "one_use": bool(it.get("OneUse", false))})
					b["folders"].append(out)
			_:
				b[keys.get(k, k.to_lower())] = g[k]
	return b


## A Go Channel or File (the File embeds the Channel) as ReStellaBsxExport's dictionary.
func _go_file(g: Dictionary, roms: Dictionary) -> Dictionary:
	var f := {"service": int(g.get("Service", 0)), "program": int(g.get("Program", 0)), "name": str(g.get("Name", "")),
		"lci": int(g.get("LCI", 0)), "timeout": int(g.get("Timeout", 0)), "type": int(g.get("Type", 0)),
		"id": int(g.get("ID", 0)), "desc": str(g.get("Desc", "")), "autostart": int(g.get("Autostart", 0)),
		"dest": int(g.get("Dest", 0)), "at_home": bool(g.get("AtHome", false)), "streamed": bool(g.get("Streamed", false)),
		"month": int(g.get("Month", 0)), "day": int(g.get("Day", 0)), "start_h": int(g.get("StartH", 0)),
		"start_m": int(g.get("StartM", 0)), "end_h": int(g.get("EndH", 0)), "end_m": int(g.get("EndM", 0)),
		"includes": []}
	var path := str(g.get("Path", ""))
	f["data"] = roms.get(path.substr(1), PackedByteArray()) if path.begins_with("@") else PackedByteArray()
	for inc: Dictionary in g.get("Includes", []):
		f["includes"].append(_go_file(inc, roms))
	return f


## Six programmes on air at once, one per building (Go ed1dca7 TestNativeBroadcastAcrossBuildings): each building's
## folder lists exactly its own programme, every file id is distinct, and the export renders.
func _six_buildings_cases() -> void:
	var root := _tmp_dir()
	var now := SCHED.parse_ts("2026-12-21T12:00:00Z")
	var slots: Array = []
	var catalog := {}
	var entries: Array[Dictionary] = []
	var buildings: Array[int] = [2, 1, 10, 7, 12, 15]
	for i in buildings.size():
		var name := "slot%d" % buildings[i]
		var rom := PackedByteArray()
		rom.resize(0x40000)
		rom[100] = i + 1
		_write(root.path_join(name + ".sfc"), rom)
		var m := _manifest(name, name, rom)
		m["load_mode"] = "bsx_rom"
		catalog[name] = m
		slots.append({"id": name, "name": name, "building_id": buildings[i], "mugshot": 0})
		entries.append({"id": name, "slot": name, "content_id": name, "title": name, "s": now, "e": now + 3600})
	var b := TOWN.build({"station": {"slots": slots}, "catalog": catalog, "entries": entries, "towns": [], "now": now,
		"bias": 0, "lang": "en", "variant": "world", "local": LOCAL.scan(PackedStringArray([root])), "system_dir": root})
	var right := 0
	var ids := {}
	for fo: Dictionary in b["folders"]:
		if int(fo.get("type", 0)) != 0:
			continue
		var fl: Array = fo["files"]
		if fl.size() == 1 and str(fl[0]["name"]) == "slot%d" % int(fo["id"]):
			right += 1
			ids[int(fl[0]["id"])] = true
	_eq([right, ids.size()], [6, 6], "town/six buildings: each lists its own programme, with distinct file ids")
	_eq(str(BSX.render(b)["error"]), "", "town/six buildings: the broadcast renders")
	# The Event Plaza only while an event is on air (Go 946fc64): before, during, after.
	var plaza := {"station": {"slots": [{"id": TOWN.EVENT_PLAZA, "name": "Event Plaza", "building_id": 15}]},
		"catalog": {"slot2": catalog["slot2"]}, "entries": [{"id": "1", "slot": TOWN.EVENT_PLAZA, "content_id": "slot2",
		"title": "Event", "s": now, "e": now + 3600}], "towns": [], "bias": 0, "lang": "en", "variant": "world",
		"local": LOCAL.scan(PackedStringArray([root])), "system_dir": root}
	var seen: Array[bool] = []
	for at: int in [now - 60, now, now + 3600]:
		plaza["now"] = at
		var has := false
		for fo: Dictionary in TOWN.build(plaza)["folders"]:
			has = has or (int(fo.get("type", 0)) == 0 and int(fo["id"]) == 15)
		seen.append(has)
	_eq(seen, [false, true, false] as Array[bool], "town/plaza: advertised only while its event is on air")
	_rm(root)
	# Residents speak the station's lines and script ids raise no flag (Go ae26b63).
	var at := SCHED.parse_ts("2026-12-21T12:00:00Z")
	var rb := TOWN.build({"station": {"slots": [{"id": "main", "name": "Main", "building_id": 2}], "dialogue": {
		"npc_40_1": {"en": "cat one", "ja": "ねこ一"}, "npc_40_2": {"en": "cat two", "ja": "ねこ二"}}},
		"catalog": {}, "entries": [], "towns": [{"start": "2026-12-21T12:00:00Z", "end": "2026-12-21T14:00:00Z",
		"fountain": 0, "season": 0, "npcs": [40, 44, 33]}], "now": at, "bias": 0, "lang": "en", "variant": "jp", "local": {},
		"system_dir": ""})
	_eq(rb["town_npc"], [40, 33] as Array[int], "town/residents: a script trigger (44) raises no flag")
	var msgs := {}
	for fo: Dictionary in rb["folders"]:
		if int(fo["type"]) == 1:
			msgs[int(fo["id"])] = str(fo["message"])
	_eq(msgs, {40: "\u3000" + ["ねこ一", "ねこ二"][floori(float(at) / 7200) % 2], 33: "\u3000こんにちは！"},
		"town/residents: the station's lines rotate, a resident with none says hello")


func _town_cases() -> void:
	# Town state: the default when none is scheduled, and the fallback's states mapped onto the current loop.
	var dec := SCHED.parse_ts("2026-12-24T22:30:00Z")
	_eq(TOWN.current_town([], dec), {"fountain": 12, "season": TOWN.SEASON_WINTER, "npcs": [1, 6] as Array[int]},
		"town/no scheduled state: this month's fountain, winter, Dr. Hiroshi and Otakuman")
	# Seasons (Go c0d7294): winter is Dec-Feb, chosen on the client from the climate, whatever the schedule says.
	var winter_on := {12: 4, 1: 4, 2: 4, 3: 1, 5: 1, 6: 2, 8: 2, 9: 3, 11: 3}
	var got_n := {}
	for m: int in winter_on.keys():
		got_n[m] = TOWN.season_for(m, TOWN.CLIMATE_NORTHERN)
	_eq(got_n, winter_on, "town/seasons: northern winter is December to February (the old rule gave December spring)")
	_eq([TOWN.season_for(12, TOWN.CLIMATE_SOUTHERN), TOWN.season_for(7, TOWN.CLIMATE_SOUTHERN)], [2, 4],
		"town/seasons: southern December is summer, July winter")
	var tropical_cold := 0
	for m in range(1, 13):
		if [3, 4].has(TOWN.season_for(m, TOWN.CLIMATE_TROPICAL)):
			tropical_cold += 1
	_eq(tropical_cold, 0, "town/seasons: tropical is never autumn or winter")
	var climates := []
	for c: Array in [["auto", "world", "Australia/Sydney"], ["auto", "world", "America/Argentina/Buenos_Aires"],
			["auto", "world", "Pacific/Honolulu"], ["auto", "world", "Asia/Singapore"], ["auto", "world", "Europe/Rome"],
			["auto", "world", ""], ["southern", "world", "Europe/Rome"], ["southern", "jp", "Australia/Sydney"],
			["auto", "", "Australia/Perth"]]:
		climates.append(TOWN.resolve_climate(c[0], c[1], c[2]))
	_eq(climates, ["southern", "southern", "tropical", "tropical", "northern", "northern", "southern", "northern",
		"southern"], "town/seasons: the climate from the zone, an explicit setting wins, Japan keeps Japan's seasons")
	var dec22 := SCHED.parse_ts("2026-12-22T03:00:00Z")
	var scheduled := [{"start": "2026-12-22T02:00:00Z", "end": "2026-12-22T04:00:00Z", "fountain": 12, "season": 1, "npcs": []}]
	_eq([TOWN.current_town(scheduled, dec22, "northern", "jp")["season"], TOWN.current_town([], dec22, "northern", "jp")["season"],
		TOWN.current_town(scheduled, dec22, "southern", "world")["season"]], [4, 4, 2],
		"town/seasons: 22 December is winter in Japan whatever the schedule says (fallback too), summer in the south")
	var feb28 := SCHED.parse_ts("2026-02-28T20:00:00Z")   # 1 March in Japan, still February at UTC-1
	_eq([TOWN.current_town([], feb28, "northern", "jp")["season"], TOWN.current_town([], feb28, "northern", "world", -60)["season"]],
		[1, 4], "town/seasons: Japan counts the JST month, the others the local month")
	var fb_season := TOWN.town_states(dec, [], {"protocol_version": 1, "start": "2026-01-05T00:00:00Z", "entries": [],
		"town": [{"start": "2026-01-05T00:00:00Z", "end": "2026-01-12T00:00:00Z", "fountain": 1, "npcs": []}]})
	_ok(not (fb_season[0] as Dictionary).has("season"), "town/seasons: the fallback loop no longer sets a season")
	var fb := {"protocol_version": 1, "start": "2026-01-05T00:00:00Z", "entries": [],
		"town": [{"start": "2026-01-05T00:00:00Z", "end": "2026-01-12T00:00:00Z", "fountain": 1, "season": 1, "npcs": [18]}]}
	var states := TOWN.town_states(dec, [], fb)
	_eq(states.size(), 2, "town/the fallback's states are mapped onto this loop and the next")
	var cur := TOWN.current_town(states, dec)
	_eq(cur["npcs"], [18] as Array[int], "town/the mapped fallback state is the one on now")
	_eq(cur["fountain"], 12, "town/a mapped state's fountain follows the month it lands in")
	var week := {"protocol_version": 1, "entries": [_entry("a", dec - 60, dec + 60, "X")],
		"town": [{"start": "2026-12-24T00:00:00Z", "end": "2026-12-25T00:00:00Z", "fountain": 3, "season": 2, "npcs": [7]}]}
	_eq(TOWN.current_town(TOWN.town_states(dec, [week], fb), dec)["npcs"], [7] as Array[int],
		"town/a week still on air wins over the fallback")
	_eq(TOWN.festive_line("Hi", 1, SCHED.parse_ts("2026-12-12T16:00:00Z"), false), "Hi", "town/no greeting on an ordinary day")
	_ok(TOWN.festive_line("Hi", 32, SCHED.parse_ts("2026-12-12T16:00:00Z"), false).begins_with("Today is Saint Lucy's Day"),
		"town/Saint Lucy's Day starts at midnight Japan time")
	_eq(TOWN.festive_line("ワン！", 39, dec, true), "ワン！", "town/the animals never greet")

	# Staging a boot: the cache read offline, the broadcast beside a copy of the shell, nothing stale left over.
	var root := _tmp_dir()
	var cache := root.path_join("cache")
	var roms := root.path_join("roms")
	var rom := _rom(51, 0x20000)
	_write(roms.path_join("Prog.bs"), rom)
	var now := int(Time.get_unix_time_from_system())
	var wk := SCHED.iso_week_id(now)
	CACHE.store(cache, CACHE.STATION, JSON.stringify({"name": "s", "slots": [{"id": "a", "name": "Plaza",
		"building_id": 2, "mugshot": 16}], "dialogue": {}}).to_utf8_buffer())
	CACHE.store(cache, CACHE.CATALOG, JSON.stringify({"items": [_manifest("c_prog", "Prog.bs", rom)]}).to_utf8_buffer())
	CACHE.store(cache, CACHE.week_rel(wk), JSON.stringify({"protocol_version": 1, "entries": [
		_entry("a", now - 60, now + 600, "Prog")]}).to_utf8_buffer())
	var shell := PackedByteArray()
	shell.resize(STATUS.BIOS_SIZE)
	var title := STATUS.BIOS_TITLE.to_ascii_buffer()
	for i in title.size():
		shell[STATUS.BIOS_HEADER_AT + i] = title[i]
	var shell_path := root.path_join("system/BS-X.bin")
	_write(shell_path, shell)
	var out := root.path_join("town")
	_write(out.path_join("BSX0999-0.bin"), PackedByteArray([1]))
	var p := {"dir": cache, "now": now, "bias": 0, "lang": "en", "setting": "auto",
		"rom_dirs": PackedStringArray([roms]), "memo_path": "", "system_dir": root.path_join("system"),
		"shell": shell_path, "out_dir": out}
	var r := TOWN.stage(p)
	_eq(str(r["error"]), "", "town/stage builds the broadcast from the cache")
	_eq(str(r["content"]), out.path_join(TOWN.CONTENT_NAME), "town/the core is handed the shell's copy beside the broadcast")
	_eq(FileAccess.get_file_as_bytes(out.path_join(TOWN.CONTENT_NAME)), shell, "town/the copy is the shell, byte for byte")
	_eq(int(r["listed"]), 1, "town/the programme on air the player owns is listed")
	_ok(FileAccess.file_exists(out.path_join(BSX.MAP_FILE)), "town/the channel map is written")
	_ok(not FileAccess.file_exists(out.path_join("BSX0999-0.bin")), "town/a previous broadcast's file is removed")
	_ok(FileAccess.file_exists(shell_path), "town/the shell itself is left where it was")
	# The rolling revision (Go f87ff6b): kept in the cache dir, advanced by every preparation, in the directory's
	# first byte and the town status' bytes 1-2 (offsets 10, 11, 12 of their channel files).
	var rev_file := cache.path_join(TOWN.REVISION_FILE)
	_eq([int(r["revision"]), Array(FileAccess.get_file_as_bytes(rev_file))], [1, [1]], "town/revision: the first preparation is 1, stored")
	_write(rev_file, PackedByteArray([199]))
	var r2 := TOWN.stage(p)
	_eq(int(r2["revision"]), 200, "town/revision: each preparation advances the stored one")
	var dir_rev := 0
	var town_rev := 0
	for fn: String in DirAccess.get_files_at(out):
		var chan := FileAccess.get_file_as_bytes(out.path_join(fn))
		if fn.begins_with("BSX") and chan.size() > 12:
			dir_rev += 1 if chan[10] == 200 else 0
			town_rev += 1 if chan[11] == 200 and chan[12] == 200 else 0
	_ok(dir_rev >= 1 and town_rev >= 1, "town/revision: the directory and the town status carry it", "%d %d" % [dir_rev, town_rev])
	_write(rev_file, PackedByteArray([255]))
	_eq(int(TOWN.stage(p)["revision"]), 0, "town/revision: wraps at one byte, as Go's")
	# The broadcast identity across boundaries and variants (Go 650ca95 TestBroadcastKey).
	var kb := [{"slot": "main", "content_id": "first", "s": 1000, "e": 4600},
		{"slot": "main", "content_id": "second", "s": 4600, "e": 8200}]
	var main := PackedStringArray(["main"])
	var k1 := TOWN.broadcast_key("world", main, kb, 1000)
	_eq(TOWN.broadcast_key("world", main, kb, 4599), k1, "town/key: unchanged until the programme ends")
	var k2 := TOWN.broadcast_key("world", main, kb, 4600)
	_ok(k2 != k1, "town/key: changes at the schedule boundary")
	_ok(TOWN.broadcast_key("jp", main, kb, 4600) != k2, "town/key: changes with the variant")
	_ok(TOWN.broadcast_key("world", main, kb, 8200) != k2, "town/key: an expired programme is not on air")
	var pack := root.path_join("pack.bs")
	_write(pack, rom)
	p["shell"] = pack
	_eq(str(TOWN.stage(p)["content"]), "", "town/a memory pack booted alone is not a shell: no broadcast")
	# Offline from the start: an empty cache still gives the town (welcome, residents), no programme.
	p["shell"] = shell_path
	p["dir"] = root.path_join("empty_cache")
	var bare := TOWN.stage(p)
	_eq([str(bare["error"]), int(bare["listed"])], ["", 0], "town/nothing cached: the town still broadcasts, with no programme")

	# The service: no Satellaview tuned, no broadcast (the shell boots as it is).
	var svc := SERVICE.new()
	svc.autostart_timer = false
	svc.cache_dir = cache
	svc.town_dir_override = root.path_join("svc_town")
	_eq(svc.stage_town(shell_path), "", "town/service: nothing staged with no Satellaview tuned")
	_ok(not DirAccess.dir_exists_absolute(root.path_join("svc_town")), "town/service: nothing written either")
	var pair := PackedStringArray([shell_path, pack])
	_eq(svc.broadcast_paths("bsx", pair), pair, "town/pack: untuned, the subsystem pairing is handed over as it was")
	# A Memory Pack in the bay: the bsx subsystem's first path (the shell) becomes the staged copy, the pack stays put.
	var staged_to := func(_shell: String) -> String: return "/t/BS-X Town.sfc"
	_eq(SERVICE.with_broadcast("bsx", pair, staged_to), PackedStringArray(["/t/BS-X Town.sfc", pack]),
		"town/pack: the shell, first, is swapped for its copy beside the broadcast; the pack is the same path")
	_eq(SERVICE.with_broadcast("sufami", pair, staged_to), pair, "town/pack: another pairing is never staged")
	_eq(SERVICE.with_broadcast("bsx", pair, func(_s: String) -> String: return ""), pair,
		"town/pack: a failed export boots the pairing unchanged")
	var unit := Node.new()
	svc.rom_dirs_override = PackedStringArray([roms])
	svc.memo_path = root.path_join("memo.json")
	svc.language_override = "en"
	svc.set_tuned(unit, true)
	var pack_before := FileAccess.get_file_as_bytes(pack)
	var tuned_pair := svc.broadcast_paths("bsx", pair)
	_eq(tuned_pair, PackedStringArray([root.path_join("svc_town").path_join(TOWN.CONTENT_NAME), pack]),
		"town/pack: tuned, the shell is booted from the broadcast's folder and the pack from where it is")
	_ok(FileAccess.file_exists(root.path_join("svc_town").path_join(BSX.MAP_FILE)),
		"town/pack: the broadcast is written beside the shell's copy for the subsystem boot")
	_eq(FileAccess.get_file_as_bytes(pack), pack_before, "town/pack: the pack itself is not touched")
	# The card's broadcast row (Go 037be07/6d80606): what was offered, then the warning once the schedule moved on.
	var offered := svc.offered_info(now)
	_ok(offered.size() == 2 and str(offered[0][1]).begins_with("Offered at"), "town/card: the prepared broadcast is on the card", str(offered))
	_eq(str(offered[1][0]) if offered.size() == 2 else "", "Plaza", "town/card: each file under the building it was exported in")
	_ok(offered.size() == 2 and str(offered[1][1]).begins_with("Prog to "), "town/card: with its title and end", str(offered))
	_ok(svc.options_info().has(offered[0]), "town/card: among the Satellaview card's rows")
	var kept_offer: Dictionary = svc._offered
	svc._offered = kept_offer.merged({"listed": 0, "offered": []}, true)
	_ok(str(svc.offered_info(now)[0][1]).begins_with("No native programmes exported at"),
		"town/card: a town that lists nothing says so, not as if the BS-X had not started")
	svc._offered = kept_offer
	_ok(str(svc.offered_info(now + 700)[0][1]).begins_with("Offered at"),
		"town/card: no console runs the town, so the next power-on restages it: no warning")
	_ok(not FileAccess.file_exists(root.path_join("svc_town").path_join(pack.get_file())), "town/pack: the pack is not copied")
	# Live update (Go 8dbe1e9): the running town's broadcast follows the schedule, only while its console runs.
	var live_dir := root.path_join("svc_town")
	var gen0 := LIVE.current(live_dir)
	_eq(int(gen0.get("revision", -1)), int(svc._offered["revision"]), "live/stage stamps the folder's generation")
	_ok(not svc.check_live(now + 700), "live/no console known to run the town: nothing is swapped")
	var host := FakeHost.new()
	svc.town_running_on(host)
	_ok(not svc.check_live(now), "live/the schedule has not moved on: nothing is swapped")
	host.is_powered_on = false
	_ok(not svc.check_live(now + 700), "live/the console was switched off: nothing is swapped")
	host.is_powered_on = true
	_eq(str(svc.offered_info(now + 700)[0][1]), "Updating to the programmes on air now.",
		"town/card: the schedule moved on while the town runs: the live swap is due, not a change to act on")
	_write(live_dir + ".next", PackedByteArray([0]))   # a FILE where the staging folder goes: the swap fails
	_ok(not svc.check_live(now + 700), "live/a swap that cannot finish replaces nothing")
	_ok(str(svc.offered_info(now + 700)[0][1]).begins_with("Live update failed. Save your game"),
		"town/card: only a running town that could not be updated warns")
	DirAccess.remove_absolute(live_dir + ".next")
	svc._live_tried = ""   # a failure is not retried for the same broadcast; the suite clears it to go on
	_ok(svc.check_live(now + 700), "live/the programme ended while the town runs: the broadcast is replaced")
	var gen1 := LIVE.current(live_dir)
	var dir_file := ""
	for fn: String in DirAccess.get_files_at(live_dir):
		if FileAccess.get_file_as_bytes(live_dir.path_join(fn)).size() > 10 and fn.begins_with("BSX") and fn != BSX.MAP_FILE:
			dir_file = fn
	_ok(int(gen1["revision"]) != int(gen0["revision"]) and int(svc._offered["revision"]) == int(gen1["revision"])
		and int(svc._offered["listed"]) == 0 and FileAccess.file_exists(live_dir.path_join(TOWN.CONTENT_NAME))
		and not DirAccess.dir_exists_absolute(live_dir + ".next"),
		"live/a new revision in the same folder, with the shell's copy, the card following it, no staging left", str(gen1))
	_ok(not svc.check_live(now + 760), "live/the same broadcast is not swapped again")
	_ok(str(svc.offered_info(now + 760)[0][1]).begins_with("No native programmes exported at"),
		"live/the live swap delivered: the card shows the new generation, no warning")
	# Untuning stops the service's timer, which a service outside the tree has not made: the unit just goes.
	unit.free()
	svc.free()
	_rm(root)


# ---- trusted clock (reStella View client/internal/clock) ----

func _clock_cases() -> void:
	var wall := [1797709200.0]
	var w := func() -> float: return wall[0]
	ReStellaClock.reset_for_tests(w)
	var i := ReStellaClock.info()
	_eq(int(i["source"]), ReStellaClock.Source.LOCAL, "clock/starts on the local clock")
	_eq(ReStellaClock.now(), 1797709200, "clock/local: now is the wall clock")
	_eq(ReStellaClock.status_text(), "local (offline)", "clock/local status")
	# offset = server - midpoint: sent 100, recv 102 (rtt 2), server 161 -> +60.
	var o := ReStellaClock.offset_from(161.0, 100.0, 102.0)
	_eq(o, [60.0, 2.0], "clock/offset is RTT/2 corrected")
	_eq(ReStellaClock.parse_http_date("Sat, 19 Dec 2026 19:40:00 GMT"), 1797709200.0, "clock/HTTP Date parsed")
	_eq(ReStellaClock.parse_http_date("garbage"), -1.0, "clock/bad Date refused")
	# A Date 3 minutes ahead of the wall clock: network time wins, and the status warns.
	_ok(ReStellaClock.observe_headers({"date": "Sat, 19 Dec 2026 19:43:00 GMT"}, wall[0], wall[0]),
		"clock/a Date header sets the offset")
	i = ReStellaClock.info()
	_eq(int(i["source"]), ReStellaClock.Source.NETWORK, "clock/source is network")
	_ok(absf(float(i["offset"]) - 180.5) < 0.2, "clock/offset +180.5s (Date + 0.5s)")
	_ok(absi(ReStellaClock.now() - (1797709200 + 180)) <= 1, "clock/now follows the network")
	_ok(ReStellaClock.status_text().begins_with("network (offset +3min)"), "clock/network status")
	_ok(ReStellaClock.status_text().contains("your system clock is off"), "clock/warns past 2 minutes")
	# The system clock moved mid-session: now is anchored on the monotonic clock and does not move.
	wall[0] += 86400.0
	_ok(absi(ReStellaClock.now() - (1797709200 + 180)) <= 1, "clock/a system clock change moves nothing")
	wall[0] -= 86400.0
	# A noisier sample soon after does not replace the better one.
	_ok(not ReStellaClock.observe(wall[0] + 999.0, wall[0], wall[0] + 5.0), "clock/a noisier sample is dropped")
	_ok(not ReStellaClock.observe(wall[0], wall[0], wall[0] + 60.0), "clock/a sample past the max RTT is dropped")
	# Persisted offset: an offline start uses it (source cached), and no warning for a small one.
	var dir := _tmp_dir()
	var path := dir.path_join("clock.json")
	ReStellaClock.reset_for_tests(w)
	ReStellaClock.use_persisted(path)
	ReStellaClock.observe(wall[0] + 30.0, wall[0], wall[0])
	_ok(FileAccess.file_exists(path), "clock/the network offset is persisted")
	ReStellaClock.reset_for_tests(w)
	ReStellaClock.use_persisted(path)
	i = ReStellaClock.info()
	_eq(int(i["source"]), ReStellaClock.Source.CACHED, "clock/offline start uses the last offset")
	_eq(ReStellaClock.now(), 1797709230, "clock/cached: wall + the last offset")
	_eq(ReStellaClock.status_text(), "last network offset (+30s, offline)", "clock/cached status, no warning")
	_ok(ReStellaClock.stale(), "clock/cached is stale: a sync is due")
	# Test override: fixed time, network samples ignored.
	ReStellaClock.set_fixed(1000.0)
	_ok(absi(ReStellaClock.now() - 1000) <= 1, "clock/fixed test time")
	_ok(not ReStellaClock.observe(wall[0], wall[0], wall[0]), "clock/fixed ignores the network")
	_ok(not ReStellaClock.stale(), "clock/fixed never syncs")
	_eq(ReStellaClock.parse_override("2026-12-19T19:40"), 1797709200.0, "clock/override without seconds")
	_eq(ReStellaClock.parse_override("2026-12-19T20:40:00+01:00"), 1797709200.0, "clock/override with a zone")
	# SNTP transmit timestamp.
	var pkt := PackedByteArray()
	pkt.resize(48)
	pkt[0] = 0x24
	pkt[1] = 2
	var ntp := 1797709200 + ReStellaClock.NTP_EPOCH
	for k in 4:
		pkt[40 + k] = (ntp >> (24 - 8 * k)) & 0xFF
	pkt[44] = 0x80
	_eq(ReStellaClock.parse_sntp(pkt), 1797709200.5, "clock/SNTP reply parsed")
	pkt[1] = 0
	_eq(ReStellaClock.parse_sntp(pkt), -1.0, "clock/SNTP kiss-o'-death refused")
	# The core's TZ: east +1h with a +65s offset -> UTC = local - 3665 s.
	_eq(ReStellaClock.core_tz_for(3665.0), "RSV-01:01:05", "clock/core TZ east of UTC")
	_eq(ReStellaClock.core_tz_for(-18000.0), "RSV+05:00:00", "clock/core TZ west of UTC")
	_eq(ReStellaClock.core_tz_for(90000.0), "", "clock/core TZ past a day refused")
	_eq(ReStellaClock.format_offset(-7.0), "-7s", "clock/offset format s")
	_eq(ReStellaClock.format_offset(3.0 * 86400.0), "+3d", "clock/offset format d")
	_rm(dir)
	ReStellaClock.reset_for_tests()
