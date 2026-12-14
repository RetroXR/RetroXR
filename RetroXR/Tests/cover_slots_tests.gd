## CoverSlots self-tests -- removable covers on any object, headless.
##
##     "$godot" --headless --path RetroXR res://Tests/cover_slots_tests.tscn
##     "$godot" --headless --path RetroXR res://Tests/cover_slots_tests.tscn -- --only=restore
##
## Exits 0 when everything passes, 1 otherwise.
##
## A mod gives an object that is not a console (here the game's Rumble Pak, whose
## battery door xenu.n64paks makes one) a slot for a PortCover. Covered: a fresh
## object gets its cover, once; the cover's pointer target is its own box while
## it is seated and the loose cover's margin once it is off; a save records each
## slot's cover or null; and a load gives back the cover that was on, leaves off
## the one that was off, and gives a cover to a slot a save from before covers
## never named -- whether the slot is built as the object enters the room (a mod's
## hook) or after the restore's second pass (a shell that loads late).
extends "res://Tests/test_suite.gd"

const PAK_SCENE := preload("res://Scenes/Objects/controllers/n64/rumble_pak.tscn")
const SOCKET := "test_battery"
const SIZE := Vector3(0.056, 0.0015, 0.035)
const SEAT := Transform3D(Basis.IDENTITY, Vector3(0.0, -0.012, 0.01))

var _only := ""
## Set while a test wants every Rumble Pak that enters the tree to get its slot
## at once, as a mod's hook would build it.
var _build_on_enter := false


func _ready() -> void:
	suite_tag = "covers"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
	get_tree().create_timer(60.0).timeout.connect(func() -> void:
		print("[covers] TIMEOUT")
		get_tree().quit(1))
	get_tree().node_added.connect(_on_node_added)
	if _want("fresh"):
		await _test_fresh()
	if _want("preview"):
		await _test_preview()
	if _want("pointer"):
		await _test_pointer()
	if _want("save"):
		await _test_save()
	if _want("restore"):
		await _test_restore(true)
		await _test_restore(false)
	if _want("shell"):
		await _test_shell_cover()
	if _want("reach"):
		_test_reach()
	if _want("grip"):
		await _test_grip()
	if _want("ray"):
		await _test_ray()
	_finish()


## The desktop ray takes off a cover laid flush in an object whose grab and pointer boxes stand proud of it (a mod's
## shell: the TurboExpress's battery cover 12-15 mm under its body box, the Saturn's battery door 5; neither could be
## pointed at, 2026-12-14). From in front of its face it is the cover's slot; through the object from behind, and
## past InteractionResolver.COVER_DEPTH, it is the object.
func _test_ray() -> void:
	var host := RigidBody3D.new()
	host.set_script(load("res://addons/godot-xr-tools/objects/pickable.gd"))
	host.freeze = true
	host.collision_layer = 1 << 2
	add_child(host)
	host.add_to_group("spawned")
	host.global_position = Vector3(5.0, 1.0, 0.0)
	# The body box stands 12 mm over the cover's face, its pointer box 6 mm (the TurboExpress's figures).
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.1, 0.03, 0.1)
	col.shape = box
	host.add_child(col)
	var area := Area3D.new()
	area.name = "PointerArea"
	area.collision_layer = 1 << 20
	var acol := CollisionShape3D.new()
	var abox := BoxShape3D.new()
	abox.size = Vector3(0.1, 0.018, 0.1)
	acol.shape = abox
	area.add_child(acol)
	host.add_child(area)
	var face_at := 0.015 - 0.012
	var zone := CoverSlots.on(host).build(SOCKET, host,
		Transform3D(Basis.IDENTITY, Vector3(0.0, face_at - SIZE.y * 0.5, 0.0)), SIZE)
	var deep := CoverSlots.on(host).build("test_deep", host,
		Transform3D(Basis.IDENTITY, Vector3(0.03, 0.015 - 0.025 - SIZE.y * 0.5, 0.0)), Vector3(0.02, SIZE.y, 0.02))
	await _wait(3)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var cover := zone.picked_up_object as PortCover
	_ok(cover != null and deep.picked_up_object != null, "ray/ both covers are on")
	if cover == null:
		await _clear()
		return
	var grabber := Node3D.new()
	add_child(grabber)
	var space := get_viewport().world_3d.direct_space_state
	var aim := zone.global_position
	var took := func(from: Vector3, to: Vector3) -> Node3D:
		var t := InteractionResolver.resolve_desktop(space, from, to + (to - from).normalized() * 0.2, grabber)
		return t.action_node
	_ok(took.call(aim + Vector3(0, 0.4, 0), aim) == zone, "ray/ straight at its face, the ray takes the cover off")
	_ok(took.call(aim + Vector3(0.2, 0.3, 0.1), aim) == zone, "ray/ and from an angle")
	_ok(took.call(aim + Vector3(0, -0.4, 0), aim) == host, "ray/ through the object from behind (16 mm of it), the object")
	var deep_aim := deep.global_position
	_ok(took.call(deep_aim + Vector3(0, 0.4, 0), deep_aim) == host,
		"ray/ a cover 25 mm under the box is the object's, not reached through it")
	grabber.queue_free()
	await _clear()


## A grip takes a seated cover off from anywhere over it, not only a fist on its middle (the Wii Remote's cover came
## off to almost nothing, 2026-11-24): over its middle, its corner, its far end; not beside it, nor from behind it,
## which is the object. Loose, the reach out of its face is the short one.
func _test_grip() -> void:
	var pak := _pak()
	var zone := _build(pak)
	await _wait(3)
	var at := zone.global_transform
	var face := SIZE.y * 0.5
	var p := func(x: float, y: float, z: float) -> Vector3: return at * Vector3(x, y, z)
	_ok(zone.reaches(p.call(0.0, face + 0.015, 0.0)) >= 0.0, "grip/ 1.5 cm over the middle takes the cover")
	_ok(zone.reaches(p.call(SIZE.x * 0.45, face + 0.015, SIZE.z * 0.45)) >= 0.0,
		"grip/ and over a corner (%.0f mm from the middle; the old ball was 25)" % ((Vector2(SIZE.x, SIZE.z) * 0.45).length() * 1000.0))
	_ok(zone.reaches(p.call(0.0, 0.0, 0.0)) >= 0.0, "grip/ and in the cover itself")
	_ok(zone.reaches(p.call(SIZE.x * 0.5 + 0.03, face + 0.01, 0.0)) < 0.0, "grip/ not 3 cm beside it")
	_ok(zone.reaches(p.call(0.0, -face - 0.005, 0.0)) < 0.0, "grip/ nor behind it: that is the object")
	_ok(zone.reaches(p.call(0.0, face + 0.04, 0.0)) < 0.0, "grip/ loose, not 4 cm out of its face")
	_ok(is_equal_approx(zone.reach_box.end.y, face + CoverSlots.HAND_REACH_OUT_HELD),
		"grip/ the box goes out to the held reach", str(zone.reach_box))
	var near_middle := zone.reaches(p.call(0.0, face + 0.01, 0.0))
	var near_end := zone.reaches(p.call(SIZE.x * 0.45, face + 0.01, 0.0))
	_ok(is_equal_approx(near_middle, near_end), "grip/ nearness is to the cover, not its middle",
		"%f vs %f" % [near_middle, near_end])
	var big := CoverSlots.make_zone("BigCoverSlot", "none", 0.025, pak)
	CoverSlots.set_hand_reach(big, Vector3(0.385, 0.003, 0.46))
	_ok(big.reach_box.size == Vector3.ZERO, "grip/ a cabinet's back panel keeps the ball")
	big.queue_free()
	await _clear()


## A held cover snaps back from its own size's reach, capped: a cabinet's back panel not from a third of a meter.
func _test_reach() -> void:
	var small := PortCover.new()
	small.size = Vector3(0.05, 0.004, 0.03)
	var panel := PortCover.new()
	panel.size = Vector3(0.385, 0.003, 0.46)
	_ok(is_equal_approx(small.preview_radius(), small.size.length() * 0.5), "reach: a small cover's reach is its half-diagonal")
	_ok(panel.preview_radius() <= PortCover.PREVIEW_RADIUS_MAX, "reach: a cabinet's back panel reaches %.3f m, not %.3f" % [
		panel.preview_radius(), panel.size.length() * 0.5])
	small.free()
	panel.free()


func _want(group: String) -> bool:
	return _only.is_empty() or _only == group


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _on_node_added(node: Node) -> void:
	if _build_on_enter and node.scene_file_path == PAK_SCENE.resource_path:
		_build(node as Node3D)


func _build(pak: Node3D) -> XRToolsSnapZone:
	return CoverSlots.on(pak).build(SOCKET, pak, SEAT, SIZE)


func _pak() -> Node3D:
	var pak := PAK_SCENE.instantiate() as Node3D
	add_child(pak)
	pak.add_to_group("spawned")
	return pak


func _covers() -> Array[Node]:
	return get_tree().get_nodes_in_group(PortCover.GROUP)


func _clear() -> void:
	for n in get_tree().get_nodes_in_group("spawned"):
		n.queue_free()
	for n in _covers():
		n.queue_free()
	await _wait(3)


func _test_preview() -> void:
	var baker := MenuThumbBaker.new()
	add_child(baker)
	baker._ensure_stage()
	var pak := PAK_SCENE.instantiate() as Node3D
	baker._stage.add_child(pak)
	var zone := _build(pak)
	await _wait(3)
	var cover := zone.picked_up_object as PortCover
	_ok(cover != null, "preview/ the battery cover is seated")
	if cover != null:
		_ok(cover.get_parent() == zone and not cover.is_in_group("spawned"),
			"preview/ the cover belongs to the preview and is excluded from room saves")
		var mesh := cover.get_node("Mesh") as MeshInstance3D
		var copy := MenuThumbBaker.make_twin(pak)
		var found := false
		for part: MeshInstance3D in copy.find_children("*", "MeshInstance3D", true, false):
			if part.mesh == mesh.mesh:
				found = part.transform.is_equal_approx(pak.global_transform.affine_inverse() * zone.global_transform)
		_ok(found, "preview/ the saved copy includes the cover mesh at its seat")
		copy.free()
	baker.queue_free()
	await _wait(3)
	_ok(not is_instance_valid(cover), "preview/ removing the preview also frees its cover")


func _test_fresh() -> void:
	var pak := _pak()
	var zone := _build(pak)
	await _wait(3)
	var cover := zone.picked_up_object as PortCover
	_ok(cover != null, "fresh/ a fresh object's slot gets its cover")
	if cover != null:
		_ok(cover.socket_id == SOCKET and cover.size.is_equal_approx(SIZE), "fresh/ for its socket, at its size")
		_ok(cover.is_in_group(PortCover.group_for(SOCKET)), "fresh/ in the group its slot takes")
		_ok(cover.is_in_group("spawned"), "fresh/ and saved as a thing of its own")
		_ok(cover.global_transform.origin.is_equal_approx(zone.global_transform.origin), "fresh/ where the slot is")
	_ok(_build(pak) == zone, "fresh/ building the slot again gives the same slot")
	await _wait(3)
	_ok(_covers().size() == 1, "fresh/ and no second cover", str(_covers().size()))
	_ok(CoverSlots.of(pak).is_on(SOCKET) and CoverSlots.of(pak).sockets() == [SOCKET], "fresh/ the slot says its cover is on")
	await _clear()


func _test_pointer() -> void:
	var pak := _pak()
	var zone := _build(pak)
	await _wait(3)
	var cover := zone.picked_up_object as PortCover
	if cover == null:
		_ok(false, "pointer/ a cover to test")
		return
	var target := cover.get_node("PointerArea/CollisionShape3D") as CollisionShape3D
	_ok(((target.shape as BoxShape3D).size - SIZE).is_equal_approx(CoverSlots.SEATED_POINTER_MARGIN),
		"pointer/ seated, a cover is pointed at by its own box", str((target.shape as BoxShape3D).size))
	zone.drop_object()
	await _wait(3)
	_ok(((target.shape as BoxShape3D).size - SIZE).is_equal_approx(PortCover.POINTER_MARGIN),
		"pointer/ off, by the loose cover's margin", str((target.shape as BoxShape3D).size))
	_ok(not CoverSlots.of(pak).is_on(SOCKET), "pointer/ and its slot says it is off")
	zone.pick_up_object(cover)
	await _wait(3)
	_ok(((target.shape as BoxShape3D).size - SIZE).is_equal_approx(CoverSlots.SEATED_POINTER_MARGIN),
		"pointer/ put back, its own box again")
	await _clear()


func _test_save() -> void:
	var pak := _pak()
	var zone := _build(pak)
	await _wait(3)
	var cover := zone.picked_up_object as PortCover
	var sp := ScenePersistence.new()
	var rec: Dictionary = sp.serialize_node(pak, 1, {cover: 7})
	_ok(rec.get("cover_slots") == {SOCKET: 7}, "save/ the object's record names the cover on it", str(rec.get("cover_slots")))
	zone.drop_object()
	await _wait(2)
	rec = sp.serialize_node(pak, 1, {cover: 7})
	_ok(rec.get("cover_slots") == {SOCKET: null}, "save/ and null for one that is off", str(rec.get("cover_slots")))
	var plain := _pak()
	_ok(not sp.serialize_node(plain, 2, {}).has("cover_slots"), "save/ an object with no slot saves as it did")
	var ids := {1: true, 7: true}
	var base := {"id": 1, "type": "rumble_pak", "position": [0, 0, 0], "rotation": [0, 0, 0]}
	_ok(ScenePersistence._entry_validation_error(base.merged({"cover_slots": {SOCKET: 7}}), ids).is_empty(),
		"save/ a record naming its cover is valid")
	_ok(not ScenePersistence._entry_validation_error(base.merged({"cover_slots": [7]}), ids).is_empty(),
		"save/ covers that are not by socket are refused")
	_ok(not ScenePersistence._entry_validation_error(base.merged({"cover_slots": {SOCKET: 9}}), ids).is_empty(),
		"save/ and a cover that is not in the save")
	await _clear()


## `early`: the slot is built as the object enters the room (a mod's hook), before
## the save's second pass; otherwise after it (a shell that loads late).
func _test_restore(early: bool) -> void:
	var tag := "restore/%s " % ("hook" if early else "late")
	var sp := ScenePersistence.new()
	var pak_rec := {"id": 1, "type": "rumble_pak", "position": [0.3, 0.5, 0.0], "rotation": [0, 0, 0]}
	var cover_rec := {"id": 7, "type": "port_cover", "position": [0.6, 0.5, 0.0], "rotation": [0, 0, 0],
		"cover_socket": SOCKET, "cover_size": [SIZE.x, SIZE.y, SIZE.z], "model_variant": ""}
	for case: Array in [["on", {SOCKET: 7}, true], ["off", {SOCKET: null}, false], ["old", null, true]]:
		var rec := pak_rec.duplicate(true)
		if case[1] != null:
			rec["cover_slots"] = case[1]
		var objects: Array = [rec]
		if case[0] != "old":
			objects.append(cover_rec.duplicate(true))
		_build_on_enter = early
		# Through JSON, as a save is: ids come back as floats.
		var spawned := sp.instantiate_objects(self, JSON.parse_string(JSON.stringify(objects)))
		_build_on_enter = false
		var pak := spawned.get(1) as Node3D
		if pak == null:
			_ok(false, tag + case[0] + ": the pak comes back")
			continue
		if not early:
			await _wait(2)
			_build(pak)
		await _wait(4)
		var zone := CoverSlots.of(pak).slot(SOCKET) if CoverSlots.of(pak) != null else null
		var on := zone != null and zone.has_snapped_object()
		_ok(on == case[2], tag + "%s: the cover is %s" % [case[0], "on" if case[2] else "off"])
		_ok(_covers().size() == 1, tag + "%s: one cover in the room, no second" % case[0], str(_covers().size()))
		if case[0] == "on" and on:
			_ok(zone.picked_up_object == spawned.get(7), tag + "on: and it is the saved cover")
		await _clear()


## A shell's own cover, as a mod makes one: a mesh of the model, on the back
## (-Z) of a shell nested in the object. Its slot goes round the part's bounds,
## turned so the cover's +Y is out of the shell; the part is hidden; and a cover
## dressed in a copy of the part (wear) draws it exactly where the shell had it.
func _test_shell_cover() -> void:
	var pak := _pak()
	var shell := Node3D.new()
	shell.position = Vector3(0.01, 0.02, 0.0)
	pak.add_child(shell)
	var make_part := func() -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.05, 0.03, 0.002)
		mi.mesh = bm
		mi.position = Vector3(0.0, -0.01, -0.012)
		return mi
	var part: MeshInstance3D = make_part.call()
	shell.add_child(part)
	var zone := CoverSlots.shell_cover(part, SOCKET, Vector3(0, 0, -1))
	_ok(zone != null and zone.get_parent() == shell, "shell/ the slot is built beside the part")
	_ok(not part.visible, "shell/ and the shell's own part is hidden")
	if zone == null:
		return
	_ok(zone.transform.origin.is_equal_approx(part.position), "shell/ at the part's middle")
	_ok(zone.transform.basis.y.is_equal_approx(Vector3(0, 0, -1)), "shell/ its +Y out of the shell")
	await _wait(3)
	var cover := zone.picked_up_object as PortCover
	_ok(cover != null and cover.size.is_equal_approx(Vector3(0.05, 0.002, 0.03)),
		"shell/ its cover is the part's box, thin along +Y", str(cover.size if cover != null else null))
	if cover == null:
		await _clear()
		return
	# the dress hook's copy: the same part, in a copy of the shell
	var copy := Node3D.new()
	var twin: MeshInstance3D = make_part.call()
	copy.add_child(twin)
	CoverSlots.wear(cover, twin, Vector3(0, 0, -1))
	copy.free()
	await _wait(3)
	var drawn := cover.get_node_or_null("Shell") as Node3D
	var worn := drawn.get_child(0) as MeshInstance3D if drawn != null and drawn.get_child_count() > 0 else null
	_ok(worn != null and worn.visible and not (cover.get_node("Mesh") as Node3D).visible,
		"shell/ the cover wears the part, not its plain block")
	if worn != null:
		_ok(worn.global_transform.origin.is_equal_approx(part.global_transform.origin)
			and worn.global_basis.is_equal_approx(part.global_basis),
			"shell/ drawn exactly where the shell's part was", str(worn.global_transform.origin))
	await _clear()
