class_name CabinetAssembly
extends RefCounted
## Simple mode (AppPrefs.arcade_simple): an arcade game spawned in its cabinet, finished. The cabinet is the
## one built for the game, or the Morphing cabinet already in the game's form, never a Morphing cabinet that
## turns into it in front of the player; a NAOMI game's is the candy cabinet the player picked
## (AppPrefs.naomi_simple_cabinet). The board, and for a GD-ROM game the DIMM board, key chip, drive, disc and the
## drive's two cables, are seated and joined; the cabinet is left switched off and unplugged, for the player to plug
## in and switch on (the owner, 2026-12-08).
##
## Everything it puts in is an ordinary thing in the room ("spawned"), so a save keeps it as it keeps a cabinet
## put together by hand. Nothing of the cabinet is seen until it is finished: the cabinet and what the assembly and
## the cabinet's own seeding add to the room are hidden meanwhile.

const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const DISC_SCENE := "res://Scenes/Objects/media/disc.tscn"
const DIMM_SCENE := "res://Scenes/Objects/peripherals/naomi_dimm_board.tscn"
const DRIVE_SCENE := "res://Scenes/Objects/peripherals/naomi_gd_drive.tscn"
const KEY_SCENE := "res://Scenes/Objects/peripherals/naomi_key.tscn"
## Frames to wait at most for the cabinet's own seeding (its bay, the NAOMI's cords) and for the game to be read.
const SEED_FRAMES := 90
const READ_FRAMES := 120
## The NAOMI's cords are seeded a frame or two after its bay (NaomiHookup.seed_cords, deferred).
const CORD_FRAMES := 30


## Does simple mode apply to this system's games? Every system a cabinet's bay takes (arcade, NAOMI, NAOMI 2,
## Atomiswave, Neo Geo MVS, Daphne, DICE).
static func applies(systemid: String) -> bool:
	return ArcadeProfiles.is_cabinet_system(systemid)


## The candy cabinets a NAOMI game can be put in: [[label, model id], …], the rows that serve the NAOMI (none is
## the Morphing cabinet, which serves `arcade` only).
static func naomi_cabinets() -> Array:
	var out: Array = []
	for row: Dictionary in SystemModelRegistry.rows_for("naomi"):
		var id := str(row.get("id", ""))
		if id.is_empty() or id == SystemModelRegistry.MORPHING_CABINET:
			continue
		out.append([str(row.get("label", id)), id])
	return out


## The model the game spawns in: the cabinet a mod built for it; else for a NAOMI game the candy cabinet picked (the
## first installed one when that is gone); else the system's own cabinet (the Neo Geo MVS, the laserdisc and DICE
## cabinets); else the Morphing cabinet, which takes a bay of any kind (an arcade game, an Atomiswave one).
static func cabinet_for(systemid: String, rom_path: String) -> String:
	var claimant := SystemModelRegistry.cabinet_for_romset(board_of(systemid, rom_path))
	if not claimant.is_empty() and SystemModelRegistry.is_available(claimant):
		return claimant
	var sid := SystemIds.canonical(systemid)
	if NaomiGdRom.NAOMI_SYSTEMS.has(sid):
		var ids := naomi_cabinets().map(func(r: Array) -> String: return str(r[1]))
		if ids.has(AppPrefs.naomi_simple_cabinet):
			return AppPrefs.naomi_simple_cabinet
		if not ids.is_empty():
			return str(ids[0])
	elif sid != "arcade":
		# Every row that serves the system and only it (a cabinet shared with `arcade` is a cabinet for arcade games).
		for row: Dictionary in SystemModelRegistry.rows_for(sid):
			var field: Variant = row.get("platform", "")
			var id := str(row.get("id", ""))
			if not id.is_empty() and id != SystemModelRegistry.PLACEHOLDER_ID and not (field is Array and (field as Array).size() > 1):
				return id
	return SystemModelRegistry.MORPHING_CABINET


