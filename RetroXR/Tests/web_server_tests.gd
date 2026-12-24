## Web file server self-tests — the request-parsing and path-confinement half of
## WebFileServer, run headless with no socket, no browser and no client.
##
##     "$godot" --headless --path RetroXR res://Tests/web_server_tests.tscn
##     "$godot" --headless --path RetroXR res://Tests/web_server_tests.tscn -- --only=resolve
##
## Exits 0 when everything passes, 1 otherwise, so it can gate a commit.
##
## Why this exists: web_file_server.gd is 816 lines of hand-rolled HTTP — request
## line splitting, multipart upload streaming, a PIN cookie, and a path resolver
## that maps a URL onto the player's real disk — and it had no coverage of any
## kind. The resolver is the part that matters. It is reachable by anything on the
## LAN that has the PIN, and it decides which absolute path a request is allowed
## to read, overwrite or delete, so a mistake there is a security bug rather than
## a cosmetic one. Every `escape/` case below is a path that must NOT resolve.
##
## Nothing here starts the server. `start()` binds a TCP port and spawns a thread;
## a test that did it would be flaky under CI and would prove less than these do,
## because the interesting logic is all reachable directly.
##
## The resolver cases touch no disk at all: it is pure string work against the two
## named roots, and the roots are derived from the statics this asks for
## (server_root(), CoreDownloadManager.default_core_root()) rather than assumed,
## so they hold whatever the player's roots happen to be.
##
## The `upload/` group does write, because staging is the property under test and
## it cannot be observed anywhere but the filesystem. It confines itself to a
## __web_selftest folder under the media root and removes it at both ends.
extends "res://Tests/test_suite.gd"

var _only := ""

var _srv: WebFileServer = null

## The "media" root, as the server itself computes it.
var _media := ""


func _ready() -> void:
	get_tree().create_timer(60.0).timeout.connect(func() -> void:
		print("[test] TIMEOUT")
		_cleanup()
		get_tree().quit(1))

	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			_only = arg.substr(7)

	_srv = WebFileServer.new()
	_media = WebFileServer.server_root()

	if _wants("resolve"):
		_test_resolve_inside_root()
		_test_resolve_rejects_unknown_root()
	if _wants("escape"):
		_test_escape_to_sibling()
		_test_escape_upward()
		_test_escape_encoded()
	if _wants("subpath"):
		_test_safe_subpath()
	if _wants("parse"):
		_test_parse_query()
		_test_cookie()
		_test_extract_pin()
		_test_auth_hardening()
		_test_extract_filename()
		_test_find_bytes()
	if _wants("upload"):
		_test_upload_completes()
		_test_upload_interrupted_keeps_the_original()
	if _wants("mkdir"):
		_test_mkdir_name_rules()
		_test_mkdir_creates_and_refuses()
	if _wants("delete"):
		_test_delete_folder()
	if _wants("access"):
		_test_access_problem()
	if _wants("address"):
		_test_address_text()
	if _wants("romnotes"):
		_test_rom_notes()
		_test_rom_notes_on_the_wire()
	if _wants("carry"):
		await _test_room_change_carry()

	_cleanup()
	_finish()


func _wants(group: String) -> bool:
	return _only.is_empty() or _only == group


func _cleanup() -> void:
	if is_instance_valid(_srv):
		_srv.free()
		_srv = null


## Asserts a URL path resolves to nothing at all. The failure detail prints what
## it DID resolve to, because "" vs "somewhere outside the root" is the whole
## difference between a confined server and an open one.
func _denied(name: String, rel: String) -> void:
	var got: String = _srv._resolve(rel)
	_ok(got.is_empty(), "escape/" + name, "resolved to %s" % got)


# ── The resolver, inside its roots ────────────────────────────────────────────

func _test_resolve_inside_root() -> void:
	_eq(_srv._resolve(""), "", "resolve/the virtual top level has no single path")
	_eq(_srv._resolve("media"), _media, "resolve/a named root resolves to its base")
	_eq(_srv._resolve("media/roms/nes/game.nes"),
		_media + "/roms/nes/game.nes", "resolve/a file under it keeps the root prefix")
	_eq(_srv._resolve("media/roms/my%20game.nes"),
		_media + "/roms/my game.nes", "resolve/a percent-encoded space decodes")
	# Interior traversal that stays inside is legitimate and must still work --
	# a confinement check that rejects every ".." is too blunt and breaks the UI's
	# own "up one directory" link.
	_eq(_srv._resolve("media/roms/../roms/game.nes"),
		_media + "/roms/game.nes", "resolve/traversal that lands back inside is allowed")
	_ok(not _srv._resolve("libretro").is_empty(), "resolve/the second named root resolves too")


func _test_resolve_rejects_unknown_root() -> void:
	_eq(_srv._resolve("etc/passwd"), "", "resolve/an unknown root is refused")
	_eq(_srv._resolve("secret.txt"), "", "resolve/and so is a bare filename")
	# The root name is matched whole, so a name that merely starts with a real
	# one is not a root.
	_eq(_srv._resolve("mediaevil/x"), "", "resolve/a root name is not a prefix match")


