## RetroXR-models' unbranded consoles in the game, with what plugs into them, from every side
## (windowed) into probe_out/unbranded/. What can be checked without looking is in
## nes_ps1_body_tests and unbranded_body_tests; this is for looking.
##
##   godot --path RetroXR --resolution 320x240 --position 20,20 --disable-vsync res://DevTools/models/unbranded_render_probe.tscn -- --no-mods --part=nes
##
## --part= is nes, psx, pads (theirs, the plugs and the memory card), a2600, genesis, tower (the
## Genesis with a 32X on Sega's spacer), dreamcast or small (the Atari's controllers, the N64
## pad and the Super NES Mouse). Without --no-mods the pictures (mod_*.png) are of whatever
## installed mods dress.
extends Node3D

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const DISC_SCENE := preload("res://Scenes/Objects/media/disc.tscn")
const CARD_SCENE := preload("res://Scenes/Objects/media/memory_card.tscn")
const AV_LEAD := preload("res://Scenes/Objects/cables/composite_cable.tscn")
const NES_PAD := "res://Scenes/Objects/controllers/nes/nes_controller.tscn"
const PS1_PAD := "res://Scenes/Objects/controllers/playstation/ps1_controller.tscn"
const PS1_DUALSHOCK := "res://Scenes/Objects/controllers/playstation/ps1_dualshock.tscn"
const OUT_DIR := "res://probe_out/unbranded"
const SHOT := Vector2i(1200, 860)
const HERE := Vector3(0, 1, 0)
const CX40 := "res://Scenes/Objects/controllers/atari/atari_2600_cx40.tscn"
const CX30 := "res://Scenes/Objects/controllers/atari/atari_2600_cx30.tscn"
const N64_PAD := "res://Scenes/Objects/controllers/n64/n64_controller.tscn"
const MOUSE := "res://Scenes/Objects/peripherals/snes_mouse.tscn"

var _sv: SubViewport = null
var _cam: Camera3D = null
var _tag := ""


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _ready() -> void:
	get_tree().create_timer(90.0).timeout.connect(func() -> void:
		print("[shells] TIMEOUT")
		get_tree().quit(1))
	get_tree().current_scene = self
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var part := "nes"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = a.trim_prefix("--part=")
	_tag = "" if "--no-mods" in OS.get_cmdline_user_args() else "mod_"
	_build_world()
	match part:
		"nes": await _nes()
		"psx": await _psx()
		"pads": await _pads()
		"a2600": await _a2600()
		"genesis": await _genesis()
		"tower": await _tower()
		"dreamcast": await _dreamcast()
		"small": await _small()
		_: print("[shells] no part called %s" % part)
	print("[shells] %s done" % part)
	get_tree().quit(0)


func _machine(systemid: String) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = systemid
	sys.position = HERE
	sys.freeze = true
	add_child(sys)
	sys.add_to_group("spawned")
	await _wait(40)
	print("[shells] %s wears %s" % [systemid, (sys.get_model().get_script() as Script).resource_path])
	return sys


func _thing(scene: PackedScene, at: Vector3, setup := Callable()) -> Node3D:
	var n := scene.instantiate() as RigidBody3D
	if setup.is_valid():
		setup.call(n)
	n.freeze = true
	n.position = at
	add_child(n)
	n.add_to_group("spawned")
	await _wait(10)
	return n


## Seat a pad's plug in each of the console's first two sockets, and a composite lead's
## plugs in its jacks.
func _cable_up(sys: RetroSystem, pads: Array) -> void:
	for i in pads.size():
		var pad := await _thing(load(pads[i]), HERE + Vector3(-0.12 + 0.24 * i, 0.012, 0.30))
		sys.restore_controller_plug(i, pad.call("get_plug"))
	var lead := AV_LEAD.instantiate() as Node3D
	lead.position = HERE + Vector3(0, 0.02, -0.5)
	add_child(lead)
	await _wait(6)
	var n := 0
	for port in sys.find_children("*", "RcaPort", true, false):
		var plug := lead.get_node_or_null("PlugA%d" % (port as RcaPort).channel) as Node3D
		if plug != null and not (port as RcaPort).rf_feed:
			(port as RcaPort).pick_up_object(plug)
			n += 1
	print("[shells] %d phono plugs seated" % n)
	await _wait(30)


