## Wii Remote wrist strap and jacket self-tests: what goes on a remote and works nothing
## (WiiRemoteFittings, WiiWristStrap, WiiRemoteJacket). The rig is wii_shell_tests'.
##
##     "$godot" --headless --path RetroXR res://Tests/wii_fittings_tests.tscn
##     "$godot" --headless --path RetroXR res://Tests/wii_fittings_tests.tscn -- --only=wear
extends "res://Tests/wii_shell_tests.gd"

const AT := Vector3(0, 1, 0)


func _ready() -> void:
	suite_tag = "wiifit"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			_only = arg.substr(7)
	get_tree().create_timer(200.0).timeout.connect(func() -> void:
		print("[wiifit] TIMEOUT")
		get_tree().quit(1))
	HeldHint.persist_uses = false
	for group: String in ["plain", "clip", "wear", "dangle", "table", "strap_shell", "exits", "jacket",
			"jacket_dongle", "jacket_reach", "jacket_shell", "sleeve", "fit_save", "rows", "soft", "shadow"]:
		if _only.is_empty() or _only == group:
			await call("_group_" + group)
			await _clear()
	_finish()


# ── Rig ───────────────────────────────────────────────────────────────────────

func _still(remote: Wiimote) -> void:
	remote.freeze = true


func _strap(variant := "") -> WiiWristStrap:
	var s := (load(DIR + "wii_wrist_strap.tscn") as PackedScene).instantiate() as WiiWristStrap
	SystemModelRegistry.set_variant_of(s, variant)
	return _enter(s) as WiiWristStrap


func _jacket(variant := "") -> WiiRemoteJacket:
	var j := (load(DIR + "wii_remote_jacket.tscn") as PackedScene).instantiate() as WiiRemoteJacket
	SystemModelRegistry.set_variant_of(j, variant)
	return _enter(j) as WiiRemoteJacket


func _enter(what: XRToolsPickable) -> XRToolsPickable:
	what.gravity_scale = 0.0
	what.position = AWAY + Vector3.RIGHT * (2.0 + _made.size())
	add_child(what)
	_made.append(what)
	return what


func _strapped(at := AT) -> Array:
	var remote := _remote(at)
	_still(remote)
	var strap := _strap()
	await _frames(2)
	remote.fittings()._strap_seat.pick_up_object(strap)
	await _frames(3)
	return [remote, strap]


## Where bone `i` of the strap is in the room, its foot layer's with `foot`.
func _bone(strap: WiiWristStrap, i: int, foot := false) -> Vector3:
	var id := i + (WiiWristStrap.COUNT + 1 - WiiWristStrap.PARTS_AT if foot else 0)
	return strap._skeleton.global_transform * strap._skeleton.get_bone_global_pose(id).origin


func _settle(strap: WiiWristStrap, most := 900) -> int:
	for i in most:
		await get_tree().physics_frame
		if strap._rope.is_sleeping():
			await _frames(1)
			return i
	return most


func _slab(top: float) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(1.0, 0.1, 1.0)
	body.add_child(shape)
	body.position = Vector3(AT.x, top - 0.05, AT.z)
	add_child(body)
	_made.append(body)


## Carried in the hand to where it would seat, and let go there.
func _put_on(h: Dictionary, what: XRToolsPickable, zone: XRToolsSnapZone) -> void:
	await _take(h, what, Transform3D.IDENTITY)
	(h["origin"] as Node3D).global_transform = zone.global_transform.translated(Vector3(0.0, 0.01, 0.01))
	await _frames(12)
	(h["pickup"] as XRToolsFunctionPickup).drop_object()
	await _frames(12)


# ── plain/ : a remote with neither is what it was ─────────────────────────────

func _group_plain() -> void:
	var remote := _remote(AT)
	await _frames(3)
	_ok(get_tree().get_nodes_in_group(WiiWristStrap.GROUP).is_empty(), "plain/no strap comes by itself")
	_ok(remote.fittings().strap() == null and remote.fittings().jacket() == null, "plain/nothing on it")
	var keys: Array = ScenePersistence.new().serialize_node(remote, 1, {remote: 1}).keys()
	keys.sort()
	_eq(keys, ["cover_slots", "device_type", "id", "motion_plus", "nunchuk", "port_index", "position",
		"rotation", "system", "type"], "plain/and its entry says nothing of either")


# ── clip/ ─────────────────────────────────────────────────────────────────────

