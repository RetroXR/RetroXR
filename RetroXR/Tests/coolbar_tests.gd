## The MORAL i9, the Coolbar platform's phone (docs/dev/coolbar.md): its tables, keys, touch screen and memory card.
##
##   godot --headless --path RetroXR res://Tests/coolbar_tests.tscn
##   godot --headless --path RetroXR res://Tests/coolbar_tests.tscn -- --only=screen
extends "res://Tests/pocket_device_suite.gd"


func _ready() -> void:
	_run("coolbar", [["tables", _t_tables], ["body", _t_body], ["keys", _t_keys], ["screen", _t_screen], ["card", _t_card]])


func _t_tables() -> void:
	_eq(SystemModelRegistry.resolve("", "coolbar").get("id", ""), "nicai_i9_primitive", "tables/a Coolbar phone is the i9")
	_eq(MediaDimensions.cart_size("coolbar"), Vector3(0.011, 0.015, 0.001), "tables/its card is a microSD")
	_offered("coolbar", ["trs_cable", "headphones"])


func _t_body() -> void:
	var sys := await _machine("coolbar")
	var model := sys.get_model() as RetroSystemModelNicaiI9
	_ok(model != null, "body/the phone is worn")
	if model == null:
		return
	var box := _drawn(model)
	_ok(absf(box.size.x - 0.0586) < 0.002 and absf(box.size.z - 0.1152) < 0.001 and absf(box.size.y - 0.0121) < 0.0015,
		"body/58.6 x 115.2 x 12.1 mm", str(box.size))
	_eq(model.keys.size(), 6, "body/three keys, the camera's, and the rocker's two ends")
	_ok(sys.get_node_or_null("PhonesOut") is TrsPort, "body/it has a headphone jack")
	_ok(bool(PowerInput.of(sys).own_supply().get("supplied", false)), "body/its battery is inside")


func _t_keys() -> void:
	var sys := await _machine("coolbar")
	var model := sys.get_model() as RetroSystemModelNicaiI9
	var host := _stub(sys)
	for row: Array in [["KeyCallPivot", ControllerBindings.JOYPAD_A], ["KeyCenterPivot", ControllerBindings.JOYPAD_START]]:
		(model.keys[row[0]]["button"] as VRButton).button_pressed.emit()
		var merged := model.poke_merge(0, 0, 0, 0, 0, 32767)
		_eq(merged["btn"], 1 << int(row[1]), "keys/%s is its RetroPad button" % row[0])
		await get_tree().create_timer(0.3).timeout
		_eq(model.poke_merge(0, 0, 0, 0, 0, 32767)["btn"], 0, "keys/%s is let go" % row[0])
	(model.keys["KeyEndPivot"]["button"] as VRButton).button_pressed.emit()
	_eq(model.poke_merge(0, 0, 0, 0, 0, 32767)["btn"], 1 << ControllerBindings.JOYPAD_B, "keys/End is the right soft key")
	await get_tree().create_timer(0.3).timeout
	_eq(host.toggles, 0, "keys/a tap on End does not switch it off")
	# Held a second and a half: the button is made to say so.
	model._act(model.keys["KeyEndPivot"], true)
	await get_tree().create_timer(1.7).timeout
	_eq([host.toggles, host.is_powered_on], [1, false], "keys/End held switches it off")
	await _tap(model, "KeyEndPivot")
	_eq([host.toggles, host.is_powered_on], [2, true], "keys/and a press switches it on")
	model.set_volume(0.5)
	var went := await _tap(model, "VolumeUp")
	_ok(is_equal_approx(host.volume, 0.6) and went > 0.00005, "keys/the rocker's top is louder, and it tilts", "%s %s" % [host.volume, went])
	await _tap(model, "VolumeDown")
	await _tap(model, "VolumeDown")
	_ok(is_equal_approx(host.volume, 0.4), "keys/its bottom quieter", str(host.volume))


func _t_screen() -> void:
	var sys := await _machine("coolbar")
	var model := sys.get_model() as RetroSystemModelNicaiI9
	var pad := model._touch_pad
	_ok(pad != null, "screen/the picture takes a touch")
	if pad == null:
		return
	var into := model.global_transform.affine_inverse() * pad.global_transform
	_ok(into.basis.y.normalized().dot(Vector3.UP) > 0.999 and into.basis.z.normalized().dot(Vector3.BACK) > 0.999,
		"screen/upright, out of the glass and down the picture", str(into.basis))
	model.fit_picture(Vector2(240, 320))
	_ok((model._screen.mesh as QuadMesh).size.is_equal_approx(Vector2(0.04286, 0.04286 * 320.0 / 240.0)), "screen/a 3:4 picture is as wide as the panel",
		str((model._screen.mesh as QuadMesh).size))
	model.fit_picture(Vector2(400, 240))
	into = model.global_transform.affine_inverse() * model._screen.global_transform
	_ok(into.basis.y.normalized().dot(Vector3.RIGHT) > 0.999, "screen/a wide picture lies on its side, its top to the right", str(into.basis))
	var size := (model._screen.mesh as QuadMesh).size
	_ok(size.x > 0.069 and size.y < 0.0429, "screen/as large as the panel lets it", str(size))
	into = model.global_transform.affine_inverse() * pad.global_transform
	_ok(into.basis.z.normalized().dot(Vector3.LEFT) > 0.999 and pad.pad_size.is_equal_approx(size), "screen/and the touch turns with it", str(into.basis))


func _t_card() -> void:
	var sys := await _machine("coolbar")
	var model := sys.get_model() as RetroSystemModelNicaiI9
	var cart := _card("coolbar")
	await _wait(4)
	_ok(sys.accepts_media(cart), "card/it takes a Coolbar card")
	sys.restore_cartridge(cart)
	await _wait(30)
	var at := model.global_transform.affine_inverse() * cart.global_transform
	_ok(at.basis.y.dot(Vector3.LEFT) > 0.99, "card/it goes in the left side, its contacts first", str(at.basis))
	_ok(at.basis.z.dot(Vector3.UP) > 0.99, "card/its label up", str(at.basis))
	var box := at * AABB(-model.cart_size * 0.5, model.cart_size)
	var half := model.body_size * 0.5
	var proud := -half.x - box.position.x
	_ok(proud > 0.003 and proud < 0.009, "card/a third of it stands out", "%.1f mm" % (proud * 1000.0))
	_ok(box.position.y > -half.y and box.end.y < half.y, "card/between the front and the back", str(box))
