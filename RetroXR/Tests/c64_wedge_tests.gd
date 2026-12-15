## The Commodore 64's primitive wedge (c64_wedge, RetroSystemModelC64Wedge).
##
##     "$godot" --headless --path RetroXR res://Tests/c64_wedge_tests.tscn
##
## registry/ the wedge is the 64's only shipped model (the PC tower is not offered);
##           a mod's own C64 row replaces it; a room saved with a tower for a 64 gets
##           the wedge (RETIRED_ON); another computer keeps the tower; its supply is
##           the 7-pin brick; the card offers none of the tower's video leads.
## keys/     66 key zones, each its own RETROK code; a key sends nothing to a machine
##           that is off, its down and up to one that is on; every key's cap goes 4 mm
##           down the plate's normal and back, whoever pressed it; SHIFT LOCK latches,
##           and power off lets it go; builtin_keyboard.
## system/   a RetroSystem spawned as a c64 wears it: the port takes a cartridge and
##           refuses a tape and a disk, a cartridge seats label up going in along +Z,
##           the Datasette's and the 1541's sockets are on their anchors facing out of
##           the back, CONTROL PORT 1 and 2 on the right side and no third, the DC
##           inlet in POWER's DIN facing +X.
##
## Exits 0 when everything passes, 1 otherwise.
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 54
const SCENE := "res://Scenes/Objects/system_models/c64_wedge.tscn"
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const RockerChecks := preload("res://Tests/power_rocker_checks.gd")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const MODEL_ID := "c64_wedge"
const RK_A := 97
const RK_B := 98
const RK_SHIFT_LOCK := 301


## Stands in for the RetroSystem: whether it is on, and what reaches its core.
class HostStub extends Node3D:
	var is_powered_on := false
	var sent: Array = []

	func _core_key(code: int, down: bool, _character: int = 0) -> void:
		sent.append([code, down])


var _spawned: Array = []


func _ready() -> void:
	suite_tag = "c64w"
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[c64w] FAIL  timed out")
		get_tree().quit(1))
	_registry()
	_library_match()
	await _keys()
	await _system()
	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


## A RomM file finds its own downloaded file, never another medium's of the same name: the
## .nib row showed, and launched, Frogger's .crt (both "Frogger (USA, Europe)").
func _library_match() -> void:
	var crt := {"path": "c64/Frogger (USA, Europe).crt", "label": "Frogger (USA, Europe)"}
	var d64 := {"path": "c64/Viking Raider (USA, Europe).d64", "label": "Viking Raider (USA, Europe)"}
	var local := {
		MediaForm.match_key("c64", "Frogger (USA, Europe)", "crt"): crt,
		MediaForm.match_key("c64", "Viking Raider (USA, Europe)", "d64"): d64,
	}
	var stem := "frogger (usa, europe)"
	_eq(SpawnMenuSpawnView._local_for("c64", local, stem, "crt"), crt, "match/the .crt row finds the .crt")
	_eq(SpawnMenuSpawnView._local_for("c64", local, stem, "nib"), {}, "match/the .nib row does not take the .crt")
	_eq(SpawnMenuSpawnView._local_for("c64", local, stem, "bin"), crt, "match/a .bin row is a cartridge: it may")
	_eq(SpawnMenuSpawnView._local_for("c64", local, "viking raider (usa, europe)", "crt"), {}, "match/a cart row does not take the .d64")
	_eq(SpawnMenuSpawnView._local_for("c64", local, stem, "zip"), crt, "match/a .zip names no medium: it takes the file of its name")
	_eq(SpawnMenuSpawnView._local_for("snes", {"mario": crt}, "mario", "sfc"), crt, "match/a system of one medium keys by name as before")


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _ids(rows: Array) -> Array:
	return rows.map(func(r: Dictionary) -> String: return str(r.get("id", "")))


# ── registry/ ─────────────────────────────────────────────────────────────────

