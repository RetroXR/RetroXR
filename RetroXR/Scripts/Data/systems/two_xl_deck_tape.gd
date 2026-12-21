## TwoXlDeckTape — a 2-XL cassette in an ordinary cassette deck, heard as a real deck hears one.
##
## A 2-XL tape holds four tracks recorded in the same direction: a stereo deck reads two at a time.
##   - Side A: track 1 in the left channel, track 2 in the right, together (two answers at once).
##   - Side B: tracks 3 (left) and 4 (right), backwards (the tape runs the other way under the head).
## A mono deck sums the two channels: that is the deck's business, not this file's.
##
## The deck plays albums (a folder of audio files, RetroAudioPlayer through VLC), so the two sides are written as a
## small album: `Side A.wav`, `Side B.wav` and a playlist cutting them with `#SIDE B` (RomLibrary.music_sides). The
## decks are not changed: the cassette answers `get_album_path()` as any music medium does (RetroCartridge).
##
## Size: 8-bit stereo at DECK_RATE (tape-voice quality), about 1.3 MB a minute per side; DECK_KEEP cassettes are kept,
## the oldest deleted. The tracks are decoded with Godot's own MP3 decoder (AudioStreamPlayback.mix_audio) in a worker
## thread; until a cassette's album is written the deck finds no tracks, and PLAY looks again (RetroAudioPlayer.play).
class_name TwoXlDeckTape
extends RefCounted

const DECK_RATE := 11025
const DECK_DIR := "user://two_xl_deck"
const DECK_KEEP := 3
const PLAYLIST := "sides.m3u"
const SIDE_A := "Side A.wav"
const SIDE_B := "Side B.wav"
const CHUNK := 65536

static var _jobs := {}
static var _lock := Mutex.new()


## The album a deck plays for `media` (a RetroCartridge): "" when it is no good 2-XL cassette or lies in a 2-XL robot
## (which plays it through its core). Starts writing the album when it is not there yet.
static func album_for(media: Node) -> String:
	if media == null or TwoXlCassette.classify(media)["format"] != TwoXlCassette.FORMAT_FOUR_TRACK:
		return ""
	var up := media.get_parent()
	while up != null:
		if up.is_in_group("two_xl_robot"):
			return ""
		up = up.get_parent()
	var rom := str(media.get("rom_path"))
	var dir := album_dir(rom)
	if not is_written(dir):
		start(rom)
	return ProjectSettings.globalize_path(dir)


## Where `rom`'s album goes: one folder per cassette file and its modification time.
static func album_dir(rom: String) -> String:
	return DECK_DIR.path_join(("%s|%d" % [rom, FileAccess.get_modified_time(rom)]).md5_text())


static func is_written(dir: String) -> bool:
	return FileAccess.file_exists(dir.path_join(PLAYLIST))


## Write `rom`'s album in a worker thread (once at a time per cassette).
static func start(rom: String) -> void:
	var dir := album_dir(rom)
	_lock.lock()
	var busy := _jobs.has(dir)
	if not busy:
		_jobs[dir] = WorkerThreadPool.add_task(func() -> void:
			write(rom)
			_lock.lock()
			_jobs.erase(dir)
			_lock.unlock(), false, "2-XL deck tape")
	_lock.unlock()
	if not busy:
		print("[2-XL] deck tape: writing %s's sides for a cassette deck" % rom.get_file())


static func is_busy(rom: String) -> bool:
	_lock.lock()
	var busy := _jobs.has(album_dir(rom))
	_lock.unlock()
	return busy


