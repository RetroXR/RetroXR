## NesRob — Nintendo's R.O.B. (Robotic Operating Buddy, NES-012, 1985) and its
## Japanese twin the Family Computer Robot (HVC-012, `variant` "hvc"): a primitive
## stand-in on the real model's rig (RobGeometry, from RetroXR-models
## nintendo/nes/rob). docs/dev/rob.md.
##
## It has no cable. It watches the television: the game flashes the whole screen,
## one bit per frame (RobDecoder), and the robot turns, raises or lowers its
## shoulders, opens or closes its arms and lights its LED (RobDrive). Fitted with the
## Gyro Set's hands it carries the gyros between the holder, the spinner and the
## tray, whose caps press controller 2's A and B (RobGyroTray); with the Block Set's
## hands it stacks the blocks. What it can see is RobEye's: a switched-on set its
## head is aimed at.
##
## What the player does is the real one's: the OFF/ON slide on the back (four AA
## under the base when power simulation is on), the head tilted by hand (the
## trigger, VRHinge), the hand attachments and pieces put on by hand (RobPiece).
## The arms, body and shoulders move only by command, as on the hardware.
##
## The rig's nodes are the model's own (TurnPivot, LiftPivot, HeadPivot, the arm and
## hand pivots, the Grip, Slot and Eyes anchors), so the xenu.rob mod puts the
## model's meshes on these same pivots and everything here moves them. With one
## change: the HEAD does not turn. Nintendo's patent (US 4,729,563, Yokoi) has it
## "supported by the fixed shaft 132 ... facing ... the screen ... even if the robot
## main unit 104 is rotated", the body turning on a sleeve round that hollow shaft,
## and the manuals turn "the arms". The model nests HeadPivot under TurnPivot; here it
## is moved onto the robot itself (_mount_head), where the shaft is.
class_name NesRob
extends XRToolsPickable

const SAVE_TYPE := "nes_rob"
const GROUP := &"nes_rob"

## How often (physics ticks) it looks for the set its head is aimed at.
const LOOK_TICKS := 15
## The LED's blink while it sees the games' aiming stream.
const BLINK_HZ := 6.0
# At this angle the two PadAnchors coincide: 28.1 mm per side from the
# center to GripL/RAnchor (8.3 mm attachment plus 19.8 mm block radius).
const BLOCK_GRIP_DEG := 11.142

## A piece is taken when the closing hands' middle is this near its GripAnchor:
## across, and up or down (the model puts every seat at a turn and lift stop, so
## these allow only for a piece put down by hand a little off).
const GRIP_ACROSS := 0.012
const GRIP_UPDOWN := 0.009

## "nes" (light gray) or "hvc" (the Family Computer Robot, cream and maroon).
@export var variant: String = "nes"

var drive := RobDrive.new()
var decoder := RobDecoder.new()
var _rig: Dictionary = {}
var _switch: VRSlider = null
var _tilt: VRHinge = null
var _led_glow: MeshInstance3D = null
var _supply: PowerInput = null
var _running := false
var _look_tick := 0
var _tv: RetroTV = null
var _sys: RetroSystem = null
var _lib: Object = null
var _aim := false
var _blink_t := 0.0
var _was_closed := false
var _held: RobPiece = null
var _hands: Dictionary = {"l": null, "r": null}
var _motor_sounds: RobMotorSounds = null
## What the screen said last, for the Debug tab: a command, the physics frame it
## was read on, and how many have been read since the robot came on.
var _last_read := RobDecoder.NONE
var _last_read_frame := 0
var _reads := 0
## A load restored the motors: the next power-on is not a fresh switch-on and does
## not send the robot home.
var _skip_home := false
## ...and only a robot that comes back ON with the room: saved switched off, it
## seeks home when a hand next switches it on, as at any power-on. The frames give
## the saved switch and cells time to come back.
var _skip_home_until := 0
const SKIP_HOME_FRAMES := 180


func save_type() -> String:
	return SAVE_TYPE


## What it runs on, for its menu's Power section.
func power_input() -> PowerInput:
	return _supply


func _ready() -> void:
	super()
	add_to_group(GROUP)
	_build()
	_motor_sounds = RobMotorSounds.new()
	_motor_sounds.name = "MotorSounds"
	add_child(_motor_sounds)
	# The turntable's motor in the base; the lift's and the arms' with the body that
	# rides the spine (ESTIMATED places, docs/dev/rob.md).
	_motor_sounds.setup({"turn": rig("Base"), "lift": rig("LiftPivot"), "arm": rig("LiftPivot")})
	print("[ROB] %s ready (%s)" % [name, variant])


func _exit_tree() -> void:
	_watch(null)
	if _motor_sounds != null:
		_motor_sounds.silence()


# ── What it is made of ─────────────────────────────────────────────────────────

func rig(node_name: String) -> Node3D:
	return _rig.get(node_name) as Node3D


func slot_anchor(n: int) -> Node3D:
	return rig("Slot%dAnchor" % n)


func grip_anchor(side: String) -> Node3D:
	return rig("GripLAnchor" if side == "l" else "GripRAnchor")


func switch_slider() -> VRSlider:
	return _switch


func _build() -> void:
	var rows: Array = RobGeometry.ROB
	_rig = RobPrim.build_rig(self, rows)
	_mount_head()
	var shell := RobPrim.mat(RobPrim.color(variant, "shell"), 0.42)
	var band := RobPrim.mat(RobPrim.color(variant, "band"), 0.8)
	var arms := RobPrim.mat(RobPrim.color(variant, "arms"), 0.45)
	var neck := RobPrim.mat(RobPrim.color(variant, "neck"), 0.85)
	var black := RobPrim.mat(RobPrim.BLACK, 0.45)
	_build_base(rig("Base"), shell, band, black)
	_build_spine(rig("Spine"), shell, neck)
	_build_head(rig("Head"), shell, black)
	_build_body(rig("Body"), shell, neck)
	for side: String in ["l", "r"]:
		_build_arm(side, arms, band, black)
	_build_led()
	_build_cord()
	_build_switch(black)
	_build_tilt()
	_build_bay(shell)
	_fit_shapes()
	_apply_pose()


## The head on the fixed centre shaft: HeadPivot off the turntable, onto the robot,
## where it stood at rest (the turntable unturned). It tilts by hand; it never yaws.
func _mount_head() -> void:
	var head := rig("HeadPivot")
	if head == null or head.get_parent() == self:
		return
	var at := RobPrim.rest_xform(RobGeometry.ROB, "HeadPivot")
	head.get_parent().remove_child(head)
	add_child(head)
	head.transform = at
	# The shaft's top under it, the cap and the cradle the head's pins sit in, stand
	# still with it (the model draws them on the turning spine).
	var top := Node3D.new()
	top.name = "ShaftTop"
	top.add_to_group(RobPrim.PRIMITIVE_GROUP)
	add_child(top)
	top.transform = RobPrim.rest_xform(RobGeometry.ROB, "TurnPivot")


