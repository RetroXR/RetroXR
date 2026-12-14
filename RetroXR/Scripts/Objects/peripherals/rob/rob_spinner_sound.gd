## The gyro spinner's motor heard (its own battery motor, not R.O.B.'s): a 10 s
## spin-up, a loop at speed, a 13 s run-down. RobGyroSpinner hands over
## is_spinning() each tick.
##
## The spinner's SPEED is kept here, as the pitch of the comb the files carry
## (Tools/gen/gen_rob_motor_sounds.py: the spin-up glides 52 -> 73 Hz, the loop is
## 77 Hz, the run-down glides 82 -> 46 Hz, all linear). Switched off part way up,
## the run-down is entered where it is at that speed; switched on again part way
## down, the spin-up is entered where it is at that speed -- never back at a
## standstill or at full speed. On PHYSICS time, so a suite reads it with no
## audio device.
class_name RobSpinnerSound
extends Node

const VOLUME := 0.5
const UNIT_SIZE := 0.5
const MAX_DISTANCE := 3.0

const UP := "res://Audio/rob/rob_spinner_spinup_01.wav"
const LOOP := "res://Audio/rob/rob_spinner_loop_01.wav"
const DOWN := "res://Audio/rob/rob_spinner_rundown_01.wav"
## The generator's glides.
const UP_SECONDS := 10.0
const UP_FROM_HZ := 52.0
const UP_TO_HZ := 73.0
const RUN_HZ := 77.0
const DOWN_SECONDS := 13.0
const DOWN_FROM_HZ := 82.0
const DOWN_TO_HZ := 46.0
## The spin-up's own fade-in is its first 0.12 s: entering it later than that keeps
## a speed that is not nothing from dipping to silence.
const UP_MIN_ENTRY := 0.15

enum { OFF, SPINNING_UP, RUNNING, RUNNING_DOWN }
const PHASE_NAMES := ["off", "spinning up", "running", "running down"]

static var _warm: Array = []

var _voice: PcmLoopVoice = null
var _phase := OFF
## Seconds into the clip the phase plays (the spin-up or the run-down).
var _t := 0.0


func setup(at: Node3D) -> void:
	_voice = PcmLoopVoice.new()
	_voice.name = "SpinnerVoice"
	_voice.volume = VOLUME
	_voice.unit_size = UNIT_SIZE
	_voice.max_distance = MAX_DISTANCE
	(at if at != null else get_parent()).add_child(_voice)
	if _warm.is_empty():
		_warm = PcmClip.load_bank(PackedStringArray([UP, LOOP, DOWN]))


func phase() -> int:
	return _phase


func voice() -> PcmLoopVoice:
	return _voice


## The comb's spacing now: the spinner's speed.
func hz() -> float:
	match _phase:
		SPINNING_UP:
			return lerpf(UP_FROM_HZ, UP_TO_HZ, _t / UP_SECONDS)
		RUNNING:
			return RUN_HZ
		RUNNING_DOWN:
			# The generator's first 0.2 s leave the loop's pitch for the glide's.
			return lerpf(DOWN_FROM_HZ, DOWN_TO_HZ, _t / DOWN_SECONDS) - (DOWN_FROM_HZ - RUN_HZ) * clampf(1.0 - _t / 0.2, 0.0, 1.0)
	return 0.0


func tick(delta: float, on: bool) -> void:
	match _phase:
		OFF:
			if on:
				_spin_up(0.0)
		SPINNING_UP:
			if not on:
				_run_down(hz())
			else:
				_t += delta
				if _t >= UP_SECONDS:
					_phase = RUNNING  # the voice has handed over to the loop itself
		RUNNING:
			if not on:
				_run_down(RUN_HZ, true)
		RUNNING_DOWN:
			if on:
				_spin_up(clampf((hz() - UP_FROM_HZ) / (UP_TO_HZ - UP_FROM_HZ) * UP_SECONDS, UP_MIN_ENTRY, UP_SECONDS))
			else:
				_t += delta
				if _t >= DOWN_SECONDS:
					_phase = OFF
					print("[ROB] spinner %s: run down" % get_parent().name)


func silence() -> void:
	if _voice != null:
		_voice.stop_now()
	_phase = OFF


func _spin_up(from: float) -> void:
	print("[ROB] spinner %s: spinning up from %.0f Hz (%.1f s in)" % [get_parent().name, hz(), from])
	_phase = SPINNING_UP
	_t = from
	if not _ready_clips():
		return
	var rate := AudioServer.get_mix_rate()
	_voice.play(PcmClip.load_frames(UP), int(from * rate), 1.0, false, "spinup", PcmClip.load_frames(LOOP), true, "loop")


## Into the run-down at the place it turns at `speed_hz`. Off the loop it starts at
## its beginning, which the generator made to leave the loop's pitch (77 Hz rising to
## 82 in 0.2 s before the glide down).
func _run_down(speed_hz: float, off_loop := false) -> void:
	var at := 0.0 if off_loop else clampf((DOWN_FROM_HZ - speed_hz) / (DOWN_FROM_HZ - DOWN_TO_HZ) * DOWN_SECONDS, 0.0, DOWN_SECONDS)
	print("[ROB] spinner %s: running down from %.0f Hz (%.1f s in)" % [get_parent().name, speed_hz, at])
	_phase = RUNNING_DOWN
	_t = at
	if not _ready_clips():
		return
	_voice.play(PcmClip.load_frames(DOWN), int(at * AudioServer.get_mix_rate()), 1.0, false, "rundown")


func _ready_clips() -> bool:
	return _warm.size() >= 3
