extends Node

const SCENE := "res://Scenes/BedroomScene.tscn"
var _room: Node

func _ready() -> void:
	get_tree().create_timer(150.0).timeout.connect(func(): print("[probe] TIMEOUT"); get_tree().quit(1))
	_room = (load(SCENE) as PackedScene).instantiate()
	add_child(_room)
	for i in 30:
		await get_tree().process_frame
	var waited := 0
	while LoadingOverlay.is_active() and waited < 3000:
		await get_tree().process_frame
		waited += 1
	await get_tree().create_timer(4.0).timeout
	print("[probe] restore settled after %d frames; spawned=%d" % [waited, get_tree().get_nodes_in_group("spawned").size()])
	var groups := {}
	var tot := {"tris": 0, "draws": 0, "shadow_draws": 0, "hidden_tris": 0}
	_walk(get_tree().root, groups, tot)
	var keys := groups.keys()
	keys.sort_custom(func(a, b): return groups[a].tris > groups[b].tris)
	for k in keys:
		var g: Dictionary = groups[k]
		print("[probe] G %s|%d|%d|%d|%d" % [k, g.tris, g.draws, g.shadow, g.inst])
	print("[probe] TOTAL visible tris=%d draws=%d shadow_draws=%d hidden_tris=%d" % [tot.tris, tot.draws, tot.shadow_draws, tot.hidden_tris])
	await _rendered()
	get_tree().quit(0)


## What the renderer actually drew (LODs and culling included), from a standing player's eye in five views,
## summed over each frame's passes (shadow maps included).
const VIEWS := [
	["centre_n", Vector3(0.0, 1.6, 0.3), Vector3(0.0, 1.2, -2.0)],
	["centre_e", Vector3(0.0, 1.6, 0.0), Vector3(-2.5, 1.2, 0.0)],
	["centre_s", Vector3(0.0, 1.6, -0.3), Vector3(0.0, 1.2, 2.0)],
	["centre_w", Vector3(0.0, 1.6, 0.0), Vector3(2.5, 1.2, 0.0)],
	["corner", Vector3(-2.25, 1.6, 1.95), Vector3(1.4, 0.8, -1.5)],
]


func _rendered() -> void:
	var cam := Camera3D.new()
	cam.fov = 90.0
	cam.near = 0.05
	add_child(cam)
	cam.make_current()
	get_viewport().size = Vector2i(1280, 1024)
	var sum_p := 0
	var sum_d := 0
	for v in VIEWS:
		cam.look_at_from_position(v[1], v[2], Vector3.UP)
		for i in 8:
			await get_tree().process_frame
		var prims := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		sum_p += prims
		sum_d += draws
		print("[probe] R %s primitives=%d draw_calls=%d" % [v[0], prims, draws])
	print("[probe] R mean primitives=%d draw_calls=%d" % [sum_p / VIEWS.size(), sum_d / VIEWS.size()])

func _key(n: Node) -> String:
	var a := n
	while a != null and a != get_tree().root:
		if a.is_in_group("spawned"):
			var label := String(a.name)
			if a.scene_file_path != "":
				label += " (" + a.scene_file_path.get_file().get_basename() + ")"
			return "spawned/" + label
		a = a.get_parent()
	if _room.is_ancestor_of(n):
		var parts := String(_room.get_path_to(n)).split("/")
		return "room/" + "/".join(parts.slice(0, mini(2, parts.size())))
	return "other/" + String(get_tree().root.get_path_to(n)).split("/")[0]

func _walk(n: Node, groups: Dictionary, tot: Dictionary) -> void:
	if n is GeometryInstance3D:
		var gi := n as GeometryInstance3D
		var mesh: Mesh = null
		var mult := 1
		if gi is MeshInstance3D:
			mesh = (gi as MeshInstance3D).mesh
		elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh:
			var mm := (gi as MultiMeshInstance3D).multimesh
			mesh = mm.mesh
			mult = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		if mesh != null:
			var tris: int = (mesh.get_faces().size() / 3) * mult
			var surf := mesh.get_surface_count()
			if gi.is_visible_in_tree():
				var k := _key(n)
				var g: Dictionary = groups.get(k, {"tris": 0, "draws": 0, "shadow": 0, "inst": 0})
				g.tris += tris
				g.draws += surf
				g.inst += 1
				if gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
					g.shadow += surf
					tot.shadow_draws += surf
				groups[k] = g
				if tris >= 1500 or k.begins_with("other/") or k.contains("(tv)"):
					print("[probe] M %d|%d|%s|%s|%s|%s" % [tris, surf, k, String(get_tree().root.get_path_to(n)).right(90), mesh.resource_path.get_file(), mesh.get_class()])
				tot.tris += tris
				tot.draws += surf
			else:
				tot.hidden_tris += tris
	for c in n.get_children():
		_walk(c, groups, tot)
