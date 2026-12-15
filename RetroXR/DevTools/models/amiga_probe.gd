## The Amiga 500 and Amiga 1000 primitives (amiga500_wedge, amiga1000_desktop), no
## mods, with every peripheral in place: the A500's 312503 supply in POWER, a tank
## mouse in CONTROL PORT 1, a disk in its drive, the 1010 on DISK DRIVE, the A501 in
## the trapdoor and the A520 on RGB; the A1000 with its keyboard on KYBD and its own
## mouse. Windowed (the pictures are the point; headless renders blank):
##
##   "$godot" --path RetroXR --resolution 1600x900 --position 20,20 \
##       res://DevTools/models/amiga_probe.tscn -- --no-mods --out=<folder>
##
## `-- --monitors` stages each computer on its own monitor instead (2026-12-15): the A500
## on a Commodore 1084S by CABLE 1084 (6 TO 23) and a stereo phono lead, the A1000 under
## an Amiga 1080 on the Amiga 1080 cable and one phono cord, each set switched to its RGB
## input and checked to have the computer filed there (amigap_mon_*.png). No core runs:
## once the routing is checked, each set's RGB input is handed a test card (StubFeed) so
## the glass shows a picture; that card is the probe's, not the computer's.
##
## Prints [amigap] PASS/FAIL lines, then amigap_*.png. Compare with RetroXR-models'
## commodore/amiga500/console/review, amiga1000/console/review, amiga/floppy-drive,
## amiga500/a520 and amiga500/a501 review renders.
extends Node3D

const SYSTEM_SCENE := "res://Scenes/Objects/system.tscn"
const EXPANSION_SCENE := "res://Scenes/Objects/expansion.tscn"
const CART_SCENE := "res://Scenes/Objects/media/cartridge.tscn"
const BRICK_SCENE := "res://Scenes/Objects/power/power_brick.tscn"

const A1000_AT := Vector3(0.95, 0.0, -0.05)

var _failures: Array[String] = []
var _cam: Camera3D = null
var _floor_mesh: MeshInstance3D = null
var _out := ""
var _monitors := false


## A picture for a set's input, in place of a core's: the test card (see the header).
class StubFeed extends Node3D:
	var texture: Texture2D = null

	func sends_video_to(_tv: Node) -> bool:
		return true

	func get_video_texture() -> Texture2D:
		return texture


func _ok(cond: bool, msg: String) -> void:
	print("[amigap] %s  %s" % ["PASS" if cond else "FAIL", msg])
	if not cond:
		_failures.append(msg)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _ready() -> void:
	get_tree().create_timer(600.0).timeout.connect(func() -> void:
		print("[amigap] TIMEOUT")
		_finish())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a == "--monitors":
			_monitors = true
	await _frames(5)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	_stage()
	if _monitors:
		await _monitor_scene()
		_finish()
		return

	var a500 := await _system("amiga500_wedge", Vector3.ZERO)
	var a1000 := await _system("amiga1000_desktop", A1000_AT)
	_ok(a500.get_model() is RetroSystemModelAmiga500, "the A500 wears the wedge primitive")
	_ok(a1000.get_model() is RetroSystemModelAmiga1000, "the A1000 wears the desktop primitive")
	await _a500_kit(a500)
	await _a1000_kit(a1000)
	for sys: RetroSystem in [a500, a1000]:
		var m := sys.get_model()
		if m != null and m.has_method("set_power_light"):
			m.call("set_power_light", true)
	await _stills()
	_finish()


func _system(model_id: String, at: Vector3) -> RetroSystem:
	var sys := (load(SYSTEM_SCENE) as PackedScene).instantiate() as RetroSystem
	sys.systemid = "amiga"
	sys.model_id = model_id
	sys.freeze = true
	sys.position = at
	add_child(sys)
	sys.add_to_group("spawned")
	await _frames(30)
	sys.build_lead_sockets()
	await _frames(5)
	return sys


func _unit(id: String, at: Vector3, yaw := 0.0) -> RetroExpansion:
	var unit := (load(EXPANSION_SCENE) as PackedScene).instantiate() as RetroExpansion
	unit.expansion_id = id
	unit.freeze = true
	unit.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	add_child(unit)
	unit.add_to_group("spawned")
	await _frames(10)
	return unit


func _disk(at: Vector3) -> RetroCartridge:
	var cart := (load(CART_SCENE) as PackedScene).instantiate() as RetroCartridge
	cart.systemid = "amiga"
	cart.rom_path = "/roms/amiga/Workbench.adf"
	cart.game_label = "Workbench"
	cart.freeze = true
	cart.position = at
	add_child(cart)
	cart.add_to_group("spawned")
	await _frames(10)
	return cart


