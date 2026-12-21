## ReStellaCompanions -- how far an MSU-1 pack's companion (the `.msu` data, a `.pcm` track) is proven to be the one the
## station published, the port of the Go client's `resolve/verify.go`.
##
## A companion can be hundreds of megabytes, so a status never hashes one: ReStellaStatus.check_rom only LOOKS UP a
## hash computed before, in a memo keyed by path whose entry also holds the size and modification time (either
## changing means the file is read again). Three states:
##   UNVERIFIED  right name and size, hash not computed yet: it plays; the background pass will settle it
##   VERIFIED    its SHA-256 is the published one
##   BAD         its SHA-256 is NOT the published one: never handed to the core (ReStellaLaunch leaves it out)
## A companion the manifest gives no SHA-256 for cannot be checked and stays UNVERIFIED without asking for a pass.
##
## `verify` is the slow part, Go's VerifyCompanions: ReStellaRefresh runs it on the worker (never the main thread) for
## the companions found beside the schedule's packs only -- never the console's ROM library -- streaming each file in
## chunks, and then checks again. The memo lives in `user://restella/companions.json` (ReStellaService.COMPANION_MEMO).
class_name ReStellaCompanions
extends RefCounted

enum State { UNVERIFIED, VERIFIED, BAD }

## Read this much of a file at a time: a track is never held in memory whole.
const CHUNK := 1 << 20


## The hash `memo` remembers for `path`, or "" when it has none or the file changed since (size or mtime differ).
static func lookup(memo: Dictionary, path: String) -> String:
	var e: Variant = memo.get(path, null)
	if not e is Dictionary or not FileAccess.file_exists(path):
		return ""
	var ed: Dictionary = e
	if int(ed.get("size", -1)) != FileAccess.get_size(path) or int(ed.get("mtime", -1)) != FileAccess.get_modified_time(path):
		return ""
	return str(ed.get("sha256", "")).to_lower()


## The state of one companion at `path` against the manifest's `sha256` ("" = the station publishes none).
static func state_of(memo: Dictionary, path: String, sha256: String) -> State:
	if sha256.is_empty():
		return State.UNVERIFIED
	var sum := lookup(memo, path)
	if sum.is_empty():
		return State.UNVERIFIED
	return State.VERIFIED if sum == sha256.to_lower() else State.BAD


## The SHA-256 of a file, streamed, remembered in `memo` (size + mtime). "" when it cannot be read or `abort` (a
## one-element Array, element 0 true = stop) is raised between chunks.
static func hash_file(path: String, memo: Dictionary, abort: Array = []) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	while f.get_position() < f.get_length():
		if not abort.is_empty() and bool(abort[0]):
			f.close()
			return ""
		ctx.update(f.get_buffer(CHUNK))
	f.close()
	var sum := ctx.finish().hex_encode()
	memo[path] = {"size": FileAccess.get_size(path), "mtime": FileAccess.get_modified_time(path), "sha256": sum}
	return sum


## Hash every companion of `results` (ReStellaStatus.check_rom rows) still UNVERIFIED whose manifest publishes a
## SHA-256, each path once, into `memo`. Returns how many were read; check again afterwards for the new states.
static func verify(results: Array[Dictionary], memo: Dictionary, abort: Array = []) -> int:
	var n := 0
	var done := {}
	for r: Dictionary in results:
		for c: Variant in r.get("companions", []):
			if not c is Dictionary:
				continue
			var cd: Dictionary = c
			var path := str(cd.get("path", ""))
			if int(cd.get("state", -1)) != State.UNVERIFIED or str(cd.get("sha256", "")).is_empty() or done.has(path):
				continue
			done[path] = true
			if not hash_file(path, memo, abort).is_empty():
				n += 1
	return n


## How many companions of `results` a background pass could still settle (UNVERIFIED with a published hash).
static func pending(results: Array[Dictionary]) -> int:
	var n := 0
	for r: Dictionary in results:
		for c: Variant in r.get("companions", []):
			if c is Dictionary and int((c as Dictionary).get("state", -1)) == State.UNVERIFIED \
					and not str((c as Dictionary).get("sha256", "")).is_empty():
				n += 1
	return n


## The memo at `path` ({} when there is none or it is not JSON).
static func load_memo(path: String) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}
