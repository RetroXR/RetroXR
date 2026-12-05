extends Node

const PACKAGE := preload("res://Scripts/Data/epub/epub_package.gd")
const PROVIDER := preload("res://Scripts/Data/epub/epub_page_provider.gd")
const XHTML := preload("res://Scripts/Data/epub/xhtml_to_bbcode.gd")
const FIXTURE := "user://__epub_package_test.epub"
var failures := 0
var checks := 0


func _ready() -> void:
	_converter()
	_faces()
	_page_clip()
	var zip := ZIPPacker.new()
	_check(zip.open(FIXTURE) == OK, "create fixture")
	_add(zip, "META-INF/container.xml", '<container><rootfiles><rootfile full-path="OPS/package.opf"/></rootfiles></container>')
	_add(zip, "OPS/package.opf", '<package xmlns:dc="urn:test"><metadata><dc:title>Example</dc:title></metadata><manifest><item id="a" href="text/a.xhtml" media-type="application/xhtml+xml"/><item id="b" href="text/b.xhtml" media-type="application/xhtml+xml"/><item id="c" href="text/c.xhtml" media-type="application/xhtml+xml"/><item id="d" href="text/d.xhtml" media-type="application/xhtml+xml"/><item id="cover" href="cover.png" media-type="image/png" properties="cover-image"/></manifest><spine><itemref idref="b"/><itemref idref="a"/><itemref idref="c"/><itemref idref="d"/></spine></package>')
	_add(zip, "OPS/text/a.xhtml", '<html><body><img src="../cover.png"/></body></html>')
	_add(zip, "OPS/text/b.xhtml", "<html><body><p>Second chapter</p></body></html>")
	# A comic as one chapter: three pictures, a page each.
	_add(zip, "OPS/text/c.xhtml", '<html><body><div><img src="../cover.png"/></div><div><img src="../p2.png"/></div><p><img src="../cover.png"/></p></body></html>')
	# A Calibre title page: its picture is an SVG <image>, not an <img>.
	_add(zip, "OPS/text/d.xhtml", '<html><body><div><svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink"><image xlink:href="../p2.png"/></svg></div></body></html>')
	var image := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	image.fill(Color.RED)
	zip.start_file("OPS/cover.png")
	zip.write_file(image.save_png_to_buffer())
	zip.close_file()
	var blue := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	blue.fill(Color.BLUE)
	zip.start_file("OPS/p2.png")
	zip.write_file(blue.save_png_to_buffer())
	zip.close_file()
	zip.close()
	var epub = PACKAGE.new()
	_check(epub.open(FIXTURE), "open package")
	_check(epub.title == "Example", "read title")
	_check(epub.spine == PackedStringArray(["OPS/text/b.xhtml", "OPS/text/a.xhtml", "OPS/text/c.xhtml", "OPS/text/d.xhtml"]), "spine order")
	_check(epub.chapter_images(2) == PackedStringArray(["OPS/cover.png", "OPS/p2.png", "OPS/cover.png"]),
		"every picture of a chapter, in order")
	_check(epub.chapter_text(0).contains("Second chapter"), "read chapter text in spine order")
	_check(epub.cover_image() != null, "read cover")
	_check(epub.chapter_image(1) != null, "read image-only chapter")
	_check(PACKAGE._resolve("OPS/text", "../images/cover.png") == "OPS/images/cover.png", "resolve relative path")
	_check(PACKAGE._resolve("OPS", "../../outside") == "", "reject archive escape")
	_check(PACKAGE._resolve("OPS", "https://example.com/x") == "", "reject external URL")
	var provider := PROVIDER.new()
	add_child(provider)
	_check(await provider.prepare(FIXTURE), "prepare text pages")
	_check(provider.pages.size() >= 3, "cover and chapters produce pages")
	# Mostly pictures (the cover, a picture chapter and three more): the cover's
	# 2x2 shape, not the text page's 0.65.
	_check(is_equal_approx(provider.picture_aspect(), 1.0), "a book of pictures takes its art's shape")
	_check(provider.pages.back().has("image"), "image-only chapter becomes a page")
	var comic := provider.pages.filter(func(p: Dictionary) -> bool: return int(p.get("chapter", -1)) == 2)
	_check(comic.size() == 3, "a chapter of three pictures is three pages")
	var title_page := provider.pages.filter(func(p: Dictionary) -> bool: return int(p.get("chapter", -1)) == 3)
	_check(title_page.size() == 1 and title_page[0].has("image"), "an SVG title page is a picture page, not a blank text page")
	var second: Image = await provider.render(provider.pages.find(comic[1]))
	_check(second != null and second.get_pixel(0, 0).is_equal_approx(Color.BLUE), "each picture page shows its own picture")
	provider.queue_free()
	await _book_caches_pages()
	DirAccess.remove_absolute(FIXTURE)
	# The summary line Tools/run_tests.py reads (TestSuite's format).
	print("[epub] RESULT %d passed, %d failed: %s" % [checks - failures, failures, "FAIL" if failures else "PASS"])
	get_tree().quit(1 if failures else 0)


