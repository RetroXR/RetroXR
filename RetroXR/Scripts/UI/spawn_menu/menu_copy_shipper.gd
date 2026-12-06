## MenuCopyShipper — writes a menu copy (MenuThumbBaker.make_twin) as the game
## ships it, in res://Textures/menu_copies/.
##
## A copy saved as it stands embeds every mesh and texture it draws that is not a
## file of its own: a model's meshes (built in to its .glb), a painted label. 394
## of them were 557 MB on a desk, the same console mesh written into each of its
## colors. Shipped, each such mesh and texture is written ONCE, under parts/, and
## every copy that draws it refers to that file; a texture with a file of its own
## (an imported image: ETC2 on a Quest) is referred to where it is. A texture
## that has none (painted at run time, a viewport's) is kept as a lossy WebP
## (lossless for a normal map), which a Quest reads without a GPU format of its own.
##
## Only for the ship step (menu_look_probe --ship --copies, a desk, no mods): it
## changes the paths of the resources it writes out, in this process.
class_name MenuCopyShipper
extends RefCounted

const PARTS := "res://Textures/menu_copies/parts"

## Where the parts go (a suite gives a scratch folder).
var parts := PARTS:
	set(value):
		# Another owner's folder (a bake of several mods' things in one process): what was
		# swapped for the last owner's parts is looked at again for this one.
		if value != parts:
			_done.clear()
		parts = value
## Folders of parts already shipped (the game's, for a mod's bake): a part found
## there by its name, which is its content, is referred to and not written again.
var known_parts := PackedStringArray()
## A part file this small holds nothing: a resource with no data in it (the 362
## bytes a texture was saved as before keep_compressed_buffer). It is not a
## part, and is written again by whichever copy next draws with it.
const EMPTY_PART_BYTES := 400
## Write the parts a copy draws with and NOT the copy: for putting right parts
## that were shipped empty without touching a copy or the manifest
## (menu_look_probe --repair-parts).
var repair_only := false
## Resource instance id -> the shipped resource standing for it.
var _done: Dictionary = {}
var wrote_parts := 0


## Write `copy` to `file` (a res:// path), its meshes and textures to PARTS.
## The copy itself is left as it is, apart from what it refers to.
func ship(copy: Node3D, file: String) -> Error:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(parts))
	for node: Node in copy.find_children("*", "GeometryInstance3D", true, false):
		_walk(node)
	if repair_only:
		return OK
	var packed := PackedScene.new()
	var err := packed.pack(copy)
	if err != OK:
		return err
	return ResourceSaver.save(packed, file, ResourceSaver.FLAG_COMPRESS)


## Every mesh, material and texture `obj` keeps: meshes and textures with no
## file of their own swapped for shipped ones, materials looked through.
func _walk(obj: Object) -> void:
	for prop: Dictionary in obj.get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_STORAGE == 0:
			continue
		var value: Variant = obj.get(prop["name"])
		if not (value is Resource):
			continue
		var shipped := _resource(value as Resource, str(prop["name"]))
		if shipped != value:
			obj.set(prop["name"], shipped)


func _resource(res: Resource, prop: String) -> Resource:
	if _done.has(res.get_instance_id()):
		return _done[res.get_instance_id()]
	var out: Resource = res
	if res is Texture2D:
		out = _texture(res as Texture2D, prop.contains("normal"))
	elif res is Mesh:
		out = _mesh(res as Mesh)
	elif res is Material or res is MultiMesh:
		_done[res.get_instance_id()] = res
		_walk(res)
	_done[res.get_instance_id()] = out
	return out


## Has it a file of its own, to be referred to where it is? Not a part this process wrote
## beside ANOTHER owner: a mesh two mods' things share takes the path of the first part
## written of it (take_over_path), and the second mod's copy would refer into the first
## mod's pack, which need not be there with it. Such a one is written again, here.
func _own_file(res: Resource) -> bool:
	var path := res.resource_path
	if path.is_empty() or path.contains("::"):
		return false
	if not path.contains("/menu_copies/parts/"):
		return true
	var dir := path.get_base_dir()
	return dir == parts or known_parts.has(dir)


