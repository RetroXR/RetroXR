## The Vectrex in primitives (vectrex_primitive) and what goes with it: the control panel, a screen
## overlay, the light pen, the 3-D Imager with its color wheel, the carrying case.
##
##     "$godot" --headless --path RetroXR res://Tests/vectrex_tests.tscn
##
## registry/  the platform's only model, yielding to a mod's; its cord, its card, no lead on it.
## system/    its sizes, its one knob (off, on, volume), RESET, no video output, the slot, the ports.
## panel/     what the core is sent by it; how it folds into the bay.
## overlay/   the art of the game in the slot, laid over the picture or coloring it.
## gear/      the pen and the Imager send nothing; the wheel on its shaft and its button.
## case/      the console stands in it on its floor.
## save/      a room with all of it comes back as it was.
##
## Exits 0 when everything passes, 1 otherwise.
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 49
const ROOM := "__vectrex_tests"
const VX := "vectrex"
const MODEL := "vectrex_primitive"
const MM := 0.001
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const STAND_SCENE := preload("res://Scenes/Objects/stands/console_stand.tscn")
const PANEL_SCENE := preload("res://Scenes/Objects/controllers/gce/vectrex_control_panel.tscn")
const PEN_SCENE := preload("res://Scenes/Objects/peripherals/vectrex/vectrex_light_pen.tscn")
const IMAGER_SCENE := preload("res://Scenes/Objects/peripherals/vectrex/vectrex_imager.tscn")
const WHEEL_SCENE := preload("res://Scenes/Objects/peripherals/vectrex/vectrex_imager_wheel.tscn")
const OVERLAY_SCENE := preload("res://Scenes/Objects/peripherals/vectrex/vectrex_overlay.tscn")

var _spawned: Array = []


func _ready() -> void:
	suite_tag = "vectrex"
	get_tree().create_timer(200.0).timeout.connect(func() -> void:
		print("[vectrex] FAIL  timed out")
		get_tree().quit(1))
	_registry()
	await _system()
	await _panel()
	await _overlay()
	await _gear()
	await _case()
	await _saved_room()
	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _put(obj: Node3D, at: Vector3) -> Node3D:
	obj.position = at
	obj.set("freeze", true)
	add_child(obj)
	obj.add_to_group("spawned")
	_spawned.append(obj)
	await _wait(25)
	return obj


func _spawn(at := Vector3(0, 1, 0)) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = VX
	return await _put(sys, at) as RetroSystem


func _game(file := "A.vec") -> RetroCartridge:
	var cart := CART_SCENE.instantiate() as RetroCartridge
	cart.systemid = VX
	cart.rom_path = "/roms/vectrex/" + file
	cart.game_label = file
	return await _put(cart, Vector3(3, 3, 0)) as RetroCartridge


func _clear() -> void:
	for n: Variant in _spawned:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_spawned.clear()
	await _wait(8)


## `node`'s place in `frame`, in mm.
func _mm(frame: Node3D, node: Node3D) -> Vector3:
	return frame.global_transform.affine_inverse() * node.global_position / MM


# ── registry/ ─────────────────────────────────────────────────────────────────

