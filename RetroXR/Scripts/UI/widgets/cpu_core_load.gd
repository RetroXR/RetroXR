## CpuCoreLoad — how busy each CPU core has been since the last call, for PerfHud.
##
## Whole-machine figures: whatever else the device runs is in them, RetroXR's own
## share is not separated out.
##
## Two sources, tried in order:
##   /proc/stat   busy and idle ticks per core. Desktop Linux.
##   cpuidle      microseconds each core has spent in its idle states. A Quest
##                refuses an app /proc/stat (SELinux) and allows these; checked
##                against /proc/stat from adb on a Quest 3, the two agree within
##                about 4 points on every core, 2026-12-25.
## Neither exists on Windows or macOS, where available() is false.
##
## cpuidle counts a sleep only as the core WAKES, so a core asleep for a whole
## window would read as fully busy. Cores wake many times a second here, so a
## window of a second or more does not meet it.
class_name CpuCoreLoad
extends RefCounted

const PROC_STAT := "/proc/stat"
const CPU_DIR := "/sys/devices/system/cpu"

var _stat_path: String
var _use_stat := false
## Core number -> its cpuidle state files. Found once: which cores exist is fixed.
var _idle_files: Dictionary = {}
var _cores: Array[int] = []
## Core number -> [idle, total] at the last call. Any unit: only the ratio is used.
## 64-bit on purpose: cpuidle's microseconds pass 2^31 after 36 minutes, so no Vector2i.
var _last: Dictionary = {}


## The paths are arguments so that a suite can point them at files of its own.
func _init(stat_path := PROC_STAT, cpu_dir := CPU_DIR) -> void:
	_stat_path = stat_path
	var from_stat := _read_stat()
	if not from_stat.is_empty():
		_use_stat = true
		_cores.assign(from_stat.keys())
	else:
		_find_idle_files(cpu_dir)
		_cores.assign(_idle_files.keys())
	_cores.sort()
	print("[PerfHud] cpu core load: %d cores from %s" % [_cores.size(),
		"none readable" if _cores.is_empty() else (_stat_path if _use_stat else "cpuidle")])


func available() -> bool:
	return not _cores.is_empty()


## Percent busy per core, in core order, since the previous call. -1 where there
## is nothing to compare: the first call, and a core that is switched off.
func sample() -> PackedInt32Array:
	var now := _read_stat() if _use_stat else _read_idle()
	var out := PackedInt32Array()
	for core in _cores:
		out.append(busy_percent(_last[core], now[core]) if _last.has(core) and now.has(core) else -1)
	_last = now
	return out


static func busy_percent(before: PackedInt64Array, after: PackedInt64Array) -> int:
	var total := after[1] - before[1]
	if total <= 0:
		return -1
	return clampi(roundi(100.0 * (1.0 - float(after[0] - before[0]) / float(total))), 0, 100)


## "cpu3 user nice system idle iowait irq softirq steal …" per core. The first
## line, "cpu" alone, is all of them together.
func _read_stat() -> Dictionary:
	var out := {}
	var file := FileAccess.open(_stat_path, FileAccess.READ)
	if file == null:
		return out
	while not file.eof_reached():
		var fields := file.get_line().split(" ", false)
		if fields.size() < 6 or not fields[0].begins_with("cpu"):
			break
		if not fields[0].substr(3).is_valid_int():
			continue
		var total := 0
		# Up to steal: guest time, after it, is already counted in user.
		for i in range(1, mini(fields.size(), 9)):
			total += fields[i].to_int()
		out[fields[0].substr(3).to_int()] = PackedInt64Array([fields[4].to_int() + fields[5].to_int(), total])
	return out


func _find_idle_files(cpu_dir: String) -> void:
	var dir := DirAccess.open(cpu_dir)
	if dir == null:
		return
	for entry: String in dir.get_directories():
		if not entry.begins_with("cpu") or not entry.substr(3).is_valid_int():
			continue
		var idle_dir := "%s/%s/cpuidle" % [cpu_dir, entry]
		var states := DirAccess.open(idle_dir)
		if states == null:
			continue
		var files := PackedStringArray()
		for state: String in states.get_directories():
			var path := "%s/%s/time" % [idle_dir, state]
			if state.begins_with("state") and _read_line(path).is_valid_int():
				files.append(path)
		if not files.is_empty():
			_idle_files[entry.substr(3).to_int()] = files


func _read_idle() -> Dictionary:
	var out := {}
	for core: int in _idle_files:
		var idle := 0
		var whole := true
		for path: String in _idle_files[core]:
			var line := _read_line(path)
			if not line.is_valid_int():
				whole = false
				break
			idle += line.to_int()
		if whole:
			out[core] = PackedInt64Array([idle, Time.get_ticks_usec()])
	return out


## get_line, not get_as_text: sysfs claims a size it does not fill (see PerfHud).
func _read_line(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	return "" if file == null else file.get_line().strip_edges()
