## SonyJs55 -- Sony's JS-55 joystick for the MSX, a primitive stand-in.
##
## The CX40's arrangement (the stick is the D-pad), with the MSX's two triggers: the head's fire
## buttons, one in each end, are trigger 1 and the wide gray key on the base is trigger 2, which
## blueMSX reads as A and B. The game's X and Y buttons are the same two, for the other hand.
##
## It has no SELECT and never sends one (_send_joypad): blueMSX opens a keyboard over the picture
## on it, which then takes the stick. The machine takes it out of every other pad's frame too
## (RetroSystem.filter_port_input).
##
## Sizes from RetroXR-models sony/msx/joystick (71.6 x 80.9 x 151.6 mm), the GLB's frame: Y up from
## the table, the player toward +Z, the cord out of -Z. A mod's model goes in as Model with the
## GLB's own part names (Stick, FireLeft, FireRight, TriggerKey), before _ready builds them.
class_name SonyJs55
extends AnimatedController

const MM := 0.001
const TILT_DEG := 8.0
const FIRE_PRESS := 0.0009
const KEY_PRESS := 0.0008
const TRIGGER_1 := ControllerBindings.JOYPAD_A
const TRIGGER_2 := ControllerBindings.JOYPAD_B
const DPAD := (1 << ControllerBindings.JOYPAD_UP) | (1 << ControllerBindings.JOYPAD_DOWN) \
	| (1 << ControllerBindings.JOYPAD_LEFT) | (1 << ControllerBindings.JOYPAD_RIGHT)

const BLACK := Color8(25, 26, 30)
const RUBBER := Color8(20, 20, 23)
const BLUE_GRAY := Color8(84, 106, 119)
const WARM_GRAY := Color8(109, 107, 97)
const METAL := Color8(200, 198, 192)
const CORD := Color8(26, 26, 28)
## The stick's pivot: it leans about the groove over the cone's band.
const STICK_AT := Vector3(0.0, 29.9, 22.6)
const HEAD_AT := Vector3(0.0, 65.5, 24.4)

## The last frame it sent (the tests read it).
var last_sent: Dictionary = {}


func _ready() -> void:
	_build_shell()
	super._ready()


func _cache_meshes() -> void:
	_anim.buttons.clear()
	for row: Array in [["FireLeft", TRIGGER_1, FIRE_PRESS, Vector3.RIGHT], ["FireRight", TRIGGER_1, FIRE_PRESS, Vector3.LEFT],
			["TriggerKey", TRIGGER_2, KEY_PRESS, Vector3.DOWN]]:
		var m := _find_mesh(row[0])
		if m == null:
			push_warning("[SonyJs55] control mesh not found: %s" % row[0])
			continue
		_anim.buttons.append({"node": m, "rest": m.transform, "bit": row[1], "depth": row[2], "dir": row[3]})
	var stick := find_child("Stick", true, false) as Node3D
	if stick == null:
		push_warning("[SonyJs55] control not found: Stick")
		return
	_anim.dpad = {"node": stick, "rest": stick.transform, "pivot": stick.position}


func _dpad_tilt_deg() -> float:
	return TILT_DEG


## UP leans the stick away from the player, to -Z.
func _dpad_pitch_sign() -> float:
	return -1.0


## The stick and the two triggers are all it has.
static func own_buttons(btn: int) -> int:
	var out := btn & DPAD
	if btn & ((1 << TRIGGER_1) | (1 << ControllerBindings.JOYPAD_X)):
		out |= 1 << TRIGGER_1
	if btn & ((1 << TRIGGER_2) | (1 << ControllerBindings.JOYPAD_Y)):
		out |= 1 << TRIGGER_2
	return out


func _send_joypad(btn: int, _alx: int, _aly: int, _arx: int, _ary: int) -> void:
	super._send_joypad(own_buttons(btn), 0, 0, 0, 0)


func _deliver_joypad(pad: Dictionary) -> void:
	# A poked cap joined after _send_joypad's own mask.
	pad["btn"] = own_buttons(int(pad["btn"]))
	last_sent = pad.duplicate()
	super._deliver_joypad(pad)


func _add_cable_to_scene() -> void:
	super()
	if plug_mesh_path.is_empty() and _cable_plug != null:
		var shape := ConnectorShapes.sony_msx_plug("joystick")
		_cable_plug.set_plug_shape(shape["mesh"], shape["exit"])
		_cable_rope.end_anchor_offset = _cable_plug.cable_anchor
		_cable_rope.rope_color = CORD


# ── the stand-in ─────────────────────────────────────────────────────────────

