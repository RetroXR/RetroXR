## Simple mode (CabinetAssembly): an arcade game spawned in its cabinet, put together and switched off.
##
##     "$godot" --path RetroXR res://Tests/arcade_simple_spawn_tests.tscn -- --no-mods
##
## No ROM or core: a game is a path that points at nothing (a GD-ROM game's disc folder is made on disk), and the
## cabinet's game is whatever its `rom_path` says. Built on the bay tests, for their cabinet with a NAOMI's leads.
##
##   generic/   an unclaimed game: the Morphing cabinet, hidden until it stands in the game's form with the board in
##   claimed/   a game a cabinet was built for: that cabinet straight away, remembering the Morphing cabinet, not rebuilt
##   naomi/     a NAOMI cartridge game in the candy cabinet picked, wired; a GD-ROM game with DIMM, key, drive, disc, leads
##   fallback/  a NAOMI game with no candy cabinet: the Morphing cabinet, its JAMMA bay swapped for a NAOMI
##   menu/      the games toolbar's toggle saves simple mode; on a NAOMI page, the candy cabinets to pick from
extends "res://Tests/arcade_bay_tests.gd"

const SIMPLE_OWNER := "test.simple"
const SIMPLE_CAB := "test.simple:cabinet"
const GD_DIR := "user://simple_spawn_gd"

var _keep_cabinet := ""


func _ready() -> void:
	suite_tag = "simple"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
	get_tree().create_timer(300.0).timeout.connect(func() -> void:
		print("[simple] TIMED OUT")
		get_tree().quit(1))
	_keep_cabinet = AppPrefs.naomi_simple_cabinet
	if _want("generic"):
		await _group_generic()
	if _want("claimed"):
		await _group_claimed()
	if _want("naomi"):
		await _group_simple_naomi()
	if _want("fallback"):
		await _group_fallback()
	if _want("menu"):
		await _group_menu()
	if _want("picture"):
		await _group_picture()
	AppPrefs.naomi_simple_cabinet = _keep_cabinet
	_finish()


## Spawn the game as the menu does, minus the menu: made, put in the room, assembled. [sys, missing, hidden while]
func _spawn(systemid: String, rom: String) -> Array:
	var sys := CabinetAssembly.make_cabinet(SYSTEM_SCENE, systemid, rom)
	sys.position = Vector3(_spawned.size() * 3.0, 0, 0)
	sys.freeze = true
	sys.visible = false
	add_child(sys)
	sys.add_to_group("spawned")
	_spawned.append(sys)
	var box := {"done": false, "missing": [], "seen": false}
	var run := func() -> void:
		box["missing"] = await CabinetAssembly.assemble(sys, systemid, rom)
		box["done"] = true
	run.call()
	for i in 600:
		if bool(box["done"]):
			break
		if is_instance_valid(sys) and sys.is_visible_in_tree():
			box["seen"] = true
		await get_tree().process_frame
	_ok(bool(box["done"]), "%s: the assembly finished" % rom.get_file())
	for n in get_tree().get_nodes_in_group("spawned"):
		if not _spawned.has(n):
			_spawned.append(n)
	return [sys, box["missing"], box["seen"]]


func _group_generic() -> void:
	var rom := "/tmp/simple/sf2.zip"
	_eq(CabinetAssembly.cabinet_for("arcade", rom), SystemModelRegistry.MORPHING_CABINET, "generic: an unclaimed game's cabinet is the Morphing cabinet")
	var r := await _spawn("arcade", rom)
	var sys := r[0] as RetroSystem
	_ok((r[1] as Array).is_empty(), "generic: nothing missing", str(r[1]))
	_ok(not bool(r[2]), "generic: the cabinet is not seen while it is put together")
	_ok(sys.visible, "generic: and is seen once it is")
	_eq(sys.rom_path, rom, "generic: the board in it is the game")
	var model := sys.get_model() as RetroSystemModelArcadeCabinet
	var want := model.form_for(ArcadeGameProfile.for_rom_path(rom))
	_ok(not want.is_empty() and ArcadeCabinetSpecs._same_form(model.form_spec(), want),
		"generic: it stands in the game's form (%s)" % model._form_label(model.form_spec()))
	_eq(sys.morph_origin, "", "generic: it is the Morphing cabinet itself, with no origin")
	await _clear()


