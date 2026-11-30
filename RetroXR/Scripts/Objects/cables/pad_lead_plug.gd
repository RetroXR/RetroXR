## The host (USB-A) end of a lead that can carry a pad: the DualShock 3's Mini-B
## lead, the Move navigation controller's, and any pad whose cord is a separate
## lead (RetroController.lead_socket).
##
## A CONTROLLER PLUG as far as a console's controller socket is concerned, as the
## GameCube-to-GBA lead's console end is (GcLinkPlug): it joins "controller_plug",
## and SystemPorts asks it for the pad behind it. That pad is whatever its far end
## is seated in: a pad's lead socket (RetroController.lead_port), or nothing, and
## then the lead is idle in the socket and the console hears of no device.
##
## Names no console or controller class, as ControllerPlug does not: the lead
## scenes holding this script are preloaded by ScenePersistence.
class_name PadLeadPlug
extends RcaPlug

## The console and CABINET socket this end is in, or null and -1. Set by
## SystemPorts (on_lead_seated / on_lead_pulled), the only thing that knows: a
## controller socket is a plain snap zone, not a Port. CompositeCable._seat_of
## saves the seat from these.
var seated_system: Node3D = null
var seated_port_index: int = -1

## The pad last told it was plugged in through this end, to tell it the unplug
## even when the far end has already moved on.
var _told: Node3D = null


## What the console announces for this end: the pad's device, or a joypad.
var device_type: int:
	get:
		var pad := get_controller()
		if pad != null and "device_type" in pad:
			return int(pad.get("device_type"))
		return 1


## The pad's names in a core's device list, as a ControllerPlug copies them.
var device_names: PackedStringArray:
	get:
		var pad := get_controller()
		var names: Variant = pad.get("device_names") if pad != null and "device_names" in pad else null
		return names if names is PackedStringArray else PackedStringArray()


func _ready() -> void:
	super._ready()
	# The group every controller port requires before its filter reads `connector`.
	add_to_group("controller_plug")


## Marker SystemPorts reads to tell this end from a pad's own plug.
func relays_pad() -> bool:
	return true


## The pad on the far end of this lead, or null: the other end seated in a pad's
## lead socket. Asked live, so it is right whichever end moved last.
func get_controller() -> Node3D:
	if not is_instance_valid(cable) or not cable.has_method("other_end"):
		return null
	var far: Variant = cable.call("other_end", self)
	if not (far is RcaPlug) or not is_instance_valid(far):
		return null
	var port := (far as RcaPlug).seated_port()
	if port == null:
		return null
	var pad := port.get_device()
	if pad == null or not pad.has_method("lead_port") or pad.call("lead_port") != port:
		return null
	return pad


## Seated in / pulled from a console's controller socket (SystemPorts).
func on_lead_seated(system: Node3D, socket: int) -> void:
	seated_system = system
	seated_port_index = socket
	_tell_cable()


func on_lead_pulled() -> void:
	seated_system = null
	seated_port_index = -1
	_tell_cable()


## Bound to a libretro port (SystemPorts.bind): the pad behind it hears it as its
## own plug's news.
func on_plugged_in(system: Node3D, port_index: int) -> void:
	var pad := get_controller()
	if is_instance_valid(_told) and _told != pad:
		_told.call("on_unplugged")
	_told = pad
	if pad != null and pad.has_method("on_plugged_in"):
		pad.call("on_plugged_in", system, port_index)


func on_unplugged() -> void:
	if is_instance_valid(_told) and _told.has_method("on_unplugged"):
		_told.call("on_unplugged")
	_told = null


## The far end went into a pad's socket or came out of one: the console re-reads
## who is behind this end. Called deferred by the pad.
func pad_end_changed() -> void:
	# A room tearing down takes everything; nothing to re-read.
	if not is_inside_tree() or not is_instance_valid(seated_system) \
			or not seated_system.has_method("controller_ports"):
		return
	seated_system.call("controller_ports").relink_lead(self)


func _tell_cable() -> void:
	if is_instance_valid(cable) and cable.has_method("on_plug_seating_changed"):
		cable.on_plug_seating_changed()
