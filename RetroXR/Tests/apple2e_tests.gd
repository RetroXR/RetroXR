## The Apple IIe in primitives (apple2e_primitive, RetroSystemModelApple2e) and its Disk II
## drives (apple2_disk2, apple2_disk2_second).
##
##     "$godot" --headless --path RetroXR res://Tests/apple2e_tests.tscn
##
## registry/ the IIe is the Apple II's only shipped model (no PC tower), a mod's own replaces
##           it, a C14 inlet, AppleWin, its disks' kinds, no keyboard on its card.
## keys/     63 key zones on keymap.json's pivots, each its own RETROK code; a press goes 3.6
##           mm down the plate's normal; CAPS LOCK latches; RESET is END.
## system/   the slot takes no medium; the drives' two sockets in the back's openings, the
##           game port, the video phono, the rocker; its sound from its own speaker.
## drives/   the boot rows: one drive its disk, two a drive list; a disk shuts the door.
##
## Exits 0 when everything passes, 1 otherwise.
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 33
const SCENE := "res://Scenes/Objects/system_models/apple2e_primitive.tscn"
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const EXPANSION_SCENE := preload("res://Scenes/Objects/expansion.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const RockerChecks := preload("res://Tests/power_rocker_checks.gd")
const SYS := "apple2"
const MODEL_ID := "apple2e_primitive"
const RK_A := 97
const RK_CAPS := 301
const PRESS := Vector3(0.0, -0.97192, -0.23531)
## apple/apple2/console exports/keymap.json and README "Empties" (m).
const PIVOTS := {27: Vector3(-0.1286, 0.095871, 0.1223), 32: Vector3(-0.0095, 0.077931, 0.1964), 279: Vector3(0.1502, 0.091418, 0.1211)}
const ANCHORS := {"VideoAnchor": Vector3(0.1353, 0.026, -0.2259), "GamePortAnchor": Vector3(0.092, 0.0242, -0.2262),
	"PowerAnchor": Vector3(-0.1002, 0.0248, -0.2266), "Drive1CordAnchor": Vector3(0.0161, 0.0604, -0.2261),
	"Drive2CordAnchor": Vector3(-0.0341, 0.0604, -0.2261), "MonitorSeat": Vector3(0.0, 0.11534, -0.102)}


class HostStub extends Node3D:
	var is_powered_on := false
	var sent: Array = []

	func _core_key(code: int, down: bool, _character: int = 0) -> void:
		sent.append([code, down])


var _spawned: Array = []


func _ready() -> void:
	suite_tag = "apple2e"
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[apple2e] FAIL  timed out")
		get_tree().quit(1))
	_registry()
	await _keys()
	await _system()
	await _drives()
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
	_eq(_ids(SystemModelRegistry.rows_for(SYS)), [MODEL_ID], "registry/the Apple II's rows: the IIe, and no tower")
	_eq(SystemModelRegistry.current_id("pc_tower", SYS), MODEL_ID, "registry/a saved Apple II's tower is now the IIe")
	var owner := "t.apple2e"
	_eq(SystemModelRegistry.register_mod_row("t.apple2e:iie", {"platform": SYS, "label": "IIe",
		"script": "res://Scripts/Objects/system_models/apple2e_model.gd"}, owner), "", "registry/a mod's IIe registers")
	_eq(_ids(SystemModelRegistry.rows_for(SYS)), ["t.apple2e:iie"], "registry/and replaces the primitive")
	SystemModelRegistry.drop_mod(owner)
	_eq(str(PowerProfiles.for_machine(MODEL_ID, SYS).get("inlet", "")), "c14", "registry/a C14 inlet, no brick")
	_eq(CoreRecommendations.core_for(SYS), "applewin", "registry/AppleWin is its core")
	_ok(MediaForm.kind_for(SYS, "a.dsk") == MediaForm.KIND_FLOPPY_525 and MediaForm.kind_for(SYS, "a.woz") == MediaForm.KIND_FLOPPY_525,
		"registry/its games are 5.25-inch disks")
	var card: Array = SpawnCatalog.items_for(SYS).map(func(i: Dictionary) -> String: return str(i.get("spawn", "")))
	_ok(not card.has("retro_keyboard") and not card.has("vga_cable") and card.has("composite_cable"),
		"registry/its card: a composite lead, no keyboard, none of the tower's leads", str(card))
	_eq(Array(ExpansionCatalog.ids_for_host(SYS)), ["apple2_disk2", "apple2_disk2_second"], "registry/its units: two Disk II drives")


