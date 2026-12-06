## EyeToy — Sony's USB camera for the PlayStation 2 (SLEH-00031), as a primitive.
##
## A black head with the console's ridged sides on a wedge stand, the lens and its
## focus ring in the middle of the head's narrow front, a round plate at the back
## of the top, and its lead out of the back. The head tilts on the stand (the
## trigger on the head, VRHinge), and the lens films the room the way the head
## points (EyeToyEye, a CameraEye), so the game sees whoever stands in front of
## it. Its plug goes in one of the console's two front USB sockets; RetroSystem
## pins that socket's core option to "eyetoy" (ForcedCoreOptions.eyetoy), and the
## core asks the frontend for the picture through the libretro camera interface.
##
## Sizes are Wikipedia's 44 x 53 x 89 mm (the head 53 wide; the stand's cheeks make
## it 58 here), the rest read off a
## photograph (the head's three slabs, the lens, the plate): ESTIMATES. The real
## camera's logos are left off. Its microphone is not modelled: neither core
## attaches one (the PS2 cores' EyeToy has no host audio device).
##
## It is not a controller. Its plug carries RETRO_DEVICE_NONE, which is how the
## console's ports know a USB plug that sends no input: the pad in the controller
## port of the same number keeps its libretro port (SystemPorts.usb_plug_at).
##
## Frame: +Y up, the origin under the middle of the stand, the lens looking along
## +Z, the lead leaving the back of the head (-Z).
class_name EyeToy
extends XRToolsPickable

## The lamp over the lens went on or off (the game started or stopped filming):
## a mod that dresses the camera lights its own lamp from this.
signal led_changed(lit: bool)

const GROUP := &"eye_toy"
const CABLE_SCENE := preload("res://Scenes/Objects/peripherals/toy_base_cable.tscn")
const LABEL := "EyeToy USB Camera"

## The head, in mm: 53 wide, 22 tall, 89 front to back. On its stand the whole
## camera is 44 tall.
const HEAD_SIZE := Vector3(0.053, 0.022, 0.089)
## The tilt axle, across the middle of the head, carried by the stand's two
## cheeks. The head's middle is on it, so the whole camera stands 44 mm tall.
const PIVOT := Vector3(0, 0.033, -0.004)
## How far the head tilts, about its axle: up is negative (the lens's +Z toward
## +Y). The photograph shows it level; the range is an ESTIMATE.
const TILT_UP_DEG := -25.0
const TILT_DOWN_DEG := 15.0

const BODY_COLOR := Color(0.09, 0.09, 0.1)
const GROOVE_COLOR := Color(0.025, 0.025, 0.03)
const PLATE_COLOR := Color(0.16, 0.16, 0.18)
const RING_COLOR := Color(0.05, 0.05, 0.055)
const SCREW_COLOR := Color(0.55, 0.56, 0.6)
const LED_OFF := Color(0.08, 0.1, 0.16)
const LED_ON := Color(0.25, 0.55, 1.0)

## What its lead's plug fits, which the plug copies: a USB-A socket
## (SystemPorts.accepts_usb_plug).
var connector := Connectors.USB_A
## Copied by the plug (ControllerPlug.set_controller): a camera sends no input,
## so the console announces the pad on this port, not the plug.
var device_type := 0  # RETRO_DEVICE_NONE

## The PlayStation 2 its plug is in, or null.
var host: Node = null

var _cable: Node3D = null
var _plug: ControllerPlug = null
var _rope: VerletRope = null
var _head_pivot: Node3D = null
var _attach: Marker3D = null
var _eye: EyeToyEye = null
var _led_mat: StandardMaterial3D = null
var _led_lit := false
var _poll := 0


func _init() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	_build()
	super._ready()
	add_to_group("spawned")
	_cable = CABLE_SCENE.instantiate()
	_add_cable.call_deferred()


func label() -> String:
	return LABEL


# ── Body ─────────────────────────────────────────────────────────────────────

