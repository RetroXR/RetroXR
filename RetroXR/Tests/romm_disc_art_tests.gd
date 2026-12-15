## RommDiscArt — a downloaded disc's or floppy's pictures off the RomM server, filed into its media slots.
##
##     "$godot" --headless --path RetroXR res://Tests/romm_disc_art_tests.tscn [-- --only=<group>]
##
## Groups: path/ plan/ image/ kind/ fetch/ case/ cover/
##
## The fetch cases run against an in-process HTTP server that answers each path with what the case scripted (the
## server records every request, so "it never asked" is a check too). Not covered: a real RomM server's field
## names and paths (they come from its source, never from a live one), how a case or a disc LOOKS wearing these
## pictures (DevTools/room, windowed) and the Quest.
extends "res://Tests/test_suite.gd"

const TEST_SYSTEM := "__romm_art_selftest"
const ASSETS := "/assets/romm/resources/"

var _only := ""
var _dir := ""


func _ready() -> void:
	suite_tag = "romm_art"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=")
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[romm_art] TIMEOUT")
		get_tree().quit(1))
	_dir = RomLibrary.rom_dir_for_system(TEST_SYSTEM)
	_clean()
	if _group("path/"):
		_test_server_path()
	if _group("plan/"):
		_test_plan()
	if _group("image/"):
		_test_images()
	if _group("kind/"):
		_test_kind()
	if _group("fetch/"):
		_test_fetch()
	if _group("case/"):
		await _test_case()
	if _group("cover/"):
		_test_cover()
	_clean()
	_finish()


func _group(name: String) -> bool:
	return _only.is_empty() or name.begins_with(_only)


func _clean() -> void:
	_rm_rf(_dir)


func _rm_rf(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for sub in DirAccess.get_directories_at(path):
		_rm_rf(path.path_join(sub))
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)


# ---------------------------------------------------------------------------
# Fixtures
# ---------------------------------------------------------------------------

## A picture with noise in it (a flat one compresses under the size an error page would be), `w` x `h`.
func _picture(w: int, h: int, seed_value := 1, format := "png") -> PackedByteArray:
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for y in h:
		for x in w:
			img.set_pixel(x, y, Color(rng.randf(), rng.randf(), rng.randf()))
	return img.save_png_to_buffer() if format == "png" else img.save_jpg_to_buffer(0.9)


func _record() -> Dictionary:
	return {
		"ss_metadata": {
			"box2d_path": "roms/1/7/box2d/ss_box.png",
			"box2d_back_path": "roms/1/7/box2d_back/ss_back.png",
			"box2d_side_path": "roms/1/7/box2d_side/ss_side.png",
			"physical_path": "roms/1/7/physical/ss_disc.png",
			# Another host's: never fetched.
			"box2d_url": "https://screenscraper.example/media/box.png",
		},
		"launchbox_metadata": {"box2d_path": "roms/1/7/box2d/lb_box.png"},
		"gamelist_metadata": {"box2d_path": "roms/1/7/box2d/gl_box.png",
			"box2d_url": "file:///home/someone/box.png"},
		"path_cover_large": ASSETS + "roms/1/7/cover/big.png?ts=2026",
		"path_cover_small": ASSETS + "roms/1/7/cover/small.png?ts=2026",
	}


func _paths(list: Variant) -> Array:
	var out: Array = []
	for item: Variant in list:
		out.append(str((item as Dictionary)["path"]).get_slice("?", 0).get_file())
	return out


# ---------------------------------------------------------------------------
# path/
# ---------------------------------------------------------------------------

func _test_server_path() -> void:
	_eq(RommDiscArt.server_path("roms/1/7/box2d/box.png"), ASSETS + "roms/1/7/box2d/box.png", "path/a relative path lives under RomM's resources")
	_eq(RommDiscArt.server_path("./roms/1/box.png"), ASSETS + "roms/1/box.png", "path/a leading ./ goes")
	_eq(RommDiscArt.server_path("/assets/romm/resources/roms/1/c.png?ts=9"), "/assets/romm/resources/roms/1/c.png?ts=9", "path/the cover's own absolute path is kept, buster and all")
	_eq(RommDiscArt.server_path("roms/1/a b.png"), ASSETS + "roms/1/a%20b.png", "path/a space is escaped")
	_eq(RommDiscArt.server_path("https://screenscraper.example/x.png"), "", "path/another host is nothing")
	_eq(RommDiscArt.server_path("//cdn.example/x.png"), "", "path/a scheme-less host is nothing")
	_eq(RommDiscArt.server_path("file:///home/x/box.png"), "", "path/a file URI is nothing")
	_eq(RommDiscArt.server_path("/etc/passwd"), "", "path/an absolute path outside /assets is nothing")
	_eq(RommDiscArt.server_path("roms/../../etc/passwd"), "", "path/walking up is nothing")
	_eq(RommDiscArt.server_path(""), "", "path/empty is nothing")
	_eq(RommDiscArt.server_path(null), "", "path/null is nothing")
	_eq(RommDiscArt.server_path(42), "", "path/a number is nothing")


