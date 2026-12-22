extends Node

## VMU LCD icons probe -- the BIOS lighting the four icons, core to glass.
##
## Boots a blank card on the real `vemulator` core and its BIOS, presses MODE until
## the file, game and clock icons have each been lit alone, and photographs the card
## at each. Then the same with the core drawing the icons itself (icon_row "drawn").
##
##     "$godot" --path RetroXR --resolution 320x240 --position 20,20 \
##         res://DevTools/models/vmu_lcd_probe.tscn
##
## Windowed, never headless: the dummy renderer returns a blank image. It writes
## vemulator's saved options, so run it with USERPROFILE and APPDATA on a scratch home
## that has the core and a BIOS. Pictures land in res://probe_out/.

const VMU_SCENE := preload("res://Scenes/Objects/controllers/dreamcast/vmu_card.tscn")
const OUT := "res://probe_out/vmu_lcd_%s.png"
const NAMES := ["file", "game", "clock"]

var _fail := 0
var _sv: SubViewport = null
var _card: VmuCard = null


func _ready() -> void:
	get_tree().create_timer(150.0).timeout.connect(func() -> void:
		print("[vmulcd] TIMEOUT")
		get_tree().quit(1))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://probe_out"))
	_stage()
	await _run()
	print("[vmulcd] ---- %s ----" % ("all checks passed" if _fail == 0 else "%d FAILED" % _fail))
	get_tree().quit(1 if _fail > 0 else 0)


func _ok(cond: bool, what: String, detail := "") -> void:
	if not cond:
		_fail += 1
	print("[vmulcd] %s  %s%s" % ["PASS" if cond else "FAIL", what,
		"" if detail.is_empty() else "  - " + detail])


func _stage() -> void:
	_sv = SubViewport.new()
	_sv.size = Vector2i(900, 1100)
	_sv.own_world_3d = true
	_sv.msaa_3d = Viewport.MSAA_4X
	_sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_sv)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.15, 0.16, 0.19)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.5, 0.55)
	_sv.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-40, -28, 0)
	_sv.add_child(key)
	_card = VMU_SCENE.instantiate()
	_card.card_id = "__vmu_lcd_probe"
	_sv.add_child(_card)
	_card.freeze = true
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0.001, 0.15)
	cam.fov = 36
	_sv.add_child(cam)
	cam.current = true


func _frames(n: int, mask := 0) -> void:
	for i in n:
		_card.set_input(mask)
		await get_tree().process_frame


func _shot(what: String) -> void:
	# Twice: the renderer is on its own thread and runs a frame behind.
	for i in 2:
		await RenderingServer.frame_post_draw
	var img := _sv.get_texture().get_image()
	img.save_png(OUT % what)


## The share of a picture that is dark.
func _ink(img: Image) -> float:
	var dark := 0
	for y in range(0, img.get_height(), 4):
		for x in range(0, img.get_width(), 4):
			if img.get_pixel(x, y).get_luminance() < 0.5:
				dark += 1
	return dark * 16.0 / (img.get_width() * img.get_height())


func _boot(icons: String) -> void:
	var path := "user://vmu_lcd_probe.bin"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(VMUCard.blank_image())
	f.close()
	if not icons.is_empty():
		CoreOptionsStore.set_value(CoreDownloadManager.default_core_root(),
			VmuCard.STANDALONE_CORE, VmuCard.ICON_OPTION, icons)
	_ok(_card.power_on(path), "the card powers on with icon_row %s" % (icons if not icons.is_empty() else "unset"))


func _off() -> void:
	_card.power_off()
	for i in 90:
		await get_tree().process_frame


func _run() -> void:
	await _boot("")
	await _frames(200)
	_ok(_card._icon_leds, "a core with the setting starts on LEDs")
	# The clock's fields want an A each before the mode menu comes up.
	for i in 10:
		await _frames(6, 1 << ControllerBindings.JOYPAD_A)
		await _frames(40)
	var seen := {}
	for press in 8:
		for i in 90:
			await _frames(1)
			var v: Vector4 = _card._icons_lit
			for n in 3:
				if v[n] == 1.0 and v[(n + 1) % 3] == 0.0 and v[(n + 2) % 3] == 0.0 and v[3] == 0.0 \
						and not seen.has(n):
					seen[n] = true
					await get_tree().process_frame
					await _shot(NAMES[n])
		await _frames(6, 1 << ControllerBindings.JOYPAD_START)
	for n in 3:
		_ok(seen.has(n), "the BIOS lights the %s icon alone" % NAMES[n])
	var tex: Texture2D = _card._picture()["tex"]
	_ok(tex.get_height() == 32, "on a 48 x 32 frame", str(tex.get_size()))
	_card._icons_lit = Vector4.ONE
	_card._show_lcd(tex)
	await _shot("all")
	var panel: Dictionary = _card.fullscreen_panels()[0]
	# Asked every frame, as the overlay does, and never handed a picture not yet drawn.
	var flat_tex: Texture2D = null
	for i in 10:
		flat_tex = panel["texture_fn"].call()
		await RenderingServer.frame_post_draw
		if flat_tex != null:
			break
	_ok(flat_tex != null, "fullscreen gets a picture")
	if flat_tex == null:
		return
	var flat: Image = flat_tex.get_image()
	flat.save_png(OUT % "flat")
	_ok(flat.get_size() == Vector2i(888, 624) and is_equal_approx(panel["aspect_fn"].call(), 37.0 / 26.0),
		"of the whole LCD", str(flat.get_size()))
	_ok(flat.get_pixel(5, 5).is_equal_approx(Color.WHITE) and _ink(flat) > 0.02 and _ink(flat) < 0.4,
		"with ink on white glass", "%.3f inked" % _ink(flat))
	await _off()
	_ok(_card._icons_lit == Vector4.ZERO, "and they are out once it is off")

	await _boot("drawn")
	await _frames(240)
	_ok(not _card._icon_leds, "the setting is kept when it is changed to drawn")
	tex = _card._picture()["tex"]
	_ok(tex.get_height() == 44, "and the core draws the strip itself", str(tex.get_size()))
	_ok(_card._lcd.get_surface_override_material(0) == _card._lcd_mat, "shown as it comes")
	await _shot("drawn")
	await _off()
