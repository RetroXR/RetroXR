## HandGripSolver: where a hand goes on a device, worked out from the device's own shape and controls.
##
## The wrist is found by a small search from a natural start (the thumb, bent as it rests, on the control it lives on):
## it wants its fingertips on their controls, its palm against the shell, nothing inside the shell, and to stay near the
## way the scene's HandLeft / HandRight is turned. The fingers left over then close round the shell until they touch.
##
## Plain numbers in, plain numbers out, so it runs on a worker (HeldDeviceHand asks, and keeps the answer on disk).
## All of it is in the "held frame": the device seen the way the hand holds it, +Y up at the player, -Z away.
class_name HandGripSolver
extends RefCounted

## Bumped when an answer kept on disk would no longer be the one given here.
const VERSION := 15

## How a thing is held.
const PAD := &"pad"          # two hands, thumbs on top, fingers under
const REMOTE := &"remote"    # lies along the palm, thumb on top
const GRIP := &"grip"        # a fist round it: a gun's butt, a Nunchuk
const MOUSE := &"mouse"      # palm down on it
const SHAFT := &"shaft"      # the fist round a joystick's own stick
const PALM := &"palm"        # two hands flat on it: drums
const STYLES: Array[StringName] = [PAD, REMOTE, GRIP, MOUSE, SHAFT, PALM]
## The ways each style may be turned, for a right hand held out to be shaken (a fist: from the scene's own hand):
## [about -Z (palm up), about +Y (fingers inward), about +X (fingers up)].
const LEANS := {PAD: [[28.0, 10.0, 0.0], [50.0, 6.0, 0.0], [4.0, 8.0, 0.0], [18.0, 10.0, -28.0]],
	REMOTE: [[52.0, 24.0, 0.0], [30.0, 14.0, 0.0], [12.0, 8.0, 0.0]], GRIP: [[0.0, 0.0, 0.0], [8.0, 6.0, -14.0], [14.0, 18.0, -30.0]],
	MOUSE: [[-86.0, 0.0, 0.0]], SHAFT: [[0.0, 10.0, 0.0]],
	PALM: [[-86.0, 4.0, 6.0]]}
## What one point of a finger resting on the shell is worth against the search's cost.
const WORTH := 0.9
## The furthest a thumb control is from a gun's trigger (m).
const THUMB_NEAR := 0.075
## How far below a stick's top the middle of the fist is (m).
const SHAFT_HOLD := 0.010
## A stick standing this tall (m) is one a fist goes round.
const TALL := 0.032

var rig: HandRig
var body: HandGripBody
var style := PAD
var left := false
## Of this hand: {id, at, normal, finger, weight}
var mine: Array[Dictionary] = []

var _prior := Transform3D.IDENTITY
var _fingers_open := {}
## The shell without the stick on top of it.
var _handle := AABB()
## Going for a control across the pad: over the middle is where it has to go.
var _reaching := false


## `job`: rig, parts (HandGripBody.of's), controls ([{id, at, normal, kind, slot, height, radius}]), style ("" to
## work it out), anchor (the scene's hand, held frame), home (a control's id, or -1).
## Returns {} when there is nothing to hold, else {style, wrist, rest: {finger: angles}, finger: {id: finger},
## home: {finger: id}, miss: {id: m}, slide: {id: the wrist for a control out of reach}, follow: id of the shaft or -1}.
static func work(job: Dictionary) -> Dictionary:
	var s := HandGripSolver.new()
	s.rig = job["rig"]
	s.left = s.rig.left
	s.body = HandGripBody.of(job["parts"])
	if s.body == null:
		return {}
	var controls: Array = job["controls"]
	var shaft := -1
	var tall := 0.0
	for c: Dictionary in controls:
		if int(c["kind"]) in [HandControls.ROCKER, HandControls.STICK] and float(c["height"]) > TALL:
			shaft = int(c["id"])
			tall = float(c["height"])
	s.style = job.get("style", &"")
	if not STYLES.has(s.style):
		s.style = _style_for(s.body.box, controls)
	if shaft >= 0 and s.style in [PAD, REMOTE] or shaft >= 0 and s.style == GRIP and job.get("style", &"") != GRIP:
		# A joystick: one hand steadies the base with a thumb on the button, the other has the stick.
		if not s.left:
			s.style = SHAFT
		elif s.style == GRIP and s.body.box.size.y - tall < maxf(s.body.box.size.x, s.body.box.size.z) * 1.15:
			# It was the stick that made it tall. (A Channel F's is on top of a handle, which is held in the fist.)
			s.style = PAD
		controls = controls.filter(func(c: Dictionary) -> bool: return (int(c["id"]) == shaft) == (s.style == SHAFT))
	s._share_out(controls, shaft >= 0)
	var home := s._homes(int(job.get("home", -1)))
	s._handle = s.body.box
	s._handle.size.y -= tall
	# Which hold suits a shell is not known beforehand (a pad's wings lie in the palm, a Virtual Boy's stand in the
	# fist), so each is tried, and the one whose fingers close best round it wins.
	var best := {}
	var least := INF
	for lean: Array in LEANS[s.style]:
		s._set_prior(job["anchor"], lean)
		var wrist := s._search(s._start(home), home)
		var got := s._answer(wrist, home, shaft if s.style == SHAFT else -1)
		var score := s._cost(wrist, home, {}) - float(got["hold"]) * WORTH
		got["score"] = score
		if score < least:
			least = score
			best = got
	for id: int in best["slide"]:
		best["slide"][id] = s._shifted(best, id)
	return best


