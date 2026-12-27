## RetroSystemModelArcadia2001 -- a primitive Emerson Arcadia 2001, at the sizes and marker places of
## RetroXR-models' emerson/arcadia-2001/console (295 x 64.5 x 181 mm).
##
##   the keypads   two, hard-wired (Arcadia2001Pad): each lies in a well beside the middle, its cord out
##                 of the back. They cannot be unplugged.
##   the slot      behind two spring doors in the top: a cartridge stands in it, label to the player.
##   the buttons   five on the plate: RESET, SELECT, OPTION, START, POWER (push on, push off). AmiArcadia
##                 reads the three game keys off player 1's pad: START is START; SELECT is sent as
##                 "Console A" (its SELECT) and OPTION as "Console B" (its L). Which of A and B is which
##                 key is not confirmed by the core's documents.
##   the picture   by RF alone, on a captive TV cord ending in a pin plug, channel 3 or 4 by the switch at
##                 the back; 12 V DC in beside it. The two small jacks at the back's ends are drawn only.
##
## The parts' names are the detailed model's (RetroSystemModelStandIn), which xenu.arcadia puts in.
class_name RetroSystemModelArcadia2001
extends RetroSystemModelStandIn

const PADS: Array[String] = ["res://Scenes/Objects/controllers/emerson/arcadia2001_controller_left.tscn",
	"res://Scenes/Objects/controllers/emerson/arcadia2001_controller_right.tscn"]
## The model's origin inside the pad scenes (their Model node).
const PAD_ORIGIN := Vector3(0.0, -0.0097, -0.0187)
const TV_CORD_LENGTH := 2.5

const SHELL := Color8(54, 47, 41)
const WOOD := Color8(104, 66, 38)
const PLATE := Color8(205, 205, 198)
const DARK := Color8(33, 32, 33)
const KEY := Color8(214, 198, 154)
const RED := Color8(110, 12, 20)
const INK := Color8(226, 226, 220)

## [part, x, press mm].
const KEYS := [["Reset", -36.8, 1.0], ["Select", -21.3, 1.0], ["Option", -5.9, 1.0], ["Start", 9.7, 1.0], ["Power", 31.45, 1.5]]
const KEY_Y := 51.6467
const KEY_Z := 19.0863
const SLOPE_DEG := 10.0
const BACK := -92.3
## The three keys the core reads as a pad's: part -> bit.
const GAME_KEYS := {"Button_Select": ControllerBindings.JOYPAD_SELECT, "Button_Option": ControllerBindings.JOYPAD_L, "Button_Start": ControllerBindings.JOYPAD_START}
## A tap is held at least this long, so the core sees it.
const KEY_HOLD := 0.1

const DOOR_DEG := 88.0
const DOOR_TIME := 0.12
const CH_THROW := 0.0024
## A seated cartridge's middle over CartridgeAnchor, the board's edge, for the 97.6 mm shell.
const CART_EDGE := Vector3(0.0, 0.0065, 0.00165)
const SHORT_CART := 0.0976

const _CORD_Y := 0.004
const _COIL_BEARING := Vector2(0.625, -0.781)
const _COIL_RADIUS := 0.045
const _COIL_MAX_TURNS := 3
const _TAIL_ESTIMATE := 0.05

var _keys: Dictionary = {}
var _key_time := 0.0
var _key_mask := 0
var _doors: Tween = null
var _ch_slider: VRSlider = null
var _rf_channel := 3


func _init() -> void:
	name = "Arcadia2001"
	log_tag = "Arcadia"


func get_controller_port_count() -> int:
	return 2


# ── the case ─────────────────────────────────────────────────────────────────

## The plate's height at `z`: it slopes up to the back through the keys' feet.
static func _slope(z: float) -> float:
	return KEY_Y + (KEY_Z - z) * tan(deg_to_rad(SLOPE_DEG))


