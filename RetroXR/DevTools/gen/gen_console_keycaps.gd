## Bakes ConsoleKeyboard's stand-in caps, a scene a kind: built while one spawned they took 90-160 ms, and a mesh made
## at run time is read back off the GPU in every launch (MeshArraysCache).
##
##   "$godot" --headless --path RetroXR res://DevTools/gen/gen_console_keycaps.tscn
##
## Places, sizes and legends come from ConsoleKeyboardLayouts (Tools/gen/make_console_keyboards.py).
extends Node

const MM := 0.001
const CAP_HEIGHT := 7.0
const CAP_INSET := 2.6


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ConsoleKeyboard.CAPS.get_base_dir()))
	for kind: String in ConsoleKeyboard.kinds():
		var paint: Dictionary = ConsoleKeyboard.KINDS[kind]["paint"]
		var look := StandardMaterial3D.new()
		look.vertex_color_use_as_albedo = true
		look.vertex_color_is_srgb = true
		look.roughness = 0.5
		var root := Node3D.new()
		root.name = "Keycaps"
		var tris := 0
		var made: Dictionary = {}
		for k: Array in ConsoleKeyboardLayouts.KINDS[kind]["keys"]:
			var cap := MeshInstance3D.new()
			cap.name = str(k[0])
			var cut: Array = ConsoleKeyboardLayouts.KINDS[kind]["enter"] if k[0] == "Key_Enter" else [0, 0.0]
			var key := [k[1], k[5], k[6], cut]
			if not made.has(key):
				made[key] = _cap(str(k[1]), float(k[5]), float(k[6]), cut, paint, look)
			cap.mesh = made[key]
			tris += (cap.mesh as ArrayMesh).surface_get_array_index_len(0) / 3
			root.add_child(cap)
			cap.owner = root
		var scene := PackedScene.new()
		scene.pack(root)
		var err := ResourceSaver.save(scene, ConsoleKeyboard.CAPS % kind, ResourceSaver.FLAG_COMPRESS)
		print("[keycaps] %s: %d caps, %d triangles, %s" % [kind, root.get_child_count(), tris, error_string(err)])
		root.free()
	get_tree().quit()


## One cap, its legend laid on its top in the same surface, colored by its vertices: one draw a key. Origin on the top.
func _cap(text: String, width: float, depth: float, cut: Array, paint: Dictionary, look: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(paint["cap"])
	var a := Vector2(width, depth) * -0.5
	var b := -a
	if int(cut[0]) == 0:
		_block(st, a, b)
	else:
		# Two rows: the full one, and the short one running into it.
		var short := a.x + float(cut[1])
		if int(cut[0]) < 0:
			_block(st, Vector2(a.x, 0.5), b)
			_block(st, Vector2(short, a.y), b)
		else:
			_block(st, a, Vector2(b.x, -0.5))
			_block(st, Vector2(short, a.y), b)
	if not text.is_empty():
		st.set_color(paint["legend"])
		# On an L-shaped ENTER's full row.
		_print(st, text, Vector2(width - CAP_INSET * 2.0 - 1.5, 5.5 if text.length() == 1 else 3.2), -int(cut[0]) * depth * 0.25)
	st.index()
	var mesh := st.commit()
	mesh.surface_set_material(0, look)
	return mesh


func _block(st: SurfaceTool, lo: Vector2, hi: Vector2) -> void:
	var top: Array[Vector3] = []
	var foot: Array[Vector3] = []
	var mid := (lo + hi) * 0.5
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var out := mid + (hi - lo) * 0.5 * c
		foot.append(Vector3(out.x, -CAP_HEIGHT, out.y) * MM)
		top.append(Vector3(out.x - c.x * CAP_INSET, 0.0, out.y - c.y * CAP_INSET) * MM)
	var inside := Vector3(mid.x, -CAP_HEIGHT * 0.5, mid.y) * MM
	AmigaMouse._face(st, [top[0], top[1], top[2], top[3]], inside)
	for i in 4:
		AmigaMouse._face(st, [top[i], top[(i + 1) % 4], foot[(i + 1) % 4], foot[i]], inside)


## `text` flat on the top, no wider than `room.x` and set at `room.y`, mm.
func _print(st: SurfaceTool, text: String, room: Vector2, z: float) -> void:
	var face := TextMesh.new()
	face.text = text
	face.font_size = 24
	face.pixel_size = room.y * MM / 24.0 * 1.3
	face.depth = 0.0
	face.curve_step = 3.0
	var arrays := face.get_mesh_arrays()
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var by := minf(1.0, room.x * MM / maxf(face.get_aabb().size.x, 0.0001))
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(at.size()))
	for i in order:
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(at[i].x * by, 0.0002, -at[i].y * by + z * MM))
