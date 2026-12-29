## DualShock4 -- the PlayStation 4's pad (sony/ps4/controller, 161 x 64 x 99 mm), as a primitive.
##
## No cord of its own: its Micro-B socket takes a USB-A to Micro-B lead, whose other end goes into a
## PlayStation 4's USB socket. Wired to a console that is on and then pulled, it keeps that port over the
## air, as a real one pairs.
##
## shadPS4 reads the RetroPad with each button where it lies: CROSS B, CIRCLE A, SQUARE Y, TRIANGLE X, L1 R1
## L2 R2 L3 R3 as themselves, OPTIONS START, and the touch pad's click SELECT. It has no SHARE, no PS button,
## no place on the touch pad and no motion, so SHARE and PS only sink under a finger.
##
## The light bar is its player's color while its console is on, and breathes orange on a charging station.
##
## A Back Button Attachment (Ps4BackButton) plugs into the sockets on its front edge, and so does a Charging
## Station's plug (Ps4ChargingStation): one or the other.
##
## The model's frame: the face up +Y, the top edge toward -Z. A mod's model goes in as Model before this is
## ready, with the parts and pivots under the same names.
class_name DualShock4
extends AnimatedController

const MM := 0.001
const GROUP := &"dualshock4"
const BACK_SEAT := "BackButtonSeat"

## The model's origin in the body's frame: the body's is the middle of the whole pad.
const MODEL_AT := Vector3(0.0, 0.02255, -0.00425)

## The middle of the extension port and the headphone jack beside it, mm in the model's frame: where the
## attachment's two plugs go in along -Z.
const PORTS_AT := Vector3(1.475, -12.9, 16.15)
## The extension port alone, which a charging station's plug goes in.
const EXT_AT := Vector3(-2.15, -12.9, 16.15)

## Pivot -> [bit, travel mm, the way in].
const KEYS := {
	"CrossPivot": [ControllerBindings.JOYPAD_B, 1.5, Vector3.DOWN],
	"CirclePivot": [ControllerBindings.JOYPAD_A, 1.5, Vector3.DOWN],
	"SquarePivot": [ControllerBindings.JOYPAD_Y, 1.5, Vector3.DOWN],
	"TrianglePivot": [ControllerBindings.JOYPAD_X, 1.5, Vector3.DOWN],
	"DPadUpPivot": [ControllerBindings.JOYPAD_UP, 1.2, Vector3.DOWN],
	"DPadDownPivot": [ControllerBindings.JOYPAD_DOWN, 1.2, Vector3.DOWN],
	"DPadLeftPivot": [ControllerBindings.JOYPAD_LEFT, 1.2, Vector3.DOWN],
	"DPadRightPivot": [ControllerBindings.JOYPAD_RIGHT, 1.2, Vector3.DOWN],
	"OptionsPivot": [ControllerBindings.JOYPAD_START, 0.6, Vector3(0.0, -0.979, 0.202)],
	"TouchpadPivot": [ControllerBindings.JOYPAD_SELECT, 0.5, Vector3.DOWN],
	"L1Pivot": [ControllerBindings.JOYPAD_L, 1.0, Vector3.BACK],
	"R1Pivot": [ControllerBindings.JOYPAD_R, 1.0, Vector3.BACK],
}
## No bit in the core: they sink under a finger.
const IDLE_KEYS := {"SharePivot": [0.6, Vector3(0.0, -0.98, 0.201)], "PSPivot": [0.8, Vector3(0.0, -0.952, -0.306)]}
const TRIGGERS := {"L2Pivot": ControllerBindings.JOYPAD_L2, "R2Pivot": ControllerBindings.JOYPAD_R2}
const TRIGGER_DEG := 12.0
const TRIGGER_SPEED := 14.0
const STICK_DEG := 18.0

const PLAYER_LIGHTS: Array[Color] = [Color(0.05, 0.12, 1.0), Color(1.0, 0.03, 0.03), Color(0.03, 0.85, 0.08), Color(1.0, 0.1, 0.55)]
const CHARGE_LIGHT := Color(1.0, 0.35, 0.02)
const LIGHT_ENERGY := 2.0

const BLACK := Color8(28, 28, 31)
const KEY := Color8(20, 20, 22)

## Nothing outside may write them: seated_back_button() and the station say.
var _back_seat: XRToolsSnapZone = null
var _back: Ps4BackButton = null
var _station: Ps4ChargingStation = null
var _triggers: Array[Dictionary] = []
var _light: StandardMaterial3D = null


