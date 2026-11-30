## Activity self-tests — the record of background jobs and notes (ActivityLog)
## that the tiles, the Activity page, its button and the status line all read.
## Headless; each case builds its own record, never the autoload's.
##
##     "$godot" --headless --path RetroXR res://Tests/activity_tests.tscn
##
## Groups:
##   job/      a job's states: queued, running, done, failed, cancelled; what is kept
##   update/   progress is said to the percent, never more often
##   summary/  the counts, the overall progress and the one line of it
##   fold/     several of a kind are one row past ActivityLog.FOLD_PAST
##   history/  the cap, clearing, dismissing, seen and unseen failures
##   press/    cancel and retry reach whoever started the job
##   note/     a line with no job: its tone's time, keyed replacement, expiry
##   line/     the menu's status line (MenuStatusLine): what it says of all that
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 50

var _heard: Array = []


func _ready() -> void:
	suite_tag = "activity"
	get_tree().create_timer(60.0).timeout.connect(func() -> void:
		print("[activity] TIMED OUT")
		get_tree().quit(1))
	_jobs()
	_updates()
	_summary()
	_fold()
	_history()
	_press()
	_notes()
	_line()
	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


func _new() -> ActivityLog:
	var log := ActivityLog.new()
	add_child(log)
	_heard = []
	log.job_changed.connect(func(key: String) -> void: _heard.append("changed:" + key))
	log.job_removed.connect(func(key: String) -> void: _heard.append("removed:" + key))
	log.summary_changed.connect(func() -> void: _heard.append("summary"))
	return log


func _jobs() -> void:
	var log := _new()
	log.queue("a", "download", "Air Combat", {"group": "romm:dl"})
	_eq(int(log.job("a")["state"]), ActivityLog.State.QUEUED, "job/a job waiting its turn is queued")
	_ok(ActivityLog.is_live(log.job("a")), "job/and is live")
	log.begin("a", "download", "Air Combat", {"detail": "740 MB"})
	_eq([int(log.job("a")["state"]), str(log.job("a")["group"]), log.jobs().size()],
		[ActivityLog.State.RUNNING, "romm:dl", 1], "job/begun, it is the same job, in the group it was queued in")
	log.done("a", "downloaded")
	_eq([int(log.job("a")["state"]), float(log.job("a")["progress"]), str(log.job("a")["detail"])],
		[ActivityLog.State.DONE, 1.0, "downloaded"], "job/done, it is kept, full, with what became of it")
	_ok(not ActivityLog.is_live(log.job("a")), "job/and is no longer live")
	log.begin("b", "download", "Spyro")
	log.fail("b", "connection lost")
	_eq([int(log.job("b")["state"]), str(log.job("b")["detail"]), bool(log.job("b")["seen"])],
		[ActivityLog.State.FAILED, "connection lost", false], "job/failed, it is kept with its reason, unseen")
	log.begin("c", "download", "Wipeout")
	log.cancelled("c")
	_ok(not log.has_job("c") and _heard.has("removed:c"), "job/cancelled by the player, it is not kept")
	_heard = []
	log.done("nobody")
	_ok(_heard.is_empty(), "job/an ending with no job on the record changes nothing")
	log.free()


func _updates() -> void:
	var log := _new()
	log.begin("a", "download", "Air Combat")
	_heard = []
	log.update("a", 0.421)
	log.update("a", 0.423)
	log.update("a", 0.424, "310 MB of 740 MB")
	log.update("a", 0.424, "310 MB of 740 MB")
	_eq(_heard.count("changed:a"), 2, "update/said once to the percent, and again when its words change")
	log.queue("q", "download", "Queued one")
	log.update("q", 0.1)
	_eq(int(log.job("q")["state"]), ActivityLog.State.RUNNING, "update/progress on a queued job means it is running")
	log.done("a")
	_heard = []
	log.update("a", 0.5)
	_ok(_heard.is_empty() and float(log.job("a")["progress"]) == 1.0, "update/a finished job is not moved")
	log.free()


