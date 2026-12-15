## pc_post_tests — the PC's power-on screen (PcPost, PreCoreScreen, RetroSystem._run_pre_core_screen): what it says for a PC with and
## without a hard disk, that it types out and is handed to the sets as the machine's picture, and that switching off cancels the start.
##
##   "$godot" --headless --path RetroXR res://Tests/pc_post_tests.tscn
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 159
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")

var _spawned: Array[Node] = []


func _ready() -> void:
	suite_tag = "pcpost"
	get_tree().create_timer(60.0).timeout.connect(func() -> void:
		push_error("[pcpost] TIMEOUT")
		get_tree().quit(1))
	_group_text()
	await _group_screen()
	_group_menu()
	await _group_machine()
	await _group_sound()
	_group_manual()
	for n in _spawned:
		if is_instance_valid(n):
			n.queue_free()
	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


func _boot(lines: Array[String]) -> String:
	for l in lines:
		if l.begins_with("Hard disk"):
			return l
	return ""


func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame


# ── text/ ─────────────────────────────────────────────────────────────────────

func _group_text() -> void:
	var build := PcPresets.build_of("win9x")
	var no_disk := PcPost.lines(build, [], PcPost.media_name("/roms/win9x/Quake 2 (1997).iso"))
	var with_disk := PcPost.lines(build, [PcPost.disk_label("3F9A12CD", 392167424)], PcPost.media_name(""))
	_eq(no_disk[no_disk.size() - 1], "Hard disk not found, booting Quake 2 (1997) directly", "text/no disk: it boots the media directly")
	_eq(with_disk[with_disk.size() - 1], "Hard disk RETROXR VHD-3F9A12CD (374 MB) found. Booting in normal mode", "text/a disk: found, normal mode, with its details")
	_ok(not " ".join(PackedStringArray(no_disk)).contains("found. Booting in normal mode"), "text/no disk never says normal mode")
	_ok(not " ".join(PackedStringArray(with_disk)).contains("booting"), "text/a disk never says it boots the media directly")
	_ok("Pentium III 500 Processor" in "\n".join(PackedStringArray(no_disk)), "text/it names the processor (%s)" % [no_disk[5]])
	_ok("Memory Test : %dK OK" % (128 * 1024) in "\n".join(PackedStringArray(no_disk)), "text/and the memory the build has")
	_ok("\n".join(PackedStringArray(no_disk)).contains("Detecting Secondary Master ... Drive: CD") or "\n".join(PackedStringArray(no_disk)).contains("CD-ROM"), "text/and its CD-ROM")
	_ok("Detecting Primary Master   ... None" in "\n".join(PackedStringArray(no_disk)), "text/no disk: primary master none")
	_ok("RETROXR VHD-3F9A12CD" in "\n".join(PackedStringArray(with_disk)).split("Detecting Primary Master")[1].split("\n")[0], "text/a disk is the primary master")
	_eq(PcPost.media_name(""), PcPost.NO_MEDIA, "text/no media is said so")
	_eq(PcPost.disk_label("", 0), "RETROXR VHD-NEW", "text/a disk not yet made is new")
	_eq(PcPost.plain("cpu_piii_500"), "Intel Pentium III 500", "text/a part's label loses its kind")
	var bare := PcPost.lines(PcBuild.make(), [], "x")
	_ok(bare[3].begins_with("Unknown motherboard"), "text/an empty case has no board to name")
	_ok((no_disk + with_disk).all(func(l: String) -> bool: return l.length() <= PcPost.COLUMNS), "text/every line fits 80 columns")
	_ok(no_disk.all(func(l: String) -> bool: return not l.to_lower().contains("award") and not l.to_lower().contains("asus")), "text/no vendor's name on the screen")


# ── screen/ ───────────────────────────────────────────────────────────────────