func _build() -> void:
	var body := _mat(BODY_COLOR, 0.35)
	var groove := _mat(GROOVE_COLOR, 0.6)
	# The stand: a flat foot, a post, and a yoke whose two cheeks carry the head
	# on its axle, clear of the post however it is tilted (the head's underside
	# comes 13 mm below the axle over the post at its steepest).
	_box(self, "StandFoot", Vector3(0.05, 0.004, 0.07), Vector3(0, 0.002, 0.0), body)
	_box(self, "StandPost", Vector3(0.026, 0.012, 0.016), Vector3(0, 0.010, PIVOT.z), body)
	_box(self, "StandYoke", Vector3(0.058, 0.003, 0.016), Vector3(0, 0.0175, PIVOT.z), body)
	for side in [-1.0, 1.0]:
		var x: float = side * (HEAD_SIZE.x * 0.5 + 0.0005 + 0.001)
		_box(self, "StandCheek%s" % ("L" if side < 0 else "R"), Vector3(0.002, 0.022, 0.016),
			Vector3(x, 0.026, PIVOT.z), body)
		var cap := CylinderMesh.new()
		cap.top_radius = 0.004
		cap.bottom_radius = 0.004
		cap.height = 0.0012
		_mesh(self, "AxleCap%s" % ("L" if side < 0 else "R"), cap,
			Vector3(x + side * 0.0016, PIVOT.y, PIVOT.z), body, Basis(Vector3.BACK, PI * 0.5))

	_head_pivot = Node3D.new()
	_head_pivot.name = "HeadPivot"
	_head_pivot.position = PIVOT
	add_child(_head_pivot)
	var h := HEAD_SIZE
	# The head's middle on its axle.
	var mid := Vector3.ZERO
	var head := Node3D.new()
	head.name = "Head"
	head.position = mid
	_head_pivot.add_child(head)
	# Three slabs and the two grooves between them, the grooves 1.5 mm in on
	# every side but the back, as the console's own vents are.
	var bottom := 0.007
	var cut := 0.002
	var middle := h.y - 2.0 * bottom - 2.0 * cut
	var inset := 0.0015
	var y := -h.y * 0.5
	for part in [["SlabBottom", bottom, false], ["Groove1", cut, true], ["SlabMiddle", middle, false],
			["Groove2", cut, true], ["SlabTop", bottom, false]]:
		var t := float(part[1])
		var in_groove := bool(part[2])
		var size := Vector3(h.x - (2.0 * inset if in_groove else 0.0), t, h.z - (inset if in_groove else 0.0))
		var at := Vector3(0, y + t * 0.5, (-inset * 0.5) if in_groove else 0.0)
		_box(head, str(part[0]), size, at, groove if in_groove else body)
		y += t
	# The round plate at the back of the top: the real one carries the name.
	var plate := CylinderMesh.new()
	plate.top_radius = 0.021
	plate.bottom_radius = 0.021
	plate.height = 0.0012
	plate.radial_segments = 40
	_mesh(head, "TopPlate", plate, Vector3(0, h.y * 0.5 + 0.0006, -h.z * 0.5 + 0.024), _mat(PLATE_COLOR, 0.3))

	# The lens: a barrel out of the middle of the front, its knurled focus ring,
	# and the dark glass at its end, all along +Z.
	var front := h.z * 0.5
	var along_z := Basis(Vector3.RIGHT, PI * 0.5)
	var barrel := CylinderMesh.new()
	barrel.top_radius = 0.0085
	barrel.bottom_radius = 0.0085
	barrel.height = 0.006
	_mesh(head, "LensBarrel", barrel, Vector3(0, 0, front + 0.003), body, along_z)
	var ring := CylinderMesh.new()
	ring.top_radius = 0.0105
	ring.bottom_radius = 0.0105
	ring.height = 0.008
	ring.radial_segments = 18  # the knurling, as facets
	_mesh(head, "FocusRing", ring, Vector3(0, 0, front + 0.010), _mat(RING_COLOR, 0.7), along_z)
	var glass := CylinderMesh.new()
	glass.top_radius = 0.0062
	glass.bottom_radius = 0.0062
	glass.height = 0.0006
	# Its back face on the ring's front, never in that plane: a glass disc whose
	# front lay on the ring's front face z-fought with it.
	var glass_mat := _mat(Color(0.01, 0.012, 0.02), 0.05)
	glass_mat.metallic_specular = 0.9
	_mesh(head, "LensGlass", glass, Vector3(0, 0, front + 0.0143), glass_mat, along_z)
	# A screw either side of the lens.
	for side in [-1.0, 1.0]:
		var screw := CylinderMesh.new()
		screw.top_radius = 0.0018
		screw.bottom_radius = 0.0018
		screw.height = 0.0006
		var screw_mat := _mat(SCREW_COLOR, 0.35)
		screw_mat.metallic = 0.8
		_mesh(head, "Screw%s" % ("L" if side < 0 else "R"), screw,
			Vector3(side * 0.019, 0.0, front + 0.0003), screw_mat, along_z)
	# The light, over the lens: on while the game has the camera running.
	var led := CylinderMesh.new()
	led.top_radius = 0.0016
	led.bottom_radius = 0.0016
	led.height = 0.0008
	_led_mat = _mat(LED_OFF, 0.2)
	_led_mat.emission = LED_ON
	_led_mat.emission_energy_multiplier = 2.0
	_mesh(head, "Led", led, Vector3(0.016, 0.0072, front + 0.0004), _led_mat, along_z)

	# The camera: at the glass, looking out of it (EyeToyEye sets its own basis).
	_eye = EyeToyEye.new()
	_eye.name = "LensEye"
	_eye.position = mid + Vector3(0, 0, front + 0.0150)
	_head_pivot.add_child(_eye)

	# The lead leaves the back of the head, along -Z.
	_attach = Marker3D.new()
	_attach.name = "CableAttachPoint"
	_attach.position = mid + Vector3(0, 0, -front)
	_head_pivot.add_child(_attach)

	# One box for the whole camera, to be held and to rest on, and the box the
	# desktop pointer aims at.
	var whole := Vector3(0.058, 0.044, 0.089)
	var whole_at := Vector3(0, 0.022, PIVOT.z)
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null:
		var box := BoxShape3D.new()
		box.size = whole
		col.shape = box
		col.position = whole_at
	var aim := get_node_or_null("PointerArea/CollisionShape3D") as CollisionShape3D
	if aim != null:
		var aimed := BoxShape3D.new()
		aimed.size = whole + Vector3(0.004, 0.004, 0.004)
		aim.shape = aimed
		aim.position = whole_at

	_build_tilt(head)


