## KomgaClient — the one place that talks to a Komga server.
##
## Every call sends the API key as `X-API-Key`, and ONLY as that header: Komga
## answers 401 to a key in the query string, so a cover or a page is fetched with
## the header like any call (a Komga cover URL carries no secret, which also
## keeps the key out of every log line). The transport (HTTPRequest, no
## redirects, a .part file for a download) is KavitaClient's `_raw`: it knows
## nothing of either server.
##
## A page is asked for with `Accept: image/jpeg, image/png, image/webp`. Without
## it Komga answers a PDF's page with a one-page PDF and sends a format the
## reader cannot draw (JPEG 2000, AVIF) as it is; with it, it renders or converts.
class_name KomgaClient
extends RefCounted


## What a page request says it takes (see above).
const PAGE_ACCEPT := "Accept: image/jpeg, image/png, image/webp"
const KEY_COMMENT := "RetroXR"


## {ok, code, error, data} for a JSON endpoint. `host` parents the HTTPRequest.
static func request_json(host: Node, cfg: KomgaConfig, endpoint: String,
		method: int = HTTPClient.METHOD_GET, body: Variant = null) -> Dictionary:
	return await _send(host, cfg, endpoint, method, body, "", 30.0)


## Download `endpoint` into `path` (via a .part file). {ok, code, error}.
## `on_progress(received: int, total: int)` is called once a frame while the body
## arrives; total is -1 when the server does not say. `accept` replaces the
## default Accept (PAGE_ACCEPT for a page).
static func download(host: Node, cfg: KomgaConfig, endpoint: String, path: String,
		on_progress: Callable = Callable(), accept := "") -> Dictionary:
	var part := path + ".part"
	var res: Dictionary = await _send(host, cfg, endpoint, HTTPClient.METHOD_GET, null, part, 0.0,
		on_progress, PackedStringArray([accept]) if not accept.is_empty() else PackedStringArray())
	if not res.ok:
		DirAccess.remove_absolute(part)
		return res
	if DirAccess.rename_absolute(part, path) != OK:
		DirAccess.remove_absolute(part)
		push_warning("[Komga] could not move %s into place" % part)
		return {"ok": false, "code": 0, "error": "could not save the file", "data": null}
	return res


## Sign in with a username and password, once: HTTP Basic asks Komga for a new
## API key (POST /api/v2/users/me/api-keys), which goes into `cfg`; the password
## goes nowhere. {ok, error, user}. The key is named for RetroXR, so the player
## can tell it from their others and revoke it in Komga.
static func sign_in(host: Node, cfg: KomgaConfig, user: String, password: String) -> Dictionary:
	if cfg.base_url.is_empty() or user.is_empty() or password.is_empty():
		return {"ok": false, "error": "Enter the server URL, a username and a password"}
	var basic := "Authorization: Basic " + Marshalls.utf8_to_base64(user + ":" + password)
	var res := await KavitaClient._raw(host, cfg.base_url + "/api/v2/users/me/api-keys",
		PackedStringArray([basic]), HTTPClient.METHOD_POST, {"comment": KEY_COMMENT}, "", 30.0)
	var code := int(res.code)
	if code == 401 or code == 403:
		print("[Komga] sign-in as '%s' refused (HTTP %d)" % [user, code])
		return {"ok": false, "error": "Komga refused the username or password"}
	if not res.ok or not (res.data is Dictionary):
		print("[Komga] sign-in as '%s' failed: %s" % [user, describe_error(res)])
		return {"ok": false, "error": "Komga: " + describe_error(res)}
	var key := str((res.data as Dictionary).get("key", "")).strip_edges()
	if key.is_empty():
		print("[Komga] sign-in as '%s' answered with no API key" % user)
		return {"ok": false, "error": "Komga signed in but gave no API key; make one on your account page"}
	cfg.auth_key = key
	cfg.username = user
	print("[Komga] signed in as '%s'; a new API key is kept (%d chars), the password is not" % [user, key.length()])
	return {"ok": true, "error": "", "user": user}


## Ask the server whether this key works: its libraries, so a pass also says what
## the key can see. {ok: bool, summary: String}.
static func test_connection(host: Node, cfg: KomgaConfig) -> Dictionary:
	if cfg.base_url.is_empty() or cfg.auth_key.is_empty():
		return {"ok": false, "summary": "Enter a server URL and an API key"}
	var res: Dictionary = await request_json(host, cfg, "/api/v1/libraries")
	if not res.ok:
		return {"ok": false, "summary": "Komga: " + describe_error(res)}
	var count := libraries_of(res.data).size()
	return {"ok": true, "summary": "Komga connected: %d librar%s" % [count, "y" if count == 1 else "ies"]}


## The libraries of a /api/v1/libraries reply, those that are there: a library
## whose folder is missing is `unavailable` and has nothing to list.
static func libraries_of(data: Variant) -> Array:
	var out: Array = []
	if data is Array:
		for library: Variant in data:
			if library is Dictionary and not bool((library as Dictionary).get("unavailable", false)):
				out.append(library)
	return out


## A number out of Komga's JSON as an int: 0 for a null (a page's width and height
## are null until the library has analysed its dimensions; int(null) is an error),
## for text and for anything else that is not a number.
static func num(value: Variant) -> int:
	return int(value) if value is float or value is int else 0


## What to tell the player about a failed reply.
static func describe_error(res: Dictionary) -> String:
	var code := int(res.get("code", 0))
	if code == 401 or code == 403:
		return "the API key was refused (HTTP %d)" % code
	if code >= 300 and code < 400:
		return "the server redirected (HTTP %d); check the URL and its scheme" % code
	return str(res.get("error", "no reply"))


static func _send(host: Node, cfg: KomgaConfig, endpoint: String, method: int,
		body: Variant, download_to: String, timeout: float,
		on_progress: Callable = Callable(), extra: PackedStringArray = PackedStringArray()) -> Dictionary:
	if cfg.base_url.is_empty() or cfg.auth_key.is_empty():
		return {"ok": false, "code": 0, "error": "Komga is not set up", "data": null}
	var headers := cfg.auth_headers()
	headers.append_array(extra)
	var res := await KavitaClient._raw(host, cfg.base_url + endpoint, headers, method, body,
		download_to, timeout, on_progress)
	if not res.ok:
		push_warning("[Komga] %s %s failed: %s (HTTP %d)" % [
			"POST" if method == HTTPClient.METHOD_POST else "GET", endpoint, res.error, int(res.code)])
	return res
