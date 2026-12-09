## How many coins a token cup and a coin pail lose when they are LET GO: dropped onto a table from a few heights, set down
## fast into it, tossed along it, let go tilted, and dropped with the hand still swinging. A coin counts as kept when it lies
## in the bucket after everything has come to rest (and the bucket still stands or lies where a real one would); "through" are
## the ones that left under the rim (through the wall or the floor), "under" the ones below the table top.
##   godot --headless --path RetroXR res://DevTools/models/arcade_coin_bucket_drop_probe.tscn -- [--only=<leg>] [--kind=cup|pail]
extends "res://Tests/arcade_coin_bucket_tests.gd"

var _lost_total := 0
var _under_total := 0


func _ready() -> void:
	suite_tag = "bucket-drop"
	var only := ""
	var kinds := [ArcadeCoinBucket.CUP, ArcadeCoinBucket.PAIL]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.substr(7)
		if arg.begins_with("--kind="):
			kinds = [arg.substr(7)]
	get_tree().create_timer(900).timeout.connect(func() -> void: get_tree().quit(1))
	var table := StaticBody3D.new()
	var top := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(6, 0.1, 6)
	top.shape = slab
	table.add_child(top)
	table.position = Vector3(0, TABLE_TOP - 0.05, 0)
	add_child(table)
	var floor_body := StaticBody3D.new()
	var floor_col := CollisionShape3D.new()
	var ground := BoxShape3D.new()
	ground.size = Vector3(20, 1, 20)
	floor_col.shape = ground
	floor_body.add_child(floor_col)
	floor_body.position = Vector3(0, -0.5, 0)
	add_child(floor_body)
	hand = Hand.new()
	add_child(hand)
	for kind: String in kinds:
		for leg: String in ["drop_5cm", "drop_30cm", "drop_1m", "set_down_fast", "toss", "tilted", "swinging", "slam"]:
			if not only.is_empty() and only != leg:
				continue
			await call("_leg", kind, leg)
			_clear()
			await _frames(2)
	print("[bucket-drop] TOTAL %d left under the rim, %d under the table top" % [_lost_total, _under_total])
	get_tree().quit(0)


func _leg(kind: String, leg: String) -> void:
	var full := int((ArcadeCoinBucket.KINDS[kind] as Dictionary)["full"])
	var bucket := _make(kind, "", Vector3(0, TABLE_TOP + 0.001, 0))
	await _frames(180)
	var coins: Array[ArcadeToken] = []
	for n in get_children():
		if n is ArcadeToken:
			coins.append(n)
	await _take(bucket)
	var over := {}
	var v := Vector3.ZERO
	var w := Vector3.ZERO
	match leg:
		"drop_5cm":
			await _move(Vector3(0, 0.05, 0), 30)
		"drop_30cm":
			await _move(Vector3(0, 0.3, 0), 45)
		"drop_1m":
			await _move(Vector3(0, 1.0, 0), 90)
		"set_down_fast":
			await _move(Vector3(0, 0.3, 0), 45)
			# down at 1.2 m/s to 2 cm INTO the table, let go at that speed
			var from := hand.position
			for i in 24:
				hand.position = from + Vector3(0, -0.32 * float(i + 1) / 24.0, 0)
				await _frames(1)
			v = Vector3(0, -1.2, 0)
		"toss":
			await _move(Vector3(0, 0.15, 0), 30)
			var from := hand.position
			for i in 18:
				hand.position = from + Vector3(0.3 * float(i + 1) / 18.0, 0, 0)
				await _frames(1)
			v = Vector3(1.5, 0, 0)
		"tilted":
			await _move(Vector3(0, 0.2, 0), 30)
			for i in 30:
				hand.global_basis = Basis(Vector3.BACK, deg_to_rad(25.0) * float(i + 1) / 30.0)
				await _frames(1)
		"swinging":
			await _move(Vector3(0, 0.25, 0), 30)
			var from := hand.position
			for i in 60:
				var t := float(i) / 90.0
				hand.position = from + Vector3(0.15 * sin(TAU * 1.5 * t), 0, 0)
				await _frames(1)
			v = Vector3(0.15 * TAU * 1.5 * cos(TAU * 1.5 * 60.0 / 90.0), 0, 0)
		"slam":
			await _move(Vector3(0, 0.4, 0), 45)
			# brought down hard, 3 m/s, and let go a centimetre over the table
			var from := hand.position
			for i in 12:
				hand.position = from + Vector3(0, -0.39 * float(i + 1) / 12.0, 0)
				await _frames(1)
			v = Vector3(0, -3.0, 0)
	await _frames(1)
	hand.drop_object(v, w)
	var round: Dictionary = (ArcadeCoinBucket.KINDS[kind] as Dictionary)["round"]
	var y1 := float(round["y1"])
	for i in 360:
		await _frames(1)
		var frame := bucket.global_transform.affine_inverse()
		for coin in coins:
			if is_instance_valid(coin) and (frame * coin.global_position).y > y1:
				over[coin.get_instance_id()] = true
	var frame := bucket.global_transform.affine_inverse()
	var kept := 0
	var through := 0
	var under := 0
	for coin in coins:
		if not is_instance_valid(coin):
			continue
		var at := frame * coin.global_position
		var r := lerpf(float(round["r0"]), float(round["r1"]), clampf((at.y - float(round["y0"])) / (y1 - float(round["y0"])), 0.0, 1.0))
		if at.y > float(round["y0"]) - 0.003 and at.y < y1 and Vector2(at.x, at.z).length() < r + 0.001:
			kept += 1
		elif not over.has(coin.get_instance_id()):
			through += 1
		if coin.global_position.y < TABLE_TOP - 0.004:
			under += 1
	_lost_total += through
	_under_total += under
	print("[bucket-drop] %-5s %-14s %2d kept, %2d through the wall or floor, %2d over the rim, %2d under the table top, of %d; it reads %d; upright %.2f, %.0f mm from where it was let go" % [
		kind, leg + ":", kept, through, full - kept - through, under, full, bucket.coin_count(), bucket.global_basis.y.dot(Vector3.UP),
		Vector2(bucket.global_position.x - hand.global_position.x, bucket.global_position.z - hand.global_position.z).length() * 1000.0])
