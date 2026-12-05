## The EyeToy filming the room for a real PS2 game: the real core, the real disc.
##
##     USERPROFILE=<a scratch home holding retroxr/probe_home.txt> \
##     "$godot" --path RetroXR --resolution 640x480 --position 20,20 \
##         res://DevTools/cores/eyetoy_feed_probe.tscn -- "--rom=<EyeToy: Play>" --shots=<dir>
##     ... -- ... --seconds=N  # how long to run once the core is up (default 150)
##     ... -- ... --usb=2      # the camera in the second socket (default 1)
##     ... -- ... --none       # control: no camera plugged in at all
##     ... -- ... --away       # control: the camera turned to face the OTHER wall
##     ... -- ... --wave=S     # from S seconds on, a hand waves where the game draws "Yes"
##     ... -- ... --room=bedroom  # in the game's bedroom instead of the two walls
##     ... -- ... --preview    # no core: write what the lens sees and the camera in its
##                             # room (lens.png, outside.png in --shots), then quit
##     ... -- ... --at=x,y,z --look=x,y,z   # the bedroom camera's place and aim
##     ... -- ... --furnish    # the bedroom's furniture is the player's save, which a
##                             # rig-less room lacks: stand the game's own pieces in
##                             # front of the camera (FURNITURE, in the camera's frame)
##
## --room loads Scenes/BedroomScene.tscn WITHOUT its PlayerRig (the rig restores the
## player's last save slot from user://, which a scratch USERPROFILE does not
## move), the ceiling globe at the 0.8 QualityManager gives it on desktop, and the
## camera stands in the middle of the room at about a TV's height looking level at
## the bed. Nothing in the room is placed from the eye under test.
##
## WINDOWED, never --headless: the lens draws the room, and the dummy renderer
## draws nothing.
##
## The room holds two walls, one in front of the camera and one behind it, each
## dark grey with ONE bright quarter, both on the camera's own right as it faces
## each: UP in front (yellow), DOWN behind (cyan). They are placed from the
## camera's stand and never from the eye under test, so a picture turned over, or
## a lens looking the wrong way, lights the wrong quarter in the game's picture.
## EyeToy: Play turns the sensor's mirror bit on, as a mirror would show the
## player, so both come out on the LEFT of the game's screen.
##
## The probe presses START (and CROSS) on port 0 now and then, to get past the
## title and into whatever screen shows the camera, and writes the game's picture
## every few seconds. Legs:
##   (default)  the camera in USB socket --usb: the yellow quarter, top left.
##   --none     no camera: "EyeToy USB camera ... not detected".
##   --away     the camera turned half round: the cyan quarter, bottom left.
##
## Measured with EyeToy: Play (USA) on RetroXR's LRPS2 (2026-12-05): its first
## camera screen is the "format the memory card?" Yes/No, drawn over the live
## picture, about 170 s in (the setup film before it ignores the pad); all three
## legs as above, and nothing but the hand ever leaves that screen (400 s
## without it). With --wave=200 the hand PLAYS: it says Yes, goes Single Player
## Game -> Beat Freak -> "Bangin'" and hits the top-right speaker (225, 500, 980
## points; 1111 the next round). EyeToy: Play 2 (USA) opens the camera at 18 s
## and shows its save prompt over the picture; --wave=150 confirms it ("Creating
## game data file") and goes on to the main menu, whose Start is top LEFT, out
## of the hand's way.
##
## In the bedroom (2026-12-05): `--room=bedroom --furnish --at=1.95,1.25,1.55
## --look=-1.5,0.55,-1.5` stands the camera on a nightstand in the corner looking
## across a sofa, bookcase, coffee table and TV; the game shows that room, mirrored,
## behind its title, its Playroom balloons and its menus, and --wave=240 starts it.
##
## The data root is written (the core's memory card, its settings), so this
## refuses to run unless the data root holds a file named probe_home.txt, which a
## player's never does. The scratch home wants `retroxr/probe_home.txt`,
## `retroxr/libretro/cores/pcsx2_libretro.dll` (RetroXR's LRPS2 with the EyeToy)
## and the BIOS in `retroxr/libretro/system/pcsx2/bios/`.
extends Node3D

