## RetroSystemModelGenesis — the Sega Genesis / Mega Drive, Model 2 (MK-1631), on
## RetroXR-models' own unbranded shell (imported-assets/consoles/genesis/genesis_console.glb,
## written by Tools/glb/prepare_unbranded_shells.py).
##
## Wires POWER and RESET with the lamp between them, the two front pad ports, the top
## cartridge slot and its doors, and the rear A/V OUT. Both buttons are push caps on the
## Model 2, not slides: POWER latches in, RESET is momentary. The A/V OUT is Sega's own 9-pin
## mini-DIN socket, and the lead is a separate object (genesis_av_cable.tscn), not a captive
## cord.
##
## The shell stands on its feet at y = 0, centered, front toward +Z. Its parts and markers:
##   ButtonPower, ButtonReset, PowerLight   the caps and the lamp's slits, in the front channel
##   SlotFlapFront, SlotFlapRear            the slot's doors, each on its hinge
##   ExpansionLid, EdgeCover                what comes off the right side for a Sega CD
##   CartAnchor                             the middle of a seated cartridge
##   Port1Anchor, Port2Anchor, AvOutAnchor  the sockets' mouths
##   DCInPort                               the DC jack's mouth (SystemPower's)
##
## No eject: a Genesis cart pulls straight up out of the slot.
class_name RetroSystemModelGenesis
extends RetroSystemModel

const _MODEL_PATH := "res://imported-assets/consoles/genesis/genesis_console.glb"
const BUTTON_DEPRESS_DEPTH := 0.002

## The lamp: red, as the NES's.
const _LAMP_COLOR := Color(1.0, 0.05, 0.0)
const _LAMP_GLOW := Color(1.0, 0.09, 0.03)
const _LAMP_GLOW_ENERGY := 0.000108
const _LAMP_LIT := 3.0

var _glb: Node3D = null
var _power_button: VRButton = null


func _ready() -> void:
	var baked := get_node_or_null("Shell") as Node3D
	if baked != null:
		_glb = baked
	else:
		if not ResourceLoader.exists(_MODEL_PATH):
			push_warning("[GenesisModel] %s missing — using placeholder box" % _MODEL_PATH)
			var host := get_parent()
			if host:
				var body := host.get_node_or_null("SystemBody") as MeshInstance3D
				if body:
					body.show()
			return
		var scene := load(_MODEL_PATH) as PackedScene
		if scene == null:
			push_warning("[GenesisModel] failed to load %s" % _MODEL_PATH)
			return
		_glb = scene.instantiate() as Node3D
		# MUST be "Shell" — has_baked_shell() looks for it, and it is what keeps a
		# SystemNameLabel off a console that carries its own moulding.
		_glb.name = "Shell"
		add_child(_glb)


func _shell_mesh(mesh_name: String) -> MeshInstance3D:
	return _glb.find_child(mesh_name, true, false) as MeshInstance3D if _glb != null else null


## A marker's place in this model's frame, or `fallback` on a shell without it.
func _mark_at(marker_name: String, fallback: Vector3) -> Vector3:
	var marker := _glb.find_child(marker_name, true, false) as Node3D if _glb != null else null
	if marker == null or not marker.is_inside_tree():
		print("[GenesisModel] the shell has no %s: %s stands in" % [marker_name, fallback])
		return fallback
	return to_local(marker.global_position)


func _mesh_center(mesh: MeshInstance3D) -> Vector3:
	return mesh.global_transform * mesh.get_aabb().get_center()


func get_controller_port_count() -> int:
	return 2


func card_slot_count() -> int:
	return 0


# --- buttons ----------------------------------------------------------------------

## Both caps are pressed straight down into the channel they sit in.
func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	if eject_btn != null:
		eject_btn.set_active(false)
	_power_button = power_btn
	var down: Vector3 = -global_transform.basis.y.normalized()
	for pair: Array in [[power_btn, "ButtonPower"], [reset_btn, "ButtonReset"]]:
		var btn: VRButton = pair[0]
		if btn == null:
			continue
		btn.depress_depth = BUTTON_DEPRESS_DEPTH
		btn.set_latched_pressed(false)
		var cap := _shell_mesh(pair[1])
		if cap != null:
			btn.set_button_mesh(cap)   # also hides the placeholder box
			btn.global_position = _mesh_center(cap)
			btn.set_depress_axis_world(down)
		var lbl := btn.get_node_or_null("ButtonLabel") as Label3D
		if lbl != null:
			lbl.hide()
	_power_light_mesh = _shell_mesh("PowerLight")
	if _power_light_mesh != null:
		prep_power_light(_LAMP_COLOR, _LAMP_GLOW, _LAMP_GLOW_ENERGY, _LAMP_LIT)
		set_power_light(false)


func on_power_on() -> void:
	super()
	set_power_light(true)
	if _power_button != null:
		_power_button.set_latched_pressed(true)


func on_power_off() -> void:
	super()
	set_power_light(false)
	if _power_button != null:
		_power_button.set_latched_pressed(false)


