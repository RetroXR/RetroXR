## RetroSystemModelPico — a primitive Sega Pico at the sizes of RetroXR-models' sega/pico/console: a base 379 wide
## and 286 deep lying flat, a lid standing at its back leaning 28 degrees, the Storyware cartridge seated in the
## lid's right half and its pages' bay in the left.
##
## What it feeds Genesis Plus GX, which reads all of it on port 0 (libretro.c, DEVICE_PICO):
##   the pad        the pointer (its full range is the pad), and the mouse's left button while the pen or a
##                  finger is on it (the pen pressing);
##   the red button the mouse's right button;
##   the four keys  the joypad's directions;
##   the pages      the wheel: one notch a page, down to turn on, up to turn back (the core counts them).
## On PicoDrive the red button is also B, the pen's press A and a page an L or R press (_joypad_only): the stock port
## reads a joypad alone and the pen's position does not reach it; RetroXR's build reads the pointer and mouse as Genesis
## Plus GX does (and ignores L/R once it has), so both are sent.
## The pen is wired to the console (PicoPen, built by the gear rack) and its tip pokes.
##
## The lid folds down over the base on its hinge (PicoLidHinge, taken by its top edge); what is on it rides it.
##
## The book's pages turn by hand (PicoPageHinge): a cartridge model's PageHinge0..5 empties, or, on a plain
## box cartridge, card pages built here. The page is the number turned, as the console's six sensors read it.
## PicoDrive's page pictures beside the ROM (<name>_0.png the cover, _1 to _6 the spreads) are printed on them.
class_name RetroSystemModelPico
extends RetroSystemModelDefault

const PEN_SCENE := "res://Scenes/Objects/peripherals/pico_pen.tscn"
## The pen's cord (m). Not measured: long enough to reach every corner of the pad from the channel.
const PEN_CORD := 0.75
## The pen lying in its channel, tip under the hood toward the lid.
const PEN_REST := Vector3(0.158, 0.026, 0.016)
## The pages a Storyware cartridge has as the sensors read them: closed (0) to the last spread (6).
const PAGE_COUNT := 7

## A real pen is sensed over the tablet before its tip touches, and games read it so: Sonic's Gameworld takes no press
## that arrives in the frame the pen appears (pico_book_probe --hover=0 against 5, 2026-12-13). So the tip reaches the
## core only once the pen has been over the pad or book this long, whatever brought it (a fast poke, a click as the
## reticle arrives, the "touch only while clicked" pointer), and a quick press made before that is still delivered,
## for at least PEN_MIN_PRESS_MS. Both estimates.
const PEN_SETTLE_MS := 100
const PEN_MIN_PRESS_MS := 60

const MOUSE_LEFT := 1 << 2
const MOUSE_RIGHT := 1 << 3
const MOUSE_WHEEL_UP := 1 << 4
const MOUSE_WHEEL_DOWN := 1 << 5

## The base, and its strip under the pen's channel (the channel is open to the hand).
const _BASE_BOX := Vector3(0.3365, 0.028, 0.286)
const _BASE_POS := Vector3(-0.02125, 0.014, -0.007)
const _CHANNEL_BOX := Vector3(0.0425, 0.014, 0.286)
const _CHANNEL_POS := Vector3(0.16825, 0.007, -0.007)
## The lid, in its own frame (Lid: x across, y up its face, z out of it).
const _LID_BOX := Vector3(0.379, 0.245, 0.030)
const _LID_POS := Vector3(0.0, 0.1345, -0.019)

const PAD_SIZE := Vector2(0.225, 0.168)
const PAD_POS := Vector3(0.016, 0.0285, 0.007)
const RED_POS := Vector3(-0.139, 0.028, 0.009)
const KEYS_POS := Vector3(-0.139, 0.028, 0.068)
const KEY_OFF := 0.016

## The lid shut: turned this far toward the child, its face on the deck (sega/pico/console: the closed console
## stands on the lid's foot with the base folded up against it, 118 = 90 + the lid's 28 degree lean).
const LID_CLOSED_DEG := 118.0
## The lid turns about a line this far over the knuckles' axis: about the knuckles themselves its face would close
## 14 mm into the deck (the face is 4 from the axis, the deck 18 over it), and the open lid is the same either way.
const LID_AXIS_LIFT := 0.0095
## The lid's grab: along its top edge (the handle), standing just above it so a pointer meets it before the body.
const LID_GRAB_BOX := Vector3(0.30, 0.02, 0.05)
const LID_GRAB_AT := Vector3(0.0, 0.266, -0.012)

## The pages that turn (the last is stuck to the tray), and each turned page's lift over the one before.
const TURNING := 6
const STACK_DEG := 0.8
## A box cartridge's card pages (sega/pico/cart: 151.6 x 150, about 1 thick, their middle 28.6 above the
## body's, their left edge 6 in from its left, hinged 2 in from it).
const CARD_SIZE := Vector2(0.1516, 0.150)
const CARD_T := 0.0008
const CARD_PITCH := 0.0009
const CARD_Y := 0.0286
const CARD_INSET := 0.006
const CARD_HINGE := 0.002
## Each page's index tab, in its hinge's frame: the grab (152.5 out, 49.65 up less 19.0 a page).
const TAB_X := 0.1525
const TAB_Y := 0.04965
const TAB_PITCH := 0.019
const TAB_BOX := Vector3(0.022, 0.026, 0.012)
## How far a tab's grab stands in front of the cartridge's face (_raise_tabs).
const TAB_PROUD := 0.001

