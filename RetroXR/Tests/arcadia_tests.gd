## The Arcadia 2001 in primitives (arcadia2001_primitive): console, its two wired keypads, overlay,
## cartridge, adapter.
##
##     "$godot" --headless --path RetroXR res://Tests/arcadia_tests.tscn
##
## registry/  its row yields to a mod's; its adapter; what its card lists.
## case/      sizes, POWER and RESET, the RF lead alone, the channel switch, the DC jack.
## keys/      SELECT, OPTION and START go down on player 1's pad.
## slot/      a cartridge through the doors, standing at its depth.
## pads/      one in each well, wired on; what each key sends; an overlay over the keys.
## save/      a room with all of it comes back.
extends "res://Tests/stand_in_suite.gd"

const EXPECTED_CASES := 29
const ROOM := "__arcadia_tests"
const MODEL := "arcadia2001_primitive"
const OVERLAY_SCENE := preload("res://Scenes/Objects/peripherals/arcadia_overlay.tscn")


func _ready() -> void:
	_begin("arcadia", "arcadia")
	_registry()
	await _case()
	await _saved_room()
	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


func _registry() -> void:
	var row: Dictionary = SystemModelRegistry._ROWS[MODEL]
	_ok(bool(row.get("yields")) and SystemModelRegistry.serves(MODEL, platform), "registry/the platform's stand-in, yielding to a mod's")
	_eq(str(PowerBrickCatalog.row("arcadia2001_ac_adapter").get("dc_plug")), "barrel_5_5x2_1", "registry/its adapter has its plug")
	var spawns := SpawnCatalog.items_for(platform).map(func(i: Dictionary) -> String: return str(i.get("spawn", "")))
	_ok(["arcadia_overlay", "atari_switch_box", "transformer_300_75", "coax_cable"].all(func(s: String) -> bool: return s in spawns), "registry/its card lists the overlay and what takes its TV cord to a set", str(spawns))
	_ok(not (SpawnCatalog.PRIMITIVE_CONTROLLER in spawns) and not ("composite_cable" in spawns), "registry/and no pad or composite lead: none fits", str(spawns))


