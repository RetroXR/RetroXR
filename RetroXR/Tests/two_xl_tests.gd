## 2-XL self-tests — the talking robot (docs/dev/2-xl.md).
##
## What a 2-XL cassette is (TwoXlCassette, the twixel core's rules restated), which media the Tiger
## takes, the door (EJECT springs it open past 45 degrees, a press shuts it, a tape lies in it), a
## music cassette played behind a shut door and stopped by EJECT, and the spawn / save wiring. With the
## twixel core installed (a local build in the cores folder, never shipped) and a real cassette in the
## 2-xl ROM folder, the core group also runs one: PLAY lights the eyes, EJECT stops it.
##
##     "$godot" --headless --path RetroXR res://Tests/two_xl_tests.tscn
##     "$godot" --headless --path RetroXR res://Tests/two_xl_tests.tscn -- --only=door
##
## Exits 0 when everything passes, 1 otherwise. Fixture zips go under user://two_xl_tests and are removed.
extends "res://Tests/test_suite.gd"

const ROBOT := preload("res://Scenes/Objects/two_xl/two_xl_tiger.tscn")
const TAPE := preload("res://Scenes/Objects/media/audio_cassette.tscn")
const CART := preload("res://Scenes/Objects/media/cartridge.tscn")
const DIR := "user://two_xl_tests"

var _only := ""


func _ready() -> void:
	suite_tag = "two-xl"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			_only = arg.substr(7)
	get_tree().create_timer(90.0).timeout.connect(func() -> void:
		print("[two-xl] TIMEOUT")
		_clear()
		get_tree().quit(1))
	_clear()
	DirAccess.make_dir_recursive_absolute(DIR)
	if _wants("format"):
		_test_track_names()
		_test_zips()
	if _wants("catalog"):
		_test_catalog()
	if _wants("door"):
		await _test_door()
	if _wants("music"):
		await _test_music_tape()
	if _wants("core"):
		await _test_core()
	_clear()
	_finish()


func _wants(group: String) -> bool:
	return _only.is_empty() or _only == group


func _clear() -> void:
	var abs_dir := ProjectSettings.globalize_path(DIR)
	if not DirAccess.dir_exists_absolute(abs_dir):
		return
	for f in DirAccess.get_files_at(abs_dir):
		DirAccess.remove_absolute(abs_dir.path_join(f))
	DirAccess.remove_absolute(abs_dir)


## A zip at DIR/<name> holding `entries` (path -> text).
func _zip(zip_name: String, entries: Dictionary) -> String:
	var path := ProjectSettings.globalize_path(DIR.path_join(zip_name))
	var z := ZIPPacker.new()
	z.open(path)
	for e: String in entries:
		z.start_file(e)
		z.write_file(str(entries[e]).to_utf8_buffer())
		z.close_file()
	z.close()
	return path


func _test_track_names() -> void:
	_eq(TwoXlCassette.track_number("Track1.mp3"), 1, "Track1.mp3 is track 1")
	_eq(TwoXlCassette.track_number("side a - track 04.MP3"), 4, "a separator, a 0 and any case")
	_eq(TwoXlCassette.track_number("Track_3.mp3"), 3, "an underscore separator")
	_eq(TwoXlCassette.track_number("Track5.mp3"), 0, "Track5 is no track of a cassette")
	_eq(TwoXlCassette.track_number("Soundtrack1.mp3"), 0, "'track' inside a word is not the word")
	_eq(TwoXlCassette.track_number("intro.mp3"), 0, "a name with no track number")
	_eq(TwoXlCassette.cover_rank("FRONT.JPG"), 1, "front.jpg first, any case")
	_eq(TwoXlCassette.cover_rank("buttonoverlay.png"), 0, "buttonoverlay is never the cover")
	_eq(TwoXlCassette.cover_rank("art.png"), TwoXlCassette.COVER_RANK_OTHER, "any other picture after front.*")