func _ready() -> void:
	_build_shell()
	_add_lead_anchor()
	super._ready()
	add_to_group(GROUP)
	var socket := lead_port().get_node_or_null("UsbMicroBSocket") as Node3D if lead_port() != null else null
	if socket != null:
		socket.visible = _is_stand_in()
	_build_back_seat()


func _model() -> Node3D:
	return get_node_or_null("Model") as Node3D


func _model_node(stem: String) -> Node3D:
	var part := _model().find_child(stem, true, false) as Node3D if _model() != null else null
	if part == null:
		push_warning("[DualShock4] not in the model: %s" % stem)
	return part


func _is_stand_in() -> bool:
	return _model() != null and _model().has_meta(&"stand_in")


## A point of the model, mm, in the pad's own frame.
func model_point(at_mm: Vector3) -> Vector3:
	return (_model().transform if _model() != null else Transform3D.IDENTITY) * (at_mm * MM)


## The socket looks out of the top edge, its wide side toward the face.
func _add_lead_anchor() -> void:
	var port := _model_node("UsbPort")
	if port == null or port.has_node("LeadSocket"):
		return
	var at := Marker3D.new()
	at.name = "LeadSocket"
	at.basis = Basis(Vector3.UP, PI)
	port.add_child(at)


# ── controls ─────────────────────────────────────────────────────────────────

func _cache_meshes() -> void:
	_anim.buttons.clear()
	_triggers.clear()
	for stem: String in KEYS:
		var part := _model_node(stem)
		if part != null:
			_anim.buttons.append({"node": part, "rest": part.transform, "bit": int(KEYS[stem][0]), "depth": float(KEYS[stem][1]) * MM,
				"dir": (KEYS[stem][2] as Vector3).normalized()})
	for stem: String in TRIGGERS:
		var part := _model_node(stem)
		if part != null:
			_triggers.append({"node": part, "rest": part.transform, "bit": int(TRIGGERS[stem]), "now": 0.0})
	_anim.stick_l = _rocker("StickLPivot")
	_anim.stick_r = _rocker("StickRPivot")
	_anim.stick_tilt_deg = STICK_DEG
	_anim.stick_click = 0.001
	var bar := _model_node("LightBar") as MeshInstance3D
	if bar == null or bar.mesh == null:
		return
	for i in bar.mesh.get_surface_count():
		var was := bar.get_active_material(i) as StandardMaterial3D
		if was != null:
			_light = was.duplicate() as StandardMaterial3D
			_light.emission_enabled = true
			_light.emission_energy_multiplier = 0.0
			bar.set_surface_override_material(i, _light)
			break


func _rocker(stem: String) -> Dictionary:
	var part := _model_node(stem)
	return {"node": part, "rest": part.transform, "pivot": part.position} if part != null else {}


func _extra_poke_targets() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for stem: String in IDLE_KEYS:
		var part := _model_node(stem)
		if part != null:
			out.append(ControlPoke.button(part, -1, (IDLE_KEYS[stem][1] as Vector3).normalized(), {"depth": float(IDLE_KEYS[stem][0]) * MM}))
	for t: Dictionary in _triggers:
		out.append({"node": t["node"], "rest": t["rest"], "dir": Vector3.BACK, "bit": int(t["bit"])})
	return out


func _animate(delta: float) -> void:
	super(delta)
	for t: Dictionary in _triggers:
		var want := 1.0 if (_cur_btn & (1 << int(t["bit"]))) != 0 else 0.0
		t["now"] = lerpf(float(t["now"]), want, clampf(TRIGGER_SPEED * delta, 0.0, 1.0))
		var rest: Transform3D = t["rest"]
		# The free edge hangs below the hinge and comes in toward the player.
		(t["node"] as Node3D).transform = Transform3D(rest.basis * Basis(Vector3.LEFT, deg_to_rad(TRIGGER_DEG * float(t["now"]))), rest.origin)
	_update_light()


## Off, its player's color, or charging: what the light bar shows now, black for off.
func light_color() -> Color:
	var sys := get_connected_system()
	var port := get_port_index()
	if sys != null and sys.is_powered_on and port >= 0:
		return PLAYER_LIGHTS[port % PLAYER_LIGHTS.size()]
	return CHARGE_LIGHT if is_charging() else Color.BLACK


func _update_light() -> void:
	if _light == null:
		return
	var color := light_color()
	if color == Color.BLACK:
		_light.emission_energy_multiplier = 0.0
		return
	_light.emission = color
	var breath := 1.0
	if color == CHARGE_LIGHT:
		breath = 0.5 - 0.5 * cos(Time.get_ticks_msec() * 0.001 * TAU / 4.0)
	_light.emission_energy_multiplier = LIGHT_ENERGY * breath


