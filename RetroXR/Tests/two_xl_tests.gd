## 2-XL self-tests — the talking robot (docs/dev/2-xl.md).
##
## What a 2-XL cassette is (TwoXlCassette, the twixel core's rules restated), which media the Tiger
## takes, the door (a hand opens it, the spring takes it past 45 degrees, a push shuts it, a tape lies in it), a
## music cassette played behind a shut door and stopped by opening it, and the spawn / save wiring. With the
## twixel core installed (a local build in the cores folder, never shipped) and a real cassette in the
## 2-xl ROM folder, the core group also runs one: PLAY lights the eyes, opening the door unloads it.
##
##     "$godot" --headless --path RetroXR res://Tests/two_xl_tests.tscn
##     "$godot" --headless --path RetroXR res://Tests/two_xl_tests.tscn -- --only=door
##
## Exits 0 when everything passes, 1 otherwise. Fixture zips go under user://two_xl_tests and are removed.
extends "res://Tests/test_suite.gd"

const ROBOT := preload("res://Scenes/Objects/two_xl/two_xl_tiger.tscn")
const ROBOT_IT := preload("res://Scenes/Objects/two_xl/two_xl_tiger_it.tscn")
const TAPE := preload("res://Scenes/Objects/media/audio_cassette.tscn")
const CART := preload("res://Scenes/Objects/media/cartridge.tscn")
const DECK := preload("res://Scenes/Objects/appliances/cassette_player.tscn")
const DIR := "user://two_xl_tests"
const OUTLET := preload("res://Scenes/Objects/room/wall_outlet.tscn")
const BRICK := preload("res://Scenes/Objects/power/power_brick.tscn")

var _only := ""


func _ready() -> void:
	suite_tag = "two-xl"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			_only = arg.substr(7)
	get_tree().create_timer(150.0).timeout.connect(func() -> void:
		print("[two-xl] TIMEOUT")
		_clear()
		get_tree().quit(1))
	_clear()
	DirAccess.make_dir_recursive_absolute(DIR)
	if _wants("format"):
		_test_track_names()
		_test_zips()
		_test_picture()
	if _wants("catalog"):
		_test_catalog()
		await _test_italian()
		await _test_spawn_cells()
		await _test_dc_power()
	if _wants("door"):
		await _test_door()
	if _wants("music"):
		await _test_music_tape()
	if _wants("deck"):
		await _test_deck_tape()
	if _wants("head"):
		await _test_head_tape()
	if _wants("insert"):
		await _test_insert_music()
		await _test_insert_deck()
		await _test_insert_deck_cold()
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


## The core's turn (a portrait cover a quarter clockwise: tape opening up, title upright), the cut of a cassette photo
## to the label's place, and half a turn into the shell's frame (head edge -Y).
func _test_label_photo() -> void:
	var photo := Image.create(340, 540, false, Image.FORMAT_RGB8)
	photo.fill(Color(0.9, 0.85, 0.6))
	photo.fill_rect(Rect2i(0, 0, 40, 540), Color(0, 0, 1))         # the head edge, at the left (standing)
	photo.fill_rect(Rect2i(260, 240, 80, 60), Color(1, 0, 0))      # a mark out to the far edge
	var label := TwoXlCassette.label_from_photo(photo)
	var want := TwoXlCassette.LABEL_MM.size.x / TwoXlCassette.LABEL_MM.size.y
	_ok(absf(float(label.get_width()) / label.get_height() - want) < 0.1, "a cassette photo is cut to the label",
		"%dx%d" % [label.get_width(), label.get_height()])
	var mid := label.get_width() / 2
	_ok(label.get_pixel(mid, label.get_height() - 3).r > 0.9,
		"turned as the core turns it (a quarter clockwise): the head edge up, the far edge down",
		str(label.get_pixel(mid, label.get_height() - 3)))
	var art := Image.create(200, 200, false, Image.FORMAT_RGB8)
	art.fill_rect(Rect2i(0, 0, 200, 20), Color(1, 0, 0))
	var whole := TwoXlCassette.label_from_photo(art)
	_ok(whole.get_size() == art.get_size() and whole.get_pixel(100, 5).r > 0.9,
		"a square picture is fitted whole, as it is")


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
	_ok(rows.size() == 2 and str((rows[0] as Dictionary).get("spawn")) == "two_xl_tiger"
		and str((rows[1] as Dictionary).get("spawn")) == "two_xl_tiger_it",
		"the 2-XL card offers the Tiger and its Italian edition, nothing else", str(rows))
	_ok(SpawnCatalog.ELECTRONICS.any(func(r: Array) -> bool: return r[1] == "two_xl_tiger_it"),
		"the Italian Tiger is on the Electronics tab")
	_eq(ScenePersistence.PLAIN_SCENES.get("two_xl_tiger_it"), ScenePersistence.TWO_XL_TIGER_IT_SCENE,
		"a saved two_xl_tiger_it comes back as the Italian Tiger")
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


