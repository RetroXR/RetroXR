## RetroSystemModelHyperscan -- a primitive Mattel HyperScan, at the sizes and marker places of
## RetroXR-models' mattel/hyperscan/console. Two black halves on a red double hinge, open flat:
##
##   the left half    the disc under a lid with no button and no spring: a hand lifts its free edge, 76
##                    degrees up; two 6-pin mini-DIN controller ports and POWER between them in the front;
##                    7.5 V DC in, and the captive A/V lead's grommet, in the back. No reset button.
##   the right half   the scan plate. A HyperScan card lies on it (SystemCard seats there). The core reads
##                    cards only from its own save memory, so the card is for show.
##   the hinge        the right half folds over the left, half the turn at each of the bar's two axes, and
##                    falls to whichever side it leans. Folded, the disc lid stays shut.
##
## Its picture and sound leave by the game's own captive composite lead: no av_port_channels, the
## default. The USB socket is drawn; the core has no use for one.
##
## The parts' names are the detailed model's (RetroSystemModelStandIn), which xenu.hyperscan puts in.
class_name RetroSystemModelHyperscan
extends RetroSystemModelStandIn

const LID_OPEN_DEG := 76.0
## Past this the disc can go in and out.
const LID_OPEN_AT := 38.0
const FOLD_SPEED_DEG := 260.0
const POWER_PRESS := 0.0008
## A seated plug's body stops this far before the port's mouth.
const PLUG_GAP := 0.0003
const CARD_GROUP := "hyperscan_card"

const BLACK := Color8(40, 40, 42)
const DARK := Color8(24, 24, 26)
const SILVER := Color8(196, 198, 202)
const RED := Color8(222, 18, 58)
const LENS := Color8(74, 8, 11)
const WINDOW := Color8(126, 3, 8)
const LAMP := Color8(196, 40, 52)
const INK := Color8(214, 214, 210)
const PORTS: Array[Vector3] = [Vector3(-96.49, 16.79, 62.44), Vector3(-54.26, 19.34, 57.2)]
const POWER_AT := Vector3(-74.72, 17.35, 64.34)
## The case's outline from above, its front half: (x, z).
const OUTLINE: Array[Vector2] = [Vector2(-7.5, 58.0), Vector2(-30.0, 58.5), Vector2(-54.0, 60.5), Vector2(-75.0, 63.0), Vector2(-97.0, 65.5),
	Vector2(-120.0, 67.0), Vector2(-150.0, 71.0), Vector2(-144.5, 30.0), Vector2(-143.5, 0.0)]


## The wheel lifts it: these open toward the far end of their range.
class LiftHinge extends VRHinge:
	func _open_toward_max() -> bool:
		return true


## The scan half: let go, it falls the way it leans.
class FoldHinge extends VRHinge:
	func _on_idle(delta: float) -> void:
		var deg := get_rotation_deg()
		var goal := max_deg if deg > max_deg * 0.5 else min_deg
		if not is_equal_approx(deg, goal):
			_apply(move_toward(deg, goal, FOLD_SPEED_DEG * delta), true)


var _lid_hinge: VRHinge = null
var _fold_hinge: VRHinge = null
var _lid_open := false
## The lid is telling the machine where a hand put it: its answer (play_open, play_close) moves nothing.
var _telling := false
var _lid_shape: CollisionShape3D = null
## The scan half's collision boxes and pointer boxes: they fold with it.
var _scan_shapes: Array[CollisionShape3D] = []
var _card_seat: XRToolsSnapZone = null


func _init() -> void:
	name = "HyperScan"
	log_tag = "HyperScan"


func get_controller_port_count() -> int:
	return 2


# ── the case ─────────────────────────────────────────────────────────────────

static func _half_outline(mirror := false) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in OUTLINE:
		out.append(Vector2(-p.x if mirror else p.x, p.y))
	for i in range(OUTLINE.size() - 2, -1, -1):
		out.append(Vector2(-OUTLINE[i].x if mirror else OUTLINE[i].x, -OUTLINE[i].y))
	return out


