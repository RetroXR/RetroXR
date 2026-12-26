## Atari's two computers in primitives (atari800xl_primitive, atari520st_primitive) and what
## goes with them: the 1050 and the 1010 on the SIO bus, the SF354, the STM1 mouse, the SM124
## and the SC1224.
##
##     "$godot" --headless --path RetroXR res://Tests/atari_computer_tests.tscn
##
## registry/  each is its platform's only shipped model (no PC tower) and yields to a mod's; its
##            supplies, its core, its media's kinds, what its card lists; what each core needs.
## keys/      every key its own zone and code; nothing sent while off; the codes atari800 and
##            hatari read for the ones they name otherwise.
## system/    ports on the right, the sockets on their anchors; the 800XL's cartridge going down
##            through its doors, the 520ST taking no medium itself, its RESET.
## units/     each unit's body is its row's size, its sockets, mains and slot; what boots.
## chain/     1050, 1010 and a second 1050 on one SIO socket, in any order; a plug pulled in the
##            middle parts what is past it; the core's one drive, last in wins.
## ports/     the mouse and the joysticks at hatari, the paddles at atari800.
## monitors/  the two monitors, their cable, and what each makes of the ST.
## save/      a room with the chain, its disk and the mouse comes back as it was.
##
## Exits 0 when everything passes, 1 otherwise.
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 121
const ROOM := "__atari_computer_tests"
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const EXPANSION_SCENE := preload("res://Scenes/Objects/expansion.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const TV_SCENE := preload("res://Scenes/Objects/tv.tscn")
const MOUSE_SCENE := preload("res://Scenes/Objects/peripherals/atari_st_mouse.tscn")
const JOYSTICK_SCENE := preload("res://Scenes/Objects/controllers/atari/atari_2600_cx40.tscn")
const PADDLES_SCENE := preload("res://Scenes/Objects/controllers/atari/atari_2600_cx30.tscn")
const ST_CABLE := preload("res://Scenes/Objects/cables/atari_st_monitor_cable.tscn")
const ST_SCART := preload("res://Scenes/Objects/cables/atari_st_scart_cable.tscn")
const XL := "atari800"
const ST := "atarist"
const MODELS := {XL: "atari800xl_primitive", ST: "atari520st_primitive"}
const META := {XL: &"atari800xl_key", ST: &"atari520st_key"}
const KEYS := {XL: 62, ST: 94}
const CORES := {XL: "atari800", ST: "hatari"}
const RK_A := 97


class HostStub extends Node3D:
	var is_powered_on := false
	var sent: Array = []
	var model: RetroSystemModel = null

	func _core_key(code: int, down: bool, _character: int = 0) -> void:
		var at_core := model.core_key_code(code, down)
		if at_core >= 0:
			sent.append([at_core, down])


var _spawned: Array = []


func _ready() -> void:
	suite_tag = "atari_computer"
	get_tree().create_timer(180.0).timeout.connect(func() -> void:
		print("[atari_computer] FAIL  timed out")
		get_tree().quit(1))
	_registry()
	for sysid: String in MODELS:
		await _keys(sysid)
	await _xl()
	await _st()
	await _units()
	await _chain()
	await _ports()
	await _monitors()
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
			"script": "res://Scripts/Objects/system_models/%s_model.gd" % id.trim_suffix("_primitive")}, owner)
		_eq(_ids(SystemModelRegistry.rows_for(sysid)), [owner + ":m"], "registry/%s: a mod's own replaces it" % sysid)
		SystemModelRegistry.drop_mod(owner)
		var power := PowerProfiles.for_machine(id, sysid)
		var brick: Dictionary = PowerBrickCatalog.row(str(power.get("brick", "")))
		_ok(str(power.get("inlet", "")) == "dc" and (brick.get("fits", []) as Array).has(id) and brick.get("dc_plug") == power.get("plug"),
			"registry/%s: its own supply's plug fits its inlet" % sysid, str(power))
		_eq(CoreRecommendations.core_for(sysid), CORES[sysid], "registry/%s: its core" % sysid)
		var stray := []
		for ext: String in CoreInfoDatabase.extensions_for_systemid(sysid):
			if ext != "m3u" and MediaForm.row_kind(sysid, ext).is_empty():
				stray.append(ext)
		print("[atari_computer] %s: %s, no kind of their own %s" % [sysid, CoreInfoDatabase.extensions_for_systemid(sysid), stray])
	var plugs := {}
	for id: String in ["atari800xl_primitive", "atari520st_primitive", "atari_1050", "atari_sf354"]:
		var row: Dictionary = PowerProfiles.for_machine(id, "")
		plugs[row.get("plug")] = PowerBrickCatalog.row(str(row.get("brick", ""))).get("dc_plug")
	_ok(plugs.size() == 4 and plugs.keys().all(func(p: Variant) -> bool: return p == plugs[p]),
		"registry/four supplies, four plugs, none fitting another's inlet", str(plugs))
	var card := _card(XL)
	_ok(["atari_2600_cx40", "atari_2600_cx30", "atari800xl_power_supply", "atari1050_power_supply"].all(func(s: String) -> bool: return _lists(card, s))
			and _lists(card, "atari_1050") and _lists(card, "atari_1010") and not card.has("retro_keyboard") and not card.has("vga_cable"),
		"registry/the 800XL's card: its drive, recorder, supplies, joystick and paddles, none of the tower's things", str(card))
	card = _card(ST)
	_ok(["atari_st_mouse", "atari_2600_cx40", "tv:atari_sm124", "tv:atari_sc1224", "atari_st_monitor_cable", "atari_st_scart_cable", "atari_sf354",
			"atari520st_power_supply", "atari_sf354_power_supply"].all(func(s: String) -> bool: return _lists(card, s))
			and not card.has("retro_mouse") and not card.has("vga_cable"),
		"registry/the ST's card: its mouse, drive, supplies, two monitors and their leads, none of the tower's things", str(card))
	_eq([MediaForm.kind_for(XL, "a.car"), MediaForm.kind_for(XL, "a.rom"), MediaForm.kind_for(XL, "a.cas"), MediaForm.kind_for(XL, "a.atr"),
			MediaForm.kind_for(XL, "a.xex"), MediaForm.kind_for(ST, "a.st"), MediaForm.kind_for(ST, "a.msa"), MediaForm.kind_for(ST, "a.stx")],
		[MediaForm.KIND_CART, MediaForm.KIND_CART, MediaForm.KIND_TAPE, MediaForm.KIND_FLOPPY_525, MediaForm.KIND_FLOPPY_525,
			MediaForm.KIND_FLOPPY, MediaForm.KIND_FLOPPY, MediaForm.KIND_FLOPPY],
		"registry/cartridges, cassettes, 5.25-inch and 3.5-inch disks by extension")
	_ok(BiosBoot.can_boot_empty("atari800", XL) and BiosBoot.boot_rom_present("atari800", XL)
			and BiosBoot.pinned_options("atari800", XL, true).get("atari800_internalbasic") == "enabled"
			and BiosBoot.pinned_options("atari800", XL, false).get("atari800_internalbasic") == "auto",
		"registry/an empty 800XL starts to BASIC on the core's own ROMs; with a game BASIC is the core's to decide")
	_ok(BiosBoot.media_needs_boot_rom("hatari", ST) and BiosBoot.media_boot_rom_row("hatari", ST).get("path") == "tos.img",
		"registry/the ST needs tos.img, disk or no disk", str(BiosBoot.media_boot_rom_row("hatari", ST)))


	var tos := FirmwareRequirements.destination("hatari", "tos.img")
	_ok(not BiosBoot.boot_rom_present("hatari", ST), "registry/no tos.img, no ST")
	DirAccess.make_dir_recursive_absolute(tos.get_base_dir())
	var f := FileAccess.open(tos, FileAccess.WRITE)
	f.store_string("not the version the core's .info has the md5 of")
	f.close()
	_ok(BiosBoot.boot_rom_present("hatari", ST), "registry/any version of TOS will do")
	DirAccess.remove_absolute(tos)


