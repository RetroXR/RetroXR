## An EMPTY PSP switched on as the machine object, the way a hand does it: it boots the XMB when
## the firmware is in the core's NAND, and stays off when it is not (the control leg). Switched off
## and on again too, because the shell is then the machine's last `rom_path`.
##
## NEEDS the ppsspp core, its assets and a NAND (docs/dev/bios-boot.md, "The PSP's XMB"). Windowed.
## It runs in the data root of a scratch home holding `retroxr/probe_home.txt` (and the core, system
## and save folders in `retroxr/libretro/`), never the player's:
##
##   USERPROFILE=<scratch home> "$godot" --path RetroXR --resolution 640x480 --position 20,20 \
##       res://DevTools/cores/psp_xmb_room_probe.tscn -- [--expect-off] [--shot=C:/tmp/psp.png] \
##       [--umd=<image>] [--stock]
##
## `--umd` puts a UMD into the running XMB, takes it out and puts it back, then starts the PSP with it
## in. `--stock` says the core has no disc control, where the UMD must restart the PSP instead.
extends Node3D

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const MARKER := "probe_home.txt"

var _failed := 0


func _ready() -> void:
	var expect_off := false
	var shot := ""
	var umd := ""
	var stock := false
	for a in OS.get_cmdline_user_args():
		if a == "--expect-off":
			expect_off = true
		elif a.begins_with("--shot="):
			shot = a.substr(7)
		elif a.begins_with("--umd="):
			umd = a.substr(6)
		elif a == "--stock":
			stock = true
	if not FileAccess.file_exists(DataPaths.media_root(MARKER)):
		print("[probe] refused: %s is not a scratch data root (no %s)" % [DataPaths.media_root(), MARKER])
		get_tree().quit(1)
		return
	get_tree().create_timer(240.0).timeout.connect(func() -> void:
		print("[probe] TIMED OUT")
		get_tree().quit(2))
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, 0.22, 0.1)
	cam.look_at(Vector3.ZERO)
	cam.current = true
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-60, 20, 0)
	add_child(light)
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.model_id = "psp_primitive"
	sys.systemid = "psp"
	sys.core_name = "ppsspp"
	sys.freeze = true
	add_child(sys)
	for i in 8:
		await get_tree().process_frame

	for overlay_owner in LoadingOverlay.owners():
		LoadingOverlay.end(overlay_owner)

	_check(FileAccess.file_exists(CoreDownloadManager.default_cores_dir().path_join("ppsspp_libretro.dll")),
		"the core is installed")
	_check(BiosBoot.boot_rom_present("ppsspp", "psp") == not expect_off, "firmware found: %s" % (not expect_off))
	sys.power_on()
	await get_tree().create_timer(14.0).timeout
	_check(sys.is_powered_on == not expect_off, "powered on: %s" % sys.is_powered_on)
	if not expect_off:
		_check(BiosBoot.is_empty_media(sys.rom_path), "running %s" % sys.rom_path)
		_check_picture(sys, "first start")
		_check(sys.net_boot_spec("ppsspp").is_empty(), "a session is refused it")
		if not shot.is_empty():
			get_viewport().get_texture().get_image().save_png(shot)
		sys.power_off()
		await get_tree().create_timer(4.0).timeout
		_check(not sys.is_powered_on, "switched off")
		sys.power_on()
		await get_tree().create_timer(14.0).timeout
		_check(sys.is_powered_on, "switched on again")
		_check_picture(sys, "second start")
		if not umd.is_empty():
			await _drive(sys, umd, stock, shot)
		sys.power_off()
		await get_tree().create_timer(3.0).timeout
	print("[probe] %s" % ("PASS" if _failed == 0 else "FAILED %d" % _failed))
	get_tree().quit(0 if _failed == 0 else 1)


func _drive(sys: RetroSystem, umd: String, stock: bool, shot: String) -> void:
	var tray := sys.disc_tray()
	var disc := (load("res://Scenes/Objects/media/disc.tscn") as PackedScene).instantiate() as Node3D
	disc.set("systemid", "psp")
	disc.set("rom_path", umd)
	add_child(disc)
	tray.request_open(true)
	await get_tree().create_timer(1.0).timeout
	tray.media_tray.restore(disc, 0.0)
	await get_tree().create_timer(1.0).timeout
	_check(tray.seated_disc_path() == umd, "the UMD is seated")
	tray.request_open(false)
	await get_tree().create_timer(8.0).timeout
	_check(sys.is_powered_on, "still on with the UMD in")
	# `bios_run` is decided at each start, so it still says XMB only if there was none.
	_check(tray.bios_run != stock, "still the run that began in the XMB: %s" % tray.bios_run)
	_save(sys, shot, "in")
	if stock:
		return
	tray.request_open(true)
	await get_tree().create_timer(5.0).timeout
	_check(sys.is_powered_on and tray.bios_run, "still on with the door open")
	_save(sys, shot, "out")
	tray.request_open(false)
	await get_tree().create_timer(5.0).timeout
	_save(sys, shot, "again")
	sys.power_off()
	await get_tree().create_timer(4.0).timeout
	sys.power_on()
	await get_tree().create_timer(16.0).timeout
	_check(sys.is_powered_on and sys.rom_path == umd, "switched on with the UMD in: %s" % sys.rom_path.get_file())
	_check(not sys.net_boot_spec("ppsspp").is_empty(), "and a session can have that")
	_save(sys, shot, "game")


func _save(sys: RetroSystem, shot: String, what: String) -> void:
	if not shot.is_empty():
		sys.get_libretro_node().GetVideoImage().save_png(shot.get_basename() + "_" + what + ".png")


## The XMB is a colored wave with white icons on it: a blank or a black frame has neither.
func _check_picture(sys: RetroSystem, what: String) -> void:
	var img: Image = sys.get_libretro_node().GetVideoImage()
	if img == null or img.is_empty():
		_check(false, "%s: no picture" % what)
		return
	var seen := {}
	for y in range(0, img.get_height(), 4):
		for x in range(0, img.get_width(), 4):
			seen[img.get_pixel(x, y).to_rgba32()] = true
	_check(seen.size() > 50, "%s: %dx%d, %d colors" % [what, img.get_width(), img.get_height(), seen.size()])


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
	print("[probe] %s %s" % ["ok" if ok else "FAIL", what])
