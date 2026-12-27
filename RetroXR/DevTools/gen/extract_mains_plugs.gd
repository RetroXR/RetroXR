## Bakes every mains region's wall plug out of its model into the Mesh the cords,
## the power strip and the extension cable wear (Scenes/Objects/cables/<plug>.res).
##
##   godot --headless --path RetroXR --script res://DevTools/gen/extract_mains_plugs.gd
##
## The models are RetroXR-models' generic/mains-plug, its clean LOD0 of each
## (imported-assets/connectors/mains_plug/README.md). They are built in the plug
## frame -- pins along +Z from the face at z = 0, the cord trailing -Z -- with X
## mirrored against MainsSpecs' socket frame, as every wall plug here is. A model's
## origin is not always the plug's: OFFSET moves it so its pins land where
## MainsSpecs puts them (mains_region_tests seats each one and checks).
##
## The cord exit goes with the mesh as metadata ("cord_exit", PlugExit), so a
## plug whose cord leaves its bottom (BS 1363) is anchored there wherever the mesh
## is worn -- the power strip swaps its plug's mesh when the region changes.
##
## Then run gen_mains_cords.gd: it sizes each cord's pickup boxes off these meshes.
extends SceneTree

const SRC := "res://imported-assets/connectors/mains_plug/"
## The appliance end of a grounded lead (the C13, and the two-pin C17): RetroXR-models' generic/iec-c13-plug, in the same
## frame, its origin where the inlet's mouth is when it is home and its front 12 mm inside. `-- --c13` bakes these alone.
const C13_SRC := "res://imported-assets/connectors/iec_c13_plug/"
const C13_PLUGS := {"iec_c13_plug_c13": "iec_c13_plug", "iec_c13_plug_c17": "iec_c17_plug"}
const DST := "res://Scenes/Objects/cables/"

## glb (in SRC, without .glb) -> [the .res it writes, the model's origin in the plug's frame, mm]
const PLUGS := {
	"mains_plug_nema": ["nema_1_15_plug", Vector2(0, 4.2)],
	"mains_plug_nema_pol": ["nema_1_15_polarized_plug", Vector2(0, 4.2)],
	"mains_plug_nema5": ["nema_5_15_plug", Vector2.ZERO],
	"mains_plug_nema5_ivory": ["nema_5_15_plug_ivory", Vector2.ZERO],
	"mains_plug_euro": ["cee_7_16_plug", Vector2.ZERO],
	"mains_plug_schuko": ["cee_7_7_plug", Vector2.ZERO],
	"mains_plug_uk": ["bs_1363_2core_plug", Vector2.ZERO],
	"mains_plug_uk3": ["bs_1363_plug", Vector2.ZERO],
	"mains_plug_au": ["as_3112_2pin_plug", Vector2(0, 3.96)],
	"mains_plug_au3": ["as_3112_plug", Vector2(0, 3.96)],
	"mains_plug_ch": ["sev_1011_plug", Vector2.ZERO],
	"mains_plug_it": ["cei_23_50_plug", Vector2.ZERO],
	"mains_plug_dk": ["ds_k_plug", Vector2.ZERO],
	"mains_plug_za": ["sans_164_2_plug", Vector2.ZERO],
	"mains_plug_br": ["nbr_14136_plug", Vector2.ZERO],
	"mains_plug_m": ["bs_546_plug", Vector2.ZERO],
	"mains_plug_in": ["is_1293_plug", Vector2.ZERO],
	"mains_plug_il": ["si_32_plug", Vector2.ZERO],
}


func _init() -> void:
	var failed := 0
	for glb: String in C13_PLUGS:
		if not _bake(glb, str(C13_PLUGS[glb]), Vector2.ZERO, C13_SRC):
			failed += 1
	if OS.get_cmdline_user_args().has("--c13"):
		quit(1 if failed > 0 else 0)
		return
	for glb: String in PLUGS:
		if not _bake(glb, str(PLUGS[glb][0]), PLUGS[glb][1]):
			failed += 1
	quit(1 if failed > 0 else 0)


func _bake(glb: String, out: String, offset_mm: Vector2, from := SRC) -> bool:
	var ps := load(from + glb + ".glb") as PackedScene
	if ps == null:
		print("[extract] cannot load %s%s.glb" % [from, glb])
		return false
	var root: Node3D = ps.instantiate()
	var mi := root.find_child("Plug", true, false) as MeshInstance3D
	var exit := root.find_child("CordExit", true, false) as Node3D
	if mi == null or mi.mesh == null or exit == null:
		print("[extract] %s: no Plug mesh or CordExit" % glb)
		root.free()
		return false
	var move := Transform3D(Basis.IDENTITY, Vector3(offset_mm.x, offset_mm.y, 0) * 0.001)
	var xf := move * _to_root(mi, root)
	var mesh := ArrayMesh.new()
	var src := mi.mesh
	for i in src.get_surface_count():
		var arrays := src.surface_get_arrays(i)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for k in v.size():
			v[k] = xf * v[k]
		arrays[Mesh.ARRAY_VERTEX] = v
		if arrays[Mesh.ARRAY_NORMAL] != null:
			var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for k in n.size():
				n[k] = (xf.basis * n[k]).normalized()
			arrays[Mesh.ARRAY_NORMAL] = n
		mesh.add_surface_from_arrays(src.surface_get_primitive_type(i), arrays)
		var mat := mi.get_active_material(i)
		mesh.surface_set_material(i, mat)
		mesh.surface_set_name(i, src.surface_get_name(i))
	var cord_exit := move * _to_root(exit, root)
	mesh.set_meta("cord_exit", cord_exit.origin)
	root.free()
	var ab := mesh.get_aabb()
	if ab.end.z <= 0.0 or ab.position.z >= 0.0:
		print("[extract] %s: REFUSING, the pins must stand on +Z and the cord trail -Z" % glb)
		return false
	var err := ResourceSaver.save(mesh, DST + out + ".res")
	print("[extract] %s%s.res err=%d from %s.glb  %.1f x %.1f x %.1f mm (z %.1f..%.1f)  cord exit %s mm" % [
		DST, out, err, glb, ab.size.x * 1000.0, ab.size.y * 1000.0, ab.size.z * 1000.0,
		ab.position.z * 1000.0, ab.end.z * 1000.0, cord_exit.origin * 1000.0])
	return err == OK


func _to_root(node: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != root:
		xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf
