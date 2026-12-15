## RetroMouse — pickable mouse that plugs into a RetroSystem controller port
## (same cable/plug as a controller). While held ON a surface and plugged in,
## lateral motion is reported as libretro RETRO_DEVICE_MOUSE relative deltas
## (Mario Paint, ScummVM, DOS…). Trigger = left button, A = right, B = middle.
##
## Surface stickiness: when the mouse comes near a surface it GLUES to the
## surface plane — the visible mouse is the hand's position projected onto the
## plane, so micro lifts and wobbles neither show nor move the cursor. Only
## when the hand pulls farther than the break threshold does the visual snap back to
## the hand's true position (and motion reporting stops until it re-lands).
class_name RetroMouse
extends XRToolsPickable


const CONTROLLER_CABLE_SCENE := preload("res://Scenes/Objects/cables/controller_cable.tscn")
const OPTIONS_PANEL_SCENE := preload("res://Scenes/UI/mouse_options_panel.tscn")
const RETRO_DEVICE_MOUSE := 2

# libretro RETRO_DEVICE_ID_MOUSE_* button bits (C++ tests buttons & (1 << id)).
const MOUSE_BTN_LEFT := 1 << 2
const MOUSE_BTN_RIGHT := 1 << 3
const MOUSE_BTN_MIDDLE := 1 << 6

## Cursor units reported per metre of surface travel.
@export var sensitivity: float = 2400.0

## Mesh resource for this mouse's cable connector. The default is the PC99 green
## PS/2 plug — the mouse half of the colour code, and the only thing that tells
## this lead from the keyboard's once both are plugged in. A console mouse points
## it at its own connector instead. Authored in ControllerPlug's frame (origin at
## the seated position, connector on +Z, cable trailing -Z), which is what lets
## set_plug_mesh derive cable_anchor from it. RetroXR-models generic/ps2-plug's
## green edition (imported-assets/connectors/README.md), with its own CordExit.
const PLUG_MESH := "res://imported-assets/connectors/ps2_plug/ps2_plug_green.glb"
@export var plug_mesh_path: String = PLUG_MESH

## The systemid this mouse physically belongs to, e.g. "snes". A port only
## accepts a plug whose systemid matches — the same filter RetroController uses.
##
## Empty means UNIVERSAL and fits anything, which is what the generic mouse wants:
## it stands in for hardware we have no model of on every system that reads a
## RETRO_DEVICE_MOUSE, from ScummVM to DOS.
@export var systemid: String = ""

## Bounds for stick_distance (metres), shared with MouseOptions2D's slider.
const STICK_MIN := 0.01
const STICK_MAX := 0.10
## How much farther than stick_distance the hand must pull before the stick
## breaks. Held as a RATIO rather than a second setting so a player who raises
## the engage distance does not get a mouse that lands and lets go at once.
const STICK_BREAK_RATIO := 2.0
## Slack on the raycast beyond stick_distance — the ray has to reach past the
## engage threshold or the distance test never gets a hit to measure.
const STICK_RAY_SLACK := 0.02
## How far above the origin the look for the surface starts (a mouse sunk a little into the desk still finds it).
const STICK_RAY_UP := 0.02

## Base-to-surface distance that engages the stick (metres). A player setting,
## because how high a hand hovers over a desk is a personal thing and the
## surfaces vary: set it low and the mouse only lands when pressed down, high
## and it grabs the table from a hover.
@export var stick_distance: float = 0.05:
	set(value):
		stick_distance = clampf(value, STICK_MIN, STICK_MAX)
		_apply_ray_length()

## libretro device type reported to the system when plugged in.
var device_type: int = RETRO_DEVICE_MOUSE

## Desktop: plain left-click is the mouse's own LEFT button while held, so
## dropping requires Shift+click (same rule as the light gun's trigger).
var desktop_shift_drop := true

## Height of the drop hint above the mouse, in metres.
const HINT_HEIGHT := 0.14
var _hint: HeldHint = null

var _options_panel: MouseOptionsPanel = null

# Port connection state
var _connected_system: RetroSystem = null
var _port_index: int = -1


## The console this peripheral is plugged into, or null. Part of the port-
## peripheral contract ScenePersistence and NetObjectSync ask for by method
## rather than by field name.
func get_connected_system() -> RetroSystem:
	return _connected_system if is_instance_valid(_connected_system) else null