func _test_zips() -> void:
	var four := TwoXlCassette.inspect(_zip("four.zip", {"Cassette/Track1.mp3": "a", "Cassette/Track2.mp3": "b",
		"Cassette/Track3.mp3": "c", "Cassette/Track4.mp3": "d", "Cassette/front.jpg": "j", "Cassette/art.png": "p",
		"Cassette/metadata.json": "{\"title\": \"T\", \"model\": \"old\"}", "__MACOSX/Cassette/._Track1.mp3": "x"}))
	_ok(bool(four["ok"]), "four tracks in one folder load", str(four["error"]))
	_eq(four["root"], "Cassette/", "the cassette is the folder holding them")
	_eq((four["tracks"] as Array).map(func(t: String) -> String: return t.get_file()),
		["Track1.mp3", "Track2.mp3", "Track3.mp3", "Track4.mp3"], "tracks in order, __MACOSX skipped")
	_eq(str(four["cover"]).get_file(), "front.jpg", "front.jpg is the cover over another picture")
	_eq(TwoXlCassette.model_of(four), "old", "metadata.json's model is read")
	_test_label_photo()
	var unnamed := TwoXlCassette.inspect(_zip("unnamed.zip", {"b.mp3": "", "a.mp3": "", "D.mp3": "", "c.mp3": ""}))
	_eq((unnamed["tracks"] as Array), ["a.mp3", "b.mp3", "c.mp3", "D.mp3"], "four unnamed MP3s in name order, any case")
	_eq(str(unnamed["cover"]), "", "no cover: none (the label is optional)")
	var three := TwoXlCassette.inspect(_zip("three.zip", {"Track1.mp3": "", "Track2.mp3": "", "Track3.mp3": ""}))
	_ok(not bool(three["ok"]) and str(three["error"]).contains("expected 4"), "three tracks are refused",
		str(three["error"]))
	# The core takes Track1-4 out of more: the count of files says nothing about a cassette.
	var eight := {}
	for i in 8:
		eight["Track%d.mp3" % (i + 1)] = ""
	var e8 := TwoXlCassette.inspect(_zip("eight.zip", eight))
	_ok(bool(e8["ok"]) and (e8["tracks"] as Array).size() == 4, "eight files named Track1-8 load as Track1-4")
	var none := TwoXlCassette.inspect(_zip("none.zip", {"readme.txt": "hi"}))
	_ok(not bool(none["ok"]) and str(none["error"]).contains("no MP3"), "a zip with no MP3 is refused")
	var two := TwoXlCassette.inspect(_zip("two.zip", {"A/Track1.mp3": "", "A/Track2.mp3": "", "A/Track3.mp3": "",
		"A/Track4.mp3": "", "B/Track1.mp3": "", "B/Track2.mp3": "", "B/Track3.mp3": "", "B/Track4.mp3": ""}))
	_ok(not bool(two["ok"]) and str(two["error"]).contains("one cassette per zip"), "two cassettes in one zip are refused")
	var bad_meta := TwoXlCassette.inspect(_zip("badmeta.zip", {"Track1.mp3": "", "Track2.mp3": "", "Track3.mp3": "",
		"Track4.mp3": "", "metadata.json": "{not json"}))
	_ok(bool(bad_meta["ok"]) and not bool(bad_meta["meta_ok"]), "a broken metadata.json does not stop a cassette")
	var junk_path := ProjectSettings.globalize_path(DIR.path_join("junk.zip"))
	var f := FileAccess.open(junk_path, FileAccess.WRITE)
	f.store_string("PK this is not a zip")
	f.close()
	_ok(not bool(TwoXlCassette.inspect(junk_path)["ok"]), "a damaged zip is refused")
	_ok(not bool(TwoXlCassette.inspect(DIR.path_join("missing.zip"))["ok"]), "a missing file is refused")
	# The player's own cassettes, when the 2-xl folder has any.
	var real := _real_cassette()
	if not real.is_empty():
		var info := TwoXlCassette.inspect(real)
		_ok(bool(info["ok"]), "a real cassette (%s) loads" % real.get_file(), str(info["error"]))
		var label_path := TwoXlCassette.cover_file(real)
		var label := Image.load_from_file(label_path) if not label_path.is_empty() else null
		_ok(label != null and label.get_width() > label.get_height() * 1.8,
			"its cover photo is made a wide label", "%s %s" % [label_path, label.get_size() if label else Vector2i.ZERO])


