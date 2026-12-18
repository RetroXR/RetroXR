## The Commodore VIC-20's primitive wedge (vic20_wedge, RetroSystemModelVic20Wedge,
## the C64 wedge with the VIC-20 CR's numbers).
##
##     "$godot" --headless --path RetroXR res://Tests/vic20_wedge_tests.tscn
##
## registry/ the wedge is the VIC-20's only shipped model (no PC tower); a mod's own
##           VIC-20 replaces it; a room saved with a tower for a VIC-20 gets the wedge;
##           its supply is the C64's 7-pin brick; the card offers none of the tower's
##           video leads.
## keys/     66 key zones at the VIC-20's own heights (keymap.json), each its own RETROK
##           code; a key sends nothing to a machine that is off, its down and up to one
##           that is on; the cap goes 4 mm down the 7.7-degree plate's normal; SHIFT LOCK
##           latches.
## system/   a RetroSystem spawned as a vic20 wears it: the port takes a cartridge and
##           refuses a tape and a disk, a cartridge seats label up going in along +Z,
##           the Datasette's and the 1541's sockets on their anchors, ONE control port on
##           the right side, the DC inlet in POWER's DIN, the A/V DIN on the back; a
##           saved tower comes back as the wedge.
##
## Exits 0 when everything passes, 1 otherwise.
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 43
const SCENE := "res://Scenes/Objects/system_models/vic20_wedge.tscn"
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const RockerChecks := preload("res://Tests/power_rocker_checks.gd")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const MODEL_ID := "vic20_wedge"
const RK_A := 97
const RK_SHIFT_LOCK := 301
## The plate's normal and a few keys' tops (commodore/vic20/console exports/keymap.json, m).
const PRESS := Vector3(0.0, -0.99098, -0.13399)
const PIVOTS := {97: Vector3(-0.1446, 0.06783, 0.025078), 32: Vector3(-0.0565, 0.0545, 0.061722),
	49: Vector3(-0.1589, 0.074996, -0.0124), 288: Vector3(0.1554, 0.065922, 0.044043)}
## The README's empties (m).
const ANCHORS := {"ControlPort1Anchor": Vector3(0.199, 0.0185, -0.0073), "PowerAnchor": Vector3(0.1986, 0.0211, -0.0732),
	"CartridgeAnchor": Vector3(0.0887, 0.0178, -0.091), "AVAnchor": Vector3(-0.0007, 0.0217, -0.099),
	"SerialAnchor": Vector3(-0.0303, 0.0217, -0.099), "CassetteAnchor": Vector3(-0.0755, 0.008715, -0.1005)}


## Stands in for the RetroSystem: whether it is on, and what reaches its core.
class HostStub extends Node3D:
	var is_powered_on := false
	var sent: Array = []

	func _core_key(code: int, down: bool, _character: int = 0) -> void:
		sent.append([code, down])


var _spawned: Array = []


