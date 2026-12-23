## TwoXlRobot — the Tiger 2-XL talking robot (docs/dev/2-xl.md): a cassette player with a face.
##
## It takes two kinds of tape in the door on its chest (TwoXlCassette.ACCEPTS):
##   - a 2-XL cassette (a `2-xl` ROM, four MP3 tracks): played by the twixel core (TwoXlCore). The four
##     answer keys on its base reach the core, as do PLAY / STOP / REW; its eyes and mouth are the
##     core's own lamps, read off the core's picture.
##   - a music cassette (AudioCassette): read as the toy's head reads it, one track at a time (TwoXlHeadTape): the
##     answer key down picks the track (1 / 2 the facing side's left / right channel, 3 / 4 the other side's,
##     backwards), the tape keeping its place; PLAY / STOP / REW work, the eyes are lit while the tape runs and the
##     mouth follows the sound's level.
## Anything else is refused at the door (the zone's filter) and stays in the hand.
##
## The door is hinged at its bottom and the cassette lies in it, side A out. It opens and shuts by hand only: the
## EJECT lever on the chest is moulded plastic, no key. The door is the game's spring lid (VRSpringLatchedHinge) set
## push-push, as a cartridge tray is: a hand (trigger / grip) or the desktop pointer (drag, wheel) taking hold of the
## latched door lets it go, and the spring takes it out and down to DOOR_OPEN_DEG with the tape in it; whatever plays
## stops, a 2-XL cassette is unloaded, a music tape parked, the deck keys come up. A tape let go over the open door
## lies in it; the hand or the pointer pushes the door shut and it latches, and only then does anything play. The
## latch, the tape's state in the MediaSlot and what plays move together.
##
## The deck keys: REW and PLAY latch (the one pressed stays down until it is pressed again, the other is pressed, STOP
## is pressed or the tape stops under it: its end, the door opened, the power gone; let up, it stops the tape). STOP is
## momentary: it springs back up at once, letting REW / PLAY up and stopping the tape. The answer keys latch apart.
##
## It runs on four D cells in its base (BatteryBay), or on an AC adapter in the DC IN on the base's left side (a 5.5 x 2.1
## barrel, TwoXlTigerModel.DC_PLUG): either powers it. The PHONES jack on the base's right side takes headphones. The blue
## backpack on its back stores one cassette (a plain snap zone): stored there it does nothing.
class_name TwoXlRobot
extends RetroAudioPlayer

enum Door { SHUT, OPEN }

## Which robot this is (TwoXlCassette.ACCEPTS): only the Tiger is built.
@export var model_id := "tiger"
## The answer plate's language (TwoXlTigerModel.PLATE_WORDS): "en" (the Tiger's) or "it" (the Italian edition).
@export var language := "en"

const BATTERY_BAY := {"size": "D", "count": 4, "along": "x", "at": [0.0, 0.0]}
## The deck keys (the EJECT lever beside them is fixed plastic). REW and PLAY latch (DECK_LATCHING); STOP springs back.
const DECK_GROUP := ["StopButton", "RewindButton", "PlayButton"]
const DECK_LATCHING := ["RewindButton", "PlayButton"]
const BATTERY_COVER := "two_xl_battery_cover"
## How long a press of an answer key is held at the core at least (s): it sees the edge.
const ANSWER_HOLD := 0.12

## SHUT while the door's latch holds it, OPEN otherwise (springing out, held by a hand, or out).
var door: Door:
	get:
		return Door.SHUT if _door_latch == null or _door_latch.is_latched_closed() else Door.OPEN
## The door's angle (degrees, 0 shut).
var door_angle: float:
	get:
		return rad_to_deg(_hinge.rotation.x) if _hinge else 0.0
## The door's spring lid (the game's own).
var _door_latch: VRSpringLatchedHinge = null
## The door was latched shut when last looked at (its opening is what stops the tape).
var _was_shut := true

