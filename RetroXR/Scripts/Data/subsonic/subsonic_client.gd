## SubsonicClient — the one place that talks to a Subsonic-API server (Navidrome,
## Airsonic, gonic, Subsonic).
##
## Every call is `<server>/rest/<method>.view?u=…&t=…&s=…&v=…&c=RetroXR&f=json`:
## the credential is the salt/token pair in the QUERY, because that is the
## protocol. So a Subsonic URL always holds it — which is why a scene never keeps
## one: it keeps `subsonic://song/<id>` and the URL is made when the song plays
## (RemoteMedia.playable). The transport (HTTPRequest, no redirects, a .part file
## for a download) is KavitaClient's `_raw`.
##
## A failure is HTTP 200 with `"status": "failed"` and an `error {code, message}`
## inside the body; `request_json` turns that into the same {ok:false} a bad HTTP
## status is. A stream or a download can fail the same way, with that document where
## the audio should be: `download` looks at what arrived.
class_name SubsonicClient
extends RefCounted


## The error codes the player can act on (the rest are shown as the server says).
const ERR_WRONG_CREDENTIALS := 40
const ERR_TOKEN_UNSUPPORTED := 41
const ERR_NOT_AUTHORIZED := 50
const ERR_NOT_FOUND := 70


## The full URL of a method with its extra parameters (a Dictionary of name ->
## value, each percent-encoded here).
static func url(cfg: SubsonicConfig, method: String, params: Dictionary = {}) -> String:
	var query := cfg.auth_query()
	for key: Variant in params:
		query += "&%s=%s" % [str(key).uri_encode(), str(params[key]).uri_encode()]
	return "%s/rest/%s.view?%s" % [cfg.base_url, method, query]


## {ok, code, error, data} for a JSON method; `data` is the `subsonic-response`
## object. A server-side failure is {ok:false, code:<Subsonic error code>}.
static func request_json(host: Node, cfg: SubsonicConfig, method: String,
		params: Dictionary = {}) -> Dictionary:
	if cfg.base_url.is_empty() or cfg.token.is_empty():
		return {"ok": false, "code": 0, "error": "Subsonic is not set up", "data": null}
	var res := await KavitaClient._raw(host, url(cfg, method, params), PackedStringArray(),
		HTTPClient.METHOD_GET, null, "", 30.0)
	if not res.ok:
		push_warning("[Subsonic] %s failed: %s (HTTP %d)" % [method, res.error, int(res.code)])
		return res
	return _unwrap(res, method)


## Download a method's body (a cover, a song) into `path` via a .part file.
## {ok, code, error}. A reply that is Subsonic's error document and not the file
## asked for is a failure, and leaves nothing behind.
static func download(host: Node, cfg: SubsonicConfig, method: String, params: Dictionary,
		path: String, on_progress: Callable = Callable()) -> Dictionary:
	if cfg.base_url.is_empty() or cfg.token.is_empty():
		return {"ok": false, "code": 0, "error": "Subsonic is not set up", "data": null}
	var part := path + ".part"
	var res := await KavitaClient._raw(host, url(cfg, method, params), PackedStringArray(),
		HTTPClient.METHOD_GET, null, part, 0.0, on_progress)
	if not res.ok:
		DirAccess.remove_absolute(part)
		push_warning("[Subsonic] %s failed: %s (HTTP %d)" % [method, res.error, int(res.code)])
		return res
	var failure := _error_document(part)
	if not failure.is_empty():
		DirAccess.remove_absolute(part)
		push_warning("[Subsonic] %s answered with an error: %s" % [method, failure])
		return {"ok": false, "code": 0, "error": failure, "data": null}
	if DirAccess.rename_absolute(part, path) != OK:
		DirAccess.remove_absolute(part)
		return {"ok": false, "code": 0, "error": "could not save the file", "data": null}
	return res


## Sign in with a username and password, once: a new salt is made, the token derived
## from them, and the pair proven with a ping before it goes into `cfg`. The
## password goes nowhere. {ok, error, user}.
static func sign_in(host: Node, cfg: SubsonicConfig, user: String, password: String) -> Dictionary:
	if cfg.base_url.is_empty() or user.is_empty() or password.is_empty():
		return {"ok": false, "error": "Enter the server URL, a username and a password"}
	var probe := SubsonicConfig.new()
	probe.base_url = cfg.base_url
	probe.username = user
	probe.salt = str(randi()).md5_text().left(12)
	probe.token = SubsonicConfig.token_for(password, probe.salt)
	var res := await request_json(host, probe, "ping")
	if not res.ok:
		var wrong := int(res.code) == ERR_WRONG_CREDENTIALS or int(res.code) == 401 or int(res.code) == 403
		print("[Subsonic] sign-in as '%s' %s: %s" % [user, "refused" if wrong else "failed", describe_error(res)])
		return {"ok": false, "error": "Subsonic refused the username or password" if wrong
			else "Subsonic: " + describe_error(res)}
	cfg.username = user
	cfg.salt = probe.salt
	cfg.token = probe.token
	print("[Subsonic] signed in as '%s'; a salt and token are kept, the password is not" % user)
	return {"ok": true, "error": "", "user": user}


