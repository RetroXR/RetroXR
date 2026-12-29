## Screen-driven light cast by a television or handheld display.
##
## A tiny canvas viewport turns the live picture into a heavily blurred 12x8
## texture. Three overlapping ordinary spotlights take the left/centre/right
## averages from it. This stays world-locked in XR (Light3D projectors do not),
## while the full video frame never leaves the GPU.
class_name ScreenCastLight
extends SpotLight3D

const BLUR_SHADER := preload("res://Shaders/screen_cast_light.gdshader")

## Stock CRT tube used as the physical-output reference.
const REFERENCE_AREA_M2 := 0.35 * 0.25
const REFERENCE_ENERGY := 1.2
const REFERENCE_RANGE_M := 4.5
const MIN_ENERGY := 0.06
const MAX_ENERGY := 3.0
const MIN_RANGE_M := 0.25
const MAX_RANGE_M := 8.0
const GLOW_ANGLE_DEG := 65.0
const SAMPLE_SIZE := Vector2i(12, 8)
## Under the path tracer: how much of the raster glow is left. That one stands in for all the light a picture throws
## about a room; the tracer bounces it for real, and at full strength one blue screen turned a lit room's ceiling purple.
const TRACED_GAIN := 0.25
## Under the path tracer: how wide the glow's source is, against the panel's height, so its shadows are a screen's.
const TRACED_SIZE := 0.4

var _screen_size_m := Vector2(0.35, 0.25)
var _local_screen_width_m := 0.35
var _lit_energy := REFERENCE_ENERGY
var _source: Texture2D = null
var _source_rect := Rect2(0.0, 0.0, 1.0, 1.0)
var _sample_viewport: SubViewport = null
var _sample_material: ShaderMaterial = null
var _refresh_frame := 0
var _picture_active := false
# A sample read is on its way back from the render thread (AsyncTextureRead).
var _sample_pending := false
var _output_active := false
var _have_colours := false
var _traced := false
var _left_light: SpotLight3D = null
var _right_light: SpotLight3D = null


## Render layer the screens themselves live on, and the one these lights do
## not light. A cast light sits at its own screen's face and points away, so
## it can never light that glass - yet the mobile renderer shades every light
## whose range reaches an object for every pixel of it, and a screen's own
## three cones cost its CRT shader hundreds of ALU per fragment for nothing.
## Measured on a Quest 3 at eye buffer 1.5: the screen draws were 1,400 to
## 1,700 ALU a fragment, a few hundred of it the picture. mark_screen puts a
## screen on this layer alone; the room lights still reach it, so the glass
## keeps its reflections - a room light whose cull mask is narrowed to layer 1
## (the bedroom's globe, window sun, floor bounce and string lights) has to
## carry this bit as well, or its highlight vanishes from the glass.
##
## Mobile only. The desktop renderer has the headroom, and a screen there
## stays on layer 1 exactly as it always did.
const SCREEN_LAYER := 1 << 9

## Every cast light, so QualityManager.apply_screen_lights can reach them.
const GROUP := &"screen_cast_light"


## What the headset's unshaded surfaces are lit with (screen_glow.gdshaderinc), as last set: [at, axis, rgb] twice.
static var _published: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
const GLOBALS: Array[StringName] = [&"screen_glow_at_a", &"screen_glow_axis_a", &"screen_glow_rgb_a",
	&"screen_glow_at_b", &"screen_glow_axis_b", &"screen_glow_rgb_b"]


static var _glow_switch: ShaderInclude = null


## Build the glow into those surfaces' shaders, or take it out: compiled in and dark it still cost a Quest 3 0.23 ms.
## Every shader that includes it recompiles, so only the player's own switch takes it out (Focus Mode only goes dark).
static func compile_glow(on: bool) -> void:
	if _glow_switch == null:
		if not on:
			return
		_glow_switch = load("res://Shaders/screen_glow_switch.gdshaderinc")
	var code := "#define SCREEN_GLOW\n" if on else "\n"
	if _glow_switch.code != code:
		_glow_switch.code = code


