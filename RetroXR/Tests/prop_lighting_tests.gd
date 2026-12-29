extends "res://Tests/test_suite.gd"

# No room load, headset, or preference writes. Exercise the real tree lifecycle.


func _ready() -> void:
	get_tree().create_timer(60.0).timeout.connect(func() -> void: get_tree().quit(1))
	# The boot's own card is up in every process, and a RuntimePropVolume keeps one that is up for itself.
	for id: StringName in LoadingOverlay.owners():
		LoadingOverlay.end(id)
	LoadingOverlay._teardown()
	var room := Node3D.new()
	add_child(room)
	var lighting := PropLighting.new()
	room.add_child(lighting)
	var src := StandardMaterial3D.new()
	src.uv1_scale = Vector3(6, 6, 1)
	src.uv1_offset = Vector3(0.25, 0.5, 0)
	var first := _mesh(src)
	room.add_child(first)
	var ceiling := OmniLight3D.new()
	room.add_child(ceiling)
	var volume := {"irr": null, "dir": null, "min": Vector3.ZERO, "size": Vector3.ONE}
	lighting._start(room, load(PropLighting.PROP_SHADER), volume)
	_ok(ceiling.visible and lighting._room_lights.has(ceiling.get_instance_id()),
		"room/ceiling remains a switch input while detached from the renderer")
	var mod := Node3D.new()
	room.add_child(mod)
	var spot := SpotLight3D.new()
	mod.add_child(spot)
	spot.visible = false
	spot.visible = true
	_ok(lighting._room_lights.has(spot.get_instance_id()), "room/late mod light is detached too")
	var shared_native := StandardMaterial3D.new()
	shared_native.vertex_color_use_as_albedo = true
	# Something the prop shader cannot draw, so the material stays its own.
	shared_native.uv1_triplanar = true
	var a := _mesh(shared_native)
	var b := _mesh(null)
	b.material_override = shared_native
	mod.add_child(a)
	mod.add_child(b)
	var screen := _mesh(null)
	screen.layers = ScreenCastLight.SCREEN_LAYER
	var off := StandardMaterial3D.new()
	screen.set_surface_override_material(0, off)
	mod.add_child(screen)
	await get_tree().process_frame
	_ok(shared_native.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED and shared_native.vertex_color_use_as_albedo,
		"room/late mod and override share an unshaded material with vertex colours intact")
	_ok(screen.get_active_material(0) == off and PropLighting.is_live(off),
		"room/typed screen survives on its own layer, on the bake")
	var new_mesh := BoxMesh.new()
	new_mesh.material = StandardMaterial3D.new()
	a.mesh = new_mesh
	PropLighting.mesh_changed(a)
	_ok(a.get_active_material(0) is ShaderMaterial and shared_native.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED,
		"room/remeshing uses the bake without restoring a still-shared material")
	var lens := StandardMaterial3D.new()
	var led_mesh := _mesh(null)
	led_mesh.set_surface_override_material(0, lens)
	mod.add_child(led_mesh)
	await get_tree().process_frame
	_ok(led_mesh.get_active_material(0) == lens and PropLighting.is_live(lens),
		"kept/an opaque override keeps its object and goes on the bake")
	lens.emission_enabled = true
	lighting._recheck_native()
	_ok(not PropLighting.is_live(lens) and lens.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL,
		"kept/a lamp switched on keeps the shader that glows")
	lens.emission_enabled = false
	lighting._recheck_native()
	_ok(PropLighting.is_live(lens), "kept/switched off it is on the bake again")
	# See-through, point-sampled or not repeating, it is still the room's to light: a cabinet's glass was white and a
	# cable's purple clips were lit in a dark room (2026-12-25).
	lens.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lighting._recheck_native()
	_ok(PropLighting.is_live(lens), "kept/one made see-through stays on the bake")
	lens.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	lighting._recheck_native()
	_ok(not PropLighting.is_live(lens) and lens.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED,
		"kept/one that adds its light, which the prop shader cannot, falls back to unshaded")
	_check_kept_variants(lighting)
	# A rug or a poster on the floor of a dark room: on the bake, not shining on its own. A print is two passes.
	var sheet: Poster = load("res://Scenes/Objects/media/poster.tscn").instantiate()
	sheet.image_path = "res://Textures/vr_splash.png"
	mod.add_child(sheet)
	var paper := (sheet.get_node("Surface/FlatMesh") as MeshInstance3D).get_surface_override_material(0) as StandardMaterial3D
	sheet._apply_glow(false, true)
	await get_tree().process_frame
	lighting._recheck_native()
	_ok(paper != null and PropLighting.is_live(paper), "kept/a poster is on the bake")
	sheet._apply_glow(false, false)
	lighting._recheck_native()
	_ok(not PropLighting.is_live(paper), "kept/...with a trace of light of its own it is not (the control)")
	paper.next_pass = Poster._bare_back(Color.WHITE)
	sheet._apply_glow(false, true)
	lighting._recheck_native()
	_ok(paper.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL and paper.emission_energy_multiplier == 0.0
		and (paper.next_pass as StandardMaterial3D).emission_energy_multiplier == 0.0,
		"kept/a print, which the bake cannot draw, is not left unshaded and gives off nothing")
	sheet.free()
	await _check_game_cases(mod, lighting)
	await _check_stickers(mod, lighting)
	# A material that goes with its object is not given back first: that built a shader for each (4.7 s on a Quest).
	var own := StandardMaterial3D.new()
	own.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	own.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var own_id := own.get_instance_id()
	var own_mesh := _mesh(null)
	own_mesh.set_surface_override_material(0, own)
	mod.add_child(own_mesh)
	await get_tree().process_frame
	_ok(lighting._unlit.has(own_id) and own.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED,
		"kept/a material of the object's own that the prop shader cannot draw is kept unshaded")
	mod.remove_child(own_mesh)
	_ok(own.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED and lighting._leaving.has(own_id),
		"kept/a mesh leaving the room does not give its material back in that frame")
	mod.add_child(own_mesh)
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(lighting._unlit.has(own_id) and int(lighting._unlit[own_id].users) == 1 and lighting._leaving.is_empty(),
		"kept/one put straight back in the room stays on the bake")
	own = null
	own_mesh.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(not lighting._unlit.has(own_id) and not is_instance_id_valid(own_id) and lighting._leaving.is_empty(),
		"kept/one that goes with its object is forgotten")
	mod.free()
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(lens.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL, "kept/despawn restores one that outlives it")
	_ok(shared_native.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL and off.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL,
		"room/despawn restores both native materials")
	_ok(lighting._room_lights.size() == 1, "room/despawn unregisters the late light")
	var trim := StandardMaterial3D.new()
	var bulb := StandardMaterial3D.new()
	bulb.emission_enabled = true
	var strip := _mesh(null)
	var sill := _mesh(null)
	var lamp_part := _mesh(null)
	var unlisted := _mesh(null)
	var untouched := StandardMaterial3D.new()
	for part in [strip, sill, lamp_part, unlisted]:
		part.set_surface_override_material(0, trim)
		room.add_child(part)
	lamp_part.set_surface_override_material(0, bulb)
	unlisted.set_surface_override_material(0, untouched)
	await get_tree().process_frame
	_ok(strip.get_active_material(0) == trim, "trim/unlisted surfaces keep their authored override")
	lighting.static_bake_materials.assign([trim])
	for part in [strip, sill, lamp_part, unlisted]:
		lighting._convert(part)
	var baked_trim := strip.get_active_material(0) as ShaderMaterial
	_ok(baked_trim != null and baked_trim == sill.get_active_material(0), "trim/shared baked material")
	_ok(lamp_part.get_active_material(0) == bulb and unlisted.get_active_material(0) == untouched,
		"trim/emission and unlisted overrides are untouched")
	lighting.use_realtime_trim(true)
	_ok(strip.get_active_material(0) == trim, "trim/probe restores exact source")
	sill.set_surface_override_material(0, untouched)
	lighting.use_realtime_trim(false)
	_ok(strip.get_active_material(0) == baked_trim and sill.get_active_material(0) == untouched,
		"trim/probe respects a repaint during measurement")
	room.remove_child(strip)
	_ok(strip.get_active_material(0) == trim, "trim/leaving the room restores the source")
	for part in [strip, sill, lamp_part, unlisted]:
		part.free()
	lighting.static_bake_materials.clear()
	var replacement := first.get_surface_override_material(0) as ShaderMaterial
	_ok(replacement != null, "existing opaque mesh converted")
	_ok(replacement.get_shader_parameter("uv1_scale") == src.uv1_scale,
		"texture tiling preserved")
	_ok(replacement.get_shader_parameter("uv1_offset") == src.uv1_offset,
		"texture offset preserved")
	var original_shader := replacement.shader
	lighting.use_vertex_props(true)
	_ok(replacement.shader != original_shader and replacement.shader.code.contains("#define VERTEX_GI"),
		"vertex GI replaces the plain plastic shader")
	_ok(replacement.get_shader_parameter("uv1_scale") == src.uv1_scale,
		"vertex GI keeps the prop UVs")
	var shiny := StandardMaterial3D.new()
	shiny.metallic = 1.0
	var shiny_mesh := _mesh(shiny)
	room.add_child(shiny_mesh)
	lighting._convert(shiny_mesh)
	var metal_test := shiny_mesh.get_surface_override_material(0) as ShaderMaterial
	_ok(metal_test != null and metal_test.shader == original_shader, "metals keep per-pixel lighting")
	shiny_mesh.free()
	lighting.use_vertex_props(false)
	_ok(replacement.shader == original_shader, "the sweep restores the original shader")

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
	# One volume over two rooms: each side of the door between them reads the room it faces, a texel out.
	for code: String in [(load(PropLighting.PROP_SHADER) as Shader).code, two_sided]:
		_ok(code.contains("vec3 c = clamp(uvw + face * gi_ahead / gi_size,"), "ahead/both variants read in front of the surface")
	_ok(two_sided.find("n = -n;") < two_sided.find("vec3 face = n;"), "ahead/...a back face in front of the back")
	_ok(replacement.get_shader_parameter("gi_ahead") == 0.0, "ahead/one room's volume is read where the surface is")
	lighting._on_volume_changed({"irr": null, "dir": null, "min": Vector3.ZERO, "size": Vector3.ONE, "ahead": 0.3})
	_ok(replacement.get_shader_parameter("gi_ahead") == 0.3, "ahead/a volume that says so reaches the props")
	lighting._on_volume_changed(volume)
	_ok(replacement.get_shader_parameter("gi_ahead") == 0.0, "ahead/...and goes again with it")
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
	_ok(not built.is_empty() and float(built["ahead"]) == 0.0, "ahead/one room's volume is built to be read in place")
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
		_ok(code.contains("if (dielectric_specular > 0.0 && metal < 1.0)")
			and code.contains("colour = mix(colour, spec, f * dielectric_specular);")
			and code.contains("uniform float dielectric_specular : hint_range(0.0, 1.0) = 1.0;"),
			"sheen/a non-metal mirrors the room (dielectric specular on by default)")

	# The spawn menu's tile stages are, by the tree, inside the room: what stands
	# there is not a prop (META_SKIP), arriving after the start or there before it.
	var stage := Node3D.new()
	stage.set_meta(PropLighting.META_SKIP, true)
	room.add_child(stage)
	var preview_light := OmniLight3D.new()
	stage.add_child(preview_light)
	_ok(not lighting._room_lights.has(preview_light.get_instance_id()), "room/preview light stays independent")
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

	# Shading painted into a mesh's vertices multiplies the albedo. Such a material used to stay off the bake and draw
	# its raw color: the burgundy bean bag was pink on a Quest.
	var vcol_src := StandardMaterial3D.new()
	vcol_src.vertex_color_use_as_albedo = true
	var vcol_srgb_src := StandardMaterial3D.new()
	vcol_srgb_src.vertex_color_use_as_albedo = true
	vcol_srgb_src.vertex_color_is_srgb = true
	var vcol_kept := StandardMaterial3D.new()
	vcol_kept.vertex_color_use_as_albedo = true
	var vcol_mesh := _mesh(vcol_src)
	var vcol_srgb := _mesh(vcol_srgb_src)
	var vcol_worn := _mesh(null)
	vcol_worn.material_override = vcol_kept
	for part in [vcol_mesh, vcol_srgb, vcol_worn]:
		room.add_child(part)
	await get_tree().process_frame
	var vcol_mat := vcol_mesh.get_surface_override_material(0) as ShaderMaterial
	var vcol_srgb_mat := vcol_srgb.get_surface_override_material(0) as ShaderMaterial
	_ok(vcol_mat != null and vcol_mat.shader.code.contains("#define VERTEX_COLOR\n")
		and not vcol_mat.shader.code.contains("#define VERTEX_COLOR_SRGB") and lighting._is_ours(vcol_mat.shader),
		"vertex color/a painted mesh goes on the bake and keeps its painted shading")
	_ok(vcol_srgb_mat != null and vcol_srgb_mat.shader.code.contains("#define VERTEX_COLOR_SRGB"),
		"vertex color/sRGB vertex colors are converted")
	_ok(PropLighting.is_live(vcol_kept), "vertex color/a material its owner keeps is on the bake too")
	_ok(plain_mat != null and not plain_mat.shader.code.contains("#define VERTEX_COLOR"),
		"vertex color/a mesh without them pays nothing for it")
	var tint_at := prop_code.find("base *= COLOR.rgb;")
	_ok(tint_at > prop_code.find("#ifdef VERTEX_COLOR\n") and tint_at < prop_code.find("vec3 colour = "),
		"vertex color/the shader multiplies the albedo before it is lit")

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
	await _check_card_held()
	_check_bedroom_shell()
	_check_bedroom_maps()
	await _check_desktop_walls()
	if DisplayServer.get_name() != "headless":
		await _check_rendered_lights(volume)
		await _check_rendered_override()
		await _check_rendered_variants()
		await _check_rendered_custom()
	_finish()