func _registry() -> void:
	var ids := _ids(SystemModelRegistry.rows_for("c64"))
	_eq(ids, [MODEL_ID], "registry/the 64's rows: the wedge, and no tower")
	_eq(str(SystemModelRegistry.resolve("", "c64").get("id", "")), MODEL_ID, "registry/the wedge is the 64's default")
	_eq(str(SystemModelRegistry.resolve("", "amiga").get("id", "")), "pc_tower", "registry/another computer keeps the tower")
	# A room saved with the tower for a 64: the wedge, and the machine adopts its id.
	_eq(SystemModelRegistry.current_id("pc_tower", "c64"), MODEL_ID, "registry/a saved 64's tower is now its wedge")
	_eq(str(SystemModelRegistry.resolve("pc_tower", "c64").get("id", "")), MODEL_ID, "registry/and resolves to it")
	_eq(SystemModelRegistry.current_id("pc_tower", "dos"), "pc_modular", "registry/a DOS tower uses the modular PC")
	var card: Array = SpawnCatalog.items_for("c64").map(func(i: Dictionary) -> String: return str(i.get("spawn", "")))
	_ok(not card.has("vga_cable") and not card.has("dvi_cable") and not card.has("trs_cable"),
		"registry/the 64's card offers none of the tower's leads", str(card))
	# The wedge IS the keyboard, and the machine takes no PC mouse.
	_ok(not card.has("retro_keyboard") and not card.has("retro_mouse"),
		"registry/the 64's card offers no keyboard or mouse", str(card))
	var dos_card: Array = SpawnCatalog.items_for("dos").map(func(i: Dictionary) -> String: return str(i.get("spawn", "")))
	_ok(dos_card.has("retro_keyboard") and dos_card.has("retro_mouse"),
		"registry/another computer's card keeps them", str(dos_card))
	_ok(SystemModelRegistry.stand_in_ids().has(MODEL_ID) and SystemModelRegistry.platform_of(MODEL_ID) == "c64",
		"registry/a stand-in of the 64's own, warmed at boot")
	# A mod's own C64 (xenu.c64's breadbin) goes before it.
	var owner := "t.c64w"
	var err := SystemModelRegistry.register_mod_row("t.c64w:breadbin",
		{"platform": "c64", "label": "Breadbin", "script": "res://Scripts/Objects/system_models/c64_wedge_model.gd"}, owner)
	_eq(err, "", "registry/a mod's C64 registers")
	_eq(_ids(SystemModelRegistry.rows_for("c64")), ["t.c64w:breadbin"],
		"registry/a mod's C64 replaces the wedge")
	_eq(SystemModelRegistry.current_id("pc_tower", "c64"), "t.c64w:breadbin", "registry/a saved 64's tower is then the mod's")
	_eq(str(SystemModelRegistry.resolve("", "c64").get("id", "")), "t.c64w:breadbin", "registry/so an empty model id is the mod's")
	# The mod's model takes the wedge's supply under its own (PowerProfiles._base_for).
	_eq(str(PowerProfiles.for_machine("t.c64w:breadbin", "c64").get("plug", "")), "c64_power_plug",
		"registry/and inherits the 64's 7-pin supply")
	SystemModelRegistry.drop_mod(owner)
	_eq(_ids(SystemModelRegistry.rows_for("c64")), [MODEL_ID], "registry/the mod gone, the wedge is the default again")
	var power := PowerProfiles.for_machine(MODEL_ID, "c64")
	var brick := PowerBrickCatalog.row(str(power.get("brick", "")))
	_ok(str(power.get("inlet", "")) == "dc" and str(brick.get("dc_plug", "")) == "c64_power_plug"
			and PowerBrickCatalog.for_machine(MODEL_ID, "c64").has("c64_power_supply"),
		"registry/its supply: the 64's brick, on its card, its 7-pin DIN in a DC inlet", str(power))


# ── keys/ ─────────────────────────────────────────────────────────────────────

func _depth(model: RetroSystemModelC64Wedge, code: int) -> float:
	var cap := model.cap_of(code)
	return (cap.position - model.cap_rest(code)).dot(RetroSystemModelC64Wedge.PRESS_DIR.normalized())


