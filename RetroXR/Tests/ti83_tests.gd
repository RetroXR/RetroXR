## The TI-83 (docs/dev/ti83.md): its tables, keys, cells, program card, slide case and link leads.
##
##   godot --headless --path RetroXR res://Tests/ti83_tests.tscn
##   godot --headless --path RetroXR res://Tests/ti83_tests.tscn -- --only=keys
extends "res://Tests/pocket_device_suite.gd"


func _ready() -> void:
	_run("ti83", [["tables", _t_tables], ["body", _t_body], ["keys", _t_keys], ["power", _t_power],
		["card", _t_card], ["case", _t_case], ["cables", _t_cables]])


func _calc() -> RetroSystem:
	return await _machine("ti_83")


func _t_tables() -> void:
	_eq(SystemModelRegistry.resolve("", "ti_83").get("id", ""), "ti83_primitive", "tables/a TI-83 has its own stand-in")
	_eq(PowerProfiles.for_machine("ti83_primitive", "ti_83").get("cells", ""), "4 x AAA", "tables/it runs on four AAA")
	_offered("ti_83", ["ti_link_cable", "ti_graph_link", "console_stand:ti83_slide_case"])


func _t_body() -> void:
	var sys := await _calc()
	var model := sys.get_model() as RetroSystemModelTI83
	_ok(model != null, "body/the calculator is worn")
	if model == null:
		return
	var box := _drawn(model)
	_ok(absf(box.size.x - 0.0803) < 0.0008 and absf(box.size.z - 0.18246) < 0.0012 and absf(box.size.y - 0.0204) < 0.0012,
		"body/80.3 x 182.5 x 20.4 mm", str(box.size))
	_ok(box.get_center().length() < 0.0015, "body/its middle is the machine's", str(box.get_center()))
	_eq(model.keys.size(), 50, "body/fifty keys")
	var screen := model.global_transform.affine_inverse() * model._screen.global_transform
	_ok(screen.basis.z.normalized().dot(Vector3.UP) > 0.999 and screen.origin.z < -0.03,
		"body/its display faces up, at its top end", str(screen))
	_ok(model.get_node_or_null("LinkPort") is LinkPort, "body/it has its link port")
	_ok(not model.has_eject_button() and model.prints_own_name(), "body/no box buttons, no nameplate")


func _t_keys() -> void:
	var sys := await _calc()
	var model := sys.get_model() as RetroSystemModelTI83
	var host := _stub(sys)
	var frame := RetroSystemModelTI83.FRAME
	var bad: Array = []
	for row: Array in RetroSystemModelTI83.KEYS:
		if row[0] in ["Key2nd", "KeyOn"]:
			continue
		host.touches.clear()
		var went := await _tap(model, row[0] + "Pivot")
		var r: Array = row[3]
		var at := Vector2(host.touches[0][0]) * frame if not host.touches.is_empty() else Vector2(-1, -1)
		var inside: bool = at.x > r[0] and at.x < r[2] and at.y > r[1] and at.y < r[3]
		if host.touches.size() != 2 or not inside or host.touches[0][1] != true or host.touches[1][1] != false or went < 0.0004:
			bad.append([row[0], host.touches.duplicate(), went])
	_ok(bad.is_empty(), "keys/each key touches its own place on the core's keypad once, lets go, and its cap goes in", str(bad))
	# No key has another's place.
	var places := {}
	for row: Array in RetroSystemModelTI83.KEYS:
		places[str(row[3])] = true
	_eq(places.size(), RetroSystemModelTI83.KEYS.size(), "keys/no two share a place")
	# ON: the calculator's own while it runs; after 2nd, OFF.
	host.touches.clear()
	await _tap(model, "KeyOnPivot")
	_eq([host.touches.size(), host.toggles], [2, 0], "keys/ON while it runs is the calculator's ON")
	await _tap(model, "Key2ndPivot")
	await _tap(model, "Key5Pivot")
	await _tap(model, "KeyOnPivot")
	_eq(host.toggles, 0, "keys/2nd, 5, ON does not switch it off")
	host.touches.clear()
	await _tap(model, "Key2ndPivot")
	await _tap(model, "KeyOnPivot")
	await _wait_until(func() -> bool: return host.toggles > 0, 2.0)
	_eq([host.toggles, host.touches.size(), host.is_powered_on], [1, 4, false], "keys/2nd, ON: the core gets both, then it is off")
	await get_tree().create_timer(0.3).timeout
	host.touches.clear()
	await _tap(model, "Key5Pivot")
	_eq(host.touches.size(), 0, "keys/off, a key sends nothing")
	await _tap(model, "KeyOnPivot")
	_eq([host.toggles, host.touches.size()], [2, 0], "keys/off, ON switches it on and types nothing")
	# The pad.
	model.on_power_on()
	_eq(host.device, RetroSystemModelTI83.GAMING_BUTTONS, "keys/switched on, the pad is the core's Gaming Buttons")
	var merged := model.poke_merge(1 << ControllerBindings.JOYPAD_A, 9000, -9000, 100, 100, 32767)
	_eq([merged["btn"], merged["alx"], merged["aly"]], [1 << ControllerBindings.JOYPAD_A, 0, 0], "keys/no stick reaches the core")
	_ok(model.get_unsupported_button_mask() & (1 << ControllerBindings.JOYPAD_R2) != 0, "keys/nor R2")
	var enter := model.keys["KeyEnterPivot"]["node"] as Node3D
	var rest := enter.position
	model.animate_controls(1 << ControllerBindings.JOYPAD_START, Vector2.ZERO, Vector2.ZERO)
	await get_tree().create_timer(0.15).timeout
	_ok(enter.position.distance_to(rest) > 0.0008, "keys/START pushes ENTER in")
	model.on_power_off()
	await get_tree().create_timer(0.15).timeout
	_ok(enter.position.distance_to(rest) < 0.0001, "keys/switched off, it is out")


