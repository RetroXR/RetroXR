## Sinclair's two computers in primitives (zx81_primitive, zxspectrum_primitive) and their
## units: the 16K RAM pack, the Interface 2 with its joystick ports and cartridges, and the
## cassette recorders.
##
##     "$godot" --headless --path RetroXR res://Tests/sinclair_tests.tscn
##
## registry/  each is its platform's only shipped model (no PC tower) and yields to a mod's;
##            its supply, its core, its media's kinds, no keyboard on its card.
## keys/      forty key zones each, its own RETROK codes on keymap.json's places; a press
##            reaches the core only while it is on.
## system/    no medium in the computer itself; the EAR socket, the unit's edge, the video
##            phono, the badge that is POWER, no joystick port on either.
## units/     each unit's body is its row's size; the Interface 2 brings two ports, announced
##            as Fuse's Sinclair joysticks, and takes them away; its door; what each boots.
## cartridge/ a .rom becomes a snapshot with the ROM in it; a wrong size does not.
##
## Exits 0 when everything passes, 1 otherwise.
extends "res://Tests/test_suite.gd"

const PAD_SCENE := preload("res://Scenes/Objects/controllers/retro_controller.tscn")
const ROOM := "__sinclair_tests"
const EXPECTED_CASES := 77
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const EXPANSION_SCENE := preload("res://Scenes/Objects/expansion.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const ZX81 := "zx81"
const SPECTRUM := "zxspectrum"
const MODELS := {ZX81: "zx81_primitive", SPECTRUM: "zxspectrum_primitive"}
const META := {ZX81: &"zx81_key", SPECTRUM: &"zxspectrum_key"}
const EDGES := {ZX81: "zx81_edge", SPECTRUM: "zx_edge"}
const RK_A := 97
## Of the models' exports/keymap.json (m): the first key, a middle one, the last.
const PLACES := {
	ZX81: {49: Vector3(-0.0665, 0.021823, 0.031668), 103: Vector3(-0.0005, 0.019655, 0.058179), 32: Vector3(0.0623, 0.018562, 0.071535)},
	SPECTRUM: {49: Vector3(-0.0977, 0.029327, -0.0084), 103: Vector3(-0.003349, 0.028599, 0.031229), 32: Vector3(0.09117, 0.028235, 0.051044)},
}


class HostStub extends Node3D:
	var is_powered_on := false
	var sent: Array = []

	func _core_key(code: int, down: bool, _character: int = 0) -> void:
		sent.append([code, down])


var _spawned: Array = []


func _ready() -> void:
	suite_tag = "sinclair"
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[sinclair] FAIL  timed out")
		get_tree().quit(1))
	_registry()
	for sysid: String in MODELS:
		await _keys(sysid)
		await _system(sysid)
	await _units()
	await _interface_2()
	_cartridge()
	await _saved_room()
	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _ids(rows: Array) -> Array:
	return rows.map(func(r: Dictionary) -> String: return str(r.get("id", "")))


# ── registry/ ─────────────────────────────────────────────────────────────────

