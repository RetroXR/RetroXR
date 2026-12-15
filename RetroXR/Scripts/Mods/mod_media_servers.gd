## What a mod is handed by `ModApi.media_servers()`: the player's Jellyfin and Subsonic /
## Navidrome connections, made once in OPTIONS > Connectors, so a mod that plays from them
## (a decoder, a hi-fi) need not sign in again and its carriers match the menu's.
##
## A mod that works with an OLDER RetroXR checks `api.has_method("media_servers")` and keeps
## its own sign-in when it is missing; API_VERSION is not bumped for this on purpose, since a
## bump would make an older RetroXR REFUSE the mod instead of letting it fall back.
##
## No method RETURNS the password or the token as such, but this is not a wall against a mod:
## `stream_url` and `open_url` hand out addresses that CARRY the credential (Jellyfin's
## `api_key`, Subsonic's token and salt: libVLC cannot send a header), and `request` /
## `download` make any call, any method, as the player. An installed mod is trusted with the
## player's server account; do not store, log or show those addresses. A path (`jellyfin://video/<id>`, `jellyfin://audio/<id>`,
## `subsonic://song/<id>`) is what a mod keeps, and what a saved scene, a playlist and a
## netplay peer carry; it is resolved against the player's own server when it plays.
class_name ModMediaServers
extends RefCounted

const KIND_JELLYFIN := "jellyfin"
const KIND_SUBSONIC := "subsonic"


## The servers this RetroXR knows.
func kinds() -> PackedStringArray:
	return PackedStringArray([KIND_JELLYFIN, KIND_SUBSONIC])


## Whether the player has set `kind` up and switched it on (OPTIONS > Connectors).
func is_configured(kind: String) -> bool:
	match kind:
		KIND_JELLYFIN:
			return RemoteMedia.jellyfin_config().is_configured()
		KIND_SUBSONIC:
			return RemoteMedia.subsonic_config().is_configured()
	return false


## The server's address, for a line on screen. Empty when it is not set up.
func server_url(kind: String) -> String:
	match kind:
		KIND_JELLYFIN:
			return RemoteMedia.jellyfin_config().base_url
		KIND_SUBSONIC:
			return RemoteMedia.subsonic_config().base_url
	return ""


func video_path(item_id: String) -> String:
	return RemoteMedia.video_path(item_id)


func audio_path(item_id: String) -> String:
	return RemoteMedia.audio_path(item_id)


func song_path(song_id: String) -> String:
	return RemoteMedia.song_path(song_id)


func is_remote(path: String) -> bool:
	return RemoteMedia.is_remote(path)


## The address to open now for a remote `path`; "" when its server is not set up or the
## path is not a remote one (a plain file is returned as it is). Not to be stored.
func stream_url(path: String) -> String:
	return RemoteMedia.playable(path)


## What to call a track or a film on a screen: the title its carrier's manifest gave a remote `path`
## (the playlist is read first: `RomLibrary.music_tracks(album)`), the file's name for a plain one.
## Never the id in a remote address.
func track_title(path: String) -> String:
	return RemoteMedia.display_name(path)


## What to tell the player when `path` cannot play ("" when it can).
func problem(path: String) -> String:
	return RemoteMedia.problem(path)


## ── Speaking to the server as the player's own account ──
##
## A mod that is a whole CLIENT (a decoder that browses a library, a hi-fi that lists albums) needs more than
## paths and a stream address, but is never handed the credential: the connection answers for it. `request`
## and `download` make the call with the player's sign-in (the game signs it), `open_url` hands out the one
## address to open NOW, as `stream_url` does. All three wait for the reply, so call them with `await`, from a
## node that is in the tree (`host`: the request lives under it).

## Who the connection speaks as, for the paths a server's API builds from it. Jellyfin: {user_id, user,
## device_id}; Subsonic: {user}. Empty when `kind` is not set up. Never a secret.
func account(kind: String) -> Dictionary:
	match kind:
		KIND_JELLYFIN:
			var jf := RemoteMedia.jellyfin_config()
			if jf.is_configured():
				return {"user_id": jf.user_id, "user": jf.username, "device_id": jf.device_id}
		KIND_SUBSONIC:
			var sb := RemoteMedia.subsonic_config()
			if sb.is_configured():
				return {"user": sb.username}
	return {}


