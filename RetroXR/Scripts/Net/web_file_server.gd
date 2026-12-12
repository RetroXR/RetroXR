## WebFileServer — lightweight HTTP file manager.
## Serves the retroxr user data directory (roms + cores) over a local HTTP port.
## Supports directory listing, multi-file and whole-folder upload (drag-and-drop or
## a folder picker — e.g. a ScummVM game folder), folder creation, and deletion.
class_name WebFileServer
extends Node

signal running_changed(running: bool)

const DEFAULT_PORT := 8080

var _tcp := TCPServer.new()
## Each entry: { peer: StreamPeerTCP, buf: PackedByteArray }
## While streaming an upload: also has "us" → upload stream state dict
var _connections: Array = []
var _running := false
var _thread: Thread = null
## Shared progress state read by /api/progress.
var _upload_progress: Dictionary = {}

## 4-digit PIN required to log in. Set by the owner before start(). Authentication
## FAILS CLOSED: an empty PIN refuses start() and authorises no request, so an owner
## that forgets to set it serves nothing rather than the player's files to the LAN.
var pin: String = ""
## Live sessions, token -> the Unix time the session stops being accepted.
##
## An EXPIRY rather than a bare true. The Set-Cookie below has always said
## Max-Age=86400, but that is a request to the browser and nothing more: a
## client that keeps sending the cookie is a client the server kept trusting,
## for as long as the app stayed running. The dictionary also only ever grew,
## so every login since launch stayed valid at once.
var _sessions: Dictionary = {}

## How long a login lasts. Must match the Max-Age on the cookie, or the two
## halves of the same promise disagree.
const SESSION_SECONDS := 86400


## Root of the served media filesystem (roms, books, videos, dvds).
static func server_root() -> String:
	return DataPaths.media_root()


## Named roots exposed at the top level of the web UI. "media" is the ROM/book/
## video/dvd tree; "libretro" is the cores + system dir (a separate filesystem on
## Android — internal storage — so it can't be reached by walking into "media");
## "pc_disks" (Android only) is the PC's hard disk images, internal storage too.
static func _roots() -> Dictionary:
	var roots := {
		"media": server_root(),
		"libretro": CoreDownloadManager.default_core_root(),
	}
	# A Quest keeps the PC's hard disk images in internal storage (PcDisks.disks_root), where "media" does not reach: they get a
	# root of their own, so a .vhd can still be uploaded or downloaded. Elsewhere they are a folder of "media" already.
	if PcDisks.disks_root() != server_root().path_join(PcDisks.DISK_DIR):
		roots["pc_disks"] = PcDisks.disks_root()
	return roots


## The address a phone or PC on the same network opens.
static func lan_url(port: int = DEFAULT_PORT) -> String:
	return "http://%s:%d" % [local_ip(), port]


## The address the headset's OWN browser opens: the server listens on every
## interface (TCPServer's "*"), loopback included, and keeps answering from its own
## thread while the app is in the background behind the browser.
static func headset_url(port: int = DEFAULT_PORT) -> String:
	return "http://localhost:%d" % port


## What OPTIONS > File Server shows under its switch: both addresses, then the PIN.
static func address_text(pin_: String, port: int = DEFAULT_PORT) -> String:
	return "From a phone or PC on the same Wi-Fi:   %s\nFrom this headset's own browser:   %s\nPIN: %s" \
		% [lan_url(port), headset_url(port), pin_]


## Best-guess LAN IP address (filters out loopback and IPv6).
static func local_ip() -> String:
	for addr: String in IP.get_local_addresses():
		if ":" in addr:
			continue  # skip IPv6
		if addr.begins_with("192.168.") or addr.begins_with("10.") or addr.begins_with("172."):
			return addr
	return "127.0.0.1"


func start(port: int = DEFAULT_PORT) -> bool:
	if _running:
		return true
	if pin.is_empty():
		push_error("[WebFileServer] refusing to start on port %d: no PIN set (the server never runs without authentication)" % port)
		return false
	for base: String in _roots().values():
		DirAccess.make_dir_recursive_absolute(base)
	var err := _tcp.listen(port)
	if err != OK:
		push_error("[WebFileServer] listen(%d) failed: %s" % [port, error_string(err)])
		return false
	_running = true
	_port = port
	_thread = Thread.new()
	_thread.start(_thread_loop)
	running_changed.emit(true)
	print("[WebFileServer] Listening on %s (and %s from the headset)  root=%s" % [lan_url(port),
		headset_url(port), server_root()])
	return true


func is_running() -> bool:
	return _running


## Joining the thread is teardown, not politeness: _thread_loop reads this node's
## members every iteration, so a thread left running past the node's lifetime
## dereferences a freed script instance — a null _tcp here, a SIGSEGV on Android.
##
## Leaving the tree is not always the end, though: the spawn menu that owns the
## server is part of the PLAYER RIG, which SceneManager carries from room to room
## by remove_child/add_child, and _ready never runs again. Stopping here and
## nothing more is what left the server dead after every room change (a door, a
## mod Apply, a theme) while its switch still read ON. So a server that was
## running picks up again when it re-enters, logins kept.
var _resume_on_enter := false
## The port start() last listened on, which a restart after a room change reuses.
var _port := DEFAULT_PORT


func _exit_tree() -> void:
	if not _running:
		return
	_resume_on_enter = true
	stop(true)


func _enter_tree() -> void:
	if not _resume_on_enter:
		return
	_resume_on_enter = false
	print("[WebFileServer] back in the tree after a room change: restarting on %d" % _port)
	start(_port)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		stop()


## `keep_sessions` is a room change: the browser stays logged in across it.
func stop(keep_sessions := false) -> void:
	if not keep_sessions:
		_resume_on_enter = false
	if not _running and _thread == null:
		return
	_running = false
	if _thread:
		_thread.wait_to_finish()
		_thread = null
	for c: Dictionary in _connections:
		(c["peer"] as StreamPeerTCP).disconnect_from_host()
	_connections.clear()
	if not keep_sessions:
		_sessions.clear()
	_tcp.stop()
	running_changed.emit(false)
	print("[WebFileServer] Stopped")