## The door's spring lid, run `seconds` with no hand on it (its own _process: the spring, the latch's rebound).
func _run_door(r: TwoXlRobot, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		r.door_latch()._process(1.0 / 60.0)
		r._process(1.0 / 60.0)
		t += 1.0 / 60.0


## A hand (the desktop pointer's hold) takes the latched door, which lets it go, swings it out to `deg` and lets go: the
## spring takes it the rest of the way (VRSpringLatchedHinge, push-push).
func _hand_open(r: TwoXlRobot, deg := 30.0) -> void:
	var latch := r.door_latch()
	latch._pointer_held = true
	latch._process(1.0 / 60.0)
	latch._apply(deg, true)
	latch._pointer_held = false
	latch._process(1.0 / 60.0)
	r._process(1.0 / 60.0)


## A hand pushes the door to `deg` and lets go there (what VRHinge does on a grab and its release).
func _push_door(r: TwoXlRobot, deg: float) -> void:
	var latch := r.door_latch()
	latch._apply(deg, true)
	latch._on_released()


func _test_door() -> void:
	var r := _robot()
	await get_tree().process_frame
	_eq(r.door, TwoXlRobot.Door.SHUT, "the door starts shut")
	_ok(not r._media_slot.enabled, "a shut door takes no tape")
	_eq(r.get_node("Model/DoorHinge").get_child_count() > 0, true, "the door hangs on its hinge")
	var latch := r.door_latch()
	_ok(latch is VRSpringLatchedHinge and latch.target == r.get_node("Model/DoorHinge"),
		"the door is the game's spring lid (VRSpringLatchedHinge) on the door's hinge")
	_ok(r.get_node_or_null("EjectButton") == null and r.get_node_or_null("Model/EjectCap") != null,
		"EJECT is a fixed plastic lever, not a key")
	_ok(latch.is_latched_closed() and latch.push_push and latch._can_engage(),
		"latched shut, a hand may take hold of it (push-push)")
	_hand_open(r)
	_eq(r.door, TwoXlRobot.Door.OPEN, "taken by a hand, the door unlatches")
	_ok(latch._can_engage(), "an open door can be taken by a hand (the open-hand hint)")
	_run_door(r, 2.0)
	_ok(r.door_angle > 45.0, "the spring takes it past 45 degrees", "%.1f" % r.door_angle)
	# The pointer takes the open door (the open hand), as it takes any lid.
	await get_tree().physics_frame
	await get_tree().physics_frame
	var grabber := Node3D.new()
	add_child(grabber)
	var col := latch.get_node("CollisionShape3D") as CollisionShape3D
	var mid := col.global_position
	var out := col.global_transform.basis.z.normalized()
	var aim := InteractionResolver.resolve_desktop(r.get_world_3d().direct_space_state, mid + out * 0.5,
		mid - out * 0.02, grabber)
	_ok(aim != null and (aim.action_node == latch or aim.highlight_node == latch), "the desktop pointer takes the open door",
		"took %s" % (str(aim.action_node.name) if aim != null and aim.action_node != null else "-"))
	grabber.queue_free()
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
	# Out of the way of the pointer's rays at the robot, and still (no floor here).
	for piece: RigidBody3D in [nes, broken]:
		piece.freeze = true
		piece.global_position = Vector3(2, 0, 2)
	await get_tree().process_frame
	_ok(r._accepts(music), "the door takes a music cassette")
	_ok(not r._accepts(nes), "the door refuses a NES cartridge")
	_ok(not r._accepts(broken), "the door refuses a 2-XL zip the core would refuse")
	_ok(broken.is_in_group(CompactCassette.GROUP) and broken.tape_shell() != null,
		"a 2-xl ROM wears the compact cassette")
	_ok(broken.tape_shell().hub_color.is_equal_approx(TwoXlCassette.HUB_COLOR), "with black hubs")
	var back_ok := not broken.tape_shell().levels.is_empty()
	for level in broken.tape_shell().levels:
		var b := level.find_child("LabelB", true, false) as MeshInstance3D
		var m := b.get_surface_override_material(0) as StandardMaterial3D if b != null else null
		back_ok = back_ok and m != null and m.albedo_texture == null \
			and m.albedo_color.is_equal_approx(TwoXlCassette.SHELL_COLOR)
	_ok(back_ok, "side B has no label: the shell's black")
	# A tape let go over the open door lies in it, still in reach.
	r._slot.call("_accept", music, false)
	await get_tree().process_frame
	_ok(r._slot.get_media() == music and music.get_parent().get_parent() == r._media_slot, "it lies in the door")
	_eq(r.door, TwoXlRobot.Door.OPEN, "the door stays open over it")
	_ok(music.transform.basis.is_equal_approx(TwoXlTigerModel.SEAT_BASIS), "it lies as authored, its label upright",
		str(music.transform.basis))
	_ok(music.enabled, "a hand can still take it")
	_ok(not r.is_playing, "nothing plays behind an open door")
	_push_door(r, 30.0)
	_run_door(r, 1.0)
	_eq(r.door, TwoXlRobot.Door.OPEN, "let go half way, the spring takes the door back open")
	_ok(r.door_angle > 45.0, "all the way out", "%.1f" % r.door_angle)
	_push_door(r, 4.0)
	_eq(r.door, TwoXlRobot.Door.SHUT, "pushed home by a hand, the door latches shut")
	_ok(not music.enabled, "the tape is out of reach behind it")
	_hand_open(r)
	_run_door(r, 2.0)
	_ok(r._slot.is_parked() and music.enabled, "opened by hand with the tape in it, to take")
	r._slot.call("_on_media_taken", music)
	await get_tree().process_frame
	_ok(not r._slot.has_media() and r._media_slot.enabled, "the tape taken, the empty door takes another")
	_push_door(r, 2.0)
	_eq(r.door, TwoXlRobot.Door.SHUT, "the empty door shuts again")
	_eq(r.deck_save_type(), "two_xl_tiger", "it saves as two_xl_tiger")
	# The answer keys are interlocked: the one pressed stays down, the others come up (no cassette needed).
	r._answer_buttons[1].button_pressed.emit()
	r._answer_buttons[3].button_pressed.emit()
	var downs := r._answer_buttons.map(func(b: VRButton) -> bool: return b._latched_pressed)
	_ok(r.answer_down == 4 and downs == [false, false, false, true], "an answer key stays down until another is pressed",
		str(downs))
	_test_deck_keys(r)
	await _test_backpack(r, music)
	await _test_reach(r)
	r.queue_free()
	music.queue_free()
	nes.queue_free()
	broken.queue_free()
	await get_tree().process_frame


## The deck keys: REW and PLAY latch (the one pressed stays down until it is pressed again or the other, or STOP, is),
## STOP springs back up at once and lets them up. Apart from the answer keys.
func _test_deck_keys(r: TwoXlRobot) -> void:
	var downs := func() -> Array:
		return TwoXlRobot.DECK_GROUP.map(func(k: String) -> bool: return (r.get_node(k) as VRButton)._latched_pressed)
	var answer_before := r.answer_down
	(r.get_node("PlayButton") as VRButton).button_pressed.emit()
	_ok(r.deck_down == "PlayButton" and downs.call() == [false, false, true], "PLAY pressed stays down", str(downs.call()))
	(r.get_node("RewindButton") as VRButton).button_pressed.emit()
	_ok(r.deck_down == "RewindButton" and downs.call() == [false, true, false], "REW pressed: it goes down, PLAY comes up",
		str(downs.call()))
	(r.get_node("RewindButton") as VRButton).button_pressed.emit()
	_ok(r.deck_down == "" and downs.call() == [false, false, false], "REW pressed again comes up", str(downs.call()))
	(r.get_node("PlayButton") as VRButton).button_pressed.emit()
	(r.get_node("StopButton") as VRButton).button_pressed.emit()
	_ok(r.deck_down == "" and downs.call() == [false, false, false], "STOP springs back up and lets PLAY up",
		str(downs.call()))
	(r.get_node("StopButton") as VRButton).button_pressed.emit()
	_ok(r.deck_down == "" and downs.call() == [false, false, false], "STOP never stays down", str(downs.call()))
	(r.get_node("PlayButton") as VRButton).button_pressed.emit()
	_ok(r.deck_down == "PlayButton" and downs.call() == [false, false, true], "PLAY after STOP goes down")
	_eq(r.answer_down, answer_before, "the deck keys leave the answer keys as they were")
	r._answer_buttons[0].button_pressed.emit()
	_eq(r.deck_down, "PlayButton", "an answer key leaves the deck keys as they were")
	_hand_open(r)
	_ok(r.deck_down == "" and downs.call() == [false, false, false], "opening the door lets every deck key up")
	_push_door(r, 2.0)
	r._latch_answer(4)


## The backpack stores a cassette and does nothing with it; the base holds four D cells.
func _test_backpack(r: TwoXlRobot, tape: AudioCassette) -> void:
	var zone := r.backpack()
	_ok(zone != null and zone.snap_require == CompactCassette.GROUP and zone.is_in_group(ScenePersistence.MOD_ZONE_GROUP),
		"the backpack holds a compact cassette, saved with the room")
	var spare := TAPE.instantiate() as AudioCassette
	add_child(spare)
	await get_tree().process_frame
	zone.pick_up_object(spare)
	await get_tree().process_frame
	_ok(zone.picked_up_object == spare, "a cassette is stored on the back")
	r._process(0.05)
	_ok(not r.is_playing and r._slot.get_media() != spare and r.deck_down == "", "stored on the back it does nothing")
	var at := r.global_transform.affine_inverse() * spare.global_position
	_ok(at.z < -TwoXlTigerModel.TORSO_FRONT, "it lies behind the torso", str(at))
	zone.drop_object()
	spare.queue_free()
	var cells := CellSlots.of(r)
	_ok(cells != null and cells.seats().size() == 4, "the base takes four cells",
		str(cells.seats() if cells else []))
	_eq(TwoXlRobot.BATTERY_BAY["size"], "D", "D cells")
	var spindles := ["SpindleL", "SpindleR"].all(func(n: String) -> bool: return r.get_node_or_null("Model/" + n) != null)
	_ok(spindles, "the bay has its two spindles")


## A robot from the spawn menu: the menu adds it to "spawned" only once it is in the room, and it still comes with its
## four D cells lying flush in the base's pocket under its cover.
func _test_spawn_cells() -> void:
	var r := ROBOT.instantiate() as TwoXlRobot
	add_child(r)
	r.add_to_group("spawned")
	r.freeze = true
	r.global_position = Vector3(4, 0, -4)
	for i in 4:
		await get_tree().process_frame
	var slots := CellSlots.of(r)
	var cells := slots.cells() if slots else {}
	_eq(cells.size(), 4, "a robot spawned from the menu comes with its four cells in")
	var depth := BatteryBay.pocket_depth(BatteryBay.CELLS["D"] * 0.001)
	var base_top := TwoXlTigerModel.Y(855.0)
	var flush := true
	for seat: String in slots.seats():
		var c := slots.slot(seat).picked_up_object as Node3D
		if c == null:
			flush = false
			continue
		var at := r.global_transform.affine_inverse() * c.global_position
		var axis := (r.global_basis.inverse() * c.global_basis.z).normalized()
		var half := BatteryBay.CELLS["D"].x * 0.0005
		flush = flush and at.y - half >= -0.0001 and at.y + half <= depth + 0.0001 and at.y + half < base_top \
			and absf(axis.x) > 0.99
	_ok(flush, "each cell lies along the base, inside its pocket", str(cells))
	var covers := CoverSlots.of(r)
	var cover := covers.slot(TwoXlRobot.BATTERY_COVER).picked_up_object as Node3D if covers else null
	_ok(cover != null, "the cover is on")
	if cover != null:
		var at := r.global_transform.affine_inverse() * cover.global_position
		_ok(absf(at.y - BatteryBay.COVER_THICK * 0.5) < 0.0005, "the cover is flush with the base's floor", str(at))
	var gone: Array[Node] = [r]
	for c: Variant in cells.values():
		if c is Array and (c as Array)[0] is Node:
			gone.append((c as Array)[0])
	if cover != null:
		gone.append(cover)
	for n in gone:
		n.queue_free()
	await get_tree().process_frame


## An AC adapter in the DC IN powers the robot with no cells in it; out of the wall, it does not.
func _test_dc_power() -> void:
	var sim_before := AppPrefs.power_simulation
	var region_before := AppPrefs.mains_region
	AppPrefs.power_simulation = true
	AppPrefs.mains_region = MainsRegions.DEFAULT
	var plate := OUTLET.instantiate() as WallOutlet
	add_child(plate)
	plate.position = Vector3(6, 0.3, -1)
	var r := _robot()
	r.global_position = Vector3(6, 0, 0)
	var brick := BRICK.instantiate() as PowerBrick
	brick.brick_id = "hvc_ac_adapter"
	brick.variant = "jpn"
	brick.position = Vector3(6.3, 0.3, 0.3)
	add_child(brick)
	for i in 4:
		await get_tree().process_frame
	var jack := r.get_node_or_null("PowerInlet") as DcPort
	var input := PowerInput.of(r)
	_ok(jack != null and jack.connector == TwoXlTigerModel.DC_PLUG and input.inlets().has(jack),
		"the robot has a 5.5 x 2.1 DC IN for an AC adapter")
	_ok(CellSlots.of(r).cells().is_empty() and not input.supplied(), "no cells, no adapter: no power")
	jack.pick_up_object(brick.dc_plug)
	for i in 3:
		await get_tree().process_frame
	_ok(not input.supplied(), "the adapter out of the wall: still no power")
	(plate.get_node("TopPort") as PowerPort).pick_up_object(brick.wall_plug)
	for i in 3:
		await get_tree().process_frame
	_ok(input.supplied(), "the adapter in the wall: it runs with no cells", input.describe())
	jack.drop_object()
	(plate.get_node("TopPort") as XRToolsSnapZone).drop_object()
	brick.queue_free()
	r.queue_free()
	plate.queue_free()
	AppPrefs.power_simulation = sim_before
	AppPrefs.mains_region = region_before
	await get_tree().process_frame


## The Italian edition: its answer plate in Italian, saved as its own kind.
func _test_italian() -> void:
	var r := ROBOT_IT.instantiate() as TwoXlRobot
	add_child(r)
	r.freeze = true
	await get_tree().process_frame
	var tops := [1, 2, 3, 4].map(func(i: int) -> String: return (r.get_node("Model/PlateTop%d" % i) as Label3D).text)
	var words := [1, 2, 3, 4].map(func(i: int) -> String: return (r.get_node("Model/PlateWord%d" % i) as Label3D).text)
	_eq(tops, ["DOMANDA", "A", "B", "C"], "the Italian plate's header")
	_eq(words, ["SÌ", "NO", "VERO", "FALSO"], "the Italian plate's answers")
	_eq(r.deck_save_type(), "two_xl_tiger_it", "it saves as two_xl_tiger_it")
	_eq(r.model_id, "tiger", "it takes the Tiger's cassettes")
	var en := _robot()
	await get_tree().process_frame
	_eq((en.get_node("Model/PlateTop1") as Label3D).text, "QUESTION", "the Tiger stays English")
	r.queue_free()
	en.queue_free()
	await get_tree().process_frame


## Every control stands out of the body's boxes: a pointer meets the shell first and a control behind it only within
## InteractionResolver.ENCLOSURE_DEPTH, so a key inside one is out of reach (the chest keys were, inside one box).
func _test_reach(r: TwoXlRobot) -> void:
	var boxes: Array[AABB] = r.body_boxes()
	_ok(boxes.size() > 1 and (r.get_node("PointerArea") as Node).get_child_count() == boxes.size(),
		"the pointer meets one box per block of the body", "%d boxes" % boxes.size())
	var controls: Array[Node3D] = []
	for key: String in ["StopButton", "RewindButton", "PlayButton", "Answer1", "Answer2", "Answer3", "Answer4"]:
		controls.append(r.get_node(key) as Node3D)
	controls.append(r.door_latch())
	controls.append(r.get_node("PhonesOut") as Node3D)
	controls.append(r.get_node("PowerInlet") as Node3D)
	# The jacks on the base's side walls (the photos): PHONES right, DC IN left, facing out of them.
	var phones := r.get_node("PhonesOut") as Node3D
	var dc := r.get_node("PowerInlet") as Node3D
	_ok(phones.position.x > TwoXlTigerModel.X(757.0) and phones.basis.z.x > 0.8 and phones.position.y < TwoXlTigerModel.Y(855.0),
		"PHONES is on the base's right side, facing out", str(phones.transform))
	_ok(dc.position.x < -TwoXlTigerModel.X(757.0) and dc.basis.z.x < -0.8 and dc.position.y < TwoXlTigerModel.Y(855.0),
		"the DC IN is on the base's left side, facing out", str(dc.transform))
	# The volume wheel: upright in its slot (axle front to back), an arc of its rim out of the right side wall.
	var knob := r.get_node("LevelKnob") as VRKnob
	var rim := knob.position.x + TwoXlTigerModel.WHEEL_R
	_ok(absf(knob.basis.z.z - 1.0) < 0.001 and rim > TwoXlTigerModel.X(720.5) + 0.005 and knob.position.x < TwoXlTigerModel.X(720.5),
		"the volume wheel stands in a slot in the right side, its rim out of the wall", str(knob.position))
	# The handle's legs end in pivots on the head's shell, not over it.
	var piv := r.get_node("Model/HandlePivotR") as Node3D
	var shell := TwoXlTigerModel.shell_side(piv.position.y, piv.position.z)
	_ok(piv.position.x - shell < 0.004 and piv.position.x > shell, "the handle pivots on the head's sides",
		"%.4f vs shell %.4f" % [piv.position.x, shell])
	# Off, the lamps are not seen (the visor's black, the speaker hole); lit, they are.
	r._set_lamps(0.0, 0.0)
	var eye := r.get_node("Model/EyeL") as Node3D
	var mouth := r.get_node("Model/Mouth") as Node3D
	_ok(not eye.visible and not mouth.visible, "unlit, the eyes and mouth do not show")
	r._set_lamps(1.0, 1.0)
	_ok(eye.visible and mouth.visible, "lit, they glow")
	var glow := mouth.get_node_or_null("Glow") as MeshInstance3D
	_ok(glow != null and eye.get_node_or_null("Glow") != null and glow.is_visible_in_tree()
		and float((glow.material_override as ShaderMaterial).get_shader_parameter("level")) == 1.0,
		"lit, each lamp has a soft glow round it at the lamp's level")
	var hole_r := TwoXlTigerModel.HS(TwoXlTigerModel.MOUTH_HOLE.y)
	_ok((mouth as MeshInstance3D).mesh.get_aabb().size.x * 0.5 >= hole_r * 0.97
		and (glow.mesh as QuadMesh).size.x * 0.5 > hole_r * 1.5, "the mouth lamp fills the speaker hole, its glow beyond it",
		"%.4f vs hole %.4f" % [(mouth as MeshInstance3D).mesh.get_aabb().size.x * 0.5, hole_r])
	r._set_lamps(0.0, 0.0)
	_ok(not glow.is_visible_in_tree(), "unlit, no glow either")
	# The head as on the toy: wider than the torso's top, its chin over the deck keys.
	var torso_w := TwoXlTigerModel.X(712.0) - TwoXlTigerModel.X(229.0)
	_ok(TwoXlTigerModel.HEAD_SIZE.x * 2.0 > torso_w, "the head is wider than the torso's top",
		"%.3f vs %.3f" % [TwoXlTigerModel.HEAD_SIZE.x * 2.0, torso_w])
	for c in controls:
		var at := r.global_transform.affine_inverse() * c.global_position
		var inside: Array[AABB] = boxes.filter(func(b: AABB) -> bool: return b.grow(-0.0005).has_point(at))
		_ok(inside.is_empty(), "%s stands out of the body's boxes" % c.name, "at %s" % at)
	# The chest keys' tops are above the torso, open to a finger and to the pointer from above.
	for key: String in ["StopButton", "RewindButton", "PlayButton"]:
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
	# The wheel's rim, from the robot's right side.
	var wheel_at := r.global_transform * (knob.position + Vector3(TwoXlTigerModel.WHEEL_R - 0.002, 0, 0))
	var tw := InteractionResolver.resolve_desktop(space, wheel_at + r.global_basis.x * 0.6, wheel_at - r.global_basis.x * 0.02,
		grabber)
	_ok(tw != null and (tw.action_node == knob or tw.highlight_node == knob), "the desktop pointer takes the volume wheel",
		"took %s" % (str(tw.action_node.name) if tw != null and tw.action_node != null else "-"))
	for key: String in ["StopButton", "RewindButton", "PlayButton", "Answer1", "Answer4"]:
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
	r.is_playing = true
	_hand_open(r)
	_ok(not r.is_playing and r._slot.is_parked(), "opening the door by hand stops the tape and parks it in the door")
	_push_door(r, 2.0)
	_eq(r.door, TwoXlRobot.Door.SHUT, "pushed shut over the tape, it latches")
	r.remote_eject()
	_ok(r.door == TwoXlRobot.Door.OPEN and r._slot.is_parked(), "a remote's eject opens the door as a hand does")
	r.queue_free()
	music.queue_free()
	await get_tree().process_frame


## The core's player bar and answer tiles, read off a drawn picture (the pinned layout's places).
func _test_picture() -> void:
	var img := Image.create(TwoXlCore.FRAME.x, TwoXlCore.FRAME.y, false, Image.FORMAT_RGB8)
	img.fill(Color8(22, 35, 70))
	var at := lerpf(TwoXlCore.BAR_X0, TwoXlCore.BAR_X1, 0.25)
	for dx in range(-3, 4):
		img.set_pixel(int(round(at)) + dx, TwoXlCore.BAR_Y, Color8(190, 230, 255))
	_ok(absf(TwoXlCore.knob_x(img) - round(at)) < 0.01, "the bar's knob is found", str(TwoXlCore.knob_x(img)))
	_eq(TwoXlCore.selected_answer(img), 0, "no tile glows: no answer read")
	img.set_pixel(TwoXlCore.TILE_EDGE_X[2], TwoXlCore.TILE_EDGE_Y, Color8(163, 254, 255))
	_eq(TwoXlCore.selected_answer(img), 3, "the glowing tile is the answer")
	# An MPEG-1 Layer III frame header, 64 kbps at 44.1 kHz, no Xing: its length is its bytes over its bitrate.
	var mp3 := PackedByteArray([0xff, 0xfb, 0x50, 0xc4])
	mp3.resize(80000)
	_ok(absf(TwoXlCassette.mp3_seconds(mp3) - 10.0) < 0.01, "a constant-bitrate MP3's length",
		str(TwoXlCassette.mp3_seconds(mp3)))
	_eq(TwoXlCassette.mp3_seconds(PackedByteArray([1, 2, 3, 4, 5])), 0.0, "no MP3 frame, no length")


## A 2-XL cassette in an ordinary cassette deck: side A is tracks 1 / 2 left / right, side B tracks 3 / 4 backwards,
## written as a small album the deck plays unchanged (TwoXlDeckTape). The WAV writing always; a real cassette's
## sides and a real deck when there is one in the 2-xl folder.
func _test_deck_tape() -> void:
	var wav := DIR.path_join("t.wav")
	_ok(TwoXlDeckTape.write_wav(wav, PackedByteArray([1, 2, 3]), PackedByteArray([4, 5]), true), "a side is written")
	var b := FileAccess.get_file_as_bytes(wav)
	_eq(b.slice(0, 4).get_string_from_ascii(), "RIFF", "as a WAV")
	_eq(b.decode_u16(22), 2, "in stereo")
	_eq(b.decode_u32(24), TwoXlDeckTape.DECK_RATE, "at the deck rate")
	_eq(Array(b.slice(44)), [3, 128, 2, 5, 1, 4], "backwards, left / right, the shorter track padded with silence")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(wav))
	var holder := Node3D.new()
	holder.add_to_group("two_xl_robot")
	add_child(holder)
	var cart := CART.instantiate() as RetroCartridge
	cart.systemid = TwoXlCassette.SYSTEMID
	cart.rom_path = _real_cassette()
	holder.add_child(cart)
	_eq(cart.get_album_path(), "", "in a 2-XL robot it is no deck's album")
	var nes := CART.instantiate() as RetroCartridge
	nes.systemid = "nes"
	add_child(nes)
	_eq(nes.get_album_path(), "", "another cartridge has no album")
	nes.queue_free()
	holder.queue_free()
	var rom := _real_cassette()
	if rom.is_empty():
		print("[two-xl] SKIP  deck tape on a real cassette: none in the 2-xl folder")
		await get_tree().process_frame
		return
	var dir := TwoXlDeckTape.album_dir(rom)
	var was := TwoXlDeckTape.is_written(dir)
	_ok(TwoXlDeckTape.write(rom), "a real cassette's sides are written")
	var sides := RomLibrary.music_sides(ProjectSettings.globalize_path(dir))
	_ok((sides["a"] as PackedStringArray).size() == 1 and (sides["b"] as PackedStringArray).size() == 1 and sides["marked"],
		"one track a side, cut by #SIDE B", str(sides))
	var bytes := FileAccess.get_file_as_bytes(dir.path_join(TwoXlDeckTape.SIDE_A)).size()
	var secs := TwoXlCassette.tape_seconds(rom)
	_ok(absf((bytes - 44) / 2.0 / TwoXlDeckTape.DECK_RATE - secs) < 2.0, "side A runs as long as the tape",
		"%.0f s vs %.0f s" % [(bytes - 44) / 2.0 / TwoXlDeckTape.DECK_RATE, secs])
	var deck := DECK.instantiate() as RetroAudioPlayer
	add_child(deck)
	deck.global_position = Vector3(3, 0, 3)
	var tape := CART.instantiate() as RetroCartridge
	tape.systemid = TwoXlCassette.SYSTEMID
	tape.rom_path = rom
	add_child(tape)
	await get_tree().process_frame
	deck._slot._accept(tape, false)
	await get_tree().process_frame
	_eq(deck.album_path, ProjectSettings.globalize_path(dir), "an ordinary deck takes it as an album")
	_eq(deck._tracks.size(), 1, "and finds the side's track")
	deck.queue_free()
	tape.queue_free()
	if not was:
		TwoXlDeckTape._remove(dir)
	await get_tree().process_frame



