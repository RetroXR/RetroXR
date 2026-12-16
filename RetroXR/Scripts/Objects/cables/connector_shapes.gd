## ConnectorShapes -- the connectors of the primitive stand-ins, built: the sockets on
## the Commodore primitives' panels (D-subs, the square and the round DINs, phono jacks,
## the A1000's 4P4C jack), the IEC 60320 mains inlets any primitive can wear at its power
## inlet (iec_inlet: C14, C18, C8, C8P, by PowerProfiles' inlet kind), and the plugs on the
## units' leads (UnitLead: the 1010's DB-23, the serial bus's 6-pin DIN, the Datasette's
## edge plug, the A1000 keyboard's 4P4C).
##
## The numbers are RetroXR-models' shared builders', so a stand-in's port matches the
## detailed model's: common/dsub.py (the D outline, MIL-DTL-24308 shells, the Amiga's own
## DB-23), commodore/amiga/common/amiga_ports.py (flanges, standoffs, pin shells, the
## phono jack, the 4P4C jack), commodore/common/square_din.py (the C128 / A500 power
## socket), common/din.py (the round DINs' pin circles), and each plug item's params.py
## (commodore/amiga/floppy-drive, c64/serial-plug, c64/datasette-plug,
## amiga1000/keyboard-plug).
##
## Frame (every builder, millimetres): the face looks along +Z, the mouth (a socket's) or
## the mating stop (a plug's: the game's plug frame, the connector on +Z, the cord leaving
## -Z) at z = 0; +Y the D's wide side / a DIN's key / the square DIN's notch; +X to the
## right as the face is seen. A Sink takes the triangles to the host: its SurfaceTool per
## ROLE ("metal", "core" the black insulators, "cavity" unlit holes, "pin", "insulator" a
## phono's coloured ring, "body" a plug's moulding, "clear", "gold", "light") and its
## transform from that frame (scaled to metres) into the host's.
##
## Cheap on purpose: pin holes are flat dark discs standing a hair proud of their insert
## (never coplanar with it), pins six-sided, nothing hidden is drawn, and a plug's mesh is
## built once per connector and shared (plug_mesh).
class_name ConnectorShapes
extends RefCounted

const MM := 0.001

## D-sub shells (common/dsub.py): the male's pin shell opening and the female's socket shell
## outside [w over the corners' tangents, h, corner r], the rows, the contact pitch and the
## rows' spacing, the flange [w, h, hole spacing] (amiga_ports.FLANGE). 10 degree sides.
const DSUB := {
	"E": {"male": [16.79, 8.23, 2.72], "female": [16.33, 7.90, 2.54], "rows": [5, 4], "pitch": 2.7432, "row": 2.8448,
		"flange": [30.81, 12.55, 24.99]},
	"B": {"male": [38.84, 8.23, 2.72], "female": [38.38, 7.90, 2.54], "rows": [13, 12], "pitch": 2.7432, "row": 2.8448,
		"flange": [53.04, 12.55, 47.04]},
	"B23": {"male": [36.07, 8.23, 2.72], "female": [35.61, 7.90, 2.54], "rows": [12, 11], "pitch": 2.77, "row": 2.84,
		"flange": [50.27, 12.50, 44.27]},
}
const DSUB_SLOPE := 10.0
const DSUB_SHEET := 0.3
const FLANGE_T := 0.8
const MALE_INS := 5.6
const PIN_TOP := 1.4
const FEMALE_INS := 1.0
const STANDOFF := [4.76, 4.8]
const PIN_D := 1.0
const SOCKET_D := 1.2

## The square 5-pin DIN (commodore/common/square_din.py).
const SQ_OUTER := 14.0
const SQ_SHEET := 0.25
const SQ_R := 1.2
const SQ_CORE := 12.0
const SQ_CORE_BACK := 2.5
const SQ_NOTCH := [2.8, 1.1, 1.6]
const SQ_SLOTS := [[-3.1, 3.0, 45.0, 2.6, 1.0], [3.1, 3.0, -45.0, 2.6, 1.0], [-2.4, -2.45, 45.0, 2.6, 1.0],
	[2.4, -2.45, -45.0, 2.6, 1.0], [0.0, 0.9, 90.0, 3.0, 1.1]]

## Round DINs (common/din.py): the pins' angles from the side AWAY from the key, a middle pin.
const DIN_LAYOUTS := {"262": [-131.0, -90.0, -45.0, 0.0, 45.0, 90.0, 131.0],
	"240-6": [-120.0, -60.0, 0.0, 60.0, 120.0], "240": [-120.0, -60.0, 0.0, 60.0, 120.0],
	"270-7": [-135.0, -90.0, -45.0, 0.0, 45.0, 90.0, 135.0]}
const DIN_MIDDLE := {"262": true, "240-6": true, "240": false, "270-7": false}
const DIN_BORE := 14.0
const DIN_SHELL_T := 0.6
const DIN_CIRCLE := 7.0
const DIN_HOLE := 1.9
const DIN_CORE_BACK := 2.0
const DIN_KEY := [2.0, 1.4]
const DIN_SKIRT := [13.2, 0.3, 9.5]
const DIN_PIN := 1.45

## The phono jack (amiga_ports.rca_jack): the barrel's outside and mouth, how far it stands.
const RCA_BARREL := [8.3, 3.2]
## The 4P4C jack (amiga_ports.KBD_JACK): housing, opening (w, h, depth), the opening's middle
## over the housing's, the latch's two steps (w, depth below the opening).
const KBD_HOUSING := [12.0, 14.4]
const KBD_OPEN := [7.846, 6.83, 12.0]
const KBD_OPEN_Y := 1.0
const KBD_LATCH := [[5.184, 1.69], [3.349, 3.57]]

const SEGS := 16
## The 4P4C plug's colours (keyboard-plug colors.json and params `wires`): clear
## polycarbonate, gold blades, the four wires, the light gray cord.
const MODULAR_PAINT := {"clear": Color(0.86, 0.9, 0.92, 0.42), "gold": Color8(212, 175, 90), "rubber": Color8(178, 178, 172),
	"wire_black": Color8(30, 30, 30), "wire_red": Color8(170, 30, 30), "wire_green": Color8(40, 130, 60),
	"wire_yellow": Color8(210, 180, 40)}

static var _plugs: Dictionary = {}
static var _mats: Dictionary = {}


