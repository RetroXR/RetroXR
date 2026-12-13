## A gyro (Gyro Set part 216): a heavy disc on a steel axle pointed at both ends.
## The spinner spins it up; it runs down on its own. A gyro must be SPINNING to stand
## on the tray's cap (the manual has R.O.B. set "a spinning gyro" on it, and the
## cap's dish is too small to stand a still one): one that slows below STAND_RPM
## there topples off, and the cap comes back up. In a holder's cup or a hand it just
## runs down.
##
## Loose, it is a top: on its lower point while it spins fast enough to stand,
## precessing in a wobble that widens as it slows (`_stand`); below STAND_RPM it
## tips over onto its disc's rim and point (about 11 degrees over: a low wide disc
## over a short point does not lie flat), where it rubs to a stop. Standing is KINEMATIC
## (frozen on its tip at the surface under it): Jolt let any small point compounded
## with the disc sink 8 mm into the table onto the disc (the project's 2 cm
## penetration slop), so physics could not stand it; it falls under physics.
##
## ESTIMATES (docs/dev/rob.md): the spinner's 2000 rpm is the model's assumption;
## how fast it spins up, how long it runs and the speed it can stand on a cap at are
## not known and chosen so a gyro stands on the cap about a minute; the wobble too.
class_name RobGyro
extends RobPiece

const SAVE_TYPE := "rob_gyro"
const MAX_RPM := 2000.0
const SPIN_UP := 800.0
const RUN_DOWN := 22.0
const STAND_RPM := 600.0
## What the eye can follow: shown at most this many turns a second.
const SHOWN_RPS := 3.0

## How low the gyro hands' middle comes on a gyro standing on a seat, over its point:
## the hands' undersides (9.8 mm under their middle) on the disc's top (21.4 mm),
## their claws 4.2 mm down the tube from where they hold it (GripAnchor, 36 mm).
## NesRob stops its lift there.
const CLAW_FLOOR := 0.0318
## Its top over its point (the pin's tip), and where the claws hold it (GripAnchor).
const TOP := 0.047
const GRIP := 0.036
## The gyro hands' underside under their middle, and a cup's rim over its seat (the
## spinner's 5.7 mm, the holder's 4.6): how low the hands come over an empty seat.
const HAND_UNDER := 0.0098
const SEAT_RIM := 0.006
## Its point is on a surface when the surface is no further under it than this.
const STAND_GAP := 0.008
## Parked in a holder's rubber cup it is BRAKED: the cup grips its lower spindle, and
## from full speed it is still in about a second and a half. ESTIMATE (the cups are
## rubber, and the manual parks the gyros there to stop them; no time is given).
const CUP_BRAKE := 1400.0
## Lying on its side it rubs to a stop this fast.
const RUB_DOWN := 400.0
## How fast it starts to fall over (rad/s), as its last wobble carries it.
const FALL_SPIN := 4.0
## The precession wobble: degrees off upright at full speed and at STAND_RPM, and
## turns a second.
const WOBBLE_DEG := Vector2(1.5, 12.0)
const PRECESS_HZ := 1.2

var rpm := 0.0
var _shown_angle := 0.0
var _precess := 0.0
## Where its point stands while it is a standing top, else INF.
var _stand_at := Vector3.INF


func is_standing() -> bool:
	return _stand_at != Vector3.INF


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
	# What it rests on: the disc, and the axle down to its point (a top, not a drum:
	# still, it lies on its rim and point; its weight is the disc's, 14 mm up).
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null:
		var shape := CylinderShape3D.new()
		shape.radius = 0.040
		shape.height = 0.013
		col.shape = shape
		col.position = Vector3(0, 0.0145, 0)
	var axle := CollisionShape3D.new()
	axle.name = "AxleShape"
	# Up to the tube's top, not the 4 mm steel pin over it: on the spinner (lift
	# stop 1) the pin reaches 4 mm into the claws' height at the top stop, and the
	# open hands turning away there knocked the gyro off. The real claws must clear
	# it (the robot leaves a gyro spinning and goes for the other); the spinner's
	# height is the model's estimate.
	var ashape := BoxShape3D.new()
	ashape.size = Vector3(0.006, 0.036, 0.006)
	axle.shape = ashape
	add_child(axle)
	axle.position = Vector3(0, 0.025, 0)
	# The steel point it spins on: round, 3 mm, under the disc's middle 14 mm up, so
	# it cannot balance standing still (the axle's flat 6 mm end could). Smaller,
	# Jolt let it sink through the table onto the disc.
	var tip := CollisionShape3D.new()
	tip.name = "PointShape"
	var tshape := SphereShape3D.new()
	tshape.radius = 0.003
	tip.shape = tshape
	add_child(tip)
	tip.position = Vector3(0, 0.003, 0)


