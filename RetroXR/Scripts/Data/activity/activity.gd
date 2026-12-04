## Activity — the one record of what the app is doing in the background.
##
## Downloads (games, cores, BIOS files, mods), a RomM library sync and the scrape
## queue each used to say what they were doing as a line of text on a toast in
## front of the menu: away from the thing it was about, gone in seconds, and with
## nothing to press. A failure missed was a failure lost.
##
## Here each of them is a JOB with a state, and everything that shows one reads
## it from here: the tile or row of the thing itself, the Activity page (every
## job, with its cancel and retry), the ring on that page's button and the status
## line along the menu's bottom edge. A NOTE is the other kind of thing said: a
## line with no job behind it ("Drop Item From Hand First"), shown on the status
## line for a few seconds.
##
## An autoload, because the menu is not a place to keep this: it is built again
## on a theme or a mod change and leaves the tree with the player on every room
## change, and no service keeps a list of its own jobs or what became of them.
## Whoever STARTS a job says how to cancel and retry it (it holds the catalog row
## or the key), so no service has to be asked.
class_name ActivityLog
extends Node

enum State { QUEUED, RUNNING, DONE, FAILED, CANCELLED }
## How a note reads: plain, something going on, good news, a caution, a failure.
enum Tone { INFO, BUSY, DONE, WARN, FAILED }

## Finished and failed jobs kept, oldest dropped first. For the session only.
const HISTORY := 50
## More live jobs of one group than this are shown as one row.
const FOLD_PAST := 2
## How long a note stays up: good news, something worth a read, a failure.
const NOTE_SECONDS := 2.5
const NOTE_INFO_SECONDS := 3.0
const NOTE_FAIL_SECONDS := 6.0

## What a kind of job is called when there are several, for the status line.
const KIND_WORDS := {
	"download": "downloads",
	"upload": "uploads",
	"install": "installs",
	"sync": "syncs",
	"scrape": "scrapes",
	"build": "3D tile builds",
}

## A job began, moved, ended, or was taken off the record.
signal job_changed(key: String)
signal job_removed(key: String)
## The count of live jobs, their overall progress or the unseen failures changed.
signal summary_changed
## A note to show now: `{key, text, tone, until_ms}`.
signal noted(note: Dictionary)
signal note_cleared(key: String)

## key -> job, in the order they were first heard of.
var _jobs: Dictionary = {}
var _note: Dictionary = {}
var _last_summary := ""
## Counts every job's end, so jobs that end in the same millisecond still have an order
## (_trim sorts on it; sort_custom does not keep equal keys in their order).
var _ended_count := 0


## A job waiting its turn. `opts`: group, detail, figure, cancel, retry, open.
func queue(key: String, kind: String, title: String, opts: Dictionary = {}) -> void:
	_start(key, kind, title, opts, State.QUEUED)


## A job under way. `opts` as queue(), and `progress` (0..1; left out or
## negative when the total is not known yet).
func begin(key: String, kind: String, title: String, opts: Dictionary = {}) -> void:
	_start(key, kind, title, opts, State.RUNNING)


func _start(key: String, kind: String, title: String, opts: Dictionary, state: State) -> void:
	var was: Dictionary = _jobs.get(key, {})
	var job := {
		"key": key,
		"kind": kind,
		"group": str(opts.get("group", was.get("group", kind))),
		"title": title,
		"detail": str(opts.get("detail", "")),
		"figure": str(opts.get("figure", "")),
		"state": state,
		"progress": float(opts.get("progress", -1.0)),
		"cancel": opts.get("cancel", was.get("cancel", Callable())),
		"retry": opts.get("retry", was.get("retry", Callable())),
		"open": opts.get("open", was.get("open", Callable())),
		"started_ms": Time.get_ticks_msec(),
		"ended_ms": 0,
		"seen": true,
		# What one job is made of, opened out under it on the page (set_parts).
		"parts": was.get("parts", []),
	}
	# A job heard of again (a retry) goes to the young end.
	_jobs.erase(key)
	_jobs[key] = job
	print("[Activity] %s %s: %s" % [State.keys()[state].to_lower(), key, title])
	job_changed.emit(key)
	_say_summary()


## How far a job has got. A `detail` or `figure` left null keeps what it had.
## Says nothing when nothing a reader shows has changed.
func update(key: String, progress: float, detail: Variant = null, figure: Variant = null) -> void:
	var job: Dictionary = _jobs.get(key, {})
	if job.is_empty() or not is_live(job):
		return
	var changed := int(job["state"]) != State.RUNNING
	job["state"] = State.RUNNING
	# To the percent: a download says where it is many times a second.
	if roundi(progress * 100.0) != roundi(float(job["progress"]) * 100.0):
		changed = true
	job["progress"] = progress
	if detail != null and str(detail) != str(job["detail"]):
		job["detail"] = str(detail)
		changed = true
	if figure != null and str(figure) != str(job["figure"]):
		job["figure"] = str(figure)
		changed = true
	if not changed:
		return
	job_changed.emit(key)
	_say_summary()