## The book itself: a picture page is decoded off the main thread and kept in the
## page cache, so the next read of it is a decode from disk as a PDF's is. The
## first version cached nothing and decoded every picture on the main thread.
func _book_caches_pages() -> void:
	var book := (load("res://Scenes/Objects/media/pdf_book.tscn") as PackedScene).instantiate() as PDFBook
	book.freeze = true
	book.pdf_path = FIXTURE
	add_child(book)
	for i in 600:
		if book._page_count > 0:
			break
		await get_tree().process_frame
	_check(book._page_count > 0, "a book opens the EPUB")
	var pages: Array = book._epub_provider.pages
	var picture := -1
	for i in pages.size():
		if (pages[i] as Dictionary).has("image"):
			picture = i
	book._get_page_texture(picture)
	for i in 600:
		if book._texture_cache.has(picture):
			break
		await get_tree().process_frame
	var file := book._cache_dir + "page_%03d.png" % picture
	_check(book._texture_cache.has(picture), "a picture page reaches the book")
	_check(FileAccess.file_exists(file) or FileAccess.file_exists(file.get_basename() + ".etc2"),
		"and is kept in the book's page cache: " + book._cache_dir)
	_check(book._cache_dir != "user://pdf_cache/" + FIXTURE.md5_text() + "/",
		"under a name with the file's time and the layout's version")
	var dir := book._cache_dir
	book.queue_free()
	await get_tree().process_frame
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


## A page has real bold and italic faces: the engine's font has neither, and its
## synthetic bold smeared.
func _faces() -> void:
	var faces: Dictionary = preload("res://Scripts/Data/epub/text_page_renderer.gd").book_faces()
	var wght := TextServerManager.get_primary_interface().name_to_tag("wght")
	_check(faces.size() == 4, "a page has its four faces")
	var bold := faces.get("bold_font") as FontVariation
	_check(bold != null and int(bold.variation_opentype.get(wght, 0)) == 750, "bold is a real weight, not synthetic")
	var italic := faces.get("italics_font") as FontVariation
	_check(italic != null and italic.base_font != (faces.get("normal_font") as FontVariation).base_font,
		"italics are the italic cut")


## Each page shows its own lines and none of the next page's: the text area was
## drawn whole, so the top of the next page's first line showed under the last.
func _page_clip() -> void:
	var renderer: SubViewport = preload("res://Scripts/Data/epub/text_page_renderer.gd").create()
	add_child(renderer)
	renderer.configure(Vector2(0.65, 1.0), Color(0.95, 0.93, 0.87))
	var text := ""
	for i in 60:
		text += "Paragraph %d runs on for a while so that it wraps over two lines or three at this size.\n\n" % i
	var starts: PackedInt32Array = renderer.paginate(text)
	var lbl: RichTextLabel = renderer._label
	var exact := starts.size() > 2
	for k in starts.size() - 1:
		var want: float = lbl.get_line_offset(starts[k + 1]) - lbl.get_line_offset(starts[k])
		exact = exact and absf(renderer.visible_height(starts[k]) - want) < 0.5 and want <= renderer.page_height() + 0.01
	_check(exact, "a page is clipped at its own last line (%d pages)" % starts.size())
	renderer.queue_free()


## The converter alone: each case a bug that shipped in the first version.
func _converter() -> void:
	var heading := XHTML.convert("<h1>Chapter One</h1><p>Body</p>", 40)
	_check(heading.contains("[font_size=64]Chapter One[/font_size]"),
		"an h1 is larger than the body it heads (was a fixed 28 px under 43 px text): " + heading)
	var entities := XHTML.convert("<p>don&rsquo;t &mdash; wait&hellip; caf&eacute; &amp;lt; &bogus; &#8217;&#x2014;</p>")
	_check(entities == "don’t — wait… café &lt; &bogus; ’—",
		"named entities decoded in one pass, an unknown one left: " + entities)
	var words := XHTML.convert("<p>He was <em>very</em>\n    <strong>angry</strong></p>")
	_check(words == "He was [i]very[/i] [b]angry[/b]", "a line break between two inline elements is a space: " + words)
	var blocks := XHTML.convert("<body>\n  <p>One</p>\n  <p>Two</p>\n  <ul>\n    <li>Item</li>\n  </ul>\n</body>")
	_check(blocks == "One\n\nTwo\n\n• Item", "indentation between block tags never reaches the page: " + blocks.c_escape())
	var gutenberg := XHTML.convert('<div>before using this eBook.</div>\n<div class="container"><p><strong>Title</strong>: Alice</p></div>')
	_check(gutenberg == "before using this eBook.\n\n[b]Title[/b]: Alice",
		"text straight in a div ends its line; the next block does not run into it: " + gutenberg.c_escape())
	var divs := XHTML.convert("<div>One</div><div>Two</div><section><div>Three</div></section>")
	_check(divs == "One\nTwo\nThree", "each div is a line of its own: " + divs.c_escape())
	_check(XHTML.convert('<svg><image xlink:href="cover.jpeg"/></svg>').contains("[image omitted]"),
		"an SVG <image> is a picture, as an <img> is")


func _add(zip: ZIPPacker, name: String, contents: String) -> void:
	zip.start_file(name)
	zip.write_file(contents.to_utf8_buffer())
	zip.close_file()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		print("[epub] FAIL ", message)