# ---------------------------------------------------------------------------
# plan/
# ---------------------------------------------------------------------------

func _test_plan() -> void:
	var disc := RommDiscArt.plan(_record(), "disc")
	_eq(_paths(disc.get("box_front", [])), ["ss_box.png", "lb_box.png", "gl_box.png", "big.png", "small.png"],
		"plan/disc front: ScreenScraper's box, LaunchBox's, the gamelist's, then the cover large and small")
	_eq(_paths(disc.get("box_back", [])), ["ss_back.png"], "plan/disc back: the provider's, no cover fallback")
	_eq(_paths(disc.get("box_side", [])), ["ss_side.png"], "plan/disc side: the provider's only")
	_eq(_paths(disc.get("label", [])), ["ss_disc.png", "big.png", "small.png"],
		"plan/disc label: the physical scan, then the cover")
	var label: Array = disc["label"]
	_eq(str((label[0] as Dictionary)["fit"]), RommDiscArt.FIT_NONE, "plan/the disc's own scan is used as it is")
	_eq(str((label[1] as Dictionary)["fit"]), RommDiscArt.FIT_SQUARE, "plan/a cover on a disc is cut to its centre square")
	var front: Array = disc["box_front"]
	_eq(str((front[3] as Dictionary)["fit"]), RommDiscArt.FIT_NONE, "plan/a cover on the case is not cut")
	var all := JSON.stringify(disc)
	_ok(not all.contains("screenscraper.example") and not all.contains("file:"),
		"plan/a provider's own URL is never a candidate")

	var floppy := RommDiscArt.plan(_record(), "floppy")
	_eq(floppy.keys(), ["label"], "plan/a floppy gets a label and nothing else")
	_eq(_paths(floppy["label"]), ["ss_disc.png", "big.png", "small.png"], "plan/floppy label: the physical scan, then the cover")
	_eq(str(((floppy["label"] as Array)[1] as Dictionary)["fit"]), RommDiscArt.FIT_LANDSCAPE,
		"plan/a cover on a floppy label only when it is landscape")

	var cover_only := RommDiscArt.plan({"path_cover_small": ASSETS + "roms/1/7/cover/small.png"}, "disc")
	_eq(cover_only.keys().size(), 2, "plan/a cover alone fills the front and the label")
	_ok(not cover_only.has("box_back") and not cover_only.has("box_side"), "plan/a cover alone says nothing of the back or the side")
	_eq(RommDiscArt.plan({}, "disc"), {}, "plan/a game the server knows no picture of has no plan")
	_eq(RommDiscArt.plan(_record(), "cart"), {}, "plan/a cartridge has no plan")
	var same := RommDiscArt.plan({"path_cover_large": ASSETS + "c/x.png?ts=1", "path_cover_small": ASSETS + "c/x.png?ts=1"}, "disc")
	_eq((same["box_front"] as Array).size(), 1, "plan/the same cover twice is one candidate")
	var odd := RommDiscArt.plan({"ss_metadata": "no", "launchbox_metadata": null, "gamelist_metadata": {"box2d_path": 5}}, "disc")
	_eq(odd, {}, "plan/provider records of the wrong shape are skipped")
	var wii := RommDiscArt.plan(_record(), "disc", "wii")
	_eq(_paths(wii.get("label", [])), ["ss_disc.png"],
		"plan/a Wii disc's label is its scan only: with none it wears the Wii print template, never a cut cover")
	_eq(_paths(wii.get("box_front", [])), _paths(disc.get("box_front", [])), "plan/a Wii's case still takes the cover")


