## WiiWheel — the Wii Wheel (RVL-024) as a primitive: a steering wheel a Wii Remote lies
## across, buttons to the driver and nose to the left.
##
## A remote in it is always a sideways one, however many hands are on the rim (there is no
## other way to hold a wheel), so a driver may let go with one hand. Steering is the
## remote's accelerometer, turned with the wheel. A Nunchuk on the remote still wins, as
## it does over a two-handed grip.
##
## Frame: RetroXR-models nintendo/wii/wheel. +X the driver's right, +Y up, +Z to the
## driver; 180.4 mm across, 45.3 deep. See WiiRemoteShell for what a mod's shell does.
class_name WiiWheel
extends WiiRemoteShell

## The rim: its tube's middle circle and half sections, and its middle's depth.
const RIM_RADIUS := 0.0793
const RIM_HALF := Vector2(0.0109, 0.01425)
const RIM_Z := 0.01625
## Where the remote's compartment cuts the rim, seen from the driver (degrees up from +X).
## The real rim runs on over it. This one is open at the right end, for what may stand in
## the remote's socket: a Nunchuk's plug, or the MotionPlus of a room saved before the wheel
## refused one, which reaches out to the rim's own edge.
const RIM_TOP := Vector2(26.0, 154.0)
const RIM_FOOT := Vector2(184.5, 355.5)
## The hands at nine and three, level hands leaning the wheel's top away by this much.
const HAND_X := 0.079
const HAND_LEAN_DEG := 30.0

const BLUE := Color(0.2, 0.68, 0.87)
const BUTTON_PULL_DEG := 5.0


func _remote_seat() -> Transform3D:
	# Nose to -X, buttons to +Z: the remote's X, Y, Z go to Y, Z, X.
	return Transform3D(Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT), Vector3(-0.02782, 0.0148, 0.0))


func _lies_sideways() -> bool:
	return true


func grip_anchor(is_left: bool) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(HAND_LEAN_DEG)),
		Vector3(-HAND_X if is_left else HAND_X, 0.0148, RIM_Z))


## Two hands turn it by where they are, as a wheel is turned: the rim's far side goes to
## the second hand. Their own wrists only share how far it leans.
func _weigh_hands(first: Grab, second: Grab) -> void:
	_drive(first, 1.0, 1.0)
	_drive(second, 0.0, 1.0, 1.0)


func _animate() -> void:
	_turn_part(get_node(^"ButtonBPivot") as Node3D, Vector3.DOWN, BUTTON_PULL_DEG, "b")


func _build() -> void:
	var white := _plastic(SHELL_COLOR)
	_part("RimTop", _arc(RIM_TOP), Transform3D(Basis.IDENTITY, Vector3(0, 0, RIM_Z)), white)
	_part("RimFoot", _arc(RIM_FOOT), Transform3D(Basis.IDENTITY, Vector3(0, 0, RIM_Z)), white)
	for arc: Vector2 in [RIM_TOP, RIM_FOOT]:
		var steps := 6
		for i in steps:
			var a := deg_to_rad(lerpf(arc.x, arc.y, (i + 0.5) / steps))
			var along := RIM_RADIUS * deg_to_rad(arc.y - arc.x) / steps
			_solid(Vector3(RIM_HALF.x * 1.8, along, RIM_HALF.y * 1.9), Transform3D(
				Basis(Vector3.BACK, a), Vector3(cos(a) * RIM_RADIUS, sin(a) * RIM_RADIUS, RIM_Z)))

	# The compartment. Its walls stand 3.5 mm off the remote, its floor 1 mm under it.
	_box("WallTop", Vector3(-84, 33.3, -5.6), Vector3(84, 37.6, 26), white)
	_box("WallFoot", Vector3(-84, -8, -5.6), Vector3(84, -3.7, 26), white)
	_box("EndLeft", Vector3(-90, -7, -5), Vector3(-75.5, 36.6, 25), white)
	# Three floors with two holes between them: for the remote's own B, and the round hole
	# the remote is pushed out by, here square, under its SYNC.
	_box("FloorLeft", Vector3(-76, -6, -5.2), Vector3(-63, 35.6, -0.4), white)
	_box("FloorMiddle", Vector3(-27, -6, -5.2), Vector3(37, 35.6, -0.4), white)
	_box("FloorRight", Vector3(66, -6, -5.2), Vector3(86, 35.6, -0.4), white)

	# Where a wrist strap comes out: the hole under SYNC (WiiWristStrap).
	var way_out := Marker3D.new()
	way_out.name = "StrapExit"
	way_out.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0.04786, 0.01475, -0.0075))
	add_child(way_out)

	# The lower spoke, and the badge behind it, its mark left off.
	_box("Spoke", Vector3(-25, -73, 4), Vector3(25, -7.5, 24), white)
	for x: float in [-1.0, 1.0]:
		_box("Screw", Vector3(x * 60 - 2.5, -52.5, 1.2), Vector3(x * 60 + 2.5, -47.5, 6), _plastic(TRIM_COLOR))
	_disc("BadgeHub", 25.4, -11.5, 4.4, white)
	_disc("BadgeRing", 25.0, -12.3, -11.0, _plastic(BLUE))
	_disc("Badge", 20.1, -12.9, -11.6, white)

	# B, on the back at the left hand's fingers.
	var pivot := Node3D.new()
	pivot.name = "ButtonBPivot"
	pivot.position = Vector3(-0.0723, 0.0198, -0.0048)
	add_child(pivot)
	var key := BoxMesh.new()
	key.size = Vector3(0.033, 0.0155, 0.0065)
	_part("ButtonB", key, Transform3D(Basis.IDENTITY, Vector3(0.0265, 0.0, -0.002)), _plastic(TRIM_COLOR), pivot)


func _disc(part_name: String, radius: float, back: float, front: float, mat: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius * 0.001
	mesh.bottom_radius = radius * 0.001
	mesh.height = (front - back) * 0.001
	mesh.radial_segments = 40
	mesh.rings = 1
	_part(part_name, mesh, Transform3D(Basis(Vector3.RIGHT, PI * 0.5),
		Vector3(0, 0, (front + back) * 0.0005)), mat)


## The rim between two angles: an oval tube along the circle, its ends closed.
static func _arc(span: Vector2) -> ArrayMesh:
	const ROUND := 14
	const STEP_DEG := 6.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := int(ceilf((span.y - span.x) / STEP_DEG))
	for i in steps + 1:
		var a := deg_to_rad(lerpf(span.x, span.y, float(i) / steps))
		var out := Vector3(cos(a), sin(a), 0.0)
		for k in ROUND + 1:
			var t := TAU * k / ROUND
			st.set_normal((out * (cos(t) / RIM_HALF.x) + Vector3.BACK * (sin(t) / RIM_HALF.y)).normalized())
			st.add_vertex(out * (RIM_RADIUS + cos(t) * RIM_HALF.x) + Vector3.BACK * (sin(t) * RIM_HALF.y))
	var row := ROUND + 1
	for i in steps:
		for k in ROUND:
			var at := i * row + k
			for index: int in [at, at + 1, at + row, at + 1, at + row + 1, at + row]:
				st.add_index(index)
	for last: bool in [false, true]:
		var a := deg_to_rad(span.y if last else span.x)
		var out := Vector3(cos(a), sin(a), 0.0)
		var face := Vector3(-out.y, out.x, 0.0) * (1.0 if last else -1.0)
		var base := (steps + 1) * row + (row + 1 if last else 0)
		st.set_normal(face)
		st.add_vertex(out * RIM_RADIUS)
		for k in row:
			var t := TAU * k / ROUND
			st.set_normal(face)
			st.add_vertex(out * (RIM_RADIUS + cos(t) * RIM_HALF.x) + Vector3.BACK * (sin(t) * RIM_HALF.y))
		for k in ROUND:
			for index: int in ([base, base + k + 1, base + k + 2] if last else [base, base + k + 2, base + k + 1]):
				st.add_index(index)
	return st.commit()
