## ArcadeJoin — a shut cabinet drawn in a handful of pieces (docs/dev/arcade.md "A shut cabinet is drawn joined").
##
## A cabinet is some hundred small parts, each a draw, and on a headset the draws are what a room of cabinets costs. While
## it is shut and still (ArcadeInsides asks for this then, and takes it back the moment that ends) its opaque parts are drawn
## as one mesh a kind instead, in the very places they stand:
##   PLAIN    no texture and no glow: all of them in ONE draw whatever their colors. The color is in the vertices, the metal and
##            the roughness in a small map every cabinet shares (PropLighting.META_FINISH: it reads it, as Godot's own material does).
##   the rest one draw for each material that several surfaces wear (the coin entries' print and lamps).
## What is see-through, drawn by a shader, text, or on its own in its kind stays as it is.
##
## The caps, sticks, wheels and all else that moves in play are a piece apart (`stir`): it steps aside for the real parts while
## one of them moves and comes back a second after they rest where they were.
##
## As in ArcadeInsides the rendering server is told, never the nodes: every part keeps its place, its name and its `visible`.
## The headset's renderer only; on a desktop ShadowMerge does what pays there.
class_name ArcadeJoin
extends RefCounted

## On a node: it, and all under it, is drawn by itself (a lamp that swaps its material).
const META_OUT := &"arcade_drawn_alone"
## On a piece this made.
const META_PIECE := &"arcade_joined"

## Still this long before what moves is joined again.
const REST_MSEC := 1000
## What is joined is held against how it was found, all of it in this many looks (ArcadeInsides.LOOK_SEC).
const ROUNDS := 8
const MOVED := 0.00002
const FINISHES := 256

## Kill switch (a probe's control leg); a suite's `forced` joins whatever the renderer.
static var enabled := true
static var forced := false

## What the pieces are made of, shared by cabinets alike: signature -> WeakRef(ArrayMesh).
static var _meshes := {}
## Cull mode -> WeakRef(StandardMaterial3D).
static var _plain := {}
static var _finish_at := {}      # Vector2(metal, roughness) -> its place in the map
static var _finish_image: Image
static var _finish_ref: WeakRef
## "mesh id:surface" -> [WeakRef mesh, PackedVector2Array, PackedFloat32Array]: what MeshArraysCache does not keep.
static var _uvs := {}

var _cabinet: Node3D
var _parts: Array[Dictionary] = []   # {ref, id, rel, mover, mesh, mats}
var _pieces: Array[MeshInstance3D] = []
var _moving_pieces: Array[MeshInstance3D] = []
var _own := {}                       # instance ids found moving by themselves: never joined again
var _sig := ""
var _job := 0
var _busy := false
var _stirred := -1                   # when what moves last did, or -1 while it is joined
var _round := 0
var _stale := false


func _init(cabinet: Node3D) -> void:
	_cabinet = cabinet


static func wanted() -> bool:
	return enabled and (forced or RenderingServer.get_current_rendering_method() == "mobile")


## The parts drawn through the pieces now, whether or not some of them have stepped forward to move.
func joined() -> Array[int]:
	var out: Array[int] = []
	for p in _parts:
		out.append(int(p["id"]))
	return out


func pieces() -> Array[MeshInstance3D]:
	return _pieces + _moving_pieces


func is_stirred() -> bool:
	return _stirred >= 0


## Every part is itself again, at once.
func part() -> void:
	_job += 1
	_busy = false
	for p in _parts:
		var mi := (p["ref"] as WeakRef).get_ref() as MeshInstance3D
		if mi == null:
			continue
		if mi.visibility_changed.is_connected(_on_part_changed):
			mi.visibility_changed.disconnect(_on_part_changed)
		ArcadeInsides._show(int(p["id"]))
	for piece in pieces():
		if is_instance_valid(piece):
			piece.queue_free()
			piece.visible = false
	_parts.clear()
	_pieces.clear()
	_moving_pieces.clear()
	_sig = ""
	_stirred = -1
	_stale = false


## Something that moves in play is moving: the real ones are drawn.
func stir() -> void:
	var was := _stirred
	_stirred = Time.get_ticks_msec()
	if was >= 0 or _parts.is_empty():
		return
	for p in _parts:
		if p["mover"]:
			ArcadeInsides._show(int(p["id"]))
	for piece in _moving_pieces:
		piece.visible = false


func _on_part_changed() -> void:
	_stale = true


## Looked at a few times a second while the cabinet is shut. `ids` gives what is drawn within it, when it is to be joined anew.
func step(ids: Callable) -> void:
	if not wanted():
		if not _parts.is_empty():
			part()
			_stale = true    # joined again should it be switched on
		return
	if _busy:
		return
	if _parts.is_empty() and not _stale:
		return
	if _stale:
		part()
		ask(ids.call())
		return
	var now := Time.get_ticks_msec()
	if _stirred >= 0:
		if now - _stirred >= REST_MSEC:
			if _at_rest(true):
				_hide_movers()
			else:
				_stirred = now    # a wheel left turned, a latched lever: real for as long as it stands so
		return
	_round = (_round + 1) % ROUNDS
	if not _at_rest(false, _round, ROUNDS):
		stir()


func _hide_movers() -> void:
	_stirred = -1
	for p in _parts:
		if p["mover"]:
			_hide(p)
	for piece in _moving_pieces:
		piece.visible = true


static func _hide(p: Dictionary) -> void:
	var mi := (p["ref"] as WeakRef).get_ref() as MeshInstance3D
	if mi != null and mi.is_inside_tree():
		RenderingServer.instance_set_visible(mi.get_instance(), false)


## Is each part (of those that move in play, or every one) as it was found? What is not, and was not known to move, is put down
## as moving by itself; one gone, repainted or given another mesh makes the whole stale.
func _at_rest(movers_only: bool, from := 0, every := 1) -> bool:
	var to_me := _cabinet.global_transform.affine_inverse()
	var rest := true
	for i in range(from, _parts.size(), every):
		var p := _parts[i]
		if movers_only and not p["mover"]:
			continue
		var mi := (p["ref"] as WeakRef).get_ref() as MeshInstance3D
		if mi == null or not mi.is_inside_tree() or mi.mesh != p["mesh"] or _materials_of(mi) != p["mats"]:
			_stale = true
			continue
		if not _same(to_me * mi.global_transform, p["rel"]):
			rest = false
			if not p["mover"]:
				_own[p["id"]] = true
				_stale = true
				print("[Arcade] %s: %s moved by itself and is drawn by itself from now on" % [_cabinet.name, mi.name])
	return rest


static func _same(a: Transform3D, b: Transform3D) -> bool:
	return a.origin.distance_squared_to(b.origin) < MOVED * MOVED * 25.0 and (a.basis.x - b.basis.x).length_squared() < 1e-6 \
		and (a.basis.y - b.basis.y).length_squared() < 1e-6 and (a.basis.z - b.basis.z).length_squared() < 1e-6


## The materials as their owner gave them (PropLighting puts its translations over a mesh's own).
static func _materials_of(mi: MeshInstance3D) -> Array[Material]:
	var out: Array[Material] = []
	for s in mi.mesh.get_surface_count():
		out.append(PropLighting.authored(mi, s))
	return out


# ── what can be joined ──────────────────────────────────────────────────────

