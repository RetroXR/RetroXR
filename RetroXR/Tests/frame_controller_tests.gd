## Steam Frame controller self-tests: what a held pad and a handheld send for one,
## the View button's tap and hold, the bindings layer and the page that edits it, and
## that the OpenXR action map can feed all of it. No headset: a hand here is an
## XRController3D on a tracker that says it is a Frame.
##
##     "$godot" --headless --path RetroXR res://Tests/frame_controller_tests.tscn
##
## NOT covered: that SteamVR accepts the profile, and how any of it feels. Nobody on
## the project has a Frame (docs/dev/steam-frame.md).
##
## Writes the player's user://controller_bindings.json, put back byte for byte.
extends "res://Tests/test_suite.gd"

const B = preload("res://Scripts/Data/bindings/controller_bindings.gd")
const TOUCH := "/interaction_profiles/oculus/touch_controller"

var _trackers: Array[XRControllerTracker] = []
var _left: XRController3D
var _right: XRController3D


## The spawn menu's controller with the menu itself taken away.
class MenuStub:
	extends "res://Scripts/UI/spawn_menu/spawn_menu_controller.gd"
	var verbs := 0
	var toggles := 0
	var hides := 0
	func _ready() -> void: pass
	func _process(_d: float) -> void: pass
	func _menu_verb() -> void: verbs += 1
	func _toggle_menu() -> void: toggles += 1
	func _hide_menu() -> void: hides += 1
	func _note_menu_verb_used() -> void: pass
	func _apply_menu_locomotion_blocks(_l: bool, _r: bool) -> void: pass


func _ready() -> void:
	suite_tag = "frame"
	var saved: Variant = _snapshot_file(B.SAVE_PATH)
	_restore_file(B.SAVE_PATH, null)
	_left = _hand("left_hand")
	_right = _hand("right_hand")

	_test_detection()
	_test_pad_bits()
	_test_sticks()
	_test_touch_is_unchanged()
	_test_tap()
	_test_view_opens_the_menu()
	_test_layers()
	_test_editor()
	_test_action_map()

	_restore_file(B.SAVE_PATH, saved)
	for t in _trackers:
		XRServer.remove_tracker(t)
	_finish()


func _hand(tracker: StringName) -> XRController3D:
	var t := XRControllerTracker.new()
	t.name = tracker
	t.profile = FrameController.PROFILE
	XRServer.add_tracker(t)
	_trackers.append(t)
	var c := XRController3D.new()
	c.tracker = tracker
	add_child(c)
	return c


## JSON reads a bit back as a float.
func _ints(map: Dictionary) -> Dictionary:
	var out := {}
	for k: String in map:
		out[k] = int(map[k])
	return out


func _profile(p: String) -> void:
	for t in _trackers:
		t.profile = p


func _press(source: String, value: Variant) -> void:
	_trackers[0 if source.begins_with("left_") else 1].set_input(
		source.trim_prefix("left_").trim_prefix("right_"), value)


func _test_detection() -> void:
	_ok(FrameController.is_frame(_left) and FrameController.connected(), "detect/a Frame is one")
	_profile(TOUCH)
	_ok(not FrameController.is_frame(_left) and not FrameController.connected(), "detect/a Touch is not")
	_ok(not FrameController.is_frame(null), "detect/nor is no hand at all")
	_profile(FrameController.PROFILE)


