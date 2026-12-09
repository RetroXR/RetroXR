## How much a pile of coins MOVES when it should lie still: a pail (or a cup) overfilled by hand, left alone, then watched.
## Prints how many coins are still awake, their mean and greatest speed, and how far the most restless one wandered.
##   godot --headless --path RetroXR res://DevTools/models/arcade_coin_squirm_probe.tscn -- [--coins=180] [--kind=pail] [--held]
extends "res://Tests/arcade_coin_bucket_tests.gd"


func _ready() -> void:
	suite_tag = "squirm"
	var n := 180
	var kind := ArcadeCoinBucket.PAIL
	var held := false
	var damp := Vector2(-1, -1)
	var bounce := -1.0
	var friction := -1.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--coins="):
			n = int(arg.substr(8))
		if arg.begins_with("--kind="):
			kind = arg.substr(7)
		if arg == "--held":
			held = true
		if arg.begins_with("--damp="):
			damp = Vector2(float(arg.substr(7).get_slice(",", 0)), float(arg.substr(7).get_slice(",", 1)))
		if arg.begins_with("--bounce="):
			bounce = float(arg.substr(9))
		if arg.begins_with("--friction="):
			friction = float(arg.substr(11))
	get_tree().create_timer(600).timeout.connect(func() -> void: get_tree().quit(1))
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
	var bucket := _make(kind, ArcadeCoinBucket.EMPTY, Vector3(0, TABLE_TOP + 0.001, 0))
	await _frames(30)
	var round: Dictionary = (ArcadeCoinBucket.KINDS[kind] as Dictionary)["round"]
	var coins: Array[ArcadeToken] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var keys := ["token", "us_quarter:eagle", "jp_100yen:sakura"]
	while coins.size() < n:
		for i in 6:
			if coins.size() >= n:
				break
			var a := rng.randf() * TAU
			var r := rng.randf() * float(round["r0"]) * 0.6
			var coin := ArcadeToken.make(Transform3D(Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, 0)),
				Vector3(cos(a) * r, TABLE_TOP + float(round["y1"]) + 0.05 + 0.02 * i, sin(a) * r)), self, keys[coins.size() % 3])
			if damp.x >= 0.0:
				coin.linear_damp = damp.x
				coin.angular_damp = damp.y
			if bounce >= 0.0:
				coin.physics_material_override.bounce = bounce
			if friction >= 0.0:
				coin.physics_material_override.friction = friction
			coins.append(coin)
		await _frames(8)
	if held:
		await _take(bucket)
		await _move(Vector3(0, 0.2, 0), 45)
	# How long until every coin is asleep (20 s at most), then on to 8 s if it took less.
	var settled := -1
	for i in 1800:
		await _frames(1)
		if settled < 0 and i % 9 == 0 and coins.all(func(c: ArcadeToken) -> bool: return c.sleeping):
			settled = i
		if settled >= 0 and i >= 720:
			break
	print("[squirm] every coin asleep after %s" % ("%.1f s" % (settled / 90.0) if settled >= 0 else "more than 20 s"))
	var from := {}
	for coin in coins:
		from[coin.get_instance_id()] = bucket.global_transform.affine_inverse() * coin.global_position
	var speed_sum := 0.0
	var fastest := 0.0
	var samples := 0
	for i in 360:
		await _frames(1)
		for coin in coins:
			var v := coin.linear_velocity.length() if not coin.sleeping else 0.0
			speed_sum += v
			fastest = maxf(fastest, v)
			samples += 1
	var awake := 0
	var wandered := 0.0
	var moved := 0
	var inside := 0
	for coin in coins:
		if not coin.sleeping:
			awake += 1
		var at := bucket.global_transform.affine_inverse() * coin.global_position
		var d := at.distance_to(from[coin.get_instance_id()])
		wandered = maxf(wandered, d)
		if d > 0.001:
			moved += 1
		if at.y < float(round["y1"]) and at.y > 0.0:
			inside += 1
	print("[squirm] %s %s, %d coins (%d in it, it reads %d): %d awake at the end; over the next 4 s mean speed %.1f mm/s, greatest %.0f mm/s, %d moved over 1 mm, the most %.1f mm; drawn through a face %.1f mm at most" % [
		kind, "held" if held else "standing", n, inside, bucket.coin_count(), awake, speed_sum / samples * 1000.0, fastest * 1000.0, moved, wandered * 1000.0, _drawn_through(bucket, coins, round) * 1000.0])
	get_tree().quit(0)


## The most any coin's DRAWN disc stands through the bucket's floor (its mesh's own place, not its body's), metres.
func _drawn_through(bucket: ArcadeCoinBucket, coins: Array[ArcadeToken], round: Dictionary) -> float:
	var worst := 0.0
	var frame := bucket.global_transform.affine_inverse()
	for coin in coins:
		var mesh := coin.get_node("Mesh") as Node3D
		var at := frame * mesh.global_transform
		if at.origin.y > float(round["y1"]):
			continue
		var n := at.basis.y.normalized()
		var r := ArcadeCoins.radius(coin.coin_kind)
		var low := at.origin.y - (r * sqrt(maxf(0.0, 1.0 - n.y * n.y)) + ArcadeCoins.thickness(coin.coin_kind) * 0.5 * absf(n.y))
		worst = maxf(worst, float(round["y0"]) - low)
	return worst
