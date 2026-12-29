## ConsoleTap -- the console makers' multitaps: one lead into a controller port, four to six sockets. Sega's Team
## Player also has a switch (`switch`) and, on its second model, a second lead (`second`).
## docs/dev/four-player-adapters.md has the cores' layouts.
##
## A model: under `Model`, added before _ready (api.dress(&"ConsoleTap", ...), returning unless `kind` is its own):
## `Body`, `Port1Anchor` (or `PortAAnchor`) up, `CordExit` (or `CordExit1`, `CordExit2`) and `SliderPivot` are found by name. It sets `plug_mesh_path`. With none, the game's stand-in.
class_name ConsoleTap
extends FourPlayerAdapter

const SPAWN_PREFIX := "console_tap:"
const MODEL := "res://imported-assets/peripherals/console_controllers/%s.glb"
const CORD := Color(0.10, 0.10, 0.105)
const _SATURN := {"systemid": "saturn", "group": "saturn_6player", "plug": [24.0, 8.0, 12.0], "cord": 1.0, "mass": 0.35,
	# Two on the left side, two in front, two on the right.
	"turn": [-90.0, -90.0, 0.0, 0.0, 90.0, 90.0], "routes": [[0, 1, 2, 3, 4, 5], [1, 2, 3, 4, 5, 6]], "port_two": 6, "mouth": [27.0, 10.5, 6.0]}
## Genesis Plus GX counts players over both ports: beside this one in port 1, port 2 is player 5.
const _GENESIS := {"systemid": "genesis", "plug": "de9", "cord": 1.0, "mass": 0.25, "turn": [0.0, 0.0, 0.0, 0.0],
	"routes": [[0, 1, 2, 3], [1, 2, 3, 4]], "port_two": 4, "port_two_told": 1,
	"switch": ["A", "B", "C", "D", "MULTI"], "step": 2.93, "built": 0}
## A pad that says it is the three-button one ("MD Joypad 3 Button"); the core gives all four sockets one kind.
const MD_PAD_3B := 257
## routes: the libretro port each socket is, by the console port the lead is in. port_two: where port 2 goes beside one in
## port 1. names: what the core calls the port itself; without, the tap is a core option (`group`, SystemPorts counts by it). mouth: a dark face over each socket the stand-in
## has none of: width, height, how far it stands off the anchor, mm.
const KINDS := {
	"jaguar_teamtap": {"label": "Team Tap", "systemid": "atarijaguar", "names": ["team tap"], "plug": "de9", "cord": 1.0,
		"mass": 0.3, "turn": [0.0, 0.0, 0.0, 0.0], "routes": [[0, 2, 3, 4], [1, 5, 6, 7]]},
	"pce_multitap": {"label": "Multitap", "systemid": "tg16", "group": "pce_multitap", "plug": [], "cord": 1.0,
		"mass": 0.25, "turn": [0.0, 0.0, 0.0, 0.0, 0.0], "routes": [[0, 1, 2, 3, 4]]},
	"saturn_6player_us": {"label": "6Player (MK-80102)"},
	"saturn_6player_jp": {"label": "Multi Terminal 6 (HSS-0103)"},
	"genesis_tap_mk1654": {"label": "Team Player (MK-1654)"},
	"genesis_tap_mk1647": {"label": "Team Player (MK-1647)", "second": true,
		"switch": ["EXTRA", "A", "B", "C", "D", "MULTI"], "step": 2.53, "built": 1},
	"genesis_tap_eu": {"label": "Team Player (Europe)"},
	"genesis_tap_jp": {"label": "Sega Tap (HAA-2652)"},
}
## The switch's places by what they do; A to D are the sockets, one at a time, straight to the console.
const MULTI := "MULTI"
const EXTRA := "EXTRA"  # EA's 4-Way Play, over both leads

## Set before it enters the tree.
@export var kind := "jaguar_teamtap"
var plug_mesh_path := ""
## Where the switch is, "" on a tap without one. Set before it enters the tree, or by throw_switch.
var switch_at := ""

var _spec := {}
var _second_cable: Node3D = null
var _second_plug: ControllerPlug = null
var _second_rope: VerletRope = null
var _second_exit: Node3D = null
var _second_system: RetroSystem = null
var _second_pending: Dictionary = {}
var _moving_port_two := false


static func kinds() -> Array:
	return KINDS.keys()


static func model_of(of_kind: String) -> String:
	return MODEL % of_kind


static func spec_of(of_kind: String) -> Dictionary:
	var row: Dictionary = KINDS[of_kind]
	return row if row.has("systemid") else row.merged(_GENESIS if of_kind.begins_with("genesis") else _SATURN)