## The wrist for a control its finger cannot reach from the hold: that finger on it, the other ones still at home.
func _shifted(got: Dictionary, id: int) -> Transform3D:
	var from: Transform3D = got["wrist"]
	var along := Transform3D(from.basis, from.origin + (got["slide"][id] as Vector3))
	var finger: StringName = got["finger"][id]
	var home: Dictionary = (got["home"] as Dictionary).duplicate()
	home[finger] = id
	for c in mine:
		c["weight"] = 3.0 if int(c["id"]) == id else (1.0 if home.get(c["finger"], -1) == c["id"] else 0.0)
	var c := _of(id)
	c["finger"] = finger
	_prior = from
	_reaching = true
	var best := along
	var least := INF
	for start: Transform3D in [from, along]:
		var wrist := _search(start, home, 240)
		var cost := _cost(wrist, home, {})
		if cost < least:
			least = cost
			best = wrist
	_reaching = false
	return best


static func _style_for(box: AABB, controls: Array) -> StringName:
	if box.size.x < 0.078 and box.size.y > maxf(box.size.x, box.size.z) * 1.15:
		return GRIP
	if box.size.x < 0.078 and box.size.z > box.size.x * 1.25:
		return REMOTE
	return PAD


## Which controls are this hand's, and which finger of it works each.
func _share_out(controls: Array, whole: bool) -> void:
	for c: Dictionary in controls:
		var at: Vector3 = c["at"]
		var normal: Vector3 = c["normal"]
		var on_top := (normal.y > 0.45 and normal.z > -0.6) or normal.z > 0.6
		if style in [PAD, PALM] and not whole:
			var is_left := at.x < -0.002
			var slot: StringName = c["slot"]
			if slot in [&"stick_l", &"dpad"]:
				is_left = true
			elif slot in [&"stick_r", &"dpad2"]:
				is_left = false
			elif absf(at.x) < 0.006 and not on_top:
				# In the middle underneath (the Nintendo 64's Z): the hand on the middle stick has it.
				is_left = true
			if is_left != left:
				continue
		var finger := HandRig.THUMB if on_top or absf(normal.x) > 0.6 else HandRig.INDEX
		if style == PALM:
			finger = HandRig.MIDDLE
		elif style == MOUSE:
			# The two front fingers: whichever side of the middle the button is, seen by this hand.
			finger = HandRig.INDEX if (at.x < 0.001) != left else HandRig.MIDDLE
		elif int(c["kind"]) == HandControls.TRIGGER:
			finger = HandRig.INDEX
		elif style == SHAFT:
			finger = &""
		mine.append({"id": c["id"], "at": at, "normal": normal, "finger": finger, "weight": 0.0,
			"slot": c["slot"], "kind": c["kind"], "radius": c["radius"]})


