## R.O.B.'s three motors heard: the body turning, the shoulders riding the spine,
## the arms opening and closing. Each runs while its motor MOVES (NesRob hands over
## RobDrive's place before and after each tick), never on a command: a command
## the drive clamps (DOWN at the bottom), an LED step and a load's set_pose move
## nothing and sound nothing.
##
## One engagement plays the motor's spin-up, its loop for as long as it turns and
## its coast-down; one take (01-03, never the one before) for all three. Steps
## queued back to back are one engagement: the drive starts the next step in the
## tick the last one ends, and an LED step between them is bridged by GRACE. The
## lift plays the LOADED bank while the hands carry a gyro or block that is not
## resting on a seat (a heavier, duller motor: the reference's arm going up with a
## gyro), swapping banks mid-move with a crossfade.
##
## The sounds are Tools/gen/gen_rob_motor_sounds.py's (RetroXR/Audio/rob/). The
## level curves below are that generator's start and stop contours: a motor
## stopped during its spin-up coasts down from where its spin-up had got to, and
## one started again during its coast-down picks the spin-up up at the level it
## had fallen to. Change them with the generator.
##
## Phases are kept on PHYSICS time, so a suite reads them with no audio device;
## the voices play what they are told.
class_name RobMotorSounds
extends Node

## Levels and reach, one place: a small battery robot's whine, close range.
const VOLUME := 0.5
const UNIT_SIZE := 0.5
const MAX_DISTANCE := 3.0

const DIR := "res://Audio/rob/"
const MOTORS := ["turn", "lift", "arm"]
const TAKES := 3
## A motor still is let coast only after this long (an LED step between two moves
## of one motor is one idle tick).
const GRACE := 0.05
const START_SECONDS := 0.25
const STOP_SECONDS := 0.35

## gen_rob_motor_sounds.py: the spin-up's level (dB under the loop) every 50 ms,
## and the coast-down's.
const START_DB_TURN := [-15.0, -9.0, -5.0, -1.6, 0.0, 0.0]
const START_DB := [-23.0, -16.0, -7.0, -4.6, -2.0, 0.0]
const STOP_DB := [0.0, 0.0, -1.0, -4.0, -11.0, -16.0, -18.0, -21.0]

enum { IDLE, STARTING, RUNNING, STOPPING }
const PHASE_NAMES := ["idle", "starting", "running", "stopping"]

## Every take of every bank, decoded once on the pool (PcmClip caches them for
## every robot); nothing plays until all have landed.
static var _warm: Array = []
static var _warm_started := false
static var _warm_logged := false

## Per motor: voice, phase, bank ("turn", "lift", "lift_loaded", "arm"), take,
## seconds in the phase, seconds still.
var _m: Dictionary = {}
## Each engagement, for suites and the log: {motor, bank, take}.
var engagements: Array = []


## `at` per motor: the node each voice hangs under (it follows the robot).
func setup(at: Dictionary) -> void:
	for motor: String in MOTORS:
		var v := PcmLoopVoice.new()
		v.name = "%sMotorVoice" % motor.capitalize()
		v.volume = VOLUME
		v.unit_size = UNIT_SIZE
		v.max_distance = MAX_DISTANCE
		var parent := at.get(motor) as Node3D
		(parent if parent != null else get_parent()).add_child(v)
		_m[motor] = {"voice": v, "phase": IDLE, "bank": "", "take": 0, "last_take": 0, "t": 0.0, "still": 0.0}
	_warm_up()


static func _warm_up() -> void:
	if _warm_started:
		return
	_warm_started = true
	_warm = PcmClip.load_bank(all_paths())


static func all_paths() -> PackedStringArray:
	var out := PackedStringArray()
	for bank: String in ["turn", "lift", "lift_loaded", "arm"]:
		for part: String in ["start", "loop", "stop"]:
			for take in TAKES:
				out.append(path(bank, part, take + 1))
	return out


static func path(bank: String, part: String, take: int) -> String:
	return "%srob_%s_%s_%02d.wav" % [DIR, bank, part, take]


static func banks_ready() -> bool:
	var ok := _warm.size() >= all_paths().size()
	if not ok and _warm_started and not _warm_logged and Engine.get_physics_frames() > 600:
		_warm_logged = true
		push_warning("[ROB] motor sounds: %d of %d takes decoded; the motors stay silent" % [_warm.size(), all_paths().size()])
	return ok


static func clip(bank: String, part: String, take: int) -> PackedVector2Array:
	return PcmClip.load_frames(path(bank, part, take))


func phase(motor: String) -> int:
	return int(_m[motor]["phase"])


func bank(motor: String) -> String:
	return String(_m[motor]["bank"])


func voice(motor: String) -> PcmLoopVoice:
	return _m[motor]["voice"]


