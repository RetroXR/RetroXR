## VRSlidingDoor — a door that slides: a leaf on a track, taken by its handle and run along it.
##
## ONE node is the whole door, as VRDoor is for a hinged one. Put it at the MIDDLE of the leaf where it stands
## shut, +Y up, and say which way it opens (`slide_axis`, this node's frame) and how far (`travel`). It builds the
## rest in _ready. The leaf is an authored child named `Leaf` (any Node3D at this node's origin, its meshes placed
## with the door shut), or, with none, a plain slab of `leaf_size`.
##
## In a hand it is a VRDrawer (docs/dev/furniture.md): the trigger or the grip at the handle takes it, the leaf
## follows the hand along its track from where it was taken, let go moving it coasts against `friction`, and the
## last `soft_close_zone` it draws itself shut. A press from a pointer (the desktop crosshair, a laser) slides it
## all the way open, or shut.
##
## It shows VRHinge's hand, as a hinged door does: the open palm at the handle while a pointer is on it or a
## fingertip is in its box, the fist while it is held. The glyph rides the leaf.
##
## Saved and synced as VRDoor is: a sliding door in a ROOM (not inside a spawned object) is recorded in the slot
## beside the hinged doors (ScenePersistence "doors", key `open`) and announced in netplay on the same event
## (NetEvents.EV_DOOR, `deg` carrying how far open it is, 0..1; and a late joiner's room state).
##
## With a `tray` it is a room's own DRAWER (a kitchen's): the leaf is its front, the tray a floor and three walls
## behind it that carry what is put in, and a fingertip pushes the front in or, from inside, out (VRDrawer's faces).
## A bare VRDrawer in a room is not saved; this is, as every room door is.
##
## The rig, by fixed names (saves and netplay key on paths):
##   Leaf        what is drawn (authored, or the slab)
##   LeafBody    AnimatableBody3D, the leaf's collision (layer 1)
##   DoorHandle  the VRDrawer whose target is the body
##   DoorHint    the hand glyph (an authored Label3D of that name keeps its own look)
class_name VRSlidingDoor
extends Node3D

## How far open it stands, 0 shut .. 1 open, whenever that changes (a hand, a pointer, a save, another player).
signal moved(fraction: float)
signal opened
signal closed

## Every VRSlidingDoor, for the scene save and netplay's room state.
const GROUP := &"vr_sliding_door"
## Netplay: fractions of the travel a second a remote door is eased toward where it was sent.
const REMOTE_SPEED := 2.5
## Netplay: at most one report this often while it slides (and one when it stops).
const REPORT_INTERVAL_MS := 125
const REPORT_MIN := 0.004

## The way the leaf goes to open, in this node's frame. Horizontal.
@export var slide_axis: Vector3 = Vector3.LEFT
## How far it goes, metres.
@export var travel: float = 0.8
## The leaf: across, up, through. Its collision, and the slab drawn when there is no `Leaf`.
@export var leaf_size: Vector3 = Vector3(0.9, 2.0, 0.04)
## Where the handle is from the leaf's middle, door shut.
@export var handle_offset: Vector3 = Vector3(0.38, 0.0, 0.0)
## The box a hand takes it in: along the slide, up, through the leaf (deep enough for a pull on either face).
@export var handle_box: Vector3 = Vector3(0.14, 0.50, 0.24)
## Seconds a pointer press takes over the whole travel.
@export var slide_seconds: float = 0.9
@export var friction: float = 1.2
@export var soft_close_zone: float = 0.03
## Where the hand glyph floats from the handle, in this node's frame.
@export var hint_offset: Vector3 = Vector3.ZERO
## The glyph's height, metres (VRHinge's).
@export var hint_size: float = 0.028
## Off: nothing is stopped by the leaf (a door drawn in a wall that has its own collision).
@export var leaf_collision: bool = true
## The inside of the drawer behind the leaf, in this node's frame, shut (empty: a door, with nothing behind it).
@export var tray: AABB = AABB()
## The name it logs under; its node name when empty.
@export var log_name: String = ""

## Test seam: when set, called with the EV_DOOR arguments instead of NetworkManager.
var report_to: Callable = Callable()
var handle: VRDrawer = null
var _leaf: Node3D = null
var _body: AnimatableBody3D = null
var _hint: Label3D = null
var _tween: Tween = null
var _remote_target := NAN
var _last := NAN
var _rep := NAN
var _rep_at_ms := 0
var _was_shut := true


## The handle: a drawer's, but a pointer press runs the door the whole way instead of dragging it.
class SlideHandle extends VRDrawer:
	var door: VRSlidingDoor = null

	var _pressing: Dictionary = {}

	func _init() -> void:
		super._init()
		mouse_drag = false

	func pointer_event(event: XRToolsPointerEvent) -> void:
		PokeWake.wake(self)
		match event.event_type:
			XRToolsPointerEvent.Type.ENTERED:
				_hover_pointers[event.pointer] = true
			XRToolsPointerEvent.Type.PRESSED:
				_hover_pointers[event.pointer] = true
				_pressing[event.pointer] = true
				if door != null:
					door.toggle()
			XRToolsPointerEvent.Type.RELEASED:
				_pressing.erase(event.pointer)
			XRToolsPointerEvent.Type.EXITED:
				_hover_pointers.erase(event.pointer)
				_pressing.erase(event.pointer)
		_sync_outline()

	## A fingertip in the handle's box, or a pointer on it: it can be taken.
	func is_offered() -> bool:
		return _armed or _pointer_hovered

	## In a hand, or under a pointer's button.
	func is_taken() -> bool:
		return is_held() or not _pressing.is_empty()


func _init() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	var axis := slide_axis.normalized()
	_leaf = get_node_or_null(^"Leaf") as Node3D
	if _leaf == null:
		_leaf = _build_slab()
		add_child(_leaf)
	_body = AnimatableBody3D.new()
	_body.name = "LeafBody"
	_body.collision_layer = 1 if leaf_collision else 0
	_body.collision_mask = 0
	_body.sync_to_physics = false
	var cs := CollisionShape3D.new()
	cs.name = "BoxLeaf"
	var slab := BoxShape3D.new()
	slab.size = leaf_size
	cs.shape = slab
	_body.add_child(cs)
	add_child(_body)
	# The handle's own Z is the slide; its box is given in the door's frame (along, up, through).
	var z := axis
	var x := Vector3.UP.cross(z).normalized()
	var b := Basis(x, Vector3.UP, z)
	var h := SlideHandle.new()
	h.name = "DoorHandle"
	h.door = self
	h.transform = Transform3D(b, handle_offset)
	h.target = _body
	h.visual = _leaf
	h.travel = travel
	h.friction = friction
	h.soft_close_zone = soft_close_zone
	h.push_face_size = Vector2.ZERO
	h.pull_face_size = Vector2.ZERO
	if tray.has_volume():
		_build_tray(h, b)
	var hb := CollisionShape3D.new()
	hb.name = "CollisionShape3D"
	var hbox := BoxShape3D.new()
	hbox.size = Vector3(handle_box.z, handle_box.y, handle_box.x)
	hb.shape = hbox
	h.add_child(hb)
	add_child(h)
	handle = h
	h.value_changed.connect(_on_value_changed)
	_build_hint()
	_last = 0.0
	_sync_reported()
	print("[SlidingDoor] %s ready: leaf %.3f x %.3f x %.3f m, slides %s %.0f mm" % [_name(), leaf_size.x, leaf_size.y,
		leaf_size.z, str(axis), travel * 1000.0])


