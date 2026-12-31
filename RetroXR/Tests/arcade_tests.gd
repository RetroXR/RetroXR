## Arcade self-tests — the Morphing Arcade Cabinet, its JAMMA board and the input that
## reaches the core. Headless, no core, no ROM, no headset.
##
##     "$godot" --headless --path RetroXR res://Tests/arcade_tests.tscn
##     "$godot" --headless --path RetroXR res://Tests/arcade_tests.tscn -- --only=door
##
## Exits 0 when everything passes, 1 otherwise, so it can gate a commit.
##
## What a headless run cannot show is how any of it LOOKS, so none of this is the
## proof of the geometry: DevTools/models/arcade_cabinet_probe (windowed) is.
##
## Groups:
##   profiles/   the data tables: which systems a bay takes, which bits are which
##   input/      the pure half of the cabinet's input: masks, coin pulse, port owner
##   screen/     how a picture's shape becomes a fit on the glass
##   bridge/     the libretro extension hands up the picture's geometry
##   board/      a MAME/FBNeo ROM is a JAMMA board, not a cartridge slab
##   registry/   the cabinet is the hardware of both arcade tiles
##   cabinet/    a built cabinet: modules found by type, sockets, bay, power
##   door/       the lower door gates the slot and is saved as the lid angle
##   pointer/    a ray aimed at a control reaches the control, not a box over the cabinet
##   attach/     a player's panel is ONE controller: aimed at it lights whole, a press attaches you to it
##   hold/       the cabinet is grabbed by HOLDING on it, ring filling, never by a stray squeeze
##   panel/      its options panel stands beside it, and the System tab picks the machine's core
##   art/        a board's sticker shows the cover (or a real label), never the cabinet render
##   seat/       a board goes in, plays, and powers the cabinet off when it leaves
##   card/       what the spawn card offers for an arcade tile
##   ports/      front sockets place the system's zones; a pad owns its port
##   coin/       a coin door tosses a coin and says so when it lands
##   restore/    the ASYNC restore (what the loading overlay waits on) finishes with a cabinet in the room
##   keep/       a room saved with the cabinet in it brings it back
##   game/       the cabinet follows the game in its bay: panels, caps, labels, coin doors (ArcadeGameProfile)
extends "res://Tests/test_suite.gd"


## A stand-in for a LibretroOptionDefinition. CoreOptionRow.add types its definition, so the stand-in is one; the
## extension fills a real one from a core and GDScript cannot give it values, so this one is empty: its row is a label
## with no arrows, which is all the DIP test counts.
class _FakeDef extends LibretroOptionDefinition:
	pass


## What a cabinet model asks of the machine it stands in, for a cabinet built bare.
class _RockerHost extends Node3D:
	var is_powered_on := false
	var attracting := false


const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const RockerChecks := preload("res://Tests/power_rocker_checks.gd")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const PAD_SCENE := preload("res://Scenes/Objects/controllers/retro_controller.tscn")
const MODEL_ID := "arcade_cabinet_generic"

var _only := ""
var _spawned: Array[Node] = []


func _ready() -> void:
	suite_tag = "arcade"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
	get_tree().create_timer(240.0).timeout.connect(func() -> void:
		print("[arcade] TIMED OUT")
		get_tree().quit(1))
	await _run()
	_finish()


func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _want(group: String) -> bool:
	return _only.is_empty() or _only == group


func _near(a: float, b: float, eps: float = 1e-4) -> bool:
	return absf(a - b) <= eps


## A cabinet in the tree, modelled and wired the way the room spawns one.
func _cabinet(systemid: String = "arcade") -> Node3D:
	var sys := SYSTEM_SCENE.instantiate() as Node3D
	sys.model_id = MODEL_ID
	sys.systemid = systemid
	sys.position = Vector3(_spawned.size() * 2.0, 0, 0)
	sys.freeze = true
	add_child(sys)
	sys.add_to_group("spawned")
	_spawned.append(sys)
	await _wait(6)
	return sys


## The slot a board stands in: the docked bay's (a cabinet's own is shut for good, ArcadeBayUnit).
func _slot_of(sys: Node3D) -> XRToolsSnapZone:
	var bay := (sys as RetroSystem).get_bay()
	return bay.slot if bay != null else sys.get_node("CartridgeSlot") as XRToolsSnapZone


## Where the board's centre stands: the docked bay's seat.
func _seat_of(model: Node3D) -> Node3D:
	var bay := (model.get_parent() as RetroSystem).get_bay()
	return bay.find_child("CartSeat", true, false) as Node3D


func _clear() -> void:
	for n in _spawned:
		if is_instance_valid(n):
			n.queue_free()
	# The bays a cabinet seeded stand in the room, not in `_spawned`.
	for bay in get_tree().get_nodes_in_group(ArcadeBayUnit.GROUP):
		bay.queue_free()
	_spawned.clear()
	await _wait(6)


func _run() -> void:
	if _want("profiles"):
		_group_profiles()
	if _want("input"):
		_group_input()
	if _want("screen"):
		_group_screen()
	if _want("bridge"):
		_group_bridge()
	if _want("board"):
		await _group_board()
	if _want("registry"):
		_group_registry()
	if _want("cabinet"):
		await _group_cabinet()
	if _want("door"):
		await _group_door()
	if _want("pointer"):
		await _group_pointer()
	if _want("attach"):
		await _group_attach()
	if _want("hold"):
		await _group_hold()
	if _want("panel"):
		await _group_panel()
	if _want("art"):
		_group_art()
	if _want("seat"):
		await _group_seat()
	if _want("card"):
		await _group_card()
	if _want("ports"):
		await _group_ports()
	if _want("coin"):
		await _group_coin()
	if _want("restore"):
		await _group_restore()
	if _want("keep"):
		await _group_keep()
	if _want("game"):
		_group_game_profile()
		await _group_game_cabinet()
	if _want("perf"):
		await _group_perf()
	if _want("rocker"):
		await _group_rocker()
	if _want("menu"):
		await _group_menu()
	await _clear()


# --- profiles ------------------------------------------------------------------

func _group_profiles() -> void:
	_ok(ArcadeProfiles.CONTRACT_VERSION == 1, "profiles: the module contract is version 1")
	_ok(ArcadeProfiles.CABINET_MODEL_ID == MODEL_ID, "profiles: the cabinet id is the persisted one")
	_ok(ArcadeProfiles.is_arcade_system("arcade"), "profiles: arcade plays in a cabinet")
	# mame, fbneo and hbmame were three tiles of one machine (docs/dev/arcade.md): a
	# saved room, a binding or a ledger key that still says one of them reads as arcade,
	# and their ROM folders are arcade's, never renamed.
	for old: String in ["mame", "fbneo", "hbmame", "fb_alpha"]:
		_ok(SystemIds.canonical(old) == "arcade", "profiles: an old %s id is read as arcade" % old)
	for folder: String in ["mame", "fbneo", "fba", "hbmame", "cps1", "cps2", "cps3", "model2", "stv"]:
		_ok(SystemIds.systemid_for_folder(folder) == "arcade", "profiles: roms/%s is arcade's" % folder)
	_ok(SystemIds.folder_names("arcade").has("mame") and SystemIds.folder_names("arcade")[0] == "arcade",
		"profiles: arcade is looked for first under its own name, then the emulators'")
	for own: String in ["neogeo", "naomi", "naomi2", "atomiswave", "daphne", "dice"]:
		_ok(SystemIds.canonical(own) == own, "profiles: %s is a system of its own" % own)
		_ok(SystemIds.systemid_for_folder(own) == own, "profiles: and so is its folder")
	_ok(not ArcadeProfiles.is_arcade_system("nes"), "profiles: a NES is not an arcade system")
	_ok(ArcadeProfiles.bay_accepts("jamma", "arcade") and not ArcadeProfiles.bay_accepts("jamma", "snes"),
		"profiles: a JAMMA bay takes arcade boards and nothing else")
	_ok(ArcadeProfiles.BUTTON_BITS.size() == ArcadeProfiles.BUTTON_COUNT,
		"profiles: one joypad bit per panel button")
	var seen := {}
	for b in ArcadeProfiles.BUTTON_BITS:
		seen[b] = true
	seen[ArcadeProfiles.START_BIT] = true
	seen[ArcadeProfiles.COIN_BIT] = true
	_ok(seen.size() == ArcadeProfiles.BUTTON_COUNT + 2 and ArcadeProfiles.BUTTON_COUNT == 10,
		"profiles: ten buttons, START and the coin are twelve different bits")
	_ok(ArcadeProfiles.COIN_BIT == ControllerBindings.JOYPAD_SELECT, "profiles: the coin is SELECT, where the cores read it")
	ArcadeProfiles.register_bay_kind("test_mvs", "Test MVS", ["neogeo"])
	_ok(ArcadeProfiles.bay_accepts("test_mvs", "neogeo") and ArcadeProfiles.is_arcade_system("neogeo"),
		"profiles: a mod's bay kind adds its systems")
	ArcadeProfiles._mod_bays.erase("test_mvs")
	_ok(not ArcadeProfiles.is_arcade_system("neogeo"), "profiles: and takes them away when it goes")
	# The BIOS and device sets a core looks for are its declared firmware, which is what puts
	# them on the BIOS list and finds them on RomM by file name. MAME's own .info declared
	# none (the retroXR overlay adds them), so a refused game had nothing to download.
	for core: String in ["mame", "fbneo"]:
		var fw := {}
		for row in FirmwareRequirements.for_core(core):
			fw[(row["path"] as String).get_file()] = row
		_ok(fw.has("neogeo.zip") and (fw["neogeo.zip"] as Dictionary)["optional"],
			"profiles: %s lists the Neo Geo BIOS, optional (only Neo Geo games want it)" % core)
	var mame_fw := {}
	for row in FirmwareRequirements.for_core("mame"):
		mame_fw[(row["path"] as String).get_file()] = (row["path"] as String)
	_ok(mame_fw.get("qsound.zip", "") == "mame/bios/qsound.zip",
		"profiles: MAME lists qsound.zip, in the folder it searches (mame/bios)")
	var all_in_bios := true
	for p in mame_fw.values():
		all_in_bios = all_in_bios and (p as String).begins_with("mame/bios/")
	_ok(all_in_bios and mame_fw.size() >= 10, "profiles: every set MAME lists goes under mame/bios (%d)" % mame_fw.size())
	# The list is GENERATED from MAME's -listxml (Tools/arcade/gen_mame_bios.py): System 246, 256 and 573 were
	# missing by hand once, and so was most of NAOMI, the Capcom/Taito/Sony boards and the Konami ones.
	for core: String in ["mame", "fbneo"]:
		var names: Array = []
		var dup := ""
		var no_desc := ""
		var not_optional := ""
		for row in FirmwareRequirements.for_core(core):
			var file: String = (row["path"] as String).get_file()
			if names.has(file):
				dup = file
			names.append(file)
			if not (row["desc"] as String).begins_with(row["path"] as String):
				no_desc = file
			if not row["optional"]:
				not_optional = file
		_ok(dup.is_empty(), "profiles: %s lists no file twice%s" % [core, "" if dup.is_empty() else " (%s)" % dup])
		_ok(no_desc.is_empty(), "profiles: %s's every entry is described by its own path%s" % [core, "" if no_desc.is_empty() else " (%s)" % no_desc])
		_ok(not_optional.is_empty(), "profiles: %s's every BIOS is optional, only some games want each%s" % [core, "" if not_optional.is_empty() else " (%s)" % not_optional])
	for bios: String in ["sys246.zip", "sys256.zip", "sys573.zip", "naomi.zip", "naomi2.zip", "naomigd.zip", "awbios.zip",
			"chihiro.zip", "stvbios.zip", "coh1000c.zip", "coh3002c.zip", "coh3002t.zip", "kviper.zip", "kpython2.zip", "konamigx.zip",
			"konamigv.zip", "gq863.zip", "hikaru.zip", "taitotz.zip", "hng64.zip", "playch10.zip", "megatech.zip", "atarisy1.zip"]:
		_ok(mame_fw.has(bios), "profiles: MAME lists %s" % bios)
	_ok(mame_fw.size() >= 90, "profiles: MAME lists the BIOS of every arcade board its games name (%d)" % mame_fw.size())
	var fbneo_fw := {}
	for row in FirmwareRequirements.for_core("fbneo"):
		fbneo_fw[(row["path"] as String).get_file()] = row
	_ok(fbneo_fw.has("atarisy1.zip") and (fbneo_fw["atarisy1.zip"] as Dictionary)["path"] == "fbneo/atarisy1.zip",
		"profiles: FinalBurn Neo lists Atari System 1's BIOS, in its own folder (27 games name it as their board ROM)")
	for kept: String in ["neogeo.zip", "pgm.zip", "skns.zip", "decocass.zip", "cchip.zip", "nmk004.zip", "ym2608.zip", "bubsys.zip",
			"isgsm.zip", "midssio.zip", "namcoc69.zip", "namcoc70.zip", "namcoc75.zip", "hiscore.dat"]:
		_ok(fbneo_fw.has(kept), "profiles: FinalBurn Neo still lists %s" % kept)
	# The Quest's MAME is `mamearcade` ("MAME (Git)", the arcade half: its .info says Android cannot take the whole set), not `mame`. The overlay
	# covered `mame` alone, and a core that declares nothing is SILENT on the BIOS page, so a Quest showed FinalBurn Neo's sets and not one of MAME's.
	# The two builds are one code base and take one list (Tools/arcade/gen_mame_bios.py writes both).
	var mame_rows := FirmwareRequirements.for_core("mame")
	var arcade_rows := FirmwareRequirements.for_core("mamearcade")
	var same_list := mame_rows.size() == arcade_rows.size()
	for i in mini(mame_rows.size(), arcade_rows.size()):
		same_list = same_list and mame_rows[i] == arcade_rows[i]
	_ok(arcade_rows.size() >= 90, "profiles: the Quest's MAME (mamearcade) lists the BIOS of every arcade board too (%d)" % arcade_rows.size())
	_ok(same_list, "profiles: and the same list as mame's, entry for entry (%d, %d)" % [arcade_rows.size(), mame_rows.size()])
	for core: String in ["mame", "mamearcade", "fbneo"]:
		_ok(str(CoreInfoDatabase.shared().get_by_core_name(core).get("systemid", "")) == "arcade",
			"profiles: %s is on the arcade page (its .info's systemid)" % core)
	# What a player with those cores gets: the page makes a section of every installed core that declares sets, found by the library's name.
	# Looked at through a folder of the Quest's naming, which is where this went wrong.
	var cores_dir := "user://arcade_tests_cores"
	DirAccess.make_dir_recursive_absolute(cores_dir)
	var libs := ["mamearcade_libretro_android.so", "fbneo_libretro_android.so", "mame2003_plus_libretro_android.so"]
	for lib: String in libs:
		FileAccess.open(cores_dir.path_join(lib), FileAccess.WRITE).close()
	var found := FirmwareRequirements.installed_cores_by_system(cores_dir, PackedStringArray(["_libretro_android", "_libretro"]), ".so")
	var sections: Array[String] = []
	for entry: Dictionary in found.get("arcade", []):
		if not FirmwareRequirements.for_core(str(entry["core_name"])).is_empty():
			sections.append(str(entry["core_name"]))
	_ok(sections.has("mamearcade") and sections.has("fbneo"),
		"profiles: a Quest with mamearcade and FinalBurn Neo gets a BIOS section for each (%s)" % ", ".join(sections))
	_ok(found.get("arcade", []).size() == 3, "profiles: and all three arcade cores found by the Quest's naming (%d)" % found.get("arcade", []).size())
	for lib: String in libs:
		DirAccess.remove_absolute(cores_dir.path_join(lib))
	DirAccess.remove_absolute(cores_dir)


# --- input ---------------------------------------------------------------------