func _ready() -> void:
	suite_tag = "vic20w"
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[vic20w] FAIL  timed out")
		get_tree().quit(1))
	_registry()
	await _keys()
	await _system()
	await _saved_tower()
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
	_eq(_ids(SystemModelRegistry.rows_for("vic20")), [MODEL_ID], "registry/the VIC-20's rows: the wedge, and no tower")
	_eq(str(SystemModelRegistry.resolve("", "vic20").get("id", "")), MODEL_ID, "registry/the wedge is the VIC-20's default")
	_eq(SystemModelRegistry.current_id("pc_tower", "vic20"), MODEL_ID, "registry/a saved VIC-20's tower is now its wedge")
	_ok(SystemModelRegistry.stand_in_ids().has(MODEL_ID) and SystemModelRegistry.platform_of(MODEL_ID) == "vic20"
			and SystemModelRegistry.row_for(MODEL_ID).get("label", "") == "Commodore VIC-20",
		"registry/a stand-in of the VIC-20's own, \"Commodore VIC-20\"")
	# A mod's own VIC-20 (xenu.vic20's breadbin) replaces it.
	var owner := "t.vic20w"
	var err := SystemModelRegistry.register_mod_row("t.vic20w:breadbin",
		{"platform": "vic20", "label": "Breadbin", "script": "res://Scripts/Objects/system_models/vic20_wedge_model.gd"}, owner)
	_eq(err, "", "registry/a mod's VIC-20 registers")
	_eq(_ids(SystemModelRegistry.rows_for("vic20")), ["t.vic20w:breadbin"], "registry/a mod's VIC-20 replaces the wedge")
	_eq(str(PowerProfiles.for_machine("t.vic20w:breadbin", "vic20").get("plug", "")), "c64_power_plug",
		"registry/and inherits the 7-pin supply")
	SystemModelRegistry.drop_mod(owner)
	_eq(_ids(SystemModelRegistry.rows_for("vic20")), [MODEL_ID], "registry/the mod gone, the wedge is the default again")
	var power := PowerProfiles.for_machine(MODEL_ID, "vic20")
	_ok(str(power.get("inlet", "")) == "dc" and str(power.get("plug", "")) == "c64_power_plug"
			and PowerBrickCatalog.for_machine(MODEL_ID, "vic20").has("c64_power_supply"),
		"registry/its supply: the C64's brick, on its card, its 7-pin DIN in a DC inlet", str(power))
	var card: Array = SpawnCatalog.items_for("vic20").map(func(i: Dictionary) -> String: return str(i.get("spawn", "")))
	_ok(not card.has("vga_cable") and not card.has("dvi_cable") and not card.has("trs_cable"),
		"registry/the card offers none of the tower's leads", str(card))
	# The wedge IS the keyboard, and the machine takes no PC mouse.
	_ok(not card.has("retro_keyboard") and not card.has("retro_mouse"),
		"registry/the card offers no keyboard or mouse", str(card))
	var dos_card: Array = SpawnCatalog.items_for("dos").map(func(i: Dictionary) -> String: return str(i.get("spawn", "")))
	_ok(dos_card.has("retro_keyboard") and dos_card.has("retro_mouse"),
		"registry/another computer's card keeps them", str(dos_card))


# ── keys/ ─────────────────────────────────────────────────────────────────────

func _depth(model: RetroSystemModelVic20Wedge, code: int) -> float:
	return (model.cap_of(code).position - model.cap_rest(code)).dot(PRESS.normalized())


func _keys() -> void:
	var host := HostStub.new()
	add_child(host)
	var model := (load(SCENE) as PackedScene).instantiate() as RetroSystemModelVic20Wedge
	host.add_child(model)
	model.attach_to_host(host)
	await _wait(3)
	var buttons := model.key_buttons()
	var codes := {}
	for b in buttons:
		codes[int(b.get_meta(&"vic20_key", 0))] = b
	_eq(buttons.size(), 66, "keys/66 key zones")
	_eq(codes.size(), 66, "keys/each its own RETROK code")
	_ok(codes.has(RK_A) and codes.has(32) and codes.has(13) and codes.has(282) and codes.has(RK_SHIFT_LOCK)
			and str((codes[RK_A] as Node).name) == "KeyButton_A",
		"keys/A is 97, SPACE 32, RETURN 13, F1 282, SHIFT LOCK 301")
	var off := 0.0
	for code: int in PIVOTS:
		off = maxf(off, model.cap_rest(code).distance_to(PIVOTS[code]))
	_ok(off < 0.0001, "keys/the caps' tops on keymap.json's pivots", "%.2f mm off" % (off * 1000.0))
	var tops_out := true
	for code: int in codes:
		var rest := model.cap_rest(code)
		tops_out = tops_out and rest.y > model.top_at(rest.z) - model.key_well_depth + 0.001
	_ok(tops_out, "keys/every cap's top stands out of the keyboard's well")
	# Off: nothing reaches the core.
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
	_ok(absf(deepest - 0.004) < 0.0002, "keys/the A cap went 4 mm down the 7.7-degree plate's normal", "%.2f mm" % (deepest * 1000.0))
	await _secs(0.15)
	_ok(model.cap_of(RK_A).position.is_equal_approx(model.cap_rest(RK_A)), "keys/and came back to rest")
	host.sent.clear()
	var lock := codes[RK_SHIFT_LOCK] as VRButton
	lock.button_pressed.emit()
	await _secs(0.3)
	_ok(host.sent == [[RK_SHIFT_LOCK, true]] and absf(_depth(model, RK_SHIFT_LOCK) - 0.004) < 0.0002,
		"keys/SHIFT LOCK: a press latches it down", str(host.sent))
	lock.button_pressed.emit()
	await _secs(0.3)
	_ok(host.sent == [[RK_SHIFT_LOCK, true], [RK_SHIFT_LOCK, false]], "keys/SHIFT LOCK: the next press lets it up", str(host.sent))
	host.queue_free()
	await _wait(2)