## The base in the model's plan (MEASUREMENTS.md `base`): an octagon 163 wide with
## a block standing forward of it, the dark band from the feet to 12 mm, the walls
## to 38.5, the round plateau the turntable stands on, six rubber feet.
func _build_base(base: Node3D, shell: Material, band: Material, black: Material) -> void:
	# The plan's z is the model's -y (its build frame has +y toward the back).
	var octagon := PackedVector2Array()
	for p: Vector2 in [Vector2(40.5, -65.2), Vector2(81.5, -9.1), Vector2(81.5, 18.7), Vector2(40.5, 77.9),
			Vector2(-40.5, 77.9), Vector2(-81.5, 18.7), Vector2(-81.5, -9.1), Vector2(-40.5, -65.2)]:
		octagon.append(Vector2(p.x, -p.y) * 0.001)
	var inset := PackedVector2Array()
	for p: Vector2 in octagon:
		inset.append(p * (1.0 - 0.0008 / maxf(p.length(), 0.001)))
	RobPrim.prism(base, "Band", inset, 0.0025, 0.012, band, false)
	RobPrim.prism(base, "Walls", octagon, 0.012, 0.0385, shell, false)
	# The underside, open over the battery bay (the model's BatteryCover's footprint).
	var cover := RobPrim.aabb_of(RobGeometry.ROB, "BatteryCover")
	var bay_at := RobPrim.rest_xform(RobGeometry.ROB, "BatteryCoverPivot").origin
	RobPrim.floor_with_hole(base, "Underside", inset, 0.0025,
		Rect2(bay_at.x + cover.position.x - 0.0005, bay_at.z + cover.position.z - 0.0005, cover.size.x + 0.001, cover.size.z + 0.001), band)
	# The front block (slot 3's bay is in it), standing forward of the octagon.
	RobPrim.box(base, "FrontBlock", Vector3(0.081, 0.043, 0.0127), Vector3(0.0, 0.024, 0.0715), shell)
	# The rear block, with the OFF/ON switch's pocket let into its back (the knob
	# stands at the model's SwitchPivot, 4 mm inside this face: solid, it hid it).
	var sw_at := RobPrim.rest_xform(RobGeometry.ROB, "SwitchPivot").origin
	var pocket := Vector2(sw_at.x - 0.0085, sw_at.x + 0.0035)  # the knob's 5 mm travel toward -X, and its width
	var block_x := Vector2(-0.0405, 0.0405)
	var block_z := Vector2(-0.077, -0.039)
	var back := sw_at.z + 0.0009  # the pocket's floor, just behind the knob
	for part: Array in [["RearBlockL", block_x.x, pocket.x], ["RearBlockR", pocket.y, block_x.y]]:
		var w: float = part[2] - part[1]
		RobPrim.box(base, part[0], Vector3(w, 0.007, block_z.y - block_z.x),
			Vector3((part[1] + part[2]) * 0.5, 0.042, (block_z.x + block_z.y) * 0.5), shell)
	RobPrim.box(base, "RearBlockPocket", Vector3(pocket.y - pocket.x, 0.007, block_z.y - back),
		Vector3((pocket.x + pocket.y) * 0.5, 0.042, (back + block_z.y) * 0.5), band)
	RobPrim.box(base, "RearBlockLip", Vector3(pocket.y - pocket.x, 0.0012, back - block_z.x),
		Vector3((pocket.x + pocket.y) * 0.5, 0.0449, (block_z.x + back) * 0.5), shell)
	RobPrim.cyl(base, "Plateau", 0.0555, 0.0555, 0.0085, Transform3D(Basis.IDENTITY, Vector3(0, 0.04275, 0)), shell, 40)
	# The label strip on the front block's slope.
	RobPrim.box(base, "Label", Vector3(0.064, 0.0066, 0.0008), Vector3(0.0, 0.039, 0.0783), black)
	for f: Vector2 in [Vector2(35.8, -53.6), Vector2(-35.8, -53.6), Vector2(69.5, 4.0), Vector2(-69.5, 4.0),
			Vector2(35.8, 61.6), Vector2(-35.8, 61.6)]:
		RobPrim.cyl(base, "Foot", 0.0055, 0.0055, 0.0025, Transform3D(Basis.IDENTITY,
			Vector3(f.x * 0.001, 0.00125, -f.y * 0.001)), RobPrim.mat(RobPrim.RUBBER, 0.85), 12)
	# The five slots: a dark T in the wall under each anchor.
	var dark := RobPrim.mat(Color(0.03, 0.03, 0.03), 0.9)
	for n in range(1, 6):
		var at := RobPrim.rest_xform(RobGeometry.ROB, "Slot%dAnchor" % n)
		var tee := Node3D.new()
		tee.name = "Slot%dMark" % n
		base.add_child(tee)
		tee.transform = at
		RobPrim.box(tee, "Bar", Vector3(0.012, 0.0045, 0.0008), Vector3(0, -0.00225, 0.0004), dark)
		RobPrim.box(tee, "Stem", Vector3(0.005, 0.017, 0.0008), Vector3(0, -0.0125, 0.0004), dark)
	# The switch's pocket in the rear block's top.
	var sw := RobPrim.rest_xform(RobGeometry.ROB, "SwitchPivot")
	RobPrim.box(base, "SwitchPocket", Vector3(0.018, 0.0008, 0.008), sw.origin + Vector3(-0.0025, 0.0, 0.0), dark)


## The turntable, collar, spine (its racks drawn as two dark strips), the cap and
## the neck's cradle, all turning with TurnPivot (MEASUREMENTS.md, its frame 47 up).
func _build_spine(spine: Node3D, shell: Material, neck: Material) -> void:
	RobPrim.cyl(spine, "Turntable", 0.047, 0.047, 0.0063, Transform3D(Basis.IDENTITY, Vector3(0, 0.00315, 0)), shell, 40)
	RobPrim.cyl(spine, "Collar", 0.019, 0.019, 0.0178, Transform3D(Basis.IDENTITY, Vector3(0, 0.0063 + 0.0089, 0)), shell)
	var y0 := 0.0241
	var y1 := 0.141
	RobPrim.box(spine, "Column", Vector3(0.0334, y1 - y0, 0.026), Vector3(0, (y0 + y1) * 0.5, 0), shell)
	var rack := RobPrim.mat(RobPrim.color(variant, "arms"), 0.7)
	for x: float in [-0.0144, 0.0144]:
		for z: float in [-0.0131, 0.0131]:
			RobPrim.box(spine, "Rack", Vector3(0.005, y1 - y0 - 0.004, 0.0004), Vector3(x, (y0 + y1) * 0.5, z), rack)
	var top := get_node("ShaftTop") as Node3D
	RobPrim.box(top, "Cap", Vector3(0.037, 0.003, 0.037), Vector3(0, 0.1425, 0), neck)
	for x: float in [-0.018, 0.018]:
		RobPrim.box(top, "Cradle", Vector3(0.004, 0.0055, 0.029), Vector3(x, 0.14675, 0), neck)


