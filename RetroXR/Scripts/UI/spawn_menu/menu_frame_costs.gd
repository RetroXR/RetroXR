## MenuFrameCosts — what the menu's own code spent this frame, by name, for a
## probe to put beside a late frame (DevTools/perf/menu_tiles_probe). Off unless
## a probe switches it on; then a few dictionary writes a frame.
class_name MenuFrameCosts
extends RefCounted

static var on := false
static var _spent: Dictionary = {}


## Usage: var t := MenuFrameCosts.begin() ... MenuFrameCosts.end("what", t)
static func begin() -> int:
	return Time.get_ticks_usec() if on else 0


static func end(what: String, began: int) -> void:
	if not on or began == 0:
		return
	_spent[what] = float(_spent.get(what, 0.0)) + (Time.get_ticks_usec() - began) / 1000.0


## This frame's costs over `least` ms as "name 1.2, other 3.4", and start a new frame.
static func take(least := 0.5) -> String:
	var parts := PackedStringArray()
	for what: String in _spent:
		if float(_spent[what]) >= least:
			parts.append("%s %.1f" % [what, float(_spent[what])])
	_spent.clear()
	return ", ".join(parts)
