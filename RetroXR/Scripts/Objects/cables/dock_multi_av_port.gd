## A one-hole A/V socket on an expansion unit that carries the picture and the sound
## of the CONSOLE docked in it (ExpansionDockAv): the Super CD-ROM²'s AV OUT, the PC
## Engine's 5-pin DIN, which NEC's AV cable takes.
##
## DockAvPort's arrangement on a MultiAvPort: get_device() is the console the unit
## carries (ExpansionDockAv.carrier), null otherwise; the cord index decides the signal
## as on any multi-way socket; saved under the unit.
class_name DockMultiAvPort
extends MultiAvPort


func dock_unit() -> RetroExpansion:
	var n: Node = get_parent()
	while n != null:
		if n is RetroExpansion:
			return n as RetroExpansion
		n = n.get_parent()
	return null


func get_device() -> Node3D:
	return ExpansionDockAv.carrier(dock_unit())


func save_owner() -> Node3D:
	return dock_unit()
