## PcSfxBank — the sounds of an old PC, synthesised: nothing is shipped (PageSfx's arrangement). Every figure is an ear's estimate of
## what a mid-nineties beige box sounded like, not a measurement: the BIOS speaker's beep, a floppy drive's seek and read, a CD-ROM
## spinning up, a case fan, a key, the space bar and a mouse button. Mono, 22050 Hz, 16 bit; cached after the first use.
##
## Deterministic (one seeded generator per sound), so a test can hold their lengths and levels.
class_name PcSfxBank
extends RefCounted

const MIX_RATE := 22050
const BEEP := &"beep"
const FLOPPY := &"floppy"
const CD := &"cd"
const FAN := &"fan"
const KEY := &"key"
const SPACE := &"space"
const MOUSE_DOWN := &"mouse_down"
const MOUSE_UP := &"mouse_up"

static var _cache: Dictionary = {}


static func names() -> Array[StringName]:
	return [BEEP, FLOPPY, CD, FAN, KEY, SPACE, MOUSE_DOWN, MOUSE_UP]


## A recording wins over the synthesis: a file `res://Audio/pc/<name>.wav|ogg|mp3` (names above: beep, floppy, cd, fan, key, space,
## mouse_down, mouse_up) is played instead, so a real sample can replace any of them without a code change. None ships today.
const RECORDINGS_DIR := "res://Audio/pc/"
const RECORDING_EXTENSIONS: Array[String] = ["wav", "ogg", "mp3"]


static func stream(sound: StringName) -> AudioStream:
	if not _cache.has(sound):
		var recorded := _recording(sound)
		_cache[sound] = recorded if recorded != null else _wav(samples(sound), sound == FAN)
	return _cache[sound]