var _pad: PicoPad = null
## The desktop keyboard (ScrollLockCapture: Scroll Lock or F3 while the desktop hand holds the Pico's pen and the
## Pico is on): the RETRO_JOYPAD_ direction actions (WASD by default) are its four keys and A or B its red button,
## so a player can point with the pen and press keys at once. WASD stops walking while it lasts.
var _capture: ScrollLockCapture = null
var _capture_eligible := false
var _owns_desktop_scope := false
## The keyboard's keys and red button this frame (bits as _keys), shown on their caps.
var _kb_keys := 0
var _kb_red := false
const ICON_CAPTURE := 0xEC17
const KB_DIRECTIONS := {
	"RETRO_JOYPAD_UP": ControllerBindings.JOYPAD_UP, "RETRO_JOYPAD_DOWN": ControllerBindings.JOYPAD_DOWN,
	"RETRO_JOYPAD_LEFT": ControllerBindings.JOYPAD_LEFT, "RETRO_JOYPAD_RIGHT": ControllerBindings.JOYPAD_RIGHT,
}
const KB_RED := ["RETRO_JOYPAD_A", "RETRO_JOYPAD_B"]
## And the shoulder actions (Q and E by default) turn the book's pages, back and on, by hand as it were.
const KB_PAGE_BACK := "RETRO_JOYPAD_L"
const KB_PAGE_ON := "RETRO_JOYPAD_R"
var _kb_page := 0   # the page key held last frame: -1 back, 1 on, 0 none
## The open book's touch surface (PicoBook), on the seated cartridge; null with none seated.
var _book_touch: PicoBook = null
## Pointer 1 as the core was last told it: over the book, and where (PicoBook).
var _sent_book_over := false
var _sent_book_uv := Vector2(-1, -1)
## Pointer 0 as the core was last told it: the pen over the pad, and where.
var _sent_pad_over := false
var _sent_pad_uv := Vector2(0.5, 0.5)
var _pad_pressed := false
var _book_pressed := false
var _red: VRButton = null
var _keys: Dictionary = {}
## The seated book's page hinges, cover first.
var _book: Array = []
var _lid_turn: Node3D = null
var _lid_hinge: PicoLidHinge = null
## The page the cartridge is open at, and the one the core has been told of.
var _page := 0
var _core_page := 0
var _pen_down := false
## The pen's tip as the core is told it (_tip_to_core), this frame.
var _tip_down := false
## When the pen came over the pad or the book (msec), -1 while it is away; a tip press waiting for it to settle; when
## the tip went down to the core, -1 while it is up.
var _over_since := -1
var _tip_queued := false
var _tip_since := -1
var _sent_mouse := -1
var _sent_pad := -1
## Running on PicoDrive. The stock port reads the Pico as a joypad alone (no pointer, no mouse), so the red button is
## also B, the pen's press A and a page an L or R press (it turns on the press's edge); RetroXR's build (RetroXR/picodrive)
## also reads the pointer and the mouse as Genesis Plus GX does, and once it has, ignores L/R pages. Both are sent, so
## either build plays: a page step is an R/L press AND a wheel notch in one frame (_page_wheel). Asked at power on.
var _joypad_only := false
## The wheel notch sent with a page press on PicoDrive (_joypad_extras), for RetroXR's build.
var _page_wheel := 0
## A page press sent last frame, released this one so the next is an edge.
var _page_pulse := false


## The pad: a HandheldTouchPad whose touch is also the pen pressing. The real pad tracks the pen OVER it as a mouse
## does, and the pen's tip is a button pushed down on it: a game highlights what the cursor is on and takes the
## press there. Touch alone (the cursor arriving with the press, in one frame) left Sonic's Gameworld's title
## options unclickable, so a tip HOVERING over the pad (within HOVER, fingertip or the pen) moves the cursor with
## the pen up and touching it presses; the reticle and laser do the same through the machine's desktop pointer,
## which is HOVER here by default (desktop_pointer_hovers, TouchFeel.POINTER_*; the System tab can change it).
class PicoPad extends HandheldTouchPad:
	## How far above the pad a tip still moves the cursor, metres. Not measured on the real pad.
	const HOVER := 0.04

	var on_press: Callable = Callable()
	var _hover_ctrl: XRController3D = null
	var _laser_over := false
	## Where the pen last was on this surface (0-1 across and down it).
	var uv := Vector2(0.5, 0.5)

	## Nothing goes to the core from here: the model sends this surface's pointer from over() and uv each frame
	## (pointer pressed = the pen OVER it; the tablet reads the pen AWAY otherwise, which games wait for), and the
	## tip's press through on_press.
	func send_local(_idx: int, p: Vector2, pressed: bool) -> void:
		uv = uv_of(p)
		if on_press.is_valid():
			on_press.call(pressed)

	## The pen is over this surface: touching it, a tip hovering over it, or a hovering reticle on it.
	func over() -> bool:
		return _pointer_down or _ctrl != null or _hover_ctrl != null or _laser_over

	func pointer_event(event: XRToolsPointerEvent) -> void:
		super(event)
		match event.event_type:
			XRToolsPointerEvent.Type.EXITED:
				_laser_over = false
			XRToolsPointerEvent.Type.PRESSED, XRToolsPointerEvent.Type.MOVED:
				# Only a hovering pointer stays over it with its button up (TouchFeel.pointer_hovers).
				_laser_over = TouchFeel.pointer_hovers(host, model) and not TouchLift.held()
			XRToolsPointerEvent.Type.RELEASED:
				_laser_over = TouchFeel.pointer_hovers(host, model)

	func release_all() -> void:
		super()
		_laser_over = false
		_hover_ctrl = null

	func process_fingertips(delta: float) -> void:
		super(delta)
		if _pointer_down or _ctrl != null:
			_hover_ctrl = null   # touching: the touch sends the point
			return
		var best: XRController3D = null
		var best_height := INF
		for ctrl: XRController3D in controllers:
			if ctrl == null or not is_instance_valid(ctrl) or not ctrl.get_is_active() or _holding(ctrl):
				continue
			var tip := PokeTip.tip_of(ctrl)
			if not _tip_on(tip, HOVER, EDGE_SLACK):
				continue
			var height := to_local(tip).y * facing
			if height < best_height:
				best = ctrl
				best_height = height
		if best != _hover_ctrl:
			if best != null:
				print("[Pico] tip over the %s (%.0f mm up): the cursor follows it, the pen up" % [label.trim_prefix("pico "), best_height * 1000.0])
			else:
				print("[Pico] tip off the %s" % label.trim_prefix("pico "))
			_hover_ctrl = best
		if best != null:
			send_local(index, clamped_local(PokeTip.tip_of(best)), false)