# ── The resolver, under attack ────────────────────────────────────────────────

## The case that was live: a bare begins_with(base) also accepts a SIBLING
## directory whose name starts with the root's, so one ".." out and back into
## "<root>_evil" cleared the guard and served a file from outside the root.
func _test_escape_to_sibling() -> void:
	var sibling := _media.get_file() + "_evil"
	_denied("a sibling sharing the root's name prefix",
		"media/../%s/secret.txt" % sibling)
	_denied("the same escape from deeper in",
		"media/roms/../../%s/secret.txt" % sibling)
	_denied("and with the prefix continuing without a separator",
		"media/../%sX/secret.txt" % _media.get_file())


func _test_escape_upward() -> void:
	_denied("a plain walk out of the root", "media/../../secret.txt")
	_denied("a long walk toward the drive root",
		"media/../../../../../../../../Windows/win.ini")
	_denied("a walk out through a real subdirectory",
		"media/roms/../../../etc/passwd")


func _test_escape_encoded() -> void:
	# _resolve percent-decodes BEFORE splitting, so an encoded separator is
	# exactly as dangerous as a literal one and has to be judged after decoding.
	_denied("percent-encoded separators", "media%2F..%2F..%2Fsecret.txt")
	_denied("an encoded traversal after the root", "media/..%2F..%2Fsecret.txt")


# ── Upload filename sanitising ────────────────────────────────────────────────

## A folder upload carries a relative path in each part's filename, so this is
## the other place a client picks where bytes land.
func _test_safe_subpath() -> void:
	_eq(WebUploadStream.safe_subpath("game.nes"), "game.nes", "subpath/a plain name is kept")
	_eq(WebUploadStream.safe_subpath("MyGame/save/data.001"),
		"MyGame/save/data.001", "subpath/a folder path is kept")
	_eq(WebUploadStream.safe_subpath("MyGame\\save\\data.001"),
		"MyGame/save/data.001", "subpath/backslashes become separators")
	_eq(WebUploadStream.safe_subpath("../../etc/passwd"),
		"etc/passwd", "subpath/traversal segments are dropped")
	_eq(WebUploadStream.safe_subpath("MyGame/../../../x.nes"),
		"MyGame/x.nes", "subpath/a traversal in the middle is dropped too")
	_eq(WebUploadStream.safe_subpath("/etc/passwd"),
		"etc/passwd", "subpath/an absolute posix path loses its root")
	_eq(WebUploadStream.safe_subpath("./a/./b"), "a/b", "subpath/single dots are dropped")
	_eq(WebUploadStream.safe_subpath("a//b"), "a/b", "subpath/empty segments collapse")
	_eq(WebUploadStream.safe_subpath("../.."), "", "subpath/nothing usable gives nothing")
	_eq(WebUploadStream.safe_subpath(""), "", "subpath/an empty name gives nothing")


# ── Request parsing ───────────────────────────────────────────────────────────

func _test_parse_query() -> void:
	var q: Dictionary = _srv._parse_query("a=1&b=2")
	_eq(q.get("a", ""), "1", "parse/a query splits into pairs")
	_eq(q.get("b", ""), "2", "parse/and keeps the second")
	var enc: Dictionary = _srv._parse_query("path=roms%2Fmy%20game.nes")
	_eq(enc.get("path", ""), "roms/my game.nes", "parse/values are percent-decoded")
	_eq(_srv._parse_query("").size(), 0, "parse/an empty query is empty")
	# A bare flag has no "=", and the parser skips it rather than storing a null.
	_eq(_srv._parse_query("flag").size(), 0, "parse/a valueless key is skipped")


func _test_cookie() -> void:
	_eq(_srv._cookie("sid=abc123; other=1", "sid"),
		"abc123", "parse/a cookie value is found")
	_eq(_srv._cookie("other=1; sid=abc123", "sid"),
		"abc123", "parse/one later in the header is found too")
	_eq(_srv._cookie("other=1", "sid"),
		"", "parse/a missing cookie is empty")
	_eq(_srv._cookie("", "sid"), "", "parse/an empty header is empty")


## The session token must not be guessable, and the 4-digit PIN must not be
## walkable. 10000 combinations falls to a script in seconds over a LAN.
func _test_auth_hardening() -> void:
	var seen := {}
	for i in 200:
		var tok: String = _srv._gen_token()
		if i == 0:
			_eq(tok.length(), 64, "auth/a token is 32 bytes of hex")
		seen[tok] = true
	_eq(seen.size(), 200, "auth/every token is distinct")

	# randi() is seeded, so a fresh run reproduces its stream. Two independently
	# seeded sequences agreeing would mean the token is derived from one.
	seed(1)
	var first: String = _srv._gen_token()
	seed(1)
	_ok(_srv._gen_token() != first, "auth/tokens do not follow the seeded RNG")

	var who := "10.0.0.5"
	_srv._failures.clear()
	for i in WebFileServer.MAX_PIN_ATTEMPTS - 1:
		_srv._note_failure(who)
	_ok(not _srv._locked_out(who), "auth/a few wrong pins are tolerated")
	_srv._note_failure(who)
	_ok(_srv._locked_out(who), "auth/the attempt limit locks the address out")
	_ok(not _srv._locked_out("10.0.0.6"), "auth/another address is unaffected")
	_srv._failures.clear()

	# A session is only as good as its expiry. The Set-Cookie has always said
	# Max-Age=86400, but that is a request to the browser: what the server
	# enforces is this. Before it did, a token stayed valid for as long as the
	# app ran, and the dictionary holding them only ever grew.
	var saved_pin: String = _srv.pin
	_srv.pin = "1234"
	_srv._sessions.clear()
	var live := "live_token"
	var dead := "dead_token"
	var now := Time.get_unix_time_from_system()
	_srv._sessions[live] = now + WebFileServer.SESSION_SECONDS
	_srv._sessions[dead] = now - 1.0
	var cookie := func(t: String) -> Dictionary:
		return {"cookie": "rvrsession=%s" % t}
	_ok(_srv._is_authed(cookie.call(live)), "auth/a live session is accepted")
	_ok(not _srv._is_authed(cookie.call(dead)), "auth/an expired session is refused")
	_ok(not _srv._sessions.has(dead),
		"auth/and is forgotten rather than checked again")
	_ok(not _srv._is_authed(cookie.call("never_issued")),
		"auth/a token the server never issued is refused")
	_ok(not _srv._is_authed({}), "auth/no cookie at all is refused")

	# _prune_sessions runs when a login is issued, which is the only moment the
	# dictionary can grow.
	_srv._sessions["stale"] = now - 500.0
	_srv._prune_sessions()
	_ok(not _srv._sessions.has("stale"), "auth/pruning drops an expired session")
	_ok(_srv._sessions.has(live), "auth/and keeps a live one")
	# An empty PIN fails CLOSED. It once meant "authentication off", so an owner
	# that forgot to set it served list/download/delete/upload to the whole LAN.
	_srv.pin = ""
	_ok(not _srv._is_authed(cookie.call(live)),
		"auth/an empty pin authorises nothing, even a live session")
	_ok(not _srv.start(), "auth/an empty pin refuses to start the server")
	_ok(not _srv._running, "auth/and leaves it stopped")
	_srv._sessions.clear()
	_srv.pin = saved_pin

	# The PIN guards a directory of the player's ROMs and saves on the LAN, and
	# there are only 10000 of them, so it must at least cost all 10000. randi()
	# is the seeded PRNG _gen_token already refuses for the same reason.
	var cfg := ScraperConfig.new()
	var pins: Dictionary = {}
	var all_in_range := true
	for i in 400:
		var p: int = cfg._random_pin()
		if p < 0 or p >= 10000:
			all_in_range = false
		pins[p] = true
	_ok(all_in_range, "auth/every generated pin is in 0..9999")
	# Distinctness is what a seeded stream would not give across runs; within one
	# run this only catches a generator stuck on a value or a tiny range.
	_ok(pins.size() > 200, "auth/generated pins are spread across the range",
		"got %d distinct in 400 draws" % pins.size())


func _test_extract_pin() -> void:
	_eq(_srv._extract_pin("pin=1234"), "1234", "parse/a form pin is read")
	_eq(_srv._extract_pin("x=1&pin=4321&y=2"),
		"4321", "parse/a pin among other fields is read")
	_eq(_srv._extract_pin("x=1"), "", "parse/no pin field gives nothing")


func _test_extract_filename() -> void:
	_eq(WebUploadStream.extract_filename('Content-Disposition: form-data; name="f"; filename="game.nes"'),
		"game.nes",
		"parse/a multipart filename is read")
	_eq(WebUploadStream.extract_filename('filename="my game.nes"'),
		"my game.nes", "parse/a filename with spaces survives")
	_eq(WebUploadStream.extract_filename('Content-Disposition: form-data; name="f"'),
		"", "parse/no filename gives nothing")


