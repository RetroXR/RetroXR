## The Amiga 500 and 1000 on the REAL PUAE core, as a player gets them: the room's
## RetroSystem with the A500 wedge or the A1000 desktop, spawned from the Amiga card,
## its disks, 1010, A501, tank mouse and pad seated as a hand seats them. One leg per
## process (CLAUDE.md: one core, one leg). KEPT as an asserting probe (2026-12-15):
##
##   "$godot" --path RetroXR --resolution 320x240 --position 20,20 --disable-vsync \
##       --max-fps 60 res://DevTools/cores/amiga_core_probe.tscn -- --no-mods --leg=<leg> \
##       [--model=a1000|a1200] [--control]
##
## --disable-vsync: with the display asleep a windowed run is held to 4 fps and every wait
## below stretches tenfold. --no-mods: the game's own stand-ins.
##
## Legs (each asserts; `--control` runs the leg the check must FAIL on, so a PASS there
## means the check cannot tell the two apart):
##   nodisk     Kickstart 1.3's insert-disk screen.        control: Kickstart moved aside
##                                                         (put back at the end, or at the
##                                                         next run if this one died).
##   turrican   Turrican boots from DF0 onto a 1084S (CABLE 1084 + the stereo phono lead),
##              and its music reaches the room's buses.    control: no disk (silent Kickstart).
##   keyboard   CTRL + both Amiga keys on the machine's own keys (the A500's caps, the A1000's
##              keyboard unit) reset it: the screen leaves the hand, the POWER lamp blinks.
##                                                         control: no key pressed.
##   mouse      Lemmings' menu: the tank mouse in CONTROL PORT 1 moves the pointer.
##                                                         control: the mouse unplugged.
##   joystick   Turrican: the Amiga card's Primitive Controller (`--pad=<spawn>` another, e.g.
##              atari_2600_cx40) in CONTROL PORT 2 starts the game and runs right.
##                                                         control: the pad in CONTROL PORT 1.
##   lemmings   Disk 1 in the A500, disk 2 in a cabled 1010: DF1's lamp (core LED 4) lights
##              and the menu comes up without asking for disk 2.   control: no 1010.
##   a501       The A501's 512K: the core's savestate carries a 512K BRAM (slow RAM) chunk.
##                                                         control: no A501.
##   swap       A disk swapped live into DF0 while the 1010 holds one, each drive read from
##              the savestate's DSKn chunks: DF1 keeps disk 2. On RetroXR's PUAE build the
##              different disk goes into DF0 live; on the stock core it waits for the next
##              power-on (ExpansionLaunch.drive_list_swap; its replace call crashed the
##              process here), `--same` puts disk 1 back and DF0 shuts on it,
##              `--noreplace` closes the core's drive with no replace (the measurement that
##              the replace call is what crashed).            control: no 1010 (a live replace).
##   swap1010   Lemmings disk 1 in DF0, Turrican in the 1010; at 15 s the 1010's EJECT, the
##              disk taken out and Lemmings disk 2 pushed in, live. RetroXR's PUAE build:
##              DF1 empties, then holds disk 2, DF0 keeps disk 1, and the menu comes up
##              without asking for disk 2.  On the stock core (`--expect=stock`, the
##              control): DF1 keeps Turrican and Lemmings asks for disk 2.
##   install    The core download as the Cores tab does it (CoreDownloadManager.enqueue_core
##              "puae": CoreSources' release), then the DLL is checked to declare
##              puae_floppy_multidrive_dc. No machine.
##   --expect=fork|stock  asserts which PUAE the leg ran on (the running core's definitions,
##              RetroSystem.core_swaps_per_drive).
##   explore    `--df0=<file> [--df1=<file>] --explore=<secs>`: stills every 10 s, no checks.
##   film       swap1010 FILMED in the room for a video (run it at --resolution 1280x720):
##              disk 1 pushed into DF0, a 1084S on RGB, power on, the 1010's Turrican
##              ejected and Lemmings disk 2 pushed in live, then the read off DF1 and the
##              menu (the stock core: "insert disk 2"). Viewport frames as JPGs plus
##              frames.csv (index, real ms, shot, DF1 lamp) into <out>/film_<tag>/, for
##              Tools-side encoding; `--dry` only stands it up and stills each camera.
##              Asserts what swap1010 asserts about the drives and the menu.
##   --mods=<zip,...>  mounts those mod packs (a platform pack and its members) in-process
##              before anything spawns, with `--no-mods` still keeping the player's own out;
##              the A500 is then whatever model replaces the stand-in.
##
## Needs (desktop data root): PUAE, system/puae/kick34005.A500 (Kickstart 1.3) and
## capsimg.dll, and the four .ipf disks under roms/amiga (Turrican (USA), Speedball 2 -
## Brutal Deluxe (USA), Lemmings (USA) (Disk 1) and (Disk 2)): the owner's RomM downloads.
## Writes stills (and rec_* frame folders) to %LOCALAPPDATA%/retroxr_tools/amiga_core/
## (`--out=` elsewhere). Prints [amiga] lines; exits 1 on any FAIL.
extends Node3D

const MENU_SCRIPT := "res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"
const SYSTEMID := "amiga"
const TURRICAN := "Turrican (USA).ipf"
const SPEEDBALL := "Speedball 2 - Brutal Deluxe (USA).ipf"
const LEM1 := "Lemmings (USA) (Disk 1).ipf"
const LEM2 := "Lemmings (USA) (Disk 2).ipf"
const KICK := "kick34005.A500"
const KICK_1200 := "kick40068.A1200"
const MODEL_IDS := {"a500": "amiga500_wedge", "a1000": "amiga1000_desktop", "a1200": "amiga1200_wedge"}
const KICK_OFF := ".probe-off"

const K_F1 := 282
const K_F4 := 285
const K_SPACE := 32
const K_LCTRL := 306
const K_LAMIGA := 311
const K_RAMIGA := 312
## Lemmings (USA): seconds from power-on to its menu, and where the rating sign and the
## pointer are on the core's frame (measured from amiga_core_probe --leg=explore stills).
## The menu is up ~130 s after power-on at full speed (its intro runs first, and it reads
## disk 2 just before the menu); the rating sign is FUN / TRICKY / TAXING / MAYHEM in the
## box at the right; the pointer rests at the top left.
const LEM_MENU_S := 145.0
const LEM_RATING_RECT := Rect2i(560, 160, 70, 35)
const LEM_POINTER_RECT := Rect2i(30, 12, 40, 30)
## Turrican (USA): "PRESS FIRE TO START" ~35 s after power-on.
const TURRICAN_TITLE_S := 45.0
## The core's lamp for DF1 (libretro-uae retro_led_interface; amiga_1010's access_led).
const DF1_LED := 4

var _leg := "nodisk"
var _model := "a500"
var _control := false
var _explore := 0.0
var _out := ""
var _roms := ""
var _sysdir := ""
var _failures: Array[String] = []
var _menu: Node3D = null
var _sys: RetroSystem = null
var _lib: Libretro = null
var _disk_info: Array = []
var _leds: Dictionary = {}          # led -> times it went on
var _load_failed := ""
var _cam: Camera3D = null
var _kick_moved := false
var _savestate := PackedByteArray()
var _tag := ""
var _expect := ""
var _mod_zips: PackedStringArray = []
var _mod_hooks: ModHooks = null
var _mods_mounted: Array[String] = []


func _ok(cond: bool, msg: String) -> void:
	print("[amiga] %s  %s" % ["PASS" if cond else "FAIL", msg])
	if not cond:
		_failures.append(msg)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _ensure_menu() -> void:
	if _menu != null:
		return
	_menu = Node3D.new()
	add_child(_menu)
	_menu.set_script(load(MENU_SCRIPT))
	_menu.set_process(false)
	_menu.set_physics_process(false)
	_menu.set_process_input(false)
	_menu.set_process_unhandled_input(false)


func _known() -> Dictionary:
	var known := {}
	for n in get_tree().get_nodes_in_group("spawned"):
		known[n] = true
	return known


func _new_spawned(known: Dictionary, want: Callable) -> Node3D:
	for waited in 300:
		for n in get_tree().get_nodes_in_group("spawned"):
			if not known.has(n) and want.call(n):
				return n as Node3D
		await get_tree().process_frame
	return null


