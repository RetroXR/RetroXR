## A media server (Jellyfin, Subsonic) on the Videos, DVDs, Cassettes and CDs tabs:
## the library as rows of cover and title, and on each row that can become something,
## two buttons -- STREAM (the object that spawns carries a link, nothing is downloaded)
## and DOWNLOAD (the original files come down into the library, chapters and menus
## kept, the player's decision). What a title becomes is the tab's: a tape (Videos), a
## disc in its case (DVDs and CDs), a cassette (Cassettes). A film, an album or a song
## is one carrier; a series, a season or a long album is several, cut by running time
## (MediaSplitter) and spawned together.
##
## The data is JellyfinCatalog / SubsonicCatalog's, the carriers RemoteCarriers',
## the pictures RemoteArt's, the files RemoteDownloads'. This node is only the page
## stack, the rows and the buttons. The connection is OPTIONS > Connectors.
##
## Kept across tab rebuilds (SpawnView re-parents it), so a download carries on.
## Hidden while its server is not set up.
class_name MediaServerBrowser
extends VBoxContainer


## `carriers` is RemoteCarriers.build's list: [{path, title, seconds, part, parts}], paths of
## manifests. `kind` is the tab's MediaSplitter kind. The view spawns them.
signal carriers_requested(kind: String, carriers: Array)
## Local paths (what the tab's folder lists now) of a finished download.
signal downloaded(kind: String, paths: Array)
## The Posters tab (`kind` POSTER): the picture of a row, written as a PNG on this device.
signal poster_requested(path: String)

const ROW_HEIGHT := 100
const SERVER_JELLYFIN := "jellyfin"
const SERVER_SUBSONIC := "subsonic"
## The Posters tab's `kind`: the rows are the same, and a row's buttons hang its PICTURE on a
## wall (the cover / poster, and a film's wide backdrop) instead of making a carrier.
const POSTER := "poster"
## Jellyfin library types each side of the shelf shows (an empty type is a library the server did not name).
const VIDEO_LIBRARIES := ["movies", "tvshows", "homevideos", "musicvideos", "boxsets", "playlists", ""]
const MUSIC_LIBRARIES := ["music", "playlists", "musicvideos"]

## "jellyfin" or "subsonic".
var server := SERVER_JELLYFIN
## The tab's carrier kind (MediaSplitter.VHS, DVD, CD or CASSETTE).
var kind := MediaSplitter.VHS
var shown := true:
	set(value):
		shown = value
		visible = shown and _configured()

var _config
var _identity := ""
var _head: VBoxContainer
var _back: Button
var _title: Label
var _filter: LineEdit
var _search_row: HBoxContainer
var _search: LineEdit
var _status: Label
var _list: VirtualRowList
## The pages, deepest last: {title, item (the container opened, {} for home), items, page, more, query}.
var _stack: Array[Dictionary] = []
var _rows: Array = []
var _load_token := 0
var _covers: Dictionary = {}
var _covers_wanted: Dictionary = {}
var _busy: Dictionary = {}
var _queue: Array[Dictionary] = []
var _downloading := false