## What a job is made of right now, each `{title, detail, progress}` (progress
## 0..1, or -1 for none): the games a scrape is on and the files each is
## fetching. Shown under the job when the player opens it; never logged (it
## moves with every file) and no part of the summary.
func set_parts(key: String, parts: Array) -> void:
	var job: Dictionary = _jobs.get(key, {})
	if job.is_empty() or parts == job.get("parts", []):
		return
	job["parts"] = parts
	job_changed.emit(key)


## Its title changed while it ran (a retry is on its second attempt).
func retitle(key: String, title: String) -> void:
	var job: Dictionary = _jobs.get(key, {})
	if job.is_empty() or str(job["title"]) == title:
		return
	job["title"] = title
	job_changed.emit(key)
	_say_summary()


func done(key: String, detail := "") -> void:
	_end(key, State.DONE, detail)


## Failed: kept under what needs attention until it is retried or dismissed.
func fail(key: String, error: String) -> void:
	_end(key, State.FAILED, error)


## Stopped because the player asked: nothing to tell them, so it is not kept.
func cancelled(key: String) -> void:
	if not _jobs.has(key):
		return
	print("[Activity] cancelled %s" % key)
	_jobs.erase(key)
	job_removed.emit(key)
	_say_summary()


func _end(key: String, state: State, detail: String) -> void:
	var job: Dictionary = _jobs.get(key, {})
	if job.is_empty():
		print("[Activity] %s ended (%s) with no job on the record" % [key, State.keys()[state].to_lower()])
		return
	job["state"] = state
	job["detail"] = detail
	job["figure"] = ""
	job["parts"] = []
	job["progress"] = 1.0 if state == State.DONE else float(job["progress"])
	job["ended_ms"] = Time.get_ticks_msec()
	_ended_count += 1
	job["ended_seq"] = _ended_count
	job["seen"] = state != State.FAILED
	print("[Activity] %s %s: %s%s" % [State.keys()[state].to_lower(), key, job["title"],
		(" (" + detail + ")") if not detail.is_empty() else ""])
	_trim()
	job_changed.emit(key)
	_say_summary()


## Over the cap: the oldest finished job goes, then the oldest failed one.
func _trim() -> void:
	var ended: Array = _jobs.values().filter(func(j: Dictionary) -> bool: return not is_live(j))
	var over := ended.size() - HISTORY
	if over <= 0:
		return
	ended.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if (int(a["state"]) == State.FAILED) != (int(b["state"]) == State.FAILED):
			return int(a["state"]) != State.FAILED
		return int(a.get("ended_seq", 0)) < int(b.get("ended_seq", 0)))
	for job: Dictionary in ended.slice(0, over):
		_jobs.erase(str(job["key"]))
		job_removed.emit(str(job["key"]))


## Take one ended job off the record (the page's dismiss).
func dismiss(key: String) -> void:
	var job: Dictionary = _jobs.get(key, {})
	if job.is_empty() or is_live(job):
		return
	_jobs.erase(key)
	job_removed.emit(key)
	_say_summary()


func clear_finished() -> void:
	for key: String in _jobs.keys():
		if int((_jobs[key] as Dictionary)["state"]) == State.DONE:
			_jobs.erase(key)
			job_removed.emit(key)
	_say_summary()


## The failures have been looked at: the button's badge goes back to plain.
func mark_seen() -> void:
	var any := false
	for job: Dictionary in _jobs.values():
		if not bool(job["seen"]):
			job["seen"] = true
			any = true
	if any:
		_say_summary(true)


static func is_live(job: Dictionary) -> bool:
	return int(job.get("state", State.DONE)) in [State.QUEUED, State.RUNNING]


func has_job(key: String) -> bool:
	return _jobs.has(key)


## A copy is not made: a reader must not change what it is given.
func job(key: String) -> Dictionary:
	return _jobs.get(key, {})


## Every job, oldest first.
func jobs() -> Array:
	return _jobs.values()


## Press a job's cancel, retry or open, if whoever started it gave one.
func press(key: String, what: String) -> bool:
	var action: Variant = job(key).get(what)
	if action is Callable and (action as Callable).is_valid():
		print("[Activity] %s pressed on %s" % [what, key])
		(action as Callable).call()
		return true
	print("[Activity] %s has no %s" % [key, what])
	return false


