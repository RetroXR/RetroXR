## ProgressReporter (the `ProgressSync` autoload) — tells a server how far the player got.
##
## A comic read from Kavita or Komga, an episode streamed from Jellyfin, a song from
## Subsonic/Navidrome: each connector has a "Send progress to the server" switch
## (`send_progress`, on by default) and, with it on, this reports the page, the position
## and "played" so the server's own "continue" lists stay true.
##
## An AUTOLOAD, because every transport here (KavitaClient._raw) makes its HTTPRequest a
## child of a host node and answers "menu closed" once the host leaves the tree: a book that
## is put away, a deck that is switched off or a room that changes would lose its last
## report. Here nothing is lost to that, and `stop` never awaits (fire and forget).
##
## Rules, each of them logged as `[Progress]` and none of them with a URL or a credential
## (Subsonic's rides in the query):
##  - Best effort: one attempt, no retry, nothing kept for the next launch. A 401/403 stops
##    that connector's reporting until its configuration changes.
##  - Only a REMOTE thing reports (a `jellyfin://` / `subsonic://` entry, a `kavita://` /
##    `komga://` book): a local file has no server to tell.
##  - Netplay: what someone else changed is ignored, and only the session's host reports
##    (`allowed`): a guest's machine sends nothing, and nothing applied from the wire does.
class_name ProgressReporter
extends Node


## How often a playing entry's position is sent (Jellyfin) and its "played" threshold looked at.
const TICK_SECONDS := 10.0
## Subsonic's own rule for a scrobble: half the song or four minutes, whichever comes first.
const PLAYED_FRACTION := 0.5
const PLAYED_SECONDS := 240.0

## A page turn is sent this long after the last one (the last page wins).
var book_debounce_msec := 2000
## A test's seam: pretend this machine is a guest in a session.
var force_guest := false
## A test's seam: a Callable returning milliseconds, in place of the real clock.
var clock := Callable()

## session key -> {entry, server, id, session_id, reader, pos, length, listened, last_msec, paused, played}
var _sessions := {}
var _tick := 0.0
## book key -> {pages, page, due}
var _books := {}
## "Jellyfin" etc -> the identity (server + credential) that was refused, so it is not asked again.
var _refused := {}
## What has been told once (so a per-frame call does not log per frame).
var _told := {}
## Every report sent, newest last. Memory only; a test reads it.
var sent_log: Array = []


func _ready() -> void:
	set_process(false)


func _exit_tree() -> void:
	# A quit with a book or a deck still going: tell the server where it stood.
	flush_all()


func _process(delta: float) -> void:
	if not _books.is_empty():
		var now := Time.get_ticks_msec()
		for key: Variant in _books.keys():
			var one: Dictionary = _books[key]
			if now >= int(one.due):
				_books.erase(key)
				_send_book(one.pages, int(one.page))
	if not _sessions.is_empty():
		_tick += delta
		if _tick >= TICK_SECONDS:
			_tick = 0.0
			for key: Variant in _sessions.keys():
				_progress(str(key))
	if _books.is_empty() and _sessions.is_empty():
		set_process(false)


## May this machine report at all right now? Not as a netplay guest, and never for what
## the wire applied.
func allowed(what: String) -> bool:
	if NetworkManager.is_event_applying():
		return false
	if force_guest or NetworkManager.is_client():
		if not _told.has("guest:" + what):
			_told["guest:" + what] = true
			print("[Progress] %s: not reported, this machine is a guest in a netplay session" % what)
		return false
	return true


# ─────────────────────────────── books ───────────────────────────────

## The reader turned to `page` (0-based content page) of a streamed book. `pages` is the
## book's KavitaPages / KomgaPages. Sent a moment after the last turn.
func book_page(pages: RefCounted, page: int) -> void:
	if pages == null or not pages.has_method("report_progress"):
		return
	if not allowed("book"):
		return
	var cfg: Variant = pages.get("config")
	if cfg == null or not bool(cfg.get("send_progress")):
		_note_once("off:" + str(pages.call("server_name")), "[Progress] %s: reporting is switched off" % pages.call("server_name"))
		return
	_books[pages.get_instance_id()] = {"pages": pages, "page": page, "due": Time.get_ticks_msec() + book_debounce_msec}
	set_process(true)


## Send a book's waiting page now (put down, closed, going away). Nothing waiting = nothing sent.
func book_flush(pages: RefCounted) -> void:
	if pages == null:
		return
	var key := pages.get_instance_id()
	if not _books.has(key):
		return
	var one: Dictionary = _books[key]
	_books.erase(key)
	_send_book(one.pages, int(one.page))


func _send_book(pages: RefCounted, page: int) -> void:
	if not is_instance_valid(pages):
		return
	var server: String = pages.call("server_name")
	var cfg: Variant = pages.get("config")
	if cfg == null or not cfg.is_configured() or not bool(cfg.send_progress):
		return
	if _is_refused(server, cfg):
		return
	var total := int(pages.get("page_total"))
	var finished := total > 0 and page >= total - 1
	var res: Dictionary = await pages.call("report_progress", self, page, finished)
	_after(server, cfg, res, "page %d/%d%s" % [page + 1, total, " (finished)" if finished else ""])


