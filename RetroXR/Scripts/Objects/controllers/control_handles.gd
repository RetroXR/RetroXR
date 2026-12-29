## ControlHandles -- the parts of a controller a hand takes hold of and moves: a stick, a wheel, a knob, a crank, a
## trackball. ControlPoke is the same for the ones a fingertip presses.
##
## The controller lies on a table (or in the other hand) and the free hand works it, as ArcadePanelHands does a cabinet's
## panel; the numbers they share are its. A hand that holds a thing takes nothing (PokeTip.is_poking).
##
##   stick  leans as the hand goes, from where it was taken; springs back.
##   wheel  turns about its axle with the hand, to its lock; springs back.
##   knob   turns with the twist of the hand (too small to be led round by its rim); stays.
##   crank  is led round by one of its knobs; stays.
##   ball   rolls under a fingertip on it, no trigger, and runs on for a moment.
##   roller is a ball that turns about its axle only.
##
## A small part is taken with the TRIGGER. One a fist closes round (`squeeze`) is taken with the GRIP, which leaves that
## hand's trigger and thumb for the buttons on it; the controller is then not picked up there (`refuses_pickup`).
## The feel is estimated: no headset has tried these numbers.
class_name ControlHandles
extends RefCounted

const ON := 0.6
const OFF := 0.4
## The least the hand goes for a full lean: a short stick's own travel is too little to steer by.
const MIN_THROW := 0.03
## The tip within this of a part takes it; its laser goes off a little before.
const REACH := 0.045
const REACH_SCALE := 1.5
const LET_GO := 0.35
const NEAR := 0.6
## A fingertip this far off a ball still rolls it.
const BALL_SKIN := 0.012
## What is left of a ball's run after a second.
const BALL_RUN := 0.02
const SPRING := 18.0
const HAPTIC_KEY := &"control_handles"