## A tape let go in a bay's grab sphere, as a hand does: the zone's own tests on entering (snap_require, snap_filter),
## then the drop (XRToolsSnapZone._on_target_dropped, deferred).
func _let_go_in(zone: XRToolsSnapZone, obj: XRToolsPickable) -> void:
	zone._on_snap_zone_body_entered(obj)
	obj.dropped.emit(obj)
	for i in 3:
		await get_tree().process_frame


## A music cassette into a spawned robot by hand: the door opened, the tape let go over it, the door pushed shut, PLAY
## and REW. A tape wound past its music (on blank tape) winds back on REW.
func _test_insert_music() -> void:
	var album := DIR.path_join("album")
	DirAccess.make_dir_recursive_absolute(album)
	var pcm := PackedByteArray()
	pcm.resize(TwoXlDeckTape.DECK_RATE * 3)
	pcm.fill(128)
	TwoXlDeckTape.write_wav(album.path_join("01 Song.wav"), pcm, pcm, false)
	_ok(TwoXlHeadTape.write(ProjectSettings.globalize_path(album), 0), "insert/the head's tracks are written")
	var r := _robot()
	r.add_to_group("spawned")
	await get_tree().process_frame
	var music := TAPE.instantiate() as AudioCassette
	music.album_path = ProjectSettings.globalize_path(album)
	add_child(music)
	music.freeze = true
	await get_tree().process_frame
	_hand_open(r)
	_run_door(r, 2.0)
	_ok(r._media_slot.enabled and r._media_slot._fits_kind(music) and r._accepts(music),
		"insert/the open door's zone takes a music cassette", r._media_slot._why_no_preview(music))
	await _let_go_in(r._media_slot, music)
	_ok(r._slot.get_media() == music, "insert/let go over the open door, it lies in it")
	_push_door(r, 2.0)
	await get_tree().process_frame
	_eq(r.door, TwoXlRobot.Door.SHUT, "insert/pushed shut by hand, the door latches")
	_ok(r._snapped_media == music and not r._two_xl and r.album_path == music.album_path,
		"insert/behind the shut door the robot holds the music tape's album", r.album_path)
	(r.get_node("StopButton") as VRButton).button_pressed.emit()
	_ok(not r.is_playing, "insert/STOP stops it")
	(r.get_node("PlayButton") as VRButton).button_pressed.emit()
	_ok(r.is_playing and r.deck_down == "PlayButton", "insert/PLAY plays the music tape, the key stays down")
	_ok(r._tracks.size() == 1 and r._tracks[0].ends_with("track1.wav"), "insert/the head reads track 1 (side A left)",
		str(r._tracks))
	r._answer_buttons[2].button_pressed.emit()
	_ok(r.is_playing and r._tracks[0].ends_with("track3.wav") and r.answer_down == 3,
		"insert/answer 3 down: the head reads track 3 (side B left, backwards), still playing", str(r._tracks))
	(r.get_node("StopButton") as VRButton).button_pressed.emit()
	_ok(not r.is_playing and r.deck_down == "", "insert/STOP stops it and lets PLAY up")
	_ok(r.has_scan() and not r.remote_cell_enabled("ff") and r.remote_cell_enabled("rew"),
		"insert/the robot winds on REW, and has no FF")
	# Left past its music, on the blank tape after the side's last track (as a tape played out in another deck).
	music.set("tape_track", 1)
	music.set("tape_time", 3.0)
	(r.get_node("RewindButton") as VRButton).button_pressed.emit()
	_ok(r.is_playing and r._scan_dir == -1, "insert/REW from stop winds the tape back off the blank tape",
		"playing %s, scan %d" % [r.is_playing, r._scan_dir])
	(r.get_node("StopButton") as VRButton).button_pressed.emit()
	_hand_open(r)
	r.queue_free()
	music.queue_free()
	await get_tree().process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(album.path_join("01 Song.wav")))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(album))


