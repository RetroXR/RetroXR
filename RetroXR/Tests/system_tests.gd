## RetroSystem self-tests — the pure-logic half of the machine controller, run
## headless with no core, no ROM, no headset and no device.
##
##     "$godot" --headless --path RetroXR res://Tests/system_tests.tscn
##
## Exits 0 when everything passes, 1 otherwise, so it can gate a commit.
##
## Every case below is a rule that a console, a core or a peripheral depends on
## and that nothing else checks: which libretro port a peripheral drives, which
## device id a core is told, which pad profile a plugged pad selects, which
## seated object names the save, and whether pulling the media stops the run.
## The light-gun cases are the regression record for a bug that shipped — the ray
## gun announced a device id fceumm does not know, and fceumm turns an unknown id
## into a gamepad, so plugging the gun in is what unplugged the Zapper.
##
## RetroSystem is a scene node with a `Libretro` child and a hardware model, so
## these build it with `.new()` and never add it to the tree: `_ready()` would
## look for children that a bare instance does not have. That is also the limit
## of what can be tested here — anything that touches `_libretro`, `_model`, the
## snap zones or the A/V graph needs a real scene and lives in `Tools/` probes or
## in `Tests/av_tests.tscn`. `_sync_core_tray()` is on the far side of that line;
## what is testable is the two questions it asks first, and those are below.
##
## Known gaps, asserted nowhere on purpose — add the case with the fix, not
## before it, or the suite goes red on behaviour nobody has agreed to yet:
##   - the light-gun name list does not know "Stunner" (the Saturn Virtua Gun's
##     US name), so a core naming its gun only that would not resolve;
##   - `attach_expanded_controller` (a multitap sub-port) announces the raw
##     device type, skipping `core_device_id`, so a gun on a multitap is a
##     gamepad to fceumm until the next core start re-announces it.
extends "res://Tests/test_suite.gd"


## A systemid no console has, so seeding a default core for it cannot shadow one
## the player chose. Never a real platform: core_defaults.json is the player's
## own file and the only one _resolve_core() will read.
const _RESOLVE_SYS := "__resolve_selftest"


## A stand-in for a cartridge or a memory card: the system only ever reads named
## properties off the seated object, so a Node3D carrying them is enough.
class FakeSeated extends Node3D:
	var save_id: String = ""
	var card_id: String = ""
	var game_label: String = ""
	var systemid: String = ""
	var device_type: int = 1


## Port lists exactly as fceumm declares them (read back from the running core).
## Its Zapper is a MOUSE subclass, so nothing here has a light gun's base type —
## which is the whole reason the resolver cannot go by base type alone.
const FCEUMM_PORTS: Array = [
	{"port": 0, "controllers": [
		{"name": "Auto", "id": 1}, {"name": "Gamepad", "id": 513},
		{"name": "Zapper", "id": 258}]},
	{"port": 1, "controllers": [
		{"name": "Auto", "id": 1}, {"name": "Gamepad", "id": 513},
		{"name": "Arkanoid", "id": 514}, {"name": "Zapper", "id": 258},
		{"name": "Power Pad A", "id": 259}, {"name": "Power Pad B", "id": 515}]},
	{"port": 2, "controllers": [
		{"name": "Auto", "id": 1}, {"name": "Gamepad", "id": 513}]},
]

## A core that subclasses the light gun properly, the way libretro.h intends.
## 260 = SUBCLASS(LIGHTGUN, 0), 516 = SUBCLASS(LIGHTGUN, 1), the ids snes9x gives
## them. snes9x itself lists its guns on its SECOND port only (super_scope_tests has
## its real lists); one port is all these resolver cases need.
## (These once read 263 and 519, subclasses of a light gun numbered 7, which
## matched the game's own wrong id and no core's.)
const SNES_PORTS: Array = [
	{"port": 0, "controllers": [
		{"name": "SNES Joypad", "id": 1}, {"name": "SNES Mouse", "id": 2},
		{"name": "Super Scope", "id": 260}, {"name": "Justifier", "id": 516}]},
]

## A core declaring both shapes on one port. The base type is the stronger
## signal, so it must win however early the name match appears in the list.
const MIXED_PORTS: Array = [
	{"port": 0, "controllers": [
		{"name": "Zapper", "id": 258}, {"name": "Super Scope", "id": 260}]},
]

## A core that offers two guns on a port, both proper light-gun subclasses, and
## lists the one a GunCon is NOT first: the shape of a PlayStation core's list.
const TWO_GUN_PORTS: Array = [
	{"port": 0, "controllers": [
		{"name": "PlayStation Controller", "id": 1}, {"name": "Justifier", "id": 260},
		{"name": "Guncon / G-Con 45", "id": 516}]},
]

## Two Saturn cores' lists. They agree on what a 3D Control Pad is called, near
## enough, and not on its id: Beetle Saturn's 261 is the Yabause family's wheel.
const BEETLE_SATURN_PORTS: Array = [
	{"port": 0, "controllers": [
		{"name": "Control Pad", "id": 1}, {"name": "3D Control Pad", "id": 261},
		{"name": "Arcade Racer", "id": 517}]},
]
const YABAUSE_PORTS: Array = [
	{"port": 0, "controllers": [
		{"name": "Saturn Pad", "id": 1}, {"name": "Saturn 3D Pad", "id": 5},
		{"name": "Saturn Wheel", "id": 261}]},
]

## A peripheral that is one particular gun, the way a mod's Zapper is.
class _NamedGun extends Node:
	var device_names := PackedStringArray(["zapper"])


const DEVICE_NONE := 0
const DEVICE_JOYPAD := 1
const DEVICE_MOUSE := 2
const DEVICE_KEYBOARD := 3
const DEVICE_LIGHTGUN := 4


func _ready() -> void:
	# A test scene must never hang a headless run.
	get_tree().create_timer(60.0).timeout.connect(func() -> void:
		print("[test] TIMEOUT")
		get_tree().quit(1))

	_test_reads_as_lightgun()
	_test_core_device_id()
	_test_light_gun_cards()
	_test_bsx_card()
	_test_n64_card()
	_test_pad_type_choice()
	await _test_analog_mode_switch()
	await _test_playstation_hardware()
	_test_own_console_cards()
	await _test_dreamcast_pointer()
	await _test_model_variant()
	await _test_model_disc_loader()
	await _test_power_led()
	await _test_screen_lit()
	await _test_retired_model()
	await _test_lcd_params()
	await _test_save_state_gates()
	await _test_sram_paths()
	await _test_save_migration()
	await _test_n64_media_migration()
	_test_n64_media_paths()
	await _test_systemid_migration()
	_test_delete_save_clocks()
	_test_libretro_port_routing()
	_test_port_device_cache()
	_test_cabinet_lookup()
	_test_seated_content()
	await _test_front_tray_spin()
	_test_media_removal()
	_test_expanded_port_binding()
	await _test_multitap_switch()
	_test_belongs_here()
	_test_core_resolution()
	_test_forced_options_merge()
	_test_net_link_group_merge()
	_test_memcard_presence()
	_test_bios_seed()
	_test_bios_boot_table()
	_test_neo_geo_cd_cores()
	_test_supergrafx_core()
	_test_bios_pinned_options()
	_test_bios_pins_reach_the_opt_file()
	_test_wii_system_menu()
	_test_power_on_verdict()
	_test_state_paths()
	_test_state_thumbnail()
	_test_state_disk_round_trip()
	_test_audio_cabling_gate()
	_test_storage_lifecycle()
	_test_machine_contracts()
	_test_port_unwrap()

	await _settle()
	_finish()


## Release the machines this suite built and let the AudioServer reclaim their
## voices BEFORE the main loop ends.
##
## Godot deletes the AudioServer after unregistering the extension classes, so a
## playback still held at that point is destroyed through a freed class record:
## the process dies with an access violation, no crash-handler backtrace, every
## case already printed PASS. It crashed 3 runs in 12 like that. A RetroSystem
## binds a spatial emitter as soon as its core starts, and several are still
## standing here — queue_free() alone is not enough because it only schedules the
## free, and quit() leaves at most the rest of the current iteration.
##
## Sixty frames, a measured figure: the reclaim is a chain (emitters freed,
## then the mixer notices it has no voices and frees its own player, then
## another AudioServer::update() hands the playback back), and a shorter wait
## only covers part of it.
func _settle() -> void:
	for child in get_children():
		child.queue_free()
	for _i in range(60):
		await get_tree().process_frame


## A bare instance: never added to the tree, so `_ready()` never runs and no
## child node is required. Caller frees it.
func _system(sysid: String = "nes") -> RetroSystem:
	var sys := RetroSystem.new()
	sys.systemid = sysid
	return sys


# ---------------------------------------------------------------------------
# Which device names read as a light gun.
# ---------------------------------------------------------------------------

func _test_reads_as_lightgun() -> void:
	for gun: String in ["Zapper", "Super Scope", "Konami Justifier", "GunCon",
			"Light Phaser", "Menacer", "Lightgun"]:
		_ok(RetroSystem.reads_as_lightgun(gun), "gun name/'%s' is a gun" % gun)
	# The rest of a NES port list, plus the devices most likely to be mistaken
	# for one because they also report a screen position.
	for other: String in ["Auto", "Gamepad", "Arkanoid", "Power Pad A",
			"SNES Mouse", "Keyboard", "Multitap", "Oeka Kids Tablet",
			"Pointer", "Touchscreen"]:
		_ok(not RetroSystem.reads_as_lightgun(other), "gun name/'%s' is not a gun" % other)


# ---------------------------------------------------------------------------
# The generic device type a peripheral carries -> the id the running core knows.
# ---------------------------------------------------------------------------

func _test_core_device_id() -> void:
	var sys := _system()
	sys.controller_ports().controller_info = FCEUMM_PORTS

	# The bug this suite exists for: the plain light gun is not a device fceumm
	# knows, and its switch turns an unknown id into a gamepad. Port 2 (index 1) is where a NES
	# Zapper goes.
	_eq(sys.core_device_id(DEVICE_LIGHTGUN, 1), 258, "device/fceumm gun -> Zapper")
	_eq(sys.core_device_id(DEVICE_LIGHTGUN, 0), 258, "device/fceumm gun on port 1 -> Zapper")

	# A port that declares no gun keeps the generic id rather than borrowing the
	# gun another port declares.
	_eq(sys.core_device_id(DEVICE_LIGHTGUN, 2),
		DEVICE_LIGHTGUN, "device/no gun on this port passes through")
	# A port the core never declared at all.
	_eq(sys.core_device_id(DEVICE_LIGHTGUN, 9),
		DEVICE_LIGHTGUN, "device/unknown port passes through")

	# Only a light gun is translated. A pad, a mouse, a keyboard and an unplug
	# all have to reach the core exactly as sent.
	for dev: int in [DEVICE_NONE, DEVICE_JOYPAD, DEVICE_MOUSE, DEVICE_KEYBOARD]:
		_eq(sys.core_device_id(dev, 1), dev, "device/type %d untranslated" % dev)

	# Nothing is known about the core until it starts, and a peripheral can be
	# plugged into a machine that is off. The generic id is the honest answer;
	# _reannounce_port_devices() corrects it once the core declares its list.
	sys.controller_ports().controller_info = []
	_eq(sys.core_device_id(DEVICE_LIGHTGUN, 1),
		DEVICE_LIGHTGUN, "device/machine off passes through")

	# A core that subclasses the light gun properly is taken at its word.
	sys.controller_ports().controller_info = SNES_PORTS
	_eq(sys.core_device_id(DEVICE_LIGHTGUN, 0), 260, "device/subclassed gun wins")

	# Base type beats the name, however early the name matches.
	sys.controller_ports().controller_info = MIXED_PORTS
	_eq(sys.core_device_id(DEVICE_LIGHTGUN, 0), 260, "device/base type beats name")

	# A gun that is one particular gun says which, and a core that lists several
	# is told that one. The generic gun still gets the core's first.
	sys.controller_ports().controller_info = TWO_GUN_PORTS
	_eq(sys.core_device_id(DEVICE_LIGHTGUN, 0), 260, "device/generic gun takes the first gun listed")
	_eq(sys.core_device_id(DEVICE_LIGHTGUN, 0, PackedStringArray(["guncon", "g-con"])), 516,
		"device/a named gun is announced as the device of its name")
	_eq(sys.core_device_id(DEVICE_LIGHTGUN, 0, PackedStringArray(["JUSTIFIER"])), 260,
		"device/a name is matched whatever its case")
	_eq(sys.core_device_id(DEVICE_LIGHTGUN, 0, PackedStringArray(["zapper"])), 260,
		"device/a name the core does not list falls back to the first gun")
	# Names are tried in the order given, each through the whole list.
	_eq(sys.core_device_id(DEVICE_LIGHTGUN, 0, PackedStringArray(["guncon 2", "guncon"])), 516,
		"device/a second name is tried when the core lists nothing of the first")
	_eq(sys.core_device_id(DEVICE_LIGHTGUN, 0, PackedStringArray(["g-con", "justifier"])), 516,
		"device/an earlier name wins over a device listed earlier")
	_eq(sys.core_device_id(DEVICE_JOYPAD, 0, PackedStringArray(["guncon"])), 516,
		"device/a name is looked up whatever type carries it")
	# A pad that is more than a plain joypad names itself the same way, and each
	# core is told its own id for it.
	var pad_3d := PackedStringArray(["3d control pad", "3d pad"])
	sys.controller_ports().controller_info = BEETLE_SATURN_PORTS
	_eq(sys.core_device_id(DEVICE_JOYPAD, 0, pad_3d), 261, "device/a named pad is announced as the device of its name")
	_eq(sys.core_device_id(DEVICE_JOYPAD, 0), DEVICE_JOYPAD, "device/a pad with no name is the plain joypad still")
	sys.controller_ports().controller_info = YABAUSE_PORTS
	_eq(sys.core_device_id(DEVICE_JOYPAD, 0, pad_3d), 5, "device/and by another core's id for it on that core")
	sys.controller_ports().controller_info = FCEUMM_PORTS
	_eq(sys.core_device_id(DEVICE_JOYPAD, 0, pad_3d), DEVICE_JOYPAD,
		"device/a named pad the core does not list is announced as the type it carries")
	_eq(sys.core_device_id(DEVICE_JOYPAD, 3, pad_3d), DEVICE_JOYPAD, "device/as it is on a port the core does not describe")
	# The name wins even over the base type: fceumm's Zapper is a mouse subclass.
	sys.controller_ports().controller_info = MIXED_PORTS
	_eq(sys.core_device_id(DEVICE_LIGHTGUN, 0, PackedStringArray(["zapper"])), 258,
		"device/a named gun beats the base type")
	# A plug carries its controller's names to the port.
	var named_gun := _NamedGun.new()
	_eq(RetroSystem.device_names_of(named_gun), PackedStringArray(["zapper"]),
		"device/names are read off a peripheral that has them")
	_eq(RetroSystem.device_names_of(sys), PackedStringArray(), "device/and are none where it has none")
	named_gun.free()

	sys.free()


# ---------------------------------------------------------------------------
# Which cards offer the light gun.
# ---------------------------------------------------------------------------

## The gun is offered per platform, so the table is a claim about hardware and
## rots silently: nothing in the room fails when a console that never sold one
## starts offering it, or when one that did stops. Both directions are asserted
## for that reason -- a test that only checks the platforms in the list would
## still pass if the row were appended to every card.
func _test_light_gun_cards() -> void:
	var with_gun: Array = ["nes", "snes", "mastersystem", "genesis",
		"saturn", "dreamcast", "psx", "ps2",
		"atari2600", "atari7800", "atari800", "c64", "zxspectrum",
		"amstradcpc", "3do", "cdi"]
	# sega_cd moved across deliberately: light-gun games were sold for it, but
	# its card spawns the Mega-CD UNIT and a gun goes into the Mega Drive
	# standing on it. mega_drive is in the list above and still offers the row,
	# so the hardware is still reachable -- from the machine it plugs into.
	# xbox is here for a different reason from the rest: guns WERE sold for it
	# (third-party, for The House of the Dead III and Silent Scope), but the xemu
	# port's only port devices are the two pads, so a gun in this room would be a
	# prop. It moves across when the core grows a lightgun device. The PS3 and the
	# 360 are here for the same reason: rpcs3 offers DualShock 3 pads only (no
	# GunCon 3, no Move) and xenia_edge Xbox 360 pads only.
	var without_gun: Array = ["n64", "gc", "wii", "virtualboy",
		"gb", "gba", "neogeo", "atari5200", "colecovision",
		"intellivision", "vectrex", "tg16", "sg-1000", "nds", "dos",
		"segacd", "xbox", "ps3", "xbox360"]

	for sysid: String in with_gun:
		_ok(not _gun_row(sysid).is_empty(), "gun/%s offers one" % sysid)
	for sysid: String in without_gun:
		_ok(_gun_row(sysid).is_empty(), "gun/%s does not" % sysid)

	# Once per card: it is appended by items_for, so a copy left in _PERIPHERALS
	# would list it twice on that one platform and nowhere else.
	var seen := 0
	for item: Dictionary in SpawnCatalog.items_for("nes"):
		if String(item.get("spawn", "")) == "light_gun":
			seen += 1
	_eq(seen, 1, "gun/listed once")

	# The row has to carry a token SpawnMenuController already handles, or the
	# button is drawn and does nothing.
	var row := _gun_row("snes")
	_eq(String(row.get("kind", "")), "peripheral", "gun/is a peripheral")
	_eq(SpawnCatalog.spawn_token("snes", row), "light_gun", "gun/token")
	_ok((load("res://Scenes/Objects/peripherals/light_gun.tscn") as PackedScene) .can_instantiate(),
		"gun/the token's scene loads a LightGun")


## Where the BS-X cartridge is offered from, and when.
##
## It used to sit on the Super Famicom's card, because it has no tile of its own
## and the host card was the only fallback. That put a Satellaview part among the
## SNES pads and leads, where a player who has never heard of the base station
## meets it first and where the two halves of one machine are on different cards.
##
## The second half is the firmware. What this cartridge runs is BS-X.bin in
## snes9x's system directory, which is not ours and not in the pack, so without
## it the row spawns a box that goes into a slot and does nothing. The check is
## written against the real filesystem rather than a fixture: it asserts that the
## row's presence AGREES with firmware_present either way, so it passes on a
## machine with the file and on one without, and fails if the gate is dropped.
func _test_bsx_card() -> void:
	_eq(ExpansionCatalog.card_systemid("bsx_cart"),
		"satellaview", "bsx/filed on the Satellaview card")
	_ok(ExpansionCatalog.ids_carded_on("satellaview").has("bsx_cart"), "bsx/and listed there")
	_ok(not ExpansionCatalog.ids_carded_on("snes").has("bsx_cart"),
		"bsx/not on the Super Famicom's")
	# The Jaguar CD used to be the case this rule did NOT move: its discs were
	# filed as the Jaguar's own media, so it had no tile and the console's card
	# was the only place it could be reached from. virtualjaguar names jaguar_cd
	# in secondary_systemids now, so the CD half is a system, and the unit is
	# spawned from its own card like every other expansion.
	_eq(ExpansionCatalog.card_systemid("jaguar_cd"),
		"atarijaguarcd", "bsx/the Jaguar CD is filed on its own card")
	_ok(not ExpansionCatalog.ids_carded_on("atarijaguar").has("jaguar_cd"),
		"bsx/the Jaguar CD no longer sits on the console's")
	_ok(not _spawn_row("atarijaguarcd", "expansion:jaguar_cd").is_empty(),
		"bsx/and is offered from its own spawn menu")
	# And ONLY from there as a unit: the card is the add-on's, not a console's.
	# Its id (jaguar_cd) differs from its media (atarijaguarcd), which once sent
	# the card down the console path and offered a "Primitive System" -- a Jaguar
	# CD console that never existed.
	var jcd_consoles := 0
	for item: Dictionary in SpawnCatalog.items_for("atarijaguarcd"):
		if String(item.get("kind", "")) == "system":
			jcd_consoles += 1
	_eq(jcd_consoles, 0, "bsx/the Jaguar CD card offers no console of its own")
	_ok(not _spawn_row("atarijaguar", "system").is_empty() 			or SpawnCatalog.items_for("atarijaguar").any(func(i: Dictionary) -> bool:
				return String(i.get("kind", "")) == "system"),
		"bsx/while the Jaguar's card still offers the console")

	_ok(_spawn_row("snes", "expansion:bsx_cart").is_empty(),
		"bsx/never on the SNES spawn list")
	# Offered either way; without BS-X.bin the row says so in red, and power-on
	# refuses naming the file.
	var installed := ExpansionCatalog.firmware_present("bsx_cart")
	var bsx_row := _spawn_row("satellaview", "expansion:bsx_cart")
	_ok(not bsx_row.is_empty() and str(bsx_row.get("missing", "")).is_empty() == installed,
		"bsx/offered whether or not BS-X.bin is installed, marked missing exactly when it is not")
	# The base station is the card either way -- gating the cartridge must never
	# take the tile's own hardware down with it.
	_ok(not _spawn_row("satellaview", "expansion:satellaview").is_empty(),
		"bsx/the base station is offered regardless")

	# The Game Boy Printer and the DMG-07 run cores of their own: offered either
	# way, and marked in red exactly while that core is not downloaded. The row
	# names the core by string (SpawnCatalog must not load the peripherals'
	# scripts), so it is checked against theirs here.
	for case: Array in [["gb_printer", GbPrinter.CORE], ["dmg07_adapter", Dmg07Adapter.CORE]]:
		var have := not CoreDownloadManager.installed_core_lib(str(case[1])).is_empty()
		for sysid: String in ["gb", "gbc"]:
			var row := _spawn_row(sysid, str(case[0]))
			var note := str(row.get("missing", ""))
			_ok(not row.is_empty() and str(row.get("needs_core", "")) == str(case[1])
					and note.is_empty() == have and (have or note.contains(str(case[1]))),
				"corenote/%s on %s names its core and is marked missing exactly when %s is not installed (%s)"
					% [case[0], sysid, case[1], note])


## A card's row carrying `token`, or {} when it offers none.
func _spawn_row(sysid: String, token: String) -> Dictionary:
	for item: Dictionary in SpawnCatalog.items_for(sysid):
		if String(item.get("spawn", "")) == token:
			return item
	return {}


## The N64 card names its own pad, the only one with an expansion port. The
## generic pad beside it took none of the three paks, so it was a controller the
## card's own paks did not fit.
func _test_n64_card() -> void:
	var spawns: Array = []
	for it: Dictionary in SpawnCatalog.items_for("n64"):
		spawns.append(String(it.get("spawn", "")))
	_ok(not spawns.has(SpawnCatalog.PRIMITIVE_CONTROLLER), "n64/no Primitive Controller offered")
	_ok(spawns.has("n64_controller"), "n64/its own pad is still offered")
	_ok(_has_model("n64", "nintendo_64"), "n64/the console is still offered")


func _has_model(sysid: String, model_id: String) -> bool:
	for it: Dictionary in SpawnCatalog.items_for(sysid):
		if String(it.get("model_id", "")) == model_id:
			return true
	return false


## The gun's row on a platform's card, or {} if that card offers none.
func _gun_row(sysid: String) -> Dictionary:
	for item: Dictionary in SpawnCatalog.items_for(sysid):
		if String(item.get("spawn", "")) == "light_gun":
			return item
	return {}


# ---------------------------------------------------------------------------
# Which pad profile a plugged pad selects (PCSX-ReARMed's padNtype).
# ---------------------------------------------------------------------------

