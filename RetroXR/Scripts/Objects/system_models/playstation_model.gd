## RetroSystemModelPlayStation — the original grey PlayStation, on RetroXR-models' own
## unbranded shell (imported-assets/consoles/playstation/ps1_console.glb, written by
## Tools/glb/prepare_unbranded_shells.py).
##
## Wires POWER and the green lamp in front of it, RESET, OPEN and the sprung disc lid it
## lets up, the disc seat and the turntable, both controller ports, both memory card slots
## and the flaps over them, the three phono jacks and the SERIAL I/O socket the link cable
## goes into.
##
## Every position is read off the shell's markers (ControllerPort1/2, MemoryCardSlot1/2,
## DiscSeat, VideoOutPort, AudioOutLPort, AudioOutRPort, SerialPortSeat; ACInPort is
## SystemPower's) and named parts (DiscLid, ButtonPower, ButtonReset, ButtonOpen, PowerLED,
## MemoryCardFlap1/2, Spindle). The shell stands on its feet at y = 0, centered, front
## toward +Z. Its markers carry no turn, so which way a socket faces is said here.
class_name RetroSystemModelPlayStation
extends RetroSystemModel

const _MODEL_PATH := "res://imported-assets/consoles/playstation/ps1_console.glb"

## Preloaded rather than loaded in build_serial_port, matching default_model: the
## cost is paid once for the class instead of once per console spawned.
const _SERIAL_PORT_SCENE := preload("res://Scenes/Objects/cables/psx_link_port.tscn")

## How far the serial connector's mating face stands proud of the socket's mouth, as
## default_model has it for the same connector.
const SERIAL_PROUD := 0.001

## What moves, by the shell's own figures.
const _LID_OPEN_DEG := 53.0
const BUTTON_DEPRESS_DEPTH := 0.0012
const RESET_DEPRESS_DEPTH := 0.0008
const FLAP_OPEN_DEG := 80.0
const FLAP_TIME := 0.18

## The lid's grab box, top to bottom: its dome and a finger's depth above it.
const LID_GRAB_DEPTH := 0.03

## The three phono jacks, in the order the game numbers a console's picture sockets:
## video, audio left, audio right.
const _JACKS := ["VideoOutPort", "AudioOutLPort", "AudioOutRPort"]
## Each marker is the tip of its jack's barrel, 7.3 mm out of the connector plate. The
## game's phono socket has its origin where a seated plug's is, 10.02 mm proud of its panel
## (rca_port.tscn), so a plug's shroud comes up to the plate with the barrel inside it.
const JACK_BARREL := 0.0073
const PLUG_STANDOFF := 0.01002

## How much of a seated card stands out of the front, and half a card's length: a card is
## placed by its middle.
const CARD_PROUD := 0.027
const CARD_HALF := 0.028

## Green, where the NES is red.
const LED_ENERGY := 0.0000288
const LED_COLOR := Color(0.15, 1.0, 0.25)

var _glb: Node3D = null
var _power_button: VRButton = null
## The shell's bounds in this model's frame, with the lid shut, and the shut lid's.
var _body := AABB()
var _lid_box := AABB()
var _spindle: Node3D = null
var _flaps: Array[Node3D] = [null, null]
var _flap_tweens: Array[Tween] = [null, null]
var _lid_pivot: Node3D = null
var _lid_hinge: VRSpringLatchedHinge = null
## The collision boxes that stand for the shut lid. See configure_collision.
var _lid_covers: Array[CollisionShape3D] = []


## A model built from a script has no name, and Godot gives it one that changes from run to
## run. A save finds the lid's hinge by its path from the console, which runs through here.
func _init() -> void:
	name = "PlayStationModel"


func _ready() -> void:
	_glb = get_node_or_null("Shell") as Node3D
	if _glb == null:
		var scene := load(_MODEL_PATH) as PackedScene if ResourceLoader.exists(_MODEL_PATH) else null
		if scene == null:
			push_warning("[PlayStationModel] no %s: the placeholder box stands in" % _MODEL_PATH)
			var host := get_parent()
			var body := host.get_node_or_null("SystemBody") as MeshInstance3D if host != null else null
			if body != null:
				body.show()
			return
		_glb = scene.instantiate() as Node3D
		# MUST be "Shell": has_baked_shell() looks for exactly this, and it is how the
		# cabinet knows not to lay a SystemNameLabel across the front.
		_glb.name = "Shell"
		add_child(_glb)

	_hide_seat_previews()
	_body = _bounds(_glb)
	_spindle = _part("Spindle")
	for i in 2:
		_flaps[i] = _part("MemoryCardFlap%d" % (i + 1))
	_mount_lid()

	_power_light_mesh = _part("PowerLED") as MeshInstance3D
	if _power_light_mesh != null:
		prep_power_light(Color(0.1, 1.0, 0.2), LED_COLOR, LED_ENERGY, 1.0)
		set_power_light(false)