# ── keys/ ─────────────────────────────────────────────────────────────────────

func _depth(model: RetroSystemModelApple2e, code: int) -> float:
	return (model.cap_of(code).position - model.cap_rest(code)).dot(PRESS.normalized())


func _keys() -> void:
	var host := HostStub.new()
	add_child(host)
	var model := (load(SCENE) as PackedScene).instantiate() as RetroSystemModelApple2e
	host.add_child(model)
	model.attach_to_host(host)
	await _wait(3)
	var codes := {}
	for b in model.key_buttons():
		codes[int(b.get_meta(&"apple2_key", 0))] = b
	_ok(model.key_buttons().size() == 63 and codes.size() == 63, "keys/63 key zones, each its own code",
		"%d zones, %d codes" % [model.key_buttons().size(), codes.size()])
	var off := 0.0
	for code: int in PIVOTS:
		off = maxf(off, model.cap_rest(code).distance_to(PIVOTS[code]))
	_ok(off < 0.0001, "keys/the caps' tops on keymap.json's pivots", "%.2f mm off" % (off * 1000.0))
	var least := INF
	for code: int in codes:
		var rest := model.cap_rest(code)
		least = minf(least, rest.y - model.top_at(rest.z))
	_ok(least > 0.002, "keys/every cap stands out of the deck", "least %.2f mm" % (least * 1000.0))
	(codes[RK_A] as VRButton).button_pressed.emit()
	await _secs(0.25)
	_ok(host.sent.is_empty(), "keys/off, A sends nothing", str(host.sent))
	host.is_powered_on = true
	(codes[RK_A] as VRButton).button_pressed.emit()
	var deepest := 0.0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 400:
		await get_tree().process_frame
		deepest = maxf(deepest, _depth(model, RK_A))
	_eq(host.sent, [[RK_A, true], [RK_A, false]], "keys/on, A goes down at the core and up again")
	_ok(absf(deepest - 0.0036) < 0.0002, "keys/the A cap went 3.6 mm down the plate's normal", "%.2f mm" % (deepest * 1000.0))
	host.sent.clear()
	(codes[RK_CAPS] as VRButton).button_pressed.emit()
	await _secs(0.3)
	_ok(host.sent == [[RK_CAPS, true]] and absf(_depth(model, RK_CAPS) - 0.0036) < 0.0002, "keys/CAPS LOCK latches down", str(host.sent))
	host.queue_free()
	await _wait(2)


# ── system/ ───────────────────────────────────────────────────────────────────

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


func _disk(rom: String) -> RetroCartridge:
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


