## The CD-i family in primitives (docs/dev/cdi.md): ten players, two portables, their controllers and
## the Digital Video Cartridge.
##
##     "$godot" --headless --path RetroXR res://Tests/cdi_tests.tscn
##
## Windowed with `-- --shots=<folder>` it checks nothing and writes a picture of each thing instead.
##
## registry/  twelve stand-ins, the 910 first, each yielding to the mod that names it; the card; mains.
## <kind>/    each player: its size, buttons, sockets, disc seat, inlet, how it opens and shuts.
## dvc/       the cartridge in the bays that take it, its plate off and back on.
## portable/  the 350 and the Discman: screen, lid, display, their own pad and one plugged in.
## pads/      each controller's caps and what it sends; the disc keys send nothing.
## remotes/   the console they find, and no cord.
## mice/      the mice and the balls: size, buttons, motion, the core's mouse option.
## save/      a room with a player, a pad, a mouse and the cartridge comes back.
##
## Exits 0 when everything passes, 1 otherwise.
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 244
const ROOM := "__cdi_tests"
const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const EXPANSION_SCENE := preload("res://Scenes/Objects/expansion.tscn")
const PADS := "res://Scenes/Objects/controllers/philips/cdi_%s.tscn"
const MICE := "res://Scenes/Objects/peripherals/cdi_%s.tscn"
const CDI := "cdi"
const B := 1 << ControllerBindings.JOYPAD_B
const A := 1 << ControllerBindings.JOYPAD_A

## kind -> [size, INPUT sockets, the mains inlet's connector or "", the leads' sockets beyond the phonos]
const PLAYERS := {
	"cdi910": [Vector3(420, 93, 400), 2, "iec_c17_plug", ["coax_plug", "svideo_plug"]],
	"cdi210": [Vector3(420, 90, 290), 2, "iec_c7_polarized_plug", ["scart_plug"]],
	"cdi220": [Vector3(420, 90, 290), 2, "iec_c7_polarized_plug", ["coax_plug", "svideo_plug"]],
	"cdi220mk1": [Vector3(420, 90, 400), 2, "iec_c17_plug", ["scart_plug", "svideo_plug"]],
	"cdi450": [Vector3(299, 67.6, 190), 1, "", []],
	"cdi550": [Vector3(299, 67.6, 190), 1, "", []],
	"cdi470": [Vector3(260, 85, 290), 1, "iec_c7_plug", []],
	"cdi490": [Vector3(260, 85, 290), 1, "iec_c7_plug", []],
	"cdi605": [Vector3(420, 99, 378), 2, "iec_c13_plug", ["svideo_plug"]],
	"cdi660": [Vector3(435, 105, 282), 2, "iec_c13_plug", ["scart_plug"]],
}

var _spawned: Array = []


func _ready() -> void:
	suite_tag = "cdi"
	get_tree().create_timer(240.0).timeout.connect(func() -> void:
		print("[cdi] FAIL  timed out")
		get_tree().quit(1))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			await _look(arg.substr(8))
			get_tree().quit(0)
			return
	_registry()
	for kind: String in PLAYERS:
		await _player(kind)
	await _dvc()
	await _portable("cdi350")
	await _portable("discman")
	await _pads()
	await _remotes()
	await _mice()
	await _saved_room()
	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _clear() -> void:
	for n: Variant in _spawned:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_spawned.clear()
	# A bay's plate is a thing of the room's own, put there by the player it covers.
	for cover: Node in get_tree().get_nodes_in_group("spawned"):
		if cover is PortCover:
			cover.queue_free()
	await _wait(8)


func _put(obj: Node3D, at: Vector3, frames: int) -> Node3D:
	obj.position = at
	obj.set("freeze", true)
	add_child(obj)
	obj.add_to_group("spawned")
	_spawned.append(obj)
	await _wait(frames)
	return obj


func _spawn(kind: String, at := Vector3(0, 1, 0)) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = CDI
	sys.model_id = _row_id(kind)
	return await _put(sys, at, 30) as RetroSystem


