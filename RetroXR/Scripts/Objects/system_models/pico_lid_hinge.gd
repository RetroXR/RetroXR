## The Sega Pico's lid on its hinge: take it by its top edge (the handle) and fold it down over the base, or lift it.
## Let go and it falls the way it leans: shut past halfway (the latches catch it), else back open onto its foot.
## The angle is about the hinge's local X (VRHinge), 0 open; RetroSystemModelPico carries what rides the lid.
class_name PicoLidHinge
extends VRHinge

const FALL_DEG_PER_SEC := 300.0


## Buttons on the lid (RetroSystemModelPico.ride_lid): a ray through one of them is the button's, not the lid's.
var yields_to: Array[VRButton] = []


## The grab is a strip along the lid's top edge, and the eject tab stands on that edge: it lay in front of the tab, so
## a desktop pointer took the lid every time it was aimed at EJECT. A ray that goes through a button's cap is left
## to the walk (InteractionResolver._accepts_pointer), which reaches the button next.
func accepts_pointer_ray(from: Vector3, at: Vector3) -> bool:
	var dir := from.direction_to(at)
	var reach := from.distance_to(at) + 0.1
	for b in yields_to:
		if not is_instance_valid(b) or not b.is_visible_in_tree() or b.collision_layer == 0:
			continue
		var vol := b.desktop_aim_volume()
		if vol.is_empty():
			continue
		var near := InteractionResolver.ray_box_gap(from, dir, vol["to_local"], vol["scale"], vol["box"], reach)
		if float(near["gap"]) <= 0.0005:
			return false
	return true


func closed() -> bool:
	return get_rotation_deg() >= max_deg - 1.0


func _on_idle(delta: float) -> void:
	var deg := get_rotation_deg()
	var goal := max_deg if deg > max_deg * 0.5 else min_deg
	if is_equal_approx(deg, goal):
		return
	_apply(move_toward(deg, goal, FALL_DEG_PER_SEC * delta), true)
