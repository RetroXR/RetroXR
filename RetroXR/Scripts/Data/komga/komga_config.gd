## KomgaConfig — the Komga server the Books tab reads from.
##
## The same arrangement as KavitaConfig, beside it in the roms root
## (komga_config.json), so it survives an app reinstall on Android and shows in
## the web file manager.
##
## Komga signs a client in with an API KEY (the account's page in Komga's web
## app, "API keys"), sent as the `X-API-Key` header. A player may sign in with a
## username and password instead (AUTH_PASSWORD): KomgaClient.sign_in sends them
## once, asks Komga for a key and keeps only that. No password is ever kept: a
## leaked key can be revoked from the server, a leaked password cannot.
class_name KomgaConfig
extends RefCounted


## The folder Komga's downloaded books and covers live in, one folder per server
## and key (KavitaCache's rules, applied to this root).
const CACHE_ROOT := "user://komga_cache"

## Server base URL, no trailing slash — e.g. "http://192.168.1.10:25600".
var base_url: String = ""
var auth_key: String = ""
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
## Disk the books downloaded from Komga may take; the least recently used go
## first past it (KavitaCache.evict). Streamed pages are not counted.
var cache_budget_gb: float = 5.0
## How OPTIONS > Connectors > Komga asks for the key: pasted, or fetched by signing in.
const AUTH_KEY := "key"
const AUTH_PASSWORD := "login"
var auth_mode: String = AUTH_KEY
## The account last signed in with. Shown back in its field; means nothing to a request.
var username: String = ""


## True when there is enough configured to attempt a request.
func is_configured() -> bool:
	return enabled and not base_url.is_empty() and not auth_key.is_empty()


## False when the server is plain http, so the panel can say the key crosses the
## network unprotected. An empty URL is not a complaint.
func is_encrypted() -> bool:
	return base_url.is_empty() or base_url.begins_with("https://")


func cache_budget_bytes() -> int:
	return int(cache_budget_gb * 1024.0 * 1024.0 * 1024.0)


## Headers for any /api/** request. Empty when there is no key.
func auth_headers() -> PackedStringArray:
	if auth_key.is_empty():
		return PackedStringArray()
	return PackedStringArray(["X-API-Key: " + auth_key])


## This server's folder under CACHE_ROOT.
func cache_dir() -> String:
	return CACHE_ROOT.path_join((base_url + "\n" + auth_key).md5_text())


## Normalise what the player typed: RomM's rule (https for a bare host, no
## trailing slash).
static func normalize_url(raw: String) -> String:
	return RommConfig.normalize_url(raw)


func load_config() -> void:
	# parse_dict, as KavitaConfig: a file that cannot be read leaves every field
	# standing, rather than quietly resetting a stored key.
	var raw: Variant = JsonStore.parse_dict(config_path(), "KomgaConfig")
	if raw == null:
		return
	var data: Dictionary = raw
	base_url = normalize_url(JsonStore.get_string(data, "base_url", ""))
	auth_key = JsonStore.get_string(data, "auth_key", "").strip_edges()
	enabled = JsonStore.get_bool(data, "enabled", false)
	send_progress = JsonStore.get_bool(data, "send_progress", true)
	posters_enabled = JsonStore.get_bool(data, "posters_enabled", false)
	resume_from_server = JsonStore.get_bool(data, "resume_from_server", false)
	cache_budget_gb = maxf(JsonStore.get_float(data, "cache_budget_gb", 5.0), 0.1)
	auth_mode = JsonStore.get_string(data, "auth_mode", AUTH_KEY)
	if auth_mode != AUTH_PASSWORD:
		auth_mode = AUTH_KEY
	username = JsonStore.get_string(data, "username", "")
	print("[KomgaConfig] Loaded config (server=%s enabled=%s key=%s)"
		% [base_url, enabled, "set" if not auth_key.is_empty() else "none"])


func save_config() -> bool:
	var path := config_path()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	return JsonStore.write_dict(path, {
		"base_url": base_url,
		"auth_key": auth_key,
		"enabled": enabled,
		"send_progress": send_progress,
		"posters_enabled": posters_enabled,
		"resume_from_server": resume_from_server,
		"cache_budget_gb": cache_budget_gb,
		"auth_mode": auth_mode,
		"username": username,
	}, "KomgaConfig")


static func config_path() -> String:
	return RomLibrary.default_roms_root().path_join("komga_config.json")
