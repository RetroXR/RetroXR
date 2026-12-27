## CdiMouse -- the CD-i's two mice, the Philips 22ER9011 and the Sony IVA-M10, in primitives
## (CdiBody) at the sizes of RetroXR-models' philips/cd-i/mouse and sony/cd-i/mouse.
##
## A mouse as every one in the room is (RetroMouse): slid over a surface it moves the pointer, and its
## two buttons are the CD-i's 1 and 2. It goes in the CD-i's round INPUT and reports on the socket it
## is in. SAME CDi reads one only with its mouse option on, which the game sets
## (ForcedCoreOptions.cdi_mouse). Unconfirmed against a running game.
##
## A mod's model goes in as `shell_path`, a GLB with CdiParts' node names, before _ready.
class_name CdiMouse
extends C1351Mouse

const MM := 0.001

## The caps for button 1 and for button 2, and how each goes down: [the way it sinks, mm] or, for a
## cap on a hinge at its own origin, [degrees about X].
const SHELLS := {
	"mouse": {"left": ["Button1"], "right": ["Button2"], "down": [-0.6]},
	"sony_mouse": {"left": ["Button1"], "right": ["Button2"], "down": [-1.2]},
	"trackball": {"left": ["Button1L", "Button1R"], "right": ["Button2"], "down": [0.7]},
	"roller": {"left": ["Button1"], "right": ["Button2"], "down": [Vector3(0.0, -0.977, -0.215), 2.0]},
}

@export var kind := "mouse"
@export var shell_path := ""


func _ready() -> void:
	CdiPad.dress_model(get_node_or_null("MouseVisual/Model") as Node3D, kind, shell_path)
	super._ready()


func _dress_plug(plug: ControllerPlug) -> void:
	if not plug_mesh_path.is_empty():
		plug.set_plug_mesh(plug_mesh_path)
		return
	var shape := CdiBody.plug_shape()
	plug.set_plug_shape(shape["mesh"], shape["exit"])


func _report_port() -> int:
	return _port_index


## No emulated computer to tell of it.
func _tell_host(_system: Node) -> void:
	pass


func _caps(side: String) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for part_name: String in (SHELLS[kind] as Dictionary)[side]:
		var cap := _find_button(part_name)
		if cap != null:
			out.append(cap)
		else:
			push_warning("[CDi] %s: no %s" % [kind, part_name])
	return out


func _cache_buttons() -> void:
	for pair: Array in [["left", MOUSE_BTN_LEFT], ["right", MOUSE_BTN_RIGHT]]:
		for cap: MeshInstance3D in _caps(str(pair[0])):
			_anim_btns.append({"node": cap, "rest": cap.transform, "bit": int(pair[1])})


func _bind_poke() -> void:
	_poke = ControlPoke.new(self)
	for e: Dictionary in _anim_btns:
		_poke.targets.append(ControlPoke.button(e["node"], -1, Vector3.DOWN, {"mask": int(e["bit"])}))


func _button_pose(entry: Dictionary, down: float) -> Transform3D:
	var rest: Transform3D = entry["rest"]
	var how: Array = (SHELLS[kind] as Dictionary)["down"]
	if how.size() == 1:
		return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(float(how[0]) * down)) * rest.basis, rest.origin)
	return rest.translated((how[0] as Vector3) * (float(how[1]) * MM * down))
