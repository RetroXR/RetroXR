## The Wenquxing NC1020 (docs/dev/nc1020.md): its tables, lid, keys, power, pouch and link cable.
##
##   godot --headless --path RetroXR res://Tests/nc1020_tests.tscn
##   godot --headless --path RetroXR res://Tests/nc1020_tests.tscn -- --only=lid
extends "res://Tests/pocket_device_suite.gd"


func _ready() -> void:
	_run("nc1020", [["tables", _t_tables], ["body", _t_body], ["lid", _t_lid], ["keys", _t_keys], ["power", _t_power],
		["pouch", _t_pouch], ["cable", _t_cable]])


func _t_tables() -> void:
	_eq(SystemModelRegistry.resolve("", "wenquxing").get("id", ""), "nc1020_primitive", "tables/a dictionary is the NC1020")
	_offered("wenquxing", ["nc1020_link_cable", "console_stand:nc1020_pouch"])
	var brick := PowerBrickCatalog.row("nc1020_ac_adapter")
	_eq(brick.get("dc_plug", ""), "eiaj_01", "tables/its adapter has the small EIAJ plug")


func _t_body() -> void:
	var sys := await _machine("wenquxing")
	var model := sys.get_model() as RetroSystemModelNC1020
	_ok(model != null, "body/the dictionary is worn")
	if model == null:
		return
	_eq(model.keys.size(), 59, "body/49 keys on the base, 10 on the lid")
	_eq(model.name_label_body(), model._part("Base"), "body/what stands on a table is the base")
	model.set_lid_angle_deg(0.0)
	await _wait(4)
	var box := _drawn(model)
	_ok(absf(box.size.x - 0.099) < 0.0008 and absf(box.size.z - 0.0714) < 0.002 and absf(box.size.y - 0.0136) < 0.002,
		"body/shut, 99 x 71 x 14 mm", str(box.size))
	var slot := sys.get_node("CartridgeSlot") as XRToolsSnapZone
	_ok(not slot.enabled, "body/nothing goes in it")


func _t_lid() -> void:
	var sys := await _machine("wenquxing")
	var model := sys.get_model() as RetroSystemModelNC1020
	_ok(absf(model.get_lid_angle_deg() - 125.0) < 0.1, "lid/it stands open as it is used", str(model.get_lid_angle_deg()))
	var screen := func() -> Vector3:
		return (model.global_transform.affine_inverse() * model._screen.global_transform).basis.z.normalized()
	var open_way: Vector3 = screen.call()
	_ok(open_way.y > 0.5 and open_way.z > 0.7, "lid/open, its display looks up at the player", str(open_way))
	_ok(model._keys_live, "lid/open, the keys are in reach")
	model.set_lid_angle_deg(0.0)
	await _wait(3)
	var shut_way: Vector3 = screen.call()
	_ok(shut_way.y < -0.99, "lid/shut, it looks down on them", str(shut_way))
	_ok(not model._keys_live, "lid/shut, no key is in reach")
	model.set_lid_angle_deg(300.0)
	await _wait(3)
	_ok(absf(model.get_lid_angle_deg() - 131.0) < 0.1, "lid/it stops at 131 degrees", str(model.get_lid_angle_deg()))
	var rec := _saved_again(sys)
	_ok(str(rec).contains("lid"), "lid/how far open is saved")
	var piece := sys.get_node_or_null("LidPiece") as CollisionShape3D
	_ok(piece != null, "lid/the lid is solid too")
	var mat := model._lcd_material_for(false, PlaceholderTexture2D.new())
	_ok(mat.shader.resource_path.ends_with("segment_lcd_lit.gdshader") and
		(mat.get_shader_parameter("glass") as Color).is_equal_approx((model._screen_off_material as StandardMaterial3D).albedo_color),
		"picture/the core's white is the bare glass's color", str(mat.get_shader_parameter("glass")))


