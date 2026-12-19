## DesktopPickup — mouse-driven object pickup for desktop (non-VR) mode.
##
## Attach to XRCamera3D.  When XR is not active:
##   Left-click             — pick up the XRToolsPickable under the cursor.
##   Shift + Left-click     — on an FPS-snap object (light gun, Wii Remote): pick it
##                       up to LOOK AT, held on the ray like anything else, not
##                       raised to aim (see FPS-snap mode).
##   Shift + Left-click     — on a held object: its action() (press) and action_release()
##                       (release), exactly what a VR controller's trigger does to the
##                       pickable it holds (FunctionPickup). It stays in the hand; a plain
##                       click drops it. An FPS-snap or desktop_shift_drop object, whose
##                       plain click is already its own, is dropped by Shift + click instead.
##   Scroll up/down    — push/pull the held object along the camera ray.
##                       Pulled all the way in, one more notch CATCHES it into the
##                       hand (a comfortable pose in front of you; a handheld faces
##                       you screen-on); scroll up sends it back out on the ray.
##                       (Disabled for FPS-snap objects.)
##   Left click, held — the object is let go when the button comes back UP, and not
##                       when it goes down, so a press on one of its own controls (a
##                       console's power switch) works it instead of dropping it.
##   Left drag on it  — turns it as the middle drag does, with Options > Left-Drag Turns
##                       Held Object on (off by default); past CLICK_DRAG_PX it drops nothing.
##   Right click       — the OFF HAND: a tap stows what you hold off to the side (left of the
##                       view, right with Options > Left-Handed), leaving the main hand free to
##                       grab something else; with something stowed a tap swaps the two, and with
##                       an empty hand it takes the stowed thing back. HOLDING the button PEEKS: the
##                       stowed thing comes into the view (so a stylus in the main hand can touch
##                       its screen) and goes back to the side on release. Not for FPS-snap or
##                       desktop_shift_drop objects, whose right click is their own.
##   Middle-mouse drag — rotate the held object in place, the REVERSE of aircraft
##                       controls (the player found those wrong): mouse right
##                       yaws the far side LEFT, mouse up pitches the far side
##                       DOWN. Shift + horizontal drag rolls it (right =
##                       counter-clockwise). (Disabled for FPS-snap objects.)
##
## FPS-snap mode:
##   Objects with a truthy "desktop_fps_snap" property (e.g. the LightGun) are
##   locked to a fixed lower-right offset from the camera instead of floating
##   freely on the ray.  This gives an FPS-style weapon view.  The hand pivot's
##   orientation matches the camera so the weapon always aims where you look.
##
##   Picked up with Shift held, it is not raised to aim but INSPECTED: held as any
##   other object is (on the ray, scrolled along it, turned, caught into the hand,
##   and dropped by a plain click), and it does not play — the object reads
##   DesktopPickup.inspecting(self) and leaves the game's input alone.
##
##   An FPS-snap object may also name a COMPANION — a second object it arrives
##   with, which gets the mirrored lower-LEFT slot, i.e. the player's other hand.
##   The Wiimote's Nunchuk is the case this exists for: it is a separate pickable
##   on a cord, so without a slot of its own it hung off the remote and dragged
##   along the floor.  Declared by a desktop_companion() method returning the
##   pickable or null, and re-read every frame — plug the cord in mid-hold and it
##   comes to hand, pull it out and it drops.
##
## Objects must have collision on layer 3 ("Pickable") to be grabbable.
##
## The "fake hand" (_hand_pivot, group "desktop_hand") is an invisible Node3D
## child that acts as the grabber.  XRToolsGrabDriver follows its
## global_transform, so moving/rotating the pivot moves/rotates the held object.
class_name DesktopPickup
extends Node3D

const InteractionTargetType := preload("res://Scripts/Interaction/interaction_target.gd")

var _floor_preview: RayFloorPreview

## Scroll step in metres
const SCROLL_STEP := 0.075
const MIN_DIST    := 0.15
const MAX_DIST    := 5.0

## Mouse sensitivity for rotation (radians per pixel)
const ROT_SENSITIVITY := 0.008

## Pointer travel (pixels) that turns a click into a drag.
const CLICK_DRAG_PX := 6.0

## Where a caught object rides, in camera space: right, down, forward. Low and near, as a
## console is held to be played.
const HAND_LOCAL := Vector3(0.0, -0.10, -0.40)
## How far (degrees) you may look away from where the hand holds it before it follows: a little
## give, so a small look does not drag it, but it stays in front of you. It used to be 24/18 and
## widened with the object's size (to 60) so the crosshair could sweep across a console to a switch
## on its edge; the object then sat well off to the side, trailing, and the player did not want
## that (2026-10-22). A control on an edge is reached by tipping the object towards you instead.
const HAND_DEADZONE_YAW := 6.0
const HAND_DEADZONE_PITCH := 5.0
## How fast the hand catches up once it has to (1 / seconds).
const HAND_FOLLOW_RATE := 12.0
## Anything bigger than this (its reach from the held point, metres) is held further off, in
## proportion, so it does not fill the view or pass through the camera.
const HAND_ROOM_REACH := 0.25
## Something with no screen and smaller than that comes in until it fills this much of the
## view's width (object_distance), no nearer than HAND_FOCUS_MIN: it used to sit at HAND_LOCAL,
## 40 cm out, whatever its size, so a small thing was as far off as a pad.
const HAND_OBJECT_FRACTION := 0.40
## A handheld is held by its SCREEN: that point sits at the crosshair, `HAND_SCREEN_FRACTION`
## of the view's width wide, as near as HAND_FOCUS_MIN and no further than HAND_FOCUS_MAX.
const HAND_SCREEN_FRACTION := 0.30
const HAND_FOCUS_MIN := 0.14
const HAND_FOCUS_MAX := 0.40
## A flat thing held by its face (a book, a comic: desktop_hold_face) is brought in until it fits the view
## with this fraction of the width AND of the height to spare for a border, as near as HAND_FOCUS_MIN and no
## further than HAND_FIT_MAX: as much of the picture as the view can hold, none of it cut off.
const HAND_FIT_FRACTION := 0.85
const HAND_FIT_MAX := 1.5
## How fast a caught object settles into the hand (1 / seconds).
const HAND_BLEND_RATE := 6.0

## FPS-snap local offset from camera: right, down, forward.
## Applied as a Transform3D in camera-local space so the weapon is always
## in the same screen-space corner regardless of where the player looks.
const FPS_SNAP_LOCAL := Transform3D(Basis.IDENTITY, Vector3(0.20, -0.22, -0.45))
## A held poking tool over a touch surface (_pose_on_touch_surface): how far its tip stands off the glass while not
## pressing; where the hand holding it is, in the eye's frame (right, up, ahead: low on the right, as the FPS slot), so
## the tool runs from the point back toward it as a held pen does and never hides the point; and how much of the
## surface's normal is mixed in, so it stands off the glass rather than lying along it.
const TOUCH_HOVER_LIFT := 0.015
const TOUCH_HAND := Vector3(0.14, -0.22, -0.2)
const TOUCH_STAND := 0.25

## The companion's slot: the same offset mirrored across the view, so the pair
## reads as one in each hand. Same depth and drop as the weapon slot on purpose —
## anything else and the two sit at visibly different distances.
const FPS_SNAP_COMPANION_LOCAL := Transform3D(Basis.IDENTITY, Vector3(-0.20, -0.22, -0.45))

## The off hand: where a stowed object rides, in camera space (x is mirrored for the side), and how long
## the right button must be held before a tap becomes a peek.
const OFF_HAND_X := 0.20
const OFF_HAND_Y := -0.14
const PEEK_HOLD_S := 0.25
## Set on a stowed object, for tests and for scripts that want to know.
const OFF_HAND_META := &"desktop_off_hand"
## Held out on the ray no further than this (metres, MIN_DIST is 0.15: a few notches of the wheel in) the object is close to the eye, and its own controls are aimed at
## as when it is caught (aims_past_held): a cartridge, a power switch is clicked instead of the whole thing. Further
## out a click means "put it down there", and a control the crosshair happens to cross must not take it.
const NEAR_CONTROLS_DIST := 0.35

## The off hand's badge: a yellow hand (left, or right with Options > Left-Handed) drawn as the InputPrompts glyphs are
## (white outline on a 64 px square, tinted), at the stowed object's outer top corner, so what is in the OFF hand reads
## apart from what is in the main one without covering it. Built from this source at run time (no import step).
const OFF_BADGE_SVG := "<svg width=\"64\" height=\"64\" xmlns=\"http://www.w3.org/2000/svg\"><g fill=\"none\" stroke=\"#FFFFFF\" stroke-width=\"4\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M14 36 V20 a4 4 0 0 1 8 0 V30 M22 30 V13 a4 4 0 0 1 8 0 V29 M30 29 V10 a4 4 0 0 1 8 0 V29 M38 29 V14 a4 4 0 0 1 8 0 V37 l5 -7 a4 4 0 0 1 6.5 4.6 L48 49 c-3 4.5 -8 7 -14 7 h-6 c-8 0 -14 -6 -14 -14 Z\"/></g></svg>"
const OFF_BADGE_COLOR := Color(1.0, 0.85, 0.0, 1.0)
const OFF_BADGE_PIXEL := 0.00022
## How far above the top edge of the object (as seen) the badge floats, in metres: just over it, in the middle.
const OFF_BADGE_GAP := 0.025
var _off_badge : Sprite3D = null
## The stowed object's mesh bounds (visual_bounds, its own frame), measured once per object for the badge.
var _off_badge_box := AABB()
var _off_badge_of : Node3D = null

## What the off hand keeps about its object: the hold state that belongs to the THING, not to the hand.
class OffSlot extends RefCounted:
	var object: XRToolsPickable
	var pivot: Node3D
	var cam_basis := Basis.IDENTITY
	var default_basis := Basis.IDENTITY
	var focus_local := Vector3.ZERO
	var focus_width := 0.0
	var focus_height := 0.0
	var focus_radius := 0.0
	var face_stamp := -1
	var fit_gain := 1.0
	var grab_dist := 1.5
	var catch_from := Transform3D.IDENTITY
	var blend := 0.0
	var yaw := 0.0
	var pitch := 0.0

var _held_object : XRToolsPickable = null

## A release carries the held object's own motion, as a headset hand's does (XRToolsFunctionPickup's
## averager): a flick of the mouse throws, a still hand sets it down. Before 2026-12-02 every desktop
## release was at zero speed, so nothing could be tossed. Below THROW_MIN_SPEED it is a set-down
## (the hold's own settling is not a throw), and a mouse flick is far less exact than an arm, so
## both speeds are capped.
const THROW_SAMPLES := 7
const THROW_MIN_SPEED := 0.4
const THROW_MAX_SPEED := 6.0
const THROW_MAX_SPIN := 12.0
var _throw_averager := XRToolsVelocityAverager.new(THROW_SAMPLES)
## The held FPS-snap object was picked up with Shift, to look at rather than to aim.
var _inspect : bool = false

## Set on an object while it is inspected, for its own script and its hint to read.
const INSPECT_META := &"desktop_inspect"
var _grab_dist   : float = 1.5

var _hand_pivot  : Node3D    = null
var _desktop_pointer : XRToolsDesktopFunctionPointer = null