func _case() -> void:
	var sys := await _spawn()
	var model := sys.get_model() as RetroSystemModelArcadia2001
	_ok(model != null, "case/an Arcadia wears its own case", str(sys.get_model()))
	if model == null:
		return
	var shell := model.get_node("Shell") as Node3D
	var box := bounds(shell)
	_ok((box.size - Vector3(295.4, 62.0, 181.1)).abs().length() < 6.0, "case/at its size, 295 x 181 mm", str(box))
	_ok(triangles(shell) < 6000, "case/few enough triangles", str(triangles(shell)))
	var off := []
	for row: Array in [["PowerButton", 31.45], ["ResetButton", -36.8]]:
		var btn := sys.get_node(str(row[0])) as VRButton
		if not btn.visible or absf(btn.position.x * 1000.0 - float(row[1])) > 1.0 or absf(btn.position.z * 1000.0 - 19.1) > 2.0:
			off.append([row[0], btn.position])
	_ok(off.is_empty(), "case/POWER and RESET are its own keys", str(off))
	var rf := sys.find_child("RfOut", true, false) as RcaPort
	_ok(rf != null and rf.rf_feed and model.av_port_channels().size() == 1 and not model.captive_rf_lead().is_empty(), "case/its picture leaves by a TV cord, RF alone", str(rf))
	_eq([model.get_rf_channel(), model.rf_channel_options()], [3, [3, 4]], "case/on channel 3")
	model.set_rf_channel(4)
	await _wait(3)
	var knob := model.find_child("ChannelSwitch", true, false) as Node3D
	_ok(model.get_rf_channel() == 4 and absf(model.to_local(knob.global_position).x * 1000.0 + 0.4) < 0.3, "case/the switch slides to 4", str(model.to_local(knob.global_position)))
	model.set_rf_channel(3)
	_ok(model.get_node_or_null("DCInPort") != null and sys.find_children("*", "", true, false).any(func(n: Node) -> bool: return str(n.get("connector")) == "barrel_5_5x2_1"), "case/12 V DC in")

	# The keypads.
	var pads := sys.captive_controllers()
	_eq(pads.map(func(p: Node) -> String: return str(p.get("side"))), ["left", "right"], "pads/two, wired on")
	if pads.size() < 2:
		return
	await _secs(1.0)
	var away := []
	for i in 2:
		var pad := pads[i] as Node3D
		var want := (sys.global_transform * model.transform) * model.captive_controller_rests()[i]
		if pad.global_position.distance_to(want.origin) > 0.003 or pad.global_basis.z.normalized().dot(want.basis.z) < 0.999:
			away.append([i, pad.global_position, want.origin])
	_ok(away.is_empty(), "pads/one lying in each well", str(away))
	var first := pads[0] as Arcadia2001Pad
	var anim := first.get("_anim") as ControlAnimator
	_eq([anim.buttons.size(), anim.dpad.is_empty()], [14, false], "pads/twelve keys, two ACTION buttons and the disc to move")
	_ok(triangles(first.get_node("Model")) < 6000, "pads/few enough triangles", str(triangles(first.get_node("Model"))))
	anim.stick_press = 0.5
	# Each of the stick's eight ways presses one key and no other.
	var wrong := []
	for key: String in Arcadia2001Pad.KEYS:
		var push: Vector2 = Arcadia2001Pad.KEYS[key][1]
		if push == Vector2.ZERO:
			continue
		var down := []
		for e: Dictionary in anim.buttons:
			if e.has("stick_dir") and push.normalized().dot(e["stick_dir"]) > 0.5:
				down.append(str((e["node"] as Node).name))
		if down != ["Key_" + key]:
			wrong.append([key, down])
	_ok(wrong.is_empty(), "pads/the right stick's way presses the key the core reads", str(wrong))
	var size := bounds(first.get_node("Model") as Node3D).size
	_ok((size - Vector3(71.8, 51.3, 155.3)).abs().length() < 5.0, "pads/at their size", str(size))
	await _shoot("arc_front", Vector3(0, 1.03, 0), Vector3(-0.15, 1.42, 0.62))
	await _shoot("arc_back", Vector3(0, 1.03, -0.05), Vector3(0.12, 1.35, -0.66), 34.0)
	await _shoot("arc_plate", Vector3(0, 1.05, 0.02), Vector3(0.0, 1.3, 0.25))

	# The console's keys.
	for row: Array in [["Button_Select", ControllerBindings.JOYPAD_SELECT], ["Button_Option", ControllerBindings.JOYPAD_L], ["Button_Start", ControllerBindings.JOYPAD_START]]:
		model.press_key(str(row[0]))
		await _wait(2)
		_eq([first.external_buttons(), (pads[1] as AnimatedController).external_buttons()], [1 << int(row[1]), 0], "keys/%s goes down on the left pad alone" % str(row[0]).trim_prefix("Button_").to_upper())
		await _secs(0.3)
	_eq([first.external_buttons(), model.is_processing()], [0, false], "keys/and comes up again, nothing left running")

	# The slot.
	var cart := await _game("Cat Trax (USA).bin")
	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	slot.pick_up_object(cart)
	await _secs(0.6)
	var foot := sys.to_local(cart.global_position).y * 1000.0 - 97.6 * 0.5
	_ok(absf(foot - 34.2) < 1.0 and cart.global_basis.y.normalized().dot(Vector3.UP) > 0.999 and cart.global_basis.z.normalized().dot(sys.global_basis.z) > 0.999, "slot/a cartridge stands in it, its foot on the edge", str(foot))
	var door := model.find_child("SlotDoorFront", true, false) as MeshInstance3D
	_ok((door.global_transform * Vector3(0.0, 0.0, -0.011)).y < (door.global_transform * Vector3.ZERO).y - 0.009, "slot/the doors give way")
	await _shoot("arc_cart", Vector3(0, 1.06, -0.02), Vector3(-0.25, 1.4, 0.5))
	slot.drop_object()
	await _secs(0.4)
	_ok(absf(rad_to_deg((model.find_child("SlotDoorFrontPivot", true, false) as Node3D).rotation.x)) < 0.5, "slot/and shut behind it")

	# The overlay.
	var overlay := await _thing(OVERLAY_SCENE) as SystemCard
	var over := first.get_node("OverlaySeat") as XRToolsSnapZone
	over.pick_up_object(overlay)
	await _secs(0.4)
	var strip := (overlay.get_node("PointerArea/CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	_ok(overlay.is_seated() and overlay.global_basis.z.normalized().dot(first.global_basis.y.normalized()) > 0.999 and strip.size.y < 0.01, "pads/an overlay lies over the keys, taken by its top edge", str(strip.size))
	await _shoot("arc_pad", first.global_position, first.global_position + Vector3(-0.1, 0.25, 0.3))
	await _clear()


func _saved_room() -> void:
	var ground := _floor()
	var sys := await _spawn()
	var pads := sys.captive_controllers()
	(sys.get_node("CartridgeSlot") as XRToolsSnapZone).pick_up_object(await _game("Escape (USA).bin"))
	((pads[1] as Node).get_node("OverlaySeat") as XRToolsSnapZone).pick_up_object(await _thing(OVERLAY_SCENE))
	(sys.get_model() as RetroSystemModelArcadia2001).set_rf_channel(4)
	await _secs(0.5)
	await _save_and_load(ROOM)
	var back := _loaded(func(n: Node) -> bool: return n is RetroSystem) as RetroSystem
	_ok(back != null and back.get_model() is RetroSystemModelArcadia2001 and back.captive_controllers().size() == 2, "save/the console and its two keypads, once each",
		str(get_tree().get_nodes_in_group("spawned").filter(func(n: Node) -> bool: return n is Arcadia2001Pad and not n.is_queued_for_deletion())))
	_ok(back != null and (back.get_node("CartridgeSlot") as XRToolsSnapZone).has_snapped_object() and back.get_model().get_rf_channel() == 4, "save/its cartridge and its channel")
	var card := _loaded(func(n: Node) -> bool: return n is SystemCard) as SystemCard
	_ok(card != null and card.is_seated(), "save/the overlay on the right keypad", str(card))
	await _clear()
	ground.queue_free()
	_forget(ROOM)