# ── the charging station ─────────────────────────────────────────────────────

func set_station(station: Ps4ChargingStation) -> void:
	_station = station


func is_docked() -> bool:
	return is_instance_valid(_station)


func is_charging() -> bool:
	return is_docked() and _station.is_powered()


# ── the back button ──────────────────────────────────────────────────────────

func _build_back_seat() -> void:
	if has_node(BACK_SEAT):
		return
	_back_seat = CoverSlots.make_zone(BACK_SEAT, String(Ps4BackButton.GROUP), 0.05, self)
	_back_seat.add_to_group(ScenePersistence.MOD_ZONE_GROUP)
	_back_seat.snap_filter = func(_what: Node3D) -> bool: return not is_docked()
	_back_seat.position = model_point(PORTS_AT) - Ps4BackButton.PORT_SEAT * MM
	_back_seat.has_picked_up.connect(_on_back_button_on)
	_back_seat.has_dropped.connect(_on_back_button_off)


func _on_back_button_on(what: Node3D) -> void:
	_back = what as Ps4BackButton
	if _back == null:
		return
	add_collision_exception_with(_back)
	SeatedCollision.lend(self, _back, _back_seat)
	_back.seated_on(self)
	if _poke != null:
		_poke.targets.append_array(_back.poke_targets())


func _on_back_button_off() -> void:
	SeatedCollision.withdraw_zone(self, _back_seat)
	if not is_instance_valid(_back):
		_back = null
		return
	remove_collision_exception_with(_back)
	if _poke != null:
		_poke.targets = _poke.targets.filter(func(t: Dictionary) -> bool: return not t.has("back_button"))
	_back.seated_on(null)
	_back = null


func seated_back_button() -> Ps4BackButton:
	return _back if is_instance_valid(_back) else null


# ── the stand-in ─────────────────────────────────────────────────────────────

