## UnitShake -- an expansion unit seen to shake while its motor runs (the DS Rumble Pak), as JumpPack shows its own.
##
## Only the drawing moves: the unit's body, its shapes and its seat stay where they are. Built on a unit the first time
## its motor turns, and quiet otherwise.
class_name UnitShake
extends Node

## How far the shell is thrown at full strength, in meters.
const AMPLITUDE := 0.0004

var _level := 0.0
## [node, its resting position] for each drawn part (the shell and its levels, or the plain box).
var _parts: Array = []


## Drive `unit`'s motor at `level`, 0..1. The core sends it every frame.
static func drive(unit: RetroExpansion, level: float) -> void:
	var shake := unit.get_node_or_null("UnitShake") as UnitShake
	if shake == null:
		if level <= 0.0:
			return
		shake = UnitShake.new()
		shake.name = "UnitShake"
		unit.add_child(shake)
	shake.set_level(level)


static func level_of(unit: RetroExpansion) -> float:
	var shake := unit.get_node_or_null("UnitShake") as UnitShake
	return shake._level if shake != null else 0.0


func set_level(level: float) -> void:
	var was := _level
	_level = clampf(level, 0.0, 1.0)
	if (_level > 0.0) == (was > 0.0):
		return
	if _level > 0.0:
		_parts.clear()
		for child in get_parent().get_children():
			if child is Node3D and (str(child.name) == "Body" or str(child.name).begins_with("Shell")):
				_parts.append([child, (child as Node3D).position])
	else:
		for part: Array in _parts:
			(part[0] as Node3D).position = part[1]
	print("[UnitShake] %s: motor %s" % [get_parent().name, "on (%.2f)" % _level if _level > 0.0 else "off"])
	set_process(_level > 0.0)


func _process(_delta: float) -> void:
	var reach := AMPLITUDE * _level
	for part: Array in _parts:
		(part[0] as Node3D).position = (part[1] as Vector3) + Vector3(randf_range(-reach, reach),
			randf_range(-reach, reach) * 0.5, randf_range(-reach, reach))