func _group_claimed() -> void:
	var row := (SystemModelRegistry.row_for(SystemModelRegistry.MORPHING_CABINET)).duplicate(true)
	row.erase("id")
	row["label"] = "Simple test cabinet"
	row["romsets"] = ["simplegame"]
	_ok(SystemModelRegistry.register_mod_row(SIMPLE_CAB, row, SIMPLE_OWNER).is_empty(), "claimed: the test cabinet registers")
	var rom := "/tmp/simple/simplegame.zip"
	_eq(CabinetAssembly.cabinet_for("arcade", rom), SIMPLE_CAB, "claimed: a claimed game's cabinet is the one built for it")
	var r := await _spawn("arcade", rom)
	var sys := r[0] as RetroSystem
	_ok(is_instance_valid(sys) and not sys.is_queued_for_deletion(), "claimed: it is not rebuilt as another machine")
	if is_instance_valid(sys):
		_eq(sys.model_id, SIMPLE_CAB, "claimed: spawned as that cabinet")
		_eq(sys.morph_origin, SystemModelRegistry.MORPHING_CABINET, "claimed: remembering the Morphing cabinet it stands for")
		_eq(sys.rom_path, rom, "claimed: with the game in it")
		_ok((r[1] as Array).is_empty(), "claimed: nothing missing", str(r[1]))
	var machines := get_tree().get_nodes_in_group("spawned").filter(func(n: Node) -> bool: return n is RetroSystem and not n.is_queued_for_deletion())
	_eq(machines.size(), 1, "claimed: one machine in the room")
	SystemModelRegistry.drop_mod(SIMPLE_OWNER)
	await _clear()


func _group_simple_naomi() -> void:
	_hk_build(false)
	_ok(SystemModelRegistry.register_mod_row(HK_ID, {"platform": ["naomi", "naomi2", "arcade"], "label": "Simple candy test", "sockets": [],
		"scene": HK_CAB}, "test.hookup").is_empty(), "naomi: a candy cabinet registers")
	_ok(CabinetAssembly.naomi_cabinets().any(func(c: Array) -> bool: return str(c[1]) == HK_ID), "naomi: it is offered for NAOMI games")
	AppPrefs.naomi_simple_cabinet = HK_ID
	# A cartridge game.
	var cart_rom := "/tmp/simple/naomicart.zip"
	_eq(CabinetAssembly.cabinet_for("naomi", cart_rom), HK_ID, "naomi: a NAOMI game's cabinet is the one picked")
	var r := await _spawn("naomi", cart_rom)
	var sys := r[0] as RetroSystem
	var model := sys.get_model() as RetroSystemModelArcadeCabinet
	_ok((r[1] as Array).is_empty(), "naomi: a cartridge game: nothing missing", str(r[1]))
	_eq(sys.rom_path, cart_rom, "naomi: the cartridge is the game")
	_ok(model.hookup_missing().is_empty(), "naomi: every cord on", str(model.hookup_missing()))
	_ok(not sys.is_powered_on, "naomi: switched off")
	await _clear()
	# A GD-ROM game: its zip and the disc image in a folder beside it.
	DirAccess.make_dir_recursive_absolute(GD_DIR.path_join("simplegd"))
	FileAccess.open(GD_DIR.path_join("simplegd.zip"), FileAccess.WRITE).store_string("zip")
	FileAccess.open(GD_DIR.path_join("simplegd/gdl-0000.chd"), FileAccess.WRITE).store_string("chd")
	var gd_rom := ProjectSettings.globalize_path(GD_DIR.path_join("simplegd.zip"))
	_ok(NaomiGdRom.is_gd_game("naomi", gd_rom), "naomi: the GD-ROM fixture is a GD-ROM game")
	r = await _spawn("naomi", gd_rom)
	sys = r[0] as RetroSystem
	model = sys.get_model() as RetroSystemModelArcadeCabinet
	_ok((r[1] as Array).is_empty(), "naomi: a GD-ROM game: nothing missing", str(r[1]))
	_eq(sys.rom_path, gd_rom, "naomi: the cabinet reads the disc's game")
	var dimm := sys.get_bay().slot.picked_up_object as NaomiDimm if sys.get_bay() != null else null
	_ok(dimm != null, "naomi: the DIMM board is in the NAOMI")
	if dimm != null:
		var key := (dimm.find_child("KeySocket", true, false) as XRToolsSnapZone).picked_up_object as NaomiKey
		_ok(key != null and key.rom_path == gd_rom, "naomi: the game's key chip is in it")
	var dmount := model.find_child("GdDriveMount", true, false) as XRToolsSnapZone
	var drive := dmount.picked_up_object as NaomiGdDrive if dmount != null else null
	_ok(drive != null and drive.lid_shut(), "naomi: the drive stands in its place, lid shut")
	if drive != null:
		_ok(drive.call("seated_disc") != null, "naomi: the disc on its spindle")
		_ok(NaomiHookup.joined(drive.find_child(NaomiGdRom.DRIVE_POWER, true, false) as Port,
			model.find_child(NaomiGdRom.CAB_DRIVE_POWER, true, false) as Port), "naomi: the drive's power lead from the cabinet's supply")
	# (A machine's captive video lead hides itself, switched off with its video out: not one of these.)
	var hidden := get_tree().get_nodes_in_group("spawned").filter(func(n: Node) -> bool:
		return n is Node3D and not (n as Node3D).visible and n.process_mode != Node.PROCESS_MODE_DISABLED)
	_ok(hidden.is_empty(), "naomi: nothing is left hidden", str(hidden.map(func(n: Node) -> String: return "%s (%s)" % [n.get_path(), n.scene_file_path])))
	for f: String in ["simplegd/gdl-0000.chd", "simplegd.zip"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GD_DIR.path_join(f)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GD_DIR.path_join("simplegd")))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GD_DIR))
	await _hk_done()


