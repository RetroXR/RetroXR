## Boombox — the RETRO XR boomboxes (RetroXR-models generic/bedroom-decor): a cassette player with speakers of its own,
## and on the CD one a CD player beside it. One scene each (Scenes/Objects/decor/boombox_*.tscn) on this one script;
## what a boombox has is what its scene has a node for (DiscSlot, FunctionKnob, BalanceKnob, PauseButton).
##
## TWO MEDIA, ONE TRANSPORT. The base (RetroAudioPlayer) plays one medium. A cassette and a CD can both be in; `_src`
## says which of them the base has (select()), and turning FUNCTION, or a key of the other half, stops the one and hands
## the base the other. A tape keeps its place meanwhile, as in any deck.
##
## THE KEYS are a portable's own. PLAY stays down while the tape runs, REW / FF while it winds, PAUSE until it is pressed
## again; STOP on a tape that is not running opens the cassette door (STOP/EJECT), and closes it again. OPEN lifts the CD
## lid, which stops the disc. PLAY with the door or the lid open shuts it first. Nothing plays by being put in.
##
## It has no line out: its sound comes out of its own speakers, wherever it is carried (the red one has a single
## speaker, so one voice with both channels in it). It runs on the cells in its bay or on a Power Cord in the inlet on
## its back (docs/dev/power.md); the doors are springs and open without either.
class_name Boombox
extends RetroAudioPlayer

const TAPE := 0
const CD := 1
const TAG := "Boombox"
## The model's key for each scene button.
const KEYS := {"PlayButton": "ButtonPlay", "RewindButton": "ButtonRewind", "FastForwardButton": "ButtonFastForward",
	"StopButton": "ButtonStop", "PauseButton": "ButtonPause", "PrevButton": "ButtonCdPrev", "CdPlayButton": "ButtonCdPlay",
	"NextButton": "ButtonCdNext", "CdStopButton": "ButtonCdStop", "OpenButton": "ButtonOpen"}
## How far a piano key goes down, and a round button.
const KEY_TRAVEL := 0.004
const BUTTON_TRAVEL := 0.0015
## The cover socket's id (CoverSlots): saved.
const BATTERY_COVER := "battery"
## A disc's center over DiscSeat (what its underside lies on): half its 4 mm.
const DISC_LIFT := 0.002
## A playing disc's turn, rad/s, clockwise from above.
const DISC_RATE := 20.0
## The LCD: ink, and the ghost of a segment that is off.
const LCD_BACK := Color(0.47, 0.53, 0.42)
const LCD_INK := Color(0.04, 0.05, 0.05)
const LCD_GHOST := Color(0.43, 0.49, 0.39)

## The model's contract.
@export_file("*.json") var contract_path := ""
## The type the scene is saved and spawned as.
@export var type_id := ""

var _contract: Dictionary = {}
var _model: ApplianceModel = null
var _slot: MediaSlot = null
var _drawer: HingeDrawer = null
var _tray: MediaTray = null
var _volume: VRKnob = null
var _balance: VRKnob = null
var _function: VRKnob = null
var _lcd: VfdDisplay = null
var _lcd_key := ""
var _lid_shapes: Array[CollisionShape3D] = []

var _src := TAPE
var _tape_in: AudioCassette = null
var _disc_in: AudioDisc = null
## A source is changing hands: the medium has not moved, so the peers are told nothing.
var _handing_over := false
## PLAY was pressed with the door or the lid open: it plays once that is shut.
var _play_when_shut := false


func _ready() -> void:
	# After the cassette's own shell has turned its hubs this frame (CassettePlayer).
	process_priority = 1
	add_to_group("spawned")
	_contract = DeckFace.contract(contract_path, TAG)
	super()
	add_to_group("boombox")
	# The base wired the keys to the transport; a boombox's do a little more.
	_rewire(_play_button, _on_play_pressed, _on_tape_key.bind("PLAY", _on_play_pressed))
	_rewire(_stop_button, _on_stop_pressed, _on_stop_eject_key)
	_rewire(_rewind_button, _on_rewind_pressed, _on_tape_key.bind("REW", _on_rewind_pressed))
	_rewire(_ff_button, _on_ff_pressed, _on_tape_key.bind("FF", _on_ff_pressed))
	_rewire(_prev_button, _on_prev_pressed, _on_cd_key.bind("PREV", _on_prev_pressed))
	_rewire(_next_button, _on_next_pressed, _on_cd_key.bind("NEXT", _on_next_pressed))
	if _tray != null:
		(get_node("CdPlayButton") as VRButton).button_pressed.connect(_on_cd_play_key)
		(get_node("CdStopButton") as VRButton).button_pressed.connect(_on_cd_stop_key)
		(get_node("OpenButton") as VRButton).button_pressed.connect(_on_open_key)
	_sync_keys()


static func _rewire(button: VRButton, was: Callable, now: Callable) -> void:
	if button == null:
		return
	button.button_pressed.disconnect(was)
	button.button_pressed.connect(now)


# --- Building it -------------------------------------------------------------------------------------------------------

func _setup_loader() -> void:
	_name_label.visible = false
	_model = get_node_or_null("Model") as ApplianceModel
	if _contract.is_empty() or _model == null or _model.levels.is_empty():
		push_warning("[%s] %s: no contract or no model (%s); it has no doors" % [TAG, name, contract_path])
		return
	_build_body()
	for i in range(1, _model.levels.size()):
		for m in _model.levels[i].find_children("*", "MeshInstance3D", true, false):
			m.add_to_group("outline_exclude")
	for button_name: String in KEYS:
		var b := get_node_or_null(button_name) as VRButton
		if b != null:
			var piano := button_name in ["PlayButton", "RewindButton", "FastForwardButton", "StopButton", "PauseButton"]
			_model.adopt_button(b, KEYS[button_name], KEY_TRAVEL if piano else BUTTON_TRAVEL)
	_build_tape_door()
	if has_node("DiscSlot"):
		_build_cd_lid()
	_volume = _dress_knob("VolumeKnob", set_output_level)
	_balance = _dress_knob("BalanceKnob", func(_v: float) -> void: _apply_channel_gains())
	_function = _dress_knob("FunctionKnob", _on_function)
	_build_lcd()
	if _volume != null:
		output_level = _volume.value


## Solid as the contract's boxes; taken by a pointer where it is drawn: the case's own faces, so a key on its rounded
## brow is met before a box round the whole of it would be, and the battery bay is open to a ray once its cover is off.
func _build_body() -> void:
	var size: Array = _contract["size"]
	var n := 0
	for row: Dictionary in _contract.get("collision", []):
		var col := CollisionShape3D.new()
		col.name = "Part%d" % n
		var box := BoxShape3D.new()
		box.size = _vec(row["size"])
		col.shape = box
		col.position = _vec(row["centre"])
		add_child(col)
		if str(row["name"]) == "CDLid":
			_lid_shapes.append(col)
		n += 1
	# Weighted low: its cells and its transformer are at the bottom.
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, float(size[1]) * 0.25, 0.0)
	set_meta(InteractionResolver.POINTER_BY_AREA, true)
	var area := get_node("PointerArea") as CollisionObject3D
	for part_name: String in ["Body", "Detail", "Handle", "CDLid"]:
		var part := _model.part(part_name) as MeshInstance3D
		if part == null or part.mesh == null:
			continue
		var col := CollisionShape3D.new()
		col.name = "Drawn%s" % part_name
		col.shape = MeshArraysCache.trimesh_shape(part.mesh)
		area.add_child(col)
		col.transform = area.global_transform.affine_inverse() * part.global_transform
		if part_name == "CDLid":
			_lid_shapes.append(col)


static func _vec(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _build_tape_door() -> void:
	_slot = MediaSlot.new()
	_slot.host = self
	_slot.slot = _media_slot
	add_child(_slot)
	_slot.inserted.connect(_on_tape_in)
	_slot.removed.connect(_on_tape_out)
	_drawer = HingeDrawer.new()
	_drawer.name = "Door"
	_drawer.host = self
	_drawer.model = _model
	_drawer.slot = _slot
	_drawer.zone = _media_slot
	_drawer.seat_part = "TapeSeat"
	_drawer.door_part = "CassetteDoor"
	_drawer.open_deg = float((_contract["cassette_door"] as Dictionary)["open_deg"])
	_drawer.tag = TAG
	add_child(_drawer)
	_drawer.setup()


func _build_cd_lid() -> void:
	var zone := get_node("DiscSlot") as XRToolsSnapZone
	# DiscSeat's own +Z is up; a disc's is +Y, so only its place is taken.
	zone.position = _model.part_transform("DiscSeat", self).origin
	var pivot := Node3D.new()
	pivot.name = "CdLidPivot"
	add_child(pivot)
	pivot.position = _model.part_transform("CDLid", self).origin
	_model.attach_part("CDLid", pivot)
	_tray = MediaTray.new()
	_tray.name = "Lid"
	_tray.host = self
	_tray.slot = zone
	_tray.seat_offset = Vector3(0.0, DISC_LIFT, 0.0)
	_tray.lid_pivot = pivot
	_tray.lid_open_deg = float((_contract["cd_lid"] as Dictionary)["open_deg"])
	add_child(_tray)
	_tray.loaded.connect(_on_disc_in)
	_tray.unloaded.connect(_on_disc_out)
	_tray.opened.connect(_on_lid.bind(true))
	_tray.closed.connect(_on_lid.bind(false))


func _on_lid(open: bool) -> void:
	# Open, the well is what is there.
	for s in _lid_shapes:
		s.set_deferred("disabled", open)
	print("[%s] %s: CD lid %s" % [TAG, name, "open" if open else "shut"])


## The scene's knob `part_name` onto the model's: every level's cap on its pivot, its box the cap. Null when this
## boombox has none.
func _dress_knob(part_name: String, changed: Callable) -> VRKnob:
	var knob := get_node_or_null(part_name) as VRKnob
	if knob == null:
		return null
	if _model.part(part_name) == null:
		push_warning("[%s] %s: the model has no %s" % [TAG, name, part_name])
		return null
	# One with stops is felt going into them.
	knob.haptics = knob.detents > 0
	knob.transform = _model.part_transform(part_name, self)
	var pivot := knob.get_node("KnobPivot") as Node3D
	var turned := pivot.rotation
	pivot.rotation = Vector3.ZERO
	_model.attach_part(part_name, pivot)
	for i in pivot.get_child_count():
		pivot.get_child(i).name = "ModelLevel%d" % i
	ApplianceModel.fit_box(knob.get_node("CollisionShape3D") as CollisionShape3D,
		ApplianceModel.node_bounds(pivot.get_child(0), knob))
	pivot.rotation = turned
	knob.value_changed.connect(changed)
	return knob


func _build_lcd() -> void:
	var panel := _model.part("Display") as MeshInstance3D
	if panel == null:
		return
	var ab := panel.mesh.get_aabb()
	_lcd = VfdDisplay.new()
	_lcd.name = "Lcd"
	_lcd.size_m = Vector2(ab.size.x, ab.size.y)
	_lcd.px_per_mm = 8.0
	_lcd.painter = _paint_lcd
	_lcd.transform = _model.part_transform("Display", self).translated_local(Vector3(0.0, 0.0, 0.0002))
	add_child(_lcd)
	# An LCD gives no light: lit by the room, as the case round it is.
	var mat := _lcd.screen().material_override as StandardMaterial3D
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	# Matte: a shine on so small a panel hides the figures.
	mat.roughness = 0.8
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED


## The cells in the bay, or a cord in the inlet.
func _hook_up_power() -> PowerInput:
	var input := ApplianceMains.hook_up_inlet(self, _model, "c8")
	if _contract.is_empty():
		return input
	var out := _vec((_contract["battery"] as Dictionary)["cover_out"])
	var part := _model.part("BatteryCover") as MeshInstance3D
	# The cover in the slot is LOD0's at every distance, so the far levels' go.
	for p in _model.parts("BatteryCover"):
		if p != part:
			p.visible = false
	var zone := CoverSlots.shell_cover(part, BATTERY_COVER, out) if part != null else null
	if zone == null:
		push_warning("[%s] %s: no battery cover slot" % [TAG, name])
	else:
		zone.has_picked_up.connect(_on_cover_seated.bind(out))
	var seats := CellSlots.build_seats(_model.levels[0])
	print("[%s] %s: %d %s cells or a cord, %s" % [TAG, name, seats.size(), (_contract["battery"] as Dictionary)["cell"],
		"CD and cassette" if _tray != null else "cassette"])
	return input


## The cover went on: one nothing has dressed yet wears the model's own.
func _on_cover_seated(what: Node3D, out: Vector3) -> void:
	var cover := what as PortCover
	var part := _model.part("BatteryCover") as MeshInstance3D
	if cover == null or part == null or cover.has_node("Shell"):
		return
	var copy := part.duplicate() as MeshInstance3D
	part.get_parent().add_child(copy)
	copy.transform = part.transform
	CoverSlots.wear(cover, copy, out)


# --- Sound -------------------------------------------------------------------------------------------------------------

func _speaker_spread() -> float:
	if _model == null or _model.part("SpeakerL") == null:
		return 0.0
	return _model.part_transform("SpeakerL", self).origin.distance_to(_model.part_transform("SpeakerR", self).origin)


func _setup_audio() -> void:
	super()
	if _model == null:
		return
	if _model.part("SpeakerL") != null:
		_emitter.position = (_model.part_transform("SpeakerL", self).origin + _model.part_transform("SpeakerR", self).origin) * 0.5
	elif _model.part("Speaker") != null:
		_emitter.position = _model.part_transform("Speaker", self).origin


## VOLUME on both, BALANCE taking one side down as it is turned to the other.
func _apply_channel_gains() -> void:
	if _emitter == null:
		return
	var b := _balance.value if _balance != null else 0.5
	_emitter.set_channel_gains(minf(1.0, 2.0 * (1.0 - b)) * output_level, minf(1.0, 2.0 * b) * output_level)


# --- Two media, one transport ------------------------------------------------------------------------------------------

## The cassette in the closed door, or null (one standing in the open door is out).
func tape_in() -> AudioCassette:
	return _tape_in if is_instance_valid(_tape_in) else null


func disc_in() -> AudioDisc:
	return _disc_in if is_instance_valid(_disc_in) else null


func tape_side() -> int:
	return _slot.seated_side if _slot != null else 0


func disc_yaw() -> float:
	return _tray.seat_yaw() if _tray != null else 0.0


## Which half plays, TAPE or CD.
func source() -> int:
	return _src


## Give the transport to the cassette or the CD: what was playing stops, and FUNCTION turns to it.
func select(which: int) -> void:
	if _tray == null:
		which = TAPE
	if which == _src:
		return
	_play_when_shut = false
	_let_go()
	_src = which
	_log_event("FUNCTION: %s" % ("CD" if which == CD else "TAPE"))
	if _function != null and not _function.is_held():
		_function.set_value(float(which))
	var there: Node3D = disc_in() if which == CD else tape_in()
	if there != null:
		_handing_over = true
		_media_loaded(there)
		_handing_over = false
	_update_status()


## The base lets go of the medium it has, which stays where it is; a tape keeps its place on it.
func _let_go() -> void:
	stop()
	var tape := _tape()
	if tape != null:
		tape.set("tape_speed", 0.0)
	_snapped_media = null
	album_path = ""
	_tracks = PackedStringArray()
	_lens = PackedFloat64Array()
	_side_len = 0.0
	_track_idx = 0
	_resume_at = 0.0
	_blank = -1.0


func _on_function(v: float) -> void:
	select(CD if v >= 0.5 else TAPE)


func _on_tape_in(media: Node3D) -> void:
	_tape_in = media as AudioCassette
	if _src == TAPE:
		_media_loaded(media)
	else:
		_log_event("a cassette in, side %s; FUNCTION is on CD" % TapeSides.side_name(tape_side()))
		_report_inserted(media)


func _on_tape_out() -> void:
	_tape_in = null
	if _src == TAPE:
		_media_unloaded()
	else:
		_report_out("tape")


func _on_disc_in(media: Node3D) -> void:
	_disc_in = media as AudioDisc
	if _src == CD:
		_media_loaded(media)
	else:
		_log_event("a CD in; FUNCTION is on TAPE")
		_report_inserted(media)


func _on_disc_out() -> void:
	_disc_in = null
	if _src == CD:
		_media_unloaded()
	else:
		_report_out("cd")


func _report_inserted(media: Node3D) -> void:
	if _handing_over:
		return
	var cassette := media is AudioCassette
	NetworkManager.report_event(NetEvents.Event.EV_AUDIO_INSERT, {"player": self, "media": media,
		"yaw": 0.0 if cassette else disc_yaw(), "side": tape_side() if cassette else 0})


func _report_removed() -> void:
	_report_out("cd" if _src == CD else "tape")


func _report_out(medium: String) -> void:
	NetworkManager.report_event(NetEvents.Event.EV_AUDIO_REMOVE, {"player": self, "medium": medium})


## Nothing plays by being put in: a portable has a PLAY key.
func _autoplay_on_load() -> bool:
	return false


func plays_sides() -> bool:
	return _src == TAPE


func _seated_side() -> int:
	return tape_side()


## The shortest standard cassette that holds the longer side, as on the cassette deck.
func _side_length(a_s: float, b_s: float) -> float:
	var minutes := TapeSides.tape_minutes(a_s, b_s)
	var tape := _tape()
	if tape != null and "tape_minutes" in tape:
		tape.set("tape_minutes", minutes)
	return TapeSides.side_s(minutes)


func media_seat_yaw() -> float:
	return disc_yaw() if _src == CD else 0.0


## A cassette or a CD, each into its own half (a save, a peer).
func restore_media(media: Node3D, yaw: float = 0.0, side_out: int = 0) -> void:
	if media is AudioCassette and _slot != null:
		if _slot.get_media() == media and _slot.is_parked():
			_slot.reload()                       # it stands in the open door: the door shuts on it
		else:
			_slot.restore(media, 0.0, side_out)
	elif media is AudioDisc and _tray != null:
		_tray.restore(media, yaw)
	else:
		push_warning("[%s] %s: %s does not go in here" % [TAG, name, media])


func remove_media() -> void:
	remove_medium("cd" if _src == CD else "tape")


## Take out "tape" or "cd", as a peer did.
func remove_medium(medium: String) -> void:
	if medium == "cd" and _tray != null:
		_tray.release()
	elif medium == "tape" and _slot != null:
		_slot.eject()


func deck_save_type() -> String:
	return type_id


func _log_tag() -> String:
	return TAG


# --- The keys ----------------------------------------------------------------------------------------------------------

## A key of the half that is not playing takes the transport first. In a session the host does, told before the key's
## own command.
func _use(which: int) -> void:
	if _src == which:
		return
	if not _net_forward_cmd("use_cd" if which == CD else "use_tape"):
		select(which)


func _on_tape_key(key: String, press: Callable) -> void:
	if _mains_gate(key):
		_use(TAPE)
		press.call()


func _on_cd_key(key: String, press: Callable) -> void:
	if _mains_gate(key):
		_use(CD)
		press.call()


## STOP/EJECT: a running tape stops; else the door opens (or shuts). The door is a spring: it needs no power.
func _on_stop_eject_key() -> void:
	if _src == TAPE and is_playing:
		_on_stop_pressed()
		return
	_log_event("STOP/EJECT: the door")
	_drawer.press()


func _on_cd_stop_key() -> void:
	if _src == CD:
		_on_stop_pressed()


## The CD's one PLAY/PAUSE button.
func _on_cd_play_key() -> void:
	if _src == CD and is_playing and not _paused:
		_on_pause_pressed()
	else:
		_on_cd_key("PLAY", _on_play_pressed)


func _on_open_key() -> void:
	_log_event("OPEN: the CD lid")
	if not _tray.is_open() and _src == CD:
		_on_stop_pressed()
	_tray.toggle_open()


## Whether the half that plays stands open.
func is_door_open() -> bool:
	if _src == CD:
		return _tray.is_open()
	return _drawer != null and (_drawer.is_open() or _drawer.is_moving())


func _on_play_pressed() -> void:
	if is_door_open() and mains_live() and not NetworkManager.is_client():
		_log_event("PLAY: shutting the %s first" % ("lid" if _src == CD else "door"))
		_play_when_shut = true
		# Not inside a peer's event: the tape going in is news of its own.
		_shut.call_deferred()
		return
	super()


func _shut() -> void:
	if _src == CD:
		_tray.set_open(false)
	elif not _drawer.is_moving():
		_drawer.press()


## PAUSE pressed again plays on.
func _on_pause_pressed() -> void:
	if is_playing and _paused and not NetworkManager.is_client():
		super._on_play_pressed()
	else:
		super()


## PREV / NEXT are the CD's; a tape is wound.
func has_track_skip() -> bool:
	return super() and _src == CD


func play() -> void:
	if not is_instance_valid(_snapped_media):
		_log_event("nothing in the %s to play" % ("CD well" if _src == CD else "cassette door"))
		return
	if _src == CD and _tray.is_open():
		_log_event("the lid is open: no play")
		return
	super()


## The keys that stay down.
func _sync_keys() -> void:
	var tape := is_playing and _src == TAPE
	_play_button.set_latched_pressed(tape and _scan_dir == 0)
	_rewind_button.set_latched_pressed(tape and _scan_dir < 0)
	_ff_button.set_latched_pressed(tape and _scan_dir > 0)
	if _pause_button != null:
		_pause_button.set_latched_pressed(tape and _paused)


func _update_status() -> void:
	super()
	if is_node_ready():
		_sync_keys()


func _process(delta: float) -> void:
	super(delta)
	if _model == null:
		return
	if _play_when_shut and not is_door_open() and (_src == TAPE or absf(_tray.lid_pivot.rotation.x) < 0.01):
		_play_when_shut = false
		_on_play_pressed()
	# A knob let go between TAPE and CD falls to the nearer.
	if _function != null and not _function.is_held() and _function.value != float(_src):
		_function.set_value(float(_src))
	DeckFace.turn_spindles(_model, tape_in(), tape_side(), delta)
	if _src == CD and is_playing and not _paused and disc_in() != null and _tray.can_spin():
		_disc_in.rotate_object_local(Vector3.UP, -DISC_RATE * delta)
	_update_lcd()


# --- The LCD (the CD boombox) ------------------------------------------------------------------------------------------

## What it shows: [the big digits, the word under them, playing, paused]; empty with no power.
func lcd_state() -> Array:
	if not mains_live():
		return []
	if _src == TAPE:
		return ["", "TAPE", is_playing and not _paused, is_playing and _paused]
	if _tray.is_open():
		return ["", "OPEN", false, false]
	if disc_in() == null:
		return ["", "NO DISC", false, false]
	if not is_playing:
		return ["%2d" % _tracks.size(), "TRACKS", false, false]
	var s := int(_vlc_time_sec())
	@warning_ignore("integer_division")
	return ["%2d" % (_track_idx + 1), "%d:%02d" % [s / 60, s % 60], not _paused, _paused]


func _update_lcd() -> void:
	if _lcd == null:
		return
	var key := str(lcd_state())
	if key != _lcd_key:
		_lcd_key = key
		_lcd.refresh()


func _paint_lcd(c: Control, size: Vector2) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, size), LCD_BACK)
	var state := lcd_state()
	if state.is_empty():
		return
	var h := size.y
	var digits: String = state[0]
	var left := h * 0.16
	if not digits.is_empty():
		for i in digits.length():
			var on: String = VfdDisplay.SEGS.get(digits[i], "")
			var polys := VfdDisplay.seg_polys(Rect2(left + i * h * 0.46, h * 0.18, h * 0.34, h * 0.64), h * 0.085)
			for k: String in polys:
				c.draw_colored_polygon(polys[k], LCD_INK if on.contains(k) else LCD_GHOST)
		left = h * 1.2
	var word: String = state[1]
	var room := size.x - left - h * 0.5
	var fs := int(h * 0.36)
	var wide := VfdDisplay.font().get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if wide > room:
		fs = int(fs * room / wide)
	c.draw_string(VfdDisplay.font(), Vector2(left, h * 0.5 + fs * 0.36), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, LCD_INK)
	var x := size.x - h * 0.36
	if state[2]:
		c.draw_colored_polygon(PackedVector2Array([Vector2(x, h * 0.36), Vector2(x, h * 0.64), Vector2(x + h * 0.22, h * 0.5)]), LCD_INK)
	elif state[3]:
		for dx: float in [0.0, 0.13]:
			c.draw_rect(Rect2(x + h * dx, h * 0.36, h * 0.075, h * 0.28), LCD_INK)