## The open Storyware book: the tablet reads the pen over it too, below the pad (the RetroXR Genesis Plus GX build's
## pointer 1, Y 0x2f8-0x3f3), which is how a page's printed pictures are chosen (Sonic's Gameworld opens each floor on a
## framed picture of its page and waits for one). Its surface is the whole open spread, both pages, the spine in the
## middle, as PicoDrive's page pictures are: u across the spread, v down it. It sends nothing itself: the model tells
## the core pointer 1 from over() and the point, each frame (_feed_pen).
class PicoBook extends PicoPad:
	pass


## The reticle over the pad moves the cursor and a click presses (TouchFeel.pointer_hovers), unless the System tab says not.
func desktop_pointer_hovers() -> bool:
	return true


## The pad's touch distances, which also put the Touch Screen section on the System tab (TouchFeel).
func touch_screen_defaults_mm() -> Vector2:
	return _pad.defaults_mm() if _pad != null else Vector2(10.0, 16.0)


func brings_own_body() -> bool:
	return true


func get_controller_port_count() -> int:
	return 0


## No sockets: the pen is wired in (captive_gear), so none is shown.
func has_controller_sockets() -> bool:
	return false


func _ready() -> void:
	_build_pad()
	_build_keys()
	if get_parent() is Node3D:
		_capture = ScrollLockCapture.attach(get_parent() as Node3D, _can_capture, ICON_CAPTURE)
		_capture.keeps_reticle = true   # the pen still points at the crosshair while the keys play
	_build_lid()
	_ride_inlet()
	await get_tree().process_frame
	if is_inside_tree() and _pad != null:
		for node in XrControllers.all(get_tree()):
			_pad.controllers.append(node as XRController3D)


func _process(delta: float) -> void:
	var host := get_parent()
	_sync_capture()
	_sync_pen_tip()
	if host == null or host.get("is_powered_on") != true:
		return
	if _pad != null:
		_pad.process_fingertips(delta)
	if _book_touch != null and is_instance_valid(_book_touch):
		_book_touch.process_fingertips(delta)
	_feed_pen(host)
	_tip_down = _tip_to_core()
	_feed(host)


# ── what the core is told ─────────────────────────────────────────────────────

func _feed(host: Node) -> void:
	var lib: Object = host.call("get_libretro_node") if host.has_method("get_libretro_node") else null
	if lib == null:
		return
	var pad := _read_keyboard()
	for bit: int in _keys:
		if (_keys[bit] as VRButton).is_held():
			pad |= 1 << bit
	if _joypad_only:
		pad |= _joypad_extras()
	if pad != _sent_pad:
		lib.call("SetJoypadState", 0, pad, 0, 0, 0, 0)
		_sent_pad = pad
	var mouse := (MOUSE_LEFT if _tip_down else 0) | (MOUSE_RIGHT if _red_held() else 0)
	# A wheel bit is one notch (the extension queues them a frame apiece): one call per page.
	var wheel := 0
	if _joypad_only:
		# PicoDrive's page went with its R/L press (_joypad_extras); the notch is the same step for RetroXR's build.
		wheel = _page_wheel
		_page_wheel = 0
	elif _core_page < _page:
		wheel = MOUSE_WHEEL_DOWN
		_core_page += 1
	elif _core_page > _page:
		wheel = MOUSE_WHEEL_UP
		_core_page -= 1
	if wheel != 0 and not _joypad_only:
		print("[Pico] page %s sent to the core: it is at page %d of the book's %d" % ["down" if wheel == MOUSE_WHEEL_DOWN else "up", _core_page, _page])
	if mouse != _sent_mouse or wheel != 0:
		lib.call("SetMouseState", 0, 0, 0, mouse | wheel)
		# Cleared by the next call: an extension that holds the bit would turn on every frame.
		_sent_mouse = -1 if wheel != 0 else mouse


## The red button, the pen's press and a page step as PicoDrive's joypad bits (see _joypad_only).
func _joypad_extras() -> int:
	var bits := 0
	if _red_held():
		bits |= 1 << ControllerBindings.JOYPAD_B
	if _tip_down:
		bits |= 1 << ControllerBindings.JOYPAD_A
	if _page_pulse:
		_page_pulse = false
	elif _core_page != _page:
		var on := _core_page < _page
		_core_page += 1 if on else -1
		_page_pulse = true
		bits |= 1 << (ControllerBindings.JOYPAD_R if on else ControllerBindings.JOYPAD_L)
		_page_wheel = MOUSE_WHEEL_DOWN if on else MOUSE_WHEEL_UP
		print("[Pico] page %s sent to the core as %s: it is at page %d of the book's %d" % ["down" if on else "up", "R" if on else "L", _core_page, _page])
	return bits


## The pen's tip drawn pressed while it is: from the touch or click (_pen_down) until the press the console was given
## ends (_tip_down), so a quick click still shows. Whether or not the Pico is on: the button clicks either way.
func _sync_pen_tip() -> void:
	var rack: Object = get_parent().get("_gear_rack") if get_parent() != null else null
	if rack == null or not rack.has_method("items"):
		return
	for item: Object in rack.call("items"):
		if item is PicoPen:
			(item as PicoPen).set_tip_pressed(_pen_down or _tip_down)


func _red_held() -> bool:
	return _kb_red or (_red != null and _red.is_held())


# ── the desktop keyboard ──────────────────────────────────────────────────────

## May the keyboard drive the Pico: on, and its pen in the desktop hand.
func _can_capture() -> bool:
	var host := get_parent()
	if host == null or host.get("is_powered_on") != true:
		return false
	# Duck-typed (the rack's items(), a pen's get_picked_up_by()), as a suite stands them in.
	var rack: Object = host.get("_gear_rack")
	if rack == null or not rack.has_method("items"):
		return false
	for item: Object in rack.call("items"):
		if is_instance_valid(item) and item.has_method("get_picked_up_by"):
			var by: Variant = item.call("get_picked_up_by")
			if by is Node and (by as Node).is_in_group("desktop_hand"):
				return true
	return false


