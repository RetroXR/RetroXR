## boombox_tests — the three boomboxes (Boombox): cassettes in all of them, CDs in one.
##
##   "$godot" --headless --path RetroXR res://Tests/boombox_tests.tscn [-- --only=<group>]
##
##   reach/   a desktop ray meets every key and knob where it is drawn, and the case beside them
##   tape/    PLAY and STOP/EJECT, the keys that stay down, PAUSE twice, the door open and shut with the tape on it
##   cd/      the lid, PLAY/PAUSE, PREV / NEXT, one half stopping the other, FUNCTION and where it falls
##   sound/   VOLUME, BALANCE, one voice on the red one
##   power/   dead with an empty bay, alive on its cells, the door opening either way
##   save/    both media, the side and what FUNCTION is on, out and back
##   net/     a peer follows the host's half, and takes out the medium the event names
extends "res://Tests/test_suite.gd"

const DIR := "res://Scenes/Objects/decor/"
const CASSETTE := preload("res://Scenes/Objects/media/audio_cassette.tscn")
const DISC := preload("res://Scenes/Objects/media/audio_disc.tscn")
const CELL := preload("res://Scenes/Objects/batteries/battery_aa.tscn")
const C7_CORD := preload("res://Scenes/Objects/cables/nema_1_15_to_c7_cord.tscn")
const OUTLET := preload("res://Scenes/Objects/room/wall_outlet.tscn")
## One folder a group, so groups run side by side do not clear each other away.
var SCRATCH: String:
	get: return "user://boombox_tests_%s" % _only

var _only := ""
var _made: Array[Node] = []


class FakeVlc extends RefCounted:
	var opened: Array = []
	var time_ms := 0
	var length_ms := 0

	func open(path: String, _dvd: bool) -> bool:
		opened.append(path)
		time_ms = 0
		return true

	func get_time() -> int: return time_ms
	func get_length() -> int: return length_ms
	func set_position(f: float) -> void: time_ms = int(f * float(length_ms))
	func play() -> void: pass
	func stop() -> void: pass
	func set_volume(_v: int) -> void: pass
	func set_paused(_p: bool) -> void: pass
	func update_frame() -> void: pass
	func read_audio(_n: int) -> PackedVector2Array: return PackedVector2Array()
	func get_texture() -> Texture2D: return null
	func shutdown() -> void: pass


func _ready() -> void:
	suite_tag = "boombox"
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[boombox] TIMEOUT")
		get_tree().quit(1))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			_only = arg.split("=")[1]
	MusicLengths.test_mode = true
	var sim_before := AppPrefs.power_simulation
	AppPrefs.power_simulation = false
	_clear_scratch()
	for c: Array in [["reach", _t_reach], ["tape", _t_tape], ["cd", _t_cd], ["sound", _t_sound], ["power", _t_power],
			["save", _t_save], ["net", _t_net]]:
		if not _only.is_empty() and not String(c[0]).begins_with(_only):
			continue
		await (c[1] as Callable).call()
		for n in _made:
			if is_instance_valid(n):
				n.queue_free()
		_made.clear()
		await get_tree().process_frame
	AppPrefs.power_simulation = sim_before
	_clear_scratch()
	_finish()


func _clear_scratch() -> void:
	if DirAccess.dir_exists_absolute(SCRATCH):
		OS.move_to_trash(ProjectSettings.globalize_path(SCRATCH))


func _album(album: String, tracks: Array, side_b_at := -1) -> String:
	var dir := SCRATCH.path_join(album)
	DirAccess.make_dir_recursive_absolute(dir)
	var lines := PackedStringArray(["#EXTM3U"])
	for i in tracks.size():
		var path := dir.path_join(tracks[i])
		FileAccess.open(path, FileAccess.WRITE).store_string("audio")
		MusicLengths.remember(path, 100.0)
		if i == side_b_at:
			lines.append("#SIDE B")
		lines.append(tracks[i])
	FileAccess.open(dir.path_join("order.m3u8"), FileAccess.WRITE).store_string("\n".join(lines) + "\n")
	return dir


func _box(kind: String) -> Boombox:
	var box := (load(DIR + "boombox_%s.tscn" % kind) as PackedScene).instantiate() as Boombox
	box.freeze = true
	add_child(box)
	_made.append(box)
	var fake := FakeVlc.new()
	fake.length_ms = 100000
	box._vlc = fake
	await get_tree().physics_frame
	return box


