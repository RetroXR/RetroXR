## WiiRemoteShell — what the Wii Wheel and the Wii Zapper have in common: a shell with
## no electronics of its own that a Wii Remote lies in.
##
## The remote does all the work. The shell holds it in `RemoteSeat`, and tells it which
## hands are on the shell (Wiimote.carried_by), so those hands drive the remote's own
## bindings, stick, aim and device id exactly as hands on the remote would. Nothing here
## reaches a core.
##
## Primitives, built in code. FOR A MOD THAT BRINGS THE DETAILED SHELL
## (`api.dress(&"WiiWheel", ...)`, `&"WiiZapper"`):
##   * The frame is the RetroXR-models one (nintendo/wii/wheel, nintendo/wii/zapper): a
##     GLB goes in at the shell's origin, unturned.
##   * Everything drawn is under `Body`: hide it. The parts that move are apart, under
##     pivots with the model's own names (`TriggerPivot/Trigger`, `ButtonBPivot/ButtonB`):
##     hide the mesh, put the model's under the pivot, and the game turns it.
##   * `RemoteSeat` and `NunchukSeat` are the snap zones, at the model's own seats. Leave
##     them be, and never rename them.
##
## The models' seats are for the MODELS' remote and Nunchuk, whose origins are not the
## game's. REMOTE_MODEL_AT and NUNCHUK_MODEL_AT are where those models lie on the game's
## objects (the xenu.wiimote and xenu.nunchuk mods hang them there), and the seats are
## turned through them once, here.
class_name WiiRemoteShell
extends XRToolsPickable

const SNAP_ZONE_SCENE := preload("res://addons/godot-xr-tools/objects/snap_zone.tscn")
const HAND_LEFT_SCENE := preload("res://Scenes/Objects/hand_poses/hand_grip_left.tscn")
const HAND_RIGHT_SCENE := preload("res://Scenes/Objects/hand_poses/hand_grip_right.tscn")

## Never renamed: a mod's shell is fitted round it.
const REMOTE_SEAT := "RemoteSeat"

## The modeled remote's origin, in the game's remote.
const REMOTE_MODEL_AT := Transform3D(Basis.IDENTITY, Vector3(0.0, -0.0157, -0.027947))
## The game's remote's GrabPoint (wiimote.tscn). A snap zone seats an object by that point
## and not by its origin, so the zone stands here from the seat.
const REMOTE_GRAB := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.012))
## The remote's own box, in the zone's frame: where a hand reaches for it.
const REMOTE_CORE := AABB(Vector3(-0.018, -0.015, -0.086), Vector3(0.036, 0.03, 0.148))
## That reach: over the face and beside it, never under it (the shell is there), and short
## of both ends, where a wheel's rim is taken hold of.
const REMOTE_REACH := AABB(Vector3(-0.036, -0.004, -0.062), Vector3(0.072, 0.07, 0.1))

## Every one of these belongs to the kind, which nothing else in the room is.
const DEVICE_GROUP := "hand_held_device"

const HINT_HEIGHT := 0.16

const SHELL_COLOR := Color(0.93, 0.93, 0.925)
const TRIM_COLOR := Color(0.6, 0.61, 0.62)

## How a part that is worked follows the button it works.
const PART_WEIGHT := 0.4

## Parked in the lower right of the desktop view and aimed by it, as the remote is.
var desktop_fps_snap := true

var _seat: XRToolsSnapZone = null
var _remote: Wiimote = null
var _body: Node3D = null

# Toggle-hold, the remote's own (wiimote.gd): the first hand is the primary, and a hand
# leaves by the drop combo alone.
var _holding_ctrl: XRController3D = null
var _saved_by: Node3D = null
var _allow_drop := false
var _desktop_held := false

var _hint: HeldHint = null
var _pointer_block := VrPointerBlock.new()
## Hands this has hidden the model of, so both are given back whichever way it ends.
var _hidden_hands: Array[XRController3D] = []


