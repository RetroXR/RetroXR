## RetroSystemModelNintendo64 — the console in RetroXR-models' own unbranded shell
## (nintendo/n64/console, brought in by Tools/glb/prepare_n64_hardware.py): 260 x 190 mm
## on the table, 73 mm to the crown of the hump, its badge blank. The scene's markers are
## the shell's own, at the paths the game reads.
##
## The xenu.n64 mod EXTENDS this class with a shell of its own, also a child named "Shell",
## and calls super in most hooks. So whatever moves this scene's own shell asks for it by
## its file first (_own_shell, _own_part), and what the mod relied on stays as it was.
##
## The bay is the point, and it works the way the hardware does: on TOP of the
## console, in front of the cartridge slot, under a small plastic lid that PULLS
## OFF. Not a hinged door -- the real cover is a separate piece you lift away and
## put down, which is why it is an ExpansionCover pickable rather than a VRHinge
## flap. So the whole sequence a player performs is the real one: pull the cover
## off and set it down, pull the Jumper Pak out, push the Expansion Pak in, put
## the cover back on.
##
## RetroSystem always builds the generic roof-centred ExpansionSocket first
## (_build_expansion_hardware), already the right FACE for this -- the override
## below only moves it forward off the cartridge deck onto ExpansionSeat, and
## adds the cover slot whose occupancy gates it. With the lid on, the socket is
## shut and out of sight; nothing can reach the pak, which is exactly what the
## lid is for.
class_name RetroSystemModelNintendo64
extends RetroSystemModelDefault


const SNAP_ZONE_SCENE := preload("res://addons/godot-xr-tools/objects/snap_zone.tscn")

const _SHELL_FILE := "res://imported-assets/consoles/nintendo_64/n64_console.glb"
## The opening in the floor a 64DD's plug goes up into (Nintendo64DD.COVER_SOCKET).
const _EXT_SOCKET := "n64_ext"

## How far POWER slides back to ON, and RESET goes down.
const _POWER_THROW := 0.003
const _RESET_THROW := 0.002
## The deck round the two keys: only what stands above it can be reached.
const _KEY_FOOT := 0.0555
const _KEY_REACH := 0.010
const _FLAP_OPEN := deg_to_rad(78.0)
const _FLAP_SECONDS := 0.12
const _LAMP_COLOR := Color(1.0, 0.08, 0.05)
const _LAMP_ENERGY := 2.2

var _expansion_socket: XRToolsSnapZone = null
var _cover_slot: XRToolsSnapZone = null
var _flaps_moving: Tween = null


## The game's own shell, or null on a model that extends this one with another.
func _own_shell() -> Node3D:
	var shell := get_node_or_null("Shell") as Node3D
	return shell if shell != null and shell.scene_file_path == _SHELL_FILE else null


## A part of the game's own shell, or null on a model that extends this one.
func _own_part(part_name: String) -> MeshInstance3D:
	var shell := _own_shell()
	return shell.get_node_or_null(part_name) as MeshInstance3D if shell != null else null


## The case is drawn here, so the cabinet drops its own 0.3 x 0.1 x 0.25 box: its top
## face would seal the expansion bay over. RetroSystemModelDefault says false (it
## dresses the cabinet's box); this says what the base class does.
func brings_own_body() -> bool:
	return true


## With the cabinet's box hidden, its collision is resized to this case, or a hand grabs
## empty air around a smaller machine. The case is STEPPED, so it takes three boxes: the
## base over the whole footprint, a body to the height of the deck round the keys, and
## the hump over the expansion bay.
##
## One box to the full 73 mm made POWER and RESET unclickable: it stood as solid
## collision over both, and InteractionResolver returned the console for a ray aimed at
## either. DevTools/models/shell_enclosure_audit.tscn measures that; run it after
## touching these.
const _BASE_BOX := AABB(Vector3(-0.13, 0.0, -0.095), Vector3(0.26, 0.045, 0.19))
const _SHOULDER_BOX := AABB(Vector3(-0.11, 0.0, -0.09), Vector3(0.22, 0.053, 0.165))
const _HUMP_BOX := AABB(Vector3(-0.03, 0.0, 0.012), Vector3(0.06, 0.068, 0.07))


