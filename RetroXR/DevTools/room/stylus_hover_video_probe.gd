## How a held stylus looks on desktop over a touch surface: a video. The desktop hand holds the Sega Pico's Magic Pen
## (DesktopPickup._pose_on_touch_surface), and the crosshair is taken off the Pico (the pen in its slot), across the
## pad (the pen hovering at the crosshair), clicked (the tip on the pad), onto the open book and clicked there, and off.
## The crosshair stays at the view's middle and the Pico slides under it, so the path is exact.
## Frames go to --out as JPEGs, 960 wide; Tools encode them (see the report) with imageio.
## WINDOWED, scratch XDG_DATA_HOME (the bedroom is loaded; prefs and saves are the scratch home's):
##
##     XDG_DATA_HOME=/tmp/scratch "$godot" --path RetroXR --resolution 960x540 --position 20,20 \
##         res://DevTools/room/stylus_hover_video_probe.tscn -- --out=/tmp/stylus_video [--rom=<a Pico ROM>] [--nopen]
## --nopen: the same path with an empty hand (the crosshair alone: a pointing hand over the pad and the book).
extends Node

const SCENE := preload("res://Scenes/BedroomScene.tscn")
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const CART_SCENE := "res://Scenes/Objects/media/cartridge.tscn"
## The crosshair this far ahead (nearer, and aimed at the book the Pico's front comes inside the desktop pointer's
## 0.2 m SuppressArea, which switches the pointer off), the camera looking this far down.
const REACH := 0.7
const PITCH_DEG := -48.0

var _out := ""
var _rom := ""
var _frame := 0
var _recording := false
var _sys: RetroSystem = null
var _cam: Camera3D = null
var _aim_local := Vector3.ZERO   # the point under the crosshair, in the Pico's frame
var _diag := 0   # physics frames left to report what the pointer resolves


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--rom="):
			_rom = a.trim_prefix("--rom=")
	DirAccess.make_dir_recursive_absolute(_out)
	get_tree().create_timer(240.0).timeout.connect(func() -> void:
		print("[stylus-video] TIMEOUT")
		get_tree().quit(1))
	add_child(SCENE.instantiate())
	await get_tree().create_timer(10.0).timeout
	_cam = get_viewport().get_camera_3d()
	_cam.rotation_degrees.x = PITCH_DEG
	# The bedroom's player starts at a TV, whose pointer box reaches where the Pico is floated: taken away.
	for n in get_tree().current_scene.find_children("*", "RigidBody3D", true, false):
		var sc := n.get_script() as Script
		if sc != null and sc.resource_path.ends_with("/tv.gd") and (n as Node3D).global_position.distance_to(_cam.global_position) < 2.0:
			print("[stylus-video] took away %s (a TV in the way)" % n.name)
			n.queue_free()
	_sys = SYSTEM_SCENE.instantiate() as RetroSystem
	_sys.systemid = "sega_pico"
	_sys.ignore_gravity = true
	get_tree().current_scene.add_child(_sys)
	_sys.freeze = true
	await get_tree().create_timer(2.0).timeout
	var model := _sys.get_model() as RetroSystemModelPico
	if not _rom.is_empty() and FileAccess.file_exists(_rom):
		var cart := (load(CART_SCENE) as PackedScene).instantiate() as RetroCartridge
		cart.systemid = "sega_pico"
		cart.rom_path = _rom
		get_tree().current_scene.add_child(cart)
		cart.freeze = true
		await get_tree().create_timer(1.5).timeout
		_sys.restore_cartridge(cart)
		await get_tree().create_timer(1.0).timeout
		# The cover turned over, as a hand does (the hinge's own signal path, so the model reads page 1).
		var pages: Array = cart.get_meta("pico_pages", [])
		if not pages.is_empty():
			(pages[0] as PicoPageHinge).set_rotation_deg_remote(179.0)
	var pad := model.get_node("PadTouch") as Node3D
	var book := model.get("_book_touch") as Node3D
	if book != null:
		var lid := model.lid_node()
		print("[stylus-video] book surface: scale %s, %.3f m from the lid, pad_size %s" % [book.global_basis.get_scale(),
				book.global_position.distance_to(lid.global_position) if lid else -1.0, book.get("pad_size")])
		print("[stylus-video] book x . lid x %.2f, book z . lid -y %.2f, book y . lid z %.2f; spine at lid-local %s" % [
				book.global_basis.x.normalized().dot(lid.global_basis.x.normalized()),
				book.global_basis.z.normalized().dot(-lid.global_basis.y.normalized()),
				book.global_basis.y.normalized().dot(lid.global_basis.z.normalized()), lid.to_local(book.global_position)])
	# The pen, into the desktop hand.
	var rack := _sys.get("_gear_rack") as ArcadeGearRack
	var pens: Array = rack.items() if rack != null else []
	if pens.is_empty():
		print("[stylus-video] FAIL  no pen")
		get_tree().quit(1)
		return
	var pen := pens[0] as XRToolsPickable
	if not OS.get_cmdline_user_args().has("--nopen"):
		_cam.call("grab_spawned", pen)
	await get_tree().create_timer(1.0).timeout
	print("[stylus-video] holding %s" % _cam.call("held_object"))
	_recording = true
	# Off the Pico, to the right of it (the table): the pen in its slot.
	var off := _sys.to_local(pad.global_position) + Vector3(0.30, 0.0, 0.05)
	var pad_l := _sys.to_local(pad.to_global(Vector3(-0.08, 0, -0.05)))
	var pad_r := _sys.to_local(pad.to_global(Vector3(0.08, 0, 0.05)))
	await _glide(off, off, 0.8)
	await _glide(off, pad_r, 1.2)
	await _glide(pad_r, pad_l, 1.8)
	await _click(0.9)
	await _glide(pad_l, pad_r, 1.2)
	if book != null:
		var b1 := _sys.to_local(book.to_global(Vector3(-0.07, 0, -0.04)))
		var b2 := _sys.to_local(book.to_global(Vector3(0.07, 0, 0.03)))
		await _glide(pad_r, b1, 1.4)
		_diag = 400
		await _glide(b1, b2, 1.6)
		await _click(0.9)
		_diag = 0
		await _glide(b2, off, 1.4)
	else:
		await _glide(pad_r, off, 1.2)
	await _hold(0.6)
	_recording = false
	print("[stylus-video] %d frames in %s" % [_frame, _out])
	get_tree().quit(0)


## The Pico slid so `a` then `b` (its own frame) passes under the crosshair over `secs`.
func _glide(a: Vector3, b: Vector3, secs: float) -> void:
	var t0 := Time.get_ticks_msec()
	while true:
		var t := clampf((Time.get_ticks_msec() - t0) / (secs * 1000.0), 0.0, 1.0)
		_aim_local = a.lerp(b, smoothstep(0.0, 1.0, t))
		await get_tree().physics_frame
		if t >= 1.0:
			return


func _hold(secs: float) -> void:
	await get_tree().create_timer(secs).timeout


func _click(secs: float) -> void:
	await _hold(0.4)
	_mouse(true)
	print("[stylus-video] click down")
	await _hold(secs)
	_mouse(false)
	print("[stylus-video] click up")
	await _hold(0.4)


func _mouse(pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = get_viewport().get_visible_rect().size * 0.5
	Input.parse_input_event(e)
	if pressed:
		Input.action_press("trigger_left")
	else:
		Input.action_release("trigger_left")


func _physics_process(_delta: float) -> void:
	if _sys == null or _cam == null:
		return
	# The Pico facing the camera (its +Z, the player's side, toward it), placed so _aim_local is on the crosshair ray.
	var flat := Vector3(_cam.global_basis.z.x, 0.0, _cam.global_basis.z.z).normalized()
	var basis := Basis.looking_at(-flat, Vector3.UP)
	var aim_world := _cam.global_position - _cam.global_basis.z.normalized() * REACH
	_sys.global_transform = Transform3D(basis, aim_world - basis * _aim_local)
	if _diag > 0:
		_diag -= 1
		if _diag % 5 == 0:
			var tgt: InteractionTarget = _cam.call("_resolve_interaction_target", false)
			print("[stylus-video] the pointer resolves %s: hit %s, script %s" % [tgt.kind if tgt else "null",
					tgt.hit_node.get_path() if tgt and tgt.hit_node else null, (tgt.hit_node.get_parent().get_script() as Script).resource_path if tgt and tgt.hit_node and tgt.hit_node.get_parent().get_script() else "?"])


func _process(_delta: float) -> void:
	if not _recording:
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	# Shrunk before it is written: a full-size PNG a frame slowed the run to a few frames a glide.
	img.resize(960, int(960.0 * img.get_height() / img.get_width()), Image.INTERPOLATE_BILINEAR)
	img.save_jpg(_out.path_join("f_%05d.jpg" % _frame), 0.92)
	_frame += 1
