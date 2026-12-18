## Loose hand-held objects fall, fly and land as real ones do (2026-12-02).
##
## They used to carry linear_damp 5 / angular_damp 8 (since the initial commit): a terminal speed of
## g/5 = 2 m/s, a throw dead in 0.2 s, no spin, no bounce, and every cart and disc weighing Godot's
## default 1 kg. Real Jolt, a real cartridge.tscn and a static floor; no ROM, core or headset.
extends "res://Tests/test_suite.gd"

## The scenes the change covered; each must stay free of air drag.
const LOOSE_SCENES := [
	"res://Scenes/Objects/media/cartridge.tscn",
	"res://Scenes/Objects/media/disc.tscn",
	"res://Scenes/Objects/media/game_case.tscn",
	"res://Scenes/Objects/media/memory_card.tscn",
	"res://Scenes/Objects/controllers/retro_controller.tscn",
	"res://Scenes/Objects/controllers/nes/nes_controller.tscn",
	"res://Scenes/Objects/controllers/wii/wiimote.tscn",
	"res://Scenes/Objects/peripherals/light_gun.tscn",
	"res://Scenes/Objects/appliances/tv_remote.tscn",
	"res://Scenes/Objects/system.tscn",
	"res://Scenes/Objects/batteries/battery_aa.tscn",
	# TVs and monitors too (2026-12-17): they were left on 5 / 8 and Godot's 1 kg.
	"res://Scenes/Objects/tv.tscn",
]

const DROP_HEIGHT := 1.0


func _ready() -> void:
	suite_tag = "loose"
	show_pass_detail = true
	get_tree().create_timer(60).timeout.connect(func() -> void: get_tree().quit(1))
	_scene_values()
	_media_mass()
	_add_floor()
	await _drop()
	await _throw()
	await _tv()
	_finish()


func _root_props(path: String) -> Dictionary:
	var st := (load(path) as PackedScene).get_state()
	var props := {}
	for i in st.get_node_property_count(0):
		props[st.get_node_property_name(0, i)] = st.get_node_property_value(0, i)
	return props


func _scene_values() -> void:
	for path: String in LOOSE_SCENES:
		var p := _root_props(path)
		var short := path.get_file()
		_ok(float(p.get("linear_damp", 0.0)) <= 0.1, "%s/no air drag" % short, "linear_damp %s" % p.get("linear_damp", 0.0))
		_ok(float(p.get("angular_damp", 0.0)) <= 0.5, "%s/spins on" % short, "angular_damp %s" % p.get("angular_damp", 0.0))
		_ok(bool(p.get("continuous_cd", false)), "%s/continuous collision (a fast throw cannot pass through a wall)" % short)
		var pm := p.get("physics_material_override") as PhysicsMaterial
		_ok(pm != null and pm.friction <= 0.9 and pm.bounce > 0.0,
			"%s/a material that slides and bounces" % short,
			"friction %s bounce %s" % [pm.friction if pm else -1.0, pm.bounce if pm else -1.0])


func _new_cart(systemid: String) -> RigidBody3D:
	var cart := (load("res://Scenes/Objects/media/cartridge.tscn") as PackedScene).instantiate() as RigidBody3D
	cart.set("systemid", systemid)
	add_child(cart)
	return cart


func _media_mass() -> void:
	var cart := _new_cart("sega32x")
	_ok(cart.mass > 0.04 and cart.mass < 0.12, "mass/a 32X cart weighs what one does", "%.3f kg" % cart.mass)
	var gba := _new_cart("gba")
	_ok(gba.mass > 0.005 and gba.mass < 0.02, "mass/a GBA cart weighs what one does", "%.3f kg" % gba.mass)
	_ok(cart.mass > gba.mass * 4.0, "mass/the bigger shell is the heavier")
	cart.free()
	gba.free()


func _add_floor() -> void:
	var floor_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20, 1, 20)
	col.shape = box
	floor_body.add_child(col)
	add_child(floor_body)
	floor_body.global_position = Vector3(0, -0.5, 0)


