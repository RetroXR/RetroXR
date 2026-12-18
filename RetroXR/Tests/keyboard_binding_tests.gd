## keyboard_binding_tests -- the player's real keyboard bound to a machine or a RetroKeyboard
## (PhysicalKeyboard), and every key to a core passing RetroSystem._core_key so the model hears it
## (RetroSystemModel.on_core_key).
##
## No core runs: each machine's keys go to `core_key_sink` instead of its Libretro node, and
## "powered on" is the flag alone. Key events are made by hand and handed to the binding the way
## `_unhandled_key_input` hands them; a headset is `PhysicalKeyboard.xr_override`.
##
##   "$godot" --headless --path RetroXR res://Tests/keyboard_binding_tests.tscn
extends "res://Tests/test_suite.gd"

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const KEYBOARD_SCENE := "res://Scenes/Objects/peripherals/retro_keyboard.tscn"

const RK_A := 97
const RK_RETURN := 13
const RK_LSHIFT := 304
const RK_F1 := 282
const RK_F3 := 284
const RK_SCROLLOCK := 302

var _spawned: Array = []


## A model that writes down what it hears, and (with `echo`) presses a key back from inside the hook.
class KeyModel extends RetroSystemModel:
	var heard: Array = []
	var host: Node = null
	var echo := false

	func on_core_key(retrok: int, down: bool) -> void:
		heard.append([retrok, down])
		if echo and host != null:
			host.call("_core_key", retrok, down)


func _ready() -> void:
	suite_tag = "kbd"
	get_tree().create_timer(90.0).timeout.connect(func() -> void:
		print("[kbd] FAIL  timed out")
		get_tree().quit(1))
	PhysicalKeyboard.xr_override = true
	await _offered()
	await _system_binding()
	await _releases()
	await _one_target()
	await _model_keys()
	await _retro_keyboard()
	await _persistence()
	await _desktop_point()
	await _board_point()
	await _menu_row("c64")
	await _menu_row("vic20")
	await _unbind_no_crouch()
	PhysicalKeyboard.xr_override = null
	await _clear()
	_finish()


## Ctrl+F12 unbinds while Ctrl, which is crouch, is still down: walking and crouching stay blocked until the
## chord is let go (the owner crouched on every Ctrl+F12, 2026-12-10).
func _unbind_no_crouch() -> void:
	PhysicalKeyboard.xr_override = false
	var loco := LocomotionManager.new()
	loco.name = "LocomotionManager"
	add_child(loco)
	_spawned.append(loco)
	var c64 := await _machine("c64")
	_wire(c64, [])
	c64.is_powered_on = true
	PhysicalKeyboard.bind_system(c64)
	await _wait(2)
	Input.parse_input_event(_key(KEY_CTRL, true, false, KEY_LOCATION_LEFT, true))
	Input.parse_input_event(_key(KEY_F12, true, false, KEY_LOCATION_UNSPECIFIED, true))
	await _wait(3)
	_ok(not PhysicalKeyboard.bound_to(c64), "chord/Ctrl+F12 unbinds")
	_ok(loco.is_blocked(LocomotionManager.CHANNEL_DESKTOP_MOVE),
		"chord/while Ctrl (crouch) is still down, walking and crouching stay blocked")
	Input.parse_input_event(_key(KEY_F12, false, false, KEY_LOCATION_UNSPECIFIED, true))
	Input.parse_input_event(_key(KEY_CTRL, false, false, KEY_LOCATION_LEFT))
	await _wait(3)
	_ok(not loco.is_blocked(LocomotionManager.CHANNEL_DESKTOP_MOVE), "chord/once the chord is let go, walking is the player's again")
	PhysicalKeyboard.xr_override = true
	await _clear()


# ── helpers ───────────────────────────────────────────────────────────────────

func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


