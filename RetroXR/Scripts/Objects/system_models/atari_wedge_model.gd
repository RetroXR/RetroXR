## RetroSystemModelAtariWedge -- what the primitive Atari 800XL and Atari 520ST share. Each is a
## subclass (RetroSystemModelAtari800XL, RetroSystemModelAtari520ST) at the sizes of
## RetroXR-models' atari/800xl/console and atari/520st/console (params.py, README "Empties"; the
## GLB frame: meters, Y up from the table, +Z the front, the middle of the plan at x 0).
##
## The C64's wedge supplies how a computer with its keyboard in its case behaves. Shared here:
##
##   the case     side profiles drawn out across the width (_solid), every opening a box cut out
##                of them (`cuts`); an end can lean (_side);
##   the keys     a table in millimeters (`rows`), each key with its own look and travel;
##   POWER        a rocker on the back, its upper half in for ON;
##   the ports    two DE-9s in the right end, a plug going in along -X, wide side up;
##   the units    the 800XL's SIO bus and the 520ST's Floppy Disk port, on the back
##                (configure_lead_socket, `lead_at`).
##
## Each row yields to a mod's own model of the computer.
class_name RetroSystemModelAtariWedge
extends RetroSystemModelC64Wedge

const MM := 0.001
const PORT_BLACK := Color8(24, 24, 25)
const PORT_METAL := Color8(192, 190, 184)
const CAVITY := Color(0.012, 0.012, 0.012)

## A key row: [node name, legend, RETROK code, the middle of its top (mm), width, depth (mm), look].
const LOOK_KEY := 0
const LOOK_SPECIAL := 1

# --- one machine's (mm, set in _init) ---------------------------------------------

var rows: Array = []
## How much smaller a cap's top is than its base, and how far the cap reaches down.
var cap_top_in := Vector2(4.65, 4.35)
var cap_h := 9.0
var key_travel := 3.5
var special_travel := 1.5
var key_color := Color8(50, 47, 44)
var key_ink := Color8(232, 224, 204)
var special_color := Color8(196, 194, 188)
var special_ink := Color8(40, 40, 40)
## Openings cut out of the case: [x0, x1, f0, f1, y0, y1], f behind the front.
var cuts: Array = []
## Connector -> the marker its plug goes to.
var lead_at: Dictionary = {}
var rocker_throw := 7.0

## RETROK codes held -> what the core was sent for each (core_key_code), so a release lets go of
## the same one.
var _sent: Dictionary = {}


func _init() -> void:
	case_color = Color8(200, 196, 184)


# --- the case -------------------------------------------------------------------

## A side profile (f behind the front, y over the table) drawn out across x0..x1, less every
## opening that reaches into it.
func _solid(st: SurfaceTool, profile: PackedVector2Array, x0: float, x1: float, with_cuts := true) -> void:
	var xs: Array[float] = [x0, x1]
	if with_cuts:
		for c: Array in cuts:
			for x: float in [float(c[0]), float(c[1])]:
				if x > x0 and x < x1:
					xs.append(x)
	xs.sort()
	for i in xs.size() - 1:
		if xs[i + 1] - xs[i] < 1e-4:
			continue
		var mid := (xs[i] + xs[i + 1]) * 0.5
		for piece: PackedVector2Array in _cut_holes([profile], _holes_at(mid) if with_cuts else []):
			var pts: Array[Vector2] = []
			for p in piece:
				pts.append(p * MM)
			_prism(st, pts, xs[i] * MM, xs[i + 1] * MM)


## The openings over x, as [lo, hi] corners in (f, y).
func _holes_at(x: float) -> Array:
	var out: Array = []
	for c: Array in cuts:
		if x > float(c[0]) and x < float(c[1]):
			out.append([Vector2(c[2], c[4]), Vector2(c[3], c[5])])
	return out