## A console asked for in one of its model's colors tells the model which,
## once, as it builds it; one asked for as it comes tells it nothing. A save
## keeps the color, and keeps a lid's, and writes neither key for a console or
## a lid that has none.
func _test_model_variant() -> void:
	const OWNER := "sys.colors"
	const MODEL := "sys.colors:box"
	_eq(SystemModelRegistry.register_mod_row(MODEL, {"platform": "nes", "label": "Box",
		"script": "res://Tests/variant_model_fixture.gd",
		"variants": [{"id": "gray"}, {"id": "green"}]}, OWNER), "", "colors/the fixture's row registers")
	var sys_scene := load("res://Scenes/Objects/system.tscn") as PackedScene
	var made: Array[RetroSystem] = []
	for asked: String in ["green", ""]:
		var sys := sys_scene.instantiate() as RetroSystem
		sys.systemid = "nes"
		sys.model_id = MODEL
		sys.model_variant = asked
		sys.freeze = true
		sys.position = Vector3(9.0 + made.size(), 1.0, 0.0)
		add_child(sys)
		made.append(sys)
	for i in range(10):
		await get_tree().process_frame
	_eq(made[0].get_model().get("told"), ["green"] as Array[String], "colors/a console asked for in one tells its model, once")
	_eq(made[1].get_model().get("told"), [] as Array[String], "colors/a console as it comes tells its model nothing")

	var store := ScenePersistence.new()
	var entry := store.serialize_node(made[0], 1, {made[0]: 1})
	var plain := store.serialize_node(made[1], 2, {made[1]: 2})
	_eq(entry.get("model_variant"), "green", "colors/a save keeps the color")
	_ok(not plain.has("model_variant"), "colors/and writes no such key for a console that has none")
	_eq(ScenePersistence._entry_validation_error(entry, {1: true}), "", "colors/the entry is one a load accepts")
	var back := store.deserialize_object(entry) as RetroSystem
	_ok(back != null and back.model_variant == "green" and back.model_id == MODEL, "colors/a load gives it back to the console")
	if back != null:
		back.free()
	var bad := entry.duplicate(true)
	bad["model_variant"] = 3
	_ok(not ScenePersistence._entry_validation_error(bad, {1: true}).is_empty(), "colors/a color that is not a string is refused")

	var lid := (load("res://Scenes/Objects/expansion_cover.tscn") as PackedScene).instantiate() as ExpansionCover
	lid.freeze = true
	add_child(lid)
	_ok(not store.serialize_node(lid, 3, {lid: 3}).has("model_variant"), "colors/a lid nothing has colored saves as it did")
	lid.model_variant = "green"
	var lid_entry := store.serialize_node(lid, 3, {lid: 3})
	_eq(lid_entry.get("model_variant"), "green", "colors/a lid keeps its own color in a save")
	var lid_back := store.deserialize_object(lid_entry) as ExpansionCover
	_ok(lid_back != null and lid_back.model_variant == "green", "colors/and has it back before it enters the room")
	if lid_back != null:
		lid_back.free()
	# Anything else keeps its color as metadata, which a save writes and a load
	# gives back before the thing enters the room: no class has to know.
	# (The mouse: the RETRO XR pad and gun have colours of their own and keep them as a property, as a lid does.)
	var pad := (load("res://Scenes/Objects/peripherals/retro_mouse.tscn") as PackedScene).instantiate() as RigidBody3D
	pad.freeze = true
	_eq(SystemModelRegistry.variant_of(pad), "", "colors/a controller as it comes has no color")
	SystemModelRegistry.set_variant_of(pad, "green")
	_ok(SystemModelRegistry.variant_of(pad) == "green" and str(pad.get_meta(SystemModelRegistry.VARIANT_KEY, "")) == "green",
		"colors/a controller keeps its color as metadata")
	_ok(SystemModelRegistry.variant_of(made[0]) == "green" and SystemModelRegistry.variant_of(lid) == "green"
		and not lid.has_meta(SystemModelRegistry.VARIANT_KEY),
		"colors/a console and a lid answer from their own property")
	add_child(pad)
	await get_tree().process_frame
	var pad_entry := store.serialize_node(pad, 4, {pad: 4})
	_eq(pad_entry.get("model_variant"), "green", "colors/a save keeps a controller's color")
	var pad_back := store.deserialize_object(pad_entry)
	_ok(pad_back != null and SystemModelRegistry.variant_of(pad_back) == "green" and not pad_back.is_inside_tree(),
		"colors/and a load gives it back before the controller enters the room")
	if pad_back != null:
		pad_back.free()
	SystemModelRegistry.set_variant_of(pad, "")
	_ok(not pad.has_meta(SystemModelRegistry.VARIANT_KEY) and not store.serialize_node(pad, 4, {pad: 4}).has("model_variant"),
		"colors/taken off, nothing is kept and nothing is saved")
	for node: Node in [made[0], made[1], lid, pad]:
		node.queue_free()
	await get_tree().process_frame
	SystemModelRegistry.drop_mod(OWNER)


## A model of a platform can load discs another way than the platform: the PS3
## Super Slim's lid on `ps3`, a slot-loading platform. The platform's own console
## keeps the slot, and a cartridge platform ignores the hook.
func _test_model_disc_loader() -> void:
	const OWNER := "sys.loader"
	const MODEL := "sys.loader:superslim"
	const CART := "sys.loader:cart"
	_eq(SystemModelRegistry.register_mod_row(MODEL, {"platform": "ps3", "label": "Lid",
		"script": "res://Tests/top_loader_model_fixture.gd"}, OWNER), "", "loader/the lid model's row registers")
	_eq(SystemModelRegistry.register_mod_row(CART, {"platform": "nes", "label": "Lid NES",
		"script": "res://Tests/top_loader_model_fixture.gd"}, OWNER), "", "loader/and on a cartridge platform")
	var sys_scene := load("res://Scenes/Objects/system.tscn") as PackedScene
	var made: Array[RetroSystem] = []
	for pair: Array in [["ps3", SystemModelRegistry.PLACEHOLDER_ID], ["ps3", MODEL], ["nes", CART]]:
		var sys := sys_scene.instantiate() as RetroSystem
		sys.systemid = pair[0]
		sys.model_id = pair[1]
		sys.freeze = true
		sys.position = Vector3(20.0 + made.size(), 1.0, 0.0)
		add_child(sys)
		made.append(sys)
	for i in range(10):
		await get_tree().process_frame
	var plain := made[0].disc_tray()
	_eq(plain.loader, MediaDimensions.LOADER_SLOT, "loader/the platform's own PS3 slot-loads")
	_ok(plain.media_slot != null and plain.media_tray == null, "loader/through a MediaSlot")
	var lid := made[1].disc_tray()
	_eq(lid.loader, MediaDimensions.LOADER_TRAY, "loader/a model that says so loads under a lid")
	_ok(lid.media_tray != null and lid.media_slot == null, "loader/through a MediaTray, no slot")
	_ok(not lid.front_tray and not lid.open, "loader/a lid, not a front tray, and shut")
	var label := made[1].get_node_or_null("EjectButton/ButtonLabel") as Label3D
	_ok(label != null and label.text == "OPEN", "loader/its button says OPEN", label.text if label != null else "no label")
	_eq(MediaDimensions.disc_loader("ps3"), MediaDimensions.LOADER_SLOT, "loader/the platform still slot-loads")
	_eq(made[2].disc_tray().loader, MediaDimensions.LOADER_NONE, "loader/a cartridge platform ignores the hook")
	for node: Node in made:
		node.queue_free()
	await get_tree().process_frame
	SystemModelRegistry.drop_mod(OWNER)


## Three faults reported from the room, each of which a render had already been
## used to "confirm" was fine.
##
## The lid one is the interesting one: OPEN on a spring-latched lid is a LATCH
## RELEASE, so RetroSystem deliberately ignores it while it believes the tray is
## up. Close the lid by hand without telling it and that belief never changes,
## the next press is correctly ignored, and the button reads as dead.
## The desktop pointer has to reach the Dreamcast's POWER and OPEN caps. They sit
## in wells on a top that slopes from 80 mm at the hinge to 62 mm at the front, and
## a single full-height collision box buried them past
## InteractionResolver.ENCLOSURE_DEPTH: every click on either landed on the console.
## Asked of the resolver itself, from above and from the front-above angle a seated
## player looks from, so the stepped boxes in dreamcast_model.gd are what is tested.
func _test_dreamcast_pointer() -> void:
	var sys_scene := load("res://Scenes/Objects/system.tscn") as PackedScene
	var dc := sys_scene.instantiate() as RigidBody3D
	dc.systemid = "dreamcast"
	dc.model_id = "dreamcast"
	dc.freeze = true
	dc.position = Vector3(6.0, 1.0, 0.0)
	add_child(dc)
	for i in range(20):
		await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := dc.get_world_3d().direct_space_state
	var hand := Node3D.new()
	add_child(hand)
	var up := dc.global_transform.basis.y.normalized()
	var front := dc.global_transform.basis.z.normalized()
	for name in ["PowerButton", "EjectButton"]:
		var btn := dc.get_node(name) as VRButton
		var cap := btn.get("_mesh") as MeshInstance3D
		_ok(cap != null, "dreamcast/%s wears the shell's cap" % name)
		if cap == null:
			continue
		var ab: AABB = cap.global_transform * cap.get_aabb()
		var top := Vector3(ab.get_center().x, ab.end.y, ab.get_center().z)
		for dir: Vector3 in [up, (up + front).normalized()]:
			var t := InteractionResolver.resolve_desktop(space, top + dir * 0.4, top - dir * 0.1, hand)
			_ok(t.kind == InteractionTarget.KIND_BUTTON and t.action_node == btn,
				"dreamcast/the pointer clicks %s from %s" % [name, "above" if dir == up else "the front"],
				"got %s" % (t.action_node.name if t.action_node else String(t.kind)))
	hand.queue_free()
	dc.queue_free()
	await get_tree().process_frame


## A platform that models its console but not its pad drops the Primitive System box
## and keeps the Primitive Controller -- the only pad it has. Only while the model is
## there: with its GLB missing the box is the console, and it comes back.
func _test_own_console_cards() -> void:
	for pair in [["dreamcast", "Dreamcast"], ["genesis", "Genesis (Model 2)"]]:
		var sid: String = pair[0]
		var labels: Array = []
		for it in SpawnCatalog.items_for(sid):
			labels.append(String((it as Dictionary).get("label", "")))
		_ok(not labels.has("Primitive System"), "%s/no Primitive System offered" % sid)
		_ok(labels.has(pair[1]), "%s/its own console is offered" % sid)
		_ok(labels.has("Primitive Controller"), "%s/the Primitive Controller stays" % sid)
		SystemModelRegistry.simulate_missing_assets = true
		labels.clear()
		for it in SpawnCatalog.items_for(sid):
			labels.append(String((it as Dictionary).get("label", "")))
		SystemModelRegistry.simulate_missing_assets = false
		_ok(labels.has("Primitive System"), "%s/without its model the box comes back" % sid)


func _test_playstation_hardware() -> void:
	var labels: Array = []
	for it in SpawnCatalog.items_for("psx"):
		labels.append(String((it as Dictionary).get("label", "")))
	# A platform that models its own console AND its own pads has no use for the
	# generic box or the generic pad; they are clutter on its card.
	_ok(not labels.has("Primitive System"), "psx/no Primitive System offered")
	_ok(not labels.has("Primitive Controller"), "psx/no Primitive Controller offered")
	_ok(labels.has("PlayStation"), "psx/the console is still offered")
	_ok(labels.has("Controller") and labels.has("DualShock"), "psx/both pads are offered")

	var sys_scene := load("res://Scenes/Objects/system.tscn") as PackedScene
	var card_scene := load("res://Scenes/Objects/media/memory_card.tscn") as PackedScene
	if sys_scene == null or card_scene == null:
		return
	var psx: Node3D = sys_scene.instantiate()
	psx.systemid = "psx"
	add_child(psx)
	var card: Node3D = card_scene.instantiate()
	add_child(card)
	for i in range(20):
		await get_tree().process_frame

	var model: Node3D = psx.find_child("Shell", true, false)
	model = model.get_parent() if model != null else null
	var eject := psx.find_child("EjectButton", true, false) as VRButton
	if model == null or eject == null:
		psx.queue_free()
		return

	# Two ways to seat a card wrong, and each has its own axis. A controller plug
	# carries a SnapGrabPoint with its own 180 about X, so the ports roll to
	# compose with it; a memory card has no grab point, so the same roll simply
	# turns it OVER. Correcting that with a yaw then seated every card BACKWARDS,
	# because the card's front tab is its +Z end and the connector is its -Z one.
	# Measured against the shell rather than the cabinet: the front face is the
	# model's +Z (the card slots at z +90 mm, SERIAL I/O on the back panel at -91).
	var slot := psx.find_child("MemoryCardSlot", true, false) as XRToolsSnapZone
	if slot != null:
		slot.enabled = true
		slot.pick_up_object(card)
	for i in range(18):
		await get_tree().process_frame
	var rel := model.global_transform.affine_inverse() * card.global_transform
	_ok(rel.basis.y.y > 0.9, "psx/the memory card seats label-up", "up = %.3v" % rel.basis.y)
	_ok(rel.basis.z.z > 0.9,
		"psx/and connector-first, tab out the front", "front = %.3v" % rel.basis.z)
	eject.button_pressed.emit()
	await _lid_settles(model)
	_ok(float(model.call("get_lid_angle_deg")) > 50.0,
		"psx/OPEN raises the lid", "%.1f deg" % model.call("get_lid_angle_deg"))
	var hinge := psx.find_child("LidHinge", true, false)
	if hinge != null and hinge.has_method("latch_closed"):
		hinge.latch_closed()
	for i in range(22):
		await get_tree().process_frame
	_ok(float(model.call("get_lid_angle_deg")) < 5.0,
		"psx/a hand can shut it", "%.1f deg" % model.call("get_lid_angle_deg"))
	_ok(not psx.disc_tray().open, "psx/and the machine learns it is shut")
	eject.button_pressed.emit()
	await _lid_settles(model)
	_ok(float(model.call("get_lid_angle_deg")) > 50.0,
		"psx/OPEN works a second time", "%.1f deg" % model.call("get_lid_angle_deg"))

	card.queue_free()
	psx.queue_free()
	for n in get_children():
		if String(n.name).contains("Cable"):
			n.queue_free()
	for i in range(4):
		await get_tree().process_frame


## Until a sprung lid stops moving, or two seconds: how many frames its spring takes is
## the machine's speed, not the lid's.
func _lid_settles(model: Node3D) -> void:
	var was := -1.0
	var until := Time.get_ticks_msec() + 2000
	while Time.get_ticks_msec() < until:
		for i in range(4):
			await get_tree().process_frame
		var now := float(model.call("get_lid_angle_deg"))
		if now > 1.0 and is_equal_approx(now, was):
			return
		was = now


## The DualShock's ANALOG switch, which is one flag driving four things: the
## lamp, the lens emission, the axes the core is told about, and the pad type.
## Any one of them out of step is the pad saying two different things at once, and
## none of them is visible from the others -- the lamp can be lit over dead
## sticks, or the core left on "dualshock" while the pad reports centred.
##
## Plugged into a real machine on purpose: the lamp is deliberately dark on an
## unplugged pad, so a bench test with no console cannot tell "off because
## digital" from "off because nobody is driving it".
func _test_analog_mode_switch() -> void:
	var sys_scene := load("res://Scenes/Objects/system.tscn") as PackedScene
	var pad_scene := load("res://Scenes/Objects/controllers/playstation/ps1_dualshock.tscn") as PackedScene
	if sys_scene == null or pad_scene == null:
		return
	var psx: Node3D = sys_scene.instantiate()
	psx.systemid = "psx"
	add_child(psx)
	var pad: Node3D = pad_scene.instantiate()
	add_child(pad)
	for i in range(20):
		await get_tree().process_frame

	# The plug hangs off the CABLE, which RetroController parents to the current
	# scene rather than to the pad, so it is not under `pad` to be found.
	var plug: Node3D = null
	for n in find_children("*", "Node3D", true, false):
		if n is ControllerPlug:
			plug = n as Node3D
			break
	var port := psx.find_child("ControllerPort1", true, false) as XRToolsSnapZone
	if port != null and plug != null:
		port.enabled = true
		port.pick_up_object(plug)
	for i in range(24):
		await get_tree().process_frame

	var glow := pad.find_child("AnalogLampGlow", true, false) as OmniLight3D
	var btn := pad.get_node_or_null("AnalogButton") as VRButton
	_ok(pad.get("_connected_system") != null, "analog/plugged in")
	_ok(bool(pad.get("_analog_mode")), "analog/starts in analogue mode")
	_ok(glow != null and glow.visible, "analog/lamp lit")
	_eq(String(pad.get("pad_type_pref")), "dualshock", "analog/pad type")

	if btn != null:
		btn.button_pressed.emit()
	for i in range(6):
		await get_tree().process_frame
	_ok(not bool(pad.get("_analog_mode")), "analog/a poke leaves analogue mode")
	_ok(glow != null and not glow.visible, "analog/lamp goes out")
	var em := 0.0
	for m in (pad.get("_led_mats") as Array):
		em = maxf(em, (m as StandardMaterial3D).emission_energy_multiplier)
	_ok(is_zero_approx(em), "analog/emission goes out")
	_eq(String(pad.get("pad_type_pref")), "standard", "analog/pad type follows")
	pad.call("_send_joypad", 0, 32767, 0, 32767, 0)
	_ok((pad.get("_cur_lstick") as Vector2).is_zero_approx(),
		"analog/digital reports centred sticks")

	if btn != null:
		btn.button_pressed.emit()
	for i in range(6):
		await get_tree().process_frame
	_ok(bool(pad.get("_analog_mode")), "analog/a second poke returns")
	_ok(glow != null and glow.visible, "analog/lamp returns")
	pad.call("_send_joypad", 0, 32767, 0, 32767, 0)
	_ok(not (pad.get("_cur_lstick") as Vector2).is_zero_approx(), "analog/sticks report again")

	pad.queue_free()
	psx.queue_free()
	for n in get_children():
		if String(n.name).contains("Cable"):
			n.queue_free()
	for i in range(4):
		await get_tree().process_frame


func _test_pad_type_choice() -> void:
	var full: Array = ["standard", "analog", "dualshock"]
	_eq(SystemPorts.decide_pad_type(full, "dualshock", "standard"),
		"dualshock", "pad/dualshock takes dualshock")
	# A core offering no DualShock still deserves the analog pad rather than the
	# digital one — the sticks are physically there.
	_eq(SystemPorts.decide_pad_type(["standard", "analog"], "dualshock", "standard"),
		"analog", "pad/dualshock falls back to analog")
	_eq(SystemPorts.decide_pad_type(["standard"], "dualshock", "standard"),
		"", "pad/no fallback available")
	# Already right: setting an option costs a core round trip and a rewritten
	# .opt file, so the no-op has to stay a no-op.
	_eq(SystemPorts.decide_pad_type(full, "dualshock", "dualshock"),
		"", "pad/already selected")
	_eq(SystemPorts.decide_pad_type([], "dualshock", "standard"),
		"", "pad/no options known")
	# A preference this core has never heard of is left alone, not guessed at.
	_eq(SystemPorts.decide_pad_type(full, "wavebird", "standard"),
		"", "pad/unknown preference")
	_eq(SystemPorts.decide_pad_type(full, "analog", "standard"),
		"analog", "pad/plain analog pad")

	# And what the SCENES actually ask for. Everything above is the pure decision,
	# which was fully covered while no pad in the repo declared "dualshock" at all
	# -- the branch was reachable only from a test. These are the two that make it
	# reachable from a player, and a scene quietly losing the property would leave
	# every case above green.
	for entry in [["ps1_dualshock", "dualshock"], ["ps1_controller", "standard"]]:
		var path := "res://Scenes/Objects/controllers/playstation/%s.tscn" % entry[0]
		var pad: Node = load(path).instantiate()
		_eq(String(pad.get("pad_type_pref")),
			String(entry[1]), "pad/%s asks for %s" % [entry[0], entry[1]])
		pad.free()


# ---------------------------------------------------------------------------
# Which libretro port a peripheral drives, and whether it claims one at all.
# ---------------------------------------------------------------------------

func _test_libretro_port_routing() -> void:
	var pc := _system("dos")
	# A computer's cores poll the mouse on port 0 wherever the cabinet put it,
	# which is what lets a mouse and a keyboard share the machine.
	_eq(pc.controller_ports().libretro_port_for(DEVICE_MOUSE, 1),
		0, "routing/computer mouse pinned to port 0")
	_eq(pc.controller_ports().libretro_port_for(DEVICE_JOYPAD, 1),
		1, "routing/computer pad keeps its socket")
	_eq(pc.controller_ports().libretro_port_for(DEVICE_KEYBOARD, 1),
		1, "routing/computer keyboard keeps its socket")
	# ...but the GAME PORT does drive port 0: a DOS or Amiga core reads its one
	# joystick there, and a pad announced on port 2 is a pad the game never sees.
	# Narrow on purpose — pinning every joypad socket would break the machines
	# that really do have two.
	#
	# Instantiated and added rather than built with _system(): which socket is the
	# game port is the MODEL's to say, and a bare RetroSystem has no model. Adding
	# it runs _ready, which loads one — no frame needed.
	var tower := preload("res://Scenes/Objects/system.tscn").instantiate() as RetroSystem
	tower.systemid = "dos"
	add_child(tower)
	_eq(tower.controller_ports().libretro_port_for(DEVICE_JOYPAD, 2),
		0, "routing/computer game port drives port 0")
	_eq(tower.controller_ports().libretro_port_for(DEVICE_JOYPAD, 1),
		1, "routing/its other sockets are untouched")
	tower.queue_free()
	# ...but does not occupy it: its keys are global to port 0 regardless, and
	# claiming a numbered port would take the slot the mouse needs.
	_ok(not pc.controller_ports().claims_port_device(DEVICE_KEYBOARD), "routing/computer keyboard claims no port")
	_ok(pc.controller_ports().claims_port_device(DEVICE_MOUSE), "routing/computer mouse claims a port")
	pc.free()

	var console := _system("nes")
	_eq(console.controller_ports().libretro_port_for(DEVICE_MOUSE, 1),
		1, "routing/console mouse keeps its socket")
	_ok(console.controller_ports().claims_port_device(DEVICE_KEYBOARD), "routing/console keyboard claims a port")
	_ok(console.controller_ports().claims_port_device(DEVICE_LIGHTGUN), "routing/console gun claims a port")
	console.free()


# ---------------------------------------------------------------------------
# The cached selection the options panel reads back.
# ---------------------------------------------------------------------------

func _test_port_device_cache() -> void:
	var sys := _system()
	# Deep-copied: the fixtures are consts shared with the other cases, and the
	# cache is written in place.
	sys.controller_ports().controller_info = FCEUMM_PORTS.duplicate(true)

	sys.set_controller_port_device(1, 258)
	_eq(sys.controller_ports().controller_info[1]["current_id"], 258, "cache/port 2 shows the Zapper")
	_ok(not sys.controller_ports().controller_info[0].has("current_id"), "cache/port 1 untouched")

	# A port the core did not declare must not invent an entry or disturb one.
	sys.set_controller_port_device(9, 513)
	_eq(sys.controller_ports().controller_info.size(), 3, "cache/unknown port adds nothing")
	_eq(sys.controller_ports().controller_info[1]["current_id"], 258, "cache/unknown port leaves port 2 alone")

	sys.free()


# ---------------------------------------------------------------------------
# Which cabinet socket holds a peripheral. The socket is not the libretro port:
# a saved room that recorded the port put two peripherals in one socket.
# ---------------------------------------------------------------------------

func _test_cabinet_lookup() -> void:
	var sys := _system()
	var pad := FakeSeated.new()
	var stray := FakeSeated.new()
	sys.controller_ports().controllers = [null, pad, null, null]

	_eq(sys.cabinet_port_of(pad), 1, "cabinet/finds the socket")
	_eq(sys.cabinet_port_of(stray), -1, "cabinet/absent peripheral")
	_eq(sys.port_holder(1), pad, "cabinet/holder of an occupied socket")
	_eq(sys.port_holder(0), null, "cabinet/holder of an empty socket")
	_eq(sys.port_holder(9), null, "cabinet/holder past the end")
	_eq(sys.port_holder(-1), null, "cabinet/holder below zero")

	pad.free()
	stray.free()
	sys.free()


# ---------------------------------------------------------------------------
# What the seated media says about the run: its label, its system and its save.
# ---------------------------------------------------------------------------

