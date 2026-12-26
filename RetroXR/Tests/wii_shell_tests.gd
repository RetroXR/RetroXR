## Wii Wheel and Wii Zapper self-tests — a Wii Remote (and a Nunchuk) worked by the hands
## on the shell it lies in, headless and with real pickup functions on tracked controllers.
##
##     "$godot" --headless --path RetroXR res://Tests/wii_shell_tests.tscn
##     "$godot" --headless --path RetroXR res://Tests/wii_shell_tests.tscn -- --only=wheel
##
## What a game makes of it needs Dolphin and is checked by playing one: here it is the
## device id, the button mask, the drawn parts and what the accelerometer is fed.
extends "res://Tests/test_suite.gd"

const DIR := "res://Scenes/Objects/controllers/wii/"
const PICKUP_SCENE := preload("res://addons/godot-xr-tools/functions/function_pickup.tscn")
const WHEEL_AT := Vector3(0, 1, 0)
const AWAY := Vector3(0, 3, 0)

var _only := ""
var _made: Array[Node] = []
var _hands: Array[Dictionary] = []


func _ready() -> void:
	suite_tag = "wiishell"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			_only = arg.substr(7)
	get_tree().create_timer(150.0).timeout.connect(func() -> void:
		print("[wiishell] TIMEOUT")
		get_tree().quit(1))
	HeldHint.persist_uses = false
	for group: String in ["seat", "dongle", "fit", "winding", "wheel", "wheel_ext", "zapper", "zapper_swap", "motion",
			"take", "drop", "desktop", "save", "bare"]:
		if _only.is_empty() or _only == group:
			await call("_group_" + group)
			await _clear()
	_finish()


# ── Rig ───────────────────────────────────────────────────────────────────────

func _frames(n: int) -> void:
	for _i in n:
		await get_tree().physics_frame
	await get_tree().process_frame


func _make(scene: String, at: Vector3) -> XRToolsPickable:
	var made := (load(DIR + scene + ".tscn") as PackedScene).instantiate() as XRToolsPickable
	made.position = at
	made.gravity_scale = 0.0
	add_child(made)
	_made.append(made)
	return made


## The bindings a new player has, whatever this machine's own file says.
func _remote(at: Vector3) -> Wiimote:
	var r := _make("wiimote", at) as Wiimote
	r._wiimote_map = ControllerBindings.DEFAULT_WIIMOTE_MAP.duplicate()
	r._wiimote_sideways_map = ControllerBindings.DEFAULT_WIIMOTE_SIDEWAYS_MAP.duplicate()
	return r


func _wheel_with_remote() -> Array:
	var wheel := _make("wii_wheel", WHEEL_AT) as WiiWheel
	var remote := _remote(AWAY)
	await _frames(2)
	wheel._seat.pick_up_object(remote)
	await _frames(3)
	return [wheel, remote]


func _loaded_zapper() -> Array:
	var gun := _make("wii_zapper", WHEEL_AT) as WiiZapper
	var remote := _remote(AWAY)
	var nunchuk := _make("nunchuk", AWAY + Vector3.RIGHT) as Nunchuk
	await _frames(2)
	gun._seat.pick_up_object(remote)
	gun._nunchuk_seat.pick_up_object(nunchuk)
	remote._on_extension_seated(nunchuk)
	await _frames(3)
	return [gun, remote, nunchuk]


func _hand(side: String, at := Vector3(0, 8, 0)) -> Dictionary:
	var origin := XROrigin3D.new()
	add_child(origin)
	origin.global_position = at
	var ctrl := XRController3D.new()
	ctrl.tracker = StringName(side + "_hand")
	ctrl.pose = &"default"
	origin.add_child(ctrl)
	var tracker := XRControllerTracker.new()
	tracker.name = StringName(side + "_hand")
	XRServer.add_tracker(tracker)
	tracker.set_pose(&"default", Transform3D.IDENTITY, Vector3.ZERO, Vector3.ZERO,
		XRPose.XR_TRACKING_CONFIDENCE_HIGH)
	var pickup := PICKUP_SCENE.instantiate() as XRToolsFunctionPickup
	ctrl.add_child(pickup)
	var h := {"origin": origin, "ctrl": ctrl, "tracker": tracker, "pickup": pickup}
	_hands.append(h)
	await _frames(2)
	return h


## A hand closes on `what` with the controller where `grip` (in its frame) puts it.
func _take(h: Dictionary, what: XRToolsPickable, grip: Transform3D) -> void:
	(h["origin"] as Node3D).global_transform = what.global_transform * grip
	await get_tree().process_frame
	(h["pickup"] as XRToolsFunctionPickup)._pick_up_object(what)
	await _frames(20)


func _press(h: Dictionary, input: StringName, value: Variant) -> void:
	(h["tracker"] as XRControllerTracker).set_input(input, value)