func _group_fallback() -> void:
	_ok(CabinetAssembly.naomi_cabinets().is_empty(), "fallback: no candy cabinet installed (--no-mods)")
	var rom := "/tmp/simple/naomicart2.zip"
	_eq(CabinetAssembly.cabinet_for("naomi", rom), SystemModelRegistry.MORPHING_CABINET, "fallback: a NAOMI game's cabinet is the Morphing cabinet")
	_eq(CabinetAssembly.cabinet_for("neogeo", "/tmp/simple/mslug.zip"), "arcade_cabinet_neogeo", "fallback: a Neo Geo game's is the MVS cabinet")
	var r := await _spawn("naomi", rom)
	var sys := r[0] as RetroSystem
	_ok((r[1] as Array).is_empty(), "fallback: nothing missing", str(r[1]))
	_ok(sys.get_bay() != null and sys.get_bay().bay_kind == "naomi", "fallback: a NAOMI in its bay",
		sys.get_bay().bay_kind if sys.get_bay() != null else "none")
	_eq(get_tree().get_nodes_in_group(ArcadeBayUnit.GROUP).size(), 1, "fallback: the JAMMA bay it came with is gone")
	_eq(sys.rom_path, rom, "fallback: the cartridge is the game")
	await _clear()


func _group_menu() -> void:
	var keep := AppPrefs.arcade_simple
	for id: String in ["test.simple:candy_a", "test.simple:candy_b"]:
		var row := (SystemModelRegistry.row_for(SystemModelRegistry.MORPHING_CABINET)).duplicate(true)
		row.erase("id")
		row["platform"] = ["naomi", "naomi2", "arcade"]
		row["label"] = id.get_slice(":", 1)
		SystemModelRegistry.register_mod_row(id, row, SIMPLE_OWNER)
	var view: Control = load("res://Scripts/UI/spawn_menu/views/spawn_view.gd").new()
	var bar := HBoxContainer.new()
	add_child(bar)
	AppPrefs.arcade_simple = false
	view.call("_add_simple_mode_controls", bar, "naomi")
	var toggle := bar.get_child(0) as Button
	var drop := bar.get_child(1) as Control if bar.get_child_count() > 1 else null
	_ok(toggle != null and toggle.toggle_mode and not toggle.button_pressed, "menu: a toggle, off")
	_ok(drop is VRDropdown and not drop.visible, "menu: the candy cabinets to pick from, hidden while it is off")
	toggle.button_pressed = true
	await get_tree().process_frame
	_ok(AppPrefs.arcade_simple, "menu: pressed, simple mode is on")
	_ok(drop != null and drop.visible, "menu: and the cabinets are offered")
	var bar2 := HBoxContainer.new()
	add_child(bar2)
	view.call("_add_simple_mode_controls", bar2, "arcade")
	_eq(bar2.get_child_count(), 1, "menu: an arcade page has the toggle and no cabinet list")
	_ok((bar2.get_child(0) as Button).button_pressed, "menu: showing the mode as it is")
	# The toggle saved the prefs: put the player's own setting back on disk too.
	AppPrefs.arcade_simple = keep
	AppPrefs.save_prefs()
	bar.queue_free()
	bar2.queue_free()
	view.free()
	SystemModelRegistry.drop_mod(SIMPLE_OWNER)
	await get_tree().process_frame


