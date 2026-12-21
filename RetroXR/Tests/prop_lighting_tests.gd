extends "res://Tests/test_suite.gd"

# No room load, headset, or preference writes. Exercise the real tree lifecycle.


func _ready() -> void:
	get_tree().create_timer(15.0).timeout.connect(func() -> void: get_tree().quit(1))
	var room := Node3D.new()
	add_child(room)
	var lighting := PropLighting.new()
	room.add_child(lighting)
	var src := StandardMaterial3D.new()
	src.uv1_scale = Vector3(6, 6, 1)
	src.uv1_offset = Vector3(0.25, 0.5, 0)
	var first := _mesh(src)
	room.add_child(first)
	var volume := {"irr": null, "dir": null, "min": Vector3.ZERO, "size": Vector3.ONE}
	lighting._start(room, load(PropLighting.PROP_SHADER), volume)
	var replacement := first.get_surface_override_material(0) as ShaderMaterial
	_ok(replacement != null, "existing opaque mesh converted")
	_ok(replacement.get_shader_parameter("uv1_scale") == src.uv1_scale,
		"texture tiling preserved")
	_ok(replacement.get_shader_parameter("uv1_offset") == src.uv1_offset,
		"texture offset preserved")

	# A double-sided normal-mapped prop: the back-face flip has to survive the normal
	# map. Rebuilt from v_world_normal it did not, and the open closet door went gray.
	var two_sided := lighting._double_sided().code
	var flip := two_sided.find("if (!FRONT_FACING)")
	var mapped_n := two_sided.find("mat3(v_world_tangent, v_world_binormal, n) * tn")
	_ok(flip >= 0 and mapped_n > flip and not two_sided.contains("v_world_binormal, v_world_normal) * tn"),
		"double-sided/the normal map bends the flipped normal, not the varying")

	# A surface turned away from the volume's one direction is still shaded: with the rest of its light one
	# constant, the far side of the closet door drew as a blank slab. Both variants carry it, and it leaves a
	# surface that faces the light alone (its term is 1 where dot(n, -l) is 0).
	for code: String in [(load(PropLighting.PROP_SHADER) as Shader).code, two_sided]:
		_ok(code.contains("float nb = clamp(dot(n, -l), 0.0, 1.0);") and code.contains("mix(far_side, ndl, dr.a)")
			and not code.contains("mix(1.0, ndl, dr.a)"), "far-side/the far hemisphere is shaded, not one constant")

	# A room lit by directional lights alone (passthrough) has the same light everywhere, so its volume has no edge:
	# fitted to a box it was 1.2 m across and a 2 m table drew its ends and legs near black.
	for code: String in [(load(PropLighting.PROP_SHADER) as Shader).code, two_sided]:
		_ok(code.contains("float inside = gi_unbounded ? 1.0 :"), "unbounded/both variants skip the edge fade for it")
	_ok(replacement.get_shader_parameter("gi_unbounded") == false, "unbounded/a volume that does not say so has an edge")
	lighting._on_volume_changed({"irr": null, "dir": null, "min": Vector3.ZERO, "size": Vector3.ONE, "unbounded": true})
	_ok(replacement.get_shader_parameter("gi_unbounded") == true, "unbounded/a volume that says so reaches the props")
	lighting._on_volume_changed(volume)
	_ok(replacement.get_shader_parameter("gi_unbounded") == false, "unbounded/...and goes again with it")
	var sun_row := {"kind": 2, "col": Vector3.ONE, "dir": Vector3.UP}
	var lamp_row := {"kind": 0, "col": Vector3.ONE, "pos": Vector3.ZERO, "range": 3.0, "decay": 1.0}
	_ok(RuntimePropVolume.is_uniform([sun_row]) and RuntimePropVolume.is_uniform([]),
		"unbounded/directional lights and ambient alone are uniform")
	_ok(not RuntimePropVolume.is_uniform([sun_row, lamp_row]), "unbounded/...a lamp is not")
	# Built for real: the passthrough room's own light, one sun and ambient.
	var pt_room := Node3D.new()
	add_child(pt_room)
	var sun := DirectionalLight3D.new()
	pt_room.add_child(sun)
	var vol := RuntimePropVolume.new()
	vol.room = pt_room
	vol.set_process(false)
	pt_room.add_child(vol)
	await get_tree().process_frame
	var sun_lights: Array[Light3D] = [sun]
	vol.set("_bounds", AABB(Vector3(-0.6, -0.6, -0.6), Vector3(1.2, 4.2, 1.2)))
	var sun_key := RuntimePropVolume._key(sun_lights, Vector3.ONE * 0.4)
	vol.call("_build", sun_key, RuntimePropVolume._snapshot(sun_lights), Vector3.ONE * 0.4, false)
	var built := {}
	for i in 300:
		built = (vol.get("_cache") as Dictionary).get(sun_key, {})
		if not built.is_empty():
			break
		await get_tree().process_frame
	_ok(not built.is_empty() and bool(built["unbounded"]), "unbounded/a sun-lit room's volume is built without an edge")
	var lights_were := QualityManager.screen_lights_enabled
	QualityManager.screen_lights_enabled = true
	var glow := ScreenCastLight.new()
	pt_room.add_child(glow)
	glow.show_solid(Color(0.3, 0.4, 1.0))
	var lamp := OmniLight3D.new()
	pt_room.add_child(lamp)
	vol.set("_lights_dirty", true)
	var counted: Array = vol.call("_lights")
	_ok(glow.is_visible_in_tree() and counted.size() == 2 and counted.has(sun) and counted.has(lamp),
		"unbounded/a lit television's glow is no part of the room's light; a lamp is", str(counted))
	glow.free()
	lamp.free()
	QualityManager.screen_lights_enabled = lights_were
	var irr_tex := built.get("irr") as ImageTexture3D
	_ok(irr_tex != null and irr_tex.get_width() == 2 and irr_tex.get_height() == 2 and irr_tex.get_depth() == 2,
		"unbounded/...as one 2x2x2 value, not a grid over the room")
	pt_room.free()

	# A metal keeps its metal: the closet knob (albedo 0.95, metallic 1) was
	# drawn as white paint on a headset because only the maps were carried.
	var knob_src := StandardMaterial3D.new()
	knob_src.metallic = 1.0
	knob_src.roughness = 0.375
	var knob := _mesh(knob_src)
	room.add_child(knob)
	var plain_src := StandardMaterial3D.new()
	var plain := _mesh(plain_src)
	room.add_child(plain)
	var mapped_src := StandardMaterial3D.new()
	mapped_src.metallic = 1.0
	mapped_src.metallic_texture = PlaceholderTexture2D.new()
	var mapped := _mesh(mapped_src)
	room.add_child(mapped)
	var orm_src := ORMMaterial3D.new()
	orm_src.metallic = 1.0
	orm_src.orm_texture = PlaceholderTexture2D.new()
	var orm := _mesh(orm_src)
	room.add_child(orm)
	await get_tree().process_frame
	var knob_mat := knob.get_surface_override_material(0) as ShaderMaterial
	_ok(knob_mat != null and is_equal_approx(float(knob_mat.get_shader_parameter("metallic")), 1.0)
		and is_equal_approx(float(knob_mat.get_shader_parameter("roughness")), 0.375),
		"metal/metallic: scalar metallic and roughness carried across")
	var plain_mat := plain.get_surface_override_material(0) as ShaderMaterial
	_ok(plain_mat != null and is_zero_approx(float(plain_mat.get_shader_parameter("metallic"))),
		"metal/plain: a non-metal stays at metallic 0")
	var mapped_mat := mapped.get_surface_override_material(0) as ShaderMaterial
	_ok(mapped_mat != null and is_zero_approx(float(mapped_mat.get_shader_parameter("metallic"))),
		"metal/mapped: a metallic MAP is not flattened into all-metal")
	var orm_mat := orm.get_surface_override_material(0) as ShaderMaterial
	_ok(orm_mat != null and is_zero_approx(float(orm_mat.get_shader_parameter("metallic"))),
		"metal/orm: an ORM-packed material is not flattened into all-metal")

	# Plastic keeps a sheen: with diffuse light alone the Genesis (black, its
	# roughness in a MAP the shader never samples, the glTF scalar 1.0 beside it)
	# drew as a featureless black blob on a Quest. A mapped non-metal is given the
	# map's typical level; a metal keeps its scalar; both variants draw the term.
	var black_src := StandardMaterial3D.new()
	black_src.albedo_color = Color(0.06, 0.06, 0.06)
	black_src.roughness_texture = PlaceholderTexture2D.new()
	var black := _mesh(black_src)
	room.add_child(black)
	var shiny_metal_src := StandardMaterial3D.new()
	shiny_metal_src.metallic = 1.0
	shiny_metal_src.roughness = 0.4
	shiny_metal_src.roughness_texture = PlaceholderTexture2D.new()
	var shiny_metal := _mesh(shiny_metal_src)
	room.add_child(shiny_metal)
	await get_tree().process_frame
	var black_mat := black.get_surface_override_material(0) as ShaderMaterial
	_ok(black_mat != null and is_equal_approx(float(black_mat.get_shader_parameter("roughness")),
		PropLighting.MAPPED_ROUGHNESS), "sheen/a mapped plastic's roughness is the map's level, not the 1.0 scalar")
	var shiny_mat := shiny_metal.get_surface_override_material(0) as ShaderMaterial
	_ok(shiny_mat != null and is_equal_approx(float(shiny_mat.get_shader_parameter("roughness")), 0.4),
		"sheen/a metal keeps its scalar roughness")
	_ok(plain_mat != null and is_equal_approx(float(plain_mat.get_shader_parameter("roughness")), plain_src.roughness),
		"sheen/an unmapped plastic keeps its scalar roughness")
	for code: String in [(load(PropLighting.PROP_SHADER) as Shader).code, two_sided]:
		_ok(code.contains("if (dielectric_specular > 0.0 && metallic < 1.0)")
			and code.contains("colour = mix(colour, spec, f * dielectric_specular);")
			and code.contains("uniform float dielectric_specular : hint_range(0.0, 1.0) = 1.0;"),
			"sheen/a non-metal mirrors the room (dielectric specular on by default)")

	# The spawn menu's tile stages are, by the tree, inside the room: what stands
	# there is not a prop (META_SKIP), arriving after the start or there before it.
	var stage := Node3D.new()
	stage.set_meta(PropLighting.META_SKIP, true)
	room.add_child(stage)
	var shelf := Node3D.new()
	stage.add_child(shelf)
	var on_tile := _mesh(StandardMaterial3D.new())
	shelf.add_child(on_tile)
	await get_tree().process_frame
	_ok(on_tile.get_surface_override_material(0) == null,
		"skip/a mesh arriving under a META_SKIP node keeps its own material")
	lighting._convert(on_tile)
	_ok(on_tile.get_surface_override_material(0) == null,
		"skip/nor is one converted when walked directly (the start's pass)")
	var beside := _mesh(StandardMaterial3D.new())
	room.add_child(beside)
	await get_tree().process_frame
	_ok(beside.get_surface_override_material(0) is ShaderMaterial,
		"skip/a mesh beside the stage is still a prop")

	var spawned := _mesh(src)
	room.add_child(spawned)
	await get_tree().process_frame
	_ok(spawned.get_surface_override_material(0) == replacement,
		"late spawn converted and shares material")
	volume = volume.duplicate()
	volume["min"] = Vector3(2, 3, 4)
	lighting._on_volume_changed(volume)
	var restored := _mesh(src)
	room.add_child(restored)
	await get_tree().process_frame
	_ok(restored.get_surface_override_material(0).get_shader_parameter("gi_min") == volume["min"],
		"new spawn uses latest lighting volume")

	var effect := ShaderMaterial.new()
	effect.shader = Shader.new()
	effect.shader.code = "shader_type spatial; void fragment() { ALBEDO = vec3(1.0); }"
	var custom := _mesh(src)
	room.add_child(custom)
	# Mimics parent/model _ready setup after node_added, before deferred conversion.
	custom.set_surface_override_material(0, effect)
	var led := _mesh(src)
	room.add_child(led)
	var led_mat := StandardMaterial3D.new()
	led.set_surface_override_material(0, led_mat)
	var override_mesh := _mesh(src)
	override_mesh.material_override = effect
	room.add_child(override_mesh)
	var exterior := _mesh(src)
	exterior.layers = 2
	room.add_child(exterior)
	var unrelated := _mesh(src)
	add_child(unrelated)
	var fading := src.duplicate() as StandardMaterial3D
	fading.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var transparent := _mesh(fading)
	room.add_child(transparent)
	var crisp := src.duplicate() as StandardMaterial3D
	crisp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var pixel_art := _mesh(crisp)
	room.add_child(pixel_art)
	var removed_early := _mesh(src)
	room.add_child(removed_early)
	room.remove_child(removed_early)
	removed_early.free()
	await get_tree().process_frame
	_ok(custom.get_surface_override_material(0) == effect, "authored shader override survives")
	led_mat.albedo_color = Color.RED
	_ok(led.get_active_material(0) == led_mat, "runtime material owner retains control")
	_ok(override_mesh.get_surface_override_material(0) == null,
		"whole-mesh override respected")
	_ok(exterior.get_surface_override_material(0) == null, "exterior excluded")
	_ok(unrelated.get_surface_override_material(0) == null, "other rooms excluded")
	_ok(transparent.get_surface_override_material(0) == null, "transparent material preserved")
	_ok(pixel_art.get_surface_override_material(0) == null, "nearest texture filtering preserved")

	# The two authored shaders PropLighting DOES replace: pbr_surface with its
	# maps on the prop shader's SURFACE_UV variant, the plastic as flat colour.
	var wood := ShaderMaterial.new()
	wood.shader = load("res://Shaders/pbr_surface.gdshader")
	wood.set_shader_parameter("tint", Color(0.82, 0.74, 0.66))
	var wood_map: Texture2D = load("res://imported-assets/shared/materials/Wood066_1K-JPG_Color.jpg")
	var wood_normal: Texture2D = load("res://imported-assets/shared/materials/Wood066_1K-JPG_NormalGL.jpg")
	wood.set_shader_parameter("albedo_tex", wood_map)
	wood.set_shader_parameter("normal_tex", wood_normal)
	wood.set_shader_parameter("tiles_per_metre", 0.9)
	wood.set_shader_parameter("object_space", true)
	wood.set_shader_parameter("normal_strength", 0.9)
	var table := _mesh(src)
	room.add_child(table)
	table.set_surface_override_material(0, wood)
	var plastic := ShaderMaterial.new()
	plastic.shader = load("res://Shaders/tv_plastic.gdshader")
	plastic.set_shader_parameter("plastic_color", Color(0.1, 0.1, 0.105, 1))
	var tv := _mesh(src)
	room.add_child(tv)
	tv.set_surface_override_material(0, plastic)
	await get_tree().process_frame
	var flat_wood := table.get_surface_override_material(0) as ShaderMaterial
	_ok(flat_wood != null and flat_wood != wood and flat_wood.shader != null
		and flat_wood.shader.code.contains("#define SURFACE_UV"),
		"table wood override replaced by the prop shader's SURFACE_UV variant")
	_ok(flat_wood != null and flat_wood.get_shader_parameter("has_albedo_tex") == true
		and flat_wood.get_shader_parameter("albedo_tex") == wood_map
		and flat_wood.get_shader_parameter("has_normal_tex") == true
		and flat_wood.get_shader_parameter("normal_tex") == wood_normal,
		"textured wood keeps its albedo and normal maps")
	_ok(flat_wood != null and is_equal_approx(float(flat_wood.get_shader_parameter("tiles_per_metre")), 0.9)
		and flat_wood.get_shader_parameter("object_space") == true
		and is_equal_approx(float(flat_wood.get_shader_parameter("normal_scale")), 0.9),
		"textured wood tiles as the desktop does")
	_ok(flat_wood != null and flat_wood.get_shader_parameter("albedo_color") == Color(0.82, 0.74, 0.66),
		"textured wood multiplies its map by the tint")
	var flat_plastic := tv.get_surface_override_material(0) as ShaderMaterial
	_ok(flat_plastic != null and flat_plastic != plastic
		and flat_plastic.get_shader_parameter("albedo_color") == Color(0.1, 0.1, 0.105, 1),
		"tv plastic override replaced by its plastic colour")
	room.remove_child(table)
	_ok(table.get_surface_override_material(0) == wood, "leaving room puts the authored wood back")
	room.add_child(table)
	await get_tree().process_frame
	_ok(table.get_surface_override_material(0) == flat_wood, "re-entering converts again, sharing one stand-in")

	# A surface with no normal map draws on the NO_NORMAL_MAP variant, whose vertex stage never reads TANGENT or
	# BINORMAL (Godot unpacks and transforms them per vertex once a shader does); one with a map keeps them.
	var bumpy_src := StandardMaterial3D.new()
	bumpy_src.normal_enabled = true
	bumpy_src.normal_texture = PlaceholderTexture2D.new()
	var bumpy := _mesh(bumpy_src)
	room.add_child(bumpy)
	var bare_two_src := StandardMaterial3D.new()
	bare_two_src.cull_mode = BaseMaterial3D.CULL_DISABLED
	var bare_two := _mesh(bare_two_src)
	room.add_child(bare_two)
	await get_tree().process_frame
	var bumpy_mat := bumpy.get_surface_override_material(0) as ShaderMaterial
	_ok(bumpy_mat != null and not bumpy_mat.shader.code.contains("#define NO_NORMAL_MAP")
		and bumpy_mat.get_shader_parameter("has_normal_tex") == true,
		"tangents/a normal-mapped surface keeps the shader that reads its tangents")
	_ok(plain_mat != null and plain_mat.shader.code.contains("#define NO_NORMAL_MAP")
		and plain_mat.get_shader_parameter("has_normal_tex") == false,
		"tangents/a surface with no normal map is on the variant without them")
	_ok(knob_mat != null and plain_mat != null and knob_mat.shader == plain_mat.shader,
		"tangents/every unmapped surface shares the one variant")
	var bare_two_mat := bare_two.get_surface_override_material(0) as ShaderMaterial
	_ok(bare_two_mat != null and bare_two_mat.shader.code.contains("#define NO_NORMAL_MAP")
		and bare_two_mat.shader.code.contains("cull_disabled") and bare_two_mat.shader.code.contains("if (!FRONT_FACING)"),
		"tangents/a double-sided unmapped surface is on the double-sided variant without them")
	_ok(flat_plastic != null and flat_plastic.shader.code.contains("#define NO_NORMAL_MAP")
		and flat_plastic.get_shader_parameter("albedo_color") == Color(0.1, 0.1, 0.105, 1),
		"tangents/the TV plastic, flattened, is on the variant and keeps its colour")
	_ok(flat_wood != null and not flat_wood.shader.code.contains("#define NO_NORMAL_MAP"),
		"tangents/the normal-mapped wood keeps its tangents")
	# The probe's switch takes every unmapped material back to the shader with tangents and returns them.
	var moved_off := lighting.use_tangent_variant(false)
	_ok(moved_off > 0 and not plain_mat.shader.code.contains("#define NO_NORMAL_MAP")
		and not flat_plastic.shader.code.contains("#define NO_NORMAL_MAP")
		and bumpy_mat.shader == lighting._shader,
		"tangents/the probe switch puts unmapped props back on tangents, a mapped one untouched")
	var moved_on := lighting.use_tangent_variant(true)
	_ok(moved_on == moved_off and plain_mat.shader.code.contains("#define NO_NORMAL_MAP")
		and bumpy_mat.shader == lighting._shader,
		"tangents/and back onto the variant, the same materials")
	# The define has to reach every use: the varyings, the vertex writes and the fragment's TBN.
	var prop_code := (load(PropLighting.PROP_SHADER) as Shader).code
	var guard := prop_code.find("#ifndef NO_NORMAL_MAP")
	_ok(guard >= 0 and prop_code.find("varying vec3 v_world_tangent;") > guard
		and prop_code.count("#ifndef NO_NORMAL_MAP") == 3
		and prop_code.find("mat3(v_world_tangent, v_world_binormal, n)") > prop_code.rfind("#ifndef NO_NORMAL_MAP"),
		"tangents/the shader guards its varyings, its vertex writes and its normal map")

	# An override its owner OFFERS (CartridgeColor's plain shell colour) goes on the bake like a mesh material, and a
	# repaint offered again is translated afresh; one nobody offered stays the object's own.
	var shell := _mesh(StandardMaterial3D.new())
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.8, 0.1, 0.1)
	shell.set_surface_override_material(0, paint)
	PropLighting.offer(shell, 0)
	room.add_child(shell)
	await get_tree().process_frame
	var painted_mat := shell.get_surface_override_material(0) as ShaderMaterial
	_ok(painted_mat != null and painted_mat.get_shader_parameter("albedo_color") == Color(0.8, 0.1, 0.1),
		"adopt/an offered override arriving with its mesh is on the bake, in its colour")
	paint.albedo_color = Color(0.1, 0.2, 0.9)
	shell.set_surface_override_material(0, paint)
	PropLighting.offer(shell, 0)
	var repainted := shell.get_surface_override_material(0) as ShaderMaterial
	_ok(repainted != null and repainted.get_shader_parameter("albedo_color") == Color(0.1, 0.2, 0.9),
		"adopt/a repaint offered again is translated at once, in the new colour")
	_ok(led.get_active_material(0) == led_mat, "adopt/an override nobody offered stays the object's own")
	room.remove_child(shell)
	_ok(shell.get_surface_override_material(0) == paint, "adopt/leaving the room puts the painted material back")
	shell.free()
	# A shell of two surfaces painted one at a time, as CartridgeColor's loop does: offering the first must leave the
	# second as it is, or the loop reads the prop shader as the second's source (the 2026-12-09 headset error).
	var two := MeshInstance3D.new()
	var two_mesh := ArrayMesh.new()
	var box_arrays := BoxMesh.new().get_mesh_arrays()
	for k in 2:
		two_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, box_arrays)
		two_mesh.surface_set_material(k, StandardMaterial3D.new())
	two.mesh = two_mesh
	room.add_child(two)
	var first_paint := StandardMaterial3D.new()
	first_paint.albedo_color = Color(0.2, 0.7, 0.2)
	two.set_surface_override_material(0, first_paint)
	PropLighting.offer(two, 0)
	_ok(two.get_surface_override_material(1) == null and two.get_active_material(1) is BaseMaterial3D,
		"adopt/offering one surface leaves the mesh's other surfaces alone")
	var second_paint := StandardMaterial3D.new()
	second_paint.albedo_color = Color(0.7, 0.2, 0.2)
	two.set_surface_override_material(1, second_paint)
	PropLighting.offer(two, 1)
	await get_tree().process_frame
	var s0 := two.get_surface_override_material(0) as ShaderMaterial
	var s1 := two.get_surface_override_material(1) as ShaderMaterial
	_ok(s0 != null and s1 != null and s0.get_shader_parameter("albedo_color") == Color(0.2, 0.7, 0.2)
		and s1.get_shader_parameter("albedo_color") == Color(0.7, 0.2, 0.2),
		"adopt/both painted surfaces end on the bake, each in its own colour")
	room.remove_child(two)
	_ok(two.get_surface_override_material(0) == first_paint and two.get_surface_override_material(1) == second_paint,
		"adopt/and leaving the room gives both painted materials back")
	two.free()
	var tile_shell := _mesh(StandardMaterial3D.new())
	var tile_paint := StandardMaterial3D.new()
	tile_shell.set_surface_override_material(0, tile_paint)
	shelf.add_child(tile_shell)
	PropLighting.offer(tile_shell, 0)
	await get_tree().process_frame
	_ok(tile_shell.get_surface_override_material(0) == tile_paint, "adopt/an offer under a menu tile stage is not taken")

	# A mesh instance handed ANOTHER mesh while it stands in the room (an arcade slot's fingertip coin: the token, then a
	# quarter): the bake's override is the old mesh's material and must be translated again from the new one's.
	var token_look := StandardMaterial3D.new()
	token_look.albedo_color = Color(0.8, 0.6, 0.2)
	var quarter_look := StandardMaterial3D.new()
	quarter_look.albedo_color = Color(0.7, 0.7, 0.75)
	var coin := _mesh(token_look)
	room.add_child(coin)
	await get_tree().process_frame
	var as_token := coin.get_surface_override_material(0) as ShaderMaterial
	_ok(as_token != null, "remesh/the coin is on the bake as it came in")
	var quarter_box := BoxMesh.new()
	quarter_box.material = quarter_look
	coin.mesh = quarter_box
	PropLighting.mesh_changed(coin)
	var as_quarter := coin.get_surface_override_material(0) as ShaderMaterial
	_ok(as_quarter != null and as_quarter != as_token, "remesh/a new mesh is translated again, not left in the old one's material")
	var twin := _mesh(quarter_look)
	room.add_child(twin)
	await get_tree().process_frame
	_ok(as_quarter == twin.get_surface_override_material(0), "remesh/and it is the material a mesh arriving with that look gets")
	room.remove_child(coin)
	_ok(coin.get_surface_override_material(0) == null, "remesh/leaving the room still takes the bake off")
	coin.free()
	twin.free()

	room.remove_child(spawned)
	_ok(spawned.get_surface_override_material(0) == null, "leaving room restores source material")
	room.add_child(spawned)
	await get_tree().process_frame
	_ok(spawned.get_surface_override_material(0) == replacement, "reentering room converts again")
	var transient := _mesh(StandardMaterial3D.new())
	room.add_child(transient)
	await get_tree().process_frame
	var transient_mat: WeakRef = weakref(transient.get_surface_override_material(0))
	transient.free()
	_ok(transient_mat.get_ref() == null, "despawn releases replacement material")
	lighting.free()
	_ok(first.get_surface_override_material(0) == null, "removing lighting restores surviving props")
	_ok(custom.get_active_material(0) == effect, "cleanup preserves script-owned material")
	room.free()
	unrelated.free()
	_finish()


func _mesh(material: Material) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.material = material
	out.mesh = box
	return out