func _thread_loop() -> void:
	while _running:
		# Accept new connections.
		while _tcp.is_connection_available():
			var peer := _tcp.take_connection()
			_connections.append({"peer": peer, "buf": PackedByteArray()})

		# Service connections.
		var to_remove: Array = []
		for c: Dictionary in _connections:
			if c.has("us"):
				# Streaming upload — feed incoming bytes directly to the state machine.
				var up_peer := c["peer"] as StreamPeerTCP
				up_peer.poll()
				var up_st := up_peer.get_status()
				if up_st == StreamPeerTCP.STATUS_NONE or up_st == StreamPeerTCP.STATUS_ERROR:
					# Dropped mid-part: bin the stage. Leaving it would strand a
					# half-written .part beside the file it was replacing.
					(c["us"] as WebUploadStream).discard()
					to_remove.append(c)
					continue
				var new_bytes := PackedByteArray()
				var up_avail := up_peer.get_available_bytes()
				if up_avail > 0:
					var result := up_peer.get_data(up_avail)
					if result[0] == OK:
						new_bytes = result[1]
				if _feed_upload_stream(c, new_bytes):
					to_remove.append(c)
				continue

			# Receiving phase — buffer until full (non-upload) request arrives.
			var peer := c["peer"] as StreamPeerTCP
			peer.poll()
			var st := peer.get_status()
			if st == StreamPeerTCP.STATUS_NONE or st == StreamPeerTCP.STATUS_ERROR:
				to_remove.append(c)
				continue
			var avail := peer.get_available_bytes()
			if avail > 0:
				var result := peer.get_data(avail)
				if result[0] == OK:
					var new_buf: PackedByteArray = c["buf"]
					new_buf.append_array(result[1])
					c["buf"] = new_buf
			if _try_handle(c):
				if not c.has("us"):
					to_remove.append(c)

		for c: Dictionary in to_remove:
			(c["peer"] as StreamPeerTCP).disconnect_from_host()
			_connections.erase(c)

		OS.delay_msec(1)


## Returns true when the request is fully received and handled.
func _try_handle(conn: Dictionary) -> bool:
	var buf := conn["buf"] as PackedByteArray
	var sep := WebUploadStream.find_bytes(buf, "\r\n\r\n".to_utf8_buffer())
	if sep == -1:
		return false  # headers incomplete

	var header_text := buf.slice(0, sep).get_string_from_utf8()
	var lines := header_text.split("\r\n")
	if lines.is_empty():
		return true

	var req_parts := lines[0].split(" ")
	if req_parts.size() < 2:
		return true
	var method: String = req_parts[0]
	var raw_path: String = req_parts[1]

	var hdrs: Dictionary = {}
	for i in range(1, lines.size()):
		var colon := lines[i].find(":")
		if colon != -1:
			hdrs[lines[i].substr(0, colon).strip_edges().to_lower()] = \
				lines[i].substr(colon + 1).strip_edges()

	var q_pos := raw_path.find("?")
	var path := raw_path.substr(0, q_pos if q_pos != -1 else raw_path.length())
	var query := _parse_query(raw_path.substr(q_pos + 1) if q_pos != -1 else "")

	# Intercept uploads — start streaming immediately without waiting for full body.
	if method == "POST" and path == "/api/upload":
		if not _is_authed(hdrs):
			print("[WebFileServer] upload refused, not logged in: '%s'" % query.get("path", ""))
			_send_text(conn["peer"] as StreamPeerTCP, 401, "application/json",
					   '{"error":"unauthorized"}')
			return true
		var upload_body_start := sep + 4
		_start_upload_stream(conn, query.get("path", ""), hdrs, buf.slice(upload_body_start))
		return true

	var body_start := sep + 4
	var content_length := int(hdrs.get("content-length", "0"))
	if buf.size() < body_start + content_length:
		return false  # body incomplete

	var body := buf.slice(body_start, body_start + content_length)
	_dispatch(conn, method, path, query, hdrs, body)
	return true


func _dispatch(conn: Dictionary, method: String, path: String,
			   query: Dictionary, headers: Dictionary, body: PackedByteArray) -> void:
	var peer := conn["peer"] as StreamPeerTCP
	var authed := _is_authed(headers)
	if method == "OPTIONS":
		_send_text(peer, 200, "text/plain", "")
	elif method == "POST" and path == "/api/login":
		_handle_login(peer, body)
	elif method == "GET" and path == "/":
		# Serve the file manager when authed, otherwise the PIN login page.
		_send_text(peer, 200, "text/html", _HTML if authed else _LOGIN_HTML)
	elif not authed:
		_send_text(peer, 401, "application/json", '{"error":"unauthorized"}')
	elif method == "GET" and path == "/api/list":
		_handle_list(peer, query.get("path", ""))
	elif method == "GET" and path == "/api/progress":
		_send_text(peer, 200, "application/json", JSON.stringify(_upload_progress))
	elif method == "GET" and path == "/api/download":
		_handle_download(peer, query.get("path", ""))
	elif method == "DELETE" and path == "/api/delete":
		_handle_delete(peer, query.get("path", ""))
	elif method == "POST" and path == "/api/mkdir":
		_handle_mkdir(peer, query.get("path", ""), query.get("name", ""))
	elif method == "GET" and path == "/api/log":
		_handle_log(peer, query.get("download", "") == "1", int(query.get("from", "0")))
	else:
		_send_text(peer, 404, "text/plain", "Not Found")


# ── Authentication ────────────────────────────────────────────────────────────

## True if the request carries a valid session cookie. An empty PIN authorises
## nothing (start() already refuses it; this is the second lock on the same door).
func _is_authed(headers: Dictionary) -> bool:
	if pin.is_empty():
		return false
	var token := _cookie(headers.get("cookie", ""), "rvrsession")
	if token.is_empty() or not _sessions.has(token):
		return false
	if Time.get_unix_time_from_system() >= float(_sessions[token]):
		_sessions.erase(token)
		return false
	return true


## Validates the submitted PIN and, on success, issues a session cookie.
func _handle_login(peer: StreamPeerTCP, body: PackedByteArray) -> void:
	var who := _peer_address(peer)
	if _locked_out(who):
		# 429, not 401: the PIN may well be right, and a client that is being
		# rate-limited should be told that rather than shown "bad pin" forever.
		print("[WebFileServer] login refused, %s locked out" % who)
		_send_text(peer, 429, "application/json", '{"error":"too many attempts"}')
		return
	var submitted := _extract_pin(body.get_string_from_utf8())
	if pin.is_empty() or submitted != pin:
		_note_failure(who)
		print("[WebFileServer] login failed: wrong PIN from %s" % who)
		_send_text(peer, 401, "application/json", '{"error":"bad pin"}')
		return
	_failures.erase(who)
	var token := _gen_token()
	_prune_sessions()
	_sessions[token] = Time.get_unix_time_from_system() + SESSION_SECONDS
	var body_bytes := '{"ok":true}'.to_utf8_buffer()
	var hdr := "HTTP/1.1 200 OK\r\nContent-Type: application/json; charset=utf-8\r\nSet-Cookie: rvrsession=%s; Path=/; Max-Age=86400; SameSite=Strict\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" \
			   % [token, body_bytes.size()]
	peer.put_data(hdr.to_utf8_buffer())
	peer.put_data(body_bytes)
	print("[WebFileServer] login from %s" % who)



# ── PIN throttling ────────────────────────────────────────────────────────────
#
# A 4-digit PIN is 10000 combinations, which a script walks in seconds over a
# LAN. The PIN is short on purpose — it is typed on a phone, from a headset —
# so the throttle is what makes it worth anything.