var _slot: MediaSlot = null
## The body's script: TwoXlTigerModel (the stand-in) unless a mod hands another to wear_body().
var _body: Variant = TwoXlTigerModel
var _parts: Dictionary = {}
var _hinge: Node3D = null
var _core: TwoXlCore = null
## The tape is a 2-XL cassette the core plays (else a music cassette, or none).
var _two_xl := false
## A music tape read by the head (TwoXlHeadTape): its tracks' folder ("" none), whether written, the side facing out,
## that side's length and its music tracks' lengths (s).
var _head_dir := ""
var _head_ready := false
var _head_side := 0
var _head_len := 0.0
var _head_lens := PackedFloat64Array()
var _answer_left := [0.0, 0.0, 0.0, 0.0]
var _answer_buttons: Array[VRButton] = []
var _toast: Node = null
var _refused_at := {}
var _eyes := 0.0
var _mouth := 0.0
## The answer key that is down (1..4; 0 none yet): the four are interlocked, as on the toy, one stays down.
var answer_down := 0
## The deck key that is down ("" none): StopButton, RewindButton or PlayButton.
var deck_down := ""
## The tape ran under the deck key that is down (so its stopping lets the key up).
var _deck_ran := false
## The backpack's holder: a cassette stored there is only kept.
var _backpack: XRToolsSnapZone = null
## Where a 2-XL cassette's reels are (0..1) and how long its tape runs (s), for the reels to turn between the core's
## reads of its tape (its player bar moves in whole pixels, a few seconds apart at play speed).
var _reel_at := -1.0
var _tape_secs := 0.0
var _last_bar := -1.0
var _reel_dir := 1.0


func _init() -> void:
	super._init()
	_build_body()


## The body and every key, made before _ready so the base finds its buttons.
func _build_body() -> void:
	var model := Node3D.new()
	model.name = "Model"
	add_child(model)
	_parts = _body.build(model)
	_hinge = _parts["door_hinge"]
	var keys: Dictionary = _parts["keys"]
	# The keys are the robot's own children (the base looks them up by name).
	for key_name: String in _body.DECK_KEYS:
		_make_button(key_name, keys[key_name], Vector3.DOWN, self)
	for i in 4:
		_answer_buttons.append(_make_button("Answer%d" % (i + 1), keys["Answer%d" % (i + 1)], Vector3.FORWARD, self))
	_build_door_latch()


## A mod's body for this robot, worn in place of the stand-in. The mod dresses the robot
## (ModApi.dress(&"TwoXlRobot", <model_id>, cb)) and calls this from its hook, which runs as the robot enters the tree,
## before _ready. `body` is a script with TwoXlTigerModel's static contract: build(model) returning the same parts,
## collision_boxes(), phones_seat(), dc_seat(), wheel_at(), backpack_seat(), label_plate(model, lang) and the constants
## the robot reads (DECK_KEYS, DOOR_OPEN_DEG, SEAT_IN_DOOR, SEAT_BASIS, WHEEL_R, WHEEL_OUT, WHEEL_THICK, CREAM, DC_PLUG).
## The stand-in body and its keys are dropped and rebuilt on the new one. Once the robot is ready it is too late, and
## nothing happens; without a mod the stand-in stays.
func wear_body(body: Script) -> void:
	if is_node_ready() or body == null or body == _body:
		return
	var old := get_node_or_null("Model")
	if old != null:
		remove_child(old)
		old.free()
	var keys: Array = (_body.DECK_KEYS as Dictionary).keys()
	for i in 4:
		keys.append("Answer%d" % (i + 1))
	for key_name: String in keys:
		var b := get_node_or_null(key_name)
		if b != null:
			remove_child(b)
			b.free()
	_answer_buttons.clear()
	_body = body
	_build_body()
	print("[2-XL] %s wears a mod's body (%s)" % [name, body.resource_path])


## The door's spring lid: a VRSpringLatchedHinge driving the door's hinge node about its X (+ swings the top out and
## down), its grab box over the door's face, riding the door. Latched shut at the start; push-push, so the hand or the
## pointer opens it (taking hold of it unlatches it) and pushes it shut. No key opens it.
func _build_door_latch() -> void:
	var face := _parts["door_face"] as MeshInstance3D
	var latch := VRSpringLatchedHinge.new()
	latch.name = "DoorLatch"
	latch.target = _hinge
	latch.min_deg = 0.0
	latch.max_deg = _body.DOOR_OPEN_DEG
	latch.start_closed = true
	latch.push_push = true
	latch.grip_engages = true
	latch.collision_layer = 1 | (1 << 20)
	latch.collision_mask = 0
	latch.engage_radius = 0.05
	latch.state_log_name = "2-XL door"
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	var size := face.get_aabb().size
	box.size = Vector3(size.x, size.y, size.z + 0.01)
	col.shape = box
	latch.add_child(col)
	latch.position = face.position
	_hinge.add_child(latch)
	latch.place_hint(Vector3(0.0, size.y * 0.5 + 0.015, 0.01))
	latch.rotation_changed.connect(_on_door_swung)
	_door_latch = latch


