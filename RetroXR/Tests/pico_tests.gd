## Sega Pico primitive self-tests: what the model tells Genesis Plus GX, against a stub core.
##
##     "$godot" --headless --path RetroXR res://Tests/pico_tests.tscn
##
## scene/  the registry's sega_pico row is the primitive, and it builds its controls;
## pad/    the pen over the pad is pointer 0 pressed at that point, its tip the mouse's left button, and off it the
##         pen is away (pointer 0 let go);
## keys/   the four keys are the joypad's directions, the red button the mouse's right;
## keyboard/ Scroll Lock / F3 while the desktop hand holds the pen: the direction actions are the keys, A/B the red;
## page/   turning pages sends one wheel notch a page (down on, up back), within the book;
## picodrive/ on PicoDrive the red button is also B, the pen's press A, a page an R or L press with a release between
##         AND one wheel notch (the stock port reads the joypad, RetroXR's build the pointer and mouse);
## pen/    the pen is captive gear on a cord into PenCordAnchor, lying in its channel, poking from its tip;
## fit/    the lid's and the channel's collision, the cartridge going in down the lid's face.
## system/ a RetroSystem spawned as sega_pico wears it: the pen built and wired, the slot at the lid's seat.
## art/    page pictures found by the ROM's name, or by its header title with alias.txt and the prefix rule;
## book/   a box cartridge seated gets card pages that turn by hand, top of either stack only; the page is the
##         number turned; PicoDrive's spreads beside the ROM are printed on the pages' faces.
##
## Exits 0 when everything passes, 1 otherwise. Its page pictures go in user://pico_tests and are removed.
extends "res://Tests/test_suite.gd"

const SCENE := "res://Scenes/Objects/system_models/sega_pico_primitive.tscn"


class LibStub extends RefCounted:
	var pad: Array = []
	var mouse: Array = []

	func SetJoypadState(_port: int, mask: int, _a: int, _b: int, _c: int, _d: int) -> void:
		pad.append(mask)

	func SetMouseState(_port: int, _dx: int, _dy: int, buttons: int) -> void:
		mouse.append(buttons)


## A gear rack whose one item (the pen) is held by `by` (a node in "desktop_hand" for the desktop hand).
class RackStub extends RefCounted:
	var pen := PenStub.new()

	func items() -> Array:
		return [pen]


class PenStub extends RefCounted:
	var by: Node = null

	func get_picked_up_by() -> Node:
		return by


class HostStub extends Node3D:
	var is_powered_on := true
	var lib := LibStub.new()
	var touches: Array = []
	var core := ""
	var desktop_pointer := -1
	var _gear_rack := RackStub.new()
	var systemid := "sega_pico"

	func resolve_core_name() -> String:
		return core

	func get_libretro_node() -> Object:
		return lib

	func feed_touch_point(port: int, index: int, uv: Vector2, pressed: bool) -> void:
		touches.append([port, index, uv, pressed])


var _host: HostStub = null
var _model: RetroSystemModelPico = null


func _ready() -> void:
	suite_tag = "pico"
	await _scene()
	await _pad()
	await _keys()
	await _keyboard()
	await _pages()
	await _picodrive()
	await _pen()
	await _fit()
	await _system()
	_art_lookup()
	_finish()


## Past the pen's settle and shortest press (RetroSystemModelPico.PEN_SETTLE_MS / PEN_MIN_PRESS_MS).
func _settle() -> void:
	await get_tree().create_timer((RetroSystemModelPico.PEN_SETTLE_MS + RetroSystemModelPico.PEN_MIN_PRESS_MS) / 1000.0 + 0.05).timeout
	await _frames()


func _frames(n := 2) -> void:
	for i in n:
		await get_tree().process_frame


func _scene() -> void:
	var row := SystemModelRegistry.resolve("", "sega_pico")
	_ok(str(row.get("scene", "")) == SCENE, "scene/the platform's model is the primitive", str(row))
	_host = HostStub.new()
	add_child(_host)
	_model = (load(SCENE) as PackedScene).instantiate() as RetroSystemModelPico
	_ok(_model != null, "scene/the scene's root is the Pico model")
	if _model == null:
		return
	_host.add_child(_model)
	await _frames()
	for node_name in ["PadTouch", "RedButton", "LidTurn/Lid/CartSeat", "LidTurn/Lid/LidGrab", "PenCordAnchor", "AvSeat"]:
		_ok(_model.get_node_or_null(node_name) != null, "scene/it has %s" % node_name)
	_ok(_model.get_controller_port_count() == 0, "scene/no controller ports: the pen is wired")