func _build_case() -> void:
	var shell := Node3D.new()
	shell.name = "Shell"
	add_child(shell)
	# An outline is (x, z) seen from above: this frame's +Z is the model's down, so heights go in negated.
	var flat := Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO)
	var black := StandInSolids.paint(BLACK, 0.55)
	var dark := StandInSolids.paint(DARK, 0.5)
	var silver := StandInSolids.paint(SILVER, 0.35, 0.7)
	var red := StandInSolids.paint(RED, 0.25, 0.6)
	var lens := StandInSolids.paint(LENS, 0.3)

	var s := StandInSolids.new()
	var outline := _half_outline()
	var low := PackedVector2Array()
	# Below the lid the front steps back round the ports: they stand in it, not under a wall.
	for p in outline:
		low.append(Vector2(p.x, minf(p.y, 51.0) if p.x < -40.0 and p.x > -115.0 else p.y))
	s.slab(black, low, -4.0, -0.0, flat, Vector2(1.0, 1.0))
	s.slab(black, low, -27.4, -4.0, flat)
	s.slab(black, outline, -28.2, -27.4, flat)
	var lid_line := ConnectorShapes.rrect(123.0, 121.0, 52.0, 6, Vector2(-78.6, -0.3))
	s.ring(black, outline, lid_line, Vector2(-78.6, 0.0), -34.2, -28.2, flat)
	# The drive: its turntable, its hub, the pickup's window.
	s.post(dark, Vector3(-78.2, 24.0, 0.0), Vector3.UP, 4.7, 15.0)
	s.post(dark, Vector3(-78.2, 28.0, 0.0), Vector3.UP, 4.0, 7.1, 6.2)
	# The bezel: a tube at each port, a ring at POWER, a web between.
	var front := Transform3D(Basis.IDENTITY, Vector3.ZERO)
	for at in PORTS:
		s.ring(silver, ConnectorShapes.circle(7.9, 20, Vector2(at.x, at.y)), ConnectorShapes.circle(4.7, 20, Vector2(at.x, at.y)), Vector2(at.x, at.y), 50.0, at.z, front)
		StandInSolids.mini_din_socket(s.sink({"metal": silver, "core": dark, "cavity": StandInSolids.paint(Color8(5, 5, 5), 1.0)}, Transform3D(Basis.IDENTITY, at * MM)))
	s.ring(silver, ConnectorShapes.circle(10.1, 24, Vector2(POWER_AT.x, POWER_AT.y)), ConnectorShapes.circle(8.3, 24, Vector2(POWER_AT.x, POWER_AT.y)), Vector2(POWER_AT.x, POWER_AT.y), 50.0, 64.6, front)
	s.box(silver, Vector3(-90.0, 13.4, 52.0), Vector3(-83.6, 21.0, 61.5))
	s.box(silver, Vector3(-66.0, 14.4, 52.0), Vector3(-61.0, 22.4, 59.6))
	# The back: USB, the DC jack's block and its hole, the A/V lead's grommet.
	var usb := Vector3(-36.3, 19.5, -58.6)
	s.box(silver, usb + Vector3(-7.4, -3.4, -1.0), usb + Vector3(7.4, 3.5, 3.0))
	s.box(dark, usb + Vector3(-6.4, -2.4, -1.2), usb + Vector3(6.4, 2.5, 0.0))
	s.box(dark, Vector3(-55.4, 11.7, -63.0), Vector3(-47.8, 19.5, -55.0))
	s.post(silver, Vector3(-51.6, 16.5, -62.6), Vector3.FORWARD, 0.6, 2.6)
	s.post(StandInSolids.paint(Color8(5, 5, 5), 1.0), Vector3(-51.6, 16.5, -63.1), Vector3.FORWARD, 0.2, 2.05)
	s.box(dark, Vector3(-79.8, 14.7, -64.3), Vector3(-70.2, 19.7, -55.0))
	# The hinge's outer barrels.
	for z: float in [-58.0, 41.0]:
		s.post(black, Vector3(-7.07, 26.88, z), Vector3.BACK, 17.0, 6.2)
		s.post(red, Vector3(-7.07, 26.88, -62.0 if z < 0.0 else 58.0), Vector3.BACK, 4.0, 6.1)
	s.commit(shell, "Body")
	for row: Array in [["USB", -36.5, 27.0], ["7.5V", -52.6, 23.4]]:
		StandInSolids.words(shell, row[0], Vector3(row[1], row[2], -61.0 if row[1] > -40.0 else -62.2), 2.6, INK, Basis(Vector3.UP, PI))

	var lid := StandInSolids.empty(shell, "DiscLidPivot", Vector3(-17.5, 35.6, 0.0))
	var l := StandInSolids.new()
	l.slab(black, ConnectorShapes.rrect(122.0, 120.0, 51.5, 6, Vector2(-61.0, -0.3)), -1.4, 2.0, flat)
	l.commit(lid, "DiscLid")
	StandInSolids.words(lid, "HyperScan", Vector3(-61.0, 1.5, 0.0), 9.0, Color8(84, 84, 88))
	StandInSolids.empty(shell, "DiscSeat", Vector3(-78.2, 28.7, 0.0))

	var power := StandInSolids.empty(shell, "PowerButtonPivot", POWER_AT)
	var cap := StandInSolids.new()
	cap.post(dark, Vector3(0.0, 0.0, -4.0), Vector3.BACK, 4.6, 8.1)
	cap.commit(power, "PowerButton")
	var lamp := StandInSolids.new()
	var red_lamp := StandInSolids.paint(LAMP, 0.3)
	lamp.ring(red_lamp, ConnectorShapes.circle(5.2, 20), ConnectorShapes.circle(4.2, 20), Vector2.ZERO, 0.4, 0.8, front)
	lamp.box(red_lamp, Vector3(-0.5, 2.6, 0.4), Vector3(0.5, 6.2, 0.85))
	lamp.commit(power, "PowerLight")

	# The hinge bar carries the scan half: two axes 14 mm apart.
	var bar := StandInSolids.empty(shell, "HingePivot", Vector3(-7.07, 26.88, 0.0))
	var b := StandInSolids.new()
	b.box(red, Vector3(0.0, -4.4, -39.4), Vector3(14.14, 4.0, 39.4))
	for x: float in [0.0, 14.14]:
		b.post(red, Vector3(x, 0.0, -39.4), Vector3.BACK, 78.8, 5.3)
	b.commit(bar, "HingeBar")
	var scan := StandInSolids.empty(bar, "ScanHalfPivot", Vector3(14.14, 0.0, 0.0))
	var h := StandInSolids.new()
	var other := PackedVector2Array()
	for p in _half_outline(true):
		other.append(Vector2(p.x - 5.0, p.y))
	h.slab(black, other, 3.0, 14.0, flat, Vector2.ONE)
	h.slab(black, other, -3.0, 3.0, flat)
	h.post(dark, Vector3(69.93, 2.8, 0.0), Vector3.UP, 0.7, 54.8, -1.0, 36)
	for z: float in [-58.0, 41.0]:
		h.post(black, Vector3(0.0, 0.0, z), Vector3.BACK, 17.0, 6.2)
		h.post(red, Vector3(0.0, 0.0, -62.0 if z < 0.0 else 58.0), Vector3.BACK, 4.0, 6.1)
	h.commit(scan, "ScanHalf")
	# The windows in the plate: a middle, two rings broken into arcs, one broad sector.
	var w := StandInSolids.new()
	var glow := StandInSolids.paint(WINDOW, 0.3)
	w.post(glow, Vector3(69.93, 3.4, 0.0), Vector3.UP, 0.3, 9.6)
	for arc: Array in [[14.0, 54.0, -34.0, 34.0], [38.2, 42.9, 52.0, 150.0], [49.2, 54.2, 73.0, 167.0], [38.2, 42.9, 200.0, 300.0], [49.2, 54.2, 193.0, 287.0], [14.0, 30.0, 102.0, 166.0], [14.0, 30.0, 194.0, 258.0]]:
		w.slab(glow, _arc(arc[0], arc[1], arc[2], arc[3]), -3.7, -3.4, flat)
	w.commit(scan, "ScanWindow")
	var rods := StandInSolids.new()
	for x: float in [28.0, 67.0, 105.0]:
		rods.box(lens, Vector3(x - 1.9, -14.6, -37.0), Vector3(x + 1.9, -13.0, 37.0))
	rods.commit(scan, "ScanLenses")
	StandInSolids.empty(scan, "CardAnchor", Vector3(69.93, 3.85, 0.0))

	for i in PORTS.size():
		StandInSolids.empty(shell, "Controller%dAnchor" % (i + 1), PORTS[i])
	StandInSolids.empty(shell, "DCInAnchor", Vector3(-51.6, 16.5, -63.09))
	StandInSolids.empty(shell, "CordExit", Vector3(-75.0, 17.2, -64.14))
	StandInSolids.empty(shell, "USBAnchor", Vector3(-36.3, 19.5, -58.99))
	print("[%s] built" % log_tag)


