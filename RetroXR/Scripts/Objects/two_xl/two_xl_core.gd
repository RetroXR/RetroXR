## TwoXlCore — the twixel core inside a 2-XL robot: one kept Libretro node (VmuCard's and GbPrinter's
## arrangement, as the robot is no RetroSystem), what reaches it and what is read back off it.
##
## What the core exposes, and so all this uses (docs/dev/2-xl.md, "The core"):
##   - Answers 1..4 are the RetroPad's face buttons by position: Y, X, B, A (twixel's libretro.c).
##   - PLAY, STOP and REW are the robot's own keys IN THE CORE'S PICTURE: the joypad has only Start (a
##     PLAY/STOP toggle of its player bar) and L (REW), so a key of ours is a touch on the drawn key
##     (SetPointerState), at the spot the pinned layout puts it (16:9 at 720 lines).
##   - No lamp state leaves the core except in its picture: its eyes are lit while the tape moves and its
##     mouth lamp follows the voice's envelope (engine/src/envelope.c). They are read off the frame, a few
##     pixels at the lamps' middles, LAMP_HZ times a second -- the core's own lamps, never a guess.
##   - Eject is unloading the content: the core's \"resume where you left off\" table (its SAVE_RAM, one per
##     cassette here) puts the tape back where it was at the next load, as a real tape stays where it stopped.
##
## A stop is StopContent and the node is KEPT: freeing a Libretro whose emulation thread is still unwinding takes
## the process down (VmuCard, GbPrinter).
class_name TwoXlCore
extends Node

## The core said it could not load the cassette (a track that is not an MP3, a damaged zip...).
signal load_failed(reason: String)
## The lamps changed: eyes and mouth, 0..1 each.
signal lamps_changed(eyes: float, mouth: float)
## The core selected another answer (1..4): its keys are interlocked, the one down stays down.
signal answer_changed(n: int)

const CORE := TwoXlCassette.CORE

## The layout the lamps and keys are read at: pinned before every start, so it never follows a window.
const PINNED_OPTIONS := {
	"twixel_aspect": "16:9",
	"twixel_resolution": "720",
	"twixel_robot": "new",
	"twixel_dpad": "answers",
	"twixel_keyboard_answers": "disabled",
	"twixel_select_cover": "disabled",
	"twixel_resume": "enabled",
}
const FRAME := Vector2i(1280, 720)
## Where the pinned layout draws them, in frame pixels (measured on twixel 1.0.0: DevTools/two_xl/two_xl_core_probe).
const EYE_L := Vector2i(600, 168)
const EYE_R := Vector2i(679, 168)
const MOUTH := Vector2i(639, 217)
const KEY_STOP := Vector2(594, 252)
const KEY_REW := Vector2(654, 252)
const KEY_PLAY := Vector2(686, 252)
## The player bar under the robot: its knob's middle runs from BAR_X0 (the tape's start) to BAR_X1 (its end, where the
## track ends), the core's own tape position (render.c: knob_dx = iround(slider_w * progress), whole pixels). Read on
## a row through the knob's upper half, above the track and its fill (rows 551..554): the knob alone is light there.
const BAR_Y := 549
const BAR_X0 := 374.6
const BAR_X1 := 880.5
const BAR_SCAN := Vector2i(368, 892)
## The answer tiles under the bar: the selected one has a light glow on its left edge (green ~254; ~90 otherwise).
const TILE_EDGE_X := [266, 455, 644, 833]
const TILE_EDGE_Y := 640
## A lamp's green channel off and fully lit (the red lamp's hot core goes through warm white).
const EYE_OFF_G := 0.11
const EYE_ON_G := 0.99
const MOUTH_OFF_G := 0.05
const MOUTH_ON_G := 0.87
## How often the lamps are read: a frame read is a copy of the picture.
const LAMP_HZ := 20.0
## How long a key is held down (frames of ours): long enough for the core to see a press and a release.
const TAP_FRAMES := 6

## RetroPad bits (libretro.h ids).
const BTN_B := 1 << 0
const BTN_Y := 1 << 1
const BTN_START := 1 << 3
const BTN_A := 1 << 8
const BTN_X := 1 << 9
const BTN_R := 1 << 11
## Answer n (1..4) -> its face button, by position (left, top, bottom, right).
const ANSWER_BITS := [BTN_Y, BTN_X, BTN_B, BTN_A]

## Where the voice comes out: a node of the robot (its speaker grille).
var speaker: Node3D = null
## Headphones in its PHONES jack, or null: Callable() -> Node3D with get_speaker_positions().
var phones: Callable = Callable()

## The robot's VOLUME (0..1), on the voice's gain.
var volume := 1.0:
	set(v):
		volume = clampf(v, 0.0, 1.0)
		_gain = -1.0

var rom_path := ""
var running := false
var eyes := 0.0
var mouth := 0.0
## Where the core's tape is, 0 (its start) .. 1 (its end), off its player bar; -1 before the first read.
var tape := -1.0
## The answer selected in the core (1..4, its glowing tile); 0 before the first read.
var answer := 0

var _lib: Node = null
var _answers := 0
var _extra := 0
var _key := Vector2(-1, -1)
var _key_frames := 0
var _lamp_wait := 0.0
var _voices := PackedInt32Array()
var _mx: Object = null
var _listener: Node = null
var _gain := -1.0


## Whether the core is installed: its library in the cores folder (a local, unreleased build is
## put there by hand; it is never shipped, docs/dev/2-xl.md).
static func installed() -> bool:
	return not CoreDownloadManager.installed_core_lib(CORE).is_empty()


## Load `path` and run it. False when the core is missing or a Libretro node cannot be made.
func start(path: String) -> bool:
	if running:
		stop()
	if not installed():
		push_warning("[2-XL] the twixel core is not installed (%s)" % CoreDownloadManager.default_cores_dir())
		return false
	if not _ensure_lib():
		return false
	rom_path = path
	for key: String in PINNED_OPTIONS:
		_lib.SetCoreOption(key, PINNED_OPTIONS[key])
	var sram := SramPaths.resolve_cart_save(TwoXlCassette.SYSTEMID, CORE, path, SramPaths.game_stem(path))
	if not sram.is_empty():
		DirAccess.make_dir_recursive_absolute(sram.get_base_dir())
		_lib.SetSramPath(sram)
	print("[2-XL] core start: %s (resume table %s)" % [path.get_file(), sram])
	_lib.StartContent(CoreDownloadManager.default_core_root(), CORE, path)
	running = true
	_answers = 0
	_extra = 0
	_key_frames = 0
	_lamp_wait = 0.0
	tape = -1.0
	answer = 0
	_set_lamps(0.0, 0.0)
	# A cassette that asks for the old robot shows it, and the lamps would be read off the wrong picture: one press
	# of the robot switch shows the new one (twixel.h, TW_BTN_NEXT_ROBOT; the option is pinned again at each start).
	if TwoXlCassette.model_of(TwoXlCassette.inspect(path)) == "old":
		print("[2-XL] %s asks for the old robot: switching the core's picture to the new one" % path.get_file())
		_extra = BTN_R
		get_tree().create_timer(0.3).timeout.connect(func() -> void: _extra = 0)
	return true


## Unload the cassette. The core keeps where the tape stood (its resume table) for the next load.
func stop() -> void:
	if not running:
		return
	running = false
	if _lib != null:
		_lib.StopContent()
	print("[2-XL] core stop: %s" % rom_path.get_file())
	rom_path = ""
	_answers = 0
	_key_frames = 0
	_voices = PackedInt32Array()
	tape = -1.0
	_set_lamps(0.0, 0.0)


## Hold or release answer `n` (1..4).
func set_answer(n: int, held: bool) -> void:
	if n < 1 or n > 4:
		return
	var bit: int = ANSWER_BITS[n - 1]
	_answers = (_answers | bit) if held else (_answers & ~bit)


## Press one of the robot's keys in the core's picture: "play", "stop" or "rew".
func tap_key(key: String) -> void:
	match key:
		"play": _key = KEY_PLAY
		"stop": _key = KEY_STOP
		"rew": _key = KEY_REW
		_:
			push_warning("[2-XL] no key %s" % key)
			return
	_key_frames = TAP_FRAMES
	print("[2-XL] key %s" % key.to_upper())


## True while the tape moves (play or rewind): the core's eyes are lit then.
func tape_moving() -> bool:
	return running and eyes > 0.5


func _ensure_lib() -> bool:
	if _lib != null:
		return true
	_lib = ClassDB.instantiate("Libretro") as Node
	if _lib == null:
		push_warning("[2-XL] could not instantiate a Libretro node")
		return false
	_lib.name = "TwixelLibretro"
	add_child(_lib)
	if _lib.has_signal("content_load_failed"):
		_lib.connect("content_load_failed", _on_load_failed)
	return true


func _on_load_failed(reason: String) -> void:
	print("[2-XL] the core refused %s: %s" % [rom_path.get_file(), reason])
	running = false
	rom_path = ""
	_set_lamps(0.0, 0.0)
	load_failed.emit(reason)


func _exit_tree() -> void:
	if running and _lib != null:
		_lib.StopContent()
	running = false


func _process(delta: float) -> void:
	if not running or _lib == null:
		return
	_lib.SetJoypadState(0, _answers | _extra, 0, 0, 0, 0)
	if _key_frames > 0:
		_key_frames -= 1
		_lib.SetPointerState(0, _pointer(_key.x, FRAME.x), _pointer(_key.y, FRAME.y), _key_frames > 0)
	_lamp_wait -= delta
	if _lamp_wait <= 0.0:
		_lamp_wait = 1.0 / LAMP_HZ
		_read_lamps()
	_pose_voices()