## A photo of a whole cassette standing on its side (the player's covers: head edge at the left, a dark band) is
## turned to lie head edge down and cut to the label's place; any other picture stays as it is.
func _test_label_photo() -> void:
	var photo := Image.create(337, 540, false, Image.FORMAT_RGB8)
	photo.fill(Color(0.9, 0.85, 0.6))                                       # the label's paper
	photo.fill_rect(Rect2i(0, 0, 60, 540), Color(0.08, 0.08, 0.08))         # the head edge's band, at the left
	photo.fill_rect(Rect2i(300, 250, 37, 40), Color(1, 0, 0))               # a mark by the far (top) edge
	var label := TwoXlCassette.label_from_photo(photo)
	_ok(label != photo, "a cassette photo is made a label")
	var want := float(TwoXlCassette.LABEL_MM.size.x) / TwoXlCassette.LABEL_MM.size.y
	_ok(absf(float(label.get_width()) / label.get_height() - want) < 0.15, "the label is the label's shape",
		"%dx%d" % [label.get_width(), label.get_height()])
	_ok(label.get_pixel(label.get_width() / 2, 2).r > 0.9 and label.get_pixel(label.get_width() / 2, 2).g < 0.2,
		"the far edge is at the top: the head edge at the bottom", str(label.get_pixel(label.get_width() / 2, 2)))
	var square := Image.create(300, 300, false, Image.FORMAT_RGB8)
	_ok(TwoXlCassette.label_from_photo(square) == square, "a square picture is used as it is")
	var plain := Image.create(540, 337, false, Image.FORMAT_RGB8)
	plain.fill(Color(0.5, 0.5, 0.5))
	_ok(TwoXlCassette.label_from_photo(plain) == plain, "a lying picture with no head band is used as it is")
	var standing := Image.create(337, 540, false, Image.FORMAT_RGB8)
	standing.fill(Color(0.5, 0.5, 0.5))
	standing.fill_rect(Rect2i(300, 250, 37, 40), Color(1, 0, 0))
	var taken := TwoXlCassette.label_from_photo(standing)
	_ok(taken != standing and taken.get_pixel(taken.get_width() / 2, 2).r > 0.9,
		"a standing photo with no band is taken head edge at the left")


func _real_cassette() -> String:
	for dir in RomLibrary.rom_dirs_for_system(TwoXlCassette.SYSTEMID):
		if not DirAccess.dir_exists_absolute(dir):
			continue
		var files := DirAccess.get_files_at(dir)
		files.sort()
		for file in files:
			if file.get_extension().to_lower() == "zip" and bool(TwoXlCassette.inspect(dir.path_join(file))["ok"]):
				return dir.path_join(file)
	return ""


func _test_catalog() -> void:
	_eq(MediaForm.kind_for(TwoXlCassette.SYSTEMID, "/x/World Of 2-XL.zip"), MediaForm.KIND_TAPE,
		"a 2-xl ROM is a tape")
	var rows := SpawnCatalog.items_for(TwoXlCassette.SYSTEMID)
	_ok(rows.size() == 1 and str((rows[0] as Dictionary).get("spawn")) == "two_xl_tiger",
		"the 2-XL card offers the Tiger and nothing else", str(rows))
	_ok(SpawnCatalog.ELECTRONICS.any(func(r: Array) -> bool: return r[1] == "two_xl_tiger"),
		"the Tiger is on the Electronics tab")
	_eq(ScenePersistence.PLAIN_SCENES.get("two_xl_tiger"), ScenePersistence.TWO_XL_TIGER_SCENE,
		"a saved two_xl_tiger comes back as the Tiger")
	_eq(TwoXlCassette.accepts("tiger", TwoXlCassette.FORMAT_FOUR_TRACK), true, "the Tiger takes 2-XL cassettes")
	_eq(TwoXlCassette.accepts("tiger", TwoXlCassette.FORMAT_COMMON), true, "the Tiger takes music cassettes")
	_eq(TwoXlCassette.accepts("tiger", TwoXlCassette.FORMAT_INVALID), false, "the Tiger refuses a broken 2-XL zip")
	_eq(TwoXlCassette.accepts("mego", TwoXlCassette.FORMAT_FOUR_TRACK), false, "no Mego robot is built")