func _group_input() -> void:
	var none := [false, false, false, false, false, false]
	_ok(ArcadeInputState.panel_mask(none, false) == 0, "input: an untouched panel sends nothing")
	var one := [true, false, false, false, false, false]
	_ok(ArcadeInputState.panel_mask(one, false) == (1 << ArcadeProfiles.BUTTON_BITS[0]),
		"input: button 1 is its own bit")
	var all: Array = []
	all.resize(ArcadeProfiles.BUTTON_COUNT)
	all.fill(true)
	var mask := ArcadeInputState.panel_mask(all, true)
	var want := 0
	for b in ArcadeProfiles.BUTTON_BITS:
		want |= 1 << b
	want |= 1 << ArcadeProfiles.START_BIT
	_ok(mask == want, "input: ten buttons and START together are exactly those eleven bits")
	var first_six := [true, true, true, true, true, true]
	var six_mask := ArcadeInputState.panel_mask(first_six, false)
	var six_want := 0
	for i in 6:
		six_want |= 1 << ArcadeProfiles.BUTTON_BITS[i]
	_ok(six_mask == six_want and (six_mask & (1 << ControllerBindings.JOYPAD_L2)) == 0,
		"input: six buttons down are the first six bits, and not the pad's L2 (button 7)")
	_ok(ArcadeInputState.panel_mask([true], false) == (1 << ArcadeProfiles.BUTTON_BITS[0]),
		"input: a short array leaves the rest up")
	_ok(ArcadeInputState.direction_mask(Vector2(-1, 0)) == (1 << ControllerBindings.JOYPAD_LEFT),
		"input: left")
	_ok(ArcadeInputState.direction_mask(Vector2(0, 1)) == (1 << ControllerBindings.JOYPAD_DOWN),
		"input: y is DOWN positive, so +y is down")
	_ok(ArcadeInputState.direction_mask(Vector2(0.2, -0.2)) == 0, "input: inside the threshold is centred")
	_ok(ArcadeInputState.direction_mask(Vector2(1, -1)) == ((1 << ControllerBindings.JOYPAD_RIGHT) | (1 << ControllerBindings.JOYPAD_UP)),
		"input: a diagonal is two bits")
	var coin := ArcadeInputState.compose(0, 0, true)
	_ok(coin == (1 << ArcadeProfiles.COIN_BIT), "input: a coin is the coin bit")
	var both := ArcadeInputState.compose(1 << 0, 1 << 8, false)
	_ok(both == ((1 << 0) | (1 << 8)), "input: panel and the player's own controller OR together")
	_ok(ArcadeInputState.compose(0xff, 0, true, 1 << ArcadeProfiles.COIN_BIT) == 0xff & ~(1 << ArcadeProfiles.COIN_BIT),
		"input: bits the hardware has no control for are cleared, a coin included")
	_ok(not ArcadeInputState.panel_speaks(true) and ArcadeInputState.panel_speaks(false),
		"input: a controller in a front socket silences that player's panel")
	var pulse := ArcadeInputState.CoinPulse.new()
	_ok(not pulse.advance(0.016), "input: no coin, no pulse")
	pulse.insert()
	_ok(pulse.active() and pulse.advance(0.016), "input: a coin holds its bit")
	var frames := 0
	while pulse.advance(0.016) and frames < 60:
		frames += 1
	_ok(frames >= 4 and frames <= 8, "input: and lets go after about a tenth of a second (%d frames)" % frames)
	_ok(not pulse.active(), "input: then it is spent")
	# The coins a game cannot count yet: held, given back, let in one at a time once it can.
	var escrow := ArcadeInputState.CoinEscrow.new()
	escrow.hold(1)
	escrow.hold(0)
	escrow.hold(1)
	_ok(escrow.total() == 3 and escrow.held(1) == 2 and escrow.held(0) == 1, "input: held coins are counted per player")
	_ok(escrow.next(0.016, false) == -1 and escrow.total() == 3, "input: nothing goes in while the game cannot count it")
	_ok(escrow.take_back(1) and escrow.held(1) == 1 and not escrow.take_back(3), "input: the return gives one back, and none it does not hold")
	var order: Array[int] = []
	var waited := 0.0
	while not escrow.is_empty() and waited < 5.0:
		var who := escrow.next(0.016, true)
		if who >= 0:
			order.append(who)
		waited += 0.016
	_ok(order == [0, 1], "input: once it can, they go in one at a time, lowest player first (%s)" % str(order))
	_ok(waited >= ArcadeProfiles.COIN_PULSE_SECONDS + ArcadeProfiles.COIN_GAP_SECONDS - 0.02,
		"input: a pulse and a gap apart, so each counts (%.2f s)" % waited)
	escrow.hold(0)
	escrow.hold(0)
	_ok(escrow.take_all() == {0: 2} and escrow.is_empty(), "input: switching off takes them all, to roll out")
	_ok(not ArcadeInputState.game_ready(239, 240) and ArcadeInputState.game_ready(240, 240),
		"input: a coin goes in once the core has run the wait, in its own frames")
	_ok(ArcadeInputState.start_lets_coins_in(30, 30, true, 1) and not ArcadeInputState.start_lets_coins_in(29, 30, true, 1)
		and not ArcadeInputState.start_lets_coins_in(300, 30, false, 1) and not ArcadeInputState.start_lets_coins_in(300, 30, true, 0),
		"input: START lets held coins in early, only on a core that has started and only with coins held")
	# The cabinet's own keyboard layout, checked on the data: every button has a key, and no
	# two actions share one (a shared key would press two buttons at once).
	var keys := ArcadeProfiles.DESKTOP_KEYS
	var seen := {}
	var clash := ""
	for action: String in keys:
		var code := int((keys[action] as Dictionary).get("physical_keycode", 0))
		if seen.has(code):
			clash = "%s and %s share key %d" % [seen[code], action, code]
		seen[code] = action
	_ok(clash.is_empty(), "input: no two actions share a key" + ("" if clash.is_empty() else " (" + clash + ")"))
	var ten := ["RETRO_JOYPAD_B", "RETRO_JOYPAD_A", "RETRO_JOYPAD_Y", "RETRO_JOYPAD_X", "RETRO_JOYPAD_L", "RETRO_JOYPAD_R",
		"RETRO_JOYPAD_L2", "RETRO_JOYPAD_R2", "RETRO_JOYPAD_L3", "RETRO_JOYPAD_R3"]
	var bound := true
	for action in ten:
		bound = bound and keys.has(action)
	_ok(bound and ten.size() == ArcadeProfiles.BUTTON_COUNT,
		"input: each of the ten buttons has a key of the cabinet's own layout")
	var more := {"RETRO_JOYPAD_L2": KEY_V, "RETRO_JOYPAD_R2": KEY_B, "RETRO_JOYPAD_L3": KEY_N, "RETRO_JOYPAD_R3": KEY_M}
	var more_ok := true
	for action: String in more:
		more_ok = more_ok and int((keys[action] as Dictionary).get("physical_keycode", 0)) == int(more[action])
	_ok(more_ok, "input: and the four more a rhythm game has are V, B, N and M, the bottom row going on")
	_ok(ArcadeProfiles.DESKTOP_KEYS.has("RETRO_JOYPAD_START") and ArcadeProfiles.DESKTOP_KEYS.has("RETRO_JOYPAD_SELECT"),
		"input: START and the coin have keys")


# --- screen --------------------------------------------------------------------

func _group_screen() -> void:
	var glass := Vector2(0.38, 0.285)
	var f := ArcadeScreenModule.fit_for(4.0 / 3.0, glass)
	_ok(f.is_equal_approx(Vector2.ONE), "screen: a 4:3 picture fills a 4:3 glass")
	f = ArcadeScreenModule.fit_for(3.0 / 4.0, glass)
	_ok(_near(f.x, (3.0 / 4.0) / (4.0 / 3.0)) and _near(f.y, 1.0),
		"screen: a vertical game is pillarboxed on a landscape glass")
	f = ArcadeScreenModule.fit_for(16.0 / 9.0, glass)
	_ok(_near(f.x, 1.0) and f.y < 1.0, "screen: a wider picture gets bars above and below")
	_ok(ArcadeScreenModule.fit_for(0.0, glass).is_equal_approx(Vector2.ONE),
		"screen: an unknown shape fills the glass")
	_ok(ArcadeScreenModule.fit_for(1.0, Vector2.ZERO).is_equal_approx(Vector2.ONE),
		"screen: a glass of no size is not divided by")
	_ok(_near(ArcadeScreenModule.fallback_aspect(Vector2(384, 224)), 4.0 / 3.0),
		"screen: without geometry a landscape frame is shown 4:3, not at its 1.71 pixel ratio")
	_ok(_near(ArcadeScreenModule.fallback_aspect(Vector2(224, 384)), 3.0 / 4.0),
		"screen: and a portrait one 3:4")
	_ok(ArcadeScreenModule.fallback_aspect(Vector2.ZERO) == 0.0, "screen: no frame, no shape")


# --- bridge --------------------------------------------------------------------

func _group_bridge() -> void:
	var lib := ClassDB.instantiate("Libretro") as Node
	if lib == null:
		_ok(false, "bridge: the Libretro extension is not loaded")
		return
	_ok(lib.has_method("GetVideoGeometry") and lib.has_method("GetVideoGeometrySerial"),
		"bridge: the extension exposes the picture's geometry")
	if lib.has_method("GetVideoGeometry"):
		var g: Dictionary = lib.GetVideoGeometry()
		var keys := ["width", "height", "aspect", "rotation", "base_width", "base_height", "core_aspect"]
		var all := true
		for k in keys:
			all = all and g.has(k)
		_ok(all, "bridge: and it carries every field")
		_ok(float(g.get("aspect", -1.0)) == 0.0, "bridge: an idle machine has no shape yet (0), not a made-up one")
		_ok(int(lib.GetVideoGeometrySerial()) == 0, "bridge: and its serial has not moved")
	lib.free()


# --- board ---------------------------------------------------------------------

func _group_board() -> void:
	for sid in ["arcade"]:
		_ok(MediaDimensions.has_cart_size(sid), "board: %s has a size of its own" % sid)
		_ok(RetroCartridge.body_model_for(sid, "", "", &"") == ArcadeProfiles.BOARD_SCENE,
			"board: a %s ROM spawns wearing the board" % sid)
	var packed := load(ArcadeProfiles.BOARD_SCENE) as PackedScene
	_ok(packed != null, "board: the board scene loads")
	if packed == null:
		return
	var root := packed.instantiate() as Node3D
	add_child(root)
	var label := root.find_child("Label", true, false) as MeshInstance3D
	_ok(label != null and label.mesh != null, "board: it carries a Label sticker for the art")
	_ok(root.find_child("CombTop", true, false) != null and root.find_child("CombBottom", true, false) != null,
		"board: the comb has contacts on both faces")
	var top := root.find_child("CombTop", true, false) as MultiMeshInstance3D
	_ok(top != null and top.multimesh.instance_count == 28, "board: 28 contacts a side, 56 in all")
	var pcb := root.find_child("PCB", true, false) as MeshInstance3D
	_ok(pcb != null, "board: it is a bare PCB, not a shell")
	var box := AABB()
	var first := true
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var a: AABB = mi.transform * mi.get_aabb()
		box = a if first else box.merge(a)
		first = false
	var want := MediaDimensions.cart_size("arcade")
	_ok(absf(box.size.x - want.x) < 0.002 and absf(box.size.y - want.y) < 0.002 and absf(box.size.z - want.z) < 0.002,
		"board: its meshes add up to its size (%s vs %s)" % [box.size, want])
	_ok(absf(box.get_center().x) < 0.002 and absf(box.get_center().y) < 0.002,
		"board: centred, connector toward -Y")
	if label != null and pcb != null:
		_ok(label.transform.origin.z > pcb.transform.origin.z and label.transform.basis.z.dot(Vector3.BACK) > 0.99,
			"board: the label is on the component side, facing +Z")
	root.queue_free()

	var cart := CART_SCENE.instantiate() as Node3D
	cart.systemid = "arcade"
	cart.position = Vector3(0, 3, 0)
	cart.freeze = true
	add_child(cart)
	_spawned.append(cart)
	await _wait(8)
	var model := cart.get_node_or_null("CartModel") as Node3D
	_ok(model != null, "board: a spawned MAME cartridge wears the board model")
	if model != null:
		_ok(model.scale.is_equal_approx(Vector3.ONE) or (model.scale - Vector3.ONE).length() < 0.05,
			"board: at 1:1, so nothing is squashed per axis (%s)" % model.scale)
	_ok(CartridgeLabel.find_label(cart) != null, "board: and CartridgeLabel finds the sticker")
	# The title is printed on the sticker, and STAYS there when the board is put down: every
	# drop runs the size pass again, which used to put it back where the old box had it.
	cart.game_label = "STREET FIGHTER II"
	await _wait(2)
	var lab := CartridgeLabel.find_label(cart) as MeshInstance3D
	var title := cart.get_node_or_null("GameLabel") as Label3D
	var face: Vector3 = lab.global_transform * lab.get_aabb().get_center()
	_ok(title != null and title.visible and title.global_position.distance_to(face) < 0.003,
		"board: the title is on the sticker")
	cart.emit_signal("dropped", cart)
	await _wait(2)
	_ok(title.global_position.distance_to(face) < 0.003,
		"board: and still on it after the board is put down (%f m)" % title.global_position.distance_to(face))
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.9, 0.1, 0.1))
	_ok(CartridgeLabel.apply_texture(cart, ImageTexture.create_from_image(img)) == OK,
		"board: label art paints onto the sticker")
	await _clear()


# --- registry ------------------------------------------------------------------

func _group_registry() -> void:
	for sid in ["arcade"]:
		var row := SystemModelRegistry.resolve("", sid)
		_ok(str(row.get("id", "")) == MODEL_ID, "registry: %s's hardware is the generic cabinet" % sid)
	_ok(SystemModelRegistry.rows_for("nes").filter(func(r: Dictionary) -> bool: return r["id"] == MODEL_ID).is_empty(),
		"registry: and no other system's")
	_ok(SystemModelRegistry.is_available(MODEL_ID), "registry: it needs no asset a build can lack")
	_ok(SystemModelRegistry.platform_of(MODEL_ID).is_empty(),
		"registry: it serves several systems, so the token decides which core")
	var packed := SystemModelRegistry.packed_scene(str(SystemModelRegistry.resolve(MODEL_ID, "arcade")["scene"]))
	_ok(packed != null and packed.instantiate() is RetroSystemModelArcadeCabinet,
		"registry: its scene is the cabinet model")


# --- cabinet -------------------------------------------------------------------