const SYS_SCENE := "res://Scenes/Objects/system.tscn"
const EYE_TOY_SCENE := "res://Scenes/Objects/peripherals/eye_toy.tscn"
const MARKER := "probe_home.txt"
const RUN_SECONDS := 150.0
var _seconds := RUN_SECONDS
const SHOT_EVERY := 5.0
const BTN_START := 1 << 3
const BTN_CROSS := 1 << 8   # RETRO_DEVICE_ID_JOYPAD_A: the PlayStation's CROSS

## Far from the origin, where the boot splash stands.
const RIG_AT := Vector3(60.0, 1.2, 0.0)
const BEDROOM := "res://Scenes/BedroomScene.tscn"
## Where the camera stands in the bedroom, and what it looks toward (level): the
## bed, from bedroom_probe's "bed" framing.
const BEDROOM_CAMERA := Vector3(0.10, 1.10, 0.05)
const BEDROOM_LOOK := Vector3(2.10, 1.10, -1.60)
## Desktop's ceiling-globe energy (bedroom_probe: the scene authors 1.2).
const BEDROOM_GLOBE := 0.8
const WALL_RANGE := 1.6
const WALL_SIZE := 3.0

var _rom := ""
var _usb := 1
var _none := false
var _away := false
var _wave_from := -1.0
var _hand: MeshInstance3D = null
var _room := ""
var _preview := false
var _furnish := false
var _room_at := BEDROOM_CAMERA
var _room_look := BEDROOM_LOOK
## Where the camera stands, its +Z the way it looks: the two walls' place, or the room's.
var _rig := Transform3D(Basis.IDENTITY, RIG_AT)
## The head's tilt on its stand, degrees (up negative), for the room's aim.
var _tilt := 0.0
var _shots := ""
var _lib: Object = null


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var s := str(a)
		if s.begins_with("--rom="):
			_rom = s.substr("--rom=".length())
		elif s.begins_with("--usb="):
			_usb = int(s.substr("--usb=".length()))
		elif s.begins_with("--seconds="):
			_seconds = float(s.substr("--seconds=".length()))
		elif s == "--none":
			_none = true
		elif s.begins_with("--wave="):
			_wave_from = float(s.substr("--wave=".length()))
		elif s.begins_with("--room="):
			_room = s.substr("--room=".length())
		elif s == "--furnish":
			_furnish = true
		elif s == "--preview":
			_preview = true
		elif s.begins_with("--at="):
			_room_at = _vec(s.substr("--at=".length()))
		elif s.begins_with("--look="):
			_room_look = _vec(s.substr("--look=".length()))
		elif s == "--away":
			_away = true
		elif s.begins_with("--shots="):
			_shots = s.substr("--shots=".length())
			DirAccess.make_dir_recursive_absolute(_shots)
	get_tree().create_timer(_seconds + 180.0).timeout.connect(func() -> void:
		print("[probe] TIMEOUT")
		get_tree().quit(1))
	if not FileAccess.file_exists(DataPaths.media_root().path_join(MARKER)):
		print("[probe] refused: %s has no %s (this writes the data root)" % [DataPaths.media_root(), MARKER])
		get_tree().quit(1)
		return
	if _rom.is_empty() or not FileAccess.file_exists(_rom):
		print("[probe] need --rom=<path to an EyeToy disc image>")
		get_tree().quit(1)
		return
	var ok := await _run()
	get_tree().quit(0 if ok else 1)