func _medium(scene: PackedScene, album: String) -> Node3D:
	var m := scene.instantiate() as Node3D
	m.set("album_path", album)
	m.set("freeze", true)
	m.position = Vector3(3, 0, 0)
	add_child(m)
	_made.append(m)
	return m


func _press(box: Boombox, key: String) -> void:
	(box.get_node(key) as VRButton).button_pressed.emit()


func _near(got: float, want: float, within: float, what: String) -> void:
	_ok(absf(got - want) <= within, what, "%.3f, want %.3f" % [got, want])


func _until(done: Callable, frames := 400) -> bool:
	for i in frames:
		if done.call():
			return true
		await get_tree().process_frame
	return false


func _down(box: Boombox) -> Array:
	var out: Array = []
	for k: String in ["PlayButton", "RewindButton", "FastForwardButton", "PauseButton"]:
		var b := box.get_node_or_null(k) as VRButton
		if b != null and b._latched_pressed:
			out.append(k)
	return out


# ── reach/ ────────────────────────────────────────────────────────────────────

func _t_reach() -> void:
	var grabber := Node3D.new()
	add_child(grabber)
	_made.append(grabber)
	for kind: String in ["silver", "cd", "red"]:
		var box := await _box(kind)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var space := box.get_world_3d().direct_space_state
		var n := 0
		for c in box.get_children():
			if not (c is VRButton or c is VRKnob):
				continue
			n += 1
			var part := c as Node3D
			var mid := (part.get_node("CollisionShape3D") as Node3D).global_position
			var out := part.global_basis.z.normalized()
			var t := InteractionResolver.resolve_desktop(space, mid + out * 0.3, mid - out * 0.05, grabber)
			_ok(t.action_node == part or t.highlight_node == part, "reach/%s: a ray takes %s" % [kind, part.name],
				"took %s" % t.action_node)
			_ok(part.position.length() > 0.02, "reach/%s: %s stands on the model" % [kind, part.name], str(part.position))
		_ok(n == {"silver": 7, "cd": 12, "red": 5}[kind], "reach/%s has all its keys and knobs" % kind, str(n))
		var side := box.global_transform * Vector3(0.0, 0.08, 0.0)
		var t := InteractionResolver.resolve_desktop(space, side + Vector3(1, 0, 0), side, grabber)
		_ok(t.action_node == box, "reach/%s: the case itself is taken by its end" % kind, str(t.action_node))
		box.free()


# ── tape/ ─────────────────────────────────────────────────────────────────────

func _t_tape() -> void:
	var album := _album("Tape", ["a.ogg", "b.ogg", "c.ogg"], 2)
	for kind: String in ["silver", "red"]:
		var box := await _box(kind)
		_press(box, "PlayButton")
		_ok(not box.is_playing, "tape/%s: PLAY with nothing in it plays nothing" % kind)
		var tape := _medium(CASSETTE, album) as AudioCassette
		box.restore_media(tape, 0.0, 0)
		_ok(box.tape_in() == tape and not box.is_playing, "tape/%s: a tape goes in and waits for PLAY" % kind)
		_press(box, "PlayButton")
		_ok(box.is_playing and _down(box) == ["PlayButton"], "tape/%s: PLAY plays, and stays down" % kind, str(_down(box)))
		if box.has_node("PauseButton"):
			_press(box, "PauseButton")
			_ok(box.is_paused() and _down(box) == ["PlayButton", "PauseButton"], "tape/PAUSE holds it, both keys down", str(_down(box)))
			_press(box, "PauseButton")
			_ok(box.is_playing and not box.is_paused(), "tape/PAUSE again plays on")
		_press(box, "FastForwardButton")
		_ok(_down(box) == ["FastForwardButton"], "tape/%s: FF winds with its key down" % kind, str(_down(box)))
		_press(box, "StopButton")
		_ok(not box.is_playing and _down(box).is_empty() and not box._drawer.is_open() and box.tape_in() == tape,
			"tape/%s: STOP stops, and the door stays shut" % kind)
		_press(box, "StopButton")
		await _until(func() -> bool: return not box._drawer.is_moving())
		_near(box._drawer.opened(), 1.0, 0.01, "tape/%s: STOP again opens the door all the way" % kind)
		_ok(box.tape_in() == null and box._slot.get_media() == tape and tape.enabled, "tape/%s: the tape stands in it, to take" % kind)
		var seat := box._model.part_transform("TapeSeat", box)
		var at := box.global_transform.affine_inverse() * tape.global_transform
		_ok(at.origin.distance_to(seat.origin) < 0.001 and at.basis.y.dot(seat.basis.y) > 0.999, "tape/%s: on the door's own seat" % kind)
		_press(box, "PlayButton")
		_ok(not box.is_playing, "tape/%s: PLAY with the door open does not play yet" % kind)
		_ok(await _until(func() -> bool: return box.is_playing), "tape/%s: it shuts the door on the tape, then plays" % kind)
		_near(box._drawer.opened(), 0.0, 0.01, "tape/%s: the door is shut" % kind)
		_ok(box.side_playing() == 0 and box._tracks.size() == 2, "tape/%s: side A's two tracks" % kind)
		box.stop()
		box.remove_media()
		await _until(func() -> bool: return not box._drawer.is_moving())
		tape.picked_up.emit(tape)
		_press(box, "StopButton")
		await _until(func() -> bool: return not box._drawer.is_moving())
		_near(box._drawer.opened(), 0.0, 0.01, "tape/%s: STOP/EJECT shuts the empty door" % kind)