## How many wrong PINs one address may submit before it is refused.
const MAX_PIN_ATTEMPTS := 8
## How long a locked-out address stays locked out.
const PIN_LOCKOUT_SEC := 60.0

## address -> {"count": int, "until": float}
var _failures: Dictionary = {}


func _peer_address(peer: StreamPeerTCP) -> String:
	var host := peer.get_connected_host()
	return host if not host.is_empty() else "?"


func _locked_out(who: String) -> bool:
	var rec: Dictionary = _failures.get(who, {})
	var until := float(rec.get("until", 0.0))
	if until <= 0.0:
		return false            # counting attempts, not locked out
	if Time.get_ticks_msec() / 1000.0 < until:
		return true
	# The window has passed; forget the address entirely so a slow typist is not
	# punished for a mistake made a minute ago. Only ever cleared here, never on
	# the still-counting path — doing that reset the tally on every check and the
	# limit was never reached.
	_failures.erase(who)
	return false


func _note_failure(who: String) -> void:
	var rec: Dictionary = _failures.get(who, {"count": 0, "until": 0.0})
	rec["count"] = int(rec.get("count", 0)) + 1
	if int(rec["count"]) >= MAX_PIN_ATTEMPTS:
		rec["until"] = Time.get_ticks_msec() / 1000.0 + PIN_LOCKOUT_SEC
		rec["count"] = 0
	_failures[who] = rec

## Pulls the PIN out of a login body (form-encoded `pin=1234` or JSON `{"pin":"1234"}`).
func _extract_pin(body: String) -> String:
	body = body.strip_edges()
	if body.begins_with("{"):
		var json := JSON.new()
		if json.parse(body) == OK and json.data is Dictionary:
			return str((json.data as Dictionary).get("pin", ""))
		return ""
	for pair in body.split("&"):
		var eq := pair.find("=")
		if eq != -1 and pair.substr(0, eq) == "pin":
			return pair.substr(eq + 1).uri_decode()
	return ""


## Reads a single cookie value out of a Cookie header ("a=1; b=2").
func _cookie(header: String, key: String) -> String:
	for part in header.split(";"):
		var kv := part.strip_edges()
		var eq := kv.find("=")
		if eq != -1 and kv.substr(0, eq) == key:
			return kv.substr(eq + 1)
	return ""


## Forget sessions that have run out.
##
## Called when one is issued rather than on a timer: logins are the only thing
## that grows this, so that is the moment the dictionary can get bigger, and it
## keeps the server free of periodic work while nobody is using it. Expiry
## itself is enforced at every request by _is_authed — this only stops the
## dictionary keeping dead tokens for the life of the process.
func _prune_sessions() -> void:
	var now := Time.get_unix_time_from_system()
	for token: String in _sessions.keys():
		if now >= float(_sessions[token]):
			_sessions.erase(token)


## A session token, from the crypto RNG.
##
## randi() is a seeded PRNG: its stream is reproducible, so a token could be
## predicted from others rather than having to be stolen, and mixing in a
## microsecond clock only narrows the search. Crypto has no such property, and
## 32 bytes is past guessing.
func _gen_token() -> String:
	return Crypto.new().generate_random_bytes(32).hex_encode()


# ── API handlers ──────────────────────────────────────────────────────────────

func _handle_list(peer: StreamPeerTCP, rel: String) -> void:
	# Virtual top level: list each named root as a folder.
	if rel.is_empty():
		var names: Array[String] = []
		for k: String in _roots().keys():
			names.append(k)
		names.sort()
		_send_text(peer, 200, "application/json", JSON.stringify({"dirs": names, "files": []}))
		return
	var abs_path := _resolve(rel)
	if abs_path.is_empty():
		_send_text(peer, 403, "application/json", '{"error":"forbidden"}')
		return
	var dir := DirAccess.open(abs_path)
	if not dir:
		# There but shut: its parent lists it, yet the app may not go in.
		if DirAccess.dir_exists_absolute(abs_path):
			push_warning("[WebFileServer] access: %s is locked (%s)" % [abs_path, _mode_text(abs_path)])
			_send_text(peer, 403, "application/json", JSON.stringify({"error": "locked", "problem": "locked"}))
			return
		_send_text(peer, 404, "application/json", '{"error":"not found"}')
		return

	var dirs: Array = []
	var files: Array = []
	# On Android, open() only asks whether the folder EXISTS (DirAccessJAndroid's
	# change_dir); a folder the app may not read fails here instead, and an
	# unchecked failure listed it as EMPTY -- the "my ROMs are not there" folder a
	# file manager made, shown as an empty folder that merely could not be written.
	var list_err := dir.list_dir_begin()
	if list_err != OK:
		push_warning("[WebFileServer] access: %s cannot be listed (%s, %s): locked"
			% [abs_path, error_string(list_err), _mode_text(abs_path)])
		_send_text(peer, 403, "application/json", JSON.stringify({"error": "locked", "problem": "locked"}))
		return
	var entry_name := dir.get_next()
	while entry_name != "":
		if not entry_name.begins_with("."):
			var p := abs_path.path_join(entry_name)
			if dir.current_is_dir():
				dirs.append({"name": entry_name, "problem": _logged_problem(p, true)})
			else:
				var fa := FileAccess.open(p, FileAccess.READ)
				var size := fa.get_length() if fa else 0
				files.append({"name": entry_name, "size": size, "problem": _logged_problem(p, false)})
		entry_name = dir.get_next()
	dir.list_dir_end()

	var by_name := func(a: Dictionary, b: Dictionary) -> bool: return a["name"] < b["name"]
	dirs.sort_custom(by_name)
	files.sort_custom(by_name)
	# The named roots are the app's own; only a folder below one can be someone else's.
	var here := "" if _is_root_base(abs_path) else _logged_problem(abs_path, true)
	var reply := {"dirs": dirs, "files": files, "problem": here}
	_add_rom_notes(reply, abs_path)
	_send_text(peer, 200, "application/json", JSON.stringify(reply))


## Under roms/: what the library will make of each entry (RomFolderNotes), so a
## file that will never show in the app says so where it was put. Adds "note" to
## the entries that have one and "rom" {system, exts, here} to the reply.
func _add_rom_notes(reply: Dictionary, abs_path: String) -> void:
	var names_of := func(rows: Array) -> Array:
		return rows.map(func(r: Dictionary) -> String: return str(r["name"]))
	var roms_root := RomLibrary.default_roms_root()
	var info := RomFolderNotes.describe(roms_root, abs_path,
		names_of.call(reply["dirs"]), names_of.call(reply["files"]),
		RomFolderNotes.romm_owned(RomFolderNotes.systemid_at(roms_root, abs_path)))
	if info.is_empty():
		return
	var notes: Dictionary = info["notes"]
	for key: String in ["dirs", "files"]:
		for row: Dictionary in reply[key]:
			if notes.has(row["name"]):
				row["note"] = notes[row["name"]]
	reply["rom"] = {"system": info["system"], "exts": info["exts"], "here": info["here"]}
	if not notes.is_empty() or not str(info["here"]).is_empty():
		print("[WebFileServer] roms: %s -> %d note(s)%s" % [abs_path, notes.size(),
			"" if str(info["here"]).is_empty() else ", folder " + str(info["here"])])