## Each source alone, through both of the hosts that read one.
func _test_pad_bits() -> void:
	var want := {
		"left_dpad_up": B.JOYPAD_UP, "left_dpad_down": B.JOYPAD_DOWN,
		"left_dpad_left": B.JOYPAD_LEFT, "left_dpad_right": B.JOYPAD_RIGHT,
		"left_shoulder": B.JOYPAD_L, "left_trigger": B.JOYPAD_L2, "left_primary_click": B.JOYPAD_L3,
		# By position: the Frame's A is the bottom button, which is the RetroPad's B.
		"right_ax_button": B.JOYPAD_B, "right_b_button": B.JOYPAD_A,
		"right_x_button": B.JOYPAD_Y, "right_y_button": B.JOYPAD_X,
		"right_menu_button": B.JOYPAD_START, "right_shoulder": B.JOYPAD_R,
		"right_trigger": B.JOYPAD_R2, "right_primary_click": B.JOYPAD_R3,
	}
	var pad := RetroController.new()
	pad._load_bindings()
	var handheld := HandheldInput.new()
	handheld._load_bindings()
	for host: Object in [pad, handheld]:
		var who := "pad" if host == pad else "handheld"
		for source: String in want:
			var left := source.begins_with("left_")
			var ctrl := _left if left else _right
			_press(source, 1.0)
			# The room's own stand-ins are down too, as the action map has them: a D-pad
			# press must not be a face button as well.
			if source.contains("dpad_"):
				_press("left_by_button", 1.0)
				_press("left_ax_button", 1.0)
			_eq(int(host.call("_apply_buttons_for_ctrl", ctrl, left)), 1 << int(want[source]),
				"%s/%s" % [who, source])
			_press(source, 0.0)
			_press("left_by_button", 0.0)
			_press("left_ax_button", 0.0)
			host.call("_apply_buttons_for_ctrl", ctrl, left)
		_press("left_grip", 1.0)
		_eq(int(host.call("_apply_buttons_for_ctrl", _left, true)), 0, who + "/a grip only holds it")
		_press("left_grip", 0.0)
		host.call("_apply_buttons_for_ctrl", _left, true)
	pad.free()
	handheld.free()


## A pad in the left hand with the stick pushed up and left: what it sends.
class StickPad:
	extends RetroController
	var sent: Array = []
	func _ready() -> void: pass
	func _has_input_target() -> bool: return true
	func _send_with_physical(btn: int, alx: int, aly: int, _arx: int, _ary: int) -> void:
		sent = [btn, alx, aly]


class StickHandheld:
	extends HandheldInput
	var sent: Array = []
	func _ready() -> void: pass
	func _send_joypad(btn: int, alx: int, aly: int, _arx: int, _ary: int) -> void:
		sent = [btn, alx, aly]


class HostStub:
	extends XRToolsPickable
	var systemid := ""
	var is_powered_on := true
	var pad_guid := ""
	var pad_ordinal := 0
	func _ready() -> void: pass


func _test_sticks() -> void:
	var pad := StickPad.new()
	pad._load_bindings()
	pad._holding_ctrl = _left
	var host := HostStub.new()
	add_child(host)
	var handheld := StickHandheld.new()
	handheld._host = host
	handheld._load_bindings()
	handheld._holding_ctrl = _left
	var up_left := (1 << B.JOYPAD_UP) | (1 << B.JOYPAD_LEFT)
	_trackers[0].set_input(&"primary", Vector2(-1, 1))
	for p: String in [FrameController.PROFILE, TOUCH]:
		_profile(p)
		var want := [0 if p == FrameController.PROFILE else up_left, -0x7fff, -0x7fff]
		var who := "a Frame's left stick is the analog one alone" if want[0] == 0 else "a Touch's is the D-pad too"
		pad._process(0.016)
		_eq(pad.sent, want, "stick/pad: " + who)
		handheld._process(0.016)
		_eq(handheld.sent, want, "stick/handheld: " + who)
	_trackers[0].set_input(&"primary", Vector2.ZERO)
	_profile(FrameController.PROFILE)
	pad.free()
	handheld.free()
	host.free()


func _test_touch_is_unchanged() -> void:
	_profile(TOUCH)
	var pad := RetroController.new()
	_press("left_ax_button", 1.0)
	_press("left_dpad_up", 1.0)
	_eq(int(pad._apply_buttons_for_ctrl(_left, true)), 1 << B.JOYPAD_X, "touch/still reads its own map")
	_press("left_ax_button", 0.0)
	_press("left_dpad_up", 0.0)
	pad.free()
	_profile(FrameController.PROFILE)


func _test_tap() -> void:
	var tap := FrameController.Tap.new()
	_ok(not tap.pressed(true, 1000) and not tap.pressed(true, 1100), "tap/nothing while it is down")
	_ok(tap.pressed(false, 1200) and tap.pressed(false, 1290), "tap/sent when it comes up")
	_ok(not tap.pressed(false, 1200 + FrameController.TAP_MS), "tap/and over again")
	tap.pressed(true, 2000)
	_ok(not tap.pressed(false, 2000 + FrameController.HOLD_MS), "tap/a hold sends nothing")
	# Through the pad, so the map's View source is the one that is a tap.
	var b := FrameController.Buttons.new()
	var latch := InputLatch.new()
	_press("left_menu_button", 1.0)
	_eq(b.bits(_left, true, latch, 5000), 0, "tap/View down is not Select yet")
	_press("left_menu_button", 0.0)
	_eq(b.bits(_left, true, latch, 5100), 1 << B.JOYPAD_SELECT, "tap/View let go is")