## The control each finger lives on, and how much each control counts in the search.
func _homes(asked: int) -> Dictionary:
	var out := {}
	for finger: StringName in [HandRig.THUMB, HandRig.INDEX, HandRig.MIDDLE] if style != GRIP \
			else [HandRig.INDEX, HandRig.THUMB, HandRig.MIDDLE]:
		var its: Array[Dictionary] = mine.filter(func(c: Dictionary) -> bool: return c["finger"] == finger)
		if its.is_empty():
			continue
		var best: Dictionary = {}
		for want: StringName in [&"stick_l", &"dpad", &"dpad2"]:
			for c in its:
				if best.is_empty() and finger == HandRig.THUMB and c["slot"] == want:
					best = c
		if best.is_empty() and style == GRIP and finger == HandRig.THUMB:
			for c in its:
				if best.is_empty() and int(c["kind"]) in [HandControls.ROCKER, HandControls.STICK]:
					best = c   # a gun's own cross
		if best.is_empty() and finger == HandRig.INDEX:
			# A trigger, or the shoulder key straight ahead of where the thumb lives (a Nintendo 64's Z, not its L).
			var thumb := _of(int(out.get(HandRig.THUMB, -1)))
			var least := INF
			for c in its:
				var at: Vector3 = c["at"]
				var far := at.y * (0.3 if style == GRIP else -0.3) - (1.0 if int(c["kind"]) == HandControls.TRIGGER else 0.0)
				if not thumb.is_empty():
					far += absf(at.x - (thumb["at"] as Vector3).x) + 0.3 * at.distance_to(thumb["at"])
				if far < least:
					least = far
					best = c
		if best.is_empty():
			# The face buttons' own middle: caps no bigger than a fingertip, none of the small ones along the center.
			var middle := Vector3.ZERO
			var total := 0.0
			for c in its:
				var w := clampf(float(c["radius"]) / 0.005, 0.2, 1.2) * clampf(absf((c["at"] as Vector3).x) / 0.03, 0.15, 1.0)
				c["share"] = w
				middle += (c["at"] as Vector3) * w
				total += w
			middle /= maxf(total, 1e-6)
			var least := INF
			if style == GRIP and out.has(HandRig.INDEX):
				# Round a butt with a finger on the trigger, the thumb has only what is near that.
				var pull: Vector3 = _of(int(out[HandRig.INDEX]))["at"]
				its = its.filter(func(c: Dictionary) -> bool: return pull.distance_to(c["at"]) < THUMB_NEAR)
				if its.is_empty():
					continue
			for c in its:
				var at: Vector3 = c["at"]
				# Of a ring of four, the near one: a thumb rests on A, Cross, B.
				var far := at.distance_to(middle) / maxf(sqrt(float(c["share"])), 0.2) - at.z * 0.25
				if far < least:
					least = far
					best = c
		for c in its:
			if int(c["id"]) == asked:
				best = c
		for c in its:
			var near := (c["at"] as Vector3).distance_to(best["at"])
			c["weight"] = 1.0 if c == best else (0.4 if near < 0.034 and float(c["radius"]) > 0.0035 else 0.08)
		out[finger] = best["id"]
	return out


func _of(id: int) -> Dictionary:
	for c in mine:
		if int(c["id"]) == id:
			return c
	return {}


func _set_prior(anchor: Transform3D, lean: Array) -> void:
	var side := -1.0 if left else 1.0
	_prior = Transform3D((anchor.basis.orthonormalized() if style == GRIP else Basis.IDENTITY) * Basis(Vector3.UP, deg_to_rad(lean[1]) * side)
		* Basis(Vector3.RIGHT, deg_to_rad(lean[2])) * Basis(Vector3.BACK, -deg_to_rad(lean[0]) * side), anchor.origin)
	for finger in HandRig.WRAPPERS:
		_fingers_open[finger] = rig.inside(finger, [0.0, 4.0, 10.0])
	if style == GRIP and mine.is_empty():
		# A handle with nothing on it for this hand: the palm goes on its side, wherever the scene's own hand floats.
		var into := (_prior.basis * rig.palm_normal).normalized()
		var side_of := _handle.get_center() - into * (into.abs().dot(_handle.size) * 0.5 + 0.004)
		_prior.origin = side_of - _prior.basis * ((rig.palm[1] + rig.palm[3]) * 0.5)


