## AmstradMonitorOutlet -- the owner of an Amstrad monitor's 5 V outlet: the CPC has no supply of
## its own and runs off its monitor, up the monitor's lead (AmstradMonitorCable).
##
## Live while the set has its own mains supply AND is switched on, so switching the monitor off
## switches the computer off (RetroTV calls MainsPower.changed as it is switched). It takes that
## lead's 5 V plug alone: on the real monitor there is no socket, the lead is fixed to it.
class_name AmstradMonitorOutlet
extends DcOutlet

const JACK := preload("res://Scenes/Objects/cables/barrel_dc_port.tscn")
const CONNECTOR := "barrel_5_5x2_1"

## The monitor.
var monitor: RetroTV = null


## The outlet of `tv`, its jack at `pose` in the set's frame (+Z out of the cabinet).
static func build(tv: RetroTV, pose: Transform3D) -> AmstradMonitorOutlet:
	var holder := AmstradMonitorOutlet.new()
	holder.name = ExpansionPower.OUTLET_HOLDER
	holder.monitor = tv
	holder.feed = tv.power_input()
	tv.add_child(holder)
	var jack := JACK.instantiate() as DcPort
	# Saved by name: never renamed.
	jack.name = ExpansionPower.OUTLET_NAME
	jack.connector = CONNECTOR
	jack.grab_distance = 0.03
	holder.add_child(jack)
	jack.transform = pose
	jack.snap_filter = holder.accepts.bind(jack)
	return holder


func mains_live_at(_at: Node, _seen: Dictionary) -> bool:
	return _switched_on() and feed != null and is_instance_valid(feed) and feed.supplied()


func mains_noun() -> String:
	return "monitor"


## Why it is dead with the monitor plugged in, for the computer's words (PowerInput).
func mains_fault() -> String:
	return "" if _switched_on() else "switched off"


func mains_wall_plug() -> Node3D:
	var cord := feed.captive if feed != null and is_instance_valid(feed) else null
	return cord.get("wall_plug") as Node3D if cord != null and is_instance_valid(cord) else null


func accepts(what: Node3D, _jack: Port) -> bool:
	var plug := what as RcaPlug
	return plug != null and is_instance_valid(plug.cable) and plug.cable is AmstradMonitorCable


func _switched_on() -> bool:
	return monitor != null and is_instance_valid(monitor) and monitor.is_switched_on()
