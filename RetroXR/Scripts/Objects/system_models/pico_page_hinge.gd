## A Storyware page on its hinge: grab its index tab and turn it over to the left.
##
## Only the top page of either stack moves: the next to turn needs every page above
## it turned, and a turned page comes back only while nothing lies on it. Let go part
## way and it falls to whichever side it is nearer, as a card page does.
## The angle is about the hinge's local X (VRHinge); RetroSystemModelPico reads turned().
class_name PicoPageHinge
extends VRHinge

const FALL_DEG_PER_SEC := 420.0

## The book's pages, cover first.
var stack: Array = []
var index := 0


func turned() -> bool:
	return get_rotation_deg() > 90.0


func _can_engage() -> bool:
	for j in stack.size():
		var p := stack[j] as PicoPageHinge
		if j < index and not p.turned():
			return false
		if j > index and p.turned():
			return false
	return true


func _on_idle(delta: float) -> void:
	var deg := get_rotation_deg()
	var goal := max_deg if deg > 90.0 else min_deg
	if is_equal_approx(deg, goal):
		return
	_apply(move_toward(deg, goal, FALL_DEG_PER_SEC * delta), true)
