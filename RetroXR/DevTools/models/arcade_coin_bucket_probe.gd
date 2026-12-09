## The token cup and the coin pail as the game draws them: each full, on a table, then the pail carried through the table's
## edge and set down into it, and the cup poured into an empty pail. Windowed; writes PNGs.
##   godot --path RetroXR res://DevTools/models/arcade_coin_bucket_probe.tscn -- [--shots=<folder>]
extends Node3D

class Hand extends Node3D:
	var picked_up_ranged := false
	var held: XRToolsPickable
	func drop_object(v := Vector3.ZERO, w := Vector3.ZERO) -> void:
		if is_instance_valid(held):
			held.let_go(self, v, w)
			held = null
	func _pick_up_object(obj: XRToolsPickable) -> void:
		held = obj
		obj.pick_up(self)

const TOP := 0.7
var shots := "res://../build_out/coin_bucket"
var camera: Camera3D
var hand: Hand


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots = arg.substr(8)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(shots))
	for owner_id in LoadingOverlay.owners():
		LoadingOverlay.end(owner_id)
	LoadingOverlay.suspend()
	get_tree().create_timer(120).timeout.connect(func() -> void: get_tree().quit(1))
	var environment := Environment.new()
	# (a sky to reflect: metal under a flat background is black)
	var sky := Sky.new()
	var sky_look := ProceduralSkyMaterial.new()
	sky_look.sky_top_color = Color(0.55, 0.6, 0.68)
	sky_look.sky_horizon_color = Color(0.8, 0.8, 0.78)
	sky_look.ground_bottom_color = Color(0.3, 0.27, 0.24)
	sky_look.ground_horizon_color = Color(0.7, 0.68, 0.64)
	sky.sky_material = sky_look
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.ambient_light_energy = 0.8
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55, -30, 0)
	light.light_energy = 1.4
	add_child(light)
	var table := StaticBody3D.new()
	var top := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(1.2, 0.04, 0.7)
	top.shape = slab
	table.add_child(top)
	var board := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = slab.size
	board.mesh = bm
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.42, 0.3, 0.2)
	wood.roughness = 0.7
	board.material_override = wood
	table.add_child(board)
	table.position = Vector3(0, TOP - 0.02, 0)
	add_child(table)
	camera = Camera3D.new()
	camera.fov = 40
	camera.near = 0.02
	add_child(camera)
	camera.current = true
	hand = Hand.new()
	add_child(hand)

	var cup := _make(ArcadeCoinBucket.CUP, "", Vector3(-0.22, TOP + 0.001, 0.05))
	var pail := _make(ArcadeCoinBucket.PAIL, "us_quarter", Vector3(0.12, TOP + 0.001, 0.0))
	var spare := _make(ArcadeCoinBucket.PAIL, ArcadeCoinBucket.EMPTY, Vector3(-0.22, TOP + 0.001, -0.2))
	await _frames(200)
	await _shot("1_both", Vector3(0.0, TOP + 0.45, 0.75), Vector3(-0.05, TOP + 0.06, 0.0))
	await _shot("2_cup_inside", cup.global_position + Vector3(0.05, 0.32, 0.16), cup.global_position + Vector3(0, 0.03, 0))
	await _shot("3_pail_inside", pail.global_position + Vector3(0.08, 0.5, 0.28), pail.global_position + Vector3(0, 0.04, 0))
	await _shot("4_cup_side", cup.global_position + Vector3(0.0, 0.07, 0.33), cup.global_position + Vector3(0, 0.05, 0))
	# The pail in a hand: its bail up; carried out over the table's edge and back through the top, then let go 3 cm into it.
	hand.global_transform = pail.global_transform
	hand._pick_up_object(pail)
	await _frames(10)
	await _move(Vector3(0.0, 0.12, 0.0), 40)
	await _shot("5_pail_held", pail.global_position + Vector3(0.15, 0.3, 0.6), pail.global_position + Vector3(0, 0.1, 0))
	await _move(Vector3(0.25, -0.2, 0.0), 60)
	await _shot("6_pail_through_the_table", pail.global_position + Vector3(0.1, 0.35, 0.6), pail.global_position + Vector3(0, 0.1, 0))
	await _move(Vector3(-0.25, 0.05, 0.0), 60)
	await _frames(30)
	hand.drop_object()
	await _frames(150)
	await _shot("7_pail_set_down", pail.global_position + Vector3(0.08, 0.5, 0.28), pail.global_position + Vector3(0, 0.04, 0))
	print("[bucket-probe] the pail after being set down 3 cm into the table: %d of 60 coins, %.1f mm over it" % [pail.coin_count(),
		(pail.global_position.y - TOP) * 1000.0])
	# The cup poured into the empty pail.
	hand.global_transform = cup.global_transform
	hand._pick_up_object(cup)
	await _frames(10)
	var over := Vector3(spare.global_position.x + 0.05, TOP + 0.3, spare.global_position.z)
	var start := hand.global_position
	for i in 60:
		hand.global_position = start.lerp(over, smoothstep(0.0, 1.0, float(i + 1) / 60.0))
		await _frames(1)
	var upright := hand.global_basis
	for i in 150:
		hand.global_basis = Basis(Vector3.BACK, deg_to_rad(140.0) * float(i + 1) / 150.0) * upright
		await _frames(1)
		if i == 95:
			await _shot("8_pouring", spare.global_position + Vector3(0.1, 0.45, 0.55), spare.global_position + Vector3(0, 0.15, 0))
	await _frames(150)
	await _shot("9_poured", spare.global_position + Vector3(0.08, 0.5, 0.28), spare.global_position + Vector3(0, 0.04, 0))
	print("[bucket-probe] the cup poured into the pail: %d left in the cup, %d in the pail" % [cup.coin_count(), spare.coin_count()])
	get_tree().quit(0)


func _make(kind: String, variant: String, at: Vector3) -> ArcadeCoinBucket:
	var bucket := ArcadeCoinBucket.build(kind)
	if not variant.is_empty():
		SystemModelRegistry.set_variant_of(bucket, variant)
	bucket.position = at
	add_child(bucket)
	return bucket


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _move(offset: Vector3, frames: int) -> void:
	var from := hand.position
	for i in frames:
		hand.position = from + offset * smoothstep(0.0, 1.0, float(i + 1) / frames)
		await _frames(1)


func _shot(shot: String, from: Vector3, at: Vector3) -> void:
	camera.global_position = from
	camera.look_at(at)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots.path_join(shot + ".png"))
