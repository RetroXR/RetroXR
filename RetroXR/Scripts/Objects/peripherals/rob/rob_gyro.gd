## A gyro (Gyro Set part 216): a heavy disc on a steel axle pointed at both ends.
## The spinner spins it up; it runs down on its own. A gyro must be SPINNING to stand
## on the tray's cap (the manual has R.O.B. set "a spinning gyro" on it, and the
## cap's dish is too small to stand a still one): one that slows below STAND_RPM
## there topples off, and the cap comes back up. In a holder's cup or a hand it just
## runs down.
##
## ESTIMATES (docs/dev/rob.md): the spinner's 2000 rpm is the model's assumption;
## how fast it spins up, how long it runs and the speed it can stand on a cap at are
## not known and chosen so a gyro stands on the cap about a minute.
class_name RobGyro
extends RobPiece

const SAVE_TYPE := "rob_gyro"
const MAX_RPM := 2000.0
const SPIN_UP := 800.0
const RUN_DOWN := 22.0
const STAND_RPM := 600.0
## What the eye can follow: shown at most this many turns a second.
const SHOWN_RPS := 3.0

var rpm := 0.0
var _shown_angle := 0.0


func part() -> String:
	return "gyro"


func save_type() -> String:
	return SAVE_TYPE


func grip_kind() -> String:
	return "gyro"


func is_spinning() -> bool:
	return rpm >= STAND_RPM


func _build_primitive() -> void:
	var holder := rig("Gyro")
	var disc := RobPrim.mat(Color8(172, 171, 168) if variant != "hvc" else Color8(236, 227, 190), 0.4)
	var steel := RobPrim.mat(Color8(170, 170, 172), 0.35)
	steel.metallic = 0.9
	# The lower point, the disc, the tube up to the hub, the upper point.
	RobPrim.cyl(holder, "LowerPoint", 0.003, 0.0004, 0.008, Transform3D(Basis.IDENTITY, Vector3(0, 0.004, 0)), steel, 12)
	RobPrim.cyl(holder, "Disc", 0.040, 0.036, 0.013, Transform3D(Basis.IDENTITY, Vector3(0, 0.0145, 0)), disc, 40)
	RobPrim.cyl(holder, "Sticker", 0.022, 0.022, 0.0004, Transform3D(Basis.IDENTITY, Vector3(0, 0.0212, 0)),
		RobPrim.mat(Color8(240, 238, 230), 0.5), 32)
	RobPrim.cyl(holder, "Tube", 0.0065, 0.0065, 0.022, Transform3D(Basis.IDENTITY, Vector3(0, 0.032, 0)), disc, 16)
	RobPrim.cyl(holder, "UpperPoint", 0.0004, 0.003, 0.004, Transform3D(Basis.IDENTITY, Vector3(0, 0.045, 0)), steel, 12)
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null:
		var shape := CylinderShape3D.new()
		shape.radius = 0.040
		shape.height = 0.047
		col.shape = shape
		col.position = Vector3(0, 0.0235, 0)


func _physics_process(delta: float) -> void:
	super(delta)
	var spinner := host() as RobGyroSpinner if mode == SEATED else null
	if spinner != null and spinner.is_spinning():
		var was := rpm
		rpm = minf(MAX_RPM, rpm + SPIN_UP * delta)
		if was < STAND_RPM and rpm >= STAND_RPM:
			print("[ROB] %s spun up on %s" % [name, spinner.name])
	elif rpm > 0.0:
		rpm = maxf(0.0, rpm - RUN_DOWN * delta)
	if mode == SEATED and host() is RobGyroTray and rpm < STAND_RPM:
		_topple()
	var shown := minf(rpm / 60.0, SHOWN_RPS)
	if shown > 0.0:
		_shown_angle = fmod(_shown_angle + shown * TAU * delta, TAU)
		var pivot := rig("SpinPivot")
		if pivot != null:
			pivot.rotation = Vector3(0, _shown_angle, 0)


## Off the cap and onto its side: it is too slow to stand.
func _topple() -> void:
	print("[ROB] %s is too slow to stand (%.0f rpm): it falls off %s" % [name, rpm, host().name])
	var away := (global_position - host().global_position)
	away.y = 0.0
	_set_free(true)
	apply_central_impulse(away.normalized() * 0.02 + Vector3.UP * 0.005 if away.length() > 0.001 else Vector3(0.02, 0.005, 0))
	apply_torque_impulse(Vector3(0.0004, 0, 0.0003))