func _test_find_bytes() -> void:
	var hay := "abcdefabc".to_utf8_buffer()
	_eq(WebUploadStream.find_bytes(hay, "def".to_utf8_buffer()),
		3, "parse/a needle is found at its offset")
	_eq(WebUploadStream.find_bytes(hay, "abc".to_utf8_buffer(), 1),
		6, "parse/searching from past it finds the later copy")
	_eq(WebUploadStream.find_bytes(hay, "zzz".to_utf8_buffer()),
		-1, "parse/an absent needle is -1")
	# The multipart reader calls this on every incoming chunk, so a needle longer
	# than what has arrived so far is the normal case, not an edge one.
	_eq(WebUploadStream.find_bytes("ab".to_utf8_buffer(), "abc".to_utf8_buffer()),
		-1, "parse/a needle longer than the haystack is -1")
	_eq(WebUploadStream.find_bytes("xxabc".to_utf8_buffer(), "abc".to_utf8_buffer()),
		2, "parse/a needle at the very end is found")
	_eq(WebUploadStream.find_bytes("aaab".to_utf8_buffer(), "aab".to_utf8_buffer()),
		1, "parse/a false start that overlaps the needle does not hide it")
	_eq(WebUploadStream.find_bytes("xxab".to_utf8_buffer(), "abc".to_utf8_buffer()),
		-1, "parse/a needle cut off by the end is -1")

	# The same answers as the plain scan, on data thick with false starts.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var differ := 0
	for i in 2000:
		var h := PackedByteArray()
		for k in rng.randi_range(0, 40):
			h.append(rng.randi_range(0, 1))
		var n := PackedByteArray()
		for k in rng.randi_range(1, 6):
			n.append(rng.randi_range(0, 1))
		var from := rng.randi_range(0, 5)
		if WebUploadStream.find_bytes(h, n, from) != _plain_find(h, n, from):
			differ += 1
	_eq(differ, 0, "parse/the scan answers as a plain one does")

	# An upload is searched whole, and a scan in GDScript held one of a Quest's
	# three cores for as long as it ran. A ratio, so a slow machine cannot fail it.
	var data := PackedByteArray()
	data.resize(1 << 20)
	for i in range(0, data.size(), 4):
		data.encode_u32(i, rng.randi())
	var term := ("\r\n--" + BOUNDARY).to_utf8_buffer()
	var t0 := Time.get_ticks_usec()
	_plain_find(data, term, 0)
	var t1 := Time.get_ticks_usec()
	WebUploadStream.find_bytes(data, term)
	var t2 := Time.get_ticks_usec()
	print("[web] 1 MiB scanned in %d us, a plain scan %d us" % [t2 - t1, t1 - t0])
	_ok((t2 - t1) * 5 < t1 - t0, "parse/a chunk is not walked byte by byte in GDScript")


func _plain_find(hay: PackedByteArray, needle: PackedByteArray, from: int) -> int:
	for i in range(from, hay.size() - needle.size() + 1):
		var ok := true
		for j in needle.size():
			if hay[i + j] != needle[j]:
				ok = false
				break
		if ok:
			return i
	return -1


# ── Upload staging ────────────────────────────────────────────────────────────
#
# The upload used to open the REAL destination and stream into it, so a dropped
# connection left a truncated file standing where a good one had been — and
# RomLibrary.scan_roms would spawn that as a real cartridge. These drive the
# state machine directly; no socket is involved, and the assertions are about
# what is on disk, not what was sent back.

const UP_DIR := "__web_selftest"
const BOUNDARY := "----RetroXRSelfTest"


func _up_root() -> String:
	return WebFileServer.server_root().path_join(UP_DIR)


## A multipart body carrying one named file, as a browser sends it.
func _multipart(filename: String, payload: String) -> PackedByteArray:
	var text := "--%s\r\nContent-Disposition: form-data; name=\"f\"; filename=\"%s\"\r\n\r\n" \
		% [BOUNDARY, filename]
	var out := text.to_utf8_buffer()
	out.append_array(payload.to_utf8_buffer())
	out.append_array(("\r\n--%s--\r\n" % BOUNDARY).to_utf8_buffer())
	return out


## A connection dict shaped the way _thread_loop builds one. The peer is never
## connected: _send_text writes into a dead socket and is ignored, which is fine
## because every assertion here is about the filesystem.
func _upload_conn() -> Dictionary:
	return {"peer": StreamPeerTCP.new(), "buf": PackedByteArray()}


func _begin_upload(c: Dictionary, filename: String, payload: String) -> PackedByteArray:
	var body := _multipart(filename, payload)
	_srv._start_upload_stream(c, "media/" + UP_DIR, {
		"content-type": "multipart/form-data; boundary=" + BOUNDARY,
		"content-length": str(body.size()),
	}, PackedByteArray())
	return body


func _cleanup_up_dir() -> void:
	var dir := DirAccess.open(_up_root())
	if dir != null:
		for f in dir.get_files():
			DirAccess.remove_absolute(_up_root().path_join(f))
	DirAccess.remove_absolute(_up_root())


func _test_upload_completes() -> void:
	DirAccess.make_dir_recursive_absolute(_up_root())
	var dest := _up_root().path_join("Game.nes")
	var c := _upload_conn()
	var body := _begin_upload(c, "Game.nes", "PAYLOAD-BYTES")
	var done: bool = _srv._feed_upload_stream(c, body)

	_ok(done, "upload/a whole body finishes the stream")
	_ok(FileAccess.file_exists(dest), "upload/the file lands at its destination")
	_eq(FileAccess.get_file_as_string(dest),
		"PAYLOAD-BYTES", "upload/with the bytes that were sent")
	_ok(not FileAccess.file_exists(dest + ".part"), "upload/and no staging file is left behind")
	_cleanup_up_dir()