## The head (MEASUREMENTS.md `head`, `visor`, `lens`, `ear`, `led`), in HeadPivot's
## frame (198 up): a box with its smoked visor across the front, the two lenses
## behind it, the ears, the LED's bezel on top.
func _build_head(head: Node3D, shell: Material, black: Material) -> void:
	RobPrim.box(head, "Shell", Vector3(0.079, 0.0396, 0.0915), Vector3(0, 0.0218, -0.00125), shell)
	var visor := RobPrim.mat(RobPrim.VISOR, 0.3)
	RobPrim.box(head, "Visor", Vector3(0.0723, 0.032, 0.011), Vector3(0, 0.021, 0.0500), visor)
	var lens := RobPrim.mat(Color8(90, 90, 95), 1.0)
	var face := Basis(Vector3.RIGHT, PI * 0.5)
	for x: float in [-0.020, 0.020]:
		RobPrim.cyl(head, "Bezel", 0.011, 0.011, 0.0006, Transform3D(face, Vector3(x, 0.022, 0.0556)), RobPrim.mat(RobPrim.RUBBER, 0.85))
		RobPrim.cyl(head, "Lens", 0.0075, 0.0075, 0.0008, Transform3D(face, Vector3(x, 0.022, 0.0558)), lens)
	for x: float in [-0.042, 0.042]:
		RobPrim.box(head, "Ear", Vector3(0.005, 0.019, 0.047), Vector3(x, 0.0225, 0.0015), shell)
	RobPrim.cyl(head, "LedBezel", 0.0042, 0.0042, 0.0008, Transform3D(Basis.IDENTITY, Vector3(0, 0.0418, 0.022)), black)
	RobPrim.sphere(head, "LedDome", 0.0024, Vector3(0, 0.0422, 0.022), RobPrim.mat(RobPrim.LED_RED.darkened(0.5), 0.2))


## The shoulder block (MEASUREMENTS.md `body`), in LiftPivot's frame: the center
## block, the saddle over it, the two pods the arms leave through.
func _build_body(body: Node3D, shell: Material, neck: Material) -> void:
	RobPrim.box(body, "Block", Vector3(0.096, 0.0302, 0.080), Vector3(0, 0.0143, -0.009), shell)
	RobPrim.box(body, "Saddle", Vector3(0.070, 0.006, 0.080), Vector3(0, 0.0324, -0.009), shell)
	RobPrim.box(body, "Channel", Vector3(0.044, 0.0004, 0.080), Vector3(0, 0.0356, -0.009), neck)
	var mouth := RobPrim.mat(Color(0.02, 0.02, 0.02), 1.0)
	for s: float in [-1.0, 1.0]:
		var pod := RobPrim.cyl(body, "Pod", 0.0285, 0.0285, 0.030, Transform3D(Basis.IDENTITY,
			Vector3(s * 0.058, 0.0142, -0.0165)), shell, 24)
		pod.scale = Vector3(0.78, 1.0, 1.0)
		RobPrim.box(body, "Mouth", Vector3(0.016, 0.014, 0.0006), Vector3(s * 0.066, 0.008, 0.0122), mouth)


## One arm: the upper bar from the shoulder to the elbow and on to the hand's eye,
## the lower bar under it, the black hand. Each in its own pivot's frame, from the
## model's plan (MEASUREMENTS.md `arm`, `hand`): shoulder S (60, -8), elbow E
## (54.2, 52), the hand's eye H (27, 121) in the robot's plan, mirrored for the right.
func _build_arm(side: String, arms: Material, link: Material, black: Material) -> void:
	var s := 1.0 if side == "l" else -1.0
	var tag := "L" if side == "l" else "R"
	var bar := rig("ArmBar%s" % tag)
	# The root block out of the pod, then the forearm from the elbow to the eye.
	RobPrim.box(bar, "Root", Vector3(0.020, 0.0105, 0.064), Vector3(s * 0.0035, 0.00095, 0.020), arms)
	RobPrim.bar(bar, "Forearm", Vector2(s * -0.0058, 0.060), Vector2(s * -0.033, 0.129), 0.014, 0.0064, 0.0, arms)
	var lower := rig("ArmLink%s" % tag)
	RobPrim.bar(lower, "LowerBar", Vector2(0.0, 0.0), Vector2(s * -0.033, 0.129), 0.008, 0.0047, 0.0, link)
	var hand := rig("Hand%s" % tag)
	RobPrim.box_aabb(hand, "Block", RobPrim.aabb_of(RobGeometry.ROB, "Hand%s" % tag), black)


# ── The coiled cord ────────────────────────────────────────────────────────────
# The body's motors and the head's sensor are wired to the base by a coiled cord
# outside, from a boot in the back of the shoulder block to a grommet low in the
# base's back (MEASUREMENTS.md `cord`; the model leaves the cord out and marks its
# two cut ends, CordExitBody and CordExitBase, each leaving along its -Z). It is
# drawn here for both bodies, a coil of fixed turns along a sagging curve between
# the ends, rebuilt whenever the body moves: it stretches as the shoulders rise and
# swings round as the body turns. ESTIMATES: the coil's size and number of turns
# (photographs only), and how far it sags.

const CORD_TURNS := 22
const CORD_COIL_R := 0.0035
const CORD_WIRE_R := 0.0009
const CORD_SIDES := 5
const CORD_STEPS_PER_TURN := 10
const CORD_SAG := 0.02

var _cord: MeshInstance3D = null
var _cord_key := Vector3.INF


func _build_cord() -> void:
	_cord = MeshInstance3D.new()
	_cord.name = "CoilCord"
	_cord.mesh = ArrayMesh.new()
	_cord.material_override = RobPrim.mat(RobPrim.RUBBER, 0.6)
	add_child(_cord)
	# The stand-in's two strain reliefs (the model draws its own): the boot out of
	# the shoulder block's back, the squared grommet in the base's back.
	var rubber := RobPrim.mat(RobPrim.RUBBER, 0.85)
	var along_z := Basis(Vector3.RIGHT, PI * 0.5)
	var body_exit := RobPrim.rest_xform(RobGeometry.ROB, "CordExitBody").origin - RobPrim.rest_xform(RobGeometry.ROB, "LiftPivot").origin
	RobPrim.cyl(rig("Body"), "CordBoot", 0.0042, 0.0042, 0.007, Transform3D(along_z, body_exit + Vector3(0, 0, 0.0035)), rubber, 12)
	var base_exit := RobPrim.rest_xform(RobGeometry.ROB, "CordExitBase").origin
	RobPrim.box(rig("Base"), "CordGrommet", Vector3(0.008, 0.017, 0.0015), base_exit + Vector3(0, 0.0005, 0.0001), rubber)


## The cord's two ends in the robot's frame, each with the way the cord leaves it.
func cord_ends() -> Array:
	var inv := global_transform.affine_inverse()
	var a := inv * rig("CordExitBody").global_transform
	var b := inv * rig("CordExitBase").global_transform
	return [a.origin, -a.basis.z.normalized(), b.origin, -b.basis.z.normalized()]


func _update_cord() -> void:
	if _cord == null or rig("CordExitBody") == null:
		return
	var ends := cord_ends()
	var p0: Vector3 = ends[0]
	var p3: Vector3 = ends[2]
	var key := p0 * 1000.0 + p3
	if key.is_equal_approx(_cord_key):
		return
	_cord_key = key
	var reach := maxf(p0.distance_to(p3) * 0.35, 0.02)
	var p1: Vector3 = p0 + (ends[1] as Vector3) * reach + Vector3.DOWN * CORD_SAG
	var p2: Vector3 = p3 + (ends[3] as Vector3) * reach + Vector3.DOWN * CORD_SAG * 0.5
	var n := CORD_TURNS * CORD_STEPS_PER_TURN
	# The coil's centre line, and a frame along it carried by parallel transport.
	var centre := PackedVector3Array()
	for i in n + 1:
		var t := float(i) / n
		var u := 1.0 - t
		centre.append(p0 * u * u * u + p1 * 3.0 * u * u * t + p2 * 3.0 * u * t * t + p3 * t * t * t)
	var tangent := (centre[1] - centre[0]).normalized()
	var normal := tangent.cross(Vector3.UP)
	if normal.length_squared() < 1e-6:
		normal = tangent.cross(Vector3.RIGHT)
	normal = normal.normalized()
	var helix := PackedVector3Array()
	for i in n + 1:
		var next_t := (centre[mini(i + 1, n)] - centre[maxi(i - 1, 0)]).normalized()
		normal = (normal - next_t * normal.dot(next_t)).normalized()
		var binormal := next_t.cross(normal)
		var a := TAU * CORD_TURNS * float(i) / n
		helix.append(centre[i] + (normal * cos(a) + binormal * sin(a)) * CORD_COIL_R)
	# The wire: a thin tube along the helix.
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	var ring_n := (helix[1] - helix[0]).normalized().cross(Vector3.UP).normalized()
	for i in helix.size():
		var tan := (helix[mini(i + 1, n)] - helix[maxi(i - 1, 0)]).normalized()
		ring_n = (ring_n - tan * ring_n.dot(tan))
		if ring_n.length_squared() < 1e-8:
			ring_n = tan.cross(Vector3.RIGHT)
		ring_n = ring_n.normalized()
		var ring_b := tan.cross(ring_n)
		for k in CORD_SIDES:
			var a := TAU * k / CORD_SIDES
			var off := ring_n * cos(a) + ring_b * sin(a)
			verts.append(helix[i] + off * CORD_WIRE_R)
			norms.append(off)
	for i in helix.size() - 1:
		for k in CORD_SIDES:
			var a0 := i * CORD_SIDES + k
			var a1 := i * CORD_SIDES + (k + 1) % CORD_SIDES
			var b0 := a0 + CORD_SIDES
			var b1 := a1 + CORD_SIDES
			idx.append_array([a0, b0, a1, a1, b0, b1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := _cord.mesh as ArrayMesh
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


## The LED's light: a red glow over the dome, shown only while lit (the model's own
## dome stays where it is under it, unlit).
func _build_led() -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = RobPrim.LED_RED
	m.emission_enabled = true
	m.emission = Color(1.0, 0.1, 0.08)
	m.emission_energy_multiplier = 3.0
	_led_glow = RobPrim.sphere(rig("HeadPivot"), "LedGlow", 0.0026, Vector3(0, 0.0423, 0.022), m)
	_led_glow.visible = false


## OFF/ON on the rear block, drawn at OFF; ON is 5 mm along -X (the model's
## SwitchPivot).
func _build_switch(black: Material) -> void:
	var pivot := rig("SwitchPivot")
	var holder := rig("Switch")
	# The model's knob sits inside its pocket: on the stand-in it reaches 1.5 mm out
	# of the rear block's back, so it can be seen and taken.
	var k := RobPrim.aabb_of(RobGeometry.ROB, "Switch")
	k.position.z -= 0.0055
	k.size.z += 0.0055
	var knob := RobPrim.box_aabb(holder, "Knob", k, black)
	var slider := VRSlider.new()
	slider.name = "PowerSwitch"
	slider.axis_local = Vector3(-1, 0, 0)
	slider.travel = 0.005
	slider.steps = 2
	slider.value = 0.0
	slider.collision_layer = 1 | (1 << 20)
	slider.engage_radius = 0.014
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.016, 0.010, 0.016)
	col.shape = box
	# Out past the base's back, so a fingertip or the laser meets it before the robot.
	col.position = Vector3(0, 0, -0.007)
	slider.add_child(col)
	pivot.add_child(slider)
	slider.position = Vector3(-0.0025, 0.0, 0.0)
	slider.set_knob_mesh(knob)
	slider.value_changed.connect(func(v: float) -> void:
		print("[ROB] %s switched %s" % [name, "ON" if v >= 0.5 else "OFF"]))
	_switch = slider


## The head tilts 22.5 degrees either way by hand (positive tips the face down):
## the trigger on the head, as the EyeToy's.
func _build_tilt() -> void:
	var hinge := VRHinge.new()
	hinge.name = "TiltGrab"
	hinge.target = rig("HeadPivot")
	hinge.min_deg = -22.5
	hinge.max_deg = 22.5
	hinge.engage_radius = 0.04
	hinge.box_engages = true
	hinge.state_log_name = "rob head tilt"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.083, 0.044, 0.105)
	shape.shape = box
	hinge.add_child(shape)
	hinge.position = Vector3(0, 0.022, 0.004)
	rig("HeadPivot").add_child(hinge)
	_tilt = hinge


## Four AA under the base (MEASUREMENTS.md `battery`): two rows of two end to end,
## + ends alternating, on the model's own seats (BatteryAA1-4), under a cover the
## model's size where the model has it (BatteryCoverPivot), the outer face flush
## with the underside.
func _build_bay(_shell: Material) -> void:
	var cover := RobPrim.aabb_of(RobGeometry.ROB, "BatteryCover")
	var pivot := RobPrim.rest_xform(RobGeometry.ROB, "BatteryCoverPivot").origin
	var markers: Array = []
	for n in range(1, 5):
		markers.append(rig("BatteryAA%d" % n))
	var seats := RobPrim.build_bay(self, markers, "AA", pivot + cover.get_center(), cover.size,
		"nes_rob_battery_cover", RobPrim.color(variant, "band"), rig("Base"), 0.0205)
	_supply = PowerInput.on(self)
	_supply.label = "R.O.B. (%s)" % name
	_supply.power_changed.connect(func(live: bool) -> void:
		print("[ROB] %s cells %s" % [name, "live" if live else "out or flat: %s" % _supply.why_not()]))
	print("[ROB] battery bay: %d AA seats" % seats)


## The pick-up box: the base, and one column for the spine, body and head (the arms
## and the turning parts have none: a CollisionShape3D must be the body's own child).
func _fit_shapes() -> void:
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null:
		var box := BoxShape3D.new()
		box.size = Vector3(0.163, 0.047, 0.157)
		col.shape = box
		col.position = Vector3(0, 0.0235, 0)
	var column := CollisionShape3D.new()
	column.name = "ColumnShape"
	var cbox := BoxShape3D.new()
	cbox.size = Vector3(0.080, 0.193, 0.080)
	column.shape = cbox
	add_child(column)
	column.position = Vector3(0, 0.047 + 0.0965, 0)


# ── Its menu (ObjectOptionsPanel) ────────────────────────────────────────────────

func options_choices() -> Array:
	return [{"caption": "Power", "items": ["Off", "On"], "selected": 1 if is_switched_on() else 0,
		"note": "R.O.B.'s OFF/ON slide is on the back of its base, on its right; four AA underneath."}]


func options_choose(row: int, item: int) -> void:
	if row == 0 and _switch != null:
		_switch.set_value(float(item))


# ── Its Debug tab (ObjectOptionsPanel) ────────────────────────────────────────
# Manual control: each button is a command as the screen would send it
# (RobDecoder.*), queued on the same drive, so it moves, sounds and grips exactly
# as a game's flash does. Like the screen's, it does nothing while the robot is off.

const DEBUG_ACTIONS := [
	{"caption": "Turn", "items": ["Left", "Right"], "commands": [RobDecoder.LEFT, RobDecoder.RIGHT]},
	{"caption": "Shoulders", "items": ["Up 2", "Up 1", "Down 1", "Down 2"],
		"commands": [RobDecoder.UP2, RobDecoder.UP1, RobDecoder.DOWN1, RobDecoder.DOWN2]},
	{"caption": "Arms", "items": ["Open", "Close"], "commands": [RobDecoder.OPEN, RobDecoder.CLOSE]},
	{"caption": "Other", "items": ["LED on", "Reset"], "commands": [RobDecoder.LED_ON, RobDecoder.RESET]},
]


## [{caption, items, note}]: rows of buttons the Debug tab shows above its facts.
func debug_actions() -> Array:
	var out: Array = []
	for r: Dictionary in DEBUG_ACTIONS:
		out.append({"caption": r["caption"], "items": r["items"]})
	if not _running:
		out[0]["note"] = "Switched off: the buttons do nothing, as the screen's flashes would not."
	return out


## A Debug tab button: send its command. False (and says why) when it is not taken.
func debug_act(row: int, item: int) -> bool:
	if row < 0 or row >= DEBUG_ACTIONS.size():
		return false
	var cmds: Array = DEBUG_ACTIONS[row]["commands"]
	if item < 0 or item >= cmds.size():
		return false
	var c := int(cmds[item])
	if not _running:
		print("[ROB] %s manual %s refused: %s" % [name, RobDecoder.command_name(c),
			"switched off" if not is_switched_on() else "no power"])
		return false
	print("[ROB] %s manual %s" % [name, RobDecoder.command_name(c)])
	drive.command(c)
	return true


## The Debug tab's sections ([title, [[label, value], ...]]), as AvSwitch.debug_state.
func debug_state() -> Array:
	var power := "switched off"
	if is_switched_on():
		power = "running" if _running else "no power (cells?)"
	var sight: Array = []
	if not _running:
		sight.append(["Sees", "nothing (off)"])
	elif _tv == null:
		sight.append(["Sees", "no set"])
	else:
		sight.append(["Sees", _tv_label(_tv)])
		sight.append(["Input", _tv.source_name(_tv.current_source)])
		sight.append(["Showing", _sys.display_name_for_toast() if _sys != null else "no picture"])
		sight.append(["Reading", "frames" if _lib != null and is_instance_valid(_lib) else "no"])
		sight.append(["Aim flash", "yes" if _aim else "no"])
	if _running:
		var last := "none"
		if _last_read != RobDecoder.NONE:
			last = "%s, %.1f s ago" % [RobDecoder.command_name(_last_read),
				float(Engine.get_physics_frames() - _last_read_frame) / Engine.physics_ticks_per_second]
		sight.append(["Last read", last])
		sight.append(["Commands", str(_reads)])
	var sets: Array = []
	for row: Dictionary in RobEye.survey(rig("EyesAnchor"), self):
		var tv: RetroTV = row["tv"]
		var verdict := "SEEN" if row["seen"] else str(row["why"])
		sets.append([_tv_label(tv), "%s, %.2f m, %.0f deg" % [verdict, float(row["dist"]), float(row["angle"])]])
	if sets.is_empty():
		sets.append(["(none)", "no set in the room"])
	var held := held_piece()
	var motors: Array = [
		["Turn", "%s slot %d, %.1f deg" % ["faces" if is_equal_approx(drive.turn_deg, drive.turn_target_deg()) else "to",
			5 - drive.turn_index, drive.turn_deg]],
		["Lift", "stop %d of %d, %.0f mm down" % [drive.lift_index + 1, RobDrive.LIFT_STOPS, drive.lift_drop * 1000.0]],
		["Arms", "%s, %.1f deg" % ["open" if drive.arms_open else "closed", drive.arm_deg]],
		["LED", "on" if drive.led_on else "off"],
		["Queued", "%d%s" % [drive.queued(), "" if drive.is_idle() else ", moving"]],
		["Hands", hand_kind() if not hand_kind().is_empty() else "bare"],
		["Holding", held.name if held != null else "nothing"],
	]
	return [["R.O.B.", [["Power", power]]], ["Sight", sight], ["Sets in the room", sets], ["Motors", motors]]


## A set as the Debug tab names it: its model and node name.
static func _tv_label(tv: RetroTV) -> String:
	var n := String(tv.name)
	var at := n.find("@")
	n = n.substr(0, at) if at > 0 else n
	return "%s (%s)" % [n, tv.tv_model] if not tv.tv_model.is_empty() else n


# ── Running ────────────────────────────────────────────────────────────────────

func is_switched_on() -> bool:
	return _switch != null and _switch.value >= 0.5


## Switched on with power (the cells, when power simulation is on).
func is_running() -> bool:
	return _running


## The set it sees and the machine on it (for its menu, probes and tests).
func watched_tv() -> RetroTV:
	return _tv


func watched_system() -> RetroSystem:
	return _sys


func _physics_process(delta: float) -> void:
	var on := is_switched_on() and (_supply == null or _supply.is_live())
	if on != _running:
		_set_running(on)
	if _running:
		_look()
	var previous_angle := drive.arm_deg
	var was := Vector3(drive.turn_deg, drive.lift_drop, drive.arm_deg)
	var moved := drive.step(delta)
	# Catch contact even when a long tick would carry both pads through the
	# block. Only test on the closing stroke, never when lowering closed arms.
	var contact: RobPiece = null
	if previous_angle > BLOCK_GRIP_DEG and drive.arm_deg <= BLOCK_GRIP_DEG \
			and held_piece() == null and hand_kind() == "block":
		contact = _find_grippable("block")
		if contact != null:
			drive.arm_deg = BLOCK_GRIP_DEG
	if _step_lift(delta) or moved:
		_show_pose()
		_sweep(delta)
	_update_hands(contact)
	_update_led(delta)
	_hear_motors(delta, was)