# A custom mod shader stays lit-capable. Only detaching the actual renderer
# instances can keep its pixels dark when switches or new lights arrive.
func _check_rendered_lights(volume: Dictionary) -> void:
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.size = Vector2i(128, 128)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var room := Node3D.new()
	viewport.add_child(room)
	var camera := Camera3D.new()
	room.add_child(camera)
	camera.position.z = 2
	camera.current = true
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	camera.environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	var surface := MeshInstance3D.new()
	surface.mesh = QuadMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = "shader_type spatial; void fragment() { ALBEDO = vec3(0.7); }"
	surface.material_override = mat
	room.add_child(surface)
	var bulb := OmniLight3D.new()
	bulb.position.z = 1
	bulb.light_energy = 5
	room.add_child(bulb)
	_ok(await _center_red(viewport) > 0.25, "renderer/ordinary shader receives light before baking")
	var lighting := PropLighting.new()
	room.add_child(lighting)
	lighting._start(room, load(PropLighting.PROP_SHADER), volume)
	_ok(await _center_red(viewport) < 0.05, "renderer/baked room suppresses the light")
	bulb.visible = false
	bulb.visible = true
	var late := DirectionalLight3D.new()
	late.light_energy = 5
	room.add_child(late)
	_ok(await _center_red(viewport) < 0.05, "renderer/toggle and late light leave shader dark")
	lighting.free()
	_ok(await _center_red(viewport) > 0.25, "renderer/teardown restores lighting")
	viewport.free()