## Wait until `cond` holds: frames AND seconds must both run out (headless frames are fast, and one stalled frame
## can use up a deadline by itself).
func _until(cond: Callable, frames := 300, seconds := 10.0) -> bool:
	var start := Time.get_ticks_msec()
	var i := 0
	while not bool(cond.call()):
		if i >= frames and Time.get_ticks_msec() - start > int(seconds * 1000.0):
			return false
		i += 1
		await get_tree().process_frame
	return true


func _machine(systemid: String) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = systemid
	sys.position = Vector3(_spawned.size() * 2.0, 0, 0)
	sys.freeze = true
	add_child(sys)
	_spawned.append(sys)
	await _wait(6)
	return sys


## The machine's model swapped for a KeyModel (the built one kept, to put back), its keys into `sent`.
func _wire(sys: RetroSystem, sent: Array) -> KeyModel:
	var model := KeyModel.new()
	model.host = sys
	sys.set_meta("real_model", sys._model)
	sys._model = model
	_spawned.append(model)
	sys.core_key_sink = func(code: int, down: bool) -> void: sent.append([code, down])
	return model


func _key(keycode: Key, pressed: bool, echo := false, location := KEY_LOCATION_UNSPECIFIED,
		ctrl := false) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = keycode
	e.pressed = pressed
	e.echo = echo
	e.location = location
	e.ctrl_pressed = ctrl
	return e


func _clear() -> void:
	for n: Object in _spawned:
		if n is RetroSystem and is_instance_valid(n) and (n as RetroSystem).has_meta("real_model"):
			(n as RetroSystem)._model = (n as RetroSystem).get_meta("real_model")
	for n: Object in _spawned:
		if is_instance_valid(n):
			if n is Node and (n as Node).is_inside_tree():
				(n as Node).queue_free()
			elif not (n is RefCounted):
				n.free()
	_spawned.clear()
	await _wait(6)


# ── cases ─────────────────────────────────────────────────────────────────────

func _offered() -> void:
	var c64 := await _machine("c64")
	var snes := await _machine("snes")
	_ok(PhysicalKeyboard.offered_for(c64), "offer/a home computer offers Physical Keyboard in a headset")
	_ok(not PhysicalKeyboard.offered_for(snes), "offer/a console with no keys does not")
	var keyed := KeyModel.new()
	_spawned.append(keyed)
	snes.set_meta("real_model", snes._model)
	snes._model = keyed
	_ok(not PhysicalKeyboard.offered_for(snes), "offer/nor one whose model has none (builtin_keyboard false)")
	PhysicalKeyboard.xr_override = false
	_ok(PhysicalKeyboard.offered_for(c64), "offer/on a desktop it is offered too")
	PhysicalKeyboard.xr_override = true
	await _clear()