## Which port of that console it occupies, or -1 when unplugged.
func get_port_index() -> int:
	return _port_index

# Cable (same pattern as RetroController)
var _cable_instance: Node3D = null


## The captive cable spawned for this mouse, or null. Parented to the scene
## root, so the storage box asks for it to unplug and free it with the mouse.
func cable_instance() -> Node3D:
	return _cable_instance
var _cable_plug: ControllerPlug = null
var _cable_rope: VerletRope = null
var _max_rope_length: float = 0.0
var _pending_port_restore: Dictionary = {}

# Hold state
var _holding_ctrl: XRController3D = null
var _desk_grip: XRToolsGrabPoint
var _desktop_held := false

# Sticky-surface state
var _stuck := false
var _unstuck_logged_at := -1.0
var _plane := Plane()
var _accum := Vector2.ZERO    # metres of surface travel, pending report
var _carry := Vector2.ZERO    # fractional cursor units carried between frames
var _last_buttons := 0

@onready var _visual: Node3D = $MouseVisual
@onready var _ray: RayCast3D = $SurfaceRay
## Child of the VISUAL, not of the body: while the mouse is stuck the visual is
## top_level on the surface plane and the body stays with the hand, so a cord
## anchored to the body would trail up into the air.
@onready var _cable_attach_point: Node3D = $MouseVisual/CableAttachPoint

# ── Button animation ──────────────────────────────────────────────────────────
# The shell already models both buttons and the wheel; they just never moved.
# Driven from _poll_buttons(), the same read that goes to the core, so the shell
# cannot disagree with what the game is being told. Wheel-click depresses the
# wheel, which is what the hardware does — there is no scroll axis to roll it.

## Mesh under MouseVisual for each button bit.
const ANIM_BUTTONS: Dictionary = {
	MOUSE_BTN_LEFT:   "LeftButton",
	MOUSE_BTN_RIGHT:  "RightButton",
	MOUSE_BTN_MIDDLE: "WheelMesh",
}
const BUTTON_PRESS := 0.0012
const ANIM_WEIGHT := 0.45
## Rumble queue slot for a click on this mouse's own buttons.
const HAPTIC_KEY := &"mouse_btn"

var _anim_btns: Array[Dictionary] = []   # {node, rest, bit}
# Button bits the haptics have already ticked for.
var _haptic_buttons := 0


## The trigger is this mouse's left button, so it can't double as the push-out
## modifier. Catching one back off the laser still works. Queried by
## function_pickup._handoff_eligible.
func wants_ray_handoff() -> bool:
	return false


## The palm on it, a finger on each button (HeldDeviceHand).
func _hand_grip() -> Dictionary:
	return {"style": "mouse"}


func _ready() -> void:
	super._ready()
	press_to_hold = false
	add_to_group("spawned")
	grabbed.connect(_on_grabbed_signal)
	dropped.connect(_on_dropped_signal)
	ray_grabbed.connect(_on_grabbed_signal)
	ray_dropped.connect(_on_dropped_signal)
	# No VR drop row: in VR the mouse lets go on a plain grip release. The
	# desktop Shift rule is read off desktop_shift_drop by HeldHint itself.
	_hint = HeldHint.attach(self, false, HINT_HEIGHT)
	_apply_ray_length()
	_cache_buttons()
	_bind_poke()
	_spawn_cable()


# ── Cable (mirrors RetroController) ──────────────────────────────────────────

func _spawn_cable() -> void:
	_cable_instance = CONTROLLER_CABLE_SCENE.instantiate()
	call_deferred("_add_cable_to_scene")


## Put this mouse's connector on its cord's plug: plug_mesh_path's (a console mouse's own,
## or a mod's). A mouse whose plug is built in code instead says so here (C1351Mouse).
func _dress_plug(plug: ControllerPlug) -> void:
	plug.set_plug_mesh(plug_mesh_path)


