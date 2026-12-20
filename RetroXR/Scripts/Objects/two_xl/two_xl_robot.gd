## TwoXlRobot — the Tiger 2-XL talking robot (docs/dev/2-xl.md): a cassette player with a face.
##
## It takes two kinds of tape in the door on its chest (TwoXlCassette.ACCEPTS):
##   - a 2-XL cassette (a `2-xl` ROM, four MP3 tracks): played by the twixel core (TwoXlCore). The four
##     answer keys on its base reach the core, as do PLAY / STOP / REW; its eyes and mouth are the
##     core's own lamps, read off the core's picture.
##   - a music cassette (AudioCassette): played as the cassette deck plays it (RetroAudioPlayer, VLC):
##     PLAY / STOP / REW work, the answer keys do nothing, the eyes are lit while the tape runs and the
##     mouth follows the sound's level.
## Anything else is refused at the door (the zone's filter) and stays in the hand.
##
## The door is hinged at its bottom and the cassette lies in it, side A out. EJECT lets the door spring
## open (a latch let go: it falls forward past DOOR_OPEN_DEG, bounces and settles there) with the tape in
## it, and whatever plays stops. A tape let go over the open door lies in it; a press on the door shuts
## it (and plays). The door's angle, the tape's state in the MediaSlot and what plays move together:
## only a shut door with a tape in it plays.
##
## It runs on four AA cells in its base (BatteryBay), and its PHONES jack on the base takes headphones.
class_name TwoXlRobot
extends RetroAudioPlayer

enum Door { SHUT, OPENING, OPEN, CLOSING }

## Which robot this is (TwoXlCassette.ACCEPTS): only the Tiger is built.
@export var model_id := "tiger"

## The spring that throws the door open: stiffness (1/s^2) and damping (1/s). Under-damped, so the door
## overshoots its stop a little and settles, as a sprung door does.
const SPRING_K := 220.0
const SPRING_C := 14.0
## The door's stop past its rest (degrees): a swing that reaches it bounces back off it.
const DOOR_STOP_DEG := 6.0
## A shutting door is pushed by a hand: a steady swing (degrees a second).
const CLOSE_RATE := 260.0
const BATTERY_BAY := {"size": "AA", "count": 4, "along": "x", "at": [0.0, 0.0]}
const BATTERY_COVER := "two_xl_battery_cover"
## How long a press of an answer key is held at the core at least (s): it sees the edge.
const ANSWER_HOLD := 0.12

var door := Door.SHUT
## The door's angle (degrees, 0 shut) and its speed.
var door_angle := 0.0
var _door_speed := 0.0
var _door_goal := 0.0

var _slot: MediaSlot = null
var _parts: Dictionary = {}
var _hinge: Node3D = null
var _core: TwoXlCore = null
## The tape is a 2-XL cassette the core plays (else a music cassette, or none).
var _two_xl := false
var _answer_left := [0.0, 0.0, 0.0, 0.0]
var _answer_buttons: Array[VRButton] = []
var _toast: Node = null
var _refused_at := {}
var _eyes := 0.0
var _mouth := 0.0


func _init() -> void:
	super._init()
	_build_body()


