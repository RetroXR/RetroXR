## Bakes the other mains regions' cords from the game's two US ones.
##
##   godot --headless --path RetroXR --script res://DevTools/gen/gen_mains_cords.gd
##
## Each is the US lead with another wall plug on it: the grounded C13 cord for a
## grounded plug, the two-wire C7 cord for a two-pin one. Only the wall end
## changes -- its connector, its mesh, the boxes it collides and is aimed at as
## (read off the mesh), and, for a plug whose cord leaves its bottom edge, the
## CordExit marker the rope starts from (PlugExit). Run extract_mains_plugs.gd
## first: it bakes the plugs. A cord whose row names a "mesh" wears that plug's
## mesh instead of its own (the UK C7 cord's two-core plug, its earth pin a dummy).
##
## Done to the template's TEXT rather than by packing an instance: a --script run
## has no autoloads, so half the scripts on a lead fail to compile here and a
## packed instance would quietly drop their properties.
extends SceneTree

const GROUNDED := "res://Scenes/Objects/cables/power_cord.tscn"
const TWO_WIRE := "res://Scenes/Objects/cables/nema_1_15_to_c7_cord.tscn"
const DIR := "res://Scenes/Objects/cables/"
const Specs := preload("res://DevTools/gen/mains_specs.gd")


## The scenes whose wall plug is not baked here but is still one of the mains
## plug meshes: their wall plug's boxes are refitted to the mesh in place.
const REFIT := [
	"res://Scenes/Objects/cables/power_cord.tscn",
	"res://Scenes/Objects/cables/nema_1_15_to_c7_cord.tscn",
	"res://Scenes/Objects/cables/nema_1_15_polarized_to_c7_polarized_cord.tscn",
	"res://Scenes/Objects/cables/captive_mains_cord.tscn",
	"res://Scenes/Objects/appliances/power_strip.tscn",
	"res://Scenes/Objects/appliances/extension_cable.tscn",
]


func _init() -> void:
	for path: String in REFIT:
		_refit(path)
	var regions: Dictionary = (load("res://Scripts/Data/catalogs/mains_regions.gd") as GDScript) \
		.get_script_constant_map()["CORDS"]
	for token: String in regions:
		var cord: Dictionary = regions[token]
		if not str(cord.get("plug", "")).is_empty():
			_bake(token, cord)
	quit()


## A scene's WallPlug boxes, fitted to the mesh its PlugTip wears: the same boxes
## _bake gives a generated cord.
func _refit(path: String) -> void:
	var text := FileAccess.get_file_as_string(path)
	var tip := _block(text, '[node name="PlugTip" type="MeshInstance3D" parent="WallPlug"]')
	var mesh_id := _between(tip, 'mesh = ExtResource("', '")')
	var mesh_path := _between(text, '[ext_resource type="ArrayMesh" path="', '" id="%s"]' % mesh_id, true)
	var ab := (load(mesh_path) as Mesh).get_aabb()
	var body := AABB(ab.position, Vector3(ab.size.x, ab.size.y, -ab.position.z))
	var c := body.get_center()
	var at := "transform = Transform3D(1,0,0,0,1,0,0,0,1,%s,%s,%s)" % [_n(c.x), _n(c.y), _n(c.z)]
	var pointer := body.size + Vector3(0.012, 0.012, 0.004)
	for pair: Array in [["WallPlug", body.size], ["WallPlug/PointerArea", pointer]]:
		var header := '[node name="CollisionShape3D" type="CollisionShape3D" parent="%s"]' % pair[0]
		var shape_id := _between(_block(text, header), 'shape = SubResource("', '")')
		var size: Vector3 = pair[1]
		text = _set_in_block(text, '[sub_resource type="BoxShape3D" id="%s"]' % shape_id, "size = ",
			"size = Vector3(%s, %s, %s)" % [_n(size.x), _n(size.y), _n(size.z)])
		text = _set_in_block(text, header, "transform = ", at)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()
	print("[gen] refit %s to %s: box %s" % [path, mesh_path, body.size])


## The text of the block that starts at `header`, up to the next one.
func _block(text: String, header: String) -> String:
	var at := text.find(header)
	assert(at >= 0, "missing: " + header)
	var end := text.find("\n[", at + header.length())
	return text.substr(at, (end if end >= 0 else text.length()) - at)


## The text between `a` and `b`; with `before`, the `a` nearest before `b`.
func _between(text: String, a: String, b: String, before := false) -> String:
	if before:
		var j := text.find(b)
		var i := text.rfind(a, j)
		assert(i >= 0 and j >= 0, "missing: " + b)
		return text.substr(i + a.length(), j - i - a.length())
	var i := text.find(a)
	assert(i >= 0, "missing: " + a)
	var j := text.find(b, i + a.length())
	return text.substr(i + a.length(), j - i - a.length())