func _ready() -> void:
	add_theme_constant_override("separation", int(MenuTheme.metric(&"gap")))
	_head = VBoxContainer.new()
	_head.name = "%sHead" % server.capitalize()
	_head.add_theme_constant_override("separation", int(MenuTheme.metric(&"gap")))
	add_child(_head)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	_head.add_child(header)
	_back = Button.new()
	_back.add_theme_font_override("font", MenuIcons.symbols())
	_back.text = "%s  Back" % String.chr(MenuIcons.BACK)
	_back.theme_type_variation = &"QuietButton"
	_back.focus_mode = Control.FOCUS_NONE
	_back.custom_minimum_size = Vector2(150, 52)
	_back.pressed.connect(_go_back)
	header.add_child(_back)
	_title = Label.new()
	_title.theme_type_variation = &"HeaderLabel"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.clip_text = true
	header.add_child(_title)
	var reload := Button.new()
	reload.text = String.chr(MenuIcons.RETRY)
	reload.theme_type_variation = &"QuietButton"
	reload.focus_mode = Control.FOCUS_NONE
	reload.add_theme_font_override("font", MenuIcons.symbols())
	reload.add_theme_font_size_override("font_size", 22)
	reload.custom_minimum_size = Vector2(64, 52)
	reload.tooltip_text = "Reload from " + _server_name()
	reload.pressed.connect(_reload)
	header.add_child(reload)
	_head.add_child(HSeparator.new())
	_filter = LineEdit.new()
	_filter.clear_button_enabled = true
	_filter.placeholder_text = "Filter this page…"
	_filter.custom_minimum_size = Vector2(0, 52)
	_filter.text_changed.connect(func(_t: String) -> void: _apply_filter())
	_head.add_child(_filter)
	# A search over the whole server is Subsonic's (search3); Jellyfin is browsed by library.
	_search_row = HBoxContainer.new()
	_search_row.add_theme_constant_override("separation", 8)
	_search_row.visible = false
	_head.add_child(_search_row)
	_search = LineEdit.new()
	_search.placeholder_text = "Search %s…" % _server_name()
	_search.clear_button_enabled = true
	_search.custom_minimum_size = Vector2(0, 52)
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_submitted.connect(_run_search)
	_search_row.add_child(_search)
	var go := Button.new()
	go.text = "Search"
	go.custom_minimum_size = Vector2(120, 52)
	go.pressed.connect(func() -> void: _run_search(_search.text))
	_search_row.add_child(go)
	_status = Label.new()
	_status.theme_type_variation = &"HintLabel"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.visible = false
	_head.add_child(_status)
	refresh()


## Read the settings again (SpawnView calls it each time the tab is built).
func refresh() -> void:
	_config = _load_config()
	visible = shown and _configured()
	if is_instance_valid(_head):
		_head.visible = visible
	if not visible:
		return
	var identity := "%s\n%s" % [str(_config.base_url), str(_config.access_token if server == SERVER_JELLYFIN else _config.token)]
	if identity != _identity or _stack.is_empty():
		_identity = identity
		_stack.clear()
		_covers.clear()
		_covers_wanted.clear()
		_log("browsing %s for %s" % [_config.base_url, kind])
		_open_home()


func _load_config():
	if server == SERVER_JELLYFIN:
		var cfg := JellyfinConfig.new()
		cfg.load_config()
		return cfg
	var sub := SubsonicConfig.new()
	sub.load_config()
	return sub


func _configured() -> bool:
	return _config != null and _config.is_configured()


func _server_name() -> String:
	return "Jellyfin" if server == SERVER_JELLYFIN else "Subsonic"


func _audio_tab() -> bool:
	return RemoteDownloads.is_audio(kind)


func _poster_tab() -> bool:
	return kind == POSTER


func _log(text: String) -> void:
	print("[%s] %s" % [_server_name(), text])


func _say(text: String) -> void:
	_status.text = text
	_status.visible = not text.is_empty()


# ── Pages ────────────────────────────────────────────────────────────────────

func _page() -> Dictionary:
	return _stack.back() if not _stack.is_empty() else {}


func _open_home() -> void:
	_push({"title": _server_name(), "item": {}, "items": [], "page": 0, "more": false})
	await _fill_page()


func _open(item: Dictionary) -> void:
	_push({"title": str(item.title), "item": item, "items": [], "page": 0, "more": false})
	await _fill_page()


func _push(page: Dictionary) -> void:
	_stack.append(page)
	_load_token += 1
	_show(page)


func _go_back() -> void:
	if _stack.size() <= 1:
		return
	_stack.pop_back()
	_load_token += 1
	var page := _page()
	_show(page)
	if (page.items as Array).is_empty():
		await _fill_page()


func _reload() -> void:
	if _stack.is_empty():
		return
	var page := _page()
	page.items = []
	page.page = 0
	page.more = false
	_load_token += 1
	_show(page)
	await _fill_page()


