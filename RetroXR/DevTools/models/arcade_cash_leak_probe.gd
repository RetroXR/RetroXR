## How many coins leave a cash box THROUGH ITS SHEET (a wall or the floor, under the rim) in ordinary handling: carried at a
## walk, shaken, tilted to and fro, set down, dropped, shoved, and coins dropped into it. A coin that goes over the rim was
## poured or thrown and is counted apart. The synthetic tray of arcade_cash_tests: no mod, ROM or headset.
##   godot --headless --path RetroXR res://DevTools/models/arcade_cash_leak_probe.tscn -- [--coins=30] [--only=<leg>]
## One line per leg: "<leg>: <through the sheet> leaked, <over the rim> over the top, of <n>" and where the leaks left by.
extends "res://Tests/arcade_cash_tests.gd"

var _all: Array[RigidBody3D] = []
var _top := {}
var _leaked := {}
var _faces := {}
var _start := Transform3D.IDENTITY
var _table: StaticBody3D = null
var _coins := 30
var _total_leaked := 0
## The deepest any coin's rim stood through the tray's sheet (its floor or a wall, under the rim) this leg, metres, and how
## many coin-ticks stood more than a millimetre through it.
var _sunk := 0.0
var _sunk_ticks := 0
var _worst_sunk := 0.0


func _ready() -> void:
	suite_tag = "cash-leak"
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--coins="):
			_coins = int(arg.substr(8))
		if arg.begins_with("--only="):
			only = arg.substr(7)
	get_tree().create_timer(600).timeout.connect(func() -> void: get_tree().quit(1))
	_setup()
	_start = box.global_transform
	for leg: String in ["rest", "walk", "shake", "jerk", "tilt", "set_down", "drop", "shove", "coins_in", "throw_in", "dip", "seat", "brush", "hand_coins"]:
		if not only.is_empty() and only != leg:
			continue
		await _reset()
		await call("_leg_" + leg)
		_report(leg)
	print("[cash-leak] TOTAL %d leaked through the sheet; a coin stood %.1f mm through it at most" % [_total_leaked, _worst_sunk * 1000.0])
	get_tree().quit(0)


func _reset() -> void:
	hand.drop_object()
	for token in get_tree().get_nodes_in_group(ArcadeToken.GROUP):
		token.free()
	if is_instance_valid(_table):
		_table.free()
	_all.clear()
	_sunk = 0.0
	_sunk_ticks = 0
	_top.clear()
	_leaked.clear()
	_faces.clear()
	box.freeze = true
	box.global_transform = _start
	box.linear_velocity = Vector3.ZERO
	box.angular_velocity = Vector3.ZERO
	(cabinet._cash_zone as XRToolsSnapZone).pick_up_object(box)
	box.get_node("CashPhysics").free()
	box.set_meta(cabinet.CASH_COINS_META, _coins)
	cabinet._cash_solid(box)
	await _frames(150)
	_all.assign(cabinet._cash_tokens)


## One tick, and every coin looked at: over the rim once is poured; out of the tray's bounds without that is a leak.
func _tick() -> void:
	await get_tree().physics_frame
	var bounds := tray.mesh.get_aabb()
	for token in _all:
		if not is_instance_valid(token) or token.freeze:
			continue
		var id := token.get_instance_id()
		if _top.has(id) or _leaked.has(id):
			continue
		var at := _in_tray(token)
		if at.y < bounds.end.y - 0.004 and bounds.has_point(at):
			_note_sunk(token, at, bounds)
		if at.y >= bounds.end.y - 0.004:
			_top[id] = true
		elif not bounds.grow(0.012).has_point(at):
			_leaked[id] = true
			var face := "floor" if at.y < bounds.position.y else ("x" if absf(at.x) > bounds.size.x * 0.5 else "z")
			_faces[face] = int(_faces.get(face, 0)) + 1


