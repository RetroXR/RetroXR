## CpuCoreLoad: the performance overlay's "cpu cores %" row, read from files of
## our own laid out as the kernel's are.
##   godot --headless --path RetroXR res://Tests/cpu_core_load_tests.tscn
extends "res://Tests/test_suite.gd"

const ROOT := "user://cpu_core_load_tests"
const STAT := ROOT + "/stat"
const CPUS := ROOT + "/cpu"
const NONE := ROOT + "/absent"


func _ready() -> void:
	_clear()
	_stat()
	await _idle()
	_nothing_readable()
	_text()
	_clear()
	_finish()


func _stat() -> void:
	# iowait (the fifth figure) is idle; guest (the ninth) is already inside user.
	_write(STAT, "cpu  300 0 0 700 0 0 0 0 0 0\ncpu0 100 0 0 800 100 0 0 0 0 0\ncpu1 100 0 0 900 0 0 0 0 0 0\nintr 5 6 7 8 9 10\n")
	var cores := CpuCoreLoad.new(STAT, NONE)
	_ok(cores.available(), "stat/a readable /proc/stat is used")
	_ok(cores.sample() == PackedInt32Array([-1, -1]), "stat/the first call has nothing to compare")
	_write(STAT, "cpu  300 0 0 700 0 0 0 0 0 0\ncpu0 125 0 0 850 125 0 0 0 900 0\ncpu1 200 0 0 900 0 0 0 0 0 0\nintr 5 6 7 8 9 10\n")
	_ok(cores.sample() == PackedInt32Array([25, 100]), "stat/busy is what was not idle, core by core")
	_write(STAT, "cpu  300 0 0 700 0 0 0 0 0 0\ncpu0 125 0 0 950 125 0 0 0 900 0\nintr 5 6 7 8 9 10\n")
	_ok(cores.sample() == PackedInt32Array([0, -1]), "stat/a core switched off has no figure")


func _idle() -> void:
	# The size a Quest 3's are. Core 0 starts 1 ms short of where 32 bits wrap, and crosses it below.
	var base := [27917244304, 30437748205]
	for core in 2:
		_write_idle(core, base[core], 42120)
	DirAccess.make_dir_recursive_absolute(CPUS + "/cpuidle")
	DirAccess.make_dir_recursive_absolute(CPUS + "/cpu6")
	var cores := CpuCoreLoad.new(NONE, CPUS)
	_ok(cores.available(), "idle/cpuidle is used where /proc/stat is refused")
	var first := cores.sample()
	_ok(first == PackedInt32Array([-1, -1]), "idle/cores with no cpuidle are left out: %s" % first)
	var from := Time.get_ticks_usec()
	await get_tree().create_timer(0.5).timeout
	# Core 0 slept half the time, split over two states; core 1 never slept.
	var slept := Time.get_ticks_usec() - from
	_write_idle(0, base[0] + slept / 4, 42120 + slept / 4)
	var got := cores.sample()
	_ok(absi(got[0] - 50) <= 10, "idle/a core asleep half the time reads about 50: %s" % got)
	_ok(got[1] == 100, "idle/a core that never slept reads 100: %s" % got)


func _nothing_readable() -> void:
	var cores := CpuCoreLoad.new(NONE, NONE)
	_ok(not cores.available() and cores.sample().is_empty(), "none/no source, no cores and no row")


func _text() -> void:
	_ok(PerfHud._cores_text(PackedInt32Array([35, 31, -1, 100])) == "35  31  -  100", "text/cores in order")
	_ok(PerfHud._cores_text(PackedInt32Array([1, 2, 3, 4, 5, 6, 7])) == "1  2  3  4  5  6\n7", "text/six to a line")


func _write_idle(core: int, state0: int, state1: int) -> void:
	_write("%s/cpu%d/cpuidle/state0/time" % [CPUS, core], "%d\n" % state0)
	_write("%s/cpu%d/cpuidle/state1/time" % [CPUS, core], "%d\n" % state1)


func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _clear(dir := ROOT) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub in DirAccess.get_directories_at(dir):
		_clear(dir + "/" + sub)
	for file in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + file)
	DirAccess.remove_absolute(dir)