## The page on screen: its header and (when it has any) its rows.
func _show(page: Dictionary) -> void:
	_title.text = str(page.title)
	_back.visible = _stack.size() > 1
	_filter.text = ""
	# Only Subsonic has a search, and only on its home.
	_search_row.visible = server == SERVER_SUBSONIC and _stack.size() == 1
	if is_instance_valid(_list):
		_list.queue_free()
	_list = null
	_rows.clear()
	_say("")
	_make_list()
	_apply_filter()


func _make_list() -> void:
	_list = VirtualRowList.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.row_height = ROW_HEIGHT
	_list.set_row_builder(_build_row)
	_list.set_row_binder(_bind_row)
	add_child(_list)


func _apply_filter() -> void:
	var needle := _filter.text.strip_edges().to_lower()
	_rows.clear()
	for item: Dictionary in _page().get("items", []):
		if needle.is_empty() or str(item.get("title", "")).to_lower().contains(needle):
			_rows.append(item)
	# The page's "load more" row stays under a filter: the matches may be further on.
	if bool(_page().get("more", false)):
		_rows.append({"kind": "more", "title": "Load more…", "id": "", "art": {}})
	if is_instance_valid(_list):
		_list.set_row_count(_rows.size())
		_list.rebind_visible()


## Ask the server for the page's items (the first page, or the next), a reply for a page already left dropped.
func _fill_page() -> void:
	var token := _load_token
	var page := _page()
	_say("Loading…")
	var res: Dictionary = await _fetch(page)
	if token != _load_token or not is_instance_valid(self):
		return
	if not res.ok:
		_say("%s: %s" % [_server_name(), str(res.error)])
		_log("page '%s' failed: %s" % [page.title, res.error])
		return
	(page.items as Array).append_array(res.items)
	page.more = bool(res.get("more", false))
	_say("" if not (page.items as Array).is_empty() else "Nothing here.")
	_apply_filter()


func _fetch(page: Dictionary) -> Dictionary:
	var item: Dictionary = page.item
	if server == SERVER_JELLYFIN:
		var had_user := not str(_config.user_id).is_empty()
		if not await JellyfinClient.resolve_user(self, _config):
			return {"ok": false, "error": "no account to browse as; sign in again in OPTIONS", "items": []}
		if not had_user:
			_keep_resolved_user()
		if item.is_empty():
			var libs: Dictionary = await JellyfinCatalog.libraries(self, _config)
			if libs.ok:
				var wanted: Array = VIDEO_LIBRARIES + MUSIC_LIBRARIES if _poster_tab() \
					else (MUSIC_LIBRARIES if _audio_tab() else VIDEO_LIBRARIES)
				libs.items = (libs.items as Array).filter(func(l: Dictionary) -> bool:
					return str(l.get("collection", "")) in wanted)
			return libs
		return await JellyfinCatalog.children(self, _config, item, int(page.page))
	# Subsonic: the home is three shelves, then the real calls.
	if item.is_empty():
		return {"ok": true, "error": "", "more": false, "items": [
			{"server": SERVER_SUBSONIC, "kind": "library", "id": "artists", "title": "Artists", "art": {}, "seconds": 0},
			{"server": SERVER_SUBSONIC, "kind": "library", "id": "albums", "title": "Albums", "art": {}, "seconds": 0},
			{"server": SERVER_SUBSONIC, "kind": "library", "id": "playlists", "title": "Playlists", "art": {}, "seconds": 0}]}
	if str(item.kind) == "library":
		match str(item.id):
			"artists":
				return await SubsonicCatalog.artists(self, _config)
			"albums":
				return await SubsonicCatalog.albums(self, _config, int(page.page))
			"playlists":
				return await SubsonicCatalog.playlists(self, _config)
			"search":
				return await SubsonicCatalog.search(self, _config, str(item.get("query", "")))
	return await SubsonicCatalog.children(self, _config, item)


