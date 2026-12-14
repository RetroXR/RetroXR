## The token cup and the coin pail (ArcadeCoinBucket): each comes full or empty by its variant, keeps its coins standing,
## carried and set down INTO a table, pours them over its rim, takes coins dropped or poured into it as its own, and comes
## back from a save holding what it held. Real Jolt, real pick_up/let_go; no mod, ROM or headset.
extends "res://Tests/test_suite.gd"

class Hand extends Node3D:
	var picked_up_ranged := false
	var held: XRToolsPickable
	func drop_object(v := Vector3.ZERO, w := Vector3.ZERO) -> void:
		if is_instance_valid(held):
			held.let_go(self, v, w)
			held = null
	func _pick_up_object(obj: XRToolsPickable) -> void:
		if obj.is_picked_up():
			obj.drop()
		held = obj
		obj.pick_up(self)

const TABLE_TOP := 0.7
var hand: Hand
var persistence: ScenePersistence


func _ready() -> void:
	suite_tag = "coin-bucket"
	show_pass_detail = true
	get_tree().create_timer(420).timeout.connect(func() -> void: get_tree().quit(1))
	var table := StaticBody3D.new()
	var top := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(6, 0.1, 6)
	top.shape = slab
	table.add_child(top)
	table.position = Vector3(0, TABLE_TOP - 0.05, 0)
	add_child(table)
	hand = Hand.new()
	add_child(hand)
	persistence = ScenePersistence.new()
	for kind: String in [ArcadeCoinBucket.CUP, ArcadeCoinBucket.PAIL]:
		await _run(kind)
		_clear()
		await _low(kind)
		_clear()
		await _dropped(kind)
		_clear()
	await _bail()
	_clear()
	await _reload()
	_clear()
	await _pour()
	_finish()


## How many of the coin keys are of `kind`.
func _of_kind(keys: Array, kind: String) -> int:
	var n := 0
	for key: Variant in keys:
		if ArcadeCoins.kind_of(str(key)) == kind and str(key) != ArcadeCoins.TOKEN:
			n += 1
	return n


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _clear() -> void:
	hand.drop_object()
	for n in get_children():
		if n is ArcadeCoinBucket or n is ArcadeToken:
			n.free()


func _make(kind: String, variant: String, at: Vector3) -> ArcadeCoinBucket:
	var bucket := ArcadeCoinBucket.build(kind)
	if not variant.is_empty():
		SystemModelRegistry.set_variant_of(bucket, variant)
	bucket.position = at
	add_child(bucket)
	return bucket


func _take(bucket: ArcadeCoinBucket) -> void:
	hand.global_transform = bucket.global_transform
	hand._pick_up_object(bucket)
	await _frames(10)


func _move(offset: Vector3, frames: int) -> void:
	var from := hand.position
	for i in frames:
		hand.position = from + offset * smoothstep(0.0, 1.0, float(i + 1) / frames)
		await _frames(1)


