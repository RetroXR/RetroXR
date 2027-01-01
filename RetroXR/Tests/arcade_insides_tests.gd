## Arcade insides self-tests — what stands inside a shut cabinet is not drawn (ArcadeInsides).
##
##     "$godot" --headless --path RetroXR res://Tests/arcade_insides_tests.tscn [-- --only=box]
##
## No ROM, core or headset. What is hidden is hidden at the rendering server, so it is asked of the server: its cull
## (`RenderingServer.instances_cull_aabb`) leaves out what it does not draw.
##
## Groups (a pass here that cannot go red is not a pass):
##   sealed/  the rule itself, on hand-built walls: shut in, a hole, the floor, a part's own mesh, a wall seen through
##   box/     a cabinet of six walls and a door: what is hidden, and each thing that puts it back
##   join/    a shut box drawn in a few pieces (ArcadeJoin), and each thing that brings its own parts back
##   real/    the Morphing Arcade Cabinet: its board bay goes when shut, comes back with the door and with a new shape
extends "res://Tests/test_suite.gd"

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")

var _only := ""


func _ready() -> void:
	suite_tag = "insides"
	print("[insides] begins")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[insides] TIMED OUT")
		get_tree().quit(1))
	if _only.is_empty() or _only == "sealed":
		_group_sealed()
	if _only.is_empty() or _only == "box":
		await _group_box()
	if _only.is_empty() or _only == "join":
		await _group_join()
	if _only.is_empty() or _only == "real":
		await _group_real()
	_finish()


# --- sealed --------------------------------------------------------------------

func _wall(id: int, size: Vector3, at: Vector3) -> Dictionary:
	var bm := BoxMesh.new()
	bm.size = size
	var tree := TriangleMesh.new()
	tree.create_from_faces(bm.get_faces())
	return {"id": id, "to": Transform3D(Basis.IDENTITY, -at), "box": AABB(at - size * 0.5, size), "tree": tree}


## Walls of a metre's box standing on the floor: back, left, right, top, front.
func _room() -> Array:
	return [_wall(1, Vector3(1, 1, 0.02), Vector3(0, 0.5, -0.5)), _wall(2, Vector3(0.02, 1, 1), Vector3(-0.5, 0.5, 0)),
		_wall(3, Vector3(0.02, 1, 1), Vector3(0.5, 0.5, 0)), _wall(4, Vector3(1.02, 0.02, 1.02), Vector3(0, 1, 0)),
		_wall(5, Vector3(1.02, 1, 0.02), Vector3(0, 0.5, 0.5))]


func _group_sealed() -> void:
	var ground := AABB(Vector3(-0.51, 0, -0.51), Vector3(1.02, 1.01, 1.02))
	var mid := PackedVector3Array([Vector3(0, 0.4, 0)])
	var walls := _room()
	_ok(ArcadeInsides.sealed(mid, walls, 99, ground), "sealed: a point in a shut box with no bottom, standing on the floor, is sealed")
	_ok(not ArcadeInsides.sealed(mid, walls.slice(0, 4), 99, ground), "sealed: with the front off it is not")
	_ok(not ArcadeInsides.sealed(mid, walls, 5, ground), "sealed: a part's own mesh does not hide it")
	_ok(not ArcadeInsides.sealed(PackedVector3Array([Vector3(0, 0.4, 0), Vector3(0, 0.4, 0.7)]), walls, 99, ground),
		"sealed: a part with one end through the front is not")
	var up := AABB(Vector3(-0.51, -0.5, -0.51), Vector3(1.02, 1.51, 1.02))
	_ok(not ArcadeInsides.sealed(mid, walls, 99, up), "sealed: a box off the floor is open underneath")


# --- box -----------------------------------------------------------------------

func _slab(root: Node3D, node_name: String, size: Vector3, at: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.position = at
	root.add_child(m)
	_bound(m)
	return m


## The headless server knows no mesh's bounds: it is told them.
func _bound(m: MeshInstance3D) -> void:
	if m.mesh != null and not m is VerletRope:
		m.custom_aabb = m.mesh.get_aabb()


func _drawn(g: GeometryInstance3D) -> bool:
	var box := (g.global_transform * g.get_aabb()).grow(0.01)
	return RenderingServer.instances_cull_aabb(box, g.get_world_3d().scenario).has(g.get_instance_id())


## Waits for the insides to be out of the picture (or for `seconds`).
func _settle(it: ArcadeInsides, seconds := 6.0) -> bool:
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		if not it.hidden_now().is_empty():
			return true
		await get_tree().process_frame
	return false


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _group_box() -> void:
	var host := Node3D.new()
	host.name = "Machine"
	add_child(host)
	var cab := Node3D.new()
	cab.name = "Box"
	host.add_child(cab)
	_slab(cab, "Back", Vector3(1, 1, 0.02), Vector3(0, 0.5, -0.5))
	_slab(cab, "Left", Vector3(0.02, 1, 1), Vector3(-0.5, 0.5, 0))
	_slab(cab, "Right", Vector3(0.02, 1, 1), Vector3(0.5, 0.5, 0))
	_slab(cab, "Top", Vector3(1.02, 0.02, 1.02), Vector3(0, 1, 0))
	# A hinge turns about its parent's X: a frame whose X is the upright.
	var frame := Node3D.new()
	frame.name = "DoorAxis"
	frame.transform = Transform3D(Basis(Vector3(0, 0, 1), PI / 2), Vector3(-0.51, 0, 0.5))
	cab.add_child(frame)
	var pivot := Node3D.new()
	pivot.name = "DoorPivot"
	frame.add_child(pivot)
	var door := _slab(pivot, "Door", Vector3(1.02, 1, 0.02), Vector3.ZERO)
	door.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.5, 0.5))
	var hinge := VRHinge.new()
	hinge.name = "DoorGrab"
	hinge.target = pivot
	hinge.min_deg = -100.0
	hinge.max_deg = 0.0
	cab.add_child(hinge)
	var board := _slab(host, "Board", Vector3(0.3, 0.05, 0.3), Vector3(0, 0.3, 0))
	var cord := _slab(host, "Cord", Vector3(0.02, 0.02, 0.8), Vector3(0.2, 0.3, -0.4))
	var near := _slab(host, "Beside", Vector3(0.1, 0.1, 0.1), Vector3(0.6, 0.3, 0))
	var shadow := _slab(host, "Shadow", Vector3(0.9, 0.9, 0.9), Vector3(0, 0.5, 0))
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	await get_tree().process_frame
	_ok(_drawn(board), "box: the server is asked and says the board is drawn, before anything is hidden")
	var it := ArcadeInsides.on(cab)
	_ok(await _settle(it), "box: a shut box takes something out of the picture")
	_ok(not _drawn(board) and it.hidden_now().has(board), "box: the board inside is not drawn")
	_ok(board.visible and board.is_visible_in_tree(), "box: and its node still says visible")
	_ok(_drawn(cord) and _drawn(near), "box: a cord out through the back and a thing beside it still are")
	_ok(_drawn(door) and it.hidden_now().size() == 1, "box: nor is any wall hidden (%s)" % [it.hidden_now()])
	_ok(_drawn(shadow), "box: nor the cabinet's own shadow")

	hinge.set_rotation_deg_remote(-20.0)
	_ok(_drawn(board), "box: a door that opens puts it back at once")
	await _seconds(1.8)
	_ok(_drawn(board), "box: and it stays for as long as the door is open")
	hinge.set_rotation_deg_no_signal(0.0)
	_ok(await _settle(it), "box: shut again, it goes again")

	hinge.set_rotation_deg_no_signal(-20.0)
	await _seconds(0.5)
	_ok(_drawn(board), "box: a door posed with no signal (a save) is noticed within half a second")
	hinge.set_rotation_deg_no_signal(0.0)
	await _settle(it)

	host.position.x = 0.5
	await _seconds(0.4)
	_ok(_drawn(board), "box: a cabinet that is carried shows it")
	await _settle(it)
	board.position.y += 0.1
	await _seconds(0.4)
	_ok(_drawn(board), "box: a board that is moved inside is drawn")
	_ok(await _settle(it) and not _drawn(board), "box: and goes again where it comes to rest")

	var coin := _slab(host, "Coin", Vector3(0.03, 0.03, 0.03), Vector3(0.1, 0.1, 0.1))
	await _seconds(6.5)
	_ok(not _drawn(coin) and not _drawn(board), "box: a thing that comes to lie inside later goes too, and the board stays out")

	# A screen on a headset layer of its own is seen through a hole that lies on its glass, and the glass is one of the walls. Taken for
	# a thing inside, it was hidden a few seconds after each new layer, and a game being played had no screen (an Aero City's).
	var before := it._within().size()
	var hole := ScreenLayer.hole_over(door.mesh)
	host.add_child(hole)
	hole.global_transform = door.global_transform
	_bound(hole)
	hole.visible = true
	_ok(it._within().size() == before, "box: a screen's hole for its headset layer is no new thing inside")
	it.again()
	await _settle(it)
	_ok(_drawn(hole) and not _drawn(board), "box: and is drawn while the insides are not")
	hole.remove_meta(ScreenLayer.META_HOLE)
	it.again()
	await _settle(it)
	_ok(not _drawn(hole), "box: where anything else lying there is hidden")
	hole.free()

	board.visible = false
	board.visible = true
	_ok(_drawn(board), "box: a node shown again is drawn whatever was said of it")
	it.set_enabled(false)
	_ok(_drawn(coin) and it.hidden_now().is_empty(), "box: switched off, everything is drawn")
	it.set_enabled(true)
	await _settle(it)
	_ok(not _drawn(coin), "box: and on again it is not")

	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	door.material_override = glass
	it.again()
	_ok(not await _settle(it, 3.0) and _drawn(board), "box: behind a glass door it is drawn")
	door.material_override = null
	it.again()
	await _settle(it)
	it.free()
	_ok(_drawn(board), "box: with the watcher gone everything is drawn")
	host.queue_free()
	await get_tree().process_frame


# --- real ----------------------------------------------------------------------

# --- join ----------------------------------------------------------------------

func _painted(m: MeshInstance3D, color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	m.set_surface_override_material(0, mat)
	return mat


func _joined(it: ArcadeInsides, seconds := 8.0) -> bool:
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		if not it.join().pieces().is_empty() and not it.join().is_stirred():
			return true
		await get_tree().process_frame
	return false


func _group_join() -> void:
	ArcadeJoin.forced = true
	var host := Node3D.new()
	add_child(host)
	var cab := Node3D.new()
	cab.name = "JoinBox"
	host.add_child(cab)
	var walls: Array[MeshInstance3D] = [
		_slab(cab, "Back", Vector3(1, 1, 0.02), Vector3(0, 0.5, -0.5)), _slab(cab, "Left", Vector3(0.02, 1, 1), Vector3(-0.5, 0.5, 0)),
		_slab(cab, "Right", Vector3(0.02, 1, 1), Vector3(0.5, 0.5, 0)), _slab(cab, "Top", Vector3(1.02, 0.02, 1.02), Vector3(0, 1, 0)),
		_slab(cab, "Front", Vector3(1.02, 1, 0.02), Vector3(0, 0.5, 0.5))]
	for i in walls.size():
		_painted(walls[i], Color.from_hsv(i / 5.0, 0.8, 0.8))
	var knobs: Array[MeshInstance3D] = [_slab(cab, "Stick1", Vector3(0.05, 0.05, 0.05), Vector3(-0.2, 0.5, 0.53)),
		_slab(cab, "Stick2", Vector3(0.05, 0.05, 0.05), Vector3(0.2, 0.5, 0.53))]
	for k in knobs:
		_painted(k, Color.BLACK)
	var glass := _slab(cab, "Glass", Vector3(0.2, 0.2, 0.005), Vector3(0, 0.8, 0.52))
	_painted(glass, Color(1, 1, 1, 0.3)).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var alone := _slab(cab, "Alone", Vector3(0.1, 0.1, 0.01), Vector3(0, 0.2, 0.52))
	_painted(alone, Color.WHITE)
	alone.set_meta(ArcadeJoin.META_OUT, true)
	var beside := _slab(host, "Neighbor", Vector3(0.02, 1, 1), Vector3(0.52, 0.5, 0))
	_painted(beside, Color.GREEN)
	var left_behind := _slab(cab, "Outline", Vector3(0.1, 0.1, 0.1), Vector3.ZERO)
	left_behind.top_level = true
	left_behind.visible = false
	left_behind.global_position = Vector3(9, 0, 9)
	var it := ArcadeInsides.on(cab)
	var join := it.join()
	_ok(await _joined(it), "join: a shut box is drawn joined")
	_ok(it._box.size.x < 1.2 and it._box.size.z < 1.3, "join: a part left where it was spawned does not stretch the box (%s)" % it._box.size)
	_ok(join.pieces().size() == 2, "join: five walls of five colors are one piece, two sticks another (%d)" % join.pieces().size())
	_ok(walls.all(func(w: MeshInstance3D) -> bool: return not _drawn(w) and w.visible) and not _drawn(knobs[0]),
		"join: its parts are not drawn as well, and their nodes still say visible")
	_ok(_drawn(glass) and _drawn(alone) and _drawn(beside), "join: glass, what asks to be drawn alone and a neighbor's side are left out")
	var colors: PackedColorArray = join.pieces()[0].mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var seen := {}
	for c in colors:
		seen[c.to_html()] = true
	_ok(colors.size() == 5 * 24 and seen.size() == 5, "join: the piece carries each wall's own color (%d corners, %d colors)" % [colors.size(), seen.size()])
	var bounds := join.pieces()[0].mesh.get_aabb()
	_ok(bounds.is_equal_approx(AABB(Vector3(-0.51, 0, -0.51), Vector3(1.02, 1.01, 1.02))), "join: and stands where they stood (%s)" % bounds)

	it.stir()
	_ok(_drawn(knobs[0]) and _drawn(knobs[1]) and not _drawn(walls[0]), "join: a stick that moves is the real one at once, the walls stay joined")
	_ok(not join.pieces()[1].visible, "join: and is not drawn twice")
	knobs[0].rotation.x = 0.3
	await _seconds(1.8)
	_ok(_drawn(knobs[0]) and join.is_stirred(), "join: for as long as it stands turned")
	knobs[0].rotation.x = 0.0
	_ok(await _joined(it, 3.0) and not _drawn(knobs[0]), "join: at rest where it was, it is joined again")

	knobs[0].rotation.x = 0.3
	await _seconds(2.4)
	_ok(_drawn(knobs[0]), "join: a stick nobody said moves is found within two seconds")
	knobs[0].rotation.x = 0.0
	await _joined(it, 3.0)
	walls[3].position.y += 0.05
	await _seconds(4.0)
	_ok(await _joined(it) and _drawn(walls[3]) and not join.joined().has(walls[3].get_instance_id()) and not _drawn(walls[0]),
		"join: a wall that moves by itself is drawn by itself from then on")
	walls[1].visible = false
	await _seconds(0.6)
	_ok(await _joined(it) and not join.joined().has(walls[1].get_instance_id()), "join: a part switched off leaves the piece")
	walls[1].visible = true
	_painted(walls[0], Color.WHITE)
	await _seconds(2.4)
	await _joined(it)
	colors = join.pieces()[0].mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	_ok(colors.has(Color.WHITE), "join: a wall painted anew is joined in its new color")

	host.position.x = 0.5
	await _seconds(0.4)
	_ok(_drawn(walls[0]) and join.pieces().is_empty(), "join: a cabinet that is carried is drawn part by part")
	_ok(await _joined(it), "join: and joined where it is set down")
	ArcadeJoin.enabled = false
	await _seconds(0.4)
	_ok(_drawn(walls[0]) and join.pieces().is_empty(), "join: switched off, every part is itself")
	ArcadeJoin.enabled = true
	_ok(await _joined(it), "join: and on again they are joined")
	ArcadeJoin.forced = false
	host.queue_free()
	await _seconds(0.2)


func _group_real() -> void:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.model_id = "arcade_cabinet_generic"
	sys.systemid = "arcade"
	sys.freeze = true
	add_child(sys)
	sys.add_to_group("spawned")
	await _seconds(0.5)
	for n in find_children("*", "MeshInstance3D", true, false):
		_bound(n as MeshInstance3D)
	var model := sys.get_model() as RetroSystemModelArcadeCabinet
	var it := model.get_node_or_null("ArcadeInsides") as ArcadeInsides
	if it == null:
		_ok(false, "real: the cabinet watches its insides")
		return
	_ok(await _settle(it, 15.0), "real: the shut cabinet takes its insides out of the picture (%s)" % it.what_is_open())
	var bay := model.docked_bay()
	var of_bay := it.hidden_now().filter(func(g: Node) -> bool: return bay != null and bay.is_ancestor_of(g))
	_ok(of_bay.size() > 10, "real: the board bay among them (%d parts)" % of_bay.size())
	var screen := model.get_builtin_screen()
	_ok(not it.hidden_now().has(screen) and _drawn(screen), "real: and not the screen")
	model.set_lid_angle_deg(60.0)
	await _seconds(0.5)
	_ok(it.hidden_now().is_empty() and not it.is_shut(), "real: the board door open, all of it is drawn")
	model.set_lid_angle_deg(0.0)
	_ok(await _settle(it, 15.0), "real: shut, it goes again")
	model.form_changed.emit()
	_ok(it.hidden_now().is_empty(), "real: a cabinet built again shows everything until it is asked anew")
	sys.queue_free()
	for b in get_tree().get_nodes_in_group(ArcadeBayUnit.GROUP):
		b.queue_free()
	await _seconds(0.2)