func _add_cable_to_scene() -> void:
	get_tree().current_scene.add_child(_cable_instance)
	_cable_instance.add_to_group("spawned")
	_cable_plug = _cable_instance.get_node("ControllerPlug") as ControllerPlug
	_cable_rope = _cable_instance.get_node("VerletRope") as VerletRope
	_dress_plug(_cable_plug)
	_cable_plug.set_controller(self)
	_cable_plug.add_collision_exception_with(self)
	_cable_plug.global_position = _cable_attach_point.global_position + Vector3(0, 0, -0.12)
	_cable_rope.start_node = _cable_attach_point
	_cable_rope.end_node = _cable_plug
	# End the cord AT the connector's cable boss. The plug's origin is its
	# SEATING reference, buried up at the collar, so a zero offset runs the tube
	# out through the barrel.
	_cable_rope.end_anchor_offset = _cable_plug.cable_anchor
	# And the way it leaves: the Amiga 1000's plug is a right-angle block, its cord out of the neck at the bottom.
	_cable_rope.end_exit_axis = _cable_plug.cable_exit_axis
	_cable_rope._init_points()
	_max_rope_length = _cable_rope.segment_count * _cable_rope.segment_length

	if not _pending_port_restore.is_empty():
		var sys: RetroSystem = _pending_port_restore.get("system")
		var idx: int = _pending_port_restore.get("port_index", -1)
		_pending_port_restore = {}
		if is_instance_valid(sys) and idx >= 0:
			sys.restore_controller_plug(idx, _cable_plug)


## The cable is not a child, so a despawn would otherwise leave its plug and
## rope standing in the room (RetroController._exit_tree).
func _exit_tree() -> void:
	if is_instance_valid(_cable_instance):
		_cable_instance.queue_free()
	super._exit_tree()


# ── Port events (duck-typed contract used by RetroSystem) ────────────────────

func on_plugged_in(system: RetroSystem, port_index: int) -> void:
	_connected_system = system
	_port_index = port_index
	print("[RetroMouse] plugged into system port %d" % port_index)


func on_unplugged() -> void:
	print("[RetroMouse] unplugged from port %d" % _port_index)
	_connected_system = null
	_port_index = -1


func restore_port_connection(system: RetroSystem, port_index: int) -> void:
	if _cable_plug != null:
		system.restore_controller_plug(port_index, _cable_plug)
	else:
		_pending_port_restore = {"system": system, "port_index": port_index}


## Toggle the floating settings panel (sensitivity, stick distance). Called by
## SpawnMenuController when the menu button is pressed while pointing here.
func toggle_options_ui(camera: Node3D) -> void:
	if _options_panel == null:
		_options_panel = OPTIONS_PANEL_SCENE.instantiate()
		add_child(_options_panel)
	if _options_panel.visible:
		_options_panel.hide_panel()
	else:
		_options_panel.show_for(self, camera)


# ── Hold tracking ─────────────────────────────────────────────────────────────

## Keep the base on the desk when closing a nearby hand. The default pickup
## pulls the base to the palm, often above the sensor's entire reach.
func _get_grab_point(grabber: Node3D, current: XRToolsGrabPoint) -> XRToolsGrabPoint:
	var pickup := grabber as XRToolsFunctionPickup
	if pickup == null or pickup.picked_up_ranged or current != null:
		return super(grabber, current)
	if _desk_grip == null:
		_desk_grip = XRToolsGrabPoint.new()
		_desk_grip.name = "DeskGrip"
		add_child(_desk_grip)
	_desk_grip.transform = global_transform.affine_inverse() * pickup.global_transform
	return _desk_grip


func _on_grabbed_signal(_pickable: Node3D, by: Node3D) -> void:
	if _hint:
		_hint.on_grabbed(by)
	var pickup := by as XRToolsFunctionPickup
	var ctrl := pickup.get_controller() if pickup else null as XRController3D
	if ctrl:
		_holding_ctrl = ctrl
	elif by.is_in_group("desktop_hand"):
		_desktop_held = true


func _on_dropped_signal(_pickable: Node3D) -> void:
	if _hint:
		_hint.on_dropped()
	_holding_ctrl = null
	_desktop_held = false
	_unstick()


# ── Sticky surface ────────────────────────────────────────────────────────────

func _physics_process(delta: float) -> void:
	# Cable rope clamp (same as RetroController).
	if _cable_plug != null and _cable_attach_point != null and _max_rope_length > 0.0 \
			and not _cable_plug.is_picked_up() and _connected_system == null:
		PlugTether.reel_in(_cable_plug, _cable_plug.global_position,
				_cable_attach_point.global_position, _max_rope_length)

	_update_sticky()
	_palm_tick(delta)


## The setter runs before @onready resolves _ray (and on a restored value set
## before the node enters the tree), so this is a no-op until _ready calls it.
func _apply_ray_length() -> void:
	if _ray != null:
		_ray.target_position = Vector3(0, -(stick_distance + STICK_RAY_SLACK), 0)