func _build_case() -> void:
	var shell := Node3D.new()
	shell.name = "Shell"
	add_child(shell)
	var flat := Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO)
	# A side view: x is the model's -Z, y up, drawn out along +X.
	var side := Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), Vector3.ZERO)
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(SLOPE_DEG))
	var brown := StandInSolids.paint(SHELL, 0.6)
	var wood := StandInSolids.paint(WOOD, 0.55)
	var dark := StandInSolids.paint(DARK, 0.5)
	var plate := StandInSolids.paint(PLATE, 0.4)
	var hole := StandInSolids.paint(Color8(5, 5, 5), 1.0)
	var metal := StandInSolids.paint(Color8(190, 188, 180), 0.35, 0.8)

	var s := StandInSolids.new()
	s.slab(brown, ConnectorShapes.rrect(276.0, 164.0, 8.0, 3), -20.3, -2.9, flat)
	s.slab(wood, ConnectorShapes.rrect(295.4, 177.6, 12.0, 4), -38.1, -20.3, flat)
	s.slab(brown, ConnectorShapes.rrect(288.4, 169.7, 9.0, 4), -40.9, -38.1, flat)
	for at: Vector2 in [Vector2(-122.0, -55.0), Vector2(122.0, -55.0), Vector2(-122.0, 55.0), Vector2(122.0, 55.0)]:
		s.post(dark, Vector3(at.x, 0.0, at.y), Vector3.UP, 3.0, 7.4, -1.0, 14)
	# The middle: up the slope to the doors, the slot's four walls, and the outer cheeks the same shape.
	var rise := PackedVector2Array([Vector2(-80.0, 40.0), Vector2(39.1, 40.0), Vector2(39.1, 61.9), Vector2(28.0, 61.9), Vector2(26.5, _slope(-26.5)), Vector2(-77.7, _slope(77.7))])
	s.slab(brown, rise, -61.8, 61.8, side)
	s.box(brown, Vector3(-61.8, 40.0, -85.0), Vector3(61.8, 61.9, -63.6))
	for x: Array in [[-61.8, -50.1], [50.1, 61.8]]:
		s.box(brown, Vector3(x[0], 40.0, -63.6), Vector3(x[1], 61.9, -39.1))
	s.box(hole, Vector3(-50.1, 40.0, -63.6), Vector3(50.1, 41.0, -39.1))
	var cheek := PackedVector2Array([Vector2(-84.7, 40.0), Vector2(85.0, 40.0), Vector2(85.0, 61.9), Vector2(26.5, 61.9), Vector2(-77.7, 43.1)])
	s.slab(brown, cheek, -144.2, -134.0, side)
	s.slab(brown, cheek, 134.0, 144.2, side)
	# The plate, the keys' bezel and the grille, lying on the slope.
	var on_slope := Transform3D(Basis(Vector3.RIGHT, tilt.y, tilt.z), Vector3(0.0, KEY_Y, KEY_Z))
	s.box(plate, Vector3(-54.4, -0.5, -46.0), Vector3(54.4, 0.3, 11.5), on_slope)
	s.box(dark, Vector3(-45.0, 0.0, -7.6), Vector3(45.0, 0.6, 7.6), on_slope)
	for i in 12:
		s.box(hole, Vector3(-54.6, 0.0, 23.5 + 3.0 * i), Vector3(54.6, 0.25, 25.0 + 3.0 * i), on_slope)
	# The back: the DC jack, the TV cord's grommet, the pads' cords' grommets, the switch's slot, the two jacks.
	s.box(dark, Vector3(-103.6, 23.5, -89.6), Vector3(-89.6, 35.5, -85.0))
	s.post(metal, Vector3(-96.6, 29.5, -89.5), Vector3.FORWARD, 0.4, 3.4)
	s.post(hole, Vector3(-96.6, 29.5, -89.8), Vector3.FORWARD, 0.2, 2.75)
	for at: Array in [[-45.4, 25.1, 3.5], [46.0, 25.1, 3.5]]:
		s.post(dark, Vector3(at[0], at[1], -86.0), Vector3.FORWARD, -BACK - 86.0, at[2])
	s.post(dark, Vector3(69.55, 26.7, -86.0), Vector3.FORWARD, 3.2, 2.6)
	s.box(hole, Vector3(-5.0, 20.4, -89.0), Vector3(6.6, 25.8, -88.0))
	for x: float in [-132.0, 132.0]:
		s.post(metal, Vector3(x, 26.8, -88.0), Vector3.FORWARD, 1.9, 3.0)
		s.post(hole, Vector3(x, 26.8, -89.85), Vector3.FORWARD, 0.15, 1.8)
	s.commit(shell, "Body")
	var back := Basis(Vector3.UP, PI)
	for row: Array in [["DC12V", -82.0, 29.5], ["CH3", 11.5, 23.1], ["CH4", -10.0, 23.1]]:
		StandInSolids.words(shell, row[0], Vector3(row[1], row[2], -88.95), 2.6, INK, back)
	var print_on := Basis(Vector3.RIGHT, deg_to_rad(SLOPE_DEG) - PI * 0.5)

	for row: Array in KEYS:
		var pivot := StandInSolids.empty(shell, str(row[0]) + "ButtonPivot", Vector3(row[1], KEY_Y, KEY_Z), tilt)
		var cap := StandInSolids.new()
		var gold := StandInSolids.paint(KEY, 0.35, 0.6)
		if row[0] == "Power":
			cap.box(gold, Vector3(-11.45, -1.5, -6.0), Vector3(11.45, 3.2, 6.0))
		else:
			cap.post(gold, Vector3(0.0, -1.5, 0.0), Vector3.UP, 4.7, 5.6, 5.3)
		cap.commit(pivot, "Button_" + str(row[0]))
		StandInSolids.words(shell, str(row[0]).to_upper(), Vector3(row[1], _slope(KEY_Z - 11.0) + 0.5, KEY_Z - 11.0), 2.5, Color8(40, 38, 36), print_on)
	var led := StandInSolids.new()
	led.post(StandInSolids.paint(RED, 0.3), Vector3(0.0, -2.0, 0.0), Vector3.UP, 3.4, 2.4, 1.4)
	led.commit(shell, "PowerLed", Vector3(38.6, _slope(-18.6), -18.6))
	StandInSolids.words(shell, "ARCADIA 2001", Vector3(-14.0, _slope(-14.0) + 0.5, -14.0), 6.0, Color8(40, 38, 36), print_on)

	for row: Array in [["SlotDoorFront", Vector3(0.0, 58.5, -39.4), -11.0, 0.0], ["SlotDoorRear", Vector3(0.0, 59.6, -63.3), 0.0, 11.9]]:
		var door := StandInSolids.new()
		door.box(dark, Vector3(-49.8, -1.0, row[2]), Vector3(49.8, 0.6, row[3]))
		door.commit(StandInSolids.empty(shell, str(row[0]) + "Pivot", row[1]), row[0])
	var knob := StandInSolids.new()
	knob.box(dark, Vector3(-2.5, -2.3, -3.5), Vector3(2.5, 2.3, 1.0))
	knob.commit(StandInSolids.empty(shell, "ChannelSwitchPivot", Vector3(2.0, 23.1, -88.8)), "ChannelSwitch")

	StandInSolids.empty(shell, "CartridgeAnchor", Vector3(0.0, 40.7, -49.65))
	var lean := Basis(Vector3.RIGHT, deg_to_rad(2.4))
	StandInSolids.empty(shell, "ControllerLeftAnchor", Vector3(-97.9, 42.34, -18.77), lean)
	StandInSolids.empty(shell, "ControllerRightAnchor", Vector3(97.9, 42.34, -18.77), lean)
	StandInSolids.empty(shell, "ControllerCordLeft", Vector3(-45.4, 25.1, BACK))
	StandInSolids.empty(shell, "ControllerCordRight", Vector3(46.0, 25.1, BACK))
	StandInSolids.empty(shell, "DcJackAnchor", Vector3(-96.6, 29.5, -89.4))
	StandInSolids.empty(shell, "TvCord", Vector3(69.55, 26.7, -88.8))
	print("[%s] built" % log_tag)