## Every shader of BAKE_SHADERS, lit by the volume (windowed): dark in a dark room, bright in a bright one, with a
## material given to it after it came in, its own parameters still arriving, and its own shader back at the end.
func _check_rendered_custom() -> void:
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.size = Vector2i(128, 128)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var room := Node3D.new()
	viewport.add_child(room)
	var camera := Camera3D.new()
	room.add_child(camera)
	camera.position.z = 1
	camera.current = true
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	camera.environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	var level := func(v: float) -> Dictionary: return {"irr": _flat_volume(Color(v, v, v)),
		"dir": _flat_volume(Color(0.5, 0.5, 1.0, 0.0)), "min": -Vector3.ONE * 5.0, "size": Vector3.ONE * 10.0}
	var white := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	white.fill(Color(0.8, 0.8, 0.8))
	var picture := ImageTexture.create_from_image(white)
	var lighting := PropLighting.new()
	room.add_child(lighting)
	lighting._start(room, load(PropLighting.PROP_SHADER), level.call(0.8))
	# Painted white, with the attributes cable.gdshader and connector.gdshader read.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 1), Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)]:
		st.set_normal(Vector3.BACK)
		st.set_tangent(Plane(1, 0, 0, 1))
		st.set_color(Color(0.8, 0.8, 0.8, 0.7))
		st.set_custom(0, Color(0, 0, 1))
		st.set_uv(corner)
		st.set_uv2(Vector2.ZERO)
		st.add_vertex(Vector3((corner.x - 0.5) * 0.18, (0.5 - corner.y) * 0.25, 0))
	var card := MeshInstance3D.new()
	card.mesh = st.commit()
	card.position.z = 0.8
	room.add_child(card)
	await get_tree().process_frame
	for path: String in PropLighting.BAKE_SHADERS:
		var label := path.get_file().get_basename()
		var mat := ShaderMaterial.new()
		mat.shader = load(path)
		for uniform: Dictionary in mat.shader.get_shader_uniform_list():
			if uniform["name"] in ["front_texture", "back_texture", "source_tex", "texture_albedo"]:
				mat.set_shader_parameter(uniform["name"], picture)
			elif uniform["name"] in ["tint", "albedo", "cable_color", "poly_color"]:
				mat.set_shader_parameter(uniform["name"], Vector3.ONE * 0.8 if uniform["type"] == TYPE_VECTOR3 else Color(0.8, 0.8, 0.8))
		card.set_surface_override_material(0, mat)
		PropLighting.material_changed(card)
		lighting._on_volume_changed(level.call(0.8))
		var lit := await _center_red(viewport)
		lighting._on_volume_changed(level.call(0.0))
		var dark := await _center_red(viewport)
		print("[probe] %s: %.3f in the light, %.3f in the dark" % [label, lit, dark])
		_ok(card.get_surface_override_material(0) == mat and mat.shader.resource_path == path,
			"custom/%s keeps its own material and shader" % label)
		_ok(lit > dark + 0.1, "custom/%s takes the room's light" % label, "%.3f, %.3f" % [lit, dark])
	var page := ShaderMaterial.new()
	page.shader = load("res://Shaders/paper.gdshader")
	page.set_shader_parameter("front_texture", picture)
	page.set_shader_parameter("back_texture", picture)
	page.set_shader_parameter("fibre_strength", 0.0)   # no grain texture here, and black tilts the normal
	card.set_surface_override_material(0, page)
	PropLighting.material_changed(card)
	# All the light comes from the camera's side: a page's back, turned to it, is as lit as its front.
	var beam: Dictionary = level.call(0.8)
	beam["dir"] = _flat_volume(Color(0.5, 0.5, 1.0, 1.0))
	lighting._on_volume_changed(beam)
	var front := await _center_red(viewport)
	# Interpolated, a turn is still under way eight frames on when the frames are fast.
	card.rotation.y = PI
	card.reset_physics_interpolation()
	var back := await _center_red(viewport)
	_ok(front > 0.5 and absf(front - back) < 0.05, "custom/a page's two sides are lit alike", "%.3f, %.3f" % [front, back])
	page.set_shader_parameter("paper_tint", Color(0, 0, 0))
	_ok(await _center_red(viewport) < front * 0.5, "custom/a parameter set later reaches the picture")
	page.set_shader_parameter("paper_tint", Color.WHITE)
	lighting._on_volume_changed(level.call(0.0))
	var was: bool = QualityManager.screen_lights_enabled
	QualityManager.screen_lights_enabled = true
	QualityManager.apply_screen_lights()
	var screen := ScreenCastLight.new()
	screen.position.z = 1.4
	room.add_child(screen)
	screen.show_solid(Color.WHITE)
	card.rotation.y = 0.0
	card.reset_physics_interpolation()
	var prop := StandardMaterial3D.new()
	for look: Material in [page, prop]:
		card.set_surface_override_material(0, look)
		PropLighting.material_changed(card)
		screen.rotation.y = 0.0
		screen.reset_physics_interpolation()
		var glowing := await _center_red(viewport)
		screen.rotation.y = PI
		screen.reset_physics_interpolation()
		var turned := await _center_red(viewport)
		_ok(glowing > 0.4 and turned < 0.02, "glow/a lit screen lights what it faces and nothing behind it", "%.3f, %.3f" % [glowing, turned])
	screen.rotation.y = 0.0
	screen.reset_physics_interpolation()
	QualityManager.screen_lights_enabled = false
	screen.refresh_output()
	_ok(await _center_red(viewport) < 0.02, "glow/Screen Light off puts it out")
	# Lit by hand, past the switch: only a shader without the glow in it stays dark.
	lighting.set_process(false)
	for slot: int in 3:
		RenderingServer.global_shader_parameter_set(ScreenCastLight.GLOBALS[slot],
			[Vector4(0, 0, 1.4, 5), Vector4(0, 0, -1, 0.2), Vector4(1, 1, 1, 0)][slot])
	for look: Material in [page, prop]:
		card.set_surface_override_material(0, look)
		PropLighting.material_changed(card)
		ScreenCastLight.compile_glow(true)
		var built := await _center_red(viewport)
		ScreenCastLight.compile_glow(false)
		var bare := await _center_red(viewport)
		_ok(built > 0.4 and bare < 0.02, "glow/taken out of the shader with the switch", "%.3f, %.3f" % [built, bare])
	# The two rooms' own walls, which are no prop: by their own shader.
	for file: String in ["chicago", "starlight"]:
		var wall := ShaderMaterial.new()
		wall.shader = load("res://Shaders/%s/baked_surface.gdshader" % file)
		wall.set_shader_parameter("albedo_tex", picture)
		wall.set_shader_parameter("light_range", 0.0)
		card.set_surface_override_material(0, wall)
		ScreenCastLight.compile_glow(true)
		var lit_wall := await _center_red(viewport)
		wall.set_shader_parameter("glow_side", Vector4(0, 0, 1, 1))
		var same_side := await _center_red(viewport)
		wall.set_shader_parameter("glow_side", Vector4(0, 0, -1, -1))
		var far_side := await _center_red(viewport)
		wall.set_shader_parameter("glow_side", Vector4.ZERO)
		ScreenCastLight.compile_glow(false)
		var bare_wall := await _center_red(viewport)
		_ok(lit_wall > 0.3 and bare_wall < 0.02, "glow/%s walls take it, and only with the switch" % file, "%.3f, %.3f" % [lit_wall, bare_wall])
		_ok(absf(same_side - lit_wall) < 0.01 and far_side < 0.02, "glow/%s: a screen past the wall does not count" % file, "%.3f, %.3f" % [same_side, far_side])
	for slot: int in 3:
		RenderingServer.global_shader_parameter_set(ScreenCastLight.GLOBALS[slot], ScreenCastLight._published[slot])
	lighting.set_process(true)
	ScreenCastLight.compile_glow(was)
	QualityManager.screen_lights_enabled = was
	screen.free()
	card.set_surface_override_material(0, page)
	lighting.free()
	var lamp := OmniLight3D.new()
	lamp.position.z = 1.5
	lamp.light_energy = 5
	room.add_child(lamp)
	var with_lamp := await _center_red(viewport)
	lamp.visible = false
	_ok(with_lamp > 0.25 and await _center_red(viewport) < 0.05, "custom/teardown gives a page back to Godot's lights")
	viewport.free()


