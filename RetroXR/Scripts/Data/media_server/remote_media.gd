## RemoteMedia — a film, an episode or a song that lives on a Jellyfin or a
## Subsonic/Navidrome server, as something a VHS deck, a DVD player, a cassette
## deck or a CD player can PLAY.
##
## A scene keeps `jellyfin://video/<id>`, `jellyfin://audio/<id>` or
## `subsonic://song/<id>` — a name for the thing and nothing that opens it. The URL
## libVLC plays is made at the moment of playing, from the player's own
## configuration (`playable`), so a token never reaches a save, a netplay snapshot
## or music_lengths.json, and a peer or a restored scene plays it from the server
## the player configured. (libVLC cannot send a header, so a stream URL has to hold
## the credential; see JellyfinClient / SubsonicClient.)
##
## A tape, a disc or a cassette is a MANIFEST: a small extended M3U in
## user://remote_media/<hash>/<Title>.m3u listing those names, each after an
## `#EXTINF:<seconds>,<title>` line, with `#SIDE B` where a tape's side B begins and
## `#PLAYLIST:<title>`. Its path is what the object's `video_path`, `dvd_path` or
## `album_path` holds, so saving, labels, the deck's track list and side layout work
## as they do for a local playlist; the art is `<same name>.png` beside it (the
## sidecar rule MediaLabelArt and MediaCaseArt already follow).
class_name RemoteMedia
extends RefCounted


const JELLYFIN_VIDEO := "jellyfin://video/"
const JELLYFIN_LIVE := "jellyfin://live/"
const JELLYFIN_AUDIO := "jellyfin://audio/"
const SUBSONIC_SONG := "subsonic://song/"
const SCHEMES := [JELLYFIN_VIDEO, JELLYFIN_LIVE, JELLYFIN_AUDIO, SUBSONIC_SONG]
## Manifests a peer sent or a mod made, and the art beside them. Not a library folder: nothing scans it. A title the
## player streams from the menu is written into the library folder instead (write_manifest `into`), to be listed and
## deleted there.
const ROOT := "user://remote_media"

## A suite points the manifests and pictures at a scratch folder. Left in ROOT they
## outlive the run, and the next one finds its pictures made and asks the server nothing.
static var test_root := ""


static func root() -> String:
	return ROOT if test_root.is_empty() else test_root

## A manifest a peer sends is refused past this size (a season of 300 episodes is about 30 KB).
const MAX_MANIFEST_BYTES := 262144

## entry path -> seconds, from the `#EXTINF` lines read (RomLibrary._parse_playlist)
## and from `note_length`. Memory only: a manifest is read again before it is played.
static var _lengths := {}
static var _titles := {}
static var _jellyfin: JellyfinConfig = null
static var _jellyfin_stamp := -1
static var _subsonic: SubsonicConfig = null
static var _subsonic_stamp := -1


static func is_remote(path: String) -> bool:
	for scheme: String in SCHEMES:
		if path.begins_with(scheme):
			return true
	return false


static func video_path(item_id: String) -> String:
	return JELLYFIN_VIDEO + item_id


static func audio_path(item_id: String) -> String:
	return JELLYFIN_AUDIO + item_id


static func song_path(song_id: String) -> String:
	return SUBSONIC_SONG + song_id


## The id after the scheme, "" for a path that is not remote.
static func id_of(path: String) -> String:
	for scheme: String in SCHEMES:
		if path.begins_with(scheme):
			return path.trim_prefix(scheme)
	return ""


## "Jellyfin" / "Subsonic", for a message the player reads; "" for a local path.
static func server_name(path: String) -> String:
	if path.begins_with("jellyfin://"):
		return "Jellyfin"
	if path.begins_with("subsonic://"):
		return "Subsonic"
	return ""


## The URL a deck hands libVLC for `path`, made now from the current configuration;
## "" when the server is not set up (then `problem` says why). A path that is not
## remote is returned as it is, so a play site can call this on anything.
static func playable(path: String) -> String:
	if not is_remote(path):
		return path
	var id := id_of(path)
	if path.begins_with("jellyfin://"):
		var cfg := jellyfin_config()
		# Live TV is opened on the server before it streams: open_playable, not here.
		if path.begins_with(JELLYFIN_LIVE):
			return ""
		return JellyfinClient.stream_url(cfg, id, path.begins_with(JELLYFIN_AUDIO)) if cfg.is_configured() else ""
	var sub := subsonic_config()
	return SubsonicClient.stream_url(sub, id) if sub.is_configured() else ""


## `playable`, for a path that needs a request before it plays: a Jellyfin Live TV
## channel is opened on the server first (JellyfinClient.open_live). Every other path
## answers at once, in the same frame. `host` parents the request.
static func open_playable(host: Node, path: String) -> String:
	if path.begins_with(JELLYFIN_LIVE):
		return await JellyfinClient.open_live(host, jellyfin_config(), id_of(path))
	return playable(path)


