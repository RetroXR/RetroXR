## The ColecoVision's special controllers in the real core: turns each and reads what the console counted.
##
##     "$godot" --path RetroXR --resolution 320x240 --position 20,20 res://DevTools/input/coleco_spinner_probe.tscn -- --no-mods
##
## Its cartridge is its own, a few bytes that lean on the BIOS as games do: CONT_SCAN every frame, UPDATE_SPINNER every
## interrupt. It draws the seven bytes from $73EB (both spinner counts, one unused, the sticks, the keypads) as rows of
## eight squares. The core and a ColecoVision BIOS must be installed. WINDOWED: headless has no picture.
extends Node3D

const ROM := "55aa00000000000000003480c90000c90000c90000c90000c90000c90000c32480c38e80f5e5cd881fe1f1fbc97dd3bf7cd3bfc9f3ed5631b973af32" + \
	"eb7332ec73d3c021bd8006100ebfedb3210040cd2d80010040afd3be0b78b120f8210840cd2d8006083effd3be000010fa210060cd2d803ef1d3be21" + \
	"005bcd2d803ed0d3bedbbf3ee0d3bf3e81d3bffb18fef5c5d5e5dbbfcd761f11eb73214458cd2d801a4f0608afcb11ce00d3be10f701400009137bfe" + \
	"f220e6e1d1c1f1ed4500808081068280830084368507860187"
const ROM_PATH := "user://coleco_spinner_probe.col"

var _failed := 0


func _ready() -> void:
	get_tree().create_timer(110.0).timeout.connect(func() -> void:
		print("[spinner] TIMEOUT")
		get_tree().quit(1))
	LoadingOverlay.suspend()
	var rom := ROM.hex_decode()
	rom.resize(0x2000)
	var f := FileAccess.open(ROM_PATH, FileAccess.WRITE)
	f.store_buffer(rom)
	f.close()
	await _run("coleco_super_action", "Roller", 24.0)
	await _run("coleco_wheel", "Wheel", 96.0)
	await _run("coleco_roller", "Ball", 500.0)
	DirAccess.remove_absolute(ROM_PATH)
	print("[spinner] %s" % ("ALL RIGHT" if _failed == 0 else "%d WRONG" % _failed))
	get_tree().quit(int(_failed > 0))


func _say(good: bool, what: String) -> void:
	_failed += int(not good)
	print("[spinner] %s  %s" % ["ok  " if good else "FAIL", what])


func _run(kind: String, part: String, per: float) -> void:
	var sys := (load("res://Scenes/Objects/system.tscn") as PackedScene).instantiate() as RetroSystem
	sys.systemid = "colecovision"
	sys.rom_path = ProjectSettings.globalize_path(ROM_PATH)
	sys.core_name = "gearcoleco"
	sys.freeze = true
	add_child(sys)
	var pad := ConsoleController.make(kind)
	pad.freeze = true
	pad.position = Vector3(0, 0.5, 1)
	add_child(pad)
	await get_tree().create_timer(0.3).timeout
	sys.restore_controller_plug(0, pad.get_plug())
	if pad is ColecoRoller:
		(pad as ColecoRoller).restore_second_lead(sys, 1)
	await get_tree().create_timer(0.5).timeout
	sys.toggle_power()
	var lib := sys.get_libretro_node()
	var t0 := Time.get_ticks_msec()
	while lib.GetCoreIdentity().is_empty() and Time.get_ticks_msec() - t0 < 20000:
		await get_tree().process_frame
	await get_tree().create_timer(2.0).timeout
	var first := _bytes(lib)
	print("[spinner] %s: %s" % [kind, first])
	if first.is_empty():
		_say(false, "%s: no picture" % kind)
		return
	var handle: ControlHandles.Handle = pad.get("_by_node")[part]
	pad.set_process(false)
	for row: Array in [[0.5, 1.0], [-0.25, 1.0], [0.5, 4.0]]:
		var way: float = row[0]
		var was := _bytes(lib)
		var done := 0.0
		while done < 1.0:
			handle.turned = 0.0
			var d := minf(get_process_delta_time() / float(row[1]), 1.0 - done)
			done += d
			if handle.kind == &"ball":
				handle.roll = Vector2(way, way * 0.5) * 0.2 * d
			else:
				handle.turn(way * TAU * d)
			pad._send_joypad(0, 0, 0, 0, 0)
			await get_tree().process_frame
		handle.turned = 0.0
		handle.roll = Vector2.ZERO
		for i in 40:
			pad._send_joypad(0, 0, 0, 0, 0)
			await get_tree().process_frame
		await get_tree().create_timer(0.3).timeout
		var now := _bytes(lib)
		var got := [_signed(now[0] - was[0]), _signed(now[1] - was[1])]
		var want := [way * (per * 0.2 if handle.kind == &"ball" else per), way * per * 0.1 if handle.kind == &"ball" else 0.0]
		_say(_near(got[0], want[0]) and _near(got[1], want[1]),
			"%s: %s in %s s counts %s, wanted %s either way" % [kind, way, row[1], got, want])
	pad._send_joypad(1 << ControllerBindings.JOYPAD_B, 0, 0, 0, 0)
	await get_tree().create_timer(0.3).timeout
	var held := _bytes(lib)
	_say(held[3] != first[3] and held[4] == first[4], "%s: its left button is port 1's alone, %s" % [kind, held.slice(3)])
	if pad is ColecoRoller:
		pad._send_joypad(1 << ControllerBindings.JOYPAD_Y, 0, 0, 0, 0)
		await get_tree().create_timer(0.3).timeout
		held = _bytes(lib)
		_say(held[3] == first[3] and held[6] != first[6], "%s: its right pair is port 2's, %s" % [kind, held.slice(3)])
	sys.toggle_power()
	await get_tree().create_timer(1.0).timeout
	pad.queue_free()
	sys.queue_free()
	await get_tree().create_timer(0.5).timeout


## Two of the game's frames can fall in one of the core's, which makes a fast turn a little more or less.
func _near(got: float, want: float) -> bool:
	return absf(absf(got) - absf(want)) <= 1.0 + absf(want) * 0.1


func _signed(n: int) -> int:
	return posmod(n + 128, 256) - 128


## The seven rows, read off the picture; empty when there is none.
func _bytes(lib: Libretro) -> Array[int]:
	var out: Array[int] = []
	var img := lib.GetVideoImage()
	if img == null or img.is_empty():
		return out
	img = img.duplicate()
	img.convert(Image.FORMAT_RGB8)
	var left := (img.get_width() - 256) / 2
	var top := (img.get_height() - 192) / 2
	for row in 7:
		var n := 0
		for bit in 8:
			n = n * 2 + int(img.get_pixel(left + (4 + bit) * 8 + 4, top + (2 + row * 2) * 8 + 4).r > 0.5)
		out.append(n)
	return out
