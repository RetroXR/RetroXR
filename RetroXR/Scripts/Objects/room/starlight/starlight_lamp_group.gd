## What a wall switch gang drives in the Starlight Arcade: the game's LightSwitch (target GROUP) calls
## set_lit(on) on every node in its group, and this node is the group's one member, passing it on to the room.
extends Node

## "spots" or "house".
@export var which: String = "spots"


func set_lit(on: bool) -> void:
	var room := get_parent()
	if room == null or not room.has_method("set_spots"):
		return
	if which == "house":
		room.call("set_house", on)
	else:
		room.call("set_spots", on)
