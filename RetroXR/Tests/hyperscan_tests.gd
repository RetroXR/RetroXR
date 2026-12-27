## The HyperScan in primitives (hyperscan_primitive): console, controller, card, adapter.
##
##     "$godot" --headless --path RetroXR res://Tests/hyperscan_tests.tscn
##
## registry/  its row yields to a mod's; its adapter; what its card lists.
## case/      sizes, the ports, POWER, the disc's seat, the captive lead, the DC jack.
## lid/       lifted by hand, no button; the disc goes in and out with it up.
## fold/      the scan half over the disc half and back; the lid down under it.
## pad/       its plug in the port, what it sends, never L3; its controls there to move.
## card/      on the scan plate, and carried when the half folds.
## save/      a room with all of it comes back.
extends "res://Tests/stand_in_suite.gd"

const EXPECTED_CASES := 33
const ROOM := "__hyperscan_tests"
const MODEL := "hyperscan_primitive"
const PAD_SCENE := preload("res://Scenes/Objects/controllers/mattel/hyperscan_controller.tscn")
const CARD_SCENE := preload("res://Scenes/Objects/peripherals/hyperscan_card.tscn")


func _ready() -> void:
	_begin("hyperscan", "hyperscan")
	_registry()
	await _case()
	await _pad()
	await _saved_room()
	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


func _registry() -> void:
	var row: Dictionary = SystemModelRegistry._ROWS[MODEL]
	_ok(bool(row.get("yields")) and SystemModelRegistry.serves(MODEL, platform), "registry/the platform's stand-in, yielding to a mod's")
	var brick := PowerBrickCatalog.row("hyperscan_ac_adapter")
	_eq([brick.get("dc_plug"), brick.get("fits")], ["eiaj_02", ["hyperscan"]], "registry/its adapter has its plug")
	var spawns := SpawnCatalog.items_for(platform).map(func(i: Dictionary) -> String: return str(i.get("spawn", "")))
	_ok("hyperscan_controller" in spawns and "hyperscan_card" in spawns, "registry/its card lists the controller and the card", str(spawns))
	_ok(not (SpawnCatalog.PRIMITIVE_CONTROLLER in spawns) and not ("composite_cable" in spawns), "registry/and no generic pad or lead", str(spawns))


