## VHF screw terminals on an adapter in a set's socket: the 300-to-75 ohm matching
## transformer's, an F plug into the set's aerial with two screws on its back. A switch box's
## spade lugs (an Atari's) go under them. The AdapterRcaPort rule: the terminals are the
## set's, IN, filed on the input of the socket the adapter is in (TvPanel.input_of_port).
class_name AdapterTwinLeadPort
extends TwinLeadPort


func _adapter() -> CompositeCable:
	var n: Node = get_parent()
	while n != null:
		if n is CompositeCable and n.has_method("host"):
			return n as CompositeCable
		n = n.get_parent()
	return null


func get_device() -> Node3D:
	var adapter := _adapter()
	return adapter.call("host") as Node3D if adapter != null else null


func save_owner() -> Node3D:
	return _adapter()


## The socket the adapter's plug is in (the set's F socket), or null while it hangs loose.
func host_socket() -> Port:
	var adapter := _adapter()
	if adapter == null or not adapter.has_method("_plug_at"):
		return null
	var plug := adapter.call("_plug_at", 0, 0) as RcaPlug
	return plug.seated_port() if plug != null else null
