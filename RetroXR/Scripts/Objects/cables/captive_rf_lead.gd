## The coax a console is wired to rather than socketed for (the Atari 2600's and the 4-port
## 5200's TV cable): it leaves the case through a grommet and ends in a phono plug for a
## switch box's GAME jack.
##
## SystemRfLead builds it with the console. End A is the console end: seated in the
## console's hidden RfOut at the grommet and locked there, its plug not drawn and not
## grabbable, so the cord comes out of the case itself. End B is the phono plug. The
## routing is any lead's (CompositeCable._resolve): RfOut to whatever end B is in.
##
## Not in "spawned": the console rebuilds it every time it is built, as it does its
## captive pads, and saves where end B is seated (ScenePersistence "rf_lead").
class_name CaptiveRfLead
extends CompositeCable


func _init() -> void:
	cord_colors = PackedColorArray([Color(0.07, 0.07, 0.08)])


## The plug locked in the console.
func console_plug() -> RcaPlug:
	return _plug_at(End.A, 0)


## The phono plug on the free end.
func game_plug() -> RcaPlug:
	return _plug_at(End.B, 0)


## The cord starts at the grommet, not at a plug boss behind it: end A draws nothing.
func _build_rope() -> void:
	super._build_rope()
	if _rope != null and _rope_built:
		_rope.start_anchor_offset = Vector3.ZERO
		_rope._init_points()


## Where the phono plug is seated, as {"device", "port"}, or {} while it is loose.
func game_seat() -> Dictionary:
	var plug := game_plug()
	if plug == null:
		return {}
	var where := _seat_of(plug)
	if where.get("owner") == null:
		return {}
	return {"device": where["owner"], "port": str(where.get("port", ""))}


## Binned: the cord is the console's, so only the plug comes out of its socket.
func drop_and_free() -> void:
	var plug := game_plug()
	var port: Port = plug.seated_port() if plug != null else null
	if port != null:
		port.drop_object()


## Freed with its console.
func free_with_host() -> void:
	super.drop_and_free()