func _group_cabinet() -> void:
	var sys := await _cabinet("arcade")
	var model := sys.get_model() as RetroSystemModelArcadeCabinet
	_ok(model != null, "cabinet: the system is wearing the cabinet")
	if model == null:
		return
	_ok(model.modules_of_kind(ArcadeProfiles.KIND_SCREEN).size() == 1, "cabinet: one screen")
	_ok(model.modules_of_kind(ArcadeProfiles.KIND_STICK_BUTTONS).size() == 2, "cabinet: two player panels")
	_ok(model.modules_of_kind(ArcadeProfiles.KIND_COIN).size() == 2, "cabinet: two coin doors")
	_ok(model.modules_of_kind(ArcadeProfiles.KIND_BAY).size() == 1, "cabinet: one bay")
	_ok(model.modules_of_kind(ArcadeProfiles.KIND_SOCKETS).size() == 1, "cabinet: one set of sockets")
	# Two speakers, a stereo pair low in the front, either side of the coin door, facing
	# the player. Left first. A centre or a sub is not a cabinet layout, so there are two.
	var spk := model.audio_speaker_positions()
	_ok(spk.size() == 2, "cabinet: two speakers, a stereo pair (%d)" % spk.size())
	if spk.size() == 2:
		_ok(spk[0].x < 0.0 and spk[1].x > 0.0 and is_equal_approx(spk[0].x, -spk[1].x),
			"cabinet: the pair is left and right of the middle, equally far out")
		_ok(spk[0].z > 0.0 and spk[1].z > 0.0 and spk[0].z >= 0.4,
			"cabinet: both speakers face the player, in the front (z %.2f)" % spk[0].z)
		_ok(spk[0].y > 0.1 and spk[0].y < 0.6, "cabinet: they sit low, under the control panel (y %.2f)" % spk[0].y)
	# A model's own anchors: found with its form, followed as they move, and gone with the part that held them.
	var part := Node3D.new()
	for side: String in ["SpeakerL", "SpeakerR"]:
		var at := Node3D.new()
		at.name = side
		at.position = Vector3(-0.2 if side == "SpeakerL" else 0.2, 1.5, 0.3)
		part.add_child(at)
	model.add_child(part)
	model._collect_modules()
	var own := model.audio_speaker_positions()
	part.position.y = 0.1
	_ok(own[0].is_equal_approx(Vector3(-0.2, 1.5, 0.3)) and is_equal_approx(model.audio_speaker_positions()[1].y, 1.6),
		"cabinet: a model that says where its speakers are is heard from there (%s)" % str(own))
	part.free()
	_ok(model.audio_speaker_positions() == spk, "cabinet: and with that part gone from the cabinet's own place again")
	var players := []
	for m in model.modules_of_kind(ArcadeProfiles.KIND_STICK_BUTTONS):
		players.append(m.player)
	players.sort()
	_ok(players == [0, 1], "cabinet: the panels are players 1 and 2")
	_ok(model.brings_own_body(), "cabinet: it draws its own body, so the generic box is hidden")
	_ok(not model.is_handheld(), "cabinet: it is not held")
	_ok(model.get_builtin_screen() != null, "cabinet: its monitor is the machine's screen")
	_ok(model.get_builtin_screen().get_surface_override_material(0) != null,
		"cabinet: and shows dark glass until a picture comes")
	_ok(model.get_controller_port_count() == 2 and model.port_count_is_fixed(),
		"cabinet: two sockets, and SystemInfo's four do not get a vote")
	_ok(sys is RigidBody3D and (sys as RigidBody3D).center_of_mass.y > 0.2 and not (sys as RigidBody3D).axis_lock_angular_x,
		"cabinet: it stands by itself: a low weight and a controller (arcade_variants_tests stand/), no lock at a tilt")
	_ok(not ObjectLock.is_locked(sys) and (sys as XRToolsPickable).enabled,
		"cabinet: and it can be picked up and moved, not locked where it spawned")
	# The glass is the cabinet's own slanted front, and the tube sits inside it: a pane that
	# stands off the silhouette (as it once did, 4 cm proud with a frame floating round it)
	# reads as a panel hovering in front of the machine.
	var glass := model.find_child("Glass", true, false) as Node3D
	var tube := model.get_builtin_screen() as Node3D
	var ga := Vector2(0.30, 1.00)
	var gb := Vector2(0.07, 1.46)
	var gp := model.to_local(glass.global_position)
	var edge := Vector2(gp.z, gp.y)
	var along := (gb - ga).normalized()
	var off := absf((edge - ga).dot(Vector2(-along.y, along.x)))
	_ok(off < 0.01, "cabinet: the glass lies on the silhouette's slanted edge, not in front of it (off by %.3f)" % off)
	var inward := glass.global_position.distance_to(tube.global_position)
	var depth := (glass.global_position - tube.global_position).dot(glass.global_transform.basis.z.normalized())
	_ok(depth > 0.05 and absf(inward - depth) < 0.02,
		"cabinet: the picture is set well behind the glass, inside (depth %.3f)" % depth)
	var lean := rad_to_deg(atan2(ga.x - gb.x, gb.y - ga.y))
	_ok(lean > 20.0 and lean < 35.0, "cabinet: the monitor leans back about 25 degrees (%.1f)" % lean)
	var body := sys.get_node("SystemBody") as MeshInstance3D
	_ok(not body.visible, "cabinet: the generic box is hidden")
	_ok(model.arcade_input() != null, "cabinet: the input node is on the system")
	var shapes := sys.find_children("CabinetBox*", "CollisionShape3D", false, false)
	# ten boxes, and the cash vault behind the coin doors (ArcadeCashBox) cut out of the ones it stands in
	var vault: Variant = model.get_meta(RetroSystemModelArcadeCabinet.CASH_VAULT_META, null)
	var in_vault := 0
	for s in shapes:
		var bs := ((s as CollisionShape3D).shape as BoxShape3D).size
		var sb := AABB((s as CollisionShape3D).position - bs * 0.5, bs)
		if vault is AABB and sb.intersection((vault as AABB).grow(-0.001)).size.length() > 0.0005:
			in_vault += 1
	_ok(vault is AABB and shapes.size() >= 9 and in_vault == 0,
		"cabinet: the body is ten boxes, the bay left open, the upper body a hollow shell and the cash vault's room open (%d extra, %d in the vault)" % [shapes.size(), in_vault])
	var power := sys.get_node("PowerButton") as Node3D
	var seat := model.find_child("PowerSwitch", true, false) as Node3D
	_ok(power.global_position.distance_to(seat.global_position) < 0.001, "cabinet: the power switch is where the model seats it")
	var at := model.to_local(power.global_position)
	_ok(absf(at.x) < 0.30 and at.y > 0.10 and at.y < 0.50 and absf(at.z) < 0.38,
		"cabinet: and it is inside the bay, beside the JAMMA socket (%s)" % at)
	_ok(not (sys.get_node("EjectButton") as Node3D).visible, "cabinet: and open is gone")
	# The composite input's legend stays inside its yellow plate, with a margin either side.
	var legend := model.find_child("InLegend", true, false) as Label3D
	var plate := model.find_child("InPlate", true, false) as MeshInstance3D
	var lw := legend.get_aabb().size.x * legend.global_transform.basis.get_scale().x
	var pw := plate.get_aabb().size.x * plate.global_transform.basis.get_scale().x
	_ok(lw > 0.0 and lw < pw - 0.02, "cabinet: the COMPOSITE IN legend fits inside its plate (%.3f of %.3f m)" % [lw, pw])
	var lh := legend.get_aabb().size.y * legend.global_transform.basis.get_scale().y
	_ok(lh < 0.030, "cabinet: and its text is shorter than the plate is deep (%.3f m)" % lh)
	_ok(not (sys.get_node("ResetButton") as Node3D).visible, "cabinet: and reset is gone (the DIP switch is a tab, not a button)")
	_ok(model.find_child("DipSwitch", true, false) == null, "cabinet: no DIP switch is drawn in the bay")

	# The menu's DIP Switch tab: a cabinet's, with the core's own DIP screen (MAME) or its DIP options (FBNeo).
	_ok(sys.has_dip_tab(), "dip: a cabinet has the DIP Switch tab")
	var panel := sys.get_node("CoreOptionsPanel") as Node3D
	sys.toggle_options_ui(null)
	await _wait(6)
	var ui := (panel.get("_viewport_node") as Node).get_node("Viewport").get_child(0) as CoreOptions2D
	_ok(not ui._tabs.is_tab_hidden(ui._dip_tab_idx), "dip: the tab is shown in the cabinet's menu")
	# A core with no screen of its own (FBNeo): the DIP options, and only those, are listed in the tab.
	ui.populate_dip(true, false, true, false)
	ui._definitions = {}
	ui._refresh_dip()
	await _wait(2)
	var said: Array = ui._dip_rows.get_children().filter(func(c: Node) -> bool: return not c.is_queued_for_deletion())
	_ok(said.size() == 1 and said[0] is Label, "dip: with no DIP options published the tab says so")
	ui._definitions = {"fbneo-dipswitch-dino-Coinage": _FakeDef.new(), "fbneo-dipswitch-dino-Lives": _FakeDef.new(),
		"fbneo-vertical-mode": _FakeDef.new()}
	ui._values = {"fbneo-dipswitch-dino-Coinage": "2 Coins"}
	ui._refresh_dip()
	await _wait(2)
	var listed := 0
	for c in ui._dip_rows.get_children():
		if not c.is_queued_for_deletion() and c is HBoxContainer:
			listed += 1
	_ok(listed == 2, "dip: the tab lists the two DIP options, not the other (%d rows)" % listed)
	sys.toggle_options_ui(null)
	# A machine that is not a cabinet has no such tab.
	var snes := SYSTEM_SCENE.instantiate() as RetroSystem
	snes.systemid = "snes"
	snes.freeze = true
	add_child(snes)
	await _wait(6)
	_ok(not snes.has_dip_tab(), "dip: only a cabinet has the tab")
	snes.queue_free()
	# MAME has its own DIP screen: the tab's button taps Tab, Down, Return into the core.
	var sent: Array = []
	sys.core_key_sink = func(code: int, down: bool) -> void: sent.append([code, down])
	sys.core_name = "mame"
	sys.is_powered_on = true
	_ok(sys.core_dip_menu_available(), "dip: a running MAME has a DIP screen to open")
	ui.populate_dip(true, true, true, false)
	await _wait(2)
	var rows: Array = ui._dip_rows.get_children().filter(func(c: Node) -> bool: return not c.is_queued_for_deletion())
	_ok(rows.size() == 2 and rows[1] is Button and (rows[1] as Button).text == "Open DIP Switches",
		"dip: the tab offers to open it")
	var asked := [0]
	ui.dip_menu_requested.connect(func() -> void: asked[0] += 1)
	(rows[1] as Button).pressed.emit()
	_ok(asked[0] == 1, "dip: pressing the button asks for it")
	sys.toggle_core_dip_menu()
	await get_tree().create_timer(1.2).timeout
	_ok(sent == [[9, true], [9, false], [274, true], [274, false], [13, true], [13, false]],
		"dip: opening it taps Tab, Down, Return into the core (%s)" % str(sent))
	_ok(sys.core_dip_menu_open(), "dip: and the machine knows it is open")
	sent.clear()
	sys.toggle_core_dip_menu()
	await get_tree().create_timer(0.7).timeout
	_ok(sent == [[9, true], [9, false]] and not sys.core_dip_menu_open(), "dip: pressing again taps Tab to shut it (%s)" % str(sent))
	sys.power_off()
	sys.is_powered_on = false
	_ok(not sys.core_dip_menu_available(), "dip: a cabinet that is off has no screen to open")
	# FBNeo has none: its DIPs are options, and the tab lists exactly those.
	sys.core_name = "fbneo"
	_ok(not sys.core_dip_menu_available(), "dip: FBNeo has no DIP screen of its own")
	await _clear()


# --- door ----------------------------------------------------------------------

func _group_door() -> void:
	var sys := await _cabinet("arcade")
	var model := sys.get_model() as RetroSystemModelArcadeCabinet
	var slot := _slot_of(sys)
	var seat := _seat_of(model)
	_ok(slot.global_position.distance_to(seat.global_position) < 0.001, "door: the slot sits on the board's seat")
	_ok(not slot.enabled and not model.is_lid_open(), "door: shut, the bay takes nothing")
	_ok(_near(model.get_lid_angle_deg(), 0.0), "door: and reads 0 degrees")
	model.set_lid_angle_deg(90.0)
	_ok(slot.enabled and model.is_lid_open(), "door: open, the bay takes a board")
	_ok(_near(model.get_lid_angle_deg(), 90.0, 0.01), "door: and reads the angle it was set to")
	model.set_lid_angle_deg(40.0)
	_ok(not slot.enabled, "door: under half open the bay is shut again")
	_ok(_near(model.get_lid_angle_deg(), 40.0, 0.01), "door: the saved angle round-trips (%f)" % model.get_lid_angle_deg())
	var pivot := model.find_child("DoorPivot", true, false) as Node3D
	model.set_lid_angle_deg(90.0)
	var top := pivot.global_transform * Vector3(0, 0.40, 0)
	_ok(top.z > pivot.global_position.z + 0.3 and absf(top.y - pivot.global_position.y) < 0.02,
		"door: it drops forward and lies flat, toward the player")
	model.set_lid_angle_deg(0.0)
	var up := pivot.global_transform * Vector3(0, 0.40, 0)
	_ok(up.y > pivot.global_position.y + 0.39 and absf(up.z - pivot.global_position.z) < 0.01,
		"door: and shut it stands on the front plane")
	# A hand moves it through the hinge, the way a player does, and the same gate follows.
	var hinge := model.find_child("DoorGrab", true, false) as VRHinge
	hinge.set_rotation_deg_remote(80.0)
	_ok(slot.enabled and model.is_lid_open(), "door: swung by the hinge, the bay opens")
	hinge.set_rotation_deg_remote(10.0)
	_ok(not slot.enabled and not model.is_lid_open(), "door: and shuts with it")
	_ok(pivot.is_ancestor_of(hinge), "door: the grab box rides the door, so an open door can still be taken hold of")
	model.set_lid_angle_deg(0.0)
	var shut_at := hinge.global_position
	model.set_lid_angle_deg(90.0)
	_ok(hinge.global_position.distance_to(shut_at) > 0.15, "door: and it has moved with it when the door swings open")
	await _clear()


# --- pointer -------------------------------------------------------------------

## The first thing a pointer ray finds on the pointable layer between two world points.
func _first_pointable(from: Vector3, to: Vector3) -> Object:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 << 20)
	q.collide_with_areas = true
	q.collide_with_bodies = true
	var hit := get_viewport().get_world_3d().direct_space_state.intersect_ray(q)
	return hit.get("collider") if not hit.is_empty() else null


func _group_pointer() -> void:
	var sys := await _cabinet("arcade")
	var model := sys.get_model() as RetroSystemModelArcadeCabinet
	await _wait(4)
	var door := model.find_child("DoorGrab", true, false) as Node3D
	var front := Vector3(0, 0, 1.0)
	_ok(_first_pointable(door.global_position + front, door.global_position - front) == door,
		"pointer: aimed at the shut door, a ray finds the door, not a box over the cabinet")
	# The shut door's lower part is the CABINET (to pick up), never the board standing behind it.
	var body_node := sys.get_node("PointerArea")
	_ok(_first_pointable(model.to_global(Vector3(0.0, 0.22, 1.0)), model.to_global(Vector3(0.0, 0.22, -0.2))) == body_node,
		"pointer: aimed at the shut door below its handle, a ray finds the cabinet")
	var coin := model.modules_of_kind(ArcadeProfiles.KIND_COIN)[0].find_child("CoinSlot", true, false) as Node3D
	_ok(_first_pointable(coin.global_position + front, coin.global_position - front) == coin,
		"pointer: the coin slot")
	var deck := model.find_child("Deck", true, false) as Node3D
	var n := deck.global_transform.basis.z.normalized()
	var panels := model.modules_of_kind(ArcadeProfiles.KIND_STICK_BUTTONS)
	for panel in panels:
		var grip := (panel as ArcadeControlModule).grip()
		_ok(grip != null, "pointer: player %d's panel is one pointable thing" % (panel.player + 1))
		for part in ["Btn1", "Btn4", "Start", "StickPivot"]:
			var piece := panel.find_child(part, true, false) as Node3D
			_ok(_first_pointable(piece.global_position + n * 0.4, piece.global_position - n * 0.02) == grip,
				"pointer: aimed at P%d's %s a ray finds the whole panel" % [panel.player + 1, part])
	var body := sys.get_node("PointerArea")
	_ok(_first_pointable(model.to_global(Vector3(0.2, 1.62, 1.0)), model.to_global(Vector3(0.2, 1.62, 0.0))) == body,
		"pointer: while plain marquee still reaches the cabinet itself")
	model.set_lid_angle_deg(90.0)
	await _wait(4)
	_ok(_first_pointable(door.global_position + Vector3.UP * 0.5, door.global_position - Vector3.UP * 0.5) == door,
		"pointer: an open door is found where it lies")
	# With the door down, a ray from above and in front reaches into the bay: the power
	# switch beside the socket, and the board's seat, not a box over the cabinet.
	var power := sys.get_node("PowerButton") as Node3D
	var from := power.global_position + model.global_transform.basis * Vector3(0, 0.5, 0.6)
	_ok(_first_pointable(from, power.global_position) == power,
		"pointer: the power switch, through the open bay")
	var seat := _seat_of(model)
	var aim := seat.global_position + model.global_transform.basis * Vector3(0, 0.33, 0.8)
	_ok(_first_pointable(aim, seat.global_position) != body,
		"pointer: and the board's seat is not boxed over")
	await _clear()


# --- attach --------------------------------------------------------------------

func _event(type: XRToolsPointerEvent.Type, grip: Node3D) -> XRToolsPointerEvent:
	return XRToolsPointerEvent.new(type, null, grip, Vector3.ZERO, Vector3.ZERO)