func _card(sysid: String) -> Array:
	return SpawnCatalog.items_for(sysid).map(func(i: Dictionary) -> String: return str(i.get("spawn", i.get("id", ""))))


## A card row's token by its last part (a unit's is "expansion:<id>", a supply's its brick's).
func _lists(card: Array, token: String) -> bool:
	return card.any(func(s: String) -> bool: return s == token or s.get_slice(":", 1) == token)


# ── keys/ ─────────────────────────────────────────────────────────────────────

func _keys(sysid: String) -> void:
	_eq(SystemPorts.keyboard_port(CORES[sysid]), 0, "keys/%s: typed on the port its core reads" % sysid)
	var host := HostStub.new()
	add_child(host)
	var model := (load("res://Scenes/Objects/system_models/%s.tscn" % MODELS[sysid]) as PackedScene).instantiate() as RetroSystemModelAtariWedge
	host.model = model
	host.add_child(model)
	model.attach_to_host(host)
	await _wait(3)
	var codes := {}
	for b in model.key_buttons():
		codes[int(b.get_meta(META[sysid], 0))] = b
	_ok(model.key_buttons().size() == KEYS[sysid] and codes.size() == KEYS[sysid] and not codes.has(0),
		"keys/%s: %d zones, each its own code" % [sysid, KEYS[sysid]], "%d zones, %d codes" % [model.key_buttons().size(), codes.size()])
	var least := INF
	for row: Array in model.rows:
		var at := (row[3] as Vector3) * 0.001
		# The ST's function keys lie flush in their band.
		if sysid == XL or not model.is_special(row):
			least = minf(least, at.y - model.top_at(at.z))
	_ok(least > 0.0005, "keys/%s: every key stands out of the case" % sysid, "least %.2f mm" % (least * 1000.0))
	(codes[RK_A] as VRButton).button_pressed.emit()
	await _secs(0.25)
	_ok(host.sent.is_empty(), "keys/%s: off, A sends nothing" % sysid, str(host.sent))
	host.is_powered_on = true
	(codes[RK_A] as VRButton).button_pressed.emit()
	await _secs(0.4)
	_eq(host.sent, [[RK_A, true], [RK_A, false]], "keys/%s: on, A goes down at the core and up again" % sysid)
	if sysid == XL:
		var specials := [286, 283, 284, 285, 287].map(func(c: int) -> int: return _at_core(model, [c])[0])
		_eq(specials, [286, 283, 284, 285, 287], "keys/atari800: RESET, OPTION, SELECT, START and HELP are the core's F5, F2, F3, F4, F6")
		_eq([_at_core(model, [304, 60]), _at_core(model, [303, 62]), _at_core(model, [304, 8]), _at_core(model, [306, 45]), _at_core(model, [304, 45])],
			[[303, 278], [303, 277], [303, 127], [305, 95], [303, 273]], "keys/atari800: CLEAR, INSERT, DELETE and the up arrow by the codes the core reads")
		_eq([model.core_key_code(304, true), model.core_key_code(303, true), model.core_key_code(304, false), model.core_key_code(303, false)],
			[303, -1, -1, 303], "keys/atari800: two SHIFTs held are one at the core, let go with the last")
	else:
		_eq(_at_core(model, [45]), [95], "keys/atarist: - by the code hatari reads for it")
		model.on_core_key(292, true)
		_ok(model.get("_caps").has(315) and model.get("_caps").has(322), "keys/atarist: HELP and UNDO are keys")
		model.on_core_key(292, false)
	model.core_key_code(RK_A, true)
	model.on_power_off()
	_ok(not model.is_key_held(RK_A), "keys/%s: nothing is held after a power off" % sysid)
	host.queue_free()
	await _wait(2)


