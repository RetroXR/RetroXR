## A machine that IS its game (a Game & Watch): its model's row names the game (`"games"`,
## SystemModelRegistry.games_of), and nothing else goes in it.
##
## The game is still a RetroCartridge in the machine's slot, so its saves, the room's save, a shared
## room and the Game tab work as for any console. It is only sealed in: not seen, not taken out, and
## not listed as a thing in the room. It comes with a machine spawned from its game's tile
## (SpawnMenuController), and one with no game in it (spawned from the Systems page, or saved before
## its model named a game) looks for its own in the library, as it enters the room and again when it
## is switched on.
##
## In a shared room the host puts the game in, and the others get it as they get any cartridge.
class_name OwnGame
extends RefCounted

const CART_SCENE := "res://Scenes/Objects/media/cartridge.tscn"
## On a sealed game: it is part of its machine.
const SEALED := &"own_game_sealed"
## On a machine: the ROM it was spawned for, tried before the library.
const WANTED := &"own_game_rom"


## Whether this machine is one game's.
static func applies(sys: RetroSystem) -> bool:
	return not SystemModelRegistry.games_of(sys.model_id).is_empty()


static func is_sealed(node: Node) -> bool:
	return node != null and node.has_meta(SEALED)


## Whether `media` is this machine's own game.
static func fits(sys: RetroSystem, media: Node) -> bool:
	var cart := media as RetroCartridge
	if cart == null:
		return false
	var sid := SystemIds.canonical(cart.systemid)
	return (sid.is_empty() or sid == sys.systemid) and SystemModelRegistry.is_game_of(sys.model_id, cart.rom_path)


## The ROM a machine would run: the one it was spawned for, else the first of its own in the library. "" for none.
static func find_rom(sys: RetroSystem) -> String:
	var wanted := str(sys.get_meta(WANTED, ""))
	if not wanted.is_empty() and FileAccess.file_exists(wanted):
		return wanted
	for rom: Dictionary in RomLibrary.scan_roms(sys.systemid, CoreInfoDatabase.extensions_for_systemid(sys.systemid)):
		if SystemModelRegistry.is_game_of(sys.model_id, str(rom["path"])):
			return str(rom["path"])
	return ""


## Put its own game in a machine that has none. True when it has one now. Only for a machine in the room: the
## menu's picture of one stays as it is.
static func fill(sys: RetroSystem) -> bool:
	if not is_instance_valid(sys) or not applies(sys):
		return false
	if sys.get_snapped_cartridge() != null:
		return true
	if not sys.is_inside_tree() or not sys.is_in_group("spawned") or sys.is_queued_for_deletion() \
			or NetworkManager.is_client():
		return false
	var rom := find_rom(sys)
	if rom.is_empty():
		print("[OwnGame] %s: no game file for %s" % [sys.name, sys.model_id])
		return false
	var cart := (load(CART_SCENE) as PackedScene).instantiate() as RetroCartridge
	cart.rom_path = rom
	cart.systemid = sys.systemid
	cart.game_label = rom.get_file().get_basename()
	cart.visible = false
	sys.get_tree().current_scene.add_child(cart)
	cart.add_to_group("spawned")
	cart.global_transform = sys.global_transform
	NetworkManager.on_local_spawn(cart)
	sys.restore_cartridge(cart)
	print("[OwnGame] %s: %s is in it" % [sys.name, rom.get_file()])
	return true


## The game has gone into its machine: hide it and put it out of reach. The slot is asked first by a hand near it, and lets
## go of what it holds before the thing itself can refuse (XRToolsFunctionPickup), so the slot is what must not be reached.
static func seal(cart: Node3D, slot: XRToolsSnapZone) -> void:
	cart.set_meta(SEALED, true)
	cart.visible = false
	slot.reach_gate = func(_hand: Vector3) -> bool: return false
	_reach(cart, false)


## It has left it (the machine deleted, a peer's removal): an ordinary cartridge again.
static func unseal(cart: Node3D, slot: XRToolsSnapZone) -> void:
	if not is_sealed(cart):
		return
	if is_instance_valid(slot):
		slot.reach_gate = Callable()
	cart.remove_meta(SEALED)
	cart.visible = true
	_reach(cart, true)


static func _reach(cart: Node3D, on: bool) -> void:
	if "enabled" in cart:
		cart.set("enabled", on)
	var pointer := cart.get_node_or_null("PointerArea") as CollisionObject3D
	if pointer == null:
		return
	if not on:
		pointer.set_meta(&"layer_was", pointer.collision_layer)
		pointer.collision_layer = 0
	elif pointer.has_meta(&"layer_was"):
		pointer.collision_layer = int(pointer.get_meta(&"layer_was"))
		pointer.remove_meta(&"layer_was")