func _ready() -> void:
	if not KINDS.has(kind):
		push_warning("[ConsoleTap] no kind '%s'" % kind)
		kind = "jaguar_teamtap"
	_spec = spec_of(kind)
	connector = Connectors.controller_port_of(_spec["systemid"])
	cable_length = _spec["cord"]
	mass = _spec["mass"]
	if _spec.has("group"):
		add_to_group(str(_spec["group"]))
	if not switch_at in places():
		switch_at = MULTI if MULTI in places() else ""
	super._ready()


func label() -> String:
	return str(_spec.get("label", kind))


func save_type() -> String:
	return "console_tap"


func _tag() -> String:
	return "ConsoleTap %s" % kind


func _mode_text() -> String:
	return "no switch" if switch_at.is_empty() else "at %s" % switch_at


## The switch's places, left to right; empty without one.
func places() -> Array:
	return _spec.get("switch", [])


## Whether every socket is live (always, on a tap without a switch).
func _all_live() -> bool:
	return switch_at.is_empty() or switch_at == MULTI or switch_at == EXTRA


func socket_count() -> int:
	return (spec_of(kind)["turn"] as Array).size()


func _dead_reason(_i: int) -> String:
	if _seat() < 0:
		return ": the lead is in no console"
	return ": both leads have to be in" if switch_at == EXTRA else ": the switch is on another"


# ── What the core is told ─────────────────────────────────────────────────────

func _port_two_moves_to() -> int:
	return int(_spec.get("port_two", -1)) if _all_live() else -1


func _port_two_told_on() -> int:
	return int(_spec.get("port_two_told", -1))


## CONTROL1 in port 1 and CONTROL2 in port 2 of one console, as EXTRA wants them.
func _both_in() -> bool:
	return _seat() == 0 and _second_system == _system and second_port() == 1


func _routes() -> Array[int]:
	var out: Array[int] = []
	out.resize(socket_count())
	out.fill(-1)
	var seat := _seat()
	var rows: Array = _spec["routes"]
	if seat < 0 or seat >= rows.size() or (switch_at == EXTRA and not _both_in()):
		return out
	if not _all_live():
		out["ABCD".find(switch_at)] = _base()
		return out
	# A second tap starts where port 2 has moved to; its own row says it for a lone one.
	var shift := _base() - int(rows[seat][0]) if _spec.has("port_two") else 0
	for i in out.size():
		out[i] = int(rows[seat][i]) + shift
	return out


func _owned_ports() -> Array[int]:
	var out: Array[int] = []
	for p: int in _routes():
		if p >= 0:
			out.append(p)
	# At EXTRA with a lead out, the port is still this tap's to call empty.
	if out.is_empty() and _seat() >= 0:
		out.append(_base())
	return out


## The port the lead is in is the tap, where the core has a name for one. Every other is the pad in its socket, or nothing.
func port_device(_machine: Node, port: int) -> Dictionary:
	if _spec.has("port_two_told"):
		if port == _seat():
			return seat_device()
		if port == 1 and _seat() == 0:
			return seat_device() if switch_at == EXTRA else _port_two_device()
		return {"type": RETRO_DEVICE_NONE, "names": PackedStringArray()}
	var i := _routes().find(port)
	if i == 0 and _spec.has("names"):
		return {"type": RETRO_DEVICE_JOYPAD, "names": PackedStringArray(_spec["names"])}
	var dev := socket_device(i)
	return dev if not dev.is_empty() else {"type": RETRO_DEVICE_NONE, "names": PackedStringArray()}


## What the Genesis port the lead is in has on it, by the switch.
func seat_device() -> Dictionary:
	if _all_live():
		if switch_at == EXTRA and not _both_in():
			return {"type": RETRO_DEVICE_NONE, "names": PackedStringArray()}
		var six := false
		for i in socket_count():
			var pad := socket_device(i)
			six = six or (not pad.is_empty() and int(pad["type"]) != MD_PAD_3B)
		return {"type": RETRO_DEVICE_JOYPAD, "names": PackedStringArray(["%d button + %s" % [
			6 if six else 3, "4-wayplay" if switch_at == EXTRA else "teamplayer"]])}
	var dev := socket_device("ABCD".find(switch_at))
	return dev if not dev.is_empty() else {"type": RETRO_DEVICE_NONE, "names": PackedStringArray()}


## What is in the console's port 2, beside this one in port 1: the core hears of it on its own port 1, which is also
## the number of a socket here.
func _port_two_device() -> Dictionary:
	var none := {"type": RETRO_DEVICE_NONE, "names": PackedStringArray()}
	var plugs: Array = _system.controller_ports().plugs
	var plug: Node3D = plugs[1] if plugs.size() > 1 and is_instance_valid(plugs[1]) else null
	if plug == null:
		return none
	var far := SystemPorts.controller_of(plug)
	if far == self:
		return none
	if far is ConsoleTap:
		return (far as ConsoleTap).seat_device()
	return {"type": plug.get("device_type") if "device_type" in plug else RETRO_DEVICE_JOYPAD, "names": RetroSystem.device_names_of(plug)}