func _thing(path: String, at := Vector3(0.5, 1, 0.6)) -> Node3D:
	return await _put((load(path) as PackedScene).instantiate() as Node3D, at, 20)


func _unit(at: Vector3) -> RetroExpansion:
	var unit := EXPANSION_SCENE.instantiate() as RetroExpansion
	unit.expansion_id = "philips_dvc"
	return await _put(unit, at, 25) as RetroExpansion


static func _row_id(kind: String) -> String:
	return "cdi_discman_primitive" if kind == "discman" else kind + "_primitive"


## The box of every mesh drawn under `root`, in its frame, mm.
func _box(root: Node3D) -> AABB:
	var box := CdiSwing.bounds(root)
	return AABB(box.position * 1000.0, box.size * 1000.0)


func _triangles(root: Node3D) -> int:
	var n := 0
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if m.mesh != null:
			n += m.mesh.get_faces().size() / 3
	return n


func _close(a: Vector3, b: Vector3, mm: float) -> bool:
	return absf(a.x - b.x) <= mm and absf(a.y - b.y) <= mm and absf(a.z - b.z) <= mm


# ── registry/ ─────────────────────────────────────────────────────────────────

func _registry() -> void:
	var ids := func() -> Array:
		return SystemModelRegistry.rows_for(CDI).map(func(r: Dictionary) -> String: return str(r.get("id", "")))
	var all: Array = ids.call()
	_ok(all.size() == 12 and all[0] == "cdi910_primitive", "registry/twelve players, the 910 the default", str(all))
	SystemModelRegistry.register_mod_row("t.cdi:m", {"platform": CDI, "label": "M", "replaces": "cdi220_primitive",
		"script": "res://Scripts/Objects/system_models/cdi_player_model.gd"}, "t.cdi")
	all = ids.call()
	_ok(all.has("t.cdi:m") and not all.has("cdi220_primitive") and all.has("cdi910_primitive"), "registry/a mod's 220 takes the 220's place only", str(all))
	SystemModelRegistry.drop_mod("t.cdi")
	_ok(not SystemModelRegistry.platform_is_handheld(CDI), "registry/the platform is no handheld for its two portables")
	var items := SpawnCatalog.items_for(CDI)
	var spawns := items.map(func(i: Dictionary) -> String: return str(i.get("spawn", "")))
	var want := ["cdi_touchpad", "cdi_paddle", "cdi_gamepad", "cdi_commander", "cdi_thumbstick", "cdi_mouse", "cdi_sony_mouse",
		"cdi_trackball", "cdi_roller", "composite_cable", "svideo_cable", "headphones"]
	_ok(want.all(func(s: String) -> bool: return spawns.has(s)), "registry/its card lists what goes with it", str(spawns))
	_ok(not spawns.has(SpawnCatalog.PRIMITIVE_CONTROLLER) and not items.any(func(i: Dictionary) -> bool: return i.get("model_id") == SystemModelRegistry.PLACEHOLDER_ID),
		"registry/and neither the plain box nor the plain pad")
	_eq(Array(ExpansionCatalog.ids_for_host(CDI)), ["philips_dvc"], "registry/the Digital Video Cartridge is its one unit")
	_eq(ForcedCoreOptions.cdi_mouse("same_cdi"), {"same_cdi_mouse_enable": "enabled"}, "registry/SAME CDi is told to read a mouse")
	_ok(ForcedCoreOptions.cdi_mouse("cdi2015").is_empty(), "registry/and no other core is")


# ── <kind>/ ───────────────────────────────────────────────────────────────────