func _init() -> void:
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	var area := StaticBody3D.new()
	area.name = "PointerArea"
	area.collision_layer = 1048576
	area.collision_mask = 0
	add_child(area)
	_build()
	_seat = _add_seat(REMOTE_SEAT, _remote_seat() * REMOTE_MODEL_AT.affine_inverse() * REMOTE_GRAB,
		_takes_remote, REMOTE_CORE, REMOTE_REACH)
	for left: bool in [true, false]:
		var hand := (HAND_LEFT_SCENE if left else HAND_RIGHT_SCENE).instantiate() as Node3D
		hand.name = "HandLeft" if left else "HandRight"
		hand.visible = false
		add_child(hand)


func _ready() -> void:
	super._ready()
	press_to_hold = false
	second_hand_grab = SecondHandGrab.SECOND
	add_to_group("spawned")
	grabbed.connect(_on_grabbed_signal)
	released.connect(_on_released_signal)
	dropped.connect(_on_dropped_signal)
	_hint = HeldHint.attach(self, true, HINT_HEIGHT)
	_hint.add_row(&"capture", HeldHint.PLATFORM_DESKTOP,
		["keyboard_scroll_lock_outline"], "or F3 — send keys here")
	_hint.add_row(&"poke_buttons", HeldHint.PLATFORM_VR,
		["generic_button_finger"], "Press the remote's buttons with your other hand",
		HeldHint.WHEN_HELD)
	_seat.has_picked_up.connect(_on_remote_seated)
	_seat.has_dropped.connect(_on_remote_removed)
	SeatedCollision.follow(self, _seat)
	_update_hand_pose_anchors()


func _exit_tree() -> void:
	_allow_drop = true
	_free_hands()
	super._exit_tree()


# ── What a shell says of itself ───────────────────────────────────────────────

## Draw it: _box and its kin, onto `Body`.
func _build() -> void:
	pass


## The modeled remote's seat, in the shell's (the model's) frame.
func _remote_seat() -> Transform3D:
	return Transform3D.IDENTITY


## Whether the remote lies on its side in it.
func _lies_sideways() -> bool:
	return false


## Tell what is seated who holds the shell. `_primary()` and `_secondary()` are its hands.
func _share_hands() -> void:
	if is_instance_valid(_remote):
		_remote.carried_by(self, _primary(), _secondary(), _plays_on_desktop(), _lies_sideways())


## How much each hand of a two-handed hold decides, once the driver has both.
func _weigh_hands(_first: Grab, _second: Grab) -> void:
	pass


## A hand's grip on the shell (GripAnchor), in its frame.
func grip_anchor(_is_left: bool) -> Transform3D:
	return Transform3D.IDENTITY


# ── The seats ─────────────────────────────────────────────────────────────────

func _add_seat(seat_name: String, at: Transform3D, takes: Callable, core: AABB, reach: AABB) -> XRToolsSnapZone:
	var zone := SNAP_ZONE_SCENE.instantiate() as XRToolsSnapZone
	zone.name = seat_name
	zone.snap_require = DEVICE_GROUP
	zone.snap_filter = takes
	zone.grab_distance = 0.07
	zone.reach_core = core
	zone.reach_box = reach
	zone.reach_gate = _reachable
	zone.transform = at
	add_child(zone)
	return zone


## A jacket and a MotionPlus come off first, as Nintendo's manuals say of both shells: a jacket
## is wider than either trough, and a MotionPlus would stand in the wheel's rim and on the gun's
## hooks. A Remote Plus has its own inside and goes in. A room saved with one in is loaded so
## (a restore does not ask).
func _takes_remote(what: Node3D) -> bool:
	var remote := what as Wiimote
	return remote != null and remote.fittings().jacket() == null and remote.get_motion_plus() == null


## What is seated comes out only while nobody holds the shell: a second hand closing on it
## is taking hold of the shell, and the seat would win (XRToolsFunctionPickup ranks a
## touched socket over any pickable).
func _reachable(_hand: Vector3) -> bool:
	return not is_held()


## In a hand, a laser or the desktop's hold; not lying in the room, or standing in a socket.
func is_held() -> bool:
	return is_instance_valid(ray_holder) or (is_picked_up() and not get_picked_up_by() is XRToolsSnapZone)


## The remote lying in it, or null. Read when saving.
func seated_remote() -> Wiimote:
	return _remote if is_instance_valid(_remote) else null


## Put a saved room's remote back (ScenePersistence, the shell's "remote").
func restore_remote(remote: Wiimote) -> void:
	_restore_into(_seat, remote)


## Once both are in the tree, bounded: a remote freed mid-load must not be waited for.
func _restore_into(zone: XRToolsSnapZone, what: Node3D) -> void:
	for _i in 30:
		if is_inside_tree() and is_instance_valid(what) and what.is_inside_tree():
			break
		await get_tree().process_frame
	if not is_instance_valid(what) or not what.is_inside_tree():
		push_warning("[WiiShell] %s: what was saved in %s never arrived, left empty" % [name, zone.name])
		return
	zone.pick_up_object(what)


func _on_remote_seated(what: Node3D) -> void:
	_remote = what as Wiimote
	print("[WiiShell] %s: %s seated" % [name, what.name])
	_share_hands()


func _on_remote_removed() -> void:
	var was := _remote
	_remote = null
	if is_instance_valid(was):
		was.carried_by(null)
	print("[WiiShell] %s: remote out" % name)
	_share_hands()


# ── The hold ──────────────────────────────────────────────────────────────────

func _primary() -> XRController3D:
	return _holding_ctrl if is_instance_valid(_holding_ctrl) else null


func _secondary() -> XRController3D:
	if _grab_driver != null and _grab_driver.secondary != null \
			and is_instance_valid(_grab_driver.secondary.controller):
		return _grab_driver.secondary.controller
	return null


## Held on the desktop to play, and not picked up with Shift to look at.
func _plays_on_desktop() -> bool:
	return _desktop_held and not DesktopPickup.inspecting(self)


## A grip press on a hand already holding it is not a drop: the combo is, as the remote's.
func wants_grip_toggle_drop() -> bool:
	return false


func wants_ray_handoff() -> bool:
	return false


func _refresh_hold() -> void:
	_update_hand_pose_anchors()
	if _grab_driver != null and _grab_driver.primary != null and _grab_driver.secondary != null:
		_weigh_hands(_grab_driver.primary, _grab_driver.secondary)
	elif _grab_driver != null and _grab_driver.primary != null:
		_drive(_grab_driver.primary, 1.0, 1.0)
	if _primary() != null:
		GripAnchor.refresh(self, self)
	_share_hands()


static func _drive(grab: Grab, position_weight: float, angle_weight: float, aim_weight := 0.0) -> void:
	grab.drive_position = position_weight
	grab.drive_angle = angle_weight
	grab.drive_aim = aim_weight


## The drawn hands stand on the grips.
func _update_hand_pose_anchors() -> void:
	(get_node(^"HandLeft") as Node3D).transform = grip_anchor(true)
	(get_node(^"HandRight") as Node3D).transform = grip_anchor(false)


func _hide_hand(ctrl: XRController3D) -> void:
	VrHold.set_model_visible(ctrl, false)
	_pointer_block.set_block(ctrl, true)
	if not _hidden_hands.has(ctrl):
		_hidden_hands.append(ctrl)


func _free_hand(ctrl: XRController3D) -> void:
	VrHold.set_model_visible(ctrl, true)
	_pointer_block.set_block(ctrl, false)
	_hidden_hands.erase(ctrl)


func _free_hands() -> void:
	for ctrl: Variant in _hidden_hands.duplicate():
		if is_instance_valid(ctrl):
			_free_hand(ctrl as XRController3D)
	_hidden_hands.clear()


## Fires for the second hand too.
func _on_grabbed_signal(_what: Node3D, by: Node3D) -> void:
	if _hint:
		_hint.on_grabbed(by)
	var pickup := by as XRToolsFunctionPickup
	var ctrl: XRController3D = pickup.get_controller() if pickup != null else null
	if ctrl == null:
		_desktop_held = by.is_in_group("desktop_hand")
		_share_hands()
		return
	if _primary() == null:
		_saved_by = by
		_holding_ctrl = ctrl
	_hide_hand(ctrl)
	_refresh_hold()