func _spawn_token(token: String, want: Callable) -> Node3D:
	_ensure_menu()
	var known := _known()
	await _menu.call("_on_spawn_requested", token)
	var n := await _new_spawned(known, want)
	if n is RigidBody3D:
		(n as RigidBody3D).freeze = true
	return n


func _token_for(pred: Callable) -> String:
	for item: Dictionary in SpawnCatalog.items_for(SYSTEMID):
		if pred.call(item):
			return SpawnCatalog.spawn_token(SYSTEMID, item)
	return ""


func _spawn_disk(file: String) -> RetroCartridge:
	_ensure_menu()
	var known := _known()
	await _menu.call("_on_spawn_cartridge_requested", _roms.path_join(file), file.get_basename(), SYSTEMID)
	var d := await _new_spawned(known, func(n: Node) -> bool: return n is RetroCartridge) as RetroCartridge
	if d != null:
		d.freeze = true
		d.global_position = Vector3(0.8, 0.3, 0.6 + 0.1 * _known().size())
	return d


func _spawn_unit(id: String, at: Vector3) -> RetroExpansion:
	var tok := _token_for(func(i: Dictionary) -> bool:
		return id in SpawnCatalog.spawn_token(SYSTEMID, i))
	if tok.is_empty():
		_ok(false, "the Amiga card offers %s" % id)
		return null
	var u := await _spawn_token(tok, func(n: Node) -> bool: return n is RetroExpansion) as RetroExpansion
	if u != null:
		u.global_position = at
	return u


# --- setup ---------------------------------------------------------------------------

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--leg="):
			_leg = a.get_slice("=", 1)
		elif a.begins_with("--model="):
			_model = a.get_slice("=", 1)
		elif a == "--control":
			_control = true
		elif a.begins_with("--explore="):
			_explore = float(a.get_slice("=", 1))
		elif a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a.begins_with("--tag="):
			_tag = a.get_slice("=", 1)
		elif a.begins_with("--expect="):
			_expect = a.get_slice("=", 1)
		elif a.begins_with("--mods="):
			_mod_zips = a.substr(7).split(",", false)
	var home := OS.get_environment("USERPROFILE").replace("\\", "/")
	_roms = home.path_join("retroxr/roms/amiga")
	_sysdir = CoreDownloadManager.default_system_dir("puae")
	if _out.is_empty():
		_out = OS.get_environment("LOCALAPPDATA").replace("\\", "/").path_join("retroxr_tools/amiga_core")
	DirAccess.make_dir_recursive_absolute(_out)
	print("[amiga] leg %s%s on the %s; system dir %s" % [_leg, " (CONTROL)" if _control else "", _model, _sysdir])
	var t0 := Time.get_ticks_msec()
	var beat := Timer.new()
	beat.wait_time = 10.0
	beat.autostart = true
	beat.timeout.connect(func() -> void:
		print("[amiga] beat %.0f s real, %d fps, core frame %d" % [(Time.get_ticks_msec() - t0) / 1000.0,
			Engine.get_frames_per_second(), _lib.GetFrameCount() if _lib != null and _sys.is_powered_on else -1]))
	add_child(beat)
	get_tree().create_timer(420.0).timeout.connect(func() -> void:
		print("[amiga] TIMEOUT")
		_finish())
	if _leg == "install":
		await _leg_install()
		_finish()
		return
	# A Kickstart left aside by a control leg that died is put back first.
	if FileAccess.file_exists(_sysdir.path_join(_kick() + KICK_OFF)) and not FileAccess.file_exists(_sysdir.path_join(_kick())):
		DirAccess.rename_absolute(_sysdir.path_join(_kick() + KICK_OFF), _sysdir.path_join(_kick()))
		print("[amiga] put back a Kickstart a dead control leg left aside")
	_ok(FileAccess.file_exists(_sysdir.path_join(_kick())), "%s is in PUAE's system dir" % _kick())
	# For the .ipf disks alone, under this platform's own name.
	if not _leg in ["nodisk", "keyboard"]:
		var caps := FirmwareRequirements.native_library_path("capsimg.dll")
		_ok(FileAccess.file_exists(_sysdir.path_join(caps)), "%s is in PUAE's system dir" % caps)
	if not _mod_zips.is_empty():
		_mount_mods()
	await _frames(5)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	_stage()
	var model_id: String = MODEL_IDS[_model]
	# A mounted mod's model that replaces the stand-in is the card's row now.
	var tok := _token_for(func(i: Dictionary) -> bool:
		return str(i.get("kind", "")) == "system" \
			and str(SystemModelRegistry.row_for(str(i.get("model_id", ""))).get("replaces", "")) == model_id)
	if tok.is_empty():
		tok = _token_for(func(i: Dictionary) -> bool:
			return str(i.get("kind", "")) == "system" and str(i.get("model_id", "")) == model_id)
	print("[amiga] spawning %s" % tok)
	_sys = await _spawn_token(tok, func(n: Node) -> bool: return n is RetroSystem) as RetroSystem
	if _sys == null:
		_ok(false, "the %s spawns from the Amiga card" % model_id)
		_finish()
		return
	_sys.global_transform = Transform3D.IDENTITY
	await _frames(30)
	_sys.build_lead_sockets()
	await _frames(5)
	_ok(_sys.amiga_machine() == _model, "the machine is an %s to the core (%s)" % [_model, _sys.amiga_machine()])
	var core := _sys.resolve_core_name()
	print("[amiga] core %s; BiosBoot no-content %s" % [core, BiosBoot.boots_with_no_content(core, SYSTEMID)])
	_ok(core == "puae", "the Amiga picks the installed PUAE (%s)" % core)
	_lib = _sys.get_libretro_node()
	_lib.disk_control_ready.connect(func(has: bool, count: int, index: int, ejected: bool) -> void:
		_disk_info = [has, count, index, ejected]
		print("[amiga] disk control: has=%s images=%d index=%d ejected=%s" % [has, count, index, ejected]))
	_lib.led_state.connect(func(led: int, on: bool) -> void:
		if on:
			_leds[led] = int(_leds.get(led, 0)) + 1
			if int(_leds[led]) <= 3:
				print("[amiga] led %d on (%d)" % [led, _leds[led]]))
	_lib.content_load_failed.connect(func(reason: String) -> void:
		_load_failed = reason
		print("[amiga] content_load_failed: %s" % reason.replace("\n", " | ")))
	_lib.savestate_ready.connect(func(data: PackedByteArray, _frame: int) -> void:
		_savestate = data)
	if _model == "a1000":
		await _a1000_keyboard()
	match _leg:
		"nodisk":
			await _leg_nodisk()
		"turrican":
			await _leg_turrican()
		"keyboard":
			await _leg_keyboard()
		"mouse":
			await _leg_mouse()
		"joystick":
			await _leg_joystick()
		"lemmings":
			await _leg_lemmings()
		"a501":
			await _leg_a501()
		"swap":
			await _leg_swap()
		"swap1010":
			await _leg_swap1010()
		"film":
			await _leg_film()
		"explore":
			await _leg_explore()
		_:
			_ok(false, "unknown leg %s" % _leg)
	_finish()


func _stage() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(8, 0.2, 8)
	shape.position = Vector3(0, -0.1, 0)
	floor_body.add_child(shape)
	add_child(floor_body)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(8, 8)
	floor_mesh.mesh = plane
	add_child(floor_mesh)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.5, 0)
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.5, 0.55)
	add_child(env)
	# A listener: a 3D voice with no camera is placed for nobody and every bus reads silence.
	_cam = Camera3D.new()
	add_child(_cam)
	_cam.current = true
	_cam.look_at_from_position(Vector3(0.0, 0.42, 0.55), Vector3(0, 0.02, 0))


func _a1000_keyboard() -> void:
	var kb := await _spawn_unit("amiga1000_keyboard", Vector3(0.0, 0.02, 0.40))
	if kb == null:
		return
	var lead := kb.get_lead()
	var sock := _sys.lead_socket("amiga1000_keyboard_plug")
	if lead != null and sock != null:
		lead.park_plug()
		await _frames(3)
		sock.pick_up_object(lead.plug)
		await _frames(10)
	_ok(kb.get_host() == _sys, "the A1000's keyboard on KYBD")