func _physics_process(delta: float) -> void:
	super(delta)
	var spinner := host() as RobGyroSpinner if mode == SEATED else null
	if spinner != null and spinner.is_spinning():
		var was := rpm
		rpm = minf(MAX_RPM, rpm + SPIN_UP * delta)
		if was < STAND_RPM and rpm >= STAND_RPM:
			print("[ROB] %s spun up on %s" % [name, spinner.name])
	elif rpm > 0.0:
		# Loose and not standing is on its rim: rubbing.
		var lying := mode == FREE and not is_standing() and not player_holds(self)
		var braked := mode == SEATED and host() is RobGyroHolder
		var was := rpm
		rpm = maxf(0.0, rpm - (CUP_BRAKE if braked else (RUB_DOWN if lying else RUN_DOWN)) * delta)
		if braked and was > 0.0 and rpm == 0.0:
			print("[ROB] %s braked to a stop in %s's cup" % [name, host().name])
	if mode == SEATED and host() is RobGyroTray and rpm < STAND_RPM:
		_topple()
	_stand(delta)
	var shown := minf(rpm / 60.0, SHOWN_RPS)
	if shown > 0.0:
		_shown_angle = fmod(_shown_angle + shown * TAU * delta, TAU)
		var pivot := rig("SpinPivot")
		if pivot != null:
			pivot.rotation = Vector3(0, _shown_angle, 0)


## Loose and spinning: standing on its point, precessing. It begins once it has
## come to rest near upright (let go, set down, dropped by the robot); it ends when
## it is too slow, taken, or seated, and then it falls the way it leaned.
func _stand(delta: float) -> void:
	var want := mode == FREE and not player_holds(self) and rpm >= STAND_RPM
	if not is_standing():
		if not want or global_basis.y.normalized().dot(Vector3.UP) < cos(deg_to_rad(40.0)):
			return
		if not freeze and linear_velocity.length() > 0.05:
			return
		var world := get_world_3d()
		if world == null:
			return
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.05,
			global_position + Vector3.DOWN * 0.1, (1 << 0) | (1 << 2))
		q.exclude = [get_rid()]
		var hit := world.direct_space_state.intersect_ray(q)
		# Only on what its point is resting on: let go in the air (the robot's hands
		# opened over the spinner from the top stop) it is still, upright and spinning
		# too, and used to be stood at once on whatever was under it, 4 cm down.
		if hit.is_empty() or (hit["position"] as Vector3).y < global_position.y - STAND_GAP:
			return
		_stand_at = hit["position"]
		freeze = true
		print("[ROB] %s stands on its point, spinning (%.0f rpm)" % [name, rpm])
	if not want:
		_stand_at = Vector3.INF
		if mode == FREE and not player_holds(self):
			print("[ROB] %s falls over (%.0f rpm)" % [name, rpm])
			var lean := Vector3(cos(_precess), 0.0, sin(_precess))
			freeze = false
			sleeping = false
			angular_velocity = Vector3.UP.cross(lean).normalized() * FALL_SPIN
		return
	var f := clampf((rpm - STAND_RPM) / (MAX_RPM - STAND_RPM), 0.0, 1.0)
	_precess = fmod(_precess + delta * TAU * PRECESS_HZ, TAU)
	var lean_dir := Vector3(cos(_precess), 0.0, sin(_precess))
	var wobble := deg_to_rad(lerpf(WOBBLE_DEG.y, WOBBLE_DEG.x, f))
	global_transform = Transform3D(Basis(Vector3.UP.cross(lean_dir).normalized(), wobble), _stand_at)


## Off the cap and onto its side: it is too slow to stand.
func _topple() -> void:
	print("[ROB] %s is too slow to stand (%.0f rpm): it falls off %s" % [name, rpm, host().name])
	var away := (global_position - host().global_position)
	away.y = 0.0
	_set_free(true)
	apply_central_impulse(away.normalized() * 0.02 + Vector3.UP * 0.005 if away.length() > 0.001 else Vector3(0.02, 0.005, 0))
	apply_torque_impulse(Vector3(0.0004, 0, 0.0003))
