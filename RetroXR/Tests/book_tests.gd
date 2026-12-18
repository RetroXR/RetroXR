## book_tests — a book's page-grab zones must never be in the way of a click.
##
## Every case here is the 2026-09-18 bug: a saved book whose manual had moved
## with its ROM folder failed to open, never laid out its grab zones, and sat
## inside two 1 m default cubes on the pointer layer — nothing near it could be
## clicked, its own options panel included. The oracle is a real physics ray on
## that layer, not the `disabled` flag alone: the flag is what the fix sets, the
## ray is what the player's reticle does.
##
## Needs no PDF and no godot-pdfium: the loaded book is a CBZ built here.
extends "res://Tests/test_suite.gd"

const BOOK_SCENE := preload("res://Scenes/Objects/media/pdf_book.tscn")
const POINTABLE_LAYER := 1 << 20
const PICKABLE_LAYER := 1 << 2
const CBZ_PATH := "user://__book_tests.cbz"
const MANUAL_NAME := "__book_tests_manual.cbz"


func _ready() -> void:
	get_tree().create_timer(60.0).timeout.connect(func() -> void:
		print("[test] FAIL suite/timed out")
		get_tree().quit(1))

	await _test_unloadable_book()
	await _test_loaded_book()
	await _test_pointer_hugs_the_book()
	await _test_a_cached_page_never_decodes_on_the_main_thread()
	await _test_a_half_written_manual_recovers()
	await _test_an_oversized_page_is_capped()
	await _test_pages_are_etc2_on_a_mobile_gpu()
	_test_saved_manual_follows_its_folder()
	await _test_right_to_left()
	await _test_right_to_left_half_pages()
	await _test_hardback_cover_turns_on_its_hinge()
	await _test_a_finger_on_a_page_has_no_laser()
	await _test_desktop_hold_face()

	_finish()


## Manga: content runs backwards through the pages, the book starts shut on its
## back (spine on the right, the cover being content page 0), a spread reads its
## right page first, and an odd count gets a blank back cover.
func _test_right_to_left() -> void:
	_write_cbz(CBZ_PATH, 5)
	var cbz := ProjectSettings.globalize_path(CBZ_PATH)
	var book := BOOK_SCENE.instantiate() as PDFBook
	book.freeze = true
	book.reading_direction = PDFBook.ReadingDirection.RIGHT_TO_LEFT
	book.pdf_path = cbz
	add_child(book)
	# What a tile's picture of the book waits for (MenuThumbBaker): the file being
	# opened, then its two boards' pages, and nothing else.
	_ok(book.picture_pending(), "preview/a book whose file is not open yet is not ready for its picture")
	await _settle()
	await _drain_renders(book)
	_ok(not book.picture_pending() and book._texture_cache.has(book._page_count - 1),
		"preview/it is ready once its cover's page is in")
	book._pending_renders[2] = true
	_ok(not book.picture_pending(), "preview/a page inside the book being rendered does not hold its picture up")
	book._pending_renders.erase(2)
	book._pending_renders[0] = true
	_ok(book.picture_pending(), "preview/a board's page being rendered does")
	book._pending_renders.erase(0)
	var missing := _spawn_book("user://__no_such_book.cbz")
	await _settle()
	_ok(not missing.picture_pending(), "preview/a book whose file will never open is not waited for")
	missing.queue_free()
	_eq(book.net_get_page()["state"], PDFBook.BookState.LAST_PAGE, "rtl/starts shut on its back board")
	_ok(book._page_count == 6 and book._content_count == 5, "rtl/five pages get a sixth, blank",
		"%d book pages, %d content" % [book._page_count, book._content_count])
	_eq(book._content_index(5), 0, "rtl/the back board is the content's cover")
	_eq(book._content_index(0), -1, "rtl/the front board is the blank")
	_ok(absf(_page_shade(book, 5)) < 0.05, "rtl/the cover board shows content page 0", "red %.2f" % _page_shade(book, 5))
	book.turn_page_backward()
	await _settle()
	await _drain_renders(book)
	# First spread: book pages 3 (left) and 4 (right) are content 2 and 1.
	_eq([book._content_index(4), book._content_index(3)], [1, 2], "rtl/a spread reads its right page first")
	_ok(absf(_page_shade(book, 4) - 0.2) < 0.05 and absf(_page_shade(book, 3) - 0.4) < 0.05,
		"rtl/and shows those pages", "right %.2f left %.2f" % [_page_shade(book, 4), _page_shade(book, 3)])
	book.queue_free()
	await _settle()
	_remove_tree("user://pdf_cache/" + cbz.md5_text())
	DirAccess.remove_absolute(cbz)


