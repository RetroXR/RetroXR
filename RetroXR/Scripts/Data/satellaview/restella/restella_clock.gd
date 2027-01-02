## ReStellaClock -- the reStella client's trusted clock (reStella View `client/internal/clock`, Go clock.Now).
##
## Every World player must see the same programme at the same UTC instant, so everything the shared broadcast
## depends on (what is on air, the town export, live swaps, expiry, seasons, plazas, resident timing, the satellite
## time the BS-X BIOS reads) asks `now()` here, never Time.get_unix_time_from_system. The local system clock, which
## the player can set to anything, is only the last fallback. Order: network time (the HTTP Date header of the
## station requests already made to GitHub Pages, else a HEAD of api/v1/index.json or api.github.com, else SNTP)
## -> the last network offset persisted in the data dir (offline) -> the raw local clock. UI timers keep their own
## clocks.
##
## Within a session the clock is anchored on the monotonic clock: once synced, now = trusted time at the sync +
## monotonic elapsed, so changing the system clock mid-session changes nothing. Thread safe: the refresh worker
## feeds samples while the main thread reads.
##
## Test override: $RESTELLA_NOW (RFC 3339 or 2006-01-02T15:04, UTC) or set_fixed(); time then advances and network
## samples are ignored. The `now` parameters the service functions take keep working as before.
class_name ReStellaClock
extends RefCounted

enum Source { LOCAL, CACHED, NETWORK, FIXED }

## Above this |offset| the status warns that the system clock is wrong.
const WARN_OFFSET := 120.0
const OVERRIDE_ENV := "RESTELLA_NOW"
## A sample whose round trip took longer than this is useless.
const MAX_RTT := 30.0
## Within this window after a sync only a sample with a shorter round trip replaces the offset.
const RESAMPLE := 600.0
## A sync is due when the last network sample is older than this.
const SYNC_EVERY := 6.0 * 3600.0
const GITHUB_API := "https://api.github.com/"
const NTP_HOST := "pool.ntp.org"
const NTP_PORT := 123
const NTP_EPOCH := 2208988800
const PERSIST_PATH := "user://restella/clock.json"

static var _mu := Mutex.new()
static var _inited := false
static var _source: Source = Source.LOCAL
static var _offset := 0.0        # trusted - local wall clock, seconds, at the last sync
static var _anchor := 0.0        # trusted unix time at the last sync / override
static var _mono_us := 0         # Time.get_ticks_usec() taken with _anchor
static var _rtt := 0.0
static var _last_sync_us := -1
static var _path := ""           # absolute path of the persisted offset ("" = none)
static var _wall: Callable = Callable()
## The machine's real zone (minutes east of UTC) and $TZ, read before apply_core_tz ever changes $TZ.
static var _zone_bias := 0
static var _orig_tz := ""
static var _core_tz_set := false


static func _ensure() -> void:
	if _inited:
		return
	_inited = true
	_zone_bias = int(Time.get_time_zone_from_system().get("bias", 0))
	_orig_tz = OS.get_environment("TZ")
	_mono_us = Time.get_ticks_usec()
	_anchor = _wall_now()
	var v := OS.get_environment(OVERRIDE_ENV)
	if not v.is_empty():
		var t := parse_override(v)
		if t >= 0.0:
			_set_fixed_locked(t)


static func _wall_now() -> float:
	return float(_wall.call()) if _wall.is_valid() else Time.get_unix_time_from_system()


static func _elapsed() -> float:
	return float(Time.get_ticks_usec() - _mono_us) / 1000000.0


## RFC 3339 / 2006-01-02T15:04[:05] (UTC when no zone) -> unix seconds, -1 when unreadable.
static func parse_override(v: String) -> float:
	var s := v.strip_edges()
	if s.length() < 16 or s[4] != "-" or s[10] not in ["T", " "]:
		return -1.0
	var zone := 0
	if s.ends_with("Z"):
		s = s.substr(0, s.length() - 1)
	elif s.length() > 19 and (s[s.length() - 6] == "+" or s[s.length() - 6] == "-"):
		var z := s.substr(s.length() - 5)
		zone = (int(z.substr(0, 2)) * 60 + int(z.substr(3, 2))) * 60 * (-1 if s[s.length() - 6] == "-" else 1)
		s = s.substr(0, s.length() - 6)
	var d := {"year": int(s.substr(0, 4)), "month": int(s.substr(5, 2)), "day": int(s.substr(8, 2)),
		"hour": int(s.substr(11, 2)), "minute": int(s.substr(14, 2)),
		"second": int(s.substr(17, 2)) if s.length() >= 19 else 0}
	if d["month"] < 1 or d["month"] > 12 or d["day"] < 1 or d["day"] > 31:
		return -1.0
	return float(Time.get_unix_time_from_datetime_dict(d) - zone)