## How far the coin's drawn disc stands through the sheet's inner faces (the tray's frame, as its bodies have it: what is drawn).
func _note_sunk(token: RigidBody3D, at: Vector3, bounds: AABB) -> void:
	var state := box.get_node("CashPhysics")
	var frame: Transform3D = state.tray_frame()
	var n := (frame.basis.inverse() * token.global_basis.y).normalized()
	var r := ArcadeCoins.radius((token as ArcadeToken).coin_kind)
	var half := 0.001
	var t := ArcadeCabinetFromModel.CASH_SHEET
	var ext := Vector3(r * sqrt(maxf(0.0, 1.0 - n.x * n.x)) + half * absf(n.x), r * sqrt(maxf(0.0, 1.0 - n.y * n.y)) + half * absf(n.y),
		r * sqrt(maxf(0.0, 1.0 - n.z * n.z)) + half * absf(n.z))
	var deep := (bounds.position.y + t) - (at.y - ext.y)
	deep = maxf(deep, (bounds.position.x + t) - (at.x - ext.x))
	deep = maxf(deep, (at.x + ext.x) - (bounds.end.x - t))
	deep = maxf(deep, (bounds.position.z + t) - (at.z - ext.z))
	deep = maxf(deep, (at.z + ext.z) - (bounds.end.z - ArcadeCabinetFromModel.CASH_PULL - t))
	_sunk = maxf(_sunk, deep)
	if deep > 0.001:
		_sunk_ticks += 1


func _ticks(n: int) -> void:
	for i in n:
		await _tick()


func _report(leg: String) -> void:
	_total_leaked += _leaked.size()
	_worst_sunk = maxf(_worst_sunk, _sunk)
	print("[cash-leak] %-11s %2d leaked, %2d over the top, %2d in the box at the end, of %d; through the sheet %.1f mm at most, %d coin-ticks over 1 mm  %s" % [leg + ":",
		_leaked.size(), _top.size(), _in_box(), _all.size(), _sunk * 1000.0, _sunk_ticks, str(_faces) if not _faces.is_empty() else ""])


## How many of the leg's coins lie in the box now.
func _in_box() -> int:
	var n := 0
	for token in _all:
		if is_instance_valid(token) and _inside(token):
			n += 1
	return n


func _take() -> void:
	hand.global_transform = box.global_transform
	hand._pick_up_object(box)
	await _ticks(10)


func _put_table(under: float) -> void:
	var worn := CoverSlots.worn_part(box)
	var low := INF
	for i in 8:
		low = minf(low, (worn.global_transform * worn.get_aabb().get_endpoint(i)).y)
	_table = StaticBody3D.new()
	var top := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(3, 0.1, 3)
	top.shape = slab
	_table.add_child(top)
	add_child(_table)
	_table.global_position = Vector3(box.global_position.x, low - under - 0.05, box.global_position.z)


func _leg_rest() -> void:
	await _ticks(270)


## Carried at a walk: a sway of 15 cm, a bob, and the wrist's roll and pitch.
func _leg_walk() -> void:
	await _take()
	var from := hand.global_transform
	for i in 540:
		var t := float(i) / 90.0
		var ease := minf(t, 1.0)
		hand.global_position = from.origin + Vector3(0.15 * sin(TAU * 1.2 * t), 0.03 * sin(TAU * 2.4 * t), 0.08 * sin(TAU * 0.7 * t)) * ease
		hand.global_basis = Basis(Vector3.BACK, deg_to_rad(12.0) * sin(TAU * 1.2 * t) * ease) * Basis(Vector3.RIGHT, deg_to_rad(8.0) * sin(TAU * 0.9 * t) * ease) * from.basis
		await _tick()
	await _ticks(60)


## Shaken side to side: 4 cm each way, four times a second.
func _leg_shake() -> void:
	await _take()
	var from := hand.global_transform
	for i in 270:
		var t := float(i) / 90.0
		hand.global_position = from.origin + Vector3(0.04 * sin(TAU * 4.0 * t), 0.0, 0.02 * sin(TAU * 3.0 * t))
		await _tick()
	await _ticks(60)