# ── cd/ ───────────────────────────────────────────────────────────────────────

func _t_cd() -> void:
	var box := await _box("cd")
	var vlc := box._vlc as FakeVlc
	var tape := _medium(CASSETTE, _album("T", ["t1.ogg", "t2.ogg"])) as AudioCassette
	var disc := _medium(DISC, _album("D", ["d1.ogg", "d2.ogg", "d3.ogg"])) as AudioDisc
	box.restore_media(tape)
	box.restore_media(disc, 0.7)
	_ok(box.tape_in() == tape and box.disc_in() == disc and box.source() == Boombox.TAPE, "cd/a tape and a disc in at once")
	_near(box.disc_yaw(), 0.7, 0.01, "cd/the disc as it was turned")
	_press(box, "PlayButton")
	vlc.time_ms = 30000
	await _until(func() -> bool: return tape.tape_time > 29.0, 10)
	_press(box, "CdPlayButton")
	_ok(box.source() == Boombox.CD and box.is_playing and str(vlc.opened.back()).ends_with("d1.ogg"),
		"cd/CD PLAY stops the tape and plays the disc", str(vlc.opened))
	_near(box._function.value, 1.0, 0.001, "cd/FUNCTION turns to CD")
	_ok(_down(box).is_empty() and is_equal_approx(tape.tape_time, 30.0), "cd/the tape's PLAY comes up, its place kept", str(tape.tape_time))
	_ok(box.lcd_state()[0] == " 1" and box.lcd_state()[2], "cd/the display says track 1, playing", str(box.lcd_state()))
	_press(box, "CdPlayButton")
	_ok(box.is_paused(), "cd/PLAY/PAUSE pauses")
	_press(box, "CdPlayButton")
	_ok(not box.is_paused() and box.is_playing, "cd/and plays on")
	_press(box, "NextButton")
	_ok(box._track_idx == 1, "cd/NEXT")
	_press(box, "PrevButton")
	_ok(box._track_idx == 0, "cd/PREV")
	_press(box, "StopButton")
	await _until(func() -> bool: return not box._drawer.is_moving())
	_ok(box.is_playing and box._drawer.is_open() and box.tape_in() == null, "cd/the tape's STOP/EJECT gives the tape up and leaves the disc playing")
	_press(box, "StopButton")
	await _until(func() -> bool: return not box._drawer.is_moving())
	_ok(box.tape_in() == tape and box.is_playing and box.source() == Boombox.CD, "cd/and takes it back")
	_press(box, "OpenButton")
	_ok(not box.is_playing and box._tray.is_open() and disc.enabled, "cd/OPEN stops the disc and gives it up")
	await _until(func() -> bool: return box._tray.lid_pivot.rotation_degrees.x < -64.0)
	_near(box._tray.lid_pivot.rotation_degrees.x, -65.0, 1.0, "cd/the lid stands open")
	box._goto_track(2)
	_ok(not box.is_playing, "cd/no disc plays with the lid open")
	_press(box, "CdPlayButton")
	_ok(not box.is_playing, "cd/PLAY shuts the lid first")
	_ok(await _until(func() -> bool: return box.is_playing), "cd/then plays")
	_ok(not disc.enabled, "cd/and the disc is shut in")
	box._function.set_value(0.3)
	_ok(box.source() == Boombox.TAPE and not box.is_playing, "cd/turning FUNCTION to TAPE stops the disc")
	await get_tree().process_frame
	_near(box._function.value, 0.0, 0.001, "cd/the knob goes round to TAPE")
	box._function.set_value(0.3)
	await get_tree().process_frame
	_near(box._function.value, 0.0, 0.001, "cd/a knob let go between the two falls to the nearer")
	_press(box, "PlayButton")
	_ok(box.is_playing and str(vlc.opened.back()).ends_with("t1.ogg") and is_equal_approx(box._resume_at, 30.0),
		"cd/the tape carries on from its place", "%s at %.1f" % [vlc.opened.back(), box._resume_at])