func _t_keys() -> void:
	var sys := await _machine("wenquxing")
	var model := sys.get_model() as RetroSystemModelNC1020
	var host := _stub(sys)
	var bad: Array = []
	var seen := {}
	var rows: Array = RetroSystemModelNC1020.KEYS.map(func(r: Array) -> Array: return ["Key_%sPivot" % r[0], r[3]])
	rows.append_array(RetroSystemModelNC1020.LID_KEYS.map(func(r: Array) -> Array: return [str(r[0]) + "Pivot", r[2]]))
	for row: Array in rows:
		if row[0] == "OnOffPivot":
			continue
		host.codes.clear()
		var went := await _tap(model, row[0])
		var want: Array = [] if int(row[1]) < 0 else [[row[1], true], [row[1], false]]
		if host.codes != want or went < 0.0003:
			bad.append([row, host.codes.duplicate(), went])
		if int(row[1]) >= 0:
			seen[row[1]] = true
	_ok(bad.is_empty(), "keys/each key types its own, once, and goes in", str(bad))
	_eq(seen.size(), 51, "keys/51 keys the core reads, no two alike")
	await _tap(model, "OnOffPivot")
	_eq([host.toggles, host.is_powered_on], [1, false], "keys/ON/OFF switches it off")
	host.codes.clear()
	await _tap(model, "Key_QPivot")
	_eq(host.codes.size(), 0, "keys/off, a key types nothing")
	await _tap(model, "OnOffPivot")
	_ok(host.is_powered_on, "keys/and ON/OFF switches it on")
	_eq([model.core_key_code(97, true), model.core_key_code(293, true)], [97, -1], "keys/a keyboard's F12 is ON/OFF, not the core's")
	await _wait(3)
	_ok(not host.is_powered_on, "keys/and switches it off")
	host.is_powered_on = true
	# A keyboard's 4 is the G.
	var g := model.keys["Key_GPivot"]["node"] as Node3D
	var rest := g.position
	model.on_core_key(52, true)
	await get_tree().create_timer(0.12).timeout
	_ok(g.position.distance_to(rest) > 0.0005, "keys/a keyboard's 4 pushes the G, whose number it is")
	model.on_core_key(52, false)


func _t_power() -> void:
	var sys := await _machine("wenquxing")
	var jack := sys.get_model().get_node_or_null("DcInPort") as Node3D
	_ok(jack != null, "power/it has its DC jack")
	var input := PowerInput.of(sys)
	_ok(input != null and bool(input.own_supply().get("supplied", false)), "power/its built-in cell runs it", str(input.own_supply()))


func _t_pouch() -> void:
	var sys := await _machine("wenquxing")
	var model := sys.get_model() as RetroSystemModelNC1020
	var pouch := await _stand("nc1020_pouch")
	_ok(pouch != null, "pouch/it can be spawned")
	if pouch == null:
		return
	pouch.restore_console(sys)
	await _wait(20)
	_ok(pouch.seated_console() == sys, "pouch/it takes the dictionary")
	_ok(model.get_lid_angle_deg() < 0.1, "pouch/shut", str(model.get_lid_angle_deg()))
	model.set_lid_angle_deg(90.0)
	_ok(model.get_lid_angle_deg() < 0.1, "pouch/and it stays shut there")
	var into := pouch.global_transform.affine_inverse() * model.global_transform
	var box := into * _drawn(model)
	_ok(AABB(Vector3(-0.0573, 0, -0.0417), Vector3(0.1146, 0.0162, 0.0834)).encloses(box), "pouch/all of it is inside", str(box))
	pouch.mount().drop_object()
	await _wait(6)
	model.set_lid_angle_deg(90.0)
	_ok(absf(model.get_lid_angle_deg() - 90.0) < 0.1 and model._keys_live, "pouch/out, it opens again")


func _t_cable() -> void:
	var sys := await _machine("wenquxing")
	var lead := await _object("nc1020_link_cable")
	_ok(lead is UnwiredLinkCable, "cable/it can be spawned")
	if lead == null:
		return
	var port := sys.get_model().get_node("LinkPort") as LinkPort
	var plug := lead.get_node("PlugB0") as RcaPlug
	_ok(_fits(plug, port) and not _fits(lead.get_node("PlugA0"), port), "cable/its round plug fits the dictionary, its computer end does not")
	port.pick_up_object(plug)
	await _wait(20)
	var at := sys.get_model().global_transform.affine_inverse() * plug.global_transform
	_ok(at.basis.z.dot(Vector3.RIGHT) > 0.99, "cable/it goes in from the left", str(at.basis))
	_ok(at.basis.y.dot(Vector3.BACK) > 0.99, "cable/its cord leaves toward the hinge", str(at.basis))
	_ok(plug.cable_exit_axis.dot(Vector3.DOWN) > 0.99, "cable/at a right angle", str(plug.cable_exit_axis))