# --- cartridge --------------------------------------------------------------------

## A seated cartridge: the shell's CartAnchor is the middle of one, and its bottom edge comes
## down to _CART_BOTTOM_Y, whatever the height of the cartridge the game draws. 21.5 mm of it
## is inside the slot's ring -- a Mega Drive II photographed with a cart in shows 20-23 mm --
## and the rest stands out of the slot, label to the front. The 32X's plug seats the same way
## (its `connector` is this seat), which is what leaves it standing ~13 mm over the ring on
## Sega's spacer, the "half an inch" owners describe.
const _CART_BOTTOM_Y := 0.0375
const _CART_ANCHOR := Vector3(0.0, 0.071, -0.034)

## How far each door swings down, in degrees, once a cart is in: flat against the slot's wall.
## Each is 9.2 mm deep, and any less leaves its edge in the 18.4 mm mouth, through the face of
## a 17 mm cartridge. They meet in the middle of the mouth and fold in about their outer edges,
## so the front one turns about -X and the rear one about +X.
const _FLAP_OPEN_DEG := 90.0
const _FLAP_SWING_SEC := 0.12

var _flap_tween: Tween = null


func cart_seat_transform() -> Transform3D:
	var h: float = MediaDimensions.cart_size("genesis").y
	var at := _mark_at("CartAnchor", _CART_ANCHOR)
	return Transform3D(Basis.IDENTITY, Vector3(at.x, _CART_BOTTOM_Y + h * 0.5, at.z))


func configure_cartridge_slot(slot: Node3D) -> void:
	var seat := find_child("CartSeat", true, false) as Node3D
	if seat != null:
		slot.global_transform = seat.global_transform
	else:
		slot.transform = cart_seat_transform()
	var slot_visual := slot.get_node_or_null("SlotVisual") as MeshInstance3D
	if slot_visual:
		slot_visual.hide()


func get_cartridge_insert_direction() -> Vector3:
	return -global_transform.basis.y.normalized()


func play_cartridge_insert(_cartridge: Node3D, _slot: Node3D) -> void:
	_swing_flaps(1.0)


func play_cartridge_eject(_cartridge: Node3D, _slot: Node3D) -> void:
	_swing_flaps(0.0)


func _swing_flaps(open: float) -> void:
	var front := _shell_mesh("SlotFlapFront")
	var rear := _shell_mesh("SlotFlapRear")
	if front == null or rear == null:
		return
	if _flap_tween != null and _flap_tween.is_valid():
		_flap_tween.kill()
	var angle := deg_to_rad(_FLAP_OPEN_DEG) * open
	_flap_tween = create_tween().set_parallel(true)
	_flap_tween.tween_property(front, "rotation:x", -angle, _FLAP_SWING_SEC)
	_flap_tween.tween_property(rear, "rotation:x", angle, _FLAP_SWING_SEC)


# --- controller ports -------------------------------------------------------------

## The two DE-9 sockets on the front face, port 1 on the player's left: the shell's mouths, and
## a plug's pose this far inside one, as on the NES.
const _PORT_MOUTH := [Vector3(-0.016, 0.0215, 0.1048), Vector3(0.016, 0.0215, 0.1048)]
const _PLUG_INSET := 0.0055
## Offered at the mouth rather than already inside it.
const _PLUG_PROUD := 0.012


func configure_controller_ports(port_zones: Array) -> void:
	for i in range(port_zones.size()):
		var zone: Node3D = port_zones[i]
		var seat := find_child("PortSeat%d" % (i + 1), true, false) as Node3D
		if seat != null:
			zone.global_transform = seat.global_transform
		elif i < _PORT_MOUTH.size():
			zone.position = _mark_at("Port%dAnchor" % (i + 1), _PORT_MOUTH[i]) - Vector3(0.0, 0.0, _PLUG_INSET)
			# Front-facing: a ROLL of 180 about Z, as on the NES. The plug's
			# SnapGrabPoint carries its own 180 about X, and composed with it the
			# roll sends the connector into the shell with the plug upright.
			zone.rotation_degrees = Vector3(0, 0, 180)
		zone.preview_offset = Vector3(0, 0, _PLUG_PROUD)
	hide_port_placeholders(port_zones)


# --- A/V OUT ----------------------------------------------------------------------

## The mouth of the 9-pin A/V OUT on the rear panel. The DC jack is 18 mm further toward -X,
## clear of the lead's head.
const _AV_OUT := Vector3(-0.023, 0.016, -0.1045)
## Off the panel by half a millimetre, so the plug's head — whose origin is its front
## face, the face that stops on the panel — is never coplanar with the case.
const _AV_PROUD := 0.0005


## A socket, not a captive lead: the Model 2 shipped its A/V cable loose, a 9-pin
## mini-DIN at this end and three phonos at the set (genesis_av_cable.tscn). The
## channel list is the stereo trio — the machine's sound is stereo — and multi-way
## says all three leave through one hole, so the cabinet builds a MultiAvPort
## taking "genesis_av_plug" (genesis_av_port.tscn) and no
## cable of its own.
func av_port_channels() -> Array:
	return [RcaPort.Channel.VIDEO, RcaPort.Channel.AUDIO_L, RcaPort.Channel.AUDIO_R]