func _registry() -> void:
	for sysid: String in MODELS:
		var id := str(MODELS[sysid])
		_eq(_ids(SystemModelRegistry.rows_for(sysid)), [id], "registry/%s: its own model, and no tower" % sysid)
		_eq(SystemModelRegistry.current_id("pc_tower", sysid), id, "registry/%s: a saved tower is now it" % sysid)
		var owner := "t.%s" % sysid
		SystemModelRegistry.register_mod_row(owner + ":m", {"platform": sysid, "label": "M",
			"script": "res://Scripts/Objects/system_models/%s_model.gd" % sysid}, owner)
		_eq(_ids(SystemModelRegistry.rows_for(sysid)), [owner + ":m"], "registry/%s: a mod's own replaces it" % sysid)
		SystemModelRegistry.drop_mod(owner)
		var power := PowerProfiles.for_machine(id, sysid)
		var brick: Dictionary = PowerBrickCatalog.row(str(power.get("brick", "")))
		_ok(str(power.get("inlet", "")) == "dc" and (brick.get("fits", []) as Array).has(id) and brick.get("dc_plug") == power.get("plug"),
			"registry/%s: a 9V DC jack its own supply's plug fits" % sysid, str(power))
		var card: Array = SpawnCatalog.items_for(sysid).map(func(i: Dictionary) -> String: return str(i.get("spawn", "")))
		_ok(not card.has("retro_keyboard") and not card.has("vga_cable") and card.has("composite_cable"),
			"registry/%s: its card has a composite lead, no keyboard, none of the tower's leads" % sysid, str(card))
	_ok(PowerProfiles.for_machine("zx81_primitive", ZX81).get("plug") != PowerProfiles.for_machine("zxspectrum_primitive", SPECTRUM).get("plug"),
		"registry/neither supply's plug fits the other machine")
	_eq([CoreRecommendations.core_for(ZX81), CoreRecommendations.core_for(SPECTRUM)], ["81", "fuse"], "registry/their cores")
	_ok(MediaForm.kind_for(SPECTRUM, "a.rom") == MediaForm.KIND_CART and MediaForm.kind_for(SPECTRUM, "a.tap") == MediaForm.KIND_TAPE
			and MediaForm.kind_for(SPECTRUM, "a.bin") == MediaForm.KIND_TAPE and MediaForm.kind_for(ZX81, "a.p") == MediaForm.KIND_TAPE
			and MediaForm.kind_for(ZX81, "") == MediaForm.KIND_TAPE,
		"registry/a .rom is a cartridge, every other game a cassette")
	var stray: Array = []
	for sysid: String in MODELS:
		for ext: String in CoreInfoDatabase.extensions_for_systemid(sysid):
			if ext != "m3u" and MediaForm.row_kind(sysid, ext).is_empty():
				stray.append("%s .%s" % [sysid, ext])
	_ok(stray.is_empty(), "registry/every format their cores open is a kind there is a slot for", str(stray))
	_ok(CoreInfoDatabase.extensions_for_systemid(SPECTRUM).has("rom") and not CoreInfoDatabase.extensions_for_systemid(ZX81).has("rom"),
		"registry/the Spectrum's library lists cartridges")
	_ok(MediaDimensions.cart_size(SPECTRUM, "a.rom").is_equal_approx(Vector3(0.0508, 0.0284, 0.0144))
			and MediaDimensions.cart_size(SPECTRUM, "a.tap") == MediaForm.TAPE_SIZE and MediaDimensions.cart_size(ZX81) == MediaForm.TAPE_SIZE,
		"registry/a cartridge and a cassette at their own sizes")


# ── keys/ ─────────────────────────────────────────────────────────────────────

func _keys(sysid: String) -> void:
	_eq(SystemPorts.keyboard_port(str({ZX81: "81", SPECTRUM: "fuse"}[sysid])), int({ZX81: 1, SPECTRUM: 2}[sysid]), "keys/%s: typed on the port its core reads" % sysid)
	_eq([SystemPorts.keyboard_port("vice_x64"), SystemPorts.keyboard_port("puae")], [0, 0], "keys/%s: the other cores read the first" % sysid)
	var host := HostStub.new()
	add_child(host)
	var model := (load("res://Scenes/Objects/system_models/%s.tscn" % MODELS[sysid]) as PackedScene).instantiate() as RetroSystemModelSinclair
	host.add_child(model)
	model.attach_to_host(host)
	await _wait(3)
	var codes := {}
	for b in model.key_buttons():
		codes[int(b.get_meta(META[sysid], 0))] = b
	_ok(model.key_buttons().size() == 40 and codes.size() == 40 and not codes.has(0), "keys/%s: forty zones, each its own code" % sysid,
		"%d zones, %d codes" % [model.key_buttons().size(), codes.size()])
	var off := 0.0
	for code: int in PLACES[sysid]:
		off = maxf(off, (model.cap_rest(code) - model.cap_basis().y * model.cap_lift * 0.001).distance_to(PLACES[sysid][code]))
	_ok(off < 0.0001, "keys/%s: on keymap.json's places" % sysid, "%.2f mm off" % (off * 1000.0))
	var least := INF
	for code: int in codes:
		var rest := model.cap_rest(code)
		least = minf(least, rest.y - model.top_at(rest.z))
	_ok(least > 0.0001, "keys/%s: every key stands on the deck, not in it" % sysid, "least %.2f mm" % (least * 1000.0))
	(codes[RK_A] as VRButton).button_pressed.emit()
	await _secs(0.25)
	_ok(host.sent.is_empty(), "keys/%s: off, A sends nothing" % sysid, str(host.sent))
	host.is_powered_on = true
	(codes[RK_A] as VRButton).button_pressed.emit()
	await _secs(0.4)
	_eq(host.sent, [[RK_A, true], [RK_A, false]], "keys/%s: on, A goes down at the core and up again" % sysid)
	host.queue_free()
	await _wait(2)