## The account the browser just looked up goes to disk, written into the config as it
## is on disk NOW: this browser's copy was read at its last refresh, and OPTIONS may
## have saved a new sign-in or new switches since. Only for the same server and token.
func _keep_resolved_user() -> void:
	var disk := JellyfinConfig.new()
	disk.load_config()
	if disk.base_url != _config.base_url or disk.access_token != _config.access_token:
		_log("account looked up, not kept: the sign-in changed in OPTIONS since this page was opened")
		return
	if not disk.user_id.is_empty():
		return
	disk.user_id = _config.user_id
	disk.save_config()
	RemoteMedia.forget_configs()
	_log("account looked up and kept")


func _run_search(query: String) -> void:
	var text := query.strip_edges()
	if text.is_empty():
		return
	await _open({"server": SERVER_SUBSONIC, "kind": "library", "id": "search", "title": "“%s”" % text,
		"query": text, "art": {}, "seconds": 0})


func _load_more() -> void:
	var page := _page()
	page.page = int(page.page) + 1
	await _fill_page()


# ── Rows ─────────────────────────────────────────────────────────────────────

## What a row does. A container opens; a leaf streams. A series or album also has the two
## buttons, for all of it.
static func opens(item: Dictionary) -> bool:
	return str(item.get("kind", "")) in ["library", "folder", "series", "season", "artist", "album", "playlist"]


## Whether a row can be made into carriers on this tab: films, series, seasons and
## episodes on a video tab; albums, playlists and songs on a music tab.
func can_spawn(item: Dictionary) -> bool:
	var k := str(item.get("kind", ""))
	if _poster_tab():
		return k not in ["library", "more"] and not RemotePosters.types_of(item).is_empty()
	if _audio_tab():
		return k in ["album", "playlist", "song"]
	return k in ["movie", "series", "season", "episode"]


## The glyph a row wears until (or unless) it has a cover: what the row IS.
static func glyph_of(item: Dictionary) -> int:
	match str(item.get("kind", "")):
		"movie":
			return MenuIcons.MEDIA_MOVIE
		"series":
			return MenuIcons.MEDIA_SERIES
		"season":
			return MenuIcons.MEDIA_SEASON
		"episode":
			return MenuIcons.MEDIA_EPISODE
		"artist":
			return MenuIcons.MEDIA_ARTIST
		"album":
			return MenuIcons.MEDIA_ALBUM
		"playlist":
			return MenuIcons.MEDIA_PLAYLIST
		"song":
			return MenuIcons.MEDIA_SONG
		"library":
			# Subsonic's three roots, Jellyfin's libraries by what they hold.
			match str(item.get("id", "")):
				"artists":
					return MenuIcons.MEDIA_ARTIST
				"albums":
					return MenuIcons.MEDIA_ALBUM
				"playlists":
					return MenuIcons.MEDIA_PLAYLIST
			match str(item.get("collection", "")):
				"movies":
					return MenuIcons.MEDIA_MOVIE
				"tvshows":
					return MenuIcons.MEDIA_SERIES
				"music":
					return MenuIcons.MEDIA_ALBUM
				"playlists":
					return MenuIcons.MEDIA_PLAYLIST
	return MenuIcons.MEDIA_FOLDER