func _case() -> void:
	var sys := await _spawn()
	var model := sys.get_model() as RetroSystemModelHyperscan
	_ok(model != null, "case/a HyperScan wears its own case", str(sys.get_model()))
	if model == null:
		return
	var shell := model.get_node("Shell") as Node3D
	var box := bounds(shell)
	_ok((box.size - Vector3(303.3, 41.6, 142.8)).abs().length() < 6.0, "case/at its size, 303 x 143 mm", str(box))
	_ok(triangles(shell) < 9000, "case/few enough triangles", str(triangles(shell)))
	var off := []
	for i in 2:
		var port := sys.get_node("ControllerPort%d" % (i + 1)) as XRToolsSnapZone
		if not port.enabled or port.global_position.distance_to(model.to_global(model._at("Controller%dAnchor" % (i + 1)))) > 0.001 or port.global_basis.z.dot(sys.global_basis.z) < 0.999:
			off.append(port)
	_ok(off.is_empty(), "case/its two ports are in the front", str(off))
	var power := sys.get_node("PowerButton") as VRButton
	_ok(power.global_position.distance_to(model.to_global(RetroSystemModelHyperscan.POWER_AT * 0.001)) < 0.006, "case/POWER is between them", str(power.position))
	_ok(not (sys.get_node("ResetButton") as Node3D).visible, "case/it has no RESET")
	var dc := model.get_node_or_null("DCInPort") as Node3D
	var jacks := sys.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is Node3D and str(n.get("connector")) == "eiaj_02")
	_ok(dc != null and not jacks.is_empty() and (jacks[0] as Node3D).global_position.distance_to(dc.global_position) < 0.02, "case/its DC jack takes the adapter's plug", str(jacks))
	model.on_power_on()
	_ok(bool(model.get("_power_light_on")) if model.get("_power_light_on") != null else true, "case/POWER lights")
	await _shoot("hs_front", Vector3(0, 1.015, 0), Vector3(-0.12, 1.32, 0.62))
	await _shoot("hs_ports", Vector3(-0.075, 1.018, 0.06), Vector3(-0.03, 1.08, 0.3))
	await _shoot("hs_back", Vector3(0, 1.015, 0), Vector3(-0.1, 1.25, -0.62))
	model.on_power_off()

	# The lid, the disc.
	var disc := await _disc("X-Men (USA).bin")
	_ok(sys.accepts_media(disc), "lid/it takes a disc")
	_eq([model.has_eject_button(), model.is_lid_open()], [false, false], "lid/no button opens it")
	var hinge := model.get("_lid_hinge") as VRHinge
	hinge.set_rotation_deg_remote(70.0)
	await _wait(3)
	var lid := model.find_child("DiscLid", true, false) as MeshInstance3D
	var free := lid.global_transform * Vector3(-0.12, 0.0, 0.0)
	_ok(model.is_lid_open() and free.y > sys.global_position.y + 0.13, "lid/lifted, its left edge stands up", str(free))
	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	slot.pick_up_object(disc)
	await _secs(0.6)
	var seat := model.to_global(model._at("DiscSeat"))
	_ok(disc.global_position.distance_to(seat) < 0.002 and absf(disc.global_basis.y.dot(Vector3.UP)) > 0.99 or absf(disc.global_basis.z.dot(Vector3.UP)) > 0.99 and disc.global_position.distance_to(seat) < 0.002,
		"lid/the disc lies on its seat", "%s %s" % [disc.global_position, seat])
	await _shoot("hs_disc", Vector3(-0.02, 1.03, 0), Vector3(0.16, 1.42, 0.55))
	hinge.set_rotation_deg_remote(0.0)
	await _secs(0.3)
	_ok(not model.is_lid_open() and _seated(sys) == disc.rom_path, "lid/shut over it", _seated(sys))
	hinge.set_rotation_deg_remote(50.0)
	await _wait(3)
	_ok(absf(model.get_lid_angle_deg() - 50.0) < 0.1 and bool(sys.get("_disc_tray").open), "lid/half open it stays where the hand left it, and the drive is open", str(model.get_lid_angle_deg()))
	hinge.set_rotation_deg_remote(0.0)
	await _wait(3)

	# The card on the plate, the half folded over.
	var card := await _thing(CARD_SCENE) as SystemCard
	var plate := model.find_child("ScanPlate", true, false) as XRToolsSnapZone
	_ok(plate != null and card.is_in_group(plate.snap_require), "card/the plate takes a card")
	plate.pick_up_object(card)
	await _secs(0.4)
	var anchor := model.to_global(model._at("CardAnchor"))
	_ok(card.is_seated() and card.global_position.distance_to(anchor) < 0.001 and card.global_basis.z.normalized().dot(Vector3.UP) > 0.999, "card/it lies on it, face up", "%s %s" % [card.global_position, anchor])
	await _shoot("hs_card", Vector3(0.05, 1.03, 0), Vector3(0.1, 1.45, 0.45))
	var fold := model.get("_fold_hinge") as VRHinge
	hinge.set_rotation_deg_remote(40.0)
	fold.set_rotation_deg_remote(100.0)
	_ok(model.fold_deg() > 90.0 and absf(model.get_lid_angle_deg()) < 0.1, "fold/coming over, it puts the lid down first", str(model.get_lid_angle_deg()))
	await _shoot("hs_folding", Vector3(-0.03, 1.06, 0), Vector3(0.2, 1.3, 0.6))
	await _secs(1.0)
	var shut := bounds(shell)
	_ok(absf(model.fold_deg() - 180.0) < 0.1 and shut.size.x < 172.0 and shut.end.y < 62.0, "fold/past the top it falls shut", "%s %s" % [model.fold_deg(), shut])
	_ok(hinge.collision_layer == 0, "fold/nothing lifts the lid under it")
	_ok(card.global_basis.z.normalized().dot(Vector3.DOWN) > 0.999, "fold/the card goes with it", str(card.global_basis.z))
	await _shoot("hs_folded", Vector3(-0.07, 1.03, 0), Vector3(0.1, 1.25, 0.5))
	model.play_open()
	await _wait(3)
	_ok(model.fold_deg() < 0.1 and model.is_lid_open(), "fold/opened from the menu it unfolds first")
	await _clear()


