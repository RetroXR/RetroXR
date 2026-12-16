## The Commodore 1702's rear LUMA/CHROMA input (TvInputKinds "luma_chroma", 2026-12-16),
## with real cores: one leg per process (one core per process), a still of the glass
## and one of the rear after each leg's wiring, and the set's drawn signal printed.
##
##   "$godot" --path RetroXR --resolution 960x720 --position 20,20 \
##     res://DevTools/av/c1702_svideo_probe.tscn -- --leg=<leg> \
##     [--mod=<retroxr-models>/mods/packs/xenu.c1702.zip] [--out=<dir>]
##
## Legs (the oracle is the set's drawn signal, TvSignal, not the core: VICE draws the
## same frame whatever the cable):
##   lca        a C64 (vice_x64sc) on its Monitor Cable into LUMA, CHROMA and AUDIO: S-Video
##   luma       the same, the red CHROMA plug left out: black and white
##   composite  the C64's composite A/V Cable, its yellow in LUMA: black and white, dots
##   adapter    an N64 (mupen64plus_next, --rom=) on its S-Video lead through the S-Video to
##              phono adapter into LUMA and CHROMA: S-Video
##   svset      a C64 on its Monitor Cable through the phono to S-Video adapter into the
##              stock (Debug) set's S-VIDEO IN: S-Video
##   front      the Monitor Cable's yellow in the 1702's front VIDEO: composite, black and white
##
## --set=cbm_1084s or --set=cbm_1080 runs the same legs on a Commodore monitor (2026-12-16),
## whose ONE CVBS / VIDEO phono is LUMA when its switch says (TvPanel `shares`): the leads go
## into CVBS / VIDEO, AUDIO and CHROMA, and the input is picked with the monitor's own slide
## (the 1084S's front CVBS / RGB at CVBS and rear CVBS / LCA; the 1080's VIDEO MODE COMP. /
## SEP.). Its legs: lca, luma, composite (the A/V Cable at LCA / SEP.: dots), cvbs (the A/V
## Cable at CVBS / COMP.: colour), front (the Monitor Cable at CVBS / COMP.: black and white)
## and flip (front, then the switch to LCA / SEP. with frames of the glass written each
## step, flip_NNN.png, for a clip). Stills are named <set>_<leg>_<tag>.png.
##
## --mod= overlays a newer build of the mod on an installed one (replace on, never
## registered twice), so a probe sees the mod being worked on. Windowed, never headless.
## Exits 1 when a check fails.
extends Node3D

const TV_SCENE := preload("res://Scenes/Objects/tv.tscn")
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const LCA := "res://Scenes/Objects/cables/c64_lca_cable.tscn"
const AV := "res://Scenes/Objects/cables/c64_av_cable.tscn"
const N64_SVIDEO := "res://Scenes/Objects/system_models/nintendo_64/n64_svideo_cable.tscn"
const ADAPTER_A := "res://Scenes/Objects/cables/svideo_rca_adapter.tscn"
const ADAPTER_B := "res://Scenes/Objects/cables/rca_svideo_adapter.tscn"
const SHELL := "xenu.c1702:c1702"

var _leg := "lca"
var _mod := ""
var _out := ""
var _rom := ""
## A Commodore monitor's cabinet id (--set=), or "" for the 1702 / the stock set.
var _set := ""
var _failed := 0
var _cam: Camera3D
var _tv: RetroTV
## The adapter's body (its jacks or its socket), shot close when a leg has one.
var _body: Node3D = null


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--leg="):
			_leg = a.substr(6)
		elif a.begins_with("--mod="):
			_mod = a.substr(6)
		elif a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--rom="):
			_rom = a.substr(6)
		elif a.begins_with("--set="):
			_set = a.substr(6)
	if _out.is_empty():
		_out = OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(_out)
	get_tree().create_timer(150.0).timeout.connect(func() -> void:
		print("[yc] TIMEOUT")
		get_tree().quit(2))
	get_tree().current_scene = self
	if not _mod.is_empty() and not _mount(_mod):
		get_tree().quit(2)
		return
	_run()


## The newer mod over an installed one: its files win (replace on), and its shell is
## registered only if no installed mod already did.
func _mount(zip: String) -> bool:
	var path := zip.replace("\\", "/")
	if not ProjectSettings.load_resource_pack(path, true):
		print("[yc] could not mount %s" % path)
		return false
	var id := path.get_file().get_basename()
	ModUids.register(id)
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://mods/%s/mod.json" % id))
	if not data is Dictionary:
		print("[yc] %s has no mod.json" % id)
		return false
	var manifest := ModManifest.parse(data as Dictionary)
	if RetroTV.mod_shells().any(func(r: Variant) -> bool: return str(r).contains(SHELL)):
		print("[yc] %s %s overlaid on the installed copy" % [id, manifest.version])
		return true
	var api := ModApi.new(manifest, ModHooks.new(get_tree()))
	((load(manifest.entry) as GDScript).new() as RetroMod).register(api)
	print("[yc] mounted %s %s (%s)" % [id, manifest.version, "; ".join(api.problems())])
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
	light.rotation_degrees = Vector3(-30, 160, 0)
	add_child(light)
	var light2 := DirectionalLight3D.new()
	light2.rotation_degrees = Vector3(-30, 20, 0)
	light2.light_energy = 0.7
	add_child(light2)
	_tv = TV_SCENE.instantiate() as RetroTV
	_tv.tv_model = _set if not _set.is_empty() else "" if _leg == "svset" else SHELL
	_tv.freeze = true
	add_child(_tv)
	_tv.add_to_group("spawned")
	await _wait(60)
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	var ids := _tv.panel().input_ids()
	print("[yc] leg %s, set %s, inputs %s (%s)" % [_leg, _tv.tv_model if _tv.tv_model != "" else "stock", ids,
		", ".join(ids.map(func(i: int) -> String: return _tv.source_name(i)))])
	_cam = Camera3D.new()
	_cam.fov = 40.0
	add_child(_cam)
	_cam.make_current()
	_tv.set_power(true)
	await _wait(20)
	if _tv.shell() is CommodoreMonitorShell:
		(_tv.shell() as CommodoreMonitorShell).set_door_open(true)
	var rear := RetroTV.Source.LUMA_CHROMA
	var want: Array = [TvSignal.Kind.SVIDEO, TvSignal.Chroma.FULL]
	var input := rear
	match _leg:
		"lca", "luma":
			var c64 := await _machine("C64", "c64", "vice_x64sc", "")
			var lead := await _lead(LCA, c64)
			_seat(lead, "PlugB0", _tv, "LumaIn")
			_seat(lead, "PlugB1", _tv, "AudioLInY")
			if _leg == "lca":
				_seat(lead, "PlugB2", _tv, "ChromaIn")
			else:
				want = [TvSignal.Kind.SVIDEO, TvSignal.Chroma.MONO]
		"front":
			var c64 := await _machine("C64", "c64", "vice_x64sc", "")
			var lead := await _lead(LCA, c64)
			_seat(lead, "PlugB0", _tv, "CompositePort")
			_seat(lead, "PlugB1", _tv, "AudioLIn")
			if not _set.is_empty():
				_seat(lead, "PlugB2", _tv, "ChromaIn")
			input = RetroTV.Source.COMPOSITE_1
			want = [TvSignal.Kind.COMPOSITE, TvSignal.Chroma.MONO]
		"composite":
			var c64 := await _machine("C64", "c64", "vice_x64sc", "")
			var lead := await _lead(AV, c64)
			_seat(lead, "PlugB0", _tv, "LumaIn")
			_seat(lead, "PlugB1", _tv, "AudioLInY")
			want = [TvSignal.Kind.SVIDEO, TvSignal.Chroma.DOTS]
		"cvbs":
			var c64 := await _machine("C64", "c64", "vice_x64sc", "")
			var lead := await _lead(AV, c64)
			_seat(lead, "PlugB0", _tv, "CompositePort")
			_seat(lead, "PlugB1", _tv, "AudioLIn")
			input = RetroTV.Source.COMPOSITE_1
			want = [TvSignal.Kind.COMPOSITE, TvSignal.Chroma.FULL]
		"flip":
			var c64 := await _machine("C64", "c64", "vice_x64sc", "")
			var lead := await _lead(LCA, c64)
			_seat(lead, "PlugB0", _tv, "CompositePort")
			_seat(lead, "PlugB1", _tv, "AudioLIn")
			_seat(lead, "PlugB2", _tv, "ChromaIn")
			input = RetroTV.Source.COMPOSITE_1
			want = [TvSignal.Kind.COMPOSITE, TvSignal.Chroma.MONO]
		"adapter":
			if _rom.is_empty() or not FileAccess.file_exists(_rom):
				print("[yc] SKIP: the adapter leg needs --rom=<an N64 ROM>")
				get_tree().quit(2)
				return
			var n64 := await _machine("N64", "n64", "mupen64plus_next", _rom)
			var lead := await _lead(N64_SVIDEO, n64)
			var adapter := _spawn(ADAPTER_A, n64.position + Vector3(-0.2, 0.2, -0.35))
			await _wait(20)
			_seat(lead, "PlugB0", adapter.get_node("PlugA0"), "SvideoIn")
			_body = adapter.get_node("PlugA0") as Node3D
			_seat(lead, "PlugB1", _tv, "AudioLInY")
			_seat(adapter, "PlugB0", _tv, "LumaIn")
			_seat(adapter, "PlugB1", _tv, "ChromaIn")
		"svset":
			var c64 := await _machine("C64", "c64", "vice_x64sc", "")
			var lead := await _lead(LCA, c64)
			var adapter := _spawn(ADAPTER_B, c64.position + Vector3(-0.2, 0.2, -0.35))
			await _wait(20)
			_seat(adapter, "PlugA0", _tv, "SvideoIn")
			await _wait(10)
			_seat(lead, "PlugB0", adapter.get_node("PlugB0"), "YIn")
			_seat(lead, "PlugB2", adapter.get_node("PlugB0"), "CIn")
			_seat(lead, "PlugB1", _tv, "AudioLInS")
			_body = adapter.get_node("PlugB0") as Node3D
			input = RetroTV.Source.SVIDEO
	await _wait(90)
	# Away and back, so the OSD names the input as SIGNAL SELECT comes to it.
	if _tv.current_source == input:
		_select(RetroTV.Source.LUMA_CHROMA if input != RetroTV.Source.LUMA_CHROMA else RetroTV.Source.COMPOSITE_1)
		await _wait(30)
	_select(input)
	await _wait(15)
	# The OSD names the input as SOURCE (or SIGNAL SELECT) comes to it.
	await _front("osd")
	await _wait(45)
	_tv.display().refresh_signal()
	var got := [_tv.display().signal_kind(), _tv.display().signal_chroma()]
	print("[yc] %s: %s on %s, drawn %s / %s, filed %s" % [_leg, _tv.source_name(_tv.current_source),
		_tv.current_source, TvSignal.KIND_NAMES[got[0]], TvSignal.Chroma.keys()[got[1]], _filed()])
	_check(_tv.current_source == input, "the set is on %s" % _tv.source_name(input))
	_check(got == want, "drawn %s, want %s" % [got, want])
	_check(_tv.panel().selected_system() != null, "a machine is filed on the input shown")
	if _leg == "flip":
		await _flip()
	await _wait(400 if _leg != "flip" else 30)
	await _front("glass")
	await _rear_still()
	if _body != null:
		var at := _body.global_position
		_cam.global_position = at + Vector3(0.12, 0.08, 0.12)
		_cam.look_at(at)
		await _still("adapter")
	print("[yc] %s" % ("PASS" if _failed == 0 else "FAIL %d" % _failed))
	get_tree().quit(0 if _failed == 0 else 1)


## The flip leg: frames of the glass at CVBS / COMP., the switch moved to LCA / SEP., and
## more frames as the set follows it; then the S-Video it must be.
func _flip() -> void:
	await _wait(300)
	_cam.global_position = _tv.global_position + Vector3(0.0, 0.03, 0.75)
	_cam.look_at(_tv.global_position + Vector3(0, 0.03, 0))
	var frame := 0
	for i in 40:
		await _frame(frame)
		frame += 1
	_select(RetroTV.Source.LUMA_CHROMA)
	for i in 80:
		await _frame(frame)
		frame += 1
	_tv.display().refresh_signal()
	var got := [_tv.display().signal_kind(), _tv.display().signal_chroma()]
	print("[yc] flip: %s, drawn %s / %s" % [_tv.source_name(_tv.current_source), TvSignal.KIND_NAMES[got[0]],
		TvSignal.Chroma.keys()[got[1]]])
	_check(_tv.current_source == RetroTV.Source.LUMA_CHROMA, "the switch put the set on LUMA/CHROMA")
	_check(got == [TvSignal.Kind.SVIDEO, TvSignal.Chroma.FULL], "drawn S-Video in colour after the flip")


func _frame(n: int) -> void:
	await _wait(2)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join("%s_flip_%03d.png" % [_prefix(), n]))


func _prefix() -> String:
	return _set if not _set.is_empty() else "c1702"


