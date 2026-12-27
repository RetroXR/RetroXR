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
##
## A unit whose row names `lead_sockets` (the serial-bus drives) has no hardwired cord:
## it is a CABLE with a plug at both ends, `plug` and `unit_plug`, and the unit carries
## its own sockets for it (UnitLeadPort `own_cord`, built by RetroExpansion). Either end
## goes into either socket; the unit is joined while one end is in its console's socket
## and the other in one of the unit's own, and parted when either comes out. The rope
## runs plug to plug. The cord is still the unit's: spawned, freed and saved with it
## (its entry's `unit_lead` carries `unit_end` for the second plug), and a save from
## before it came off puts that end back in the unit's first socket as it loads.
##
## Units whose rows say `lead_chain` (Atari's SIO bus) stand in a row: a unit's sockets take
## any of them's cable, and every unit that reaches a console through the cables is joined to
## it, however many units are between (resolve_chain, run on every plug that moves).
##
## On the wire it is named by its unit (EV_RCA_PLUG / EV_RCA_UNPLUG, `cable` the unit,
## `end` 0 for `plug`, 1 for `unit_plug`; MainsSync), as every other plug's seat is.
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
	# The recorder's 3.5 mm phone plug: its molded barrel.
	"zx_ear": Vector3(0.008, 0.008, 0.03),
	# RetroXR-models atari/800xl/sio-plug and atari/520st/floppy-plug, behind their faces.
	"atari_sio": Vector3(0.0328, 0.0155, 0.0483),
	"atari_st_floppy": Vector3(0.0212, 0.0212, 0.0554),
	# RetroXR-models sony/msx/disk-plug: the 34-way plug's flat hood.
	"sony_hbd_drive": Vector3(0.0479, 0.011, 0.038),
	# The TV-Link's 15-way plug: in no clear photograph, sized to the base's header (23 x 9.4).
	"supervision_tvlink": Vector3(0.0215, 0.0088, 0.016),
	# The Disk System RAM Adapter's plug (RetroXR-models nintendo/nes/ram-adapter):
	# the body 23.2 wide, 12 tall and 37.5 from its front face to the boot's end; its
	# keyed nose (8.8) is in the drive's socket when seated, so the block leaves it out.
	"fds_ram": Vector3(0.0232, 0.012, 0.0375),
	# The FM Sound Unit's 50-way card-edge receptacle on its flat cable (RetroXR-models
	# sega/master-system/fm-sound-unit, the plug model): 76.6 long, 9.6 thick, 11 deep.
	"sms_expansion": Vector3(0.0766, 0.0096, 0.011),
	# The Disk II's 20-way flat cable where it goes in one of the IIe's back openings (17.3
	# wide, 53 tall), on edge: the cable's clamp.
	"apple2_disk_1": Vector3(0.012, 0.032, 0.012),
	"apple2_disk_2": Vector3(0.012, 0.032, 0.012),
}
## Every cable of a chaining unit (`lead_chain`), for resolve_chain.
const CHAIN_GROUP := "unit_lead_chain"
const PLUG_SIZE_DEFAULT := Vector3(0.022, 0.014, 0.03)

## The unit it belongs to.
var unit: RetroExpansion = null
## Where it leaves the unit: its local -Z is the way the cord goes.
var exit: Node3D = null
## The plug's connector, the unit row's lead_connector.
var connector := ""
## Which end is which on the wire and in a save (`seating`, EV_RCA_*).
const END_PLUG := 0
const END_UNIT := 1
## A probe's "before" picture only (DevTools/models/serial_cable_probe --before): every
## cord hardwired, as they were until the serial-bus drives' came off. Never set in play.
static var probe_hardwired := false
## Where a stand-in plug finds a base-game model of its connector, should one ship
## (imported-assets/connectors: a `Shell` worn in place of the built block, its
## `CordExit` the cord's way out). Until then ConnectorShapes builds the look.
const PLUG_GLBS := {
	"cbm_serial": "res://imported-assets/connectors/cbm_serial_plug/cbm_serial_plug.glb",
	"amiga1000_keyboard_plug": "res://imported-assets/connectors/a1000_keyboard_plug/a1000_keyboard_plug.glb",
	"cbm_cassette": "res://imported-assets/connectors/cbm_cassette_plug/cbm_cassette_plug.glb",
	"amiga_disk_plug": "res://imported-assets/connectors/amiga_disk_plug/amiga_disk_plug.glb",
}