func _run() -> bool:
	if _room.is_empty():
		_build_walls()
	elif not await _load_room():
		return false
	if _wave_from >= 0.0:
		_make_hand()
	var sys := (load(SYS_SCENE) as PackedScene).instantiate() as Node3D
	sys.set("systemid", "ps2")
	sys.set("rom_path", _rom)
	sys.set("core_name", "pcsx2")
	add_child(sys)
	sys.global_position = _rig * Vector3(0.0, -0.3, -0.5)
	await get_tree().process_frame
	var zones: Array = sys.controller_ports().usb_zones
	print("[probe] the console has %d USB sockets" % zones.size())

	var cam: EyeToy = null
	if not _none:
		cam = (load(EYE_TOY_SCENE) as PackedScene).instantiate() as EyeToy
		add_child(cam)
		cam.global_transform = _rig
		cam.set_tilt_degrees(_tilt)
		cam.freeze = true
		for i in 5:
			await get_tree().process_frame
		sys.call("restore_controller_plug", RetroSystem.USB_SLOT_BASE + _usb - 1, cam.get_plug())
		for i in 20:
			await get_tree().physics_frame
		print("[probe] EyeToy in USB socket %d: host %s, socket %d, feeds the camera %s"
			% [_usb, cam.host != null, cam.socket_index() + 1, cam.feeds_camera()])
		if _away:
			cam.global_basis = _rig.basis * Basis(Vector3.UP, PI)
			print("[probe] the camera turned to face the back wall")
		var opts := ForcedCoreOptions.eyetoy("pcsx2", "ps2", EyeToy.sockets_on(sys))
		print("[probe] options the console will pin: %s" % [opts])

	if _preview:
		await _write_preview(cam)
		return true
	sys.call("toggle_power")
	_lib = sys.call("get_libretro_node")
	var up := false
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 120000:
		await get_tree().process_frame
		if not (_lib.call("GetCoreIdentity") as Dictionary).is_empty():
			up = true
			break
	print("[probe] core up: %s after %d ms (core %s)" % [up, Time.get_ticks_msec() - t0, sys.call("resolve_core_name")])
	if not up:
		return false

	# No pad is in the console, so port 0 was told NONE and the core reads no
	# buttons from it: a joypad, for the presses below.
	_lib.SetControllerPortDevice(0, 1)
	var t1 := Time.get_ticks_msec()
	var next_shot := 0.0
	var next_press := 20.0
	var presses := 0
	var was_active := false
	var filming_seen := false
	while Time.get_ticks_msec() - t1 < _seconds * 1000.0:
		await get_tree().process_frame
		var at := (Time.get_ticks_msec() - t1) / 1000.0
		var active := bool(_lib.call("IsCameraActive")) if _lib.has_method("IsCameraActive") else false
		if active != was_active:
			was_active = active
			print("[probe] t=%5.1f  the core %s its camera%s" % [at, "STARTED" if active else "stopped",
				(" (%s)" % [_lib.call("GetCameraFrameSize")]) if active else ""])
		if cam != null and cam.eye().is_filming():
			filming_seen = true
		if _hand != null:
			_move_hand(at)
		if at >= next_press:
			await _tap(BTN_START if presses % 2 == 0 else BTN_CROSS)
			print("[probe] t=%5.1f  pressed %s" % [at, "START" if presses % 2 == 0 else "CROSS"])
			presses += 1
			next_press = at + 4.0
		if _shots.is_empty() or at < next_shot:
			continue
		next_shot = at + SHOT_EVERY * (1.0 if at < 150.0 else 3.0)
		_shot("%s/%s_%05.1f.png" % [_shots, _leg(), at])
	print("[probe] camera ever started: %s, the lens filmed for it: %s" % [was_active or filming_seen, filming_seen])
	sys.call("toggle_power")
	var t2 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t2 < 5000:
		await get_tree().process_frame
	return true


func _leg() -> String:
	if not _room.is_empty():
		return _room + ("_wave" if _wave_from >= 0.0 else "")
	if _none:
		return "none"
	if _wave_from >= 0.0:
		return "wave_usb%d" % _usb
	return ("away_usb%d" if _away else "usb%d") % _usb


func _tap(mask: int) -> void:
	_lib.SetJoypadState(0, mask, 0, 0, 0, 0)
	for i in 8:
		await get_tree().process_frame
	_lib.SetJoypadState(0, 0, 0, 0, 0, 0)


func _shot(path: String) -> void:
	var img: Image = _lib.call("GetVideoImage")
	if img == null or img.is_empty():
		return
	img = img.duplicate()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(path)


func _vec(text: String) -> Vector3:
	var p := text.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2])) if p.size() == 3 else Vector3.ZERO