## What stops the app using `path`, or "" when nothing does. Godot cannot say who
## OWNS a file, so this asks the only question that matters by trying it:
##   "locked"     a folder the app cannot open or LIST (made 0700 by another app or
##                adb): whatever is in it is hidden from the app
##   "read_only"  a folder it can list but not create files in, or a file it cannot change
##   "unreadable" a file it can see by name but cannot open
## A folder is proved writable by writing, as DataPaths.validate() proves a data
## root: the mode bits cannot be read against an owner we cannot learn. Opening a
## file READ_WRITE neither creates nor truncates it.
## A folder is proved listable by starting a listing: on Android open() succeeds
## for any folder that exists (DirAccessJAndroid only checks existence), and only
## list_dir_begin() meets the permission, so a file manager's 0700 folder used to
## pass as "read_only" and show as empty (measured on a Quest 3, 2026-11-09).
static func access_problem(path: String, is_dir: bool) -> String:
	if is_dir:
		var d := DirAccess.open(path)
		if d == null:
			return "locked"
		if d.list_dir_begin() != OK:
			return "locked"
		d.list_dir_end()
		var probe := path.path_join(".retroxr_write_test")
		var f := FileAccess.open(probe, FileAccess.WRITE)
		if f == null:
			return "read_only"
		f.close()
		DirAccess.remove_absolute(probe)
		return ""
	var r := FileAccess.open(path, FileAccess.READ)
	if r == null:
		return "unreadable"
	r.close()
	var w := FileAccess.open(path, FileAccess.READ_WRITE)
	if w == null:
		return "read_only"
	w.close()
	return ""


## access_problem(), logged when it finds one. A listing is one request a click,
## so this is never a per-frame path.
func _logged_problem(path: String, is_dir: bool) -> String:
	var problem := access_problem(path, is_dir)
	if not problem.is_empty():
		push_warning("[WebFileServer] access: %s is %s (%s)" % [path, problem, _mode_text(path)])
	return problem


## The mode bits, for the log line: evidence of who made it, never the verdict.
static func _mode_text(path: String) -> String:
	if OS.get_name() == "Windows":
		return "no unix mode on Windows"
	return "mode %o" % FileAccess.get_unix_permissions(path)


## Begin a streaming upload, or answer the request outright when it cannot start.
##
## The reading itself is WebUploadStream's; this only resolves the destination
## and turns a refusal into a reply.
func _start_upload_stream(conn: Dictionary, rel: String, headers: Dictionary,
							body_so_far: PackedByteArray) -> void:
	var peer := conn["peer"] as StreamPeerTCP
	var abs_path := _resolve(rel)
	if abs_path.is_empty():
		print("[WebFileServer] upload refused, outside the roots: '%s'" % rel)
		_send_text(peer, 403, "application/json", '{"error":"forbidden"}')
		return
	var us := WebUploadStream.open(abs_path, str(headers.get("content-type", "")),
		int(headers.get("content-length", "0")), body_so_far)
	if us == null:
		print("[WebFileServer] upload refused, no multipart boundary: %s" % abs_path)
		_send_text(peer, 400, "application/json", '{"error":"no boundary"}')
		return
	conn["us"] = us


## Hand the next chunk to the reader. True once it has answered and the
## connection can be closed.
func _feed_upload_stream(conn: Dictionary, new_data: PackedByteArray) -> bool:
	var us := conn["us"] as WebUploadStream
	var status := us.feed(new_data)
	_upload_progress = us.progress()
	if status != WebUploadStream.Status.DONE:
		return false
	_send_text(conn["peer"] as StreamPeerTCP, us.code, "application/json", us.body)
	return true


func _handle_download(peer: StreamPeerTCP, rel: String) -> void:
	var abs_path := _resolve(rel)
	if abs_path.is_empty() or _is_root_base(abs_path):
		print("[WebFileServer] download refused, outside the roots: '%s'" % rel)
		_send_text(peer, 403, "application/json", '{"error":"forbidden"}')
		return
	var f := FileAccess.open(abs_path, FileAccess.READ)
	if not f:
		print("[WebFileServer] download failed, cannot open %s (%s)"
				% [abs_path, error_string(FileAccess.get_open_error())])
		_send_text(peer, 404, "text/plain", "Not Found")
		return
	var data := f.get_buffer(f.get_length())
	f.close()
	var filename := abs_path.get_file()
	var hdr := "HTTP/1.1 200 OK\r\nContent-Type: application/octet-stream\r\nContent-Disposition: attachment; filename=\"%s\"\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" \
			   % [filename, data.size()]
	peer.put_data(hdr.to_utf8_buffer())
	peer.put_data(data)
	print("[WebFileServer] Downloaded: %s (%d bytes)" % [abs_path, data.size()])


func _handle_delete(peer: StreamPeerTCP, rel: String) -> void:
	var abs_path := _resolve(rel)
	if abs_path.is_empty() or _is_root_base(abs_path):
		print("[WebFileServer] delete refused, outside the roots or a root: '%s'" % rel)
		_send_text(peer, 403, "application/json", '{"error":"forbidden"}')
		return
	var was_dir := DirAccess.dir_exists_absolute(abs_path)
	var err := remove_tree(abs_path) if was_dir else DirAccess.remove_absolute(abs_path)
	if err == OK:
		print("[WebFileServer] Deleted %s: %s" % ["folder" if was_dir else "file", abs_path])
		_send_text(peer, 200, "application/json", '{"ok":true}')
	else:
		push_error("[WebFileServer] delete failed for %s: %s" % [abs_path, error_string(err)])
		_send_text(peer, 500, "application/json",
				   '{"error":"delete failed","code":%d}' % err)


## Deletes a folder and everything in it. A linked folder is unlinked, never
## walked: what it points at may be outside the roots. Carries on past a failure
## and returns the first one, so whatever can go does.
static func remove_tree(path: String) -> Error:
	var dir := DirAccess.open(path)
	if dir == null:
		return DirAccess.get_open_error()
	if dir.is_link(path):
		return DirAccess.remove_absolute(path)
	dir.include_hidden = true
	var first := OK
	for f: String in dir.get_files():
		var e := DirAccess.remove_absolute(path.path_join(f))
		if first == OK and e != OK:
			first = e
	for d: String in dir.get_directories():
		var e := remove_tree(path.path_join(d))
		if first == OK and e != OK:
			first = e
	var e := DirAccess.remove_absolute(path)
	return first if first != OK else e


