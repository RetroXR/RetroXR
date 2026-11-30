## SatellaviewAvLead — the AV selector's twin lead to the Satellaview (SHVC-030): a DC plug (the Super NES's fat one,
## dark gray) into the unit's DC IN and a pin plug into its BS IN, both cords captive in the selector at the far end.
##
## A two-cord CompositeCable: cord 0 the DC plugs (PlugA0 at the unit, PlugB0 captive in the selector's
## SatellaviewDc socket), cord 1 the pin (PlugA1, PlugB1 in SatellaviewBs). Neither cord routes a picture: their
## sockets are DcPorts, which carry no direction. What the lead does carry is power, and it answers MainsPower for it
## (`mains_live_at`): its DC plug at the unit has power while the socket its other end is in does -- the selector's,
## which has it while the selector's DC IN does (SatellaviewSelector).
##
## The look is the game's primitive plug for each connector (DcPlugShape). A mod puts the model's plugs on as a
## `Model` child of a plug before the lead is ready: that plug then draws only the model, and its cord leaves from
## the model's `CordExit` (the model's frame is the plug's: its face on the origin, the barrel along +Z).
class_name SatellaviewAvLead
extends CompositeCable

const DC_CONNECTOR := "snes_dc_plug"
const BS_CONNECTOR := "satellaview_bs"
## The model's plugs (nintendo/snes/satellaview-av-selector): the DC one 10.6 x 10.6 x 43.7, the pin 9.2 x 9.2 x 43.
const DC_SIZE := Vector3(0.0106, 0.0106, 0.0437)
const BS_SIZE := Vector3(0.0092, 0.0092, 0.043)
const PLUG_COLORS := [Color(0.30, 0.30, 0.31), Color(0.06, 0.06, 0.065)]
## The lead's gray jacket: the model's cords and boots (SVAV_Cord, 128 128 128). The TV cable wears it too.
const CORD_GRAY := Color(0.502, 0.502, 0.502)


func _init() -> void:
	cord_colors = PackedColorArray([Color(0.62, 0.62, 0.60), Color(0.06, 0.06, 0.065)])
	# The jacket, not the plugs: CompositeCable draws every cord in wire_color (black unless told).
	wire_color = CORD_GRAY


func _ready() -> void:
	for e: String in ["A", "B"]:
		_dress_plug(get_node_or_null("Plug%s0" % e) as RcaPlug, DC_CONNECTOR, DC_SIZE, PLUG_COLORS[0])
		_dress_plug(get_node_or_null("Plug%s1" % e) as RcaPlug, BS_CONNECTOR, BS_SIZE, PLUG_COLORS[1])
	super._ready()


static func _dress_plug(plug: RcaPlug, connector: String, size: Vector3, color: Color) -> void:
	if plug == null:
		return
	# Through set_connector: the plug joined the phono groups in its own _ready, before this, and a plain assignment
	# left it a phono plug as well -- it seated in the Super Famicom's RF OUT.
	plug.set_connector(connector)
	var tip := plug.get_node_or_null("PlugTip") as MeshInstance3D
	if tip == null:
		return
	var shape := DcPlugShape.build(connector, size, color)
	tip.mesh = shape["mesh"]
	tip.position = Vector3.ZERO
	var exit := plug.get_node_or_null(PlugExit.MARKER) as Node3D
	if exit == null:
		exit = Marker3D.new()
		exit.name = PlugExit.MARKER
		plug.add_child(exit)
	exit.transform = shape["exit"]
	var model := plug.get_node_or_null("Model") as Node3D
	if model != null:
		tip.visible = false
		var own := model.find_child("CordExit", true, false) as Node3D
		if own != null:
			exit.transform = _within(plug, own)
	# The plug read its anchor in its own _ready, before this lead moved the marker.
	plug._derive_cable_anchor()


static func _within(root: Node3D, part: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = part
	while n != null and n != root:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


## Power at the unit's end: the DC cord's far plug sits in a socket with power.
func mains_live_at(at: Node, seen: Dictionary) -> bool:
	if at != get_node_or_null("PlugA0"):
		return false
	var far := get_node_or_null("PlugB0") as RcaPlug
	var port: Node = far.seated_port() if far != null else null
	return port != null and MainsPower.socket_live(port, seen)


func mains_noun() -> String:
	return "AV selector lead"


## The wall plug at the far end of what feeds the selector, for the words.
func mains_wall_plug() -> Node3D:
	var far := get_node_or_null("PlugB0") as RcaPlug
	var port: Node = far.seated_port() if far != null else null
	var at: Node = port.get_parent() if port != null else null
	while at != null:
		if at.has_method("mains_wall_plug"):
			return at.call("mains_wall_plug") as Node3D
		at = at.get_parent()
	return null