func _nes() -> void:
	var sys := await _machine("nes")
	await _shoot({"nes_three_quarter": [Vector3(-0.24, 0.26, 0.46), Vector3(0, 0.04, 0)], "nes_front": [Vector3(0, 0.07, 0.62), Vector3(0, 0.042, 0)],
		"nes_rear": [Vector3(0.24, 0.20, -0.48), Vector3(0.02, 0.035, 0)], "nes_side": [Vector3(0.58, 0.14, 0.06), Vector3(0.06, 0.04, 0)],
		"nes_underneath": [Vector3(0.12, -0.44, 0.28), Vector3(0, 0.03, 0)], "nes_rear_close": [Vector3(0.10, 0.08, -0.30), Vector3(0.085, 0.03, -0.1)]})
	var model := sys.get_model()
	model.set_lid_angle_deg(105.0)
	await _wait(6)
	await _shoot({"nes_open": [Vector3(-0.10, 0.16, 0.36), Vector3(-0.02, 0.055, 0.04)]})
	var cart := await _thing(CART_SCENE, HERE + Vector3(0, 1, 0), func(n: Node) -> void:
		n.set("systemid", "nes")
		n.set("game_label", "PROBE"))
	(sys.get_node("CartridgeSlot") as XRToolsSnapZone).pick_up_object(cart)
	await _wait(60)
	await _shoot({"nes_cart_up": [Vector3(-0.10, 0.16, 0.36), Vector3(-0.02, 0.055, 0.04)]})
	sys.toggle_cart_tray()
	await get_tree().create_timer(0.8).timeout
	await _shoot({"nes_cart_down": [Vector3(-0.10, 0.16, 0.36), Vector3(-0.02, 0.055, 0.04)]})
	model.set_lid_angle_deg(0.0)
	model.on_power_on()
	await _cable_up(sys, [NES_PAD, NES_PAD])
	await _shoot({"nes_plugged": [Vector3(0.20, 0.22, 0.42), Vector3(0.03, 0.03, 0.05)], "nes_plugs_close": [Vector3(0.19, 0.12, 0.27), Vector3(0.07, 0.03, 0.10)],
		"nes_av_close": [Vector3(0.34, 0.13, 0.04), Vector3(0.12, 0.028, -0.045)]})


func _psx() -> void:
	var sys := await _machine("psx")
	await _shoot({"psx_three_quarter": [Vector3(-0.24, 0.26, 0.44), Vector3(0, 0.025, 0)], "psx_front": [Vector3(0, 0.06, 0.60), Vector3(0, 0.028, 0)],
		"psx_top": [Vector3(0, 0.60, 0.02), Vector3(0, 0.03, 0)], "psx_rear": [Vector3(0.20, 0.18, -0.46), Vector3(0, 0.025, 0)],
		"psx_underneath": [Vector3(0.12, -0.44, 0.28), Vector3(0, 0.02, 0)], "psx_rear_close": [Vector3(0.05, 0.07, -0.30), Vector3(0.0, 0.024, -0.09)]})
	var model := sys.get_model()
	model.play_open()
	await get_tree().create_timer(0.7).timeout
	await _shoot({"psx_open": [Vector3(-0.12, 0.34, 0.34), Vector3(0, 0.05, -0.01)]})
	var disc := await _thing(DISC_SCENE, HERE + Vector3(0, 1, 0), func(n: Node) -> void: n.set("systemid", "psx"))
	(sys.get_node("CartridgeSlot") as XRToolsSnapZone).pick_up_object(disc)
	await _wait(60)
	await _shoot({"psx_disc": [Vector3(-0.12, 0.34, 0.34), Vector3(0, 0.05, -0.01)], "psx_disc_low": [Vector3(0.05, 0.10, 0.34), Vector3(0, 0.06, 0)]})
	model.play_close()
	model.on_power_on()
	var card := await _thing(CARD_SCENE, HERE + Vector3(0, 1, 0))
	(sys.memcard_slots()[0] as XRToolsSnapZone).pick_up_object(card)
	await _cable_up(sys, [PS1_PAD, PS1_DUALSHOCK])
	await _shoot({"psx_plugged": [Vector3(-0.20, 0.24, 0.42), Vector3(0, 0.02, 0.05)], "psx_plugs_close": [Vector3(-0.13, 0.10, 0.28), Vector3(-0.01, 0.026, 0.09)],
		"psx_av_close": [Vector3(0.06, 0.11, -0.32), Vector3(0.01, 0.024, -0.10)]})