## What to show the player when `playable` gave "": the server named and where to
## fix it. "" when the path plays (or is local).
static func problem(path: String) -> String:
	if not is_remote(path) or playable(path) != "":
		return ""
	if path.begins_with(JELLYFIN_LIVE) and jellyfin_config().is_configured():
		return ""
	var name := server_name(path)
	return "%s is not signed in. Set it up in OPTIONS > Connectors > %s." % [name, name]


## A probe's own configuration, in memory only (DevTools/net/media_server_live_probe): when set, the
## player's saved one is not read, so a real server can be tried with nothing written to disk.
static var live_jellyfin: JellyfinConfig = null
static var live_subsonic: SubsonicConfig = null


## The configuration, read again when its file changed (a deck asks per track: the
## load is logged, so it is not made every time).
static func jellyfin_config() -> JellyfinConfig:
	if live_jellyfin != null:
		return live_jellyfin
	var stamp := FileAccess.get_modified_time(JellyfinConfig.config_path())
	if _jellyfin == null or stamp != _jellyfin_stamp:
		_jellyfin = JellyfinConfig.new()
		_jellyfin.load_config()
		_jellyfin_stamp = stamp
	return _jellyfin


static func subsonic_config() -> SubsonicConfig:
	if live_subsonic != null:
		return live_subsonic
	var stamp := FileAccess.get_modified_time(SubsonicConfig.config_path())
	if _subsonic == null or stamp != _subsonic_stamp:
		_subsonic = SubsonicConfig.new()
		_subsonic.load_config()
		_subsonic_stamp = stamp
	return _subsonic


## A suite or a sign-in changed the file under the same second: forget what was read.
static func forget_configs() -> void:
	_jellyfin = null
	_subsonic = null
	_jellyfin_stamp = -1
	_subsonic_stamp = -1


# ── lengths ──────────────────────────────────────────────────────────────────

static func note_length(path: String, seconds: float) -> void:
	if is_remote(path) and seconds > 0.0:
		_lengths[path] = seconds


## A remote entry's length in seconds, -1 when no manifest has said.
static func length_of(path: String) -> float:
	return float(_lengths.get(path, -1.0))


## The weight a deck gives a remote entry where it weighs a file by its bytes (a
## tape's position, an album's progress): its seconds, scaled to look like a file.
static func weight_of(path: String) -> int:
	return int(maxf(length_of(path), 0.0) * 1000000.0)


# ── names ────────────────────────────────────────────────────────────────────

## A remote entry's title as its manifest gave it (`#EXTINF:123,Title`). Said by a manifest as it is written
## or read, so a disc or a tape that was never opened this run is named once its playlist is read.
static func note_title(path: String, title: String) -> void:
	var clean := title.strip_edges()
	if is_remote(path) and not clean.is_empty():
		_titles[path] = clean


## The title a manifest gave `path`, "" when none has.
static func title_of(path: String) -> String:
	return str(_titles.get(path, ""))


## What to call `path` on a screen: a remote entry by its title (never the id in its address: a deck listing
## "CcfPqaguEQWwCV2IBADtMk" says nothing), "Untitled" while no manifest has named it; a file by its name
## without the extension.
static func display_name(path: String) -> String:
	if is_remote(path):
		var title := title_of(path)
		return title if not title.is_empty() else "Untitled"
	return path.get_file().get_basename()


## `#EXTINF:123,Title` -> "Title" ("" when the line has none).
static func extinf_title(line: String) -> String:
	if not line.begins_with("#EXTINF:") or not line.contains(","):
		return ""
	return line.substr(line.find(",") + 1).strip_edges()


## `#EXTINF:123,Title` -> 123 (0 when the line is not one or says -1).
static func extinf_seconds(line: String) -> float:
	if not line.begins_with("#EXTINF:"):
		return 0.0
	var head := line.trim_prefix("#EXTINF:").get_slice(",", 0).strip_edges()
	# A duration may be followed by key=value attributes (tvg-id=...): the number is first.
	return maxf(head.get_slice(" ", 0).to_float(), 0.0)


# ── manifests ────────────────────────────────────────────────────────────────

## The line a manifest or playlist made from a media server carries (a comment, so every player ignores it): what
## the library may clean up with it when the player deletes it (its pictures; a download's episodes).
const MARKER := "#RETROXR-SERVER"


