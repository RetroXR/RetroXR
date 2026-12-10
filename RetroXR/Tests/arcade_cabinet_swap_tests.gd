extends "res://Tests/test_suite.gd"
## The Morphing Arcade Cabinet becoming the cabinet a mod built for the game in its bay, and back
## (SystemModelRegistry.cabinet_for_romset, RetroSystemModelArcadeCabinet._swap_target,
## ScenePersistence.rebuild_system). A test row stands in for a mod's cabinet: the Morphing Cabinet's own scene
## under another id, claiming one made-up romset and a real parent set.

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const OWNER := "test.cabswap"
const CAB := "test.cabswap:cabinet"
const CLAIMED := "/tmp/cabswapgame.zip"
const OTHER := "/tmp/cabswapother.zip"

var _spawned: Array[Node] = []


func _ready() -> void:
	suite_tag = "cabswap"
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[cabswap] TIMED OUT")
		get_tree().quit(1))
	var row := (SystemModelRegistry.row_for(SystemModelRegistry.MORPHING_CABINET)).duplicate(true)
	row.erase("id")
	row["label"] = "Swap test cabinet"
	row["romsets"] = ["cabswapgame", "tmnt"]
	row["except_romsets"] = ["tmnt2pj", "TMHT2P"]
	var err := SystemModelRegistry.register_mod_row(CAB, row, OWNER)
	_ok(err.is_empty(), "the test cabinet's row registers", err)
	_rules()
	await _morph_and_back()
	await _spawned_as_itself()
	SystemModelRegistry.drop_mod(OWNER)
	_finish()


func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _rules() -> void:
	_eq(SystemModelRegistry.cabinet_for_romset("cabswapgame"), CAB, "a claimed romset names its cabinet")
	_eq(SystemModelRegistry.cabinet_for_romset("/roms/arcade/CabSwapGame.zip"), CAB, "a ROM path's set, any case")
	_eq(SystemModelRegistry.cabinet_for_romset("tmntua"), CAB, "a clone is claimed through its parent set")
	_eq(SystemModelRegistry.cabinet_for_romset("sf2"), "", "an unclaimed romset names none")
	var bad := SystemModelRegistry.validate_row("x:y", {"platform": "arcade", "scene": "res://Scenes/Objects/system.tscn", "romsets": "tmnt"})
	_ok(not bad.is_empty(), "romsets that are not an array are refused", bad)
	# a clone the row leaves out: not claimed through its parent, and another row naming it takes it
	_eq(SystemModelRegistry.cabinet_for_romset("tmnt2pj"), "", "a clone in except_romsets is not claimed through its parent")
	_eq(SystemModelRegistry.cabinet_for_romset("tmht2p.zip"), "", "except_romsets matches any case")
	var other := (SystemModelRegistry.row_for(SystemModelRegistry.MORPHING_CABINET)).duplicate(true)
	other.erase("id")
	other["label"] = "Swap test candy cabinet"
	other["romsets"] = ["tmnt2pj"]
	var err := SystemModelRegistry.register_mod_row(CAB + "_candy", other, OWNER)
	_ok(err.is_empty(), "a second row claiming the clone registers", err)
	_eq(SystemModelRegistry.cabinet_for_romset("tmnt2pj"), CAB + "_candy", "the left-out clone falls to the row that names it")
	_eq(SystemModelRegistry.cabinet_for_romset("tmntua"), CAB, "the parent's other clones stay claimed")
	bad = SystemModelRegistry.validate_row("x:y", {"platform": "arcade", "scene": "res://Scenes/Objects/system.tscn", "except_romsets": "tmnt2pj"})
	_ok(not bad.is_empty(), "except_romsets that are not an array are refused", bad)


func _cabinet(model_id: String) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.model_id = model_id
	sys.systemid = "arcade"
	sys.position = Vector3(_spawned.size() * 3.0, 0, 0)
	sys.freeze = true
	add_child(sys)
	sys.add_to_group("spawned")
	_spawned.append(sys)
	await _wait(6)
	return sys


func _board(rom: String) -> RetroCartridge:
	var cart := CART_SCENE.instantiate() as RetroCartridge
	cart.systemid = "arcade"
	cart.rom_path = rom
	cart.position = Vector3(0, 3, 0)
	cart.freeze = true
	add_child(cart)
	cart.add_to_group("spawned")
	_spawned.append(cart)
	await _wait(8)
	return cart