## The body and every key, made before _ready so the base finds its buttons.
func _build_body() -> void:
	var model := Node3D.new()
	model.name = "Model"
	add_child(model)
	_parts = TwoXlTigerModel.build(model)
	_hinge = _parts["door_hinge"]
	var keys: Dictionary = _parts["keys"]
	# The keys are the robot's own children (the base looks them up by name); the door's press target rides the door.
	for key_name: String in TwoXlTigerModel.DECK_KEYS:
		_make_button(key_name, keys[key_name], Vector3.DOWN, self)
	for i in 4:
		_answer_buttons.append(_make_button("Answer%d" % (i + 1), keys["Answer%d" % (i + 1)], Vector3.FORWARD, self))
	var face := _parts["door_face"] as MeshInstance3D
	var door_btn := _make_button("DoorButton", face, Vector3.FORWARD, _hinge)
	door_btn.depress_depth = 0.0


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
	shape.size = (cap.mesh as BoxMesh).size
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
	(get_node("EjectButton") as VRButton).button_pressed.connect(_on_eject_pressed)
	door_button().button_pressed.connect(_on_door_pressed)
	for i in 4:
		_answer_buttons[i].button_pressed.connect(_on_answer_pressed.bind(i + 1))
	# The voice of a music tape comes from the speaker in its head, a single small cone.
	if _emitter:
		_emitter.position = (_parts["speaker"] as Node3D).position
		_emitter.speaker_separation = 0.01
	var jack := get_node_or_null("PhonesOut") as Node3D
	if jack:
		jack.position = TwoXlTigerModel.phones_at()
	_dress_wheel()
	_fit_boxes()
	_set_door_angle(0.0)
	_set_lamps(0.0, 0.0)
	var nl := get_node_or_null("NameLabel") as Label3D
	if nl:
		nl.visible = false
	print("[2-XL] %s: a %s robot, the core %s" % [name, model_id.capitalize(),
		"installed" if TwoXlCore.installed() else "NOT installed (%s)" % CoreDownloadManager.default_cores_dir()])
	# A robot spawned from the menu comes with its cells in, as a power brick does.
	if is_in_group("spawned"):
		(func() -> void: print("[2-XL] %s: came with its cells in (%d)" % [name, BatteryBay.fill(self)])).call_deferred()


## The body's and the pointer's boxes, one per block of the body (TwoXlTigerModel.collision_boxes): the keys stand
## out of them, so a hand and the pointer reach them.
func _fit_boxes() -> void:
	var boxes := TwoXlTigerModel.collision_boxes()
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
	return TwoXlTigerModel.collision_boxes()


## VOLUME: the thumbwheel on its right side, a VRKnob setting the output level (a music tape's and the core's).
func _dress_wheel() -> void:
	var knob := get_node_or_null("LevelKnob") as VRKnob
	if knob == null:
		return
	knob.position = TwoXlTigerModel.wheel_at()
	knob.basis = Basis(Vector3.UP, PI * 0.5)     # its +Z out of the robot's right side
	(knob.get_node("KnobPivot") as Node3D).add_child(_parts["wheel"])
	knob.value_changed.connect(_on_level)
	_on_level(knob.value)


func _on_level(v: float) -> void:
	set_output_level(v)
	if _core:
		_core.volume = v


## Four AA cells in a bay cut into the base's floor.
func _build_supply() -> PowerInput:
	var body := _parts.get("base_body") as MeshInstance3D
	if body != null:
		var box := body.transform * body.get_aabb()
		var seats := BatteryBay.build(get_node("Model"), box, BATTERY_BAY, BATTERY_COVER, TwoXlTigerModel.CREAM, body)
		print("[2-XL] %s: battery bay built, %d AA seats" % [name, seats])
	var supply := PowerInput.on(self)
	supply.label = "2-XL (%s)" % name
	return supply


## The door bay: a MediaSlot whose zone rides on the door (so does the tape lying in it), driven by the door.
func _setup_loader() -> void:
	_media_slot.reparent(_hinge, false)
	_media_slot.transform = Transform3D(Basis(), TwoXlTigerModel.SEAT_IN_DOOR)
	_media_slot.snap_require = CompactCassette.GROUP
	_media_slot.snap_filter = _accepts
	_slot = MediaSlot.new()
	_slot.name = "DoorSlot"
	_slot.host = self
	_slot.slot = _media_slot
	_slot.insert_depth = 0.0
	_slot.media_local_basis = TwoXlTigerModel.SEAT_BASIS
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
		_set_door(Door.SHUT, 0.0)
		_slot.end_ride()
		return
	if not to_seat:
		_spring_open()
		_slot.end_ride()
		return
	if door == Door.CLOSING or door == Door.SHUT:
		# A reload (the door being pushed shut over a parked tape).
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
	super._media_loaded(media)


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

func _on_eject_pressed() -> void:
	_log_event("pressed EJECT")
	if door != Door.SHUT:
		_log_event("EJECT: the door is already open")
		return
	if _slot.has_media() and not _slot.is_parked():
		_slot.eject()          # stops what plays (removed), the door springs open with the tape (_ride_media)
	else:
		_spring_open()


## A press on the door: an open door is pushed shut (over the tape in it, if any); a shut one does nothing
## (only EJECT opens it, as the latch holds it).
func _on_door_pressed() -> void:
	if door == Door.OPEN or door == Door.OPENING:
		_log_event("pushed the door shut")
		_set_door(Door.CLOSING, 0.0)
		if _slot.is_parked():
			_slot.reload()
		_slot.set_media_interactive(false)