func _test_view_opens_the_menu() -> void:
	var m := MenuStub.new()
	m._left_ctrl = _left
	_trackers[0].set_input(&"menu_button", true)
	m._tick_view_button(100)
	m._tick_view_button(2000)
	_eq([m.verbs, m.toggles], [1, 0], "view/with the hand free it is the menu verb at once, once")
	_trackers[0].set_input(&"menu_button", false)
	m._tick_view_button(2100)

	m.disabled = true
	_eq(m.hides, 1, "view/taking hold of something closes the menu")
	_trackers[0].set_input(&"menu_button", true)
	m._tick_view_button(3000)
	m._tick_view_button(3000 + FrameController.HOLD_MS - 1)
	_eq([m.verbs, m.toggles], [1, 0], "view/over a held thing a press does nothing yet")
	m._tick_view_button(3000 + FrameController.HOLD_MS)
	m._tick_view_button(9000)
	_eq(m.toggles, 1, "view/held, it opens the menu, once")
	m.disabled = true
	_eq(m.hides, 1, "view/and the other hand letting go does not close it")
	_trackers[0].set_input(&"menu_button", false)
	m._tick_view_button(9100)

	_profile(TOUCH)
	_trackers[0].set_input(&"menu_button", true)
	m._tick_view_button(10000)
	m._tick_view_button(20000)
	_eq([m.verbs, m.toggles], [1, 1], "view/a Touch's menu button is left alone")
	_trackers[0].set_input(&"menu_button", false)
	_profile(FrameController.PROFILE)
	m.free()


func _test_layers() -> void:
	_restore_file(B.SAVE_PATH, null)
	var frame := B.DEFAULT_FRAME_BUTTON_MAP.duplicate()
	frame["left_grip"] = B.JOYPAD_SELECT
	var rest := [B.DEFAULT_BUTTON_MAP, B.DEFAULT_STICK_MAP, B.DEFAULT_LIGHTGUN_MAP]
	for sid: String in ["", "__frame_selftest"]:
		# From nothing each time: a global map with the same change in it would answer
		# for a platform's that was lost.
		_restore_file(B.SAVE_PATH, null)
		var who := "global" if sid.is_empty() else "platform"
		B.save_for_system(sid, rest[0], rest[1], rest[2], null, null, null, frame)
		_eq(int(B.get_for_system(sid)["frame_buttons"]["left_grip"]), B.JOYPAD_SELECT, "layer/%s round-trips" % who)
		_eq(_ints(B.get_for_system(sid)["buttons"]), B.DEFAULT_BUTTON_MAP, "layer/%s leaves the Touch map alone" % who)
		B.save_for_system(sid, rest[0], rest[1], rest[2])
		_eq(int(B.get_for_system(sid)["frame_buttons"]["left_grip"]), B.JOYPAD_SELECT, "layer/%s survives another save" % who)
	_restore_file(B.SAVE_PATH, null)


