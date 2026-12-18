## The Commodore 128's primitive flat case (c128_flat, RetroSystemModelC128Flat, the C64
## wedge's behavior with the 128's own body), its units, supply, core and 1351 mouse.
##
##     "$godot" --headless --path RetroXR res://Tests/c128_flat_tests.tscn
##
## registry/ the flat 128 is the C128's only shipped model (no PC tower); a mod's own C128
##           replaces it; a room saved with a tower for a C128 gets it; its supply is its own
##           brick and square 5-pin plug; vice_x128 is its core and boots it empty; the card
##           offers the 1351 mouse and none of the tower's leads, keyboard or PC mouse.
## keys/     92 key zones on keymap.json's pivots, each its own code; a key sends nothing to
##           a machine that is off, its down and up to one that is on; the cap goes 3.5 mm
##           down the plate's normal; SHIFT LOCK latches; CAPS LOCK and 40/80 DISPLAY tap the
##           core (VICE toggles them) and stay down until pressed again; the top row's
##           cursor keys send the arrows and move their own caps.
## system/   a RetroSystem spawned as a commodore_c128 wears it: the GLB's anchors, two
##           control ports, the port takes a C64 cartridge and refuses a tape and both
##           disks, the cartridge seats going in along +Z, the units' sockets on their
##           anchors, the DC inlet in POWER, the phonos at VIDEO, RESET live; a saved tower
##           comes back as the flat 128.
## library/  each extension a C128 file can have is its medium (cartridge, tape, 5.25 or
##           3.5 in disk); the VIC-20's ROM chips (.ue1, .ud7) are no game anywhere; RomM
##           files tagged "(C128" on a c64 platform are the C128's, and a server with no
##           c128 platform fills the C128's library from its c64 one.
## c64/      the 64's cartridges and disks play on the 128, in its C64 mode (go 64); the
##           128's own and an empty machine start in C128 mode.
## mouse/    the 1351: a two-button C1351Mouse for the DE-9 port, offered on the 64's and the
##           128's cards; VICE is told a 1351 is in the port it is in.
##
## Exits 0 when everything passes, 1 otherwise.
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 83
const SCENE := "res://Scenes/Objects/system_models/c128_flat.tscn"
const MOUSE_SCENE := "res://Scenes/Objects/peripherals/c1351_mouse.tscn"
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const RockerChecks := preload("res://Tests/power_rocker_checks.gd")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const EXPANSION_SCENE := preload("res://Scenes/Objects/expansion.tscn")
const MODEL_ID := "c128_flat"
const SYS := "commodore_c128"
const RK_A := 97
const RK_SHIFT_LOCK := 301
const RK_CAPS := 285
const RK_4080 := 288
const RK_UP := 273
## The plate's normal and a few keys' tops (commodore/c128/console exports/keymap.json, m).
const PRESS := Vector3(0.0, -0.98081, -0.19498)
const PIVOTS := {97: Vector3(-0.155258, 0.037059, 0.09187), 32: Vector3(-0.050483, 0.028643, 0.129075),
	282: Vector3(-0.188595, 0.052942, 0.027874), 271: Vector3(0.187643, 0.035165, 0.101395),
	1273: Vector3(0.040005, 0.052942, 0.027874)}
## The GLB's empties (m).
const ANCHORS := {"CartridgeAnchor": Vector3(0.1149, 0.01955, -0.148), "CassetteAnchor": Vector3(0.0422, 0.01072, -0.1595),
	"ControlPort1Anchor": Vector3(0.2062, 0.0206, -0.012), "ControlPort2Anchor": Vector3(0.2062, 0.0206, -0.0433),
	"PowerAnchor": Vector3(0.205, 0.0248, -0.118), "PowerSwitchPivot": Vector3(0.201, 0.021, -0.099),
	"ResetButtonPivot": Vector3(0.2065, 0.0188, -0.0844), "RFAnchor": Vector3(-0.0711, 0.0259, -0.1615),
	"RGBIAnchor": Vector3(-0.1041, 0.0208, -0.1617), "SerialAnchor": Vector3(0.0023, 0.0233, -0.161),
	"UserPortAnchor": Vector3(-0.1623, 0.01072, -0.1595), "VideoAnchor": Vector3(-0.0174, 0.0233, -0.161),
	"ChannelSwitchPivot": Vector3(-0.0453, 0.0218, -0.157)}


## Stands in for the RetroSystem: whether it is on, and what reaches its core. Like the
## real one it tells the model first (on_core_key).
class HostStub extends Node3D:
	var is_powered_on := false
	var sent: Array = []
	var model: RetroSystemModel = null
	var video_refreshes := 0

	func refresh_vice_c128_video() -> void:
		video_refreshes += 1

	func _core_key(code: int, down: bool, _character: int = 0) -> void:
		if model != null:
			model.on_core_key(code, down)
		sent.append([code, down])


var _spawned: Array = []