func _run(kind: String) -> void:
	var full := int((ArcadeCoinBucket.KINDS[kind] as Dictionary)["full"])
	var stand := Vector3(0, TABLE_TOP + 0.001, 0)
	# What it comes holding.
	CoinAudio._last.clear()
	var bucket := _make(kind, "", stand)
	var quarters := _make(kind, "us_quarter", stand + Vector3(0.5, 0, 0))
	var empty := _make(kind, ArcadeCoinBucket.EMPTY, stand + Vector3(-0.5, 0, 0))
	await _frames(240)
	_ok(CoinAudio._last.is_empty(), "%s: restored piles stay silent" % kind, str(CoinAudio._last))
	_eq(bucket.coin_count(), full, "%s: taken as it stands, it comes full of tokens and keeps them standing" % kind)
	var quarter := ArcadeCoins.key(ArcadeCoins.US_QUARTER, "eagle")
	var held: Array = quarters.get_meta(&"cash_kinds")
	_ok(quarters.coin_count() == full and _of_kind(held, ArcadeCoins.US_QUARTER) == full,
		"%s: full of quarters by its variant" % kind, "%d coins, %d quarters" % [quarters.coin_count(), _of_kind(held, ArcadeCoins.US_QUARTER)])
	var designs := {}
	for key: String in held:
		designs[key] = true
	var known := true
	for key: String in designs:
		known = known and ArcadeCoins.variants(ArcadeCoins.US_QUARTER).any(func(v: Dictionary) -> bool: return str(v["id"]) == ArcadeCoins.variant_of(key))
	_ok(designs.size() >= 3 and known, "%s: of the quarter's designs, mixed" % kind, "%d designs" % designs.size())
	_eq(empty.coin_count(), 0, "%s: empty by its variant" % kind)
	_ok(absf(bucket.global_position.y - TABLE_TOP) < 0.003 and bucket.global_basis.y.dot(Vector3.UP) > 0.999,
		"%s: it stands upright on the table" % kind, "%.1f mm over it" % ((bucket.global_position.y - TABLE_TOP) * 1000.0))
	# Carried at a walk, shaken, and through a block: every coin stays, and meets nothing of the room.
	var block := StaticBody3D.new()
	var block_col := CollisionShape3D.new()
	var cube := BoxShape3D.new()
	cube.size = Vector3(0.06, 0.3, 0.4)
	block_col.shape = cube
	block.add_child(block_col)
	add_child(block)
	block.position = Vector3(0.25, TABLE_TOP + 0.15, 0)
	await _take(bucket)
	await _move(Vector3(0, 0.1, 0), 30)
	var cash := bucket.get_node("CashPhysics")
	var from := hand.global_transform
	for i in 360:
		var t := float(i) / 90.0
		var ease := minf(t, 1.0)
		hand.global_position = from.origin + Vector3(0.2 * sin(TAU * 0.6 * t) + 0.03 * sin(TAU * 4.0 * t), 0.03 * sin(TAU * 2.4 * t), 0.08 * sin(TAU * 0.7 * t)) * ease
		hand.global_basis = Basis(Vector3.BACK, deg_to_rad(10.0) * sin(TAU * 1.2 * t) * ease) * from.basis
		await _frames(1)
	hand.global_transform = from
	await _frames(45)
	_ok(CoinAudio._last.has(&"shift") or CoinAudio._last.has(&"shake"), "%s: shake rattles the pile" % kind, str(CoinAudio._last))
	var held_coins := 0
	for token: RigidBody3D in cash.tokens:
		if token.collision_layer == cash.HELD_COIN_LAYER and token.collision_mask == ArcadeToken.TRAY_LAYER:
			held_coins += 1
	_eq(bucket.coin_count(), full, "%s: carried at a walk, shaken and through a block, it keeps every coin" % kind)
	_eq(held_coins, full, "%s: in a hand, its coins meet it and nothing of the room" % kind)
	block.free()
	if kind == ArcadeCoinBucket.PAIL:
		var handle := bucket.find_child(ArcadeCoinBucket.HANDLE, true, false) as Node3D
		_ok(handle != null and absf(handle.rotation.x) > 1.5, "pail: taken by its lower half, it is held as it stands, its bail on the rim")
	# Set down INTO the table (nothing stops a hand in a headset): lifted out onto it, with its coins.
	await _move(Vector3(0, -0.13, 0), 30)
	await _frames(30)
	hand.drop_object()
	await _frames(150)
	_ok(bucket.coin_count() == full and absf(bucket.global_position.y - TABLE_TOP) < 0.004,
		"%s: let go 3 cm into the table, it stands on it with its coins" % kind,
		"%d of %d in it, %.1f mm over the table" % [bucket.coin_count(), full, (bucket.global_position.y - TABLE_TOP) * 1000.0])
	if kind == ArcadeCoinBucket.PAIL:
		var handle := bucket.find_child(ArcadeCoinBucket.HANDLE, true, false) as Node3D
		_ok(handle != null and absf(handle.rotation.x) > 1.5, "pail: let go, its bail lies down")
	# A save and a load: it holds what it held, by kind, and is not filled again.
	var fields: Dictionary = persistence._coin_bucket_fields(quarters, {})
	var saved: Array = (fields.get("coin_kinds", []) as Array).duplicate()
	saved.sort()
	_ok(str(fields.get("bucket")) == kind and int(fields.get("coins", 0)) == full and _of_kind(saved, ArcadeCoins.US_QUARTER) == full,
		"%s: a save keeps which it is and its coins by kind" % kind)
	var back := persistence._load_coin_bucket(fields) as ArcadeCoinBucket
	SystemModelRegistry.set_variant_of(back, "us_quarter")
	back.position = stand + Vector3(0, 0, 0.6)
	add_child(back)
	var was_empty := persistence._load_coin_bucket(persistence._coin_bucket_fields(empty, {})) as ArcadeCoinBucket
	# (a bucket spawned full of tokens and emptied since: its variant still says tokens)
	SystemModelRegistry.set_variant_of(was_empty, "token")
	was_empty.position = stand + Vector3(-0.5, 0, 0.6)
	add_child(was_empty)
	await _frames(150)
	var loaded: Array = []
	if back.coin_count() == full:
		loaded = (back.get_meta(&"cash_kinds") as Array).duplicate()
		loaded.sort()
	_ok(back.bucket_kind == kind and loaded == saved,
		"%s: loaded, it holds its quarters again, each the design it was" % kind, "%d coins" % back.coin_count())
	_eq(was_empty.coin_count(), 0, "%s: one saved empty loads empty, whatever its variant" % kind)
	# Coins dropped into it by hand are its coins.
	CoinAudio._last.clear()
	ArcadeToken.make(Transform3D(Basis.IDENTITY, was_empty.global_position + Vector3.UP * 0.21), self, quarter)
	await _frames(60)
	_ok(CoinAudio._last.has(&"bucket"), "%s: a single coin hits the bucket" % kind, str(CoinAudio._last))
	for i in 5:
		ArcadeToken.make(Transform3D(Basis.IDENTITY, empty.global_position + Vector3(0.01 * (i - 2), 0.12 + 0.03 * i, 0)), self, quarter)
	await _frames(180)
	_ok(empty.coin_count() == 5 and int(empty.get_meta(&"cash_coins", 0)) == 5, "%s: coins dropped into it are its coins" % kind,
		"%d in it, %d counted" % [empty.coin_count(), int(empty.get_meta(&"cash_coins", 0))])
	CoinAudio._last.clear()
	# Tipped over, it pours: over the rim, onto the table, the room's coins again.
	await _take(bucket)
	await _move(Vector3(0, 0.25, 0), 30)
	var upright := hand.global_basis
	for i in 120:
		hand.global_basis = Basis(Vector3.BACK, deg_to_rad(150.0) * float(i + 1) / 120.0) * upright
		await _frames(1)
	await _frames(150)
	_ok(CoinAudio._last.has(&"pour"), "%s: coins cascade over the rim" % kind, str(CoinAudio._last))
	var landed := 0
	var poured := 0
	for n in get_tree().get_nodes_in_group(ArcadeToken.GROUP):
		var token := n as ArcadeToken
		if token.coin_kind != ArcadeCoins.TOKEN or token.get_parent() != get_tree().current_scene and token.get_parent() != get_tree().root:
			continue
		if (cash.tokens as Array).has(token):
			continue
		poured += 1
		if (token.collision_layer & 4) != 0 and token.global_position.y > TABLE_TOP - 0.005:
			landed += 1
	_ok(bucket.coin_count() <= 2, "%s: tipped over, it pours its coins out" % kind, "%d left in it" % bucket.coin_count())
	_ok(poured >= full - 2 and landed == poured, "%s: poured, they are the room's coins and lie on the table" % kind, "%d of %d" % [landed, poured])


