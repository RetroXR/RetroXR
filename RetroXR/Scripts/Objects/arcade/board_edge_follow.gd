## BoardEdgeFollow — a cabinet's board-edge socket (NaomiHookup.BOARD_JAMMA_EDGE) that goes with its board: pulled out of the
## cabinet's slot, the board takes the socket and the JAMMA plug seated in it along, as a real board comes out with the harness
## still on its edge (the owner, 2026-12-08: "when the jamma board is pulled out, the plug should come with it"). Seated again,
## the socket is back on the cabinet's edge spot. The socket stays the cabinet's node (a save finds it by name there); only its
## place follows the board.
##
## Carried further than the harness reaches, the plug comes off the board and the socket goes home empty; a plug taken off the
## board by hand does the same. A different board seated meanwhile takes the socket (and its plug) at once.
class_name BoardEdgeFollow
extends Node

## How much further than the cord's own length the board may be carried before the plug is pulled off it.
const REACH_SPARE := 0.05

var cabinet: Node3D = null
var port: Node3D = null
## The socket's place on the cabinet, in the cabinet's frame.
var home := Transform3D.IDENTITY

var _board: Node3D = null
var _rel := Transform3D.IDENTITY
var _away := false


static func attach(cab: Node3D, edge_port: Node3D) -> BoardEdgeFollow:
	var f := BoardEdgeFollow.new()
	f.name = "BoardEdgeFollow"
	f.cabinet = cab
	f.port = edge_port
	f.home = cab.global_transform.affine_inverse() * edge_port.global_transform
	cab.add_child(f)
	return f


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(cabinet) or not is_instance_valid(port):
		return
	var seated := _seated()
	var home_world := cabinet.global_transform * home
	if seated != null:
		if seated != _board or _away:
			_board = seated
			_away = false
			_place(home_world)
		_rel = seated.global_transform.affine_inverse() * home_world
		return
	if _board == null:
		return
	var plug := port.get("picked_up_object") as Node3D
	if not is_instance_valid(_board) or plug == null or not is_instance_valid(plug):
		_go_home(home_world)
		return
	var target := _board.global_transform * _rel
	var reach := _cord_length(plug)
	if reach > 0.0 and target.origin.distance_to(_grommet(plug, home_world)) > reach + REACH_SPARE:
		port.call("drop_object")
		_go_home(home_world)
		return
	_away = true
	_place(target)


## The board in the cabinet's slot: the bay unit's or, for a cabinet with its own board, the system's CartridgeSlot.
func _seated() -> Node3D:
	var sys: Node = cabinet
	while sys != null and not sys.has_method("get_bay"):
		sys = sys.get_parent()
	if sys == null:
		return null
	var bay: Node = sys.call("get_bay")
	var slot: Node = bay.get("slot") if bay != null else sys.get_node_or_null("CartridgeSlot")
	if slot == null or not "picked_up_object" in slot:
		return null
	var b: Variant = slot.get("picked_up_object")
	return b as Node3D if b != null and is_instance_valid(b) else null


func _place(at: Transform3D) -> void:
	var plug := port.get("picked_up_object") as Node3D
	var move := at * port.global_transform.affine_inverse()
	port.global_transform = at
	if plug != null and is_instance_valid(plug):
		plug.global_transform = move * plug.global_transform


func _go_home(home_world: Transform3D) -> void:
	_board = null
	_away = false
	_place(home_world)


## The lead the plug ends: its cord's length (segments times their length), 0 for none.
func _cord_length(plug: Node3D) -> float:
	var cable := plug.get_parent()
	if cable == null:
		return 0.0
	for r in cable.find_children("*", "VerletRope", true, false):
		return float(r.get("segment_count")) * float(r.get("segment_length"))
	return 0.0


## Where the lead's other end is held (the harness's grommet): the rope end farther from this plug.
func _grommet(plug: Node3D, fallback: Transform3D) -> Vector3:
	var cable := plug.get_parent()
	for r in cable.find_children("*", "VerletRope", true, false) if cable != null else []:
		var pts: PackedVector3Array = r.call("get_points")
		if pts.size() >= 2:
			var a := pts[0]
			var b := pts[pts.size() - 1]
			return a if a.distance_to(plug.global_position) > b.distance_to(plug.global_position) else b
	return fallback.origin
