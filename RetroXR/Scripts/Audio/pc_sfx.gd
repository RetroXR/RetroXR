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