## Fires for each hand, after XR Tools has taken that grab away (and made the other hand
## the primary, if it was the primary that left).
func _on_released_signal(_what: Node3D, by: Node3D) -> void:
	var pickup := by as XRToolsFunctionPickup
	var ctrl: XRController3D = pickup.get_controller() if is_instance_valid(pickup) else null
	if ctrl == null:
		_refresh_hold()
		return
	var left_one := _grab_driver != null and _grab_driver.primary != null
	if ctrl == _holding_ctrl and left_one:
		_holding_ctrl = _grab_driver.primary.controller
		_saved_by = _grab_driver.primary.by
	if _allow_drop:
		_free_hand(ctrl)
	elif left_one:
		PokeTip.begin_rehold(ctrl)
		_rehold.call_deferred(by)
	_refresh_hold()


func _on_dropped_signal(_what: Node3D) -> void:
	if not _allow_drop and is_instance_valid(_saved_by):
		PokeTip.begin_rehold(_holding_ctrl)
		_rehold.call_deferred(_saved_by)
		return
	if _hint:
		_hint.on_dropped()
	_free_hands()
	_allow_drop = false
	_saved_by = null
	_holding_ctrl = null
	_desktop_held = false
	_share_hands()


func _rehold(by: Variant) -> void:
	if _allow_drop:
		return
	if is_instance_valid(by):
		(by as Node3D).call("_pick_up_object", self)
		return
	# The hand went away rather than letting go.
	if not is_picked_up():
		_free_hands()
		_saved_by = null
		_holding_ctrl = null
		_share_hands()


func _combo(ctrl: XRController3D) -> bool:
	if not HeldHint.is_combo_pressed(ctrl):
		return false
	if _hint:
		_hint.note_used(&"drop_vr")
	return true


## The hand whose combo is down lets go; the other keeps the shell.
func _let_go(ctrl: XRController3D) -> void:
	var grab: Grab = null
	for g: Grab in [_grab_driver.primary, _grab_driver.secondary]:
		if g != null and g.controller == ctrl:
			grab = g
	if grab == null or not is_instance_valid(grab.by):
		return
	_allow_drop = true
	grab.by.call("drop_object")
	_allow_drop = false


func _process(_delta: float) -> void:
	if _grab_driver != null:
		var second := _secondary()
		if second != null and _combo(second):
			_let_go(second)
		elif _primary() != null and _combo(_primary()):
			_let_go(_primary())
	_animate()


## Move the part that works a button of the remote.
func _animate() -> void:
	pass


func _turn_part(pivot: Node3D, axis: Vector3, degrees: float, control: String) -> void:
	var down := is_instance_valid(_remote) and _remote.control_down(control)
	var want := Basis(axis, deg_to_rad(degrees)) if down else Basis.IDENTITY
	pivot.basis = pivot.basis.orthonormalized().slerp(want, PART_WEIGHT)


## The desktop's second slot: a Nunchuk hanging on the remote's cord, and not seated here.
func desktop_companion() -> XRToolsPickable:
	var nunchuk := _remote.get_nunchuk() if is_instance_valid(_remote) else null
	return nunchuk if is_instance_valid(nunchuk) and nunchuk.get_carrier() == null else null


# ── Building ──────────────────────────────────────────────────────────────────

static func _plastic(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic_specular = 0.5
	mat.roughness = 0.38
	return mat


## A mesh on `Body`, or on another node.
func _part(part_name: String, mesh: Mesh, at: Transform3D, mat: Material, onto: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.transform = at
	mi.set_surface_override_material(0, mat)
	(onto if onto != null else _body).add_child(mi)
	return mi


## A box between two corners, in millimeters, that is also solid and can be pointed at.
## `turn` is about +X, degrees, round its own middle.
func _box(part_name: String, from: Vector3, to: Vector3, mat: Material, turn := 0.0) -> void:
	var size := (to - from).abs() * 0.001
	var at := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(turn)), (from + to) * 0.0005)
	var mesh := BoxMesh.new()
	mesh.size = size
	_part(part_name, mesh, at, mat)
	_solid(size, at)


func _solid(size: Vector3, at: Transform3D) -> void:
	for holder: Node3D in [self, get_node(^"PointerArea")]:
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		col.transform = at
		holder.add_child(col)
