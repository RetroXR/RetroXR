## What the suites of the RetroSystemModelShellHandheld machines share: supervision_tests, megaduck_tests. Not a suite itself.
extends "res://Tests/test_suite.gd"

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")
const CELL := preload("res://Scenes/Objects/batteries/battery_aa.tscn")

var systemid := ""
var cases := 0
var _spawned: Array = []


func _checks() -> void:
	pass


func _ready() -> void:
	get_tree().create_timer(150.0).timeout.connect(func() -> void:
		print("[%s] FAIL  timed out" % suite_tag)
		get_tree().quit(1))
	# A room without an outlet powers everything.
	var outlet := (load("res://Scenes/Objects/room/wall_outlet.tscn") as PackedScene).instantiate() as Node3D
	outlet.position = Vector3(0, 1, -5)
	add_child(outlet)
	var was := AppPrefs.power_simulation
	AppPrefs.power_simulation = false
	await _checks()
	await _clear()
	AppPrefs.power_simulation = was
	MainsPower.changed(get_tree())
	_eq(_case_count(), cases, "suite/every case ran")
	_finish()


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame


func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _clear() -> void:
	for n: Variant in _spawned:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_spawned.clear()
	await _wait(8)


func _put(node: Node3D, at: Vector3) -> Node3D:
	if node is RigidBody3D:
		(node as RigidBody3D).freeze = true
	node.position = at
	add_child(node)
	node.add_to_group("spawned")
	_spawned.append(node)
	await _wait(12)
	return node


func _handheld(id: String) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = systemid
	sys.model_id = id
	return await _put(sys, Vector3(0.0, 1.0, 0.0)) as RetroSystem


func _game(file: String) -> RetroCartridge:
	var cart := CART_SCENE.instantiate() as RetroCartridge
	cart.systemid = systemid
	cart.rom_path = "/roms/%s/%s" % [systemid, file]
	cart.game_label = file.get_basename()
	return await _put(cart, Vector3(0.6, 1.0, 0.0)) as RetroCartridge


func _registry(ids: Array, card_has: Array, brick: String) -> void:
	_eq(SystemModelRegistry.rows_for(systemid).map(func(r: Dictionary) -> String: return str(r.get("id", ""))), ids, "registry/its models")
	SystemModelRegistry.register_mod_row("t.hand:m", {"platform": systemid, "label": "M", "handheld": true, "replaces": ids[0],
		"script": "res://Scripts/Objects/system_models/shell_handheld_model.gd"}, "t.hand")
	_eq(SystemModelRegistry.rows_for(systemid).map(func(r: Dictionary) -> String: return str(r.get("id", ""))).has(ids[0]), false,
		"registry/a mod's takes the first one's place")
	_eq(str(PowerProfiles.for_machine("t.hand:m", systemid).get("brick", "")), brick, "registry/with its supply")
	SystemModelRegistry.drop_mod("t.hand")
	var labels := SpawnCatalog.items_for(systemid).map(func(i: Dictionary) -> String: return str(i.get("label", "")))
	_ok(card_has.all(func(l: String) -> bool: return labels.has(l)), "registry/its card", str(labels))


## What is drawn of the case, in the system's frame, mm.
func _drawn(sys: Node3D, model: RetroSystemModelShellHandheld) -> AABB:
	var out := AABB()
	for mi: MeshInstance3D in model.get_node("Shell").find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.name in [&"KnobMesh", &"HandheldScreen", &"Mesh"] or not mi.owner == null:
			continue
		var box := sys.global_transform.affine_inverse() * mi.global_transform * mi.get_aabb()
		out = box if out.size == Vector3.ZERO else out.merge(box)
	return AABB(out.position * 1000.0, out.size * 1000.0)


func _body(tag: String, kind: String, sys: RetroSystem, model: RetroSystemModelShellHandheld, size_mm: Vector3) -> void:
	var tris := UnitBody.triangle_count(kind)
	_ok(tris > 200 and tris < 5000, tag + "/a built shell, and a cheap one", str(tris))
	var box := _drawn(sys, model)
	_ok((box.size - size_mm).abs()[(box.size - size_mm).abs().max_axis_index()] < 2.5, tag + "/the real one's size", str(box.size))
	var missing := []
	for row: Array in model.spec()["presses"]:
		if model._part(row[0]) == null:
			missing.append(row[0])
	for part: String in ["Screen", "CartAnchor", "PowerSwitchPivot", "VolumeWheel", "ContrastWheel", "BatteryDoor", "BatteryAA4", "PhonesPort", "DCPort"]:
		if model._part(part) == null:
			missing.append(part)
	_ok(missing.is_empty(), tag + "/every part and empty", str(missing))
	var out := []
	for col: CollisionShape3D in sys.find_children("*", "CollisionShape3D", false, false):
		if not (col.shape is ConvexPolygonShape3D):
			continue
		for p in (col.shape as ConvexPolygonShape3D).points:
			if not box.grow(1.6).has_point(col.transform * p * 1000.0):
				out.append(col.name)
				break
	_ok(out.is_empty(), tag + "/its collision is inside what is drawn", str(out))
	var held := model.get_grip_anchor(true).origin * 1000.0
	_ok(box.grow(1.0).has_point(held) and held.x < -40.0, tag + "/a hand takes its side", str(held))


func _picture(tag: String, sys: RetroSystem, model: RetroSystemModelShellHandheld, aspect: float) -> void:
	var quad := model.get_builtin_screen()
	var size := (quad.mesh as QuadMesh).size
	var b := sys.global_basis.inverse() * quad.global_basis
	_ok(b.z.normalized().dot(Vector3.UP) > 0.999 and b.y.normalized().dot(Vector3.FORWARD) > 0.999, tag + "/the picture faces up, its top to the top edge")
	_ok(absf(size.x / size.y - aspect) < 0.03, tag + "/in the picture's own shape", str(size))
	var lcd := model._part("Screen") as MeshInstance3D
	var on := lcd.get_aabb().grow(0.0004).encloses(lcd.global_transform.affine_inverse() * quad.global_transform * quad.get_aabb())
	_ok(on, tag + "/on the shell's own screen")
	model.set_menu_row("contrast", 0.1)
	model._process(0.0)
	var pale := quad.material_overlay != null
	model.set_menu_row("contrast", 0.5)
	model._process(0.0)
	_ok(pale and quad.material_overlay == null, tag + "/CONTRAST fades it, and the middle is the picture as it is")


func _keys(tag: String, model: RetroSystemModelShellHandheld) -> void:
	var wrong := []
	for row: Array in model._presses:
		var node: Node3D = row[0]
		for i in 40:
			model.animate_controls(1 << int(row[2]), Vector2.ZERO, Vector2.ZERO)
		var moved := (node.transform.origin - (row[1] as Transform3D).origin) * 1000.0
		var others: bool = model._presses.any(func(o: Array) -> bool: return o[0] != node and (o[0] as Node3D).transform.origin.distance_to((o[1] as Transform3D).origin) > 0.0001)
		for i in 40:
			model.animate_controls(0, Vector2.ZERO, Vector2.ZERO)
		if absf(moved.z + float(row[3]) * 1000.0) > 0.05 or others or node.transform.origin.distance_to((row[1] as Transform3D).origin) > 0.0001:
			wrong.append(node.name)
	_ok(wrong.is_empty() and model._presses.size() >= 4, tag + "/each key goes down for its own button", str(wrong))
	_ok(model._poke_targets().size() == model._presses.size() + (1 if model._dpad != null else 0), tag + "/and each can be poked")


func _switches(tag: String, sys: RetroSystem, model: RetroSystemModelShellHandheld) -> void:
	var power := model.latching_power_switch()
	var cap := model._part("PowerSwitchPivot").get_node("PowerSwitch") as Node3D
	var off := sys.to_local(cap.global_position)
	power.set_value_no_signal(1.0)
	var slid := (sys.to_local(cap.global_position) - off) * 1000.0
	power.set_value_no_signal(0.0)
	_ok(absf(slid.x - float(model.spec()["power"]["travel"])) < 0.05 and absf(slid.y) + absf(slid.z) < 0.05, tag + "/POWER slides to the player's right, its cap with it", str(slid))
	var wheel := model._part("VolumeWheel")
	var was := wheel.transform.basis
	model.set_volume(0.2)
	model._process(0.0)
	_ok(is_equal_approx(model.get_volume(), 0.2) and not wheel.transform.basis.is_equal_approx(was), tag + "/the volume wheel turns with the volume")
	var lit := [_lamp(model)]
	model.on_power_on()
	lit.append(_lamp(model))
	model.on_power_off()
	lit.append(_lamp(model))
	_eq(lit, [false, true, false], tag + "/the lamp is lit while it runs")


func _lamp(model: RetroSystemModelShellHandheld) -> bool:
	return not model._lamps.is_empty() and model._lamps.all(func(e: Array) -> bool:
		return (e[0] as MeshInstance3D).get_surface_override_material(e[1]) == e[2])


func _jacks(tag: String, sys: RetroSystem, model: RetroSystemModelShellHandheld, plug: String) -> void:
	var phones := model.headphone_jack()
	_ok((phones["normal"] as Vector3).dot(Vector3.BACK) > 0.999 and absf((phones["position"] as Vector3).z * 1000.0 - _drawn(sys, model).end.z) < 1.5,
		tag + "/the headphone jack is in the bottom edge", str(phones))
	var dc := sys.find_children("*", "DcPort", true, false)
	_ok(dc.size() == 1 and str(dc[0].get("connector")) == plug and (dc[0] as Node3D).global_position.distance_to(model._part("DCPort").global_position) < 0.015
			and (dc[0] as Node3D).global_basis.z.normalized().dot(-sys.global_basis.x) > 0.8, tag + "/DC IN is in the left side, facing out", str(dc))


func _cart(tag: String, sys: RetroSystem, model: RetroSystemModelShellHandheld, top_y: float) -> RetroCartridge:
	var cart := await _game("A.sv")
	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	slot.pick_up_object(cart)
	await _secs(0.6)
	var shell := (model.get_node("Shell") as Node3D).global_transform
	var top := shell.affine_inverse() * (cart.global_transform * Vector3(0, model.cart_size.y * 0.5, 0)) * 1000.0
	_ok(slot.picked_up_object == cart and absf(top.y - top_y) < 1.0 and absf(top.x) < 0.1, tag + "/the cartridge goes in to where the real one stops", str(top))
	_ok(cart.global_basis.z.normalized().dot(-shell.basis.z) > 0.999 and cart.global_basis.y.normalized().dot(shell.basis.y) > 0.999,
		tag + "/label to the back, its edge down")
	var hit := _aim(sys, cart.global_transform * Vector3(0, model.cart_size.y * 0.5 - 0.012, 0), -shell.basis.z)
	_ok(hit != null and (hit == cart or cart.is_ancestor_of(hit)), tag + "/and is pointed at from behind", str(hit))
	return cart


## The first thing a pointer meets at `at`, from `side` of it.
func _aim(sys: Node3D, at: Vector3, side: Vector3) -> Node:
	var ray := PhysicsRayQueryParameters3D.create(at + side.normalized() * 0.3, at, 1 << 20)
	ray.collide_with_areas = true
	return sys.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") as Node


## Four cells behind the door, and no power without them.
func _cells(tag: String, sys: RetroSystem, model: RetroSystemModelShellHandheld, socket: String) -> void:
	var cells := CellSlots.of(sys)
	var zone := CoverSlots.of(sys).slot(socket)
	var door := zone.picked_up_object as PortCover if zone != null else null
	_ok(cells != null and cells.seats().size() == 4 and door != null and cells.is_blocked(), tag + "/four AA places behind a door")
	if door == null:
		return
	AppPrefs.power_simulation = true
	MainsPower.changed(get_tree())
	await _wait(2)
	var input := PowerInput.of(sys)
	_ok(not input.is_live(), tag + "/no cells, no power")
	zone.drop_object()
	door.freeze = true
	door.global_position = Vector3(0, -1, 0)
	await _wait(2)
	var back := -(model.get_node("Shell") as Node3D).global_basis.z.normalized()
	var live := []
	var aimed := true
	for i in 4:
		var seat := cells.slot(cells.seats()[i])
		var cell := CELL.instantiate() as XRToolsPickable
		await _put(cell, Vector3(0.8, 1.0, 0.1 * i))
		seat.pick_up_object(cell)
		await _wait(4)
		live.append(input.is_live())
		var hit := _aim(sys, cell.global_position, back)
		aimed = aimed and hit != null and (hit == cell or cell.is_ancestor_of(hit))
	_eq(live, [false, false, false, true], tag + "/four cells run it")
	_ok(aimed, tag + "/each is pointed at in the open bay")
	AppPrefs.power_simulation = false
	MainsPower.changed(get_tree())
	await _wait(2)