func _player(kind: String) -> void:
	var facts: Array = PLAYERS[kind]
	var sys := await _spawn(kind)
	var model := sys.get_model() as RetroSystemModelCdiPlayer
	_ok(model != null and model.kind == kind and model.part("DiscSeat") != null, kind + "/it is built")
	if model == null:
		await _clear()
		return
	var case := model.get_node("Primitive") as Node3D
	var box := _box(case)
	var want: Vector3 = facts[0]
	# A knob, a jack or a foot may stand out of the case.
	_ok(absf(box.size.x - want.x) < 8.0 and absf(box.size.y - want.y) < 6.0 and absf(box.size.z - want.z) < 26.0 and box.position.y > -1.5,
		kind + "/at its size", "%s for %s, floor %.1f" % [box.size, want, box.position.y])
	var tris := _triangles(case)
	_ok(tris > 200 and tris < 14000, kind + "/a light case", str(tris))
	var zones := sys.find_children("ControllerPort*", "XRToolsSnapZone", true, false).filter(func(z: XRToolsSnapZone) -> bool: return z.enabled)
	_eq(zones.size(), int(facts[1]), kind + "/its INPUT sockets")
	var pad := await _thing(PADS % "touchpad") as CdiPad
	sys.restore_controller_plug(0, pad.get_plug())
	await _secs(0.3)
	_ok(sys.get("_ports").controllers[0] == pad, kind + "/the Touchpad plugs in")
	var built := {}
	for p: Node in sys.find_children("*", "Port", true, false):
		if not (p is PowerPort or p is DcPort) and (p as Port).connector != "rca_plug":
			built[(p as Port).connector] = true
	var leads: Array = facts[3]
	var listed: Array = SystemModelRegistry.row_for(sys.model_id)["sockets"]
	_ok(leads.all(func(c: String) -> bool: return built.has(c) and listed.has(c)), kind + "/its other outputs are sockets", "%s, listed %s" % [built.keys(), listed])
	_eq(["VideoOut", "AudioLOut", "AudioROut"].filter(func(n: String) -> bool: return sys.get_node_or_null(n) is RcaPort).size(), 3, kind + "/three phono jacks")
	_eq(PowerProfiles.inlet_connector(PowerProfiles.for_machine(sys.model_id, CDI)), str(facts[2]), kind + "/its mains lead")
	var inlet := sys.get_node_or_null("PowerInlet") as Node3D
	if str(facts[2]).is_empty():
		_ok(inlet == null, kind + "/no supply to plug in")
	else:
		_ok(inlet != null and inlet.position.z < -want.z * 0.0005 + 0.02 and inlet.position.z > -want.z * 0.0005 - 0.02
				and inlet.basis.z.normalized().dot(Vector3.FORWARD) > 0.99, kind + "/the inlet in its back", str(inlet.transform) if inlet != null else "none")
	var slot := sys.get_node("CartridgeSlot") as Node3D
	var seat := model.part("DiscSeat")
	_ok(slot.global_position.distance_to(seat.global_position) < 0.001, kind + "/a disc lies on its seat")
	await _opens(kind, sys, model, slot)
	var power := sys.get("_power_button") as VRButton
	_ok(power != null and power.global_position.distance_to(model.part(str(model.row["power"][0])).global_position) < 0.03, kind + "/POWER is on its cap")
	await _clear()


func _opens(kind: String, _sys: RetroSystem, model: RetroSystemModelCdiPlayer, slot: Node3D) -> void:
	var at := slot.global_position
	model.play_open()
	await _secs(2.1 if not model.has_spring_latched_lid() else 0.8)
	if model.has_spring_latched_lid():
		_ok(model.is_lid_open() and model.get_lid_angle_deg() > 60.0 and slot.global_position.distance_to(at) < 0.001, kind + "/its lid lifts and the disc stays",
			str(model.get_lid_angle_deg()))
	else:
		var out := (slot.global_position - at).z * 1000.0
		_ok(absf(out - float(model.row["travel"])) < 1.0 and not model.is_tray_moving(), kind + "/its tray carries the disc out", "%.1f mm" % out)
	model.play_close()
	await _secs(2.1 if not model.has_spring_latched_lid() else 0.8)
	_ok(slot.global_position.distance_to(at) < 0.001 and not model.is_lid_open(), kind + "/and shuts")


# ── dvc/ ──────────────────────────────────────────────────────────────────────

func _dvc() -> void:
	var loose := await _unit(Vector3(1.5, 1, 0))
	var body := loose.find_child("Shell", true, false) as Node3D
	_ok(body != null and _close(_box(body).size, Vector3(129.2, 25.8, 101.0), 2.0), "dvc/at its size", str(_box(body).size) if body != null else "no body")
	await _clear()
	for kind: String in PLAYERS:
		var takes: bool = kind in ["cdi210", "cdi220", "cdi450", "cdi470"]
		var sys := await _spawn(kind)
		_eq(sys.get_model().has_unit_socket("cdi_dvc"), takes, "dvc/%s has the bay" % kind if takes else "dvc/%s has none" % kind)
		if takes:
			var zone := sys.call("_unit_socket", "cdi_dvc") as XRToolsSnapZone
			var unit := await _unit(Vector3(1.5, 1, 0))
			var covers := sys.find_children("*", "PortCover", true, false) + get_tree().get_nodes_in_group("spawned").filter(func(n: Node) -> bool: return n is PortCover)
			_ok(zone != null and not covers.is_empty(), "dvc/%s's bay wears its plate" % kind)
			for cover: Node in covers:
				cover.queue_free()
			await _wait(6)
			if zone != null:
				zone.pick_up_object(unit)
				await _secs(0.5)
			_ok(unit.get_host() == sys, "dvc/%s takes the cartridge" % kind)
			var size := (PLAYERS[kind][0] as Vector3) * 0.0005
			var at := sys.to_local(unit.global_position)
			_ok(absf(at.x) < size.x and at.y > 0.0 and at.y < size.y * 2.0 and at.z > -size.z and at.z < size.z, "dvc/%s: inside the case" % kind, str(at * 1000.0))
		await _clear()


# ── portable/ ─────────────────────────────────────────────────────────────────

func _portable(kind: String) -> void:
	var sys := await _spawn(kind)
	var model := sys.get_model() as RetroSystemModelCdiPortable
	_ok(model != null and model.kind == kind, "portable/%s is built" % kind)
	if model == null:
		await _clear()
		return
	var tris := _triangles(model.get_node("Primitive") as Node3D)
	_ok(tris > 200 and tris < 14000, "portable/%s is a light case" % kind, str(tris))
	_ok(model.get_builtin_screen() != null, "portable/%s draws on its own screen" % kind)
	var slot := sys.get_node("CartridgeSlot") as Node3D
	_ok(slot.global_position.distance_to(model.part("DiscSeat").global_position) < 0.001, "portable/%s: a disc lies on its seat" % kind)
	model.play_open()
	await _secs(1.2)
	_ok(model.is_lid_open() and model.get_lid_angle_deg() > 30.0, "portable/%s's lid springs up" % kind, str(model.get_lid_angle_deg()))
	if kind == "discman":
		var display := model.get_node("DisplaySwing") as CdiSwing
		_ok(display.degrees() > 120.0, "portable/the Sony's display goes up out of the lid's way", str(display.degrees()))
		display.swing_to(0.0)
		await _secs(1.2)
		_ok(not model.is_lid_open() and display.degrees() < 1.0, "portable/and folded down it shuts the lid under it")
	model.play_close()
	await _secs(1.0)
	_ok(not model.is_lid_open(), "portable/%s's lid shuts" % kind)
	var own := sys.get("_ports").controllers[0] as Node
	_ok(own is HandheldInput and not (own as HandheldInput).muted, "portable/%s plays with its own pad" % kind)
	var pad := await _thing(PADS % "gamepad") as CdiPad
	sys.restore_controller_plug(0, pad.get_plug())
	await _secs(0.4)
	_ok(pad.get_connected_system() == sys and (own as HandheldInput).muted, "portable/%s's INPUT takes a pad, and its own lets go" % kind)
	pad.get_plug().get_parent()
	for zone: XRToolsSnapZone in sys.find_children("ControllerPort1", "XRToolsSnapZone", true, false):
		zone.drop_object()
	await _secs(0.4)
	_ok(not (own as HandheldInput).muted, "portable/%s's own pad is back when it comes out" % kind)
	await _clear()


# ── pads/ ─────────────────────────────────────────────────────────────────────

func _pads() -> void:
	var sizes := {"touchpad": Vector3(165.0, 20.3, 74.0), "paddle": Vector3(63.4, 36.5, 154.0), "gamepad": Vector3(159.0, 38.4, 105.1),
		"commander": Vector3(57.8, 34.3, 198.4), "thumbstick": Vector3(63.6, 35.1, 180.3)}
	for kind: String in sizes:
		var pad := await _thing(PADS % kind) as CdiPad
		var box := _box(pad.get_node("Model") as Node3D)
		_ok(_close(box.size, sizes[kind], 6.5) and _close(pad.transform * ((pad.get_node("Model") as Node3D).transform * (box.get_center() * 0.001)), pad.position, 0.004),
			"pads/%s at its size, about its middle" % kind, "%s at %s" % [box.size, box.get_center()])
		var tris := _triangles(pad.get_node("Model") as Node3D)
		_ok(tris > 60 and tris < 6000, "pads/%s is light" % kind, str(tris))
		var row: Dictionary = CdiPad.PADS[kind]
		_eq((pad.get("_anim").buttons as Array).size(), (row["press"] as Dictionary).size(), "pads/%s: its buttons" % kind)
		_ok(pad.get("_anim").dpad.get("node") != null, "pads/%s: its direction control" % kind)
		_eq(pad._extra_poke_targets().size(), (row.get("keys", []) as Array).size(), "pads/%s: its disc keys go in and send nothing" % kind)
		if pad is CdiRemote:
			_ok(pad.get_plug() == null, "pads/%s has no cord" % kind)
		else:
			_eq(Connectors.of(pad), Connectors.of(await _thing(PADS % "touchpad", Vector3(0, 3, 0))), "pads/%s has the CD-i's plug" % kind)
		var sys := await _spawn("cdi470", Vector3(0, 1, -0.6))
		if pad.get_plug() != null:
			sys.restore_controller_plug(0, pad.get_plug())
		await _secs(0.4)
		pad._send_joypad((1 << 16) - 1, 12000, 0, 0, 0)
		var sent := int(pad.last_sent.get("btn", -1))
		_ok(sent & A and sent & B and not sent & (1 << ControllerBindings.JOYPAD_START), "pads/%s sends buttons 1 and 2 and its directions" % kind, str(sent))
		await _clear()
	var three := await _thing(PADS % "touchpad") as CdiPad
	var masks := {}
	for e: Dictionary in three.get("_anim").buttons:
		masks[str((e["node"] as Node).name)] = int(e["mask"])
	_eq(masks, {"Button1Top": B, "Button1Bottom": B, "Button2Right": A, "Button3Left": A | B}, "pads/the Touchpad's caps: 1, 1, 2 and both at once")
	await _clear()


# ── remotes/ ──────────────────────────────────────────────────────────────────

func _remotes() -> void:
	var far := await _spawn("cdi210", Vector3(3, 1, 0))
	var near := await _spawn("cdi660", Vector3(1, 1, 0))
	for kind: String in ["commander", "thumbstick"]:
		var remote := await _thing(PADS % kind, Vector3(0, 1, 0)) as CdiRemote
		await _secs(0.4)
		_ok(remote.reached_system() == near, "remotes/%s plays the nearest CD-i" % kind)
		far.is_powered_on = true
		await _secs(0.4)
		_ok(remote.reached_system() == far, "remotes/%s: one that is on before one that is not" % kind)
		far.is_powered_on = false
		remote.position = Vector3(0, 1, 20)
		await _secs(0.4)
		_ok(remote.reached_system() == null, "remotes/%s: none across the street" % kind)
	var lid := (get_tree().get_nodes_in_group("spawned").filter(func(n: Node) -> bool: return n is CdiRemote and (n as CdiRemote).kind == "commander")[0] as Node3D)
	var slide := lid.get_node_or_null("CoverSlide") as VRSlider
	var cover := lid.find_child("Cover", true, false) as Node3D
	var was := cover.global_position
	if slide != null:
		slide.set_value(1.0)
	_ok(slide != null and absf((cover.global_position - was).z - 0.061) < 0.001, "remotes/the Commander's lid slides down", str(cover.global_position - was))
	await _clear()


