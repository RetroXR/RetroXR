## The game.com's stand-in (docs/dev/gamecom.md).
##
##     "$godot" --headless --path RetroXR res://Tests/gamecom_tests.tscn
##
## Windowed with `-- --shots=<folder>` it also writes pictures.
extends "res://Tests/shell_handheld_suite.gd"


func _checks() -> void:
	suite_tag = "gamecom"
	systemid = "gamecom"
	cases = 37
	_registry(["gamecom_primitive"], ["Tiger game.com", "game.com AC Adapter (9 V)"], "gamecom_ac_adapter")
	_eq(MediaDimensions.cart_size(systemid), Vector3(0.041, 0.0398, 0.010905), "registry/its cartridge is the real one's size")
	_eq(CoreRecommendations.core_for(systemid), "cubspielecom", "registry/its core")
	var sys := await _handheld("gamecom_primitive")
	var model := sys.get_model() as RetroSystemModelGamecom
	_ok(model != null, "com/its model")
	if model == null:
		return
	_shell(sys, model)
	_picture("com", sys, model, 200.0 / 160.0)
	_keys("com", model)
	_wheel(model)
	_power(sys, model)
	_touch(sys, model)
	await _pen(sys, model)
	_plugs(sys, model)
	await _side_cart(sys, model)
	await _pictures(sys)
	await _cells("com", sys, model, "gamecom_battery_cover")


func _shell(sys: RetroSystem, model: RetroSystemModelGamecom) -> void:
	var tris := UnitBody.triangle_count("gamecom")
	_ok(tris > 200 and tris < 5000, "com/a built shell, and a cheap one", str(tris))
	var box := _drawn(sys, model)
	var off := (box.size - Vector3(190.5, 29.0, 112.0)).abs()
	# A wheel part way round has wider bounds than its rim.
	_ok(off[off.max_axis_index()] < 4.5, "com/the real one's size", str(box.size))
	var missing := ["Screen", "DPad", "Button_Power", "Stylus", "StylusBay", "CartAnchor1", "CartAnchor2", "VolumeWheel", "ContrastWheel", "BatteryDoor",
		"BackupDoor", "BatteryAA4", "EarphonePort", "DCInPort"].filter(func(n: String) -> bool: return model._part(n) == null)
	_ok(missing.is_empty(), "com/every part and empty", str(missing))
	var out := []
	for col: CollisionShape3D in sys.find_children("*", "CollisionShape3D", false, false):
		if col.shape is ConvexPolygonShape3D:
			for p in (col.shape as ConvexPolygonShape3D).points:
				if not box.grow(1.6).has_point(col.transform * p * 1000.0):
					out.append(col.name)
					break
	_ok(out.is_empty(), "com/its collision is inside what is drawn", str(out))
	var held := model.get_grip_anchor(true).origin * 1000.0
	_ok(box.grow(1.0).has_point(held) and held.x < -85.0, "com/a hand takes its side", str(held))


func _wheel(model: RetroSystemModelGamecom) -> void:
	var wheel := model._part("VolumeWheel")
	var was := wheel.transform.basis
	model.set_volume(0.2)
	model._process(0.0)
	_ok(is_equal_approx(model.get_volume(), 0.2) and not wheel.transform.basis.is_equal_approx(was), "com/the volume wheel turns with the volume")


## ON/OFF is a push button: each press asks the machine to switch over.
func _power(sys: RetroSystem, model: RetroSystemModelGamecom) -> void:
	var hit := _aim(sys, model._part("Button_Power").global_position, Vector3.UP)
	_ok(model._power_key != null and hit == model._power_key, "com/ON-OFF is pointed at", str(hit))
	_ok(model.latching_power_switch() == null, "com/and is no slide")
	var host := Pressed.new()
	var was: Node3D = model._host
	model._host = host
	model._power_key.button_pressed.emit()
	model._power_key.button_pressed.emit()
	model._host = was
	_eq(host.presses, 2, "com/each press switches it over")
	host.free()


class Pressed extends Node3D:
	var presses := 0

	func toggle_power() -> void:
		presses += 1


class Touched extends Node:
	var points: Array = []

	func feed_touch_point(_port: int, _index: int, uv: Vector2, pressed: bool) -> void:
		points.append([uv, pressed])