## A disk into the computer's own drive, as a hand drops it in the slot.
func _insert_df0(file: String) -> RetroCartridge:
	var d := await _spawn_disk(file)
	if d == null:
		_ok(false, "%s spawns as a disk" % file)
		return null
	d.freeze = false
	(_sys.get_node("CartridgeSlot") as XRToolsSnapZone).pick_up_object(d)
	await _frames(40)
	_ok(_sys.get_snapped_cartridge() == d, "%s in DF0 (kind %s)" % [file, d.kind()])
	return d


func _cable_1010(disk_file: String) -> RetroExpansion:
	var drive := await _spawn_unit("amiga_1010", Vector3(0.42, 0.035, -0.30))
	if drive == null:
		return null
	await _frames(10)
	var lead := drive.get_lead()
	var sock := _sys.lead_socket("amiga_disk_plug")
	if lead != null and sock != null:
		lead.park_plug()
		await _frames(3)
		sock.pick_up_object(lead.plug)
		await _frames(10)
	_ok(drive.get_host() == _sys, "the 1010's DB-23 in DISK DRIVE")
	if not disk_file.is_empty():
		var d := await _spawn_disk(disk_file)
		drive.restore_media_in_slot(d)
		await _frames(30)
		_ok(drive.get_loaded_media_path().ends_with(disk_file), "%s in the 1010" % disk_file)
	return drive


func _power_on() -> bool:
	print("[amiga] --- power on (forced %s)" % str(ForcedCoreOptions.puae_machine("puae", SYSTEMID,
		_sys.amiga_machine(), _sys.get_expansions().map(func(u: RetroExpansion) -> String: return u.expansion_id),
		_sys.amiga_mouse_port())))
	_sys.power_on()
	for i in 600:
		if _sys.is_powered_on or not _load_failed.is_empty():
			break
		await get_tree().process_frame
	print("[amiga] powered=%s rom_path=%s" % [_sys.is_powered_on, _sys.rom_path])
	if _sys.is_powered_on and not _expect.is_empty():
		# The running core's option definitions arrive with options_ready, a beat after load.
		for i in 300:
			if _sys.core_swaps_per_drive():
				break
			await get_tree().process_frame
		var fork := _sys.core_swaps_per_drive()
		print("[amiga] running PUAE: %s" % ("RetroXR's build (puae_floppy_multidrive_dc declared)" if fork else "the stock core (no puae_floppy_multidrive_dc)"))
		_ok(fork == (_expect == "fork"), "the running PUAE is the %s one" % _expect)
	return _sys.is_powered_on


func _frame() -> Image:
	var img := _lib.GetVideoImage() as Image
	if img == null or img.is_empty():
		return null
	# The core's own frame image: a copy, never converted in place (the video texture is
	# updated from it, and an RGB8 image made every update after it fail).
	img = img.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGB8)
	return img


func _shot(tag: String) -> Image:
	var img := _frame()
	var name := "%s%s_%s%s_%s.png" % [_model, "_control" if _control else "", _leg, _tag, tag]
	if img == null:
		print("[amiga] no frame for %s" % tag)
		return null
	img.save_png(_out.path_join(name))
	print("[amiga] still %s %dx%d -> %s" % [tag, img.get_width(), img.get_height(), _out.path_join(name)])
	return img


func _room_shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var name := "%s%s_%s_room_%s.png" % [_model, "_control" if _control else "", _leg, tag]
	img.save_png(_out.path_join(name))
	print("[amiga] room still -> %s" % _out.path_join(name))


## Fraction of pixels close to `c` (within `tol` per channel).
static func _share(img: Image, c: Color, tol := 0.12, rect := Rect2i()) -> float:
	if img == null:
		return 0.0
	var r := rect if rect.size != Vector2i.ZERO else Rect2i(Vector2i.ZERO, img.get_size())
	var hit := 0
	var n := 0
	for y in range(r.position.y, r.end.y, 2):
		for x in range(r.position.x, r.end.x, 2):
			var p := img.get_pixel(x, y)
			n += 1
			if absf(p.r - c.r) < tol and absf(p.g - c.g) < tol and absf(p.b - c.b) < tol:
				hit += 1
	return float(hit) / maxf(1.0, float(n))


## Mean absolute difference of two frames (0..1), over `rect` (all when empty).
static func _diff(a: Image, b: Image, rect := Rect2i()) -> float:
	if a == null or b == null or a.get_size() != b.get_size():
		return 1.0
	var r := rect if rect.size != Vector2i.ZERO else Rect2i(Vector2i.ZERO, a.get_size())
	var sum := 0.0
	var n := 0
	for y in range(r.position.y, r.end.y, 2):
		for x in range(r.position.x, r.end.x, 2):
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			sum += (absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b)) / 3.0
			n += 1
	return sum / maxf(1.0, float(n))


## Number of distinct colours (quantised), a crude "is there a picture" measure.
static func _colors(img: Image) -> int:
	if img == null:
		return 0
	var seen := {}
	for y in range(0, img.get_height(), 3):
		for x in range(0, img.get_width(), 3):
			var p := img.get_pixel(x, y)
			seen[(int(p.r * 15) << 8) | (int(p.g * 15) << 4) | int(p.b * 15)] = true
	return seen.size()


## The loudest bus peak over `secs` seconds, in dB.
func _loudness(secs: float) -> float:
	var loudest := -200.0
	var t := 0.0
	while t < secs:
		await _wait(0.25)
		t += 0.25
		for b in AudioServer.bus_count:
			loudest = maxf(loudest, maxf(AudioServer.get_bus_peak_volume_left_db(b, 0),
				AudioServer.get_bus_peak_volume_right_db(b, 0)))
	return loudest


## Stills every `step` s for `secs` (finding a game's timings: --explore=<secs>).
func _timeline(secs: float, step := 5.0) -> void:
	var t := 0.0
	while t < secs:
		await _wait(step)
		t += step
		print("[amiga] t=%d s: %d fps, core frame %d" % [int(t), Engine.get_frames_per_second(), _lib.GetFrameCount()])
		_shot("t%03d" % int(t))


# --- legs ----------------------------------------------------------------------------

func _leg_explore() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--df0="):
			await _insert_df0(a.get_slice("=", 1))
		elif a.begins_with("--df1="):
			await _cable_1010(a.get_slice("=", 1))
	if not await _power_on():
		_ok(false, "the machine powers on")
		return
	await _timeline(_explore if _explore > 0.0 else 60.0, 10.0)


## The ROM this machine starts on.
func _kick() -> String:
	return KICK_1200 if _model == "a1200" else KICK


## The colour its insert-disk screen is filled with: 1.3's white field, 3.1's purple one.
func _field() -> Color:
	return Color8(68, 17, 68) if _model == "a1200" else Color(1, 1, 1)


## The colour of the disk drawn on it.
func _disk_ink() -> Color:
	return Color8(34, 51, 136) if _model == "a1200" else Color(0.44, 0.44, 0.8)


func _leg_nodisk() -> void:
	if _control:
		_kick_moved = DirAccess.rename_absolute(_sysdir.path_join(_kick()), _sysdir.path_join(_kick() + KICK_OFF)) == OK
		print("[amiga] Kickstart moved aside: %s" % _kick_moved)
	var on := await _power_on()
	await _wait(8.0)
	var img := _shot("kickstart")
	await _room_shot("kickstart")
	# Kickstart 1.3's insert-disk screen: a white field, the hand holding the lilac disk
	# (measured 2026-12-15: four colours, white, black, the disk's blue and its shutter grey).
	# 3.1's is purple, with the tick, the ROM's version and a disk going into a drive
	# (measured 2026-12-27: field 0.92, the disk's blue 0.012).
	var field := _share(img, _field(), 0.1)
	var blue := _share(img, _disk_ink(), 0.08 if _model == "a1200" else 0.12)
	print("[amiga] insert-disk screen: field %.2f disk %.3f colours %d powered %s" % [field, blue, _colors(img), on])
	_ok(on and img != null and field > 0.5 and blue > 0.005,
		"Kickstart's insert-disk screen (field %.2f, disk %.3f)" % [field, blue])


