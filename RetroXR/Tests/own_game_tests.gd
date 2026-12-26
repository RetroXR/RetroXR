## OwnGame self-tests -- a machine that is its one game (a Game & Watch), headless.
##
##     "$godot" --headless --path RetroXR res://Tests/own_game_tests.tscn
##
## Exits 0 when everything passes, 1 otherwise.
##
## Two test machines of one platform, each naming its game on its model row. No core and no real ROM: a game is an
## empty file under a name nobody's library has, made for the run and deleted after it.
##
##   names/    how a file's name is matched to a row's
##   card/     the Systems page keeps the Primitive System and its pad for the games with no machine
##   spawn/    the game's tile gives the machine with the game sealed in it; another game stays a cartridge
##   library/  a machine spawned by itself finds its game, and one whose game is not here says so and stays off
##   refuse/   no other game goes in, and the right one does
##   save/     a room gives back the machine with its one game; an old room's empty unit is filled, and another
##             game's card is left beside it
##   trash/    the game goes with its machine, and never by itself
extends "res://Tests/test_suite.gd"

const OWNER := "test.owngame"
const ONE := "test.owngame:one"
const TWO := "test.owngame:two"
const SYS := "gameandwatch"
const GAME_ONE := "RetroXR Self-Test One Jr. (Nobody, Panorama Screen)"
const GAME_TWO := "RetroXR Self-Test One Jr. (Nobody, Table Top)"
const GAME_OTHER := "RetroXR Self-Test Other (Nobody)"
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const MENU_SCRIPT := "res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"

var _dir := ""
var _made_dir := false
var _menu: Node3D = null


func _ready() -> void:
	suite_tag = "owngame"
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[owngame] TIMEOUT")
		_clean_files()
		get_tree().quit(1))
	_dir = RomLibrary.rom_dir_for_system(SYS)
	_made_dir = not DirAccess.dir_exists_absolute(_dir)
	DirAccess.make_dir_recursive_absolute(_dir)
	_file(GAME_ONE)
	_file(GAME_OTHER)
	for row: Array in [[ONE, GAME_ONE], [TWO, GAME_TWO]]:
		var err := SystemModelRegistry.register_mod_row(row[0], {"platform": SYS, "label": str(row[0]), "handheld": true,
			"scene": "res://Scenes/Objects/system_models/game_boy_primitive.tscn", "games": [row[1]],
			"requires": ["res://Scenes/Objects/system_models/game_boy_primitive.tscn"]}, OWNER)
		_eq(err, "", "names/%s registers" % row[0])
	_menu = Node3D.new()
	add_child(_menu)
	_menu.set_script(load(MENU_SCRIPT))
	for off: String in ["set_process", "set_physics_process", "set_process_input", "set_process_unhandled_input"]:
		_menu.call(off, false)
	_test_names()
	_test_card()
	await _test_spawn()
	await _test_library()
	await _test_refuse()
	await _test_save()
	await _test_trash()
	SystemModelRegistry.drop_mod(OWNER)
	_clean_files()
	_finish()


func _path(game: String) -> String:
	return _dir.path_join(game + ".mgw")


func _file(game: String) -> void:
	FileAccess.open(_path(game), FileAccess.WRITE).store_string("x")


func _clean_files() -> void:
	for game: String in [GAME_ONE, GAME_TWO, GAME_OTHER]:
		if FileAccess.file_exists(_path(game)):
			DirAccess.remove_absolute(_path(game))
	if _made_dir:
		DirAccess.remove_absolute(_dir)     # only when empty


func _frames(n := 12) -> void:
	for i in n:
		await get_tree().physics_frame


func _all(kind: Variant) -> Array:
	return get_tree().get_nodes_in_group("spawned").filter(func(n: Node) -> bool:
		return is_instance_of(n, kind) and not n.is_queued_for_deletion())


func _clear() -> void:
	for n in get_tree().get_nodes_in_group("spawned"):
		n.queue_free()
	await _frames(4)


func _unit(model_id: String) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = SYS
	sys.model_id = model_id
	sys.freeze = true
	add_child(sys)
	sys.add_to_group("spawned")
	await _frames()
	return sys


