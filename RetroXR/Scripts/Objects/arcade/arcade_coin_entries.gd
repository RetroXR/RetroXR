## ArcadeCoinEntries — a cabinet's coin entry units (ArcadeCoinEntry), one to each coin slot: a snap zone on the back of the coin door
## behind the slot, swinging with the door, and the unit seated in it. One node per cabinet, "CoinEntries", on the machine (the
## spawned RetroSystem), so it outlives its form's doors.
##
## Who seeds a unit, as CoverSlots does for covers. On a cabinet spawned fresh, every slot gets a unit of the cabinet's own currency
## (default_kind: a US cabinet's quarter, the RETRO XR token on the Morphing Arcade Cabinet) as it is built. On one being restored
## (ScenePersistence marks it CoverSlots.RESTORING) the save says (told()): each slot's unit, or null for one taken out; a slot the
## save does not name (a save from before units) gets a fresh one. A board that turns the cabinet into another (rebuild_system) is
## such a restore, so the units come across (doors_built() sees to one for a door the new cabinet has not). A form built again in
## place (RetroSystemModelArcadeCabinet.morph_to) frees its doors: hold_units() first and the doors built again take them back, and
## release_held() sees to any whose slot the new form has not: the cabinet's stock unit goes with its door, one the player set for
## another coin is set down.
##
## A seated unit dresses its slot (ArcadeCoinModule.set_entry): the slot takes coins while one is in and not while none is, and a door
## that is the form's own (the Morphing cabinet's) moves its slot onto the unit's slit and hides its own lip and label.
class_name ArcadeCoinEntries
extends Node

const NODE_NAME := "CoinEntries"
## Every entry slot is in this group.
const SLOT_GROUP := &"arcade_coin_entry_slot"
## How near a unit must be brought to seat: its middle within this of the slot's (the entry's back on the door).
const GRAB_DISTANCE := 0.06
## On a restored machine: what its save said about its units (told()).
const _SAVED := &"coin_entries_saved"
## On a machine built again from another (rebuilt_from): that one's stock kind, until its doors are built and its units placed.
const _REBUILT_STOCK := &"coin_entries_rebuilt_stock"

## The currency a slot with no unit of its own gets (ArcadeCoins kind).
var default_kind := ArcadeCoins.TOKEN
## index -> its zone, and the door's module whose slot the unit dresses.
var _slots: Dictionary = {}
var _modules: Dictionary = {}
## index -> the unit seated there (kept past a drop only while the drop is being looked at).
var _units: Dictionary = {}
## What the save said: index -> unit or null; `_told` false until then.
var _saved: Dictionary = {}
var _told := false
var _settled: Dictionary = {}
## index -> a unit held while its door is built again (hold_units).
var _held: Dictionary = {}
## The stock kind of the cabinet the held units came off: the new doors may bring another default_kind before release_held().
var _held_stock := ArcadeCoins.TOKEN
## Units let go by a machine being rebuilt are left as they are (ScenePersistence holds them still for the new one).
var _rebuilding := false


## The machine's CoinEntries, made on first use. `host` is the spawned machine.
static func on(host: Node) -> ArcadeCoinEntries:
	var entries := of(host)
	if entries == null and host != null:
		entries = ArcadeCoinEntries.new()
		entries.name = NODE_NAME
		if host.has_meta(_SAVED):
			entries._saved = host.get_meta(_SAVED)
			entries._told = true
		host.add_child(entries)
	return entries


static func of(host: Node) -> ArcadeCoinEntries:
	return host.get_node_or_null(NODE_NAME) as ArcadeCoinEntries if host != null else null


## ScenePersistence's word on a restored machine's units (index -> unit or null), given whether or not its doors are built yet.
static func told(host: Node, saved: Dictionary) -> void:
	if host == null:
		return
	host.set_meta(_SAVED, saved)
	var entries := of(host)
	if entries != null:
		entries.restore(saved)


## ScenePersistence.rebuild_system's word on a machine made in place of `old`, before it enters the room: what was `old`'s stock.
static func rebuilt_from(made: Node, old: Node) -> void:
	var entries := of(old)
	if made != null and entries != null:
		made.set_meta(_REBUILT_STOCK, entries.default_kind)


