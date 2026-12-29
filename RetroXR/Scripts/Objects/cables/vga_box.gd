## Sega's VGA Box (HKT-8100): a box on a short lead from the Dreamcast's AV OUT, with a VGA and a
## 3.5 mm sound socket on one side, S-Video and phonos on the other, and a switch between them.
##
## An AvAdapter whose sockets are the console's own outputs. At PC the VGA socket carries the
## picture, at TV the S-Video and the yellow phono do; the sound is on both sides either way (not
## measured). The console finds which cable it is on when it starts, so `cable_type` is a load-time
## option (ForcedCoreOptions.dreamcast_cable): the switch moved while a game runs changes which
## socket has the picture at once, and what the game draws at its next power-on.
##
## A mod dresses PlugB0: a model beside the stand-in's `Shell`, the sockets' own drawings off
## (show_jack), its knob given to adopt_switch_knob.
class_name VgaBox
extends AvAdapter

const GROUP := &"vga_box"

@onready var _slider: VRSlider = get_node_or_null("PlugB0/ModeSwitch") as VRSlider
@onready var _knob: MeshInstance3D = get_node_or_null("PlugB0/ModeKnob") as MeshInstance3D

var _seated_in: Node3D = null


func _ready() -> void:
	super._ready()
	add_to_group(GROUP)
	if _slider != null:
		if _knob != null:
			_slider.set_knob_mesh(_knob)
		_slider.value_changed.connect(_on_switched)


## True at PC: the VGA socket has the picture.
func is_vga() -> bool:
	return _slider != null and _slider.value >= 0.5


func mode_switch() -> VRSlider:
	return _slider


## Let a mod's knob ride the switch; it stands at TV, as built.
func adopt_switch_knob(mesh: MeshInstance3D) -> void:
	if _slider == null or mesh == null:
		return
	var was := _slider.value
	_slider.set_value_no_signal(0.0)
	_slider.set_knob_mesh(mesh)
	_slider.set_value_no_signal(was)
	if _knob != null and _knob != mesh:
		_knob.hide()


func jack_live(jack: Port) -> bool:
	if jack is VgaPort:
		return is_vga()
	if jack is SvideoPort or (jack is RcaPort and not jack is TrsPort and (jack as RcaPort).channel == RcaPort.Channel.VIDEO):
		return not is_vga()
	return true


## The box on `machine`, or null.
static func on(machine: Node) -> VgaBox:
	if machine == null or not machine.is_inside_tree():
		return null
	for node: Node in machine.get_tree().get_nodes_in_group(GROUP):
		var box := node as VgaBox
		if box != null and is_instance_valid(box._seated_in) and box._seated_in == machine:
			return box
	return null


func _on_switched(_value: float) -> void:
	print("[VgaBox] switch -> %s" % ("PC" if is_vga() else "TV"))
	on_plug_seating_changed()


func _resolve() -> void:
	super._resolve()
	_seated_in = host() if is_inside_tree() else null
