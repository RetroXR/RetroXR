## AtariStMonitorPlug -- the 13-pin DIN plug of the Atari ST's monitor cable and SCART lead,
## drawn by ConnectorShapes (plug_mesh "atari_st_monitor_plug") rather than from a model.
##
## A mod's model goes in as a `Shell` child with its CordExit, as every lead's plug: this then
## draws nothing.
class_name AtariStMonitorPlug
extends RcaPlug

const CONNECTOR := "atari_st_monitor_plug"


func _ready() -> void:
	if not has_node("Shell"):
		var built := ConnectorShapes.plug_mesh(CONNECTOR)
		var tip := MeshInstance3D.new()
		tip.name = "PlugTip"
		tip.mesh = built["mesh"]
		add_child(tip)
		var exit := Marker3D.new()
		exit.name = PlugExit.MARKER
		exit.transform = built["exit"]
		add_child(exit)
	super._ready()