## Capture follows eligibility (dropping the pen or switching off gives WASD back), and while it lasts the
## Pico's own key profile is the InputMap (DesktopBindings), as a captured handheld's is.
func _sync_capture() -> void:
	if _capture == null:
		return
	var eligible := _can_capture()
	if eligible != _capture_eligible:
		_capture_eligible = eligible
		_capture.refresh()
		print("[Pico] the keyboard %s (Scroll Lock or F3 while holding the pen)" % ("may drive it" if eligible else "is the player's again"))
	var active := _capture.is_active()
	if active and not _owns_desktop_scope:
		_owns_desktop_scope = true
		DesktopBindings.apply_for_system(str(get_parent().get("systemid")))
		print("[Pico] keyboard captured: WASD the keys, A/B the red button")
	elif not active and _owns_desktop_scope:
		_owns_desktop_scope = false
		DesktopBindings.apply_for_system("")
		print("[Pico] keyboard let go")


## Freed while captured: WASD back to the player, and the shared key map back to the default.
func _exit_tree() -> void:
	if _capture != null:
		_capture.release()
	if _owns_desktop_scope:
		_owns_desktop_scope = false
		DesktopBindings.apply_for_system("")


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or key.is_echo() or _capture == null:
		return
	if _capture.handle_key(key):
		get_viewport().set_input_as_handled()


## Turn the seated book's top page on (`by` > 0: the right stack's top leaf over to the left) or back (< 0: the left
## stack's top leaf home), as a hand does: it is tipped just past upright and falls the rest of the way
## (PicoPageHinge._on_idle), so the pages the room shows and the page the console reads stay one thing.
func turn_book_page(by: int) -> void:
	var leaf: PicoPageHinge = null
	for g in _book:
		var page := g as PicoPageHinge
		if not is_instance_valid(page) or page.fixed or not page._can_engage():
			continue
		if by > 0 and not page.turned():
			leaf = page
			break
		if by < 0 and page.turned():
			leaf = page
	if leaf == null:
		print("[Pico] no page to turn %s (%d leaves seated)" % ["on" if by > 0 else "back", _book.size()])
		return
	print("[Pico] the keyboard turns leaf %d %s" % [leaf.index, "over" if by > 0 else "back"])
	leaf.set_rotation_deg_remote(91.0 if by > 0 else 89.0)


## The captured keyboard's keys (bits as _keys); its red button goes to _kb_red. Both shown on the caps.
func _read_keyboard() -> int:
	var bits := 0
	var red := false
	if _capture != null and _capture.is_active():
		for action: String in KB_DIRECTIONS:
			if Input.is_action_pressed(action):
				bits |= 1 << int(KB_DIRECTIONS[action])
		for action: String in KB_RED:
			red = red or Input.is_action_pressed(action)
		var page := (1 if Input.is_action_pressed(KB_PAGE_ON) else 0) - (1 if Input.is_action_pressed(KB_PAGE_BACK) else 0)
		if page != 0 and page != _kb_page:
			turn_book_page(page)
		_kb_page = page
	else:
		_kb_page = 0
	if bits != _kb_keys:
		for bit: int in _keys:
			(_keys[bit] as VRButton).set_latched_pressed(bits & (1 << bit) != 0)
	if red != _kb_red and _red != null:
		_red.set_latched_pressed(red)
	_kb_keys = bits
	_kb_red = red
	return bits


func _on_pen_press(pressed: bool) -> void:
	_pad_pressed = pressed
	_pen_down = _pad_pressed or _book_pressed


func _on_book_press(pressed: bool) -> void:
	_book_pressed = pressed
	_pen_down = _pad_pressed or _book_pressed


## The tip to the core, after the pen has settled over a surface (PEN_SETTLE_MS).
func _tip_to_core() -> bool:
	var now := Time.get_ticks_msec()
	var over := _sent_pad_over or _sent_book_over
	if not over:
		if _tip_queued or _tip_since >= 0:
			print("[Pico] the pen went away: its press %s" % ("let go" if _tip_since >= 0 else "dropped before it settled"))
		_over_since = -1
		_tip_queued = false
		_tip_since = -1
		return false
	if _over_since < 0:
		_over_since = now
	if _pen_down and _tip_since < 0 and not _tip_queued:
		_tip_queued = true
		if now - _over_since < PEN_SETTLE_MS:
			print("[Pico] tip down %d ms after the pen came over: held until %d ms" % [now - _over_since, PEN_SETTLE_MS])
	if _tip_since < 0:
		if _tip_queued and now - _over_since >= PEN_SETTLE_MS:
			_tip_since = now
	elif not _pen_down and now - _tip_since >= PEN_MIN_PRESS_MS:
		_tip_since = -1
		_tip_queued = false
	return _tip_since >= 0


## Where the pen is, to the core: pointer 0 pressed while it is over the pad, pointer 1 while over the book (which the
## RetroXR Genesis Plus GX and PicoDrive builds read as the Storyware band), neither while it is AWAY. The real tablet
## reports a lifted pen as away and games wait for it: Sonic's Gameworld takes no touch on a floor's page until the pen
## has been away (pico_book_probe, 2026-12-13). Told on a change only.
func _feed_pen(host: Node) -> void:
	var book := _book_touch if _book_touch != null and is_instance_valid(_book_touch) else null
	var book_over := book != null and book.over()
	var pad_over := not book_over and _pad != null and _pad.over()
	_feed_surface(host, 1, "book", book_over, book.uv if book_over else _sent_book_uv)
	_feed_surface(host, 0, "pad", pad_over, _pad.uv if pad_over else _sent_pad_uv)


func _feed_surface(host: Node, index: int, what: String, over: bool, uv: Vector2) -> void:
	var was_over := _sent_book_over if index == 1 else _sent_pad_over
	var was_uv := _sent_book_uv if index == 1 else _sent_pad_uv
	if over == was_over and (not over or uv.is_equal_approx(was_uv)):
		return
	if over != was_over:
		print("[Pico] pen %s the %s%s" % ["over" if over else "off", what, " at (%.2f, %.2f)" % [uv.x, uv.y] if over else ""])
	if index == 1:
		_sent_book_over = over
		_sent_book_uv = uv
	else:
		_sent_pad_over = over
		_sent_pad_uv = uv
	if host.has_method("feed_touch_point"):
		host.feed_touch_point(0, index, uv.clamp(Vector2.ZERO, Vector2.ONE), over)


## Turn the core's page by `by`, within the book (the pages read it themselves: _read_pages).
func turn_pages(by: int) -> void:
	set_page(_page + by, "turned by %+d" % by)


func set_page(page: int, why: String = "set") -> void:
	var was := _page
	_page = clampi(page, 0, PAGE_COUNT - 1)
	if _page != was:
		print("[Pico] page %d -> %d (%s%s)" % [was, _page, why, "" if _page == page else ", clamped from %d" % page])


func get_page() -> int:
	return _page


## The core starts at the cover: so does the book.
func on_power_on() -> void:
	super()
	print("[Pico] powered on: the book back to the cover (%d page hinges seated)" % _book.size())
	_page = 0
	_core_page = 0
	_sent_mouse = -1
	_sent_pad = -1
	_sent_book_over = false
	_sent_pad_over = false
	_page_pulse = false
	var host := get_parent()
	var core: String = host.call("resolve_core_name") if host != null and host.has_method("resolve_core_name") else ""
	_joypad_only = core == "picodrive"
	if _joypad_only:
		print("[Pico] running on PicoDrive: the keys, red button, pen press and pages go as its joypad AND as the pointer and mouse; the stock port reads no pen POSITION, RetroXR's build does")
	_read_pages()


func on_power_off() -> void:
	super()
	print("[Pico] powered off")
	_pen_down = false
	_tip_down = false
	_read_keyboard()
	_over_since = -1
	_tip_queued = false
	_tip_since = -1
	_pad_pressed = false
	_book_pressed = false
	_sent_book_over = false
	_sent_pad_over = false
	if _pad != null:
		_pad.release_all()
	if _book_touch != null and is_instance_valid(_book_touch):
		_book_touch.release_all()


# ── the pen ───────────────────────────────────────────────────────────────────

func captive_gear() -> Array:
	var host := get_parent() as Node3D
	var entry := cord_entry(lid_part("PenCordAnchor"))
	if host == null or entry == null:
		return []
	var to_host := host.global_transform.affine_inverse() * global_transform
	return [{"scene": PEN_SCENE, "kind": "pico_pen", "player": 0, "side": 0, "cord": PEN_CORD,
			"entry": entry, "rest": to_host * Transform3D(Basis(), PEN_REST), "front": Vector3.RIGHT}]


## Where the pen's cord is tied: a shapeless Area3D at the grommet. The rope leaves out the first collision object
## above each end, and tied to the anchor itself that is the console's body, so the cord went through the console.
func cord_entry(anchor: Node3D) -> Node3D:
	if anchor == null:
		return null
	var entry := anchor.get_node_or_null("CordEntry") as Area3D
	if entry == null:
		entry = Area3D.new()
		entry.name = "CordEntry"
		entry.collision_layer = 0
		entry.collision_mask = 0
		entry.monitoring = false
		entry.monitorable = false
		anchor.add_child(entry)
	return entry


# ── fitting out ───────────────────────────────────────────────────────────────

func configure_collision(host: Node3D) -> void:
	for path in ["CollisionShape3D", "PointerArea/CollisionShape3D"]:
		var col := host.get_node_or_null(path) as CollisionShape3D
		if col == null or not (col.shape is BoxShape3D):
			continue
		col.shape = col.shape.duplicate()
		(col.shape as BoxShape3D).size = _BASE_BOX
		col.position = _BASE_POS
		var body := col.get_parent() as CollisionObject3D
		_add_box(body, "ChannelCollisionShape3D", _CHANNEL_BOX, Transform3D(Basis(), _CHANNEL_POS))
		var lid := lid_node()
		if lid != null:
			_add_box(body, "LidCollisionShape3D", _LID_BOX, _in_model(lid) * Transform3D(Basis(), _LID_POS))
			ride_lid(body.get_node("LidCollisionShape3D") as Node3D)


func _add_box(body: CollisionObject3D, node_name: String, size: Vector3, xf: Transform3D) -> void:
	if body == null or body.has_node(node_name):
		return
	var col := CollisionShape3D.new()
	col.name = node_name
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	body.add_child(col)
	col.transform = xf


func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	super(power_btn, reset_btn, eject_btn)
	_seat(power_btn, "PowerSeat")
	_seat(reset_btn, "ResetSeat")


func _seat(btn: Node3D, seat_path: String) -> void:
	var seat := lid_part(seat_path)
	if btn == null or seat == null:
		return
	btn.global_transform = seat.global_transform
	btn.scale = Vector3(0.4, 0.4, 0.4)
	if on_lid(seat):
		ride_lid(btn)


func configure_cartridge_slot(slot: Node3D) -> void:
	var seat := lid_part("CartSeat")
	if seat != null:
		slot.global_transform = seat.global_transform
		ride_lid(slot)
	var v := slot.get_node_or_null("SlotVisual") as MeshInstance3D
	if v != null:
		v.visible = false


## Down the lid's face, tab first into the socket in its ledge.
func get_cartridge_insert_direction() -> Vector3:
	var lid := lid_node()
	return -lid.global_transform.basis.y.normalized() if lid != null else Vector3.DOWN


## A/V OUT is the Mega Drive 2's 9-pin mini-DIN, on the right side.
func av_ports_are_multi_way() -> bool:
	return true


func av_multi_port_scene() -> String:
	return "res://Scenes/Objects/system_models/genesis/genesis_av_port.tscn"


func configure_av_ports(ports: Array) -> void:
	if ports.is_empty():
		return
	var port := ports[0] as Node3D
	var seat := lid_part("AvSeat")
	if port == null or seat == null:
		return
	port.transform = _in_model(seat)
	if on_lid(seat):
		ride_lid(port)
	if port is MultiAvPort:
		(port as MultiAvPort).draw_jack(true)


func prints_own_name() -> bool:
	return true


# ── the controls, built here so their caps are in place before they enter the tree ──

func _build_pad() -> void:
	_pad = PicoPad.new()
	_pad.name = "PadTouch"
	_pad.collision_layer = VRButton.POINTABLE_LAYER | 1
	_pad.pad_size = PAD_SIZE
	_pad.label = "pico pad"
	_pad.model = self
	_pad.on_press = _on_pen_press
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(PAD_SIZE.x, 0.002, PAD_SIZE.y)
	shape.shape = box
	_pad.add_child(shape)
	add_child(_pad)
	_pad.position = PAD_POS
	_pad.host = get_parent()


func _build_keys() -> void:
	_red = _button("RedButton", RED_POS, 0.0195, 0.006, Color(0.86, 0.16, 0.14))
	var offsets := {
		ControllerBindings.JOYPAD_UP: [Vector3(0, 0, -KEY_OFF), Color(0.95, 0.95, 0.92)],
		ControllerBindings.JOYPAD_LEFT: [Vector3(-KEY_OFF, 0, 0), Color(0.55, 0.36, 0.75)],
		ControllerBindings.JOYPAD_RIGHT: [Vector3(KEY_OFF, 0, 0), Color(0.3, 0.7, 0.35)],
		ControllerBindings.JOYPAD_DOWN: [Vector3(0, 0, KEY_OFF), Color(0.95, 0.55, 0.15)],
	}
	for bit: int in offsets:
		var row: Array = offsets[bit]
		_keys[bit] = _button("Key%d" % bit, KEYS_POS + (row[0] as Vector3), 0.0075, 0.004, row[1] as Color)


func _button(node_name: String, pos: Vector3, radius: float, height: float, color: Color) -> VRButton:
	var b := VRButton.new()
	b.name = node_name
	b.state_tint = false
	b.depress_depth = height * 0.5
	b.trigger_radius = 0.008
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(radius * 2.0, height + 0.004, radius * 2.0)
	shape.shape = box
	b.add_child(shape)
	var mesh := MeshInstance3D.new()
	mesh.name = "ButtonMesh"
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 24
	cyl.rings = 1
	mesh.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.5
	if ShellLighting.active():
		cyl.material = mat
	else:
		mesh.material_override = mat
	b.add_child(mesh)
	add_child(b)
	b.position = pos + Vector3(0, height * 0.5, 0)
	return b


# ── the book's pages ──────────────────────────────────────────────────────────

func play_cartridge_insert(cartridge: Node3D, _slot: Node3D) -> void:
	_book = pages_of(cartridge)
	_build_book_touch(cartridge)
	print("[Pico] cartridge inserted: %s, %s" % [_cart_name(cartridge),
			"%d turning pages of %d" % [_book.filter(func(g: PicoPageHinge) -> bool: return not g.fixed).size(), _book.size()] \
					if not _book.is_empty() else "NO pages (the book cannot turn; see the warning above)"])
	_read_pages()


func play_cartridge_eject(cartridge: Node3D, _slot: Node3D) -> void:
	print("[Pico] cartridge ejected: %s, it was open at page %d" % [_cart_name(cartridge), _page])
	_book = []
	if _book_touch != null and is_instance_valid(_book_touch):
		_book_touch.release_all()
		_book_touch.queue_free()
	_book_touch = null
	_book_pressed = false
	_pen_down = _pad_pressed
	set_page(0, "cartridge out")


## A cartridge as a log line names it: its ROM's file, else its node.
func _cart_name(cartridge: Node3D) -> String:
	if cartridge == null or not is_instance_valid(cartridge):
		return "<none>"
	var rom = cartridge.get("rom_path")
	return str(rom).get_file() if rom != null and not str(rom).is_empty() else "'%s' (no ROM path)" % cartridge.name


## A book's page hinges, cover first, made the first time it is seated: on its model's PageHinge0..5 empties, or on
## the card pages a plain box cartridge was given when it was made (PicoStoryware, which paints them).
func pages_of(cartridge: Node3D) -> Array:
	if cartridge == null:
		return []
	if cartridge.has_meta("pico_pages"):
		return cartridge.get_meta("pico_pages")
	# Made with the cartridge (RetroCartridge._ready); a cartridge with no ROM gets its card pages here.
	PicoStoryware.dress(cartridge)
	var own := cartridge.find_child("PageHinge0", true, false) != null
	if not own and not PicoStoryware.build_cards(cartridge):
		push_warning("[Pico] %s: no PageHinge0 in its model and no box body (CartridgeMesh) to lay card pages on: no pages" % _cart_name(cartridge))
		return []
	print("[Pico] %s: rigging its pages on %s" % [_cart_name(cartridge),
			"its PageHinge0..%d" % (TURNING - 1) if own else "card pages built on its box body"])
	var pages: Array = []
	for j in TURNING:
		var hinge := cartridge.find_child("PageHinge%d" % j, true, false) as Node3D
		if hinge == null:
			push_warning("[Pico] %s: PageHinge%d missing (the book needs %d): no pages" % [_cart_name(cartridge), j, TURNING])
			return []
		pages.append(_rig(hinge, j))
	_raise_tabs(cartridge, pages)
	# Each page pivots at its own height in the stack, so turned over it would keep that height and the cover
	# would lie on top: it is lowered as it turns to where the stack is mirrored, the first turned at the bottom.
	var hinges: Array = pages.map(func(g: PicoPageHinge) -> Node3D: return g.get_parent().get_parent().get_parent().get_parent())
	for j in pages.size():
		var g := pages[j] as PicoPageHinge
		g.stack = pages
		var frame := g.get_parent().get_parent().get_parent() as Node3D
		var drop := (hinges[j] as Node3D).to_local((hinges[pages.size() - 1 - j] as Node3D).global_position).z
		g.rotation_changed.connect(func(deg: float) -> void:
			frame.position.z = drop * clampf(deg / 180.0, 0.0, 1.0)
			_read_pages(g))
	cartridge.set_meta("pico_pages", pages)
	_follow_cover(cartridge, pages[0])
	# A book of fewer spreads than six: its last leaves do not turn (its pictures may have come before this, or after).
	PicoStoryware.limit(cartridge)
	return pages