func _robot() -> TwoXlRobot:
	var r := ROBOT.instantiate() as TwoXlRobot
	add_child(r)
	r.global_position = Vector3(0, 0, -1)
	r.freeze = true
	return r


func _run_door(r: TwoXlRobot, seconds: float) -> float:
	var peak := 0.0
	var t := 0.0
	while t < seconds:
		r.step_door(1.0 / 60.0)
		peak = maxf(peak, r.door_angle)
		t += 1.0 / 60.0
	return peak


func _test_door() -> void:
	var r := _robot()
	await get_tree().process_frame
	_eq(r.door, TwoXlRobot.Door.SHUT, "the door starts shut")
	_ok(not r._media_slot.enabled, "a shut door takes no tape")
	_eq(r.get_node("Model/DoorHinge").get_child_count() > 0, true, "the door hangs on its hinge")
	(r.get_node("EjectButton") as VRButton).button_pressed.emit()
	_eq(r.door, TwoXlRobot.Door.OPENING, "EJECT lets the door go")
	var peak := _run_door(r, 2.0)
	_eq(r.door, TwoXlRobot.Door.OPEN, "the door settles open")
	_ok(r.door_angle > 45.0, "it opens past 45 degrees", "%.1f" % r.door_angle)
	_ok(peak > r.door_angle + 0.5, "the spring throws it past its rest and it comes back", "peak %.1f" % peak)
	var hinge := r.get_node("Model/DoorHinge") as Node3D
	var top := hinge.global_transform * Vector3(0, 0.09, 0)
	_ok(top.z > hinge.global_position.z + 0.05 and top.y < hinge.global_position.y + 0.06,
		"it swings out and down about its bottom edge", str(top - hinge.global_position))
	_ok(r._media_slot.enabled, "the open, empty door takes a tape")
	# What the door takes.
	var music := TAPE.instantiate() as AudioCassette
	add_child(music)
	var nes := CART.instantiate() as RetroCartridge
	nes.systemid = "nes"
	add_child(nes)
	var broken := CART.instantiate() as RetroCartridge
	broken.systemid = TwoXlCassette.SYSTEMID
	broken.rom_path = ProjectSettings.globalize_path(DIR.path_join("three.zip"))
	_zip("three.zip", {"Track1.mp3": "", "Track2.mp3": "", "Track3.mp3": ""})
	add_child(broken)
	await get_tree().process_frame
	_ok(r._accepts(music), "the door takes a music cassette")
	_ok(not r._accepts(nes), "the door refuses a NES cartridge")
	_ok(not r._accepts(broken), "the door refuses a 2-XL zip the core would refuse")
	_ok(broken.is_in_group(CompactCassette.GROUP) and broken.tape_shell() != null,
		"a 2-xl ROM wears the compact cassette")
	_ok(broken.tape_shell().hub_color.is_equal_approx(TwoXlCassette.HUB_COLOR), "with black hubs")
	# A tape let go over the open door lies in it, still in reach.
	r._slot.call("_accept", music, false)
	await get_tree().process_frame
	_ok(r._slot.get_media() == music and music.get_parent().get_parent() == r._media_slot, "it lies in the door")
	_eq(r.door, TwoXlRobot.Door.OPEN, "the door stays open over it")
	_ok(music.transform.basis.is_equal_approx(TwoXlTigerModel.SEAT_BASIS), "it lies head edge up, its label upright",
		str(music.transform.basis))
	_ok(music.enabled, "a hand can still take it")
	_ok(not r.is_playing, "nothing plays behind an open door")
	r.door_button().button_pressed.emit()
	_eq(r.door, TwoXlRobot.Door.CLOSING, "a press on the door pushes it shut")
	_run_door(r, 1.0)
	_eq(r.door, TwoXlRobot.Door.SHUT, "the door is shut")
	_ok(not music.enabled, "the tape is out of reach behind it")
	(r.get_node("EjectButton") as VRButton).button_pressed.emit()
	_run_door(r, 2.0)
	_ok(r._slot.is_parked() and music.enabled, "EJECT opens it with the tape in it, to take")
	r._slot.call("_on_media_taken", music)
	await get_tree().process_frame
	_ok(not r._slot.has_media() and r._media_slot.enabled, "the tape taken, the empty door takes another")
	r.door_button().button_pressed.emit()
	_run_door(r, 1.0)
	_eq(r.door, TwoXlRobot.Door.SHUT, "the empty door shuts again")
	_eq(r.deck_save_type(), "two_xl_tiger", "it saves as two_xl_tiger")
	await _test_reach(r)
	r.queue_free()
	music.queue_free()
	nes.queue_free()
	broken.queue_free()
	await get_tree().process_frame