func _pad() -> void:
	var lib := _host.lib
	lib.mouse.clear()
	var pad := _model.get_node("PadTouch") as HandheldTouchPad
	var right := pad.to_global(Vector3(RetroSystemModelPico.PAD_SIZE.x * 0.5, 0.0, 0.0))
	var left := pad.to_global(Vector3(-RetroSystemModelPico.PAD_SIZE.x * 0.5, 0.0, 0.0))
	# A click at the pad's left edge: the pen over the pad (pointer 0 pressed) at x 0, and its tip down (mouse left).
	pad.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.PRESSED, null, pad, left, left))
	await _frames()
	# The pen arrives with the click: its tip waits until the pen has been over the pad a moment (PEN_SETTLE_MS),
	# as a real pen is sensed before it touches. Sonic's Gameworld takes no press in the frame the pen appears.
	_ok(lib.mouse.is_empty() or (lib.mouse.back() & RetroSystemModelPico.MOUSE_LEFT) == 0,
			"pad/a click from away: the pen is over the pad at once, its tip held back a moment", str(lib.mouse))
	await _settle()
	var t: Array = _host.touches.back()
	_ok(t[0] == 0 and t[1] == 0 and (t[2] as Vector2).is_equal_approx(Vector2(0.0, 0.5)) and t[3],
			"pad/a click at the pad's left edge is pointer 0 at x 0, the pen over the pad", str(t))
	_ok(not lib.mouse.is_empty() and (lib.mouse.back() & RetroSystemModelPico.MOUSE_LEFT) != 0,
			"pad/and the pen is pressing (mouse left)", str(lib.mouse))
	pad.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.RELEASED, null, pad, left, left))
	await _frames()
	_ok((lib.mouse.back() & RetroSystemModelPico.MOUSE_LEFT) == 0 and _host.touches.back()[3],
			"pad/button up, the pen lifts but stays over the pad (a hovering pointer)", "%s %s" % [lib.mouse, _host.touches.back()])
	# Off the pad the pen is AWAY: pointer 0 let go. The tablet reports a lifted pen that way and games wait for it
	# (Sonic's Gameworld takes no touch on a floor's page until the pen has been away).
	pad.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.EXITED, null, pad, left, left))
	await _frames()
	t = _host.touches.back()
	_ok(t[1] == 0 and not t[3], "pad/off the pad, the pen is away (pointer 0 let go)", str(t))
	# A pointer over the pad with its button up moves the cursor, the pen up (the real pad tracks a hovering pen; a
	# game highlights what the cursor is on and takes the press there): it used to move only while pressed, so every
	# click arrived with the cursor's jump and Sonic's Gameworld took each as its current choice.
	pad.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.MOVED, null, pad, right, right))
	await _frames()
	t = _host.touches.back()
	_ok((t[2] as Vector2).is_equal_approx(Vector2(1.0, 0.5)) and t[3], "pad/a pointer over the pad moves the pen there, over the pad", str(t))
	_ok((lib.mouse.back() & RetroSystemModelPico.MOUSE_LEFT) == 0, "pad/and does not press the pen", str(lib.mouse))
	pad.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.PRESSED, null, pad, right, right))
	await _settle()
	t = _host.touches.back()
	_ok((t[2] as Vector2).is_equal_approx(Vector2(1.0, 0.5)) and (lib.mouse.back() & RetroSystemModelPico.MOUSE_LEFT) != 0,
			"pad/its button presses the pen where the cursor already is", "%s %s" % [t, lib.mouse])
	# Alt (TouchLift) lifts the reticle off the pad: the pen lets go and is away where it was, not following the reticle.
	Input.action_press(TouchLift.ACTION)
	pad.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.MOVED, null, pad, left, right))
	await _frames()
	t = _host.touches.back()
	_ok((t[2] as Vector2).is_equal_approx(Vector2(1.0, 0.5)) and not t[3] and (lib.mouse.back() & RetroSystemModelPico.MOUSE_LEFT) == 0,
			"pad/Alt lifts the pen away where it was, not following the reticle", "%s %s" % [t, lib.mouse])
	Input.action_release(TouchLift.ACTION)
	pad.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.PRESSED, null, pad, right, right))
	await _settle()
	Input.action_press(TouchLift.ACTION)
	await _frames()   # the button held still: no event, the frame's poll lifts it
	_ok((lib.mouse.back() & RetroSystemModelPico.MOUSE_LEFT) == 0, "pad/Alt with the button held still lifts the pen too", str(lib.mouse))
	Input.action_release(TouchLift.ACTION)
	pad.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.RELEASED, null, pad, right, right))
	pad.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.EXITED, null, pad, right, right))
	await _frames()
	# The System tab set to touch only while clicked (TouchFeel.POINTER_CLICK): the cursor does not follow the reticle
	# and Alt lifts nothing, as on a DS.
	_host.desktop_pointer = TouchFeel.POINTER_CLICK
	var n := _host.touches.size()
	pad.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.MOVED, null, pad, left, right))
	await _frames()
	_ok(_host.touches.size() == n, "pad/set to click, a pointer over the pad sends nothing", str(_host.touches.back()))
	pad.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.PRESSED, null, pad, left, left))
	Input.action_press(TouchLift.ACTION)
	await _settle()
	_ok((lib.mouse.back() & RetroSystemModelPico.MOUSE_LEFT) != 0 and _host.touches.back()[3], "pad/and Alt does not lift a click", str(lib.mouse))
	Input.action_release(TouchLift.ACTION)
	pad.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.RELEASED, null, pad, left, left))
	await _frames()
	_ok(not _host.touches.back()[3], "pad/set to click, button up is the pen away", str(_host.touches.back()))
	pad.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.EXITED, null, pad, left, left))
	await _frames()
	_host.desktop_pointer = TouchFeel.POINTER_DEFAULT


func _keys() -> void:
	var lib := _host.lib
	var up := _model.get_node("Key%d" % ControllerBindings.JOYPAD_UP) as VRButton
	up.set("_pointer_pressed", true)
	await _frames()
	_ok(not lib.pad.is_empty() and lib.pad.back() == 1 << ControllerBindings.JOYPAD_UP, "keys/the white key is up", str(lib.pad))
	up.set("_pointer_pressed", false)
	await _frames()
	_ok(lib.pad.back() == 0, "keys/let go, nothing", str(lib.pad))
	var red := _model.get_node("RedButton") as VRButton
	red.set("_pointer_pressed", true)
	await _frames()
	_ok((lib.mouse.back() & RetroSystemModelPico.MOUSE_RIGHT) != 0, "keys/the red button is the mouse's right", str(lib.mouse))
	red.set("_pointer_pressed", false)
	await _frames()
	_ok((lib.mouse.back() & RetroSystemModelPico.MOUSE_RIGHT) == 0, "keys/let go", str(lib.mouse))


## The desktop keyboard: Scroll Lock / F3 while the desktop hand holds the pen takes it (ScrollLockCapture), and then
## the RETRO_JOYPAD_ directions are the four keys and A/B the red button, their caps shown down; not before, not after
## the pen is let go.
func _keyboard() -> void:
	var lib := _host.lib
	var cap := _model.get("_capture") as ScrollLockCapture
	_ok(cap != null, "keyboard/the Pico has a keyboard capture")
	if cap == null:
		return
	var f3 := InputEventKey.new()
	f3.keycode = KEY_F3
	f3.pressed = true
	_ok(not cap.handle_key(f3), "keyboard/F3 is not taken while nobody holds the pen")
	var hand := Node3D.new()
	hand.add_to_group("desktop_hand")
	add_child(hand)
	_host._gear_rack.pen.by = hand
	await _frames()
	_ok(cap.handle_key(f3) and cap.is_active(), "keyboard/with the pen in the desktop hand, F3 takes the keyboard")
	lib.pad.clear()
	lib.mouse.clear()
	Input.action_press("RETRO_JOYPAD_UP")
	Input.action_press("RETRO_JOYPAD_B")
	await _frames()
	_ok(not lib.pad.is_empty() and lib.pad.back() == 1 << ControllerBindings.JOYPAD_UP, "keyboard/its up action is the Pico's up key", str(lib.pad))
	_ok(not lib.mouse.is_empty() and (lib.mouse.back() & RetroSystemModelPico.MOUSE_RIGHT) != 0, "keyboard/and B its red button", str(lib.mouse))
	var up_key := (_model.get("_keys") as Dictionary)[ControllerBindings.JOYPAD_UP] as VRButton
	_ok(bool(up_key.get("_latched_pressed")), "keyboard/the up key's cap shows it down")
	Input.action_release("RETRO_JOYPAD_UP")
	Input.action_release("RETRO_JOYPAD_B")
	await _frames()
	_ok(lib.pad.back() == 0 and (lib.mouse.back() & RetroSystemModelPico.MOUSE_RIGHT) == 0, "keyboard/released, released", "%s %s" % [lib.pad, lib.mouse])
	_host._gear_rack.pen.by = null
	await _frames()
	_ok(not cap.is_active(), "keyboard/letting go of the pen gives the keyboard back")
	Input.action_press("RETRO_JOYPAD_UP")
	await _frames()
	_ok(lib.pad.back() == 0, "keyboard/and its keys are the player's again", str(lib.pad))
	Input.action_release("RETRO_JOYPAD_UP")
	hand.queue_free()


func _notches(calls: Array, bit: int) -> int:
	var n := 0
	for b: int in calls:
		if b & bit:
			n += 1
	return n


func _pages() -> void:
	var lib := _host.lib
	lib.mouse.clear()
	_model.turn_pages(1)
	_model.turn_pages(1)
	await _frames(5)
	_ok(_notches(lib.mouse, RetroSystemModelPico.MOUSE_WHEEL_DOWN) == 2, "page/two pages on, two notches down", str(lib.mouse))
	_ok(_notches(lib.mouse, RetroSystemModelPico.MOUSE_WHEEL_UP) == 0, "page/and none up")
	lib.mouse.clear()
	_model.turn_pages(-1)
	await _frames(3)
	_ok(_notches(lib.mouse, RetroSystemModelPico.MOUSE_WHEEL_UP) == 1, "page/one back, one notch up", str(lib.mouse))
	lib.mouse.clear()
	_model.set_page(99)
	await _frames(10)
	_ok(_model.get_page() == RetroSystemModelPico.PAGE_COUNT - 1, "page/the book ends at its last page")
	_ok(_notches(lib.mouse, RetroSystemModelPico.MOUSE_WHEEL_DOWN) == RetroSystemModelPico.PAGE_COUNT - 2,
			"page/and the core is stepped there", str(lib.mouse))
	_model.on_power_on()
	_ok(_model.get_page() == 0, "page/power on is the cover")


func _picodrive() -> void:
	var lib := _host.lib
	_host.core = "picodrive"
	_model.on_power_on()
	lib.pad.clear()
	lib.mouse.clear()
	var red := _model.get_node("RedButton") as VRButton
	red.set("_pointer_pressed", true)
	await _frames()
	_ok(not lib.pad.is_empty() and (lib.pad.back() & (1 << ControllerBindings.JOYPAD_B)) != 0, "picodrive/the red button is B", str(lib.pad))
	red.set("_pointer_pressed", false)
	var pd_pad := _model.get_node("PadTouch") as HandheldTouchPad
	var mid := pd_pad.global_position
	pd_pad.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.MOVED, null, pd_pad, mid, mid))
	await _settle()
	_model.call("_on_pen_press", true)
	await _frames()
	_ok(lib.pad.back() == 1 << ControllerBindings.JOYPAD_A, "picodrive/the pen's press is A alone", str(lib.pad))
	_model.call("_on_pen_press", false)
	await _settle()
	pd_pad.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.EXITED, null, pd_pad, mid, mid))
	await _frames()
	lib.pad.clear()
	lib.mouse.clear()
	_model.turn_pages(2)
	await _frames(8)
	# RetroXR's PicoDrive build turns on the wheel and ignores R/L once the pointer is in use; the stock port the reverse.
	_ok(_notches(lib.mouse, RetroSystemModelPico.MOUSE_WHEEL_DOWN) == 2, "picodrive/and one wheel notch down with each R press", str(lib.mouse))
	var r := 1 << ControllerBindings.JOYPAD_R
	var presses := 0
	var back_to_back := false
	for i: int in lib.pad.size():
		if lib.pad[i] & r:
			presses += 1
			back_to_back = back_to_back or (i > 0 and (lib.pad[i - 1] & r) != 0)
	_ok(presses == 2 and not back_to_back, "picodrive/two pages on, two R presses with a release between", str(lib.pad))
	_ok(lib.pad.back() == 0, "picodrive/and released after", str(lib.pad))
	lib.pad.clear()
	_model.turn_pages(-1)
	await _frames(4)
	_ok(lib.pad.count(1 << ControllerBindings.JOYPAD_L) == 1, "picodrive/one back, one L press", str(lib.pad))
	_ok(_notches(lib.mouse, RetroSystemModelPico.MOUSE_WHEEL_UP) == 1, "picodrive/and one wheel notch up", str(lib.mouse))
	_host.core = ""
	_model.on_power_on()


func _pen() -> void:
	var rows := _model.captive_gear()
	_ok(rows.size() == 1, "pen/one piece of gear")
	if rows.is_empty():
		return
	var row: Dictionary = rows[0]
	_ok(row["entry"] is Area3D and (row["entry"] as Node).get_parent() == _model.get_node("PenCordAnchor"),
			"pen/its cord goes into PenCordAnchor, on its own collision object (so the cord meets the console)")
	var rack := ArcadeGearRack.new(_host)
	rack.spawn(rows, _model)
	await _frames(3)
	var items := rack.items()
	_ok(items.size() == 1 and items[0] is PicoPen, "pen/the rack builds a PicoPen")
	if items.size() == 1:
		var pen := items[0] as PicoPen
		_ok(pen.captive and not pen.is_in_group("spawned"), "pen/captive, saved by nobody")
		_ok(is_instance_valid(pen.captive_well) and pen.captive_well.picked_up_object == pen, "pen/it lies in its channel")
		var tip := _model.to_local(pen.poke_tool_tip())
		_ok(tip.z < -0.05 and absf(tip.x - 0.158) < 0.002, "pen/its tip is under the hood, toward the lid", str(tip))
		_ok(pen.cord() != null, "pen/it has its cord")
		# Its tip is its button: pressed it sinks toward the cord, by the travel; let go, back where it was.
		var cone := pen.get_node_or_null("TipCone") as Node3D
		if cone != null:
			var rest := cone.position
			var toward_cord := ((pen.get_node("CableAttachPoint") as Node3D).position - pen.tip_local).normalized()
			pen.set_tip_pressed(true)
			var moved := cone.position - rest
			_ok(is_equal_approx(moved.length(), PicoPen.TIP_TRAVEL) and moved.normalized().dot(toward_cord) > 0.999,
					"pen/pressed, its tip sinks %.1f mm toward the cord" % (PicoPen.TIP_TRAVEL * 1000.0), str(moved))
			pen.set_tip_pressed(false)
			_ok(cone.position.is_equal_approx(rest), "pen/let go, it comes back out", str(cone.position))
		else:
			_ok(false, "pen/the stand-in pen has a TipCone")
		# A cord leaves its tie-on point along that point's -Z (VerletRope start_exit_axis): pointing at the tip,
		# the cord ran back through the pen and came out of its belly.
		var attach := pen.find_child("CableAttachPoint", true, false) as Node3D
		var tail := pen.to_local(pen.poke_tool_tip()).direction_to(Vector3.ZERO)
		if attach != null:
			var out := pen.global_basis.inverse() * -attach.global_basis.z.normalized()
			_ok(out.dot(tail) > 0.95, "pen/the cord leaves out of its tail, not back through the pen", str(out))
		if pen.cord() != null and attach != null:
			for i in 30:
				await get_tree().physics_frame
			var pts: PackedVector3Array = pen.cord().get_points()
			var second := pen.to_local(pts[1]) - attach.position if pts.size() > 1 else Vector3.ZERO
			_ok(pts.size() > 1 and second.dot(tail) > 0.0, "pen/the cord's first segment runs away from the tail",
					"second point %s from the tie-on, tail %s" % [second, tail])
		else:
			_ok(false, "pen/it has a CableAttachPoint and a cord")
	rack.free_all()
	await _frames()


func _fit() -> void:
	var body := StaticBody3D.new()
	body.name = "CollisionHost"
	add_child(body)
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	col.shape = BoxShape3D.new()
	body.add_child(col)
	_model.configure_collision(body)
	_ok(body.has_node("LidCollisionShape3D") and body.has_node("ChannelCollisionShape3D"), "fit/lid and channel boxes")
	var lid := body.get_node("LidCollisionShape3D") as CollisionShape3D
	_ok(lid.position.z < -0.15 and lid.position.y > 0.1, "fit/the lid box stands behind the hinge", str(lid.position))
	var dir := _model.get_cartridge_insert_direction()
	_ok(dir.y < -0.8 and dir.z > 0.4, "fit/a cartridge goes in down the lid's face", str(dir))
	body.queue_free()
	_host.queue_free()
	await _frames()


