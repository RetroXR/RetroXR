## PicoPen — the Sega Pico's Magic Pen: wired to the console by its cord (ArcadeHeldGear: built with the machine, a
## cradle in the pen's channel, a VerletRope to the console's `PenCordAnchor`), and a poking tool: held, its tip
## pokes in the hand's place (PokeTip.held_tool), so it draws on the console's pad (PicoTouchPad) and presses
## its buttons as a fingertip does. A hand holds it as it does a stylus: down the controller's handle
## (Stylus.aim_hand_hold), however it lay in its channel, and its stick turns it there (HeldToolTurn).
class_name PicoPen
extends ArcadeHeldGear

## The point that pokes, in this body's frame (the scene's `Tip` marker).
var tip_local := Vector3(0.0, 0.0, -0.09)
## The grab point a hand takes it by (Stylus.aim_hand_hold); the scene's own GrabPoint is the cradle's.
var _hand_hold: XRToolsGrabPoint = null
## Where its cord is tied on, at rest: HeldToolPlant moves the marker with what is drawn.
var _tail_local := Vector3(0.0, 0.0, 0.09)


func _ready() -> void:
	var tip := get_node_or_null("Tip") as Node3D
	if tip != null:
		tip_local = tip.position
	var tail := get_node_or_null("CableAttachPoint") as Node3D
	if tail != null:
		_tail_local = tail.position
	super._ready()
	HeldToolPlant.attach(self)   # pushed against the pad or the book, it tilts about its tip rather than going through
	var turn := HeldToolTurn.attach(self)        # the holding hand's stick turns it in the hand
	HeldToolHand.attach(self, tip_local.length() * 2.0, turn)   # which is drawn holding it as a pencil
	set_rows([[HeldToolTurn.HINT_ROW, HeldHint.PLATFORM_VR, ["quest_stick_{s}_press"], "Use {g} to turn it in your hand"]])


func _get_grab_point(grabber: Node3D, current: XRToolsGrabPoint) -> XRToolsGrabPoint:
	var pickup := grabber as XRToolsFunctionPickup
	if pickup == null:
		return super(grabber, current)
	return aim_hold(pickup)


## Its hand hold, aimed for `pickup`'s hand as the player has it now (HeldToolTurn).
func aim_hold(pickup: XRToolsFunctionPickup, quiet := false) -> XRToolsGrabPoint:
	# Its origin is its middle, so it is twice as long as its tip is far.
	_hand_hold = Stylus.aim_hand_hold(self, _hand_hold, tip_local, tip_local.length() * 2.0, pickup, quiet)
	return _hand_hold


## The tip, in the world.
func poke_tool_tip() -> Vector3:
	return global_transform * tip_local


## The tip is the pen's button: pressed, it sinks into the nose (sega/pico/controller: `TipPivot`, 0.8 toward the
## cord, the model's own figure and an estimate; the stand-in's `TipCone` the same). Set by the console from the pen's
## press each frame (RetroSystemModelPico._sync_pen_tip); only what is drawn moves, poke_tool_tip() never does.
const TIP_TRAVEL := 0.0008

var _tip_pressed := false
var _tip_parts: Array[Node3D] = []
var _tip_rests: Array[Vector3] = []


func set_tip_pressed(on: bool) -> void:
	if on == _tip_pressed:
		return
	_tip_pressed = on
	if on and _tip_parts.is_empty():
		_find_tip_parts()
	# Toward the cord, from the tip: the way the button travels, in each part's parent frame.
	var back := (_tail_local - tip_local).normalized()
	for i in _tip_parts.size():
		var part := _tip_parts[i]
		if not is_instance_valid(part):
			continue
		var dir := (part.get_parent() as Node3D).global_basis.inverse() * (global_basis * back) \
				if part.get_parent() is Node3D else back
		part.position = _tip_rests[i] + (dir.normalized() * TIP_TRAVEL if on else Vector3.ZERO)


## Every TipPivot (a model's, each level of it) or, with none, the stand-in's TipCone. Looked for at the first press,
## after any mod has dressed the pen.
func _find_tip_parts() -> void:
	for n: Node in find_children("TipPivot", "Node3D", true, false):
		_tip_parts.append(n as Node3D)
	if _tip_parts.is_empty():
		var cone := get_node_or_null("TipCone") as Node3D
		if cone != null:
			_tip_parts.append(cone)
	for part in _tip_parts:
		_tip_rests.append(part.position)
	if _tip_parts.is_empty():
		print("[Pico] %s: no TipPivot or TipCone to press" % name)


func well_reach() -> float:
	return 0.06


func hint_height() -> float:
	return 0.08


## White, as on the US and European pens (sega/pico/controller).
func cord_color() -> Color:
	return Color(0.88, 0.87, 0.83)
