## Keep the tray solid to loose coins while XRTools makes held objects intangible.
## A kinematic coin-only shell carries contacts; coins move, sleep and spill through Jolt.
## Lives on the box, including when it is removed from or swapped between cabinets.
##
## THE BOX IS NEVER MOVED FROM HERE. It is wherever its hand, ray or slot put it, at full speed, as any held thing is. What may
## lag is the shell (_guard), which nobody sees: it follows the box (eased and capped while the box is carried, so a wall never
## crosses a coin between two steps; exactly, while it is seated), and each coin in it is DRAWN at the place in the drawn tray
## that its body has in the shell (_draw_coins). Until 2026-11-17 the box itself was eased and then redrawn at the shell's
## pose, which is one tick old: the box's pose was both what the shell was sent to and what came back from it a tick later.
## Seated, nothing else wrote the box (a grab driver at rest writes nothing), so its last two poses traded places for ever
## (the owner: "jumping up in to the cabinet in an odd area and then back down every other frame"), and its coins were thrown
## by a floor that jumped with it. Carried, it trailed the hand (30 ms, 3 m/s at most) and the ray.
extends Node

var _box: XRToolsPickable
const COUNT_META := &"cash_coins"
## Which coins the box holds (ArcadeCoins keys, one per coin lying in it, refreshed by watch()): a save keeps them, so a
## quarter put in comes back a quarter.
const KINDS_META := &"cash_kinds"
const LIMIT := 60
var tokens: Array[RigidBody3D] = []
var _tray: MeshInstance3D
var _inner: AABB
var _restored := false
var _watch_time := 0.0
var _arriving: Dictionary = {}
var _guard: AnimatableBody3D
var _guard_shapes: Array[CollisionShape3D] = []
var _last_tray := Transform3D.IDENTITY
var _thickness := -1.0
var _peak_travel := 0.0
var _travel_hold := 0
## How the box is held. LOOSE: its own walls hold its coins. CARRIED (a hand, a ray) and SEATED (a snap zone): the shell does.
enum Mode { LOOSE, CARRIED, SEATED }
var _mode := Mode.LOOSE
## Where the SHELL is sent this tick, as a pose of the box: the box's own unless it is carried.
var _follow := Transform3D.IDENTITY
var _follow_v := Vector3.ZERO
var _follow_w := Vector3.ZERO
## The tray in the box's frame.
var _tray_local := Transform3D.IDENTITY
## [coin, its drawn mesh] by the coin's instance id, for the coins of this box and those still easing back onto their bodies
## after leaving it.
var _meshes: Dictionary = {}
## Whether any of them is drawn off its body.
var _drawn_off := false
## A coin in a HELD box (in a hand, on a ray, or seated in a cabinet that is itself carried) IGNORES THE ROOM, as the box
## does: it meets the shell and the other coins in the tray, and nothing else, until it leaves the tray (over the rim: poured
## or thrown) or the box is let go. The owner, 2026-12-08: "sometimes the coins fall through the wall of the box alot", while
## carrying a box or setting it down; asked what a held box's coins should do where the box passes through a table or a
## cabinet, "Coins stay in the box".
##
## From 2026-11-17 until then they met the room one-way (pushed by it, pushing nothing: the owner then, "the coins should
## have collision just like any other object") and whatever blocked one scraped it out through the tray's sheet. A held box
## passes through the room, and a hand in a headset is stopped by nothing, so nearly every set-down dips the tray into the
## table top: the table pushed the whole pile up and out (arcade_cash_leak_probe `dip`: 30 of 30 and 60 of 60 gone), and a
## box carried through the corner of anything lost what that corner swept (`brush`: 22 of 30, 56 of 60 through the wall).
##
## Its layer is still one no body's mask has (XRPickable, 19: a hand's grab area finds it there; and the tray's, by which
## the coins in the tray meet each other), so a loose coin of the room's that touches one is pushed by it and pushes nothing.
const HELD_COIN_LAYER := (1 << 18) | ArcadeToken.TRAY_LAYER
## What a coin in a held box meets: the shell and the tray's other coins.
const HELD_COIN_MASK := ArcadeToken.TRAY_LAYER
## Whether the box's coins are on that layer now: the box is carried, or seated in a thing that is itself carried.
var _one_way := false
## Every coin is looked at on the next pass, asleep or not (what it may touch has changed).
var _all_coins := false
## The slot the box is seated in, and the body that slot is part of.
var _slot: Node = null
var _slot_body: PhysicsBody3D = null
## The cabinet the coins in a SEATED tray do not meet at all: its slot's. A cabinet's collision stands within a millimetre or
## two of its box (18 to 28 of 30 seated coins are in contact with it, at rest).
var _home: PhysicsBody3D = null
## The coins excepted from _home, by instance id.
var _home_coins: Dictionary = {}
## The most a coin in a held tray moves against the shell, metres per second (one sliding or pouring is under 2).
const MAX_COIN_SPEED := 3.0
## Which container each coin lying in one is the coin of, by the coin's instance id: a coin is one container's at a time (a
## cup stood in a pail, a box over a bucket).
static var _owners := {}
## A round container (a cup, a pail) in the tray's frame, its axis +Y through the origin: {"r0", "r1"} its inside radius at
## its floor and at its rim, {"y0", "y1"} its inside floor and its rim, "sides" how many flat walls its shell has. Empty for a
## box (the tray's bounds, its sheet CASH_SHEET).
var _round := {}
var _sound_pitch := 1.0
var _quiet_until := 0
var _spill_count := 0
var _spill_start := 0
var _next_pour := 0
const FOLLOW_TAU := 0.03
const MAX_CARRY_SPEED := 3.0
const MAX_CARRY_TURN := 12.0
## The most the shell's speed changes, metres per second squared: what its coins feel, whatever the box does. A seated box
## stays in its seat until the hand is some 10 cm out (the socket's hold, as for every seated thing) and then catches the hand
## up at 2 to 6 m/s; eased by FOLLOW_TAU alone the shell went after it at 2 to 6 g, and an ordinary pull threw coins out of the
## tray and against the cabinet (0 to 7 of 30, measured). The shell is not seen, so it may take its time.
const MAX_CARRY_ACCEL := 8.0
## And the slowing it plans for as it closes on the box, a little less, so that it can keep to it and not run past.
const MAX_CARRY_BRAKE := MAX_CARRY_ACCEL * 0.8
## The shell is ON the box once it is this near and this slow (metres or radians, and per second): at rest nothing is offset.
const ARRIVED := 0.00001
const ARRIVED_SPEED := 0.001
## How fast a coin that has left the tray (or was taken by a hand) is drawn back onto its body, per second (~0.1 s).
const DRAW_BACK_RATE := 12.0


func _ready() -> void:
	_box = get_parent() as XRToolsPickable
	_follow = _box.global_transform
	process_physics_priority = 100
	_box.picked_up.connect(_held)
	_box.dropped.connect(_let_go)
	_box.picked_up.connect(_wake.unbind(1))
	_box.dropped.connect(_wake.unbind(1))
	_refresh()


func _held(_what: Node3D) -> void:
	_refresh()


