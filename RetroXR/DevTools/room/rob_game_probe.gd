## R.O.B. playing a real game in a room, end to end. --game=gyromite (the default)
## and --game=stackup.
##
## GYROMITE: a real NES (fceumm) running
## Gyromite on a real set over the composite lead, R.O.B. standing in front of the
## set with the Gyro Set keyed into its slots, controller 2 standing in the gyro
## tray. Controller 1 works the game's DIRECT mode (each press makes the game flash
## a command at the screen), and R.O.B. reads it off the set's frames and does it:
## takes a gyro from the holder, spins it on the spinner and sets it on the red cap,
## which holds controller 2's A down. A port filter on port 2 records what the core
## is sent.
##
## STACK-UP: the Block Set laid out as its manual lays it out, the five blocks in one
## stack on tray 3, red on top. Stack-Up's DIRECT mode is a 3 x 3 panel of keys
## (LEFT UP RIGHT / blank blank blank / OPEN DOWN CLOSE, Professor Hector starting in
## the middle): each d-pad press makes him jump one key, and the key he lands on is
## the command the game flashes (measured, rob_flash_probe). The script takes red off
## the stack onto tray 4, then white onto the red, lifting clear before every turn:
## turned in at a block's height, a hand sweeps it off (NesRob._sweep).
##
## Windowed (a picture is the proof): every few frames are saved to --out for an mp4.
##
##   "$godot" --path RetroXR --resolution 960x540 --position 20,20 \
##       res://DevTools/room/rob_game_probe.tscn -- \
##       --root=<libretro root holding cores/fceumm_libretro.dll> \
##       --rom="<Gyromite (World).nes>" --out=<dir> [--game=gyromite|stackup]
##       [--leg=rob|off] [--nofilm] [--mod [--modzip=<container>]] [--plain]
## --plain plays Gyromite as a player does, on DIRECT's two-stop moves alone with no
## trip to the bottom to change the stops' parity: the gyro let go over the spinner
## from the top stop (it falls into the cup), taken again two stops down (the hands
## stop on its disc), let go over the red cap from stop 4 (14 mm over it).
##
## --mod mounts the checkout's RetroXR/mods/xenu.rob.zip in-process first (built by
## RetroXR-models' `python mods/build_mod.py xenu.rob --zip`): the robot and the
## pieces wear the models.
## --leg=off is the control: the robot is never switched on, so nothing reads the
## screen, nothing moves and A never reaches port 2 (Stack-Up: no block moves).
## DevTools/romm/nes_rob_romm_probe fetches the ROM from RomM.
extends Node3D

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const TV_SCENE := preload("res://Scenes/Objects/tv.tscn")
const ROB_SCENE := preload("res://Scenes/Objects/peripherals/rob/nes_rob.tscn")
const PAD_SCENE := preload("res://Scenes/Objects/controllers/nes/nes_controller.tscn")
const CABLE_SCENE := preload("res://Scenes/Objects/cables/mono_composite_cable.tscn")
const BITS := {"b": 0, "select": 2, "start": 3, "up": 4, "down": 5, "left": 6, "right": 7, "a": 8}
## Gyromite's DIRECT mode (measured): up/down move two stops, left/right one, A opens,
## B closes. The robot starts home: the middle, the top, open.
const SCRIPT := [
	["right", "to slot 4, over the holder"],
	["down", "down two"], ["down", "down two: lift 4, at the gyro's tube"],
	["b", "close: take the gyro"],
	["down", "down to the bottom (two, stops at five)"],
	["up", "up two"], ["up", "up two: lift 1"],
	["left", "turn"], ["left", "turn"], ["left", "turn: slot 1, the spinner"],
	["a", "open: the gyro stands on the spinner"],
	["wait", "spinning up"],
	["b", "close: take the spinning gyro"],
	["right", "to slot 2, over the red cap"],
	["down", "down two"], ["down", "down two: lift 5"],
	["a", "open: the gyro stands on the red cap"],
	["wait", "B held down"],
]
const SCRIPT_PLAIN := [
	["right", "to slot 4, over the holder"],
	["down", "down two"], ["down", "down two: lift 4, at the gyro's tube"],
	["b", "close: take the gyro"],
	["up", "up two"], ["up", "up two: the top"],
	["left", "turn"], ["left", "turn"], ["left", "turn: slot 1, the spinner"],
	["a", "open at the top: the gyro falls into the spinner's cup"],
	["wait", "spinning up"],
	["down", "down two: the hands stop on the gyro's disc"],
	["b", "close: take the spinning gyro"],
	["up", "up two: the top"],
	["right", "to slot 2, over the red cap"],
	["down", "down two"], ["down", "down two: lift 4, over the cap"],
	["a", "open: the gyro drops onto the red cap"],
	["wait", "B held down"],
]