func _group_screen() -> void:
	var screen := PreCoreScreen.new()
	add_child(screen)
	_spawned.append(screen)
	var done: Array = [false]
	screen.finished.connect(func() -> void: done[0] = true)
	var lines: Array[String] = ["one", "two", "three"]
	screen.start(lines, 0.05, 0.1)
	_ok(screen.texture() != null, "screen/it has a picture to hand over")
	var logo := screen.logo_rect()
	_ok(logo.size.x > 0.0 and is_equal_approx(logo.end.x, float(PreCoreScreen.SIZE.x) - PreCoreScreen.LOGO_MARGIN) and is_equal_approx(logo.position.y, float(PreCoreScreen.TOP_MARGIN)),
		"screen/the logo is in the top right corner: %s" % logo)
	_ok(logo.end.y < float(PreCoreScreen.SIZE.y) / 2.0 and logo.position.x > float(PreCoreScreen.SIZE.x) * 0.7, "screen/and it is small, clear of the text")
	_eq(screen.lines_shown(), 0, "screen/nothing is typed yet")
	screen._process(0.06)
	_eq(screen.lines_shown(), 2, "screen/lines come one every step")
	_ok(not screen.is_done(), "screen/and it is not done early")
	screen._process(0.2)
	_eq(screen.lines_shown(), 3, "screen/every line appears")
	screen._process(0.3)
	_ok(screen.is_done() and bool(done[0]), "screen/then it holds and finishes")
	_eq(screen.shown_lines(), lines, "screen/what it showed is what it was given")
	var quick := PreCoreScreen.new()
	add_child(quick)
	_spawned.append(quick)
	quick.start(lines, 5.0, 5.0)
	quick.finish_now()
	_ok(quick.is_done() and quick.lines_shown() == 3, "screen/finish_now completes it")
	quick.finish_now()
	_ok(quick.is_done(), "screen/and twice does no harm")
	# A long line is wrapped onto the next row, never drawn off the edge.
	var long_text := "Boot error: no operating system on the hard disk and no media inserted."
	var rows := PreCoreScreen.wrap_line(long_text)
	_ok(rows.size() >= 2 and rows.all(func(r: String) -> bool: return r.length() <= PreCoreScreen.COLUMNS), "screen/a long line is wrapped to the columns: %s" % str(rows))
	_eq(" ".join(PackedStringArray(rows)), long_text, "screen/and wrapping loses no word")
	_eq(PreCoreScreen.wrap_line(""), [""] as Array[String], "screen/an empty line stays one row")
	_eq(PreCoreScreen.wrap_line("x".repeat(70)).size(), 2, "screen/a word longer than a row is cut")
	# A negative hold never ends by itself: only the machine switching off ends it.
	var forever := PreCoreScreen.new()
	add_child(forever)
	_spawned.append(forever)
	forever.start(lines, 0.01, -1.0)
	forever._process(100.0)
	_ok(not forever.is_done() and forever.lines_shown() == 3, "screen/a negative hold never finishes by itself")
	forever.finish_now()
	_ok(forever.is_done(), "screen/and switching off ends it")
	_eq(PcPost.copyright_line(2031), "Copyright 1984 - 2031, RetroXR", "screen/the copyright runs to the year")


# ── menu/ ─────────────────────────────────────────────────────────────────────

func _menu_screen(items: Array[String], default_index: int) -> PreCoreScreen:
	var screen := PreCoreScreen.new()
	add_child(screen)
	_spawned.append(screen)
	var lines: Array[String] = ["POST one", "POST two"]
	screen.start(lines, 0.05, 0.1)
	var intro: Array[String] = ["You have both a .dosz game inserted and an OS Disk"]
	screen.start_menu(intro, items, default_index)
	return screen