## The wrist with a resting finger already on its home control, or the palm against the shaft.
func _start(home: Dictionary) -> Transform3D:
	for finger: StringName in [HandRig.INDEX, HandRig.THUMB, HandRig.MIDDLE] if style in [GRIP, MOUSE, PALM] \
			else [HandRig.THUMB, HandRig.INDEX]:
		if home.has(finger):
			var pad := rig.pad(finger, HandRig.resting(finger))
			return Transform3D(_prior.basis, (_of(home[finger])["at"] as Vector3) - _prior.basis * pad[0])
	if style == SHAFT and not mine.is_empty():
		var palm := (rig.palm[1] + rig.palm[3]) * 0.5
		var top: Vector3 = mine[0]["at"]
		return Transform3D(_prior.basis, top - Vector3(0.0, SHAFT_HOLD, 0.0) - _prior.basis * (palm + rig.palm_normal * 0.012))
	return _prior


## Coordinate search, the step halved whenever no direction helps.
func _search(from: Transform3D, home: Dictionary, most := 420) -> Transform3D:
	var best := from
	var q := {}
	var least := _cost(best, home, q)
	var slide := 0.012
	var turn := deg_to_rad(11.0)
	var tries := 0
	while slide > 0.0009 and tries < most:
		var helped := false
		for k in 12:
			var way := 1.0 if k % 2 == 0 else -1.0
			var axis := Vector3.ZERO
			axis[(k / 2) % 3] = way
			var next := best
			if k < 6:
				next.origin += axis * slide
			else:
				# About the knuckles, not the wrist: a turn that also carries the fingers away finds nothing.
				var about := best * Vector3(0.0, 0.0, -0.045)
				next = Transform3D(Basis(axis, turn), about) * Transform3D(Basis.IDENTITY, -about) * best
			tries += 1
			var cost := _cost(next, home, q)
			if cost < least - 1e-4:
				least = cost
				best = next.orthonormalized()
				helped = true
		if not helped:
			slide *= 0.5
			turn *= 0.5
	return best


func _cost(wrist: Transform3D, home: Dictionary, q: Dictionary) -> float:
	var total := 0.0
	var inv := wrist.affine_inverse()
	for c in mine:
		var w: float = c["weight"]
		if w < 0.3 or c["finger"] == &"":
			continue
		var target := inv * (c["at"] as Vector3)
		var bent := rig.solve(c["finger"], target, inv.basis * (c["normal"] as Vector3),
			q.get(c["id"], HandRig.resting(c["finger"])), 4)
		q[c["id"]] = bent
		var miss := rig.reach(c["finger"], target, bent) / 0.0014
		total += w * minf(miss * miss, 60.0 + miss)
		if int(c["kind"]) == HandControls.ROCKER and style != GRIP:   # a fist stays round its handle for the thumb's sake
			for arm in _arms(c):
				# From the middle's answer: it is a roll of the thumb away.
				var there := inv * arm
				var rolled := rig.solve(c["finger"], there, inv.basis * (c["normal"] as Vector3), bent, 2)
				var short := rig.reach(c["finger"], there, rolled) / 0.0028
				total += w * minf(short * short, 20.0 + short) * 0.5
		var rest := HandRig.resting(c["finger"])
		for i in bent.size():
			var off := (float(bent[i]) - rest[i]) / 45.0
			# Bent as a hand at rest is: more so round a handle, or a stretched thumb lifts the whole fist off it.
			total += w * (1.2 if style == GRIP else 0.35) * off * off
	for p in rig.palm:
		var d := body.depth(wrist * p) / 0.0022
		total += d * d * 0.6
	for i: int in [0, 1, 3, 5]:
		var g := body.gap(wrist * rig.palm[i], wrist.basis * rig.palm_normal, 0.05) / 0.014
		total += g * g * (1.2 if style in [GRIP, SHAFT] else 0.35)
	if style == PAD and not _reaching and absf(_prior.origin.x) > 0.01 and absf(wrist.origin.x - _prior.origin.x) < 0.09:
		# Each hand on its own side: behind a small pad two hands have to share the room there is.
		for p in rig.palm:
			var over := (APART - (wrist * p).x * (-1.0 if left else 1.0)) / 0.006
			if over > 0.0:
				total += over * over * 0.4
	for finger in HandRig.WRAPPERS:
		if home.has(finger):
			continue
		for p: Array in _fingers_open[finger]:
			var d := body.depth(wrist * (p[0] as Vector3)) / 0.003
			total += d * d * 0.25
	var off_turn := rad_to_deg(wrist.basis.get_rotation_quaternion().angle_to(_prior.basis.get_rotation_quaternion())) / 20.0
	total += off_turn * off_turn
	var off_place := wrist.origin.distance_to(_prior.origin) / 0.07
	return total + off_place * off_place * 0.4