func _build_row() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var cover := TextureRect.new()
	cover.name = "Cover"
	cover.custom_minimum_size = Vector2(72, 96)
	cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(cover)
	# What stands in the cover's place while there is no picture (still coming, or the
	# server has none): a glyph for what the row is, so no row is ever an empty box.
	var glyph := Label.new()
	glyph.name = "Glyph"
	glyph.set_anchors_preset(Control.PRESET_FULL_RECT)
	glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	glyph.add_theme_font_override("font", MenuIcons.symbols())
	glyph.add_theme_font_size_override("font_size", 44)
	glyph.add_theme_color_override("font_color", MenuStyle.COLOR_DESC)
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.add_child(glyph)
	var main := MarqueeButton.create("", 22)
	main.name = "Main"
	main.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(main)
	for pair: Array in [["Stream", "Play from the server, nothing downloaded"], ["Keep", "Download to this device"]]:
		var btn := Button.new()
		btn.name = str(pair[0])
		btn.add_theme_font_override("font", MenuIcons.symbols())
		btn.add_theme_font_size_override("font_size", 36)
		btn.custom_minimum_size = Vector2(76, ROW_HEIGHT)
		btn.tooltip_text = str(pair[1])
		btn.text = String.chr(MenuIcons.PLAY if pair[0] == "Stream" else MenuIcons.DOWNLOAD)
		btn.add_theme_color_override("font_color", MenuIcons.TINT_DOWNLOAD)
		row.add_child(btn)
	return row


func _bind_row(row: Control, index: int) -> void:
	if index < 0 or index >= _rows.size():
		return
	var item: Dictionary = _rows[index]
	var main := row.get_node("Main") as MarqueeButton
	var stream := row.get_node("Stream") as Button
	var keep := row.get_node("Keep") as Button
	_disconnect_all(main.pressed)
	_disconnect_all(stream.pressed)
	_disconnect_all(keep.pressed)
	var cover := row.get_node("Cover") as TextureRect
	if str(item.kind) == "more":
		main.set_marquee_text("  Load more…")
		main.pressed.connect(_load_more)
		cover.texture = null
		(cover.get_node("Glyph") as Label).visible = false
		stream.visible = false
		keep.visible = false
		return
	main.set_marquee_text("  " + _row_text(item))
	cover.texture = _cover_of(item)
	var glyph := cover.get_node("Glyph") as Label
	glyph.text = String.chr(glyph_of(item))
	glyph.visible = cover.texture == null
	var spawn := can_spawn(item)
	stream.visible = spawn
	keep.visible = spawn
	var key := _key(item)
	var busy := _busy.has(key)
	stream.disabled = busy
	keep.disabled = busy
	if _poster_tab():
		_bind_poster_buttons(item, main, stream, keep, busy)
		return
	_dress_buttons(stream, keep, false)
	if spawn:
		stream.pressed.connect(_stream.bind(item))
		keep.pressed.connect(_enqueue.bind(item))
	if opens(item):
		main.tooltip_text = "Open"
		main.pressed.connect(_open.bind(item))
	elif spawn:
		main.tooltip_text = "Stream from %s" % _server_name()
		main.pressed.connect(_stream.bind(item))


## The Posters tab's row: the first button hangs the item's poster / cover, the second its wide
## backdrop (only where the item has one); a container still opens on the title.
func _bind_poster_buttons(item: Dictionary, main: MarqueeButton, first: Button, second: Button, busy: bool) -> void:
	_dress_buttons(first, second, true)
	for btn: Button in [first, second, main]:
		_disconnect_all(btn.pressed)
	var types := RemotePosters.types_of(item)
	var has_first := can_spawn(item)
	first.visible = has_first
	second.visible = has_first and types.has(RemotePosters.TYPE_BACKDROP)
	first.disabled = busy
	second.disabled = busy
	if has_first:
		first.pressed.connect(_poster.bind(item, RemotePosters.TYPE_PRIMARY))
		second.pressed.connect(_poster.bind(item, RemotePosters.TYPE_BACKDROP))
	if opens(item):
		main.tooltip_text = "Open"
		main.pressed.connect(_open.bind(item))
	elif has_first:
		main.tooltip_text = "Hang its picture as a poster"
		main.pressed.connect(_poster.bind(item, RemotePosters.TYPE_PRIMARY))


## The row's two buttons wear the Stream / Keep glyphs, or the Posters tab's (poster, backdrop).
func _dress_buttons(first: Button, second: Button, poster: bool) -> void:
	first.text = String.chr(MenuIcons.POSTER if poster else MenuIcons.PLAY)
	second.text = String.chr(MenuIcons.BACKDROP if poster else MenuIcons.DOWNLOAD)
	first.tooltip_text = "Hang its picture as a poster" if poster else "Play from the server, nothing downloaded"
	second.tooltip_text = "Hang its wide backdrop as a poster" if poster else "Download to this device"


## The Posters tab: fetch `item`'s picture of `type` and hand the file to the view.
func _poster(item: Dictionary, type: String) -> void:
	var key := _key(item)
	if _busy.has(key):
		return
	_busy[key] = true
	_rebind()
	_say("Fetching the picture of “%s”…" % item.title)
	var path := await RemotePosters.from_item(self, item, type)
	_busy.erase(key)
	if not is_instance_valid(self):
		return
	_rebind()
	if path.is_empty():
		_say("%s has no %s picture on %s" % [item.title, "backdrop" if type == RemotePosters.TYPE_BACKDROP else "poster", _server_name()])
		return
	_say("")
	_log("poster '%s' (%s): %s" % [item.title, type, path.get_file()])
	poster_requested.emit(path)


## "Title · 1h 52m" / "Album · Artist": what tells two rows apart.
func _row_text(item: Dictionary) -> String:
	var parts: Array[String] = [str(item.title)]
	if int(item.get("year", 0)) > 0 and str(item.kind) in ["movie", "series", "album"]:
		parts[0] += " (%d)" % int(item.year)
	if not str(item.get("artist", "")).is_empty():
		parts.append(str(item.artist))
	var seconds := int(item.get("seconds", 0))
	if seconds > 0:
		parts.append("%dh %02dm" % [seconds / 3600, (seconds % 3600) / 60] if seconds >= 3600 else "%d min" % maxi(1, seconds / 60))
	var note := progress_note(item)
	if not note.is_empty():
		parts.append(note)
	return " · ".join(parts)


## What the server says the account did with it: "watched", "stopped at 52 min" (a minute in or more) or "".
static func progress_note(item: Dictionary) -> String:
	if bool(item.get("played", false)):
		return "watched"
	var at := int(item.get("resume_seconds", 0))
	if at < 60:
		return ""
	return "stopped at %dh %02dm" % [at / 3600, (at % 3600) / 60] if at >= 3600 else "stopped at %d min" % (at / 60)


func _key(item: Dictionary) -> String:
	return "%s:%s" % [server, str(item.get("id", ""))]


func _cover_of(item: Dictionary) -> Texture2D:
	var key := _key(item)
	if _covers.has(key):
		return _covers[key]
	if not _covers_wanted.has(key):
		_covers_wanted[key] = true
		_load_cover(item, key)
	return null


func _load_cover(item: Dictionary, key: String) -> void:
	var image: Image = await RemoteArt.fetch_thumb(self, item)
	if image == null or not is_instance_valid(self):
		return
	_covers[key] = ImageTexture.create_from_image(image)
	if is_instance_valid(_list):
		_list.rebind_visible()


static func _disconnect_all(sig: Signal) -> void:
	for c: Dictionary in sig.get_connections():
		sig.disconnect(c["callable"])


# ── Stream and download ──────────────────────────────────────────────────────

## What an item plays: {ok, error, entries}.
func _entries_of(item: Dictionary) -> Dictionary:
	if server == SERVER_JELLYFIN:
		return await JellyfinCatalog.entries_of(self, _config, item)
	return await SubsonicCatalog.entries_of(self, _config, item)


## STREAM: make the carriers (manifests, pictures) and hand them to the view to spawn. A series or a long album
## takes a while (every episode is asked for, every picture fetched), so it is a job on the Activity page, as a
## download is, from the press to the spawn.
func _stream(item: Dictionary) -> void:
	var key := _key(item)
	if _busy.has(key):
		return
	_busy[key] = true
	_rebind()
	_say("Preparing “%s”…" % item.title)
	var job := "%s:stream:%s" % [server, str(item.get("id", ""))]
	var from := "streaming from %s" % _server_name()
	Activity.begin(job, "download", str(item.title), {"group": server + ":stream", "detail": from + ": reading the list",
		"progress": -1.0, "cancel": Callable(), "retry": _stream.bind(item)})
	var res: Dictionary = await _entries_of(item)
	if not res.ok or (res.entries as Array).is_empty():
		_busy.erase(key)
		var why := str(res.get("error", "")) if not res.ok else "nothing to play in it"
		_say("%s: %s" % [item.title, why])
		Activity.fail(job, why)
		_rebind()
		return
	var entries: Array = res.entries
	Activity.update(job, 0.0, "%s: %d item(s), making the %s" % [from, entries.size(), _carrier_word()])
	var carriers: Array[Dictionary] = await RemoteCarriers.build(self, item, kind, entries, true,
		func(done: int, total: int) -> void:
			Activity.update(job, float(done) / maxf(1.0, float(total)), "%s: %d of %d" % [from, done, total]),
		RemoteDownloads.root_for(kind))
	_busy.erase(key)
	_say("")
	_rebind()
	if carriers.is_empty():
		_say("Could not make “%s” (the manifest could not be written)" % item.title)
		Activity.fail(job, "the manifest could not be written")
		return
	_log("streaming '%s' as %d %s carrier(s)" % [item.title, carriers.size(), kind])
	Activity.done(job, "%d %s ready" % [carriers.size(), _carrier_word()])
	carriers_requested.emit(kind, carriers)


## What a carrier of this tab is called in a sentence.
func _carrier_word() -> String:
	match kind:
		MediaSplitter.VHS:
			return "tape(s)"
		MediaSplitter.DVD:
			return "disc(s)"
		MediaSplitter.CD:
			return "CD(s)"
		MediaSplitter.CASSETTE:
			return "cassette(s)"
		MediaSplitter.RECORD:
			return "record(s)"
	return "item(s)"


func _enqueue(item: Dictionary) -> void:
	var key := _key(item)
	if _busy.has(key):
		return
	_busy[key] = true
	_queue.append(item)
	Activity.queue(_job_key(item), "download", str(item.title), {"group": server + ":dl",
		"detail": _server_name(), "cancel": _unqueue.bind(item)})
	_rebind()
	_pump()


func _unqueue(item: Dictionary) -> void:
	_queue.erase(item)
	_busy.erase(_key(item))
	Activity.cancelled(_job_key(item))
	_rebind()


func _job_key(item: Dictionary) -> String:
	return "%s:dl:%s" % [server, str(item.get("id", ""))]


func _pump() -> void:
	if _downloading or _queue.is_empty():
		return
	_downloading = true
	var item: Dictionary = _queue.pop_front()
	var key := _job_key(item)
	Activity.begin(key, "download", str(item.title), {"group": server + ":dl", "detail": _server_name(),
		"progress": 0.0, "cancel": Callable(), "retry": _enqueue.bind(item)})
	var res: Dictionary = await _entries_of(item)
	var result := {"ok": false, "error": str(res.get("error", "")), "paths": []}
	if res.ok and not (res.entries as Array).is_empty():
		result = await RemoteDownloads.download(self, item, kind, res.entries,
			func(done: int, total: int, file_done: int, file_total: int) -> void:
				var frac := (float(done) + (float(file_done) / float(file_total) if file_total > 0 else 0.0)) / maxf(1.0, float(total))
				Activity.update(key, clampf(frac, 0.0, 1.0), null, "%d of %d" % [mini(done + 1, total), total]))
	elif res.ok:
		result.error = "nothing to keep in it"
	_busy.erase(_key(item))
	_downloading = false
	if result.ok:
		Activity.done(key, "kept on this device")
		downloaded.emit(kind, result.paths)
	else:
		Activity.fail(key, str(result.error))
	_log("download of '%s': %s" % [item.title, "ok" if result.ok else str(result.error)])
	_rebind()
	_pump()


func _rebind() -> void:
	if is_instance_valid(_list):
		_list.rebind_visible()