## Write `rom`'s album now (the worker's job; a test calls it). True when written.
static func write(rom: String) -> bool:
	var dir := album_dir(rom)
	if is_written(dir):
		return true
	var info := TwoXlCassette.inspect(rom)
	if not bool(info["ok"]):
		push_warning("[2-XL] deck tape: %s: %s" % [rom.get_file(), info["error"]])
		return false
	var t0 := Time.get_ticks_msec()
	var zip := ZIPReader.new()
	if zip.open(rom) != OK:
		return false
	var mono: Array[PackedByteArray] = []
	for entry: String in info["tracks"]:
		mono.append(decode_mono(zip.read_file(entry)))
	zip.close()
	var part := dir + ".part"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(part))
	var ok := write_wav(part.path_join(SIDE_A), mono[0], mono[1], false) \
		and write_wav(part.path_join(SIDE_B), mono[2], mono[3], true)
	var f := FileAccess.open(part.path_join(PLAYLIST), FileAccess.WRITE)
	ok = ok and f != null
	if f:
		f.store_string("%s\n#SIDE B\n%s\n" % [SIDE_A, SIDE_B])
		f.close()
	if ok:
		ok = DirAccess.rename_absolute(ProjectSettings.globalize_path(part), ProjectSettings.globalize_path(dir)) == OK
	if not ok:
		_remove(part)
		push_warning("[2-XL] deck tape: could not write %s" % dir)
		return false
	print("[2-XL] deck tape: %s written in %.1f s" % [rom.get_file(), (Time.get_ticks_msec() - t0) / 1000.0])
	_prune(dir)
	return true


## An MP3 decoded to 8-bit unsigned mono at DECK_RATE (its two channels summed).
static func decode_mono(mp3: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray()
	var s := AudioStreamMP3.new()
	s.data = mp3
	if s.get_length() <= 0.0:
		return out
	var pb := s.instantiate_playback()
	pb.start(0.0)
	var mix := AudioServer.get_mix_rate()
	var frames := int(s.get_length() * DECK_RATE)
	out.resize(frames)
	var at := 0
	while at < frames:
		var chunk := pb.mix_audio(mix / DECK_RATE, mini(CHUNK, frames - at))
		if chunk.is_empty():
			break
		for i in chunk.size():
			var v := chunk[i]
			out[at + i] = clampi(int((v.x + v.y) * 63.5) + 128, 0, 255)
		at += chunk.size()
	out.resize(at)
	return out


## Two mono 8-bit tracks as a stereo WAV (left, right; the shorter padded with silence), backwards if `reverse`.
static func write_wav(path: String, left: PackedByteArray, right: PackedByteArray, reverse: bool) -> bool:
	var n := maxi(left.size(), right.size())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer("RIFF".to_ascii_buffer())
	f.store_32(36 + n * 2)
	f.store_buffer("WAVEfmt ".to_ascii_buffer())
	f.store_32(16)
	f.store_16(1)                 # PCM
	f.store_16(2)                 # channels
	f.store_32(DECK_RATE)
	f.store_32(DECK_RATE * 2)     # bytes a second
	f.store_16(2)                 # bytes a frame
	f.store_16(8)                 # bits
	f.store_buffer("data".to_ascii_buffer())
	f.store_32(n * 2)
	var buf := PackedByteArray()
	var at := 0
	while at < n:
		var m := mini(CHUNK, n - at)
		buf.resize(m * 2)
		for i in m:
			var k := n - 1 - (at + i) if reverse else at + i
			buf[i * 2] = left[k] if k < left.size() else 128
			buf[i * 2 + 1] = right[k] if k < right.size() else 128
		f.store_buffer(buf)
		at += m
	f.close()
	return true


## Keep the DECK_KEEP newest albums (and `keep`).
static func _prune(keep: String) -> void:
	var root := ProjectSettings.globalize_path(DECK_DIR)
	var dirs: Array = []
	for d in DirAccess.get_directories_at(root):
		var p := root.path_join(d)
		dirs.append([FileAccess.get_modified_time(p.path_join(PLAYLIST)), p])
	dirs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for i in range(DECK_KEEP, dirs.size()):
		if str(dirs[i][1]) != ProjectSettings.globalize_path(keep):
			_remove(dirs[i][1])


static func _remove(dir: String) -> void:
	var abs_dir := ProjectSettings.globalize_path(dir)
	if not DirAccess.dir_exists_absolute(abs_dir):
		return
	for f in DirAccess.get_files_at(abs_dir):
		DirAccess.remove_absolute(abs_dir.path_join(f))
	DirAccess.remove_absolute(abs_dir)