## What the core gets as `codes` go down one after the other; all let go again.
func _at_core(model: RetroSystemModelAtariWedge, codes: Array) -> Array:
	var out := codes.map(func(c: int) -> int: return model.core_key_code(c, true))
	for c: int in codes:
		model.core_key_code(c, false)
	return out


# ── system/ ───────────────────────────────────────────────────────────────────

func _spawn(sysid: String, model_id := "", at := Vector3(0, 1, 0)) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = sysid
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


func _game(sysid: String, file: String) -> RetroCartridge:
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


func _pad(scene: PackedScene) -> Node3D:
	var pad := scene.instantiate() as Node3D
	pad.position = Vector3(0.5, 1, 0.6)
	pad.set("freeze", true)
	add_child(pad)
	pad.add_to_group("spawned")
	_spawned.append(pad)
	await _wait(20)
	return pad


func _anchor(sys: RetroSystem, anchor: String) -> Node3D:
	return sys.get_model().find_child(anchor, true, false) as Node3D


## The two controller ports: on their anchors, a plug going in along -X, wide side up.
func _ports_right(sys: RetroSystem, anchors: Array) -> bool:
	for i in 2:
		var port := sys.get_node_or_null("ControllerPort%d" % (i + 1)) as XRToolsSnapZone
		var at := _anchor(sys, anchors[i])
		if port == null or not port.enabled or port.global_position.distance_to(at.global_position) > 0.001 \
				or port.global_basis.z.normalized().dot(sys.global_basis.x) < 0.999:
			print("[atari_computer] port %d: %s at %s, z %s" % [i, port, at.global_position, port.global_basis.z if port != null else Vector3.ZERO])
			return false
	return true


func _socket_on(sys: RetroSystem, connector: String, anchor: String) -> bool:
	sys.build_lead_sockets()
	var zone := sys.lead_socket(connector)
	return zone != null and zone.global_position.distance_to(_anchor(sys, anchor).global_position) < 0.0005 \
		and zone.global_basis.z.normalized().dot(-sys.global_basis.z) > 0.999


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