## Simple mode's game tile pictures the cabinet the game spawns as (CabinetAssembly.picture_token): the Morphing
## cabinet in the game's form, a claimed game's own cabinet as itself.
func _group_picture() -> void:
	var rom := "C:/roms/arcade/tmnt.zip"
	var token := CabinetAssembly.picture_token("arcade", rom)
	var back := CabinetAssembly.parse_picture(token)
	_eq(back.get("systemid"), "arcade", "picture: the token gives back the system")
	_eq(back.get("model_id"), SystemModelRegistry.MORPHING_CABINET, "picture: and the cabinet")
	_eq(back.get("rom_path"), rom, "picture: and the game, a drive letter and all")
	_eq(CabinetAssembly.parse_picture("model:arcade:x"), {}, "picture: another token is not one")
	var sys := await CabinetAssembly.build_picture(SYSTEM_SCENE, token)
	_ok(sys != null and not sys.is_inside_tree(), "picture: it is built and not placed")
	add_child(sys)
	await _wait(4)
	var model := sys.get_model() as RetroSystemModelArcadeCabinet
	var want := model.form_for(ArcadeGameProfile.for_rom_path(rom)) if model != null else {}
	_ok(model != null and not want.is_empty() and ArcadeCabinetSpecs._same_form(model.form_spec(), want)
		and not ArcadeCabinetSpecs._same_form(model.form_spec(), model._base_spec),
		"picture: the Morphing cabinet stands in the game's form, not its own (%s)"
			% (model._form_label(model.form_spec()) if model != null else "no model"))
	_eq(sys.rom_path, "", "picture: with no board in it")
	sys.queue_free()

	var row := (SystemModelRegistry.row_for(SystemModelRegistry.MORPHING_CABINET)).duplicate(true)
	row.erase("id")
	row["label"] = "Simple test cabinet"
	row["romsets"] = ["simplegame"]
	SystemModelRegistry.register_mod_row(SIMPLE_CAB, row, SIMPLE_OWNER)
	var claimed := CabinetAssembly.picture_token("arcade", "/tmp/simple/simplegame.zip")
	_ok(claimed.contains(SIMPLE_CAB), "picture: a claimed game's token names its own cabinet (%s)" % claimed)
	var own := await CabinetAssembly.build_picture(SYSTEM_SCENE, claimed)
	add_child(own)
	await _wait(4)
	_eq(own.model_id, SIMPLE_CAB, "picture: which is what is built")
	own.queue_free()
	SystemModelRegistry.drop_mod(SIMPLE_OWNER)
	AppPrefs.naomi_simple_cabinet = "test.none:cabinet"
	var naomi_token := CabinetAssembly.picture_token("naomi", "/tmp/simple/naomigame.zip")
	AppPrefs.naomi_simple_cabinet = _keep_cabinet
	_ok(naomi_token != CabinetAssembly.picture_token("naomi", "/tmp/simple/naomigame.zip")
		or CabinetAssembly.naomi_cabinets().size() < 2, "picture: a NAOMI tile's token follows the cabinet picked")
	await _clear()