func _leg_turrican() -> void:
	var mon := await _hook_up_1084s()
	if not _control:
		await _insert_df0(TURRICAN)
	if not await _power_on():
		_ok(false, "the machine powers on")
		return
	await _wait(TURRICAN_TITLE_S if not _control else 10.0)
	var img := _shot("title")
	await _room_shot("title")
	var loud := await _loudness(10.0)
	var img2 := _shot("title2")
	print("[amiga] %s: colours %d, white %.2f, loudest bus peak %.1f dB, leds %s" % [
		"Kickstart (no disk)" if _control else "Turrican", _colors(img2),
		_share(img2, Color(1, 1, 1), 0.1), loud, str(_leds)])
	_ok(_colors(img2) > 12 and _share(img2, Color(1, 1, 1), 0.1) < 0.5,
		"Turrican is on the screen, not Kickstart's (colours %d)" % _colors(img2))
	_ok(mon != null and AvSource.resolve(_sys, true).audio_sink == mon, "the computer's sound is routed to the 1084S")
	_ok(loud > -40.0, "the game's sound reaches the room's buses (loudest %.1f dB)" % loud)


const TV_SCENE := "res://Scenes/Objects/tv.tscn"


func _lead_scene(path: String, at: Vector3) -> Node3D:
	var lead := (load(path) as PackedScene).instantiate() as Node3D
	lead.position = at
	add_child(lead)
	lead.add_to_group("spawned")
	await _frames(10)
	return lead


func _out_port(channel: int) -> RcaPort:
	for p: Node in _sys.find_children("*", "RcaPort", true, false):
		var port := p as RcaPort
		if port.get_device() == _sys and port.direction == RcaPort.Direction.OUT \
				and port.channel == channel and port.connector == Connectors.PHONO:
			return port
	return null


## A Commodore 1084S behind the A500, as the Amiga card offers it: CABLE 1084 from RGB to
## LIN. RGB, the stereo phono lead from AUDIO L / R, switched on, on its RGB input.
func _hook_up_1084s() -> RetroTV:
	var tv := (load(TV_SCENE) as PackedScene).instantiate() as RetroTV
	tv.tv_model = "cbm_1084s"
	tv.freeze = true
	tv.position = Vector3(0.0, 0.153, -0.62)
	add_child(tv)
	tv.add_to_group("spawned")
	await _frames(30)
	var out := _sys.get_node_or_null("AmigaRgbOut") as AmigaRgbPort
	var din := tv.get_node_or_null("RgbDinIn") as XRToolsSnapZone
	var cable := await _lead_scene("res://Scenes/Objects/cables/amiga_1084_cable.tscn", Vector3(-0.1, 0.1, -0.4))
	if out != null and din != null:
		out.pick_up_object(cable.get_node("PlugA0"))
		din.pick_up_object(cable.get_node("PlugB0"))
	var sound := await _lead_scene("res://Scenes/Objects/cables/stereo_rca_cable.tscn", Vector3(0.0, 0.1, -0.4))
	var l := _out_port(RcaPort.Channel.AUDIO_L)
	var r := _out_port(RcaPort.Channel.AUDIO_R)
	if l != null and r != null:
		l.pick_up_object(sound.get_node("PlugA0"))
		(tv.get_node("AudioLIn") as RcaPort).pick_up_object(sound.get_node("PlugB0"))
		r.pick_up_object(sound.get_node("PlugA1"))
		(tv.get_node("AudioRIn") as RcaPort).pick_up_object(sound.get_node("PlugB1"))
	await _frames(60)
	var shell := tv.shell() as Cbm1084sShell
	if shell != null:
		shell.set_door_open(true)
		(shell.sliders["SignalSwitch"] as VRSlider).set_value(1.0)
		await _frames(5)
		shell.set_door_open(false)
	tv.set_power(true)
	await _frames(10)
	print("[amiga] 1084S: source %d, the A500 filed %s" % [tv.current_source, str(AvSource.resolve(_sys, true).audio_sink == tv)])
	_cam.look_at_from_position(Vector3(0.35, 0.55, 0.75), Vector3(0, 0.15, -0.35))
	return tv


func _press_key(code: int) -> bool:
	var m := _sys.get_model()
	var keys: Array = []
	if m != null and m.has_method("key_buttons"):
		keys = m.call("key_buttons")
	if keys.is_empty():
		for u in _sys.get_expansions():
			var kb := u.get_node_or_null(UnitKeyboard.NODE_NAME) as UnitKeyboard
			if kb != null:
				keys = kb.key_buttons()
	for k: VRButton in keys:
		if k.has_meta(&"retrok") and int(k.get_meta(&"retrok")) == code \
				or _key_code(k) == code:
			print("[amiga] pressing %s (RETROK %d)" % [k.name, code])
			k.button_pressed.emit()
			return true
	print("[amiga] no key for RETROK %d among %d" % [code, keys.size()])
	return false


func _key_code(k: VRButton) -> int:
	for m: StringName in [&"amiga_key", UnitKeyboard.KEY_META]:
		if k.has_meta(m):
			return int(k.get_meta(m))
	return -1


## CTRL and both Amiga keys pressed on the machine's own keyboard (the A500's caps, the
## A1000's keyboard unit), at Kickstart's insert-disk screen: the keyboard's reset. The
## screen leaves the hand for a moment and Kickstart turns the POWER lamp off and on again.
func _leg_keyboard() -> void:
	if not await _power_on():
		_ok(false, "the machine powers on")
		return
	await _wait(8.0)
	var before := _shot("kickstart")
	var led0 := int(_leds.get(0, 0))
	var least := 1.0
	if not _control:
		for code in [K_LCTRL, K_LAMIGA, K_RAMIGA]:
			_ok(_press_key(code), "RETROK %d is one of the machine's keys" % code)
	for i in 40:
		await _wait(0.1)
		var f := _frame()
		var w := _share(f, _field(), 0.1)
		if w < least:
			least = w
			if w < 0.5:
				_shot("reset")
	await _wait(6.0)
	var after := _shot("after")
	print("[amiga] CTRL-AMIGA-AMIGA: the least of Kickstart's field since %.2f; POWER lamp on %d -> %d times" % [
		least, led0, int(_leds.get(0, 0))])
	_ok(least < 0.5, "the screen left Kickstart's screen: the machine reset (field %.2f at least)" % least)
	_ok(int(_leds.get(0, 0)) > led0, "the POWER lamp went off and on again (%d -> %d)" % [led0, int(_leds.get(0, 0))])
	_ok(_share(after, _field(), 0.1) > 0.5, "and Kickstart's screen came back")


# --- controllers ---------------------------------------------------------------------

func _port_zone(socket: int) -> XRToolsSnapZone:
	return _sys.get_node_or_null("ControllerPort%d" % (socket + 1)) as XRToolsSnapZone


func _plug_in(plug: Node3D, socket: int) -> bool:
	if plug == null:
		return false
	if plug is RigidBody3D:
		(plug as RigidBody3D).freeze = false
	_sys.restore_controller_plug(socket, plug)
	await _frames(40)
	var zone := _port_zone(socket)
	return zone != null and zone.picked_up_object == plug


func _spawn_mouse(edition: String, socket: int) -> AmigaMouse:
	var m := await _spawn_token("%s_mouse" % edition, func(n: Node) -> bool: return n is AmigaMouse) as AmigaMouse
	if m == null:
		_ok(false, "the %s tank mouse spawns from the card" % edition)
		return null
	m.global_position = Vector3(0.36, 0.02, 0.22)
	var plug: Node3D = null
	for i in 90:
		plug = m.get("_cable_plug") as Node3D
		if plug != null:
			break
		await get_tree().process_frame
	if socket >= 0:
		_ok(await _plug_in(plug, socket), "the %s tank mouse in CONTROL PORT %d" % [edition, socket + 1])
	return m


## The Amiga card's own pad (its Primitive Controller), or `spawn` (another card's stick).
func _spawn_pad(spawn: String, socket: int) -> RetroController:
	var tok := spawn
	if tok.is_empty():
		tok = _token_for(func(i: Dictionary) -> bool: return str(i.get("spawn", "")) == SpawnCatalog.PRIMITIVE_CONTROLLER)
	var pad := await _spawn_token(tok, func(n: Node) -> bool: return n is RetroController) as RetroController
	if pad == null:
		_ok(false, "a pad spawns (%s)" % tok)
		return null
	pad.global_position = Vector3(-0.36, 0.03, 0.30)
	await _frames(20)
	var plug := pad.get_plug()
	print("[amiga] pad %s (%s): plug connector '%s'" % [pad.name, tok, plug.connector if plug != null else "none"])
	if socket >= 0:
		_ok(await _plug_in(plug, socket), "the pad's plug in CONTROL PORT %d" % (socket + 1))
	return pad


