## RetroSystemModelAnchored -- a cartridge console run entirely off the names of its parts.
##
## The Super A'Can, the GameTank and the Uzebox (their classes say which name is which): the
## body, built in primitives or a mod's GLB, has an empty at the mouth of every socket and
## each moving part on a pivot of its own, and this places the game's sockets on the empties
## and hangs the game's buttons on the parts. A mod's model extends the console's class and
## overrides _build_case alone, putting its GLB in as "Shell".
##
## The frame is the GLB's: meters, +Y up from the table, the front toward +Z.
class_name RetroSystemModelAnchored
extends RetroSystemModel

const MM := 0.001
## How the machine is switched on: a slide, a key that stays down while it runs, or a key
## that springs back.
enum Power { SLIDE, LATCH, KEY }

var log_tag := "Anchored"
## The box a hand and the table meet, in mm: [least corner, greatest corner].
var body_mm := [Vector3.ZERO, Vector3.ONE]
var port_marks: Array[String] = []
## The A/V jacks, in the order they are built: [RcaPort.Channel, the empty at its mouth].
var jack_marks: Array = []
var dc_mark := ""
## The seated cartridge's own middle and frame, mm.
var seat := Transform3D.IDENTITY
var insert_way := Vector3.DOWN
var power_how := Power.KEY
var power_part := ""
var power_way := Vector3.DOWN
var power_throw := 1.0
var reset_part := ""
var reset_throw := 1.0
var eject_part := ""
var eject_throw := 1.0
## The lamp: a mesh of its own, or else the surface with this material's name.
var lamp_part := ""
var lamp_material := ""
var lamp_color := Color(1.0, 0.1, 0.06)
var lamp_energy := 2.5

var _case: Node3D = null
var _power_btn: VRButton = null


func _ready() -> void:
	_case = _build_case()
	if _case == null:
		push_warning("[%s] no case" % log_tag)
		return
	add_child(_case)
	_mark_power_inlet()
	_find_lamp()
	print("[%s] built (%s)" % [log_tag, "a mod's shell" if has_baked_shell() else "primitives"])


## The case and everything on it. A mod's names it "Shell".
func _build_case() -> Node3D:
	return null


func part(part_name: String) -> Node3D:
	return _case.find_child(part_name, true, false) as Node3D if _case != null else null


## A part's or an empty's place in this model's frame.
func place_of(node: Node3D) -> Vector3:
	return to_local(node.global_position)


func get_controller_port_count() -> int:
	return port_marks.size()


func port_count_is_fixed() -> bool:
	return true


func card_slot_count() -> int:
	return 0


func prints_own_name() -> bool:
	return true


func has_eject_button() -> bool:
	return not eject_part.is_empty()


func has_cartridge_eject() -> bool:
	return not eject_part.is_empty()


# --- power ------------------------------------------------------------------------

## The DC jack under a name SystemPower looks for, facing out of the back.
func _mark_power_inlet() -> void:
	var mark := part(dc_mark)
	if mark == null:
		push_warning("[%s] no %s for the power jack" % [log_tag, dc_mark])
		return
	if not SystemPower.MODEL_INLETS.has(dc_mark):
		var mouth := Node3D.new()
		mouth.name = "DCInPort"
		mark.add_child(mouth)
		mark = mouth
	mark.set_meta(&"out", Vector3.FORWARD)


func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	for btn: VRButton in [power_btn, reset_btn, eject_btn]:
		var lbl := btn.get_node_or_null("ButtonLabel") as Label3D if btn != null else null
		if lbl != null:
			lbl.hide()
	if power_how == Power.SLIDE:
		build_power_slider(power_btn, part(power_part) as MeshInstance3D, power_way, power_throw * MM)
	else:
		_power_btn = power_btn
		_hang(power_btn, power_part, power_throw)
	_hang(reset_btn, reset_part, reset_throw)
	_hang(eject_btn, eject_part, eject_throw)