## The two hand pivots. `_hand_pivot` is whichever holds the MAIN object (or is idle); an object keeps
## its pivot for as long as it is held, and stowing or swapping only changes which pivot is the main
## one, so nothing is ever re-picked (every grab handler would run twice).
var _pivots: Array[Node3D] = []
var _off : OffSlot = null
var _rmb_down : bool = false
var _rmb_ms : int = 0
var _peeking : bool = false
var _peek_k : float = 0.0
## While the right button is down with something stowed, the mouse MOVES THE OFF HAND's object wherever you want
## in the view (metres across the view, at its depth) and the wheel moves it nearer or further (`_peek_dz`); the
## main hand's object does not move, and the left button works the stowed thing's controls as it does any object's
## (open and close a case, take a disc out, put it back). It goes back to the side when the button comes up.
var _peek_off := Vector2.ZERO
var _peek_dz : float = 0.0
## True while the right button is down with something stowed: the look-around ignores the mouse for as long as it
## is down, which moves the stowed object instead (MovementDesktopTurn asks, as it does about left_drag).
static var right_drag : bool = false
## Left held, right held, something stowed, and the left press not on a control: the mouse TURNS the stowed object
## (as the left drag turns the main hand's) instead of moving it.
var _off_turning : bool = false
## Left down with right held and something stowed, but on one of its controls: a click there is the control's, a
## drag past CLICK_DRAG_PX turns the stowed object instead (_off_turning).
var _off_left : bool = false
## Left down on one of the MAIN object's own controls: the press is held back (defers_press) until the button comes
## up; a drag past CLICK_DRAG_PX turns the object instead, and the control is never pressed.
var _ctl_armed : bool = false
## The press above is on a PART seated in the held object (a cartridge in its slot): let go without a drag, the held
## object goes to the off hand and the part comes out into the main hand (_take_part).
var _part_armed : Node3D = null

var _companion_object : XRToolsPickable = null
var _companion_pivot  : Node3D = null

var _middle_held : bool = false
## Left held and dragged past CLICK_DRAG_PX with the object in hand: turning it, as the middle
## button does, and the release lets go of nothing. Only with AppPrefs.left_drag_turn on.
var _left_turning : bool = false
## True from a left press that is on the held object (a click to drop it or a drag to turn it),
## with AppPrefs.left_drag_turn on, until the button comes up: the look-around ignores the mouse meanwhile, or turning the object
## would turn the player too (MovementDesktopTurn asks, as it does about the middle button).
static var left_drag : bool = false
var _left_drag : float = 0.0
## True while the object is CAUGHT: in the hand, rather than floating on the ray.
var _hand_hold : bool = false
## 0 when it was just caught, 1 once it has settled; and the pose it was caught from.
var _hold_blend : float = 1.0
## The held poking tool in the hand pivot's frame while it is posed on a touch surface; null when it is not.
var _touch_pose_offset: Variant = null
var _touch_pose_of: Node = null
## A fitted face (a book) is MEASURED once it has settled: its corners projected through the real camera, and the
## distance scaled until it fills HAND_FIT_FRACTION of the view. The sums above assume a field of view, a unit scale
## and a face of the size the object says; a screen is the judge of all three. _hand_fit_pass counts the checks made
## since the last (re)fit (FIT_PASSES at most), _hand_fit_wait the ticks spent settled before one.
const FIT_PASSES := 3
const FIT_SETTLE_TICKS := 4
const FIT_TOLERANCE := 0.03
var _hand_fit_gain : float = 1.0
var _hand_fit_pass : int = FIT_PASSES
var _hand_fit_wait : int = 0
var _hand_fit_logged : float = 0.0
var _dimmed : PickableHighlight = null
## _held_highlight's answer, and the object it is for.
var _highlight : PickableHighlight = null
var _highlight_of : XRToolsPickable = null
var _catch_from : Transform3D = Transform3D.IDENTITY
## Notches of resistance given so far past the pull-in limit, how long since the last, and the
## shiver they set off (1 just after a notch, fading to 0).
## Which way the hand points, as yaw and pitch (radians): the frame the held object rides in.
## It trails the camera with a dead zone instead of being bolted to it, so looking over a
## held console moves the crosshair across it.
var _hand_yaw : float = 0.0
var _hand_pitch : float = 0.0
## The object's orientation in the hand, in THAT frame.
var _hand_cam_basis : Basis = Basis.IDENTITY
## The orientation it is caught in, which scrolling in again returns it to.
var _hand_default_basis : Basis = Basis.IDENTITY
## A handheld held by its screen: the screen's middle in the object's own space, and how wide it
## is. Width 0 means there is no such thing, and the object is held by its origin as before.
var _hand_focus_local : Vector3 = Vector3.ZERO
var _hand_focus_width : float = 0.0
## A face held to FIT the view (a book): its height too (0 for a screen, which is held by its width alone), and the
## object's stamp when it was fitted (desktop_hold_stamp): the hold is refitted when it moves, -1 for no such object.
var _hand_focus_height : float = 0.0
var _hand_face_stamp : int = -1
## How far the held thing reaches from that point (metres): how far the gaze may stray from it
## before the hand has to follow, so that any part of it can be looked at.
var _hand_focus_radius : float = 0.0
## Left went down with something held and nothing of its own under the crosshair: the
## object is let go when the button comes back up.
var _drop_armed : bool = false
## Shift + left went down on a held object: its action() ran, and its
## action_release() is owed when the button comes back up (_has_desktop_action).
var _action_armed : bool = false
var _hovered_target : Node3D = null

## Left button down over something that answers to a click (a cart lying in a push
## tray). Held until the button comes back up — a release without travel is the
## click, travel first is a pull — so the grab has to wait for one or the other.
## A grab that has to be held for a few seconds (HoldToGrab): which target, and for how long.
var _hold := HoldToGrab.new()
var _pending_click : Node3D = null
var _pending_grab  : Node3D = null
var _pending_inspect : bool = false
var _click_drag    : float = 0.0


func _ready() -> void:
	_floor_preview = RayFloorPreview.new()
	_floor_preview.source = self
	add_child(_floor_preview)
	# Invisible pivot that the grabbed object follows.
	# Uses DesktopHandPivot script to satisfy XRToolsPickable's grabber interface
	# (picked_up_ranged property + drop_object() callback).
	# Placed in the "desktop_hand" group so light_gun.gd / retro_controller.gd
	# can detect desktop-grab in their _on_grabbed_signal handlers.
	var pivot_script := load("res://Scripts/Desktop/desktop_hand_pivot.gd")
	_hand_pivot = Node3D.new()
	_hand_pivot.set_script(pivot_script)
	_hand_pivot.name = "DesktopHand"
	_hand_pivot.add_to_group("desktop_hand")
	_hand_pivot._owner_pickup = weakref(self)
	_hand_pivot._drop_method = &"_on_hand_dropped"
	_hand_pivot._wants_self = true
	add_child(_hand_pivot)

	# The other of the two hands (see _pivots): idle until something is stowed.
	var second := Node3D.new()
	second.set_script(pivot_script)
	second.name = "DesktopOffHand"
	second.add_to_group("desktop_hand")
	second._owner_pickup = weakref(self)
	second._drop_method = &"_on_hand_dropped"
	second._wants_self = true
	add_child(second)
	_pivots = [_hand_pivot, second]

	# The other hand. Same shim and the same group — HeldHint reads "desktop_hand"
	# to decide which platform's hints an object shows, and a companion held by
	# something outside the group would advertise the VR drop combo.
	_companion_pivot = Node3D.new()
	_companion_pivot.set_script(pivot_script)
	_companion_pivot.name = "DesktopCompanionHand"
	_companion_pivot.add_to_group("desktop_hand")
	_companion_pivot._owner_pickup = weakref(self)
	_companion_pivot._drop_method = &"_on_companion_drop_object"
	add_child(_companion_pivot)

	_desktop_pointer = get_node_or_null("FunctionDesktopPointer") as XRToolsDesktopFunctionPointer


func _unhandled_input(event: InputEvent) -> void:
	# Only active in desktop mode
	if get_viewport().use_xr:
		return

	if event is InputEventMouseButton:
		var mbe := event as InputEventMouseButton
		match mbe.button_index:
			MOUSE_BUTTON_LEFT:
				if not mbe.pressed:
					left_drag = false
				if mbe.pressed:
					if _rmb_down and is_off_holding() and not is_turning():
						# Right held with something stowed: the left drag turns the stowed object. On one of its
						# controls a click (no travel) is still the control's: the pointer holds the press back.
						_left_drag = 0.0
						if _crosshair_on_control():
							_off_left = true
						else:
							_off_turning = true
						_start_peek()
						get_viewport().set_input_as_handled()
					elif is_turning():
						# A click mid-turn is neither a drop nor a press on whatever the turn
						# has brought under the crosshair.
						get_viewport().set_input_as_handled()
					elif CordGrab.instance != null and CordGrab.instance.desk_holding():
						# A cord taken by its middle (CordGrab): the next click lets go.
						CordGrab.instance.desk_release()
						get_viewport().set_input_as_handled()
					elif _held_object and _held_part(true) != null:
						# A part seated in what is held (a cartridge): a click takes it out, a drag turns the holder.
						_part_armed = _held_part(true)
						_drop_armed = false
						_ctl_armed = true
						_left_drag = 0.0
						left_drag = true
						get_viewport().set_input_as_handled()
					elif _held_object:
						# The click drops what is held -- but on the way UP, so that a press
						# on one of the object's own controls (a console's power switch) is
						# THAT control's: it is lit under the crosshair and the pointer works
						# it, and the object stays in the hand.
						# Shift+click drops any held object; a plain click also drops
						# non-FPS-snap objects (books, controllers, etc.).
						# FPS-snap objects (light gun) require Shift+click to drop because
						# plain left-click is the shoot/trigger action while the gun is held.
						# Objects with desktop_shift_drop (mouse) do too — plain click is
						# their own LEFT button while held.
						if _crosshair_on_control():
							# On one of its controls (or any): a click works it, but only once the button comes up
							# without travel (the pointer defers the press); dragged, it turns the held object.
							_drop_armed = false
							if defers_press(_resolve_interaction_target(true)):
								_ctl_armed = true
								_left_drag = 0.0
								left_drag = true
								get_viewport().set_input_as_handled()
							_log_click_kept()
						elif mbe.shift_pressed and _has_desktop_action():
							# The held object's own action, as VR's trigger calls it: the
							# release goes to it too, not to a drop.
							_action_armed = true
							print("[Desktop] Shift+click: %s's action" % _held_object.name)
							_held_object.action()
							get_viewport().set_input_as_handled()
						elif mbe.shift_pressed or not (_is_fps_snap() or _needs_shift_drop()):
							_drop_armed = true
							_left_drag = 0.0
							left_drag = AppPrefs.left_drag_turn
							get_viewport().set_input_as_handled()
					else:
						_try_grab(mbe.shift_pressed)
				elif _off_turning or _off_left:
					_off_turning = false
					_off_left = false
					get_viewport().set_input_as_handled()
				elif _ctl_armed:
					# Came up without a drag: the pointer gives the control its click, or the part comes out.
					_ctl_armed = false
					left_drag = false
					var part := _part_armed
					_part_armed = null
					if is_instance_valid(part):
						_take_part(part)
						get_viewport().set_input_as_handled()
				elif _action_armed:
					_action_armed = false
					if is_instance_valid(_held_object):
						_held_object.action_release()
					get_viewport().set_input_as_handled()
				elif _left_turning:
					# The drag that turned it ends; nothing is dropped.
					_left_turning = false
					get_viewport().set_input_as_handled()
				elif _drop_armed:
					_drop_armed = false
					if _held_object:
						_drop()
					get_viewport().set_input_as_handled()
				elif _hold.is_active():
					# Let go before the ring was full: it was not a grab.
					_hold.cancel()
					_show_hold_progress(0.0)
				elif _pending_click != null:
					# Came back up without travelling: it was a click.
					var clicked := _pending_click
					_pending_click = null
					_pending_grab = null
					if is_instance_valid(clicked):
						clicked.desktop_click_action()
					get_viewport().set_input_as_handled()

			MOUSE_BUTTON_MIDDLE:
				_middle_held = mbe.pressed

			MOUSE_BUTTON_RIGHT:
				_on_right_button(mbe.pressed)

			# Wheel DOWN brings the held object toward you, wheel UP sends it away. Pulled all
			# the way in, one more notch down catches it into the hand; wheel UP lets it
			# back out onto the ray.
			MOUSE_BUTTON_WHEEL_UP:
				if mbe.pressed and CordGrab.instance != null and CordGrab.instance.desk_holding():
					CordGrab.instance.desk_scroll(1)
					get_viewport().set_input_as_handled()
				elif _peeking:
					if mbe.pressed:
						_peek_wheel(-1.0)
					get_viewport().set_input_as_handled()
				elif _held_object and not _is_fps_snap():
					if _hand_hold:
						_release_to_ray()
					else:
						_grab_dist = clampf(_grab_dist + SCROLL_STEP, MIN_DIST, MAX_DIST)
					get_viewport().set_input_as_handled()

			MOUSE_BUTTON_WHEEL_DOWN:
				if mbe.pressed and CordGrab.instance != null and CordGrab.instance.desk_holding():
					CordGrab.instance.desk_scroll(-1)
					get_viewport().set_input_as_handled()
				elif _peeking:
					if mbe.pressed:
						_peek_wheel(1.0)
					get_viewport().set_input_as_handled()
				elif _held_object and not _is_fps_snap():
					if _hand_hold:
						# Scrolling in again, already in the hand, puts it back the way it was
						# caught: screen to you, in front of you. For a thing turned to show a
						# switch on its edge that is the way back.
						_reset_hand_pose()
					elif _grab_dist <= MIN_DIST + 0.0005:
						_catch()
					else:
						_grab_dist = clampf(_grab_dist - SCROLL_STEP, MIN_DIST, MAX_DIST)
					get_viewport().set_input_as_handled()

	elif event is InputEventMouseMotion and _rmb_down and is_off_holding():
		# The button is down with something stowed: the view stays where it is and the stowed object follows the mouse,
		# or, with the left button down too, turns.
		if _off_left:
			_left_drag += (event as InputEventMouseMotion).relative.length()
			if _left_drag >= CLICK_DRAG_PX:
				_off_left = false
				_off_turning = true
				_cancel_deferred_press()
		if _off_turning:
			_turn_off(event as InputEventMouseMotion)
		elif not _off_left:
			_move_peeked(event as InputEventMouseMotion)

	elif event is InputEventMouseMotion and _ctl_armed and _held_object != null:
		# Pressed on a control and dragged: a turn, not a press; the control never hears of it.
		_left_drag += (event as InputEventMouseMotion).relative.length()
		if _left_drag >= CLICK_DRAG_PX:
			_ctl_armed = false
			_part_armed = null
			_cancel_deferred_press()
			if not _is_fps_snap() and not _needs_shift_drop():
				_left_turning = true
				_turn_held(event as InputEventMouseMotion)
		get_viewport().set_input_as_handled()
		get_viewport().set_input_as_handled()

	elif event is InputEventMouseMotion and _pending_click != null:
		# Travelled while held: the player is pulling it out, not pressing it.
		_click_drag += (event as InputEventMouseMotion).relative.length()
		if _click_drag >= CLICK_DRAG_PX:
			var target := _pending_grab
			_pending_click = null
			_pending_grab = null
			if is_instance_valid(target):
				_grab_target(target, _pending_inspect)

	elif event is InputEventMouseMotion and _drop_armed and left_drag and _held_object != null \
			and not _is_fps_snap() and not _needs_shift_drop():
		# Left held on the object and dragged: not a click to drop it but a turn, the same
		# as the middle button's. Short of CLICK_DRAG_PX it is still a click.
		_left_drag += (event as InputEventMouseMotion).relative.length()
		if _left_drag >= CLICK_DRAG_PX:
			_drop_armed = false
			_left_turning = true
		if _left_turning:
			_turn_held(event as InputEventMouseMotion)
			get_viewport().set_input_as_handled()

	elif event is InputEventMouseMotion and _left_turning and _held_object != null:
		_turn_held(event as InputEventMouseMotion)
		get_viewport().set_input_as_handled()

	elif event is InputEventMouseMotion and _middle_held:
		_turn_held(event as InputEventMouseMotion)
		# Always consume mouse motion while MMB is held so MovementDesktopTurn
		# doesn't also rotate the player.
		get_viewport().set_input_as_handled()


