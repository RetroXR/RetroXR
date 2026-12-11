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

var _button: VRButton = null
var _lever: Node3D = null
## A fingertip threw the switch and has not yet backed out of reach on the room side.
## Until then no poke works it. Without this, a finger that pushed the bat down and
## went on through it reached the lower half, which the gate had just made the legal
## one, and the switch flipped straight back: one push, two toggles.
var _spent := false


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


## Which half of the bat a poke has to land on, and it is the half the bat is
## currently STICKING OUT of: a lever thrown up is pushed down by a finger on its
## top, and one thrown down is flicked back up from underneath. Without the gate a
## fingertip approaching straight through the plate works the switch either way,
## which reads as a doorbell rather than a toggle.
##
## Local Y of the Button node is the plate's own up (the plate is only ever turned
## about the room's Y to face its wall), so no basis work is needed here.
##
## Two more conditions make it a toggle from ONE side: the tip must be in front of
## the plate (a finger coming back out of the wall does not throw it), and a tip that
## has just thrown it is spent until it withdraws (see `_spent`).
func _poke_allowed(tip: Vector3) -> bool:
	if _button == null:
		return true
	if _spent:
		return false
	var local: Vector3 = _button.to_local(tip)
	if local.z < PLATE_FRONT:
		return false
	return local.y >= POKE_DEAD_BAND if lights_on else local.y <= -POKE_DEAD_BAND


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
