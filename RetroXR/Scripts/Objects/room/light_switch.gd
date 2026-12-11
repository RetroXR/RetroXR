## Wall switch gang â€” a VRButton over one toggle bat.
##
## Three of these sit on the bedroom's three-gang plate: the left one kills the
## room's ceiling lights, the middle one the ceiling fan (a GROUP gang on
## "ceiling_fan", see CeilingFanMotor), the right one the string-light strands.
##
## The ceiling gang toggles `visible`, never `light_energy`. QualityManager.
## _adjust_lights() owns the energy of every node in the "ceiling_light" group
## (0.8 desktop, 0.6 Quest) and rewrites it whenever the quality tier changes, so a
## switch that wrote an energy back would be silently undone. The string gang has no
## such owner and StringLights.set_lit() does write energies â€” see the note there.
##
## One class for both, deliberately: object_sync captures room state by walking
## `find_children("*", "LightSwitch")` and keys each record by NODE PATH, and
## applies an EV_ROOM_LIGHTS event through `set_lights_on` on the switch the event
## names. A second gang of the same class is therefore replicated to a late joiner
## and to every peer with no netplay change at all. A separate class would have
## needed both.
class_name LightSwitch
extends Node3D


## What this gang drives.
enum Target {
	CEILING,        ## the "ceiling_light" fixtures and their "light_glow" shades
	STRING,         ## every StringLights strand in the "string_light" group
	GROUP,          ## every node in `group` that answers set_lit(): a mod room's lamps
}

@export var target: Target = Target.CEILING

## The group a GROUP gang drives. A mod room puts its own lamps in a group of its
## own and points a gang at it; each member is called with set_lit(on), and one
## that has no such method is skipped. Saving and netplay key a switch by its node
## path and need nothing more.
@export var group: StringName = &""

## Starting state. The room is authored lit, so this is true.
@export var lights_on: bool = true

## Group the string gang drives. Its members answer set_lit(), the same call the
## ceiling gang makes on a GlowMesh.
const STRING_GROUP := &"string_light"

## Half the bat's throw, in radians about the button's local X: 15 deg either side of
## the plate normal. A residential toggle's whole travel is about 30 deg end to end
## (US 6,710,274: "The range of motion of the arm ... from either end position to the
## other is about thirty degrees"). The 24 deg this used to be read across a room only
## because the bat pivoted at the plate's face; it pivots behind the plate now (PIVOT),
## as a real one does inside the switch body, and at that depth 15 deg still moves the
## tip 8 mm and slides the bat's root in the slot.
##
## The SIGN is not free. The bat is authored running along +Z, out of the wall (see
## gen_light_switch.gd), and Rx(+t) takes +Z toward -Y â€” so a POSITIVE rotation
## swings the tip DOWN. Lights on is therefore -LEVER_TILT, and the probe asserts the
## tip is higher when on rather than trusting this comment.
const LEVER_TILT := 0.2618

## Dead band about the bat's pivot, in metres of the button's local Y. A fingertip
## inside it is on neither half and works the switch in neither direction, so the
## two halves cannot fight over a tip resting on the pivot.
const POKE_DEAD_BAND := 0.0015

## Where the bat pivots, in the button's frame: 15.5 mm behind the button's origin,
## which both rooms put 9.5 mm out from the plate's back, so 6 mm behind the plate,
## inside the switch body. switch_toggle.res (RetroXR-models rooms/light_switch) is
## modeled with its origin there.
const PIVOT := Vector3(0.0, 0.0, -0.0155)

## The plate's front face, in the button's frame: the plate's back is 9.5 mm behind the
## button's origin and the plate is 8 mm thick (gen_light_switch.gd THICK). A fingertip
## behind this plane is inside the plate or the wall and never works the bat.
const PLATE_FRONT := -0.0015

## How far behind the plate a fingertip still counts as the hand that went through it,
## so a finger pulled back out of the wall is not taken for a new poke.
const SPENT_REACH := 0.3

## Slowest stroke that flicks the bat, m/s along the plate's up/down. A deliberate
## flick is several times this; a finger drifting while it rests on the bat is not.
const MIN_FLICK_SPEED := 0.08
## Weight of the newest frame in the smoothed fingertip velocity: enough history to
## ride out a frame of tracking noise, little enough to follow a quick flick.
const VELOCITY_SMOOTHING := 0.5
## A hand unsampled for longer than this starts again from rest.
const MAX_SAMPLE_GAP := 0.1

var _button: VRButton = null
var _lever: Node3D = null
## A fingertip threw the switch and has not yet backed out of reach on the room side.
## Until then no poke works it. Without this, a finger that pushed the bat down and
## went on through it reached the lower half, which the gate had just made the legal
## one, and the switch flipped straight back: one push, two toggles.
var _spent := false
## Per hand (controller instance id): {pos, t, frame, v}, see _track.
var _samples: Dictionary = {}


# The scene save finds the room's switches through this group, not by walking
# the whole room for them (ScenePersistence.SWITCH_GROUP).
func _init() -> void:
	add_to_group(ScenePersistence.SWITCH_GROUP)
	set_process(false)


