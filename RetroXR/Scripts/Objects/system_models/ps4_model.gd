## RetroSystemModelPs4 -- a primitive Sony PlayStation 4 (CUH-1000), at the sizes and marker places of
## RetroXR-models' sony/ps4/console: two slabs that lean back together, a gloss waist between them.
## The Slim (RetroSystemModelPs4Slim) and the Pro (RetroSystemModelPs4Pro) are this with cases of their own.
##
##   front   a slot-loading drive; USB-A sockets, which take a pad's lead. POWER and EJECT are touch
##           strips in the groove: they light up nothing and do not move.
##   back    HDMI OUT, picture and sound on one plug: the console has no other A/V socket. DIGITAL OUT
##           (OPTICAL) for the sound alone, which the Slim lacks. A C8 inlet (the Pro's a C18).
##   top     the light bar, blue as it starts and white while it runs.
##
## LAN and AUX (the PlayStation Camera's socket) are drawn only: the core has no use for either.
##
## What the core is told: PS4 Pro Mode by which console this is, and as many controllers as are on its
## sockets when a game starts (shadPS4 signs in a user for each, so one that is not there would be a
## second player to the game).
##
## The parts' names are the detailed model's (RetroSystemModelStandIn), which a mod puts in.
class_name RetroSystemModelPs4
extends RetroSystemModelStandIn

const HDMI_SCENE := "res://Scenes/Objects/cables/hdmi_port.tscn"
const OPTICAL_SCENE := "res://Scenes/Objects/cables/toslink_port.tscn"
## An HDMI plug's overmold stops 0.8 mm out of the panel (hdmi_port.tscn).
const HDMI_PROUD := 0.0008
const MAX_PADS := 4
## How far an AC inlet stands out of the face behind it, mm: as deep as its recess can be.
const INLET_PROUD := 8.0

const MATTE := Color8(38, 38, 40)
const GLOSS := Color8(10, 10, 12)
const LAMP_OFF := Color8(58, 60, 64)
const LAMP_START := Color(0.10, 0.30, 1.0)
const LAMP_ON := Color(0.92, 0.96, 1.0)
const LAMP_ENERGY := 1.6
## Seconds from the start's blue to white.
const LAMP_TURN := 2.5

## False in a mod's case, which models its own sockets: the game's are then not drawn over them.
var draws_sockets := true

var _lamp: StandardMaterial3D = null
var _lamp_turn: Tween = null


func _init() -> void:
	name = "Ps4"
	log_tag = "PS4"


# ── what differs between the three ───────────────────────────────────────────

## The console's own outline, mm: its size, and its body's box.
func _size() -> Vector3:
	return Vector3(275.0, 55.1, 305.0)


func _usb_anchors() -> Array[String]:
	return ["Usb1Anchor", "Usb2Anchor"]


func _lamp_part() -> String:
	return "Light_Bar"


func _is_pro() -> bool:
	return false


# ── the core ─────────────────────────────────────────────────────────────────

func get_forced_core_options() -> Dictionary:
	return {"shadps4_neo_mode": "enabled" if _is_pro() else "disabled", "shadps4_controllers": str(_pads())}


## Up to the last port that has a pad, 1 with none.
func _pads() -> int:
	var sys := get_parent() as RetroSystem
	var last := 1
	if sys != null and sys.controller_ports() != null:
		for i in MAX_PADS:
			if sys.port_holder(i) != null:
				last = i + 1
	return last


# ── the case ─────────────────────────────────────────────────────────────────

