## RetroSystemModelAtari2600 — the six-switch woodgrain Atari 2600, on RetroXR-models' own
## unbranded shell (imported-assets/consoles/atari_2600/atari_2600_console.glb, written by
## Tools/glb/prepare_unbranded_shells.py).
##
## Wires POWER and GAME RESET. Both are SLIDE switches, not buttons: thin levers that travel
## up and down the console's raked control panel.
##   POWER  latches. Two detents, and it stays where it is put: a VRSlider with steps = 2,
##          the base class's build_power_slider.
##   RESET  is momentary. It is pushed down the panel and springs back when let go:
##          VRSpringReturnSlider, firing on the push rather than on a dwell.
## The other four (TV Type, Left/Right Difficulty, Game Select) are on the shell and not wired.
##
## The shell stands on its feet at y = 0, centered, front toward +Z. Its parts and markers:
##   Switch_<Name>             the six levers, modeled as the console left the factory: POWER
##                             and both DIFFICULTY down, the other three up
##   SlotMouth                 the cartridge slot's mouth, on the panel's face
##   Port1Anchor, Port2Anchor  LEFT and RIGHT CONTROLLER on the rear plaque
##   CableAnchor               where the real one's fixed TV cable leaves the rear wall
##   DCInPort                  POWER ADAPTER's mouth (SystemPower's)
##
## The real console has no picture sockets, only that cable. The game's has the three phono
## sockets every room saved with one is wired to, and draws them on the wall over the cable's
## way out.
##
## No eject: 2600 carts pull straight out of the slot.
class_name RetroSystemModelAtari2600
extends RetroSystemModel

const _MODEL_PATH := "res://imported-assets/consoles/atari_2600/atari_2600_console.glb"

## Up the control panel, toward the back, which is ON; and out of the panel, which is up a
## seated cartridge. The panel leans 40 degrees.
const _AXIS_ON := Vector3(0.0, 0.6432, -0.7657)
const _PANEL_OUT := Vector3(0.0, 0.7657, 0.6432)
const _SWITCH_THROW := 0.006

## How far a seated cartridge is past the slot's mouth.
const _CART_INSERT_DEPTH := 0.0422

## What stands on the floor and meets a hand: the frame and the ribbed deck up to _DECK_Y, the
## raised rear from _PLATEAU_BACK_Z to _RAMP_BACK_Z at _PLATEAU_Y, and the panel's ramp from
## there down to _RAMP_FRONT_Z.
const _BODY := Vector3(0.3429, 0.054, 0.2318)
const _DECK_Y := 0.054
const _PLATEAU_Y := 0.0876
const _PLATEAU_BACK_Z := -0.1053
const _RAMP_BACK_Z := -0.062
const _RAMP_FRONT_Z := -0.022
const _PLATEAU_HALF := 0.162

## The phono sockets: video, then audio left, then audio right, along the rear wall from its
## +X end. A socket's origin is where a seated plug's is, proud of the wall (rca_port.tscn).
const _JACK_FIRST := Vector3(0.1355, 0.036, -0.1159)
const _JACK_PITCH := 0.0125
const _JACK_STANDOFF := 0.01002

var _glb: Node3D = null
var _reset_slider: VRSpringReturnSlider = null
var _cartridge_slot: Node3D = null


func _ready() -> void:
	_glb = get_node_or_null("Shell") as Node3D
	if _glb != null:
		return
	var scene := load(_MODEL_PATH) as PackedScene if ResourceLoader.exists(_MODEL_PATH) else null
	if scene == null:
		push_warning("[Atari2600Model] no %s: the placeholder box stands in" % _MODEL_PATH)
		var host := get_parent()
		var body := host.get_node_or_null("SystemBody") as MeshInstance3D if host != null else null
		if body != null:
			body.show()
		return
	_glb = scene.instantiate() as Node3D
	# MUST be "Shell": has_baked_shell() looks for exactly this, and it is how the cabinet
	# knows not to lay a SystemNameLabel across the front.
	_glb.name = "Shell"
	add_child(_glb)


## A part or a marker of the shell by its name. One the shell should have and has not is
## said, since what it carries then stays where the cabinet's box had it.
func _part(part_name: String) -> Node3D:
	if _glb == null:
		return null
	var part := _glb.find_child(part_name, true, false) as Node3D
	if part == null:
		push_warning("[Atari2600Model] the shell has no %s" % part_name)
	return part


## Where a marker is, in this model's frame.
func _at(marker: Node3D) -> Vector3:
	return to_local(marker.global_position)


func get_controller_port_count() -> int:
	return 2


func card_slot_count() -> int:
	return 0


# --- switches -------------------------------------------------------------------

func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	if eject_btn != null:
		eject_btn.set_active(false)
	if _glb == null:
		return
	_setup_power(power_btn)
	_setup_reset(reset_btn)
	_align_switch_box(get_node_or_null("PowerSwitch") as Node3D, "Switch_Power")
	_align_switch_box(get_node_or_null("ResetSwitch") as Node3D, "Switch_GameReset")


## Stand a lever's touch box up square with the panel it sits in.
##
## Both are built from the cap's WORLD AABB, and a blade lying at 40 degrees has an
## axis-aligned box half again its own size, most of it inside the ramp. Turned into the
## panel's frame it wraps the blade, and its height along the panel's NORMAL is what decides
## whether a ray reaches the lever or the shell.
##
## The box's axes: X across the panel, Y out of it, Z down the slope. Handed to the slider
## afterwards so it rides the lever: a shape that stayed put would leave a thrown lever dead
## with a hotspot beside it.
func _align_switch_box(slider: Node3D, cap_name: String) -> void:
	var cap := _part(cap_name) as MeshInstance3D
	if slider == null or cap == null or cap.mesh == null:
		return
	# By TYPE, not by name: these shapes are added unnamed at runtime.
	var col: CollisionShape3D = null
	for child in slider.get_children():
		col = child as CollisionShape3D
		if col != null:
			break
	if col == null or not (col.shape is BoxShape3D):
		return
	var panel := Basis(Vector3.RIGHT, _PANEL_OUT, Vector3.RIGHT.cross(_PANEL_OUT)).orthonormalized()
	var to_model: Transform3D = global_transform.affine_inverse() * cap.global_transform
	var bounds := MeshArraysCache.bounds(cap.mesh, Transform3D(panel.inverse(), Vector3.ZERO) * to_model)
	if bounds.size == Vector3.ZERO:
		return
	(col.shape as BoxShape3D).size = bounds.size + Vector3.ONE * 0.006
	# The slider's own origin is the cap's center with an identity basis, so the shape carries
	# both the turn and the offset back to the blade's middle.
	col.transform = Transform3D(panel, panel * bounds.get_center() - slider.position)
	var vr := slider as VRSlider
	if vr != null:
		vr.set_knob_collision(col)


## POWER: a latching two-detent slider on the shell's own lever, which is modeled at OFF, the
## slider's value 0.
func _setup_power(power_btn: VRButton) -> void:
	var cap := _part("Switch_Power") as MeshInstance3D
	if cap == null:
		return
	var slider := build_power_slider(power_btn, cap, _AXIS_ON, _SWITCH_THROW)
	if slider == null:
		return
	# From what the cabinet thinks, so a system restored powered-on does not show its switch
	# off. Read defensively: a host without the property returns null.
	var host := get_parent()
	var powered: Variant = host.get("is_powered_on") if host != null else null
	slider.set_value_no_signal(1.0 if powered is bool and powered else 0.0)


## GAME RESET: momentary, modeled up, at rest. Pushed DOWN the panel, it springs back.
func _setup_reset(reset_btn: VRButton) -> void:
	var cap := _part("Switch_GameReset") as MeshInstance3D
	if cap == null:
		return
	if reset_btn != null:
		reset_btn.set_active(false)
	var slider := VRSpringReturnSlider.new()
	slider.name = "ResetSwitch"
	slider.axis_local = -_AXIS_ON
	slider.travel = _SWITCH_THROW
	# Detents would snap the spring-back instead of letting it travel (see
	# VRSpringReturnSlider). A dwell is wrong too: Game Reset acts on the push.
	slider.steps = 0
	slider.on_hold_sec = 0.0
	slider.off_hold_sec = 0.0
	slider.collision_layer = 1 | (1 << 20)

	var ab: AABB = cap.global_transform * cap.get_aabb()
	slider.engage_radius = clampf(maxf(ab.size.x, maxf(ab.size.y, ab.size.z)) * 0.9, 0.02, 0.05)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = ab.size + Vector3.ONE * 0.006
	col.shape = box
	slider.add_child(col)
	add_child(slider)                    # _ready() runs here, before adopting
	slider.global_position = ab.get_center()
	slider.set_knob_mesh(cap)
	slider.toggle_requested.connect(_on_reset_thrown)
	_reset_slider = slider


func _on_reset_thrown() -> void:
	var host := get_parent()
	if host != null and host.has_method("reset"):
		host.reset()


# --- cartridge -------------------------------------------------------------------

## Square to the panel, its label up the slope, _CART_INSERT_DEPTH past the slot's mouth. The
## snap zone poses the cartridge by its middle.
func cart_seat_transform() -> Transform3D:
	var mouth := _part("SlotMouth")
	if mouth == null:
		return Transform3D.IDENTITY
	var up := _PANEL_OUT.normalized()
	var out := up.cross(Vector3.RIGHT).normalized()
	return Transform3D(Basis(Vector3.LEFT, up, out),
		_at(mouth) + up * (MediaDimensions.cart_size("atari2600").y * 0.5 - _CART_INSERT_DEPTH))


