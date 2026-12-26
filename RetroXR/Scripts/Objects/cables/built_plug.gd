## BuiltPlug -- a lead's plug drawn by ConnectorShapes (plug_mesh of its own `connector`) rather
## than from a model.
##
## A mod's model goes in as a `Shell` child with its CordExit, as every lead's plug: this then
## draws nothing.
class_name BuiltPlug
extends RcaPlug


func _ready() -> void:
	if not has_node("Shell") and ConnectorShapes.has_plug(connector):
		var built := ConnectorShapes.plug_mesh(connector)
		var tip := MeshInstance3D.new()
		tip.name = "PlugTip"
		tip.mesh = built["mesh"]
		add_child(tip)
		var exit := Marker3D.new()
		exit.name = PlugExit.MARKER
		exit.transform = built["exit"]
		add_child(exit)
	super._ready()