func _slot_of(sys: RetroSystem) -> XRToolsSnapZone:
	var bay := sys.get_bay()
	return bay.slot if bay != null else sys.get_node("CartridgeSlot") as XRToolsSnapZone


func _seat(sys: RetroSystem, cart: RetroCartridge) -> void:
	(sys.get_model() as RetroSystemModelArcadeCabinet).set_lid_angle_deg(90.0)
	_slot_of(sys).pick_up_object(cart)
	await _wait(10)


## The cabinet in the room now (the one standing where `near` stood), or null.
func _machine() -> RetroSystem:
	for n in get_tree().get_nodes_in_group("spawned"):
		if n is RetroSystem and is_instance_valid(n) and not n.is_queued_for_deletion():
			return n as RetroSystem
	return null


func _holds(sys: RetroSystem, cart: RetroCartridge) -> bool:
	return sys != null and is_instance_valid(cart) and _slot_of(sys).picked_up_object == cart


func _morph_and_back() -> void:
	var sys := await _cabinet(SystemModelRegistry.MORPHING_CABINET)
	var at := sys.global_position
	var cart := await _board(CLAIMED)
	await _seat(sys, cart)
	await _wait_until(func() -> bool: return not is_instance_valid(sys), 3.0)
	_ok(not is_instance_valid(sys), "the Morphing Cabinet is gone once the claimed board is in")
	var made := _machine()
	_ok(made != null and made.model_id == CAB, "it became the cabinet built for the game",
		str(made.model_id) if made != null else "none")
	if made == null:
		return
	_spawned.append(made)
	_eq(made.morph_origin, SystemModelRegistry.MORPHING_CABINET, "it remembers it was the Morphing Cabinet")
	# Across the floor: the test's cabinet was frozen in the air, and the new one is not (a room has a floor).
	_ok(Vector2(made.global_position.x - at.x, made.global_position.z - at.z).length() < 0.001,
		"it stands where the Morphing Cabinet stood", "%s vs %s" % [made.global_position, at])
	var boxes := made.find_children("*", "ArcadeCashBox", true, false)
	var trays := 0
	for b in boxes:
		var zone: Variant = b.get("_cash_zone")
		if zone is XRToolsSnapZone and is_instance_valid((zone as XRToolsSnapZone).picked_up_object) 				and not (zone as XRToolsSnapZone).picked_up_object.is_queued_for_deletion():
			trays += 1
	_ok(not boxes.is_empty() and trays == boxes.size(), "every cash vault in the new cabinet holds a live tray",
		"%d vaults, %d trays" % [boxes.size(), trays])
	_ok(_holds(made, cart), "the board is in the new cabinet's bay")
	var entry := ScenePersistence.new().serialize_node(made, 1, {made: 1, cart: 2})
	_eq(str(entry.get("morph_origin", "")), SystemModelRegistry.MORPHING_CABINET, "the origin is saved")
	var bays := get_tree().get_nodes_in_group(ArcadeBayUnit.GROUP).size()
	_ok(bays <= 1, "no bay unit is left behind", "%d bay units" % bays)
	# The game no cabinet claims: back to the Morphing Cabinet.
	_slot_of(made).drop_object()
	await _wait(6)
	var other := await _board(OTHER)
	await _seat(made, other)
	await _wait_until(func() -> bool: return not is_instance_valid(made), 3.0)
	var back := _machine()
	_ok(back != null and str(SystemModelRegistry.resolve(back.model_id, "arcade").get("id")) == SystemModelRegistry.MORPHING_CABINET,
		"another game turns it back into the Morphing Cabinet", str(back.model_id) if back != null else "none")
	if back == null:
		return
	_spawned.append(back)
	_eq(back.morph_origin, "", "back as itself, it has no origin")
	_ok(_holds(back, other), "the other board is in the Morphing Cabinet's bay")
	await _clear()


func _spawned_as_itself() -> void:
	var sys := await _cabinet(CAB)
	var cart := await _board(OTHER)
	await _seat(sys, cart)
	await _wait(20)
	_ok(is_instance_valid(sys) and sys.model_id == CAB, "a cabinet spawned as itself keeps its form for any game")
	await _clear()


func _clear() -> void:
	for n in _spawned:
		if is_instance_valid(n):
			n.queue_free()
	for bay in get_tree().get_nodes_in_group(ArcadeBayUnit.GROUP):
		bay.queue_free()
	_spawned.clear()
	await _wait(6)
