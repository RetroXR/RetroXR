## JellyfinClient — the one place that talks to a Jellyfin server.
##
## Every call carries `Authorization: MediaBrowser Client=…, DeviceId=…, Token=…`.
## The transport (HTTPRequest, no redirects, a .part file for a download) is
## KavitaClient's `_raw`, which knows nothing of any server; a redirect is never
## followed, as it would carry the token to another host.
##
## A STREAM is different: libVLC cannot send a header, so a stream URL carries the
## token as `api_key=` (the way Jellyfin's own web client plays a file). Such a URL
## is built at the moment of playing (RemoteMedia.playable) and never saved or sent
## over netplay; what a scene keeps is `jellyfin://item/<id>`.
class_name JellyfinClient
extends RefCounted


## Jellyfin counts time in 100-nanosecond ticks (RunTimeTicks).
const TICKS_PER_SECOND := 10000000.0
## The pictures asked of a title are this wide at most (RemoteArt's slots).
const IMAGE_WIDTH := 1024


## {ok, code, error, data} for a JSON endpoint. `host` parents the HTTPRequest.
static func request_json(host: Node, cfg: JellyfinConfig, endpoint: String,
		method: int = HTTPClient.METHOD_GET, body: Variant = null) -> Dictionary:
	return await _send(host, cfg, endpoint, method, body, "", 30.0)


## Download `endpoint` into `path` (via a .part file). {ok, code, error}.
## `on_progress(received: int, total: int)` is called once a frame while the body
## arrives; total is -1 when the server does not say.
static func download(host: Node, cfg: JellyfinConfig, endpoint: String, path: String,
		on_progress: Callable = Callable()) -> Dictionary:
	var part := path + ".part"
	var res: Dictionary = await _send(host, cfg, endpoint, HTTPClient.METHOD_GET, null, part, 0.0, on_progress)
	if not res.ok:
		DirAccess.remove_absolute(part)
		return res
	if DirAccess.rename_absolute(part, path) != OK:
		DirAccess.remove_absolute(part)
		push_warning("[Jellyfin] could not move %s into place" % part)
		return {"ok": false, "code": 0, "error": "could not save the file", "data": null}
	return res


## Sign in with a username and password, once: the token and the account's id go
## into `cfg`; the password goes nowhere. {ok, error, user}.
static func sign_in(host: Node, cfg: JellyfinConfig, user: String, password: String) -> Dictionary:
	if cfg.base_url.is_empty() or user.is_empty() or password.is_empty():
		return {"ok": false, "error": "Enter the server URL, a username and a password"}
	# Without a token in the header yet: the exchange is what makes one.
	var held := cfg.access_token
	cfg.access_token = ""
	var res := await KavitaClient._raw(host, cfg.base_url + "/Users/AuthenticateByName",
		cfg.auth_headers(), HTTPClient.METHOD_POST, {"Username": user, "Pw": password}, "", 30.0)
	cfg.access_token = held
	var code := int(res.code)
	if code == 401 or code == 403:
		print("[Jellyfin] sign-in as '%s' refused (HTTP %d)" % [user, code])
		return {"ok": false, "error": "Jellyfin refused the username or password"}
	if not res.ok or not (res.data is Dictionary):
		print("[Jellyfin] sign-in as '%s' failed: %s" % [user, describe_error(res)])
		return {"ok": false, "error": "Jellyfin: " + describe_error(res)}
	var data: Dictionary = res.data
	var token := str(data.get("AccessToken", "")).strip_edges()
	var account: Variant = data.get("User", {})
	var id := str((account as Dictionary).get("Id", "")) if account is Dictionary else ""
	if token.is_empty() or id.is_empty():
		print("[Jellyfin] sign-in as '%s' answered with no token or no account" % user)
		return {"ok": false, "error": "Jellyfin signed in but gave no access token"}
	cfg.access_token = token
	cfg.user_id = id
	cfg.username = user
	print("[Jellyfin] signed in as '%s'; a new access token is kept (%d chars), the password is not" % [user, token.length()])
	return {"ok": true, "error": "", "user": user}


## With a pasted API key there is no account in the answer: find the one to browse
## as, `username` if the server has it, else the first that is not disabled.
static func resolve_user(host: Node, cfg: JellyfinConfig) -> bool:
	if not cfg.user_id.is_empty():
		return true
	var res: Dictionary = await request_json(host, cfg, "/Users")
	if not res.ok or not (res.data is Array):
		return false
	var first := ""
	for one: Variant in res.data:
		if not (one is Dictionary):
			continue
		var account: Dictionary = one
		var policy: Variant = account.get("Policy", {})
		if policy is Dictionary and bool((policy as Dictionary).get("IsDisabled", false)):
			continue
		if first.is_empty():
			first = str(account.get("Id", ""))
		if not cfg.username.is_empty() and str(account.get("Name", "")).to_lower() == cfg.username.to_lower():
			cfg.user_id = str(account.get("Id", ""))
			return not cfg.user_id.is_empty()
	cfg.user_id = first
	print("[Jellyfin] no account named '%s': browsing as the first one" % cfg.username)
	return not cfg.user_id.is_empty()