## The open spread's touch surface (PicoBook), on the cover's hinge: x across the spread (the spine at 0, a page
## each side), y down it, out of the page. It lies on the cover, the top of the stack (a turned page lies no higher),
## and a fingertip there touches it; its POINTER box stands at the cartridge's face (a model's pages lie 7.5-12.5 under
## its rims, behind the cartridge's own box), 0.5 in front so the reticle meets it first, and stops short of the
## index tabs at either edge, which stand 1 in front and must stay the first thing met there.
func _build_book_touch(cartridge: Node3D) -> void:
	if _book_touch != null and is_instance_valid(_book_touch):
		_book_touch.queue_free()
	_book_touch = null
	var hinge := cartridge.find_child("PageHinge0", true, false) as Node3D if cartridge != null else null
	if hinge == null:
		print("[Pico] %s: no PageHinge0, so no book to touch" % _cart_name(cartridge))
		return
	var half_w := CARD_SIZE.x - CARD_HINGE
	var book := PicoBook.new()
	book.name = "BookTouch"
	book.label = "pico book"
	book.index = 1
	book.collision_layer = VRButton.POINTABLE_LAYER
	book.collision_mask = 0
	book.pad_size = Vector2(half_w * 2.0, CARD_SIZE.y)
	book.model = self
	book.host = get_parent()
	book.on_press = _on_book_press
	book.controllers = _pad.controllers if _pad != null else book.controllers
	hinge.add_child(book)
	# Local X along the spread, Y out of the page, Z down it (HandheldTouchPad's frame).
	book.transform = Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0)), Vector3(0, 0, CARD_T))
	var face := 0.0005
	for path in ["CollisionShape3D", "PointerArea/CollisionShape3D"]:
		var col := cartridge.get_node_or_null(path) as CollisionShape3D
		if col != null and col.shape is BoxShape3D:
			var front := col.to_global(Vector3(0, 0, (col.shape as BoxShape3D).size.z / 2.0))
			face = maxf(face, book.to_local(front).y + 0.0005)
	var shape := CollisionShape3D.new()
	shape.name = "Box"
	var box := BoxShape3D.new()
	box.size = Vector3((TAB_X - TAB_BOX.x / 2.0 - 0.0015) * 2.0, 0.001, CARD_SIZE.y)
	shape.shape = box
	shape.position = Vector3(0, face, 0)
	book.add_child(shape)
	_book_touch = book
	print("[Pico] %s: its open book is a touch surface, %.0f x %.0f mm, the pointer box %.1f mm off the cover" % [
		_cart_name(cartridge), book.pad_size.x * 1000.0, book.pad_size.y * 1000.0, face * 1000.0])


## Each tab's grab stood up to the cartridge's face, TAB_PROUD in front of it. A model's pages lie inside its
## body (sega/pico/cart: 7.5 to 12.5 under the rims), and the cartridge's collision and pointer boxes are its
## whole body, so a tab's own box, 6 either side of its page, stood behind the face: a desktop ray met the
## cartridge first, and a control only beats what encloses it within ENCLOSURE_DEPTH, so the reticle took the
## cartridge out instead. Raised from the page up to the face (at rest, the box's +Z is the cartridge's), a tab
## is the first thing the ray meets; a tab that cannot turn yet declines it (PicoPageHinge.accepts_pointer_at).
## Card pages on a box cartridge lie on its face already, and keep their boxes.
func _raise_tabs(cartridge: Node3D, pages: Array) -> void:
	var front := -INF
	for path in ["CollisionShape3D", "PointerArea/CollisionShape3D"]:
		var col := cartridge.get_node_or_null(path) as CollisionShape3D
		if col != null and col.shape is BoxShape3D:
			var face := cartridge.to_local(col.to_global(Vector3(0, 0, (col.shape as BoxShape3D).size.z / 2.0)))
			front = maxf(front, face.z)
	if front == -INF:
		return
	for g: PicoPageHinge in pages:
		var leaf := g.get_parent() as Node3D
		if leaf.global_basis.z.normalized().dot(cartridge.global_basis.z.normalized()) < 0.99:
			continue
		var at := cartridge.to_local(g.global_position)
		var face_z := g.to_local(cartridge.to_global(Vector3(at.x, at.y, front))).z + TAB_PROUD
		var shape := g.get_node_or_null("TabBox") as CollisionShape3D
		if shape == null or face_z <= TAB_BOX.z / 2.0:
			continue
		var box := shape.shape as BoxShape3D
		box.size = Vector3(TAB_BOX.x, TAB_BOX.y, face_z + TAB_BOX.z / 2.0)
		shape.position = Vector3(0, 0, (face_z - TAB_BOX.z / 2.0) / 2.0)


## A page's hinge frame: its -Z along the page (+X), turning up (+Z) and over to -X.
func _rig(hinge: Node3D, j: int) -> PicoPageHinge:
	var frame := Node3D.new()
	frame.name = "Turn"
	hinge.add_child(frame)
	frame.basis = Basis(Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0))
	var turn := Node3D.new()
	turn.name = "Page"
	frame.add_child(turn)
	var inner := Node3D.new()
	inner.name = "Leaf"
	turn.add_child(inner)
	inner.basis = frame.basis.inverse()
	for c in hinge.get_children():
		if c != frame:
			c.reparent(inner, false)
	var grab := PicoPageHinge.new()
	grab.name = "PageGrab%d" % j
	grab.target = turn
	grab.min_deg = 0.0
	grab.max_deg = 180.0 - STACK_DEG * j
	grab.box_engages = true
	grab.grip_engages = true
	grab.engage_radius = 0.03
	grab.index = j
	var shape := CollisionShape3D.new()
	shape.name = "TabBox"
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = TAB_BOX
	grab.add_child(shape)
	inner.add_child(grab)
	grab.position = Vector3(TAB_X, TAB_Y - TAB_PITCH * j, 0.0)
	return grab


