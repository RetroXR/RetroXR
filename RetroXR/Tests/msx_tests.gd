## The MSX in primitives (sony_hb75p_primitive) and what goes with it: the HBD-50 on its interface
## cartridge, the SDC-500, the JS-55 joystick, the MOS-1 mouse, the KX-14CP1 monitor.
##
##     "$godot" --headless --path RetroXR res://Tests/msx_tests.tscn
##
## registry/  the platform's only shipped model (no PC tower), yielding to a mod's; its cord, its
##            media's kinds, what its card lists.
## machine/   MsxMachine: which profile for which file and firmware, no profile with a ROM missing,
##            the refusals and the notices, what goes in where. On files of the right size only.
## options/   what the core is told: never Auto, 50 Hz, and nothing of it for the other machines
##            on the same core.
## keys/      every key its own zone and code; the codes blueMSX reads for the ones named otherwise.
## system/    the ports, the two slots and the lid, POWER, the sockets on their anchors.
## units/     each unit's body is its row's size; the drive on the interface on slot 2; the
##            recorder; a disk changed while it runs; what the core's plan gets of it.
## ports/     the joystick's triggers, no SELECT from it or any pad; the mouse, and the word
##            that the core reads none.
## monitor/   the KX-14CP1's inputs, keys, lamps and knobs; the MSX's RGB and composite into it.
## save/      a room with all of it comes back as it was.
##
## Exits 0 when everything passes, 1 otherwise.
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 117
const ROOM := "__msx_tests"
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const EXPANSION_SCENE := preload("res://Scenes/Objects/expansion.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const TV_SCENE := preload("res://Scenes/Objects/tv.tscn")
const MOUSE_SCENE := preload("res://Scenes/Objects/peripherals/msx_mouse.tscn")
const JOYSTICK_SCENE := preload("res://Scenes/Objects/controllers/sony/sony_js55.tscn")
const CX40_SCENE := preload("res://Scenes/Objects/controllers/atari/atari_2600_cx40.tscn")
const AV_CABLE := preload("res://Scenes/Objects/cables/msx_av_cable.tscn")
const SCART_CABLE := preload("res://Scenes/Objects/cables/scart_cable.tscn")
const MSX := "msx"
const MODEL := "sony_hb75p_primitive"
const RK_A := 97
const SELECT_BIT := 1 << ControllerBindings.JOYPAD_SELECT
## Files of the size MsxMachine looks for and nothing in them: no firmware is ever here.
const HB75P := {"Machines/MSX - Sony HB-75P/75pbios.rom": 32768, "Machines/MSX - Sony HB-75P/75pnote.rom": 16384}
const GENERIC := {"Machines/Shared Roms/MSX.rom": 32768}
const MSX2 := {"Machines/Shared Roms/MSX2.rom": 32768, "Machines/Shared Roms/MSX2EXT.rom": 16384}
const DISK := {"Machines/Shared Roms/PHILIPSDISK.rom": 16384}
const CBIOS := {"Machines/MSX - C-BIOS/cbios_main_msx1.rom": 32768, "Machines/MSX - C-BIOS/cbios_logo_msx1.rom": 16384}
const CBIOS2 := {"Machines/MSX2 - C-BIOS/cbios_main_msx2.rom": 32768, "Machines/MSX2 - C-BIOS/cbios_logo_msx2.rom": 16384,
	"Machines/MSX2 - C-BIOS/cbios_sub.rom": 16384}


class HostStub extends Node3D:
	var is_powered_on := false
	var sent: Array = []
	var model: RetroSystemModel = null

	func _core_key(code: int, down: bool, _character: int = 0) -> void:
		var at_core := model.core_key_code(code, down)
		if at_core >= 0:
			sent.append([at_core, down])


var _spawned: Array = []
var _scratch := ""


func _ready() -> void:
	suite_tag = "msx"
	get_tree().create_timer(240.0).timeout.connect(func() -> void:
		print("[msx] FAIL  timed out")
		get_tree().quit(1))
	_scratch = ProjectSettings.globalize_path("user://msx_tests")
	_wipe(_scratch)
	_registry()
	_machine()
	_options()
	await _keys()
	await _system()
	await _units()
	await _ports()
	await _monitor()
	await _saved_room()
	_wipe(_scratch)
	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _wipe(dir: String) -> void:
	for d in DirAccess.get_directories_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
		_wipe(dir.path_join(d))
	for f in DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


# ── registry/ ─────────────────────────────────────────────────────────────────

func _registry() -> void:
	var ids := func() -> Array:
		return SystemModelRegistry.rows_for(MSX).map(func(r: Dictionary) -> String: return str(r.get("id", "")))
	_eq(ids.call(), [MODEL], "registry/its own model, and no tower")
	_eq(SystemModelRegistry.current_id("pc_tower", MSX), MODEL, "registry/a saved tower is now it")
	SystemModelRegistry.register_mod_row("t.msx:m", {"platform": MSX, "label": "M",
		"script": "res://Scripts/Objects/system_models/sony_hb75p_model.gd"}, "t.msx")
	_eq(ids.call(), ["t.msx:m"], "registry/a mod's own replaces it")
	SystemModelRegistry.drop_mod("t.msx")
	_ok(SystemModelRegistry.serves("pc_tower", "x68000") and not SystemModelRegistry.serves("pc_tower", MSX), "registry/the tower stays the others'")
	_eq([PowerProfiles.for_machine(MODEL, MSX).get("inlet"), PowerProfiles.for_machine("sony_hbd50", "").get("inlet")], ["cord", "cord"],
		"registry/the computer and the drive each have a mains cord of their own")
	_eq(CoreRecommendations.core_for(MSX), "bluemsx", "registry/its core")
	var kinds := ["a.rom", "a.ri", "a.mx1", "a.mx2", "a.dsk", "a.m3u", "a.cas"].map(func(f: String) -> String: return MediaForm.kind_for(MSX, f))
	_eq(kinds, [MediaForm.KIND_CART, MediaForm.KIND_CART, MediaForm.KIND_CART, MediaForm.KIND_CART, MediaForm.KIND_FLOPPY, MediaForm.KIND_FLOPPY,
		MediaForm.KIND_TAPE], "registry/cartridges, 3.5-inch disks and cassettes by extension")
	var card := SpawnCatalog.items_for(MSX).map(func(i: Dictionary) -> String: return str(i.get("spawn", i.get("id", ""))))
	var lists := func(token: String) -> bool:
		return card.any(func(s: String) -> bool: return s == token or s.get_slice(":", 1) == token)
	_ok(["sony_js55", "sony_mos1", "tv:sony_kx14cp1", "msx_av_cable", "scart_cable", "sony_hbd50", "sony_hbd50_interface", "sony_sdc500"].all(lists)
			and not card.has("retro_keyboard") and not card.has("retro_mouse") and not card.has("vga_cable"),
		"registry/its card: joystick, mouse, monitor, leads, drive with its interface, recorder; none of the tower's things", str(card))


# ── machine/ ──────────────────────────────────────────────────────────────────

## A system folder with these firmware files, by size alone.
func _firmware(dir: String, sets: Array) -> String:
	var root := _scratch.path_join(dir)
	for files: Dictionary in sets:
		for rel: String in files:
			var path := root.path_join(rel)
			DirAccess.make_dir_recursive_absolute(path.get_base_dir())
			var f := FileAccess.open(path, FileAccess.WRITE)
			f.resize(int(files[rel]))
			f.close()
	DirAccess.make_dir_recursive_absolute(root)
	return root


func _plan(sys_dir: String, facts: Dictionary) -> Dictionary:
	var all := {"sys_dir": sys_dir, "no_disk": "/none/no_disc_in_drive.m3u"}
	all.merge(facts)
	return MsxMachine.plan(all)


## Every ROM file a profile names, under `sys_dir`.
func _all_there(sys_dir: String, profile: String) -> bool:
	var named := 0
	for line in profile.split("\n"):
		var file := line.get_slice("\"", 1) if line.contains("\"") else ""
		if file.is_empty():
			continue
		named += 1
		if not FileAccess.file_exists(sys_dir.path_join(file)):
			return false
	return named > 0


func _machine() -> void:
	_eq(["/r/a.mx1", "/r/a.mx2", "/r/A (Japan) (MSX2).rom", "/r/A [MSX1].rom", "/r/msx2/a.rom", "/r/msx1/a.dsk", "/r/a.rom", ""]
			.map(func(p: String) -> int: return MsxMachine.generation_of(p)),
		[1, 2, 2, 1, 2, 1, 0, 0], "machine/a file's generation: its extension, a tag, its folder, else not known")
	var db := _firmware("db", [CBIOS])
	DirAccess.make_dir_recursive_absolute(db.path_join("Databases"))
	var game := _scratch.path_join("game.rom")
	var f := FileAccess.open(game, FileAccess.WRITE)
	f.store_string("an MSX2 game")
	f.close()
	f = FileAccess.open(db.path_join("Databases/msxromdb.xml"), FileAccess.WRITE)
	f.store_string("<hash>0</hash>\n<!-- MSX2 roms -->\n<hash algo=\"sha1\">%s</hash>\n" % "an MSX2 game".sha1_text())
	f.close()
	_eq([MsxMachine.generation_of(game, db), MsxMachine.generation_of(game)], [2, 0], "machine/else the core's own database, by the file's SHA-1")

	var everything := _firmware("all", [HB75P, GENERIC, MSX2, CBIOS, CBIOS2, DISK])
	var generic := _firmware("generic", [GENERIC, CBIOS, CBIOS2])
	var free := _firmware("free", [CBIOS, CBIOS2])
	var none := _firmware("none", [])
	var name_of := func(dir: String, facts: Dictionary) -> String: return str(_plan(dir, facts)["machine"])
	_eq([name_of.call(everything, {}), name_of.call(generic, {}), name_of.call(free, {}), name_of.call(none, {})],
		["RetroXR HB-75P", "RetroXR MSX", "RetroXR C-BIOS", ""], "machine/empty: the HB-75P's own BIOS, else MSX.rom, else C-BIOS, else nothing")
	_ok(MsxMachine.has_firmware(free) and not MsxMachine.has_firmware(none) and str(_plan(none, {})["refusal"].get("title")) == "BIOS required",
		"machine/with no BIOS at all it is refused, not started")
	_eq([name_of.call(everything, {"slot1": "/r/a.mx1"}), name_of.call(everything, {"slot1": "/r/a.mx2"}), name_of.call(everything, {"slot1": "/r/a.rom"}),
			name_of.call(everything, {"slot1": "/r/a.rom", "generation": 1}), name_of.call(everything, {"slot1": "/r/a.mx1", "generation": 2})],
		["RetroXR HB-75P", "RetroXR MSX2", "RetroXR MSX2", "RetroXR HB-75P", "RetroXR MSX2"],
		"machine/a game that says is that; one that does not is an MSX2; the player's say goes first")
	_eq([name_of.call(generic, {"slot1": "/r/a.mx2"}), name_of.call(free, {"slot1": "/r/a.rom"})], ["RetroXR MSX2 C-BIOS", "RetroXR MSX2 C-BIOS"],
		"machine/an MSX2 game with only an MSX1's BIOS runs on the free MSX2 one")
	var only1 := _firmware("only1", [GENERIC])
	_eq([name_of.call(only1, {"slot1": "/r/a.rom"}), _plan(only1, {"slot1": "/r/a.mx2"})["refusal"].get("title")], ["RetroXR MSX", "MSX2 BIOS required"],
		"machine/a game that does not say may try an MSX1; one for the MSX2 is refused there")
	var short := _firmware("short", [{"Machines/MSX - Sony HB-75P/75pbios.rom": 100}, CBIOS])
	_eq(name_of.call(short, {}), "RetroXR C-BIOS", "machine/a BIOS of the wrong size is not one")
	var lower := _firmware("lower", [{"machines/shared roms/msx.ROM": 32768}])
	_ok(str(_plan(lower, {})["profile"]).contains("machines/shared roms/msx.ROM"), "machine/a BIOS is found whatever its case, and named as it is on the disk")

	var bad := []
	for dir: String in [everything, generic, free, only1, short, lower]:
		for facts: Dictionary in [{}, {"slot1": "/r/a.mx1"}, {"slot1": "/r/a.mx2"}, {"slot1": "/r/a.rom", "slot2": "/r/b.rom"}, {"drive": true},
				{"drive": true, "disk": "/r/a.dsk"}, {"tape": "/r/a.cas"}, {"drive": true, "disk": "/r/a.dsk", "tape": "/r/a.cas"}]:
			var p := _plan(dir, facts)
			var refused := not (p["refusal"] as Dictionary).is_empty()
			if refused != str(p["machine"]).is_empty() or (not refused and not _all_there(dir, str(p["profile"]))):
				bad.append([dir.get_file(), facts, p["machine"]])
	_ok(bad.is_empty(), "machine/whatever is installed and put in, no profile names a ROM that is not there (it would hang)", str(bad))

	for medium: Array in [["disk", {"drive": true, "disk": "/r/a.dsk"}], ["tape", {"tape": "/r/a.cas"}]]:
		var p := _plan(free, medium[1])
		_ok(p["refusal"].get("title") == "MSX BIOS required" and str(p["refusal"].get("description")).contains("cartridges only"),
			"machine/a %s with only C-BIOS is refused, and why" % medium[0], str(p["refusal"]))
	var p := _plan(generic, {"drive": true, "disk": "/r/a.dsk"})
	_eq(p["refusal"].get("title"), "Disk ROM required", "machine/a disk without the drive's ROM is refused")
	p = _plan(generic, {"drive": true})
	_ok(p["machine"] == "RetroXR MSX" and p["content"] == "" and p["notices"].size() == 1, "machine/an empty drive without its ROM is left out, and said", str(p))
	p = _plan(everything, {"drive": true, "disk": "/r/a.dsk", "tape": "/r/a.cas", "slot1": "/r/a.rom", "generation": 1})
	_eq([p["machine"], p["content"], p["additional"], p["disks_live"], p["notices"].size()], ["RetroXR HB-75P HBD-50", "/r/a.dsk", "/r/a.rom", true, 1],
		"machine/a disk goes before a tape, with a notice; the cartridge beside it")
	p = _plan(everything, {"drive": true})
	_eq([p["content"], p["disks_live"]], ["/none/no_disc_in_drive.m3u", true], "machine/an empty drive is a disk that is not there, so one can be put in later")
	p = _plan(everything, {"tape": "/r/a.cas", "slot2": "/r/b.rom"})
	_eq([p["content"], p["additional"]], ["/r/a.cas", "/r/b.rom"], "machine/a tape is the content, a cartridge beside it")
	_ok(str(p["notices"][0]["description"]).contains("RUN\"CAS:\""), "machine/and what to type for it is said")
	p = _plan(everything, {"slot1": "/r/a.rom", "slot2": "/r/b.rom"})
	_eq([p["content"], p["additional"]], ["/r/a.rom", "/r/b.rom"], "machine/two cartridges")
	p = _plan(everything, {"slot2": "/r/b.rom"})
	_eq([p["content"], p["additional"]], ["/r/b.rom", ""], "machine/one in slot 2 alone runs too")
	p = _plan(everything, {"slot1": "/r/a.rom", "slot2": "/r/%s.rom" % "b".repeat(260)})
	_ok(p["additional"] == "" and p["notices"].size() == 1, "machine/a path too long for the core's buffer is left out, and said")
	p = _plan(everything, {"tape": "/r/a.cas", "slot1": "/r/a.rom", "slot2": "/r/b.rom"})
	_eq([p["content"], p["additional"], p["notices"].size()], ["/r/a.rom", "/r/b.rom", 1], "machine/a tape with both slots full stays in the recorder, and that is said")
	p = _plan(everything, {"slot1": "/r/a.mx1"})
	_ok(str(p["profile"]).contains("TMS9929A") and str(p["profile"]).contains("slot B=3 0"), "machine/the HB-75P's profile: its PAL picture chip, slot 2 at MSX slot 3")
	_ok(MsxMachine.write_profile(everything, p) and FileAccess.get_file_as_string(everything.path_join("Machines/RetroXR HB-75P/config.ini")) == p["profile"],
		"machine/the profile is written where the core looks")
	f = FileAccess.open(_scratch.path_join("two.m3u"), FileAccess.WRITE)
	f.store_string("#EXTM3U\n\ndisks/one.dsk\ndisks/two.dsk\n")
	f.close()
	_eq([MsxMachine.disk_to_insert("/r/a.dsk"), MsxMachine.disk_to_insert(_scratch.path_join("two.m3u"))], ["/r/a.dsk", _scratch.path_join("disks/one.dsk")],
		"machine/a list goes in as its first disk")
	_ok(MsxMachine.write_no_disk_list() and MsxMachine.disk_to_insert(MsxMachine.no_disk_list_path()) == MsxMachine.no_disk_path()
			and not FileAccess.file_exists(MsxMachine.no_disk_path()), "machine/an empty drive's list is a file that is there, naming a disk that is not")


# ── options/ ──────────────────────────────────────────────────────────────────

func _options() -> void:
	var dir := _scratch.path_join("all")
	var opts := func(sysid: String, planned: Dictionary, chosen := "") -> Dictionary:
		return ForcedCoreOptions.bluemsx_machine("bluemsx", sysid, planned, chosen)
	var one: Dictionary = opts.call(MSX, _plan(dir, {"slot1": "/r/a.mx1", "slot2": "/r/b.rom"}))
	_eq([one.get("bluemsx_msxtype"), one.get("bluemsx_vdp_synctype"), one.get("bluemsx_additional_cart")], ["RetroXR HB-75P", "50Hz", "/r/b.rom"],
		"options/the machine by name, 50 Hz, the second cartridge")
	_eq(opts.call(MSX, _plan(dir, {})).get("bluemsx_additional_cart"), "disabled", "options/with one cartridge the last one's option is cleared")
	for row: Array in [["colecovision", "Auto", "COL - ColecoVision"], ["sg-1000", "Auto", "SEGA - SG-1000"], ["spectravideo", "SVI - Spectravideo SVI-328", "SVI - Spectravideo SVI-318"]]:
		_eq(opts.call(row[0], {}, "RetroXR HB-75P"), {"bluemsx_msxtype": row[1], "bluemsx_vdp_synctype": "Auto", "bluemsx_additional_cart": "disabled"},
			"options/%s on the same core is not left with the MSX's machine, its 50 Hz or its cartridge" % row[0])
	_eq(ForcedCoreOptions.bluemsx_machine("fmsx", MSX, {}, ""), {}, "options/an MSX on another core is left alone")


# ── keys/ ─────────────────────────────────────────────────────────────────────

func _keys() -> void:
	_eq(SystemPorts.keyboard_port("bluemsx"), 0, "keys/typed on the port the core reads")
	var host := HostStub.new()
	add_child(host)
	var model := (load("res://Scenes/Objects/system_models/%s.tscn" % MODEL) as PackedScene).instantiate() as RetroSystemModelSonyHb75p
	host.model = model
	host.add_child(model)
	model.attach_to_host(host)
	await _wait(3)
	var codes := {}
	for b in model.key_buttons():
		codes[int(b.get_meta(model.key_meta, 0))] = b
	_ok(model.key_buttons().size() == 74 and codes.size() == 74 and not codes.has(0), "keys/74 zones, each its own code",
		"%d zones, %d codes" % [model.key_buttons().size(), codes.size()])
	var least := INF
	for row: Array in model.rows:
		var at := (row[3] as Vector3) * 0.001
		least = minf(least, at.y - model.top_at(at.z))
	# The function and cursor keys lie low in wells of their own.
	_ok(least > 0.0003, "keys/every key stands out of the case", "least %.2f mm" % (least * 1000.0))
	(codes[RK_A] as VRButton).button_pressed.emit()
	await _secs(0.25)
	_ok(host.sent.is_empty(), "keys/off, A sends nothing", str(host.sent))
	host.is_powered_on = true
	(codes[RK_A] as VRButton).button_pressed.emit()
	await _secs(0.4)
	_eq(host.sent, [[RK_A, true], [RK_A, false]], "keys/on, A goes down at the core and up again")
	var through := func(code: int) -> int:
		var out := model.core_key_code(code, true)
		model.core_key_code(code, false)
		return out
	_eq([91, 93, 96, 95, 280, 279, 308, 301, 306].map(through), [96, 91, 93, 95, 280, 279, 308, 301, 306],
		"keys/[, ] and the pound by the codes the core reads for them; SELECT, STOP, GRAPH, CAPS and CTRL by their own")
	_eq(through.call(313), MsxCoreLimits.CODE_KEY, "keys/CODE is MsxCoreLimits' to say: nothing, on the core as it ships")
	model.core_key_code(RK_A, true)
	model.on_power_off()
	_ok(not model.is_key_held(RK_A), "keys/nothing is held after a power off")
	host.queue_free()
	await _wait(2)


# ── system/ ───────────────────────────────────────────────────────────────────

func _spawn(model_id := "", at := Vector3(0, 1, 0)) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = MSX
	sys.model_id = model_id
	sys.position = at
	sys.freeze = true
	add_child(sys)
	sys.add_to_group("spawned")
	_spawned.append(sys)
	await _wait(30)
	return sys


func _unit(id: String, at: Vector3) -> RetroExpansion:
	var unit := EXPANSION_SCENE.instantiate() as RetroExpansion
	unit.expansion_id = id
	unit.position = at
	unit.freeze = true
	add_child(unit)
	unit.add_to_group("spawned")
	_spawned.append(unit)
	await _wait(25)
	return unit


func _game(file: String, sysid := MSX) -> RetroCartridge:
	var cart := CART_SCENE.instantiate() as RetroCartridge
	cart.systemid = sysid
	cart.rom_path = "/roms/%s/%s" % [sysid, file]
	cart.game_label = file
	cart.position = Vector3(_spawned.size() * 0.3, 3, 0)
	cart.freeze = true
	add_child(cart)
	cart.add_to_group("spawned")
	_spawned.append(cart)
	await _wait(10)
	return cart


func _thing(scene: PackedScene) -> Node3D:
	var pad := scene.instantiate() as Node3D
	pad.position = Vector3(0.5, 1, 0.6)
	pad.set("freeze", true)
	add_child(pad)
	pad.add_to_group("spawned")
	_spawned.append(pad)
	await _wait(20)
	return pad


func _anchor(root: Node, anchor: String) -> Node3D:
	return root.find_child(anchor, true, false) as Node3D


func _takes(zone: XRToolsSnapZone, obj: Node3D) -> bool:
	return bool(zone.snap_filter.call(obj)) if zone.snap_filter.is_valid() else obj.is_in_group(zone.snap_require)


## The keys and buttons a desktop pointer does not take, aimed at the middle of each from in front; and what it takes in
## place of a key at the edges of its cap, where that is no key (RESET). A cap cut slantwise has its neighbors' corners in its bounds.
func _unaimed(buttons: Array, model: Node3D) -> Array:
	var hand := Node3D.new()
	add_child(hand)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := model.get_world_3d().direct_space_state
	var out: Array = []
	for button: VRButton in buttons:
		var cap := (model.call("cap_of", int(button.get_meta(model.get("key_meta"), 0))) if button.has_meta(model.get("key_meta")) else null) as MeshInstance3D
		var frame: Node3D = cap if cap != null else button
		var box := cap.get_aabb() if cap != null else AABB()
		for spot: Vector2 in [Vector2(0.5, 0.5), Vector2(0.5, 0.1), Vector2(0.5, 0.9), Vector2(0.1, 0.5), Vector2(0.9, 0.5)]:
			var middle := spot == Vector2(0.5, 0.5)
			if cap == null and not middle:
				continue
			var at := frame.to_global(Vector3(box.position.x + box.size.x * spot.x, box.end.y, box.position.z + box.size.z * spot.y))
			for pitch: float in [30.0, 45.0, 60.0, 85.0]:
				var way := Vector3(0.0, sin(deg_to_rad(pitch)), cos(deg_to_rad(pitch)))
				var got := InteractionResolver.resolve_desktop(space, at + way * 0.6, at - way * 0.05, hand).action_node
				if got != button and (middle or (got is VRButton and not got.has_meta(model.get("key_meta")))):
					out.append("%s %s at %d: %s" % [button.name, spot, pitch, got.name if got != null else "nothing"])
	hand.queue_free()
	return out


func _system() -> void:
	var sys := await _spawn("pc_tower")
	var model := sys.get_model() as RetroSystemModelSonyHb75p
	_ok(model != null and sys.model_id == MODEL, "system/an MSX saved as a tower wears the HB-75P's case", str(sys.get_model()))
	if model == null:
		await _clear()
		return
	var unaimed := await _unaimed(model.key_buttons() + [sys.get_node("ResetButton"), sys.get_node("PowerButton")], model)
	_ok(unaimed.is_empty(), "system/a desktop pointer takes every key, RESET and POWER, and neither of those in a key's place", str(unaimed))
	var off := []
	for i in 2:
		var port := sys.get_node_or_null("ControllerPort%d" % (i + 1)) as XRToolsSnapZone
		var at := _anchor(model, "ControlPort%dAnchor" % (i + 1))
		if port == null or not port.enabled or port.global_position.distance_to(at.global_position) > 0.001 \
				or port.global_basis.z.normalized().dot(sys.global_basis.x) < 0.999:
			off.append([i, port])
	_ok(off.is_empty(), "system/its two joystick ports are in the right side, 1 nearer the front", str(off))
	sys.build_lead_sockets()
	var tape := sys.lead_socket("msx_tape")
	_ok(tape != null and tape.global_position.distance_to(_anchor(model, "TapeAnchor").global_position) < 0.0005
			and tape.global_basis.z.normalized().dot(-sys.global_basis.z) > 0.999, "system/TAPE is on the back, a plug going straight in")
	var av := sys.find_children("*", "MultiAvPort", true, false).filter(func(n: Node) -> bool: return str(n.get("connector")) == "msx_av_plug")
	var scart := sys.get_node_or_null("ScartOut") as MultiAvPort
	_ok(av.size() == 1 and (av[0] as Node3D).global_position.distance_to(_anchor(model, "AvAnchor").global_position) < 0.004, "system/VIDEO AUDIO is on its anchor", str(av))
	_ok(scart != null and scart.connector == "scart_plug" and scart.global_position.distance_to(_anchor(model, "RgbAnchor").global_position) < 0.005,
		"system/RGB is a SCART socket on its own", str(scart))

	var one := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	var two := sys.get("_slot2") as XRToolsSnapZone
	_ok(two != null and model.has_slot2(), "system/it has a second slot")
	if two == null:
		await _clear()
		return
	var a := await _game("A.rom")
	var b := await _game("B.mx2")
	var other := await _game("C.col", "colecovision")
	var disk := await _game("D.dsk")
	var cassette := await _game("E.cas")
	_eq([sys.accepts_media(a), sys.accepts_media(disk), sys.accepts_media(cassette), _takes(two, a), _takes(two, disk), _takes(two, cassette), _takes(two, other)],
		[true, false, false, true, false, false, false], "system/both slots take an MSX cartridge, neither a disk, a cassette or another machine's")
	var lid := model.find_child("SlotLidPivot", true, false) as Node3D
	_ok(absf(lid.rotation_degrees.x) < 0.1, "system/empty, slot 1's lid is shut")
	one.pick_up_object(a)
	two.pick_up_object(b)
	await _secs(0.6)
	_ok(absf(lid.rotation_degrees.x + 90.0) < 0.5, "system/a cartridge in slot 1, it stands open 90 degrees", str(lid.rotation_degrees))
	var facts := sys.expansion_launch().msx_facts()
	_eq([facts.get("slot1"), facts.get("slot2"), facts.get("drive", false)], [a.rom_path, b.rom_path, false], "system/the plan is given both")
	_ok(a.global_basis.y.normalized().dot(Vector3.UP) > 0.999 and b.global_basis.y.normalized().dot(-sys.global_basis.z) > 0.999
			and b.global_basis.z.normalized().dot(Vector3.UP) > 0.999, "system/slot 1's stands up out of the top, slot 2's lies out of the back, its label up", "%s %s" % [a.global_position, b.global_position])
	# Either slot's program may be what runs: taking one out stops the machine.
	sys.is_powered_on = true
	two.drop_object()
	await _secs(0.3)
	_ok(not sys.is_powered_on, "system/a cartridge pulled out of slot 2 stops the machine")
	one.drop_object()
	await _secs(0.6)
	_ok(absf(lid.rotation_degrees.x) < 0.5, "system/out again, the lid shuts")
	var power := sys.find_child("PowerButton", true, false) as Node3D
	_ok(power != null and power.global_position.distance_to(model.to_global(RetroSystemModelSonyHb75p.POWER_AT * 0.001)) < 0.012, "system/POWER is the key at the left", str(power))
	model.on_power_on()
	var button := model.get("_power_button") as VRButton
	await _wait(5)
	_ok(button != null and button.get("_latched_pressed"), "system/it stays in while the machine is on")
	model.on_power_off()
	_ok(button != null and not button.get("_latched_pressed"), "system/and comes out as it goes off")
	sys.set_msx_generation(9)
	_eq(sys.msx_generation, MsxMachine.GEN_MSX2, "system/the player's say on MSX or MSX2 is kept in range")
	await _clear()


# ── units/ ────────────────────────────────────────────────────────────────────

func _body_box(kind: String) -> AABB:
	var body := UnitBody.instantiate(kind)
	var box := AABB()
	var first := true
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		var at := m.transform
		var up := m.get_parent()
		while up != body:
			at = (up as Node3D).transform * at
			up = up.get_parent()
		at = (body as Node3D).transform * at
		box = at * m.get_aabb() if first else box.merge(at * m.get_aabb())
		first = false
	body.free()
	return box


## The far end of `unit`'s own cable into `zone`.
func _join(unit: RetroExpansion, zone: XRToolsSnapZone) -> void:
	zone.pick_up_object((unit.get("_lead") as UnitLead).plug_at(0))
	await _secs(0.4)


## The drive's own socket, for the interface's cord.
func _drive_socket(drive: RetroExpansion) -> UnitLeadPort:
	for port in drive.find_children("*", "UnitLeadPort", true, false):
		return port as UnitLeadPort
	return null


func _units() -> void:
	_eq(Array(ExpansionCatalog.ids_for_host(MSX)), ["sony_hbd50_interface", "sony_hbd50", "sony_sdc500"], "units/its three")
	for id: String in ["sony_hbd50_interface", "sony_hbd50", "sony_sdc500"]:
		var row: Vector3 = ExpansionCatalog.field_of(id, "size")
		var box := _body_box(str(ExpansionCatalog.field_of(id, "body")))
		# The recorder's lead's plugs stand out of its back.
		var slack := 0.015 if id == "sony_sdc500" else 0.006
		_ok((box.size - row).abs()[(box.size - row).abs().max_axis_index()] < slack and box.get_center().length() < slack * 0.6,
			"units/%s: its body is the row's size, round its middle" % id, "%s for %s, middle %s" % [box.size, row, box.get_center()])
	var sys := await _spawn()
	sys.build_lead_sockets()
	var one := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	var two := sys.get("_slot2") as XRToolsSnapZone
	var interface := await _unit("sony_hbd50_interface", Vector3(0.5, 1, -0.3))
	var drive := await _unit("sony_hbd50", Vector3(0.45, 1, -0.5))
	_ok(_takes(two, interface) and not _takes(one, interface) and not _takes(two, drive), "units/the interface goes in slot 2 alone, the drive in neither")
	await _join(interface, _drive_socket(drive))
	_ok(interface.get_host() == null and drive.get_host() == null, "units/the drive on the interface on nothing is nobody's")
	two.pick_up_object(interface)
	await _secs(0.5)
	_ok(interface.get_host() == sys and drive.get_host() == sys, "units/the interface in slot 2 brings the drive with it", str(sys.expansion_ids()))
	var facts := func() -> Dictionary: return sys.expansion_launch().msx_facts()
	_eq([facts.call().get("drive"), facts.call().get("disk")], [true, ""], "units/the machine has a drive, empty")
	var cords := get_tree().root.find_children("*", "CaptiveMainsCord", true, false)
	_ok(cords.size() == 2 and [sys, drive].all(func(host: Node) -> bool: return cords.any(
			func(c: CaptiveMainsCord) -> bool: return host.is_ancestor_of(c.exit) and c.exit.name == &"PowerCordExit")),
		"units/the computer and the drive each have a mains cord of their own", str(cords))
	var bay := drive.get_node("MediaBay") as XRToolsSnapZone
	var disk := await _game("A.dsk")
	var second := await _game("B.dsk")
	_ok(_takes(bay, disk) and not _takes(bay, await _game("C.rom")) and not _takes(bay, await _game("D.cas")), "units/it takes a disk, not a cartridge or a cassette")
	bay.pick_up_object(disk)
	await _secs(1.0)
	_eq(facts.call().get("disk"), disk.rom_path, "units/a disk in it is the machine's")

	# While it runs: the core's own drive, by the calls it answers (SystemTray._msx_disk_op).
	var tray := sys.disc_tray()
	var calls: Array = []
	tray.disk_call_sink = func(method: String, args: Array) -> void: calls.append([method] + args)
	sys.core_name = MsxMachine.CORE
	sys.is_powered_on = true
	tray.has_disk_control = true
	sys.expansion_launch().msx_disks_live = true
	drive.call("_on_open_pressed")
	await _secs(1.0)
	var attach := func() -> Array: return calls.filter(func(c: Array) -> bool: return c[0] == "AttachUnitImage")
	_eq(attach.call(), [["AttachUnitImage", "msx_drive", MsxMachine.no_disk_path()]] if RetroSystem.can_attach_unit_images() else [],
		"units/a disk taken out while it runs: the core is given the one that is not there")
	calls.clear()
	disk.queue_free()          # taken away from the slot's mouth
	await _wait(5)
	bay.pick_up_object(second)
	await _secs(1.0)
	_eq(attach.call(), [["AttachUnitImage", "msx_drive", second.rom_path]] if RetroSystem.can_attach_unit_images() else [], "units/another put in: that one")
	calls.clear()
	sys.expansion_launch().msx_disks_live = false
	drive.call("_on_open_pressed")
	await _secs(1.0)
	_ok(attach.call().is_empty(), "units/a run that began with no drive is not told of disks", str(calls))
	two.drop_object()
	await _secs(0.4)
	_ok(not sys.is_powered_on and interface.get_host() == null and drive.get_host() == null, "units/the interface pulled out stops the machine and takes the drive along")

	var recorder := await _unit("sony_sdc500", Vector3(0.7, 1, 0.6))
	await _join(recorder, sys.lead_socket("msx_tape"))
	_ok(recorder.get_host() == sys, "units/the recorder's lead in TAPE makes it the machine's")
	var tape := await _game("T.cas")
	var well := recorder.get_node("MediaBay") as XRToolsSnapZone
	_ok(_takes(well, tape) and not _takes(well, second), "units/it takes a cassette, not a disk")
	well.pick_up_object(tape)
	await _secs(1.0)
	_eq(facts.call().get("tape"), tape.rom_path if not str(facts.call().get("tape")).is_empty() else "shut the lid first", "units/a cassette in it is the machine's")
	await _clear()


# ── ports/ ────────────────────────────────────────────────────────────────────

func _ports() -> void:
	var sys := await _spawn()
	var stick := await _thing(JOYSTICK_SCENE) as SonyJs55
	_ok(Connectors.of(stick) == "de9_controller", "ports/the JS-55 has the MSX's plug")
	sys.restore_controller_plug(1, stick.get_plug())
	await _secs(0.4)
	_ok(sys.get("_ports").controllers[1] == stick, "ports/it plugs into port 2")
	var every := (1 << 16) - 1
	stick._send_joypad(every, 9000, 0, 0, 0)
	var pad: Dictionary = stick.last_sent.get("pad", stick.last_sent)
	var want := SonyJs55.DPAD | (1 << ControllerBindings.JOYPAD_A) | (1 << ControllerBindings.JOYPAD_B)
	_eq(int(pad.get("btn", -1)), want, "ports/every button pressed at once, it sends the stick and two triggers: never SELECT")
	stick._send_joypad(1 << ControllerBindings.JOYPAD_Y, 0, 0, 0, 0)
	_eq(int(stick.last_sent.get("pad", stick.last_sent).get("btn", -1)), 1 << ControllerBindings.JOYPAD_B, "ports/Y is trigger 2 again")
	_eq(int(sys.filter_port_input(0, {"btn": every, "alx": 0, "aly": 0, "arx": 0, "ary": 0})["btn"]) & SELECT_BIT, 0, "ports/no other pad's SELECT reaches an MSX's core either")
	var mesh_names := ["Stick", "FireLeft", "FireRight", "TriggerKey"].filter(func(n: String) -> bool: return stick.find_child(n, true, false) == null)
	_ok(mesh_names.is_empty(), "ports/its stick and its three keys are there to move", str(mesh_names))

	var mouse := await _thing(MOUSE_SCENE) as MsxMouse
	_ok(mouse is RetroMouse and Connectors.of(mouse) == "de9_controller" and mouse.find_child("LeftButton", true, false) != null
			and mouse.find_child("RightButton", true, false) != null, "ports/the MOS-1: a two-button mouse for the MSX's port")
	var hull := (mouse.find_child("Body", true, false) as MeshInstance3D).get_aabb()
	_ok((hull.size * 1000.0 - Vector3(64.0, 34.8, 98.2)).abs().length() < 2.0, "ports/at its size", str(hull.size * 1000.0))
	sys.restore_controller_plug(0, mouse.get("_cable_plug"))
	await _secs(0.4)
	_ok(sys.get("_ports").controllers[0] == mouse and int(mouse.call("_report_port")) == 0, "ports/in port 1 it reports there")
	_eq(sys.msx_mouse_unread_port(), -1, "ports/off, nothing is said")
	sys.is_powered_on = true
	_eq(sys.msx_mouse_unread_port(), 0, "ports/on a core that lists no mouse, port 1's is not read, and the player is told")
	sys.get("_ports").controller_info = [{"port": 0, "controllers": [{"id": 1}, {"id": 2}]}]
	_eq([sys.msx_mouse_unread_port(), MsxCoreLimits.mouse_device(sys.get("_ports").controller_info, 0)], [-1, 2],
		"ports/a core that lists one is given it, with nothing changed here")
	sys.is_powered_on = false
	await _clear()


# ── monitor/ ──────────────────────────────────────────────────────────────────

func _lead(scene: PackedScene) -> Node3D:
	var lead := scene.instantiate() as Node3D
	lead.position = Vector3(0.4, 1.4, -0.4)
	add_child(lead)
	_spawned.append(lead)
	await _wait(10)
	return lead


## A plug home: its middle on the zone's and its way in against the zone's way out.
func _seated(plug: Node3D, zone: Node3D) -> bool:
	return plug.global_position.distance_to(zone.global_position) < 0.0005 \
		and plug.global_basis.z.normalized().dot(zone.global_basis.z.normalized()) < -0.999


func _monitor() -> void:
	var sys := await _spawn()
	var tv := TV_SCENE.instantiate() as RetroTV
	tv.tv_model = "sony_kx14cp1"
	tv.freeze = true
	tv.position = Vector3(0.9, 1, 0)
	add_child(tv)
	tv.add_to_group("spawned")
	_spawned.append(tv)
	await _wait(30)
	var shell := tv.shell() as SonyKx14cp1Shell
	_ok(shell != null, "monitor/its own cabinet")
	if shell == null:
		await _clear()
		return
	var sources := Array(tv.available_sources())
	sources.sort()
	_eq([sources, tv.current_source], [[RetroTV.Source.COMPOSITE_1, RetroTV.Source.SCART], RetroTV.Source.SCART], "monitor/RGB on SCART and composite are its two inputs, RGB the first")
	var video := tv.get_node("CompositePort") as RcaPort
	var audio := tv.get_node("AudioLIn") as RcaPort
	var scart := tv.get_node("ScartIn") as RcaPort
	_ok([video, audio, scart].all(func(p: Node3D) -> bool: return p.global_basis.z.normalized().dot(tv.global_basis.x) > 0.999)
			and not (tv.get_node("AudioRIn") as RcaPort).visible, "monitor/they are in the right side, one sound phono")
	_ok(not tv.is_monitor() and shell.get_node_or_null("PowerCordExit") != null, "monitor/its mains cord is its own")

	var rgb := await _lead(SCART_CABLE)
	var a := rgb.get_node("PlugA0") as RcaPlug
	var b := rgb.get_node("PlugB0") as RcaPlug
	var out := sys.get_node("ScartOut") as MultiAvPort
	_ok(a.is_in_group(out.snap_require) and b.is_in_group(scart.snap_require), "monitor/the SCART cable fits the computer's RGB and the monitor")
	out.pick_up_object(a)
	scart.pick_up_object(b)
	await _wait(30)
	_ok(_seated(a, out) and _seated(b, scart), "monitor/both ends seat flush")
	var feed: AvSource.Feed = AvSource.resolve(sys, true)
	_ok(feed.primary_sink() == tv and sys.sends_video_to(tv), "monitor/RGB: the picture reaches it")
	_ok((sys.audio_route() as Dictionary).get("tv") == tv, "monitor/RGB: and the sound, in the same plug", str(sys.audio_route()))
	await _wait(5)
	_eq(shell.lit_lamp(), "LampAnalog" if tv.is_on() else "", "monitor/the ANALOG lamp is lit on SCART")
	out.drop_object()
	scart.drop_object()
	rgb.queue_free()
	await _wait(20)

	var av := await _lead(AV_CABLE)
	var av_out: MultiAvPort = null
	for p: Node in sys.find_children("*", "MultiAvPort", true, false):
		if str(p.get("connector")) == "msx_av_plug":
			av_out = p
	av_out.pick_up_object(av.get_node("PlugA0") as Node3D)
	video.pick_up_object(av.get_node("PlugB0") as Node3D)
	audio.pick_up_object(av.get_node("PlugB1") as Node3D)
	await _wait(30)
	_ok(_seated(av.get_node("PlugA0"), av_out) and _seated(av.get_node("PlugB0"), video), "monitor/the A/V cable's DIN and phono seat flush")
	(shell.keys["VideoButton"] as VRButton).button_pressed.emit()
	await _wait(10)
	_eq(tv.current_source, RetroTV.Source.COMPOSITE_1, "monitor/VIDEO picks composite")
	_eq(shell.lit_lamp(), "LampVideo" if tv.is_on() else "", "monitor/and its lamp")
	_ok(sys.sends_video_to(tv) and (sys.audio_route() as Dictionary).get("tv") == tv, "monitor/composite: picture and sound reach it")
	(shell.keys["RgbButton"] as VRButton).button_pressed.emit()
	await _wait(5)
	_eq(tv.current_source, RetroTV.Source.SCART, "monitor/RGB/RVB goes back to SCART")
	var was := tv.is_switched_on()
	shell.power_button.button_pressed.emit()
	await _wait(3)
	_ok(tv.is_switched_on() != was and shell.lit_lamp() == ("" if was else shell.lit_lamp()), "monitor/POWER switches it")
	shell.power_button.button_pressed.emit()
	var volume := shell.knobs.get("VolumeKnob") as VRKnob
	volume.value = 0.7
	volume.value_changed.emit(0.7)
	_ok(absf(tv.audio().volume() - 0.7) < 0.03 and shell.knobs.size() == 7 and shell.sliders.size() == 3, "monitor/seven knobs, VOLUME the set's; three slides",
		"%.2f %d %d" % [tv.audio().volume(), shell.knobs.size(), shell.sliders.size()])
	await _clear()


# ── save/ ─────────────────────────────────────────────────────────────────────

func _saved_room() -> void:
	# What a load spawns falls: a floor under it, or a cable's two ends part on the way down.
	var ground := StaticBody3D.new()
	var slab := CollisionShape3D.new()
	slab.shape = BoxShape3D.new()
	(slab.shape as BoxShape3D).size = Vector3(20.0, 0.2, 20.0)
	ground.add_child(slab)
	ground.position = Vector3(0.0, 0.8, 0.0)
	add_child(ground)
	var sys := await _spawn()
	sys.build_lead_sockets()
	sys.set_msx_generation(MsxMachine.GEN_MSX1)
	var interface := await _unit("sony_hbd50_interface", Vector3(0.5, 1, -0.3))
	var drive := await _unit("sony_hbd50", Vector3(0.45, 1, -0.5))
	var recorder := await _unit("sony_sdc500", Vector3(0.5, 1, 0.6))
	await _join(interface, _drive_socket(drive))
	(sys.get("_slot2") as XRToolsSnapZone).pick_up_object(interface)
	await _secs(0.4)
	await _join(recorder, sys.lead_socket("msx_tape"))
	(sys.get_node("CartridgeSlot") as XRToolsSnapZone).pick_up_object(await _game("A.rom"))
	(drive.get_node("MediaBay") as XRToolsSnapZone).pick_up_object(await _game("B.dsk"))
	await _secs(1.0)
	var mouse := await _thing(MOUSE_SCENE)
	var stick := await _thing(JOYSTICK_SCENE) as SonyJs55
	sys.restore_controller_plug(0, mouse.get("_cable_plug"))
	sys.restore_controller_plug(1, stick.get_plug())
	await _secs(0.4)
	_ok(sys.get_expansions().size() == 3 and sys.get("_ports").controllers[0] == mouse, "save/a room with all of it", str(sys.expansion_ids()))
	var sp := ScenePersistence.new(ROOM)
	sp.save_slot(self, "a")
	ScenePersistence.flush_pending_writes()
	await _wait(10)
	await _clear()
	sp.load_slot_async(self, "a")
	var back: RetroSystem = null
	for i in 60:
		await _secs(0.25)
		var found := get_tree().get_nodes_in_group("spawned").filter(func(n: Node) -> bool: return n is RetroSystem and (n as RetroSystem).systemid == MSX)
		if not found.is_empty():
			back = found[0]
			if back.get_expansions().size() == 3:
				break
	await _secs(1.0)
	for n in get_tree().get_nodes_in_group("spawned"):
		_spawned.append(n)
	_ok(back != null and back.get_model() is RetroSystemModelSonyHb75p and back.msx_generation == MsxMachine.GEN_MSX1, "save/the HB-75P comes back, an MSX as it was told")
	if back != null:
		var facts := back.expansion_launch().msx_facts()
		_eq([facts.get("slot1"), facts.get("drive"), facts.get("disk")], ["/roms/msx/A.rom", true, "/roms/msx/B.dsk"], "save/its cartridge, the drive on its interface and the disk in it")
		var ids := Array(back.expansion_ids())
		ids.sort()
		_eq(ids, ["sony_hbd50", "sony_hbd50_interface", "sony_sdc500"], "save/the recorder too")
		_ok(back.get_slot2_unit() != null and back.get("_ports").controllers[0] is MsxMouse and back.get("_ports").controllers[1] is SonyJs55,
			"save/the interface in slot 2, the mouse in port 1, the joystick in port 2")
	await _clear()
	ground.queue_free()
	_wipe(ProjectSettings.globalize_path("user://scenes/%s" % ROOM))


func _clear() -> void:
	for n: Variant in _spawned:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_spawned.clear()
	await _wait(8)
