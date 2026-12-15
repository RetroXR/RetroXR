## Dreamcast socket devices probe — the Jump Pack and Microphone mods, mounted,
## dressing the game's own pack and microphone, seated in a pad's sockets.
##
##     "$godot" --path RetroXR --resolution 960x720 --position 20,20 \
##       res://DevTools/mods/dc_slot_mods_probe.tscn -- \
##       --packs=<xenu.dcjumppack.zip>,<xenu.dcmic.zip>[,<xenu.dcplug.zip>,<xenu.dcpad.zip>] \
##       [--out=<folder>] [--thumbs=<folder>] [--leg=bare]
##
## A suite boots with no mods, so this is a probe: it mounts the packs it is given
## (built by RetroXR-models' mods/build_mod.py) the way the loader does, with file
## replacement off, and runs each one's register().
##
## Checks, for both devices: the game's row still spawns the game's own object,
## which now wears the mod's shell once, the stand-in hidden; every region variant
## loads its own model; it still answers the core as before (slot_option_value);
## seated in the game's primitive pad, and in the Dreamcast controller mod's pad
## when that pack is given, the shell lies EXACTLY on the socket's seat (the seat
## places the object's origin, and the shell is on the origin unturned), its
## connector's tip on the seat's connector line. The Jump Pack: the pad's rumble
## shakes the shell (JumpPack.shake_nodes names it) and stopping puts it back. The
## Microphone: the game hears from the model's capsule, the stem bends from the
## hinge on its head and the capsule moves with it.
##
## --leg=bare is the control: the same checks without mounting the packs, which
## must FAIL on every dressing case (a probe whose checks cannot fail proves
## nothing). Windowed with --out it writes stills: each device loose, front and
## back, and seated in the pad from above, from the side and from BEHIND.
##
## Exits non-zero on failure.
extends Node

const PAD_SCENE := "res://Scenes/Objects/controllers/retro_controller.tscn"
const DC_PAD := "mod:xenu.dcpad:pad"
const PACK_ROOT := "res://mods/xenu.dcjumppack/"
const MIC_ROOT := "res://mods/xenu.dcmic/"

var _fail := 0
var _apis: Array = []
var _bare := false


func _ok(cond: bool, what: String, detail := "") -> void:
	if not cond:
		_fail += 1
	print("[dcslot] %s  %s%s" % ["PASS" if cond else "FAIL", what, "" if detail.is_empty() else "  - " + detail])


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _mm(v: Vector3) -> String:
	return "(%.2f, %.2f, %.2f) mm" % [v.x * 1000.0, v.y * 1000.0, v.z * 1000.0]


func _ready() -> void:
	get_tree().create_timer(170.0).timeout.connect(func() -> void:
		print("[dcslot] TIMEOUT")
		get_tree().quit(1))
	var args := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			args[a.get_slice("=", 0).substr(2)] = a.substr(a.find("=") + 1)
	_bare = str(args.get("leg", "")) == "bare"
	var out := str(args.get("out", ""))
	var thumbs := str(args.get("thumbs", ""))
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	await _frames(5)
	var has_dcpad := false
	if not _bare:
		for pack in str(args.get("packs", "")).split(",", false):
			has_dcpad = _mount(pack) or has_dcpad
	print("[dcslot] leg %s, the Dreamcast controller mod %s" % ["bare (no packs: the control)" if _bare else "dressed",
		"mounted" if has_dcpad else "not given"])

	var stage: Array = []
	if not out.is_empty() or not thumbs.is_empty():
		stage = _stage()
		if not out.is_empty():
			DirAccess.make_dir_recursive_absolute(out)
		if not thumbs.is_empty():
			DirAccess.make_dir_recursive_absolute(thumbs)

	await _check_pack(stage, out, thumbs, has_dcpad)
	await _check_mic(stage, out, thumbs, has_dcpad)
	for node in get_tree().root.find_children("*", "XRToolsSnapZone", true, false):
		var zone := node as XRToolsSnapZone
		if zone != null and is_instance_valid(zone.picked_up_object):
			zone.drop_object()
	await _frames(3)
	print("[dcslot] ---- %s ----" % ("all checks passed" if _fail == 0 else "%d FAILED" % _fail))
	get_tree().quit(1 if _fail > 0 else 0)