func _xl() -> void:
	var sys := await _spawn(XL, "pc_tower")
	var model := sys.get_model() as RetroSystemModelAtari800XL
	_ok(model != null and sys.model_id == MODELS[XL], "system/an 800XL saved as a tower wears its own case", str(sys.get_model()))
	if model == null:
		await _clear()
		return
	var unaimed := await _unaimed(model.key_buttons(), model)
	_ok(unaimed.is_empty(), "system/a desktop pointer takes every key of the 800XL", str(unaimed))
	_ok(_ports_right(sys, ["ControlPort1Anchor", "ControlPort2Anchor"]), "system/its two CONTROLLER JACKS are in the right side")
	_ok(_socket_on(sys, "atari_sio", "SioAnchor"), "system/PERIPHERAL is on the back, a plug going straight in")
	var car := await _game(XL, "Game.car")
	var zone := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	_ok(sys.accepts_media(car) and not sys.accepts_media(await _game(XL, "Game.atr")) and not sys.accepts_media(await _game(XL, "Game.cas")),
		"system/its slot takes a cartridge, not a disk or a cassette")
	var doors := [model.get_node("DoorFrontPivot") as Node3D, model.get_node("DoorRearPivot") as Node3D]
	_ok(doors.all(func(d: Node3D) -> bool: return is_zero_approx(d.rotation.x)), "system/empty, the doors are shut")
	zone.pick_up_object(car)
	await _secs(0.6)
	_ok(doors[0].rotation.x < -1.4 and doors[1].rotation.x > 1.4, "system/a cartridge in, they stand down in the slot",
		"%s %s" % [doors[0].rotation, doors[1].rotation])
	var sits := model.to_local(car.global_position)
	_ok(sits.distance_to(model.cartridge_middle()) < 0.001 and car.global_basis.y.normalized().dot(Vector3.UP) > 0.999,
		"system/it stands upright in the slot, its edge in the socket", str(sits))
	zone.drop_object()
	await _secs(0.6)
	_ok(doors.all(func(d: Node3D) -> bool: return absf(d.rotation.x) < 0.01), "system/out again, they shut")
	var power := sys.find_child("PowerRocker", true, false) as Node3D
	_ok(power != null and power.global_position.distance_to(model.to_global(Vector3(-161.5, 21.9, -101.2) * 0.001)) < 0.02, "system/POWER is the rocker on the back")
	await _clear()


func _st() -> void:
	var sys := await _spawn(ST, "pc_tower")
	var model := sys.get_model() as RetroSystemModelAtari520ST
	_ok(model != null and sys.model_id == MODELS[ST], "system/an ST saved as a tower wears the 520ST's case", str(sys.get_model()))
	if model == null:
		await _clear()
		return
	var unaimed := await _unaimed(model.key_buttons(), model)
	_ok(unaimed.is_empty(), "system/a desktop pointer takes every key of the ST, F1 to F10 too", str(unaimed))
	_ok(_ports_right(sys, ["ControlPort0Anchor", "ControlPort1Anchor"]), "system/ports 0 and 1 are in the right side, 0 nearer the front")
	_ok(_socket_on(sys, "atari_st_floppy", "FloppyAnchor"), "system/Floppy Disk is on the back, a plug going straight in")
	_ok(not sys.accepts_media(await _game(ST, "Game.st")), "system/the 520ST takes no disk itself: it has no drive")
	var reset := sys.find_child("ResetButton", true, false)
	_ok(reset != null and model.get_node_or_null("ResetButtonPivot") != null, "system/RESET is a button on the back")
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


func _units() -> void:
	_eq([Array(ExpansionCatalog.ids_for_host(XL)), Array(ExpansionCatalog.ids_for_host(ST))], [["atari_1050", "atari_1010"], ["atari_sf354"]],
		"units/the 800XL's two and the ST's one")
	for id: String in ["atari_1050", "atari_1010", "atari_sf354"]:
		var row: Vector3 = ExpansionCatalog.field_of(id, "size")
		var box := _body_box(str(ExpansionCatalog.field_of(id, "body")))
		_ok((box.size - row).abs()[(box.size - row).abs().max_axis_index()] < 0.006 and box.get_center().length() < 0.006,
			"units/%s: its body is the row's size, round its middle" % id, "%s for %s, middle %s" % [box.size, row, box.get_center()])
	var xl_boot := func(ids: Array) -> Variant: return ExpansionCatalog.boot_for(XL, ids).get("roms")
	_eq([xl_boot.call(["atari_1050"]), xl_boot.call(["atari_1010"]), xl_boot.call(["atari_1010", "atari_1050"]), xl_boot.call(["atari_1050", "atari_1050"])],
		[["host", "expansion_media:atari_1050"], ["host", "expansion_media:atari_1010"],
			["host", "expansion_media:atari_1050", "expansion_media:atari_1010"], ["host", "expansion_media:atari_1050"]],
		"units/an 800XL boots its cartridge, else the disk, else the tape")
	_eq(ExpansionCatalog.boot_for(ST, ["atari_sf354"]).get("roms"), ["expansion_media:atari_sf354"], "units/an ST boots the SF354's disk")
	for id: String in ["atari_1050", "atari_1010", "atari_sf354"]:
		var unit := await _unit(id, Vector3(1, 1, 0))
		var power := unit.find_child("DCInPort", true, false) as Node3D
		var jack := unit.find_child("PowerInlet*", true, false) as Node3D
		if jack == null:
			for n in unit.find_children("*", "", true, false):
				if n is XRToolsSnapZone and str(n.name).containsn("power"):
					jack = n as Node3D
		_ok(power != null and jack != null and jack.global_position.distance_to(power.global_position) < 0.012,
			"units/%s: its power socket is on the back's jack" % id, "%s %s" % [jack, "%.1f mm" % (jack.global_position.distance_to(power.global_position) * 1000.0) if jack != null and power != null else ""])
		_eq(unit.own_lead_sockets().size(), 1 if id == "atari_sf354" else 2, "units/%s: its cable sockets" % id)
	await _clear()
	# The SF354 on the computer, its disk and its eject button.
	var sys := await _spawn(ST)
	var drive := await _unit("atari_sf354", Vector3(0.6, 1, 0))
	await _join(drive, sys.lead_socket("atari_st_floppy"), 0)
	_ok(drive.get_host() == sys, "units/its cable in Floppy Disk, the SF354 is the ST's")
	var bay := drive.get_node("MediaBay") as XRToolsSnapZone
	var disk := await _game(ST, "Game.st")
	_ok(bool(bay.snap_filter.call(disk)) and not bool(bay.snap_filter.call(await _game(XL, "Game.atr"))), "units/it takes the ST's disks")
	bay.pick_up_object(disk)
	await _secs(1.0)
	_eq(drive.drive_media_path(), disk.rom_path, "units/a disk in the slot is in the drive")
	_ok(str(sys.expansion_launch().apply_expansion_launch().get("roms", sys.rom_path)).contains("Game.st") or sys.rom_path.contains("Game.st"),
		"units/and is what the machine starts with", sys.rom_path)
	await _clear()