## A tracked hand: a centimetre of noise each tick, and a 20 cm jump in three ticks now and then.
func _leg_jerk() -> void:
	await _take()
	var from := hand.global_transform
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var base := Vector3.ZERO
	for i in 450:
		if i % 75 == 30:
			var jump := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 0.3), rng.randf_range(-1, 1)).normalized() * 0.2
			for k in 3:
				base += jump / 3.0
				hand.global_position = from.origin + base
				await _tick()
			if base.length() > 0.5:
				base = Vector3.ZERO
			continue
		hand.global_position = from.origin + base + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.005
		hand.global_basis = Basis(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized(), deg_to_rad(rng.randf_range(0, 3))) * from.basis
		await _tick()
	await _ticks(60)


## Tilted to and fro: the pile slides from wall to wall.
func _leg_tilt() -> void:
	await _take()
	var from := hand.global_transform
	for i in 540:
		var t := float(i) / 90.0
		hand.global_basis = Basis(Vector3.BACK, deg_to_rad(28.0) * sin(TAU * 1.0 * t)) * Basis(Vector3.RIGHT, deg_to_rad(20.0) * sin(TAU * 0.6 * t)) * from.basis
		await _tick()
	await _ticks(60)


## Carried, and let go 2 cm over a table, four times.
func _leg_set_down() -> void:
	await _take()
	var from := hand.global_position
	for i in 45:
		hand.global_position = from + Vector3(0.3, 0.2, 0.0) * smoothstep(0.0, 1.0, float(i + 1) / 45.0)
		await _tick()
	await _ticks(30)
	_put_table(0.02)
	for n in 4:
		hand.drop_object()
		await _ticks(150)
		await _take()
		var at := hand.global_position
		for i in 20:
			hand.global_position = at + Vector3(0.0, 0.03, 0.0) * float(i + 1) / 20.0
			await _tick()
		await _ticks(20)
	hand.drop_object()
	await _ticks(150)


## Let go 15 cm over a table.
func _leg_drop() -> void:
	await _take()
	_put_table(0.15)
	hand.drop_object()
	await _ticks(270)


## Loose on a table, and shoved: 1.5 m/s along it, one way and another.
func _leg_shove() -> void:
	await _take()
	_put_table(0.005)
	hand.drop_object()
	await _ticks(120)
	for v: Vector3 in [Vector3(1.5, 0, 0), Vector3(-1.5, 0, 0.5), Vector3(0, 0, -1.5), Vector3(1.0, 0, 1.0)]:
		box.sleeping = false
		box.linear_velocity = v
		await _ticks(120)


## Loose on a table, coins let go 20 cm over it, one every few ticks.
func _leg_coins_in() -> void:
	await _take()
	_put_table(0.005)
	hand.drop_object()
	await _ticks(120)
	await _add_coins(Vector3.ZERO)


## The same, thrown down into it at 3 m/s on a slant.
func _leg_throw_in() -> void:
	await _take()
	_put_table(0.005)
	hand.drop_object()
	await _ticks(120)
	await _add_coins(Vector3(1.2, -3.0, 0.6))