func _ready() -> void:
	suite_tag = "c128"
	get_tree().create_timer(150.0).timeout.connect(func() -> void:
		print("[c128] FAIL  timed out")
		get_tree().quit(1))
	_registry()
	await _keys()
	await _system()
	await _saved_tower()
	await _brick()
	await _mouse()
	_library()
	await _c64_on_c128()
	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _ids(rows: Array) -> Array:
	return rows.map(func(r: Dictionary) -> String: return str(r.get("id", "")))


func _card(systemid: String) -> Array:
	return SpawnCatalog.items_for(systemid).map(func(i: Dictionary) -> String: return str(i.get("spawn", "")))


# ── registry/ ─────────────────────────────────────────────────────────────────

func _registry() -> void:
	_eq(_ids(SystemModelRegistry.rows_for(SYS)), [MODEL_ID], "registry/the C128's rows: the flat case, and no tower")
	_eq(str(SystemModelRegistry.resolve("", SYS).get("id", "")), MODEL_ID, "registry/the flat 128 is its default")
	_eq(SystemModelRegistry.current_id("pc_tower", SYS), MODEL_ID, "registry/a saved C128's tower is now the flat 128")
	_ok(SystemModelRegistry.platform_of(MODEL_ID) == SYS and SystemModelRegistry.row_for(MODEL_ID).get("label", "") == "Commodore 128"
			and bool(SystemModelRegistry.row_for(MODEL_ID).get("yields", false)),
		"registry/\"Commodore 128\", yielding to a mod's")
	var owner := "t.c128"
	var err := SystemModelRegistry.register_mod_row("t.c128:flat",
		{"platform": SYS, "label": "C128", "script": "res://Scripts/Objects/system_models/c128_flat_model.gd"}, owner)
	_eq(err, "", "registry/a mod's C128 registers")
	_eq(_ids(SystemModelRegistry.rows_for(SYS)), ["t.c128:flat"], "registry/a mod's C128 replaces the flat case")
	_eq(str(PowerProfiles.for_machine("t.c128:flat", SYS).get("plug", "")), "c128_power_plug",
		"registry/and inherits the square 5-pin supply")
	SystemModelRegistry.drop_mod(owner)
	_eq(_ids(SystemModelRegistry.rows_for(SYS)), [MODEL_ID], "registry/the mod gone, the flat case is the default again")
	var power := PowerProfiles.for_machine(MODEL_ID, SYS)
	_ok(str(power.get("inlet", "")) == "dc" and str(power.get("plug", "")) == "c128_power_plug"
			and PowerBrickCatalog.for_machine(MODEL_ID, SYS).has("c128_power_supply"),
		"registry/its supply: the Commodore 128 Power Supply, its square DIN in a DC inlet", str(power))
	_ok(Connectors.LABELS.has("c128_power_plug") and Connectors.LABELS.has("c128_av_plug") and Connectors.LABELS.has("c128_rgbi_plug"),
		"registry/its plugs have names")
	_eq(CoreRecommendations.core_for(SYS), "vice_x128", "registry/vice_x128 is its core")
	_ok(BiosBoot.boots_with_no_content("vice_x128", SYS) and BiosBoot.can_boot_empty("vice_x128", SYS),
		"registry/and starts to BASIC with nothing in it")
	var card := _card(SYS)
	_ok(not card.has("vga_cable") and not card.has("dvi_cable") and not card.has("trs_cable")
			and not card.has("retro_keyboard") and not card.has("retro_mouse"),
		"registry/the card offers none of the tower's leads, no keyboard, no PC mouse", str(card))
	_ok(card.has("c1351_mouse") and _card("c64").has("c1351_mouse") and not _card("vic20").has("c1351_mouse"),
		"registry/the 1351 mouse is on the 128's card and the 64's", str(card))
	_ok(card.has("c128_av_cable") and not card.has("composite_cable") and not card.has("mono_composite_cable")
			and ScenePersistence.LEAD_SCENES.has("c128_av_cable"),
		"registry/the card's lead is the 128's A/V Cable (the DIN), not the generic Composite Cable", str(card))
	_eq(ForcedCoreOptions.vice_c128_video("vice_x128", true, SYS), {"vice_c128_video_output": "VDC"},
		"registry/40/80 down: x128 starts on the VDC")
	_eq(ForcedCoreOptions.vice_c128_video("vice_x128", false, SYS), {"vice_c128_video_output": "VICII"},
		"registry/40/80 up: x128 starts on the VIC-II")
	_ok(ForcedCoreOptions.vice_c128_video("vice_x128", true, "c64") == {"vice_c128_video_output": "VICII"}
			and ForcedCoreOptions.vice_c128_video("vice_x64sc", true, SYS).is_empty(),
		"registry/a C64 game (go64) is the VIC-II whatever the cap; no other core is told")
	# The systems tab names each by its core's systemname (libretro-core-info: ep128emu's and
	# x128's, set to the full names), never a bare "128" / "C128".
	var cdb := CoreInfoDatabase.new()
	cdb.load_from_project()
	_ok(cdb._base_systemname(SYS) == "Commodore 128" and cdb._base_systemname("ep128") == "Enterprise 128",
		"registry/the tab says Commodore 128 and Enterprise 128",
		"%s / %s" % [cdb._base_systemname(SYS), cdb._base_systemname("ep128")])