## Let go a little way into what it should stand on (a table top, the floor, a shelf: nothing stops a hand in a headset, and
## a held box passes through the room), the box is lifted out onto it before anything else looks: its coins come with it
## (the hold's end, _hand_off, on the next tick), not pressed between the tray and the table by the solver's way out.
## HeldObjectPhysics.lift_out's rule: a support, upward, and no further than the tray is tall. Asked with the tray's whole
## bounds as one solid, so the way out of a thick top is up, not down through it (its floor alone is a sheet).
func _let_go(_what: Variant = null) -> void:
	if not is_instance_valid(_tray) or _box.freeze or _box.is_picked_up():
		return
	var b := _tray.mesh.get_aabb()
	if _lift_probe == null:
		_lift_probe = CollisionShape3D.new()
		_lift_probe.name = "CashLiftProbe"
		_lift_probe.disabled = true
		var solid := BoxShape3D.new()
		solid.size = b.size
		_lift_probe.shape = solid
		_box.add_child(_lift_probe)
	_lift_probe.transform = _box.global_transform.affine_inverse() * _tray.global_transform * Transform3D(Basis.IDENTITY, b.get_center())
	HeldObjectPhysics.lift_out(_box, _lift_probe, _box.original_collision_mask, b.size.y + 0.02)


var _lift_probe: CollisionShape3D = null


## The shell where the box is held now, outside the tick (taken into a hand, dressed).
func _refresh() -> void:
	_follow_box(0.0)
	_sync()


## Seated in a cabinet that stands, its shell on it and every coin asleep: nothing below has anything to do (sixteen cabinets'
## boxes went through all of it every tick). What ends it is asked here each tick; `watch` runs on as it did.
func _is_idle() -> bool:
	if _mode != Mode.SEATED or _one_way or _all_coins or _drawn_off or _peak_travel > 0.000001 \
			or not is_instance_valid(_tray) or not _box.freeze or (_box.collision_layer & 4) != 0 \
			or _box.global_transform != _follow or _tray.global_transform != _idle_tray \
			or _box.get_picked_up_by() != _slot or not _slot is XRToolsSnapZone or _seat_carried():
		return false
	for token in tokens:
		if not is_instance_valid(token) or token.freeze or not token.sleeping:
			return false
	for id: int in _nearby:
		if not _inside.has(id):
			return false
	return true


## The tray where the last whole tick found it.
var _idle_tray := Transform3D.IDENTITY
## Tells when the tray has moved, with its box or in it, and which tray it is on.
var _pose: PoseWatch = null
var _pose_of: MeshInstance3D = null


func _wake() -> void:
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	if _is_idle():
		_watch_at(delta)
		# Nothing in it and nothing near it: there is nothing to look for until it is moved, taken or given a coin (_wake).
		if tokens.is_empty() and _nearby.is_empty() and _pose_of == _tray and is_instance_valid(_pose):
			set_physics_process(false)
		return
	# Ray grabs do not emit the body's picked_up, so how it is held is read here, after the drivers.
	_follow_box(delta)
	_sync()
	_contain()
	_draw_coins(delta)
	for token in tokens:
		if is_instance_valid(token):
			token.continuous_cd = not _box.freeze
	if is_instance_valid(_tray):
		_idle_tray = _tray.global_transform
	_watch_at(delta)


func _watch_at(delta: float) -> void:
	_watch_time += delta
	if _watch_time >= 0.25:
		_watch_time = 0.0
		watch()


## Where the shell goes this tick. Held (carried, or seated), it is eased after the box: a hand's or a ray's pose otherwise
## jumps the collision wall through a coin between solver steps, and so does a slot's as it takes the box (let go 6 cm from
## its seat, the box is in it the next tick: sent there with it, the shell's floor came up through the pile and threw all
## thirty coins out, arcade_cash_leak_probe `seat`, 2026-12-08; until then a seated shell was sent the box's own pose). On
## the box, at rest, it IS the box's pose (ARRIVED). Loose, it is the box's own pose. The box is only READ.
func _follow_box(delta: float) -> void:
	var now := _box.global_transform
	var mode := Mode.LOOSE
	if _box.freeze and (_box.collision_layer & 4) == 0:
		mode = Mode.SEATED if _box.get_picked_up_by() is XRToolsSnapZone else Mode.CARRIED
	var was := _mode
	if mode != _mode:
		# A hold that ends ends with the shell wherever its easing had it: the box's own walls take over, where the box is.
		if mode == Mode.LOOSE:
			_hand_off(now, mode)
		# One that starts takes every coin lying in the tray with it, where the box stood a tick ago (_follow), as they do.
		if _mode == Mode.LOOSE and is_instance_valid(_tray):
			adopt((_follow * _tray_local).affine_inverse())
		_mode = mode
	_set_home(_home_for(mode))
	if mode == Mode.LOOSE:
		# A loose box that was PUT somewhere (let go inside a table, HeldObjectPhysics steps it out toward the player in one
		# move; fallen out of the room, it is brought back): its coins go with it. Its own walls hold them only while it moves
		# as a body does; put 60 cm away, it left all thirty in the table (arcade_cash_leak_probe `dip`).
		var step := _follow.origin.distance_to(now.origin)
		if was == Mode.LOOSE and step > JUMP and step > 2.0 * _box.linear_velocity.length() * delta + 0.01:
			_jump_coins(_follow, now)
		_follow = now
		_follow_v = Vector3.ZERO
		_follow_w = Vector3.ZERO
	else:
		_ease_to(now, delta)
	# The coins ignore the room while the box is carried, while its seat is, and while the shell is still on its way to a seat.
	var one_way := mode == Mode.CARRIED or (mode == Mode.SEATED and (_seat_carried() or not _follow.is_equal_approx(now)))
	if one_way != _one_way:
		_one_way = one_way
		_all_coins = true
		if not one_way:
			_room_coins()


func _ease_to(now: Transform3D, delta: float) -> void:
	var w := 1.0 / FOLLOW_TAU
	# Toward the box at the speed its distance allows (eased in over FOLLOW_TAU when near, never faster than it can stop from
	# when far, MAX_CARRY_SPEED at most), its speed changed by MAX_CARRY_ACCEL at most. It stays BEHIND the box, on the way the
	# box came: no lead from the box's own speed, which would carry it on past a box that stops.
	var to := now.origin - _follow.origin
	var dist := to.length()
	var close := minf(minf(dist * w, sqrt(2.0 * MAX_CARRY_BRAKE * dist)), MAX_CARRY_SPEED)
	var want_v := to / dist * close if dist > 0.0000001 else Vector3.ZERO
	_follow_v = _follow_v.move_toward(want_v, MAX_CARRY_ACCEL * delta)
	_follow.origin += _follow_v * delta
	var turn := now.basis.orthonormalized().get_rotation_quaternion() * _follow.basis.orthonormalized().get_rotation_quaternion().inverse()
	if turn.w < 0:
		turn = -turn
	var angle := turn.get_angle()
	var error := turn.get_axis() * angle if angle > 0.00001 else Vector3.ZERO
	_follow_w += (error * w*w - _follow_w * 2*w) * delta
	_follow_w = _follow_w.limit_length(MAX_CARRY_TURN)
	if _follow_w.length() > 0.00001:
		_follow.basis = Basis(_follow_w.normalized(), _follow_w.length() * delta) * _follow.basis
	_follow.basis = _follow.basis.orthonormalized().scaled(now.basis.get_scale())
	if _follow.origin.distance_to(now.origin) < ARRIVED and error.length() < ARRIVED \
			and _follow_v.length() < ARRIVED_SPEED and _follow_w.length() < ARRIVED_SPEED:
		_follow = now
		_follow_v = Vector3.ZERO
		_follow_w = Vector3.ZERO


