## Local spatial Foley for loose arcade coins. Physics submits impacts and renews moving
## sounds each tick. No player lives on an individual token, even in a full pail.
extends Node

const TAKES := {
	&"flat": 5, &"edge": 5, &"roll": 3, &"wobble": 4, &"slide": 3,
	&"clink": 6, &"bucket": 4, &"shift": 4, &"shake": 4, &"pour": 3,
	&"tray": 4, &"slot": 4, &"box": 3, &"return": 3,
}
const MAX_HITS := 10
const MAX_LOOPS := 6
const MAX_PER_TICK := 3
var _samples := {}
var _last := {}
var _random := RandomNumberGenerator.new()
var _pour: AudioStreamPlayer3D
var _hits: Array[AudioStreamPlayer3D] = []
var _pending: Array[Dictionary] = []
var _loops: Array[Motion] = []

class Motion:
	var source: int
	var family: StringName
	var voice: AudioStreamPlayer3D
	var target := 0.0
	var pitch := 1.0


func _ready() -> void:
	# About 3.3 MiB in total. Keep file I/O out of physics and first contact.
	for family: StringName in TAKES:
		for i in int(TAKES[family]):
			sample(family, i + 1)
	process_physics_priority = 150 # after CashPhysics
	set_physics_process(false)


func sample(family: StringName, take := 1) -> AudioStreamWAV:
	var key := "%s_%02d" % [family, take]
	if not _samples.has(key):
		_samples[key] = load("res://Audio/coins/%s.wav" % key)
	return _samples[key]


func vary(family: StringName) -> AudioStreamWAV:
	var count: int = TAKES[family]
	var take := _random.randi_range(1, count)
	if take == _last.get(family, 0):
		take = take % count + 1
	_last[family] = take
	return sample(family, take)


func pitch_for(kind: String) -> float:
	match kind:
		ArcadeCoins.US_QUARTER: return 1.045
		ArcadeCoins.JP_100_YEN: return 1.095
	return 1.0


func _player() -> AudioStreamPlayer3D:
	var v := AudioStreamPlayer3D.new()
	v.unit_size = 0.6
	v.max_distance = 6.0
	add_child(v)
	return v


## Reserve one voice for the cascade. It must survive even if every coin in a
## full pail strikes the rim on the way out and fills the individual strike pool.
func pour(at: Vector3, pitch: float) -> void:
	if _pour == null:
		_pour = _player()
	if _pour.playing:
		return
	_pour.global_position = at
	_pour.stream = vary(&"pour")
	_pour.pitch_scale = pitch
	_pour.volume_linear = 0.48
	_pour.max_db = _pour.volume_db
	_pour.play()


## Both discs can report a contact, and a whole pile can land together.
## Keep the strongest strike within 12 cm, then at most three across the room.
func impact(family: StringName, at: Vector3, gain: float, pitch: float) -> void:
	var replace := -1
	for i in _pending.size():
		if at.distance_squared_to(_pending[i].at) < 0.0144:
			if gain <= _pending[i].gain:
				return
			replace = i
			break
	if replace < 0 and _pending.size() >= MAX_PER_TICK:
		replace = 0
		for i in range(1, _pending.size()):
			if _pending[i].gain < _pending[replace].gain:
				replace = i
		if gain <= _pending[replace].gain:
			return
	var hit := {"family": family, "at": at, "gain": gain, "pitch": pitch}
	if replace < 0:
		_pending.append(hit)
	else:
		_pending[replace] = hit
	set_physics_process(true)


func _strike(hit: Dictionary) -> void:
	var voice: AudioStreamPlayer3D
	for v in _hits:
		if not v.playing:
			voice = v
			break
	if voice == null:
		if _hits.size() >= MAX_HITS - 1:
			return
		voice = _player()
		_hits.append(voice)
	voice.global_position = hit.at
	voice.stream = vary(hit.family)
	voice.pitch_scale = hit.pitch * _random.randf_range(0.966, 1.034)
	voice.volume_linear = hit.gain
	voice.max_db = voice.volume_db
	voice.play()


## An unrenewed motion fades out, including on sleep, pickup or deletion.
func motion(source: int, family: StringName, at: Vector3, gain: float, pitch: float) -> void:
	var spare: Motion
	for m in _loops:
		if m.source == source and m.family == family:
			m.voice.global_position = at
			m.target = gain
			m.pitch = pitch
			return
		if m.source == 0:
			spare = m
	if spare == null:
		if _loops.size() >= MAX_LOOPS:
			return
		spare = Motion.new()
		spare.voice = _player()
		_loops.append(spare)
	spare.source = source
	spare.family = family
	spare.pitch = pitch
	spare.target = gain
	spare.voice.stream = vary(family)
	spare.voice.global_position = at
	spare.voice.pitch_scale = pitch
	spare.voice.volume_db = -60.0
	spare.voice.play(_random.randf() * spare.voice.stream.get_length())
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	for hit in _pending:
		_strike(hit)
	_pending.clear()
	var active := false
	for m in _loops:
		if m.source == 0:
			continue
		var v := m.voice
		var blend := 1.0 - exp(-delta * 34.0)
		v.volume_linear = lerpf(v.volume_linear, m.target, blend)
		v.max_db = v.volume_db
		v.pitch_scale = lerpf(v.pitch_scale, m.pitch, blend)
		if m.target == 0.0 and v.volume_linear < 0.003:
			v.stop()
			m.source = 0
		else:
			active = true
		m.target = 0.0
	set_physics_process(active)
