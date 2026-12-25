extends RefCounted

# Project the two shell volumes onto the bedroom's planar faces. No saved
# furniture or player rig enters the tree. Each chart includes its end texels.
const SIZE := 512
const DENSITY := 18.0
const DIR := "res://Scenes/baked/"
var charts := []
var meshes := {}
var cursor := Vector2i.ZERO
var row := 0
var dims: Vector3i
var low: Vector3
var extent: Vector3


## `bake_name` is the volumes' and the maps' (a RoomLook's id for one of the room's other looks).
func bake(room: Node3D, bake_name := "bedroom") -> Error:
	var base := DIR + bake_name + "_"
	for node in room.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if not (mi.mesh is BoxMesh or mi.mesh is PlaneMesh):
			continue
		var mat := mi.get_active_material(0) as ShaderMaterial
		if mat == null or mat.get_shader_parameter("shell") != true or not (mi.layers & 1):
			continue
		var xf := mi.transform
		var parent := mi.get_parent() as Node3D
		while parent != room:
			xf = parent.transform * xf
			parent = parent.get_parent() as Node3D
		var arrays := mi.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var uv2 := PackedVector2Array()
		uv2.resize(vertices.size())
		var faces := {}
		for i in vertices.size():
			var n := (xf.basis * normals[i]).normalized().round()
			if not faces.has(n):
				faces[n] = []
			faces[n].append(i)
		for n: Vector3 in faces:
			var u := Vector3.BACK if n.x else Vector3.RIGHT
			var v := Vector3.BACK if n.y else Vector3.UP
			var bounds := AABB(xf * vertices[faces[n][0]], Vector3.ZERO)
			for i in faces[n]:
				bounds = bounds.expand(xf * vertices[i])
			var span := Vector2(bounds.size.dot(u), bounds.size.dot(v))
			var steps := Vector2i((span * DENSITY).ceil())
			if cursor.x + steps.x + 2 > SIZE:
				cursor = Vector2i(0, cursor.y + row)
				row = 0
			if cursor.y + steps.y + 2 > SIZE or span.x <= 0 or span.y <= 0:
				return ERR_INVALID_DATA
			for i in faces[n]:
				var p: Vector3 = xf * vertices[i] - bounds.position
				var f := Vector2(p.dot(u), p.dot(v)) / span
				uv2[i] = (Vector2(cursor) + Vector2.ONE * 0.5 + f * Vector2(steps)) / SIZE
			charts.append([cursor, steps, bounds.position, u * span.x / steps.x, v * span.y / steps.y, n])
			cursor.x += steps.x + 2
			row = maxi(row, steps.y + 2)
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		meshes[room.get_path_to(mi)] = [mesh, xf, mi.mesh.get_aabb()]
	if meshes.is_empty():
		return ERR_INVALID_DATA
	var result := Resource.new()
	result.set_meta("meshes", meshes)
	for state in ["on", "off"]:
		var irr := load(base + "gi_" + state + "_irr.res") as Image
		var dir := load(base + "gi_" + state + "_dir.res") as Image
		dims = irr.get_meta("gi_dims")
		low = irr.get_meta("gi_min")
		extent = irr.get_meta("gi_size")
		var atlas := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
		var peak := 0.0
		for chart in charts:
			var steps: Vector2i = chart[1]
			for y in steps.y + 1:
				for x in steps.x + 1:
					var p: Vector3 = chart[2] + chart[3] * x + chart[4] * y
					var c := _light(p, chart[5], irr, dir)
					peak = maxf(peak, maxf(c.r, maxf(c.g, c.b)))
					# Square-root encoding gives the dark corners more precision.
					atlas.set_pixelv(chart[0] + Vector2i(x, y),
						Color(sqrt(c.r) * 0.5, sqrt(c.g) * 0.5, sqrt(c.b) * 0.5, 1.0))
		print("[bedroom maps] peak ", state, " ", peak)
		if peak > 4.0:
			return ERR_INVALID_DATA
		result.set_meta(state, atlas)
	print("[bedroom maps] %d meshes, %d charts" % [meshes.size(), charts.size()])
	return ResourceSaver.save(result, base + "maps.res", ResourceSaver.FLAG_COMPRESS)


func _sample(img: Image, a: Vector3i, b: Vector3i, t: Vector3) -> Color:
	var first := a.z * dims.y
	var last := b.z * dims.y
	return _slice(img, a, b, first, t).lerp(_slice(img, a, b, last, t), t.z)


func _slice(img: Image, a: Vector3i, b: Vector3i, z: int, t: Vector3) -> Color:
	return img.get_pixel(a.x, a.y + z).lerp(img.get_pixel(b.x, a.y + z), t.x).lerp(
		img.get_pixel(a.x, b.y + z).lerp(img.get_pixel(b.x, b.y + z), t.x), t.y)


func _light(p: Vector3, n: Vector3, irr: Image, dir: Image) -> Color:
	var q := (p - low) / extent * Vector3(dims) - Vector3.ONE * 0.5
	q = q.clamp(Vector3.ZERO, Vector3(dims - Vector3i.ONE))
	var a := Vector3i(q)
	var b := (a + Vector3i.ONE).min(dims - Vector3i.ONE)
	var t := q - Vector3(a)
	var dr := _sample(dir, a, b, t)
	var l := (Vector3(dr.r, dr.g, dr.b) * 2.0 - Vector3.ONE).normalized()
	var diffuse := lerpf(1.0, clampf((n.dot(l) + 0.12) / 1.12, 0.0, 1.0), dr.a)
	# Match shell_contact and its two multiplications on the existing GI path.
	var x := 1.0 if n.x else smoothstep(0, 0.45, 2.525 - absf(p.x))
	var y := 1.0 if n.y else smoothstep(0, 0.45, minf(p.y, 2.6 - p.y))
	var z := 1.0 if n.z else smoothstep(0, 0.45, 2.125 - absf(p.z))
	var openness := x * y * z
	var pair := openness / maxf(minf(x, minf(y, z)), 0.001)
	var contact := lerpf(0.55, 1.0, openness * lerpf(1.0, pair, 0.5))
	return _sample(irr, a, b, t) * diffuse * contact * contact
