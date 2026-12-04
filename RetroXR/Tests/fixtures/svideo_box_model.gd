## The stand-in box with an S-VIDEO OUT beside its phono row, for av_tests: what a mod's
## console (the PC-FX's) answers in svideo_out_jack(). 40 mm along -X from the VIDEO OUT
## jack, on the same face.
extends RetroSystemModelDefault


func svideo_out_jack() -> Dictionary:
	var host := get_parent() as Node3D
	var video := host.get_node_or_null("VideoOut") as Node3D if host != null else null
	if video == null:
		return {}
	var n := (global_transform.basis.inverse() * video.global_transform.basis.z).normalized()
	# The phono zone stands 10 mm off the face (rca_port.tscn): the face is behind it.
	var face := to_local(video.global_position) - n * 0.010
	return {"position": face + Vector3(-0.04, 0.0, 0.0), "normal": n}