func _build_case() -> void:
	var shell := _new_shell()
	var matte := StandInSolids.paint(MATTE, 0.6)
	var gloss := StandInSolids.paint(GLOSS, 0.1)
	var lean := 30.3 / 53.0
	var s := StandInSolids.new()
	# The lower slab, let in round AC IN; the upper, let in along its row of ports. Each lies on its lid.
	var plan := _plan(275.0, 152.5, -122.2)
	var low := _notched(275.0, 152.5, -122.2, [[82.0, 110.8, -100.0]])
	_leaning(s, matte, plan, 2.1, 5.0, lean, 2.1)
	_leaning(s, matte, low, 5.0, 23.5, lean, 2.1)
	_leaning(s, matte, plan, 23.5, 23.9, lean, 2.1)
	s.box(gloss, Vector3(82.0, 5.0, -115.61), Vector3(110.8, 23.5, -95.0))
	var top := _notched(275.0, 152.5, -122.2, [[-10.6, 83.4, -100.0]])
	_leaning(s, matte, top, 33.0, 52.0, lean, 2.1)
	_leaning(s, matte, plan, 52.0, 55.1, lean, 2.1)
	s.box(gloss, Vector3(-10.6, 33.0, -141.11), Vector3(83.4, 52.0, -110.0))
	# The waist, and the USB sockets' panel 3 mm out of it.
	s.box(gloss, Vector3(-127.5, 23.9, -132.0), Vector3(127.5, 33.0, 128.67))
	s.box(gloss, Vector3(9.9, 23.9, 120.0), Vector3(59.0, 33.0, 132.1))
	# The hard disk's gloss cover, the upper slab's left part.
	_leaning(s, gloss, _plan(106.4, 152.6, -122.2, -84.4), 33.0, 55.15, lean, 2.1)
	# The groove's strip down the front; it stands on the strip's two ends and a long foot.
	_on_front(s, gloss, -31.5, -28.5, 3.3, 22.7, 0.1, lean)
	_on_front(s, gloss, -31.5, -28.5, 34.2, 54.0, 0.2, lean)
	s.box(gloss, Vector3(-31.0, 0.0, 120.0), Vector3(-29.0, 2.2, 136.0))
	s.box(gloss, Vector3(-31.0, 0.0, -118.0), Vector3(-29.0, 2.2, -108.0))
	s.box(gloss, Vector3(132.5, 0.0, -15.0), Vector3(135.5, 2.2, 45.0))
	_slot(s, Vector3(-52.5, 28.2, 128.67), 122.0)
	_front_usb(s, [Vector3(24.5, 28.56, 132.1), Vector3(47.49, 28.56, 132.1)])
	_lan(s, Vector3(24.45, 43.65, -141.11))
	_aux(s, Vector3(0.4, 41.9, -141.11))
	_ac_inlet(s, "c8", Vector3(96.4, 14.2, -123.61))
	s.commit(shell, "Console_Body")
	var bar := StandInSolids.new()
	bar.box(StandInSolids.paint(LAMP_OFF, 0.2), Vector3(-31.1, 54.6, -152.0), Vector3(-29.2, 55.35, 113.8))
	bar.commit(shell, "Light_Bar")
	for row: Array in [["DIGITAL OUT", 72.2, 35.4], ["HDMI OUT", 47.9, 35.4], ["LAN", 24.45, 35.4], ["AUX", 0.4, 35.4]]:
		_print(shell, row[0], Vector3(row[1], row[2], -141.2), 1.5)
	_markers(shell, {"AcInAnchor": Vector3(96.4, 14.2, -123.61), "AuxAnchor": Vector3(0.4, 41.9, -141.11), "DiscSlotAnchor": Vector3(-52.5, 28.2, 128.67),
		"EthernetAnchor": Vector3(24.45, 43.65, -141.11), "HdmiAnchor": Vector3(47.9, 42.8, -141.11), "OpticalAnchor": Vector3(72.2, 41.35, -141.11),
		"Usb1Anchor": Vector3(24.5, 28.56, 132.1), "Usb2Anchor": Vector3(47.49, 28.56, 132.1)})
	print("[%s] built" % log_tag)


func _new_shell() -> Node3D:
	var shell := Node3D.new()
	shell.name = "Shell"
	add_child(shell)
	return shell


static func _markers(shell: Node3D, at: Dictionary) -> void:
	for marker: String in at:
		StandInSolids.empty(shell, marker, at[marker])