class Handle:
	var kind := &"stick"
	var node: Node3D
	var rest: Transform3D
	## Which hand input takes it: false the trigger, true the grip.
	var squeeze := false
	## Where it is taken, in the node's frame: two ends of a shaft, a crank's knobs, or the middle (with `ring` a rim's radius).
	var points := PackedVector3Array([Vector3.ZERO])
	var ring := 0.0
	var radius := 0.0
	## A stick's forward, and what the others turn about (toward whoever uses it): in the parent's frame.
	var axis := Vector3.FORWARD
	var limit := 0.0           # a stick's full lean, or a wheel's lock, rad
	var low := -INF            # a knob's ends, rad
	var high := INF
	## -1..1, x right and y toward the player.
	var lean := Vector2.ZERO
	## Clockwise as the player sees it, rad; and how far it went this frame.
	var angle := 0.0
	var turned := 0.0
	## A ball's surface travel this frame, m: x right, y toward the player.
	var roll := Vector2.ZERO
	var _run := Vector2.ZERO
	var _ball := Basis.IDENTITY
	## Controller id -> {ctrl, at, from, lean, basis}.
	var hands := {}

	## Whether a fingertip moves it by going over it, with nothing squeezed.
	func rubbed() -> bool:
		return kind == &"ball" or kind == &"roller"

	func held() -> bool:
		return not hands.is_empty()

	func frame() -> Transform3D:
		return (node.get_parent() as Node3D).global_transform

	func distance(tip: Vector3) -> float:
		var p := node.global_transform.affine_inverse() * tip
		if ring > 0.0:
			var a: Vector3 = (rest.basis.inverse() * axis).normalized()
			var up := a * p.dot(a)
			return ((p - up).normalized() * ring + points[0]).distance_to(p)
		if kind == &"stick" and points.size() == 2:
			return Geometry3D.get_closest_point_to_segment(p, points[0], points[1]).distance_to(p)
		var best := INF
		for q in points:
			best = minf(best, p.distance_to(q))
		return maxf(0.0, best - radius)

	func throw() -> float:
		return maxf(ControlHandles.MIN_THROW, sin(limit) * points[-1].length())

	func begin(ctrl: Node3D, tip: Vector3) -> void:
		var at := frame().affine_inverse() * tip
		hands[ctrl.get_instance_id()] = {"ctrl": ctrl, "at": at, "from": at, "lean": lean, "basis": _hand(ctrl)}

	func _hand(ctrl: Node3D) -> Basis:
		return frame().basis.orthonormalized().inverse() * ctrl.global_transform.basis.orthonormalized()

	func drag() -> void:
		var inv := frame().affine_inverse()
		if kind == &"stick":
			var h: Dictionary = hands.values()[0]
			var d := inv * PokeTip.tip_of(h["ctrl"]) - (h["from"] as Vector3)
			var right := axis.cross(Vector3.UP)
			lean = ((h["lean"] as Vector2) + Vector2(d.dot(right), -d.dot(axis)) / throw()).limit_length(1.0)
			return
		var sum := 0.0
		for h: Dictionary in hands.values():
			if kind == &"knob":
				var now := _hand(h["ctrl"])
				var q := (now * (h["basis"] as Basis).inverse()).get_rotation_quaternion()
				sum -= wrapf(2.0 * atan2(Vector3(q.x, q.y, q.z).dot(axis), q.w), -PI, PI)
				h["basis"] = now
			else:
				var at := inv * PokeTip.tip_of(h["ctrl"])
				sum -= wrapf(_around(at) - _around(h["at"]), -PI, PI)
				h["at"] = at
		turn(sum / hands.size())

	## The angle about the axis of a point in the parent's frame, counterclockwise seen from the axis's end.
	func _around(p: Vector3) -> float:
		var e1 := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
		var d := p - rest.origin
		return atan2(d.dot(axis.cross(e1)), d.dot(e1))

	func turn(by: float) -> void:
		var was := angle
		angle = clampf(angle + by, low, high)
		turned += angle - was

	func push(ctrl: Node3D, tip: Vector3) -> void:
		var id := ctrl.get_instance_id()
		var at := frame().affine_inverse() * tip
		if hands.has(id):
			var d := at - (hands[id]["at"] as Vector3)
			var n := (at - rest.origin).normalized()
			d -= n * d.dot(n)
			if kind == &"roller":
				roll.x -= d.dot(axis.cross(n))
			else:
				roll += Vector2(d.x, d.z)
		hands[id] = {"ctrl": ctrl, "at": at}

	## Turn the part to how it stands. `extra` is a lean from elsewhere (a thumbstick), when no hand is on it.
	func pose(extra: Vector2, weight: float) -> void:
		if kind == &"stick":
			var to := lean if held() else extra
			var right := axis.cross(Vector3.UP).normalized()
			var by := right * to.x - axis * to.y
			var tip := Basis.IDENTITY if by.length() < 0.001 else Basis(Vector3.UP.cross(by).normalized(), by.length() * limit)
			node.transform = node.transform.interpolate_with(Transform3D(tip * rest.basis, rest.origin), weight)
		elif kind == &"ball":
			if roll != Vector2.ZERO:
				_ball = (Basis(Vector3(roll.y, 0.0, -roll.x).normalized(), roll.length() / radius) * _ball).orthonormalized()
				node.transform = Transform3D(_ball * rest.basis, rest.origin)
		else:
			node.transform = Transform3D(Basis(axis, -angle) * rest.basis, rest.origin)


var handles: Array[Handle] = []

var _owner: Node3D
var _hands: Array[Node3D] = []
var _rig: Dictionary = {}
var _retry := 0
var _was := {}          # controller id -> [trigger, grip] last frame
var _block := VrPointerBlock.new()
var _blocked := {}
var _outlines := {}


func _init(owner: Node3D) -> void:
	_owner = owner


## The hands to ask instead of the rig's: a suite's or a probe's.
func set_controllers(controllers: Array[Node3D]) -> void:
	_hands = controllers


func holding() -> bool:
	return handles.any(func(h: Handle) -> bool: return not h.rubbed() and h.held())


## Before the owner reads its handles: move them by the hands on them.
func step(delta: float) -> void:
	for h in handles:
		h.turned = 0.0
		h.roll = Vector2.ZERO
		if h.rubbed():
			for id: int in h.hands.keys():
				if not is_instance_valid(h.hands[id]["ctrl"]):
					h.hands.erase(id)
	for ctrl in _near():
		_hand(ctrl)
	for h in handles:
		if h.rubbed():
			if h.held():
				h._run = h.roll / maxf(delta, 0.001)
			else:
				h._run *= pow(BALL_RUN, delta)
				h.roll = h._run * delta if h._run.length() > 0.01 else Vector2.ZERO
			if h.kind == &"roller":
				h.turn(h.roll.x / h.radius)
		elif h.held():
			h.drag()
		else:
			var back := clampf(SPRING * delta, 0.0, 1.0)
			h.lean = h.lean.lerp(Vector2.ZERO, back)