## Manga scanned as two-page spreads: with half pages on, a right-to-left book
## reads each scan's RIGHT half first. The first version read the left half first
## either way. Left to right is the control.
func _test_right_to_left_half_pages() -> void:
	var zip := ZIPPacker.new()
	zip.open(CBZ_PATH)
	for i in 2:
		var spread := Image.create(40, 28, false, Image.FORMAT_RGB8)
		spread.fill_rect(Rect2i(0, 0, 20, 28), Color(0.8, 0.1, 0.1))
		spread.fill_rect(Rect2i(20, 0, 20, 28), Color(0.1, 0.1, 0.8))
		zip.start_file("page_%02d.png" % i)
		zip.write_file(spread.save_png_to_buffer())
		zip.close_file()
	zip.close()
	var cbz := ProjectSettings.globalize_path(CBZ_PATH)
	for rtl: bool in [false, true]:
		var book := BOOK_SCENE.instantiate() as PDFBook
		book.freeze = true
		book.half_page_mode = true
		if rtl:
			book.reading_direction = PDFBook.ReadingDirection.RIGHT_TO_LEFT
		book.pdf_path = cbz
		add_child(book)
		await _settle()
		# Book page of content 0 (the cover) and of content 1.
		var cover_page := book._page_count - 1 if rtl else 0
		var next_page := book._page_count - 2 if rtl else 1
		book._get_page_texture(cover_page)
		book._get_page_texture(next_page)
		await _drain_renders(book)
		var first := book._get_page_texture(cover_page)
		var second := book._get_page_texture(next_page)
		var tag := "rtl_half/%s" % ("right to left" if rtl else "left to right")
		var want_first := Color(0.1, 0.1, 0.8) if rtl else Color(0.8, 0.1, 0.1)
		var got_first := first.get_image().get_pixel(2, 2) if first != book._loading_texture else Color.BLACK
		var got_second := second.get_image().get_pixel(2, 2) if second != book._loading_texture else Color.BLACK
		# 8-bit PNG round trip: 0.1 comes back 0.102.
		var near := func(c: Color) -> bool: return absf(c.r - want_first.r) < 0.02 and absf(c.b - want_first.b) < 0.02
		_ok(near.call(got_first) and not near.call(got_second),
			"%s: the scan's %s half is read first" % [tag, "right" if rtl else "left"],
			"first %s, second %s" % [got_first, got_second])
		_ok(book._cache_dir.ends_with("_half_rtl/" if rtl else "_half/"), "%s: its halves are cached apart" % tag,
			book._cache_dir)
		book.queue_free()
		await _settle()
	_remove_tree("user://pdf_cache/" + cbz.md5_text() + "_half")
	_remove_tree("user://pdf_cache/" + cbz.md5_text() + "_half_rtl")
	DirAccess.remove_absolute(cbz)


## Red of a page's texture, which _write_cbz sets to 0.2 x the content index.
func _page_shade(book: PDFBook, page_index: int) -> float:
	var tex := book._get_page_texture(page_index)
	if tex == null or tex == book._loading_texture:
		return -1.0
	return tex.get_image().get_pixel(2, 2).r


## A hardback's cover is a board: a key turn and a pointer drag both swing it on
## its hinge with the fold line held off the fore edge (no curl). The control is
## the same cover with hardback off, which rolls over as paper.
func _test_hardback_cover_turns_on_its_hinge() -> void:
	_write_cbz(CBZ_PATH, 6)
	var cbz := ProjectSettings.globalize_path(CBZ_PATH)
	var book := _spawn_book(cbz)
	await _settle()
	await _drain_renders(book)
	var fore := book._book_width * 0.5 + 0.01

	for hard: bool in [true, false]:
		book.hardback = hard
		book.set_page(PDFBook.BookState.CLOSED, 0)
		await _settle()
		_ok(book._play_turn(1, {}, 0.4), "hardback/%s: the cover starts a key turn" % hard)
		_eq(book._leaf_rigid, hard, "hardback/%s: the cover is a board only on a hardback" % hard)
		await get_tree().create_timer(0.2).timeout
		var origin_x := book._fold_origin.x
		var lift := book._leaf_lift
		if hard:
			_ok(absf(origin_x - fore) < 1e-3 and lift > 0.5, "hardback/true: mid turn it is up on its hinge, uncurled",
				"fold origin %.3f (fore edge %.3f), lift %.0f deg" % [origin_x, fore, rad_to_deg(lift)])
		else:
			_ok(origin_x < fore - 0.01 and lift < 0.01, "hardback/false: mid turn the cover rolls as paper",
				"fold origin %.3f, lift %.0f deg" % [origin_x, rad_to_deg(lift)])
		await get_tree().create_timer(0.4).timeout
		_eq(book.net_get_page()["state"], PDFBook.BookState.OPEN, "hardback/%s: the turn lands open" % hard)

	# A page inside is paper whatever the covers are.
	book.hardback = true
	book.set_page(PDFBook.BookState.OPEN, 0)
	await _settle()
	book._spawn_leaf(1)
	_ok(not book._leaf_rigid, "hardback/a page inside is never a board")
	book._despawn_active_leaf()

	# The pointer: a drag on the shut cover, held 45 degrees up from the gutter.
	book.set_page(PDFBook.BookState.CLOSED, 0)
	await _settle()
	var edge := book.to_global(Vector3(book._book_width * 0.8, 0.0, 0.0))
	book._on_page_grab_begin(1, edge)
	var at := book.to_global(Vector3(0.1, 0.0, book._active_leaf.position.z + 0.1))
	book._update_fold_from_hand(at)
	_ok(absf(rad_to_deg(book._leaf_lift) - 45.0) < 2.0 and absf(book._fold_origin.x - fore) < 1e-3,
		"hardback/a dragged cover points at the hand, uncurled", "lift %.1f deg" % rad_to_deg(book._leaf_lift))
	book._abort_grab()

	book.queue_free()
	await _settle()
	_remove_tree("user://pdf_cache/" + cbz.md5_text())
	DirAccess.remove_absolute(cbz)