# ──────────────────────────── video and music ────────────────────────────

## An entry (`jellyfin://video/<id>`, `jellyfin://audio/<id>`, `subsonic://song/<id>`) began
## to play on the player `key` names (one per deck). `reader` is a Callable returning
## {pos: seconds, length: seconds, paused: bool}; it is asked every TICK_SECONDS and at the end.
## Whatever the key was playing is ended first.
func media_started(key: String, entry: String, reader: Callable) -> void:
	if key in _sessions:
		media_stopped(key)
	if not RemoteMedia.is_remote(entry):
		return
	if not allowed(entry.get_slice("://", 0)):
		return
	var jf := entry.begins_with("jellyfin://")
	var cfg: Variant = RemoteMedia.jellyfin_config() if jf else RemoteMedia.subsonic_config()
	var server := "Jellyfin" if jf else "Subsonic"
	if not cfg.is_configured():
		return
	if not bool(cfg.send_progress):
		_note_once("off:" + server, "[Progress] %s: reporting is switched off" % server)
		return
	if _is_refused(server, cfg):
		return
	var one := {"entry": entry, "server": server, "id": RemoteMedia.id_of(entry), "reader": reader,
		"session_id": "retroxr-%d-%d" % [Time.get_ticks_usec(), randi() % 100000],
		"pos": 0.0, "length": 0.0, "listened": 0.0, "last_msec": _now(), "paused": false, "played": false}
	_sessions[key] = one
	set_process(true)
	_read(one)
	if jf:
		_jellyfin_send("/Sessions/Playing", one, false, "started")
	else:
		_subsonic_scrobble(one, false, "now playing")


## The deck stopped, ejected, switched off or finished (`finished`: the entry played to its end).
## Never awaits.
func media_stopped(key: String, finished := false) -> void:
	if not (key in _sessions):
		return
	var one: Dictionary = _sessions[key]
	_sessions.erase(key)
	_read(one)
	if finished and float(one.length) > 0.0:
		one.pos = float(one.length)
	if one.server == "Jellyfin":
		_jellyfin_send("/Sessions/Playing/Stopped", one, false, "stopped%s" % (" (finished)" if finished else ""))
	elif not one.played and _played_enough(one):
		one.played = true
		_subsonic_scrobble(one, true, "played")


## A player is going away with sessions open (quit, a scene unload).
func flush_all() -> void:
	for key: Variant in _sessions.keys():
		media_stopped(str(key))
	for key: Variant in _books.keys():
		var one: Dictionary = _books[key]
		_books.erase(key)
		_send_book(one.pages, int(one.page))


## Is `key` reporting an entry right now? (A deck asks, so it calls `media_started` once per entry.)
func has_session(key: String) -> bool:
	return key in _sessions


func _progress(key: String) -> void:
	if not (key in _sessions):
		return
	var one: Dictionary = _sessions[key]
	_read(one)
	if one.server == "Jellyfin":
		_jellyfin_send("/Sessions/Playing/Progress", one, true, "position %ds" % int(one.pos))
	elif not one.played and _played_enough(one):
		one.played = true
		_subsonic_scrobble(one, true, "played")


func _read(one: Dictionary) -> void:
	var reader: Callable = one.reader
	if not reader.is_valid():
		return
	var got: Variant = reader.call()
	if not (got is Dictionary):
		return
	var d: Dictionary = got
	# Time spent LISTENING, on the clock: a scan to the end moves the position and not this. A long gap
	# (the headset asleep) counts for no more than a few ticks.
	var now := _now()
	if not bool(one.paused):
		one.listened = float(one.listened) + minf(float(now - int(one.last_msec)) / 1000.0, 3.0 * TICK_SECONDS)
	one.last_msec = now
	var pos := float(d.get("pos", -1.0))
	if pos >= 0.0:
		one.pos = pos
	var length := float(d.get("length", 0.0))
	if length > 0.0:
		one.length = length
	one.paused = bool(d.get("paused", false))


## Half the song or four minutes (Subsonic's own scrobble rule), judged on how long it was
## LISTENED to, never on where a scan landed.
func _played_enough(one: Dictionary) -> bool:
	var length := float(one.length)
	var heard := float(one.listened)
	if heard >= PLAYED_SECONDS:
		return true
	return length > 0.0 and heard >= length * PLAYED_FRACTION


func _now() -> int:
	return int(clock.call()) if clock.is_valid() else Time.get_ticks_msec()


