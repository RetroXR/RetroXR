## MenuCopySources — the files a thing draws from, and a digest of them, so a
## shipped copy can be told STALE.
##
## A copy (MenuThumbBaker, MenuCopyShipper) is frozen as the thing stood when it
## was shipped: it refers to a plug's mesh by path and holds the stub of cord on
## it at the place that mesh had it. The plug was redesigned, the path stayed,
## and every copy wearing it drew the new plug with the old stub until the ship
## step was run again by hand (2026-12-01). Nothing said so. The manifest now
## keeps, for each thing, the files it was built from (`f`) and a digest of what
## was in them (`d`); `menu_copy_fresh_tests` reads them again from the checkout
## and names the things whose files have changed since.
##
## What it sees: the scenes a thing is instanced from, and the meshes,
## materials, textures and shaders it draws with, where each has a file of its
## own. What it cannot see: a change in a SCRIPT that shapes a thing (a row of
## PowerBrickCatalog, the pose a lead's picture is given), a shader include, an
## import setting. A script digest would call every copy stale on every commit.
class_name MenuCopySources
extends RefCounted

## Read as text, with line ends taken out: a checkout's are CRLF on one machine
## and LF on the next, and the digest must be the same on both.
const TEXT := ["tscn", "tres", "gdshader", "gdshaderinc", "svg", "json"]


## The res:// files `thing`, built and standing, is made of: sorted, at most
## `most` of them (all for a negative one). No script is one of them.
##
## `drawn_only` leaves out what a copy leaves out: a mesh that is hidden, or
## under something hidden, or under a top_level part or a rope (a console's
## built-in video lead, coiled out of sight: counted, one redesigned RCA plug
## called forty consoles stale that draw no plug at all).
static func of(thing: Node3D, most := -1, drawn_only := false) -> PackedStringArray:
	var files := {}
	var note := func(res: Resource) -> void:
		if res == null:
			return
		var path := res.resource_path.get_slice("::", 0)
		if path.begins_with("res://") and not path.ends_with(".gd") and (most < 0 or files.size() < most):
			files[path] = true
	var nodes: Array[Node] = [thing]
	nodes.append_array(thing.find_children("*", "", true, false))
	for node: Node in nodes:
		if not node.scene_file_path.is_empty() and (most < 0 or files.size() < most):
			files[node.scene_file_path] = true
		var drawn := node as MeshInstance3D
		if drawn == null or drawn.mesh == null:
			continue
		if drawn_only and not _is_drawn(thing, drawn):
			continue
		note.call(drawn.mesh)
		var materials: Array = [drawn.material_override]
		for i in drawn.mesh.get_surface_count():
			materials.append(drawn.get_surface_override_material(i))
			materials.append(drawn.mesh.surface_get_material(i))
		for material: Variant in materials:
			note.call(material as Resource)
			var plain := material as BaseMaterial3D
			if plain != null:
				for texture: Texture2D in [plain.albedo_texture, plain.normal_texture, plain.orm_texture,
						plain.roughness_texture, plain.metallic_texture, plain.emission_texture]:
					note.call(texture)
			var shaded := material as ShaderMaterial
			if shaded != null:
				note.call(shaded.shader)
	var out := PackedStringArray(files.keys())
	if most < 0:
		out.sort()
	return out


static func _is_drawn(thing: Node3D, node: Node3D) -> bool:
	var at: Node = node
	while at != null and at != thing:
		var part := at as Node3D
		if part != null and (not part.visible or part.top_level or part.is_class("VerletRope")):
			return false
		at = at.get_parent()
	return true


## What is in one file, in a word; "" for a file that is not there.
static func file_digest(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	if path.get_extension().to_lower() in TEXT:
		return FileAccess.get_file_as_string(path).replace("\r", "").md5_text()
	return FileAccess.get_md5(path)


## What is in all of `paths`, in a word. `known` (path -> its digest) spares a
## file shared by many things being read once for each.
static func digest(paths: PackedStringArray, known: Dictionary = {}) -> String:
	var said := PackedStringArray()
	for path: String in paths:
		if not known.has(path):
			known[path] = file_digest(path)
		said.append("%s=%s" % [path, known[path]])
	return "\n".join(said).md5_text().left(16)