## Poured out LOW, its rim two centimetres over the table: a coin that leaves falls BESIDE the bucket, under its rim and
## within a coin's width of its wall. It is the room's from the rim on. While a held bucket's coins ignored the room by
## nearness, such a coin went on through the table top and the floor, the fall watch brought it back to where it last lay
## (in the bucket, still tipped), and it poured out again: the owner, 2026-12-08, "coins cointiniously falling in a loop".
func _low(kind: String) -> void:
	var spec: Dictionary = ArcadeCoinBucket.KINDS[kind]
	var round: Dictionary = spec["round"]
	var full := int(spec["full"])
	var bucket := _make(kind, "", Vector3(0, TABLE_TOP + 0.001, 0))
	await _frames(180)
	var coins: Array[ArcadeToken] = []
	for n in get_children():
		if n is ArcadeToken:
			coins.append(n)
	var cash := bucket.get_node("CashPhysics")
	await _take(bucket)
	var tip := deg_to_rad(120.0)
	# (so that the rim's lowest point ends 2 cm over the table)
	var lift := float(round["r1"]) * sin(tip) - float(round["y1"]) * cos(tip) + 0.02
	await _move(Vector3(0, lift, 0), 30)
	var upright := hand.global_basis
	var sunk := 0
	for i in 330:
		hand.global_basis = Basis(Vector3.BACK, tip * minf(1.0, float(i + 1) / 120.0)) * upright
		await _frames(1)
		for coin in coins:
			if not (cash.tokens as Array).has(coin) and coin.global_position.y < TABLE_TOP - 0.02:
				sunk += 1
	var out := 0
	var lying := 0
	for coin in coins:
		if (cash.tokens as Array).has(coin):
			continue
		out += 1
		if (coin.collision_layer & 4) != 0 and coin.collision_mask == coin.original_collision_mask and coin.global_position.y > TABLE_TOP - 0.005:
			lying += 1
	_ok(out >= full / 2 and lying == out, "%s: poured out low over the table, every coin that left lies on it, the room's" % kind, "%d of %d that left" % [lying, out])
	_eq(sunk, 0, "%s: and none went through the table on its way" % kind)