## Mount one pack as the loader does and run its register(). Returns whether it is
## the Dreamcast controller mod (whose pad then seats the devices too).
func _mount(pack: String) -> bool:
	var reader := ModPackReader.open(pack)
	_ok(reader.error.is_empty(), "the pack opens (%s)" % pack.get_file(), reader.error)
	if not reader.error.is_empty():
		return false
	var id := ""
	var manifest_path := ""
	for f: String in reader.files():
		if f.begins_with("res://mods/") and f.ends_with("/mod.json") and f.count("/") == 4:
			manifest_path = f
	var manifest := ModManifest.parse(reader.read_json(manifest_path))
	id = manifest.id
	var problems: String = manifest.inventory_error(reader.files())
	reader.close()
	_ok(problems.is_empty(), "%s: the loader accepts its inventory" % id, problems)
	_ok(ProjectSettings.load_resource_pack(pack, false), "%s: it mounts with file replacement off" % id)
	var entry := load(manifest.entry) as GDScript
	_ok(entry != null, "%s: its entry script loads" % id)
	if entry == null:
		return false
	var api := ModApi.new(manifest, ModHooks.new(get_tree()))
	(entry.new() as RetroMod).register(api)
	_apis.append(api)
	# A probe boots with the player's installed mods (only a suite boots with none): a pack already
	# mounted from the data folder has registered itself once, and that is not this probe's failure.
	var own := []
	for p_ in api.problems():
		if not (str(p_).contains("already registered by mod '%s'" % id) or str(p_).contains("already dressed by mod '%s'" % id)):
			own.append(p_)
	_ok(own.is_empty(), "%s: registration is accepted" % id, "; ".join(own))
	return id == "xenu.dcpad"


## What a card row spawns, with a variant picked as holding the row picks one.
func _spawn(token: String, variant: String, at: Vector3) -> RigidBody3D:
	var body := ScenePersistence.instantiate(token) as RigidBody3D
	if body == null:
		return null
	if not variant.is_empty():
		body.set_meta(SystemModelRegistry.VARIANT_KEY, variant)
	body.freeze = true
	body.position = at
	add_child(body)
	return body


func _pads(has_dcpad: bool) -> Array:
	var out: Array = []
	var prim := (load(PAD_SCENE) as PackedScene).instantiate() as RigidBody3D
	prim.name = "PrimitivePad"
	prim.freeze = true
	prim.position = Vector3(1.0, 0.0, 0.0)
	add_child(prim)
	out.append(prim)
	if has_dcpad:
		var dc := ScenePersistence._instantiate_mod_object(DC_PAD.trim_prefix("mod:")) as RigidBody3D
		_ok(dc != null, "the Dreamcast controller mod's pad spawns")
		if dc != null:
			dc.name = "DreamcastPad"
			dc.freeze = true
			dc.position = Vector3(2.0, 0.0, 0.0)
			add_child(dc)
			out.append(dc)
	await _frames(20)
	return out


## The shell lies on the socket's seat: the seat is a transform in the pad's frame
## and places the device's ORIGIN; the shell is on the origin unturned, so its own
## transform must be the seat's, and its ConnectorPort the seat's connector line.
func _check_seated(pad: Node3D, device: RigidBody3D, slot: int, what: String) -> void:
	pad.call("restore_vmu", device, slot)
	await _frames(40)
	_ok(pad.call("get_vmu_device", slot) == device, "%s: %s takes it in socket %d" % [what, pad.name, slot + 1])
	var zone := pad.get_node_or_null("VmuSlot%d" % (slot + 1)) as Node3D
	var shell := device.get_node_or_null("Shell") as Node3D
	if zone == null or shell == null:
		_ok(false, "%s: %s has its socket and the device its shell" % [what, pad.name])
		return
	var seat := zone.global_transform
	var off := shell.global_position.distance_to(seat.origin)
	_ok(off < 0.0002 and shell.global_basis.orthonormalized().is_equal_approx(seat.basis.orthonormalized()),
		"%s: in %s's socket %d the shell is on the seat, unturned" % [what, pad.name, slot + 1], "%.3f mm off" % (off * 1000.0))
	var port := shell.find_child("ConnectorPort", true, false) as Node3D
	if port != null:
		var local := seat.affine_inverse() * port.global_position
		_ok(absf(local.x) < 0.0002 and absf(local.y - 0.03535) < 0.0002 and absf(local.z - 0.000642) < 0.0002,
			"%s: its connector's tip is where a VMU's is in the seat's frame" % what, _mm(local))


