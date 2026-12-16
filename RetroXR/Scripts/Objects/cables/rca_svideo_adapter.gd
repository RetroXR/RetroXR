## "2 phono to S-Video": a male 4-pin mini-DIN on a short cord to a moulded body with a
## yellow (luma, Y) and a red (chroma, C) phono jack. Into any set's S-VIDEO IN, it takes
## a Commodore 64's or 128's monitor cable (luma on yellow, chroma on red) and shows it as
## S-Video; the cable's white audio plug goes into the set's own L jack beside it.
##
## An AvAdapter (Sega's Conversion Cable's shape): end A the plug, end B the body. Its
## jacks are AdapterRcaPorts, direction IN, so they belong to the set the plug is in and
## TvPanel files them on that socket's input (host_socket). What they draw is worked out
## from the wiring (TvSignal.luma_chroma over the two jacks): Y and C from one machine is
## S-Video in colour, Y alone black and white, a composite cord in Y black and white with
## the subcarrier's dots in it, as on the set's own trapless luma path.
class_name RcaSvideoAdapter
extends AvAdapter

## The phono plugs held in the jacks, kept clear of the body they are pushed into.
var _lead_bodies: Dictionary = {}


func _ready() -> void:
	super._ready()
	for jack: AdapterRcaPort in jacks():
		jack.has_picked_up.connect(_on_lead_seated.bind(jack))
		jack.has_dropped.connect(_on_lead_pulled.bind(jack))


## The Y and C jacks, in that order.
func jacks() -> Array[AdapterRcaPort]:
	var out: Array[AdapterRcaPort] = []
	for n: String in ["PlugB0/YIn", "PlugB0/CIn"]:
		var jack := get_node_or_null(n) as AdapterRcaPort
		if jack == null:
			push_warning("[RcaSvideoAdapter] %s: %s is missing from the scene" % [name, n])
			continue
		out.append(jack)
	return out


func _resolve() -> void:
	super._resolve()
	if not is_inside_tree():
		return
	var host_dev := host()
	print("[RcaSvideoAdapter] %s: plug in %s" % [name,
		"%s/%s" % [host_dev.name, _plug_at(End.A, 0).seated_port().name] if host_dev != null else "nothing"])


func _on_lead_seated(what: Variant, jack: AdapterRcaPort) -> void:
	var body := what as PhysicsBody3D
	var own := _plug_at(End.B, 0)
	if body == null or own == null:
		return
	_on_lead_pulled(jack)
	own.add_collision_exception_with(body)
	_lead_bodies[jack] = body


func _on_lead_pulled(jack: AdapterRcaPort) -> void:
	var own := _plug_at(End.B, 0)
	var body: PhysicsBody3D = _lead_bodies.get(jack, null)
	if own != null and is_instance_valid(body):
		own.remove_collision_exception_with(body)
	_lead_bodies.erase(jack)


## Every lead in a jack lets go first, or the jacks are freed holding them.
func drop_and_free() -> void:
	for jack: AdapterRcaPort in jacks():
		if jack.picked_up_object != null:
			jack.drop_object()
	super.drop_and_free()
