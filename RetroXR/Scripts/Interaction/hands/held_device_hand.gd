## HeldDeviceHand: the hand drawn on a held controller (OPTIONS > "Hands on Game Controllers"), fitted to that
## controller and working its controls.
##
## The scene's HandLeft / HandRight say where a REAL hand grips the thing (GripAnchor); they are a stock pose beside it.
## This one is fitted: HandGripSolver works out the wrist and the fingers from the shell and the caps, once per device,
## on a worker, and keeps the answer in `user://`. Until it is there the scene's own hand shows. From then on a finger
## goes wherever the control it works goes: a cap that sinks, a rocker's arm, a stick, a trigger, each read off the model
## (HandControls), so whatever moves it, a button, netplay or a mod's own code, moves the finger too.
##
## A device needs nothing for this. One that wants a say answers `_hand_grip() -> Dictionary` (docs/modding.md):
##   "style"     "pad", "remote", "grip", "mouse", "palm" or "shaft" (HandGripSolver), instead of what its shape suggests
##   "home"      the name of the control the thumb rests on, or [left hand's, right hand's]
##   "controls"  more controls: [{"node": Node3D, "rest": Transform3D, "dir": Vector3, "kind": "cap" | "rocker" | "stick" | "trigger"}]
##   "skip"      true to keep the scene's own hands
class_name HeldDeviceHand
extends Node3D

const CACHE := "user://device_hands"
## Seconds a finger takes from one control to the next.
const CROSS := 0.07
## A step along with a moving control that leaves the fingertip this far off (m) is not enough.
const SHORT := 0.0015
## A finger that would miss its control by more than this (m) at rest stays where it is and leaves it alone.
const TOO_FAR := 0.1
## The hand moves along the shell to a control out of its finger's reach, in about this many seconds, and goes back when
## it has not been used for a while.
const SLIDE := 0.09
const SLID_BACK := 1200
## Two controls nearer than this (m) are pressed with the one thumb laid over both.
const BOTH := 0.026
const KINDS := {"cap": HandControls.CAP, "rocker": HandControls.ROCKER, "stick": HandControls.STICK, "trigger": HandControls.TRIGGER}

static var _rigs: Array[HandRig] = [null, null]
## Answers by key, for the session.
static var _known := {}
## Off in a suite, which must see the solver at work and not an answer from an earlier run.
static var keep_on_disk := true

var left := false
## HandGripSolver.work's answer, {} until there is one.
var fit := {}
var controls: Array[Dictionary] = []

var _device: Node3D = null
var _anchor: Node3D = null
var _hand: Node3D = null
var _skeleton: Skeleton3D = null
var _rig: HandRig = null
var _on := false
var _asked := ""
var _solved_for := Transform3D.IDENTITY
## Held frame -> device frame: a quarter-turn frame, the scene's hand's own.
var _frame := Transform3D.IDENTITY
## finger -> {"on": control id, "q": angles, "from": angles left, "t": 0..1}
var _fingers := {}
## Where the wrist is now (held frame), and where it would be but for the shaft it follows.
var _wrist := Transform3D.IDENTITY
var _slid := Transform3D.IDENTITY
## [control reached by moving the hand, or -1; when it was last in use (ms)]
var _slid_for := [-1, 0]
## control id -> when it was last taken up (ticks), while in use.
var _used := {}
var _seen: Array[Transform3D] = []


## Show (or make, then show) this hand on `device`, whose own is `anchor`.
static func show_on(device: Node3D, anchor: Node3D, is_left: bool) -> HeldDeviceHand:
	var title := NodePath("FittedHandLeft" if is_left else "FittedHandRight")
	var made := device.get_node_or_null(title) as HeldDeviceHand
	if made == null:
		made = HeldDeviceHand.new()
		made.name = str(title)
		made.left = is_left
		made._device = device
		made._anchor = anchor
		device.add_child(made)
	made._on = true
	made.set_process(true)
	made.visible = true
	made._gather()
	return made