## A texture part this process wrote beside another owner, brought here under the same name
## (its name is its content): the file's bytes copied, never encoded a second time, or the
## lossy picture read back would hash to another name than this owner's own run gives it.
func _carried(tex: Texture2D) -> Texture2D:
	var path := tex.resource_path
	if path.contains("::") or not path.contains("/menu_copies/parts/") or not path.get_file().begins_with("t_"):
		return null
	var part := path.get_file()
	var there := _shipped_part(part)
	if there.is_empty():
		there = parts.path_join(part)
		var err := DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(there))
		if err != OK:
			push_warning("[MenuCopyShipper] could not bring %s to %s (%s)" % [path, there, error_string(err)])
			return null
		wrote_parts += 1
	return load(there) as Texture2D


func _texture(tex: Texture2D, normal: bool) -> Texture2D:
	if _own_file(tex):
		return tex
	var carried := _carried(tex)
	if carried != null:
		return carried
	var img := tex.get_image()
	if img == null or img.is_empty():
		return tex
	img = img.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(("%d:%d:%d:%s" % [img.get_width(), img.get_height(), img.get_format(), normal]).to_utf8_buffer())
	ctx.update(img.get_data())
	var part := "t_%s.res" % ctx.finish().hex_encode().left(20)
	var there := _shipped_part(part)
	if not there.is_empty():
		return load(there)
	var path := parts.path_join(part)
	# Putting right what was shipped empty writes nothing new: a part no copy
	# refers to yet (a model changed since) is the full ship step's to write.
	if repair_only and not FileAccess.file_exists(path):
		return tex
	if not img.has_mipmaps():
		img.generate_mipmaps(normal)
	var pct := PortableCompressedTexture2D.new()
	# Or it is saved EMPTY: outside the editor the class throws its compressed
	# data away once the GPU has it, and ResourceSaver then writes a texture of
	# no size (362 bytes). Every painted texture shipped that way drew as the
	# missing-texture magenta: the decks' displays, the sets' screens, the
	# placeholder consoles' labels (24 parts, 45 copies, found 2026-12-01).
	pct.keep_compressed_buffer = true
	pct.create_from_image(img, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS if normal
		else PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY, normal, 0.85)
	if ResourceSaver.save(pct, path) != OK:
		push_warning("[MenuCopyShipper] could not write %s" % path)
		return tex
	# Its path set by hand: FLAG_CHANGE_PATH left it empty (4.7.2), and each copy
	# then embedded it again.
	pct.take_over_path(path)
	wrote_parts += 1
	return pct


func _mesh(mesh: Mesh) -> Mesh:
	if _own_file(mesh):
		return mesh
	# Its materials first, so the mesh's file refers to the shipped textures.
	for i in mesh.get_surface_count():
		var mat := mesh.surface_get_material(i)
		if mat != null:
			_resource(mat, "material")
	# A box or a quad is a few numbers: kept in the copy.
	if mesh is PrimitiveMesh:
		return mesh
	# Named by what it is (its surfaces and its materials' settings), so the same
	# mesh in two copies is one file, and a changed model is a new file, never an
	# old one kept.
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	for i in mesh.get_surface_count():
		ctx.update(var_to_bytes(mesh.surface_get_arrays(i)))
		ctx.update(_stable(mesh.surface_get_material(i)).to_utf8_buffer())
	var key := ctx.finish().hex_encode()
	var part := "m_%s.res" % key.left(20)
	var there := _shipped_part(part)
	if not there.is_empty():
		return load(there)
	var path := parts.path_join(part)
	if repair_only and not FileAccess.file_exists(path):
		return mesh
	if ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS) != OK:
		push_warning("[MenuCopyShipper] could not write %s" % path)
		return mesh
	mesh.take_over_path(path)
	wrote_parts += 1
	return mesh