func _near() -> Array[Node3D]:
	if _hands.is_empty() and _rig.is_empty() and _owner.is_inside_tree():
		_retry -= 1
		if _retry < 0:
			_retry = 60
			_rig = PadInputShared.find_rig(_owner.get_tree())
			if _rig["left"] == null and _rig["right"] == null:
				_rig = {}
			else:
				for side: String in ["left", "right"]:
					if _rig[side] != null:
						_hands.append(_rig[side])
	var out: Array[Node3D] = []
	for ctrl in _hands:
		if not is_instance_valid(ctrl):
			continue
		var live := _live(ctrl) and PokeTip.tip_of(ctrl).distance_to(_owner.global_position) < NEAR
		if live:
			out.append(ctrl)
		else:
			_leave(ctrl)
	return out


func _live(ctrl: Node3D) -> bool:
	return PokeTip.is_poking(ctrl) and not (ctrl is XRController3D and not (ctrl as XRController3D).get_is_active())


func _pull(ctrl: Node3D, action: String) -> float:
	return float(ctrl.call("get_float", action))


func _hand(ctrl: Node3D) -> void:
	var id := ctrl.get_instance_id()
	var tip := PokeTip.tip_of(ctrl)
	var before: Array = _was.get(id, [1.0, 1.0])
	var now := [_pull(ctrl, "trigger"), _pull(ctrl, "grip")]
	_was[id] = now
	var mine := held_by(ctrl)
	if mine != null:
		if now[int(mine.squeeze)] < OFF or mine.distance(tip) > LET_GO:
			mine.hands.erase(id)
			_click(ctrl, false)
			if not mine.held():
				_outline(mine, false)
		else:
			PokeTip.engage(ctrl)
		return
	var best: Handle = null
	var best_d := REACH * REACH_SCALE
	for h in handles:
		if h.rubbed():
			if h.distance(tip) < BALL_SKIN:
				h.push(ctrl, tip)
				best = h
				best_d = 0.0
			else:
				h.hands.erase(id)
			continue
		if h.held() and h.kind != &"wheel":
			continue
		var d := h.distance(tip)
		if d < best_d:
			best = h
			best_d = d
	for h in handles:
		_outline(h, h == best and not h.rubbed())
	_set_laser(ctrl, best != null)
	if best == null:
		return
	PokeTip.engage(ctrl)
	var which := int(best.squeeze)
	if not best.rubbed() and best_d < REACH and before[which] < ON and now[which] >= ON:
		best.begin(ctrl, tip)
		_click(ctrl, true)


func held_by(ctrl: Node3D) -> Handle:
	for h in handles:
		if not h.rubbed() and h.hands.has(ctrl.get_instance_id()):
			return h
	return null


## A hand's own grip on the controller where a squeeze takes one of its parts instead.
func refuses_pickup(ctrl: Node3D) -> bool:
	if ctrl == null or not _live(ctrl):
		return false
	var tip := PokeTip.tip_of(ctrl)
	return handles.any(func(h: Handle) -> bool: return h.squeeze and h.distance(tip) < REACH)


func _leave(ctrl: Node3D) -> void:
	var id := ctrl.get_instance_id()
	_was.erase(id)
	for h in handles:
		if h.hands.erase(id):
			_outline(h, false)
	_set_laser(ctrl, false)


func release_all() -> void:
	for ctrl in _hands:
		if is_instance_valid(ctrl):
			_leave(ctrl)
	_block.release(_rig.get("left"), _rig.get("right"))
	_blocked.clear()


func _set_laser(ctrl: Node3D, off: bool) -> void:
	if off == _blocked.has(ctrl.get_instance_id()) or not ctrl is XRController3D:
		return
	_block.set_block(ctrl as XRController3D, off)
	if off:
		_blocked[ctrl.get_instance_id()] = true
	else:
		_blocked.erase(ctrl.get_instance_id())


func _outline(h: Handle, on: bool) -> void:
	var line := _outlines.get(h) as WidgetOutline
	if line == null:
		var mesh := ControlPoke._contact_mesh(h.node) if on else null
		if mesh == null:
			return
		line = WidgetOutline.attach(_owner)
		line.set_source(mesh)
		line.set_color(WidgetOutline.SELECT_COLOR)
		_outlines[h] = line
	line.sync(on)


func _click(ctrl: Node3D, down: bool) -> void:
	if ctrl is XRController3D:
		Haptics.click(ctrl as XRController3D, down, HAPTIC_KEY)
