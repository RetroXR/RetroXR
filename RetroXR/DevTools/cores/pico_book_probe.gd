## Sega Pico book probe: does a touch on the open Storyware book reach Genesis Plus GX as the pen over the book?
##
## Driven through the ROOM: a sega_pico RetroSystem, a cartridge with --rom seated, power_on, the book opened to
## --page by the model (set_page, as a turned page does), then at --touch the pen pressed on the open spread at
## --uv through the book's own surface (PicoBook, pointer 1) for 10 frames.
##
## ONE LEG PER PROCESS (one core start per process):
##   --leg=book  the press is on the BOOK (pointer 1, the RetroXR Genesis Plus GX build's Storyware band)
##   --leg=pad   the CONTROL: the same press at the same u/v on the drawing pad (pointer 0)
##   --leg=red   the red button pressed instead
##   --leg=turn  the book left on its cover until --touch, then turned to --page (no pen)
##   --leg=none  nothing pressed
## THE ORACLE IS THE PICTURE across legs: each --at frame prints an md5 and saves a PNG. A book leg whose frames
## after the touch match the pad leg's did not reach the game as a book touch (a stock core reads pointer 1 never).
##
##   godot --path RetroXR --resolution 320x240 --position 20,20 res://DevTools/cores/pico_book_probe.tscn -- \
##       --leg=book --rom="C:/.../Sonic The Hedgehog's Gameworld (USA).md" [--page=1] [--uv=0.11,0.19] \
##       [--touch=900] [--hover=5] [--at=600,900,1200,1500] [--out=<dir>]
## --core=picodrive runs the same legs on PicoDrive (a joypad alone: the pen's press is A, the red button B).
## Sonic's Gameworld asks 1P/2P, mode and difficulty before a floor's framed page picture shows: a touch at
## --touch lands wherever the game is by then, so read the PNGs, not a fixed expectation.
extends Node3D

const SYS_SCENE := "res://Scenes/Objects/system.tscn"
const CART_SCENE := "res://Scenes/Objects/media/cartridge.tscn"
var CORE := "genesis_plus_gx"

var _leg := "book"
var _rom := ""
var _out := "res://probe_out/pico_book"
var _at: Array[int] = [600, 900, 1200, 1500]
var _touch_at := 900
var _page := 1
var _uv := Vector2(0.11, 0.19)
## Emulated frames the pen hovers over the surface before its press (--hover=N).
var _hover_frames := 5
var _pass := 0
var _fail := 0
var _sys: RetroSystem = null
var _lib: Libretro = null


func _ready() -> void:
	get_tree().create_timer(300.0).timeout.connect(func() -> void:
		print("[pico-book] TIMEOUT")
		get_tree().quit(1))
	await _run()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--leg="):
			_leg = arg.substr(6)
		elif arg.begins_with("--rom="):
			_rom = arg.substr(6)
		elif arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--core="):
			CORE = arg.substr(7)
		elif arg.begins_with("--hover="):
			_hover_frames = arg.substr(8).to_int()
		elif arg.begins_with("--page="):
			_page = arg.substr(7).to_int()
		elif arg.begins_with("--touch="):
			_touch_at = arg.substr(8).to_int()
		elif arg.begins_with("--uv="):
			var p := arg.substr(5).split(",")
			_uv = Vector2(p[0].to_float(), p[1].to_float())
		elif arg.begins_with("--at="):
			_at.clear()
			for piece: String in arg.substr(5).split(",", false):
				_at.append(piece.to_int())
			_at.sort()
	if _rom.is_empty() or not FileAccess.file_exists(_rom):
		print("[pico-book] SKIP  pass --rom=<a Pico ROM>")
		get_tree().quit(0)
		return
	if CoreDownloadManager.installed_core_lib(CORE).is_empty():
		print("[pico-book] SKIP  no %s core under %s" % [CORE, CoreDownloadManager.default_core_root()])
		get_tree().quit(0)
		return
	print("[pico-book] leg=%s rom=%s page=%d uv=%s touch at %d" % [_leg, _rom.get_file(), _page, _uv, _touch_at])
	_sys = (load(SYS_SCENE) as PackedScene).instantiate() as RetroSystem
	_sys.systemid = "sega_pico"
	_sys.core_name = CORE
	add_child(_sys)
	_sys.freeze = true
	_sys.gravity_scale = 0.0
	await _room_frames(6)
	_lib = _sys.get_libretro_node()
	var cart := (load(CART_SCENE) as PackedScene).instantiate() as RetroCartridge
	cart.systemid = "sega_pico"
	cart.rom_path = _rom
	cart.save_id = "picobookprobe"
	add_child(cart)
	cart.freeze = true
	await _room_frames(10)
	_sys.restore_cartridge(cart)
	await _room_frames(20)
	var model := _sys.get_model() as RetroSystemModelPico
	var book := model.get("_book_touch") as RetroSystemModelPico.PicoBook if model != null else null
	_ok("the seated book is a touch surface", book != null)
	_sys.power_on()
	_ok("it switches on", _sys.is_powered_on)
	if not _sys.is_powered_on or book == null:
		return _finish()
	_ok("and the core runs", await _runs())
	if _leg != "turn":
		model.set_page(_page, "probe")
	var dir := _out
	if dir.begins_with("res://") or dir.begins_with("user://"):
		dir = ProjectSettings.globalize_path(dir)
	DirAccess.make_dir_recursive_absolute(dir)
	var base: int = _lib.GetFrameCount()
	if _leg.begins_with("sweep"):
		await _emulated(base + _touch_at - _lib.GetFrameCount())
		await _sweep(model, book, dir)
		_sys.power_off()
		await _room_frames(10)
		return _finish()
	var touched := false
	for at: int in _at:
		if not touched and at > _touch_at:
			await _emulated(base + _touch_at - _lib.GetFrameCount())
			await _press(model, book)
			touched = true
		await _emulated(base + at - _lib.GetFrameCount())
		_shot(dir, at)
	_sys.power_off()
	await _room_frames(10)
	_finish()


## The pen pressed at _uv for 10 frames: on the book's own surface, or the pad's (the control).
func _press(model: RetroSystemModelPico, book: HandheldTouchPad) -> void:
	if _leg == "none":
		print("[pico-book] nothing pressed (control)")
		return
	if _leg == "turn":
		model.set_page(_page, "probe turned it")
		print("[pico-book] the book turned to page %d, frame %d" % [_page, _lib.GetFrameCount()])
		return
	if _leg == "red":
		var red := model.get_node("RedButton") as VRButton
		red.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.PRESSED, null, red, red.global_position, red.global_position))
		await _emulated(10)
		red.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.RELEASED, null, red, red.global_position, red.global_position))
		print("[pico-book] pressed the red button, frame %d" % _lib.GetFrameCount())
		return
	var surface: HandheldTouchPad = book if _leg == "book" else model.get_node("PadTouch") as HandheldTouchPad
	var p := Vector3((_uv.x - 0.5) * surface.pad_size.x, 0.0, (_uv.y - 0.5) * surface.pad_size.y)
	var at := surface.to_global(p)
	surface.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.MOVED, null, surface, at, at))
	# The pen arrives over the surface before its tip goes down, as a hand brings it: Sonic's Gameworld takes no press
	# that comes in the frame the pen appears (measured: 5 frames over it first, and the race starts; 1, and nothing).
	await _emulated(_hover_frames)
	surface.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.PRESSED, null, surface, at, at))
	await _emulated(10)
	surface.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.RELEASED, null, surface, at, at))
	await _emulated(10)
	surface.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.EXITED, null, surface, at, at))
	print("[pico-book] pressed the %s at %s, frame %d" % [_leg, _uv, _lib.GetFrameCount()])


## --leg=sweep_book / sweep_pad: a 6 x 4 grid of presses across the surface, one every 90 frames, from --touch on.
## Prints the first point after which the picture moved off where it was by more than a fifth of its pixels.
func _sweep(model: RetroSystemModelPico, book: HandheldTouchPad, dir: String) -> void:
	var surface: HandheldTouchPad = book if _leg == "sweep_book" else model.get_node("PadTouch") as HandheldTouchPad
	var before := _frame()
	for j in 4:
		for i in 6:
			var uv := Vector2((i + 0.5) / 6.0, (j + 0.5) / 4.0)
			var at := surface.to_global(Vector3((uv.x - 0.5) * surface.pad_size.x, 0.0, (uv.y - 0.5) * surface.pad_size.y))
			surface.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.MOVED, null, surface, at, at))
			await _emulated(5)
			surface.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.PRESSED, null, surface, at, at))
			await _emulated(10)
			surface.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.RELEASED, null, surface, at, at))
			surface.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.EXITED, null, surface, at, at))
			await _emulated(75)
			var now := _frame()
			var moved := _moved(before, now)
			print("[pico-book] %s press at (%.2f, %.2f): %.0f%% of the picture changed" % [_leg, uv.x, uv.y, moved * 100.0])
			if moved > 0.2:
				now.save_png("%s/%s_hit.png" % [dir, _leg])
				_ok("a press on the %s moved the game, at (%.2f, %.2f)" % [_leg.trim_prefix("sweep_"), uv.x, uv.y], true)
				return
	_ok("a press somewhere on the %s moved the game" % _leg.trim_prefix("sweep_"), false)


func _frame() -> Image:
	var img: Image = (_lib.GetVideoImage() as Image).duplicate()
	img.convert(Image.FORMAT_RGB8)
	return img


func _moved(a: Image, b: Image) -> float:
	if a.get_size() != b.get_size():
		return 1.0
	var n := 0
	var d := 0
	for y in range(0, a.get_height(), 4):
		for x in range(0, a.get_width(), 4):
			n += 1
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			if absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) > 0.1:
				d += 1
	return float(d) / float(n)


func _shot(dir: String, at: int) -> void:
	var screen: Image = _lib.GetVideoImage()
	if screen == null or screen.is_empty():
		_ok("a picture at frame %d" % at, false)
		return
	screen = screen.duplicate() as Image
	screen.convert(Image.FORMAT_RGB8)
	var hash := screen.get_data().hex_encode().md5_text()
	var stem := "%s/%s_%05d" % [dir, _leg, at]
	screen.save_png(stem + ".png")
	print("[pico-book] frame %d %s md5=%s %s.png" % [at, str(screen.get_size()), hash, stem])


func _runs() -> bool:
	var was: int = _lib.GetFrameCount()
	for i in range(600):
		await get_tree().process_frame
		if _lib.GetFrameCount() > was + 5:
			return true
	return false


func _emulated(n: int) -> void:
	if n <= 0:
		return
	var target: int = _lib.GetFrameCount() + n
	var guard := n * 40 + 400
	while _lib.GetFrameCount() < target and guard > 0:
		guard -= 1
		await get_tree().process_frame


func _room_frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


func _ok(check: String, cond: bool, detail := "") -> void:
	if cond:
		_pass += 1
		print("[pico-book] PASS  %s" % check)
	else:
		_fail += 1
		print("[pico-book] FAIL  %s%s" % [check, "  — " + detail if not detail.is_empty() else ""])


func _finish() -> void:
	print("[pico-book] RESULT %d passed, %d failed: %s" % [_pass, _fail, "PASS" if _fail == 0 else "FAIL"])
	get_tree().quit(0 if _fail == 0 else 1)