## Creates one folder, `name`, inside the folder `rel`.
##
## `name` is a single path segment. A separator, a dot name or a character
## Windows refuses is turned away rather than cleaned up: unlike an upload there
## is no file to save, so a 400 the page can show beats a folder named something
## the player did not type. A leading dot is refused too, because _handle_list
## hides dot entries and the new folder would vanish the moment it was made.
func _handle_mkdir(peer: StreamPeerTCP, rel: String, name: String) -> void:
	var parent := _resolve(rel)
	if parent.is_empty():
		# Covers the virtual top level too: a folder there would be a new root.
		print("[WebFileServer] mkdir refused, parent outside the roots: '%s'" % rel)
		_send_text(peer, 403, "application/json", '{"error":"forbidden"}')
		return
	var bad := mkdir_name_problem(name)
	if not bad.is_empty():
		print("[WebFileServer] mkdir refused, %s: '%s'" % [bad, name])
		_send_text(peer, 400, "application/json", JSON.stringify({"error": bad}))
		return
	var target := parent.path_join(name.strip_edges()).simplify_path()
	# Defence in depth: the name check already rules out every way out of parent.
	if not target.begins_with(parent + "/"):
		push_error("[WebFileServer] mkdir rejected escaping path: %s" % target)
		_send_text(peer, 403, "application/json", '{"error":"forbidden"}')
		return
	if DirAccess.dir_exists_absolute(target) or FileAccess.file_exists(target):
		print("[WebFileServer] mkdir refused, already exists: %s" % target)
		_send_text(peer, 409, "application/json", '{"error":"already exists"}')
		return
	var err := DirAccess.make_dir_absolute(target)
	if err != OK:
		push_error("[WebFileServer] mkdir failed for %s: %s" % [target, error_string(err)])
		_send_text(peer, 500, "application/json",
				   '{"error":"mkdir failed","code":%d}' % err)
		return
	print("[WebFileServer] Created folder: %s" % target)
	_send_text(peer, 201, "application/json", '{"ok":true}')


## Why `name` cannot be a new folder's name, or "" when it can.
static func mkdir_name_problem(name: String) -> String:
	name = name.strip_edges()
	if name.is_empty():
		return "empty name"
	if name.begins_with("."):
		return "name starts with a dot"
	if name.length() > 255:
		return "name too long"
	for ch in name:
		if ch in "/\\<>:\"|?*" or ch.unicode_at(0) < 32:
			return "name contains '%s'" % ch.c_escape()
	return ""


## The engine's own log file (user://logs/godot.log unless the project moves it),
## either shown in the page or sent as an attachment. File logging is off by
## default on mobile, so project.godot switches it on for every platform.
## `from` is a byte offset the page already has: only what follows it is sent,
## with X-Log-Size giving the next offset. A `from` past the end means the file
## was replaced (a new run), so X-Log-Reset tells the page to start over.
func _handle_log(peer: StreamPeerTCP, download: bool, from: int = 0) -> void:
	var log_path := ProjectSettings.globalize_path(
			ProjectSettings.get_setting("debug/file_logging/log_path", "user://logs/godot.log"))
	var f := FileAccess.open(log_path, FileAccess.READ)
	if not f:
		_send_text(peer, 404, "text/plain", "No log file at " + log_path)
		return
	var size := f.get_length()
	if not download:
		var reset := from > size
		var start_at := 0 if reset else maxi(from, 0)
		f.seek(start_at)
		var tail := f.get_buffer(size - start_at)
		f.close()
		var hdr_tail := "HTTP/1.1 200 OK\r\nContent-Type: text/plain; charset=utf-8\r\nContent-Length: %d\r\nX-Log-Size: %d\r\nX-Log-Reset: %d\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n" \
				% [tail.size(), size, 1 if reset else 0]
		peer.put_data(hdr_tail.to_utf8_buffer())
		peer.put_data(tail)
		return
	var data := f.get_buffer(size)
	f.close()
	var filename := "retroxr-%s.log" % Time.get_datetime_string_from_system().replace(":", "-")
	var hdr := "HTTP/1.1 200 OK\r\nContent-Type: text/plain; charset=utf-8\r\nContent-Disposition: attachment; filename=\"%s\"\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" \
			   % [filename, data.size()]
	peer.put_data(hdr.to_utf8_buffer())
	peer.put_data(data)


# ── Helpers ───────────────────────────────────────────────────────────────────

## Maps a URL path ("<root>/sub/dir") to an absolute path, confined to that named
## root. Returns "" for the virtual top level (no single root) or on a bad/escaping
## path. Callers that must reject the top level check `is_empty()`.
func _resolve(rel: String) -> String:
	if rel.is_empty():
		return ""  # virtual root has no single filesystem path
	var decoded := rel.uri_decode()
	var slash := decoded.find("/")
	var root_name := decoded.substr(0, slash) if slash != -1 else decoded
	var remainder := decoded.substr(slash + 1) if slash != -1 else ""
	var roots := _roots()
	if not roots.has(root_name):
		return ""
	var base: String = roots[root_name]
	if remainder.is_empty():
		return base
	var abs_path := (base + "/" + remainder).simplify_path()
	# The separator is load-bearing. A bare begins_with(base) also accepts a
	# SIBLING whose name merely starts with the root's — "…/retroxr/../retroxr_evil
	# /secret" simplifies to "…/retroxr_evil/secret", which passed the old check
	# and served a file from outside the root to any PIN-authed client on the LAN.
	# Comparing against base + "/" confines it, and the equality keeps the root
	# directory itself resolvable.
	if abs_path == base or abs_path.begins_with(base + "/"):
		return abs_path
	return ""


## True if `abs_path` is one of the named-root base directories (never deletable/downloadable).
func _is_root_base(abs_path: String) -> bool:
	for base: String in _roots().values():
		if abs_path == base:
			return true
	return false


func _parse_query(s: String) -> Dictionary:
	var params: Dictionary = {}
	for pair in s.split("&"):
		var eq := pair.find("=")
		if eq != -1:
			params[pair.substr(0, eq).uri_decode()] = pair.substr(eq + 1).uri_decode()
	return params



func _send_text(peer: StreamPeerTCP, code: int, content_type: String, body: String) -> void:
	var body_bytes := body.to_utf8_buffer()
	var status_map := {
		200: "OK", 201: "Created", 400: "Bad Request", 401: "Unauthorized",
		403: "Forbidden", 404: "Not Found", 409: "Conflict", 500: "Internal Server Error"
	}
	var status: String = status_map.get(code, "Unknown")
	var hdr := "HTTP/1.1 %d %s\r\nContent-Type: %s; charset=utf-8\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" \
			   % [code, status, content_type, body_bytes.size()]
	peer.put_data(hdr.to_utf8_buffer())
	peer.put_data(body_bytes)


# ── Embedded HTML UI ──────────────────────────────────────────────────────────

