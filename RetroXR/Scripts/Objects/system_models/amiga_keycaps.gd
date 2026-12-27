## AmigaKeycaps -- the caps of the Amiga's keyboards, built: the Amiga 500's in its case
## (RetroSystemModelAmiga500) and the Amiga 1000's on its lead (Amiga1000KeyboardBody,
## UnitKeyboard), at the sizes of RetroXR-models' commodore/amiga500/console and
## commodore/amiga1000/keyboard (exports/keymap.json there; params.py `keys`).
##
## A key table row is [node suffix, legend, RETROK code, the middle of its top (m, the
## item's GLB frame), width in key units, depth in key units, gray (the darker caps:
## the function row, the modifiers), led (CAPS LOCK's lamp)]. Its cap is Key_<suffix>
## on the empty Key_<suffix>Pivot at that point, as the GLB's are. RETURN is an L on
## both keyboards: its table width is the L's lower row and RETURN_UPPER_U its upper
## row, right-aligned (the ] key stands left of it there).
##
## RETROK codes are the keys PUAE maps to each Amiga key (libretro-uae's keyboard map, the
## Amiga key under the PC key at its place): ` 1..0 - = \ along the top row, HELP on
## RETROK_HELP (277), the keypad's ( ) / * on 278, 279, 267, 268, the two Amiga keys on
## the Super keys (311 left, 312 right), the two ALTs on 308/307.
class_name AmigaKeycaps
extends RefCounted

## One key unit, and a cap's base for one unit (the rest is the gap between caps).
const PITCH := 0.01905
const BASE := 0.018
## How much smaller the cap's top is than its base, across and along, and how far the
## cap reaches down from its top (below the plate is never seen).
const TOP_IN := Vector2(0.0056, 0.0052)
const HEIGHT := 0.0105
## RETURN's upper row in key units (right-aligned over the lower one), per keyboard.
const RETURN_UPPER_U := {"a500": 1.44, "a1000": 1.25, "a1200": 1.5}
## CAPS LOCK's RETROK: PUAE toggles it on each press (a tap), so its cap stays down or
## comes up on the core's word that it went down.
const CAPS_LOCK := 301

const LEGEND_DARK := Color(0.16, 0.15, 0.14)
const CAPS_LED_OFF := Color8(60, 92, 48)
const CAPS_LED_ON := Color(0.35, 1.0, 0.25)

static var _mats: Dictionary = {}


## A cap's frame for a keyboard pressed along `press_dir`: its local -Y is the press.
static func cap_basis(press_dir: Vector3) -> Basis:
	var up := -press_dir.normalized()
	var z := Vector3.RIGHT.cross(up).normalized()
	return Basis(Vector3.RIGHT, up, z)


## The footprint of a cap's base, (across, along), for `width_u` x `depth_u` units.
static func base_size(width_u: float, depth_u: float) -> Vector2:
	return Vector2(width_u * PITCH - (PITCH - BASE), depth_u * PITCH - (PITCH - BASE))