func _system_binding() -> void:
	var c64 := await _machine("c64")
	var other := await _machine("c64")
	var sent: Array = []
	var other_sent: Array = []
	var model := _wire(c64, sent)
	var other_model := _wire(other, other_sent)
	var pk := PhysicalKeyboard.bind_system(c64)
	_ok(PhysicalKeyboard.bound_to(c64) and PhysicalKeyboard.current() == pk, "bind/the machine is bound")
	_ok(not pk.handle_key(_key(KEY_A, true)), "bind/powered off: the key is not the machine's")
	_eq(sent, [], "bind/powered off: nothing reaches the core")
	c64.is_powered_on = true
	_ok(pk.handle_key(_key(KEY_A, true)), "bind/powered on: the key is consumed")
	_eq(sent, [[RK_A, true]], "bind/A down reaches that machine's core")
	_eq(model.heard, [[RK_A, true]], "bind/and its model hears it (on_core_key)")
	_eq(other_sent, [], "bind/the other machine's core gets nothing")
	_eq(other_model.heard, [], "bind/nor its model")
	pk.handle_key(_key(KEY_A, true, true))
	pk.handle_key(_key(KEY_A, true, true))
	_eq(sent.size(), 1, "repeat/auto-repeat (echo) sends nothing more")
	_ok(pk.handle_key(_key(KEY_B, true, true)) and sent.size() == 1,
		"repeat/an echo of a key pressed before the binding was live is consumed and sends nothing")
	pk.handle_key(_key(KEY_A, true))
	_eq(sent.size(), 1, "repeat/a second press of a key already down sends nothing")
	pk.handle_key(_key(KEY_A, false))
	_eq(sent, [[RK_A, true], [RK_A, false]], "bind/A up follows")
	_eq(model.heard, [[RK_A, true], [RK_A, false]], "bind/on_core_key (code, true) then (code, false)")
	pk.handle_key(_key(KEY_A, false))
	_eq(sent.size(), 2, "repeat/a release of a key not down sends nothing")
	pk.handle_key(_key(KEY_F1, true))
	pk.handle_key(_key(KEY_ENTER, true))
	_eq(sent.slice(2), [[RK_F1, true], [RK_RETURN, true]], "keys/F1 and RETURN translate")
	pk.release_all("test")
	sent.clear()
	PhysicalKeyboard.xr_override = false
	_ok(pk.handle_key(_key(KEY_A, true)), "desktop/on a desktop a bound keyboard is live: the key is the machine's")
	_eq(sent, [[RK_A, true]], "desktop/and it reaches the core")
	pk.release_all("test")
	sent.clear()
	PhysicalKeyboard.xr_override = true
	# Ctrl+F12 through the node's own input callback: unbinding takes it out of the tree mid-call, and it
	# then has no viewport to mark the event on (the owner's crash, 2026-12-10).
	pk._unhandled_key_input(_key(KEY_F12, true, false, KEY_LOCATION_UNSPECIFIED, true))
	await _wait(2)
	_ok(not PhysicalKeyboard.bound_to(c64), "unbind/Ctrl+F12 through the input callback unbinds without an error")
	await _clear()


func _releases() -> void:
	var c64 := await _machine("c64")
	var sent: Array = []
	_wire(c64, sent)
	c64.is_powered_on = true
	var pk := PhysicalKeyboard.bind_system(c64)
	pk.handle_key(_key(KEY_A, true))
	pk.handle_key(_key(KEY_SHIFT, true, false, KEY_LOCATION_LEFT))
	_eq(sent, [[RK_A, true], [RK_LSHIFT, true]], "release/A and left SHIFT down")
	sent.clear()
	PhysicalKeyboard.unbind(c64)
	await _wait(2)
	sent.sort()
	_eq(sent, [[RK_A, false], [RK_LSHIFT, false]], "release/unbinding lets every key go")
	_ok(not PhysicalKeyboard.bound_to(c64) and PhysicalKeyboard.current() == null, "release/and the binding is gone")

	pk = PhysicalKeyboard.bind_system(c64)
	sent.clear()
	pk.handle_key(_key(KEY_A, true))
	c64.is_powered_on = false
	pk._process(0.0)
	_eq(sent, [[RK_A, true], [RK_A, false]], "release/power off lets the key go")
	c64.is_powered_on = true
	pk._process(0.0)
	sent.clear()
	pk.handle_key(_key(KEY_A, true))
	pk._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_eq(sent, [[RK_A, true], [RK_A, false]], "release/losing focus lets the key go")
	sent.clear()
	pk.handle_key(_key(KEY_A, true))
	sent.clear()
	c64.remove_child(pk)
	_eq(sent, [[RK_A, false]], "release/leaving the tree (scene change, despawn) lets the key go")
	c64.add_child(pk)
	pk.handle_key(_key(KEY_A, true))
	sent.clear()
	_ok(pk.handle_key(_key(KEY_F12, true, false, KEY_LOCATION_UNSPECIFIED, true)), "unbind/Ctrl+F12 is the binding's, consumed")
	_eq(sent, [[RK_A, false]], "unbind/Ctrl+F12 lets the key go")
	_ok(not PhysicalKeyboard.bound_to(c64), "unbind/and unbinds the keyboard")
	await _clear()