## What a kept material's own prop shader says: its maps sampled as the material samples them, its alpha written only
## where it is see-through, its depth as its own shader has it.
func _check_kept_variants(lighting: PropLighting) -> void:
	var plain := StandardMaterial3D.new()
	var base := lighting._live_shader(plain).code
	_ok(base.contains("filter_linear_mipmap;") and not base.contains("#define SEE_THROUGH")
		and not base.contains("depth_prepass_alpha"), "kept/a plain one reads its maps as before and writes no alpha")
	var hints := {
		BaseMaterial3D.TEXTURE_FILTER_NEAREST: "filter_nearest,",
		BaseMaterial3D.TEXTURE_FILTER_LINEAR: "filter_linear,",
		BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS: "filter_nearest_mipmap,",
		BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS: "filter_linear_mipmap,",
		BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC: "filter_nearest_mipmap_anisotropic,",
		BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC: "filter_linear_mipmap_anisotropic,",
	}
	for filter: int in hints:
		var m := StandardMaterial3D.new()
		m.texture_filter = filter as BaseMaterial3D.TextureFilter
		m.texture_repeat = false
		var code := lighting._live_shader(m).code
		# Counted over the plain one's: the light volumes are read filter_linear, repeat_disable too.
		var said: String = hints[filter] + " repeat_disable;"
		_ok(lighting._drawable(m) and not lighting._supported(m) and code.count(said) - base.count(said) == 3
			and not code.contains("filter_linear_mipmap;"), "kept/%s all three maps are read so" % hints[filter])
	var modes := {
		BaseMaterial3D.TRANSPARENCY_ALPHA: ["blend_mix, depth_draw_opaque, cull_back", false],
		BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR: ["blend_mix, depth_draw_opaque, cull_back", true],
		BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS: ["blend_mix, depth_draw_opaque, depth_prepass_alpha, cull_back", false],
	}
	for mode: int in modes:
		var m := StandardMaterial3D.new()
		m.transparency = mode as BaseMaterial3D.Transparency
		var code := lighting._live_shader(m).code
		_ok(lighting._drawable(m) and not lighting._supported(m) and code.contains("#define SEE_THROUGH")
			and code.contains(modes[mode][0]) and code.contains("#define ALPHA_CUT") == modes[mode][1],
			"kept/see-through mode %d has its alpha and its depth" % mode)
	var hashed := StandardMaterial3D.new()
	hashed.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
	_ok(not lighting._drawable(hashed), "kept/a hashed one is not drawn by it")
	var again := StandardMaterial3D.new()
	again.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var first := lighting._live_shader(again)
	_ok(first == lighting._live_shader(again.duplicate()), "kept/materials alike share one shader")