## The trusted current time, unix seconds (float).
static func now_f() -> float:
	_mu.lock()
	_ensure()
	var t := _now_locked()
	_mu.unlock()
	return t


## The trusted current time, whole unix seconds: what the broadcast logic takes as `now`.
static func now() -> int:
	return floori(now_f())


static func _now_locked() -> float:
	if _source == Source.NETWORK or _source == Source.FIXED:
		return _anchor + _elapsed()
	return _wall_now() + _offset


## The machine's zone in minutes east of UTC, as it was before apply_core_tz: what the broadcast adds to now().
static func zone_bias() -> int:
	_mu.lock()
	_ensure()
	var b := _zone_bias
	_mu.unlock()
	return b


## $TZ as the player's system set it (apply_core_tz replaces the live one).
static func original_tz() -> String:
	_mu.lock()
	_ensure()
	var t := _orig_tz
	_mu.unlock()
	return t


## Pins the clock (tests, probes): time starts at `t` and advances; network samples are ignored.
static func set_fixed(t: float) -> void:
	_mu.lock()
	_ensure()
	_set_fixed_locked(t)
	_mu.unlock()


static func _set_fixed_locked(t: float) -> void:
	_source = Source.FIXED
	_anchor = t
	_mono_us = Time.get_ticks_usec()
	_offset = 0.0


## Tests: a fresh local-clock state, optionally with an injected wall clock (a Callable answering unix seconds).
static func reset_for_tests(wall: Callable = Callable()) -> void:
	_mu.lock()
	_ensure()
	_wall = wall
	_source = Source.LOCAL
	_offset = 0.0
	_rtt = 0.0
	_last_sync_us = -1
	_path = ""
	_mono_us = Time.get_ticks_usec()
	_anchor = _wall_now()
	_mu.unlock()


## {"source": Source, "offset": seconds (trusted - local; positive = the local clock is behind), "synced": bool}.
static func info() -> Dictionary:
	_mu.lock()
	_ensure()
	var d := {"source": _source, "offset": _offset_locked(), "synced": _source == Source.NETWORK}
	_mu.unlock()
	return d


static func _offset_locked() -> float:
	if _source == Source.LOCAL:
		return 0.0
	return _now_locked() - _wall_now()


## Trusted minus local wall clock now, seconds (0 with the raw local clock).
static func offset() -> float:
	return float(info()["offset"])


static func warns(i: Dictionary) -> bool:
	var s := int(i["source"])
	return s != Source.FIXED and s != Source.LOCAL and absf(float(i["offset"])) > WARN_OFFSET


## The Satellaview card line: "network (offset +3s)", "local (offline)", ... plus a warning past 2 minutes.
static func status_text(i: Dictionary = {}) -> String:
	if i.is_empty():
		i = info()
	var s: String
	match int(i["source"]):
		Source.NETWORK:
			s = "network (offset %s)" % format_offset(float(i["offset"]))
		Source.CACHED:
			s = "last network offset (%s, offline)" % format_offset(float(i["offset"]))
		Source.FIXED:
			s = "fixed test time"
		_:
			s = "local (offline)"
	if warns(i):
		s += " - your system clock is off by " + format_offset(float(i["offset"]))
	return s


## A signed offset in s, min, h or d (Go FormatOffset).
static func format_offset(d: float) -> String:
	var sign := "+"
	if d < 0.0:
		sign = "-"
		d = -d
	if d < 120.0:
		return "%s%ds" % [sign, roundi(d)]
	if d < 7200.0:
		return "%s%dmin" % [sign, roundi(d / 60.0)]
	if d < 172800.0:
		return "%s%dh" % [sign, roundi(d / 3600.0)]
	return "%s%dd" % [sign, floori(d / 86400.0)]


# ── samples ──────────────────────────────────────────────────────────────────

