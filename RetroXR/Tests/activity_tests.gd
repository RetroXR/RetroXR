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
##   page/     the Activity page: its rows, what is patched and what is built
##             again, and its buttons
##   button/   the page's button on the rail: its ring and its count
##   library/  the services that do the fetching are the Library autoload's, not
##             the menu's: a room change (the menu leaving the tree) stops none
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 81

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
	_page()
	_button()
	_library()
	_sync_queue()
	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


## A catalog that is in the middle of one platform, with no thread behind it.
class BusyCatalog extends RommCatalog:
	var busy_with := "psx"
	func is_syncing() -> bool:
		return not busy_with.is_empty()
	func syncing_systemid() -> String:
		return busy_with


# ── queue/ — a sync asked for while another runs is a QUEUED job ──────────────
#
# On the real record (the autoload): the options view writes there. Its keys are
# this suite's own and every one is taken off again.
func _sync_queue() -> void:
	var view := SpawnMenuOptionsView.new()
	var catalog := BusyCatalog.new()
	view.romm_catalog = catalog
	var key := "romm:sync:zz_ngp"
	# As the player found it: the platform failed, and Retry is pressed while another syncs.
	Activity.begin(key, "sync", "Syncing Neo Geo Pocket", {"group": "romm:sync"})
	Activity.fail(key, "Could not reach the server")
	view.queue_romm_sync(["zz_ngp"], false)
	var job: Dictionary = Activity.job(key)
	_eq([int(job.get("state", -1)), str(job.get("group", ""))], [ActivityLog.State.QUEUED, "romm:sync"],
		"queue/a sync asked for behind another is a queued job, not a failed row that did nothing")
	_ok(str(job.get("detail", "")).contains("psx"), "queue/and says what it is waiting for", str(job.get("detail", "")))
	view.queue_romm_sync(["zz_ngp"], false)
	_eq(view._romm_sync_queue.size(), 1, "queue/asked for twice, it waits once")
	# Its cancel takes it out of the queue, and off the record.
	_ok(Activity.press(key, "cancel") and view._romm_sync_queue.is_empty() and not Activity.has_job(key),
		"queue/its cancel takes it out of the queue")
	# The queue's owner emptying it (Stop) takes the waiting jobs with it.
	view.queue_romm_sync(["zz_ngp", "zz_lynx"], false)
	view._clear_sync_queue()
	_ok(not Activity.has_job(key) and not Activity.has_job("romm:sync:zz_lynx") and view._romm_sync_queue.is_empty(),
		"queue/a queue that is cleared takes its waiting jobs off the record")
	# What it waits for is said again when the platform in front changes.
	view.queue_romm_sync(["zz_ngp"], false)
	catalog.busy_with = "snes"
	view.pump_romm_sync_queue()
	_ok(str(Activity.job(key).get("detail", "")).contains("snes"), "queue/and it names the platform now in front",
		str(Activity.job(key).get("detail", "")))
	view._clear_sync_queue()
	catalog.free()
	view.free()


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


func _labels(node: Node) -> PackedStringArray:
	var out: PackedStringArray = []
	for label: Label in node.find_children("*", "Label", true, false):
		if not label.text.is_empty() and label.is_visible_in_tree():
			out.append(label.text)
	return out


func _button_named(node: Node, text: String) -> Button:
	for btn: Button in node.find_children("*", "Button", true, false):
		if btn.text == text:
			return btn
	return null