func _update_sticky() -> void:
	var held := (is_picked_up() or is_instance_valid(ray_holder)) and (is_instance_valid(_holding_ctrl) or _desktop_held)
	if not held:
		if _stuck:
			_unstick()
		return

	if not _stuck:
		_try_stick()

	if _stuck:
		# Break only when the HAND (the body follows it) pulls past the
		# threshold — micro lifts stay glued and invisible.
		if absf(_plane.distance_to(global_position)) > stick_distance * STICK_BREAK_RATIO:
			_unstick()
			return
		# The hand's travel only: the slide the real mouse gave the shell (_desk_world) is not the hand's.
		var before := _visual.global_position - _desk_world
		_apply_stick_visual()
		var delta3 := _visual.global_position - _desk_world - before
		# Express plane travel in the mouse's own frame: +x right, +y toward
		# the user (libretro mouse +y = cursor down = pulling the mouse back).
		var right := _visual.global_transform.basis.x
		var fwd := -_visual.global_transform.basis.z
		# Bound to the real mouse, the real mouse is the pointer: the hand's travel is not added to it.
		if not PhysicalMouse.bound_to(self):
			_accum += Vector2(delta3.dot(right), -delta3.dot(fwd))


## Stick to the surface under the mouse. The look is STRAIGHT DOWN IN THE WORLD, from a little above the
## origin: the body's own -Y is no use, since a hand holds the mouse at whatever tilt it had when it was taken
## and the controller's wrist angle comes with it, so the old ray along the body's -Y pointed past the desk and
## a mouse dragged across it never stuck (and sent nothing). `stick_distance` is the height the origin may
## float at.
func _try_stick() -> void:
	var hit := _surface_below()
	if hit.is_empty():
		_log_unstuck("no surface within %.1f cm below (tilt %.0f deg)" % [stick_distance * 100.0, _tilt_degrees()])
		return
	var point: Vector3 = hit["position"]
	var normal: Vector3 = hit["normal"]
	var gap := global_position.y - point.y if absf(normal.y) > 0.5 else global_position.distance_to(point)
	if gap > stick_distance:
		_log_unstuck("surface %.1f cm below, reach is %.1f cm" % [gap * 100.0, stick_distance * 100.0])
		return
	print("[RetroMouse] on the surface (gap %.1f cm, tilt %.0f deg): the hand's motion is the pointer's" % [
			gap * 100.0, _tilt_degrees()])
	_unstuck_logged_at = -1.0
	_stick(point, normal)


## The first thing under the mouse, straight down in the world; empty when there is none.
func _surface_below() -> Dictionary:
	if not is_inside_tree():
		return {}
	var from := global_position + Vector3.UP * STICK_RAY_UP
	var to := global_position + Vector3.DOWN * (stick_distance + STICK_RAY_SLACK)
	var q := PhysicsRayQueryParameters3D.create(from, to, _ray.collision_mask if _ray != null else 5)
	var skip: Array[RID] = [get_rid()]
	if is_instance_valid(_cable_plug):
		skip.append(_cable_plug.get_rid())
	q.exclude = skip
	return get_world_3d().direct_space_state.intersect_ray(q)


func _tilt_degrees() -> float:
	return rad_to_deg(global_transform.basis.y.angle_to(Vector3.UP))


## A held mouse that is not on anything says why, every few seconds (the next report from a headset needs it).
func _log_unstuck(why: String) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if _unstuck_logged_at >= 0.0 and now - _unstuck_logged_at < 3.0:
		return
	_unstuck_logged_at = now
	print("[RetroMouse] held but not on a surface: ", why)


func _stick(point: Vector3, normal: Vector3) -> void:
	_stuck = true
	_plane = Plane(normal.normalized(), point)
	_visual.top_level = true
	_apply_stick_visual()
	_accum = Vector2.ZERO


func _unstick() -> void:
	if not _stuck:
		return
	_stuck = false
	print("[RetroMouse] lifted off the surface")
	# Snap the visual back to the hand's true position.
	_visual.top_level = false
	_visual.transform = Transform3D.IDENTITY
	_accum = Vector2.ZERO