## Turn the held object by this mouse motion: yaw and pitch, roll instead of yaw with Shift.
## Made by the middle button's drag and by the left button's.
func _turn_held(motion: InputEventMouseMotion) -> void:
	if _held_object and not _is_fps_snap() and _hand_hold:
		# In the hand the turn is made in the hand's own frame, on the pose it is held in (a
		# handheld starts screen to you, and can be tipped to show a switch on its edge).
		var hdelta := motion.relative
		if motion.shift_pressed:
			_hand_cam_basis = Basis(Vector3.FORWARD, -hdelta.x * ROT_SENSITIVITY) * _hand_cam_basis
		else:
			_hand_cam_basis = Basis(Vector3.UP, hdelta.x * ROT_SENSITIVITY) * _hand_cam_basis
		_hand_cam_basis = (Basis(Vector3.RIGHT, hdelta.y * ROT_SENSITIVITY) * _hand_cam_basis).orthonormalized()
	elif _held_object and not _is_fps_snap():
		var delta := motion.relative
		# The reverse of aircraft semantics (nose = far side, pointing away from the
		# camera), at the player's request: mouse right -> nose yaws left, mouse up ->
		# nose pitches down. Shift+drag horizontal -> roll, right = counter-clockwise.
		# Axes are built in world space and premultiplied onto the pivot's
		# global basis — Node3D.rotate() expects parent-space axes, so feeding
		# it world-space camera axes skewed the rotation whenever the camera
		# was turned.
		var pitch_axis := global_transform.basis.x.normalized()
		var roll_axis := (-global_transform.basis.z).normalized()
		var flat_fwd := -global_transform.basis.z
		flat_fwd.y = 0.0
		if flat_fwd.length_squared() > 0.0001:
			roll_axis = flat_fwd.normalized()
			pitch_axis = roll_axis.cross(Vector3.UP).normalized()
		var pivot_basis := _hand_pivot.global_basis
		if motion.shift_pressed:
			pivot_basis = Basis(roll_axis, -delta.x * ROT_SENSITIVITY) * pivot_basis
		else:
			pivot_basis = Basis(Vector3.UP, delta.x * ROT_SENSITIVITY) * pivot_basis
		pivot_basis = Basis(pitch_axis, delta.y * ROT_SENSITIVITY) * pivot_basis
		_hand_pivot.global_basis = pivot_basis.orthonormalized()


func _physics_process(delta: float) -> void:
	_clear_stale_left()
	right_drag = _rmb_down and is_off_holding()
	_update_reticle_highlight()
	_update_touch_hand()
	_tick_hold(delta)
	_tick_off(delta)

	if not _held_object:
		_throw_averager.clear()
		return
	if get_viewport().use_xr:
		_drop()
		return
	_throw_averager.add_transform(delta, _held_object.global_transform)

	if _pose_on_touch_surface():
		_release_companion()
	elif _is_fps_snap():
		# Lock weapon to camera-local FPS slot — orientation tracks camera exactly
		# so the barrel always points straight ahead.
		_hand_pivot.global_transform = global_transform * _fps_local(FPS_SNAP_LOCAL)
		_sync_companion()
	elif _hand_hold:
		_hold_blend = minf(_hold_blend + delta * HAND_BLEND_RATE, 1.0)
		_refit_face()
		_measure_fit()
		_follow_gaze(delta)
		_hand_pivot.global_transform = _hand_pose(_hold_blend)
		_release_companion()
	else:
		# Standard ray-hold: slide along camera forward at the stored distance
		var fwd := -global_transform.basis.z.normalized()
		_hand_pivot.global_position = global_position + fwd * _grab_dist
		_release_companion()


## A held poking tool (a stylus, the Pico's pen: anything with poke_tool_tip) with the crosshair on a touch surface
## (anything answering touch_surface_normal: HandheldTouchPad, the Pico's pad and book, a DS's bottom screen, a TV
## showing one) is drawn AT the crosshair, not in its slot: its tip on the glass while the click is down, and
## TOUCH_HOVER_LIFT above it otherwise, or while Alt lifts a hovering pointer (TouchLift), so what the hand shows is
## what the screen is told. Off the surface it goes back to its slot. Returns true while it poses the tool.
func _pose_on_touch_surface() -> bool:
	if _inspect or not _held_object.has_method("poke_tool_tip"):
		return _end_touch_pose()
	var t := _resolve_interaction_target(false)
	var surf := _touch_surface_of(t)
	if surf == null:
		return _end_touch_pose()
	var n: Vector3 = surf.call("touch_surface_normal")
	if n.is_zero_approx():
		return _end_touch_pose()
	var hovers := surf.has_method("touch_surface_hovers") and bool(surf.call("touch_surface_hovers"))
	var down := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not (hovers and TouchLift.held())
	if _touch_pose_of != _held_object or _touch_pose_offset == null:
		_touch_pose_of = _held_object
		_touch_pose_offset = _hand_pivot.global_transform.affine_inverse() * _held_object.global_transform
		print("[DesktopPickup] %s posed on the touch surface %s (%s)" % [_held_object.name, surf.name,
				"its pointer hovers" if hovers else "touches only while clicked"])
	var tip_local := _held_object.to_local(_held_object.call("poke_tool_tip") as Vector3)
	var want := touch_tool_pose(tip_local, t.position, n, global_transform, down)
	_hand_pivot.global_transform = want * (_touch_pose_offset as Transform3D).affine_inverse()
	return true


## Where a poking tool whose tip is `tip_local` (in its own frame) goes to touch `hit` on a surface facing `normal`
## (either way: turned to the eye), seen from `eye`: tip on the glass when `down`, TOUCH_HOVER_LIFT off it otherwise,
## its body running back toward the hand (TOUCH_HAND), lifted off the glass by TOUCH_STAND of the normal.
static func touch_tool_pose(tip_local: Vector3, hit: Vector3, normal: Vector3, eye: Transform3D, down: bool) -> Transform3D:
	var n := normal.normalized()
	if n.dot(eye.origin - hit) < 0.0:
		n = -n
	var to_hand := ((eye * TOUCH_HAND) - hit).normalized()
	var tail := (to_hand + n * TOUCH_STAND).normalized()
	var turn := Basis(Quaternion(tip_local.normalized(), -tail)) if tip_local.length() > 0.001 else Basis.looking_at(-tail)
	var tip_at := hit + n * (0.0 if down else TOUCH_HOVER_LIFT)
	return Transform3D(turn, tip_at - turn * tip_local)


## What the crosshair's ray sees through (InteractionResolver.resolve_desktop): a held poking tool, which is drawn at the
## crosshair over a touch surface and is never what is pointed at. Anything else held keeps its controls aimable.
func ray_passes_through() -> Node:
	return _held_object if is_instance_valid(_held_object) and _held_object.has_method("poke_tool_tip") else null


func _end_touch_pose() -> bool:
	if _touch_pose_offset != null:
		print("[DesktopPickup] %s off the touch surface: back to its slot" % (_touch_pose_of.name if is_instance_valid(_touch_pose_of) else "the tool"))
	_touch_pose_offset = null
	_touch_pose_of = null
	return false


## The touch surface the crosshair is on, or null: the pointer target or the node hit, whichever answers
## touch_surface_normal, and only where it says the ray is on its glass (touch_surface_hit, a DS's whole body).
static func _touch_surface_of(t: InteractionTarget) -> Node:
	if t == null or not t.is_valid():
		return null
	for n: Node in [t.pointer_event_target, t.hit_node]:
		if is_instance_valid(n) and n.has_method("touch_surface_normal"):
			if n.has_method("touch_surface_hit") and not bool(n.call("touch_surface_hit", t.hit_node)):
				return null
			return n
	return null


## The crosshair is a pointing hand while it is on a touch surface (_touch_surface_of), with or without a stylus in
## the hand: a click there is a finger, or the stylus, on the glass. Told on a change only.
var _touch_hand := false


