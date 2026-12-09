## A pail and a cup saved full on a table and brought back the way a room load brings them (ScenePersistence._spawn_entry,
## held still for a while, then let go): where they and their coins are afterwards, and what the coins meet.
##   godot --headless --path RetroXR res://DevTools/models/arcade_coin_bucket_load_probe.tscn -- [--hold=90]
extends "res://Tests/arcade_coin_bucket_tests.gd"


func _ready() -> void:
	suite_tag = "bucket-load"
	var hold := 90
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--hold="):
			hold = int(arg.substr(7))
	get_tree().create_timer(300).timeout.connect(func() -> void: get_tree().quit(1))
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
	for kind: String in [ArcadeCoinBucket.PAIL, ArcadeCoinBucket.CUP]:
		var first := _make(kind, "us_quarter", Vector3(0.3, TABLE_TOP + 0.001, 0.2))
		await _frames(200)
		var rec: Dictionary = persistence.serialize_node(first, 1, {first: 1})
		var shown := rec.duplicate()
		shown["coin_kinds"] = "(%d)" % (rec.get("coin_kinds", []) as Array).size()
		print("[bucket-load] saved: ", JSON.stringify(shown))
		_clear()
		await _frames(5)
		var held := {}
		var spawned := {}
		persistence._spawn_entry(self, rec, spawned, {1: rec}, held)
		await _frames(hold)
		persistence._let_go(held)
		await _frames(300)
		var back: ArcadeCoinBucket = null
		for n in get_children():
			if n is ArcadeCoinBucket:
				back = n
		var masks := {}
		var low := INF
		var asleep := 0
		for n in get_tree().get_nodes_in_group(ArcadeToken.GROUP):
			var coin := n as ArcadeToken
			masks["%d/%d" % [coin.collision_layer, coin.collision_mask]] = int(masks.get("%d/%d" % [coin.collision_layer, coin.collision_mask], 0)) + 1
			low = minf(low, coin.global_position.y)
			if coin.sleeping:
				asleep += 1
		print("[bucket-load] %s back at %s (saved at (0.3, %.3f, 0.2)), upright %.2f, mask %d, gravity %.1f; it reads %d coins; coins' layer/mask %s, lowest at y %.3f, %d asleep" % [
			kind, back.global_position, TABLE_TOP + 0.001, back.global_basis.y.dot(Vector3.UP), back.collision_mask, back.gravity_scale, back.coin_count(), masks, low, asleep])
		_clear()
		await _frames(5)
	get_tree().quit(0)