func _group_attach() -> void:
	var sys := await _cabinet("mame")
	var model := sys.get_model() as RetroSystemModelArcadeCabinet
	var panels := model.modules_of_kind(ArcadeProfiles.KIND_STICK_BUTTONS)
	var p1 := panels[0] as ArcadeControlModule
	var p2 := panels[1] as ArcadeControlModule
	if p1.player != 0:
		var t := p1
		p1 = p2
		p2 = t
	var g1 := p1.grip()
	var g2 := p2.grip()
	await _wait(2)
	var plate1 := g1.get_node("PanelHighlight") as ArcadePanelGlow
	var plate2 := g2.get_node("PanelHighlight") as ArcadePanelGlow
	_ok(not plate1.is_lit() and not plate2.is_lit(), "attach: nothing is lit until a panel is aimed at")
	g1.pointer_event(_event(XRToolsPointerEvent.Type.ENTERED, g1))
	_ok(plate1.is_lit() and not plate2.is_lit(), "attach: aimed at, player 1's panel lights, and only it")
	g1.pointer_event(_event(XRToolsPointerEvent.Type.EXITED, g1))
	g2.pointer_event(_event(XRToolsPointerEvent.Type.ENTERED, g2))
	_ok(plate2.is_lit() and not plate1.is_lit(), "attach: aimed at player 2's, that lights instead")
	g2.pointer_event(_event(XRToolsPointerEvent.Type.EXITED, g2))
	_ok(not plate2.is_lit(), "attach: and goes dark when the aim leaves")
	var input := model.arcade_input()
	_ok(not input.playing, "attach: not attached to anything yet")
	g1.pointer_event(_event(XRToolsPointerEvent.Type.PRESSED, g1))
	_ok(g1.attached and p1.is_attached() and input.playing and input.attached.has(0),
		"attach: a press attaches you to player 1's panel, as to a controller")
	_ok(not g1.is_hovered() or plate1.is_lit(), "attach: it stays lit while you are attached")
	g2.pointer_event(_event(XRToolsPointerEvent.Type.PRESSED, g2))
	_ok(g2.attached and not g1.attached and input.attached.has(1) and not input.attached.has(0),
		"attach: attaching to player 2's lets go of player 1's: one controller, one panel")
	g2.pointer_event(_event(XRToolsPointerEvent.Type.PRESSED, g2))
	_ok(not g2.attached and not input.playing, "attach: a second press lets go")
	sys.is_powered_on = true
	await _wait(3)
	# Attached to a powered machine, the keyboard plays that player at once (no Scroll Lock),
	# and what is pressed reaches the core's port through the same seam a pad uses.
	var bit_b := 1 << ControllerBindings.JOYPAD_B
	Input.action_press("RETRO_JOYPAD_B")
	await _wait(3)
	_ok((int(input.last_sent.get(0, 0)) & bit_b) == 0,
		"attach: a key does not play a player you are not attached to")
	g1.pointer_event(_event(XRToolsPointerEvent.Type.PRESSED, g1))
	await _wait(3)
	# Attaching puts the cabinet's own layout on the actions (B moves from the numpad to
	# Ctrl), which clears a press still held from before: a player presses again, as they would.
	Input.action_release("RETRO_JOYPAD_B")
	Input.action_press("RETRO_JOYPAD_B")
	await _wait(3)
	_ok(g1.attached and (int(input.last_sent.get(0, 0)) & bit_b) != 0,
		"attach: attached, a pressed key reaches the core as player 1's button")
	_ok((int(input.last_sent.get(1, 0)) & bit_b) == 0, "attach: and only player 1's port hears it")
	Input.action_release("RETRO_JOYPAD_B")
	await _wait(3)
	_ok((int(input.last_sent.get(0, 0)) & bit_b) == 0, "attach: released, the button lets go")
	sys.is_powered_on = false
	await _wait(3)
	_ok(not g1.attached and not input.playing, "attach: switching the machine off lets go")
	# The panel is a picture of what reached the core: the caps sink and the stick leans.
	var cap := p1.find_child("Btn1", true, false) as Node3D
	var rest := cap.position
	p1.show_state(1 << ArcadeProfiles.BUTTON_BITS[0])
	_ok(cap.position.z < rest.z - 0.004, "attach: a held button's cap sinks into the deck")
	var other := p1.find_child("Btn2", true, false) as Node3D
	_ok(absf(other.position.z - (p1.find_child("Btn2", true, false) as Node3D).position.z) < 1e-6 and other.position.z > cap.position.z,
		"attach: and only that one")
	p1.show_state(0)
	_ok(is_equal_approx(cap.position.z, rest.z), "attach: and comes back up")
	p1.show_state(1 << ControllerBindings.JOYPAD_RIGHT)
	for i in 30:
		p1.tick(0.016)
	_ok(p1.stick_lean().x > 0.9, "attach: the stick leans to the right")
	await _clear()


# --- hold ----------------------------------------------------------------------

func _group_hold() -> void:
	var h := HoldToGrab.new()
	var thing := Node3D.new()
	add_child(thing)
	_ok(not h.is_active() and h.progress() == 0.0 and not h.advance(0.5, true), "hold: idle does nothing")
	h.begin(thing, 2.0)
	_ok(h.is_active() and h.progress() == 0.0, "hold: begins empty")
	_ok(not h.advance(0.9, true) and _near(h.progress(), 0.45), "hold: fills as the control stays down")
	_ok(not h.advance(0.9, false) and not h.is_active() and h.progress() == 0.0,
		"hold: letting go of the control starts it over")
	h.begin(thing, 2.0)
	h.advance(0.5, true)
	_ok(not h.advance(0.2, true, false) and h.is_active() and _near(h.progress(), 0.25),
		"hold: a flicker off the target waits, it does not reset")
	_ok(not h.advance(0.5, true, false) and not h.is_active(), "hold: but long enough off it gives up")
	h.begin(thing, 2.0)
	_ok(not h.advance(1.0, true) and not h.advance(0.9, true), "hold: not done just short of the time")
	_ok(h.advance(0.2, true) and h.finished_target == thing and not h.is_active(),
		"hold: done once, at the time, with the target to grab")
	_ok(not h.advance(1.0, true), "hold: and not done a second time")
	h.begin(thing, 2.0, true)
	h.advance(2.5, true)
	_ok(h.finished_ranged, "hold: it remembers whether it was a laser grab")
	thing.free()
	_ok(HoldToGrab.seconds_for(null) == 0.0 and HoldToGrab.seconds_for(Node3D.new()) == 0.0,
		"hold: ordinary objects are grabbed at once")
	var sys := await _cabinet("arcade")
	_ok(_near(HoldToGrab.seconds_for(sys), 1.0) and _near(sys.grab_hold_seconds(), 1.0),
		"hold: the cabinet asks for one second")
	var plain := SYSTEM_SCENE.instantiate() as Node3D
	plain.model_id = "placeholder"
	plain.systemid = "nes"
	plain.freeze = true
	plain.position = Vector3(6, 0, 0)
	add_child(plain)
	_spawned.append(plain)
	await _wait(6)
	_ok(plain.grab_hold_seconds() == 0.0, "hold: and an ordinary console does not")
	var ring := HoldRing.new()
	add_child(ring)
	_spawned.append(ring)
	ring.show_at(Vector3(0, 1, 0), 0.5)
	_ok(ring.visible, "hold: the VR ring shows while filling")
	ring.hide_ring()
	_ok(not ring.visible, "hold: and goes away")
	var reticle := Control.new()
	reticle.set_script(load("res://Scripts/Desktop/desktop_reticle.gd"))
	add_child(reticle)
	_spawned.append(reticle)
	await _wait(2)
	get_tree().call_group("desktop_reticle", "set_hold_progress", 0.6)
	_ok(_near(reticle.get_hold_progress(), 0.6), "hold: the desktop crosshair takes the progress")
	get_tree().call_group("desktop_reticle", "set_hold_progress", 0.0)
	_ok(reticle.get_hold_progress() == 0.0, "hold: and clears it")
	await _clear()


# --- panel ---------------------------------------------------------------------

func _group_panel() -> void:
	var sys := await _cabinet("arcade")
	var model := sys.get_model() as RetroSystemModelArcadeCabinet
	var size := Vector2(0.6, 0.5)
	var local: Variant = model.options_panel_anchor(size)
	_ok(local is Vector3 and absf((local as Vector3).x) < 0.01 and (local as Vector3).z > 0.47,
		"panel: the cabinet's options panel stands in front of it, in the middle, out past its control panel")
	_ok(local is Vector3 and absf((local as Vector3).y - 1.2) < 0.4, "panel: at eye height, not above a 1.8 m box")
	var world: Variant = sys.options_panel_anchor(size)
	_ok(world is Vector3 and (world as Vector3).distance_to(sys.global_transform * (local as Vector3)) < 0.001,
		"panel: and the system carries it into the world")
	sys.rotate_y(PI * 0.5)
	var turned: Variant = sys.options_panel_anchor(size)
	_ok(turned is Vector3 and (turned as Vector3).distance_to(world as Vector3) > 0.3,
		"panel: it follows the cabinet when it is turned")
	sys.rotate_y(-PI * 0.5)
	var cam := Node3D.new()
	add_child(cam)
	_spawned.append(cam)
	sys._options_panel.show_for(sys, cam)
	await _wait(3)
	_ok(sys._options_panel._anchor().distance_to(sys.options_panel_anchor(sys._options_panel._viewport_node.screen_size) as Vector3) < 0.001,
		"panel: the options panel itself is placed there")
	sys._options_panel.hide_panel()
	var plain := SYSTEM_SCENE.instantiate() as Node3D
	plain.model_id = "placeholder"
	plain.systemid = "nes"
	plain.freeze = true
	plain.position = Vector3(6, 0, 0)
	add_child(plain)
	_spawned.append(plain)
	await _wait(6)
	_ok(plain.options_panel_anchor(size) == null, "panel: other machines keep it over their top")

	# Notices float in front of the monitor, PARALLEL to it, detached from the geometry.
	var spot: Variant = sys.toast_anchor_world()
	var screen_node := model.get_builtin_screen()
	_ok(spot is Transform3D and model.to_local((spot as Transform3D).origin).z > 0.47 + 0.05,
		"panel: a notice floats well clear of the control panel, in front of the screen")
	_ok(spot is Transform3D and (spot as Transform3D).basis.z.dot(screen_node.global_transform.basis.z.normalized()) > 0.999,
		"panel: and parallel to the monitor, which is tilted back")
	var mt: AchievementToast = sys._machine_toast()
	mt._place()
	_ok(mt.global_position.distance_to((spot as Transform3D).origin) < 0.001, "panel: the machine's notice is placed there")
	_ok(mt.global_transform.basis.z.dot((spot as Transform3D).basis.z) > 0.999, "panel: parallel to the screen")
	var st: AchievementToast = sys._screen_toast()
	st._place()
	_ok(st != null and st.global_position.distance_to((spot as Transform3D).origin) < 0.001,
		"panel: and so is the one over its screen")
	_ok(plain.toast_anchor_world() == null, "panel: other machines keep their notices where they were")

	# A long notice (a refused game quotes the core, the files it wants, where they go) is shown WHOLE:
	# the card grows with the message instead of cutting it off at 132 px (Quest, 2026-10-21).
	_ok(is_equal_approx(AchievementToast.height_for("Could not start", "Short.", false), AchievementToast.PANEL_H),
		"toast: a short message keeps the standard card")
	var long_text := "This core refused the game.\n"
	for i in 4:
		long_text += "daphne-libretro: In retro_load_game, path is: /sdcard/Android/data/com.xenu.retroxr.side/files/roms/daphne/lair.zip\n"
	var bottom_before := mt.global_position.y - AchievementToast.PANEL_H * 0.5 / AchievementToast.PIXELS_PER_METRE
	mt.show_notice("Arcade (Daphne)", "Could not start", long_text)
	await _wait(4)
	_ok(mt._panel_h > AchievementToast.PANEL_H + 50.0, "toast: a long notice makes the card taller (%.0f px)" % mt._panel_h)
	_ok(absf(mt._viewport.viewport_size.y - mt._panel_h) < 0.5
		and absf(mt._viewport.screen_size.y * AchievementToast.PIXELS_PER_METRE - mt._panel_h) < 0.5,
		"toast: the viewport and the quad are that tall")
	var text_h := 0.0
	for label in mt._root.find_children("*", "Label", true, false):
		text_h += (label as Label).get_minimum_size().y
	_ok(text_h + 30.0 <= mt._panel_h + 1.0, "toast: and the text fits in it (%.0f of %.0f px)" % [text_h, mt._panel_h])
	var bottom_after := mt.global_position.y - mt._panel_h * 0.5 / AchievementToast.PIXELS_PER_METRE
	_ok(absf(bottom_after - bottom_before) < 0.02, "toast: it grows upward, its bottom edge stays where it was")
	_ok(AchievementToast.dwell_for(10) == AchievementToast.DWELL and AchievementToast.dwell_for(500) > AchievementToast.DWELL,
		"toast: a longer message stays up longer")

	# The System tab picks the core THIS machine runs.
	var ui := preload("res://Scenes/UI/core_options_2d.tscn").instantiate() as CoreOptions2D
	add_child(ui)
	_spawned.append(ui)
	await _wait(3)
	var picked := []
	ui.core_selected.connect(func(c: String) -> void: picked.append(c))
	ui.populate_cores([], "", "")
	_ok(ui._core_picker == null, "panel: no installed core, no picker")
	ui.populate_cores([{"core_name": "mame", "label": "MAME"}, {"core_name": "mame2003_plus", "label": "MAME 2003-Plus"}],
		"", "mame")
	_ok(ui._core_picker != null, "panel: with cores installed the System tab offers them")
	ui._core_picker.item_selected.emit("mame2003_plus")
	_ok(picked == ["mame2003_plus"], "panel: and picking one says which")
	ui._core_picker.item_selected.emit("")
	_ok(picked == ["mame2003_plus", ""], "panel: Default is the empty choice")
	sys.core_name = ""
	sys.set_core_choice("mame2003_plus")
	_ok(sys.core_name == "mame2003_plus", "panel: the machine takes the core it was given")
	var sp := ScenePersistence.new("arcade_tests")
	var objects: Array[Dictionary] = sp._collect_objects(self)
	var entry := {}
	for o in objects:
		if o.get("type") == "system" and o.get("systemid") == "arcade":
			entry = o
	_ok(str(entry.get("core_name", "")) == "mame2003_plus", "panel: the pick is saved with the room")
	_ok(entry.get("bay") != null, "panel: and the bay clipped into the cabinet is saved with it")
	# The cabinet and its bay, as the room keeps them: the bay is an object of its own now.
	var keep: Array[Dictionary] = []
	for o in objects:
		if o.get("type") == "system" or str(o.get("type", "")).begins_with("arcade_bay_"):
			keep.append(o)
	await _clear()
	var made := sp.instantiate_objects(self, keep)
	var back: Node = null
	for k in made:
		if made[k] is RetroSystem:
			back = made[k]
			_spawned.append(back)
	_ok(back != null and back.core_name == "mame2003_plus", "panel: and comes back with it")
	await _clear()


# --- art -----------------------------------------------------------------------

func _group_art() -> void:
	# A laid-flat box (back, spine, front): the front is its right-hand end.
	var wrap := Image.create(1090, 680, false, Image.FORMAT_RGBA8)
	wrap.fill(Color(0, 1, 0))
	for x in range(593, 1090):
		for y in 680:
			wrap.set_pixel(x, y, Color(1, 0, 0))
	var cover := ArcadeProfiles.front_cover(wrap)
	_ok(cover.get_height() == 680 and cover.get_width() > 440 and cover.get_width() < 560,
		"art: the front is cut out of a laid-flat box (%dx%d)" % [cover.get_width(), cover.get_height()])
	_ok(cover.get_pixel(5, 5) == Color(1, 0, 0) and cover.get_pixel(cover.get_width() - 5, 675) == Color(1, 0, 0),
		"art: and it is the right-hand end, not the blank back")
	var single := Image.create(300, 420, false, Image.FORMAT_RGBA8)
	_ok(ArcadeProfiles.front_cover(single) == single, "art: a box image that is already a cover is left whole")
	var cabinet := Image.create(517, 999, false, Image.FORMAT_RGBA8)
	_ok(ArcadeProfiles.board_art(wrap, cabinet).get_width() < 600, "art: with a box image the sticker takes the cover")
	_ok(ArcadeProfiles.board_art(null, cabinet) == cabinet, "art: with no box image, the scraped label")
	_ok(ArcadeProfiles.board_art(null, null) == null, "art: and with neither, nothing (the title is printed)")
	_ok(ScreenscraperSystems.is_arcade_systemeid(ScreenscraperSystems.get_systemeid("mame")),
		"art: the scraper knows MAME's system as arcade")
	_ok(not ScreenscraperSystems.is_arcade_systemeid(ScreenscraperSystems.get_systemeid("nes")),
		"art: and not the NES")
	_ok(not ScreenscraperSystems.is_arcade_systemeid(0) and not ScreenscraperSystems.is_arcade_systemeid(-1),
		"art: and no system at all is not arcade")
	# Cores a cabinet can run: either tile's core, and the "arcade"-filed ones.
	_ok(RetroSystem.core_serves_machine(["mame"], "mame") and RetroSystem.core_serves_machine(["fbneo"], "mame"),
		"cores: a MAME cabinet offers FBNeo's core too")
	_ok(RetroSystem.core_serves_machine(["arcade"], "fbneo"), "cores: and the cores filed under plain arcade")
	_ok(not RetroSystem.core_serves_machine(["nes"], "mame"), "cores: but not a console's")
	_ok(RetroSystem.core_serves_machine(["nes"], "nes") and not RetroSystem.core_serves_machine(["fbneo"], "nes"),
		"cores: and any other machine keeps its own system's cores only")
	# Every arcade core the libretro buildbot publishes for Android (arm64-v8a, read 2026-10-21) is one
	# the app knows by its Android file name and files under the arcade cabinet.
	var droid := PackedStringArray(["_libretro_android"])
	var db := CoreInfoDatabase.shared()
	for cn: String in ["fbalpha", "fbalpha2012", "fbalpha2012_cps1", "fbalpha2012_cps2", "fbalpha2012_cps3",
			"fbalpha2012_neogeo", "fbneo", "hbmame", "mame2000", "mame2003", "mame2003_midway",
			"mame2003_plus", "mame2010", "mame2015", "mame2016", "mamearcade"]:
		_ok(CoreDownloadManager.core_name_from_lib_filename(cn + "_libretro_android.so", droid, ".so") == cn,
			"android cores: %s's library file is read back as its name" % cn)
		var sids := CoreInfoDatabase.systemids_of(db.get_by_core_name(cn))
		_ok(RetroSystem.core_serves_machine(sids, "arcade"),
			"android cores: %s is an arcade core (%s)" % [cn, str(sids)])