## The same in the picture (windowed): glass and a palette's color follow the room's light down to dark, a pane covers
## what is behind it by its alpha and no more, a cutout is cut, and a texel's edge stays an edge.
func _check_rendered_variants() -> void:
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.size = Vector2i(128, 128)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var room := Node3D.new()
	viewport.add_child(room)
	var camera := Camera3D.new()
	room.add_child(camera)
	camera.position.z = 2
	camera.current = true
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	camera.environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	var pane := MeshInstance3D.new()
	pane.mesh = QuadMesh.new()
	(pane.mesh as QuadMesh).size = Vector2(4, 4)
	room.add_child(pane)
	var level := func(v: float) -> Dictionary: return {"irr": _flat_volume(Color(v, v, v)),
		"dir": _flat_volume(Color(0.5, 0.5, 1.0, 0.0)), "min": -Vector3.ONE * 5.0, "size": Vector3.ONE * 10.0}
	var lighting := PropLighting.new()
	room.add_child(lighting)
	lighting._start(room, load(PropLighting.PROP_SHADER), level.call(0.5))
	var wear := func(m: BaseMaterial3D) -> void:
		m.roughness = 1.0
		pane.set_surface_override_material(0, m)
		lighting._prepare_geometry(pane)
	var texels := Image.create(2, 1, false, Image.FORMAT_RGBA8)
	texels.set_pixel(0, 0, Color(1, 1, 1, 1))
	texels.set_pixel(1, 0, Color(0, 0, 0, 0))
	var two := ImageTexture.create_from_image(texels)

	var solid := StandardMaterial3D.new()
	wear.call(solid)
	var full := (await _picture(viewport)).get_pixel(64, 64).srgb_to_linear().r
	for mode: int in [BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS]:
		var glass := StandardMaterial3D.new()
		glass.albedo_color.a = 0.25
		glass.transparency = mode as BaseMaterial3D.Transparency
		wear.call(glass)
		lighting._on_volume_changed(level.call(0.5))
		var lit := (await _picture(viewport)).get_pixel(64, 64).srgb_to_linear().r
		lighting._on_volume_changed(level.call(0.0))
		var dark := (await _picture(viewport)).get_pixel(64, 64).srgb_to_linear().r
		print("[probe] glass, mode %d: %.3f lit (a solid one %.3f), %.3f in the dark" % [mode, lit, full, dark])
		_ok(absf(lit - full * 0.25) < 0.02, "variants/glass of mode %d covers by its alpha" % mode, "%.3f of %.3f" % [lit, full])
		_ok(dark < 0.005, "variants/and is not seen in a dark room", "%.3f" % dark)
	lighting._on_volume_changed(level.call(0.5))
	var palette := StandardMaterial3D.new()
	palette.albedo_texture = two
	palette.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	palette.texture_repeat = false
	wear.call(palette)
	var crisp := await _picture(viewport)
	_ok(absf(crisp.get_pixel(58, 64).srgb_to_linear().r - full) < 0.02 and crisp.get_pixel(70, 64).r < 0.12,
		"variants/a point-sampled texel keeps its edge", "%s | %s" % [crisp.get_pixel(58, 64), crisp.get_pixel(70, 64)])
	lighting._on_volume_changed(level.call(0.0))
	_ok((await _picture(viewport)).get_pixel(58, 64).r < 0.02, "variants/and goes dark with the room")
	lighting._on_volume_changed(level.call(0.5))
	var leaf := StandardMaterial3D.new()
	leaf.albedo_texture = two
	leaf.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	leaf.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	camera.environment.background_color = Color(0, 0, 1)
	wear.call(leaf)
	var cut := await _picture(viewport)
	_ok(cut.get_pixel(58, 64).r > 0.3 and cut.get_pixel(70, 64).b > 0.9, "variants/a cutout is cut",
		"%s | %s" % [cut.get_pixel(58, 64), cut.get_pixel(70, 64)])
	viewport.free()


