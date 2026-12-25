## The modular PC tower, shut, opened and built (RetroSystemModelPCModular): stills of the three states.
##
##     "$godot" --path RetroXR --resolution 960x720 --position 20,20 \
##         res://DevTools/models/pc_modular_probe.tscn -- --out=/path/to/stills [--build=486|p5|p6]
##
## Windowed, never --headless: the dummy renderer draws nothing.
extends Node3D

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const PART_SCENE := preload("res://Scenes/Objects/pc/pc_part.tscn")

var out_dir := ""
var build := "486"
var _cam: Camera3D
var _keep: Array[Node] = []
var _parts: Array[Node] = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--out="):
			out_dir = String(a).trim_prefix("--out=")
		elif String(a).begins_with("--build="):
			build = String(a).trim_prefix("--build=")
	if not out_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(out_dir)
	get_tree().create_timer(120.0).timeout.connect(func() -> void: get_tree().quit(2))
	_light()
	await _run()
	get_tree().quit(0)


func _light() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.57, 0.62)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.62, 0.68)
	env.ambient_light_energy = 0.9
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-40, 60, 0)
	key.light_energy = 1.5
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, -120, 0)
	fill.light_energy = 0.7
	add_child(fill)
	_cam = Camera3D.new()
	_cam.fov = 38.0
	add_child(_cam)


func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _shot(shot_name: String, from: Vector3, at: Vector3) -> void:
	for layer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	for n in get_tree().root.find_children("*", "VisualInstance3D", true, false):
		if n is Light3D:
			continue
		var wanted := _keep.any(func(k: Node) -> bool:
			return is_instance_valid(k) and (k == n or k.is_ancestor_of(n)))
		# Only ever HIDE: a node the model hid itself (the shell's closed case) must stay hidden.
		if not wanted and not _is_part_of(n as Node3D):
			(n as VisualInstance3D).visible = false
	_cam.position = from
	_cam.look_at(at, Vector3.UP)
	# The models' textures stream in: a picture taken at once is of their smallest copies.
	await _wait(45)
	await RenderingServer.frame_post_draw
	if out_dir.is_empty():
		return
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, shot_name])
	print("[probe] wrote %s" % shot_name)


func _is_part_of(n: Node3D) -> bool:
	for p in _parts:
		if is_instance_valid(p) and (p == n or p.is_ancestor_of(n)):
			return true
	return false


func _part(id: String) -> PcPart:
	var p := PART_SCENE.instantiate() as PcPart
	p.part_id = id
	p.freeze = true
	add_child(p)
	_parts.append(p)
	return p


func _seat(zone: XRToolsSnapZone, part: Node3D) -> void:
	zone.pick_up_object(part)
	await _wait(2)


func _run() -> void:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.model_id = "pc_modular"
	sys.systemid = "win9x"
	sys.freeze = true
	add_child(sys)
	sys.global_position = Vector3(0, 1, 0)
	await _wait(30)
	var m := sys.get_model() as RetroSystemModelPCModular
	_keep.append(m)
	for key_name: String in ["PowerButton", "ResetButton", "EjectButton"]:
		_keep.append(sys.get_node(key_name))      # the keys are the system's, not the model's: without them the front shows none
	var panel_node: Node = m.panel_zone().picked_up_object
	_keep.append(panel_node)
	var base := sys.global_position
	var shut_cam := base + Vector3(-0.75, 0.55, 0.65)
	await _shot("1_shut", shut_cam, base + Vector3(0, 0.21, 0))
	# Off: the cover goes to the floor beside the case.
	m.panel_zone().drop_object()
	if is_instance_valid(panel_node):
		(panel_node as Node3D).global_position = base + Vector3(-0.5, 0.0, 0.0)
	await _wait(5)
	var open_cam := base + Vector3(-0.85, 0.5, 0.35)
	await _shot("2_open_empty", open_cam, base + Vector3(0, 0.21, 0))
	var ids: Array = {
		"486": ["board_486", "cpu_486dx2_66", ["ram_simm_8", "ram_simm_8"], ["video_et4000", "sound_sb16"]],
		"p5": ["board_p5", "cpu_p5_133", ["ram_dimm_32", "ram_dimm_32"], ["video_s3_trio64", "sound_sb16", "voodoo_4mb"]],
		"p6": ["board_p6", "cpu_piii_500", ["ram_dimm_128"], ["video_s3_trio64", "sound_sb16", "voodoo_8mb"]],
	}[build]
	var board := _part(ids[0])
	await _seat(m.seat("BoardSeat"), board)
	await _seat(board.socket("Cpu"), _part(ids[1]))
	var i := 0
	for r: String in ids[2]:
		await _seat(board.socket("Ram%d" % i), _part(r))
		i += 1
	for c: String in ids[3]:
		var card := _part(c)
		for z: XRToolsSnapZone in board.sockets():
			if z.name.begins_with("Slot") and not z.has_snapped_object() and z.snap_filter.call(card):
				await _seat(z, card)
				break
	await _seat(m.seat("CdBay"), _part("drive_cd"))
	await _seat(m.seat("Floppy35Bay"), _part("drive_floppy35"))
	await _seat(m.seat("HddBay0"), _part("hdd_disk"))
	await _seat(m.seat("HddBay1"), _part("hdd_disk"))
	await _seat(m.seat("ExtraBay"), _part("drive_floppy525"))
	await _wait(5)
	print("[probe] build: %s -- gap: '%s'" % [PcBuild.summary(m.current_build()), m.power_gap()])
	await _shot("3_built_side", open_cam, base + Vector3(0, 0.21, 0))
	await _shot("28_cables_board", base + Vector3(-0.42, 0.32, 0.02), base + Vector3(0.04, 0.24, 0.0))
	await _shot("29_cables_drives", base + Vector3(-0.32, 0.40, -0.16), base + Vector3(0, 0.29, 0.05))
	await _shot("30_disks", base + Vector3(-0.34, 0.14, -0.05), base + Vector3(0, 0.06, 0.08))
	await _shot("4_built_front", base + Vector3(0.05, 0.4, 0.8), base + Vector3(0, 0.25, 0))
	await _shot("5_front_close", base + Vector3(0.0, 0.33, 0.55), base + Vector3(0, 0.29, 0.2))
	await _shot("23_reset_and_power", base + Vector3(0.03, 0.14, 0.46), base + Vector3(0.03, 0.122, 0.234))
	await _shot("24_reset_oblique", base + Vector3(-0.12, 0.2, 0.42), base + Vector3(0.03, 0.122, 0.234))
	await _shot("6_back", base + Vector3(0.25, 0.3, -0.75), base + Vector3(0, 0.2, -0.2))
	await _shot("12_inlet_back", base + Vector3(0.0, 0.12, -0.55), base + Vector3(0.05, 0.08, -0.22))
	await _shot("13_inlet_side", base + Vector3(-0.45, 0.10, -0.12), base + Vector3(0.05, 0.075, -0.19))
	await _shot("14_io_back", base + Vector3(0.12, 0.27, -0.55), base + Vector3(0.05, 0.27, -0.22))
	# Shut again: what is inside is not drawn, and nothing outside may change for it. The same view, open and shut.
	for shut: bool in [false, true]:
		if shut:
			m.panel_zone().pick_up_object(panel_node as Node3D)
			await _wait(20)
		var tag := "shut" if shut else "open"
		await _shot("25_%s_front" % tag, shut_cam, base + Vector3(0, 0.21, 0))
		print("[probe] %s: %d draw calls, %d triangles" % [tag, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		await _shot("31_%s_back_full" % tag, base + Vector3(-0.12, 0.28, -1.0), base + Vector3(0, 0.21, -0.2))
		await _shot("32_%s_back_low" % tag, base + Vector3(-0.1, 0.12, -0.55), base + Vector3(-0.005, 0.10, -0.22))
		await _shot("33_%s_back_right" % tag, base + Vector3(0.6, 0.45, -0.65), base + Vector3(0, 0.21, 0))
		await _shot("26_%s_back" % tag, base + Vector3(-0.15, 0.3, -0.62), base + Vector3(0, 0.22, -0.2))
		await _shot("27_%s_face" % tag, base + Vector3(-0.2, 0.36, 0.55), base + Vector3(0, 0.30, 0.2))
	# A mains lead in the inlet: its plug's nose goes into the recess and the shoulder stops at the collar.
	var lead := (load("res://Scenes/Objects/cables/power_cord.tscn") as PackedScene).instantiate() as PowerCord
	lead.position = base + Vector3(0.055, 0.1, -0.5)
	add_child(lead)
	_keep.append(lead)
	await _wait(5)
	var inlet := m.get_node("Back/PowerInlet") as XRToolsSnapZone
	inlet.pick_up_object(lead.appliance_plug)
	await _wait(40)
	print("[probe] mains lead seated: %s, plug at %s" % [inlet.has_snapped_object(), str(m.to_local(lead.appliance_plug.global_position))])
	await _shot("34_inlet_lead", base + Vector3(-0.06, 0.12, -0.42), base + Vector3(0.045, 0.07, -0.22))
	await _shot("35_inlet_lead_side", base + Vector3(0.22, 0.16, -0.33), base + Vector3(0.055, 0.075, -0.23))
	inlet.drop_object()
	_keep.erase(lead)
	lead.queue_free()
	m.panel_zone().drop_object()
	(panel_node as Node3D).global_position = base + Vector3(-0.5, 0.0, 0.0)
	await _wait(5)
	# The CD tray, out (the eject button's own path, SystemTray.press_eject), seen from the front and the side.
	(sys.get("_disc_tray") as Object).call("press_eject")
	await get_tree().create_timer(1.3).timeout
	await _shot("17_tray_out_front", base + Vector3(0.0, 0.45, 0.85), base + Vector3(0, 0.38, 0.2))
	await _shot("18_tray_out_side", base + Vector3(-0.85, 0.5, 0.35), base + Vector3(0, 0.38, 0.2))
	(sys.get("_disc_tray") as Object).call("press_eject")
	await get_tree().create_timer(1.3).timeout
	var psu_node := m.get_node("OpenCase/Insides/PowerSupply") as Node3D
	await _shot("15_psu_from_open_side", base + Vector3(-0.30, 0.18, -0.05), base + Vector3(0.03, 0.06, -0.19))
	psu_node.visible = false
	await _shot("16_wall_no_psu", base + Vector3(-0.30, 0.18, -0.05), base + Vector3(0.03, 0.06, -0.19))
	psu_node.visible = true
	await _shot("7_inside_psu", base + Vector3(-0.55, 0.35, -0.45), base + Vector3(0, 0.1, -0.1))
	# The loose parts, from behind, as a hand holds them: what each carries on its own back edge or bracket.
	var board_loose := _part("board_p5")
	var card_loose := _part("video_cga")
	var sound_loose := _part("sound_sb16")
	board_loose.global_position = Vector3(-1.2, 1.0, 3.0)
	card_loose.global_position = Vector3(-1.2 + 0.40, 1.0, 3.0)
	sound_loose.global_position = Vector3(-1.2 + 0.50, 1.0, 3.0)
	await _wait(3)
	await _shot("10_loose_board_back", Vector3(-1.2, 1.1, 2.4), Vector3(-1.2, 1.0, 2.85))
	await _shot("11_loose_cards_back", Vector3(-0.72, 1.12, 2.5), Vector3(-0.72, 1.04, 2.9))
	# The board's I/O plate close up: straight on, and from a steep angle off its long end (where the parallel port could overhang).
	var io_block := board_loose.find_child("IoBlock", true, false) as Node3D
	if io_block != null:
		var c := io_block.global_position
		await _shot("20_io_plate_front", c + Vector3(0, 0, -0.30), c)
		await _shot("21_io_plate_oblique", c + Vector3(0.18, 0.16, -0.22), c)
		await _shot("22_io_plate_oblique_low", c + Vector3(-0.2, -0.12, -0.2), c)
	var cd_loose := _part("drive_cd")
	cd_loose.global_position = Vector3(-1.2 + 0.7, 1.0, 3.0)
	await _wait(3)
	await _shot("19_loose_cd", Vector3(-0.5, 1.05, 3.5), Vector3(-0.5, 1.0, 3.1))
	# A hard disk's label, as it is read, and a 5.25 inch drive with its latch open.
	var hdd_loose := _part("hdd_disk")
	hdd_loose.set_disk_label("WINDOWS 98 SE")
	hdd_loose.global_position = Vector3(-0.1, 1.0, 3.0)
	var drive525 := _part("drive_floppy525")
	drive525.global_position = Vector3(0.2, 1.0, 3.0)
	drive525.turn_latch(true)
	await _wait(20)
	await _shot("28_disk_label", Vector3(-0.27, 1.16, 3.0), Vector3(-0.08, 1.0, 3.0))
	await _shot("29_latch_open", Vector3(0.2, 1.05, 3.4), Vector3(0.2, 1.0, 3.1))
	await _screen("8_bios_with_disks", m.pre_core_lines("/roms/win9x/Win98.iso"))
	m.seat("HddBay0").drop_object()
	m.seat("HddBay1").drop_object()
	await _wait(3)
	await _screen("9_bios_no_disk", m.pre_core_lines("/roms/win9x/Win98 Setup.iso"))


## The power-on screen's own picture, as a sets would be sent it.
func _screen(shot_name: String, lines: Array[String]) -> void:
	var screen := PreCoreScreen.new()
	add_child(screen)
	screen.start(lines, 0.001, 0.0)
	screen.finish_now()
	await _wait(3)
	await RenderingServer.frame_post_draw
	var tex := screen.texture()
	if out_dir.is_empty() or tex == null:
		return
	tex.get_image().save_png("%s/%s.png" % [out_dir, shot_name])
	print("[probe] wrote %s" % shot_name)
	screen.queue_free()
