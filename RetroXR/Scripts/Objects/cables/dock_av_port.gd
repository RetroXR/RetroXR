## A phono A/V socket on an expansion unit that carries the picture or the sound of
## the CONSOLE docked in it (ExpansionDockAv): the CD-ROM² Interface Unit's VIDEO and
## AUDIO L / R, the TurboGrafx-CD base's.
##
## The HostLineOut arrangement: get_device() is the console bolted to the unit while
## the unit carries it (ExpansionDockAv.carrier), so a lead from here to a set is one of
## the console's own outputs to AvSource and AvGraph, and null otherwise, so it carries
## nothing. Saved under the unit (save_owner), which owns the socket of this name
## whichever console is on it.
class_name DockAvPort
extends RcaPort


## The unit this socket is on, or null. Also what tells AvGraph this is a dock's
## socket, which a docked console's picture leaves by (ExpansionDockAv.superseded).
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
