## RomM on the Posters tab: a game's cover, hung as a poster.
##
## The list is the synced indexes' own (RommCatalog / GameSearch, read off the disk on a worker, nothing asked of the
## server): a platform picker narrows it, a name searches it, and on a row the poster button writes that game's large
## cover as a PNG (RemotePosters.from_romm) and hands the path on. A platform that was never synced (its games page,
## once opened, does that) has no index and so no row. Kept across tab rebuilds like the other browsers
## (SpawnView re-parents it); hidden while RomM is not switched on.
class_name RommPosterBrowser
extends VBoxContainer


## The Posters tab: a cover written as a PNG on this device.
signal poster_requested(path: String)

const ROW_HEIGHT := 100
## Rows shown. A one-letter query would otherwise build hundreds of buttons; the page says when it stopped.
const MAX_ROWS := 60

## Set by SpawnView before the node enters the tree: the live RomM connection and its cover cache.
var config: RommConfig
var art: RommArtCache
## The Posters tab's mark of this browser; it only ever hangs pictures.
var poster_mode := true
var shown := true:
	set(value):
		shown = value
		visible = shown and _switched_on()

var _platform: OptionButton
var _search: LineEdit
var _status: Label
var _list: VBoxContainer
var _debounce: Timer
var _token := 0
var _busy: Dictionary = {}
## rom_id -> TextureRect of the row showing it, for a cover that lands after the row was drawn.
var _thumbs: Dictionary = {}


func _ready() -> void:
	add_theme_constant_override("separation", int(MenuTheme.metric(&"gap")))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	add_child(head)
	_platform = OptionButton.new()
	_platform.custom_minimum_size = Vector2(300, 52)
	_platform.item_selected.connect(func(_i: int) -> void: _search_now())
	head.add_child(_platform)
	_search = LineEdit.new()
	_search.placeholder_text = "Search RomM games…"
	_search.clear_button_enabled = true
	_search.custom_minimum_size = Vector2(0, 52)
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_changed.connect(func(_t: String) -> void: _debounce.start())
	_search.text_submitted.connect(func(_t: String) -> void: _search_now())
	head.add_child(_search)
	_status = Label.new()
	_status.theme_type_variation = &"HintLabel"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_status)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", int(MenuTheme.metric(&"gap")))
	add_child(_list)
	_debounce = Timer.new()
	_debounce.one_shot = true
	_debounce.wait_time = 0.35
	_debounce.timeout.connect(_search_now)
	add_child(_debounce)
	if art != null:
		art.art_ready.connect(_on_art_ready)
	refresh()


func _switched_on() -> bool:
	return config != null and config.enabled and not config.base_url.is_empty()


## The platforms with a synced index are the picker's (SpawnView calls this each time the tab is built).
func refresh() -> void:
	visible = shown and _switched_on()
	if not is_instance_valid(_platform) or not visible:
		return
	var keep := _selected_systemid()
	_platform.clear()
	_platform.add_item("All platforms")
	_platform.set_item_metadata(0, "")
	var names: Array[Array] = []
	for sid: Variant in config.cached_platforms:
		if not RommCatalog.has_index(str(sid)):
			continue
		var p: Variant = config.cached_platforms[sid]
		var label := str(sid)
		if p is Dictionary:
			label = str((p as Dictionary).get("display_name", "")).strip_edges()
			if label.is_empty():
				label = str((p as Dictionary).get("name", sid))
		names.append([label, str(sid)])
	names.sort_custom(func(a: Array, b: Array) -> bool: return str(a[0]).naturalnocasecmp_to(str(b[0])) < 0)
	for pair: Array in names:
		_platform.add_item(str(pair[0]))
		_platform.set_item_metadata(_platform.item_count - 1, str(pair[1]))
		if str(pair[1]) == keep:
			_platform.select(_platform.item_count - 1)
	print("[RommPosters] %d platform(s) with a synced index" % names.size())
	if names.is_empty():
		_show_status("No RomM platform is synced yet: open one under Games first, then its covers can be hung here.")
		_clear_list()
	elif _list.get_child_count() == 0:
		_show_status("Type at least %d letters of a game's name, or pick a platform to list its games." % GameSearch.MIN_QUERY)


func _selected_systemid() -> String:
	if _platform == null or _platform.selected < 0:
		return ""
	return str(_platform.get_item_metadata(_platform.selected))


func _show_status(text: String) -> void:
	_status.text = text
	_status.visible = not text.is_empty()


func _clear_list() -> void:
	_thumbs.clear()
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()


## The jobs GameSearch reads, resolved here (the main thread): one per synced platform in scope.
func _jobs(only: String) -> Array:
	var jobs: Array = []
	for sid: Variant in config.cached_platforms:
		var s := str(sid)
		if (not only.is_empty() and s != only) or not RommCatalog.has_index(s):
			continue
		var p: Variant = config.cached_platforms[sid]
		var label := s
		if p is Dictionary:
			label = str((p as Dictionary).get("display_name", "")).strip_edges()
			if label.is_empty():
				label = str((p as Dictionary).get("name", s))
		jobs.append({"systemid": s, "name": label, "index_dir": RommCatalog.index_dir(s)})
	return jobs


