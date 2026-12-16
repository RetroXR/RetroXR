## TVLineup — what an aerial RECEIVES: the channel list, and the HDHomeRun behind it.
##
## Owned by an Antenna, not by a television. It used to be the top half of TVTuner,
## which meant every set in the room had channels with nothing plugged into it; now
## the list arrives down a coax lead, and a set with an empty aerial socket has none.
## The tuner that PLAYS a channel is still the set's own (see tv_tuner.gd) — this node
## never opens a stream, so an antenna standing on a shelf costs one discovery look
## and no VlcPlayer.
##
## Where the list comes from is unchanged: channels.json (TVChannels) for the tuner's
## address and its playlists, user://tv_lineup_cache.json for the last
## lineup the box reported, and a fresh lookup over the top of both. All of that is
## global, so every antenna in the room reads and edits the same configuration —
## exactly as every television did before.
##
## IPTV playlists (M3U) arrive the same way, through the child M3uFetcher: every
## `.m3u` in the tv folder and every m3u source in channels.json, the last good
## download shown first from user://tv_m3u_cache.json. Their channels go on the
## same list and so on the same dial; each source's rows are replaced whole when
## it answers, as the tuner's are.
class_name TVLineup
extends Node

## Emitted when the channel list changes (discovery finished, refresh, load).
signal channels_changed

var channels: Array[Dictionary] = []

# Keep each feed intact so a refresh can reveal a previously hidden duplicate.
var _tuner_rows: Array = []
var _playlist_rows: Dictionary = {}
var _live_rows: Array[Dictionary] = []
# The Jellyfin server _live_rows came from (its base URL); "" when none.
var _live_server := ""
var _reload_id := 0
var _hdhr: HDHomeRun = null
var _cfg: TVChannels = null
# What discovery reported, for the options panel's status line.
var _tuner_info: Dictionary = {}
var _tuner_error := ""
# Whether a look is actually in flight. Without it the status line cannot tell
# "searching" from "never started", and reports the former for both.
var _searching := false
# A broken channels.json, already worded for the glass. Empty when the file is fine
# or simply absent.
var _config_error := ""

var _m3u: M3uFetcher = null
# Per playlist key: {name, count, error, pending}. For the status line.
var _playlists: Dictionary = {}


func _ready() -> void:
	_hdhr = HDHomeRun.new()
	_hdhr.name = "HDHomeRun"
	_hdhr.lineup_ready.connect(_on_lineup_ready)
	_hdhr.discovery_failed.connect(_on_discovery_failed)
	add_child(_hdhr)
	_m3u = M3uFetcher.new()
	_m3u.name = "M3uFetcher"
	_m3u.playlist_ready.connect(_on_playlist_ready)
	_m3u.playlist_failed.connect(_on_playlist_failed)
	add_child(_m3u)


## Whether reload_channels has ever run. The antenna uses it to look once, the first
## time something actually wants the list, rather than the moment it is spawned.
func is_loaded() -> bool:
	return _cfg != null


# ── channel list ──────────────────────────────────────────────────────────────

## Read channels.json and, if it names a tuner, go and find it. Safe to call
## repeatedly; the panel's Refresh button does exactly this.
func reload_channels() -> void:
	_reload_id += 1
	_cfg = TVChannels.load_config()
	_playlist_rows.clear()
	# Jellyfin's rows stay until the server answers, so a set tuned to one of them keeps
	# playing through a Refresh. Only another server (or none) drops them now.
	if _jellyfin_server(RemoteMedia.jellyfin_config()) != _live_server:
		_live_rows = []
		_live_server = ""

	# Show the cached lineup immediately so a list exists before the network
	# answers -- and so a cold start with the tuner asleep still has channels.
	var cache := HDHomeRun.load_cache()
	_tuner_rows = cache.channels if cache.get("channels") is Array else []

	# Downloaded playlists' last good copies, for the same reason as the tuner's.
	# Only for sources still named: a playlist taken out of channels.json takes its
	# cached channels with it.
	var playlist_sources := _cfg.playlist_sources()
	_playlists.clear()
	for src: Dictionary in playlist_sources:
		var key := str(src.get("key", ""))
		var cached := M3uFetcher.cached_channels(key)
		_playlist_rows[key] = []
		for c: Variant in cached:
			if c is Dictionary:
				var row := (c as Dictionary).duplicate()
				row["source_key"] = key
				_playlist_rows[key].append(row)
		_playlists[key] = {"name": str(src.get("name", key.get_file())),
			"count": cached.size(), "error": "", "pending": true}
	_rebuild_channels()

	# A broken file is worth saying out loud. A MISSING one is not: discovery
	# needs no configuration at all, so the normal case for a fresh install is
	# no file and a tuner found anyway.
	_config_error = ""
	if _cfg.status == TVChannels.Status.PARSE_ERROR:
		_config_error = "CHANNEL LIST ERROR\n%s" % _cfg.error_message
	channels_changed.emit()

	# Always go looking. This used to be gated on the file naming a tuner, which
	# dated from before broadcast discovery worked -- and meant a machine with no
	# channels.json (every fresh install, and every headset) never even started
	# looking, then sat on "Looking for a tuner..." forever because nothing ever
	# reported success or failure.
	_searching = true
	_hdhr.find_lineup(_cfg.tuner_host(), _cfg.tuner_auto())
	_fetch_playlists(playlist_sources)
	_fetch_live_tv(_reload_id)