## SOURCE, or the 1702's own SIGNAL SELECT where the shell has one (what a player moves),
## or a Commodore monitor's own slides.
func _select(input: int) -> void:
	var shell := _tv.shell()
	if shell is CommodoreMonitorShell:
		var sliders: Dictionary = (shell as CommodoreMonitorShell).sliders
		var yc := input == RetroTV.Source.LUMA_CHROMA
		if sliders.has("LcaSwitch"):
			(sliders["SignalSwitch"] as VRSlider).set_value(0.0)
			(sliders["LcaSwitch"] as VRSlider).set_value(1.0 if yc else 0.0)
			print("[yc] CVBS / RGB at CVBS, CVBS / LCA -> %s" % ("LCA" if yc else "CVBS"))
		elif sliders.has("VideoMode"):
			(sliders["VideoMode"] as VRSlider).set_value(0.5 if yc else 0.0)
			print("[yc] VIDEO MODE -> %s" % ("SEP." if yc else "COMP."))
		return
	if shell != null and "signal_switch" in shell and shell.get("signal_switch") != null:
		var slider := shell.get("signal_switch") as VRSlider
		slider.set_value(1.0 if input == RetroTV.Source.LUMA_CHROMA else 0.0)
		print("[yc] SIGNAL SELECT -> %s" % ("REAR" if slider.value > 0.5 else "FRONT"))
	else:
		_tv.set_source(input as RetroTV.Source)


func _machine(n: String, sysid: String, core: String, rom: String) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.name = n
	sys.systemid = sysid
	sys.core_name = core
	sys.freeze = true
	sys.position = Vector3(0.55, -0.15, -0.25)
	add_child(sys)
	sys.add_to_group("spawned")
	await _wait(30)
	if not rom.is_empty():
		sys.rom_path = rom
	sys.power_on()
	print("[yc] %s powered %s (%s %s)" % [n, sys.is_powered_on, core, rom.get_file()])
	await _wait(60)
	return sys


## A lead with its console plug in the machine's A/V socket.
func _lead(scene: String, sys: RetroSystem) -> Node3D:
	var lead := _spawn(scene, sys.position + Vector3(0, 0.1, -0.3))
	await _wait(20)
	var din: XRToolsSnapZone = null
	for z in sys.find_children("*", "MultiAvPort", true, false):
		din = z
	if din == null:
		_check(false, "%s has a MultiAvPort for its lead" % sys.name)
		return lead
	din.pick_up_object(lead.get_node("PlugA0") as XRToolsPickable)
	await _wait(10)
	return lead


func _spawn(scene: String, at: Vector3) -> Node3D:
	var n := (load(scene) as PackedScene).instantiate() as Node3D
	n.position = at
	add_child(n)
	return n


func _seat(lead: Node, plug: String, on: Node, socket: String) -> void:
	# A Commodore monitor's LUMA and its sound are its CVBS / VIDEO and AUDIO phonos.
	if not _set.is_empty() and on == _tv:
		socket = str({"LumaIn": "CompositePort", "AudioLInY": "AudioLIn"}.get(socket, socket))
	var zone := on.find_child(socket, true, false) as XRToolsSnapZone
	if zone == null:
		_check(false, "%s has a %s" % [on.name, socket])
		return
	zone.pick_up_object(lead.get_node(plug) as XRToolsPickable)
	print("[yc] %s.%s -> %s/%s" % [lead.name, plug, on.name, socket])


func _filed() -> String:
	var parts: PackedStringArray = []
	var systems: Array = _tv.panel()._connected_systems
	for i in systems.size():
		if is_instance_valid(systems[i]):
			parts.append("%s:%s" % [_tv.source_name(i), (systems[i] as Node).name])
	return ",".join(parts)


func _front(tag: String) -> void:
	_cam.global_position = _tv.global_position + Vector3(0.0, 0.03, 0.75)
	_cam.look_at(_tv.global_position + Vector3(0, 0.03, 0))
	await _still(tag)


## The rear terminal plate, from behind and a little to the side.
func _rear_still() -> void:
	var at := (_tv.find_child("ChromaIn" if not _set.is_empty() else "LumaIn", true, false) as Node3D) if _leg != "svset" \
		else (_tv.find_child("SvideoIn", true, false) as Node3D)
	if at == null:
		at = _tv
	var back := -_tv.global_basis.z.normalized()
	_cam.global_position = at.global_position + back * 0.32 + Vector3(0.12, 0.1, 0)
	_cam.look_at(at.global_position)
	await _still("rear")


func _still(tag: String) -> void:
	await _wait(6)
	await RenderingServer.frame_post_draw
	var name := "%s_%s_%s.png" % [_prefix(), _leg, tag]
	get_viewport().get_texture().get_image().save_png(_out.path_join(name))
	print("[yc] wrote %s" % name)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
	print("[yc] %s  %s" % ["ok  " if ok else "FAIL", what])


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame
