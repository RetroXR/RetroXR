## JellyfinConfig — the Jellyfin server a VHS tape, a DVD, a cassette or a CD can
## be spawned from.
##
## The arrangement of KomgaConfig, beside it in the roms root (jellyfin_config.json),
## so it survives an app reinstall on Android and shows in the web file manager.
##
## Jellyfin signs a client in with an ACCESS TOKEN, either an API key made in the
## server's dashboard (AUTH_KEY: pasted) or the token the server hands back for a
## username and password (AUTH_PASSWORD: JellyfinClient.sign_in sends them once and
## keeps only the token and the account's id), or the token Quick Connect hands back
## once a signed-in device approves a code (AUTH_QUICK). No password is ever kept: a leaked
## token can be revoked from the server, a leaked password cannot.
class_name JellyfinConfig
extends RefCounted


## Server base URL, no trailing slash — e.g. "http://192.168.1.10:8096".
var base_url: String = ""
var access_token: String = ""
## The account the token belongs to. Library views are per user; with a pasted API
## key it is looked up from `username` (or the first account) on the first test.
var user_id: String = ""
var enabled: bool = false
## Whether what the player reads, watches or hears here is reported back to the server
## (ProgressSync: pages, positions, "played"). On by default; one switch per connector.
var send_progress: bool = true
## Whether this server's pictures are offered on the Posters tab (its chip there; RemotePosters). Off by
## default: the player switches it on here, one switch per connector.
var posters_enabled: bool = false
## Whether a book or a film that was left part-way on the server picks up there (a book opens
## at its page the first time it is opened; a film seeks to where it stopped). Off by default.
var resume_from_server: bool = false
const AUTH_KEY := "key"
const AUTH_PASSWORD := "login"
## Quick Connect: the server shows no password prompt; a code shown here is entered on a
## device that is already signed in (JellyfinClient.quick_connect).
const AUTH_QUICK := "quick"
var auth_mode: String = AUTH_PASSWORD
## The account last signed in with. Shown back in its field.
var username: String = ""
## What this install calls itself to the server (its "Devices" list), made once.
var device_id: String = ""
## How a film is streamed: as the server holds it, or transcoded down to fit a
## headset's decoder and a weak link. The Quest cannot decode every 4K HEVC file.
const QUALITY_DIRECT := "direct"
const QUALITY_1080 := "1080p"
const QUALITY_720 := "720p"
const QUALITIES := [QUALITY_DIRECT, QUALITY_1080, QUALITY_720]
var quality: String = QUALITY_DIRECT


func is_configured() -> bool:
	return enabled and not base_url.is_empty() and not access_token.is_empty()


## False when the server is plain http, so the panel can say the token crosses the
## network unprotected. An empty URL is not a complaint.
func is_encrypted() -> bool:
	return base_url.is_empty() or base_url.begins_with("https://")


## The Authorization header of every request. `Token` is left out before a sign-in.
func auth_header(with_token := true) -> String:
	var value := 'MediaBrowser Client="RetroXR", Device="RetroXR", DeviceId="%s", Version="1.0"' % _id()
	if with_token and not access_token.is_empty():
		value += ', Token="%s"' % access_token
	return "Authorization: " + value


func auth_headers(with_token := true) -> PackedStringArray:
	return PackedStringArray([auth_header(with_token)])


func _id() -> String:
	if device_id.is_empty():
		device_id = "retroxr-" + str(randi()).md5_text().left(12)
	return device_id


## Normalise what the player typed: RomM's rule (https for a bare host, no
## trailing slash).
static func normalize_url(raw: String) -> String:
	return RommConfig.normalize_url(raw)


func load_config() -> void:
	# parse_dict: a file that cannot be read leaves every field standing, rather
	# than quietly resetting a stored token.
	var raw: Variant = JsonStore.parse_dict(config_path(), "JellyfinConfig")
	if raw == null:
		return
	var data: Dictionary = raw
	base_url = normalize_url(JsonStore.get_string(data, "base_url", ""))
	access_token = JsonStore.get_string(data, "access_token", "").strip_edges()
	user_id = JsonStore.get_string(data, "user_id", "")
	enabled = JsonStore.get_bool(data, "enabled", false)
	send_progress = JsonStore.get_bool(data, "send_progress", true)
	posters_enabled = JsonStore.get_bool(data, "posters_enabled", false)
	resume_from_server = JsonStore.get_bool(data, "resume_from_server", false)
	auth_mode = JsonStore.get_string(data, "auth_mode", AUTH_PASSWORD)
	if auth_mode != AUTH_KEY and auth_mode != AUTH_QUICK:
		auth_mode = AUTH_PASSWORD
	username = JsonStore.get_string(data, "username", "")
	device_id = JsonStore.get_string(data, "device_id", "")
	quality = JsonStore.get_string(data, "quality", QUALITY_DIRECT)
	if not QUALITIES.has(quality):
		quality = QUALITY_DIRECT
	print("[JellyfinConfig] Loaded config (server=%s enabled=%s token=%s)"
		% [base_url, enabled, "set" if not access_token.is_empty() else "none"])


func save_config() -> bool:
	var path := config_path()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	return JsonStore.write_dict(path, {
		"base_url": base_url,
		"access_token": access_token,
		"user_id": user_id,
		"enabled": enabled,
		"send_progress": send_progress,
		"posters_enabled": posters_enabled,
		"resume_from_server": resume_from_server,
		"auth_mode": auth_mode,
		"username": username,
		"device_id": _id(),
		"quality": quality,
	}, "JellyfinConfig")


static func config_path() -> String:
	return RomLibrary.default_roms_root().path_join("jellyfin_config.json")
