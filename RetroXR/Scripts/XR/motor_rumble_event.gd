class_name MotorRumbleEvent
extends XRToolsRumbleEvent

## A pad's two motors, told apart. XRToolsRumbleEvent.magnitude is still the blend
## of both, which is all a plain pulse can play; HapticDriver plays these instead.

## The small fast motor and the big slow one, 0-1.
var weak := 0.0
var strong := 0.0