## Hold `mask` (libretro joypad bits) on a plugged pad for `secs`, as a hand would.
func _hold(pad: RetroController, mask: int, secs: float) -> void:
	(pad as AnimatedController).set_external_buttons(&"probe", mask)
	await _wait(secs)
	(pad as AnimatedController).set_external_buttons(&"probe", 0)


## Move a plugged mouse by `metres` of desk over `secs`, as a hand slides it.
func _slide(m: AmigaMouse, metres: Vector2, secs: float) -> void:
	var steps := int(secs * 60.0)
	for i in steps:
		m.set("_accum", (m.get("_accum") as Vector2) + metres / float(steps))
		await get_tree().process_frame


const JOY_B := 1 << 0
const JOY_UP := 1 << 4
const JOY_DOWN := 1 << 5
const JOY_LEFT := 1 << 6
const JOY_RIGHT := 1 << 7


func _leg_joystick() -> void:
	var stick := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pad="):
			stick = a.get_slice("=", 1)
	# CONTROL PORT 2 is the joystick port; the control puts the pad in CONTROL PORT 1.
	var pad := await _spawn_pad(stick, 0 if _control else 1)
	if pad == null:
		return
	await _insert_df0(TURRICAN)
	if not await _power_on():
		_ok(false, "the machine powers on")
		return
	await _wait(TURRICAN_TITLE_S)
	var title := _shot("title")
	await _hold(pad, JOY_B, 0.4)
	await _wait(35.0)
	var started := _shot("started")
	var d0 := _diff(title, started)
	print("[amiga] Turrican after FIRE: diff from the title %.4f" % d0)
	_ok(d0 > 0.05, "FIRE on the pad started Turrican (diff %.4f from the title)" % d0)
	# Standing still, then running right: the level scrolls and the player moves only for
	# the second (the idle pair is the scene's own animation).
	await _wait(3.0)
	var still := _shot("standing")
	await _wait(3.0)
	var still2 := _shot("standing2")
	var idle := _diff(still, still2)
	await _hold(pad, JOY_RIGHT, 3.0)
	var ran := _shot("ran_right")
	var d1 := _diff(still2, ran)
	print("[amiga] standing 3 s: diff %.4f; RIGHT for 3 s: diff %.4f" % [idle, d1])
	_ok(d1 > 0.03 and d1 > idle * 3.0, "RIGHT on the pad moved the player (diff %.4f, idle %.4f)" % [d1, idle])
	await _record("joystick", func() -> void: await _hold(pad, JOY_RIGHT | JOY_B, 3.0))


func _leg_mouse() -> void:
	await _insert_df0(LEM1)
	await _cable_1010(LEM2)
	# The control leaves the mouse on the desk, unplugged.
	var m := await _spawn_mouse("amiga500", -1 if _control else 0)
	if not await _power_on():
		_ok(false, "the machine powers on")
		return
	await _wait(LEM_MENU_S)
	var before := _shot("menu")
	await _slide(m, Vector2(0.03, 0.02), 1.0)
	await _wait(0.5)
	var after := _shot("moved")
	var d := _diff(before, after, LEM_POINTER_RECT)
	print("[amiga] Lemmings' pointer region before/after a slide: diff %.4f" % d)
	_ok(d > 0.004, "sliding the tank mouse moved the pointer (diff %.4f)" % d)
	await _record("mouse", func() -> void: await _slide(m, Vector2(-0.05, -0.03), 2.0))


func _leg_lemmings() -> void:
	await _insert_df0(LEM1)
	if not _control:
		await _cable_1010(LEM2)
	if not await _power_on():
		_ok(false, "the machine powers on")
		return
	print("[amiga] disk control at boot: %s" % str(_disk_info))
	await _wait(LEM_MENU_S)
	var menu := _shot("menu")
	# The menu's blue NEW LEVEL sign, not "Please insert the Lemmings disk 2 into any drive".
	var sign := _share(menu, Color8(68, 85, 187), 0.06, Rect2i(315, 150, 70, 40))
	_ok(sign > 0.3, "Lemmings reaches its menu without asking for disk 2 (NEW LEVEL sign %.2f)" % sign)
	print("[amiga] leds after the menu %s" % str(_leds))
	_ok(_disk_info.size() == 4 and int(_disk_info[1]) == (1 if _control else 2),
		"the core holds %d disk(s) (%s)" % [1 if _control else 2, str(_disk_info)])
	_ok(int(_leds.get(DF1_LED, 0)) > 0, "DF1's lamp lit: the game read the 1010 (leds %s)" % str(_leds))


func _leg_a501() -> void:
	if not _control:
		for c in _sys.find_children("*", "PortCover", true, false):
			(c as Node).queue_free()
		await _frames(3)
		var a501 := await _spawn_unit("amiga_a501", Vector3(-0.6, 0.3, 0.6))
		var trap := _sys.get_node_or_null(SystemExpansions.unit_socket_name("amiga_trapdoor")) as XRToolsSnapZone
		if a501 != null and trap != null:
			a501.freeze = false
			trap.pick_up_object(a501)
			await _frames(20)
		_ok(a501 != null and a501.get_host() == _sys, "the A501 in the trapdoor")
	if not await _power_on():
		_ok(false, "the machine powers on")
		return
	await _wait(6.0)
	_lib.RequestSaveState()
	for i in 300:
		if not _savestate.is_empty():
			break
		await get_tree().process_frame
	var chunks := _uae_chunks(_savestate)
	print("[amiga] savestate %d bytes, chunks %s" % [_savestate.size(), str(chunks)])
	var cram := int(chunks.get("CRAM", -1))
	var bram := int(chunks.get("BRAM", -1))
	_ok(cram >= 0, "the state carries Chip RAM (CRAM %d bytes)" % cram)
	_ok(bram >= 512 * 1024 - 64, "the core has the A501's 512K of slow RAM (BRAM %d bytes)" % bram)


## UAE savestate chunks: a 4-letter name, a 32-bit big-endian length (the header's 12 bytes
## included), flags. Returns name -> length of the first of each memory chunk found.
static func _uae_chunks(data: PackedByteArray) -> Dictionary:
	var out := {}
	for name: String in ["CRAM", "BRAM", "FRAM", "ROM ", "CPU ", "DSK0", "DSK1"]:
		var tag := name.to_ascii_buffer()
		var at := -1
		for i in range(0, data.size() - 12):
			if data[i] == tag[0] and data[i + 1] == tag[1] and data[i + 2] == tag[2] and data[i + 3] == tag[3]:
				at = i
				break
		if at >= 0:
			out[name] = (data[at + 4] << 24) | (data[at + 5] << 16) | (data[at + 6] << 8) | data[at + 7]
	return out