func _pads() -> void:
	for row: Array in [["nes_pad", NES_PAD], ["ps1_pad", PS1_PAD], ["ps1_dualshock", PS1_DUALSHOCK]]:
		var pad := await _thing(load(row[1]), HERE)
		var plug := pad.call("get_plug") as RigidBody3D
		if plug != null:
			plug.freeze = true
			plug.global_position = HERE + Vector3(0.0, 0.0, 0.5)
			plug.global_basis = Basis(Vector3.UP, 0.6)
		await _wait(10)
		await _shoot({row[0] + "_top": [Vector3(0, 0.26, 0.14), Vector3(0, 0, 0.0)], row[0] + "_back": [Vector3(0.05, -0.24, 0.14), Vector3(0, 0, 0)],
			row[0] + "_edge": [Vector3(0.10, 0.10, -0.22), Vector3(0, 0, 0)],
			row[0] + "_plug": [Vector3(0.06, 0.05, 0.62), Vector3(0, 0, 0.5)]})
		pad.queue_free()
		await _wait(4)
	var card := await _thing(CARD_SCENE, HERE)
	await _shoot({"ps1_card_top": [Vector3(0.05, 0.10, 0.10), Vector3.ZERO], "ps1_card_back": [Vector3(0.05, -0.09, -0.10), Vector3.ZERO]})
	card.queue_free()


func _seat_cart(sys: RetroSystem, systemid: String) -> Node3D:
	var cart := await _thing(CART_SCENE, HERE + Vector3(0, 1, 0), func(n: Node) -> void:
		n.set("systemid", systemid)
		n.set("game_label", "PROBE"))
	(sys.get_node("CartridgeSlot") as XRToolsSnapZone).pick_up_object(cart)
	await _wait(60)
	return cart


func _a2600() -> void:
	var sys := await _machine("atari2600")
	await _shoot({"a2600_three_quarter": [Vector3(-0.28, 0.30, 0.50), Vector3(0, 0.04, 0)], "a2600_front": [Vector3(0, 0.12, 0.70), Vector3(0, 0.042, 0)],
		"a2600_rear": [Vector3(0.24, 0.20, -0.54), Vector3(0.02, 0.035, 0)], "a2600_underneath": [Vector3(0.12, -0.50, 0.30), Vector3(0, 0.03, 0)],
		"a2600_switches": [Vector3(0.0, 0.22, 0.16), Vector3(0, 0.07, -0.05)], "a2600_jacks": [Vector3(0.16, 0.08, -0.32), Vector3(0.12, 0.036, -0.12)]})
	await _seat_cart(sys, "atari2600")
	sys.get_model().on_power_on()
	await _shoot({"a2600_cart": [Vector3(-0.16, 0.20, 0.32), Vector3(0, 0.08, -0.03)], "a2600_cart_side": [Vector3(0.42, 0.10, -0.02), Vector3(0, 0.08, -0.03)],
		"a2600_cart_end": [Vector3(-0.05, 0.36, 0.16), Vector3(0, 0.11, -0.01)], "a2600_cart_label": [Vector3(0.06, 0.24, -0.24), Vector3(0, 0.12, -0.01)]})
	await _cable_up(sys, [CX40, CX30])
	await _shoot({"a2600_plugged": [Vector3(-0.22, 0.20, -0.44), Vector3(0.03, 0.03, -0.08)], "a2600_plugs_close": [Vector3(0.05, 0.12, -0.30), Vector3(0.04, 0.03, -0.12)],
		"a2600_all": [Vector3(-0.26, 0.36, 0.62), Vector3(0, 0.03, 0.10)]})


## The game's stand-in pads, for a console whose own is a mod's.
func _plain_pads(sys: RetroSystem, systemid: String, count: int) -> void:
	for i in count:
		var pad := await _thing(load("res://Scenes/Objects/controllers/retro_controller.tscn"), HERE + Vector3(-0.3 + 0.2 * i, 0.012, 0.42),
			func(n: Node) -> void: n.set("systemid", systemid))
		sys.restore_controller_plug(i, pad.call("get_plug"))
	await _wait(30)


func _genesis_lead(sys: RetroSystem) -> void:
	var lead := (load("res://Scenes/Objects/system_models/genesis/genesis_av_cable.tscn") as PackedScene).instantiate() as Node3D
	lead.position = HERE + Vector3(0, 0.02, -0.5)
	add_child(lead)
	await _wait(6)
	for port in sys.find_children("*", "MultiAvPort", true, false):
		for plug: Node3D in lead.find_children("Plug*", "", true, false):
			if plug is XRToolsPickable and plug.is_in_group((port as XRToolsSnapZone).snap_require):
				(port as XRToolsSnapZone).pick_up_object(plug)
				print("[shells] the A/V lead is in")
				break
	await _wait(30)


func _genesis() -> void:
	var sys := await _machine("genesis")
	await _shoot({"genesis_three_quarter": [Vector3(-0.22, 0.24, 0.42), Vector3(0, 0.02, 0)], "genesis_front": [Vector3(0, 0.07, 0.52), Vector3(0, 0.03, 0)],
		"genesis_rear": [Vector3(0.18, 0.16, -0.42), Vector3(0, 0.025, 0)], "genesis_right": [Vector3(0.42, 0.10, 0.10), Vector3(0.05, 0.02, 0)],
		"genesis_underneath": [Vector3(0.12, -0.42, 0.26), Vector3(0, 0.02, 0)]})
	await _seat_cart(sys, "genesis")
	sys.get_model().on_power_on()
	await _plain_pads(sys, "genesis", 2)
	await _genesis_lead(sys)
	await _shoot({"genesis_cart": [Vector3(-0.18, 0.22, 0.36), Vector3(0, 0.05, 0)], "genesis_slot": [Vector3(0.06, 0.16, 0.12), Vector3(0, 0.055, -0.03)],
		"genesis_channel": [Vector3(0.0, 0.14, 0.22), Vector3(0, 0.04, 0.08)], "genesis_rear_close": [Vector3(-0.08, 0.07, -0.30), Vector3(-0.03, 0.02, -0.1)],
		"genesis_port_close": [Vector3(-0.09, 0.07, 0.26), Vector3(0, 0.02, 0.10)]})


func _tower() -> void:
	var sys := await _machine("genesis")
	var unit := await _expansion("sega_32x")
	var spacer := await _thing(load("res://Scenes/Objects/peripherals/sega32x_spacer.tscn"), HERE + Vector3(0, 1, 0))
	(unit.find_child("AccessoryMount", true, false) as XRToolsSnapZone).pick_up_object(spacer)
	await _wait(20)
	sys.restore_expansion(unit)
	await _wait(40)
	await _shoot({"tower_three_quarter": [Vector3(-0.24, 0.24, 0.42), Vector3(0, 0.05, 0)], "tower_front": [Vector3(0, 0.08, 0.50), Vector3(0, 0.05, 0)],
		"tower_side": [Vector3(0.48, 0.07, -0.04), Vector3(0, 0.055, -0.04)], "tower_rear": [Vector3(0.10, 0.10, -0.44), Vector3(0, 0.055, 0)]})


func _expansion(id: String) -> RetroExpansion:
	var unit := (load("res://Scenes/Objects/expansion.tscn") as PackedScene).instantiate() as RetroExpansion
	unit.expansion_id = id
	unit.freeze = true
	unit.position = HERE + Vector3(0, 1, 0)
	add_child(unit)
	unit.add_to_group("spawned")
	await _wait(20)
	return unit


func _dreamcast() -> void:
	var sys := await _machine("dreamcast")
	await _shoot({"dc_empty_bay": [Vector3(0.36, 0.14, -0.26), Vector3(0.04, 0.03, -0.02)]} if sys.get_expansions().is_empty() else
		{"dc_modem": [Vector3(0.36, 0.14, -0.26), Vector3(0.04, 0.03, -0.02)]})
	await _shoot({"dc_three_quarter": [Vector3(-0.22, 0.24, 0.40), Vector3(0, 0.03, 0)], "dc_front": [Vector3(0, 0.07, 0.50), Vector3(0, 0.035, 0)],
		"dc_rear": [Vector3(-0.16, 0.14, -0.40), Vector3(0, 0.03, 0)], "dc_underneath": [Vector3(0.12, -0.40, 0.26), Vector3(0, 0.02, 0)]})
	for unit in sys.get_expansions():
		unit.drop()
		unit.freeze = true
		unit.global_position = HERE + Vector3(0.18, 0.03, -0.04)
	await _wait(20)
	await _shoot({"dc_bay": [Vector3(0.40, 0.16, -0.24), Vector3(0.08, 0.03, -0.04)]})
	var bba := await _expansion("dreamcast_broadband_adapter")
	sys.restore_expansion(bba)
	await _wait(20)
	await _shoot({"dc_bba": [Vector3(0.18, 0.09, -0.34), Vector3(0.05, 0.025, -0.08)]})
	var model := sys.get_model()
	model.play_open()
	await get_tree().create_timer(0.7).timeout
	await _shoot({"dc_open": [Vector3(-0.16, 0.30, 0.42), Vector3(0, 0.06, -0.01)]})
	var disc := await _thing(DISC_SCENE, HERE + Vector3(0, 1, 0), func(n: Node) -> void: n.set("systemid", "dreamcast"))
	(sys.get_node("CartridgeSlot") as XRToolsSnapZone).pick_up_object(disc)
	await _wait(60)
	await _shoot({"dc_disc": [Vector3(-0.10, 0.34, 0.34), Vector3(0, 0.06, -0.01)], "dc_disc_low": [Vector3(0.05, 0.12, 0.34), Vector3(0, 0.065, 0)]})
	model.play_close()
	model.on_power_on()
	await _plain_pads(sys, "dreamcast", 4)
	await _shoot({"dc_plugged": [Vector3(-0.18, 0.16, 0.36), Vector3(0, 0.03, 0.05)]})


func _small() -> void:
	for row: Array in [["cx40", CX40, 1.0], ["cx30", CX30, 1.0], ["n64_pad", N64_PAD, 1.25], ["mouse", MOUSE, 0.9]]:
		var pad := await _thing(load(row[1]), HERE)
		var plug: RigidBody3D = pad.call("get_plug") if pad.has_method("get_plug") else pad.get("_cable_plug")
		if plug != null:
			plug.freeze = true
			plug.global_position = HERE + Vector3(0.0, 0.0, 0.5)
			plug.global_basis = Basis(Vector3.UP, 0.6)
		await _wait(10)
		var k: float = row[2]
		await _shoot({row[0] + "_top": [Vector3(0.05, 0.24, 0.16) * k, Vector3(0, 0.01, 0.0)], row[0] + "_under": [Vector3(0.05, -0.24, 0.14) * k, Vector3.ZERO],
			row[0] + "_cord": [Vector3(0.12, 0.10, -0.22) * k, Vector3.ZERO],
			row[0] + "_plug": [Vector3(0.06, 0.05, 0.62), Vector3(0, 0, 0.5)], row[0] + "_plug_back": [Vector3(-0.04, 0.05, 0.38), Vector3(0, 0, 0.5)]})
		pad.queue_free()
		await _wait(4)


func _shoot(views: Dictionary) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _sv == null:
		_sv = SubViewport.new()
		_sv.size = SHOT
		_sv.own_world_3d = false
		_sv.msaa_3d = Viewport.MSAA_4X
		_sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(_sv)
		_cam = Camera3D.new()
		_cam.near = 0.005
		_cam.far = 5.0
		_cam.fov = 32.0
		_sv.add_child(_cam)
		for o in LoadingOverlay.owners():
			LoadingOverlay.end(o)
	for file: String in views:
		_cam.look_at_from_position(HERE + (views[file][0] as Vector3), HERE + (views[file][1] as Vector3))
		_cam.current = true
		_cam.reset_physics_interpolation()
		await _wait(5)
		await RenderingServer.frame_post_draw
		var img := _sv.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		var err := img.save_png(ProjectSettings.globalize_path(OUT_DIR.path_join(_tag + file + ".png")))
		if err != OK:
			print("[shells] could not save %s: %s" % [file, error_string(err)])


func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.36, 0.40, 0.46)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.72, 0.74, 0.80)
	e.ambient_light_energy = 0.45
	env.environment = e
	add_child(env)
	for spec in [[Vector3(-46, -30, 0), 0.95], [Vector3(-12, 150, 0), 0.4], [Vector3(60, 20, 0), 0.4]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = spec[0]
		light.light_energy = spec[1]
		light.shadow_enabled = light.light_energy > 0.9
		light.directional_shadow_max_distance = 3.0
		add_child(light)