func _test_seated_content() -> void:
	var sys := _system()
	sys.rom_path = "C:/roms/nes/Duck Hunt (World).nes"

	# Nothing seated: the file on disk is all there is to go on.
	_eq(sys.content_label(), "Duck Hunt (World)", "content/label falls back to the file")
	_eq(sys.resolve_systemid(), "nes", "content/system falls back to the machine")
	_eq(sys.memcards()._sram_slot(), "", "content/no cart means no save slot")
	_eq(sys.memcards()._compose_sram_path("fceumm"), "", "content/no cart means no save path")

	var cart := FakeSeated.new()
	cart.game_label = "Duck Hunt"
	cart.save_id = "dh-001"
	cart.systemid = "fds"
	sys._snapped_cartridge = cart

	_eq(sys.content_label(), "Duck Hunt", "content/cart names the game")
	# A Famicom Disk System disc in a NES: the disc decides, because that is what
	# picks the core and the save location.
	_eq(sys.resolve_systemid(), "fds", "content/cart names the system")
	_eq(sys.memcards()._sram_slot(), "dh-001", "content/cart names the save slot")
	_ok(not sys.memcards()._compose_sram_path("fceumm").is_empty(), "content/cart has a save path")

	# A blank label is not a label — the file name is better than an empty plate.
	cart.game_label = ""
	_eq(sys.content_label(), "Duck Hunt (World)", "content/blank cart label falls back")
	cart.systemid = ""
	_eq(sys.resolve_systemid(), "nes", "content/blank cart system falls back")

	# No core resolved and no ROM are both "nothing to persist", not a path built
	# out of empty strings.
	_eq(sys.memcards()._compose_sram_path(""), "", "content/no core means no save path")
	sys.rom_path = ""
	_eq(sys.memcards()._compose_sram_path("fceumm"), "", "content/no rom means no save path")

	cart.free()
	sys.free()


# ---------------------------------------------------------------------------
# When the motor catches on a machine whose tray SLIDES.
# ---------------------------------------------------------------------------

## A front tray takes most of a second to travel, and the disc is bolted to the
## shelf that carries it. MediaTray's gates flip the instant the button is
## pressed — that is what they are for, the well seals and the disc stops being
## liftable there and then — so a spin keyed off `can_spin()` alone had the disc
## turning in the open air the whole way back into the machine.
##
## Driven through `_update_disc_spin` by hand rather than by letting `_process`
## run: this is the one decision under test, and the rest of that frame wants a
## core, a network and an audio route this run has none of.
func _test_front_tray_spin() -> void:
	var sys_scene := load("res://Scenes/Objects/system.tscn") as PackedScene
	var disc_scene := load("res://Scenes/Objects/media/disc.tscn") as PackedScene
	if sys_scene == null or disc_scene == null:
		return
	var sys: Node3D = sys_scene.instantiate()
	# A PS2 has no model_registry row, so it wears the placeholder box, and
	# MediaDimensions.has_front_tray puts a sliding shelf on it.
	sys.systemid = "ps2"
	add_child(sys)
	for i in range(20):
		await get_tree().process_frame

	var drive: SystemTray = sys.disc_tray()
	var bay: ProceduralDiscBay = drive.disc_bay
	var tray: MediaTray = drive.media_tray
	_ok(bay != null and bay.slide_pivot != null and tray != null,
		"tray/a PS2 gets a sliding shelf")
	if bay == null or bay.slide_pivot == null or tray == null:
		sys.queue_free()
		return

	# Seated with the power OFF, so the insert cannot reach for a core.
	var disc: Node3D = disc_scene.instantiate()
	add_child(disc)
	await get_tree().process_frame
	tray.set_open(true, false)
	tray.restore(disc)
	await get_tree().process_frame
	_ok(tray.has_media(), "tray/...and a disc goes in it")
	sys.is_powered_on = true

	# Shut it the way the OPEN button does.
	drive.request_open(false)
	_ok(drive.is_moving(), "tray/the button sets the shelf travelling")
	_ok(tray.can_spin(), "tray/...and seals the well there and then")
	var before := disc.transform.basis

	# Two seconds of drive, every step inside ONE frame. A tween only advances
	# between frames, so the shelf is still travelling for all of them and the
	# loop's length is not borrowed from the thing under test — a loop that ran
	# WHILE is_moving() would stop on its first pass with the gate removed
	# and report a motionless disc either way.
	for i in range(120):
		drive.update_spin(1.0 / 60.0)
	_ok(disc.transform.basis.is_equal_approx(before),
		"tray/a disc still on its way in does not turn")

	# Home: the motor catches, and the same 120 steps turn it.
	await get_tree().create_timer(ProceduralDiscBay.SLIDE_TIME + 0.3).timeout
	_ok(not drive.is_moving(), "tray/the shelf arrives")
	for i in range(120):
		drive.update_spin(1.0 / 60.0)
	_ok(not disc.transform.basis.is_equal_approx(before),
		"tray/...and a disc that is home does turn")

	disc.queue_free()
	sys.queue_free()
	for i in range(4):
		await get_tree().process_frame


# ---------------------------------------------------------------------------
# Taking the media out. A console does not stop when a disc leaves the drive —
# that is what lets Monster Rancher read an arbitrary CD, and what keeps a
# multi-disc game alive between discs — and a floppy machine is the same. Only a
# cartridge deck stops, where pulling the cart takes the program away.
# ---------------------------------------------------------------------------

func _test_media_removal() -> void:
	var tray := _system("psx")
	tray.disc_tray().loader = MediaDimensions.LOADER_TRAY
	_ok(tray.disc_tray().media_survives_removal(), "media/a tray console keeps running")
	tray.free()

	var slot := _system("wii")
	slot.disc_tray().loader = MediaDimensions.LOADER_SLOT
	_ok(slot.disc_tray().media_survives_removal(), "media/a slot console keeps running")
	slot.free()

	# A Neo Geo CD loads under a lift-up lid, the same motion as the PlayStation
	# above. Without a DISC_DIAMETERS row it was not a disc system at all and its
	# discs were moulded as cartridges.
	_ok(MediaDimensions.is_disc_system("neogeocd"), "media/the Neo Geo CD is a disc system")
	_eq(MediaDimensions.disc_loader("neogeocd"), MediaDimensions.LOADER_TRAY,
		"media/and loads under a lid")

	# No disc loader at all, but the media is a floppy — the drive is a slot in
	# the tower's bezel and the machine runs on regardless.
	var floppy := _system("dos")
	_eq(floppy.disc_tray().loader,
		MediaDimensions.LOADER_NONE, "media/a floppy machine has no disc loader")
	_ok(floppy.disc_tray().media_survives_removal(), "media/a floppy machine keeps running")
	floppy.free()

	# The cartridge IS the program. Pulling it stops the machine, as it always has.
	var cart := _system("nes")
	_ok(not cart.disc_tray().media_survives_removal(), "media/a cartridge deck stops")
	cart.free()

	# Whether a swap can reach the core is answered by the core's .info file
	# before the core is even loaded. The live disk_control_ready signal lands
	# some frames into the run, and a disc pulled before it did used to take the
	# no-disk-control path and power the machine off.
	var psx := _system("psx")
	psx.core_name = "pcsx_rearmed"
	_ok(psx.disc_tray().supports_disk_control(), "disk control/declared by a PS1 core")
	psx.free()

	var amiga := _system("amiga")
	amiga.core_name = "puae"
	_ok(amiga.disc_tray().supports_disk_control(), "disk control/declared by a floppy core")
	amiga.free()

	var nes := _system("nes")
	nes.core_name = "fceumm"
	_ok(not nes.disc_tray().supports_disk_control(), "disk control/not declared by a cartridge core")
	# The running core is still the better witness: a core that reports the
	# interface at runtime is believed whatever its .info file says.
	nes.disc_tray().has_disk_control = true
	_ok(nes.disc_tray().supports_disk_control(), "disk control/the live answer wins")
	nes.free()

	var unknown := _system("psx")
	unknown.core_name = "not_a_real_core"
	_ok(not unknown.disc_tray().supports_disk_control(), "disk control/an unknown core claims nothing")
	unknown.free()

	_test_lid_ops()


# ---------------------------------------------------------------------------
# The lid is the drive's sensor: the core's tray follows the LID, not the disc.
# Open it, swap freely, shut it — the core sees one tray cycle and one disc, so
# the swap trick works and a multi-disc game is never told anything else.
# ---------------------------------------------------------------------------

func _test_lid_ops() -> void:
	const NONE := RetroSystem.DISK_OP_NONE
	const EJECT := RetroSystem.DISK_OP_EJECT
	const CLOSE := RetroSystem.DISK_OP_CLOSE

	# Lid up over a drive the core thinks is shut: that is the moment the core
	# learns the disc is unavailable.
	_eq(SystemTray.tray_op_for(true, false, true), EJECT, "lid/opening ejects")
	_eq(SystemTray.tray_op_for(true, false, false), EJECT, "lid/opening an empty drive ejects")
	# Already open as far as the core is concerned — saying it twice would be a
	# second tray cycle the game can see.
	_eq(SystemTray.tray_op_for(true, true, true), NONE, "lid/opening again says nothing")

	# Shutting hands over whatever is in the well, including the disc that was
	# already mounted: a real drive re-reads what it finds.
	_eq(SystemTray.tray_op_for(false, true, true),
		CLOSE, "lid/shutting over a disc hands it over")
	_eq(SystemTray.tray_op_for(false, false, true),
		CLOSE, "lid/shutting over the same disc still re-reads")
	# Nothing in the well: the core keeps waiting with its tray open rather than
	# being told to close on an empty drive.
	_eq(SystemTray.tray_op_for(false, true, false),
		NONE, "lid/shutting over an empty well says nothing")
	_eq(SystemTray.tray_op_for(false, false, false),
		NONE, "lid/shutting an empty drive the core thinks is shut")


# ---------------------------------------------------------------------------
# An EXPANDED port — one a multitap fans out to — is a port to the core like any
# other. It used to be bound by an abridged copy of the cabinet path, and the
# abridgement dropped the device translation, so a gun on a multitap reached
# fceumm as a gamepad. Only the expanded half is reachable here: the cabinet half
# seats a plug into a snap zone and adds a physics exception.
# ---------------------------------------------------------------------------

func _test_expanded_port_binding() -> void:
	var sys := _system()
	sys.controller_ports().controller_info = FCEUMM_PORTS.duplicate(true)
	var gun := FakeSeated.new()
	gun.device_type = DEVICE_LIGHTGUN

	sys.attach_expanded_controller(1, gun)
	_eq(sys.controller_ports().controller_info[1].get("current_id", -1),
		258, "expanded/a gun is announced as the core's gun")
	_eq(sys.port_holder(1), gun, "expanded/the port remembers the peripheral")
	# No cabinet socket, so nothing is recorded as a plug — that array belongs to
	# the sockets, and a stray entry would be released as if a cord were pulled.
	_ok(sys.controller_ports().plugs[1] == null, "expanded/no cabinet plug recorded")

	sys.detach_expanded_controller(1, gun)
	_eq(sys.controller_ports().controller_info[1]["current_id"], 0, "expanded/unplugging clears the port")
	_eq(sys.port_holder(1), null, "expanded/unplugging frees the holder")

	# A port below zero is not a port; binding one used to be caught by the
	# caller, and _bind_port is now the only thing that can catch it.
	sys.attach_expanded_controller(-1, gun)
	_ok(sys.port_holder(0) == null, "expanded/a negative port binds nothing")

	gun.free()
	sys.free()


# ---------------------------------------------------------------------------
# A multitap's SELECT switch. At 5P the tap is its port's device (bsnes knows a
# "Multitap" on the Super NES's second port only, and polls libretro ports 1-4
# through it) and its four sockets are players 2-5; at 2P it is an extension
# cord, its first socket the only live one, the pad there announced as itself.
# The tap's own plug is bound into the console's second socket by the same call
# the socket makes; the socket itself needs a snap zone.
# ---------------------------------------------------------------------------

## bsnes's ports as it declares them: the multitap on port 1 alone.
const BSNES_PORTS: Array = [
	{"port": 0, "controllers": [{"name": "SNES Joypad", "id": 1}, {"name": "SNES Mouse", "id": 2}]},
	{"port": 1, "controllers": [{"name": "SNES Joypad", "id": 1}, {"name": "SNES Mouse", "id": 2},
		{"name": "Multitap", "id": 257}, {"name": "SuperScope", "id": 516}]},
]


func _test_multitap_switch() -> void:
	var sys := _system("snes")
	sys.controller_ports().controller_info = BSNES_PORTS.duplicate(true)
	var tap := (load("res://Scenes/Objects/controllers/retro_multitap.tscn") as PackedScene).instantiate() as RetroMultitap
	add_child(tap)
	# The cord is made on a deferred call.
	await get_tree().process_frame
	await get_tree().process_frame
	var tap_plug: Node3D = tap.get("_cable_plug")
	_ok(tap_plug != null and tap.mode == RetroMultitap.MODE_5P, "multitap/it comes at 5P, with its cord")
	# The desktop pointer reaches the switch, from above and at a slant, rather
	# than the tap's own body round it.
	var knob := tap.get_node_or_null("SelectSwitch") as Node3D
	if knob != null:
		await get_tree().physics_frame
		await get_tree().physics_frame
		var space := tap.get_world_3d().direct_space_state
		for dir: Vector3 in [Vector3.UP, Vector3(0.0, 1.0, 1.0).normalized(), Vector3(0.0, 0.42, 0.91)]:
			var at := knob.global_position
			var target := InteractionResolver.resolve_desktop(space, at + dir * 0.6, at - dir * 0.02, null)
			_ok(target.kind == InteractionTarget.KIND_POINTER and target.pointer_event_target == knob,
				"multitap/the desktop pointer from %s takes the switch (%s)" % [str(dir.snapped(Vector3.ONE * 0.01)), target.kind])
	else:
		_ok(false, "multitap/it has its switch")
	if tap_plug == null:
		tap.queue_free()
		sys.free()
		return
	var pads: Array = []
	for i in RetroMultitap.SUB_PORTS:
		var pad := FakeSeated.new()
		pads.append(pad)
		(tap.get("_sub_plugs") as Array)[i] = pad

	sys.controller_ports().bind(1, tap_plug, 1)
	_eq(sys.controller_ports().controller_info[1].get("current_id", -1), 257, "multitap/at 5P the second port is bsnes's multitap")
	_ok(sys.port_holder(1) == pads[0] and sys.port_holder(2) == pads[1] and sys.port_holder(3) == pads[2]
		and sys.port_holder(4) == pads[3], "multitap/and its sockets are players 2 to 5, the fifth stored too")
	sys.controller_ports().reannounce_all()
	_eq(sys.controller_ports().controller_info[1]["current_id"], 257, "multitap/a core start leaves the multitap on its port")

	tap.set_mode(RetroMultitap.MODE_2P)
	_eq(sys.controller_ports().controller_info[1]["current_id"], 1, "multitap/at 2P its first socket's pad is the port's, as itself")
	_ok(sys.port_holder(1) == pads[0] and sys.port_holder(2) == null and sys.port_holder(4) == null,
		"multitap/and only that socket is live")
	sys.controller_ports().reannounce_all()
	_eq(sys.controller_ports().controller_info[1]["current_id"], 1, "multitap/a core start keeps the pad there")
	tap.call("_on_sub_released", 0)
	pads[0].free()
	sys.reannounce_port(1)
	_eq(sys.controller_ports().controller_info[1]["current_id"], 0, "multitap/at 2P with no pad in it, the port has nothing")

	tap.set_mode(RetroMultitap.MODE_5P)
	_eq(sys.controller_ports().controller_info[1]["current_id"], 257, "multitap/thrown back to 5P, the multitap again")
	_ok(sys.port_holder(2) == pads[1] and sys.port_holder(4) == pads[3], "multitap/with players 3 to 5")
	tap.call("_on_sub_released", 3)
	_eq(sys.controller_ports().controller_info[1]["current_id"], 257, "multitap/a pad pulled from it leaves the multitap on the port")

	for i in range(1, pads.size()):
		if is_instance_valid(pads[i]):
			pads[i].free()
	var cable: Node = tap.get("_cable_instance")
	if is_instance_valid(cable):
		cable.queue_free()
	tap.queue_free()
	sys.free()


# ---------------------------------------------------------------------------
# What a system's slot and ports will accept. One rule, two tables — an object
# that names no system is universal, which is what keeps RetroXR's stand-in
# props and unlabelled legacy media working everywhere.
# ---------------------------------------------------------------------------

## A PlayStation 2's USB sockets: what goes in them, and what the core is told.
## A gun in USB socket 1 and a pad in controller port 1 share the core's port 0,
## which the core splits itself (GunCon 2 on its USB port, the pad on SIO), so
## the gun is what is announced there whichever went in first, and taking either
## out leaves the other announced.
func _test_usb_sockets() -> void:
	var ps2 := _system("ps2")
	var gun := Node3D.new()
	var gun_plug := ControllerPlug.new()
	# What a gun's plug is comes from the gun when the plug is given it.
	gun_plug.set_controller(gun)
	gun_plug.connector = Connectors.USB_A
	gun_plug.device_type = RetroSystem.RETRO_DEVICE_LIGHTGUN
	gun_plug.device_names = PackedStringArray(["guncon 2"])
	var pad := Node3D.new()
	var pad_plug := ControllerPlug.new()
	pad_plug.set_controller(pad)
	pad_plug.systemid = "ps2"
	pad_plug.connector = Connectors.controller_port_of("ps2")
	_ok(ps2.controller_ports().accepts_usb_plug(gun_plug), "usb/a USB socket takes a USB-A plug")
	_ok(not ps2.controller_ports().accepts_plug(gun_plug), "usb/a controller port does not")
	_ok(not ps2.controller_ports().accepts_usb_plug(pad_plug), "usb/and a USB socket takes no pad's plug")

	const GUNCON := 260
	ps2.controller_ports().usb_plugs = [null, null]
	ps2.controller_ports().usb_controllers = [null, null]
	ps2.controller_ports().controller_info = [{"port": 0, "current_id": -1, "controllers": [
		{"name": "DualShock 2", "id": RetroSystem.RETRO_DEVICE_JOYPAD}, {"name": "GunCon 2", "id": GUNCON}]}]
	var told := func() -> int: return int(ps2.controller_ports().controller_info[0]["current_id"])
	ps2.controller_ports().on_usb_snapped(gun_plug, 0)
	_eq(told.call(), GUNCON, "usb/a gun in USB socket 1 is announced on the core's port 0, as the core's GunCon 2")
	_eq(ps2.cabinet_port_of(gun), RetroSystem.USB_SLOT_BASE, "usb/and is saved as in USB socket 1, not a controller port")
	ps2.controller_ports().bind(0, pad_plug, 0)
	_eq(told.call(), GUNCON, "usb/a pad plugged into controller port 1 after it does not take its place")
	ps2.controller_ports().on_usb_released(0)
	_eq(told.call(), RetroSystem.RETRO_DEVICE_JOYPAD, "usb/the gun out, the pad is announced again")
	ps2.controller_ports().unbind(0, pad_plug, 0)
	_eq(told.call(), RetroSystem.RETRO_DEVICE_NONE, "usb/and with both out, nothing")
	ps2.controller_ports().bind(0, pad_plug, 0)
	ps2.controller_ports().on_usb_snapped(gun_plug, 0)
	_eq(told.call(), GUNCON, "usb/the pad in first, the gun still wins the port")
	ps2.controller_ports().unbind(0, pad_plug, 0)
	_eq(told.call(), GUNCON, "usb/and taking the pad out leaves the gun announced")
	ps2.controller_ports().on_usb_released(0)
	for n: Node in [gun_plug, pad_plug, gun, pad, ps2]:
		n.free()


func _test_belongs_here() -> void:
	var nes := _system("nes")
	var cart := FakeSeated.new()

	cart.systemid = "nes"
	_ok(nes.accepts_media(cart), "belongs/its own media fits")
	cart.systemid = "snes"
	_ok(not nes.accepts_media(cart), "belongs/another system's media does not")
	cart.systemid = ""
	_ok(nes.accepts_media(cart), "belongs/unlabelled media fits anywhere")
	# An object with no systemid property at all — a prop that predates the rule.
	var plain := Node3D.new()
	_ok(nes.accepts_media(plain), "belongs/an object naming no system fits")

	cart.systemid = "snes"
	_ok(not nes.controller_ports().accepts_plug(cart), "belongs/the port gate refuses another console's pad")
	cart.systemid = ""
	_ok(nes.controller_ports().accepts_plug(cart), "belongs/an unlabelled plug fits")
	nes.free()

	# Ports are a connector, and consoles that share one take each other's pads.
	var ps2 := _system("ps2")
	cart.systemid = "psx"
	_ok(ps2.controller_ports().accepts_plug(cart), "connector/a PlayStation 2 takes a PlayStation pad")
	ps2.free()
	var gen := _system("genesis")
	cart.systemid = "atari2600"
	_ok(gen.controller_ports().accepts_plug(cart), "connector/a Genesis takes an Atari joystick (DE-9)")
	cart.systemid = "mastersystem"
	_ok(gen.controller_ports().accepts_plug(cart), "connector/and a Master System pad")
	cart.systemid = "saturn"
	_ok(not gen.controller_ports().accepts_plug(cart), "connector/but not a Saturn pad")
	gen.free()
	var vcs := _system("atari2600")
	cart.systemid = "genesis"
	_ok(vcs.controller_ports().accepts_plug(cart), "connector/and an Atari 2600 takes a Genesis pad")
	vcs.free()
	# A plug that says what it is goes by that, not by its systemid.
	var plug := ControllerPlug.new()
	plug.connector = Connectors.WII_EXTENSION
	var wii_box := _system("wii")
	_ok(not wii_box.controller_ports().accepts_plug(plug), "connector/a Wii's ports refuse a Remote extension")
	plug.connector = "gamecube_controller"
	_ok(wii_box.controller_ports().accepts_plug(plug), "connector/and take a GameCube controller plug")
	wii_box.free()
	plug.free()
	_test_usb_sockets()

	# The media table is the console's, and it is not symmetric: a Wii takes a
	# GameCube disc, a GameCube does not take a Wii one.
	var wii := _system("wii")
	cart.systemid = "gc"
	_ok(wii.accepts_media(cart), "belongs/a Wii takes a GameCube disc")
	# ...and the front of the machine agrees with the tray. This case used to
	# read the other way, pinning an empty port table, and the cost of that
	# showed up the day a GameCube-to-Game Boy Advance lead was carried over to
	# the one console in the room that could use it and was silently refused.
	_ok(wii.controller_ports().accepts_plug(cart), "belongs/and a GameCube plug in its front sockets")
	wii.free()

	var cube := _system("gc")
	cart.systemid = "wii"
	_ok(not cube.accepts_media(cart), "belongs/a GameCube refuses a Wii disc")
	cube.free()

	var gba := _system("gba")
	cart.systemid = "gb"
	_ok(gba.accepts_media(cart), "belongs/a GBA takes a Game Boy cart")
	gba.free()

	# Both Game Boys take each other's cartridges: a Color game in a Game Boy boots,
	# and a Color-only one says so on its own screen.
	var dmg := _system("gb")
	cart.systemid = "gbc"
	_ok(dmg.accepts_media(cart), "belongs/a Game Boy takes a Game Boy Color cart")
	dmg.free()
	var cgb := _system("gbc")
	cart.systemid = "gb"
	_ok(cgb.accepts_media(cart), "belongs/a Game Boy Color takes a Game Boy cart")
	cart.systemid = "gba"
	_ok(not cgb.accepts_media(cart), "belongs/but not an Advance cart")
	cgb.free()

	plain.free()
	cart.free()


# ---------------------------------------------------------------------------
# Which core and which directory this machine runs from. Every path asks these
# two — the options panel, netplay, the SRAM paths, achievements and the power
# button — so a machine that answered them itself would run a different core
# from the one the panel was editing.
# ---------------------------------------------------------------------------