## The file is gone: the book stays a blank closed cover, and must be no bigger
## to the pointer than it looks.
func _test_unloadable_book() -> void:
	var book := _spawn_book("user://__book_tests_missing.pdf")
	await _settle()

	for zone: PageGrab in _zones(book):
		_ok(not zone.is_enabled(), "unloadable/%s is off" % zone.name)
		_ok(_shape_of(zone).disabled, "unloadable/%s shape is out of the world" % zone.name)
	# 0.3 m to the side: outside the book's own PointerArea (half-width 0.18),
	# well inside a default 1 m BoxShape3D.
	_ok(_ray_at(0.3) == null, "unloadable/a ray beside the book reaches what is behind it")
	_ok(not (_ray_at(0.0) is PageGrab), "unloadable/a ray at the book finds the book")

	# A book that cannot open keeps every authored default, and those are an
	# OPEN SPREAD centred on the spine: a page-width of collision hanging in
	# empty air beside the one cover quad that is actually drawn. That is what
	# "odd collision" was on the Quest, 2026-09-20.
	var body := book.get_node("CollisionShape3D") as CollisionShape3D
	var pointer := book.get_node("PointerArea/CollisionShape3D") as CollisionShape3D
	var cover := book.get_node("Cover") as MeshInstance3D
	var cover_w: float = (cover.mesh as QuadMesh).size.x
	_ok(is_equal_approx(body.position.x, cover.position.x),
		"unloadable/the body box sits on the cover, not the spine (%.3f vs %.3f)"
			% [body.position.x, cover.position.x])
	_ok(is_equal_approx((body.shape as BoxShape3D).size.x, cover_w),
		"unloadable/...and is no wider than the one mesh the book still shows")
	_ok(is_equal_approx(pointer.position.x, cover.position.x)
			and is_equal_approx((pointer.shape as BoxShape3D).size.x, cover_w),
		"unloadable/the pointer box follows it, no wider")
	_ok((body.shape as BoxShape3D).size.z < 0.005 and (pointer.shape as BoxShape3D).size.z < 0.005,
		"unloadable/...and no deeper than a cover (%.4f, %.4f)"
			% [(body.shape as BoxShape3D).size.z, (pointer.shape as BoxShape3D).size.z])
	# A push_error is invisible in a headset, so a silent navy slab reads as
	# "still loading" forever.
	_ok(book._net_status_label != null and book._net_status_label.visible
			and not book._net_status_label.text.is_empty(),
		"unloadable/and the book says it could not be opened")

	book.queue_free()
	await _settle()


func _test_loaded_book() -> void:
	_write_cbz(CBZ_PATH)
	var cbz := ProjectSettings.globalize_path(CBZ_PATH)
	var book := _spawn_book(cbz)
	await _settle()
	await _drain_renders(book)

	var right := book.get_node("PageGrabRight") as PageGrab
	var left := book.get_node("PageGrabLeft") as PageGrab
	var zone_x := right.position.x
	_ok(book.net_get_page()["state"] == 0 and zone_x > 0.05, "closed/book loaded and laid out")
	_ok(right.is_enabled() and not _shape_of(right).disabled, "closed/the cover can be opened")
	var size := (_shape_of(right).shape as BoxShape3D).size
	_ok(size.x < 0.2 and size.y < 0.3, "closed/zone is page-sized (%.3f x %.3f)" % [size.x, size.y])
	_ok(_ray_at(zone_x) == right, "closed/a ray at the fore edge finds the page")
	# Closed, there is no left page: that zone is off and lies over empty floor.
	_ok(not left.is_enabled() and _shape_of(left).disabled, "closed/no page on the left to grab")
	_ok(not (_ray_at(-zone_x) is PageGrab), "closed/a ray left of the spine is not stopped by a dead zone")

	# The pointer target is the book's outline in THIS state. Authored as an open
	# spread centred on the spine, it once answered from a page-width of empty
	# air beside a closed book.
	var pointer_area := book.get_node("PointerArea")
	_ok(_ray_at(-zone_x) == null, "closed/nothing answers the pointer left of the spine")
	_ok(_ray_at(0.03) == pointer_area, "closed/the cover's inner strip is the book itself")
	var fresh := BOOK_SCENE.instantiate()
	_ok((fresh.get_node("PointerArea/CollisionShape3D") as CollisionShape3D).shape
		!= (pointer_area.get_child(0) as CollisionShape3D).shape,
		"closed/pointer shape is this book's own, not the scene's shared one")
	# A book not read yet (spawning, or its file never opened) is two boards with
	# plain paper between them; they stood apart with nothing between, seen through.
	var unread := fresh.get_node_or_null("UnreadBlock") as MeshInstance3D
	var gap := absf((fresh.get_node("Cover") as Node3D).position.z - (fresh.get_node("BackCover") as Node3D).position.z)
	_ok(unread != null and unread.visible and unread.mesh is BoxMesh
		and (unread.mesh as BoxMesh).size.z <= gap and (unread.mesh as BoxMesh).size.z >= gap * 0.8,
		"unread/a book not read yet has paper filling the gap between its boards", "gap %.3f" % gap)
	_ok(((fresh.get_node("Spine/SpineMesh") as MeshInstance3D).mesh as BoxMesh).size.z >= gap,
		"unread/and a spine that reaches both boards")
	_ok(not book.has_node("UnreadBlock"), "unread/a loaded book has its own page stacks instead")
	fresh.free()

	book.set_page(PDFBook.BookState.OPEN, 0)
	await _settle()
	_ok(_ray_at(-zone_x) == left and _ray_at(zone_x) == right, "open/both pages answer")
	_ok(_ray_at(-0.03) == pointer_area, "open/the left page's inner strip is the book itself")

	book.set_page(PDFBook.BookState.LAST_PAGE, 1)
	await _settle()
	_ok(_ray_at(zone_x) == null, "last page/nothing answers the pointer right of the spine")
	_ok(_ray_at(-zone_x) == left, "last page/the back cover can be turned back")

	book.set_page(PDFBook.BookState.CLOSED, 0)
	await _settle()
	await _drain_renders(book)

	# A reload that fails has to take the live zone away again.
	book.load_pdf("user://__book_tests_missing.cbz")
	await _settle()
	_ok(not right.is_enabled() and _shape_of(right).disabled, "reload/failed load switches the zone off")
	_ok(not (_ray_at(zone_x) is PageGrab), "reload/and takes it out of the ray's way")

	book.queue_free()
	await _settle()
	_remove_tree("user://pdf_cache/" + cbz.md5_text())
	DirAccess.remove_absolute(cbz)