## Light print on the back, read from behind.
static func _print(shell: Node3D, text: String, at: Vector3, height: float) -> void:
	StandInSolids.words(shell, text, at, height, Color8(120, 121, 126), Basis(Vector3.UP, PI))


## An outline seen from above, (x, z), `width` across about `middle`, its corners rounded `r`.
static func _plan(width: float, front: float, back: float, middle := 0.0, r := 0.0) -> PackedVector2Array:
	return ConnectorShapes.rrect(width, front - back, r, 4 if r > 0.0 else 0, Vector2(middle, (front + back) * 0.5))


## The same with bites out of the back, each [x0, x1, the z it goes in to], from -X to +X.
static func _notched(width: float, front: float, back: float, bites: Array) -> PackedVector2Array:
	var w := width * 0.5
	var out := PackedVector2Array([Vector2(-w, front), Vector2(-w, back)])
	for bite: Array in bites:
		out.append_array([Vector2(bite[0], back), Vector2(bite[0], bite[2]), Vector2(bite[1], bite[2]), Vector2(bite[1], back)])
	out.append_array([Vector2(w, back), Vector2(w, front)])
	return out


## A slab from y0 to y1 of an outline given at height `foot`, going back `lean` for every millimeter up.
static func _leaning(s: StandInSolids, mat: Material, outline: PackedVector2Array, y0: float, y1: float, lean: float, foot: float) -> void:
	var p := ConnectorShapes._ccw(outline.duplicate())
	var at := func(q: Vector2, y: float) -> Vector3: return Vector3(q.x, y, q.y - lean * (y - foot))
	for i in p.size():
		var a := p[i]
		var b := p[(i + 1) % p.size()]
		var n: Vector3 = (at.call(b, y0) - at.call(a, y0)).cross(at.call(a, y1) - at.call(a, y0)).normalized()
		if n.dot(Vector3(b.y - a.y, 0.0, a.x - b.x)) < 0.0:
			n = -n
		s.quad(mat, at.call(a, y0), at.call(b, y0), at.call(b, y1), at.call(a, y1), n)
	var idx := Geometry2D.triangulate_polygon(p)
	for i in range(0, idx.size(), 3):
		for end: Array in [[y0, Vector3.DOWN], [y1, Vector3.UP]]:
			s.tri(mat, at.call(p[idx[i]], end[0]), at.call(p[idx[i + 1]], end[0]), at.call(p[idx[i + 2]], end[0]), end[1], end[1], end[1])


## A thin pad on the leaning front, x0 to x1 and y0 to y1, standing `proud` of it.
func _on_front(s: StandInSolids, mat: Material, x0: float, x1: float, y0: float, y1: float, proud: float, lean: float, foot := 2.1) -> void:
	var front := _size().z * 0.5
	_leaning(s, mat, PackedVector2Array([Vector2(x0, front - 0.5), Vector2(x1, front - 0.5), Vector2(x1, front + proud), Vector2(x0, front + proud)]), y0, y1, lean, foot)


## The disc slot's dark mouth in its lip.
static func _slot(s: StandInSolids, at: Vector3, length: float) -> void:
	s.box(StandInSolids.paint(Color8(26, 26, 29), 0.3), at + Vector3(-length * 0.5 - 1.2, -2.5, -1.0), at + Vector3(length * 0.5 + 1.2, 2.5, 0.15))
	s.box(StandInSolids.paint(Color8(3, 3, 3), 1.0), at + Vector3(-length * 0.5, -1.5, -1.0), at + Vector3(length * 0.5, 1.5, 0.25))