func _test_core_resolution() -> void:
	var sys := _system("nes")

	sys.core_name = "some_core"
	_eq(sys.resolve_core_name(), "some_core", "resolve/a named core wins")

	# The fallback reads core_defaults.json, and NOTHING seeds that file --
	# OPTIONS > Cores writes it when a player picks a default, and until someone
	# does there is no file and every system resolves to "". So asserting that a
	# real system has a non-empty default passes on a machine that has been used
	# and fails on every fresh one, which is what CI reported.
	#
	# Write a default of its own instead, under a systemid no console uses, and
	# put the file back byte for byte. CoreDefaults.default_path() is derived from
	# the core root and cannot be pointed at a scratch dir, so the player's real
	# file is the only one there is to write.
	var path := CoreDefaults.default_path()
	var had := FileAccess.file_exists(path)
	var before := FileAccess.get_file_as_bytes(path) if had else PackedByteArray()
	var seeded := CoreDefaults.new()
	seeded.setup(path)
	seeded.set_default_core(_RESOLVE_SYS, "selftest_core")
	seeded.save()

	sys.core_name = ""
	sys.systemid = _RESOLVE_SYS
	_eq(sys.resolve_core_name(),
		"selftest_core", "resolve/a system with a default falls back to it")
	sys.systemid = ""
	_eq(sys.resolve_core_name(), "", "resolve/nothing to go on")

	if had:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_buffer(before)
		f.close()
	else:
		DirAccess.remove_absolute(path)
	_eq(FileAccess.file_exists(path),
		had, "resolve/the player's own defaults are put back")
	# One check whether or not the player had a file: a case that only exists
	# on a used machine is a case count that lies to the baseline guard.
	_ok(FileAccess.get_file_as_bytes(path) == before, "resolve/byte for byte")

	sys.core_directory = "C:/somewhere/libretro"
	_eq(sys._resolve_dir(), "C:/somewhere/libretro", "resolve/a named directory wins")
	sys.core_directory = ""
	_eq(sys._resolve_dir(),
		CoreDownloadManager.default_core_root(), "resolve/the directory falls back to the core root")

	sys.free()


# ---------------------------------------------------------------------------
# The forced-options merge. A shell pins the options its screen needs before
# every launch, into the same <core>.opt file the running core loads and the
# options panel edits — so the merge has to leave the player's own keys alone,
# and it must not rewrite the file when nothing moved (a rewrite reorders it).
# ---------------------------------------------------------------------------

func _test_forced_options_merge() -> void:
	var root := "user://__system_selftest"
	var core := "selftest_core"
	var path := CoreOptionsStore.opt_path(root, core)

	_ok(not CoreOptionsStore.merge_values(root, core, {}), "forced/nothing forced writes nothing")
	_ok(not FileAccess.file_exists(path), "forced/and creates no file")

	# The player's own settings, as a run would have left them.
	CoreOptionsStore.save_values(root, core, {"user_key": "mine", "vb_3dmode": "anaglyph"})

	_ok(CoreOptionsStore.merge_values(root, core, {"vb_3dmode": "sidebyside"}),
		"forced/a new pin is written")
	var after := CoreOptionsStore.load_values(root, core)
	_eq(after.get("vb_3dmode", ""), "sidebyside", "forced/the pin took")
	_eq(after.get("user_key", ""), "mine", "forced/the player's own key survives")

	# Already pinned: no write at all, so the file keeps its bytes and its order.
	var before_time := FileAccess.get_modified_time(path)
	_ok(not CoreOptionsStore.merge_values(root, core, {"vb_3dmode": "sidebyside"}),
		"forced/an unchanged pin rewrites nothing")
	_eq(FileAccess.get_modified_time(path), before_time, "forced/the file was left alone")

	# Values arrive from a model as ints and bools as often as strings.
	_ok(CoreOptionsStore.merge_values(root, core, {"citra_factor_3d": 0}),
		"forced/a non-string value is written")
	_eq(CoreOptionsStore.load_values(root, core).get("citra_factor_3d", ""),
		"0", "forced/and reads back as its text")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CoreOptionsStore.opt_dir(root)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(root))
	_ok(not FileAccess.file_exists(path), "forced/cleaned up")


# ---------------------------------------------------------------------------
# Save states: the pure half — ids, paths, the thumbnail, and the disk round
# trip. Capture needs a live core and lives in DevTools/state/state_probe.tscn; what is
# here is everything that decides WHERE a state goes and WHAT it looks like.
# ---------------------------------------------------------------------------

func _test_state_paths() -> void:
	# The id is the row's identity and outlives every overwrite, so it has to be
	# unique per capture and recognisable on sight.
	var seen := {}
	for i in range(200):
		seen[StatePaths.mint_id()] = true
	_eq(seen.size(), 200, "state/200 ids are 200 ids")
	var one := StatePaths.mint_id()
	_ok(StatePaths.is_state_id(one), "state/an id reads as one", one)
	_ok(not StatePaths.is_state_id("autosave"), "state/a stray file does not")
	_ok(not StatePaths.is_state_id("1787000000000"), "state/nor does a bare timestamp")
	_ok(not StatePaths.is_state_id("../../etc/passwd"), "state/nor does a path traversal")

	# The three files are siblings sharing a basename: that is what lets delete
	# find them without an index, and what lets an overwrite keep its picture.
	var sp := StatePaths.state_path("fceumm", "C:/roms/nes/Game (USA).nes", one)
	var shot := StatePaths.shot_path("fceumm", "C:/roms/nes/Game (USA).nes", one)
	var meta := StatePaths.meta_path("fceumm", "C:/roms/nes/Game (USA).nes", one)
	_eq([sp.get_basename(), shot.get_basename(), meta.get_basename()],
		[sp.get_basename(), sp.get_basename(), sp.get_basename()],
		"state/paths differ only by extension")
	_eq(sp.get_extension(), "state", "state/the state is a .state")
	_ok(sp.contains("fceumm"), "state/keyed by core", sp)
	_ok(sp.contains("Game (USA)"), "state/and by game", sp)
	# Two cores running the same game keep separate folders — a state is only
	# ever meaningful to the core that wrote it.
	_ok(StatePaths.game_dir("nestopia", "C:/roms/nes/Game (USA).nes") != StatePaths.game_dir("fceumm", "C:/roms/nes/Game (USA).nes"),
		"state/another core is another folder")
	# ...but the same game reached by a different path is the same folder, which
	# is what lets a ROM be moved without losing its states.
	_eq(StatePaths.game_dir("fceumm", "D:/elsewhere/Game (USA).nes"),
		StatePaths.game_dir("fceumm", "C:/roms/nes/Game (USA).nes"),
		"state/the same game moved is the same folder")


func _test_state_thumbnail() -> void:
	# The core hands over RGBA8 with every pixel at alpha 0 — it draws opaque and
	# never writes the channel. A thumbnail that keeps it saves a fully
	# transparent rectangle, which is what this shipped as the first time.
	var frame := Image.create(256, 224, false, Image.FORMAT_RGBA8)
	frame.fill(Color(0.2, 0.6, 0.9, 0.0))
	var thumb := StatePaths.thumbnail(frame)
	_eq(thumb.get_format(), Image.FORMAT_RGB8, "thumb/alpha is dropped")
	_eq(thumb.get_pixel(thumb.get_width() / 2, thumb.get_height() / 2).a,
		1.0, "thumb/the picture survives it")
	# Downscale keeps the aspect: a 4:3 frame must not come back square.
	_eq(thumb.get_width(), StatePaths.THUMB_MAX_W, "thumb/scaled to the box")
	_eq(thumb.get_height(), 168, "thumb/aspect kept")
	_ok(frame.get_width() == 256 and frame.get_format() == Image.FORMAT_RGBA8,
		"thumb/the source is left alone")

	# Never upscaled. Blowing a Game Boy frame up to fill the box only makes it
	# blurry, and the row centres it instead.
	var gb := Image.create(160, 144, false, Image.FORMAT_RGBA8)
	gb.fill(Color(1, 1, 1, 0))
	var small := StatePaths.thumbnail(gb)
	_eq(small.get_size(), Vector2i(160, 144), "thumb/a small frame is left at its size")


func _test_state_disk_round_trip() -> void:
	# A scratch core name, so this writes beside the player's real states without
	# ever being able to collide with one.
	var core := "__state_selftest"
	var rom := "selftest.nes"
	var dir := StatePaths.game_dir(core, rom)
	if DirAccess.dir_exists_absolute(dir):
		for f: String in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(f))

	_eq(StatePaths.list_states(core, rom).size(), 0, "disk/nothing is listed to start")

	var id := StatePaths.mint_id()
	var job := StatePaths.Job.new()
	job.state_path = StatePaths.state_path(core, rom, id)
	job.shot_path = StatePaths.shot_path(core, rom, id)
	job.meta_path = StatePaths.meta_path(core, rom, id)
	job.data = "the core".to_utf8_buffer()
	job.shot = Image.create(64, 48, false, Image.FORMAT_RGBA8)
	job.shot.fill(Color(1, 0, 0, 0))
	job.frame = 4242
	job.core = core
	job.rom = rom
	job.created_at = 1000
	_eq(StatePaths.write_job(job), "", "disk/the write reports no error")

	var rows := StatePaths.list_states(core, rom)
	_eq(rows.size(), 1, "disk/one state is listed")
	if rows.size() == 1:
		_eq(rows[0]["state_id"], id, "disk/under its own id")
		_ok(not str(rows[0]["shot"]).is_empty(), "disk/with its picture")
		_eq(int(rows[0]["bytes"]), job.data.size(), "disk/and its size")
	var meta := StatePaths.read_meta(core, rom, id)
	_eq(int(meta.get("frame", -1)), 4242, "disk/the sidecar carries the frame")
	_eq(int(meta.get("created_at", -1)), 1000, "disk/and the birthday")

	# Overwrite: the same id, new contents, and the birthday is NOT restamped —
	# that is what makes a row behave like a slot rather than a new entry.
	job.data = "a longer core image".to_utf8_buffer()
	job.frame = 9999
	job.created_at = 2000
	_eq(StatePaths.write_job(job), "", "disk/the overwrite reports no error")
	_eq(StatePaths.list_states(core, rom).size(), 1, "disk/still one state")
	var meta2 := StatePaths.read_meta(core, rom, id)
	_eq(int(meta2.get("frame", -1)), 9999, "disk/the frame moved on")
	_eq(int(meta2.get("created_at", -1)), 1000, "disk/the birthday did not")
	_ok(int(meta2.get("updated_at", 0)) > 0, "disk/updated_at is stamped")

	# Nothing half-written is ever offered: the promote is a rename, so a .part
	# left behind by a crash is invisible to the list.
	var stray := FileAccess.open(job.state_path + ".part", FileAccess.WRITE)
	stray.store_string("half")
	stray.close()
	_eq(StatePaths.list_states(core, rom).size(), 1, "disk/a .part is not a state")
	DirAccess.remove_absolute(job.state_path + ".part")

	_eq(StatePaths.total_bytes(core, rom), job.data.size() + NetFileTransfer.size_of(job.shot_path),
		"disk/total_bytes counts the picture too")

	_ok(StatePaths.delete_state(core, rom, id), "disk/delete succeeds")
	_eq(StatePaths.list_states(core, rom).size(), 0, "disk/and the list is empty")
	_ok(not FileAccess.file_exists(job.shot_path), "disk/the picture went with it")
	_ok(not FileAccess.file_exists(job.meta_path), "disk/and the sidecar")
	_ok(not StatePaths.delete_state(core, rom, id), "disk/deleting it twice is not a success")
	_ok(not StatePaths.delete_state(core, rom, "../../boot"),
		"disk/nor is deleting something that is not an id")
	DirAccess.remove_absolute(dir)


# ---------------------------------------------------------------------------
# BIOS boot: seeding a default, the table that decides what is offered, and the
# power button's own verdict. What a real core does with an empty disc needs a
# real core and a real BIOS and lives in DevTools/cores/bios_boot_probe.tscn.
# ---------------------------------------------------------------------------

func _test_bios_seed() -> void:
	var root := "user://__biosboot_selftest"
	var core := "selftest_core"
	var path := CoreOptionsStore.opt_path(root, core)

	_ok(not CoreOptionsStore.seed_values(root, core, {}), "seed/nothing to seed writes nothing")
	_ok(not FileAccess.file_exists(path), "seed/and creates no file")

	_ok(CoreOptionsStore.seed_values(root, core, {"splash": "enabled"}),
		"seed/a fresh key is written")
	_eq(CoreOptionsStore.load_values(root, core).get("splash", ""),
		"enabled", "seed/the default took")

	# The whole point of a default: the player turns it off and it STAYS off.
	# merge_values would put it back on at the next power-on.
	CoreOptionsStore.set_value(root, core, "splash", "disabled")
	_ok(not CoreOptionsStore.seed_values(root, core, {"splash": "enabled"}),
		"seed/seeding twice writes nothing")
	_eq(CoreOptionsStore.load_values(root, core).get("splash", ""),
		"disabled", "seed/the player's choice survives")

	# A core serialises its WHOLE option set on shutdown, so after one run every
	# key it declares is already in the file. Presence must not be mistaken for
	# "already seeded" or a BIOS installed later would never take effect.
	CoreOptionsStore.save_values(root, core, {"splash": "disabled", "later": "off"})
	_ok(CoreOptionsStore.seed_values(root, core, {"later": "on"}),
		"seed/a key the core already wrote is still seedable")
	var after := CoreOptionsStore.load_values(root, core)
	_eq(after.get("later", ""), "on", "seed/and takes")
	_eq(after.get("splash", ""), "disabled", "seed/without disturbing its neighbours")

	# The record is per (core, key). genesis_plus_gx_bios really is shared by
	# five machines under one core, so the key alone cannot be the identity.
	_ok(CoreOptionsStore.seed_values(root, "other_core", {"later": "on"}),
		"seed/another core's same key is untouched")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(
		CoreOptionsStore.opt_path(root, "other_core")))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CoreOptionsStore.opt_dir(root)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CoreOptionsStore.seeded_path(root)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(root))
	_ok(not FileAccess.file_exists(path), "seed/cleaned up")


func _test_neo_geo_cd_cores() -> void:
	var db := CoreInfoDatabase.shared()

	# neocd owns the id outright, so it needs nothing declared to be found.
	var owners: Array[String] = []
	for entry: Dictionary in db.get_by_systemid("neogeocd"):
		owners.append(str(entry.get("corename", "")))
	_ok(owners.has("NeoCD"), "neogeocd/neocd serves it")

	# Geolith reads the CD too — its firmware list declares neocd.zip and
	# neocdz.zip as required — but a core is only offered under a platform it
	# NAMES, so without secondary_systemids it was reachable as an AES only.
	_ok(owners.has("Geolith"), "neogeocd/geolith serves it as well")
	_ok(CoreInfoDatabase.systemids_of(db.get_by_core_name("geolith")).has("neogeo"),
		"neogeocd/and still serves the cartridge Neo Geo")

	# A CHD is the point of the whole platform: the library stores these discs
	# converted, so an extension list without chd files none of them.
	var exts := CoreInfoDatabase.extensions_for_systemid("neogeocd")
	_ok(exts.has("cue"), "neogeocd/reads cue")
	_ok(exts.has("chd"), "neogeocd/reads chd")
	# Geolith contributes only its declared subset, never its whole list.
	_ok(not exts.has("neo"), "neogeocd/does not inherit the cartridge .neo")


## SuperGrafx is not an ExpansionCatalog accessory: it is the PC Engine's own
## enhanced hardware variant, reached the same way Game Gear/Sega CD/32X are —
## a core declares it as a secondary systemid, and the generic Cores > Manager
## scan (cores_view.gd, over the installed core library) and SystemInfo pick it
## up with no code of their own naming it. There was no gap to close here; this
## is the regression guard for the mechanism that already closed it.
func _test_supergrafx_core() -> void:
	var db := CoreInfoDatabase.shared()
	var entry: Dictionary = db.get_by_core_name("mednafen_supergrafx")
	_ok(not entry.is_empty(), "supergrafx/mednafen_supergrafx is a known core")
	_ok(CoreInfoDatabase.systemids_of(entry).has("supergrafx"),
		"supergrafx/and declares the supergrafx systemid")
	_ok(db.is_secondary_systemid("supergrafx"),
		"supergrafx/which is reached only through that declaration")
	_ok(not CoreInfoDatabase.systemids_of(db.get_by_core_name("mednafen_pce_fast")) .has("supergrafx"),
		"supergrafx/mednafen_pce_fast does not declare it — why the recommendation " + "is mednafen_supergrafx and not the lighter core")

	var info := SystemInfo.for_system("supergrafx")
	_ok(info != null, "supergrafx/has its own SystemInfo descriptor")
	_ok(info != null and info.display_name == "PC Engine SuperGrafx",
		"supergrafx/named distinctly from the plain PC Engine")
	_eq(db.get_systemname_for_id("supergrafx"),
		"PC Engine SuperGrafx", "supergrafx/and that name is what the core scan would show a player")


func _test_bios_boot_table() -> void:
	var db := CoreInfoDatabase.shared()
	for key: String in BiosBoot._ROWS:
		var parts := key.split("/", false)
		_eq(parts.size(), 2, "table/%s is keyed core-then-systemid" % key)
		if parts.size() != 2:
			continue
		_ok(not db.get_by_core_name(parts[0]).is_empty(), "table/%s names a real core" % key)
		# "amiga:a1200" is one machine of the Amiga's, with a ROM of its own.
		_ok(ResourceLoader.exists("res://SystemInfo/%s.tres" % parts[1].get_slice(":", 0)),
			"table/%s names a real system" % key)
		var row: Dictionary = BiosBoot._ROWS[key]
		# The Wii's is the System Menu in its NAND, the Wii U's its Wii U Menu in
		# mlc01: no .info declares either. VICE carries the Commodore ROMs inside.
		# blueMSX's are whole sets, which MsxMachine finds.
		_ok(not (row.get("boot_rom", []) as Array).is_empty() or bool(row.get("wii_menu", false))
			or bool(row.get("wiiu_menu", false)) or bool(row.get("rom_in_core", false))
			or bool(row.get("machine_sets", false)) or row.has("save_media"),
			"table/%s declares a boot rom" % key)
		for opt_key: String in (row.get("splash", {}) as Dictionary):
			_ok(not opt_key.strip_edges().is_empty(), "table/%s option %s is named" % [key, opt_key])

	# Keyed on the PAIR. One core, five Sega machines, five different boot ROMs
	# — read by core alone this would offer a Game Gear the Mega Drive's.
	_eq(BiosBoot.entry("genesis_plus_gx", "genesis").get("boot_rom", []),
		["bios_MD.bin"], "table/a Mega Drive wants its own boot rom")
	_eq(BiosBoot.entry("genesis_plus_gx", "gamegear").get("boot_rom", []),
		["bios.gg"], "table/a Game Gear wants its own")

	# Measured, and the natural guess is the wrong way round: pcee2 says
	# pcsx2_fast_boot where LRPS2 says pcsx2_fastboot.
	_ok((BiosBoot.entry("pcee2", "ps2").get("splash", {}) as Dictionary) .has("pcsx2_fast_boot"),
		"table/pcee2 uses fast_boot")
	_ok((BiosBoot.entry("pcsx2", "ps2").get("splash", {}) as Dictionary) .has("pcsx2_fastboot"),
		"table/pcsx2 uses fastboot")

	# Measured per core: a zero-byte image, a silent audio track, or nothing.
	_eq(BiosBoot.empty_media_extension("pcsx_rearmed", "psx"),
		"cue", "table/a PlayStation takes a blank disc")
	_eq(BiosBoot.empty_media_track("pcsx_rearmed", "psx"),
		"", "table/a zero-byte one")
	_eq(BiosBoot.empty_media_extension("mednafen_saturn", "saturn"),
		"cue", "table/a Saturn takes a disc image")
	_eq(BiosBoot.empty_media_track("mednafen_saturn", "saturn"),
		"audio", "table/holding one silent audio track")
	_ok(BiosBoot.boots_with_no_content("flycast", "dreamcast"),
		"table/a Dreamcast starts with nothing at all")
	_ok(BiosBoot.boots_with_no_content("pcsx2", "ps2"),
		"table/so does a PS2 on LRPS2")
	_ok(BiosBoot.boots_with_no_content("dolphin", "gc"),
		"table/and a GameCube, into its IPL")
	_ok(not BiosBoot.boots_with_no_content("pcee2", "ps2"),
		"table/but not on pcee2, which refuses a no-content start")
	# The C64 and the VIC-20 start to BASIC with nothing in them (measured), and
	# their ROMs are in VICE, so no file gates it.
	# The C128's row is the 64's on x128, not measured (no x128 core on the probe machine).
	# The Amiga starts to its Kickstart's insert-disk hand with an empty drive (no game
	# measured: no Kickstart on the probe machine), and only with a Kickstart file.
	_ok(BiosBoot.boots_with_no_content("puae", "amiga"), "table/an Amiga on PUAE starts with nothing in it")
	_ok((BiosBoot.entry("puae", "amiga").get("boot_rom", []) as Array).has("kick34005.A500"),
		"table/once Kickstart 1.3 (kick34005.A500) is in system/")
	for pair: Array in [["vice_x64sc", "c64"], ["vice_xvic", "vic20"], ["vice_x128", "commodore_c128"]]:
		_ok(BiosBoot.boots_with_no_content(pair[0], pair[1]),
			"table/a %s on %s starts with nothing in it" % [pair[1], pair[0]])
		_ok(BiosBoot.boot_rom_present(pair[0], pair[1]),
			"table/its BASIC is in the core, no BIOS file wanted")
		_ok(BiosBoot.can_boot_empty(pair[0], pair[1]),
			"table/so an empty %s switches on" % pair[1])
		_ok(BiosBoot.empty_boot_options(pair[0], pair[1]).is_empty()
				and BiosBoot.splash_options(pair[0], pair[1]).is_empty(),
			"table/and pins no core options")
		_eq(BiosBoot.boot_rom_paths(pair[0], pair[1]), [],
			"table/nor fingerprints a firmware file")
	_ok(not BiosBoot.can_boot_empty("vice_x64", "c64"),
		"table/unmeasured plain x64 keeps saying no game")
	for sys_id: String in ["c64", "vic20", "commodore_c128"]:
		_ok(BiosBoot.can_boot_empty(CoreRecommendations.core_for(sys_id), sys_id),
			"table/the %s's recommended core is the one measured" % sys_id)
	_eq(BiosBoot.empty_media_file("cue").get_file(), "no_disc.cue",
		"table/the zero-byte image keeps its name")
	var sheet_path := BiosBoot.empty_media_for("mednafen_saturn", "saturn")
	_eq(sheet_path.get_file(), "no_disc_audio.cue", "table/the Saturn's image is its own file")
	var bin_path := sheet_path.get_basename() + ".bin"
	_ok(FileAccess.file_exists(bin_path)
		and FileAccess.open(bin_path, FileAccess.READ).get_length() == 300 * 2352,
		"table/over four seconds of silence")
	_ok(FileAccess.get_file_as_string(sheet_path).contains(
		'FILE "no_disc_audio.bin" BINARY\n  TRACK 01 AUDIO'),
		"table/as one audio track of that file")
	_ok(BiosBoot.is_empty_media(sheet_path) and BiosBoot.is_empty_media(BiosBoot.empty_media_file("cue")),
		"table/both images are recognized as blank")
	_ok(not BiosBoot.is_empty_media("/roms/psx/no_disc_game.cue"),
		"table/a game in the library is not, whatever it is called")
	_eq(BiosBoot.empty_boot_options("mgba", "gba").get("mgba_skip_bios"),
		"OFF",
		"table/a cartridge-less GBA pins its real BIOS path")
	_eq(BiosBoot.empty_boot_options("pcsx_rearmed", "psx").get("pcsx_rearmed_bios"),
		"auto",
		"table/an empty PlayStation pins automatic real BIOS selection")
	_eq(BiosBoot.boot_rom_paths("mgba", "gba"),
		["gba_bios.bin"], "table/the GBA fingerprint names its boot ROM")
	_eq(BiosBoot.empty_media_extension("dolphin", "gc"),
		"", "table/a GameCube does not")
	_eq(BiosBoot.empty_media_extension("fceumm", "nes"),
		"", "table/nor does a machine with no row")

	# The PSP: its XMB is a file of the firmware in the core's own NAND.
	var psp := BiosBoot.entry("ppsspp", "psp")
	var xmb := BiosBoot.save_media_file("ppsspp", "psp")
	_eq(xmb, SramPaths.core_save_dir("ppsspp").path_join("PSP/NAND/flash0/vsh/module/vshmain.prx"),
		"xmb/the shell is looked for in the core's NAND")
	_eq(BiosBoot.save_media_file("pcsx_rearmed", "psx"), "", "xmb/and only a PSP has one")
	_ok(BiosBoot.is_empty_media(xmb), "xmb/the shell is not a game")
	_ok(not BiosBoot.is_empty_media("/roms/psp/vshmain.prx"), "xmb/a file of that name elsewhere is")
	_ok(not BiosBoot.boots_with_no_content("ppsspp", "psp"), "xmb/it is handed over as content")
	var nand := OS.get_user_data_dir().path_join("selftest_psp_nand")
	_ok(not BiosBoot.save_media_present_at(nand, psp), "xmb/no firmware, no XMB")
	for rel: String in [str(psp["save_media"]), str((psp["save_media_needs"] as Array)[0])]:
		_ok(not BiosBoot.save_media_present_at(nand, psp), "xmb/nor with part of it")
		DirAccess.make_dir_recursive_absolute(nand.path_join(rel).get_base_dir())
		var f := FileAccess.open(nand.path_join(rel), FileAccess.WRITE)
		f.store_string("x")
		f.close()
	_ok(BiosBoot.save_media_present_at(nand, psp), "xmb/the shell and its version are enough")
	for rel: String in [str(psp["save_media"]), str((psp["save_media_needs"] as Array)[0])]:
		DirAccess.remove_absolute(nand.path_join(rel))
		var dir := nand.path_join(rel).get_base_dir()
		while dir.length() >= nand.length() and DirAccess.remove_absolute(dir) == OK:
			dir = dir.get_base_dir()
	var installed := BiosBoot.boot_rom_present("ppsspp", "psp")
	_eq(BiosBoot.can_boot_empty("ppsspp", "psp"), installed,
		"xmb/a PSP switches on empty exactly when its firmware is installed")
	_eq(BiosBoot.empty_media_for("ppsspp", "psp"), xmb if installed else "",
		"xmb/and is then handed the shell")

	_eq(BiosBoot.session_options("ppsspp", "psp"), {"ppsspp_start_in_xmb": "disabled"},
		"xmb/a session starts the game, whatever the player picked")
	_ok(not BiosBoot.pinned_keys_for_core("ppsspp").has("ppsspp_start_in_xmb"),
		"xmb/and outside one it is the player's own option")

	# The DS: three cores, three different ways to an empty menu (measured).
	_ok(BiosBoot.boots_with_no_content("melondsds", "nds"),
		"table/melonDS DS starts with no card at all")
	_eq(BiosBoot.empty_media_extension("melonds", "nds"), "nds",
		"table/legacy melonDS takes a blank card image instead")
	_ok(not BiosBoot.boots_with_no_content("desmume", "nds")
			and BiosBoot.empty_media_extension("desmume", "nds").is_empty(),
		"table/DeSmuME cannot start empty")
	_eq(BiosBoot.entry("desmume", "nds").get("splash", {}).get("desmume_boot_into_bios", ""),
		"enabled", "table/but boots a card through the home screen")
	_eq(BiosBoot.boot_rom_paths("melondsds", "nds"), ["firmware.bin", "bios7.bin", "bios9.bin"],
		"table/the DS menu needs its firmware AND both BIOSes, and netplay fingerprints all three")
	_ok(not (BiosBoot.entry("melondsds", "nds").get("splash", {}) as Dictionary).has("melonds_console_mode"),
		"table/DS or DSi stays the player's choice")
	_ok(BiosBoot.entry("selftest_core", "nes").is_empty(), "table/an unknown pair offers nothing")
	_ok(BiosBoot.splash_options("selftest_core", "nes").is_empty(), "table/and no splash")
	_ok(BiosBoot.missing_required("selftest_core").is_empty(),
		"table/a core with no .info requires nothing")
	# The pair is required: a core alone names no machine.
	_ok(BiosBoot.entry("pcsx_rearmed", "").is_empty(), "table/no systemid is not a match")