func configure_collision(host: Node3D) -> void:
	for path in ["CollisionShape3D", "PointerArea/CollisionShape3D"]:
		var col := host.get_node_or_null(path) as CollisionShape3D
		if col == null or not (col.shape is BoxShape3D):
			continue
		col.shape = col.shape.duplicate()
		(col.shape as BoxShape3D).size = _BASE_BOX.size
		col.position = _BASE_BOX.get_center()
		_add_case_box(col.get_parent() as CollisionObject3D, "ShoulderCollisionShape3D", _SHOULDER_BOX)
		_add_case_box(col.get_parent() as CollisionObject3D, "DeckCollisionShape3D", _HUMP_BOX)


## Another shape on the same body. Named, so a rebuild does not stack a fresh one on it.
func _add_case_box(body: CollisionObject3D, box_name: String, box: AABB) -> void:
	if body == null or body.has_node(box_name):
		return
	var col := CollisionShape3D.new()
	col.name = box_name
	var shape := BoxShape3D.new()
	shape.size = box.size
	col.shape = shape
	body.add_child(col)
	col.position = box.get_center()


## The cabinet authors its ports and buttons on the faces of the 0.3 x 0.1 x 0.25 box it
## draws for a model with no body of its own, so left alone all six hang in the air off
## this case. Both hooks below put them back onto real faces.
func configure_controller_ports(port_zones: Array) -> void:
	for i in port_zones.size():
		var zone := port_zones[i] as Node3D
		if zone == null:
			continue
		var seat := get_node_or_null("Front/PortSeat%d" % (i + 1)) as Node3D
		if seat != null:
			zone.global_transform = seat.global_transform
	# The shell has its own sockets, numbered in dots.
	if _own_shell() != null:
		hide_port_placeholders(port_zones)


## On this shell the controls are its own two keys. On a model that extends this one they
## are the cabinet's caps, at its markers and shrunk to its size.
func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	super(power_btn, reset_btn, eject_btn)
	_seat_button(power_btn, "Front/PowerSeat")
	_seat_button(reset_btn, "Front/ResetSeat")
	_take_key(power_btn, "PowerSwitch", _POWER_THROW, -global_basis.z.normalized())
	_take_key(reset_btn, "ResetButton", _RESET_THROW, -global_basis.y.normalized())
	_find_lamp()


## The control put on one of the case's keys: it stands on the middle of what shows of
## the key, its box is that much, and pressing it moves the key.
func _take_key(btn: VRButton, key_name: String, throw: float, way: Vector3) -> void:
	var key := _own_part(key_name)
	if btn == null or key == null:
		return
	var shows := key.transform * key.get_aabb()
	var top := shows.end.y
	shows.position.y = _KEY_FOOT
	shows.size.y = top - _KEY_FOOT
	btn.scale = Vector3.ONE
	btn.depress_depth = throw
	btn.set_latched_pressed(false)
	btn.set_button_mesh(key)
	btn.position = btn.get_parent_node_3d().global_transform.affine_inverse() * global_transform \
			* Vector3(shows.get_center().x, top, shows.get_center().z)
	btn.trigger_radius = _KEY_REACH
	btn.set_depress_axis_world(way)
	var col := btn.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null:
		var shape := BoxShape3D.new()
		shape.size = shows.size + Vector3.ONE * 0.003
		col.shape = shape
		col.position = Vector3(0.0, -shows.size.y * 0.5, 0.0)
	var legend := btn.get_node_or_null("ButtonLabel") as Label3D
	if legend != null:
		legend.hide()


## The lamp's lens gets a material of its own, so lighting it lights no other console's.
func _find_lamp() -> void:
	var lens := _own_part("PowerLED")
	if lens == null or not _power_light_mats.is_empty():
		return
	var own := lens.get_active_material(0) as StandardMaterial3D
	if own == null:
		push_warning("[N64] the power lamp has no material to light")
		return
	var lit := own.duplicate() as StandardMaterial3D
	lit.emission_enabled = true
	lit.emission = _LAMP_COLOR
	lit.emission_energy_multiplier = 0.0
	lens.set_surface_override_material(0, lit)
	_power_light_mats.append(lit)
	_power_light_energy = _LAMP_ENERGY