func _drop() -> void:
	var cart := _new_cart("sega32x")
	cart.global_position = Vector3(0, DROP_HEIGHT, 0)
	cart.freeze = false
	cart.sleeping = false
	var fastest := 0.0
	var rebound := 0.0
	var landed := false
	for i in 300:
		await get_tree().physics_frame
		var vy := cart.linear_velocity.y
		if not landed:
			fastest = maxf(fastest, -vy)
			if cart.global_position.y < 0.1 and vy > -0.5:
				landed = true
		else:
			rebound = maxf(rebound, vy)
	# Free fall from 1 m lands at sqrt(2 g h) = 4.43 m/s; the old drag capped it at 1.96.
	_ok(fastest > 4.0, "drop/falls at gravity's speed", "%.2f m/s at impact (free fall 4.43)" % fastest)
	_ok(rebound > 0.1, "drop/hard plastic clacks off the floor", "rebound %.2f m/s" % rebound)
	var rest := cart.global_position
	for i in 90:
		await get_tree().physics_frame
	var drift := cart.global_position.distance_to(rest)
	_ok(drift < 0.002, "drop/comes to rest and stays put", "moved %.1f mm in the last second" % (drift * 1000.0))
	_ok(cart.sleeping or cart.linear_velocity.length() < 0.01, "drop/settles",
		"sleeping %s, %.3f m/s" % [cart.sleeping, cart.linear_velocity.length()])
	cart.queue_free()


func _throw() -> void:
	var cart := _new_cart("sega32x")
	cart.global_position = Vector3(5, DROP_HEIGHT, 0)
	cart.freeze = false
	cart.linear_velocity = Vector3(3, 0, 0)
	cart.angular_velocity = Vector3(0, 0, 10)
	var spin_after := 0.0
	var x_landed := 0.0
	for i in 120:
		await get_tree().physics_frame
		if i == 18:
			spin_after = cart.angular_velocity.length()
		if cart.global_position.y < 0.1:
			x_landed = cart.global_position.x - 5.0
			break
	# Undamped: 0.45 s in the air at 3 m/s is 1.35 m. The old drag stopped it at about half a metre.
	_ok(x_landed > 1.1, "throw/carries across the room", "landed %.2f m out (no drag 1.35)" % x_landed)
	_ok(spin_after > 7.0, "throw/keeps tumbling in the air", "%.1f rad/s of 10 after 0.2 s" % spin_after)
	cart.queue_free()


## A TV weighs what a CRT does, for its size and its cabinet, and falls at gravity's speed.
func _tv() -> void:
	var tv := (load("res://Scenes/Objects/tv.tscn") as PackedScene).instantiate() as RetroTV
	tv.position = Vector3(2, 1.5, 0)
	tv.freeze = true
	add_child(tv)
	var cbm := (load("res://Scenes/Objects/tv.tscn") as PackedScene).instantiate() as RetroTV
	cbm.tv_model = "cbm_1080"
	cbm.position = Vector3(-2, 0.5, 0)
	cbm.freeze = true
	add_child(cbm)
	for i in 30:
		await get_tree().process_frame
	_ok(tv.mass > 8.0 and tv.mass < 25.0, "tv/the stock set weighs a CRT's weight", "%.1f kg" % tv.mass)
	_ok(cbm.mass > 8.0 and cbm.mass < 14.0, "tv/an Amiga 1080 weighs about 10 kg", "%.1f kg" % cbm.mass)
	var one := cbm.mass
	cbm.set_tv_scale(2.0)
	_ok(absf(cbm.mass / one - 8.0) < 0.5 or cbm.mass >= RetroTV.MASS_MAX,
		"tv/twice the size, eight times the weight", "%.1f -> %.1f kg" % [one, cbm.mass])
	cbm.queue_free()
	tv.freeze = false
	tv.sleeping = false
	var fastest := 0.0
	for i in 200:
		await get_tree().physics_frame
		fastest = maxf(fastest, -tv.linear_velocity.y)
	# Its base is about 0.2 m under its middle: it falls about 1.3 m, free fall 5 m/s; the old
	# drag capped any TV at 1.96.
	_ok(fastest > 4.0, "tv/falls at gravity's speed", "%.2f m/s at impact" % fastest)
	tv.queue_free()