## A VRButton over `cap` (which moves into the body along `travel` when pressed), a child of `holder`. The cap's
## parent (the model, at the robot's origin, or the door's hinge) has the same frame as `holder`.
func _make_button(button_name: String, cap: MeshInstance3D, travel: Vector3, holder: Node3D) -> VRButton:
	var b := VRButton.new()
	b.name = button_name
	b.require_trigger = true
	b.depress_depth = 0.003
	b.collision_layer = 0
	b.collision_mask = 0
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = cap.get_aabb().size
	col.shape = shape
	b.add_child(col)
	var parent := cap.get_parent()
	parent.remove_child(cap)
	b.add_child(cap)
	b.position = cap.position
	cap.position = Vector3.ZERO
	cap.name = "ButtonMesh"
	b.depress_axis = travel
	# The robot's keys keep their own colours (the base would tint PLAY green, STOP red).
	b.state_tint = false
	holder.add_child(b)
	return b


func _ready() -> void:
	_media_group = CompactCassette.GROUP
	wants_levels = true
	super._ready()
	add_to_group("two_xl_robot")
	_core = TwoXlCore.new()
	_core.name = "TwixelCore"
	_core.speaker = _parts["speaker"]
	_core.phones = phones_sink
	add_child(_core)
	_core.load_failed.connect(_on_core_refused)
	_core.lamps_changed.connect(func(e: float, m: float) -> void:
		if _two_xl:
			_set_lamps(e, m))
	_core.answer_changed.connect(_latch_answer)
	for i in 4:
		_answer_buttons[i].button_pressed.connect(_on_answer_pressed.bind(i + 1))
	# The voice of a music tape comes from the speaker in its head, a single small cone.
	if _emitter:
		_emitter.position = (_parts["speaker"] as Node3D).position
		_emitter.speaker_separation = 0.01
	var jack := get_node_or_null("PhonesOut") as Node3D
	if jack:
		jack.transform = _body.phones_seat()
	_dress_wheel()
	_fit_boxes()
	_set_lamps(0.0, 0.0)
	_body.label_plate(get_node("Model"), language)
	_build_backpack()
	var nl := get_node_or_null("NameLabel") as Label3D
	if nl:
		nl.visible = false
	print("[2-XL] %s: a %s robot, the core %s" % [name, model_id.capitalize(),
		"installed" if TwoXlCore.installed() else "NOT installed (%s)" % CoreDownloadManager.default_cores_dir()])
	# A robot spawned from the menu comes with its cells in, as a power brick does. Asked a frame later: the menu puts
	# the robot in "spawned" only after it has entered the room (so at _ready it never was, and the bay stayed empty).
	_fill_bay.call_deferred()


## Every seat filled, for a robot fresh from the spawn menu (in "spawned", not a save's, not a menu picture's).
func _fill_bay() -> void:
	if not is_inside_tree() or has_meta(CoverSlots.RESTORING) or not is_in_group("spawned"):
		return
	print("[2-XL] %s: came with its cells in (%d)" % [name, BatteryBay.fill(self)])


## The body's and the pointer's boxes, one per block of the body (TwoXlTigerModel.collision_boxes): the keys stand
## out of them, so a hand and the pointer reach them.
func _fit_boxes() -> void:
	var boxes: Array[AABB] = body_boxes()
	for holder: Node in [self, get_node_or_null("PointerArea")]:
		if holder == null:
			continue
		var first := holder.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if first == null:
			continue
		for i in boxes.size():
			var col := first
			if i > 0:
				col = CollisionShape3D.new()
				col.name = "CollisionShape3D%d" % i
				holder.add_child(col)
			var shape := BoxShape3D.new()
			shape.size = boxes[i].size
			col.shape = shape
			col.position = boxes[i].get_center()


## The boxes of the body the pointer meets, in the robot's frame.
func body_boxes() -> Array[AABB]:
	var boxes: Array[AABB] = []
	boxes.assign(_body.collision_boxes())
	return boxes


## VOLUME: the thumbwheel in a slot in its right side, a VRKnob setting the output level (a music tape's and the
## core's). Its axle (the knob's Z) runs front to back; its grab box is the wheel's arc out of the wall.
func _dress_wheel() -> void:
	var knob := get_node_or_null("LevelKnob") as VRKnob
	if knob == null:
		return
	knob.position = _body.wheel_at()
	knob.basis = Basis.IDENTITY
	var col := knob.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col:
		var box := BoxShape3D.new()
		var wheel_out: float = _body.WHEEL_OUT
		var wheel_r: float = _body.WHEEL_R
		box.size = Vector3(wheel_out + 0.004, wheel_r * 1.6, float(_body.WHEEL_THICK) + 0.004)
		col.shape = box
		col.position = Vector3(wheel_r - (wheel_out + 0.004) * 0.5 + 0.002, 0, 0)
	(knob.get_node("KnobPivot") as Node3D).add_child(_parts["wheel"])
	knob.value_changed.connect(_on_level)
	_on_level(knob.value)


func _on_level(v: float) -> void:
	set_output_level(v)
	if _core:
		_core.volume = v


## The backpack's holder: a snap zone for one cassette on the back, saved with the room as a case's seats are
## (ScenePersistence.MOD_ZONE_GROUP). It is not the deck's slot: nothing reads what is in it.
func _build_backpack() -> void:
	var zone := (load("res://addons/godot-xr-tools/objects/snap_zone.tscn") as PackedScene).instantiate() as XRToolsSnapZone
	zone.name = "BackpackSlot"
	zone.add_to_group(ScenePersistence.MOD_ZONE_GROUP)
	zone.grab_distance = 0.07
	zone.snap_require = CompactCassette.GROUP
	zone.transform = _body.backpack_seat()
	add_child(zone)
	zone.has_picked_up.connect(func(what: Node3D) -> void:
		if what is PhysicsBody3D:
			add_collision_exception_with(what)
		_log_event("stored on the back: %s" % what.name))
	zone.has_dropped.connect(func() -> void: _log_event("taken off the back"))
	_backpack = zone


## The backpack's holder.
func backpack() -> XRToolsSnapZone:
	return _backpack


## Four D cells in a bay cut into the base's floor, and a DC IN for an AC adapter on the base's left side: either one
## powers it (PowerInput: live when any supply is).
func _build_supply() -> PowerInput:
	var body := _parts.get("base_body") as MeshInstance3D
	if body != null:
		var box := body.transform * body.get_aabb()
		# A mod's body may lay its cells out its own way (its BATTERY_BAY); the count and size stay the robot's.
		var bay: Dictionary = (_body as Script).get_script_constant_map().get("BATTERY_BAY", BATTERY_BAY)
		var seats := BatteryBay.build(get_node("Model"), box, bay, BATTERY_COVER, _body.CREAM, body)
		print("[2-XL] %s: battery bay built, %d %s seats" % [name, seats, bay["size"]])
	var supply := PowerInput.on(self)
	supply.label = "2-XL (%s)" % name
	var dc := (load("res://Scenes/Objects/cables/barrel_dc_port.tscn") as PackedScene).instantiate() as DcPort
	dc.name = ExpansionPower.INLET_NAME
	dc.connector = _body.DC_PLUG
	add_child(dc)
	dc.transform = _body.dc_seat()
	supply.add_inlet(dc)
	return supply


## The door bay: a MediaSlot whose zone rides on the door (so does the tape lying in it), driven by the door.
func _setup_loader() -> void:
	_media_slot.reparent(_hinge, false)
	_media_slot.transform = Transform3D(Basis(), _body.SEAT_IN_DOOR)
	_media_slot.snap_require = CompactCassette.GROUP
	_media_slot.snap_filter = _accepts
	_slot = MediaSlot.new()
	_slot.name = "DoorSlot"
	_slot.host = self
	_slot.slot = _media_slot
	_slot.insert_depth = 0.0
	_slot.media_local_basis = _body.SEAT_BASIS
	_slot.ride_driver = _ride_media
	add_child(_slot)
	_slot.inserted.connect(_media_loaded)
	_slot.removed.connect(_media_unloaded)
	_sync_zone()


## Whether the door takes `obj`: this robot's kinds of tape only. A refusal is said once in a while.
func _accepts(obj: Node3D) -> bool:
	var what := TwoXlCassette.classify(obj)
	if TwoXlCassette.accepts(model_id, str(what["format"])):
		return true
	var now := Time.get_ticks_msec()
	var key := obj.get_instance_id()
	if now - int(_refused_at.get(key, -100000)) > 4000:
		_refused_at[key] = now
		var why := str(what["why"])
		print("[2-XL] %s: refused %s: %s" % [name, obj.name, why])
		_notice("Not for this robot", why)
	return false


## The slot hands a tape to the door: in (`to_seat`) or out, or seated at once (a restore).
func _ride_media(media: Node3D, to_seat: bool, instant: bool) -> void:
	media.transform = Transform3D(_slot.seat_basis(), Vector3.ZERO)
	if instant:
		_door_latch.latch_closed()
		_slot.end_ride()
		return
	if not to_seat:
		_was_shut = false      # this eject is the door's opening (or the core refused the tape): nothing more to stop
		_spring_open()
		_slot.end_ride()
		return
	if door == Door.SHUT:
		# A reload (the door latched shut over a parked tape).
		_slot.end_ride()
		return
	# Let go over the open door: it lies in it, and a hand may take it back until the door is shut.
	_log_event("a tape lies in the open door: %s" % media.name)
	_slot.end_ride()
	_slot.set_media_interactive(true)


func _media_loaded(media: Node3D) -> void:
	_two_xl = TwoXlCassette.classify(media)["format"] == TwoXlCassette.FORMAT_FOUR_TRACK
	if _two_xl:
		_snapped_media = media
		album_path = ""
		_log_event("in: a 2-XL cassette %s" % str(media.get("rom_path")).get_file())
		NetworkManager.report_event(NetEvents.Event.EV_AUDIO_INSERT,
			{"player": self, "media": media, "yaw": 0.0, "side": _slot.seated_side})
		_maybe_start()
		_update_status()
		return
	_head_load(media)


## A music tape in: the head reads its tracks off the files TwoXlHeadTape writes for the side facing out, written now
## if they are not yet (the robot plays once they are).
func _head_load(media: Node3D) -> void:
	var album: String = media.get_album_path() if media.has_method("get_album_path") else ""
	var sides := RomLibrary.music_sides(album) if not album.is_empty() else {}
	if sides.is_empty() or ((sides["a"] as PackedStringArray).is_empty() and (sides["b"] as PackedStringArray).is_empty()):
		# No music on it: nothing for the head to read (and nothing written).
		super._media_loaded(media)
		return
	_snapped_media = media
	album_path = album
	_head_side = _seated_side()
	_head_dir = TwoXlHeadTape.head_dir(album_path, _head_side)
	_head_ready = false
	_tracks = PackedStringArray()
	_track_idx = 0
	_log_event("in: %s, side %s out, read one track at a time" % [album_path, TapeSides.side_name(_head_side)])
	NetworkManager.report_event(NetEvents.Event.EV_AUDIO_INSERT,
		{"player": self, "media": media, "yaw": media_seat_yaw(), "side": _head_side})
	if TwoXlHeadTape.is_written(_head_dir):
		_head_tape_written(_head_dir)
	else:
		TwoXlHeadTape.start(album_path, _head_side, self)
		_update_status()


## The head's tracks for `dir` are written: when they are still this tape's, the tape takes its place and plays behind
## a shut door (or under PLAY, held down while they were written).
func _head_tape_written(dir: String) -> void:
	if dir != _head_dir or _two_xl or not is_instance_valid(_snapped_media) or not TwoXlHeadTape.is_written(dir):
		return
	var lay := TwoXlHeadTape.layout(dir)
	_head_len = float(lay.get("side_len", 0.0))
	_head_lens = PackedFloat64Array(lay.get("lens", []))
	_head_ready = true
	_rebuild_tracks()
	_take_tape_place(_snapped_media)
	_log_event("the head reads track %d" % _head_key())
	if door == Door.SHUT and not _slot.is_parked() and not NetworkManager.is_active() and not is_playing:
		if tape_at_end():
			_log_event("the tape is at its end: not played (rewind it)")
		else:
			play()
	_update_status()


## The track the head reads: the answer key down (1 when none is).
func _head_key() -> int:
	return answer_down if answer_down >= 1 and answer_down <= 4 else 1


func _head_mode() -> bool:
	return not _two_xl and not _head_dir.is_empty()


func _rebuild_tracks() -> void:
	if _head_mode():
		_tracks = PackedStringArray([TwoXlHeadTape.track_file(_head_dir, _head_key())]) if _head_ready \
			else PackedStringArray()
		return
	super._rebuild_tracks()


## Where the tape stands on the facing side: from what a deck wrote on it (its track and time on this side, else its one
## place), as the decks read it.
func _take_tape_place(media: Node) -> void:
	if not _head_mode():
		super._take_tape_place(media)
		return
	_resume_at = 0.0
	_blank = -1.0
	if media == null or not ("tape_time" in media):
		return
	var track := int(media.get("tape_track"))
	var same := int(media.get("tape_side")) == _head_side if "tape_side" in media else _head_side == 0
	var t: float
	if same and track >= 0 and track <= _head_lens.size():
		t = TapeSides.time_of(_head_lens, track, maxf(0.0, float(media.get("tape_time"))))
	else:
		t = TapeSides.side_time(float(media.get("tape_progress")), _head_side, _head_len)
	_resume_at = clampf(t, 0.0, maxf(_head_len - 1.0, 0.0))
	_log_event("tape place: %.1f s into side %s" % [_resume_at, TapeSides.side_name(_head_side)])


