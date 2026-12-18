## Shared checks for a machine's power rocker (RetroSystemModel.build_power_rocker,
## RockerSwitch.adopt_cap), used by amiga_tests, c64_wedge_tests, c128_flat_tests and
## vic20_wedge_tests. Not a suite (no .tscn).
extends RefCounted


## The rocker's cap: the mesh beside the switch on its pivot.
static func cap_of(sw: RockerSwitch) -> MeshInstance3D:
	if sw == null or sw.target == null:
		return null
	for c: Node in sw.target.get_children():
		if c is MeshInstance3D:
			return c as MeshInstance3D
	return null


## How far (m) the ON half of the cap's face stands IN of the other half: positive when
## the ON half is in (ON), negative when it is out (OFF). Measured in the rocker's frame
## (RockerSwitch.adopt_cap: its -Z out of the face, +Y the ON half), so it holds whatever
## frame the cap's mesh is drawn in. `model`, `out` and `on_half` are not needed for it
## (kept for the callers' symmetry with poke_on_half).
static func lean(_model: Node3D, sw: RockerSwitch, _out: Vector3, _on_half: Vector3) -> float:
	var cap := cap_of(sw)
	if cap == null or sw.target.get_parent() == null:
		return NAN
	var frame := sw.target.get_parent() as Node3D
	var to_frame := frame.global_transform.affine_inverse() * cap.global_transform
	var box := cap.get_aabb()
	var out_on := -INF
	var out_off := -INF
	for k in 8:
		var p := to_frame * box.get_endpoint(k)
		if p.y > 0.0:
			out_on = maxf(out_on, -p.z)
		elif p.y < 0.0:
			out_off = maxf(out_off, -p.z)
	return out_off - out_on


## A fingertip on the ON half, pushed into the face through VRHinge's own poke path (the
## track it starts and the torque poke's motion), then let go: whether the rocker is ON.
## The caller unhooks anything the throw would start.
static func poke_on_half(model: Node3D, sw: RockerSwitch, out: Vector3, on_half: Vector3) -> bool:
	var cap := cap_of(sw)
	if cap == null:
		return false
	var box := cap.get_aabb()
	var c := box.get_center()
	var reach_out := absf((box.size * 0.5).dot(out.abs()))
	var reach_half := absf((box.size * 0.5).dot(on_half.abs())) * 0.7
	var tip := cap.global_transform * (c + out * (reach_out + 0.0003) + on_half * reach_half)
	var world_in := -(model.global_basis * out).normalized()
	sw._begin_track(tip)
	sw._on_poke_started(tip, -world_in, VRHinge.POKE_TORQUE)
	for i in 10:
		sw._on_poke_motion(tip + world_in * 0.0005 * float(i + 1), VRHinge.POKE_TORQUE)
	sw._on_poke_ended()
	sw._snap("test")
	return sw.is_on()
