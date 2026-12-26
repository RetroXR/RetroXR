## WiiWristStrap — the Wii Remote's wrist strap (RVL-018) as a primitive, hung on a rope.
##
## This body is the loop at the strap's head, which goes on a remote's tail
## (WiiRemoteFittings' StrapSeat). Everything after it is ONE VerletRope with a free end, as
## a lamp's pull cord is (BeadPullCord): the rope is never drawn, and the strap is laid along
## its particles. So nothing hangs a weight on the rope, which could not carry one
## (docs/dev/rope.md): the lock and the slide ride where it goes, and it sleeps when still.
##
##   * Off a remote, or on one nobody holds: 240 mm of rope, which swings, and lies on what
##     it meets.
##   * On a remote in a hand whose wrist the strap reaches: the band is a ring round that
##     wrist, still, and the rope is only the slack between it and the tail.
##   * In a shell: it leaves by the shell's `StrapExit` marker (+Z the way out), if it has one.
##
## Frame: RetroXR-models nintendo/wii/wrist-strap: +Z from the loop's end along the strap,
## laid out straight. Drawn by two kinds of part:
##   * soft (`Cord`, `BandTop`, `BandFoot`), skinned to bones a rope's segment apart, the
##     band's two layers each to their own, so that they can part round a wrist: `bend()`.
##   * hard (`BlockJoint/Block`, `LockSlide/Slide`), which ride at their places on it.
##
## FOR A MOD (`api.dress(&"WiiWristStrap", ...)`, `api.offer_variants("wii_wrist_strap", ...)`):
## hide those five; `bend()` the model's Cord and Band; put its Block under `BlockJoint`, its
## Clip and LidHinge under `LockSlide`. The frames are the model's nodes of those names.
class_name WiiWristStrap
extends XRToolsPickable

const GROUP := "wii_wrist_strap"

## The first is the thing as it comes, and is saved as no variant.
const VARIANTS := [
	{"id": "white_clip", "label": "White", "color": Color8(196, 196, 194)},
	{"id": "gray_sync", "label": "Gray", "color": Color8(125, 127, 130)},
]
## Band, cord, plastic.
const COLORS := {
	"": [Color8(196, 196, 194), Color8(226, 223, 216), Color8(190, 191, 193)],
	"gray_sync": [Color8(138, 144, 147), Color8(160, 163, 162), Color8(150, 153, 152)],
}

## The rope's segment, and how many make the strap.
const STEP := 0.02
const COUNT := 12
## The segment while it is worn. The slide is pushed up to the wrist by whoever puts a strap
## on; here the slack is drawn in instead.
const WORN_STEP := 0.014
## The bone at which the band's two layers go their own ways: the slide's far end.
const PARTS_AT := 6
## Where the hard parts are along it: their frames' starts, and the ends they point to.
const BLOCK := Vector2(0.052, 0.0665)
const SLIDE := Vector2(0.1045, 0.121)
const BLOCK_X := 0.0009
## The modeled band's frame in the strap's.
const BAND_AT := Vector3(0.0, 0.0, 0.0665)
## Half the lay's thickness, which the slide sets.
const THICK := 0.004

## The ring round a wrist, half across and half high: 238 mm round, the band's own loop.
const RING := Vector2(0.0402, 0.0355)
## Its middle from the hand's wrist bone, toward the fingers.
const RING_FORWARD := 0.004
## A wrist further from the tail than this has no strap round it (a remote held on its side
## by the hand at its nose).
const WEAR_REACH := 0.1

## Where the rope starts, from the seat: at the tail's own face, so that it hangs down that and
## not through the remote. With a MotionPlus on, and in a jacket (by the slit in its back),
## under what is behind the tail.
const EXIT_TAIL := Vector3(0.0, 0.0, 0.0036)
const EXIT_DONGLE := Vector3(0.0, -0.0049, 0.002)
const EXIT_JACKET := Vector3(0.0, -0.0112, -0.001)
const EXIT_DOWN := Vector3(0.0, -0.95, 0.31)

const REST_MARGIN := 0.26

var model_variant: String = "":
	set(value):
		model_variant = value
		_paint()

var _rope: VerletRope = null
var _skeleton: Skeleton3D = null
var _skin: Skin = null
var _block: Node3D = null
var _slide: Node3D = null
var _pointer: Node3D = null
## The near end of the ring, where the slack ends.
var _ring_foot: Marker3D = null