func _registry() -> void:
	var ids := func() -> Array:
		return SystemModelRegistry.rows_for(VX).map(func(r: Dictionary) -> String: return str(r.get("id", "")))
	_eq(ids.call(), [MODEL], "registry/its own model, and no other")
	SystemModelRegistry.register_mod_row("t.vx:m", {"platform": VX, "label": "M",
		"script": "res://Scripts/Objects/system_models/vectrex_model.gd"}, "t.vx")
	_eq(ids.call(), ["t.vx:m"], "registry/a mod's own replaces it")
	SystemModelRegistry.drop_mod("t.vx")
	_eq(PowerProfiles.for_machine(MODEL, VX).get("inlet"), "cord", "registry/its mains cord does not come off")
	_eq(CoreRecommendations.core_for(VX), "vecx", "registry/its core")
	_eq(MediaDimensions.cart_size(VX), Vector3(0.0748, 0.072, 0.0214), "registry/its cartridge's size")
	var card := SpawnCatalog.items_for(VX).map(func(i: Dictionary) -> String: return str(i.get("spawn", "")))
	var wanted := ["vectrex_control_panel", "vectrex_overlay", "vectrex_light_pen", "vectrex_imager", "vectrex_imager_wheel",
		SpawnCatalog.CONSOLE_STAND_PREFIX + "vectrex_carrying_case"]
	_ok(wanted.all(func(t: String) -> bool: return card.has(t)), "registry/its card has the panel, the overlay, the pen, the Imager, its wheel and the case", str(card))
	_ok(not card.any(func(t: String) -> bool: return t.contains("av_cable") or t == "composite_cable"), "registry/and no picture lead", str(card))


# ── system/ ───────────────────────────────────────────────────────────────────

func _system() -> void:
	var sys := await _spawn()
	var model := sys.get_model() as RetroSystemModelVectrex
	_ok(model != null, "system/it wears its own case", str(sys.get_model()))
	if model == null:
		return
	var size := sys.body_aabb().size / MM
	_ok(absf(size.x - 247.6) < 2.0 and absf(size.y - 366.7) < 2.0 and absf(size.z - 292.05) < 2.0, "system/247.6 x 366.7 x 292 mm", str(size))
	_ok(model.get_builtin_screen() != null and sys.has_no_video_out() and not sys.supports_video_out_toggle() and not sys.video_out_enabled,
		"system/its screen is its only picture: no lead, and no switch for one")
	sys.set_video_out_enabled(true)
	_ok(not sys.video_out_enabled, "system/nor can a save or a peer give it one")
	_eq(sys.audio_speakers(), {"socketed": true, "left": 0, "right": 1}, "system/its own speaker always sounds")
	var knob := model.volume_knob()
	var state := model.power_slider()
	_ok(knob.value == 0.0 and state.value == 0.0 and state.is_in_group(RetroSystemModel.POWER_SWITCH_GROUP), "system/the knob rests at OFF")
	model.on_power_on()
	await _wait(3)
	_ok(knob.value > RetroSystemModelVectrex.CLICK and state.value == 1.0, "system/turned on elsewhere, the knob is turned up", str(knob.value))
	model.on_power_off()
	await _wait(3)
	_ok(knob.value == 0.0, "system/and off, back past the click", str(knob.value))
	var calls: Array = []
	state.value_changed.connect(func(v: float) -> void: calls.append(v))
	knob.set_value(0.04)
	knob.set_value(0.5)
	knob.set_value(0.9)
	_ok(calls == [1.0], "system/past the click it is switched on, once", str(calls))
	knob.set_value(0.0)
	_ok(calls == [1.0, 0.0], "system/and off at the end of its turn", str(calls))
	await _wait(3)
	# A restored room puts the knob where it was, but starts nothing.
	calls.clear()
	knob.set_meta(&"net_restore_in_progress", true)
	knob.set_value(0.7)
	knob.remove_meta(&"net_restore_in_progress")
	await _wait(3)
	_ok(calls.is_empty() and knob.value == 0.0, "system/a restored knob starts nothing", "%s %s" % [calls, knob.value])
	var reset := sys.get_node("ResetButton") as VRButton
	_ok(_mm(model, reset).distance_to(RetroSystemModelVectrex.RESET_AT) < 8.0, "system/RESET is on its cap", str(_mm(model, reset)))
	_ok(not (sys.get_node("PowerButton") as Node3D).visible, "system/no other power button")

	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	var cart := await _game()
	slot.pick_up_object(cart)
	await _secs(0.5)
	var at := _mm(model, cart)
	_ok(at.distance_to(Vector3(133.7, 50.0, -8.2)) < 0.5 and cart.global_basis.y.normalized().dot(sys.global_basis.x) > 0.999
		and cart.global_basis.z.normalized().dot(Vector3.UP) > 0.999, "system/a cartridge lies in the right side, label up", "%s %s" % [at, cart.global_basis])
	_ok(sys.forced_core_options().get("vecx_use_hw") == "Software", "system/the core draws it itself")
	_ok((sys.get_node("ControllerPort1") as XRToolsSnapZone).enabled and (sys.get_node("ControllerPort2") as XRToolsSnapZone).enabled, "system/two ports")
	await _clear()