func _combo(h: Dictionary, down: bool) -> void:
	_press(h, &"grip", 1.0 if down else 0.0)
	_press(h, &"trigger", 1.0 if down else 0.0)
	_press(h, &"primary_click", 1.0 if down else 0.0)


func _has_bit(remote: Wiimote, id: int) -> bool:
	return remote._button_mask(remote._pressed_now()) & (1 << id) != 0


func _reach(zone: XRToolsSnapZone, at: Vector3) -> bool:
	return zone.reaches(at) >= 0.0


func _clear() -> void:
	for h: Dictionary in _hands:
		var pickup := h["pickup"] as XRToolsFunctionPickup
		var held := pickup.picked_up_object
		if is_instance_valid(held) and "_allow_drop" in held:
			held.set("_allow_drop", true)
			pickup.drop_object()
	await _frames(1)
	for n: Node in _made:
		if is_instance_valid(n):
			n.queue_free()
	_made.clear()
	await _frames(1)
	# A remote taken away leaves its battery cover, which would fall on the next case.
	for cover: Node in get_tree().get_nodes_in_group("port_cover"):
		cover.queue_free()
	await _frames(2)
	for h: Dictionary in _hands:
		XRServer.remove_tracker(h["tracker"] as XRControllerTracker)
		(h["origin"] as Node).queue_free()
	_hands.clear()
	await _frames(1)


# ── seat/ ─────────────────────────────────────────────────────────────────────

func _group_seat() -> void:
	var wheel := _make("wii_wheel", WHEEL_AT) as WiiWheel
	var gun := _make("wii_zapper", WHEEL_AT + Vector3.RIGHT) as WiiZapper
	var remote := _remote(AWAY)
	var nunchuk := _make("nunchuk", AWAY + Vector3.RIGHT) as Nunchuk
	var dongle := _make("motion_plus", AWAY + Vector3.LEFT)
	await _frames(3)
	for shell: WiiRemoteShell in [wheel, gun]:
		_ok(shell._seat.can_preview(remote), "seat/%s takes a Wii Remote" % shell.name)
		for other: Node3D in [nunchuk, dongle, wheel, gun]:
			_ok(not shell._seat.can_preview(other), "seat/%s's remote seat refuses %s" % [shell.name, other.name])
	_ok(gun._nunchuk_seat.can_preview(nunchuk), "seat/the Zapper's stand takes a Nunchuk")
	for other: Node3D in [remote, dongle, wheel]:
		_ok(not gun._nunchuk_seat.can_preview(other), "seat/and refuses %s" % other.name)
	_eq(wheel.get_node_or_null(^"RemoteSeat"), wheel._seat, "seat/the seat has the name a mod's shell is fitted to")
	_eq(gun.get_node_or_null(^"NunchukSeat"), gun._nunchuk_seat, "seat/and so has the stand's")

	var shapes := wheel.get_shape_owners().size()
	wheel._seat.pick_up_object(remote)
	await _frames(3)
	_eq(wheel.seated_remote(), remote, "seat/seated, the wheel names it")
	_eq(remote.get_carrier(), wheel, "seat/and it names the wheel")
	_ok(wheel.get_shape_owners().size() > shapes, "seat/the wheel is solid where the remote is too",
		"%d then %d" % [shapes, wheel.get_shape_owners().size()])
	# The modeled remote's place, and which way it faces: nose left, buttons to the driver.
	var model := wheel.global_transform.affine_inverse() * remote.global_transform * WiiRemoteShell.REMOTE_MODEL_AT
	_ok(model.origin.distance_to(Vector3(-0.02782, 0.0148, 0.0)) < 0.0002, "seat/the wheel's remote lies at the model's seat",
		str(model.origin))
	_ok((-model.basis.z).distance_to(Vector3.LEFT) < 0.001 and model.basis.y.distance_to(Vector3.BACK) < 0.001,
		"seat/nose to the left, buttons to the driver", str(model.basis))
	wheel._seat.drop_object()
	await _frames(2)
	_ok(remote.get_carrier() == null and wheel.seated_remote() == null, "seat/out, neither names the other")
	_eq(wheel.get_shape_owners().size(), shapes, "seat/and the wheel is its own shape again")

	gun._seat.pick_up_object(remote)
	gun._nunchuk_seat.pick_up_object(nunchuk)
	await _frames(3)
	model = gun.global_transform.affine_inverse() * remote.global_transform * WiiRemoteShell.REMOTE_MODEL_AT
	_ok(model.is_equal_approx(Transform3D.IDENTITY), "seat/the Zapper's frame is its remote's", str(model))
	var nc := gun.global_transform.affine_inverse() * nunchuk.global_transform \
		* Transform3D(Basis(Vector3.RIGHT, deg_to_rad(WiiZapper.NUNCHUK_MODEL_DEG)), WiiZapper.NUNCHUK_MODEL_AT)
	_ok(nc.origin.distance_to(Vector3(0.0, -0.05529, 0.18795)) < 0.0002, "seat/the Nunchuk stands at the model's seat",
		str(nc.origin))
	_ok(absf(rad_to_deg(nc.basis.get_euler().x) - 22.4) < 0.1, "seat/leaned as the model's is",
		str(rad_to_deg(nc.basis.get_euler().x)))


