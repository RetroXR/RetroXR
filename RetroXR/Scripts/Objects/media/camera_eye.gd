## CameraEye — a camera in the room whose pictures go to a libretro core.
##
## The room is drawn from this node into a small viewport and each picture is
## handed to the core of the machine the lens belongs to
## (Libretro.PushCameraFrame), for as long as that core has STARTED its camera
## (Libretro.IsCameraActive). What finds the machine, how the lens is turned and
## its angle of view are the subclass's: the Game Boy Camera's (GbCameraEye) is a
## cartridge in a slot, the EyeToy's (EyeToyEye) a USB plug in a socket.
##
## The peripheral asks its machine, as GcMicrophone does: a peripheral holds no
## reference to what it is seated in, and RetroSystem has no signal for a core
## starting. So every frame it asks "am I in a machine, is it on, has its core
## started a camera", which is a few calls when the answer is no.
##
## A second pass over the room costs its draw calls before it costs pixels, and a
## picture read back is a GPU round trip, so both are rationed: one eye arms a
## frame, the pass is taken the frame AFTER it was drawn (never waited for), and
## pictures are taken so many a SECOND, not one every so many frames -- a desktop
## window runs at whatever its monitor does, and the first probe run pushed 2947
## pictures at a core that could take 2110. What it costs on a headset is not
## measured yet.
##
## In passthrough the room is the real one, so the picture is too: while the
## player sees the headset's view of their room, the lens holds the headset's
## camera (PassthroughCamera) and draws its frame behind the scene, reprojected
## to where the lens points (Shaders/gb_camera_passthrough). The headset camera
## sees only what is in front of the face, so a lens turned round or aimed away
## sees black there. Quest 3 / 3S, with the headset-camera permission, which is
## asked for the first time a camera films in passthrough; without it, or
## anywhere else, the lens films the scene as before.
class_name CameraEye
extends Node3D

## Past the glass and the rim round it, so a lens's own body is never in its
## shot (the Game Boy Camera's ball, the EyeToy's focus ring).
const NEAR := 0.02
const FAR := 100.0

## Pictures a second at most. The game's own viewfinder redraws a few times a
## second, so neither is slow to look at; 12 is one frame in six on a Quest at 72.
## Never more than every other frame, whatever these say: a pass is armed on one
## frame and taken on the next.
const RATE_MOBILE := 12.0
const RATE_DESKTOP := 30.0

## The layer the lens camera leaves out and every other camera keeps, which is how
## the backdrop shader tells the lens from the rest (bit 18, layer 19). Nothing
## is put on it.
const LENS_ONLY_LAYER := 1 << 18
## Seconds between asking whether the room is real. Permissions are a JNI call.
const REAL_CHECK_PERIOD := 1.0
const BACKDROP_SHADER := preload("res://Shaders/gb_camera_passthrough.gdshader")
## Loaded, never preloaded: see backdrop_material().
const BACKDROP_DEPTH_SHADER := "res://Shaders/gb_camera_passthrough_depth.gdshader"
## How far the room is taken to be from the headset camera: a sphere it stays on
## while the cartridge moves, so holding the lens out toward it zooms in (half a
## meter nearer is half as much again). What is nearer or farther than this is
## drawn a little off, the more so the farther the lens is from the face.
const BACKDROP_RADIUS := 1.5

## The machine the lens feeds, or null to ask _machine(). A suite supplies one.
var machine_source := Callable()
## The picture for a pass of the given size, or null when there is none. A suite
## supplies a still; the room's comes from the viewport.
var picture_source := Callable()
## Whether to film the real room, or null to ask the headset. A suite supplies one.
var real_source := Callable()
## "depth" or "sphere", or null to read AppPrefs. A suite supplies one.
var backdrop_mode_source := Callable()

## The process frame some eye last armed its viewport on: one a frame, so two
## cameras in a room never draw it twice more in the same one.
static var _armed_on_frame := -1
## The headset-camera permission is asked for once a run, not once a camera.
static var _asked_permission := false