func _mouse(edition: String, at: Vector3, sys: RetroSystem) -> void:
	var mouse := (load("res://Scenes/Objects/peripherals/%s_mouse.tscn" % edition) as PackedScene).instantiate() as RigidBody3D
	add_child(mouse)
	mouse.add_to_group("spawned")
	mouse.freeze = true
	mouse.global_position = at
	var plug: RigidBody3D = null
	for i in 90:
		plug = mouse.get("_cable_plug") as RigidBody3D
		if plug != null:
			break
		await get_tree().process_frame
	if plug == null:
		_ok(false, "the %s mouse has a plug" % edition)
		return
	plug.freeze = false
	sys.call("restore_controller_plug", 0, plug)
	await _frames(40)
	var zone := sys.get_node("ControllerPort1") as XRToolsSnapZone
	_ok(zone.picked_up_object == plug, "the %s tank mouse's DE-9 seats in CONTROL PORT 1" % edition)


func _a500_kit(sys: RetroSystem) -> void:
	# The 312503 behind it, its square DIN in POWER.
	var inlet: DcPort = null
	for n in sys.find_children("*", "Port", true, false):
		if n is DcPort:
			inlet = n as DcPort
	var brick := (load(BRICK_SCENE) as PackedScene).instantiate() as PowerBrick
	brick.brick_id = "amiga500_power_supply"
	brick.variant = "usa"
	add_child(brick)
	brick.add_to_group("spawned")
	await _frames(5)
	brick.global_transform = Transform3D(Basis.IDENTITY, Vector3(-0.30, 0.04, -0.42))
	if inlet != null and brick.dc_plug != null:
		brick.dc_plug.freeze = false
		inlet.pick_up_object(brick.dc_plug)
		await _frames(30)
		_ok(inlet.picked_up_object == brick.dc_plug, "the 312503's square DIN seats in POWER")

	# A disk in DF0, in the right side.
	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	var disk := await _disk(Vector3(0.6, 0.3, 0.5))
	disk.freeze = false
	slot.pick_up_object(disk)
	await _frames(40)
	_ok(sys.get_snapped_cartridge() == disk, "a disk in the A500's drive")

	await _mouse("amiga500", Vector3(0.36, 0.02, 0.18), sys)

	# The 1010 to its right and behind, its DB-23 in DISK DRIVE.
	var drive := await _unit("amiga_1010", Vector3(0.42, 0.035, -0.30), PI * 0.5)
	var lead := drive.get_lead()
	var sock := sys.lead_socket("amiga_disk_plug")
	if lead != null and sock != null:
		lead.park_plug()
		await _frames(3)
		sock.pick_up_object(lead.plug)
		await _frames(10)
	_ok(drive.get_host() == sys, "the 1010's DB-23 in DISK DRIVE: it is the A500's")
	var disk2 := await _disk(Vector3(0.6, 0.4, 0.6))
	drive.restore_media_in_slot(disk2)
	await _frames(30)
	_ok(drive.get_media() == disk2, "a disk in the 1010")

	# The A501 in the trapdoor (its cover off), the A520 on RGB.
	for c in sys.find_children("*", "PortCover", true, false):
		(c as Node).queue_free()
	await _frames(3)
	var a501 := await _unit("amiga_a501", Vector3(-0.6, 0.3, 0.6))
	var trap := sys.get_node_or_null(SystemExpansions.unit_socket_name("amiga_trapdoor")) as XRToolsSnapZone
	if trap != null:
		a501.freeze = false
		trap.pick_up_object(a501)
		await _frames(20)
	_ok(a501.get_host() == sys, "the A501 seated in the trapdoor")
	var a520 := await _unit("amiga_a520", Vector3(-0.8, 0.3, 0.6))
	var rgb := sys.get_node_or_null(SystemExpansions.unit_socket_name("amiga_rgb")) as XRToolsSnapZone
	if rgb != null:
		a520.freeze = false
		rgb.pick_up_object(a520)
		await _frames(20)
	_ok(a520.get_host() == sys, "the A520 on the RGB port")


