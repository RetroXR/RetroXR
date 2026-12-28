## A headset as the engine sees one: two eyes, drawn into a texture of its own with the few usage flags an OpenXR
## swapchain's has (openxr_vulkan_extension.cpp). engine_pipeline_tests' main.gd makes that texture.
extends XRInterfaceExtension

var color: RID
var _up := false
var _head: XRPositionalTracker


func _get_name() -> StringName:
	return &"StandInHeadset"


func _get_capabilities() -> int:
	return XRInterface.XR_STEREO


func _is_initialized() -> bool:
	return _up


func _initialize() -> bool:
	_up = true
	_head = XRPositionalTracker.new()
	_head.type = XRServer.TRACKER_HEAD
	_head.name = &"head"
	XRServer.add_tracker(_head)
	return true


func _uninitialize() -> void:
	_up = false


func _get_tracking_status() -> XRInterface.TrackingStatus:
	return XRInterface.XR_NORMAL_TRACKING


func _get_render_target_size() -> Vector2:
	return Vector2(256, 256)


func _get_view_count() -> int:
	return 2


func _get_camera_transform() -> Transform3D:
	return Transform3D()


func _get_transform_for_view(_view: int, cam: Transform3D) -> Transform3D:
	return cam


func _get_projection_for_view(_view: int, aspect: float, near: float, far: float) -> PackedFloat64Array:
	var projection := Projection.create_perspective(70.0, aspect, near, far)
	var out := PackedFloat64Array()
	for column in 4:
		for row in 4:
			out.push_back(projection[column][row])
	return out


func _pre_draw_viewport(_render_target: RID) -> bool:
	return true


func _get_color_texture() -> RID:
	return color


func _process() -> void:
	_head.set_pose(&"default", Transform3D(), Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)


func _pre_render() -> void:
	pass


func _end_frame() -> void:
	pass