func _check_pack(stage: Array, out: String, thumbs: String, has_dcpad: bool) -> void:
	var pack := _spawn("jump_pack", "", Vector3.ZERO)
	await _frames(6)
	_ok(pack is JumpPack, "the Dreamcast card's Jump Pack row still spawns the game's JumpPack")
	var shell := pack.get_node_or_null("Shell") as Node3D if pack != null else null
	_ok(shell != null and pack.find_children("Shell", "", false, false).size() == 1,
		"pack: it wears the mod's shell, once")
	if shell == null:
		return
	var body := pack.get_node_or_null("Body") as Node3D
	_ok(body != null and not body.visible, "pack: the stand-in's block is hidden")
	_ok(pack.slot_option_value() == "Purupuru", "pack: it still tells the core it is a Purupuru")
	_ok(pack.shake_nodes == [NodePath("Shell")], "pack: the motor shakes the shell", str(pack.shake_nodes))
	for v in ["jp", "pal"]:
		var other := _spawn("jump_pack", v, Vector3(0.0, 0.3, 0.0))
		await _frames(4)
		var s2 := other.get_node_or_null("Shell") as Node3D if other != null else null
		_ok(s2 != null and s2.scene_file_path.ends_with("jump_pack_%s.glb" % v), "pack: the %s variant wears its own model" % v,
			s2.scene_file_path if s2 != null else "")
		if other != null:
			other.queue_free()
	if not stage.is_empty():
		await _stills_loose(stage, pack, out, thumbs, "jump_pack")
	var pads := await _pads(has_dcpad)
	for pad: Node3D in pads:
		await _check_seated(pad, pack, 1, "pack")
		pad.call("set_rumble", 0.0, 1.0)
		var far := 0.0
		for i in 8:
			await _frames(1)
			far = maxf(far, shell.position.length())
		_ok(far > 0.00005, "pack: in %s, the pad's rumble shakes the shell" % pad.name, "%.3f mm" % (far * 1000.0))
		pad.call("set_rumble", 0.0, 0.0)
		await _frames(2)
		_ok(shell.position.length() < 1e-7, "pack: stopped, the shell is back on the seat")
		if not stage.is_empty() and not out.is_empty():
			await _stills_seated(stage, pad, pack, out, "jump_pack_" + str(pad.name).to_snake_case())
		var zone := pad.get_node_or_null("VmuSlot2") as XRToolsSnapZone
		if zone != null:
			zone.drop_object()
		await _frames(4)
		pad.queue_free()
	pack.visible = false


func _check_mic(stage: Array, out: String, thumbs: String, has_dcpad: bool) -> void:
	var mic := _spawn("dc_microphone", "", Vector3(0.0, 0.0, 0.5))
	await _frames(6)
	_ok(mic is DcMicrophone, "the Dreamcast card's Microphone row still spawns the game's DcMicrophone")
	var shell := mic.get_node_or_null("Shell") as Node3D if mic != null else null
	_ok(shell != null and mic.find_children("Shell", "", false, false).size() == 1, "mic: it wears the mod's shell, once")
	if shell == null:
		return
	_ok(mic.slot_option_value() == "Microphone", "mic: it still tells the core it is a Microphone")
	var capsule := shell.find_child("MicCapsule", true, false) as Node3D
	_ok(capsule != null and mic.microphone_position().is_equal_approx(capsule.global_position),
		"mic: the game hears from the model's capsule", _mm(mic.microphone_position() - mic.global_position))
	var proxy := shell.find_child("BoomBend", true, false) as Node3D
	var hinge := shell.find_child("BoomGrab", true, false) as VRHinge
	_ok(proxy != null and hinge != null and hinge.target == proxy and hinge.is_in_group(ScenePersistence.CONTROL_GROUP),
		"mic: the stem's bend is a hinge on the head, a control the room saves")
	if proxy != null and capsule != null:
		var before := capsule.global_position
		proxy.rotation.x = deg_to_rad(20.0)
		await _frames(2)
		var moved := capsule.global_position.distance_to(before)
		_ok(moved > 0.01 and mic.microphone_position().is_equal_approx(capsule.global_position),
			"mic: bent, the capsule moves and the game hears from where it went", "%.1f mm" % (moved * 1000.0))
		var bend1 := shell.find_child("Bend1", true, false) as Node3D
		var bend6 := shell.find_child("Bend6", true, false) as Node3D
		_ok(bend1 != null and bend6 != null and is_equal_approx(bend1.rotation.x, bend6.rotation.x) and bend1.rotation.x > 0.0,
			"mic: the bend is shared out evenly over the stem's six lengths")
		proxy.rotation.x = deg_to_rad(-95.0)
		await _frames(2)
	for v in ["jp", "pal"]:
		var other := _spawn("dc_microphone", v, Vector3(0.0, 0.3, 0.5))
		await _frames(4)
		var s2 := other.get_node_or_null("Shell") as Node3D if other != null else null
		_ok(s2 != null and s2.scene_file_path.ends_with("microphone_%s.glb" % v), "mic: the %s variant wears its own model" % v)
		if other != null:
			other.queue_free()
	if not stage.is_empty():
		await _stills_loose(stage, mic, out, thumbs, "microphone")
	var pads := await _pads(has_dcpad)
	for pad: Node3D in pads:
		await _check_seated(pad, mic, 1, "mic")
		_ok(pad.call("seated_microphone") == mic, "mic: %s knows it carries a microphone" % pad.name)
		if not stage.is_empty() and not out.is_empty():
			await _stills_seated(stage, pad, mic, out, "microphone_" + str(pad.name).to_snake_case())
		var zone := pad.get_node_or_null("VmuSlot2") as XRToolsSnapZone
		if zone != null:
			zone.drop_object()
		await _frames(4)
		pad.queue_free()
	mic.visible = false


# ── stills ────────────────────────────────────────────────────────────────────

func _stage() -> Array:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.30, 0.32, 0.36)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.85, 0.9)
	env.environment.ambient_light_energy = 0.4
	add_child(env)
	var key := DirectionalLight3D.new()
	key.light_energy = 0.75
	add_child(key)
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.near = 0.005
	add_child(cam)
	cam.make_current()
	return [cam, key]


func _shot(stage: Array, from: Vector3, at: Vector3, path: String, up := Vector3.UP) -> void:
	var cam: Camera3D = stage[0]
	var key: DirectionalLight3D = stage[1]
	cam.look_at_from_position(from, at, up)
	key.global_basis = cam.global_basis * Basis.from_euler(Vector3(deg_to_rad(-26.0), deg_to_rad(28.0), 0.0))
	for hint in get_tree().root.find_children("*", "HeldHint", true, false):
		hint.call("hide_now")
	await _frames(30)
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if not path.is_empty():
		image.save_png(path)
		print("[dcslot] wrote %s" % path)


func _stills_loose(stage: Array, dev: RigidBody3D, out: String, thumbs: String, tag: String) -> void:
	var at := dev.global_position + Vector3(0.0, -0.005, 0.0)
	var keep := dev.transform
	if not out.is_empty():
		dev.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(-28.0)), dev.position)
		await _shot(stage, at + Vector3(0.0, 0.05, 0.24), at, out.path_join("%s_front.png" % tag))
		dev.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(152.0)), dev.position)
		await _shot(stage, at + Vector3(0.0, 0.05, 0.24), at, out.path_join("%s_back.png" % tag))
		dev.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(90.0)), dev.position)
		await _shot(stage, at + Vector3(0.0, 0.0, 0.24), at, out.path_join("%s_side.png" % tag))
	if not thumbs.is_empty():
		dev.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(-24.0)) * Basis(Vector3.RIGHT, deg_to_rad(-12.0)), dev.position)
		await _shot(stage, at + Vector3(0.0, 0.035, 0.22), at, thumbs.path_join("%s_thumb_front.png" % tag))
		dev.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(156.0)) * Basis(Vector3.RIGHT, deg_to_rad(12.0)), dev.position)
		await _shot(stage, at + Vector3(0.0, 0.035, 0.22), at, thumbs.path_join("%s_thumb_back.png" % tag))
	dev.transform = keep


## Seated, from above the pad's face, from its side along the socket edge, and from
## BEHIND (under and past the pad's back, where the pack's hump and the stem hang).
func _stills_seated(stage: Array, pad: Node3D, dev: Node3D, out: String, tag: String) -> void:
	var c := dev.global_position
	var up := pad.global_basis.y
	var away := -pad.global_basis.z               # out of the socket edge
	var side := pad.global_basis.x
	await _shot(stage, c + up * 0.20 + away * 0.10 - pad.global_basis.z * 0.0 + Vector3(0, 0, 0.12) * 0.0 - (pad.global_position - c) * 0.6,
		c, out.path_join("%s_above.png" % tag))
	await _shot(stage, c + side * 0.22 + up * 0.04, c, out.path_join("%s_side.png" % tag))
	await _shot(stage, c - up * 0.17 + away * 0.13, c, out.path_join("%s_behind.png" % tag))
	await _shot(stage, c + away * 0.24 + up * 0.08, c, out.path_join("%s_edge.png" % tag))
