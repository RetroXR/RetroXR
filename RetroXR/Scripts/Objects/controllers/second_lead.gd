## SecondLead -- the second cord of a controller that takes both of a console's ports: the MK-1647 Team Player's
## (ConsoleTap), the Roller Controller's (ColecoRoller). The owner is the plug's controller, so it hears of both plugs
## through its on_plugged_in / on_unplugged; it calls `seen_in` from the first and `seen_out` from the second.
class_name SecondLead
extends Node

const CABLE := preload("res://Scenes/Objects/cables/controller_cable.tscn")

var plug: ControllerPlug = null
var rope: VerletRope = null

var _exit: Node3D
var _length := 1.0
var _dress: Callable
var _cable: Node3D = null
var _system: RetroSystem = null
var _pending := {}


## `at`: where it leaves the owner, in its frame. `dress(plug, rope)` gives it its look.
static func on(owner_node: Node3D, at: Vector3, length: float, dress: Callable) -> SecondLead:
	var lead := SecondLead.new()
	lead.name = "SecondLead"
	lead._length = length
	lead._dress = dress
	lead._exit = Node3D.new()
	lead._exit.name = "CableAttachPoint2"
	owner_node.add_child(lead._exit)
	lead._exit.position = at
	owner_node.add_child(lead)
	return lead


func system() -> RetroSystem:
	return _system if is_instance_valid(_system) else null


## Which of its console's sockets it is in, or -1.
func port() -> int:
	return _system.cabinet_port_of_plug(plug) if is_instance_valid(_system) and plug != null else -1


func seen_in(machine: RetroSystem) -> void:
	if plug != null and machine.cabinet_port_of_plug(plug) >= 0:
		_system = machine


func seen_out() -> void:
	if plug != null and not plug.is_plugged_in():
		_system = null


## Seat a saved one, now or when its cord is made.
func restore(machine: RetroSystem, port_index: int) -> void:
	if plug == null:
		_pending = {"system": machine, "port_index": port_index}
	elif not plug.is_plugged_in():
		machine.restore_controller_plug(port_index, plug)


func spawn() -> void:
	if not is_inside_tree() or _cable != null:
		return
	var body := get_parent() as Node3D
	_cable = CABLE.instantiate()
	get_tree().current_scene.add_child(_cable)
	_cable.add_to_group("spawned")
	plug = _cable.get_node("ControllerPlug") as ControllerPlug
	rope = _cable.get_node("VerletRope") as VerletRope
	plug.set_controller(body)
	_dress.call(plug, rope)
	plug.add_collision_exception_with(body)
	plug.global_position = _exit.global_position - _exit.global_basis.z * 0.12
	rope.start_node = _exit
	rope.end_node = plug
	rope.end_anchor_offset = plug.cable_anchor
	CaptiveCord.resize(rope, _length)
	rope._init_points()
	if not _pending.is_empty():
		var machine: Variant = _pending["system"]
		if is_instance_valid(machine):
			(machine as RetroSystem).restore_controller_plug(int(_pending["port_index"]), plug)
		_pending = {}


func _physics_process(_delta: float) -> void:
	if plug != null and not plug.is_picked_up() and not plug.is_plugged_in():
		PlugTether.reel_in(plug, plug.global_position, _exit.global_position, rope.segment_count * rope.segment_length)


## The owner's _exit_tree calls this, once it no longer listens to its plugs.
func release() -> void:
	if not is_instance_valid(_cable):
		return
	if is_instance_valid(plug) and plug.is_plugged_in():
		plug.drop()
	_cable.queue_free()