## An arc of the plate about its middle, (x, z), degrees from the free edge.
static func _arc(r0: float, r1: float, from: float, to: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var steps := maxi(3, int((to - from) / 12.0))
	for i in steps + 1:
		out.append(Vector2(69.93, 0.0) + Vector2.from_angle(deg_to_rad(lerpf(from, to, float(i) / steps))) * r1)
	for i in range(steps, -1, -1):
		out.append(Vector2(69.93, 0.0) + Vector2.from_angle(deg_to_rad(lerpf(from, to, float(i) / steps))) * r0)
	return out


func _wire_case() -> void:
	_mark_dc_jack("DCInAnchor")
	_power_light_mesh = _part("PowerLight") as MeshInstance3D
	if _power_light_mesh != null:
		prep_power_light(Color(1.0, 0.08, 0.1), Color(1.0, 0.1, 0.12), 0.00003, 1.6)
		set_power_light(false)
	# Each hinge turns a hidden frame on the real hinge line whose +X is the axis, and tells its angle:
	# the lid turns the negative way about the model's Z, the scan half the positive.
	_lid_hinge = _hinge(LiftHinge.new(), "DiscLid", Vector3(0.0, 0.0, -1.0), _at("DiscLidPivot"), LID_OPEN_DEG, _part("DiscLidPivot"),
		AABB(Vector3(-0.124, -0.006, -0.040), Vector3(0.045, 0.014, 0.080)))
	_lid_hinge.rotation_changed.connect(_on_lid_swung)
	var middle := (_at("HingePivot") + _at("ScanHalfPivot")) * 0.5
	_fold_hinge = _hinge(FoldHinge.new(), "ScanHalf", Vector3(0.0, 0.0, 1.0), middle, 180.0, _part("ScanHalfPivot"),
		AABB(Vector3(0.128, -0.010, -0.050), Vector3(0.022, 0.022, 0.100)))
	_fold_hinge.rotation_changed.connect(_on_folded)
	var seat := _part("CardAnchor")
	if seat != null:
		_card_seat = SystemCard.seat_on(seat, "ScanPlate", CARD_GROUP, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 0.0004, 0.0)))