func _group_menu() -> void:
	var items: Array[String] = ["Start .dosz game", "Start computer normally"]
	var screen := _menu_screen(items, 1)
	screen._process(0.06)
	_ok(not screen.menu_open() and not screen.menu_key(49), "menu/it does not come up while the POST is typed, and a key is not taken yet")
	screen._process(0.5)
	_ok(screen.menu_open() and not screen.is_done(), "menu/after the POST it comes up and waits")
	var rows := screen.menu_rows()
	_eq(rows[0], "RetroXR Startup Menu", "menu/it is titled")
	_ok(rows[1].begins_with("====="), "menu/ruled")
	_ok(rows.has("You have both a .dosz game inserted and an OS Disk") and rows.has("What do you want to do?"), "menu/it says what it found and asks")
	_ok(rows.has("   1. Start .dosz game") and rows.has("   2. Start computer normally"), "menu/items are numbered")
	_ok(rows.has("Enter a choice: 2"), "menu/the default is marked: the computer")
	_eq(rows[screen.menu_first_item_row()], "   1. Start .dosz game", "menu/the first item row is found")
	_eq(screen.menu_seconds_left(), 30, "menu/it waits 30 seconds")
	screen._process(1.5)
	_eq(screen.menu_seconds_left(), 29, "menu/and counts down")
	screen.menu_key(273)
	_eq(screen.menu_selected(), 0, "menu/Up moves to the game")
	screen.menu_key(273)
	_eq(screen.menu_selected(), 1, "menu/and wraps round")
	screen.menu_key(274)
	_eq(screen.menu_selected(), 0, "menu/Down wraps round the other way")
	_ok(not screen.menu_key(65), "menu/a letter is not taken")
	_ok(screen.menu_key(13) and screen.is_done() and screen.choice() == 0, "menu/Enter takes the marked one")
	var by_number := _menu_screen(items, 1)
	by_number._process(5.0)
	by_number.menu_key(49)
	_eq(by_number.choice(), 0, "menu/a number takes its item at once")
	var keypad := _menu_screen(items, 0)
	keypad._process(5.0)
	keypad.menu_key(258)
	_eq(keypad.choice(), 1, "menu/the keypad's numbers too")
	var late := _menu_screen(items, 1)
	late._process(5.0)
	late.menu_key(51)
	_ok(not late.is_done(), "menu/a number past the last item is nothing")
	late._process(29.0)
	_ok(not late.is_done(), "menu/29 seconds are not 30")
	late._process(1.5)
	_ok(late.is_done() and late.choice() == 1, "menu/30 seconds with no answer take the default")
	var off := _menu_screen(items, 1)
	off._process(5.0)
	off.finish_now()
	_ok(off.is_done() and off.choice() == -1, "menu/switching off answers nothing")
	var many: Array[String] = []
	for i in 12:
		many.append("Game %d" % i)
	var capped := _menu_screen(many, 11)
	capped._process(5.0)
	_eq(capped.menu_rows().filter(func(r: String) -> bool: return r.begins_with("   ")).size(), PreCoreScreen.MENU_MAX_ITEMS, "menu/at most nine are listed: they are picked by number")
	_ok(capped.menu_rows().size() * PreCoreScreen.LINE_HEIGHT + PreCoreScreen.TOP_MARGIN <= PreCoreScreen.SIZE.y, "menu/and the page fits the screen")
	var plain := PreCoreScreen.new()
	add_child(plain)
	_spawned.append(plain)
	var plain_lines: Array[String] = ["a"]
	plain.start(plain_lines, 0.05, 0.1)
	plain._process(5.0)
	_ok(plain.is_done() and not plain.menu_open() and plain.choice() == -1, "menu/a screen with no question just ends")


# ── machine/ ──────────────────────────────────────────────────────────────────

func _pc(preset: String) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = "dos"
	sys.model_id = "pc_modular"
	sys.set_meta(RetroSystemModelPCModular.PRESET_META, preset)
	sys.position = Vector3(_spawned.size() * 2.0, 1, 0)
	sys.freeze = true
	add_child(sys)
	_spawned.append(sys)
	await _wait(40)
	return sys