## Where a connector's triangles go: a SurfaceTool per role (a role it lacks falls back,
## "pin" to "metal", "insulator" to "core", and so on), the frame's transform into the
## host (metres), and optionally a colour per role for a host that paints by vertex.
class Sink:
	var sts: Dictionary = {}
	var xf := Transform3D.IDENTITY
	var colors: Dictionary = {}
	var tris := 0
	const FALLBACK := {"pin": "metal", "gold": "pin", "insulator": "core", "light": "body", "clear": "body",
		"rubber": "body", "dark": "cavity"}

	func _init(tools: Dictionary, frame: Transform3D, paint := {}) -> void:
		sts = tools
		xf = frame
		colors = paint

	func role_of(role: String) -> String:
		var r := role
		while not sts.has(r) and FALLBACK.has(r):
			r = FALLBACK[r]
		return r

	## One triangle (mm, the connector's frame), wound to face `n`.
	func tri(role: String, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
		var r := role_of(role)
		var st := sts.get(r) as SurfaceTool
		if st == null:
			return
		var wa := xf * (a * MM)
		var wb := xf * (b * MM)
		var wc := xf * (c * MM)
		var wn := (xf.basis * n).normalized()
		if (wb - wa).cross(wc - wa).dot(wn) > 0.0:
			var t := wb
			wb = wc
			wc = t
		var col: Variant = colors.get(r)
		for v: Vector3 in [wa, wb, wc]:
			if col != null:
				st.set_color(col)
			st.set_normal(wn)
			st.add_vertex(v)
		tris += 1

	func quad(role: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
		tri(role, a, b, c, n)
		tri(role, a, c, d, n)


# ── outlines (x, y in mm) ───────────────────────────────────────────────────────

## The D (common/dsub.d_outline): wide side up, its corners rounded, counter-clockwise.
static func d_outline(w: float, h: float, r: float, k := 3) -> PackedVector2Array:
	var t := tan(deg_to_rad(DSUB_SLOPE))
	var top := w * 0.5
	var bot := w * 0.5 - h * t
	var c := [Vector2(-bot, -h * 0.5), Vector2(bot, -h * 0.5), Vector2(top, h * 0.5), Vector2(-top, h * 0.5)]
	return _fillet(c, [r, r, r, r], k)


## A polygon's corners rounded (each corner its own radius, `k` segments; 0 leaves it sharp).
static func _fillet(pts: Array, radii: Array, k: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := pts.size()
	for i in n:
		var p: Vector2 = pts[i]
		var a: Vector2 = pts[(i - 1 + n) % n]
		var b: Vector2 = pts[(i + 1) % n]
		var r := float(radii[i])
		if r <= 0.0 or k <= 0:
			out.append(p)
			continue
		var u := (a - p).normalized()
		var v := (b - p).normalized()
		var ang := acos(clampf(u.dot(v), -1.0, 1.0))
		var tt := r / tan(ang * 0.5)
		var p0 := p + u * tt
		var p1 := p + v * tt
		var cen := p + (u + v).normalized() * r / sin(ang * 0.5)
		var a0 := (p0 - cen).angle()
		var da := wrapf((p1 - cen).angle() - a0, -PI, PI)
		for j in k + 1:
			out.append(cen + Vector2.from_angle(a0 + da * float(j) / float(k)) * r)
	return out


## The same D grown by `d` all round (common/dsub.offset_d).
static func d_offset(shell: Array, d: float) -> Array:
	return [float(shell[0]) + 2.0 * d, float(shell[1]) + 2.0 * d, maxf(float(shell[2]) + d, 0.05)]


static func rrect(w: float, h: float, r: float, k := 3, at := Vector2.ZERO) -> PackedVector2Array:
	var c := [at + Vector2(-w, -h) * 0.5, at + Vector2(w, -h) * 0.5, at + Vector2(w, h) * 0.5, at + Vector2(-w, h) * 0.5]
	return _fillet(c, [r, r, r, r], k)


static func circle(r: float, n := SEGS, at := Vector2.ZERO) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		out.append(at + Vector2.from_angle(TAU * float(i) / float(n)) * r)
	return out


static func _ccw(p: PackedVector2Array) -> PackedVector2Array:
	var area := 0.0
	for i in p.size():
		var a := p[i]
		var b := p[(i + 1) % p.size()]
		area += a.x * b.y - b.x * a.y
	if area < 0.0:
		p.reverse()
	return p


# ── primitives (mm) ────────────────────────────────────────────────────────────

## The sides of `poly` from z0 to z1, facing out (or in: a bore).
static func walls(s: Sink, role: String, poly: PackedVector2Array, z0: float, z1: float, inward := false) -> void:
	var p := _ccw(poly.duplicate())
	for i in p.size():
		var a := p[i]
		var b := p[(i + 1) % p.size()]
		var d := b - a
		if d.length() < 1e-6:
			continue
		var o := Vector2(d.y, -d.x).normalized() * (-1.0 if inward else 1.0)
		var n := Vector3(o.x, o.y, 0.0)
		s.quad(role, Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(b.x, b.y, z1), Vector3(a.x, a.y, z1), n)


## `poly` filled at z, facing +Z (or -Z).
static func face(s: Sink, role: String, poly: PackedVector2Array, z: float, back := false) -> void:
	var idx := Geometry2D.triangulate_polygon(poly)
	var n := Vector3.BACK if not back else Vector3.FORWARD
	for t in range(0, idx.size(), 3):
		var a := poly[idx[t]]
		var b := poly[idx[t + 1]]
		var c := poly[idx[t + 2]]
		s.tri(role, Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), Vector3(c.x, c.y, z), n)


## The flat band between two outlines of the same count at z (a shell's rim), facing +Z.
static func band(s: Sink, role: String, outer: PackedVector2Array, inner: PackedVector2Array, z: float, back := false) -> void:
	var o := _ccw(outer.duplicate())
	var i_ := _ccw(inner.duplicate())
	var n := Vector3.BACK if not back else Vector3.FORWARD
	for i in o.size():
		var j := (i + 1) % o.size()
		s.quad(role, Vector3(o[i].x, o[i].y, z), Vector3(o[j].x, o[j].y, z), Vector3(i_[j].x, i_[j].y, z),
			Vector3(i_[i].x, i_[i].y, z), n)


## A flat round dot at z facing +Z: a hole's dark mouth.
static func dot(s: Sink, role: String, at: Vector2, r: float, z: float, n := 8) -> void:
	for i in n:
		var a := at + Vector2.from_angle(TAU * float(i) / float(n)) * r
		var b := at + Vector2.from_angle(TAU * float(i + 1) / float(n)) * r
		s.tri(role, Vector3(at.x, at.y, z), Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), Vector3.BACK)


## A round post along Z from z0 to z1, its z1 end capped (r1: the far end's radius).
static func post(s: Sink, role: String, at: Vector2, r: float, z0: float, z1: float, n := 6, r1 := -1.0, cap := true) -> void:
	var rr := r if r1 < 0.0 else r1
	for i in n:
		var u0 := Vector2.from_angle(TAU * float(i) / float(n))
		var u1 := Vector2.from_angle(TAU * float(i + 1) / float(n))
		var nn := Vector3((u0 + u1).x, (u0 + u1).y, 0.0).normalized()
		s.quad(role, Vector3(at.x + u0.x * r, at.y + u0.y * r, z0), Vector3(at.x + u1.x * r, at.y + u1.y * r, z0),
			Vector3(at.x + u1.x * rr, at.y + u1.y * rr, z1), Vector3(at.x + u0.x * rr, at.y + u0.y * rr, z1), nn)
		if cap:
			s.tri(role, Vector3(at.x, at.y, z1), Vector3(at.x + u0.x * rr, at.y + u0.y * rr, z1),
				Vector3(at.x + u1.x * rr, at.y + u1.y * rr, z1), Vector3.BACK if z1 >= z0 else Vector3.FORWARD)


## A box (mm), `skip` naming faces left out ("-z", "+y", ...).
static func box(s: Sink, role: String, lo: Vector3, hi: Vector3, skip: Array = []) -> void:
	var v := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z)
	if not skip.has("+x"):
		s.quad(role, v.call(hi.x, lo.y, lo.z), v.call(hi.x, hi.y, lo.z), v.call(hi.x, hi.y, hi.z), v.call(hi.x, lo.y, hi.z), Vector3.RIGHT)
	if not skip.has("-x"):
		s.quad(role, v.call(lo.x, lo.y, lo.z), v.call(lo.x, hi.y, lo.z), v.call(lo.x, hi.y, hi.z), v.call(lo.x, lo.y, hi.z), Vector3.LEFT)
	if not skip.has("+y"):
		s.quad(role, v.call(lo.x, hi.y, lo.z), v.call(hi.x, hi.y, lo.z), v.call(hi.x, hi.y, hi.z), v.call(lo.x, hi.y, hi.z), Vector3.UP)
	if not skip.has("-y"):
		s.quad(role, v.call(lo.x, lo.y, lo.z), v.call(hi.x, lo.y, lo.z), v.call(hi.x, lo.y, hi.z), v.call(lo.x, lo.y, hi.z), Vector3.DOWN)
	if not skip.has("+z"):
		s.quad(role, v.call(lo.x, lo.y, hi.z), v.call(hi.x, lo.y, hi.z), v.call(hi.x, hi.y, hi.z), v.call(lo.x, hi.y, hi.z), Vector3.BACK)
	if not skip.has("-z"):
		s.quad(role, v.call(lo.x, lo.y, lo.z), v.call(hi.x, lo.y, lo.z), v.call(hi.x, hi.y, lo.z), v.call(lo.x, hi.y, lo.z), Vector3.FORWARD)


## A solid of `poly` from z0 to z1: its sides, its +Z face, and its -Z face unless `open_back`.
static func slab(s: Sink, role: String, poly: PackedVector2Array, z0: float, z1: float, open_back := true) -> void:
	walls(s, role, poly, z0, z1)
	face(s, role, poly, z1)
	if not open_back:
		face(s, role, poly, z0, true)