## Ask the server whether this token works: the views (libraries) the account can
## see. {ok: bool, summary: String}.
static func test_connection(host: Node, cfg: JellyfinConfig) -> Dictionary:
	if cfg.base_url.is_empty() or cfg.access_token.is_empty():
		return {"ok": false, "summary": "Enter a server URL and sign in (or paste an API key)"}
	if not await resolve_user(host, cfg):
		return {"ok": false, "summary": "Jellyfin: no account to browse as (check the key and the username)"}
	var res: Dictionary = await request_json(host, cfg, "/Users/%s/Views" % cfg.user_id)
	if not res.ok:
		return {"ok": false, "summary": "Jellyfin: " + describe_error(res)}
	var count := items_of(res.data).size()
	return {"ok": true, "summary": "Jellyfin connected: %d librar%s" % [count, "y" if count == 1 else "ies"]}


## The `Items` of a Jellyfin list reply.
static func items_of(data: Variant) -> Array:
	if data is Dictionary and (data as Dictionary).get("Items") is Array:
		return (data as Dictionary).get("Items")
	return []


## `RunTimeTicks` (null when the server does not know) as whole seconds.
static func seconds_of(item: Dictionary) -> int:
	var ticks: Variant = item.get("RunTimeTicks")
	return int(float(ticks) / TICKS_PER_SECOND) if ticks is float or ticks is int else 0


## A number out of Jellyfin's JSON as an int: 0 for a null or text.
static func num(value: Variant) -> int:
	return int(value) if value is float or value is int else 0


## The path of one of a title's pictures (Primary, Logo, Thumb, Banner, Box, ...),
## with the image's own tag so a changed picture is a new URL.
static func image_endpoint(item_id: String, image_type: String, tag := "", width := IMAGE_WIDTH) -> String:
	var path := "/Items/%s/Images/%s?maxWidth=%d&quality=90" % [item_id, image_type, width]
	return path + ("&tag=" + tag.uri_encode()) if not tag.is_empty() else path


## A URL libVLC can play: the token rides as `api_key` (see above). A film is
## streamed as the server holds it unless the player asked for less.
static func stream_url(cfg: JellyfinConfig, item_id: String, audio: bool) -> String:
	if cfg.base_url.is_empty() or cfg.access_token.is_empty() or item_id.is_empty():
		return ""
	var key := "&api_key=" + cfg.access_token.uri_encode()
	if audio:
		return "%s/Audio/%s/stream?static=true&MediaSourceId=%s%s" % [cfg.base_url, item_id, item_id, key]
	var height := 0
	match cfg.quality:
		JellyfinConfig.QUALITY_1080:
			height = 1080
		JellyfinConfig.QUALITY_720:
			height = 720
	if height == 0:
		return "%s/Videos/%s/stream?static=true&MediaSourceId=%s%s" % [cfg.base_url, item_id, item_id, key]
	# Transcoded down: h264 + aac in a transport stream, which libVLC plays as it arrives.
	return ("%s/Videos/%s/stream.ts?MediaSourceId=%s&VideoCodec=h264&AudioCodec=aac&MaxHeight=%d"
		+ "&MaxAudioChannels=2&DeviceId=%s%s") % [cfg.base_url, item_id, item_id, height, cfg.device_id, key]


## What to tell the player about a failed reply.
static func describe_error(res: Dictionary) -> String:
	var code := int(res.get("code", 0))
	if code == 401 or code == 403:
		return "the token was refused (HTTP %d); sign in again" % code
	if code >= 300 and code < 400:
		return "the server redirected (HTTP %d); check the URL and its scheme" % code
	return str(res.get("error", "no reply"))


static func _send(host: Node, cfg: JellyfinConfig, endpoint: String, method: int,
		body: Variant, download_to: String, timeout: float,
		on_progress: Callable = Callable()) -> Dictionary:
	if cfg.base_url.is_empty() or cfg.access_token.is_empty():
		return {"ok": false, "code": 0, "error": "Jellyfin is not set up", "data": null}
	var res := await KavitaClient._raw(host, cfg.base_url + endpoint, cfg.auth_headers(), method, body,
		download_to, timeout, on_progress)
	if not res.ok:
		push_warning("[Jellyfin] %s %s failed: %s (HTTP %d)" % [
			"POST" if method == HTTPClient.METHOD_POST else "GET", endpoint.get_slice("?", 0), res.error, int(res.code)])
	return res