## Every control stands out of the body's boxes: a pointer meets the shell first and a control behind it only within
## InteractionResolver.ENCLOSURE_DEPTH, so a key inside one is out of reach (the chest keys were, inside one box).
func _test_reach(r: TwoXlRobot) -> void:
	var boxes: Array[AABB] = r.body_boxes()
	_ok(boxes.size() > 1 and (r.get_node("PointerArea") as Node).get_child_count() == boxes.size(),
		"the pointer meets one box per block of the body", "%d boxes" % boxes.size())
	var controls: Array[Node3D] = []
	for key: String in ["StopButton", "EjectButton", "RewindButton", "PlayButton", "Answer1", "Answer2", "Answer3",
			"Answer4"]:
		controls.append(r.get_node(key) as Node3D)
	controls.append(r.door_button())
	controls.append(r.get_node("PhonesOut") as Node3D)
	for c in controls:
		var at := r.global_transform.affine_inverse() * c.global_position
		var inside: Array[AABB] = boxes.filter(func(b: AABB) -> bool: return b.grow(-0.0005).has_point(at))
		_ok(inside.is_empty(), "%s stands out of the body's boxes" % c.name, "at %s" % at)
	# The chest keys' tops are above the torso, open to a finger and to the pointer from above.
	for key: String in ["StopButton", "EjectButton", "RewindButton", "PlayButton"]:
		var b := r.get_node(key) as Node3D
		var cap := (b.get_node("ButtonMesh") as MeshInstance3D).get_aabb()
		var top := r.global_transform.affine_inverse() * (b.global_transform * (cap.get_center()
			+ Vector3(0, cap.size.y * 0.5 + 0.002, 0)))
		_ok(boxes.all(func(bx: AABB) -> bool: return not bx.has_point(top)), "%s's top is open" % key, "at %s" % top)
	# And the desktop pointer takes each of them: from above and in front, and straight from the front.
	await get_tree().physics_frame
	await get_tree().physics_frame
	var grabber := Node3D.new()
	add_child(grabber)
	var space := r.get_world_3d().direct_space_state
	for key: String in ["StopButton", "EjectButton", "RewindButton", "PlayButton", "Answer1", "Answer4"]:
		var b := r.get_node(key) as VRButton
		var cap := (b.get_node("ButtonMesh") as MeshInstance3D)
		var box := cap.global_transform * cap.get_aabb()
		var face := box.get_center() + Vector3(0, box.size.y * 0.5, 0) if key.ends_with("Button") \
			else box.get_center() + Vector3(0, 0, box.size.z * 0.5)
		var dirs: Array[Vector3] = [Vector3.BACK]
		if key.ends_with("Button"):
			dirs.append(Vector3(0, 0.7, 0.7).normalized())
		for d: Vector3 in dirs:
			var aim := face if d != Vector3.BACK else box.get_center() + Vector3(0, 0, box.size.z * 0.5)
			var t := InteractionResolver.resolve_desktop(space, aim + d * 0.6, aim - d * 0.02, grabber)
			_ok(t != null and (t.action_node == b or t.highlight_node == b),
				"the desktop pointer takes %s from %s" % [key, "the front" if d == Vector3.BACK else "above"],
				"took %s" % (str(t.action_node.name) if t != null and t.action_node != null else "-"))
	grabber.queue_free()