func _wire_case() -> void:
	set_process(false)
	_mark_dc_jack("DcJackAnchor")
	_power_light_mesh = _part("PowerLed") as MeshInstance3D
	if _power_light_mesh != null:
		prep_power_light(Color(1.0, 0.08, 0.05), Color(1.0, 0.1, 0.06), 0.00003, 1.6)
		set_power_light(false)
	_build_channel_switch()
	for part: String in GAME_KEYS:
		_build_key(part)


# ── the five keys ────────────────────────────────────────────────────────────

func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	var into := Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(SLOPE_DEG))
	_give_cap(power_btn, "Button_Power", 0.0015, into)
	_give_cap(reset_btn, "Button_Reset", 0.001, into)
	_no_button(eject_btn)


func _build_key(part: String) -> void:
	var cap := _part(part) as MeshInstance3D
	if cap == null:
		push_warning("[%s] %s is missing" % [log_tag, part])
		return
	var btn := VRButton.new()
	btn.name = part.trim_prefix("Button_") + "Key"
	btn.trigger_radius = 0.008
	btn.interact_margin = 0.012
	btn.contact_margin = 0.006
	btn.depress_depth = 0.001
	btn.collision_layer = 1 << 20
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(0.012, 0.008, 0.012)
	col.shape = box
	btn.add_child(col)
	var stub := MeshInstance3D.new()
	stub.name = "ButtonMesh"
	stub.hide()
	btn.add_child(stub)
	add_child(btn)
	btn.set("state_tint", false)
	btn.set_button_mesh(cap)
	btn.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(SLOPE_DEG)), _pose(cap) * cap.get_aabb().get_center())
	btn.set_depress_axis_world((global_basis * Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(SLOPE_DEG))).normalized())
	btn.button_pressed.connect(press_key.bind(part))
	_keys[part] = btn


## One of SELECT, OPTION and START goes down ("Button_Start"): player 1's pad sends it.
func press_key(part: String) -> void:
	_key_mask |= 1 << int(GAME_KEYS[part])
	_key_time = KEY_HOLD
	_send_keys()
	set_process(true)
	print("[%s] %s" % [log_tag, part])


func _process(delta: float) -> void:
	_key_time -= delta
	var held := 0
	for part: String in _keys:
		if (_keys[part] as VRButton).is_held():
			held |= 1 << int(GAME_KEYS[part])
	if _key_time > 0.0:
		return
	if held != _key_mask:
		_key_mask = _key_mask & held
		_send_keys()
	if _key_mask == 0:
		set_process(false)


func _send_keys() -> void:
	var host := get_parent()
	if host == null or not host.has_method("captive_controllers"):
		return
	var pads: Array = host.captive_controllers()
	if not pads.is_empty() and is_instance_valid(pads[0]) and pads[0] is AnimatedController:
		(pads[0] as AnimatedController).set_external_buttons(&"console", _key_mask)


func on_power_on() -> void:
	super()
	set_power_light(true)


func on_power_off() -> void:
	super()
	set_power_light(false)


# ── the cartridge and its doors ──────────────────────────────────────────────

func _seat(height: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, _at("CartridgeAnchor") + Vector3(0.0, height * 0.5, 0.0) - CART_EDGE)


func configure_cartridge_slot(slot: Node3D) -> void:
	slot.global_transform = global_transform * _seat(SHORT_CART)
	var visual := slot.get_node_or_null("SlotVisual") as MeshInstance3D
	if visual != null:
		visual.hide()


func get_cartridge_insert_direction() -> Vector3:
	return -global_basis.y.normalized()


func has_cartridge_eject() -> bool:
	return false