## Place the visual at the hand's position projected onto the surface plane,
## flattened so the mouse sits on the surface with the hand's yaw.
func _apply_stick_visual() -> void:
	var n := _plane.normal
	var pos := _plane.project(global_position)
	var fwd := -global_transform.basis.z
	fwd = fwd - n * fwd.dot(n)
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.FORWARD - n * Vector3.FORWARD.dot(n)
	fwd = fwd.normalized()
	var right := fwd.cross(n)
	# The real mouse's slide (_desk_travel): +x right, +y toward the player.
	_desk_world = right * _desk_travel.x - fwd * _desk_travel.y
	_visual.global_transform = Transform3D(
		Basis(right, n, -fwd).orthonormalized(), pos + _desk_world + n * 0.001)


# ── Fingers on the mouse (ControlPoke) ────────────────────────────────────────
# A fingertip sinks the left or right button, and rolls the wheel by moving along it: forward is up, back is
# down. The hand that HOLDS the mouse never pokes it (its trigger and A are the buttons); the other hand, or
# any hand laid on a mouse that stands on the desk, does.

## Fingertip travel along the wheel that turns it one notch, metres.
const WHEEL_NOTCH_TRAVEL := 0.006
## A notch is this much of a turn of the wheel mesh, radians.
const WHEEL_NOTCH_ANGLE := 0.45
## Notches waiting to be sent, at most (one a few frames; a hard flick must not run on for seconds).
const WHEEL_QUEUE_MAX := 12

const WHEEL_UP_BIT := 1 << 4
const WHEEL_DOWN_BIT := 1 << 5
## Frames a wheel notch is held, so the core sees the edge (a one-frame pulse can be missed).
const WHEEL_FRAMES := 2

## The buttons as of the last frame, for the click sound (PcSfx).
var _sfx_bits := 0

var _poke: ControlPoke = null
var _poke_wheel_queue := 0
var _poke_wheel_on := 0
var _poke_wheel_gap := 0
var _poke_wheel_bit := 0
var _wheel_angle := 0.0
var _wheel_angle_to := 0.0
var _wheel_pivot := Vector3.ZERO
var _wheel_pivot_of: Node3D = null


func _bind_poke() -> void:
	_poke = ControlPoke.new(self)
	for bit: int in [MOUSE_BTN_LEFT, MOUSE_BTN_RIGHT]:
		var cap := _find_button(String(ANIM_BUTTONS[bit]))
		if cap != null:
			# The cap sinks along the visual's -Y; the mask is the bit the core reads.
			_poke.targets.append(ControlPoke.button(cap, -1, Vector3.DOWN, {"mask": bit}))
	var wheel := _find_button(String(ANIM_BUTTONS[MOUSE_BTN_MIDDLE]))
	if wheel != null:
		# Forward (-Z, away from the user) is a notch up, as a thumb or finger rolling a real wheel away. Pushed
		# straight down without rolling it, it is the middle button.
		_poke.targets.append(ControlPoke.scroller(wheel, Vector3.FORWARD, WHEEL_NOTCH_TRAVEL, 0.004, MOUSE_BTN_MIDDLE))


## The buttons under fingertips this frame, and the wheel notches they turned, queued for the core.
func _poked_buttons() -> int:
	if _poke == null:
		return 0
	var state := _poke.poll()
	var notches := int(state.get("wheel", 0))
	if notches != 0:
		_poke_wheel_queue = clampi(_poke_wheel_queue + notches, -WHEEL_QUEUE_MAX, WHEEL_QUEUE_MAX)
		_wheel_angle_to -= notches * WHEEL_NOTCH_ANGLE
		print("[RetroMouse] finger rolled the wheel %+d notch(es)" % notches)
	return int(state["btn"]) | _poke_wheel_bits()


## One wheel notch at a time as two frames on and one off, so the core sees every edge.
func _poke_wheel_bits() -> int:
	if _poke_wheel_on > 0:
		_poke_wheel_on -= 1
		return _poke_wheel_bit
	if _poke_wheel_gap > 0:
		_poke_wheel_gap -= 1
		return 0
	if _poke_wheel_queue == 0:
		return 0
	_poke_wheel_bit = WHEEL_UP_BIT if _poke_wheel_queue > 0 else WHEEL_DOWN_BIT
	_poke_wheel_queue -= signi(_poke_wheel_queue)
	_poke_wheel_on = WHEEL_FRAMES - 1
	_poke_wheel_gap = 1
	return _poke_wheel_bit


# ── A hand laid on the mouse pushes it ────────────────────────────────────────
# A hand on a real mouse moves it: a fingertip pressed on top of a mouse that is not held drags it over the desk and the
# cursor follows. Jolt moves the body (the keyboard and the desk's edge stop it as they stop a mouse), and what it travelled
# is the pointer's motion, as for a held one.

## Lateral fingertip travel before a hand on the mouse starts to move it, so a tap on a button does not shove it.
const PALM_DEAD_ZONE := 0.004
## A fingertip counts as ON the mouse this far above its top, and as far into it as the shell goes.
const PALM_ABOVE := 0.012
## The fastest a hand drags it, m/s (a tracking glitch must not throw it across the room).
const PALM_MAX_SPEED := 2.0

var _palm_hand: Node3D = null
var _palm_last := Vector3.ZERO
var _palm_travel := 0.0
var _palm_prev_pos := Vector3.ZERO


## The hand laid on the loose mouse this tick, or null: a poking hand whose fingertip is over the shell's footprint.
func _palm_candidate() -> Node3D:
	if _poke == null or is_picked_up() or is_instance_valid(ray_holder):
		return null
	var shape := $CollisionShape3D as CollisionShape3D
	var box := shape.shape as BoxShape3D
	if box == null:
		return null
	var inv := global_transform.affine_inverse()
	var half := box.size * 0.5
	for hand: Node3D in _poke.live_hands():
		var p := inv * PokeTip.tip_of(hand) - shape.position
		if absf(p.x) <= half.x + 0.004 and absf(p.z) <= half.z + 0.004 \
				and p.y <= half.y + PALM_ABOVE and p.y >= -half.y:
			return hand
	return null


func _palm_tick(delta: float) -> void:
	var hand := _palm_candidate()
	if hand == null or delta <= 0.0:
		if _palm_hand != null:
			print("[RetroMouse] hand lifted off the mouse")
			linear_velocity = Vector3.ZERO
		_palm_hand = null
		return
	var tip := PokeTip.tip_of(hand)
	if hand != _palm_hand:
		_palm_hand = hand
		_palm_last = tip
		_palm_travel = 0.0
		_palm_prev_pos = global_position
		print("[RetroMouse] hand laid on the mouse")
		return
	var step := tip - _palm_last
	_palm_last = tip
	step.y = 0.0
	_palm_travel += step.length()
	# The mouse is where Jolt left it: what it travelled since the last tick is the pointer's motion.
	var moved := global_position - _palm_prev_pos
	moved.y = 0.0
	_accum_from_world(moved)
	_palm_prev_pos = global_position
	if _palm_travel < PALM_DEAD_ZONE:
		linear_velocity = Vector3.ZERO
		return
	sleeping = false
	var v := step / delta
	if v.length() > PALM_MAX_SPEED:
		v = v.normalized() * PALM_MAX_SPEED
	linear_velocity = Vector3(v.x, linear_velocity.y, v.z)


## World travel over the desk as the mouse's own +x right / +y toward the user, the way a stuck mouse reports it.
func _accum_from_world(d: Vector3) -> void:
	var right := global_transform.basis.x
	var fwd := -global_transform.basis.z
	right.y = 0.0
	fwd.y = 0.0
	if right.length_squared() < 0.0001 or fwd.length_squared() < 0.0001:
		return
	_accum += Vector2(d.dot(right.normalized()), -d.dot(fwd.normalized()))


# ── Input reporting ───────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	_update_desk(delta)
	# The shell moves whether or not it is plugged into anything — an unplugged
	# mouse still has buttons you can click.
	# A hand on the mouse has no laser: its press would go through to whatever stands behind the mouse.
	# Every rendered frame, not every physics tick: the two do not take turns.
	if is_instance_valid(_palm_hand):
		PokeTip.engage(_palm_hand)
	var buttons := _poll_buttons()
	_click_haptics(buttons)
	_animate_buttons(buttons)

	if _connected_system == null or _port_index < 0:
		return

	var step := _take_move()
	var dx := step.x
	var dy := step.y

	# Netplay: mouse deltas ride the deterministic schedule through the same
	# seam as joypads — dx/dy packed into the analog-left slots. "drain": the
	# session zeroes the deltas after the first scheduled frame consumes them
	# (deltas are per-frame quantities, unlike held joypad state). The emu
	# thread routes them to the mouse device because the port's device type is
	# RETRO_DEVICE_MOUSE.
	if NetworkManager.netplay_route(_connected_system, _port_index,
			{"btn": buttons, "alx": dx, "aly": dy, "arx": 0, "ary": 0, "drain": true}):
		_last_buttons = buttons
		return

	if dx != 0 or dy != 0 or buttons != _last_buttons:
		_connected_system.get_libretro_node().SetMouseState(_port_index, dx, dy, buttons)
		_last_buttons = buttons


