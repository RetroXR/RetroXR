## RockerSwitch — a two-position rocker power switch (I / O): a VRLever that only rests at its two ends.
##
## A real snap-in rocker has a spring detent: pushed past its middle it flips to the other end, let go short of it it
## falls back. So everything VRLever already does (a fingertip pushing either half about the pivot, the trigger taking
## hold of it, the laser) moves the cap, and the moment nothing holds it (_on_released, _on_idle) it snaps to the end it
## is nearer. A desktop click or a laser press TOGGLES it: a rocker is pressed, not dragged.
##
## The angle is the state: value 1 is ON (max_deg, the I half pressed in), 0 is OFF. Being a VRLever, it is saved and
## synced by the generic control walk (ScenePersistence "lever", ObjectSync's lever binding) with no code of its own.
##
## The cap's pivot is `target` (its local X the rocker's axis); this Area3D hangs under it so its box tilts with the
## cap. The face a finger pushes is the box's local `poke_torque_faces`.
class_name RockerSwitch
extends VRLever

## Emitted when the switch changes between ON and OFF (not while a finger is still rocking it), with what moved it.
signal toggled(on: bool)

## The hint over a rocker is its state, not VRHinge's hand: Nerd Font md-power_on, green, and md-power_off, red.
const ICON_ON := 0xF0903
const ICON_OFF := 0xF0902
const COLOR_ON := Color(0.30, 0.90, 0.40)
const COLOR_OFF := Color(1.0, 0.30, 0.26)

## Half the throw: the cap rests at -throw_deg (OFF) or +throw_deg (ON).
@export var throw_deg: float = 9.0
## Tag for the log lines ("[Subwoofer]").
@export var log_tag: String = "Rocker"

var _on: Variant = null
## Which half a fingertip is pushing: +1 the I (top) half, -1 the O half, 0 none.
var _pushing := 0


func _ready() -> void:
	min_deg = -throw_deg
	max_deg = throw_deg
	value_at_min = 0.0
	value_at_max = 1.0
	value_changed.connect(_on_value)
	super()


## Put this switch on a model's own rocker cap, as VRButton.set_button_mesh puts a button
## on a cap: a pivot through the axle with the cap under it, this Area3D under the pivot
## (its box the cap as drawn, so it tilts with it) and the hint off the face. Every
## direction is in `host`'s frame, which the pivot (and its frame) are added under:
##   out        the outward normal of the cap's face
##   on_half    the direction, along the face, of the half pressed in for ON (the I)
##   at         the axle's point; null for the GLB pivot the cap is on (a parent named
##              `...Pivot`: PowerSwitchPivot, PowerRockerPivot), else the cap's middle
##   drawn_deg  the angle the model draws the cap at (+throw_deg drawn ON, -throw_deg drawn
##              OFF, 0 flat): the rest is put back to flat, or it would tilt twice
##   move_cap   false for a caller that hangs the cap itself (a model with LOD levels)
##   frame_name the node that carries the axle (VRHinge turns its target about the
##              target's own X, so the axle is the parent's, never made by rolling the
##              pivot); "" for none, the pivot taking the frame's basis itself, which only
##              holds for a basis whose Euler angles leave X free (the subwoofer's, kept so
##              its saved path stays RockerPivot/PowerSwitch)
## The frame's -Z is `out` and its +Y the ON half: a positive turn takes the +Y half in,
## which is this switch's ON (and what a fingertip on that half pushes toward).
func adopt_cap(host: Node3D, cap: MeshInstance3D, out: Vector3, on_half: Vector3, at: Variant = null,
		drawn_deg := 0.0, move_cap := true, frame_name := "RockerFrame", pivot_name := "RockerPivot") -> void:
	min_deg = -throw_deg
	max_deg = throw_deg
	value_at_min = 0.0
	value_at_max = 1.0
	var cap_xf := _in_frame_of(host, cap)
	var z := -out.normalized()
	var y := (on_half - z * on_half.dot(z)).normalized()
	var x := y.cross(z)
	var axle_at: Vector3
	if at is Vector3:
		axle_at = at
	elif cap.get_parent() is Node3D and String(cap.get_parent().name).ends_with("Pivot"):
		axle_at = _in_frame_of(host, cap.get_parent() as Node3D).origin
	else:
		axle_at = cap_xf * cap.get_aabb().get_center()
	var frame_xf := Transform3D(Basis(x, y, z), axle_at)
	var pivot := Node3D.new()
	pivot.name = pivot_name
	if frame_name.is_empty():
		host.add_child(pivot)
		pivot.transform = frame_xf
	else:
		var frame := Node3D.new()
		frame.name = frame_name
		host.add_child(frame)
		frame.transform = frame_xf
		frame.add_child(pivot)
	var local := frame_xf.affine_inverse() * cap_xf
	if drawn_deg != 0.0:
		local = Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(drawn_deg))) * local
	if move_cap:
		cap.get_parent().remove_child(cap)
		pivot.add_child(cap)
		cap.transform = local
	var drawn := local * cap.get_aabb()
	target = pivot
	box_engages = true
	poke_torque_faces = VRHinge.FACE_Z_NEG
	var shape := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape == null:
		shape = CollisionShape3D.new()
		shape.name = "CollisionShape3D"
		add_child(shape)
	var box := BoxShape3D.new()
	box.size = drawn.size
	shape.shape = box
	shape.position = drawn.get_center()
	pivot.add_child(self)
	place_hint(Vector3(0, 0, drawn.position.z - 0.012))
	print("[%s] %s: a rocker on %s, %.0f deg either way%s" % [log_tag, host.name, cap.name, throw_deg,
		"" if drawn_deg == 0.0 else " (drawn at %+.0f)" % drawn_deg])


