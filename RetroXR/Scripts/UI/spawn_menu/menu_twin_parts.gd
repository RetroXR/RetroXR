## MenuTwinParts — makes a copy this machine saves of a thing (a "twin",
## MenuThumbBaker._save_twin) small before it is written.
##
## A twin saved as it stands embeds every mesh it draws that has no file of its
## own and every picture painted for it, raw. Measured on 300 of them (293 MB,
## 2026-12-01): 192 MB of geometry of which 96 MB was the same cartridge, case
## and disc bodies written again for each game, and 148 MB of labels and covers
## as uncompressed RGBA with mipmaps (3 MB a cover). So:
##
## - **A mesh is written ONCE**, under `parts/`, named by what it is (its
##   surfaces and its materials' settings: MenuCopyShipper's rule), and every
##   twin that draws it refers to that file. A hundred Game Boy games are one
##   body on disk, and one in memory once the first of them is on a tile.
## - **A painted picture is kept compressed** in its twin (lossy WebP, lossless
##   for a normal map), not as raw pixels. It stays IN the twin, not under
##   parts/: it is one game's, and goes when that twin does.
##
## Nothing the room draws with is changed: the twin being saved is a throwaway
## of its own nodes, a material is duplicated before its picture is swapped, and
## a mesh is saved to its part without its path being taken (the ship step's
## MenuCopyShipper takes paths over, offline; here the mesh is the live model's).
##
## Runs on a worker (the twin's save does), ONE TWIN AT A TIME (`_one`). Several
## at once, each reading meshes back, saving them and loading parts, ended the
## process with a segmentation fault within five cartridges (a desk, 2026-12-01,
## twice); one at a time, twelve runs of two systems built and read back clean.
## Which call it was is not known: the cost of the guess is nothing, the saves
## are background work.
class_name MenuTwinParts
extends RefCounted

## Where shared meshes go (a suite gives a scratch folder).
static var dir := "user://menu_thumbs/twins/parts"

static var _lock := Mutex.new()
## "the mesh's own path | its materials, in words" -> its part file. Spares the
## read-back of a mesh's surfaces for every twin after the first that draws it.
static var _known: Dictionary = {}
static var _words: MenuCopyShipper = null

const PICTURES := ["albedo_texture", "normal_texture", "orm_texture", "roughness_texture", "metallic_texture",
	"emission_texture", "ao_texture", "detail_albedo", "detail_normal", "detail_mask", "heightmap_texture",
	"rim_texture", "clearcoat_texture", "backlight_texture", "refraction_texture", "subsurf_scatter_texture"]


## Make `twin` light, in place. {meshes, pictures}: how many meshes now refer
## to a part and how many pictures were packed.
static func lighten(twin: Node3D) -> Dictionary:
	_one.lock()
	var out := _lighten(twin)
	_one.unlock()
	return out


static var _one := Mutex.new()


## Delete every shared mesh and forget where each was: how many files went. With
## the copies that refer to them (MenuThumbBaker.clear_twins), on a worker; under
## `_one`, so no twin being lightened is left referring to a part deleted under it.
static func clear() -> int:
	_one.lock()
	_lock.lock()
	_known.clear()
	var gone := 0
	var path := ProjectSettings.globalize_path(dir)
	if DirAccess.dir_exists_absolute(path):
		for f: String in DirAccess.get_files_at(path):
			if DirAccess.remove_absolute(path.path_join(f)) == OK:
				gone += 1
	_lock.unlock()
	_one.unlock()
	return gone


static func _lighten(twin: Node3D) -> Dictionary:
	var out := {"meshes": 0, "pictures": 0}
	var packed := {}
	var nodes: Array[Node] = [twin]
	nodes.append_array(twin.find_children("*", "MeshInstance3D", true, false))
	for node: Node in nodes:
		var drawn := node as MeshInstance3D
		if drawn == null:
			continue
		drawn.material_override = _light_material(drawn.material_override, packed, out)
		if drawn.mesh == null:
			continue
		for i in drawn.get_surface_override_material_count():
			var over := drawn.get_surface_override_material(i)
			var light := _light_material(over, packed, out)
			if light != over:
				drawn.set_surface_override_material(i, light)
		var mesh := drawn.mesh
		if mesh is PrimitiveMesh or _own_file(mesh) or _holds_loose_picture(mesh):
			continue
		var part := _part_of(mesh)
		if part.is_empty():
			continue
		var shared := load(part) as Mesh
		if shared != null and shared.get_surface_count() == mesh.get_surface_count():
			drawn.mesh = shared
			out["meshes"] = int(out["meshes"]) + 1
	return out