## An end whose face leans: the profile from x0 out to `outline` (Vector2(y, x), y rising), on the
## `side` (1 right, -1 left), with `holes` ([lo, hi] in (f, y)) through it down to x0.
func _side(st: SurfaceTool, side: float, profile: PackedVector2Array, x0: float, outline: Array[Vector2], holes := []) -> void:
	for i in outline.size() - 1:
		var a := outline[i]
		var b := outline[i + 1]
		var strip := PackedVector2Array([Vector2(-1000.0, a.x), Vector2(1000.0, a.x), Vector2(1000.0, b.x), Vector2(-1000.0, b.x)])
		var x_at := func(y: float) -> float: return lerpf(a.y, b.y, (y - a.x) / (b.x - a.x))
		var n := Vector3(side, -(b.y - a.y) / (b.x - a.x), 0.0).normalized()
		for band: PackedVector2Array in Geometry2D.intersect_polygons(profile, strip):
			for piece: PackedVector2Array in _cut_holes([band], holes):
				var out: Array[Vector3] = []
				for p in piece:
					out.append(Vector3(side * float(x_at.call(p.y)) * MM, p.y * MM, hd - p.x * MM))
				var idx := Geometry2D.triangulate_polygon(piece)
				for t in range(0, idx.size(), 3):
					_tri(st, out[idx[t]], out[idx[t + 1]], out[idx[t + 2]], n)
				var ccw := not Geometry2D.is_polygon_clockwise(piece)
				for j in piece.size():
					var k := (j + 1) % piece.size()
					var d := piece[k] - piece[j]
					if d.length() < 1e-5:
						continue
					# Outward in (f, y); f runs to -Z.
					var o := Vector2(d.y, -d.x).normalized() * (1.0 if ccw else -1.0)
					var root_j := Vector3(side * x0 * MM, out[j].y, out[j].z)
					var root_k := Vector3(side * x0 * MM, out[k].y, out[k].z)
					_quad(st, root_j, root_k, out[k], out[j], Vector3(0.0, o.y, -o.x))


## A thin plate lying on a slope: its middle (mm), its size across, thick and along, the tilt.
func _plate(st: SurfaceTool, at: Vector3, size: Vector3, tilt: Basis) -> void:
	_box_turned(st, at * MM, size * MM, tilt)


func _port_roles() -> Dictionary:
	return {"metal": PORT_METAL, "core": PORT_BLACK, "cavity": CAVITY, "insulator": PORT_BLACK}


## A round DIN in the back, its mouth at `at` (mm) and its opening's floor at `floor_z`.
func _back_din(b: Dictionary, at: Vector3, floor_z: float, layout: String) -> void:
	_pocket_din(b, _port_roles(), at * MM, floor_z * MM, layout)


## The right end's two DE-9s, each on its flange 6 in from its mouth.
func _build_de9s(b: Dictionary) -> void:
	for at: Vector3 in port_anchors:
		ConnectorShapes.dsub_socket(_connector_sink(b, _right_frame(at), _port_roles()), "E", true, -6.0, false)


## The rocker on the back: a mesh of its own, POWER's cap.
func _build_rocker(at: Vector3, size: Vector2) -> void:
	_rocker = MeshInstance3D.new()
	_rocker.name = "PowerSwitch"
	var cap := BoxMesh.new()
	cap.size = Vector3(size.x, size.y, 4.0) * MM
	_rocker.mesh = cap
	_rocker.set_surface_override_material(0, _mat(PORT_BLACK, 0.4))
	add_child(_rocker)
	_rocker.position = at * MM


## The empties, each with its +Z the way a plug goes in; DCInPort is where the supply's goes.
func _build_markers(places: Dictionary) -> void:
	for key: String in places:
		var m := Marker3D.new()
		m.name = key
		add_child(m)
		m.position = (places[key] as Vector3) * MM
	var dc := Marker3D.new()
	dc.name = "DCInPort"
	dc.set_meta(&"out", Vector3.FORWARD)
	add_child(dc)
	dc.position = power_anchor