func _keys() -> void:
	var host := HostStub.new()
	add_child(host)
	var model := (load(SCENE) as PackedScene).instantiate() as RetroSystemModelC64Wedge
	host.add_child(model)
	model.attach_to_host(host)
	await _wait(3)
	var buttons := model.key_buttons()
	var codes := {}
	for b in buttons:
		codes[int(b.get_meta(&"c64_key", 0))] = b
	_eq(buttons.size(), 66, "keys/66 key zones")
	_eq(codes.size(), 66, "keys/each its own RETROK code")
	_ok(codes.has(RK_A) and codes.has(32) and codes.has(13) and codes.has(282) and codes.has(RK_SHIFT_LOCK)
			and str((codes[RK_A] as Node).name) == "KeyButton_A" and str((codes[32] as Node).name) == "KeyButton_Space",
		"keys/A is 97, SPACE 32, RETURN 13, F1 282, SHIFT LOCK 301")
	var caps := {}
	for code: int in codes:
		var cap := model.cap_of(code)
		if cap != null:
			caps[cap] = true
	_eq(caps.size(), 66, "keys/each key a cap node of its own")
	_ok(model.builtin_keyboard(), "keys/the computer is its own keyboard (builtin_keyboard)")

	# Off: nothing reaches the core, and the cap stays up.
	var a := codes[RK_A] as VRButton
	a.button_pressed.emit()
	await _secs(0.25)
	_ok(host.sent.is_empty() and absf(_depth(model, RK_A)) < 0.0002, "keys/off, A sends nothing and stays up", str(host.sent))
	# On: down, held at least KEY_MIN_HOLD, then up; the cap 4 mm down meanwhile.
	host.is_powered_on = true
	a.button_pressed.emit()
	var deepest := 0.0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 400:
		await get_tree().process_frame
		deepest = maxf(deepest, _depth(model, RK_A))
	_eq(host.sent, [[RK_A, true], [RK_A, false]], "keys/on, A goes down at the core and comes up after its hold")
	_ok(absf(deepest - 0.004) < 0.0002, "keys/the A cap went 4 mm down the plate's normal", "%.2f mm" % (deepest * 1000.0))
	await _secs(0.15)
	_ok(absf(_depth(model, RK_A)) < 0.0002 and model.cap_of(RK_A).position.is_equal_approx(model.cap_rest(RK_A)),
		"keys/and came back to rest")
	# From anywhere else (a bound keyboard, the game's): on_core_key moves the cap only.
	host.sent.clear()
	model.on_core_key(RK_B, true)
	await _secs(0.12)
	var down_b := _depth(model, RK_B)
	model.on_core_key(RK_B, false)
	await _secs(0.12)
	_ok(absf(down_b - 0.004) < 0.0002 and absf(_depth(model, RK_B)) < 0.0002 and host.sent.is_empty(),
		"keys/a key from elsewhere moves B's cap 4 mm and back, and sends nothing", "%.2f mm" % (down_b * 1000.0))
	# SHIFT LOCK latches: one press down, the next up.
	var lock := codes[RK_SHIFT_LOCK] as VRButton
	lock.button_pressed.emit()
	await _secs(0.3)
	var latched := _depth(model, RK_SHIFT_LOCK)
	_ok(host.sent == [[RK_SHIFT_LOCK, true]] and absf(latched - 0.004) < 0.0002,
		"keys/SHIFT LOCK: a press latches it down, and it stays", str(host.sent))
	lock.button_pressed.emit()
	await _secs(0.3)
	_ok(host.sent == [[RK_SHIFT_LOCK, true], [RK_SHIFT_LOCK, false]] and absf(_depth(model, RK_SHIFT_LOCK)) < 0.0002,
		"keys/SHIFT LOCK: the next press lets it up", str(host.sent))
	# Power off lets a latched key go: a core that never sees the key-up holds it.
	host.sent.clear()
	lock.button_pressed.emit()
	model.on_power_off()
	_eq(host.sent, [[RK_SHIFT_LOCK, true], [RK_SHIFT_LOCK, false]], "keys/power off lets SHIFT LOCK go")
	host.queue_free()
	await _wait(2)


# ── system/ ───────────────────────────────────────────────────────────────────

func _cart_rom(rom: String) -> RetroCartridge:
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