var _viewport: SubViewport = null
var _camera: Camera3D = null
var _armed := false
## Seconds until the next picture may be taken.
var _wait := 0.0
var _feeding: Object = null
## A picture is on its way back from the render thread (AsyncTextureRead), and
## the size the core asked for when it was armed.
var _reading := false
var _reading_size := Vector2i.ZERO
var _reading_for: Object = null
var _backdrop: MeshInstance3D = null
var _sphere_material: ShaderMaterial = null
var _depth_material: ShaderMaterial = null
var _holding_real := false
var _real_check_wait := 0.0


func _ready() -> void:
	# A lens with nothing round it to plug in (a model on show: the warmer's, a
	# probe's) films nothing.
	set_process(_has_body())
	# Two cameras switched on together do not take their pictures together.
	_wait = randf() * _period()


## Whether this lens belongs to a thing that can be plugged into a machine.
## Set up whatever finding the machine needs here; called once, from _ready.
func _has_body() -> bool:
	return true


## The machine this lens feeds while it is on, or null. Its core is asked for
## the camera (get_libretro_node), and nothing else of it is used.
func _machine() -> Object:
	return null


## The lens's angle of view, top to bottom, in degrees.
func lens_fov() -> float:
	return 43.0


func _exit_tree() -> void:
	_feeding = null
	_hold_real(false)


func _process(delta: float) -> void:
	var lib := feed_target()
	if lib != _feeding:
		_feeding = lib
		_armed = false
		_real_check_wait = 0.0
		if lib == null:
			_rest_viewport()
	_real_check_wait -= delta
	if lib == null:
		_hold_real(false)
	elif _real_check_wait <= 0.0:
		_real_check_wait = REAL_CHECK_PERIOD
		_hold_real(wants_real())
		# Room data, or the depth backdrop, switched on (or back on) while filming:
		# depth is asked for again, as it is when filming starts; the fixed
		# sphere chosen instead, it is let go.
		_hold_depth(_holding_real and uses_depth())
	if _holding_real:
		PassthroughCamera.tick()
	if lib == null:
		return
	_wait -= delta
	var size: Vector2i = lib.GetCameraFrameSize()
	if size.x <= 0 or size.y <= 0:
		return
	var picture := _next_picture(size)
	if picture != null:
		push_picture(lib, picture, size)


## The core to hand pictures to right now, or null.
func feed_target() -> Object:
	var machine: Object = machine_source.call() if machine_source.is_valid() \
		else _machine()
	if machine == null or not bool(machine.get("is_powered_on")):
		return null
	var lib: Object = machine.get_libretro_node()
	# Asked of the object and not of ClassDB once: a library built before the
	# camera existed (an Android .so left behind by a Windows-only rebuild) says
	# so only when the missing method is CALLED.
	if lib == null or not lib.has_method("IsCameraActive") or not lib.IsCameraActive():
		return null
	return lib


## Whether the lens films the real room: the player is in passthrough, on a
## headset whose camera a game may use, and has allowed it. The first time the
## answer is no for want of the permission alone, it is asked for.
func wants_real() -> bool:
	if real_source.is_valid():
		return bool(real_source.call())
	if not PassthroughCamera.room_is_real() or not QrScanner.is_available():
		return false
	if QrScanner.has_permission():
		return true
	if not _asked_permission:
		_asked_permission = true
		QrScanner.request_permission()
	return false


## Whether this lens holds the headset camera now.
func is_filming_real() -> bool:
	return _holding_real


func _hold_real(want: bool) -> void:
	if want == _holding_real:
		return
	if want:
		_holding_real = PassthroughCamera.acquire(self)
		# Real surfaces where Meta's depth can run; the sphere where it cannot,
		# or where the player chose it.
		_hold_depth(_holding_real and uses_depth())
	else:
		PassthroughCamera.release(self)
		_hold_depth(false)
		_holding_real = false
		if _backdrop != null:
			_backdrop.visible = false


