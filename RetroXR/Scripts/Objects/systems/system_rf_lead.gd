## SystemRfLead — the fixed RF lead a console is wired to (RetroSystemModel.captive_rf_lead):
## built with the machine, its console end locked in the hidden RfOut at the grommet, its
## phono end free for a switch box's GAME jack, and freed with the machine.
##
## A child of the RetroSystem it serves, made in _init like the other components. The
## lead is not saved as an object (CaptiveRfLead): the console's entry records where the
## phono end is (ScenePersistence "rf_lead") and restore() puts it back.
class_name SystemRfLead
extends Node

const LEAD_SCENE := preload("res://Scenes/Objects/cables/captive_rf_lead.tscn")
## How far out of the socket the phono end is laid when the lead is built.
const PARK := 0.25

var _host: RetroSystem = null
var _lead: CaptiveRfLead = null
## A seat asked for before the lead exists: {"device", "port"}.
var _pending: Dictionary = {}


func setup(host: RetroSystem) -> void:
	_host = host


## Build the lead, one deferred call later (the room may not be up yet), when the model
## has one.
func spawn() -> void:
	var model := _host.get_model()
	if model == null or not model.has_method("captive_rf_lead"):
		return
	var spec: Dictionary = model.captive_rf_lead()
	if spec.is_empty():
		return
	call_deferred("_build", spec)


func _socket() -> RcaPort:
	return _host.find_child("RfOut", true, false) as RcaPort


func _build(spec: Dictionary) -> void:
	if is_instance_valid(_lead) or not _host.is_inside_tree() or _host.get_tree().current_scene == null:
		return
	var out := _socket()
	if out == null:
		push_warning("[SystemRfLead] %s: the model asks for an RF lead but has no RfOut" % _host.name)
		return
	var lead := LEAD_SCENE.instantiate() as CaptiveRfLead
	lead.name = "%sRfLead" % _host.name
	lead.cord_length = float(spec.get("length", 0.0))
	_host.get_tree().current_scene.add_child(lead)
	# The console's, not the room's: never saved, never binned (CaptiveRfLead).
	lead.remove_from_group("spawned")
	_lead = lead
	var a := lead.console_plug()
	var b := lead.game_plug()
	a.add_collision_exception_with(_host)
	b.add_collision_exception_with(_host)
	out.pick_up_object(a)
	# Locked: the socket takes nothing else and gives this up to no hand.
	out.enabled = false
	a.enabled = false
	var tip := a.get_node_or_null("PlugTip") as Node3D
	if tip != null:
		tip.hide()
	var ptr := a.get_node_or_null("PointerArea") as CollisionObject3D
	if ptr != null:
		ptr.collision_layer = 0
	# The cord leaves the plug along its -Z: lay the phono end out that way.
	var away := -a.global_basis.z.normalized()
	b.global_transform = Transform3D(a.global_basis, a.global_position + away * PARK)
	if not _pending.is_empty():
		restore(_pending.get("device"), str(_pending.get("port", "")))
		_pending = {}


## The lead, or null before it is built or on a model without one.
func lead() -> CaptiveRfLead:
	return _lead if is_instance_valid(_lead) else null


## Where the phono end is seated, {"device", "port"}, or {} (loose, or no lead).
func seat() -> Dictionary:
	return _lead.game_seat() if is_instance_valid(_lead) else {}


## Seat the phono end in `device`'s socket `port_name` (a save's record).
func restore(device: Node, port_name: String) -> void:
	if not is_instance_valid(device) or port_name.is_empty():
		return
	if not is_instance_valid(_lead):
		_pending = {"device": device, "port": port_name}
		return
	_lead.restore_seating([{"end": CompositeCable.End.B, "cord": 0, "device": device, "port": port_name}])


func free_lead() -> void:
	_pending = {}
	if is_instance_valid(_lead):
		_lead.free_with_host()
	_lead = null
