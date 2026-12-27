## VectrexLeadGear -- what is on a cord with a Vectrex plug and sends the machine nothing: the light pen
## and the 3-D Imager. Both went in the 2nd player's port. The core that plays the Vectrex reads neither,
## so they plug in, stay in, save and unplug as hardware does and no game sees them.
##
## A RetroController for its cord, its plug and its seat in a port, with a pad's input, its hints and
## its hold taken out: a hand puts it down by letting go, and the sticks go on walking.
class_name VectrexLeadGear
extends RetroController

const CORD := Color8(26, 26, 28)


func _ready() -> void:
	_build_shell()
	super._ready()
	if is_instance_valid(_hint):
		_hint.queue_free()
	_hint = null


## Built only while its Model is empty, so a mod's shell put there first stays.
func _build_shell() -> void:
	pass


func _process(_delta: float) -> void:
	pass


func _send_joypad(_btn: int, _alx: int, _aly: int, _arx: int, _ary: int) -> void:
	pass


func _can_capture() -> bool:
	return false


func options_choices() -> Array:
	return []


func _update_locomotion_block() -> void:
	pass


func wants_grip_toggle_drop() -> bool:
	return true


func wants_ray_handoff() -> bool:
	return true


func _on_released_signal(pickable: Node3D, by: Node3D) -> void:
	_allow_drop = true
	super(pickable, by)


func _on_dropped_signal(pickable: Node3D) -> void:
	_allow_drop = true
	super(pickable)


func _add_cable_to_scene() -> void:
	super()
	VectrexControlPanel.dress_cord(_cable_plug, _cable_rope, plug_mesh_path)


func _empty_model() -> Node3D:
	var model := get_node_or_null("Model") as Node3D
	return model if model != null and model.get_child_count() == 0 else null