# ── system/ ───────────────────────────────────────────────────────────────────

func _spawn(sysid: String, model_id := "") -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = sysid
	sys.model_id = model_id
	sys.position = Vector3(0, 1, 0)
	sys.freeze = true
	add_child(sys)
	_spawned.append(sys)
	await _wait(30)
	return sys


func _unit(id: String) -> RetroExpansion:
	var unit := EXPANSION_SCENE.instantiate() as RetroExpansion
	unit.expansion_id = id
	unit.position = Vector3(1.0 + _spawned.size(), 1, 0)
	unit.freeze = true
	add_child(unit)
	_spawned.append(unit)
	await _wait(20)
	return unit


func _game(sysid: String, rom: String) -> RetroCartridge:
	var cart := CART_SCENE.instantiate() as RetroCartridge
	cart.systemid = sysid
	cart.rom_path = rom
	cart.game_label = "Game"
	cart.position = Vector3(_spawned.size() * 0.3, 3, 0)
	cart.freeze = true
	add_child(cart)
	_spawned.append(cart)
	await _wait(10)
	return cart


func _ports_on(sys: RetroSystem) -> int:
	var n := 0
	for i in 4:
		var zone := sys.get_node_or_null("ControllerPort%d" % (i + 1)) as XRToolsSnapZone
		if zone != null and zone.enabled:
			n += 1
	return n


func _system(sysid: String) -> void:
	var sys := await _spawn(sysid, "pc_tower")
	var model := sys.get_model() as RetroSystemModelSinclair
	_ok(model != null and sys.model_id == MODELS[sysid], "system/%s: one saved as a tower wears it" % sysid, str(sys.get_model()))
	if model == null:
		await _clear()
		return
	_ok(not sys.accepts_media(await _game(sysid, "/roms/%s/Game.tap" % sysid)), "system/%s: the computer itself takes no tape" % sysid)
	sys.build_lead_sockets()
	var ear := sys.lead_socket("zx_ear")
	var anchor := model.get_node("EarAnchor") as Node3D
	var out := sys.global_basis * model.jacks_out
	_ok(ear != null and ear.global_position.distance_to(anchor.global_position) < 0.0005 and ear.global_basis.z.dot(out) > 0.999,
		"system/%s: the recorder's socket on EAR, its plug going straight in" % sysid, str(ear))
	_eq(_ports_on(sys), 0, "system/%s: no joystick port of its own" % sysid)
	var phonos := sys.find_children("*", "RcaPort", true, false)
	_ok(phonos.size() == 1 and (phonos[0] as Node3D).global_position.distance_to((model.get_node("TVAnchor") as Node3D).global_position) < 0.001,
		"system/%s: one phono, TV" % sysid, str(phonos.size()))
	var route := sys.audio_route()
	_ok(route.get("tv") == null, "system/%s: no sound goes to the television" % sysid, str(route))
	var badge := model.find_child("PowerBadge", true, false) as MeshInstance3D
	var power := sys.find_child("PowerButton", true, false) as Node3D
	_ok(badge != null and power != null and power.global_position.distance_to(badge.global_position) < 0.02,
		"system/%s: its name badge is POWER" % sysid, "%s %s" % [badge, power])
	await _clear()