## `node`'s transform in `host`'s frame: by its parents when it is under `host` (no need
## to be in the tree), else by the global transforms.
static func _in_frame_of(host: Node3D, node: Node3D) -> Transform3D:
	var out := node.transform
	var up := node.get_parent()
	while up != null and up != host:
		if not up is Node3D:
			return host.global_transform.affine_inverse() * node.global_transform
		out = (up as Node3D).transform * out
		up = up.get_parent()
	if up == null:
		return host.global_transform.affine_inverse() * node.global_transform
	return out


## Whether the switch is ON (the I half in).
func is_on() -> bool:
	return get_value() >= 0.5


## Throw the switch to an end. `emit` false for a restore or a seed: no toggled signal, nothing sent.
func set_on(on: bool, emit := true) -> void:
	if emit:
		set_value(1.0 if on else 0.0)
	else:
		set_value_no_signal(1.0 if on else 0.0)
		_on = on


func toggle() -> void:
	set_on(not is_on())


## The hint says which way the switch is: a rocker is pressed, so a hand or a fist over it said nothing.
func _update_icon() -> void:
	super()
	if _icon == null or not _icon.visible:
		return
	var on := is_on()
	_icon.text = String.chr(ICON_ON if on else ICON_OFF)
	_icon.modulate = COLOR_ON if on else COLOR_OFF


## A press toggles; the hover shows the hint icon.
func pointer_event(event: XRToolsPointerEvent) -> void:
	match event.event_type:
		XRToolsPointerEvent.Type.ENTERED:
			_hover_pointers[event.pointer] = true
		XRToolsPointerEvent.Type.PRESSED:
			if _can_engage():
				toggle()
				print("[%s] %s: switched %s by the pointer" % [log_tag, _owner_name(), "ON" if is_on() else "OFF"])
		XRToolsPointerEvent.Type.EXITED:
			_hover_pointers.erase(event.pointer)
	_update_icon()


## A finger only PUSHES a rocker: the half it came down on goes in, and drawing the finger back does not pull it out
## again (VRHinge's torque poke follows the finger both ways, which turned the switch straight back off).
func _on_poke_started(tip: Vector3, _outward_normal: Vector3, _mode: int) -> void:
	var parent := target.get_parent() as Node3D if target != null else null
	if parent == null:
		_pushing = 0
		return
	var rest := Basis.from_euler(Vector3(0.0, target.rotation.y, target.rotation.z))
	var rel: Vector3 = rest.inverse() * (parent.to_local(tip) - target.position)
	_pushing = 1 if rel.y >= 0.0 else -1


func _on_poke_ended() -> void:
	_pushing = 0


func _on_poke_motion(world_pos: Vector3, _mode: int) -> void:
	var wanted := _poke_wanted_deg(world_pos, true)
	if is_nan(wanted) or target == null:
		return
	var cur := rad_to_deg(target.rotation.x)
	if (_pushing > 0 and wanted > cur) or (_pushing < 0 and wanted < cur):
		_apply(wanted, true)


func _on_released() -> void:
	super()
	_snap("let go")


func _on_idle(_delta: float) -> void:
	_snap("")


## To the nearer end, if it is between them.
func _snap(why: String) -> void:
	if target == null:
		return
	var v := get_value()
	var want := 1.0 if v >= 0.5 else 0.0
	if absf(v - want) > 0.0005:
		set_value(want)
		if not why.is_empty():
			print("[%s] %s: %s at %.2f, it snaps %s" % [log_tag, _owner_name(), why, v, "ON" if want > 0.5 else "OFF"])


func _on_value(v: float) -> void:
	# Mid-throw values are a finger still rocking it: the state is the end it rests at.
	if v > 0.0005 and v < 0.9995:
		return
	var on := v >= 0.5
	if on == _on:
		return
	_on = on
	_update_icon()
	toggled.emit(on)


func _owner_name() -> String:
	var n: Node = self
	while n != null and not n is RigidBody3D:
		n = n.get_parent()
	return String(n.name) if n != null else String(name)