func _search_now() -> void:
	if not _switched_on():
		return
	var term := _search.text.strip_edges()
	var only := _selected_systemid()
	if term.length() < GameSearch.MIN_QUERY and only.is_empty():
		_token += 1
		_clear_list()
		_show_status("Type at least %d letters of a game's name, or pick a platform to list its games." % GameSearch.MIN_QUERY)
		return
	_token += 1
	var token := _token
	var jobs := _jobs(only)
	_show_status("Searching…")
	BackgroundTask.start(func() -> void:
		var rows := RommPosterBrowser.find(jobs, term)
		RommPosterBrowser._deliver_rows.call_deferred(self, token, rows), false, "romm poster search")


## Safe on a worker. The rows for `term` over `jobs`: GameSearch's (a name), or the first of a platform's own list
## when nothing is typed (one job). {rows: [{label, system_name, rom_id, entry}], truncated}.
static func find(jobs: Array, term: String) -> Dictionary:
	if term.length() >= GameSearch.MIN_QUERY:
		var res := GameSearch.search_all(jobs, term, MAX_ROWS + 1)
		var rows: Array = res.rows
		var truncated := rows.size() > MAX_ROWS
		if truncated:
			rows.resize(MAX_ROWS)
		return {"rows": rows, "truncated": truncated}
	var out: Array = []
	if jobs.size() == 1:
		var job: Dictionary = jobs[0]
		for hit: Dictionary in RommCatalog.search_dir(str(job.index_dir), "", MAX_ROWS + 1):
			out.append({"label": hit.label, "system_name": str(job.name), "rom_id": hit.rom_id, "entry": hit.entry})
	var more := out.size() > MAX_ROWS
	if more:
		out.resize(MAX_ROWS)
	return {"rows": out, "truncated": more}


static func _deliver_rows(browser: RommPosterBrowser, token: int, res: Dictionary) -> void:
	if is_instance_valid(browser):
		browser._show_rows(token, res)


func _show_rows(token: int, res: Dictionary) -> void:
	if token != _token:
		return
	_clear_list()
	var rows: Array = res.rows
	if rows.is_empty():
		_show_status("No game matches.")
		return
	_show_status("The first %d: type more to narrow them." % MAX_ROWS if bool(res.truncated) else "%d game%s." % [rows.size(), "" if rows.size() == 1 else "s"])
	for row: Dictionary in rows:
		_list.add_child(_make_row(row))
	print("[RommPosters] '%s': %d row(s)%s" % [_search.text.strip_edges(), rows.size(), ", more not shown" if bool(res.truncated) else ""])


func _make_row(row: Dictionary) -> Control:
	var entry: Dictionary = row.entry
	var box := HBoxContainer.new()
	box.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	box.add_theme_constant_override("separation", 12)
	var thumb := TextureRect.new()
	thumb.custom_minimum_size = Vector2(ROW_HEIGHT * 0.75, ROW_HEIGHT)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(thumb)
	var rom_id := int(row.rom_id)
	var sid := _system_of(row)
	if art != null and rom_id > 0:
		var tex := art.get_or_request(rom_id, str(entry.get("cover_small", "")), sid)
		if tex != null:
			thumb.texture = tex
		else:
			_thumbs[rom_id] = thumb
	var label := Label.new()
	label.text = "%s\n%s" % [str(row.label), str(row.system_name)]
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	box.add_child(label)
	var btn := Button.new()
	btn.name = "Poster"
	btn.add_theme_font_override("font", MenuIcons.symbols())
	btn.add_theme_font_size_override("font_size", 36)
	btn.custom_minimum_size = Vector2(76, ROW_HEIGHT)
	btn.tooltip_text = "Hang its cover as a poster"
	btn.text = String.chr(MenuIcons.POSTER)
	btn.add_theme_color_override("font_color", MenuIcons.TINT_DOWNLOAD)
	btn.pressed.connect(_hang.bind(entry, str(row.label), btn))
	box.add_child(btn)
	return box


func _system_of(row: Dictionary) -> String:
	return str(row.get("systemid", _selected_systemid()))


func _on_art_ready(rom_id: int, texture: Texture2D) -> void:
	var thumb: Variant = _thumbs.get(rom_id)
	if is_instance_valid(thumb):
		(thumb as TextureRect).texture = texture
	_thumbs.erase(rom_id)


## A game's cover as a poster: written once, and the spawn asked for.
func _hang(entry: Dictionary, label: String, btn: Button) -> void:
	var key := int(entry.get("id", 0))
	if _busy.has(key):
		return
	_busy[key] = true
	btn.disabled = true
	_show_status("Fetching the cover of %s…" % label)
	var path := await RemotePosters.from_romm(self, config.base_url, entry, label)
	_busy.erase(key)
	if is_instance_valid(btn):
		btn.disabled = false
	if not is_inside_tree():
		return
	if path.is_empty():
		_show_status("%s has no cover on RomM, or the server would not hand it over." % label)
		return
	_show_status("")
	print("[RommPosters] poster '%s': %s" % [label, path.get_file()])
	poster_requested.emit(path)
