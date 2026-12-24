## RetroSystemModelSinclair -- what the primitive ZX81 and ZX Spectrum share. Each is a
## subclass (RetroSystemModelZx81, RetroSystemModelZxSpectrum) at the sizes of RetroXR-models'
## sinclair/zx81/console and sinclair/zx-spectrum/console (params.py, README "Empties",
## exports/keymap.json; the GLB frame: meters, Y up from the table, +Z the front).
##
## The C64's wedge supplies how a computer with its keyboard in its case behaves. Shared here:
##
##   the case     lofted through cross-sections along the depth (_shell), its back and left
##                walls cut by their sockets' openings;
##   POWER        neither machine has a switch, nor has its supply: the real ones are on while
##                the plug is in. The game's POWER button is the raised name on the case
##                (`badge_at`), pressed half a millimeter;
##   TV           the UHF modulator's phono socket, taken as the picture's jack (the game has
##                no broadcast lead into a computer);
##   EAR          a cassette recorder's lead (`zx_ear`, UnitLead); MIC is drawn only;
##   9V DC        the supply's jack (DCInPort; PowerProfiles says which plug);
##   the edge     the mainboard's edge at the back, where a unit's socket slides on
##                (`edge_socket`, configure_unit_socket).
##
## The computer takes no medium itself: a tape goes in the recorder, a ROM cartridge in the
## Interface 2.
class_name RetroSystemModelSinclair
extends RetroSystemModelC64Wedge

const MM := 0.001
const PLASTIC := Color8(30, 31, 33)
const CAVITY := Color(0.012, 0.012, 0.012)
const LAMINATE := Color8(178, 172, 150)
const JACK := Color8(16, 16, 17)
const JACK_METAL := Color8(176, 174, 166)
const LEGEND_WHITE := Color8(214, 218, 220)
const EAR_CONNECTOR := "zx_ear"
## Two of a wall's faces closer than this in angle share a smoothed edge.
const SMOOTH_DEG := 40.0

# --- one machine's (mm, set in _init) ---------------------------------------------

var tv_at := Vector3.ZERO
var ear_at := Vector3.ZERO
var mic_at := Vector3.ZERO
var dc_at := Vector3.ZERO
var edge_at := Vector3.ZERO
## The way out of the case the sockets face: the back (-Z) or the left side (-X).
var jacks_out := Vector3.FORWARD
var tv_insulator := Color8(222, 218, 204)
## The expansion edge: the unit socket's id, its contacts a side, and the window [x0, x1, y0, y1].
var edge_socket := ""
var edge_ways := 28
var edge_key := 24
var edge_window: Array = []
## The raised name that is POWER: its middle on the case, the case's tilt there, its size.
var badge_at := Vector3.ZERO
var badge_tilt := 0.0
var badge_size := Vector3(86.0, 0.8, 12.0)
## A key's cap [width, depth, height, base's margin], mm, and how far it goes.
var cap_mm: Array = [13.5, 9.6, 3.5, 0.8]
## How far a cap's top is drawn over its row's point, mm.
var cap_lift := 0.0
var key_travel := 0.0015
var key_reach := 0.009
var key_color := Color8(112, 128, 142)
var key_ink := Color8(236, 238, 240)
var key_roughness := 0.7

var _badge: MeshInstance3D = null


func _init() -> void:
	case_color = PLASTIC
	port_anchors = []


## A cross-section at `z` (mm): [right half's points from the underside's edge up to the top's
## edge], (x, y); the left half is its mirror. Every section has as many points.
func half_section(_z: float) -> PackedVector2Array:
	return PackedVector2Array()


## The depths (mm, the back first) the case is drawn through.
func stations() -> Array[float]:
	return []


## Openings in the back wall, [x0, x1, y0, y1, depth] (mm).
func back_openings() -> Array:
	return []


## Openings in the left wall's section edge `left_edge`, [z0, z1, y0, y1, depth] (mm).
func left_openings() -> Array:
	return []


## Which of half_section's edges (from its point i to i + 1) the left openings are in.
var left_edge := -1


# --- the case -------------------------------------------------------------------

func ring_at(z: float) -> PackedVector2Array:
	var half := half_section(z)
	var ring := half.duplicate()
	for i in range(half.size() - 1, -1, -1):
		ring.append(Vector2(-half[i].x, half[i].y))
	return ring


func _build_case() -> void:
	var b := {}
	_shell(_st(b, case_color))
	_build_feet(_st(b, Color8(20, 20, 20)))
	_commit(b, "Case")


func _build_feet(_st_feet: SurfaceTool) -> void:
	pass


## The case: walls between the sections, smoothed across gentle edges, the two ends capped.
func _shell(st: SurfaceTool) -> void:
	var zs := stations()
	var rings: Array[PackedVector2Array] = []
	for z in zs:
		rings.append(ring_at(z))
	var n := rings[0].size()
	var at := func(i: int, j: int) -> Vector3:
		var p: Vector2 = rings[i][(j + n) % n]
		return Vector3(p.x, p.y, zs[i])
	var normal := func(i: int, j: int) -> Vector3:
		var j0 := (j + n) % n
		var d1: Vector3 = at.call(i + 1, j0 + 1) - at.call(i, j0)
		var d2: Vector3 = at.call(i + 1, j0) - at.call(i, j0 + 1)
		var out := d2.cross(d1).normalized()
		var mid: Vector3 = (at.call(i, j0) + at.call(i, j0 + 1)) * 0.5
		return -out if out.dot(mid - Vector3(0.0, 12.0, mid.z)) < 0.0 else out
	var smooth := cos(deg_to_rad(SMOOTH_DEG))
	var left := n - 2 - left_edge
	for i in zs.size() - 1:
		for j in n:
			var face_n: Vector3 = normal.call(i, j)
			if left_edge >= 0 and j == left and not left_openings().is_empty():
				_left_wall(st, at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1), face_n)
				continue
			var corners: Array = []
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var sum := Vector3.ZERO
				for di: int in [i + c.x - 1, i + c.x]:
					for dj: int in [j + c.y - 1, j + c.y]:
						if di < 0 or di >= zs.size() - 1:
							continue
						var other: Vector3 = normal.call(di, dj)
						if other.dot(face_n) > smooth:
							sum += other
				corners.append([at.call(i + c.x, j + c.y), sum.normalized() if sum.length() > 0.01 else face_n])
			for t: Array in [[0, 1, 2], [0, 2, 3]]:
				_tri_smooth(st, corners[t[0]], corners[t[1]], corners[t[2]], face_n)
	var holes: Array = []
	for o: Array in back_openings():
		holes.append([Vector2(o[0], o[2]), Vector2(o[1], o[3])])
	_end_cap(st, rings[0], zs[0], Vector3.FORWARD, holes)
	_end_cap(st, rings[zs.size() - 1], zs[zs.size() - 1], Vector3.BACK, [])


## One triangle of [point (mm), normal] corners, wound to face `facing`.
static func _tri_smooth(st: SurfaceTool, a: Array, b: Array, c: Array, facing: Vector3) -> void:
	var ab: Vector3 = b[0] - a[0]
	var ac: Vector3 = c[0] - a[0]
	if ab.cross(ac).length() < 1e-5:
		return
	if ab.cross(ac).dot(facing) > 0.0:
		var t := b
		b = c
		c = t
	for corner: Array in [a, b, c]:
		st.set_normal(corner[1])
		st.add_vertex((corner[0] as Vector3) * MM)


static func _end_cap(st: SurfaceTool, ring: PackedVector2Array, z: float, n: Vector3, holes: Array) -> void:
	for piece: PackedVector2Array in _cut_holes([ring], holes):
		_flat_piece(st, piece, func(q: Vector2) -> Vector3: return Vector3(q.x, q.y, z), n)


## A polygon in a wall's own two coordinates, put in place by `lift`.
static func _flat_piece(st: SurfaceTool, piece: PackedVector2Array, lift: Callable, n: Vector3) -> void:
	var idx := Geometry2D.triangulate_polygon(piece)
	for t in range(0, idx.size(), 3):
		_tri_smooth(st, [lift.call(piece[idx[t]]), n], [lift.call(piece[idx[t + 1]]), n], [lift.call(piece[idx[t + 2]]), n], n)


## One panel of the left wall (its corners low and high at both depths), less its openings.
func _left_wall(st: SurfaceTool, top0: Vector3, top1: Vector3, low1: Vector3, low0: Vector3, n: Vector3) -> void:
	var holes: Array = []
	for o: Array in left_openings():
		holes.append([Vector2(o[0], o[2]), Vector2(o[1], o[3])])
	var poly := PackedVector2Array([Vector2(low0.z, low0.y), Vector2(low1.z, low1.y), Vector2(top1.z, top1.y), Vector2(top0.z, top0.y)])
	var lift := func(q: Vector2) -> Vector3:
		var t := (q.x - low0.z) / (low1.z - low0.z)
		var low := low0.lerp(low1, t)
		var high := top0.lerp(top1, t)
		return Vector3(lerpf(low.x, high.x, (q.y - low.y) / (high.y - low.y)), q.y, q.x)
	for piece: PackedVector2Array in _cut_holes([poly], holes):
		_flat_piece(st, piece, lift, n)


## The x of the left wall at (z, y), mm.
func left_wall_x(z: float, y: float) -> float:
	var half := half_section(z)
	var a := half[left_edge]
	var c := half[left_edge + 1]
	return -lerpf(a.x, c.x, (y - a.y) / (c.y - a.y))


# --- the details ------------------------------------------------------------------

## A socket's frame looking out of the case the jacks' way.
func out_frame(at: Vector3) -> Transform3D:
	if jacks_out == Vector3.FORWARD:
		return _rear_frame(at)
	return Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), at)


func _build_details() -> void:
	var b := {}
	for key: Color in [case_color, CAVITY, JACK, JACK_METAL, LAMINATE, tv_insulator]:
		_st(b, key)
	_build_sockets(b)
	_build_edge(b)
	_build_extras(b)
	_commit(b, "Details", {JACK_METAL.to_html(): 0.35, JACK.to_html(): 0.4})
	_build_badge()
	_build_markers()


## What one machine has beside the shared parts.
func _build_extras(_b: Dictionary) -> void:
	pass


func _roles(insulator := JACK) -> Dictionary:
	return {"metal": JACK_METAL, "core": JACK, "insulator": insulator, "cavity": CAVITY, "shell": case_color}


## A rectangular opening's walls in the case's plastic and its dark floor.
func _pocket(b: Dictionary, frame: Transform3D, w: float, h: float, depth: float) -> void:
	var s := _connector_sink(b, frame, _roles())
	var rect := ConnectorShapes.rrect(w, h, 0.0, 0)
	ConnectorShapes.walls(s, "shell", rect, -depth, 0.0, true)
	ConnectorShapes.face(s, "cavity", rect, -depth)


## A 3.5 mm jack: its round body to the opening's floor, `depth` behind, and its dark bore.
func _mini_jack(b: Dictionary, at: Vector3, depth: float) -> void:
	var s := _connector_sink(b, out_frame(at * MM), _roles())
	ConnectorShapes.walls(s, "core", ConnectorShapes.circle(4.0, 16), -depth, 0.0)
	ConnectorShapes.band(s, "core", ConnectorShapes.circle(4.0, 16), ConnectorShapes.circle(2.6, 16), 0.0)
	ConnectorShapes.band(s, "metal", ConnectorShapes.circle(2.6, 16), ConnectorShapes.circle(1.8, 16), -0.1)
	ConnectorShapes.dot(s, "cavity", Vector2.ZERO, 1.8, -0.2, 16)


func _build_sockets(_b: Dictionary) -> void:
	pass


## The mainboard's edge in its window: pale laminate, a dark contact every 2.54 on both faces,
## one position cut away as the key.
func _build_edge(b: Dictionary) -> void:
	var x0 := float(edge_window[0])
	var x1 := float(edge_window[1])
	var y0 := float(edge_window[2])
	var y1 := float(edge_window[3])
	var back := stations()[0]
	var deep := 24.0
	_pocket(b, _rear_frame(Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, back) * MM), x1 - x0, y1 - y0, deep)
	var board := _st(b, LAMINATE)
	var pads := _st(b, Color8(92, 92, 90))
	var half := float(edge_ways) * 1.27 + 1.0
	var tip := edge_at.z - 1.5
	var key_x := edge_at.x + (float(edge_key) - float(edge_ways - 1) * 0.5) * 2.54
	for part: Vector2 in [Vector2(edge_at.x - half, key_x - 0.8), Vector2(key_x + 0.8, edge_at.x + half)]:
		_box(board, Vector3(part.x, edge_at.y - 0.8, tip) * MM, Vector3(part.y, edge_at.y + 0.8, back + deep - 0.1) * MM, ["+z"])
	for i in edge_ways:
		if i == edge_key:
			continue
		var x := edge_at.x + (float(i) - float(edge_ways - 1) * 0.5) * 2.54
		_box(pads, Vector3(x - 0.82, edge_at.y - 0.86, tip + 0.4) * MM, Vector3(x + 0.82, edge_at.y + 0.86, tip + 9.0) * MM)


## The name on the case, on a plate of the case's plastic: the POWER button's cap.
func _build_badge() -> void:
	_badge = MeshInstance3D.new()
	_badge.name = "PowerBadge"
	var slab := BoxMesh.new()
	slab.size = badge_size * MM
	_badge.mesh = slab
	_badge.set_surface_override_material(0, _mat(Color8(40, 41, 44), 0.42))
	add_child(_badge)
	_badge.transform = Transform3D(Basis(Vector3.RIGHT, badge_tilt), badge_at * MM)
	var word := _label(badge_text, minf(badge_size.z, badge_size.x * 0.92 / (0.62 * float(badge_text.length()))) * MM, badge_ink)
	word.name = "Badge"
	_badge.add_child(word)
	word.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, badge_size.y * 0.5 + 0.1, 0.0) * MM)


func _build_markers() -> void:
	# Each one's +Z is the way a plug goes in.
	var into := Basis.IDENTITY if jacks_out == Vector3.FORWARD else Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT)
	for pair: Array in [["TVAnchor", tv_at], ["EarAnchor", ear_at], ["MicAnchor", mic_at], ["PowerAnchor", dc_at], ["DCInPort", dc_at]]:
		var m := Marker3D.new()
		m.name = str(pair[0])
		add_child(m)
		m.transform = Transform3D(into, (pair[1] as Vector3) * MM)
		if m.name == &"DCInPort":
			m.set_meta(&"out", jacks_out)
	var edge := Marker3D.new()
	edge.name = "ExpansionAnchor"
	add_child(edge)
	edge.position = edge_at * MM


# --- the keyboard -------------------------------------------------------------------

func press() -> Vector3:
	return press_dir.normalized() * key_travel


## A cap `w` wide (mm), its top's middle at its origin.
func _sinclair_cap(w: float) -> ArrayMesh:
	var top := Vector2(w, float(cap_mm[1])) * 0.5 * MM
	var base := top + Vector2.ONE * float(cap_mm[3]) * 0.5 * MM
	var h := float(cap_mm[2]) * MM
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var signs := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var t: Array[Vector3] = []
	var f: Array[Vector3] = []
	for s: Vector2 in signs:
		t.append(Vector3(top.x * s.x, 0.0, top.y * s.y))
		f.append(Vector3(base.x * s.x, -h, base.y * s.y))
	_quad(st, t[0], t[1], t[2], t[3], Vector3.UP)
	for i in 4:
		var j := (i + 1) % 4
		var out := (t[i] + t[j]) * Vector3(1, 0, 1)
		var n := (t[j] - t[i]).cross(f[i] - t[i]).normalized()
		_quad(st, t[i], t[j], f[j], f[i], n if n.dot(out) > 0.0 else -n)
	return st.commit()


## The caps, each its own node (Key_<name>). A row's fifth field is the cap's width in mm.
func _build_keyboard() -> void:
	var holder := Node3D.new()
	holder.name = "Keys"
	add_child(holder)
	var basis := cap_basis()
	var meshes := {}
	for row: Array in keys:
		var w := float(row[4])
		if not meshes.has(w):
			meshes[w] = _sinclair_cap(w)
		var cap := MeshInstance3D.new()
		cap.name = "Key_%s" % str(row[0])
		cap.mesh = meshes[w]
		cap.material_override = _mat(key_color, key_roughness)
		holder.add_child(cap)
		cap.transform = Transform3D(basis, (row[3] as Vector3) + basis.y * cap_lift * MM)
		var text := str(row[1])
		var longest := 0
		for line in text.split("\n"):
			longest = maxi(longest, line.length())
		var lines := text.split("\n").size()
		var l := _label(text, minf(0.0042, minf(float(cap_mm[1]) * MM * 0.86 / float(lines), w * MM * 0.9 / (0.62 * float(longest)))), key_ink)
		l.name = "Legend"
		cap.add_child(l)
		l.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 0.00012, 0.0))
		var code := int(row[2])
		_caps[code] = [cap, cap.position]
		_add_key(cap, code, 1.0)
		var key: VRButton = _keys[_keys.size() - 1]
		key.trigger_radius = key_reach
		var col := key.get_node("CollisionShape3D") as CollisionShape3D
		(col.shape as BoxShape3D).size = Vector3(w * MM, 0.004, float(cap_mm[1]) * MM)
		col.position = Vector3(0.0, -0.002, 0.0)
	print("[%s] keyboard: %d keys wired" % [log_tag, _caps.size()])


# --- hookups ----------------------------------------------------------------------

func accepted_media_kinds() -> Array:
	return ["none"]


func get_controller_port_count() -> int:
	return 0


func has_controller_sockets() -> bool:
	return false


## The name on the case is POWER (the class comment); there is no RESET and nothing to eject.
func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	for btn: VRButton in [reset_btn, eject_btn]:
		if btn != null:
			btn.set_active(false)
	if power_btn != null and _badge != null:
		power_btn.depress_depth = 0.0005
		power_btn.set_latched_pressed(false)
		power_btn.transform = _badge.transform
		power_btn.set_button_mesh(_badge)
		power_btn.depress_axis = _badge.basis * Vector3.DOWN
		var col := power_btn.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if col != null and col.shape is BoxShape3D:
			var box := BoxShape3D.new()
			box.size = Vector3(badge_size.x, 6.0, badge_size.z) * MM
			col.shape = box
			col.position = Vector3.ZERO
	for btn: VRButton in [power_btn, reset_btn, eject_btn]:
		if btn == null:
			continue
		var lbl := btn.get_node_or_null("ButtonLabel") as Label3D
		if lbl != null:
			lbl.hide()


## Neither machine has a power light.
func on_power_on() -> void:
	pass


func on_power_off() -> void:
	_release_all_keys()


func has_lead_socket(connector: String) -> bool:
	return connector == EAR_CONNECTOR


func configure_lead_socket(connector: String, socket: Node3D, index := 0, count := 1) -> void:
	var anchor := get_node_or_null("EarAnchor") as Node3D
	if connector != EAR_CONNECTOR or anchor == null:
		super(connector, socket, index, count)
		return
	place_lead_socket_at(socket, anchor)


func has_unit_socket(socket_id: String) -> bool:
	return socket_id == edge_socket


## Where a unit whose edge connector's mouth is `plug` and whose box spans `lo`..`hi` (mm, its
## own GLB frame) has the middle of its underside, on this machine's edge.
func edge_foot(plug: Vector3, lo: Vector3, hi: Vector3) -> Vector3:
	return edge_at - plug + Vector3((lo.x + hi.x) * 0.5, lo.y, (lo.z + hi.z) * 0.5)


## The unit that goes on the edge: [plug, lo, hi] for edge_foot.
func edge_unit() -> Array:
	return []


func configure_unit_socket(socket_id: String, socket: Node3D) -> void:
	var zone := socket as XRToolsSnapZone
	if zone == null or socket_id != edge_socket:
		super(socket_id, socket)
		return
	var unit := edge_unit()
	var xf := Transform3D(Basis.IDENTITY, edge_foot(unit[0], unit[1], unit[2]) * MM)
	var host := zone.get_parent() as Node3D
	if host != null and is_inside_tree() and host.is_inside_tree():
		xf = host.global_transform.affine_inverse() * global_transform * xf
	zone.transform = xf
	zone.grab_distance = 0.08
	for part: String in ["ConnectorPlate", "ConnectorPins"]:
		var n := zone.get_node_or_null(part) as Node3D
		if n != null:
			n.visible = false
	print("[%s] %s socket at %s" % [log_tag, socket_id, zone.position])


func configure_controller_ports(port_zones: Array) -> void:
	hide_port_placeholders(port_zones)


func configure_cartridge_slot(slot: Node3D) -> void:
	var visual := slot.get_node_or_null("SlotVisual") as MeshInstance3D
	if visual != null:
		visual.hide()


func av_port_channels() -> Array:
	return [RcaPort.Channel.VIDEO]


func av_ports_are_multi_way() -> bool:
	return false


## At the TV socket's tip: its +Z out of the case, its +Y down (a plug's grab point turns it).
func configure_av_ports(ports: Array) -> void:
	for port: Node3D in ports:
		port.position = tv_at * MM
		port.basis = Basis(Vector3.RIGHT, PI) if jacks_out == Vector3.FORWARD else Basis(Vector3.FORWARD, Vector3.DOWN, Vector3.LEFT)
		if "show_jack" in port:
			port.set("show_jack", false)


func configure_cable_attach(attach_point: Node3D) -> void:
	attach_point.position = tv_at * MM
	var v := attach_point.get_node_or_null("PortVisual") as MeshInstance3D
	if v != null:
		v.visible = false


# --- placement ----------------------------------------------------------------------

## The boxes under the keys in front and over the whole back behind them, [front, back].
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
		var back := CollisionShape3D.new()
		back.name = "RearBandShape3D"
		var shape := BoxShape3D.new()
		shape.size = boxes[1].size * MM
		back.shape = shape
		body.add_child(back)
		back.position = boxes[1].get_center() * MM
