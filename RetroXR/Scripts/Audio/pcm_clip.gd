## Decodes an imported .wav into interleaved stereo frames at the DEVICE mix rate.
##
## SpatialAudioEmitter is PCM-push only — `frames_wanted()` / `push_stereo()`, with
## no "play this AudioStream" entry point — so anything that wants Meta XR Audio
## spatialisation has to arrive as frames. This turns a WAV resource into those
## frames once, at load.
##
## The resample is not optional. `project.godot` asks for 48000, but the Quest
## reports 44100 regardless, so a 48 kHz asset played back frame-for-frame would
## run ~9% fast and a hair sharp. Everything here keys off
## AudioServer.get_mix_rate() rather than the config file.
##
## Decoding is done ONCE and the result cached per path, because it is a
## per-sample GDScript loop — the same reason SpatialAudioEmitter downmixes stereo
## in C++ rather than in script. A 4 s 48 kHz clip is ~192k samples; that is fine
## behind the loading screen and unthinkable per frame.
class_name PcmClip
extends RefCounted


static var _cache: Dictionary = {}
## Takes being decoded on the worker pool: cache key -> the banks waiting for it.
static var _pending: Dictionary = {}
## What `takes` found: prefix -> its files.
static var _listed: Dictionary = {}
## How many decode jobs `load_bank` started (a suite reads it).
static var stat_jobs := 0


## Interleaved stereo frames for `path`, resampled to the device rate.
## Mono sources are duplicated to both channels — a hum or a click is a point
## source, and the emitter spatialises it anyway.
##
## Synchronous: on a Quest the NES pad's 56 takes were 300 ms of one frame this
## way. Something that does not need the frames THIS frame uses `load_bank`.
static func load_frames(path: String) -> PackedVector2Array:
	var rate := AudioServer.get_mix_rate()
	var key := _key(path, rate)
	if _cache.has(key):
		return _cache[key]
	var frames := _load_and_convert(path, rate)
	if not frames.is_empty():
		_cache[key] = frames
	return frames


## Every numbered take of a sound, `<prefix>_01.wav` counting up until one is missing.
## Looked for once a launch: each look asks every resource loader about the file, and
## the 50 a console and its pad look for were 4.6 ms of EVERY spawn on a desktop.
## ResourceLoader.exists(), never FileAccess.file_exists() -- the latter is false in
## an exported build, where res:// paths are remapped into the pck.
static func takes(prefix: String) -> PackedStringArray:
	if _listed.has(prefix):
		return _listed[prefix]
	var out := PackedStringArray()
	while ResourceLoader.exists("%s_%02d.wav" % [prefix, out.size() + 1]):
		out.append("%s_%02d.wav" % [prefix, out.size() + 1])
	if out.is_empty():
		push_warning("[PcmClip] no %s_NN.wav" % prefix)
	_listed[prefix] = out
	return out


## A pack was mounted: it may bring takes of its own, so they are looked for, and decoded, again.
static func forget() -> void:
	_listed.clear()
	_cache.clear()


## A bank of takes, returned at once and filled as they are decoded on the worker
## pool: what is cached already is in it now, the rest arrives a few frames later
## (in the order the takes finish, which for interchangeable takes is no matter).
## A caller plays nothing from an empty bank, so a click in the first moments
## after a spawn is silent where it used to freeze the spawn. A take another bank
## is already waiting on is not decoded twice.
static func load_bank(paths: PackedStringArray) -> Array:
	var bank: Array = []
	var rate := AudioServer.get_mix_rate()
	var todo := PackedStringArray()
	for path in paths:
		var key := _key(path, rate)
		if _cache.has(key):
			bank.append(_cache[key])
		elif _pending.has(key):
			(_pending[key] as Array).append(bank)
		else:
			_pending[key] = [bank]
			todo.append(path)
	if todo.is_empty():
		return bank
	stat_jobs += 1
	BackgroundTask.start(func() -> void:
		var began := Time.get_ticks_usec()
		var done: Array = []
		for path in todo:
			done.append(_load_and_convert(path, rate))
		PcmClip._land.call_deferred(todo, done, rate, (Time.get_ticks_usec() - began) / 1000.0),
		false, "decode %d sound takes" % todo.size())
	return bank