# ---------------------------------------------------------------------------
# The BIOS options are PINNED, and the switch that hands them back.
#
# Two halves of one row and they are reached differently: a loaded game plays
# its boot ROM through `splash`, an empty slot reaches the BIOS through
# `empty_options`, and which one applies is read from what is in the slot.
# ---------------------------------------------------------------------------

## The Wii's empty-tray boot. Its "BIOS" is the System Menu in dolphin's NAND,
## which the core installs (WiiSystemMenu); these cases cover the half RetroXR
## owns. The install itself needs the network: DevTools/cores/wii_menu_update_probe.
func _test_wii_system_menu() -> void:
	# One dolphin.opt serves both machines, so each run pins which console it is:
	# a GameCube after a Wii must not read the Wii's "boot discs through the menu".
	_eq(ForcedCoreOptions.dolphin_console("dolphin", "wii").get("dolphin_console"),
		"wii", "wii/a Wii says it is one on every run")
	_eq(ForcedCoreOptions.dolphin_console("dolphin", "gc").get("dolphin_console"),
		"gamecube", "wii/and a GameCube pins it back")
	_ok(ForcedCoreOptions.all("dolphin", "gc", "/roms/gc/game.rvz", [], "gamecube",
		[] as Array[bool], "").get("dolphin_console") == "gamecube",
		"wii/a GameCube with a disc in pins it too, not only an empty one")
	_ok(ForcedCoreOptions.dolphin_console("snes9x", "wii").is_empty(),
		"wii/and no other core is told")
	_eq(BiosBoot.empty_boot_options("dolphin", "wii").get("dolphin_console"),
		"wii", "wii/an empty Wii names its console in the boot spec")
	_ok(BiosBoot.boots_with_no_content("dolphin", "wii"),
		"wii/an empty Wii starts with no content")
	# A disc boots through the menu, like the hardware. Gated on the menu being
	# installed by splash_options itself (boot_rom_present -> is_installed).
	_eq((BiosBoot.entry("dolphin", "wii").get("splash", {}) as Dictionary)
		.get("dolphin_disc_based_games_boot_to_wii_menu"), "enabled",
		"wii/a disc goes through the Disc Channel")
	_ok(not (BiosBoot.entry("dolphin", "gc").get("splash", {}) as Dictionary)
		.has("dolphin_disc_based_games_boot_to_wii_menu"),
		"wii/a GameCube's disc does not")
	_ok(BiosBoot.pinned_keys_for_core("dolphin").has("dolphin_disc_based_games_boot_to_wii_menu"),
		"wii/the core manager shows the menu option locked")

	# A NAND built by hand: the menu's TMD names its IOS at 0x184 and its version
	# at 0x1DC, big-endian. Its region field (0x19C) is 0 on a real menu of ANY
	# region, so it stays 0 here: the region is the version's low nibble.
	var save := "user://__wiimenu_selftest"
	_rmtree(save)
	var tmd := PackedByteArray()
	tmd.resize(0x1E4)
	tmd.encode_u32(0x184, 0x01000000)          # 00000001, big-endian
	tmd.encode_u32(0x188, 0x50000000)          # 00000050: IOS80
	tmd[0x1DC] = 0x02
	tmd[0x1DD] = 0x01                          # 513
	var menu := save.path_join(WiiSystemMenu.TMD_PATH)
	DirAccess.make_dir_recursive_absolute(menu.get_base_dir())
	var f := FileAccess.open(menu, FileAccess.WRITE)
	f.store_buffer(tmd)
	f.close()
	# Dolphin installs the menu second of 58 titles: a cancelled update leaves
	# exactly this, and it boots to a black screen.
	_ok(not WiiSystemMenu.is_installed_at(save),
		"wii/a menu with no IOS under it is not installed")
	var ios := save.path_join("User/Wii/title/00000001/00000050/content/title.tmd")
	DirAccess.make_dir_recursive_absolute(ios.get_base_dir())
	f = FileAccess.open(ios, FileAccess.WRITE)
	f.store_buffer(PackedByteArray([0]))
	f.close()
	_ok(WiiSystemMenu.is_installed_at(save), "wii/with IOS80 it is")
	_eq(WiiSystemMenu.installed_region_at(save), "USA",
		"wii/4.3U reads as USA from its version, not the zero region field")
	_rmtree(save)
	_ok(not WiiSystemMenu.is_installed_at(save), "wii/and an empty NAND is not")

	_eq(WiiSystemMenu.next_region("KOR"), "USA", "wii/the region button wraps")
	_ok(WiiSystemMenu.REGIONS.has(WiiSystemMenu.default_region()),
		"wii/the locale always lands on a real region")
	_ok(WiiSystemMenu.succeeded(WiiSystemMenu.RESULT_UP_TO_DATE),
		"wii/already up to date is a success")
	_ok(not WiiSystemMenu.succeeded(WiiSystemMenu.RESULT_CANCELLED)
		and WiiSystemMenu.result_text(-2).contains("too old"),
		"wii/a cancel is not, and an old core says so")


func _test_bios_pinned_options() -> void:
	# The empty-slot half. This is the case that used to reach netplay and
	# nothing else: net_boot_spec read it, the local power-on path never did, so
	# a saved mgba_skip_bios = ON skipped the BIOS with nothing to put it back.
	_eq(BiosBoot.pinned_options("mgba", "gba", true).get("mgba_skip_bios", ""),
		"OFF",
		"pin/an empty slot pins the boot ROM on")
	_eq(BiosBoot.pinned_options("mgba", "gba", true).get("mgba_use_bios", ""),
		"ON",
		"pin/and the BIOS itself in use")

	# The loaded-game half is gated on the boot ROM being installed, so on a box
	# with none it is empty — pinning a core to run a file that is not there
	# turns a machine that played games into a black screen.
	_ok(BiosBoot.pinned_options("selftest_core", "nes", true).is_empty() and BiosBoot.pinned_options("selftest_core", "nes", false).is_empty(),
		"pin/an unknown pair pins nothing either way")

	# Keys only, and both halves of every row for the core: the core manager
	# edits a core with no machine in front of it and has no systemid to ask
	# with.
	var mgba_keys := BiosBoot.pinned_keys_for_core("mgba")
	_ok(mgba_keys.has("mgba_skip_bios") and mgba_keys.has("mgba_use_bios"),
		"pin/a core's key set covers its empty-slot half")
	_ok(BiosBoot.pinned_keys_for_core("genesis_plus_gx").has("genesis_plus_gx_bios"),
		"pin/one core's five Sega machines fold into one key")
	_ok(BiosBoot.pinned_keys_for_core("selftest_core").is_empty(),
		"pin/a core with no row pins no keys")
	_ok(BiosBoot.pinned_keys_for_core("").is_empty(), "pin/and no core names none")
	# A key from ANOTHER core's row must not leak in — pcee2 and pcsx2 spell the
	# same switch differently, and one table read by core alone would offer each
	# the other's no-op.
	_ok(not BiosBoot.pinned_keys_for_core("pcsx2").has("pcsx2_fast_boot"),
		"pin/nor another core's spelling of the same switch")


## The system half, with a real firmware presence behind it.
##
## pcsx2 is the machine this can be run for: its boot ROM requirement is a
## DIRECTORY with no md5 (`pcsx2/bios`), so the test can create one and get a
## genuine PRESENT — every other row wants a dump whose hash cannot be faked,
## and without a present boot ROM every assertion below is a green that could
## not have gone red.
##
## It writes the player's real system dir, so it creates the directory only if
## it was not already there and removes exactly what it made.
func _test_bios_pins_reach_the_opt_file() -> void:
	var core := "pcsx2"
	var systemid := "ps2"
	var key := "pcsx2_fastboot"
	var dest := FirmwareRequirements.destination(core, "pcsx2/bios")
	var made_dir := not DirAccess.dir_exists_absolute(dest)
	if made_dir and DirAccess.make_dir_recursive_absolute(dest) != OK:
		_ok(false, "pin/could create a boot ROM directory to test against")
		return
	FirmwareState.shared().invalidate(core, "pcsx2/bios")

	var was_override: bool = AppPrefs.bios_boot_override
	var root := "user://__biospin_selftest"
	var sys := _system(systemid)
	sys.rom_path = "/roms/ps2/game.iso"

	_ok(BiosBoot.boot_rom_present(core, systemid), "pin/the boot ROM reads as present")

	AppPrefs.bios_boot_override = false
	_eq(sys.all_forced_options(core).get(key, ""),
		"disabled", "pin/a loaded game pins its boot animation on")

	# The pin has to beat what is already saved. A core serialises its whole
	# option set on shutdown, so "already in the file" is the normal case and a
	# write-once default would never fix a machine that had skipped its BIOS.
	CoreOptionsStore.save_values(root, core, {key: "enabled"})
	sys._apply_forced_core_options(root, core)
	_eq(CoreOptionsStore.load_values(root, core).get(key, ""),
		"disabled", "pin/and overwrites a saved value that skipped it")

	AppPrefs.bios_boot_override = true
	_ok(not sys.all_forced_options(core).has(key), "pin/the override hands the key back")
	CoreOptionsStore.save_values(root, core, {key: "enabled"})
	sys._apply_forced_core_options(root, core)
	_eq(CoreOptionsStore.load_values(root, core).get(key, ""),
		"enabled", "pin/and the player's value then survives a launch")

	AppPrefs.bios_boot_override = was_override
	sys.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(
		CoreOptionsStore.opt_path(root, core)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CoreOptionsStore.opt_dir(root)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(root))
	if made_dir:
		DirAccess.remove_absolute(dest)
		FirmwareState.shared().invalidate(core, "pcsx2/bios")
	_ok(made_dir == (not DirAccess.dir_exists_absolute(dest)), "pin/cleaned up")


func _test_power_on_verdict() -> void:
	var none: Array[Dictionary] = []

	var no_core := RetroSystem.power_on_verdict("", "nes", "/roms/a.nes", none, "")
	_ok(not no_core["start"], "verdict/no core refuses")
	_eq(no_core["title"], "No core installed", "verdict/and says so")

	var running := RetroSystem.power_on_verdict("fceumm", "nes", "/roms/a.nes", none, "")
	_ok(running["start"], "verdict/a game inserted starts")
	_eq(running["rom"], "/roms/a.nes", "verdict/with that game")

	var empty := RetroSystem.power_on_verdict("fceumm", "nes", "", none, "")
	_ok(not empty["start"], "verdict/an empty slot refuses when the machine cannot boot")
	_eq(empty["title"], "No game inserted", "verdict/with the long-standing card")
	_ok(str(empty["description"]).contains("cartridge"), "verdict/worded for a cartridge")
	_eq(empty["rom"], "", "verdict/and nothing in the slot")

	# The wording follows the machine, not the core. Untested before this.
	var disc := RetroSystem.power_on_verdict("pcsx_rearmed", "psx", "", none, "")
	_ok(str(disc["description"]).contains("disc"), "verdict/worded for a disc")

	# The substitution: a blank image was resolved, so the machine starts on it.
	var bios := RetroSystem.power_on_verdict(
		"pcsx_rearmed", "psx", "", none, "/tmp/no_disc.cue")
	_ok(bios["start"], "verdict/an empty slot with a blank disc starts")
	_eq(bios["rom"], "/tmp/no_disc.cue", "verdict/on the blank disc")

	# A disc lying under an open lid is not read, and the card says what to do.
	var lid := RetroSystem.power_on_verdict("dolphin", "gc", "", none, "", false, true, "lid")
	_ok(not lid["start"], "verdict/a disc under an open lid refuses")
	_eq(lid["title"], "Lid open", "verdict/and says the lid is open")
	_eq(lid["description"], "Close the lid, then switch it on.", "verdict/and to close it")
	_eq(RetroSystem.power_on_verdict("pcsx2", "ps2", "", none, "", false, true,
		"tray")["title"], "Tray open", "verdict/a front tray is called a tray")
	var open_bios := RetroSystem.power_on_verdict(
		"pcsx_rearmed", "psx", "", none, "/tmp/no_disc.cue", false, true, "lid")
	_ok(open_bios["start"] and open_bios["rom"] == "/tmp/no_disc.cue",
		"verdict/a machine that can show its BIOS does so with its lid open")
	_ok(RetroSystem.power_on_verdict("flycast", "dreamcast", "", none, "", true, true,
		"lid")["start"], "verdict/and so does one that starts with no content")

	# A required BIOS blocks the run whether or not a game is in — the core
	# cannot start either way, and a black screen explains neither.
	var missing: Array[Dictionary] = [{
		"path": "pcsx2/bios", "desc": "'pcsx2/bios' folder",
		"dest": "/root/system/pcee2/pcsx2/bios",
	}]
	var no_bios := RetroSystem.power_on_verdict(
		"pcee2", "ps2", "/roms/g.iso", missing, "")
	_ok(not no_bios["start"], "verdict/a missing required bios refuses")
	_eq(no_bios["title"], "BIOS required", "verdict/and names the fault")
	_ok(str(no_bios["description"]).contains("pcsx2/bios"), "verdict/names the file")
	_ok(str(no_bios["description"]).contains("BIOS / Extras"), "verdict/and where to get it")
	# The card is 520x132 px at 1400 px/m. An absolute system path overflowed it
	# top and bottom and clipped the instruction clean off — caught by rendering
	# it, not by any assertion, so the length is pinned here now.
	_ok(str(no_bios["description"]).split("\n").size() == 2, "verdict/says it in two short lines")
	for line: String in str(no_bios["description"]).split("\n"):
		_ok(line.length() <= 52, "verdict/line fits the card: %s" % line)
	_ok(not str(no_bios["description"]).contains("more"),
		"verdict/one missing file is not counted up")

	var two: Array[Dictionary] = [missing[0], {
		"path": "pcsx2/resources", "desc": "'pcsx2/resources' folder",
		"dest": "/root/system/pcee2/pcsx2/resources",
	}]
	var counted := RetroSystem.power_on_verdict("pcee2", "ps2", "/roms/g.iso", two, "")
	_ok(str(counted["description"]).contains("(+1 more)"), "verdict/two missing files are counted")

	# Order matters: a machine that is both empty AND missing its BIOS is told
	# about the BIOS, which is the one the player cannot fix from where they
	# stand by reaching for a cartridge.
	_eq(RetroSystem.power_on_verdict("pcee2", "ps2", "", missing, "")["title"],
		"BIOS required",
		"verdict/a missing bios outranks an empty slot")

	# A Sega CD disc needs a Sega CD BIOS the core's .info calls optional, and
	# without this the player saw only "This core refused the game".
	_ok(BiosBoot.media_needs_boot_rom("genesis_plus_gx", "segacd"),
		"verdict/a Sega CD game needs its BIOS to start")
	_ok(not BiosBoot.media_needs_boot_rom("genesis_plus_gx", "genesis"),
		"verdict/a Genesis cartridge on the same core does not")
	var scd_row := BiosBoot.media_boot_rom_row("genesis_plus_gx", "segacd")
	_eq((scd_row.get("any_of", []) as Array).size(), 3, "verdict/any of the three regions would do")
	var scd_missing: Array[Dictionary] = [scd_row]
	var no_scd := RetroSystem.power_on_verdict("genesis_plus_gx", "genesis",
		"/roms/segacd/game.chd", scd_missing, "")
	_ok(not no_scd["start"], "verdict/with none installed the disc is refused before the core")
	_eq(no_scd["title"], "BIOS required", "verdict/as a missing BIOS")
	_ok(str(no_scd["description"]).contains("Sega CD BIOS")
		and str(no_scd["description"]).contains("bios_CD_U.bin"),
		"verdict/naming the Sega CD BIOS and a file")
	_ok(not str(no_scd["description"]).contains("more"),
		"verdict/not counting the regions as several missing files")
	for line: String in str(no_scd["description"]).split("\n"):
		_ok(line.length() <= 52, "verdict/line fits the card: %s" % line)

	var refused := "This core refused the game."
	_eq(RetroSystem._load_failed_detail(refused, [] as Array[String]), refused,
		"verdict/a refusal with every BIOS present says what the core said")
	var one_region := RetroSystem._load_failed_detail(refused, ["bios_CD_J.bin"] as Array[String])
	_ok(one_region.contains("bios_CD_J.bin") and one_region.contains("BIOS / Extras"),
		"verdict/one with a region's BIOS missing names it")
	for line: String in one_region.split("\n"):
		_ok(line.length() <= 52, "verdict/line fits the card: %s" % line)
	_ok(RetroSystem._load_failed_detail(refused, ["bios_CD_E.bin", "bios_CD_J.bin"] as Array[String])
		.contains("(+1)"), "verdict/and counts the rest")

	# An arcade refusal says what the core was missing, in the core's words: the game's own file is not a BIOS.
	var bios_sets := PackedStringArray(["neogeo", "qsound"])
	var own_hint := RetroSystem.arcade_refusal_hint("This core refused the game. | System not found: /r/tmnt2a.zip | "
		+ "tmnt2_ada.nv NOT FOUND (tried in tmnt2a tmnt2) | Fatal error: Required files are missing, the machine "
		+ "cannot be run.", "tmnt2a", bios_sets, "mame")
	_ok(own_hint.contains("tmnt2a.zip lacks tmnt2_ada.nv") and own_hint.contains("FinalBurn Neo") and not own_hint.contains("BIOS"),
		"arcade refusal/a file of the game's own set is the set's, not a BIOS: %s" % own_hint)
	var bios_hint := RetroSystem.arcade_refusal_hint("sm1.sm1 NOT FOUND (tried in mslug neogeo) | sfix.sfix NOT FOUND "
		+ "(tried in mslug neogeo)", "mslug", bios_sets, "mame")
	_ok(bios_hint.contains("Missing BIOS: neogeo.zip") and not bios_hint.contains("neogeo.zip, neogeo.zip"),
		"arcade refusal/a file looked for last in a BIOS set is that BIOS, named once: %s" % bios_hint)
	var unknown := RetroSystem.arcade_refusal_hint("This core refused the game. | csesame2          Capriccio Sesame 2"
		+ "                                     (Taito, 2004) | sesam             Sesam              (Merkur, 1987)",
		"tmnt22p", bios_sets, "mame")
	_ok(unknown.contains("no game called 'tmnt22p'"), "arcade refusal/a set name MAME does not know: %s" % unknown)
	_eq(RetroSystem.arcade_refusal_hint("This core refused the game.", "x", bios_sets, "fbneo"), "",
		"arcade refusal/nothing readable, nothing added")
	for hint: String in [own_hint, bios_hint, unknown]:
		for line: String in hint.split("\n"):
			_ok(line.length() <= 52, "arcade refusal/line fits the card: %s" % line)


# ---------------------------------------------------------------------------
# Which machines belong to one replicated linked session.
# ---------------------------------------------------------------------------

func _test_net_link_group_merge() -> void:
	var console := Node.new()
	var gba1 := Node.new()
	var gba2 := Node.new()
	var gba3 := Node.new()
	var unrelated := Node.new()
	var buses: Array = [
		[{"machine": console}, {"machine": gba1}],
		[{"machine": console}, {"machine": gba2}],
		[{"machine": gba2}, {"machine": gba3}],
		[{"machine": unrelated}],
	]
	var group := RetroSystem.merge_link_buses(console, buses)
	_eq(group[0], console, "link-group/the anchor stays first")
	_eq(group.size(), 4, "link-group/every directly cabled machine is included")
	_ok(group.has(gba2), "link-group/a second controller-port cable is not lost")
	_ok(group.has(gba3), "link-group/transitively linked machines are included")
	_ok(not group.has(unrelated), "link-group/an unrelated cable is excluded")
	console.free()
	gba1.free()
	gba2.free()
	gba3.free()
	unrelated.free()


# ---------------------------------------------------------------------------
# What the console is told about its memory card slot.
#
# Two questions that look like one. What KIND of card the slot holds is
# pcsx_rearmed_memcard1, and it gates the core's save buffer, so it is fixed for
# the run. Whether a card is IN that slot is pcsx_rearmed_memcard1_inserted,
# which touches nothing but what the SIO answers and moves whenever a hand does.
#
# Before the second key existed the room could only blank SAVE_RAM, and 128 KB
# of zeroes is a card -- merely an unformatted one. A game whose card was pulled
# mid-play offered to format it instead of saying there was no card in the slot.
# ---------------------------------------------------------------------------

