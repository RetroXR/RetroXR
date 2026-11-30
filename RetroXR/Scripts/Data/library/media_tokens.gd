## MediaTokens — a spawn token for one of the player's own media: a book, a tape,
## a DVD, an album as a CD, a cassette or a record, a poster, and a CD or DVD in
## its case.
##
## The things on the menu's other tabs are named by a spawn token
## (SpawnCatalog), and everything that shows one as a tile hangs on it: its baked
## picture, the thing standing in its box, the copy saved of it, the flight out
## to the room (MenuThumbBaker, MenuTileStage, SpawnFlight). A medium had no
## token: it was a path handed to one of eight signals, so its row could be
## nothing but a line of text. `media:<kind>:<path>` is that token.
##
## It names a file on THIS machine: it is never shipped, saved in a room or sent
## to a peer (a spawned medium is saved as the object it is, as before).
class_name MediaTokens
extends RefCounted

const PREFIX := "media:"

const BOOK := "book"
const VIDEO := "video"
const DVD := "dvd"
const CD := "cd"
const CASSETTE := "cassette"
const RECORD := "record"
const POSTER := "poster"
## A CD in its jewel case, a DVD in its keep case (MediaCaseArt's kinds).
const CASE_CD := "case_cd"
const CASE_DVD := "case_dvd"

const KINDS := [BOOK, VIDEO, DVD, CD, CASSETTE, RECORD, POSTER, CASE_CD, CASE_DVD]


static func make(kind: String, path: String) -> String:
	return "%s%s:%s" % [PREFIX, kind, path]


static func is_token(token: String) -> bool:
	return token.begins_with(PREFIX)


## `[kind, path]`, or [] for a token that is not a medium's (or names no kind
## this build knows, or no path). The path may hold colons (a drive letter).
static func parse(token: String) -> Array:
	if not is_token(token):
		return []
	var rest := token.substr(PREFIX.length())
	var cut := rest.find(":")
	if cut <= 0:
		return []
	var kind := rest.left(cut)
	var path := rest.substr(cut + 1)
	if not KINDS.has(kind) or path.is_empty():
		return []
	return [kind, path]


## The case a bare medium comes in, as a kind, or "" when it has none.
static func case_of(kind: String) -> String:
	match kind:
		CD:
			return CASE_CD
		DVD:
			return CASE_DVD
	return ""


## The bare medium inside a case kind, or "" when `kind` is not a case.
static func bare_of(kind: String) -> String:
	match kind:
		CASE_CD:
			return CD
		CASE_DVD:
			return DVD
	return ""


## What a tile calls it: the file's own name, as the bare medium is named.
static func label_of(token: String) -> String:
	var parsed := parse(token)
	return str(parsed[1]).get_file().get_basename() if not parsed.is_empty() else ""
