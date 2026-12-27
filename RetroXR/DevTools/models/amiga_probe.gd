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
## A bare A500 and a bare A1000 also stand at BARE_A500 / BARE_A1000 (nothing plugged in),
## for close-ups of every socket; the kitted pair give close-ups of every plug seated (the
## 1010's DB-23, KYBD's 4P4C, both tank mice's DE-9s in CONTROL PORT 1, the 312503's square
## DIN) and of RETURN on each keyboard, up and held down (amigap_close_*.png).
##
## `-- --orbit` also writes orbit_<panel>_NNN.png, the camera swinging round behind each
## port panel with its leads in (frames for a short film).
##
## `-- --a1200` stages the Amiga 1200 alone: a mouse in its MOUSE port, a disk in its
## drive, and a bare one beside it (amigap_a1200_*.png).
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
const BARE_A500 := Vector3(-1.3, 0.0, 0.0)
const BARE_A1000 := Vector3(-1.3, 0.0, 1.1)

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
	get_tree().create_timer(900.0).timeout.connect(func() -> void:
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
	if "--power" in OS.get_cmdline_user_args():
		await _power_scene()
		_finish()
		return
	if "--rocker" in OS.get_cmdline_user_args():
		await _rocker_scene()
		_finish()
		return
	if "--a1200" in OS.get_cmdline_user_args():
		await _a1200_scene()
		_finish()
		return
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
	_a1000_keys = _a1000_keyboard
	# A stereo phono lead in each machine's AUDIO L and R, its far ends laid on the floor.
	for sys: RetroSystem in [a500, a1000]:
		var lead := await _lead("res://Scenes/Objects/cables/stereo_rca_cable.tscn", sys.global_position + Vector3(0.0, 0.05, -0.35))
		var l := _out_port(sys, RcaPort.Channel.AUDIO_L)
		var r := _out_port(sys, RcaPort.Channel.AUDIO_R)
		if l != null and r != null:
			l.pick_up_object(lead.get_node("PlugA0"))
			r.pick_up_object(lead.get_node("PlugA1"))
			await _frames(10)
		_ok(l != null and l.picked_up_object == lead.get_node("PlugA0") and r.picked_up_object == lead.get_node("PlugA1"),
			"a stereo lead's phonos in %s's AUDIO L and R" % sys.model_id)
		for i in 2:
			var far := lead.get_node("PlugB%d" % i) as RigidBody3D
			far.freeze = true
			far.global_position = sys.global_position + Vector3(-0.05 + 0.04 * i, 0.01, -0.45)
	await _system("amiga500_wedge", BARE_A500)
	await _system("amiga1000_desktop", BARE_A1000)
	await _stills()
	await _closeups(a500)
	await _orbit()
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


var _a1000_keyboard: RetroExpansion = null
var _a1000_keys: RetroExpansion = null


func _a1000_kit(sys: RetroSystem) -> void:
	var kb := await _unit("amiga1000_keyboard", A1000_AT + Vector3(0.0, 0.02, 0.36))
	_a1000_keyboard = kb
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


## The close-ups (see the header).
func _closeups(a500: RetroSystem) -> void:
	var b := BARE_A500
	var c := BARE_A1000
	var k := A1000_AT
	# The A500's back, bare: right to left as seen from behind.
	await _shoot("close_a500_cp", b + Vector3(0.115, 0.05, -0.27), b + Vector3(0.115, 0.02, -0.155), 26.0)
	await _shoot("close_a500_rca_disk", b + Vector3(0.045, 0.05, -0.27), b + Vector3(0.045, 0.02, -0.155), 26.0)
	await _shoot("close_a500_serial_parallel", b + Vector3(-0.065, 0.05, -0.29), b + Vector3(-0.065, 0.02, -0.155), 28.0)
	await _shoot("close_a500_power_rgb", b + Vector3(-0.17, 0.05, -0.29), b + Vector3(-0.17, 0.02, -0.155), 28.0)
	await _shoot("close_a500_power", b + Vector3(-0.125, 0.035, -0.22), b + Vector3(-0.1347, 0.0216, -0.151), 20.0)
	await _shoot("close_a500_slant", b + Vector3(0.20, 0.08, -0.32), b + Vector3(0.0, 0.02, -0.152), 34.0)
	# The A1000's back, bare, and its right side's control ports.
	await _shoot("close_a1000_kybd_parallel", c + Vector3(0.18, 0.085, -0.30), c + Vector3(0.18, 0.056, -0.163), 28.0)
	await _shoot("close_a1000_disk_serial", c + Vector3(0.085, 0.085, -0.30), c + Vector3(0.085, 0.056, -0.163), 28.0)
	await _shoot("close_a1000_audio_rgb", c + Vector3(-0.01, 0.085, -0.30), c + Vector3(-0.01, 0.056, -0.163), 28.0)
	await _shoot("close_a1000_tv_video", c + Vector3(-0.10, 0.085, -0.28), c + Vector3(-0.10, 0.057, -0.163), 26.0)
	await _shoot("close_a1000_kybd", c + Vector3(0.20, 0.07, -0.23), c + Vector3(0.211, 0.0585, -0.163), 18.0)
	await _shoot("close_a1000_cp", c + Vector3(0.36, 0.08, 0.10), c + Vector3(0.2255, 0.053, 0.103), 28.0)
	# Seated: the 1010's DB-23, the mice, KYBD, POWER.
	await _shoot("close_seated_disk", Vector3(0.09, 0.08, -0.29), Vector3(0.0223, 0.02, -0.17), 28.0)
	await _shoot("close_seated_disk_side", Vector3(0.12, 0.05, -0.20), Vector3(0.0223, 0.02, -0.18), 30.0)
	await _shoot("close_seated_a500_mouse", Vector3(0.20, 0.07, -0.27), Vector3(0.1339, 0.02, -0.168), 26.0)
	await _shoot("close_seated_a500_power", Vector3(-0.06, 0.08, -0.28), Vector3(-0.1347, 0.0216, -0.17), 28.0)
	await _shoot("close_seated_kybd", k + Vector3(0.27, 0.09, -0.26), k + Vector3(0.211, 0.0585, -0.17), 24.0)
	await _shoot("close_seated_a1000_mouse", k + Vector3(0.34, 0.09, 0.20), k + Vector3(0.235, 0.053, 0.123), 26.0)
	await _shoot("close_seated_a1000_mouse_under", k + Vector3(0.30, 0.02, 0.05), k + Vector3(0.24, 0.035, 0.123), 30.0)
	await _shoot("close_seated_a500_rca", Vector3(0.11, 0.07, -0.27), Vector3(0.0656, 0.0204, -0.155), 24.0)
	await _shoot("close_seated_a1000_rca", k + Vector3(0.05, 0.09, -0.29), k + Vector3(0.009, 0.0575, -0.163), 24.0)
	await _shoot("close_a500_rca", b + Vector3(0.09, 0.04, -0.22), b + Vector3(0.0656, 0.0204, -0.152), 18.0)
	await _shoot("close_a1000_rca", c + Vector3(0.03, 0.07, -0.23), c + Vector3(0.009, 0.0575, -0.163), 18.0)
	if _a1000_keys != null:
		var kb_at := _a1000_keys.global_position
		await _shoot("close_a1000_keyboard_jack", kb_at + Vector3(-0.06, 0.05, -0.20), kb_at + Vector3(-0.104, 0.0, -0.09), 22.0)
	# RETURN, up and held down, on each keyboard.
	var m500 := a500.get_model()
	var ret500 := Vector3(0.053245, 0.043891, 0.080504)
	for down: bool in [false, true]:
		if m500 != null and m500.has_method("_show_key"):
			m500.call("_show_key", 13, down)
		await _wait(0.3)
		await _shoot("close_a500_return_%s" % ("down" if down else "up"), ret500 + Vector3(-0.03, 0.07, 0.07), ret500, 26.0)
	if m500 != null and m500.has_method("_show_key"):
		m500.call("_show_key", 13, false)
	if _a1000_keys != null:
		var keys := _a1000_keys.get_node_or_null(UnitKeyboard.NODE_NAME) as UnitKeyboard
		var cap := keys.cap_of(13) if keys != null else null
		if cap != null:
			var at := cap.global_position
			for down: bool in [false, true]:
				keys.call("_show_key", 13, down)
				await _wait(0.3)
				await _shoot("close_a1000_return_%s" % ("down" if down else "up"), at + Vector3(-0.03, 0.07, 0.07), at, 26.0)
			keys.call("_show_key", 13, false)


# ── --a1200 ──────────────────────────────────────────────────────────────────

func _a1200_scene() -> void:
	var sys := await _system("amiga1200_wedge", Vector3.ZERO)
	var bare := await _system("amiga1200_wedge", BARE_A500)
	var m := sys.get_model()
	_ok(m is RetroSystemModelAmiga1200, "the A1200 wears its own primitive")
	if m != null and m.has_method("set_power_light"):
		m.call("set_power_light", true)
	await _mouse("amiga500", Vector3(-0.42, 0.02, -0.10), sys)
	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	var disk := await _disk(Vector3(0.6, 0.3, 0.5))
	disk.freeze = false
	slot.pick_up_object(disk)
	await _frames(40)
	_ok(sys.get_snapped_cartridge() == disk, "a disk in the A1200's drive")
	# Its supply in POWER, the 390682-01 on VIDEO, and the 1942 on that by a VGA cable, its sound on the phonos.
	var inlet: DcPort = null
	for n in sys.find_children("*", "Port", true, false):
		if n is DcPort:
			inlet = n as DcPort
	var brick := (load(BRICK_SCENE) as PackedScene).instantiate() as PowerBrick
	brick.brick_id = "amiga1200_power_supply"
	brick.variant = "usa"
	add_child(brick)
	brick.add_to_group("spawned")
	await _frames(5)
	brick.global_transform = Transform3D(Basis.IDENTITY, Vector3(-0.36, 0.0, -0.50))
	if inlet != null and brick.dc_plug != null:
		brick.dc_plug.freeze = false
		inlet.pick_up_object(brick.dc_plug)
		await _frames(30)
	_ok(inlet != null and inlet.picked_up_object == brick.dc_plug, "the 391029's square DIN seats in POWER")
	var adapter := await _unit("amiga_vga_adapter", Vector3(-0.8, 0.3, 0.6))
	var rgb := sys.get_node_or_null(SystemExpansions.unit_socket_name("amiga_rgb")) as XRToolsSnapZone
	if rgb != null:
		adapter.freeze = false
		rgb.pick_up_object(adapter)
		await _frames(20)
	_ok(adapter.get_host() == sys, "the 390682-01 on the VIDEO port")
	var shell := adapter.get_node_or_null("Shell") as Node3D
	var anchor := sys.get_model().get_node_or_null("RGBAnchor") as Node3D
	if shell != null and anchor != null:
		var off := shell.global_position - anchor.global_position
		_ok(off.length() < 0.0006, "its DB-23 on the port's own (%s mm)" % (off * 1000.0))
	var tv := await _monitor("cbm_1942", Vector3(0.0, 0.1842, -0.72))
	var vga := await _lead("res://Scenes/Objects/cables/vga_cable.tscn", Vector3(0.3, 0.3, -0.5))
	var out := adapter.get_node_or_null("VgaOut") as RcaPort
	var into := tv.get_node_or_null("VgaPort") as RcaPort
	_ok(out != null and into != null, "the adapter has a VGA socket and the 1942 its input")
	if out != null and into != null:
		out.pick_up_object(vga.get_node("PlugA0"))
		into.pick_up_object(vga.get_node("PlugB0"))
		await _frames(40)
		_ok(_filed(tv, sys) == RetroTV.Source.VGA and sys.sends_video_to(tv), "the A1200 is filed on the 1942's VGA")
	var card := StubFeed.new()
	card.texture = _test_card()
	add_child(card)
	tv.panel()._connected_systems[RetroTV.Source.VGA] = card
	tv.set_power(true)
	await _wait(2.0)
	var b := bare.global_position
	var t := tv.global_position
	await _shoot("a1200_set", Vector3(0.75, 0.75, 0.95), Vector3(0.0, 0.10, -0.35), 42.0)
	await _shoot("a1200_mon_front", t + Vector3(0.0, 0.02, 0.95), t, 34.0)
	await _shoot("a1200_mon_back", t + Vector3(-0.35, 0.20, -0.95), t, 34.0)
	await _shoot("a1200_mon_side", t + Vector3(0.95, 0.25, 0.15), t, 34.0)
	var cab := tv.shell() as Cbm1942Shell
	cab.set_door_open(true)
	await _wait(0.5)
	await _shoot("a1200_mon_door", t + Vector3(0.0, -0.05, 0.50), t + Vector3(0.0, -0.11, 0.15), 38.0)
	await _shoot("a1200_adapter", Vector3(-0.20, 0.16, -0.36), Vector3(-0.10, 0.02, -0.17), 34.0)
	await _shoot("a1200_adapter_side", Vector3(0.0, 0.03, -0.32), Vector3(-0.09, 0.02, -0.16), 34.0)
	await _shoot("a1200_brick", Vector3(-0.62, 0.22, -0.22), Vector3(-0.36, 0.03, -0.50), 34.0)
	await _shoot("a1200_brick_back", Vector3(-0.56, 0.20, -0.86), Vector3(-0.36, 0.03, -0.52), 34.0)
	await _shoot("a1200_three_quarter", Vector3(0.45, 0.42, 0.62), Vector3(0.0, 0.03, -0.02), 42.0)
	await _shoot("a1200_top", b + Vector3(0.0, 0.80, 0.02), b, 40.0)
	await _shoot("a1200_front", b + Vector3(0.0, 0.22, 0.65), b + Vector3(0.0, 0.03, 0.0), 40.0)
	await _shoot("a1200_back", Vector3(-0.05, 0.22, -0.65), Vector3(0.0, 0.03, -0.08), 42.0)
	await _shoot("a1200_ports_a", b + Vector3(0.12, 0.08, -0.36), b + Vector3(0.12, 0.02, -0.12), 40.0)
	await _shoot("a1200_ports_b", b + Vector3(-0.12, 0.08, -0.36), b + Vector3(-0.12, 0.02, -0.12), 40.0)
	await _shoot("a1200_right", Vector3(0.62, 0.12, 0.05), Vector3(0.20, 0.03, 0.0), 40.0)
	await _shoot("a1200_left", Vector3(-0.62, 0.12, 0.05), Vector3(-0.20, 0.03, 0.0), 40.0)
	await _shoot("a1200_keys", b + Vector3(0.10, 0.25, 0.22), b + Vector3(0.10, 0.03, 0.04), 40.0)
	_floor_mesh.visible = false
	await _shoot("a1200_under", b + Vector3(0.0, -0.75, 0.06), b, 40.0)
	_floor_mesh.visible = true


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


# ── --power ──────────────────────────────────────────────────────────────────

## `-- --power` (2026-12-16): the A1000's underside and its mains inlet. A bare A1000 at
## BARE_A1000, a second at A1000_AT with a C13 kettle lead's plug in its C14; prints what is
## drawn under the body (every mesh's triangles below the case's underside, grouped into
## clusters by node), checks the feet touch the rails and the plug seats square, and writes
## amigap_power_*.png: the underside from below, the inlet bare and with the lead in.
func _power_scene() -> void:
	var bare := await _system("amiga1000_desktop", BARE_A1000)
	var kit := await _system("amiga1000_desktop", A1000_AT)
	_under_report(bare)
	var port: PowerPort = null
	for n in kit.find_children("*", "PowerPort", true, false):
		port = n as PowerPort
	var cord := await _lead(ScenePersistence.LEAD_SCENES["power_cord"], A1000_AT + Vector3(-0.1, 0.05, -0.4)) as PowerCord
	if port != null and cord != null:
		cord.appliance_plug.freeze = false
		port.pick_up_object(cord.appliance_plug)
		await _frames(30)
		cord.wall_plug.freeze = true
		cord.wall_plug.global_position = A1000_AT + Vector3(-0.15, 0.01, -0.45)
	var plug := cord.appliance_plug if cord != null else null
	_ok(port != null and plug != null and port.picked_up_object == plug, "a C13 kettle lead seats in the A1000's C14")
	if port != null and plug != null:
		# The C13's chamfered corners are up (its mesh's +Y) and it goes in along the inlet's -Z.
		var to_sys := kit.global_transform.affine_inverse()
		var pb := (to_sys * plug.global_transform).basis
		_ok(pb.y.dot(Vector3.UP) > 0.99 and pb.z.dot(Vector3.BACK) > 0.99,
			"the plug stands chamfers up, in along +Z (y %s z %s)" % [pb.y, pb.z])
		var mouth := kit.get_model().get_node("ACInPort") as Node3D
		print("[amigap] inlet: port at %s (mouth %s), plug at %s" % [to_sys * port.global_position,
			to_sys * mouth.global_position, to_sys * plug.global_position])
	await _wait(1.0)
	var c := BARE_A1000
	var k := A1000_AT
	var inlet := Vector3(-0.098, 0.0195, -0.121)
	_floor_mesh.visible = false
	await _shoot("power_under", c + Vector3(0.0, -0.80, 0.02), c + Vector3(0.0, 0.03, 0.0), 40.0)
	await _shoot("power_under_front", c + Vector3(0.12, -0.25, 0.55), c + Vector3(0.0, 0.03, 0.08), 40.0)
	await _shoot("power_under_side", c + Vector3(0.60, -0.10, 0.10), c + Vector3(0.0, 0.02, 0.0), 42.0)
	await _shoot("power_under_back", c + Vector3(-0.10, -0.25, -0.60), c + Vector3(0.0, 0.03, -0.05), 40.0)
	_floor_mesh.visible = true
	await _shoot("power_front_low", c + Vector3(0.25, 0.03, 0.60), c + Vector3(0.0, 0.02, 0.0), 40.0)
	await _shoot("power_inlet", c + inlet + Vector3(0.0, 0.01, -0.12), c + inlet, 24.0)
	await _shoot("power_inlet_slant", c + inlet + Vector3(0.06, 0.03, -0.10), c + inlet, 26.0)
	await _shoot("power_back", c + Vector3(0.0, 0.06, -0.80), c + Vector3(0.0, 0.05, -0.16), 36.0)
	await _shoot("power_lead", k + inlet + Vector3(0.05, 0.05, -0.20), k + inlet + Vector3(0.0, 0.0, -0.02), 30.0)
	await _shoot("power_lead_side", k + inlet + Vector3(0.14, 0.02, -0.08), k + inlet + Vector3(0.0, 0.0, -0.02), 30.0)
	await _inlet_board()


# ── --rocker ─────────────────────────────────────────────────────────────────

## `-- --rocker` (2026-12-17): the A1000's ON/OFF rocker, a switch now, thrown OFF and ON
## (amigap_rocker_off/on: O, toward the back, in at OFF; I, toward the front, in at ON),
## and each computer's DRIVE lamp lit as PUAE lights it for DF0:'s motor (amigap_drive_*).
func _rocker_scene() -> void:
	var a1000 := await _system("amiga1000_desktop", BARE_A1000)
	var a500 := await _system("amiga500_wedge", BARE_A500)
	var m1000 := a1000.get_model()
	var m500 := a500.get_model()
	var rocker := m1000.power_rocker()
	_ok(rocker != null and not rocker.is_on(), "the A1000's POWER is a rocker, standing at OFF")
	var sw := BARE_A1000 + Vector3(-0.222, 0.062, 0.121)
	await _shoot("rocker_off", sw + Vector3(-0.07, 0.07, 0.05), sw, 22.0)
	await _shoot("rocker_off_top", sw + Vector3(-0.02, 0.12, 0.0), sw, 14.0)
	m1000.on_power_on()
	_ok(rocker != null and rocker.is_on(), "the A1000 on: its rocker stands at ON")
	await _shoot("rocker_on", sw + Vector3(-0.07, 0.07, 0.05), sw, 22.0)
	await _shoot("rocker_on_top", sw + Vector3(-0.02, 0.12, 0.0), sw, 14.0)
	for m: RetroSystemModel in [m500, m1000]:
		m.set_power_light(true)
		m.on_core_led(RetroSystemModel.PUAE_LED_DF0, true)
	await _shoot("drive_a500", BARE_A500 + Vector3(0.12, 0.20, 0.30), BARE_A500 + Vector3(0.19, 0.035, 0.03), 26.0)
	await _shoot("drive_a1000", BARE_A1000 + Vector3(0.10, 0.10, 0.45), BARE_A1000 + Vector3(0.17, 0.05, 0.165), 24.0)


## Every kind ConnectorShapes.iec_inlet draws, on a plate at INLET_BOARD: the top row in a
## cutout (flush, as the A1000's), the bottom row on the solid face standing 4 out of it.
const INLET_BOARD := Vector3(2.2, 0.3, 0.0)


func _inlet_board() -> void:
	var kinds := ["c14", "c18", "c8", "c8p"]
	var sts := {}
	var paint := {"plate": Color8(204, 195, 171), "core": Color8(22, 22, 22), "cavity": Color(0.02, 0.02, 0.02),
		"metal": Color8(176, 176, 170)}
	for r: String in paint:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		sts[r] = st
	var plate := ConnectorShapes.Sink.new(sts, Transform3D.IDENTITY)
	var pitch := 50.0
	var x0 := -pitch * 2.0
	var x1 := pitch * 2.0
	# The plate's face at z 0, 40 high a row: the top row's cutouts left open in it.
	ConnectorShapes.box(plate, "plate", Vector3(x0, -40.0, -20.0), Vector3(x1, 40.0, 0.0), ["+z"])
	ConnectorShapes.face(plate, "plate", ConnectorShapes.rrect(x1 - x0, 40.0, 0.0, 0, Vector2(0.0, -20.0)), 0.0)
	var x := x0
	for i in kinds.size():
		var at := Vector2(x0 + pitch * (float(i) + 0.5), 20.0)
		var cut := ConnectorShapes.iec_cutout(kinds[i]) * 0.5
		var left := at.x - pitch * 0.5
		var right := at.x + pitch * 0.5
		for r: Rect2 in [Rect2(left, 0.0, right - left, at.y - cut.y), Rect2(left, at.y + cut.y, right - left, 40.0 - at.y - cut.y),
				Rect2(left, at.y - cut.y, at.x - cut.x - left, cut.y * 2.0), Rect2(at.x + cut.x, at.y - cut.y, right - at.x - cut.x, cut.y * 2.0)]:
			ConnectorShapes.face(plate, "plate", ConnectorShapes.rrect(r.size.x, r.size.y, 0.0, 0, r.get_center()), 0.0)
		var top := ConnectorShapes.Sink.new(sts, Transform3D(Basis.IDENTITY, Vector3(at.x, at.y, 0.0) * 0.001))
		var made := ConnectorShapes.iec_inlet(top, kinds[i], 0.0, true)
		var low := ConnectorShapes.Sink.new(sts, Transform3D(Basis.IDENTITY, Vector3(at.x, -20.0, 4.0) * 0.001))
		var made2 := ConnectorShapes.iec_inlet(low, kinds[i], 4.0, false)
		_ok(int(made.get("tris", 0)) > 40 and int(made2.get("tris", 0)) > 40, "iec_inlet draws a %s in a cutout (%d triangles) and on a solid face (%d)"
			% [kinds[i], int(made.get("tris", 0)), int(made2.get("tris", 0))])
	var mesh := ArrayMesh.new()
	for r: String in paint:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, (sts[r] as SurfaceTool).commit_to_arrays())
		var m := StandardMaterial3D.new()
		m.albedo_color = paint[r]
		m.metallic = 0.7 if r == "metal" else 0.0
		m.roughness = 0.4 if r == "metal" else 0.6
		if r == "cavity":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mesh.surface_set_material(mesh.get_surface_count() - 1, m)
	var mi := MeshInstance3D.new()
	mi.name = "InletBoard"
	mi.mesh = mesh
	add_child(mi)
	mi.position = INLET_BOARD
	await _shoot("power_inlet_board", INLET_BOARD + Vector3(0.0, 0.0, 0.32), INLET_BOARD, 40.0)
	await _shoot("power_inlet_board_slant", INLET_BOARD + Vector3(0.14, 0.08, 0.22), INLET_BOARD, 42.0)


## Every mesh under `sys` with triangles below the underside (37 mm): their clusters (30 mm
## cells, merged), each with its node and its box (mm, the machine's frame). The feet must
## touch the rails above them.
func _under_report(sys: RetroSystem) -> void:
	var to_sys := sys.global_transform.affine_inverse()
	var drawn := {}
	for n in sys.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		var xf := to_sys * mi.global_transform
		var boxes: Array[AABB] = []
		for si in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(si)
			var v := arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
			var idx := PackedInt32Array()
			if arr[Mesh.ARRAY_INDEX] != null:
				idx = arr[Mesh.ARRAY_INDEX]
			var count := idx.size() if not idx.is_empty() else v.size()
			for t in range(0, count, 3):
				var p: Array[Vector3] = []
				for j in 3:
					p.append(xf * v[idx[t + j] if not idx.is_empty() else t + j] * 1000.0)
				var lo := p[0].min(p[1]).min(p[2])
				var hi := p[0].max(p[1]).max(p[2])
				if hi.y > 36.0:
					continue
				var tb := AABB(lo, hi - lo)
				var merged := false
				for i in boxes.size():
					if boxes[i].grow(3.0).intersects(tb):
						boxes[i] = boxes[i].merge(tb)
						merged = true
						break
				if not merged:
					boxes.append(tb)
		# Clusters a sweep left apart that touch after all (flat faces: zero-thick boxes).
		var again := true
		while again:
			again = false
			for i in boxes.size():
				for j in range(i + 1, boxes.size()):
					if boxes[i].grow(3.0).intersects(boxes[j].grow(0.01)):
						boxes[i] = boxes[i].merge(boxes[j])
						boxes.remove_at(j)
						again = true
						break
				if again:
					break
		drawn[str(sys.get_path_to(mi))] = boxes
		for b: AABB in boxes:
			print("[amigap] under: %s  x %.1f..%.1f  y %.1f..%.1f  z %.1f..%.1f" % [str(sys.get_path_to(mi)),
				b.position.x, b.end.x, b.position.y, b.end.y, b.position.z, b.end.z])
	# The feet, as DRAWN (the rubber's clusters): each one's top up in a rail's underside.
	var model := sys.get_model()
	var rubber := "Case/Case_%s" % RetroSystemModelAmiga1000.FOOT_RUBBER.to_html() if model is RetroSystemModelAmiga1000 else ""
	var feet: Array = drawn.get(str(sys.get_path_to(model)) + "/" + rubber, [])
	var feet_ok := feet.size() == 4 and model.has_method("rail_boxes")
	for f: AABB in feet:
		var rail_over := false
		for r: AABB in model.call("rail_boxes"):
			var rm := AABB(r.position * 1000.0, r.size * 1000.0)
			rail_over = rail_over or (f.end.y > rm.position.y and f.end.y < rm.position.y + 0.5 and f.position.y <= 0.01
				and rm.position.x <= f.position.x and rm.end.x >= f.end.x and rm.position.z <= f.position.z and rm.end.z >= f.end.z)
		print("[amigap] foot x %.1f..%.1f z %.1f..%.1f top %.1f: %s" % [f.position.x, f.end.x, f.position.z, f.end.z, f.end.y,
			"up in a rail" if rail_over else "UNDER NO RAIL"])
		feet_ok = feet_ok and rail_over
	_ok(feet_ok, "every foot of the A1000 stands under a rail")


