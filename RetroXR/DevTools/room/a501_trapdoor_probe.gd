extends Node3D
## The A501 in an Amiga 500's trapdoor, worked with the desktop pointer (2026-12-16: "when i put the ram expansion
## in, i then can't take it out because of the desktop pointer ... I also can't put the cover back on"). The
## computer lies turned over on the floor, the way a player gets at its underside; the card is seated with the cover
## off. Casts InteractionResolver.resolve_desktop at the card from eye points above it (straight down and tilted 35
## deg four ways), presses as the desktop hand does (DesktopPickup._grab_target on what the ray resolved to), then
## seats the card again and puts the trapdoor cover back on OVER it, and presses again: the cover, not the card.
## Each leg photographs what the crosshair (the red cross, the image's middle) is on.
##
## Legs: the game's stand-in (amiga500_wedge) and the xenu.amiga500 pack's model when it is installed (its row
## id `xenu.amiga500:a500`; skipped otherwise). Windowed only:
##
##     godot --path RetroXR res://DevTools/room/a501_trapdoor_probe.tscn --resolution 640x480 --position 20,20 \
##         -- --out=<dir> [--tag=after] [--no-mods --mods=<zip,...>]
##
## `--mods=` mounts those packs in-process (amiga_core_probe's arrangement; with `--no-mods` the
## player's own stay out), so the pack leg runs on a given build. Each leg also photographs the
## bay empty (cover off), its header close (empty and with the card on it), and measures the
## card against the cover put back over it (the card's lid must clear the cover's inside face).

const SYSTEM := preload("res://Scenes/Objects/system.tscn")
const EXPANSION := preload("res://Scenes/Objects/expansion.tscn")
## Turned over: half a turn about the computer's long axis.
const OVER := Basis(Vector3.BACK, PI)

var _vp: SubViewport
var _cam: Camera3D
var _out := "user://a501_trapdoor_probe"
var _tag := "after"
var _fails := 0
var _grabber: Node3D
## The probe's desktop hand (DesktopPickup), from the last press.
var _hand: Node = null
var _mod_zips: PackedStringArray = []
var _mod_hooks: ModHooks = null


func _ready() -> void:
	get_tree().create_timer(240.0).timeout.connect(func(): print("[a501] timeout"); get_tree().quit(1))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--tag="):
			_tag = a.substr(6)
		elif a.begins_with("--mods="):
			_mod_zips = a.substr(7).split(",", false)
	if not _mod_zips.is_empty():
		_mount_mods()
	DirAccess.make_dir_recursive_absolute(_out)
	_stage()
	_grabber = Node3D.new()
	add_child(_grabber)
	await _frames(5)
	for model_id: String in ["amiga500_wedge", "xenu.amiga500:a500"]:
		if SystemModelRegistry.row_for(model_id).is_empty():
			print("[a501] %s is not installed; its leg is skipped" % model_id)
			continue
		await _leg(model_id)
		await _clear()
	print("[a501] ---- %d failed ----" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)


func _leg(model_id: String) -> void:
	var short := model_id.get_slice(":", 0).replace(".", "_")
	var sys := SYSTEM.instantiate() as RetroSystem
	sys.systemid = "amiga"
	sys.model_id = model_id
	sys.freeze = true
	sys.transform = Transform3D(OVER, Vector3(0, 0.09, 0))
	add_child(sys)
	sys.add_to_group("spawned")
	await _frames(25)
	print("[a501] %s wears %s" % [model_id, sys.get_model().get_script().resource_path.get_file()])
	var card := EXPANSION.instantiate() as RetroExpansion
	card.expansion_id = "amiga_a501"
	card.freeze = true
	card.position = Vector3(0.6, 0.05, 0.0)
	add_child(card)
	card.add_to_group("spawned")
	await _frames(10)
	var trap := sys.get_node(SystemExpansions.unit_socket_name("amiga_trapdoor")) as XRToolsSnapZone
	var slot := sys.get_model().port_cover_slot("amiga_trapdoor")
	var cover := slot.picked_up_object as PortCover
	_check(trap != null and cover != null, "%s: the trapdoor socket and its cover" % short)
	if trap == null or cover == null:
		return
	slot.drop_object()
	cover.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.01, 0.25))
	cover.freeze = true
	await _frames(3)
	var bay := sys.get_model().get_node_or_null("TrapdoorBay") as Node3D
	print("[a501] %s: TrapdoorBay %s" % [short, "absent" if bay == null else ("shown" if bay.is_visible_in_tree() else "hidden")])
	if model_id != "amiga500_wedge":
		_check(bay == null or not bay.is_visible_in_tree(), "%s: no stand-in bay drawn under the pack's model" % short)
	var mid := sys.to_global(Vector3(96.4, 11.0, 66.35) * 0.001)
	var head := sys.to_global(Vector3(12.2, 12.0, 66.3) * 0.001)
	_look(mid + (sys.global_basis * Vector3(0.10, -0.40, 0.10)), mid)
	await _shot("%s_%s_0_bay_empty" % [_tag, short])
	_look(head + (sys.global_basis * Vector3(0.075, -0.05, 0.06)), head)
	await _shot("%s_%s_0b_header" % [_tag, short])
	_look(head + (sys.global_basis * Vector3(0.05, -0.022, -0.012)), head + sys.global_basis * Vector3(0.0, 0.0, -0.012))
	await _shot("%s_%s_0c_header_pins" % [_tag, short])
	trap.pick_up_object(card)
	await _frames(10)
	_check(trap.picked_up_object == card, "%s: the A501 seated in the trapdoor, cover off" % short)
	var span := _local_box(sys, card)
	print("[a501] %s: the seated card spans x %.1f..%.1f y %.1f..%.1f z %.1f..%.1f mm" % [short,
		span.position.x * 1000.0, span.end.x * 1000.0, span.position.y * 1000.0, span.end.y * 1000.0,
		span.position.z * 1000.0, span.end.z * 1000.0])
	_look(head + (sys.global_basis * Vector3(0.075, -0.05, 0.06)), head)
	await _shot("%s_%s_1c_header_card" % [_tag, short])
	var aim := _drawn(card).get_center()
	var eyes := _eyes(aim, Vector3.UP)
	var hit := 0
	for eye: Vector3 in eyes:
		var t := InteractionResolver.resolve_desktop(get_world_3d().direct_space_state, eye, aim + (aim - eye).normalized() * 0.3, _grabber)
		var on := t.action_node == trap
		hit += int(on)
		if not on:
			print("[a501]   from %s the ray gives %s (%s)" % [eye - aim, _path(t.action_node), t.kind])
	_check(hit == eyes.size(), "%s: the card under the crosshair from every eye (%d/%d)" % [short, hit, eyes.size()])
	# The view as the player has it, the crosshair on the card.
	_look(eyes[3], aim)
	await _shot("%s_%s_1_card_in" % [_tag, short])
	card.set_meta(&"a501_want", true)
	var took := await _desk_grab(short, eyes[3], aim)
	_check(took, "%s: a click takes the card out into the desktop hand" % short)
	# Back in, and the cover back on over it.
	var holder := card.get_picked_up_by() if card.is_picked_up() else null
	if holder != null and holder != trap:
		if is_instance_valid(_hand):
			_hand.call("_drop")
		await _frames(3)
		if card.is_picked_up() and card.get_picked_up_by() != trap:
			card.let_go(holder, Vector3.ZERO, Vector3.ZERO)
	await _frames(5)
	card.freeze = false
	trap.pick_up_object(card)
	await _frames(8)
	_check(trap.picked_up_object == card and slot.enabled, "%s: card in, the cover slot still takes the cover (slot %s)"
		% [short, "open" if slot.enabled else "shut"])
	cover.freeze = false
	if slot.enabled:
		slot.pick_up_object(cover)
	await _frames(8)
	_check(slot.picked_up_object == cover and trap.picked_up_object == card and not trap.can_pick_up(_grabber),
		"%s: the cover on over the card; the card stays in, not to be pulled through the cover" % short)
	var t2 := InteractionResolver.resolve_desktop(get_world_3d().direct_space_state, eyes[0], aim + Vector3.DOWN * 0.3, _grabber)
	_check(t2.action_node == slot, "%s: the crosshair on the trapdoor is the cover (%s)" % [short, _path(t2.action_node)])
	_look(eyes[3], aim)
	await _shot("%s_%s_2_cover_on" % [_tag, short])
	# The card's lid (its lowest point in the computer's frame) against the cover's inside face.
	var lid := _local_box(sys, card).position.y
	var inside := _local_box(sys, cover).end.y
	print("[a501] %s: card lid at %.2f mm, the cover's inside face at %.2f mm" % [short, lid * 1000.0, inside * 1000.0])
	_check(lid >= inside - 0.00002, "%s: the card clears the cover put back over it (%.2f mm)" % [short, (lid - inside) * 1000.0])


## Press on `aim` from `eye` as the desktop hand does (desktop_reach_probe's): resolve, then _grab_target.
func _desk_grab(what: String, eye: Vector3, aim: Vector3) -> bool:
	var t := InteractionResolver.resolve_desktop(get_world_3d().direct_space_state, eye, aim + (aim - eye).normalized() * 0.3, _grabber)
	var rig := Node3D.new()
	add_child(rig)
	rig.add_to_group("spawned")
	rig.look_at_from_position(eye, aim)
	var hand := Node3D.new()
	hand.set_script(load("res://Scripts/Desktop/desktop_pickup.gd"))
	rig.add_child(hand)
	_hand = hand
	await _frames(2)
	if t == null or not t.can_grab:
		print("[a501]   %s: the press finds nothing to grab" % what)
		return false
	var want := InteractionResolver.held_pickable(t.action_node as XRToolsSnapZone) if t.action_node is XRToolsSnapZone \
		else t.action_node as XRToolsPickable
	var was := want.global_position if want != null else Vector3.ZERO
	hand.call("_grab_target", t.action_node)
	await _frames(20)
	var ok := want != null and want.has_meta(&"a501_want") and want.is_picked_up() \
		and want.get_picked_up_by() != null and want.get_picked_up_by().is_in_group("desktop_hand")
	print("[a501]   %s: the press took %s into the hand" % [what, _path(want)])
	if ok:
		# Past its socket's reach, or the socket draws it in the seat (the zone's preview).
		rig.global_position += Vector3(0.0, 0.3, 0.0)
		await _frames(45)
		print("[a501]   %s: carried %.0f mm out of the bay" % [what, want.global_position.distance_to(was) * 1000.0])
		_look(was + Vector3(0.0, 0.55, 0.55), was + Vector3(0.0, 0.15, 0.0))
		await _shot("%s_%s_1b_card_taken" % [_tag, what])
	_check(not ok or want.global_position.distance_to(was) > 0.1, "%s: and out of the bay" % what)
	return ok


func _eyes(aim: Vector3, out: Vector3) -> Array:
	var side := Vector3.RIGHT
	var up := side.cross(out).normalized()
	var eyes := [aim + out * 0.45]
	for axis: Vector3 in [side, -side, up, -up]:
		eyes.append(aim + out.rotated(axis.cross(out).normalized(), deg_to_rad(35.0)) * 0.45)
	return eyes


func _look(eye: Vector3, aim: Vector3) -> void:
	_cam.look_at_from_position(eye, aim, Vector3.FORWARD if absf((aim - eye).normalized().y) > 0.95 else Vector3.UP)


func _path(n: Node) -> String:
	if n == null:
		return "-"
	var parts: Array[String] = []
	var x := n
	while x != null and x != self and parts.size() < 3:
		parts.push_front(str(x.name))
		x = x.get_parent()
	return "/".join(parts)


func _drawn(node: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for m in node.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		var box := mi.global_transform * mi.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out if not first else AABB(node.global_position, Vector3.ZERO)


## `node`'s drawn bounds in `frame`'s own frame.
func _local_box(frame: Node3D, node: Node3D) -> AABB:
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


## Each --mods pack mounted with its members and registered as ModManager does (amiga_core_probe's).
func _mount_mods() -> void:
	_mod_hooks = ModHooks.new(get_tree())
	for zip: String in _mod_zips:
		var path := zip.replace("\\", "/")
		if not ProjectSettings.load_resource_pack(path, false):
			_check(false, "the pack %s mounts" % path)
			continue
		var top := path.get_file().get_basename()
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://mods/%s/mod.json" % top))
		if not data is Dictionary:
			_check(false, "%s carries res://mods/%s/mod.json" % [path.get_file(), top])
			continue
		var ids: Array[String] = []
		for m: String in ModManifest.parse(data as Dictionary).members:
			ids.append(m)
		ids.append(top)
		for id in ids:
			ModUids.register(id)
			var md: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://mods/%s/mod.json" % id))
			if not md is Dictionary:
				continue
			var manifest := ModManifest.parse(md as Dictionary)
			if manifest.entry.is_empty():
				continue
			var api := ModApi.new(manifest, _mod_hooks)
			((load(manifest.entry) as GDScript).new() as RetroMod).register(api)
			print("[a501] mod %s registered%s" % [id, "" if not api.failed() else " FAILED " + "; ".join(api.problems())])


func _clear() -> void:
	for n in get_tree().get_nodes_in_group("spawned"):
		n.queue_free()
	await _frames(6)


func _stage() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.3, 0.31, 0.33)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.62)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, -30, 0)
	sun.light_energy = 1.8
	sun.shadow_enabled = true
	add_child(sun)
	var floor_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4, 0.02, 4)
	col.shape = box
	floor_body.add_child(col)
	floor_body.position = Vector3(0, -0.01, 0)
	add_child(floor_body)
	_vp = SubViewport.new()
	_vp.size = Vector2i(640, 480)
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	_cam = Camera3D.new()
	_cam.fov = 40
	_cam.near = 0.005
	_vp.add_child(_cam)


func _check(ok: bool, what: String) -> void:
	print("[a501] %s: %s" % ["OK" if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _frames(k: int) -> void:
	for i in k:
		await get_tree().process_frame


## The frame with the crosshair drawn at its middle (the desktop's is the screen's middle).
func _shot(shot_name: String) -> void:
	await _frames(8)
	var img := _vp.get_texture().get_image()
	var c := Vector2i(img.get_width() / 2, img.get_height() / 2)
	for d in range(-9, 10):
		for w in range(-1, 2):
			if absi(d) > 2:
				img.set_pixel(c.x + d, c.y + w, Color.RED)
				img.set_pixel(c.x + w, c.y + d, Color.RED)
	var path := _out.path_join(shot_name + ".png")
	img.save_png(path)
	print("[a501] wrote ", path)