## Whether the glow is in those shaders now, so compile_glow(on) would rebuild them.
static func glow_compiled() -> bool:
	return _glow_switch != null and _glow_switch.code.contains("SCREEN_GLOW")


## Give those surfaces the two screens in `room` that light the most as seen from `eye`; none without a room.
static func publish(room: Node, eye := Vector3.ZERO) -> void:
	var best: Array = []
	if room != null and room.is_inside_tree():
		for n: Node in room.get_tree().get_nodes_in_group(GROUP):
			var light := n as ScreenCastLight
			if light == null or not light.is_visible_in_tree() or not room.is_ancestor_of(light) or PropLighting.skipped(light):
				continue
			var rgb := light.emitted()
			var weight := rgb.dot(Vector3(0.2126, 0.7152, 0.0722)) / maxf(light.global_position.distance_to(eye), 0.3)
			if weight > 0.0:
				best.append([weight, light, rgb])
		best.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for slot in 2:
		var at := Vector4.ZERO
		var axis := Vector4.ZERO
		var color := Vector4.ZERO
		if slot < best.size():
			var light: ScreenCastLight = best[slot][1]
			var p := light.global_position
			var d := -light.global_basis.z.normalized()
			var c: Vector3 = best[slot][2]
			at = Vector4(p.x, p.y, p.z, light.spot_range)
			axis = Vector4(d.x, d.y, d.z, light._screen_size_m.length() * 0.5)
			color = Vector4(c.x, c.y, c.z, 0.0)
		var values: Array[Vector4] = [at, axis, color]
		for i in 3:
			if _published[slot * 3 + i] != values[i]:
				_published[slot * 3 + i] = values[i]
				RenderingServer.global_shader_parameter_set(GLOBALS[slot * 3 + i], values[i])


## Its three lights' color times energy together, linear.
func emitted() -> Vector3:
	var sum := Vector3.ZERO
	for light: SpotLight3D in [self, _left_light, _right_light]:
		if light != null and light.visible:
			var c := light.light_color.srgb_to_linear()
			sum += Vector3(c.r, c.g, c.b) * light.light_energy
	return sum


static func screens_on_own_layer() -> bool:
	return RenderingServer.get_current_rendering_method() == "mobile"


static func mark_screen(mesh: MeshInstance3D) -> void:
	if mesh != null and screens_on_own_layer():
		# EYE_ONLY: how the player's camera goes on seeing it once ScreenLayer is at work.
		mesh.layers = SCREEN_LAYER | ScreenLayer.EYE_ONLY


func _ready() -> void:
	add_to_group(GROUP)
	shadow_enabled = false
	spot_angle = GLOW_ANGLE_DEG
	if screens_on_own_layer():
		light_cull_mask &= ~(SCREEN_LAYER | ScreenLayer.EYE_ONLY)
	_left_light = _make_region_light("LeftGlow")
	_right_light = _make_region_light("RightGlow")
	_refresh_frame = randi() % _refresh_interval()
	_apply_tracing(QualityManager != null and QualityManager.effective_path_tracing())
	_apply_physical_output()
	_apply_energy()


## Set the physical panel dimensions. Both intensity and reach follow its linear
## scale (the square root of area), so a pocket LCD never throws a TV-sized cone.
func configure_screen(size_m: Vector2, inherited_scale: float = 1.0) -> void:
	_screen_size_m = Vector2(maxf(size_m.x, 0.001), maxf(size_m.y, 0.001))
	_local_screen_width_m = _screen_size_m.x / maxf(inherited_scale, 0.001)
	_apply_tracing(QualityManager != null and QualityManager.effective_path_tracing())
	_apply_physical_output()