## What the lens sees (its own place and angle of view, 4:3) and the camera in the
## room from behind and above, so a framing is chosen without a core.
func _write_preview(cam: EyeToy) -> void:
	var sv := SubViewport.new()
	sv.size = Vector2i(640, 480)
	sv.own_world_3d = false
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var view := Camera3D.new()
	view.near = 0.02
	sv.add_child(view)
	view.current = true
	var eye := cam.eye()
	view.global_transform = eye.global_transform
	view.fov = eye.lens_fov()
	await _save_view(sv, "lens.png")
	var b := eye.global_basis
	view.fov = 70.0
	view.global_position = eye.global_position + b.z * 0.9 + Vector3.UP * 0.35
	view.look_at(eye.global_position - b.z * 1.5, Vector3.UP)
	await _save_view(sv, "outside.png")


func _save_view(sv: SubViewport, file: String) -> void:
	for i in 10:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := sv.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(_shots.path_join(file))
	print("[probe] wrote %s" % _shots.path_join(file))


## Furniture for --furnish: [type, metres ahead of the camera, metres to its
## right, extra turn in degrees]. Every piece faces the camera, on the floor.
const FURNITURE := [
	["sofa_midcentury", 3.5, 0.0, 0.0],
	["coffee_table_mission", 2.6, 0.0, 0.0],
	["bookshelf_oak", 3.2, -1.0, 0.0],
	["tv_stand_mission", 3.0, 1.0, -30.0],
]


func _place_furniture() -> void:
	var right := -_rig.basis.x
	var ahead := _rig.basis.z
	var floor_at := Vector3(_rig.origin.x, 0.0, _rig.origin.z)
	for row: Array in FURNITURE:
		var path := ScenePersistence.scene_path_of(str(row[0]))
		if path.is_empty():
			print("[probe] no scene for %s" % row[0])
			continue
		var piece := (load(path) as PackedScene).instantiate() as Node3D
		add_child(piece)
		if piece is RigidBody3D:
			(piece as RigidBody3D).freeze = true
		var basis := _rig.basis * Basis(Vector3.UP, PI + deg_to_rad(float(row[3])))
		piece.global_transform = Transform3D(basis, floor_at + ahead * float(row[1]) + right * float(row[2]))
		print("[probe] %s at %s" % [row[0], piece.global_position])
		if str(row[0]).begins_with("tv_stand"):
			_tv_on(piece, basis)


## A nightstand under the camera, and the camera on its top (the stand's foot
## on the top; the head re-aimed from there, at the same target).
func _stand_on_nightstand() -> void:
	var stand := (load(ScenePersistence.scene_path_of("nightstand")) as PackedScene).instantiate() as Node3D
	add_child(stand)
	if stand is RigidBody3D:
		(stand as RigidBody3D).freeze = true
	stand.global_transform = Transform3D(_rig.basis * Basis(Vector3.UP, PI),
		Vector3(_rig.origin.x, 0.0, _rig.origin.z) - _rig.basis.z * 0.12)
	var top := 0.0
	for mi: Node in stand.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh != null and m.is_visible_in_tree():
			top = maxf(top, (m.global_transform * m.get_aabb()).end.y)
	_rig.origin.y = top + 0.001
	var look := _room_look - _rig.origin
	_tilt = -rad_to_deg(atan2(look.y, Vector2(look.x, look.z).length()))
	print("[probe] the camera on a nightstand, top %.3f m, head tilt %.1f" % [top, _tilt])


## The game's TV on the stand's top.
func _tv_on(stand: Node3D, basis: Basis) -> void:
	var top := 0.0
	for mi: Node in stand.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh != null:
			top = maxf(top, (m.global_transform * m.get_aabb()).end.y)
	var tv := (load("res://Scenes/Objects/tv.tscn") as PackedScene).instantiate() as Node3D
	add_child(tv)
	if tv is RigidBody3D:
		(tv as RigidBody3D).freeze = true
	var low := INF
	tv.global_transform = Transform3D(basis, stand.global_position)
	for mi: Node in tv.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh != null:
			low = minf(low, (m.global_transform * m.get_aabb()).position.y)
	tv.global_position.y = top + (stand.global_position.y - low)
	print("[probe] TV on the stand, top %.2f" % top)