## Ask the server whether these credentials work. {ok: bool, summary: String}.
static func test_connection(host: Node, cfg: SubsonicConfig) -> Dictionary:
	if cfg.base_url.is_empty() or cfg.token.is_empty():
		return {"ok": false, "summary": "Enter a server URL and sign in"}
	var res: Dictionary = await request_json(host, cfg, "ping")
	if not res.ok:
		return {"ok": false, "summary": "Subsonic: " + describe_error(res)}
	var data: Dictionary = res.data
	var who := str(data.get("type", ""))
	if not who.is_empty():
		who += " " + str(data.get("serverVersion", ""))
	return {"ok": true, "summary": "Subsonic connected%s (API %s)" % [
		" to " + who.strip_edges() if not who.is_empty() else "", str(data.get("version", "?"))]}


## A song's length in seconds (Subsonic gives whole seconds; 0 when it does not know).
static func seconds_of(song: Dictionary) -> int:
	return num(song.get("duration"))


## A number out of the JSON as an int: 0 for a null or text.
static func num(value: Variant) -> int:
	return int(value) if value is float or value is int else 0


## A list that Subsonic returns as one object when it holds one thing in some
## servers' XML-to-JSON: always an Array here.
static func list_of(value: Variant) -> Array:
	if value is Array:
		return value
	return [value] if value is Dictionary else []


## A URL libVLC can play for a song (see the header on why it holds the credential).
## `max_bitrate` 0 = as the server holds it.
static func stream_url(cfg: SubsonicConfig, song_id: String) -> String:
	if cfg.base_url.is_empty() or cfg.token.is_empty() or song_id.is_empty():
		return ""
	var params := {"id": song_id}
	if cfg.max_bitrate > 0:
		params["maxBitRate"] = cfg.max_bitrate
	else:
		params["format"] = "raw"
	return url(cfg, "stream", params)


## What to tell the player about a failed reply.
static func describe_error(res: Dictionary) -> String:
	var code := int(res.get("code", 0))
	if code == ERR_WRONG_CREDENTIALS or code == 401 or code == 403:
		return "the username or password was refused (code %d); sign in again" % code
	if code == ERR_TOKEN_UNSUPPORTED:
		return "this server does not take token sign-in (an LDAP account)"
	if code >= 300 and code < 400:
		return "the server redirected (HTTP %d); check the URL and its scheme" % code
	return str(res.get("error", "no reply"))


static func _unwrap(res: Dictionary, method: String) -> Dictionary:
	var data: Variant = res.data
	if not (data is Dictionary) or not ((data as Dictionary).get("subsonic-response") is Dictionary):
		return {"ok": false, "code": 0, "error": "not a Subsonic reply", "data": null}
	var body: Dictionary = (data as Dictionary).get("subsonic-response")
	if str(body.get("status", "")) != "ok":
		var failure: Variant = body.get("error", {})
		var code := num((failure as Dictionary).get("code")) if failure is Dictionary else 0
		var message := str((failure as Dictionary).get("message", "")) if failure is Dictionary else ""
		push_warning("[Subsonic] %s answered with error %d: %s" % [method, code, message])
		return {"ok": false, "code": code, "error": message if not message.is_empty() else "error %d" % code, "data": body}
	return {"ok": true, "code": int(res.code), "error": "", "data": body}


## The message of a Subsonic error document if `path` holds one where a file should
## be ("" when it holds a file). Only a small file is looked at.
static func _error_document(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var size := file.get_length()
	if size > 4096:
		return ""
	var text := file.get_buffer(size).get_string_from_utf8()
	if not text.contains("subsonic-response") or not text.contains("failed"):
		return ""
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary and (parsed as Dictionary).get("subsonic-response") is Dictionary:
		var failure: Variant = ((parsed as Dictionary).get("subsonic-response") as Dictionary).get("error", {})
		if failure is Dictionary:
			return str((failure as Dictionary).get("message", "the server refused"))
	return "the server answered with an error document"