func show_picture(texture: Texture2D,
		region: Rect2 = Rect2(0.0, 0.0, 1.0, 1.0)) -> void:
	if texture == null:
		turn_off()
		return
	var changed := texture != _source or region != _source_rect or not _picture_active
	_source = texture
	_source_rect = region
	_picture_active = true
	_output_active = true
	_apply_energy()
	# Hidden (the switch off, the mobile default), nothing reads a sample: no
	# sampler is built or drawn until refresh_output shows the light. Built
	# anyway, its first draw compiled the blur shader at a handheld's first
	# power-on on the Quest.
	if changed and visible:
		_feed_sampler()
		_request_refresh()


## Point the sampler at the current picture, building it first if needed.
func _feed_sampler() -> void:
	_ensure_sampler()
	_sample_material.set_shader_parameter("source_tex", _source)
	_sample_material.set_shader_parameter("source_rect", Vector4(_source_rect.position.x,
		_source_rect.position.y, _source_rect.size.x, _source_rect.size.y))


## Static states need neither a viewport nor a sampled texture.
func show_solid(color: Color) -> void:
	_picture_active = false
	_output_active = true
	_source = null
	_set_region_colours(color, color, color, true)
	_apply_energy()
	_disable_sampler()


func turn_off() -> void:
	_picture_active = false
	_output_active = false
	_source = null
	_apply_energy()
	_disable_sampler()


## Shadowless for the rasterizer (three cones a screen, each a shadow map), and QualityManager's Shadows setting must not
## make it cast. Traced, a shadow costs no map and a glow without one shines through the cabinet the set stands in.
func _apply_tracing(traced: bool) -> void:
	_traced = traced
	for light: SpotLight3D in [self, _left_light, _right_light]:
		if light == null:
			continue
		if _traced:
			light.remove_from_group("no_shadow")
		else:
			light.add_to_group("no_shadow")
		light.shadow_enabled = _traced
		light.light_size = _screen_size_m.y * TRACED_SIZE if _traced else 0.0


## The switch changed, or the path tracer came or went: re-apply the same output with the new answer.
func refresh_output() -> void:
	_apply_tracing(QualityManager != null and QualityManager.effective_path_tracing())
	_apply_energy()
	if visible and _picture_active:
		_feed_sampler()
		_request_refresh()


func _process(_delta: float) -> void:
	# A switched-off light skips its sampling too - the tiny readback is the
	# other thing this node costs, and nobody reads the colours.
	if not _picture_active or _sample_viewport == null or not visible:
		return
	_refresh_frame += 1
	if _refresh_frame < _refresh_interval():
		return
	_refresh_frame = 0
	_capture_regions()
	_request_refresh()


## A reach of its own (metres), shorter than its size would give, or 0 for the size's: an arcade tube lights the panel and
## the player in front of it, not the far side of the room.
var reach_limit := 0.0:
	set(value):
		reach_limit = value
		_apply_physical_output()


func _apply_physical_output() -> void:
	var linear_scale := sqrt((_screen_size_m.x * _screen_size_m.y) / REFERENCE_AREA_M2)
	_lit_energy = clampf(REFERENCE_ENERGY * linear_scale, MIN_ENERGY, MAX_ENERGY)
	var reach := clampf(REFERENCE_RANGE_M * linear_scale, MIN_RANGE_M, MAX_RANGE_M)
	if reach_limit > 0.0:
		reach = minf(reach, reach_limit)
	spot_range = reach
	spot_angle = GLOW_ANGLE_DEG
	if _left_light != null:
		_left_light.spot_range = reach
		_right_light.spot_range = reach
		_left_light.spot_angle = GLOW_ANGLE_DEG
		_right_light.spot_angle = GLOW_ANGLE_DEG
		_left_light.position.x = -_local_screen_width_m * 0.28
		_right_light.position.x = _local_screen_width_m * 0.28
	_apply_energy()


func _make_region_light(light_name: String) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.name = light_name
	light.shadow_enabled = false
	light.spot_angle = GLOW_ANGLE_DEG
	if screens_on_own_layer():
		light.light_cull_mask &= ~(SCREEN_LAYER | ScreenLayer.EYE_ONLY)
	add_child(light)
	return light