# --- The remote, the net, the menu ---------------------------------------------------------------------------------------

func remote_can_eject() -> bool:
	return _drawer != null


func remote_eject() -> void:
	if _src == CD:
		_on_open_key()
	else:
		if is_playing:
			_on_stop_pressed()
		_drawer.press()


func remote_level_knob() -> VRKnob:
	return _volume


func net_get_state() -> Dictionary:
	return super().merged({"cd": _src == CD})


func net_apply_state(state: Dictionary) -> void:
	if state.has("cd"):
		select(CD if bool(state["cd"]) else TAPE)
	super(state)


func _debug_deck_rows() -> Array:
	var rows: Array = [["Plays", "CD" if _src == CD else "TAPE"],
		["Cassette", _media_line(tape_in(), "side %s out" % TapeSides.side_name(tape_side()))],
		["Cassette door", "open" if _drawer != null and _drawer.is_open() else "shut"]]
	if _tray != null:
		rows.append(["CD", _media_line(disc_in(), "")])
		rows.append(["CD lid", "open" if _tray.is_open() else "shut"])
	if _balance != null:
		rows.append(["Balance", "%d%% right" % roundi(_balance.value * 100.0)])
	rows.append(["Voices", "one, both channels in it" if is_zero_approx(_speaker_spread()) else "two, %.0f mm apart" % (_speaker_spread() * 1000.0)])
	return rows


static func _media_line(media: Node, more: String) -> String:
	if media == null:
		return "none"
	return "%s%s" % [str(media.get("album_label")), ", " + more if not more.is_empty() else ""]