## A game tile's thing in simple mode: the cabinet the game will spawn as ("cabinetgame:<systemid>:<model id>|<rom>").
## The model id is in it, so the tile's picture follows the NAOMI cabinet picked, and a mod's cabinet keys it by its
## mod (MenuThumbBaker.could_touch reads the token's ":" parts).
const PICTURE := "cabinetgame:"


static func picture_token(systemid: String, rom_path: String) -> String:
	return "%s%s:%s|%s" % [PICTURE, systemid, cabinet_for(systemid, rom_path), rom_path]


## {systemid, model_id, rom_path} out of a picture token; {} for any other token.
static func parse_picture(token: String) -> Dictionary:
	if not token.begins_with(PICTURE) or not "|" in token:
		return {}
	var head := token.substr(PICTURE.length()).get_slice("|", 0)
	var colon := head.find(":")
	if colon < 0:
		return {}
	return {"systemid": head.substr(0, colon), "model_id": head.substr(colon + 1),
		"rom_path": token.substr(token.find("|") + 1)}


## The cabinet a picture token names, built for its picture: not placed, nothing seated, nothing wired; the Morphing
## cabinet (and any other that follows its game) dressed as it will stand for the game, its form, art and panels, as
## it enters the tree. A cabinet built for the game stands as itself. Null for a token that is not one.
static func build_picture(system_scene: PackedScene, token: String) -> RetroSystem:
	var want := parse_picture(token)
	if want.is_empty():
		return null
	var model_id := str(want["model_id"])
	for path: String in SystemModelRegistry.resolve(model_id, str(want["systemid"])).get("requires", []):
		await ModelWarmer.acquire(path)
	var sys := system_scene.instantiate() as RetroSystem
	sys.model_id = model_id
	var serves := SystemModelRegistry._serves(SystemModelRegistry.row_for(model_id), SystemIds.canonical(str(want["systemid"])))
	sys.systemid = str(want["systemid"]) if serves else SystemModelRegistry.platform_of(model_id)
	var claimed := not SystemModelRegistry.cabinet_for_romset(board_of(str(want["systemid"]), str(want["rom_path"]))).is_empty() \
		and model_id != SystemModelRegistry.MORPHING_CABINET
	if not claimed:
		sys.ready.connect(func() -> void:
			var model := sys.get_model() as RetroSystemModelArcadeCabinet
			if model != null:
				model.dress_for(str(want["systemid"]), str(want["rom_path"])), CONNECT_ONE_SHOT)
	return sys


## The board's file: the row's own, or for an arcade CHD the zip it goes with.
static func board_of(systemid: String, rom_path: String) -> String:
	if ArcadeDiscs.applies(systemid) and ArcadeDiscs.is_disc_path(rom_path):
		var board := ArcadeDiscs.board_for(rom_path)
		return board if not board.is_empty() else rom_path
	return rom_path


## The bay kind whose boards are this system's own (jamma for arcade, naomi for NAOMI…).
static func bay_kind_for(systemid: String) -> String:
	var sid := SystemIds.canonical(systemid)
	var kinds := ArcadeProfiles.bay_kinds()
	for kind: String in kinds:
		var systems: Array = (kinds[kind] as Dictionary).get("systems", [])
		if not systems.is_empty() and str(systems[0]) == sid:
			return kind
	for kind: String in kinds:
		if ArcadeProfiles.bay_accepts(kind, sid):
			return kind
	return ArcadeProfiles.BAY_JAMMA


## A new machine for the game, not yet in the room: `cabinet_for`'s model; one built for the game remembers the
## Morphing cabinet it would have started as, as one that turned into it does (ScenePersistence.rebuild_system), so
## pulling the board turns it back.
static func make_cabinet(system_scene: PackedScene, systemid: String, rom_path: String) -> RetroSystem:
	var model_id := cabinet_for(systemid, rom_path)
	var sys := system_scene.instantiate() as RetroSystem
	sys.model_id = model_id
	# The machine is the game's system where the model serves it; the Morphing cabinet starts as an arcade machine and
	# becomes the system of the bay put in it (RetroSystem.link_bay).
	var serves := SystemModelRegistry._serves(SystemModelRegistry.row_for(model_id), SystemIds.canonical(systemid))
	sys.systemid = systemid if serves else SystemModelRegistry.platform_of(model_id)
	if model_id != SystemModelRegistry.MORPHING_CABINET \
			and not SystemModelRegistry.cabinet_for_romset(board_of(systemid, rom_path)).is_empty():
		sys.morph_origin = SystemModelRegistry.MORPHING_CABINET
	return sys


