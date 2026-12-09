## DVDDisc — a physical DVD that snaps into a DVDPlayer's slot and carries the
## path to a DVD image (a VIDEO_TS/ folder or an .iso/.img file). Mirrors VCRTape,
## but round. Group "dvd_disc" is what lets the player's slot accept it.
##
## Its face is the flat title text, unless a picture lies beside the media as `Name disc.png`
## (a disc made from a media server's film or series: RemoteArt writes the server's disc label, or its
## logo and backdrop, or its cover). That goes to the disc shader's label_tex as AudioDisc's does,
## cut to its middle square, printed from the mirror band out so the hub stays clear.
class_name DVDDisc
extends XRToolsPickable

## Printing starts at the mirror band's outer edge (the disc's r_data_start), metres.
const PRINT_FROM := 0.023

## Path to the DVD image: a VIDEO_TS folder, or an .iso/.img file.
@export var dvd_path: String = "":
	set(value):
		dvd_path = value
		if is_node_ready():
			_request_label_art()

## Human-readable label printed on the disc face.
@export var dvd_label: String = "":
	set(value):
		dvd_label = value
		_update_label()

@onready var _label: Label3D = $DiscLabel

## Finds and decodes the picture beside the media; derived from dvd_path, never saved.
var _labels: MediaLabelLoader = null
## This disc's own copy of the disc material: the scene's is shared by every DVD.
var _mat: ShaderMaterial = null


func _ready() -> void:
	super._ready()
	add_to_group("dvd_disc")
	var body := get_node_or_null("DiscMesh") as MeshInstance3D
	var shared := body.get_surface_override_material(0) as ShaderMaterial if body != null else null
	if shared != null:
		_mat = shared.duplicate() as ShaderMaterial
		body.set_surface_override_material(0, _mat)
	_labels = MediaLabelLoader.new()
	_labels.name = "LabelLoader"
	_labels.square = true
	_labels.art_ready.connect(_on_label_art)
	add_child(_labels)
	_update_label()
	_request_label_art()


func get_dvd_path() -> String:
	return dvd_path


func _update_label() -> void:
	if _label:
		_label.text = dvd_label
	_apply_label_text_visibility()


func _request_label_art() -> void:
	if _labels == null:
		return
	var pic := MediaLabelArt.sidecar(dvd_path, RemoteArt.DISC_SUFFIX)
	_labels.request({&"a": pic})


func _on_label_art(_slot: StringName, tex: Texture2D) -> void:
	if _mat != null:
		_mat.set_shader_parameter("label_tex", tex)
		_mat.set_shader_parameter("label_r_in", PRINT_FROM if tex != null else 0.0)
	_apply_label_text_visibility()


## The print carries the picture, so the floating title steps aside for it.
func _apply_label_text_visibility() -> void:
	if _label:
		var printed := _mat != null and _mat.get_shader_parameter("label_tex") != null
		_label.visible = not printed