func _page() -> void:
	var log := _new()
	var view := SpawnMenuActivityView.create(log)
	add_child(view)
	_ok(" ".join(_labels(view)).contains("Nothing is running"), "page/with nothing on the record it says so")
	var pressed: Array = []
	log.begin("a", "download", "Air Combat", {"group": "romm:dl", "progress": 0.42, "detail": "310 MB of 740 MB",
		"cancel": func() -> void: pressed.append("cancel a")})
	log.begin("s", "sync", "Syncing PlayStation", {"figure": "1,000 / 10,716", "progress": 0.09})
	view._refresh()
	var said := _labels(view)
	_ok(said.has("RUNNING (2)") and said.has("Air Combat") and said.has("310 MB of 740 MB") and said.has("42%")
		and said.has("1,000 / 10,716"), "page/each running job is a row: its name, its words and how far", str(said))
	_ok(_button_named(view, "Cancel") != null and view.find_children("*", "Button", true, false).size() == 1,
		"page/a job has a Cancel only when whoever started it gave one")
	_button_named(view, "Cancel").pressed.emit()
	_eq(pressed, ["cancel a"], "page/and pressing it reaches them")
	# A job that only moved is patched where it stands, not built again.
	var row_before: Variant = (view._rows["a"] as Dictionary)["bar"]
	log.update("a", 0.60, "440 MB of 740 MB", "60%")
	view._refresh()
	_ok(is_same(row_before, (view._rows["a"] as Dictionary)["bar"]) and _labels(view).has("440 MB of 740 MB")
		and is_equal_approx(((view._rows["a"] as Dictionary)["bar"] as ProgressBar).value, 0.60),
		"page/a job that moved is patched in its row: nothing is built again")
	log.queue("b", "download", "Spyro", {"group": "romm:dl"})
	log.queue("c", "download", "Wipeout", {"group": "romm:dl"})
	view._refresh()
	said = _labels(view)
	_ok(said.has("3 downloads") and not said.has("Spyro") and said.has("RUNNING (2)"),
		"page/more than two of a kind are one row", str(said))
	_button_named(view, "Show all").pressed.emit()
	said = _labels(view)
	_ok(said.has("3 downloads") and said.has("Spyro") and said.has("Wipeout"), "page/opened out, its jobs are under it", str(said))
	log.fail("b", "connection lost")
	log.done("s", "12 new games")
	view._refresh()
	said = _labels(view)
	_ok(said.has("NEEDS ATTENTION (1)") and said.has("connection lost") and said.has("FINISHED (1)") and said.has("12 new games"),
		"page/what failed and what finished have groups of their own, with why", str(said))
	_ok(_button_named(view, "Retry") == null and _button_named(view, "Dismiss") != null,
		"page/a failure with no retry given offers Dismiss alone")
	_button_named(view, "Clear finished").pressed.emit()
	view._refresh()
	_ok(not log.has_job("s") and log.has_job("b"), "page/Clear finished takes the finished and leaves the failure")
	_button_named(view, "Dismiss").pressed.emit()
	_ok(not log.has_job("b"), "page/and Dismiss takes the failure")
	# Looked at, its failures are seen; out of sight, they are not.
	view.visible = false
	log.begin("z", "download", "Zelda")
	log.fail("z", "why")
	_eq(int(log.summary()["unseen"]), 1, "page/a failure while the page is out of sight is not yet seen")
	view.visible = true
	_eq(int(log.summary()["unseen"]), 0, "page/shown, it is")
	# A job made of parts (a scrape: each game and its files) opens out to them.
	log.begin("scrape", "scrape", "Scraping", {"figure": "2 / 9"})
	log.set_parts("scrape", [{"title": "Spyro", "detail": "Downloading: Manual  ·  Done: Label", "figure": "1 / 2", "progress": 0.5},
		{"title": "7 waiting", "detail": "Crash, Tekken", "figure": "", "progress": -1.0}])
	view._refresh()
	_ok(_button_named(view, "Details") != null and not _labels(view).has("Spyro"),
		"page/a job with parts offers Details, closed at first", str(_labels(view)))
	_button_named(view, "Details").pressed.emit()
	said = _labels(view)
	_ok(said.has("Spyro") and said.has("Downloading: Manual  ·  Done: Label") and said.has("7 waiting")
		and _button_named(view, "Hide") != null and said.has("RUNNING (3)"),
		"page/opened, each part is a row under it, with what it is doing; the jobs are what the heading counts", str(said))
	var part_bar: Variant = (view._rows["part:scrape:0"] as Dictionary)["bar"]
	log.set_parts("scrape", [{"title": "Spyro", "detail": "Done: Label, Manual", "figure": "2 / 2", "progress": 1.0},
		{"title": "7 waiting", "detail": "Crash, Tekken", "figure": "", "progress": -1.0}])
	view._refresh()
	_ok(is_same(part_bar, (view._rows["part:scrape:0"] as Dictionary)["bar"]) and _labels(view).has("Done: Label, Manual"),
		"page/a part that moved is patched in its row")
	log.done("scrape", "9 games scraped")
	_ok((log.job("scrape")["parts"] as Array).is_empty(), "page/a job that ended has no parts left to show")
	view.free()
	log.free()