func _build_shell() -> void:
	var model := _model()
	if model == null or model.get_child_count() > 0:
		return
	model.set_meta(&"stand_in", true)
	var shell := StandInSolids.paint(BLACK, 0.55)
	var key := StandInSolids.paint(KEY, 0.35)
	var dark := StandInSolids.paint(Color8(9, 9, 10), 0.5)
	# An outline seen from above is (x, z); heights go in negated.
	var flat := Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO)
	var s := StandInSolids.new()
	s.slab(shell, ConnectorShapes.rrect(150.0, 56.0, 20.0, 5, Vector2(0.0, -12.0)), 1.6, 27.0, flat, Vector2(0.96, 0.9))
	for x: float in [-1.0, 1.0]:
		s.post(shell, Vector3(48.8 * x, -25.0, -13.5), Vector3.UP, 24.2, 28.5, 28.0, 32)
		s.post(shell, Vector3(53.0 * x, -14.0, 0.0), Vector3(0.24 * x, -0.42, 0.87), 46.0, 21.0, 13.0, 20)
		s.post(dark, Vector3(25.0 * x, -16.0, 5.05), Vector3.UP, 13.5, 15.0, 13.8, 28)
	s.slab(shell, ConnectorShapes.rrect(58.0, 24.0, 5.0, 3, Vector2(0.0, 5.0)), 3.0, 22.0, flat)
	# The front edge's two sockets.
	s.box(dark, Vector3(-6.6, -14.7, 16.0), Vector3(2.4, -11.1, 17.15))
	s.post(dark, Vector3(5.1, -12.9, 16.0), Vector3.BACK, 1.2, 2.6)
	# The speaker's holes.
	for i in 9:
		s.post(dark, Vector3(-8.0 + 2.0 * i, -3.2, -1.5), Vector3.UP, 0.4, 0.55, -1.0, 8)
	s.commit(model, "Body")
	StandInSolids.words(model, "SHARE", Vector3(-32.0, -0.4, -40.0), 1.4, Color8(130, 130, 134))
	StandInSolids.words(model, "OPTIONS", Vector3(32.0, -0.4, -40.0), 1.4, Color8(130, 130, 134))

	for row: Array in [["Cross", 48.78, -4.89, "\u2715", Color8(124, 150, 208)], ["Circle", 60.25, -16.37, "\u25CB", Color8(214, 96, 106)],
			["Square", 37.28, -16.39, "\u25A1", Color8(206, 134, 178)], ["Triangle", 48.78, -27.88, "\u25B3", Color8(74, 176, 158)]]:
		var pivot := StandInSolids.empty(model, str(row[0]) + "Pivot", Vector3(row[1], 2.0, row[2]))
		var cap := StandInSolids.new()
		cap.post(key, Vector3(0.0, -5.0, 0.0), Vector3.UP, 5.0, 5.1, 4.7, 24)
		cap.commit(pivot, row[0])
		StandInSolids.words(pivot, row[3], Vector3(0.0, 0.15, 0.0), 6.0, row[4])
	for row: Array in [["Up", 0.0, -1.0], ["Down", 0.0, 1.0], ["Left", -1.0, 0.0], ["Right", 1.0, 0.0]]:
		var arm := StandInSolids.new()
		var out := Vector2(row[1], row[2])
		var side := Vector2(-out.y, out.x) * 4.3
		var tip := out * 13.0
		var root := out * 6.0
		var home := PackedVector2Array([out * 1.6, root - side, tip - side, tip + side, root + side])
		arm.slab(key, home, -1.8, 4.0, flat)
		arm.commit(StandInSolids.empty(model, "DPad%sPivot" % row[0], Vector3(-48.77, 0.0, -16.38)), "DPad" + str(row[0]))
	_cap(model, "PS", Vector3(0.0, -3.74, 5.73), 4.7, key)
	_long_cap(model, "Share", Vector3(-32.0, -0.31, -32.01), key)
	_long_cap(model, "Options", Vector3(32.0, -0.32, -32.01), key)
	var pad := StandInSolids.new()
	pad.slab(StandInSolids.paint(Color8(24, 24, 27), 0.45), ConnectorShapes.rrect(52.0, 31.0, 3.0, 3), -0.6, 1.6, flat)
	pad.commit(StandInSolids.empty(model, "TouchpadPivot", Vector3(0.0, -0.8, -24.85)), "Touchpad")
	for x: float in [-1.0, 1.0]:
		var tag := "L" if x < 0.0 else "R"
		var one := StandInSolids.new()
		one.slab(key, ConnectorShapes.rrect(27.0, 8.6, 3.5, 3), -1.0, 8.0)
		one.commit(StandInSolids.empty(model, tag + "1Pivot", Vector3(48.35 * x, -8.5, -41.0)), tag + "1")
		var two := StandInSolids.new()
		two.slab(key, ConnectorShapes.rrect(26.0, 18.0, 5.0, 3, Vector2(0.0, -8.5)), -6.0, 6.0)
		two.commit(StandInSolids.empty(model, tag + "2Pivot", Vector3(48.35 * x, -15.0, -37.76)), tag + "2")
		var stick := StandInSolids.new()
		var rubber := StandInSolids.paint(Color8(30, 30, 32), 0.85)
		stick.post(rubber, Vector3(0.0, 0.0, 0.0), Vector3.UP, 14.0, 6.0, 5.4)
		stick.post(rubber, Vector3(0.0, 14.0, 0.0), Vector3.UP, 4.6, 12.4, 12.7, 28)
		stick.ring(rubber, ConnectorShapes.circle(12.7, 28), ConnectorShapes.circle(10.2, 28), Vector2.ZERO, -19.0, -18.5, flat)
		stick.commit(StandInSolids.empty(model, "Stick%sPivot" % tag, Vector3(25.0 * x, -9.56, 5.05)), "Stick" + tag)
	var bar := StandInSolids.new()
	bar.box(StandInSolids.paint(Color8(70, 72, 78), 0.2), Vector3(-19.0, -4.0, -8.0), Vector3(19.0, 4.0, 0.0))
	bar.commit(StandInSolids.empty(model, "LightBarPivot", Vector3(0.0, -18.0, -33.0)), "LightBar")
	StandInSolids.empty(model, "UsbPort", Vector3(0.0, -25.4, -40.0))
	print("[DualShock4] %s built" % name)


static func _cap(model: Node3D, part: String, at: Vector3, r: float, mat: Material) -> void:
	var cap := StandInSolids.new()
	cap.post(mat, Vector3(0.0, -3.0, 0.0), Vector3.UP, 4.4, r, r - 0.4, 20)
	cap.commit(StandInSolids.empty(model, part + "Pivot", at), part)


static func _long_cap(model: Node3D, part: String, at: Vector3, mat: Material) -> void:
	var cap := StandInSolids.new()
	cap.slab(mat, ConnectorShapes.rrect(3.6, 8.6, 1.7, 3), -0.9, 3.0, Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO))
	cap.commit(StandInSolids.empty(model, part + "Pivot", at), part)