var _root := ""
var _rom := ""
var _out := ""
var _leg := "rob"
var _film := true
var _frame := 0
var _shot := 0
var _cam: Camera3D = null
var _sys: RetroSystem = null
var _rob: NesRob = null
var _pad1: AnimatedController = null
var _pad2: AnimatedController = null
var _tray: RobGyroTray = null
var _tap: PortTap = null
var _fails: Array[String] = []
var _game := "gyromite"
var _trays: Dictionary = {}
## CORE frames between Hector's jumps (rob_flash_probe walked the panel at 400 and
## every jump landed). Counted on the core's own frames: paced by the room's, the
## presses drifted against the game and half of the walk went astray.
const STACKUP_PRESS_GAP := 400
## Stack-Up's DIRECT panel walked by Hector: [d-pad, what he lands on].
const STACKUP_SCRIPT := [
	["down", "DOWN: lift 1, onto the stack's top"], ["right", "CLOSE: take red"],
	["up", "(blank)"], ["left", "(blank)"], ["up", "UP: lift 0, red off white's cone"],
	["right", "RIGHT: to slot 4, tray 4"],
	["down", "(blank)"], ["left", "(blank)"], ["down", "DOWN: lift 1"],
	["up", "(blank)"], ["down", "DOWN: lift 2"], ["up", "(blank)"], ["down", "DOWN: lift 3"],
	["up", "(blank)"], ["down", "DOWN: lift 4"], ["up", "(blank)"], ["down", "DOWN: lift 5"],
	["left", "OPEN: red onto tray 4"],
	["right", "DOWN: at the bottom already"], ["up", "(blank)"], ["up", "UP: lift 4"],
	["down", "(blank)"], ["up", "UP: lift 3"], ["down", "(blank)"], ["up", "UP: lift 2"],
	["down", "(blank)"], ["up", "UP: lift 1"], ["down", "(blank)"], ["up", "UP: lift 0, clear of the stack"],
	["left", "LEFT: over tray 3"],
	["down", "(blank)"], ["right", "(blank)"], ["down", "DOWN: lift 1"], ["up", "(blank)"], ["down", "DOWN: lift 2"],
	["right", "CLOSE: take white"],
	["up", "(blank)"], ["left", "(blank)"], ["up", "UP: lift 1, white off blue's cone"],
	["right", "RIGHT: to tray 4"],
	["down", "(blank)"], ["left", "(blank)"], ["down", "DOWN: lift 2"], ["up", "(blank)"], ["down", "DOWN: lift 3"],
	["up", "(blank)"], ["down", "DOWN: lift 4"],
	["left", "OPEN: white onto the red"],
]
var _mod := false
var _plain := false
const ROB_PACK := "res://mods/xenu.rob.zip"
## --modzip=<path>: mount xenu.rob from another container instead (the NES platform
## pack that carries it, RetroXR-models mods/platform-packs/xenu.nes.zip).
static var rob_pack_path := ROB_PACK
static var _kept_mod: RetroMod = null
## And its api, which holds the ModHooks whose node_added connection does the dressing.
static var _kept_api: ModApi = null


class PortTap extends Node:
	var last_btn := 0
	var a_frames := 0
	func filter_port_input(_port: int, pad: Dictionary) -> Dictionary:
		last_btn = int(pad.get("btn", 0))
		if last_btn & (1 << ControllerBindings.JOYPAD_B):
			a_frames += 1
		return pad


func _ok(c: bool, what: String) -> void:
	print("[robgame] %s  %s" % ["PASS" if c else "FAIL", what])
	if not c:
		_fails.append(what)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--root="):
			_root = a.substr(7).replace("\\", "/")
		elif a.begins_with("--rom="):
			_rom = a.substr(6).replace("\\", "/")
		elif a.begins_with("--out="):
			_out = a.substr(6).replace("\\", "/")
		elif a.begins_with("--leg="):
			_leg = a.substr(6)
		elif a == "--nofilm":
			_film = false
		elif a == "--plain":
			_plain = true
		elif a == "--mod":
			_mod = true
		elif a.begins_with("--game="):
			_game = a.substr(7)
	get_tree().create_timer(600.0).timeout.connect(func() -> void:
		print("[robgame] TIMEOUT")
		get_tree().quit(1))
	get_tree().current_scene = self
	if not FileAccess.file_exists(_root.path_join("cores/fceumm_libretro.dll")) or not FileAccess.file_exists(_rom) or _out.is_empty():
		print("[robgame] need --root=, --rom= and --out=")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	if _mod:
		_ok(mount_rob_mod(get_tree()), "xenu.rob is mounted")
	await _stage()
	await _play()
	_finish()


## The xenu.rob mod, mounted and registered the way ModManager does.
static func mount_rob_mod(tree: SceneTree) -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--modzip="):
			rob_pack_path = a.substr(9).replace("\\", "/")
	if not FileAccess.file_exists(rob_pack_path):
		print("[robgame] no %s: build it with RetroXR-models' mods/build_mod.py xenu.rob --zip" % rob_pack_path)
		return false
	if not ProjectSettings.load_resource_pack(ProjectSettings.globalize_path(rob_pack_path), false):
		return false
	print("[robgame] xenu.rob from %s" % rob_pack_path)
	ModUids.register("xenu.rob")
	var json: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://mods/xenu.rob/mod.json"))
	var manifest := ModManifest.parse(json as Dictionary)
	var script := load(manifest.entry) as GDScript
	# Kept, as ModManager keeps a mod: a RetroMod, its ModApi and the ModHooks are all
	# RefCounted, and a dropped one dresses nothing, silently.
	_kept_mod = script.new() as RetroMod
	_kept_api = ModApi.new(manifest, ModHooks.new(tree))
	_kept_mod.register(_kept_api)
	print("[robgame] xenu.rob mounted")
	return true


func _physics() -> void:
	await get_tree().physics_frame


func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _process(_d: float) -> void:
	_frame += 1
	if _film and _cam != null and _frame % 3 == 0:
		var img := get_viewport().get_texture().get_image()
		if img != null:
			img.save_jpg(_out.path_join("f%05d.jpg" % _shot), 0.9)
			_shot += 1


func _stage() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.16, 0.17, 0.19)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.55, 0.58)
	e.ambient_light_energy = 0.8
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-55), deg_to_rad(30), 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)
	var floor_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4, 0.1, 4)
	col.shape = box
	floor_body.add_child(col)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box.size
	mesh.mesh = bm
	mesh.material_override = RobPrim.mat(Color(0.33, 0.27, 0.22), 0.8)
	floor_body.add_child(mesh)
	add_child(floor_body)
	floor_body.position = Vector3(0, -0.05, 0)

	_sys = SYSTEM_SCENE.instantiate() as RetroSystem
	_sys.systemid = "nes"
	_sys.core_directory = _root
	_sys.core_name = "fceumm"
	add_child(_sys)
	_sys.global_position = Vector3(0.45, 0.01, -0.35)
	var tv := TV_SCENE.instantiate() as RetroTV
	add_child(tv)
	tv.global_position = Vector3(0.0, 0.01, -0.55)
	_rob = ROB_SCENE.instantiate() as NesRob
	add_child(_rob)
	_rob.add_to_group("spawned")
	_pad1 = PAD_SCENE.instantiate() as AnimatedController
	add_child(_pad1)
	_pad1.global_position = Vector3(0.45, 0.02, 0.05)
	_pad2 = PAD_SCENE.instantiate() as AnimatedController
	add_child(_pad2)
	_pad2.global_position = Vector3(0.3, 0.02, 0.4)
	await _wait(20)
	# The robot faces the set, its eyes at the glass's height.
	var sc := RobEye.screen_center(tv)
	var eyes_h := RobPrim.rest_xform(RobGeometry.ROB, "EyesAnchor").origin.y
	_rob.freeze = true
	_rob.global_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(sc.x, 0.0, 0.45))
	if sc.y > eyes_h + 0.01:
		var stand := StaticBody3D.new()
		var scol := CollisionShape3D.new()
		var sbox := BoxShape3D.new()
		sbox.size = Vector3(0.40, sc.y - eyes_h, 0.36)
		scol.shape = sbox
		stand.add_child(scol)
		var smesh := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = sbox.size
		smesh.mesh = sm
		smesh.material_override = RobPrim.mat(Color(0.42, 0.34, 0.26), 0.7)
		stand.add_child(smesh)
		add_child(stand)
		stand.global_position = Vector3(sc.x, sbox.size.y * 0.5, 0.45)
		_rob.global_position.y = sbox.size.y
	print("[robgame] set's glass at %s, robot's eyes at %s" % [sc, _rob.rig("EyesAnchor").global_position])
	if _game == "stackup":
		# The Block Set: five trays, the blocks stacked on tray 3, the block hands.
		for p: RobPiece in RobSets.spawn("rob_block_set", self, _rob.global_transform):
			if p is RobBlockTray:
				_trays[(p as RobBlockTray).tray_slot] = p
		await _wait(6)
	else:
		# The Gyro Set onto the robot, controller 2 into the tray.
		for p: RobPiece in RobSets.spawn("rob_gyro_set", self, _rob.global_transform):
			if p is RobGyroTray:
				_tray = p
		await _wait(6)
		_tray.stand_pad(_pad2)
	# The lead: the NES's VIDEO and AUDIO to the set's composite input; the pads in.
	var cable := CABLE_SCENE.instantiate() as Node3D
	add_child(cable)
	cable.global_position = Vector3(0.25, 0.05, -0.3)
	await _wait(10)
	_port(_sys, "VideoOut").pick_up_object(cable.get_node("PlugA0"))
	_port(_sys, "AudioLOut").pick_up_object(cable.get_node("PlugA1"))
	_port(tv, "CompositePort").pick_up_object(cable.get_node("PlugB0"))
	_port(tv, "AudioLIn").pick_up_object(cable.get_node("PlugB1"))
	_sys.restore_controller_plug(0, _pad1.call("get_plug"))
	_sys.restore_controller_plug(1, _pad2.call("get_plug"))
	await _wait(20)
	_pad1.set_process(false)
	_pad1.set_physics_process(false)
	_tap = PortTap.new()
	add_child(_tap)
	_sys.set_input_filter(1, _tap)
	tv.set_power(true)
	_sys.rom_path = _rom
	_sys.toggle_power()
	var lib := _sys.get_libretro_node()
	var t0 := Time.get_ticks_msec()
	while (lib.GetCoreIdentity() as Dictionary).is_empty() and Time.get_ticks_msec() - t0 < 60000:
		await _physics()
	_ok(not (lib.GetCoreIdentity() as Dictionary).is_empty(), "fceumm runs %s" % _rom.get_file())
	_cam = Camera3D.new()
	add_child(_cam)
	_cam.fov = 52
	var target := _rob.global_position + Vector3(0.0, 0.10, -0.12)
	_cam.global_position = target + Vector3(0.42, 0.26, 0.42)
	_cam.look_at(target)
	_cam.current = true
	if _leg != "off":
		_rob.switch_slider().set_value(1.0)
	for p: Node in get_tree().get_nodes_in_group(RobPiece.GROUP):
		if p is RobGyroSpinner:
			(p as RobGyroSpinner).switch_slider().set_value(1.0)


func _port(body: Node, port_name: String) -> XRToolsSnapZone:
	return body.find_child(port_name, true, false) as XRToolsSnapZone


func _press(button: String) -> void:
	_pad1.call("_deliver_joypad", {"btn": 1 << int(BITS[button]), "alx": 0, "aly": 0, "arx": 0, "ary": 0})
	await _wait(6)
	_pad1.call("_deliver_joypad", {"btn": 0, "alx": 0, "aly": 0, "arx": 0, "ary": 0})
	await _wait(6)


## A press held for six of the CORE's frames.
func _press_core(button: String) -> void:
	var lib := _sys.get_libretro_node()
	_pad1.call("_deliver_joypad", {"btn": 1 << int(BITS[button]), "alx": 0, "aly": 0, "arx": 0, "ary": 0})
	var until := int(lib.GetFrameCount()) + 6
	while int(lib.GetFrameCount()) < until:
		await _physics()
	_pad1.call("_deliver_joypad", {"btn": 0, "alx": 0, "aly": 0, "arx": 0, "ary": 0})


func _idle(seconds: float) -> void:
	var t0 := Time.get_ticks_msec()
	await _wait(20)
	while not _rob.drive.is_idle() and Time.get_ticks_msec() - t0 < seconds * 1000.0:
		await _physics()
	await _wait(20)


