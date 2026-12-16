## UnitLead — the cord of an expansion unit that stands free (ExpansionCatalog
## MOUNT_LEAD): fixed where it leaves the unit (the shell's CableAnchor, its local -Z
## the way the cord goes) and ending in a plug of the row's `lead_connector`.
##
## CaptiveMainsCord's arrangement, for a signal lead: the cord is a child of the
## current scene, not of the unit, and is freed with it (its tree_exiting); it is
## never in "spawned", because the UNIT's save entry records its plug
## (ScenePersistence `lead`). Loose, the plug is reeled in through PlugTether;
## seated, carrying the unit past the cord's reach pulls it out.
##
## Seated in a console's UnitLeadPort, the unit is attached to that console as a
## docked unit is (RetroExpansion.bind_to_host: the stack, the boot, the media);
## pulled out, it is detached. That is the whole join: the socket says when
## (Port._announce -> on_plug_seating_changed), and this says to whom.
class_name UnitLead
extends Node3D

const SCENE := preload("res://Scenes/Objects/cables/unit_lead.tscn")
## How far past its reach the unit may be carried before the plug comes out.
const YANK_SLACK := 0.05
## The stand-in plug's block, by connector (width, height, depth): the C64's
## cassette edge plug is a wide flat shell over a 12-way edge, its serial plug a
## round 6-pin DIN. Anything else gets the generic block.
const PLUG_SIZES := {
	"cbm_cassette": Vector3(0.044, 0.012, 0.026),
	"cbm_serial": Vector3(0.019, 0.019, 0.032),
	# The Disk System RAM Adapter's plug (RetroXR-models nintendo/nes/ram-adapter):
	# the body 23.2 wide, 12 tall and 37.5 from its front face to the boot's end; its
	# keyed nose (8.8) is in the drive's socket when seated, so the block leaves it out.
	"fds_ram": Vector3(0.0232, 0.012, 0.0375),
	# The FM Sound Unit's 50-way card-edge receptacle on its flat cable (RetroXR-models
	# sega/master-system/fm-sound-unit, the plug model): 76.6 long, 9.6 thick, 11 deep.
	"sms_expansion": Vector3(0.0766, 0.0096, 0.011),
}
const PLUG_SIZE_DEFAULT := Vector3(0.022, 0.014, 0.03)

## The unit it belongs to.
var unit: RetroExpansion = null
## Where it leaves the unit: its local -Z is the way the cord goes.
var exit: Node3D = null
## The plug's connector, the unit row's lead_connector.
var connector := ""

@onready var rope: VerletRope = $VerletRope
@onready var plug: UnitLeadPlug = $LeadPlug

var _reach := 0.0
var _rope_built := false
## The console the plug last bound the unit to, so a pull knows whom to leave.
var _bound: RetroSystem = null


## Give `owner_unit` its cord, leaving from `exit_point`, `length` metres long.
## Returns the cord, which enters the room a frame later (it hangs off the current
## scene).
static func attach(owner_unit: RetroExpansion, exit_point: Node3D, lead_connector: String,
		length: float) -> UnitLead:
	var lead := SCENE.instantiate() as UnitLead
	lead.unit = owner_unit
	lead.exit = exit_point
	lead.connector = lead_connector
	lead.name = "%sLead" % owner_unit.name
	(lead.get_node("LeadPlug") as UnitLeadPlug).connector = lead_connector
	CaptiveCord.resize(lead.get_node("VerletRope") as VerletRope, length)
	owner_unit.tree_exiting.connect(lead.drop_and_free)
	lead._enter_room.call_deferred()
	return lead


func _enter_room() -> void:
	if not is_instance_valid(unit) or not unit.is_inside_tree() or is_queued_for_deletion():
		queue_free()
		return
	var scene := unit.get_tree().current_scene
	if scene == null:
		queue_free()
		return
	scene.add_child(self)


func _ready() -> void:
	plug.cable = self
	plug.add_collision_exception_with(unit)
	_size_plug()
	_wear_plug_model()
	park_plug()
	_build_rope.call_deferred()