const _LOGIN_HTML := """<!DOCTYPE html>
<html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>RetroXR Files — Sign in</title><style>
*{box-sizing:border-box;margin:0;padding:0}
body{font-family:monospace;background:#111;color:#ccc;min-height:100vh;
     display:flex;align-items:center;justify-content:center;padding:16px}
.card{background:#181820;border:1px solid #222;border-radius:10px;padding:28px;width:280px;text-align:center}
h1{color:#8af;font-size:20px;margin-bottom:6px}
p{color:#666;font-size:13px;margin-bottom:18px}
input{width:100%;font-family:monospace;font-size:28px;text-align:center;letter-spacing:12px;
      background:#111;color:#8af;border:1px solid #333;border-radius:6px;padding:10px 0;margin-bottom:14px}
input:focus{outline:none;border-color:#8af}
button{width:100%;border:none;padding:11px;border-radius:6px;cursor:pointer;font-size:15px;
       background:#245;color:#8cf}
button:hover{background:#367}
#er{color:#f88;font-size:13px;min-height:18px;margin-top:10px}
</style></head><body>
<form class="card" id="f">
<h1>RetroXR Files</h1>
<p>Enter the 4-digit PIN shown in the headset options.</p>
<input id="pin" type="tel" inputmode="numeric" pattern="[0-9]*" maxlength="4" autocomplete="off" placeholder="••••" autofocus>
<button type="submit">Sign in</button>
<div id="er"></div>
</form>
<script>
var f=document.getElementById('f'),pin=document.getElementById('pin'),er=document.getElementById('er');
pin.addEventListener('input',function(){pin.value=pin.value.replace(/[^0-9]/g,'').slice(0,4);er.textContent='';});
f.addEventListener('submit',function(e){
  e.preventDefault();
  if(pin.value.length!=4){er.textContent='Enter 4 digits.';return;}
  fetch('/api/login',{method:'POST',headers:{'Content-Type':'application/json'},
    body:JSON.stringify({pin:pin.value})}).then(function(r){
    if(r.ok){location.reload();}
	else{er.textContent='Incorrect PIN.';pin.value='';pin.focus();}
  }).catch(function(){er.textContent='Connection error.';});
});
</script></body></html>"""

