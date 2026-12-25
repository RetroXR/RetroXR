## N64Mouse -- the Nintendo 64 Mouse (NUS-017), sold in Japan with Mario Artist: Paint Studio.
##
## Everything that makes a mouse a mouse (the sticky surface, the deltas, the cord, the port handshake,
## the settings panel) is RetroMouse's. What this one does differently:
##
##   * it has TWO buttons, left the N64's A and right its B; no middle;
##   * it plugs into an N64 controller port and nothing else (systemid "n64"), any of the four, and
##     reports on that port.
##
## WHAT THE CORE MAKES OF IT. The port is announced RETRO_DEVICE_MOUSE, and the core answers the game
## as a relative-counter device on the joybus. parallel_n64 does, on every port. mupen64plus-next
## takes the id from the RetroXR fork's release after v10; an older one calls any id it does not know a
## plain pad, so the game sees a controller nobody is holding (RetroSystem warns, _warn_n64_mouse).
## Both cores choose what each port IS as the content loads: plug it in before POWER, as the N64's
## own games expect.
##
## Its shell is built here at the real mouse's sizes (RetroXR-models nintendo/n64/mouse: 58.5 x 33.2 x
## 110 mm, the cord leaving the -Z end). A mod dresses it through ModApi.dress(&"N64Mouse", ...) as
## xenu.n64mouse does: replace MouseVisual/Model, move MouseVisual/CableAttachPoint to its CordExit,
## set `plug_mesh_path`. The keys are found by name (LeftButton, RightButton) under MouseVisual.
class_name N64Mouse
extends RetroMouse

const CASE := Color8(200, 200, 197)
const KEYS := Color8(208, 208, 205)
const CORD := Color8(166, 166, 162)

const MM := 0.001
const HALF := 29.0
## The shell from the side, [z, y] in mm, convex: the cord's end, over the hump, to the palm's end.
const PROFILE := [Vector2(-54.8, 1.0), Vector2(-54.8, 12.0), Vector2(-46.0, 18.5), Vector2(-30.0, 25.5),
	Vector2(-14.0, 30.6), Vector2(2.0, 33.0), Vector2(18.0, 32.3), Vector2(33.0, 28.4),
	Vector2(46.0, 21.5), Vector2(55.0, 12.0), Vector2(55.0, 1.0)]
## The keys lie on the shell from the split to the cord's end.
const KEY_FROM := Vector2(-15.0, 30.3)
const KEY_TO := Vector2(-50.0, 16.6)
const KEY_H := 2.4
## How far a key goes down: the travel the real one's shell leaves it.
const TRAVEL := 0.00025


func _ready() -> void:
	_build_shell()
	super._ready()


## A mod's plug (plug_mesh_path) wins; else the plug every N64 pad here wears, ControllerPlug's own.
func _dress_plug(plug: ControllerPlug) -> void:
	super(plug)
	_cable_rope.rope_color = CORD


func _button_pose(entry: Dictionary, down: float) -> Transform3D:
	var rest: Transform3D = entry["rest"]
	return Transform3D(rest.basis, rest.origin + Vector3.DOWN * (TRAVEL * down))


## Two buttons: nothing to press for a middle one.
func _poll_buttons() -> int:
	return super._poll_buttons() & ~MOUSE_BTN_MIDDLE


func _build_shell() -> void:
	var model := get_node_or_null("MouseVisual/Model") as Node3D
	if model == null or model.has_node("Body"):
		return          # a mod's shell is in place
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := PackedVector2Array()
	for p: Vector2 in PROFILE:
		side.append(Vector2(-p.x, p.y) * MM)
	C1351Mouse._prism(st, side, -HALF * MM, HALF * MM)
	# The profile was drawn out along Z; turned, its -z end is the cord's.
	_part(model, "Body", st.commit(), Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO), CASE)
	var fall := KEY_FROM - KEY_TO
	var lie := Basis(Vector3.RIGHT, -atan2(fall.y, fall.x))
	var at := (KEY_FROM + KEY_TO) * 0.5
	for pair: Array in [["LeftButton", -1.0], ["RightButton", 1.0]]:
		var box := BoxMesh.new()
		box.size = Vector3(HALF - 2.5, KEY_H, fall.length()) * MM
		_part(model, str(pair[0]), box,
			Transform3D(lie, Vector3(float(pair[1]) * (HALF * 0.5 - 0.5), at.y, at.x) * MM), KEYS)


static func _part(parent: Node3D, part: String, mesh: Mesh, at: Transform3D, color: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.name = part
	mi.mesh = mesh
	mi.transform = at
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.55
	mi.material_override = mat
	parent.add_child(mi)