func _hold_depth(want: bool) -> void:
	if want and not EnvironmentDepth.holds(self):
		EnvironmentDepth.acquire(self)
	elif not want and EnvironmentDepth.holds(self):
		EnvironmentDepth.release(self)


## General > "Libretro Camera Passthrough Subviewport" (AppPrefs.libretro_camera_backdrop):
## "sphere", the default, takes the room to be BACKDROP_RADIUS from the headset
## camera everywhere and asks for no depth; "depth" finds the real room's
## surfaces with Meta's depth.
func uses_depth() -> bool:
	if backdrop_mode_source.is_valid():
		return str(backdrop_mode_source.call()) == "depth"
	var prefs := get_node_or_null("/root/AppPrefs") if is_inside_tree() else null
	return prefs != null and str(prefs.get("libretro_camera_backdrop")) == "depth"


## Hand `picture` to `lib` as a core takes one: exactly `size`, RGBA8, top row
## first. The picture is converted in place.
func push_picture(lib: Object, picture: Image, size: Vector2i) -> bool:
	if picture == null or picture.is_empty():
		return false
	# Never the room's own, which is drawn at this size. mGBA crops a larger
	# picture rather than scaling it, so one is never passed on as it came.
	if picture.get_size() != size:
		picture.resize(size.x, size.y, Image.INTERPOLATE_BILINEAR)
	if picture.get_format() != Image.FORMAT_RGBA8:
		picture.convert(Image.FORMAT_RGBA8)
	return bool(lib.PushCameraFrame(picture.get_data(), size.x, size.y))


func _next_picture(size: Vector2i) -> Image:
	if picture_source.is_valid():
		if _wait > 0.0:
			return null
		_wait = _period()
		return picture_source.call(size)
	if not _can_draw():
		return null
	# One picture on its way back from the render thread at a time.
	if _reading:
		return null
	# Armed on an earlier frame, so drawn by now: taken, not waited for. Not with
	# get_image(), which with the separate render thread makes the main thread
	# wait for the render thread; the picture reaches the core a frame or two on
	# (_on_camera_picture).
	if _armed:
		_armed = false
		_reading = true
		_reading_size = size
		_reading_for = _feeding
		AsyncTextureRead.request(_viewport.get_texture(), self, &"_on_camera_picture")
		return null
	# Set, not added to: a hitch is not made up for with a burst of passes.
	if _wait <= 0.0 and _armed_on_frame != Engine.get_process_frames():
		_wait = _period()
		_arm(size)
	return null


## The picture read back by AsyncTextureRead: to the core being fed now, if any.
func _on_camera_picture(data: PackedByteArray, width: int, height: int, format: int) -> void:
	_reading = false
	var picture := AsyncTextureRead.image_from(data, width, height, format)
	# The core changed while the picture was on its way: it was sized for the old one.
	if picture == null or not is_instance_valid(_feeding) or _feeding != _reading_for:
		return
	push_picture(_feeding, picture, _reading_size)


func _arm(size: Vector2i) -> void:
	_ensure_viewport()
	if _viewport.size != size:
		_viewport.size = size
	_aim()
	_place_backdrop()
	# Disabled first: UPDATE_ONCE is consumed by the renderer, but assigning the
	# same enum again is not a reliable dirty signal on every backend.
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_armed = true
	_armed_on_frame = Engine.get_process_frames()


## Put the camera where this node is. A viewport hands no transform down to what
## is under it, so it does not follow the ball by itself. Rebuilt from the way the
## lens looks and its up, never copied: a body fitted to its cartridge's size per
## axis carries a scale, which would shear the picture and bend the look aside.
func _aim() -> void:
	var lens := global_transform.basis
	_camera.global_transform = Transform3D(
		Basis.looking_at(-lens.z, lens.y), global_transform.origin)