func _system() -> void:
	var sys := await _spawn("pc_tower")
	var model := sys.get_model() as RetroSystemModelApple2e
	_ok(model != null and sys.model_id == MODEL_ID, "system/an Apple II saved as a tower wears the IIe", str(sys.get_model()))
	if model == null:
		await _clear()
		return
	var wrong: Array = []
	for n: String in ANCHORS:
		var m := model.get_node_or_null(n) as Node3D
		if m == null or not m.position.is_equal_approx(ANCHORS[n]):
			wrong.append(n)
	_ok(wrong.is_empty(), "system/its anchors are the model's", str(wrong))
	var disk := await _disk("/roms/apple2/Game.dsk")
	_ok(not sys.accepts_media(disk), "system/the computer itself takes no disk")
	sys.build_lead_sockets()
	for pair: Array in [["apple2_disk_1", "Drive1CordAnchor"], ["apple2_disk_2", "Drive2CordAnchor"]]:
		var socket := sys.lead_socket(str(pair[0]))
		var anchor := model.get_node_or_null(str(pair[1])) as Node3D
		_ok(socket != null and anchor != null and socket.global_position.distance_to(anchor.global_position) < 0.0005
				and socket.global_basis.z.dot(-sys.global_basis.z) > 0.999,
			"system/the %s socket on %s, facing out of the back" % pair)
	var zone := sys.get_node("ControllerPort1") as XRToolsSnapZone
	var zb := sys.global_basis.inverse() * zone.global_basis
	_ok(zone.enabled and sys.to_local(zone.global_position).is_equal_approx(ANCHORS["GamePortAnchor"]) and (-zb.z).dot(Vector3.BACK) > 0.999,
		"system/the game port on the back, a plug going in along +Z", "%s %s" % [sys.to_local(zone.global_position), zb.z])
	_eq(sys.controller_connector(), "apple2_controller", "system/its port is Apple's own, not the Atari family's")
	var second := sys.get_node_or_null("ControllerPort2") as XRToolsSnapZone
	_ok(second == null or not second.enabled, "system/and the only one")
	var phonos := sys.find_children("*", "RcaPort", true, false)
	_ok(phonos.size() == 1 and sys.to_local((phonos[0] as Node3D).global_position).distance_to(ANCHORS["VideoAnchor"]) < 0.001,
		"system/one phono: VIDEO", str(phonos.size()))
	var spk := model.audio_speaker_positions()
	var route := sys.audio_route()
	_ok(route.get("tv") == null and int(route["left"]) >= 0 and int(route["right"]) >= 0 and spk.size() == 2 and spk[0].y < 0.02,
		"system/with no sound lead it plays from the speaker under its case", str(route))
	var rocker := model.power_rocker()
	var off_lean := RockerChecks.lean(model, rocker, Vector3.FORWARD, Vector3.UP)
	model.on_power_on()
	var on_lean := RockerChecks.lean(model, rocker, Vector3.FORWARD, Vector3.UP)
	model.on_power_off()
	_ok(rocker != null and off_lean < -0.0003 and on_lean > 0.0003, "system/POWER is a rocker on the back, its upper half in at ON",
		"lean %.2f / %.2f mm" % [off_lean * 1000.0, on_lean * 1000.0])
	await _clear()


# ── drives/ ───────────────────────────────────────────────────────────────────

func _drives() -> void:
	_eq(ExpansionCatalog.boot_for(SYS, ["apple2_disk2"]).get("roms"), ["expansion_media:apple2_disk2"], "drives/one drive boots its disk")
	_ok(ExpansionCatalog.boot_for(SYS, ["apple2_disk2", "apple2_disk2_second"]).get("drive_list", false) == true,
		"drives/two hand the core a drive list")
	_ok(ExpansionCatalog.field_of("apple2_disk2", "swap_live") == true and ExpansionCatalog.field_of("apple2_disk2_second", "swap_live") == false,
		"drives/a disk changed in drive 1 goes in live, in drive 2 at power-on")
	var body := UnitBody.instantiate("disk_ii")
	var size := AABB()
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		size = size.merge((m.get_parent() as Node3D).transform * m.transform * m.get_aabb()) if m.get_parent() != body else size.merge(m.transform * m.get_aabb())
	var row: Vector3 = ExpansionCatalog.field_of("apple2_disk2", "size")
	_ok(absf(size.size.x - row.x) < 0.001 and absf(size.size.y - row.y) < 0.002, "drives/its body is the row's size", str(size))
	body.free()
	var unit := EXPANSION_SCENE.instantiate() as RetroExpansion
	unit.expansion_id = "apple2_disk2"
	unit.position = Vector3(0, 1, 0)
	unit.freeze = true
	add_child(unit)
	_spawned.append(unit)
	await _wait(20)
	var door := unit.find_child("DoorPivot", true, false) as Node3D
	var lamp := unit.find_child("ActivityLED", true, false) as Node3D
	_ok(door != null and lamp != null and not unit.lever_closed(), "drives/empty, its door is up", str(door))
	var disk := await _disk("/roms/apple2/Game.dsk")
	var bay := unit.find_children("*", "XRToolsSnapZone", true, false)[0] as XRToolsSnapZone
	bay.pick_up_object(disk)
	await _secs(0.5)
	_ok(unit.lever_closed(), "drives/a disk in, it shuts")
	await _clear()


func _clear() -> void:
	for n: Variant in _spawned:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_spawned.clear()
	await _wait(5)
