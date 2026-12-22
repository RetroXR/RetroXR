## RetroXRCrt27Shell — the RETRO XR 27-inch television (RetroXR-models generic/crt-tv-27), made for the corner TV stand.
##
## The 14-inch set's shell on a bigger model: the same node names, keys and key door. Two things differ. Its back
## tapers to clear a corner's walls, so its collision steps in with it (SOLID) where the 14-inch set is one box. And
## it has ONE pair of speaker outputs (speaker_out_count = 2 in the scene) and no VGA input.
class_name RetroXRCrt27Shell
extends RetroXRCrtShell

const LEVELS_27 := [
	"res://imported-assets/appliances/crt_tv_27/tv_mobile.glb",
	"res://imported-assets/appliances/crt_tv_27/tv_mobile_lod1.glb",
	"res://imported-assets/appliances/crt_tv_27/tv_mobile_lod2.glb",
]

## The model contract's `solid` boxes, front to back (av_tests holds them to it).
const SOLID: Array[AABB] = [
	AABB(Vector3(-0.3325, -0.29, 0.0838), Vector3(0.665, 0.58, 0.1712)),
	AABB(Vector3(-0.306, -0.29, -0.01), Vector3(0.612, 0.56, 0.0938)),
	AABB(Vector3(-0.27, -0.29, -0.09), Vector3(0.54, 0.542, 0.08)),
	AABB(Vector3(-0.222, -0.29, -0.17), Vector3(0.444, 0.472, 0.08)),
	AABB(Vector3(-0.174, -0.29, -0.21), Vector3(0.348, 0.4, 0.04)),
	AABB(Vector3(-0.149, -0.29, -0.25), Vector3(0.298, 0.356, 0.04)),
]


func level_paths() -> Array:
	return LEVELS_27


func body_boxes(space: Node3D) -> Array[AABB]:
	var to_space := space.global_transform.affine_inverse() * global_transform
	var out: Array[AABB] = []
	for box in SOLID:
		out.append(to_space * box)
	return out