## Say this tap's own port again: which pads are in it is part of what it is.
func _reannounce_seat() -> void:
	if _spec.has("port_two_told") and _seat() >= 0:
		_system.reannounce_port(_seat())


func _on_sub_snapped(i: int, plug: Node3D) -> void:
	super._on_sub_snapped(i, plug)
	_reannounce_seat()


func _on_sub_released(i: int) -> void:
	super._on_sub_released(i)
	_reannounce_seat()


## Throw the switch to one of places(), routing the sockets anew on the spot.
func throw_switch(to: String) -> void:
	if to == switch_at or not to in places():
		return
	_teardown()
	switch_at = to
	if _mode_switch != null:
		_mode_switch.set_value_no_signal(_place_value(to))
	print("[%s] switch -> %s" % [_tag(), to])
	if is_instance_valid(_system):
		_build_routes()
	_update_labels()


func _lay_out(seat: int) -> void:
	# The move unplugs and replugs what is in port 2, which can be this tap's own second lead.
	_moving_port_two = true
	super._lay_out(seat)
	_moving_port_two = false


func on_plugged_in(system: RetroSystem, port_index: int) -> void:
	if _moving_port_two:
		return
	if _second_plug != null and system.cabinet_port_of_plug(_second_plug) >= 0:
		_second_system = system
	if system.cabinet_port_of_plug(_cable_plug) >= 0:
		super.on_plugged_in(system, port_index)
	else:
		print("[%s] second lead seated (port %d)" % [_tag(), second_port() + 1])
		_resync()


func _build_routes() -> void:
	super._build_routes()
	_reannounce_seat()
	if is_instance_valid(_system) and _spec.has("group"):
		_system.refresh_multitap_option()


func on_unplugged() -> void:
	if _moving_port_two:
		return
	if _second_plug != null and not _second_plug.is_plugged_in():
		_second_system = null
	var sys := _system
	super.on_unplugged()
	if _system == null and is_instance_valid(sys) and _spec.has("group"):
		sys.refresh_multitap_option()


# ── The body ──────────────────────────────────────────────────────────────────