## The live jobs as the page lists them: a group with more than FOLD_PAST of
## them is one row, `{folded: true, group, kind, jobs, done, total, progress,
## current}`; the others are the jobs themselves.
func live_rows() -> Array:
	var by_group: Dictionary = {}
	for job: Dictionary in _jobs.values():
		if is_live(job):
			if not by_group.has(job["group"]):
				by_group[job["group"]] = []
			(by_group[job["group"]] as Array).append(job)
	var rows: Array = []
	for group: String in by_group:
		var members: Array = by_group[group]
		if members.size() <= FOLD_PAST:
			rows.append_array(members)
			continue
		var running: Array = members.filter(func(j: Dictionary) -> bool: return int(j["state"]) == State.RUNNING)
		rows.append({
			"folded": true,
			"group": group,
			"kind": str((members[0] as Dictionary)["kind"]),
			"jobs": members,
			"total": members.size(),
			"progress": _fraction(members),
			"current": str((running[0] as Dictionary)["title"]) if not running.is_empty() else "",
		})
	return rows


## Overall progress of some jobs: one waiting counts as nothing done, one whose
## total is not known is left out. -1 when none of them can say.
static func _fraction(members: Array) -> float:
	var sum := 0.0
	var known := 0
	for job: Dictionary in members:
		if int(job["state"]) == State.QUEUED:
			known += 1
		elif float(job["progress"]) >= 0.0:
			sum += clampf(float(job["progress"]), 0.0, 1.0)
			known += 1
	return sum / float(known) if known > 0 else -1.0


## `{live, running, queued, progress, failed, unseen, text}`: what the button's
## ring and badge and the status line show.
func summary() -> Dictionary:
	var live: Array = _jobs.values().filter(is_live)
	var failed: Array = _jobs.values().filter(func(j: Dictionary) -> bool: return int(j["state"]) == State.FAILED)
	return {
		"live": live.size(),
		"running": live.filter(func(j: Dictionary) -> bool: return int(j["state"]) == State.RUNNING).size(),
		"queued": live.filter(func(j: Dictionary) -> bool: return int(j["state"]) == State.QUEUED).size(),
		"progress": _fraction(live),
		"failed": failed.size(),
		"unseen": failed.filter(func(j: Dictionary) -> bool: return not bool(j["seen"])).size(),
		"text": _summary_text(live),
	}


## One line for all of it: a kind with one job says the job, a kind with several
## says how many and how far ("3 downloads · 42%").
static func _summary_text(live: Array) -> String:
	var by_kind: Dictionary = {}
	for job: Dictionary in live:
		if not by_kind.has(job["kind"]):
			by_kind[job["kind"]] = []
		(by_kind[job["kind"]] as Array).append(job)
	var parts: PackedStringArray = []
	for kind: String in by_kind:
		var members: Array = by_kind[kind]
		var fraction := _fraction(members)
		var how_far := "%d%%" % roundi(fraction * 100.0) if fraction >= 0.0 else ""
		if members.size() == 1:
			var only: Dictionary = members[0]
			var figure := str(only["figure"]) if not str(only["figure"]).is_empty() else how_far
			if int(only["state"]) == State.QUEUED:
				figure = "waiting"
			parts.append(str(only["title"]) + ((" · " + figure) if not figure.is_empty() else ""))
		else:
			parts.append("%d %s%s" % [members.size(), KIND_WORDS.get(kind, "jobs"),
				(" · " + how_far) if not how_far.is_empty() else ""])
	return "   ".join(parts)


func _say_summary(force := false) -> void:
	var now := summary()
	var as_text := "%s|%d|%d|%d" % [now["text"], roundi(float(now["progress"]) * 100.0), now["unseen"], now["failed"]]
	if as_text == _last_summary and not force:
		return
	_last_summary = as_text
	summary_changed.emit()


# ── Notes ─────────────────────────────────────────────────────────────────────

## Say a line with no job behind it. With a `key`, a later note of the same key
## takes its place (a sign-in's "Contacting…" then its answer) and clear_note
## takes it down; `seconds` 0 keeps it up until then. A failure with no time
## given stays longer than good news.
func note(text: String, tone: Tone = Tone.INFO, seconds := -1.0, key := "") -> void:
	if seconds < 0.0:
		seconds = NOTE_FAIL_SECONDS if tone in [Tone.FAILED, Tone.WARN] else NOTE_SECONDS
	_note = {
		"key": key,
		"text": text,
		"tone": tone,
		"until_ms": Time.get_ticks_msec() + int(seconds * 1000.0) if seconds > 0.0 else 0,
	}
	print("[Activity] note (%s%s): %s" % [Tone.keys()[tone].to_lower(), (", " + key) if not key.is_empty() else "", text])
	noted.emit(_note)


## Take a keyed note down, if it is still the one showing.
func clear_note(key: String) -> void:
	if _note.is_empty() or str(_note["key"]) != key:
		return
	_note = {}
	note_cleared.emit(key)


## The note to show now, or {} once its time is up.
func current_note() -> Dictionary:
	if _note.is_empty():
		return {}
	var until := int(_note["until_ms"])
	if until > 0 and Time.get_ticks_msec() >= until:
		_note = {}
		return {}
	return _note
