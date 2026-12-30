## The coin entry units (ArcadeCoinEntry, ArcadeCoinEntries; the owner, 2026-12-08): the lit entry and its mechanism as one swappable
## part behind each coin slot, one per currency. On the real Morphing Arcade Cabinet standing on a floor (no mod): a unit seated behind
## each door as it comes, the door's slot moved onto the unit's slit and its lip and label gone; a unit taken out leaves a slot that
## takes no coin, and one put in is the slot's again; the cabinet's menu sets them all; a save names each slot's unit and each unit's
## coin; a form built again keeps the units it has doors for, sets down one set for another coin and takes its stock ones with their
## doors; a board's rebuild into another model carries them, and sees the same way to one it has no door for; and a room saved and loaded with a game in the cabinet has a unit in each
## door and none on the floor, load after load.
extends "res://Tests/test_suite.gd"

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")


func _ready() -> void:
	suite_tag = "coin-entry"
	show_pass_detail = true
	get_tree().create_timer(150).timeout.connect(func() -> void: get_tree().quit(1))
	var floor_body := StaticBody3D.new()
	var floor_col := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(10, 0.1, 10)
	floor_col.shape = floor_shape
	floor_col.position.y = -0.05
	floor_body.add_child(floor_col)
	add_child(floor_body)
	_units_build()
	var sys := _spawn(Vector3.ZERO)
	await _wait(120)
	var entries := ArcadeCoinEntries.of(sys)
	_ok(entries != null, "the cabinet has its coin entries")
	if entries == null:
		_finish()
		return
	_fresh(sys, entries)
	_hand_box(sys)
	await _out_and_in(sys, entries)
	await _set_all(entries)
	await _side_by_side()
	await _hinged_door()
	_saved(sys, entries)
	sys = await _morph(sys, entries)
	await _rebuild(sys)
	await _rebuild_fewer_doors()
	await _rebuild_more_doors()
	await _reload("pacman", 1)
	await _reload("tmnt", 4)
	_finish()


func _spawn(at: Vector3) -> RigidBody3D:
	var sys := SYSTEM_SCENE.instantiate() as RigidBody3D
	sys.set("model_id", "arcade_cabinet_generic")
	sys.set("systemid", "arcade")
	add_child(sys)
	sys.global_position = at
	sys.add_to_group("spawned")
	return sys


func _doors(sys: Node) -> Array[ArcadeCoinModule]:
	var out: Array[ArcadeCoinModule] = []
	for n in sys.find_children("CoinDoor*", "Node3D", true, false):
		if n is ArcadeCoinModule:
			out.append(n as ArcadeCoinModule)
	out.sort_custom(func(a: ArcadeCoinModule, b: ArcadeCoinModule) -> bool: return a.player < b.player)
	return out


func _slot_of(door: ArcadeCoinModule) -> ArcadeCoinSlot:
	return door.find_child("CoinSlot", true, false) as ArcadeCoinSlot


## Each kind's unit: its model, a box to physics, the slit where the build puts it; an unknown kind is the token's.
func _units_build() -> void:
	for k: String in ArcadeCoinEntry.kinds():
		var unit := ArcadeCoinEntry.build(k)
		var col := unit.get_node_or_null("CollisionShape3D") as CollisionShape3D
		var box := (col.shape as BoxShape3D).size if col != null and col.shape is BoxShape3D else Vector3.ZERO
		_ok(unit.get_node_or_null("Model") != null and ResourceLoader.exists(ArcadeCoinEntry.model_path(k)),
			"the %s unit wears its own model" % k, ArcadeCoinEntry.model_path(k))
		# the entry 26 x 40 in front, the mechanism 37 x 106 x 107 behind it
		_ok(box.x > 0.035 and box.x < 0.05 and box.y > 0.10 and box.y < 0.12 and box.z > 0.10 and box.z < 0.12,
			"the %s unit is a mechanism's size" % k, str(box))
		unit.free()
	var odd := ArcadeCoinEntry.build("no_such_coin")
	_eq(odd.coin_kind, ArcadeCoins.TOKEN, "a unit for an unknown coin is the token's")
	odd.free()


## As it comes: a token unit behind each door, the slot on its slit, upright, taking coins; the door's lip and COIN label gone.
func _fresh(sys: Node, entries: ArcadeCoinEntries) -> void:
	var doors := _doors(sys)
	_eq(entries.indices().size(), doors.size(), "a slot behind each coin door (%d)" % doors.size())
	for i in entries.indices():
		var unit := entries.unit_at(i)
		_ok(unit != null and unit.coin_kind == ArcadeCoins.TOKEN, "door %d comes with a token unit" % (i + 1))
		_ok(unit != null and unit.is_in_group("spawned"), "door %d's unit is the room's, so it saves" % (i + 1))
	if doors.is_empty():
		return
	var door := doors[0]
	var slot := _slot_of(door)
	var zone := entries.slot(0)
	var want := zone.transform * ArcadeCoinEntry.SLIT
	_ok(slot.position.distance_to(want) < 0.0005, "the door's slot is on the unit's slit", "%s vs %s" % [slot.position, want])
	_ok(slot.slot_long.dot(Vector3.UP) > 0.99, "the slot runs upright, as the slit does", str(slot.slot_long))
	_ok(door.has_entry() and (slot.collision_layer & ArcadeCoinSlot.POINTABLE_LAYER) != 0, "the slot takes coins")
	var lip := slot.get_node_or_null("ButtonMesh") as Node3D
	var label := door.get_node_or_null("CoinLabel") as Node3D
	_ok(lip != null and not lip.visible and label != null and not label.visible, "the door's own lip and COIN label are gone")
	# the unit's face stands on the plate, the mechanism behind the panel
	var unit := entries.unit_at(0)
	var face := door.global_transform.affine_inverse() * unit.global_position
	_ok(absf(face.z - 0.006) < 0.001, "the unit seats on the plate's face", str(face))


## A fingertip has a coin in a box IN FRONT of the slot's mouth, not in a ball round it that reached behind the door.
func _hand_box(sys: Node) -> void:
	var slot := _slot_of(_doors(sys)[0])
	var out := -slot.insert_dir_world()
	var sb := slot.slot_basis()
	_ok(slot.in_hand_box(slot.mouth() + out * 0.10), "a fingertip 10 cm in front of the slot has a coin")
	_ok(not slot.in_hand_box(slot.mouth() - out * 0.08), "one 8 cm behind the slot, inside the door, has none")
	_ok(not slot.in_hand_box(slot.mouth() + out * 0.05 + sb.y * 0.10), "nor one 10 cm off to the side of it")
	_eq(slot.bare_key, "token", "a token slot hands a bare hand the token, by the key a loose token has")


## Two slots side by side, as a cabinet's coin entries stand in pairs (5.6 cm apart on Turtles in Time's doors): a fingertip is
## the nearer one's only, so the coin at it is never the one beside it's.
func _side_by_side() -> void:
	var holder := Node3D.new()
	add_child(holder)
	holder.position = Vector3(-3, 1, 0)
	var a := ArcadeCoinSlot.new()
	var b := ArcadeCoinSlot.new()
	for s: ArcadeCoinSlot in [a, b]:
		s.insert_dir = Vector3(0, 0, -1)
		s.slot_long = Vector3.UP
		s.slot_length = 0.028
		holder.add_child(s)
	a.position = Vector3(0, 0, 0)
	b.position = Vector3(0.056, 0, 0)
	await _wait(2)
	var near_a := a.mouth() + Vector3(0.01, 0, 0.06)
	_ok(a.in_hand_box(near_a) and b.in_hand_box(near_a), "a fingertip in front of one slot is in the box of the one beside it too")
	_ok(a.claims(near_a) and not b.claims(near_a), "but only the nearer slot hands it a coin")
	var middle := (a.mouth() + b.mouth()) * 0.5 + Vector3(0, 0, 0.06)
	_ok(int(a.claims(middle)) + int(b.claims(middle)) == 1, "midway between them, one slot and only one")
	b.set_interactive(false)
	var near_b := b.mouth() + Vector3(-0.01, 0, 0.06)
	_ok(a.claims(near_b), "a slot that takes no coin does not keep the fingertip from the one beside it")
	_ok(not b.claims(near_b), "and hands the fingertip no coin of its own")
	# A slot switched off in the frame it was built (its door has no unit yet) is not woken a frame later by its own _ready.
	var hand := XRController3D.new()
	holder.add_child(hand)
	var c := ArcadeCoinSlot.new()
	holder.add_child(c)
	c.set_interactive(false)
	var d := ArcadeCoinSlot.new()
	holder.add_child(d)
	await _wait(2)
	_ok(d.is_processing(), "a slot that takes coins watches the hands")
	_ok(not c.is_processing(), "a slot switched off as it was built stays asleep: no coin at a fingertip")
	holder.queue_free()
	await _wait(2)


## A coin door that swings on a hinge (a cabinet from a model): its unit is taken anywhere on it, from behind the door only;
## the door's grip gives way to a hand reaching the unit; and the unit is on its seat in the frame the door turns.
func _hinged_door() -> void:
	var host := Node3D.new()
	host.name = "HingedHost"
	add_child(host)
	host.position = Vector3(3, 1, 0)
	var axis := Node3D.new()
	host.add_child(axis)
	var turn := Node3D.new()
	turn.name = "DoorPivot"
	axis.add_child(turn)
	var hinge := VRHinge.new()
	hinge.target = turn
	hinge.max_deg = 100.0
	hinge.grip_engages = true
	turn.add_child(hinge)
	var entries := ArcadeCoinEntries.on(host)
	var zone := entries.build(0, turn, Transform3D(Basis.IDENTITY, Vector3(0.05, 0.12, 0.0)), null, false)
	if zone.has_snapped_object():
		var seeded := zone.picked_up_object
		zone.drop_object()
		seeded.queue_free()
	var unit := ArcadeCoinEntry.build(ArcadeCoins.US_QUARTER)
	add_child(unit)
	unit.global_transform = zone.global_transform
	zone.pick_up_object(unit)
	await _wait(3)
	_ok(ArcadeCoinEntries.door_hinge_of(zone) == hinge, "the unit's slot knows the door it rides")
	var core := zone.reach_core
	var middle := zone.global_transform * core.get_center()
	_ok(core.size != Vector3.ZERO and zone.reaches(middle) >= 0.0,
		"a hand on the mechanism's middle reaches the unit (%.0f mm behind its seat)" % (-core.get_center().z * 1000.0))
	_ok(zone.reaches(zone.global_transform * Vector3(0, 0, 0.03)) < 0.0, "a hand in front of the door does not reach it through the door")
	var ctrl := XRController3D.new()
	add_child(ctrl)
	ctrl.global_position = middle
	_ok(hinge._grip_yields(ctrl), "the door's grip gives way to a hand reaching the unit")
	ctrl.global_position = zone.global_transform * Vector3(0, 0, 0.2)
	_ok(not hinge._grip_yields(ctrl), "and not to a hand away from it")
	var seat_before := zone.global_position
	hinge.call("_apply", 70.0, true)
	_ok(zone.global_position.distance_to(seat_before) > 0.05, "the door's turn moves the unit's seat",
		"%.1f mm" % (zone.global_position.distance_to(seat_before) * 1000.0))
	var off := unit.global_position.distance_to(zone.global_position)
	_ok(off < 0.0005, "the unit is on its seat the moment the door turns", "%.1f mm off" % (off * 1000.0))
	ctrl.queue_free()
	host.queue_free()
	unit.queue_free()
	await _wait(2)


## Taken out, the slot takes no coin; another put in is the slot's.
func _out_and_in(_sys: Node, entries: ArcadeCoinEntries) -> void:
	var zone := entries.slot(0)
	var old := entries.unit_at(0)
	var door := _doors(_sys)[0]
	zone.drop_object()
	await _wait(2)
	_ok(not door.has_entry() and (_slot_of(door).collision_layer & ArcadeCoinSlot.POINTABLE_LAYER) == 0,
		"with its unit out the slot takes no coin")
	_ok(is_instance_valid(old) and old.visible and not old.is_picked_up(), "the unit taken out is loose")
	var quarter := ArcadeCoinEntry.build(ArcadeCoins.US_QUARTER)
	add_child(quarter)
	quarter.add_to_group("spawned")
	quarter.global_transform = zone.global_transform
	zone.pick_up_object(quarter)
	await _wait(2)
	_ok(entries.unit_at(0) == quarter and door.has_entry(), "a quarter unit put in is the slot's")
	_eq(ArcadeCoins.kind_of(_slot_of(door).bare_key), ArcadeCoins.US_QUARTER,
		"a token unit swapped for a quarter's: the slot hands a bare hand a quarter now")
	# What went in is what lands and what comes back: a design named going in is the one the box and the return cup get.
	door.insert_coin_from(door.global_transform, true, "us_quarter:bicentennial")
	await _wait(90)
	_eq(door.landed_key, "us_quarter:bicentennial", "the coin that lands is the design that went in")
	door.return_coin()
	await _wait(2)
	var back := door.find_child("ReturnedCoin", true, false)
	_ok(back != null and str(back.get_meta(&"coin_key", "")) == "us_quarter:bicentennial"
			and (back as MeshInstance3D).mesh == ArcadeCoins.mesh_for("us_quarter:bicentennial"),
		"and the one given back is that design too", str(back.get_meta(&"coin_key", "")) if back != null else "none")
	_eq(entries.common_kind(), "", "the units differ now")
	old.queue_free()


## The cabinet's menu: every slot set for one currency; units of another taken away.
func _set_all(entries: ArcadeCoinEntries) -> void:
	var before := entries.unit_at(0)
	entries.set_all(ArcadeCoins.JP_100_YEN)
	await _wait(2)
	_eq(entries.common_kind(), ArcadeCoins.JP_100_YEN, "the menu sets every slot for 100 yen")
	_ok(not is_instance_valid(before) or before.is_queued_for_deletion(), "the units it replaced are gone")
	var door := _doors(entries.get_parent())[0]
	var slot := _slot_of(door)
	_eq(ArcadeCoins.kind_of(slot.bare_key), ArcadeCoins.JP_100_YEN, "a 100 yen slot hands a bare hand a 100 yen coin")
	_ok(slot.get("_held") != null and (slot.get("_held") as MeshInstance3D).mesh == ArcadeCoins.mesh_for(slot.bare_key),
		"and it is that coin's model at the fingertip", slot.bare_key)
	var designs := {}
	for i in 60:
		designs[door.roll_coin_key()] = true
	var known := true
	for k: String in designs:
		known = known and ArcadeCoins.kind_of(k) == ArcadeCoins.JP_100_YEN \
			and ArcadeCoins.variants(ArcadeCoins.JP_100_YEN).any(func(v: Dictionary) -> bool: return v["id"] == ArcadeCoins.variant_of(k))
	_ok(designs.size() >= 2 and known, "each coin it hands is one of the 100 yen's designs at random", str(designs.keys()))
	entries.set_all(ArcadeCoins.US_QUARTER)
	await _wait(2)
	_eq(entries.common_kind(), ArcadeCoins.US_QUARTER, "and then for quarters")
	door = _doors(entries.get_parent())[0]
	slot = _slot_of(door)
	_eq(ArcadeCoins.kind_of(slot.bare_key), ArcadeCoins.US_QUARTER, "a quarter slot hands a bare hand a quarter")
	var keys: Array = door.get("_keys")
	var queued := keys.size()
	door.insert_coin()
	keys = door.get("_keys")
	_ok(keys.size() == queued + 1 and ArcadeCoins.kind_of(str(keys.back())) == ArcadeCoins.US_QUARTER
			and not ArcadeCoins.variant_of(str(keys.back())).is_empty(),
		"a click with no coin in hand sends a quarter in at a quarter slot", str(keys))


## A save: the cabinet names each slot's unit, each unit its coin.
func _saved(sys: Node, entries: ArcadeCoinEntries) -> void:
	var map := {sys: 1}
	var id := 2
	for i in entries.indices():
		map[entries.unit_at(i)] = id
		id += 1
	var sp := ScenePersistence.new()
	var rec := sp.serialize_node(sys, 1, map)
	var field: Variant = rec.get("coin_entries")
	_ok(field is Dictionary and (field as Dictionary).size() == entries.indices().size() and int((field as Dictionary)["0"]) == 2,
		"the cabinet's save names each slot's unit", str(field))
	var unit_rec := sp.serialize_node(entries.unit_at(0), 2, map)
	_ok(str(unit_rec.get("type", "")) == "arcade_coin_entry" and str(unit_rec.get("coin_kind", "")) == ArcadeCoins.US_QUARTER,
		"a unit's save is its coin", str(unit_rec))
	var back := sp.deserialize_object(unit_rec) as ArcadeCoinEntry
	_ok(back != null and back.coin_kind == ArcadeCoins.US_QUARTER, "and comes back as that coin's unit")
	if back != null:
		back.free()