## A disk swapped live in the A500's own drive while the 1010 holds one: what each drive
## holds, read from the core's own savestate (a UAE DSKn chunk names its drive's image).
## The control has no 1010. DF0's swap is asserted; DF1 afterwards is REPORTED: PUAE's disk
## control is DF0's alone (its replace call ejects every drive), a limit of the core.
func _leg_swap() -> void:
	var d0 := await _insert_df0(LEM1)
	var drive: RetroExpansion = null
	if not _control:
		drive = await _cable_1010(LEM2)
	if not await _power_on():
		_ok(false, "the machine powers on")
		return
	await _wait(15.0)
	var at_boot := await _drives()
	print("[amiga] at boot: DF0 %s | DF1 %s" % [at_boot[0], at_boot[1]])
	_ok(str(at_boot[0]).contains("Disk 1"), "DF0 holds Lemmings disk 1 at boot (%s)" % at_boot[0])
	if not _control:
		_ok(str(at_boot[1]).contains("Disk 2"), "DF1 holds Lemmings disk 2 at boot (%s)" % at_boot[1])
	# EJECT on the A500, the disk taken away, Speedball 2 pushed in.
	print("[amiga] --- EJECT on the A500")
	_sys.press_eject()
	await _wait(1.5)
	if is_instance_valid(d0):
		d0.picked_up.emit(d0)
		d0.freeze = true
		d0.global_position = Vector3(1.2, 0.3, 1.2)
	await _frames(5)
	var out := await _drives()
	print("[amiga] DF0 ejected: DF0 %s | DF1 %s; rom_path %s" % [out[0], out[1], _sys.rom_path])
	if "--noreplace" in OS.get_cmdline_user_args():
		# Experiment: close the core's drive on the image already in slot 0, no replace call.
		print("[amiga] --- SetDiskEjectState(false) alone, no ReplaceDiskImage")
		_lib.SetDiskEjectState(false)
		await _wait(3.0)
		var back := await _drives()
		print("[amiga] closed again: DF0 %s | DF1 %s" % [back[0], back[1]])
		return
	var again := SPEEDBALL
	if "--same" in OS.get_cmdline_user_args():
		again = LEM1
	await _insert_df0(again)
	await _wait(3.0)
	var after := await _drives()
	print("[amiga] %s in DF0: DF0 %s | DF1 %s; rom_path %s; disk control %s" % [again, after[0], after[1], _sys.rom_path, str(_disk_info)])
	_ok(_sys.is_powered_on, "the machine survived the live swap")
	if _control:
		_ok(str(after[0]).contains(again.get_basename()), "the live swap put %s in DF0 (%s)" % [again, after[0]])
	else:
		_ok(str(out[1]).contains("Disk 2"), "ejecting DF0 left DF1's disk in (%s)" % out[1])
		_ok(str(after[1]).contains("Disk 2"), "after the swap DF1 still holds Lemmings disk 2 (%s)" % after[1])
		_ok(drive != null and drive.get_loaded_media_path().ends_with(LEM2), "the room's 1010 still shows disk 2")
		if again == LEM1:
			_ok(str(after[0]).contains("Disk 1"), "the same disk back: DF0 shut on it (%s)" % after[0])
		elif _sys.core_swaps_per_drive():
			# RetroXR's PUAE build replaces DF0: alone: the guard is lifted, the swap is live.
			_ok(str(after[0]).contains("Speedball"), "the fork: %s went into DF0 live (%s)" % [again, after[0]])
		else:
			# A different disk waits for the next power-on (ExpansionLaunch.drive_list_swap).
			_ok(str(after[0]).is_empty(), "%s waits for the next power-on: DF0 empty to the core (%s)" % [again, after[0]])
			print("[amiga] --- power cycle")
			_sys.power_off()
			await _wait(2.0)
			_disk_info = []
			await _power_on()
			await _wait(8.0)
			var cycled := await _drives()
			print("[amiga] after a power cycle: DF0 %s | DF1 %s" % [cycled[0], cycled[1]])
			_ok(str(cycled[0]).contains("Speedball") and str(cycled[1]).contains("Disk 2"),
				"after a power cycle DF0 holds Speedball 2 and DF1 Lemmings disk 2 (%s | %s)" % [cycled[0], cycled[1]])
	_shot("after_swap")


## Lemmings disk 1 in DF0 and another disk (Turrican) in the 1010, then disk 2 swapped into
## the 1010 live, as a hand does it: its EJECT, the disk taken, the new one pushed in.
func _leg_swap1010() -> void:
	await _insert_df0(LEM1)
	var drive := await _cable_1010(TURRICAN)
	if drive == null:
		_ok(false, "the 1010 is cabled")
		return
	if not await _power_on():
		_ok(false, "the machine powers on")
		return
	var t_on := Time.get_ticks_msec()
	await _wait(15.0)
	var at_boot := await _drives()
	print("[amiga] at boot: DF0 %s | DF1 %s" % [at_boot[0], at_boot[1]])
	_ok(str(at_boot[0]).contains("Disk 1") and str(at_boot[1]).contains("Turrican"),
		"at boot DF0 holds Lemmings disk 1 and DF1 Turrican (%s | %s)" % [at_boot[0], at_boot[1]])
	var fork := _sys.core_swaps_per_drive()
	print("[amiga] --- EJECT on the 1010")
	var old := drive.get_media()
	drive.call("_on_open_pressed")
	await _wait(1.5)
	if is_instance_valid(old):
		old.picked_up.emit(old)
		old.freeze = true
		old.global_position = Vector3(1.2, 0.3, -1.2)
	await _wait(2.0)
	var out := await _drives()
	print("[amiga] 1010 emptied: DF0 %s | DF1 %s" % [out[0], out[1]])
	print("[amiga] --- Lemmings disk 2 into the 1010")
	var d2 := await _spawn_disk(LEM2)
	var slot: Variant = drive.get("_slot")
	if d2 != null and slot != null:
		d2.freeze = false
		(slot.slot as XRToolsSnapZone).pick_up_object(d2)
		await _frames(40)
		if not drive.get_media_path().ends_with(LEM2):
			print("[amiga] the slot's zone did not take it; seated as a restore does")
			drive.restore_media_in_slot(d2)
			await _frames(30)
	_ok(drive.get_loaded_media_path().ends_with(LEM2), "Lemmings disk 2 in the 1010 (%s)" % drive.get_loaded_media_path())
	await _wait(3.0)
	var after := await _drives()
	print("[amiga] disk 2 in the 1010: DF0 %s | DF1 %s; disk control %s" % [after[0], after[1], str(_disk_info)])
	_ok(_sys.is_powered_on, "the machine survived the 1010 swap")
	_shot("after_1010_swap")
	if fork:
		_ok(str(out[1]).is_empty() and str(out[0]).contains("Disk 1"),
			"the fork: the 1010's disk out empties DF1 alone (%s | %s)" % [out[0], out[1]])
		_ok(str(after[1]).contains("Disk 2") and str(after[0]).contains("Disk 1"),
			"the fork: disk 2 is in DF1 live, DF0 keeps disk 1 (%s | %s)" % [after[0], after[1]])
	else:
		_ok(str(after[1]).contains("Turrican") and str(after[0]).contains("Disk 1"),
			"the stock core: DF1 still holds Turrican, the swap waits for the next power-on (%s | %s)" % [after[0], after[1]])
	var leds_before := int(_leds.get(DF1_LED, 0))
	var left := LEM_MENU_S - (Time.get_ticks_msec() - t_on) / 1000.0
	if left > 0.0:
		await _wait(left)
	var menu := _shot("menu")
	var sign := _share(menu, Color8(68, 85, 187), 0.06, Rect2i(315, 150, 70, 40)) if menu != null else 0.0
	print("[amiga] leds after the menu %s (DF1 %d before the wait)" % [str(_leds), leds_before])
	if fork:
		_ok(sign > 0.3, "the fork: Lemmings reaches its menu off the live-swapped disk 2, no power cycle (NEW LEVEL sign %.2f)" % sign)
		_ok(int(_leds.get(DF1_LED, 0)) > leds_before, "DF1's lamp lit after the swap: the game read the 1010 (%s)" % str(_leds))
	else:
		_ok(sign < 0.1, "the stock core: no menu, Lemmings asks for disk 2 (NEW LEVEL sign %.2f)" % sign)


# --- mods and film -------------------------------------------------------------------

## Each --mods pack mounted and its members, then the pack itself, registered the way
## ModManager does (sega_cd2_probe's arrangement): ids from res://mods/<pack>/mod.json.
func _mount_mods() -> void:
	_mod_hooks = ModHooks.new(get_tree())
	for zip: String in _mod_zips:
		var path := zip.replace("\\", "/")
		if not ProjectSettings.load_resource_pack(path, false):
			_ok(false, "the pack %s mounts" % path)
			continue
		var top := path.get_file().get_basename()
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://mods/%s/mod.json" % top))
		if not data is Dictionary:
			_ok(false, "%s carries res://mods/%s/mod.json" % [path.get_file(), top])
			continue
		var ids: Array[String] = []
		for m: String in ModManifest.parse(data as Dictionary).members:
			ids.append(m)
		ids.append(top)
		for id in ids:
			_register_mod(id)
	print("[amiga] mods registered: %s" % ", ".join(_mods_mounted))


func _register_mod(id: String) -> void:
	ModUids.register(id)
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://mods/%s/mod.json" % id))
	if not data is Dictionary:
		_ok(false, "mod %s has a mod.json" % id)
		return
	var manifest := ModManifest.parse(data as Dictionary)
	if manifest.entry.is_empty():
		return
	var script := load(manifest.entry) as GDScript
	if script == null:
		_ok(false, "mod %s: its entry script loads (%s)" % [id, manifest.entry])
		return
	var api := ModApi.new(manifest, _mod_hooks)
	(script.new() as RetroMod).register(api)
	_ok(not api.failed(), "mod %s %s registers %s" % [id, manifest.version, "; ".join(api.problems())])
	if not api.failed():
		_mods_mounted.append(id)