func _on_play_pressed() -> void:
	if _two_xl:
		if _mains_gate("PLAY") and _core.running:
			_core.tap_key("play")
		return
	super._on_play_pressed()


func _on_stop_pressed() -> void:
	if _two_xl:
		if _core.running:
			_core.tap_key("stop")
		return
	super._on_stop_pressed()


func _on_rewind_pressed() -> void:
	if _two_xl:
		if _mains_gate("REW") and _core.running:
			_core.tap_key("rew")
		return
	super._on_rewind_pressed()


func _on_answer_pressed(n: int) -> void:
	if not _two_xl or not _core.running:
		_log_event("answer %d: %s" % [n, "no 2-XL cassette playing" if not _two_xl else "the core is not running"])
		return
	_log_event("answer %d" % n)
	_core.set_answer(n, true)
	_answer_left[n - 1] = ANSWER_HOLD


# --- The door ---

func _spring_open() -> void:
	_log_event("the door springs open")
	_set_door(Door.OPENING, 0.0)


func _set_door(state: Door, speed: float) -> void:
	door = state
	_door_speed = speed
	match state:
		Door.SHUT:
			_set_door_angle(0.0)
		Door.OPEN:
			_set_door_angle(TwoXlTigerModel.DOOR_OPEN_DEG)
	_sync_zone()


func _set_door_angle(deg: float) -> void:
	door_angle = deg
	if _hinge:
		_hinge.rotation = Vector3(deg_to_rad(deg), 0.0, 0.0)


## A tape goes in only onto the open, still, empty door.
func _sync_zone() -> void:
	if _media_slot and _slot:
		_media_slot.enabled = door == Door.OPEN and not _slot.has_media()


## The door's motion, `delta` seconds of it (from _process; tests call it with explicit seconds).
func step_door(delta: float) -> void:
	match door:
		Door.OPENING:
			var goal := TwoXlTigerModel.DOOR_OPEN_DEG
			var acc := SPRING_K * (goal - door_angle) - SPRING_C * _door_speed
			_door_speed += acc * delta
			var next := door_angle + _door_speed * delta
			if next > goal + DOOR_STOP_DEG:
				next = goal + DOOR_STOP_DEG
				_door_speed = -_door_speed * 0.3
			_set_door_angle(next)
			if absf(goal - door_angle) < 0.3 and absf(_door_speed) < 4.0:
				_set_door(Door.OPEN, 0.0)
				_log_event("the door is open")
		Door.CLOSING:
			_set_door_angle(maxf(0.0, door_angle - CLOSE_RATE * delta))
			if door_angle <= 0.0:
				_set_door(Door.SHUT, 0.0)
				_log_event("the door is shut")
				_door_shut()


## Shut over a tape: it plays (a 2-XL cassette through the core, a music tape from where it stood).
func _door_shut() -> void:
	if not _slot.has_media() or _slot.is_parked():
		return
	_slot.set_media_interactive(false)
	if _two_xl:
		_maybe_start()
	elif not is_playing and not NetworkManager.is_active():
		if tape_at_end():
			_log_event("the tape is at its end: not played (rewind it)")
		else:
			play()


func _process(delta: float) -> void:
	super._process(delta)
	step_door(delta)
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


## A music tape plays the side facing out; a 2-XL cassette is the core's (it has one side here).
func plays_sides() -> bool:
	return not _two_xl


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
		_on_eject_pressed()


func remote_can_eject() -> bool:
	return true


func remote_eject() -> void:
	_on_eject_pressed()


func remote_level_knob() -> VRKnob:
	return get_node_or_null("LevelKnob") as VRKnob


func has_own_speaker() -> bool:
	return true


func has_track_skip() -> bool:
	return false


func _tape() -> Node:
	return null if _two_xl else super._tape()


## The press target over the door's face (it rides the door).
func door_button() -> VRButton:
	return _hinge.get_node("DoorButton") as VRButton


func is_door_open() -> bool:
	return door != Door.SHUT


func _log_tag() -> String:
	return "2-XL"


func deck_save_type() -> String:
	return "two_xl_%s" % model_id