## The stand-in block for this connector: the plug's origin is its mating face, so
## the block runs back from it along -Z, where the cord leaves.
## A connector ConnectorShapes builds (the 1010's DB-23, the serial DIN, the Datasette's
## edge plug, the A1000 keyboard's 4P4C) wears that plug instead, its collider the box
## round the plug's body and its cord out of the plug's own CordExit.
func _size_plug() -> void:
	var s: Vector3 = PLUG_SIZES.get(connector, PLUG_SIZE_DEFAULT)
	var tip := plug.get_node_or_null("PlugTip") as MeshInstance3D
	var built := ConnectorShapes.plug_mesh(connector) if ConnectorShapes.has_plug(connector) else {}
	if not built.is_empty():
		s = built["size"]
	if tip != null and not built.is_empty():
		tip.mesh = built["mesh"]
		tip.position = Vector3.ZERO
	elif tip != null:
		var box := BoxMesh.new()
		box.size = s
		tip.mesh = box
		tip.position = Vector3(0.0, 0.0, -s.z * 0.5)
	for path: String in ["CollisionShape3D", "PointerArea/CollisionShape3D"]:
		var shape := plug.get_node_or_null(path) as CollisionShape3D
		if shape == null:
			continue
		var b := BoxShape3D.new()
		b.size = s + (Vector3(0.012, 0.012, 0.004) if path.begins_with("Pointer") else Vector3.ZERO)
		shape.shape = b
		shape.position = Vector3(0.0, 0.0, -s.z * 0.5)
	plug.cable_anchor = (built["exit"] as Transform3D).origin if not built.is_empty() else Vector3(0.0, 0.0, -s.z)
	if not built.is_empty():
		print("[Expansion] %s: its %s plug built (%d triangles), the cord out at %s" % [unit.expansion_id if unit != null else "?",
			connector, int(built["tris"]), plug.cable_anchor])


## A model the unit's row (or its mod's shell) puts on the plug in place of the
## block: `lead_plug_model` at `lead_plug_transform` in the plug's frame.
func _wear_plug_model() -> void:
	var path := str(ExpansionCatalog.field_of(unit.expansion_id, "lead_plug_model"))
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	var packed := load(path) as PackedScene
	if packed == null:
		return
	var model := packed.instantiate() as Node3D
	model.name = "PlugModel"
	model.transform = ExpansionCatalog.field_of(unit.expansion_id, "lead_plug_transform")
	plug.add_child(model)
	var tip := plug.get_node_or_null("PlugTip") as Node3D
	if tip != null:
		tip.visible = false
	var marker := model.find_child(PlugExit.MARKER, true, false) as Node3D
	if marker != null:
		plug.cable_anchor = model.transform * marker.position
	print("[Expansion] %s: its plug wears %s" % [unit.expansion_id, path.get_file()])


func _build_rope() -> void:
	if not is_inside_tree() or not is_instance_valid(exit):
		return
	rope.start_node = exit
	rope.end_node = plug
	rope.end_anchor_offset = plug.cable_anchor
	rope._init_points()
	_reach = float(rope.segment_count) * rope.segment_length
	_rope_built = true


## Lay the plug down behind the unit, a short way out along the cord's exit.
func park_plug() -> void:
	if not is_instance_valid(exit) or not exit.is_inside_tree():
		return
	var out := -exit.global_basis.z.normalized()
	var at := exit.global_position + out * 0.15
	plug.global_position = at
	plug.look_at(at + out, Vector3.UP)
	plug.linear_velocity = Vector3.ZERO


func _physics_process(_delta: float) -> void:
	if not _rope_built or not is_instance_valid(exit) or not is_instance_valid(plug):
		return
	var from := exit.global_position
	var to := plug.global_transform * plug.cable_anchor
	if not plug.is_held():
		PlugTether.reel_in(plug, to, from, _reach)
		return
	# Carried too far from its console: the plug comes out, as it would.
	var holder := plug.seated_port()
	if holder != null and from.distance_to(to) > _reach + YANK_SLACK:
		print("[Expansion] %s: %.2f m from its socket, past its cord's %.2f m -- its plug came out"
			% [unit.expansion_id, from.distance_to(to), _reach])
		MainsSync.release(plug)


