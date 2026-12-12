## R.O.B.'s motors: where its body turns to, how high its shoulders are, whether its
## arms are open, and the red LED, driven by the commands RobDecoder reads off the
## screen. Plain data, stepped by NesRob each physics tick, so it can be checked with
## no room at all (rob_tests drive/).
##
## The hardware (nesdev wiki R.O.B.; the model's README, read off the design patent):
##   * the body turns through five stops facing slots 5 4 3 2 1, -124.7 -53.9 0 53.9
##     124.7 degrees (+ toward its own left, +X): LEFT is +1 stop, RIGHT -1;
##   * the shoulders ride the spine through six stops 14 mm apart, the top first;
##     UP and DOWN move one stop or two;
##   * the arms open to 13.5 degrees and close until they meet: bare hands at 0, the
##     gyro hands' claws at 8, the block hands' pads at 2.5 (the parts' ArmStopAnchor);
##   * RESET: LED off, arms open, the body to its rightmost stop and the shoulders to
##     the top, then back to the middle. The firmware seeks its notches the same way
##     at power-on.
## Not known, and a choice here (ESTIMATES, docs/dev/rob.md): how fast each motor
## goes, and what the robot does with a command that arrives while it is moving.
## They are queued and run in order, up to QUEUE_MAX.
class_name RobDrive
extends RefCounted

const TURN_STOPS_DEG := [-124.7, -53.9, 0.0, 53.9, 124.7]
const CENTER := 2
const LIFT_STOPS := 6
const LIFT_STEP := 0.014
const ARM_OPEN_DEG := 13.5
## ESTIMATES: degrees a second the body turns, meters a second the shoulders ride,
## degrees a second the arms swing.
const TURN_SPEED := 45.0
const LIFT_SPEED := 0.02
const ARM_SPEED := 18.0
const QUEUE_MAX := 8

## Where the motors are headed.
var turn_index := CENTER
var lift_index := 0
var arms_open := true
var led_on := false
## Where they are now.
var turn_deg := 0.0
var lift_drop := 0.0
var arm_deg := ARM_OPEN_DEG
## Where the closing arms stop: 0 bare, a hand attachment's stop with one fitted.
var arm_stop_deg := 0.0

## Steps still to run: [{op, v}].
var _queue: Array = []
var _powered := false


func is_powered() -> bool:
	return _powered


## Switched on: the firmware finds its notches (the reset routine).
func power_on() -> void:
	if _powered:
		return
	_powered = true
	_queue.clear()
	_queue_reset()
	print("[ROB] power on: seeking home")


## Powered where it stands, with no trip home: a room loaded with the robot on.
func power_on_in_place() -> void:
	_powered = true
	_queue.clear()


## Switched off: the motors stop where they are and anything queued is forgotten.
func power_off() -> void:
	if not _powered:
		return
	_powered = false
	_queue.clear()
	led_on = false
	turn_index = nearest_turn_index(turn_deg)
	lift_index = clampi(roundi(lift_drop / LIFT_STEP), 0, LIFT_STOPS - 1)
	print("[ROB] power off at turn %d lift %d" % [turn_index, lift_index])


## A command off the screen (RobDecoder.*). Ignored unpowered; dropped past QUEUE_MAX.
func command(c: int) -> void:
	if not _powered:
		return
	if _queue.size() >= QUEUE_MAX:
		print("[ROB] command %s dropped: %d already queued" % [RobDecoder.command_name(c), _queue.size()])
		return
	match c:
		RobDecoder.UP1: _queue.append({"op": "lift", "v": -1})
		RobDecoder.UP2: _queue.append({"op": "lift", "v": -2})
		RobDecoder.DOWN1: _queue.append({"op": "lift", "v": 1})
		RobDecoder.DOWN2: _queue.append({"op": "lift", "v": 2})
		RobDecoder.LEFT: _queue.append({"op": "turn", "v": 1})
		RobDecoder.RIGHT: _queue.append({"op": "turn", "v": -1})
		RobDecoder.OPEN: _queue.append({"op": "arms", "v": 1})
		RobDecoder.CLOSE: _queue.append({"op": "arms", "v": 0})
		RobDecoder.LED_ON: _queue.append({"op": "led", "v": 1})
		RobDecoder.RESET: _queue_reset()
		_:
			return
	print("[ROB] command %s queued (%d waiting)" % [RobDecoder.command_name(c), _queue.size()])


func _queue_reset() -> void:
	_queue.append({"op": "led", "v": 0})
	_queue.append({"op": "arms", "v": 1})
	_queue.append({"op": "turn_to", "v": 0})
	_queue.append({"op": "lift_to", "v": 0})
	_queue.append({"op": "turn_to", "v": CENTER})


## Nothing moving and nothing waiting.
func is_idle() -> bool:
	return _queue.is_empty() and _at_target()


func queued() -> int:
	return _queue.size()


func turn_target_deg() -> float:
	return float(TURN_STOPS_DEG[turn_index])


func lift_target_drop() -> float:
	return lift_index * LIFT_STEP


func arm_target_deg() -> float:
	return ARM_OPEN_DEG if arms_open else arm_stop_deg


func _at_target() -> bool:
	return is_equal_approx(turn_deg, turn_target_deg()) \
		and is_equal_approx(lift_drop, lift_target_drop()) \
		and is_equal_approx(arm_deg, arm_target_deg())


## Run the motors for `delta` seconds; true when anything moved.
func step(delta: float) -> bool:
	if not _powered:
		return false
	if _at_target() and not _queue.is_empty():
		_start(_queue.pop_front())
	var before := Vector3(turn_deg, lift_drop, arm_deg)
	turn_deg = move_toward(turn_deg, turn_target_deg(), TURN_SPEED * delta)
	lift_drop = move_toward(lift_drop, lift_target_drop(), LIFT_SPEED * delta)
	arm_deg = move_toward(arm_deg, arm_target_deg(), ARM_SPEED * delta)
	return Vector3(turn_deg, lift_drop, arm_deg) != before


func _start(step_: Dictionary) -> void:
	var v := int(step_["v"])
	match str(step_["op"]):
		"lift":
			lift_index = clampi(lift_index + v, 0, LIFT_STOPS - 1)
		"lift_to":
			lift_index = clampi(v, 0, LIFT_STOPS - 1)
		"turn":
			turn_index = clampi(turn_index + v, 0, TURN_STOPS_DEG.size() - 1)
		"turn_to":
			turn_index = clampi(v, 0, TURN_STOPS_DEG.size() - 1)
		"arms":
			arms_open = v != 0
		"led":
			led_on = v != 0


## Put the motors at a saved place at once (a load): no travel, nothing queued.
func set_pose(p_turn: int, p_lift: int, p_open: bool, p_led: bool) -> void:
	turn_index = clampi(p_turn, 0, TURN_STOPS_DEG.size() - 1)
	lift_index = clampi(p_lift, 0, LIFT_STOPS - 1)
	arms_open = p_open
	led_on = p_led
	turn_deg = turn_target_deg()
	lift_drop = lift_target_drop()
	arm_deg = arm_target_deg()
	_queue.clear()


static func nearest_turn_index(deg: float) -> int:
	var best := CENTER
	for i in TURN_STOPS_DEG.size():
		if absf(float(TURN_STOPS_DEG[i]) - deg) < absf(float(TURN_STOPS_DEG[best]) - deg):
			best = i
	return best