func _test_music_tape() -> void:
	var r := _robot()
	await get_tree().process_frame
	var music := TAPE.instantiate() as AudioCassette
	music.album_path = ProjectSettings.globalize_path(DIR)
	add_child(music)
	await get_tree().process_frame
	r.restore_media(music)
	await get_tree().process_frame
	_eq(r.door, TwoXlRobot.Door.SHUT, "a restored tape is behind a shut door")
	_ok(not r.is_two_xl_playing(), "a music cassette is not the core's")
	r._on_answer_pressed(1)
	_ok(not r.is_two_xl_playing(), "an answer key does nothing on a music tape")
	r.is_playing = true
	r._process(0.05)
	_ok(r.lamps().x > 0.5, "the eyes are lit while a music tape runs")
	r.is_playing = false
	r._process(0.05)
	_ok(r.lamps().x < 0.5, "and dark when it stops")
	(r.get_node("EjectButton") as VRButton).button_pressed.emit()
	_ok(not r.is_playing and r._slot.is_parked(), "EJECT stops the tape and opens the door")
	r.queue_free()
	music.queue_free()
	await get_tree().process_frame


func _test_core() -> void:
	var rom := _real_cassette()
	if not TwoXlCore.installed() or rom.is_empty():
		print("[two-xl] SKIP  core group: %s" % ("no twixel core in %s" % CoreDownloadManager.default_cores_dir()
			if not TwoXlCore.installed() else "no cassette in the 2-xl folder"))
		return
	var r := _robot()
	await get_tree().process_frame
	var cart := CART.instantiate() as RetroCartridge
	cart.systemid = TwoXlCassette.SYSTEMID
	cart.rom_path = rom
	add_child(cart)
	await get_tree().process_frame
	(r.get_node("EjectButton") as VRButton).button_pressed.emit()
	_run_door(r, 2.0)
	_ok(r._accepts(cart), "the door takes a real 2-XL cassette")
	r._slot.call("_accept", cart, false)
	await get_tree().process_frame
	_ok(not r.is_two_xl_playing(), "the core waits for the door")
	r.door_button().button_pressed.emit()
	_run_door(r, 1.0)
	_ok(r.is_two_xl_playing(), "the door shut, the core runs the cassette")
	await get_tree().create_timer(1.0).timeout
	r._on_play_pressed()
	var lit := await _wait_until(func() -> bool: return r.lamps().x > 0.5, 6.0)
	_ok(lit, "PLAY: the tape runs and the eyes light (read off the core)", str(r.lamps()))
	var spoke := await _wait_until(func() -> bool: return r.lamps().y > 0.5, 10.0)
	_ok(spoke, "the mouth lamp follows the voice", str(r.lamps()))
	r._on_stop_pressed()
	var dark := await _wait_until(func() -> bool: return r.lamps().x < 0.5, 4.0)
	_ok(dark, "STOP: the tape stops, the eyes go dark", str(r.lamps()))
	(r.get_node("EjectButton") as VRButton).button_pressed.emit()
	_ok(not r.is_two_xl_playing() and r.lamps() == Vector2.ZERO, "EJECT unloads the cassette, lamps off")
	_run_door(r, 2.0)
	_ok(r._slot.is_parked(), "the cassette lies in the open door")
	r.queue_free()
	cart.queue_free()
	await get_tree().create_timer(0.3).timeout