func _cart(game: String) -> RetroCartridge:
	var cart := (load(OwnGame.CART_SCENE) as PackedScene).instantiate() as RetroCartridge
	cart.rom_path = _path(game)
	cart.systemid = SYS
	cart.freeze = true
	add_child(cart)
	cart.add_to_group("spawned")
	return cart


## The machine holds `game`, sealed: hidden, out of reach, one of it.
func _holds(sys: RetroSystem, game: String, what: String) -> void:
	var cart := sys.get_snapped_cartridge() as RetroCartridge if is_instance_valid(sys) else null
	_ok(cart != null and cart.rom_path == _path(game) and sys.rom_path == _path(game), what + "its game is in it",
		str(cart.rom_path) if cart != null else "empty")
	if cart == null:
		return
	_ok(OwnGame.is_sealed(cart) and not cart.is_visible_in_tree(), what + "the game is not seen")
	_ok(not cart.enabled and (cart.get_node("PointerArea") as CollisionObject3D).collision_layer == 0,
		what + "nor reached by a hand or a pointer")
	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	_ok(slot.reaches(slot.global_position) < 0.0, what + "nor let go of by its slot for a hand on it")


func _test_names() -> void:
	_eq(SystemModelRegistry.machine_for_game(SYS, _path(GAME_ONE)), ONE, "names/a game finds its machine")
	_eq(SystemModelRegistry.machine_for_game(SYS, _path(GAME_TWO)), TWO, "names/its namesake finds the other")
	_eq(SystemModelRegistry.machine_for_game("gw", "/x/" + GAME_ONE + ".mgw") if SystemIds.canonical("gw") == SYS else ONE, ONE,
		"names/under the system's other name")
	_eq(SystemModelRegistry.machine_for_game(SYS, "/x/retroxr self test ONE jr (nobody panorama screen).zip"), ONE,
		"names/case, punctuation and the extension do not count")
	_eq(SystemModelRegistry.machine_for_game(SYS, _path(GAME_OTHER)), "", "names/another game has none")
	_eq(SystemModelRegistry.machine_for_game("gb", _path(GAME_ONE)), "", "names/nor has the name on another system")
	_eq(SystemModelRegistry.machine_for_game(SYS, ""), "", "names/nor has no file at all")
	for bad: Variant in ["x", [""], ["()"], [3]]:
		_ok(not SystemModelRegistry.validate_row("t.x:y", {"platform": SYS, "games": bad,
			"scene": "res://Scenes/Objects/system_models/game_boy_primitive.tscn"}).is_empty(), "names/refused: %s" % str(bad))


func _test_card() -> void:
	var items := SpawnCatalog.items_for(SYS)
	var ids := items.map(func(i: Dictionary) -> String: return str(i.get("model_id", "")))
	_ok(ids.has(SystemModelRegistry.PLACEHOLDER_ID), "card/the Primitive System is offered for the other games", str(ids))
	_ok(not ids.has(ONE) and not ids.has(TWO), "card/the machines that are a game are not: their games are where they come from")
	_ok(items.all(func(i: Dictionary) -> bool: return not i.has("default")), "card/none of them is a default")


func _test_spawn() -> void:
	await _menu.call("_on_spawn_cartridge_requested", _path(GAME_ONE), GAME_ONE, SYS)
	await _frames()
	var units := _all(RetroSystem)
	_eq(units.size(), 1, "spawn/the game gives one machine")
	if units.size() == 1:
		_eq((units[0] as RetroSystem).model_id, ONE, "spawn/its own")
		_holds(units[0], GAME_ONE, "spawn/")
	_eq(_all(RetroCartridge).size(), 1, "spawn/and no cartridge but the one sealed in")
	await _clear()
	await _menu.call("_on_spawn_cartridge_requested", _path(GAME_OTHER), GAME_OTHER, SYS)
	await _frames()
	_eq([_all(RetroSystem).size(), _all(RetroCartridge).size()], [0, 1], "spawn/a game with no machine is a cartridge")
	_ok(_all(RetroCartridge).all(func(c: RetroCartridge) -> bool: return c.visible and not OwnGame.is_sealed(c)),
		"spawn/an ordinary one")
	await _clear()