# ---------------------------------------------------------------------------
# image/
# ---------------------------------------------------------------------------

func _test_images() -> void:
	var png := _picture(40, 20)
	_eq(RommDiscArt.sniff_ext(png), "png", "image/a PNG is read from its first bytes")
	_eq(RommDiscArt.sniff_ext(_picture(16, 16, 2, "jpg")), "jpg", "image/a JPEG is read from its first bytes")
	_eq(RommDiscArt.sniff_ext("<html>404</html>".to_utf8_buffer()), "", "image/an error page is no picture")
	_eq(RommDiscArt.sniff_ext(PackedByteArray()), "", "image/nothing is no picture")
	var riff := PackedByteArray()
	riff.append_array("RIFF".to_ascii_buffer())
	riff.append_array(PackedByteArray([0, 0, 0, 0]))
	riff.append_array("WEBP".to_ascii_buffer())
	_eq(RommDiscArt.sniff_ext(riff), "webp", "image/a WebP is read from its first bytes")

	var plain := RommDiscArt.prepare(png, RommDiscArt.FIT_NONE)
	_eq(plain.get("bytes", PackedByteArray()), png, "image/a picture used as it is stays byte for byte")
	_eq(RommDiscArt.prepare(png.slice(0, 30), RommDiscArt.FIT_NONE), {}, "image/a cut-off picture is refused")
	_eq(RommDiscArt.prepare("x".repeat(900).to_utf8_buffer(), RommDiscArt.FIT_NONE), {}, "image/bytes that are not a picture are refused")

	var cut := RommDiscArt.prepare(_picture(40, 20), RommDiscArt.FIT_SQUARE)
	var square := Image.new()
	square.load_png_from_buffer(cut.get("bytes", PackedByteArray()))
	_eq(square.get_size(), Vector2i(20, 20), "image/a landscape cover cut for a disc is its centred square")
	var tall := RommDiscArt.prepare(_picture(20, 40), RommDiscArt.FIT_SQUARE)
	var tall_img := Image.new()
	tall_img.load_png_from_buffer(tall.get("bytes", PackedByteArray()))
	_eq(tall_img.get_size(), Vector2i(20, 20), "image/a portrait cover cut for a disc is its centred square")
	var already := RommDiscArt.prepare(_picture(24, 24), RommDiscArt.FIT_SQUARE)
	_eq(already.get("bytes", PackedByteArray()), _picture(24, 24), "image/a square one is not re-encoded")

	_ok(not RommDiscArt.prepare(_picture(40, 20), RommDiscArt.FIT_LANDSCAPE).is_empty(), "image/a landscape cover suits a floppy's label")
	_eq(RommDiscArt.prepare(_picture(20, 40), RommDiscArt.FIT_LANDSCAPE), {}, "image/a portrait cover does not")


# ---------------------------------------------------------------------------
# kind/
# ---------------------------------------------------------------------------

func _test_kind() -> void:
	_eq(RommDiscArt.kind_of("psx", "Game (USA).cue"), "disc", "kind/a PlayStation disc is a disc")
	_eq(RommDiscArt.kind_of("psx", "Game (USA).zip"), "disc", "kind/an archive on a disc system is the system's: a disc")
	_eq(RommDiscArt.kind_of("c64", "game.d64"), "floppy", "kind/a Commodore disk image is a floppy")
	_eq(RommDiscArt.kind_of("snes", "Game.sfc"), "", "kind/a cartridge has no pictures filed here")
	_eq(RommDiscArt.kind_of("arcade", "game.zip"), "", "kind/an arcade board is the cabinet's")
	_eq(RommDiscArt.kind_of("", "game.cue"), "", "kind/no system, no kind")
	_eq(RommDiscArt.kind_of("psx", ""), "", "kind/no file, no kind")


# ---------------------------------------------------------------------------
# fetch/
# ---------------------------------------------------------------------------

