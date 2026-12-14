## Plays clips back to back with short crossfades, spatialised through
## SpatialAudioEmitter: a motor's spin-up running into its loop, the loop for as
## long as the motor turns, then its coast-down.
##
## PcmOneShot plays one clip once; a motor needs a clip that hands over to the
## next on its own (start -> loop, at the sample, not at the next frame), a loop
## that wraps, and a jump to another clip at any point (a motor stopped during its
## spin-up, a loop swapped for a loaded one) without a click. Every change of clip
## is an equal-power crossfade of `fade_seconds`: the clips are noise-like, so the
## two halves add as power, not as amplitude.
##
## Cost: spans are copied with PackedVector2Array.slice (native); only the frames
## inside a crossfade, and a clip played at a gain other than 1, go through a
## per-sample GDScript loop. Only `lead_seconds` are kept queued in the emitter, so
## a change of clip is heard that soon (the fallback backend's buffer is 0.25 s,
## and filling it would put every coast-down a quarter of a second late).
##
## `render(n)` is the whole mixer and touches no node, so a suite can drive it
## with no audio device.
class_name PcmLoopVoice
extends Node3D

@export var unit_size: float = 0.5
@export var max_distance: float = 3.0
@export var volume: float = 0.5
@export var fade_seconds: float = 0.01
@export var lead_seconds: float = 0.08

var _emitter: SpatialAudioEmitter = null
var _fade_len := 480
var _lead := 3840
## The emitter's free space when it was empty: what it holds, so what is queued
## is this minus frames_wanted().
var _cap := 0

# The clip being played (empty: none).
var _cur := PackedVector2Array()
var _cur_pos := 0
var _cur_gain := 1.0
var _cur_loop := false
var _cur_tag := ""
# The clip fading out under it during a crossfade.
var _old := PackedVector2Array()
var _old_pos := 0
var _old_gain := 1.0
var _old_loop := false
var _fade_left := 0
# What `_cur` hands over to as it ends (empty: nothing, it ends in silence).
var _then := PackedVector2Array()
var _then_loop := false
var _then_tag := ""


func _ready() -> void:
	var rate := AudioServer.get_mix_rate()
	_fade_len = maxi(1, int(fade_seconds * rate))
	_lead = maxi(_fade_len * 2, int(lead_seconds * rate))
	_emitter = SpatialAudioEmitter.new()
	_emitter.name = "LoopEmitter"
	_emitter.unit_size = unit_size
	_emitter.max_distance = max_distance
	add_child(_emitter)
	_emitter.set_volume(volume)


## Play `frames` from frame `at` at `gain`, crossfading from whatever is playing
## (from silence: faded in over the same length, so a clip entered mid-way does
## not click). `then` follows it, crossfaded over its last `fade_seconds`.
func play(frames: PackedVector2Array, at := 0, gain := 1.0, looping := false, tag := "",
		then := PackedVector2Array(), then_looping := false, then_tag := "") -> void:
	if frames.is_empty():
		return
	_cross_to(frames, clampi(at, 0, frames.size() - 1), gain, looping, tag)
	_then = then
	_then_loop = then_looping
	_then_tag = then_tag


## Change what the clip playing now hands over to (empty: it ends in silence).
func set_then(frames: PackedVector2Array, looping := false, tag := "") -> void:
	_then = frames
	_then_loop = looping
	_then_tag = tag


## Fade to silence over `fade_seconds`.
func fade_out() -> void:
	_then = PackedVector2Array()
	_then_tag = ""
	if not _cur.is_empty():
		_cross_to(PackedVector2Array(), 0, 1.0, false, "")


## Silence at once, dropping what the emitter has queued too.
func stop_now() -> void:
	_cur = PackedVector2Array()
	_old = PackedVector2Array()
	_then = PackedVector2Array()
	_cur_tag = ""
	_then_tag = ""
	_fade_left = 0
	if _emitter != null:
		_emitter.flush()


func is_playing() -> bool:
	return not _cur.is_empty() or _fade_left > 0


## The tag of the clip playing now ("" for none or fading to silence).
func tag() -> String:
	return _cur_tag


## Where in the playing clip, in seconds.
func position_seconds() -> float:
	return _cur_pos / AudioServer.get_mix_rate()


func fade_frames() -> int:
	return _fade_len


func _cross_to(frames: PackedVector2Array, at: int, gain: float, looping: bool, tag_: String) -> void:
	# What fades out is whatever is AUDIBLE now: the playing clip, or, mid-fade,
	# the louder of the two halves (the one fading in once past the middle).
	if _fade_left > 0 and _fade_left > _fade_len / 2:
		pass  # keep the old one fading; the new clip replaces the one fading in
	else:
		_old = _cur
		_old_pos = _cur_pos
		_old_gain = _cur_gain
		_old_loop = _cur_loop
	_cur = frames
	_cur_pos = at
	_cur_gain = gain
	_cur_loop = looping
	_cur_tag = tag_
	_fade_left = _fade_len


func _process(_delta: float) -> void:
	if _emitter == null or not is_playing():
		return
	var want := _emitter.frames_wanted()
	_cap = maxi(_cap, want)
	var n := mini(want, _lead - (_cap - want))
	if n > 0:
		_emitter.push_stereo(render(n))


## The next `n` frames. Advances the clips; pads with silence past the end.
func render(n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	while out.size() < n:
		if _cur.is_empty() and _fade_left <= 0:
			break
		# The playing clip reaches the point where its successor fades in.
		if _fade_left <= 0 and not _then.is_empty() and _cur_pos >= _cur.size() - _fade_len:
			var nxt := _then
			_then = PackedVector2Array()
			_cross_to(nxt, 0, 1.0, _then_loop, _then_tag)
			_then_tag = ""
		if _fade_left > 0:
			var m := mini(n - out.size(), _fade_left)
			for k in m:
				var t := 1.0 - float(_fade_left - k) / _fade_len
				var s := _take_old() * (_old_gain * cos(t * PI * 0.5))
				if not _cur.is_empty():
					s += _take_cur() * (_cur_gain * sin(t * PI * 0.5))
				out.append(s)
			_fade_left -= m
			if _fade_left <= 0:
				_old = PackedVector2Array()
			continue
		var end := _cur.size() if _then.is_empty() else _cur.size() - _fade_len
		var m := mini(n - out.size(), end - _cur_pos)
		if m <= 0:
			if _cur_loop:
				_cur_pos = 0
			elif _then.is_empty():
				_cur = PackedVector2Array()
				_cur_tag = ""
			continue
		var span := _cur.slice(_cur_pos, _cur_pos + m)
		if not is_equal_approx(_cur_gain, 1.0):
			for k in span.size():
				span[k] *= _cur_gain
		out.append_array(span)
		_cur_pos += m
	if out.size() < n:
		out.resize(n)  # new frames are zero
	return out


func _take_cur() -> Vector2:
	if _cur_pos >= _cur.size():
		if not _cur_loop:
			return Vector2.ZERO
		_cur_pos = 0
	_cur_pos += 1
	return _cur[_cur_pos - 1]


func _take_old() -> Vector2:
	if _old.is_empty():
		return Vector2.ZERO
	if _old_pos >= _old.size():
		if not _old_loop:
			return Vector2.ZERO
		_old_pos = 0
	_old_pos += 1
	return _old[_old_pos - 1]
