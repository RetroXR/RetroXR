## HandheldTouchPad — one flat touch surface on a handheld, feeding one pointer.
##
## The dual-screen handhelds keep their bottom screen's touch inside their model
## (dual_screen_handheld_model.gd); this is the same behaviour as a node of its own,
## so a machine with SEVERAL surfaces — the PS Vita's screen and its rear touchpad —
## places one per surface: the laser / desktop reticle through pointer_event, a
## fingertip that comes onto the surface (TouchSmoother, TouchFeel's distances and
## haptic, PokeTip's contact disc), and a hand that is HOLDING the device never
## counts, as on the DS.
##
## Frame: the Area3D's origin is the middle of the surface, local X across it and
## local Z down it, in the order the core reads them (u = X, v = Z). `facing` says
## which side of local Y is the touchable face: +1 a screen (out of the front), -1
## a pad on the back. A fingertip counts only on that side, so a finger on the
## screen never touches the pad behind it through the shell. The rear pad is NOT
## turned round: the Vita reports its rear touches in the front's orientation
## (right as seen from the front is right), which an unturned frame gives for free.
##
## Touches go to the host's feed_touch_point(port, index, uv, pressed): this pad's
## own pointer index, which nothing else writes (RetroSystem).
class_name HandheldTouchPad
extends Area3D

## The surface, metres: x across, y down (local Z).
@export var pad_size := Vector2(0.1, 0.06)
## +1: touched from local +Y (a screen); -1: from local -Y (a pad on the back).
@export var facing := 1.0
## The host pointer this surface's fingertip and laser touches go to.
@export var port := 0
@export var index := 0
## How the surface names itself in the log ("front", "rear").
@export var label := "touch"

## A fingertip may stand this far past the face INTO the shell and still touch it
## (a hand tracker's tip sinks a little), metres.
const SINK := 0.002
## And this far past the surface's edges.
const EDGE_SLACK := 0.005
## Lift-off is farther than touch-down, so a tip hovering at the threshold does
## not flicker (the DS's ratio).
const RELEASE_SCALE := 1.6
## Touch-down distance when the machine has set none, metres (the DS's 10 mm).
const DEFAULT_TOUCH := 0.010

## The RetroSystem (feed_touch_point, its TouchFeel settings) and the model (which
## hands hold the device: is_holding_hand). Set by the model.
var host: Node = null
var model: Node = null
## The hands that can poke, set by the model once the tree has them.
var controllers: Array[XRController3D] = []

var _pointer_down := false
## Where the reticle / laser last touched, surface-local: a lift (TouchLift) lets go there.
var _pointer_last := Vector2.ZERO
var _ctrl: XRController3D = null
var _smoother := TouchSmoother.new()


## The touch and lift-off distances this surface uses unless the machine sets its
## own (TouchFeel), in mm.
func defaults_mm() -> Vector2:
	return Vector2(DEFAULT_TOUCH, DEFAULT_TOUCH * RELEASE_SCALE) * 1000.0


## Desktop reticle / VR laser events, through InteractionResolver (which finds
## the nearest node up the tree with a pointer_event; this one).
func pointer_event(event: XRToolsPointerEvent) -> void:
	var hovers := TouchFeel.pointer_hovers(host, model)
	if hovers and TouchLift.held():
		lift_pointer()
		return
	match event.event_type:
		XRToolsPointerEvent.Type.PRESSED:
			_pointer_down = true
			_pointer_last = _local_of(event.position)
			_send_world(event.position, true)
			_log_touch("laser down", _local_of(event.position))
		XRToolsPointerEvent.Type.MOVED:
			if _pointer_down:
				_pointer_last = _local_of(event.position)
				_send_world(event.position, true)
			elif hovers:
				# Over the glass with nothing pressed: the cursor follows (TouchFeel.POINTER_HOVER).
				send_local(index, clamped_local(event.position), false)
		XRToolsPointerEvent.Type.RELEASED, XRToolsPointerEvent.Type.EXITED:
			if _pointer_down:
				_pointer_down = false
				_send_world(event.position, false)
				_log_touch("laser up", _local_of(event.position))