## The tape's place written back as the decks write it (side, track and time on it, its one place), so a deck takes it
## up where the robot left it.
func _note_tape() -> void:
	if not _head_mode():
		super._note_tape()
		return
	var tape := _tape()
	if tape == null:
		return
	if not is_playing or _resume_at > 0.0:
		tape.set("tape_speed", 0.0)
		return
	var t := _vlc_time_sec()
	var at := TapeSides.locate(_head_lens, t)
	var blank := float(at["blank"])
	tape.set("tape_side", _head_side)
	tape.set("tape_track", int(at["track"]))
	tape.set("tape_time", blank if blank >= 0.0 else float(at["into"]))
	tape.set("tape_progress", TapeSides.pos_of(_head_side, t, _head_len))
	if "tape_minutes" in tape and _head_len > 0.0:
		tape.set("tape_minutes", _head_len / 30.0)
	var way := -1.0 if _head_side == 1 else 1.0
	tape.set("tape_speed", 0.0 if _paused and _scan_dir == 0 else way * (scan_speed * float(_scan_dir) if _scan_dir != 0 else 1.0))


## Another answer key down: the head reads that track from where the tape stands.
func _head_switch() -> void:
	if not _head_ready:
		return
	var t := _vlc_time_sec() if is_playing else _resume_at
	_rebuild_tracks()
	_log_event("the head reads track %d (%.1f s into the side)" % [_head_key(), t])
	if is_playing:
		var scan := _scan_dir
		_resume_at = t
		play()
		_scan_dir = scan
	else:
		_resume_at = t


## A music tape starts only behind a shut door.
func _autoplay_on_load() -> bool:
	return door == Door.SHUT


func _media_unloaded() -> void:
	if _two_xl:
		_two_xl = false
		_core.stop()
		_snapped_media = null
		_log_event("out (2-XL cassette)")
		NetworkManager.report_event(NetEvents.Event.EV_AUDIO_REMOVE, {"player": self})
		_set_lamps(0.0, 0.0)
		_update_status()
		return
	super._media_unloaded()
	_head_dir = ""
	_head_ready = false
	_head_lens = PackedFloat64Array()
	_head_len = 0.0
	_set_lamps(0.0, 0.0)


## Behind a shut door with a 2-XL cassette and power: the core loads it.
func _maybe_start() -> void:
	if not _two_xl or door != Door.SHUT or not _slot.has_media() or _slot.is_parked():
		return
	if _core.running:
		return
	if not mains_live():
		_log_event("a 2-XL cassette in, no power (%s)" % _mains.why_not())
		return
	if not TwoXlCore.installed():
		_notice("2-XL core missing", "The twixel core is not installed in %s." % CoreDownloadManager.default_cores_dir())
		return
	var rom := str(_snapped_media.get("rom_path"))
	_tape_secs = TwoXlCassette.tape_seconds(rom)
	_reel_at = -1.0
	_last_bar = -1.0
	_reel_dir = 1.0
	if not _core.start(rom):
		_notice("2-XL", "The cassette could not be started.")


## The core would not load the cassette (an MP3 it cannot read...): out it comes, the robot as it was.
func _on_core_refused(reason: String) -> void:
	_notice("This cassette does not play", reason)
	if _slot.has_media() and not _slot.is_parked():
		_slot.eject()


func _on_mains_changed(live: bool) -> void:
	super._on_mains_changed(live)
	if not live and _core and _core.running:
		_core.stop()
	elif live:
		_maybe_start()


# --- Keys ---

## REW and PLAY latch (DECK_LATCHING): a press of the key that is down lets it up and stops the tape.
func _on_play_pressed() -> void:
	if _deck_release("PlayButton"):
		return
	_set_deck_down("PlayButton")
	if _two_xl:
		if _mains_gate("PLAY") and _core.running:
			_core.tap_key("play")
		return
	if _head_mode() and not _head_ready:
		_log_event("PLAY: the head is still reading the tape's tracks; it plays when they are written")
		return
	super._on_play_pressed()


## STOP is momentary: it springs back (VRButton's own travel), lets REW / PLAY up and stops the tape.
func _on_stop_pressed() -> void:
	_set_deck_down("")
	_transport_stop()


func _on_rewind_pressed() -> void:
	if _deck_release("RewindButton"):
		return
	_set_deck_down("RewindButton")
	if _two_xl:
		if _mains_gate("REW") and _core.running:
			_core.tap_key("rew")
		return
	# A music tape rewinds from stop (REW takes PLAY's place, it does not review while playing).
	if is_playing and _scan_dir == 0:
		super._on_stop_pressed()
	super._on_rewind_pressed()


## `key` was the one down: it comes up, and a running key's tape stops. False when it was not down.
func _deck_release(key: String) -> bool:
	if deck_down != key:
		return false
	_set_deck_down("")
	_transport_stop()
	return true


func _transport_stop() -> void:
	if _two_xl:
		if _core.running:
			_core.tap_key("stop")
		return
	super._on_stop_pressed()