## Let go over the table, from a hand's height, from a metre, brought down fast, and tossed along it: it keeps every coin
## that does not go over its rim (arcade_coin_bucket_drop_probe has eight ways; before the tray held its coins by its
## geometry the pail lost 7 to 60 of 60 on six of them, the cup 3 and 4 of 30 on two).
func _dropped(kind: String) -> void:
	var spec: Dictionary = ArcadeCoinBucket.KINDS[kind]
	var round: Dictionary = spec["round"]
	var full := int(spec["full"])
	for way: String in ["dropped 30 cm", "let go tilted", "tossed along the table"]:
		var bucket := _make(kind, "", Vector3(0, TABLE_TOP + 0.001, 0))
		await _frames(180)
		var coins: Array[ArcadeToken] = []
		for n in get_children():
			if n is ArcadeToken:
				coins.append(n)
		await _take(bucket)
		var v := Vector3.ZERO
		match way:
			"dropped 30 cm":
				await _move(Vector3(0, 0.3, 0), 45)
			"let go tilted":
				await _move(Vector3(0, 0.2, 0), 30)
				for i in 30:
					hand.global_basis = Basis(Vector3.BACK, deg_to_rad(25.0) * float(i + 1) / 30.0)
					await _frames(1)
			"tossed along the table":
				await _move(Vector3(0, 0.15, 0), 30)
				var from := hand.position
				for i in 18:
					hand.position = from + Vector3(0.3 * float(i + 1) / 18.0, 0, 0)
					await _frames(1)
				v = Vector3(1.5, 0, 0)
		await _frames(1)
		hand.drop_object(v)
		var over := {}
		for i in 300:
			await _frames(1)
			var frame := bucket.global_transform.affine_inverse()
			for coin in coins:
				if (frame * coin.global_position).y > float(round["y1"]):
					over[coin.get_instance_id()] = true
		var frame := bucket.global_transform.affine_inverse()
		var through := 0
		var shown := 0.0
		for coin in coins:
			if over.has(coin.get_instance_id()):
				continue
			# Its body in the bucket (its middle within the walls, over the outside of the floor), and its DRAWN disc on or
			# over the inside floor: a body may rest a few millimetres into a face, and is drawn on it.
			var at := frame * coin.global_position
			var inside := at.y < float(round["y1"]) and at.y > 0.0 and Vector2(at.x, at.z).length() < lerpf(float(round["r0"]), float(round["r1"]),
				clampf((at.y - float(round["y0"])) / (float(round["y1"]) - float(round["y0"])), 0.0, 1.0))
			if not inside:
				through += 1
			var mesh := frame * (coin.get_node("Mesh") as Node3D).global_transform
			var n := mesh.basis.y.normalized()
			var low := mesh.origin.y - (ArcadeCoins.radius(coin.coin_kind) * sqrt(maxf(0.0, 1.0 - n.y * n.y)) + ArcadeCoins.thickness(coin.coin_kind) * 0.5 * absf(n.y))
			shown = maxf(shown, float(round["y0"]) - low)
		_ok(through == 0 and bucket.coin_count() >= full - over.size(), "%s: %s, no coin leaves it through its wall or floor" % [kind, way],
			"%d through, %d over the rim, it reads %d of %d" % [through, over.size(), bucket.coin_count(), full])
		_ok(shown < 0.0008, "%s: %s, and none is drawn through its floor" % [kind, way], "%.1f mm at most" % (shown * 1000.0))
		hand.global_transform = Transform3D.IDENTITY
		_clear()
		await _frames(2)