func _one_target() -> void:
	var a := await _machine("c64")
	var b := await _machine("c64")
	var a_sent: Array = []
	var b_sent: Array = []
	_wire(a, a_sent)
	_wire(b, b_sent)
	a.is_powered_on = true
	b.is_powered_on = true
	var pa := PhysicalKeyboard.bind_system(a)
	pa.handle_key(_key(KEY_A, true))
	var pb := PhysicalKeyboard.bind_system(b)
	await _wait(2)
	_ok(not PhysicalKeyboard.bound_to(a) and PhysicalKeyboard.bound_to(b),
		"one/one keyboard, one target: binding a second frees the first")
	_eq(a_sent, [[RK_A, true], [RK_A, false]], "one/and the first's held key is let go")
	pb.handle_key(_key(KEY_A, true))
	_eq(b_sent, [[RK_A, true]], "one/keys now go to the second")
	PhysicalKeyboard.unbind(b)
	await _clear()


func _model_keys() -> void:
	var c64 := await _machine("c64")
	var sent: Array = []
	var model := _wire(c64, sent)
	c64._core_key(RK_RETURN, true)
	c64._core_key(RK_RETURN, false)
	_eq(model.heard, [[RK_RETURN, true], [RK_RETURN, false]], "model/a key the model presses itself is heard too")
	model.heard.clear()
	sent.clear()
	model.echo = true
	c64._core_key(RK_A, true)
	_eq(model.heard, [[RK_A, true]], "model/a model that presses back from the hook is not called again (no loop)")
	_eq(sent.size(), 2, "model/both presses reach the core")
	await _clear()


func _retro_keyboard() -> void:
	var c64 := await _machine("c64")
	var sent: Array = []
	var model := _wire(c64, sent)
	c64.is_powered_on = true
	var kb := (load(KEYBOARD_SCENE) as PackedScene).instantiate() as RetroKeyboard
	kb.position = Vector3(0, 2, 0)
	kb.freeze = true
	add_child(kb)
	_spawned.append(kb)
	await _wait(4)
	var row: Array = kb.options_choices()
	_ok(row.size() == 1 and str(row[0]["caption"]) == "Physical keyboard" and int(row[0]["selected"]) == 0,
		"board/its menu offers Physical keyboard, None chosen", str(row))
	_ok(str(row[0]["note"]).contains("Ctrl+F12"), "board/its note says Ctrl+F12 unbinds")
	PhysicalKeyboard.xr_override = false
	_eq(kb.options_choices().size(), 1, "board/on a desktop the row is there too")
	PhysicalKeyboard.xr_override = true
	kb.options_choose(0, 1)
	var pk := PhysicalKeyboard.of(kb)
	_ok(pk != null, "board/choosing Keyboard binds it")
	_ok(not pk.handle_key(_key(KEY_A, true)), "board/unplugged: the key is not its")
	kb._connected_system = c64
	kb._port_index = 0
	var idx: int = kb._key_index_by_code.get(RK_A, -1)
	var cap := kb._keys[idx]["mesh"] as MeshInstance3D if idx >= 0 else null
	var rest := cap.position.y if cap != null else 0.0
	_ok(pk.handle_key(_key(KEY_A, true)), "board/plugged: the key is its")
	_eq(sent, [[RK_A, true]], "board/A reaches the machine it is plugged into")
	_eq(model.heard, [[RK_A, true]], "board/and the machine's model hears it")
	_ok(cap != null and cap.position.y < rest, "board/its own A cap sinks")
	sent.clear()
	kb.on_unplugged()
	_eq(sent, [[RK_A, false]], "board/unplugging lets the key go")
	_ok(cap != null and is_equal_approx(cap.position.y, rest), "board/and the cap comes back up")
	# The desktop's F3 capture path goes through the same _core_key: the model hears it.
	kb._connected_system = c64
	kb._port_index = 0
	model.heard.clear()
	kb._handle_os_key(_key(KEY_ENTER, true), true)
	_eq(model.heard, [[RK_RETURN, true]], "capture/a captured key reaches the model too")
	kb._release_all()
	_eq(model.heard, [[RK_RETURN, true], [RK_RETURN, false]], "capture/and letting capture go lets it go")
	kb.options_choose(0, 0)
	_ok(not PhysicalKeyboard.bound_to(kb), "board/None unbinds")
	kb.on_unplugged()
	await _clear()