func _test_memcard_presence() -> void:
	# Instantiated and added rather than built with _system(): whether a machine
	# takes cards is asked of the MODEL first, and a bare RetroSystem has none, so
	# it answers no to everything. Adding it runs _ready, which loads one.
	var psx := preload("res://Scenes/Objects/system.tscn").instantiate() as RetroSystem
	psx.systemid = "psx"
	add_child(psx)

	# Nothing seated: the slot is typed absent AND reported empty. Both, because
	# they answer to different cores -- one built before the presence key shipped
	# reads only the first, and must still see an empty slot.
	var empty := psx.removable_media_options("pcsx_rearmed")
	_eq(empty.get("pcsx_rearmed_memcard1", ""),
		"none", "memcard/an empty slot is typed absent")
	_eq(empty.get("pcsx_rearmed_memcard1_inserted", ""),
		"disabled", "memcard/and reported empty")
	_eq(empty.get("pcsx_rearmed_memcard2", ""),
		"none", "memcard/an empty second slot is typed absent too")
	_eq(empty.get("pcsx_rearmed_memcard2_inserted", ""),
		"disabled", "memcard/and reported empty")
	_eq(psx.card_slot_count(), 2, "memcard/a PlayStation has two slots")
	_eq(psx.card_family(), "playstation", "memcard/of the PlayStation family")

	# A card seated before the machine starts.
	var card := Node3D.new()
	psx.memcards()._snapped_memcards[0] = card
	var seated := psx.removable_media_options("pcsx_rearmed")
	_eq(seated.get("pcsx_rearmed_memcard1", ""),
		"libretro", "memcard/a seated card types the slot")
	_eq(seated.get("pcsx_rearmed_memcard1_inserted", ""),
		"enabled", "memcard/and is reported present")
	# One card in, one out: the two slots are typed independently. A single flag
	# for "a card is seated" would have typed both slots from slot 1 alone.
	_eq(seated.get("pcsx_rearmed_memcard2", ""),
		"none", "memcard/the empty slot beside it stays absent")
	_eq(seated.get("pcsx_rearmed_memcard2_inserted", ""),
		"disabled", "memcard/and reported empty")

	# The second slot alone, which is the arrangement that cannot pass by
	# accident: slot 1 must go absent while slot 2 goes live.
	psx.memcards()._snapped_memcards[0] = null
	psx.memcards()._snapped_memcards[1] = card
	var second := psx.removable_media_options("pcsx_rearmed")
	_eq(second.get("pcsx_rearmed_memcard2", ""),
		"libretro", "memcard/a card in slot 2 types slot 2")
	_eq(second.get("pcsx_rearmed_memcard2_inserted", ""),
		"enabled", "memcard/and is reported present")
	_eq(second.get("pcsx_rearmed_memcard1", ""),
		"none", "memcard/while slot 1 is absent")
	psx.memcards()._snapped_memcards[1] = null

	# Only pcsx_rearmed has these keys, and only a machine that takes cards has a
	# slot. Pinning them anywhere else would write keys into another core's file.
	_ok(psx.removable_media_options("swanstation").is_empty(),
		"memcard/another core is told nothing")
	var nes := preload("res://Scenes/Objects/system.tscn").instantiate() as RetroSystem
	nes.systemid = "nes"
	add_child(nes)
	_ok(nes.removable_media_options("pcsx_rearmed").is_empty(),
		"memcard/a cartridge console is told nothing")

	# The runtime half. It reaches for the live core, so on a machine that is not
	# running it must do nothing at all rather than fault -- which is also what
	# guards the case where the option arrives before a core exists to take it.
	psx.memcards()._set_card_presence(0, false)
	_ok(not psx.is_powered_on, "memcard/presence on a machine that is off does nothing")

	# A GameCube shows TWO slots, and takes a different family of card. The
	# family is what keeps the two apart: every card is in one "memory_card"
	# group, which scene persistence and the netplay sync both rely on, so
	# splitting the group was never an option.
	var gc := preload("res://Scenes/Objects/system.tscn").instantiate() as RetroSystem
	gc.systemid = "gc"
	add_child(gc)
	_eq(gc.card_slot_count(), 2, "memcard/a GameCube has two slots")
	_eq(gc.card_family(), "gamecube", "memcard/of the GameCube family")
	_ok(gc.removable_media_options("pcsx_rearmed").is_empty(),
		"memcard/and is told no pcsx_rearmed keys")

	# A Wii takes GameCube cards, which is the whole reason a family is not a
	# systemid: it plays GameCube discs and writes to the same card.
	#
	# Asked of the DESCRIPTOR rather than of a spawned Wii. Standing one up here
	# loads its shell and hangs its flap hinges, and tearing that down at the end
	# of the suite segfaults the engine on the way out -- which makes the exit
	# code, the thing this file exists to provide, meaningless.
	var wii_info := SystemInfo.for_system("wii")
	_eq(wii_info.card_family, "gamecube", "memcard/a Wii takes GameCube cards")
	_eq(wii_info.card_slots, 2, "memcard/in two slots")
	_eq(CardFormats.for_system("wii").id(),
		"gamecube", "memcard/resolving to the GameCube format")

	# The gate that stops a card going into the wrong machine.
	var gc_card := preload("res://Scenes/Objects/media/gc_memory_card.tscn") 		.instantiate() as MemoryCard
	var ps_card := preload("res://Scenes/Objects/media/memory_card.tscn") 		.instantiate() as MemoryCard
	_eq(gc_card.family, "gamecube", "memcard/a GameCube card knows its family")
	_eq(ps_card.family, "playstation", "memcard/and a PlayStation card knows its own")
	_ok(gc.accepts_card(gc_card), "memcard/a GameCube takes a GameCube card")
	_ok(not gc.accepts_card(ps_card), "memcard/but not a PlayStation card")
	_ok(psx.accepts_card(ps_card), "memcard/a PlayStation takes its own")
	_ok(not psx.accepts_card(gc_card), "memcard/but not a GameCube card")

	# Paths are keyed by FAMILY, so a Wii and a GameCube reach the same card.
	_eq(SramPaths.cards_dir(wii_info.card_family),
		SramPaths.cards_dir(gc.card_family()),
		"memcard/a Wii and a GameCube share a card folder")
	_ok(SramPaths.cards_dir("gamecube") != SramPaths.cards_dir("playstation"),
		"memcard/which is not the PlayStation's")

	# The PlayStation 2, asked of the descriptor for the same reason the Wii is.
	var ps2_info := SystemInfo.for_system("ps2")
	_eq(ps2_info.card_slots, 2, "memcard/a PlayStation 2 has two slots")
	_eq(ps2_info.card_family, "playstation2", "memcard/of its own family")
	_ok(CardFormats.for_system("ps2") != null,
		"memcard/which resolves to a format")
	_ok(SramPaths.cards_dir("playstation2") != SramPaths.cards_dir("playstation"),
		"memcard/and a folder the PlayStation's cards are not in")

	var ps2_card := preload("res://Scenes/Objects/media/ps2_memory_card.tscn") \
		.instantiate() as MemoryCard
	_eq(ps2_card.family, "playstation2", "memcard/a PS2 card knows its family")
	_ok(not psx.accepts_card(ps2_card), "memcard/a PlayStation refuses a PS2 card")
	_ok(not gc.accepts_card(ps2_card), "memcard/and so does a GameCube")

	# Neither PS2 core takes a card through SAVE_RAM: both open files of their
	# own, in a directory of their own, so both need mirroring.
	_ok(MemcardMounts.has("pcsx2"), "memcard/pcsx2 mounts its cards as files")
	_ok(MemcardMounts.has("pcee2"), "memcard/and so does pcee2")
	_ok(not MemcardMounts.has("dolphin"),
		"memcard/while Dolphin takes a path and is not mirrored")
	_ok(not MemcardMounts.has("pcsx_rearmed"),
		"memcard/nor is a core that has SAVE_RAM")
	# Fixed names against free ones. pcsx2 cannot be told which file to open, so
	# a card must arrive under the name it already looks for; pcee2 chooses by
	# name and gets the card's own.
	var lrps2 := MemcardMounts.for_core("pcsx2")
	var pcee2 := MemcardMounts.for_core("pcee2")
	_eq(MemcardMounts.scratch_name(lrps2, 0, "MEMORY CARD 1"), "Mcd001.ps2",
		"memcard/pcsx2 slot 1 is Mcd001.ps2 whatever the card is called")
	_eq(MemcardMounts.scratch_name(lrps2, 1, "MEMORY CARD 1"), "Mcd002.ps2",
		"memcard/and slot 2 is Mcd002.ps2")
	_eq(MemcardMounts.scratch_name(pcee2, 0, "MEMORY CARD 1"), "MEMORY CARD 1.ps2",
		"memcard/pcee2 takes the card's own name")
	_ok(not MemcardMounts.live_swap("pcsx2"),
		"memcard/a card swap on pcsx2 waits for a power cycle")
	_ok(MemcardMounts.live_swap("pcee2"), "memcard/where pcee2 re-opens live")
	var armsx2 := MemcardMounts.for_core("armsx2")
	_ok(MemcardMounts.has("armsx2"), "memcard/armsx2 mounts its cards as files")
	_eq(MemcardMounts.scratch_name(armsx2, 1, "MEMORY CARD 1"), "Mcd002.ps2",
		"memcard/armsx2 keeps PCSX2's fixed names")
	_ok(not MemcardMounts.live_swap("armsx2"),
		"memcard/a card swap on armsx2 waits for a power cycle")

	# The gate that decides whether a card is STAGED for the core and whether the
	# poller that carries its writes back is started at all. Both hang off this
	# one predicate, so a core missing from it loses the mirror AND the drain:
	# the core invents a card of its own, the player saves into it, and the save
	# lands in a file RetroXR never reads. That shipped once, when the predicate
	# named Dolphin alone and the two PlayStation 2 cores had been added since.
	#
	# Asserted against the TABLE rather than a second list, since the table is
	# what every other decision here already reads.
	var ctl: Node = gc.get_node_or_null("MemoryCardController")
	_ok(ctl != null, "memcard/the machine owns a card controller")
	if ctl != null:
		for core: String in ["pcsx2", "pcee2"]:
			_ok(bool(ctl.call("_core_owns_card_files", core)),
				"memcard/%s takes the owns-its-files path" % core)
		_ok(bool(ctl.call("_core_owns_card_files", "dolphin")),
			"memcard/so does Dolphin, which takes a path instead")
		_ok(not bool(ctl.call("_core_owns_card_files", "pcsx_rearmed")),
			"memcard/while a published-card core does not")
	# A staged copy belongs to the card that FILLED it, never to whatever is in
	# the slot now. The two part company the moment a card is swapped on a core
	# that cannot re-open one mid-game: it goes on holding and flushing the card
	# it opened at boot, so draining that into the newly seated card would
	# overwrite a card the console never read with another card's contents.
	if ctl != null:
		var scratch_dir := "user://__memcard_selftest"
		DirAccess.make_dir_recursive_absolute(scratch_dir)
		var owner_path := scratch_dir.path_join("owner.ps2")
		var other_path := scratch_dir.path_join("other.ps2")
		var scratch_path := scratch_dir.path_join("Mcd001.ps2")
		var blank := PS2Card.blank_image()
		for path: String in [owner_path, other_path]:
			var f := FileAccess.open(path, FileAccess.WRITE)
			f.store_buffer(blank)
			f.close()
		# The core's copy, deliberately different from both cards.
		var written := PS2Card.blank_image()
		written[0x100] = 0x5A
		var sf := FileAccess.open(scratch_path, FileAccess.WRITE)
		sf.store_buffer(written)
		sf.close()

		ctl.set("_scratch_paths", [scratch_path, ""] as Array[String])
		ctl.set("_scratch_owners", [owner_path, ""] as Array[String])
		ctl.set("_scratch_mtimes", [0, 0] as Array[int])
		ctl.call("_drain_scratch", 0)
		_eq(FileAccess.get_file_as_bytes(owner_path)[0x100], 0x5A,
			"memcard/a drain lands in the card that filled the scratch")
		_eq(FileAccess.get_file_as_bytes(other_path)[0x100], blank[0x100],
			"memcard/and never in a card that merely occupies the slot")

		# No owner recorded means nothing may be written anywhere.
		var before := FileAccess.get_file_as_bytes(other_path)
		ctl.set("_scratch_owners", ["", ""] as Array[String])
		ctl.set("_scratch_mtimes", [0, 0] as Array[int])
		ctl.call("_drain_scratch", 0)
		_ok(FileAccess.get_file_as_bytes(other_path) == before,
			"memcard/an unowned scratch drains nowhere at all")

		# Seeding: a core that picks a card BY NAME builds that option by
		# scanning this directory once, before it loads. An empty directory
		# leaves the option unregistered for the whole session, so a card
		# seated later could never be selected.
		var seed_dir := "user://__memcard_seedtest"
		DirAccess.make_dir_recursive_absolute(seed_dir)
		for stale: String in DirAccess.get_files_at(seed_dir):
			DirAccess.remove_absolute(seed_dir.path_join(stale))
		ctl.call("_seed_card_directory", seed_dir, lrps2, "pcsx2")
		_eq(DirAccess.get_files_at(seed_dir).size(), 0,
			"memcard/a fixed-name core needs no seed and gets none")
		ctl.call("_seed_card_directory", seed_dir, pcee2, "pcee2")
		_eq(DirAccess.get_files_at(seed_dir).size(), 1,
			"memcard/a name-choosing core gets one so its slot options register")
		ctl.call("_seed_card_directory", seed_dir, pcee2, "pcee2")
		_eq(DirAccess.get_files_at(seed_dir).size(), 1,
			"memcard/and a directory that already holds a card is left alone")
		for leftover: String in DirAccess.get_files_at(seed_dir):
			DirAccess.remove_absolute(seed_dir.path_join(leftover))
		DirAccess.remove_absolute(seed_dir)
		for leftover: String in DirAccess.get_files_at(scratch_dir):
			DirAccess.remove_absolute(scratch_dir.path_join(leftover))
		DirAccess.remove_absolute(scratch_dir)

	_ok(MemcardMounts.mount_dir("pcsx2").ends_with("pcsx2/memcards"),
		"memcard/both look under their own system dir")
	_ok(MemcardMounts.mount_dir("pcee2") != MemcardMounts.mount_dir("pcsx2"),
		"memcard/but not in the SAME directory as each other")

	ps2_card.free()

	gc_card.free()
	ps_card.free()
	card.free()
	nes.queue_free()
	gc.queue_free()
	psx.queue_free()


# ── Power LED ─────────────────────────────────────────────────────────────────
#
# The lit lens and its companion glow, shared by RetroSystemModel since the NES
# and the PlayStation each carried a line-for-line copy. Nothing tested either
# copy, so a lens that never lit, or one left burning after power-off, would
# have shipped -- and the two consoles drive theirs at different energies for a
# measured reason, which is exactly the kind of constant a shared helper can
# quietly flatten.

func _test_power_led() -> void:
	var sys_scene := load("res://Scenes/Objects/system.tscn") as PackedScene
	if sys_scene == null:
		return
	for spec in [["psx", 1.0], ["nes", 3.0]]:
		var systemid: String = spec[0]
		var want_energy: float = spec[1]
		var sys: Node3D = sys_scene.instantiate()
		sys.systemid = systemid
		add_child(sys)
		for i in range(20):
			await get_tree().process_frame

		var model: Node3D = sys.find_child("Shell", true, false)
		model = model.get_parent() if model != null else null
		if model == null or not model.has_method("set_power_light"):
			sys.queue_free()
			continue

		var mats: Array = model.get("_power_light_mats")
		_ok(mats != null and mats.size() > 0,
			"led/%s has an emissive lens" % systemid, "got %s" % ("null" if mats == null else str(mats.size())))
		if mats == null or mats.is_empty():
			sys.queue_free()
			continue

		var lens := mats[0] as StandardMaterial3D
		var glow := model.get("_power_light_glow") as OmniLight3D

		model.set_power_light(false)
		_ok(is_equal_approx(lens.emission_energy_multiplier, 0.0),
			"led/%s is dark when off" % systemid, str(lens.emission_energy_multiplier))
		_ok(glow == null or not glow.visible, "led/%s hides its glow when off" % systemid)

		model.set_power_light(true)
		# The energy is per console, not a shared constant: the NES's red lens
		# needs 3.0 where the PlayStation's green needs 1.0 for the same apparent
		# brightness. A helper that hard-coded one would light one of them wrong.
		_ok(is_equal_approx(lens.emission_energy_multiplier, want_energy),
			"led/%s lights at its own energy" % systemid, "got %.2f want %.2f" % [lens.emission_energy_multiplier, want_energy])
		_ok(glow != null and glow.visible, "led/%s shows its glow when on" % systemid)
		# Emission colour is the lens's own, and must survive being driven.
		_ok(lens.emission_enabled and lens.emission.get_luminance() > 0.0,
			"led/%s keeps its emission colour" % systemid, str(lens.emission))

		model.set_power_light(false)
		_ok(is_equal_approx(lens.emission_energy_multiplier, 0.0),
			"led/%s goes dark again" % systemid)
		sys.queue_free()
		await get_tree().process_frame


# ── Handheld screens lit by the room ──────────────────────────────────────────
#
# A reflective LCD with no light of its own (Game Boy, GBC, GBA, NGP, WonderSwan,
# Pokemon mini, Supervision) is lit by the room unless its own menu's "Self-Lit
# Screen" is on; a backlit machine (the Game Gear) glows and offers no switch; the
# GBA SP follows its own light button and offers no switch either.

## Stands in for RetroSystem: all a handheld model asks of its parent is a picture.
class _PictureHost extends Node3D:
	var tex: Texture2D = null
	func get_video_texture() -> Texture2D:
		return tex


## Whether the panel's material lights itself: an unshaded shader, or the
## emissive StandardMaterial3D. A lit material answers false.
func _screen_glows(mat: Material) -> bool:
	if mat is ShaderMaterial:
		var sh := (mat as ShaderMaterial).shader
		return sh != null and sh.code.contains("unshaded")
	if mat is StandardMaterial3D:
		return (mat as StandardMaterial3D).emission_enabled
	return false


## A machine saved (or sent by a peer) with a RETIRED model id becomes the model
## that replaced it, and ADOPTS its id: the power profile and the next save key off
## model_id, and with the stale id kept the GBA took the SP's built-in battery
## (PowerProfiles' stand-in fallback finds the platform's other stand-in).
func _test_retired_model() -> void:
	var sys := preload("res://Scenes/Objects/system.tscn").instantiate() as RetroSystem
	sys.systemid = "gba"
	sys.model_id = "game_boy_advance_primitive"
	add_child(sys)
	await get_tree().process_frame
	_eq(sys.model_id, "game_boy_advance", "retired/the stand-in's id becomes the GBA's")
	_ok(sys.get_model() is RetroSystemModelGameBoyAdvance and sys.get_model().brings_own_body(),
		"retired/and it wears the detailed shell")
	var power := PowerProfiles.for_machine(sys.model_id, sys.systemid)
	_ok(not bool(power.get("internal", false)) and str(power.get("cells", "")) == "2 x AA",
		"retired/with the GBA's two AA cells, not the SP's built-in pack", str(power))
	sys.queue_free()
	await get_tree().process_frame


func _test_screen_lit() -> void:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.8, 0.9, 0.2))
	var tex := ImageTexture.create_from_image(img)
	# [scene, reflective]
	var cases := [
		["game_boy_primitive", true], ["game_boy_color_primitive", true],
		["game_boy_advance", true],
		["neo_geo_pocket", true], ["wonderswan", true], ["pokemon_mini", true],
		["supervision", true], ["game_gear", false],
	]
	for c: Array in cases:
		var scene_name: String = c[0]
		var reflective: bool = c[1]
		var host := _PictureHost.new()
		host.tex = tex
		var model := (load("res://Scenes/Objects/system_models/%s.tscn" % scene_name) as PackedScene).instantiate()
		host.add_child(model)
		add_child(host)
		await get_tree().process_frame
		var screen := model.get("_screen") as MeshInstance3D
		if screen == null:
			_ok(false, "screen_lit/%s has a screen" % scene_name)
			host.queue_free()
			continue
		_ok(bool(model.call("has_screen_glow_switch")) == reflective,
			"screen_lit/%s %s a Self-Lit Screen switch" % [scene_name, "offers" if reflective else "has no"])
		for pref: bool in [false, true]:
			if reflective:
				model.call("set_screen_glow", pref)
			model.call("_update_screen")
			model.call("_update_screen_light")
			var want := pref or not reflective
			var mat := screen.get_surface_override_material(0)
			_ok(_screen_glows(mat) == want, "screen_lit/%s %s with Self-Lit Screen %s" % [scene_name,
				"glows" if want else "is lit by the room", "on" if pref else "off"], str(mat))
			if not reflective:
				break
			var light: Node = model.get("_screen_light")
			if light != null and not want:
				_ok(not bool(light.get("_output_active")),
					"screen_lit/%s casts no light while lit by the room" % scene_name)
		host.queue_free()
		await get_tree().process_frame

	# The SP: its own light, on by default, switched by its button, deaf to the option.
	var host := _PictureHost.new()
	host.tex = tex
	var sp := (load("res://Scenes/Objects/system_models/game_boy_advance_sp_primitive.tscn") as PackedScene).instantiate()
	host.add_child(sp)
	add_child(host)
	await get_tree().process_frame
	var sp_screen := sp.get("_screen") as MeshInstance3D
	var button := sp.find_child("LightButton", true, false) as VRButton
	_ok(button != null, "screen_lit/gba sp has a light button")
	_ok(not bool(sp.call("has_screen_glow_switch")), "screen_lit/gba sp offers no Self-Lit Screen switch")
	sp.call("_update_screen")
	_ok(_screen_glows(sp_screen.get_surface_override_material(0)),
		"screen_lit/gba sp glows by default")
	if button != null:
		button.button_pressed.emit()
	sp.call("_update_screen")
	sp.call("_update_screen_light")
	_ok(not _screen_glows(sp_screen.get_surface_override_material(0)),
		"screen_lit/gba sp with its light switched off is lit by the room")
	var sp_light: Node = sp.get("_screen_light")
	_ok(sp_light == null or not bool(sp_light.get("_output_active")),
		"screen_lit/gba sp casts no light with its light off")
	if button != null:
		button.button_pressed.emit()
	sp.call("_update_screen")
	_ok(_screen_glows(sp_screen.get_surface_override_material(0)),
		"screen_lit/gba sp's button switches it back on")
	host.queue_free()
	await get_tree().process_frame


