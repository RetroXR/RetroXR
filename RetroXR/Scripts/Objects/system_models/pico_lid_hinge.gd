## The Sega Pico's lid on its hinge: take it by its top edge (the handle) and fold it down over the base, or lift it.
## Let go and it falls the way it leans: shut past halfway (the latches catch it), else back open onto its foot.
## The angle is about the hinge's local X (VRHinge), 0 open; RetroSystemModelPico carries what rides the lid.
class_name PicoLidHinge
extends VRHinge

const FALL_DEG_PER_SEC := 300.0


func closed() -> bool:
	return get_rotation_deg() >= max_deg - 1.0


func _on_idle(delta: float) -> void:
	var deg := get_rotation_deg()
	var goal := max_deg if deg > max_deg * 0.5 else min_deg
	if is_equal_approx(deg, goal):
		return
	_apply(move_toward(deg, goal, FALL_DEG_PER_SEC * delta), true)