## Write a carrier's manifest and return its path. `entries` is an Array of
## {path: String, seconds: float, title: String}; `side_b_from` is the entry index
## where side B begins (-1: no marker). By default the folder is named from the
## contents, so the same carrier is the same path every time (a tile's baked picture
## stays valid, a saved scene finds it again). With `into` (a library folder: a
## streamed title the player keeps) it is `<into>/<Title>.m3u`, the way a download is,
## so the tab "On this device" lists it and can delete it. A file already there with other
## contents (a download of the same title, a cassette's sides on a CD's page) is never
## overwritten: the name takes ` (tag)` instead.
static func write_manifest(title: String, entries: Array, side_b_from := -1, into := "", tag := "stream") -> String:
	var text := "#EXTM3U\n%s\n#PLAYLIST:%s\n" % [MARKER, title.replace("\n", " ")]
	var key := title
	for i in entries.size():
		var entry: Dictionary = entries[i]
		key += "\n" + str(entry.get("path", ""))
		if i == side_b_from:
			text += "#SIDE B\n"
		text += "#EXTINF:%d,%s\n%s\n" % [int(float(entry.get("seconds", 0.0))),
			str(entry.get("title", "")).replace("\n", " "), str(entry.get("path", ""))]
		note_length(str(entry.get("path", "")), float(entry.get("seconds", 0.0)))
		note_title(str(entry.get("path", "")), str(entry.get("title", "")))
	key += "\n%d" % side_b_from
	var path := ""
	if into.is_empty():
		var dir := root().path_join(key.md5_text().left(16))
		DirAccess.make_dir_recursive_absolute(dir)
		path = dir.path_join(safe_name(title) + ".m3u")
	else:
		DirAccess.make_dir_recursive_absolute(into)
		path = into.path_join(safe_name(title) + ".m3u")
		if FileAccess.file_exists(path) and FileAccess.get_file_as_string(path) != text:
			path = into.path_join(safe_name("%s (%s)" % [title, tag]) + ".m3u")
			print("[RemoteMedia] '%s' is already a different list in %s: kept as %s" % [title, into, path.get_file()])
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("[RemoteMedia] cannot write %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return ""
	f.store_string(text)
	f.close()
	print("[RemoteMedia] manifest '%s': %d entr%s%s%s" % [title, entries.size(),
		"y" if entries.size() == 1 else "ies", ", side B from %d" % side_b_from if side_b_from >= 0 else "",
		" in " + into if not into.is_empty() else ""])
	return path


## Whether a playlist was made by this app from a media server (a stream's manifest or a download's list): it carries
## MARKER among its first lines.
static func is_server_made(path: String) -> bool:
	if path.get_extension().to_lower() != "m3u" or path.contains("..") or not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	for i in 4:
		if f.eof_reached():
			break
		if f.get_line().strip_edges() == MARKER:
			return true
	return false


## Whether `path` is a manifest of a server's items this device wrote (or took in from a peer): under the remote
## folder, or a library playlist made from a server whose entries are items (a streamed title the player kept).
static func is_manifest(path: String) -> bool:
	if path.get_extension().to_lower() != "m3u" or path.contains(".."):
		return false
	if path.begins_with(root() + "/"):
		return true
	if not is_server_made(path):
		return false
	for raw: String in FileAccess.get_file_as_string(path).replace("\r\n", "\n").split("\n"):
		if is_remote(raw.strip_edges()):
			return true
	return false


## A manifest's text as a peer is sent it, kept ONLY as far as it is the kind of thing a manifest says:
## the directives and entries that are a server item's scheme. A file path, a URL or anything else is
## dropped, so a host cannot make this device read a file of its own or fetch an address of the host's
## choosing through a manifest. Returns "" for text with nothing of that kind in it.
static func clean_manifest_text(text: String) -> String:
	if text.length() > MAX_MANIFEST_BYTES:
		return ""
	var out := "#EXTM3U\n"
	var entries := 0
	for raw: String in text.replace("\r\n", "\n").replace("\r", "\n").split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("#PLAYLIST:") or line.begins_with("#EXTINF:") or line == "#SIDE B":
			out += line.replace("\n", " ") + "\n"
		elif is_remote(line):
			out += line + "\n"
			entries += 1
	return out if entries > 0 else ""


## Take in a manifest a peer sent as `name` and `text` (clean_manifest_text keeps only items of a server);
## the same text is the same path. Returns the path on this device, "" when nothing of it is usable.
## The entries are the HOST's items: they play only if this player's own server has them.
static func import_manifest(name: String, text: String) -> String:
	var clean := clean_manifest_text(text)
	if clean.is_empty():
		return ""
	var dir := root().path_join("net_" + (name + "\n" + clean).md5_text().left(16))
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join(safe_name(name.get_basename()) + ".m3u")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("[RemoteMedia] cannot write %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return ""
	f.store_string(clean)
	f.close()
	print("[RemoteMedia] took in a peer's manifest '%s'" % path.get_file())
	return path


## `title` as a file name: no path separators or characters a file system refuses,
## no run of spaces, 80 characters at most (the label on the object is read from it).
static func safe_name(title: String) -> String:
	var out := title
	for bad: String in ["/", "\\", ":", "*", "?", "\"", "<", ">", "|", "\n", "\t"]:
		out = out.replace(bad, " ")
	while out.contains("  "):
		out = out.replace("  ", " ")
	out = out.strip_edges().trim_suffix(".")
	if out.length() > 80:
		out = out.left(80).strip_edges()
	return out if not out.is_empty() else "Untitled"


## The picture beside a manifest: `<name>.png`, or `<name> spine.png` for a suffix of " spine".
static func sidecar_path(manifest: String, suffix := "") -> String:
	return manifest.get_basename() + suffix + ".png"
