## ColecoRoller -- the ColecoVision's Roller Controller: a trackball for both players' ports at once.
##
## Its cord splits to both ports: #1 to port 1, which gets the ball's sideways roll and the left pair of buttons, and #2
## to port 2, its forward roll and the right pair. The console's own hand controllers plug into the sockets under its
## wells, #1's left and #2's right, and come through as if they were in the ports. All of a port's senders end in
## one frame there (filter_port_input).
##
## The switch: ROLLER, the ball as a ball; JOYSTICK, as player 1's stick; CARTRIDGE, which its manual does not explain,
## here leaves the ball out. The real one also needs its own power; that is not asked for here.
##
## A model: `Socket1Anchor`, `Socket2Anchor` and `Well1Anchor`, `Well2Anchor`, by those names.
class_name ColecoRoller
extends ConsoleController

const SNAP_ZONE := "res://addons/godot-xr-tools/objects/snap_zone.tscn"
const ROLLER := 0
const CARTRIDGE := 1
const JOYSTICK := 2
const IDLE := {"btn": 0, "alx": 0, "aly": 0, "arx": 0, "ary": 0}

var _second: SecondLead = null
var _sockets: Array[XRToolsSnapZone] = []
var _plugs: Array[Node3D] = [null, null]
## The port each socket's pad is on, or -1.
var _on: Array[int] = [-1, -1]
## What each port's pad last sent, and this one's own part of it.
var _pad_frames := [IDLE, IDLE]
var _own_frames := [IDLE, IDLE]
var _sending := false
var _filtering: RetroSystem = null
var _leaving := false


func _ready() -> void:
	super._ready()
	var out := _cable_attach_point.position
	_second = SecondLead.on(self, out + Vector3(0.012, 0.0, 0.0), cable_length, _dress_second)
	for i in 2:
		var anchor := _part("Socket%dAnchor" % (i + 1))
		var well := _part("Well%dAnchor" % (i + 1))
		if anchor == null or well == null:
			push_warning("[ColecoRoller] the model has no socket or well %d" % (i + 1))
			continue
		var zone := _zone("PadSocket%d" % (i + 1), 0.03)
		zone.snap_require = "controller_plug"
		zone.snap_filter = _takes_pad
		zone.position = _frame_of(anchor).origin
		# The socket faces its well; a zone's +Z comes out of it.
		zone.basis = Basis(Vector3.UP, PI * (-0.5 if i == 0 else 0.5))
		zone.has_picked_up.connect(_on_pad_in.bind(i))
		zone.has_dropped.connect(_on_pad_out.bind(i))
		_sockets.append(zone)
		var rest := _zone("PadWell%d" % (i + 1), 0.08)
		rest.snap_require = ColecoWheel.PAD_GROUP
		rest.add_to_group(ScenePersistence.MOD_ZONE_GROUP)
		rest.position = _frame_of(well).origin + Vector3.UP * ColecoWheel.PAD_MID * MM


func _zone(called: String, reach: float) -> XRToolsSnapZone:
	var zone := (load(SNAP_ZONE) as PackedScene).instantiate() as XRToolsSnapZone
	zone.name = called
	zone.grab_distance = reach
	add_child(zone)
	return zone


func _dress_second(plug: ControllerPlug, rope: VerletRope) -> void:
	rope.rope_color = CORD
	if plug_mesh_path.is_empty():
		var shape := C1351Mouse.plug_shape()
		plug.set_plug_shape(shape["mesh"], shape["exit"])
	else:
		plug.set_plug_mesh(plug_mesh_path)


func _add_cable_to_scene() -> void:
	super._add_cable_to_scene()
	_second.spawn()


# ── The switch ────────────────────────────────────────────────────────────────

func mode() -> int:
	return roundi(float(switches.get("Switch", 0.0)) * 2.0)


func ball_reads_as_ball() -> bool:
	return mode() == ROLLER


func _ways(speed: Vector2) -> int:
	return super._ways(speed) if mode() == JOYSTICK else 0


# ── The leads ─────────────────────────────────────────────────────────────────

func second_system() -> RetroSystem:
	return _second.system()


func second_port() -> int:
	return _second.port()


func second_plug() -> ControllerPlug:
	return _second.plug


func restore_second_lead(system: RetroSystem, port_index: int) -> void:
	_second.restore(system, port_index)


## The console port lead `i` is in, when it is in the console lead #1 is in, or -1.
func port_of_lead(i: int) -> int:
	if not is_instance_valid(_connected_system):
		return -1
	if i == 0:
		return _port_index
	return second_port() if second_system() == _connected_system else -1


## Heard for either plug.
func on_plugged_in(system: RetroSystem, port_index: int) -> void:
	_second.seen_in(system)
	if system.cabinet_port_of_plug(_cable_plug) == port_index:
		super.on_plugged_in(system, port_index)
	_rewire()