func _persistence() -> void:
	var c64 := await _machine("c64")
	var persist := ScenePersistence.new("keyboard_binding_test")
	var entry := persist._serialize_system(c64, 1, c64, {})
	_ok(not entry.has("physical_keyboard"), "save/an unbound machine adds nothing")
	PhysicalKeyboard.bind_system(c64)
	c64.f11_to_game = true
	entry = persist._serialize_system(c64, 1, c64, {})
	_ok(not entry.has("physical_keyboard"), "save/a bound machine saves no binding (it is the session's)")
	_ok(entry.get("f11_to_game", false) == true, "save/its F11 setting is saved")
	PhysicalKeyboard.unbind(c64)
	c64.f11_to_game = false
	entry["physical_keyboard"] = true
	var back := persist._load_system(entry) as RetroSystem
	_ok(back != null and not PhysicalKeyboard.bound_to(back),
		"save/an old save's binding is read past: it loads unbound, the keys the player's")
	_ok(back != null and back.f11_to_game, "save/and the F11 setting comes back")
	if back != null:
		back.free()
	var plain := persist._load_system(persist._serialize_system(c64, 1, c64, {})) as RetroSystem
	_ok(plain != null and not PhysicalKeyboard.bound_to(plain), "save/an unbound one comes back unbound")
	if plain != null:
		plain.free()
	await _clear()


## A real key event through the input path (the autoload DesktopKeyboardBind and the bound machine's own
## node hear it as the player's would).
func _press(keycode: Key) -> void:
	Input.parse_input_event(_key(keycode, true))
	await _wait(2)
	Input.parse_input_event(_key(keycode, false))
	await _wait(2)