func _picture(viewport: SubViewport) -> Image:
	for i in 8:
		await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()


# A mod's painted plug: an opaque override its owner keeps. It must take the room's light, follow a repaint made on
# the object itself, and let a lamp be switched on and off. Read from the picture: the node's material never changes.
func _check_rendered_override() -> void:
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.size = Vector2i(128, 128)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var room := Node3D.new()
	viewport.add_child(room)
	var camera := Camera3D.new()
	room.add_child(camera)
	camera.position.z = 2
	camera.current = true
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	camera.environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	var plug := MeshInstance3D.new()
	plug.mesh = QuadMesh.new()
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color8(196, 196, 200)
	plug.set_surface_override_material(0, paint)
	room.add_child(plug)
	var twin := MeshInstance3D.new()
	twin.mesh = QuadMesh.new()
	twin.mesh.surface_set_material(0, paint.duplicate())
	twin.visible = false
	room.add_child(twin)
	var dim := {"irr": _flat_volume(Color(0.2, 0.2, 0.2)), "dir": _flat_volume(Color(0.5, 0.5, 1.0, 0.0)),
		"min": -Vector3.ONE * 5.0, "size": Vector3.ONE * 10.0}
	var lighting := PropLighting.new()
	room.add_child(lighting)
	lighting._start(room, load(PropLighting.PROP_SHADER), dim)
	var lit := await _center_red(viewport)
	plug.visible = false
	twin.visible = true
	var as_mesh := await _center_red(viewport)
	plug.visible = true
	twin.visible = false
	print("[probe] painted plug %.3f, the same colour as a mesh material %.3f" % [lit, as_mesh])
	_ok(plug.get_active_material(0) == paint and lit < 0.6 and lit > 0.1, "kept/a painted override takes the room's dim light")
	_ok(absf(lit - as_mesh) < 0.02, "kept/and draws as the same colour does on a mesh")
	paint.albedo_color = Color(0.0, 0.0, 0.9)
	_ok(await _center_red(viewport) < lit * 0.5, "kept/a repaint on the kept material reaches the picture")
	paint.emission = Color(1, 0, 0)
	paint.emission_enabled = true
	_ok(await _center_red(viewport) > 0.8, "kept/a lamp switched on glows")
	paint.emission_enabled = false
	paint.albedo_color = Color8(196, 196, 200)
	_ok(absf(await _center_red(viewport) - lit) < 0.02, "kept/and switched off moments later is lit by the room again")
	var bright := dim.duplicate()
	bright["irr"] = _flat_volume(Color(0.8, 0.8, 0.8))
	lighting._on_volume_changed(bright)
	_ok(await _center_red(viewport) > lit + 0.1, "kept/the light switch reaches it")
	lighting.free()
	var lamp := OmniLight3D.new()
	lamp.position.z = 1
	lamp.light_energy = 5
	room.add_child(lamp)
	var with_lamp := await _center_red(viewport)
	lamp.visible = false
	_ok(with_lamp > 0.25 and await _center_red(viewport) < 0.05, "kept/teardown gives it back to Godot's lights")
	viewport.free()


## The loading card stays up until the room's props have their light: coming down before it, it showed six seconds of
## 9-25 fps (Quest 3, 2026-12-23).
func _check_card_held() -> void:
	var empty := _lamp_room()
	await get_tree().process_frame
	_ok(not LoadingOverlay.is_active(), "card/a room built with no card up puts none up", str(LoadingOverlay.owners()))
	empty.free()

	LoadingOverlay.begin(&"suite_room", "ROOM")
	var room := _lamp_room()
	var vol := room.get_node("Volume") as RuntimePropVolume
	await get_tree().process_frame
	_ok(LoadingOverlay.owners().has(&"prop_light"), "card/one that is up is kept up for the light")
	LoadingOverlay.set_phase(&"suite_room", "RESTORING OBJECTS", 0.0)
	_ok(LoadingOverlay.aggregate_progress() < 0.02, "card/and the bar does not start further on for it",
		str(LoadingOverlay.aggregate_progress()))
	_eq(LoadingOverlay._panel._status_text, "RESTORING OBJECTS", "card/nor are the restore's words covered")
	await get_tree().create_timer(0.8).timeout
	_ok(vol.get("_prop") != null and LoadingOverlay.owners().has(&"prop_light"), "card/lit, it still waits for the restore")

	# The restore's last act: a lamp of its own, with the light of the room before it already on the props.
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(2, 1, 0)
	room.add_child(lamp)
	LoadingOverlay.end(&"suite_room")
	_eq(LoadingOverlay._panel._status_text, "LIGHTING THE ROOM", "card/what is left is said")
	var lit_with := ""
	for i in 600:
		if not LoadingOverlay.owners().has(&"prop_light"):
			lit_with = vol.get("_signature")
			break
		await get_tree().process_frame
	_ok(lit_with.contains(str(lamp.get_instance_id())), "card/and it goes with the restored lamp's light on the props", lit_with)
	_ok(not bool(vol.get("_busy")), "card/not with that light still being built")

	# A light state built ahead has no say in when a state to show is built.
	vol.set("_busy_ahead", true)
	vol.set("_busy", false)
	(vol.get("_cache") as Dictionary).clear()
	vol.set("_pending", false)
	vol.call("_rebuild")
	var queued := BackgroundTask._low.values()
	_ok(bool(vol.get("_busy")) and not bool(vol.get("_pending")), "card/a state to show does not wait for one built ahead")
	_ok(not queued.has("RuntimePropVolume"), "card/nor in the pool's ordinary queue", str(queued))
	while bool(vol.get("_busy")):
		await get_tree().process_frame

	LoadingOverlay.begin(&"suite_room", "ROOM")
	var gone := _lamp_room()
	await get_tree().process_frame
	gone.free()
	_ok(not LoadingOverlay.owners().has(&"prop_light"), "card/a room that goes lets go of it")
	LoadingOverlay.end(&"suite_room")
	room.free()