## A 2-XL cassette into an ordinary cassette deck by hand: its bay takes the music cassettes' group, which a 2-XL
## cassette joins; with a real cassette it is let go in the open door and the deck plays its sides.
func _test_insert_deck() -> void:
	var real := _real_cassette()
	var cart := CART.instantiate() as RetroCartridge
	cart.systemid = TwoXlCassette.SYSTEMID
	cart.rom_path = real if not real.is_empty() else _zip("four.zip", {"Track1.mp3": "a", "Track2.mp3": "b",
		"Track3.mp3": "c", "Track4.mp3": "d"})
	add_child(cart)
	cart.freeze = true
	cart.global_position = Vector3(3, 0.5, 3)
	await get_tree().process_frame
	_ok(cart.is_in_group(TwoXlCassette.DECK_GROUP) and cart.is_in_group(CompactCassette.GROUP),
		"insert/a 2-XL cassette is in the music cassettes' group as well as the compact cassettes'")
	var deck := DECK.instantiate() as CassettePlayer
	add_child(deck)
	deck.global_position = Vector3(3, 0, 3)
	await get_tree().process_frame
	deck._drawer.press()
	for i in 120:
		deck._drawer.step(0.05)
		await get_tree().process_frame
		if not deck._drawer.is_moving():
			break
	_ok(deck._media_slot.enabled and deck._media_slot._fits_kind(cart), "insert/the deck's open door takes a 2-XL cassette",
		deck._media_slot._why_no_preview(cart))
	var nes := CART.instantiate() as RetroCartridge
	nes.systemid = "nes"
	add_child(nes)
	_ok(not deck._media_slot._fits_kind(nes), "insert/and still refuses a NES cartridge")
	nes.queue_free()
	if real.is_empty():
		print("[two-xl] SKIP  a real 2-XL cassette into the deck: none in the 2-xl folder")
	else:
		var dir := TwoXlDeckTape.album_dir(real)
		TwoXlDeckTape.write(real)
		await _let_go_in(deck._media_slot, cart)
		_ok(deck._slot.get_media() == cart, "insert/let go in the deck's door, it goes in")
		_eq(deck.album_path, ProjectSettings.globalize_path(dir), "insert/the deck plays its sides")
		_ok(deck._tracks.size() == 1, "insert/a side's track found", str(deck._tracks))
	deck.queue_free()
	cart.queue_free()
	await get_tree().process_frame