func _finish() -> void:
	print("[amigap] %s (%d failed)" % ["ALL CHECKS PASSED" if _failures.is_empty() else "FAILURES", _failures.size()])
	for f in _failures:
		print("[amigap]   failed: %s" % f)
	get_tree().quit(0 if _failures.is_empty() else 1)

## `-- --orbit`: frames for a short film of each port panel with its leads in, the camera
## swinging round behind it (orbit_<name>_NNN.png; Tools' imageio encodes them).
func _orbit() -> void:
	if _out.is_empty() or not "--orbit" in OS.get_cmdline_user_args():
		return
	for row: Array in [
		["a500", Vector3(0.0, 0.03, -0.152), 0.42],
		["a1000", A1000_AT + Vector3(0.05, 0.06, -0.163), 0.45]]:
		var c: Vector3 = row[1]
		var r: float = row[2]
		var side := str(row[0]).ends_with("_side")
		for i in 72:
			var a := deg_to_rad(-55.0 + 110.0 * float(i) / 71.0)
			var dir := Vector3(sin(a), 0.0, -cos(a)) if not side else Vector3(cos(a), 0.0, sin(a))
			_cam.fov = 38.0
			_cam.position = c + dir * r + Vector3(0.0, 0.10 * r / 0.42, 0.0)
			_cam.look_at(c, Vector3.UP)
			await _frames(2)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(_out.path_join("orbit_%s_%03d.png" % [row[0], i]))
		print("[amigap] orbit %s: 72 frames" % row[0])
