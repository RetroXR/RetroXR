## The AGB-005's purple junction block: a body of its own between the lead's two cords
## (the PowerBrick / RfSwitch arrangement), with the socket a third player's lead goes
## into on its flank.
##
## A pickable and nothing else. Every wire decision belongs to the LinkCable root above
## it; this exists because the block is a thing that lies on the table, swings on its
## cords and can be picked up on its own.
class_name LinkJunctionBody
extends XRToolsPickable


## Bin the whole lead (both cords, both plugs, and whatever is seated in the junction),
## not just the block: freeing the block alone would leave both ropes reading a freed
## anchor every frame. Binning a PLUG already takes the lead with it (Trash.free_lead
## follows plug.cable); this is the same rule for the other handle.
func drop_and_free() -> void:
	var root := get_parent()
	if is_instance_valid(root) and root.has_method("drop_and_free"):
		root.call("drop_and_free")
	else:
		Vanish.free_node(self)