func _jellyfin_send(endpoint: String, one: Dictionary, with_event: bool, what: String) -> void:
	var cfg := RemoteMedia.jellyfin_config()
	if not bool(cfg.send_progress) or _is_refused("Jellyfin", cfg):
		return
	var body := {
		"ItemId": one.id,
		"MediaSourceId": one.id,
		"PlaySessionId": one.session_id,
		"PlayMethod": "DirectStream" if cfg.quality == JellyfinConfig.QUALITY_DIRECT else "Transcode",
		"PositionTicks": int(float(one.pos) * JellyfinClient.TICKS_PER_SECOND),
		"IsPaused": bool(one.paused),
		"CanSeek": true,
	}
	if with_event:
		body["EventName"] = "Pause" if bool(one.paused) else "TimeUpdate"
	var res: Dictionary = await JellyfinClient.request_json(self, cfg, endpoint, HTTPClient.METHOD_POST, body)
	_after("Jellyfin", cfg, res, "%s %s" % [one.id, what])


func _subsonic_scrobble(one: Dictionary, submission: bool, what: String) -> void:
	var cfg := RemoteMedia.subsonic_config()
	if not bool(cfg.send_progress) or _is_refused("Subsonic", cfg):
		return
	var params := {"id": one.id, "submission": "true" if submission else "false"}
	if submission:
		params["time"] = str(int(Time.get_unix_time_from_system() * 1000.0))
	var res: Dictionary = await SubsonicClient.request_json(self, cfg, "scrobble", params)
	_after("Subsonic", cfg, res, "%s %s" % [one.id, what])


# ──────────────────────────── resume (reading back) ────────────────────────────

## The page a streamed book was left on, for it to open at (0-based), or -1: the switch is off, this
## machine is a netplay guest, or the server has nothing (never opened, or read to the end).
func book_resume_page(pages: RefCounted) -> int:
	if pages == null or not pages.has_method("fetch_progress") or not allowed("resume"):
		return -1
	var cfg: Variant = pages.get("config")
	if cfg == null or not cfg.is_configured() or not bool(cfg.get("resume_from_server")):
		return -1
	var server: String = pages.call("server_name")
	if _is_refused(server, cfg):
		return -1
	var page: int = await pages.call("fetch_progress", self)
	print("[Progress] %s: resume at %s" % [server, "page %d" % (page + 1) if page >= 0 else "the start"])
	return page


## Where a Jellyfin film or episode was left, in seconds, or -1 (switch off, a guest, not a Jellyfin film,
## watched to the end, under a minute in, or past 95 %). The server is asked now, so it is where the
## player stopped in ANY client a moment ago.
func media_resume_seconds(entry: String) -> float:
	if not entry.begins_with("jellyfin://video/") or not allowed("resume"):
		return -1.0
	var cfg := RemoteMedia.jellyfin_config()
	if not cfg.is_configured() or not bool(cfg.resume_from_server) or _is_refused("Jellyfin", cfg):
		return -1.0
	var res: Dictionary = await JellyfinClient.request_json(self, cfg,
		"/Users/%s/Items/%s" % [cfg.user_id, RemoteMedia.id_of(entry).uri_encode()])
	if not res.ok or not (res.data is Dictionary):
		return -1.0
	var data: Dictionary = res.data
	var user: Variant = data.get("UserData")
	if not (user is Dictionary) or bool((user as Dictionary).get("Played", false)):
		return -1.0
	var at := float(JellyfinClient.num((user as Dictionary).get("PlaybackPositionTicks"))) / JellyfinClient.TICKS_PER_SECOND
	var length := float(JellyfinClient.seconds_of(data))
	if at < 60.0 or (length > 0.0 and at > length * 0.95):
		return -1.0
	print("[Progress] Jellyfin: %s resumes at %d s" % [RemoteMedia.id_of(entry), int(at)])
	return at


# ─────────────────────────────── shared ───────────────────────────────

func _after(server: String, cfg: Variant, res: Dictionary, what: String) -> void:
	var code := int(res.get("code", 0))
	if res.get("ok", false):
		sent_log.append({"server": server, "what": what})
		if sent_log.size() > 200:
			sent_log.pop_front()
		print("[Progress] %s: %s" % [server, what])
		return
	# Subsonic answers HTTP 200 with its own error code for a refused login.
	var refused := code == 401 or code == 403 or (server == "Subsonic" and (code == SubsonicClient.ERR_WRONG_CREDENTIALS
		or code == SubsonicClient.ERR_NOT_AUTHORIZED))
	if refused:
		_refused[server] = _identity(cfg)
		print("[Progress] %s: refused (%d); reporting stops until the sign-in changes" % [server, code])
	else:
		print("[Progress] %s: %s not sent: %s" % [server, what, str(res.get("error", "no reply"))])


## Identity of a connector's credential, so a refusal sticks to THAT sign-in and a new one is tried.
func _identity(cfg: Variant) -> String:
	var secret := ""
	for field: String in ["access_token", "auth_key", "token"]:
		if cfg.get(field) != null:
			secret += str(cfg.get(field))
	return (str(cfg.get("base_url")) + "\n" + secret).md5_text()


func _is_refused(server: String, cfg: Variant) -> bool:
	return _refused.get(server, "") == _identity(cfg)


func _note_once(key: String, text: String) -> void:
	if _told.has(key):
		return
	_told[key] = true
	print(text)