## The case the fix exists for. Half a body arrives, then the peer drops.
func _test_upload_interrupted_keeps_the_original() -> void:
	DirAccess.make_dir_recursive_absolute(_up_root())
	var dest := _up_root().path_join("Game.nes")
	var keep := "THE-ORIGINAL-ROM"
	var f := FileAccess.open(dest, FileAccess.WRITE)
	f.store_string(keep)
	f.close()

	var c := _upload_conn()
	var body := _begin_upload(c, "Game.nes", "REPLACEMENT-PAYLOAD-THAT-NEVER-ARRIVES")
	# Enough to open the file and start writing, nowhere near the closing boundary.
	var partial := body.slice(0, body.size() - 24)
	var done: bool = _srv._feed_upload_stream(c, partial)
	_ok(not done, "upload/a partial body does not finish the stream")
	_ok((c["us"] as WebUploadStream).filename != "",
		"upload/it is writing to a staging file")

	# The peer drops: _thread_loop's disconnect branch calls exactly this.
	(c["us"] as WebUploadStream).discard()

	_ok(FileAccess.file_exists(dest),
		"upload/the original file survives an interrupted upload", "dest is gone")
	_eq(FileAccess.get_file_as_string(dest),
		keep, "upload/and still holds its own bytes")
	_ok(not FileAccess.file_exists(dest + ".part"), "upload/the staging file is cleaned up")
	_cleanup_up_dir()


# ── Folder creation ───────────────────────────────────────────────────────────
#
# Like `upload/`, this writes under the media root's __web_selftest folder,
# because a created folder can only be seen on disk.

func _test_mkdir_name_rules() -> void:
	_eq(WebFileServer.mkdir_name_problem("Saves"), "", "mkdir/a plain name is accepted")
	_eq(WebFileServer.mkdir_name_problem("My Games (USA)"), "", "mkdir/spaces and brackets are fine")
	_eq(WebFileServer.mkdir_name_problem("  Saves  "), "", "mkdir/surrounding spaces are trimmed, not refused")
	for bad: String in ["", "   ", ".", "..", ".hidden", "a/b", "a\\b", "../x",
			"a:b", "a*b", "a?b", "a|b", "a<b", "a\"b", "a\nb", "x".repeat(256)]:
		_ok(not WebFileServer.mkdir_name_problem(bad).is_empty(),
			"mkdir/'%s' is refused" % bad.c_escape())


func _test_mkdir_creates_and_refuses() -> void:
	DirAccess.make_dir_recursive_absolute(_up_root())
	var peer := StreamPeerTCP.new()
	var rel := "media/" + UP_DIR

	_srv._handle_mkdir(peer, rel, "New Folder")
	_ok(DirAccess.dir_exists_absolute(_up_root().path_join("New Folder")),
		"mkdir/the folder is created inside the one being viewed")
	_srv._handle_mkdir(peer, rel + "/New%20Folder", "Inner")
	_ok(DirAccess.dir_exists_absolute(_up_root().path_join("New Folder/Inner")),
		"mkdir/and inside a percent-encoded parent")

	# Asking again for a folder that exists leaves it, and what is in it, alone.
	_srv._handle_mkdir(peer, rel, "New Folder")
	_ok(DirAccess.dir_exists_absolute(_up_root().path_join("New Folder/Inner")),
		"mkdir/an existing folder is left as it was")

	_srv._handle_mkdir(peer, rel, "../__web_selftest_escape")
	_ok(not DirAccess.dir_exists_absolute(_media.path_join("__web_selftest_escape")),
		"mkdir/a traversal name makes nothing beside the folder")
	_srv._handle_mkdir(peer, rel, "a/b")
	_ok(not DirAccess.dir_exists_absolute(_up_root().path_join("a")),
		"mkdir/a name with a separator makes nothing")
	_srv._handle_mkdir(peer, "media/../..", "__web_selftest_escape")
	_ok(not DirAccess.dir_exists_absolute(_media.get_base_dir().get_base_dir().path_join("__web_selftest_escape")),
		"mkdir/a parent outside the roots is refused")
	var before := DirAccess.get_directories_at(_media.get_base_dir())
	_srv._handle_mkdir(peer, "", "__web_selftest_root")
	_eq(DirAccess.get_directories_at(_media.get_base_dir()), before,
		"mkdir/the virtual top level takes no folder")
	_ok(not DirAccess.dir_exists_absolute(_media.path_join("__web_selftest_root")),
		"mkdir/nor does it land in a root instead")

	DirAccess.remove_absolute(_up_root().path_join("New Folder/Inner"))
	DirAccess.remove_absolute(_up_root().path_join("New Folder"))
	_cleanup_up_dir()