static func _recording(sound: StringName) -> AudioStream:
	for ext in RECORDING_EXTENSIONS:
		var path := "%s%s.%s" % [RECORDINGS_DIR, sound, ext]
		if ResourceLoader.exists(path):
			var res := load(path) as AudioStream
			if res != null:
				if sound == FAN:
					if res is AudioStreamWAV:
						(res as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
					elif "loop" in res:
						res.set("loop", true)
				print("[PcSfx] %s: the recording %s" % [sound, path])
				return res
	return null


## The sound as floats in -1..1.
static func samples(sound: StringName) -> PackedFloat32Array:
	match sound:
		BEEP:
			return _beep()
		FLOPPY:
			return _floppy()
		CD:
			return _cd()
		FAN:
			return _fan()
		KEY:
			return _key()
		SPACE:
			return _space()
		MOUSE_DOWN:
			return _mouse(true)
		MOUSE_UP:
			return _mouse(false)
	push_warning("[PcSfx] no sound named '%s'" % sound)
	return PackedFloat32Array()


static func seconds(sound: StringName) -> float:
	return float(samples(sound).size()) / float(MIX_RATE)


static func _wav(data: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(clampf(data[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = MIX_RATE
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = data.size()
	return w


static func _rng(seed_value: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	return r


## The BIOS speaker: a 1 kHz square wave, 180 ms, its edges rounded so it does not click.
static func _beep() -> PackedFloat32Array:
	var n := int(0.18 * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		var sq := 1.0 if sin(TAU * 1000.0 * t) >= 0.0 else -1.0
		lp += (sq - lp) * 0.45
		out[i] = lp * 0.30 * minf(1.0, minf(t / 0.003, (0.18 - t) / 0.004))
	return out


## One stepper pulse at sample `at`: a short ringing tick of the head carriage plus a puff of noise.
static func _pulse(out: PackedFloat32Array, at: int, amp: float, freq: float, rng: RandomNumberGenerator) -> void:
	var len := int(0.016 * MIX_RATE)
	for k in len:
		var i := at + k
		if i >= out.size():
			return
		var t := float(k) / MIX_RATE
		out[i] += amp * (sin(TAU * freq * t) * exp(-t * 230.0) * 0.8 + rng.randf_range(-1.0, 1.0) * exp(-t * 380.0) * 0.5)


## A floppy drive reading a disk: the motor's low whirr under a calibration "tananan" (a quick run of steps, a pause, slower ones),
## then the grind of the head reading tracks, about two seconds.
static func _floppy() -> PackedFloat32Array:
	var n := int(2.1 * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng(1)
	var lp := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.06
		var env := minf(1.0, minf(t / 0.12, (2.1 - t) / 0.2))
		out[i] = (lp * 0.16 + sin(TAU * 92.0 * t) * 0.05) * env
	var times: Array[float] = []
	for k in 6:
		times.append(0.18 + 0.030 * k)
	for k in 4:
		times.append(0.62 + 0.058 * k)
	for k in 3:
		times.append(0.98 + 0.095 * k)
	var t_read := 1.30
	while t_read < 2.0:
		times.append(t_read)
		t_read += rng.randf_range(0.016, 0.026)
	for t_pulse: float in times:
		_pulse(out, int(t_pulse * MIX_RATE), rng.randf_range(0.30, 0.42), rng.randf_range(190.0, 260.0), rng)
	return out


## A CD-ROM drive spinning a disc up: a whirr that climbs and settles, with a few seeks after it, about 2.6 seconds.
static func _cd() -> PackedFloat32Array:
	var n := int(2.6 * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng(2)
	var lp := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		var f := 55.0 + 150.0 * minf(1.0, t / 1.3)
		phase += TAU * f / MIX_RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * (0.04 + 0.08 * minf(1.0, t / 1.3))
		var level := (0.7 + 0.3 * minf(1.0, t / 1.3)) * (1.0 if t < 1.5 else maxf(0.35, 1.0 - (t - 1.5) * 0.6))
		var env := minf(1.0, t / 0.15) * minf(1.0, (2.6 - t) / 0.3)
		out[i] = (sin(phase) * 0.10 + sin(phase * 2.03) * 0.05 + lp * 0.20) * level * env
	for t_seek: float in [1.55, 1.72, 1.80, 2.05, 2.12]:
		_pulse(out, int(t_seek * MIX_RATE), 0.22, 150.0, rng)
	return out


## The fan: a soft rush of air and a low hum, two seconds that loop without a seam. Quiet on purpose -- it plays all the time.
static func _fan() -> PackedFloat32Array:
	var n := int(2.0 * MIX_RATE)
	var fade := int(0.15 * MIX_RATE)
	var rng := _rng(3)
	var noise := PackedFloat32Array()
	noise.resize(n + fade)
	var lp := 0.0
	for i in n + fade:
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.10
		noise[i] = lp
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var v := noise[i]
		if i < fade:
			var a := float(i) / float(fade)
			v = noise[i] * a + noise[n + i] * (1.0 - a)
		var t := float(i) / MIX_RATE
		out[i] = v * 0.55 + sin(TAU * 110.0 * t) * 0.035 + sin(TAU * 220.0 * t) * 0.012
	return out


## A key: a click of the plunger, a little ring and the bottom-out knock, 35 ms.
static func _key() -> PackedFloat32Array:
	var n := int(0.045 * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng(4)
	var hp := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		var raw := rng.randf_range(-1.0, 1.0)
		hp = raw - hp * 0.5
		out[i] = (hp * exp(-t * 230.0) * 0.35 + sin(TAU * 2400.0 * t) * exp(-t * 320.0) * 0.30 + sin(TAU * 150.0 * t) * exp(-t * 110.0) * 0.40) * 0.9
	return out


## The space bar: longer and lower, a dull thump with a rattle of the stabiliser, 80 ms.
static func _space() -> PackedFloat32Array:
	var n := int(0.09 * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng(5)
	for i in n:
		var t := float(i) / MIX_RATE
		var rattle := sin(TAU * 1050.0 * t) * exp(-t * 140.0) * 0.22 * (1.0 if t > 0.012 else 0.0)
		out[i] = (sin(TAU * 88.0 * t) * exp(-t * 55.0) * 0.65 + rng.randf_range(-1.0, 1.0) * exp(-t * 95.0) * 0.35 + rattle) * 0.9
	return out


## A mouse button: a sharp micro-switch click (down), a softer one on the way up.
static func _mouse(down: bool) -> PackedFloat32Array:
	var n := int(0.022 * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng(6 if down else 7)
	var freq := 2800.0 if down else 2100.0
	var amp := 0.8 if down else 0.45
	for i in n:
		var t := float(i) / MIX_RATE
		out[i] = (sin(TAU * freq * t) * exp(-t * 420.0) * 0.7 + rng.randf_range(-1.0, 1.0) * exp(-t * 520.0) * 0.4) * amp
	return out
