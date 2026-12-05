extends Node
## A REAL EPUB opened as a book opens it, and what that costs: the open (every
## chapter converted and laid out, a chapter a frame on the main thread), the
## longest frame while it runs, the pages, any named entity left raw in the text,
## and a few pages drawn to PNGs. Windowed (a text page is drawn through a viewport):
##
##   "$godot" --path RetroXR --resolution 320x240 --position 20,20 \
##       res://DevTools/perf/epub_open_probe.tscn -- --epub=C:/books/alice.epub --out=C:/tmp/epub
##
## `--pages=0,5,12` picks the pages drawn (default: the first three and the middle).

const PROVIDER := preload("res://Scripts/Data/epub/epub_page_provider.gd")

var _epub := ""
var _out := "user://epub_open_probe"
var _pick: PackedInt32Array = []
var _longest := 0
var _frames := 0
var _last := 0


func _ready() -> void:
	get_tree().create_timer(240.0).timeout.connect(func() -> void:
		print("[epubprobe] TIMEOUT")
		get_tree().quit(2))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--epub="):
			_epub = a.trim_prefix("--epub=")
		elif a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--pages="):
			for p in a.trim_prefix("--pages=").split(",", false):
				_pick.append(p.to_int())
	if _epub.is_empty() or not FileAccess.file_exists(_epub):
		print("[epubprobe] give --epub=<path to an .epub>")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	var p := PROVIDER.new()
	add_child(p)
	_last = Time.get_ticks_usec()
	set_process(true)
	var t0 := Time.get_ticks_msec()
	var ok: bool = await p.prepare(_epub)
	var open_ms := Time.get_ticks_msec() - t0
	set_process(false)
	print("[epubprobe] '%s': opened %s in %d ms over %d frames, longest frame %.1f ms" % [
		p.package.title, ok, open_ms, _frames, _longest / 1000.0])
	if not ok:
		print("[epubprobe] FAIL could not open: %s" % p.package.error)
		get_tree().quit(1)
		return
	var text_pages := 0
	for page: Dictionary in p.pages:
		if not page.has("image") and not page.has("cover"):
			text_pages += 1
	print("[epubprobe] %d chapters, %d pages (%d of text, %d pictures)" % [p.package.spine.size(), p.pages.size(),
		text_pages, p.pages.size() - text_pages])
	var raw := RegEx.create_from_string("&[A-Za-z][A-Za-z0-9]*;")
	var leftovers := {}
	for text: String in p.chapters:
		for m: RegExMatch in raw.search_all(text):
			leftovers[m.get_string()] = int(leftovers.get(m.get_string(), 0)) + 1
	print("[epubprobe] %s" % ("no raw entities left in the text" if leftovers.is_empty()
		else "FAIL raw entities left: %s" % str(leftovers)))
	if _pick.is_empty():
		_pick = PackedInt32Array([0, 1, 2, p.pages.size() / 2])
	for i in _pick:
		if i < 0 or i >= p.pages.size():
			continue
		var r0 := Time.get_ticks_msec()
		var img: Image = await p.render(i)
		var file := _out.path_join("page_%03d.png" % i)
		if img != null:
			img.save_png(file)
		print("[epubprobe] page %d (%s): %s in %d ms -> %s" % [i, "text" if p.is_text(i) else "picture",
			str(img.get_size()) if img else "NO IMAGE", Time.get_ticks_msec() - r0, file])
	get_tree().quit(0)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	_longest = maxi(_longest, now - _last)
	_last = now
	_frames += 1