## What lies on the cover turns with it: a box cartridge's label and the title printed when there is no
## art. They stay the cartridge's children, where it looks for them; a RemoteTransform3D carries them.
func _follow_cover(cartridge: Node3D, cover: PicoPageHinge) -> void:
	var leaf := cover.get_parent() as Node3D
	var boxed := cartridge.find_child("Label", true, false) == null
	var lift := 0.0
	if boxed and not cartridge.has_meta("pico_label_lift"):
		# A box cartridge's label sat on its face; the pages now lie over it (PicoStoryware.build_cards lifts it
		# when it lays the cards; one whose cards came from elsewhere is lifted here).
		lift = (PAGE_COUNT - 1) * CARD_PITCH + CARD_T
	for node_name in ["LabelMesh", "GameLabel"]:
		var n := cartridge.get_node_or_null(node_name) as Node3D
		if n == null or (node_name == "LabelMesh" and not boxed):
			continue
		var follow := RemoteTransform3D.new()
		follow.name = "%sFollow" % node_name
		leaf.add_child(follow)
		follow.global_transform = n.global_transform.translated(cartridge.global_basis.z.normalized() * lift)
		follow.update_scale = false
		follow.remote_path = follow.get_path_to(n)


## The sensors see one more slot uncovered for every page turned.
func _read_pages(moved: PicoPageHinge = null) -> void:
	var n := 0
	for g in _book:
		if is_instance_valid(g) and (g as PicoPageHinge).turned():
			n += 1
	set_page(n, "page %d turned %s" % [moved.index, "over" if moved.turned() else "back"] if moved != null else "pages read")


# ── the pages' pictures ───────────────────────────────────────────────────────

## Where a book's pictures are (PicoStoryware, which paints them on the cartridge): kept here for callers that ask the
## Pico.
static func page_art_files(rom: String) -> Dictionary:
	return PicoStoryware.page_art_files(rom)


# ── the lid ───────────────────────────────────────────────────────────────────

## The lid's node (its parts and seats under it), wherever its hinge has put it.
func lid_node() -> Node3D:
	return (_lid_turn.get_node_or_null("Lid") if _lid_turn != null else get_node_or_null("Lid")) as Node3D


## A seat or anchor of this model by name, on the lid or off it.
func lid_part(part_name: String) -> Node3D:
	var n := get_node_or_null(part_name) as Node3D
	var lid := lid_node()
	if n == null and lid != null:
		n = lid.find_child(part_name, true, false) as Node3D
	return n


func on_lid(n: Node) -> bool:
	var lid := lid_node()
	return n != null and lid != null and lid.is_ancestor_of(n)


func lid_closed() -> bool:
	return _lid_hinge != null and _lid_hinge.closed()


func lid_hinge() -> PicoLidHinge:
	return _lid_hinge


## A node of ours in this model's frame, without needing the tree.
func _in_model(n: Node3D) -> Transform3D:
	var xf := n.transform
	var p := n.get_parent() as Node3D
	while p != null and p != self:
		xf = p.transform * xf
		p = p.get_parent() as Node3D
	return xf


## The lid on its hinge: "Lid" moves under LidTurn, which turns about X on the line LID_AXIS_LIFT over the lid's
## own origin (the knuckles' axis).
func _build_lid() -> void:
	var lid := get_node_or_null("Lid") as Node3D
	if lid == null or _lid_turn != null:
		return
	var at := lid.transform.origin + Vector3(0.0, LID_AXIS_LIFT, 0.0)
	_lid_turn = Node3D.new()
	_lid_turn.name = "LidTurn"
	add_child(_lid_turn)
	_lid_turn.position = at
	remove_child(lid)
	_lid_turn.add_child(lid)
	lid.transform = Transform3D(lid.transform.basis, lid.transform.origin - at)
	_lid_hinge = PicoLidHinge.new()
	_lid_hinge.name = "LidGrab"
	_lid_hinge.target = _lid_turn
	_lid_hinge.min_deg = 0.0
	_lid_hinge.max_deg = LID_CLOSED_DEG
	_lid_hinge.box_engages = true
	_lid_hinge.engage_radius = 0.05
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = LID_GRAB_BOX
	_lid_hinge.add_child(shape)
	lid.add_child(_lid_hinge)
	_lid_hinge.position = LID_GRAB_AT
	# Logged on the change only: the hinge reports every degree as it falls.
	var shut := [_lid_hinge.closed()]
	_lid_hinge.rotation_changed.connect(func(_deg: float) -> void:
		if _lid_hinge.closed() != shut[0]:
			shut[0] = _lid_hinge.closed()
			print("[Pico] lid %s" % ("shut" if shut[0] else "opened")))


## Something of the machine's on the lid (the cartridge's slot, a jack, the lid's collision) follows it as it turns.
func ride_lid(node: Node3D) -> void:
	var lid := lid_node()
	if node == null or lid == null:
		return
	if not node.is_inside_tree() or not lid.is_inside_tree():
		ride_lid.call_deferred(node)
		return
	var rider_name := "Ride%d" % node.get_instance_id()
	if lid.has_node(rider_name):
		return
	if node is VRButton and _lid_hinge != null and not _lid_hinge.yields_to.has(node):
		_lid_hinge.yields_to.append(node as VRButton)
		print("[Pico] %s rides the lid: the lid's grab yields the pointer to it" % node.name)
	var r := RemoteTransform3D.new()
	r.name = rider_name
	r.update_scale = false
	lid.add_child(r)
	r.global_transform = node.global_transform.orthonormalized()
	r.remote_path = r.get_path_to(node)


## The DC jack goes in the model's DcInAnchor after the machine is built (SystemPower, deferred): once it is
## there, it rides the lid when the anchor is on it.
func _ride_inlet() -> void:
	var mouth := lid_part("DcInAnchor")
	if mouth == null or not on_lid(mouth):
		return
	for i in 120:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		var host := get_parent()
		if host == null:
			continue
		for port: Node in host.find_children("*", "Port", true, false):
			if port is DcPort and not is_ancestor_of(port) and (port as Node3D).global_position.distance_to(mouth.global_position) < 0.01:
				ride_lid(port as Node3D)
				return