## A frame pixel as libretro's pointer coordinate (-0x7fff .. 0x7fff across the picture).
static func _pointer(px: float, size: int) -> int:
	return int(round((px / float(size) * 2.0 - 1.0) * 32767.0))


func _read_lamps() -> void:
	var img: Image = _lib.GetVideoImage()
	if img == null or img.get_width() != FRAME.x or img.get_height() != FRAME.y:
		return
	var e := maxf(lamp_level(img, EYE_L, EYE_OFF_G, EYE_ON_G), lamp_level(img, EYE_R, EYE_OFF_G, EYE_ON_G))
	var m := lamp_level(img, MOUTH, MOUTH_OFF_G, MOUTH_ON_G)
	_set_lamps(e, m)
	var kx := knob_x(img)
	if kx >= 0.0:
		tape = clampf((kx - BAR_X0) / (BAR_X1 - BAR_X0), 0.0, 1.0)
	var sel := selected_answer(img)
	if sel != 0 and sel != answer:
		answer = sel
		answer_changed.emit(sel)


## The player bar's knob's middle (frame x, to a fraction of a pixel: the brightness-weighted middle of its row), or -1.
static func knob_x(img: Image) -> float:
	var sum := 0.0
	var weight := 0.0
	for x in range(BAR_SCAN.x, BAR_SCAN.y):
		var w := maxf(img.get_pixel(x, BAR_Y).r - 0.4, 0.0)
		sum += w * x
		weight += w
	return sum / weight if weight > 0.5 else -1.0


## Which answer tile glows (1..4), or 0 when none does.
static func selected_answer(img: Image) -> int:
	for i in 4:
		var g := 0.0
		for dx in [-1, 0, 1]:
			g = maxf(g, img.get_pixel(int(TILE_EDGE_X[i]) + dx, TILE_EDGE_Y).g)
		if g > 0.9:
			return i + 1
	return 0


## A lamp's level, 0..1, from the green of its middle (3 x 3 pixels).
static func lamp_level(img: Image, at: Vector2i, off_g: float, on_g: float) -> float:
	var g := 0.0
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			g += img.get_pixel(at.x + dx, at.y + dy).g
	return clampf((g / 9.0 - off_g) / (on_g - off_g), 0.0, 1.0)


func _set_lamps(e: float, m: float) -> void:
	if is_equal_approx(e, eyes) and is_equal_approx(m, mouth):
		return
	var was_moving := eyes > 0.5
	eyes = e
	mouth = m
	if (eyes > 0.5) != was_moving:
		print("[2-XL] the tape %s" % ("moves (eyes lit)" if eyes > 0.5 else "stopped (eyes dark)"))
	lamps_changed.emit(eyes, mouth)


## The voice at the robot's speaker, or at a pair of headphones in its PHONES jack. Meta XR Audio mixes a voice only
## once its owner has posed it (GbPrinter._update_audio); with no Meta XR Audio the core's fallback player plays it.
func _pose_voices() -> void:
	var voices: PackedInt32Array = _lib.GetAudioVoiceIds()
	if voices != _voices:
		_voices = voices
		_gain = -1.0
		if _mx == null and Engine.has_singleton("MetaXRAudio"):
			_mx = Engine.get_singleton("MetaXRAudio")
		if _mx != null:
			for v in voices:
				_mx.set_voice_directivity(v, SpatialAudioEmitter.SPEAKER_DIRECTIVITY)
	if voices.is_empty() or _mx == null or speaker == null:
		return
	if not is_instance_valid(_listener):
		_listener = get_node_or_null("/root/SpatialAudioListener")
		if _listener == null:
			return
	var listener_pos: Vector3 = _listener.get_listener_position()
	var sink: Node3D = phones.call() if phones.is_valid() else null
	var spots := PackedVector3Array()
	var unit := 0.15
	if sink != null and sink.has_method("get_speaker_positions"):
		spots = sink.get_speaker_positions()
		if sink.has_method("get_audio_unit_size"):
			unit = float(sink.call("get_audio_unit_size"))
	var basis := speaker.global_transform.basis
	for i in voices.size():
		var pos := spots[mini(i, spots.size() - 1)] if not spots.is_empty() else speaker.global_position
		_mx.set_voice_pose(voices[i], SpatialAudioEmitter.hold_off_head(pos, listener_pos), basis.y.normalized(),
			basis.z.normalized())
	var gain := SpatialAudioEmitter.distance_gain(speaker.global_position if spots.is_empty() else spots[0],
		listener_pos, unit, 12.0) * volume
	if not is_equal_approx(gain, _gain):
		_gain = gain
		for v in voices:
			_mx.set_voice_gain(v, gain)