## The pointer finds the book exactly where it is drawn and nowhere else, in
## every state, through both things a ray can meet: the pointer layer (the XR
## laser's PointerArea and page zones) and the body (the desktop resolver also
## walks layer 3). It once answered 2 cm past every edge, 2 cm off both faces
## (a 4 cm floor on the body), and 3.5 cm off the pages (zones sized from the
## poke tip's reach) — a reticle in the air beside the book lit it.
func _test_pointer_hugs_the_book() -> void:
	_write_cbz(CBZ_PATH)
	var cbz := ProjectSettings.globalize_path(CBZ_PATH)
	var book := _spawn_book(cbz)
	await _settle()
	await _drain_renders(book)

	const OFF := 0.005  # well clear of the paper, well inside the old padding
	var half_h: float = book.book_height * 0.5
	var w: float = book._book_width
	var reach_x := w + book._spine_width() * 0.5
	for leg: Array in [["closed", PDFBook.BookState.CLOSED, 0, 0.0, reach_x],
			["open", PDFBook.BookState.OPEN, 0, -reach_x, reach_x],
			["last page", PDFBook.BookState.LAST_PAGE, 1, -reach_x, 0.0]]:
		var tag: String = leg[0]
		book.set_page(leg[1], leg[2])
		await _settle()
		var x0: float = leg[3]
		var x1: float = leg[4]
		# The outer edges, from the front, in x and in y.
		var outer_x := x1 if x1 > 0.0 else x0
		var sign_x := signf(outer_x)
		_ok(_front_hit(outer_x - sign_x * OFF, 0.0) != null, "%s/just inside the fore edge is the book" % tag)
		_ok(_front_hit(outer_x + sign_x * OFF, 0.0) == null, "%s/just outside the fore edge is not" % tag)
		var mid_x := outer_x * 0.5
		_ok(_front_hit(mid_x, half_h - OFF) != null, "%s/just inside the head is the book" % tag)
		_ok(_front_hit(mid_x, half_h + OFF) == null, "%s/just outside the head is not" % tag)
		_ok(_front_hit(mid_x, -half_h - OFF) == null, "%s/just outside the tail is not" % tag)
		# Depth: what a ray meets from the front is the drawn top, give or take
		# the page zone's millimetre.
		var top := _drawn_top(book)
		var hit := _hit(Vector3(mid_x, 0.0, 2.0), Vector3(mid_x, 0.0, -2.0))
		var hit_z: float = (hit.get("position", Vector3.INF) as Vector3).z
		_ok(absf(hit_z - top) < 0.002,
			"%s/the ray meets the book at its face (hit z %.4f, drawn %.4f)" % [tag, hit_z, top])
		# And from the side, just over the face, the ray passes clean over it.
		_ok(_hit(Vector3(2.0, 0.0, top + OFF), Vector3(-2.0, 0.0, top + OFF)).is_empty(),
			"%s/a ray skimming over the face does not stop on air" % tag)
		_ok(_hit(Vector3(2.0, 0.0, -top - OFF), Vector3(-2.0, 0.0, -top - OFF)).is_empty(),
			"%s/nor one skimming under the back" % tag)

	# The thinner half of an open book still turns from the laser: its zone is
	# the first thing met, though the other half's block stands higher.
	book.set_page(PDFBook.BookState.OPEN, 0)
	await _settle()
	var zone_x := (book.get_node("PageGrabLeft") as Node3D).position.x
	_ok(_ray_at(zone_x) == book.get_node("PageGrabLeft"), "open/the thin half's page answers first")

	book.queue_free()
	await _settle()
	_remove_tree("user://pdf_cache/" + cbz.md5_text())
	DirAccess.remove_absolute(cbz)


## The highest drawn surface: a shut book's cover, an open book's higher page.
func _drawn_top(book: PDFBook) -> float:
	if book._state != PDFBook.BookState.OPEN:
		return absf((book.get_node("Cover") as Node3D).position.z)
	return maxf(book._page_plane_z(1), book._page_plane_z(-1))


func _front_hit(x: float, y: float) -> Object:
	return _hit(Vector3(x, y, 2.0), Vector3(x, y, -2.0)).get("collider") as Object


