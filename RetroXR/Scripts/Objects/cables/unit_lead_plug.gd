## The plug on the end of a unit's own cord (UnitLead): the Datasette's edge plug,
## the 1541's DIN. Its `connector` is set by the lead from the unit's row before it
## enters the tree, and `cable` is the lead, which hears when it is seated.
class_name UnitLeadPlug
extends RcaPlug


func _init() -> void:
	connector = ""