# ── units/ ────────────────────────────────────────────────────────────────────

func _body_size(kind: String) -> Vector3:
	var body := UnitBody.instantiate(kind)
	var box := AABB()
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		var at := m.transform
		var up := m.get_parent()
		while up != body:
			at = (up as Node3D).transform * at
			up = up.get_parent()
		box = box.merge(at * m.get_aabb())
	body.free()
	return box.size


func _edge_zone(sys: RetroSystem, unit: RetroExpansion) -> XRToolsSnapZone:
	var zone := sys.get_node_or_null(SystemExpansions.unit_socket_name(ExpansionCatalog.socket_of(unit.expansion_id))) as XRToolsSnapZone
	return zone if zone != null and zone.enabled and bool(zone.snap_filter.call(unit)) else null


func _units() -> void:
	_eq(Array(ExpansionCatalog.ids_for_host(ZX81)), ["zx81_ram_pack", "zx81_recorder"], "units/the ZX81's: its RAM and a recorder")
	_eq(Array(ExpansionCatalog.ids_for_host(SPECTRUM)), ["zx_interface2", "zxspectrum_recorder"], "units/the Spectrum's: the Interface 2 and a recorder")
	for id: String in ["zx81_ram_pack", "zx_interface2", "zx81_recorder"]:
		var row: Vector3 = ExpansionCatalog.field_of(id, "size")
		var size := _body_size(str(ExpansionCatalog.field_of(id, "body")))
		_ok(size.distance_to(row) < 0.004, "units/%s: its body is the row's size" % id, "%s for %s" % [size, row])
	_eq(ExpansionCatalog.boot_for(ZX81, ["zx81_ram_pack", "zx81_recorder"]).get("roms"), ["expansion_media:zx81_recorder"],
		"units/a ZX81 with its RAM on boots the recorder's tape")
	_eq(ExpansionCatalog.boot_for(SPECTRUM, ["zxspectrum_recorder"]).get("roms"), ["expansion_media:zxspectrum_recorder"], "units/a Spectrum boots its tape")
	_eq(ExpansionCatalog.boot_for(SPECTRUM, ["zxspectrum_recorder", "zx_interface2"]).get("roms"),
		["expansion_media:zx_interface2", "expansion_media:zxspectrum_recorder"], "units/a cartridge comes before a tape")
	_ok(ExpansionCatalog.field_of("zxspectrum_recorder", "swap_live") == true and ExpansionCatalog.field_of("zx81_recorder", "swap_live") == false,
		"units/a tape changed live reaches Fuse; 81 reads one at power-on")
	var sys := await _spawn(ZX81)
	var pack := await _unit("zx81_ram_pack")
	var zone := _edge_zone(sys, pack)
	_ok(zone != null, "units/the RAM pack's socket is on the ZX81")
	if zone != null:
		zone.pick_up_object(pack)
		await _secs(0.4)
		var plug := pack.find_child("PlugAnchor", true, false) as Node3D
		var edge := sys.get_model().get_node("ExpansionAnchor") as Node3D
		_ok(sys.get_expansions().has(pack) and plug.global_position.distance_to(edge.global_position) < 0.001,
			"units/on, its connector is on the board's edge", "%s %s" % [plug.global_position, edge.global_position])
		_ok(_ports_on(sys) == 0, "units/and brings no ports")
	var recorder := await _unit("zx81_recorder")
	var bay := recorder.get_node("MediaBay") as XRToolsSnapZone
	_ok(bool(bay.snap_filter.call(await _game(ZX81, "/roms/zx81/Game.p"))) and not bool(bay.snap_filter.call(await _game(SPECTRUM, "/roms/zxspectrum/Game.tap"))),
		"units/the ZX81's recorder takes its tapes, not a Spectrum's")
	await _clear()