## [offset, rtt] from one request: the server stamped `server` somewhere between `sent` and `recv` (local wall
## clock), best estimated as the midpoint (RTT/2).
static func offset_from(server: float, sent: float, recv: float) -> Array:
	var rtt := maxf(recv - sent, 0.0)
	return [server - (sent + rtt / 2.0), rtt]


## Feeds one network sample. No-op under a fixed test time; a noisier sample within RESAMPLE of the last one is
## dropped. Returns true when it set the offset.
static func observe(server: float, sent: float, recv: float) -> bool:
	var o := offset_from(server, sent, recv)
	if float(o[1]) > MAX_RTT or server <= 0.0:
		return false
	_mu.lock()
	_ensure()
	if _source == Source.FIXED or (_source == Source.NETWORK and _last_sync_us >= 0
			and float(Time.get_ticks_usec() - _last_sync_us) / 1000000.0 < RESAMPLE and float(o[1]) >= _rtt):
		_mu.unlock()
		return false
	_source = Source.NETWORK
	_offset = float(o[0])
	_rtt = float(o[1])
	_last_sync_us = Time.get_ticks_usec()
	_mono_us = _last_sync_us
	_anchor = _wall_now() + _offset
	_persist_locked()
	_mu.unlock()
	return true


## The local wall clock samples are stamped with (injectable in tests).
static func wall() -> float:
	_mu.lock()
	_ensure()
	var t := _wall_now()
	_mu.unlock()
	return t


## Takes a response's Date header (a headers Dictionary from HTTPClient) for a request sent at `sent`.
static func observe_headers(headers: Dictionary, sent: float, recv: float) -> bool:
	var t := parse_http_date(RommHttp.header_value(headers, "Date"))
	if t < 0.0:
		return false
	return observe(t + 0.5, sent, recv)  # Date is truncated to the second


const _MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]


## An IMF-fixdate ("Sat, 02 Jan 2027 10:00:00 GMT") -> unix seconds, -1 when unreadable.
static func parse_http_date(v: String) -> float:
	var parts := v.strip_edges().split(" ", false)
	if parts.size() < 5:
		return -1.0
	var month := _MONTHS.find(parts[2]) + 1
	var hms := parts[4].split(":")
	if month < 1 or hms.size() != 3 or not parts[1].is_valid_int() or not parts[3].is_valid_int():
		return -1.0
	return float(Time.get_unix_time_from_datetime_dict({"year": int(parts[3]), "month": month,
		"day": int(parts[1]), "hour": int(hms[0]), "minute": int(hms[1]), "second": int(hms[2])}))


## True when a new sync is due: never synced this session, or the last sample is older than `every`.
static func stale(every: float = SYNC_EVERY) -> bool:
	_mu.lock()
	_ensure()
	var s := _source != Source.FIXED and (_source != Source.NETWORK or _last_sync_us < 0
		or float(Time.get_ticks_usec() - _last_sync_us) / 1000000.0 >= every)
	_mu.unlock()
	return s


## Takes a sample now (worker thread, blocking): a HEAD of the station's index, then api.github.com, then SNTP. The
## first that answers wins. Only called while a Satellaview is tuned (the network gate). True once one answered.
static func sync(base: String) -> bool:
	if int(info()["source"]) == Source.FIXED:
		return true
	var urls: PackedStringArray = []
	if base.begins_with("https://"):
		urls.append(base.trim_suffix("/") + "/index.json")
	urls.append(GITHUB_API)
	for u in urls:
		if _head_sample(u):
			return true
	return _sntp_sample(NTP_HOST, NTP_PORT)


static func _head_sample(url: String) -> bool:
	var at := url.find("/", 8)
	var host := url if at < 0 else url.substr(0, at)
	var path := "/" if at < 0 else url.substr(at)
	var http := RommHttp.new()
	if http.open(host) != RommHttp.Result.OK:
		return false
	var sent := wall()
	var r := http.head(path, PackedStringArray(["User-Agent: RetroXR reStella client"]))
	var recv := wall()
	http.close()
	var headers: Dictionary = r.get("headers", {})
	return observe_headers(headers, sent, recv)


