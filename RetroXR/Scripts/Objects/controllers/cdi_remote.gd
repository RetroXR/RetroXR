## CdiRemote -- the CD-i's two infrared controllers: the Commander (22ER9055) and the Thumbstick
## remote (22ER9051). They have no cord. One plays the nearest CD-i within IR_RANGE, one that is
## switched on before one that is not; which way it points is not asked. Its buttons are CdiPad's.
class_name CdiRemote
extends CdiPad

const CONSOLE := "cdi"
const IR_RANGE := 5.0
const RESCAN_SEC := 0.25
const PORT := 0
const ZERO := {"btn": 0, "alx": 0, "aly": 0, "arx": 0, "ary": 0}
## The Commander's lid over its disc keys: how far it slides, toward the player.
const COVER_TRAVEL := 61.0

var _target: RetroSystem = null
var _rescan_in := 0.0
var _sent_idle := true
var _bound_for: Node = null


func _ready() -> void:
	super._ready()
	_build_cover()


func _spawn_cable() -> void:
	pass


func _build_cover() -> void:
	var lid := find_child("Cover", true, false) as MeshInstance3D
	if lid == null:
		return
	var slider := VRSlider.new()
	slider.name = "CoverSlide"
	slider.axis_local = Vector3.BACK
	slider.travel = COVER_TRAVEL * MM
	slider.steps = 0
	slider.value = 0.0
	slider.engage_radius = 0.02
	slider.collision_layer = 1 | (1 << 20)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.036, 0.006, 0.020)
	col.shape = box
	slider.add_child(col)
	add_child(slider)
	var middle := lid.global_transform * lid.get_aabb().get_center()
	slider.global_transform = Transform3D(global_basis, middle + global_basis * Vector3(0.0, 0.004, COVER_TRAVEL * 0.5 * MM))
	slider.set_knob_mesh(lid)


## The nearest CD-i in reach, a running one first; null for none.
func _find_target() -> RetroSystem:
	if not is_inside_tree():
		return null
	var best: RetroSystem = null
	var best_d := INF
	for n: Node in get_tree().get_nodes_in_group(ExpansionPort.GROUP_SYSTEM):
		var sys := n as RetroSystem
		if sys == null or not sys.is_inside_tree() or SystemIds.canonical(sys.systemid) != CONSOLE:
			continue
		var d := global_position.distance_to(sys.global_position)
		if d > IR_RANGE:
			continue
		if best == null or (sys.is_powered_on and not best.is_powered_on) or (sys.is_powered_on == best.is_powered_on and d < best_d):
			best = sys
			best_d = d
	return best


func _refresh_target(delta: float) -> void:
	_rescan_in -= delta
	if _rescan_in > 0.0 and (_target == null or is_instance_valid(_target)):
		return
	_rescan_in = RESCAN_SEC
	var now := _find_target()
	if now == _target:
		return
	if is_instance_valid(_target):
		_send_to(_target, ZERO)
	_target = now
	_sent_idle = false


func _send_to(sys: RetroSystem, pad: Dictionary) -> void:
	if not sys.is_powered_on:
		return
	pad = sys.filter_port_input(PORT, pad)
	if NetworkManager.netplay_route(sys, PORT, pad):
		return
	var core: Object = sys.get_libretro_node()
	if core != null and core.has_method("SetJoypadState"):
		core.call("SetJoypadState", PORT, pad["btn"], pad["alx"], pad["aly"], pad["arx"], pad["ary"])


func _has_input_target() -> bool:
	return is_instance_valid(_target)


func _input_system() -> RetroSystem:
	return _target if is_instance_valid(_target) else null


## The console it plays, or null.
func reached_system() -> RetroSystem:
	return _input_system()


## Nothing held is sent once, so a remote lying about leaves the port to a wired controller.
func _deliver_joypad(pad: Dictionary) -> void:
	pad["btn"] = own_buttons(int(pad["btn"]))
	last_sent = pad.duplicate()
	var sys := _input_system()
	if sys == null:
		return
	var idle := int(pad["btn"]) == 0 and int(pad["alx"]) == 0 and int(pad["aly"]) == 0 and int(pad["arx"]) == 0 and int(pad["ary"]) == 0
	if idle and _sent_idle:
		return
	_sent_idle = idle
	_send_to(sys, pad)


func _process(delta: float) -> void:
	_refresh_target(delta)
	var sys := _input_system()
	if sys != _bound_for:
		_bound_for = sys
		_load_bindings()
	super(delta)


func _exit_tree() -> void:
	if is_instance_valid(_target):
		_send_to(_target, ZERO)
	_target = null
	super()