# --- seat ----------------------------------------------------------------------

func _group_seat() -> void:
	var sys := await _cabinet("arcade")
	var model := sys.get_model() as RetroSystemModelArcadeCabinet
	var slot := _slot_of(sys)
	model.set_lid_angle_deg(90.0)
	var cart := CART_SCENE.instantiate() as Node3D
	cart.systemid = "arcade"
	cart.rom_path = "/tmp/arcade_test_board.zip"
	cart.position = Vector3(0, 3, 0)
	cart.freeze = true
	add_child(cart)
	_spawned.append(cart)
	await _wait(8)
	slot.pick_up_object(cart)
	await _wait(6)
	_ok(sys.rom_path == "/tmp/arcade_test_board.zip", "seat: the board in the bay is the machine's game")
	_ok(cart.global_position.distance_to(_seat_of(model).global_position) < 0.02,
		"seat: and it stands in the socket, comb down")
	_ok((cart.global_transform.basis.y).dot(Vector3.UP) > 0.99 and (cart.global_transform.basis.z).dot(Vector3.BACK) > 0.99,
		"seat: connector down, label to the front")
	slot.drop_object()
	await _wait(6)
	_ok(sys.rom_path.is_empty(), "seat: pulling the board takes the game away")
	await _clear()


# --- card ----------------------------------------------------------------------

func _group_card() -> void:
	for sid in ["arcade"]:
		var items := SpawnCatalog.items_for(sid)
		var labels: Array = items.map(func(i: Dictionary) -> String: return str(i.get("label", "")))
		var models: Array = items.map(func(i: Dictionary) -> String: return str(i.get("model_id", "")))
		_ok(models.has(MODEL_ID), "card: the %s card offers the cabinet" % sid)
		_ok(not labels.has("Primitive System"), "card: and no imaginary box beside it")
		_ok(not labels.has("Composite Cable"), "card: and no video lead: the monitor is part of it")
		_ok(labels.has("Primitive Controller"), "card: a pad is offered, for the front sockets")
		_ok(labels.has("Light Gun"), "card: and a gun")
	var sys := await _cabinet("arcade")
	_ok(not sys.spawns_on_floor(), "card: a cabinet is handed to the hand that spawned it, and the player stands it")
	var pad := PAD_SCENE.instantiate() as Node3D
	pad.position = Vector3(0, 3, 0)
	add_child(pad)
	_spawned.append(pad)
	await _wait(4)
	_ok(not pad.has_method("spawns_on_floor"), "card: while a pad still goes to the hand")
	await _clear()


# --- ports ---------------------------------------------------------------------

func _group_ports() -> void:
	var sys := await _cabinet("arcade")
	var model := sys.get_model() as RetroSystemModelArcadeCabinet
	var sockets := model.modules_of_kind(ArcadeProfiles.KIND_SOCKETS)[0] as ArcadeSocketModule
	_ok(sockets.seat_count() == 2, "ports: two seats")
	var zones: Array = []
	for i in 4:
		zones.append(sys.get_node("ControllerPort%d" % (i + 1)))
	for i in 2:
		var seat := sockets.find_child("PortSeat%d" % (i + 1), true, false) as Node3D
		_ok((zones[i] as Node3D).global_position.distance_to(seat.global_position) < 0.001,
			"ports: zone %d is on its seat" % (i + 1))
		_ok((zones[i] as Node3D).visible and zones[i].enabled, "ports: and live")
	_ok(not (zones[2] as Node3D).visible and not zones[2].enabled and not (zones[3] as Node3D).visible,
		"ports: the other two are gone")
	_ok(model.arcade_input() != null, "ports: input is there")
	# Who owns a port: a controller seated in one silences that player's panel.
	var states: Array = []
	for p in 2:
		var owned: bool = p < sys.get_port_controllers().size() and sys.get_port_controllers()[p] != null
		states.append(ArcadeInputState.panel_speaks(owned))
	_ok(states == [true, true], "ports: with nothing plugged in both panels speak")
	await _clear()

	# A pad in the first socket takes that port: the panel of player 1 goes quiet while
	# player 2's keeps speaking. The plug is the pad's own, on its cord.
	var cab := await _cabinet("arcade")
	var input := (cab.get_model() as RetroSystemModelArcadeCabinet).arcade_input()
	cab.is_powered_on = true
	await _wait(6)
	_ok(input.last_sent.has(0) and input.last_sent.has(1), "ports: a running cabinet speaks for both players")
	var pad := PAD_SCENE.instantiate() as Node3D
	pad.systemid = "arcade"
	pad.position = Vector3(2, 2, 0)
	add_child(pad)
	_spawned.append(pad)
	await _wait(30)
	var plug := get_tree().current_scene.find_child("ControllerPlug", true, false) as Node3D
	if plug != null and is_instance_valid(plug.get_parent()):
		_spawned.append(plug.get_parent())
	_ok(plug != null, "ports: the pad has a plug on its cord")
	if plug != null:
		var zone := cab.get_node("ControllerPort1") as XRToolsSnapZone
		zone.pick_up_object(plug)
		await _wait(30)
		_ok(cab.get_port_controllers()[0] != null, "ports: the pad is the machine's player 1")
		input.last_sent.clear()
		await _wait(6)
		_ok(not input.last_sent.has(0), "ports: so the cabinet's own panel no longer speaks for it")
		_ok(input.last_sent.has(1), "ports: while player 2's still does")
	cab.is_powered_on = false
	await _clear()


# --- coin ----------------------------------------------------------------------

func _group_coin() -> void:
	var sys := await _cabinet("arcade")
	var model := sys.get_model() as RetroSystemModelArcadeCabinet
	var door := model.modules_of_kind(ArcadeProfiles.KIND_COIN)[1] as ArcadeCoinModule
	var landed := []
	door.coin_inserted.connect(func(p: int) -> void: landed.append(p))
	_ok(door.player == 1, "coin: the second door is player 2's")
	# A loose token turns under its own weight: Jolt swaps an inertia it cannot invert for a metre ball's (inverse 312.5 at 8 g),
	# and a token so heavy to turn stood on its rim wherever it landed.
	var loose := ArcadeToken.make(Transform3D(Basis.IDENTITY, Vector3(5, 1, 5)), self)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var inv := PhysicsServer3D.body_get_direct_state(loose.get_rid()).inverse_inertia
	_ok(inv.x > 1.0e5 and inv.y > 1.0e5, "coin: a loose token has a coin's inertia, not Jolt's fallback (inverse %s)" % inv)
	loose.queue_free()
	door.insert_coin()
	_ok(landed.is_empty() and door.in_flight == 1, "coin: a coin is in the air, not yet in the box")
	_ok(door.find_child("Coin", false, false) != null, "coin: it is a plain mesh")
	_ok(not door.find_child("Coin", false, false).is_in_group("spawned"), "coin: never a saved object")
	await get_tree().create_timer(ArcadeCoinModule.FLY_MAX + ArcadeCoinModule.SLIDE_SECONDS + 0.02).timeout
	_ok(landed.is_empty() and door.in_flight == 1 and door.find_child("Coin", false, false) == null,
		"coin: through the slot and out of sight, it is not counted until it lands in the box")
	await get_tree().create_timer(ArcadeCoinModule.DROP_SECONDS + 0.2).timeout
	_ok(landed == [1] and door.in_flight == 0, "coin: it lands, and only then is the credit said")
	_ok(door.find_child("Coin", false, false) == null, "coin: and the mesh is gone")
	var wav := ArcadeCoinModule.clink()
	_ok(wav.data.size() > 4000 and wav == ArcadeCoinModule.clink(), "coin: the coin clink is shared")
	_ok(ArcadeCoinModule.scrape().data.size() > 1000 and ArcadeCoinModule.scrape() == ArcadeCoinModule.scrape()
		and ArcadeCoinModule.clunk().data.size() > 4000 and ArcadeCoinModule.clunk() == ArcadeCoinModule.clunk(),
		"coin: the scrape and the clunk are shared")
	# The slot: not a button. A token goes in on edge, in the plane of the way in and the slot's long side.
	var slot := door.find_child("CoinSlot", true, false) as ArcadeCoinSlot
	_ok(slot != null and door.find_child("CoinSpawn", true, false) == null
		and door.find_child("CoinDrop", true, false) == null, "coin: the slot is an ArcadeCoinSlot, and no markers")
	var into := slot.insert_dir_world()
	var sb := slot.slot_basis()
	_ok(absf(sb.y.dot(into)) < 0.001 and absf(sb.x.dot(into)) < 0.001 and into.dot(sb.z.normalized()) > 0.999,
		"coin: edge-on in the slot: its face across the way in (%s, in %s)" % [str(sb.y), str(into)])
	_ok(slot.mouth().distance_to(slot.global_position - into * 0.015) < 0.0001, "coin: the mouth is just out from the slot")
	# A token from where a hand had it starts there, and slides in.
	var at := Transform3D(sb, slot.mouth() + Vector3(0.0, 0.0, 0.001))
	door.insert_coin_from(at, true)
	var flying := door.find_child("Coin", false, false) as Node3D
	_ok(flying != null and flying.global_position.distance_to(at.origin) < 0.002, "coin: a token from a hand starts where the hand had it")
	await get_tree().create_timer(ArcadeCoinModule.SLIDE_SECONDS + ArcadeCoinModule.DROP_SECONDS + 0.1).timeout
	_ok(landed.size() == 2, "coin: and goes in without a flight (%d credits)" % landed.size())
	# In the hand: the hand's frame far out, the slot's at it.
	var hand := Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, -0.4)
	var far := ArcadeCoinSlot.held_coin_pose(slot.global_position + Vector3(0, 0.3, 0.3), hand, slot.global_position, sb)
	var near := ArcadeCoinSlot.held_coin_pose(slot.global_position + into * -0.01, hand, slot.global_position, sb)
	_ok(far.basis.y.dot(hand.x) > 0.999, "coin: far from the slot a token lies in the hand, face across it")
	_ok(near.basis.y.dot(sb.y) > 0.999 and near.basis.x.dot(sb.x) > 0.999, "coin: at the slot it stands in the slot's line")
	# One push is one coin: the fingertip that pushed it in and stays there through the refill does not put in a second.
	var hid := 424242
	var out_at := slot.mouth() - into * 0.03
	var in_box := slot.mouth() - into * 0.008
	var past := slot.mouth() + into * 0.004
	_ok(not slot.hand_step(hid, out_at, true), "coin: a token held out in front of the slot is not in")
	_ok(slot.hand_step(hid, in_box, true), "coin: pushed into the slot's box it goes in")
	_ok(not slot.hand_step(hid, past, false), "coin: the hand is empty while it refills")
	_ok(not slot.hand_step(hid, past, true), "coin: a fingertip left in the slot through the refill is not a second coin")
	slot.hand_step(hid, out_at, true)
	_ok(slot.hand_step(hid, in_box, true), "coin: drawn back and pushed in again, it is another")
	# (The coins above rolled out of a cabinet that is off: let the cup empty before counting it.)
	await get_tree().create_timer(ArcadeCoinModule.RETURN_FALL_SECONDS + ArcadeCoinModule.RETURN_REST_SECONDS + 0.1).timeout
	# Through the input: with the machine off a coin is not held for the core.
	var input := model.arcade_input()
	sys.is_powered_on = false
	var lying := door.returned
	door.insert_coin()
	await get_tree().create_timer(ArcadeCoinModule.CREDIT_SECONDS + 0.2).timeout
	_ok(not input.last_sent.has(1), "coin: a switched-off cabinet sends nothing")
	_ok(door.returned == lying + 1, "coin: it rolls out into the return cup instead")
	# A cabinet whose game is up: the suite's frame counter says the boot is through.
	input.frame_override = 0
	sys.is_powered_on = true
	await get_tree().process_frame
	await get_tree().process_frame
	input.frame_override = input.wait_frames()
	door.insert_coin()
	var bit_seen := false
	var until := Time.get_ticks_msec() + int((ArcadeCoinModule.CREDIT_SECONDS + 0.3) * 1000.0)
	while Time.get_ticks_msec() < until and not bit_seen:
		await get_tree().process_frame
		bit_seen = input.last_sent.has(1) and (int(input.last_sent[1]) & (1 << ArcadeProfiles.COIN_BIT)) != 0
	_ok(bit_seen,
		"coin: a coin into a running cabinet is the coin bit on its player's port")
	await get_tree().create_timer(0.3).timeout
	_ok((int(input.last_sent[1]) & (1 << ArcadeProfiles.COIN_BIT)) == 0, "coin: and the bit is let go")
	_ok(not input.last_sent.has(2), "coin: nobody else's port was touched")
	sys.is_powered_on = false
	await _clear()


# --- restore -------------------------------------------------------------------

## The room is saved with a cabinet that has a board in its bay, the door open and a pad in
## a front socket, and loaded the way the app loads one: the ASYNC restore, which is what
## the loading overlay waits on. It has to FINISH (a script error or a wait that never ends
## here is the overlay stuck at "RESTORING OBJECTS 9 / 9"), and bring everything back.
func _group_restore() -> void:
	var sys := await _cabinet("arcade")
	var model := sys.get_model() as RetroSystemModelArcadeCabinet
	model.set_lid_angle_deg(90.0)
	var cart := CART_SCENE.instantiate() as Node3D
	cart.systemid = "arcade"
	cart.rom_path = "/tmp/arcade_restore_board.zip"
	cart.game_label = "RESTORE ME"
	cart.position = Vector3(0, 3, 0)
	cart.freeze = true
	add_child(cart)
	cart.add_to_group("spawned")
	_spawned.append(cart)
	await _wait(8)
	_slot_of(sys).pick_up_object(cart)
	await _wait(6)
	var pad := PAD_SCENE.instantiate() as Node3D
	pad.systemid = "arcade"
	pad.position = Vector3(3, 2, 0)
	add_child(pad)
	pad.add_to_group("spawned")
	_spawned.append(pad)
	await _wait(30)
	var sp := ScenePersistence.new("arcade_tests")
	var objects: Array[Dictionary] = sp._collect_objects(self)
	_ok(objects.size() >= 2, "restore: the room saved with %d objects" % objects.size())
	await _clear()
	var finished := [false]
	var progress := []
	sp.restore_progress.connect(func(d: int, t: int) -> void: progress.append([d, t]))
	var run := func() -> void:
		await sp.instantiate_objects_async(self, objects)
		finished[0] = true
	run.call()
	var waited := 0
	while not finished[0] and waited < 600:
		await get_tree().process_frame
		waited += 1
	_ok(finished[0], "restore: the async restore FINISHES (%d frames)" % waited)
	_ok(not progress.is_empty() and progress[-1][0] == progress[-1][1],
		"restore: and reports every object, last %s" % [progress[-1] if not progress.is_empty() else "none"])
	await _wait(10)
	var back: Node = null
	for n in get_children():
		if n is RetroSystem:
			back = n
			_spawned.append(n)
		elif n is RetroController or n is RetroCartridge:
			_spawned.append(n)
	_ok(back != null, "restore: the cabinet is back")
	if back != null:
		var m2 := back.get_model() as RetroSystemModelArcadeCabinet
		_ok(m2 != null and m2.is_lid_open(), "restore: with its door as it was left")
		_ok(back.rom_path == "/tmp/arcade_restore_board.zip", "restore: and the board in its bay (%s)" % back.rom_path)
	await _clear()


