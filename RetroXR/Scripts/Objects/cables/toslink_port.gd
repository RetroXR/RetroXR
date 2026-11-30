## One optical (TOSLINK, JIS F05) socket: a console's DIGITAL OUT (OPTICAL), the
## amplifier's OPTICAL IN.
##
## An RcaPort with a square mouth, as TrsPort is one with a round one: both channels
## down one plug, so `channel` is pinned to AUDIO_STEREO and AvSource routes it as it
## routes a 3.5 mm lead. `direction` says which end it is (OUT on a console, IN on a
## sink), set in the scene that places it.
##
## The mouth (ToslinkJack) is a primitive: a bezel with the dark F05 opening, its two
## chamfered corners toward -Y, where the plug's are. A model that moulds its own jack
## turns it off with show_jack, as on any RcaPort.
class_name ToslinkPort
extends RcaPort

const CONNECTOR := "toslink_plug"

## The bezel (w, h) and how far it stands proud of the panel, which is how far the zone
## does: the plug's body face stops on it.
const BEZEL := Vector3(0.012, 0.010, 0.001)
## The F05 mouth: 6.2 square, its two lower corners chamfered 1.5.
const MOUTH := 0.0062
const CHAMFER := 0.0015

static var _bezel_mesh: Mesh = null
static var _mouth_mesh: Mesh = null


func _init() -> void:
	connector = CONNECTOR


## What an export's scene conversion can undo of _init (Port._own_connector).
func _own_connector() -> String:
	return CONNECTOR


func _ready() -> void:
	_dress_jack()
	super._ready()
	channel = RcaPort.Channel.AUDIO_STEREO


func port_label() -> String:
	return "OPTICAL"


func _jack_node() -> Node3D:
	return get_node_or_null("ToslinkJack") as Node3D


## Fill the scene's ToslinkJack with the shared bezel and mouth meshes.
func _dress_jack() -> void:
	var jack := _jack_node()
	if jack == null or jack.get_child_count() > 0:
		return
	if _bezel_mesh == null:
		_bezel_mesh = _make_bezel()
		_mouth_mesh = _make_mouth()
	for pair: Array in [["Bezel", _bezel_mesh], ["Mouth", _mouth_mesh]]:
		var mi := MeshInstance3D.new()
		mi.name = pair[0]
		mi.mesh = pair[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		jack.add_child(mi)


static func _make_bezel() -> Mesh:
	var box := BoxMesh.new()
	box.size = BEZEL
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.07, 0.07, 0.075)
	mat.roughness = 0.6
	box.material = mat
	# Centered on its own origin: the ToslinkJack node sets it back by half its depth.
	return box


## The opening, a flat dark hexagon just in front of the bezel's face.
static func _make_mouth() -> Mesh:
	var h := MOUTH * 0.5
	var c := CHAMFER
	var z := BEZEL.z * 0.5 + 0.0002
	var ring := PackedVector3Array([
		Vector3(-h, h, z), Vector3(h, h, z), Vector3(h, -h + c, z),
		Vector3(h - c, -h, z), Vector3(-h + c, -h, z), Vector3(-h, -h + c, z)])
	var verts := PackedVector3Array()
	for i in range(1, ring.size() - 1):
		# Wound clockwise seen from +Z: Godot's front face.
		verts.append_array([ring[0], ring[i], ring[i + 1]])
	var normals := PackedVector3Array()
	for _v in verts:
		normals.append(Vector3.BACK)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.015, 0.015, 0.018)
	mat.roughness = 0.9
	mesh.surface_set_material(0, mat)
	return mesh
