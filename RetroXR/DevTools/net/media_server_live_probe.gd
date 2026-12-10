extends Node
## A REAL Jellyfin and/or Subsonic (Navidrome) server through RetroXR's own catalog, carrier and art code
## (needs the network): the connection, the libraries, a title's entries, the carriers a film or an album
## makes and the pictures written beside them, and a refused credential as the control.
##
## Servers and credentials come from the environment and are never saved, printed or written to the repo:
##   JELLYFIN_URL=http://host:8096  JELLYFIN_KEY=<api key>  (or JELLYFIN_USER + JELLYFIN_PASS)
##   SUBSONIC_URL=http://host:4533  SUBSONIC_USER=<user>  SUBSONIC_PASS=<password>
##   godot --path RetroXR res://DevTools/net/media_server_live_probe.tscn
## Reads only. The configurations stay in memory (RemoteMedia.live_*), nothing is downloaded as a file of
## the library, and what is written (manifests, pictures) is under user://remote_media/ and removed after.

var _failed := 0


func _ready() -> void:
	get_tree().create_timer(300.0).timeout.connect(func() -> void:
		print("[msprobe] TIMEOUT")
		get_tree().quit(2))
	var ran := false
	for i in 1200:
		if ModelWarmer.is_warmed():
			break
		await get_tree().process_frame
	if not OS.get_environment("JELLYFIN_URL").is_empty():
		ran = true
		await _jellyfin()
	if not OS.get_environment("SUBSONIC_URL").is_empty():
		ran = true
		await _subsonic()
	if not ran:
		print("[msprobe] set JELLYFIN_URL (+ JELLYFIN_KEY, or JELLYFIN_USER and JELLYFIN_PASS) and/or SUBSONIC_URL SUBSONIC_USER SUBSONIC_PASS")
		get_tree().quit(2)
		return
	print("[msprobe] DONE, %d failed" % _failed)
	get_tree().quit(1 if _failed else 0)


func _check(ok: bool, what: String, detail := "") -> void:
	if not ok:
		_failed += 1
	print("[msprobe] %s  %s%s" % ["PASS" if ok else "FAIL", what, ("  -- " + detail) if detail else ""])


func _jellyfin() -> void:
	var cfg := JellyfinConfig.new()
	cfg.enabled = true
	cfg.base_url = JellyfinConfig.normalize_url(OS.get_environment("JELLYFIN_URL"))
	cfg.access_token = OS.get_environment("JELLYFIN_KEY").strip_edges()
	if cfg.access_token.is_empty():
		var made: Dictionary = await JellyfinClient.sign_in(self, cfg, OS.get_environment("JELLYFIN_USER"),
			OS.get_environment("JELLYFIN_PASS"))
		_check(made.ok, "jellyfin/ sign in (makes a device session named RetroXR: revoke it in the dashboard)", str(made.get("error", "")))
		if not made.ok:
			return
	RemoteMedia.live_jellyfin = cfg
	var t: Dictionary = await JellyfinClient.test_connection(self, cfg)
	_check(t.ok, "jellyfin/ connection test", str(t.summary))
	if not t.ok:
		return
	var wrong := JellyfinConfig.new()
	wrong.base_url = cfg.base_url
	wrong.access_token = "not-a-token"
	wrong.user_id = cfg.user_id
	var refused: Dictionary = await JellyfinCatalog.libraries(self, wrong)
	_check(not refused.ok, "jellyfin/ control: a wrong token is refused", str(refused.get("error", "")))
	var libs: Dictionary = await JellyfinCatalog.libraries(self, cfg)
	_check(libs.ok and not (libs.items as Array).is_empty(), "jellyfin/ libraries", "%d" % (libs.items as Array).size())
	for lib: Dictionary in libs.items:
		var kids: Dictionary = await JellyfinCatalog.children(self, cfg, lib)
		print("[msprobe] library '%s' (%s): %d title(s)" % [lib.title, lib.get("collection", ""), (kids.items as Array).size()])
		var pick := _first_of(kids.items, ["movie", "series", "album", "playlist"])
		if pick.is_empty():
			continue
		var res: Dictionary = await JellyfinCatalog.entries_of(self, cfg, pick)
		_check(res.ok and not (res.entries as Array).is_empty(), "jellyfin/ '%s' entries" % pick.title, "%d" % (res.entries as Array).size())
		if res.ok:
			await _carriers(pick, res.entries)
		break
	RemoteMedia.live_jellyfin = null


func _subsonic() -> void:
	var cfg := SubsonicConfig.new()
	cfg.enabled = true
	cfg.base_url = SubsonicConfig.normalize_url(OS.get_environment("SUBSONIC_URL"))
	var made: Dictionary = await SubsonicClient.sign_in(self, cfg, OS.get_environment("SUBSONIC_USER"),
		OS.get_environment("SUBSONIC_PASS"))
	_check(made.ok, "subsonic/ sign in (a salt and a token; the password goes nowhere)", str(made.get("error", "")))
	if not made.ok:
		return
	RemoteMedia.live_subsonic = cfg
	var wrong := SubsonicConfig.new()
	wrong.base_url = cfg.base_url
	wrong.username = cfg.username
	wrong.salt = "x"
	wrong.token = "y"
	var refused: Dictionary = await SubsonicCatalog.albums(self, wrong)
	_check(not refused.ok, "subsonic/ control: a wrong token is refused (HTTP 200, status failed)", str(refused.get("error", "")))
	var albums: Dictionary = await SubsonicCatalog.albums(self, cfg)
	_check(albums.ok and not (albums.items as Array).is_empty(), "subsonic/ albums", "%d" % (albums.items as Array).size())
	if albums.ok and not (albums.items as Array).is_empty():
		var album: Dictionary = albums.items[0]
		var res: Dictionary = await SubsonicCatalog.entries_of(self, cfg, album)
		_check(res.ok and not (res.entries as Array).is_empty(), "subsonic/ '%s' songs" % album.title, "%d" % (res.entries as Array).size())
		if res.ok:
			await _carriers(album, res.entries)
	var lists: Dictionary = await SubsonicCatalog.playlists(self, cfg)
	_check(lists.ok, "subsonic/ playlists", "%d" % (lists.items as Array).size())
	RemoteMedia.live_subsonic = null


## The carriers an item makes for each kind that suits it, with the pictures written beside them.
func _carriers(item: Dictionary, entries: Array) -> void:
	var kinds: Array = ["cd", "cassette"] if bool(item.get("audio", false)) else ["vhs", "dvd"]
	for kind: String in kinds:
		var made: Array[Dictionary] = await RemoteCarriers.build(self, item, kind, entries)
		_check(not made.is_empty(), "%s/ '%s' as %s: %d carrier(s)" % [item.server, item.title, kind, made.size()])
		for c: Dictionary in made:
			var face := RemoteMedia.sidecar_path(str(c.path))
			print("[msprobe]   %s  %.0f min, picture %s" % [c.title, float(c.seconds) / 60.0, "yes" if FileAccess.file_exists(face) else "none (the painted label)"])
		if not made.is_empty():
			var plain := RomLibrary.playlist_entries(str(made[0].path),
				RomLibrary.MUSIC_EXTENSIONS if bool(item.get("audio", false)) else RomLibrary.VIDEO_EXTENSIONS)
			_check(not plain.is_empty(), "%s/ the first manifest reads back through the library's own playlist code" % item.server)
			var url := RemoteMedia.playable(str(plain[0])) if not plain.is_empty() else ""
			_check(url.begins_with("http"), "%s/ and its first entry resolves to an address to play now (not printed)" % item.server)


func _first_of(items: Array, kinds: Array) -> Dictionary:
	for kind: String in kinds:
		for item: Dictionary in items:
			if str(item.kind) == kind:
				return item
	return {}