## The pail by its bail: its grip comes to the hand, the pail hangs under it and swings as the hand moves, with its coins.
func _bail() -> void:
	var full := int((ArcadeCoinBucket.KINDS[ArcadeCoinBucket.PAIL] as Dictionary)["full"])
	var pail := _make(ArcadeCoinBucket.PAIL, "", Vector3(0, TABLE_TOP + 0.001, 0))
	await _frames(180)
	var handle := pail.find_child(ArcadeCoinBucket.HANDLE, true, false) as Node3D
	# a hand at its rim
	hand.global_transform = Transform3D(Basis.IDENTITY, pail.global_position + Vector3(0, 0.18, 0.05))
	hand._pick_up_object(pail)
	await _move(Vector3(0, 0.25, 0), 45)
	await _frames(240)
	var grip := pail.global_transform * ArcadeCoinBucket.GRIP
	_ok(grip.distance_to(hand.global_position) < 0.003 and pail.global_basis.y.dot(Vector3.UP) > 0.995 and absf(handle.rotation.x) < 0.01,
		"pail: taken by its rim, its grip comes to the hand and it hangs from its bail", "%.1f mm from the hand, upright %.3f, bail %.2f" % [
		grip.distance_to(hand.global_position) * 1000.0, pail.global_basis.y.dot(Vector3.UP), handle.rotation.x])
	# The hand goes 30 cm across the grip in a fifth of a second and stops: the pail swings out behind and comes back.
	var from := hand.position
	var most := 0.0
	var off := 0.0
	for i in 110:
		hand.position = from + Vector3(0, 0, 0.3 * minf(1.0, float(i + 1) / 18.0))
		await _frames(1)
		most = maxf(most, rad_to_deg(acos(clampf(pail.global_basis.y.dot(Vector3.UP), -1.0, 1.0))))
		off = maxf(off, (pail.global_transform * ArcadeCoinBucket.GRIP).distance_to(hand.global_position))
	_ok(most > 10.0 and most < 80.0 and off < 0.003, "pail: the hand's move swings it about its grip", "%.0f degrees at most, the grip %.1f mm from the hand at most" % [most, off * 1000.0])
	await _frames(500)
	var rest := rad_to_deg(acos(clampf(pail.global_basis.y.dot(Vector3.UP), -1.0, 1.0)))
	_ok(rest < 2.0, "pail: and the swing dies away", "%.1f degrees after six seconds" % rest)
	_eq(pail.coin_count(), full, "pail: swung on its bail, it keeps every coin")
	# The wrist turned about the grip: it hangs as it did.
	for i in 30:
		hand.global_basis = Basis(Vector3.RIGHT, deg_to_rad(60.0) * float(i + 1) / 30.0)
		await _frames(1)
	await _frames(60)
	_ok(pail.global_basis.y.dot(Vector3.UP) > 0.995, "pail: the wrist turned about the grip, it hangs as it did", "upright %.3f" % pail.global_basis.y.dot(Vector3.UP))
	hand.global_basis = Basis.IDENTITY
	await _frames(30)
	# Let go over the table: it drops onto it, and its bail falls to the rim.
	await _move(Vector3(0, TABLE_TOP + 0.274 + 0.05 - hand.position.y, 0), 45)
	await _frames(120)
	hand.drop_object()
	await _frames(240)
	_ok(absf(handle.rotation.x) > 1.5 and pail.global_basis.y.dot(Vector3.UP) > 0.99 and pail.coin_count() == full,
		"pail: let go, it stands with its coins and its bail falls to the rim", "bail %.2f, upright %.3f, %d coins" % [
		handle.rotation.x, pail.global_basis.y.dot(Vector3.UP), pail.coin_count()])