## The page's ✕ on a folder: it goes with everything in it, hidden files too,
## and a named root is never deleted.
func _test_delete_folder() -> void:
	var game := _up_root().path_join("Some Game")
	DirAccess.make_dir_recursive_absolute(game.path_join("saves/deep"))
	for f: String in ["game.bin", ".hidden", "saves/deep/slot1.sav"]:
		var fa := FileAccess.open(game.path_join(f), FileAccess.WRITE)
		fa.store_string("x")
		fa.close()
	var peer := StreamPeerTCP.new()
	_srv._handle_delete(peer, "media/" + UP_DIR + "/Some%20Game")
	_ok(not DirAccess.dir_exists_absolute(game), "delete/a folder goes with everything in it")
	_ok(DirAccess.dir_exists_absolute(_up_root()), "delete/its parent stays")
	_srv._handle_delete(peer, "media")
	_ok(DirAccess.dir_exists_absolute(_media), "delete/a root is refused")
	_cleanup_up_dir()


# ── Access warnings ───────────────────────────────────────────────────────────
#
# A file manager on a Quest makes folders under its OWN owner inside the app's
# media tree, and the app is then "other" to them: it may not enter one, or may
# enter and never write. The page paints whatever access_problem() reports in
# red, so the check must tell a broken entry from a good one. Godot cannot make
# a file another user's, so these take the permission away instead, which is
# what the app sees either way.

## OPTIONS > File Server names both ways in: the LAN address for another device,
## and localhost for the headset's own browser, on the port it listens on, and the
## PIN either needs.
func _test_address_text() -> void:
	var text := WebFileServer.address_text("4321", 8099)
	_ok(text.contains("http://%s:8099" % WebFileServer.local_ip()) and text.contains("http://localhost:8099")
		and text.contains("PIN: 4321"),
		"address/the File Server names the LAN address, the headset's localhost and the PIN", text)
	_ok(WebFileServer.headset_url() == "http://localhost:%d" % WebFileServer.DEFAULT_PORT,
		"address/the headset's address is loopback on the port the server listens on")


func _test_access_problem() -> void:
	DirAccess.make_dir_recursive_absolute(_up_root())
	var file := _up_root().path_join("Save.srm")
	var f := FileAccess.open(file, FileAccess.WRITE)
	f.store_string("SAVE")
	f.close()

	_eq(WebFileServer.access_problem(_up_root(), true), "",
		"access/a folder the app made is fine")
	_ok(not FileAccess.file_exists(_up_root().path_join(".retroxr_write_test")),
		"access/and the write probe is cleaned up")
	_eq(WebFileServer.access_problem(file, false), "", "access/a file the app made is fine")
	_eq(FileAccess.get_file_as_string(file), "SAVE",
		"access/and checking it leaves its bytes alone")
	_eq(WebFileServer.access_problem(_up_root().path_join("Missing.srm"), false),
		"unreadable", "access/a file that cannot be opened is unreadable")

	var windows := OS.get_name() == "Windows"
	if windows:
		FileAccess.set_read_only_attribute(file, true)
	else:
		FileAccess.set_unix_permissions(file, 292)  # 0444
	_eq(WebFileServer.access_problem(file, false), "read_only",
		"access/a file the app cannot change is read_only")
	if windows:
		FileAccess.set_read_only_attribute(file, false)
	else:
		FileAccess.set_unix_permissions(file, 420)  # 0644

	# Windows has no unix mode for a folder and root ignores it, so the folder
	# cases run where the bits mean something.
	if not windows and OS.get_environment("USER") != "root":
		var shut := _up_root().path_join("Shut")
		DirAccess.make_dir_absolute(shut)
		FileAccess.set_unix_permissions(shut, 365)  # 0555
		_eq(WebFileServer.access_problem(shut, true), "read_only",
			"access/a folder the app can enter but not write is read_only")
		FileAccess.set_unix_permissions(shut, 0)  # 0000
		_eq(WebFileServer.access_problem(shut, true), "locked",
			"access/a folder the app cannot enter is locked")
		# Enterable but not listable: open() succeeds and only the listing fails,
		# which is how a file manager's 0700 folder meets the app on a Quest
		# (DirAccessJAndroid's open checks only that the folder exists). It hid
		# every ROM in it while the page called it merely read_only.
		FileAccess.set_unix_permissions(shut, 219)  # 0333
		_ok(DirAccess.open(shut) != null, "access/(an enterable, unlistable folder opens)")
		_eq(WebFileServer.access_problem(shut, true), "locked",
			"access/a folder the app can open but not list is locked, not read_only")
		FileAccess.set_unix_permissions(shut, 493)  # 0755
		DirAccess.remove_absolute(shut)

	_cleanup_up_dir()


# ── What the library will make of a folder under roms/ ────────────────────────
#
# A file put where the scan never looks, or of a type its system does not take,
# simply never shows in the app. RomFolderNotes says so on the page, by the scan's
# own rules: these hold it to them. The root is a made-up path, so nothing is
# read from disk but the arcade board, which is a file because the check is.

const NOTES_ROOT := "/__rom_notes_root"