## `key` (REW or PLAY) down and the other up ("" both up). STOP never latches.
func _set_deck_down(key: String) -> void:
	deck_down = key
	_deck_ran = false
	for k: String in DECK_LATCHING:
		var b := get_node_or_null(k) as VRButton
		if b:
			b.set_latched_pressed(k == key)


## Whether the tape runs under the deck keys: the core's cassette moving, or a music tape playing.
func _tape_runs() -> bool:
	if _two_xl:
		return _core != null and _core.tape_moving()
	return is_playing


## A running key (PLAY, REW) comes up once the tape it ran has stopped by itself.
func _sync_deck_keys() -> void:
	if deck_down != "PlayButton" and deck_down != "RewindButton":
		return
	var runs := _tape_runs()
	if runs:
		_deck_ran = true
	elif _deck_ran and not (_two_xl and _core != null and _core.running):
		_log_event("the tape stopped: %s comes up" % deck_down)
		_set_deck_down("")


func _on_answer_pressed(n: int) -> void:
	_latch_answer(n)
	if _head_mode():
		_head_switch()
		return
	if not _two_xl or not _core.running:
		_log_event("answer %d: %s" % [n, "no 2-XL cassette playing" if not _two_xl else "the core is not running"])
		return
	_log_event("answer %d" % n)
	_core.set_answer(n, true)
	_answer_left[n - 1] = ANSWER_HOLD


## Answer `n`'s key down and the others up (the core picking one, or a press).
func _latch_answer(n: int) -> void:
	answer_down = n
	for i in _answer_buttons.size():
		_answer_buttons[i].set_latched_pressed(i + 1 == n)


## A 2-XL cassette's reels while the core runs it: on the core's tape position (its player bar), and between two of its
## steps turning at play speed (its MP3s' length), never more than a step away from where the core says it is. As in
## the deck: the reels show where the tape is and turn while it runs.
func _drive_reels(delta: float) -> void:
	var shell := _two_xl_shell()
	if shell == null or not _core.running or _core.tape < 0.0:
		return
	var bar := _core.tape
	var step := 1.0 / (TwoXlCore.BAR_X1 - TwoXlCore.BAR_X0)
	if _last_bar >= 0.0 and not is_equal_approx(bar, _last_bar):
		_reel_dir = signf(bar - _last_bar)
	_last_bar = bar
	if _reel_at < 0.0:
		_reel_at = bar
	if _core.tape_moving() and _reel_dir > 0.0 and _tape_secs > 0.0:
		_reel_at += delta / _tape_secs
	else:
		_reel_at = bar
	_reel_at = clampf(_reel_at, bar - step, bar + step)
	shell.follow = clampf(_reel_at, 0.0, 1.0)


func _two_xl_shell() -> CompactCassette:
	var cart := _snapped_media as RetroCartridge
	return cart.tape_shell() if _two_xl and is_instance_valid(cart) else null


# --- The door ---

func _spring_open() -> void:
	if _door_latch.is_latched_closed():
		_log_event("the door springs open")
		_door_latch.open()
	_check_door()
	_sync_zone()


## Open the door as a hand would (remove_media, a remote's eject): it unlatches, and the tape stops and is let out.
func open_door() -> void:
	_spring_open()


## The door came unlatched (a hand took hold of it, or open_door): what played stops, a 2-XL cassette is unloaded and a
## music tape parked in the door (it lies there to take), the deck keys come up.
func _check_door() -> void:
	var shut := door == Door.SHUT
	if shut == _was_shut:
		return
	_was_shut = shut
	if shut or _slot == null:
		return
	_log_event("the door is opened")
	_set_deck_down("")
	if _slot.has_media() and not _slot.is_parked():
		_slot.eject()          # stops what plays (removed); the tape stays in the open door (_ride_media)


## The door's latch reports: latched shut (a hand pushed it home, or a restore), or swinging. Shut over a tape, the
## tape is taken in and plays; open, the empty door takes a tape.
func _on_door_swung(_deg: float) -> void:
	_check_door()
	_sync_zone()
	if door != Door.SHUT or _slot == null:
		return
	_log_event("the door is shut")
	if _slot.is_parked():
		_slot.reload()
	_door_shut()


## A tape goes in only onto the open, empty door, swung out past half way.
func _sync_zone() -> void:
	if _media_slot and _slot:
		_media_slot.enabled = door == Door.OPEN and door_angle > float(_body.DOOR_OPEN_DEG) * 0.5 \
			and not _slot.has_media()


