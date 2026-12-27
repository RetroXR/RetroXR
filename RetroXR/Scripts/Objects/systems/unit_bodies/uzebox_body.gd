## UzeboxBody -- the Uzebox, a bare board on four feet, and its Uzenet module in blocks.
##
## Drawn for this game from the outside sizes and the places of the sockets alone: a plain
## board and plain blocks for the parts, with no traces, no print and none of the Uzebox
## project's own artwork.
class_name UzeboxBody
extends AnchoredBody

const CONSOLE := "uzebox_console"
const UZENET := "uzenet_module"
const BOARD := [SOLID, Color8(158, 30, 34)]
const CHIP := [SOLID, Color8(26, 26, 28)]
const TIN := [METAL, Color8(190, 192, 194)]
const KEY := [SOLID, Color8(224, 224, 220)]
const LAMP := Color8(70, 110, 78)
## The board's faces.
const UNDER := 6.0
const TOP := 7.6

var _kind := ""


func _init(kind: String) -> void:
	_kind = kind


static func make(kind: String) -> Node3D:
	return raise(kind, UzeboxBody.new(kind))


func _build() -> void:
	if _kind == UZENET:
		_build_uzenet()
	else:
		_build_console()


func _build_console() -> void:
	box(BOARD, Vector3(-50.0, UNDER, -39.9), Vector3(50.0, TOP, 40.0))
	for at: Vector2 in [Vector2(-44.0, -34.0), Vector2(44.0, -34.0), Vector2(-44.0, 34.0), Vector2(44.0, 34.0)]:
		tube(DARK, Vector3(at.x, UNDER, at.y), Vector3.DOWN, 4.5, UNDER)
	# The processor, the video encoder, the regulator and a few cans.
	box(CHIP, Vector3(-26.0, TOP, -6.0), Vector3(26.0, 12.0, 8.0), ["-y"])
	box(CHIP, Vector3(-16.0, TOP, -24.0), Vector3(-6.0, 10.2, -14.0), ["-y"])
	box(CHIP, Vector3(-46.0, TOP, -20.0), Vector3(-36.0, 12.0, -15.0), ["-y"])
	for at: Vector2 in [Vector2(-28.0, -18.0), Vector2(6.0, -20.0), Vector2(-40.0, -7.0)]:
		tube(TIN, Vector3(at.x, TOP, at.y), Vector3.UP, 3.2, 8.0, 10)
	box(TIN, Vector3(-6.0, TOP, 14.0), Vector3(5.0, 11.0, 18.5), ["-y"])
	# Two Super NES sockets on the front, seven contacts each.
	for x: float in [-27.85, 27.4]:
		_snes_port(Vector3(x, 8.06, 58.7))
	# The back: power, S-Video, the picture and the sound, and the card's metal cage.
	barrel_jack(Vector3(-42.8, 13.9, -39.9), Vector3(9.0, 12.6, 13.0))
	box(CHIP, Vector3(-36.8, TOP, -39.9), Vector3(-22.8, 21.0, -27.0), ["-y"])
	_disc(HOLE, Vector3(-29.8, 14.55, -39.95), 4.6)
	for at: Vector2 in [Vector2(-1.7, 1.2), Vector2(1.7, 1.2), Vector2(-2.6, -1.4), Vector2(2.6, -1.4)]:
		tube(STEEL, Vector3(-29.8 + at.x, 14.55 + at.y, -39.9), Vector3.FORWARD, 0.5, 0.2, 6)
	for row: Array in [[-15.71, Color8(238, 186, 14)], [-3.01, Color8(190, 26, 44)]]:
		var x := float(row[0])
		box([SOLID, row[1]], Vector3(x - 5.0, TOP, -39.0), Vector3(x + 5.0, 20.0, -29.0), ["-y"])
		phono(Vector3(x, 14.4, -47.8), 8.8, row[1])
	box(TIN, Vector3(20.1, TOP + 2.4, -38.5), Vector3(48.1, TOP + 3.2, -12.0))
	for x: float in [20.1, 47.3]:
		box(TIN, Vector3(x, TOP, -38.5), Vector3(x + 0.8, TOP + 2.4, -12.0), ["-y", "+y"])
	# EXT, the Uzenet module's header, and the programming header.
	box(CHIP, Vector3(-44.9, TOP, 11.3), Vector3(-39.9, 9.94, 29.0), ["-y"])
	for i in 6:
		for x: float in [-43.65, -41.11]:
			var z := 20.18 + 2.54 * (float(i) - 2.5)
			box(STEEL, Vector3(x - 0.3, 9.94, z - 0.3), Vector3(x + 0.3, 15.0, z + 0.3), ["-y"])
	box([SOLID, Color8(38, 62, 150)], Vector3(5.8, TOP, -38.6), Vector3(16.1, 11.3, -34.0), ["-y"])
	for x: float in [-29.14, 27.47]:
		box(CHIP, Vector3(x - 3.0, TOP, 23.53), Vector3(x + 3.0, 10.2, 29.53), ["-y"])
	node("Console", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	tube([lamp(LAMP), LAMP], Vector3(0.8, TOP, 37.96), Vector3.UP, 1.6, 11.3 - TOP, 10)
	node("PowerLED", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	box_cap("ButtonReset", "ButtonResetPivot", Vector3(-29.14, 10.5, 26.53), Vector3(-30.9, 9.9, 24.8), Vector3(-27.4, 12.0, 28.3), KEY)
	box_cap("ButtonPower", "ButtonPowerPivot", Vector3(27.47, 10.5, 26.53), Vector3(25.7, 9.9, 24.8), Vector3(29.2, 12.0, 28.3), KEY)
	for row: Array in [["LampAnchor", Vector3(0.8, 11.3, 37.96)], ["Controller1Anchor", Vector3(-27.85, 8.06, 59.0)],
			["Controller2Anchor", Vector3(27.4, 8.06, 59.0)], ["PowerAnchor", Vector3(-42.8, 13.9, -39.9)],
			["SVideoAnchor", Vector3(-29.8, 14.55, -39.9)], ["VideoAnchor", Vector3(-15.71, 14.4, -47.8)],
			["AudioAnchor", Vector3(-3.01, 14.4, -47.8)], ["SDCardAnchor", Vector3(34.1, 7.9, -47.2)],
			["ExtAnchor", Vector3(-42.38, 9.94, 20.18)], ["ISPAnchor", Vector3(10.96, 11.3, -36.335)]]:
		node(row[0], "", row[1])


## A Super NES controller socket: a black block, its mouth and the seven pins, four and three.
func _snes_port(mouth: Vector3) -> void:
	box(CHIP, mouth + Vector3(-19.0, -5.9, -19.0), mouth + Vector3(19.0, 6.4, 0.0))
	face(HOLE, mouth.x - 16.5, mouth.x + 16.5, mouth.y - 4.0, mouth.y + 4.0, mouth.z + 0.03)
	for i in 7:
		var x := mouth.x - 12.6 + 3.9 * float(i) + (2.0 if i > 3 else 0.0)
		tube(STEEL, Vector3(x, mouth.y, mouth.z + 0.02), Vector3.BACK, 0.9, 0.12, 6)


func _build_uzenet() -> void:
	offset_mm = Vector3(0.0, -8.25, 0.0)
	box(CHIP, Vector3(-2.5, 0.0, -7.7), Vector3(2.5, 8.6, 7.9))
	box(BOARD, Vector3(-9.01, 8.6, -20.25), Vector3(9.01, 10.2, 20.25))
	box(CHIP, Vector3(-8.4, 10.2, -20.0), Vector3(8.4, 11.0, 4.0), ["-y"])
	box(TIN, Vector3(-6.2, 11.0, -13.0), Vector3(6.2, 13.4, 3.0), ["-y"])
	box(CHIP, Vector3(-3.0, 10.2, 7.0), Vector3(3.0, 11.8, 12.5), ["-y"])
	for x: float in [-3.8, -1.3, 1.3, 3.8]:
		box(STEEL, Vector3(x - 0.3, 10.2, 15.7), Vector3(x + 0.3, 16.5, 16.3), ["-y"])
	node("Body", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	node("HeaderAnchor", "", Vector3(0.0, 0.0, 0.14))
