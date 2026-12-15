## PcSfx — plays PcSfxBank's sounds from a node in the room: the BIOS beep, the drives, the fan, keys and mouse buttons. Pooled
## players (a fast typist overlaps several keys), spatialised, close range. One per object that makes them: the PC's tower, a keyboard,
## a mouse.
class_name PcSfx
extends Node3D

const POOL_SIZE := 6
const FAN_DB := -27.0

var _pool: Array[AudioStreamPlayer3D] = []
var _fan: AudioStreamPlayer3D = null
var _fan_on := false


## The PcSfx of `owner`, made on first use.
static func of(owner: Node3D) -> PcSfx:
	var existing := owner.get_node_or_null("PcSfx") as PcSfx
	if existing != null:
		return existing
	var made := PcSfx.new()
	made.name = "PcSfx"
	owner.add_child(made)
	return made


func _ready() -> void:
	for i in POOL_SIZE:
		var player := AudioStreamPlayer3D.new()
		player.unit_size = 0.35
		player.max_db = -4.0
		player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		player.max_distance = 6.0
		add_child(player)
		_pool.append(player)
	_fan = AudioStreamPlayer3D.new()
	_fan.name = "Fan"
	_fan.unit_size = 0.6
	_fan.max_db = -12.0
	_fan.volume_db = FAN_DB
	_fan.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_fan.max_distance = 5.0
	add_child(_fan)
	if _fan_on:
		_start_fan()


## Play a sound of the bank once. `pitch` and `db` vary it a little (a key is never exactly the last one).
func play(sound: StringName, pitch := 1.0, db := 0.0) -> void:
	if _pool.is_empty():
		return
	for player in _pool:
		if player.playing:
			continue
		player.stream = PcSfxBank.stream(sound)
		player.pitch_scale = pitch
		player.volume_db = db
		player.play()
		return


## A key going down (the space bar has a sound of its own).
func key(is_space: bool) -> void:
	if is_space:
		play(PcSfxBank.SPACE, randf_range(0.96, 1.04), -4.0)
	else:
		play(PcSfxBank.KEY, randf_range(0.9, 1.12), -6.0)


func mouse_button(down: bool) -> void:
	play(PcSfxBank.MOUSE_DOWN if down else PcSfxBank.MOUSE_UP, randf_range(0.97, 1.03), -5.0)


func fan(on: bool) -> void:
	if on == _fan_on:
		return
	_fan_on = on
	if _fan == null:
		return
	if on:
		_start_fan()
	else:
		_fan.stop()


func fan_running() -> bool:
	return _fan_on


func _start_fan() -> void:
	_fan.stream = PcSfxBank.stream(PcSfxBank.FAN)
	_fan.play()


## The WAV loop begins after the attack. The mixer can repeat it sample-accurately
## even when rendering stalls. A second player takes over for the release.
class DriveVoice extends AudioStreamPlayer3D:
	const CROSSFADE := 0.065
	const BLINK := 0.085
	var tail := AudioStreamPlayer3D.new()
	var read_stream: AudioStream
	var hold := 0.0
	var left := 0.0
	var blink_left := 0.0
	var lamp: MeshInstance3D
	var tint := Color(0.38, 1.0, 0.12)
	var lit := false
	var fade: Tween

	func setup(kind: StringName) -> void:
		name = "Read_" + str(kind)
		if kind == &"hdd":
			tint = Color(1.0, 0.48, 0.06)
		read_stream = load("res://Audio/pc/%s_read.wav" % kind)
		stream = read_stream
		finished.connect(silence)
		tail.stream = load("res://Audio/pc/%s_end.wav" % kind)
		hold = {&"cd": 0.42, &"floppy": 0.26, &"hdd": 0.18}[kind]
		for player: AudioStreamPlayer3D in [self, tail]:
			player.unit_size = 0.45
			player.max_db = -4.0
			player.max_distance = 6.0
		add_child(tail)
		set_process(false)

	# POST plays the original one-shot. Its finished signal ends the blink
	# without starting the normal read loop or its release.
	func calibrate(led: MeshInstance3D) -> void:
		silence()
		lamp = led
		stream = PcSfxBank.stream(PcSfxBank.FLOPPY)
		_start()

	func _start() -> void:
		volume_linear = 1.0
		play()
		_light(true)
		blink_left = BLINK
		set_process(true)

	func pulse(led: MeshInstance3D) -> void:
		if stream != read_stream:
			silence()
		if lamp != led:
			_light(false)
			lamp = led
		if left <= 0.0:
			_cancel_fade()
			if tail.playing:
				fade = create_tween()
				fade.tween_property(tail, "volume_linear", 0.0, CROSSFADE)
				fade.tween_callback(tail.stop)
			_start()
		left = hold

	func _process(delta: float) -> void:
		left -= delta
		blink_left -= delta
		if left <= 0.0 and stream == read_stream:
			set_process(false)
			_light(false)
			_cancel_fade()
			tail.volume_linear = 0.0
			tail.play()
			fade = create_tween()
			fade.tween_property(self, "volume_linear", 0.0, CROSSFADE)
			fade.parallel().tween_property(tail, "volume_linear", 1.0, CROSSFADE)
			fade.tween_callback(stop)
		elif blink_left <= 0.0:
			_light(not lit)
			blink_left = BLINK

	func _light(on: bool) -> void:
		lit = on
		if not is_instance_valid(lamp):
			return
		var mat := lamp.material_override as StandardMaterial3D
		if mat == null:
			# The tower supplies a scene-local surface material for its HDD lens.
			mat = lamp.get_surface_override_material(0) as StandardMaterial3D
		if mat == null:
			return
		mat.albedo_color = tint if on else Color(0.16, 0.15, 0.14)
		mat.emission = tint
		mat.emission_energy_multiplier = 2.2
		mat.emission_enabled = on

	func _cancel_fade() -> void:
		if fade != null:
			fade.kill()
			fade = null

	func silence() -> void:
		set_process(false)
		_cancel_fade()
		left = 0.0
		_light(false)
		stop()
		tail.stop()
		stream = read_stream


var _drives: Dictionary = {}


func _drive(kind: StringName) -> DriveVoice:
	var voice := _drives.get(kind) as DriveVoice
	if voice == null:
		voice = DriveVoice.new()
		voice.setup(kind)
		add_child(voice)
		_drives[kind] = voice
	return voice


func read_drive(kind: StringName, lamp: MeshInstance3D) -> void:
	_drive(kind).pulse(lamp)


func calibrate_floppy(lamp: MeshInstance3D) -> void:
	_drive(&"floppy").calibrate(lamp)


func stop_drives() -> void:
	for voice: DriveVoice in _drives.values():
		voice.silence()