func av_ports_are_multi_way() -> bool:
	return true


## Its own socket, not either Nintendo one: only the Genesis lead's plug group fits.
func av_multi_port_scene() -> String:
	return "res://Scenes/Objects/system_models/genesis/genesis_av_port.tscn"


## Rotated 180 degrees about X, as the 2600's rear sockets are: a socket receives its
## plug along its own +Z, and the rear panel faces -Z, so identity would face the
## socket into the console and seat the plug backwards.
func configure_av_ports(ports: Array) -> void:
	if ports.is_empty():
		return
	var port := ports[0] as Node3D
	port.position = _mark_at("AvOutAnchor", _AV_OUT) - Vector3(0.0, 0.0, _AV_PROUD)
	port.rotation = Vector3(PI, 0.0, 0.0)


## Unused while this model wears a socket — RetroSystem builds no cable for it — but
## the attach point is still created and posed for every system.
func configure_cable_attach(attach_point: Node3D) -> void:
	attach_point.position = _mark_at("AvOutAnchor", _AV_OUT)
	attach_point.rotation = Vector3.ZERO


# --- PHONES ------------------------------------------------------------------------

## The Model 1's PHONES jack, where its shell marks it (`PhonesAnchor`, the 3.5 mm
## stereo jack on the front's left: RetroXR-models sega/genesis/console, which the
## xenu.genesis1 mod wears on this model). The Model 2 has none: its shell has no such
## marker and this is {}. The jack is how a Model 1's sound reaches a Sega CD Model 2's
## LINE OUT, through Sega's sound mixing cable into the drive's MIXING input
## (ExpansionAudio); headphones in it play the machine's sound as any jack's do.
func headphone_jack() -> Dictionary:
	var anchor := _glb.find_child("PhonesAnchor", true, false) as Node3D if _glb != null else null
	if anchor == null or not anchor.is_inside_tree():
		return {}
	# The front face's outward normal: the shell faces +Z.
	return {"position": to_local(anchor.global_position), "normal": Vector3(0.0, 0.0, 1.0), "drawn": true}


## A Genesis with PHONES has the A/V OUT too: both are built.
func phones_with_av_ports() -> bool:
	return not headphone_jack().is_empty()


# --- placement --------------------------------------------------------------------

## The foot goes at the console's RIGHT side, where its expansion edge is (behind the
## panel that comes off for a Sega CD), half way along its depth and on its underside:
## a Sega CD Model 2 seats it there against its drive's left wall, so a Model 2 (220
## wide) and a Model 1 (280, the xenu.genesis1 mod's, which extends this model) both
## stand where theirs would. A Model 1 Sega CD would take the same edge.
func expansion_foot(aabb: AABB) -> Vector3:
	return Vector3(aabb.end.x, aabb.position.y, aabb.get_center().z)


## A Sega CD takes the console's expansion edge through its right side, where a small lid and
## the edge's own cover come off for it.
func on_units_changed(ids: Array) -> bool:
	for part_name: String in ["ExpansionLid", "EdgeCover"]:
		var part := _shell_mesh(part_name)
		if part != null:
			part.visible = not ids.has("sega_cd")
	return super(ids)


## The shell is 220 x 59 x 212 mm. Two boxes, as on the 2600: the body to just under the floor
## of the channel across the front, where the caps and the lamp are, and the deck above it only
## behind that channel. One box over the lot tops out above both caps and puts shell in front
## of them from every angle. The dome round the slot stands out of the deck's.
const BODY_SIZE := Vector3(0.220, 0.037, 0.21225)
const DECK_TOP_Y := 0.048
const DECK_FRONT_Z := 0.059


func configure_collision(host: Node3D) -> void:
	var back := -BODY_SIZE.z * 0.5
	var parts := [
		["", AABB(Vector3(-BODY_SIZE.x * 0.5, 0.0, back), BODY_SIZE)],
		["RearDeck", AABB(Vector3(-BODY_SIZE.x * 0.5, BODY_SIZE.y, back),
			Vector3(BODY_SIZE.x, DECK_TOP_Y - BODY_SIZE.y, DECK_FRONT_Z - back))],
	]
	for path in ["CollisionShape3D", "PointerArea/CollisionShape3D"]:
		var col := host.get_node_or_null(path) as CollisionShape3D
		if col == null or not (col.shape is BoxShape3D):
			continue
		var parent := col.get_parent()
		for part in parts:
			var part_name: String = part[0]
			var a: AABB = part[1]
			var target := col
			if not part_name.is_empty():
				target = parent.get_node_or_null(NodePath(part_name)) as CollisionShape3D
				if target == null:
					target = CollisionShape3D.new()
					target.name = part_name
					parent.add_child(target)
			var shape := BoxShape3D.new()
			shape.size = a.size
			target.shape = shape
			target.position = a.get_center()