## Pointer layer AND the pickable body: everything a pointer of either kind can meet.
func _hit(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, POINTABLE_LAYER | PICKABLE_LAYER)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	return get_viewport().find_world_3d().direct_space_state.intersect_ray(query)


## A page rendered on some earlier run is sitting in the cache dir, and reading
## it back is a ~11 ms decode plus a ~3 ms upload — against an 11 ms frame at
## 90 Hz. _get_page_texture used to do exactly that, inline, because no render
## was needed: a turn pulls in two pages and prefetches fifteen, so every turn
## of a book that had ever been read cost 28-34 ms and reopening one cost
## 150-220, while the FIRST read of the same book (nothing on disk yet, so it
## had to go to the pool) was smooth. Both paths go to the pool now.
## Numbers: DevTools/perf/page_turn_probe.gd.
func _test_a_cached_page_never_decodes_on_the_main_thread() -> void:
	_write_cbz(CBZ_PATH)
	var cbz := ProjectSettings.globalize_path(CBZ_PATH)
	var book := _spawn_book(cbz)
	await _settle()
	await _drain_renders(book)
	book.set_page(PDFBook.BookState.OPEN, 0)
	await _settle()
	await _drain_renders(book)
	_ok(FileAccess.file_exists(book._cache_dir + "page_002.png"),
		"cache/the pages really are on disk")

	# Where a reopened book, and any page the trim has moved past, starts from.
	book._texture_cache.clear()
	var got := book._get_page_texture(2)
	_ok(got == book._loading_texture and not book._texture_cache.has(2),
		"cache/asking for a page that is on disk hands back the placeholder, not a decode")
	_ok(book._pending_renders.has(2), "cache/...and queues it for the worker pool")
	await _drain_renders(book)
	_ok(book._texture_cache.has(2) and book._get_page_texture(2) == book._texture_cache[2],
		"cache/...which arrives a frame or two later")

	# The uploads themselves are capped: a whole finished prefetch window is
	# fifteen pages, and an ImageTexture each would land as one hitch.
	book._texture_cache.clear()
	book._upload_queue.clear()
	var img := Image.create(8, 8, false, Image.FORMAT_RGB8)
	# Queued furthest-from-the-spread FIRST on purpose: drained in arrival order
	# this passes whatever the queue does, and the reader would be left looking
	# at the placeholder while pages they cannot see went up ahead of it.
	for page in [3, 2, 1, 0]:
		book._upload_queue.append([page, img])
	book._drain_uploads()
	_ok(book._texture_cache.size() == book._uploads_per_frame(),
		"cache/at most %d pages are uploaded in a frame" % book._uploads_per_frame())
	# Nearest the open spread first, or a turn would show the placeholder while
	# pages nobody is looking at went up the queue ahead of it.
	_ok(book._texture_cache.has(1), "cache/...the pages being read go first")

	book.queue_free()
	await _settle()
	_remove_tree("user://pdf_cache/" + cbz.md5_text())
	DirAccess.remove_absolute(cbz)


## render_dpi is sized for an ordinary page, and a scan stored at its paper size
## is not one: the Ocarina of Time manual is 15.5 x 22.5 in, 2325 x 3375 at 150
## dpi, 30 MiB a texture. A room of five such books held 2.6 GiB of page textures
## at boot on a Quest 3 (2026-09-30). Pages are now capped at MAX_PAGE_PX on their
## long side, at render time and for the pages already sitting in the cache.
func _test_an_oversized_page_is_capped() -> void:
	var cap := PDFBook.MAX_PAGE_PX
	# 15.5 x 22.5 in, in PDF points.
	var dpi := PDFBook._fit_dpi(Vector2(1116, 1620), 150, false)
	var long_px := floori(1620 * dpi / 72.0)
	_ok(long_px <= cap and long_px > cap - 40,
		"cap/an oversized scan renders to the cap, not past it or far below (%d px)" % long_px)
	_ok(PDFBook._fit_dpi(Vector2(612, 792), 150, false) == 150,
		"cap/a letter page keeps render_dpi")
	# Half-page mode: a book page is half the source's width.
	_ok(PDFBook._fit_dpi(Vector2(2232, 1620), 150, true) == dpi,
		"cap/a two-page spread is capped by its halves")

	# A page rendered big on an earlier run is shrunk on its way in, and the
	# shrunk copy replaces it so the next launch decodes the small one.
	_write_cbz(CBZ_PATH)
	var cbz := ProjectSettings.globalize_path(CBZ_PATH)
	var book := _spawn_book(cbz)
	await _settle()
	await _drain_renders(book)
	var page_png := book._cache_dir + "page_002.png"
	Image.create(cap + 952, (cap + 952) / 2, false, Image.FORMAT_RGB8).save_png(page_png)
	book._texture_cache.clear()
	book._get_page_texture(2)
	await _drain_renders(book)
	var tex: Texture2D = book._texture_cache.get(2)
	_ok(tex != null and tex.get_width() == cap and tex.get_height() == cap / 2,
		"cap/a cached oversized page arrives at the cap (%s)" % (tex.get_size() if tex else "none"))
	var on_disk := Image.load_from_file(page_png)
	_ok(on_disk != null and on_disk.get_width() == cap,
		"cap/...and the cache file is rewritten at that size")
	_ok(not "
".join(DirAccess.get_files_at(book._cache_dir)).contains(".tmp"),
		"cap/...with no temporary file left behind")

	book.queue_free()
	await _settle()
	_remove_tree("user://pdf_cache/" + cbz.md5_text())
	DirAccess.remove_absolute(cbz)