## The machine menu's LCD tab: the Game Boy offers gameboy_lcd's palette and grid,
## a change reaches BOTH screen materials (self-lit and room-lit), only changes are
## saved, a restore puts them back, and a screen without settings hides the tab.
func _test_lcd_params() -> void:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.5, 0.5, 0.5))
	var host := _PictureHost.new()
	host.tex = ImageTexture.create_from_image(img)
	var gb := (load("res://Scenes/Objects/system_models/game_boy_primitive.tscn") as PackedScene).instantiate()
	host.add_child(gb)
	add_child(host)
	await get_tree().process_frame
	var specs: Array = gb.call("screen_param_specs")
	var keys := specs.map(func(sp: Dictionary) -> String: return str(sp["key"]))
	_ok(keys == ["gb_palette", "gb_grid_strength", "gb_grid_width"],
		"lcd/game boy offers palette and grid", str(keys))
	_ok((gb.call("get_screen_param_overrides") as Dictionary).is_empty(),
		"lcd/game boy saves nothing at the defaults")
	# Both materials built before the change, so a change must reach them live.
	var mats: Array = []
	for pref: bool in [true, false]:
		gb.call("set_screen_glow", pref)
		gb.call("_update_screen")
		mats.append((gb.get("_screen") as MeshInstance3D).get_surface_override_material(0))
	gb.call("set_screen_param", "gb_palette", 3)
	gb.call("set_screen_param", "gb_grid_strength", 0.6)
	for mat: ShaderMaterial in mats:
		_ok(mat.get_shader_parameter("gb_c3") == Color(1, 1, 1),
			"lcd/palette reaches %s" % mat.shader.resource_path, str(mat.get_shader_parameter("gb_c3")))
		_ok(is_equal_approx(float(mat.get_shader_parameter("gb_grid_strength")), 0.6),
			"lcd/grid strength reaches %s" % mat.shader.resource_path)
	var saved: Dictionary = gb.call("get_screen_param_overrides")
	_ok(saved.size() == 2 and int(saved.get("gb_palette", -1)) == 3,
		"lcd/only the changed settings are saved", str(saved))
	host.queue_free()
	await get_tree().process_frame

	# A fresh machine restored from that record: the material it builds wears it.
	host = _PictureHost.new()
	host.tex = ImageTexture.create_from_image(img)
	gb = (load("res://Scenes/Objects/system_models/game_boy_primitive.tscn") as PackedScene).instantiate()
	host.add_child(gb)
	add_child(host)
	await get_tree().process_frame
	gb.call("set_screen_params", saved.merged({"not_a_setting": 1.0}))
	gb.call("_update_screen")
	var mat := (gb.get("_screen") as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
	_ok(mat != null and mat.get_shader_parameter("gb_c0") == Color(0, 0, 0),
		"lcd/a restored palette is on the screen's first material")
	_ok(not (gb.call("get_screen_params") as Dictionary).has("not_a_setting"),
		"lcd/an unknown saved key is dropped")
	host.queue_free()
	await get_tree().process_frame

	# A screen with no settings: no tab.
	host = _PictureHost.new()
	var gg := (load("res://Scenes/Objects/system_models/game_gear.tscn") as PackedScene).instantiate()
	host.add_child(gg)
	add_child(host)
	await get_tree().process_frame
	_ok((gg.call("screen_param_specs") as Array).is_empty(), "lcd/game gear has no LCD tab")
	host.queue_free()
	await get_tree().process_frame


# ── Save-state gates ──────────────────────────────────────────────────────────
#
# Everything the save-state path decides BEFORE it needs a core, which is all of
# it bar the serialize itself. capture_state and load_state both promise in their
# docstrings to "answer exactly once, always" -- a panel button stays greyed for
# ever on a missing answer and double-fires on two, and neither had a test.
#
# Written against the code as it stands, deliberately, so it can be run before
# and after the block moves out of RetroSystem. A characterisation test written
# afterwards only proves the new code agrees with itself.

func _test_save_state_gates() -> void:
	var sys_scene := load("res://Scenes/Objects/system.tscn") as PackedScene
	if sys_scene == null:
		return
	var sys: Node3D = sys_scene.instantiate()
	sys.systemid = "nes"
	# NAMED, not resolved. Every gate below asks _resolve_core(), which falls back
	# to the player's core_defaults.json -- so on a machine where nobody has
	# picked a default the core came back empty, load_state answered "no game is
	# inserted" about a machine holding one, and the case about a core that cannot
	# serialize skipped itself. None of these gates is about core resolution, and
	# the guard that used to hide that is gone with this line.
	sys.core_name = "__state_selftest_core"
	add_child(sys)
	for i in range(20):
		await get_tree().process_frame

	# ── Refusals, in the order the gate checks them ──
	sys.rom_path = ""
	sys.is_powered_on = false
	_eq(str(sys.capture_gate()["reason"]),
		"no game is inserted", "state/no cartridge is the first refusal")

	sys.rom_path = "/nonexistent/__state_selftest.nes"
	_eq(str(sys.capture_gate()["reason"]),
		"the machine is off", "state/then a machine that is off")

	sys.is_powered_on = true
	_ok(bool(sys.capture_gate()["ok"]),
		"state/a running machine with a game can capture", str(sys.capture_gate()))

	sys.save_states()._capture_id = "__in_flight"
	_eq(str(sys.capture_gate()["reason"]),
		"a save state is already being written", "state/one capture at a time")
	sys.save_states()._capture_id = ""

	# A core that answered "I cannot serialize" is remembered STATICALLY, because
	# it is a property of the core and not of this cabinet. Put it back after.
	var core: String = sys.resolve_core_name()
	SaveStateController._cores_without_states[core] = true
	_eq(str(sys.capture_gate()["reason"]),
		"this core cannot save states", "state/a core that cannot serialize is remembered")
	SaveStateController._cores_without_states.erase(core)

	# ── Answers exactly once ──
	var answers: Array = []
	sys.state_captured.connect(func(id: String, ok: bool, reason: String) -> void:
		answers.append([id, ok, reason]))
	sys.rom_path = ""
	sys.capture_state("wanted-id")
	_eq(answers.size(), 1, "state/a refused capture answers once")
	if answers.size() == 1:
		_eq(str((answers[0] as Array)[0]),
			"wanted-id", "state/and answers about the id that was asked for")
		_ok(not bool((answers[0] as Array)[1]), "state/and answers not-ok")
		_eq(str((answers[0] as Array)[2]),
			"no game is inserted", "state/carrying the reason the gate gave")

	# ── Load refusals, all synchronous ──
	var loads: Array = []
	sys.state_loaded.connect(func(id: String, ok: bool, reason: String) -> void:
		loads.append([id, ok, reason]))

	sys.load_state("whatever")
	_eq(loads.size(), 1, "state/loading with no cartridge answers once")
	_eq(str((loads[0] as Array)[2]), "no game is inserted", "state/and says so")

	loads.clear()
	sys.rom_path = "/nonexistent/__state_selftest.nes"
	sys.load_state("__no_such_state")
	_eq(loads.size(), 1, "state/a state that is not on disk answers once")
	_eq(str((loads[0] as Array)[2]),
		"that save state is missing", "state/and says which way it failed")

	# In-flight wins over everything else, so a second press cannot start a
	# second read over the top of the first.
	loads.clear()
	sys.save_states()._load_id = "__already_loading"
	sys.load_state("second-press")
	_eq(loads.size(), 1, "state/one load at a time")
	_eq(str((loads[0] as Array)[0]),
		"second-press", "state/and the second press is the one refused")
	_eq(str((loads[0] as Array)[2]),
		"a save state is already loading", "state/for the right reason")
	sys.save_states()._load_id = ""

	sys.queue_free()
	await get_tree().process_frame


# ── Where a save is written ───────────────────────────────────────────────────
#
# _compose_sram_path decides which file on disk backs a running machine, and
# every other path function is built on it. Getting it wrong does not crash --
# it writes the save somewhere else, or reads a different card's, and the player
# finds out later. Nothing covered it.
#
# Pure: no disk is touched here. _card_path_for_run and _mount_core_cards are
# deliberately NOT exercised -- the first calls SramPaths.ensure_card, which
# creates a card image, and the second reaches CoreOptionsStore, which writes
# the player's real core_options. Both want a scratch fixture of their own.

class _StubCard extends Node3D:
	var card_id := ""
	var family := ""
	var minted := false


func _test_sram_paths() -> void:
	var sys_scene := load("res://Scenes/Objects/system.tscn") as PackedScene
	if sys_scene == null:
		return
	var psx: Node3D = sys_scene.instantiate()
	psx.systemid = "psx"
	add_child(psx)
	for i in range(20):
		await get_tree().process_frame

	# A core with no game and no card, or a game with no core, has nowhere to put
	# a save and must say so rather than guess.
	psx.rom_path = ""
	_eq(psx.memcards()._compose_sram_path("pcsx_rearmed"),
		"", "sram/no game and no card means no save file")
	psx.rom_path = "/nonexistent/__sram_selftest.bin"
	_eq(psx.memcards()._compose_sram_path(""),
		"", "sram/no core means no save file either")

	# A machine that takes cards saves to the CARD, keyed on the card's own id
	# and family -- not on the game. That is what lets one card carry saves for
	# several games and follow the player between machines.
	psx.memcards()._snapped_memcards[0] = null
	_eq(psx.memcards()._compose_sram_path("pcsx_rearmed"),
		"", "sram/a card machine with an empty slot has nowhere to write")

	var card := _StubCard.new()
	card.card_id = "__sram_selftest_card"
	card.family = "playstation"
	add_child(card)
	psx.memcards()._snapped_memcards[0] = card
	_eq(psx.memcards()._compose_sram_path("pcsx_rearmed"),
		SramPaths.card_save_path("playstation", "__sram_selftest_card"),
		"sram/a seated card is where the save goes")
	_eq(psx.memcards().rtc_path_for_run("pcsx_rearmed"), "",
		"rtc/a card machine keeps no clock")
	# And it does not depend on the game: the same card under a different ROM
	# is the same file, which is the whole point of a memory card.
	psx.rom_path = "/nonexistent/__a_different_game.bin"
	_eq(psx.memcards()._compose_sram_path("pcsx_rearmed"),
		SramPaths.card_save_path("playstation", "__sram_selftest_card"),
		"sram/the same card backs a different game")
	# Or no game at all: a BIOS run with an empty drive still has the card in its
	# slot, and the BIOS's own card manager reads it.
	psx.rom_path = ""
	_eq(psx.memcards()._compose_sram_path("pcsx_rearmed"),
		SramPaths.card_save_path("playstation", "__sram_selftest_card"),
		"sram/and backs a BIOS run with nothing in the drive")
	_eq(psx.memcards()._compose_sram_path(""),
		"", "sram/but still not a run with no core")

	psx.memcards()._snapped_memcards[0] = null
	card.queue_free()
	psx.queue_free()

	# A cartridge machine is the other rule: the save belongs to the CARTRIDGE,
	# keyed on its system and the ROM as well, so two copies of one game on two
	# carts keep separate saves.
	var nes: Node3D = sys_scene.instantiate()
	nes.systemid = "nes"
	add_child(nes)
	for i in range(20):
		await get_tree().process_frame
	nes.rom_path = "/nonexistent/__sram_selftest.nes"
	_eq(nes.memcards()._compose_sram_path("fceumm"),
		"", "sram/a cartridge machine with no cartridge has nowhere to write")

	var cart := _StubCart.new()
	cart.save_id = "__sram_selftest_cart"
	add_child(cart)
	nes._snapped_cartridge = cart
	_eq(nes.memcards()._compose_sram_path("fceumm"),
		SramPaths.cart_save_path("nes", "fceumm", "/nonexistent/__sram_selftest.nes",
			"__sram_selftest_cart"),
		"sram/a seated cartridge saves against its system and rom")
	# Unlike a card, this one DOES move with the game.
	_ok(nes.memcards()._compose_sram_path("fceumm")
			!= SramPaths.cart_save_path("nes", "fceumm", "/other.nes", "__sram_selftest_cart"),
		"sram/and a different rom is a different file")
	# SAVE_RAM is the cartridge's battery on every core that runs the system, so a
	# change of core must not strand it.
	_eq(nes.memcards()._compose_sram_path("mesen"), nes.memcards()._compose_sram_path("fceumm"),
		"sram/one cartridge is one save file on every core")
	_ok(nes.memcards()._compose_sram_path("fceumm").begins_with(SramPaths.carts_root().path_join("nes")),
		"sram/filed under save/carts/<systemid>")

	# Read-only fallback: a battery the migration left at its per-core path is
	# still the one the machine is handed, and it is not moved.
	var legacy := SramPaths.core_save_dir("fceumm").path_join("__sram_selftest") \
		.path_join("__sram_selftest_legacy.srm")
	_write_scratch(legacy)
	cart.save_id = "__sram_selftest_legacy"
	_eq(nes.memcards()._compose_sram_path("fceumm"), legacy,
		"sram/a save left at its per-core path is still found")
	_ok(FileAccess.file_exists(legacy), "sram/and finding it moves nothing")
	_remove_scratch(legacy)
	# And a save filed under another system's folder is found by its save_id.
	var elsewhere := SramPaths.carts_root().path_join("__sram_selftest_sys") \
		.path_join("__sram_selftest").path_join("__sram_selftest_elsewhere.srm")
	_write_scratch(elsewhere)
	cart.save_id = "__sram_selftest_elsewhere"
	_eq(nes.memcards()._compose_sram_path("fceumm"), elsewhere,
		"sram/a save filed under another system is found by its save_id")
	_remove_scratch(elsewhere, 2)

	nes._snapped_cartridge = null
	cart.queue_free()
	nes.queue_free()

	# An N64 cartridge's SAVE_RAM is a struct each core lays out its own way, so
	# it stays keyed by core.
	var n64: Node3D = sys_scene.instantiate()
	n64.systemid = "n64"
	add_child(n64)
	for i in range(20):
		await get_tree().process_frame
	n64.rom_path = "/nonexistent/__sram_selftest.z64"
	var n64_cart := _StubCart.new()
	n64_cart.save_id = "__sram_selftest_n64"
	add_child(n64_cart)
	n64._snapped_cartridge = n64_cart
	_eq(n64.memcards()._compose_sram_path("parallel_n64"),
			n64.memcards()._compose_sram_path("mupen64plus_next"),
		"sram/an N64 cartridge's save is the same file on either core")
	_ok(n64.memcards()._compose_sram_path("mupen64plus_next")
			.begins_with(SramPaths.carts_root().path_join("n64")),
		"sram/kept as its media under save/carts/n64, not a core's directory")
	if N64SaveMedia.supported(n64.get_libretro_node()):
		_eq(n64.memcards().sram_path_for_run("parallel_n64"), "",
			"sram/a run binds the media by id and keeps no SAVE_RAM block")
	_eq(str(n64.memcards()._n64_media()["cart_id"]), "__sram_selftest_n64",
		"sram/and the media it binds are the seated cartridge's")
	_eq(n64.memcards().rtc_path_for_run("parallel_n64"), "", "sram/an N64 cartridge has no clock file")
	n64._snapped_cartridge = null
	n64_cart.queue_free()
	n64.queue_free()

	# A Game Boy cartridge read through a Transfer Pak is the same battery a Game
	# Boy playing it reads: the pak files it under the cartridge's system, not the
	# N64's core.
	var gb: Node3D = sys_scene.instantiate()
	gb.systemid = "gb"
	add_child(gb)
	for i in range(20):
		await get_tree().process_frame
	var gb_cart := _StubRomCart.new()
	gb_cart.save_id = "__sram_selftest_gb"
	gb_cart.rom_path = "/nonexistent/__sram_selftest.gb"
	add_child(gb_cart)
	gb.rom_path = gb_cart.rom_path
	gb._snapped_cartridge = gb_cart
	var pak := TransferPak.new()
	pak._cart = gb_cart
	_eq(pak.cart_save_path("mupen64plus_next"), gb.memcards()._compose_sram_path("sameboy"),
		"sram/a Transfer Pak reads the save a Game Boy wrote")
	# But the clock is the N64 core's own: its layout is not sameboy's.
	_eq(pak.cart_rtc_path("mupen64plus_next"),
		SramPaths.rtc_path(pak.cart_save_path("mupen64plus_next"), "mupen64plus_next"),
		"rtc/a Transfer Pak keeps the cartridge's clock beside its battery")
	_ok(pak.cart_rtc_path("mupen64plus_next") != gb.memcards().rtc_path_for_run("sameboy"),
		"rtc/under the N64 core, apart from a Game Boy's clock")
	pak.free()

	# The battery is one file for every core; the clock is one per core, because
	# each core lays its clock out its own way.
	var battery: String = gb.memcards()._compose_sram_path("sameboy")
	_eq(gb.memcards().rtc_path_for_run("sameboy"), SramPaths.rtc_path(battery, "sameboy"),
		"rtc/a cartridge's clock sits beside its battery")
	_ok(gb.memcards().rtc_path_for_run("sameboy").ends_with("__sram_selftest_gb.sameboy.rtc"),
		"rtc/named <save_id>.<core>.rtc")
	_ok(gb.memcards().rtc_path_for_run("sameboy") != gb.memcards().rtc_path_for_run("gambatte"),
		"rtc/and each core keeps its own")
	_eq(SramPaths.rtc_path("", "sameboy"), "", "rtc/no battery, no clock")
	gb._snapped_cartridge = null
	gb_cart.queue_free()
	gb.queue_free()
	await get_tree().process_frame


## Deleting a save takes its clocks, and nobody else's.
func _test_delete_save_clocks() -> void:
	var dir := SramPaths.cart_save_dir("__rtc_selftest", "", "/nonexistent/__rtc_selftest.gb")
	var battery := dir.path_join("aaaaaaaaaaaaaaaa.srm")
	var clocks := [dir.path_join("aaaaaaaaaaaaaaaa.gambatte.rtc"),
		dir.path_join("aaaaaaaaaaaaaaaa.sameboy.rtc")]
	var other := dir.path_join("aaaaaaaaaaaaaaaa.sameboy.srm")
	var other_clock := dir.path_join("aaaaaaaaaaaaaaaa.sameboy.gambatte.rtc")
	for p: String in [battery, other, other_clock] + clocks:
		_write_scratch(p)
	_ok(SramPaths.delete_save("__rtc_selftest", "gambatte", "/nonexistent/__rtc_selftest.gb",
			"aaaaaaaaaaaaaaaa"), "rtc/delete_save succeeds")
	_ok(not FileAccess.file_exists(battery), "rtc/the battery is gone")
	_ok(not FileAccess.file_exists(clocks[0]) and not FileAccess.file_exists(clocks[1]),
		"rtc/and every core's clock for it")
	_ok(FileAccess.file_exists(other) and FileAccess.file_exists(other_clock),
		"rtc/but not a save whose id only starts the same")
	_remove_scratch(other_clock)
	_remove_scratch(other, 2)


## SaveMigration over a scratch tree: never the player's own saves.
func _test_save_migration() -> void:
	var base := ProjectSettings.globalize_path("user://__save_migration_selftest")
	_rmtree(base)
	var save := base.path_join("save")
	var rooms := base.path_join("scenes")
	var roms := base.path_join("roms")
	var carts := save.path_join("carts")

	var by_room := save.path_join("sameboy/Pokemon Red/aaaaaaaaaaaaaaaa.srm")
	_write_scratch(by_room, PackedByteArray([1, 2, 3]))
	var by_stem := save.path_join("mesen/Zelda/bbbbbbbbbbbbbbbb.srm")
	_write_scratch(by_stem)
	_write_scratch(roms.path_join("nes/Zelda.nes"))
	var nowhere := save.path_join("fceumm/Nowhere/cccccccccccccccc.srm")
	_write_scratch(nowhere)
	var ambiguous := save.path_join("fceumm/Dup/ffffffffffffffff.srm")
	_write_scratch(ambiguous)
	_write_scratch(roms.path_join("nes/Dup.nes"))
	_write_scratch(roms.path_join("famicom/Dup.nes"))
	var n64 := save.path_join("mupen64plus_next/Stadium/dddddddddddddddd.srm")
	_write_scratch(n64)
	var flat := save.path_join("bsnes/Mario Paint.srm")
	_write_scratch(flat)
	var probe := save.path_join("fceumm/sram_probe/probe_1.srm")
	_write_scratch(probe)
	var card := save.path_join("memcards/playstation/card.mcr")
	_write_scratch(card)
	var unit := save.path_join("snes9x/bsx_cart/bsx_cart.srm")
	_write_scratch(unit)
	var older := save.path_join("sameboy/Tetris/eeeeeeeeeeeeeeee.srm")
	_write_scratch(older, PackedByteArray([10]))
	# Modified times are whole seconds.
	await get_tree().create_timer(1.1).timeout
	var newer := save.path_join("gambatte/Tetris/eeeeeeeeeeeeeeee.srm")
	_write_scratch(newer, PackedByteArray([20]))
	JsonStore.write_dict(rooms.path_join("bedroom/slot.json"), {"objects": [
		{"type": "cartridge", "save_id": "aaaaaaaaaaaaaaaa", "cart_systemid": "gb"},
		{"type": "cartridge", "save_id": "dddddddddddddddd", "cart_systemid": "n64"},
		{"type": "transfer_pak", "cart": {"save_id": "eeeeeeeeeeeeeeee", "cart_systemid": "gb"}},
	]})

	var ledger := _StubLedger.new()
	var report := SaveMigration.run(save, rooms, roms, ledger)

	var moved_room := carts.path_join("gb/Pokemon Red/aaaaaaaaaaaaaaaa.srm")
	_ok(FileAccess.file_exists(moved_room) and not FileAccess.file_exists(by_room),
		"migrate/ a save its room names moves under that system")
	_eq(FileAccess.get_file_as_bytes(moved_room), PackedByteArray([1, 2, 3]),
		"migrate/ with its bytes")
	_ok(FileAccess.file_exists(carts.path_join("nes/Zelda/bbbbbbbbbbbbbbbb.srm")),
		"migrate/ a save no room names moves by its ROM's folder")
	_ok(FileAccess.file_exists(nowhere) and nowhere in report["left"],
		"migrate/ a save nothing names stays where it is")
	_ok(FileAccess.file_exists(ambiguous) and ambiguous in report["left"],
		"migrate/ a ROM name two systems share decides nothing")
	_ok(not FileAccess.file_exists(n64)
			and FileAccess.file_exists(save.path_join("mupen64plus_next/legacy/Stadium/dddddddddddddddd.srm")),
		"migrate/ an N64 block is set aside in its core's legacy/, never deleted")
	_ok(not DirAccess.dir_exists_absolute(carts.path_join("n64/Stadium")),
		"migrate/ and a block too short to hold a medium gives no medium file")
	_ok(FileAccess.file_exists(flat) and FileAccess.file_exists(probe)
			and FileAccess.file_exists(card),
		"migrate/ files that are not a cartridge save are not touched")
	_ok(not probe in report["left"], "migrate/ and are not reported as unresolved")
	_ok(FileAccess.file_exists(carts.path_join("snes/bsx_cart/bsx_cart.srm")),
		"migrate/ a unit's battery moves under its host")
	_eq(FileAccess.get_file_as_bytes(carts.path_join("gb/Tetris/eeeeeeeeeeeeeeee.srm")),
		PackedByteArray([20]), "migrate/ of two cores' copies of one save, the newer takes its name")
	_eq(FileAccess.get_file_as_bytes(carts.path_join("gb/Tetris/eeeeeeeeeeeeeeee.sameboy.srm")),
		PackedByteArray([10]), "migrate/ and the older is kept beside it")
	_ok([by_room, moved_room] in ledger.moves, "migrate/ the sync record follows the file")
	_ok(ledger.saved, "migrate/ and the ledger is written")
	_ok(report["failed"].is_empty(), "migrate/ nothing failed")
	_rmtree(base)

	# RommSaveSync.rekey itself, never persisted.
	var sync := RommSaveSync.new()
	var real_save := CoreDownloadManager.default_core_root().path_join("save")
	var from := real_save.path_join("sameboy/G/aaaaaaaaaaaaaaaa.srm")
	var to := real_save.path_join("carts/gb/G/aaaaaaaaaaaaaaaa.srm")
	var record := {"last_hash": "abc", "rom_id": 7, "server_save_id": 9, "slot": "aaaaaaaaaaaaaaaa"}
	sync._state[RommSaveSync.key_for(from)] = record.duplicate()
	_ok(sync.rekey(from, to), "migrate/ the RomM ledger re-keys a moved save")
	_eq(sync.record_for(to), record, "migrate/ keeping its hash, rom, server save and slot")
	_ok(sync.record_for(from).is_empty(), "migrate/ and dropping the old path")
	_ok(not sync.rekey(from, to), "migrate/ a path with no record re-keys nothing")
	sync.free()


## An N64 block as both cores keep SAVE_RAM: eeprom, four paks, sram, flashram,
## each at its formatted blank; `tail` more bytes for parallel_n64's 64DD field.
func _n64_block(tail := 0) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(N64Card.SRM_SHARED_SIZE + tail)
	b.fill(0)
	for i in N64Card.SRM_EEPROM_SIZE:
		b[N64Card.SRM_EEPROM_OFFSET + i] = 0xFF
	for i in N64Card.SRM_FLASH_SIZE:
		b[N64Card.SRM_FLASH_OFFSET + i] = 0xFF
	return b


func _with_pattern(b: PackedByteArray, offset: int, seed: int) -> PackedByteArray:
	for i in 64:
		b[offset + i] = (seed + i * 7) & 0xFF
	return b


## Layout 3: an N64 core's one block split into the cartridge's media. Over a
## scratch tree, never the player's.
func _test_n64_media_migration() -> void:
	var base := ProjectSettings.globalize_path("user://__n64_media_migration_selftest")
	_rmtree(base)
	var save := base.path_join("save")
	var rooms := base.path_join("scenes")
	var roms := base.path_join("roms")
	var n64 := save.path_join("carts/n64")

	var kart_id := "1111111111111111"
	var older := save.path_join("mupen64plus_next/Mario Kart 64/%s.srm" % kart_id)
	var older_block := _with_pattern(_n64_block(), N64Card.SRM_EEPROM_OFFSET, 3)
	_write_scratch(older, older_block)
	await get_tree().create_timer(1.1).timeout
	var newer := save.path_join("parallel_n64/Mario Kart 64/%s.srm" % kart_id)
	var newer_block := _with_pattern(_n64_block(4096), N64Card.SRM_EEPROM_OFFSET, 90)
	_write_scratch(newer, newer_block)
	var zelda_id := "2222222222222222"
	var zelda := save.path_join("parallel_n64/Zelda/%s.srm" % zelda_id)
	var zelda_block := _with_pattern(_n64_block(), N64Card.SRM_SRAM_OFFSET, 40)
	_write_scratch(zelda, zelda_block)
	var disk_id := "3333333333333333"
	var disk_only := save.path_join("mupen64plus_next/Mario Artist/%s.srm" % disk_id)
	_write_scratch(disk_only, _n64_block())
	var not_n64_core := save.path_join("some_other_n64/Zelda/4444444444444444.srm")
	_write_scratch(not_n64_core, zelda_block)
	JsonStore.write_dict(rooms.path_join("bedroom/slot.json"), {"objects": [
		{"type": "cartridge", "save_id": kart_id, "cart_systemid": "n64"},
		{"type": "cartridge", "save_id": zelda_id, "cart_systemid": "n64"},
		{"type": "cartridge", "save_id": "4444444444444444", "cart_systemid": "n64"},
		{"type": "cartridge", "save_id": disk_id, "cart_systemid": "n64dd"},
	]})

	var ledger := _StubLedger.new()
	var report := SaveMigration.run(save, rooms, roms, ledger)

	var eep := n64.path_join("Mario Kart 64/%s.eep" % kart_id)
	_eq(FileAccess.get_file_as_bytes(eep), N64Card.medium_from_srm(newer_block, "eep"),
		"n64media/ the newer core's EEPROM becomes the cartridge's .eep")
	_eq(FileAccess.get_file_as_bytes(n64.path_join("Mario Kart 64/%s.mupen64plus_next.eep" % kart_id)),
		N64Card.medium_from_srm(older_block, "eep"),
		"n64media/ and the other core's different copy is kept beside it")
	_ok(not FileAccess.file_exists(n64.path_join("Mario Kart 64/%s.sra" % kart_id))
			and not FileAccess.file_exists(n64.path_join("Mario Kart 64/%s.fla" % kart_id)),
		"n64media/ a medium at its formatted blank gets no file")
	_eq(FileAccess.get_file_as_bytes(n64.path_join("Zelda/%s.sra" % zelda_id)).size(), N64Card.SRM_SRAM_SIZE,
		"n64media/ an SRAM game gets its .sra, the SRAM alone")
	_ok(FileAccess.file_exists(save.path_join("parallel_n64/legacy/Mario Kart 64/%s.srm" % kart_id))
			and FileAccess.file_exists(save.path_join("mupen64plus_next/legacy/Mario Kart 64/%s.srm" % kart_id))
			and not FileAccess.file_exists(newer) and not FileAccess.file_exists(older),
		"n64media/ every core's block goes to that core's legacy/")
	_ok(FileAccess.file_exists(save.path_join("mupen64plus_next/legacy/Mario Artist/%s.srm" % disk_id))
			and not DirAccess.dir_exists_absolute(save.path_join("carts/n64dd/Mario Artist")),
		"n64media/ a disk-only run's block is set aside and makes no file")
	_ok(FileAccess.file_exists(not_n64_core),
		"n64media/ a core whose block layout is not known is left alone")
	_ok([newer, eep] in ledger.moves, "n64media/ the sync record follows the newest block to its medium")
	_ok(not ([older, eep] in ledger.moves), "n64media/ and only the newest")
	_ok(report["failed"].is_empty(), "n64media/ nothing failed")

	# Run again over the result: a migrated tree is left as it is.
	var again := SaveMigration.run(save, rooms, roms, null)
	_ok(again["moved"].is_empty() and again["failed"].is_empty(), "n64media/ a second run moves nothing")
	_eq(FileAccess.get_file_as_bytes(eep), N64Card.medium_from_srm(newer_block, "eep"),
		"n64media/ and the .eep is unchanged")
	_rmtree(base)


## The media's names, the RomM key that keeps a cartridge one save, a pulled
## block cut down to its medium, the ids against the extension's header and the
## hash parallel_n64 names a disk's save by.
func _test_n64_media_paths() -> void:
	var root := CoreDownloadManager.default_core_root().path_join("save")
	var rom := "C:/roms/n64/__n64_media_selftest.z64"
	var sid := "5555555555555555"
	var eep := SramPaths.medium_save_path("n64", rom, sid, "eep")
	var sra := SramPaths.medium_save_path("n64", rom, sid, "sra")
	_eq(eep, root.path_join("carts/n64/__n64_media_selftest/%s.eep" % sid),
		"n64paths/ a medium's file is save/carts/n64/<stem>/<save_id>.<ext>")
	_eq(SramPaths.resolve_cart_save("n64", "parallel_n64", rom, sid), eep,
		"n64paths/ with nothing written, the cartridge save is named by its first medium")
	_eq(SramPaths.cart_save_dir("n64", "parallel_n64", rom), eep.get_base_dir(),
		"n64paths/ whichever core runs it")

	# The player's real save root, so a unique stem and cleaned up after.
	_write_scratch(sra, PackedByteArray([1, 2, 3]))
	_eq(SramPaths.cart_save_path("n64", "mupen64plus_next", rom, sid), sra,
		"n64paths/ once the game writes SRAM, the .sra is the cartridge's save")
	var listed := SramPaths.list_saves("n64", "", rom)
	_ok(listed.size() == 1 and str(listed[0]["save_id"]) == sid and str(listed[0]["path"]) == sra,
		"n64paths/ and the save list shows it once")
	_ok(SramPaths.delete_save("n64", "", rom, sid) and not FileAccess.file_exists(sra),
		"n64paths/ deleting the save removes its medium")
	DirAccess.remove_absolute(sra.get_base_dir())

	_eq(RommSaveSync.key_for(eep), RommSaveSync.key_for(sra),
		"n64paths/ RomM keys a cartridge's media as one save")
	_ok(RommSaveSync.key_for(eep) != RommSaveSync.key_for(
			SramPaths.medium_save_path("n64", rom, "6666666666666666", "eep")),
		"n64paths/ and another cartridge as another")
	var gb := root.path_join("carts/gb/Tetris/%s.srm" % sid)
	_ok(RommSaveSync.key_for(gb).ends_with(".srm"), "n64paths/ a whole .srm keeps its key as it was")

	var block := _with_pattern(_n64_block(), N64Card.SRM_SRAM_OFFSET, 11)
	_eq(RommSaveSync.bytes_for_local(sra, block), N64Card.medium_from_srm(block, "sra"),
		"n64paths/ a pulled whole block is cut down to the medium it is written over")
	var medium := N64Card.medium_from_srm(block, "eep")
	_eq(RommSaveSync.bytes_for_local(eep, medium), medium, "n64paths/ a medium pulled as itself is left alone")
	_eq(RommSaveSync.bytes_for_local(gb, block), block, "n64paths/ and so is anything not a medium")

	# Held to the header both cores' forks carry.
	var header := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://")
		.path_join("../extensions/libretro-godot/src/N64SaveRegions.hpp"))
	var ids := {}
	var re := RegEx.create_from_string("(?m)^#define\\s+(RETRO_MEMORY_N64_\\w+)\\s+\\(\\(0x([0-9a-fA-F]+) << 8\\)")
	for m: RegExMatch in re.search_all(header):
		ids[m.get_string(1)] = m.get_string(2).hex_to_int() << 8
	var re_pak := RegEx.create_from_string("(?m)^#define\\s+RETRO_MEMORY_N64_MEMPAK\\(port\\)\\s+\\(\\(\\(0x([0-9a-fA-F]+) \\+")
	var pak := re_pak.search(header)
	_ok(ids.size() == 4 and pak != null, "n64paths/ N64SaveRegions.hpp is read (%d ids)" % ids.size())
	_eq(int(ids.get("RETRO_MEMORY_N64_EEPROM", -1)), N64Card.MEMORY_EEPROM, "n64paths/ EEPROM's id is the header's")
	_eq(int(ids.get("RETRO_MEMORY_N64_SRAM", -1)), N64Card.MEMORY_SRAM, "n64paths/ SRAM's id is the header's")
	_eq(int(ids.get("RETRO_MEMORY_N64_FLASHRAM", -1)), N64Card.MEMORY_FLASHRAM, "n64paths/ FlashRAM's id is the header's")
	_eq(int(ids.get("RETRO_MEMORY_N64_DD_DISK", -1)), N64Card.MEMORY_DD_DISK, "n64paths/ the disk's id is the header's")
	if pak != null:
		_eq((pak.get_string(1).hex_to_int() + 2) << 8, N64Card.memory_mempak(2), "n64paths/ a pak's id is the header's")

	# dd_staged_name's hash, against a reference computed outside Godot.
	var head := PackedByteArray()
	for i in 1000:
		head.append(i % 251)
	_eq(N64SaveMedia.fnv1a64_hex(head, 70000), "b1d49b1585775fc9",
		"n64paths/ parallel_n64's disk-save name is hashed as it hashes it")
	_eq(N64SaveMedia.fnv1a64_hex(PackedByteArray(), 0), "44bd2bd473ccf799",
		"n64paths/ including the high half's carries")

	# A netplay start carries the media, and only the media that exist.
	_ok(N64SaveMedia.unpack_net(PackedByteArray([1, 2, 3])).is_empty(),
		"n64paths/ a payload that is not the media's unpacks to nothing")
	var packed := var_to_bytes({N64SaveMedia.NET_KEY: {N64Card.MEMORY_SRAM: PackedByteArray([9])}})
	_eq(N64SaveMedia.unpack_net(packed), {N64Card.MEMORY_SRAM: PackedByteArray([9])},
		"n64paths/ and the media's payload round-trips")
	_ok(N64SaveMedia.applies("n64", "mupen64plus_next_gles3") and N64SaveMedia.applies("n64dd", "parallel_n64")
			and not N64SaveMedia.applies("n64", "ares") and not N64SaveMedia.applies("snes", "parallel_n64"),
		"n64paths/ only the two cores whose block is save_memory_data")


