## DcOutlet — a DC OUT jack's owner: it has power while a device's own DC IN does.
##
## The Satellaview's DC OUT (ExpansionPower `dc_out`): the set's one adapter goes into
## the unit's DC IN (through the AV selector), and the SHVC-033 relay takes the DC OUT
## up into the Super Famicom's DC IN. MainsPower asks the nearest node above a socket
## that answers `mains_live_at`; this is that node for the jack under it.
class_name DcOutlet
extends Node3D

## The device whose supply comes out here.
var feed: PowerInput = null


func mains_live_at(_at: Node, seen: Dictionary) -> bool:
	if feed == null or not is_instance_valid(feed):
		return false
	for port: Node in feed.inlets():
		var held := (port as XRToolsSnapZone).picked_up_object as Node3D if port is XRToolsSnapZone else null
		if held != null and is_instance_valid(held) and MainsPower.plug_live(held, seen):
			return true
	return false


## The wall plug at the far end of whatever feeds the DC IN, for the words.
func mains_wall_plug() -> Node3D:
	if feed == null or not is_instance_valid(feed):
		return null
	for port: Node in feed.inlets():
		var held := (port as XRToolsSnapZone).picked_up_object as Node3D if port is XRToolsSnapZone else null
		if held != null and is_instance_valid(held):
			return PowerInput.lead_wall_plug(held)
	return null