## A room cleared and loaded again, as a load does it (ScenePersistence.clear_scene, _spawn_entry held still, _let_go): the
## pail is back where it stood with the coins it held, and those only. Its coins are bodies of the room's that the clear
## did not know: until 2026-12-09 they stayed, the load made the pail again with its coins again in the same places, and
## every load doubled them, one body exactly in another.
func _reload() -> void:
	var full := int((ArcadeCoinBucket.KINDS[ArcadeCoinBucket.PAIL] as Dictionary)["full"])
	var pail := _make(ArcadeCoinBucket.PAIL, "us_quarter", Vector3(0.3, TABLE_TOP + 0.001, 0.2))
	pail.add_to_group("spawned")
	# (and three more poured out beside it: the room's coins, which a clear takes too)
	for i in 3:
		ArcadeToken.make(Transform3D(Basis.IDENTITY, Vector3(0.6 + 0.04 * i, TABLE_TOP + 0.02, 0.2)), self, "token")
	await _frames(200)
	var stood := pail.global_transform
	var rec: Dictionary = persistence.serialize_node(pail, 1, {pail: 1})
	var kinds: Array = (rec.get("coin_kinds", []) as Array).duplicate()
	kinds.sort()
	persistence.clear_scene(self)
	await _frames(3)
	_eq(get_tree().get_nodes_in_group(ArcadeToken.GROUP).size(), 0, "a room cleared: the pail's coins and the loose ones go with it")
	var held := {}
	persistence._spawn_entry(self, rec, {}, {1: rec}, held)
	var back: ArcadeCoinBucket = null
	for n in get_children():
		if n is ArcadeCoinBucket and not n.is_queued_for_deletion():
			back = n
	var still := 0
	for n in get_tree().get_nodes_in_group(ArcadeToken.GROUP):
		if is_zero_approx((n as RigidBody3D).gravity_scale) and (n as RigidBody3D).collision_mask == 0:
			still += 1
	_eq(still, full, "loading, its coins are held still with it")
	await _frames(90)
	persistence._let_go(held)
	await _frames(240)
	var coins := get_tree().get_nodes_in_group(ArcadeToken.GROUP)
	var own := 0
	for n in coins:
		var coin := n as ArcadeToken
		if coin.collision_layer == coin.original_collision_layer and coin.collision_mask == coin.original_collision_mask and is_equal_approx(coin.gravity_scale, 1.0):
			own += 1
	var loaded: Array = (back.get_meta(&"cash_kinds", []) as Array).duplicate() if back != null and back.coin_count() == full else []
	loaded.sort()
	_ok(back != null and coins.size() == full and loaded == kinds, "loaded again: the pail holds the coins it held, and the room has no others",
		"%d coins in the room, %d in it" % [coins.size(), back.coin_count() if back != null else -1])
	_ok(back != null and back.global_position.distance_to(stood.origin) < 0.003 and back.global_basis.y.dot(Vector3.UP) > 0.999 and own == full,
		"loaded again: it stands where it stood, its coins the room's own bodies again", "%.1f mm off, %d of %d coins with their own layers and weight" % [
		back.global_position.distance_to(stood.origin) * 1000.0 if back != null else -1.0, own, full])
	# Deleted (the spawn menu's trash, queue_free): its coins go with it.
	back.queue_free()
	await _frames(3)
	_eq(get_tree().get_nodes_in_group(ArcadeToken.GROUP).size(), 0, "deleted, its coins go with it")


## A cup poured into a pail: the coins are the pail's.
func _pour() -> void:
	var pail := _make(ArcadeCoinBucket.PAIL, ArcadeCoinBucket.EMPTY, Vector3(0, TABLE_TOP + 0.001, 0))
	var cup := _make(ArcadeCoinBucket.CUP, "", Vector3(0.4, TABLE_TOP + 0.001, 0))
	await _frames(200)
	await _take(cup)
	# over the pail's middle, the cup's rim toward it as it tips
	var over := Vector3(pail.global_position.x + 0.05, TABLE_TOP + 0.30, pail.global_position.z)
	var start := hand.global_position
	for i in 60:
		hand.global_position = start.lerp(over, smoothstep(0.0, 1.0, float(i + 1) / 60.0))
		await _frames(1)
	await _frames(45)
	var upright := hand.global_basis
	for i in 150:
		hand.global_basis = Basis(Vector3.BACK, deg_to_rad(140.0) * float(i + 1) / 150.0) * upright
		await _frames(1)
	await _frames(200)
	_ok(cup.coin_count() == 0 and pail.coin_count() >= 27, "a cup poured into a pail: the coins are the pail's",
		"%d left in the cup, %d in the pail" % [cup.coin_count(), pail.coin_count()])
	_eq(int(pail.get_meta(&"cash_coins", 0)), pail.coin_count(), "and counted for its save")