## One end of `unit`'s own cable (0 the far end, 1 the unit's) into `zone`.
func _join(unit: RetroExpansion, zone: XRToolsSnapZone, end: int) -> void:
	var plug := (unit.get("_lead") as UnitLead).plug_at(end)
	zone.pick_up_object(plug)
	await _secs(0.3)


# ── chain/ ────────────────────────────────────────────────────────────────────

## How many pins stand in each row of the SIO socket at `zone`, [upper, lower] as a plug seated there
## is held: their tips are ConnectorShapes.SIO_TIP behind its face, at whole half pitches across.
func _sio_rows(root: Node3D, zone: Node3D) -> Array:
	var at := [{}, {}]
	var inv := zone.global_transform.orthonormalized().affine_inverse()
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null:
			continue
		var to_zone := inv * m.global_transform
		for v: Vector3 in m.mesh.get_faces():
			var p := to_zone * v * 1000.0
			if absf(p.z + ConnectorShapes.SIO_TIP) < 0.05 and absf(p.x) < 12.5 and absf(p.y) < 3.0:
				(at[0 if p.y > 0.0 else 1] as Dictionary)[roundi(p.x / ConnectorShapes.SIO_PITCH * 2.0)] = true
	return [at[0].size(), at[1].size()]


func _chain() -> void:
	var sys := await _spawn(XL)
	sys.build_lead_sockets()
	var drive := await _unit("atari_1050", Vector3(0.7, 1, 0))
	var recorder := await _unit("atari_1010", Vector3(1.2, 1, 0))
	var second := await _unit("atari_1050", Vector3(1.7, 1, 0))
	_ok(sys.get_expansions().is_empty() and drive.get_host() == null, "chain/unplugged, the units are nobody's")
	var rows: Array = [_sio_rows(sys, sys.lead_socket("atari_sio"))]
	for unit: RetroExpansion in [drive, recorder]:
		for port in unit.own_lead_sockets():
			rows.append(_sio_rows(unit, port))
	_eq(rows, [[6, 7], [6, 7], [6, 7], [6, 7], [6, 7]], "chain/every SIO socket has its row of six over its row of seven")
	var nose := [0.0, 0.0]
	for v: Vector3 in (ConnectorShapes.plug_mesh("atari_sio")["mesh"] as Mesh).get_faces():
		if absf(v.z - 0.012) < 1e-5:
			nose[0 if v.y > 0.0 else 1] = maxf(nose[0 if v.y > 0.0 else 1], absf(v.x))
	_ok(nose[1] > nose[0] + 0.001, "chain/and the plug is wide on the side of the seven, the lower", str(nose))
	# The recorder behind the drive first, both ends in no console: still nobody's.
	var free_socket := func(unit: RetroExpansion) -> XRToolsSnapZone:
		for port in unit.own_lead_sockets():
			if port.picked_up_object == null:
				return port
		return null
	await _join(recorder, free_socket.call(drive), 0)
	_ok(recorder.get_host() == null, "chain/a recorder on a drive on nothing is nobody's")
	await _join(drive, sys.lead_socket("atari_sio"), 0)
	_ok(drive.get_host() == sys and recorder.get_host() == sys, "chain/the drive in PERIPHERAL joins both to the 800XL")
	_ok(_seated_true((drive.get_lead() as UnitLead).plug_at(0), sys.lead_socket("atari_sio")), "chain/and its plug is in the way up the socket is")
	await _join(second, free_socket.call(recorder), 0)
	_ok(second.get_host() == sys and sys.get_expansions().size() == 3, "chain/a second 1050 goes on behind the recorder", str(sys.expansion_ids()))
	var a := await _game(XL, "A.atr")
	var b := await _game(XL, "B.atr")
	var tape := await _game(XL, "C.cas")
	var bay := func(u: RetroExpansion) -> XRToolsSnapZone: return u.get_node("MediaBay") as XRToolsSnapZone
	_ok(bool(bay.call(drive).snap_filter.call(a)) and not bool(bay.call(drive).snap_filter.call(tape)), "chain/the drive takes a disk, not a cassette")
	bay.call(second).pick_up_object(b)
	await _secs(1.0)
	var roms := func() -> Array: return Array(sys.expansion_launch().expansion_roms(ExpansionCatalog.boot_for(XL, sys.expansion_ids())))
	_eq(roms.call(), [b.rom_path], "chain/only the second drive holds a disk: that is what starts")
	bay.call(drive).pick_up_object(a)
	await _secs(1.0)
	_eq(roms.call(), [a.rom_path], "chain/the nearer drive's comes first")
	# While it runs: the core's one drive.
	var tray := sys.get("_disc_tray") as SystemTray
	var calls: Array = []
	tray.disk_call_sink = func(method: String, args: Array) -> void: calls.append([method] + args)
	sys.is_powered_on = true
	tray.has_disk_control = true
	sys.rom_path = a.rom_path
	sys.call("_settle_one_drive")
	_eq(sys.get("_one_drive_unit"), drive, "chain/the core's drive starts with the disk the machine booted")
	sys.call("_take_one_drive", second, "")
	_eq(sys.get("_one_drive_unit"), drive, "chain/a disk out of the other drive leaves it alone")
	_ok(bool(sys.call("_take_one_drive", recorder, tape.rom_path)) and sys.get("_one_drive_unit") == recorder, "chain/a cassette put in takes it over")
	_ok(not bool(sys.call("_take_one_drive", drive, "")), "chain/and the disk's coming out is then no business of the core's")
	_eq(calls, [["SetDiskEjectState", true], ["RequestDiskInfo"]], "chain/the core's drive is opened for it first, and for nothing else")
	calls.clear()
	tray.disc_ejected = false
	sys.call("_swap_unit_media_live", second)
	_eq(calls, [["SetDiskEjectState", true], ["RequestDiskInfo"], ["ReplaceDiskImage", 0, b.rom_path], ["SetDiskEjectState", false], ["RequestDiskInfo"]],
		"chain/a disk put in while the cassette is there: opened, changed, shut")
	sys.is_powered_on = false
	# The recorder's plug out of the drive: the recorder and what is behind it part.
	var rec_plug := (recorder.get("_lead") as UnitLead).plug_at(0)
	(rec_plug.seated_port() as XRToolsSnapZone).drop_object()
	await _secs(0.4)
	_ok(drive.get_host() == sys and recorder.get_host() == null and second.get_host() == null,
		"chain/a plug pulled in the middle parts what is past it", str(sys.expansion_ids()))
	var st := await _spawn(ST, "", Vector3(0, 1, -1.5))
	st.build_lead_sockets()
	var floppy := st.lead_socket("atari_st_floppy")
	_ok(not bool(floppy.snap_filter.call(rec_plug)) if floppy.snap_filter.is_valid() else not rec_plug.is_in_group(floppy.snap_require),
		"chain/an SIO plug does not go in the ST's Floppy Disk")
	await _clear()


# ── ports/ ────────────────────────────────────────────────────────────────────

func _ports() -> void:
	var sys := await _spawn(ST)
	var ports := sys.get("_ports") as SystemPorts
	_eq([ports.libretro_port_for(1, 0), ports.libretro_port_for(1, 1), ports.libretro_port_for(2, 0), sys.get_model().mouse_claims_port()],
		[1, 0, 0, false], "ports/hatari's first port is the ST's port 1; the mouse is on its first, and takes no stick's place there")
	var opts := func() -> Dictionary: return sys.all_forced_options("hatari")
	_eq([opts.call().get("hatari_joystick_port0"), opts.call().get("hatari_vkbd")], ["none", "disabled"], "ports/port 0 is the mouse's while no stick is in it")
	var mouse := await _pad(MOUSE_SCENE) as AtariStMouse
	_ok(mouse is RetroMouse and Connectors.of(mouse) == "de9_controller" and mouse.find_child("LeftButton", true, false) != null
			and mouse.find_child("RightButton", true, false) != null and int(mouse.call("_report_port")) == 0, "ports/the STM1: a two-button mouse for the ST's port")
	var hull := (mouse.find_child("Body", true, false) as MeshInstance3D).get_aabb()
	_ok((hull.size * 1000.0 - Vector3(61.0, 33.5, 98.7)).abs().length() < 1.0, "ports/at its size", str(hull.size * 1000.0))
	sys.restore_controller_plug(0, mouse.get("_cable_plug"))
	await _secs(0.4)
	_ok(sys.get("_ports").controllers[0] == mouse and opts.call().get("hatari_joystick_port0") == "none", "ports/the mouse in port 0 is the core's mouse, no joystick there")
	(sys.get_node("ControllerPort1") as XRToolsSnapZone).drop_object()
	await _secs(0.3)
	var stick := await _pad(JOYSTICK_SCENE) as RetroController
	sys.restore_controller_plug(0, stick.get_plug())
	await _secs(0.4)
	_eq([opts.call().get("hatari_joystick_port0"), stick.get("_port_index")], ["real", 1], "ports/a stick in port 0 instead: read there, on libretro port 1")
	await _clear()
	var xl := await _spawn(XL)
	xl.core_name = "atari800"
	var xl_opts := func() -> Dictionary: return xl.all_forced_options("atari800")
	_eq(xl_opts.call().get("paddle_active"), "disabled", "ports/an 800XL's jacks are joysticks'")
	var paddles := await _pad(PADDLES_SCENE) as Atari2600CX30
	xl.restore_controller_plug(0, paddles.get_plug())
	await _secs(0.4)
	_eq(xl_opts.call().get("paddle_active"), "enabled", "ports/with the CX30 in, the core reads paddles")
	paddles.set("knob_angle", 1.0)
	paddles._send_joypad(0, 0, 0, 0, 0)
	var still: Dictionary = paddles.last_sent.get("pad", {})
	paddles._send_joypad(0, 12000, 0, 0, 0)
	var turning: Dictionary = paddles.last_sent.get("pad", {})
	_eq([still.get("alx"), turning.get("alx"), paddles.last_sent.get("port")], [0, 32767, 0],
		"ports/it is told which way the knob turns, not where it is: the core turns the pot itself")
	_eq([ForcedCoreOptions.atari800_sio("atari800", XL, "/a/T.CAS"), ForcedCoreOptions.atari800_sio("atari800", XL, "/a/d.atr")],
		[{"atari800_sioaccel": "disabled"}, {"atari800_sioaccel": "enabled"}], "ports/a cassette is read at the recorder's speed, a disk through the core's patch")
	_eq(ForcedCoreOptions.atari800_ports("atari800", "atari5200", true), {}, "ports/a 5200 on the same core is left alone")
	await _clear()