func _aim(cam: Camera3D, at: Node3D) -> void:
	cam.global_position = at.global_position + Vector3(0.0, 0.5, 0.8)
	cam.look_at(at.global_position + Vector3(0.0, 0.03, 0.0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	await _wait(2)


## F3 aimed at a keyboard OBJECT put down (from PR #35): binds the real keyboard to it; a put-down board's hint says
## so (its capture row is for when it is held); live, a hold lets go. And its entry saves no binding.
func _board_point() -> void:
	PhysicalKeyboard.xr_override = false
	var c64 := await _machine("c64")
	var sent: Array = []
	_wire(c64, sent)
	c64.is_powered_on = true
	var kb := (load(KEYBOARD_SCENE) as PackedScene).instantiate() as RetroKeyboard
	kb.position = c64.position + Vector3(0.0, 0.0, 0.6)
	kb.freeze = true
	add_child(kb)
	_spawned.append(kb)
	await _wait(4)
	var cam := Camera3D.new()
	add_child(cam)
	_spawned.append(cam)
	cam.make_current()
	await _aim(cam, kb)
	await _until(func() -> bool: return PhysicalKeyboard.pointed_target(get_viewport()) == kb)
	_eq(PhysicalKeyboard.pointed_target(get_viewport()), kb, "board/the crosshair on a keyboard put down finds it")
	var hint := kb.get_node_or_null("HeldHint") as HeldHint
	await _until(func() -> bool: return hint != null and hint._rows.any(
		func(r: Array) -> bool: return str(r[3]) == "or F3 — bind keyboard"))
	_ok(hint != null and hint._rows.any(func(r: Array) -> bool: return str(r[3]) == "or F3 — bind keyboard"),
		"board/its hint says F3 binds the keyboard", str(hint._rows) if hint != null else "no hint")
	await _press(KEY_F3)
	await _until(func() -> bool: return PhysicalKeyboard.bound_to(kb))
	_ok(PhysicalKeyboard.bound_to(kb), "board/F3 binds the real keyboard to it")
	_ok(not PhysicalKeyboard.bound_to(c64), "board/not to a machine")
	await _press(KEY_SCROLLLOCK)
	await _until(func() -> bool: return not PhysicalKeyboard.bound_to(kb))
	_ok(not PhysicalKeyboard.bound_to(kb), "board/unplugged (not live), Scroll Lock on it lets go at once")
	# Plugged in, live: a hold lets go.
	kb._connected_system = c64
	kb._port_index = 0
	await _press(KEY_F3)
	await _until(func() -> bool: return PhysicalKeyboard.bound_to(kb))
	var pk := PhysicalKeyboard.of(kb)
	await _until(func() -> bool: return pk != null and pk.is_live())
	Input.parse_input_event(_key(KEY_F3, true))
	await _until(func() -> bool: return not PhysicalKeyboard.bound_to(kb))
	_ok(not PhysicalKeyboard.bound_to(kb), "board/plugged and live, F3 held lets go")
	Input.parse_input_event(_key(KEY_F3, false))
	await _wait(3)
	# Its save: no binding, and an old entry's is read past.
	var persist := ScenePersistence.new("keyboard_binding_test")
	kb.set_physical_keyboard(true)
	var entry := persist._serialize_peripheral(kb, 3, kb, {})
	_ok(not entry.has("physical_keyboard"), "board/a bound keyboard saves no binding")
	kb.set_physical_keyboard(false)
	entry["physical_keyboard"] = true
	var kb2 := (load(KEYBOARD_SCENE) as PackedScene).instantiate() as RetroKeyboard
	kb2.freeze = true
	add_child(kb2)
	_spawned.append(kb2)
	await _wait(4)
	persist._restore_peripheral(self, 3, kb2, {}, entry)
	_ok(not PhysicalKeyboard.bound_to(kb2), "board/an old entry's binding is read past")
	kb.on_unplugged()
	PhysicalKeyboard.xr_override = true
	await _clear()


## The Tab menu's Controllers tab, "Physical Keyboard" -> "Keyboard" (CoreOptions2D.keyboard_binding_changed ->
## CoreOptionsPanel -> bind_system), on a desktop: the machine is bound and its glyph stands on the table in front of it.
func _menu_row(systemid: String) -> void:
	PhysicalKeyboard.xr_override = false
	var sys := await _machine(systemid)
	var table := StaticBody3D.new()
	var top := CollisionShape3D.new()
	top.shape = BoxShape3D.new()
	(top.shape as BoxShape3D).size = Vector3(1.2, 0.04, 0.8)
	top.position = Vector3(0.0, -0.02, 0.0)
	table.add_child(top)
	table.position = sys.position
	add_child(table)
	_spawned.append(table)
	var panel := sys.get_node("CoreOptionsPanel") as CoreOptionsPanel
	var cam := Camera3D.new()
	add_child(cam)
	_spawned.append(cam)
	panel.show_for(sys, cam)
	var row: Node = null
	for i in 60:
		await _wait(1)
		row = panel.find_child("PhysicalKeyboardRow", true, false)
		if row != null:
			break
	_ok(row != null, "menu/%s: the Controllers tab has the Physical Keyboard row" % systemid)
	if row == null:
		PhysicalKeyboard.xr_override = true
		await _clear()
		return
	row.call("_on_item_pressed", "keyboard")
	await _wait(35)
	_ok(PhysicalKeyboard.bound_to(sys), "menu/%s: choosing Keyboard binds the machine" % systemid)
	var glyph := sys.get_node_or_null(PhysicalKeyboard.GLYPH_NODE) as Label3D
	_ok(glyph != null and glyph.is_visible_in_tree(), "menu/%s: its glyph shows" % systemid)
	if glyph != null:
		var body := AABB()
		var boxes := ScrollLockCapture.body_boxes(sys)
		for i in boxes.size():
			body = boxes[i] if i == 0 else body.merge(boxes[i])
		var world_body := sys.global_transform * body
		var g := glyph.global_position
		var table_y := table.global_position.y
		_ok(not boxes.is_empty() and not world_body.has_point(g), "menu/%s: the glyph is outside the machine" % systemid,
			"glyph %s, body %s" % [str(g), str(world_body)])
		_ok(glyph.position.z > body.end.z, "menu/%s: in front of its front edge" % systemid,
			"glyph z %.3f, edge %.3f" % [glyph.position.z, body.end.z])
		_ok(g.y - PhysicalKeyboard.GLYPH_SIZE * 0.5 >= table_y - 0.001 and g.y < table_y + 0.1,
			"menu/%s: standing on the table, not under it" % systemid, "glyph y %.3f, table %.3f" % [g.y, table_y])
	row.call("_on_item_pressed", "none")
	await _wait(3)
	_ok(not PhysicalKeyboard.bound_to(sys) and sys.get_node_or_null(PhysicalKeyboard.GLYPH_NODE) == null,
		"menu/%s: None unbinds it and the glyph goes" % systemid)
	panel.hide_panel()
	PhysicalKeyboard.xr_override = true
	await _clear()


func _desktop_point() -> void:
	PhysicalKeyboard.xr_override = false
	var c64 := await _machine("c64")
	var snes := await _machine("snes")
	var sent: Array = []
	_wire(c64, sent)
	var cam := Camera3D.new()
	add_child(cam)
	_spawned.append(cam)
	cam.make_current()
	await _aim(cam, snes)
	_eq(PhysicalKeyboard.pointed_computer(get_viewport()), null, "point/a console with no keys is not a computer pointed at")
	await _press(KEY_F3)
	_ok(not PhysicalKeyboard.bound_to(snes), "point/F3 on it binds nothing")
	await _aim(cam, c64)
	_eq(PhysicalKeyboard.pointed_computer(get_viewport()), c64, "point/the crosshair on a computer finds it")
	var hint := c64.get_node_or_null("HeldHint") as HeldHint
	_ok(hint != null and hint._rows.any(func(r: Array) -> bool: return r[0] == PhysicalKeyboard.ROW_BIND),
		"hint/pointing at it puts the bind row on its hint")

	await _press(KEY_F3)
	var pk := PhysicalKeyboard.of(c64)
	_ok(pk != null and PhysicalKeyboard.current() == pk, "point/F3 on a pointed computer binds it")
	var glyph := c64.get_node_or_null(PhysicalKeyboard.GLYPH_NODE) as Label3D
	_ok(glyph != null and glyph.visible, "glyph/bound: the keyboard glyph is shown")
	if glyph != null:
		var front := 0.0
		for box: AABB in ScrollLockCapture.body_boxes(c64):
			front = maxf(front, box.end.z)
		_ok(glyph.position.z > front and glyph.position.y >= -0.001 and glyph.position.y < 0.05,
			"glyph/on the table in front of its +Z edge", str(glyph.position) + " front " + str(front))
		_ok(glyph.modulate.a < 1.0, "glyph/dimmed while switched off (the keys do not reach it)")
	_ok(hint != null and hint._rows.any(func(r: Array) -> bool: return r[0] == PhysicalKeyboard.ROW_UNBIND),
		"hint/bound: the row offers unbinding")

	await _press(KEY_F3)
	_ok(not PhysicalKeyboard.bound_to(c64), "point/F3 again on it (switched off) unbinds")
	await _wait(2)
	_eq(c64.get_node_or_null(PhysicalKeyboard.GLYPH_NODE), null, "glyph/gone once unbound")

	# Switched on, a TAP of F3 or Scroll Lock is the C64's key (sent as it comes up, held TAP_DOWN_MS); a HOLD
	# lets go (from PR #35: one rule on every machine).
	c64.is_powered_on = true
	await _press(KEY_SCROLLLOCK)
	_ok(PhysicalKeyboard.bound_to(c64), "point/Scroll Lock binds it too")
	await _wait(2)
	glyph = c64.get_node_or_null(PhysicalKeyboard.GLYPH_NODE) as Label3D
	_ok(glyph != null and glyph.visible and is_equal_approx(glyph.modulate.a, 1.0), "glyph/full while the keys reach it")
	sent.clear()
	await _press(KEY_F3)
	await _until(func() -> bool: return sent.has([RK_F3, false]))
	_ok(PhysicalKeyboard.bound_to(c64), "live/a tap of F3 on the bound, running C64 is its own key: still bound")
	_eq(sent, [[RK_F3, true], [RK_F3, false]], "live/and it reaches its core: down, then up a moment later")
	sent.clear()
	await _press(KEY_SCROLLLOCK)
	await _until(func() -> bool: return sent.has([RK_SCROLLOCK, false]))
	_ok(PhysicalKeyboard.bound_to(c64), "live/a tap of Scroll Lock is its key too: still bound")
	_eq(sent, [[RK_SCROLLOCK, true], [RK_SCROLLOCK, false]], "live/and reaches its core")
	sent.clear()
	Input.parse_input_event(_key(KEY_F3, true))
	await _until(func() -> bool: return not PhysicalKeyboard.bound_to(c64))
	_ok(not PhysicalKeyboard.bound_to(c64), "live/F3 HELD lets go")
	_eq(sent, [], "live/and a held F3 never reaches the core")
	Input.parse_input_event(_key(KEY_F3, false))
	await _wait(3)
	_ok(not PhysicalKeyboard.bound_to(c64), "live/and its release binds nothing again")

	# Another computer bound and live does not keep F3 from the one pointed at.
	var other := await _machine("c64")
	_wire(other, [])
	other.is_powered_on = true
	PhysicalKeyboard.bind_system(other)
	await _aim(cam, c64)
	await _press(KEY_F3)
	_ok(PhysicalKeyboard.bound_to(c64) and not PhysicalKeyboard.bound_to(other),
		"point/F3 on a computer while another is bound moves the binding to it")
	PhysicalKeyboard.unbind(c64)

	# A held device that could capture has the press: nothing is bound.
	var held := Node3D.new()
	add_child(held)
	_spawned.append(held)
	var cap := ScrollLockCapture.attach(held, func() -> bool: return true, 0xF11C)
	await _press(KEY_F3)
	_ok(not PhysicalKeyboard.bound_to(c64), "held/F3 with a held device able to capture binds nothing")
	_ok(not PhysicalKeyboard.desktop_toggle(_key(KEY_F3, true), c64), "held/the desktop verb declines")
	_ok(cap.handle_key(_key(KEY_F3, true)) and cap.is_active(), "held/the held device takes the keys")
	PhysicalKeyboard.bind_system(c64)
	_ok(not PhysicalKeyboard.of(c64).handle_key(_key(KEY_F3, true)), "held/a bound machine leaves F3 to it as well")
	_ok(not (c64.get_node(PhysicalKeyboard.GLYPH_NODE) as Label3D).visible, "glyph/hidden while a held device has the keys")
	cap.release()
	PhysicalKeyboard.unbind(c64)

	# In a headset nothing changes: F3 pointed at a computer binds nothing.
	PhysicalKeyboard.xr_override = true
	await _press(KEY_F3)
	_ok(not PhysicalKeyboard.bound_to(c64), "vr/in a headset F3 does not bind")
	await _clear()
