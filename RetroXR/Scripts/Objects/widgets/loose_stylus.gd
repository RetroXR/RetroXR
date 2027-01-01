## LooseStylus -- a stylus that came in a packet rather than in a silo: the DSi XL's big pen (UTL-005), the DS's brush
## and its corded one. A Stylus in the hand in every way; it has no cradle, and it is a thing of its own that the room
## saves, where a console's own stylus is rebuilt with the console.
class_name LooseStylus
extends Stylus

## The nib's end, in this body's frame. The body's origin is the other end, its head.
@export var tip := Vector3(0.0, 0.0, 0.1293)


func _ready() -> void:
	tip_local = tip
	super._ready()
	add_to_group("spawned")