func _play() -> void:
	var lib := _sys.get_libretro_node()
	# Into DIRECT, the second choice on both games' menus (Gyromite moves with SELECT,
	# Stack-Up with the d-pad), on the CORE's frames: paced by the room's, Stack-Up's
	# menu dropped the d-pad press now and then. 200/280/330 is rob_flash_probe's,
	# which never missed.
	for p: Array in [[200, "start"], [280, "down" if _game == "stackup" else "select"], [330, "start"]]:
		while int(lib.GetFrameCount()) < int(p[0]):
			await _physics()
		await _press_core(str(p[1]))
	await _wait(120)
	if _leg != "off":
		await _idle(30.0)
		_ok(_rob.watched_tv() != null, "the robot sees the set (%s)" % _rob.watched_system())
	if _game == "stackup":
		await _play_stackup()
		return
	var gyro: RobGyro = null
	for step: Array in (SCRIPT_PLAIN if _plain else SCRIPT):
		var what := str(step[0])
		if what == "wait":
			await _wait(150)
		else:
			await _press(what)
			await _idle(20.0)
		var held := _rob.held_piece()
		if held is RobGyro:
			gyro = held
		print("[robgame] %-6s %s -> turn %d lift %d %s, holding %s" % [what, step[1], _rob.drive.turn_index,
			_rob.drive.lift_index, "open" if _rob.drive.arms_open else "closed", held.name if held else "nothing"])
	if _leg == "off":
		_ok(gyro == null and _rob.drive.turn_index == RobDrive.CENTER, "control: switched off, the robot did nothing")
		_ok(_tap.a_frames == 0, "control: B never reached port 2")
		return
	_ok(gyro != null, "the robot took a gyro")
	_ok(gyro != null and gyro.mode == RobPiece.SEATED and gyro.host() == _tray, "the gyro stands on the tray's red cap")
	_ok(gyro != null and gyro.is_spinning(), "spinning (%.0f rpm)" % (gyro.rpm if gyro else 0.0))
	_ok(_tap.last_btn & (1 << ControllerBindings.JOYPAD_B) != 0, "controller 2's B (the red cap's) reaches port 2 (%d frames)" % _tap.a_frames)


func _play_stackup() -> void:
	var red: RobBlock = null
	var white: RobBlock = null
	# Past the PHASE screen first; then each jump given its time (STACKUP_PRESS_GAP).
	var lib := _sys.get_libretro_node()
	var next := int(lib.GetFrameCount()) + 240
	var k := 0
	for step: Array in STACKUP_SCRIPT:
		while int(lib.GetFrameCount()) < next:
			await _physics()
		await _press_core(str(step[0]))
		next += STACKUP_PRESS_GAP
		while int(lib.GetFrameCount()) < next - 20:
			await _physics()
		var held := _rob.held_piece() as RobBlock
		if held != null and held.block_color == 0:
			red = held
		if held != null and held.block_color == 1:
			white = held
		var shot: Image = _sys.get_libretro_node().call("GetVideoImage")
		if shot != null and not shot.is_empty():
			shot.save_png(_out.path_join("step_%02d.png" % k))
		k += 1
		print("[robgame] %-6s %s -> turn %d lift %d %s, holding %s" % [step[0], step[1], _rob.drive.turn_index,
			_rob.drive.lift_index, "open" if _rob.drive.arms_open else "closed", held.name if held else "nothing"])
	if _leg == "off":
		_ok(red == null and white == null and _rob.drive.turn_index == RobDrive.CENTER, "control: switched off, no block moved")
		return
	_ok(red != null and red.mode == RobPiece.SEATED and red.host() == _trays.get(4), "red came off the stack onto tray 4")
	_ok(white != null and white.mode == RobPiece.SEATED and white.host() == red, "white came off the stack onto the red")
	var top: RobPiece = (_trays[3] as RobPiece).occupant("BlockSeatAnchor")
	var n := 0
	while top != null and n < 6:
		n += 1
		var up := top.occupant("StackAnchor")
		if up == null:
			break
		top = up
	_ok(n == 3 and top is RobBlock and (top as RobBlock).block_color == 2, "tray 3 keeps green, yellow, blue (blue on top)")
	var knocked := 0
	for p: Node in get_tree().get_nodes_in_group(RobPiece.GROUP):
		if p is RobBlock and (p as RobPiece).mode == RobPiece.FREE:
			knocked += 1
	_ok(knocked == 0, "nothing was knocked over (%d loose)" % knocked)


func _finish() -> void:
	if _sys != null and _sys.is_powered_on:
		_sys.toggle_power()
	await _wait(30)
	print("[robgame] %d frames saved to %s" % [_shot, _out])
	print("[robgame] %s" % ("PASS" if _fails.is_empty() else "FAIL: " + ", ".join(_fails)))
	get_tree().quit(0 if _fails.is_empty() else 1)
