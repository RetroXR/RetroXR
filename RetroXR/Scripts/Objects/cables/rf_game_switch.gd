## A TV / game switch box with a phono GAME jack, the kind a console wired to its RF lead
## goes into (RetroSystemModel.captive_rf_lead): Atari's for the 2600 (CA014120), on a
## short twin-lead to the set's VHF terminals, and the 4-port 5200's CX522, on a coax
## lead to its F socket. The CX522 also takes the console's AC adapter in its POWER jack
## and sends the supply up the console's lead (PowerProfiles `through` "rf_lead").
##
## An AvAdapter (Sega's conversion cable is the pattern): end A is the TV connector, end B
## the box, which fits nothing. The GAME jack (PlugB0/GameIn) is an AdapterRcaPort,
## direction IN: while end A is in a set's aerial socket it is that set's aerial input
## (TvPanel.input_of_port), so a console's RF lead in it routes as any lead does.
class_name RfGameSwitch
extends AvAdapter

## What the box is called in the console's supply line.
@export var power_noun := "switch box"

## The lead plugs held in the box's jacks, kept clear of the box they are pushed into.
var _lead_bodies: Dictionary = {}
var _input: PowerInput = null


func _ready() -> void:
	super._ready()
	var jack := game_jack()
	if jack != null:
		jack.has_picked_up.connect(_on_lead_seated)
		jack.has_dropped.connect(_on_lead_pulled)
	var dc := dc_jack()
	if dc != null:
		_input = PowerInput.on(self)
		_input.noun = power_noun
		_input.add_inlet(dc)


## The GAME jack.
func game_jack() -> AdapterRcaPort:
	return get_node_or_null("PlugB0/GameIn") as AdapterRcaPort


## The POWER jack, on a box that has one (the CX522).
func dc_jack() -> DcPort:
	return get_node_or_null("PlugB0/DcIn") as DcPort


## The box's intake, or null on one with no POWER jack. A console whose supply comes
## up its RF lead reads this (SystemPower `through` "rf_lead").
func power_input() -> PowerInput:
	return _input


func _box() -> RcaPlug:
	return _plug_at(End.B, 0)


func _on_lead_seated(what: Variant) -> void:
	var body := what as PhysicsBody3D
	var box := _box()
	if body != null and box != null:
		box.add_collision_exception_with(body)
		_lead_bodies[body.get_instance_id()] = body
	# A console's supply may come up the lead just seated.
	MainsPower.changed(get_tree())


func _on_lead_pulled() -> void:
	var box := _box()
	for id: Variant in _lead_bodies.keys():
		var body: Variant = _lead_bodies[id]
		if box != null and is_instance_valid(body):
			box.remove_collision_exception_with(body as PhysicsBody3D)
	_lead_bodies.clear()
	MainsPower.changed(get_tree())
