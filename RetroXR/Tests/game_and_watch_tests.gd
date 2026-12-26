## The sixteen Game & Watches (docs/dev/game-and-watch.md), wearing the game's own stand-in shells.
##
##   godot --headless --path RetroXR res://Tests/game_and_watch_tests.tscn
##   godot --headless --path RetroXR res://Tests/game_and_watch_tests.tscn -- --only=dk52
##
## tables/ once, then every unit under its own name:
##   the table    its row, scene, game and cells
##   the body     centered, face up, its collision its shell; the pointer's pieces leave the bay open
##   the screens  each its own part of the core's picture, on the shell's panel, the right way up
##   the controls each cap and rocker moves for its own button and comes back
##   GAME A, GAME B, TIME   a touch where the core draws them; any of them wakes a unit that is off
##   the lid      its whole travel, its collision with it, lying on the body when shut
##   the cells    the door in the case's color, both cells' places, and no power without both
extends "res://Tests/test_suite.gd"

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const SYS := "gameandwatch"
const ID := "game_and_watch_"
## What does not fold, as it lies: width, thickness, length, mm. RetroXR-models' measured shells.
const SIZES := {
	"wide-screen": Vector3(112.0, 12.0, 67.2), "v": Vector3(115.0, 16.1, 73.4), "s": Vector3(89.5, 14.5, 96.0),
	"panorama": Vector3(88.7, 18.0, 133.1), "table-top": Vector3(126.4, 177.6, 228.1),
}
const SIZE_MM := 3.0


class StubHost extends Node3D:
	var is_powered_on := true
	var touches: Array = []
	var toggles := 0

	func feed_touch_point(port: int, index: int, uv: Vector2, pressed: bool) -> void:
		touches.append([port, index, uv, pressed])

	func toggle_power() -> void:
		toggles += 1
		is_powered_on = not is_powered_on


func _ready() -> void:
	suite_tag = "gameandwatch"
	quiet_passes = true
	get_tree().create_timer(170.0).timeout.connect(func() -> void:
		print("[gameandwatch] TIMEOUT")
		get_tree().quit(1))
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.get_slice("=", 1)
	# A room without an outlet powers everything.
	var outlet := (load("res://Scenes/Objects/room/wall_outlet.tscn") as PackedScene).instantiate() as Node3D
	outlet.position = Vector3(0, 1, -5)
	add_child(outlet)
	var was := AppPrefs.power_simulation
	if only.is_empty() or only == "tables":
		_tables()
	for unit: String in GameAndWatchUnits.ROWS:
		if only.is_empty() or only == unit:
			await _unit(unit)
	AppPrefs.power_simulation = was
	MainsPower.changed(get_tree())
	_finish()


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame


func _tables() -> void:
	_eq(GameAndWatchUnits.ROWS.size(), 16, "tables/sixteen units")
	var ids := SpawnCatalog.items_for(SYS).map(func(i: Dictionary) -> String: return str(i.get("model_id", "")))
	for unit: String in GameAndWatchUnits.ROWS:
		var row := GameAndWatchUnits.row(unit)
		_ok(not ids.has(ID + unit), "tables/%s is not on the Systems page" % unit)
		_eq(SystemModelRegistry.machine_for_game(SYS, "/x/%s.mgw" % row["game"]), ID + unit, "tables/%s is its game's machine" % unit)
		_eq(PowerProfiles.for_machine(ID + unit, SYS).get("cells", ""), "2 x %s" % row["cells"], "tables/%s runs on its cells" % unit)
	_ok(ids.has(SystemModelRegistry.PLACEHOLDER_ID), "tables/the Primitive System is there for the other games")
	_ok(GameAndWatchUnits.ROWS.keys().all(func(u: String) -> bool:
		return SystemModelRegistry.one_game_tokens().has("model:%s:%s" % [SYS, ID + u])), "tables/the picture bake still makes all sixteen")
	_ok(PowerProfiles.for_machine(SystemModelRegistry.PLACEHOLDER_ID, SYS).is_empty(), "tables/and takes none of their cells")
	_ok(GameAndWatchUnits.row("nothing").is_empty(), "tables/no row for no unit")


func _unit(unit: String) -> void:
	var row := GameAndWatchUnits.row(unit)
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = SYS
	sys.model_id = ID + unit
	sys.freeze = true
	sys.position = Vector3(0, 1, 0)
	add_child(sys)
	sys.add_to_group("spawned")
	await _wait(8)
	var model := sys.get_model() as RetroSystemModelGameAndWatch
	_ok(model != null and model.get_node_or_null("Shell") != null, unit + "/has a shell")
	if model != null:
		_body(unit, row, sys, model)
		_screens(unit, row, model)
		_controls(unit, row, model)
		await _aux(unit, row, sys, model)
		await _lid(unit, sys, model)
		await _cells(unit, row, sys, model)
	for n in get_tree().get_nodes_in_group("spawned"):
		n.queue_free()
	await _wait(3)


func _still(sys: Node3D, model: RetroSystemModelGameAndWatch) -> AABB:
	var shell := model.get_node("Shell") as Node3D
	var out := AABB()
	for n in shell.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.name in [&"ButtonMesh", &"HandheldScreen"] or model._folds(mi, shell):
			continue
		var box := sys.global_transform.affine_inverse() * mi.global_transform * mi.get_aabb()
		out = box if out.size == Vector3.ZERO else out.merge(box)
	return out


## Points of a mesh that no triangle uses: a part of it that is not drawn.
func _undrawn(mesh: Mesh) -> int:
	var out := 0
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var points: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		if arrays[Mesh.ARRAY_INDEX] == null or (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
			continue
		var used := {}
		for i in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
			used[i] = true
		out += points - used.size()
	return out


func _body(unit: String, row: Dictionary, sys: RetroSystem, model: RetroSystemModelGameAndWatch) -> void:
	var shell := model.get_node("Shell") as Node3D
	var undrawn := 0
	for part: String in row["shapes"]:
		undrawn += _undrawn((model._part(part) as MeshInstance3D).mesh)
	_eq(undrawn, 0, unit + "/all of its shell is drawn")
	var box := _still(sys, model)
	var kind := str(row["fold"]) if str(row["fold"]) in ["v", "s"] else str(row["family"])
	var off := (box.size * 1000.0 - (SIZES[kind] as Vector3)).abs()
	_ok(maxf(off.x, maxf(off.y, off.z)) < SIZE_MM, unit + "/the real one's size", "%s mm" % (box.size * 1000.0))
	_ok(box.get_center().length() < 0.0005, unit + "/centered", str(box.get_center()))
	_ok(shell.global_basis.z.dot(Vector3.UP) > 0.9999 and shell.global_basis.y.dot(Vector3.FORWARD) > 0.9999, unit + "/face up, its top edge away")
	var solid := AABB()
	var first := true
	var lids := model._lid_shapes.map(func(e: Array) -> Node: return e[0])
	for n in sys.get_children():
		var col := n as CollisionShape3D
		if col == null or col.disabled or not col.shape is ConvexPolygonShape3D or lids.has(col):
			continue
		for p in (col.shape as ConvexPolygonShape3D).points:
			var at := sys.global_transform.affine_inverse() * col.global_transform * p
			solid = AABB(at, Vector3.ZERO) if first else solid.expand(at)
			first = false
	var miss := maxf((solid.position - box.position).abs()[(solid.position - box.position).abs().max_axis_index()],
		(solid.end - box.end).abs()[(solid.end - box.end).abs().max_axis_index()])
	_ok(not first and miss < 0.0075, unit + "/its collision is its shell, less a cap's height", "%.1f mm" % (miss * 1000.0))


func _screens(unit: String, row: Dictionary, model: RetroSystemModelGameAndWatch) -> void:
	_eq(model._panels.size(), (row["screens"] as Dictionary).size(), unit + "/every screen takes the picture")
	var shell := model.get_node("Shell") as Node3D
	var pic := ImageTexture.create_from_image(Image.create(int(row["frame"][0]), int(row["frame"][1]), false, Image.FORMAT_RGB8))
	for panel in model._panels:
		var name_of := str((panel["mesh"] as Node).name)
		_eq(model._fed(panel, "lit", pic).get_shader_parameter("source_rect"), panel["rect"], "%s/%s shows its own part of it" % [unit, name_of])
		var size: Vector2 = model._panel_pose(panel["mesh"])[1]
		var rect: Vector4 = panel["rect"]
		var drawn := rect.z * float(row["frame"][0]) / (rect.w * float(row["frame"][1]))
		_ok(absf(size.x / size.y / drawn - 1.0) < (0.25 if str(row["family"]) == "table-top" else 0.18), "%s/%s in its own proportions" % [unit, name_of],
			"%.2f, drawn %.2f" % [size.x / size.y, drawn])
	var quad := model.get_builtin_screen()
	_ok(quad != null and quad.layers == 0 and quad.get_parent() == model._panels[0]["mesh"], unit + "/the game's own screen lies on it, undrawn")
	if quad == null:
		return
	_ok(quad.global_basis.x.normalized().dot(shell.global_basis.x) > 0.99, unit + "/its picture runs left to right")
	if model._reflective_lcd:
		_ok(quad.global_basis.z.normalized().dot(shell.global_basis.z) > 0.99, unit + "/and faces up")


func _drive(model: RetroSystemModelGameAndWatch, bits: int) -> void:
	for i in 40:
		model.animate_controls(bits, Vector2.ZERO, Vector2.ZERO)


func _controls(unit: String, row: Dictionary, model: RetroSystemModelGameAndWatch) -> void:
	_eq([model._presses.size(), model._rockers.size()], [(row["presses"] as Dictionary).size(), (row["rockers"] as Dictionary).size()],
		unit + "/every control in the table is on the shell")
	for e: Array in model._presses:
		var node: Node3D = e[0]
		var rest := node.position
		_drive(model, int(e[4]))
		var sunk := rest.z - node.position.z
		_drive(model, 0)
		_ok(absf(sunk - 0.001) < 0.00002 and node.position.distance_to(rest) < 0.00001, "%s/%s sinks and comes back" % [unit, node.name], str(sunk))
	for e: Array in model._rockers:
		var node: Node3D = e[0]
		var rest := node.transform
		var arms := [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT]
		for k in 4:
			if int(e[2 + k]) == RetroSystemModelGameAndWatch.NO_WAY:
				continue
			_drive(model, 1 << int(e[2 + k]))
			var sinks: float = (rest * (arms[k] * 0.006)).z - (node.transform * (arms[k] * 0.006)).z
			_drive(model, 0)
			_ok(sinks > 0.0003 and node.transform.is_equal_approx(rest), "%s/%s goes %s and comes back" % [unit, node.name, ["up", "down", "left", "right"][k]])


func _aux(unit: String, row: Dictionary, sys: RetroSystem, model: RetroSystemModelGameAndWatch) -> void:
	_eq(model._aux.size(), 3, unit + "/GAME A, GAME B and TIME are buttons")
	var stub := StubHost.new()
	add_child(stub)
	var real: Node3D = model._host
	model._host = stub
	for entry in model._aux:
		(entry["key"] as VRButton).button_pressed.emit()
		var let_go := await _wait_until(func() -> bool: return stub.touches.size() >= 2, 2.0)
		_ok(let_go and stub.touches == [[2, 0, entry["uv"], true], [2, 0, entry["uv"], false]], "%s/%s touches the core's picture once" % [unit, (entry["key"] as Node).name], str(stub.touches))
		stub.touches.clear()
	stub.is_powered_on = false
	(model._aux[0]["key"] as VRButton).button_pressed.emit()
	_eq([stub.toggles, stub.touches.size()], [1, 0], unit + "/off, GAME A switches it on and no more")
	model._host = real
	stub.queue_free()
	var acl: Array = row["acl"]
	var at := (model.get_node("Shell") as Node3D).global_transform * (Vector3(acl[0], acl[1], acl[2]) * 0.001)
	_ok((sys.get("_power_button") as Node3D).global_position.distance_to(at) < 0.0002, unit + "/the power button is the ACL pin")


func _lid(unit: String, sys: RetroSystem, model: RetroSystemModelGameAndWatch) -> void:
	if model._fold.is_empty():
		_eq(model.get_lid_angle_deg(), -1.0, unit + "/has no lid")
		return
	var full := RetroSystemModelGameAndWatch.PANORAMA_OPEN_DEG if model._fold == "panorama" else 180.0
	_ok(absf(model.get_lid_angle_deg() - full) < 0.1, unit + "/comes open")
	var body := _still(sys, model)
	var lid := model._part("Lid") as MeshInstance3D
	var tall := 0.0
	for open: float in [full, full * 0.5, 0.0]:
		model.set_lid_angle_deg(open)
		await _wait(2)
		_ok((model._lid_shapes[0][0] as Node3D).global_transform.is_equal_approx(lid.global_transform), "%s/at %.0f degrees the lid's collision is on it" % [unit, open])
		var box := sys.global_transform.affine_inverse() * lid.global_transform * lid.get_aabb()
		tall = maxf(tall, box.end.y)
		if open == 0.0:
			var over := body.grow(0.004)
			_ok(box.position.x > over.position.x and box.end.x < over.end.x and box.position.z > over.position.z and box.end.z < over.end.z, unit + "/shut, the lid lies on the body")
	_ok(tall > body.end.y + 0.02, unit + "/it swings up over the face")
	model.set_lid_angle_deg(full)
	await _wait(2)


func _cells(unit: String, row: Dictionary, sys: RetroSystem, model: RetroSystemModelGameAndWatch) -> void:
	var size := str(row["cells"])
	var cells := CellSlots.of(sys)
	var covers := CoverSlots.of(sys)
	var zone := covers.slot(RetroSystemModelGameAndWatch.cover_socket(unit)) if covers != null else null
	var door := zone.picked_up_object as PortCover if zone != null else null
	_ok(cells != null and door != null, unit + "/a battery door, and a bay behind it")
	if cells == null or door == null:
		return
	_eq(Array(cells.seats()), ["Battery%s_1" % size, "Battery%s_2" % size], unit + "/two cells' places")
	_ok(cells.is_blocked(), unit + "/the bay is shut")
	var paint := (door.get_node("Mesh") as MeshInstance3D).material_override as StandardMaterial3D
	var want: Array = row["colors"]["dark" if str(row["family"]) == "table-top" else "case"]
	_ok(paint != null and paint.albedo_color.is_equal_approx(Color8(want[0], want[1], want[2])), unit + "/by a door of the case's color")
	AppPrefs.power_simulation = true
	MainsPower.changed(get_tree())
	await _wait(2)
	var input := PowerInput.of(sys)
	_ok(not input.is_live(), unit + "/no cells, no power")
	zone.drop_object()
	door.freeze = true
	door.global_position = Vector3(0, -1, 0)
	await _wait(2)
	_ok(not cells.is_blocked(), unit + "/the door off, the bay is open")
	var shell := model.get_node("Shell") as Node3D
	var back := -shell.global_basis.z
	for i in 2:
		var seat := cells.slot(cells.seats()[i])
		var cell := (load("res://Scenes/Objects/batteries/battery_%s.tscn" % size.to_lower()) as PackedScene).instantiate() as XRToolsPickable
		add_child(cell)
		cell.add_to_group("spawned")
		cell.global_transform = Transform3D(seat.global_basis, seat.global_position + back * 0.03)
		seat.pick_up_object(cell)
		await _wait(3)
		var plus: Array = row["plus"][i]
		_ok(cell.global_basis.z.normalized().dot(shell.global_basis.orthonormalized() * Vector3(plus[0], plus[1], plus[2])) > 0.999, "%s/cell %d lies the right way" % [unit, i + 1])
		_eq(input.is_live(), i == 1, "%s/%d of 2 cells in" % [unit, i + 1])
		# The pointer's pieces leave the bay open: from behind, the cell is the first thing met.
		var ray := PhysicsRayQueryParameters3D.create(cell.global_position + back * 0.3, cell.global_position, 1 << 20)
		ray.collide_with_areas = true
		var hit := sys.get_world_3d().direct_space_state.intersect_ray(ray)
		_ok(hit.has("collider") and cell.is_ancestor_of(hit["collider"]), "%s/cell %d is pointed at in its bay" % [unit, i + 1], str(hit.get("collider")))
	AppPrefs.power_simulation = false
	MainsPower.changed(get_tree())