## A part or a marker of the shell by its name. One the shell should have and has not is
## said, since what it carries then stays where the cabinet's box had it.
func _part(part_name: String) -> Node3D:
	if _glb == null:
		return null
	var part := _glb.find_child(part_name, true, false) as Node3D
	if part == null:
		push_warning("[PlayStationModel] the shell has no %s" % part_name)
	return part


## Where a marker is, in this model's frame.
func _at(marker: Node3D) -> Vector3:
	return to_local(marker.global_position)


## Bounds of a part's meshes in this model's frame, from each mesh's own box.
func _bounds(part: Node3D) -> AABB:
	var meshes: Array[Node] = part.find_children("*", "MeshInstance3D", true, false)
	if part is MeshInstance3D:
		meshes.append(part)
	var to_model := global_transform.affine_inverse()
	var acc := AABB()
	var first := true
	for n in meshes:
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var box: AABB = (to_model * mi.global_transform) * mi.get_aabb()
		acc = box if first else acc.merge(box)
		first = false
	return acc


func get_controller_port_count() -> int:
	return 2


## CD-era hardware: saves live on a removable card, not on the media. Two slots,
## as the console has.
func card_slot_count() -> int:
	return 2


## The shell models its own OPEN button and this model mounts a widget on it, so
## the cabinet must not also build a generic eject button claiming the same job.
func has_eject_button() -> bool:
	return true


# --- buttons ----------------------------------------------------------------

## POWER latches in; RESET and OPEN are momentary. All three caps are on the console's top
## and press straight down. Each button sits on the middle of its cap's top, where a
## fingertip meets it: a cap is mostly skirt, and the middle of its box is inside the case.
func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	_power_button = power_btn
	if _glb == null:
		return
	for row: Array in [[power_btn, "ButtonPower", BUTTON_DEPRESS_DEPTH],
			[reset_btn, "ButtonReset", RESET_DEPRESS_DEPTH],
			[eject_btn, "ButtonOpen", BUTTON_DEPRESS_DEPTH]]:
		var btn: VRButton = row[0]
		var cap := _part(String(row[1])) as MeshInstance3D
		if btn == null or cap == null:
			continue
		btn.depress_depth = float(row[2])
		btn.set_latched_pressed(false)
		btn.set_button_mesh(cap)   # also hides the cabinet's placeholder box
		var box := cap.get_aabb()
		btn.global_position = cap.global_transform \
			* Vector3(box.get_center().x, box.end.y, box.get_center().z)
		btn.set_depress_axis_world(-global_basis.y.normalized())
		var lbl := btn.get_node_or_null("ButtonLabel") as Label3D
		if lbl != null:
			lbl.hide()


func on_power_on() -> void:
	super()
	if _power_button != null:
		_power_button.set_latched_pressed(true)
	set_power_light(true)


func on_power_off() -> void:
	super()
	if _power_button != null:
		_power_button.set_latched_pressed(false)
	set_power_light(false)


# --- disc lid ---------------------------------------------------------------