func _summary() -> void:
	var log := _new()
	_eq(str(log.summary()["text"]), "", "summary/nothing going on says nothing")
	log.begin("a", "download", "Air Combat", {"progress": 0.42})
	_eq(str(log.summary()["text"]), "Air Combat · 42%", "summary/one job says the job and how far")
	log.update("a", 0.42, null, "310 MB of 740 MB")
	_eq(str(log.summary()["text"]), "Air Combat · 310 MB of 740 MB", "summary/or its own figure, if it gave one")
	log.begin("b", "download", "Spyro", {"progress": 0.20})
	log.queue("c", "download", "Wipeout")
	var now := log.summary()
	_eq([int(now["live"]), int(now["running"]), int(now["queued"])], [3, 2, 1], "summary/the counts")
	_ok(is_equal_approx(float(now["progress"]), (0.42 + 0.20 + 0.0) / 3.0), "summary/overall progress counts a waiting job as not begun")
	_eq(str(now["text"]), "3 downloads · 21%", "summary/several of a kind are a count and how far")
	log.begin("s", "scrape", "Scraping", {"figure": "12 / 40", "progress": 0.3})
	_eq(str(log.summary()["text"]), "3 downloads · 21%   Scraping · 12 / 40", "summary/each kind has its part of the line")
	log.begin("u", "sync", "Syncing PlayStation")
	_ok(is_equal_approx(float(log.summary()["progress"]), (0.42 + 0.20 + 0.0 + 0.3) / 4.0),
		"summary/a job that cannot say how far is left out of the overall progress")
	log.free()


func _fold() -> void:
	var log := _new()
	log.begin("a", "download", "One", {"group": "romm:dl", "progress": 0.5})
	log.queue("b", "download", "Two", {"group": "romm:dl"})
	_eq(log.live_rows().size(), 2, "fold/two of a group are two rows")
	log.queue("c", "download", "Three", {"group": "romm:dl"})
	log.begin("core", "install", "mGBA", {"group": "cores"})
	var rows := log.live_rows()
	var folded: Dictionary = rows[0]
	_eq([rows.size(), bool(folded.get("folded", false)), int(folded["total"]), str(folded["current"])],
		[2, true, 3, "One"], "fold/three of a group are one row, naming the one under way")
	_ok(is_equal_approx(float(folded["progress"]), 0.5 / 3.0), "fold/with the group's overall progress")
	log.fail("b", "no space")
	_eq(log.live_rows().size(), 3, "fold/a failure leaves the group and it unfolds")
	log.free()


func _history() -> void:
	var log := _new()
	log.begin("bad", "download", "Kept")
	log.fail("bad", "why")
	for i in ActivityLog.HISTORY + 5:
		log.begin("d%d" % i, "download", "Game %d" % i)
		log.done("d%d" % i)
	_eq(log.jobs().size(), ActivityLog.HISTORY, "history/no more than the cap is kept")
	_ok(log.has_job("bad") and not log.has_job("d0") and log.has_job("d%d" % (ActivityLog.HISTORY + 4)),
		"history/the oldest finished go first, a failure last")
	_eq(int(log.summary()["unseen"]), 1, "history/a failure nobody has looked at is counted")
	_heard = []
	log.mark_seen()
	_ok(int(log.summary()["unseen"]) == 0 and int(log.summary()["failed"]) == 1 and _heard.has("summary"),
		"history/looked at, it is still there and no longer counted")
	log.begin("live", "download", "Running")
	log.clear_finished()
	_eq(log.jobs().map(func(j: Dictionary) -> String: return str(j["key"])), ["bad", "live"],
		"history/clearing takes the finished, not the failed or the running")
	log.dismiss("live")
	log.dismiss("bad")
	_eq(log.jobs().size(), 1, "history/a failure can be dismissed, a running job cannot")
	log.free()


func _press() -> void:
	var log := _new()
	var pressed: Array = []
	log.begin("a", "download", "Air Combat", {
		"cancel": func() -> void: pressed.append("cancel"),
		"retry": func() -> void: pressed.append("retry")})
	_ok(log.press("a", "cancel") and pressed == ["cancel"], "press/cancel reaches whoever started the job, once")
	log.fail("a", "why")
	_ok(log.press("a", "retry") and pressed == ["cancel", "retry"], "press/retry is kept on a failed job")
	_ok(not log.press("a", "open") and not log.press("nobody", "cancel"), "press/a job with no such action says so")
	log.begin("a", "download", "Air Combat")
	_ok(log.press("a", "cancel"), "press/a job begun again keeps the actions it was given")
	log.free()


func _notes() -> void:
	var log := _new()
	var said: Array = []
	log.noted.connect(func(note: Dictionary) -> void: said.append(note["text"]))
	_ok(log.current_note().is_empty(), "note/nothing said, nothing to show")
	log.note("Drop Item From Hand First")
	var first := log.current_note()
	_eq([str(first["text"]), int(first["tone"]), said.size()], ["Drop Item From Hand First", ActivityLog.Tone.INFO, 1],
		"note/a line is said and is the one to show")
	log.note("Could not delete", ActivityLog.Tone.FAILED)
	_ok(int(log.current_note()["until_ms"]) - Time.get_ticks_msec() > int(ActivityLog.NOTE_SECONDS * 1000.0),
		"note/a failure stays up longer than good news")
	log.note("Contacting RomM…", ActivityLog.Tone.BUSY, 0.0, "romm:conn")
	_eq(int(log.current_note()["until_ms"]), 0, "note/one with no time stays until it is taken down")
	log.clear_note("something else")
	_ok(not log.current_note().is_empty(), "note/and only its own key takes it down")
	log.clear_note("romm:conn")
	_ok(log.current_note().is_empty(), "note/taken down by its key")
	log.note("Gone soon", ActivityLog.Tone.INFO, 0.001)
	OS.delay_msec(30)
	_ok(log.current_note().is_empty(), "note/its time up, it is no longer shown")
	log.free()


func _line() -> void:
	var log := _new()
	var line := MenuStatusLine.new()
	add_child(line)
	line.watch(log)
	var height := line.get_combined_minimum_size().y
	_eq([str(line.said()["text"]), int(line.said()["glyph"])], ["", 0], "line/with nothing going on it says nothing")
	log.begin("a", "download", "Air Combat", {"progress": 0.42})
	_eq([str(line.said()["text"]), float(line.said()["fraction"])], ["Air Combat · 42%", 0.42],
		"line/a job running is said, with how far along its hairline is")
	_eq(line._text.text, "Air Combat · 42%", "line/and is on the line itself the moment the record changes")
	log.note("Drop Item From Hand First")
	_eq([str(line.said()["text"]), float(line.said()["fraction"])], ["Drop Item From Hand First", 0.42],
		"line/a note takes the line for its time, the hairline still the jobs'")
	_ok(line.is_processing(), "line/and the line watches for its time to be up")
	log.note("Gone", ActivityLog.Tone.INFO, 0.001)
	OS.delay_msec(30)
	line._process(0.0)
	_eq([line._text.text, line.is_processing()], ["Air Combat · 42%", false],
		"line/its time up, the line goes back to the jobs and stops watching")
	log.note("Could not delete", ActivityLog.Tone.FAILED)
	_eq(line.said()["color"], MenuTheme.color(&"bad"), "line/a failure is said in the failure's color")
	log.clear_note("")
	log.fail("a", "connection lost")
	_eq(str(line.said()["text"]), "1 failed. Press to see what.", "line/a failure nobody has looked at stays on the line")
	log.mark_seen()
	_eq(str(line.said()["text"]), "", "line/until it has been looked at")
	_eq(line.get_combined_minimum_size().y, height, "line/and through all of it the line is one height")
	line.free()
	log.free()