## This frame's move in whole cursor counts: the surface travel (metres times sensitivity), the real
## mouse's counts bound to it (1:1), and the fraction carried from the last frame. Takes them.
func _take_move() -> Vector2i:
	var move := _accum * sensitivity + _carry + _phys_move
	_accum = Vector2.ZERO
	_phys_move = Vector2.ZERO
	var step := Vector2i(int(move.x), int(move.y))
	_carry = move - Vector2(step)
	return step


# ── Physical mouse (PhysicalMouse) ────────────────────────────────────────────
# The player's real mouse bound to this one from its menu, as a RetroKeyboard's "Physical keyboard":
# its moves go out of the port this mouse is in, on this mouse's own report path, and its buttons sink
# these keys. Nothing held, no surface.

## Counts the real mouse sent since the last report, and the buttons it holds.
var _phys_move := Vector2.ZERO
var _phys_buttons := 0

# ── The shell slides with the real mouse (from PR #35) ─────────────────────────
# Bound, the drawn shell travels over the desk by what the real mouse reported, so it is plain which mouse
# is live: as far as DESK_TRAVEL_LIMIT from where it lies or is held (a mouse mat), and back to it at
# DESK_RECENTRE_SPEED once the real one has been still DESK_RECENTRE_AFTER (as a mouse lifted and put back).

## How far the shell may slide from its spot, in metres.
const DESK_TRAVEL_LIMIT := 0.15
## Seconds of a still real mouse before the shell drifts back.
const DESK_RECENTRE_AFTER := 1.0
## Metres a second it drifts back.
const DESK_RECENTRE_SPEED := 0.12
## The slide, in metres: +x right, +y toward the player.
var _desk_travel := Vector2.ZERO
## The slide as last applied in the world, on a surface (_apply_stick_visual), so it is not read as the hand's.
var _desk_world := Vector3.ZERO
var _desk_idle := 0.0


func set_physical_mouse(on: bool) -> void:
	if on:
		PhysicalMouse.bind(self, feed_physical,
			func() -> bool: return _connected_system != null and _port_index >= 0,
			"the mouse (%s)" % name)
	else:
		PhysicalMouse.unbind(self)
		_phys_move = Vector2.ZERO
		_phys_buttons = 0
		_desk_travel = Vector2.ZERO
		_place_desk()


## The node a status glyph on this mouse hangs from (PhysicalMouse's): the shell as drawn.
func glyph_anchor() -> Node3D:
	return _visual


## One frame of the bound real mouse (PhysicalMouse._send). Its wheel is left out: this report sends
## on a CHANGE of buttons, and no shell here has a wheel to roll.
func feed_physical(dx: int, dy: int, buttons: int) -> void:
	_phys_move += Vector2(dx, dy)
	_phys_buttons = buttons & ~PhysicalMouse.WHEEL_BITS
	if dx != 0 or dy != 0:
		# Counts back to metres by the shell's own scale (Sensitivity is cursor counts a metre).
		_desk_travel = (_desk_travel + Vector2(dx, dy) / maxf(sensitivity, 1.0)).limit_length(DESK_TRAVEL_LIMIT)
		_desk_idle = 0.0


## The slide over a frame: back to the spot once still long enough, then laid on the shell.
func _update_desk(delta: float) -> void:
	if _desk_travel == Vector2.ZERO:
		if _desk_world != Vector3.ZERO and not _stuck:
			_place_desk()
		return
	_desk_idle += delta
	if _desk_idle >= DESK_RECENTRE_AFTER:
		_desk_travel = _desk_travel.move_toward(Vector2.ZERO, DESK_RECENTRE_SPEED * delta)
	_place_desk()


## Off a surface (lying loose, or held in the air) the shell slides in its own frame; on one
## _apply_stick_visual lays the slide in, the next physics tick.
func _place_desk() -> void:
	if _stuck or _visual == null:
		return
	_desk_world = Vector3.ZERO
	_visual.position = Vector3(_desk_travel.x, 0.0, _desk_travel.y)