## Main thread: a decode job's takes into the cache and every bank waiting on them.
static func _land(paths: PackedStringArray, frames: Array, rate: float, took_ms: float) -> void:
	var kb := 0
	for i in paths.size():
		var key := _key(paths[i], rate)
		var waiting: Array = _pending.get(key, [])
		_pending.erase(key)
		var take: PackedVector2Array = frames[i]
		if take.is_empty():
			continue
		kb += int(take.size() * 8 / 1024.0)
		_cache[key] = take
		for bank: Array in waiting:
			bank.append(take)
	print("[PcmClip] decoded %d takes (%d KB) in %.1f ms off the main thread: %s" % [paths.size(), kb, took_ms,
		paths[0].get_file()])


static func _key(path: String, rate: float) -> String:
	return "%s@%d" % [path, int(rate)]


## Load, decode and resample one file. Touches no shared state, so it is safe on
## a worker thread.
static func _load_and_convert(path: String, rate: float) -> PackedVector2Array:
	var stream := load(path) as AudioStreamWAV
	if stream == null:
		push_warning("[PcmClip] %s is not an AudioStreamWAV" % path)
		return PackedVector2Array()
	var mono := _decode(stream)
	if mono.is_empty():
		return PackedVector2Array()
	return _resample(mono, float(stream.mix_rate), rate)


## Decode to float samples in -1..1. Handles the 8- and 16-bit PCM formats the
## importer produces; IMA-ADPCM and QOA are compressed and would need the engine's
## own decoder, so they are refused loudly rather than silently played as noise.
static func _decode(stream: AudioStreamWAV) -> PackedVector2Array:
	var data := stream.data
	var out: PackedVector2Array = []
	match stream.format:
		AudioStreamWAV.FORMAT_16_BITS:
			var step := 4 if stream.stereo else 2
			@warning_ignore("integer_division")
			var count := data.size() / step
			out.resize(count)
			for i in count:
				var l := float(data.decode_s16(i * step)) / 32768.0
				var r := float(data.decode_s16(i * step + 2)) / 32768.0 if stream.stereo else l
				out[i] = Vector2(l, r)
		AudioStreamWAV.FORMAT_8_BITS:
			var step8 := 2 if stream.stereo else 1
			@warning_ignore("integer_division")
			var count8 := data.size() / step8
			out.resize(count8)
			for i in count8:
				var l8 := (float(data.decode_s8(i * step8)) / 128.0)
				var r8 := (float(data.decode_s8(i * step8 + 1)) / 128.0) if stream.stereo else l8
				out[i] = Vector2(l8, r8)
		_:
			push_warning("[PcmClip] %s is compressed (format %d); import it as " %
					[stream.resource_path, stream.format] + "uncompressed PCM")
	return out


## Linear resample. Good enough here: the only content near Nyquist is the CRT's
## 15734 Hz whine, which sits well below 44100/2, so there is nothing to alias.
static func _resample(src: PackedVector2Array, from_rate: float, to_rate: float) -> PackedVector2Array:
	if src.is_empty() or is_equal_approx(from_rate, to_rate) or from_rate <= 0.0:
		return src
	var ratio := from_rate / to_rate
	var count := int(float(src.size()) / ratio)
	var out: PackedVector2Array = []
	out.resize(count)
	var last := src.size() - 1
	for i in count:
		var pos := float(i) * ratio
		var a := int(pos)
		var f := pos - float(a)
		var b := mini(a + 1, last)
		out[i] = src[a].lerp(src[b], f)
	return out