## One SNTP v4 client request (RFC 4330); the server's transmit timestamp.
static func _sntp_sample(host: String, port: int) -> bool:
	var ip := IP.resolve_hostname(host, IP.TYPE_IPV4)
	if ip.is_empty():
		return false
	var udp := PacketPeerUDP.new()
	if udp.connect_to_host(ip, port) != OK:
		return false
	var req := PackedByteArray()
	req.resize(48)
	req[0] = 0x23  # LI 0, version 4, mode 3 (client)
	var sent := wall()
	udp.put_packet(req)
	var deadline := Time.get_ticks_msec() + 5000
	while udp.get_available_packet_count() == 0 and Time.get_ticks_msec() < deadline:
		OS.delay_msec(10)
	var recv := wall()
	if udp.get_available_packet_count() == 0:
		udp.close()
		return false
	var t := parse_sntp(udp.get_packet())
	udp.close()
	return t > 0.0 and observe(t, sent, recv)


## An SNTP reply -> unix seconds, -1 when it is not a usable server reply.
static func parse_sntp(b: PackedByteArray) -> float:
	if b.size() < 48:
		return -1.0
	var mode := b[0] & 7
	if (mode != 4 and mode != 5) or b[1] == 0:  # stratum 0 = kiss-o'-death
		return -1.0
	var sec := (b[40] << 24) | (b[41] << 16) | (b[42] << 8) | b[43]
	var frac := (b[44] << 24) | (b[45] << 16) | (b[46] << 8) | b[47]
	if sec == 0:
		return -1.0
	return float(sec - NTP_EPOCH) + float(frac) / 4294967296.0


# ── persistence ──────────────────────────────────────────────────────────────

## Sets the file keeping the last network offset and, when not synced yet, loads it (source CACHED). Call once at
## startup on the main thread (the path is globalized here, for the worker's writes).
static func use_persisted(path: String = PERSIST_PATH) -> void:
	var abs_path := ProjectSettings.globalize_path(path)
	_mu.lock()
	_ensure()
	_path = abs_path
	if _source == Source.LOCAL and FileAccess.file_exists(abs_path):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(abs_path))
		if d is Dictionary and (d as Dictionary).has("offset_ms"):
			_source = Source.CACHED
			_offset = float(d["offset_ms"]) / 1000.0
	_mu.unlock()


static func _persist_locked() -> void:
	if _path.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(_path.get_base_dir())
	var tmp := _path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"offset_ms": roundi(_offset * 1000.0),
		"synced_at": Time.get_datetime_string_from_unix_time(floori(_anchor)) + "Z"}))
	f.close()
	DirAccess.remove_absolute(_path)
	DirAccess.rename_absolute(tmp, _path)


# ── the core's clock ─────────────────────────────────────────────────────────

## A POSIX TZ value ("RSV-01:00:05") that makes C localtime(time(NULL)) inside the emulator core (the BS-X satellite
## time) equal the trusted local time: the core reads the system clock directly, so the offset is folded into a
## fixed zone. "" when |zone + offset| > 24 h (the core then keeps the raw local clock).
static func core_tz_for(east_seconds: float) -> String:
	var sec := roundi(east_seconds)
	var sign := "-"  # POSIX: what to ADD to local time to get UTC, so east of UTC is negative
	if sec < 0:
		sign = "+"
		sec = -sec
	if sec > 24 * 3600:
		return ""
	return "RSV%s%02d:%02d:%02d" % [sign, sec / 3600, sec / 60 % 60, sec % 60]


## Before a BS-X boots: sets the process $TZ so the core's localtime is trusted local time (in-process cores share
## the environment; effective where the C runtime re-reads $TZ, Linux/macOS). Restores the player's $TZ when the
## clock is the raw local one or the offset is under a second.
static func apply_core_tz() -> void:
	var i := info()
	var off := float(i["offset"])
	var tz := ""
	if int(i["source"]) != Source.LOCAL and absf(off) >= 1.0:
		tz = core_tz_for(float(zone_bias()) * 60.0 + off)
	if tz.is_empty():
		if _core_tz_set:
			_restore_tz()
		return
	OS.set_environment("TZ", tz)
	_core_tz_set = true


static func restore_core_tz() -> void:
	if _core_tz_set:
		_restore_tz()


static func _restore_tz() -> void:
	var orig := original_tz()
	if orig.is_empty():
		OS.unset_environment("TZ")
	else:
		OS.set_environment("TZ", orig)
	_core_tz_set = false