## The folders named for a systemid, moved to the name it has now. Over a scratch
## tree, never the player's.
func _test_systemid_migration() -> void:
	var base := ProjectSettings.globalize_path("user://__systemid_migration_selftest")
	_rmtree(base)
	var save := base.path_join("save")
	var roms := base.path_join("roms")
	var carts := save.path_join("carts")

	var battery := carts.path_join("game_boy/Pokemon Red/aaaaaaaaaaaaaaaa.srm")
	_write_scratch(battery, PackedByteArray([1, 2, 3]))
	var clock := carts.path_join("game_boy/Pokemon Red/aaaaaaaaaaaaaaaa.gambatte.rtc")
	_write_scratch(clock, PackedByteArray([4]))
	var unit := carts.path_join("super_nes/bsx_cart/bsx_cart.srm")
	_write_scratch(unit)
	var unchanged := carts.path_join("nes/Zelda/bbbbbbbbbbbbbbbb.srm")
	_write_scratch(unchanged)
	var card := save.path_join("memcards/playstation/card.mcr")
	_write_scratch(card)
	var by_core := save.path_join("mupen64plus_next/Stadium/dddddddddddddddd.srm")
	_write_scratch(by_core)
	# The same save under both names: the old folder's copy is the older one.
	var old_copy := carts.path_join("mega_drive/Sonic/eeeeeeeeeeeeeeee.srm")
	_write_scratch(old_copy, PackedByteArray([10]))
	await get_tree().create_timer(1.1).timeout
	var new_copy := carts.path_join("genesis/Sonic/eeeeeeeeeeeeeeee.srm")
	_write_scratch(new_copy, PackedByteArray([20]))

	_write_scratch(roms.path_join("super_nes/Game.sfc"))
	_write_scratch(roms.path_join("super_nes/media/box/Game.png"))
	_write_scratch(roms.path_join("nintendo_64/Old.z64"))
	_write_scratch(roms.path_join("n64/New.z64"))
	_write_scratch(roms.path_join("sfc/Famicom Game.sfc"))

	_eq(RomLibrary.resolve_rom_dir(roms, "snes"), roms.path_join("super_nes"),
		"sysid/ before the move a library is read from the folder it has")

	var ledger := _StubLedger.new()
	var report := SystemIdMigration.run(save, roms, ledger)

	var moved := carts.path_join("gb/Pokemon Red/aaaaaaaaaaaaaaaa.srm")
	_ok(FileAccess.file_exists(moved) and not FileAccess.file_exists(battery),
		"sysid/ a battery moves to its system's new name")
	_eq(FileAccess.get_file_as_bytes(moved), PackedByteArray([1, 2, 3]), "sysid/ with its bytes")
	_ok(FileAccess.file_exists(carts.path_join("gb/Pokemon Red/aaaaaaaaaaaaaaaa.gambatte.rtc")),
		"sysid/ and its clock goes with it")
	_ok(not DirAccess.dir_exists_absolute(carts.path_join("game_boy")),
		"sysid/ leaving no empty folder behind")
	_ok(FileAccess.file_exists(carts.path_join("snes/bsx_cart/bsx_cart.srm")),
		"sysid/ a unit's battery moves under its host's new name, its own id unchanged")
	_ok(FileAccess.file_exists(unchanged), "sysid/ a system whose id did not change is not touched")
	_ok(FileAccess.file_exists(card),
		"sysid/ a memory card's family is not a systemid and does not move")
	_ok(FileAccess.file_exists(by_core), "sysid/ nor does a save keyed by core")
	_eq(FileAccess.get_file_as_bytes(new_copy), PackedByteArray([20]),
		"sysid/ of one save under both names, the newer keeps the name")
	_eq(FileAccess.get_file_as_bytes(carts.path_join("genesis/Sonic/eeeeeeeeeeeeeeee.mega_drive.srm")),
		PackedByteArray([10]), "sysid/ and the older is kept beside it")
	_ok([battery, moved] in ledger.moves and ledger.saved, "sysid/ the sync record follows the file")
	_ok(report["failed"].is_empty(), "sysid/ nothing failed")

	_ok(FileAccess.file_exists(roms.path_join("snes/Game.sfc"))
			and FileAccess.file_exists(roms.path_join("snes/media/box/Game.png"))
			and not DirAccess.dir_exists_absolute(roms.path_join("super_nes")),
		"sysid/ a ROM folder moves whole, scraped media and all")
	_ok(FileAccess.file_exists(roms.path_join("nintendo_64/Old.z64"))
			and roms.path_join("nintendo_64") in report["folders_left"],
		"sysid/ a ROM folder whose new name is taken stays, and is reported")
	_eq(RomLibrary.resolve_rom_dir(roms, "snes"), roms.path_join("snes"),
		"sysid/ after the move the new folder is the library")
	_eq(RomLibrary.resolve_rom_dir(roms, "genesis"), roms.path_join("genesis"),
		"sysid/ a system with no folder at all resolves to its own name")
	DirAccess.remove_absolute(roms.path_join("snes/media/box/Game.png"))
	_rmtree(roms.path_join("snes"))
	_eq(RomLibrary.resolve_rom_dir(roms, "snes"), roms.path_join("sfc"),
		"sysid/ ES-DE's other folder for a machine is read when it is the only one")
	_rmtree(base)


func _write_scratch(path: String, bytes := PackedByteArray([0])) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


## The file, then `levels` of the directories above it, each only if empty.
func _remove_scratch(path: String, levels := 1) -> void:
	DirAccess.remove_absolute(path)
	var dir := path.get_base_dir()
	for i in levels:
		DirAccess.remove_absolute(dir)
		dir = dir.get_base_dir()


func _rmtree(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for d: String in DirAccess.get_directories_at(path):
		_rmtree(path.path_join(d))
	for f: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)


## The cabling gate SystemAudio applies: whether a machine can be heard at all
## as it is currently wired.
##
## Pinned here because NOTHING else covers it. av_tests' audio/ cases drive a
## mock that answers set_audio_volume itself, so they measure tv.gd's routing
## decision and never reach a RetroSystem's own audio path — deleting this gate
## outright leaves all 22 suites green, which is how the gap was found. It was
## worth catching: the gate is the only thing stopping a socketed console with
## nothing plugged into it from playing at full volume out of its own shell.
##
## The rule: hardware with phono sockets is silent until an audio cord reaches a
## set, exactly as the real thing is. Hardware on a captive lead carries its own
## speaker — the handhelds, the Virtual Boy — and is always live.
func _test_audio_cabling_gate() -> void:
	var sys := preload("res://Scenes/Objects/system.tscn").instantiate() as RetroSystem
	sys.systemid = "nes"
	add_child(sys)

	# A captive lead: no sockets at all, so there is nothing to be unplugged from.
	sys._av_ports = []
	sys._av_speaker_l = -1
	sys._av_speaker_r = -1
	_ok(sys._audio._is_live(), "audio/captive-lead hardware is always live")
	_ok(not bool(sys.audio_speakers().get("socketed", true)),
		"audio/and reports itself unsocketed")

	# Sockets, but no cord in any of them.
	sys._av_ports = [null, null]
	_ok(not sys._audio._is_live(), "audio/a socketed machine wired to nothing is silent")

	# Half connected is still audible — one cord carries one channel.
	sys._av_speaker_l = 0
	_ok(sys._audio._is_live(), "audio/one audio cord makes it live")
	sys._av_speaker_l = -1
	sys._av_speaker_r = 1
	_ok(sys._audio._is_live(), "audio/either channel alone makes it live")

	# The speaker map the component reads. Deliberately answered WITHOUT
	# resolving the sink: _apply_av_feed invalidates the gain cache one line
	# before it assigns _av_tv, where _audio_tv() would still name the old set.
	var spk: Dictionary = sys.audio_speakers()
	_eq(spk.get("left", 99), -1, "audio/the speaker map carries left")
	_eq(spk.get("right", 99), 1, "audio/the speaker map carries right")
	_ok(not spk.has("tv"), "audio/and does not resolve the sink")

	sys.queue_free()


# ---------------------------------------------------------------------------
# The per-console storages: one list, walked in one order.
#
# power_on, the stop, a session's start and the first frame each walk
# RetroSystem._storages, so the ORDER is the order things are staged and drained
# in -- the Dreamcast's VMUs first (their stop drain always ran first), the
# Xbox's last. Which of them a lockstep session stages is a decision, written
# down in each storage's stages_in_session(): the Sega CD's and the Saturn
# cartridge's (the core reads them from files at load), not the 3DO's NVRAM
# (Opera carries it in its savestate, so the host's would be drained over this
# console's), the Xbox's or the VMUs'. The refusal cards keep their words.
# ---------------------------------------------------------------------------
func _test_storage_lifecycle() -> void:
	var sys := _system("genesis")
	var kinds: Array = []
	for storage: ConsoleStorage in sys._storages:
		kinds.append(str(storage.name))
	_eq(kinds, ["VmuStorage", "SegaCdStorage", "SaturnStorage", "ThreeDoStorage", "XboxStorage", "PcDiskStorage"],
		"storage/six storages, in lifecycle order")
	var staged_in_session: Array = []
	for storage: ConsoleStorage in sys._storages:
		if storage.stages_in_session():
			staged_in_session.append(str(storage.name))
	_eq(staged_in_session, ["SegaCdStorage", "SaturnStorage"],
		"storage/a session stages the Sega CD and the Saturn cartridge only")
	_eq(sys.sega_cd_storage().busy_title(),
		"%s in use" % RegionalNames.addon_name("sega_cd", "Sega CD"), "storage/Sega CD card title")
	_eq(sys.saturn_storage().busy_title(), "Cartridge in use", "storage/Saturn card title")
	_eq(sys.three_do_storage().busy_title(), "3DO in use", "storage/3DO card title")
	_eq((sys._storages[4] as XboxStorage).busy_title(), "Xbox in use", "storage/Xbox card title")
	_eq((sys._storages[0] as VmuStorage).busy_title(), "", "storage/a VMU never refuses a power-on")
	# Off the tree nothing is busy, and a bare machine's refusal walk says so.
	_ok(not sys._refused_by_busy_storage("genesis_plus_gx"),
		"storage/a machine with nothing staged anywhere is not refused")
	sys.free()


# ---------------------------------------------------------------------------
# The by-name contracts other code relies on, checked against the scripts.
#
# NetplaySession drives three kinds of machine through NetMachine.REQUIRED, and
# a set calls AvSourceContract.REQUIRED on whatever it carries. Neither has a
# base class to make a missing method a parse error, so this is where one that
# was dropped or renamed shows. Also the boot-time extension check: the in-tree
# libretro-godot binds every method system.gd calls on it.
# ---------------------------------------------------------------------------
func _test_machine_contracts() -> void:
	for path: String in ["res://Scripts/Objects/systems/system.gd",
			"res://Scripts/Objects/peripherals/gb_printer/gb_printer.gd",
			"res://Scripts/Objects/peripherals/vmu_card.gd"]:
		var gaps := NetMachine.missing_in_script(load(path) as Script)
		_ok(gaps.is_empty(), "contract/%s is a whole NetMachine" % path.get_file(), ", ".join(gaps))
	for path: String in ["res://Scripts/Objects/systems/system.gd",
			"res://Scripts/Objects/media/vcr_player.gd",
			"res://Scripts/Objects/media/dvd_player.gd"]:
		var gaps := AvSourceContract.missing_in_script(load(path) as Script)
		_ok(gaps.is_empty(), "contract/%s is a whole A/V source" % path.get_file(), ", ".join(gaps))
	# And the check can fail: a script that is no machine at all is all gaps.
	_eq(NetMachine.missing_in_script(load("res://Scripts/Objects/systems/console_storage.gd") as Script).size(),
		NetMachine.REQUIRED.size() + NetMachine.REQUIRED_PROPERTIES.size(),
		"contract/a script that is not a machine misses every method")
	var stale := RetroSystem.stale_libretro_methods()
	_ok(stale.is_empty(), "contract/the libretro-godot extension binds every method system.gd calls",
		", ".join(stale))


class _CordEnd extends Node3D:
	var pad: Node3D = null

	func get_controller() -> Node3D:
		return pad


# ---------------------------------------------------------------------------
# A port is handed a cable END or a thing that is its own plug, and every port
# path unwraps it the same way (SystemPorts.controller_of).
# ---------------------------------------------------------------------------
func _test_port_unwrap() -> void:
	var pad := Node3D.new()
	var plug := _CordEnd.new()
	plug.pad = pad
	_eq(SystemPorts.controller_of(plug), pad, "ports/a cable end unwraps to the pad behind it")
	var own := Node3D.new()
	_eq(SystemPorts.controller_of(own), own, "ports/a thing that is its own plug is itself")
	_eq(SystemPorts.controller_of(null), null, "ports/nothing unwraps to nothing")
	plug.free()
	pad.free()
	own.free()


class _StubCart extends Node3D:
	var save_id := ""


class _StubRomCart extends _StubCart:
	var rom_path := ""
	var systemid := ""


class _StubLedger extends RefCounted:
	var moves: Array = []
	var saved := false

	func rekey(old_path: String, new_path: String) -> bool:
		moves.append([old_path, new_path])
		return true

	func save_state() -> bool:
		saved = true
		return true