func _shipped_part(part: String) -> String:
	for dir: String in known_parts + PackedStringArray([parts]):
		var path := dir.path_join(part)
		if FileAccess.file_exists(path) and not is_empty_part(path):
			return path
	return ""


static func is_empty_part(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	return file != null and file.get_length() <= EMPTY_PART_BYTES


## What a SHIPPED copy draws, as one short word: the same for two builds that draw
## the same, wherever their parts were written. Two looks of a thing are told
## apart by it (does this mod change that thing?).
func signature(copy: Node3D) -> String:
	var rows := PackedStringArray()
	for node: Node in copy.find_children("*", "GeometryInstance3D", true, false):
		var geo := node as GeometryInstance3D
		var t := geo.transform
		var words := PackedStringArray([geo.get_class()])
		for v: Vector3 in [t.basis.x, t.basis.y, t.basis.z, t.origin]:
			words.append("%.4f,%.4f,%.4f" % [v.x + 0.0, v.y + 0.0, v.z + 0.0])
		for prop: Dictionary in geo.get_property_list():
			var name := str(prop["name"])
			if int(prop["usage"]) & PROPERTY_USAGE_STORAGE == 0 or name in _NOT_LOOK or name.begins_with("metadata/"):
				continue
			var value: Variant = geo.get(name)
			words.append("%s=%s" % [name, _look(value as Resource, 0) if value is Resource else str(value)])
		rows.append(";".join(words).replace("-0.0000", "0.0000"))
	rows.sort()
	last_look = "\n".join(rows)
	return last_look.md5_text().left(16)


## What the last signature was made of, for a bake asked why two differ (--looks).
var last_look := ""


const _NOT_LOOK := ["transform", "rotation", "position", "scale", "quaternion", "basis", "rotation_edit_mode",
	"rotation_order", "script", "name", "owner", "process_mode", "physics_interpolation_mode", "top_level"]


## A resource in words, all the way down: a part by its file name alone (its
## content), a file of its own by its path, anything else by its settings.
func _look(res: Resource, depth: int) -> String:
	if res == null or depth > 6:
		return "-"
	if _own_file(res):
		var file := res.resource_path.get_file()
		return file if file.begins_with("m_") or file.begins_with("t_") else res.resource_path
	# A font by its name: its settings hold the glyphs drawn so far, in that order.
	if res is Font:
		return "font:%s:%s:%d" % [(res as Font).get_font_name(), (res as Font).get_font_style_name(), (res as Font).get_font_weight()]
	var words := PackedStringArray([res.get_class()])
	for prop: Dictionary in res.get_property_list():
		var name := str(prop["name"])
		if int(prop["usage"]) & PROPERTY_USAGE_STORAGE == 0 or name.begins_with("resource_") or name == "script":
			continue
		# Each television's own on purpose (its instance id): never two the same.
		if name == "shader_parameter/crt_glass_wear_flip":
			continue
		var value: Variant = res.get(name)
		words.append("%s=%s" % [name, _look(value as Resource, depth + 1) if value is Resource else str(value)])
	return "{" + ";".join(words) + "}"


## What a material is, in words that are the same from one run to the next (its
## settings, and the files it refers to by path): never its instance id.
func _stable(res: Resource) -> String:
	if res == null:
		return "-"
	if _own_file(res):
		return res.resource_path
	var words := PackedStringArray([res.get_class()])
	for prop: Dictionary in res.get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_STORAGE == 0:
			continue
		var value: Variant = res.get(prop["name"])
		if value is Resource:
			var r := value as Resource
			value = r.resource_path if _own_file(r) else ("%s:%s" % [r.get_class(), r.resource_path])
		words.append("%s=%s" % [prop["name"], value])
	return ";".join(words)