func _test_editor() -> void:
	for sid: String in ["", "nes"]:
		var who := "global" if sid.is_empty() else sid
		var ed := ControlsBindingEditor.new()
		add_child(ed)
		ed._systemid = sid
		ed._build_xr_controls(ed)
		if sid.is_empty():
			var missing: Array = []
			for src: String in B.FRAME_SOURCE_LABELS:
				if ed._controls_opts.get("btn:" + src) == null:
					missing.append(src)
			_eq(missing, [], "editor/a row for every Frame input")
			(ed._controls_opts["btn:left_grip"] as VRDropdown).item_selected.emit(B.JOYPAD_B)
		else:
			_eq(ed._xr_source_for_bit(B.JOYPAD_UP), "left_dpad_up", "editor/nes Up reads the D-pad")
			ed._on_console_xr_changed("b", "left_grip")
		_eq(str(ed._sticks_map()["stick_left"]), "left", "editor/%s shows the Frame's own left stick" % who)
		(ed._controls_opts["stick:stick_right"] as VRDropdown).item_selected.emit("dpad")
		var got := B.get_for_system(sid)
		_eq([got["frame_buttons"]["stick_right"], got["sticks"]["stick_right"]], ["dpad", "right"],
			"editor/%s writes a stick to the Frame layer only" % who)
		_eq(int(got["frame_buttons"]["left_grip"]), B.JOYPAD_B, "editor/%s writes the Frame layer" % who)
		_eq(_ints(got["buttons"]), B.DEFAULT_BUTTON_MAP, "editor/%s and not the Touch one" % who)
		ed._on_controls_reset()
		ed.free()
	_restore_file(B.SAVE_PATH, null)

	_profile(TOUCH)
	var touch := ControlsBindingEditor.new()
	add_child(touch)
	touch._build_xr_controls(touch)
	_ok(touch._controls_opts.has("btn:left_ax_button") and not touch._controls_opts.has("btn:left_dpad_up"),
		"editor/a Touch still gets the Touch page")
	touch.free()
	_profile(FrameController.PROFILE)

	for hand: String in ["left", "right"]:
		for key: String in ControllerDiagram.FRAME["rows"][hand]:
			var src := "%s_%s" % [hand, key]
			_ok(ControllerDiagram.FRAME["anchors"][hand].has(key)
				and B.FRAME_SOURCE_LABELS.has(src) and B.DEFAULT_FRAME_BUTTON_MAP.has(src)
				and ResourceLoader.exists(ControllerDiagram.GLYPH_DIR + str(ControllerDiagram.FRAME_GLYPHS.get(src))
					+ ConsolePadDiagram.GLYPH_EXT), "picture/%s has its dot, name, default and glyph" % src)


## The inputs Godot's own profile has (openxr_valve_controller_extension.cpp). One path
## the runtime does not know loses the WHOLE profile, so a stray one is a dead controller.
const BOTH := ["grip/pose", "aim/pose", "grip_surface/pose", "shoulder/touch", "shoulder/click",
	"trigger/value", "trigger/touch", "trigger/click", "squeeze/value", "squeeze/touch", "squeeze/click",
	"thumbstick", "thumbstick/click", "thumbstick/touch"]
const LEFT := ["view", "dpad_up", "dpad_down", "dpad_left", "dpad_right"]
const RIGHT := ["menu", "a", "b", "x", "y"]


func _test_action_map() -> void:
	var map := load("res://openxr_action_map.tres") as OpenXRActionMap
	var profile := map.find_interaction_profile(FrameController.PROFILE)
	_ok(profile != null, "map/has the Frame's profile")
	if profile == null:
		return
	var legal: Array = ["/user/hand/left/output/haptic", "/user/hand/right/output/haptic"]
	for side: String in ["left", "right"]:
		for p: String in BOTH:
			legal.append("/user/hand/%s/input/%s" % [side, p])
		for p: String in (LEFT if side == "left" else RIGHT):
			legal.append("/user/hand/%s/input/%s/click" % [side, p])
			legal.append("/user/hand/%s/input/%s/touch" % [side, p])
	var stray: Array = []
	var fed: Dictionary = {}
	for i in profile.get_binding_count():
		var b := profile.get_binding(i)
		if b.binding_path not in legal:
			stray.append(b.binding_path)
		var side := "left_" if b.binding_path.begins_with("/user/hand/left") else "right_"
		fed[side + b.action.resource_name] = true
		_ok(map.get_action_set(0).actions.has(b.action), "map/%s is in the action set" % b.action.resource_name)
	_eq(stray, [], "map/binds nothing a Frame has not got")
	var unfed: Array = []
	for src: String in B.FRAME_SOURCE_LABELS:
		if not fed.has(src):
			unfed.append(src)
	_eq(unfed, [], "map/feeds every source a held pad reads")
	var felt: Array = []
	for i in profile.get_binding_count():
		felt.append(profile.get_binding(i).binding_path)
	var unfelt: Array = legal.filter(func(p: String) -> bool:
		return p.ends_with("/touch") and "/system/" not in p and "/squeeze/" not in p and p not in felt)
	_eq(unfelt, [], "map/a finger resting on any control reaches the drawn hand")