func _fetch_live_tv(request_id: int) -> void:
	var cfg := RemoteMedia.jellyfin_config()
	var server := _jellyfin_server(cfg)
	var res: Dictionary = await JellyfinCatalog.live_channels(self, cfg)
	# A later reload owns the list now, or the player pointed Jellyfin elsewhere meanwhile.
	# The config is compared by server, not by object: RemoteMedia hands out a new object
	# whenever the file is rewritten, which a sign-in or a token refresh does.
	if request_id != _reload_id or server != _jellyfin_server(RemoteMedia.jellyfin_config()):
		return
	# A request that failed is not an empty lineup: keep what the server last listed.
	if not res.ok:
		return
	_live_rows = res.rows
	_live_server = server
	_rebuild_channels()
	channels_changed.emit()


static func _jellyfin_server(cfg: JellyfinConfig) -> String:
	return cfg.base_url if cfg.is_configured() else ""


## What a set with nothing to tune should say on the glass, or "" when there is no
## fault worth a banner. A missing tuner only counts while there is nothing else to
## watch -- a playlist is a perfectly good aerial without one.
func fault_text() -> String:
	if not _config_error.is_empty():
		return _config_error
	if channels.is_empty() and not _tuner_error.is_empty():
		return "TUNER NOT FOUND\n%s" % _tuner_error.to_upper()
	if channels.is_empty():
		for p: Dictionary in _playlists.values():
			if not str(p.get("error", "")).is_empty():
				return "PLAYLIST ERROR\n%s" % str(p["error"]).to_upper()
	return ""


# ── tuner configuration (the antenna panel's Tuner box) ───────────────────────

func tuner_auto() -> bool:
	return _cfg.tuner_auto() if _cfg else true


func tuner_host() -> String:
	return _cfg.tuner_host() if _cfg else ""


## The address discovery actually reached, so the panel can show it even when the
## user never typed one.
func discovered_host() -> String:
	return str(_tuner_info.get("host", ""))


## One already-worded line for the panel's status label.
func tuner_status_line() -> String:
	if not _tuner_error.is_empty():
		return _tuner_error
	if _tuner_info.is_empty():
		return "Looking for a tuner…" if _searching else "No tuner searched for yet"
	return "%s — %s — %d tuner(s) — %d channels" % [
		_tuner_info.get("name", "HDHomeRun"),
		_tuner_info.get("host", "?"),
		int(_tuner_info.get("tuners", 0)),
		_hdhr_channel_count(),
	]


func _hdhr_channel_count() -> int:
	var n := 0
	for c in channels:
		if str(c.get("source", "")) == "hdhomerun":
			n += 1
	return n


## Persist auto/address to channels.json and go looking again.
func set_tuner_config(auto: bool, host: String) -> void:
	if _cfg == null:
		_cfg = TVChannels.load_config()
	if _cfg.tuner_auto() == auto and _cfg.tuner_host() == host.strip_edges():
		return
	_cfg.set_tuner(auto, host)
	_tuner_info = {}
	_tuner_error = ""
	_searching = true
	_hdhr.find_lineup(_cfg.tuner_host(), _cfg.tuner_auto())
	channels_changed.emit()


func _on_lineup_ready(found: Array, info: Dictionary) -> void:
	_searching = false
	_tuner_info = info
	_tuner_error = ""
	_tuner_rows = found
	_rebuild_channels()
	channels_changed.emit()


func _on_discovery_failed(message: String) -> void:
	_searching = false
	_tuner_error = message
	_tuner_info = {}
	channels_changed.emit()


# ── IPTV playlists (the antenna panel's Playlist box) ─────────────────────────