## Mount the sprung lid: latched shut until OPEN lets it go, then up on its spring, and
## pushed back down by hand until it catches.
##
## The shell's DiscLid stands on the hinge line and opens about its own -X. VRHinge turns
## its target about +X, shut at 0 and open at a positive angle, and reads the hand's angle
## in the TARGET's frame about the TARGET's origin. So the lid is hung from a pivot on that
## origin, turned half about Y: a positive angle lifts the lid's front edge, and the frame
## the hand is measured in is the lid's own. A target standing anywhere else, or not turned,
## tracks the hand along an arc the player cannot see (a lid that would not shut when
## pushed down, once).
func _mount_lid() -> void:
	var lid := _part("DiscLid") as MeshInstance3D
	if lid == null or lid.mesh == null:
		return
	_lid_box = _bounds(lid)
	var own := lid.get_aabb()
	var half_turn := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	var shell := lid.get_parent()
	_lid_pivot = Node3D.new()
	_lid_pivot.name = "LidPivot"
	_lid_pivot.transform = lid.transform * half_turn
	shell.add_child(_lid_pivot)
	shell.remove_child(lid)
	lid.owner = null
	lid.transform = half_turn      # undoes the pivot's: the lid has not moved
	_lid_pivot.add_child(lid)

	var hinge := VRSpringLatchedHinge.new()
	hinge.name = "LidHinge"
	hinge.target = _lid_pivot
	hinge.min_deg = 0.0
	hinge.max_deg = _LID_OPEN_DEG
	hinge.start_closed = true
	# Squeeze to swing it. Nobody lifts a console by its disc lid, so the grip is
	# free to mean "close this" here.
	hinge.grip_engages = true
	hinge.collision_layer = 1 | (1 << 20)
	hinge.engage_radius = clampf(maxf(own.size.x, own.size.z) * 0.35, 0.03, 0.09)
	# Only the FREE half of the lid, away from the hinge, so a hand reaching for the lid is
	# not also grabbing the hinge line. Added before the hinge enters the tree: a lid that
	# starts latched switches its grab box off there.
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(own.size.x * 0.8, LID_GRAB_DEPTH, own.size.z * 0.5)
	col.shape = box
	hinge.add_child(col)
	# On the lid and in its frame, so the grab box and the hint ride it as it swings and sit
	# right however the console stands in the room.
	lid.add_child(hinge)
	hinge.position = Vector3(own.get_center().x, own.end.y, own.position.z + own.size.z * 0.75)
	hinge.place_hint(Vector3(0.0, 0.02, 0.0))
	hinge.rotation_changed.connect(_on_lid_swung)
	_lid_hinge = hinge


## The lid moved under a hand, or was put somewhere by a restore: tell the machine whether
## its latch is caught.
##
## Not optional. OPEN on a spring-latched lid is a LATCH RELEASE, so
## SystemTray.on_eject_pressed deliberately does nothing when it already believes the tray
## is up. Close the lid by hand without saying so and that belief never changes: the next
## press of OPEN is correctly ignored, which reads as a dead button.
##
## Gated on the hinge being LATCHED rather than on the angle, which is psp_model's rule for
## its UMD door and avoids reporting a change part-way through a drag. Both directions: a
## restore reapplies the saved angle and latch straight onto the hinge, and the machine
## heard nothing. See SystemTray.on_lid_swung.
func _on_lid_swung(_deg: float) -> void:
	_sync_lid_cover()
	var host := get_parent()
	if _lid_hinge != null and host != null and host.has_method("lid_reports_open"):
		host.lid_reports_open(not _lid_hinge.is_latched_closed(), _lid_hinge)


func has_spring_latched_lid() -> bool:
	return _lid_hinge != null


## OPEN pressed: unlatch, and let the spring take it up.
func play_open() -> void:
	if _lid_hinge != null:
		_lid_hinge.open()
	_sync_lid_cover()


func play_close() -> void:
	if _lid_hinge != null:
		_lid_hinge.latch_closed()
	_sync_lid_cover()


func get_lid_angle_deg() -> float:
	return _lid_hinge.get_rotation_deg() if _lid_hinge != null else -1.0


## Restore a saved lid pose with no animation — a restore is a state the room was
## already in, not something the player just did.
##
## The LATCH comes back with the pose. A lid posed open over a caught latch has its grab
## box disabled: no glyph, no grab, no wheel, so the player could never close it again. One
## saved part of the way has no hand on it any more, so it comes back shut or on its spring,
## whichever it was nearer.
func set_lid_angle_deg(open_deg: float) -> void:
	if _lid_hinge == null:
		return
	var open := open_deg > _LID_OPEN_DEG * 0.5
	_lid_hinge.set_state_remote(clampf(open_deg, 0.0, _LID_OPEN_DEG) if open else 0.0, not open, false)
	_sync_lid_cover()


## The latch is the lid's one open-or-shut fact, and what set_lid_angle_deg set.
func is_lid_open() -> bool:
	return _lid_hinge != null and not _lid_hinge.is_latched_closed()


# --- disc -------------------------------------------------------------------