var _remote: Wiimote = null
var _seat: XRToolsSnapZone = null
## How the rope is laid now: [start node, offset, axis, first bone, segments, worn].
var _lay: Array = []
## The wrist bone in the remote's frame while worn, and the ring's bones with it.
var _worn := false
var _wrist := Transform3D.IDENTITY
var _hands: Array[XRController3D] = []
## Ticks left to look at who holds the remote and what is on it: a few after any change, for
## the drivers to have put things where they go, and none otherwise.
var _look := 0
var _still := false

const LOOK_TICKS := 8


func _init() -> void:
	_skeleton = Skeleton3D.new()
	_skeleton.name = "Skeleton"
	add_child(_skeleton)
	_skin = Skin.new()
	for bone in COUNT + 1 + COUNT + 1 - PARTS_AT:
		var rest := Transform3D(Basis.IDENTITY, Vector3(0, 0, STEP * _place(bone)))
		_skeleton.add_bone("b%d" % bone)
		_skeleton.set_bone_rest(bone, rest)
		_skeleton.set_bone_pose(bone, rest)
		_skin.add_bind(bone, rest.affine_inverse())
	_build()
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(0.012, THICK * 2.0, 0.016)
	shape.shape = box
	shape.position.z = 0.008
	add_child(shape)
	# What is pointed at is the lock and the slide, wherever they hang.
	_pointer = StaticBody3D.new()
	_pointer.name = "PointerArea"
	(_pointer as StaticBody3D).collision_layer = 1048576
	(_pointer as StaticBody3D).collision_mask = 0
	add_child(_pointer)
	var target := CollisionShape3D.new()
	target.name = "CollisionShape3D"
	var target_box := BoxShape3D.new()
	target_box.size = Vector3(0.026, 0.024, 0.08)
	target.shape = target_box
	_pointer.add_child(target)
	_pointer.position.z = (BLOCK.x + SLIDE.y) * 0.5
	_ring_foot = Marker3D.new()
	_ring_foot.name = "RingFoot"
	add_child(_ring_foot)


func _ready() -> void:
	super._ready()
	add_to_group("spawned")
	add_to_group(GROUP)
	grabbed.connect(func(_what: Node3D, by: Node3D) -> void:
		if by != _seat:
			_leave_seat())
	dropped.connect(func(_what: Node3D) -> void: _leave_seat())
	# After the zone's driver has put this at the tail and the rope has had its tick.
	process_physics_priority = 200
	_rope = VerletRope.new()
	_rope.name = "Rope"
	_rope.visible = false
	_rope.segment_count = COUNT
	_rope.segment_length = STEP
	_rope.constraint_iterations = 8
	_rope.bend_stiffness = 0.35
	_rope.end_stiffness = 0.3
	_rope.end_stiff_segments = 1
	_rope.damping = 0.03
	_rope.tube_radius = 0.0005
	_rope.tube_sides = 3
	_rope.smoothing = 0
	_rope.collision_radius = THICK
	_rope.surface_collision_mask = 7
	_rope.start_node = self
	_rope.start_exit_axis = Vector3.BACK
	add_child(_rope)
	# Never drawn: its tube is not worth remaking.
	_rope.set_process(false)
	_lay = [self, Vector3.ZERO, Vector3.BACK, 0, COUNT, false]


## On `remote`'s tail (WiiRemoteFittings).
func seated_on(remote: Wiimote, seat: XRToolsSnapZone) -> void:
	_remote = remote
	_seat = seat
	look_again()


func _leave_seat() -> void:
	_remote = null
	_seat = null
	_worn = false
	_hands = []
	look_again()


## Something about the remote changed: who holds it, what it lies in, what is in its socket.
func look_again() -> void:
	_look = LOOK_TICKS
	_still = false


## Round a wrist now.
func is_worn() -> bool:
	return _worn


# ── The rope ──────────────────────────────────────────────────────────────────

func _physics_process(_delta: float) -> void:
	if _look > 0:
		_look -= 1
		if _remote != null and not is_instance_valid(_remote):
			_leave_seat()
		_look_for_wrist()
		_lay_rope()
	var asleep := _rope.is_sleeping()
	if asleep and _still:
		return
	_still = asleep
	_pose()