var _film_dir := ""
var _film_on := false
var _film_step := 0.25
var _film_shot := ""
var _film_n := 0
var _film_t0 := 0
var _film_csv: FileAccess = null
var _film_drive: RetroExpansion = null
var _film_tv: RetroTV = null


## Viewport frames every `_film_step` real seconds while `_film_on`: a JPG each (written
## off the main thread) and a frames.csv line saying when, which shot and DF1's lamp.
func _film_start() -> void:
	_film_dir = _out.path_join("film_%s%s%s" % [_model, _tag, "_control" if _control else ""])
	DirAccess.make_dir_recursive_absolute(_film_dir)
	for f in DirAccess.get_files_at(_film_dir):
		DirAccess.remove_absolute(_film_dir.path_join(f))
	_film_csv = FileAccess.open(_film_dir.path_join("frames.csv"), FileAccess.WRITE)
	_film_csv.store_line("n,ms,shot,df1")
	_film_on = true
	_film_t0 = Time.get_ticks_msec()
	_film_loop()
	print("[amiga] filming into %s" % _film_dir)


func _film_loop() -> void:
	var last := -100000
	while _film_on:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_msec()
		if now - last < int(_film_step * 1000.0) - 5:
			continue
		last = now
		var img := get_viewport().get_texture().get_image()
		var path := _film_dir.path_join("f%05d.jpg" % _film_n)
		BackgroundTask.start(func() -> void: img.save_jpg(path, 0.92))
		var lit := _film_drive != null and bool(_film_drive.get("_led_on"))
		_film_csv.store_line("%d,%d,%s,%d" % [_film_n, now - _film_t0, _film_shot, 1 if lit else 0])
		_film_n += 1


func _film_stop() -> void:
	_film_on = false
	await _frames(3)
	for i in 600:
		if BackgroundTask.pending() == 0:
			break
		await get_tree().process_frame
	if _film_csv != null:
		_film_csv.close()
	print("[amiga] filmed %d frames over %.1f s" % [_film_n, (Time.get_ticks_msec() - _film_t0) / 1000.0])


## A shot: the camera placed for `shot`, frames every `step` s from now on.
func _film_cut(shot: String, step: float) -> void:
	_film_shot = shot
	_film_step = step
	var a500 := _sys.global_position
	var drive := _film_drive.global_position if _film_drive != null else a500
	var mon := _film_tv.global_position if _film_tv != null else a500
	match shot:
		"wide":
			var c := (a500 + drive + mon) / 3.0
			_cam.look_at_from_position(c + Vector3(0.20, 0.30, 0.68), c + Vector3(0.0, 0.03, 0.0))
		"df0":
			var z := _sys.get_node("CartridgeSlot") as Node3D
			_cam.look_at_from_position(z.global_position + Vector3(0.24, 0.12, 0.20), z.global_position + Vector3(0.04, 0, 0))
		"drive":
			_cam.look_at_from_position(drive + Vector3(0.05, 0.08, 0.27), drive + Vector3(0.0, 0.0, 0.08))
		"drivemon":
			var c := (drive + mon) / 2.0
			_cam.look_at_from_position(c + Vector3(0.18, 0.16, 0.62), c + Vector3(0.0, 0.03, 0.0))
		"lamp":
			# Close on the 1010's front, its busy lamp (the shell's led_node) in the middle.
			var led := _film_drive.find_child("BusyLED", true, false) as Node3D if _film_drive != null else null
			# The node sits at the shell's origin; the lamp is where its mesh is.
			var at := drive + Vector3(0.0, 0.0, 0.11)
			if led is MeshInstance3D and (led as MeshInstance3D).mesh != null:
				at = led.global_transform * (led as MeshInstance3D).mesh.get_aabb().get_center()
			_cam.look_at_from_position(at + Vector3(-0.03, 0.035, 0.12), at + Vector3(-0.025, 0.0, 0.0))
			print("[amiga] the 1010's lamp %s at %s" % ["found" if led != null else "NOT found", at])
		"monitor":
			_cam.look_at_from_position(mon + Vector3(0.0, 0.06, 0.52), mon + Vector3(0.0, 0.03, 0.0))
	print("[amiga] shot %s, a frame every %.3f s" % [shot, step])


## Which way a seated thing comes out of `host`: the host's axis nearest the seat.
static func _out_of(host: Node3D, at: Vector3) -> Vector3:
	var local := host.global_transform.affine_inverse() * at
	var b := host.global_transform.basis.orthonormalized()
	if absf(local.x) >= absf(local.z):
		return b.x * signf(local.x)
	return b.z * signf(local.z)


## A disk carried from `out` metres outside its seat to the seat over `secs`, as a hand
## pushes it, then seated by `seat` (the snap zone's own pick-up).
func _film_push(d: RetroCartridge, seated: Transform3D, out_dir: Vector3, secs: float, seat: Callable) -> void:
	d.freeze = true
	d.global_transform = Transform3D(seated.basis, seated.origin + out_dir * 0.16 + Vector3(0, 0.03, 0))
	var tw := create_tween()
	tw.tween_property(d, "global_position", seated.origin + out_dir * 0.05, secs * 0.6) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(d, "global_position", seated.origin, secs * 0.4)
	await tw.finished
	d.freeze = false
	await seat.call()


## Where a disk rests in DF0, from a stand-in disk seated and taken out again before power-on.
func _df0_seat() -> Transform3D:
	var zone := _sys.get_node("CartridgeSlot") as XRToolsSnapZone
	var probe := await _spawn_disk(SPEEDBALL)
	probe.freeze = false
	zone.pick_up_object(probe)
	await _frames(40)
	var t := probe.global_transform
	zone.drop_object()
	await _frames(5)
	probe.queue_free()
	await _frames(5)
	return t