## The doors give way. A cartridge in the long shell stands higher: the slot goes up with its middle.
func play_cartridge_insert(cartridge: Node3D, slot: Node3D) -> void:
	_swing_doors(DOOR_DEG)
	if slot == null:
		return
	slot.global_transform = global_transform * _seat(_height_of(cartridge))


func play_cartridge_eject(_cartridge: Node3D, slot: Node3D) -> void:
	_swing_doors(0.0)
	if slot != null and is_inside_tree() and slot.is_inside_tree():
		slot.global_transform = global_transform * _seat(SHORT_CART)


static func _height_of(cartridge: Node3D) -> float:
	var cart := cartridge as RetroCartridge
	if cart == null:
		return SHORT_CART
	return MediaDimensions.cart_size("arcadia", cart.rom_path, cart._body_model()).y


func _swing_doors(deg: float) -> void:
	var front := _part("SlotDoorFrontPivot")
	var rear := _part("SlotDoorRearPivot")
	if front == null or rear == null:
		return
	if _doors != null:
		_doors.kill()
	if not is_inside_tree():
		front.rotation.x = -deg_to_rad(deg)
		rear.rotation.x = deg_to_rad(deg)
		return
	# The free edges go down: the front door's lies at its pivot's -Z, the rear one's at +Z.
	_doors = create_tween().set_parallel(true)
	_doors.tween_property(front, "rotation:x", -deg_to_rad(deg), DOOR_TIME)
	_doors.tween_property(rear, "rotation:x", deg_to_rad(deg), DOOR_TIME)


# ── the keypads ──────────────────────────────────────────────────────────────

func captive_controllers() -> Array[String]:
	return PADS


func captive_controller_rests() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for part in ["ControllerLeftAnchor", "ControllerRightAnchor"]:
		out.append(_pose(_part(part)).orthonormalized() * Transform3D(Basis.IDENTITY, -PAD_ORIGIN) if _part(part) != null else Transform3D.IDENTITY)
	return out


func configure_controller_ports(port_zones: Array) -> void:
	for i in mini(port_zones.size(), 2):
		(port_zones[i] as Node3D).transform = Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.BACK, PI), _entry(i))
	hide_port_placeholders(port_zones)


func _entry(i: int) -> Vector3:
	return _at("ControllerCordLeft" if i == 0 else "ControllerCordRight")


## Each cord at rest: over the back's edge to the table, coiled there, up into its grommet. A meter of
## cord between two points centimeters apart would stand in arches otherwise.
func captive_cord_routes(length: float) -> Array:
	return [_sized_route(0, length), _sized_route(1, length)]


func _sized_route(i: int, length: float) -> PackedVector3Array:
	var first := _cord_route(i, length, _TAIL_ESTIMATE)
	return _cord_route(i, length, maxf(_TAIL_ESTIMATE + _polyline_length(first) - length, 0.0))


func _cord_route(i: int, length: float, tail_cost: float) -> PackedVector3Array:
	var s := -1.0 if i == 0 else 1.0
	var pad := _part("ControllerLeftAnchor" if i == 0 else "ControllerRightAnchor")
	var boss := _pose(pad) * Vector3(0.0249, 0.0086, -0.0589) if pad != null else Vector3(s * 0.0979 + 0.0249, 0.052, -0.078)
	var head := PackedVector3Array([boss, Vector3(boss.x, 0.0500, -0.090), Vector3(boss.x, 0.0440, -0.100), Vector3(boss.x, 0.020, -0.106),
		Vector3(boss.x + s * 0.002, _CORD_Y, -0.118)])
	var route := PackedVector3Array(head)
	var entry := head[-1]
	var end := entry
	var spare := length - _polyline_length(head) - tail_cost
	var turns := clampi(roundi(spare / (TAU * _COIL_RADIUS)), 0, _COIL_MAX_TURNS)
	if turns >= 1:
		var mean := spare / (TAU * float(turns))
		var middle := Vector3(entry.x + s * _COIL_BEARING.x * mean * 1.5, _CORD_Y, entry.z + _COIL_BEARING.y * mean * 1.5)
		var from := atan2(entry.z - middle.z, entry.x - middle.x)
		for k in range(1, turns * 12 + 1):
			var t := float(k) / float(turns * 12)
			var a := from + TAU * float(turns) * t * s
			end = middle + Vector3(cos(a), 0.0, sin(a)) * lerpf(mean * 1.5, mean * 0.5, t)
			route.append(end)
	var into := _entry(i)
	route.append(Vector3(lerpf(end.x, into.x, 0.6), 0.006, -0.125))
	route.append(Vector3(into.x, 0.018, -0.110))
	route.append(into)
	return route