const _HTML := """<!DOCTYPE html>
<html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>RetroXR Files</title><style>
*{box-sizing:border-box;margin:0;padding:0}
body{font-family:monospace;background:#111;color:#ccc;padding:16px}
h1{color:#8af;margin:0;font-size:20px}
#hd{display:flex;align-items:center;justify-content:space-between;gap:12px;margin-bottom:12px}
/* The path, and + Folder at its end: a new folder goes into the folder this names. */
#pr{display:flex;align-items:center;justify-content:space-between;gap:10px;margin-bottom:14px}
#bc{font-size:14px;min-width:0;overflow-wrap:anywhere}
#mk{margin:0;padding:4px 10px;font-size:13px;flex:none}
#bc a{color:#8af;cursor:pointer;text-decoration:none}
#bc a:hover{text-decoration:underline}
.sep{color:#444;margin:0 4px}
#dz{border:2px dashed #444;border-radius:8px;padding:18px;margin-bottom:10px;
    color:#666;text-align:center;font-size:14px;transition:border-color .15s,color .15s}
#dz.over{border-color:#8af;color:#8af}
.pk{color:#8cf;cursor:pointer;text-decoration:underline}
.pk:hover{color:#adf}
#st{min-height:18px;font-size:13px;color:#8f8;margin-bottom:10px}
table{width:100%;border-collapse:collapse}
tr{border-bottom:1px solid #1c1c1c}
tr:hover{background:#161626}
td{padding:9px 6px;font-size:14px;vertical-align:middle}
.ic{width:24px}
.nm{word-break:break-all}
.dn{color:#8af;cursor:pointer}
.dn:hover{text-decoration:underline}
.sz{color:#555;text-align:right;width:80px;white-space:nowrap}
.ac{text-align:right;width:84px;white-space:nowrap}
button{border:none;padding:3px 8px;border-radius:3px;cursor:pointer;font-size:13px}
.dl{background:#050;color:#8f8}
.dl:hover{background:#070}
.rm{background:#500;color:#f88}
.rm:hover{background:#800}
#st.err{color:#f88}
.lb{background:#245;color:#8cf;padding:7px 12px;font-size:14px;margin-right:6px}
.lb:hover{background:#367}
#warn{display:none;background:#600;border:3px solid #f33;border-radius:8px;padding:16px;
      margin-bottom:12px;color:#fff;font-size:15px;line-height:1.5}
#warn b{display:block;color:#fdd;font-size:22px;margin-bottom:6px}
tr.bad{background:#3a0a0a}
tr.bad:hover{background:#4a0d0d}
.why{display:block;color:#f88;font-size:13px;margin-top:3px;word-break:normal}
#rom{display:none;background:#14202c;border:1px solid #2b4560;border-radius:6px;padding:8px 12px;
     margin-bottom:12px;color:#9cf;font-size:13px;line-height:1.5}
#rom b{color:#cdf}
#rom .hint{color:#fc6}
.note{display:block;color:#fc6;font-size:13px;margin-top:3px;word-break:normal}
/* The game log is the whole app's, not the folder's: a panel over the page,
   opened from the header, so it never sits at the end of a long folder. */
#lgp{display:none;position:fixed;top:0;right:0;bottom:0;width:min(760px,100%);z-index:10;
     background:#0b0b0f;border-left:1px solid #2b3a4a;box-shadow:-8px 0 24px rgba(0,0,0,.6);
     flex-direction:column}
#lgp.open{display:flex}
#lgh{display:flex;align-items:center;gap:8px;padding:12px 14px;border-bottom:1px solid #222}
#lgh b{color:#8af;font-size:16px;flex:1}
#lgh .live{color:#6c6;font-size:12px;font-weight:normal;margin-left:8px}
#lg{flex:1;margin:0;padding:10px 14px;font-size:12px;color:#aaa;overflow:auto;
    white-space:pre-wrap;word-break:break-all}
</style></head><body>
<div id="hd"><h1>RetroXR Files</h1><button class="lb" id="lg_show">Game log</button></div>
<div id="pr"><div id="bc"></div><button class="lb" id="mk">+ Folder</button></div>
<div id="warn"></div>
<div id="rom"></div>
<div id="dz">Drop files or a folder here &nbsp;·&nbsp;
<label class="pk">choose files<input type="file" id="pf_files" multiple hidden></label> &nbsp;·&nbsp;
<label class="pk">choose folder<input type="file" id="pf_dir" webkitdirectory hidden></label></div>
<div id="st"></div>
<div id="pb" style="display:none;height:8px;background:#222;border-radius:4px;margin-bottom:10px;overflow:hidden"><div id="pf" style="height:100%;width:0%;background:#8af;border-radius:4px;transition:width .15s"></div></div>
<table><tbody id="tb"></tbody></table>
<div id="lgp"><div id="lgh"><b>Game log<span class="live">● live</span></b>
<button class="lb" id="lg_save">Save</button><button class="lb" id="lg_close">Close</button></div>
<pre id="lg"></pre></div>
<script>
var cur='';
function fmt(b){
  if(b<1024)return b+' B';
  if(b<1048576)return (b/1024).toFixed(1)+' KB';
  if(b<1073741824)return (b/1048576).toFixed(1)+' MB';
  return (b/1073741824).toFixed(2)+' GB';
}
function esc(s){var d=document.createElement('div');d.textContent=s;return d.innerHTML;}
function parent_of(p){var i=p.lastIndexOf('/');return i>0?p.substring(0,i):'';}
function go(p,push){
  cur=p;
  if(push===false)history.replaceState({path:p},'',location.pathname);
  else history.pushState({path:p},'',location.pathname);
  var bc=document.getElementById('bc');
  var parts=p?p.split('/').filter(Boolean):[];
  var h='<a data-nav="">root</a>';
  var acc='';
  // No leading slash: the server reads the first segment as the root's name.
  parts.forEach(function(s){acc+=(acc?'/':'')+s;h+='<span class="sep">/</span><a data-nav="'+acc+'">'+esc(s)+'</a>';});
  bc.innerHTML=h;
  // The top level lists the named roots; a folder can only go inside one.
  document.getElementById('mk').style.display=p?'':'none';
  fetch('/api/list?path='+encodeURIComponent(p)).then(function(r){
    if(r.status==401){location.reload();return null;}
    return r.json();
  }).then(function(d){if(d)draw(d);});
}
// The Back button should step up the file-nav path visited, not leave the
// page — replay the path the browser stored instead of pushing a new entry.
window.addEventListener('popstate',function(e){go(e.state?e.state.path:'',false);});
// What the server's access check found, in words. Another app (usually a file
// manager) or adb made the entry under its own owner; RetroXR cannot change that,
// so the only fix is to delete it there and put it back through this page.
var WHY={
  locked:'RetroXR cannot see inside this folder, so nothing in it shows up in the app. Another app (a file manager?) created it under its own owner.',
  read_only:'RetroXR cannot write here. Another app (a file manager?) created it under its own owner.',
  unreadable:'RetroXR cannot read this file. Another app (a file manager?) created it under its own owner.'
};
var FIX='Delete it with the app that made it, then upload it again from this page.';
function why(p){return p?'<span class="why">⚠ '+WHY[p]+'</span>':'';}
// What the ROM library will make of an entry under roms/ (RomFolderNotes). Advice,
// not an error: the file is kept, it just will not show in the app as it stands.
var SYS='';
var NOTE={
  unknown_folder:function(){return 'RetroXR has no system for this folder name, so nothing in it shows in the app.';},
  not_listed:function(){return 'Will not show in '+SYS+': it does not take this file type.';},
  not_scanned:function(){return 'Will not show in '+SYS+': RetroXR only looks at files directly in the system folder, not in folders inside it.';},
  loose:function(){return 'Will not show in the app: put it in a system folder (roms/snes, roms/gba, …).';}
};
function note(n){return n&&NOTE[n]?'<span class="note">ⓘ '+NOTE[n]()+'</span>':'';}
function drawRom(d){
  var r=document.getElementById('rom'),info=d.rom;
  SYS=info&&info.system?info.system:'this system';
  if(!info||(!info.system&&!info.here)){r.style.display='none';return;}
  var h='';
  if(info.system)h+='<b>'+esc(info.system)+'</b> takes: '+info.exts.map(function(e){return '.'+esc(e);}).join(' ');
  if(info.here)h+=(h?'<br>':'')+'<span class="hint">ⓘ '+NOTE[info.here]()+'</span>';
  r.innerHTML=h;r.style.display='block';
}
function draw(d){
  drawRom(d);
  var w=document.getElementById('warn');
  var bad=(d.dirs||[]).concat(d.files||[]).filter(function(e){return e.problem;}).length;
  if(d.problem){
	w.innerHTML='<b>⚠ THIS FOLDER IS BROKEN FOR RETROXR</b>'+WHY[d.problem]+'<br>'+FIX;
	w.style.display='block';
  }else if(bad){
	w.innerHTML='<b>⚠ '+bad+' ITEM'+(bad>1?'S':'')+' HERE '+(bad>1?'ARE':'IS')+' BROKEN FOR RETROXR</b>Marked in red below. '+(bad>1?'Delete each one with the app that made it, then upload them again from this page.':FIX);
	w.style.display='block';
  }else{w.style.display='none';}
  var tb=document.getElementById('tb');
  var h='';
  if(cur){h+='<tr><td class="ic">📁</td><td class="nm dn" data-nav="'+esc(parent_of(cur))+'">..</td><td class="sz"></td><td class="ac"></td></tr>';}
  (d.dirs||[]).forEach(function(e){
	// The top level lists the named roots as bare names.
	var n=typeof e==='string'?e:e.name,cp=cur?cur+'/'+n:n;
	h+='<tr'+(e.problem?' class="bad"':'')+'><td class="ic">'+(e.problem?'⚠':'📁')+'</td><td class="nm"><span class="dn" data-nav="'+esc(cp)+'">'+esc(n)+'</span>'+why(e.problem)+note(e.note)+'</td><td class="sz">—</td><td class="ac">'+(cur?'<button class="rm" data-del="'+esc(cp)+'" data-dir="1">✕</button>':'')+'</td></tr>';
  });
  (d.files||[]).forEach(function(f){
	var fp=cur?cur+'/'+f.name:f.name;
	h+='<tr'+(f.problem?' class="bad"':'')+'><td class="ic">'+(f.problem?'⚠':'📄')+'</td><td class="nm">'+esc(f.name)+why(f.problem)+note(f.note)+'</td><td class="sz">'+fmt(f.size)+'</td><td class="ac"><button class="dl" data-dl="'+esc(fp)+'">↓</button> <button class="rm" data-del="'+esc(fp)+'">✕</button></td></tr>';
  });
  if(!h)h='<tr><td colspan="4" style="color:#333;padding:20px;text-align:center">Empty</td></tr>';
  tb.innerHTML=h;
}
document.addEventListener('click',function(e){
  if(e.target.hasAttribute('data-nav'))go(e.target.getAttribute('data-nav'));
  if(e.target.hasAttribute('data-dl')){
	window.location='/api/download?path='+encodeURIComponent(e.target.getAttribute('data-dl'));
  }
  if(e.target.hasAttribute('data-del')){
	var p=e.target.getAttribute('data-del'),n=p.split('/').pop();
	var dir=e.target.hasAttribute('data-dir');
	if(!confirm(dir?'Delete the folder '+n+' and everything in it?':'Delete '+n+'?'))return;
	st.className='';
	fetch('/api/delete?path='+encodeURIComponent(p),{method:'DELETE'}).then(function(r){
	  if(r.status==401){location.reload();return;}
	  if(r.ok)st.textContent='Deleted '+n;
	  else{st.className='err';st.textContent='Could not delete '+n+(dir?' (some of it may be gone)':'');}
	  go(cur,false);
	}).catch(function(){st.className='err';st.textContent='Could not delete '+n;});
  }
});
var dz=document.getElementById('dz');
var st=document.getElementById('st');
document.getElementById('mk').addEventListener('click',function(){
  var n=prompt('New folder name:');
  if(n===null)return;
  n=n.trim();
  if(!n)return;
  st.className='';
  fetch('/api/mkdir?path='+encodeURIComponent(cur)+'&name='+encodeURIComponent(n),{method:'POST'}).then(function(r){
    if(r.status==401){location.reload();return;}
    return r.json().then(function(d){
      if(r.ok){st.textContent='Created folder '+n;go(cur,false);}
      else{st.className='err';st.textContent='Could not create '+n+': '+(d.error||r.status);}
    });
  }).catch(function(){st.className='err';st.textContent='Could not create '+n;});
});
var pb=document.getElementById('pb');
var pf=document.getElementById('pf');
// Upload a list of {file,path} items sequentially, sending each item's relative
// path as the multipart filename so folder structure is recreated on the server.
function uploadItems(items){
  var i=0;
  st.className='';
  function next(){
	if(i>=items.length){
	  st.textContent='Done \u2014 uploaded '+items.length+' file(s).';
	  pb.style.display='none';pf.style.width='0%';go(cur,false);return;
	}
	var it=items[i],nm=it.path||it.file.name;
	st.textContent='Uploading '+(i+1)+' of '+items.length+': '+nm;
	pb.style.display='block';pf.style.width='0%';
	var fd=new FormData();
	fd.append('file',it.file,it.path||it.file.name);
	var xhr=new XMLHttpRequest();
	xhr.upload.onprogress=function(ev){
	  if(ev.lengthComputable){
		var pct=Math.round(ev.loaded/ev.total*100);
		pf.style.width=pct+'%';
		st.textContent='Uploading '+(i+1)+' of '+items.length+': '+nm+' ('+pct+'%)';
	  }
	};
	xhr.onload=function(){pf.style.width='100%';i++;next();};
	xhr.onerror=function(){st.textContent='Error uploading '+nm;i++;next();};
	xhr.open('POST','/api/upload?path='+encodeURIComponent(cur));
	xhr.send(fd);
  }
  if(items.length)next();else st.textContent='Nothing to upload.';
}
// A <input type=file> selection (plain files, or a webkitdirectory folder whose
// files carry webkitRelativePath) \u2192 {file,path} items.
function itemsFromInput(inp){
  var out=[],fs=inp.files;
  for(var k=0;k<fs.length;k++)out.push({file:fs[k],path:fs[k].webkitRelativePath||fs[k].name});
  return out;
}
document.getElementById('pf_files').addEventListener('change',function(e){uploadItems(itemsFromInput(e.target));e.target.value='';});
document.getElementById('pf_dir').addEventListener('change',function(e){uploadItems(itemsFromInput(e.target));e.target.value='';});
// Recursively walk a dropped FileSystemEntry, collecting {file,path} into out.
function walkEntry(entry,prefix,out){
  return new Promise(function(resolve){
	if(entry.isFile){
	  entry.file(function(f){out.push({file:f,path:prefix+entry.name});resolve();},function(){resolve();});
	}else if(entry.isDirectory){
	  var reader=entry.createReader(),kids=[];
	  (function read(){
		reader.readEntries(function(ents){
		  if(!ents.length){
			Promise.all(kids.map(function(c){return walkEntry(c,prefix+entry.name+'/',out);})).then(resolve);
			return;
		  }
		  kids=kids.concat(Array.prototype.slice.call(ents));
		  read();
		},function(){resolve();});
	  })();
	}else{resolve();}
  });
}
dz.addEventListener('dragover',function(e){e.preventDefault();dz.classList.add('over');});
dz.addEventListener('dragleave',function(){dz.classList.remove('over');});
dz.addEventListener('drop',function(e){
  e.preventDefault();dz.classList.remove('over');
  var dt=e.dataTransfer,its=dt.items;
  // Prefer the entry API so a dropped folder keeps its structure. getAsEntry must
  // be called synchronously here \u2014 the item list is invalidated after this handler.
  if(its&&its.length&&its[0].webkitGetAsEntry){
	var entries=[];
	for(var k=0;k<its.length;k++){var en=its[k].webkitGetAsEntry();if(en)entries.push(en);}
	if(entries.length){
	  var out=[];
	  st.textContent='Reading folder\u2026';
	  Promise.all(entries.map(function(en){return walkEntry(en,'',out);})).then(function(){uploadItems(out);});
	  return;
	}
  }
  // Fallback: flat file list (older browsers / plain file drops).
  var files=dt.files,out=[];
  for(var k=0;k<files.length;k++)out.push({file:files[k],path:files[k].webkitRelativePath||files[k].name});
  uploadItems(out);
});
// Game log: Show toggles a panel that follows the log live — every second it
// asks for the bytes past what it has and appends them, staying pinned to the
// bottom unless the reader has scrolled up. Save downloads the whole file.
var lg=document.getElementById('lg'),lgs=document.getElementById('lg_show');
var lgOff=0,lgTimer=null,lgBusy=false;
function lgPoll(){
  if(lgBusy)return;lgBusy=true;
  fetch('/api/log?from='+lgOff).then(function(r){
	if(r.status==401){location.reload();return null;}
	var sz=parseInt(r.headers.get('X-Log-Size')||'0',10),reset=r.headers.get('X-Log-Reset')=='1';
	return r.text().then(function(t){return {t:t,sz:sz,reset:reset};});
  }).then(function(d){
	lgBusy=false;if(!d)return;
	var atEnd=lg.scrollTop+lg.clientHeight>=lg.scrollHeight-20;
	if(d.reset||lgOff==0)lg.textContent='';
	if(d.t)lg.textContent+=d.t;
	if(!lg.textContent)lg.textContent='(log is empty)';
	lgOff=d.sz;
	if(atEnd)lg.scrollTop=lg.scrollHeight;
  }).catch(function(){lgBusy=false;});
}
var lgp=document.getElementById('lgp');
function lgClose(){lgp.classList.remove('open');clearInterval(lgTimer);lgTimer=null;}
lgs.addEventListener('click',function(){
  if(lgp.classList.contains('open')){lgClose();return;}
  lgp.classList.add('open');lg.textContent='Loading…';
  lgOff=0;lgPoll();lgTimer=setInterval(lgPoll,1000);
});
document.getElementById('lg_close').addEventListener('click',lgClose);
document.addEventListener('keydown',function(e){if(e.key=='Escape'&&lgp.classList.contains('open'))lgClose();});
document.getElementById('lg_save').addEventListener('click',function(){window.location='/api/log?download=1';});
go('',false);
</script></body></html>"""