## A mobile GPU takes pages as ETC2 with mipmaps, compressed on the worker and
## cached as blocks, so a page read before is a file read and an upload with no
## decode. Forced on here: the suite runs where `compress_pages` is off (desktop
## GPUs do not take ETC2), and the headless renderer uploads the blocks anyway.
func _test_pages_are_etc2_on_a_mobile_gpu() -> void:
	var was := PDFBook.compress_pages
	PDFBook.compress_pages = true
	_write_cbz(CBZ_PATH)
	var cbz := ProjectSettings.globalize_path(CBZ_PATH)
	_remove_tree("user://pdf_cache/" + cbz.md5_text())
	var book := _spawn_book(cbz)
	await _settle()
	await _drain_renders(book)
	var dir := book._cache_dir

	var cover := book._texture_cache.get(0) as ImageTexture
	_ok(cover != null and cover.get_format() == Image.FORMAT_ETC2_RGB8,
		"etc2/a page arrives as ETC2 (%s)" % (cover.get_format() if cover else "none"))
	var blocks := PDFBook._load_page_blocks(dir + "page_000.etc2")
	_ok(blocks != null and blocks.get_format() == Image.FORMAT_ETC2_RGB8 and blocks.has_mipmaps(),
		"etc2/...cached as its blocks, with mipmaps")
	_ok(not FileAccess.file_exists(dir + "page_000.png"), "etc2/...and no PNG is written beside it")
	_ok(book._spine_strip != null, "etc2/the spine still takes its colour from the cover")

	# Read back from the blocks.
	book._texture_cache.clear()
	book._get_page_texture(1)
	await _drain_renders(book)
	var again := book._texture_cache.get(1) as ImageTexture
	_ok(again != null and again.get_format() == Image.FORMAT_ETC2_RGB8,
		"etc2/a page read before comes back from its blocks")

	# A cache from before compression: the PNG is compressed on its way in.
	DirAccess.remove_absolute(dir + "page_002.etc2")
	Image.create(20, 28, false, Image.FORMAT_RGB8).save_png(dir + "page_002.png")
	book._texture_cache.clear()
	book._get_page_texture(2)
	await _drain_renders(book)
	var migrated := book._texture_cache.get(2) as ImageTexture
	_ok(migrated != null and migrated.get_format() == Image.FORMAT_ETC2_RGB8
			and PDFBook._load_page_blocks(dir + "page_002.etc2") != null,
		"etc2/an old PNG page is compressed and cached as blocks")

	# A damaged blocks file is dropped rather than shown, and the next request
	# renders the page again.
	var f := FileAccess.open(dir + "page_001.etc2", FileAccess.WRITE)
	f.store_buffer("not a page".to_utf8_buffer())
	f.close()
	book._texture_cache.clear()
	book._get_page_texture(1)
	await _drain_renders(book)
	_ok(not book._texture_cache.has(1) and not FileAccess.file_exists(dir + "page_001.etc2"),
		"etc2/a damaged blocks file is thrown away, not uploaded")
	book._get_page_texture(1)
	await _drain_renders(book)
	_ok(book._texture_cache.has(1) and PDFBook._load_page_blocks(dir + "page_001.etc2") != null,
		"etc2/...and the page is rendered and cached again")

	PDFBook.compress_pages = was
	book.queue_free()
	await _settle()
	_remove_tree("user://pdf_cache/" + cbz.md5_text())
	DirAccess.remove_absolute(cbz)


## A manual is often scraped moments before it is spawned, and a file still
## being written opens as a TRUNCATED one and fails. Nothing looked again —
## `pdf_path` is already set, so re-assigning it is a no-op — and the book was a
## navy slab for the rest of its life. Reproduced with a real PDF cut to 55%
## (`DevTools/vr/manual_probe.gd`); a half-written CBZ fails the same way here.
func _test_a_half_written_manual_recovers() -> void:
	const PARTIAL := "user://__book_tests_partial.cbz"
	var path := ProjectSettings.globalize_path(PARTIAL)
	_write_cbz(PARTIAL)
	var whole := FileAccess.get_file_as_bytes(path)
	var cut := FileAccess.open(path, FileAccess.WRITE)
	@warning_ignore("integer_division")
	var half := whole.size() / 2
	cut.store_buffer(whole.slice(0, half))
	cut.close()

	var book := _spawn_book(path)
	await _settle()
	_ok(book._page_count == 0, "retry/a half-written manual does not open")
	_ok(book._net_status_label != null and book._net_status_label.visible,
		"retry/...and the book says it is still trying")

	# The scrape finishes.
	var done := FileAccess.open(path, FileAccess.WRITE)
	done.store_buffer(whole)
	done.close()
	# Polled in real time, not frames: the retry is on a SceneTreeTimer (its
	# first backoff is 1 s), and a headless frame is far shorter than a second.
	await _wait_until(func() -> bool: return book._page_count > 0, 8.0)
	_ok(book._page_count > 0,
		"retry/once the file is whole the book opens itself (%d pages)" % book._page_count)

	# It must also GIVE UP. Driven directly rather than waiting out the backoff
	# (1+2+3+4 s of scene time), which would dominate the suite.
	var doomed := _spawn_book(ProjectSettings.globalize_path(PARTIAL))
	await _settle()
	var before: int = doomed._load_retries
	for i in PDFBook.LOAD_RETRIES + 3:
		doomed._fail_or_retry(path, "Could not open")
	_ok(doomed._load_retries == PDFBook.LOAD_RETRIES,
		"retry/gives up after %d tries, not forever (%d)" % [PDFBook.LOAD_RETRIES, doomed._load_retries])
	_ok(doomed._net_status_label != null and doomed._net_status_label.text.contains("Could not open"),
		"retry/...and then says so instead of claiming it is still opening")
	_ok(before <= PDFBook.LOAD_RETRIES, "retry/the counter never ran away on its own")
	doomed.queue_free()
	await _settle()

	book.queue_free()
	await _settle()
	_remove_tree("user://pdf_cache/" + path.md5_text())
	DirAccess.remove_absolute(path)