# ── keys/ ─────────────────────────────────────────────────────────────────────

func _depth(model: RetroSystemModelC128Flat, code: int) -> float:
	return (model.cap_of(code).position - model.cap_rest(code)).dot(PRESS.normalized())


func _top(model: RetroSystemModelC128Flat, code: int) -> Vector3:
	return model.to_local(model.cap_of(code).get_parent().global_position)


func _tap(host: HostStub, key: VRButton) -> void:
	host.sent.clear()
	key.button_pressed.emit()
	await _secs(0.3)


func _keys() -> void:
	var host := HostStub.new()
	add_child(host)
	var model := (load(SCENE) as PackedScene).instantiate() as RetroSystemModelC128Flat
	host.add_child(model)
	model.attach_to_host(host)
	host.model = model
	await _wait(3)
	var buttons := model.key_buttons()
	var codes := {}
	for b in buttons:
		codes[int(b.get_meta(&"c128_key", 0))] = b
	_eq(buttons.size(), 92, "keys/92 key zones")
	_eq(codes.size(), 92, "keys/each its own code")
	_ok(codes.has(RK_A) and codes.has(32) and codes.has(13) and codes.has(290) and codes.has(282) and codes.has(271)
			and str((codes[RK_A] as Node).name) == "KeyButton_A" and model.has_node("Keys/Key_Display4080Pivot/Key_Display4080"),
		"keys/A 97, SPACE 32, RETURN 13, F1 290 (x128's F9), ESC 282, keypad ENTER 271; caps on their pivots, the GLB's names")
	var off := 0.0
	for code: int in PIVOTS:
		off = maxf(off, _top(model, code).distance_to(PIVOTS[code]))
		off = maxf(off, (codes[code] as Node3D).position.distance_to(PIVOTS[code]))
	_ok(off < 0.0001, "keys/the caps' tops and their zones on keymap.json's pivots", "%.2f mm off" % (off * 1000.0))
	var tops_out := true
	for code: int in codes:
		var top := _top(model, code)
		tops_out = tops_out and top.y > model.deck_at(top.z) + 0.003
	_ok(tops_out, "keys/every cap's top stands out of the case")
	var a := codes[RK_A] as VRButton
	a.button_pressed.emit()
	await _secs(0.25)
	_ok(host.sent.is_empty() and absf(_depth(model, RK_A)) < 0.0002, "keys/off, A sends nothing and stays up", str(host.sent))
	host.is_powered_on = true
	a.button_pressed.emit()
	var deepest := 0.0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 400:
		await get_tree().process_frame
		deepest = maxf(deepest, _depth(model, RK_A))
	_eq(host.sent, [[RK_A, true], [RK_A, false]], "keys/on, A goes down at the core and comes up after its hold")
	_ok(absf(deepest - 0.0035) < 0.0002, "keys/the A cap went 3.5 mm down the plate's normal", "%.2f mm" % (deepest * 1000.0))
	var lock := codes[RK_SHIFT_LOCK] as VRButton
	await _tap(host, lock)
	_ok(host.sent == [[RK_SHIFT_LOCK, true]] and absf(_depth(model, RK_SHIFT_LOCK) - 0.0035) < 0.0002,
		"keys/SHIFT LOCK: a press latches it down", str(host.sent))
	await _tap(host, lock)
	_ok(host.sent == [[RK_SHIFT_LOCK, false]], "keys/SHIFT LOCK: the next press lets it up", str(host.sent))
	for code: int in [RK_CAPS]:
		var k := codes[code] as VRButton
		await _tap(host, k)
		_ok(host.sent == [[code, true], [code, false]] and model.is_toggled(code) and absf(_depth(model, code) - 0.0035) < 0.0002,
			"keys/%d: a press taps the core and the cap stays down" % code, str(host.sent))
		await _tap(host, k)
		_ok(host.sent == [[code, true], [code, false]] and not model.is_toggled(code) and absf(_depth(model, code)) < 0.0002,
			"keys/%d: the next press taps it again and the cap comes up" % code, str(host.sent))
	# 40/80 DISPLAY: a locking cap that sends no key; on, a press asks the machine to set
	# its core option (refresh_vice_c128_video), and the cap is the truth.
	var k4080 := codes[RK_4080] as VRButton
	await _tap(host, k4080)
	_ok(host.sent.is_empty() and model.display_80_down() and absf(_depth(model, RK_4080) - 0.0035) < 0.0002
			and host.video_refreshes == 1,
		"keys/40/80: a press puts the cap down, sends no F7 and has the machine set its option", str(host.sent))
	host._core_key(RK_4080, true)
	host._core_key(RK_4080, false)
	await _secs(0.1)
	_ok(model.display_80_down(), "keys/40/80 ignores an F7 that reaches the core from elsewhere: the cap is the truth")
	host.is_powered_on = false
	await _tap(host, k4080)
	_ok(not model.display_80_down() and host.sent.is_empty() and absf(_depth(model, RK_4080)) < 0.0002,
		"keys/40/80 off: a press only moves the cap")
	host.is_powered_on = true
	await _tap(host, k4080)
	await _tap(host, codes[RK_CAPS] as VRButton)
	# The top row's UP: the arrow at the core, its own cap moving, not CRSR's.
	var up := codes[RK_UP + RetroSystemModelC128Flat.TWIN] as VRButton
	up.button_pressed.emit()
	var up_deep := 0.0
	var crsr_deep := 0.0
	t0 = Time.get_ticks_msec()
	host.sent.clear()
	while Time.get_ticks_msec() - t0 < 300:
		await get_tree().process_frame
		up_deep = maxf(up_deep, _depth(model, RK_UP + RetroSystemModelC128Flat.TWIN))
	_ok(host.sent.has([RK_UP, false]) and up_deep > 0.003, "keys/the top row's UP sends RETROK UP and moves its own cap", str(host.sent))
	var down := codes[274 + RetroSystemModelC128Flat.TWIN] as VRButton
	down.button_pressed.emit()
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 300:
		await get_tree().process_frame
		crsr_deep = maxf(crsr_deep, _depth(model, 274))
	_ok(crsr_deep < 0.0002, "keys/its DOWN leaves CRSR's own key where it is", "%.2f mm" % (crsr_deep * 1000.0))
	# A key let go while its cap is still going down comes back up (a started tween
	# takes no new steps; the wedge starts a new one).
	model.call("_show_key", RK_A, true)
	await get_tree().process_frame
	model.call("_show_key", RK_A, false)
	await _secs(0.25)
	_ok(model.cap_of(RK_A).position.is_equal_approx(model.cap_rest(RK_A)),
		"keys/a key let go mid-press comes back up", "%.2f mm" % (_depth(model, RK_A) * 1000.0))
	model.on_power_off()
	await _secs(0.2)
	_ok(not model.is_toggled(RK_CAPS) and model.display_80_down() and absf(_depth(model, RK_4080) - 0.0035) < 0.0002,
		"keys/off, CAPS LOCK comes back up and 40/80 DISPLAY stays down")
	host.queue_free()
	await _wait(2)


