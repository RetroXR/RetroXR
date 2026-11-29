## The 300-to-75 ohm matching transformer: VHF screw terminals on one end, a female F
## socket on the other. A twin-lead's spade lugs (an Atari switch box's) go under the
## screws, and a coax lead runs from the F socket to a set with only an F aerial socket.
##
## A pass-through (AvGraph): the F socket carries on what reaches the screws. What is on the
## screws is a switch box (RfGameSwitch), whose GAME jack is where the console's lead lands,
## and that jack answers this as its device (the box's host), so the map is {F socket: the
## box's GAME jack}. A set cabled to the F socket then files the console on its aerial input.
##
## A CompositeCable of one plug and no rope (RfModulator's shape), so it is saved, binned and
## synced as a lead: PlugA0 is the whole block and fits nothing.
class_name MatchingTransformer
extends CompositeCable

## Re-entrancy guard for _notify, shared by every transformer (AvSwitch's rule).
static var _busy := {}

var _told: Array = []
@onready var _screws: TwinLeadPort = get_node_or_null("PlugA0/TwinIn") as TwinLeadPort
@onready var _f_out: RcaPort = get_node_or_null("PlugA0/FOut") as RcaPort


func _ready() -> void:
	super._ready()
	if _screws != null:
		_screws.has_picked_up.connect(func(_what: Variant) -> void: _notify.call_deferred())
		_screws.has_dropped.connect(func() -> void: _notify.call_deferred())


## The screws, for a probe or a test.
func screws() -> TwinLeadPort:
	return _screws


## The F socket, for a probe or a test.
func f_out() -> RcaPort:
	return _f_out


## {F socket: the GAME jack of the switch box on the screws}, or {} with none there.
func av_through_map() -> Dictionary:
	var plug := _screws.seated_plug() as RcaPlug if _screws != null else null
	var box: Variant = plug.cable if plug != null else null
	if _f_out == null or not is_instance_valid(box) or not (box as Object).has_method("game_jack"):
		return {}
	var jack: Variant = (box as Object).call("game_jack")
	return {_f_out: jack} if jack != null else {}


## A cord moved on one of its sockets, or on the box's GAME jack.
func on_av_topology_changed(_links: Array) -> void:
	_notify()


## Tell every device cabled to it, now and last time, to look again (AvSwitch._notify).
func _notify() -> void:
	if not is_inside_tree() or _busy.has(self):
		return
	_busy[self] = true
	var now: Array = []
	for link: Dictionary in AvGraph.own_links(self):
		for end: String in ["out", "in"]:
			var dev := (link[end] as RcaPort).get_device()
			if dev != null and dev != self and not now.has(dev):
				now.append(dev)
	var told: Array = []
	for dev: Variant in _told + now:
		if not is_instance_valid(dev) or told.has(dev):
			continue
		if not (dev as Object).has_method("on_av_topology_changed"):
			continue
		told.append(dev)
		(dev as Object).call("on_av_topology_changed", [])
	_told = now
	_busy.erase(self)