func _build_body() -> void:
	var model := get_node("Model") as Node3D
	if model.get_child_count() == 0:
		model.add_child((load(model_of(kind)) as PackedScene).instantiate())
		_draw_mouths(model)
	var box := AABB()
	for node: Node in model.find_children("Body*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh != null:
			var part := _on_body(mesh) * mesh.mesh.get_aabb()
			box = part if not box.has_volume() else box.merge(part)
	if box.has_volume():
		var shape := BoxShape3D.new()
		shape.size = box.size
		var solid := get_node("CollisionShape3D") as CollisionShape3D
		solid.shape = shape
		solid.position = box.get_center()
	for exit: String in ["CordExit", "CordExit1"]:
		var cord := model.find_child(exit, true, false) as Node3D
		if cord != null:
			_cable_attach_point.position = _on_body(cord).origin
	if _spec.has("second"):
		_second_exit = Node3D.new()
		_second_exit.name = "CableAttachPoint2"
		add_child(_second_exit)
		var other := model.find_child("CordExit2", true, false) as Node3D
		_second_exit.position = _on_body(other).origin if other != null else _cable_attach_point.position * Vector3(-1, 1, 1)


func _place_value(place: String) -> float:
	return float(places().find(place)) / float(places().size() - 1)


func _build_mode_switch() -> VRSlider:
	if places().is_empty():
		return null
	var pivot := get_node("Model").find_child("SliderPivot", true, false) as Node3D
	var meshes := pivot.find_children("*", "MeshInstance3D", true, false) if pivot != null else []
	if meshes.is_empty():
		push_warning("[ConsoleTap] %s: the model has no SliderPivot" % kind)
		return null
	var knob := meshes[0] as MeshInstance3D
	var step: float = float(_spec["step"]) * 0.001
	var built := float(_spec["built"]) / float(places().size() - 1)
	var s := VRSlider.new()
	s.name = "ModeSwitch"
	s.axis_local = Vector3.RIGHT
	s.travel = step * (places().size() - 1)
	s.steps = places().size()
	s.engage_radius = 0.012
	s.mouse_drag = true
	s.value = built
	s.collision_layer = 1 | (1 << 20)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(s.travel + 0.012, 0.008, 0.011)
	shape.shape = box
	shape.position.y = 0.006
	s.add_child(shape)
	add_child(s)
	s.position = _on_body(pivot).origin + Vector3.RIGHT * s.travel * (0.5 - built)
	s.set_knob_mesh(knob)
	s.set_value_no_signal(_place_value(switch_at))
	s.value_changed.connect(func(v: float) -> void: throw_switch(places()[roundi(v * (places().size() - 1))]))
	return s


# ── The second lead ───────────────────────────────────────────────────────────

## The console the second lead is in, or null, and which of its sockets, or -1.
func second_system() -> RetroSystem:
	return _second_system if is_instance_valid(_second_system) else null


func second_port() -> int:
	return _second_system.cabinet_port_of_plug(_second_plug) if is_instance_valid(_second_system) and _second_plug != null else -1


func second_plug() -> ControllerPlug:
	return _second_plug


func restore_second_lead(system: RetroSystem, port_index: int) -> void:
	if _second_plug == null:
		_second_pending = {"system": system, "port_index": port_index}
	elif not _second_plug.is_plugged_in():
		system.restore_controller_plug(port_index, _second_plug)


func _spawn_cable() -> void:
	super._spawn_cable()
	if _second_exit != null:
		_add_second_cable.call_deferred()


func _add_second_cable() -> void:
	if not is_inside_tree():
		return
	_second_cable = CONTROLLER_CABLE_SCENE.instantiate()
	get_tree().current_scene.add_child(_second_cable)
	_second_cable.add_to_group("spawned")
	_second_plug = _second_cable.get_node("ControllerPlug") as ControllerPlug
	_second_rope = _second_cable.get_node("VerletRope") as VerletRope
	_second_plug.set_controller(self)
	_dress(_second_plug, _second_rope)
	_second_plug.add_collision_exception_with(self)
	_second_plug.global_position = _second_exit.global_position - _second_exit.global_basis.z * 0.12
	_second_rope.start_node = _second_exit
	_second_rope.end_node = _second_plug
	_second_rope.end_anchor_offset = _second_plug.cable_anchor
	CaptiveCord.resize(_second_rope, cable_length)
	_second_rope._init_points()
	if not _second_pending.is_empty():
		var sys: RetroSystem = _second_pending["system"]
		if is_instance_valid(sys):
			sys.restore_controller_plug(int(_second_pending["port_index"]), _second_plug)
		_second_pending = {}


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _second_plug != null and not _second_plug.is_picked_up() and not _second_plug.is_plugged_in():
		PlugTether.reel_in(_second_plug, _second_plug.global_position, _second_exit.global_position,
			_second_rope.segment_count * _second_rope.segment_length)


func _exit_tree() -> void:
	_moving_port_two = true
	super._exit_tree()
	if is_instance_valid(_second_cable):
		if is_instance_valid(_second_plug) and _second_plug.is_plugged_in():
			_second_plug.drop()
		_second_cable.queue_free()


func _draw_mouths(model: Node3D) -> void:
	if not _spec.has("mouth"):
		return
	var size: Array = _spec["mouth"]
	var box := BoxMesh.new()
	box.size = Vector3(size[0], size[1], size[2]) * 0.001
	box.material = _material(Color(0.02, 0.02, 0.022), 0.8)
	for i in socket_count():
		var face := MeshInstance3D.new()
		face.name = "Mouth%d" % (i + 1)
		face.mesh = box
		model.add_child(face)
		face.transform = model.transform.affine_inverse() * _socket_transform(i) * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, box.size.z * 0.5))


## Where a node of the model stands on this body.
func _on_body(node: Node3D) -> Transform3D:
	var out := Transform3D.IDENTITY
	while node != null and node != self:
		out = node.transform * out
		node = node.get_parent() as Node3D
	return out


func _socket_transform(i: int) -> Transform3D:
	var anchor := get_node("Model").find_child("Port%dAnchor" % (i + 1), true, false) as Node3D
	if anchor == null:
		anchor = get_node("Model").find_child("Port%sAnchor" % char(65 + i), true, false) as Node3D
	if anchor == null:
		push_warning("[ConsoleTap] %s: the model has no Port%dAnchor" % [kind, i + 1])
		return Transform3D.IDENTITY
	return Transform3D(Basis(Vector3.UP, deg_to_rad(_spec["turn"][i])), _on_body(anchor).origin)


func _socket_fits(plug: Node3D) -> bool:
	var c := Connectors.of(plug)
	return c.is_empty() or c == connector


func _dress_plug(plug: ControllerPlug) -> void:
	_dress(plug, _cable_rope)


func _dress(plug: ControllerPlug, rope: VerletRope) -> void:
	rope.rope_color = CORD
	if not plug_mesh_path.is_empty():
		plug.set_plug_mesh(plug_mesh_path)
		return
	var shape := C1351Mouse.plug_shape() if _spec["plug"] is String else ConsoleMouse._own_plug(_spec["plug"])
	plug.set_plug_shape(shape["mesh"], shape["exit"])