func _test_library() -> void:
	_holds(await _unit(ONE), GAME_ONE, "library/spawned by itself, ")
	await _clear()
	var empty := await _unit(TWO)
	_ok(empty.get_snapped_cartridge() == null, "library/with no file for its game it is empty")
	empty.power_on()
	_ok(not empty.is_powered_on, "library/and does not switch on")
	_file(GAME_TWO)
	_ok(OwnGame.fill(empty), "library/once the file is here it is found")
	_holds(empty, GAME_TWO, "library/and then ")
	await _frames()
	await _clear()
	DirAccess.remove_absolute(_path(GAME_TWO))
	var picture := SYSTEM_SCENE.instantiate() as RetroSystem
	picture.systemid = SYS
	picture.model_id = ONE
	add_child(picture)
	await _frames()
	_ok(picture.get_snapped_cartridge() == null and _all(RetroCartridge).is_empty(), "library/a machine built for a picture gets none")
	picture.queue_free()
	await _frames(2)


func _test_refuse() -> void:
	var sys := await _unit(TWO)
	var other := _cart(GAME_OTHER)
	var namesake := _cart(GAME_ONE)
	var own := _cart(GAME_TWO)
	_ok(not sys.accepts_media(other), "refuse/another game")
	_ok(not sys.accepts_media(namesake), "refuse/the other machine's of the same name")
	_ok(sys.accepts_media(own), "refuse/not its own")
	var box := await _unit(SystemModelRegistry.PLACEHOLDER_ID)
	_ok(box.accepts_media(other), "refuse/nor the Primitive System the others")
	await _clear()


func _test_save() -> void:
	var sp := ScenePersistence.new("own_game_selftest")
	var sys := await _unit(ONE)
	var kept := (sys.get_snapped_cartridge() as RetroCartridge).save_id
	var id := sp.create_new_slot(self, "Own Game")
	await _clear()
	_ok(await sp.load_slot_async(self, id), "save/the room loads")
	await _frames()
	_eq([_all(RetroSystem).size(), _all(RetroCartridge).size()], [1, 1], "save/one machine and one game come back")
	if _all(RetroSystem).size() == 1:
		_holds(_all(RetroSystem)[0], GAME_ONE, "save/")
	_ok(_all(RetroCartridge).all(func(c: RetroCartridge) -> bool: return c.save_id == kept), "save/with the game's own saves")
	await _clear()
	sp.delete_slot(id)

	# Rooms from before the model named its game: a unit with nothing in it, and one with another game's card in it.
	var unit := {"type": "system", "id": 0, "systemid": SYS, "model_id": ONE, "position": [0, 1, 0], "rotation": [0, 0, 0], "cartridge": null}
	var other := {"type": "cartridge", "id": 1, "cart_systemid": SYS, "rom_path": _path(GAME_OTHER), "position": [0, 1, 0], "rotation": [0, 0, 0]}
	await sp.instantiate_objects_async(self, [unit.duplicate()])
	await _frames()
	_eq(_all(RetroSystem).size(), 1, "save/an old room's empty unit loads")
	_holds(_all(RetroSystem)[0], GAME_ONE, "save/filled: ")
	await _clear()
	unit["cartridge"] = 1
	await sp.instantiate_objects_async(self, [unit, other])
	await _frames()
	_holds(_all(RetroSystem)[0], GAME_ONE, "save/another game's card in it: ")
	var loose := _all(RetroCartridge).filter(func(c: RetroCartridge) -> bool: return c.rom_path == _path(GAME_OTHER))
	_ok(loose.size() == 1 and (loose[0] as RetroCartridge).visible and (loose[0] as RetroCartridge).enabled, "save/that card is kept, loose beside it")
	await _clear()


func _test_trash() -> void:
	var sys := await _unit(ONE)
	_ok(not Trash.can_delete(sys.get_snapped_cartridge()), "trash/the game is not deleted by itself")
	_ok(Trash.can_delete(sys), "trash/its machine is")
	Trash.delete_with_dependents(sys)
	await _wait_until(func() -> bool: return _all(RetroSystem).is_empty() and _all(RetroCartridge).is_empty())
	_eq([_all(RetroSystem).size(), _all(RetroCartridge).size()], [0, 0], "trash/and the game goes with it")