## Whose wrist it is on.
func _look_for_wrist() -> void:
	if _remote == null:
		return
	var hands := _remote.hands_on()
	if hands == _hands:
		return
	_hands = hands
	var was := _worn
	_worn = false
	var tail := (_remote.global_transform.affine_inverse() * _seat.global_transform).origin
	var best := WEAR_REACH
	for ctrl: XRController3D in hands:
		var at: Variant = _wrist_of(ctrl.tracker == &"left_hand")
		if at is Transform3D and (at as Transform3D).origin.distance_to(tail) < best:
			best = (at as Transform3D).origin.distance_to(tail)
			_wrist = at
			_worn = true
	if _worn:
		_ring_foot.global_transform = _remote.global_transform * _wrist * Transform3D(
			Basis(Vector3.RIGHT, Vector3.DOWN, Vector3.FORWARD), Vector3(0, RING_FORWARD, -RING.y))
	if _worn != was:
		print("[WiiStrap] %s: %s" % [name, "round a wrist" if _worn else "off the wrist"])


## The wrist bone of the hand the remote draws on itself, in the remote's frame, or null.
func _wrist_of(left: bool) -> Variant:
	var hand := _remote.get_node_or_null(^"HandLeft" if left else ^"HandRight") as Node3D
	var skeleton := hand.find_child("Skeleton3D", true, false) as Skeleton3D if hand != null else null
	var bone := skeleton.find_bone("Wrist_L" if left else "Wrist_R") if skeleton != null else -1
	if bone < 0:
		return null
	return (_remote.global_transform.affine_inverse() * skeleton.global_transform
		* skeleton.get_bone_global_pose(bone)).orthonormalized()


## Where the rope starts from, which way, and how much of the strap is on it.
func _lay_rope() -> void:
	var from: Node3D = self
	var offset := Vector3.ZERO
	var axis := Vector3.BACK
	var first := 0
	if _remote != null:
		# The seat, for its remote's body, which the rope must not lie on.
		from = _seat
		offset = EXIT_TAIL
		var shell := _remote.get_carrier()
		var way_out := shell.get_node_or_null(^"StrapExit") as Node3D if shell != null else null
		if way_out != null:
			from = way_out
			offset = Vector3.ZERO
			first = clampi(ceili(way_out.global_position.distance_to(_seat.global_position) / STEP), 0, 4)
		elif shell == null and _remote.fittings().jacket() != null:
			offset = EXIT_JACKET
			axis = EXIT_DOWN
		elif shell == null and _remote.get_motion_plus() != null:
			offset = EXIT_DONGLE
			axis = EXIT_DOWN
	var lay := [from, offset, axis, first, (PARTS_AT if _worn else COUNT) - first, _worn]
	if lay == _lay:
		return
	var was: PackedVector3Array = _rope.get_points()
	var was_first: int = _lay[3]
	_lay = lay
	_rope.start_node = from
	_rope.start_anchor_offset = offset
	_rope.start_exit_axis = axis
	_rope.end_node = _ring_foot if _worn else null
	_rope.end_exit_axis = Vector3.BACK
	_rope.segment_count = lay[4]
	_rope.segment_length = WORN_STEP if _worn else STEP
	_rope._init_points()
	# It goes on from where it was; what was a ring falls from the ring's foot.
	var now := PackedVector3Array()
	for i: int in int(lay[4]) + 1:
		var at := i + first - was_first
		if at < 0:
			now.append(was[0])
		elif at < was.size():
			now.append(was[at])
		else:
			now.append(now[-1] + Vector3.DOWN * STEP)
	_rope.restore_points(now)
	_still = false


# ── The strap along it ────────────────────────────────────────────────────────

func _pose() -> void:
	var points: PackedVector3Array = _rope.get_points()
	var first: int = _lay[3]
	var from := _lay[0] as Node3D
	var to_own := global_transform.affine_inverse()
	var up := to_own.basis * Vector3.UP
	var last := first + points.size() - 1
	var at := PackedVector3Array()
	at.resize(last + 1)
	for i in points.size():
		at[first + i] = to_own * points[i]
	var way := (to_own.basis * from.global_transform.basis * (_lay[2] as Vector3)).normalized()
	# What is still inside a shell runs straight from the tail to the way out.
	for i in first:
		at[i] = at[first] * (float(i) / first)
	var end := to_own * _ring_foot.global_transform if _worn else Transform3D.IDENTITY
	var flat := (to_own.basis * from.global_transform.basis * Vector3.UP).normalized()
	if absf(flat.dot(way)) > 0.8:
		flat = (to_own.basis * from.global_transform.basis * Vector3.BACK).normalized()
	var faces := PackedVector3Array()
	faces.resize(last + 1)
	var along := way
	for i in last + 1:
		var on := at[mini(i + 1, last)] - at[maxi(i - 1, 0)]
		# Doubled back on itself, it has no way of its own there: it keeps the last one.
		if on.length_squared() > 1e-8:
			along = on.normalized()
		if _worn:
			flat = flat.lerp(end.basis.x, float(i) / last)
		else:
			# A band lying down lies on its flat.
			var level := up - along * up.dot(along)
			flat += level * (2.0 * flat.dot(level))
		flat = (flat - along * flat.dot(along)).normalized()
		if flat == Vector3.ZERO:
			flat = _across(along)
		faces[i] = flat
		var bone := Transform3D(Basis(flat.cross(along), flat, along), at[i])
		if i < PARTS_AT or not _worn:
			_skeleton.set_bone_pose(i, bone)
		if i >= PARTS_AT and not _worn:
			_skeleton.set_bone_pose(i + COUNT + 1 - PARTS_AT, bone)
	if _worn:
		_pose_ring(end)
	_ride(_block, BLOCK, at, faces, BLOCK_X)
	_ride(_slide, SLIDE, at, faces, 0.0)
	var a := _block.position
	var b := _slide.position + _slide.basis.z * (SLIDE.y - SLIDE.x)
	_pointer.transform = Transform3D(_slide.basis, (a + b) * 0.5)
	if _remote != null:
		var to_seat := _seat.global_transform.affine_inverse() * global_transform
		_remote.fittings().strap_moved(AABB(to_seat * a, Vector3.ZERO).expand(to_seat * b))


## The band's two layers from the ring's foot up either side to its top. `foot` is that
## point: +X across the wrist, +Z out of the ring, +Y along the arm to the elbow.
func _pose_ring(foot: Transform3D) -> void:
	var across := foot.basis.x
	var out := foot.basis.z
	var width := foot.basis.y
	var middle := foot.origin - out * RING.y
	for i in COUNT + 1 - PARTS_AT:
		var a := PI * i / (COUNT - PARTS_AT)
		for side: float in [1.0, -1.0]:
			var where := middle + out * (cos(a) * RING.y) + across * (sin(a) * RING.x * side)
			var along := (across * (cos(a) * RING.x * side) - out * (sin(a) * RING.y)).normalized()
			# The top layer's face looks out of the ring, the foot layer's into it.
			var face := along.cross(width).normalized()
			_skeleton.set_bone_pose(PARTS_AT + i + (0 if side > 0.0 else COUNT + 1 - PARTS_AT),
				Transform3D(Basis(face.cross(along), face, along), where))


## A hard part, from its place on the strap toward its other end.
func _ride(part: Node3D, span: Vector2, at: PackedVector3Array, faces: PackedVector3Array, x: float) -> void:
	var ends := PackedVector3Array()
	for s: float in [span.x, span.y]:
		var u := minf(s / STEP, at.size() - 1.001)
		ends.append(at[int(u)].lerp(at[int(u) + 1], u - int(u)))
	var along := ends[1] - ends[0]
	along = along.normalized() if along.length_squared() > 1e-8 else part.basis.z
	var face := faces[mini(roundi((span.x + span.y) * 0.5 / STEP), faces.size() - 1)]
	face = face - along * face.dot(along)
	face = face.normalized() if face.length_squared() > 1e-8 else part.basis.y
	var wide := face.cross(along)
	part.transform = Transform3D(Basis(wide, face, along), ends[0] + wide * x)


## Any way square to `along`.
static func _across(along: Vector3) -> Vector3:
	return along.cross(Vector3.RIGHT if absf(along.x) < 0.7 else Vector3.UP).normalized()


## Which place along the strap a bone stands at.
static func _place(bone: int) -> int:
	return bone if bone <= COUNT else bone - (COUNT + 1 - PARTS_AT)


# ── What is drawn ─────────────────────────────────────────────────────────────

static var _bent: Dictionary = {}


## Make `part`, a mesh of the strap laid out straight, bend with it. `at` is its place in the
## strap's frame. It is taken from wherever it is and hung on the bones; its materials stay.
func bend(part: MeshInstance3D, at: Transform3D) -> void:
	var key := "%d|%s" % [part.mesh.get_instance_id(), at]
	if not _bent.has(key):
		_bent[key] = [part.mesh, _on_bones(part.mesh, at)]
	for s in part.mesh.get_surface_count():
		if part.get_surface_override_material(s) == null:
			part.set_surface_override_material(s, part.mesh.surface_get_material(s))
	var mats: Array[Material] = []
	for s in part.mesh.get_surface_count():
		mats.append(part.get_surface_override_material(s))
	if part.get_parent() != null:
		part.get_parent().remove_child(part)
	part.owner = null
	part.mesh = _bent[key][1]
	part.transform = Transform3D.IDENTITY
	for s in mats.size():
		part.set_surface_override_material(s, mats[s])
	_skeleton.add_child(part)
	part.skin = _skin
	part.skeleton = NodePath("..")
	part.custom_aabb = AABB(Vector3.ONE * -REST_MARGIN, Vector3.ONE * REST_MARGIN * 2.0)
	# An outline is drawn from the mesh and not from its bones.
	part.add_to_group("outline_exclude")