## A host's face round a round counterbore: the band from a `w` square's edge in to the
## circle of radius `r` at z (the square window's corners filled), facing +Z.
static func square_to_circle(s: Sink, role: String, w: float, r: float, z: float, n := 16) -> void:
	var sq := PackedVector2Array()
	for i in n:
		var u := Vector2.from_angle(TAU * float(i) / float(n))
		sq.append(u * (w * 0.5) / maxf(absf(u.x), absf(u.y)))
	band(s, role, sq, circle(r, n), z)


# ── D-subs ─────────────────────────────────────────────────────────────────────

## The contacts' middles as the MALE's face is seen (the wide row on top); a female's face is
## the mirror, the same set.
static func dsub_contacts(size: String) -> Array[Vector2]:
	var spec: Dictionary = DSUB[size]
	var rows: Array = spec["rows"]
	var p := float(spec["pitch"])
	var r := float(spec["row"])
	var out: Array[Vector2] = []
	for i in int(rows[0]):
		out.append(Vector2((float(i) - (float(rows[0]) - 1.0) * 0.5) * p, r * 0.5))
	for i in int(rows[1]):
		out.append(Vector2((float(i) - (float(rows[1]) - 1.0) * 0.5) * p, -r * 0.5))
	return out


## A panel-mount D-sub (amiga_ports.dsub_male / dsub_female): its shell's mouth at z 0, the
## flange's FRONT face at `flange_front` (< 0; its 0.8 runs back from there, its back face not
## drawn: it sits on the host's face), standoffs (hex posts) or the flange's two holes.
static func dsub_socket(s: Sink, size: String, male: bool, flange_front: float, standoffs: bool) -> void:
	var spec: Dictionary = DSUB[size]
	var outer: Array
	var inner: Array
	if male:
		inner = spec["male"]
		outer = d_offset(inner, DSUB_SHEET)
	else:
		outer = spec["female"]
		inner = d_offset(outer, -DSUB_SHEET)
	var po := d_outline(outer[0], outer[1], outer[2])
	var pi_ := d_outline(inner[0], inner[1], inner[2])
	walls(s, "metal", po, flange_front, 0.0)
	band(s, "metal", po, pi_, 0.0)
	var ins := -minf(MALE_INS, -flange_front - 0.3) if male else -minf(FEMALE_INS, -flange_front - 0.2)
	walls(s, "metal", pi_, ins, 0.0, true)
	face(s, "core", pi_, ins)
	if male:
		var tip := minf(-PIN_TOP, ins + 2.0)
		if tip > ins + 0.3:
			for c: Vector2 in dsub_contacts(size):
				post(s, "pin", c, PIN_D * 0.5, ins, tip)
	else:
		for c: Vector2 in dsub_contacts(size):
			dot(s, "cavity", c, SOCKET_D * 0.5, ins + 0.04, 6)
			dot(s, "pin", c, SOCKET_D * 0.18, ins + 0.07, 4)
	_flange(s, spec["flange"], flange_front, standoffs)


static func _flange(s: Sink, fl: Array, front: float, standoffs: bool) -> void:
	var plate := rrect(float(fl[0]), float(fl[1]), 1.0, 2)
	walls(s, "metal", plate, front - FLANGE_T, front)
	face(s, "metal", plate, front)
	for sx: float in [-1.0, 1.0]:
		var at := Vector2(sx * float(fl[2]) * 0.5, 0.0)
		if standoffs:
			var hexr := float(STANDOFF[0]) * 0.5 / cos(PI / 6.0)
			var hex := PackedVector2Array()
			for i in 6:
				hex.append(at + Vector2.from_angle(PI / 6.0 + TAU * float(i) / 6.0) * hexr)
			slab(s, "metal", hex, front, front + float(STANDOFF[1]))
			dot(s, "cavity", at, 1.4, front + float(STANDOFF[1]) + 0.04, 6)
		else:
			dot(s, "cavity", at, 1.55, front + 0.04, 8)


# ── DINs ───────────────────────────────────────────────────────────────────────

## The square 5-pin DIN socket (square_din.socket): the metal shroud (its outside standing
## `proud` out of the host's face; 0 leaves its outside undrawn), the bore's dark ring, the
## insulator 2.5 in with its notch up (+Y) and the five contact slots.
static func square_din_socket(s: Sink, proud: float) -> void:
	var po := rrect(SQ_OUTER, SQ_OUTER, SQ_R, 2)
	var bore := SQ_OUTER - 2.0 * SQ_SHEET
	var pi_ := rrect(bore, bore, SQ_R - SQ_SHEET, 2)
	if proud > 0.02:
		walls(s, "metal", po, -proud, 0.0)
	band(s, "metal", po, pi_, 0.0)
	walls(s, "metal", pi_, -SQ_CORE_BACK - 0.6, 0.0, true)
	face(s, "cavity", pi_, -SQ_CORE_BACK - 0.6)
	var core := _notched_square(SQ_CORE, 1.0, SQ_NOTCH)
	walls(s, "core", core, -SQ_CORE_BACK - 0.6, -SQ_CORE_BACK)
	face(s, "core", core, -SQ_CORE_BACK)
	for sl: Array in SQ_SLOTS:
		var c := Vector2(float(sl[0]), float(sl[1]))
		var a := deg_to_rad(float(sl[2]))
		var hl := float(sl[3]) * 0.5
		var hw := float(sl[4]) * 0.5
		var u := Vector2.from_angle(a)
		var v := Vector2(-u.y, u.x)
		var q := [c - u * hl - v * hw, c + u * hl - v * hw, c + u * hl + v * hw, c - u * hl + v * hw]
		var z := -SQ_CORE_BACK + 0.04
		s.quad("cavity", Vector3(q[0].x, q[0].y, z), Vector3(q[1].x, q[1].y, z), Vector3(q[2].x, q[2].y, z),
			Vector3(q[3].x, q[3].y, z), Vector3.BACK)


## A square `size` across, corners rounded `r`, the U notch [mouth, depth, floor] in its top edge.
static func _notched_square(size: float, r: float, notch: Array) -> PackedVector2Array:
	var h := size * 0.5
	var nw := float(notch[0]) * 0.5
	var nd := float(notch[1])
	var nf := float(notch[2]) * 0.5
	var pts := [Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(nw, h), Vector2(nf, h - nd), Vector2(-nf, h - nd),
		Vector2(-nw, h), Vector2(-h, h)]
	return _fillet(pts, [r, r, r, 0.0, 0.3, 0.3, 0.0, r], 2)


## The pins' middles of a round DIN (din.spots), key up, as a SOCKET's face is seen; a
## plug's face is the mirror (x negated).
static func din_spots(layout: String, plug := false) -> Array[Vector2]:
	var r := DIN_CIRCLE * 0.5
	var sx := -1.0 if plug else 1.0
	var out: Array[Vector2] = []
	if bool(DIN_MIDDLE.get(layout, false)):
		out.append(Vector2.ZERO)
	for a: float in DIN_LAYOUTS[layout]:
		out.append(Vector2(sx * r * sin(deg_to_rad(a)), -r * cos(deg_to_rad(a))))
	return out


## A round DIN socket (din.socket): the metal shell (its outside `proud` out of the host's
## face), its bore down to the insulator 2.0 in, the key rib at the top standing in from the
## bore, the contact holes on their circle.
static func din_socket(s: Sink, layout: String, proud: float, core_back := DIN_CORE_BACK) -> void:
	var rb := DIN_BORE * 0.5
	var po := circle(rb + DIN_SHELL_T, 24)
	var pi_ := circle(rb, 24)
	if proud > 0.02:
		walls(s, "metal", po, -proud, 0.0)
	band(s, "metal", po, pi_, 0.0)
	walls(s, "metal", pi_, -core_back, 0.0, true)
	face(s, "core", circle(rb, 24), -core_back)
	var kw := float(DIN_KEY[0]) * 0.5
	box(s, "metal", Vector3(-kw, rb - float(DIN_KEY[1]), -core_back), Vector3(kw, rb - 0.05, -minf(0.6, core_back * 0.3)), ["-z", "+y"])
	for c: Vector2 in din_spots(layout):
		dot(s, "cavity", c, DIN_HOLE * 0.5, -core_back + 0.04, 8)
		dot(s, "pin", c, DIN_HOLE * 0.22, -core_back + 0.07, 6)


