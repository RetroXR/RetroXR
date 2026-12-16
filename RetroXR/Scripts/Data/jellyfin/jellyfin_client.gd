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
	# Without a token in the header: the exchange is what makes one (and a token already kept
	# stays where it is until this one replaces it).
	var res := await KavitaClient._raw(host, cfg.base_url + "/Users/AuthenticateByName",
		cfg.auth_headers(false), HTTPClient.METHOD_POST, {"Username": user, "Pw": password}, "", 30.0)
	var code := int(res.code)
	if code == 401 or code == 403:
		print("[Jellyfin] sign-in as '%s' refused (HTTP %d)" % [user, code])
		return {"ok": false, "error": "Jellyfin refused the username or password"}
	if not res.ok or not (res.data is Dictionary):
		print("[Jellyfin] sign-in as '%s' failed: %s" % [user, describe_error(res)])
		return {"ok": false, "error": "Jellyfin: " + describe_error(res)}
	return _adopt_session(cfg, res.data, user, "'%s'" % user)


## Keep what a sign-in answered (AuthenticationResult): the access token and the account's id.
## `who` only names the sign-in in the log. {ok, error, user}.
static func _adopt_session(cfg: JellyfinConfig, data: Dictionary, user: String, who: String) -> Dictionary:
	var token := str(data.get("AccessToken", "")).strip_edges()
	var account: Variant = data.get("User", {})
	var id := str((account as Dictionary).get("Id", "")) if account is Dictionary else ""
	if token.is_empty() or id.is_empty():
		print("[Jellyfin] sign-in as %s answered with no token or no account" % who)
		return {"ok": false, "error": "Jellyfin signed in but gave no access token"}
	if user.is_empty() and account is Dictionary:
		user = str((account as Dictionary).get("Name", ""))
	cfg.access_token = token
	cfg.user_id = id
	cfg.username = user
	print("[Jellyfin] signed in as %s; a new access token is kept (%d chars), the password is not" % [who, token.length()])
	return {"ok": true, "error": "", "user": user}


## Quick Connect, the sign-in with no password typed: the server makes a short CODE, the
## player enters it in Jellyfin on a device that is already signed in (profile > Quick
## Connect), and the server then hands this install a token. `on_code(code: String)` is called
## once with the code to show; the answer is polled every `interval` seconds for up to
## `timeout`, and `cancelled` (a Callable returning bool) ends the wait early.
## {ok, error, user, cancelled}.
static func quick_connect(host: Node, cfg: JellyfinConfig, on_code: Callable, interval := 3.0,
		timeout := 300.0, cancelled: Callable = Callable()) -> Dictionary:
	if cfg.base_url.is_empty():
		return {"ok": false, "error": "Enter the server URL first"}
	var started := await KavitaClient._raw(host, cfg.base_url + "/QuickConnect/Initiate",
		cfg.auth_headers(false), HTTPClient.METHOD_POST, null, "", 30.0)
	if not started.ok or not (started.data is Dictionary):
		var code := int(started.code)
		print("[Jellyfin] Quick Connect could not start: %s" % describe_error(started))
		if code == 401 or code == 403 or code == 404:
			return {"ok": false, "error": "Quick Connect is off on this server (Dashboard > General)"}
		return {"ok": false, "error": "Jellyfin: " + describe_error(started)}
	var secret := str((started.data as Dictionary).get("Secret", ""))
	var code_text := str((started.data as Dictionary).get("Code", ""))
	if secret.is_empty() or code_text.is_empty():
		print("[Jellyfin] Quick Connect answered with no code")
		return {"ok": false, "error": "Jellyfin gave no Quick Connect code"}
	print("[Jellyfin] Quick Connect started: waiting for the code to be entered (up to %d s)" % int(timeout))
	if on_code.is_valid():
		on_code.call(code_text)
	var waited := 0.0
	while waited <= timeout:
		if cancelled.is_valid() and bool(cancelled.call()):
			print("[Jellyfin] Quick Connect cancelled")
			return {"ok": false, "error": "Quick Connect cancelled", "cancelled": true}
		var poll := await KavitaClient._raw(host, cfg.base_url + "/QuickConnect/Connect?secret=" + secret.uri_encode(),
			cfg.auth_headers(false), HTTPClient.METHOD_GET, null, "", 30.0)
		if not is_instance_valid(host) or not host.is_inside_tree():
			return {"ok": false, "error": "menu closed"}
		if poll.ok and poll.data is Dictionary and bool((poll.data as Dictionary).get("Authenticated", false)):
			break
		if not poll.ok and int(poll.code) != 0:
			# 404/401: the server has forgotten the code (it keeps one for a few minutes).
			print("[Jellyfin] Quick Connect poll failed: %s" % describe_error(poll))
			return {"ok": false, "error": "The Quick Connect code expired; try again"}
		await host.get_tree().create_timer(interval).timeout
		waited += interval
	if waited > timeout:
		print("[Jellyfin] Quick Connect: the code was never entered")
		return {"ok": false, "error": "Nobody entered the Quick Connect code in time"}
	var res := await KavitaClient._raw(host, cfg.base_url + "/Users/AuthenticateWithQuickConnect",
		cfg.auth_headers(false), HTTPClient.METHOD_POST, {"Secret": secret}, "", 30.0)
	if not res.ok or not (res.data is Dictionary):
		print("[Jellyfin] Quick Connect sign-in failed: %s" % describe_error(res))
		return {"ok": false, "error": "Jellyfin: " + describe_error(res)}
	return _adopt_session(cfg, res.data, "", "Quick Connect")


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


