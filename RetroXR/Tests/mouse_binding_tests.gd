## mouse_binding_tests -- the player's real mouse bound to a computer (in one of its ports) or to a held
## mouse (PhysicalMouse), the "Physical Mouse" rows that bind it, and what a computer's core is told.
##
## No core runs: each machine's moves go to `core_mouse_sink` instead of its Libretro node, "powered on"
## is the flag alone, and a held mouse's own report is read through `_take_move` / `_poll_buttons` with
## its processing off. Mouse events are made by hand and handed to the binding the way `_input` hands
## them; a headset is `PhysicalMouse.xr_override`, a captured desktop cursor `captured_override`.
##
##   "$godot" --headless --path RetroXR res://Tests/mouse_binding_tests.tscn
extends "res://Tests/test_suite.gd"

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const RETRO_MOUSE_SCENE := "res://Scenes/Objects/peripherals/retro_mouse.tscn"
const C1351_MOUSE_SCENE := "res://Scenes/Objects/peripherals/c1351_mouse.tscn"

const LEFT := PhysicalMouse.MOUSE_BTN_LEFT
const RIGHT := PhysicalMouse.MOUSE_BTN_RIGHT
const MIDDLE := PhysicalMouse.MOUSE_BTN_MIDDLE

var _spawned: Array = []


## A console with keys of its own (the Odyssey 2's arrangement): offers the keyboard, not the mouse.
class KeyedModel extends RetroSystemModel:
	func builtin_keyboard() -> bool:
		return true


func _ready() -> void:
	suite_tag = "mouse"
	get_tree().create_timer(90.0).timeout.connect(func() -> void:
		print("[mouse] FAIL  timed out")
		get_tree().quit(1))
	PhysicalMouse.xr_override = true
	await _bits()
	await _offered()
	await _system_binding()
	await _vice_pin()
	await _amiga_port()
	await _releases()
	await _one_target()
	await _desktop()
	await _held_mouse()
	await _held_1351()
	await _persistence()
	await _desk_slide()
	await _menu_row("c64")
	await _menu_row("amiga")
	await _mouse_panel()
	await _desktop_point()
	PhysicalMouse.xr_override = null
	PhysicalMouse.captured_override = null
	await _clear()
	_finish()


# ── helpers ───────────────────────────────────────────────────────────────────

func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _machine(systemid: String) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = systemid
	sys.position = Vector3(_spawned.size() * 2.0, 0, 0)
	sys.freeze = true
	add_child(sys)
	_spawned.append(sys)
	await _wait(6)
	return sys


## The machine's moves into `sent`, as [lib_port, dx, dy, buttons].
func _wire(sys: RetroSystem, sent: Array) -> void:
	sys.core_mouse_sink = func(port: int, dx: int, dy: int, buttons: int) -> void:
		sent.append([port, dx, dy, buttons])


func _move(x: float, y: float) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.relative = Vector2(x, y)
	return e