## The cabinet's word that it has built every door it has now. On a machine built again from another, the old one's units these doors
## have no slot for are released as a form's are: they lay loose inside the new cabinet, where the old one's doors had been (until
## 2026-12-30). Deferred: a board seated in this frame has asked for its form already, whose doors may be the ones they are for.
func doors_built() -> void:
	var host := get_parent()
	if host != null and host.has_meta(_REBUILT_STOCK):
		_release_unplaced.call_deferred()


func _release_unplaced() -> void:
	var host := get_parent()
	if host == null or not _told or not host.has_meta(_REBUILT_STOCK):
		return
	_held_stock = str(host.get_meta(_REBUILT_STOCK))
	host.remove_meta(_REBUILT_STOCK)
	for i: int in _saved.keys():
		var unit: Variant = _saved[i]
		if slot(i) != null or not is_instance_valid(unit):
			continue
		_saved.erase(i)
		if unit is ArcadeCoinEntry and not (unit as ArcadeCoinEntry).is_picked_up():
			_held[i] = unit
	release_held()


## The slot behind door `module`'s coin slot, index `index` (the slot's player order on the cabinet), under `parent` (a node that
## swings with the door) at `seat` in its frame: the entry's back on the door, +Z out of the door's face. `move_slot`: the module's
## slot is the door's own and follows the unit's slit. Built once per door: a door built again (a morph) builds it again.
func build(index: int, parent: Node3D, seat: Transform3D, module: ArcadeCoinModule, move_slot: bool) -> XRToolsSnapZone:
	var zone := slot(index)
	if zone != null and zone.get_parent() == parent:
		return zone
	zone = CoverSlots.make_zone("CoinEntrySlot%d" % (index + 1), str(ArcadeCoinEntry.GROUP), GRAB_DISTANCE, parent)
	zone.add_to_group(SLOT_GROUP)
	zone.transform = seat
	zone.set_meta(&"move_slot", move_slot)
	_slots[index] = zone
	_modules[index] = module
	_units.erase(index)
	zone.has_picked_up.connect(_on_seated.bind(index, zone))
	zone.has_dropped.connect(_on_unseated.bind(index, zone))
	_hook_door(zone)
	if module != null:
		module.set_entry(null, Transform3D.IDENTITY, 0.0, move_slot)
		if not module.door_toggled.is_connected(_on_door_toggled):
			module.door_toggled.connect(_on_door_toggled.bind(index))
	if _held.has(index):
		var unit := _held[index] as ArcadeCoinEntry
		_held.erase(index)
		_settled[index] = true
		if is_instance_valid(unit):
			_unhold(unit)
			unit.global_transform = zone.global_transform
			zone.pick_up_object(unit)
			return zone
	_settle(index)
	return zone


func slot(index: int) -> XRToolsSnapZone:
	var zone := _slots.get(index) as XRToolsSnapZone
	return zone if is_instance_valid(zone) and zone.is_inside_tree() else null


## The slots' indices, in order.
func indices() -> Array[int]:
	var out: Array[int] = []
	for i: int in _slots:
		if slot(i) != null:
			out.append(i)
	out.sort()
	return out


## Each slot and its unit, null for one taken out: what a save records.
func units() -> Dictionary:
	var out := {}
	for i in indices():
		out[i] = slot(i).picked_up_object as Node3D
	return out


## The unit in slot `index`, or null.
func unit_at(index: int) -> ArcadeCoinEntry:
	var zone := slot(index)
	return zone.picked_up_object as ArcadeCoinEntry if zone != null else null


## The kind every seated unit is set for, "" when they differ or none is in (the cabinet's menu shows it).
func common_kind() -> String:
	var out := ""
	for i in indices():
		var unit := unit_at(i)
		if unit == null:
			continue
		if out.is_empty():
			out = unit.coin_kind
		elif out != unit.coin_kind:
			return ""
	return out


## The cabinet's menu: every slot set for `kind`, a unit of another kind taken away and one of this put in, an empty slot filled.
func set_all(kind: String) -> void:
	if not ArcadeCoins.has_kind(kind):
		return
	for i in indices():
		var zone := slot(i)
		var unit := zone.picked_up_object as ArcadeCoinEntry
		if unit != null and unit.coin_kind == kind:
			continue
		if unit != null:
			zone.drop_object()
			unit.queue_free()
		CoverSlots.seat_new(zone, ArcadeCoinEntry.build(kind))
	print("[CoinEntries] %s: every slot set for %s" % [get_parent().name, kind])


## The save's word (told()).
func restore(saved: Dictionary) -> void:
	_saved = saved
	_told = true
	for i in indices():
		_settle(i)


func _settle(index: int) -> void:
	if _settled.has(index):
		return
	var host := get_parent()
	var restoring := host != null and host.has_meta(CoverSlots.RESTORING)
	if restoring and not _told:
		return
	_settled[index] = true
	var zone := slot(index)
	# The save's word is used once: the machine stays marked restoring, and a door built again later (a morph) is not a restore.
	if restoring and _saved.has(index):
		var unit: Variant = _saved[index]
		_saved.erase(index)
		if unit != null and is_instance_valid(unit) and not (unit as XRToolsPickable).is_picked_up():
			CoverSlots.seat_saved(zone, unit as Node3D)
		return
	_seed.call_deferred(index)


func _seed(index: int) -> void:
	var zone := slot(index)
	if zone == null or zone.has_snapped_object():
		return
	CoverSlots.seat_new(zone, ArcadeCoinEntry.build(default_kind))


## Before a form's doors go (morph_to): each unit out of its slot and held, still and out of sight, for the door built again.
func hold_units() -> void:
	_held_stock = default_kind
	for i in indices():
		var zone := slot(i)
		var unit := zone.picked_up_object as ArcadeCoinEntry
		_settled.erase(i)
		if unit == null:
			continue
		zone.drop_object()
		_held[i] = unit
		unit.freeze = true
		unit.visible = false
		unit.set_meta(&"held_layer", unit.collision_layer)
		unit.collision_layer = 0
	_slots.clear()


## After the doors are built: a unit whose door the cabinet has no more. The cabinet's stock one goes with its door, as it came with it (a
## door built again gets a fresh one); one set for another coin is the player's choice and is set down loose in front of the cabinet.
## Every one was set down until 2026-12-30, and a load stands the cabinet in its own two-door form before its board is in: each load
## of a one-door game (Pac-Man) seeded the second door and then put its unit on the floor, where the next save kept it.
func release_held() -> void:
	var host := get_parent() as Node3D
	var k := 0
	for i: int in _held.keys():
		var unit := _held[i] as ArcadeCoinEntry
		_held.erase(i)
		if not is_instance_valid(unit):
			continue
		if unit.coin_kind == _held_stock:
			print("[CoinEntries] %s: no door %d any more; its stock %s unit goes with it" % [_host_name(), i + 1, unit.coin_kind])
			unit.queue_free()
			continue
		print("[CoinEntries] %s: no door %d any more; its %s unit is set down in front" % [_host_name(), i + 1, unit.coin_kind])
		_unhold(unit)
		if host != null:
			unit.global_position = host.global_transform * Vector3(-0.15 + 0.1 * k, 0.05, 0.6)
		k += 1


func _host_name() -> String:
	var host := get_parent()
	return str(host.name) if host != null else "(no machine)"


static func _unhold(unit: ArcadeCoinEntry) -> void:
	unit.visible = true
	unit.freeze = false
	if unit.has_meta(&"held_layer"):
		unit.collision_layer = int(unit.get_meta(&"held_layer"))
		unit.remove_meta(&"held_layer")


## Called by ScenePersistence.rebuild_system on the machine going: its units are left to the rebuild.
func before_rebuild() -> void:
	_rebuilding = true


func _on_seated(what: Node3D, index: int, zone: XRToolsSnapZone) -> void:
	var unit := what as ArcadeCoinEntry
	if unit == null:
		return
	_units[index] = unit
	_set_reach(zone, unit)
	var module := _modules.get(index) as ArcadeCoinModule
	if module != null and is_instance_valid(module):
		module.set_entry(unit, zone.transform, ArcadeCoinEntry.SLIT_LENGTH, bool(zone.get_meta(&"move_slot", false)))
	_show(index)


func _on_unseated(index: int, zone: XRToolsSnapZone) -> void:
	var unit := _units.get(index) as ArcadeCoinEntry
	_units.erase(index)
	var module := _modules.get(index) as ArcadeCoinModule
	if module != null and is_instance_valid(module):
		module.set_entry(null, Transform3D.IDENTITY, 0.0, bool(zone.get_meta(&"move_slot", false)))
	if unit == null or not is_instance_valid(unit) or _rebuilding:
		return
	unit.visible = true
	# The machine deleted with its doors shut: its units go with it.
	var host := get_parent()
	if host != null and host.is_queued_for_deletion():
		unit.queue_free()


## The door `zone` swings with (the VRHinge whose door is above it), if any: the unit follows it in the frame the door moves (the
## grab driver follows a zone in physics steps, and a door turned by a hand each frame left the unit a step behind it: the owner,
## 2026-12-10: "it seems to lag behind the door slightly"), and the door's grip yields to a hand reaching the unit.
func _hook_door(zone: XRToolsSnapZone) -> void:
	var hinge := door_hinge_of(zone)
	if hinge == null:
		return
	hinge.rotation_changed.connect(func(_deg: float) -> void: _follow(zone))
	hinge.grip_yields.append(func(ctrl: XRController3D) -> bool: return hand_reaches(zone, ctrl))


## The VRHinge whose door `zone` rides on, or null.
static func door_hinge_of(zone: Node3D) -> VRHinge:
	var at := zone.get_parent()
	while at != null:
		for child in at.get_children():
			var hinge := child as VRHinge
			if hinge != null and hinge.target != null and (hinge.target == zone or hinge.target.is_ancestor_of(zone)):
				return hinge
		at = at.get_parent()
	return null


## The seated unit put where its zone is now.
static func _follow(zone: XRToolsSnapZone) -> void:
	if not is_instance_valid(zone):
		return
	var unit := zone.picked_up_object as XRToolsPickable
	var driver := unit.get("_grab_driver") as XRToolsGrabDriver if unit != null else null
	if driver != null and is_instance_valid(driver):
		driver.snap_now()


## Whether `ctrl`, a free hand, is reaching for the unit seated in `zone` (the zone's reach, from where the hand takes hold).
static func hand_reaches(zone: XRToolsSnapZone, ctrl: XRController3D) -> bool:
	if not is_instance_valid(zone) or not zone.enabled or not zone.has_snapped_object() or not is_instance_valid(ctrl):
		return false
	var pickup := ctrl.get_node_or_null("FunctionPickup") as Node3D
	return zone.reaches((pickup if pickup != null else ctrl).global_position) >= 0.0


## A hand takes a seated unit anywhere on it, not only within GRAB_DISTANCE of its seat on the door's back: the mechanism stands
## ten centimetres behind that (the owner, 2026-12-10: "i can't seem to grab the coin mechanical thing"). Only from behind the
## door's back (the seat's -Z), so never through a shut door.
static func _set_reach(zone: XRToolsSnapZone, unit: ArcadeCoinEntry) -> void:
	var col := unit.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col == null or not (col.shape is BoxShape3D):
		return
	var size := (col.shape as BoxShape3D).size
	var core := AABB(col.position - size * 0.5, size)
	var reach := core.grow(REACH_MARGIN)
	reach.size.z = maxf(minf(reach.end.z, 0.0) - reach.position.z, 0.0)
	zone.reach_core = core
	zone.reach_box = reach


## How far round a seated unit a hand still takes it (metres).
const REACH_MARGIN := 0.04


## A door taken off the front (a game with fewer coin inputs): its unit goes out of sight and its slot takes none.
func _on_door_toggled(on: bool, index: int) -> void:
	_show(index)
	var zone := slot(index)
	if zone != null:
		zone.enabled = on


func _show(index: int) -> void:
	var module := _modules.get(index) as ArcadeCoinModule
	var unit := unit_at(index)
	if unit != null and module != null and is_instance_valid(module):
		unit.visible = module.door_enabled()