func _interface_2() -> void:
	var sys := await _spawn(SPECTRUM)
	var unit := await _unit("zx_interface2")
	var zone := _edge_zone(sys, unit)
	_ok(zone != null, "if2/its socket is on the Spectrum")
	if zone == null:
		await _clear()
		return
	zone.pick_up_object(unit)
	await _secs(0.4)
	var plug := unit.find_child("PlugAnchor", true, false) as Node3D
	var edge := sys.get_model().get_node("ExpansionAnchor") as Node3D
	_ok(plug.global_position.distance_to(edge.global_position) < 0.001, "if2/on, its connector is on the board's edge",
		"%s %s" % [plug.global_position, edge.global_position])
	_eq(_ports_on(sys), 2, "if2/the Spectrum has two joystick ports")
	var off := 0.0
	var upright := true
	for i in 2:
		var port := sys.get_node("ControllerPort%d" % (i + 1)) as Node3D
		off = maxf(off, port.global_position.distance_to((unit.find_child("Port%dAnchor" % (i + 1), true, false) as Node3D).global_position))
		upright = upright and port.global_basis.z.dot(Vector3.UP) > 0.999
	_ok(off < 0.001 and upright, "if2/on its top, a plug going straight down in", "%.2f mm off" % (off * 1000.0))
	_eq(sys.controller_connector(), "de9_controller", "if2/they are Atari's port")
	# What Fuse lists for a port (its libretro.c), its RetroPad first.
	var ports: Object = sys.get("_ports")
	ports.set("controller_info", [
		{"port": 0, "controllers": [{"name": "RetroPad", "id": 1}, {"name": "Sinclair 1 Joystick", "id": 769}, {"name": "Sinclair 2 Joystick", "id": 1025}]},
		{"port": 1, "controllers": [{"name": "RetroPad", "id": 1}, {"name": "Sinclair 1 Joystick", "id": 769}, {"name": "Sinclair 2 Joystick", "id": 1025}]}])
	var model := sys.get_model()
	_eq([ports.call("core_device_id", 1, 0, model.port_device_names(0)), ports.call("core_device_id", 1, 1, model.port_device_names(1))], [769, 1025],
		"if2/a pad in them is Fuse's Sinclair 1 and Sinclair 2")
	var bay := unit.get_node("MediaBay") as XRToolsSnapZone
	var tape := await _game(SPECTRUM, "/roms/zxspectrum/Game.tap")
	var cart := await _game(SPECTRUM, "/roms/zxspectrum/Game.rom")
	_ok(bool(bay.snap_filter.call(cart)) and not bool(bay.snap_filter.call(tape)), "if2/its slot takes a cartridge, not a cassette")
	_ok(not unit.lever_closed(), "if2/empty, its door is down")
	var drawn := (cart.get_node("CartridgeMesh") as MeshInstance3D).mesh.get_aabb().size
	_ok(drawn.distance_to(Vector3(0.0508, 0.0284, 0.0144)) < 0.0005, "if2/a cartridge is drawn at the real one's size", str(drawn))
	bay.pick_up_object(cart)
	await _secs(0.4)
	var floor_at := unit.find_child("CartFloor", true, false) as Node3D
	var foot := cart.global_position.y - MediaDimensions.cart_size(SPECTRUM, cart.rom_path).y * 0.5
	_ok(unit.lever_closed() and absf(foot - floor_at.global_position.y) < 0.001, "if2/a cartridge in, the door is up and it stands on its slot",
		"%.2f mm" % ((foot - floor_at.global_position.y) * 1000.0))
	zone.drop_object()
	await _secs(0.3)
	_eq(_ports_on(sys), 0, "if2/off, the ports are gone with it")
	await _clear()


# ── cartridge/ ────────────────────────────────────────────────────────────────

