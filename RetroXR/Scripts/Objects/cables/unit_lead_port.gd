## The console's socket a unit on a lead plugs into (ExpansionCatalog MOUNT_LEAD):
## the Commodore 64's cassette edge for the Datasette, its serial DIN for the 1541.
##
## A Port like any other: its `connector` is the unit row's `lead_connector`, and
## the plug that fits it is the one on the end of that unit's cord (UnitLead). What
## a seated plug MEANS is the lead's business: it binds its unit to the console
## behind this socket (UnitLead.on_plug_seating_changed). Built by the console
## (SystemExpansions.build_lead_sockets) and placed by its model
## (RetroSystemModel.configure_lead_socket); +Z out of the mouth, +Y the key side.
##
## Named "<Connector>LeadSocket" on the console, so a save names it by that. A UNIT
## can carry one too, for another unit's cord (ExpansionCatalog `lead_socket`: the
## Disk System drive's RAM socket, for the RAM Adapter's plug).
class_name UnitLeadPort
extends Port

const SCENE_PATH := "res://Scenes/Objects/cables/unit_lead_port.tscn"

## A socket on a unit for the unit's OWN cable (ExpansionCatalog `lead_sockets`: the
## serial-bus drives' two SERIAL DINs): it takes either end of that unit's cord, and
## another unit's only where both rows say `lead_chain` (Atari's SIO bus, whose units
## stand in a row behind one socket on the computer; UnitLead.resolve_chain).
var own_cord := false


## The socket's node name for a connector: "cbm_serial" -> "CbmSerialLeadSocket".
static func node_name_for(lead_connector: String) -> String:
	return lead_connector.to_pascal_case() + "LeadSocket"


## A new socket for `lead_connector`, not yet in the tree.
static func make(lead_connector: String) -> UnitLeadPort:
	var port := (load(SCENE_PATH) as PackedScene).instantiate() as UnitLeadPort
	port.name = node_name_for(lead_connector)
	port.connector = lead_connector
	return port


func _ready() -> void:
	super()
	snap_filter = _takes_plug


## Only the plug of a unit that belongs to the console behind this socket: a
## Datasette's plug fits any cassette edge, but on a console of another system
## the unit would bind to a machine it is not for.
func _takes_plug(obj: Node3D) -> bool:
	var plug := obj as UnitLeadPlug
	if plug == null:
		return false
	var lead := plug.cable as UnitLead
	if lead == null or not is_instance_valid(lead.unit):
		return false
	# A socket on a UNIT (the Disk System drive's RAM socket) takes the cord of the
	# unit whose row says it goes there (`lead_to`).
	var unit := get_device() as RetroExpansion
	if unit != null and own_cord:
		return lead.unit == unit or (lead.chained() and lead.connector == connector
			and ExpansionCatalog.chains(unit.expansion_id))
	if unit != null:
		return ExpansionCatalog.lead_to_of(lead.unit.expansion_id) == unit.expansion_id
	var sys := get_device() as RetroSystem
	return sys != null and ExpansionCatalog.takes_host(lead.unit.expansion_id, sys.systemid)