func _a1000_kit(sys: RetroSystem) -> void:
	var kb := await _unit("amiga1000_keyboard", A1000_AT + Vector3(0.0, 0.02, 0.36))
	var lead := kb.get_lead()
	var sock := sys.lead_socket("amiga1000_keyboard_plug")
	if lead != null and sock != null:
		lead.park_plug()
		await _frames(3)
		sock.pick_up_object(lead.plug)
		await _frames(10)
	_ok(kb.get_host() == sys, "the A1000's keyboard on KYBD")
	var keys := kb.get_node_or_null(UnitKeyboard.NODE_NAME) as UnitKeyboard
	_ok(keys != null and keys.key_buttons().size() == 89, "its 89 keys are buttons")
	await _mouse("amiga1000", A1000_AT + Vector3(0.30, 0.02, 0.36), sys)
	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	var disk := await _disk(A1000_AT + Vector3(0.0, 0.4, 0.8))
	disk.freeze = false
	slot.pick_up_object(disk)
	await _frames(40)
	_ok(sys.get_snapped_cartridge() == disk, "a disk in the A1000's drive")


func _stage() -> void:
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = BoxShape3D.new()
	(floor_shape.shape as BoxShape3D).size = Vector3(8.0, 0.2, 8.0)
	floor_shape.position = Vector3(0.0, -0.1, 0.0)
	floor_body.add_child(floor_shape)
	add_child(floor_body)
	_floor_mesh = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(20, 20)
	_floor_mesh.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.36, 0.37, 0.39)
	mat.roughness = 0.9
	_floor_mesh.material_override = mat
	add_child(_floor_mesh)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.45, 0.47, 0.5)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.85, 0.9)
	env.environment.ambient_light_energy = 0.6
	add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
	key.shadow_enabled = true
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25.0, 150.0, 0.0)
	fill.light_energy = 0.5
	add_child(fill)
	var under := DirectionalLight3D.new()
	under.rotation_degrees = Vector3(60.0, 0.0, 0.0)
	under.light_energy = 0.35
	add_child(under)
	_cam = Camera3D.new()
	_cam.fov = 40.0
	_cam.near = 0.005
	add_child(_cam)
	_cam.make_current()


func _shoot(file: String, eye: Vector3, target: Vector3, fov := 40.0) -> void:
	if _out.is_empty():
		return
	_cam.fov = fov
	_cam.position = eye
	_cam.look_at(target, Vector3.UP if absf((target - eye).normalized().y) < 0.98 else Vector3.BACK)
	DirAccess.make_dir_recursive_absolute(_out)
	await _frames(30)
	await RenderingServer.frame_post_draw
	var path := _out.path_join("amigap_%s.png" % file)
	var err := get_viewport().get_texture().get_image().save_png(path)
	print("[amigap] wrote %s (%s)" % [path, err])


func _stills() -> void:
	await _wait(1.0)
	var k := A1000_AT
	await _shoot("both", Vector3(0.45, 0.85, 1.35), Vector3(0.40, 0.0, -0.05), 45.0)
	await _shoot("a500_three_quarter", Vector3(0.45, 0.42, 0.62), Vector3(0.0, 0.03, -0.03), 42.0)
	await _shoot("a500_front", Vector3(0.0, 0.25, 0.75), Vector3(0.0, 0.03, 0.0), 40.0)
	await _shoot("a500_back", Vector3(-0.10, 0.30, -0.85), Vector3(0.0, 0.03, -0.12), 42.0)
	await _shoot("a500_ports", Vector3(-0.05, 0.10, -0.50), Vector3(-0.02, 0.02, -0.16), 40.0)
	await _shoot("a500_right", Vector3(0.70, 0.14, 0.05), Vector3(0.20, 0.03, 0.0), 40.0)
	await _shoot("a500_top", Vector3(0.0, 0.95, 0.12), Vector3(0.0, 0.0, 0.0), 40.0)
	await _shoot("a520", Vector3(-0.10, 0.18, -0.55), Vector3(-0.17, 0.02, -0.22), 35.0)
	await _shoot("drive_1010", Vector3(0.80, 0.18, -0.10), Vector3(0.42, 0.03, -0.30), 40.0)
	await _shoot("brick", Vector3(-0.60, 0.30, -0.10), Vector3(-0.30, 0.04, -0.40), 40.0)
	_floor_mesh.visible = false
	await _shoot("a500_under", Vector3(0.05, -0.75, 0.10), Vector3(0.0, 0.0, 0.0), 42.0)
	_floor_mesh.visible = true
	await _shoot("a1000_three_quarter", k + Vector3(0.50, 0.50, 0.85), k + Vector3(0.0, 0.03, 0.10), 45.0)
	await _shoot("a1000_front", k + Vector3(0.0, 0.25, 0.95), k + Vector3(0.0, 0.05, 0.0), 40.0)
	await _shoot("a1000_back", k + Vector3(-0.10, 0.35, -0.85), k + Vector3(0.0, 0.06, -0.10), 42.0)
	await _shoot("a1000_keyboard", k + Vector3(0.0, 0.40, 0.75), k + Vector3(0.0, 0.02, 0.36), 38.0)
	await _shoot("mice", Vector3(0.36, 0.22, 0.42), Vector3(0.36, 0.02, 0.18), 38.0)


# ── --monitors ───────────────────────────────────────────────────────────────

const TV_SCENE := "res://Scenes/Objects/tv.tscn"
const C1084_AT := Vector3(0.0, 0.153, -0.62)


func _monitor(shell: String, at: Vector3) -> RetroTV:
	var tv := (load(TV_SCENE) as PackedScene).instantiate() as RetroTV
	tv.tv_model = shell
	tv.freeze = true
	tv.position = at
	add_child(tv)
	tv.add_to_group("spawned")
	await _frames(30)
	return tv


func _lead(path: String, at: Vector3) -> Node3D:
	var lead := (load(path) as PackedScene).instantiate() as Node3D
	lead.position = at
	add_child(lead)
	lead.add_to_group("spawned")
	await _frames(10)
	return lead


func _out_port(sys: RetroSystem, channel: int) -> RcaPort:
	for p: Node in sys.find_children("*", "RcaPort", true, false):
		var port := p as RcaPort
		if port.get_device() == sys and port.direction == RcaPort.Direction.OUT \
				and port.channel == channel and port.connector == Connectors.PHONO:
			return port
	return null


func _filed(tv: RetroTV, dev: Node3D) -> int:
	for i in (tv.panel()._connected_systems as Array).size():
		if tv.panel()._connected_systems[i] == dev:
			return i
	return -1


## The test card: colour bars over Workbench blue with a white window, 320 x 256.
func _test_card() -> Texture2D:
	var img := Image.create(320, 256, false, Image.FORMAT_RGBA8)
	img.fill(Color8(0, 85, 170))
	var bars := [Color.WHITE, Color.YELLOW, Color.CYAN, Color.GREEN, Color.MAGENTA, Color.RED, Color.BLUE, Color.BLACK]
	for i in bars.size():
		img.fill_rect(Rect2i(i * 40, 0, 40, 110), bars[i])
	img.fill_rect(Rect2i(90, 140, 140, 80), Color.WHITE)
	img.fill_rect(Rect2i(100, 150, 120, 60), Color8(255, 136, 0))
	return ImageTexture.create_from_image(img)


