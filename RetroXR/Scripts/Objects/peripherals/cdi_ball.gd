## CdiBall -- the CD-i's Trackball (22ER9013) and its Roller Controller (22ER9012): a ball that stays
## put and is rolled. A fingertip or a hand laid on the ball turns it, and how far its top travels is
## the pointer's motion. The rest (the two buttons, the cord, the settings panel, the player's own
## mouse bound to it) is CdiMouse's; sliding the case does nothing.
class_name CdiBall
extends CdiMouse

## How far off the ball a fingertip still turns it, in meters.
const REACH := 0.008
const MAX_STEP := 0.04

var _ball: MeshInstance3D = null
var _radius := 0.0
var _on_ball: Dictionary = {}       # the hand's id -> where its tip was, in the ball's frame


func _ready() -> void:
	super._ready()
	_ball = _find_button("Ball")
	if _ball != null:
		_radius = _ball.get_aabb().size.x * 0.5


func _update_sticky() -> void:
	pass


func _palm_candidate() -> Node3D:
	return null


func _process(delta: float) -> void:
	_roll_under_hands()
	super(delta)


func _roll_under_hands() -> void:
	if _ball == null or _poke == null:
		return
	var at := _ball.get_parent_node_3d()
	var seen := {}
	for hand: Node3D in _poke.live_hands():
		var tip := at.global_transform.affine_inverse() * PokeTip.tip_of(hand)
		# Only what stands out of the case.
		if tip.length() > _radius + REACH or tip.y < _radius * 0.25:
			continue
		var id := hand.get_instance_id()
		seen[id] = tip
		PokeTip.engage(hand)
		if _on_ball.has(id):
			roll(tip - (_on_ball[id] as Vector3))
	_on_ball = seen


## Turn the ball by its top moving `step` meters in the case's frame, +X right and +Z toward the player.
func roll(step: Vector3) -> void:
	step.y = 0.0
	step = step.limit_length(MAX_STEP)
	if step.is_zero_approx():
		return
	_accum += Vector2(step.x, step.z)
	if _ball != null and _radius > 0.0:
		var axis := Vector3.UP.cross(step).normalized()
		_ball.transform.basis = (Basis(axis, step.length() / _radius) * _ball.transform.basis).orthonormalized()