## Load what the assembly will make, off the main thread, before the cabinet is placed: a GD-ROM game's DIMM board,
## drive, key and leads are scenes with models of their own, and loaded where they are made they held a NAOMI cabinet
## back for ten seconds (the probe, 2026-12-08).
static func warm(systemid: String, rom_path: String) -> void:
	var paths: Array[String] = []
	if NaomiGdRom.is_gd_game(systemid, rom_path):
		paths.append_array([DIMM_SCENE, DRIVE_SCENE, KEY_SCENE, DISC_SCENE])
		for kind: String in ["gd_cable", "naomi_power_cable"]:
			var lead := str(ScenePersistence.LEAD_SCENES.get(kind, ""))
			if not lead.is_empty():
				paths.append(lead)
	else:
		var body := RetroCartridge.body_model_for(systemid, board_of(systemid, rom_path), "", &"")
		if not body.is_empty() and ResourceLoader.exists(body):
			paths.append(body)
		if ArcadeDiscs.applies(systemid) and ArcadeDiscs.needs_disc(board_of(systemid, rom_path)):
			paths.append(DISC_SCENE)
	for path in paths:
		await ModelWarmer.acquire(path)


## Put the game into `sys` (in the room, as the menu placed it) and everything it needs, hidden until done. Returns
## what is still missing, in words ([] when the cabinet holds the game, ready to switch on).
static func assemble(sys: RetroSystem, systemid: String, rom_path: String) -> Array:
	var tree := sys.get_tree()
	var home: Node = tree.current_scene if tree.current_scene != null else sys.get_parent()
	var veil := _Veil.new(sys, home)
	var was_frozen := sys.freeze
	sys.freeze = true
	var missing: Array = []
	var model := sys.get_model() as RetroSystemModelArcadeCabinet
	# The cabinet's own seeding: its bay in the mount, and a NAOMI's cords.
	var mount := sys.find_child("BayMountZone", true, false) as XRToolsSnapZone
	if mount != null:
		for i in SEED_FRAMES:
			if sys.get_bay() != null:
				break
			await veil.frame()
		var kind := bay_kind_for(systemid)
		var bay := sys.get_bay()
		if bay != null and not ArcadeProfiles.bay_accepts(bay.bay_kind, systemid):
			bay = await _swap_bay(sys, mount, kind, home, veil)
		if bay == null:
			missing.append("a %s bay in the cabinet" % str(ArcadeProfiles.bay_kinds().get(kind, {}).get("label", kind)))
		elif ArcadeProfiles.is_naomi_bay(bay.bay_kind) and model != null and NaomiHookup.wired(model):
			# Until every cord the cabinet seeds is in (NaomiHookup.seed_cords, deferred), asked of the ports themselves.
			for i in CORD_FRAMES:
				await veil.frame()
				if i >= 2 and (NaomiHookup.state(model, bay).get("missing", []) as Array).is_empty():
					break
	else:
		for i in 4:
			await veil.frame()
	if missing.is_empty():
		if NaomiGdRom.is_gd_game(systemid, rom_path):
			missing = await _seat_gd_rom(sys, model, systemid, rom_path, home, veil)
		else:
			missing = await _seat_board(sys, systemid, rom_path, home, veil)
	# Read, and for the Morphing cabinet in the game's form, before it is shown.
	var want := board_of(systemid, rom_path)
	for i in READ_FRAMES:
		if not is_instance_valid(sys):
			return ["the cabinet"]
		if sys.rom_path == want and _form_settled(model):
			break
		await veil.frame()
	if is_instance_valid(sys) and sys.rom_path != want and missing.is_empty():
		missing.append("the game read by the board (%s)" % (str(sys.call("_media_chain_gap")) if sys.has_method("_media_chain_gap") else "?"))
	if is_instance_valid(sys):
		sys.freeze = was_frozen
	veil.lift()
	if missing.is_empty():
		print("[SimpleSpawn] %s is in its cabinet (%s), ready to plug in" % [rom_path.get_file(), sys.model_id])
	else:
		push_warning("[SimpleSpawn] %s: the cabinet still needs %s" % [rom_path.get_file(), ", ".join(PackedStringArray(missing))])
	return missing