## The drawer behind the leaf: its floor and walls on the body, and the two faces of its front a fingertip pushes.
## Laid out in the handle's frame (its Z the way out), as FurnitureDrawers lays out a piece of furniture's.
func _build_tray(h: VRDrawer, b: Basis) -> void:
	const WALL := FurnitureDrawers.WALL_T
	const FLOOR := FurnitureDrawers.FLOOR_T
	var into := Transform3D(b, Vector3.ZERO).affine_inverse()
	var inner := into * tray
	var front := into * AABB(leaf_size * -0.5, leaf_size)
	var c := inner.get_center()
	var s := inner.size
	for r: Array in [
		["BoxFloor", Vector3(c.x, inner.position.y - FLOOR * 0.5, c.z), Vector3(s.x + 2.0 * WALL, FLOOR, s.z + 2.0 * WALL)],
		["BoxWallL", Vector3(inner.position.x - WALL * 0.5, c.y, c.z), Vector3(WALL, s.y, s.z + 2.0 * WALL)],
		["BoxWallR", Vector3(inner.end.x + WALL * 0.5, c.y, c.z), Vector3(WALL, s.y, s.z + 2.0 * WALL)],
		["BoxWallB", Vector3(c.x, c.y, inner.position.z - WALL * 0.5), Vector3(s.x, s.y, WALL)],
	]:
		var cs := CollisionShape3D.new()
		cs.name = r[0]
		var box := BoxShape3D.new()
		box.size = r[2]
		cs.shape = box
		cs.transform = Transform3D(b, b * (r[1] as Vector3))
		_body.add_child(cs)
	var at := into * handle_offset
	h.push_face_offset = front.end.z - at.z
	h.push_face_size = Vector2(front.size.x, front.size.y)
	h.push_face_centre = Vector2(front.get_center().x - at.x, front.get_center().y - at.y)
	h.pull_face_offset = inner.end.z - at.z
	h.pull_face_size = Vector2(s.x, front.end.y - inner.position.y)
	h.pull_face_centre = Vector2(c.x - at.x, (inner.position.y + front.end.y) * 0.5 - at.y)


# --- public API ------------------------------------------------------------------

## 0 shut .. 1 open.
func get_open_fraction() -> float:
	return handle.value if handle != null else 0.0


func is_open() -> bool:
	return get_open_fraction() > 0.02


## Slide it to `fraction` of its travel, eased or at once.
func slide_to(fraction: float, animate: bool = true) -> void:
	if handle == null:
		return
	fraction = clampf(fraction, 0.0, 1.0)
	_kill_tween()
	_remote_target = NAN
	var from := handle.value
	if not animate or not is_inside_tree() or is_equal_approx(from, fraction):
		handle.set_value(fraction)
		return
	# Its own soft close is off while it is being run: starting out from shut it drew the leaf back each frame.
	handle.soft_close_zone = 0.0
	_tween = create_tween()
	_tween.tween_method(handle.set_value, from, fraction, slide_seconds * clampf(absf(fraction - from), 0.25, 1.0)) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(func() -> void: handle.soft_close_zone = soft_close_zone)


## A press from a pointer: open a shut door, shut an open one.
func toggle() -> void:
	slide_to(0.0 if get_open_fraction() > 0.5 else 1.0)


## Restore (a save, a late joiner's room state): straight there, nothing reported. The second argument is
## VRDoor's latch, which a sliding door has none of.
func apply_state(fraction: float, _latched: bool = false) -> void:
	if handle == null:
		return
	_kill_tween()
	_remote_target = NAN
	handle.set_value_no_signal(clampf(fraction, 0.0, 1.0))
	_note(handle.value)
	_sync_reported()


## Another player moved it: eased there rather than jumped, since it arrives a few times a second while they
## slide it.
func set_state_remote(fraction: float, p_latched: bool = false) -> void:
	if handle == null:
		return
	if not is_inside_tree():
		apply_state(fraction, p_latched)
		return
	_kill_tween()
	_remote_target = clampf(fraction, 0.0, 1.0)


## Inside a spawned object, which saves and syncs its own controls (the handle is a VRSlider).
func is_room_door() -> bool:
	var p := get_parent()
	while p != null:
		if p.is_in_group("spawned"):
			return false
		p = p.get_parent()
	return true


# --- per frame -------------------------------------------------------------------

