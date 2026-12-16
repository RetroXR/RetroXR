## ConnectorShapes' generic plug builders and the presets over them (docs/dev/connector-shapes.md):
## each kind's contact count, where its contacts and key are, and the frame (the contacts on
## +Z of the mating stop, the hood and the cord's exit behind it on -Z).
##
##     "$godot" --headless --path RetroXR res://Tests/connector_shapes_tests.tscn [-- --only=<group>]
##
## dsub/     a D-sub plug male and female, E/B/B23: one pin or hole per contact, at
##           dsub_contacts (a female's mirrored), the D's wide side on +Y, pins ahead, hood and
##           exit behind; every hood style draws behind the stop and exits backwards.
## din/      a round DIN plug per layout: a pin per spot at din_spots(plug), the key channel on
##           +Y, the skirt ahead, the body behind.
## square/   the square 5-pin DIN plug: five pins where SQUARE_DIN_PLUG_PINS says, the groove in
##           the top wall, the relief NARROWING toward the cord (it widened before 2026-12-16).
## modular/  4P4C, 6P6C, 8P8C: a gold blade per contact at the pitch, a wire per contact, the
##           latch on +Y, the blades on -Y.
## edge/     a card-edge plug: a contact per way on the seen side, the key where asked, nothing
##           outside the head and rear (the Datasette's had a stray dot 26 mm under it).
## presets/  the Commodore and Amiga plugs keep their measured sizes and exits.
## jack/     a Commodore AUDIO/VIDEO socket's PanelJack draws its DIN (din_socket) with the key
##           on the port's -Y, where the plug's key is once seated.
extends "res://Tests/test_suite.gd"

const MM := 0.001
var _only := ""


func _ready() -> void:
	suite_tag = "connshape"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
	if _run("dsub"):
		_dsub()
	if _run("din"):
		_din()
	if _run("square"):
		_square()
	if _run("modular"):
		_modular()
	if _run("edge"):
		_edge()
	if _run("presets"):
		_presets()
	if _run("jack"):
		await _jack()
	_finish()


func _run(group: String) -> bool:
	return _only.is_empty() or _only.trim_suffix("/") == group


## A Sink with a SurfaceTool for each of `roles` only (anything else falls back or is
## dropped), so a role's triangles can be read back alone.
func _sink(roles: Array) -> ConnectorShapes.Sink:
	var sts := {}
	for r: String in roles:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		sts[r] = st
	return ConnectorShapes.Sink.new(sts, Transform3D.IDENTITY)


## The role's vertices, in mm.
func _verts(s: ConnectorShapes.Sink, role: String) -> PackedVector3Array:
	var arrays := (s.sts[role] as SurfaceTool).commit_to_arrays()
	var v: Variant = arrays[Mesh.ARRAY_VERTEX]
	var out := PackedVector3Array()
	if v is PackedVector3Array:
		for p: Vector3 in v:
			out.append(p / MM)
	return out