# ── system/ ───────────────────────────────────────────────────────────────────

func _cart_rom(rom: String) -> RetroCartridge:
	var cart := CART_SCENE.instantiate() as RetroCartridge
	cart.systemid = SYS
	cart.rom_path = rom
	cart.game_label = "Game"
	cart.position = Vector3(_spawned.size() * 0.3, 3, 0)
	cart.freeze = true
	add_child(cart)
	_spawned.append(cart)
	await _wait(10)
	return cart


func _spawn(model_id: String) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = SYS
	sys.model_id = model_id
	sys.position = Vector3(0, 1, 0)
	sys.freeze = true
	add_child(sys)
	_spawned.append(sys)
	await _wait(30)
	return sys


func _system() -> void:
	var sys := await _spawn("")
	var model := sys.get_model() as RetroSystemModelC128Flat
	_ok(model != null, "system/a commodore_c128 spawned with no model id wears the flat 128", str(sys.get_model()))
	if model == null:
		await _clear()
		return
	# POWER is a rocker on the right side that stays where it is thrown, its upper half in
	# for ON (2026-12-17: it was the push button, sinking and springing back).
	var rocker := model.power_rocker()
	var off_lean := RockerChecks.lean(model, rocker, Vector3.RIGHT, Vector3.UP)
	model.on_power_on()
	var on_lean := RockerChecks.lean(model, rocker, Vector3.RIGHT, Vector3.UP)
	model.on_power_off()
	_ok(rocker != null and off_lean < -0.0003 and on_lean > 0.0003 and not rocker.is_on(),
		"system/POWER is a rocker: its upper half out at OFF, in at ON", "lean %.2f / %.2f mm" % [off_lean * 1000.0, on_lean * 1000.0])
	if rocker != null:
		rocker.toggled.disconnect(model._on_power_rocker_toggled)
		_ok(RockerChecks.poke_on_half(model, rocker, Vector3.RIGHT, Vector3.UP),
			"system/a fingertip pushing its upper half in throws it ON")
		rocker.set_on(false, false)
		rocker.toggled.connect(model._on_power_rocker_toggled)
	else:
		_ok(false, "system/a fingertip pushing its upper half in throws it ON", "no rocker")
	var wrong: Array = []
	for n: String in ANCHORS:
		var m := model.get_node_or_null(n) as Node3D
		if m == null or not m.position.is_equal_approx(ANCHORS[n]):
			wrong.append(n)
	_ok(wrong.is_empty(), "system/its markers are the GLB's empties, at their places", str(wrong))
	_ok(model.port_count_is_fixed() and model.get_controller_port_count() == 2, "system/two CONTROL PORTs")
	var crt := await _cart_rom("/roms/c128/Game.crt")
	var tap := await _cart_rom("/roms/c128/Game.tap")
	var d71 := await _cart_rom("/roms/c128/Game.d71")
	var d81 := await _cart_rom("/roms/c128/Game.d81")
	_ok(d71.media_kind == MediaForm.KIND_FLOPPY_525 and d81.media_kind == MediaForm.KIND_FLOPPY and tap.media_kind == MediaForm.KIND_TAPE,
		"system/a .d71 is the 5.25 in disk, a .d81 the 3.5 in one, a .tap a tape")
	_ok(sys.accepts_media(crt) and not sys.accepts_media(tap) and not sys.accepts_media(d71) and not sys.accepts_media(d81),
		"system/the expansion port takes the cartridge and refuses the tape and the disks")
	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	slot.pick_up_object(crt)
	await _wait(20)
	var b := sys.global_basis.inverse() * crt.global_basis
	var at := sys.to_local(crt.global_position)
	_ok(sys.get_snapped_cartridge() == crt and b.z.dot(Vector3.UP) > 0.999 and (-b.y).dot(Vector3.BACK) > 0.999
			and at.distance_to(model.cartridge_middle()) < 0.001 and at.z < RetroSystemModelC128Flat.BACK_Z,
		"system/a seated cartridge lies label up, its edge into the back along +Z, sticking out", str(at))
	sys.build_lead_sockets()
	for pair: Array in [["cbm_serial", "SerialAnchor"], ["cbm_cassette", "CassetteAnchor"]]:
		var socket := sys.lead_socket(str(pair[0]))
		var anchor := model.get_node_or_null(str(pair[1])) as Node3D
		_ok(socket != null and anchor != null and socket.global_position.distance_to(anchor.global_position) < 0.0005
				and socket.global_basis.z.dot(-sys.global_basis.z) > 0.999,
			"system/the %s socket on %s, facing out of the back" % pair)
	var zones_ok := true
	for i in 2:
		var zone := sys.get_node("ControllerPort%d" % (i + 1)) as XRToolsSnapZone
		var zb := sys.global_basis.inverse() * zone.global_basis
		zones_ok = zones_ok and zone.enabled and sys.to_local(zone.global_position).is_equal_approx(ANCHORS["ControlPort%dAnchor" % (i + 1)]) \
			and (-zb.z).dot(Vector3.LEFT) > 0.999
	_ok(zones_ok and Connectors.controller_port_of(SYS) == "de9_controller",
		"system/both CONTROL PORTs on the right end, DE-9s, a plug going in along -X")
	var inlet: DcPort = null
	for n in sys.find_children("*", "Port", true, false):
		if n is DcPort:
			inlet = n as DcPort
	_ok(inlet != null and inlet.connector == "c128_power_plug"
			and sys.to_local(inlet.global_position).distance_to(ANCHORS["PowerAnchor"]) < 0.01
			and inlet.global_basis.z.dot(sys.global_basis.x) > 0.99,
		"system/its DC inlet takes the square 5-pin plug, in POWER on the right end facing out",
		str(sys.to_local(inlet.global_position)) if inlet != null else "none")
	var av := sys.get_node_or_null("AvMultiOut") as MultiAvPort
	var av_ok := av != null and av.connector == "c128_av_plug" \
		and sys.to_local(av.global_position).distance_to(ANCHORS["VideoAnchor"]) < 0.0005 \
		and av.global_basis.z.dot(-sys.global_basis.z) > 0.999 and av.global_basis.y.dot(-sys.global_basis.y) > 0.999
	var stray := 0
	for p: Node in sys.find_children("*", "RcaPort", true, false):
		if p != av:
			stray += 1
	_ok(av_ok and stray == 0, "system/video and mono audio leave by the 8-pin VIDEO DIN, no phono jacks",
		"%s, %d phonos" % [str(av.connector) if av != null else "none", stray])
	# The A/V lead's DIN seats in it, key up.
	var lead := (load("res://Scenes/Objects/cables/c128_av_cable.tscn") as PackedScene).instantiate()
	add_child(lead)
	_spawned.append(lead)
	await _wait(5)
	var din := lead.get_node("PlugA0") as RcaPlug
	_ok(din.is_in_group("c128_av_plug") and not din.is_in_group(Connectors.PHONO) and lead.has_node("PlugB1"),
		"system/the 128's A/V Cable: the DIN at the computer, two phonos at the set")
	if av != null:
		din.freeze = false
		av.pick_up_object(din)
		await _wait(20)
		var db := sys.global_basis.inverse() * din.global_basis
		_ok(av.picked_up_object == din and db.z.dot(Vector3.BACK) > 0.99 and db.y.dot(Vector3.UP) > 0.99,
			"system/its DIN seats in VIDEO, in along +Z, key up", "%s %s" % [db.z, db.y])
	# The POWER lamp: a small red LED, its glow tuned by the NES's rule.
	var lit: float = model.get("_power_light_energy")
	var glow := model.get("_power_light_glow") as OmniLight3D
	_ok(lit <= 2.0 and (glow == null or glow.light_energy <= lit * RetroSystemModel.LED_STANDOFF * RetroSystemModel.LED_STANDOFF * 1.01),
		"system/the POWER lamp lit is a small LED (emission %.2f, glow peak on the case at most that)" % lit,
		str(glow.light_energy) if glow != null else "no glow")
	# Its 40/80 DISPLAY cap is what x128 starts on, and the cap survives power-off.
	_eq(str(sys.all_forced_options("vice_x128").get("vice_c128_video_output", "")), "VICII", "system/40/80 up: forced VICII")
	model.set_display_80(true)
	_eq(str(sys.all_forced_options("vice_x128").get("vice_c128_video_output", "")), "VDC", "system/40/80 down: forced VDC")
	model.on_power_off()
	_ok(model.display_80_down() and sys.c128_display_80(), "system/the 40/80 cap survives power-off")
	var reset := sys.get_node_or_null("ResetButton") as VRButton
	_ok(reset != null and reset.visible and sys.to_local(reset.global_position).distance_to(ANCHORS["ResetButtonPivot"]) < 0.002,
		"system/RESET on the right end is live", str(sys.to_local(reset.global_position)) if reset != null else "none")
	await _clear()