# ── system/ ───────────────────────────────────────────────────────────────────

func _cart_rom(rom: String) -> RetroCartridge:
	var cart := CART_SCENE.instantiate() as RetroCartridge
	cart.systemid = "vic20"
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
	sys.systemid = "vic20"
	sys.model_id = model_id
	sys.position = Vector3(0, 1, 0)
	sys.freeze = true
	add_child(sys)
	_spawned.append(sys)
	await _wait(30)
	return sys


func _system() -> void:
	var sys := await _spawn("")
	var model := sys.get_model() as RetroSystemModelVic20Wedge
	_ok(model != null, "system/a vic20 spawned with no model id wears the wedge", str(sys.get_model()))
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
	var anchors_ok := model.get_node_or_null("ControlPort2Anchor") == null
	for n: String in ANCHORS:
		var m := model.get_node_or_null(n) as Node3D
		anchors_ok = anchors_ok and m != null and m.position.is_equal_approx(ANCHORS[n])
	_ok(anchors_ok, "system/its anchors are the README's (and xenu.vic20's), one control port's")
	_ok(model.port_count_is_fixed() and model.get_controller_port_count() == 1, "system/ONE CONTROL PORT, whatever SystemInfo says")
	var crt := await _cart_rom("/roms/vic20/Game.a0")
	var tap := await _cart_rom("/roms/vic20/Game.tap")
	var d64 := await _cart_rom("/roms/vic20/Game.d64")
	_ok(sys.accepts_media(crt) and not sys.accepts_media(tap) and not sys.accepts_media(d64),
		"system/the expansion port takes the cartridge and refuses the tape and the disk")
	var box := (crt.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	_ok(box != null and box.size.is_equal_approx(MediaForm.CART_SIZES["vic20"]), "system/a VIC-20 cartridge is the wide shell",
		str(box.size if box != null else Vector3.ZERO))
	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	slot.pick_up_object(crt)
	await _wait(20)
	var b := sys.global_basis.inverse() * crt.global_basis
	var at := sys.to_local(crt.global_position)
	_ok(sys.get_snapped_cartridge() == crt and b.z.dot(Vector3.UP) > 0.999 and (-b.y).dot(Vector3.BACK) > 0.999,
		"system/a seated cartridge lies label up, its edge into the back along +Z", "%s %s" % [b.z, -b.y])
	var size: Vector3 = MediaForm.CART_SIZES["vic20"]
	var inside := absf(at.x - 0.0897) + size.x * 0.5 < 0.0713 and at.y - size.z * 0.5 > 0.012 and at.y + size.z * 0.5 < model.seam
	_ok(at.distance_to(model.cartridge_middle()) < 0.001 and at.z < -model.hd and inside,
		"system/at the back right, sticking out of the expansion window, clear of its edges", str(at))
	sys.build_lead_sockets()
	for pair: Array in [["cbm_serial", "SerialAnchor"], ["cbm_cassette", "CassetteAnchor"]]:
		var socket := sys.lead_socket(str(pair[0]))
		var anchor := model.get_node_or_null(str(pair[1])) as Node3D
		_ok(socket != null and anchor != null and socket.global_position.distance_to(anchor.global_position) < 0.0005
				and socket.global_basis.z.dot(-sys.global_basis.z) > 0.999,
			"system/the %s socket on %s, facing out of the back" % pair)
	var zone := sys.get_node("ControllerPort1") as XRToolsSnapZone
	var zb := sys.global_basis.inverse() * zone.global_basis
	_ok(zone.enabled and zone.visible and sys.to_local(zone.global_position).is_equal_approx(ANCHORS["ControlPort1Anchor"])
			and (-zb.z).dot(Vector3.LEFT) > 0.999,
		"system/the CONTROL PORT on the right side, a plug going in along -X")
	var second := sys.get_node_or_null("ControllerPort2") as XRToolsSnapZone
	_ok(second == null or not second.enabled, "system/and no second port")
	_eq(Connectors.controller_port_of("vic20"), "de9_controller", "system/its port takes the Atari DE-9 family")
	var inlet: DcPort = null
	for n in sys.find_children("*", "Port", true, false):
		if n is DcPort:
			inlet = n as DcPort
	_ok(inlet != null and inlet.connector == "c64_power_plug"
			and sys.to_local(inlet.global_position).distance_to(ANCHORS["PowerAnchor"]) < 0.01
			and inlet.global_basis.z.dot(sys.global_basis.x) > 0.99,
		"system/its DC inlet takes the 7-pin plug, in POWER on the right side facing out",
		str(sys.to_local(inlet.global_position)) if inlet != null else "none")
	# A/V: the 5-pin DIN on the back; the card's lead is the game's A/V Cable with that
	# DIN at the computer and phonos at the set, not the generic Composite Cable.
	var av := sys.get_node_or_null("AvMultiOut") as MultiAvPort
	var stray := sys.find_children("*", "RcaPort", true, false).filter(func(p: Node) -> bool: return p != av)
	_ok(av != null and av.connector == "vic20_av_plug" and stray.is_empty()
			and av.global_basis.z.dot(-sys.global_basis.z) > 0.999,
		"system/video and audio leave by the 5-pin A/V DIN on the back, no phono jacks",
		"%s, %d phonos" % [str(av.connector) if av != null else "none", stray.size()])
	var card: Array = SpawnCatalog.items_for("vic20").map(func(i: Dictionary) -> String: return str(i.get("spawn", "")))
	_ok(card.has("vic20_av_cable") and not card.has("composite_cable") and ScenePersistence.LEAD_SCENES.has("vic20_av_cable"),
		"system/the card's lead is the VIC-20's A/V Cable, not the Composite Cable", str(card))
	# The POWER lamp: a small red LED, its glow tuned by the NES's rule.
	var lit: float = model.get("_power_light_energy")
	var glow := model.get("_power_light_glow") as OmniLight3D
	_ok(lit <= 3.0 and (glow == null or glow.light_energy <= lit * RetroSystemModel.LED_STANDOFF * RetroSystemModel.LED_STANDOFF * 1.01),
		"system/the POWER lamp is a small LED (emission %.2f, glow peak at most that)" % lit,
		str(glow.light_energy) if glow != null else "no glow")
	await _clear()


## A room saved with the PC tower for a VIC-20 (before 2026-12-10) comes back as the
## wedge, and the machine takes the wedge's id (so its supply and next save agree).
func _saved_tower() -> void:
	var sys := await _spawn("pc_tower")
	_ok(sys.model_id == MODEL_ID and sys.get_model() is RetroSystemModelVic20Wedge,
		"saved/a tower saved for a VIC-20 is the wedge now", "%s %s" % [sys.model_id, sys.get_model()])
	var power := PowerProfiles.for_machine(sys.model_id, sys.systemid)
	_eq(str(power.get("plug", "")), "c64_power_plug", "saved/with the wedge's supply")
	await _clear()


func _clear() -> void:
	for n: Variant in _spawned:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_spawned.clear()
	await _wait(5)