@onready var rope: VerletRope = $VerletRope
@onready var plug: UnitLeadPlug = $LeadPlug
## The plug at the unit's end of a cable (`lead_sockets`), or null on a hardwired cord.
var unit_plug: UnitLeadPlug = null

var _reach := 0.0
var _rope_built := false
## The console the plug last bound the unit to, so a pull knows whom to leave.
var _bound: RetroSystem = null
## Set once a save's record is on its way: a new unit's own seating then stays out.
var _restoring := false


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
	var second := lead.get_node("UnitPlug") as UnitLeadPlug
	if ExpansionCatalog.lead_sockets_of(owner_unit.expansion_id).is_empty() or probe_hardwired:
		# Hardwired: the cord grows out of the unit, one plug only.
		lead.remove_child(second)
		second.free()
	else:
		second.connector = lead_connector
		lead.unit_plug = second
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
	if chained():
		add_to_group(CHAIN_GROUP)
	rope.rope_color = ExpansionCatalog.field_of(unit.expansion_id, "lead_color")
	rope.ribbon_count = int(ExpansionCatalog.field_of(unit.expansion_id, "lead_ribbon"))
	for p: UnitLeadPlug in ends():
		p.cable = self
		p.add_collision_exception_with(unit)
		_size_plug(p)
		_wear_plug_model(p)
	if unit_plug != null:
		plug.add_collision_exception_with(unit_plug)
	park_plug()
	_build_rope.call_deferred()
	if detachable():
		_seat_new.call_deferred()


## A new cable comes with its unit end in the unit's first socket, where the hardwired
## cord used to leave; a restore (restore_record) says where it is instead.
func _seat_new() -> void:
	if not _restoring:
		seat_home("a new unit")


## The cord's plugs: `plug`, then `unit_plug` on a cable.
func ends() -> Array[UnitLeadPlug]:
	var out: Array[UnitLeadPlug] = [plug]
	if is_instance_valid(unit_plug):
		out.append(unit_plug)
	return out


## Whether the cord is a cable with a plug at the unit's end too (`lead_sockets`).
func detachable() -> bool:
	return is_instance_valid(unit_plug)


## Whether this cable is one of a daisy chain's (the row's `lead_chain`).
func chained() -> bool:
	return is_instance_valid(unit) and detachable() and ExpansionCatalog.chains(unit.expansion_id)


## The stand-in block for this connector: the plug's origin is its mating face, so
## the block runs back from it along -Z, where the cord leaves.
## A connector ConnectorShapes builds (the 1010's DB-23, the serial DIN, the Datasette's
## edge plug, the A1000 keyboard's 4P4C) wears that plug instead, its collider the box
## round the plug's body and its cord out of the plug's own CordExit.
func _size_plug(p: UnitLeadPlug) -> void:
	var s: Vector3 = PLUG_SIZES.get(connector, PLUG_SIZE_DEFAULT)
	var tip := p.get_node_or_null("PlugTip") as MeshInstance3D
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
		var shape := p.get_node_or_null(path) as CollisionShape3D
		if shape == null:
			continue
		var b := BoxShape3D.new()
		b.size = s + (Vector3(0.012, 0.012, 0.004) if path.begins_with("Pointer") else Vector3.ZERO)
		shape.shape = b
		shape.position = Vector3(0.0, 0.0, -s.z * 0.5)
	p.cable_anchor = (built["exit"] as Transform3D).origin if not built.is_empty() else Vector3(0.0, 0.0, -s.z)
	if not built.is_empty():
		_mark_cord_exit(p, built["exit"])
		if p == plug:
			print("[Expansion] %s: its %s plug built (%d triangles), the cord out at %s" % [unit.expansion_id if unit != null else "?",
				connector, int(built["tris"]), p.cable_anchor])
	_wear_connector_glb(p)