func _process(delta: float) -> void:
	if handle == null:
		return
	_update_hint()
	if handle.is_held() and _tween != null and _tween.is_valid():
		_kill_tween()   # a hand takes over from a pointer's slide
	if not is_nan(_remote_target):
		if handle.is_held():
			_remote_target = NAN   # a hand here wins
		else:
			var next := move_toward(handle.value, _remote_target, REMOTE_SPEED * delta)
			handle.set_value_no_signal(next)
			_note(next)
			_sync_reported()
			if is_equal_approx(next, _remote_target):
				_remote_target = NAN
	# Tell the session: at once when it stops, no more than a few times a second while it runs.
	var v := handle.value
	if is_equal_approx(v, _rep):
		return
	var still := not handle.is_held() and not handle.is_moving() and (_tween == null or not _tween.is_valid())
	if still or (absf(v - _rep) >= REPORT_MIN and Time.get_ticks_msec() - _rep_at_ms >= REPORT_INTERVAL_MS):
		_report(v)


func _on_value_changed(v: float) -> void:
	_note(v)


## Emit on change, and say when it opens or shuts.
func _note(v: float) -> void:
	if is_equal_approx(v, _last):
		return
	_last = v
	moved.emit(v)
	var shut := v <= 0.0
	if shut != _was_shut:
		_was_shut = shut
		print("[SlidingDoor] %s %s" % [_name(), "SHUT" if shut else "OPENED"])
		if shut:
			closed.emit()
		else:
			opened.emit()


func _report(v: float) -> void:
	_rep = v
	_rep_at_ms = Time.get_ticks_msec()
	if not is_room_door():
		return
	var args := {"door": self, "deg": v, "latched": v <= 0.0}
	if report_to.is_valid():
		report_to.call(args)
		return
	var nm := get_node_or_null("/root/NetworkManager")
	if nm != null and nm.has_method("report_event"):
		nm.report_event(NetEvents.Event.EV_DOOR, args)


func _sync_reported() -> void:
	_rep = get_open_fraction()
	_rep_at_ms = Time.get_ticks_msec()


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	if handle != null:
		handle.soft_close_zone = soft_close_zone


func _name() -> String:
	return log_name if not log_name.is_empty() else str(name)


## VRHinge's hint (its glyphs, font and look), at the handle.
func _build_hint() -> void:
	_hint = get_node_or_null(^"DoorHint") as Label3D
	if _hint == null:
		_hint = Label3D.new()
		_hint.name = "DoorHint"
		add_child(_hint)
		var fv := FontVariation.new()
		fv.base_font = ThemeDB.fallback_font
		var symbols: Font = load(VRHinge.SYMBOL_FONT_PATH)
		if symbols:
			fv.fallbacks = [symbols]
		_hint.font = fv
		_hint.font_size = 96
		_hint.pixel_size = hint_size / 96.0
		_hint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_hint.no_depth_test = true
		_hint.render_priority = 2
		_hint.outline_size = 18
		_hint.outline_modulate = Color(0.0, 0.0, 0.0, 0.7)
	_hint.visible = false


## The fist while it is held, the open palm while it can be taken, nothing otherwise; at the handle, where the
## leaf has carried it.
func _update_hint() -> void:
	if _hint == null:
		return
	var h := handle as SlideHandle
	var taken := h.is_taken()
	if not taken and not h.is_offered():
		_hint.visible = false
		return
	_hint.position = handle_offset + hint_offset + slide_axis.normalized() * (h.value * travel)
	_hint.text = String.chr(VRHinge.ICON_HELD if taken else VRHinge.ICON_HOVER)
	_hint.modulate = Color(1.0, 0.82, 0.28) if taken else Color(0.92, 0.96, 1.0)
	_hint.visible = true


func _build_slab() -> Node3D:
	var leaf := Node3D.new()
	leaf.name = "Leaf"
	var mi := MeshInstance3D.new()
	mi.name = "Slab"
	var box := BoxMesh.new()
	box.size = leaf_size
	mi.mesh = box
	leaf.add_child(mi)
	return leaf
