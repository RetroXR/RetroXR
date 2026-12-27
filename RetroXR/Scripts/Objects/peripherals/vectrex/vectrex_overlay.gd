## VectrexOverlay -- a screen overlay: the colored plastic sheet a game came with, laid over the tube.
## 160 x 203.6 x 0.65 mm, in the frame of RetroXR-models' gce/vectrex/overlay: its back at z 0, its face
## to +Z, +Y up. A primitive stand-in.
##
## It lies on the console's frame (RetroSystemModelVectrex.OVERLAY_ZONE), held by nothing but its seat.
## Bare, it is clear and takes nothing from the picture behind it. On a console with a game in, it takes
## that game's art if the player has it, as media/overlay/<the game's file name>.png (or .jpg, .webp)
## beside the game's other pictures, and keeps it wherever it is put afterwards. A picture with its own
## transparency is laid over the tube as it is; one without (a plain scan) colors the light through it,
## as a printed sheet does, so its white parts are the clear ones.
class_name VectrexOverlay
extends XRToolsPickable

const GROUP := "vectrex_overlay"
const SAVE_TYPE := "vectrex_overlay"
const SYSTEMID := "vectrex"
const FOLDER := "overlay"
const SIZE := Vector3(0.160, 0.2036, 0.00065)
const SHEET := Color(0.078, 0.086, 0.086, 0.05)

## The game whose art is on it, or "".
var rom_path := ""


func _ready() -> void:
	super._ready()
	press_to_hold = false
	add_to_group("spawned")
	add_to_group(GROUP)
	_build()
	wear(rom_path)


## The art's own surface: a mod's Label, or the stand-in's.
func label() -> MeshInstance3D:
	return find_child("Label", true, false) as MeshInstance3D


## Take the art of the game at `path`; a game without any leaves the sheet as it is.
func wear(path: String) -> void:
	if path.is_empty() or path == "<null>":
		return
	var art := MediaDimensions.load_media_texture(SYSTEMID, path, FOLDER)
	if art == null:
		return
	rom_path = path
	show_art(art)
	print("[VectrexOverlay] %s wears %s" % [name, path.get_file()])


func show_art(art: Texture2D) -> void:
	var at := label()
	if at == null:
		return
	at.visible = art != null
	if art == null:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = art
	mat.roughness = 0.35
	mat.texture_repeat = false
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if not art.has_alpha():
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_MUL
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	at.set_surface_override_material(0, mat)


func _build() -> void:
	var model := get_node_or_null("Model") as Node3D
	if model == null:
		return
	if model.get_child_count() == 0:
		var sheet := BoxMesh.new()
		sheet.size = SIZE
		var clear := StandardMaterial3D.new()
		clear.albedo_color = SHEET
		clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		clear.roughness = 0.25
		sheet.material = clear
		VectrexParts.hang(model, "Sheet", sheet, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, SIZE.z * 0.5)))
		var print_on := QuadMesh.new()
		print_on.size = Vector2(SIZE.x, SIZE.y)
		VectrexParts.hang(model, "Label", print_on, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, SIZE.z + 0.0001)))
	if label() != null:
		label().visible = false