func _answer(wrist: Transform3D, home: Dictionary, follow: int) -> Dictionary:
	var inv := wrist.affine_inverse()
	var rest := {}
	var fingers := {}
	var miss := {}
	var slide := {}
	var bends := {}
	for c in mine:
		var finger: StringName = c["finger"]
		if finger == &"":
			continue
		var target := inv * (c["at"] as Vector3)
		var facing := inv.basis * (c["normal"] as Vector3)
		var bent := rig.solve(finger, target, facing, HandRig.resting(finger), 14)
		var far := rig.reach(finger, target, bent)
		# A key on the side or edge is worked by whichever of the two comes nearer.
		if finger in [HandRig.THUMB, HandRig.INDEX] and far > 0.006 and (c["normal"] as Vector3).y < 0.45 and style != MOUSE and not home.values().has(c["id"]):
			var other := HandRig.INDEX if finger == HandRig.THUMB else HandRig.THUMB
			var with_other := rig.solve(other, target, facing, HandRig.resting(other), 14)
			if rig.reach(other, target, with_other) < far * 0.5:
				finger = other
				bent = with_other
				far = rig.reach(other, target, bent)
		fingers[c["id"]] = finger
		miss[c["id"]] = far
		# At the end of its reach on a cap that is up, a finger is short of it when it is down.
		var down := far
		if int(c["kind"]) == HandControls.CAP and home.get(finger, -1) != c["id"]:
			var sunk := target - facing.normalized() * CAP_TRAVEL
			down = rig.reach(finger, sunk, rig.solve(finger, sunk, facing, bent, 14))
		elif int(c["kind"]) == HandControls.ROCKER and home.get(finger, -1) != c["id"]:
			for arm in _arms(c):
				down = maxf(down, rig.reach(finger, inv * arm, rig.solve(finger, inv * arm, facing, bent, 14)) - ARM_SHORT)
		if far > SLIDE_FROM or down > CAP_SHORT:
			slide[c["id"]] = (c["at"] as Vector3) - wrist * rig.pad(finger, bent)[0]
		if home.get(finger, -1) == c["id"]:
			rest[finger] = bent
		bends[c["id"]] = bent
	# A home the finger cannot get to from the hold that came out is not one: it rests on the nearest it can.
	home = home.duplicate()
	for finger: StringName in home:
		if float(miss[home[finger]]) < 0.008:
			continue
		var least := SLIDE_FROM
		for c in mine:
			if fingers.get(c["id"], &"") == finger and float(miss[c["id"]]) < least:
				least = miss[c["id"]]
				home[finger] = c["id"]
				rest[finger] = bends[c["id"]]
	var hold := 0
	var loose: Array[StringName] = []
	for finger in HandRig.FINGERS:
		if rest.has(finger):
			continue
		rest[finger] = _close(wrist, finger)
		var on := _resting_points(wrist, finger, rest[finger])
		hold += on
		if on == 0 and finger != HandRig.THUMB:
			loose.append(finger)
	# A finger with nothing under it lies beside its neighbor, as far as the shell lets it, or just half closed.
	for finger in loose:
		if not _meets(wrist, finger, LOOSE, 0):
			rest[finger] = LOOSE.duplicate()
		var k := HandRig.FINGERS.find(finger)
		for by: int in [-1, 1, -2, 2]:
			if k + by < 2 or k + by > 4 or loose.has(HandRig.FINGERS[k + by]):
				continue
			var like: Array = (rest[HandRig.FINGERS[k + by]] as Array).duplicate()
			like[0] = 0.0
			if not _meets(wrist, finger, like, 0):
				rest[finger] = like
			break
	return {"hold": hold, "style": style, "wrist": wrist, "rest": rest, "finger": fingers, "home": home, "miss": miss, "slide": slide, "follow": follow}


## A control further than this (m) from where its finger gets to is reached by moving the hand along the shell.
const SLIDE_FROM := 0.0025
## How far down a cap goes (m), and how far short of it there a finger may be.
const CAP_TRAVEL := 0.0025
const CAP_SHORT := 0.0013
## How far short of a cross's arm the thumb may be before the hand moves for it (m).
const ARM_SHORT := 0.002