## DiscSeat is the top of the turntable on the spindle's axis, where a disc's underside
## rests. A disc is placed by its middle, so it sits half its own thickness above that. It
## rests on the base and only the lid swings, so nothing carries it (get_disc_lid_pivot
## stays null, unlike the PSP's flip-open door).
func configure_cartridge_slot(slot: Node3D) -> void:
	var seat := _part("DiscSeat")
	if seat != null:
		slot.global_transform = seat.global_transform \
			* Transform3D(Basis.IDENTITY, Vector3(0.0, RetroDisc.THICKNESS * 0.5, 0.0))
	var slot_visual := slot.get_node_or_null("SlotVisual") as MeshInstance3D
	if slot_visual != null:
		slot_visual.hide()


## Straight down onto the spindle.
func get_cartridge_insert_direction() -> Vector3:
	return -global_transform.basis.y.normalized()


## The turntable and its hub turn with the motor: the hub stands in the disc's center hole,
## so a platter turning round a still one shows. The part's origin is on the spindle's axis.
## The ramp, and that it is spinning at all, are RetroSystem's.
func spin_disc_mechanism(radians: float) -> void:
	if _spindle != null:
		_spindle.rotate_object_local(Vector3.UP, radians)


# --- controller ports & memory cards ----------------------------------------

## On each socket's mouth: a plug's origin is its mating face, so its collar lands flush
## with the molding.
##
## The zone is not the plug's pose. XRTools aligns a plug's SnapGrabPoint — which carries
## its own 180-degree flip about X (controller_cable.tscn) — to the zone, so a front-facing
## socket needs a ROLL of 180 about Z, not a yaw: composed with the grab flip, a roll sends
## the plug's connector into the shell and keeps it upright, while a yaw sends the connector
## back out and turns the plug over.
func configure_controller_ports(port_zones: Array) -> void:
	for i in mini(port_zones.size(), get_controller_port_count()):   # the rest are a multitap's
		var zone: Node3D = port_zones[i]
		var mouth := _part("ControllerPort%d" % (i + 1))
		if mouth == null:
			continue
		zone.position = _at(mouth)
		zone.rotation_degrees = Vector3(0.0, 0.0, 180.0)
	hide_port_placeholders(port_zones)


## On the slot's axis with NO turn, and in particular not the roll the controller ports
## take: a memory card has no grab point for a roll to compose with, so one simply turns the
## card over. It mates along its own -Z, which is already into the console. Its middle goes
## where CARD_PROUD of it is left standing out of the mouth.
func configure_memory_card_slot(slot: Node3D, index: int) -> void:
	if _glb == null or slot == null or index < 0 or index > 1:
		return
	var mouth := _part("MemoryCardSlot%d" % (index + 1))
	if mouth == null:
		return
	slot.position = _at(mouth) + Vector3(0.0, 0.0, CARD_PROUD - CARD_HALF)
	slot.rotation_degrees = Vector3.ZERO
	var zone := slot as XRToolsSnapZone
	if zone == null or _flaps[index] == null:
		return
	zone.has_picked_up.connect(func(_what: Variant) -> void: _swing_flap(index, true))
	zone.has_dropped.connect(func() -> void: _swing_flap(index, false))
	if is_instance_valid(zone.picked_up_object):
		_flaps[index].rotation.x = deg_to_rad(FLAP_OPEN_DEG)


## The flap over a card slot, about +X through its top edge: the lower edge goes up into the
## slot as a card goes in, and falls back as it comes out.
func _swing_flap(index: int, open: bool) -> void:
	var flap := _flaps[index]
	if flap == null or not is_inside_tree():
		return
	if _flap_tweens[index] != null and _flap_tweens[index].is_valid():
		_flap_tweens[index].kill()
	_flap_tweens[index] = create_tween()
	_flap_tweens[index].tween_property(flap, "rotation:x",
		deg_to_rad(FLAP_OPEN_DEG) if open else 0.0, FLAP_TIME)


# --- A/V --------------------------------------------------------------------

## The SERIAL I/O socket, on the shell's own (SerialPortSeat is its mouth). The shell molds
## the socket, so the port's recess and legend are switched off and it only marks the seat.
##
## Turned relative to the CONSOLE, not to the room: a world rotation here twisted the socket
## off the panel of any console not standing dead ahead, and a lead seated crooked. The half
## turn about X points the socket's +Z out of the panel, as configure_av_ports does.
func build_serial_port(host: Node3D, systemid: String) -> void:
	var info := SystemInfo.for_system(systemid)
	if info == null or not info.serial_port:
		return
	var mouth := _part("SerialPortSeat")
	if mouth == null:
		return
	var port := _SERIAL_PORT_SCENE.instantiate() as Node3D
	if port == null:
		return
	host.add_child(port)
	port.set("show_legend", false)
	port.set("show_recess", false)
	port.global_transform = global_transform * Transform3D(Basis(Vector3.RIGHT, PI),
		_at(mouth) + Vector3(0.0, 0.0, -SERIAL_PROUD))