func _button() -> void:
	var menu := Control.new()
	menu.size = Vector2(1100, 900)
	add_child(menu)
	var shell := MenuShell.Rail.new()
	shell.build(menu, {"pages": SpawnMenu2D.PAGES, "banner": Control.new(), "content": Control.new(),
		"footer": Control.new(), "on_page": func(_id: String) -> void: pass, "on_close": func() -> void: pass})
	var btn := shell.button_of("activity")
	var ring := btn.find_child("Ring", true, false) as ProgressRing
	var badge := btn.find_child("Badge", true, false) as Label
	shell.set_activity({"live": 0, "unseen": 0, "progress": -1.0})
	_ok(ring != null and ring.fraction < 0.0 and not ring.unknown and not badge.visible,
		"button/with nothing going on the Activity button is plain")
	shell.set_activity({"live": 3, "unseen": 0, "progress": 0.4})
	_ok(is_equal_approx(ring.fraction, 0.4) and badge.visible and badge.text == "3",
		"button/jobs running: a ring of how far they are and how many")
	shell.set_activity({"live": 1, "unseen": 0, "progress": -1.0})
	_ok(ring.unknown and ring.fraction < 0.0, "button/a job that cannot say how far shows as going round")
	shell.set_activity({"live": 2, "unseen": 1, "progress": 0.5})
	_ok(badge.text == "1" and (badge.get_theme_stylebox("normal") as StyleBoxFlat).bg_color == MenuTheme.color(&"bad"),
		"button/a failure nobody has looked at is what the count says, in the failure's color")
	menu.queue_free()


## The menu leaves the tree with the player on every room change, and each of
## these stops its work when it leaves the tree. They were the menu's children.
func _library() -> void:
	var lib := Library.ensure()
	var services: Array[Node] = [lib.romm_catalog, lib.romm_downloader, lib.core_downloads, lib.firmware, lib.scrape_queue]
	_ok(services.all(func(n: Node) -> bool: return n != null and n.get_parent() == lib and n.is_inside_tree()),
		"library/the catalog, the downloaders and the scrape queue are the autoload's children")
	_ok(is_same(Library.ensure().romm_downloader, lib.romm_downloader) and lib.romm_config != null
		and lib.romm_cache != null and lib.gamelists != null and lib.scraper_config != null,
		"library/made once, with the one config, manifest and gamelist they share")
	_ok(not lib.busy(), "library/and idle until something is asked for")
	# What takes them must not make its own or adopt them: read from the source,
	# so the old arrangement (a `.new()` and an add_child in the menu) fails here.
	var made_in_menu: PackedStringArray = []
	for path: String in ["res://Scripts/UI/spawn_menu/spawn_menu.gd", "res://Scripts/UI/spawn_menu/views/cores_view.gd"]:
		var source := FileAccess.get_file_as_string(path)
		for maker: String in ["RommDownloader.new()", "RommCatalog.new()", "CoreDownloadManager.new()",
				"FirmwareInstaller.new()", "ScrapeQueue.new()", "add_child(romm_downloader)", "add_child(romm_catalog)",
				"add_child(download_manager)", "add_child(_firmware_installer)", "add_child(scrape_queue)"]:
			if source.contains(maker):
				made_in_menu.append("%s in %s" % [maker, path.get_file()])
	_eq(made_in_menu, PackedStringArray(), "library/the menu takes them and neither makes nor adopts one of its own")
