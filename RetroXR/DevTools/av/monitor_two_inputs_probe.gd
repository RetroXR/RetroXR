## Two sources on one set: the Commodore 1702 bug report ("When I plugged in 2 things,
## the display completely broke"), and the same two-input case on any other cabinet.
##
## Two pattern boxes (video_source_probe_device.gd: no core, a phono VIDEO OUT, and an
## AUDIO OUT on the second) are cabled with real composite cords to the set's first two
## inputs, in either order, and SOURCE (or the 1702's own SIGNAL SELECT) walks between
## them with the set on, off and on again. Each step prints what the glass samples and
## writes a still of the front.
##
## The 1702 is a mod: --mod=<zip> mounts it in-process (sega_cd2_probe's arrangement).
## Windowed, never headless (the stills):
##
##   "$godot" --path RetroXR --resolution 640x480 --position 20,20 \
##     res://DevTools/av/monitor_two_inputs_probe.tscn -- \
##     --shell=xenu.c1702:c1702 --mod=<retroxr-models>/mods/packs/xenu.c1702.zip \
##     [--order=front|rear] [--out=<dir>]
##
## --shell= "" is the stock body; cbm_1084s, cbm_1080, or a mod's shell id.
## Exits 1 when a check fails.
extends Node3D

const TV_SCENE := preload("res://Scenes/Objects/tv.tscn")
const CABLE_SCENE := preload("res://Scenes/Objects/cables/composite_cable.tscn")
const PORT_SCENE := preload("res://Scenes/Objects/cables/rca_port.tscn")
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const DEVICE_SCRIPT := preload("res://DevTools/av/video_source_probe_device.gd")

var _shell := "xenu.c1702:c1702"
var _mod := ""
var _out := ""
var _order := "front"
var _real := false
## --lead=B0:CompositePort,B1:AudioLIn2: one C64, its lead's plugs seated in that order.
var _lead_plan := ""
var _switch := ""
var _failed := 0
var _shot := 0
var _cam: Camera3D
var _tv: RetroTV


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shell="):
			_shell = a.substr(8)
		elif a.begins_with("--mod="):
			_mod = a.substr(6)
		elif a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--lead="):
			_lead_plan = a.substr(7)
		elif a.begins_with("--switch="):
			_switch = a.substr(9)
		elif a == "--real":
			_real = true
		elif a.begins_with("--order="):
			_order = a.substr(8)
	if _out.is_empty():
		_out = OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(_out)
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[two-in] TIMEOUT")
		get_tree().quit(2))
	get_tree().current_scene = self
	if not _mod.is_empty() and RetroTV.mod_shells().any(func(r: Variant) -> bool: return str(r).contains(_shell)):
		# Probes keep the player's installed mods: it is there already.
		print("[two-in] %s is already registered by an installed mod; not mounting %s" % [_shell, _mod])
	elif not _mod.is_empty() and not _mount(_mod):
		get_tree().quit(2)
		return
	_run()


## The mod mounted and registered the way ModManager does (sega_cd2_probe).
func _mount(zip: String) -> bool:
	var path := zip.replace("\\", "/")
	if not ProjectSettings.load_resource_pack(path, false):
		print("[two-in] could not mount %s" % path)
		return false
	var id := path.get_file().get_basename()
	ModUids.register(id)
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://mods/%s/mod.json" % id))
	if not data is Dictionary:
		print("[two-in] %s has no mod.json" % id)
		return false
	var manifest := ModManifest.parse(data as Dictionary)
	var api := ModApi.new(manifest, ModHooks.new(get_tree()))
	((load(manifest.entry) as GDScript).new() as RetroMod).register(api)
	print("[two-in] mounted %s %s (%s)" % [id, manifest.version, "; ".join(api.problems())])
	return not api.failed()


func _run() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.2, 0.21, 0.24)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.85)
	add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-30, 20, 0)
	add_child(light)
	_tv = TV_SCENE.instantiate() as RetroTV
	_tv.tv_model = _shell
	_tv.freeze = true
	add_child(_tv)
	_tv.add_to_group("spawned")
	await _wait(60)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	var ids := _tv.panel().input_ids()
	print("[two-in] shell '%s' -> %s, inputs %s" % [_shell,
		_tv.shell().scene_file_path if _tv.shell() != null else "stock body", ids])
	var composite: Array[int] = []
	for id: int in ids:
		if TvInputKinds.kind_of(id) == "composite":
			composite.append(id)
	if composite.size() < 2:
		print("[two-in] fewer than two composite inputs: the second source goes on %d" % ids[1])
		composite.append(ids[1])
	var first := composite[0]
	var second := composite[1]
	_cam = Camera3D.new()
	_cam.fov = 40.0
	add_child(_cam)
	_cam.make_current()
	_cam.global_position = _tv.global_position + Vector3(0.0, 0.03, 0.9)
	_cam.look_at(_tv.global_position + Vector3(0, 0.03, 0))
	_tv.set_power(true)
	await _wait(20)

	if not _lead_plan.is_empty():
		await _lead_leg()
		return
	var a: Node3D
	var b: Node3D
	if _real:
		a = await _make_machine("C64", "c64", "c64_wedge", "vice_x64sc", Vector3(0.7, 0, 0))
		b = await _make_machine("VIC20", "vic20", "vic20_wedge", "vice_xvic", Vector3(-0.7, 0, 0))
	else:
		a = _make_device("BoxA", Vector3(1.2, 0, 0), DEVICE_SCRIPT.bars(Vector2i(320, 240)), false)
		b = _make_device("BoxB", Vector3(-1.2, 0, 0), _solid(Color(0.1, 0.8, 0.2)), true)
	await _wait(10)
	_tv.set_source(first as RetroTV.Source)
	await _wait(20)
	await _still("0_empty")

	var plan := [[a, first], [b, second]] if _order == "front" else [[b, second], [a, first]]
	await _cable(plan[0][0], plan[0][1])
	await _report("1_one_source")
	await _cable(plan[1][0], plan[1][1])
	await _report("2_both")
	_check(_filed_on(a) == first, "%s is filed on %d (is %d)" % [a.name, first, _filed_on(a)])
	_check(_filed_on(b) == second, "%s is filed on %d (is %d)" % [b.name, second, _filed_on(b)])

	await _select(first)
	await _report("3_first_selected")
	_check(_shows(a), "input %d shows %s" % [first, a.name])
	await _select(second)
	await _report("4_second_selected")
	_check(_shows(b), "input %d shows %s" % [second, b.name])
	await _select(first)
	await _report("5_first_again")
	_check(_shows(a), "back on %d, %s again" % [first, a.name])

	_tv.set_power(false)
	await _wait(20)
	_tv.set_power(true)
	await _wait(30)
	await _report("6_power_cycled")
	_check(_shows(a), "after a power cycle, %s" % a.name)

	print("[two-in] %s" % ("PASS" if _failed == 0 else "FAIL %d" % _failed))
	get_tree().quit(0 if _failed == 0 else 1)


## One C64 and its own lead, plug by plug into the jacks --lead names, the input
## selected by --switch (front/rear), a still after each plug.
func _lead_leg() -> void:
	# A plug may name its machine ("VIC20.PlugB1:AudioLIn"); bare names are the C64's.
	var machines := {"C64": await _make_machine("C64", "c64", "c64_wedge", "vice_x64sc", Vector3(0.7, 0, 0))}
	if _lead_plan.contains("VIC20."):
		machines["VIC20"] = await _make_machine("VIC20", "vic20", "vic20_wedge", "vice_xvic", Vector3(-0.7, 0, 0))
	for m: RetroSystem in machines.values():
		var din: XRToolsSnapZone = null
		for z in m.find_children("*", "MultiAvPort", true, false):
			din = z
		din.pick_up_object((m.get_meta("lead") as Node3D).get_node("PlugA0") as XRToolsPickable)
	await _wait(20)
	if _switch == "rear":
		await _select(RetroTV.Source.COMPOSITE_2)
	elif _switch == "front":
		await _select(RetroTV.Source.COMPOSITE_1)
	_tag = _lead_plan.replace(":", "-").replace(",", "_").replace("Plug", "") + "_" + (_switch if _switch != "" else "sw")
	await _report("0_din_only")
	var step := 1
	for pair: String in _lead_plan.split(","):
		var bits := pair.split(":")
		var jack := _tv.get_node_or_null(bits[1]) as RcaPort
		if jack == null:
			_check(false, "the set has a %s" % bits[1])
			continue
		var who := bits[0].get_slice(".", 0) if bits[0].contains(".") else "C64"
		var plug := bits[0].get_slice(".", 1) if bits[0].contains(".") else bits[0]
		print("[two-in] seat %s's %s in %s (enabled %s)" % [who, plug, bits[1], jack.enabled])
		jack.pick_up_object(((machines[who] as Node).get_meta("lead") as Node3D).get_node(plug) as XRToolsPickable)
		await _wait(60)
		await _report("%d_%s" % [step, bits[0]])
		step += 1
	for who: String in machines:
		print("[two-in] input for %s %d" % [who, _tv.input_for_device(machines[who])])
	for step_input: int in [0, 1]:
		await _select(step_input)
		await _report("shown_on_%d" % step_input)
	print("[two-in] %s" % ("PASS" if _failed == 0 else "FAIL %d" % _failed))
	get_tree().quit(0 if _failed == 0 else 1)


var _tag := ""


## SOURCE, or the 1702's own SIGNAL SELECT when the shell has one (what a player moves).
func _select(input: int) -> void:
	var shell := _tv.shell()
	if shell != null and "signal_switch" in shell and shell.get("signal_switch") != null:
		var slider := shell.get("signal_switch") as VRSlider
		slider.set_value(1.0 if input == RetroTV.Source.COMPOSITE_2 else 0.0)
		print("[two-in] SIGNAL SELECT -> %s" % ("REAR" if slider.value > 0.5 else "FRONT"))
	else:
		_tv.set_source(input as RetroTV.Source)
	await _wait(30)


func _report(tag: String) -> void:
	var shown := _shown()
	var who := "none"
	for dev: Node in get_children():
		if dev.has_method("get_video_texture") and dev.get_video_texture() == shown:
			who = dev.name
	print("[two-in] %s: source=%d selected=%s glass=%s (%s) filed=%s" % [tag,
		_tv.current_source, _tv.panel().selected_system(), shown, who,
		_filed_summary()])
	await _still(tag)


func _filed_summary() -> String:
	var parts: PackedStringArray = []
	var systems: Array = _tv.panel()._connected_systems
	for i in systems.size():
		if is_instance_valid(systems[i]):
			parts.append("%d:%s" % [i, (systems[i] as Node).name])
	return ",".join(parts)


func _still(tag: String) -> void:
	await _wait(4)
	await RenderingServer.frame_post_draw
	var name := "%s_%s_%s.png" % [_shell.replace(":", "_") if not _shell.is_empty() else "stock",
		_tag if _tag != "" else _order, tag]
	get_viewport().get_texture().get_image().save_png(_out.path_join(name))
	print("[two-in] wrote %s" % name)


## A box with a phono VIDEO OUT (and AUDIO OUT when `audio`), its texture `tex`.
func _make_device(dev_name: String, at: Vector3, tex: Texture2D, audio: bool) -> Node3D:
	var dev := Node3D.new()
	dev.set_script(DEVICE_SCRIPT)
	dev.name = dev_name
	dev.position = at
	dev.set("texture", tex)
	for row: Array in ([["VideoOut", RcaPort.Channel.VIDEO]]
			+ ([["AudioOut", RcaPort.Channel.AUDIO_L]] if audio else [])):
		var port := PORT_SCENE.instantiate() as RcaPort
		port.name = row[0]
		port.channel = row[1]
		port.direction = RcaPort.Direction.OUT
		dev.add_child(port)
	add_child(dev)
	return dev


## A composite cord from the device's VIDEO OUT to the input's video jack (and its
## AUDIO OUT, if it has one, to the input's L jack).
func _cable(dev: Node3D, input: int) -> void:
	var ports: Array = _tv.panel()._av_ports[input]
	if dev is RetroSystem:
		await _lead(dev as RetroSystem, ports, input)
		return
	var pairs := [["VideoOut", ports[0]]]
	if dev.has_node("AudioOut") and ports.size() > 1:
		pairs.append(["AudioOut", ports[1]])
	for pair: Array in pairs:
		var cable := CABLE_SCENE.instantiate() as Node3D
		cable.position = dev.position + Vector3(0, 0, -0.6)
		add_child(cable)
		await _wait(20)
		(dev.get_node(pair[0]) as RcaPort).pick_up_object(cable.get_node("PlugA0") as RcaPlug)
		(pair[1] as RcaPort).pick_up_object(cable.get_node("PlugB0") as RcaPlug)
		print("[two-in] %s.%s -> %s (input %d)" % [dev.name, pair[0], (pair[1] as Node).name, input])
	await _wait(45)


## A machine on its own A/V lead (c64_av_cable / vic20_av_cable): the DIN in the
## computer, the yellow plug in the input's video jack and the white in its L.
func _lead(sys: RetroSystem, ports: Array, input: int) -> void:
	var lead := sys.get_meta("lead") as Node3D
	var din: XRToolsSnapZone = null
	for z in sys.find_children("*", "MultiAvPort", true, false):
		din = z
	if din == null:
		_check(false, "%s has a MultiAvPort for its lead" % sys.name)
		return
	din.pick_up_object(lead.get_node("PlugA0") as XRToolsPickable)
	await _wait(10)
	(ports[0] as RcaPort).pick_up_object(lead.get_node("PlugB0") as XRToolsPickable)
	(ports[1] as RcaPort).pick_up_object(lead.get_node("PlugB1") as XRToolsPickable)
	print("[two-in] %s lead: %s -> %s + %s (input %d)" % [sys.name, din.name,
		(ports[0] as Node).name, (ports[1] as Node).name, input])
	await _wait(60)


## A real machine, its core started with no content (VICE boots to BASIC).
func _make_machine(n: String, sysid: String, model: String, core: String, at: Vector3) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.name = n
	sys.systemid = sysid
	sys.model_id = model
	sys.core_name = core
	sys.freeze = true
	sys.position = at + Vector3(0, -0.3, 0.3)
	add_child(sys)
	sys.add_to_group("spawned")
	var lead := (load("res://Scenes/Objects/cables/%s_av_cable.tscn" % sysid) as PackedScene).instantiate() as Node3D
	lead.position = at + Vector3(0, -0.3, 0)
	add_child(lead)
	sys.set_meta("lead", lead)
	await _wait(30)
	sys.power_on()
	print("[two-in] %s powered %s" % [n, sys.is_powered_on])
	await _wait(120)
	return sys


func _shows(dev: Node3D) -> bool:
	var tex: Texture2D = dev.get_video_texture() if dev.has_method("get_video_texture") else null
	return tex != null and _shown() == tex


func _solid(c: Color) -> ImageTexture:
	var img := Image.create(320, 240, false, Image.FORMAT_RGBA8)
	img.fill(c)
	return ImageTexture.create_from_image(img)


## What the glass is sampling (video_source_probe._shown).
func _shown() -> Texture2D:
	var mat: Material = _tv.get_screen_mesh().get_surface_override_material(0)
	if mat == _tv._display._crt_material:
		return _tv._display._crt_source_tex
	if mat is ShaderMaterial:
		return (mat as ShaderMaterial).get_shader_parameter("source_tex") as Texture2D
	return null


func _filed_on(dev: Node) -> int:
	var systems: Array = _tv.panel()._connected_systems
	for i in systems.size():
		if is_instance_valid(systems[i]) and systems[i] == dev:
			return i
	return -1


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
	print("[two-in] %s  %s" % ["ok  " if ok else "FAIL", what])


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame
