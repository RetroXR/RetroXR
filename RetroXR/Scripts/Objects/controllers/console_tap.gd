## ConsoleTap -- the console makers' multitaps: one lead into a controller port, four to six sockets, no switch.
## docs/dev/four-player-adapters.md has the cores' layouts.
##
## A model: under `Model`, added before _ready (api.dress(&"ConsoleTap", ...), returning unless `kind` is its own):
## `Body`, `Port1Anchor` up and `CordExit` are found by name. It sets `plug_mesh_path`. With none, the game's stand-in.
class_name ConsoleTap
extends FourPlayerAdapter

const SPAWN_PREFIX := "console_tap:"
const MODEL := "res://imported-assets/peripherals/console_controllers/%s.glb"
const CORD := Color(0.10, 0.10, 0.105)
const _SATURN := {"systemid": "saturn", "group": "saturn_6player", "plug": [24.0, 8.0, 12.0], "cord": 1.0, "mass": 0.35,
	# Two on the left side, two in front, two on the right.
	"turn": [-90.0, -90.0, 0.0, 0.0, 90.0, 90.0], "routes": [[0, 1, 2, 3, 4, 5], [1, 2, 3, 4, 5, 6]], "port_two": 6, "mouth": [27.0, 10.5, 6.0]}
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
}

## Set before it enters the tree.
@export var kind := "jaguar_teamtap"
var plug_mesh_path := ""

var _spec := {}


static func kinds() -> Array:
	return KINDS.keys()


static func model_of(of_kind: String) -> String:
	return MODEL % of_kind


static func spec_of(of_kind: String) -> Dictionary:
	var row: Dictionary = KINDS[of_kind]
	return row if row.has("systemid") else row.merged(_SATURN)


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
	super._ready()


func label() -> String:
	return str(_spec.get("label", kind))


func save_type() -> String:
	return "console_tap"


func _tag() -> String:
	return "ConsoleTap %s" % kind


func _mode_text() -> String:
	return "no switch"


func socket_count() -> int:
	return (spec_of(kind)["turn"] as Array).size()


func _dead_reason(_i: int) -> String:
	return ": the lead is in no console"


# ── What the core is told ─────────────────────────────────────────────────────

func _port_two_moves_to() -> int:
	return int(_spec.get("port_two", -1))


func _routes() -> Array[int]:
	var out: Array[int] = []
	out.resize(socket_count())
	out.fill(-1)
	var seat := _seat()
	var rows: Array = _spec["routes"]
	if seat < 0 or seat >= rows.size():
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
	return out


## The port the lead is in is the tap, where the core has a name for one. Every other is the pad in its socket, or nothing.
func port_device(_machine: Node, port: int) -> Dictionary:
	var i := _routes().find(port)
	if i == 0 and _spec.has("names"):
		return {"type": RETRO_DEVICE_JOYPAD, "names": PackedStringArray(_spec["names"])}
	var dev := socket_device(i)
	return dev if not dev.is_empty() else {"type": RETRO_DEVICE_NONE, "names": PackedStringArray()}


func _build_routes() -> void:
	super._build_routes()
	if is_instance_valid(_system) and _spec.has("group"):
		_system.refresh_multitap_option()


func on_unplugged() -> void:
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
	var cord := model.find_child("CordExit", true, false) as Node3D
	if cord != null:
		_cable_attach_point.position = _on_body(cord).origin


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
		push_warning("[ConsoleTap] %s: the model has no Port%dAnchor" % [kind, i + 1])
		return Transform3D.IDENTITY
	return Transform3D(Basis(Vector3.UP, deg_to_rad(_spec["turn"][i])), _on_body(anchor).origin)


func _socket_fits(plug: Node3D) -> bool:
	var c := Connectors.of(plug)
	return c.is_empty() or c == connector


func _dress_plug(plug: ControllerPlug) -> void:
	_cable_rope.rope_color = CORD
	if not plug_mesh_path.is_empty():
		plug.set_plug_mesh(plug_mesh_path)
		return
	var shape := C1351Mouse.plug_shape() if _spec["plug"] is String else ConsoleMouse._own_plug(_spec["plug"])
	plug.set_plug_shape(shape["mesh"], shape["exit"])