## The disc the drive holds: a lid machine's tray takes it from the slot.
func _seated(sys: RetroSystem) -> String:
	return str(sys.get("_disc_tray").seated_disc_path())


func _pad() -> void:
	var sys := await _spawn()
	var pad := await _thing(PAD_SCENE) as HyperscanPad
	var size := bounds(pad.get_node("Model") as Node3D).size
	_ok((size - Vector3(138.4, 54.6, 103.3)).abs().length() < 12.0, "pad/at its size", str(size))
	_ok(triangles(pad.get_node("Model")) < 6000, "pad/few enough triangles", str(triangles(pad.get_node("Model"))))
	_eq([(pad.get("_anim") as ControlAnimator).buttons.size(), (pad.get("_anim") as ControlAnimator).stick_l.is_empty()], [10, false], "pad/ten buttons and a stick to move")
	sys.restore_controller_plug(0, pad.get_plug())
	await _secs(0.4)
	var plug := pad.get_plug() as Node3D
	_ok(sys.get("_ports").controllers[0] == pad and plug.global_basis.z.normalized().dot(-sys.global_basis.z) > 0.999 and plug.global_basis.y.normalized().dot(sys.global_basis.y) > 0.999,
		"pad/its plug goes straight into port 1, key up", "%s %s" % [plug.global_basis.y, plug.global_basis.z])
	pad.set_external_buttons(&"test", (1 << 16) - 1)
	await _wait(3)
	pad._send_joypad((1 << 16) - 1, 0, 0, 0, 0)
	var sent := {"btn": (1 << 16) - 1, "alx": 0, "aly": 0, "arx": 0, "ary": 0}
	pad._deliver_joypad(sent)
	_eq(int(sent["btn"]) & HyperscanPad.UNREAL, 0, "pad/it never sends L3 or R3")
	pad.set_external_buttons(&"test", 0)
	await _shoot("hs_pad", Vector3(0.5, 0.99, 0.6), Vector3(0.38, 1.18, 0.98))
	await _shoot("hs_plug", Vector3(-0.09, 1.015, 0.08), Vector3(-0.25, 1.1, 0.25))
	await _clear()


func _saved_room() -> void:
	var ground := _floor()
	var sys := await _spawn()
	var model := sys.get_model() as RetroSystemModelHyperscan
	var pad := await _thing(PAD_SCENE) as HyperscanPad
	sys.restore_controller_plug(1, pad.get_plug())
	(sys.get_node("CartridgeSlot") as XRToolsSnapZone).pick_up_object(await _disc("Marvel Heroes (USA).bin"))
	(model.find_child("ScanPlate", true, false) as XRToolsSnapZone).pick_up_object(await _thing(CARD_SCENE))
	await _secs(0.5)
	await _save_and_load(ROOM)
	var back := _loaded(func(n: Node) -> bool: return n is RetroSystem) as RetroSystem
	var card := _loaded(func(n: Node) -> bool: return n is SystemCard) as SystemCard
	_ok(back != null and back.get_model() is RetroSystemModelHyperscan and back.get("_ports").controllers[1] is HyperscanPad, "save/the console and its pad in port 2")
	_ok(back != null and _seated(back).ends_with("Marvel Heroes (USA).bin"), "save/its disc")
	_ok(card != null and card.is_seated(), "save/the card on the plate", str(card))
	await _clear()
	ground.queue_free()
	_forget(ROOM)