## USB-A sockets looking out of the front (`out` 1) or the back (-1): a steel rim, the dark, the tongue.
static func _front_usb(s: StandInSolids, sockets: Array[Vector3], out := 1.0) -> void:
	var frame := Basis.IDENTITY if out > 0.0 else Basis(Vector3.UP, PI)
	for at in sockets:
		var f := Transform3D(frame, at)
		s.ring(StandInSolids.paint(Color8(186, 186, 182), 0.35, 0.8), ConnectorShapes.rrect(13.4, 5.9, 0.4, 1), ConnectorShapes.rrect(12.5, 5.0, 0.2, 1), Vector2.ZERO, -1.0, 0.1, f)
		s.box(StandInSolids.paint(Color8(4, 4, 4), 1.0), Vector3(-6.3, -2.5, -1.0), Vector3(6.3, 2.5, 0.02), f)
		s.box(StandInSolids.paint(Color8(30, 30, 32), 0.5), Vector3(-5.6, 0.4, -1.0), Vector3(5.6, 2.0, 0.06), f)


static func _lan(s: StandInSolids, at: Vector3) -> void:
	s.box(StandInSolids.paint(Color8(186, 186, 182), 0.35, 0.8), at + Vector3(-7.4, -6.0, -0.1), at + Vector3(7.4, 4.6, 1.0))
	s.box(StandInSolids.paint(Color8(4, 4, 4), 1.0), at + Vector3(-6.0, -4.6, -0.2), at + Vector3(6.0, 3.6, 1.0))
	s.box(StandInSolids.paint(Color8(200, 170, 100), 0.4, 0.7), at + Vector3(-4.2, 2.6, -0.3), at + Vector3(4.2, 3.6, 1.0))


static func _aux(s: StandInSolids, at: Vector3) -> void:
	s.box(StandInSolids.paint(Color8(4, 4, 4), 1.0), at + Vector3(-6.35, -3.35, -0.1), at + Vector3(6.35, 3.35, 1.0))
	s.box(StandInSolids.paint(Color8(82, 85, 98), 0.4), at + Vector3(-4.7, -2.0, -0.2), at + Vector3(4.7, 0.2, 1.0))


## The inlet's mouth is at `at`; the face it stands on is INLET_PROUD behind it.
static func _ac_inlet(s: StandInSolids, kind: String, at: Vector3) -> void:
	var roles := {"core": StandInSolids.paint(Color8(28, 28, 30), 0.6), "metal": StandInSolids.paint(Color8(208, 205, 198), 0.3, 0.8), "cavity": StandInSolids.paint(Color8(5, 5, 5), 1.0)}
	ConnectorShapes.iec_inlet(s.sink(roles, Transform3D(Basis(Vector3.UP, PI), at * MM)), kind, INLET_PROUD, false)


# ── wiring ───────────────────────────────────────────────────────────────────

func _wire_case() -> void:
	_build_touch_caps()
	var part := _part(_lamp_part()) as MeshInstance3D
	if part == null or part.mesh == null:
		push_warning("[%s] %s is missing" % [log_tag, _lamp_part()])
		return
	for i in part.mesh.get_surface_count():
		var was := part.get_active_material(i) as StandardMaterial3D
		if was == null:
			continue
		_lamp = was.duplicate() as StandardMaterial3D
		_lamp.emission_enabled = true
		_lamp.emission = LAMP_ON
		_lamp.emission_energy_multiplier = 0.0
		part.set_surface_override_material(i, _lamp)
		break


## POWER and EJECT are places on a gloss strip, not parts: a pad of the same gloss over each, for a
## finger and a pointer, clear of the sign at the strip's foot.
func _build_touch_caps() -> void:
	_touch_cap("Power_Touch", -31.2, -28.8, 41.0, 53.0, 30.3 / 53.0)
	_touch_cap("Eject_Touch", -31.2, -28.8, 11.0, 21.0, 30.3 / 53.0)


func _touch_cap(cap: String, x0: float, x1: float, y0: float, y1: float, lean: float, foot := 2.1) -> void:
	var s := StandInSolids.new()
	_on_front(s, StandInSolids.paint(GLOSS, 0.1), x0, x1, y0, y1, 0.25, lean, foot)
	s.commit(_case, cap)