func _leg_film() -> void:
	_film_tv = await _hook_up_1084s()
	_film_drive = await _cable_1010(TURRICAN)
	if _film_drive == null:
		_ok(false, "the 1010 is cabled")
		return
	# Its front (the slot, the lamp) to the camera, beside the computer, on a desk-coloured floor.
	_film_drive.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.40, 0.035, -0.20))
	for c in get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is PlaneMesh:
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.36, 0.27, 0.2)
			m.roughness = 0.75
			(c as MeshInstance3D).material_override = m
		elif c is WorldEnvironment:
			var env := (c as WorldEnvironment).environment
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.1, 0.1, 0.12)
	await _frames(40)
	var shell_note := "1010 shell %s, A500 model %s, 1084S shell %s" % [
		_film_drive.get("_shell") != null, _sys.get_model().get_script().resource_path if _sys.get_model() != null else "none",
		_film_tv.shell().get_script().resource_path if _film_tv.shell() != null else "none"]
	print("[amiga] dressing: %s; 1010 basis z %s, A500 basis x %s" % [shell_note, _film_drive.global_basis.z, _sys.global_basis.x])
	var df0_at := await _df0_seat()
	var df0_out := _out_of(_sys, df0_at.origin)
	var turrican := _film_drive.get_media()
	var df1_at := turrican.global_transform
	var df1_out := _out_of(_film_drive, df1_at.origin)
	print("[amiga] DF0 seat %s out %s; 1010 seat %s out %s" % [df0_at.origin, df0_out, df1_at.origin, df1_out])
	if "--dry" in OS.get_cmdline_user_args():
		for shot in ["wide", "df0", "drive", "drivemon", "lamp", "monitor"]:
			_film_cut(shot, 1.0)
			await _frames(10)
			await _room_shot(shot)
		return
	_film_start()
	_film_cut("wide", 1.0 / 15.0)
	await _wait(2.0)
	# Disk 1 into the A500's own drive.
	_film_cut("df0", 1.0 / 15.0)
	await _wait(0.6)
	var d1 := await _spawn_disk(LEM1)
	await _film_push(d1, df0_at, df0_out, 1.4, func() -> void:
		(_sys.get_node("CartridgeSlot") as XRToolsSnapZone).pick_up_object(d1)
		await _frames(40))
	_ok(_sys.get_snapped_cartridge() == d1, "Lemmings disk 1 in DF0")
	await _wait(0.8)
	_film_cut("wide", 1.0 / 15.0)
	await _wait(1.0)
	if not await _power_on():
		_ok(false, "the machine powers on")
		await _film_stop()
		return
	var t_on := Time.get_ticks_msec()
	await _wait(2.0)
	_film_step = 0.25
	await _wait(10.0)
	var at_boot := await _drives()
	print("[amiga] at boot: DF0 %s | DF1 %s" % [at_boot[0], at_boot[1]])
	_ok(str(at_boot[0]).contains("Disk 1") and str(at_boot[1]).contains("Turrican"),
		"at boot DF0 holds Lemmings disk 1 and DF1 Turrican (%s | %s)" % [at_boot[0], at_boot[1]])
	# The swap, close on the 1010.
	_film_cut("drive", 1.0 / 15.0)
	await _wait(1.0)
	print("[amiga] --- EJECT on the 1010 (%.1f s after power-on)" % ((Time.get_ticks_msec() - t_on) / 1000.0))
	var t_swap := Time.get_ticks_msec()
	_film_drive.call("_on_open_pressed")
	await _wait(1.2)
	if is_instance_valid(turrican):
		turrican.picked_up.emit(turrican)
		turrican.freeze = true
		var tw := create_tween()
		tw.tween_property(turrican, "global_position", turrican.global_position + df1_out * 0.14 + Vector3(0, 0.05, 0), 0.7)
		tw.tween_property(turrican, "global_position", turrican.global_position + df1_out * 0.3 + Vector3(0.3, 0.4, 0), 0.5)
		await tw.finished
		turrican.global_position = Vector3(1.5, 0.3, -1.5)
		turrican.visible = false
	await _wait(0.5)
	var out := await _drives()
	print("[amiga] 1010 emptied: DF0 %s | DF1 %s" % [out[0], out[1]])
	var d2 := await _spawn_disk(LEM2)
	var slot: Variant = _film_drive.get("_slot")
	await _film_push(d2, df1_at, df1_out, 1.4, func() -> void:
		if slot != null:
			(slot.slot as XRToolsSnapZone).pick_up_object(d2)
			await _frames(40)
		if not _film_drive.get_media_path().ends_with(LEM2):
			print("[amiga] the slot's zone did not take it; seated as a restore does")
			_film_drive.restore_media_in_slot(d2)
			await _frames(30))
	_ok(_film_drive.get_loaded_media_path().ends_with(LEM2), "Lemmings disk 2 in the 1010")
	await _wait(2.5)
	var after := await _drives()
	print("[amiga] disk 2 in the 1010 (%.1f s for the swap): DF0 %s | DF1 %s" % [
		(Time.get_ticks_msec() - t_swap) / 1000.0, after[0], after[1]])
	var fork := _sys.core_swaps_per_drive()
	if fork:
		_ok(str(after[1]).contains("Disk 2") and str(after[0]).contains("Disk 1"),
			"the fork: disk 2 is in DF1 live, DF0 keeps disk 1 (%s | %s)" % [after[0], after[1]])
	else:
		_ok(str(after[1]).contains("Turrican"), "the stock core: DF1 still holds Turrican (%s | %s)" % [after[0], after[1]])
	# The load, wide and sparse, then the 1010's lamp for the read and the monitor for the menu.
	_film_cut("wide", 0.25)
	var leds_before := int(_leds.get(DF1_LED, 0))
	while (Time.get_ticks_msec() - t_on) / 1000.0 < LEM_MENU_S - 25.0:
		await _wait(1.0)
	_film_cut("lamp", 1.0 / 15.0)
	var sign := 0.0
	while (Time.get_ticks_msec() - t_on) / 1000.0 < LEM_MENU_S + 15.0:
		await _wait(1.0)
		var f := _frame()
		sign = _share(f, Color8(68, 85, 187), 0.06, Rect2i(315, 150, 70, 40)) if f != null else 0.0
		if sign > 0.3:
			print("[amiga] the menu is up %.1f s after power-on" % ((Time.get_ticks_msec() - t_on) / 1000.0))
			await _wait(2.0)
			break
	_film_cut("monitor", 1.0 / 15.0)
	await _wait(4.0)
	_shot("menu")
	await _film_stop()
	print("[amiga] leds %s (DF1 %d before the load)" % [str(_leds), leds_before])
	if fork:
		_ok(sign > 0.3, "the fork: Lemmings reaches its menu off the live-swapped disk 2 (NEW LEVEL sign %.2f)" % sign)
		_ok(int(_leds.get(DF1_LED, 0)) > leds_before, "DF1's lamp lit after the swap (%s)" % str(_leds))
	else:
		_ok(sign < 0.1, "the stock core: no menu, Lemmings asks for disk 2 (NEW LEVEL sign %.2f)" % sign)


## The core download as a player's Cores tab runs it, for "puae": CoreSources names
## RetroXR's release, so this fetches /releases/latest/download/<asset> and unzips it into
## the cores folder. Then the installed DLL's own declarations are read without a game.
func _leg_install() -> void:
	var dm := CoreDownloadManager.new()
	add_child(dm)
	var result := []
	dm.job_finished.connect(func(key: String, ok: bool, err: String) -> void:
		if key == CoreDownloadManager.job_key("puae"):
			result.append([ok, err]))
	print("[amiga] --- downloading puae from %s%s" % [CoreSources.base_url("puae"), CoreSources.asset_for("puae")])
	dm.enqueue_core("puae", "")
	for i in 3600:
		if not result.is_empty():
			break
		await _frames(1)
	_ok(not result.is_empty() and bool(result[0][0]), "the core download finished (%s)" % str(result))
	var lib := CoreDownloadManager.installed_core_lib("puae")
	print("[amiga] installed %s (%d bytes), manifest release %s" % [lib, FileAccess.get_file_as_bytes(lib).size(),
		dm.manifest.get_remote_date("puae")])
	var peeked := CoreOptionsStore.peek(CoreDownloadManager.default_core_root(), "puae")
	var defs: Dictionary = peeked.get("definitions", {})
	_ok(ForcedCoreOptions.per_drive_disk_control(defs),
		"the installed PUAE declares puae_floppy_multidrive_dc (%d definitions)" % defs.size())


## [DF0, DF1]: the image each drive holds, from a fresh savestate ("" when empty).
func _drives() -> Array:
	_savestate = PackedByteArray()
	_lib.RequestSaveState()
	for i in 300:
		if not _savestate.is_empty():
			break
		await get_tree().process_frame
	return [_dsk_image(_savestate, "DSK0"), _dsk_image(_savestate, "DSK1")]


## The longest printable run inside a UAE DSKn chunk: the image's path, or "".
static func _dsk_image(data: PackedByteArray, name: String) -> String:
	var tag := name.to_ascii_buffer()
	for i in range(0, data.size() - 12):
		if data[i] == tag[0] and data[i + 1] == tag[1] and data[i + 2] == tag[2] and data[i + 3] == tag[3]:
			var n := (data[i + 4] << 24) | (data[i + 5] << 16) | (data[i + 6] << 8) | data[i + 7]
			var best := ""
			var run := ""
			for j in range(i + 12, mini(i + n, data.size())):
				var c := data[j]
				if c >= 32 and c < 127:
					run += char(c)
				else:
					if run.length() > best.length():
						best = run
					run = ""
			if run.length() > best.length():
				best = run
			return best if best.length() >= 4 else ""
	return "?"


## Frames off the core to an mp4 while `act` runs (imageio, libx264, crf 24): PNGs first.
func _record(tag: String, act: Callable) -> void:
	var dir := _out.path_join("rec_%s_%s%s" % [_model, tag, "_control" if _control else ""])
	DirAccess.make_dir_recursive_absolute(dir)
	var running := [true]
	var n := [0]
	var grab := func() -> void:
		while running[0]:
			var img := _frame()
			if img != null:
				img.save_png(dir.path_join("f%04d.png" % n[0]))
				n[0] += 1
			await _wait(1.0 / 25.0)
	grab.call()
	await act.call()
	await _wait(0.5)
	running[0] = false
	print("[amiga] recorded %d frames -> %s" % [n[0], dir])


func _finish() -> void:
	if _sys != null and _sys.is_powered_on:
		_sys.power_off()
		await _wait(1.0)
	if _kick_moved:
		DirAccess.rename_absolute(_sysdir.path_join(_kick() + KICK_OFF), _sysdir.path_join(_kick()))
		print("[amiga] Kickstart put back")
	print("[amiga] leds seen %s" % str(_leds))
	print("[amiga] %s (%d failed)" % ["ALL CHECKS PASSED" if _failures.is_empty() else "FAILURES", _failures.size()])
	for f in _failures:
		print("[amiga]   failed: %s" % f)
	get_tree().quit(0 if _failures.is_empty() else 1)
