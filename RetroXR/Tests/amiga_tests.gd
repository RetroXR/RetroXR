## The Commodore Amiga 500 and Amiga 1000 primitives (RetroSystemModelAmiga500 /
## RetroSystemModelAmiga1000), their units (the 1010 drive, the A501, the A520, the A1000's
## keyboard), their supplies, PUAE's options and the tank mouse.
##
##     "$godot" --headless --path RetroXR res://Tests/amiga_tests.tscn
##
## registry/ both models are the Amiga's rows, the A500 its default, each yielding to a mod's;
##           the A500's supply is the 312503 brick and its square 5-pin plug, the A1000's a
##           C14; puae is the core and boots to Kickstart with nothing in it; the card offers
##           both mice and the four units; PUAE is pinned per model and unit.
## keys/     the A500's 94 keys on keymap.json's pivots, each its own code; a key sends nothing
##           to a machine that is off, its down and up to one that is on, the cap going 3.5
##           down the plate's normal; CAPS LOCK flips on the core's word and lights its lamp.
## system/   a RetroSystem spawned as an amiga wears the A500: its anchors, the two CONTROL
##           PORTs on the back (DE-9, CONTROL PORT 1 libretro port 1 for a joystick and 0
##           for a mouse), the drive in the right end taking the disk along -X and pushing it
##           back out by EJECT, DISK DRIVE on the back, no KYBD, the DC inlet in POWER, the
##           three phonos, the trapdoor and RGB sockets where the A501 and A520 go.
## units/    the 1010, A501 and A520 each wear their built body; the 1010's plug joins it in
##           DISK DRIVE and turns PUAE's second drive on (a drive list of both disks); the
##           A501 in the trapdoor makes the machine an A500 with its 512K; a disk swapped live
##           over a cabled 1010 is guarded on the stock PUAE and live on RetroXR's build, and the
##           1010's own disk goes in as image 1 alone there; the A520 on RGB
##           adds a composite VIDEO OUT and takes nothing of the computer's own.
## trapdoor/ the trapdoor cover goes back on over a seated A501 (and the card stays in under it);
##           the desktop ray from the open bay takes the card, not the computer round it.
## a1000/    the A1000 spawned by id: its C14, KYBD and DISK DRIVE on the back, its drive in
##           the front; its keyboard a unit whose caps are keys, typing into the computer its
##           lead is in (and nothing to one that is off), CAPS LOCK latching.
## brick/    the 312503 drawn as itself, its plug the square DIN with round pins, seating in
##           POWER.
## mouse/    the tank mouse in both editions, a two-button mouse for the DE-9 at its size.
## monitors/ the Amiga 1080 and the 1084S (CommodoreMonitorShell stand-ins): their inputs at
##           the models' anchors (Composite 1, the 1080's DE-9 RGB INPUT, the 1084S's 6-pin
##           DIN LIN. RGB and SCART); the computer's RGB OUT on its RGBAnchor, shared with the
##           A520 (one or the other); each cable's plugs fit only their own sockets, seat
##           keyed and flush, and file the Amiga on the RGB input, its sound on the phonos;
##           the INPUT slide and the set's source follow each other; a mod dresses a
##           shipped cabinet in place and is withdrawn.
##
## Exits 0 when everything passes, 1 otherwise.
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 141
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const RockerChecks := preload("res://Tests/power_rocker_checks.gd")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const EXPANSION_SCENE := preload("res://Scenes/Objects/expansion.tscn")
const A500_SCENE := "res://Scenes/Objects/system_models/amiga500_wedge.tscn"
const SYS := "amiga"
const RK_A := 97
const RK_CAPS := 301
## commodore/amiga500/console's anchors (mm).
const A500_ANCHORS := {"ControlPort1Anchor": Vector3(133.9, 20.4, -156.9), "DiskDriveAnchor": Vector3(22.3, 20.4, -157.07),
	"RGBAnchor": Vector3(-173.8, 20.4, -156.9), "VideoAnchor": Vector3(-208.3, 20.4, -152.6),
	"PowerAnchor": Vector3(-134.7, 21.6, -150.5), "A501Seat": Vector3(12.2, 12.0, 66.3)}
## A few A500 key tops (exports/keymap.json, m).
const A500_PIVOTS := {97: Vector3(-0.167450, 0.041522, 0.089969), 32: Vector3(-0.072533, 0.033656, 0.127923)}


## The RetroSystem stand-in for the A500's own keys: whether it is on, what reaches its core.
class HostStub extends Node3D:
	var is_powered_on := false
	var sent: Array = []
	var model: RetroSystemModel = null

	func _core_key(code: int, down: bool, _character: int = 0) -> void:
		if model != null:
			model.on_core_key(code, down)
		sent.append([code, down])


var _spawned: Array = []


func _ready() -> void:
	suite_tag = "amiga"
	get_tree().create_timer(200.0).timeout.connect(func() -> void:
		print("[amiga] FAIL  timed out")
		get_tree().quit(1))
	_registry()
	await _keys()
	await _system()
	await _units()
	await _trapdoor()
	await _a1000()
	await _brick()
	await _mouse()
	await _monitors()
	await _a1200()
	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


## The vertices (m, the model's frame) of the mesh at `path` under `model`, three a triangle.
func _drawn(model: Node3D, path: String) -> Array:
	var out: Array = []
	var mi := model.get_node_or_null(path) as MeshInstance3D
	if mi == null or mi.mesh == null:
		return out
	var xf := model.global_transform.affine_inverse() * mi.global_transform
	for si in mi.mesh.get_surface_count():
		var arr := mi.mesh.surface_get_arrays(si)
		var v := arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var idx := PackedInt32Array()
		if arr[Mesh.ARRAY_INDEX] != null:
			idx = arr[Mesh.ARRAY_INDEX]
		for i in (idx.size() if not idx.is_empty() else v.size()):
			out.append(xf * v[idx[i] if not idx.is_empty() else i])
	return out


func _ids(rows: Array) -> Array:
	return rows.map(func(r: Dictionary) -> String: return str(r.get("id", "")))


func _card(systemid: String) -> Array:
	return SpawnCatalog.items_for(systemid).map(func(i: Dictionary) -> String: return str(i.get("spawn", "")))


# ── registry/ ─────────────────────────────────────────────────────────────────

func _registry() -> void:
	_eq(_ids(SystemModelRegistry.rows_for(SYS)), ["amiga500_wedge", "amiga1200_wedge", "amiga1000_desktop"],
		"registry/the Amiga's rows: the A500, the A1200 and the A1000, and no tower")
	_eq(str(SystemModelRegistry.resolve("", SYS).get("id", "")), "amiga500_wedge", "registry/the A500 is its default")
	_eq(SystemModelRegistry.current_id("pc_tower", SYS), "amiga500_wedge", "registry/a saved Amiga's tower is now the A500")
	var a500 := PowerProfiles.for_machine("amiga500_wedge", SYS)
	var a1000 := PowerProfiles.for_machine("amiga1000_desktop", SYS)
	_ok(str(a500.get("inlet", "")) == "dc" and str(a500.get("plug", "")) == "amiga500_power_plug"
			and PowerBrickCatalog.for_machine("amiga500_wedge", SYS).has("amiga500_power_supply")
			and str(a1000.get("inlet", "")) == "c14",
		"registry/the A500's supply is its 312503 brick and square DIN; the A1000's a C14", "%s %s" % [a500, a1000])
	_ok(Connectors.LABELS.has("amiga500_power_plug") and Connectors.LABELS.has("amiga_disk_plug")
			and Connectors.LABELS.has("amiga1000_keyboard_plug") and Connectors.controller_port_of(SYS) == "de9_controller",
		"registry/its plugs have names; its CONTROL PORTs are DE-9s")
	_eq(CoreRecommendations.core_for(SYS), "puae", "registry/puae is its core")
	_ok(BiosBoot.boots_with_no_content("puae", SYS) and BiosBoot.boot_rom_paths("puae", SYS).has("kick34005.A500"),
		"registry/and starts to Kickstart's insert-disk screen with nothing in it, given Kickstart 1.3")
	# PUAE's .info marks the A1200's and the CD32's Kickstarts required too; the room's
	# Amiga runs neither, so its power button asks for Kickstart 1.3 alone (it refused an
	# A500 for want of kick40068.A1200, found on the real core 2026-12-15).
	var need := BiosBoot.missing_required("puae", SYS).map(func(r: Dictionary) -> String: return str(r.get("path", "")))
	_ok(need.size() == (0 if BiosBoot.boot_rom_present("puae", SYS) else 1)
			and need.all(func(p: String) -> bool: return p == "kick34005.A500"),
		"registry/the Amiga needs Kickstart 1.3 to start, and not the A1200's or the CD32's ROMs", str(need))
	# capsimg: PUAE dlopens it from its system dir for an .ipf (nearly every Amiga disk a
	# RomM server holds); the .info's firmware12 names it, read per platform (`_native`).
	for core: String in ["puae", "puae2021"]:
		var caps := FirmwareRequirements.for_core(core).filter(func(f: Dictionary) -> bool:
			return str(f.path).get_basename() == "capsimg")
		_ok(caps.size() == 1 and caps[0].optional and caps[0].md5s.is_empty()
				and str(caps[0].path) == FirmwareRequirements.native_library_path("capsimg.dll"),
			"registry/%s lists capsimg, optional, under this platform's own name" % core, str(caps))
	_eq([FirmwareRequirements.native_library_path("capsimg.dll", "Windows"),
			FirmwareRequirements.native_library_path("capsimg.dll", "Android"),
			FirmwareRequirements.native_library_path("capsimg.dll", "macOS"),
			FirmwareRequirements.native_library_path("kick34005.A500", "Android")],
		["capsimg.dll", "capsimg.so", "capsimg.so", "kick34005.A500"],
		"registry/a native library is .dll on Windows and .so elsewhere (libretro-uae's names); a ROM keeps its own")
	var card := _card(SYS)
	var units_ok := true
	for id: String in ["amiga_1010", "amiga_a501", "amiga_a520", "amiga_vga_adapter", "amiga1000_keyboard"]:
		units_ok = units_ok and card.has("expansion:" + id)
	_ok(card.has("amiga500_mouse") and card.has("amiga1000_mouse") and units_ok
			and not card.has("retro_keyboard") and not card.has("retro_mouse"),
		"registry/the card offers both tank mice and the 1010, A501, A520 and A1000 keyboard; no PC keyboard or mouse", str(card))
	# The 312503 fits the A500's MODEL only (the A1000 takes a mains cord), so it was never
	# on the card: a model's own adapter is offered beside the ones that fit the system.
	_ok(card.has(PowerBrickCatalog.PREFIX + "amiga500_power_supply") and card.has("power_cord"),
		"registry/the card offers the A500's 312503 and the A1000's C13 cord", str(card))
	_eq(ForcedCoreOptions.puae_machine("puae", SYS, "a500", [], -1),
		{"puae_model": "A500OG", "puae_bogomem_size": "0", "puae_chipmem_size": "auto", "puae_floppy_multidrive": "disabled",
			"puae_floppy_multidrive_dc": "drive per index"},
		"registry/a bare A500: A500OG, no slow RAM, one drive (the fork's per-drive disk control pinned too)")
	# The 1010's disk reaches a running game only on RetroXR's PUAE build, so CoreSources
	# must hand the player that build (puae2021 stays the buildbot's).
	var src: Dictionary = CoreSources.SOURCES.get("puae", {})
	var assets: Dictionary = src.get("assets", {})
	_ok(src.get("repo") == "RetroXR/libretro-uae" and src.get("known_tag") == "retroxr-puae-libretro-v1"
			and assets.get("Windows") == "puae_libretro.dll.zip" and assets.get("Android") == "puae_libretro_android.so.zip"
			and assets.get("Linux") == "puae_libretro.so.zip" and assets.get("macOS") == "puae_libretro_{arch}.dylib.zip"
			and not CoreSources.SOURCES.has("puae2021"),
		"registry/puae is RetroXR's build (RetroXR/libretro-uae, v1, four platforms); puae2021 the buildbot's", str(src))
	_ok(ForcedCoreOptions.puae_machine("puae", SYS, "a1000", ["amiga_1010"], -1).get("puae_floppy_multidrive_dc") == "drive per index"
			and ForcedCoreOptions.per_drive_disk_control({"puae_floppy_multidrive_dc": null})
			and not ForcedCoreOptions.per_drive_disk_control({"puae_floppy_multidrive": null, "puae_model": null}),
		"registry/drive per index pinned with a 1010 too; the fork is told by its option, the stock core has none")
	_eq(int(ExpansionCatalog.field_of("amiga_1010", "drive_index")), 1, "registry/the 1010 is the drive list's image 1, DF1:")
	var full := ForcedCoreOptions.puae_machine("puae", SYS, "a500", ["amiga_a501", "amiga_1010"], 1)
	_ok(full.get("puae_model") == "A500" and full.get("puae_bogomem_size") == "2"
			and full.get("puae_floppy_multidrive") == "enabled" and full.get("puae_physicalmouse") == "double",
		"registry/A501 in: A500 with 0.5M slow; 1010 cabled: the second drive; a mouse in port 2: read there", str(full))
	_ok(ForcedCoreOptions.puae_machine("puae", SYS, "a1000", [], -1).get("puae_model") == "A500OG"
			and ForcedCoreOptions.puae_machine("vice_x64sc", SYS, "a500", [], -1).is_empty()
			and ForcedCoreOptions.puae_machine("puae", "c64", "a500", [], -1).is_empty(),
		"registry/the A1000 runs as PUAE's bare A500 (it has no A1000); no other core or system is told")
	_ok(ExpansionCatalog.boot_for(SYS, ["amiga_1010"]) == {"roms": ["host", "expansion_media:amiga_1010"], "drive_list": true},
		"registry/the 1010 boots the computer's disk, else its own, and asks for a drive list")


# ── keys/ ─────────────────────────────────────────────────────────────────────

func _depth(model: RetroSystemModelAmiga500, code: int) -> float:
	return (model.cap_of(code).position - model.cap_rest(code)).dot(model.press_dir.normalized())


func _keys() -> void:
	var host := HostStub.new()
	add_child(host)
	var model := (load(A500_SCENE) as PackedScene).instantiate() as RetroSystemModelAmiga500
	host.add_child(model)
	model.attach_to_host(host)
	host.model = model
	await _wait(3)
	var codes := {}
	for b in model.key_buttons():
		codes[int(b.get_meta(&"amiga_key", 0))] = b
	_ok(model.key_buttons().size() == 94 and codes.size() == 94,
		"keys/94 key zones, each its own code", "%d / %d" % [model.key_buttons().size(), codes.size()])
	var off := 0.0
	for code: int in A500_PIVOTS:
		off = maxf(off, model.to_local(model.cap_of(code).get_parent().global_position).distance_to(A500_PIVOTS[code]))
	_ok(off < 0.0001 and model.has_node("Keys/Key_HelpPivot/Key_Help") and codes.has(277),
		"keys/the caps on keymap.json's pivots, the GLB's names; HELP is RETROK_HELP", "%.2f mm off" % (off * 1000.0))
	var a := codes[RK_A] as VRButton
	a.button_pressed.emit()
	await _secs(0.25)
	_ok(host.sent.is_empty() and absf(_depth(model, RK_A)) < 0.0002, "keys/off, A sends nothing and stays up", str(host.sent))
	host.is_powered_on = true
	a.button_pressed.emit()
	var deepest := 0.0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 400:
		await get_tree().process_frame
		deepest = maxf(deepest, _depth(model, RK_A))
	_eq(host.sent, [[RK_A, true], [RK_A, false]], "keys/on, A goes down at the core and comes up after its hold")
	_ok(deepest > 0.003 and deepest < 0.0045, "keys/the A cap went down the plate's normal", "%.2f mm" % (deepest * 1000.0))
	host.sent.clear()
	(codes[RK_CAPS] as VRButton).button_pressed.emit()
	await _secs(0.3)
	_ok(host.sent == [[RK_CAPS, true], [RK_CAPS, false]] and model.is_toggled(RK_CAPS) and _depth(model, RK_CAPS) > 0.003,
		"keys/CAPS LOCK taps the core and its cap stays down", str(host.sent))
	var led := model.find_child("CapsLED", true, false) as MeshInstance3D
	_ok(led != null and (led.material_override as StandardMaterial3D).emission_enabled, "keys/its lamp is lit")
	host.sent.clear()
	(codes[RK_CAPS] as VRButton).button_pressed.emit()
	await _secs(0.3)
	_ok(not model.is_toggled(RK_CAPS) and absf(_depth(model, RK_CAPS)) < 0.0002
			and not (led.material_override as StandardMaterial3D).emission_enabled,
		"keys/the next press lets it up and its lamp out")
	host.queue_free()
	await _wait(2)


# ── system/ ───────────────────────────────────────────────────────────────────

func _disk(rom: String, at := Vector3.ZERO) -> RetroCartridge:
	var cart := CART_SCENE.instantiate() as RetroCartridge
	cart.systemid = SYS
	cart.rom_path = rom
	cart.game_label = "Game"
	cart.position = at if at != Vector3.ZERO else Vector3(_spawned.size() * 0.3, 3, 0)
	cart.freeze = true
	add_child(cart)
	_spawned.append(cart)
	await _wait(10)
	return cart


func _spawn(model_id: String, at := Vector3(0, 1, 0)) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = SYS
	sys.model_id = model_id
	sys.position = at
	sys.freeze = true
	add_child(sys)
	_spawned.append(sys)
	await _wait(30)
	return sys


func _unit(id: String, at: Vector3) -> RetroExpansion:
	var unit := EXPANSION_SCENE.instantiate() as RetroExpansion
	unit.expansion_id = id
	unit.position = at
	# Held where it is put (nothing under it to stand on), within its cord's reach.
	unit.freeze = true
	add_child(unit)
	_spawned.append(unit)
	await _wait(10)
	return unit


func _system() -> void:
	var sys := await _spawn("")
	var model := sys.get_model() as RetroSystemModelAmiga500
	_ok(model != null, "system/an amiga spawned with no model id wears the A500", str(sys.get_model()))
	if model == null:
		await _clear()
		return
	var wrong: Array = []
	for n: String in A500_ANCHORS:
		var m := model.get_node_or_null(n) as Node3D
		if m == null or m.position.distance_to((A500_ANCHORS[n] as Vector3) * 0.001) > 0.0001:
			wrong.append(n)
	_ok(wrong.is_empty(), "system/its markers are the GLB's empties, at their places", str(wrong))
	var zones_ok := true
	for i in 2:
		var zone := sys.get_node("ControllerPort%d" % (i + 1)) as XRToolsSnapZone
		var zb := sys.global_basis.inverse() * zone.global_basis
		zones_ok = zones_ok and zone.enabled and zone.position.z < -0.15 and zb.z.dot(Vector3.FORWARD) > 0.999
	var ports := sys.get("_ports") as SystemPorts
	_ok(zones_ok and model.port_count_is_fixed() and model.get_controller_port_count() == 2,
		"system/two CONTROL PORTs on the back, a plug going in along +Z")
	_ok(ports.libretro_port_for(RetroSystem.RETRO_DEVICE_JOYPAD, 0) == 1 and ports.libretro_port_for(RetroSystem.RETRO_DEVICE_JOYPAD, 1) == 0
			and ports.libretro_port_for(RetroSystem.RETRO_DEVICE_MOUSE, 0) == 0 and ports.libretro_port_for(RetroSystem.RETRO_DEVICE_MOUSE, 1) == 1
			and not ports.claims_port_device(RetroSystem.RETRO_DEVICE_MOUSE),
		"system/a joystick in CONTROL PORT 1 is PUAE's port 1, in 2 its port 0; a mouse is read on its own port, claiming none")
	var adf := await _disk("/roms/amiga/Game.adf")
	_ok(adf.media_kind == MediaForm.KIND_FLOPPY and sys.accepts_media(adf), "system/an .adf is the 3.5 in disk and the drive takes it")
	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	slot.pick_up_object(adf)
	await _wait(20)
	var at := sys.to_local(adf.global_position)
	_ok(sys.get_snapped_cartridge() == adf and at.x > RetroSystemModelAmiga500.BLOCK_END - 0.06
			and model.get_cartridge_insert_direction().dot(-sys.global_basis.x) > 0.999,
		"system/the disk goes into the right end along -X, its end left out to take", str(at))
	var ejected := model.eject_cartridge(slot)
	await _wait(5)
	_ok(ejected == adf and sys.to_local(adf.global_position).x > at.x + 0.02, "system/EJECT pushes it back out of the end",
		str(sys.to_local(adf.global_position)))
	sys.build_lead_sockets()
	var disk_sock := sys.lead_socket("amiga_disk_plug")
	var anchor := model.get_node("DiskDriveAnchor") as Node3D
	_ok(disk_sock != null and disk_sock.global_position.distance_to(anchor.global_position) < 0.0005
			and disk_sock.global_basis.z.dot(-sys.global_basis.z) > 0.999 and sys.lead_socket("amiga1000_keyboard_plug") == null,
		"system/DISK DRIVE on its anchor facing out of the back; no KYBD socket on an A500")
	var inlet: DcPort = null
	for n in sys.find_children("*", "Port", true, false):
		if n is DcPort:
			inlet = n as DcPort
	_ok(inlet != null and inlet.connector == "amiga500_power_plug"
			and sys.to_local(inlet.global_position).distance_to(A500_ANCHORS["PowerAnchor"] * 0.001) < 0.01
			and inlet.global_basis.z.dot(-sys.global_basis.z) > 0.99,
		"system/its DC inlet takes the square 5-pin plug, in POWER facing out of the back",
		str(sys.to_local(inlet.global_position)) if inlet != null else "none")
	# Phono sockets only: the RGB OUT is an RcaPort too (a DB-23, monitors/).
	var phonos: Array = sys.find_children("*", "RcaPort", true, false).filter(func(p: Node) -> bool:
		return not p is MultiAvPort and (p as RcaPort).connector == Connectors.PHONO)
	var video := phonos.filter(func(p: RcaPort) -> bool: return p.channel == RcaPort.Channel.VIDEO)
	_ok(phonos.size() == 3 and video.size() == 1
			and sys.to_local((video[0] as Node3D).global_position).distance_to(A500_ANCHORS["VideoAnchor"] * 0.001) < 0.012,
		"system/VIDEO, AUDIO L and AUDIO R phonos on the back", str(phonos.size()))
	var trap := sys.get_node_or_null(SystemExpansions.unit_socket_name("amiga_trapdoor")) as XRToolsSnapZone
	var rgb := sys.get_node_or_null(SystemExpansions.unit_socket_name("amiga_rgb")) as XRToolsSnapZone
	_ok(trap != null and rgb != null and sys.to_local(trap.global_position).y < 0.03
			and sys.to_local(rgb.global_position).z < -0.15,
		"system/the trapdoor socket under the case and the RGB socket behind it",
		"%s %s" % [trap.name if trap != null else "no trapdoor", rgb.name if rgb != null else "no rgb"])
	await _clear()


# ── units/ ────────────────────────────────────────────────────────────────────

func _units() -> void:
	var sys := await _spawn("")
	sys.build_lead_sockets()
	var drive := await _unit("amiga_1010", Vector3(0.4, 1, -0.4))
	var a501 := await _unit("amiga_a501", Vector3(-0.6, 2, 0))
	var a520 := await _unit("amiga_a520", Vector3(-0.9, 2, 0))
	var bodies_ok := true
	for u: RetroExpansion in [drive, a501, a520]:
		var shell := u.get_node_or_null("Shell") as Node3D
		bodies_ok = bodies_ok and shell != null and shell.has_meta(UnitBody.META_KIND)
	_ok(bodies_ok, "units/the 1010, A501 and A520 wear their built bodies")
	var dshell := drive.get_node("Shell") as Node3D
	_ok(dshell.find_child("DiskAnchor", true, false) != null and dshell.find_child("EjectButton", true, false) != null
			and dshell.find_child("BusyLED", true, false) != null and dshell.find_child("PassThroughAnchor", true, false) != null
			and dshell.find_child("CordExit", true, false) != null,
		"units/the 1010's body: its disk seat, EJECT, BUSY lamp, pass-through and cord exit, the GLB's names")
	var adf := await _disk("/roms/amiga/Df1.adf")
	_ok(bool(drive.call("_accepts_media", adf)), "units/the 1010 takes the 3.5 in disk")
	var lead := drive.get_lead()
	var sock := sys.lead_socket("amiga_disk_plug")
	_ok(lead != null and sock != null and lead.plug.connector == "amiga_disk_plug" and lead.plug.is_in_group(sock.snap_require),
		"units/its cord ends in the DB-23 for DISK DRIVE")
	# The plug wears the 1010's DB-23 model (imported-assets/connectors/amiga_disk_plug, UnitLead.PLUG_GLBS):
	# its pin shell ahead of the origin, the hood behind; the built block hidden under it, its
	# collider still ConnectorShapes' box round the hood, the cord out of the model's CordExit.
	if lead != null:
		var built := ConnectorShapes.plug_mesh("amiga_disk_plug")
		var tip := lead.plug.get_node("PlugTip") as MeshInstance3D
		var shell := lead.plug.get_node_or_null("Shell") as Node3D
		var box := (lead.plug.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
		var aabb := ApplianceModel.node_bounds(shell, lead.plug) if shell != null else AABB()
		var mark := shell.find_child(PlugExit.MARKER, true, false) as Node3D if shell != null else null
		_ok(shell != null and shell.visible and not tip.visible and mark != null and aabb.end.z > 0.005
				and aabb.position.z < -0.045 and aabb.size.x > 0.05 and box.size.is_equal_approx(built["size"])
				and lead.plug.cable_anchor.is_equal_approx(shell.transform * mark.position)
				and absf(lead.plug.cable_anchor.z - aabb.position.z) < 0.008,
			"units/the DB-23 plug wears its model: pin shell ahead, the hood behind, collider and cord fitted to it",
			"%s %s %s" % [aabb, box.size, lead.plug.cable_anchor])
	if lead != null and sock != null:
		lead.park_plug()
		await _wait(3)
		sock.pick_up_object(lead.plug)
		await _wait(5)
	_ok(drive.get_host() == sys and sys.expansion_ids().has("amiga_1010")
			and str(sys.all_forced_options("puae").get("puae_floppy_multidrive", "")) == "enabled",
		"units/plugged in, it is the computer's and PUAE's second drive is on", str(sys.expansion_ids()))
	var list := ExpansionLaunch.write_drive_list(["/roms/amiga/Game.adf", "/roms/amiga/Df1.adf"] as Array[String])
	var text := FileAccess.get_file_as_string(list) if not list.is_empty() else ""
	_ok(list.get_file() == "Game (MD).m3u" and text.split("\n", false).size() == 2 and text.contains("Df1.adf"),
		"units/both disks go to PUAE as a drive list named (MD): DF0 the computer's, DF1 the 1010's", list)
	_ok(ExpansionLaunch.write_drive_list(["/roms/amiga/Game.m3u", "/roms/amiga/Df1.adf"] as Array[String]).is_empty(),
		"units/a disk that is a list itself is not nested in one")
	# A disk changed live in the A500's own drive while the core runs from that list: PUAE's
	# replace call empties every drive and crashed the process (amiga_core_probe --leg=swap,
	# 2026-12-15), so the same disk back only shuts the drive and any other waits for the
	# next power-on.
	_ok(ExpansionLaunch.drive_list_swap(list, "/roms/amiga/Game.adf") == "close"
			and ExpansionLaunch.drive_list_swap(list, "/roms/amiga/Other.adf") == "wait"
			and ExpansionLaunch.drive_list_swap("", "/roms/amiga/Other.adf") == "",
		"units/on a drive list the same disk back shuts DF0 and another waits for the next power-on")
	var tray := sys.get("_disc_tray") as SystemTray
	var launch := sys.expansion_launch()
	var was_list := launch.drive_list
	sys.is_powered_on = true
	tray.has_disk_control = true
	tray.disc_ejected = true
	launch.drive_list = list
	sys.rom_path = ProjectSettings.globalize_path("/roms/amiga/Other.adf")
	var calls: Array = []
	tray.disk_call_sink = func(method: String, args: Array) -> void: calls.append([method] + args)
	tray.hot_swap_in()
	_ok(tray.disc_ejected and not calls.any(func(c: Array) -> bool: return c[0] == "ReplaceDiskImage"),
		"units/stock PUAE: a live swap on a drive list never reaches the core's replace call (DF0 left empty)", str(calls))
	# RetroXR's PUAE build (its option among the running core's definitions) replaces DF0:
	# alone, so the guard is lifted there: the swap is live.
	var defs_was: Dictionary = sys.get("_options_definitions")
	sys.set("_options_definitions", {"puae_floppy_multidrive_dc": null})
	calls.clear()
	_ok(sys.core_swaps_per_drive(), "units/the running core declaring puae_floppy_multidrive_dc is the per-drive fork")
	tray.hot_swap_in()
	_eq(calls, [["ReplaceDiskImage", 0, sys.rom_path], ["SetDiskEjectState", false], ["RequestDiskInfo"]],
		"units/the fork: a different disk in DF0: over a cabled 1010 goes in live, image 0 alone")
	# A disk changed in the 1010 itself: on the fork the replace call ALONE on image 1 (never
	# the tray calls, which act on DF0:, nor AttachUnitImage, which appends DF2:), "" to empty.
	calls.clear()
	launch.own_disk_first = true
	var df1b := ProjectSettings.globalize_path("/roms/amiga/Df1b.adf")
	sys.call("_swap_drive_unit_live", drive, df1b)
	sys.call("_swap_drive_unit_live", drive, "")
	_eq(calls, [["ReplaceDiskImage", 1, df1b], ["RequestDiskInfo"], ["ReplaceDiskImage", 1, ""], ["RequestDiskInfo"]],
		"units/the fork: a disk into the 1010 is ReplaceDiskImage(1, path), one out ReplaceDiskImage(1, \"\")")
	calls.clear()
	launch.own_disk_first = false
	sys.call("_swap_drive_unit_live", drive, df1b)
	launch.own_disk_first = true
	sys.set("_options_definitions", {"puae_floppy_multidrive": null})
	sys.call("_swap_drive_unit_live", drive, df1b)
	_eq(calls, [], "units/the 1010's disk waits for the next power-on on the stock core, or when its own disk booted as DF0:")
	sys.set("_options_definitions", defs_was)
	tray.disk_call_sink = Callable()
	sys.is_powered_on = false
	tray.has_disk_control = false
	tray.disc_ejected = false
	launch.drive_list = was_list
	launch.own_disk_first = false
	sys.rom_path = ""
	if not list.is_empty():
		DirAccess.remove_absolute(list)
	# The A501 in the trapdoor: an A500 with its 512K, at the next power-on.
	var trap := sys.get_node_or_null(SystemExpansions.unit_socket_name("amiga_trapdoor")) as XRToolsSnapZone
	var rgb := sys.get_node_or_null(SystemExpansions.unit_socket_name("amiga_rgb")) as XRToolsSnapZone
	_eq(str(sys.all_forced_options("puae").get("puae_model", "")), "A500OG", "units/no A501: the bare A500")
	if trap != null:
		for c in sys.find_children("*", "PortCover", true, false):
			(c as Node).queue_free()
		await _wait(3)
		a501.freeze = false
		trap.pick_up_object(a501)
		await _wait(10)
	_ok(a501.get_host() == sys and str(sys.all_forced_options("puae").get("puae_model", "")) == "A500"
			and str(sys.all_forced_options("puae").get("puae_bogomem_size", "")) == "2",
		"units/the A501 seated in the trapdoor: an A500 with 0.5M slow RAM", str(sys.expansion_ids()))
	var lid := a501.global_basis.y.dot(sys.global_basis.y)
	_ok(lid < -0.99 and sys.to_local(a501.global_position).y < 0.03, "units/lid down, under the case", "%.2f" % lid)
	if rgb != null:
		a520.freeze = false
		rgb.pick_up_object(a520)
		await _wait(10)
	var vout := a520.get_node_or_null("VideoOut") as RcaPort
	var a520_rgb := (a520.get_node("Shell") as Node3D).find_child("RGBAnchor", true, false) as Node3D
	_ok(a520.get_host() == sys and a520_rgb != null
			and a520_rgb.global_position.distance_to((sys.get_model().get_node("RGBAnchor") as Node3D).global_position) < 0.001,
		"units/the A520 goes onto the RGB port, its DB-23 on the computer's",
		str(a520_rgb.global_position - (sys.get_model().get_node("RGBAnchor") as Node3D).global_position) if a520_rgb != null else "")
	var own: RcaPort = null
	for p in sys.find_children("*", "RcaPort", true, false):
		if (p as RcaPort).channel == RcaPort.Channel.VIDEO and (p as RcaPort).get_device() == sys:
			own = p as RcaPort
	_ok(vout != null and vout.get_device() == sys and vout.global_basis.z.dot(sys.global_basis.x) > 0.99
			and own != null and not ExpansionDockAv.superseded(own),
		"units/its VIDEO OUT on its side is the computer's picture; the A500's own VIDEO still is")
	await _clear()


# ── a1000/ ────────────────────────────────────────────────────────────────────

func _a1000() -> void:
	var sys := await _spawn("amiga1000_desktop")
	var model := sys.get_model() as RetroSystemModelAmiga1000
	_ok(model != null and sys.model_id == "amiga1000_desktop", "a1000/spawned by id, it wears the A1000", str(sys.get_model()))
	if model == null:
		await _clear()
		return
	var c14: PowerPort = null
	for n in sys.find_children("*", "PowerPort", true, false):
		c14 = n as PowerPort
	_ok(c14 != null and c14.connector == "iec_c13_plug" and sys.to_local(c14.global_position).z < -0.1,
		"a1000/its mains inlet is a C14 in the supply's step at the back")
	# POWER is the ON/OFF rocker, a switch that stays where it is thrown (2026-12-17: it was the
	# generic push button, sinking 2 mm and springing back). Thrown ON, the I half (toward the
	# front, +Z) is in (+X, into the left side) and the O half out; a flipped axle fails this.
	var rocker := model.power_rocker()
	var off_tilt := RockerChecks.lean(model, rocker, Vector3.LEFT, Vector3.BACK)
	_ok(rocker != null and rocker.is_in_group(RetroSystemModel.POWER_SWITCH_GROUP)
			and not rocker.is_on() and absf(off_tilt + 0.0012) < 0.0004,
		"a1000/POWER is a rocker on the model's cap, OFF: the O half in", "lean %.2f mm" % (off_tilt * 1000.0))
	if rocker != null:
		model.on_power_on()
		var on_tilt := RockerChecks.lean(model, rocker, Vector3.LEFT, Vector3.BACK)
		_ok(rocker.is_on() and absf(on_tilt - 0.0012) < 0.0004,
			"a1000/the machine on, the rocker stands at ON: the I half in", "lean %.2f mm" % (on_tilt * 1000.0))
		var saved := ScenePersistence.new()._serialize_articulated_controls(sys)
		var kept := saved.filter(func(r: Dictionary) -> bool: return str(r.get("path", "")).contains("PowerRocker"))
		_ok(kept.is_empty(), "a1000/the rocker's position is not saved (a restored machine is off)", str(kept))
		model.on_power_off()
		_ok(not rocker.is_on(), "a1000/the machine off, the rocker back at OFF")
		# A fingertip pushing the I half in throws it ON (the first build's frame had the face
		# along +Z, and RockerSwitch, which reads the +Y half as ON, refused the push).
		rocker.toggled.disconnect(model._on_power_rocker_toggled)
		_ok(RockerChecks.poke_on_half(model, rocker, Vector3.LEFT, Vector3.BACK),
			"a1000/a fingertip pushing the I half in throws the rocker ON")
		rocker.set_on(false, false)
		rocker.toggled.connect(model._on_power_rocker_toggled)
	# DRIVE: PUAE's LED 3 (DF0:'s motor) lights it, a stale one after power-off does not.
	var drive := model.get_node_or_null("DriveLed") as MeshInstance3D
	var glow := func() -> float:
		var m := drive.get_surface_override_material(0) as StandardMaterial3D
		return m.emission_energy_multiplier if m != null and m.emission_enabled else -1.0
	if drive != null:
		sys._on_core_led(RetroSystemModel.PUAE_LED_DF0, true)
		var stale: float = glow.call()
		model.on_core_led(RetroSystemModel.PUAE_LED_DF0, true)
		var lit: float = glow.call()
		model.on_core_led(RetroSystemModel.PUAE_LED_DF0 + 1, false)
		var other: float = glow.call()
		model.on_power_off()
		_ok(stale == 0.0 and lit > 0.0 and other == lit and glow.call() == 0.0,
			"a1000/the DRIVE lamp lights on DF0:'s LED, not another's, and goes dark at power-off",
			"stale %.2f lit %.2f other %.2f" % [stale, lit, other])
	else:
		_ok(false, "a1000/the DRIVE lamp lights on DF0:'s LED, not another's, and goes dark at power-off", "no DriveLed")
	# The feet as drawn (2026-12-16: the front two hung in the air, the rails ending 132 behind
	# the front): every rubber vertex in a foot's box, every foot under a rail's end, up in it.
	var rubber := _drawn(model, "Case/Case_%s" % RetroSystemModelAmiga1000.FOOT_RUBBER.to_html())
	var feet := model.foot_boxes()
	var rails := model.rail_boxes()
	var in_feet := rubber.size() > 0
	var hit := {}
	for v: Vector3 in rubber:
		var found := -1
		for i in feet.size():
			if feet[i].grow(0.00001).has_point(v):
				found = i
		in_feet = in_feet and found >= 0
		hit[found] = true
	var under_rails := feet.size() == 4
	for f: AABB in feet:
		var held := false
		for r: AABB in rails:
			held = held or (f.end.y > r.position.y and f.end.y < r.position.y + 0.0005 and r.position.x <= f.position.x
				and r.end.x >= f.end.x and r.position.z <= f.position.z and r.end.z >= f.end.z)
		under_rails = under_rails and held
	_ok(in_feet and hit.size() == 4 and under_rails, "a1000/four rubber feet, each under a rail's end and up in it",
		"%d vertices, %d feet drawn" % [rubber.size(), hit.size()])
	# The C14 drawn in the step (ConnectorShapes.iec_inlet): the step's face open round it, the
	# earth blade over the middle, the line pair under it (its chamfers up, as the model's).
	var at := RetroSystemModelAmiga1000.POWER
	var shell := _drawn(model, "Case/Case_%s" % RetroSystemModelAmiga1000.A1000_CASE.to_html())
	var covered := false
	for t in range(0, shell.size() - 2, 3):
		var tri := [shell[t], shell[t + 1], shell[t + 2]]
		if tri.all(func(v: Vector3) -> bool: return absf(v.z * 1000.0 - at.z) < 0.01):
			covered = covered or Geometry2D.point_is_inside_triangle(Vector2(at.x, at.y) * 0.001,
				Vector2(tri[0].x, tri[0].y), Vector2(tri[1].x, tri[1].y), Vector2(tri[2].x, tri[2].y))
	var blades: Array = _drawn(model, "Details/Details_%s" % RetroSystemModelAmiga1000.PORT_METAL.to_html()).filter(func(v: Vector3) -> bool:
		var mm := v * 1000.0 - at
		return absf(mm.x) < 13.0 and absf(mm.y) < 9.0 and mm.z > 0.0 and mm.z < 13.0)
	var earth: Array = blades.filter(func(v: Vector3) -> bool: return absf(v.x * 1000.0 - at.x) < 1.5)
	var pair: Array = blades.filter(func(v: Vector3) -> bool: return absf(absf(v.x * 1000.0 - at.x) - 7.0) < 1.5)
	_ok(not covered and not earth.is_empty() and not pair.is_empty()
			and earth.all(func(v: Vector3) -> bool: return v.y * 1000.0 >= at.y - 0.01)
			and pair.all(func(v: Vector3) -> bool: return v.y * 1000.0 <= at.y + 0.01),
		"a1000/the C14 drawn in the supply's step: open in its face, the earth over the line pair",
		"covered %s, %d earth, %d pair" % [covered, earth.size(), pair.size()])
	sys.build_lead_sockets()
	var kbd := sys.lead_socket("amiga1000_keyboard_plug")
	var disk := sys.lead_socket("amiga_disk_plug")
	_ok(kbd != null and disk != null
			and kbd.global_position.distance_to((model.get_node("KeyboardAnchor") as Node3D).global_position) < 0.0005
			and kbd.global_basis.z.dot(-sys.global_basis.z) > 0.999 and sys.to_local(disk.global_position).z < -0.16,
		"a1000/KYBD and DISK DRIVE on the back, facing out of it")
	# The shell draws both sockets: the lead socket's own stand-in mouth (a black box) must not
	# stand in front of them (it did, over the mod's KYBD and DISK DRIVE).
	_ok(kbd != null and disk != null and not (kbd.get_node("Mouth") as Node3D).visible
			and not (disk.get_node("Mouth") as Node3D).visible,
		"a1000/no stand-in mouth in front of the sockets the shell draws")
	var adf := await _disk("/roms/amiga/Game.adf")
	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	slot.pick_up_object(adf)
	await _wait(20)
	_ok(sys.get_snapped_cartridge() == adf and sys.to_local(adf.global_position).z > 0.1
			and model.get_cartridge_insert_direction().dot(-sys.global_basis.z) > 0.999,
		"a1000/the disk goes into the front along -Z", str(sys.to_local(adf.global_position)))
	_ok(str(sys.all_forced_options("puae").get("puae_model", "")) == "A500OG", "a1000/PUAE runs it as the bare A500")
	# The keyboard on its lead.
	var kb := await _unit("amiga1000_keyboard", Vector3(0, 1, 0.5))
	var keys := kb.get_node_or_null(UnitKeyboard.NODE_NAME) as UnitKeyboard
	var codes := {}
	if keys != null:
		for b in keys.key_buttons():
			codes[int(b.get_meta(UnitKeyboard.KEY_META))] = b
	_ok(keys != null and keys.key_buttons().size() == 89 and codes.size() == 89,
		"a1000/its keyboard: 89 keys, each its own code", str(keys.key_buttons().size()) if keys != null else "none")
	if keys == null:
		await _clear()
		return
	var missed := await _unaimed(keys.key_buttons())
	_ok(missed.is_empty(), "a1000/every key of it is taken by the desktop pointer aimed at its cap, from low to high", str(missed).left(300))
	var sent: Array = []
	sys.core_key_sink = func(code: int, down: bool) -> void: sent.append([code, down])
	var a := codes[RK_A] as VRButton
	a.button_pressed.emit()
	await _secs(0.3)
	_ok(sent.is_empty(), "a1000/unplugged, a key sends nothing", str(sent))
	var lead := kb.get_lead()
	lead.park_plug()
	await _wait(3)
	kbd.pick_up_object(lead.plug)
	await _wait(5)
	_ok(kb.get_host() == sys, "a1000/its plug in KYBD joins it to the computer")
	a.button_pressed.emit()
	await _secs(0.3)
	_ok(sent.is_empty(), "a1000/the computer off, a key sends nothing", str(sent))
	sys.is_powered_on = true
	a.button_pressed.emit()
	var deepest := 0.0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 400:
		await get_tree().process_frame
		deepest = maxf(deepest, keys.cap_rest(RK_A).y - keys.cap_of(RK_A).position.y)
	_ok(sent == [[RK_A, true], [RK_A, false]] and deepest > 0.003,
		"a1000/on, A goes down at the core and comes up; its cap went down", "%s %.2f mm" % [sent, deepest * 1000.0])
	sent.clear()
	(codes[RK_CAPS] as VRButton).button_pressed.emit()
	await _secs(0.3)
	_ok(sent == [[RK_CAPS, true], [RK_CAPS, false]] and keys.is_toggled(RK_CAPS)
			and keys.cap_rest(RK_CAPS).y - keys.cap_of(RK_CAPS).position.y > 0.003,
		"a1000/CAPS LOCK taps the core and stays down", str(sent))
	sys.is_powered_on = false
	await _wait(3)
	_ok(not keys.is_toggled(RK_CAPS), "a1000/off, CAPS LOCK comes back up")
	sys.core_key_sink = Callable()
	await _clear()


# ── brick/ ────────────────────────────────────────────────────────────────────

func _brick() -> void:
	var brick := (load("res://Scenes/Objects/power/power_brick.tscn") as PackedScene).instantiate() as PowerBrick
	brick.brick_id = "amiga500_power_supply"
	brick.variant = "usa"
	add_child(brick)
	_spawned.append(brick)
	await _wait(5)
	var body := brick.get_node("Body/Box") as MeshInstance3D
	var box := body.get_aabb() if body != null else AABB()
	_ok(body != null and body.mesh.get_surface_count() >= 4 and absf(box.size.x - 0.105) < 0.003 and absf(box.size.y - 0.0804) < 0.003,
		"brick/the 312503 is drawn as itself, 105 x 80.4", str(box.size))
	# The 312503's plug model (PowerBrickCatalog plug_model: commodore/amiga500/psu `plug`'s clean chain).
	var model := brick.dc_plug.get_node_or_null("Model") as Node3D
	var pb := ApplianceModel.node_bounds(model, brick.dc_plug) if model != null else AABB()
	_ok(brick.dc_plug.connector == "amiga500_power_plug" and model != null and model.visible
			and not (brick.dc_plug.get_node("PlugTip") as Node3D).visible and absf(pb.size.x - 0.0165) < 0.0005,
		"brick/its plug is the square DIN's model, the 16.5 mm hood", str(pb))
	var sys := await _spawn("")
	var inlet: DcPort = null
	for n in sys.find_children("*", "Port", true, false):
		if n is DcPort:
			inlet = n as DcPort
	if inlet != null:
		brick.dc_plug.freeze = false
		inlet.pick_up_object(brick.dc_plug)
		await _wait(20)
		_ok(inlet.picked_up_object == brick.dc_plug, "brick/the plug seats in POWER")
	else:
		_ok(false, "brick/the plug seats in POWER", "no inlet")
	_ok(not brick.dc_plug.is_in_group("c128_power_plug") and brick.dc_plug.is_in_group("amiga500_power_plug"),
		"brick/the C128's plug is another connector, so neither supply goes in the other machine")
	await _clear()


# ── mouse/ ────────────────────────────────────────────────────────────────────

func _mouse() -> void:
	for edition: String in ["amiga500", "amiga1000"]:
		var mouse := (load("res://Scenes/Objects/peripherals/%s_mouse.tscn" % edition) as PackedScene).instantiate()
		mouse.set("freeze", true)
		add_child(mouse)
		_spawned.append(mouse)
		await _wait(5)
		var col := mouse.get_node_or_null("CollisionShape3D") as CollisionShape3D
		_ok(mouse is AmigaMouse and mouse is RetroMouse and Connectors.of(mouse) == "de9_controller" and col != null
				and ((col.shape as BoxShape3D).size - Vector3(0.0686, 0.0346, 0.1194)).length() < 0.001
				and mouse.find_child("LeftButton", true, false) != null and mouse.find_child("RightButton", true, false) != null,
			"mouse/the %s tank mouse: a two-button DE-9 mouse at its size" % edition)
		if edition == "amiga1000":
			var plug := mouse.get("_cable_plug") as ControllerPlug
			var rope := mouse.get("_cable_rope") as VerletRope
			_ok(plug != null and rope != null and rope.end_exit_axis.is_equal_approx(plug.cable_exit_axis)
					and rope.end_exit_axis.y < -0.8 and absf(rope.end_exit_axis.z) < 0.1,
				"mouse/the A1000's cord leaves its right-angle plug out of the neck, down, not out of the block's back",
				str(rope.end_exit_axis) if rope != null else "no rope")
	await _clear()


# ── monitors/ ─────────────────────────────────────────────────────────────────

const TV_SCENE := preload("res://Scenes/Objects/tv.tscn")
const CABLE_1084 := preload("res://Scenes/Objects/cables/amiga_1084_cable.tscn")
const CABLE_1080 := preload("res://Scenes/Objects/cables/amiga_1080_cable.tscn")
const STEREO_RCA := preload("res://Scenes/Objects/cables/stereo_rca_cable.tscn")


func _monitor(shell: String, at: Vector3) -> RetroTV:
	var tv := TV_SCENE.instantiate() as RetroTV
	tv.tv_model = shell
	tv.freeze = true
	tv.position = at
	add_child(tv)
	tv.add_to_group("spawned")
	_spawned.append(tv)
	await _wait(30)
	return tv


func _lead(scene: PackedScene, at: Vector3) -> Node3D:
	var lead := scene.instantiate() as Node3D
	lead.position = at
	add_child(lead)
	_spawned.append(lead)
	await _wait(10)
	return lead


## Which of a set's inputs a machine is filed on, -1 for none.
func _filed(tv: RetroTV, dev: Node3D) -> int:
	for i in (tv.panel()._connected_systems as Array).size():
		if tv.panel()._connected_systems[i] == dev:
			return i
	return -1


## A plug seated in `zone`: flush (its origin on the zone's) and keyed (its +Y along the
## zone's, its +Z against it).
func _seated_true(plug: Node3D, zone: Node3D) -> bool:
	var a := plug.global_transform
	var b := zone.global_transform
	return a.origin.distance_to(b.origin) < 0.0005 and a.basis.y.normalized().dot(b.basis.y.normalized()) > 0.999 \
		and a.basis.z.normalized().dot(b.basis.z.normalized()) < -0.999


## The mouth of a model's anchor, in the world.
func _anchor_at(tv: RetroTV, anchor_name: String) -> Vector3:
	var n := tv.shell().find_child(anchor_name, true, false) as Node3D
	return n.global_position if n != null else Vector3.INF


func _monitors() -> void:
	# The connectors and the inputs, as data.
	_ok(Connectors.LABELS.has("amiga_rgb_plug") and Connectors.LABELS.has("cbm1080_rgb_plug")
			and Connectors.LABELS.has("cbm1084_rgb_plug") and not Connectors.is_room("amiga_rgb_plug"),
		"monitors/the three RGB connectors have names and are no room's")
	_ok(TvInputKinds.id_for("rgb_de9", 1) == 15 and TvInputKinds.id_for("rgb_din6", 1) == 16
			and int(RetroTV.Source.RGB_DE9) == 15 and int(RetroTV.Source.RGB_DIN) == 16
			and RetroTV.SOURCE_NAMES.size() >= 17 and TvInputKinds.signal_of(16) == TvSignal.Kind.RGB
			and TvInputKinds.kind_of(15) == "rgb_de9",
		"monitors/the 1080's DE-9 is input 15, the 1084's DIN 16, appended, both RGB")
	_ok(not RetroTV.shell_scene_path("cbm_1080").is_empty() and not RetroTV.shell_scene_path("cbm_1084s").is_empty(),
		"monitors/both monitors are shipped cabinets")
	var card := _card(SYS)
	_ok(card.has("tv:cbm_1084s") and card.has("tv:cbm_1080") and card.has("amiga_1084_cable")
			and card.has("amiga_1080_cable") and card.has("stereo_rca_cable") and _card("commodore_c128").has("tv:cbm_1084s"),
		"monitors/the Amiga card offers both monitors, both cables and the stereo phono lead; the 128's the 1084S", str(card))

	# The computer's RGB OUT, on its RGBAnchor, the A520's connector.
	var sys := await _spawn("", Vector3(0, 1, 0))
	var out := sys.get_node_or_null("AmigaRgbOut") as AmigaRgbPort
	var rgb_anchor := sys.get_model().get_node_or_null("RGBAnchor") as Node3D
	_ok(out != null and rgb_anchor != null and out.direction == RcaPort.Direction.OUT
			and out.channel == RcaPort.Channel.VIDEO and out.get_device() == sys
			and out.global_position.distance_to(rgb_anchor.global_position) < 0.0005
			and out.global_basis.z.dot(-sys.global_basis.z) > 0.999 and out.global_basis.y.dot(sys.global_basis.y) > 0.999,
		"monitors/the A500's RGB OUT is on its RGBAnchor, out of the back, its wide side up",
		str(out.global_position - rgb_anchor.global_position) if out != null and rgb_anchor != null else "")

	# The 1084S: Composite 1, LIN. RGB, SCART and LUMA/CHROMA (CVBS at LCA), at the model's anchors.
	var tv := await _monitor("cbm_1084s", Vector3(0.8, 1, 0))
	_eq(tv.available_sources(), [0, 10, 16, 17], "monitors/the 1084S has Composite 1, SCART, LIN. RGB and LUMA/CHROMA")
	var din := tv.get_node_or_null("RgbDinIn") as Cbm1084RgbPort
	var cvbs := tv.get_node_or_null("CompositePort") as RcaPort
	_ok(din != null and din.global_position.distance_to(_anchor_at(tv, "AnalogRGBAnchor")) < 0.0005
			and din.global_basis.z.dot(-tv.global_basis.z) > 0.999
			and cvbs != null and cvbs.global_position.distance_to(_anchor_at(tv, "CvbsAnchor") - tv.global_basis.z * 0.007) < 0.0005
			and (tv.get_node("ScartIn") as Node3D).global_position.distance_to(_anchor_at(tv, "ScartAnchor")) < 0.0005,
		"monitors/its DIN, CVBS and SCART stand on AnalogRGBAnchor, CvbsAnchor (7 mm proud) and ScartAnchor")
	var shell := tv.shell() as Cbm1084sShell
	_ok(shell != null and shell.is_stand_in() and shell.power_button != null and shell.door_hinge != null
			and shell.knobs.size() == 6 and shell.sliders.has("SignalSwitch") and shell.sliders.has("LcaSwitch")
			and tv.get_node_or_null("PhonesOut") != null
			and tv.speaker_l_marker().position.distance_to(tv.speaker_r_marker().position) > 0.3,
		"monitors/the stand-in has POWER, the door, six knobs, two slides, PHONES and a speaker each side")

	# CABLE 1084: the DB-23 in the Amiga's RGB, the DIN in LIN. RGB.
	var lead := await _lead(CABLE_1084, Vector3(0.4, 1.4, -0.4))
	var plug_a := lead.get_node("PlugA0") as RcaPlug
	var plug_b := lead.get_node("PlugB0") as RcaPlug
	var disk := sys.get_node_or_null(UnitLeadPort.node_name_for("amiga_disk_plug")) as XRToolsSnapZone
	_ok(plug_a.is_in_group(out.snap_require) and not plug_b.is_in_group(out.snap_require)
			and plug_b.is_in_group(din.snap_require) and not plug_a.is_in_group(din.snap_require)
			and not plug_b.is_in_group((tv.get_node("CompositePort") as RcaPort).snap_require)
			and (disk == null or not plug_a.is_in_group(disk.snap_require)),
		"monitors/its DB-23 fits only the RGB port (not DISK DRIVE), its DIN only LIN. RGB")
	out.pick_up_object(plug_a)
	din.pick_up_object(plug_b)
	await _wait(30)
	_ok(_seated_true(plug_a, out) and _seated_true(plug_b, din),
		"monitors/both ends seat flush and keyed (+Y along the socket's, +Z into it)")
	_eq(_filed(tv, sys), RetroTV.Source.RGB_DIN, "monitors/the Amiga is filed on LIN. RGB")
	var feed: AvSource.Feed = AvSource.resolve(sys, true)
	_ok(feed.primary_sink() == tv and sys.sends_video_to(tv), "monitors/and its picture reaches the 1084S")
	# Its sound on a stereo phono lead from AUDIO L / R to the monitor's.
	var audio := await _lead(STEREO_RCA, Vector3(-0.4, 1.4, -0.4))
	var outs := {}
	for p: Node in sys.find_children("*", "RcaPort", true, false):
		var port := p as RcaPort
		if port.get_device() == sys and port.direction == RcaPort.Direction.OUT:
			outs[port.channel] = port
	if outs.has(RcaPort.Channel.AUDIO_L) and outs.has(RcaPort.Channel.AUDIO_R):
		(outs[RcaPort.Channel.AUDIO_L] as RcaPort).pick_up_object(audio.get_node("PlugA0"))
		(tv.get_node("AudioLIn") as RcaPort).pick_up_object(audio.get_node("PlugB0"))
		(outs[RcaPort.Channel.AUDIO_R] as RcaPort).pick_up_object(audio.get_node("PlugA1"))
		(tv.get_node("AudioRIn") as RcaPort).pick_up_object(audio.get_node("PlugB1"))
		await _wait(30)
	feed = AvSource.resolve(sys, true)
	_ok(feed.audio_sink == tv and _filed(tv, sys) == RetroTV.Source.RGB_DIN,
		"monitors/its sound reaches the 1084S on AUDIO L / R; still filed on LIN. RGB", sys.cord_summary() if sys.has_method("cord_summary") else "")
	# The CVBS / RGB slide and the set's source follow each other.
	_ok(tv.current_source == RetroTV.Source.RGB_DIN and (shell.sliders["SignalSwitch"] as VRSlider).value > 0.99,
		"monitors/a new 1084S is on LIN. RGB, its slide at RGB", "source %d" % tv.current_source)
	shell.set_door_open(true)
	var slide := shell.sliders["SignalSwitch"] as VRSlider
	slide.set_value(1.0)
	await _wait(2)
	var on_rgb := tv.current_source
	slide.set_value(0.0)
	await _wait(2)
	var on_cvbs := tv.current_source
	tv.set_source(RetroTV.Source.RGB_DIN)
	await _secs(0.4)
	_ok(on_rgb == RetroTV.Source.RGB_DIN and on_cvbs == RetroTV.Source.COMPOSITE_1 and slide.value > 0.99,
		"monitors/RGB on the slide shows LIN. RGB, CVBS Composite 1; the set's SOURCE moves the slide", "%d %d %.2f" % [on_rgb, on_cvbs, slide.value])

	# The A520 and the cable share the RGB port.
	var unit_socket := sys.get_node_or_null(SystemExpansions.unit_socket_name("amiga_rgb")) as XRToolsSnapZone
	_ok(unit_socket != null and not unit_socket.enabled and out.enabled,
		"monitors/with the cable in RGB the A520's socket is off")
	out.drop_object()
	await _wait(5)
	var free_both := unit_socket != null and unit_socket.enabled and out.enabled
	var a520 := await _unit("amiga_a520", Vector3(-0.9, 2, 0))
	if unit_socket != null:
		unit_socket.pick_up_object(a520)
		await _wait(10)
	_ok(free_both and unit_socket != null and unit_socket.enabled and not out.enabled,
		"monitors/pulled, both take again; with the A520 on RGB the cable's socket is off")
	await _clear()

	# The 1080: Composite 1 (VIDEO and AUDIO, the group's R tucked) and the DE-9 RGB INPUT.
	var a1000 := await _spawn("amiga1000_desktop", Vector3(0, 1, 0))
	var tv80 := await _monitor("cbm_1080", Vector3(0.8, 1, 0))
	_eq(tv80.available_sources(), [0, 15, 17], "monitors/the 1080 has Composite 1, RGB INPUT and LUMA/CHROMA")
	var de9 := tv80.get_node_or_null("RgbDe9In") as Cbm1080RgbPort
	var r := tv80.get_node_or_null("AudioRIn") as RcaPort
	_ok(de9 != null and de9.global_position.distance_to(_anchor_at(tv80, "RGBIAnchor")) < 0.0005
			and r != null and not r.enabled and not r.visible
			and tv80.get_node_or_null(ApplianceMains.INLET_NAME) is PowerPort,
		"monitors/its DE-9 on RGBIAnchor, AUDIO's R jack tucked away, a C14 inlet for a kettle lead")
	var out80 := a1000.get_node_or_null("AmigaRgbOut") as AmigaRgbPort
	var lead80 := await _lead(CABLE_1080, Vector3(0.4, 1.4, -0.4))
	_ok(out80 != null and (lead80.get_node("PlugB0") as RcaPlug).is_in_group(de9.snap_require)
			and not (lead80.get_node("PlugB0") as RcaPlug).is_in_group(din.snap_require if is_instance_valid(din) else "cbm1084_rgb_plug"),
		"monitors/the A1000 has the RGB OUT too; the 1080 cable's DE-9 fits RGB INPUT, not a 1084's DIN")
	if out80 != null:
		out80.pick_up_object(lead80.get_node("PlugA0"))
		de9.pick_up_object(lead80.get_node("PlugB0"))
		await _wait(30)
	var shell80 := tv80.shell() as Cbm1080Shell
	_ok(tv80.current_source == RetroTV.Source.RGB_DE9 and (shell80.sliders["VideoMode"] as VRSlider).value > 0.99,
		"monitors/a new 1080 is on its RGB INPUT, VIDEO MODE at RGB", "source %d" % tv80.current_source)
	shell80.set_door_open(true)
	(shell80.sliders["VideoMode"] as VRSlider).set_value(1.0)
	await _wait(2)
	_ok(_filed(tv80, a1000) == RetroTV.Source.RGB_DE9 and tv80.current_source == RetroTV.Source.RGB_DE9
			and _seated_true(lead80.get_node("PlugB0"), de9) and shell80.knobs.size() == 7,
		"monitors/the A1000 on the 1080's RGB INPUT, shown with VIDEO MODE at RGB")
	# Its knobs on the System tab (CabinetControlRows): every thumbwheel and both slides, and
	# a row moves the control itself, so VIDEO MODE picks the input and VOLUME the volume.
	_ok(shell80.takes_kettle_lead() and not RetroTVShell.new().takes_kettle_lead() and tv80.is_monitor(),
		"monitors/the inlet is the cabinet's to declare: the 1080 has one, a plain shell does not")
	var controls := CabinetControlRows.controls_of(shell80)
	_ok(controls.size() == 9 and CabinetControlRows.label_of("KnobVHoldControl") == "V Hold"
			and CabinetControlRows.label_of("RGBModeControl") == "RGB Mode"
			and CabinetControlRows.label_of("KnobHPositionControl") == "H Position",
		"monitors/the 1080's cabinet controls: seven wheels and two slides, named off their nodes",
		str(controls.map(func(c: Node) -> String: return String(c.name))))
	var ui := VBoxContainer.new()
	add_child(ui)
	var section := CabinetControlRows.ensure_in(ui, shell80)
	var mode_row := ui.find_child("VideoModeControlRow", true, false) as HSlider
	var vol_row := ui.find_child("KnobVolumeControlRow", true, false) as HSlider
	if mode_row != null and vol_row != null:
		mode_row.value = 0.0
		vol_row.value = 0.25
		await _wait(2)
	var vol_knob := shell80.knobs.get("KnobVolume") as VRKnob
	_ok(section != null and mode_row != null and vol_row != null and mode_row.max_value == 2.0
			and tv80.current_source == RetroTV.Source.COMPOSITE_1
			and is_equal_approx((shell80.sliders["VideoMode"] as VRSlider).value, 0.0)
			and vol_knob != null and is_equal_approx(vol_knob.get_value(), 0.25),
		"monitors/the System tab's VIDEO MODE row slides it to COMP. (Composite 1), VOLUME turns the wheel",
		"source %d" % tv80.current_source)
	ui.queue_free()

	# A model's own glass is the picture, facing out of the set (the GLB's ScreenSeat, a
	# Blender empty turned 90 degrees, must not be the one the set seats it on), and the
	# sockets stand on the model's anchors.
	_ok(RetroTV.override_shipped_shell("cbm_1080", "res://Tests/fixtures/cbm_monitor_dressed.tscn", "test.glass").is_empty(),
		"monitors/a fixture model dresses the 1080")
	var dressed80 := await _monitor("cbm_1080", Vector3(3.0, 1, 0))
	var model80 := dressed80.shell() as CommodoreMonitorShell
	var glass := dressed80.screen_mesh()
	var want_glass := model80.levels[0].global_transform * Vector3(0.0035, 0.1785, 0.165) if model80 != null and not model80.levels.is_empty() else Vector3.INF
	var glass_mid := glass.global_transform * glass.get_aabb().get_center()
	var de9m := dressed80.get_node_or_null("RgbDe9In") as Node3D
	_ok(model80 != null and not model80.is_stand_in() and glass.global_basis.z.dot(dressed80.global_basis.z) > 0.999
			and glass_mid.distance_to(want_glass) < 0.0005
			and de9m != null and de9m.global_position.distance_to(_anchor_at(dressed80, "RGBIAnchor")) < 0.0005,
		"monitors/dressed: the model's glass faces out where the model has it, the DE-9 on its anchor",
		"glass z %s, mid %s want %s" % [glass.global_basis.z, glass_mid, want_glass])
	RetroTV.drop_mod_shells("test.glass")

	# A mod dresses a shipped cabinet in place, and is withdrawn.
	var refused := RetroTV.override_shipped_shell("crt_nope", "res://Scenes/Objects/tv_models/cbm_1080.tscn", "test.mod")
	var took := RetroTV.override_shipped_shell("cbm_1084s", "res://Scenes/Objects/tv_models/cbm_1080.tscn", "test.mod")
	var dressed := RetroTV.shell_scene_path("cbm_1084s")
	RetroTV.drop_mod_shells("test.mod")
	_ok(not refused.is_empty() and took.is_empty() and dressed.ends_with("cbm_1080.tscn")
			and RetroTV.shell_scene_path("cbm_1084s").ends_with("cbm_1084s.tscn"),
		"monitors/a mod's scene stands in for a shipped cabinet until it is withdrawn", "%s / %s / %s" % [refused, took, dressed])
	await _clear()


## What `node` draws (its visible meshes' bounds), in `frame`'s own frame.
## The keys the desktop pointer does not take when aimed at the middle of their boxes' tops from in front.
func _unaimed(keys: Array[VRButton]) -> Array:
	var grabber := Node3D.new()
	add_child(grabber)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var out: Array = []
	for key in keys:
		var space := key.get_world_3d().direct_space_state
		for pitch: float in [30.0, 45.0, 60.0, 85.0]:
			var from := Vector3(0.0, sin(deg_to_rad(pitch)), cos(deg_to_rad(pitch)))
			var got := InteractionResolver.resolve_desktop(space, key.global_position + from * 0.6,
				key.global_position - from * 0.05, grabber).action_node
			if got != key:
				out.append("%s at %d: %s" % [key.name, pitch, got.name if got != null else "nothing"])
	grabber.queue_free()
	return out


func _local_bounds(frame: Node3D, node: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var inv := frame.global_transform.affine_inverse()
	for m in node.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		var box := inv * mi.global_transform * mi.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out


func _clear() -> void:
	for n: Variant in _spawned:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_spawned.clear()
	await _wait(5)


# ── trapdoor/ ─────────────────────────────────────────────────────────────────

## The A501 under the A500's trapdoor cover, as Commodore's goes back on over the card, and the
## card taken out by the desktop ray through the computer's boxes (2026-12-16: once in, the pointer
## gave the computer, never the card, and the cover would not go back on).
func _trapdoor() -> void:
	_ok(ExpansionCatalog.under_cover("amiga_a501") and not ExpansionCatalog.under_cover("amiga_a520")
			and not ExpansionCatalog.under_cover("gamecube_broadband_adapter"),
		"trapdoor/the A501's row says the trapdoor cover goes back on over it; the A520's and the GameCube BBA's do not")
	var sys := await _spawn("", Vector3(3, 1, 0))
	var a501 := await _unit("amiga_a501", Vector3(3.6, 2, 0))
	var trap := sys.get_node_or_null(SystemExpansions.unit_socket_name("amiga_trapdoor")) as XRToolsSnapZone
	var slot := sys.get_model().port_cover_slot("amiga_trapdoor")
	var cover := slot.picked_up_object as PortCover if slot != null else null
	_ok(trap != null and cover != null and not trap.enabled, "trapdoor/a fresh A500's cover is on and its bay shut")
	var power := sys.get_node("PowerButton") as VRButton
	var word := sys.get_model().get_node("Legend_POWER") as Node3D
	var eye := Node3D.new()
	add_child(eye)
	_spawned.append(eye)
	await get_tree().physics_frame
	var aims: Array = []
	for at: Vector3 in [power.global_position, word.global_position, word.to_global(Vector3(-0.0038, 0, 0)), word.to_global(Vector3(0.0038, 0, 0))]:
		var way := Vector3(0.0, 0.7, 0.7)
		aims.append(InteractionResolver.resolve_desktop(sys.get_world_3d().direct_space_state, at + way, at - way * 0.05, eye).action_node)
	_ok(aims.all(func(n: Variant) -> bool: return n == power), "system/the A500's POWER is pressed at its lamp and at the word beside it", str(aims))
	var a500_missed := await _unaimed((sys.get_model() as RetroSystemModelAmiga500).key_buttons())
	_ok(a500_missed.is_empty(), "system/and every key of the A500 is still taken", str(a500_missed).left(300))
	if trap == null or cover == null:
		await _clear()
		return
	slot.drop_object()
	cover.global_position = sys.global_position + Vector3(0, 0, 0.6)
	await _wait(3)
	a501.freeze = false
	trap.pick_up_object(a501)
	await _wait(8)
	_ok(trap.picked_up_object == a501 and slot.enabled and trap.enabled,
		"trapdoor/the A501 in, the cover slot still takes the cover", "slot %s socket %s" % [slot.enabled, trap.enabled])
	var grabber := Node3D.new()
	add_child(grabber)
	_spawned.append(grabber)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := sys.get_world_3d().direct_space_state
	var aim := trap.global_position
	var out := trap.global_basis.y
	var took := func(from: Vector3) -> Node3D:
		return InteractionResolver.resolve_desktop(space, from, aim + (aim - from).normalized() * 0.3, grabber).action_node
	_ok(took.call(aim + out * 0.4) == trap and took.call(aim + (out + Vector3(0.6, 0, 0.3)).normalized() * 0.4) == trap,
		"trapdoor/the desktop ray from under the open bay takes the card, not the computer round it",
		"%s" % took.call(aim + out * 0.4))
	_ok(took.call(aim - out * 0.4) == sys, "trapdoor/through the case from above it is the computer, never the card")
	cover.freeze = false
	slot.pick_up_object(cover)
	await _wait(8)
	_ok(slot.picked_up_object == cover and trap.picked_up_object == a501 and a501.get_host() == sys
			and str(sys.all_forced_options("puae").get("puae_model", "")) == "A500",
		"trapdoor/the cover on over the card: the card stays in, the machine still an A500 with its 512K")
	# The card's lid against the cover's inside face, in the computer's frame (it stood 0.7 into it).
	var lid := _local_bounds(sys, a501).position.y
	var inside := _local_bounds(sys, cover).end.y
	_ok(lid >= inside - 0.00002 and lid - inside < 0.001,
		"trapdoor/the seated card's lid clears the cover put back over it, and by under a millimetre",
		"lid %.2f mm, cover %.2f mm" % [lid * 1000.0, inside * 1000.0])
	# The bay is let into the underside: no case face under the plate, a ceiling 19.5 up, the header.
	var model := sys.get_model()
	var under := 0
	var ceiling := 0
	for mi: MeshInstance3D in (model.get_node("Case") as Node).find_children("*", "MeshInstance3D", false, false):
		var v := mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
		for t in range(0, v.size(), 3):
			var c := (v[t] + v[t + 1] + v[t + 2]) / 3.0
			if absf(v[t].y - v[t + 1].y) + absf(v[t].y - v[t + 2].y) > 1e-6 or c.x < 0.0062 or c.x > 0.1866 \
					or c.z < 0.0186 or c.z > 0.1141:
				continue
			under += int(absf(c.y - 0.003) < 1e-5)
			ceiling += int(absf(c.y - 0.0195) < 1e-5)
	var bay := model.get_node_or_null("TrapdoorBay") as Node3D
	_ok(under == 0 and ceiling > 0 and bay != null and bay.get_child_count() >= 3,
		"trapdoor/the stand-in's bay is a pocket in the underside (no case face under the plate, a ceiling, the shield and header)",
		"under %d ceiling %d bay %s" % [under, ceiling, bay != null])
	_ok(not trap.enabled and not trap.can_pick_up(grabber) and took.call(aim + out * 0.4) == slot,
		"trapdoor/cover on, the card cannot be pulled through it; the ray from under it takes the cover")
	slot.drop_object()
	cover.global_position = sys.global_position + Vector3(0, 0, 0.6)
	await _wait(5)
	_ok(trap.enabled and trap.can_pick_up(grabber), "trapdoor/cover off again, the card can come out")
	# A unit its cover does not close over is where the cover went: the slot stays shut.
	trap.drop_object()
	var a520 := await _unit("amiga_a520", Vector3(3.9, 2, 0))
	a520.freeze = false
	trap.pick_up_object(a520)
	await _wait(5)
	_ok(not slot.enabled, "trapdoor/a unit not under_cover in the socket shuts the cover slot, as before")
	await _clear()


# ── a1200/ ────────────────────────────────────────────────────────────────────

const VGA_CABLE := preload("res://Scenes/Objects/cables/vga_cable.tscn")


## The Amiga 1200: its keys, its own Kickstart and core settings, its supply, and the 1942 on the
## 390682-01 adapter.
func _a1200() -> void:
	_eq(BiosBoot.boot_rom_paths("puae", BiosBoot.machine_row_id("puae", SYS, "a1200")), ["kick40068.A1200", "amiga-os-310-a1200.rom"],
		"a1200/it starts on Kickstart 3.1")
	_eq([BiosBoot.machine_row_id("puae", SYS, "a500"), BiosBoot.machine_row_id("puae", SYS, "a1000"), BiosBoot.machine_row_id("puae2021", SYS, "a1200")],
		[SYS, SYS, SYS], "a1200/the A500 and the A1000 keep the platform's row, and so does a core with none for it")
	var opts := ForcedCoreOptions.puae_machine("puae", SYS, "a1200", [], -1)
	_ok(opts.get("puae_model") == "A1200OG" and opts.get("puae_bogomem_size") == "0" and opts.get("puae_floppy_multidrive") == "disabled",
		"a1200/PUAE runs a bare A1200, no slow RAM, one drive", str(opts))
	var profile := PowerProfiles.for_machine("amiga1200_wedge", SYS)
	_ok(str(profile.get("inlet", "")) == "dc" and str(profile.get("brick", "")) == "amiga1200_power_supply"
			and PowerBrickCatalog.for_machine("amiga1200_wedge", SYS).has("amiga1200_power_supply")
			and not PowerBrickCatalog.for_machine("amiga500_wedge", SYS).has("amiga1200_power_supply"),
		"a1200/its supply is the 391029", str(profile))

	var sys := await _spawn("amiga1200_wedge")
	var model := sys.get_model() as RetroSystemModelAmiga1200
	_ok(model != null and model.amiga_machine() == "a1200", "a1200/it wears its own stand-in", str(sys.get_model()))
	if model == null:
		await _clear()
		return
	var codes := {}
	for b in model.key_buttons():
		codes[int(b.get_meta(&"amiga_key", 0))] = b
	_ok(model.key_buttons().size() == 96 and codes.size() == 96 and codes.has(35) and codes.has(60),
		"a1200/96 key zones, each its own code, the two blank international keys among them", "%d / %d" % [model.key_buttons().size(), codes.size()])
	_ok(sys.get_node_or_null(SystemExpansions.unit_socket_name("amiga_trapdoor")) == null
			and sys.get_node_or_null(SystemExpansions.unit_socket_name("amiga_rgb")) != null,
		"a1200/no A501 goes in its trapdoor; its VIDEO port takes a unit")
	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	var adf := await _disk("/roms/amiga/Game.adf")
	slot.pick_up_object(adf)
	await _wait(20)
	var at := sys.to_local(adf.global_position)
	var tilt := absf((sys.global_basis.inverse() * adf.global_basis.orthonormalized()).y.y)
	_ok(sys.get_snapped_cartridge() == adf and at.x > 0.15,
		"a1200/a disk goes in its right side", "%s, %.3f" % [at, tilt])

	var adapter := await _unit("amiga_vga_adapter", Vector3(-0.9, 2, 0))
	var rgb := sys.get_node_or_null(SystemExpansions.unit_socket_name("amiga_rgb")) as XRToolsSnapZone
	adapter.freeze = false
	rgb.pick_up_object(adapter)
	await _wait(20)
	var shell := adapter.get_node_or_null("Shell") as Node3D
	var port := model.get_node_or_null("RGBAnchor") as Node3D
	_ok(adapter.get_host() == sys and shell != null and port != null and shell.global_position.distance_to(port.global_position) < 0.0006,
		"a1200/the 390682-01 on VIDEO, its DB-23 on the port's own")
	var lead_out := sys.get_node_or_null("AmigaRgbOut") as AmigaRgbPort
	_ok(lead_out != null and not lead_out.enabled, "a1200/with it on, no monitor cable goes in the same port")
	var tv := await _monitor("cbm_1942", Vector3(0.9, 1, 0))
	var out := adapter.get_node_or_null("VgaOut") as DockVgaPort
	var into := tv.get_node_or_null("VgaPort") as VgaPort
	_ok(tv.available_sources() == [int(RetroTV.Source.VGA)] and out != null and into != null
			and tv.get_node_or_null("VgaAudioLIn") != null and tv.get_node_or_null("VgaAudioRIn") != null,
		"a1200/the 1942 has VGA alone, with AUDIO L and R", str(tv.available_sources()))
	if out != null and into != null:
		var lead := await _lead(VGA_CABLE, Vector3(0.4, 1.4, -0.4))
		out.pick_up_object(lead.get_node("PlugA0"))
		into.pick_up_object(lead.get_node("PlugB0"))
		var sound := await _lead(STEREO_RCA, Vector3(-0.4, 1.4, -0.4))
		for p: Node in sys.find_children("*", "RcaPort", true, false):
			var jack := p as RcaPort
			if jack.direction == RcaPort.Direction.OUT and jack.get_device() == sys and jack.connector == Connectors.PHONO:
				if jack.channel == RcaPort.Channel.AUDIO_L:
					jack.pick_up_object(sound.get_node("PlugA0"))
				elif jack.channel == RcaPort.Channel.AUDIO_R:
					jack.pick_up_object(sound.get_node("PlugA1"))
		(tv.get_node("VgaAudioLIn") as RcaPort).pick_up_object(sound.get_node("PlugB0"))
		(tv.get_node("VgaAudioRIn") as RcaPort).pick_up_object(sound.get_node("PlugB1"))
		await _wait(30)
	var feed: AvSource.Feed = AvSource.resolve(sys, true)
	_ok(_filed(tv, sys) == RetroTV.Source.VGA and feed.primary_sink() == tv and feed.audio_sink == tv,
		"a1200/its picture and its sound both reach the 1942", "filed %d, sound %s" % [_filed(tv, sys), feed.audio_sink])
	var cab := tv.shell() as Cbm1942Shell
	cab.set_door_open(true)
	await _wait(2)
	var before := tv.audio().volume()
	(cab.knobs["VolumeWheel"] as VRKnob).set_value(0.9 if before < 0.5 else 0.1)
	await _wait(2)
	_ok(cab.knobs.size() == 6 and cab.power_button != null and not is_equal_approx(tv.audio().volume(), before),
		"a1200/the 1942's VOLUME wheel is the set's volume", "%.2f -> %.2f" % [before, tv.audio().volume()])
	await _clear()