## The 310416 brick drawn as itself, and its square 5-pin plug.
func _brick() -> void:
	var brick := (load("res://Scenes/Objects/power/power_brick.tscn") as PackedScene).instantiate() as PowerBrick
	brick.brick_id = "c128_power_supply"
	brick.variant = "usa"
	add_child(brick)
	_spawned.append(brick)
	await _wait(5)
	var body := brick.get_node("Body/Box") as MeshInstance3D
	var box := body.get_aabb() if body != null else AABB()
	_ok(body != null and body.mesh.get_surface_count() >= 4 and (box.size - Vector3(0.1058, 0.0826, 0.1904)).length() < 0.003,
		"brick/the 310416 is drawn as itself (shell, grooves, vents, grommets, feet), 104.8 x 82.6 x 190.4",
		str(box.size))
	# The 310416's plug model (PowerBrickCatalog plug_model: commodore/c128/psu `plug`'s clean chain).
	var model := brick.dc_plug.get_node_or_null("Model") as Node3D
	var pb := ApplianceModel.node_bounds(model, brick.dc_plug) if model != null else AABB()
	_ok(brick.dc_plug.connector == "c128_power_plug" and model != null and model.visible
			and not (brick.dc_plug.get_node("PlugTip") as Node3D).visible and absf(pb.size.x - 0.015) < 0.0005
			and absf(pb.size.y - 0.015) < 0.0005 and absf(pb.end.z - 0.008) < 0.0008 and pb.position.z < -0.025,
		"brick/its plug is the square 5-pin DIN's model: the 15 mm hood, the skirt 8 out, the relief behind", str(pb))
	var sys := await _spawn("")
	var inlet: DcPort = null
	for n in sys.find_children("*", "Port", true, false):
		if n is DcPort:
			inlet = n as DcPort
	if inlet != null:
		brick.dc_plug.freeze = false
		inlet.pick_up_object(brick.dc_plug)
		await _wait(20)
		var b := sys.global_basis.inverse() * brick.dc_plug.global_basis
		_ok(inlet.picked_up_object == brick.dc_plug and b.z.dot(Vector3.LEFT) > 0.99,
			"brick/the plug seats in POWER, going in along -X", str(b.z))
	else:
		_ok(false, "brick/the plug seats in POWER", "no inlet")
	await _clear()


## A room saved with the PC tower for a C128 (before 2026-12-12) comes back as the flat
## 128, and the machine takes its id (so its supply and next save agree).
func _saved_tower() -> void:
	var sys := await _spawn("pc_tower")
	_ok(sys.model_id == MODEL_ID and sys.get_model() is RetroSystemModelC128Flat,
		"saved/a tower saved for a C128 is the flat 128 now", "%s %s" % [sys.model_id, sys.get_model()])
	var power := PowerProfiles.for_machine(sys.model_id, sys.systemid)
	_eq(str(power.get("plug", "")), "c128_power_plug", "saved/with its own supply")
	await _clear()


# ── mouse/ ─────────────────────────────────────────────────────────────────────

func _mouse() -> void:
	var mouse := (load(MOUSE_SCENE) as PackedScene).instantiate()
	mouse.set("freeze", true)
	add_child(mouse)
	_spawned.append(mouse)
	await _wait(5)
	_ok(mouse is C1351Mouse and mouse is RetroMouse and Connectors.of(mouse) == "de9_controller",
		"mouse/the 1351 is a mouse for the DE-9 CONTROL PORT", Connectors.of(mouse))
	var col := mouse.get_node("CollisionShape3D") as CollisionShape3D
	_ok(col != null and ((col.shape as BoxShape3D).size - Vector3(0.0667, 0.0254, 0.1259)).length() < 0.0005
			and mouse.has_node("MouseVisual/CableAttachPoint") and mouse.find_child("LeftButton", true, false) != null
			and mouse.find_child("RightButton", true, false) != null,
		"mouse/at the real mouse's size, its two buttons and its cord's exit where a mod finds them")
	var plug: ControllerPlug = null
	for i in 60:
		plug = mouse.get("_cable_plug") as ControllerPlug
		if plug != null:
			break
		await get_tree().process_frame
	var model_mesh := plug.get_node_or_null("PlugModel") as MeshInstance3D if plug != null else null
	var pbox := model_mesh.get_aabb() if model_mesh != null else AABB()
	_ok(model_mesh != null and absf(pbox.end.z - 0.006) < 0.0005 and pbox.size.x > 0.023 and pbox.size.x < 0.026
			and absf(plug.cable_anchor.z + 0.03365) < 0.0005,
		"mouse/its plug is the 1351's DE-9: the D 6 out, the 24 mm hood, the cord out of the relief", str(pbox))
	var c128 := await _spawn("")
	var snes := SYSTEM_SCENE.instantiate() as RetroSystem
	snes.systemid = "snes"
	snes.position = Vector3(3, 1, 0)
	snes.freeze = true
	add_child(snes)
	_spawned.append(snes)
	await _wait(30)
	var c128_ports := c128.get("_ports") as SystemPorts
	var snes_ports := snes.get("_ports") as SystemPorts
	_ok(plug != null and Connectors.of(plug) == "de9_controller" and c128_ports != null and snes_ports != null
			and c128_ports.accepts_plug(plug) and not snes_ports.accepts_plug(plug),
		"mouse/its plug fits the DE-9 CONTROL PORT and is refused by a Super NES's port")
	_eq(ForcedCoreOptions.vice_mouse("vice_x128", 0), {"vice_joyport_type": "3", "vice_joyport": "1"},
		"mouse/in CONTROL PORT 1 VICE is told a 1351 is in port 1")
	_ok(ForcedCoreOptions.vice_mouse("vice_x64sc", 1).get("vice_joyport", "") == "2"
			and ForcedCoreOptions.vice_mouse("vice_x128", -1).is_empty() and ForcedCoreOptions.vice_mouse("snes9x", 0).is_empty(),
		"mouse/port 2 on the 64 too; nothing pinned with none plugged in, or on another core")
	await _clear()


