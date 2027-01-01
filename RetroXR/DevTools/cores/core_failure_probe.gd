## A core that throws an error costs its own machine and nothing else (CoreGuard in libretro-godot).
##
## Two cores side by side: one that keeps running, and one that fails where the leg says. The probe then holds that
## the failure was told with the core's own words, that the other kept its frames, that its battery save was left as
## last written, that the machine starts again, and (by the exit code) that the app still closes cleanly.
##
## The failing core is extensions/libretro-godot/tests/throwing_core.cpp, built by hand as what a real one is (MinGW
## for nearly every Windows core of the buildbot's, the NDK with its own C++ runtime for a Quest):
##
##   g++ -shared -O1 -std=c++17 -static -Iexternal/libretro-common/include tests/throwing_core.cpp \
##     -o <root>/cores/throwing_libretro.dll
##
##   "$godot" --headless --path RetroXR res://DevTools/cores/core_failure_probe.tscn -- \
##     --root=<scratch root> --core=throwing --leg=run
##
## --leg=run|load|reset|state|unload   where it fails; good: it never does (the control)
## --quit=running   close with the failed machine off and the other still running (default: both stopped)
extends Node

## On a Quest: the arguments, one a line (the probe is the main scene of an export of its own, as vlc_decode_probe).
const CFG := "user://corefailure.cfg"
const WORDS := "TEST CORE: failed in "

var _root := ""
var _core := "throwing"
var _leg := "run"
var _quit_running := false
var _failures := 0
var _said: Array[String] = []
var _refused: Array[String] = []


# printerr: stdout is buffered, and what it holds is lost with a process that dies.
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() and FileAccess.file_exists(CFG):
		args = FileAccess.get_file_as_string(CFG).split("\n", false)
	for a in args:
		if a.begins_with("--root="):
			_root = a.trim_prefix("--root=")
		elif a.begins_with("--core="):
			_core = a.trim_prefix("--core=")
		elif a.begins_with("--leg="):
			_leg = a.trim_prefix("--leg=")
		elif a == "--quit=running":
			_quit_running = true
	get_tree().create_timer(50.0).timeout.connect(func() -> void:
		printerr("[core_failure] FAIL: timed out")
		get_tree().quit(1))
	for mode in ["good", _leg]:
		var f := FileAccess.open(_root.path_join(mode + ".bin"), FileAccess.WRITE)
		if f == null:
			printerr("[core_failure] FAIL: --root must be a folder that can be written (%s)" % _root)
			get_tree().quit(1)
			return
		f.store_8(0)
	var other := _machine("good")
	await _seconds(1.0)
	var lib := _machine(_leg)
	if _leg == "reset":
		await _seconds(1.0)
		lib.call("RequestReset")
	elif _leg == "state":
		await _seconds(1.0)
		lib.call("RequestSaveState", 1)
	await _seconds(3.0)

	var told := _refused if _leg == "load" else _said
	# One that fails as it is put away has nobody left to tell: the log says it, and the next start must be a sound one.
	if _leg == "good" or _leg == "unload":
		_ok(_said.is_empty() and _refused.is_empty(), "a core that does not fail is not said to (%s %s)" % [_said, _refused])
		_ok(int(lib.call("GetFrameCount")) > 60, "and runs")
	else:
		_ok(told.size() == 1 and told[0].contains(WORDS + _leg), "told once, in its own words: %s" % [told])
		_ok((_said if _leg == "load" else _refused).is_empty(), "and by the one signal")
	var before := int(other.call("GetFrameCount"))
	await _seconds(1.0)
	var ran := int(other.call("GetFrameCount")) - before
	_ok(ran > 40, "the other machine runs on (%d frames in a second)" % ran)
	if _leg == "run":
		# The first write is ten seconds in, and the failure came after one: a save the core never finished is not written.
		_ok(not FileAccess.file_exists(_save(_leg)), "nothing is saved out of the failed core")

	lib.call("StopContent")
	await _seconds(0.5)
	lib.call("StartContent", _root, _core, _root.path_join("good.bin"))
	# Its start takes a second, more with other probes beside it. The count begins at 0 with the run.
	var again := [0, 0]
	for _i in 40:
		await _seconds(0.25)
		again = [again[1], int(lib.call("GetFrameCount"))]
		if again[1] > again[0] and again[1] > 30 and _i > 8:
			break
	_ok(again[1] > again[0] and again[1] > 30, "the machine starts again (%d frames)" % again[1])
	lib.call("StopContent")
	if not _quit_running:
		other.call("StopContent")
	await _seconds(0.7)
	_ok(FileAccess.file_exists(_save(_leg)), "and a run that ends well is saved")
	printerr("[core_failure] %s %s: %d failure(s)" % ["PASS" if _failures == 0 else "FAIL", _leg, _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _machine(mode: String) -> Node:
	var lib := ClassDB.instantiate("Libretro") as Node
	add_child(lib)
	DirAccess.remove_absolute(_save(mode))
	lib.call("SetSramPath", _save(mode))
	lib.connect("content_load_failed", func(reason: String) -> void: _refused.append(reason))
	if lib.has_signal("core_failed"):
		lib.connect("core_failed", func(message: String) -> void: _said.append(message))
	else:
		printerr("[core_failure] this library has no core_failed: the app is about to close")
	lib.call("StartContent", _root, _core, _root.path_join(mode + ".bin"))
	return lib


func _save(mode: String) -> String:
	return _root.path_join("save_%s.srm" % mode)


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _ok(pass_: bool, what: String) -> void:
	printerr("[core_failure] %s %s" % ["ok  " if pass_ else "FAIL", what])
	if not pass_:
		_failures += 1