# ── mains inlets ───────────────────────────────────────────────────────────────

## IEC 60320 panel inlets, by PowerProfiles' inlet kind (2026-12-16). The C14 family is
## RetroXR-models' common/iec_inlet.py (IS/IEC 60320-1 sheets C13/C14/C17/C18): the recess
## 24.2 x 16.2, 12.5 deep, two corners chamfered 3 at 45 degrees (corners R1), the line and
## neutral blades 2 x 4 at 14 apart on a line 2 off the middle toward the SQUARE side, the
## earth's 4 from that line toward the chamfers, the blades stopping 3 short of the mouth; its
## flange 33 x 21 (R1.5) in the host's 34.5 x 23 cutout (both read off a CD-i's photograph:
## low confidence). The C8 is common/powerkit.c8_inlet (sheet C8): the figure-8 recess 16.5 x
## 8.2 with the waist keys 4.2 apart, 10 deep, the pins 2.36 across at 8.6, 9.1 off the floor;
## the C8P's +X lobe has its outer half squared (corners R0.8; no standard: a US PS2's photo).
## The C8's flange is the game's own estimate (the baked iec_c8_inlet's plate, 28 x 16).
const IEC_INLETS := {
	"c14": {"family": "c14", "earth": true},
	"c18": {"family": "c14", "earth": false},
	"c8": {"family": "c8", "polarized": false},
	"c8p": {"family": "c8", "polarized": true},
}
const IEC_C14 := {"open": [24.2, 16.2], "chamfer": 3.0, "corner_r": 1.0, "pitch": 14.0, "pin_off": 2.0,
	"blade": [2.0, 4.0], "blade_short": 3.0, "earth_off": 4.0, "depth": 12.5, "flange": [33.0, 21.0, 1.5],
	"cutout": [34.5, 23.0]}
const IEC_C8 := {"open": [16.5, 8.2], "waist": 4.2, "waist_flat": 0.6, "flat_r": 0.8, "depth": 10.0, "pin_d": 2.36,
	"pitch": 8.6, "pin_h": 9.1, "flange": [28.0, 16.0, 2.0], "cutout": [29.5, 17.5]}
## How far the dark gap round a flange runs in behind the host's face.
const IEC_GAP := 3.0
## Past this far in from the mouth a recess is unlit black (iec_inlet.py's liner).
const IEC_LIT := 2.5


## Whether iec_inlet draws `kind` ("c14", "c18", "c8", "c8p").
static func has_iec_inlet(kind: String) -> bool:
	return IEC_INLETS.has(kind)


## The rectangle (mm, w across X, h along Y, about the mouth) a host leaves open in its
## face for `kind`'s flange; ZERO for a kind it does not draw.
static func iec_cutout(kind: String) -> Vector2:
	if not IEC_INLETS.has(kind):
		return Vector2.ZERO
	var c: Array = (IEC_C14 if str(IEC_INLETS[kind]["family"]) == "c14" else IEC_C8)["cutout"]
	return Vector2(float(c[0]), float(c[1]))


## The opening a C13/C17 goes into, about the mouth, its long side across X, the two
## chamfered corners on +Y, counter-clockwise (iec_inlet.opening, turned: u is -Y there).
static func c14_opening(grow := 0.0) -> PackedVector2Array:
	var o: Array = IEC_C14["open"]
	var hx := float(o[0]) * 0.5 + grow
	var hy := float(o[1]) * 0.5 + grow
	var c := float(IEC_C14["chamfer"])
	var pts := [Vector2(-hx, -hy), Vector2(hx, -hy), Vector2(hx, hy - c), Vector2(hx - c, hy), Vector2(-hx + c, hy),
		Vector2(-hx, hy - c)]
	var r := float(IEC_C14["corner_r"])
	return _fillet(pts, [r, r, r, r, r, r], 2)


## The C8's figure-8 (powerkit.c7_outline): two lobes of radius h/2 whose ends are w apart,
## the waist narrowed to `waist` with 60 degree flanks; `polarized`, the +X lobe's outer half
## squared. Counter-clockwise from the bottom of the waist.
static func c8_opening(polarized: bool, n := 12) -> PackedVector2Array:
	var o: Array = IEC_C8["open"]
	var r := float(o[1]) * 0.5
	var cx := float(o[0]) * 0.5 - r
	var hw := float(IEC_C8["waist"]) * 0.5
	var fl := float(IEC_C8["waist_flat"])
	# Where the flank, up from (fl, hw) at 60 degrees, meets the +X lobe's circle (at once,
	# for the sheet's numbers: the waist's corner is already on it).
	var d := Vector2(cos(deg_to_rad(60.0)), sin(deg_to_rad(60.0)))
	var p0 := Vector2(fl - cx, hw)
	var b := p0.dot(d)
	var c0 := p0.length_squared() - r * r
	var t := 0.0 if c0 >= 0.0 else -b + sqrt(b * b - c0)
	var m := Vector2(fl, hw) + d * t
	var am := atan2(m.y, m.x - cx)
	var pts := PackedVector2Array([Vector2(fl, -hw)])
	var arc := func(c: float, a0: float, a1: float, k: int) -> void:
		for j in k + 1:
			var a := lerpf(a0, a1, float(j) / float(k))
			pts.append(Vector2(c + r * cos(a), r * sin(a)))
	if polarized:
		var fr := float(IEC_C8["flat_r"])
		var w := cx + r
		arc.call(cx, -am, -PI * 0.5, maxi(2, n / 4))
		pts.append_array([Vector2(w - fr, -r), Vector2(w, -r + fr), Vector2(w, r - fr), Vector2(w - fr, r)])
		arc.call(cx, PI * 0.5, am, maxi(2, n / 4))
	else:
		arc.call(cx, -am, am, n)
	pts.append_array([Vector2(fl, hw), Vector2(-fl, hw)])
	arc.call(-cx, PI - am, PI + am, n)
	pts.append(Vector2(-fl, -hw))
	return pts


## A panel-mount IEC 60320 inlet of PowerProfiles' `kind` (c14, c18, c8, c8p): its mouth at
## z 0 (the flange's face), the recess running into -Z with its first IEC_LIT lit ("core")
## and the rest unlit ("cavity"), the blades or pins ("metal") inside it, the C14's chamfered
## corners (and the earth) on +Y. Two ways to stand in a host:
##   `in_cutout` true: the host leaves iec_cutout(kind) open in its face, `proud` in front of
##     the host's face being where the flange's face is (0: flush, as RetroXR-models draws
##     it); the dark gap round the flange is drawn IEC_GAP deep, the cutout's walls with it.
##   `in_cutout` false: on a solid face; the whole inlet is a block standing `proud` (> 0)
##     out of it and the recess is only as deep as that (or the host's face would show in it).
## Returns {"cutout": Vector2 (mm), "depth": the recess's depth, "tris": triangles drawn}.
static func iec_inlet(s: Sink, kind: String, proud := 0.0, in_cutout := true) -> Dictionary:
	if not IEC_INLETS.has(kind):
		push_warning("[Connectors] no IEC inlet %s to draw" % kind)
		return {}
	var row: Dictionary = IEC_INLETS[kind]
	var c14 := str(row["family"]) == "c14"
	var spec: Dictionary = IEC_C14 if c14 else IEC_C8
	var t0 := s.tris
	var fl: Array = spec["flange"]
	var flange := rrect(float(fl[0]), float(fl[1]), float(fl[2]), 2)
	var opening := c14_opening() if c14 else c8_opening(bool(row["polarized"]))
	var depth := float(spec["depth"])
	var host := -proud
	if in_cutout:
		var cut := iec_cutout(kind)
		var hole := rrect(cut.x, cut.y, 0.0, 0)
		walls(s, "cavity", hole, host - IEC_GAP, host, true)
		ring_band(s, "cavity", hole, flange, host - IEC_GAP)
		walls(s, "core", flange, host - IEC_GAP, 0.0)
	else:
		if proud < 0.5:
			push_warning("[Connectors] a %s inlet on a solid face must stand out of it (proud %.2f)" % [kind, proud])
		walls(s, "core", flange, host, 0.0)
		depth = minf(depth, maxf(proud - 0.1, 0.5))
	ring_band(s, "core", flange, opening, 0.0)
	var lit := minf(IEC_LIT, depth * 0.5)
	walls(s, "core", opening, -lit, 0.0, true)
	walls(s, "cavity", opening, -depth, -lit, true)
	face(s, "cavity", opening, -depth)
	var floor_z := -depth + 0.02
	if c14:
		var bl: Array = spec["blade"]
		var bh := Vector2(float(bl[0]), float(bl[1])) * 0.5
		var tip := maxf(-float(spec["blade_short"]), floor_z + 1.0)
		var y_line := -float(spec["pin_off"])
		var spots: Array[Vector2] = [Vector2(-float(spec["pitch"]) * 0.5, y_line), Vector2(float(spec["pitch"]) * 0.5, y_line)]
		if bool(row["earth"]):
			spots.append(Vector2(0.0, y_line + float(spec["earth_off"])))
		for p: Vector2 in spots:
			box(s, "metal", Vector3(p.x - bh.x, p.y - bh.y, floor_z), Vector3(p.x + bh.x, p.y + bh.y, tip), ["-z"])
	else:
		var pr := float(spec["pin_d"]) * 0.5
		var top := minf(-depth + float(spec["pin_h"]), -0.3)
		var shoulder := top - pr * 0.6
		for sx: float in [-1.0, 1.0]:
			var at := Vector2(sx * float(spec["pitch"]) * 0.5, 0.0)
			post(s, "metal", at, pr, floor_z, shoulder, 8, -1.0, false)
			post(s, "metal", at, pr, shoulder, top, 8, pr * 0.45)
	return {"cutout": iec_cutout(kind), "depth": depth, "tris": s.tris - t0}