func _notes(sub: String, dirs: Array, files: Array) -> Dictionary:
	return RomFolderNotes.describe(NOTES_ROOT,
		NOTES_ROOT if sub.is_empty() else NOTES_ROOT.path_join(sub), dirs, files)


func _note_of(info: Dictionary, name: String) -> String:
	return str((info.get("notes", {}) as Dictionary).get(name, ""))


func _test_rom_notes() -> void:
	var top := _notes("", ["snes", "sfc", "notasystem", ".hidden"], ["game.gba", "scraper_config.json"])
	_eq(_note_of(top, "snes"), "", "romnotes/a system's folder is fine")
	_eq(_note_of(top, "sfc"), "", "romnotes/and so is ES-DE's other name for it")
	_eq(_note_of(top, "notasystem"), "unknown_folder", "romnotes/a folder no system owns is said")
	_eq(_note_of(top, ".hidden"), "", "romnotes/a dot folder is left alone")
	_eq(_note_of(top, "game.gba"), "loose", "romnotes/a game straight in roms/ is in no system")
	_eq(_note_of(top, "scraper_config.json"), "", "romnotes/the app's own file in roms/ is left alone")
	var app_files := [ScraperConfig._config_path(), RaConfig.config_path(),
		RommCacheManifest.manifest_path()].map(func(p: String) -> String: return p.get_file())
	var own := _notes("", ["unknown"], app_files)
	_ok((own["notes"] as Dictionary).is_empty(),
		"romnotes/every file and folder the app itself keeps in roms/ is left alone", str(own["notes"]))

	var snes := _notes("snes", ["media", "Hacks"],
		["Mario.sfc", "Mario.srm", "Zelda.SMC", "golden.gba", "gamelist.json", "notes.txt"])
	_ok(not str(snes["system"]).is_empty() and "sfc" in (snes["exts"] as Array),
		"romnotes/a system folder names the system and what it takes", str(snes))
	_eq(_note_of(snes, "Mario.sfc"), "", "romnotes/a game it takes is fine")
	_eq(_note_of(snes, "Zelda.SMC"), "", "romnotes/whatever the case of its extension")
	_eq(_note_of(snes, "Mario.srm"), "", "romnotes/a save beside its game rides with it")
	_eq(_note_of(snes, "golden.gba"), "not_listed", "romnotes/another system's game is said")
	_eq(_note_of(snes, "notes.txt"), "not_listed", "romnotes/so is a stray file")
	_eq(_note_of(snes, "gamelist.json"), "", "romnotes/the app's gamelist is left alone")
	_eq(_note_of(snes, "media"), "", "romnotes/the app's media folder is left alone")
	_eq(_note_of(snes, "Hacks"), "not_scanned", "romnotes/a folder the scan never enters is said")

	var alias := _notes("sfc", [], ["Mario.sfc"])
	_eq(str(alias["systemid"]), "snes", "romnotes/an alias folder is its system's")
	_eq(_note_of(alias, "Mario.sfc"), "", "romnotes/and takes that system's games")

	var inside := _notes("gba/Golden Sun", ["Saves"], ["Golden Sun.gba"])
	_eq(str(inside["here"]), "not_scanned", "romnotes/inside a subfolder the folder itself is said")
	_eq(_note_of(inside, "Golden Sun.gba"), "not_scanned", "romnotes/and so is a game in it")

	_eq(str(_notes("notasystem", [], ["x.bin"])["here"]), "unknown_folder",
		"romnotes/inside an unknown folder the folder is said")

	# A disc set lists its descriptor; the tracks beside it are its own.
	var dc := CoreInfoDatabase.extensions_for_systemid("dreamcast")
	if "gdi" in dc and "raw" not in dc:
		_eq(_note_of(_notes("dreamcast", [], ["Game.gdi", "track03.raw"]), "track03.raw"), "",
			"romnotes/a track beside a disc descriptor rides with it")
		_eq(_note_of(_notes("dreamcast", [], ["track03.raw"]), "track03.raw"), "not_listed",
			"romnotes/a track with no descriptor is said")

	# One game a folder: the scan enters each subfolder.
	if SystemInfo.for_system("ps3") != null and SystemInfo.for_system("ps3").folder_content \
			and not RomFolderNotes.extensions_for("ps3").is_empty():
		_eq(_note_of(_notes("ps3", ["BLUS30001"], []), "BLUS30001"), "",
			"romnotes/a game folder of a folder-content system is fine")
		_eq(str(_notes("ps3/BLUS30001/PS3_GAME", [], ["EBOOT.BIN"])["here"]), "",
			"romnotes/and so is anything deep inside it")

	# The library lists of the three that keep their own.
	_eq(_note_of(_notes("pocketstation", [], ["card.mcr"]), "card.mcr"), "",
		"romnotes/a PocketStation card is fine in its own library")
	_eq(_note_of(_notes("ereader", [], ["card-a.raw"]), "card-a.raw"), "",
		"romnotes/an e-Reader strip is fine in its own library")

	# Arcade: a disc folder named for the board beside it is the board's.
	var scratch := OS.get_user_data_dir().path_join("__rom_notes_selftest")
	DirAccess.make_dir_recursive_absolute(scratch.path_join("arcade"))
	var board := FileAccess.open(scratch.path_join("arcade/kinst.zip"), FileAccess.WRITE)
	board.store_string("PK")
	board.close()
	var arcade := RomFolderNotes.describe(scratch, scratch.path_join("arcade"),
		["kinst", "extras"], ["kinst.zip"])
	_eq(_note_of(arcade, "kinst"), "", "romnotes/an arcade disc folder beside its board is fine")
	_eq(_note_of(arcade, "extras"), "not_scanned", "romnotes/another arcade subfolder is said")
	_eq(str(RomFolderNotes.describe(scratch, scratch.path_join("arcade/kinst"), [], ["kinst.chd"])["here"]),
		"", "romnotes/and inside the disc folder nothing is said")
	DirAccess.remove_absolute(scratch.path_join("arcade/kinst.zip"))
	DirAccess.remove_absolute(scratch.path_join("arcade"))
	DirAccess.remove_absolute(scratch)

	# A RomM download is listed through the server's index whatever its type: a
	# .zip, or a folder its discs unpacked into.
	var owned := PackedStringArray(["Mario.zip", "FF7/FF7 (Disc 1).cue", "FF7/FF7 (Disc 1).bin"])
	var romm := RomFolderNotes.describe(NOTES_ROOT, NOTES_ROOT.path_join("snes"),
		["FF7", "Hacks"], ["Mario.zip", "Other.zip"], owned)
	_eq(_note_of(romm, "Mario.zip"), "", "romnotes/a RomM download is fine whatever its type")
	_eq(_note_of(romm, "Other.zip"), "not_listed", "romnotes/a zip copied in by hand is still said")
	_eq(_note_of(romm, "FF7"), "", "romnotes/a folder a RomM download unpacked into is fine")
	_eq(_note_of(romm, "Hacks"), "not_scanned", "romnotes/another folder beside it is still said")
	_eq(str(RomFolderNotes.describe(NOTES_ROOT, NOTES_ROOT.path_join("snes/FF7"), [],
		["FF7 (Disc 1).cue"], owned)["here"]), "", "romnotes/and inside it nothing is said")

	_eq(RomFolderNotes.describe(NOTES_ROOT, "/elsewhere/snes", [], ["x.sfc"]), {},
		"romnotes/a folder outside roms/ gets nothing")


