## SubsonicConfig — the Subsonic-API music server (Navidrome, Airsonic, gonic,
## Subsonic itself) a cassette or a CD can be spawned from.
##
## The arrangement of KomgaConfig, beside it in the roms root (subsonic_config.json).
##
## The API signs every request with a SALT and a TOKEN, `t = md5(password + salt)`
## (API 1.13+), so the password itself never has to be kept: SubsonicClient.sign_in
## makes a salt, derives the token once and keeps those two. They are the
## credential — anyone holding them can call the server — but not the password the
## account may share with other services, and a new salt/token pair is made at the
## next sign-in.
class_name SubsonicConfig
extends RefCounted


## The API version this client speaks and what it calls itself.
const API_VERSION := "1.16.1"
const CLIENT_NAME := "RetroXR"

## Server base URL, no trailing slash — e.g. "http://192.168.1.10:4533".
var base_url: String = ""
var username: String = ""
var salt: String = ""
var token: String = ""
var enabled: bool = false
## Whether what the player reads, watches or hears here is reported back to the server
## (ProgressSync: pages, positions, "played"). On by default; one switch per connector.
var send_progress: bool = true
## Whether this server's pictures are offered on the Posters tab (its chip there; RemotePosters). Off by
## default: the player switches it on here, one switch per connector.
var posters_enabled: bool = false
## A song is streamed as the server holds it (0), or at most this many kbit/s, which
## makes the server transcode (a Quest on a weak link; most servers pick mp3/opus).
var max_bitrate: int = 0


func is_configured() -> bool:
	return enabled and not base_url.is_empty() and not username.is_empty() \
		and not salt.is_empty() and not token.is_empty()


func is_encrypted() -> bool:
	return base_url.is_empty() or base_url.begins_with("https://")


## `t = md5(password + salt)`.
static func token_for(password: String, salt_text: String) -> String:
	return (password + salt_text).md5_text()


## The query every call carries: who, the proof, which API, which client, JSON.
func auth_query() -> String:
	return "u=%s&t=%s&s=%s&v=%s&c=%s&f=json" % [
		username.uri_encode(), token, salt, API_VERSION, CLIENT_NAME]


## Normalise what the player typed: RomM's rule (https for a bare host, no
## trailing slash).
static func normalize_url(raw: String) -> String:
	return RommConfig.normalize_url(raw)


func load_config() -> void:
	var raw: Variant = JsonStore.parse_dict(config_path(), "SubsonicConfig")
	if raw == null:
		return
	var data: Dictionary = raw
	base_url = normalize_url(JsonStore.get_string(data, "base_url", ""))
	username = JsonStore.get_string(data, "username", "")
	salt = JsonStore.get_string(data, "salt", "")
	token = JsonStore.get_string(data, "token", "").strip_edges()
	enabled = JsonStore.get_bool(data, "enabled", false)
	send_progress = JsonStore.get_bool(data, "send_progress", true)
	posters_enabled = JsonStore.get_bool(data, "posters_enabled", false)
	max_bitrate = maxi(int(JsonStore.get_float(data, "max_bitrate", 0.0)), 0)
	print("[SubsonicConfig] Loaded config (server=%s enabled=%s user=%s token=%s)"
		% [base_url, enabled, username, "set" if not token.is_empty() else "none"])


func save_config() -> bool:
	var path := config_path()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	return JsonStore.write_dict(path, {
		"base_url": base_url,
		"username": username,
		"salt": salt,
		"token": token,
		"enabled": enabled,
		"send_progress": send_progress,
		"posters_enabled": posters_enabled,
		"max_bitrate": max_bitrate,
	}, "SubsonicConfig")


static func config_path() -> String:
	return RomLibrary.default_roms_root().path_join("subsonic_config.json")