# ── library/ ──────────────────────────────────────────────────────────────────

const C128_KINDS := {
	MediaForm.KIND_CART: ["crt", "bin"],
	MediaForm.KIND_TAPE: ["tap", "t64"],
	MediaForm.KIND_FLOPPY_525: ["d64", "d71", "g64", "g71", "nib", "nbz", "x64", "prg", "p00", "d80", "d82", "g41"],
	MediaForm.KIND_FLOPPY: ["d81"],
}


func _library() -> void:
	var wrong: Array = []
	for kind: String in C128_KINDS:
		for ext: String in C128_KINDS[kind]:
			if MediaForm.kind_for(SYS, "/roms/c128/Game." + ext) != kind:
				wrong.append("%s=%s" % [ext, MediaForm.kind_for(SYS, "/roms/c128/Game." + ext)])
	_ok(wrong.is_empty(), "library/every C128 extension is its medium: cartridge, tape, 5.25 in or 3.5 in disk", str(wrong))
	var chips_none := true
	for sid: String in ["c64", "vic20", SYS]:
		chips_none = chips_none and MediaForm.row_kind(sid, "ue1").is_empty() and MediaForm.row_kind(sid, "ud7").is_empty()
	_ok(chips_none, "library/a VIC-20 ROM chip (.ue1, .ud7) is no medium on any Commodore")
	var chip := "Commodore VIC-20 - 901486-01 (USA).ue1"
	_ok(not RommPlatforms.belongs_in("c64", "", chip) and not RommPlatforms.belongs_in("vic20", "", chip)
			and not RommPlatforms.belongs_in(SYS, "c64", chip),
		"library/so RomM's chip dumps are offered as games on none of their pages")
	var tagged := ["QIX (USA) (C128).nib", "GEOS 128 2.0 (USA, Europe) (C128-GEOS) (Side 1).nib",
		"Data Manager 128 (USA, Europe) (C128-Program) (Side 1).nib"]
	var routed_ok := true
	for n: String in tagged:
		routed_ok = routed_ok and not RommPlatforms.belongs_in("c64", "", n) and RommPlatforms.belongs_in(SYS, "c64", n) \
			and RommPlatforms.routed_systemid("c64", n) == SYS
	_ok(routed_ok, "library/a c64 platform's \"(C128\" files are the C128's, not the 64's")
	var plain := "Impossible Mission (USA).crt"
	_ok(RommPlatforms.belongs_in("c64", "", plain) and not RommPlatforms.belongs_in(SYS, "c64", plain)
			and RommPlatforms.belongs_in(SYS, "", "Ultima V (USA).d64"),
		"library/its untagged files stay the 64's; a real c128 platform's are all the C128's")
	var c64p := {"id": 40, "slug": "c64", "name": "Commodore C64/128/MAX", "rom_count": 5028}
	var only := RommPlatforms.collapse_by_systemid(RommPlatforms.partition([c64p])["mapped"])["platforms"] as Dictionary
	var routed: Dictionary = only.get(SYS, {})
	_ok(int(routed.get("id", 0)) == 40 and str(routed.get("routed_from", "")) == "c64"
			and RommCatalog.routed_from(SYS, 40, only) == "c64" and RommCatalog.routed_from("c64", 40, only) == "",
		"library/a server with no c128 platform fills the C128's library from its c64 one", str(routed))
	var c128p := {"id": 41, "slug": "c128", "name": "Commodore 128", "rom_count": 12}
	var both := RommPlatforms.collapse_by_systemid(RommPlatforms.partition([c64p, c128p])["mapped"])["platforms"] as Dictionary
	_ok(int((both[SYS] as Dictionary).get("id", 0)) == 41 and not (both[SYS] as Dictionary).has("routed_from")
			and RommCatalog.routed_from(SYS, 41, both) == "" and RommCatalog.routed_from(SYS, 40, both) == "c64",
		"library/a real c128 platform stays the C128's own")
	var lines := {}
	var n := 1
	for name: String in tagged + [plain, chip, "Paradroid (Europe).tap"]:
		lines[n] = JSON.stringify({"id": n, "fs_name": name})
		n += 1
	var for_c64 := lines.duplicate()
	var for_c128 := lines.duplicate()
	_ok(RommCatalog.drop_unbelonging(for_c64, "c64", "") == 4 and for_c64.size() == 2
			and RommCatalog.drop_unbelonging(for_c128, SYS, "c64") == 3 and for_c128.size() == 3,
		"library/a sync keeps each library's own rows: 2 for the 64, the 3 tagged for the 128")