## One call to the server, as the player. Jellyfin: `endpoint` is the path with its query ("/Users/<id>/Views"),
## `body` the JSON to send (null for none). Subsonic: `endpoint` is the method ("getAlbum"), `body` its
## parameters (a Dictionary of name -> value; always a GET). {ok, code, error, data}: `data` is the parsed JSON
## (Subsonic: its `subsonic-response`); code 0 = no answer, 401/403 = the player's sign-in was refused.
func request(kind: String, host: Node, endpoint: String, method: int = HTTPClient.METHOD_GET,
		body: Variant = null) -> Dictionary:
	match kind:
		KIND_JELLYFIN:
			var jf := RemoteMedia.jellyfin_config()
			if jf.is_configured():
				return await JellyfinClient.request_json(host, jf, endpoint, method, body)
		KIND_SUBSONIC:
			var cfg := RemoteMedia.subsonic_config()
			if cfg.is_configured():
				return await SubsonicClient.request_json(host, cfg, endpoint, body if body is Dictionary else {})
	return {"ok": false, "code": 0, "error": "%s is not set up" % kind, "data": null}


## A call whose answer is a FILE (a subtitle, a cover, a song): saved to `to_path`. Arguments as `request`;
## Subsonic's parameters go in `params`. {ok, code, error}.
func download(kind: String, host: Node, endpoint: String, to_path: String, params: Dictionary = {}) -> Dictionary:
	match kind:
		KIND_JELLYFIN:
			var jf := RemoteMedia.jellyfin_config()
			if jf.is_configured():
				return await JellyfinClient.download(host, jf, endpoint, to_path)
		KIND_SUBSONIC:
			var cfg := RemoteMedia.subsonic_config()
			if cfg.is_configured():
				return await SubsonicClient.download(host, cfg, endpoint, params, to_path)
	return {"ok": false, "code": 0, "error": "%s is not set up" % kind, "data": null}


## The address of `endpoint` to open NOW (a player cannot send a header, so it carries the credential): like
## `stream_url`, never to be stored, logged or shown. Jellyfin: the path with its query; Subsonic: the method,
## with `params`. "" when `kind` is not set up.
func open_url(kind: String, endpoint: String, params: Dictionary = {}) -> String:
	match kind:
		KIND_JELLYFIN:
			var jf := RemoteMedia.jellyfin_config()
			if not jf.is_configured():
				return ""
			# The first parameter opens the query when the endpoint has none ("/Videos/x/stream" + params
			# came out as ".../stream&static=true?api_key=", a path the server does not have).
			var url := jf.base_url + endpoint
			for key: Variant in params:
				url += ("&" if url.contains("?") else "?") + "%s=%s" % [str(key).uri_encode(), str(params[key]).uri_encode()]
			url += ("&" if url.contains("?") else "?") + "api_key=" + jf.access_token.uri_encode()
			return url
		KIND_SUBSONIC:
			var sb := RemoteMedia.subsonic_config()
			return SubsonicClient.url(sb, endpoint, params) if sb.is_configured() else ""
	return ""


## The carriers `entries` (Array of {path, seconds, title}) make for `carrier_kind` ("vhs", "dvd",
## "cd" or "cassette"), cut by running time as the menu's are: [{title, set_title, entries,
## side_b_from, seconds, part, parts, capacity}]. Writes nothing.
func plan(title: String, entries: Array, carrier_kind: String) -> Array[Dictionary]:
	return RemoteCarriers.plan(title, entries, carrier_kind)


## Write the manifest a carrier is, and return its path ("" on failure): the file a tape's,
## disc's or cassette's `video_path` / `dvd_path` / `album_path` holds. `side_b_from` is the
## entry where a cassette's side B begins (-1 for none).
func make_manifest(title: String, entries: Array, side_b_from := -1) -> String:
	return RemoteMedia.write_manifest(title, entries, side_b_from)