func _fetch_playlists(sources: Array[Dictionary]) -> void:
	if _m3u == null:
		return
	_m3u.fetch(sources)


## The playlist URL the panel edits ("" for none) and whether it is switched on.
func playlist_url() -> String:
	return _cfg.playlist_url() if _cfg else ""


func playlist_enabled() -> bool:
	return _cfg.playlist_enabled() if _cfg else true


## Persist the panel's playlist URL to channels.json and read every playlist again.
func set_playlist_config(url: String, enabled: bool) -> void:
	if _cfg == null:
		_cfg = TVChannels.load_config()
	if _cfg.playlist_url() == url.strip_edges() and _cfg.playlist_enabled() == enabled:
		return
	print("[TVLineup] Playlist set to '%s' (%s)" % [url.strip_edges(), "on" if enabled else "off"])
	_cfg.set_playlist(url, enabled)
	reload_channels()


## One already-worded line for the panel's playlist status label.
func playlist_status_line() -> String:
	if _playlists.is_empty():
		return "No playlist. Put a .m3u file in %s, or enter a URL." % RomLibrary.default_tv_root()
	var parts: Array[String] = []
	for p: Dictionary in _playlists.values():
		var err := str(p.get("error", ""))
		if bool(p.get("pending", false)):
			parts.append("%s: loading…" % p["name"])
		elif not err.is_empty():
			parts.append("%s: %s" % [p["name"], err])
		else:
			parts.append("%s: %d channels" % [p["name"], int(p.get("count", 0))])
	return " — ".join(parts)


func _on_playlist_ready(key: String, found: Array, info: Dictionary) -> void:
	_playlist_rows[key] = found
	_playlists[key] = {"name": str(info.get("name", key.get_file())),
		"count": found.size(), "error": "", "pending": false}
	_rebuild_channels()
	channels_changed.emit()


## A playlist that cannot be read keeps whatever its cache put on the list.
func _on_playlist_failed(key: String, message: String) -> void:
	var p: Dictionary = _playlists.get(key, {"name": key.get_file(), "count": 0})
	p["error"] = message
	p["pending"] = false
	_playlists[key] = p
	channels_changed.emit()


## Prefer the direct tuner, then playlists in configuration order, then Jellyfin.
## A station name or channel number alone cannot identify a stream.
func _rebuild_channels() -> void:
	var seen := {}
	channels = []
	_merge_rows(_tuner_rows, seen)
	for rows: Array in _playlist_rows.values():
		_merge_rows(rows, seen)
	# Jellyfin Live TV is often fed by the very playlist/tuner already listed, under another URL
	# (jellyfin://live/<id>): same number AND same name from another source is the same station.
	var named := {}
	for row: Dictionary in channels:
		named[_station_key(row)] = true
	_merge_rows(_live_rows.filter(func(row: Variant) -> bool:
		return not (row is Dictionary and named.has(_station_key(row)))), seen)
	_sort_channels()


static func _station_key(row: Dictionary) -> String:
	return "%s|%s" % [str(row.get("number", "")).strip_edges(),
		str(row.get("name", "")).strip_edges().to_lower()]


func _merge_rows(rows: Array, seen: Dictionary) -> void:
	for row: Variant in rows:
		if not row is Dictionary:
			continue
		var url := str(row.get("url", "")).strip_edges()
		if url.is_empty():
			continue
		var key := url.sha256_text()
		var aliases: Array = row.get("stream_hashes", [])
		if seen.has(key) or aliases.any(func(alias: String) -> bool: return seen.has(alias)):
			continue
		seen[key] = true
		for alias: String in aliases:
			seen[alias] = true
		channels.append(row)


## Broadcast numbering is "4.1", "10.2" — sort on the pair, not the string, or
## channel 10 lands between 1 and 2.
func _sort_channels() -> void:
	channels.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa := number_key(str(a.get("number", "")))
		var pb := number_key(str(b.get("number", "")))
		if pa != pb:
			return pa < pb
		return str(a.get("name", "")).naturalnocasecmp_to(str(b.get("name", ""))) < 0)


## Static and public because the set merges this list with its two RF-switch
## channels into one dial (RetroTV.rf_dial) and has to order them by the same rule.
static func number_key(number: String) -> float:
	if number.is_empty():
		return 1e9          # unnumbered entries sort last, not first
	var parts := number.split(".")
	var major := float(parts[0]) if parts[0].is_valid_float() else 1e8
	var minor := 0.0
	if parts.size() > 1 and parts[1].is_valid_float():
		minor = float(parts[1])
	return major * 1000.0 + minor