## A scraped manual lives under roms/<systemid>/media/, so a room saved before a
## folder was renamed has to find it the way it finds the ROM. Writes one file
## under the player's REAL roms root (the path cannot be redirected) and removes
## exactly what it created.
func _test_saved_manual_follows_its_folder() -> void:
	var root := RomLibrary.default_roms_root()
	var created: Array[String] = []
	var dir := root
	for part: String in ["n64", "media", "manual"]:
		dir = dir.path_join(part)
		if not DirAccess.dir_exists_absolute(dir):
			created.append(dir)
	DirAccess.make_dir_recursive_absolute(dir)
	RomLibrary.forget_rom_dirs()
	var now := dir.path_join(MANUAL_NAME)
	_write_cbz(now)

	var saved := root.path_join("nintendo_64/media/manual").path_join(MANUAL_NAME)
	var sp := ScenePersistence.new()
	var back := sp.deserialize_object({"type": "book", "pdf_path": saved}) as PDFBook
	_ok(back != null and back.pdf_path.simplify_path() == now.simplify_path(),
		"restore/a manual saved under the old folder name is found under the new one")
	if back != null:
		back.free()

	DirAccess.remove_absolute(now)
	created.reverse()
	for made: String in created:
		DirAccess.remove_absolute(made)
	RomLibrary.forget_rom_dirs()


# ── helpers ───────────────────────────────────────────────────────────────────

## VR: the trigger that pinches a page with the fingertip is also the laser's press,
## and the laser sees no Area3D, so it went through the book to whatever stood behind
## it. Reported: taking a page of a book on a sofa sat the player down on the cushion.
## A hand on a page (its tip in the zone, or latched) is ENGAGED (PokeTip.engage), which
## turns its laser off; off the page it is free. The laser's side: poke_engage_tests.
func _test_a_finger_on_a_page_has_no_laser() -> void:
	var zone := PageGrab.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	zone.add_child(shape)
	add_child(zone)
	zone.global_position = Vector3(5, 1, 0)

	var origin := XROrigin3D.new()
	add_child(origin)
	var ctrl := XRController3D.new()
	ctrl.tracker = &"right_hand"
	ctrl.pose = &"default"
	origin.add_child(ctrl)
	var tracker := XRControllerTracker.new()
	tracker.name = &"right_hand"
	XRServer.add_tracker(tracker)
	tracker.set_pose(&"default", Transform3D.IDENTITY, Vector3.ZERO, Vector3.ZERO,
		XRPose.XR_TRACKING_CONFIDENCE_HIGH)
	var free_hand := func() -> bool: return not PokeTip.is_engaged(ctrl)
	var tip_at := func(world: Vector3) -> void:
		origin.global_position = world + Vector3(0, 0, PokeTip.TIP_FORWARD)
		PokeTip._cache_frame = -1

	tip_at.call(zone.global_position + Vector3(0, 0.5, 0))
	await _settle()
	zone.set_enabled(true)
	await _settle()
	_ok(free_hand.call(), "laser/a hand away from the page keeps its laser")

	tip_at.call(zone.global_position)
	await _settle()
	_ok(not free_hand.call(), "laser/a fingertip on the page turns its laser off")

	tracker.set_input(&"trigger", 1.0)
	await _settle()
	tip_at.call(zone.global_position + Vector3(0, 0.5, 0))
	await _settle()
	_ok(zone.held_by() == ctrl and not free_hand.call(),
		"laser/a hand dragging the page keeps it off, off the zone too")

	tracker.set_input(&"trigger", 0.0)
	await _settle()
	_ok(zone.held_by() == null and free_hand.call(), "laser/let go off the page, the laser is back")

	tip_at.call(zone.global_position)
	await _settle()
	zone.set_enabled(false)
	await _settle()
	_ok(free_hand.call(), "laser/a page that goes away gives the laser back")

	zone.set_enabled(true)
	await _settle()
	zone.free()
	await _settle()
	_ok(free_hand.call(), "laser/a page freed under the finger gives the laser back")

	XRServer.remove_tracker(tracker)
	origin.free()


func _spawn_book(path: String) -> PDFBook:
	var book := BOOK_SCENE.instantiate() as PDFBook
	book.freeze = true
	book.pdf_path = path
	add_child(book)
	return book


## _ready awaits a frame before loading, set_enabled defers the shape, and the
## physics server has to step before a ray sees either.
func _settle() -> void:
	for i in 3:
		await get_tree().process_frame
	for i in 3:
		await get_tree().physics_frame


