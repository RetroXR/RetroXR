## MenuFrameCosts — what the menu's own code spent this frame, by name, for a
## probe to put beside a late frame (DevTools/perf/menu_tiles_probe). Off unless
## a probe switches it on; then a few dictionary writes a frame.
class_name MenuFrameCosts
extends RefCounted

static var on := false
static var _spent: Dictionary = {}
## Since the last totals(): name -> [ms, times]. A name's "(N)" is left off, so
## "tile rows (2)" and "tile rows (3)" are one line.
static var _total: Dictionary = {}


## Usage: var t := MenuFrameCosts.begin() ... MenuFrameCosts.end("what", t)
static func begin() -> int:
	return Time.get_ticks_usec() if on else 0


static func end(what: String, began: int) -> void:
	if not on or began == 0:
		return
	var ms := (Time.get_ticks_usec() - began) / 1000.0
	_spent[what] = float(_spent.get(what, 0.0)) + ms
	var sum: Array = _total.get_or_add(what.get_slice(" (", 0), [0.0, 0])
	sum[0] += ms
	sum[1] += 1


## This frame's costs over `least` ms as "name 1.2, other 3.4", and start a new frame.
static func take(least := 0.5) -> String:
	var parts := PackedStringArray()
	for what: String in _spent:
		if float(_spent[what]) >= least:
			parts.append("%s %.1f" % [what, float(_spent[what])])
	_spent.clear()
	return ", ".join(parts)


## Everything spent since the last call, largest first, as "name 12.3 ms in 20", and start again.
## A frame's worth says which frame was late; this says what a whole page cost.
static func totals() -> String:
	var names := _total.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return float(_total[a][0]) > float(_total[b][0]))
	var parts := PackedStringArray()
	for what: String in names:
		parts.append("%s %.1f ms in %d" % [what, float(_total[what][0]), int(_total[what][1])])
	_total.clear()
	return ", ".join(parts)