## The middles (x, y) of a run of equal-sized solids drawn one after another: `per` vertices each.
func _middles(v: PackedVector3Array, per: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i in range(0, v.size() - per + 1, per):
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for k in per:
			var p := v[i + k]
			lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
			hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
		out.append((lo + hi) * 0.5)
	return out


## Whether two point sets are the same set (each of `got` within `tol` of a distinct one of `want`).
func _same_set(got: Array[Vector2], want: Array[Vector2], tol := 0.05) -> bool:
	if got.size() != want.size():
		return false
	var left := want.duplicate()
	for g: Vector2 in got:
		var hit := -1
		for i in left.size():
			if g.distance_to(left[i]) < tol:
				hit = i
				break
		if hit < 0:
			return false
		left.remove_at(hit)
	return true


func _zrange(v: PackedVector3Array) -> Vector2:
	var r := Vector2(INF, -INF)
	for p: Vector3 in v:
		r = Vector2(minf(r.x, p.z), maxf(r.y, p.z))
	return r


## Everything behind the stop leaves backwards: the exit behind the origin, its -Z pointing -Z.
func _exits_back(out: Dictionary, what: String) -> void:
	var ex: Transform3D = out["exit"]
	_ok(ex.origin.z < 0.0 and (-ex.basis.z).z <= 0.01,
		"%s: the cord's exit is behind the stop (%s)" % [what, str(ex.origin)])


func _dsub() -> void:
	for size: String in ["E", "B", "B23"]:
		var n := ConnectorShapes.dsub_contacts(size).size()
		# Male: a pin (six sides and a cap: 18 triangles) per contact, at dsub_contacts.
		var s := _sink(["pin", "metal", "body", "core"])
		var out := ConnectorShapes.dsub_plug(s, size, true, {"hood": "straight"})
		var pins := _verts(s, "pin")
		_eq(pins.size() / 54, n, "dsub/%s male: a pin per contact" % size)
		_ok(_same_set(_middles(pins, 54), ConnectorShapes.dsub_contacts(size)), "dsub/%s male: the pins where dsub_contacts puts them" % size)
		var pz := _zrange(pins)
		_ok(pz.x >= -0.001 and absf(pz.y - (ConnectorShapes.MALE_INS - ConnectorShapes.PIN_TOP)) < 0.01,
			"dsub/%s male: the pins stand from the stop to 1.4 under the lip (%s)" % [size, str(pz)])
		# The D's wide side is +Y: the shell's widest point above the middle is wider than below.
		var wide_up := 0.0
		var wide_down := 0.0
		for p: Vector3 in _verts(s, "metal"):
			if p.z > 0.5:
				if p.y > 2.0:
					wide_up = maxf(wide_up, absf(p.x))
				elif p.y < -2.0:
					wide_down = maxf(wide_down, absf(p.x))
		_ok(wide_up > wide_down + 0.5, "dsub/%s male: the D's wide side is +Y (%.2f over %.2f)" % [size, wide_up, wide_down])
		_ok(_zrange(_verts(s, "body")).y <= 0.01, "dsub/%s male: the hood is behind the stop" % size)
		_exits_back(out, "dsub/%s male" % size)
		# Female: a hole per contact, mirrored (as the face is seen).
		var f := _sink(["cavity", "metal", "core", "body"])
		ConnectorShapes.dsub_plug(f, size, false, {"hood": "none"})
		var holes := _verts(f, "cavity")
		var mirrored: Array[Vector2] = []
		for c: Vector2 in ConnectorShapes.dsub_contacts(size):
			mirrored.append(Vector2(-c.x, c.y))
		_eq(holes.size() / 18, n, "dsub/%s female: a hole per contact" % size)
		_ok(_same_set(_middles(holes, 18), mirrored), "dsub/%s female: the holes are the contacts mirrored" % size)
	# Every hood style: behind the stop, exiting backwards, and one with screws draws them.
	for hood: String in ["straight", "right_angle", "diecast", "block", "none"]:
		var s := _sink(["metal", "body", "groove", "light", "core", "cavity", "pin"])
		var out := ConnectorShapes.dsub_plug(s, "E", hood != "right_angle", {"hood": hood})
		_ok(_zrange(_verts(s, "body")).y <= 0.02, "dsub/hood %s: the hood is behind the stop" % hood)
		_ok((out["exit"] as Transform3D).origin.z <= 0.0, "dsub/hood %s: the exit is behind the stop" % hood)
		_ok(int(out["tris"]) > 0 and int(out["tris"]) == s.tris, "dsub/hood %s: it reports the triangles it drew (%d)" % [hood, s.tris])
	var a := _sink(["metal", "body"])
	ConnectorShapes.dsub_plug(a, "E", true, {"hood": "straight"})
	var b := _sink(["metal", "body"])
	ConnectorShapes.dsub_plug(b, "E", true, {"hood": "straight", "screws": true})
	_eq(b.tris - a.tris, 2 * (12 * 2 + 12 * 3), "dsub/screws: two knurled knobs (60 triangles each)")
	# A molded female: one plastic D (no metal shell), its holes at the given pitch.
	var m := _sink(["light", "cavity", "metal"])
	ConnectorShapes.dsub_plug(m, "E", false, {"molded": true, "pitch": 2.77, "row": 2.84, "hood": "none"})
	_eq(_verts(m, "metal").size(), 0, "dsub/molded: no metal shell")
	var want: Array[Vector2] = []
	for c: Vector2 in ConnectorShapes.dsub_contacts("E", 2.77, 2.84):
		want.append(Vector2(-c.x, c.y))
	_ok(_same_set(_middles(_verts(m, "cavity"), 30), want), "dsub/molded: nine holes 2.77 apart, the rows 2.84")


func _din() -> void:
	for layout: String in ConnectorShapes.DIN_LAYOUTS:
		var s := _sink(["pin", "core", "metal", "body", "cavity"])
		var out := ConnectorShapes.din_plug(s, layout)
		var spots := ConnectorShapes.din_spots(layout, true)
		var pins := _verts(s, "pin")
		_eq(pins.size() / 54, spots.size(), "din/%s: a pin per spot" % layout)
		_ok(_same_set(_middles(pins, 54), spots), "din/%s: the pins at din_spots(plug)" % layout)
		var key_up := false
		var key_down := false
		for p: Vector3 in _verts(s, "core"):
			if absf(p.x) <= 0.71 and absf(p.z - 8.0) > 0.1:
				key_up = key_up or p.y > 6.0
				key_down = key_down or p.y < -6.0
		_ok(key_up and not key_down, "din/%s: the key channel is on +Y" % layout)
		_ok(_zrange(_verts(s, "metal")).x >= -0.001, "din/%s: the skirt is ahead of the stop" % layout)
		_ok(_zrange(_verts(s, "body")).y <= 0.01, "din/%s: the body is behind it" % layout)
		_exits_back(out, "din/%s" % layout)
	var bx := _sink(["body", "metal", "pin", "core", "cavity"])
	var bo := ConnectorShapes.din_plug(bx, "262", {"body": "boxy", "body_size": [16.0, 14.0, 30.0, 2.0]})
	_ok((bo["size"] as Vector3).is_equal_approx(Vector3(16.0, 14.0, 30.0) * MM), "din/boxy: the size is the body's (%s)" % str(bo["size"]))


func _square() -> void:
	var s := _sink(["pin", "metal", "cavity", "body"])
	var out := ConnectorShapes.square_din_plug(s)
	var pins := _verts(s, "pin")
	_eq(pins.size() / 72, 5, "square/five pins")
	var want: Array[Vector2] = []
	for p: Vector2 in ConnectorShapes.SQUARE_DIN_PLUG_PINS:
		want.append(p)
	_ok(_same_set(_middles(pins, 72), want), "square/the pins where SQUARE_DIN_PLUG_PINS says (the middle one toward +Y)")
	var pz := _zrange(pins)
	_ok(absf(pz.x - 2.0) < 0.01 and absf(pz.y - 7.0) < 0.01, "square/the pins from the insert's face to 1 inside the mouth (%s)" % str(pz))
	# The groove's floor: metal at the top wall's middle pressed down by its depth.
	var top_y := (13.3 - 0.6) * 0.5
	var floor_y := top_y - float(ConnectorShapes.SQUARE_DIN_PLUG_GROOVE[1])
	var groove := false
	for p: Vector3 in _verts(s, "metal"):
		if absf(p.x) < 0.95 and absf(p.y - (floor_y - 0.3)) < 0.01 and p.z > 2.0:
			groove = true
	_ok(groove, "square/the groove is pressed into the top (+Y) wall")
	# The relief narrows from the hood to the cord.
	var near := 0.0
	var far := 0.0
	var end := (out["exit"] as Transform3D).origin.z / MM
	for p: Vector3 in _verts(s, "body"):
		var r := Vector2(p.x, p.y).length()
		if absf(p.z - (-14.0)) < 0.01 and r < 7.0:
			near = maxf(near, r)
		if absf(p.z - end) < 0.01:
			far = maxf(far, r)
	_ok(far > 0.0 and far < near, "square/the relief narrows toward the cord (%.2f at the hood, %.2f at the cord)" % [near, far])
	var body: AABB = out["body"]
	_ok(body.position.is_equal_approx(Vector3(-7.5, -7.5, -28.0) * MM) and body.size.is_equal_approx(Vector3(15.0, 15.0, 28.0) * MM),
		"square/the body's box is the hood and relief (%s)" % str(body))


func _modular() -> void:
	for n: int in [4, 6, 8]:
		var spec: Dictionary = ConnectorShapes.MODULAR_PLUGS[n]
		var roles := ["gold", "clear", "rubber"]
		for w: String in spec["wires"]:
			roles.append(w)
		var s := _sink(roles)
		ConnectorShapes.modular_plug(s, n)
		var gold := _verts(s, "gold")
		_eq(gold.size() / 30, n, "modular/%dP: a blade per contact" % n)
		var want: Array[Vector2] = []
		var p := float(spec["pitch"])
		for i in n:
			want.append(Vector2((float(i) - float(n - 1) * 0.5) * p, 0.0))
		var xs: Array[Vector2] = []
		var below := true
		for m: Vector2 in _middles(gold, 30):
			xs.append(Vector2(m.x, 0.0))
			below = below and m.y < 0.0
		_ok(_same_set(xs, want, 0.01), "modular/%dP: the blades %.3f apart" % [n, p])
		_ok(below, "modular/%dP: the blades on -Y" % n)
		var wires := 0
		for w: String in spec["wires"]:
			if not _verts(s, w).is_empty():
				wires += 1
		_eq(wires, n, "modular/%dP: a wire of its own colour per contact" % n)
		var top := -INF
		for v: Vector3 in _verts(s, "clear"):
			top = maxf(top, v.y)
		_ok(top > float(spec["h"]) * 0.5 + 4.0, "modular/%dP: the latch rises on +Y" % n)


func _edge() -> void:
	var s := _sink(["gold", "light", "body", "cavity", "core"])
	var out := ConnectorShapes.edge_plug(s, 31.5, 12, {"keys": [-4.0, 8.0]})
	var gold := _verts(s, "gold")
	_eq(gold.size() / 30, 6, "edge/12 ways: six contacts seen")
	var want: Array[Vector2] = []
	for i in 6:
		want.append(Vector2((float(i) - 2.5) * 3.96, -2.6))
	_ok(_same_set(_middles(gold, 30), want, 0.01), "edge/the contacts 3.96 apart under the slot")
	var lv := _verts(s, "light")
	for k: float in [-4.0, 8.0]:
		var found := false
		for v: Vector3 in lv:
			if absf(v.x - (k - 0.6)) < 0.001 and v.y < -4.0:
				found = true
		_ok(found, "edge/a key at x %.1f" % k)
	var size: Vector3 = out["size"]
	var stray := false
	for role: String in ["body", "cavity", "core", "light", "gold"]:
		for v: Vector3 in _verts(s, role):
			if absf(v.y) > size.y / MM * 0.5 + 0.5 or absf(v.x) > size.x / MM * 0.5 + 0.1:
				stray = true
	_ok(not stray, "edge/nothing drawn outside the head and rear")
	_exits_back(out, "edge")


func _presets() -> void:
	var rows := {
		"amiga_disk_plug": [Vector3(50.27, 16.0, 47.2), -47.2],
		"cbm_serial": [Vector3(18.5, 18.5, 50.0), -72.0],
		"cbm_cassette": [Vector3(35.0, 12.0, 63.0), -63.0],
		"amiga1000_keyboard_plug": [Vector3(7.62, 11.57, 9.92), -9.92],
	}
	for c: String in rows:
		var b := ConnectorShapes.plug_mesh(c)
		var want: Array = rows[c]
		_ok((b["size"] as Vector3).is_equal_approx(want[0] * MM), "presets/%s keeps its size (%s)" % [c, str(b["size"])])
		_ok(absf((b["exit"] as Transform3D).origin.z - float(want[1]) * MM) < 1e-6, "presets/%s keeps its exit" % c)
		_ok((b["mesh"] as Mesh).get_surface_count() > 0, "presets/%s has a mesh" % c)
	var a500 := ConnectorShapes.amiga_mouse_plug("a500")
	_ok(absf((a500["exit"] as Transform3D).origin.z - (-0.57 - 44.0 - 14.15) * MM) < 1e-6, "presets/the A500 mouse keeps its exit")
	var a1000 := ConnectorShapes.amiga_mouse_plug("a1000")
	var ex: Transform3D = a1000["exit"]
	_ok(ex.origin.x > 0.01 and ex.origin.y < -0.035 and (-ex.basis.z).y < -0.8, "presets/the A1000 mouse's cord leaves its neck down and outboard (%s)" % str(ex.origin))
	var c1351 := C1351Mouse.plug_shape()
	_ok(absf((c1351["exit"] as Transform3D).origin.z - (-33.65 * MM)) < 1e-6, "presets/the 1351 keeps its exit")
	for c: String in ["c128_power_plug", "amiga500_power_plug"]:
		var d := DcPlugShape.build(c, Vector3(0.016, 0.016, 0.045), Color.GRAY)
		var spec: Array = DcPlugShape.SQUARE_DINS[c]
		var depth := (float(spec[4]) + float(spec[5])) * MM
		_ok(absf((d["exit"] as Transform3D).origin.z + depth) < 1e-6, "presets/%s's exit at the relief's end" % c)
		_ok(absf((d["body"] as AABB).size.z - depth) < 1e-6, "presets/%s's body box is the hood and relief" % c)


func _jack() -> void:
	for row: Array in [["c64", "262"], ["c128", "262"], ["vic20", "240"]]:
		var port := (load("res://Scenes/Objects/cables/%s_av_port.tscn" % row[0]) as PackedScene).instantiate() as MultiAvPort
		add_child(port)
		await get_tree().process_frame
		_eq(port.jack_din_layout, str(row[1]), "jack/%s's socket is a %s DIN" % row)
		port.draw_jack(true)
		var mi := port.get_node_or_null("PanelJack/DinSocket") as MeshInstance3D
		_ok(mi != null and mi.is_visible_in_tree(), "jack/%s: the DIN is drawn" % row[0])
		var ring := port.get_node_or_null("PanelJack/Ring") as Node3D
		_ok(ring != null and not ring.visible, "jack/%s: the plain ring steps aside (kept, hidden)" % row[0])
		if mi == null:
			port.queue_free()
			continue
		var key_down := false
		var key_up := false
		var holes := 0
		for i in mi.mesh.get_surface_count():
			var v := mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array
			for p: Vector3 in v:
				var q := p / MM
				if absf(q.x) <= 1.01 and absf(q.y) > 5.55 and absf(q.y) < 6.96:
					key_down = key_down or q.y < 0.0
					key_up = key_up or q.y > 0.0
		_ok(key_down and not key_up, "jack/%s: the key rib on the port's -Y, the plug's key side once seated" % row[0])
		port.draw_jack(true)
		_eq(port.get_node("PanelJack").find_children("DinSocket", "", false, false).size(), 1, "jack/%s: drawn once however often it is turned on" % row[0])
		port.queue_free()
	await get_tree().process_frame
