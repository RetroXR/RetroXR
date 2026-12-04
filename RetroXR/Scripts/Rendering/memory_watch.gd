## MemoryWatch -- one [Memory] line whenever Godot's memory moves.
##
## A Quest's memory is diagnosed from logcat after the fact, and a jump that
## nobody logged cannot be placed afterwards (performance.md, "Memory census":
## +263 MiB of Graphics that two boots kept, with nothing in the log to say when).
## Every PERIOD_S this compares Godot's own counters with the last line it printed
## and prints again only when one has moved by STEP_MIB, so a settled room is
## silent. `other` is video less textures less buffers: what the RenderingDevice
## allocates straight from the driver (its staging pools and the transfer
## workers' staging), which neither of the other two counts.
##
## A child of QualityManager. Headless, the render counters read 0.
class_name MemoryWatch
extends Node

const PERIOD_S := 2.0
const STEP_MIB := 8.0
const MIB := 1048576.0

var _last := PackedFloat64Array()
var _t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	_t += delta
	if _t < PERIOD_S:
		return
	_t = 0.0
	var now := sample()
	if not _last.is_empty() and not _moved(now):
		return
	var line := "[Memory] video %.0f MiB = textures %.0f + buffers %.0f + other %.0f; heap %.0f MiB" % [
		now[0], now[1], now[2], now[0] - now[1] - now[2], now[3]]
	if not _last.is_empty():
		line += " (video %+.0f, textures %+.0f, buffers %+.0f, other %+.0f, heap %+.0f)" % [
			now[0] - _last[0], now[1] - _last[1], now[2] - _last[2],
			(now[0] - now[1] - now[2]) - (_last[0] - _last[1] - _last[2]), now[3] - _last[3]]
	print(line)
	_last = now


## [video, textures, buffers, heap] in MiB.
static func sample() -> PackedFloat64Array:
	return PackedFloat64Array([
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / MIB,
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / MIB,
		Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / MIB,
		Performance.get_monitor(Performance.MEMORY_STATIC) / MIB,
	])


func _moved(now: PackedFloat64Array) -> bool:
	for i in now.size():
		if absf(now[i] - _last[i]) >= STEP_MIB:
			return true
	return false