func _build_lamp(mesh: Mesh, at: Transform3D, up: Vector3) -> void:
	var lens := MeshInstance3D.new()
	lens.name = "PowerLed"
	lens.mesh = mesh
	lens.set_surface_override_material(0, _mat(Color8(66, 8, 12), 0.2))
	add_child(lens)
	lens.transform = at
	_power_light_mesh = lens
	prep_power_light(LED_COLOR, LED_GLOW_COLOR, led_glow_energy(), led_lit)
	lift_power_glow(up)


# --- the keyboard -------------------------------------------------------------------

func press() -> Vector3:
	return press_dir.normalized() * key_travel * MM


func is_special(row: Array) -> bool:
	return int(row[6]) == LOOK_SPECIAL


func press_of(code: int) -> Vector3:
	return special_press() if _special.has(code) else press()


## What the console keys (800XL) or the function keys (520ST) give.
func special_press() -> Vector3:
	return press_dir.normalized() * special_travel * MM


var _special: Dictionary = {}


## A cap's frame, by its row.
func cap_frame(_row: Array) -> Basis:
	return cap_basis()


func cap_mesh_of(row: Array) -> Mesh:
	return _cap_block(Vector2(row[4], row[5]), cap_top_in, cap_h)


## A tapered block (mm), its top's middle at its origin, hanging down its -Y.
static func _cap_block(base: Vector2, top_in: Vector2, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := (base - top_in) * 0.5
	var t: Array[Vector3] = []
	var f: Array[Vector3] = []
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		t.append(Vector3(top.x * s.x, 0.0, top.y * s.y) * MM)
		f.append(Vector3(base.x * 0.5 * s.x, -height, base.y * 0.5 * s.y) * MM)
	_block_faces(st, t, f)
	return st.commit()


static func _block_faces(st: SurfaceTool, t: Array[Vector3], f: Array[Vector3]) -> void:
	_quad(st, t[0], t[1], t[2], t[3], Vector3.UP)
	for i in 4:
		var j := (i + 1) % 4
		var n := (t[j] - t[i]).cross(f[i] - t[i]).normalized()
		_quad(st, t[i], t[j], f[j], f[i], n if n.dot((t[i] + t[j]) * Vector3(1, 0, 1)) > 0.0 else -n)


## The caps, each its own node (Key_<name>, Console<name>), with a game button on it.
func _build_keyboard() -> void:
	var holder := Node3D.new()
	holder.name = "Keys"
	add_child(holder)
	var meshes := {}
	for row: Array in rows:
		var special := is_special(row)
		var mesh_key := str([row[4], row[5], row[6], row[0] if not special and str(row[0]) == "Return" else ""])
		if not meshes.has(mesh_key):
			meshes[mesh_key] = cap_mesh_of(row)
		var cap := MeshInstance3D.new()
		cap.name = "Key_%s" % str(row[0])
		cap.mesh = meshes[mesh_key]
		cap.material_override = _mat(special_color if special else key_color, 0.5, special_metal() if special else 0.0)
		holder.add_child(cap)
		cap.transform = Transform3D(cap_frame(row), (row[3] as Vector3) * MM)
		_build_legend(cap, row)
		var code := int(row[2])
		if special:
			_special[code] = true
		_caps[code] = [cap, cap.position]
		_add_key(cap, code, 1.0)
		var key: VRButton = _keys[_keys.size() - 1]
		var col := key.get_node("CollisionShape3D") as CollisionShape3D
		(col.shape as BoxShape3D).size = Vector3(float(row[4]) - 2.0, 6.0, float(row[5]) - 2.0) * MM
	print("[%s] keyboard: %d keys wired" % [log_tag, _caps.size()])


func special_metal() -> float:
	return 0.0


## The legend on a cap's top, as large as the top lets it be, 3.6 mm a line at most.
func _build_legend(cap: Node3D, row: Array) -> void:
	var text := str(row[1])
	if text.is_empty():
		return
	var lines := text.split("\n")
	var longest := 1
	for line in lines:
		longest = maxi(longest, line.length())
	var top := Vector2(row[4], minf(float(row[5]), 18.0)) - cap_top_in
	var h := minf(3.6, minf(top.y * 0.85 / float(lines.size()), top.x * 0.9 / (0.62 * float(longest))))
	var l := _label(text, h * MM, special_ink if is_special(row) else key_ink)
	l.name = "Legend"
	cap.add_child(l)
	l.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 0.0002, 0.0) + legend_offset(row) * MM)