func _apply_energy() -> void:
	# Off means GONE, not dimmed to nothing. The mobile renderer shades every
	# light whose range reaches an object for every pixel of that object, energy
	# or not — it only ranks lights by energy once an object is over its cap. Three
	# spotlights per dark screen, reaching 4-8 m, put the whole floor's light list
	# at the cap: measured 1.5 ms per switched-off Game Boy on a Quest 3.
	# And gone when the player has the switch off (QualityManager
	# .screen_lights_enabled, off by default on the mobile renderer): the
	# picture is still tracked, so flipping the switch lights the room at once.
	visible = _output_active and QualityManager.screen_lights_enabled
	# The three shares add back to the configured physical output. The stronger
	# centre wash prevents three visibly separate cones where they overlap. A
	# solid colour has no left and right to tell apart, so it is one cone at the
	# full output and the side lights are gone for the same reason as above.
	var split := _output_active and _picture_active
	var lit := _lit_energy * (TRACED_GAIN if _traced else 1.0)
	light_energy = (lit * 0.5 if split else lit) if _output_active else 0.0
	if _left_light != null:
		_left_light.visible = split
		_right_light.visible = split
		_left_light.light_energy = lit * 0.25 if split else 0.0
		_right_light.light_energy = lit * 0.25 if split else 0.0


func _ensure_sampler() -> void:
	if _sample_viewport != null:
		return
	_sample_viewport = SubViewport.new()
	_sample_viewport.name = "GlowSampler"
	_sample_viewport.disable_3d = true
	_sample_viewport.size = SAMPLE_SIZE
	_sample_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_sample_viewport)

	_sample_material = ShaderMaterial.new()
	_sample_material.shader = BLUR_SHADER
	var rect := ColorRect.new()
	rect.name = "BlurredPicture"
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.material = _sample_material
	_sample_viewport.add_child(rect)


func _capture_regions() -> void:
	# Headless uses the dummy texture server; there is no rendered image to read.
	if RenderingServer.get_rendering_device() == null:
		return
	# Not get_image(): with the separate render thread that waits for the render
	# thread every few frames, per lit screen. The picture read is the one the
	# sampler drew last time round, as before; its colours land a frame or two on.
	if _sample_pending:
		return
	_sample_pending = true
	AsyncTextureRead.request(_sample_viewport.get_texture(), self, &"_on_sample")


func _on_sample(data: PackedByteArray, width: int, height: int, format: int) -> void:
	_sample_pending = false
	var image := AsyncTextureRead.image_from(data, width, height, format)
	if image == null or image.is_empty() or not _picture_active:
		return
	var sums := [Color(0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0)]
	var counts := [0, 0, 0]
	for y in image.get_height():
		for x in image.get_width():
			@warning_ignore("integer_division")
			var zone := mini(int(x * 3 / image.get_width()), 2)
			sums[zone] += image.get_pixel(x, y)
			counts[zone] += 1
	for zone in 3:
		sums[zone] /= float(maxi(counts[zone], 1))
	_set_region_colours(sums[0], sums[1], sums[2])


func _set_region_colours(left: Color, centre: Color, right: Color,
		immediate := false) -> void:
	var weight := 1.0 if immediate or not _have_colours else 0.45
	light_color = light_color.lerp(centre, weight)
	if _left_light != null:
		_left_light.light_color = _left_light.light_color.lerp(left, weight)
		_right_light.light_color = _right_light.light_color.lerp(right, weight)
	_have_colours = true


func _request_refresh() -> void:
	if _sample_viewport != null:
		# Re-arm explicitly. UPDATE_ONCE is consumed by the renderer, but assigning
		# the same enum again is not a reliable dirty signal on every backend.
		_sample_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_sample_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _disable_sampler() -> void:
	if _sample_viewport != null:
		_sample_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _refresh_interval() -> int:
	return maxi(int(QualityManager.screen_light_interval), 1) if QualityManager else 6