## The game's button on the case's own cap, pressed straight down; none, and it is put away.
func _hang(btn: VRButton, part_name: String, throw_mm: float) -> void:
	if btn == null:
		return
	var cap := part(part_name) as MeshInstance3D if not part_name.is_empty() else null
	if cap == null:
		btn.set_active(false)
		return
	btn.depress_depth = throw_mm * MM
	btn.set_latched_pressed(false)
	btn.set_button_mesh(cap)
	btn.global_position = cap.global_transform * cap.get_aabb().get_center()
	btn.set_depress_axis_world(-global_basis.y.normalized())


func on_power_on() -> void:
	super()
	if power_how == Power.LATCH and _power_btn != null:
		_power_btn.set_latched_pressed(true)
	set_power_light(true)


func on_power_off() -> void:
	super()
	if power_how == Power.LATCH and _power_btn != null:
		_power_btn.set_latched_pressed(false)
	set_power_light(false)


## The lamp gets a material of its own, so lighting it lights nothing else.
func _find_lamp() -> void:
	var lens := part(lamp_part) as MeshInstance3D if not lamp_part.is_empty() else null
	for node: Node in ([lens] if lens != null else _case.find_children("*", "MeshInstance3D", true, false)):
		var mi := node as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var own := mi.get_active_material(s) as StandardMaterial3D
			if own == null or (lens == null and own.resource_name != lamp_material):
				continue
			var lit := own.duplicate() as StandardMaterial3D
			lit.emission_enabled = true
			lit.emission = lamp_color
			lit.emission_energy_multiplier = 0.0
			mi.set_surface_override_material(s, lit)
			_power_light_mats.append(lit)
	_power_light_energy = lamp_energy
	if _power_light_mats.is_empty():
		push_warning("[%s] no lamp (%s%s)" % [log_tag, lamp_part, lamp_material])


func lamp_lit() -> bool:
	return not _power_light_mats.is_empty() and _power_light_mats[0].emission_energy_multiplier > 0.0


# --- the cartridge ------------------------------------------------------------------

func configure_cartridge_slot(slot: Node3D) -> void:
	slot.global_transform = global_transform.orthonormalized() * Transform3D(seat.basis, seat.origin * MM)
	var visual := slot.get_node_or_null("SlotVisual") as MeshInstance3D
	if visual != null:
		visual.hide()


func get_cartridge_insert_direction() -> Vector3:
	return (global_basis * insert_way).normalized()


# --- sockets ------------------------------------------------------------------------

## A plug goes in along a zone's -Z with its top along -Y, so a port facing the player is
## rolled half a turn.
func configure_controller_ports(port_zones: Array) -> void:
	for i in mini(port_zones.size(), port_marks.size()):
		var mouth := part(port_marks[i])
		if mouth != null:
			(port_zones[i] as Node3D).transform = Transform3D(Basis(Vector3.BACK, PI), place_of(mouth))
	hide_port_placeholders(port_zones)


func av_port_channels() -> Array:
	return jack_marks.map(func(row: Array) -> int: return int(row[0]))


func configure_av_ports(ports: Array) -> void:
	for i in mini(ports.size(), jack_marks.size()):
		var tip := part(str((jack_marks[i] as Array)[1]))
		var port := ports[i] as RcaPort
		if tip == null or port == null:
			push_warning("[%s] no %s for an A/V jack" % [log_tag, (jack_marks[i] as Array)[1]])
			continue
		port.show_jack = false
		port.transform = Transform3D(Basis(Vector3.UP, PI), place_of(tip))


func configure_av_legend(legend: AvLegend) -> void:
	if legend != null:
		legend.hide()


# --- placement ----------------------------------------------------------------------

func configure_collision(host: Node3D) -> void:
	var lo: Vector3 = body_mm[0]
	var hi: Vector3 = body_mm[1]
	for path in ["CollisionShape3D", "PointerArea/CollisionShape3D"]:
		var col := host.get_node_or_null(path) as CollisionShape3D
		if col != null and col.shape is BoxShape3D:
			col.shape = col.shape.duplicate()
			(col.shape as BoxShape3D).size = (hi - lo) * MM
			col.position = (lo + hi) * 0.5 * MM