func legend_offset(_row: Array) -> Vector3:
	return Vector3.ZERO


# --- the keys at the core -----------------------------------------------------------

## Whether `retrok` is held at the machine now, from any keyboard.
func is_key_held(retrok: int) -> bool:
	return _sent.has(retrok)


## What the core reads for a key typed as `retrok` while the others in `_sent` are held.
func translate_key(retrok: int) -> int:
	return retrok


func core_key_code(retrok: int, down: bool) -> int:
	if down:
		if not _sent.has(retrok):
			_sent[retrok] = translate_key(retrok)
		var others := _sent.duplicate()
		others.erase(retrok)
		return -1 if others.values().has(_sent[retrok]) else int(_sent[retrok])
	var sent := int(_sent.get(retrok, translate_key(retrok)))
	_sent.erase(retrok)
	return -1 if _sent.values().has(sent) else sent


func on_power_off() -> void:
	super()
	_sent.clear()


# --- hookups ----------------------------------------------------------------------

## POWER is the rocker on the back; a machine with a RESET button places it (configure_reset).
func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	if eject_btn != null:
		eject_btn.set_active(false)
	if reset_btn != null:
		configure_reset(reset_btn)
	if _rocker != null:
		build_power_rocker(power_btn, _rocker, Vector3.FORWARD, Vector3.UP, rocker_throw, 0.0)
	for btn: VRButton in [power_btn, reset_btn, eject_btn]:
		if btn == null:
			continue
		var lbl := btn.get_node_or_null("ButtonLabel") as Label3D
		if lbl != null:
			lbl.hide()


func configure_reset(reset_btn: VRButton) -> void:
	reset_btn.set_active(false)


func has_lead_socket(connector: String) -> bool:
	return lead_at.has(connector)


func configure_lead_socket(connector: String, socket: Node3D, index := 0, count := 1) -> void:
	var anchor := get_node_or_null(str(lead_at.get(connector, "-"))) as Node3D
	if anchor == null:
		super(connector, socket, index, count)
		return
	place_lead_socket_at(socket, anchor)


# --- placement ----------------------------------------------------------------------

## The boxes under the keys in front and over the whole back behind them, [front, back] (mm), and any more it takes.
func body_boxes() -> Array[AABB]:
	return []


func configure_collision(host: Node3D) -> void:
	var boxes := body_boxes()
	for path in ["CollisionShape3D", "PointerArea/CollisionShape3D"]:
		var col := host.get_node_or_null(path) as CollisionShape3D
		if col == null or not (col.shape is BoxShape3D):
			continue
		col.shape = col.shape.duplicate()
		(col.shape as BoxShape3D).size = boxes[0].size * MM
		col.position = boxes[0].get_center() * MM
		var body := col.get_parent()
		if body == null or body.has_node("RearBandShape3D"):
			continue
		for i in range(1, boxes.size()):
			var back := CollisionShape3D.new()
			back.name = "RearBandShape3D" if i == 1 else "BandShape3D%d" % i
			var shape := BoxShape3D.new()
			shape.size = boxes[i].size * MM
			back.shape = shape
			body.add_child(back)
			back.position = boxes[i].get_center() * MM