func _group_machine() -> void:
	var sys := await _pc("dos")
	var model := sys.get_model() as RetroSystemModelPCModular
	model.panel_zone().drop_object()
	await _wait(3)
	var lines := model.pre_core_lines("/roms/dos/Doom.zip")
	_eq(_boot(lines), "Hard disk not found, booting Doom directly", "machine/a consolized PC boots its media directly (%s)" % [_boot(lines)])
	_ok(sys.get_video_texture() == null, "machine/with no screen up there is no picture before the core")
	sys.rom_path = "/roms/dos/Doom.zip"
	var ran: Array = [null]
	var runner := func() -> void:
		ran[0] = await sys._run_pre_core_screen()
	runner.call()
	await _wait(2)
	_ok(sys._post_running, "machine/the screen is up while the start waits")
	_ok(sys.get_video_texture() != null, "machine/and the sets are handed its picture")
	_ok(sys._pre_core != null and sys._pre_core.lines_shown() >= 1, "machine/it is typing")
	sys.power_off()
	await _wait(3)
	_eq(ran[0], false, "machine/switching off during it drops the start")
	_ok(not sys._post_running and sys._pre_core == null, "machine/and the screen is gone")
	_ok(not sys.is_powered_on, "machine/nothing is running")
	var plain := await _pc("bare")
	_ok((plain.get_model() as RetroSystemModelPCModular).pre_core_lines("").size() > 0, "machine/an empty case still has words")
	var again := await _pc("dos_pc")
	var disk_lines := (again.get_model() as RetroSystemModelPCModular).pre_core_lines("/roms/win9x/Win98 Setup.iso")
	_ok(String(_boot(disk_lines)).ends_with("no operating system on it. Booting Win98 Setup directly"), "machine/a PC with a blank disk seated boots the media (%s)" % [_boot(disk_lines)])
	_ok(String(_boot(disk_lines)).begins_with("Hard disk RETROXR VHD-"), "machine/and names the disk")


# ── sound/ ────────────────────────────────────────────────────────────────────

