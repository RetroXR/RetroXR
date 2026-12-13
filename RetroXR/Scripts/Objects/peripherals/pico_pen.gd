## PicoPen — the Sega Pico's Magic Pen: wired to the console by its cord (ArcadeHeldGear: built with the machine, a
## cradle in the pen's channel, a VerletRope to the console's `PenCordAnchor`), and a poking tool: held, its tip
## pokes in the hand's place (PokeTip.held_tool), so it draws on the console's pad (PicoTouchPad) and presses
## its buttons as a fingertip does.
class_name PicoPen
extends ArcadeHeldGear

## The point that pokes, in this body's frame (the scene's `Tip` marker).
var tip_local := Vector3(0.0, 0.0, -0.09)


func _ready() -> void:
	var tip := get_node_or_null("Tip") as Node3D
	if tip != null:
		tip_local = tip.position
	super._ready()
	HeldToolPlant.attach(self)   # pushed against the pad or the book, it tilts about its tip rather than going through


## The tip, in the world.
func poke_tool_tip() -> Vector3:
	return global_transform * tip_local


func well_reach() -> float:
	return 0.06


func hint_height() -> float:
	return 0.08


## White, as on the US and European pens (sega/pico/controller).
func cord_color() -> Color:
	return Color(0.88, 0.87, 0.83)