func on_unplugged() -> void:
	if _leaving:
		return
	_second.seen_out()
	if _cable_plug != null and not _cable_plug.is_plugged_in() and is_instance_valid(_connected_system):
		_unwire()
		super.on_unplugged()
	_rewire()


## Sort out anew which pad is on which port.
func _rewire() -> void:
	_unwire()
	if not is_instance_valid(_connected_system):
		return
	_filtering = _connected_system
	for i in 2:
		var port := port_of_lead(i)
		if port < 0:
			continue
		_filtering.controller_ports().set_input_filter(port, self)
		if is_instance_valid(_plugs[i]) and _plugs[i].has_method("on_plugged_in"):
			_on[i] = port
			print("[ColecoRoller] the pad in socket %d is on port %d" % [i + 1, port + 1])
			_plugs[i].call("on_plugged_in", _filtering, port)


func _unwire() -> void:
	for i in 2:
		if _on[i] >= 0 and is_instance_valid(_plugs[i]):
			_plugs[i].call("on_unplugged")
		_on[i] = -1
	if is_instance_valid(_filtering):
		for port in 2:
			_filtering.controller_ports().clear_input_filter(port, self)
			var lib: Variant = _filtering.get_libretro_node()
			if lib != null:
				lib.SetJoypadState(port, 0, 0, 0, 0, 0)
	_filtering = null
	_pad_frames = [IDLE, IDLE]
	_own_frames = [IDLE, IDLE]


# ── The hand controllers ──────────────────────────────────────────────────────

func _takes_pad(obj: Node3D) -> bool:
	var pad := SystemPorts.controller_of(obj)
	if pad == null or pad == self or pad is ColecoRoller or pad is FourPlayerAdapter or pad is RetroMultitap:
		return false
	var fits := Connectors.of(obj)
	return fits.is_empty() or fits == str(Connectors.CONTROLLER_PORTS.get(systemid, ""))


func _on_pad_in(plug: Node3D, i: int) -> void:
	_plugs[i] = plug
	print("[ColecoRoller] %s in socket %d" % [plug.name, i + 1])
	_rewire()


func _on_pad_out(i: int) -> void:
	print("[ColecoRoller] socket %d emptied" % (i + 1))
	_unwire()
	_plugs[i] = null
	_rewire()


## The pad in a socket, or null.
func pad_in(i: int) -> Node3D:
	return SystemPorts.controller_of(_plugs[i])


## Seat a saved one, once its cord exists (made a frame after it spawns).
func restore_pad(i: int, pad: Node, tries := 8) -> void:
	if not is_instance_valid(pad) or i >= _sockets.size():
		return
	var plug := pad.call("get_plug") as Node3D if pad.has_method("get_plug") else null
	if plug != null and plug.is_inside_tree():
		if not is_instance_valid(_sockets[i].picked_up_object):
			_sockets[i].pick_up_object(plug)
	elif tries > 0:
		restore_pad.call_deferred(i, pad, tries - 1)
	else:
		push_warning("[ColecoRoller] the cord of the pad in socket %d never appeared; left out" % (i + 1))


# ── To the core ───────────────────────────────────────────────────────────────

## One frame a port: this one's own part and its pad's, whichever of them is sending.
func filter_port_input(port: int, pad: Dictionary) -> Dictionary:
	if port < 0 or port > 1:
		return pad
	(_own_frames if _sending else _pad_frames)[port] = pad.duplicate()
	return DesktopPadService.merge(_own_frames[port], _pad_frames[port])


## Each lead's buttons and half of the ball, to the port that lead is in.
func _deliver_joypad(pad: Dictionary) -> void:
	var btn := int(pad["btn"])
	last_sent = {"btn": btn & RETROPAD, "btn2": ((btn >> 16) & 1) << _B | ((btn >> 17) & 1) << _A}
	var lib: Variant = _connected_system.get_libretro_node()
	var step := _pulses(get_process_delta_time())
	var mouse := Vector2i.ZERO
	var live := lib != null
	_sending = true
	for i in 2:
		var port := port_of_lead(i)
		if port < 0:
			continue
		var frame := IDLE.duplicate()
		frame["btn"] = last_sent["btn" if i == 0 else "btn2"]
		frame = _connected_system.filter_port_input(port, frame)
		if NetworkManager.netplay_route(_connected_system, port, frame):
			live = false
			continue
		# gearcoleco reads port 1's ball from the mouse's X and port 2's from its Y.
		mouse[port] = mouse_for(step[i])
		if lib != null:
			lib.SetJoypadState(port, frame["btn"], frame["alx"], frame["aly"], frame["arx"], frame["ary"])
	_sending = false
	last_sent["dx"] = mouse.x
	last_sent["dy"] = mouse.y
	if live and mouse != Vector2i.ZERO:
		lib.SetMouseState(0, mouse.x, mouse.y, 0)


func _exit_tree() -> void:
	_leaving = true
	_unwire()
	super._exit_tree()
	_second.release()