func _touch(sys: RetroSystem, model: RetroSystemModelGamecom) -> void:
	var pad := model._touch_pad
	var quad := model.get_builtin_screen()
	_ok(pad != null and pad.pad_size.is_equal_approx((quad.mesh as QuadMesh).size), "com/the whole picture is touched")
	_ok(_aim(sys, quad.global_position, Vector3.UP) == pad, "com/and is what a pointer meets there")
	var was := pad.host
	var host := Touched.new()
	pad.host = host
	# A quarter in from the picture's left, a quarter down from its top.
	var at := quad.to_global(Vector3(-pad.pad_size.x * 0.25, pad.pad_size.y * 0.25, 0))
	pad._send_world(at, true)
	pad.host = was
	var uv: Vector2 = host.points[0][0] if not host.points.is_empty() else Vector2(-9, -9)
	_ok(uv.distance_to(Vector2(0.25, 0.25)) < 0.01, "com/a touch lands where it was made", str(uv))
	host.free()


func _pen(sys: RetroSystem, model: RetroSystemModelGamecom) -> void:
	var pen: Stylus = sys.get("_stylus")
	_ok(pen != null and not (model._part("Stylus") as MeshInstance3D).is_visible_in_tree(), "com/its pen comes out")
	if pen == null:
		return
	var tip := sys.to_local(pen.to_global(pen.tip_local)) - sys.to_local(model._part("StylusBay").global_position)
	_ok(tip.x > 0.08 and absf(tip.z) < 0.002, "com/the point is the end away from the hood", str(tip))


func _plugs(sys: RetroSystem, model: RetroSystemModelGamecom) -> void:
	var phones := model.headphone_jack()
	_ok((phones["normal"] as Vector3).dot(Vector3.BACK) > 0.999 and absf((phones["position"] as Vector3).z * 1000.0 - _drawn(sys, model).end.z) < 2.5,
		"com/the earphone jack is in the bottom edge", str(phones))
	var dc := sys.find_children("*", "DcPort", true, false)
	_ok(dc.size() == 1 and (dc[0] as Node3D).global_position.distance_to(model._part("DCInPort").global_position) < 0.015
			and (dc[0] as Node3D).global_basis.z.normalized().dot(-sys.global_basis.z) > 0.8, "com/DC IN is in the top edge, facing out", str(dc))


func _side_cart(sys: RetroSystem, model: RetroSystemModelGamecom) -> void:
	var cart := await _game("Lights Out (USA).tgc")
	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	slot.pick_up_object(cart)
	await _secs(0.6)
	var shell := (model.get_node("Shell") as Node3D).global_transform
	var end := shell.affine_inverse() * (cart.global_transform * Vector3(0, model.cart_size.y * 0.5, 0)) * 1000.0
	_ok(slot.picked_up_object == cart and end.distance_to(Vector3(95.0, 77.05, -4.4)) < 0.5, "com/the cartridge goes in to where the real one stops", str(end))
	_ok(cart.global_basis.z.normalized().dot(-shell.basis.z) > 0.999 and cart.global_basis.y.normalized().dot(shell.basis.x) > 0.999,
		"com/its label to the back, its contacts inward")
	var hit := _aim(sys, cart.global_transform * Vector3(0, model.cart_size.y * 0.5 - 0.001, 0), shell.basis.x)
	_ok(hit != null and (hit == cart or cart.is_ancestor_of(hit)), "com/and is taken by its end", str(hit))
	var label := cart.get_node("LabelMesh") as Node3D
	var under := label.visible
	slot.drop_object()
	cart.freeze = true
	await _wait(4)
	_eq([under, label.visible], [false, true], "com/its label is under the slot's back, and shows again out of it")
	slot.pick_up_object(cart)
	await _secs(0.6)


func _pictures(sys: RetroSystem) -> void:
	var folder := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			folder = a.substr(8)
	if folder.is_empty():
		return
	for o in LoadingOverlay.owners():
		LoadingOverlay.end(o)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.45, 0.47, 0.5)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.7
	add_child(env)
	var key := DirectionalLight3D.new()
	add_child(key)
	key.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
	var under := DirectionalLight3D.new()
	add_child(under)
	under.rotation_degrees = Vector3(50.0, 30.0, 0.0)
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.near = 0.005
	add_child(cam)
	cam.make_current()
	for view: Array in [["front", Vector3(0, 0.40, 0.03)], ["three", Vector3(-0.18, 0.25, 0.28)], ["side", Vector3(0.33, 0.12, 0.10)], ["back", Vector3(0.10, -0.40, 0.03)]]:
		cam.position = sys.global_position + (view[1] as Vector3)
		cam.look_at(sys.global_position, Vector3.FORWARD if view[0] in ["front", "back"] else Vector3.UP)
		await get_tree().create_timer(0.5).timeout
		get_viewport().get_texture().get_image().save_png(folder.path_join("gc_%s.png" % view[0]))