func _test_fetch() -> void:
	var stem := "Test Game (USA)"
	var launch := _dir.path_join(stem + ".cue")
	var big := _picture(48, 64, 3)          # a portrait cover
	var box := _picture(48, 64, 4)
	var disc_scan := _picture(64, 64, 5)
	var wide := _picture(64, 32, 6)         # a landscape picture

	# 1. A disc whose server holds everything: each slot takes its own picture.
	var srv := RouterServer.new()
	srv.add_json("/api/roms/7", _record())
	srv.add("/assets/romm/resources/roms/1/7/box2d/ss_box.png", box)
	srv.add("/assets/romm/resources/roms/1/7/box2d_back/ss_back.png", _picture(48, 64, 7))
	srv.add("/assets/romm/resources/roms/1/7/box2d_side/ss_side.png", _picture(12, 64, 8))
	srv.add("/assets/romm/resources/roms/1/7/physical/ss_disc.png", disc_scan)
	srv.add("/assets/romm/resources/roms/1/7/cover/big.png", big)
	_ok(srv.start(), "fetch/the test server listens")
	var got := RommDiscArt.fetch(srv.base_url(), PackedStringArray(), 7, "disc", _dir, launch)
	srv.stop()
	_ok(got.keys().size() == 4, "fetch/a full record fills the four slots of a disc", "wrote %s" % [got])
	_eq(got.get("box_front"), "ss", "fetch/the front is ScreenScraper's box, not the cover")
	_eq(got.get("label"), "ss", "fetch/the label is the disc's own scan")
	for slot: String in ["box_front", "box_back", "box_side", "label"]:
		_ok(RommDiscArt.slot_filled(_dir, slot, stem), "fetch/%s is on disk" % slot)
	_eq(FileAccess.get_file_as_bytes(_dir.path_join("media/label").path_join(stem + ".png")), disc_scan,
		"fetch/the disc's label is the scan, byte for byte")
	_ok(not srv.asked("/assets/romm/resources/roms/1/7/cover/big.png"), "fetch/the cover is not fetched for slots filled by better pictures")
	_ok(not srv.asked_any_containing("screenscraper"), "fetch/another host is never asked")
	_ok(not srv.asked_any_containing(".part"), "fetch/no temp file name leaks")

	# 2. Again: nothing is there to fill, so the server is not even asked.
	var srv2 := RouterServer.new()
	srv2.add_json("/api/roms/7", _record())
	srv2.start()
	var again := RommDiscArt.fetch(srv2.base_url(), PackedStringArray(), 7, "disc", _dir, launch)
	srv2.stop()
	_eq(again, {}, "fetch/a second download writes nothing")
	_eq(srv2.hits.size(), 0, "fetch/with every slot filled the server is not asked at all")

	# 3. Never over a picture that is there (a scrape's, the player's): only the empty slots are written.
	_rm_rf(_dir.path_join("media/label"))
	_rm_rf(_dir.path_join("media/box_back"))
	_rm_rf(_dir.path_join("media/box_front"))
	DirAccess.make_dir_recursive_absolute(_dir.path_join("media/box_front"))
	var mine := _picture(30, 30, 99)
	var mine_file := FileAccess.open(_dir.path_join("media/box_front").path_join(stem + ".jpg"), FileAccess.WRITE)
	mine_file.store_buffer(mine)
	mine_file.close()
	var srv3 := RouterServer.new()
	srv3.add_json("/api/roms/7", _record())
	srv3.add("/assets/romm/resources/roms/1/7/box2d/ss_box.png", box)
	srv3.add("/assets/romm/resources/roms/1/7/box2d_back/ss_back.png", _picture(48, 64, 7))
	srv3.add("/assets/romm/resources/roms/1/7/physical/ss_disc.png", disc_scan)
	srv3.start()
	var third := RommDiscArt.fetch(srv3.base_url(), PackedStringArray(), 7, "disc", _dir, launch)
	srv3.stop()
	_ok(third.keys().size() == 2, "fetch/only the two emptied slots are written", "wrote %s" % [third])
	_eq(FileAccess.get_file_as_bytes(_dir.path_join("media/box_front").path_join(stem + ".jpg")), mine,
		"fetch/a picture already in a slot is left alone")
	_ok(not FileAccess.file_exists(_dir.path_join("media/box_front").path_join(stem + ".png")),
		"fetch/and no second front is written beside it")

	# 4. Fallbacks: the disc's own scan is a 404, the provider's front is an error page: the cover takes both slots.
	_clean()
	var srv4 := RouterServer.new()
	srv4.add_json("/api/roms/7", _record())
	srv4.add("/assets/romm/resources/roms/1/7/box2d/ss_box.png", "<html>no</html>".repeat(60).to_utf8_buffer())
	srv4.add("/assets/romm/resources/roms/1/7/cover/big.png", big)
	srv4.start()
	var fb := RommDiscArt.fetch(srv4.base_url(), PackedStringArray(), 7, "disc", _dir, launch)
	srv4.stop()
	_eq(fb.get("box_front"), "cover", "fetch/an error page where the box should be falls back to the cover")
	_eq(fb.get("label"), "cover", "fetch/no disc scan: the disc wears the cover")
	_ok(not fb.has("box_back") and not fb.has("box_side"), "fetch/nothing invented for a back or a side the server lacks")
	var disc_face := Image.new()
	disc_face.load_png_from_buffer(FileAccess.get_file_as_bytes(_dir.path_join("media/label").path_join(stem + ".png")))
	_eq(disc_face.get_size(), Vector2i(48, 48), "fetch/the cover on the disc is its centred square")
	var case_front := Image.new()
	case_front.load_png_from_buffer(FileAccess.get_file_as_bytes(_dir.path_join("media/box_front").path_join(stem + ".png")))
	_eq(case_front.get_size(), Vector2i(48, 64), "fetch/the cover on the case is whole")

	# 5. A floppy: the physical scan; with none, a portrait cover is NOT a label, a landscape one is.
	_clean()
	var floppy_launch := _dir.path_join("Disk Game.d64")
	var srv5 := RouterServer.new()
	srv5.add_json("/api/roms/8", {"path_cover_large": ASSETS + "roms/1/8/cover/big.png"})
	srv5.add("/assets/romm/resources/roms/1/8/cover/big.png", big)
	srv5.start()
	var f1 := RommDiscArt.fetch(srv5.base_url(), PackedStringArray(), 8, "floppy", _dir, floppy_launch)
	srv5.stop()
	_eq(f1, {}, "fetch/a portrait cover is no floppy label")
	_ok(not RommDiscArt.slot_filled(_dir, "label", "Disk Game"), "fetch/so the floppy keeps its title text")
	var srv6 := RouterServer.new()
	srv6.add_json("/api/roms/8", {"path_cover_large": ASSETS + "roms/1/8/cover/big.png"})
	srv6.add("/assets/romm/resources/roms/1/8/cover/big.png", wide)
	srv6.start()
	var f2 := RommDiscArt.fetch(srv6.base_url(), PackedStringArray(), 8, "floppy", _dir, floppy_launch)
	srv6.stop()
	_eq(f2.get("label"), "cover", "fetch/a landscape cover is a floppy's label")
	_ok(not RommDiscArt.slot_filled(_dir, "box_front", "Disk Game"), "fetch/a floppy gets no case pictures")
	_clean()

	# 5b. A slot filled in ANOTHER of the system's folders (an alias folder's scrape) is filled: the readers search
	# every folder, primary first, so a picture written into the primary would win over the scrape's.
	var alias := _dir + "_alias"
	_rm_rf(alias)
	DirAccess.make_dir_recursive_absolute(alias.path_join("media/box_front"))
	var scraped := FileAccess.open(alias.path_join("media/box_front").path_join(stem + ".png"), FileAccess.WRITE)
	scraped.store_buffer(_picture(30, 40, 77))
	scraped.close()
	var srv8 := RouterServer.new()
	srv8.add_json("/api/roms/7", {"path_cover_large": ASSETS + "roms/1/7/cover/big.png"})
	srv8.add("/assets/romm/resources/roms/1/7/cover/big.png", big)
	srv8.start()
	var aliased := RommDiscArt.fetch(srv8.base_url(), PackedStringArray(), 7, "disc", _dir, launch, Callable(), "",
		PackedStringArray([_dir, alias]))
	srv8.stop()
	_ok(not aliased.has("box_front"), "fetch/a front scraped into an alias folder is not written over in the primary",
		"wrote %s" % [aliased])
	_ok(not RommDiscArt.slot_filled(_dir, "box_front", stem), "fetch/so the primary folder gets no front of RomM's")
	_eq(aliased.get("label"), "cover", "fetch/the slots empty everywhere are still filled")
	_rm_rf(alias)
	_clean()

	# 6. A server that will not say: nothing is written and nothing breaks.
	var srv7 := RouterServer.new()
	srv7.start()
	var none := RommDiscArt.fetch(srv7.base_url(), PackedStringArray(), 9, "disc", _dir, launch)
	srv7.stop()
	_eq(none, {}, "fetch/a 404 on the game's record writes nothing")
	var unreachable := RommDiscArt.fetch("http://127.0.0.1:1", PackedStringArray(), 9, "disc", _dir, launch)
	_eq(unreachable, {}, "fetch/a server that is not there writes nothing")
	_eq(RommDiscArt.fetch(srv7.base_url(), PackedStringArray(), 9, "", _dir, launch), {}, "fetch/a kind with no slots asks nothing")
	_ok(not DirAccess.dir_exists_absolute(_dir.path_join("media")), "fetch/and leaves no empty folders behind")
	_clean()