## The server puts the notes on the listing the page draws.
func _test_rom_notes_on_the_wire() -> void:
	var reply := {"dirs": [{"name": "Hacks", "problem": ""}],
		"files": [{"name": "Mario.sfc", "size": 1, "problem": ""}, {"name": "golden.gba", "size": 1, "problem": ""}],
		"problem": ""}
	_srv._add_rom_notes(reply, RomLibrary.default_roms_root().path_join("snes"))
	_ok(reply.has("rom") and "sfc" in (reply["rom"]["exts"] as Array), "romnotes/the reply names what the folder takes")
	_eq(str((reply["files"] as Array)[1].get("note", "")), "not_listed", "romnotes/a file the library skips carries its note")
	_ok(not (reply["files"] as Array)[0].has("note"), "romnotes/a game it lists carries none")
	_eq(str((reply["dirs"] as Array)[0].get("note", "")), "not_scanned", "romnotes/so does a folder it never enters")

	var books := {"dirs": [], "files": [{"name": "a.pdf", "size": 1, "problem": ""}], "problem": ""}
	_srv._add_rom_notes(books, WebFileServer.server_root().path_join("books"))
	_ok(not books.has("rom") and not (books["files"] as Array)[0].has("note"),
		"romnotes/outside roms/ the listing is untouched")


## The spawn menu that owns the server rides on the PLAYER RIG, which SceneManager
## carries between rooms by remove_child/add_child; _ready never runs again. The
## server used to stop on _exit_tree and stay stopped, while OPTIONS still read ON.
## The one case here that starts the server: on port 0, which the OS picks, so it
## cannot collide with anything under CI.
func _test_room_change_carry() -> void:
	var a := Node.new()
	var b := Node.new()
	add_child(a)
	add_child(b)
	var s := WebFileServer.new()
	s.pin = "1234"
	a.add_child(s)
	_ok(s.start(0), "carry/the server starts on an ephemeral port")
	s._sessions["tok"] = Time.get_unix_time_from_system() + 60.0
	a.remove_child(s)
	b.add_child(s)
	await get_tree().process_frame
	_ok(s.is_running(), "carry/a server carried to another parent is running again")
	_ok(s._sessions.has("tok"), "carry/and the browser's login survives the move")
	s.stop()
	_ok(not s.is_running() and s._sessions.is_empty(), "carry/a real stop stops it and logs out")
	b.remove_child(s)
	a.add_child(s)
	_ok(not s.is_running(), "carry/a server the player stopped stays stopped when moved")
	a.queue_free()
	b.queue_free()