# ── c64/ ──────────────────────────────────────────────────────────────────────

func _c64_cart(rom: String) -> RetroCartridge:
	var cart := CART_SCENE.instantiate() as RetroCartridge
	cart.systemid = "c64"
	cart.rom_path = rom
	cart.game_label = "Game"
	cart.position = Vector3(_spawned.size() * 0.3, 3, 0)
	cart.freeze = true
	add_child(cart)
	_spawned.append(cart)
	await _wait(10)
	return cart


func _c64_on_c128() -> void:
	_eq(ForcedCoreOptions.vice_go64("vice_x128", "c64"), {"vice_c128_go64": "enabled"}, "c64/a 64 game on x128 goes 64")
	_ok(ForcedCoreOptions.vice_go64("vice_x128", SYS) == {"vice_c128_go64": "disabled"}
			and ForcedCoreOptions.vice_go64("vice_x64sc", "c64").is_empty(),
		"c64/a 128 game starts in C128 mode; no other core is told")
	var sys := await _spawn("")
	_ok(str(sys.all_forced_options("vice_x128").get("vice_c128_go64", "")) == "disabled",
		"c64/an empty C128 starts in C128 mode")
	var crt := await _c64_cart("/roms/c64/Game.crt")
	var d64 := await _c64_cart("/roms/c64/Game.d64")
	_ok(sys.accepts_media(crt) and not sys.accepts_media(d64), "c64/the 64's cartridge fits the 128's expansion port")
	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	slot.pick_up_object(crt)
	await _wait(20)
	_ok(sys.get_snapped_cartridge() == crt and str(sys.all_forced_options("vice_x128").get("vice_c128_go64", "")) == "enabled",
		"c64/seated, the machine starts in its C64 mode")
	var drive := EXPANSION_SCENE.instantiate() as RetroExpansion
	drive.expansion_id = "c128_1571"
	drive.position = Vector3(2, 1, 0)
	add_child(drive)
	_spawned.append(drive)
	await _wait(10)
	var d81 := await _c64_cart("/roms/c64/Game.d81")
	_ok(bool(drive.call("_accepts_media", d64)) and not bool(drive.call("_accepts_media", d81))
			and not bool(drive.call("_accepts_media", crt)),
		"c64/the 1571 takes the 64's 5.25 in disk (not its 3.5 in one, not a cartridge)")
	await _clear()


func _clear() -> void:
	for n: Variant in _spawned:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_spawned.clear()
	await _wait(5)