# ---------------------------------------------------------------------------
# case/
# ---------------------------------------------------------------------------

func _test_case() -> void:
	var rom := _dir.path_join("Some Game.cue")
	_eq(RetroGameCase.partial_art_paths(TEST_SYSTEM, rom), {}, "case/no pictures: no partial art")
	_write_slot("box_back", "Some Game", _picture(20, 20, 11))
	_eq(RetroGameCase.partial_art_paths(TEST_SYSTEM, rom), {}, "case/a back alone is no sheet: it needs a front")
	_write_slot("box_front", "Some Game", _picture(20, 28, 12))
	var partial := RetroGameCase.partial_art_paths(TEST_SYSTEM, rom)
	_ok(partial.keys().size() == 2, "case/a front and a back are the partial art", "got %s" % [partial])
	_ok(str(partial.get("front", "")).ends_with("box_front/Some Game.png"), "case/the front is the box_front slot")
	_ok(str(partial.get("back", "")).ends_with("box_back/Some Game.png"), "case/the back is the box_back slot")
	_ok(not partial.has("spine"), "case/a spine nobody gave is not invented")
	_write_slot("box_side", "Some Game", _picture(6, 28, 13))
	_eq(RetroGameCase.partial_art_paths(TEST_SYSTEM, rom).keys().size(), 3, "case/with the side, all three")

	# All three pictures: the sheet joins them (no paper to draw, so this needs no renderer).
	var host := Node.new()
	add_child(host)
	var sheet: Image = await MediaCaseArt.decode(host, "cd", rom, "Some Game", "jewel", "single",
		RetroGameCase.partial_art_paths(TEST_SYSTEM, rom))
	_ok(sheet != null and sheet.get_width() > sheet.get_height() / 2, "case/three given pictures make one sheet", "got %s" % [sheet])
	host.queue_free()
	_clean()