## A form with one coin door keeps the first door's unit and sets the second, a quarter's in a token cabinet, down in front; back to
## two, the second door gets a fresh one, which is the cabinet's stock and goes with its door the next time.
func _morph(sys: Node, entries: ArcadeCoinEntries) -> Node:
	var model := (sys as RetroSystem).get_model() as RetroSystemModelArcadeCabinet
	var first := entries.unit_at(0)
	var second := entries.unit_at(1)
	model.morph_to(ArcadeCabinetSpecs.variant("daphne"))
	await _wait(4)
	_eq(entries.indices().size(), 1, "the one-door form has one slot")
	_ok(entries.unit_at(0) == first and first.visible, "the first door's unit is on the new door")
	_ok(is_instance_valid(second) and second.visible and not second.is_picked_up() and not second.freeze,
		"the second, with no door to go on, is set down loose")
	var in_front := (sys as Node3D).global_transform.affine_inverse() * second.global_position
	_ok(in_front.z > 0.4, "in front of the cabinet", str(in_front))
	model.morph_to(ArcadeCabinetSpecs.variant("generic"))
	await _wait(4)
	_eq(entries.indices().size(), 2, "two doors again")
	_ok(entries.unit_at(0) == first, "the first unit stayed on its door")
	_ok(entries.unit_at(1) != null and entries.unit_at(1) != second and entries.unit_at(1).coin_kind == ArcadeCoins.TOKEN,
		"the second door gets a fresh unit of the cabinet's currency")
	second.queue_free()
	var stock := entries.unit_at(1)
	model.morph_to(ArcadeCabinetSpecs.variant("daphne"))
	await _wait(4)
	_ok(not is_instance_valid(stock), "a stock unit with no door to go on goes with its door")
	_eq(_loose_units().size(), 0, "and none is left on the floor")
	_ok(entries.unit_at(0) == first, "the first door's unit is still the one put in it")
	model.morph_to(ArcadeCabinetSpecs.variant("generic"))
	await _wait(4)
	_ok(entries.unit_at(1) != null and entries.unit_at(1).coin_kind == ArcadeCoins.TOKEN, "and the door built again gets a fresh one")
	return sys


## A board's rebuild into another model (here the same one) carries the units across, seated.
func _rebuild(sys: Node) -> void:
	var entries := ArcadeCoinEntries.of(sys)
	var units: Array = []
	for i in entries.indices():
		units.append(entries.unit_at(i))
	var made := ScenePersistence.new().rebuild_system(sys as RetroSystem, "arcade_cabinet_generic")
	await _wait(30)
	var now := ArcadeCoinEntries.of(made)
	_ok(now != null and now.indices().size() == units.size(), "the rebuilt cabinet has its slots")
	if now == null:
		return
	var same := true
	for i in now.indices():
		same = same and now.unit_at(i) == units[i]
	_ok(same, "each slot holds the unit it held before the rebuild")
	var count := 0
	for n in get_tree().get_nodes_in_group(ArcadeCoinEntry.GROUP):
		if not (n as Node).is_queued_for_deletion():
			count += 1
	_eq(count, units.size(), "no unit made twice")


## A cabinet with a board in it, everything before it cleared away. "" for no board.
func _cabinet_with(romset: String) -> RetroSystem:
	ScenePersistence.new().clear_scene(self)
	await _wait(10)
	var sys := _spawn(Vector3.ZERO) as RetroSystem
	await _wait(60)
	if romset.is_empty():
		return sys
	(sys.get_model() as RetroSystemModelArcadeCabinet).set_lid_angle_deg(90.0)
	var cart := CART_SCENE.instantiate() as Node3D
	cart.systemid = "arcade"
	cart.rom_path = "/tmp/%s.zip" % romset
	cart.position = Vector3(0, 3, 0)
	cart.freeze = true
	add_child(cart)
	cart.add_to_group("spawned")
	await _wait(6)
	var bay := sys.get_bay()
	var slot := bay.slot if bay != null else sys.get_node("CartridgeSlot") as XRToolsSnapZone
	slot.pick_up_object(cart)
	await _wait(20)
	return sys


## A quarter's unit put in slot `index` in place of the one there, as a player swaps it.
func _put_quarter(entries: ArcadeCoinEntries, index: int) -> ArcadeCoinEntry:
	var old := entries.unit_at(index)
	entries.slot(index).drop_object()
	old.queue_free()
	CoverSlots.seat_new(entries.slot(index), ArcadeCoinEntry.build(ArcadeCoins.US_QUARTER))
	await _wait(4)
	return entries.unit_at(index)