func _system() -> void:
	var sys: RetroSystem = (load("res://Scenes/Objects/system.tscn") as PackedScene).instantiate()
	sys.systemid = "sega_pico"
	add_child(sys)
	sys.freeze = true
	for i in 60:
		await get_tree().physics_frame
	var model := sys.get("_model") as Node
	_ok(model is RetroSystemModelPico, "system/a sega_pico system wears the Pico", str(model))
	if not (model is RetroSystemModelPico):
		sys.queue_free()
		return
	var rack := sys.get("_gear_rack") as ArcadeGearRack
	var pens: Array = rack.items() if rack != null else []
	_ok(pens.size() == 1 and pens[0] is PicoPen, "system/its pen is built", str(pens))
	if pens.size() == 1:
		var pen := pens[0] as PicoPen
		_ok(pen.cord() != null and pen.cord().end_node == model.get_node("PenCordAnchor/CordEntry"), "system/on its cord into the console")
		await _hang(pen, model)
	var slot := sys.get("_cartridge_slot") as Node3D
	var seat := (model as RetroSystemModelPico).lid_part("CartSeat")
	_ok(slot != null and slot.global_position.distance_to(seat.global_position) < 0.001, "system/the slot is at the lid's seat")
	var ports := sys.find_children("*", "MultiAvPort", true, false)
	_ok(ports.size() == 1 and (ports[0] as Node3D).global_position.distance_to(
			(model.get_node("AvSeat") as Node3D).global_position) < 0.001, "system/A/V OUT on the right side", str(ports))
	var shown: Array[String] = []
	for z in sys.find_children("ControllerPort*", "Node3D", true, false):
		if (z as Node3D).is_visible_in_tree():
			shown.append(str(z.name))
	_ok(shown.is_empty(), "system/no controller port shown", str(shown))
	await _book(sys, model as RetroSystemModelPico)
	await _short_book(sys)
	await _tabs(sys)
	sys.queue_free()
	for i in 3:
		await get_tree().process_frame


func _book(sys: RetroSystem, model: RetroSystemModelPico) -> void:
	var dir := "user://pico_tests"
	DirAccess.make_dir_recursive_absolute(dir)
	var rom := ProjectSettings.globalize_path(dir.path_join("Book.md"))
	for n in 7:
		var img := Image.create(480 if n > 0 else 240, 240, false, Image.FORMAT_RGB8)
		img.fill(Color(0.1 * n, 0.5, 0.9))
		if n > 0:
			img.fill_rect(Rect2i(240, 0, 240, 240), Color(0.9, 0.1 * n, 0.2))
		img.save_png(ProjectSettings.globalize_path(dir.path_join("Book_%d.png" % n)))
	var cart := (load("res://Scenes/Objects/media/cartridge.tscn") as PackedScene).instantiate() as RetroCartridge
	cart.systemid = "sega_pico"
	cart.rom_path = rom
	add_child(cart)
	for i in 60:
		await get_tree().physics_frame
		if _painted(cart, "PageFront1"):
			break
	# On the cartridge from the start: spawned in the room or stood on a menu tile, not only once a Pico has it.
	_ok(_painted(cart, "PageFront1") and _painted(cart, "PageBack0"), "book/its pictures are on its pages before it is seated")
	var cover_tex: Texture2D = cart.get("_storyware_cover")
	var label := cart.get_node_or_null("LabelMesh") as MeshInstance3D
	var label_mat := label.get_surface_override_material(0) as BaseMaterial3D if label != null else null
	_ok(cover_tex != null and label_mat != null and label_mat.albedo_texture == cover_tex,
			"book/its _0 picture is its label", "cover %s, label %s" % [cover_tex, label_mat.albedo_texture if label_mat else null])
	# A scraped label landing after it does not cover it.
	cart.call("_dress_label_art", ImageTexture.create_from_image(Image.create(8, 8, false, Image.FORMAT_RGB8)))
	label_mat = label.get_surface_override_material(0) as BaseMaterial3D if label != null else null
	_ok(label_mat != null and label_mat.albedo_texture == cover_tex, "book/a scraped label arriving later does not replace it")
	var cover_card := cart.find_child("Page0", true, false) as Node3D
	_ok(label != null and cover_card != null and cart.to_local(label.global_position).z > cart.to_local(cover_card.global_position).z,
			"book/the label lies on the cover card, not under the pages",
			"label z %.4f, cover z %.4f" % [cart.to_local(label.global_position).z, cart.to_local(cover_card.global_position).z] if label and cover_card else "")
	sys.restore_cartridge(cart)
	for i in 30:
		await get_tree().physics_frame
	var pages: Array = cart.get_meta("pico_pages", [])
	_ok(pages.size() == RetroSystemModelPico.TURNING, "book/a box cartridge gets six turning pages", str(pages.size()))
	await _book_touch(cart, model)
	await _book_keys(model)
	_ok(pages.all(func(g: PicoPageHinge) -> bool: return not g.fixed), "book/six spreads: every leaf turns")
	var faces := 0
	for k in range(1, 7).map(func(n): return "PageFront%d" % n) + range(6).map(func(n): return "PageBack%d" % n):
		if cart.find_child(k, true, false) != null:
			faces += 1
	_ok(faces == 12, "book/with twelve printed faces", str(faces))
	if pages.size() == RetroSystemModelPico.TURNING:
		var p0 := pages[0] as PicoPageHinge
		var p1 := pages[1] as PicoPageHinge
		_ok(p0._can_engage() and not p1._can_engage(), "book/only the cover turns first")
		var cover := cart.find_child("Page0", true, false) as Node3D
		var was := cover.global_position
		p0._apply(179.0, true)
		p1._apply(178.0, true)
		await _frames(3)
		_ok(model.get_page() == 2, "book/two turned read as page 2", str(model.get_page()))
		_ok(not p0._can_engage() and p1._can_engage() and (pages[2] as PicoPageHinge)._can_engage(),
				"book/then only the tops of the two stacks move")
		var moved := cart.to_local(cover.global_position) - cart.to_local(was)
		_ok(moved.x < -0.12, "book/the cover went over to the left", str(moved))
		var second := cart.find_child("Page1", true, false) as Node3D
		var above := cart.to_local(second.global_position).z - cart.to_local(cover.global_position).z
		_ok(above > 0.0005, "book/the page turned last lies on the cover, not under it", str(above))
		p1._apply(120.0, true)
		for i in 60:
			await get_tree().process_frame
		_ok(p1.get_rotation_deg() > 170.0, "book/a page let go past upright falls over", str(p1.get_rotation_deg()))
	for i in 30:
		await get_tree().process_frame
	var front := cart.find_child("PageFront1", true, false) as MeshInstance3D
	var mat := front.get_surface_override_material(0) as BaseMaterial3D if front != null else null
	_ok(mat != null and mat.albedo_texture != null, "book/a spread's right half is on the next page's front")
	if mat != null and mat.albedo_texture != null:
		var c := mat.albedo_texture.get_image().get_pixel(10, 10)
		_ok(c.r > 0.8 and c.b < 0.4, "book/its own half, not the other", str(c))
	var back := cart.find_child("PageBack0", true, false) as MeshInstance3D
	var bmat := back.get_surface_override_material(0) as BaseMaterial3D if back != null else null
	_ok(bmat != null and bmat.albedo_texture != null and bmat.albedo_texture.get_image().get_pixel(10, 10).b > 0.8,
			"book/and its left half on the turned page's back")
	await _lid(sys, model, cart)
	sys.eject_cartridge() if sys.has_method("eject_cartridge") else null
	cart.queue_free()
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