## A cap `width_u` x `depth_u` key units, its top's middle at its origin, hanging down its
## -Y. With `upper_u` > 0 it is an L (RETURN): the far half (-Z, the row behind) only
## `upper_u` wide, against the right edge.
static func cap_mesh(width_u: float, depth_u: float, upper_u := 0.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if upper_u <= 0.0:
		_frustum(st, Vector2.ZERO, base_size(width_u, depth_u))
	else:
		_l_cap(st, width_u, depth_u, upper_u)
	return st.commit()


## RETURN's inverted L as ONE cap (commodore/common/keycaps.py: an orthogonal outline, its
## top that outline inset by TOP_IN, the inner corner filleted): the lower row `width_u`
## wide at the front (+Z), the upper `upper_u` wide against the right edge reaching the row
## behind (wider than the lower one on the PC-9800's keyboard); its footprint is the two caps it replaces, the gap between them closed.
static func _l_cap(st: SurfaceTool, width_u: float, depth_u: float, upper_u: float) -> void:
	var base := _l_outline(width_u, depth_u, upper_u, Vector2.ZERO)
	var top := _l_outline(width_u, depth_u, upper_u, TOP_IN * 0.5)
	var top2 := PackedVector2Array()
	for p in top:
		top2.append(p)
	var idx := Geometry2D.triangulate_polygon(top2)
	for t in range(0, idx.size(), 3):
		var a := top[idx[t]]
		var b := top[idx[t + 1]]
		var c := top[idx[t + 2]]
		_tri(st, Vector3(a.x, 0.0, a.y), Vector3(b.x, 0.0, b.y), Vector3(c.x, 0.0, c.y), Vector3.UP)
	var n := base.size()
	for i in n:
		var j := (i + 1) % n
		var t0 := Vector3(top[i].x, 0.0, top[i].y)
		var t1 := Vector3(top[j].x, 0.0, top[j].y)
		var b0 := Vector3(base[i].x, -HEIGHT, base[i].y)
		var b1 := Vector3(base[j].x, -HEIGHT, base[j].y)
		var e := base[j] - base[i]
		var out := Vector2(e.y, -e.x).normalized()      # the outline runs clockwise in (x, z)
		var nn := (t1 - t0).cross(b0 - t0).normalized()
		if nn.dot(Vector3(out.x, 0.0, out.y)) < 0.0:
			nn = -nn
		_quad(st, t0, t1, b1, b0, nn)


## The L's outline in the cap's plan (x across, z toward the front), `inset` in from the
## base (x, z), the inner corner rounded; the same points for base and top, in order.
static func _l_outline(width_u: float, depth_u: float, upper_u: float, inset: Vector2) -> Array[Vector2]:
	var lower := base_size(width_u, 1.0)
	var upper := base_size(upper_u, 1.0)
	var full := base_size(1.0, depth_u).y
	var x0 := -lower.x * 0.5 + inset.x
	var x1 := lower.x * 0.5 - inset.x
	var xu := lower.x * 0.5 - upper.x + inset.x
	var z_front := full * 0.5 - inset.y
	var z_back := -full * 0.5 + inset.y
	# The lower row's back edge, where the key behind it in that row stops (PITCH - BASE apart).
	var z_step := full * 0.5 - BASE + inset.y
	var r := 0.0012 + inset.x
	if upper_u > width_u:
		# The other L (the PC-9800's): the upper row runs out past the lower one on the left.
		var z_under := -full * 0.5 + BASE - inset.y
		var turned: Array[Vector2] = [Vector2(x0, z_front)]
		var at := Vector2(x0 - r, z_under + r)
		for k in 5:
			var a := PI * 0.5 * float(k) / 4.0
			turned.append(at + Vector2(cos(a), -sin(a)) * r)
		turned.append_array([Vector2(xu, z_under), Vector2(xu, z_back), Vector2(x1, z_back), Vector2(x1, z_front)])
		return turned
	var out: Array[Vector2] = [Vector2(x0, z_front), Vector2(x0, z_step)]
	# The inner corner (xu, z_step), filleted: from along the step to up the upper's edge.
	var c := Vector2(xu - r, z_step - r)
	for k in 5:
		var a := PI * 0.5 * float(k) / 4.0
		out.append(c + Vector2(sin(a), cos(a)) * r)
	out.append_array([Vector2(xu, z_back), Vector2(x1, z_back), Vector2(x1, z_front)])
	return out


## Where RETURN's legend goes on its top: the middle of the upper row's top, as the model's.
static func return_legend_at(width_u: float, depth_u: float, upper_u: float) -> Vector3:
	var lower := base_size(width_u, 1.0)
	var upper := base_size(upper_u, 1.0)
	var full := base_size(1.0, depth_u).y
	return Vector3((lower.x - upper.x) * 0.5, 0.0, -full * 0.5 + (full - BASE) * 0.5)


## A cap's tapered block: its base `base` about `at` (across, along), the top TOP_IN
## smaller at y 0, the base HEIGHT down.
static func _frustum(st: SurfaceTool, at: Vector2, base: Vector2) -> void:
	var top := base - TOP_IN
	var t: Array[Vector3] = []
	var b: Array[Vector3] = []
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		t.append(Vector3(at.x + top.x * 0.5 * s.x, 0.0, at.y + top.y * 0.5 * s.y))
		b.append(Vector3(at.x + base.x * 0.5 * s.x, -HEIGHT, at.y + base.y * 0.5 * s.y))
	_quad(st, t[0], t[1], t[2], t[3], Vector3.UP)
	for i in 4:
		var a := t[i]
		var c := t[(i + 1) % 4]
		var n := (c - a).cross(b[i] - a).normalized()
		var mid := (a + c) * 0.5 - Vector3(at.x, 0.0, at.y)
		if n.dot(Vector3(mid.x, 0.0, mid.z)) < 0.0:
			n = -n
		_quad(st, a, c, b[(i + 1) % 4], b[i], n)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	_tri(st, a, b, c, n)
	_tri(st, a, c, d, n)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b
		b = c
		c = t
	for v: Vector3 in [a, b, c]:
		st.set_normal(n)
		st.add_vertex(v)


## A plastic of `color`, shared.
static func material(color: Color, roughness := 0.6) -> StandardMaterial3D:
	var key := "%s|%s" % [color.to_html(), roughness]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = roughness
		_mats[key] = m
	return _mats[key]


## The legend for a cap of `width_u` units, laid flat on its top (the cap's +Y), as large
## as the top lets it be, 3.6 mm a line at most.
static func legend(text: String, width_u: float, depth_u: float, color: Color) -> Label3D:
	var lines := text.split("\n")
	var longest := 1
	for line in lines:
		longest = maxi(longest, line.length())
	var top := base_size(width_u, minf(depth_u, 1.0)) - TOP_IN
	var line_h := minf(0.0036, minf(top.y * 0.8 / float(lines.size()), top.x * 0.85 / (0.62 * float(longest))))
	var l := Label3D.new()
	l.name = "Legend"
	l.text = text
	l.font = TransportGlyphs.font()
	l.font_size = 48
	l.outline_size = 0
	l.pixel_size = line_h / 48.0
	l.modulate = color
	l.double_sided = false
	l.shaded = true
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	l.line_spacing = -6.0
	l.visibility_range_end = 2.5
	l.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 0.0002, 0.0))
	return l


## CAPS LOCK's lamp on its cap's top, toward the front edge: a small lens, lit by
## set_caps_led.
static func caps_led(depth_u: float) -> MeshInstance3D:
	var lens := MeshInstance3D.new()
	lens.name = "CapsLED"
	var box := BoxMesh.new()
	box.size = Vector3(0.0035, 0.0006, 0.0018)
	lens.mesh = box
	var m := StandardMaterial3D.new()
	m.albedo_color = CAPS_LED_OFF
	m.roughness = 0.2
	lens.material_override = m
	lens.position = Vector3(-0.004, 0.0002, base_size(1.0, depth_u).y * 0.5 - TOP_IN.y * 0.5 - 0.0022)
	return lens


static func set_caps_led(lens: MeshInstance3D, on: bool) -> void:
	if lens == null or not (lens.material_override is StandardMaterial3D):
		return
	var m := lens.material_override as StandardMaterial3D
	m.albedo_color = CAPS_LED_ON if on else CAPS_LED_OFF
	m.emission_enabled = on
	m.emission = CAPS_LED_ON
	m.emission_energy_multiplier = 1.5