## Once per physics tick. `moved` per motor: did it travel this tick.
func tick(delta: float, moved: Dictionary, loaded: bool) -> void:
	for motor: String in MOTORS:
		var s: Dictionary = _m[motor]
		var want := "lift_loaded" if motor == "lift" and loaded else motor
		s["t"] = float(s["t"]) + delta
		match int(s["phase"]):
			STARTING:
				if float(s["t"]) >= START_SECONDS:
					s["phase"] = RUNNING
			STOPPING:
				if float(s["t"]) >= STOP_SECONDS:
					s["phase"] = IDLE
		if bool(moved.get(motor, false)):
			s["still"] = 0.0
			if int(s["phase"]) == IDLE or int(s["phase"]) == STOPPING:
				_engage(motor, want)
			elif String(s["bank"]) != want:
				_swap(motor, want)
		elif int(s["phase"]) == STARTING or int(s["phase"]) == RUNNING:
			s["still"] = float(s["still"]) + delta
			if float(s["still"]) >= GRACE:
				_disengage(motor)


## Silence every motor now (switched off by a teardown, freed).
func silence() -> void:
	for motor: String in _m:
		(_m[motor]["voice"] as PcmLoopVoice).stop_now()
		_m[motor]["phase"] = IDLE


func _engage(motor: String, bank_: String) -> void:
	var s: Dictionary = _m[motor]
	var take := _pick_take(int(s["last_take"]))
	var was := int(s["phase"])
	var was_t := float(s["t"])
	s["take"] = take
	s["last_take"] = take
	s["bank"] = bank_
	s["t"] = 0.0
	s["phase"] = STARTING
	engagements.append({"motor": motor, "bank": bank_, "take": take})
	if engagements.size() > 64:
		engagements.pop_front()
	if not banks_ready():
		return
	var v: PcmLoopVoice = s["voice"]
	var start := clip(bank_, "start", take)
	var loop := clip(bank_, "loop", take)
	if was == STOPPING:
		# Back on during the coast-down: the spin-up from the level it had fallen to.
		var level := level_at(STOP_DB, was_t)
		if level >= -2.0:
			s["phase"] = RUNNING
			v.play(loop, 0, 1.0, true, "loop")
			return
		var into := time_at_level(_start_db(bank_), level)
		s["t"] = into
		v.play(start, int(into * AudioServer.get_mix_rate()), 1.0, false, "start", loop, true, "loop")
		return
	v.play(start, 0, 1.0, false, "start", loop, true, "loop")


func _disengage(motor: String) -> void:
	var s: Dictionary = _m[motor]
	var gain := 1.0
	if int(s["phase"]) == STARTING:
		# Stopped before it was up to speed: it coasts down from where it had got to.
		gain = db_to_linear(level_at(_start_db(String(s["bank"])), float(s["t"])))
	s["phase"] = STOPPING
	s["t"] = 0.0
	if not banks_ready():
		return
	(s["voice"] as PcmLoopVoice).play(clip(String(s["bank"]), "stop", int(s["take"])), 0, gain, false, "stop")


## The load changed mid-move: the other bank's loop, same take, same place in it.
func _swap(motor: String, bank_: String) -> void:
	var s: Dictionary = _m[motor]
	var from := String(s["bank"])
	s["bank"] = bank_
	print("[ROB] lift motor %s -> %s" % [from, bank_])
	if not banks_ready():
		return
	var v: PcmLoopVoice = s["voice"]
	var loop := clip(bank_, "loop", int(s["take"]))
	if v.tag() == "loop":
		var at := int(v.position_seconds() * AudioServer.get_mix_rate())
		v.play(loop, at % maxi(1, loop.size()), 1.0, true, "loop")
	else:
		v.set_then(loop, true, "loop")


func _pick_take(last: int) -> int:
	var take := randi_range(1, TAKES)
	if take == last:
		take = take % TAKES + 1
	return take


func _start_db(bank_: String) -> Array:
	return START_DB_TURN if bank_ == "turn" else START_DB


## dB of a 50 ms contour at `t` seconds (held at its last value past the end).
static func level_at(contour: Array, t: float) -> float:
	var x := clampf(t / 0.05, 0.0, contour.size() - 1.0)
	var i := mini(int(x), contour.size() - 2)
	return lerpf(float(contour[i]), float(contour[i + 1]), x - i)


## The first time a RISING contour reaches `level` dB.
static func time_at_level(contour: Array, level: float) -> float:
	for i in contour.size() - 1:
		var a := float(contour[i])
		var b := float(contour[i + 1])
		if level <= b:
			return 0.05 * (i + (0.0 if b == a else clampf((level - a) / (b - a), 0.0, 1.0)))
	return 0.05 * (contour.size() - 1)
