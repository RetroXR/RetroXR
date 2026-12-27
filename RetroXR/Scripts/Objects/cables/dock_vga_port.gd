## A VGA socket on an expansion unit that carries the picture of the CONSOLE docked in it: DockAvPort
## with a DE-15's mouth (the Amiga's 390682-01 adapter).
class_name DockVgaPort
extends DockAvPort


func _init() -> void:
	connector = "vga_plug"


## What an export's scene conversion can undo of _init (Port._own_connector).
func _own_connector() -> String:
	return "vga_plug"