## The flat band between two outlines that are each star-shaped about the origin (an inlet's
## flange round its opening), facing +Z: both are cut on the rays through every corner of
## either, so the two keep their own shapes whatever their point counts.
static func ring_band(s: Sink, role: String, outer: PackedVector2Array, inner: PackedVector2Array, z: float, back := false) -> void:
	var angles: Array[float] = []
	for p: Vector2 in outer:
		angles.append(p.angle())
	for p: Vector2 in inner:
		angles.append(p.angle())
	angles.sort()
	var o := PackedVector2Array()
	var i_ := PackedVector2Array()
	var last := -INF
	for a: float in angles:
		if a - last < 1e-5:
			continue
		last = a
		var d := Vector2.from_angle(a)
		o.append(_ray_out(outer, d))
		i_.append(_ray_out(inner, d))
	band(s, role, o, i_, z, back)


## Where a ray from the origin along `d` leaves `poly` (the farthest crossing).
static func _ray_out(poly: PackedVector2Array, d: Vector2) -> Vector2:
	var best := 0.0
	for k in poly.size():
		var a := poly[k]
		var e := poly[(k + 1) % poly.size()] - a
		var den := d.x * e.y - d.y * e.x
		if absf(den) < 1e-9:
			continue
		var t := (a.x * e.y - a.y * e.x) / den
		var u := (a.x * d.y - a.y * d.x) / den
		if t > best and u >= -1e-6 and u <= 1.0 + 1e-6:
			best = t
	return d * best


## A phono jack (amiga_ports.rca_jack): the metal barrel's tip at z 0, standing `proud` out of
## the host's face, its mouth `bore` across round the coloured insulator ("insulator") set 0.8
## in, and the centre contact's dark hole.
static func rca_jack(s: Sink, proud: float, bore := 5.6, hole := 2.5, outer := 8.3) -> void:
	var po := circle(outer * 0.5, 16)
	var pi_ := circle(bore * 0.5, 16)
	walls(s, "metal", po, -proud, 0.0)
	band(s, "metal", po, pi_, 0.0)
	walls(s, "metal", pi_, -0.8, 0.0, true)
	band(s, "insulator", pi_, circle(hole * 0.5, 16), -0.8)
	face(s, "cavity", circle(hole * 0.5, 16), -1.6)
	walls(s, "cavity", circle(hole * 0.5, 16), -1.6, -0.8, true)


## The A1000's KYBD (amiga_ports.keyboard_jack): the black housing's face at z 0 standing
## `proud`, the opening over its middle with the latch's two-step slot under it (-Y), dark
## inside, the four gold contact wires along the opening's top.
static func modular_jack(s: Sink, proud: float, mouth_depth := 5.0) -> void:
	var hw := float(KBD_HOUSING[0]) * 0.5
	var hh := float(KBD_HOUSING[1]) * 0.5
	var ow := float(KBD_OPEN[0]) * 0.5
	var oy0 := KBD_OPEN_Y - float(KBD_OPEN[1]) * 0.5
	var oy1 := KBD_OPEN_Y + float(KBD_OPEN[1]) * 0.5
	var l1w := float(KBD_LATCH[0][0]) * 0.5
	var l1y := oy0 - float(KBD_LATCH[0][1])
	var l2w := float(KBD_LATCH[1][0]) * 0.5
	var l2y := oy0 - float(KBD_LATCH[1][1])
	# The mouth's outline, counter-clockwise from the opening's top left.
	var mouth := PackedVector2Array([Vector2(-ow, oy1), Vector2(-ow, oy0), Vector2(-l1w, oy0), Vector2(-l1w, l1y),
		Vector2(-l2w, l1y), Vector2(-l2w, l2y), Vector2(l2w, l2y), Vector2(l2w, l1y), Vector2(l1w, l1y), Vector2(l1w, oy0),
		Vector2(ow, oy0), Vector2(ow, oy1)])
	# The housing's face round it, in strips (a face with a hole).
	var z := 0.0
	box(s, "core", Vector3(-hw, oy1, -proud), Vector3(hw, hh, z), ["-z", "-y"])
	box(s, "core", Vector3(-hw, -hh, -proud), Vector3(hw, l2y, z), ["-z", "+y"])
	box(s, "core", Vector3(-hw, l2y, -proud), Vector3(-ow, oy1, z), ["-z", "+x", "+y", "-y"])
	box(s, "core", Vector3(ow, l2y, -proud), Vector3(hw, oy1, z), ["-z", "-x", "+y", "-y"])
	box(s, "core", Vector3(-ow, l2y, -proud), Vector3(-l1w, oy0, z), ["-z", "+y", "-y", "-x"])
	box(s, "core", Vector3(l1w, l2y, -proud), Vector3(ow, oy0, z), ["-z", "+y", "-y", "+x"])
	box(s, "core", Vector3(-l1w, l2y, -proud), Vector3(-l2w, l1y, z), ["-z", "+y", "-y", "-x"])
	box(s, "core", Vector3(l2w, l2y, -proud), Vector3(l1w, l1y, z), ["-z", "+y", "-y", "+x"])
	walls(s, "core", mouth, -mouth_depth, z, true)
	face(s, "cavity", mouth, -mouth_depth)
	for i in 4:
		var x := (float(i) - 1.5) * 1.016
		box(s, "gold", Vector3(x - 0.2, oy1 - 0.9, -mouth_depth + 0.1), Vector3(x + 0.2, oy1 - 0.4, -minf(2.0, mouth_depth * 0.4)), ["-z"])


## A pin header: `rows` rows of `count` square pins at `pitch` (rows `pitch` apart too),
## the pins' middle at the origin, each `pin` square standing `pin_len` out of the black
## body's face at z 0 ("gold"; 1 into the body, its buried end not drawn); the body ("core")
## `body` across (x along the rows, y across them, its own extent round the pins' middle)
## and `depth` deep behind the face. 10 triangles a pin, 12 the body.
static func pin_header(s: Sink, rows: int, count: int, pitch: float, body: Rect2, depth: float,
		pin := 0.64, pin_len := 6.0) -> void:
	box(s, "core", Vector3(body.position.x, body.position.y, -depth), Vector3(body.end.x, body.end.y, 0.0))
	var h := pin * 0.5
	for r in rows:
		var y := (float(r) - float(rows - 1) * 0.5) * pitch
		for i in count:
			var x := (float(i) - float(count - 1) * 0.5) * pitch
			box(s, "gold", Vector3(x - h, y - h, -minf(1.0, depth)), Vector3(x + h, y + h, pin_len), ["-z"])


# ── plugs ──────────────────────────────────────────────────────────────────────

## Whether plug_mesh builds `connector`'s plug.
static func has_plug(connector: String) -> bool:
	return connector in ["amiga_disk_plug", "cbm_serial", "cbm_cassette", "amiga1000_keyboard_plug"]


## A lead's plug in the game's plug frame (the mating stop at the origin, the connector on
## +Z, the cord leaving -Z): {mesh, exit (CordExit: the cord's cut face, -Z the way it
## goes), size (the box a collider fits, from the origin back along -Z)}. Built once per
## connector and shared.
static func plug_mesh(connector: String) -> Dictionary:
	if _plugs.has(connector):
		return _plugs[connector]
	var roles := ["body", "metal", "core", "cavity", "pin", "light", "clear", "gold", "rubber",
		"wire_black", "wire_red", "wire_green", "wire_yellow"]
	var sts := {}
	for r: String in roles:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		sts[r] = st
	var s := Sink.new(sts, Transform3D.IDENTITY)
	var out := {}
	match connector:
		"amiga_disk_plug":
			out = _db23_plug(s)
		"cbm_serial":
			out = _serial_plug(s)
		"cbm_cassette":
			out = _cassette_plug(s)
		"amiga1000_keyboard_plug":
			out = modular_plug(s)
		_:
			return {}
	var paint: Dictionary = out["paint"]
	var mesh := ArrayMesh.new()
	for r: String in roles:
		var st := sts[r] as SurfaceTool
		var arrays := st.commit_to_arrays()
		if typeof(arrays[Mesh.ARRAY_VERTEX]) != TYPE_PACKED_VECTOR3_ARRAY or (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			continue
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _role_material(r, paint))
	var built := {"mesh": mesh, "exit": out["exit"], "size": out["size"], "tris": s.tris}
	_plugs[connector] = built
	print("[Connectors] built the %s plug: %d triangles" % [connector, s.tris])
	return built


static func _role_material(role: String, paint: Dictionary) -> StandardMaterial3D:
	var col: Color = paint.get(role, {"metal": Color8(176, 176, 170), "core": Color8(22, 22, 22), "cavity": Color(0.02, 0.02, 0.02),
		"pin": Color8(200, 190, 160), "gold": Color8(212, 175, 90)}.get(role, Color.GRAY))
	var key := "%s|%s" % [role, col.to_html()]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.6
	match role:
		"metal", "pin", "gold":
			m.metallic = 0.8
			m.roughness = 0.35
		"cavity":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		"clear":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.1
	_mats[key] = m
	return m


## The rings round a strain relief or a DIN's body: `n` rings `w` wide standing `proud` over a
## round body of radius r(z) from z0 back.
static func _rings(s: Sink, role: String, r0: float, r1: float, z0: float, z1: float, n: int, w: float, proud: float) -> void:
	for i in n:
		var t := (float(i) + 0.5) / float(n)
		var z := lerpf(z0, z1, t)
		var r := lerpf(r0, r1, t) + proud
		post(s, role, Vector2.ZERO, r, z + w * 0.5, z - w * 0.5, 16, -1.0, false)


## The Amiga 1010's DB-23 male plug (commodore/amiga/floppy-drive `pshell`, `hood`, `screws`):
## the origin on the insulator's face (where the DISK DRIVE port's female shell stops); the
## nickel pin shell 6.0 off its 50.27 flange, 23 pins standing to 1.4 under its mouth; the
## die-cast gray hood behind: shoulders over the screws, the raised front bar, the body drawing
## in 27 x 15 to 22 x 13 at 41 behind the flange, the cord's boss 12 across; the two knurled
## screw knobs behind the shoulders.
static func _db23_plug(s: Sink) -> Dictionary:
	var spec: Dictionary = DSUB["B23"]
	var inner := [36.19 - 0.4, 8.36 - 0.4, 2.3]
	var outer := [36.19, 8.36, 2.5]
	var mouth := MALE_INS
	var fl := mouth - 6.0
	var po := d_outline(outer[0], outer[1], outer[2])
	var pi_ := d_outline(inner[0], inner[1], inner[2])
	walls(s, "metal", po, fl, mouth)
	band(s, "metal", po, pi_, mouth)
	walls(s, "metal", pi_, 0.0, mouth, true)
	face(s, "core", pi_, 0.0)
	for c: Vector2 in dsub_contacts("B23"):
		post(s, "gold", c, PIN_D * 0.5, 0.0, mouth - PIN_TOP)
	var f: Array = spec["flange"]
	var plate := rrect(float(f[0]), float(f[1]), 1.0, 2)
	slab(s, "metal", plate, fl - FLANGE_T, fl)
	for sx: float in [-1.0, 1.0]:
		post(s, "metal", Vector2(sx * float(f[2]) * 0.5, 0.0), 1.4, fl - 0.2, fl + 0.3, 8)
	var hood := fl - FLANGE_T
	# The shoulders (the flange's outline, 5 deep), the front bar over the middle, the body.
	slab(s, "body", rrect(float(f[0]) - 0.4, float(f[1]) - 0.2, 1.6, 2), hood - 5.0, hood, true)
	slab(s, "body", rrect(38.0, 16.0, 1.5, 2, Vector2(0.0, 1.75)), hood - 9.0, hood + 0.01, true)
	var body_front := rrect(27.0, 15.0, 1.6, 2)
	var body_back := rrect(22.0, 13.0, 1.6, 2)
	_loft(s, "body", body_back, hood - 41.0, body_front, hood - 5.0)
	face(s, "body", body_back, hood - 41.0, true)
	post(s, "body", Vector2.ZERO, 6.0, hood - 41.0, hood - 46.0, 16)
	# The assembly screw on top and the ribbed plate near the rear.
	var top := 7.5
	for i in 3:
		var z := hood - 33.0 - 2.0 + 2.0 * float(i)
		box(s, "body", Vector3(-8.0, top - 0.6, z - 0.45), Vector3(8.0, top - 0.6 + 0.9, z + 0.45), ["-y"])
	# The knurled knobs behind the shoulders.
	for sx: float in [-1.0, 1.0]:
		var at := Vector2(sx * float(f[2]) * 0.5, 0.0)
		post(s, "metal", at, 3.3, hood - 5.0, hood - 11.0, 12, -1.0, false)
		post(s, "metal", at, 2.6, hood - 11.0, hood - 11.6, 12)
	return {"exit": Transform3D(Basis.IDENTITY, Vector3(0, 0, hood - 46.0) * MM),
		"size": Vector3(float(f[0]), 16.0, -(hood - 46.0)) * MM,
		"paint": {"body": Color8(150, 152, 154), "metal": Color8(130, 132, 134), "gold": Color8(212, 175, 90)}}


## A loft between two outlines of the same count, from (a at za) to (b at zb), facing out.
static func _loft(s: Sink, role: String, a: PackedVector2Array, za: float, b: PackedVector2Array, zb: float) -> void:
	var pa := _ccw(a.duplicate())
	var pb := _ccw(b.duplicate())
	for i in pa.size():
		var j := (i + 1) % pa.size()
		var e := pa[j] - pa[i]
		var o := Vector2(e.y, -e.x).normalized()
		var n := Vector3(o.x, o.y, 0.0)
		var slope := (pb[i] - pa[i]).dot(o) / (zb - za) if absf(zb - za) > 1e-6 else 0.0
		n = Vector3(o.x, o.y, -slope).normalized()
		s.quad(role, Vector3(pa[i].x, pa[i].y, za), Vector3(pa[j].x, pa[j].y, za), Vector3(pb[j].x, pb[j].y, zb),
			Vector3(pb[i].x, pb[i].y, zb), n)