## The bedroom, with no player rig, and the camera's place in it.
func _load_room() -> bool:
	if _room != "bedroom":
		print("[probe] --room=%s: only bedroom is set up" % _room)
		return false
	var room := (load(BEDROOM) as PackedScene).instantiate()
	var rig := room.get_node_or_null("PlayerRig")
	var removed := rig != null
	if removed:
		room.remove_child(rig)
		rig.free()
	add_child(room)
	for i in 30:
		await get_tree().process_frame
	LoadingOverlay.suspend()
	var globes := 0
	for node in get_tree().get_nodes_in_group("ceiling_light"):
		(node as Light3D).light_energy = BEDROOM_GLOBE
		globes += 1
	# Turned about Y only (the stand stands level); the head tilts to the aim.
	var look := _room_look - _room_at
	var flat := Vector3(look.x, 0.0, look.z).normalized()
	# A Basis looking at -Z: the camera looks along its +Z, so it is turned to -flat.
	_rig = Transform3D(Basis.looking_at(-flat, Vector3.UP), _room_at)
	_tilt = -rad_to_deg(atan2(look.y, Vector2(look.x, look.z).length()))
	if _furnish:
		_place_furniture()
		_stand_on_nightstand()
	print("[probe] bedroom loaded (rig removed: %s, %d ceiling globes at %.1f), camera at %s looking along %s, head tilt %.1f"
		% [removed, globes, BEDROOM_GLOBE, _room_at, _rig.basis.z, _tilt])
	return true


## Two walls facing the camera's place, front (+Z of the rig) and back (-Z). Each
## is dark grey with one bright quarter on the camera's right as it faces it: the
## world's -X while it looks along +Z (up), +X once turned to look along -Z
## (down). Unshaded: no light needed.
func _build_walls() -> void:
	var grey := _flat(Color(0.18, 0.18, 0.2))
	for front in [true, false]:
		var z := WALL_RANGE if front else -WALL_RANGE
		_quad(Vector3(0, 0, z), Vector2(WALL_SIZE, WALL_SIZE), grey, front)
		var q := WALL_SIZE * 0.25
		var at := Vector3(-q, q, z) if front else Vector3(q, -q, z)
		_quad(at + Vector3(0, 0, -0.01 if front else 0.01), Vector2(WALL_SIZE * 0.5, WALL_SIZE * 0.5),
			_flat(Color(1.0, 0.85, 0.1) if front else Color(0.1, 0.9, 1.0)), front)


## A hand-sized bright patch in front of the camera, where EyeToy: Play draws
## its "Yes" (top, right of the middle on its MIRRORED screen: so up and to the
## camera's LEFT, the world's +X). Made at the start, hidden until --wave's time.
## At 1.2 m the 35.4-degree lens takes in 0.77 m top to bottom and 1.02 across;
## "Yes" is drawn about 0.68 across and 0.1 down, which is 0.18 m left of the
## middle and 0.31 up.
const HAND_AT := Vector3(0.18, 0.31, 1.2)


func _make_hand() -> void:
	_hand = MeshInstance3D.new()
	var m := QuadMesh.new()
	m.size = Vector2(0.14, 0.18)
	_hand.mesh = m
	_hand.material_override = _flat(Color(1.0, 0.95, 0.9))
	_hand.visible = false
	add_child(_hand)
	_hand.global_transform = Transform3D(_rig.basis * Basis(Vector3.UP, PI), _rig * HAND_AT)


## A wave: side to side, 2.5 times a second, 0.12 m either way.
func _move_hand(at: float) -> void:
	var on := at >= _wave_from
	if on != _hand.visible:
		_hand.visible = on
		print("[probe] t=%5.1f  the hand %s" % [at, "starts waving over Yes" if on else "is down"])
	if on:
		_hand.global_position = _rig * (HAND_AT + Vector3(0.12 * sin(at * TAU * 2.5), 0, 0))


func _quad(at: Vector3, size: Vector2, mat: Material, front: bool) -> void:
	var mi := MeshInstance3D.new()
	var m := QuadMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = mat
	add_child(mi)
	# A QuadMesh faces +Z: the front wall turns to face -Z (back at the camera).
	mi.global_transform = Transform3D(Basis(Vector3.UP, PI) if front else Basis.IDENTITY, RIG_AT + at)


func _flat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat
