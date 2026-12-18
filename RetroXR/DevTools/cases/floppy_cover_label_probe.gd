extends Node3D
## How a floppy with no label scan LOOKS wearing its cover cut to the label (windowed; Tests/romm_disc_art_tests cover/ checks the cut):
##   HOME=<scratch> godot --path RetroXR res://DevTools/cases/floppy_cover_label_probe.tscn --resolution 960x540 --position 20,20 -- --out=<dir>
## Top row, four DOS floppies, label side to the camera: a portrait cover in media/box (what a ScreenScraper scrape leaves), a
## wheel (the title logo, with alpha), a real label scan, and nothing (the title in text). Bottom row, three PlayStation discs:
## a cover, a real label scan, nothing (RetroXR's own face). Writes floppies.png. Run with a scratch HOME: the pictures are
## written into the dos folder of the data root, and removed after.

const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const SYSTEM := "dos"
const STEMS := ["Probe Cover", "Probe Wheel", "Probe Scan", "Probe Bare"]
const DISC_SCENE := preload("res://Scenes/Objects/media/disc.tscn")
const DISC_SYSTEM := "psx"

var _out := ""
## The scene is drawn in a SubViewport of its own: the main window is under the boot's loading overlay, and a picture of
## it was of "Starting up".
var _view: SubViewport


func _ready() -> void:
	get_tree().create_timer(90.0).timeout.connect(func() -> void:
		print("[probe] TIMEOUT")
		get_tree().quit(1))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	if _out.is_empty():
		_out = ProjectSettings.globalize_path("user://floppy_cover_label_probe")
	DirAccess.make_dir_recursive_absolute(_out)
	get_tree().current_scene = self
	await _run()
	_clean()
	get_tree().quit(0)


func _picture(w: int, h: int, hue: float) -> Image:
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGB8)
	for y in h:
		var c := Color.from_hsv(fposmod(hue + float(y) / h * 0.25, 1.0), 0.8, 0.9)
		for x in w:
			img.set_pixel(x, y, c)
	img.fill_rect(Rect2i(w / 8, h / 10, w * 3 / 4, h / 8), Color.WHITE)   # the "title" near the top
	img.fill_rect(Rect2i(w / 8, h * 6 / 10, w / 3, h / 4), Color.BLACK)
	return img


func _file(slot: String, stem: String, img: Image, system := SYSTEM) -> void:
	var dir := RomLibrary.rom_dir_for_system(system).path_join("media").path_join(slot)
	DirAccess.make_dir_recursive_absolute(dir)
	img.save_png(dir.path_join(stem + ".png"))
	print("[probe] wrote %s/%s.png (%dx%d)" % [slot, stem, img.get_width(), img.get_height()])


## A disc scan as a real one is: round, with its hole, transparent outside.
func _disc_scan() -> Image:
	var n := 400
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var r := Vector2(x - n / 2.0, y - n / 2.0).length() / (n / 2.0)
			img.set_pixel(x, y, Color.from_hsv(0.6, 0.7, 0.9, 1.0) if r < 0.98 and r > 0.15 else Color(0, 0, 0, 0))
	return img


func _clean() -> void:
	for stem: String in STEMS:
		for slot: String in ["box", "label", "wheel"]:
			DirAccess.remove_absolute(RomLibrary.rom_dir_for_system(SYSTEM).path_join("media").path_join(slot).path_join(stem + ".png"))
		for slot: String in ["box", "label"]:
			DirAccess.remove_absolute(RomLibrary.rom_dir_for_system(DISC_SYSTEM).path_join("media").path_join(slot).path_join(stem + ".png"))


func _run() -> void:
	_view = SubViewport.new()
	_view.size = Vector2i(960, 540)
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	_file("box", STEMS[0], _picture(300, 420, 0.05))
	var wheel := Image.create_empty(400, 120, false, Image.FORMAT_RGBA8)
	wheel.fill(Color(0, 0, 0, 0))
	wheel.fill_rect(Rect2i(10, 20, 380, 80), Color(0.8, 0.1, 0.1, 1.0))
	_file("wheel", STEMS[1], wheel)
	_file("label", STEMS[2], _picture(420, 276, 0.55))
	_file("box", STEMS[0], _picture(300, 420, 0.3), DISC_SYSTEM)
	_file("label", STEMS[2], _disc_scan(), DISC_SYSTEM)
	var x := -0.15
	for stem: String in STEMS:
		var c := CART_SCENE.instantiate() as RetroCartridge
		c.systemid = SYSTEM
		c.rom_path = RomLibrary.rom_dir_for_system(SYSTEM).path_join(stem + ".dosz")
		c.game_label = stem
		c.freeze = true
		_view.add_child(c)
		c.global_position = Vector3(x, 0.0, 0.0)
		x += 0.1
	var dx := -0.1
	for stem: String in [STEMS[0], STEMS[2], STEMS[3]]:
		var d := DISC_SCENE.instantiate() as RetroCartridge
		d.systemid = DISC_SYSTEM
		d.rom_path = RomLibrary.rom_dir_for_system(DISC_SYSTEM).path_join(stem + ".cue")
		d.game_label = stem
		d.freeze = true
		_view.add_child(d)
		d.global_position = Vector3(dx, -0.13, 0.0)
		d.global_basis = Basis(Vector3.RIGHT, PI * 0.5)
		dx += 0.12
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.25, 0.25, 0.27)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.7, 0.72)
	env.environment.ambient_light_energy = 1.0
	_view.add_child(env)
	var cam := Camera3D.new()
	cam.fov = 40.0
	_view.add_child(cam)
	cam.current = true
	cam.global_position = Vector3(0.0, -0.07, 0.5)
	cam.look_at(Vector3(0.0, -0.07, 0.0))
	for _i in 60:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_view.get_texture().get_image().save_png(_out.path_join("floppies.png"))
	print("[probe] wrote %s" % _out.path_join("floppies.png"))