# ── monitors/ ─────────────────────────────────────────────────────────────────

func _monitor(shell: String, at: Vector3) -> RetroTV:
	var tv := TV_SCENE.instantiate() as RetroTV
	tv.tv_model = shell
	tv.freeze = true
	tv.position = at
	add_child(tv)
	tv.add_to_group("spawned")
	_spawned.append(tv)
	await _wait(30)
	return tv


func _lead(scene: PackedScene) -> Node3D:
	var lead := scene.instantiate() as Node3D
	lead.position = Vector3(0.4, 1.4, -0.4)
	add_child(lead)
	_spawned.append(lead)
	await _wait(10)
	return lead


## A plug home and the right way up. A round video socket has its +Y down (vic20_av_port).
func _seated_true(plug: Node3D, zone: Node3D, up := 1.0) -> bool:
	var a := plug.global_transform
	var b := zone.global_transform
	return a.origin.distance_to(b.origin) < 0.0005 and a.basis.y.normalized().dot(b.basis.y.normalized()) * up > 0.999 \
		and a.basis.z.normalized().dot(b.basis.z.normalized()) < -0.999


func _monitors() -> void:
	for id: String in ["atari_sm124", "atari_sc1224"]:
		var mono := id == "atari_sm124"
		var sys := await _spawn(ST)
		var tv := await _monitor(id, Vector3(0.9, 1, 0))
		var shell := tv.shell() as AtariStMonitorShell
		_ok(shell != null and shell.is_monochrome() == mono and tv.is_monitor(), "monitors/%s: its own cabinet" % id)
		if shell == null:
			await _clear()
			continue
		_eq([Array(tv.available_sources()), tv.current_source], [[RetroTV.Source.ATARI_ST], RetroTV.Source.ATARI_ST], "monitors/%s: the ST's lead is its one input" % id)
		_eq(sys.atari_st_monitor(), "rgb", "monitors/%s: an ST on nothing is color" % id)
		var lead := await _lead(ST_CABLE)
		var out: RcaPort = null
		for p in sys.find_children("*", "RcaPort", true, false):
			out = p as RcaPort
		var into := tv.get_node("AtariStIn") as RcaPort
		var a := lead.get_node("PlugA0") as RcaPlug
		var b := lead.get_node("PlugB0") as RcaPlug
		var composite := (load("res://Scenes/Objects/cables/rca_port.tscn") as PackedScene).instantiate() as RcaPort
		_ok(out != null and out.global_position.distance_to(_anchor(sys, "MonitorAnchor").global_position) < 0.001 and a.is_in_group(out.snap_require)
				and b.is_in_group(into.snap_require) and not a.is_in_group(composite.snap_require),
			"monitors/%s: its cable fits the ST's Monitor socket and its own back" % id)
		composite.free()
		out.pick_up_object(a)
		into.pick_up_object(b)
		await _wait(30)
		_ok(_seated_true(a, out, -1.0) and _seated_true(b, into, -1.0), "monitors/%s: both ends seat flush and keyed" % id, "%s, %s" % [b.global_transform, into.global_transform])
		var feed: AvSource.Feed = AvSource.resolve(sys, true)
		_ok(feed.primary_sink() == tv and sys.sends_video_to(tv), "monitors/%s: the picture reaches it" % id)
		_ok((sys.audio_route() as Dictionary).get("tv") == tv, "monitors/%s: and the sound, on the same cable" % id, str(sys.audio_route()))
		_eq([sys.atari_st_monitor(), sys.all_forced_options("hatari").get("hatari_monitor_type")], ["mono", "mono"] if mono else ["rgb", "rgb"],
			"monitors/%s: the ST starts in its mode" % id)
		_ok(shell.takes_kettle_lead() and shell.find_child("VolumeKnobPivot", true, false) != null, "monitors/%s: a mains inlet, its power on the volume knob" % id)
		var knob := shell.find_child("VolumeKnob*", true, false)
		shell.call("_turn_on_volume", 0.0)
		var off := not tv.is_switched_on()
		shell.call("_turn_on_volume", 0.5)
		_ok(knob != null and off and tv.is_switched_on() and absf(tv.audio().volume() - 0.5) < 0.01,
			"monitors/%s: turned to its stop the set clicks off, turned up it is on" % id, "%s %.2f" % [off, tv.audio().volume()])
		await _clear()
	var sys2 := await _spawn(ST)
	var scart := await _lead(ST_SCART)
	_ok(scart.get_node_or_null("PlugA0") != null and sys2.atari_st_monitor() == "rgb", "monitors/an RGB SCART lead takes a color ST to a television")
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
	var sys := await _spawn(XL)
	sys.build_lead_sockets()
	var drive := await _unit("atari_1050", Vector3(0.7, 1, 0))
	var recorder := await _unit("atari_1010", Vector3(1.2, 1, 0))
	await _join(drive, sys.lead_socket("atari_sio"), 0)
	for port in drive.own_lead_sockets():
		if port.picked_up_object == null:
			await _join(recorder, port, 0)
			break
	var disk := await _game(XL, "A.atr")
	(drive.get_node("MediaBay") as XRToolsSnapZone).pick_up_object(disk)
	await _secs(1.0)
	var st := await _spawn(ST, "", Vector3(0, 1, -1.5))
	var mouse := await _pad(MOUSE_SCENE)
	st.restore_controller_plug(0, mouse.get("_cable_plug"))
	await _secs(0.4)
	_ok(sys.get_expansions().size() == 2 and st.get("_ports").controllers[0] == mouse, "save/a room with a chain and a mouse")
	var sp := ScenePersistence.new(ROOM)
	sp.save_slot(self, "a")
	ScenePersistence.flush_pending_writes()
	await _wait(10)
	await _clear()
	sp.load_slot_async(self, "a")
	var back := {}
	for i in 60:
		await _secs(0.25)
		var xls := get_tree().get_nodes_in_group("spawned").filter(func(n: Node) -> bool: return n is RetroSystem and (n as RetroSystem).systemid == XL)
		if not xls.is_empty() and (xls[0] as RetroSystem).get_expansions().size() == 2:
			break
	await _secs(1.0)
	for n in get_tree().get_nodes_in_group("spawned"):
		_spawned.append(n)
		if n is RetroSystem:
			back[(n as RetroSystem).systemid] = n
	var xl2 := back.get(XL) as RetroSystem
	var st2 := back.get(ST) as RetroSystem
	_ok(xl2 != null and xl2.get_model() is RetroSystemModelAtari800XL and xl2.expansion_ids().has("atari_1050") and xl2.expansion_ids().has("atari_1010"),
		"save/the 800XL comes back with its drive and the recorder behind it", str(xl2.expansion_ids()) if xl2 != null else "none")
	var held := ""
	for u in xl2.get_expansions() if xl2 != null else []:
		if u.expansion_id == "atari_1050":
			held = u.drive_media_path()
	_eq(held, "/roms/atari800/A.atr", "save/the disk in it")
	_ok(st2 != null and st2.get("_ports").controllers[0] is AtariStMouse, "save/and the mouse in the ST's port 0")
	await _clear()
	ground.queue_free()
	var dir := "user://scenes/%s" % ROOM
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _clear() -> void:
	for n: Variant in _spawned:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_spawned.clear()
	await _wait(8)
