## Check imported waveforms, Jolt contact choices, motion lifetimes and voice limits.
extends "res://Tests/test_suite.gd"


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _ready() -> void:
	suite_tag = "coin-audio"
	quiet_passes = true
	var total := 0
	for family: StringName in CoinAudio.TAKES:
		var loop := family in [&"roll", &"slide", &"shift", &"shake"]
		for i in int(CoinAudio.TAKES[family]):
			var wav := CoinAudio.sample(family, i + 1)
			_ok(wav != null and wav.mix_rate == 48000 and not wav.stereo and wav.format == AudioStreamWAV.FORMAT_16_BITS
					and wav.data.size() > 4000 and wav.loop_mode == (AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED),
					"%s %d imported correctly" % [family, i + 1])
			total += 1
		_ok(CoinAudio.vary(family) != CoinAudio.vary(family), "%s varies" % family)
	_eq(total, 55, "complete bank")
	var floor_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(8, 0.1, 8)
	col.shape = shape
	floor_body.add_child(col)
	floor_body.position.y = -0.05
	add_child(floor_body)
	CoinAudio._last.clear()
	var coin := ArcadeToken.make(Transform3D(Basis.IDENTITY, Vector3.UP * 0.5), self)
	await _frames(70)
	_ok(CoinAudio._last.has(&"flat"), "flat impact", str(CoinAudio._last))
	CoinAudio._last.clear()
	await _frames(90)
	_ok(CoinAudio._last.is_empty(), "resting disc silent", str(CoinAudio._last))
	coin.free()
	coin = ArcadeToken.make(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.UP * 0.04), self)
	coin.linear_velocity = Vector3.RIGHT
	coin.angular_velocity = Vector3.FORWARD * 80.0
	await _frames(42)
	_ok(CoinAudio._last.has(&"edge") and CoinAudio._last.has(&"roll"), "rim landing and rolling", str(CoinAudio._last))
	coin.free()
	await _frames(30)
	_ok(not CoinAudio.is_physics_processing(), "removed coin leaves no loop")
	coin = ArcadeToken.make(Transform3D(Basis.IDENTITY, Vector3.UP * 0.04), self)
	coin.linear_velocity = Vector3.RIGHT * 1.5
	await _frames(30)
	_ok(CoinAudio._last.has(&"slide"), "flat slide", str(CoinAudio._last))
	coin.free()
	coin = ArcadeToken.make(Transform3D(Basis(Vector3.RIGHT, 0.43), Vector3.UP * 0.052), self)
	coin.angular_velocity = coin.basis.y * 26.0
	await _frames(70)
	_ok(CoinAudio._last.has(&"wobble"), "spinning coin settles", str(CoinAudio._last))
	coin.free()
	await _frames(30)
	for i in 60:
		CoinAudio.impact(&"edge", Vector3.ZERO, 0.2, 1.0)
	_eq(CoinAudio._pending.size(), 1, "coincident impacts merge")
	for i in 60:
		CoinAudio.motion(100 + i, &"roll", Vector3.ZERO, 0.2, 1.0)
		CoinAudio.impact(&"flat", Vector3.RIGHT * i, 0.3, 1.0)
	_eq(CoinAudio._pending.size(), CoinAudio.MAX_PER_TICK, "impact budget")
	_eq(CoinAudio._loops.size(), CoinAudio.MAX_LOOPS, "loop budget")
	await _frames(30)
	_ok(not CoinAudio.is_physics_processing() and CoinAudio._hits.size() <= CoinAudio.MAX_HITS, "pool settles")
	_finish()