## Three molded phono jacks on the rear, so the console wears sockets and no
## captive lead — the player runs a composite lead to the set, as you did.
func av_port_channels() -> Array:
	return [RcaPort.Channel.VIDEO, RcaPort.Channel.AUDIO_L, RcaPort.Channel.AUDIO_R]


## Turned 180 about X, NOT left at identity like the cable attach point below: a rope leaves
## an attach point along its local -Z, while a socket RECEIVES a plug along its local +Z.
func configure_av_ports(ports: Array) -> void:
	if _glb == null:
		return
	for i in mini(ports.size(), _JACKS.size()):
		var tip := _part(_JACKS[i])
		if tip == null:
			continue
		var port := ports[i] as Node3D
		port.global_transform = global_transform * Transform3D(Basis(Vector3.RIGHT, PI),
			_at(tip) + Vector3(0.0, 0.0, JACK_BARREL - PLUG_STANDOFF))
		port.set("show_jack", false)


## Unused while the shell wears sockets — RetroSystem builds no cable for it — but
## the attach point is still created and posed for every system. The rear faces -Z and a
## rope leaves along its own -Z, so identity already trails the cord straight out the back.
func configure_cable_attach(attach_point: Node3D) -> void:
	var rear := _part(_JACKS[0])
	if rear != null:
		attach_point.global_position = rear.global_position
	attach_point.rotation = Vector3.ZERO


# --- placement ---------------------------------------------------------------

## Four boxes that together are the shell: the case up to the turntable, the wing either
## side of the lid with its buttons on it, and the lid over the well between them.
##
## The lid's box is switched off while the lid is up. Left standing it is a slab of air over
## the open well, and the desktop pointer takes the first thing it meets: every aim at a
## disc on the turntable gave the console, and the disc could not be taken out.
func configure_collision(host: Node3D) -> void:
	if _glb == null:
		return
	var seat := _part("DiscSeat")
	var top := _body.end.y
	var case_mesh := _part("Body")
	var wing_top := _bounds(case_mesh).end.y if case_mesh != null else top
	var deck := _at(seat).y if seat != null and _lid_hinge != null else top
	var left := _lid_box.position.x
	var right := _lid_box.end.x
	for path in ["CollisionShape3D", "PointerArea/CollisionShape3D"]:
		var col := host.get_node_or_null(path) as CollisionShape3D
		if col == null or not (col.shape is BoxShape3D):
			continue
		_fit(col, AABB(_body.position, Vector3(_body.size.x, deck - _body.position.y, _body.size.z)))
		if deck >= top:
			continue
		var body := col.get_parent()
		_fit(_shape(body, "WingLCollisionShape3D"), AABB(Vector3(_body.position.x, deck, _body.position.z),
			Vector3(left - _body.position.x, wing_top - deck, _body.size.z)))
		_fit(_shape(body, "WingRCollisionShape3D"), AABB(Vector3(right, deck, _body.position.z),
			Vector3(_body.end.x - right, wing_top - deck, _body.size.z)))
		var cover := _shape(body, "LidCollisionShape3D")
		_fit(cover, AABB(Vector3(left, deck, _body.position.z),
			Vector3(right - left, top - deck, _body.size.z)))
		if not _lid_covers.has(cover):
			_lid_covers.append(cover)
	_sync_lid_cover()


## A further shape on the same body as the cabinet's own. Named, so a second
## call finds the one already there.
func _shape(body: Node, shape_name: String) -> CollisionShape3D:
	var col := body.get_node_or_null(shape_name) as CollisionShape3D
	if col == null:
		col = CollisionShape3D.new()
		col.name = shape_name
		body.add_child(col)
	return col


## Make `col` the box `bounds`, given in this model's frame, which is the cabinet's own. A
## box of its own: the scene's shape is shared by every console.
func _fit(col: CollisionShape3D, bounds: AABB) -> void:
	var box := BoxShape3D.new()
	box.size = bounds.size
	col.shape = box
	col.position = bounds.get_center()


## The lid's box stands only while the latch is caught.
func _sync_lid_cover() -> void:
	var shut := _lid_hinge == null or _lid_hinge.is_latched_closed()
	for cover in _lid_covers:
		cover.set_deferred("disabled", not shut)