func _add_coins(v: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var bounds := tray.mesh.get_aabb()
	for i in 30:
		var into := Vector3(rng.randf_range(-0.3, 0.3) * bounds.size.x, bounds.end.y + 0.2, rng.randf_range(-0.3, 0.3) * bounds.size.z)
		var at := tray.global_transform * into
		if v != Vector3.ZERO:
			# aimed: where it started from, to land there
			at -= Vector3(v.x, 0.0, v.z) * (0.2 / absf(v.y))
		var turn := Basis.from_euler(Vector3(rng.randf_range(-1, 1), rng.randf_range(0, TAU), rng.randf_range(-1, 1)))
		var token := ArcadeToken.make(Transform3D(turn, at), self)
		token.linear_velocity = v
		_all.append(token)
		# (over the rim on its way in: it is the tray's only once it has been under the rim, inside)
		_top[token.get_instance_id()] = true
		await _ticks(6)
		for c in _all:
			var id := c.get_instance_id()
			if _top.has(id) and not c.freeze and c.linear_velocity.length() < 0.5 and tray.mesh.get_aabb().grow(-0.004).has_point(_in_tray(c)):
				_top.erase(id)
	await _ticks(180)


## Lowered into a table top (3 mm, and 1, 3 and 6 cm: a set-down in a headset, where nothing stops the hand) and let go there.
func _leg_dip() -> void:
	await _take()
	# (away from its seat, which would take it back)
	var away := hand.global_position
	for i in 45:
		hand.global_position = away + Vector3(0.3, 0.2, 0.0) * smoothstep(0.0, 1.0, float(i + 1) / 45.0)
		await _tick()
	await _ticks(30)
	_put_table(0.05)
	for depth: float in [0.003, 0.01, 0.03, 0.06]:
		var from := hand.global_position
		for i in 30:
			hand.global_position = from + Vector3(0.0, -(0.05 + depth), 0.0) * smoothstep(0.0, 1.0, float(i + 1) / 30.0)
			await _tick()
		await _ticks(30)
		hand.drop_object()
		await _ticks(180)
		print("[cash-leak]   let go %d mm into the table: %d in the box, the box %.0f mm from where it was let go" % [roundi(depth * 1000.0),
			_in_box(), box.global_position.distance_to(from + Vector3(0.0, -(0.05 + depth), 0.0)) * 1000.0])
		await _take()
		# (back to 5 cm over the table, wherever the release left it)
		var at := hand.global_position
		for i in 30:
			hand.global_position = at.lerp(from, float(i + 1) / 30.0)
			await _tick()
		await _ticks(20)
	hand.drop_object()
	await _ticks(150)


## Carried through a block that stands as high as the tray's middle, there and back.
func _leg_brush() -> void:
	await _take()
	var block := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var cube := BoxShape3D.new()
	cube.size = Vector3(0.1, 0.2, 0.4)
	col.shape = cube
	block.add_child(col)
	add_child(block)
	block.global_position = box.global_position + Vector3(0.3, -0.1, 0.0)
	_table = block
	var from := hand.global_position
	for pass_n in 2:
		for i in 60:
			hand.global_position = from + Vector3(0.6, 0.0, 0.0) * smoothstep(0.0, 1.0, float(i + 1) / 60.0)
			await _tick()
		await _ticks(30)
		for i in 60:
			hand.global_position = from + Vector3(0.6, 0.0, 0.0) * (1.0 - smoothstep(0.0, 1.0, float(i + 1) / 60.0))
			await _tick()
		await _ticks(30)


## Thirty coins dropped into the loose box by hand, then carried at a walk and set down.
func _leg_hand_coins() -> void:
	await _take()
	_put_table(0.005)
	hand.drop_object()
	await _ticks(120)
	await _add_coins(Vector3.ZERO)
	var n_in := _in_box()
	await _take()
	var from := hand.global_transform
	for i in 270:
		var t := float(i) / 90.0
		var ease := minf(t, 1.0)
		hand.global_position = from.origin + Vector3(0.15 * sin(TAU * 1.2 * t), 0.05 * ease + 0.03 * sin(TAU * 2.4 * t), 0.08 * sin(TAU * 0.7 * t)) * ease
		await _tick()
	print("[cash-leak]   %d in the box after the coins went in, %d after the walk" % [n_in, _in_box()])
	var back := hand.global_transform
	for i in 45:
		hand.global_transform = back.interpolate_with(from, smoothstep(0.0, 1.0, float(i + 1) / 45.0))
		await _tick()
	await _ticks(20)
	hand.drop_object()
	await _ticks(180)


## Let go 6 cm under its seat, 4 cm to one side and 8 cm out of it: the slot takes it back.
func _leg_seat() -> void:
	for off: Vector3 in [Vector3(0.0, -0.06, 0.0), Vector3(0.04, 0.0, 0.0), Vector3(0.0, 0.0, 0.08)]:
		await _take()
		var from := hand.global_position
		for i in 30:
			hand.global_position = from + off * smoothstep(0.0, 1.0, float(i + 1) / 30.0)
			await _tick()
		await _ticks(20)
		hand.drop_object()
		await _ticks(150)
		print("[cash-leak]   let go %s from its seat: %d in the box, seated %s" % [off, _in_box(), box.get_picked_up_by() is XRToolsSnapZone])