## Where the hand of `device` grips it: the scene's own HandLeft / HandRight, else (one that answers `_hand_grip`, and has
## no such nodes: a Super Scope) its GrabPoint, which is where a held thing's hand is. Null when it has neither.
static func anchor_of(device: Node3D, is_left: bool) -> Node3D:
	var side := "Left" if is_left else "Right"
	var own := device.get_node_or_null(NodePath("Hand" + side)) as Node3D
	if own != null:
		return own
	var made := device.get_node_or_null(NodePath("HandAnchor" + side)) as Node3D
	var grab := device.get_node_or_null(^"GrabPoint") as Node3D
	if grab == null or not device.has_method(&"_hand_grip"):
		return made
	if made == null:
		made = Node3D.new()
		made.name = "HandAnchor" + side
		device.add_child(made)
	made.transform = grab.transform
	return made


func put_away() -> void:
	_on = false
	visible = false
	if is_instance_valid(_anchor):
		_anchor.visible = false
	set_process(false)


static func rig_of(is_left: bool) -> HandRig:
	var side := 0 if is_left else 1
	if _rigs[side] == null:
		var hand := HeldToolHand.make_hand(is_left)
		_rigs[side] = HandRig.of(hand, is_left)
		hand.free()
	return _rigs[side]


## Read the device again (a mod may have dressed it since) and ask for a fit, unless that very one is worn already.
func _gather() -> void:
	_solved_for = _anchor.transform
	_frame = Transform3D(_quarter_turns(_anchor.basis), Vector3.ZERO)
	_rig = rig_of(left)
	var wish: Dictionary = _device.call(&"_hand_grip") if _device.has_method(&"_hand_grip") else {}
	if wish.get("skip", false):
		controls = []
		_keep_authored("it asks for its own hands")
		return
	controls = HandControls.of(_device)
	for extra: Variant in wish.get("controls", []):
		if extra is Dictionary and extra.get("node") is Node3D:
			HandControls._add(controls, _device, extra["node"], extra.get("rest", (extra["node"] as Node3D).transform),
				extra.get("dir", Vector3.DOWN), KINDS.get(str(extra.get("kind", "cap")), HandControls.CAP))
	if controls.is_empty():
		_keep_authored("nothing on it moves")
		return
	var home: Variant = wish.get("home", "")
	if home is Array:
		home = home[0 if left else 1] if (home as Array).size() == 2 else ""
	var home_id := -1
	var to_held := _frame.affine_inverse()
	var told: Array[Dictionary] = []
	for i in controls.size():
		var e := controls[i]
		var at := HandControls.at_rest(_device, e)
		if e["name"] == str(home):
			home_id = i
		told.append({"id": i, "at": to_held * at[0], "normal": (to_held.basis * at[1]).normalized(), "kind": e["kind"],
			"slot": e["slot"], "height": e["height"], "radius": e["radius"]})
	var parts := _shell(to_held)
	var job := {"rig": _rig, "parts": parts, "controls": told, "style": StringName(str(wish.get("style", ""))),
		"anchor": to_held * _anchor.transform, "home": home_id}
	var key := _key_of(job)
	if key == _asked and not fit.is_empty():
		_anchor.visible = false
		return
	_asked = key
	fit = {}
	_anchor.visible = true
	if _known.has(key):
		_wear(key, _known[key])
		return
	var kept := _read(key)
	if not kept.is_empty():
		_known[key] = kept
		_wear(key, kept)
		return
	var began := Time.get_ticks_msec()
	var me: WeakRef = weakref(self)
	var what := str(_device.name)
	BackgroundTask.start(func() -> void:
		var got := HandGripSolver.work(job)
		HeldDeviceHand._solved.call_deferred(me, key, got, what, Time.get_ticks_msec() - began), false, "hand grip for %s" % what)