func _lamp_room() -> Node3D:
	var room := Node3D.new()
	add_child(room)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2, 0)
	room.add_child(lamp)
	var vol := RuntimePropVolume.new()
	vol.name = "Volume"
	vol.room = room
	room.add_child(vol)
	return room


func _flat_volume(color: Color) -> ImageTexture3D:
	var slices: Array[Image] = []
	for i in 2:
		var slice := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		slice.fill(color)
		slices.append(slice)
	var out := ImageTexture3D.new()
	out.create(Image.FORMAT_RGBA8, 2, 2, 2, false, slices)
	return out


func _center_red(viewport: SubViewport) -> float:
	for i in 8:
		await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image().get_pixel(64, 64).r


func _check_bedroom_shell() -> void:
	var shell := ShellLighting.new()
	var full := load("res://Shaders/pbr_surface_unshaded.gdshader") as Shader
	var wall := ShaderMaterial.new()
	wall.shader = full
	var floor_mat := ShaderMaterial.new()
	floor_mat.shader = full
	var exterior := ShaderMaterial.new()
	exterior.shader = full
	shell._materials.assign([wall, floor_mat, exterior])
	shell._layers = PackedInt32Array([1, 1, 2])
	shell.gi_bake = "bedroom"
	shell._volumes = {"on": {}}
	shell._specialize_bedroom()
	_ok(wall.shader == full, "shell/missing off bake keeps the analytic fallback")
	shell._volumes["off"] = {}
	shell.gi_bake = "other"
	shell._specialize_bedroom()
	_ok(wall.shader == full, "shell/other rooms keep their shader")
	shell.gi_bake = "bedroom"
	shell._specialize_bedroom()
	var baked := wall.shader
	_ok(baked != full and baked == floor_mat.shader and baked.code.contains("#define BAKED_SHELL"),
		"shell/covered bedroom surfaces share the baked shader")
	_ok(exterior.shader == full, "shell/exterior stays outside the volume")
	wall.set_shader_parameter("gi_tint", Vector3(0.2, 0.3, 0.4))
	shell.use_full_shell(true)
	_ok(wall.shader == full, "shell/comparison restores the general shader")
	shell.use_full_shell(false)
	_ok(wall.shader == baked and wall.get_shader_parameter("gi_tint") == Vector3(0.2, 0.3, 0.4),
		"shell/comparison keeps the current daylight tint")
	shell.free()


## A desktop's Shadows off puts the bedroom's shell on its lightmaps, live, and gives back exactly what it took: the
## materials are the scene file's own and outlive the room.
func _check_desktop_walls() -> void:
	if ShellLighting.active() or not QualityManager.is_desktop():
		return
	var was: int = QualityManager.shadow_quality
	QualityManager.shadow_quality = QualityManager.ShadowQuality.MEDIUM
	QualityManager.apply_shadow_quality()
	var room := (load("res://Scenes/BedroomScene.tscn") as PackedScene).instantiate() as Node3D
	var rig := room.get_node("PlayerRig")
	room.remove_child(rig)
	rig.free()
	add_child(room)
	await get_tree().process_frame
	var shell := room.get_node("ShellLighting") as ShellLighting
	var baked: Dictionary = load("res://Scenes/baked/bedroom_maps.res").get_meta("meshes")
	var before := _wall_state(room, baked)
	var dusk := room.get_node("Dusk") as Light3D
	_ok(before.all(func(w: Array) -> bool: return w[2] == "pbr_surface.gdshader"), "desk/lit walls with Shadows on")
	QualityManager.shadow_quality = QualityManager.ShadowQuality.OFF
	QualityManager.apply_shadow_quality()
	_ok(_wall_state(room, baked).all(func(w: Array) -> bool: return w[2] == "bedroom_lightmap.gdshader"),
		"desk/Shadows off: every baked wall on its lightmap, live")
	_ok(shell.is_processing(), "desk/...and following the light switch")
	_ok(dusk.visible, "desk/...the props keep the lights they had")
	QualityManager.shadow_quality = QualityManager.ShadowQuality.MEDIUM
	QualityManager.apply_shadow_quality()
	_ok(_wall_state(room, baked) == before, "desk/Shadows on again: the same meshes, materials and shaders")
	_ok(not shell.is_processing(), "desk/...and nothing left running")
	QualityManager.shadow_quality = QualityManager.ShadowQuality.OFF
	QualityManager.apply_shadow_quality()
	remove_child(room)
	_ok(_wall_state(room, baked) == before, "desk/a room left with Shadows off gives its materials back")
	room.free()
	QualityManager.shadow_quality = was
	QualityManager.apply_shadow_quality()


func _wall_state(room: Node3D, baked: Dictionary) -> Array:
	var out := []
	for path: NodePath in baked:
		var mi := room.get_node(path) as MeshInstance3D
		var mat := mi.get_surface_override_material(0) as ShaderMaterial
		out.append([mi.mesh, mat, mat.shader.resource_path.get_file()])
	return out