## The Morphing cabinet has built the form it asked for (none waiting); any other cabinet keeps its own.
static func _form_settled(model: RetroSystemModelArcadeCabinet) -> bool:
	if model == null or not is_instance_valid(model):
		return true
	return model._wanted_form == null and model._pending_form == null


## The seeded bay is another system's (a NAOMI game in the Morphing cabinet): this system's in its place.
static func _swap_bay(sys: RetroSystem, mount: XRToolsSnapZone, kind: String, home: Node, veil: _Veil) -> ArcadeBayUnit:
	var packed := ArcadeBayUnit.scene_for(kind)
	if packed == null:
		return null
	var old := mount.picked_up_object as Node3D
	mount.drop_object()
	if old != null:
		old.queue_free()
	await veil.frame()
	var unit := packed.instantiate() as ArcadeBayUnit
	home.add_child(unit)
	unit.add_to_group("spawned")
	unit.global_position = mount.global_position
	veil.cover(unit)
	await veil.frame()
	mount.pick_up_object(unit)
	_announce(unit)
	for i in 6:
		await veil.frame()
	return sys.get_bay()


## A board (and for an arcade game with a CHD, its disc in the bay's drive).
static func _seat_board(sys: RetroSystem, systemid: String, rom_path: String, home: Node, veil: _Veil) -> Array:
	var board := board_of(systemid, rom_path)
	var body := RetroCartridge.body_model_for(systemid, board, "", &"")
	if not body.is_empty() and ResourceLoader.exists(body):
		await ModelWarmer.acquire(body)
	var cart := CART_SCENE.instantiate() as RetroCartridge
	cart.rom_path = board
	cart.systemid = systemid
	cart.game_label = board.get_file().get_basename()
	_add(cart, sys, home, veil)
	await veil.frame()
	sys.restore_cartridge(cart)
	_announce(cart)
	if ArcadeDiscs.applies(systemid) and ArcadeDiscs.needs_disc(board):
		var bay := sys.get_bay()
		if bay == null:
			return ["the game's disc (no bay with a drive)"]
		var disc := (load(DISC_SCENE) as PackedScene).instantiate() as RetroCartridge
		disc.rom_path = ArcadeDiscs.disc_for(board)
		disc.systemid = systemid
		_add(disc, sys, home, veil)
		await veil.frame()
		bay.restore_disc(disc)
		_announce(disc)
	return []