## POWER is a slide that stays where it is put; it goes with the machine, whoever
## switched it.
func on_power_on() -> void:
	super()
	if _own_shell() != null and _power_btn != null:
		_power_btn.set_latched_pressed(true)
	set_power_light(true)


func on_power_off() -> void:
	super()
	if _own_shell() != null and _power_btn != null:
		_power_btn.set_latched_pressed(false)
	set_power_light(false)


func _seat_button(btn: Node3D, seat_path: String) -> void:
	if btn == null:
		return
	var seat := get_node_or_null(seat_path) as Node3D
	if seat == null:
		return
	btn.global_transform = seat.global_transform
	btn.scale = Vector3(0.45, 0.45, 0.45)


## ONE socket, not three. An N64's picture and both audio channels leave through a
## single AV MULTI OUT shell; the trio of phonos is on the far end of the lead, at
## the television.
##
## The channel LIST is still the stereo trio inherited from the default model --
## that is what says this machine's sound is stereo and which speaker each cord
## feeds. Only the packaging differs, which is the whole of what this says.
##
## It also deletes the derived AvLegend, and that is the reason this changed rather
## than a tidy-up done alongside it. The plate is 39.6 mm tall and hangs 28.8 mm
## below the row it labels; on a 45 mm base its bottom third sank through the case
## and the table. SystemAvPorts._print_legend skips a multi-way machine, so modelling the real
## rear removes the plate instead of shrinking it.
func av_ports_are_multi_way() -> bool:
	return true


## The N64's own socket, not the Wii's. The shell is the same 12-pin Multi Out --
## Nintendo used one from the Super Nintendo to the Wii -- but the Wii moved the
## signals to different pins, so an RVL-009 gives no picture here and the SNS-008
## this port takes gives none there. n64_av_port.gd's plug group is where that is
## enforced; naming the scene here is what stops the cabinet handing this machine
## the Wii's hole.
func av_multi_port_scene() -> String:
	return "res://Scenes/Objects/system_models/nintendo_64/n64_av_port.tscn"


## Seat that socket on the marker the scene authored, which carries its BASIS as
## well as its place. That is the difference from the phono row this replaced: those
## were seated by position and then turned here with a blanket rotation, which a
## round jack does not mind and a keyed tongue does. Setting rotation after the seat
## would throw the marker's roll away and put the key in upside down -- see the
## AvSeat note in nintendo_64_primitive.tscn for why no render of an EMPTY socket
## can catch that.
##
## Pushed out along the seat's own +Z by nothing: unlike the Wii, whose marker sits
## on the panel plane, this one is already authored at the 2 mm proud offset.
func configure_av_ports(ports: Array) -> void:
	if ports.is_empty():
		return
	var port := ports[0] as Node3D
	var seat := get_node_or_null("Rear/AvSeat") as Node3D
	if port == null or seat == null:
		return
	port.global_transform = seat.global_transform
	# The shell has the socket itself; the port's drawn one stood out of it as a plug.
	if _own_shell() != null:
		for child in port.get_children():
			if child is MeshInstance3D or (child is Node3D and str(child.name).ends_with("AvJack")):
				(child as Node3D).hide()


func configure_cartridge_slot(slot: Node3D) -> void:
	var seat := get_node_or_null("CartSeat") as Node3D
	if seat != null:
		slot.global_transform = seat.global_transform
	var v := slot.get_node_or_null("SlotVisual") as MeshInstance3D
	if v != null:
		v.visible = false


func play_cartridge_insert(_cartridge: Node3D, _slot: Node3D) -> void:
	_move_flaps(_FLAP_OPEN)


func play_cartridge_eject(_cartridge: Node3D, _slot: Node3D) -> void:
	_move_flaps(0.0)


## The slot's two dust flaps, each hinged on its long edge, pushed down by a cartridge.
func _move_flaps(open: float) -> void:
	var front := _own_part("CartridgeFlapFront")
	var rear := _own_part("CartridgeFlapRear")
	if front == null or rear == null:
		return
	if _flaps_moving != null:
		_flaps_moving.kill()
	_flaps_moving = create_tween().set_parallel()
	_flaps_moving.tween_property(front, "rotation:x", -open, _FLAP_SECONDS)
	_flaps_moving.tween_property(rear, "rotation:x", open, _FLAP_SECONDS)