func _ready() -> void:
	_button = find_child("Button", true, false) as VRButton
	if _button == null:
		return
	_button.button_pressed.connect(_on_pressed)
	_button.press_gate = _poke_allowed
	# A toggle flips; it does not sink like a doorbell while it is held.
	_button.depress_depth = 0.0
	_lever = _button.get_node_or_null("ButtonMesh") as Node3D
	if _lever != null:
		_lever.position = PIVOT
		# VRButton took the mesh's rest position in its own _ready, before this one, and
		# puts the mesh back there after every press: give it the pivot instead.
		if "_mesh_local_origin" in _button:
			_button.set("_mesh_local_origin", PIVOT)
	_apply()


## A poke works the switch only as a real toggle is worked: a FLICK of the half the
## bat is sticking out of, in the direction that throws it. A lever thrown up takes
## a fingertip on its top moving DOWN; one thrown down, a fingertip underneath moving
## UP. The stroke must be more vertical than into the wall, so a jab straight at the
## plate does nothing, and a finger that flicked it off and carried on down past the
## bat is moving the wrong way to flick it back on.
##
## The button's frame is the plate's (checked in all three rooms, 2026-12-11): +Z
## out of the wall into the room, +Y up, the bat along +Z. Two more conditions: the
## tip must be in front of the plate (a finger coming back out of the wall does not
## throw it), and a tip that has just thrown it is spent until it withdraws (`_spent`).
func _poke_allowed(tip: Vector3) -> bool:
	if _button == null:
		return true
	var local: Vector3 = _button.to_local(tip)
	var v := _track(tip, local)
	if _spent:
		return false
	if local.z < PLATE_FRONT:
		return false
	var on_half := local.y >= POKE_DEAD_BAND if lights_on else local.y <= -POKE_DEAD_BAND
	if not on_half:
		return false
	var stroke := -v.y if lights_on else v.y
	return stroke >= MIN_FLICK_SPEED and stroke > absf(v.z)


## The fingertip's smoothed velocity in the button's frame, m/s. Sampled once a frame
## per hand, while the button asks (it asks every hand each frame one is near). A hand
## with no sample from the last MAX_SAMPLE_GAP seconds starts from rest, so a finger
## that appears beside the bat (tracking regained) has not flicked it.
func _track(tip: Vector3, local: Vector3) -> Vector3:
	var key := _hand_of(tip)
	var frame := Engine.get_process_frames()
	var now := Time.get_ticks_usec()
	var s: Dictionary = _samples.get(key, {})
	if s.is_empty() or float(now - int(s.t)) * 1e-6 > MAX_SAMPLE_GAP:
		s = {"pos": local, "t": now, "frame": frame, "v": Vector3.ZERO}
		_samples[key] = s
		return Vector3.ZERO
	if int(s.frame) == frame:
		return s.v
	var dt := maxf(float(now - int(s.t)) * 1e-6, 1e-4)
	var raw: Vector3 = (local - (s.pos as Vector3)) / dt
	s.v = (s.v as Vector3).lerp(raw, VELOCITY_SMOOTHING)
	s.pos = local
	s.t = now
	s.frame = frame
	return s.v


## The controller whose tip this is (PokeTip caches one tip per hand per frame, so the
## match is exact), or 0 when none is: a suite calls the gate with no hands.
func _hand_of(tip: Vector3) -> int:
	if not is_inside_tree():
		return 0
	for node in XrControllers.all(get_tree()):
		if is_instance_valid(node) and PokeTip.tip_of(node as Node3D) == tip:
			return node.get_instance_id()
	return 0


## Whether every fingertip has backed off: out of the button's release radius, and
## none still behind the plate within reach of it.
func _withdrawn() -> bool:
	var release: float = _button.trigger_radius * VRButton.RELEASE_SCALE
	for node in XrControllers.all(get_tree()):
		var ctrl := node as XRController3D
		if ctrl == null or not ctrl.get_is_active():
			continue
		var local: Vector3 = _button.to_local(PokeTip.tip_of(ctrl))
		var d := local.length()
		if d <= release or (local.z < PLATE_FRONT and d <= SPENT_REACH):
			return false
	return true


func _process(_delta: float) -> void:
	if not _spent or _button == null or _withdrawn():
		_spent = false
		set_process(false)
		print("[LightSwitch] %s: fingertip withdrawn, pokes re-armed" % name)


func _on_pressed() -> void:
	# A laser has no side and is never spent; only a fingertip's press is.
	if _button != null and bool(_button.get("_touch_pressed")):
		_spent = true
		set_process(true)
	set_lights_on(not lights_on)
	NetworkManager.report_event(NetEvents.Event.EV_ROOM_LIGHTS,
		{"switch": self, "on": lights_on})


func set_lights_on(on: bool) -> void:
	lights_on = on
	_apply()


func _apply() -> void:
	match target:
		Target.CEILING:
			for node in get_tree().get_nodes_in_group("ceiling_light"):
				var light := node as Light3D
				if light != null:
					light.visible = lights_on
			# Darken the fixture's own glass along with its light, or the switch
			# leaves a glowing shade hanging over an unlit room.
			for node in get_tree().get_nodes_in_group("light_glow"):
				var glow := node as GlowMesh
				if glow != null:
					glow.set_lit(lights_on)
		Target.STRING:
			for node in get_tree().get_nodes_in_group(STRING_GROUP):
				var strand := node as StringLights
				if strand != null:
					strand.set_lit(lights_on)
		Target.GROUP:
			if group != &"":
				for node in get_tree().get_nodes_in_group(group):
					if node.has_method("set_lit"):
						node.call("set_lit", lights_on)
	if _lever != null:
		_lever.rotation.x = -LEVER_TILT if lights_on else LEVER_TILT