## The keyboard's page keys (Q / E while captured) turn the real leaves: tipped past upright, they fall over, and the
## page read off the book follows.
func _book_keys(model: RetroSystemModelPico) -> void:
	model.turn_book_page(1)
	await get_tree().create_timer(0.6).timeout
	_ok(model.get_page() == 1, "book/the page-on key turns the cover over: page 1", str(model.get_page()))
	model.turn_book_page(1)
	await get_tree().create_timer(0.6).timeout
	_ok(model.get_page() == 2, "book/and again: page 2", str(model.get_page()))
	model.turn_book_page(-1)
	model.turn_book_page(-1)
	await get_tree().create_timer(0.1).timeout
	model.turn_book_page(-1)
	await get_tree().create_timer(0.8).timeout
	_ok(model.get_page() == 0, "book/the page-back key turns them home, and no further: the cover", str(model.get_page()))


## The open spread is a touch surface (PicoBook): u across it from the turned side to the far edge, v down it,
## and the pen over it is pointer 1 to the core (the RetroXR Genesis Plus GX build reads it as the Storyware band).
func _book_touch(cart: RetroCartridge, model: RetroSystemModelPico) -> void:
	var book := model.get("_book_touch") as RetroSystemModelPico.PicoBook
	var hinge := cart.find_child("PageHinge0", true, false) as Node3D
	_ok(book != null and book.get_parent() == hinge, "book/the open spread is a touch surface on the cover's hinge", str(book))
	if book == null or hinge == null:
		return
	# Asymmetric: uv (1, 0) is the top of the right page's far edge, right of the spine and up the cartridge.
	var spine := cart.to_local(hinge.global_position)
	var far_top := cart.to_local(book.to_global(Vector3(book.pad_size.x / 2.0, 0.0, -book.pad_size.y / 2.0)))
	_ok(far_top.x - spine.x > 0.14 and far_top.y - spine.y > 0.07 and is_equal_approx(book.uv_of(book.clamped_local(cart.to_global(far_top))).x, 1.0),
			"book/u runs out from the spine across the open page, v down from its top", "spine %s, far top %s" % [spine, far_top])
	var box := book.get_node("Box") as CollisionShape3D
	var col := cart.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null and col.shape is BoxShape3D:
		var cart_front := (col.shape as BoxShape3D).size.z / 2.0 + col.position.z
		var box_front := cart.to_local(box.global_position).z + 0.0005
		_ok(box_front > cart_front, "book/its pointer box stands in front of the cartridge's own", "%.4f vs %.4f" % [box_front, cart_front])
	var stub := HostStub.new()
	add_child(stub)
	book.host = stub
	var at := book.to_global(Vector3(-book.pad_size.x / 4.0, 0.0, 0.0))   # the turned (left) page, halfway down
	book.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.MOVED, null, book, at, at))
	model.call("_feed_pen", stub)
	var t: Array = stub.touches.back() if not stub.touches.is_empty() else []
	_ok(t.size() == 4 and t[0] == 0 and t[1] == 1 and (t[2] as Vector2).is_equal_approx(Vector2(0.25, 0.5)) and t[3],
			"book/the reticle over the left page is pointer 1, pressed, at u 0.25", str(t))
	_ok(not bool(model.get("_pen_down")), "book/hovering, the pen is up")
	book.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.PRESSED, null, book, at, at))
	_ok(bool(model.get("_pen_down")), "book/a click on it presses the pen")
	book.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.RELEASED, null, book, at, at))
	book.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.EXITED, null, book, at, at))
	model.call("_feed_pen", stub)
	t = stub.touches.back()
	_ok(not t[3] and t[1] == 1 and not bool(model.get("_pen_down")), "book/off it, pointer 1 lets go and the pen is up", str(t))
	book.host = sys_of(model)
	stub.queue_free()


func sys_of(model: Node) -> Node:
	return model.get_parent()


func _painted(cart: Node, face_name: String) -> bool:
	var face := cart.find_child(face_name, true, false) as MeshInstance3D
	var mat := face.get_surface_override_material(0) as BaseMaterial3D if face != null else null
	return mat != null and mat.albedo_texture != null