static func _polyline_length(p: PackedVector3Array) -> float:
	var total := 0.0
	for k in range(1, p.size()):
		total += p[k - 1].distance_to(p[k])
	return total


# ── the TV cord and its channel ──────────────────────────────────────────────

func av_port_channels() -> Array:
	return [RcaPort.Channel.VIDEO]


func configure_av_ports(ports: Array) -> void:
	var port := ports[0] as RcaPort if not ports.is_empty() else null
	if port == null:
		return
	port.name = "RfOut"
	port.channel = RcaPort.Channel.VIDEO
	port.direction = RcaPort.Direction.OUT
	port.rf_feed = true
	port.show_jack = false
	port.transform = Transform3D(Basis(Vector3.UP, PI), _at("TvCord"))


func configure_av_legend(legend: AvLegend) -> void:
	legend.hide()


func captive_rf_lead() -> Dictionary:
	return {"length": TV_CORD_LENGTH}


func _build_channel_switch() -> void:
	var knob := _part("ChannelSwitch") as MeshInstance3D
	if knob == null:
		return
	var slider := VRSlider.new()
	slider.name = "ChannelSlide"
	slider.axis_local = Vector3.LEFT
	slider.travel = CH_THROW
	slider.steps = 2
	slider.value = 0.0
	slider.collision_layer = 1 | (1 << 20)
	slider.engage_radius = 0.02
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.012, 0.008, 0.012)
	col.shape = box
	slider.add_child(col)
	add_child(slider)
	slider.position = _at("ChannelSwitchPivot")
	slider.set_knob_mesh(knob)
	slider.value_changed.connect(_on_channel_moved)
	_ch_slider = slider


func _on_channel_moved(value: float) -> void:
	var next := 4 if value > 0.5 else 3
	if next == _rf_channel:
		return
	_rf_channel = next
	print("[%s] TV channel %d" % [log_tag, next])
	var host := get_parent()
	if host != null and host.has_method("on_rf_channel_changed"):
		host.call("on_rf_channel_changed")


func get_rf_channel() -> int:
	return _rf_channel


func rf_channel_options() -> Array:
	return [3, 4]


func set_rf_channel(channel: int) -> void:
	if _ch_slider != null and (channel == 3 or channel == 4):
		_ch_slider.set_value(float(channel - 3))


# ── placement ────────────────────────────────────────────────────────────────

## The case to the wells' floor, then the middle and the two cheeks: a pad lies between them.
func configure_collision(host: Node3D) -> void:
	_box_shapes(host, [
		AABB(Vector3(-0.1477, 0.0, -0.0888), Vector3(0.2954, 0.0409, 0.1776)),
		AABB(Vector3(-0.0618, 0.0409, -0.085), Vector3(0.1236, 0.0205, 0.112)),
		AABB(Vector3(-0.0618, 0.0409, 0.027), Vector3(0.1236, 0.0065, 0.050)),
		AABB(Vector3(-0.1442, 0.0409, -0.085), Vector3(0.0102, 0.0205, 0.112)),
		AABB(Vector3(0.134, 0.0409, -0.085), Vector3(0.0102, 0.0205, 0.112)),
	])