## A two-door cabinet built again as one with a single door (the laserdisc one; a mod's for the game in the bay): the second door's
## stock unit goes with it, and one the player set for another coin is set down in front. It lay loose inside the new cabinet.
func _rebuild_fewer_doors() -> void:
	for swapped in [false, true]:
		var what := "a quarter's in a token cabinet" if swapped else "a stock one"
		var sys := await _cabinet_with("")
		var entries := ArcadeCoinEntries.of(sys)
		var first := entries.unit_at(0)
		var second := entries.unit_at(1)
		if swapped:
			second = await _put_quarter(entries, 1)
		var made := ScenePersistence.new().rebuild_system(sys, "arcade_cabinet_daphne")
		await _wait(30)
		var now := ArcadeCoinEntries.of(made)
		_ok(now != null and now.indices().size() == 1 and now.unit_at(0) == first,
			"rebuilt with one door (the second's unit %s): the first door's unit is on it" % what)
		if not swapped:
			_ok(not is_instance_valid(second), "the second door's stock unit went with its door")
			_eq(_loose_units().size(), 0, "and none is loose in the new cabinet")
		else:
			var there := is_instance_valid(second) and second.visible and not second.is_picked_up() and not second.freeze
			_ok(there, "the unit set for another coin is kept, loose")
			var at := made.global_transform.affine_inverse() * second.global_position if there else Vector3.ZERO
			_ok(at.z > 0.4, "in front of the new cabinet, not inside it", str(at))


## Built again with a four-player board in it, a cabinet stands in its own two doors first and takes the game's four a moment later:
## the third and fourth doors' units wait for them, and are the ones they were.
func _rebuild_more_doors() -> void:
	var sys := await _cabinet_with("tmnt")
	var entries := ArcadeCoinEntries.of(sys)
	await _put_quarter(entries, 3)
	var units: Array = []
	for i in entries.indices():
		units.append(entries.unit_at(i))
	_eq(units.size(), 4, "a four-player board: four doors to carry across")
	var made := ScenePersistence.new().rebuild_system(sys, "arcade_cabinet_generic")
	await _wait(60)
	var now := ArcadeCoinEntries.of(made)
	var same := now != null and now.indices().size() == 4
	if same:
		for i in 4:
			same = same and is_instance_valid(units[i]) and now.unit_at(i) == units[i]
	_ok(same, "rebuilt with the board in it, each of the four doors has the unit it had")
	_eq(_loose_units().size(), 0, "and none is loose")


## A room with `romset`'s board in the cabinet, saved and loaded twice (in memory, by the slot loader's own passes). A load stands the
## cabinet in its own two-door form and its board makes the game's of it after, so a one-door game's second door comes and goes: its
## unit went on the floor, one more a load (reported on Discord). The first door's is a quarter's, put in by hand: it stays.
func _reload(romset: String, doors: int) -> void:
	var sp := ScenePersistence.new()
	var sys := await _cabinet_with(romset)
	var entries := ArcadeCoinEntries.of(sys)
	_eq(entries.indices().size(), doors, "%s: the game's form has %d coin door(s)" % [romset, doors])
	_eq(_loose_units().size(), 0, "%s: the board put in leaves no unit on the floor" % romset)
	await _put_quarter(entries, 0)
	for load_n in [1, 2]:
		var text := JSON.stringify(sp._collect_objects(self))
		sp.clear_scene(self)
		await _wait(10)
		await sp.instantiate_objects_async(self, JSON.parse_string(text) as Array)
		await _wait(60)
		sys = null
		for n in get_tree().get_nodes_in_group("spawned"):
			if n is RetroSystem and not n.is_queued_for_deletion():
				sys = n as RetroSystem
		entries = ArcadeCoinEntries.of(sys)
		var seated := entries.indices().filter(func(i: int) -> bool: return entries.unit_at(i) != null).size() if entries != null else -1
		_eq(seated, doors, "%s, load %d: a unit in each of its doors" % [romset, load_n])
		var loose := _loose_units()
		_ok(loose.is_empty(), "%s, load %d: no unit on the floor" % [romset, load_n], "%d loose" % loose.size())
		_ok(entries != null and entries.unit_at(0) != null and entries.unit_at(0).coin_kind == ArcadeCoins.US_QUARTER,
			"%s, load %d: the first door's is still the quarter's put in it" % [romset, load_n])


## Every unit in no slot.
func _loose_units() -> Array[Node]:
	var out: Array[Node] = []
	for n in get_tree().get_nodes_in_group(ArcadeCoinEntry.GROUP):
		if not n.is_queued_for_deletion() and not (n as XRToolsPickable).is_picked_up():
			out.append(n)
	return out


func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