## A book of four spreads (_0 to _4): four leaves turn, the fifth lies flat as the last page and does not, the sixth is put
## away; turned all the way it reads as page 4.
func _short_book(sys: RetroSystem) -> void:
	var dir := "user://pico_tests_short"
	DirAccess.make_dir_recursive_absolute(dir)
	for n in 5:
		var img := Image.create(480 if n > 0 else 240, 240, false, Image.FORMAT_RGB8)
		img.fill(Color(0.2, 0.1 * n, 0.6))
		img.save_png(ProjectSettings.globalize_path(dir.path_join("Short_%d.png" % n)))
	var cart := (load("res://Scenes/Objects/media/cartridge.tscn") as PackedScene).instantiate() as RetroCartridge
	cart.systemid = "sega_pico"
	cart.rom_path = ProjectSettings.globalize_path(dir.path_join("Short.md"))
	add_child(cart)
	for i in 60:
		await get_tree().physics_frame
		if cart.has_meta("pico_spreads"):
			break
	_ok(int(cart.get_meta("pico_spreads", 0)) == 4, "short/four spreads read", str(cart.get_meta("pico_spreads", 0)))
	var fifth := cart.find_child("PageHinge5", true, false) as Node3D
	_ok(fifth != null and not fifth.visible, "short/the leaf it has no spread for is put away before it is seated")
	sys.restore_cartridge(cart)
	for i in 30:
		await get_tree().physics_frame
	var pages: Array = cart.get_meta("pico_pages", [])
	var model := sys.get_model() as RetroSystemModelPico
	if pages.size() == RetroSystemModelPico.TURNING:
		var fixed: Array = pages.map(func(g: PicoPageHinge) -> bool: return g.fixed)
		_ok(fixed == [false, false, false, false, true, true], "short/four leaves turn, the rest do not", str(fixed))
		_ok((cart.find_child("PageHinge4", true, false) as Node3D).is_visible_in_tree(), "short/the fifth leaf lies there as the last page")
		for j in 4:
			(pages[j] as PicoPageHinge)._apply(179.0 - j, true)
		await _frames(3)
		_ok(model.get_page() == 4 and not (pages[4] as PicoPageHinge)._can_engage(),
				"short/turned all the way it is page 4, and the last page stays down", str(model.get_page()))
	else:
		_ok(false, "short/its pages are rigged", str(pages.size()))
	if sys.has_method("eject_cartridge"):
		sys.eject_cartridge()
	cart.queue_free()
	await _frames()
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _fake_rom(path: String, title: String) -> void:
	var data := PackedByteArray()
	data.resize(0x200)
	data.fill(0x20)
	var t := title.to_ascii_buffer()
	for i in t.size():
		data[0x150 + i] = t[i]
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(data)
	f.close()


func _art_lookup() -> void:
	var dir := ProjectSettings.globalize_path("user://pico_art_tests")
	var art := dir.path_join("Storyware")
	DirAccess.make_dir_recursive_absolute(art)
	var img := Image.create(4, 4, false, Image.FORMAT_RGB8)
	for f in ["sonic the hedgehog's_0.png", "sonic the hedgehog's_1.png", "sonic_1.png", "Crayola Create A World_2.PNG"]:
		img.save_png(art.path_join(f))
	var alias := FileAccess.open(art.path_join("alias.txt"), FileAccess.WRITE)
	alias.store_string("# comment\nCrayola: Create A World = Crayola Create A World\n")
	alias.close()
	_fake_rom(dir.path_join("Sonic Gameworld (USA).md"), "SONIC THE HEDGEHOG'S  GAMEWORLD")
	_fake_rom(dir.path_join("Crayola (USA).md"), "Crayola: Create A World")
	_fake_rom(dir.path_join("Other (USA).md"), "NOTHING LIKE IT")
	img.save_png(dir.path_join("Other (USA)_3.png"))
	var sonic := RetroSystemModelPico.page_art_files(dir.path_join("Sonic Gameworld (USA).md"))
	_ok(sonic.size() == 2 and str(sonic.get(1, "")).ends_with("sonic the hedgehog's_1.png"),
			"art/the header's title finds the longest picture name it begins with", str(sonic))
	var crayola := RetroSystemModelPico.page_art_files(dir.path_join("Crayola (USA).md"))
	_ok(crayola.size() == 1 and crayola.has(2), "art/alias.txt renames a title", str(crayola))
	var other := RetroSystemModelPico.page_art_files(dir.path_join("Other (USA).md"))
	_ok(other.size() == 1 and other.has(3), "art/pictures named for the ROM file come first", str(other))
	for d in [art, dir]:
		for f in DirAccess.get_files_at(d):
			DirAccess.remove_absolute(d.path_join(f))
		DirAccess.remove_absolute(d)


## A book whose pages lie inside its body (sega/pico/cart: the hinges 7.5 to 12.5 under the rims' face), as the
## desktop aims at it: the top page's tab takes the reticle, not the cartridge around it, and a tab that cannot
## turn yet leaves the cartridge to it.
func _tabs(sys: RetroSystem) -> void:
	var cart := (load("res://Scenes/Objects/media/cartridge.tscn") as PackedScene).instantiate() as RetroCartridge
	cart.systemid = "sega_pico"
	add_child(cart)
	for i in 10:
		await get_tree().physics_frame
	var box := ((cart.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D).size
	for j in RetroSystemModelPico.TURNING:
		var hinge := Node3D.new()
		hinge.name = "PageHinge%d" % j
		cart.add_child(hinge)
		hinge.position = Vector3(box.x / 2.0 - RetroSystemModelPico.TAB_X - 0.02, box.y / 2.0 - 0.084,
				box.z / 2.0 - 0.0075 - 0.001 * j)
	sys.restore_cartridge(cart)
	for i in 30:
		await get_tree().physics_frame
	var pages: Array = cart.get_meta("pico_pages", [])
	_ok(pages.size() == RetroSystemModelPico.TURNING, "tabs/a model's six hinges are rigged", str(pages.size()))
	if pages.size() != RetroSystemModelPico.TURNING:
		cart.queue_free()
		return
	var grabber := Node3D.new()
	add_child(grabber)
	var space := cart.get_world_3d().direct_space_state
	var out := cart.global_basis.z.normalized()
	var tilt := cart.global_basis.y.normalized() * 0.6
	var aim := func(page: PicoPageHinge, slant: Vector3) -> Object:
		var at := page.global_position
		var d := (out + slant).normalized()
		var t := InteractionResolver.resolve_desktop(space, at + d * 0.6, at - d * 0.05, grabber)
		return t.action_node if t != null else null
	for j in RetroSystemModelPico.TURNING:
		var page := pages[j] as PicoPageHinge
		var got: Object = aim.call(page, Vector3.ZERO)
		if j == 0:
			_ok(got == page, "tabs/the cover's tab takes the reticle", str(got))
			_ok(aim.call(page, tilt) == page, "tabs/from above too", str(aim.call(page, tilt)))
		else:
			_ok(got != page, "tabs/page %d's tab, under the cover, does not" % j, str(got))
	for j in 5:
		(pages[j] as PicoPageHinge)._apply(179.0 - j, true)
	await _frames(3)
	var last := pages[5] as PicoPageHinge
	_ok(aim.call(last, Vector3.ZERO) == last, "tabs/the last page's tab, the deepest, takes it once it is on top",
			str(aim.call(last, Vector3.ZERO)))
	_ok(aim.call(last, tilt) == last, "tabs/from above too", str(aim.call(last, tilt)))
	if sys.has_method("eject_cartridge"):
		sys.eject_cartridge()
	cart.queue_free()
	grabber.queue_free()
	for i in 3:
		await get_tree().process_frame


## Let go of past its cord's reach, the pen hangs from its tail (CableHaul pulls where the cord is tied on), then goes back.
func _hang(pen: PicoPen, model: Node) -> void:
	if is_instance_valid(pen.captive_well) and pen.captive_well.picked_up_object == pen:
		pen.captive_well.drop_object()
	await get_tree().physics_frame
	var entry := model.get_node("PenCordAnchor/CordEntry") as Node3D
	pen.global_transform = Transform3D(Basis(Vector3.UP, PI / 2.0), entry.global_position + Vector3(0.3, -0.9, 0.0))
	pen.linear_velocity = Vector3.ZERO
	pen.angular_velocity = Vector3.ZERO
	for i in 180:
		await get_tree().physics_frame
	var tail := pen.cord_boss()
	var tip := pen.poke_tool_tip()
	var inv := PhysicsServer3D.body_get_direct_state(pen.get_rid()).inverse_inertia
	print("[pico] hung pen: tail %s tip %s, from entry %.3f m (cord %.2f), inverse inertia %s" % [tail, tip,
			tail.distance_to(entry.global_position), pen.reach(), inv])
	_ok(tail.y - tip.y > 0.05, "system/a pen let go of past its cord hangs from its tail, tip down", "%.3f" % (tail.y - tip.y))
	_ok(tail.distance_to(entry.global_position) < pen.reach() * 1.3, "system/and the cord holds it", "%.3f" % tail.distance_to(entry.global_position))


## The lid folds down over the base with the book in it, and what is on it goes with it; let go short of halfway, it falls open.
func _lid(sys: RetroSystem, model: RetroSystemModelPico, cart: Node3D) -> void:
	var hinge := model.lid_hinge()
	_ok(hinge != null and hinge.get_parent() == model.lid_node(), "lid/it has a hinge, taken by its top edge")
	if hinge == null:
		return
	var slot := sys.get("_cartridge_slot") as Node3D
	var seat := model.lid_part("CartSeat")
	var box := sys.get_node_or_null("LidCollisionShape3D") as Node3D
	var box_was := sys.to_local(box.global_position) if box != null else Vector3.ZERO
	var cart_was := model.to_local(cart.global_position)
	hinge._apply(RetroSystemModelPico.LID_CLOSED_DEG, true)
	for i in 10:
		await get_tree().physics_frame
	_ok(model.lid_closed(), "lid/shut at %d degrees" % int(RetroSystemModelPico.LID_CLOSED_DEG))
	var face_n := model.global_basis.inverse() * model.lid_node().global_basis.z
	_ok(face_n.y < -0.99, "lid/its face turned down onto the base", str(face_n))
	# The lid frame's front at the box's face: on the deck, 28 mm up.
	var face := model.to_local(model.lid_node().global_transform * Vector3(0.0, 0.13, RetroSystemModelPico._LID_POS.z + RetroSystemModelPico._LID_BOX.z / 2.0))
	_ok(absf(face.y - 0.028) < 0.002 and face.z > -0.15 + 0.12, "lid/its face lies on the deck, out over the base", str(face))
	_ok(slot.global_position.distance_to(seat.global_position) < 0.001, "lid/the cartridge's slot goes with it")
	var cart_now := model.to_local(cart.global_position)
	_ok(cart_now.distance_to(cart_was) > 0.1 and cart_now.y < 0.08, "lid/and the book in it", "%s -> %s" % [cart_was, cart_now])
	_ok(box != null and sys.to_local(box.global_position).distance_to(box_was) > 0.1, "lid/and its collision")
	hinge._apply(40.0, true)
	for i in 60:
		await get_tree().process_frame
	_ok(hinge.get_rotation_deg() < 0.5, "lid/let go short of halfway, it falls open onto its foot", "%.1f" % hinge.get_rotation_deg())
	_ok(slot.global_position.distance_to(seat.global_position) < 0.001 and model.to_local(cart.global_position).distance_to(cart_was) < 0.002,
			"lid/open again, the book is back where it was")