## The socket told us its plug moved (Port._announce): join the unit to the console
## behind a UnitLeadPort it is now in, or part it from the one it left.
func on_plug_seating_changed() -> void:
	if not is_instance_valid(unit):
		return
	if not binds_host():
		# A cord between two units (the RAM Adapter's to the drive): where it is seated
		# changes nothing but the picture; the console's own stack joins the two.
		var held := plug.seated_port() if is_instance_valid(plug) else null
		print("[Expansion] %s: its %s plug %s" % [unit.expansion_id, connector,
			("in %s's %s" % [held.get_device().name if held.get_device() != null else "?", held.name]) if held != null else "out"])
		return
	var port := plug.seated_port() as UnitLeadPort if is_instance_valid(plug) else null
	var sys := port.get_device() as RetroSystem if port != null else null
	if sys != null and ExpansionCatalog.takes_host(unit.expansion_id, sys.systemid):
		if _bound != sys:
			print("[Expansion] %s: %s in %s's %s -- joined"
				% [unit.expansion_id, Connectors.label_of(connector), sys.name, port.name])
			_bound = sys
			unit.bind_to_host(sys)
		return
	if port != null:
		print("[Expansion] %s: its plug in %s, which is no %s console's -- not joined"
			% [unit.expansion_id, port.name, ExpansionCatalog.host_of(unit.expansion_id)])
	if _bound != null or unit.get_host() != null:
		print("[Expansion] %s: its plug out of %s -- parted" % [unit.expansion_id,
			_bound.name if is_instance_valid(_bound) else "its console"])
		_bound = null
		unit.unbind_from_host()


## Whether seating this cord's plug joins its unit to a console: a MOUNT_LEAD unit's
## does; a cord to another unit (`lead_to`) is only drawn.
func binds_host() -> bool:
	return is_instance_valid(unit) and ExpansionCatalog.mount_of(unit.expansion_id) == ExpansionCatalog.MOUNT_LEAD


## The socket the plug is in, or null.
func seated_port() -> Port:
	return plug.seated_port() if is_instance_valid(plug) else null


## The plug out of whatever holds it, then the cord freed. Its unit's
## tree_exiting calls this: a socket left holding a freed plug walks a dangling
## grab driver.
func drop_and_free() -> void:
	if is_queued_for_deletion():
		return
	if is_instance_valid(plug) and plug.is_inside_tree():
		var holder := plug.seated_port()
		if holder != null:
			holder.drop_object()
	queue_free()


# ── Persistence: the unit's entry carries it (ScenePersistence `lead`) ──────────

## What the unit's save entry records: where the plug is, and the socket it is in.
func save_record() -> Dictionary:
	var p := plug.global_position
	var r := plug.global_rotation_degrees
	var holder := plug.seated_port()
	return {
		"position": [p.x, p.y, p.z],
		"rotation": [r.x, r.y, r.z],
		"device": holder.get_device() if holder != null else null,
		"port": String(holder.name) if holder != null else "",
	}


## Put it back as saved: the plug in its socket, or lying where it was. `device` is
## already resolved to a node (or null).
func restore_record(rec: Dictionary) -> void:
	if not is_inside_tree() or not is_node_ready():
		_restore_when_in.call_deferred(rec)
		return
	_apply_record.call_deferred(rec)


func _restore_when_in(rec: Dictionary) -> void:
	restore_record(rec)


func _apply_record(rec: Dictionary) -> void:
	var pos: Array = rec.get("position", [])
	var rot: Array = rec.get("rotation", [])
	if pos.size() == 3:
		plug.global_position = Vector3(pos[0], pos[1], pos[2])
	if rot.size() == 3:
		plug.global_rotation_degrees = Vector3(rot[0], rot[1], rot[2])
	var device: Variant = rec.get("device")
	var port_name := str(rec.get("port", ""))
	if device is Node and is_instance_valid(device) and not port_name.is_empty():
		# The console builds its lead sockets on a deferred call; a restore can land first.
		if device is RetroSystem:
			(device as RetroSystem).build_lead_sockets()
		var port := CompositeCable.port_named(device as Node, port_name)
		if port != null and plug.is_in_group(port.snap_require):
			port.pick_up_object(plug)
		else:
			print("[Expansion] %s: its saved socket %s is gone or no longer takes its plug; left loose"
				% [unit.expansion_id if is_instance_valid(unit) else "?", port_name])
	if _rope_built:
		rope._init_points()