## Shut over a tape: it plays (a 2-XL cassette through the core, a music tape from where it stood).
func _door_shut() -> void:
	if not _slot.has_media() or _slot.is_parked():
		return
	_slot.set_media_interactive(false)
	if _two_xl:
		_maybe_start()
	elif _head_mode() and not _head_ready:
		_log_event("shut: the head is still reading the tape's tracks")
	elif not is_playing and not NetworkManager.is_active():
		if tape_at_end():
			_log_event("the tape is at its end: not played (rewind it)")
		else:
			play()


func _process(delta: float) -> void:
	super._process(delta)
	_check_door()
	if door == Door.OPEN and not _media_slot.enabled and not _slot.has_media() \
			and door_angle > float(_body.DOOR_OPEN_DEG) * 0.5:
		_sync_zone()
	_drive_reels(delta)
	_sync_deck_keys()
	for i in 4:
		if _answer_left[i] > 0.0:
			_answer_left[i] -= delta
			if _answer_left[i] <= 0.0 and not _answer_buttons[i].is_held():
				_core.set_answer(i + 1, false)
			elif _answer_left[i] <= 0.0:
				_answer_left[i] = 0.02
	if not _two_xl:
		# A music tape: the eyes while it runs, the mouth on its level.
		var running := is_playing and not _paused
		var level := clampf(maxf(levels.x, levels.y) * 3.0, 0.0, 1.0) if running else 0.0
		_set_lamps(1.0 if running else 0.0, lerpf(_mouth, level, minf(1.0, delta * 18.0)))


func _set_lamps(e: float, m: float) -> void:
	_eyes = e
	_mouth = m
	if _parts.is_empty():
		return
	(_parts["eye_mat"] as StandardMaterial3D).emission_energy_multiplier = e * 3.0
	(_parts["mouth_mat"] as StandardMaterial3D).emission_energy_multiplier = m * 3.0
	(_parts["eye_glow_mat"] as ShaderMaterial).set_shader_parameter("level", e)
	(_parts["mouth_glow_mat"] as ShaderMaterial).set_shader_parameter("level", m)
	# Off, a lamp is not seen at all (behind the black visor, in the speaker hole); lit, it glows through.
	for eye: Node3D in _parts["eye_lamps"]:
		eye.visible = e > 0.01
	(_parts["mouth_lamp"] as Node3D).visible = m > 0.01


## The lamps' levels (eyes, mouth), 0..1.
func lamps() -> Vector2:
	return Vector2(_eyes, _mouth)


func is_two_xl_playing() -> bool:
	return _two_xl and _core != null and _core.running


func _notice(title: String, text: String) -> void:
	if not is_inside_tree():
		return
	if not is_instance_valid(_toast):
		_toast = AchievementToast.attach_to_machine(self)
	if _toast != null:
		_toast.show_notice("2-XL", title, text)


func _exit_tree() -> void:
	if _core:
		_core.stop()
	super._exit_tree()


# --- The deck contract ---

func restore_media(media: Node3D, _yaw: float = 0.0, side_out: int = 0) -> void:
	if _slot:
		_slot.restore(media, 0.0, side_out)


## A music tape is read by the head (one whole-side file a track, TwoXlHeadTape), a 2-XL cassette is the core's: neither
## is laid out by sides in the base player.
func plays_sides() -> bool:
	return not _two_xl and not _head_mode()


func _seated_side() -> int:
	return _slot.seated_side if _slot else 0


func _side_length(a_s: float, b_s: float) -> float:
	var minutes := TapeSides.tape_minutes(a_s, b_s)
	var tape := _tape()
	if tape != null and "tape_minutes" in tape:
		tape.set("tape_minutes", minutes)
	return TapeSides.side_s(minutes)


func remove_media() -> void:
	if _slot and _slot.has_media() and not _slot.is_parked():
		open_door()


func remote_can_eject() -> bool:
	return true


func remote_eject() -> void:
	open_door()


func remote_level_knob() -> VRKnob:
	return get_node_or_null("LevelKnob") as VRKnob


func has_own_speaker() -> bool:
	return true


func has_track_skip() -> bool:
	return false


## A music tape winds back on REW (the robot has no FF key): the base winds only where has_scan() says so.
func has_scan() -> bool:
	return true


func remote_cell_enabled(id: String) -> bool:
	if id == "ff":
		return false
	return super.remote_cell_enabled(id)


func _tape() -> Node:
	return null if _two_xl else super._tape()


## The door's spring lid.
func door_latch() -> VRSpringLatchedHinge:
	return _door_latch


func is_door_open() -> bool:
	return door != Door.SHUT


func _log_tag() -> String:
	return "2-XL"


func deck_save_type() -> String:
	return "two_xl_%s%s" % [model_id, "" if language == "en" else "_" + language]