func _update_touch_hand() -> void:
	var on := not get_viewport().use_xr and _touch_surface_of(_resolve_interaction_target(false)) != null
	if on == _touch_hand:
		return
	_touch_hand = on
	get_tree().call_group("desktop_reticle", "set_touch_hand", on)


## True while the desktop hand is holding something (spawn-into-hand gate).
func is_holding() -> bool:
	return _held_object != null


## True while something is stowed in the off hand.
func is_off_holding() -> bool:
	return _off != null and is_instance_valid(_off.object)


## What the off hand keeps, or null.
func off_held_object() -> XRToolsPickable:
	return _off.object if is_off_holding() else null


## True while `obj` is stowed in a desktop off hand.
static func off_hand(obj: Node) -> bool:
	return is_instance_valid(obj) and obj.get_meta(OFF_HAND_META, false) == true


## The FPS-snap slots, mirrored for a left-handed player (x only).
func _fps_local(slot: Transform3D) -> Transform3D:
	if not AppPrefs.left_handed:
		return slot
	return Transform3D(slot.basis, Vector3(-slot.origin.x, slot.origin.y, slot.origin.z))


## -1 = the left of the view (the off hand's side), +1 = the right with Options > Left-Handed.
func _off_side() -> float:
	return 1.0 if AppPrefs.left_handed else -1.0


## True while the held object is being turned (the middle drag, or the left one past
## CLICK_DRAG_PX). The pointer aims at nothing meanwhile: left live, a control the turn swung
## under the crosshair lit up and took the next click.
func is_turning() -> bool:
	return _off_turning or (_held_object != null and not _is_fps_snap() and (_middle_held or _left_turning))


## True while the held object floats out on the ray rather than being caught in the hand. Its own
## controls are out of reach meanwhile: the angle it hung at decided which switch the crosshair
## met, and a click meant to drop it worked that switch. Caught, they are aimed at on purpose.
func on_ray() -> bool:
	return _held_object != null and not _is_fps_snap() and not _hand_hold


## The pointer asks this on a left press that would work `t`: true holds that press back until the button comes up
## (a click works the control, a drag turns the object). Only for a control on what the hands hold: the main hand's
## object when its controls are aimable (aims_past_held false), or the stowed one while the right button is down.
func defers_press(t: InteractionTarget) -> bool:
	var vp := get_viewport() if is_inside_tree() else null
	if (vp != null and vp.use_xr) or t == null or not t.is_valid():
		return false
	if _rmb_down and is_off_holding() and InteractionResolver.on_held(_off.object, t):
		return true
	return _held_object != null and not _is_fps_snap() and not _needs_shift_drop() and not aims_past_held() \
		and InteractionResolver.on_held(_held_object, t)


## What the crosshair is on when that is a PART seated in the held object (a cartridge in a console's slot, a disc in its
## tray: a pickable held by a snap zone inside it), with the held object near enough for its parts to be aimed at
## (aims_past_held false): the node to grab it by (the zone or the pickable), or null.
func _held_part(refresh: bool) -> Node3D:
	if _held_object == null or _is_fps_snap() or _needs_shift_drop() or aims_past_held() \
			or not is_inside_tree() or get_viewport().use_xr:
		return null
	var t := _resolve_interaction_target(refresh)
	if t == null or not t.is_valid() or not t.can_grab or not is_instance_valid(t.action_node):
		return null
	return t.action_node if part_of(_held_object, t.action_node) else null


## True when `node` (a grab target, as the resolver hands it back) is something ATTACHED to `holder`, whatever holds it
## there: a snap zone inside it holding something (a cartridge in its slot, a cable's plug in a Port, a pad in its
## controller port, a cell in a CellSlot, a cover, an expansion unit), a pickable held by such a zone, or a pickable
## that is a node under it (a disc seated in a MediaTray, a part that comes off). Not the holder itself.
static func part_of(holder: Node3D, node: Node3D) -> bool:
	if not is_instance_valid(holder) or not is_instance_valid(node) or node == holder:
		return false
	var zone := node as XRToolsSnapZone
	if zone == null and node is XRToolsPickable and (node as XRToolsPickable).is_picked_up():
		var by: Variant = (node as XRToolsPickable).get_picked_up_by()
		if is_instance_valid(by):
			zone = by as XRToolsSnapZone
	if zone != null:
		var seated := InteractionResolver.held_pickable(zone)
		return seated != null and seated != holder and holder.is_ancestor_of(zone)
	return node is XRToolsPickable and holder.is_ancestor_of(node)


## A click on a part of the held object: the holder goes to the off hand and the part comes out into the main hand,
## as two hands do it. With the off hand already full there is no hand for it, and nothing happens (said in the log).
func _take_part(part: Node3D) -> void:
	if is_off_holding():
		print("[Desktop] %s: both hands are full, nothing takes the part out (empty the off hand first)" % _held_object.name)
		return
	if not _stowable():
		return
	var holder := _held_object
	_tap_off_hand()
	if _held_object != null or off_held_object() != holder:
		return
	_grab_target(part)
	print("[Desktop] %s into the off hand, %s out of it into the main hand" % [holder.name,
		str(_held_object.name) if _held_object else "nothing"])


func _cancel_deferred_press() -> void:
	if is_instance_valid(_desktop_pointer) and _desktop_pointer.has_method("cancel_deferred_press"):
		_desktop_pointer.cancel_deferred_press()


## True when the crosshair's ray must pass the held object's own controls by: it is out on the ray further than
## NEAR_CONTROLS_DIST. Caught in the hand, or brought that close on the ray, the controls are aimed at on purpose
## (the pointer's assist_held), so turning it to show a cartridge or a switch and clicking works THAT.
func aims_past_held() -> bool:
	return on_ray() and _grab_dist > NEAR_CONTROLS_DIST


## What the desktop hand is holding, or null.
func held_object() -> XRToolsPickable:
	return _held_object if is_instance_valid(_held_object) else null


## Grab a freshly spawned pickable into the desktop hand (spawn-into-hand).
## `spawned_at` is where the thing was made (in front of the menu). It is what the
## distance is taken from, not the part's own place: a cable's plug stands up to
## 0.75 m from its root in its scene, which put it on the ray PAST the menu (a
## 3.5 mm lead spawned behind it).
func grab_spawned(pickable: XRToolsPickable, spawned_at: Vector3 = Vector3.INF) -> void:
	if _held_object or not is_instance_valid(pickable):
		return
	# Start it where it will be held, on the pointer's ray at the spawn's distance: it came in by the menu, and the
	# grab drew it gliding from there to the pointer (the owner, 2026-11-13: "it should just spawn right on the pointer").
	var fwd := -global_transform.basis.z.normalized()
	var from := spawned_at if spawned_at.is_finite() else pickable.global_position
	var at := global_position + fwd * clampf(global_position.distance_to(from), MIN_DIST, MAX_DIST)
	pickable.global_position = at
	if pickable.is_inside_tree():
		PhysicsServer3D.body_set_state(pickable.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, pickable.global_transform)
	pickable.reset_physics_interpolation()
	_grab_target(pickable)


## Cast ray and grab the first XRToolsPickable hit. `inspect` (Shift held): an FPS-snap
## object is held to look at, not to aim.
func _try_grab(inspect := false) -> void:
	if _held_object:
		_drop()
		return

	var interaction := _resolve_interaction_target(true)
	if not interaction.can_grab or not is_instance_valid(interaction.action_node):
		# Nothing to pick up there. A cable has no body for the ray to find: it is
		# asked last, by distance to the ray -- and only in FRONT of what the pointer
		# met, which this same press works (a door, a button): one click, one thing.
		var in_front := interaction.distance if interaction.is_valid() else INF
		if CordGrab.instance != null \
				and CordGrab.instance.desk_click(global_position, -global_transform.basis.z, in_front):
			get_viewport().set_input_as_handled()
		return
	# The resolver now runs down the POINTER's ray, which reaches twice as far as
	# the pickup ray it replaced. Out of arm's reach is out of reach.
	if interaction.distance > MAX_DIST:
		return

	# Something that answers to a click takes the press instead of the grab, and
	# only gives it up if the pointer then travels.
	var clickable := _click_action_node(interaction.action_node)
	if clickable != null:
		_pending_click = clickable
		_pending_grab = interaction.action_node
		_pending_inspect = inspect
		_click_drag = 0.0
		return

	# An object that asks for a long grab (an arcade cabinet) is taken by HOLDING the
	# button on it: a ring fills around the crosshair and the grab lands when it is full.
	var hold_s := HoldToGrab.seconds_for(interaction.action_node)
	if hold_s > 0.0:
		_hold.begin(interaction.action_node, hold_s)
		return

	_grab_target(interaction.action_node, inspect)


## Advance a long grab while the button stays down on the same object.
func _tick_hold(delta: float) -> void:
	if not _hold.is_active():
		return
	var down := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not _held_object
	var aimed := false
	if down:
		var now := _resolve_interaction_target(true)
		aimed = is_instance_valid(now.action_node) and now.action_node == _hold.target
	var done := _hold.advance(delta, down, aimed)
	_show_hold_progress(_hold.progress() if _hold.is_active() else 0.0)
	if done and is_instance_valid(_hold.finished_target):
		_grab_target(_hold.finished_target)


func _show_hold_progress(p: float) -> void:
	get_tree().call_group("desktop_reticle", "set_hold_progress", p)


## The object under the pointer that wants the click for itself, or null. A snap
## zone is asked about what it is HOLDING: the resolver hands back the socket, but
## it is the cart in the tray that knows a click means "push me home".
##
## The object is asked whether the click is claimable RIGHT NOW, not whether it owns
## the method at all — a cartridge carries one wherever it is, and a class-level
## test made every loose cart in the room wait for a drag before it could be picked
## up, with a plain click doing nothing.
func _click_action_node(target: Node3D) -> Node3D:
	var zone := target as XRToolsSnapZone
	var obj: Node3D = InteractionResolver.held_pickable(zone) if zone != null else target
	if obj != null and obj.has_method("desktop_click_available") \
			and obj.desktop_click_available() and obj.has_method("desktop_click_action"):
		return obj
	return null


## Park the companion slot and reconcile who is standing in it.
##
## The pivot is moved FIRST so a companion picked up on this frame lands in the
## corner immediately rather than snapping there next frame from wherever the
## cord had swung it.
func _sync_companion() -> void:
	_companion_pivot.global_transform = global_transform * _fps_local(FPS_SNAP_COMPANION_LOCAL)

	var want := _companion_wanted()
	if want == _companion_object:
		return
	_release_companion()
	if not is_instance_valid(want) or not want.can_pick_up(_companion_pivot):
		return
	want.pick_up(_companion_pivot)
	_companion_object = want

	# A companion was not grabbed, it arrived, so its hint panel is answering a
	# question nobody asked — and answering it wrongly: the rotate rows
	# HeldObjectPhysics adds to every desktop grab are dead in an FPS slot, and
	# there is no gesture that puts this one down by itself. Both grab handlers
	# have already run and built the panel by the time pick_up returns, so this
	# takes it back down rather than preventing it. Looked up rather than
	# for_node()'d: a companion with no hint should not be given one.
	var hint := want.get_node_or_null("HeldHint") as HeldHint
	if hint != null:
		hint.hide_now()


## What the held object says should ride the companion slot, if anything.
func _companion_wanted() -> XRToolsPickable:
	if _held_object == null or not _held_object.has_method("desktop_companion"):
		return null
	return _held_object.call("desktop_companion") as XRToolsPickable


func _release_companion() -> void:
	if _companion_object == null:
		return
	var obj := _companion_object
	_companion_object = null
	if is_instance_valid(obj) and obj.is_picked_up() \
			and obj.get_picked_up_by() == _companion_pivot:
		obj.let_go(_companion_pivot, Vector3.ZERO, Vector3.ZERO)
		obj.sleeping = false


## Called by DesktopCompanionHand.drop_object() when the companion is released
## from the far end — a snap zone taking it, or its own script calling drop().
func _on_companion_drop_object() -> void:
	_release_companion()


## Take the held object into the hand. It keeps its place until the blend has carried it to
## the hand pose, so it settles rather than jumps. A handheld takes the orientation it asks for
## (screen toward you, top edge up); anything else keeps the one it has.
func _catch() -> void:
	if _held_object == null:
		return
	_hand_hold = true
	_hold_blend = 0.0
	_catch_from = _hand_pivot.global_transform
	_middle_held = false
	var gaze := global_basis.get_euler(EULER_ORDER_YXZ)
	_hand_pitch = gaze.x
	_hand_yaw = gaze.y
	_hand_focus_local = Vector3.ZERO
	_hand_focus_width = 0.0
	_hand_focus_height = 0.0
	_hand_focus_radius = 0.0
	_hand_face_stamp = -1
	_hand_fit_gain = 1.0
	_hand_fit_pass = FIT_PASSES
	_hand_fit_wait = 0
	# Held by its screen(s), found the way F11 finds them: a handheld, a DS's two, a VMU's LCD,
	# a mod's -- anything with a picture surface, with nothing to implement for the hand.
	var facing := screen_hold(_held_object, screens_of(_held_object))
	if facing.is_empty() and _held_object.has_method("desktop_hold_face"):
		# No screen, but a face to read: a book or a comic, shown whole and as near as the view allows.
		facing = _held_object.call("desktop_hold_face")
		if not facing.is_empty() and _held_object.has_method("desktop_hold_stamp"):
			_hand_face_stamp = int(_held_object.call("desktop_hold_stamp"))
			_hand_fit_pass = 0
	if not facing.is_empty():
		_hand_focus_local = facing["center"]
		_hand_focus_width = float(facing["width"])
		_hand_focus_height = float(facing.get("height", 0.0))
		var seen_all := visual_bounds(_held_object)
		for i in 8:
			_hand_focus_radius = maxf(_hand_focus_radius,
				(seen_all.get_endpoint(i) - _hand_focus_local).length())
	if _hand_focus_width <= 0.0:
		# Nothing with a screen (a cable's plug, a pad, a cartridge): held by the middle of what can
		# be SEEN of it, a little below the centre of the view, so that a plug at the end of a cord is
		# not carried by a corner and turns about itself.
		var seen := visual_bounds(_held_object)
		if seen.size != Vector3.ZERO:
			_hand_focus_local = seen.get_center()
			_hand_focus_radius = seen.size.length() * 0.5
	if not facing.is_empty():
		var at := _hand_point()
		_hand_cam_basis = screen_hold_basis(at, facing["normal"], facing["up"])
		# A handheld held turned for upright games (its Hold, SPAWN > Systems).
		var device := TvFullscreen.device_from_node(_held_object)
		if device is RetroSystem:
			var turn := (device as RetroSystem).hold_turn()
			if turn != 0.0:
				_hand_cam_basis = Basis((-at).normalized(), turn) * _hand_cam_basis
	else:
		_hand_cam_basis = _hand_frame().inverse() * _hand_pivot.global_basis
	_hand_default_basis = _hand_cam_basis
	HeldHint.note_on(_held_object, &"hand_hold_desktop")


## A caught book opened (or shut, or resized) in the hand: its face is a different size and in a different
## place, so the hold is fitted again, eased from where it stands so nothing jumps.
func _refit_face() -> void:
	if _hand_face_stamp == -1 or not is_instance_valid(_held_object) \
			or not _held_object.has_method("desktop_hold_stamp"):
		return
	var stamp := int(_held_object.call("desktop_hold_stamp"))
	if stamp == _hand_face_stamp:
		return
	var facing: Dictionary = _held_object.call("desktop_hold_face")
	_hand_face_stamp = stamp
	_hand_fit_pass = 0
	_hand_fit_wait = 0
	if facing.is_empty():
		return
	var piv := _hand_pivot.global_transform
	var held_point := piv * _hand_focus_local
	_hand_focus_local = facing["center"]
	_hand_focus_width = float(facing["width"])
	_hand_focus_height = float(facing.get("height", 0.0))
	_hand_focus_radius = 0.5 * Vector2(_hand_focus_width, _hand_focus_height).length()
	_catch_from = Transform3D(piv.basis, held_point - piv.basis * _hand_focus_local)
	_hold_blend = 0.0
	print("[Desktop] %s changed shape in the hand: refitted to %.2f x %.2f m" % [
		_held_object.name, _hand_focus_width, _hand_focus_height])


## A fitted face, once settled and not turned by the player, is checked against the real camera: how much of
## the view its four corners cover, and the distance is scaled to bring that to HAND_FIT_FRACTION. Logged, so a
## book that is not filling the view can be read from the log.
func _measure_fit() -> void:
	if _hand_fit_pass >= FIT_PASSES:
		_watch_fit()
		return
	if _hold_blend < 1.0 or not is_instance_valid(_held_object):
		return
	if not _hand_cam_basis.is_equal_approx(_hand_default_basis) or left_drag or _left_turning:
		return
	_hand_fit_wait += 1
	if _hand_fit_wait < FIT_SETTLE_TICKS:
		return
	_hand_fit_wait = 0
	var cam := get_viewport().get_camera_3d()
	var seen_xy := _face_fill(cam)
	if seen_xy.x < 0.0:
		_hand_fit_pass = FIT_PASSES
		return
	var seen := maxf(seen_xy.x, seen_xy.y)
	if seen < 0.01:
		_hand_fit_pass = FIT_PASSES
		return
	_hand_fit_pass += 1
	var off := seen / HAND_FIT_FRACTION
	var drawn := visual_bounds(_held_object).size
	print(("[Desktop] %s fit %d: fills %.0f%% x %.0f%% of the view (wanted %.0f%%), distance %.2f m, fov %.0f, gain %.2f; "
		+ "face %.2f x %.2f m, drawn %.2f x %.2f m, node scale %s") % [
		_held_object.name, _hand_fit_pass, seen_xy.x * 100.0, seen_xy.y * 100.0, HAND_FIT_FRACTION * 100.0,
		-_hand_point().z, view_fov(cam), _hand_fit_gain, _hand_focus_width, _hand_focus_height, drawn.x, drawn.y,
		str(_held_object.global_transform.basis.get_scale())])
	_hand_fit_logged = seen
	if absf(off - 1.0) <= FIT_TOLERANCE:
		_hand_fit_pass = FIT_PASSES
		return
	_hand_fit_gain = clampf(_hand_fit_gain * off, 0.2, 5.0)
	var piv := _hand_pivot.global_transform
	_catch_from = Transform3D(piv.basis, piv.origin)
	_hold_blend = 0.0


## The share of the view a fitted face covers, as (x, y) of the width and the height: its four corners through the
## camera. (-1, -1) when it cannot be told (no camera, a corner behind it).
func _face_fill(cam: Camera3D) -> Vector2:
	if cam == null or not is_instance_valid(_held_object):
		return Vector2(-1.0, -1.0)
	var half := Vector3(_hand_focus_width, _hand_focus_height, 0.0) * 0.5
	var to_cam := Transform3D(cam.global_basis.orthonormalized(), cam.global_position).affine_inverse()
	var tan_v := tan(deg_to_rad(clampf(view_fov(cam), 5.0, 170.0)) * 0.5)
	var view := get_viewport().get_visible_rect().size
	var tan_h := tan_v * view.x / maxf(view.y, 1.0)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var at: Vector3 = to_cam * (_held_object.global_transform * (_hand_focus_local + Vector3(sx * half.x, sy * half.y, 0.0)))
			if at.z >= -0.01:
				return Vector2(-1.0, -1.0)
			var ndc := Vector2(at.x / (-at.z * tan_h), at.y / (-at.z * tan_v))
			lo = Vector2(minf(lo.x, ndc.x), minf(lo.y, ndc.y))
			hi = Vector2(maxf(hi.x, ndc.x), maxf(hi.y, ndc.y))
	# ndc spans 2 across the view
	return Vector2((hi.x - lo.x) * 0.5, (hi.y - lo.y) * 0.5)


## Once fitted, the share is looked at twice a second and a change of more than 4 points is logged with where the
## book is: a book that is fitted and then SHRINKS (reported 2026-12-12) is read from these lines.
func _watch_fit() -> void:
	if _hand_face_stamp == -1 or _hold_blend < 1.0 or not is_instance_valid(_held_object):
		return
	_hand_fit_wait += 1
	if _hand_fit_wait < 30:
		return
	_hand_fit_wait = 0
	var cam := get_viewport().get_camera_3d()
	var fill := _face_fill(cam)
	if fill.x < 0.0:
		return
	var seen := maxf(fill.x, fill.y)
	if absf(seen - _hand_fit_logged) < 0.04:
		return
	_hand_fit_logged = seen
	var to_obj := _held_object.global_transform * _hand_focus_local - global_position
	print("[Desktop] %s fit drift: now fills %.0f%% x %.0f%%, %.2f m from the eye (the hold says %.2f), fov %.0f, gain %.2f, blend %.2f, hand_hold %s" % [
		_held_object.name, fill.x * 100.0, fill.y * 100.0, to_obj.length(), -_hand_point().z, view_fov(cam),
		_hand_fit_gain, _hold_blend, str(_hand_hold)])


## Put a caught object back as it was caught: orientation as first held, hand turned to where you
## look now. Eased from where it is, like the catch itself.
func _reset_hand_pose() -> void:
	_catch_from = _hand_pivot.global_transform
	_hold_blend = 0.0
	var gaze := global_basis.get_euler(EULER_ORDER_YXZ)
	_hand_pitch = gaze.x
	_hand_yaw = gaze.y
	_hand_cam_basis = _hand_default_basis


## Send a caught object back out onto the ray at the pull-in limit, where it was caught: one
## notch out leaves the hand and one notch in catches it again. It used to resume 45 cm out, four
## notches further than the player expected (2026-10-22).
func _release_to_ray() -> void:
	_hand_hold = false
	_grab_dist = MIN_DIST