func _system() -> void:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = "c64"
	sys.position = Vector3(0, 1, 0)
	sys.freeze = true
	add_child(sys)
	_spawned.append(sys)
	await _wait(30)
	var model := sys.get_model() as RetroSystemModelC64Wedge
	_ok(model != null, "system/a c64 spawned with no model id wears the wedge", str(sys.get_model()))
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
	_ok(model.port_count_is_fixed() and model.get_controller_port_count() == 2, "system/two CONTROL PORTs, whatever SystemInfo says")
	# Media: a cartridge only.
	var crt := await _cart_rom("/roms/c64/Game.crt")
	var tap := await _cart_rom("/roms/c64/Game.tap")
	var d64 := await _cart_rom("/roms/c64/Game.d64")
	_ok(sys.accepts_media(crt) and not sys.accepts_media(tap) and not sys.accepts_media(d64),
		"system/the expansion port takes the cartridge and refuses the tape and the disk")
	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	slot.pick_up_object(crt)
	await _wait(20)
	var b := sys.global_basis.inverse() * crt.global_basis
	var at := sys.to_local(crt.global_position)
	_ok(sys.get_snapped_cartridge() == crt and b.z.dot(Vector3.UP) > 0.999 and (-b.y).dot(Vector3.BACK) > 0.999,
		"system/a seated cartridge lies label up, its edge into the back along +Z", "%s %s" % [b.z, -b.y])
	_ok(at.distance_to(model.cartridge_middle()) < 0.001 and at.z < -RetroSystemModelC64Wedge.HD,
		"system/at the back right, sticking out of the expansion port", str(at))
	_ok(model.get_cartridge_insert_direction().dot(sys.global_basis.z) > 0.999, "system/the insert direction is +Z")
	# The units' sockets.
	sys.build_lead_sockets()
	for pair: Array in [["cbm_serial", "SerialAnchor"], ["cbm_cassette", "CassetteAnchor"]]:
		var socket := sys.lead_socket(str(pair[0]))
		var anchor := model.get_node_or_null(str(pair[1])) as Node3D
		_ok(socket != null and anchor != null and socket.global_position.distance_to(anchor.global_position) < 0.0005
				and socket.global_basis.z.dot(-sys.global_basis.z) > 0.999 and socket.global_basis.y.dot(sys.global_basis.y) > 0.999,
			"system/the %s socket on %s, facing out of the back, key up" % pair)
	# CONTROL PORT 1 and 2 on the right side; no third.
	for i in 2:
		var zone := sys.get_node("ControllerPort%d" % (i + 1)) as XRToolsSnapZone
		var zb := sys.global_basis.inverse() * zone.global_basis
		_ok(zone.enabled and zone.visible and sys.to_local(zone.global_position).is_equal_approx(RetroSystemModelC64Wedge.PORT_ANCHORS[i])
				and (-zb.z).dot(Vector3.LEFT) > 0.999,
			"system/CONTROL PORT %d on the right side, a plug going in along -X" % (i + 1))
	var third := sys.get_node_or_null("ControllerPort3") as XRToolsSnapZone
	_ok(third == null or not third.enabled, "system/and no third port")
	_eq(Connectors.controller_port_of("c64"), "de9_controller", "system/its ports take the Atari DE-9 family")
	# POWER: the 7-pin DIN on the right side.
	var inlet: DcPort = null
	for n in sys.find_children("*", "Port", true, false):
		if n is DcPort:
			inlet = n as DcPort
	_ok(inlet != null and inlet.connector == "c64_power_plug"
			and sys.to_local(inlet.global_position).distance_to(RetroSystemModelC64Wedge.POWER_ANCHOR) < 0.01
			and inlet.global_basis.z.dot(sys.global_basis.x) > 0.99,
		"system/its DC inlet takes the 7-pin plug, in POWER on the right side facing out",
		str(sys.to_local(inlet.global_position)) if inlet != null else "none")
	# A/V: the 8-pin DIN on the back; the card's lead is the game's A/V Cable with that
	# DIN at the computer and phonos at the set, not the generic Composite Cable.
	var av := sys.get_node_or_null("AvMultiOut") as MultiAvPort
	var stray := sys.find_children("*", "RcaPort", true, false).filter(func(p: Node) -> bool: return p != av)
	_ok(av != null and av.connector == "c64_av_plug" and stray.is_empty()
			and av.global_basis.z.dot(-sys.global_basis.z) > 0.999,
		"system/video and audio leave by the 8-pin A/V DIN on the back, no phono jacks",
		"%s, %d phonos" % [str(av.connector) if av != null else "none", stray.size()])
	var card: Array = SpawnCatalog.items_for("c64").map(func(i: Dictionary) -> String: return str(i.get("spawn", "")))
	_ok(card.has("c64_av_cable") and not card.has("composite_cable") and ScenePersistence.LEAD_SCENES.has("c64_av_cable"),
		"system/the card's lead is the 64's A/V Cable, not the Composite Cable", str(card))
	# The POWER lamp: a small red LED, its glow tuned by the NES's rule.
	var lit: float = model.get("_power_light_energy")
	var glow := model.get("_power_light_glow") as OmniLight3D
	_ok(lit <= 3.0 and (glow == null or glow.light_energy <= lit * RetroSystemModel.LED_STANDOFF * RetroSystemModel.LED_STANDOFF * 1.01),
		"system/the POWER lamp is a small LED (emission %.2f, glow peak at most that)" % lit,
		str(glow.light_energy) if glow != null else "no glow")
	await _clear()


func _clear() -> void:
	for n: Variant in _spawned:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_spawned.clear()
	await _wait(5)
