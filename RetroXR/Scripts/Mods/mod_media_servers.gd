## What a mod is handed by `ModApi.media_servers()`: the player's Jellyfin and Subsonic /
## Navidrome connections, made once in OPTIONS > Connectors, so a mod that plays from them
## (a decoder, a hi-fi) need not sign in again and its carriers match the menu's.
##
## A mod that works with an OLDER RetroXR checks `api.has_method("media_servers")` and keeps
## its own sign-in when it is missing; API_VERSION is not bumped for this on purpose, since a
## bump would make an older RetroXR REFUSE the mod instead of letting it fall back.
##
## What is not here: the access token and the password. `stream_url` hands out the address a
## player opens NOW (it carries the credential libVLC cannot send as a header); do not store
## it or show it. A path (`jellyfin://video/<id>`, `jellyfin://audio/<id>`,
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