# ── dongle/ : a MotionPlus comes off first ────────────────────────────────────

func _group_dongle() -> void:
	var wheel := _make("wii_wheel", WHEEL_AT) as WiiWheel
	var gun := _make("wii_zapper", WHEEL_AT + Vector3.RIGHT) as WiiZapper
	var remote := _remote(AWAY)
	var plus := _remote(AWAY + Vector3.BACK)
	plus.motion_plus_inside = true
	var dongle := _make("motion_plus", AWAY + Vector3.LEFT) as MotionPlus
	var nunchuk := _make("nunchuk", AWAY + Vector3.RIGHT) as Nunchuk
	nunchuk.freeze = true
	await _frames(8)
	var port := remote._expansion_port
	for shell: WiiRemoteShell in [wheel, gun]:
		port.pick_up_object(dongle)
		await _frames(2)
		_ok(not shell._seat.can_preview(remote), "dongle/%s refuses a remote with a MotionPlus on" % shell.name)
		_ok(shell._seat.can_preview(plus), "dongle/%s takes a Remote Plus, which has it inside" % shell.name)
		port.drop_object()
		await _frames(2)
		_ok(shell._seat.can_preview(remote), "dongle/%s takes it with the MotionPlus off" % shell.name)
		_ok(port.can_preview(dongle), "dongle/(and a bare remote takes the MotionPlus)")
		shell._seat.pick_up_object(remote)
		await _frames(2)
		_ok(not port.can_preview(dongle), "dongle/no MotionPlus goes on a remote in %s" % shell.name)
		_ok(port.can_preview(nunchuk.get_plug()), "dongle/a Nunchuk's plug does")
		shell._seat.drop_object()
		await _frames(2)


# ── fit/ : nothing seated sinks into its shell ────────────────────────────────

func _group_fit() -> void:
	var zap := await _loaded_zapper()
	var gun := zap[0] as WiiZapper
	gun.global_position += Vector3.RIGHT * 2.0
	await _frames(3)
	var set_up := await _wheel_with_remote()
	var remote := set_up[1] as Wiimote
	var dongle := _make("motion_plus", AWAY + Vector3.LEFT)
	remote._expansion_port.pick_up_object(dongle)
	await _frames(3)
	for pair: Array in [[set_up[0], remote], [set_up[0], dongle], [gun, zap[1]], [gun, zap[2]]]:
		var sunk := _deepest(pair[0] as Node3D, pair[1] as Node3D)
		_ok(float(sunk["mm"]) < 0.3, "fit/%s does not sink into %s" % [(pair[1] as Node).name, (pair[0] as Node).name],
			"%s by %.2f mm" % [sunk["where"], sunk["mm"]])


## How far any drawn part of `what` goes into a box of `shell`, in mm. Points are taken
## along each triangle's edges, so a thin box crossed by a long face is not missed.
func _deepest(shell: Node3D, what: Node3D) -> Dictionary:
	var worst := {"mm": 0.0, "where": "nothing"}
	for found: Node in what.find_children("*", "MeshInstance3D", true, false):
		var mi := found as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree() or mi.top_level:
			continue
		var into := shell.global_transform.affine_inverse() * mi.global_transform
		var faces := mi.mesh.get_faces()
		var points := PackedVector3Array()
		for i in range(0, faces.size(), 3):
			for e in 3:
				var a := into * faces[i + e]
				var b := into * faces[i + (e + 1) % 3]
				var steps := maxi(1, ceili(a.distance_to(b) / 0.002))
				for k in steps:
					points.append(a.lerp(b, float(k) / steps))
		for part: Node in shell.get_node(^"Body").get_children():
			var box := (part as MeshInstance3D).mesh as BoxMesh
			if box == null:
				continue
			var inv := (part as Node3D).transform.affine_inverse()
			for p: Vector3 in points:
				var q := box.size * 0.5 - (inv * p).abs()
				var deep := minf(q.x, minf(q.y, q.z)) * 1000.0
				if deep > float(worst["mm"]):
					worst = {"mm": deep, "where": "%s in %s" % [mi.name, part.name]}
	return worst


# ── winding/ : no face of a shell is drawn inside out ─────────────────────────

func _group_winding() -> void:
	for scene: String in ["wii_wheel", "wii_zapper"]:
		var shell := _make(scene, WHEEL_AT) as WiiRemoteShell
		var triangles := 0
		var wrong := PackedStringArray()
		var parts := shell.get_node(^"Body").get_children()
		for pivot: String in ["ButtonBPivot", "TriggerPivot"]:
			if shell.has_node(pivot):
				parts.append_array(shell.get_node(pivot).get_children())
		for part: Node in parts:
			var mesh := (part as MeshInstance3D).mesh
			var bad := 0
			for surface in mesh.get_surface_count():
				var arrays := mesh.surface_get_arrays(surface)
				var at := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
				var normals := arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
				var index := arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
				for i in range(0, index.size(), 3):
					var a := at[index[i]]
					# Godot's front is the CLOCKWISE side: the cross product points away from it.
					var front := (at[index[i + 2]] - a).cross(at[index[i + 1]] - a)
					if front.length_squared() < 1e-20:
						continue   # a cylinder's pole
					triangles += 1
					if front.dot(normals[index[i]] + normals[index[i + 1]] + normals[index[i + 2]]) <= 0.0:
						bad += 1
			if bad > 0:
				wrong.append("%s: %d" % [part.name, bad])
		_ok(triangles > 100 and wrong.is_empty(), "winding/every face of %s fronts the way its normals point" % shell.name,
			"%d triangles, wrong: %s" % [triangles, ", ".join(wrong)])


# ── wheel/ ────────────────────────────────────────────────────────────────────

func _group_wheel() -> void:
	var got := await _wheel_with_remote()
	var wheel := got[0] as WiiWheel
	var remote := got[1] as Wiimote
	_eq(remote.device_type, Wiimote.RETRO_DEVICE_WIIMOTE_SW, "wheel/a remote in it is sideways with no hand on it")
	_eq(remote._button_mask(remote._pressed_now()), 0, "wheel/and presses nothing")
	var left := await _hand("left")
	var right := await _hand("right")
	await _take(right, wheel, wheel.grip_anchor(false))
	_ok(wheel.is_held() and remote.device_type == Wiimote.RETRO_DEVICE_WIIMOTE_SW, "wheel/one hand on the rim: still sideways")
	_press(right, &"by_button", true)
	_ok(remote._pressed_now().get("one", false) and _has_bit(remote, ControllerBindings.JOYPAD_B),
		"wheel/the right B presses 1, as in a sideways hold")
	_press(right, &"by_button", false)
	_ok(not left["ctrl"] == remote._get_secondary_ctrl(), "wheel/(the left hand is not on it yet)")

	await _take(left, wheel, wheel.grip_anchor(true))
	_ok(wheel._secondary() == left["ctrl"] and wheel._seat.picked_up_object == remote,
		"wheel/a second hand takes the rim and leaves the remote where it is")
	_eq(remote.device_type, Wiimote.RETRO_DEVICE_WIIMOTE_SW, "wheel/two hands: sideways")
	_press(left, &"trigger", 1.0)
	_ok(_has_bit(remote, ControllerBindings.JOYPAD_Y), "wheel/the left trigger is the remote's B")
	var key := wheel.get_node(^"ButtonBPivot") as Node3D
	await _frames(12)
	_ok(rad_to_deg(key.basis.get_rotation_quaternion().get_angle()) > 4.0, "wheel/and the wheel's own B goes in with it",
		str(rad_to_deg(key.basis.get_rotation_quaternion().get_angle())))
	_press(left, &"trigger", 0.0)
	await _frames(20)
	_ok(rad_to_deg(key.basis.get_rotation_quaternion().get_angle()) < 0.5, "wheel/and comes back")
	_press(left, &"primary", Vector2.LEFT)
	_ok(_has_bit(remote, ControllerBindings.JOYPAD_LEFT), "wheel/the left stick is the D-pad")
	_press(left, &"primary", Vector2.ZERO)

	# Turned as a wheel is: the right hand down, the left up, wrists not turned at all.
	var level := (-remote.global_basis.z).y
	(right["origin"] as Node3D).global_position += Vector3(-0.02, -0.055, 0)
	(left["origin"] as Node3D).global_position += Vector3(0.02, 0.055, 0)
	await _frames(20)
	_ok(absf(level) < 0.05 and (-remote.global_basis.z).y > 0.5,
		"wheel/hands moved clockwise turn it clockwise: the remote's nose goes up",
		"%.2f then %.2f" % [level, (-remote.global_basis.z).y])
	_ok(remote.accel_in_wiimote_frame().length() > 0.0, "wheel/(it has an accelerometer)")


func _group_wheel_ext() -> void:
	var got := await _wheel_with_remote()
	var remote := got[1] as Wiimote
	var dongle := _make("motion_plus", AWAY + Vector3.LEFT) as MotionPlus
	var nunchuk := _make("nunchuk", AWAY + Vector3.RIGHT) as Nunchuk
	await _frames(2)
	remote._on_extension_seated(dongle)
	_eq(remote.device_type, Wiimote.RETRO_DEVICE_WIIMOTE_MP_SW, "wheel_ext/with a MotionPlus it is the sideways MotionPlus remote")
	dongle._on_nunchuk_seated(nunchuk)
	_eq(remote.device_type, Wiimote.RETRO_DEVICE_WIIMOTE_MP_NC, "wheel_ext/a Nunchuk behind it wins the id")
	remote._on_extension_removed()
	remote._on_extension_seated(nunchuk)
	_eq(remote.device_type, Wiimote.RETRO_DEVICE_WIIMOTE_NC, "wheel_ext/and one straight in it does")
	remote._on_extension_removed()
	_eq(remote.device_type, Wiimote.RETRO_DEVICE_WIIMOTE_SW, "wheel_ext/pulled, it is sideways again")
	(got[0] as WiiWheel)._seat.drop_object()
	await _frames(2)
	_eq(remote.device_type, Wiimote.RETRO_DEVICE_WIIMOTE, "wheel_ext/out of the wheel it is upright")


# ── zapper/ ───────────────────────────────────────────────────────────────────

func _group_zapper() -> void:
	var got := await _loaded_zapper()
	var gun := got[0] as WiiZapper
	var remote := got[1] as Wiimote
	var nunchuk := got[2] as Nunchuk
	var right := await _hand("right")
	var left := await _hand("left")
	_eq(remote.device_type, Wiimote.RETRO_DEVICE_WIIMOTE_NC, "zapper/a remote and a Nunchuk, upright")
	await _take(right, gun, WiiZapper.FRONT_GRIP)
	_ok(remote._holding_ctrl == right["ctrl"], "zapper/one hand is the remote's")
	_ok(nunchuk._holding_ctrl == null, "zapper/and nobody is on the Nunchuk")
	var barrel := -remote.global_basis.z
	_ok(barrel.distance_to(-(right["ctrl"] as Node3D).global_basis.z) < 0.02, "zapper/it points where the hand does", str(barrel))
	(right["origin"] as Node3D).rotate_y(0.5)
	await _frames(20)
	barrel = -remote.global_basis.z
	_ok(barrel.distance_to(-(right["ctrl"] as Node3D).global_basis.z) < 0.02, "zapper/and follows it round", str(barrel))
	_press(right, &"trigger", 1.0)
	_ok(remote._pressed_now().get("b", false) and _has_bit(remote, ControllerBindings.JOYPAD_B), "zapper/the trigger is the remote's B")
	var blade := gun.get_node(^"TriggerPivot") as Node3D
	await _frames(12)
	_ok(rad_to_deg(blade.basis.get_euler().x) < -5.0, "zapper/and the gun's trigger is drawn back", str(blade.basis.get_euler()))
	_press(right, &"trigger", 0.0)

	await _take(left, gun, WiiZapper._rear_grip())
	_ok(gun._secondary() == left["ctrl"] and gun._nunchuk_seat.picked_up_object == nunchuk,
		"zapper/the second hand takes the rear grip and leaves the Nunchuk standing")
	_ok(remote._holding_ctrl == right["ctrl"] and nunchuk._holding_ctrl == left["ctrl"],
		"zapper/the front hand has the remote and the rear one the Nunchuk")
	_eq(remote.device_type, Wiimote.RETRO_DEVICE_WIIMOTE_NC, "zapper/two hands do not turn it sideways")
	_press(left, &"primary", Vector2(0.0, 1.0))
	_ok((nunchuk.get_state().get("stick") as Vector2).y > 0.9, "zapper/the rear thumb is the Nunchuk's stick")
	_ok(not _has_bit(remote, ControllerBindings.JOYPAD_UP), "zapper/and not the remote's D-pad")
	_press(left, &"primary", Vector2.ZERO)
	_press(left, &"trigger", 1.0)
	_ok(nunchuk.get_state().get("z", false) and _has_bit(remote, ControllerBindings.JOYPAD_Y)
		and not _has_bit(remote, ControllerBindings.JOYPAD_B), "zapper/the rear trigger is Z, not the gun's")
	_press(left, &"trigger", 0.0)
	# The hand behind is carried: it does not move the aim.
	barrel = -remote.global_basis.z
	(left["origin"] as Node3D).global_position += Vector3(0.05, 0.05, 0)
	(left["origin"] as Node3D).rotate_y(0.6)
	await _frames(20)
	_ok(barrel.distance_to(-remote.global_basis.z) < 0.01, "zapper/moving the rear hand leaves the aim alone",
		str(barrel.distance_to(-remote.global_basis.z)))

	remote._on_extension_removed()
	_ok(remote.device_type == Wiimote.RETRO_DEVICE_WIIMOTE and not _has_bit(remote, ControllerBindings.JOYPAD_X),
		"zapper/a Nunchuk seated with its cord out is not connected")


func _group_zapper_swap() -> void:
	var got := await _loaded_zapper()
	var gun := got[0] as WiiZapper
	var remote := got[1] as Wiimote
	var nunchuk := got[2] as Nunchuk
	var right := await _hand("right")
	var left := await _hand("left")
	# The first hand anywhere has the front grip; the next one closes on it, so the first goes behind.
	await _take(right, gun, WiiZapper._rear_grip())
	_ok(remote._holding_ctrl == right["ctrl"], "zapper_swap/one hand alone always has the front grip")
	await _take(left, gun, WiiZapper.FRONT_GRIP)
	_ok(remote._holding_ctrl == left["ctrl"] and nunchuk._holding_ctrl == right["ctrl"],
		"zapper_swap/a second hand on the front grip takes the trigger")
	_press(left, &"trigger", 1.0)
	_ok(_has_bit(remote, ControllerBindings.JOYPAD_B) and not _has_bit(remote, ControllerBindings.JOYPAD_Y),
		"zapper_swap/its trigger fires")
	_press(left, &"trigger", 0.0)
	# The second hand goes: the first, left alone, comes back to the front grip.
	_combo(left, true)
	await _frames(3)
	_combo(left, false)
	_ok(gun._secondary() == null and gun.is_held(), "zapper_swap/the drop combo lets that hand alone go")
	_ok(remote._holding_ctrl == right["ctrl"] and nunchuk._holding_ctrl == null,
		"zapper_swap/and the one left aims and fires")


# ── motion/ : a seated body reports the carry ─────────────────────────────────

func _group_motion() -> void:
	var got := await _loaded_zapper()
	var gun := got[0] as WiiZapper
	var right := await _hand("right")
	await _take(right, gun, WiiZapper.FRONT_GRIP)
	var origin := right["origin"] as Node3D
	var base := origin.global_position
	for thing: XRToolsPickable in [got[1], got[2]]:
		var worst := 0.0
		var fastest := 0.0
		var stray := 0.0
		var before := thing.global_position
		var seat := gun.global_transform.affine_inverse() * thing.global_position
		for i in 60:
			origin.global_position = base + Vector3(0.15 * sin(i * TAU / 45.0), 0, 0)
			await get_tree().physics_frame
			var moved := (thing.global_position - before) * Engine.physics_ticks_per_second
			before = thing.global_position
			if i > 5:
				worst = maxf(worst, (moved - thing.linear_velocity).length())
				fastest = maxf(fastest, moved.length())
				stray = maxf(stray, (gun.global_transform.affine_inverse() * thing.global_position).distance_to(seat))
		_ok(fastest > 1.0 and worst < 0.05, "motion/%s's own velocity is the carry's, frozen in its seat" % thing.name,
			"fastest %.2f m/s, off by %.3f" % [fastest, worst])
		_ok(stray < 0.0005, "motion/%s stays in its seat while it is waved" % thing.name, "%.2f mm" % (stray * 1000.0))
	# And that reaches the accelerometer: held still it is gravity, thrust it is more.
	origin.global_position = base
	await _frames(60)
	var nunchuk := got[2] as Nunchuk
	_ok(absf(nunchuk.accel_in_nunchuk_frame().length() - 1.0) < 0.05, "motion/held still, the Nunchuk reads one g",
		str(nunchuk.accel_in_nunchuk_frame()))
	var peak := 0.0
	for i in 40:
		origin.global_position = base + Vector3(0, 0.1 * sin(i * TAU / 20.0), 0)
		await get_tree().physics_frame
		peak = maxf(peak, nunchuk.accel_in_nunchuk_frame().length())
	_ok(peak > 1.5, "motion/and shaken with the gun, it reads the shake", "%.2f g" % peak)


# ── take/ ─────────────────────────────────────────────────────────────────────

func _group_take() -> void:
	var got := await _wheel_with_remote()
	var wheel := got[0] as WiiWheel
	var remote := got[1] as Wiimote
	var right := await _hand("right")
	var left := await _hand("left")
	var over := remote.global_transform * Vector3(0, 0.02, 0)
	_ok(_reach(wheel._seat, over), "take/lying in the room, a hand over the remote can take it")
	_ok(not _reach(wheel._seat, wheel.global_transform * wheel.grip_anchor(true).origin)
		and not _reach(wheel._seat, wheel.global_transform * wheel.grip_anchor(false).origin),
		"take/a hand on the rim does not reach it")
	await _take(right, wheel, wheel.grip_anchor(false))
	_ok(not _reach(wheel._seat, remote.global_transform * Vector3(0, 0.02, 0)),
		"take/while the wheel is held no hand takes the remote out of it")
	_combo(right, true)
	await _frames(3)
	_combo(right, false)
	_ok(not wheel.is_held(), "take/(the wheel is put down)")
	await _frames(3)
	var zone_hand := right["pickup"] as XRToolsFunctionPickup
	(right["origin"] as Node3D).global_position = remote.global_position
	zone_hand._pick_up_object(wheel._seat)
	await _frames(10)
	_ok(zone_hand.picked_up_object == remote and remote.get_carrier() == null, "take/a hand takes it out",
		str(zone_hand.picked_up_object))
	_eq(remote.device_type, Wiimote.RETRO_DEVICE_WIIMOTE, "take/and it is upright in that hand")
	_ok(remote._holding_ctrl == right["ctrl"], "take/worked by it")
	_press(right, &"trigger", 1.0)
	_ok(_has_bit(remote, ControllerBindings.JOYPAD_B), "take/with its own trigger")
	_press(right, &"trigger", 0.0)
	_ok(not left["pickup"].picked_up_object, "take/(the other hand is empty)")

	# The Zapper: the front grip is under the remote and is not a hand on it.
	var zap := await _loaded_zapper()
	var gun := zap[0] as WiiZapper
	gun.global_position += Vector3.RIGHT * 2.0
	await _frames(2)
	_ok(not _reach(gun._seat, gun.global_transform * WiiZapper.FRONT_GRIP.origin), "take/the gun's front grip does not reach its remote")
	_ok(_reach(gun._seat, (zap[1] as Node3D).global_transform * Vector3(0, 0.02, 0)), "take/a hand over it does")
	_ok(_reach(gun._nunchuk_seat, (zap[2] as Node3D).global_position), "take/and a hand on the Nunchuk takes that")


# ── drop/ : a shell stays in the hand, as the remote does ─────────────────────

func _group_drop() -> void:
	var got := await _wheel_with_remote()
	var wheel := got[0] as WiiWheel
	var remote := got[1] as Wiimote
	# The remote runs before the wheel here, as one that was in the room first does: it must
	# leave the combo to the wheel all the same.
	move_child(remote, 0)
	var right := await _hand("right")
	var left := await _hand("left")
	await _take(right, wheel, wheel.grip_anchor(false))
	(right["pickup"] as XRToolsFunctionPickup).drop_object()
	await _frames(4)
	_ok(wheel.is_held() and wheel._primary() == right["ctrl"], "drop/opening the hand does not drop it")
	await _take(left, wheel, wheel.grip_anchor(true))
	(right["pickup"] as XRToolsFunctionPickup).drop_object()
	await _frames(6)
	_ok(wheel._primary() != null and wheel._secondary() != null, "drop/nor either of two hands")
	var first := right if wheel._primary() == right["ctrl"] else left
	var other := left if first == right else right
	_combo(first, true)
	await _frames(3)
	_combo(first, false)
	_ok(wheel.is_held() and wheel._primary() == other["ctrl"] and wheel._secondary() == null,
		"drop/the combo of one hand lets that hand go, and the other has the wheel")
	_ok(remote._holding_ctrl == other["ctrl"] and remote._get_secondary_ctrl() == null, "drop/and the remote")
	_combo(other, true)
	await _frames(3)
	_combo(other, false)
	_ok(not wheel.is_held() and wheel._seat.picked_up_object == remote, "drop/its combo drops the wheel, remote and all")
	_ok(remote._holding_ctrl == null and remote._button_mask(remote._pressed_now()) == 0, "drop/and nobody works it")


# ── desktop/ ──────────────────────────────────────────────────────────────────

func _group_desktop() -> void:
	var got := await _loaded_zapper()
	var gun := got[0] as WiiZapper
	var remote := got[1] as Wiimote
	var nunchuk := got[2] as Nunchuk
	_eq(gun.get("desktop_fps_snap"), true, "desktop/it rides in the corner of the view")
	_ok(gun.desktop_companion() == null, "desktop/a seated Nunchuk is no companion")
	var hand := DesktopStub.new()
	add_child(hand)
	_made.append(hand)
	hand.global_position = gun.global_position
	hand.add_to_group("desktop_hand")
	gun.pick_up(hand)
	await _frames(2)
	_ok(gun.is_held() and remote._desktop_held and nunchuk._desktop_held, "desktop/held, both pads are the desktop's")
	gun._nunchuk_seat.drop_object()
	await _frames(2)
	_ok(not nunchuk._desktop_held, "desktop/the Nunchuk out, it is not")
	_eq(gun.desktop_companion(), nunchuk, "desktop/and hangs on the remote: the second slot takes it")
	gun.let_go(hand, Vector3.ZERO, Vector3.ZERO)
	await _frames(2)
	_ok(not gun.is_held() and not remote._desktop_held, "desktop/put down, the remote is nobody's")


class DesktopStub:
	extends Node3D
	var picked_up_ranged := false
	var picked_up_object: Node3D = null

	func drop_object() -> void:
		pass


# ── save/ ─────────────────────────────────────────────────────────────────────

func _group_save() -> void:
	var got := await _loaded_zapper()
	var gun := got[0] as WiiZapper
	var remote := got[1] as Wiimote
	var nunchuk := got[2] as Nunchuk
	var wheel := _make("wii_wheel", WHEEL_AT + Vector3.LEFT) as WiiWheel
	await _frames(2)
	var sp := ScenePersistence.new()
	var ids := {gun: 1, remote: 2, nunchuk: 3, wheel: 4}
	var rec := sp.serialize_node(gun, 1, ids)
	_eq(str(rec.get("type", "")), "wii_zapper", "save/the Zapper is saved as one")
	_ok(rec.get("remote") == 2 and rec.get("nunchuk") == 3, "save/naming what is in it", str(rec))
	var bare := sp.serialize_node(wheel, 4, ids)
	_ok(bare.get("type") == "wii_wheel" and not bare.has("remote"), "save/an empty wheel names nothing", str(bare))
	remote._on_extension_removed()

	# A whole room through JSON, with a wheel, its remote, a dongle and a Zapper beside it.
	var remote_two := _remote(AWAY + Vector3.LEFT)
	var dongle := _make("motion_plus", AWAY + Vector3.LEFT * 2.0) as MotionPlus
	await _frames(2)
	remote_two._expansion_port.pick_up_object(dongle)
	wheel._seat.pick_up_object(remote_two)
	remote._expansion_port.pick_up_object(nunchuk.get_plug())
	await _frames(6)
	_eq(remote_two.device_type, Wiimote.RETRO_DEVICE_WIIMOTE_MP_SW, "save/(a MotionPlus remote in the wheel)")
	_eq(remote.device_type, Wiimote.RETRO_DEVICE_WIIMOTE_NC, "save/(the Nunchuk's cord in the Zapper's remote)")
	ids = {gun: 1, remote: 2, nunchuk: 3, wheel: 4, remote_two: 5, dongle: 6}
	var room: Array = []
	for thing: Node in ids:
		room.append(sp.serialize_node(thing, int(ids[thing]), ids))
	room = JSON.parse_string(JSON.stringify(room)) as Array
	await _clear()
	var root := Node3D.new()
	add_child(root)
	_made.append(root)
	var back := sp.instantiate_objects(root, room)
	await _frames(60)
	var gun_back := back.get(1) as WiiZapper
	var wheel_back := back.get(4) as WiiWheel
	_ok(gun_back != null and wheel_back != null, "save/both shells come back", str(back.keys()))
	if gun_back == null or wheel_back == null:
		return
	_ok(gun_back.seated_remote() == back.get(2) and gun_back.seated_remote() != null, "save/the Zapper's own remote in it")
	_ok(gun_back.seated_nunchuk() == back.get(3) and gun_back.seated_nunchuk() != null, "save/and its Nunchuk")
	_eq((back.get(2) as Wiimote).device_type, Wiimote.RETRO_DEVICE_WIIMOTE_NC, "save/joined by its cord")
	_ok(wheel_back.seated_remote() == back.get(5) and wheel_back.seated_remote() != null, "save/the wheel's own in that")
	_eq((back.get(5) as Wiimote).device_type, Wiimote.RETRO_DEVICE_WIIMOTE_MP_SW, "save/sideways, with its MotionPlus")


# ── bare/ : a remote in no shell is what it was ───────────────────────────────

func _group_bare() -> void:
	var remote := _remote(WHEEL_AT)
	var nunchuk := _make("nunchuk", WHEEL_AT + Vector3.RIGHT) as Nunchuk
	var right := await _hand("right")
	var left := await _hand("left")
	_ok(remote.get_carrier() == null and nunchuk.get_carrier() == null, "bare/no carrier")
	await _take(right, remote, remote.grip_anchor(false))
	_eq(remote.device_type, Wiimote.RETRO_DEVICE_WIIMOTE, "bare/one hand: upright")
	_ok(remote._holding_ctrl == right["ctrl"], "bare/worked by that hand")
	await _take(left, remote, Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.05)))
	_eq(remote.device_type, Wiimote.RETRO_DEVICE_WIIMOTE_SW, "bare/two: sideways")
	_ok(remote._get_secondary_ctrl() == left["ctrl"], "bare/worked by both")
	_combo(left, true)
	await _frames(3)
	_combo(left, false)
	_eq(remote.device_type, Wiimote.RETRO_DEVICE_WIIMOTE, "bare/its combo lets one hand go: upright")
	_combo(right, true)
	await _frames(3)
	_combo(right, false)
	_ok(not remote.is_picked_up(), "bare/and the other's drops it")
	await _take(right, nunchuk, Transform3D.IDENTITY)
	_ok(nunchuk._holding_ctrl == right["ctrl"], "bare/a Nunchuk is its own hand's")
	_combo(right, true)
	await _frames(3)
	_combo(right, false)
	_ok(not nunchuk.is_picked_up(), "bare/and its combo drops it")
