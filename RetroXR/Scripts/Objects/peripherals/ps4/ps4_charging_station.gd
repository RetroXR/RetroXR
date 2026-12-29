## Ps4ChargingStation -- Sony's DualShock 4 Charging Station (sony/ps4/charging-station), a primitive: a
## dock with two upright plugs a pad's extension port goes down on, one behind the other, each pad leaning
## back with its face to you. Its adaptor's plug goes into the jack underneath; while that supply is live a
## pad in it breathes orange (no charge is modeled).
##
## The model's frame: the front +Z, standing on y 0. A mod's model goes in as Model before this is ready.
class_name Ps4ChargingStation
extends XRToolsPickable

const DC_PORT := preload("res://Scenes/Objects/cables/barrel_dc_port.tscn")
const MM := 0.001
const PLUG := "eiaj_02"
## Never renamed: a save names the socket a plug is in, and the seat a pad is in, by them.
const INLET_NAME := "PowerInlet"
const SEATS: Array[String] = ["Pad1Seat", "Pad2Seat"]
## How far a plug leans from upright, toward the back.
const LEAN_DEG := 20.5
const HINT_HEIGHT := 0.10

var _input: PowerInput = null
var _seats: Array[XRToolsSnapZone] = []


func _init() -> void:
	# The jack is there before a save looks for it.
	var jack := DC_PORT.instantiate() as DcPort
	jack.name = INLET_NAME
	jack.connector = PLUG
	add_child(jack)


func _ready() -> void:
	_build()
	super._ready()
	add_to_group("spawned")
	HeldHint.attach(self, true, HINT_HEIGHT)
	_place_jack()
	for at in SEATS:
		_build_seat(at)
	_input = PowerInput.on(self)
	_input.label = "DualShock 4 Charging Station (%s)" % name
	_input.noun = "charging station"
	_input.add_inlet(get_node(INLET_NAME))


func _model() -> Node3D:
	return get_node_or_null("Model") as Node3D


func _marker(at: String) -> Vector3:
	var node := _model().find_child(at, true, false) as Node3D if _model() != null else null
	if node == null:
		push_warning("[Ps4ChargingStation] not in the model: %s" % at)
		return Vector3.ZERO
	return _model().transform * node.position


## Its mouth looks down, and the lead goes out of the back.
func _place_jack() -> void:
	var jack := get_node(INLET_NAME) as Node3D
	jack.transform = Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), _marker("DCIn"))
	for drawn: String in ["DcMouth", "DcPin"]:
		var part := jack.get_node_or_null(drawn) as Node3D
		if part != null:
			part.visible = _model() != null and _model().has_meta(&"stand_in")


## The pad's frame in its seat: its extension port, which looks toward the player's side, down on the plug,
## its face to the front.
static func pad_basis() -> Basis:
	var lean := deg_to_rad(LEAN_DEG)
	return Basis(Vector3.RIGHT, Vector3(0.0, sin(lean), cos(lean)), Vector3(0.0, -cos(lean), sin(lean)))


func _build_seat(at: String) -> void:
	var zone := CoverSlots.make_zone(at, String(DualShock4.GROUP), 0.06, self)
	zone.add_to_group(ScenePersistence.MOD_ZONE_GROUP)
	zone.snap_filter = _takes
	# A pad's body stands on its own middle: its origin in the seat, by its own word where the port is.
	zone.transform = Transform3D(pad_basis(), _marker(at) - pad_basis() * _pad_port())
	zone.has_picked_up.connect(_on_pad_in.bind(zone))
	zone.has_dropped.connect(_on_pad_out.bind(zone))
	_seats.append(zone)


## The extension port in the pad's own frame (DualShock4.model_point of a pad as it is shipped).
static func _pad_port() -> Vector3:
	return DualShock4.EXT_AT * MM + DualShock4.MODEL_AT


## Not one with a back button on: that has the port.
func _takes(what: Node3D) -> bool:
	var pad := what as DualShock4
	return pad != null and pad.seated_back_button() == null


func _on_pad_in(what: Node3D, zone: XRToolsSnapZone) -> void:
	var pad := what as DualShock4
	if pad == null:
		return
	zone.set_meta(&"pad", pad)
	pad.set_station(self)
	print("[Ps4ChargingStation] %s: %s in %s (%s)" % [name, pad.name, zone.name, "charging" if is_powered() else "no supply"])


func _on_pad_out(zone: XRToolsSnapZone) -> void:
	var pad: Variant = zone.get_meta(&"pad", null)
	zone.remove_meta(&"pad")
	if is_instance_valid(pad):
		(pad as DualShock4).set_station(null)


## Its adaptor's plug in the jack, and power by the room's rule.
func is_powered() -> bool:
	var jack := get_node_or_null(INLET_NAME) as Port
	return jack != null and jack.seated_plug() != null and _input != null and _input.is_live()


# ── the stand-in ─────────────────────────────────────────────────────────────

func _build() -> void:
	var model := _model()
	if model == null or model.get_child_count() > 0:
		return
	model.set_meta(&"stand_in", true)
	var shell := StandInSolids.paint(Color8(26, 26, 28), 0.5)
	var dark := StandInSolids.paint(Color8(12, 12, 13), 0.4)
	var flat := Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO)
	var lean := deg_to_rad(LEAN_DEG)
	var up := Vector3(0.0, cos(lean), -sin(lean))
	var s := StandInSolids.new()
	# Open underneath at the back, for the adaptor's plug.
	s.slab(shell, ConnectorShapes.rrect(45.0, 135.0, 12.0, 5), -36.0, -9.5, flat)
	s.slab(shell, ConnectorShapes.rrect(45.0, 88.0, 12.0, 5, Vector2(0.0, 23.5)), -9.5, 0.0, flat)
	for x: float in [-19.0, 19.0]:
		s.box(shell, Vector3(x - 3.0, 0.0, -56.0), Vector3(x + 3.0, 9.5, -18.0))
	for at: Vector3 in [Vector3(0.0, 52.3, 33.2), Vector3(0.0, 52.3, -27.29)]:
		s.post(shell, at - up * 22.0, up, 13.5, 14.0, 10.0, 24)
		s.slab(dark, ConnectorShapes.rrect(6.3, 3.0, 0.4, 1), -9.0, 0.0, Transform3D(Basis(Vector3.RIGHT, Vector3.RIGHT.cross(-up).normalized() * -1.0, up).orthonormalized(), at))
	s.commit(model, "Dock")
	StandInSolids.words(model, "SONY", Vector3(22.7, 20.0, 0.0), 6.0, Color8(150, 150, 154), Basis(Vector3.UP, PI * 0.5))
	StandInSolids.empty(model, "Pad1Seat", Vector3(0.0, 52.3, 33.2))
	StandInSolids.empty(model, "Pad2Seat", Vector3(0.0, 52.3, -27.29))
	StandInSolids.empty(model, "DCIn", Vector3(0.0, 9.0, -37.6))
	print("[Ps4ChargingStation] %s built" % name)