## The arms of a cross that are hard for this hand: across from it, at the thumb's full stretch, and next to its palm.
func _arms(c: Dictionary) -> Array[Vector3]:
	var up: Vector3 = c["normal"]
	var out: Array[Vector3] = []
	for way: Vector3 in [Vector3.RIGHT if left else Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var along := way - up * way.dot(up)
		if along.length() > 0.5:
			out.append((c["at"] as Vector3) + along.normalized() * float(c["radius"]) * HandControls.ARM)
	return out


## Bend `finger` in from open, joint by joint, until what is on its inside meets the shell.
func _close(wrist: Transform3D, finger: StringName) -> Array:
	if finger == HandRig.THUMB:
		return _close_thumb(wrist)
	var q: Array = [0.0, -10.0, 6.0]
	if _meets(wrist, finger, q, 0):
		return _best_bend(wrist, finger)
	var knuckle := true
	while float(q[2]) < HandRig.FINGER_MAX[2]:
		var next := [0.0, minf(float(q[1]) + 3.0, HandRig.FINGER_MAX[1]) if knuckle else q[1], float(q[2]) + 3.3]
		if not _meets(wrist, finger, next, 0 if knuckle else 1):
			q = next
			continue
		if not knuckle:
			break
		# What met it: further out than the first bone, the bones before it may still have room without the rest.
		var alone := [0.0, q[1], next[2]]
		knuckle = false
		if _meets(wrist, finger, alone, 1):
			while float(q[1]) < HandRig.FINGER_MAX[1] and not _meets(wrist, finger, [0.0, float(q[1]) + 2.0, q[2]], 0):
				q = [0.0, float(q[1]) + 2.0, q[2]]
			break
	# Lying flat under the shell and out past its edge: a finger at rest is not held out straight.
	if float(q[2]) < 24.0:
		return _best_bend(wrist, finger)
	return q


## For a finger the shell is in the way of even when open: the bend that lies on it best and least in it.
func _best_bend(wrist: Transform3D, finger: StringName) -> Array:
	var best := LOOSE
	var most := -INF
	for k in range(-14, 93, 9):
		for m in range(4, 107, 10):
			var q := [0.0, float(k), float(m)]
			var worth := -pow((k - 40.0) / 30.0, 2.0) * 0.7 - pow((m - 50.0) / 24.0, 2.0) * 0.9
			for p: Array in rig.inside(finger, q):
				var at := wrist * (p[0] as Vector3)
				var deep := body.depth(at)
				worth += -deep * 900.0 if deep > 0.0008 else (0.8 if _touching(at) else 0.0)
			if worth > most:
				most = worth
				best = q
	return best.duplicate()


func _close_thumb(wrist: Transform3D) -> Array:
	var q: Array = [0.0, -10.0, 0.0, 4.0]
	for j: int in [0, 1, 2, 3]:
		while float(q[j]) < HandRig.THUMB_REST[j] + 14.0:
			var next := q.duplicate()
			next[j] = float(q[j]) + 3.0
			if _meets(wrist, HandRig.THUMB, next, maxi(j - 1, 0)):
				break
			q = next
	return q


func _meets(wrist: Transform3D, finger: StringName, q: Array, from_joint: int) -> bool:
	for p: Array in rig.inside(finger, q):
		if int(p[1]) < from_joint:
			continue
		var at := wrist * (p[0] as Vector3)
		if body.depth(at) > 0.0006:
			return true
		# On a small pad the two hands meet behind it: each keeps to its own half.
		if style == PAD and absf(wrist.origin.x) > 0.02 and int(p[1]) > 0 and (at.x > -MIDLINE if left else at.x < MIDLINE):
			return true
	return false


## A finger closed on nothing.
const LOOSE := [0.0, 40.0, 52.0]
## The palm's skin stays this far from the middle of a two-handed thing (m).
const APART := 0.012
## How near the middle of a two-handed thing a finger may come (m).
const MIDLINE := 0.004


## How many points of the finger's inside lie on the shell.
func _resting_points(wrist: Transform3D, finger: StringName, q: Array) -> int:
	var on := 0
	for p: Array in rig.inside(finger, q):
		var at := wrist * (p[0] as Vector3)
		if _touching(at):
			on += 1
	return on


func _touching(at: Vector3) -> bool:
	for way: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK]:
		if body.depth(at + way * NEAR) > 0.0:
			return true
	return false


## A finger this near the shell rests on it (m).
const NEAR := 0.0045