static func _on_bones(mesh: Mesh, at: Transform3D) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		bones.resize(points.size() * 4)
		weights.resize(points.size() * 4)
		points = at * points
		arrays[Mesh.ARRAY_VERTEX] = points
		if arrays[Mesh.ARRAY_NORMAL] != null:
			arrays[Mesh.ARRAY_NORMAL] = Transform3D(at.basis.orthonormalized()) * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)
		for v in points.size():
			var u := clampf(points[v].z / STEP, 0.0, COUNT - 0.0001)
			var i := int(u)
			var f := u - i
			# Which layer, by which side of the middle: a hair's breadth shared, for the fold.
			var top := clampf(0.5 + points[v].y / 0.0006, 0.0, 1.0)
			var foot := COUNT + 1 - PARTS_AT
			var w := v * 4
			if i < PARTS_AT:
				bones[w] = i
				weights[w] = 1.0 - f
			else:
				bones[w] = i
				weights[w] = (1.0 - f) * top
				bones[w + 1] = i + foot
				weights[w + 1] = (1.0 - f) * (1.0 - top)
			if i + 1 < PARTS_AT:
				bones[w + 2] = i + 1
				weights[w + 2] = f
			else:
				bones[w + 2] = i + 1
				weights[w + 2] = f * top
				bones[w + 3] = i + 1 + foot
				weights[w + 3] = f * (1.0 - top)
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


static var _cord_mesh: Mesh = null
static var _band_mesh: Mesh = null


func _build() -> void:
	if _cord_mesh == null:
		var cord := CylinderMesh.new()
		cord.top_radius = 0.0006
		cord.bottom_radius = 0.0006
		cord.height = 0.0545
		cord.radial_segments = 6
		cord.rings = 6
		_cord_mesh = cord
		var band := BoxMesh.new()
		band.size = Vector3(0.01, 0.0011, 0.175)
		band.subdivide_depth = 24
		_band_mesh = band
	_soft("Cord", _cord_mesh, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, 0.0272)))
	_soft("BandTop", _band_mesh, Transform3D(Basis.IDENTITY, Vector3(0, 0.0008, 0.1525)))
	_soft("BandFoot", _band_mesh, Transform3D(Basis.IDENTITY, Vector3(0, -0.0008, 0.1525)))
	_block = _hard("BlockJoint", "Block", Vector3(0.0115, 0.005, 0.0145), Vector3(-0.0009, 0, 0.00725))
	_block.position = Vector3(BLOCK_X, 0, BLOCK.x)
	_slide = _hard("LockSlide", "Slide", Vector3(0.0142, 0.0076, 0.0163), Vector3(0, 0, 0.00815))
	_slide.position.z = SLIDE.x
	_paint()


func _soft(part_name: String, mesh: Mesh, at: Transform3D) -> void:
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = mesh
	bend(part, at)


func _hard(joint_name: String, part_name: String, size: Vector3, at: Vector3) -> Node3D:
	var joint := Node3D.new()
	joint.name = joint_name
	# It swings, and a mod's parts under it do.
	joint.add_to_group(ShadowMerge.OWN_SHADOW)
	add_child(joint)
	var part := MeshInstance3D.new()
	part.name = part_name
	var box := BoxMesh.new()
	box.size = size
	part.mesh = box
	part.position = at
	joint.add_child(part)
	return joint


func _paint() -> void:
	if _slide == null:
		return
	var colors: Array = COLORS.get(model_variant, COLORS[""])
	for row: Array in [[^"Skeleton/BandTop", 0, 0.9], [^"Skeleton/BandFoot", 0, 0.9], [^"Skeleton/Cord", 1, 0.8],
			[^"BlockJoint/Block", 2, 0.45], [^"LockSlide/Slide", 2, 0.45]]:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = colors[row[1]]
		mat.roughness = row[2]
		(get_node(row[0]) as MeshInstance3D).set_surface_override_material(0, mat)