func _group_sound() -> void:
	for sound: StringName in PcSfxBank.names():
		var data := PcSfxBank.samples(sound)
		var peak := 0.0
		for v in data:
			peak = maxf(peak, absf(v))
		_ok(data.size() > 0 and peak > 0.05 and peak <= 1.0, "sound/%s is audible and does not clip (%d samples, peak %.2f)" % [sound, data.size(), peak])
	_ok(PcSfxBank.seconds(PcSfxBank.SPACE) > PcSfxBank.seconds(PcSfxBank.KEY), "sound/the space bar is longer than a key")
	_ok(PcSfxBank.seconds(PcSfxBank.TRAY) > 0.8, "sound/the CD tray's sound lasts the slide")
	_ok(PcSfxBank.samples(PcSfxBank.SPACE) != PcSfxBank.samples(PcSfxBank.KEY), "sound/and not the same sound")
	_ok(PcSfxBank.seconds(PcSfxBank.MOUSE_DOWN) != PcSfxBank.seconds(PcSfxBank.MOUSE_UP) or PcSfxBank.samples(PcSfxBank.MOUSE_DOWN) != PcSfxBank.samples(PcSfxBank.MOUSE_UP), "sound/a mouse button down is not the same as up")
	var fan := PcSfxBank.stream(PcSfxBank.FAN)
	_ok(fan != null and ((fan is AudioStreamWAV and (fan as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD)
			or (fan is AudioStreamOggVorbis and (fan as AudioStreamOggVorbis).loop)), "sound/the fan loops")
	# The recordings in res://Audio/pc/ are what plays; each one is a short, sensible clip.
	for sound: StringName in [PcSfxBank.BEEP, PcSfxBank.FLOPPY, PcSfxBank.KEY, PcSfxBank.SPACE, PcSfxBank.MOUSE_DOWN, PcSfxBank.MOUSE_UP]:
		var rec := PcSfxBank.stream(sound)
		_ok(rec != null and rec.get_length() > 0.05 and rec.get_length() < 2.0, "sound/%s is the recording, a short clip (%.2f s)" % [sound, rec.get_length() if rec != null else -1.0])
		_ok(not (rec is AudioStreamWAV and (rec as AudioStreamWAV).mix_rate == PcSfxBank.MIX_RATE), "sound/and %s is not the synthesised one" % sound)
	_ok(PcSfxBank.stream(PcSfxBank.FAN).get_length() > 5.0, "sound/the fan recording is a long loop (%.1f s)" % PcSfxBank.stream(PcSfxBank.FAN).get_length())
	var fan_data := PcSfxBank.samples(PcSfxBank.FAN)
	_ok(absf(fan_data[0] - fan_data[fan_data.size() - 1]) < 0.15, "sound/and its ends meet (no seam: %.3f)" % absf(fan_data[0] - fan_data[fan_data.size() - 1]))
	var fan_peak := 0.0
	for v in fan_data:
		fan_peak = maxf(fan_peak, absf(v))
	_ok(fan_peak < 0.5, "sound/the fan is quiet (%.2f)" % fan_peak)
	_eq(RetroSystemModelPCModular.media_sound_of("/r/Win98.iso"), "cd", "sound/a disc image is read by the CD-ROM")
	_eq(RetroSystemModelPCModular.media_sound_of("/r/Disk 1.img"), "floppy", "sound/a floppy image by the floppy drive")
	_eq(RetroSystemModelPCModular.media_sound_of("/r/Doom.zip"), "", "sound/a game archive is nobody's drive")
	var pc := await _pc("dos")
	var model := pc.get_model() as RetroSystemModelPCModular
	model.pre_core_started("")
	_eq(_playing(PcSfx.of(model)), 1, "sound/POST starts with one beep")
	_ok(model._post_seek != null, "sound/an empty floppy drive calibrates after the beep")
	model.drive_read(&"hdd")
	model.drive_read(&"hdd")
	_eq(_playing(PcSfx.of(model)), 2, "sound/consecutive reads share one burst")
	for kind: StringName in [&"cd", &"floppy", &"hdd"]:
		model.drive_read(kind)
		var voice := PcSfx.of(model)._drives[kind] as PcSfx.DriveVoice
		var wav := voice.stream as AudioStreamWAV
		_ok(wav.loop_mode == AudioStreamWAV.LOOP_FORWARD and wav.loop_begin > 0 and wav.loop_end > wav.loop_begin, "read/%s attack then loop" % kind)
		_ok(voice.lamp != null and voice.lit, "read/%s has its own lamp" % kind)
		voice._process(0.09)
		_ok(not voice.lit, "read/%s blinks" % kind)
		voice._process(0.5)
		_ok(voice.tail.playing and not voice.lit, "read/%s release" % kind)
		model.drive_read(kind)
		_ok(voice.playing and voice.lit, "read/%s restarts during release" % kind)
	_ok(PcSfx.of(model).fan_running(), "sound/the fan runs from the moment the machine is switched on")
	model.on_power_off()
	_eq(_playing(PcSfx.of(model)), 1, "read/power off stops all drive voices")
	_eq(model._post_seek, null, "sound/power off cancels the pending seek")
	_ok(not PcSfx.of(model).fan_running(), "sound/and stops when it is off")
	model._seek_floppy()
	var seek := PcSfx.of(model)._drives[&"floppy"] as PcSfx.DriveVoice
	var lens := seek.lamp.material_override as StandardMaterial3D
	_ok(lens.emission_enabled and seek.stream == PcSfxBank.stream(PcSfxBank.FLOPPY), "POST/floppy lamp lights with the calibration sound")
	seek._process(0.09)
	_ok(not lens.emission_enabled, "POST/floppy lamp blinks off")
	seek._process(0.09)
	_ok(lens.emission_enabled, "POST/floppy lamp blinks back on")
	await get_tree().create_timer(seek.stream.get_length() + 0.25).timeout
	_ok(not lens.emission_enabled and not seek.playing and not seek.tail.playing, "POST/calibration ends dark without a read outro")
	var kb := (load("res://Scenes/Objects/peripherals/retro_keyboard.tscn") as PackedScene).instantiate() as RetroKeyboard
	add_child(kb)
	_spawned.append(kb)
	await _wait(3)
	_eq(_playing(PcSfx.of(kb)), 0, "sound/a keyboard is silent at rest")
	kb._set_key(0, true)
	_eq(_playing(PcSfx.of(kb)), 1, "sound/a key going down is heard once")
	kb._set_key(0, true)
	_eq(_playing(PcSfx.of(kb)), 1, "sound/the same key held down is not heard again")
	kb._set_key(0, false)
	_eq(_playing(PcSfx.of(kb)), 1, "sound/and letting go is silent")
	var mouse := (load("res://Scenes/Objects/peripherals/retro_mouse.tscn") as PackedScene).instantiate() as RetroMouse
	add_child(mouse)
	_spawned.append(mouse)
	await _wait(3)
	_eq(_playing(PcSfx.of(mouse)), 0, "sound/a mouse is silent at rest")
	mouse._animate_buttons(MOUSE_BUTTON_MASK_LEFT)
	_eq(_playing(PcSfx.of(mouse)), 1, "sound/a button going down clicks")
	mouse._animate_buttons(MOUSE_BUTTON_MASK_LEFT)
	_eq(_playing(PcSfx.of(mouse)), 1, "sound/held, it does not click again")
	mouse._animate_buttons(0)
	_eq(_playing(PcSfx.of(mouse)), 2, "sound/and letting go clicks softly")


func _playing(sfx: PcSfx) -> int:
	var n := 0
	for p in sfx.get_children():
		if p is AudioStreamPlayer3D and (p as AudioStreamPlayer3D).playing and p.name != "Fan":
			n += 1
	return n


# ── manual/ ───────────────────────────────────────────────────────────────────

func _group_manual() -> void:
	var bytes := PcManual.build()
	_ok(bytes.size() > 3000 and bytes.slice(0, 8).get_string_from_ascii().begins_with("%PDF-1.4"), "manual/it is a PDF (%d bytes)" % bytes.size())
	_ok(bytes.slice(bytes.size() - 8).get_string_from_ascii().contains("%%EOF"), "manual/and it ends as one does")
	_eq(PcManual.build(), bytes, "manual/written twice it is the same file")
	var text := PcManual.text_of_blocks()
	for must: String in ["ScummVM", "monkey.scummvm", "motherboard", "hard disk", "direct emulation", "spare bay", "BIOS", "Hard disk not found, booting", "found. Booting in normal mode", "second hard disk"]:
		_ok(text.contains(must), "manual/it says '%s'" % must)
	_ok(text.to_lower().contains("without a hard disk") and text.to_lower().contains("with a hard disk"), "manual/it explains both ways to run")
	_ok(text.contains("NOT a disk") and text.contains(".dosz") and text.contains("Windows cannot read it"), "manual/it says a .dosz archive is not read by Windows")
	_ok(text.contains(".flp") and text.contains("To play a .dosz"), "manual/and what the floppy drive takes and how to play an archive")
	_ok(text.contains("Startup Menu") and text.contains("30 seconds"), "manual/and the startup menu a .dosz meets on a PC with Windows")
	_ok(text.to_lower().contains("spawned pcs come with a hard disk") and text.to_lower().contains("take the disk out"), "manual/and that PCs are spawned with a disk, which comes out")
	var ascii := true
	for i in text.length():
		if text.unicode_at(i) > 126:
			ascii = false
	_ok(ascii, "manual/its text is plain ASCII")
	var tok := SpawnCatalog.parse_token(PcManual.TOKEN)
	_eq(tok.get("kind"), SpawnCatalog.TokenKind.PC_MANUAL, "manual/the spawn token is the manual")
	var card_has := SpawnCatalog.items_for("dos").any(func(it: Dictionary) -> bool: return str(it.get("spawn", "")) == PcManual.TOKEN)
	_ok(card_has, "manual/the PC's card offers it")
	var path := PcManual.ensure_file()
	_ok(not path.is_empty() and FileAccess.file_exists(path), "manual/it is written where the menu opens it (%s)" % path)
	if ClassDB.class_exists("PDFRenderer") and not path.is_empty():
		var r: Object = ClassDB.instantiate("PDFRenderer")
		_ok(bool(r.call("open", ProjectSettings.globalize_path(path))), "manual/the book's own renderer opens it")
		_eq(int(r.call("get_page_count")), PcManual.pages().size(), "manual/with every page")
		var size: Vector2 = r.call("get_page_size", 0)
		_ok(size.x > 100.0 and size.y > size.x, "manual/a portrait page (%s)" % size)
		r.call("close")
	else:
		_ok(true, "manual/(no PDF renderer in this build: not opened)")
		_ok(true, "manual/(no PDF renderer in this build: pages not counted)")
		_ok(true, "manual/(no PDF renderer in this build: page shape not read)")
