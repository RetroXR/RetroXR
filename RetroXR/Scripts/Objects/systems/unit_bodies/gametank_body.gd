## GameTankBody -- Clydeware's GameTank and its pad in boxes, at the sizes and places of
## RetroXR-models clydeware/gametank. The badge is blank: the maker's logo is not ours to draw.
class_name GameTankBody
extends AnchoredBody

const CONSOLE := "gametank_console"
const PAD := "gametank_pad"
const BLUE := [SOLID, Color8(24, 48, 196)]
const TRAY := [SOLID, Color8(38, 38, 41)]
const BADGE := [SOLID, Color8(172, 172, 170)]
const PAD_CASE := [SOLID, Color8(64, 67, 72)]
const PAD_BLUE := [SOLID, Color8(24, 52, 188)]
const KEYS := [SOLID, Color8(32, 32, 34)]
const LAMP := Color8(120, 22, 20)

var _kind := ""


func _init(kind: String) -> void:
	_kind = kind


static func make(kind: String) -> Node3D:
	return raise(kind, GameTankBody.new(kind))


func _build() -> void:
	if _kind == PAD:
		_build_pad()
	else:
		_build_console()


func _build_console() -> void:
	loft(TRAY, rrect(-102.9, 102.9, -81.9, 78.4, [5.0, 5.0, 5.0, 5.0]), [Vector2(3.0, 0.0), Vector2(22.0, 0.0)], Callable(), true, false)
	loft(BLUE, rrect(-102.9, 102.9, -81.9, 78.4, [5.0, 5.0, 5.0, 5.0]), [Vector2(22.0, 0.0), Vector2(39.4, 0.0), Vector2(42.4, 3.0)], Callable(), false)
	for at: Vector2 in [Vector2(-88.0, -66.0), Vector2(88.0, -66.0), Vector2(-88.0, 64.0), Vector2(88.0, 64.0)]:
		tube(DARK, Vector3(at.x, 3.0, at.y), Vector3.DOWN, 5.0, 3.0)
	# The slot, the plain badge, the switches' bezel and the vents.
	top(HOLE, -31.0, 31.0, -42.6, -25.1, 42.45)
	box(BADGE, Vector3(-44.0, 42.4, 4.0), Vector3(44.0, 43.2, 26.0), ["-y"])
	box(TRAY, Vector3(-24.0, 42.4, 50.0), Vector3(24.0, 43.4, 70.0), ["-y"])
	for side: float in [-1.0, 1.0]:
		for i in 7:
			var z := -52.0 + 10.0 * float(i)
			top(HOLE, minf(side * 58.0, side * 92.0), maxf(side * 58.0, side * 92.0), z, z + 4.0, 42.45)
	for x: float in [-29.55, 29.6]:
		de9(Vector3(x, 13.05, 83.29), 4.9)
	phono(Vector3(55.6, 29.0, -81.95), 0.02, Color8(238, 186, 14))
	phono(Vector3(73.6, 29.0, -81.95), 0.02, Color8(222, 222, 216))
	for x: float in [55.6, 73.6]:
		box(DARK, Vector3(x - 5.2, 23.5, -82.9), Vector3(x + 5.2, 24.6, -81.9))
	barrel_jack(Vector3(34.2, 13.3, -95.8), Vector3(9.0, 11.0, 13.9))
	# The expansion connector, a socket in a metal shell. It takes nothing.
	box(STEEL, Vector3(51.0, 10.0, -84.6), Vector3(85.2, 16.2, -81.9), ["+z"])
	box(DARK, Vector3(54.0, 11.2, -84.8), Vector3(82.2, 15.0, -84.5), ["+z"])
	node("Case", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	box_cap("Button_Power", "ButtonPowerPivot", Vector3(-14.03, 45.83, 60.0), Vector3(-20.63, 40.8, 53.4), Vector3(-7.43, 45.83, 66.6), [SOLID, Color8(150, 30, 30)])
	_at = Vector3(-14.03, 45.83, 60.0)
	box([lamp(LAMP), LAMP], Vector3(-19.7, 45.8, 54.3), Vector3(-8.4, 46.0, 65.7), ["-y"])
	node("PowerLamp", "ButtonPowerPivot", _at, Quaternion.IDENTITY, true)
	_at = Vector3.ZERO
	box_cap("Button_Reset", "ButtonResetPivot", Vector3(14.03, 45.83, 60.0), Vector3(7.43, 40.8, 53.4), Vector3(20.63, 45.83, 66.6), [SOLID, Color8(214, 140, 30)])
	node("CartridgeAnchor", "", Vector3(0.0, 15.35, -33.9))
	node("Port1Anchor", "", Vector3(-29.55, 13.05, 83.29))
	node("Port2Anchor", "", Vector3(29.6, 13.05, 83.29))
	node("VideoAnchor", "", Vector3(55.6, 29.0, -81.95))
	node("AudioAnchor", "", Vector3(73.6, 29.0, -81.95))
	node("DcJackAnchor", "", Vector3(34.2, 13.3, -95.8))
	node("ExpansionAnchor", "", Vector3(68.1, 13.1, -84.6))


func _build_pad() -> void:
	var plan := rrect(-76.75, 76.75, -31.75, 31.75, [24.0, 24.0, 24.0, 24.0], 6)
	loft(PAD_CASE, plan, [Vector2(-0.5, 3.0), Vector2(3.0, 0.0), Vector2(15.0, 0.0)], Callable(), true, false)
	loft(PAD_BLUE, plan, [Vector2(15.0, 0.0), Vector2(17.5, 0.0), Vector2(20.2, 2.5)], Callable(), false)
	box(DARK, Vector3(-4.0, 1.7, -45.5), Vector3(4.0, 9.7, -31.0), ["+z"])
	node("Shell", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	cross(Vector3(-45.0, 12.65, 0.0), 24.0, 8.0, 14.8, 23.2, KEYS)
	round_cap("ButtonA", Vector3(45.0, 23.15, 10.0), 4.0, 14.8, 23.2, KEYS)
	round_cap("ButtonB", Vector3(55.0, 23.15, 0.0), 4.0, 14.8, 23.2, KEYS)
	# C is a bar laid across the other two, corner to corner.
	var c := Vector3(40.0, 23.15, -5.0)
	box_cap("ButtonC", "ButtonCPivot", c, c + Vector3(-9.0, -8.35, -3.5), c + Vector3(9.0, 0.05, 3.5), KEYS, -45.0)
	round_cap("ButtonS", Vector3(0.0, 23.15, -15.0), 4.0, 14.8, 23.2, KEYS)
	node("CordExit", "", Vector3(0.0, 5.7, -44.9))