## A music album as the 2-XL head reads it (TwoXlHeadTape): four whole-side mono tracks on the facing side's time,
## 1 / 2 its left / right, 3 / 4 the other side's backwards; seated side B out the sides change places.
func _test_head_tape() -> void:
	var album := ProjectSettings.globalize_path(DIR.path_join("head_album"))
	DirAccess.make_dir_recursive_absolute(album)
	_tone_wav(album.path_join("a.wav"), 200, 60, 2)
	_tone_wav(album.path_join("b.wav"), 180, 90, 1)
	var f := FileAccess.open(album.path_join("sides.m3u"), FileAccess.WRITE)
	f.store_string("a.wav\n#SIDE B\nb.wav\n")
	f.close()
	_ok(TwoXlHeadTape.write(album, 0), "head/side A out: written")
	var dir := TwoXlHeadTape.head_dir(album, 0)
	var lay := TwoXlHeadTape.layout(dir)
	_eq(float(lay.get("side_len", 0.0)), TapeSides.side_s(46.0), "head/each track a whole side long (a C46's)")
	var n := int(TapeSides.side_s(46.0) * TwoXlHeadTape.HEAD_RATE)
	var t1 := FileAccess.get_file_as_bytes(TwoXlHeadTape.track_file(dir, 1))
	var t2 := FileAccess.get_file_as_bytes(TwoXlHeadTape.track_file(dir, 2))
	var t3 := FileAccess.get_file_as_bytes(TwoXlHeadTape.track_file(dir, 3))
	var t4 := FileAccess.get_file_as_bytes(TwoXlHeadTape.track_file(dir, 4))
	_ok(t1.size() == 44 + n and t1.decode_u16(22) == 1, "head/a track is mono, the side's length", str(t1.size()))
	_ok(_near(t1[44 + 100], 200) and _near(t2[44 + 100], 60), "head/tracks 1 and 2: side A's left and right",
		"%d %d" % [t1[44 + 100], t2[44 + 100]])
	_ok(t1[t1.size() - 1] == 128, "head/past side A's music, silence")
	_ok(t3[44 + 100] == 128 and _near(t3[t3.size() - 100], 180) and _near(t4[t4.size() - 100], 90),
		"head/tracks 3 and 4: side B's left and right backwards, at the side's far end", "%d %d %d" % [t3[44 + 100],
		t3[t3.size() - 100], t4[t4.size() - 100]])
	_ok(TwoXlHeadTape.write(album, 1), "head/side B out: written")
	var dir_b := TwoXlHeadTape.head_dir(album, 1)
	var b1 := FileAccess.get_file_as_bytes(TwoXlHeadTape.track_file(dir_b, 1))
	var b3 := FileAccess.get_file_as_bytes(TwoXlHeadTape.track_file(dir_b, 3))
	_ok(_near(b1[44 + 100], 180) and _near(b3[b3.size() - 100], 200), "head/side B out: its sides change places",
		"%d %d" % [b1[44 + 100], b3[b3.size() - 100]])
	# Into a robot by hand with nothing written yet: it waits for the head's tracks, then plays them.
	TwoXlDeckTape._remove(dir)
	var r := _robot()
	r.add_to_group("spawned")
	await get_tree().process_frame
	var music := TAPE.instantiate() as AudioCassette
	music.album_path = album
	add_child(music)
	music.freeze = true
	await get_tree().process_frame
	_hand_open(r)
	_run_door(r, 2.0)
	await _let_go_in(r._media_slot, music)
	_push_door(r, 2.0)
	await get_tree().process_frame
	_ok(not r.is_playing and not r._head_ready, "head/shut before the tracks are written: nothing plays yet")
	for i in 600:
		if r.is_playing:
			break
		await get_tree().process_frame
	_ok(r.is_playing and r._tracks.size() == 1 and r._tracks[0] == TwoXlHeadTape.track_file(dir, 1),
		"head/once written, the robot plays track 1 by itself", str(r._tracks))
	for i in 30:
		await get_tree().process_frame
	r._answer_buttons[1].button_pressed.emit()
	_ok(r.is_playing and r._tracks[0] == TwoXlHeadTape.track_file(dir, 2), "head/answer 2: track 2, still playing")
	music.set("tape_progress", 0.0)
	r._note_tape()
	_ok(int(music.get("tape_side")) == 0 and float(music.get("tape_progress")) >= 0.0, "head/the tape's place is written back")
	(r.get_node("StopButton") as VRButton).button_pressed.emit()
	_hand_open(r)
	r.queue_free()
	music.queue_free()
	await get_tree().process_frame


