## ColecoPedal -- the gas pedal of the ColecoVision's steering wheel (ColecoWheel, which makes it, saves it and frees
## it): a body of its own that a fingertip presses. The origin is its middle as it stands on the floor.
class_name ColecoPedal
extends XRToolsPickable

const GROUP := "coleco_pedal"
## How the model's pedal, drawn leaning in its well, is turned to stand on its base, and its middle then, mm.
const STAND_DEG := -11.5
const MID := Vector3(0.0, -12.2, -4.2)
const PRESS_DEG := 10.0
const PRESS_RATE := 20.0

var _poke: ControlPoke = null
var _cap: Node3D = null
var _cap_rest := Basis.IDENTITY
var _down := false


## The model's PedalPivot, before _ready.
func take(part: Node3D) -> void:
	get_node("Model").add_child(part)
	part.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(STAND_DEG)), -MID * 0.001)


func _ready() -> void:
	super._ready()
	add_to_group(GROUP)
	_cap = find_child("PedalCapPivot", true, false) as Node3D
	if _cap == null:
		push_warning("[ColecoPedal] the model has no PedalCapPivot")
		return
	_cap_rest = _cap.basis
	_poke = ControlPoke.new(self)
	_poke.targets.append(ControlPoke.button(_cap, ControllerBindings.JOYPAD_B, Vector3.DOWN))


func set_hands(hands: Array[Node3D]) -> void:
	_poke.set_controllers(hands)


func pressed() -> bool:
	return _down


func _process(_delta: float) -> void:
	_down = _poke != null and not is_picked_up_by_hand() and int(_poke.poll()["btn"]) != 0


func is_picked_up_by_hand() -> bool:
	return is_picked_up() and get_picked_up_by() is XRToolsFunctionPickup


func pose(down: bool, delta: float) -> void:
	if _cap != null:
		var to := Basis(Vector3.RIGHT, deg_to_rad(-PRESS_DEG if down else 0.0)) * _cap_rest
		_cap.basis = _cap.basis.slerp(to, clampf(PRESS_RATE * delta, 0.0, 1.0))