func _t_power() -> void:
	var sys := await _calc()
	var model := sys.get_model() as RetroSystemModelTI83
	var slots := CellSlots.of(sys)
	_ok(slots != null and slots.seats().size() == 4, "power/four places for AAA", str(slots.seats() if slots != null else []))
	if slots == null:
		return
	var input := PowerInput.of(sys)
	_ok(not bool(input.own_supply().get("supplied", true)), "power/empty, it has no power")
	_ok(slots.is_blocked(), "power/the door shuts them in")
	var cover := CoverSlots.of(sys).slot(RetroSystemModelTI83.COVER) if CoverSlots.of(sys) != null else null
	_ok(cover != null and cover.picked_up_object != null, "power/the door is on")
	if cover == null:
		return
	cover.drop_object()
	await _wait(6)
	_ok(not slots.is_blocked(), "power/the door off, they are open")
	for seat: String in slots.seats():
		var cell := ScenePersistence.instantiate("battery_aaa") as BatteryCell
		cell.freeze = true
		cell.position = Vector3(0, 3, 0)
		add_child(cell)
		_spawned.append(cell)
		slots.slot(seat).pick_up_object(cell)
	await _wait(30)
	_ok(bool(input.own_supply().get("supplied", false)), "power/four cells in, it has", str(input.own_supply()))
	var body := AABB(-model.body_size * 0.5, model.body_size)
	for cell: Node3D in slots.cells().values().map(func(c: Array) -> Node3D: return c[0]):
		_ok(body.has_point(model.global_transform.affine_inverse() * cell.global_position), "power/%s lies in the body" % cell.name)


func _t_card() -> void:
	var sys := await _calc()
	var model := sys.get_model() as RetroSystemModelTI83
	var cart := _card("ti_83")
	await _wait(4)
	_ok(sys.accepts_media(cart), "card/it takes a TI-83 program")
	sys.restore_cartridge(cart)
	await _wait(30)
	var at := model.global_transform.affine_inverse() * cart.global_transform
	_ok(at.basis.y.dot(Vector3.BACK) > 0.99, "card/its contacts are in, its grip toward the player", str(at.basis))
	_ok(at.basis.z.dot(Vector3.UP) > 0.99, "card/its label up", str(at.basis))
	var box := at * AABB(-model.cart_size * 0.5, model.cart_size)
	var half := model.body_size * 0.5
	var proud := box.end.z - half.z
	_ok(proud > 0.003 and proud < 0.016 and box.position.y > -half.y and box.end.y < half.y,
		"card/it stands out of the bottom edge, between the case's halves", str(box))


func _t_case() -> void:
	var sys := await _calc()
	var model := sys.get_model() as RetroSystemModelTI83
	var stand := await _stand("ti83_slide_case")
	_ok(stand != null, "case/it can be spawned")
	if stand == null:
		return
	stand.restore_console(sys)
	await _wait(20)
	_ok(stand.seated_console() == sys, "case/it takes the calculator")
	var at := stand.global_transform.affine_inverse() * model.global_transform
	_ok(at.basis.y.dot(Vector3.DOWN) > 0.99, "case/face down", str(at.basis))
	var box := at * AABB(-model.body_size * 0.5, model.body_size)
	_ok(absf(box.get_center().x) < 0.001 and box.position.y > 0.002 and box.position.y < 0.006, "case/on its floor, between its walls", str(box))
	_ok(model.in_case() and not model._keys_live, "case/its keys are out of reach")
	stand.mount().drop_object()
	await _wait(6)
	_ok(not model.in_case() and model._keys_live, "case/out, they are back")


func _t_cables() -> void:
	var one := await _calc()
	var two := await _calc()
	var lead := await _object("ti_link_cable")
	var graph := await _object("ti_graph_link")
	_ok(lead is UnwiredLinkCable and graph is UnwiredLinkCable, "cables/both can be spawned")
	if lead == null or graph == null:
		return
	var a := lead.get_node("PlugA0") as RcaPlug
	var b := lead.get_node("PlugB0") as RcaPlug
	var port := one.get_model().get_node("LinkPort") as LinkPort
	var port2 := two.get_model().get_node("LinkPort") as LinkPort
	var box_port := graph.get_node("PlugB0/LinkPort") as LinkPort
	_ok(_fits(a, port) and _fits(b, port) and _fits(b, box_port), "cables/its plugs fit a calculator and the Graph Link")
	_ok(not _fits(graph.get_node("PlugA0"), port) and not _fits(graph.get_node("PlugB0"), port), "cables/the Graph Link's own ends do not")
	port.pick_up_object(a)
	port2.pick_up_object(b)
	await _wait(20)
	_ok(a.seated_port() == port and b.seated_port() == port2, "cables/two calculators can be joined")
	var at := one.get_model().global_transform.affine_inverse() * a.global_transform
	_ok(at.basis.z.dot(Vector3.FORWARD) > 0.99, "cables/the plug goes in from the bottom edge", str(at.basis))
	var rec := _saved_again(lead)
	_ok((rec.get("plugs", []) as Array).size() == 2, "cables/both ends are saved", str(rec))
	port2.drop_object()
	await _wait(6)
	box_port.pick_up_object(b)
	await _wait(20)
	_ok(b.seated_port() == box_port, "cables/a plug goes in the box")
	var seat: Dictionary = (lead as CompositeCable)._seat_of(b)
	_ok(seat.get("owner") == graph and seat.get("port", "") == "LinkPort", "cables/and is saved as in it", str(seat))
	_ok(CompositeCable.port_named(graph, "LinkPort") == box_port, "cables/where a load finds it")