## A CordExit marker on a built plug, where its cord leaves (-Z the way): the frame a
## base-game model of the connector carries too (imported-assets/connectors).
func _mark_cord_exit(p: UnitLeadPlug, at: Transform3D) -> void:
	var exit_mark := p.get_node_or_null(PlugExit.MARKER) as Node3D
	if exit_mark == null:
		exit_mark = Node3D.new()
		exit_mark.name = PlugExit.MARKER
		p.add_child(exit_mark)
	exit_mark.transform = at


## The connector's base-game model (PLUG_GLBS), when one ships: a `Shell` in place of the
## built block, the cord out of its CordExit. Absent, the built block stays.
func _wear_connector_glb(p: UnitLeadPlug) -> void:
	var path := str(PLUG_GLBS.get(connector, ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	var packed := load(path) as PackedScene
	if packed == null:
		return
	var shell := packed.instantiate() as Node3D
	shell.name = "Shell"
	p.add_child(shell)
	var tip := p.get_node_or_null("PlugTip") as Node3D
	if tip != null:
		tip.visible = false
	var marker := shell.find_child(PlugExit.MARKER, true, false) as Node3D
	if marker != null:
		p.cable_anchor = shell.transform * marker.position
	if p == plug:
		print("[Expansion] %s: its %s plugs wear %s" % [unit.expansion_id, connector, path.get_file()])


## A model the unit's row (or its mod's shell) puts on the plug in place of the
## block: `lead_plug_model` at `lead_plug_transform` in the plug's frame.
## The unit-end plug of a cable wears it at the transform's basis with its origin on the
## socket's mouth: the offset a mod gives is for the CONSOLE's socket (the 64's stands
## out of a face plate), and the drive's own sockets are plain DINs at their anchors.
func _wear_plug_model(p: UnitLeadPlug) -> void:
	var path := str(ExpansionCatalog.field_of(unit.expansion_id, "lead_plug_model"))
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	var packed := load(path) as PackedScene
	if packed == null:
		return
	var model := packed.instantiate() as Node3D
	model.name = "PlugModel"
	var xf: Transform3D = ExpansionCatalog.field_of(unit.expansion_id, "lead_plug_transform")
	model.transform = xf if p == plug else Transform3D(xf.basis, Vector3.ZERO)
	p.add_child(model)
	for hide: String in ["PlugTip", "Shell"]:
		var tip := p.get_node_or_null(hide) as Node3D
		if tip != null:
			tip.visible = false
	var marker := model.find_child(PlugExit.MARKER, true, false) as Node3D
	if marker != null:
		p.cable_anchor = model.transform * marker.position
	print("[Expansion] %s: its %s plug wears %s" % [unit.expansion_id,
		"unit-end" if p == unit_plug else "cord's", path.get_file()])


func _build_rope() -> void:
	if not is_inside_tree() or not is_instance_valid(exit):
		return
	if detachable():
		# A cable: plug to plug, each end leaving its plug's CordExit.
		rope.start_node = unit_plug
		rope.start_anchor_offset = unit_plug.cable_anchor
	else:
		rope.start_node = exit
	rope.end_node = plug
	rope.end_anchor_offset = plug.cable_anchor
	rope._init_points()
	_reach = float(rope.segment_count) * rope.segment_length
	_rope_built = true


## Lay the plug down behind the unit, a short way out along the cord's exit. A cable's
## unit end stays where it is (in the unit's socket, seat_home).
func park_plug() -> void:
	if not is_instance_valid(exit) or not exit.is_inside_tree():
		return
	var out := -exit.global_basis.z.normalized()
	# A cord out of a cartridge's top leaves straight up.
	var up := Vector3.UP if absf(out.y) < 0.99 else Vector3.BACK
	var at := exit.global_position + out * 0.15
	plug.global_position = at
	plug.look_at(at + out, up)
	plug.linear_velocity = Vector3.ZERO
	if detachable() and unit_plug.seated_port() == null and not unit_plug.is_held():
		unit_plug.global_position = exit.global_position + out * 0.05
		unit_plug.look_at(unit_plug.global_position + out, up)
		unit_plug.linear_velocity = Vector3.ZERO


## A cable's unit end into the unit's first own socket, as a new unit comes (and as a
## save from before the cord came off is read). Nothing on a hardwired cord, or when
## that end is already in a socket or a hand. Returns whether it is seated now.
func seat_home(why: String) -> bool:
	if not detachable() or not is_instance_valid(unit):
		return false
	if unit_plug.seated_port() != null:
		return true
	if unit_plug.is_held():
		return false
	var home := unit.own_lead_sockets()
	if home.is_empty() or not unit_plug.is_inside_tree():
		print("[Expansion] %s: no socket of its own to seat its cable's end in (%s)" % [unit.expansion_id, why])
		return false
	for port: UnitLeadPort in home:
		if not port.has_snapped_object():
			print("[Expansion] %s: its cable's end into its own %s (%s)" % [unit.expansion_id, port.name, why])
			port.pick_up_object(unit_plug)
			return true
	print("[Expansion] %s: both its sockets are full; its cable's end left loose (%s)" % [unit.expansion_id, why])
	return false


func _physics_process(_delta: float) -> void:
	if not _rope_built or not is_instance_valid(exit) or not is_instance_valid(plug):
		return
	if detachable():
		_tether_cable()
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


## A cable's two plugs kept within its length of each other (CompositeCable._clamp_pair):
## only a LOOSE end is reeled; with neither held, the unit end stands in as the fixed one.
## Both in sockets and pulled apart past the cord's reach (the drive carried away from its
## computer), the end that is not in the unit comes out, as the hardwired cord's did.
func _tether_cable() -> void:
	var reach := float(rope.segment_count) * rope.segment_length
	var a := unit_plug.global_transform * unit_plug.cable_anchor
	var b := plug.global_transform * plug.cable_anchor
	if unit_plug.is_held() and plug.is_held():
		if a.distance_to(b) <= reach + YANK_SLACK:
			return
		var far := plug
		var far_port := plug.seated_port()
		if far_port == null or far_port.get_device() == unit:
			far = unit_plug
			far_port = unit_plug.seated_port()
		if far_port != null:
			print("[Expansion] %s: its cable's ends %.2f m apart, past its %.2f m -- the %s end came out of %s"
				% [unit.expansion_id, a.distance_to(b), reach, "unit" if far == unit_plug else "far", far_port.name])
			MainsSync.release(far)
		return
	if plug.is_held():
		PlugTether.reel_in(unit_plug, a, b, reach)
	else:
		PlugTether.reel_in(plug, b, a, reach)


## The socket told us its plug moved (Port._announce): join the unit to the console
## behind a UnitLeadPort it is now in, or part it from the one it left.
func on_plug_seating_changed() -> void:
	if not is_instance_valid(unit):
		return
	# Told to the other players, one event per end that moved (MainsSync), named by the unit.
	MainsSync.report(unit)
	if chained():
		resolve_chain(get_tree(), connector)
		return
	if detachable():
		_resolve_cable()
		return
	if not binds_host():
		# A cord between two units (the RAM Adapter's to the drive): where it is seated
		# changes nothing but the picture; the console's own stack joins the two. An MSX drive
		# is joined by it (RetroExpansion.settle_cabled_unit).
		var held := plug.seated_port() if is_instance_valid(plug) else null
		print("[Expansion] %s: its %s plug %s" % [unit.expansion_id, connector,
			("in %s's %s" % [held.get_device().name if held.get_device() != null else "?", held.name]) if held != null else "out"])
		unit.settle_cabled_unit()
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


## A cable's join: one end in a console's socket that takes this unit, the other in one
## of the unit's own. Anything else parts it, saying which end is missing.
func _resolve_cable() -> void:
	var sys: RetroSystem = null
	var sys_port: Port = null
	var home: Port = null
	for p: UnitLeadPlug in ends():
		var port := p.seated_port()
		if port == null:
			continue
		var dev := port.get_device()
		if dev is RetroSystem:
			sys = dev as RetroSystem
			sys_port = port
		elif dev == unit:
			home = port
	if sys != null and home != null and ExpansionCatalog.takes_host(unit.expansion_id, sys.systemid):
		if _bound != sys:
			print("[Expansion] %s: its cable (%s) from its %s to %s's %s -- joined"
				% [unit.expansion_id, Connectors.label_of(connector), home.name, sys.name, sys_port.name])
			_bound = sys
			unit.bind_to_host(sys)
		return
	var why := "neither end in a socket"
	if sys != null and home == null:
		why = "its end in %s's %s, the other not in the unit" % [sys.name, sys_port.name]
	elif sys == null and home != null:
		why = "its end in its own %s, the other not in a computer" % home.name
	elif sys != null:
		why = "in %s, which is no %s console" % [sys.name, ExpansionCatalog.host_of(unit.expansion_id)]
	if _bound != null or unit.get_host() != null:
		print("[Expansion] %s: its cable %s -- parted from %s" % [unit.expansion_id, why,
			_bound.name if is_instance_valid(_bound) else "its console"])
		_bound = null
		unit.unbind_from_host()
	else:
		print("[Expansion] %s: its cable %s -- not joined" % [unit.expansion_id, why])


## A daisy chain's join (`lead_chain`): the cables of `lead_connector` whose two ends are in
## sockets are the links, and every unit that reaches a console through them is joined to it.
## Worked out over the whole room, because a plug pulled between two units parts everything
## past it. The nearer unit joins first, so a console's units are in the chain's order.
static func resolve_chain(tree: SceneTree, lead_connector: String) -> void:
	if tree == null:
		return
	var units: Array[RetroExpansion] = []
	var links: Dictionary = {}
	for node in tree.get_nodes_in_group(CHAIN_GROUP):
		var lead := node as UnitLead
		if lead == null or lead.connector != lead_connector or not is_instance_valid(lead.unit):
			continue
		units.append(lead.unit)
		var a := lead.plug.seated_port() if is_instance_valid(lead.plug) else null
		var b := lead.unit_plug.seated_port() if is_instance_valid(lead.unit_plug) else null
		if a == null or b == null:
			continue
		for pair: Array in [[a.get_device(), b.get_device()], [b.get_device(), a.get_device()]]:
			if pair[0] != null and pair[1] != null and pair[0] != pair[1]:
				(links.get_or_add(pair[0], []) as Array).append(pair[1])
	# Outward from each console, a cable at a time.
	var found: Dictionary = {}
	var order: Array = links.keys().filter(func(d: Node3D) -> bool: return d is RetroSystem)
	for sys: Node3D in order.duplicate():
		found[sys] = sys
	while not order.is_empty():
		var at: Node3D = order.pop_front()
		for next: Node3D in links.get(at, []):
			var next_unit := next as RetroExpansion
			if found.has(next) or next_unit == null \
					or not ExpansionCatalog.takes_host(next_unit.expansion_id, (found[at] as RetroSystem).systemid):
				continue
			found[next] = found[at]
			order.append(next)
	for unit_: RetroExpansion in units:
		if unit_.get_host() != null and unit_.get_host() != found.get(unit_):
			print("[Expansion] %s: its chain no longer reaches %s -- parted" % [unit_.expansion_id, unit_.get_host().name])
			unit_.unbind_from_host()
	for reached: Node3D in found:
		var joined := reached as RetroExpansion
		if joined != null and joined.get_host() != found[reached]:
			print("[Expansion] %s: on %s's %s chain -- joined" % [joined.expansion_id, (found[reached] as Node3D).name,
				Connectors.label_of(lead_connector)])
			joined.bind_to_host(found[reached] as RetroSystem)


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
	for p: UnitLeadPlug in ends():
		if is_instance_valid(p) and p.is_inside_tree():
			var holder := p.seated_port()
			if holder != null:
				holder.drop_object()
	queue_free()


# ── Netplay: named by the unit (RetroExpansion.seating / net_seat_plug) ─────────

## The plug at one end (END_PLUG, END_UNIT), or null.
func plug_at(end: int) -> UnitLeadPlug:
	match end:
		END_PLUG:
			return plug
		END_UNIT:
			return unit_plug if detachable() else null
	return null


## Where each end is, one record per plug (MainsSync.report's shape).
func seating() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: int in [END_PLUG, END_UNIT]:
		var p := plug_at(e)
		if p == null:
			continue
		var socket := p.seated_port()
		out.append({"plug": p, "end": e, "cord": 0,
			"device": socket.get_device() if socket != null else null,
			"port": String(socket.name) if socket != null else ""})
	return out


## A peer's seat of one end (EV_RCA_PLUG), and its pull (EV_RCA_UNPLUG).
func net_seat_plug(end: int, device: Node3D, port_name: String) -> void:
	if device is RetroSystem:
		(device as RetroSystem).build_lead_sockets()
	var p := plug_at(end)
	# Still in another socket here (a pull that this peer has not heard yet): out of it
	# first, or the socket the peer named cannot take it.
	var holder := p.seated_port() if p != null else null
	if holder != null and (holder.get_device() != device or String(holder.name) != port_name):
		print("[Expansion] %s: a peer's seat moves its %s end out of %s first" % [unit.expansion_id,
			"unit" if end == END_UNIT else "far", holder.name])
		holder.drop_object()
	MainsSync.seat(p, device, port_name)


func net_release_plug(end: int) -> void:
	MainsSync.release(plug_at(end))


# ── Persistence: the unit's entry carries it (ScenePersistence `lead`) ──────────

## What the unit's save entry records: where the plug is, and the socket it is in; on a
## cable, the same for its unit end under `unit_end`.
func save_record() -> Dictionary:
	var rec := _end_record(plug)
	if detachable():
		rec["unit_end"] = _end_record(unit_plug)
	return rec


static func _end_record(p: UnitLeadPlug) -> Dictionary:
	var at := p.global_position
	var r := p.global_rotation_degrees
	var holder := p.seated_port()
	return {
		"position": [at.x, at.y, at.z],
		"rotation": [r.x, r.y, r.z],
		"device": holder.get_device() if holder != null else null,
		"port": String(holder.name) if holder != null else "",
	}


## Put it back as saved: the plug in its socket, or lying where it was. `device` is
## already resolved to a node (or null).
func restore_record(rec: Dictionary) -> void:
	_restoring = true
	if not is_inside_tree() or not is_node_ready():
		_restore_when_in.call_deferred(rec)
		return
	_apply_record.call_deferred(rec)


func _restore_when_in(rec: Dictionary) -> void:
	restore_record(rec)


func _apply_record(rec: Dictionary) -> void:
	if detachable():
		var end_rec: Variant = rec.get("unit_end")
		if end_rec is Dictionary:
			_apply_end(unit_plug, end_rec as Dictionary)
		else:
			# Saved before the drive's cord came off it: that end was in the drive. Re-keyed as
			# it loads (the next save writes `unit_end`).
			print("[Expansion] %s: a save from before its cable came off it (no unit_end) -- that end back in its own socket"
				% (unit.expansion_id if is_instance_valid(unit) else "?"))
			_drop_unit_end()
			seat_home("an old save")
	_apply_end(plug, rec)
	if _rope_built:
		rope._init_points()


## The unit end out of whatever socket it came in (a new unit seats it at once), so a
## record that says otherwise is the one that holds.
func _drop_unit_end() -> void:
	var holder := unit_plug.seated_port()
	if holder != null:
		holder.drop_object()


func _apply_end(p: UnitLeadPlug, rec: Dictionary) -> void:
	if p == unit_plug:
		_drop_unit_end()
	var pos: Array = rec.get("position", [])
	var rot: Array = rec.get("rotation", [])
	if pos.size() == 3:
		p.global_position = Vector3(pos[0], pos[1], pos[2])
	if rot.size() == 3:
		p.global_rotation_degrees = Vector3(rot[0], rot[1], rot[2])
	var device: Variant = rec.get("device")
	var port_name := str(rec.get("port", ""))
	if device is Node and is_instance_valid(device) and not port_name.is_empty():
		# The console builds its lead sockets on a deferred call; a restore can land first.
		if device is RetroSystem:
			(device as RetroSystem).build_lead_sockets()
		var port := CompositeCable.port_named(device as Node, port_name)
		if port != null and p.is_in_group(port.snap_require):
			port.pick_up_object(p)
		else:
			print("[Expansion] %s: its saved socket %s is gone or no longer takes its plug; left loose"
				% [unit.expansion_id if is_instance_valid(unit) else "?", port_name])