## Further than this in a tick, and more than twice what its speed accounts for, a loose box was put where it is.
const JUMP := 0.03


## The coins in a loose box that was put from `from` to `to` go with it, as they lie, their motion turned with it.
func _jump_coins(from: Transform3D, to: Transform3D) -> void:
	if not is_instance_valid(_tray):
		return
	var move := to * from.affine_inverse()
	var turn := move.basis.orthonormalized()
	var frame := (from * _tray_local).affine_inverse()
	for token in tokens:
		if not is_instance_valid(token) or token.freeze:
			continue
		var at := token.global_transform
		if not _near(frame * at.origin, 0.01):
			continue
		token.global_transform = Transform3D(turn * at.basis, move * at.origin)
		token.linear_velocity = turn * token.linear_velocity
		token.angular_velocity = turn * token.angular_velocity
		token.reset_physics_interpolation()


## The body the box's slot is part of (a cabinet), or null.
func _seat_body() -> PhysicsBody3D:
	var slot: Node = _box.get_picked_up_by()
	if slot != _slot:
		_slot = slot
		_slot_body = _body_of(slot)
	return _slot_body if is_instance_valid(_slot_body) else null


func _body_of(node: Node) -> PhysicsBody3D:
	var n := node
	while n != null and not n is PhysicsBody3D:
		n = n.get_parent()
	return n as PhysicsBody3D


## Whether the thing the box is seated in is itself in a hand (a cabinet carried with its tray in it).
func _seat_carried() -> bool:
	var body := _seat_body() as RigidBody3D
	return body != null and body.freeze and (body.collision_layer & 4) == 0


## The cabinet the tray's coins do not meet: its seat's.
func _home_for(mode: Mode) -> PhysicsBody3D:
	return _seat_body() if mode == Mode.SEATED else null


func _set_home(body: PhysicsBody3D) -> void:
	if body == _home:
		return
	for id: int in _home_coins:
		var coin: Variant = _home_coins[id]
		if is_instance_valid(coin) and is_instance_valid(_home):
			(coin as PhysicsBody3D).remove_collision_exception_with(_home)
	_home_coins.clear()
	_home = body
	_all_coins = true


## Whether a coin in the tray meets _home: not while it is in the tray.
func _keep_home(token: RigidBody3D, in_tray: bool) -> void:
	var id := token.get_instance_id()
	var excepted := _home_coins.has(id)
	var want := in_tray and is_instance_valid(_home)
	if want == excepted:
		return
	if want:
		token.add_collision_exception_with(_home)
		_home_coins[id] = token
	else:
		if is_instance_valid(_home):
			token.remove_collision_exception_with(_home)
		_home_coins.erase(id)


## ── Containment ──────────────────────────────────────────────────────────────
##
## A COIN IN THE TRAY LEAVES IT OVER THE RIM OR NOT AT ALL. Each tick every coin of the tray's that is in it (_inside) is
## held to the tray's inside by its geometry: where its disc stands through the floor or a wall under the rim, it is put
## back on that face and keeps none of its speed into it. The solver alone does not promise that. Jolt lets two bodies rest
## up to 20 mm into each other before it pushes them apart (its penetration slop; the project's default, and every other
## thing in the room is tuned to it), a coin is 3 mm thick, a cash box's sheet 1.5 mm and a bucket's wall 3: a pile's weight,
## a set-down or a drop left coins standing half through the floor (the owner, 2026-12-08: "it will visually clip through
## sometimes ... is this because of penetration slop?": yes) and, in a cup or a pail that was let go, out through the wall or
## floor altogether (arcade_coin_bucket_drop_probe before this: the pail lost 7 to 60 of 60 on six of eight ways of letting
## it go, the cup 3 and 4 of 30 on two; the owner: "still seeing a lot of coins fall through the cups and pails as i drop it
## on a table. is there a better approach here?"). Thicker walls do not answer it (the shell's are 20 mm and more; a loose
## bucket's own cannot be thicker than what is drawn without a ring nothing can be set down in).
##
## Which coins: the tray's own (`tokens`) that are IN it. One becomes that when its middle lies in the tray (_lies_in) and
## stops when its middle is over the rim; in between nothing else ends it, so a coin thrown through a wall in one step is
## back in the next. A coin over the rim, beside the tray or in a hand is never touched.
var _inside := {}
## A COIN AT REST IS NOT MOVED FROM HERE. In a full pail the coins lie pressed into each other and into its faces by a
## millimetre or two, five at the most (the slop again: arcade_coin_squirm_probe, 180 coins in a pail and 60 in a cup, one
## coin in nine over 1 mm through a face at rest, the deepest 5.1): that IS the pile's rest, and a coin put back on the face
## is pressed into its neighbors, which push it out again. The first cut held every coin to the face itself, tick by tick
## (and measured it as a square-edged disc where its body has a beveled rim), and the pile never slept: the owner,
## 2026-12-08, "they tend to squirm around a bit when its rather tight in there"; all 180 awake after 8 s at 13 mm/s, against
## none without the pass. So the body is put back only when it is GOING out (through a face by CONTAIN_SLACK and still
## moving out at CONTAIN_GOING, metres per second: a drop, a throw, a tunnel) or is DEEP (CONTAIN_DEEP, past what a pile's
## rest is: it is put back to just inside that), and is left CONTAIN_REST in. What a resting coin stands through a face is
## taken out of how it is DRAWN instead (_nudge, by the coin's id: its mesh is drawn on the face, from CONTAIN_SEEN), which
## moves nothing and wakes nothing.
const CONTAIN_SLACK := 0.001
const CONTAIN_REST := 0.0004
const CONTAIN_GOING := 0.05
const CONTAIN_DEEP := 0.007
const CONTAIN_FLAT := 0.003
const CONTAIN_SEEN := 0.0002
var _nudge := {}
## Further from the tray than this, a coin was not thrown through its wall (a step carries one 5 cm at the very most): it
## was PUT there (fallen out of the room and brought back, moved by a load or a test), and is no coin of the tray's.
const CONTAIN_REACH := 0.08


func _contain() -> void:
	if not _restored or not is_instance_valid(_tray) or (tokens.is_empty() and _nearby.is_empty()):
		return
	var shell_holds := coin_layer_active()
	var tray := tray_frame()
	var to_tray := tray.affine_inverse()
	# A loose coin on its way in is the tray's from the tick its middle is in it (_watch_mouth), not a quarter second on.
	for near_id: int in _nearby.keys():
		var coin: Variant = _nearby[near_id]
		if not is_instance_valid(coin):
			_nearby.erase(near_id)
		elif not _inside.has(near_id):
			_adopt_one(coin as ArcadeToken, to_tray)
	if tokens.is_empty():
		return
	var scale := tray.basis.get_scale().x
	if scale < 0.0001:
		return
	var round := not _round.is_empty()
	var lo := Vector3.ZERO
	var hi := Vector3.ZERO
	var rim := _rim()
	if not round:
		var b := _tray.mesh.get_aabb()
		lo = b.position + Vector3.ONE * ArcadeCabinetFromModel.CASH_SHEET
		hi = b.end - Vector3(ArcadeCabinetFromModel.CASH_SHEET, 0.0, ArcadeCabinetFromModel.CASH_PULL + ArcadeCabinetFromModel.CASH_SHEET)
	var half := ArcadeToken.DISC_HEIGHT * 0.5 / scale
	var bevel := ArcadeToken.RIM_BEVEL / scale
	var frames := Engine.get_physics_frames()
	var moving := 0
	var energy := 0.0
	var pivot := _guard.global_position if shell_holds else _box.global_position
	var lin := _follow_v if shell_holds else _box.linear_velocity
	var ang := _follow_w if shell_holds else _box.angular_velocity
	for token in tokens:
		if not is_instance_valid(token):
			continue
		var id := token.get_instance_id()
		if token.freeze:
			_inside.erase(id)
			_drop_nudge(id)
			continue
		var at := token.global_transform
		var c := to_tray * at.origin
		if not _inside.has(id):
			if not _lies_in(c):
				continue
			_inside[id] = true
		elif (c.y > rim + RIM_CLEAR and frames >= int(_arriving.get(id, 0))) or not _near(c, CONTAIN_REACH / scale):
			if frames >= _quiet_until and c.y > rim:
				_spill(frames)
			_inside.erase(id)
			_drop_nudge(id)
			continue
		if token.sleeping:
			continue
		var n := (to_tray.basis * at.basis.y).normalized()
		var r := ArcadeCoins.radius((token as ArcadeToken).coin_kind) / scale if token is ArcadeToken else ArcadeCoinModule.COIN_RADIUS / scale
		# How far the disc reaches along each of the tray's axes from its middle: its body's own shape (ArcadeToken.disc_shape:
		# its rim on its middle plane, each face's edge RIM_BEVEL in).
		var ex := _reach(n.x, r, half, bevel)
		var ey := _reach(n.y, r, half, bevel)
		var ez := _reach(n.z, r, half, bevel)
		var push := Vector3.ZERO
		# (a disc that stands over the rim is on its way out over it: only its middle is held to the walls)
		var clear := c.y + ey > rim
		if round:
			var y0 := float(_round["y0"])
			push.y = maxf(0.0, y0 - (c.y - ey))
			var wall := lerpf(float(_round["r0"]), float(_round["r1"]), clampf((c.y - y0) / (rim - y0), 0.0, 1.0))
			var out := Vector2(c.x, c.z)
			var far := out.length()
			if far > 0.0001:
				var u := out / far
				var reach := far
				if not clear:
					# (toward the wall, and across it: a disc on edge, flat to the wall, reaches furthest at its two sides)
					var along := _reach(n.x * u.x + n.z * u.y, r, half, bevel)
					var across := _reach(n.z * u.x - n.x * u.y, r, half, bevel)
					reach = maxf(far + along, sqrt(far * far + across * across))
				if reach > wall:
					push.x = -u.x * (reach - wall)
					push.z = -u.y * (reach - wall)
		else:
			push.y = maxf(0.0, lo.y - (c.y - ey))
			if clear:
				ex = 0.0
				ez = 0.0
			if c.x - ex < lo.x:
				push.x = lo.x - (c.x - ex)
			elif c.x + ex > hi.x:
				push.x = hi.x - (c.x + ex)
			if c.z - ez < lo.z:
				push.z = lo.z - (c.z - ez)
			elif c.z + ez > hi.z:
				push.z = hi.z - (c.z + ez)
		var depth := push.length() * scale
		var through := tray.basis * push
		var way := through / depth if depth > 0.000001 else Vector3.UP
		# (its speed out through the face, against the tray as it moves there)
		var relative := token.linear_velocity - lin - ang.cross(at.origin - pivot)
		var out_speed := -relative.dot(way)
		if relative.length_squared() > 0.0025:
			moving += 1
			energy += minf(relative.length_squared(), 1.0)
		var move := Vector3.ZERO
		# (deep: past a pile's rest, or its MIDDLE through the face, a coin half out; 3 mm at the least, a flat coin's rest)
		var deep := minf(CONTAIN_DEEP, maxf(CONTAIN_FLAT, _reach(n.dot(push / (depth / scale)), r, half, bevel) * scale))
		if depth > deep:
			move = through * (1.0 - (deep - CONTAIN_REST) / depth)
		elif depth > CONTAIN_SLACK and out_speed > CONTAIN_GOING:
			move = through * (1.0 - CONTAIN_REST / depth)
		if move != Vector3.ZERO:
			token.global_transform = Transform3D(at.basis, at.origin + move)
			# It keeps its speed along the face, and none out through it.
			if out_speed > 0.0:
				token.linear_velocity += way * out_speed
		# What is left of it through the face is not SEEN: it is drawn on the face (_draw_coins).
		var seen := through - move if depth > CONTAIN_SEEN else Vector3.ZERO
		if not seen.is_equal_approx(_nudge.get(id, Vector3.ZERO)):
			if seen == Vector3.ZERO:
				_nudge.erase(id)
			else:
				_nudge[id] = seen
			_all_coins = true
	# Count only coins moving relative to the container. A rigid translation, or
	# the few mm/s creep of a resting pile, should not renew a loop.
	if frames >= _quiet_until and moving >= 3:
		var speed := sqrt(energy / moving)
		var fill := minf(1.0, sqrt(moving / 32.0))
		var loud := smoothstep(0.14, 0.52, speed)
		var gain := fill * clampf(speed * 1.5, 0.13, 0.52)
		var pitch := _sound_pitch * (0.89 + speed * 0.28)
		if loud < 0.98:
			CoinAudio.motion(get_instance_id(), &"shift", _tray.global_position, gain * sqrt(1.0 - loud), pitch)
		if loud > 0.02:
			CoinAudio.motion(get_instance_id(), &"shake", _tray.global_position, gain * sqrt(loud), pitch)


func _spill(frame: int) -> void:
	if frame < _next_pour:
		return
	if frame - _spill_start > roundi(0.15 * Engine.physics_ticks_per_second):
		_spill_count = 0
		_spill_start = frame
	_spill_count += 1
	if _spill_count >= 3:
		CoinAudio.pour(_tray.global_position, _sound_pitch)
		_next_pour = frame + roundi(0.32 * Engine.physics_ticks_per_second)
		_spill_count = 0


func _drop_nudge(id: int) -> void:
	if _nudge.erase(id):
		_all_coins = true


## How far a coin's body reaches from its middle along an axis its own axis makes the cosine `along` with: the further of
## its rim and its face's edge (radius `r`, half its height `half`, the face's edge `bevel` in from the rim).
static func _reach(along: float, r: float, half: float, bevel: float) -> float:
	var flat := sqrt(maxf(0.0, 1.0 - along * along))
	return maxf(r * flat, (r - bevel) * flat + half * absf(along))


## A coin's layers: the held coins' while it is in a held tray (it meets the tray and its coins, and nothing of the room),
## its own otherwise.
func _held_layer(token: RigidBody3D, on: bool) -> void:
	if on == (token.collision_layer == HELD_COIN_LAYER):
		return
	if on:
		token.collision_layer = HELD_COIN_LAYER
		token.collision_mask = HELD_COIN_MASK
		return
	var own := token as XRToolsPickable
	token.collision_layer = own.original_collision_layer if own != null else 4
	token.collision_mask = own.original_collision_mask if own != null else (1 | 4 | ArcadeToken.TRAY_LAYER)


## Every coin of the box is the room's again (one in a hand has the hold's layers, and gets its own back from it).
func _room_coins() -> void:
	for id: int in _meshes:
		var coin: Variant = (_meshes[id] as Array)[0]
		if is_instance_valid(coin) and not (coin as RigidBody3D).freeze and not _others(id):
			_held_layer(coin as RigidBody3D, false)


## Whether the coin is another container's now.
func _others(id: int) -> bool:
	var other: Variant = _owners.get(id)
	return is_instance_valid(other) and other != self


## A coin a hand or a ray has taken is no coin of the tray's: it meets the cabinet again wherever it is let go.
func _coin_taken(coin: Variant, _by: Variant = null) -> void:
	if is_instance_valid(coin):
		_inside.erase((coin as Object).get_instance_id())
		_drop_nudge((coin as Object).get_instance_id())
	if is_instance_valid(coin) and coin is RigidBody3D:
		_keep_home(coin as RigidBody3D, false)


## The end of a carry: the shell goes to the box at once (the box's own walls take over, or its seat is exact), and the coins in
## it go with it as one rigid thing, keeping their motion in the tray. Without it a box let go mid-swing left its coins where
## the shell trailed, outside it. The one place a coin's pose is written; it is drawn there already (_draw_coins).
func _hand_off(now: Transform3D, mode: Mode) -> void:
	if not is_instance_valid(_guard) or not is_instance_valid(_tray):
		return
	# sync_to_physics: the shell's node is where the last step left it, as the coins' are.
	var shell := _guard.global_transform
	var move := now * shell.affine_inverse()
	if move.is_equal_approx(Transform3D.IDENTITY):
		return
	var turn := move.basis.orthonormalized()
	var box_v := _box.linear_velocity if mode == Mode.LOOSE else Vector3.ZERO
	var box_w := _box.angular_velocity if mode == Mode.LOOSE else Vector3.ZERO
	var margin := maxf(0.01, _thickness + ArcadeCoinModule.COIN_RADIUS)
	var frame := (shell * _tray_local).affine_inverse()
	for token in tokens:
		if not is_instance_valid(token) or token.freeze:
			continue
		var at := token.global_transform
		if not _near(frame * at.origin, margin):
			continue
		var to := move * at.origin
		var slide := token.linear_velocity - _follow_v - _follow_w.cross(at.origin - shell.origin)
		var spin := token.angular_velocity - _follow_w
		token.global_transform = Transform3D(turn * at.basis, to)
		token.linear_velocity = turn * slide + box_v + box_w.cross(to - now.origin)
		token.angular_velocity = turn * spin + box_w
		token.sleeping = false
		_mesh_of(token).transform = Transform3D.IDENTITY


func _sync() -> void:
	# Held tokens have mask 0: another hand can take one out freely.
	_box.collision_layer &= ~ArcadeToken.TRAY_LAYER
	if not is_instance_valid(_guard) or not is_instance_valid(_tray):
		return
	_tray_local = _box.global_transform.affine_inverse() * _tray.global_transform
	var at := _follow * _tray_local
	var travel := 0.0
	var bounds := _tray.mesh.get_aabb()
	for i in 8:
		var corner := bounds.get_endpoint(i)
		travel = maxf(travel, (at * corner).distance_to(_last_tray * corner))
	_last_tray = at
	# A carry can alternate a jump with an unchanged physics tick. Keep the contact backing while the solver finishes that jump.
	if travel >= _peak_travel:
		_peak_travel = travel
		_travel_hold = 5
	elif _travel_hold > 0:
		_travel_hold -= 1
	else:
		_peak_travel = maxf(travel, _peak_travel * 0.8)
	var held := _mode != Mode.LOOSE
	_guard.collision_layer = ArcadeToken.TRAY_LAYER if held else 0
	if held:
		# A kinematic wall can cross a whole coin between ticks. Extend only the
		# OUTSIDE of its coin-only collider, enough that the inner contact face
		# remains the nearest face after the move. Never add a lid. Other room
		# objects use the normal shell.
		_guard_wall(maxf(0.02, _peak_travel * 4.0 + ArcadeToken.DISC_HEIGHT * 2.0))
	# (only when it moves: a shell told its own pose again every tick is a body that moved, to the solver, and the coins on it
	# never sleep. A pile awake keeps creeping, some 4 mm/s for a full pail's: in a pail held still they squirmed for ever.)
	if not _guard.global_transform.is_equal_approx(_follow):
		_guard.global_transform = _follow
		_guard.force_update_transform()