# ── panel/ ────────────────────────────────────────────────────────────────────

func _panel() -> void:
	var a := 1 << ControllerBindings.JOYPAD_A
	var y := 1 << ControllerBindings.JOYPAD_Y
	var up := 1 << ControllerBindings.JOYPAD_UP
	var left := 1 << ControllerBindings.JOYPAD_LEFT
	var start := 1 << ControllerBindings.JOYPAD_START
	var full: int = VectrexControlPanel.ANALOG_SCALE
	_eq(VectrexControlPanel.own_frame(a | y | start, 9000, -4000, 1, 2), {"btn": a | y, "alx": 9000, "aly": -4000, "arx": 0, "ary": 0},
		"panel/its four buttons and its stick, nothing it has not")
	_eq(VectrexControlPanel.own_frame(up | left, 100, 0, 0, 0), {"btn": 0, "alx": -full, "aly": -full, "arx": 0, "ary": 0},
		"panel/a D-pad is a full push of the stick, never D-pad bits")
	_eq(VectrexControlPanel.own_frame(up, 0, 0, 20000, 5), {"btn": 0, "alx": 20000, "aly": 5, "arx": 0, "ary": 0}, "panel/the other hand's stick when its own rests")
	var sys := await _spawn()
	var model := sys.get_model() as RetroSystemModelVectrex
	var pad := await _put(PANEL_SCENE.instantiate() as Node3D, Vector3(1, 1, 0.5)) as VectrexControlPanel
	_eq((pad.get("_anim") as ControlAnimator).buttons.size(), 4, "panel/four caps that move")
	_ok(not (pad.get("_anim") as ControlAnimator).stick_l.is_empty(), "panel/and its stick")
	sys.restore_controller_plug(0, pad.get_plug())
	await _secs(0.4)
	var plug := pad.get_plug()
	_ok(sys.get("_ports").controllers[0] == pad and _mm(model, plug).distance_to(RetroSystemModelVectrex.PORT_1) < 1.0, "panel/plugged in at the 1st player's port", str(_mm(model, plug)))
	_ok(plug.global_basis.y.normalized().dot(Vector3.UP) > 0.999 and plug.global_basis.z.normalized().dot(-sys.global_basis.z) > 0.999,
		"panel/its plug wide row up, straight in", str(plug.global_basis))
	model.panel_zone().pick_up_object(pad)
	await _secs(0.4)
	var hinge := pad.get_node("HingePoint") as Node3D
	_ok(_mm(model, hinge).distance_to(RetroSystemModelVectrex.HINGE_AT) < 0.5 and pad.global_basis.y.normalized().dot(sys.global_basis.z * -1.0) > 0.99
		or pad.global_basis.y.normalized().dot(-sys.global_basis.z) > 0.99, "panel/folded into the bay on its hinge, its face inward", "%s %s" % [_mm(model, hinge), pad.global_basis.y])
	_ok(sys.get("_ports").controllers[0] == pad, "panel/its cord stays in the port")
	await _clear()


# ── overlay/ ──────────────────────────────────────────────────────────────────

func _overlay() -> void:
	var sys := await _spawn()
	var model := sys.get_model() as RetroSystemModelVectrex
	var sheet := await _put(OVERLAY_SCENE.instantiate() as Node3D, Vector3(1, 1, 0.5)) as VectrexOverlay
	_ok(sheet.label() != null and not sheet.label().visible, "overlay/bare, it is clear")
	model.overlay_zone().pick_up_object(sheet)
	await _secs(0.3)
	_ok(_mm(model, sheet).distance_to(RetroSystemModelVectrex.OVERLAY_AT) < 0.5
		and absf(rad_to_deg(sheet.global_basis.z.angle_to(sys.global_basis.z)) - RetroSystemModelVectrex.LEAN_DEG) < 0.1,
		"overlay/it lies on the frame, leaning back with it", str(_mm(model, sheet)))
	var opaque := Image.create(8, 8, false, Image.FORMAT_RGB8)
	opaque.fill(Color.WHITE)
	sheet.show_art(ImageTexture.create_from_image(opaque))
	var mat := sheet.label().get_surface_override_material(0) as StandardMaterial3D
	_ok(sheet.label().visible and mat.blend_mode == BaseMaterial3D.BLEND_MODE_MUL, "overlay/a plain scan colors the picture and hides none of it")
	var clear := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	sheet.show_art(ImageTexture.create_from_image(clear))
	mat = sheet.label().get_surface_override_material(0) as StandardMaterial3D
	_ok(mat.blend_mode == BaseMaterial3D.BLEND_MODE_MIX and mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA, "overlay/one with its own clear parts is laid over it")
	sheet.wear("/roms/vectrex/none.vec")
	_eq(sheet.rom_path, "", "overlay/a game without art leaves it as it was")
	await _clear()


# ── gear/ ─────────────────────────────────────────────────────────────────────

func _gear() -> void:
	var sys := await _spawn()
	var pen := await _put(PEN_SCENE.instantiate() as Node3D, Vector3(1, 1, 0.5)) as VectrexLightPen
	sys.restore_controller_plug(1, pen.get_plug())
	await _secs(0.4)
	_ok(sys.get("_ports").controllers[1] == pen and pen.options_choices().is_empty(), "gear/the pen plugs in at the 2nd player's port, with nothing to set")
	var imager := await _put(IMAGER_SCENE.instantiate() as Node3D, Vector3(-1, 1, 0.5)) as VectrexImager
	var wheel := await _put(WHEEL_SCENE.instantiate() as Node3D, Vector3(-1, 1.5, 0.5)) as VectrexImagerWheel
	var seat := imager.get_node(VectrexImager.WHEEL_SEAT) as XRToolsSnapZone
	seat.pick_up_object(wheel)
	await _secs(0.3)
	_ok(imager.wheel() == wheel and _mm(imager.get_node("Model"), wheel).distance_to(VectrexImager.WHEEL_AT) < 0.5, "gear/the wheel sits on the Imager's shaft", str(_mm(imager, wheel)))
	imager.wheel_button().button_pressed.emit()
	await _wait(5)
	_ok(imager.wheel() == null, "gear/and its button lets it go")
	await _clear()


# ── case/ ─────────────────────────────────────────────────────────────────────

func _stand() -> ConsoleStand:
	var stand := STAND_SCENE.instantiate() as ConsoleStand
	stand.stand_id = "vectrex_carrying_case"
	return await _put(stand, Vector3(2, 1, 0)) as ConsoleStand


func _case() -> void:
	var sys := await _spawn()
	var stand := await _stand()
	stand.restore_console(sys)
	await _secs(0.5)
	_ok(stand.seated_console() == sys, "case/the console goes in it")
	var at := _mm(stand, sys.get_model())
	_ok(at.distance_to(Vector3(0, 6, 0)) < 1.5, "case/upright on its floor, in the middle", str(at))
	var look := stand.get_node("Model")
	var hinges := look.get_children().filter(func(n: Node) -> bool: return n is VRHinge)
	_eq(hinges.size(), 3, "case/a flap and two handles to take hold of")
	var flap := look.get_node("FlapHinge") as VRHinge
	var edge := look.find_child("Flap", true, false) as MeshInstance3D
	var shut := (edge.global_transform * edge.get_aabb()).end.y
	flap.set_rotation_deg_no_signal(-90.0)
	await _wait(3)
	_ok((edge.global_transform * edge.get_aabb()).end.y > shut + 0.2, "case/its flap swings up", str((edge.global_transform * edge.get_aabb()).end.y - shut))
	await _clear()


# ── save/ ─────────────────────────────────────────────────────────────────────

func _saved_room() -> void:
	var sys := await _spawn()
	var model := sys.get_model() as RetroSystemModelVectrex
	var pad := await _put(PANEL_SCENE.instantiate() as Node3D, Vector3(1, 1, 0.5)) as VectrexControlPanel
	var sheet := await _put(OVERLAY_SCENE.instantiate() as Node3D, Vector3(1, 1.5, 0.5)) as VectrexOverlay
	sheet.rom_path = "/roms/vectrex/A.vec"
	var imager := await _put(IMAGER_SCENE.instantiate() as Node3D, Vector3(-1, 1, 0.5)) as VectrexImager
	var wheel := await _put(WHEEL_SCENE.instantiate() as Node3D, Vector3(-1, 1.5, 0.5)) as VectrexImagerWheel
	var stand := await _stand()
	sys.restore_controller_plug(0, pad.get_plug())
	sys.restore_controller_plug(1, imager.get_plug())
	(imager.get_node(VectrexImager.WHEEL_SEAT) as XRToolsSnapZone).pick_up_object(wheel)
	model.overlay_zone().pick_up_object(sheet)
	model.panel_zone().pick_up_object(pad)
	stand.restore_console(sys)
	await _secs(0.6)
	var sp := ScenePersistence.new(ROOM)
	sp.save_slot(self, "a")
	ScenePersistence.flush_pending_writes()
	await _wait(10)
	await _clear()
	sp.load_slot_async(self, "a")
	var back: Dictionary = {}
	for i in 60:
		await _secs(0.25)
		back.clear()
		for n in get_tree().get_nodes_in_group("spawned"):
			var script := n.get_script() as Script
			if script != null:
				back[script.get_global_name()] = n
		var s := back.get(&"RetroSystem") as RetroSystem
		if s != null and s.get_model() is RetroSystemModelVectrex and back.size() >= 6 \
				and (s.get_model() as RetroSystemModelVectrex).panel_zone() != null \
				and is_instance_valid((s.get_model() as RetroSystemModelVectrex).panel_zone().picked_up_object):
			break
	await _secs(1.0)
	for n in get_tree().get_nodes_in_group("spawned"):
		_spawned.append(n)
	var got := back.get(&"RetroSystem") as RetroSystem
	var m := got.get_model() as RetroSystemModelVectrex if got != null else null
	_ok(m != null and back.size() == 6, "save/all six come back", str(back.keys()))
	if m == null or back.size() < 6:
		return
	_ok(m.overlay_zone().picked_up_object == back[&"VectrexOverlay"] and (back[&"VectrexOverlay"] as VectrexOverlay).rom_path == "/roms/vectrex/A.vec",
		"save/the overlay on the screen, with its game")
	_ok(m.panel_zone().picked_up_object == back[&"VectrexControlPanel"] and got.get("_ports").controllers[0] == back[&"VectrexControlPanel"],
		"save/the panel folded in and plugged in")
	_ok(got.get("_ports").controllers[1] == back[&"VectrexImager"] and (back[&"VectrexImager"] as VectrexImager).wheel() == back[&"VectrexImagerWheel"],
		"save/the Imager in the other port, its wheel on")
	_ok((back[&"ConsoleStand"] as ConsoleStand).seated_console() == got, "save/the console in its case")
	sp.delete_slot("a")
	await _clear()