func _lamp_lit(on: bool) -> void:
	if _lamp_turn != null:
		_lamp_turn.kill()
		_lamp_turn = null
	if _lamp == null:
		return
	_lamp.emission_energy_multiplier = LAMP_ENERGY if on else 0.0
	if on and is_inside_tree():
		_lamp.emission = LAMP_START
		_lamp_turn = create_tween()
		_lamp_turn.tween_property(_lamp, "emission", LAMP_ON, LAMP_TURN * 0.4).set_delay(LAMP_TURN * 0.6)


func on_power_on() -> void:
	super()
	_lamp_lit(true)


func on_power_off() -> void:
	super()
	_lamp_lit(false)


# ── buttons, disc ────────────────────────────────────────────────────────────

func has_eject_button() -> bool:
	return true


func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	_give_cap(power_btn, "Power_Touch", 0.0, Vector3.FORWARD)
	_give_cap(eject_btn, "Eject_Touch", 0.0, Vector3.FORWARD)
	_no_button(reset_btn)


## On the slot's mouth, level: a disc goes in along -Z.
func configure_cartridge_slot(slot: Node3D) -> void:
	slot.global_transform = global_transform * Transform3D(Basis.IDENTITY, _at("DiscSlotAnchor"))
	var visual := slot.get_node_or_null("SlotVisual") as MeshInstance3D
	if visual != null:
		visual.hide()


## From the mouth to the case's middle.
func slot_insert_depth() -> float:
	return _at("DiscSlotAnchor").z


func get_cartridge_insert_direction() -> Vector3:
	return -global_basis.z.normalized()


# ── the sockets ──────────────────────────────────────────────────────────────

func get_controller_connector() -> String:
	return "usb_a"


func get_controller_port_count() -> int:
	return _usb_anchors().size()


## A plug goes in along the zone's -Z, rolled half about Z as on the game's other consoles. One in the
## back is turned round.
func configure_controller_ports(port_zones: Array) -> void:
	var names := _usb_anchors()
	for i in mini(port_zones.size(), names.size()):
		var at := _at(names[i])
		var turn := Basis(Vector3.BACK, PI)
		if at.z < 0.0:
			turn = Basis(Vector3.UP, PI) * turn
		(port_zones[i] as Node3D).transform = Transform3D(turn, at)
	hide_port_placeholders(port_zones)


## Picture and both channels of sound, all on HDMI OUT.
func av_port_channels() -> Array:
	return [RcaPort.Channel.VIDEO, RcaPort.Channel.AUDIO_L, RcaPort.Channel.AUDIO_R]


func av_ports_are_multi_way() -> bool:
	return true


func av_multi_port_scene() -> String:
	return HDMI_SCENE


func configure_av_ports(ports: Array) -> void:
	if not ports.is_empty():
		var hdmi := ports[0] as RcaPort
		hdmi.rf_feed = true
		hdmi.global_transform = global_transform * Transform3D(Basis(Vector3.UP, PI), _at("HdmiAnchor") + Vector3(0.0, 0.0, -HDMI_PROUD))
		var socket := hdmi.get_node_or_null("HdmiSocket") as Node3D
		if socket != null:
			socket.visible = draws_sockets
	if _part("OpticalAnchor") == null or has_node("OpticalOut"):
		return
	var optical := (load(OPTICAL_SCENE) as PackedScene).instantiate() as RcaPort
	optical.name = "OpticalOut"
	optical.direction = RcaPort.Direction.OUT
	optical.show_jack = draws_sockets
	add_child(optical)
	optical.transform = Transform3D(Basis(Vector3.UP, PI), _at("OpticalAnchor"))


func configure_cable_attach(attach_point: Node3D) -> void:
	attach_point.global_position = to_global(_at("HdmiAnchor"))
	attach_point.rotation = Vector3.ZERO


# ── placement ────────────────────────────────────────────────────────────────

func configure_collision(host: Node3D) -> void:
	var size := _size() * MM
	_box_shapes(host, [AABB(Vector3(-size.x * 0.5, 0.0, -size.z * 0.5), size)])