# ── mice/ ─────────────────────────────────────────────────────────────────────

func _mice() -> void:
	var sizes := {"mouse": Vector3(76.2, 32.5, 136.7), "sony_mouse": Vector3(62.0, 36.9, 103.0), "trackball": Vector3(114.2, 40.1, 168.1), "roller": Vector3(285.0, 119.9, 178.4)}
	var sys := await _spawn("cdi470", Vector3(0, 1, -0.6))
	for kind: String in sizes:
		var mouse := await _thing(MICE % kind) as CdiMouse
		var box := _box(mouse.get_node("MouseVisual/Model") as Node3D)
		_ok(_close(box.size, sizes[kind], 6.0), "mice/%s at its size" % kind, str(box.size))
		var bits := 0
		for e: Dictionary in mouse.get("_anim_btns"):
			bits |= int(e["bit"])
		_eq([(mouse.get("_anim_btns") as Array).size(), bits], [3 if kind == "trackball" else 2, RetroMouse.MOUSE_BTN_LEFT | RetroMouse.MOUSE_BTN_RIGHT], "mice/%s: buttons 1 and 2" % kind)
		sys.restore_controller_plug(0, mouse.get("_cable_plug"))
		await _secs(0.4)
		_ok(sys.get("_ports").controllers[0] == mouse and int(mouse.call("_report_port")) == 0, "mice/%s in INPUT reports there" % kind)
		var ball := mouse as CdiBall
		if ball != null:
			var shown := mouse.find_child("Ball", true, false) as MeshInstance3D
			var was := shown.basis
			mouse.set("_accum", Vector2.ZERO)
			ball.roll(Vector3(0.01, 0.002, -0.02))
			_ok((mouse.get("_accum") as Vector2).is_equal_approx(Vector2(0.01, -0.02)) and not shown.basis.is_equal_approx(was), "mice/%s: its ball moves the pointer" % kind,
				str(mouse.get("_accum")))
			_ok(shown.basis.y.z < -0.1 and shown.basis.y.x > 0.05, "mice/%s: and turns the way it is pushed" % kind, str(shown.basis.y))
		mouse.queue_free()
		await _wait(8)
	await _clear()


# ── save/ ─────────────────────────────────────────────────────────────────────