# --- keep ----------------------------------------------------------------------

func _group_keep() -> void:
	var sys := await _cabinet("arcade")
	var model := sys.get_model() as RetroSystemModelArcadeCabinet
	model.set_lid_angle_deg(90.0)
	var sp := ScenePersistence.new("arcade_tests")
	var objects: Array[Dictionary] = sp._collect_objects(self)
	var entry := {}
	for o in objects:
		if o.get("type") == "system":
			entry = o
	_ok(str(entry.get("model_id", "")) == MODEL_ID, "keep: the saved cabinet names its hardware")
	_ok(_near(float(entry.get("lid_angle", -1.0)), 90.0, 0.01), "keep: and how far its door stands open")
	_ok(entry.get("bay") != null, "keep: and the bay clipped into it")
	# The cabinet and its bay, as the room keeps them: the bay is an object of its own now.
	var keep: Array[Dictionary] = []
	for o in objects:
		if o.get("type") == "system" or str(o.get("type", "")).begins_with("arcade_bay_"):
			keep.append(o)
	await _clear()
	var made := sp.instantiate_objects(self, keep)
	var back: Node = null
	for k in made:
		if made[k] is RetroSystem:
			back = made[k]
			_spawned.append(back)
	_ok(back != null, "keep: the room brings a system back")
	if back != null:
		await _wait(6)
		var m2 := back.get_model() as RetroSystemModelArcadeCabinet
		_ok(m2 != null and str(back.model_id) == MODEL_ID, "keep: wearing the cabinet")
		_ok(m2 != null and m2.is_lid_open() and _near(m2.get_lid_angle_deg(), 90.0, 0.01),
			"keep: with its door as it was left")
		_ok(_slot_of(back).enabled, "keep: and the bay open to a board")
	await _clear()


# --- perf ----------------------------------------------------------------------
# Work a cabinet does for nothing, taken away (DevTools/perf/arcade_scale_probe measures it): each case
# is one of those savings AND what must still happen, so removing the work cannot remove the effect.

func _box_at(parent: Node, size: float, scale_by: float = 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * size
	mi.mesh = bm
	mi.scale = Vector3.ONE * scale_by
	parent.add_child(mi)
	return mi


func _group_perf() -> void:
	# Small parts cast no shadow; the shell's big parts keep theirs; size is the size AS IT STANDS.
	var holder := Node3D.new()
	add_child(holder)
	var small := _box_at(holder, 0.03)
	var big := _box_at(holder, 0.50)
	var scaled_up := _box_at(holder, 0.05, 4.0)
	var scaled_down := _box_at(holder, 0.50, 0.1)
	var already := _box_at(holder, 0.03)
	already.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var turned := ArcadeShadowBudget.trim(holder)
	_ok(small.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "perf: a 3 cm part casts no shadow")
	_ok(big.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "perf: a 50 cm part keeps its shadow")
	_ok(scaled_up.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
		"perf: a 5 cm mesh scaled to 20 cm is judged at 20 cm, and keeps it")
	_ok(scaled_down.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"perf: a 50 cm mesh scaled to 5 cm is judged at 5 cm")
	_ok(turned == 2, "perf: it says how many it turned off (%d)" % turned)
	_ok(ArcadeShadowBudget.trim(holder) == 0, "perf: and a second pass has nothing left to do")
	holder.queue_free()

	# The real thing: a cabinet's buttons and stick have no shadow, its shell still has.
	var sys := await _cabinet("arcade")
	var model := sys.get_model() as RetroSystemModelArcadeCabinet
	var ball := model.find_child("StickBall", true, false) as MeshInstance3D
	_ok(ball != null and ball.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"perf: the cabinet's stick ball casts no shadow")
	var casters := 0
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh != null and mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and mi.is_visible_in_tree():
			casters += 1
	_ok(casters > 5, "perf: but the shell and the deck still cast theirs (%d)" % casters)
	var bay: ArcadeBayUnit = sys.get_bay()
	var bay_casters := 0
	var bay_small := 0
	for n in bay.find_children("*", "MeshInstance3D", true, false):
		var mi2 := n as MeshInstance3D
		if mi2.mesh == null or mi2.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			continue
		bay_casters += 1
		var sz := (mi2.global_transform * mi2.get_aabb()).size
		if maxf(sz.x, maxf(sz.y, sz.z)) < ArcadeShadowBudget.SMALL:
			bay_small += 1
	_ok(bay_small == 0 and bay_casters > 0, "perf: the bay keeps shadows only on its large parts (%d, %d small)" % [bay_casters, bay_small])

	# A panel redraws only when what it shows changes.
	var p1 := model.modules_of_kind(ArcadeProfiles.KIND_STICK_BUTTONS)[0] as ArcadeControlModule
	var cap := p1.find_child("Btn1", true, false) as Node3D
	var rest := cap.position
	p1.show_state(0)
	cap.position = rest + Vector3(0, 0, 0.5)         # a mark: a redraw would put it back
	p1.show_state(0)
	_ok(is_equal_approx(cap.position.z, rest.z + 0.5), "perf: the same mask is not drawn again")
	p1.show_state(1 << ArcadeProfiles.BUTTON_BITS[0])
	_ok(cap.position.z < rest.z, "perf: a different one is")
	p1.show_state(0)
	_ok(is_equal_approx(cap.position.z, rest.z), "perf: and the next one too")
	# The stick settles EXACTLY and then stops writing.
	p1.show_state(1 << ControllerBindings.JOYPAD_RIGHT)
	for i in 80:
		p1.tick(0.016)
	_ok(p1.stick_lean() == Vector2(1, 0), "perf: the stick settles exactly on its lean (%s)" % str(p1.stick_lean()))
	var pivot := p1.find_child("StickPivot", true, false) as Node3D
	var shown := pivot.basis
	pivot.basis = Basis.IDENTITY                      # a mark: a rewrite would put the lean back
	p1.tick(0.016)
	_ok(pivot.basis == Basis.IDENTITY, "perf: a settled stick is not rewritten")
	p1.show_state(0)
	p1.tick(0.016)
	_ok(pivot.basis != Basis.IDENTITY and pivot.basis != shown, "perf: until the lean changes again")

	# The core is told an input once, and told afresh after a restart.
	var input := model.arcade_input()
	var g1 := p1.grip()
	sys.is_powered_on = true
	await _wait(3)
	g1.pointer_event(_event(XRToolsPointerEvent.Type.PRESSED, g1))
	await _wait(2)
	Input.action_release("RETRO_JOYPAD_B")
	Input.action_press("RETRO_JOYPAD_B")
	await _wait(3)
	var bit_b := 1 << ControllerBindings.JOYPAD_B
	_ok((int(input._heard_mask.get(0, 0)) & bit_b) != 0, "perf: what the core heard is kept (the B button)")
	_ok((int(input.last_sent.get(0, 0)) & bit_b) != 0, "perf: and what was sent still says so every frame")
	Input.action_release("RETRO_JOYPAD_B")
	await _wait(3)
	_ok((int(input._heard_mask.get(0, 0)) & bit_b) == 0, "perf: released, the core is told")
	sys.is_powered_on = false
	await _wait(3)
	_ok(input._heard_mask.is_empty(), "perf: switched off, nothing is remembered: a restart is told afresh")
	await _clear()


# --- game ----------------------------------------------------------------------

## What FBNeo published for dino (DevTools/cores/arcade_descriptors_probe, measured 2026-10-22), player 1 only:
## the game's own words and exactly the pad ids it reads.
func _fbneo_dino() -> Array:
	var rows: Array = []
	for port in 2:
		for d: Array in [[2, "Coin"], [3, "Start"], [4, "Up"], [5, "Down"], [6, "Left"], [7, "Right"],
				[0, "Attack"], [8, "Jump"]]:
			rows.append({"port": port, "device": 1, "index": 0, "id": d[0], "description": d[1]})
	return rows


## What the MAME core publishes for every game: the whole RetroPad under generic names.
func _mame_generic() -> Array:
	var rows: Array = []
	for port in 2:
		for id in 16:
			rows.append({"port": port, "device": 1, "index": 0, "id": id, "description": "Button %d" % id})
	return rows


## Every shooter the cabinet has to become one for, by romset: [form, foot pedal]. Some are light guns in MAME's own list; the others
## (Time Crisis 3 and 4, Vampire Night, House of the Dead III and 4, Ghost Squad, Ninja Assault, Alien3, Jurassic Park, Gunblade NY...)
## it files as a joystick panel, analog sticks or no controls at all, and the generator's curated list turns them into guns.
const _SHOOTERS := {
	"timecris": ["gun", true], "timecrs2": ["gun", true], "timecrs3": ["gun", true], "timecrs4": ["gun", true],
	"crszone": ["gun", true], "vnight": ["gun", false], "ptblank": ["gun", false], "ptblank2": ["gun", false],
	"ptblank3": ["gun", false], "gunbuletw": ["gun", false], "sgunner": ["gun", false], "sgunner2": ["gun", false],
	"hotd": ["gun", false], "hotd2": ["gun", false], "hotd3": ["gun", false], "hotd4": ["gun", false],
	"hotdex": ["gun", false], "vcop": ["gun", false], "vcop2": ["gun", false], "vcop3": ["gun", true],
	"ghostsqu": ["gun", false], "ghostsev": ["gun", false], "letsgoju": ["gun", false], "primevah": ["gun", false],
	"ninjaslt": ["gun", false], "gunsur2": ["gun", false], "deathcox": ["gun", false], "confmiss": ["gun", false],
	"lupinsho": ["gun", false], "sprtshot": ["gun", false], "claychal": ["gun", false], "xtrmhunt": ["gun", false],
	"xtrmhnt2": ["gun", false], "lethalen": ["gun", false], "le2": ["gun", false], "area51": ["gun", false],
	"maxforce": ["gun", false], "jpark3": ["gun", false], "p9112": ["gun", false], "bang": ["gun", false],
	"bbh": ["gun", false], "deerhunt": ["gun", false], "turkhunt": ["gun", false], "cryptklr": ["gun", false],
	"opwolf3": ["gun", false], "duckhunt": ["gun", false], "wcombat": ["gun", false], "wcombatu": ["gun", false],
	"opwolf": ["gunm", false], "othunder": ["gunm", false], "term2": ["gunm", false], "revx": ["gunm", false],
	"bbusters": ["gunm", false], "bbust2": ["gunm", false], "mechatt": ["gunm", false], "spacegun": ["gunm", false],
	"loffire": ["gunm", false], "lostwsga": ["gunm", false], "dragngun": ["gunm", false], "gunblade": ["gunm", false],
	"alien3": ["gunm", false], "jpark": ["gunm", false], "rchase2": ["gunm", false], "oceanhun": ["gunm", false],
	"rchase": ["gunm", false], "gunbustr": ["gunm", false], "lghost": ["gunm", false],
	"sscope": ["rifle", false], "sscope2": ["rifle", false], "sscopex": ["rifle", false], "sscopefh": ["rifle", false],
	"golgo13": ["rifle", false],
}


func _group_game_profile() -> void:
	_ok(ArcadeGameProfile.table_size() > 20000, "game: the table holds the arcade romsets (%d)" % ArcadeGameProfile.table_size())
	var sf2 := ArcadeGameProfile.for_romset("sf2")
	_ok(sf2.known and sf2.players == 2 and sf2.coins == 2 and sf2.buttons == 6 and sf2.ways == 8 and sf2.has_kind("joy"),
		"game: Street Fighter II is 2 players, 2 coins, 6 buttons, an 8-way stick (%s)" % sf2.summary())
	var dino := ArcadeGameProfile.for_romset("dino")
	_ok(dino.buttons == 2 and dino.players == 3, "game: Cadillacs and Dinosaurs has 2 buttons and 3 players")
	_ok(ArcadeGameProfile.for_romset("hotd2").is_gun() and ArcadeGameProfile.for_romset("ptblank").is_gun(),
		"game: the light-gun games are guns")
	_ok(ArcadeGameProfile.for_romset("daytona").is_driving() and ArcadeGameProfile.for_romset("outrun").is_driving(),
		"game: a paddle with a pedal is a driving game")
	_ok(not sf2.is_driving() and not sf2.is_gun(), "game: and a fighter is neither")
	var pong := ArcadeGameProfile.for_romset("pong")
	_ok(pong.coins == 1 and pong.buttons == 0 and pong.has_kind("paddle") and pong.stick_visible(),
		"game: Pong has one coin, no buttons and keeps the stick (left and right steer a paddle)")
	_ok(not ArcadeGameProfile.for_romset("hotd2").stick_visible(), "game: a gun game has no stick on the panel")
	# What the cabinet looked like, from the table's attributes.
	var P := ArcadeGameProfile
	_ok(P.for_romset("kurikint").alternating() and not sf2.alternating(),
		"game: Kuri Kinton's upright had ONE panel the two players took turns on; Street Fighter II has two")
	var pac := P.for_romset("pacman")
	_ok(pac.is_vertical() and pac.rotation() in [90, 270] and pac.alternating() and pac.monitor_inches() == 19,
		"game: Pac-Man's monitor stood on its side, a 19-inch tube, one panel for both players")
	_ok(not sf2.is_vertical() and sf2.monitor_inches() == 25 and sf2.screens() == 1, "game: Street Fighter II's lay flat, 25 inches, one screen")
	var scope := P.for_romset("sscope")
	_ok(scope.form() == P.FORM_RIFLE and scope.screens() == 2 and scope.is_gun() and not scope.stick_visible(),
		"game: Silent Scope is a rifle on a mount, with a second screen (its scope), and no stick")
	var tc := P.for_romset("timecris")
	_ok(tc.form() == P.FORM_GUN and tc.gun_count() == 1 and tc.gun_pedal(), "game: Time Crisis is one gun and a foot pedal")
	_ok(P.for_romset("ptblank").gun_count() == 2 and not P.for_romset("ptblank").gun_pedal(), "game: Point Blank is two guns and no pedal")
	# What a gun game's extra switch is: Time Crisis' pedal is a COVER (down out of cover), Virtua Cop 3's an ACTION (the ES mode: up until stepped on), a rifle's a scope SENSOR
	# on the MAME button the game reads it as (Golgo 13's 2, Juusei no Requiem's 3) and no floor pedal.
	_ok(tc.pedal_kind() == "cover" and P.for_romset("crszone").pedal_kind() == "cover" and P.for_romset("timecrs3e").pedal_kind() == "cover"
			and P.for_romset("ptblank").pedal_kind() == "" and P.for_romset("sf2").pedal_kind() == "",
		"game: Time Crisis' pedal is a cover pedal, Point Blank has none")
	var vc3 := P.for_romset("vcop3")
	_ok(vc3.pedal_kind() == "action" and vc3.gun_pedal() and vc3.gun_count() == 2 and P.for_romset("vcop3a").pedal_kind() == "action"
			and P.for_romset("vcop2").pedal_kind() == "" and not P.for_romset("vcop2").gun_pedal(),
		"game: Virtua Cop 3 has a foot pedal for the ES mode, an action one; Virtua Cop 2 has none, and a clone takes its parent's")
	# The fixed guns that are not pistols (`y`) and the player who also works a joystick (`j`): Rail Chase's joystick-like guns, Laser Ghost's blasters, Gunbuster's stations.
	_ok(P.for_romset("rchase").control_style() == "stick" and P.for_romset("rchasej").control_style() == "stick" and P.for_romset("rchase2").control_style() == "stick"
			and P.for_romset("lghost").control_style() == "blaster" and P.for_romset("lghostj").control_style() == "blaster"
			and P.for_romset("opwolf").control_style().is_empty() and P.for_romset("timecris").control_style().is_empty(),
		"game: Rail Chase's fixed guns are joystick-like and Laser Ghost's are blasters; the others are pistols on posts")
	_ok(P.for_romset("gunbustr").gun_stick() and P.for_romset("gunbustru").gun_stick() and P.for_romset("gunbustr").stick_visible()
			and P.for_romset("gunbustr").gun_count() == 2 and not P.for_romset("lghost").gun_stick() and not P.for_romset("hotd2").gun_stick()
			and not P.for_romset("gdfs").gun_stick() and not P.for_romset("hotd2").stick_visible(),
		"game: Gunbuster's player works a stick as well as a gun (and the stick is drawn); no other gun game's does")
	# Road Blasters: a yoke that turns, buttons 2 and 3 and no button 1, a seated cockpit for the sets MAME calls "cockpit" and a stand-up for the rest.
	var rb := P.for_romset("roadblst")
	_ok(rb.has_helm() and rb.used_buttons() == [2, 3] and rb.form() == P.FORM_STAND and P.for_romset("roadblstg2").form() == P.FORM_STAND and P.for_romset("roadblst1").form() == P.FORM_STAND
			and P.for_romset("roadblstc").form() == P.FORM_RACE and P.for_romset("roadblstc1").form() == P.FORM_RACE and P.for_romset("roadblstcg").form() == P.FORM_RACE
			and P.for_romset("roadblstc").has_helm() and not P.for_romset("polepos").has_helm() and P.for_romset("polepos").used_buttons().is_empty(),
		"game: Road Blasters is steered by a yoke and uses buttons 2 and 3; the three cockpit sets are seated, the other eight stand-ups")
	_ok(not rb.button_visible(0, 0) and rb.button_visible(0, 1) and rb.button_visible(0, 2) and not rb.button_visible(0, 3) and P.for_romset("sf2").button_visible(0, 0),
		"game: so its panel has no cap for button 1 (Street Fighter II's has)")
	var g13 := P.for_romset("golgo13")
	_ok(g13.pedal_kind() == "sensor" and not g13.gun_pedal() and g13.scope_sensor_button() == 2 and P.for_romset("g13knd").scope_sensor_button() == 2
			and P.for_romset("g13jnr").scope_sensor_button() == 3 and P.for_romset("sscope").scope_sensor_button() == 0 and tc.scope_sensor_button() == 0
			and vc3.scope_sensor_button() == 0 and P.for_romset("g13jnr").pedal_kind() == "sensor",
		"game: Golgo 13's rifle has a scope sensor on MAME's button 2 (Juusei no Requiem's 3), no floor pedal, and no other game has one")
	var t2 := P.for_romset("term2")
	_ok(t2.form() == P.FORM_GUN_MOUNTED and t2.is_gun() and not t2.stick_visible(),
		"game: Terminator 2's guns are on mounts, a gun game though MAME reads them as sticks")
	# Every shooter: its form, its pedal. A gun game left a plain upright (a driver that declares no controls) was a Time Crisis 3 with no gun.
	var shooter_bad: Array = []
	for romset: String in _SHOOTERS:
		var row: Array = _SHOOTERS[romset]
		var g := P.for_romset(romset)
		if not (g.known and g.is_gun() and g.form() == str(row[0]) and g.gun_pedal() == bool(row[1])):
			shooter_bad.append(romset)
	_ok(shooter_bad.is_empty(), "game: every shooter of the roster is a gun game of its own form, with a pedal only where it had one (%s)" % str(shooter_bad))
	_ok(P.for_romset("timecrs3e").form() == P.FORM_GUN and P.for_romset("timecrs3e").gun_count() == 2 and P.for_romset("timecrs3e").gun_pedal()
			and P.for_romset("timecrs4j").gun_pedal() and P.for_romset("vnight").gun_count() == 2 and not P.for_romset("vnight").gun_pedal(),
		"game: a clone takes its parent's guns and pedal (Time Crisis 3 and 4 have two guns and their pedals, Vampire Night two guns and none)")
	_ok(P.for_romset("hotd4a").form() == P.FORM_GUN and P.for_romset("ghostsqo").form() == P.FORM_GUN and P.for_romset("oceanhuna").form() == P.FORM_GUN_MOUNTED,
		"game: and so do the others' clones (a clone is a zip of its own)")
	# The census, over the whole table: no profile that names a light gun is left a plain upright, bar the five whose "gun" is something else
	# (Rail Chase's seat, two hammer games, Lucky & Wild, GunMania: docs/dev/arcade-cabinets.md).
	var upright_guns: Array = []
	for line in ArcadeGameTable.TABLE.split("\n", false):
		var parts := line.split(" ", false)
		if parts.size() < 2:
			continue
		var gp := ArcadeGameProfile.from_key(parts[1], parts[0])
		if gp.has_kind(P.KIND_GUN) and not gp.is_gun() and gp.form() != P.FORM_ODD:
			upright_guns.append(parts[1])
	_ok(upright_guns.is_empty(), "game: no light-gun profile is left a plain upright (%s)" % str(upright_guns.slice(0, 6)))
	# Where the screens stand in the frame MAME draws (Tools/arcade/layouts.py): every game of two screens or more says so, one rectangle a screen.
	var unplaced: Array = []
	var miscounted: Array = []
	var lenses: Array = []
	var multi := 0
	for line in ArcadeGameTable.TABLE.split("\n", false):
		var screen_parts := line.split(" ", false)
		if screen_parts.size() < 2:
			continue
		var name := str(screen_parts[1]).split("=")[0].split("<")[0]
		var sp := ArcadeGameProfile.from_key(name, screen_parts[0])
		if sp.scope_screen() >= 0:
			for i in range(1, screen_parts.size()):
				lenses.append_array(str(screen_parts[i]).split("=", false))
		if sp.screens() < 2:
			continue
		multi += 1
		if sp.screen_rects().is_empty():
			unplaced.append(name)
		elif sp.screen_rects().size() != sp.screens():
			miscounted.append(name)
	_ok(multi > 55 and unplaced.is_empty() and miscounted.is_empty(),
		"game: every one of the %d profiles of two screens or more places its screens, a rectangle each (%s %s)" % [multi, str(unplaced.slice(0, 4)), str(miscounted.slice(0, 4))])
	var pc := P.for_romset("pc_smb")
	var mega := P.for_romset("mt_aftrb")
	var punch := P.for_romset("punchout")
	var sscope := P.for_romset("sscope")
	var dar := P.for_romset("darius")
	var nss := P.for_romset("nss_actr")
	_ok(pc.screens_stacked() and mega.screens_stacked() and punch.screens_stacked() and not sscope.screens_stacked() and not nss.screens_stacked()
			and not dar.screens_stacked() and not P.for_romset("sf2").screens_stacked(),
		"game: a PlayChoice-10, a Mega-Tech and Punch-Out!! stand their two screens over one another; Silent Scope, the NSS and Darius side by side")
	_ok(absf(pc.frame_aspect() - 4.0 / 6.03) < 0.001 and absf(sscope.frame_aspect() - 8.03 / 3.0) < 0.001 and absf(dar.frame_aspect() - 4.0) < 0.001
			and absf(P.for_romset("spdheat").frame_aspect() - 4.25 * 2.0 / 6.25 + 0.0) < 0.2 and P.for_romset("sf2").frame_aspect() == 0.0,
		"game: the frame is as wide as MAME's layout makes it: 0.66 for two over one another, 2.68 for two across, 4.0 for three")
	# Which part of the frame is which screen (y down, fractions of the frame).
	var left := sscope.screen_part(0)
	var right := sscope.screen_part(1)
	_ok(left.position.is_zero_approx() and absf(left.size.x - 4.0 / 8.03) < 0.0001 and left.size.y == 1.0
			and absf(right.position.x - 4.03 / 8.03) < 0.0001 and absf(right.end.x - 1.0) < 0.0001 and sscope.screen_part(2) == Rect2(),
		"game: Silent Scope's first screen is the left half of its frame and its second the right (%s | %s)" % [left, right])
	_ok(pc.screen_part(1).position.y == 0.0 and pc.screen_part(0).position.y > 0.4 and punch.screen_part(0).position.y == 0.0 and punch.screen_part(1).position.y > 0.4,
		"game: a PlayChoice-10 has its second screen on top, Punch-Out!! its first")
	# A bank of three monitors turned toward the player (TX-1, the sit-down Buggy Boy, Race Drivin' Panorama): the table says so, and the profile lists the three parts of the frame left to right,
	# whatever order MAME numbers its screens in (Race Drivin' Panorama's first is the middle one).
	var tx1_bank := P.for_romset("tx1")
	var pan_bank := P.for_romset("racedrivpan")
	var bug_bank := P.for_romset("buggyboy")
	_ok(tx1_bank.bank_style() == "fan" and bug_bank.bank_style() == "fan" and pan_bank.bank_style() == "fan" and P.for_romset("tx1jb").bank_style() == "fan" and P.for_romset("driveyes").bank_style() == "fan"
			and P.for_romset("buggyboyjr").bank_style().is_empty() and P.for_romset("racedriv").bank_style().is_empty() and P.for_romset("darius").bank_style().is_empty()
			and P.for_romset("ninjaw").bank_style().is_empty() and P.for_romset("sf2").bank_style().is_empty() and not P.for_romset("not_a_real_romset").known,
		"game: TX-1, Buggy Boy's sit-down, Race Drivin' Panorama and Driver's Eyes are banks of three monitors; the upright Buggy Boy, Darius and Ninja Warriors (three screens, one glass) are not")
	var bank := pan_bank.bank_parts()
	_ok(bank.size() == 3 and pan_bank.screen_part(0).position.x > 0.3 and pan_bank.screen_part(1).position.x == 0.0 and bank[0].position.x == 0.0
			and bank[1].position.x > 0.3 and bank[1].position.x < 0.4 and bank[2].position.x > 0.6 and tx1_bank.bank_parts().size() == 3 and tx1_bank.bank_parts()[2].position.x > 0.6
			and P.for_romset("sf2").bank_parts().is_empty() and P.for_romset("darius").bank_parts().is_empty() and P.for_romset("warriorb").bank_parts().is_empty(),
		"game: a bank's parts are listed left, centre, right (Race Drivin' Panorama's first screen is the centre one); a game that is no bank lists none")
	_ok(bug_bank.form() == P.FORM_RACE and tx1_bank.form() == P.FORM_RACE and pan_bank.form() == P.FORM_RACE and P.for_romset("buggyboyjr").form() == P.FORM_STAND,
		"game: the three-screen Buggy Boy is the sit-down cockpit (MAME's '(cockpit)' sets), the Junior the stand-up")
	# The scope: Silent Scope's second screen, every set of it, and nobody else's.
	var scope_ok := true
	for name: String in lenses:
		scope_ok = scope_ok and name.begins_with("sscope")
	_ok(lenses.size() >= 40 and scope_ok and sscope.scope_screen() == 1 and P.for_romset("sscope2").scope_screen() == 1
			and P.for_romset("sscopeacvd2").scope_screen() == 1 and P.for_romset("sscopex").scope_screen() == -1
			and P.for_romset("golgo13").scope_screen() == -1 and P.for_romset("sf2").scope_screen() == -1,
		"game: %d Silent Scope sets have a scope screen (screen 1); the EX, Golgo 13 and everyone else have none" % lenses.size())
	_ok(ArcadeScreenModule.crop_applies(2.677, 2.677) and ArcadeScreenModule.crop_applies(2.60, 2.677) and not ArcadeScreenModule.crop_applies(1.333, 2.677)
			and not ArcadeScreenModule.crop_applies(0.0, 2.677) and not ArcadeScreenModule.crop_applies(2.677, 0.0),
		"game: a scope game's frame is cut within 4% of the shape expected and never for an unknown one")
	# What a gun's aim is sent as: a light gun where MAME wants one, the left stick where it wants an analog stick.
	_ok(P.for_romset("sscope").aims_as_stick() and P.for_romset("term2").aims_as_stick() and P.for_romset("alien3").aims_as_stick()
			and P.for_romset("gunblade").aims_as_stick() and P.for_romset("othunder").aims_as_stick(),
		"game: Silent Scope, Terminator 2, Alien3, Gunblade NY and Operation Thunderbolt read their aim as an analog stick")
	_ok(not P.for_romset("timecris").aims_as_stick() and not P.for_romset("ptblank").aims_as_stick() and not P.for_romset("hotd2").aims_as_stick()
			and not P.for_romset("lostwsga").aims_as_stick() and not P.for_romset("sf2").aims_as_stick() and not P.for_romset("daytona").aims_as_stick()
			and not P.for_romset("aburner2").aims_as_stick() and not P.for_romset("hotd3").aims_as_stick(),
		"game: a real light-gun game, a flight stick or no gun at all is not read as a stick")
	_ok(P.for_romset("daytona").form() == P.FORM_RACE and P.for_romset("finallap").form() == P.FORM_STAND
		and P.for_romset("finalap3").form() == P.FORM_RACE, "game: Daytona and Final Lap 3 are sit-down cockpits, Final Lap a stand-up")
	_ok(P.for_romset("daytona2").has_roof() and not P.for_romset("daytona").has_roof(), "game: a roof over the seat only where the table says")
	_ok(P.for_romset("hangon").form() == P.FORM_BIKE and P.for_romset("ddrmax").form() == P.FORM_DANCE
		and P.for_romset("pumpit1").form() == P.FORM_PUMP, "game: Hang-On is a bike, DDR a four-arrow stage, Pump It Up a five-panel one")
	_ok(P.for_romset("timetrv").form() == P.FORM_HOLO and P.for_romset("panicprk").form() == P.FORM_SLOT
		and P.for_romset("propcycl").form() == P.FORM_CYCLE,
		"game: Time Traveler, Panic Park and Prop Cycle each have a form of their own (hologram, slot, bicycle)")
	_ok(P.for_romset("topskatr").form() == P.FORM_SKATE and P.for_romset("alpines").form() == P.FORM_SNOW and P.for_romset("alpinerd").form() == P.FORM_SKI
		and P.for_romset("alpinr2b").form() == P.FORM_SKI and P.for_romset("skisuprg").form() == P.FORM_SKI and P.for_romset("topskatr").is_board() and P.for_romset("alpines").is_board()
		and not P.for_romset("hangon").is_board() and not P.for_romset("skichamp").is_board() and not P.for_romset("sf2").is_board(),
		"game: Top Skater is a skateboard, Alpine Surfer a snowboard and both Alpine Racers and Ski Super G skis: a rider standing on a rocking board")
	var touch := P.for_romset("megat")
	_ok(touch.has_kind(P.KIND_TOUCH) and not touch.is_gun() and touch.gun_count() == 0,
		"game: a touch screen MAME files as a light gun is not a gun (Megatouch)")
	_ok(P.for_romset("robotron").has_kind(P.KIND_TWIN), "game: Robotron's two sticks are a twin stick")
	_ok(P.for_romset("xmen6p").players == 6, "game: six players are six (the table used to stop at four)")
	var nobody := P.for_romset("not_a_real_romset")
	_ok(nobody.form() == P.FORM_UPRIGHT and nobody.rotation() == 0 and nobody.screens() == 1 and not nobody.alternating(),
		"game: a romset the table lacks is a plain upright")
	var rotated := ArcadeGameProfile.from_key("tate", "p2c2b6w8:joy;r270")
	_ok(rotated.known and rotated.kinds == PackedStringArray(["joy"]) and rotated.rotation() == 270 and rotated.is_vertical(),
		"game: a key's attributes follow its kinds (r270: the monitor on its side), the kinds unchanged")
	_ok(ArcadeGameProfile.from_key("plain", "p2c2b6w8:joy").rotation() == 0 and not ArcadeGameProfile.from_key("plain", "p2c2b6w8:joy").is_vertical(),
		"game: a key without one is as the first table read")
	# The table carries no boot time: nobody measured one, and a coin waits ONE time for every game.
	var kept := false
	for line in ArcadeGameTable.TABLE.split("\n", false):
		kept = kept or line.contains(";k")
	_ok(not kept and not ArcadeGameProfile.for_romset("sf2").has_method("boot_seconds"),
		"game: the table has no boot time per game (nothing measured, so nothing invented)")
	var path := ArcadeGameProfile.for_rom_path("/home/me/retroxr/roms/mame/SF2.zip")
	_ok(path.known and path.romset == "sf2", "game: a board's path is read as its romset, any case and extension")
	var unknown := ArcadeGameProfile.for_romset("not_a_real_romset")
	_ok(not unknown.known and unknown.panel_visible(1) and unknown.stick_visible() and unknown.coin_doors() == 2,
		"game: a romset the table lacks leaves the whole cabinet")
	var every := true
	for i in ArcadeProfiles.BUTTON_COUNT:
		every = every and unknown.button_visible(0, i) and unknown.button_label(0, i).is_empty()
	_ok(every, "game: ... every cap, and no labels")
	_ok(not ArcadeGameProfile.for_romset("daytona").panel_visible(1) and ArcadeGameProfile.for_romset("daytona").panel_visible(0),
		"game: a one-player game has no second panel")
	_ok(sf2.button_visible(0, 5) and not dino.button_visible(0, 2) and dino.button_visible(0, 1),
		"game: the table's button count is how many caps show")
	# The core's own words.
	var d := ArcadeGameProfile.for_romset("dino")
	d.apply_descriptors(_fbneo_dino())
	_ok(d.is_described() and d.panel_visible(0) and d.panel_visible(1) and not d.panel_visible(2),
		"game: FBNeo's descriptors name the ports the game reads")
	_ok(d.button_visible(0, 0) and d.button_visible(0, 1) and not d.button_visible(0, 2) and not d.button_visible(0, 5),
		"game: and the caps it uses (B and A), not the rest")
	_ok(d.button_label(0, 0) == "Attack" and d.button_label(0, 1) == "Jump" and d.button_label(0, 2).is_empty(),
		"game: with the game's words on them")
	_ok(d.coin_word(0) == "Coin" and ArcadeProfiles.COIN_BIT == ControllerBindings.JOYPAD_SELECT,
		"game: FBNeo calls pad id 2 Coin, which is the bit a coin has always been sent as")
	var m := ArcadeGameProfile.for_romset("sf2")
	m.apply_descriptors(_mame_generic())
	_ok(not m.is_described() and m.button_visible(0, 5) and m.button_label(0, 0).is_empty(),
		"game: the MAME core describes the whole pad for every game, which says nothing and is ignored")
	var gun := ArcadeGameProfile.for_romset("hotd2")
	gun.apply_descriptors([{"port": 0, "device": 4, "index": 0, "id": 3, "description": "Trigger"}])
	_ok(not gun.is_described(), "game: a port that only describes a gun adds no panel words")
	d.clear_descriptors()
	_ok(not d.is_described() and d.button_visible(0, 1) and not d.button_visible(0, 2),
		"game: when the run ends the table alone stands again")
	_ok(ArcadeGameProfile.shorten("Medium Punch") == "Medium\nPunch" and ArcadeGameProfile.shorten("Weak Kick") == "Weak\nKick"
		and ArcadeGameProfile.shorten("Attack") == "Attack" and ArcadeGameProfile.shorten("Jumpingjack") == "Jumpin"
		and ArcadeGameProfile.shorten("Buttons 3x Punch") == "Button\n3x" and ArcadeGameProfile.shorten("  ").is_empty(),
		"game: a name is cut to fit a cap, two lines of six")


## A board of `romset` standing in the bay of `sys`.
func _board(sys: Node3D, romset: String) -> Node3D:
	var cart := CART_SCENE.instantiate() as Node3D
	cart.systemid = "arcade"
	cart.rom_path = "/tmp/%s.zip" % romset
	cart.position = Vector3(0, 3, 0)
	cart.freeze = true
	add_child(cart)
	_spawned.append(cart)
	await _wait(8)
	_slot_of(sys).pick_up_object(cart)
	await _wait(6)
	return cart


func _group_game_cabinet() -> void:
	var sys := await _cabinet("arcade")
	# A cabinet kept in its own form (the model's test seam) hides what the game does not use (arcade_form_tests has the forms).
	(sys.get_model() as RetroSystemModelArcadeCabinet).set_morph_enabled(false)
	var model := sys.get_model() as RetroSystemModelArcadeCabinet
	(model as RetroSystemModelArcadeCabinet).set_lid_angle_deg(90.0)
	var panels: Array = model.modules_of_kind(ArcadeProfiles.KIND_STICK_BUTTONS)
	var doors: Array = model.modules_of_kind(ArcadeProfiles.KIND_COIN)
	var p1 := panels[0] as ArcadeControlModule
	var p2 := panels[1] as ArcadeControlModule
	_ok(model.game_profile() == null and p1.cap_shown(5) and p2.stick_shown(), "game: an empty cabinet shows the whole panel")
	await _board(sys, "sf2")
	_ok(model.game_profile() != null and model.game_profile().romset == "sf2", "game: the board in the bay sets the cabinet's profile")
	var all6 := true
	for i in 6:
		all6 = all6 and p1.cap_shown(i) and p2.cap_shown(i)
	_ok(all6 and p2.visible and p1.stick_shown(), "game: Street Fighter II keeps both panels and all six caps")
	await _clear()

	sys = await _cabinet("arcade")
	(sys.get_model() as RetroSystemModelArcadeCabinet).set_morph_enabled(false)
	model = sys.get_model() as RetroSystemModelArcadeCabinet
	model.set_lid_angle_deg(90.0)
	panels = model.modules_of_kind(ArcadeProfiles.KIND_STICK_BUTTONS)
	doors = model.modules_of_kind(ArcadeProfiles.KIND_COIN)
	p1 = panels[0] as ArcadeControlModule
	p2 = panels[1] as ArcadeControlModule
	var cart := await _board(sys, "dino")
	_ok(p1.cap_shown(0) and p1.cap_shown(1) and not p1.cap_shown(2) and not p1.cap_shown(5) and not p2.cap_shown(3),
		"game: a two-button game draws two caps on each panel")
	# The core's descriptors arrive: the game's own words go on the caps.
	var game := model.game_profile()
	game.apply_descriptors(_fbneo_dino())
	model.apply_game_profile(game)
	_ok(p1.cap_label(0) == "Attack" and p1.cap_label(1) == "Jump" and p1.cap_label(2).is_empty() and p2.cap_label(0) == "Attack",
		"game: and its words are written on them (%s / %s)" % [p1.cap_label(0), p1.cap_label(1)])
	var cap_label_node := p1.find_child("CapLabel", true, false) as Label3D
	var cap1 := p1.find_child("Btn1", true, false) as Node3D
	_ok(cap_label_node != null and cap_label_node.get_parent() == cap1.get_parent()
			and cap_label_node.position.y != cap1.position.y and cap_label_node.position.x == cap1.position.x,
		"game: a label is printed on the deck beside its cap, in its column")
	_slot_of(sys).drop_object()
	await _wait(6)
	_ok(model.game_profile() == null and p1.cap_shown(5) and p1.cap_label(0).is_empty() and p2.visible,
		"game: pulling the board puts the whole panel back and wipes the words")
	cart.queue_free()
	await _clear()

	sys = await _cabinet("arcade")
	(sys.get_model() as RetroSystemModelArcadeCabinet).set_morph_enabled(false)
	model = sys.get_model() as RetroSystemModelArcadeCabinet
	model.set_lid_angle_deg(90.0)
	panels = model.modules_of_kind(ArcadeProfiles.KIND_STICK_BUTTONS)
	doors = model.modules_of_kind(ArcadeProfiles.KIND_COIN)
	p1 = panels[0] as ArcadeControlModule
	p2 = panels[1] as ArcadeControlModule
	await _board(sys, "daytona")
	_ok(p1.visible and not p2.visible, "game: a one-player game takes the second panel off")
	_ok(p2.grip().collision_layer == 0 and p1.grip().collision_layer != 0, "game: and it cannot be aimed at")
	p2.set_attached(true)
	_ok(not p2.is_attached(), "game: ... nor attached to (the panel is gone)")
	_slot_of(sys).drop_object()
	await _wait(6)
	_ok(p2.visible and p2.grip().collision_layer != 0, "game: the panel and its grip come back with the whole cabinet")
	await _board(sys, "pong")
	var d2 := doors[1] as ArcadeCoinModule
	_ok((doors[0] as ArcadeCoinModule).door_enabled() and not d2.door_enabled(), "game: a one-coin game has one coin door")
	_ok(d2.find_child("CoinSlot", true, false).collision_layer == 0, "game: and the other cannot be aimed at")
	_slot_of(sys).drop_object()
	await _wait(6)
	_ok(d2.door_enabled() and d2.find_child("CoinSlot", true, false).collision_layer != 0, "game: both doors come back")
	await _board(sys, "hotd2")
	_ok(not p1.stick_shown() and not p2.stick_shown(), "game: a gun game takes the sticks off the generic panel")
	_slot_of(sys).drop_object()
	await _wait(6)
	await _board(sys, "zzz_homebrew")
	_ok(model.game_profile() != null and not model.game_profile().known and p1.cap_shown(5) and p2.visible and p1.stick_shown(),
		"game: a romset the table does not know leaves the cabinet whole")
	# The input is never filtered by what is drawn.
	var input := model.arcade_input()
	_ok(input != null and ArcadeInputState.compose(0, 1 << ArcadeProfiles.BUTTON_BITS[5], false) == 1 << ArcadeProfiles.BUTTON_BITS[5],
		"game: a cap that is not drawn still plays from a controller")
	await _clear()


# --- rocker --------------------------------------------------------------------

## A model cabinet's power rocker (its PowerSwitchRocker, the button's cap) is ON with its I half pushed in, and every
## rocker a model draws has its I on the UPPER half (sega/arcade/common/rocker.py). The turn was taken from the button's
## +X alone, which on a back panel threw the I half out for on: the owner saw it "go in on the wrong side".
func _group_rocker() -> void:
	# The switch on a back panel facing -Z, its button framed as ArcadeCabinetFromModel frames it (+Y out of the switch).
	for out: Vector3 in [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(1, 0, 0)]:
		var x := Vector3.UP.cross(out).normalized()
		var holder := _RockerHost.new()
		add_child(holder)
		_spawned.append(holder)
		var model := RetroSystemModelArcadeCabinet.new()
		model.name = "RockerCabinet"
		holder.add_child(model)
		var parent := Node3D.new()
		model.add_child(parent)
		var cap := MeshInstance3D.new()
		cap.name = "PowerSwitchRocker"
		var box := BoxMesh.new()
		box.size = Vector3(0.02, 0.03, 0.006)
		cap.mesh = box
		cap.position = Vector3(0.07, 0.1, 0.0) + out * 0.5
		parent.add_child(cap)
		var btn := VRButton.new()
		model.add_child(btn)
		btn.global_transform = Transform3D(Basis(x, out, x.cross(out).normalized()), cap.global_position)
		await _wait(2)
		var top_rest := cap.global_transform * Vector3(0, 0.012, 0)
		model._rocker_hold(btn, cap)
		model._set_rocker(true)
		var top_on := cap.global_transform * Vector3(0, 0.012, 0)
		var bottom_on := cap.global_transform * Vector3(0, -0.012, 0)
		var bottom_rest := Vector3(top_rest.x, top_rest.y - 0.024, top_rest.z)
		_ok((top_on - top_rest).dot(out) < -1e-4, "rocker: facing %s, ON pushes the upper (I) half in" % out,
			"moved %s" % (top_on - top_rest))
		_ok((bottom_on - bottom_rest).dot(out) > 1e-4, "rocker: facing %s, and throws the lower (O) half out" % out)
		_ok(model.rocker_on(), "rocker: facing %s, rocker_on() reads on" % out)
		model._set_rocker(false)
		var top_off := cap.global_transform * Vector3(0, 0.012, 0)
		# OFF is as the model draws it (rocker.py draws every one OFF); ON a full 16 degrees on.
		_ok(top_off.distance_to(top_rest) < 1e-5 and (top_on - top_off).dot(out) < -0.012 * sin(deg_to_rad(15.0)),
			"rocker: facing %s, OFF stands as drawn, and ON is the full throw from it" % out,
			"off moved %s, on %s" % [top_off - top_rest, top_on - top_off])
		_ok(not model.rocker_on(), "rocker: facing %s, rocker_on() reads off" % out)
		# A finger rocks it (it is a RockerSwitch now, not a button that tipped the cap), and a
		# cabinet only SHOWING its game (attract) stands it ON.
		var sw := model.power_rocker()
		_ok(sw != null and RockerChecks.poke_on_half(model, sw, out, Vector3.UP),
			"rocker: facing %s, a fingertip pushing the I half in throws it ON" % out)
		sw.set_on(false, false)
		holder.attracting = true
		model._rocker_hold(btn, cap)
		_ok(model.rocker_on(), "rocker: facing %s, a cabinet in attract stands ON" % out)


# --- menu ----------------------------------------------------------------------

## The Tab menu opening again on the same cabinet builds nothing it already shows, and a switched-off
## cabinet's core is peeked once, not on every Tab (the owner, 2026-12-14: "pressing Tab to open the menu
## of a cabinet causes a stutter"; 100-110 ms an opening before, 14-22 ms after, cabinet_menu_open_probe).
func _group_menu() -> void:
	var ui := preload("res://Scenes/UI/core_options_2d.tscn").instantiate() as CoreOptions2D
	add_child(ui)
	_spawned.append(ui)
	await _wait(3)
	var values := {"x": "1"}
	ui.populate({}, values, [], {}, "nothing yet", "")
	# The last row: rows a rebuild let go of stay in the tree until the frame ends.
	var first := ui._options_rows.get_child(ui._options_rows.get_child_count() - 1)
	ui.populate({}, values, [], {}, "nothing yet", "")
	_ok(not first.is_queued_for_deletion(),
		"menu: filled again with the same options, the rows are kept")
	values["x"] = "2"
	ui.populate({}, values, [], {}, "nothing yet", "")
	_ok(first.is_queued_for_deletion(), "menu: a value changed in the same dictionary builds them again")
	var second := ui._options_rows.get_child(ui._options_rows.get_child_count() - 1)
	ui.populate({}, values, [], {}, "the core is starting", "")
	_ok(second.is_queued_for_deletion(), "menu: and so does a different note")

	var cores := [{"core_name": "mame", "label": "MAME"}, {"core_name": "fbneo", "label": "FBNeo"}]
	ui.populate_cores(cores, "", "mame")
	var picker := ui._core_picker
	ui.populate_cores(cores.duplicate(true), "", "mame")
	_ok(ui._core_picker == picker and not picker.is_queued_for_deletion(), "menu: the same cores keep the same picker")
	ui.populate_cores(cores, "fbneo", "mame")
	_ok(ui._core_picker != picker, "menu: a different pick builds it again")

	var rows: Array[Dictionary] = [{"path": "neogeo.zip", "desc": "Neo Geo BIOS", "optional": false,
		"status": FirmwareState.Status.MISSING_REQUIRED}]
	ui.populate_firmware("fbneo", rows)
	var badge := ui._bios_rows.get_child(0)
	ui.populate_firmware("fbneo", rows.duplicate(true))
	_ok(ui._bios_rows.get_child(0) == badge and not badge.is_queued_for_deletion(), "menu: the same BIOS rows are kept")
	var found: Array[Dictionary] = [{"path": "neogeo.zip", "desc": "Neo Geo BIOS", "optional": false,
		"status": FirmwareState.Status.PRESENT}]
	ui.populate_firmware("fbneo", found)
	_ok(badge.is_queued_for_deletion(), "menu: a file that turned up builds them again")

	# The peek is kept until the core's library or its .opt changes (a scratch root: no core is loaded here).
	var root := "user://arcade_tests_peek"
	DirAccess.make_dir_recursive_absolute(root.path_join("cores"))
	DirAccess.make_dir_recursive_absolute(root.path_join("core_options"))
	var lib := root.path_join("cores/fakecore" + ("_libretro.dll" if OS.get_name() == "Windows" else "_libretro.so"))
	var f := FileAccess.open(lib, FileAccess.WRITE)
	f.store_string("not a core")
	f.close()
	var stamp := CoreOptionsStore._peek_stamp(root, "fakecore")
	var kept_defs := {"fakecore_dip_a": RefCounted.new()}
	CoreOptionsStore._peeked[root + "|fakecore"] = {"stamp": stamp,
		"result": {"definitions": kept_defs, "values": {"fakecore_dip_a": "on"}, "categories": {}}}
	var got := CoreOptionsStore.peek(root, "fakecore")
	_ok((got.get("definitions", {}) as Dictionary).has("fakecore_dip_a"), "menu: a core peeked before is not loaded again")
	(got["values"] as Dictionary)["fakecore_dip_a"] = "off"
	_ok(str(((CoreOptionsStore.peek(root, "fakecore"))["values"] as Dictionary)["fakecore_dip_a"]) == "on",
		"menu: and a caller writing to its copy does not change the kept one")
	CoreOptionsStore.save_values(root, "fakecore", {"fakecore_dip_a": "off"})
	_ok(CoreOptionsStore._peek_stamp(root, "fakecore") != stamp, "menu: saving its options makes the kept peek stale")
	var stamp2 := CoreOptionsStore._peek_stamp(root, "fakecore")
	f = FileAccess.open(lib, FileAccess.WRITE)
	f.store_string("a newer core, longer")
	f.close()
	_ok(CoreOptionsStore._peek_stamp(root, "fakecore") != stamp2, "menu: and so does a new library")
	CoreOptionsStore._peeked.erase(root + "|fakecore")
	DirAccess.remove_absolute(lib)
	DirAccess.remove_absolute(CoreOptionsStore.opt_path(root, "fakecore"))
	DirAccess.remove_absolute(root.path_join("cores"))
	DirAccess.remove_absolute(root.path_join("core_options"))
	DirAccess.remove_absolute(root)
	await _clear()
