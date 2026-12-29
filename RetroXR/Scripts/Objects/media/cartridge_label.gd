class_name CartridgeLabel
extends RefCounted
## Set a cartridge's label without modifying the imported/shared material.
## PNG/JPEG/WebP can be decoded at runtime; packaged textures use apply_texture.

## The sticker mesh: "Label" on the Game Boy and N64 carts, "CartridgeLabel" on
## the DS/3DS cards.
const LABEL_NAMES: Array[StringName] = [&"Label", &"CartridgeLabel"]

static func find_label(cartridge: Node) -> MeshInstance3D:
	if cartridge is MeshInstance3D and LABEL_NAMES.has(cartridge.name):
		return cartridge as MeshInstance3D
	for child in cartridge.get_children():
		var found := find_label(child)
		if found != null:
			return found
	return null

static func apply_file(cartridge: Node, image_path: String) -> Error:
	var image := Image.new()
	var error := image.load(image_path)
	if error != OK:
		return error
	if image.is_empty():
		return ERR_INVALID_DATA
	image.generate_mipmaps()
	return apply_texture(cartridge, ImageTexture.create_from_image(image))

## Why apply_texture refused, for a log line: what it found where the sticker should be.
static func describe_failure(cartridge: Node, err: Error) -> String:
	if cartridge == null:
		return "no model"
	if err == ERR_UNAVAILABLE:
		return "no art"
	var label := find_label(cartridge)
	if label == null:
		return "no mesh named %s" % [LABEL_NAMES]
	if label.mesh == null:
		return "%s has no mesh" % label.name
	var surfaces := label.mesh.get_surface_count()
	var active := label.get_active_material(0) if surfaces > 0 else null
	var own := label.mesh.surface_get_material(0) if surfaces > 0 else null
	return "%s: %d surfaces, material %s over the mesh's %s (%s)" % [label.name, surfaces,
		active.get_class() if active != null else "none", own.get_class() if own != null else "none",
		error_string(err)]

static func apply_texture(cartridge: Node, texture: Texture2D) -> Error:
	if texture == null:
		return ERR_INVALID_PARAMETER
	var label := find_label(cartridge)
	if label == null or label.mesh == null or label.mesh.get_surface_count() != 1:
		return ERR_DOES_NOT_EXIST
	var source := label.get_active_material(0) as BaseMaterial3D
	if source == null:
		# On a headset PropLighting may already have put the sticker on its prop shader (a ShaderMaterial
		# override, a frame after the cartridge entered the room), and a room cartridge's art lands later than
		# that: it is decoded on a worker (MediaLabelLoader). The sticker's own material is still the mesh's.
		# Refusing here left every UV-labelled cartridge in a headset with its title for a label (0.17.0).
		source = label.mesh.surface_get_material(0) as BaseMaterial3D
	if source == null:
		return ERR_INVALID_DATA
	var material := source.duplicate() as BaseMaterial3D
	material.resource_local_to_scene = true
	material.albedo_color = Color.WHITE
	material.albedo_texture = texture
	material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	material.texture_repeat = false
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.set_surface_override_material(0, material)
	PropLighting.material_changed(label)
	return OK