static func _own_file(res: Resource) -> bool:
	return not res.resource_path.is_empty() and not res.resource_path.contains("::")


## A picture with no file of its own that is still raw pixels.
static func _is_loose(tex: Variant) -> bool:
	return tex is ImageTexture and not _own_file(tex as Resource)


## Does a surface of `mesh` draw with a loose picture of the MESH's own? Then
## the mesh is one game's (its label is in it) and stays in its twin.
static func _holds_loose_picture(mesh: Mesh) -> bool:
	for i in mesh.get_surface_count():
		if not _loose_pictures(mesh.surface_get_material(i)).is_empty():
			return true
	return false


## property (or "shader:<uniform>") -> the loose picture `material` holds there.
static func _loose_pictures(material: Material) -> Dictionary:
	var found := {}
	var plain := material as BaseMaterial3D
	if plain != null:
		for prop: String in PICTURES:
			var tex: Variant = plain.get(prop)
			if _is_loose(tex):
				found[prop] = tex
	var shaded := material as ShaderMaterial
	if shaded != null and shaded.shader != null:
		for uniform: Dictionary in shaded.shader.get_shader_uniform_list():
			var tex: Variant = shaded.get_shader_parameter(str(uniform["name"]))
			if _is_loose(tex):
				found["shader:" + str(uniform["name"])] = tex
	return found


## `material` with its loose pictures packed: itself where it has none, a copy
## of it otherwise (it is the live thing's too, and that is not touched).
static func _light_material(material: Material, packed: Dictionary, out: Dictionary) -> Material:
	if material == null:
		return null
	var loose := _loose_pictures(material)
	if loose.is_empty():
		return material
	var copy := material.duplicate() as Material
	for prop: String in loose:
		var tex := loose[prop] as ImageTexture
		var id := tex.get_instance_id()
		if not packed.has(id):
			packed[id] = _pack(tex, prop.contains("normal"))
			if packed[id] != tex:
				out["pictures"] = int(out["pictures"]) + 1
		if prop.begins_with("shader:"):
			(copy as ShaderMaterial).set_shader_parameter(prop.trim_prefix("shader:"), packed[id])
		else:
			copy.set(prop, packed[id])
	return copy


static func _pack(tex: ImageTexture, normal: bool) -> Texture2D:
	var img := tex.get_image()
	if img == null or img.is_empty() or img.is_compressed():
		return tex
	img = img.duplicate() as Image
	if not img.has_mipmaps():
		img.generate_mipmaps(normal)
	var pct := PortableCompressedTexture2D.new()
	# Or it is saved empty (MenuCopyShipper._texture has the story).
	pct.keep_compressed_buffer = true
	pct.create_from_image(img, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS if normal
		else PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY, normal, 0.85)
	return pct


## The part file `mesh` is in, written now if it is not there; "" when it could
## not be.
static func _part_of(mesh: Mesh) -> String:
	_lock.lock()
	if _words == null:
		_words = MenuCopyShipper.new()
	var said := PackedStringArray()
	for i in mesh.get_surface_count():
		said.append(_words._stable(mesh.surface_get_material(i)))
	var sig := "\n".join(said)
	# A model's mesh has a path of its own inside its file, the same all session.
	var known_as := "%s|%s" % [mesh.resource_path, sig.md5_text()] if not mesh.resource_path.is_empty() else ""
	var part := str(_known.get(known_as, ""))
	_lock.unlock()
	if not part.is_empty() and FileAccess.file_exists(part):
		return part
	# Named by what it is: read back once for this mesh, here on the worker.
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	for i in mesh.get_surface_count():
		ctx.update(var_to_bytes(mesh.surface_get_arrays(i)))
		ctx.update(said[i].to_utf8_buffer())
	part = dir.path_join("m_%s.res" % ctx.finish().hex_encode().left(20))
	_lock.lock()
	var ok := FileAccess.file_exists(part)
	if not ok:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
		# Whole or not at all: another twin may be read while this is written.
		var tmp := part.trim_suffix(".res") + ".tmp.res"
		var err := ResourceSaver.save(mesh, tmp, ResourceSaver.FLAG_COMPRESS)
		if err == OK:
			err = DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(part))
		ok = err == OK
		if ok:
			print("[Thumbs] a mesh every copy of its thing shares: %s, %d KB" % [part.get_file(),
				FileAccess.open(part, FileAccess.READ).get_length() / 1024])
		else:
			print("[Thumbs] could not write the shared mesh %s (%s): it stays in its copy" % [part.get_file(), error_string(err)])
	if ok and not known_as.is_empty():
		_known[known_as] = part
	_lock.unlock()
	return part if ok else ""