## The motors heard (RobMotorSounds): each one that travelled this tick, the drive's
## own place before and after (the block grip's stop included), so a command that
## moves nothing and a load's set_pose sound nothing. The lift is loaded while the
## hands carry a piece that does not rest on a seat.
func _hear_motors(delta: float, was: Vector3) -> void:
	if _motor_sounds == null:
		return
	var held := held_piece()
	_motor_sounds.tick(delta, {
		"turn": not is_equal_approx(was.x, drive.turn_deg),
		"lift": not is_equal_approx(was.y, drive.lift_drop),
		"arm": not is_equal_approx(was.z, drive.arm_deg),
	}, held != null and not held.is_resting())


func motor_sounds() -> RobMotorSounds:
	return _motor_sounds


func _set_running(on: bool) -> void:
	_running = on
	decoder.reset()
	_reads = 0
	_last_read = RobDecoder.NONE
	if on:
		if _skip_home and Engine.get_physics_frames() <= _skip_home_until:
			# A loaded room's robot is where it was: powered without a trip home.
			drive.set_pose(drive.turn_index, drive.lift_index, drive.arms_open, drive.led_on)
			drive.power_on_in_place()
			print("[ROB] %s on (restored at turn %d lift %d)" % [name, drive.turn_index, drive.lift_index])
		else:
			drive.power_on()
		_look_tick = 0
	else:
		drive.power_off()
		_watch(null)
		_tv = null
	_skip_home = false


func _look() -> void:
	if _look_tick <= 0:
		_look_tick = LOOK_TICKS
		var tv := RobEye.pick_tv(rig("EyesAnchor"), self)
		var sys := RobEye.shown_system(tv)
		if tv != _tv or sys != _sys:
			print("[ROB] %s sees %s showing %s" % [name, tv.name if tv != null else "no set",
				sys.systemid if sys != null else "nothing"])
			decoder.reset()
		_tv = tv
		_watch(sys)
	_look_tick -= 1
	if _lib == null or not is_instance_valid(_lib):
		_aim = false
		return
	for v: float in RobEye.frames_for(_lib):
		var c := decoder.feed(v)
		if c != RobDecoder.NONE:
			print("[ROB] %s read %s off %s" % [name, RobDecoder.command_name(c), _sys.systemid if _sys else "?"])
			_last_read = c
			_last_read_frame = Engine.get_physics_frames()
			_reads += 1
			drive.command(c)
	_aim = decoder.is_aim_stream()


## Watch `sys`'s frames (null: none).
func _watch(sys: RetroSystem) -> void:
	var lib: Object = sys.get_libretro_node() if sys != null and is_instance_valid(sys) else null
	if lib == _lib:
		_sys = sys
		# Idempotent, and a core that was restarted has a new video handler that
		# is not watching yet.
		if _lib != null and is_instance_valid(_lib):
			_lib.call("SetFrameLumaWatch", true)
		return
	if _lib != null and is_instance_valid(_lib):
		RobEye.unclaim(_lib, self)
	_sys = sys
	_lib = lib
	if _lib != null:
		if not _lib.has_method("TakeFrameLuma"):
			push_warning("[ROB] this libretro-godot has no frame-luma watch: R.O.B. cannot read the screen")
			_lib = null
			return
		RobEye.claim(_lib, self)


func _update_led(delta: float) -> void:
	_blink_t = fmod(_blink_t + delta, 1.0 / BLINK_HZ)
	var lit := _running and (drive.led_on or (_aim and _blink_t < 0.5 / BLINK_HZ))
	if _led_glow != null and _led_glow.visible != lit:
		_led_glow.visible = lit
		_light_model_led(lit)


## A model's own LED dome (its ROB_LED surfaces, the xenu.rob mod's head) glows
## too: the stand-in's glow sphere sits inside that dome and does not show.
func _light_model_led(lit: bool) -> void:
	var head := rig("Head")
	if head == null:
		return
	for n: Node in head.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.visible:
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if m == null or m.resource_name != "ROB_LED":
				continue
			if not lit:
				mi.set_surface_override_material(i, null)
				continue
			var glow := m.duplicate() as StandardMaterial3D
			glow.emission_enabled = true
			glow.emission = Color(1.0, 0.1, 0.08)
			glow.emission_energy_multiplier = 3.0
			mi.set_surface_override_material(i, glow)


## Where the body stands on the spine: the motor's place (drive.lift_drop), but no
## lower than what the hands have come down on. The gyro hands over a gyro standing
## on a seat stop on its disc (RobGyro.CLAW_FLOOR over its point, their claws down
## its tube), and the motor's clutch slips for the rest of the move: the stop the
## drive counts goes on, so the next UP first takes that slack back. Before, the
## hands went on down through the gyro (a stop too low at the holder they stood in
## its disc, closed on nothing and knocked it off as they opened).
var _lift_shown := 0.0
var _lift_held := false
var _lift_settle := 0
var _unfit := 0
const UNFIT_TICKS := 12


func _step_lift(delta: float) -> bool:
	# A loaded robot stands where it was saved until its pieces are back under it.
	if _lift_settle > 0:
		_lift_settle -= 1
		return false
	# Nothing to do while the body stands where the motor is and the motor is at its stop.
	if not _lift_held and is_equal_approx(_lift_shown, drive.lift_drop) and is_equal_approx(drive.lift_drop, drive.lift_target_drop()):
		return false
	var floor_drop := _lift_floor()
	var want := minf(drive.lift_drop, floor_drop)
	var held := floor_drop < drive.lift_drop - 0.0005
	if held != _lift_held:
		_lift_held = held
		if held:
			print("[ROB] %s: the hands have come down on something; the lift stops %.1f mm short of stop %d" % [name,
				(drive.lift_target_drop() - floor_drop) * 1000.0, drive.lift_index])
	if is_equal_approx(want, _lift_shown):
		return false
	_lift_shown = move_toward(_lift_shown, want, RobDrive.LIFT_SPEED * 2.0 * delta)
	return true