## Set the line starting `prefix` inside the block at `header`, adding it after
## the header when the block has none.
func _set_in_block(text: String, header: String, prefix: String, line: String) -> String:
	var at := text.find(header)
	assert(at >= 0, "missing: " + header)
	var end := text.find("\n[", at + header.length())
	if end < 0:
		end = text.length()
	var found := text.find("\n" + prefix, at)
	if found >= 0 and found < end:
		var eol := text.find("\n", found + 1)
		return text.substr(0, found + 1) + line + text.substr(eol)
	var hl := at + header.length()
	return text.substr(0, hl) + "\n" + line + text.substr(hl)


func _bake(token: String, cord: Dictionary) -> void:
	var plug_id := str(cord["plug"])
	var grounded := bool(cord.get("grounded", true))
	var text := FileAccess.get_file_as_string(GROUNDED if grounded else TWO_WIRE)
	var mesh_id := str(cord.get("mesh", plug_id))
	var mesh := load(DIR + mesh_id + ".res") as Mesh

	# The pickup box is the moulding behind the face, the part a hand holds; the
	# pins are in the wall while it is seated.
	var ab := mesh.get_aabb()
	var body := AABB(ab.position, Vector3(ab.size.x, ab.size.y, -ab.position.z))
	var c := body.get_center()
	var at := "Transform3D(1,0,0,0,1,0,0,0,1,%s,%s,%s)" % [_n(c.x), _n(c.y), _n(c.z)]
	var pointer := body.size + Vector3(0.012, 0.012, 0.004)

	var old_plug := "nema_5_15_plug" if grounded else "nema_1_15_plug"
	var old_shape := "Shape_nema"
	text = _once(text, '[node name="%s" type="Node3D"]' % ("PowerCord" if grounded else "Nema115ToC7Cord"),
		'[node name="%s" type="Node3D"]' % str(cord.get("node", token.to_pascal_case())))
	text = _once(text, 'path="res://Scenes/Objects/cables/%s.res" id="3_nema"' % old_plug,
		'path="res://Scenes/Objects/cables/%s.res" id="3_nema"' % mesh_id)
	text = _once(text, 'connector = "%s"' % old_plug, 'connector = "%s"' % plug_id)
	text = _replace_block_line(text, '[sub_resource type="BoxShape3D" id="%s"]' % old_shape,
		"size = ", "size = Vector3(%s, %s, %s)" % [_n(body.size.x), _n(body.size.y), _n(body.size.z)])
	text = _replace_block_line(text, '[sub_resource type="BoxShape3D" id="Shape_pointer"]',
		"size = ", "size = Vector3(%s, %s, %s)" % [_n(pointer.x), _n(pointer.y), _n(pointer.z)])
	text = _replace_block_line(text, '[node name="CollisionShape3D" type="CollisionShape3D" parent="WallPlug"]',
		"transform = ", "transform = " + at)
	text = _replace_block_line(text,
		'[node name="CollisionShape3D" type="CollisionShape3D" parent="WallPlug/PointerArea"]',
		"transform = ", "transform = " + at)

	if str(Specs.PLUGS[plug_id].get("cord_exit", "back")) == "bottom":
		# The cord stub's end, which the model's CordExit marks (the mesh carries it,
		# extract_mains_plugs.gd): the rope starts from there and not from the
		# middle of the back.
		var exit: Vector3 = PlugExit.derive_from_mesh(mesh).origin
		var marker := '\n[node name="CordExit" type="Marker3D" parent="WallPlug"]\n' \
			+ "transform = Transform3D(1,0,0,0,1,0,0,0,1,%s,%s,%s)\n" % [_n(exit.x), _n(exit.y), _n(exit.z)]
		text = _once(text, '\n[node name="AppliancePlug"', marker + '\n[node name="AppliancePlug"')

	var f := FileAccess.open(DIR + token + ".tscn", FileAccess.WRITE)
	f.store_string(text)
	f.close()
	print("[gen] %s%s.tscn plug=%s box=%s" % [DIR, token, plug_id, body.size])


func _once(text: String, what: String, with: String) -> String:
	assert(text.count(what) == 1, "expected once: " + what)
	return text.replace(what, with)


## Replace the first line starting `prefix` after the line `header`.
func _replace_block_line(text: String, header: String, prefix: String, with: String) -> String:
	var at := text.find(header)
	assert(at >= 0, "missing: " + header)
	var line := text.find("\n" + prefix, at)
	var end := text.find("\n", line + 1)
	return text.substr(0, line + 1) + with + text.substr(end)


func _n(v: float) -> String:
	return "%.4f" % v