func _hinge(hinge: VRHinge, part: String, axis: Vector3, at: Vector3, degrees: float, rides: Node3D, box: AABB) -> VRHinge:
	var frame := Node3D.new()
	frame.name = part + "Swing"
	add_child(frame)
	frame.transform = Transform3D(Basis(axis, Vector3.UP, axis.cross(Vector3.UP)), at)
	hinge.name = part + "Grab"
	hinge.target = frame
	hinge.min_deg = 0.0
	hinge.max_deg = degrees
	hinge.grip_engages = true
	hinge.box_engages = true
	hinge.collision_layer = 1 | (1 << 20)
	hinge.state_log_name = "%s %s" % [log_tag, part]
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = box.size
	col.shape = shape
	hinge.add_child(col)
	(rides if rides != null else self).add_child(hinge)
	hinge.position = box.get_center()
	hinge.place_hint(Vector3(0.0, 0.02, 0.0))
	return hinge


# ── the lid ──────────────────────────────────────────────────────────────────

func _on_lid_swung(deg: float) -> void:
	_show_lid(deg)
	var open := deg > LID_OPEN_AT
	if open == _lid_open:
		return
	_lid_open = open
	var host := get_parent()
	if host != null and host.has_method("lid_reports_open"):
		_telling = true
		host.lid_reports_open(open, _lid_hinge)
		_telling = false


func _show_lid(deg: float) -> void:
	var lid := _part("DiscLidPivot")
	if lid != null:
		lid.rotation.z = -deg_to_rad(deg)
	if _lid_shape != null:
		_lid_shape.disabled = deg > 2.0


func _set_lid(deg: float) -> void:
	if _lid_hinge == null:
		return
	_lid_hinge.set_rotation_deg_no_signal(deg)
	_show_lid(deg)
	_lid_open = deg > LID_OPEN_AT


## From the machine's menu: there is no button. Folded, the lid has no room to open: unfold first.
func play_open() -> void:
	if _telling:
		return
	if fold_deg() > 1.0:
		_fold_hinge.set_rotation_deg_no_signal(0.0)
		_on_folded(0.0)
	_set_lid(LID_OPEN_DEG)


func play_close() -> void:
	if _telling:
		return
	_set_lid(0.0)


func get_lid_angle_deg() -> float:
	return _lid_hinge.get_rotation_deg() if _lid_hinge != null else -1.0


func set_lid_angle_deg(open_deg: float) -> void:
	_set_lid(clampf(open_deg, 0.0, LID_OPEN_DEG))


func is_lid_open() -> bool:
	return _lid_open


# ── the fold ─────────────────────────────────────────────────────────────────

## 0 open flat, 180 shut.
func fold_deg() -> float:
	return _fold_hinge.get_rotation_deg() if _fold_hinge != null else 0.0


## Half the turn at each axis. The lid is put down before the scan half comes over it.
func _on_folded(deg: float) -> void:
	for part in ["HingePivot", "ScanHalfPivot"]:
		var axis := _part(part)
		if axis != null:
			axis.rotation.z = deg_to_rad(deg * 0.5)
	_place_scan_shapes()
	var folded := deg > 1.0
	if folded and get_lid_angle_deg() > 0.0:
		_lid_hinge.set_rotation_deg_remote(0.0)
	if _lid_hinge != null and _lid_hinge.is_processing() == folded:
		_lid_hinge.set_process(not folded)
		_lid_hinge.collision_layer = 0 if folded else 1 | (1 << 20)


func _place_scan_shapes() -> void:
	var scan := _part("ScanHalfPivot")
	if scan == null:
		return
	for shape in _scan_shapes:
		if is_instance_valid(shape):
			var pose := _pose(scan) * Transform3D(Basis.IDENTITY, SCAN_BOX.get_center())
			shape.transform = pose


# ── the disc, the buttons, the ports ─────────────────────────────────────────

func configure_cartridge_slot(slot: Node3D) -> void:
	slot.global_transform = global_transform * Transform3D(Basis.IDENTITY, _at("DiscSeat") + Vector3(0.0, RetroDisc.THICKNESS * 0.5, 0.0))
	var visual := slot.get_node_or_null("SlotVisual") as MeshInstance3D
	if visual != null:
		visual.hide()


func get_cartridge_insert_direction() -> Vector3:
	return -global_basis.y.normalized()


func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	_give_cap(power_btn, "PowerButton", POWER_PRESS, Vector3(0.0, 0.0, -1.0))
	_no_button(reset_btn)
	_no_button(eject_btn)


func on_power_on() -> void:
	super()
	set_power_light(true)


func on_power_off() -> void:
	super()
	set_power_light(false)


## A plug goes in along -Z, its key up.
func configure_controller_ports(port_zones: Array) -> void:
	for i in mini(port_zones.size(), 2):
		(port_zones[i] as Node3D).transform = Transform3D(Basis(Vector3.BACK, PI), _at("Controller%dAnchor" % (i + 1)) + Vector3(0.0, 0.0, PLUG_GAP))
	hide_port_placeholders(port_zones)


func configure_cable_attach(attach_point: Node3D) -> void:
	attach_point.global_position = to_global(_at("CordExit"))
	aim_cable_exit(attach_point, Vector3(0.0, 0.0, -1.0))
	var v := attach_point.get_node_or_null("PortVisual") as MeshInstance3D
	if v != null:
		v.hide()


# ── placement ────────────────────────────────────────────────────────────────

const MAIN_BOX := AABB(Vector3(-0.146, 0.0, -0.063), Vector3(0.139, 0.0275, 0.126))
const LID_BOX := AABB(Vector3(-0.146, 0.0275, -0.063), Vector3(0.139, 0.0075, 0.126))
## In the scan half's own frame: from its underside to the plate.
const SCAN_BOX := AABB(Vector3(0.004, -0.0165, -0.064), Vector3(0.137, 0.0203, 0.128))


## The left half to the lid's seat, the lid while it is down, and the scan half where it stands.
func configure_collision(host: Node3D) -> void:
	var body := _box_shapes(host, [MAIN_BOX, LID_BOX, SCAN_BOX])
	_scan_shapes.clear()
	for root in [host, host.get_node_or_null("PointerArea")]:
		var scan := root.get_node_or_null("Body3") as CollisionShape3D if root != null else null
		if scan != null:
			_scan_shapes.append(scan)
	if body.size() > 1:
		_lid_shape = body[1]
	_place_scan_shapes()
	_show_lid(maxf(get_lid_angle_deg(), 0.0))
