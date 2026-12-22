## LampSwitch — the switch of a table or desk lamp (BedroomDecor), one press a step.
##
## Every lamp's own switch is a small part under the shade or on the base: a turn key, a push button, a rocker, a slide,
## or on a touch lamp the metal stand itself. A FINGERTIP works that part, as on the real one. A POINTER (the laser, the
## desktop crosshair) works it too, but a turn key 3 mm thick inside a shade is nothing to aim at, so a pointer also
## switches the lamp by its SHADE; the base and the stand are what a pointer picks the lamp up by.
##
## A VRSlider, so its state is saved and synced by the generic control walk (ScenePersistence "slider", ObjectSync) with
## no code of its own: `value` is 0 for off and 1 for full, a halogen's LOW at 0.5. It slides nothing itself: the owner
## poses the part from `stepped`, on every level of the model.
class_name LampSwitch
extends VRSlider

## The step the switch is at now, on every change however it came (a press, a restore, a peer).
signal stepped(step: int)

## How near the part a fingertip counts as on it, and how far off it has to go before it can press again (m).
const FINGER_MARGIN := 0.005
const FINGER_RELEASE := 0.02

## What a fingertip presses, in this node's frame.
var finger_boxes: Array[AABB] = []
## What lights up under a pointer; the part itself does under nothing else.
var pointer_outline: MeshInstance3D = null

# Hands on the part now (instance id): a press is the moment one arrives.
var _touching: Dictionary = {}


## `boxes` a pointer meets, `fingers` a fingertip does, both in the frame this node is put in. Before it enters the tree.
func set_up(boxes: Array[AABB], fingers: Array[AABB], positions: int) -> void:
	name = "LampSwitch"
	collision_layer = POINTABLE_LAYER
	collision_mask = 0
	travel = 0.0
	steps = maxi(positions, 2)
	finger_boxes = fingers
	for i in boxes.size():
		var cs := CollisionShape3D.new()
		cs.name = "Aim%d" % i
		ApplianceModel.fit_box(cs, boxes[i])
		add_child(cs)


func step() -> int:
	return roundi(value * (steps - 1))


func is_on() -> bool:
	return step() > 0


## One press: the next step, off again after the last.
func press(by: String) -> void:
	last_input = "hand" if by == "a fingertip" else "drag"
	_set_from_raw(float((step() + 1) % steps) / float(steps - 1))
	print("[Decor] %s: switched to %d of %d by %s" % [get_parent().name if get_parent() else name, step(), steps - 1, by])


func pointer_event(event: XRToolsPointerEvent) -> void:
	PokeWake.wake(self)
	match event.event_type:
		XRToolsPointerEvent.Type.ENTERED:
			_hover_pointers[event.pointer] = true
		XRToolsPointerEvent.Type.PRESSED:
			_hover_pointers[event.pointer] = true
			press("a pointer")
		XRToolsPointerEvent.Type.EXITED:
			_hover_pointers.erase(event.pointer)
	_sync_outline()


## The boxes are the parts as drawn: whatever reaches one is on it.
func accepts_pointer_ray(_from: Vector3, _at: Vector3) -> bool:
	return true


## A fingertip ARRIVING on the part is a press. A hand that was holding something, the lamp above all, is taken to be
## on it already: letting go of a touch lamp by its stand must not switch it.
func _process_touch_mode(_delta: float) -> void:
	for ctrl in _controllers:
		if not is_instance_valid(ctrl):
			continue
		var id := ctrl.get_instance_id()
		if not _qualified(ctrl):
			_touching[id] = true
			continue
		var was: bool = _touching.has(id)
		var on := finger_on(PokeTip.tip_of(ctrl), FINGER_RELEASE if was else FINGER_MARGIN)
		if on and not was:
			_touching[id] = true
			press("a fingertip")
			Haptics.click(ctrl, true)
		elif not on and was:
			_touching.erase(id)


func finger_on(world_pos: Vector3, margin: float) -> bool:
	var at := to_local(world_pos)
	for box in finger_boxes:
		if box.grow(margin).has_point(at):
			return true
	return false


func _update_knob() -> void:
	stepped.emit(step())


func _sync_outline() -> void:
	if _outline != null and pointer_outline != null:
		_outline.sync(_pointer_hovered)
