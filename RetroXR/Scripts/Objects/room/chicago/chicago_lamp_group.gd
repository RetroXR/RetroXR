## What a wall switch gang drives in the Chicago high-rise: the game's LightSwitch (target GROUP) calls set_lit(on) on
## every node in its group, and this node is the group's one member, passing it on to the room.
extends Node

## "room", "balcony" or "bedroom".
@export var which: String = "room"


func set_lit(on: bool) -> void:
	var room := get_parent()
	if room == null or not room.has_method("set_room"):
		return
	if which == "balcony":
		room.call("set_balcony", on)
	elif which == "bedroom":
		room.call("set_bedroom", on)
	else:
		room.call("set_room", on)