func _saved_room() -> void:
	var ground := StaticBody3D.new()
	var slab := CollisionShape3D.new()
	slab.shape = BoxShape3D.new()
	(slab.shape as BoxShape3D).size = Vector3(20.0, 0.2, 20.0)
	ground.add_child(slab)
	ground.position = Vector3(0.0, 0.8, 0.0)
	add_child(ground)
	var sys := await _spawn("cdi210")
	var unit := await _unit(Vector3(1.5, 1, 0))
	(sys.call("_unit_socket", "cdi_dvc") as XRToolsSnapZone).pick_up_object(unit)
	var pad := await _thing(PADS % "paddle") as CdiPad
	var mouse := await _thing(MICE % "roller", Vector3(-0.5, 1, 0.6)) as CdiMouse
	sys.restore_controller_plug(0, pad.get_plug())
	sys.restore_controller_plug(1, mouse.get("_cable_plug"))
	await _secs(0.5)
	var sp := ScenePersistence.new(ROOM)
	sp.save_slot(self, "a")
	ScenePersistence.flush_pending_writes()
	await _wait(10)
	await _clear()
	sp.load_slot_async(self, "a")
	var back: RetroSystem = null
	for i in 40:
		await _secs(0.25)
		var found := get_tree().get_nodes_in_group("spawned").filter(func(n: Node) -> bool: return n is RetroSystem)
		if not found.is_empty():
			back = found[0]
			if back.get_expansions().size() == 1 and back.get("_ports").controllers[1] != null:
				break
	await _secs(0.5)
	for n in get_tree().get_nodes_in_group("spawned"):
		_spawned.append(n)
	_ok(back != null and back.model_id == "cdi210_primitive", "save/the 210 comes back")
	if back != null:
		var ctrls: Array = back.get("_ports").controllers
		_ok(ctrls[0] is CdiPad and (ctrls[0] as CdiPad).kind == "paddle", "save/the Paddle in socket 1")
		_ok(ctrls[1] is CdiBall and (ctrls[1] as CdiBall).kind == "roller", "save/the Roller Controller in socket 2")
		_eq(Array(back.expansion_ids()), ["philips_dvc"], "save/the cartridge in its bay")
	await _clear()
	ground.queue_free()
	for f in DirAccess.get_files_at("user://scenes/%s" % ROOM) if DirAccess.dir_exists_absolute("user://scenes/%s" % ROOM) else PackedStringArray():
		DirAccess.remove_absolute("user://scenes/%s/%s" % [ROOM, f])
	DirAccess.remove_absolute("user://scenes/%s" % ROOM)


# ── pictures ──────────────────────────────────────────────────────────────────

func _look(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	LoadingOverlay.suspend()
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.5, 0.52, 0.55)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.9, 0.9, 0.95)
	env.environment.ambient_light_energy = 0.7
	add_child(env)
	for turn: Vector3 in [Vector3(-50.0, 30.0, 0.0), Vector3(-30.0, 200.0, 0.0)]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = turn
		sun.light_energy = 0.8
		add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 35.0
	cam.near = 0.01
	add_child(cam)
	cam.make_current()
	var snap := func(called: String, from: Vector3, to: Vector3) -> void:
		cam.position = from
		cam.look_at(to)
		await _wait(20)
		get_viewport().get_texture().get_image().save_png(folder.path_join(called + ".png"))
	for kind: String in PLAYERS.keys() + ["cdi350", "discman"]:
		var sys := await _spawn(kind)
		var far := 0.95 if PLAYERS.has(kind) else 0.6
		await snap.call(kind + "_front", Vector3(-0.35, 0.42, 1.0) * far + Vector3(0, 1, 0), Vector3(0, 1.03, 0.02))
		await snap.call(kind + "_back", Vector3(0.35, 0.42, -1.0) * far + Vector3(0, 1, 0), Vector3(0, 1.03, 0))
		sys.get_model().play_open()
		await _secs(2.2)
		await snap.call(kind + "_open", Vector3(-0.35, 0.6, 1.0) * far + Vector3(0, 1, 0), Vector3(0, 1.03, 0.06))
		await _clear()
	var x := -0.6
	for path: String in [PADS % "touchpad", PADS % "gamepad", PADS % "paddle", PADS % "commander", PADS % "thumbstick", MICE % "mouse", MICE % "sony_mouse", MICE % "trackball", MICE % "roller"]:
		await _thing(path, Vector3(x, 1.02, 0.0))
		x += 0.18 if path.contains("touchpad") or path.contains("gamepad") else (0.2 if path.contains("trackball") else 0.115)
	await _unit(Vector3(0.0, 1.0, 0.4))
	await snap.call("pads", Vector3(-0.35, 1.45, 0.75), Vector3(-0.35, 1.0, 0.0))
	await snap.call("mice", Vector3(0.35, 1.4, 0.75), Vector3(0.35, 1.0, 0.0))
	await snap.call("dvc", Vector3(-0.15, 1.2, 0.7), Vector3(0.0, 1.0, 0.4))
