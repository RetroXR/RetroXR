## PcmClip: recorded takes decoded on the worker pool (`load_bank`).
##
## The NES pad decoded its 56 takes in its _ready, 300 ms of one frame on a Quest the first time a pad was built (the
## spawn menu's tiles made that a freeze). A bank is now returned empty and filled off the main thread; these hold it to
## the frames the synchronous decode makes, to one job for takes several banks ask for, and to a cached take arriving at
## once.
extends "res://Tests/test_suite.gd"

const TAKES: Array[String] = [
	"res://Audio/nes/nes_cart_insert_01.wav",
	"res://Audio/nes/nes_cart_insert_02.wav",
]


func _ready() -> void:
	suite_tag = "pcm"
	get_tree().create_timer(60.0).timeout.connect(func() -> void:
		print("[pcm] TIMED OUT")
		get_tree().quit(1))
	await _run()
	_finish()


func _run() -> void:
	var paths := PackedStringArray(TAKES)
	var jobs := PcmClip.stat_jobs
	var a := PcmClip.load_bank(paths)
	var b := PcmClip.load_bank(paths)
	_ok(a.is_empty() and b.is_empty(), "bank: returned at once, empty, before anything is decoded")
	_ok(PcmClip.stat_jobs == jobs + 1, "bank: two banks asking for the same takes at once start ONE decode job")
	var landed := await _wait_until(func() -> bool: return a.size() == 2 and b.size() == 2, 10.0)
	_ok(landed, "bank: both banks are filled from the worker pool", "a=%d b=%d" % [a.size(), b.size()])
	if not landed:
		return
	# The reference: decoded here by the same steps, bypassing the cache.
	var direct: Array = []
	for path in TAKES:
		direct.append(PcmClip._load_and_convert(path, AudioServer.get_mix_rate()))
	var same := true
	for take: PackedVector2Array in a:
		if not direct.has(take):
			same = false
	_ok(same and (direct[0] as PackedVector2Array).size() > 1000,
		"bank: each take is the synchronous decode's, frame for frame (%d frames)" % (direct[0] as PackedVector2Array).size())
	_ok(a[0] == b[0] or a[0] == b[1], "bank: the two banks share the takes")
	var c := PcmClip.load_bank(paths)
	_ok(c.size() == 2 and PcmClip.stat_jobs == jobs + 1, "bank: takes decoded already are in a new bank at once, no job")
	_ok(PcmClip.load_frames(TAKES[0]) == direct[0], "frames: the synchronous call reads the same cache")
	var none := PcmClip.load_bank(PackedStringArray())
	_ok(none.is_empty() and PcmClip.stat_jobs == jobs + 1, "bank: no paths, no job")
	_takes()


## The numbered takes of a sound: all there are, in order, and looked for once a launch.
func _takes() -> void:
	var there := PackedStringArray()
	for file in ResourceLoader.list_directory("res://Audio/nes/"):
		if file.begins_with("nes_cart_insert_") and file.ends_with(".wav"):
			there.append("res://Audio/nes/" + file)
	there.sort()
	var found := PcmClip.takes("res://Audio/nes/nes_cart_insert")
	_ok(found == there and found.size() >= 2, "takes: every numbered file of the sound, in order", "%d of %d" % [found.size(), there.size()])
	_ok(PcmClip._listed.get("res://Audio/nes/nes_cart_insert") == there, "takes: what was found is kept")
	# Marked, so that a second look at the disk would show.
	PcmClip._listed["res://Audio/nes/nes_cart_insert"] = PackedStringArray(["kept"])
	_ok(PcmClip.takes("res://Audio/nes/nes_cart_insert") == PackedStringArray(["kept"]), "takes: not looked for again")
	PcmClip.forget()
	_ok(PcmClip.takes("res://Audio/nes/nes_cart_insert") == there, "takes: looked for again once a pack was mounted")
	_ok(PcmClip._cache.is_empty(), "takes: ...and decoded again, a pack may replace one")