## Join what is drawn of `ids` (the instances within the shut cabinet).
func ask(ids: PackedInt64Array) -> void:
	_stale = false
	if not wanted() or _busy:
		return
	_job += 1
	var job := _job
	_busy = true
	var caps := {}
	for n: Node in _cabinet.find_children("*", "Area3D", true, false):
		if n is VRButton:
			var cap := (n as VRButton).cap_at_rest().get("node") as Node
			if cap != null:
				caps[cap] = true
	var to_me := _cabinet.global_transform.affine_inverse()
	var shadows := not PropLighting.converting()
	var groups := {}     # key -> Array of [part's index, surface]
	var found: Array[Dictionary] = []
	for id in ids:
		var mi := instance_from_id(id) as MeshInstance3D
		if mi == null or _own.has(id) or caps.has(mi) or not _is_its(mi) or not _can_join(mi):
			continue
		var rel := to_me * mi.global_transform
		if rel.basis.determinant() <= 0.0:
			continue
		var mats := _materials_of(mi)
		var keys: Array = []
		var mover := _moves(mi)
		var cast := int(mi.cast_shadow) if shadows else int(GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		for s in mats.size():
			var m := mats[s] as BaseMaterial3D
			if not _joins(m):
				keys.clear()
				break
			var plain := _is_plain(m)
			keys.append([mover, mi.layers, cast, plain, int(m.cull_mode) if plain else m.get_instance_id()])
		if keys.is_empty():
			continue
		var at := found.size()
		found.append({"ref": weakref(mi), "id": id, "rel": rel, "mover": mover, "mesh": mi.mesh, "mats": mats, "keys": keys})
		for s in keys.size():
			if not groups.has(keys[s]):
				groups[keys[s]] = []
			(groups[keys[s]] as Array).append([at, s])
	# A part every surface of which is alone in its kind gains nothing.
	var parts: Array[Dictionary] = []
	for p in found:
		if (p["keys"] as Array).any(func(k: Array) -> bool: return (groups[k] as Array).size() > 1):
			parts.append(p)
	groups.clear()
	var sig := PackedStringArray()
	for i in parts.size():
		var p := parts[i]
		sig.append("%d %s" % [p["id"], p["rel"]])
		for s in (p["keys"] as Array).size():
			var key: Array = p["keys"][s]
			if not groups.has(key):
				groups[key] = []
			(groups[key] as Array).append([i, s])
	var signature := "\n".join(sig)
	if parts.is_empty():
		part()
		return
	if signature == _sig:
		_busy = false
		return
	if not await _read(parts, groups, job):
		return
	var plans: Array[Dictionary] = []
	for key: Array in groups:
		plans.append(_plan(key, groups[key], parts))
	var me: WeakRef = weakref(self)
	BackgroundTask.start(func() -> void:
		var t0 := Time.get_ticks_usec()
		for plan in plans:
			if plan["mesh"] == null:
				plan["mesh"] = _build(plan)
		ArcadeJoin._built.call_deferred(me, job, signature, parts, plans, Time.get_ticks_usec() - t0), false, "cabinet join")


## The cabinet's own, or a coin entry seated in it: what else stands within its bounds (a neighbor's side) is not its to draw.
func _is_its(mi: MeshInstance3D) -> bool:
	if _cabinet.is_ancestor_of(mi):
		return true
	var n := mi.get_parent()
	while n != null and not n is ArcadeCoinEntry:
		n = n.get_parent()
	var by := (n as ArcadeCoinEntry).get_picked_up_by() if n != null else null
	return by != null and _cabinet.is_ancestor_of(by)


static func _can_join(mi: MeshInstance3D) -> bool:
	if mi.mesh == null or mi is VerletRope or mi.skin != null or mi.has_meta(META_PIECE) or not mi.is_visible_in_tree():
		return false
	if mi.transparency > 0.0 or mi.material_overlay != null or mi.visibility_range_begin > 0.0 or mi.visibility_range_end > 0.0 \
			or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		return false
	if mi.mesh is ArrayMesh:
		var am := mi.mesh as ArrayMesh
		if am.get_blend_shape_count() > 0:
			return false
		for s in am.get_surface_count():
			if am.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				return false
	elif not mi.mesh is PrimitiveMesh:
		return false
	var n: Node = mi
	while n != null:
		if n.has_meta(META_OUT) or n is XROrigin3D or n is Camera3D:
			return false
		n = n.get_parent()
	return true


## An opaque material with nothing about it that a joined mesh would not carry.
static func _joins(m: BaseMaterial3D) -> bool:
	return m != null and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and m.next_pass == null \
		and m.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL and m.blend_mode == BaseMaterial3D.BLEND_MODE_MIX \
		and not m.no_depth_test and not m.grow and not m.vertex_color_use_as_albedo and not m.heightmap_enabled \
		and not m.uv1_triplanar and not m.uv2_triplanar and not m.detail_enabled and not m.anisotropy_enabled \
		and m.billboard_mode == BaseMaterial3D.BILLBOARD_DISABLED and m.render_priority == 0 and not m.ao_on_uv2 \
		and not m.emission_on_uv2 and m.distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_DISABLED \
		and not m.proximity_fade_enabled and not m.fixed_size and not m.use_point_size


static func _is_plain(m: BaseMaterial3D) -> bool:
	return m is StandardMaterial3D and not m.emission_enabled and m.albedo_texture == null and m.metallic_texture == null \
		and m.roughness_texture == null and not m.normal_enabled and not m.ao_enabled and not m.rim_enabled \
		and not m.clearcoat_enabled and not m.subsurf_scatter_enabled and not m.backlight_enabled \
		and is_equal_approx(m.metallic_specular, 0.5) and m.cull_mode != BaseMaterial3D.CULL_FRONT


## Does it move in play? By the names ShadowMerge goes by; one they miss is found at the first look after it moved.
func _moves(mi: MeshInstance3D) -> bool:
	var n: Node = mi
	while n != null and n != _cabinet:
		var low := String(n.name).to_lower()
		for w in ShadowMerge.MOVER_WORDS:
			if low.contains(w) and not low.ends_with("rim") and not low.ends_with("base"):
				return true
		n = n.get_parent()
	return false


# ── the pieces ──────────────────────────────────────────────────────────────

## Everything the worker needs in hand. A surface nobody has asked for before is read back from the GPU, one a frame.
func _read(parts: Array[Dictionary], groups: Dictionary, job: int) -> bool:
	for key: Array in groups:
		for at: Array in groups[key]:
			var mesh: Mesh = parts[at[0]]["mesh"]
			var s: int = at[1]
			if MeshArraysCache.known(mesh, s).is_empty():
				MeshArraysCache.read_back(mesh, s)
				await _cabinet.get_tree().process_frame
				if _job != job or not is_instance_valid(_cabinet) or not _cabinet.is_inside_tree():
					return false
			if not key[3] and not _know_uvs(mesh, s):
				await _cabinet.get_tree().process_frame
				if _job != job or not is_instance_valid(_cabinet) or not _cabinet.is_inside_tree():
					return false
	return true


## A surface's UVs and tangents, kept as MeshArraysCache keeps the rest. False when they had to be read back.
static func _know_uvs(mesh: Mesh, s: int) -> bool:
	var key := "%d:%d" % [mesh.get_instance_id(), s]
	if _uvs.has(key) and (_uvs[key][0] as WeakRef).get_ref() == mesh:
		return true
	for k: String in _uvs.keys():
		if (_uvs[k][0] as WeakRef).get_ref() == null:
			_uvs.erase(k)
	var kept: Variant = MeshArraysCache.derived(mesh, "uv%d" % s)
	if kept is Array and (kept as Array).size() == 2:
		_uvs[key] = [weakref(mesh), kept[0], kept[1]]
		return true
	var arr := mesh.surface_get_arrays(s)
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var tan: PackedFloat32Array = arr[Mesh.ARRAY_TANGENT] if arr[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
	_uvs[key] = [weakref(mesh), uv, tan]
	MeshArraysCache.keep_derived(mesh, "uv%d" % s, [uv, tan])
	return false


static func _plan(key: Array, members: Array, parts: Array[Dictionary]) -> Dictionary:
	var plain: bool = key[3]
	var rows: Array = []
	var sig := PackedStringArray()
	for at: Array in members:
		var p := parts[at[0]]
		var mesh: Mesh = p["mesh"]
		var s: int = at[1]
		var m: BaseMaterial3D = p["mats"][s]
		var row := {"rel": p["rel"], "arr": MeshArraysCache.known(mesh, s)}
		if plain:
			row["color"] = m.albedo_color
			row["finish"] = _finish_of(m.metallic, m.roughness)
			sig.append("%d:%d %s %s %d" % [mesh.get_instance_id(), s, p["rel"], m.albedo_color, row["finish"]])
		else:
			row["uv"] = _uvs["%d:%d" % [mesh.get_instance_id(), s]]
			sig.append("%d:%d %s" % [mesh.get_instance_id(), s, p["rel"]])
		rows.append(row)
	var signature := "\n".join(sig)
	var known: Mesh = (_meshes[signature] as WeakRef).get_ref() as Mesh if _meshes.has(signature) else null
	var material: Material = _plain_material(int(key[4])) if plain else (parts[members[0][0]]["mats"][members[0][1]] as Material)
	return {"key": key, "rows": rows, "plain": plain, "mesh": known, "sig": signature, "material": material}


## On the worker.
static func _build(plan: Dictionary) -> ArrayMesh:
	var plain: bool = plan["plain"]
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var tangents := PackedFloat32Array()
	var indices := PackedInt32Array()
	var with_tangents := not plain and (plan["material"] as BaseMaterial3D).normal_enabled
	for row: Dictionary in plan["rows"]:
		var rel: Transform3D = row["rel"]
		var v: PackedVector3Array = row["arr"][1]
		var base := verts.size()
		verts.append_array(rel * v)
		var turned := Transform3D(rel.basis.inverse().transposed(), Vector3.ZERO) * (row["arr"][2] as PackedVector3Array)
		if not rel.basis.is_equal_approx(rel.basis.orthonormalized()):
			for i in turned.size():
				turned[i] = turned[i].normalized()
		normals.append_array(turned)
		if plain:
			var c := PackedColorArray()
			c.resize(v.size())
			c.fill(row["color"])
			colors.append_array(c)
			var f := PackedVector2Array()
			f.resize(v.size())
			f.fill(Vector2((int(row["finish"]) + 0.5) / FINISHES, 0.5))
			uvs.append_array(f)
		else:
			var uv: PackedVector2Array = (row["uv"][1] as PackedVector2Array).duplicate()
			uv.resize(v.size())
			uvs.append_array(uv)
			if with_tangents:
				var t: PackedFloat32Array = (row["uv"][2] as PackedFloat32Array).duplicate()
				t.resize(v.size() * 4)
				for i in v.size():
					var d := (rel.basis * Vector3(t[i * 4], t[i * 4 + 1], t[i * 4 + 2])).normalized()
					t[i * 4] = d.x
					t[i * 4 + 1] = d.y
					t[i * 4 + 2] = d.z
				tangents.append_array(t)
		var from: PackedInt32Array = row["arr"][3]
		var to := indices.size()
		indices.resize(to + from.size())
		for i in from.size():
			indices[to + i] = from[i] + base
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	if plain:
		arrays[Mesh.ARRAY_COLOR] = colors
	if with_tangents:
		arrays[Mesh.ARRAY_TANGENT] = tangents
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _built(me: WeakRef, job: int, signature: String, parts: Array[Dictionary], plans: Array[Dictionary], worked: int) -> void:
	var it := me.get_ref() as ArcadeJoin
	if it == null or it._job != job or not is_instance_valid(it._cabinet) or not it._cabinet.is_inside_tree():
		return
	it._take(signature, parts, plans, worked)


func _take(signature: String, parts: Array[Dictionary], plans: Array[Dictionary], worked: int) -> void:
	# `part` counts as a new job: nothing that was asked before it may answer, and this one has.
	part()
	_sig = signature
	_parts = parts
	var moving := not _at_rest(false)
	if _stale:
		_parts = []
		_sig = ""
		return    # changed while it was worked out: asked again at the next look
	for key: String in _meshes.keys():
		if (_meshes[key] as WeakRef).get_ref() == null:
			_meshes.erase(key)
	var before := 0
	for p in _parts:
		before += (p["keys"] as Array).size()
		var mi := (p["ref"] as WeakRef).get_ref() as MeshInstance3D
		mi.visibility_changed.connect(_on_part_changed)
		_hide(p)
	for plan in plans:
		_meshes[plan["sig"]] = weakref(plan["mesh"])
		var key: Array = plan["key"]
		var piece := MeshInstance3D.new()
		piece.name = "Joined"
		piece.mesh = plan["mesh"]
		piece.material_override = plan["material"]
		piece.layers = key[1]
		piece.cast_shadow = int(key[2]) as GeometryInstance3D.ShadowCastingSetting
		piece.set_meta(META_PIECE, true)
		piece.add_to_group("outline_exclude")
		_cabinet.add_child(piece, false, Node.INTERNAL_MODE_BACK)
		if key[0]:
			_moving_pieces.append(piece)
		else:
			_pieces.append(piece)
	if moving:
		stir()
	print("[Arcade] %s: %d surfaces of %d parts drawn as %d (%.1f ms on a worker)" % [
		_cabinet.name, before, _parts.size(), plans.size(), worked / 1000.0])


# ── the plain material ──────────────────────────────────────────────────────

## Where this metal and roughness stand in the map every cabinet shares.
static func _finish_of(metal: float, rough: float) -> int:
	var key := Vector2(metal, rough)
	if not _finish_at.has(key):
		var at := mini(_finish_at.size(), FINISHES - 1)
		if _finish_at.size() >= FINISHES:
			push_warning("[Arcade] more than %d finishes on joined cabinets: %s is drawn as another" % [FINISHES, key])
		_finish_at[key] = at
		if _finish_image == null:
			_finish_image = Image.create(FINISHES, 1, false, Image.FORMAT_RGH)
		if _finish_at.size() <= FINISHES:
			_finish_image.set_pixel(at, 0, Color(metal, rough, 0.0))
		var tex := _finish_ref.get_ref() as ImageTexture if _finish_ref != null else null
		if tex != null:
			tex.update(_finish_image)
	return int(_finish_at[key])


static func _plain_material(cull: int) -> StandardMaterial3D:
	var m := (_plain[cull] as WeakRef).get_ref() as StandardMaterial3D if _plain.has(cull) else null
	if m != null:
		return m
	var tex := _finish_ref.get_ref() as ImageTexture if _finish_ref != null else null
	if tex == null:
		tex = ImageTexture.create_from_image(_finish_image)
		_finish_ref = weakref(tex)
	m = StandardMaterial3D.new()
	m.cull_mode = cull as BaseMaterial3D.CullMode
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.metallic = 1.0
	m.metallic_texture = tex
	m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness = 1.0
	m.roughness_texture = tex
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.set_meta(PropLighting.META_FINISH, true)
	_plain[cull] = weakref(m)
	return m