## The screens `obj` has, as TvFullscreen finds them for F11, lit or not. One query for every
## device with a picture; the hand used to ask RetroSystem for methods of its own, so only a
## console's screen counted and a VMU's LCD did not.
static func screens_of(obj: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var device := TvFullscreen.device_from_node(obj)
	if device == null:
		return out
	# A machine you carry by its screen is a handheld. An arcade cabinet has a monitor for F11 too, and caught by
	# the hand it keeps the orientation it has rather than turning its glass to the face.
	if device is RetroSystem:
		var model := (device as RetroSystem).get_model()
		if model == null or not model.is_handheld():
			return out
	for panel: Dictionary in TvFullscreen.panels_for(device, true):
		var mesh := panel.get("mesh") as MeshInstance3D
		if is_instance_valid(mesh) and mesh.mesh != null and not out.has(mesh):
			out.append(mesh)
	return out


## How `root` is held by `screens`, in root's own space: {center, width, normal, up}, or {} for
## no screen. center: the middle of them all (a DS by both). width: the widest one across its
## own face. normal / up: the face and top edge of the one lying flattest on the body (+Y up),
## so a clamshell is held by its base with its lid leaning back. Read off each screen's own
## transform and mesh, never assumed: a handheld's faces the body's +Y, a VMU's +Z. Pure.
static func screen_hold(root: Node3D, screens: Array[MeshInstance3D]) -> Dictionary:
	if screens.is_empty():
		return {}
	var to_root := root.global_transform.affine_inverse()
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	var width := 0.0
	var best := -INF
	var normal := Vector3.UP
	var up := Vector3.FORWARD
	for screen: MeshInstance3D in screens:
		var xf := to_root * screen.global_transform
		var axes := _screen_axes(screen.mesh)
		var n := (xf.basis * axes[0]).normalized()
		var u := (xf.basis * axes[1]).normalized()
		var right := u.cross(n).normalized()
		var box := screen.mesh.get_aabb()
		var a := INF
		var b := -INF
		for i in 8:
			var p := xf * box.get_endpoint(i)
			lo = Vector3(minf(lo.x, p.x), minf(lo.y, p.y), minf(lo.z, p.z))
			hi = Vector3(maxf(hi.x, p.x), maxf(hi.y, p.y), maxf(hi.z, p.z))
			a = minf(a, p.dot(right))
			b = maxf(b, p.dot(right))
		width = maxf(width, b - a)
		if n.dot(Vector3.UP) > best:
			best = n.dot(Vector3.UP)
			normal = n
			up = u
	return {"center": (lo + hi) * 0.5, "width": width, "normal": normal, "up": up}


## A screen mesh's face and top edge in its own space. A QuadMesh or PlaneMesh says by its
## `orientation` (a QuadMesh faces +Z with its top at +Y; a PlaneMesh faces +Y, top at -Z);
## any other mesh is taken as a QuadMesh would be.
static func _screen_axes(mesh: Mesh) -> Array[Vector3]:
	if mesh is PlaneMesh:
		match (mesh as PlaneMesh).orientation:
			PlaneMesh.FACE_X:
				return [Vector3.RIGHT, Vector3.UP]
			PlaneMesh.FACE_Y:
				return [Vector3.UP, Vector3.FORWARD]
	return [Vector3.BACK, Vector3.UP]


## The orientation, as a basis in the hand's frame, that turns a screen facing `normal` with its
## top toward `up` (both in the thing's own space) toward the eye, top as near straight up as
## that allows, for a thing whose middle is at `at` in the hand's frame. Pure.
static func screen_hold_basis(at: Vector3, normal: Vector3, up: Vector3) -> Basis:
	var eye := (-at).normalized()
	var upright := Vector3.UP - eye * Vector3.UP.dot(eye)
	if upright.length_squared() < 0.0001:
		upright = Vector3.BACK
	upright = upright.normalized()
	var n := normal.normalized()
	var u := (up - n * up.dot(n)).normalized()
	var own := Basis(u.cross(n), u, n)
	var want := Basis(upright.cross(eye), upright, eye)
	return want * own.inverse()


## screen_hold_basis for a screen on the +Y face with its top edge at -Z: how every handheld
## shell is built. Kept because the facing tests hold the general case to these numbers.
static func screen_facing_basis(at: Vector3) -> Basis:
	return screen_hold_basis(at, Vector3.UP, Vector3.FORWARD)


## The box around everything of `root` that can be seen, in root's own space: its visible
## meshes, corners and all, so a turned or scaled part counts as it is. Zero size when there is
## nothing to see. Pure, so a test can hand it a tree.
static func visual_bounds(root: Node3D) -> AABB:
	var to_root := root.global_transform.affine_inverse()
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	var found := false
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null or not mesh.is_visible_in_tree() or node.get_parent() is HeldHint:
			continue
		var box := mesh.get_aabb()
		var mesh_to_root := to_root * mesh.global_transform
		for i in 8:
			var p := mesh_to_root * box.get_endpoint(i)
			lo = Vector3(minf(lo.x, p.x), minf(lo.y, p.y), minf(lo.z, p.z))
			hi = Vector3(maxf(hi.x, p.x), maxf(hi.y, p.y), maxf(hi.z, p.z))
			found = true
	return AABB(lo, hi - lo) if found else AABB()


## One axis of the hand trailing the gaze: `current` stays put while `target` is within `dead` of
## it, and otherwise moves `weight` (0..1) of the way to the edge of that zone nearest the
## target -- so it never snaps, and never ends further behind than the zone allows.
static func follow_toward(current: float, target: float, dead: float, weight: float) -> float:
	var d := angle_difference(current, target)
	if absf(d) <= dead:
		return current
	return current + (d - signf(d) * dead) * clampf(weight, 0.0, 1.0)


## The frame the hand holds things in: yaw and pitch, no roll.
func _hand_frame() -> Basis:
	return Basis.from_euler(Vector3(_hand_pitch, _hand_yaw, 0.0), EULER_ORDER_YXZ)


## Let the hand come round after the gaze, but only once the gaze has left the small dead zone
## around it: the nearer edge of the zone is where the hand ends up, so it never snaps.
func _follow_gaze(delta: float) -> void:
	var gaze := global_basis.get_euler(EULER_ORDER_YXZ)
	var weight := 1.0 - exp(-HAND_FOLLOW_RATE * delta)
	_hand_yaw = follow_toward(_hand_yaw, gaze.y, deg_to_rad(HAND_DEADZONE_YAW), weight)
	_hand_pitch = follow_toward(_hand_pitch, gaze.x, deg_to_rad(HAND_DEADZONE_PITCH), weight)


## How far ahead something with no screen and `size` across stands so that it fills
## HAND_OBJECT_FRACTION of the view's width: no nearer than HAND_FOCUS_MIN, no further than
## HAND_LOCAL's 40 cm, where everything used to sit.
static func object_distance(size: float, vfov_degrees: float, aspect: float) -> float:
	var view := 2.0 * tan(deg_to_rad(clampf(vfov_degrees, 5.0, 170.0)) * 0.5) * maxf(aspect, 0.1)
	return clampf(size / (HAND_OBJECT_FRACTION * view), HAND_FOCUS_MIN, -HAND_LOCAL.z)


## How far ahead a screen of this width must stand to fill HAND_SCREEN_FRACTION of the view's width, for a
## camera of this vertical field of view and aspect, kept between the near and far limits.
static func focus_distance(width: float, vfov_degrees: float, aspect: float) -> float:
	var view := 2.0 * tan(deg_to_rad(clampf(vfov_degrees, 5.0, 170.0)) * 0.5) * maxf(aspect, 0.1)
	return clampf(width / (HAND_SCREEN_FRACTION * view), HAND_FOCUS_MIN, HAND_FOCUS_MAX)


## The vertical field of view the PICTURE is drawn with, which is what every distance here is worked out from.
## The desktop camera is an XRCamera3D, and what it draws is the Field of View setting: its `fov` property is that
## brought in by the Zoom option, and a book fitted by it (Zoom 2.15 -> 39 degrees) came out 2.15 times too far and
## 40% of the view tall, where the picture is exactly 75 degrees (measured off a screenshot, 2026-12-13: a 25 cm
## comic at 41 cm filled 40% of the height, tan 37.5 = 0.767). Any other camera is taken at its word.
static func view_fov(cam: Camera3D) -> float:
	if cam == null:
		return 75.0
	if cam is XRCamera3D:
		return AppPrefs.desktop_fov
	return cam.fov


## How far ahead a face `width` x `height` must stand to fit a camera of this vertical field of view and aspect
## with HAND_FIT_FRACTION of each side: the nearer of the two limits is whichever fills its side first. Kept
## between HAND_FOCUS_MIN and HAND_FIT_MAX.
static func fit_distance(width: float, height: float, vfov_degrees: float, aspect: float) -> float:
	var view_h := 2.0 * tan(deg_to_rad(clampf(vfov_degrees, 5.0, 170.0)) * 0.5)
	var view_w := view_h * maxf(aspect, 0.1)
	var d := maxf(width / (HAND_FIT_FRACTION * view_w), height / (HAND_FIT_FRACTION * view_h))
	return clampf(d, HAND_FOCUS_MIN, HAND_FIT_MAX)


## Where the held point sits, in the hand's frame: straight ahead at the crosshair for a handheld
## held by its screen, the usual spot below it for anything else.
func _hand_point() -> Vector3:
	var point := _point_for(_hand_focus_width, _hand_focus_radius, _hand_focus_height)
	if _hand_focus_height > 0.0 and _hand_focus_width > 0.0:
		point.z = clampf(point.z * _hand_fit_gain, -HAND_FIT_MAX, -HAND_FOCUS_MIN)
	return point


## _hand_point() for any held thing, by its screen width (0 = none) and its reach.
func _point_for(focus_width: float, focus_radius: float, focus_height := 0.0) -> Vector3:
	var size := get_viewport().get_visible_rect().size
	var aspect := size.x / maxf(size.y, 1.0)
	var cam := get_viewport().get_camera_3d()
	var fov := view_fov(cam)
	if focus_width <= 0.0:
		# A little below the line of sight: further for something big, nearer for something
		# small, so either way it is in the view at a size you can see.
		if focus_radius > HAND_ROOM_REACH:
			return HAND_LOCAL * (focus_radius / HAND_ROOM_REACH)
		return HAND_LOCAL * (object_distance(focus_radius * 2.0, fov, aspect) / -HAND_LOCAL.z)
	if focus_height > 0.0:
		return Vector3(0.0, 0.0, -fit_distance(focus_width, focus_height, fov, aspect))
	return Vector3(0.0, 0.0, -focus_distance(focus_width, fov, aspect))


## Where the pivot is while the object is in the hand, `t` of the way from where it was caught.
## What is carried to the hand is the held POINT (the screen's middle, or the origin), so that
## turning the thing in the hand turns it about that point.
func _hand_pose(t: float) -> Transform3D:
	var k := ease_in_out(t)
	var frame := _hand_frame()
	var target_basis := frame * _hand_cam_basis
	var basis_now := _catch_from.basis.slerp(target_basis, k).orthonormalized()
	var from_point := _catch_from.origin + _catch_from.basis * _hand_focus_local
	var to_point := global_position + frame * _hand_point()
	var point_now := from_point.lerp(to_point, k)
	return Transform3D(basis_now, point_now - basis_now * _hand_focus_local)


## The left press's state ends with its release, but the release reaches _unhandled_input only if
## nothing took it first: a menu opened mid-press, a 2D panel under the crosshair. Left set, every
## later plain mouse motion would turn the held object instead of the player, and MovementDesktopTurn
## would ignore the mouse for good. So it is also ended whenever the button is simply not down.
func _clear_stale_left() -> void:
	if _rmb_down and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_rmb_down = false
		_peeking = false
	if (_off_turning or _off_left) and not (_rmb_down and is_off_holding() and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		_off_turning = false
		_off_left = false
	if _ctl_armed and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_ctl_armed = false
		_part_armed = null
	if not (left_drag or _drop_armed or _left_turning or _action_armed):
		return
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return
	left_drag = false
	_drop_armed = false
	_left_turning = false
	if _action_armed:  # its release never came: the action still ends, or the object stays "pressed"
		_action_armed = false
		if is_instance_valid(_held_object):
			_held_object.action_release()


## A gentle start and stop for the blend.
static func ease_in_out(t: float) -> float:
	var x := clampf(t, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


## True when the crosshair is on one of the held thing's controls, or any control: a switch,
## a slider, a button the pointer would work. The same question the pointer asks every frame,
## asked fresh, so a press is judged against exactly what is lit.
func _crosshair_on_control() -> bool:
	var t := _resolve_interaction_target(true)
	return t != null and t.is_valid() and t.can_activate \
		and is_instance_valid(t.pointer_event_target)


## The click went to a control under the crosshair, so what the hand holds stays
## in it: said in the log, because from the chair it looks like a socket refusing
## a plug. Shift+click is the control's too; looking off it drops.
func _log_click_kept() -> void:
	var t := _resolve_interaction_target(true)
	var control := "?"
	if t != null and is_instance_valid(t.pointer_event_target):
		control = str(t.pointer_event_target.name)
		var owner_node := t.pointer_event_target.get_parent()
		if owner_node != null:
			control = "%s/%s" % [owner_node.name, control]
	print("[Desktop] the click went to %s under the crosshair, so %s stays in the hand (look off the control to drop it)" % [
		control, str(_held_object.name) if _held_object else "?"])


## Drop the currently held object.
func _drop() -> void:
	# Query before clearing the hold. Socket previews take priority in solve().
	var floor_target := floor_preview_target()
	var placement: Dictionary = {}
	if floor_target != null:
		placement = _floor_preview.release_solution(floor_target, floor_preview_modifier()) if is_instance_valid(_floor_preview) \
			else RayFloorPreview.solve(floor_target, floor_preview_modifier())
	if is_instance_valid(_floor_preview):
		_floor_preview.clear()
	# What goes back to a seat of its own (a cabinet's guns, sticks and guitars: Holster) is told apart BEFORE the release, the companion's slot included.
	var letting_go: Array[Node3D] = []
	if _held_object != null:
		letting_go.append(_held_object)
	if is_instance_valid(_companion_object):
		letting_go.append(_companion_object)
	_release_companion()
	_end_inspect()
	if _held_object:
		# Only when the modifier was actually required — a plain-click drop taught
		# the player nothing.
		if _is_fps_snap() or _needs_shift_drop():
			HeldHint.note_on(_held_object, &"drop_desktop")
		var obj := _held_object
		_held_object = null
		if obj.is_picked_up() and obj.get_picked_up_by() == _hand_pivot:
			var throw_v := Vector3.ZERO
			var throw_w := Vector3.ZERO
			if not placement.is_empty():
				RayFloorPreview.place(obj, placement)
				obj.set_meta(RayFloorPreview.PLACING_META, true)
			else:
				throw_v = _throw_averager.linear_velocity()
				throw_w = _throw_averager.angular_velocity().limit_length(THROW_MAX_SPIN)
				if throw_v.length() < THROW_MIN_SPEED:
					throw_v = Vector3.ZERO
					throw_w = Vector3.ZERO
				else:
					throw_v = throw_v.limit_length(THROW_MAX_SPEED)
					print("[Desktop] %s thrown at %.2f m/s, %.1f rad/s" % [obj.name, throw_v.length(), throw_w.length()])
			_throw_averager.clear()
			obj.let_go(_hand_pivot, throw_v, throw_w)
			obj.remove_meta(RayFloorPreview.PLACING_META)
			obj.sleeping = false
	_middle_held = false
	_hand_hold = false
	_drop_armed = false
	_left_turning = false
	left_drag = false
	# Let go near its seat it goes back, further off it falls; each one by its own distance.
	for piece in letting_go:
		if is_instance_valid(piece) and not piece.is_queued_for_deletion():
			Holster.stow(piece)


## The right button: a TAP stows / swaps / takes back (the off hand), HOLDING it peeks. Only taken when it
## does something: the held thing is one the hand may stow, or the off hand has something. Otherwise the
## click goes on (a mouse or a drumstick in the hand read the right button themselves).
func _on_right_button(pressed: bool) -> void:
	if pressed:
		if CordGrab.instance != null and CordGrab.instance.desk_holding():
			return
		if _rmb_down or not _off_hand_applies():
			return
		_rmb_down = true
		_rmb_ms = Time.get_ticks_msec()
		_peeking = false
		right_drag = is_off_holding()
		get_viewport().set_input_as_handled()
	elif _rmb_down:
		var was_peek := _peeking
		_off_turning = false
		_off_left = false
		_rmb_down = false
		_peeking = false
		right_drag = false
		get_viewport().set_input_as_handled()
		if was_peek and _seat_on_release():
			return
		if was_peek:
			print("[Desktop] off hand: peek over, %s back at the side" % _off_name())
		else:
			_tap_off_hand()


## The peek ends with one of the two held things showing its seat on the other (a cartridge over the console's
## slot, a plug over its port: the snap zone's preview): it is let go there and snaps in, instead of the stowed
## object being pulled back to the side and the two coming apart. True when it seated something.
func _seat_on_release() -> bool:
	if is_instance_valid(_held_object) and RayFloorPreview.socket_engaged(_held_object):
		print("[Desktop] off hand: peek over with %s on its seat, let go into it" % _held_object.name)
		_drop()
		return true
	if is_off_holding() and RayFloorPreview.socket_engaged(_off.object):
		print("[Desktop] off hand: peek over with the stowed %s on its seat, let go into it" % _off.object.name)
		_off.object.propagate_call("desktop_off_hand", [false])
		_clear_off(true)
		return true
	return false


func _off_name() -> String:
	return str(_off.object.name) if is_off_holding() else "-"


func _off_hand_applies() -> bool:
	if _held_object != null:
		return _stowable()
	return is_off_holding()


## What the main hand holds may go to the off hand: not a thing aimed with the mouse (FPS-snap), nor one
## whose plain click is its own (desktop_shift_drop), nor one held to look at.
func _stowable() -> bool:
	return is_instance_valid(_held_object) and not _inspect and not _middle_held and not _left_turning \
		and _held_object.get("desktop_fps_snap") != true and not _needs_shift_drop()


func _other_pivot(p: Node3D) -> Node3D:
	return _pivots[1] if p == _pivots[0] else _pivots[0]


## A tap: main -> off, off -> main, whichever of the two exist.
func _tap_off_hand() -> void:
	var incoming: OffSlot = _off if is_off_holding() else null
	if incoming == null and _held_object == null:
		return
	if _held_object != null and not _stowable():
		return
	var old := _hand_pivot
	var outgoing: OffSlot = null
	if _held_object != null:
		if _action_armed:
			_action_armed = false
			_held_object.action_release()
		if not _hand_hold:
			_catch()  # works out how it is held (its focus, its orientation in the hand)
		outgoing = OffSlot.new()
		outgoing.object = _held_object
		outgoing.pivot = old
		outgoing.cam_basis = _hand_cam_basis
		outgoing.default_basis = _hand_default_basis
		outgoing.focus_local = _hand_focus_local
		outgoing.focus_width = _hand_focus_width
		outgoing.focus_height = _hand_focus_height
		outgoing.face_stamp = _hand_face_stamp
		outgoing.fit_gain = _hand_fit_gain
		outgoing.focus_radius = _hand_focus_radius
		outgoing.grab_dist = _grab_dist
		outgoing.catch_from = old.global_transform
		outgoing.yaw = _hand_yaw
		outgoing.pitch = _hand_pitch
	_off = null
	_peek_k = 0.0
	_throw_averager.clear()
	if is_instance_valid(_floor_preview):
		_floor_preview.clear()
	_middle_held = false
	_drop_armed = false
	_left_turning = false
	left_drag = false
	_hand_hold = false
	_held_object = null
	if incoming != null:
		_restore_main(incoming)
	else:
		_hand_pivot = _other_pivot(old)
	if outgoing != null:
		_off = outgoing
		_off.object.set_meta(OFF_HAND_META, true)
		_off.object.propagate_call("desktop_off_hand", [true])
		var hint := _off.object.get_node_or_null("HeldHint") as HeldHint
		if hint != null:
			hint.hide_now()
	print("[Desktop] off hand: %s in the off hand (%s side), %s in the main hand" % [
		_off_name() if outgoing != null else "nothing", "right" if _off_side() > 0.0 else "left",
		str(_held_object.name) if _held_object != null else "nothing"])


## Take what the off hand keeps into the main hand, caught: it glides there from where it is.
func _restore_main(slot: OffSlot) -> void:
	_held_object = slot.object
	_hand_pivot = slot.pivot
	_grab_dist = slot.grab_dist
	_hand_hold = true
	_hold_blend = 0.0
	_catch_from = slot.pivot.global_transform
	var gaze := global_basis.get_euler(EULER_ORDER_YXZ)
	_hand_pitch = gaze.x
	_hand_yaw = gaze.y
	_hand_cam_basis = slot.cam_basis
	_hand_default_basis = slot.default_basis
	_hand_focus_local = slot.focus_local
	_hand_focus_width = slot.focus_width
	_hand_focus_height = slot.focus_height
	_hand_face_stamp = slot.face_stamp
	_hand_fit_gain = slot.fit_gain
	_hand_fit_pass = 0 if slot.face_stamp != -1 else FIT_PASSES
	_hand_fit_wait = 0
	_hand_focus_radius = slot.focus_radius
	_inspect = false
	slot.object.remove_meta(OFF_HAND_META)
	slot.object.propagate_call("desktop_off_hand", [false])


## Forget the off hand's object: `let_go` also releases it (the room left, the player went to VR), else it
## was already released from outside. Never unmutes: a released object has reset its own input.
func _clear_off(let_go: bool) -> void:
	if _off == null:
		return
	var slot := _off
	_off = null
	_hide_off_badge()
	_peeking = false
	_peek_k = 0.0
	right_drag = false
	if not is_instance_valid(slot.object):
		return
	slot.object.remove_meta(OFF_HAND_META)
	if let_go and slot.object.is_picked_up() and slot.object.get_picked_up_by() == slot.pivot:
		slot.object.let_go(slot.pivot, Vector3.ZERO, Vector3.ZERO)
		slot.object.sleeping = false
		print("[Desktop] off hand: %s let go" % slot.object.name)


## The peek starts: the stowed object comes to the middle of the view, not moved by the mouse yet.
func _start_peek() -> void:
	if _peeking:
		return
	_peeking = true
	_peek_off = Vector2.ZERO
	_peek_dz = 0.0
	print("[Desktop] off hand: peek, %s into the view" % _off_name())


## The mouse, right button down: the STOWED object follows it across the view, as a cursor would (one pixel of
## travel is one pixel of its picture, at its depth), anywhere in the view. Moving at once is a peek at once.
func _move_peeked(motion: InputEventMouseMotion) -> void:
	_start_peek()
	var size := get_viewport().get_visible_rect().size
	var cam := get_viewport().get_camera_3d()
	var fov := view_fov(cam)
	var z := absf(_point_for(_off.focus_width, _off.focus_radius, _off.focus_height).z + _peek_dz)
	var half_h := z * tan(deg_to_rad(clampf(fov, 5.0, 170.0)) * 0.5)
	var per_px := 2.0 * half_h / maxf(size.y, 1.0)
	_peek_off += Vector2(motion.relative.x, -motion.relative.y) * per_px
	var half_w := half_h * size.x / maxf(size.y, 1.0)
	_peek_off = Vector2(clampf(_peek_off.x, -half_w, half_w), clampf(_peek_off.y, -half_h, half_h))


## The wheel while peeking: up sends the stowed object away, down brings it nearer (as on the ray).
func _peek_wheel(dir: float) -> void:
	var base := _point_for(_off.focus_width, _off.focus_radius, _off.focus_height).z
	var z := clampf(base + _peek_dz + dir * SCROLL_STEP, -1.5, -HAND_FOCUS_MIN)
	_peek_dz = z - base


## Left and right held: the stowed object is turned in its own frame, as the main hand's is turned when caught
## (_turn_held): yaw and pitch, roll with Shift.
func _turn_off(motion: InputEventMouseMotion) -> void:
	_start_peek()
	var d := motion.relative
	if motion.shift_pressed:
		_off.cam_basis = Basis(Vector3.FORWARD, -d.x * ROT_SENSITIVITY) * _off.cam_basis
	else:
		_off.cam_basis = Basis(Vector3.UP, d.x * ROT_SENSITIVITY) * _off.cam_basis
	_off.cam_basis = (Basis(Vector3.RIGHT, d.y * ROT_SENSITIVITY) * _off.cam_basis).orthonormalized()


## Keep the off hand's object where it belongs: at the side, or in the view while peeking.
func _tick_off(delta: float) -> void:
	if _off == null:
		# Emptied by any path (a tap taking it back into the main hand sets _off to null directly): no badge.
		_hide_off_badge()
		return
	if not is_instance_valid(_off.object) or _off.object.is_queued_for_deletion():
		_clear_off(false)
		return
	if get_viewport().use_xr:
		_clear_off(true)
		return
	if _rmb_down and not _peeking and Time.get_ticks_msec() - _rmb_ms >= int(PEEK_HOLD_S * 1000.0):
		_start_peek()
		print("[Desktop] off hand: peek, %s into the view" % _off.object.name)
	_peek_k = move_toward(_peek_k, 1.0 if _peeking else 0.0, delta * HAND_BLEND_RATE)
	_off.blend = minf(_off.blend + delta * HAND_BLEND_RATE, 1.0)
	var gaze := global_basis.get_euler(EULER_ORDER_YXZ)
	var weight := 1.0 - exp(-HAND_FOLLOW_RATE * delta)
	_off.yaw = follow_toward(_off.yaw, gaze.y, deg_to_rad(HAND_DEADZONE_YAW), weight)
	_off.pitch = follow_toward(_off.pitch, gaze.x, deg_to_rad(HAND_DEADZONE_PITCH), weight)
	_off.pivot.global_transform = _off_pose()
	_place_off_badge()


## The badge on the stowed object (OFF_BADGE_SVG): made on first use, mirrored for the hand it stands for,  centred
## just above the object's top edge as seen (OFF_BADGE_GAP), drawn over everything at a fixed size on screen.
func _place_off_badge() -> void:
	if not is_off_holding() or not is_inside_tree() or get_viewport().use_xr:
		_hide_off_badge()
		return
	if _off_badge == null:
		var img := Image.new()
		if img.load_svg_from_string(OFF_BADGE_SVG, 2.0) != OK:
			return
		img.generate_mipmaps()
		_off_badge = Sprite3D.new()
		_off_badge.name = "OffHandBadge"
		_off_badge.texture = ImageTexture.create_from_image(img)
		_off_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_off_badge.no_depth_test = true
		_off_badge.fixed_size = true
		_off_badge.pixel_size = OFF_BADGE_PIXEL
		_off_badge.render_priority = 3
		_off_badge.modulate = OFF_BADGE_COLOR
		_off_badge.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(_off_badge)
	# The drawing is a LEFT hand (thumb on the right, palm on); a left-handed player's off hand is the right.
	_off_badge.flip_h = AppPrefs.left_handed
	if _off_badge_of != _off.object:
		_off_badge_of = _off.object
		_off_badge_box = visual_bounds(_off.object)
	# Centred over the object as seen, just above its highest corner along the view's up.
	var xf := _off.object.global_transform
	var up := global_basis.y
	var center := xf * _off_badge_box.get_center()
	var top := 0.0
	if _off_badge_box.has_volume():
		for i in 8:
			top = maxf(top, (xf * _off_badge_box.get_endpoint(i) - center).dot(up))
	else:
		top = maxf(_off.focus_radius, 0.04)
	_off_badge.global_position = center + up * (top + OFF_BADGE_GAP)
	_off_badge.visible = true


func _hide_off_badge() -> void:
	if _off_badge != null:
		_off_badge.visible = false


## Where the off hand's pivot is: the object's held point at the side of the view, or at the middle
## of it as a caught object, by how far the peek has got. The side is picked to leave the object
## whole in the view: its outer edge at 85% of the way to the view's edge, whatever its size.
func _off_pose() -> Transform3D:
	var frame := Basis.from_euler(Vector3(_off.pitch, _off.yaw, 0.0), EULER_ORDER_YXZ)
	var target_basis := frame * _off.cam_basis
	var k := ease_in_out(_off.blend)
	var basis_now := _off.catch_from.basis.slerp(target_basis, k).orthonormalized()
	var center := _point_for(_off.focus_width, _off.focus_radius, _off.focus_height) + Vector3(_peek_off.x, _peek_off.y, _peek_dz)
	var lateral := _off_lateral(center.z, _off.focus_radius)
	var side_point := Vector3(_off_side() * lateral, center.y + OFF_HAND_Y, center.z)
	var to_point := global_position + frame * side_point.lerp(center, ease_in_out(_peek_k))
	var from_point := _off.catch_from.origin + _off.catch_from.basis * _off.focus_local
	var point_now := from_point.lerp(to_point, k)
	return Transform3D(basis_now, point_now - basis_now * _off.focus_local)


## How far to the side the off hand's object stands at depth `z`: OFF_HAND_X at least, and no more than
## puts its far edge past 85% of the way to the edge of the view.
func _off_lateral(z: float, radius: float) -> float:
	var size := get_viewport().get_visible_rect().size
	var cam := get_viewport().get_camera_3d()
	var fov := view_fov(cam)
	var half := absf(z) * tan(deg_to_rad(clampf(fov, 5.0, 170.0)) * 0.5) * size.x / maxf(size.y, 1.0)
	return maxf(OFF_HAND_X * 0.5, minf(OFF_HAND_X + radius, half * 0.85 - radius))


## Called by either hand pivot when its object has been released from the far end. Which hand it is
## depends on the roles at this moment.
func _on_hand_dropped(pivot: Node3D) -> void:
	if _off != null and pivot == _off.pivot:
		print("[Desktop] the off hand's %s was released from outside; the hand is empty" % _off.object.name)
		_clear_off(false)
		return
	_on_pivot_drop_object()


## Called by DesktopHandPivot.drop_object() when pickable.gd notifies the
## grabber of a drop (e.g. from a snap zone or external pickable.drop() call).
func _on_pivot_drop_object() -> void:
	if is_instance_valid(_floor_preview):
		_floor_preview.clear()
	_release_companion()
	_end_inspect()
	if _held_object and _held_object.is_picked_up() and _held_object.get_picked_up_by() == _hand_pivot:
		var obj := _held_object
		_held_object = null
		obj.let_go(_hand_pivot, Vector3.ZERO, Vector3.ZERO)
		obj.sleeping = false
		_middle_held = false
		_hand_hold = false
		_drop_armed = false
		_left_turning = false
		left_drag = false
		return
	_held_object = null
	_middle_held = false
	_hand_hold = false
	_drop_armed = false
	_left_turning = false
	left_drag = false


## Returns true when the held object wants FPS-snap positioning, and was not picked up to
## look at.
func _is_fps_snap() -> bool:
	return _held_object != null and not _inspect and _held_object.get("desktop_fps_snap")


## Shared floor-preview provider. Direct/caught holds never place on the floor.
func floor_preview_target() -> RigidBody3D:
	return _held_object if is_instance_valid(_held_object) and on_ray() and not get_viewport().use_xr else null


func floor_preview_modifier() -> bool:
	return Input.is_action_pressed(RayFloorPreview.ACTION)


## True while `obj` is held on desktop to look at (picked up with Shift), not to play: an
## FPS-snap device asks in its grab handler, and does not take the game's input.
static func inspecting(obj: Node) -> bool:
	return is_instance_valid(obj) and obj.get_meta(INSPECT_META, false) == true


## The inspect hold ends with the hold, whichever way it ends.
func _end_inspect() -> void:
	if is_instance_valid(_held_object) and _held_object.has_meta(INSPECT_META):
		_held_object.remove_meta(INSPECT_META)
	_inspect = false


## True when the held object claims plain left-click as its own input
## (RetroMouse) — dropping then needs Shift+click, like the light gun.
func _needs_shift_drop() -> bool:
	return _held_object != null and _held_object.get("desktop_shift_drop") == true


## True when Shift + left-click on what is held is its action() -- the call VR's trigger makes
## on any held pickable -- rather than its drop. Every held object but an FPS-snap or
## desktop_shift_drop one, whose plain click is already its own and whose Shift+click is
## therefore the only way to drop it. By the PROPERTY, not _is_fps_snap(): that is false while
## an FPS-snap object is held to inspect (picked up with Shift), and the light gun, Wii Remote
## and TV remote then lost their Shift+click drop to an action() nothing listens to, under a
## hint (HeldHint) still saying Shift+click drops them.
func _has_desktop_action() -> bool:
	return _held_object != null and _held_object.has_method("action") \
		and _held_object.get("desktop_fps_snap") != true and not _needs_shift_drop()


func _update_reticle_highlight() -> void:
	_dim_held_outline()
	if get_viewport().use_xr or _held_object:
		# A part seated in what is held (a cartridge) is lit as anything grabbable is: it is what a click takes.
		var part := _held_part(false)
		var t := _resolve_interaction_target(false) if part != null else null
		_set_hovered_target(t.highlight_node if t != null and is_instance_valid(t.highlight_node) else part)
		return

	var interaction := _resolve_interaction_target(false)
	if not interaction.can_grab or not is_instance_valid(interaction.highlight_node):
		_set_hovered_target(null)
		return

	_set_hovered_target(interaction.highlight_node)


## While the crosshair is on one of the held object's controls, its own outline is switched off so
## that the control (which lights itself) is what reads as aimed at.
func _dim_held_outline() -> void:
	var want: PickableHighlight = null
	if _held_object != null and not get_viewport().use_xr:
		if _hand_hold and _hand_face_stamp != -1:
			# A book or comic read in the hand fills the view: its outline is a frame round the page.
			want = _held_highlight()
		else:
			var t := _resolve_interaction_target(false)
			if t != null and t.is_valid() and t.can_activate and is_instance_valid(t.pointer_event_target):
				want = _held_highlight()
			elif _held_part(false) != null:
				want = _held_highlight()
	if want == _dimmed:
		return
	if is_instance_valid(_dimmed):
		_dimmed.set_suppressed(false)
	_dimmed = want
	if _dimmed != null:
		_dimmed.set_suppressed(true)


## Looked up once for each object held (this is asked every physics frame the crosshair is on one
## of its controls), and again only if the one found has gone.
func _held_highlight() -> PickableHighlight:
	if _highlight_of != _held_object or not is_instance_valid(_highlight):
		_highlight_of = _held_object
		var found := _held_object.find_children("*", "PickableHighlight", true, false)
		_highlight = found[0] as PickableHighlight if not found.is_empty() else null
	return _highlight


func _set_hovered_target(target: Node3D) -> void:
	if target == _hovered_target:
		return

	if _hovered_target and _hovered_target.has_method("request_highlight"):
		_hovered_target.request_highlight(self, false)

	_hovered_target = target

	if _hovered_target and _hovered_target.has_method("request_highlight"):
		_hovered_target.request_highlight(self, true)


func _grab_target(target: Node3D, inspect := false) -> void:
	var pickable: XRToolsPickable = null
	var snap_zone := target as XRToolsSnapZone
	if snap_zone:
		pickable = InteractionResolver.held_pickable(snap_zone)
	else:
		pickable = target as XRToolsPickable

	if not pickable:
		return
	if is_off_holding() and pickable == _off.object:
		return  # in the other hand: taken back with a right click, never grabbed twice
	# Asked BEFORE the zone lets go, and only about the rules that do not depend on
	# the zone holding it — can_pick_up() answers "already held" while it does. A
	# refusal taken after the drop leaves the object released by the socket and
	# picked up by nobody, which is how a clamped cart falls out of a console.
	if not pickable.enabled \
			or (pickable.has_method("is_clamped") and pickable.is_clamped()):
		return
	if snap_zone:
		snap_zone.drop_object()
	if not pickable.can_pick_up(_hand_pivot):
		return

	# Position the pivot at the object's origin so the grab offset is ~zero,
	# giving clean behaviour for both ray-hold and FPS-snap modes.
	_grab_dist = clampf(
		global_position.distance_to(pickable.global_position),
		MIN_DIST, MAX_DIST)
	_hand_pivot.global_transform = pickable.global_transform

	_set_hovered_target(null)
	_hand_hold = false
	_drop_armed = false
	_left_turning = false
	left_drag = false
	# Before pick_up: the object's grab handler asks whether it is being inspected.
	_inspect = inspect and pickable.get("desktop_fps_snap") == true
	if _inspect:
		pickable.set_meta(INSPECT_META, true)
	pickable.pick_up(_hand_pivot)
	_held_object = pickable


## What the crosshair is on right now, freshly cast.
func aimed_target() -> InteractionTarget:
	return _resolve_interaction_target(true)


func _resolve_interaction_target(refresh: bool) -> InteractionTarget:
	if not is_instance_valid(_desktop_pointer):
		return InteractionTargetType.none()

	if refresh:
		return _desktop_pointer.resolve_interaction_target()
	return _desktop_pointer.get_resolved_target()