# ---------------------------------------------------------------------------
# cover/ -- a floppy with no label scan wears its cover cut to the label (a game filed before RomM's art came with it)
# ---------------------------------------------------------------------------

func _test_cover() -> void:
	var rom := _dir.path_join("Old Game.dosz")
	_eq(MediaDimensions.cover_for_label(TEST_SYSTEM, rom), "", "cover/no pictures: no cover")
	_write_slot("box", "Old Game", _picture(20, 30, 21))
	_ok(MediaDimensions.cover_for_label(TEST_SYSTEM, rom).ends_with("box/Old Game.png"),
		"cover/the scraper's box is the cover")
	_write_slot("box_front", "Old Game", _picture(24, 32, 22))
	_ok(MediaDimensions.cover_for_label(TEST_SYSTEM, rom).ends_with("box_front/Old Game.png"),
		"cover/the case's front panel comes before the box")

	# A portrait cover is cut to the label's band: the whole width, from near the top.
	var tall := Image.create_empty(100, 200, false, Image.FORMAT_RGB8)
	tall.fill(Color.BLUE)
	tall.fill_rect(Rect2i(0, 0, 100, 4), Color.RED)
	var band := MediaLabelArt.crop_band(tall, 70.0 / 46.0)
	_eq(band.get_width(), 100, "cover/a band keeps the whole width")
	_eq(band.get_height(), roundi(100.0 / (70.0 / 46.0)), "cover/a band is the label's shape")
	_ok(band.get_pixel(50, 0) == Color.BLUE, "cover/a band starts a little under the very top edge",
		"top pixel %s" % band.get_pixel(50, 0))
	var wide := Image.create_empty(300, 100, false, Image.FORMAT_RGB8)
	_eq(MediaLabelArt.crop_band(wide, 70.0 / 46.0).get_height(), 100, "cover/a picture as wide as the label is left whole")

	# What the loader decodes, off the main thread, is the same cut.
	_write_slot("box_front", "tall", tall.save_png_to_buffer())
	var path := _dir.path_join("media/box_front/tall.png")
	var job := {"path": path, "crop_aspect": 105.0 / 31.0}
	MediaLabelArt.decode_into(job)
	var img := job.get("image") as Image
	_ok(img != null and absf(float(img.get_width()) / float(img.get_height()) - 105.0 / 31.0) < 0.15,
		"cover/the loader cuts a 5.25-inch strip", "got %s" % [img.get_size() if img != null else null])
	var whole := {"path": path}
	MediaLabelArt.decode_into(whole)
	_eq((whole["image"] as Image).get_height(), 200, "cover/with no crop_aspect the picture stays whole")
	_clean()


