extends Node3D
## How a disc game's case LOOKS wearing what RommDiscArt filed (windowed; Tests/romm_disc_art_tests checks the files):
##   godot --path RetroXR res://DevTools/cases/romm_art_case_probe.tscn --resolution 960x540 --position 20,20 -- --out=<dir>
## Three cases of a scratch system, face up: no pictures; a FRONT only (RomM's cover: RetroXR's paper for the rest);
## front + back + side. Writes cases.png and prints [probe] lines. The scratch folder is removed.

const CASE_SCENE := preload("res://Scenes/Objects/media/game_case.tscn")
const SYSTEM := "__romm_art_probe"

var _out := ""
var _view: SubViewport
var _world: Node3D
var _cam: Camera3D


func _ready() -> void:
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[probe] TIMEOUT")
		get_tree().quit(1))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	if _out.is_empty():
		_out = ProjectSettings.globalize_path("user://romm_art_case_probe")
	DirAccess.make_dir_recursive_absolute(_out)
	get_tree().current_scene = self
	_stage()
	await _run()
	_rm_rf(RomLibrary.rom_dir_for_system(SYSTEM))
	get_tree().quit(0)


func _stage() -> void:
	_view = SubViewport.new()
	_view.size = Vector2i(960, 540)
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	_world = Node3D.new()
	_view.add_child(_world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.2, 0.2, 0.21)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.62)
	env.environment.ambient_light_energy = 0.9
	_world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -25, 0)
	sun.light_energy = 1.0
	_world.add_child(sun)
	_cam = Camera3D.new()
	_cam.fov = 40.0
	_world.add_child(_cam)
	_cam.current = true


## A recognisable cover: coloured bands with a white block, `w` x `h`.
func _cover(w: int, h: int, hue: float) -> Image:
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGB8)
	for y in h:
		var c := Color.from_hsv(fposmod(hue + float(y) / h * 0.25, 1.0), 0.8, 0.9)
		for x in w:
			img.set_pixel(x, y, c)
	img.fill_rect(Rect2i(w / 8, h / 8, w * 3 / 4, h / 5), Color.WHITE)
	img.fill_rect(Rect2i(w / 8, h * 5 / 8, w / 3, h / 4), Color.BLACK)
	return img


func _file(slot: String, stem: String, img: Image) -> void:
	var dir := RomLibrary.rom_dir_for_system(SYSTEM).path_join("media").path_join(slot)
	DirAccess.make_dir_recursive_absolute(dir)
	img.save_png(dir.path_join(stem + ".png"))


func _make(stem: String) -> RetroGameCase:
	var rom := RomLibrary.rom_dir_for_system(SYSTEM).path_join(stem + ".cue")
	var c := CASE_SCENE.instantiate() as RetroGameCase
	c.systemid = SYSTEM
	c.rom_path = rom
	c.game_label = stem
	c.case_family = "jewel"
	c.case_variant = "single"
	c.freeze = true
	_world.add_child(c)
	c.add_to_group("spawned")
	print("[probe] %s: panels=%d partial=%s" % [stem, RetroGameCase.box_panel_paths(SYSTEM, rom).size(),
		RetroGameCase.partial_art_paths(SYSTEM, rom).keys()])
	return c


func _run() -> void:
	_file("box_front", "Front Only", _cover(300, 420, 0.05))
	_file("box_front", "All Three", _cover(300, 420, 0.55))
	_file("box_back", "All Three", _cover(300, 420, 0.75))
	_file("box_side", "All Three", _cover(40, 420, 0.15))
	var cases: Array[RetroGameCase] = [_make("No Art"), _make("Front Only"), _make("All Three")]
	var x := 0.0
	for c in cases:
		var w := c.model.size_m().x
		c.global_transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(x + w * 1.5, 0.0, 0.0))
		x += w * 2.0 + 0.03
	var mid := (cases[0].global_position.x + cases[-1].global_position.x) * 0.5
	_cam.global_position = Vector3(mid, 0.6, 0.2)
	_cam.look_at(Vector3(mid, 0.0, -0.01))
	for _i in 90:
		await get_tree().physics_frame
	await RenderingServer.frame_post_draw
	_view.get_texture().get_image().save_png(_out.path_join("cases.png"))
	print("[probe] wrote %s" % _out.path_join("cases.png"))
	# The back and the spine are where a front alone and all three differ (RetroXR's paper or the game's): turned
	# over for the back, then from low on the spine side.
	x = 0.0
	for c in cases:
		var w := c.model.size_m().x
		c.global_transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x + w * 1.5, 0.0, 0.0))
		x += w * 2.0 + 0.03
	await _shoot("cases_back.png")
	var first := cases[0].global_position.x
	_cam.global_position = Vector3(first - 0.32, 0.05, 0.0)
	_cam.look_at(Vector3(first, 0.0, 0.0))
	await _shoot("cases_spine.png")


func _shoot(file: String) -> void:
	for _i in 30:
		await get_tree().physics_frame
	await RenderingServer.frame_post_draw
	_view.get_texture().get_image().save_png(_out.path_join(file))
	print("[probe] wrote %s" % _out.path_join(file))


func _rm_rf(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for sub in DirAccess.get_directories_at(path):
		_rm_rf(path.path_join(sub))
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)