## How far down the lift may stand: INF with nothing under the hands. With the gyro
## hands on, what is on their own axis (18 mm across) stops them:
##   a gyro standing on a seat: their undersides on its disc, or, carrying another
##     gyro, that one's point on its top;
##   the gyro they hold, once it rests on a seat: their undersides on its disc;
##   an empty cup (the spinner's stands in their way from stop 3 down): their
##     undersides on its rim. Carrying a gyro, the gyro comes down on the seat first.
func _lift_floor() -> float:
	if hand_kind() != "gyro":
		return INF
	var mid := hold_xform().origin
	var held := held_piece() as RobGyro
	var carrying := held != null and not held.is_resting()
	var limit := INF
	for n: Node in get_tree().get_nodes_in_group(RobPiece.GROUP):
		var p := n as RobPiece
		if p == null or RobPiece.player_holds(p) or p.has_meta(&"rob_picture"):
			continue
		var floors: Array[Vector3] = []
		var g := p as RobGyro
		if g != null and g == held and held.is_resting():
			floors.append(g.global_position + Vector3.UP * RobGyro.CLAW_FLOOR)
		elif g != null and g.mode == RobPiece.SEATED:
			floors.append(g.global_position + Vector3.UP * ((RobGyro.TOP + RobGyro.GRIP) if carrying else RobGyro.CLAW_FLOOR))
		elif p.seat_kind() == "gyro" and not carrying:
			for seat: String in p.seat_names():
				if p.occupant(seat) == null and not (held != null and held.rests_on(p, seat)):
					floors.append(p.seat_xform(seat).origin + Vector3.UP * (RobGyro.SEAT_RIM + RobGyro.HAND_UNDER))
		for f: Vector3 in floors:
			if Vector2(f.x - mid.x, f.z - mid.z).length() > GRIP_ACROSS * 1.5:
				continue
			if mid.y < f.y - 0.0005:
				continue  # already under it (turned in low, or it was set down round them)
			limit = minf(limit, _lift_shown + (mid.y - f.y))
	return limit


## Where the motors are, on the rig: the turntable about +Y, the shoulders down the
## spine, both arms' bars about their shoulders by the same angle and each hand back
## by minus it (the parallelogram keeps the hands' heading).
func _apply_pose() -> void:
	# A pose SET (a save, the first frame, a test): the body is where the motor is.
	_lift_shown = drive.lift_drop
	_show_pose()


func _show_pose() -> void:
	var turn := rig("TurnPivot")
	if turn == null:
		return
	turn.rotation = Vector3(0, deg_to_rad(drive.turn_deg), 0)
	var lift := rig("LiftPivot")
	var rest := RobPrim.rest_xform(RobGeometry.ROB, "LiftPivot").origin - RobPrim.rest_xform(RobGeometry.ROB, "TurnPivot").origin
	lift.position = rest - Vector3(0, _lift_shown, 0)
	var a := deg_to_rad(drive.arm_deg)
	for side: Array in [["L", 1.0], ["R", -1.0]]:
		var s: float = side[1]
		rig("ArmBar%sPivot" % side[0]).rotation = Vector3(0, s * a, 0)
		rig("ArmLink%sPivot" % side[0]).rotation = Vector3(0, s * a, 0)
		rig("Hand%sPivot" % side[0]).rotation = Vector3(0, -s * a, 0)
	_update_cord()


# ── Hands ──────────────────────────────────────────────────────────────────────

func hand_on(side: String) -> RobHandAttachment:
	var h: Variant = _hands.get(side)
	return h as RobHandAttachment if h != null and is_instance_valid(h) else null


func attach_hand(att: RobHandAttachment, side: String) -> void:
	_hands[side] = att
	print("[ROB] %s: %s %s hand fitted" % [name, att.kind, side])


func detach_hand(att: RobHandAttachment) -> void:
	for side: String in _hands:
		if _hands[side] == att:
			_hands[side] = null
			print("[ROB] %s: %s %s hand taken off" % [name, att.kind, side])


## "gyro" or "block" when both hands wear that kind, else "" (bare, or a pair that
## does not match: nothing is gripped).
func hand_kind() -> String:
	var l := hand_on("l")
	var r := hand_on("r")
	if l == null or r == null or l.kind != r.kind:
		return ""
	return l.kind


## A carried block holds the pads apart. Empty hands close to the attachment stop.
func arm_stop_deg() -> float:
	if held_piece() is RobBlock:
		return BLOCK_GRIP_DEG
	var stop := 0.0
	for side: String in ["l", "r"]:
		var h := hand_on(side)
		if h != null:
			stop = maxf(stop, h.arm_stop_deg())
	return stop


## Where a held piece's GripAnchor is: between the two attachments' claws (or
## pads), upright, turned with the body.
func hold_xform() -> Transform3D:
	var l := hand_on("l")
	var r := hand_on("r")
	var mid: Vector3
	if l != null and r != null:
		mid = (l.claw_global() + r.claw_global()) * 0.5
	else:
		mid = (grip_anchor("l").global_position + grip_anchor("r").global_position) * 0.5
	var yaw := rig("TurnPivot").global_basis.get_euler().y
	return Transform3D(Basis(Vector3.UP, yaw), mid)


func held_piece() -> RobPiece:
	return _held if _held != null and is_instance_valid(_held) else null


## A save put `piece` back in the hands.
func adopt_held(piece: RobPiece) -> void:
	_held = piece
	if piece is RobBlock:
		drive.arm_stop_deg = BLOCK_GRIP_DEG
		drive.arm_deg = BLOCK_GRIP_DEG
		_show_pose()
	_was_closed = true


func forget_held(piece: RobPiece) -> void:
	if _held == piece:
		_held = null


func _update_hands(contact: RobPiece) -> void:
	drive.arm_stop_deg = BLOCK_GRIP_DEG if contact != null else arm_stop_deg()
	var closed := not drive.arms_open and drive.arm_deg <= drive.arm_stop_deg + 0.5
	if _held != null and (not is_instance_valid(_held) or _held.held_by() != self):
		_held = null
	# A hand attachment pulled off (or swapped for the other kind) while they hold
	# something: bare hands hold nothing, it drops. It stayed between them.
	# (After UNFIT_TICKS: a loaded room puts the held piece back before the hands.)
	if _held != null and hand_kind() != _held.grip_kind():
		_unfit += 1
		if _unfit >= UNFIT_TICKS:
			var dropped := _held
			_held = null
			print("[ROB] %s: its hands no longer fit %s; it lets go" % [name, dropped.name])
			dropped.rob_release(self)
	else:
		_unfit = 0
	if _held == null:
		# Only as the arms finish closing: closed hands lowered onto a piece do not
		# take it (they come down on its top).
		if closed and not _was_closed:
			var kind := hand_kind()
			var piece := contact
			if kind == "gyro":
				piece = _find_grippable(kind)
			if piece != null:
				_held = piece
				piece.rob_take(self)
				print("[ROB] %s took %s" % [name, piece.name])
			else:
				print("[ROB] %s closed on nothing (%s hands)" % [name, kind if not kind.is_empty() else "bare"])
	elif drive.arm_deg > drive.arm_stop_deg + (0.0 if _held is RobBlock else 1.5):
		var p := _held
		_held = null
		print("[ROB] %s let go of %s" % [name, p.name])
		p.rob_release(self)
	_was_closed = closed


# ── Knocking things over ───────────────────────────────────────────────────────
# The hands, the hand attachments and whatever the hands carry move through the
# room as the motors run: each tick they move, their shapes are swept against the
# loose objects' layer, and a seated piece they meet is knocked off with everything
# standing on it (RobPiece.knock), a loose one pushed. So turning low into a stack
# sweeps its top off, as on the hardware: lift, then turn, then lower. Not swept:
# the robot itself, what it keys and wears, what it carries, and the piece the
# hands are closing round. The arms' bars and the body's pods are not swept
# (ESTIMATE: the model's own check finds a pod meeting a seated gyro only when the
# robot turns to the neighboring slot low down, README "Turning at a low lift").

