## TwoXlHeadTape — a music cassette in a 2-XL robot, heard as the toy's head reads it: one track at a time.
##
## The 2-XL's head reads one of a tape's four tracks, the answer key down picks which, and the tape always runs the
## way of the side facing out (the side seated, A or B). So, with side A out:
##   - key 1: side A's left channel; key 2: side A's right channel;
##   - key 3: side B's left channel, key 4: side B's right, both backwards (side B's tracks run the other way).
## With side B out the two sides change places. Nothing else is interactive: the keys only change what is heard, and the
## tape keeps its place when they do.
##
## The robot plays files (RetroAudioPlayer, VLC), so each track is written as one mono WAV a whole side long, all four on
## the facing side's time: track k at t seconds is what the head hears at t seconds into that side. Side B's tracks are
## reversed along the same time, as the tape lies (its start at the facing side's end). The music is decoded with
## Godot's own decoders (TwoXlDeckTape.decode_stereo: MP3, Ogg Vorbis, WAV); a track in another format is silence of
## its length. The shared player is not changed: the robot hands it one of these files at a time.
##
## Cost: written once per album and facing side, in a worker thread (tens of seconds for a long album: the robot waits
## and then plays). 8-bit mono at HEAD_RATE, about 0.5 MB a minute a track, so 4 tracks of a C60's 30-minute side are
## about 58 MB; HEAD_KEEP albums are kept, the oldest deleted.
class_name TwoXlHeadTape
extends RefCounted

const HEAD_RATE := 8000
const HEAD_DIR := "user://two_xl_head"
const HEAD_KEEP := 2
const LAYOUT := "layout.json"

static var _jobs := {}
static var _lock := Mutex.new()
## Folder -> WeakRefs of the robots waiting for it (main thread only).
static var _waiting := {}


## Where `album`'s tracks for a head facing `side` (0 A, 1 B) go: one folder per album, side and modification time.
static func head_dir(album: String, side: int) -> String:
	return HEAD_DIR.path_join(("%s|%d|%d" % [album, side, _album_time(album)]).md5_text())


static func _album_time(album: String) -> int:
	var t := FileAccess.get_modified_time(album)
	for f in DirAccess.get_files_at(album):
		t = maxi(t, FileAccess.get_modified_time(album.path_join(f)))
	return t


static func is_written(dir: String) -> bool:
	return FileAccess.file_exists(dir.path_join(LAYOUT))


## The file key `key` (1..4) hears.
static func track_file(dir: String, key: int) -> String:
	return ProjectSettings.globalize_path(dir.path_join("track%d.wav" % clampi(key, 1, 4)))


## {side_len, lens}: the facing side's length (s) and its tracks' lengths (s), as written.
static func layout(dir: String) -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(LAYOUT)))
	if not (d is Dictionary):
		return {}
	return d


## Write `album`'s tracks for `side` in a worker thread; `robot` is told when they are written (`_head_tape_written`).
static func start(album: String, side: int, robot: Object) -> void:
	var dir := head_dir(album, side)
	var refs: Array = _waiting.get(dir, [])
	refs.append(weakref(robot))
	_waiting[dir] = refs
	_lock.lock()
	var busy := _jobs.has(dir)
	if not busy:
		_jobs[dir] = WorkerThreadPool.add_task(func() -> void:
			write(album, side)
			_lock.lock()
			_jobs.erase(dir)
			_lock.unlock()
			Callable(TwoXlHeadTape, "_deliver").call_deferred(dir), false, "2-XL head tape")
	_lock.unlock()
	if not busy:
		print("[2-XL] head tape: writing %s's four tracks (side %s out)" % [album.get_file(), TapeSides.side_name(side)])


static func _deliver(dir: String) -> void:
	var refs: Array = _waiting.get(dir, [])
	_waiting.erase(dir)
	for ref: WeakRef in refs:
		var robot := ref.get_ref() as Object
		if robot != null and is_instance_valid(robot):
			robot.call("_head_tape_written", dir)


## Write `album`'s four tracks for a head facing `side` now (the worker's job; a test calls it). True when written.
static func write(album: String, side: int) -> bool:
	var dir := head_dir(album, side)
	if is_written(dir):
		return true
	var t0 := Time.get_ticks_msec()
	var sides := RomLibrary.music_sides(album)
	var pcm := [_side_pcm(sides["a"] as PackedStringArray), _side_pcm(sides["b"] as PackedStringArray)]
	var facing: Dictionary = pcm[side]
	var other: Dictionary = pcm[1 - side]
	var side_len := TapeSides.side_s(TapeSides.tape_minutes(TapeSides.music_s(pcm[0]["lens"]),
		TapeSides.music_s(pcm[1]["lens"])))
	var n := int(side_len * HEAD_RATE)
	var part := dir + ".part"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(part))
	var ok := TwoXlDeckTape.write_pcm(part.path_join("track1.wav"), [facing["l"]], HEAD_RATE, n, false) \
		and TwoXlDeckTape.write_pcm(part.path_join("track2.wav"), [facing["r"]], HEAD_RATE, n, false) \
		and TwoXlDeckTape.write_pcm(part.path_join("track3.wav"), [other["l"]], HEAD_RATE, n, true) \
		and TwoXlDeckTape.write_pcm(part.path_join("track4.wav"), [other["r"]], HEAD_RATE, n, true)
	var f := FileAccess.open(part.path_join(LAYOUT), FileAccess.WRITE)
	ok = ok and f != null
	if f:
		f.store_string(JSON.stringify({"side_len": side_len, "lens": Array(facing["lens"])}))
		f.close()
	if ok:
		ok = DirAccess.rename_absolute(ProjectSettings.globalize_path(part), ProjectSettings.globalize_path(dir)) == OK
	if not ok:
		TwoXlDeckTape._remove(part)
		push_warning("[2-XL] head tape: could not write %s" % dir)
		return false
	print("[2-XL] head tape: %s written in %.1f s (%.0f s a side)" % [album.get_file(),
		(Time.get_ticks_msec() - t0) / 1000.0, side_len])
	TwoXlDeckTape.prune(HEAD_DIR, LAYOUT, HEAD_KEEP, dir)
	return true


## A side's tracks end to end: {l, r} 8-bit at HEAD_RATE and {lens} each track's seconds.
static func _side_pcm(tracks: PackedStringArray) -> Dictionary:
	var l := PackedByteArray()
	var r := PackedByteArray()
	var lens := PackedFloat64Array()
	for path in tracks:
		var ch := []
		if not RemoteMedia.is_remote(path):
			ch = TwoXlDeckTape.decode_stereo(FileAccess.get_file_as_bytes(path), path.get_extension(), HEAD_RATE)
		if ch.is_empty():
			# Not a format Godot decodes (or a song on a server): its length in silence.
			var secs := maxf(MusicLengths.lengths_now(PackedStringArray([path]))[0], 0.0)
			var gap := PackedByteArray()
			gap.resize(int(secs * HEAD_RATE))
			gap.fill(128)
			ch = [gap, gap]
			push_warning("[2-XL] head tape: %s: not decoded here, silence on the tape" % path.get_file())
		l.append_array(ch[0])
		r.append_array(ch[1])
		lens.append((ch[0] as PackedByteArray).size() / float(HEAD_RATE))
	return {"l": l, "r": r, "lens": lens}