## The head tilts on its stand: the trigger on the head latches it and the head
## follows the hand (VRHinge, which saves and syncs it as any control). The grip
## stays the camera's, to carry it.
func _build_tilt(head: Node3D) -> void:
	var hinge := VRHinge.new()
	hinge.name = "TiltGrab"
	hinge.target = _head_pivot
	hinge.min_deg = TILT_UP_DEG
	hinge.max_deg = TILT_DOWN_DEG
	hinge.engage_radius = 0.035
	hinge.box_engages = true
	hinge.state_log_name = "eyetoy tilt"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = HEAD_SIZE + Vector3(0.004, 0.004, 0.004)
	shape.shape = box
	hinge.add_child(shape)
	hinge.position = head.position
	_head_pivot.add_child(hinge)


func _box(parent: Node3D, node_name: String, size: Vector3, at: Vector3, mat: Material) -> void:
	var m := BoxMesh.new()
	m.size = size
	_mesh(parent, node_name, m, at, mat)


func _mesh(parent: Node3D, node_name: String, mesh: Mesh, at: Vector3, mat: Material,
		basis: Basis = Basis.IDENTITY) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.transform = Transform3D(basis, at)
	mi.material_override = mat
	parent.add_child(mi)


func _mat(color: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m


## The lens, for a probe or a suite.
func eye() -> EyeToyEye:
	return _eye


## How far the head is tilted on its stand, in degrees (up negative).
func tilt_degrees() -> float:
	return rad_to_deg(_head_pivot.rotation.x) if _head_pivot != null else 0.0


func set_tilt_degrees(deg: float) -> void:
	if _head_pivot != null:
		_head_pivot.rotation.x = deg_to_rad(clampf(deg, TILT_UP_DEG, TILT_DOWN_DEG))


# ── The lead ─────────────────────────────────────────────────────────────────

func _add_cable() -> void:
	if not is_inside_tree():
		return
	get_tree().current_scene.add_child(_cable)
	_cable.add_to_group("spawned")
	_plug = _cable.get_node("ControllerPlug") as ControllerPlug
	_rope = _cable.get_node("VerletRope") as VerletRope
	_plug.set_controller(self)
	_plug.add_collision_exception_with(self)
	_plug.global_position = _attach.global_position - _attach.global_transform.basis.z * 0.1
	_rope.start_node = _attach
	_rope.end_node = _plug
	_rope._init_points()


func get_plug() -> ControllerPlug:
	return _plug


## The lead, parented to the scene root, so the storage box frees it with the camera.
func cable_instance() -> Node3D:
	return _cable


func _exit_tree() -> void:
	if is_instance_valid(_cable):
		_cable.queue_free()
	super._exit_tree()


## The USB socket its plug is in (a snap zone on a RetroSystem), or null.
func _socket() -> XRToolsSnapZone:
	if not is_instance_valid(_plug):
		return null
	return _plug.get_picked_up_by() as XRToolsSnapZone


## The socket's name on its console ("UsbPort1"), or "" when it is not in one.
func socket_name() -> String:
	var z := _socket()
	return str(z.name) if z != null else ""


## Which of its host's USB sockets the plug is in, from 0, or -1.
func socket_index() -> int:
	var z := _socket()
	if z == null or host == null or not host.has_method("usb_socket_index"):
		return -1
	return int(host.call("usb_socket_index", z))


## Put the plug back in `system`'s socket after a save restore; retried, as the
## toy bases' is, since the lead is built a frame after the camera exists.
func restore_connection(system: Node, socket: String, tries_left: int = 8) -> void:
	if not is_instance_valid(system) or socket.is_empty() or not is_instance_valid(self):
		return
	var zone := system.get_node_or_null(socket) as XRToolsSnapZone
	if zone != null and is_instance_valid(_plug):
		zone.pick_up_object(_plug)
		return
	if tries_left > 0:
		restore_connection.call_deferred(system, socket, tries_left - 1)
	else:
		push_warning("[EyeToy] socket %s or the lead never appeared; left unplugged" % socket)


# ── The console ──────────────────────────────────────────────────────────────

func _physics_process(_delta: float) -> void:
	_poll -= 1
	if _poll > 0:
		return
	_poll = 10
	_follow_host()
	_show_led(_eye != null and _eye.is_filming())


## Which PlayStation 2 the plug is in. A change is told to the console it left
## and the one it reached, which pin their sockets' core option again.
func _follow_host() -> void:
	var z := _socket()
	var sys: Node = z.get_parent() if z != null else null
	if sys != null and str(sys.get("systemid")) != "ps2":
		sys = null
	if sys == host:
		return
	var was := host
	host = sys
	print("[EyeToy] %s" % ("plugged into %s, USB socket %d" % [sys.name, socket_index() + 1]
		if sys != null else "unplugged"))
	for s: Node in [was, sys]:
		if is_instance_valid(s) and s.has_method("refresh_eyetoy_option"):
			s.call("refresh_eyetoy_option")


func _show_led(lit: bool) -> void:
	if lit == _led_lit or _led_mat == null:
		return
	_led_lit = lit
	_led_mat.emission_enabled = lit
	_led_mat.albedo_color = LED_ON.darkened(0.3) if lit else LED_OFF
	print("[EyeToy] the game %s its camera" % ("is filming with" if lit else "stopped"))
	led_changed.emit(lit)


## Whether the lamp over the lens is lit (the game is filming).
func is_led_lit() -> bool:
	return _led_lit


## Whether this camera's lens is the one its console's core films with: a core
## has one camera interface, so with an EyeToy in each socket the lower socket's
## is the picture (both sockets still hold an EyeToy, to the game).
func feeds_camera() -> bool:
	if host == null:
		return false
	var mine := socket_index()
	if mine < 0:
		return false
	var on := sockets_on(host)
	return on.find(true) == mine


## One entry per USB socket of `system`: whether an EyeToy's plug is in it.
static func sockets_on(system: Node) -> Array[bool]:
	var out: Array[bool] = []
	if system == null or not system.is_inside_tree() or not system.has_method("usb_socket_count"):
		return out
	out.resize(int(system.call("usb_socket_count")))
	out.fill(false)
	for n: Node in system.get_tree().get_nodes_in_group(GROUP):
		var cam := n as EyeToy
		if cam == null or cam.host != system:
			continue
		var k := cam.socket_index()
		if k >= 0 and k < out.size():
			out[k] = true
	return out
