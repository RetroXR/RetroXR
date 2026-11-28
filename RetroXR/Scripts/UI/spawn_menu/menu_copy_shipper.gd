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
var parts := PARTS
## Resource instance id -> the shipped resource standing for it.
var _done: Dictionary = {}
var wrote_parts := 0


## Write `copy` to `file` (a res:// path), its meshes and textures to PARTS.
## The copy itself is left as it is, apart from what it refers to.
func ship(copy: Node3D, file: String) -> Error:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(parts))
	for node: Node in copy.find_children("*", "GeometryInstance3D", true, false):
		_walk(node)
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


static func _own_file(res: Resource) -> bool:
	return not res.resource_path.is_empty() and not res.resource_path.contains("::")


func _texture(tex: Texture2D, normal: bool) -> Texture2D:
	if _own_file(tex):
		return tex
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
	var path := parts.path_join("t_%s.res" % ctx.finish().hex_encode().left(20))
	if ResourceLoader.exists(path) and FileAccess.file_exists(path):
		return load(path)
	if not img.has_mipmaps():
		img.generate_mipmaps(normal)
	var pct := PortableCompressedTexture2D.new()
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
	var path := parts.path_join("m_%s.res" % key.left(20))
	if FileAccess.file_exists(path):
		return load(path)
	if ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS) != OK:
		push_warning("[MenuCopyShipper] could not write %s" % path)
		return mesh
	mesh.take_over_path(path)
	wrote_parts += 1
	return mesh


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