static func _solved(me: WeakRef, key: String, got: Dictionary, what: String, took: int) -> void:
	_known[key] = got
	if got.is_empty():
		push_warning("[Hands] %s: no solid shell to fit a hand to, the scene's own hand stays" % what)
	else:
		var worst := 0.0
		for id: int in got["miss"]:
			if got["home"].values().has(id):
				worst = maxf(worst, got["miss"][id])
		print("[Hands] %s: fitted as \"%s\" in %d ms, %d controls, resting fingers within %.1f mm" % [what, got["style"], took,
			(got["finger"] as Dictionary).size(), worst * 1000.0])
		_write(key, got)
	var hand := me.get_ref() as HeldDeviceHand
	if hand != null:
		hand._wear(key, got)


func _keep_authored(why: String) -> void:
	if _asked != why:
		print("[Hands] %s: the scene's own %s hand (%s)" % [_device.name, "left" if left else "right", why])
	_asked = why
	fit = {}
	if _hand != null:
		_hand.visible = false
	_anchor.visible = _on


func _wear(key: String, got: Dictionary) -> void:
	if key != _asked or got.is_empty():
		return
	fit = got
	if _hand == null:
		_hand = HeldToolHand.make_hand(left)
		_hand.name = "Hand"
		add_child(_hand)
		_skeleton = _hand.find_child("Skeleton3D", true, false) as Skeleton3D
	_hand.visible = true
	_anchor.visible = false
	_wrist = fit["wrist"]
	_slid = _wrist
	_slid_for = [-1, 0]
	_hand.transform = _frame * _wrist
	_fingers.clear()
	_used.clear()
	_seen.clear()
	for finger in HandRig.FINGERS:
		var q: Array = fit["rest"][finger]
		_fingers[finger] = {"on": int(fit["home"].get(finger, -1)), "q": q, "from": q, "t": 1.0}
		_pose(finger, q)
	_process(0.0)


func _process(delta: float) -> void:
	if not _on or not is_instance_valid(_device) or not is_instance_valid(_anchor):
		return
	if not _anchor.transform.is_equal_approx(_solved_for):
		# A Wii Remote turned on its side is another thing to hold.
		_gather()
	if fit.is_empty():
		return
	var moved := _look()
	if fit.is_empty():
		return
	moved = _carry(delta) or moved
	for finger: StringName in _fingers:
		if moved or float(_fingers[finger]["t"]) < 1.0 or not _fingers[finger].get("still", false):
			_follow(finger, delta)


## Move the whole hand where its controls take it: with the stick a fist is round, or along the shell to a control its
## finger cannot reach from here. True when it moved.
func _carry(delta: float) -> bool:
	var slide: Dictionary = fit["slide"]
	var newest := -1
	for i: int in _used:
		if float(fit["miss"].get(i, INF)) < TOO_FAR and int(_used[i]) > newest:
			newest = _used[i]
			# One within reach does not call the hand back while the one it moved for is still down.
			if slide.has(i):
				_slid_for = [i, Time.get_ticks_msec()]
			elif not _used.has(_slid_for[0]):
				_slid_for = [-1, 0]
	if int(_slid_for[0]) >= 0 and Time.get_ticks_msec() - int(_slid_for[1]) > SLID_BACK:
		var finger: StringName = fit["finger"][_slid_for[0]]
		if int(_fingers[finger]["on"]) == int(_slid_for[0]):
			_rest_on(finger, int(fit["home"].get(finger, -1)))
		_slid_for = [-1, 0]
	var goal: Transform3D = slide.get(_slid_for[0], fit["wrist"])
	if _slid != goal:
		_slid = _slid.interpolate_with(goal, 1.0 - exp(-delta / (SLIDE * 0.4)))
		if _slid.origin.distance_to(goal.origin) < 0.0001 and _slid.basis.is_equal_approx(goal.basis):
			_slid = goal
	var at := _slid
	var follow := int(fit["follow"])
	if follow >= 0:
		var e := controls[follow]
		var node: Node3D = e["node"]
		var parent := _frame.affine_inverse() * _device.global_transform.affine_inverse() * (node.get_parent() as Node3D).global_transform
		at = parent * node.transform * (e["rest"] as Transform3D).affine_inverse() * parent.affine_inverse() * at
	if at.is_equal_approx(_wrist):
		return false
	_wrist = at.orthonormalized()
	_hand.transform = _frame * _wrist
	return true


func _rest_on(finger: StringName, id: int) -> void:
	var f: Dictionary = _fingers[finger]
	f["on"] = id
	f["from"] = f["q"]
	f["t"] = 0.0


## Note what has moved since last time and which controls are in use. False when nothing has.
func _look() -> bool:
	var fresh := _seen.size() != controls.size()
	if fresh:
		_seen.resize(controls.size())
	var any := fresh
	for i in controls.size():
		var e := controls[i]
		if not is_instance_valid(e["node"]):
			print("[Hands] %s: a control is gone, fitting the hand again" % _device.name)
			_asked = ""
			_gather()
			return false
		var now := (e["node"] as Node3D).transform
		if not fresh and now == _seen[i]:
			continue
		_seen[i] = now
		any = true
		if HandControls.in_use(e) and not _touched_by_another(e):
			if not _used.has(i):
				_used[i] = Time.get_ticks_usec()
		else:
			_used.erase(i)
	return any


## A cap a free hand's fingertip has down (ControlPoke) is not this hand's doing.
func _touched_by_another(e: Dictionary) -> bool:
	var poke := _device.get(&"_poke") as ControlPoke
	return poke != null and poke.is_poked(e["node"])


func _follow(finger: StringName, delta: float) -> void:
	var f: Dictionary = _fingers[finger]
	var works: Dictionary = fit["finger"]
	var inv := (_frame * _wrist).affine_inverse()
	var on := int(f["on"])
	var second := -1
	var newest := -1
	for i: int in _used:
		if works.get(i, &"") == finger and float(fit["miss"].get(i, INF)) < TOO_FAR and int(_used[i]) > newest:
			newest = _used[i]
			on = i
	if on < 0:
		f["still"] = true
		return
	for i: int in _used:
		if i != on and works.get(i, &"") == finger and int(controls[i]["kind"]) == HandControls.CAP \
				and int(controls[on]["kind"]) == HandControls.CAP and _place(i).distance_to(_place(on)) < BOTH:
			second = i
	if on != int(f["on"]):
		_rest_on(finger, on)
	var target := _place(on)
	if second >= 0:
		target = (target + _place(second)) * 0.5
	var facing := HandControls.at_rest(_device, controls[on])[1]
	var goal := inv * target
	var same: bool = f.get("aimed", -1) == on
	if same and f.get("still", false) and float(f["t"]) >= 1.0 and goal.is_equal_approx(f["goal"]):
		return   # it was the other finger's control that moved
	# On from last frame's answer one step a frame is enough; a control just taken up is solved whole.
	var home: bool = int(fit["home"].get(finger, -1)) == on
	var hold: Array = fit["rest"][finger] if home else HandRig.resting(finger)
	var from: Array = f["aim"] if same else hold
	var into := (inv.basis * facing).normalized()
	var aim := _rig.solve(finger, goal, into, from, 1 if same else 6)
	if same and not goal.is_equal_approx(f["goal"]):
		var short := _rig.reach(finger, goal, aim)
		if short > SHORT:
			# Across a cross in one frame: from the arm it was on, one step ends in a bend it cannot leave.
			var again := _rig.solve(finger, goal, into, hold, 8)
			if _rig.reach(finger, goal, again) < short - 0.0005:
				aim = again
				f["from"] = f["q"]
				f["t"] = 0.0
	var turned := 0.0
	for k in aim.size():
		turned = maxf(turned, absf(float(aim[k]) - float(from[k])))
	f["still"] = same and turned < 0.05
	f["goal"] = goal
	f["aim"] = aim
	f["aimed"] = on
	f["t"] = minf(float(f["t"]) + delta / CROSS, 1.0)
	var t := smoothstep(0.0, 1.0, float(f["t"]))
	var q := []
	for k in aim.size():
		q.append(lerpf(f["from"][k], aim[k], t))
	f["q"] = q
	_pose(finger, q)


func _place(id: int) -> Vector3:
	return HandControls.touched(_device, controls[id])


func _pose(finger: StringName, q: Array) -> void:
	var bones: PackedInt32Array = _rig.chains[finger]["bones"]
	var turns := _rig.turns(finger, q)
	for i in bones.size():
		_skeleton.set_bone_pose_rotation(bones[i], turns[i])


## Where the pad of `finger` is now, in the device's frame.
func pad_of(finger: StringName) -> Vector3:
	return _frame * _wrist * _rig.pad(finger, _fingers[finger]["q"])[0]


## The control `finger` is on, or -1.
func control_under(finger: StringName) -> int:
	return int(_fingers[finger]["on"]) if _fingers.has(finger) else -1


## The nearest frame a quarter turn or more apart from the device's own.
static func _quarter_turns(b: Basis) -> Basis:
	var o := b.orthonormalized()
	var x := _nearest_axis(o.x, Vector3.ZERO)
	var y := _nearest_axis(o.y, x)
	return Basis(x, y, x.cross(y))


static func _nearest_axis(v: Vector3, but: Vector3) -> Vector3:
	var left_over := v * (Vector3.ONE - but.abs())
	var k := left_over.abs().max_axis_index()
	var out := Vector3.ZERO
	out[k] = signf(left_over[k])
	return out


## The device's own meshes as drawn, [transform, vertices, indices] each: no hands, no cord, nothing plugged into it.
func _shell(to_held: Transform3D) -> Array:
	var out := []
	var root := to_held * _device.global_transform.affine_inverse()
	var next: Array[Node] = _device.get_children()
	while not next.is_empty():
		var node: Node = next.pop_back()
		if node == self or node is HeldDeviceHand or node is XRToolsPickable or node is Label3D \
				or str(node.name) in ["HandLeft", "HandRight"] or (node is Node3D and not (node as Node3D).visible) \
				or node.is_in_group(&"outline_exclude") or node is WidgetOutline:
			continue
		next.append_array(node.get_children())
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null or mi.visibility_range_begin > 0.0:
			continue
		for s in mi.mesh.get_surface_count():
			if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var arr := MeshArraysCache.surface(mi.mesh, s)
			out.append([root * mi.global_transform, arr[1], arr[3]])
	return out


## What an answer depends on. The transforms are rounded: a device in another hand differs in the last bits.
static func _key_of(job: Dictionary) -> String:
	var said := PackedStringArray([str(HandGripSolver.VERSION), str((job["rig"] as HandRig).left), str(job["style"]), str(job["home"])])
	var near := func(t: Transform3D) -> String:
		return "%s %s" % [(t.origin * 2000.0).round(), [(t.basis.x * 200.0).round(), (t.basis.y * 200.0).round(), (t.basis.z * 200.0).round()]]
	said.append(near.call(job["anchor"]))
	for part: Array in job["parts"]:
		said.append("%s %d %d" % [near.call(part[0]), (part[1] as PackedVector3Array).size(), (part[2] as PackedInt32Array).size()])
	for c: Dictionary in job["controls"]:
		said.append("%s %s %s %s" % [((c["at"] as Vector3) * 2000.0).round(), ((c["normal"] as Vector3) * 20.0).round(), c["kind"], c["slot"]])
	return "\n".join(said).sha256_text().substr(0, 32)


static func _read(key: String) -> Dictionary:
	var f := FileAccess.open(CACHE.path_join(key + ".bin"), FileAccess.READ) if keep_on_disk else null
	if f == null:
		return {}
	var got: Variant = f.get_var()
	return got if got is Dictionary and got.get("version") == HandGripSolver.VERSION and got.has("wrist") else {}


static func _write(key: String, got: Dictionary) -> void:
	if not keep_on_disk:
		return
	DirAccess.make_dir_recursive_absolute(CACHE)
	var f := FileAccess.open(CACHE.path_join(key + ".bin"), FileAccess.WRITE)
	if f == null:
		push_warning("[Hands] cannot keep a fitted hand in %s (%s)" % [CACHE, error_string(FileAccess.get_open_error())])
		return
	var kept := got.duplicate()
	kept["version"] = HandGripSolver.VERSION
	f.store_var(kept)