## Draw each coin in the tray where its body stands in the shell: the shell is a tick behind the box at least (the solver's
## completed pose) and further while a carry eases it, and a coin drawn on its body would stand through the tray's floor and
## walls by that much. Only the coin's mesh is moved, on the physics tick (the room's transforms are interpolated from ticks).
## Nothing to do, and nothing done, while the shell is on the box and the box is not held: seated or loose, at rest.
##
## The same pass keeps what each coin may touch (HELD_COIN_LAYER): in the tray of a held box, the tray and its coins; out of
## it (thrown, poured) it is the room's again on that tick.
func _draw_coins(delta: float) -> void:
	if not is_instance_valid(_guard) or not is_instance_valid(_tray):
		return
	var shell := _guard.global_transform
	var shift := _box.global_transform * shell.affine_inverse() if _mode != Mode.LOOSE else Transform3D.IDENTITY
	var off := not shift.is_equal_approx(Transform3D.IDENTITY)
	if not off and not _drawn_off and not _one_way and not _all_coins:
		return
	# (a coin asleep in a box held still has nothing to be told: neither where it is drawn nor what it touches has changed)
	var skip_asleep := not off and not _drawn_off and not _all_coins
	_all_coins = false
	var back := minf(1.0, delta * DRAW_BACK_RATE)
	var margin := maxf(0.01, _thickness + ArcadeCoinModule.COIN_RADIUS)
	var frame := (shell * _tray_local).affine_inverse()
	var gone: Array[int] = []
	_drawn_off = false
	for id: int in _meshes:
		# (untyped until known alive: a typed assignment of a freed coin is itself the error)
		var pair: Array = _meshes[id]
		if not is_instance_valid(pair[0]) or not is_instance_valid(pair[1]):
			gone.append(id)
			continue
		var token := pair[0] as RigidBody3D
		if skip_asleep and token.sleeping:
			continue
		var mesh := pair[1] as Node3D
		var at := token.global_transform
		var place := frame * at.origin
		var in_tray := not token.freeze and _near(place, margin)
		if not token.freeze:
			if _one_way and in_tray:
				var against := token.linear_velocity - _follow_v
				if against.length_squared() > MAX_COIN_SPEED * MAX_COIN_SPEED:
					token.linear_velocity = _follow_v + against.limit_length(MAX_COIN_SPEED)
			# Only a coin the tray HOLDS (_contain: in it, under its rim) ignores the room. Over the rim it is the room's at
			# once, not a coin's width further on (poured out a hand's breadth over a table, three of a pail's sixty were
			# through the table top before they were its coins again), and so is one beside the tray or under it: by nearness
			# alone, a coin spilled beside a tray held low fell on through the table top and the floor before it was far
			# enough away to meet them.
			# (one that has come to lie in another container is that one's to say)
			if not _others(id):
				_held_layer(token, _one_way and _inside.has(id))
		_keep_home(token, in_tray)
		# (where it is SEEN: on the face it stands a little through, _contain)
		var nudge: Vector3 = _nudge.get(id, Vector3.ZERO) if in_tray else Vector3.ZERO
		if off and in_tray:
			mesh.transform = at.affine_inverse() * (shift * Transform3D(at.basis, at.origin + nudge))
			_drawn_off = true
			continue
		if nudge != Vector3.ZERO:
			mesh.transform = Transform3D(Basis.IDENTITY, at.basis.inverse() * nudge)
			continue
		# Out of the tray, in a hand, or the shell has arrived: back onto its body.
		var drawn := mesh.transform
		if not off or drawn.is_equal_approx(Transform3D.IDENTITY):
			mesh.transform = Transform3D.IDENTITY
			if not tokens.has(token):
				gone.append(id)
		else:
			mesh.transform = drawn.interpolate_with(Transform3D.IDENTITY, back)
			_drawn_off = true
	for id in gone:
		_meshes.erase(id)


## A coin's drawn mesh, noted for _draw_coins.
func _mesh_of(token: RigidBody3D) -> Node3D:
	var id := token.get_instance_id()
	if not _meshes.has(id):
		_meshes[id] = [token, token.get_node("Mesh")]
		_all_coins = true
		var own := token as XRToolsPickable
		# (once: a coin that left the tray and came back is noted again)
		if own != null and not own.picked_up.is_connected(_coin_taken):
			own.picked_up.connect(_coin_taken)
			own.ray_grabbed.connect(_coin_taken)
	return (_meshes[id] as Array)[1] as Node3D


func coin_layer_active() -> bool:
	return is_instance_valid(_guard) and _guard.collision_layer != 0


## The tray as the coins' bodies have it: the shell's while it holds them (the pose the last step left it at, as theirs are),
## the drawn tray's otherwise. Ask a coin's place in the tray through this, never through the drawn tray.
func tray_frame() -> Transform3D:
	if coin_layer_active():
		return _guard.global_transform * _tray_local
	return _tray.global_transform


## Where a new coin's body goes for the pose `in_tray` (the tray's frame): the shell as the next step will have it.
func _coin_pose(in_tray: Transform3D) -> Transform3D:
	if _mode == Mode.CARRIED and is_instance_valid(_guard):
		return _follow * _tray_local * in_tray
	return _tray.global_transform * in_tray


func _guard_wall(thickness: float) -> void:
	var t := snappedf(thickness + 0.0025, 0.005)
	if is_equal_approx(t, _thickness):
		return
	_thickness = t
	var local := _box.global_transform.affine_inverse() * _tray.global_transform
	var parts := _shell_parts(t)
	for i in parts.size():
		_guard_shapes[i].shape = (parts[i] as Array)[0]
		_guard_shapes[i].transform = local * ((parts[i] as Array)[1] as Transform3D)


## The shell's solids in the tray's frame, [shape, where] each, their inner faces the tray's own and `t` thick OUTWARD: a
## floor and four walls for a box, a floor and `sides` walls down the taper for a round one.
func _shell_parts(t: float) -> Array:
	if not _round.is_empty():
		return round_parts(_round, t, t)
	var b := _tray.mesh.get_aabb()
	var lo := b.position + Vector3.ONE * ArcadeCabinetFromModel.CASH_SHEET
	var hi := b.end - Vector3(ArcadeCabinetFromModel.CASH_SHEET, 0.0, ArcadeCabinetFromModel.CASH_PULL + ArcadeCabinetFromModel.CASH_SHEET)
	var out := []
	for part: AABB in [
			AABB(Vector3(lo.x - t, lo.y - t, lo.z - t), Vector3(hi.x - lo.x + 2*t, t, hi.z - lo.z + 2*t)),
			AABB(Vector3(lo.x - t, lo.y - t, lo.z - t), Vector3(hi.x - lo.x + 2*t, hi.y - lo.y + t, t)),
			AABB(Vector3(lo.x - t, lo.y - t, hi.z), Vector3(hi.x - lo.x + 2*t, hi.y - lo.y + t, t)),
			AABB(Vector3(lo.x - t, lo.y - t, lo.z - t), Vector3(t, hi.y - lo.y + t, hi.z - lo.z + 2*t)),
			AABB(Vector3(hi.x, lo.y - t, lo.z - t), Vector3(t, hi.y - lo.y + t, hi.z - lo.z + 2*t))]:
		var shape := BoxShape3D.new()
		shape.size = part.size
		out.append([shape, Transform3D(Basis.IDENTITY, part.get_center())])
	return out


## A round container's solids (see _round), [shape, where] each: its floor, a disc `floor_t` thick under the inside floor,
## and `sides` flat walls `wall_t` thick outward, leaning with the taper. The walls' inner faces are INSIDE the round wall
## (their corners on it): a coin against one never stands through what is drawn. Pure; the container's own body wears them
## too (ArcadeCoinBucket).
static func round_parts(round: Dictionary, wall_t: float, floor_t: float) -> Array:
	var n := int(round["sides"])
	var y0 := float(round["y0"])
	var y1 := float(round["y1"])
	var inset := cos(PI / n)
	var r0 := float(round["r0"]) * inset
	var r1 := float(round["r1"]) * inset
	var out := []
	var disc := CylinderShape3D.new()
	disc.radius = float(round["r0"]) + wall_t
	disc.height = floor_t
	out.append([disc, Transform3D(Basis.IDENTITY, Vector3(0.0, y0 - floor_t * 0.5, 0.0))])
	var lean := atan2(r1 - r0, y1 - y0)
	var slant := Vector2(r1 - r0, y1 - y0).length()
	var wall := BoxShape3D.new()
	# (down past the floor by its own thickness, and each as wide as the outside of its neighbours: no gap at a corner)
	wall.size = Vector3(2.0 * (maxf(r0, r1) / inset + wall_t) * tan(PI / n), slant + wall_t, wall_t)
	for i in n:
		var a := TAU * i / n
		var u := Vector3(cos(a), 0.0, sin(a))
		var up := u * sin(lean) + Vector3.UP * cos(lean)
		var outward := u * cos(lean) - Vector3.UP * sin(lean)
		var face := u * ((r0 + r1) * 0.5) + Vector3.UP * ((y0 + y1) * 0.5)
		out.append([wall, Transform3D(Basis(up.cross(outward), up, outward), face + outward * (wall_t * 0.5) - up * (wall_t * 0.5))])
	return out


## Whether `place` (the tray's frame) is in the tray or within `margin` of it, any side: the reach the shell holds a coin in.
func _near(place: Vector3, margin: float) -> bool:
	if _round.is_empty():
		return _tray.mesh.get_aabb().grow(margin).has_point(place)
	var y0 := float(_round["y0"])
	var y1 := float(_round["y1"])
	if place.y < y0 - margin or place.y > y1 + margin:
		return false
	var r := lerpf(float(_round["r0"]), float(_round["r1"]), clampf((place.y - y0) / (y1 - y0), 0.0, 1.0))
	return Vector2(place.x, place.z).length() <= r + margin


## The tray's rim (its frame's y), and how far over it a coin's middle is still in the tray.
const RIM_CLEAR := 0.004


func _rim() -> float:
	return float(_round["y1"]) if not _round.is_empty() else _tray.mesh.get_aabb().end.y


## Whether `place` (the tray's frame) is just over the tray's mouth: past its rim by less than a coin is wide, and within it.
func _over_mouth(place: Vector3) -> bool:
	var rim := _rim()
	if place.y < rim or place.y > rim + 2.0 * ArcadeCoinModule.COIN_RADIUS:
		return false
	if not _round.is_empty():
		return Vector2(place.x, place.z).length() < float(_round["r1"])
	var b := _tray.mesh.get_aabb()
	return place.x > b.position.x and place.x < b.end.x and place.z > b.position.z and place.z < b.end.z


## Whether `place` (the tray's frame) is IN the tray: over its floor, under its rim, inside its walls.
func _lies_in(place: Vector3) -> bool:
	if _round.is_empty():
		var b := _tray.mesh.get_aabb()
		var t := ArcadeCabinetFromModel.CASH_SHEET
		return place.y > b.position.y and place.y < b.end.y and place.x > b.position.x + t and place.x < b.end.x - t \
			and place.z > b.position.z + t and place.z < b.end.z - ArcadeCabinetFromModel.CASH_PULL - t
	var y0 := float(_round["y0"])
	var y1 := float(_round["y1"])
	if place.y < y0 - 0.002 or place.y > y1:
		return false
	return Vector2(place.x, place.z).length() < lerpf(float(_round["r0"]), float(_round["r1"]), (place.y - y0) / (y1 - y0))


## The tray, its inside (unused by a round one), and for a round container its shape (see _round). `steel`: the tray wears
## the cash boxes' brushed sheet (a cup or a pail keeps its own materials).
func configure(tray: MeshInstance3D, inner: AABB, round := {}, steel := true) -> void:
	_tray = tray
	if _pose_of != tray:
		if is_instance_valid(_pose):
			_pose.queue_free()
		_pose = PoseWatch.on(tray, _wake)
		_pose_of = tray
	_wake()
	_inner = inner
	_round = round
	# brushed sheet steel, not a flat gray (ArcadeCashBox.steel)
	if steel:
		tray.material_override = ArcadeCashBox.steel()
	if _guard == null:
		_guard = AnimatableBody3D.new()
		_guard.name = "CashCoinCollider"
		if not round.is_empty():
			_sound_pitch = 1.16 if float(round["r1"]) < 0.06 else 0.86
		for body in [_guard, _box]:
			body.set_meta(&"coin_surface", &"tray" if round.is_empty() else &"bucket")
			body.set_meta(&"coin_pitch", _sound_pitch)
		# Top-level, and its node is the solver's completed pose (sync_to_physics): the pose the coins' bodies are at, which
		# _draw_coins and tray_frame read.
		_guard.top_level = true
		_guard.sync_to_physics = true
		_guard.transform = _box.global_transform
		_guard.collision_layer = 0
		_guard.collision_mask = 0
		_guard.physics_material_override = _box.physics_material_override
		for i in (5 if _round.is_empty() else 1 + int(_round["sides"])):
			var shape := CollisionShape3D.new()
			_guard.add_child(shape)
			_guard_shapes.append(shape)
		_box.add_child(_guard)
		_tray_local = _box.global_transform.affine_inverse() * _tray.global_transform
		_last_tray = _tray.global_transform
		_guard_wall(0.02)
		_watch_mouth()
		_refresh()


## The container is being deleted (Vanish.free_node): the coins in it go the way it goes. It is never queued for deletion,
## so _exit_tree below does not take them, and by then the tray they are asked against has shrunk to nothing.
func before_vanish() -> void:
	var going := 0
	for token in tokens:
		if is_instance_valid(token) and not token.freeze and _inside.has(token.get_instance_id()):
			Vanish.free_node(token)
			going += 1
	tokens.clear()
	set_physics_process(false)
	if going > 0:
		print("[Arcade] %s deleted: its %d coins go with it" % [_box.name, going])


func _exit_tree() -> void:
	# A container that is REMOVED (deleted by the player, cleared with its room for a load) takes its coins with it: they
	# are bodies of the room's, not its children, and a save keeps them as its count. Left behind, a load made the box
	# again with its coins again, in the very places the old ones still lay: twice the coins, each body exactly in
	# another (the owner, 2026-12-09: "when i loaded a room, there were already coins in a cup or bucket ... they always
	# had the same rotation when the fell and never bounced"), and twice more on the next load.
	if is_instance_valid(_box) and _box.is_queued_for_deletion():
		for token in tokens:
			if is_instance_valid(token) and not token.freeze and (_inside.has(token.get_instance_id()) or not token.is_inside_tree()):
				token.queue_free()
	_room_coins()
	_set_home(null)
	_inside.clear()
	_nudge.clear()
	for id: int in _owners.keys():
		if _owners[id] == self:
			_owners.erase(id)
	for token in tokens:
		if is_instance_valid(token):
			token.continuous_cd = true
	for id: int in _meshes:
		var mesh: Variant = (_meshes[id] as Array)[1]
		if is_instance_valid(mesh):
			(mesh as Node3D).transform = Transform3D.IDENTITY
	_meshes.clear()
	_nearby.clear()
	if is_instance_valid(_mouth):
		_mouth.queue_free()
	if is_instance_valid(_guard):
		_guard.queue_free()


func restore(places: Array[Transform3D]) -> void:
	if _restored or not is_instance_valid(_tray):
		return
	_restored = true
	var kinds: Array = _box.get_meta(KINDS_META, [])
	if not places.is_empty():
		_quiet_until = Engine.get_physics_frames() + roundi(0.55 * Engine.physics_ticks_per_second)
	for i in places.size():
		_spawn(_coin_pose(places[i]), str(kinds[i]) if i < kinds.size() else "")


func _spawn(at: Transform3D, coin_key := "") -> void:
	var room := get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	var token := ArcadeToken.make(at, room, coin_key)
	token.quiet_until = maxi(token.quiet_until, _quiet_until)
	token.continuous_cd = not _box.freeze
	tokens.append(token)
	_wake()
	_owners[token.get_instance_id()] = self
	# (as _coin_pose placed it: in the shell's tray while carried, the drawn one otherwise)
	var frame := _follow * _tray_local if _mode == Mode.CARRIED and is_instance_valid(_guard) else _tray.global_transform
	if _lies_in(frame.affine_inverse() * at.origin):
		_inside[token.get_instance_id()] = true
	_mesh_of(token)
	_arriving[token.get_instance_id()] = Engine.get_physics_frames() + 45


func bank(coin_key := "") -> void:
	if not is_instance_valid(_tray):
		return
	watch()
	if tokens.size() < LIMIT:
		_spawn(_coin_pose(_tray.global_transform.affine_inverse() * ArcadeCabinetFromModel._cash_drop_pose(_tray)), coin_key)
	_box.set_meta(COUNT_META, int(_box.get_meta(COUNT_META, 0)) + 1)


func unbank() -> void:
	watch()
	var count := int(_box.get_meta(COUNT_META, 0))
	# Past the physical cap, refund the banked overflow before removing a body.
	if count <= tokens.size() and not tokens.is_empty():
		var token: RigidBody3D = tokens.pop_back()
		_arriving.erase(token.get_instance_id())
		_meshes.erase(token.get_instance_id())
		_home_coins.erase(token.get_instance_id())
		_owners.erase(token.get_instance_id())
		_inside.erase(token.get_instance_id())
		_nudge.erase(token.get_instance_id())
		token.queue_free()
	_box.set_meta(COUNT_META, maxi(count - 1, 0))


func watch() -> void:
	if not _restored or not is_instance_valid(_tray):
		return
	# During a fast carry a contact may be inside the outward collision backing
	# while Jolt resolves it. Do not discard it (and re-enable CCD) mid-contact.
	var margin := maxf(0.01, _thickness + ArcadeCoinModule.COIN_RADIUS) if coin_layer_active() else 0.01
	# (the tray as the coins' bodies have it: the drawn one is ahead of them while the shell trails)
	var frame := tray_frame().affine_inverse()
	var kept: Array[RigidBody3D] = []
	for token in tokens:
		if not is_instance_valid(token) or token.is_queued_for_deletion():
			continue
		var id := token.get_instance_id()
		var place := frame * token.global_position
		# The tray's: one it holds, one still on its way in from the slot, and one just over its mouth (thrown up, it comes
		# down in it). Not one beside the tray, under it, or lying past its rim, however near: by nearness, the six coins of
		# a pail's sixty that came to rest against its rim, tipped out on a table, were still counted in it.
		if (_inside.has(id) and _near(place, CONTAIN_REACH)) or Engine.get_physics_frames() < int(_arriving.get(id, 0)) \
				or (not token.freeze and (_lies_in(place) or _over_mouth(place))):
			kept.append(token)
			# (one that fell out of the tray's reach and back in is drawn in it again)
			_mesh_of(token)
		else:
			_arriving.erase(id)
			_inside.erase(id)
			_drop_nudge(id)
			if _owners.get(id) == self:
				_owners.erase(id)
			token.continuous_cd = true
			# (out of the tray: it meets the cabinet again, whether or not the pass above was running to see it go)
			_keep_home(token, false)
	var lost := tokens.size() - kept.size()
	tokens = kept
	if lost > 0:
		_box.set_meta(COUNT_META, maxi(int(_box.get_meta(COUNT_META, 0)) - lost, tokens.size()))
	adopt(frame)
	_box.set_meta(KINDS_META, tokens.map(func(t: RigidBody3D) -> String: return (t as ArcadeToken).coin_key() if t is ArcadeToken else ""))


## Every loose coin that has come to lie in the tray is the tray's from here on: counted, saved, drawn in the tray and
## carried with it. Until 2026-12-08 only the coins a slot banked were; one a player dropped in by hand (the quarters and
## the yen are spawned loose) lay in the tray as the room's: not saved, drawn on its body (which trails the drawn tray with
## the shell, so it showed through the tray's wall), and left where the shell had trailed when the carry ended
## (arcade_cash_leak_probe `hand_coins`: 3 of 30 and 9 of 30 outside the box). `frame`: the room to the tray, as the coins'
## bodies have it. Not one in a hand, held still (a return cup's), or another container's.
func adopt(frame: Transform3D) -> void:
	if not _restored or not is_instance_valid(_tray):
		return
	for n in get_tree().get_nodes_in_group(ArcadeToken.GROUP):
		_adopt_one(n as ArcadeToken, frame)


## One loose coin, if it lies in the tray and is no other container's: the tray's from here on, and counted.
func _adopt_one(token: ArcadeToken, frame: Transform3D) -> void:
	if token == null or token.freeze or token.is_queued_for_deletion() or not _lies_in(frame * token.global_position):
		return
	var id := token.get_instance_id()
	var mine: Variant = _owners.get(id)
	if is_instance_valid(mine) and ((mine as Node).get("tokens") as Array).has(token):
		return
	tokens.append(token)
	_wake()
	_owners[id] = self
	_inside[id] = true
	_mesh_of(token)
	_box.set_meta(COUNT_META, int(_box.get_meta(COUNT_META, 0)) + 1)


## The loose coins in and just over the tray, by id (its mouth's watch): the ones _contain looks at each tick to take in.
## Looked for four times a second among every coin in the room (watch), one dropped in was still the room's when it met the
## floor: a loose pail's own floor, which the solver let it stand 8 mm through, where it was never "in" the tray at all (one
## of 180 dropped into a pail, arcade_coin_squirm_probe: under the floor, the room's, uncounted).
var _nearby := {}
var _mouth: Area3D = null


func _watch_mouth() -> void:
	_mouth = Area3D.new()
	_mouth.name = "CashCoinWatch"
	_mouth.collision_layer = 0
	_mouth.collision_mask = 4
	_mouth.monitorable = false
	var col := CollisionShape3D.new()
	var over := 0.04
	if not _round.is_empty():
		var can := CylinderShape3D.new()
		can.radius = float(_round["r1"]) + 0.005
		can.height = float(_round["y1"]) + over
		col.shape = can
		col.position = Vector3(0.0, can.height * 0.5, 0.0)
	else:
		var b := _tray.mesh.get_aabb()
		var block := BoxShape3D.new()
		block.size = b.size + Vector3(0.0, over, 0.0)
		col.shape = block
		col.position = b.get_center() + Vector3(0.0, over * 0.5, 0.0)
	_mouth.add_child(col)
	_box.add_child(_mouth)
	_mouth.transform = _box.global_transform.affine_inverse() * _tray.global_transform
	_mouth.body_entered.connect(func(body: Node) -> void:
		if body is ArcadeToken:
			_nearby[body.get_instance_id()] = body
			_wake())
	_mouth.body_exited.connect(func(body: Node) -> void:
		_nearby.erase(body.get_instance_id()))