func _button(index: MouseButton, pressed: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = index
	e.pressed = pressed
	return e


func _ctrl_f12() -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = KEY_F12
	e.pressed = true
	e.ctrl_pressed = true
	return e


func _held(scene: String) -> RetroMouse:
	var m := (load(scene) as PackedScene).instantiate() as RetroMouse
	m.position = Vector3(0, 2, _spawned.size() * 0.5)
	m.freeze = true
	add_child(m)
	_spawned.append(m)
	await _wait(4)
	# Its own report is read by hand: processing, it would send it to a Libretro node with no core.
	m.set_process(false)
	return m


func _clear() -> void:
	for n: Object in _spawned:
		if is_instance_valid(n):
			if n is Node and (n as Node).is_inside_tree():
				(n as Node).queue_free()
			elif not (n is RefCounted):
				n.free()
	_spawned.clear()
	# A machine's expansion cover is an object of its own and outlives it (the Amiga's trapdoor cover). Left here, with
	# no floor, it fell through the next case's crosshair again and again and F3 found nothing to bind.
	for cover: Node in get_tree().get_nodes_in_group(PortCover.GROUP):
		cover.queue_free()
	await _wait(6)


# ── cases ─────────────────────────────────────────────────────────────────────

## libretro.h's RETRO_DEVICE_ID_MOUSE_LEFT 2, RIGHT 3, WHEELUP 4, WHEELDOWN 5, MIDDLE 6, as SetMouseState's
## bits. The VR Mouse Receiver sent 1 << 0/1/2 (the ids of X, Y and LEFT): its clicks never reached a core.
func _bits() -> void:
	_eq([PhysicalMouse.MOUSE_BTN_LEFT, PhysicalMouse.MOUSE_BTN_RIGHT, PhysicalMouse.MOUSE_BTN_MIDDLE,
		PhysicalMouse.MOUSE_WHEEL_UP, PhysicalMouse.MOUSE_WHEEL_DOWN], [1 << 2, 1 << 3, 1 << 6, 1 << 4, 1 << 5],
		"bits/the bound mouse's buttons are libretro's ids")
	_eq([MouseReceiver.MOUSE_BTN_LEFT, MouseReceiver.MOUSE_BTN_RIGHT, MouseReceiver.MOUSE_BTN_MIDDLE],
		[1 << 2, 1 << 3, 1 << 6], "bits/and the Mouse Receiver's")
	await _wait(1)


func _offered() -> void:
	var c64 := await _machine("c64")
	var vic := await _machine("vic20")
	var amiga := await _machine("amiga")
	var snes := await _machine("snes")
	_ok(PhysicalMouse.offered_for(c64) and PhysicalMouse.offered_for(vic) and PhysicalMouse.offered_for(amiga),
		"offer/the wedge computers (C64, VIC-20, Amiga) offer Physical Mouse")
	_ok(not PhysicalMouse.offered_for(snes), "offer/a console does not (its mouse object does)")
	_ok(PhysicalMouse.sockets_for(c64) >= 2, "offer/the C64 offers both CONTROL PORTs",
		str(PhysicalMouse.sockets_for(c64)))
	await _clear()


func _system_binding() -> void:
	var c64 := await _machine("c64")
	var other := await _machine("c64")
	var sent: Array = []
	var other_sent: Array = []
	_wire(c64, sent)
	_wire(other, other_sent)
	var pm := PhysicalMouse.bind_system(c64, 0)
	_ok(PhysicalMouse.bound_to(c64) and PhysicalMouse.current() == pm and PhysicalMouse.socket_on(c64) == 0,
		"bind/the machine is bound, in port 1")
	pm.handle_event(_move(5, -3))
	pm._process(0.0)
	_eq(sent, [], "bind/powered off: nothing reaches the core")
	c64.is_powered_on = true
	pm.handle_event(_move(5, -3))
	pm.handle_event(_move(2.5, 0))
	pm._process(0.0)
	_eq(sent, [[0, 7, -3, 0]], "bind/powered on: the frame's moves reach that machine's core on port 0 (VICE's)")
	_eq(other_sent, [], "bind/the other machine gets nothing")
	pm.handle_event(_move(0.5, 0))
	pm._process(0.0)
	_eq(sent.back(), [0, 1, 0, 0], "bind/the half count carried is not lost")
	sent.clear()
	pm._process(0.0)
	_eq(sent, [], "bind/a still mouse sends nothing")
	pm.handle_event(_button(MOUSE_BUTTON_LEFT, true))
	pm._process(0.0)
	pm.handle_event(_button(MOUSE_BUTTON_RIGHT, true))
	pm._process(0.0)
	pm.handle_event(_button(MOUSE_BUTTON_LEFT, false))
	pm._process(0.0)
	_eq(sent, [[0, 0, 0, LEFT], [0, 0, 0, LEFT | RIGHT], [0, 0, 0, RIGHT]], "buttons/left, right, then left up")
	_ok(not pm.handle_event(_move(1, 1)), "xr/in a headset the event is not consumed (the mouse drives nothing else)")
	pm._process(0.0)
	sent.clear()
	pm.handle_event(_button(MOUSE_BUTTON_WHEEL_DOWN, true))
	pm.handle_event(_button(MOUSE_BUTTON_WHEEL_DOWN, false))
	pm.handle_event(_button(MOUSE_BUTTON_WHEEL_DOWN, true))
	pm.handle_event(_button(MOUSE_BUTTON_WHEEL_UP, true))
	pm.handle_event(_button(MOUSE_BUTTON_WHEEL_UP, true))
	pm.handle_event(_button(MOUSE_BUTTON_WHEEL_UP, true))
	for i in 3:
		pm._process(0.0)
	_eq(sent, [[0, 0, 0, RIGHT | PhysicalMouse.MOUSE_WHEEL_UP]],
		"wheel/two notches down and three up net to one up, sent once, the button held kept")
	pm.handle_event(_ctrl_f12())
	await _wait(2)
	_ok(not PhysicalMouse.bound_to(c64), "unbind/Ctrl+F12 unbinds")
	await _clear()


## VICE reads a 1351 only in the port it is told of: a bound mouse tells it as a seated one does.
func _vice_pin() -> void:
	var c64 := await _machine("c64")
	_eq(c64.c1351_port(), -1, "vice/no mouse: no port")
	PhysicalMouse.bind_system(c64, 1)
	_eq(c64.c1351_port(), 1, "vice/bound in port 2: the machine's 1351 port is 2")
	_eq(ForcedCoreOptions.vice_mouse("vice_x64sc", c64.c1351_port()),
		{"vice_joyport_type": "3", "vice_joyport": "2"}, "vice/x64sc is pinned a 1351 in port 2")
	_eq(c64.all_forced_options("vice_x64sc").get("vice_joyport", ""), "2",
		"vice/and the machine's pinned options carry it")
	PhysicalMouse.unbind(c64)
	await _wait(2)
	_eq(c64.c1351_port(), -1, "vice/unbound: no port again")
	await _clear()


## PUAE reads a mouse in CONTROL PORT 2 on libretro port 1, and only with puae_physicalmouse "double".
func _amiga_port() -> void:
	var amiga := await _machine("amiga")
	var sent: Array = []
	_wire(amiga, sent)
	amiga.is_powered_on = true
	var pm := PhysicalMouse.bind_system(amiga, 1)
	pm.handle_event(_move(3, 4))
	pm._process(0.0)
	_eq(sent, [[1, 3, 4, 0]], "amiga/port 2's mouse reports on libretro port 1")
	_eq(amiga.amiga_mouse_port(), 1, "amiga/the machine's mouse port is 2")
	_eq(ForcedCoreOptions.puae_machine("puae", "amiga", "a500", [], amiga.amiga_mouse_port())
		.get("puae_physicalmouse", ""), "double", "amiga/so PUAE is pinned the second mouse")
	sent.clear()
	PhysicalMouse.bind_system(amiga, 0).handle_event(_move(1, 0))
	PhysicalMouse.of(amiga)._process(0.0)
	_eq(sent, [[0, 1, 0, 0]], "amiga/rebound in port 1: libretro port 0")
	PhysicalMouse.unbind(amiga)
	await _clear()


func _releases() -> void:
	var c64 := await _machine("c64")
	var sent: Array = []
	_wire(c64, sent)
	c64.is_powered_on = true
	var pm := PhysicalMouse.bind_system(c64, 0)
	pm.handle_event(_button(MOUSE_BUTTON_LEFT, true))
	pm._process(0.0)
	sent.clear()
	PhysicalMouse.unbind(c64)
	await _wait(2)
	_eq(sent, [[0, 0, 0, 0]], "release/unbinding lets the button go")

	pm = PhysicalMouse.bind_system(c64, 0)
	pm.handle_event(_button(MOUSE_BUTTON_LEFT, true))
	pm._process(0.0)
	sent.clear()
	c64.is_powered_on = false
	pm._process(0.0)
	_eq(sent, [[0, 0, 0, 0]], "release/power off lets it go")
	c64.is_powered_on = true
	pm._process(0.0)
	pm.handle_event(_button(MOUSE_BUTTON_RIGHT, true))
	pm._process(0.0)
	sent.clear()
	pm._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_eq(sent, [[0, 0, 0, 0]], "release/losing focus lets it go")
	pm.handle_event(_button(MOUSE_BUTTON_RIGHT, true))
	pm._process(0.0)
	sent.clear()
	c64.remove_child(pm)
	_eq(sent, [[0, 0, 0, 0]], "release/leaving the tree lets it go")
	c64.add_child(pm)
	PhysicalMouse.unbind(c64)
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
	var pa := PhysicalMouse.bind_system(a, 0)
	pa.handle_event(_button(MOUSE_BUTTON_LEFT, true))
	pa._process(0.0)
	var pb := PhysicalMouse.bind_system(b, 0)
	await _wait(2)
	_ok(not PhysicalMouse.bound_to(a) and PhysicalMouse.bound_to(b),
		"one/one mouse, one target: binding a second frees the first")
	_eq(a_sent, [[0, 0, 0, LEFT], [0, 0, 0, 0]], "one/and the first's held button is let go")
	pb.handle_event(_move(2, 2))
	pb._process(0.0)
	_eq(b_sent, [[0, 2, 2, 0]], "one/moves now go to the second")
	var c := PhysicalMouse.bind_system(b, 1)
	_ok(PhysicalMouse.socket_on(b) == 1 and c == PhysicalMouse.current(), "one/a new port on the same machine moves it")
	PhysicalMouse.unbind(b)
	await _clear()


## On a desktop the real mouse is the player's look and hand: it is the machine's only with the cursor
## captured and no menu up, and then its events are consumed.
func _desktop() -> void:
	PhysicalMouse.xr_override = false
	var c64 := await _machine("c64")
	var sent: Array = []
	_wire(c64, sent)
	c64.is_powered_on = true
	var pm := PhysicalMouse.bind_system(c64, 0)
	PhysicalMouse.captured_override = true
	_ok(pm.handle_event(_move(4, 0)), "desktop/captured: the move is consumed (the player does not turn)")
	_ok(pm.handle_event(_button(MOUSE_BUTTON_LEFT, true)), "desktop/and the click (the hand does not grab)")
	pm._process(0.0)
	_eq(sent, [[0, 4, 0, LEFT]], "desktop/both reach the core")
	sent.clear()
	PhysicalMouse.captured_override = false
	_ok(not pm.handle_event(_move(4, 0)), "desktop/cursor freed (Esc): the move is the player's")
	pm._process(0.0)
	_eq(sent, [[0, 0, 0, 0]], "desktop/and the button held is let go")
	PhysicalMouse.captured_override = true
	var menu := Node3D.new()
	menu.add_to_group(PhysicalMouse.MENU_GROUP)
	add_child(menu)
	_spawned.append(menu)
	_ok(not pm.handle_event(_move(4, 0)), "desktop/a menu up: the pointer is the menu's")
	menu.visible = false
	_ok(pm.handle_event(_move(4, 0)), "desktop/menu hidden: the machine's again")
	PhysicalMouse.unbind(c64)
	PhysicalMouse.captured_override = null
	PhysicalMouse.xr_override = true
	await _clear()


func _held_mouse() -> void:
	var c64 := await _machine("c64")
	var m := await _held(RETRO_MOUSE_SCENE)
	m.set_physical_mouse(true)
	var pm := PhysicalMouse.of(m)
	_ok(pm != null, "held/binding the held mouse")
	pm.handle_event(_move(6, 2))
	pm._process(0.0)
	_eq(m._take_move(), Vector2i.ZERO, "held/unplugged: nothing reaches it")
	m._connected_system = c64
	m._port_index = 0
	pm.handle_event(_move(6, 2))
	pm.handle_event(_button(MOUSE_BUTTON_MIDDLE, true))
	pm._process(0.0)
	_eq(m._take_move(), Vector2i(6, 2), "held/plugged: the real counts are its move, 1:1 (not its Sensitivity)")
	_eq(m._poll_buttons(), MIDDLE, "held/and the button is its button (which its keys follow)")
	m.on_unplugged()
	pm._process(0.0)
	_eq(m._poll_buttons(), 0, "held/unplugged: the button is let go")
	m.set_physical_mouse(false)
	_ok(not PhysicalMouse.bound_to(m), "held/None unbinds")
	await _clear()


## The 1351 has no middle button: a real one's is not handed to the core.
func _held_1351() -> void:
	var c64 := await _machine("c64")
	var m := await _held(C1351_MOUSE_SCENE)
	m.set_physical_mouse(true)
	m._connected_system = c64
	m._port_index = 1
	var pm := PhysicalMouse.of(m)
	pm.handle_event(_button(MOUSE_BUTTON_MIDDLE, true))
	pm.handle_event(_button(MOUSE_BUTTON_LEFT, true))
	pm._process(0.0)
	_eq(m._poll_buttons(), LEFT, "1351/left goes, the middle it has none of does not")
	m._connected_system = null
	m.set_physical_mouse(false)
	await _clear()


func _persistence() -> void:
	var c64 := await _machine("c64")
	var persist := ScenePersistence.new("mouse_binding_test")
	var entry := persist._serialize_system(c64, 1, c64, {})
	_ok(not entry.has("physical_mouse"), "save/an unbound machine adds nothing")
	_ok(not entry.has("mouse_port"), "save/nor a mouse port before one is chosen")
	PhysicalMouse.bind_system(c64, 1)
	entry = persist._serialize_system(c64, 1, c64, {})
	_ok(not entry.has("physical_mouse"), "save/a bound machine saves no binding (it is the session's)")
	_eq(entry.get("mouse_port", -1), 1, "save/but the port last chosen is a setting, and is saved")
	PhysicalMouse.unbind(c64)
	entry["physical_mouse"] = 1
	var back := persist._load_system(entry) as RetroSystem
	_ok(back != null and not PhysicalMouse.bound_to(back),
		"save/an old save's binding is read past: it loads unbound, the mouse the player's")
	# Out of the tree it has no sockets yet (default_socket keeps to them): the setting itself is what came back.
	_eq(int(back.get_meta(PhysicalMouse.SOCKET_META, -1)) if back != null else -1, 1,
		"save/and the port last chosen comes back, for F3 to bind it into")
	if back != null:
		back.free()
	PhysicalMouse.bind_system(c64, 0)
	PhysicalMouse.unbind(c64)
	_ok(not persist._serialize_system(c64, 1, c64, {}).has("mouse_port"), "save/port 1 (the default) is not written")
	var m := await _held(RETRO_MOUSE_SCENE)
	m.set_physical_mouse(true)
	var bound := persist._serialize_peripheral(m, 2, m, {})
	_ok(not bound.has("physical_mouse"), "save/a bound held mouse saves no binding")
	m.set_physical_mouse(false)
	bound["physical_mouse"] = true
	var m2 := await _held(RETRO_MOUSE_SCENE)
	persist._restore_peripheral(self, 2, m2, {}, bound)
	_ok(not PhysicalMouse.bound_to(m2), "save/an old entry's binding is read past")
	await _clear()


## Bound, the shell slides over the desk by what the real mouse reported (from PR #35): counts back to metres by
## its Sensitivity, as far as DESK_TRAVEL_LIMIT, back to its spot once the real one is still; the game still gets
## the counts 1:1; unbound, the shell is back where it lies.
func _desk_slide() -> void:
	var c64 := await _machine("c64")
	var m := await _held(RETRO_MOUSE_SCENE)
	m._connected_system = c64
	m._port_index = 0
	m.sensitivity = 2400.0
	m.set_physical_mouse(true)
	var pm := PhysicalMouse.of(m)
	pm.handle_event(_move(240, -120))
	pm._process(0.0)
	m._update_desk(0.016)
	var vis := m.glyph_anchor()
	_ok(vis.position.distance_to(Vector3(0.1, 0.0, -0.05)) < 0.001,
		"desk/240, -120 counts at 2400 a metre slide the shell 10 cm right, 5 cm away", str(vis.position))
	_eq(m._take_move(), Vector2i(240, -120), "desk/and the game still gets the counts 1:1")
	pm.handle_event(_move(100000, 0))
	pm._process(0.0)
	m._update_desk(0.016)
	_ok(absf(Vector2(vis.position.x, vis.position.z).length() - RetroMouse.DESK_TRAVEL_LIMIT) < 0.001,
		"desk/never further than the limit (a mouse mat)", str(vis.position))
	var far := vis.position.length()
	m._update_desk(0.5)
	_ok(is_equal_approx(vis.position.length(), far), "desk/still for half a second: it stays")
	m._update_desk(0.6)
	m._update_desk(0.5)
	_ok(vis.position.length() < far - 0.03, "desk/still past a second: it drifts back", "%.3f -> %.3f" % [far, vis.position.length()])
	m.set_physical_mouse(false)
	_ok(vis.position.is_zero_approx(), "desk/unbound, the shell is back where it lies", str(vis.position))
	m._connected_system = null
	await _clear()


## The Tab menu's Controllers tab, "Physical Mouse" -> "Port 2" (CoreOptions2D.mouse_binding_changed ->
## CoreOptionsPanel -> bind_system), then "None".
func _menu_row(systemid: String) -> void:
	var sys := await _machine(systemid)
	var panel := sys.get_node("CoreOptionsPanel") as CoreOptionsPanel
	var cam := Camera3D.new()
	add_child(cam)
	_spawned.append(cam)
	panel.show_for(sys, cam)
	var row: Node = null
	for i in 60:
		await _wait(1)
		row = panel.find_child("PhysicalMouseRow", true, false)
		if row != null:
			break
	_ok(row != null, "menu/%s: the Controllers tab has the Physical Mouse row" % systemid)
	if row == null:
		await _clear()
		return
	_ok(panel.find_child("PhysicalKeyboardRow", true, false) != null,
		"menu/%s: beside the Physical Keyboard row" % systemid)
	row.call("_on_item_pressed", 1)
	await _until(func() -> bool: return sys.get_node_or_null(PhysicalMouse.GLYPH_NODE) != null)
	_eq(PhysicalMouse.socket_on(sys), 1, "menu/%s: choosing Port 2 binds the machine in port 2" % systemid)
	var glyph := sys.get_node_or_null(PhysicalMouse.GLYPH_NODE) as Label3D
	_ok(glyph != null and glyph.visible, "menu/%s: its glyph shows" % systemid)
	_eq(glyph.text if glyph != null else "", String.chr(0xF037D), "menu/%s: the glyph is nf-md-mouse" % systemid)
	# A drop-down takes one press a frame (VRDropdown._accept_activation: the VR viewport doubles presses).
	await _wait(2)
	row.call("_on_item_pressed", -1)
	await _wait(4)
	_ok(not PhysicalMouse.bound_to(sys), "menu/%s: None unbinds" % systemid)
	_ok(sys.get_node_or_null(PhysicalMouse.GLYPH_NODE) == null, "menu/%s: and the glyph goes" % systemid)
	# Bound elsewhere with the menu open (F3 binds both): its rows follow, not left saying None.
	PhysicalKeyboard.bind_system(sys)
	PhysicalMouse.bind_system(sys, 1)
	var fresh := func() -> Node: return panel.find_child("PhysicalMouseRow", true, false)
	var kfresh := func() -> Node: return panel.find_child("PhysicalKeyboardRow", true, false)
	await _until(func() -> bool:
		return fresh.call() != null and fresh.call().call("get_selected_id") == 1 \
			and kfresh.call() != null and kfresh.call().call("get_selected_id") == "keyboard")
	_eq(fresh.call().call("get_selected_id") if fresh.call() else null, 1,
		"menu/%s: bound with the menu open, the mouse row says Port 2" % systemid)
	_eq(kfresh.call().call("get_selected_id") if kfresh.call() else null, "keyboard",
		"menu/%s: and the keyboard row says Keyboard" % systemid)
	PhysicalMouse.unbind(sys)
	PhysicalKeyboard.unbind(sys)
	await _until(func() -> bool: return fresh.call() != null and fresh.call().call("get_selected_id") == -1)
	_eq(fresh.call().call("get_selected_id") if fresh.call() else null, -1,
		"menu/%s: unbound with it open (Ctrl+F12), the row says None again" % systemid)
	panel.hide_panel()
	await _clear()


## The held mouse's own panel, "Physical mouse" -> "Mouse".
func _mouse_panel() -> void:
	var m := await _held(RETRO_MOUSE_SCENE)
	var cam := Camera3D.new()
	add_child(cam)
	_spawned.append(cam)
	m.toggle_options_ui(cam)
	var row: Node = null
	for i in 60:
		await _wait(1)
		row = m.find_child("PhysicalMouseRow", true, false)
		if row != null:
			break
	_ok(row != null, "panel/the mouse's panel has the Physical mouse row")
	if row != null:
		row.call("_on_item_pressed", "mouse")
		await _wait(2)
		_ok(PhysicalMouse.bound_to(m), "panel/choosing Mouse binds it")
		await _wait(2)
		row.call("_on_item_pressed", "none")
		await _wait(2)
		_ok(not PhysicalMouse.bound_to(m), "panel/None unbinds")
		_ok(m.find_child(PhysicalMouse.GLYPH_NODE, true, false) == null, "panel/and its glyph goes")
		# Bound with the panel open (F3 at it): the row follows; unbound (Ctrl+F12): back to None.
		m.set_physical_mouse(true)
		await _until(func() -> bool: return row.call("get_selected_id") == "mouse")
		_eq(row.call("get_selected_id"), "mouse", "panel/bound with it open, the row says Mouse")
		PhysicalMouse.unbind(m)
		await _until(func() -> bool: return row.call("get_selected_id") == "none")
		_eq(row.call("get_selected_id"), "none", "panel/unbound with it open, the row says None")
	await _clear()


## Wait until `cond` holds, counting FRAMES (up to `frames`), not seconds: a single stalled frame (the
## periodic [Memory] report) used up test_suite's wall-clock deadline at once, before a queued key landed.
func _until(cond: Callable, frames := 300, seconds := 10.0) -> bool:
	# Both must run out: headless frames are fast (300 can pass before a queued key lands), and one stalled
	# frame (the periodic [Memory] report) can use up a deadline in seconds by itself.
	var start := Time.get_ticks_msec()
	var i := 0
	while not bool(cond.call()):
		if i >= frames and Time.get_ticks_msec() - start > int(seconds * 1000.0):
			return false
		i += 1
		await get_tree().process_frame
	return true


func _key(keycode: Key, pressed: bool) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = keycode
	e.pressed = pressed
	return e


## A real key through the input path, as the player's (DesktopKeyboardBind and the bound nodes hear it).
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


## On a desktop, F3 / Scroll Lock with the crosshair on a computer binds the keyboard AND the mouse, in the
## port its menu last chose (else port 1), and again unbinds both; a keyed console takes the keyboard alone.
func _desktop_point() -> void:
	PhysicalKeyboard.xr_override = false
	PhysicalMouse.xr_override = false
	# The cursor is not captured here: the bound mouse stays off, so the camera is the suite's to aim.
	PhysicalMouse.captured_override = false
	var c64 := await _machine("c64")
	var cam := Camera3D.new()
	add_child(cam)
	_spawned.append(cam)
	cam.make_current()
	await _aim(cam, c64)
	await _until(func() -> bool: return PhysicalKeyboard.pointed_computer(get_viewport()) == c64)
	_eq(PhysicalKeyboard.pointed_computer(get_viewport()), c64, "point/the crosshair on the C64 finds it")
	var hint := c64.get_node_or_null("HeldHint") as HeldHint
	_ok(hint != null and hint._rows.any(func(r: Array) -> bool:
		return r[0] == PhysicalKeyboard.ROW_BIND and str(r[3]).contains("keyboard and mouse")),
		"hint/its row says F3 binds the keyboard and mouse", str(hint._rows) if hint != null else "no hint")
	await _press(KEY_F3)
	await _until(func() -> bool: return PhysicalKeyboard.bound_to(c64) and PhysicalMouse.bound_to(c64))
	_ok(PhysicalKeyboard.bound_to(c64), "point/F3 binds the keyboard")
	_eq(PhysicalMouse.socket_on(c64), 0, "point/and the mouse, in port 1 (no port chosen before)")
	await _press(KEY_F3)
	await _until(func() -> bool: return not PhysicalKeyboard.bound_to(c64) and not PhysicalMouse.bound_to(c64))
	_ok(not PhysicalKeyboard.bound_to(c64) and not PhysicalMouse.bound_to(c64), "point/F3 again unbinds both")

	# The menu chooses port 2; unbound and bound again with F3, the mouse goes back into port 2.
	PhysicalMouse.bind_system(c64, 1)
	PhysicalMouse.unbind(c64)
	await _wait(2)
	await _press(KEY_SCROLLLOCK)
	await _until(func() -> bool: return PhysicalMouse.bound_to(c64))
	_eq(PhysicalMouse.socket_on(c64), 1, "point/Scroll Lock binds it into the port the menu last chose")
	await _press(KEY_SCROLLLOCK)
	await _until(func() -> bool: return not PhysicalMouse.bound_to(c64))
	_ok(not PhysicalMouse.bound_to(c64), "point/and Scroll Lock again unbinds it")

	# Bound from the menu in port 2 with no keyboard: F3 adds the keyboard and leaves the mouse where it is.
	PhysicalMouse.bind_system(c64, 1)
	await _press(KEY_F3)
	await _until(func() -> bool: return PhysicalKeyboard.bound_to(c64))
	_ok(PhysicalKeyboard.bound_to(c64) and PhysicalMouse.socket_on(c64) == 1,
		"point/a mouse already bound stays in its port", "socket %d" % PhysicalMouse.socket_on(c64))
	# Ctrl+F12 gives back both.
	var chord := _key(KEY_F12, true)
	chord.ctrl_pressed = true
	Input.parse_input_event(chord)
	await _wait(2)
	Input.parse_input_event(_key(KEY_F12, false))
	await _until(func() -> bool: return not PhysicalKeyboard.bound_to(c64) and not PhysicalMouse.bound_to(c64))
	# Let the chord's release land before the next key: an F3 in the same frame as it was lost.
	await _wait(3)
	_ok(not PhysicalKeyboard.bound_to(c64) and not PhysicalMouse.bound_to(c64), "chord/Ctrl+F12 unbinds both")

	# Both bound: the mouse's glyph stands beside the keyboard's, both shown. The crosshair ray can miss the
	# machine for a moment after an unbind (logged "nothing to bind under the crosshair"): wait until it finds it.
	await _until(func() -> bool: return PhysicalKeyboard.pointed_computer(get_viewport()) == c64)
	await _press(KEY_F3)
	await _until(func() -> bool:
		var k := c64.get_node_or_null(PhysicalKeyboard.GLYPH_NODE) as Label3D
		var m := c64.get_node_or_null(PhysicalMouse.GLYPH_NODE) as Label3D
		return k != null and m != null and k.visible and m.visible)
	var kg := c64.get_node_or_null(PhysicalKeyboard.GLYPH_NODE) as Label3D
	var mg := c64.get_node_or_null(PhysicalMouse.GLYPH_NODE) as Label3D
	_ok(kg != null and mg != null and kg.visible and mg.visible, "glyphs/both bound: both glyphs show")
	if kg != null and mg != null:
		var apart := mg.global_position - kg.global_position
		var side := apart.dot(c64.global_transform.basis.x.normalized())
		_ok(side > PhysicalMouse.GLYPH_SIZE and absf(apart.y) < 0.005 and absf(apart.dot(c64.global_transform.basis.z)) < 0.005,
			"glyphs/the mouse's beside the keyboard's, on its right, in one row", "apart %s" % str(apart))
	await _press(KEY_F3)
	await _clear()

	# A held mouse pointed at: F3 binds the real mouse to it (the keyboard untouched), again unbinds it.
	var held := await _held(RETRO_MOUSE_SCENE)
	held.position = Vector3(0, 0, 0)
	cam = Camera3D.new()
	add_child(cam)
	_spawned.append(cam)
	cam.make_current()
	await _aim(cam, held)
	# A frozen body moved by hand reaches the physics space on a later tick: wait for the ray to find it.
	await _until(func() -> bool: return PhysicalKeyboard.pointed_target(get_viewport()) == held)
	_eq(PhysicalKeyboard.pointed_target(get_viewport()), held, "mouse/the crosshair on a mouse finds it")
	var mh := held.get_node_or_null("HeldHint") as HeldHint
	await _until(func() -> bool: return mh != null and mh._rows.any(
		func(r: Array) -> bool: return str(r[3]) == "or F3 — bind mouse"))
	_ok(mh != null and mh._rows.any(func(r: Array) -> bool: return str(r[3]) == "or F3 — bind mouse"),
		"mouse/its hint says F3 binds the mouse", str(mh._rows) if mh != null else "no hint")
	await _press(KEY_F3)
	await _until(func() -> bool: return PhysicalMouse.bound_to(held))
	_ok(PhysicalMouse.bound_to(held) and not PhysicalKeyboard.current(), "mouse/F3 binds the real mouse to it, no keyboard")
	await _until(func() -> bool:
		var g := held.find_child(PhysicalMouse.GLYPH_NODE, true, false) as Label3D
		return g != null and g.visible)
	var hg := held.find_child(PhysicalMouse.GLYPH_NODE, true, false) as Label3D
	_ok(hg != null and hg.visible, "mouse/its glyph shows")
	if hg != null:
		_ok(hg.get_parent() == held.glyph_anchor(), "mouse/hung on the drawn shell, which it follows on a surface")
		var back := 0.0
		for box: AABB in ScrollLockCapture.body_boxes(held):
			back = maxf(back, box.end.z)
		_ok(hg.position.z > back, "mouse/behind it, past its palm end (+Z, toward the player)",
			"glyph z %.3f, palm end %.3f" % [hg.position.z, back])
	await _press(KEY_SCROLLLOCK)
	await _until(func() -> bool: return not PhysicalMouse.bound_to(held))
	_ok(not PhysicalMouse.bound_to(held), "mouse/Scroll Lock on it again unbinds")
	_ok(held.find_child(PhysicalMouse.GLYPH_NODE, true, false) == null, "mouse/and its glyph goes")
	await _clear()

	# A console with keys of its own and no mouse: F3 binds the keyboard only.
	var keyed := await _machine("snes")
	keyed.set_meta("real_model", keyed._model)
	var km := KeyedModel.new()
	_spawned.append(km)
	keyed._model = km
	cam = Camera3D.new()
	add_child(cam)
	_spawned.append(cam)
	cam.make_current()
	await _aim(cam, keyed)
	await _until(func() -> bool: return PhysicalKeyboard.pointed_target(get_viewport()) == keyed)
	await _press(KEY_F3)
	await _until(func() -> bool: return PhysicalKeyboard.bound_to(keyed))
	_ok(PhysicalKeyboard.bound_to(keyed) and not PhysicalMouse.bound_to(keyed),
		"keyed/a keyed console takes the keyboard alone")
	PhysicalKeyboard.unbind(keyed)
	keyed._model = keyed.get_meta("real_model")
	PhysicalKeyboard.xr_override = null
	PhysicalMouse.captured_override = null
	PhysicalMouse.xr_override = true
	await _clear()