func _group_clip() -> void:
	var remote := _remote(AT)
	_still(remote)
	var strap := _strap()
	var right := await _hand("right")
	var seat := remote.fittings()._strap_seat
	await _put_on(right, strap, seat)
	_eq(remote.fittings().strap(), strap, "clip/let go at the tail, it is on")
	_ok(strap.global_position.distance_to(remote.global_transform * WiiRemoteFittings.STRAP_AT) < 0.0005,
		"clip/at the hole through the tail")
	_ok(seat.can_preview(strap) == false and not remote.fittings()._jacket_seat.can_preview(strap),
		"clip/one at a time, and not where a jacket goes")
	await _settle(strap)
	# A hand on the lock takes the strap; one round the remote takes the remote.
	var lock := strap._pointer.global_position
	_ok(_reach(seat, lock), "clip/a hand on the lock has it")
	_ok(not _reach(seat, remote.global_transform * Vector3(0, 0, 0.012)), "clip/one round the remote does not")
	_ok(not _reach(seat, remote.global_transform * Vector3(0, 0, 0.05)), "clip/nor at its tail end")
	(right["origin"] as Node3D).global_position = lock
	await _frames(3)
	(right["pickup"] as XRToolsFunctionPickup)._pick_up_object(seat)
	await _frames(15)
	_ok(remote.fittings().strap() == null and strap.is_picked_up(), "clip/taken there it comes off")
	_ok(strap._remote == null and strap._lay[0] == strap, "clip/and its rope is its own again")
	(right["pickup"] as XRToolsFunctionPickup).drop_object()
	await _frames(2)


# ── wear/ ─────────────────────────────────────────────────────────────────────

func _group_wear() -> void:
	for side: String in ["right", "left"]:
		var got := await _strapped()
		var remote := got[0] as Wiimote
		var strap := got[1] as WiiWristStrap
		_ok(not strap.is_worn(), "wear/%s: loose, round nothing" % side)
		var h := await _hand(side)
		await _take(h, remote, remote.grip_anchor(side == "left"))
		_ok(strap.is_worn(), "wear/%s: in that hand it is round its wrist" % side)
		await _settle(strap)
		var wrist: Transform3D = remote.global_transform * (strap._wrist_of(side == "left") as Transform3D)
		var middle := Vector3.ZERO
		var worst := 0.0
		for i in range(WiiWristStrap.PARTS_AT, WiiWristStrap.COUNT + 1):
			for foot: bool in [false, true]:
				var p := wrist.affine_inverse() * _bone(strap, i, foot)
				middle += p / 14.0
				worst = maxf(worst, absf(Vector2(p.x / WiiWristStrap.RING.x, p.z / WiiWristStrap.RING.y).length() - 1.0)
					+ absf(p.y - WiiWristStrap.RING_FORWARD))
		_ok(worst < 0.001, "wear/%s: the band is a ring round the wrist bone" % side, "off by %.4f" % worst)
		_ok(_bone(strap, 9).distance_to(_bone(strap, 9, true)) > 0.07, "wear/%s: its two layers either side" % side)
		_ok(_bone(strap, 12).distance_to(_bone(strap, 12, true)) < 0.0005, "wear/%s: and meeting over it" % side)
		_eq(strap._rope.point_count(), WiiWristStrap.PARTS_AT + 1, "wear/%s: only the slack is rope" % side)
		_ok(strap._rope.point_position(WiiWristStrap.PARTS_AT).distance_to(strap._ring_foot.global_position) < 0.001,
			"wear/%s: and ends at the ring" % side)
		_ok(strap._rope.is_sleeping(), "wear/%s: asleep in a still hand" % side)
		var seat := remote.fittings()._strap_seat
		_ok(not _reach(seat, strap._pointer.global_position), "wear/%s: the other hand does not take it off" % side)
		_ok(await _goes_with(h, strap, remote), "wear/%s: waved about, the ring stays on the wrist" % side)
		_combo(h, true)
		await _frames(3)
		_combo(h, false)
		await _frames(3)
		_ok(not remote.is_picked_up() and not strap.is_worn(), "wear/%s: let go, it is off the wrist" % side)
		_eq(strap._rope.point_count(), WiiWristStrap.COUNT + 1, "wear/%s: and all rope" % side)
		await _clear()

	# On its side: the hand at the tail end has it, whichever took the remote first.
	var both := await _strapped()
	var remote2 := both[0] as Wiimote
	var strap2 := both[1] as WiiWristStrap
	var left := await _hand("left")
	var right := await _hand("right")
	await _take(left, remote2, remote2.grip_anchor(true))
	await _take(right, remote2, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.05)))
	_eq(remote2.device_type, Wiimote.RETRO_DEVICE_WIIMOTE_SW, "wear/(on its side)")
	var near := remote2.global_transform * (strap2._wrist_of(false) as Transform3D)
	_ok(strap2.is_worn() and strap2._ring_foot.global_position.distance_to(near.origin) < 0.045,
		"wear/on its side: round the wrist at the tail")
	await _clear()

	# On the desktop there is no wrist.
	var desk := await _strapped()
	var hand := DesktopStub.new()
	add_child(hand)
	_made.append(hand)
	hand.global_position = AT
	hand.add_to_group("desktop_hand")
	(desk[0] as Wiimote).pick_up(hand)
	await _frames(5)
	_ok((desk[0] as Wiimote)._desktop_held and not (desk[1] as WiiWristStrap).is_worn(), "wear/on the desktop it hangs")


func _goes_with(h: Dictionary, strap: WiiWristStrap, remote: Wiimote) -> bool:
	var worst := 0.0
	var wb := 0.0
	var wf := 0.0
	var origin := h["origin"] as Node3D
	for i in 40:
		origin.global_position += Vector3(sin(i * 0.4), cos(i * 0.4), 0.3) * 0.012
		origin.rotate_y(0.03)
		await get_tree().physics_frame
		await get_tree().process_frame
		if i < 2:
			continue   # a resting zone's driver wakes on the first move and follows from the next
		var foot := remote.global_transform.affine_inverse() * strap._ring_foot.global_position
		var bone := strap.global_transform.affine_inverse() * _bone(strap, WiiWristStrap.PARTS_AT)
		var own := strap._ring_foot.position
		wb = maxf(wb, bone.distance_to(own))
		wf = maxf(wf, foot.distance_to(strap._wrist * Vector3(0, WiiWristStrap.RING_FORWARD, -WiiWristStrap.RING.y)))
		worst = maxf(worst, maxf(bone.distance_to(own), foot.distance_to(strap._wrist
			* Vector3(0, WiiWristStrap.RING_FORWARD, -WiiWristStrap.RING.y))))
	if worst > 0.003:
		print("[wiifit] the ring strays %.4f, bone %.4f foot %.4f" % [worst, wb, wf])
	return worst <= 0.003


# ── dangle/ ───────────────────────────────────────────────────────────────────

func _group_dangle() -> void:
	var got := await _strapped()
	var remote := got[0] as Wiimote
	var strap := got[1] as WiiWristStrap
	var ticks := await _settle(strap)
	_ok(ticks < 900, "dangle/hung on a still remote it comes to rest", "%d ticks" % ticks)
	var tail := strap.global_position
	_ok(_bone(strap, 0).distance_to(tail) < 0.004, "dangle/from the tail")
	var inside := 0.0
	for i in WiiWristStrap.COUNT:
		for k in 21:
			var p := remote.global_transform.affine_inverse() * _bone(strap, i).lerp(_bone(strap, i + 1), k / 20.0)
			if p.y > -0.015:
				inside = maxf(inside, 0.074 - p.z)
	_ok(inside < 0.0005, "dangle/down its end, not through it", "%.4f" % inside)
	var length := 0.0
	for i in WiiWristStrap.COUNT:
		length += _bone(strap, i).distance_to(_bone(strap, i + 1))
	_ok(absf(length - 0.24) < 0.005, "dangle/240 mm of it", "%.4f" % length)
	var end := _bone(strap, WiiWristStrap.COUNT)
	_ok(tail.y - end.y > 0.2 and Vector2(end.x - tail.x, end.z - tail.z).length() < 0.06,
		"dangle/straight down", str(end - tail))
	_ok(_bone(strap, 10).distance_to(_bone(strap, 10, true)) < 0.0001, "dangle/the band shut")
	var block := strap._block.global_position
	_ok(absf(block.distance_to(tail) - WiiWristStrap.BLOCK.x) < 0.006, "dangle/the lock at its place on it",
		"%.4f" % block.distance_to(tail))
	# Asleep, nothing is worked out; carried off, it wakes and comes along.
	var posed := strap._skeleton.get_bone_pose(8)
	strap._skeleton.set_bone_pose(8, Transform3D.IDENTITY)
	await _frames(5)
	_ok(strap._skeleton.get_bone_pose(8) == Transform3D.IDENTITY, "dangle/asleep it does no work")
	strap._skeleton.set_bone_pose(8, posed)
	remote.global_position += Vector3(0.1, 0.0, 0.0)
	await _frames(4)
	_ok(not strap._rope.is_sleeping(), "dangle/moved, it wakes")
	await _settle(strap)
	_ok(absf(_bone(strap, WiiWristStrap.COUNT).x - end.x - 0.1) < 0.02, "dangle/and hangs where the remote is")


# ── table/ ────────────────────────────────────────────────────────────────────

func _group_table() -> void:
	const TOP := 0.9
	_slab(TOP)
	var got := await _strapped(Vector3(AT.x, TOP + 0.03, AT.z))
	var remote := got[0] as Wiimote
	var strap := got[1] as WiiWristStrap
	remote.gravity_scale = 1.0
	remote.freeze = false
	remote.sleeping = false
	var ticks := await _settle(strap)
	_ok(ticks < 900, "table/on a table it comes to rest", "%d ticks" % ticks)
	var low := INF
	var high := -INF
	for i in range(1, WiiWristStrap.COUNT + 1):
		low = minf(low, _bone(strap, i).y - TOP)
		high = maxf(high, _bone(strap, i).y - TOP)
	_ok(low > 0.003, "table/on it and not through it", "lowest %.4f" % low)
	_ok(high < 0.02, "table/lying down", "highest %.4f" % high)
	# Off a remote it lies there as well, the loop at its head with it.
	remote.fittings()._strap_seat.drop_object()
	strap.gravity_scale = 1.0
	strap.global_position = Vector3(AT.x + 0.2, TOP + 0.1, AT.z)
	strap._rope.wake()
	await _frames(30)
	await _settle(strap)
	low = INF
	for i in WiiWristStrap.COUNT + 1:
		low = minf(low, _bone(strap, i).y - TOP)
	_ok(low > 0.002 and strap.global_position.y - TOP < 0.02, "table/by itself too", "lowest %.4f" % low)


# ── strap_shell/ ──────────────────────────────────────────────────────────────

func _group_strap_shell() -> void:
	var got := await _strapped()
	var remote := got[0] as Wiimote
	var strap := got[1] as WiiWristStrap
	for scene: String in ["wii_wheel", "wii_zapper"]:
		var shell := _make(scene, AT + Vector3.RIGHT * _made.size()) as WiiRemoteShell
		shell.freeze = true
		await _frames(2)
		shell._seat.pick_up_object(remote)
		await _frames(3)
		var way_out := shell.get_node(^"StrapExit") as Node3D
		_ok(strap._lay[0] == way_out, "strap_shell/%s: it leaves by its way out" % scene)
		await _settle(strap)
		var first: int = strap._lay[3]
		_ok(_bone(strap, first).distance_to(way_out.global_position) < 0.001, "strap_shell/%s: from there on it hangs" % scene)
		_ok(first * WiiWristStrap.STEP <= WiiWristStrap.BLOCK.x, "strap_shell/%s: the lock outside" % scene)
		# Behind the wheel, and beside the gun's 41 mm.
		var clear := INF
		for i in range(first, WiiWristStrap.COUNT + 1):
			var p := shell.global_transform.affine_inverse() * _bone(strap, i)
			clear = minf(clear, -0.0052 - p.z if scene == "wii_wheel" else p.x - 0.0205)
		_ok(clear > 0.001, "strap_shell/%s: clear of it" % scene, "%.4f" % clear)
		var h := await _hand("right")
		await _take(h, shell, shell.grip_anchor(false))
		_ok(remote._holding_ctrl == h["ctrl"] and not strap.is_worn(), "strap_shell/%s: held, still round no wrist" % scene)
		_combo(h, true)
		await _frames(3)
		_combo(h, false)
		shell._seat.drop_object()
		await _frames(3)
		_ok(strap._lay[0] == remote.fittings()._strap_seat, "strap_shell/%s: out of it, from the tail again" % scene)


# ── exits/ : with something behind the tail ───────────────────────────────────

func _group_exits() -> void:
	var got := await _strapped()
	var remote := got[0] as Wiimote
	var strap := got[1] as WiiWristStrap
	var nunchuk := _make("nunchuk", AWAY + Vector3.LEFT) as Nunchuk
	nunchuk.freeze = true
	await _frames(8)
	remote._expansion_port.pick_up_object(nunchuk.get_plug())
	await _frames(4)
	_ok(remote.get_nunchuk() == nunchuk and strap._lay[2] == Vector3.BACK, "exits/a Nunchuk's plug leaves it its way")
	remote._expansion_port.drop_object()
	var dongle := _make("motion_plus", AWAY + Vector3.LEFT * 2.0) as MotionPlus
	await _frames(2)
	remote._expansion_port.pick_up_object(dongle)
	await _frames(3)
	await _settle(strap)
	_ok(_highest(remote, strap, 0.0741) < -0.0125, "exits/a MotionPlus: down under it, not through it",
		"%.4f" % _highest(remote, strap, 0.0741))
	var h := await _hand("right")
	await _take(h, remote, remote.grip_anchor(false))
	_ok(strap.is_worn(), "exits/and still round the wrist")
	_combo(h, true)
	await _frames(3)
	_combo(h, false)
	remote._expansion_port.drop_object()
	var jacket := _jacket()
	await _frames(2)
	remote.fittings()._jacket_seat.pick_up_object(jacket)
	await _frames(3)
	_ok(strap._lay[2] == WiiWristStrap.EXIT_DOWN, "exits/a jacket: out by the slit in its back")
	await _settle(strap)
	_ok(_highest(remote, strap, 0.074) < -0.019, "exits/and not through its foot", "%.4f" % _highest(remote, strap, 0.074))


## How high the strap runs, in the remote's frame, past `z` along it and inside 5 cm of that.
func _highest(remote: Wiimote, strap: WiiWristStrap, z: float) -> float:
	var high := -INF
	for i in WiiWristStrap.COUNT:
		for k in 21:
			var p := remote.global_transform.affine_inverse() * _bone(strap, i).lerp(_bone(strap, i + 1), k / 20.0)
			if p.z > z and p.z < z + 0.045:
				high = maxf(high, p.y)
	return high


# ── jacket/ ───────────────────────────────────────────────────────────────────

func _group_jacket() -> void:
	var remote := _remote(AT)
	_still(remote)
	var jacket := _jacket()
	var right := await _hand("right")
	var seat := remote.fittings()._jacket_seat
	var cover_slot := CoverSlots.of(remote).slot(Wiimote.BATTERY_COVER)
	await _frames(3)
	await _put_on(right, jacket, seat)
	_eq(remote.fittings().jacket(), jacket, "jacket/slipped over, it is on")
	_ok((remote.global_transform.affine_inverse() * jacket.global_transform).origin.distance_to(WiiRemoteJacket.AT) < 0.0005,
		"jacket/at the modeled remote's root")
	_ok(not SeatedCollision.lent_shapes(remote, jacket).is_empty(), "jacket/the remote lies on it")
	_ok(not cover_slot.enabled, "jacket/the battery cover is shut under it")
	await _take(right, remote, remote.grip_anchor(false))
	_ok(remote._holding_ctrl == right["ctrl"] and _live(remote._power_button)
		and _live(remote._face_buttons["a"]), "jacket/its buttons and POWER are pressed as before")
	_combo(right, true)
	await _frames(3)
	_combo(right, false)
	await _frames(2)

	# SYNC: under the battery cover, and then only through a hole.
	seat.drop_object()
	await _frames(2)
	_ok(cover_slot.enabled, "jacket/off, the cover comes away again")
	var cover := cover_slot.picked_up_object
	cover_slot.drop_object()
	_ok(_syncs(remote), "jacket/(the cover off, SYNC is there)")
	seat.pick_up_object(jacket)
	await _frames(2)
	_ok(_syncs(remote), "jacket/through the hole it still is")
	jacket.sync_hole = false
	seat.drop_object()
	_ok(_syncs(remote), "jacket/(off again)")
	seat.pick_up_object(jacket)
	await _frames(2)
	_ok(not _syncs(remote), "jacket/and with no hole it is not")
	seat.drop_object()
	cover_slot.pick_up_object(cover)
	seat.pick_up_object(jacket)
	jacket.sync_hole = true
	_ok(not _syncs(remote), "jacket/nor through a cover")


## Whether a cap answers a finger or a laser.
func _live(button: VRButton) -> bool:
	return button.collision_layer != 0


func _syncs(remote: Wiimote) -> bool:
	return remote._sync_button.visible


# ── jacket_dongle/ ────────────────────────────────────────────────────────────

func _group_jacket_dongle() -> void:
	var remote := _remote(AT)
	_still(remote)
	var short := _jacket()
	var long := _jacket("clear_motionplus")
	var dongle := _make("motion_plus", AWAY + Vector3.LEFT) as MotionPlus
	var nunchuk := _make("nunchuk", AWAY + Vector3.LEFT * 2.0) as Nunchuk
	nunchuk.freeze = true
	await _frames(8)
	var seat := remote.fittings()._jacket_seat
	var port := remote._expansion_port
	_ok(not short.for_motion_plus and long.for_motion_plus, "jacket_dongle/the variant says which is the long one")
	_ok(seat.can_preview(short) and not seat.can_preview(long), "jacket_dongle/a bare remote takes the short one")
	seat.pick_up_object(short)
	await _frames(2)
	_ok(not port.can_preview(dongle), "jacket_dongle/no MotionPlus goes in behind it")
	_ok(port.can_preview(nunchuk.get_plug()), "jacket_dongle/a Nunchuk's plug does, by the flap")
	seat.drop_object()
	await _frames(2)
	_ok(port.can_preview(dongle), "jacket_dongle/(off, it does)")
	port.pick_up_object(dongle)
	await _frames(2)
	_ok(not seat.can_preview(short) and seat.can_preview(long), "jacket_dongle/with one in, only the long one goes on")
	seat.pick_up_object(long)
	await _frames(2)
	_ok(not port.can_pick_up(nunchuk) and not dongle.can_pick_up(nunchuk), "jacket_dongle/and holds it in")
	_ok(dongle._expansion_port.can_preview(nunchuk.get_plug()), "jacket_dongle/its own socket open")
	seat.drop_object()
	await _frames(2)
	_ok(port.can_pick_up(nunchuk) and dongle.enabled, "jacket_dongle/off, it comes out")


# ── jacket_reach/ : who gets a grip or a laser ────────────────────────────────

func _group_jacket_reach() -> void:
	var remote := _remote(AT)
	_still(remote)
	var jacket := _jacket()
	await _frames(2)
	var seat := remote.fittings()._jacket_seat
	seat.pick_up_object(jacket)
	await _frames(4)
	for z: float in [-0.05, 0.0, 0.012, 0.05, 0.09]:
		_ok(not _reach(seat, remote.global_transform * Vector3(0, 0, z)), "jacket_reach/a fist round it at %.3f takes the remote" % z)
	_ok(_reach(seat, remote.global_transform * Vector3(0, 0, -0.105)), "jacket_reach/one at its nose, the jacket")
	_eq(_pointed(remote, Vector3(0.1, -0.005, 0.0), Vector3.LEFT), remote, "jacket_reach/a laser on its side has the remote")
	_eq(_pointed(remote, Vector3(0.0, 0.1, -0.08), Vector3.DOWN), jacket, "jacket_reach/on its nose, the jacket")
	seat.drop_object()
	await _frames(3)
	jacket.global_position = AT + Vector3.RIGHT
	await _frames(3)
	_eq(_pointed(jacket, Vector3(0.1, 0.012, 0.03), Vector3.LEFT), jacket, "jacket_reach/off, anywhere on it")


func _pointed(of: Node3D, from: Vector3, way: Vector3) -> Node:
	var start := of.global_transform * from
	var query := PhysicsRayQueryParameters3D.create(start, start + of.global_transform.basis * way * 0.3, 1048576)
	var hit := of.get_world_3d().direct_space_state.intersect_ray(query)
	return (hit["collider"] as Node).get_parent() if not hit.is_empty() else null


# ── jacket_shell/ ─────────────────────────────────────────────────────────────

func _group_jacket_shell() -> void:
	var remote := _remote(AT)
	_still(remote)
	var jacket := _jacket()
	var wheel := _make("wii_wheel", AT + Vector3.LEFT) as WiiWheel
	var gun := _make("wii_zapper", AT + Vector3.LEFT * 2.0) as WiiZapper
	await _frames(2)
	var seat := remote.fittings()._jacket_seat
	_ok(wheel._seat.can_preview(remote) and gun._seat.can_preview(remote), "jacket_shell/(bare, it goes in either)")
	seat.pick_up_object(jacket)
	await _frames(2)
	_ok(not wheel._seat.can_preview(remote) and not gun._seat.can_preview(remote), "jacket_shell/jacketed, in neither")
	seat.drop_object()
	await _frames(2)
	wheel._seat.pick_up_object(remote)
	await _frames(2)
	_ok(not seat.can_preview(jacket), "jacket_shell/and none goes on it in there")
	_ok(not CoverSlots.of(remote).slot(Wiimote.BATTERY_COVER).enabled, "jacket_shell/(its cover shut by the wheel)")
	wheel._seat.drop_object()
	await _frames(2)
	_ok(CoverSlots.of(remote).slot(Wiimote.BATTERY_COVER).enabled, "jacket_shell/(and free out of it)")


# ── sleeve/ ───────────────────────────────────────────────────────────────────

## Every two faces that share an edge run along it opposite ways: they front one way.
func _group_sleeve() -> void:
	for variant: String in ["", "clear_motionplus"]:
		var jacket := _jacket(variant)
		var at := (jacket._body.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var edges := {}
		for i in range(0, at.size(), 3):
			for k in 3:
				var a := Vector3i((at[i + k] * 1e6).round())
				var b := Vector3i((at[i + (k + 1) % 3] * 1e6).round())
				if a == b:
					continue
				var key := [a, b] if a < b else [b, a]
				edges[key] = (edges.get(key, []) as Array) + [a < b]
		var bad := 0
		var pairs := 0
		for key: Array in edges:
			var ways: Array = edges[key]
			if ways.size() == 2:
				pairs += 1
				if ways[0] == ways[1]:
					bad += 1
		_ok(pairs > 500 and bad == 0, "sleeve/%s: its faces all front outward together" % jacket.name, "%d of %d" % [bad, pairs])
		var box := jacket._body.mesh.get_aabb()
		_ok(absf(box.size.x - 0.054) < 0.001 and absf(box.size.z - (0.208 if variant else 0.16)) < 0.001,
			"sleeve/%s: its size" % jacket.name, str(box.size))


# ── fit_save/ ─────────────────────────────────────────────────────────────────

func _group_fit_save() -> void:
	var got := await _strapped()
	var remote := got[0] as Wiimote
	_made.erase(got[1])
	(got[1] as Node).free()
	await _frames(2)
	var strap := _strap("gray_sync")
	var jacket := _jacket("clear_motionplus")
	var dongle := _make("motion_plus", AWAY + Vector3.LEFT) as MotionPlus
	var spare := _strap()
	await _frames(2)
	remote._expansion_port.pick_up_object(dongle)
	remote.fittings()._strap_seat.pick_up_object(strap)
	remote.fittings()._jacket_seat.pick_up_object(jacket)
	await _frames(3)
	var sp := ScenePersistence.new()
	# What is on the remote is named before it, and after it.
	for ids: Dictionary in [{jacket: 1, strap: 2, remote: 3, dongle: 4, spare: 5}, {remote: 1, dongle: 2, jacket: 3, strap: 4, spare: 5}]:
		var room: Array = []
		for thing: Node in ids:
			room.append(sp.serialize_node(thing, int(ids[thing]), ids))
		room = JSON.parse_string(JSON.stringify(room)) as Array
		var root := Node3D.new()
		root.position = Vector3(0, 20, 0)
		add_child(root)
		_made.append(root)
		var back := sp.instantiate_objects(root, room)
		await _frames(30)
		var r := back.get(ids[remote]) as Wiimote
		var j := back.get(ids[jacket]) as WiiRemoteJacket
		var s := back.get(ids[strap]) as WiiWristStrap
		_ok(r != null and j != null and s != null, "fit_save/all come back", str(back.keys()))
		if r == null or j == null or s == null:
			return
		_ok(r.fittings().strap() == s and r.fittings().jacket() == j, "fit_save/both on the remote")
		_ok(s.model_variant == "gray_sync" and j.for_motion_plus, "fit_save/each its own variant")
		_ok(r.get_motion_plus() == back.get(ids[dongle]) and not r.get_motion_plus().enabled, "fit_save/the MotionPlus held in")
		_ok((back.get(ids[spare]) as WiiWristStrap)._remote == null, "fit_save/the one lying about on nothing")
		root.queue_free()
		await _frames(2)


# ── rows/ ─────────────────────────────────────────────────────────────────────

func _group_rows() -> void:
	for systemid: String in ["wii", "wiiu"]:
		for token: String in ["wii_wrist_strap", "wii_remote_jacket"]:
			var row := _row(systemid, token)
			_ok((row.get("variants", []) as Array).size() == 2, "rows/%s: %s, in two kinds" % [systemid, token], str(row))
	# A mod that dresses one offers its own list in place of the stand-in's.
	var mine := [{"id": "clear", "label": "Clear", "color": Color.WHITE}, {"id": "red", "label": "Red", "color": Color.RED},
		{"id": "black_motionplus", "label": "Black", "color": Color.BLACK}]
	_eq(SpawnCatalog.register_mod_row_variants("wii_remote_jacket", mine, "test.jackets"), "", "rows/a mod's list is taken")
	var ids: Array = (_row("wii", "wii_remote_jacket").get("variants", []) as Array).map(func(v: Dictionary) -> String: return v["id"])
	_eq(ids, ["clear", "red", "black_motionplus"], "rows/and stands for the stand-in's")
	SpawnCatalog._offered_variants.erase("wii_remote_jacket")
	_ok(_jacket("black_motionplus").for_motion_plus and not _jacket("red").for_motion_plus, "rows/its long one is long with no code")


func _row(systemid: String, token: String) -> Dictionary:
	for item: Variant in SpawnCatalog.items_for(systemid):
		if item is Dictionary and str((item as Dictionary).get("spawn", "")) == token:
			return item
	return {}


# ── soft/ : a mod's own band on the game's bones ──────────────────────────────

func _group_soft() -> void:
	var strap := _strap()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.01, 0.006, 0.17)
	mesh.subdivide_depth = 20
	var mat := StandardMaterial3D.new()
	mesh.material = mat
	var part := MeshInstance3D.new()
	part.mesh = mesh
	var holder := Node3D.new()
	holder.add_child(part)
	strap.bend(part, Transform3D(Basis.IDENTITY, WiiWristStrap.BAND_AT + Vector3(0, 0, 0.0865)))
	holder.free()
	_ok(is_instance_valid(part) and part.get_parent() == strap._skeleton and part.skin != null, "soft/hung on the bones")
	_eq(part.get_active_material(0), mat, "soft/in its own material")
	var arrays := (part.mesh as ArrayMesh).surface_get_arrays(0)
	var at := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var bones := arrays[Mesh.ARRAY_BONES] as PackedInt32Array
	var weights := arrays[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array
	var worst := 0.0
	var crossed := 0
	for v in at.size():
		var where := 0.0
		for k in 4:
			var w := weights[v * 4 + k]
			where += w * WiiWristStrap._place(bones[v * 4 + k]) * WiiWristStrap.STEP
			if w > 0.01 and bones[v * 4 + k] >= WiiWristStrap.PARTS_AT \
					and (bones[v * 4 + k] > WiiWristStrap.COUNT) != (at[v].y < 0.0):
				crossed += 1
		worst = maxf(worst, absf(where - at[v].z))
	_ok(worst < 0.0001, "soft/each point on the bones either side of it", "%.5f" % worst)
	_eq(crossed, 0, "soft/each layer on its own")


# ── shadow/ : what swings takes its shadow along ──────────────────────────────

func _group_shadow() -> void:
	# QualityManager's, which a headless run has none of.
	var was := ShadowMerge.enabled
	ShadowMerge.enabled = true
	var merge := ShadowMerge.new()
	add_child(merge)
	_made.append(merge)
	var strap := _strap()
	# A mod's lock, hung where the class says, and one fixed on the strap itself.
	var mine := _slab_part(strap.get_node(^"LockSlide") as Node3D, "Clip")
	_slab_part(strap, "FixedA")
	var fixed := _slab_part(strap, "FixedB")
	var ok := await _wait_until(func() -> bool: return fixed.has_meta(ShadowMerge.META_PART), 6.0)
	_ok(ok, "shadow/(the strap was looked at: its fixed parts throw one shadow)")
	for part: MeshInstance3D in [strap.get_node(^"BlockJoint/Block"), strap.get_node(^"LockSlide/Slide"), mine]:
		_ok(part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and not part.has_meta(ShadowMerge.META_PART),
			"shadow/%s throws its own, not one fixed where it first was" % part.name)
	ShadowMerge.enabled = was


func _slab_part(onto: Node3D, part_name: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = BoxMesh.new()
	(part.mesh as BoxMesh).size = Vector3(0.01, 0.004, 0.01)
	onto.add_child(part)
	return part