func _build_shell() -> void:
	var model := get_node_or_null("Model") as Node3D
	if model == null or model.get_child_count() > 0:
		return          # a mod's model is in place
	var black := AtariStMouse._paint(BLACK, 0.35)
	var rubber := AtariStMouse._paint(RUBBER, 0.3)
	# The base in its two halves, the grip's ribs down the lower one's sides.
	_box(model, "BaseLower", Vector3(-32.1, 1.5, -67.4), Vector3(32.1, 11.1, 67.4), black)
	_box(model, "BaseUpper", Vector3(-32.4, 11.1, -67.65), Vector3(32.4, 21.4, 67.65), black)
	for i in 15:
		var z := -37.6 + 5.0 * float(i)
		_box(model, "Rib", Vector3(-32.6, 2.5, z - 1.0), Vector3(32.6, 10.6, z + 1.0), rubber)
	for at: Vector2 in [Vector2(22.8, -55.25), Vector2(-22.8, -55.25), Vector2(22.8, 55.4), Vector2(-22.8, 55.4)]:
		_round(model, "Foot", Vector3(at.x, 0.8, at.y), 3.2, 3.2, 1.6, rubber)
	_round(model, "Cone", Vector3(0.0, 24.1, 22.6), 19.8, 13.5, 5.4, rubber)
	_box(model, "SwitchPlate", Vector3(-9.7, 7.0, 67.2), Vector3(9.8, 14.4, 68.2), rubber)
	_box(model, "SwitchKnob", Vector3(-5.8, 7.4, 68.0), Vector3(1.9, 15.0, 71.0), black)
	_box(model, "Relief", Vector3(-4.2, 7.4, -80.0), Vector3(4.2, 15.8, -67.6), rubber)
	_words(model, "Maker", "SONY", Vector3(0.0, 21.5, -56.6), 0.0075, METAL)
	# Trigger 2, the wide key.
	_box(model, "TriggerKey", Vector3(-19.9, 18.0, -41.7), Vector3(19.9, 24.3, -23.6), AtariStMouse._paint(WARM_GRAY, 0.5))
	# The stick: an empty at its pivot carrying the ribbed column and the head.
	var stick := Node3D.new()
	stick.name = "Stick"
	model.add_child(stick)
	stick.position = STICK_AT * MM
	_round(stick, "Column", Vector3(0.0, 10.0, 0.0), 12.6, 12.6, 24.0, rubber)
	for i in 8:
		_round(stick, "Ridge", Vector3(0.0, 1.4 + 2.02 * float(i), 0.0), 13.5, 13.5, 1.0, rubber)
	var at := HEAD_AT - STICK_AT
	_box(stick, "Head", at + Vector3(-35.1, -12.5, -26.0), at + Vector3(35.1, 9.0, 24.0), black)
	_box(stick, "HeadTop", at + Vector3(-31.0, 9.0, -22.0), at + Vector3(31.0, 15.4, 17.0), black)
	_box(stick, "Grip", at + Vector3(-27.4, 15.4, -18.0), at + Vector3(27.4, 15.8, 12.0), AtariStMouse._paint(BLACK, 0.8))
	for side: Array in [["FireLeft", -1.0], ["FireRight", 1.0]]:
		var x := float(side[1]) * 35.8
		_box(stick, side[0], Vector3(minf(x, x - float(side[1]) * 3.0), at.y - 8.0, at.z - 12.0),
			Vector3(maxf(x, x - float(side[1]) * 3.0), at.y + 1.6, at.z + 9.0), AtariStMouse._paint(BLUE_GRAY, 0.4))
	print("[SonyJs55] %s: the JS-55 built" % name)


static func _box(parent: Node3D, part: String, lo: Vector3, hi: Vector3, material: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = part
	var mesh := BoxMesh.new()
	mesh.size = (hi - lo) * MM
	mesh.material = material
	mi.mesh = mesh
	parent.add_child(mi)
	mi.position = (lo + hi) * 0.5 * MM


static func _round(parent: Node3D, part: String, at: Vector3, foot: float, top: float, height: float, material: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = part
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = foot * MM
	mesh.top_radius = top * MM
	mesh.height = height * MM
	mesh.radial_segments = 20
	mesh.rings = 1
	mesh.material = material
	mi.mesh = mesh
	parent.add_child(mi)
	mi.position = at * MM


static func _words(parent: Node3D, part: String, text: String, at: Vector3, height: float, ink: Color) -> void:
	var l := Label3D.new()
	l.name = part
	l.text = text
	l.font_size = 48
	l.pixel_size = height / 48.0
	l.outline_size = 0
	l.modulate = ink
	l.shaded = true
	l.double_sided = false
	parent.add_child(l)
	l.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), at * MM)