## The lens's own viewport, sharing the room's world, made the first time a core
## asks for a picture. The Camera3D goes UNDER it: anywhere else it would be a
## camera of the player's own viewport, and the first one there becomes current.
func _ensure_viewport() -> void:
	if _viewport != null:
		return
	_viewport = SubViewport.new()
	_viewport.name = "Feed"
	# Never UPDATE_ALWAYS: it draws for as long as it exists, and hangs a headless
	# run outright.
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	# Both are the root viewport's to choose, and a picture this size, dithered to
	# four greys, shows neither. The 3D scaling is left alone on purpose.
	_viewport.msaa_3d = Viewport.MSAA_DISABLED
	_viewport.positional_shadow_atlas_size = 0
	_viewport.gui_disable_input = true
	_camera = Camera3D.new()
	_camera.name = "Lens"
	_camera.fov = lens_fov()
	_camera.near = NEAR
	_camera.far = FAR
	# Posed from _process just before it is drawn. Interpolated between physics
	# ticks it would be drawn where the lens WAS, and the engine says so.
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Everything but the one layer that tells the backdrop it is the lens's.
	_camera.cull_mask = 0xFFFFF & ~LENS_ONLY_LAYER
	_viewport.add_child(_camera)
	add_child(_viewport)
	# The flag: make_current() does not work inside a SubViewport.
	_camera.current = true


## Show the headset camera's latest frame behind the scene, as it was where it
## was taken, or nothing when there is no such frame.
func _place_backdrop() -> void:
	var pose: Variant = PassthroughCamera.world_from_camera() \
		if _holding_real and PassthroughCamera.has_frame() else null
	if pose == null:
		if _backdrop != null:
			_backdrop.visible = false
		return
	if _backdrop == null:
		_backdrop = MeshInstance3D.new()
		_backdrop.name = "Backdrop"
		var quad := QuadMesh.new()
		quad.size = Vector2(2, 2)
		_backdrop.mesh = quad
		# The shader puts it over the whole view, wherever the mesh "is".
		_backdrop.custom_aabb = AABB(Vector3.ONE * -1000.0, Vector3.ONE * 2000.0)
		_backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_backdrop.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_camera.add_child(_backdrop)
	var material := backdrop_material()
	_backdrop.material_override = material
	material.set_shader_parameter("feed", PassthroughCamera.texture())
	material.set_shader_parameter("camera_from_world", Projection((pose as Transform3D).affine_inverse()))
	material.set_shader_parameter("intrinsics", PassthroughCamera.intrinsics())
	material.set_shader_parameter("radius", BACKDROP_RADIUS)
	if material == _depth_material:
		material.set_shader_parameter("tracking_from_world",
			Projection(PassthroughCamera.tracking_from_world()))
	_backdrop.visible = true


## The depth backdrop while Meta's depth is running for this lens, the sphere one
## otherwise. The depth shader names the plugin's globals and compiles only where
## they exist, so it is loaded the first time depth is running, never before.
func backdrop_material() -> ShaderMaterial:
	if _holding_real and uses_depth() and EnvironmentDepth.is_running():
		if _depth_material == null:
			_depth_material = ShaderMaterial.new()
			_depth_material.shader = load(BACKDROP_DEPTH_SHADER) as Shader
		return _depth_material
	if _sphere_material == null:
		_sphere_material = ShaderMaterial.new()
		_sphere_material.shader = BACKDROP_SHADER
	return _sphere_material


func _rest_viewport() -> void:
	if _viewport != null:
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


## Headless has the dummy renderer: a correctly sized picture of nothing.
func _can_draw() -> bool:
	return DisplayServer.get_name() != "headless" \
		and RenderingServer.get_rendering_device() != null


## Seconds from one picture to the next.
func _period() -> float:
	return 1.0 / (RATE_MOBILE if RenderingServer.get_current_rendering_method() == "mobile"
		else RATE_DESKTOP)
