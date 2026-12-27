## AmstradMonitorCable -- an Amstrad monitor's lead to its CPC: two cords, the picture (cord 0, a
## 6-pin DIN) and the 5 V the computer runs on (cord 1, a barrel plug), the same plug at both ends.
##
## The picture is CompositeCable's as it stands. For the 5 V the lead answers MainsPower, as a
## power cord does: the plug at one end is live while the plug at the other sits in a live socket,
## which is the monitor's outlet (AmstradMonitorOutlet). Either way round.
class_name AmstradMonitorCable
extends CompositeCable

const POWER_CORD := 1


func mains_live_at(at: Node, seen: Dictionary) -> bool:
	var plug := at as RcaPlug
	if plug == null or plug.cord != POWER_CORD:
		return false
	# By its own socket: MainsPower.seated_live looks in mains sockets alone.
	var far := other_end(plug)
	var port := far.seated_port() if far != null else null
	return port != null and MainsPower.socket_live(port, seen)


## What a machine's menu calls the thing in its 5V DC.
func mains_noun() -> String:
	return "monitor lead"


## The 5 V plug at the monitor's end, for the words: the one in a monitor's outlet, else the loose
## one of a lead whose other end is in something.
func mains_wall_plug() -> Node3D:
	var loose: RcaPlug = null
	for e: int in [End.A, End.B]:
		var plug := _plug_at(e, POWER_CORD)
		var port := plug.seated_port() if plug != null else null
		if port == null:
			loose = plug
		elif port.get_parent() is DcOutlet:
			return plug
	return loose
