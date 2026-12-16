## "S-Video to 2 phono": a moulded body with a 4-pin mini-DIN socket in its face, a short
## cord, and a yellow (luma) and a red (chroma) phono plug at its far end. It takes any
## S-Video lead's mini-DIN and puts the picture on a Commodore 1702's rear LUMA and
## CHROMA: Y/C is Y/C, whatever the connector (Wikipedia, "S-Video": "an S-Video device
## to the Commodore 1702 monitor's LCA jacks").
##
## A CompositeCable of two cords whose end A is the BODY, a plug that fits nothing
## (PlugA0, shared by both cords), and a PASS-THROUGH (AvGraph):
##   * the socket, PlugA0/SvideoIn, is an SvideoPort IN that belongs to the adapter;
##   * the cords leave from PlugA0/ThroughOut (YcSplitPort, hidden), which stands for what
##     the socket takes (`_end_port`), so the adapter's own links run ThroughOut -> LUMA,
##     ThroughOut -> CHROMA;
##   * av_through_map {ThroughOut: SvideoIn} splices the console in, and av_cord_map
##     {0: 5, 1: 6} turns the adapter's own cords into MultiAvPort's luma and chroma
##     cords, so the console's own socket answers channel_for() with luma on the yellow
##     plug and chroma on the red one. A pure function of the wiring: no netplay event.
##   * A cable tells only the devices its ends sit in, so the adapter tells everyone
##     cabled to it, now and last time, when either side moves (`_notify`, AvSwitch's
##     arrangement, guarded against two adapters telling each other for ever).
class_name SvideoRcaAdapter
extends CompositeCable

@onready var _socket: RcaPort = get_node_or_null("PlugA0/SvideoIn") as RcaPort
@onready var _through: RcaPort = get_node_or_null("PlugA0/ThroughOut") as RcaPort

## Devices told last time (AvSwitch._told).
var _told: Array = []
## Adapters telling right now: one cabled into another must not loop.
static var _busy := {}
## The lead body seated in the socket, kept clear of the body it is pushed into.
var _lead_body: PhysicsBody3D = null
var _said := ""


func _ready() -> void:
	super._ready()
	if _socket == null or _through == null:
		push_warning("[SvideoRcaAdapter] %s: socket or through port missing from the scene" % name)
		return
	_socket.has_picked_up.connect(_on_lead_seated)
	_socket.has_dropped.connect(_on_lead_pulled)


## The S-Video socket, for a test or a probe.
func socket() -> RcaPort:
	return _socket


# ── AvGraph: a pass-through with a cord map ─────────────────────────────────

func av_through_map() -> Dictionary:
	if _socket == null or _through == null:
		return {}
	return {_through: _socket}


## This adapter's cord -> the cord carrying that signal in the feeding socket's numbering.
func av_cord_map() -> Dictionary:
	return {0: MultiAvPort.CORD_Y, 1: MultiAvPort.CORD_C}


func _end_port(e: int, c: int) -> RcaPort:
	if e == End.A:
		return _through
	return super._end_port(e, c)


## A plug moved on either side: the lead in the socket, or the adapter's own plugs.
func on_av_topology_changed(_links: Array = []) -> void:
	_notify()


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
	var feed := AvGraph.feeding_at(self, _socket)
	var reaches := PackedStringArray()
	for c in 2:
		var plug := _plug_at(End.B, c)
		var port := plug.seated_port() if plug != null else null
		reaches.append("%s %s" % ["Y" if c == 0 else "C",
			("%s/%s" % [port.get_device().name if port.get_device() != null else "?", port.name])
			if port != null else "loose"])
	var said := "S-VIDEO IN <- %s, %s" % [
		feed.get_device().name if feed != null and feed.get_device() != null else "<none>",
		", ".join(reaches)]
	if said != _said:
		_said = said
		print("[SvideoRcaAdapter] %s: %s" % [name, said])


func _on_lead_seated(what: Variant) -> void:
	var body := what as PhysicsBody3D
	var own := _plug_at(End.A, 0)
	if body == null or own == null:
		return
	_on_lead_pulled()
	own.add_collision_exception_with(body)
	_lead_body = body
	_notify()


func _on_lead_pulled() -> void:
	var own := _plug_at(End.A, 0)
	if own != null and is_instance_valid(_lead_body):
		own.remove_collision_exception_with(_lead_body)
	_lead_body = null


## The lead in the socket lets go first, or the socket is freed holding it.
func drop_and_free() -> void:
	if is_instance_valid(_socket) and _socket.picked_up_object != null:
		_socket.drop_object()
	super.drop_and_free()