## The bedroom's lightmaps are the default, and a wall edited since the bake silently falls back to the volume.
func _check_bedroom_maps() -> void:
	var data: Resource = load("res://Scenes/baked/bedroom_maps.res")
	_ok(data != null and data.has_meta("on") and data.has_meta("off"), "maps/both switch states are baked")
	var baked: Dictionary = data.get_meta("meshes")
	var room := (load("res://Scenes/BedroomScene.tscn") as PackedScene).instantiate() as Node3D
	var stale: Array[String] = []
	for path: NodePath in baked:
		var mi := room.get_node_or_null(path) as MeshInstance3D
		if mi == null or mi.mesh == null or mi.mesh.get_aabb() != baked[path][2]:
			stale.append(String(path))
			continue
		var xf := mi.transform
		var parent := mi.get_parent() as Node3D
		while parent != room:
			xf = parent.transform * xf
			parent = parent.get_parent() as Node3D
		if not xf.is_equal_approx(baked[path][1]):
			stale.append(String(path))
	_ok(baked.size() == 19 and stale.is_empty(), "maps/every baked wall is still the scene's (else --bake-maps)",
		"%d baked, stale %s" % [baked.size(), stale])
	var missing: Array[String] = []
	for node in room.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.get_surface_override_material(0) as ShaderMaterial if mi.mesh != null and mi.mesh.get_surface_count() > 0 else null
		if mat != null and mat.get_shader_parameter("shell") == true and mi.layers & 1 and not baked.has(room.get_path_to(mi)):
			missing.append(String(room.get_path_to(mi)))
	_ok(missing.is_empty(), "maps/and every wall of the scene is baked", str(missing))
	room.free()


func _mesh(material: Material) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.material = material
	out.mesh = box
	return out


## A game case's cover is decoded on a worker, so it lands on a case the room has already converted; a manual's page
## lands later still. Left out, both stood under Godot's lights, which a headset has none of: the room's one ambient on
## them everywhere, no lamp's light in a lit room and no dark corner in a dark one.
func _check_game_cases(mod: Node3D, lighting: PropLighting) -> void:
	var art := ImageTexture.create_from_image(Image.create_empty(1024, 680, true, Image.FORMAT_RGB8))
	for kind: Array in [["jewel", "single", ""], ["jewel", "longbox", ""], ["keep", "single", ""], ["keep", "single", "smoke"]]:
		var tag := "case/%s %s %s" % kind
		var c: RetroGameCase = load("res://Scenes/Objects/media/game_case.tscn").instantiate()
		c.case_family = kind[0]
		c.case_variant = kind[1]
		c.case_color = kind[2]
		c.freeze = true
		mod.add_child(c)
		await get_tree().process_frame
		await get_tree().process_frame
		_eq(_off_the_bake(c, lighting), [] as Array[String], "%s: bare, all of it on the bake" % tag)
		_ok(c.model.apply_box_texture(art) == OK, "%s: takes its cover" % tag)
		var printed := 0
		for mi in c.find_children("*", "MeshInstance3D", true, false):
			for i in (mi as MeshInstance3D).get_surface_override_material_count():
				var m := (mi as MeshInstance3D).get_active_material(i) as StandardMaterial3D
				printed += int(m != null and m.albedo_texture == art)
		_ok(printed > 0, "%s: ...and wears it" % tag, str(printed))
		_eq(_off_the_bake(c, lighting), [] as Array[String], "%s: the cover too, landing late" % tag)
		if kind[0] == "keep":
			c._manual_proxy = c._build_manual_proxy()
			await get_tree().process_frame
			await get_tree().process_frame
			var page := StandardMaterial3D.new()
			page.albedo_texture = art
			c._show_manual_front(page)
			_eq(_off_the_bake(c, lighting), [] as Array[String], "%s: and its manual's front" % tag)
		c.free()


## A cartridge's sticker and a tape's are decoded on a worker as a case's cover is.
func _check_stickers(mod: Node3D, lighting: PropLighting) -> void:
	var art := ImageTexture.create_from_image(Image.create_empty(256, 256, true, Image.FORMAT_RGB8))
	# Painted on the model's own label, on a spine-labelled one, and on the plain box's face.
	for sys: String in ["snes", "nes", "gb", "n64", "genesis", "atari2600", "colecovision", "n64dd"]:
		var cart: RetroCartridge = load("res://Scenes/Objects/media/cartridge.tscn").instantiate()
		cart.systemid = sys
		cart.freeze = true
		mod.add_child(cart)
		await get_tree().process_frame
		await get_tree().process_frame
		var before := _off_the_bake(cart, lighting)
		cart._dress_label_art(art)
		var worn := 0
		for mi: MeshInstance3D in cart.find_children("*", "MeshInstance3D", true, false):
			for i in mi.mesh.get_surface_count() if mi.mesh != null else 0:
				var m := mi.get_active_material(i) as StandardMaterial3D
				worn += int(m != null and m.albedo_texture == art)
		_ok(worn > 0, "sticker/%s: wears its art" % sys, str(worn))
		await get_tree().process_frame
		await get_tree().process_frame
		_eq(_off_the_bake(cart, lighting), before, "sticker/%s: on the bake, landing late" % sys)
		_eq(before, [] as Array[String], "sticker/%s: and the bare cartridge was" % sys)
		cart.free()
	var tape := VhsCassette.new()
	mod.add_child(tape)
	await get_tree().process_frame
	await get_tree().process_frame
	tape.set_label("LabelFace", art)
	_eq(_off_the_bake(tape, lighting), [] as Array[String], "sticker/vhs: on the bake, landing late")
	tape.free()


## The surfaces under `root` that Godot's own lights are to light, by name.
func _off_the_bake(root: Node, lighting: PropLighting) -> Array[String]:
	var out: Array[String] = []
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			var base := m as BaseMaterial3D
			var own := m as ShaderMaterial
			if base != null and (PropLighting.is_live(base) or (base.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
					and not lighting._unlit.has(base.get_instance_id()))):
				continue
			if own != null and own.shader != null and (lighting._is_ours(own.shader) or lighting._custom.has(own.get_instance_id())):
				continue
			out.append("%s:%d %s" % [mi.name, i, m.resource_name if m != null else "none"])
	return out