func _cartridge() -> void:
	var rom := PackedByteArray()
	rom.resize(16384)
	for i in rom.size():
		rom[i] = (i * 7 + (i >> 8)) & 0xFF
	var szx := ZxCartridge.snapshot(rom)
	_ok(szx.slice(0, 4).get_string_from_ascii() == "ZXST" and szx[6] == 1, "cartridge/a 48K Spectrum's snapshot")
	var blocks := {}
	var pages: Array = []
	var at := 8
	while at + 8 <= szx.size():
		var id := szx.slice(at, at + 4).get_string_from_ascii()
		var size := szx.decode_u32(at + 4)
		var data := szx.slice(at + 8, at + 8 + size)
		blocks[id] = data
		if id == "RAMP":
			pages.append(data[2])
		at += 8 + size
	pages.sort()
	_ok(at == szx.size() and pages == [0, 2, 5] and blocks.has("SPCR"), "cartridge/its blocks run to the end of the file", "%s %s" % [blocks.keys(), pages])
	var z80: PackedByteArray = blocks.get("Z80R", PackedByteArray())
	_ok(z80.size() == 37 and z80.decode_u16(22) == 0, "cartridge/the processor starts at 0, in the cartridge")
	var body: PackedByteArray = blocks.get("IF2R", PackedByteArray())
	_ok(body.size() > 4 and body.decode_u32(0) == body.size() - 4
			and body.slice(4).decompress(16384, FileAccess.COMPRESSION_DEFLATE) == rom, "cartridge/the ROM is in it, byte for byte")
	var small := ZxCartridge.snapshot(rom.slice(0, 8192))
	_ok(not small.is_empty() and ZxCartridge.snapshot(rom.slice(0, 5000)).is_empty(), "cartridge/8K is one too, 5000 bytes is not")
	var path := "user://sinclair_test.rom"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(rom)
	f.close()
	var made := ZxCartridge.resolved_path(path)
	_ok(made.get_extension() == "szx" and made.is_absolute_path() and not made.begins_with("user:") and FileAccess.get_file_as_bytes(made) == szx and ZxCartridge.resolved_path("/x/a.tap") == "/x/a.tap",
		"cartridge/a .rom resolves to its snapshot, a tape to itself", made)
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(made)


## save/  a room whose pad was spawned before the Spectrum comes back with it in the
## Interface 2's port, though that port is there only once the Interface 2 is on.
func _saved_room() -> void:
	var pad := PAD_SCENE.instantiate() as RetroController
	pad.position = Vector3(0.5, 1, 0.5)
	add_child(pad)
	_spawned.append(pad)
	pad.add_to_group("spawned")
	var sys := await _spawn(SPECTRUM)
	sys.add_to_group("spawned")
	var unit := await _unit("zx_interface2")
	unit.add_to_group("spawned")
	_edge_zone(sys, unit).pick_up_object(unit)
	await _secs(0.4)
	sys.restore_controller_plug(0, pad.get_plug())
	await _secs(0.4)
	_ok(_plugged(sys), "save/a pad is in the Interface 2's first port")
	var sp := ScenePersistence.new(ROOM)
	sp.save_slot(self, "a")
	ScenePersistence.flush_pending_writes()
	await _wait(10)
	await _clear()
	sp.load_slot_async(self, "a")
	await _secs(2.0)
	var back: RetroSystem = null
	for n in get_tree().get_nodes_in_group("spawned"):
		_spawned.append(n)
		if n is RetroSystem:
			back = n as RetroSystem
	_ok(back != null and back.get_expansions().size() == 1 and _ports_on(back) == 2, "save/the Spectrum comes back with its Interface 2 on")
	_ok(back != null and _plugged(back), "save/and the pad in its port")
	await _clear()
	var dir := "user://scenes/%s" % ROOM
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _plugged(sys: RetroSystem) -> bool:
	return is_instance_valid((sys.get_node("ControllerPort1") as XRToolsSnapZone).picked_up_object)


func _clear() -> void:
	for n: Variant in _spawned:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_spawned.clear()
	await _wait(5)