func _write_slot(slot: String, stem: String, bytes: PackedByteArray) -> void:
	var path := RommDiscArt.write_slot(_dir, slot, stem, "png", bytes)
	_ok(not path.is_empty() and FileAccess.file_exists(path), "case/a %s picture is written whole" % slot)


# ---------------------------------------------------------------------------
# A server that answers each path with what a case scripted
# ---------------------------------------------------------------------------

class RouterServer extends RefCounted:
	var port := 0
	## Every request path (query included), in order. Read after stop().
	var hits: Array[String] = []
	var _routes := {}
	var _server := TCPServer.new()
	var _thread := Thread.new()
	var _stop := false

	func add(path: String, body: PackedByteArray, code := 200, type := "image/png") -> void:
		_routes[path] = {"code": code, "type": type, "body": body}

	func add_json(path: String, data: Variant) -> void:
		add(path, JSON.stringify(data).to_utf8_buffer(), 200, "application/json")

	func start() -> bool:
		for p in range(49600, 49680):
			if _server.listen(p, "127.0.0.1") == OK:
				port = p
				break
		if port == 0:
			return false
		_thread.start(_serve)
		return true

	func stop() -> void:
		_stop = true
		if _thread.is_started():
			_thread.wait_to_finish()
		_server.stop()

	func base_url() -> String:
		return "http://127.0.0.1:%d" % port

	func asked(path: String) -> bool:
		for h: String in hits:
			if h.get_slice("?", 0) == path:
				return true
		return false

	func asked_any_containing(text: String) -> bool:
		for h: String in hits:
			if h.contains(text):
				return true
		return false

	func _serve() -> void:
		var peers: Array[Dictionary] = []
		while not _stop:
			if _server.is_connection_available():
				peers.append({"peer": _server.take_connection(), "buf": PackedByteArray()})
			for entry in peers.duplicate():
				var peer := entry["peer"] as StreamPeerTCP
				peer.poll()
				if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
					peers.erase(entry)
					continue
				var n := peer.get_available_bytes()
				if n > 0:
					# A packed array is a value: append to a copy and put it back.
					var more: PackedByteArray = entry["buf"]
					more.append_array(peer.get_data(n)[1])
					entry["buf"] = more
				_answer(entry)
			OS.delay_msec(4)
		for entry in peers:
			(entry["peer"] as StreamPeerTCP).disconnect_from_host()

	func _answer(entry: Dictionary) -> void:
		var buf: PackedByteArray = entry["buf"]
		var text := buf.get_string_from_utf8()
		var end := text.find("\r\n\r\n")
		while end >= 0:
			var request_line := text.substr(0, text.find("\r\n"))
			var path := request_line.get_slice(" ", 1)
			hits.append(path)
			var route: Dictionary = _routes.get(path.get_slice("?", 0), {"code": 404, "type": "text/plain", "body": "nope".to_utf8_buffer()})
			var body: PackedByteArray = route["body"]
			var head := "HTTP/1.1 %d X\r\nContent-Type: %s\r\nContent-Length: %d\r\n\r\n" % [int(route["code"]), str(route["type"]), body.size()]
			var peer := entry["peer"] as StreamPeerTCP
			peer.put_data(head.to_utf8_buffer())
			if body.size() > 0:
				peer.put_data(body)
			var consumed := text.substr(0, end + 4).to_utf8_buffer().size()
			buf = buf.slice(consumed)
			entry["buf"] = buf
			text = buf.get_string_from_utf8()
			end = text.find("\r\n\r\n")
