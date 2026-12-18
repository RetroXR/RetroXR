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


## How far (m) the ON half of the cap's face stands IN of the other half, in the model's
## frame: positive when the ON half is in (ON), negative when it is out (OFF). `out` and
## `on_half` in the model's frame, as the model built the rocker with; a primitive's cap is
## drawn square to the model, so they are its own axes too.
static func lean(model: Node3D, sw: RockerSwitch, out: Vector3, on_half: Vector3) -> float:
	var cap := cap_of(sw)
	if cap == null:
		return NAN
	var box := cap.get_aabb()
	var c := box.get_center()
	var reach_out := absf((box.size * 0.5).dot(out.abs()))
	var reach_half := absf((box.size * 0.5).dot(on_half.abs())) * 0.8
	var depth := func(sign: float) -> float:
		var p := cap.global_transform * (c + out * reach_out + on_half * reach_half * sign)
		return -model.to_local(p).dot(out)
	return float(depth.call(1.0)) - float(depth.call(-1.0))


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