## Page decodes run on the worker pool and write into the cache dir — let them
## finish before it is deleted.
func _drain_renders(book: PDFBook) -> void:
	for i in 300:
		if book._pending_renders.is_empty():
			return
		await get_tree().process_frame


func _zones(book: PDFBook) -> Array[PageGrab]:
	return [book.get_node("PageGrabRight") as PageGrab, book.get_node("PageGrabLeft") as PageGrab]


func _shape_of(zone: PageGrab) -> CollisionShape3D:
	return zone.get_child(0) as CollisionShape3D


## What the reticle would land on, looking square at the book's front, x metres
## along it. Same layer and area/body flags as the pointer.
func _ray_at(x: float) -> Object:
	var query := PhysicsRayQueryParameters3D.create(
		Vector3(x, 0.0, 2.0), Vector3(x, 0.0, -2.0), POINTABLE_LAYER)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	var hit := get_viewport().find_world_3d().direct_space_state.intersect_ray(query)
	return hit.get("collider") as Object


func _write_cbz(path: String, pages := 4) -> void:
	var zip := ZIPPacker.new()
	zip.open(path)
	for i in pages:
		var img := Image.create(20, 28, false, Image.FORMAT_RGB8)
		img.fill(Color(0.2 * i, 0.5, 0.5))
		zip.start_file("page_%02d.png" % i)
		zip.write_file(img.save_png_to_buffer())
		zip.close_file()
	zip.close()


func _remove_tree(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for file: String in dir.get_files():
		dir.remove(file)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))



## What the desktop hand shows of a caught book (desktop_hold_face) is what the meshes draw: the cover's
## box while it is shut (right of the spine), the whole spread open, the back cover on the last page; its
## front faces +Z with the top edge +Y, and the stamp moves with the state so the hand refits.
func _test_desktop_hold_face() -> void:
	_write_cbz(CBZ_PATH, 6)
	var cbz := ProjectSettings.globalize_path(CBZ_PATH)
	var book := _spawn_book(cbz)
	await _settle()
	await _drain_renders(book)
	var stamps: Array[int] = []
	for state: int in [PDFBook.BookState.CLOSED, PDFBook.BookState.OPEN, PDFBook.BookState.LAST_PAGE]:
		book.set_page(state, 0 if state != PDFBook.BookState.LAST_PAGE else 4)
		await _settle()
		var face := book.desktop_hold_face()
		var seen := DesktopPickup.visual_bounds(book)
		var name: String = ["shut", "open", "last page"][state]
		_ok(not face.is_empty() and face["normal"] == Vector3.BACK and face["up"] == Vector3.UP,
			"hold face/%s: the face is +Z with the top edge +Y" % name)
		var centre: Vector3 = face["center"]
		_ok(absf(float(face["height"]) - seen.size.y) < 0.02 and absf(seen.get_center().y - centre.y) < 0.02,
			"hold face/%s: as tall as it is drawn" % name, "%.3f / %.3f" % [float(face["height"]), seen.size.y])
		_ok(absf(float(face["width"]) - seen.size.x) < 0.02 and absf(seen.get_center().x - centre.x) < 0.02,
			"hold face/%s: as wide as it is drawn, and centred where it is" % name,
			"w %.3f / %.3f, x %.3f / %.3f" % [float(face["width"]), seen.size.x, centre.x, seen.get_center().x])
		stamps.append(book.desktop_hold_stamp())
	_ok(stamps[0] != stamps[1] and stamps[1] != stamps[2] and stamps[0] != stamps[2],
		"hold face/the stamp tells shut, open and last page apart", str(stamps))
	var stamp_before := book.desktop_hold_stamp()
	book._book_width += 0.02
	_ok(book.desktop_hold_stamp() != stamp_before, "hold face/the stamp moves with the page size, not only the state")
	book._book_width -= 0.02
	# Read the way a person reads: held by the OUTER edges, not hung from the middle.
	_ok(book.desktop_reading_grips().is_empty(), "reading grips/a book nobody holds has none")
	var pivot := Node3D.new()
	pivot.set_script(load("res://Scripts/Desktop/desktop_hand_pivot.gd"))
	pivot.add_to_group("desktop_hand")
	add_child(pivot)
	book.set_page(PDFBook.BookState.OPEN, 2)
	await _settle()
	book.pick_up(pivot)
	var grips := book.desktop_reading_grips()
	var reach := book._book_width * 0.8
	_ok(grips.size() == 2 and grips[0].x < -reach and grips[1].x > reach,
		"reading grips/an open book is held by both outer edges", str(grips))
	_ok(book._flop_grips()[0].x < -reach and book._flop_grips()[1].x > reach,
		"reading grips/the flop is told so", str(book._flop_grips()))
	book.set_page(PDFBook.BookState.CLOSED, 0)
	await _settle()
	grips = book.desktop_reading_grips()
	_ok(grips.size() == 2 and grips[0].x > reach and not grips[1].is_finite(),
		"reading grips/a shut book is held by its cover's free edge", str(grips))
	book.let_go(pivot, Vector3.ZERO, Vector3.ZERO)
	await get_tree().process_frame
	_ok(book.desktop_reading_grips().is_empty(), "reading grips/let go, none again")
	pivot.queue_free()
	book.queue_free()
	_remove_tree("user://pdf_cache/" + cbz.md5_text())
	DirAccess.remove_absolute(cbz)
	await get_tree().process_frame