## A Live TV channel has no file to stream: the server has to tune its input first.
## PlaybackInfo with AutoOpenLiveStream does that and answers with the media source and
## the live stream it opened, which the stream request must name (Jellyfin's own clients
## play Live TV the same way). The transcode carries the LiveStreamId, so the server
## closes the stream when libVLC hangs up. "" when the server would not open it.
static func open_live(host: Node, cfg: JellyfinConfig, id: String) -> String:
	if not cfg.is_configured() or id.is_empty() or not await resolve_user(host, cfg):
		return ""
	var body := {"UserId": cfg.user_id, "AutoOpenLiveStream": true, "IsPlayback": true}
	var res: Dictionary = await request_json(host, cfg, "/Items/%s/PlaybackInfo" % id.uri_encode(),
		HTTPClient.METHOD_POST, body)
	if not res.ok or not res.data is Dictionary:
		return ""
	var sources: Variant = (res.data as Dictionary).get("MediaSources")
	if not sources is Array or (sources as Array).is_empty() or not (sources as Array)[0] is Dictionary:
		push_warning("[Jellyfin] Live TV channel %s: the server offered no media source" % id)
		return ""
	var source: Dictionary = (sources as Array)[0]
	return live_url(cfg, id, str(source.get("Id", "")), str(source.get("LiveStreamId", "")),
		str((res.data as Dictionary).get("PlaySessionId", "")))


## Live inputs need a continuous transport stream, even at original resolution. The ids
## are open_live's: the source to play and, when the server had to open one, its live stream.
static func live_url(cfg: JellyfinConfig, id: String, source_id: String, live_stream_id := "",
		play_session_id := "") -> String:
	if not cfg.is_configured() or id.is_empty() or source_id.is_empty():
		return ""
	var url := ("%s/Videos/%s/stream.ts?MediaSourceId=%s&VideoCodec=h264&AudioCodec=aac&MaxAudioChannels=2"
		+ "&DeviceId=%s") % [cfg.base_url, id.uri_encode(), source_id.uri_encode(), cfg.device_id.uri_encode()]
	if not live_stream_id.is_empty():
		url += "&LiveStreamId=" + live_stream_id.uri_encode()
	if not play_session_id.is_empty():
		url += "&PlaySessionId=" + play_session_id.uri_encode()
	return url + "&api_key=" + cfg.access_token.uri_encode()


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