## A fingertip coming onto the surface touches it; leaving lets go. The model calls
## this every frame. A hand holding the device is passed over.
func process_fingertips(delta: float) -> void:
	if _pointer_down:
		if TouchLift.held() and TouchFeel.pointer_hovers(host, model):
			lift_pointer()   # Alt with the button held still: no pointer event comes
		return
	var d := TouchFeel.distances_m(host, defaults_mm())
	if _ctrl != null:
		if not is_instance_valid(_ctrl) or not _ctrl.get_is_active() or _holding(_ctrl) \
				or not _tip_on(PokeTip.tip_of(_ctrl), d.y, EDGE_SLACK * RELEASE_SCALE):
			var last := _ctrl
			_ctrl = null
			if is_instance_valid(last):
				# The last in-window point, frozen: wherever the finger is now is off
				# the surface by definition, and clamping it would end every touch in
				# a small swipe to the border.
				send_local(index, _smoother.current(), false)
				_log_touch("finger up", _smoother.current())
			_smoother.reset()
		else:
			var tip := PokeTip.tip_of(_ctrl)
			var local := to_local(tip)
			var p: Vector2 = _smoother.point(Vector2(local.x, local.z), _tip_on(tip, d.x, EDGE_SLACK), delta)
			send_local(index, p, true)
			claim_contact(_ctrl, p)
			return
	for ctrl: XRController3D in controllers:
		if ctrl != null and is_instance_valid(ctrl) and ctrl.get_is_active() and not _holding(ctrl) \
				and _tip_on(PokeTip.tip_of(ctrl), d.x, EDGE_SLACK):
			_ctrl = ctrl
			TouchFeel.pulse(ctrl, host)
			var local := to_local(PokeTip.tip_of(ctrl))
			var p := Vector2(local.x, local.z)
			_smoother.begin(p)
			send_local(index, p, true)
			claim_contact(ctrl, p)
			_log_touch("finger down", p)
			return


## For the desktop hand (DesktopPickup._pose_on_touch_surface): which way the touchable face looks, and whether
## the machine's desktop pointer hovers over it (TouchFeel.pointer_hovers).
func touch_surface_normal() -> Vector3:
	return global_basis.y.normalized() * facing


func touch_surface_hovers() -> bool:
	return TouchFeel.pointer_hovers(host, model)


## The reticle / laser off the surface (TouchLift): let go where it last touched. Up until its next press.
func lift_pointer() -> void:
	if not _pointer_down:
		return
	_pointer_down = false
	send_local(index, _pointer_last, false)
	_log_touch("laser lifted (%s held)" % TouchLift.ACTION, _pointer_last)


## Let go of whatever this surface is holding down (power off, the model freed).
func release_all() -> void:
	if _ctrl != null:
		send_local(index, _smoother.current(), false)
		_ctrl = null
		_smoother.reset()
	if _pointer_down:
		_pointer_down = false
		send_local(index, Vector2.ZERO, false)


## A point in the surface's plane (metres, local x and z) as one finger on
## pointer `idx` of this surface's port, clamped to the surface.
func send_local(idx: int, p: Vector2, pressed: bool) -> void:
	if host == null or not host.has_method("feed_touch_point"):
		return
	host.feed_touch_point(port, idx, uv_of(p), pressed)


## Surface-local point -> 0..1 across and down it.
func uv_of(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x / pad_size.x + 0.5, 0.0, 1.0), clampf(p.y / pad_size.y + 0.5, 0.0, 1.0))


## A world point's place in the surface's plane, clamped to the surface.
func clamped_local(world: Vector3) -> Vector2:
	var l := to_local(world)
	var half := pad_size * 0.5
	return Vector2(clampf(l.x, -half.x, half.x), clampf(l.z, -half.y, half.y))


## Put the visible fingertip on the surface at the point the core is told about.
func claim_contact(ctrl: XRController3D, p: Vector2) -> void:
	var half := pad_size * 0.5
	var q := Vector3(clampf(p.x, -half.x, half.x), 0.0, clampf(p.y, -half.y, half.y))
	PokeTip.set_contact(ctrl, global_transform * q,
		global_transform.basis.y.normalized() * facing, PokeTip.CONTACT_ENGAGED)


## Within `glass` of the face on its touchable side (or SINK into it), and within
## the surface's edges plus `edge`.
func _tip_on(world: Vector3, glass: float, edge: float) -> bool:
	var l := to_local(world)
	var out := l.y * facing
	return out >= -SINK and out <= glass \
		and absf(l.x) <= pad_size.x * 0.5 + edge \
		and absf(l.z) <= pad_size.y * 0.5 + edge


func _holding(ctrl: XRController3D) -> bool:
	return model != null and model.has_method("is_holding_hand") and bool(model.call("is_holding_hand", ctrl))


func _local_of(world: Vector3) -> Vector2:
	var l := to_local(world)
	return Vector2(l.x, l.z)


func _send_world(world: Vector3, pressed: bool) -> void:
	send_local(index, _local_of(world), pressed)


func _log_touch(what: String, p: Vector2) -> void:
	var uv := uv_of(p)
	print("[Touch] %s %s: port %d index %d at (%.2f, %.2f)" % [label, what, port, index, uv.x, uv.y])