func _monitor_scene() -> void:
	var a500 := await _system("amiga500_wedge", Vector3.ZERO)
	var a1000 := await _system("amiga1000_desktop", A1000_AT)
	var c1084 := await _monitor("cbm_1084s", C1084_AT)
	var a1080 := await _monitor("cbm_1080", A1000_AT + Vector3(0.0, 0.108 + 0.16375, -0.02))
	# The A500 and its 1084S: CABLE 1084 from RGB to LIN. RGB, the stereo lead from AUDIO
	# L / R to the monitor's.
	var out500 := a500.get_node_or_null("AmigaRgbOut") as AmigaRgbPort
	var din := c1084.get_node_or_null("RgbDinIn") as XRToolsSnapZone
	var cable := await _lead("res://Scenes/Objects/cables/amiga_1084_cable.tscn", Vector3(-0.1, 0.1, -0.4))
	if out500 != null and din != null:
		out500.pick_up_object(cable.get_node("PlugA0"))
		din.pick_up_object(cable.get_node("PlugB0"))
	var sound := await _lead("res://Scenes/Objects/cables/stereo_rca_cable.tscn", Vector3(0.0, 0.1, -0.4))
	var l500 := _out_port(a500, RcaPort.Channel.AUDIO_L)
	var r500 := _out_port(a500, RcaPort.Channel.AUDIO_R)
	if l500 != null and r500 != null:
		l500.pick_up_object(sound.get_node("PlugA0"))
		(c1084.get_node("AudioLIn") as RcaPort).pick_up_object(sound.get_node("PlugB0"))
		r500.pick_up_object(sound.get_node("PlugA1"))
		(c1084.get_node("AudioRIn") as RcaPort).pick_up_object(sound.get_node("PlugB1"))
	# The A1000 and its 1080: the Amiga 1080 cable from RGB to RGB INPUT, one phono cord from
	# AUDIO L to the monitor's AUDIO (the other cord lies loose: the 1080 is mono).
	var out1000 := a1000.get_node_or_null("AmigaRgbOut") as AmigaRgbPort
	var de9 := a1080.get_node_or_null("RgbDe9In") as XRToolsSnapZone
	var cable80 := await _lead("res://Scenes/Objects/cables/amiga_1080_cable.tscn", A1000_AT + Vector3(0.0, 0.12, -0.35))
	if out1000 != null and de9 != null:
		out1000.pick_up_object(cable80.get_node("PlugA0"))
		de9.pick_up_object(cable80.get_node("PlugB0"))
	var sound80 := await _lead("res://Scenes/Objects/cables/stereo_rca_cable.tscn", A1000_AT + Vector3(0.1, 0.12, -0.35))
	var l1000 := _out_port(a1000, RcaPort.Channel.AUDIO_L)
	if l1000 != null:
		l1000.pick_up_object(sound80.get_node("PlugA0"))
		(a1080.get_node("AudioLIn") as RcaPort).pick_up_object(sound80.get_node("PlugB0"))
	await _frames(60)
	_ok(_filed(c1084, a500) == RetroTV.Source.RGB_DIN, "the A500 is filed on the 1084S's LIN. RGB")
	_ok(_filed(a1080, a1000) == RetroTV.Source.RGB_DE9, "the A1000 is filed on the 1080's RGB INPUT")
	_ok(AvSource.resolve(a500, true).audio_sink == c1084, "the A500's sound reaches the 1084S")
	# Each set on: its RGB slide moved (the door opened for it, then shut again for the 1084S).
	var s84 := c1084.shell() as Cbm1084sShell
	var s80 := a1080.shell() as Cbm1080Shell
	for pair: Array in [[s84, "SignalSwitch"], [s80, "VideoMode"]]:
		var shell := pair[0] as CommodoreMonitorShell
		shell.set_door_open(true)
		(shell.sliders[pair[1]] as VRSlider).set_value(1.0)
	await _frames(5)
	_ok(c1084.current_source == RetroTV.Source.RGB_DIN and a1080.current_source == RetroTV.Source.RGB_DE9,
		"each set's RGB slide puts it on its RGB input")
	s84.set_door_open(false)
	for tv: RetroTV in [c1084, a1080]:
		tv.set_power(true)
	# The test card on each RGB input (no core runs).
	var card := _test_card()
	for row: Array in [[c1084, RetroTV.Source.RGB_DIN], [a1080, RetroTV.Source.RGB_DE9]]:
		var feed := StubFeed.new()
		feed.texture = card
		add_child(feed)
		var tv := row[0] as RetroTV
		tv.panel()._connected_systems[int(row[1])] = feed
		tv.set_source(int(row[1]) as RetroTV.Source)
		tv.display().refresh_signal()
	await _wait(1.5)
	var c := C1084_AT
	var k := A1000_AT
	await _shoot("mon_both", Vector3(0.45, 0.9, 1.6), Vector3(0.45, 0.15, -0.25), 45.0)
	await _shoot("mon_1084s_front", Vector3(0.0, 0.35, 0.55), c + Vector3(0.0, 0.0, 0.1), 42.0)
	await _shoot("mon_1084s_three_quarter", c + Vector3(0.55, 0.25, 0.75), c, 40.0)
	await _shoot("mon_1084s_back", c + Vector3(-0.25, 0.20, -0.75), c + Vector3(0.0, -0.10, -0.16), 38.0)
	await _shoot("mon_1084s_jacks", c + Vector3(-0.05, -0.05, -0.42), c + Vector3(0.03, -0.12, -0.16), 36.0)
	await _shoot("mon_a500_rgb", Vector3(-0.30, 0.12, -0.42), Vector3(-0.17, 0.02, -0.16), 34.0)
	s84.set_door_open(true)
	await _shoot("mon_1084s_door_open", c + Vector3(0.10, -0.02, 0.48), c + Vector3(0.03, -0.13, 0.19), 34.0)
	await _shoot("mon_1080_front", k + Vector3(0.0, 0.35, 0.85), k + Vector3(0.0, 0.25, 0.0), 40.0)
	await _shoot("mon_1080_three_quarter", k + Vector3(0.65, 0.45, 0.75), k + Vector3(0.0, 0.22, 0.0), 40.0)
	await _shoot("mon_1080_back", k + Vector3(-0.30, 0.40, -0.75), k + Vector3(0.0, 0.15, -0.15), 38.0)
	await _shoot("mon_1080_jacks", k + Vector3(0.10, 0.20, -0.45), k + Vector3(0.02, 0.15, -0.12), 34.0)
	await _shoot("mon_1080_door_open", k + Vector3(-0.05, 0.16, 0.50), k + Vector3(-0.04, 0.13, 0.18), 36.0)


func _finish() -> void:
	print("[amigap] %s (%d failed)" % ["ALL CHECKS PASSED" if _failures.is_empty() else "FAILURES", _failures.size()])
	for f in _failures:
		print("[amigap]   failed: %s" % f)
	get_tree().quit(0 if _failures.is_empty() else 1)