func _near(got: int, want: int) -> bool:
	return absi(got - want) <= 3


## A stereo 8-bit WAV of `secs` seconds holding `l` in the left channel and `r` in the right, all through.
func _tone_wav(path: String, l: int, r: int, secs: int) -> void:
	var a := PackedByteArray()
	a.resize(TwoXlDeckTape.DECK_RATE * secs)
	a.fill(l)
	var b := PackedByteArray()
	b.resize(a.size())
	b.fill(r)
	TwoXlDeckTape.write_wav(path, a, b, false)


## A real 2-XL cassette into an ordinary deck by hand before its sides are written (a cold cache): the deck takes the
## sides once written and plays side A; let go side B out, it plays side B.
func _test_insert_deck_cold() -> void:
	var real := _real_cassette()
	if real.is_empty():
		print("[two-xl] SKIP  a real 2-XL cassette into a deck from cold: none in the 2-xl folder")
		return
	var dir := TwoXlDeckTape.album_dir(real)
	TwoXlDeckTape._remove(dir)
	for side in 2:
		var deck := DECK.instantiate() as CassettePlayer
		add_child(deck)
		deck.global_position = Vector3(3, 0, 3)
		var cart := CART.instantiate() as RetroCartridge
		cart.systemid = TwoXlCassette.SYSTEMID
		cart.rom_path = real
		add_child(cart)
		cart.freeze = true
		cart.global_position = Vector3(3, 0.5, 3)
		await get_tree().process_frame
		deck._drawer.press()
		for i in 120:
			deck._drawer.step(0.05)
			await get_tree().process_frame
			if not deck._drawer.is_moving():
				break
		cart._hand_basis = deck._media_slot.global_basis * (Basis(Vector3.UP, PI) if side == 1 else Basis())
		await _let_go_in(deck._media_slot, cart)
		if side == 0:
			_ok(not deck.is_playing and not TwoXlDeckTape.is_written(dir), "insert/cold: nothing to play yet")
		for i in 1800:
			if deck.is_playing:
				break
			await get_tree().process_frame
		var want := TwoXlDeckTape.SIDE_B if side == 1 else TwoXlDeckTape.SIDE_A
		_ok(deck.is_playing and deck._side == side and deck._tracks.size() == 1 and deck._tracks[0].ends_with(want),
			"insert/cold: once written the deck plays %s by itself" % want, "%s %s" % [deck.is_playing, deck._tracks])
		deck.queue_free()
		cart.queue_free()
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
	_hand_open(r)
	_run_door(r, 2.0)
	_ok(r._accepts(cart), "the door takes a real 2-XL cassette")
	r._slot.call("_accept", cart, false)
	await get_tree().process_frame
	_ok(not r.is_two_xl_playing(), "the core waits for the door")
	_push_door(r, 2.0)
	_ok(r.is_two_xl_playing(), "the door shut, the core runs the cassette")
	await get_tree().create_timer(1.0).timeout
	r._on_play_pressed()
	var lit := await _wait_until(func() -> bool: return r.lamps().x > 0.5, 6.0)
	_ok(lit, "PLAY: the tape runs and the eyes light (read off the core)", str(r.lamps()))
	var spoke := await _wait_until(func() -> bool: return r.lamps().y > 0.5, 10.0)
	_ok(spoke, "the mouth lamp follows the voice", str(r.lamps()))
	_eq(r.answer_down, 1, "the core starts on answer 1: its key is down")
	_ok(r._answer_buttons[0]._latched_pressed and not r._answer_buttons[1]._latched_pressed, "only key 1 is down")
	r._answer_buttons[2].button_pressed.emit()
	var picked := await _wait_until(func() -> bool: return r._core.answer == 3, 3.0)
	_ok(picked and r.answer_down == 3 and r._answer_buttons[2]._latched_pressed and not r._answer_buttons[0]._latched_pressed,
		"answer 3 pressed: the core picks it, its key stays down, 1 comes up", "core %d" % r._core.answer)
	_ok(r._tape_secs > 60.0, "the tape's length is read off its MP3", "%.1f s" % r._tape_secs)
	var shell := r._two_xl_shell()
	var at0 := shell.progress
	var turn0 := (shell.levels[0].find_child("HubSupply", true, false) as Node3D).rotation.z
	await get_tree().create_timer(1.5).timeout
	var turn1 := (shell.levels[0].find_child("HubSupply", true, false) as Node3D).rotation.z
	_ok(shell.follow >= 0.0 and shell.progress > at0 and not is_equal_approx(turn0, turn1),
		"the tape runs: the reels turn while it plays", "progress %.5f -> %.5f" % [at0, shell.progress])
	_ok(absf(shell.follow - r._core.tape) <= 1.01 / (TwoXlCore.BAR_X1 - TwoXlCore.BAR_X0),
		"the reels stay within a step of the core's tape", "%.5f vs %.5f" % [shell.follow, r._core.tape])
	r._on_stop_pressed()
	var dark := await _wait_until(func() -> bool: return r.lamps().x < 0.5, 4.0)
	_ok(dark, "STOP: the tape stops, the eyes go dark", str(r.lamps()))
	_hand_open(r)
	_ok(not r.is_two_xl_playing() and r.lamps() == Vector2.ZERO, "opening the door unloads the cassette, lamps off")
	_run_door(r, 2.0)
	_ok(r._slot.is_parked(), "the cassette lies in the open door")
	r.queue_free()
	cart.queue_free()
	await get_tree().create_timer(0.3).timeout