## A NAOMI GD-ROM game: the DIMM board in the NAOMI's seat and the game's key chip in it, the drive in the cabinet's
## place for it (beside the cabinet in one that has none), cabled to the DIMM and, in a cabinet with leads, powered
## from the cabinet's supply; the game's disc on its spindle and the lid shut (Tests/arcade_bay_tests _group_hookup).
static func _seat_gd_rom(sys: RetroSystem, model: Node, systemid: String, rom_path: String, home: Node, veil: _Veil) -> Array:
	var bay := sys.get_bay()
	if bay == null or bay.slot == null:
		return ["a NAOMI in the cabinet"]
	var dimm := (load(DIMM_SCENE) as PackedScene).instantiate() as NaomiDimm
	var drive := (load(DRIVE_SCENE) as PackedScene).instantiate() as NaomiGdDrive
	var key := (load(KEY_SCENE) as PackedScene).instantiate() as NaomiKey
	key.rom_path = rom_path
	var disc := (load(DISC_SCENE) as PackedScene).instantiate() as RetroCartridge
	disc.systemid = systemid
	disc.rom_path = rom_path
	for o: Node3D in [dimm, drive, key, disc]:
		_add(o, sys, home, veil)
	for i in 4:
		await veil.frame()
	if bay.slot.has_snapped_object():
		bay.slot.drop_object()
		await veil.frame()
	bay.slot.pick_up_object(dimm)
	(dimm.find_child("KeySocket", true, false) as XRToolsSnapZone).pick_up_object(key)
	var dmount := model.find_child("GdDriveMount", true, false) as XRToolsSnapZone if model != null else null
	if dmount != null:
		dmount.pick_up_object(drive)
	else:
		# The Morphing cabinet has no place for a drive: it stands on the floor at the cabinet's right.
		drive.global_transform = Transform3D(sys.global_basis, sys.global_transform * Vector3(0.55, 0.0, 0.1))
	await veil.frame()
	var gd := _lead("gd_cable", sys, home, veil)
	if gd != null:
		(dimm.find_child(NaomiGdRom.DIMM_DATA, true, false) as Port).pick_up_object(gd.get_node("PlugA0"))
		(drive.find_child(NaomiGdRom.DRIVE_DATA, true, false) as Port).pick_up_object(gd.get_node("PlugB0"))
	var cab_power := model.find_child(NaomiGdRom.CAB_DRIVE_POWER, true, false) as Port if model != null else null
	if cab_power != null:
		var dpow := _lead("naomi_power_cable", sys, home, veil)
		if dpow != null:
			(drive.find_child(NaomiGdRom.DRIVE_POWER, true, false) as Port).pick_up_object(dpow.get_node("PlugA0"))
			cab_power.pick_up_object(dpow.get_node("PlugB0"))
	drive.set_lid_open(true)
	await veil.frame()
	(drive.find_child("DiscSeat", true, false) as XRToolsSnapZone).pick_up_object(disc)
	await veil.frame()
	drive.set_lid_open(false)
	for o: Node in [dimm, drive, key, disc, gd]:
		if o != null:
			_announce(o)
	for i in READ_FRAMES:
		if dimm.missing().is_empty():
			return []
		await veil.frame()
	return dimm.missing()


static func _add(o: Node3D, sys: Node3D, home: Node, veil: _Veil) -> void:
	if o is RigidBody3D:
		(o as RigidBody3D).freeze = true
	home.add_child(o)
	o.add_to_group("spawned")
	o.global_position = sys.global_position + Vector3(0, 1.0, 0)
	veil.cover(o)


static func _lead(kind: String, sys: Node3D, home: Node, veil: _Veil) -> Node3D:
	var packed := ScenePersistence.load_scene(ScenePersistence.LEAD_SCENES.get(kind, ""))
	if packed == null:
		return null
	var cable := packed.instantiate() as Node3D
	home.add_child(cable)
	cable.add_to_group("spawned")
	cable.global_position = sys.global_position + Vector3(0, 1.0, 0)
	veil.cover(cable)
	return cable


## A shared room hears of each thing put in, as of one spawned from the menu.
static func _announce(o: Node) -> void:
	if is_instance_valid(o):
		NetworkManager.on_local_spawn(o)


## Hides the cabinet and every new thing in the room while the cabinet is put together, and shows them again.
class _Veil:
	var _sys: Node3D
	var _home: Node
	var _before := {}
	var _hidden: Array[Node3D] = []

	func _init(sys: Node3D, home: Node) -> void:
		_sys = sys
		_home = home
		for c in home.get_children():
			_before[c] = true
		# The cabinet is shown at the end whether or not it was already hidden (the menu hides it before placing it).
		sys.visible = false
		_hidden.append(sys)

	func cover(n: Node) -> void:
		var n3 := n as Node3D
		if n3 != null and n3.visible and not _hidden.has(n3):
			n3.visible = false
			_hidden.append(n3)

	## A frame, with whatever the cabinet seeded into the room meanwhile (its bay, the NAOMI's cords) hidden too.
	func frame() -> void:
		for c in _home.get_children():
			if not _before.has(c):
				_before[c] = true
				cover(c)
		await _home.get_tree().process_frame

	func lift() -> void:
		for n in _hidden:
			if is_instance_valid(n):
				n.visible = true
		_hidden.clear()