func configure_cartridge_slot(slot: Node3D) -> void:
	_cartridge_slot = slot
	# An authored CartSeat marker still wins, as on the other consoles.
	var seat := find_child("CartSeat", true, false) as Node3D
	if seat != null:
		slot.global_transform = seat.global_transform
	else:
		slot.transform = cart_seat_transform()
	var slot_visual := slot.get_node_or_null("SlotVisual") as MeshInstance3D
	if slot_visual:
		slot_visual.hide()


## Down the slot, along the seated cart's own -Y (connector first).
func get_cartridge_insert_direction() -> Vector3:
	return (global_transform.basis * -_PANEL_OUT).normalized()


# --- controller ports -------------------------------------------------------------

## LEFT and RIGHT CONTROLLER, square to the rear wall. This is the plug's pose turned half
## round about X, which undoes the flip its grab point carries (controller_cable.tscn): a
## plug's +Z then points into the console and its wide side is up.
func configure_controller_ports(port_zones: Array) -> void:
	for i in range(port_zones.size()):
		var zone: Node3D = port_zones[i]
		# An authored PortSeat marker still wins, as CartSeat does.
		var seat := find_child("PortSeat%d" % (i + 1), true, false) as Node3D
		if seat != null:
			zone.global_transform = seat.global_transform
			continue
		var mouth := _part("Port%dAnchor" % (i + 1)) if i < 2 else null
		if mouth != null:
			zone.transform = Transform3D(Basis(Vector3.RIGHT, PI), _at(mouth))
	hide_port_placeholders(port_zones)


# --- A/V lead ---------------------------------------------------------------------

func av_port_channels() -> Array:
	return [RcaPort.Channel.VIDEO, RcaPort.Channel.AUDIO_L, RcaPort.Channel.AUDIO_R]


## On the rear wall, each drawing its own jack. Turned half round about X: a socket takes a
## plug along its local +Z, which has to be out of the back.
func configure_av_ports(ports: Array) -> void:
	for i in ports.size():
		var port: Node3D = ports[i]
		port.position = _JACK_FIRST - Vector3(_JACK_PITCH * float(i), 0.0, _JACK_STANDOFF)
		port.rotation = Vector3(PI, 0.0, 0.0)


## Unused while this model wears sockets (RetroSystem builds no cable for it), but the attach
## point is still created and posed for every system. A rope leaves it along its local -Z,
## which is out of the back as it stands.
func configure_cable_attach(attach_point: Node3D) -> void:
	attach_point.position = _JACK_FIRST - Vector3(0.0, 0.0, _JACK_STANDOFF)
	attach_point.rotation = Vector3.ZERO


# --- placement -------------------------------------------------------------------

## The frame and deck, the raised rear, and the panel's ramp between them, so the levers on the
## panel stay in the open: one box over the whole console tops out over all six of them.
func configure_collision(host: Node3D) -> void:
	var low := AABB(Vector3(-_BODY.x * 0.5, 0.0, -_BODY.z * 0.5), _BODY)
	var rear := AABB(Vector3(-_PLATEAU_HALF, _DECK_Y, _PLATEAU_BACK_Z),
		Vector3(_PLATEAU_HALF * 2.0, _PLATEAU_Y - _DECK_Y, _RAMP_BACK_Z - _PLATEAU_BACK_Z))
	for path in ["CollisionShape3D", "PointerArea/CollisionShape3D"]:
		var col := host.get_node_or_null(path) as CollisionShape3D
		if col == null or not (col.shape is BoxShape3D):
			continue
		var parent := col.get_parent()
		_box(col, low)
		_box(_shape_named(parent, "RearPlateau"), rear)
		_build_control_panel(_shape_named(parent, "ControlPanelRamp"))


func _box(col: CollisionShape3D, box: AABB) -> void:
	var shape := BoxShape3D.new()
	shape.size = box.size
	col.shape = shape
	col.position = box.get_center()


func _shape_named(parent: Node, shape_name: String) -> CollisionShape3D:
	var col := parent.get_node_or_null(NodePath(shape_name)) as CollisionShape3D
	if col == null:
		col = CollisionShape3D.new()
		col.name = shape_name
		parent.add_child(col)
	return col


## The control panel's ramp, a wedge across the raised rear's width: a box cannot follow a
## slope.
func _build_control_panel(ramp: CollisionShape3D) -> void:
	var points := PackedVector3Array()
	for x: float in [-_PLATEAU_HALF, _PLATEAU_HALF]:
		points.append(Vector3(x, _PLATEAU_Y, _RAMP_BACK_Z))
		points.append(Vector3(x, _DECK_Y, _RAMP_FRONT_Z))
		points.append(Vector3(x, _DECK_Y, _RAMP_BACK_Z))
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	ramp.shape = hull
	ramp.position = Vector3.ZERO
