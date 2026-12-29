## One leg of engine_pipeline_tests: things with shaders of their own are loaded BEHIND the camera, given all the time the
## engine needs to make their pipelines, and then put in front of it. Says how many it made ahead and how many it had to
## make as they were drawn, with the frame waiting.
##
##     -- <window|headset> <the viewport's MSAA> [foveated] [other_view] [forgotten]
extends SceneTree

const THINGS := 4
const OTHER_LAYER := 1 << 9 # Of the other view and the one thing it sees.
const READY_FRAMES := 20 # With nothing new made in them, the engine is done preparing.

var _headset: XRInterfaceExtension


func _initialize() -> void:
	# First of all: no such line means the engine found nothing to draw with.
	print("RENDERER %s | %s" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name()])
	if RenderingServer.get_current_rendering_method() != "mobile":
		quit()
		return
	var args := OS.get_cmdline_user_args()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 120
	root.msaa_3d = int(args[1]) as Viewport.MSAA
	if args[0] == "headset":
		_headset = (load("res://stand_in_headset.gd") as GDScript).new()
		RenderingServer.call_on_render_thread(_make_picture)
		while not (_headset.get("color") as RID).is_valid():
			await process_frame
	var origin := XROrigin3D.new()
	var camera := XRCamera3D.new()
	origin.add_child(camera)
	root.add_child(origin)
	camera.current = true
	if _headset != null:
		XRServer.add_interface(_headset)
		_headset.initialize()
		XRServer.primary_interface = _headset
		root.use_xr = true
	if "foveated" in args:
		var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		image.fill(Color(0.5, 0.5, 0.0))
		root.vrs_mode = Viewport.VRS_TEXTURE
		root.vrs_texture = ImageTexture.create_from_image(image)
	if "other_view" in args:
		var other := SubViewport.new()
		other.size = Vector2i(64, 64)
		other.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(other)
		var eye := Camera3D.new()
		eye.cull_mask = OTHER_LAYER
		other.add_child(eye)
		eye.current = true
		_thing(-2, -2.0).layers = OTHER_LAYER
	_thing(-1, -2.0) # The first thing drawn tells the engine what kind of pass to prepare for.
	for i in 30:
		await process_frame

	var before := _made()
	var things: Array[MeshInstance3D] = []
	for i in THINGS:
		things.append(_thing(i, 4.0))
	var last := before
	var quiet := 0
	while quiet < READY_FRAMES or _made()[0] == before[0]:
		await create_timer(0.05).timeout
		quiet = quiet + 1 if _made() == last else 0
		last = _made()
	if "forgotten" in args:
		# Another shadow filter is another shader for everything lit: the engine lets go of all it has made.
		RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)
	for thing in things:
		thing.position.z = -2.0
	for i in 10:
		await process_frame
	var after := _made()
	print("COUNTED things=%d ahead=%d at_draw=%d drawn=%d" % [THINGS, last[0] - before[0], after[1] - before[1],
		after[2] - before[2]])
	print("FINISHED")
	quit()


## Pipelines made since the start: ahead of time, as something was drawn, and the specialized ones, of which every thing
## drawn asks for one.
func _made() -> Array[int]:
	return [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE)
			+ RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION)]


func _make_picture() -> void:
	var format := RDTextureFormat.new()
	format.width = 256
	format.height = 256
	format.array_layers = 2
	format.texture_type = RenderingDevice.TEXTURE_TYPE_2D_ARRAY
	format.format = RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM
	format.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_COLOR_ATTACHMENT_BIT
	format.add_shareable_format(RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM)
	format.add_shareable_format(RenderingDevice.DATA_FORMAT_R8G8B8A8_SRGB)
	_headset.set("color", RenderingServer.get_rendering_device().texture_create(format, RDTextureView.new()))


func _thing(index: int, z: float) -> MeshInstance3D:
	var shader := Shader.new()
	shader.code = "shader_type spatial;\nvoid fragment() { ALBEDO = vec3(fract(UV.x * %d.5), UV.y, 0.5); }" % (index + 3)
	var material := ShaderMaterial.new()
	material.shader = shader
	var thing := MeshInstance3D.new()
	thing.mesh = BoxMesh.new()
	thing.material_override = material
	thing.scale = Vector3.ONE * 0.2
	thing.position = Vector3((index % 4) * 0.3 - 0.45, 0.0, z)
	root.add_child(thing)
	return thing