# ── sound/ ────────────────────────────────────────────────────────────────────

func _t_sound() -> void:
	for kind: String in ["silver", "cd", "red"]:
		var box := await _box(kind)
		_near(box._emitter.speaker_separation, {"silver": 0.274, "cd": 0.244, "red": 0.0}[kind], 0.002,
			"sound/%s: as many voices as speakers, that far apart" % kind)
		_ok(box._emitter.position.z > 0.02, "sound/%s: out of its front" % kind, str(box._emitter.position))
		box._volume.set_value(0.25)
		_near(box._emitter._ch_gain_l, 0.25, 0.001, "sound/%s: VOLUME" % kind)
		_near(box._emitter._ch_gain_r, 0.25, 0.001, "sound/%s: VOLUME, both channels" % kind)
	var silver := await _box("silver")
	silver._volume.set_value(0.8)
	silver._balance.set_value(1.0)
	_ok(is_zero_approx(silver._emitter._ch_gain_l) and is_equal_approx(silver._emitter._ch_gain_r, 0.8), "sound/BALANCE full right: the left is silent")
	silver._balance.set_value(0.25)
	_ok(is_equal_approx(silver._emitter._ch_gain_l, 0.8) and is_equal_approx(silver._emitter._ch_gain_r, 0.4), "sound/BALANCE half left: the right at half")


# ── power/ ────────────────────────────────────────────────────────────────────

func _t_power() -> void:
	AppPrefs.power_simulation = true
	var plate := OUTLET.instantiate() as Node3D
	plate.position = Vector3(0, 0.3, -5)
	add_child(plate)
	_made.append(plate)
	var box := await _box("red")
	var tape := _medium(CASSETTE, _album("P", ["p1.ogg"])) as AudioCassette
	box.restore_media(tape)
	await get_tree().process_frame
	_ok(not box.mains_live(), "power/an empty bay and no cord: no power")
	_press(box, "PlayButton")
	_ok(not box.is_playing, "power/PLAY does nothing")
	_press(box, "StopButton")
	await _until(func() -> bool: return not box._drawer.is_moving())
	_ok(box._drawer.is_open(), "power/the door is a spring and opens")
	_press(box, "StopButton")
	await _until(func() -> bool: return not box._drawer.is_moving())
	var slots := CellSlots.of(box)
	_eq(slots.seats().size(), 4, "power/four AA seats in the red one")
	for seat: String in slots.seats():
		var cell := CELL.instantiate() as Node3D
		add_child(cell)
		_made.append(cell)
		cell.global_transform = slots.slot(seat).global_transform
		slots.slot(seat).seat_cell(cell, 0.0)
	_ok(await _until(func() -> bool: return box.mains_live(), 30), "power/alive with the bay full")
	_press(box, "PlayButton")
	_ok(box.is_playing, "power/and plays")
	_ok(box.get_node_or_null("PowerInlet") is PowerPort, "power/an inlet for a cord on its back")
	_ok(CoverSlots.of(box) != null and CoverSlots.of(box).is_on(Boombox.BATTERY_COVER), "power/its bay has its cover on")
	for kind: Array in [["silver", 6], ["cd", 6]]:
		_eq(CellSlots.of(await _box(kind[0])).seats().size(), kind[1], "power/%s takes six cells" % kind[0])
	var silver := await _box("silver")
	silver.restore_media(_medium(CASSETTE, tape.album_path))
	var cord := C7_CORD.instantiate() as PowerCord
	cord.position = Vector3(1, 0, 0)
	add_child(cord)
	_made.append(cord)
	await get_tree().process_frame
	_ok(not silver.mains_live(), "power/the silver one, its bay empty: no power")
	(plate.get_node("TopPort") as PowerPort).pick_up_object(cord.wall_plug)
	(silver.get_node("PowerInlet") as PowerPort).pick_up_object(cord.appliance_plug)
	_ok(await _until(func() -> bool: return silver.mains_live(), 30), "power/a cord from the wall powers it")
	_press(silver, "PlayButton")
	_ok(silver.is_playing, "power/and it plays from the wall")
	(plate.get_node("TopPort") as PowerPort).drop_object()
	cord.wall_plug.global_position = Vector3(4, 0, 0)
	_ok(await _until(func() -> bool: return not silver.is_playing, 60), "power/the plug pulled, it stops")
	AppPrefs.power_simulation = false


