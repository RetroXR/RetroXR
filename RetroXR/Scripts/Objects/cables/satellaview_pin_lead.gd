## SatellaviewPinLead — the AV selector's black lead out of its back (SHVC-030): one thin cord, captive in the
## selector at the far end, ending in the black pin plug (●), the same plug as the twin lead's BS one. On the real set
## it went to a BS tuner's bit stream output; the room has no tuner, so here it is the lead and its plug only.
##
## A one-cord CompositeCable: PlugA0 the pin, PlugB0 captive in the selector's TunerLead socket. Its jacket is the
## scene's rope_color (the model's 34, 34, 36). The look is the game's primitive pin (DcPlugShape); a mod puts the
## model's pin on as a `Model` child of PlugA0 before the lead is ready, as on SatellaviewAvLead.
class_name SatellaviewPinLead
extends CompositeCable


func _init() -> void:
	cord_colors = PackedColorArray([SatellaviewAvLead.PLUG_COLORS[1]])


func _ready() -> void:
	for e: String in ["A", "B"]:
		SatellaviewAvLead._dress_plug(get_node_or_null("Plug%s0" % e) as RcaPlug, SatellaviewAvLead.BS_CONNECTOR,
				SatellaviewAvLead.BS_SIZE, SatellaviewAvLead.PLUG_COLORS[1])
	super._ready()
