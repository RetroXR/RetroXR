## A 3.5 mm stereo socket on an adapter that plugs into a machine (Sega's VGA Box):
## AdapterRcaPort's arrangement, always OUT. get_device() is the adapter's host, and the socket is
## saved under the adapter.
class_name AdapterTrsPort
extends TrsPort


func _ready() -> void:
	super._ready()
	direction = RcaPort.Direction.OUT


func get_device() -> Node3D:
	return AvAdapter.device_of(self)


func save_owner() -> Node3D:
	return AvAdapter.of(self)


## The socket the adapter's plug is seated in, or null: also what makes AvAdapter tell its lead.
func host_socket() -> Port:
	var adapter := AvAdapter.of(self)
	var plug := adapter.call("_plug_at", 0, 0) as RcaPlug if adapter != null else null
	return plug.seated_port() if plug != null else null