# ── save/ ─────────────────────────────────────────────────────────────────────

func _t_save() -> void:
	var box := await _box("cd")
	var tape := _medium(CASSETTE, _album("S", ["s1.ogg", "s2.ogg"], 1)) as AudioCassette
	var disc := _medium(DISC, _album("SD", ["x.ogg"])) as AudioDisc
	box.restore_media(tape, 0.0, 1)
	box.restore_media(disc, 0.5)
	box.select(Boombox.CD)
	var store := ScenePersistence.new()
	var entry := store.serialize_node(box, 1, {box: 1, tape: 2, disc: 3})
	_ok(entry.get("type") == "boombox_cd" and int(entry.get("media", -1)) == 2 and int(entry.get("disc", -1)) == 3
		and int(entry.get("media_side", 0)) == 1 and absf(float(entry.get("disc_yaw", 0.0)) - 0.5) < 0.01,
		"save/both media, the side out and the disc's turn", str(entry))
	var function := (entry.get("articulated", []) as Array).filter(func(r: Dictionary) -> bool: return r["path"] == "FunctionKnob")
	_ok(function.size() == 1 and is_equal_approx(float(function[0]["value"]), 1.0), "save/FUNCTION on CD", str(function))
	var again := await _box("cd")
	var tape_b := _medium(CASSETTE, tape.album_path) as AudioCassette
	var disc_b := _medium(DISC, disc.album_path) as AudioDisc
	store._restore_boombox(self, 1, again, {2: tape_b, 3: disc_b}, entry)
	again._function.set_value(float(function[0]["value"]))
	_ok(again.tape_in() == tape_b and again.tape_side() == 1 and again.disc_in() == disc_b and again.source() == Boombox.CD
		and again.get_snapped_media() == disc_b, "save/and back into another")
	var old := store.deserialize_object({"type": "boombox_silver"})
	_ok(old is Boombox, "save/a boombox saved as a prop loads as one that plays")
	if old != null:
		old.free()


# ── net/ ──────────────────────────────────────────────────────────────────────

func _t_net() -> void:
	var host := await _box("cd")
	var peer := await _box("cd")
	for b: Boombox in [host, peer]:
		b.restore_media(_medium(CASSETTE, _album("N", ["n1.ogg"])))
		b.restore_media(_medium(DISC, _album("ND", ["m1.ogg", "m2.ogg"])))
	_press(host, "CdPlayButton")
	_press(host, "NextButton")
	peer.net_apply_state(host.net_get_state())
	_ok(peer.source() == Boombox.CD and peer.is_playing and peer._track_idx == 1, "net/a peer plays the host's half and track")
	peer.remove_medium("tape")
	_ok(peer.tape_in() == null and peer.disc_in() != null and peer.is_playing, "net/the tape out leaves the disc playing")
	peer.remove_medium("cd")
	_ok(peer.disc_in() == null and not peer.is_playing, "net/the disc out stops it")
	_press(host, "PlayButton")
	peer.net_apply_state(host.net_get_state())
	_eq(peer.source(), Boombox.TAPE, "net/and follows it back to the tape")