## How fast a knocked piece leaves, per m/s of the hand that hit it (it is light).
const KNOCK_GAIN := 1.4
const KNOCK_MIN := 0.08
## Every swept shape is shrunk this much all round, so things resting against each
## other (a block taken off the one it sat on, a hand built to clear a seat) are not
## hits: only a real overlap is.
const SWEEP_INSET := 0.0015

var _sweep_last: Dictionary = {}


## [shape, global transform, key] for everything that moves with the hands.
func _sweep_shapes() -> Array:
	var out: Array = []
	for tag: String in ["L", "R"]:
		var hand := rig("Hand%s" % tag)
		var a := RobPrim.aabb_of(RobGeometry.ROB, "Hand%s" % tag)
		if hand == null:
			continue
		var box := BoxShape3D.new()
		box.size = a.size
		out.append([_shrunk(box), hand.global_transform * Transform3D(Basis.IDENTITY, a.get_center()), "hand" + tag])
	var movers: Array[RobPiece] = []
	for side: String in ["l", "r"]:
		if hand_on(side) != null:
			movers.append(hand_on(side))
	if held_piece() != null:
		movers.append_array(held_piece().stack_above())
	for p: RobPiece in movers:
		for c: Node in p.get_children():
			var col := c as CollisionShape3D
			if col != null and col.shape != null:
				# Use the current pivot, before the attachment follower runs.
				# A 1.5 mm inset would erase the bottom edge of the pad on
				# shallow side hits. Centered pickups are filtered in _sweep.
				var block_hand := p is RobHandAttachment and (p as RobHandAttachment).kind == "block"
				var pose := p.target_xform() if block_hand else p.global_transform
				var shape := col.shape if block_hand else _shrunk(col.shape)
				out.append([shape, pose * col.transform, "%d/%s" % [p.get_instance_id(), col.name]])
	return out


## `shape` made SWEEP_INSET smaller all round (boxes and cylinders; anything else as
## it is).
static func _shrunk(shape: Shape3D) -> Shape3D:
	if shape is BoxShape3D:
		var b := BoxShape3D.new()
		b.size = ((shape as BoxShape3D).size - Vector3.ONE * SWEEP_INSET * 2.0).max(Vector3.ONE * 0.0005)
		return b
	if shape is CylinderShape3D:
		var c := CylinderShape3D.new()
		c.radius = maxf((shape as CylinderShape3D).radius - SWEEP_INSET, 0.0005)
		c.height = maxf((shape as CylinderShape3D).height - SWEEP_INSET * 2.0, 0.0005)
		return c
	return shape


## Everything the sweep must pass through: the robot, what it keys, wears and carries.
func _sweep_exclude() -> Array[RID]:
	var out: Array[RID] = [get_rid()]
	for n: Node in get_tree().get_nodes_in_group(RobPiece.GROUP):
		var p := n as RobPiece
		if p != null and p.host() == self:
			out.append(p.get_rid())
	if held_piece() != null:
		for p: RobPiece in held_piece().stack_above():
			out.append(p.get_rid())
	return out


func _sweep(delta: float) -> void:
	var world := get_world_3d()
	if world == null or world.direct_space_state == null or delta <= 0.0:
		return
	var space := world.direct_space_state
	var exclude := _sweep_exclude()
	var mid := hold_xform().origin
	var seen := {}
	for s: Array in _sweep_shapes():
		var xf := s[1] as Transform3D
		var key := str(s[2])
		var last: Vector3 = _sweep_last.get(key, xf.origin)
		_sweep_last[key] = xf.origin
		var velocity := (xf.origin - last) / delta
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = s[0] as Shape3D
		q.transform = xf
		q.collision_mask = 1 << 2
		q.exclude = exclude
		for hit: Dictionary in space.intersect_shape(q, 8):
			var p := hit.get("collider") as RobPiece
			if p == null or seen.has(p) or RobPiece.player_holds(p):
				continue
			# The piece the hands are round is not knocked, whatever their height on it:
			# they came down (or closed, or opened) along its own axis. Closed a stop too
			# high over a gyro in the holder, the claws nicked its top and knocked it out
			# of its cup; opened a stop too low they did the same. Swept in from the side,
			# the hands' middle is far off its axis when they first meet it.
			var g := p.anchor_global("GripAnchor") if not p.grip_kind().is_empty() else Vector3.INF
			if g != Vector3.INF and Vector2(g.x - mid.x, g.z - mid.z).length() <= GRIP_ACROSS * 1.5:
				continue
			seen[p] = true
			var push := velocity * KNOCK_GAIN
			push.y = maxf(push.y, 0.0)
			if push.length() < KNOCK_MIN:
				push = (p.global_position - xf.origin).normalized() * KNOCK_MIN
			if p.mode == RobPiece.SEATED:
				print("[ROB] %s: %s hit %s" % [name, key, p.name])
				p.knock(push)
			elif p.mode == RobPiece.FREE:
				p.sleeping = false
				p.linear_velocity += push


func _find_grippable(kind: String) -> RobPiece:
	var mid := hold_xform().origin
	var best: RobPiece = null
	var best_d := INF
	for n: Node in get_tree().get_nodes_in_group(RobPiece.GROUP):
		var p := n as RobPiece
		if p == null or p.grip_kind() != kind or not p.can_be_taken():
			continue
		var g := p.anchor_global("GripAnchor")
		var across := Vector2(g.x - mid.x, g.z - mid.z).length()
		var updown := absf(g.y - mid.y)
		if across <= GRIP_ACROSS and updown <= GRIP_UPDOWN and across + updown < best_d:
			best_d = across + updown
			best = p
	return best


# ── Saving ─────────────────────────────────────────────────────────────────────

## Before _ready (ScenePersistence): which robot it is.
func apply_identity(data: Dictionary) -> void:
	variant = str(data.get("variant", "nes"))


func save_fields() -> Dictionary:
	var out := {"variant": variant, "turn": drive.turn_index, "lift": drive.lift_index,
		"arms_open": drive.arms_open, "led": drive.led_on}
	# Stopped short of its stop on something under the hands: where the body stands.
	if _lift_held:
		out["lift_at"] = _lift_shown
	return out


## After the room is back: the motors where they were, no trip home on the switch.
func restore_fields(rec: Dictionary) -> void:
	drive.set_pose(int(rec.get("turn", RobDrive.CENTER)), int(rec.get("lift", 0)),
		bool(rec.get("arms_open", true)), bool(rec.get("led", false)))
	_skip_home = true
	_skip_home_until = Engine.get_physics_frames() + SKIP_HOME_FRAMES
	_apply_pose()
	if rec.has("lift_at"):
		# It had stopped on something: stand there again, and wait for the pieces to
		# be back under the hands before the lift is let down.
		_lift_shown = clampf(float(rec["lift_at"]), 0.0, drive.lift_drop)
		_lift_held = true
		_lift_settle = 30
		_show_pose()