## For a model with no shell: the cabinet's plate goes BELOW the controller ports, where
## the face is clear.
func name_label_placement() -> Dictionary:
	return {"upright": true, "v_center": 0.085, "h_frac": 0.10}


## Moves the generic ExpansionSocket from the roof centre (where RetroSystem
## built it, centred over the deck) forward onto ExpansionSeat, in front of the
## cartridge mouth, and builds the cover slot over it. No rotation is needed --
## unlike a bay on the underside would, this stays on the same top face the
## generic placement already used, so the socket's connector plate/pins
## (ExpansionPort._add_plate, always facing the socket's own local +Y) already
## face the right way; only the position moves.
func configure_expansion_socket(socket: Node3D) -> void:
	var seat := get_node_or_null("ExpansionBay/ExpansionSeat") as Node3D
	if seat == null:
		return
	socket.global_transform = seat.global_transform
	_expansion_socket = socket as XRToolsSnapZone
	_shrink_connector(socket)
	# The shell has the bay's connector itself.
	if _own_shell() != null:
		for part_name: String in ["ConnectorPlate", "ConnectorPins"]:
			var part := socket.get_node_or_null(NodePath(part_name)) as Node3D
			if part != null:
				part.hide()
	_build_cover_slot()
	_apply_cover_gate()


## The cover over the EXT opening in the floor is off while the console stands on the unit
## whose plug goes up into it. It is only drawn: it cannot be taken off by hand, and does
## not keep a console off the drive (the xenu.n64 mod's is a thing of its own, a PortCover).
func block_port_cover(socket_id: String, blocked: bool) -> void:
	super(socket_id, blocked)
	var cover := _own_part("EXTCover")
	if cover != null and socket_id == _EXT_SOCKET:
		cover.visible = not blocked


## ExpansionPort sizes its connector plate off the HOST's footprint -- 60% of
## the console's narrower span, which is right for a unit that stacks on a whole
## machine and is 114 mm here, against a shaft only 53 mm across. Scaled rather than
## rebuilt because the plate belongs to ExpansionPort: every other console still gets
## the connector it always did.
func _shrink_connector(socket: Node3D) -> void:
	const BAY := Vector2(0.048, 0.022)          # inside the 53 x 24.6 mm shaft
	const PLATE := Vector2(0.114, 0.051)        # what _add_plate built it as
	var s := Vector3(BAY.x / PLATE.x, 1.0, BAY.y / PLATE.y)
	for name in ["ConnectorPlate", "ConnectorPins"]:
		var part := socket.get_node_or_null(NodePath(name)) as Node3D
		if part != null:
			part.scale = s


## The slot the lid goes back into. Handed out so RetroSystem can answer what a
## save needs to know -- whether this console's cover is on it or lying on a
## table somewhere -- without persistence having to know the geometry.
func expansion_cover_slot() -> XRToolsSnapZone:
	return _cover_slot


func _build_cover_slot() -> void:
	if _cover_slot != null:
		return
	var seat := get_node_or_null("ExpansionBay/CoverSeat") as Node3D
	if seat == null:
		return
	# Close: a lid is pushed back onto its own recess, not lowered onto a
	# console from across the table the way a whole expansion unit is. The lid
	# stays an ExpansionCover, saved as its own entry and dressed by its own
	# hook, so only the slot is shared (CoverSlots.make_zone).
	var zone := CoverSlots.make_zone("ExpansionCoverSlot", ExpansionCover.GROUP, 0.06, self)
	zone.global_transform = seat.global_transform
	zone.has_picked_up.connect(_on_cover_changed)
	zone.has_dropped.connect(_apply_cover_gate)
	_cover_slot = zone


func _on_cover_changed(_obj: Node3D) -> void:
	_apply_cover_gate()


## Lid on, bay shut. Both `enabled` AND `visible`, the same pairing every Wii
## door uses: visible alone would leave a covered socket still catching a drop,
## and whatever is seated in it -- the Jumper Pak on every fresh console -- rides
## the socket's own visibility, so this is also what puts the pak out of sight
## until the lid comes off.
func _apply_cover_gate() -> void:
	if not is_instance_valid(_expansion_socket):
		return
	var covered := _cover_slot != null and _cover_slot.has_snapped_object()
	_expansion_socket.set("enabled", not covered)
	_expansion_socket.visible = not covered