## The serial bus's 6-pin DIN plug (commodore/c64/serial-plug): the nickel skirt 13.2 across
## 9.5 into the socket with its key channel on top (+Y), the black insert 1.5 inside its mouth
## and six pins 1.45 across; the black body 18.5 across and 50 long, its nose rounded, fine
## rings over its back, the ringed strain relief 22 long to the cord.
static func _serial_plug(s: Sink) -> Dictionary:
	var rs := float(DIN_SKIRT[0]) * 0.5
	var rin := rs - float(DIN_SKIRT[1])
	var sl := float(DIN_SKIRT[2])
	var po := circle(rs, 16)
	var pi_ := circle(rin, 16)
	walls(s, "metal", po, 0.0, sl)
	band(s, "metal", po, pi_, sl)
	walls(s, "metal", pi_, sl - 1.5, sl, true)
	face(s, "core", pi_, sl - 1.5)
	for c: Vector2 in din_spots("240-6", true):
		post(s, "metal", c, DIN_PIN * 0.5, sl - 1.5, sl - 0.2, 6, DIN_PIN * 0.2)
	# The key channel pressed into the skirt's top: a dark groove 1.4 wide.
	box(s, "core", Vector3(-0.7, rs - 0.38, 0.2), Vector3(0.7, rs + 0.02, sl), ["-y", "-z"])
	# The body: the rounded nose, the barrel, the rings and the relief.
	var r := 9.25
	post(s, "body", Vector2.ZERO, rs + 0.6, 0.0, 0.0001, 16, r - 1.8, false)
	face(s, "body", circle(r - 1.8, 16), 0.0)
	post(s, "body", Vector2.ZERO, r - 1.8, 0.0, -0.6, 16, r - 0.5, false)
	post(s, "body", Vector2.ZERO, r - 0.5, -0.6, -1.8, 16, r, false)
	post(s, "body", Vector2.ZERO, r, -1.8, -37.5, 16, r, false)
	post(s, "body", Vector2.ZERO, r, -37.5, -50.0, 16, 8.8, false)
	_rings(s, "body", r - 0.3, 8.5, -38.0, -49.0, 7, 0.7, 0.3)
	face(s, "body", circle(8.8, 16), -50.0, true)
	post(s, "body", Vector2.ZERO, 6.2, -50.0, -54.0, 16, 4.0, false)
	post(s, "body", Vector2.ZERO, 4.0, -54.0, -58.0, 16, 6.2, false)
	post(s, "body", Vector2.ZERO, 6.2, -58.0, -72.0, 16, 5.9, true)
	_rings(s, "cavity", 5.95, 5.95, -60.0, -70.0, 4, 1.0, 0.02)
	return {"exit": Transform3D(Basis.IDENTITY, Vector3(0, 0, -72.0) * MM), "size": Vector3(18.5, 18.5, 50.0) * MM,
		"paint": {"body": Color8(32, 32, 33), "metal": Color8(196, 196, 196), "core": Color8(20, 20, 20)}}


## The Datasette's 12-way edge plug (commodore/c64/datasette-plug): the light gray head 35 x 12
## and 42 long, the rim round its 31.5 x 8.4 mouth, the light contact insert over the board's
## dark slot with the six lower contacts glinting in it, the key, the ribbed grip on top and
## the screw; the narrower rear part 22 x 11 to 63 behind the face, the cord out of its end.
static func _cassette_plug(s: Sink) -> Dictionary:
	var head := rrect(35.0, 12.0, 1.5, 2)
	var mouth := rrect(31.5, 8.4, 0.6, 2)
	walls(s, "body", head, -42.0, -0.8)
	_loft(s, "body", head, -0.8, rrect(33.4, 10.4, 0.8, 2), 0.0)
	band(s, "body", rrect(33.4, 10.4, 0.8, 2), mouth, 0.0)
	face(s, "body", head, -42.0, true)
	walls(s, "body", mouth, -0.8, 0.0, true)
	# Inside the mouth: the light insert over the upper part, the dark slot under it, the
	# lower contacts, and the key between contacts 2 and 3.
	box(s, "light", Vector3(-15.75, -0.3, -1.6), Vector3(15.75, 4.2, -0.8), ["-z", "+y", "+x", "-x"])
	var slot := rrect(31.5, 4.5, 0.0, 0, Vector2(0.0, -1.95))
	face(s, "cavity", slot, -1.6)
	for i in 6:
		var x := (float(i) - 2.5) * 3.96
		box(s, "gold", Vector3(x - 0.9, -2.8, -1.58), Vector3(x + 0.9, -2.4, -1.0), ["-z"])
	box(s, "light", Vector3(-4.6, -4.2, -1.6), Vector3(-3.4, -0.3, -0.9), ["-z"])
	# The grip: ribs on the head's top, the screw behind them.
	for i in 8:
		var z := -8.0 - 1.4 * float(i)
		box(s, "body", Vector3(-8.0, 6.0, z - 0.4), Vector3(8.0, 6.35, z + 0.4), ["-y"])
	dot(s, "core", Vector2(9.0, -26.0), 1.6, 0.0, 10)
	# The rear part, its ribs, the cord's exit.
	var rear := rrect(22.0, 11.0, 1.5, 2)
	slab(s, "body", rear, -63.0, -42.0 + 0.01, false)
	for i in 5:
		var z := -48.0 - 1.4 * float(i)
		box(s, "body", Vector3(-6.0, 5.5, z - 0.4), Vector3(6.0, 5.8, z + 0.4), ["-y"])
	dot(s, "cavity", Vector2.ZERO, 2.6, -63.04, 12)
	# The screw: a dark recess on the head's top.
	var at := Vector3(0.0, 6.0, -36.0)
	for i in 8:
		var a0 := TAU * float(i) / 8.0
		var a1 := TAU * float(i + 1) / 8.0
		s.tri("core", at + Vector3(0, 0.02, 0), at + Vector3(cos(a0) * 1.8, 0.02, sin(a0) * 1.8),
			at + Vector3(cos(a1) * 1.8, 0.02, sin(a1) * 1.8), Vector3.UP)
	return {"exit": Transform3D(Basis.IDENTITY, Vector3(0, 0, -63.0) * MM), "size": Vector3(35.0, 12.0, 63.0) * MM,
		"paint": {"body": Color8(178, 176, 167), "light": Color8(214, 212, 204), "gold": Color8(212, 175, 90),
			"core": Color8(70, 70, 68)}}


## The A1000 keyboard's 4P4C plug (commodore/amiga1000/keyboard-plug, L-com TSP3044): the
## origin on its axis 8.4 behind the tip (the jack's face when latched home); the clear body
## 7.62 x 6.6 from the tip back 12.32, its contact slots on the -Y side with the four gold
## blades in them, the latch on +Y flexing back from a root ahead of the body to its tab, the
## four coloured wires seen through it and the light gray cord's stub out of its entry.
static func modular_plug(s: Sink) -> Dictionary:
	var tip := 8.4
	var back := tip - 12.32
	var w := 7.62 * 0.5
	var h := 6.6 * 0.5
	var body := rrect(7.62, 6.6, 0.45, 2)
	slab(s, "clear", body, back, tip - 1.16, false)
	box(s, "clear", Vector3(-w, -h, tip - 1.16), Vector3(w, -h + 3.7, tip), ["-z"])
	for i in 4:
		var x := (float(i) - 1.5) * 1.016
		box(s, "gold", Vector3(x - 0.17, -h - 0.02, tip - 4.3), Vector3(x + 0.17, -h + 2.6, tip - 0.25), ["+y"])
	for i in 4:
		var x := (float(i) - 1.5) * 1.016
		var col: String = ["wire_black", "wire_red", "wire_green", "wire_yellow"][i]
		post(s, col, Vector2(x, -0.4), 0.42, back + 0.2, tip - 1.4, 6, -1.0, false)
	# The latch: its root block ahead of the body's top, the blade rising back to the catch,
	# then the tab.
	var lw := 4.98 * 0.5
	box(s, "clear", Vector3(-lw, h, tip - 2.18), Vector3(lw, h + 1.12, tip - 1.16))
	_blade(s, Vector3(0, h + 1.12, tip - 2.18), Vector3(0, h + 2.75, tip - 7.04), lw, 0.64)
	_blade(s, Vector3(0, h + 2.75, tip - 7.04), Vector3(0, h + 2.22, tip - 9.45), 2.54 * 0.5, 0.64)
	_blade(s, Vector3(0, h + 2.22, tip - 9.45), Vector3(0, h + 4.97, tip - 12.96), 2.54 * 0.5, 0.64)
	# The cord's stub out of the entry.
	box(s, "rubber", Vector3(-2.3, -1.2, back - 6.0), Vector3(2.3, 1.2, back), ["+z"])
	return {"exit": Transform3D(Basis.IDENTITY, Vector3(0, 0, back - 6.0) * MM), "size": Vector3(7.62, 6.6 + 4.97, -(back - 6.0)) * MM,
		"paint": MODULAR_PAINT}


## The Amiga tank mouse's DE-9 plug (commodore/amiga/mouse-plug), in ControllerPlug's frame
## (the origin on the computer's pin shell mouth, the D along +Z, wide side +Y): the metal
## socket shell to 5.6 ahead with the insert's nine holes 1.0 under its lip, molded into
## its front face 0.57 behind the origin. "a500": the straight hood 22 -> 20.4 x 12.5 and 44
## long, the ribbed panel and the C= well on its top, the ringed relief. "a1000": the
## lopsided right-angle block 23 x 20 with the ringed neck leaning 32 degrees down and
## outboard (+X). {mesh, exit (README CordExit), tris}. Built once per edition.
static func amiga_mouse_plug(edition: String) -> Dictionary:
	var key := "amiga_mouse_" + edition
	if _plugs.has(key):
		return _plugs[key]
	var roles := ["body", "groove", "metal", "core", "cavity"]
	var sts := {}
	for r: String in roles:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		sts[r] = st
	var s := Sink.new(sts, Transform3D.IDENTITY)
	var front := -0.57
	# The nose: the female DE-9's socket shell, its lip at 5.6, the insert 1.0 under it.
	var outer: Array = DSUB["E"]["female"]
	var inner := d_offset(outer, -DSUB_SHEET)
	var po := d_outline(outer[0], outer[1], outer[2])
	var pi_ := d_outline(inner[0], inner[1], inner[2])
	walls(s, "metal", po, front, MALE_INS)
	band(s, "metal", po, pi_, MALE_INS)
	walls(s, "metal", pi_, MALE_INS - FEMALE_INS, MALE_INS, true)
	face(s, "core", pi_, MALE_INS - FEMALE_INS)
	for c: Vector2 in dsub_contacts("E"):
		dot(s, "cavity", Vector2(-c.x, c.y), SOCKET_D * 0.5, MALE_INS - FEMALE_INS + 0.04, 6)
	var exit: Transform3D
	var hood_color: Color
	if edition == "a1000":
		hood_color = Color8(170, 163, 148)
		var prof := _fillet([Vector2(-11.5, -23.0), Vector2(-2.0, -31.0), Vector2(11.5, -31.0), Vector2(11.5, 6.0), Vector2(-11.5, 6.0)],
			[1.5, 1.0, 2.0, 2.5, 2.5], 2)
		slab(s, "body", prof, front - 20.0, front, false)
		dot(s, "cavity", Vector2(0.0, -2.0), 0.65, front - 20.04, 8)
		# The neck: out of the bottom's flat at x 7, leaning 32 degrees toward +X, three rings.
		var d := Vector3(sin(deg_to_rad(32.0)), -cos(deg_to_rad(32.0)), 0.0)
		var root := Vector3(7.0, -31.0, front - 10.0)
		var ns := Sink.new(sts, Transform3D(Basis.looking_at(d, Vector3.BACK), root * MM))
		post(ns, "body", Vector2.ZERO, 4.5, 4.0, -3.6, 16, -1.0, false)
		var z := -3.6
		for i in 3:
			post(ns, "groove", Vector2.ZERO, 3.0, z, z - 1.0, 12, -1.0, false)
			z -= 1.0
			var r := lerpf(4.5, 4.3, float(i + 1) / 3.0)
			post(ns, "body", Vector2.ZERO, r, z, z - 1.8, 16, -1.0, i == 2)
			z -= 1.8
		exit = Transform3D(Basis.looking_at(d, Vector3.BACK), (root + d * 11.35) * MM)
	else:
		hood_color = Color8(180, 176, 162)
		var f0 := rrect(22.0, 12.5, 2.5, 2)
		var f1 := rrect(20.4, 12.5, 2.5, 2)
		var back := front - 44.0
		_loft(s, "body", f1, back, f0, front)
		face(s, "body", f0, front)
		face(s, "body", f1, back, true)
		# The ribbed panel: 17 ribs at 1.2 across the top from 18.2 to 40 behind the front, the
		# grooves between them dark; the C= well in front of it.
		var top := 6.25 + 0.03
		for i in 16:
			var zc := front - 18.2 - 0.6 - 1.2 * float(i) - 0.6
			s.quad("groove", Vector3(-8.0, top, zc - 0.3), Vector3(8.0, top, zc - 0.3), Vector3(8.0, top, zc + 0.3),
				Vector3(-8.0, top, zc + 0.3), Vector3.UP)
		var wz := front - 14.5
		s.quad("groove", Vector3(-3.4, top, wz - 3.4), Vector3(3.4, top, wz - 3.4), Vector3(3.4, top, wz + 3.4),
			Vector3(-3.4, top, wz + 3.4), Vector3.UP)
		# The C= head raised in the well: the C's ring opening toward -X, and its two flags.
		var mark := top + 0.03
		for k in 8:
			var a0 := deg_to_rad(-135.0 + 270.0 * float(k) / 8.0)
			var a1 := deg_to_rad(-135.0 + 270.0 * float(k + 1) / 8.0)
			var u0 := Vector2(cos(a0 + PI), sin(a0 + PI))
			var u1 := Vector2(cos(a1 + PI), sin(a1 + PI))
			s.quad("body", Vector3(u0.x * 2.3, mark, wz + u0.y * 2.3), Vector3(u1.x * 2.3, mark, wz + u1.y * 2.3),
				Vector3(u1.x * 1.4, mark, wz + u1.y * 1.4), Vector3(u0.x * 1.4, mark, wz + u0.y * 1.4), Vector3.UP)
		for sz: float in [-0.55, 0.55]:
			s.quad("body", Vector3(-2.3, mark, wz + sz - 0.35), Vector3(-0.6, mark, wz + sz - 0.35), Vector3(-0.6, mark, wz + sz + 0.35),
				Vector3(-2.3, mark, wz + sz + 0.35), Vector3.UP)
		# The relief: the collar, the sleeve, the ring at its end.
		post(s, "body", Vector2.ZERO, 3.6, back, back - 1.8, 16, -1.0, false)
		post(s, "body", Vector2.ZERO, 3.1, back - 1.8, back - 13.3, 16, 2.7, false)
		post(s, "body", Vector2.ZERO, 3.1, back - 13.3, back - 14.8, 16, -1.0, true)
		exit = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, back - 14.15) * MM)
	var paint := {"body": hood_color, "groove": hood_color.darkened(0.3), "metal": Color8(176, 176, 170), "core": Color8(22, 22, 22)}
	var mesh := ArrayMesh.new()
	for r: String in roles:
		var arrays := (sts[r] as SurfaceTool).commit_to_arrays()
		if typeof(arrays[Mesh.ARRAY_VERTEX]) != TYPE_PACKED_VECTOR3_ARRAY or (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			continue
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _role_material(r, paint))
	var built := {"mesh": mesh, "exit": exit, "tris": s.tris}
	_plugs[key] = built
	print("[Connectors] built the %s mouse's DE-9 plug: %d triangles" % [edition, s.tris])
	return built


## A flat strip `t` thick and 2*hw wide from a to b (its top face up, the ends open).
static func _blade(s: Sink, a: Vector3, b: Vector3, hw: float, t: float) -> void:
	var d := (b - a).normalized()
	var up := Vector3.RIGHT.cross(d).normalized()
	if up.y < 0.0:
		up = -up
	var x := Vector3(hw, 0, 0)
	var o := up * t
	s.quad("clear", a - x, a + x, b + x, b - x, up)
	s.quad("clear", a - x - o, a + x - o, b + x - o, b - x - o, -up)
	s.quad("clear", a + x, b + x, b + x - o, a + x - o, Vector3.RIGHT)
	s.quad("clear", a - x, b - x, b - x - o, a - x - o, Vector3.LEFT)