## A tick on the hand holding the mouse for each button edge — the click a real
## microswitch would give back through the shell.
##
## Tracked apart from _last_buttons, which only advances once a PLUGGED-IN mouse
## reports; the buttons click whether or not anything is listening.
func _click_haptics(buttons: int) -> void:
	if buttons == _haptic_buttons:
		return
	var changed := buttons ^ _haptic_buttons
	_haptic_buttons = buttons
	# Down wins a frame that both presses and releases: it is the louder event.
	Haptics.click(_holding_ctrl, (buttons & changed) != 0, HAPTIC_KEY)


## Cache the button meshes. A mesh a scene doesn't carry is simply one this mouse
## cannot animate — the SNES mouse has no middle button, and an older scene has
## none of the three.
func _cache_buttons() -> void:
	for bit: int in ANIM_BUTTONS:
		var m := _find_button(String(ANIM_BUTTONS[bit]))
		if m != null:
			_anim_btns.append({"node": m, "rest": m.transform, "bit": bit})


## Find a button mesh anywhere under the visual, not just as a direct child: an
## imported shell nests its meshes inside the .glb's own root. Matched on a
## normalised name because Godot's glTF import rewrites punctuation.
func _find_button(base: String) -> MeshInstance3D:
	var target := _norm(base)
	for n: Node in _visual.find_children("*", "MeshInstance3D", true, false):
		if _norm(n.name) == target:
			return n as MeshInstance3D
	return null


static func _norm(s: String) -> String:
	var out := ""
	for ch in s.to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
	return out


func _animate_buttons(buttons: int) -> void:
	# A button going down or up is heard once (the bits that changed since the last frame).
	var changed := buttons ^ _sfx_bits
	if changed != 0:
		_sfx_bits = buttons
		if is_inside_tree():
			PcSfx.of(self).mouse_button((buttons & changed) != 0)
	_wheel_angle = lerpf(_wheel_angle, _wheel_angle_to, ANIM_WEIGHT)
	for e: Dictionary in _anim_btns:
		var node: MeshInstance3D = e["node"]
		var down := 1.0 if (buttons & int(e["bit"])) != 0 else 0.0
		var pose := _button_pose(e, down)
		if int(e["bit"]) == MOUSE_BTN_MIDDLE:
			pose = pose * _wheel_turn(node)
		node.transform = node.transform.interpolate_with(pose, ANIM_WEIGHT)


## The wheel's turn about ITS OWN middle: the mesh node's origin is on the wheel's top, so a turn about the origin would
## swing the whole disc about its edge.
func _wheel_turn(node: Node3D) -> Transform3D:
	if _wheel_pivot_of != node:
		_wheel_pivot_of = node
		_wheel_pivot = ControlPoke.box_of(node).get_center()
	var turn := Basis(Vector3.RIGHT, fposmod(_wheel_angle, TAU))
	return Transform3D(turn, _wheel_pivot - turn * _wheel_pivot)


## Where a button sits at `down` (0 = rest, 1 = fully pressed). A moulded cap on
## a primitive shell just sinks straight in; a shell whose buttons are its whole
## front panel has to hinge instead, or the panel would part company with the
## body along the hinge line. Overridden per model.
func _button_pose(entry: Dictionary, down: float) -> Transform3D:
	var rest: Transform3D = entry["rest"]
	return Transform3D(rest.basis, rest.origin + Vector3.DOWN * (BUTTON_PRESS * down))


func _poll_buttons() -> int:
	var b := _poked_buttons()
	if is_instance_valid(_holding_ctrl):
		if _holding_ctrl.get_float("trigger") > 0.5:
			b |= MOUSE_BTN_LEFT
		if _holding_ctrl.is_button_pressed("ax_button"):
			b |= MOUSE_BTN_RIGHT
		if _holding_ctrl.is_button_pressed("by_button"):
			b |= MOUSE_BTN_MIDDLE
	elif _desktop_held:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			b |= MOUSE_BTN_LEFT
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			b |= MOUSE_BTN_RIGHT
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
			b |= MOUSE_BTN_MIDDLE
	# And the real mouse bound to this one (PhysicalMouse): a subclass masking a button it has none
	# of (super() & ~MIDDLE) masks this too.
	return b | _phys_buttons
