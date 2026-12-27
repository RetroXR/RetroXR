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
	"A": {"male": [25.12, 8.23, 2.72], "female": [24.66, 7.90, 2.54], "rows": [8, 7], "pitch": 2.7432, "row": 2.8448,
		"flange": [39.14, 12.55, 33.32]},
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
	"270-7": [-135.0, -90.0, -45.0, 0.0, 45.0, 90.0, 135.0], "180": [-90.0, -45.0, 0.0, 45.0, 90.0]}
const DIN_MIDDLE := {"262": true, "240-6": true, "240": false, "270-7": false, "180": false}
## DINs whose pins are on no one circle (common/din.py SPOTS, as a socket's face is seen): the
## Atari ST's Monitor (13) and Floppy Disk (14).
const DIN_SPOTS := {
	"13": [Vector2(-3.82, 2.6), Vector2(-1.27, 2.6), Vector2(1.27, 2.6), Vector2(3.82, 2.6), Vector2(-3.82, 0.06),
		Vector2(-1.27, 0.06), Vector2(1.27, 0.06), Vector2(3.82, 0.06), Vector2(-3.82, -2.45), Vector2(-1.27, -2.45),
		Vector2(1.27, -2.45), Vector2(3.82, -2.45), Vector2(0.0, -4.45)],
	"14": [Vector2(-3.65, 4.25), Vector2(3.65, 4.25), Vector2(-4.9, 1.3), Vector2(4.9, 1.3), Vector2(-4.9, -1.0),
		Vector2(4.9, -1.0), Vector2(-4.1, -3.2), Vector2(4.1, -3.2), Vector2(-2.25, -4.8), Vector2(2.25, -4.8),
		Vector2(0.0, -5.25), Vector2(-2.0, 0.85), Vector2(2.0, 0.85), Vector2(0.0, -1.0)]}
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
	"wire_yellow": Color8(210, 180, 40), "wire_white": Color8(225, 225, 220), "wire_blue": Color8(40, 70, 170),
	"wire_orange": Color8(220, 120, 30), "wire_brown": Color8(110, 70, 40), "wire_orange_white": Color8(235, 200, 160),
	"wire_green_white": Color8(190, 225, 195), "wire_blue_white": Color8(190, 200, 235), "wire_brown_white": Color8(215, 200, 185)}
## Modular plugs by contact count (FCC 47 CFR 68.500 sizes): the body's w x h, the contact
## pitch, the latch's width, the cord's flat width, and the wires' roles in contact order
## (4P4C: the A1000 keyboard plug's; 6P6C: USOC; 8P8C: T568B).
const MODULAR_PLUGS := {
	4: {"contacts": 4, "w": 7.62, "h": 6.6, "pitch": 1.016, "latch": 4.98, "cord": 4.6,
		"wires": ["wire_black", "wire_red", "wire_green", "wire_yellow"]},
	6: {"contacts": 6, "w": 9.65, "h": 6.6, "pitch": 1.016, "latch": 4.98, "cord": 6.0,
		"wires": ["wire_white", "wire_black", "wire_red", "wire_green", "wire_yellow", "wire_blue"]},
	8: {"contacts": 8, "w": 11.68, "h": 6.6, "pitch": 1.02, "latch": 5.6, "cord": 7.6,
		"wires": ["wire_orange_white", "wire_orange", "wire_green_white", "wire_blue", "wire_blue_white", "wire_green",
			"wire_brown_white", "wire_brown"]},
}
## The square 5-pin DIN plug (square_din_plug; commodore/common/square_din.py's plug, the
## DP-215's drawing): the pins' middles on the insert's face, +Y the rib's side (the socket's
## SQ_SLOTS seen from behind, x mirrored), their diameter, and the groove pressed into the
## skirt's top wall [width at the outer face, depth, floor width] and where it ends, rounded,
## short of the hood.
const SQUARE_DIN_PLUG_PINS := [Vector2(3.1, 3.0), Vector2(-3.1, 3.0), Vector2(2.4, -2.45), Vector2(-2.4, -2.45), Vector2(0.0, 0.9)]
const SQUARE_DIN_PLUG_PIN := 1.5
const SQUARE_DIN_PLUG_GROOVE := [3.5, 0.9, 1.8]
const SQUARE_DIN_PLUG_GROOVE_END := 1.5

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
## `pitch` / `row` (> 0) override the shell's own spacing (a molded plug's holes).
static func dsub_contacts(size: String, pitch := -1.0, row := -1.0) -> Array[Vector2]:
	var spec: Dictionary = DSUB[size]
	var rows: Array = spec["rows"]
	var p := float(spec["pitch"]) if pitch <= 0.0 else pitch
	var r := float(spec["row"]) if row <= 0.0 else row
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
	if DIN_SPOTS.has(layout):
		for at: Vector2 in DIN_SPOTS[layout]:
			out.append(Vector2(at.x * sx, at.y))
		return out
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
	var hole := 1.5 if DIN_SPOTS.has(layout) else DIN_HOLE
	for c: Vector2 in din_spots(layout):
		dot(s, "cavity", c, hole * 0.5, -core_back + 0.04, 8)
		dot(s, "pin", c, DIN_HOLE * 0.22, -core_back + 0.07, 6)


# ── the 8-pin mini-DIN ──────────────────────────────────────────────────────────

## common/minidin.py: the contacts as a SOCKET's face is seen, key up (a plug's face is the mirror);
## the socket's shield bore and insert, the plug's skirt [across, wall, length].
const MINI_DIN_8 := [Vector2(-1.93, 1.62), Vector2(0.0, 1.62), Vector2(1.93, 1.62), Vector2(-2.48, -0.32),
	Vector2(0.3, -0.32), Vector2(2.48, -0.32), Vector2(-1.0, -2.25), Vector2(1.0, -2.25)]
const MINI_DIN_BORE := 9.4
const MINI_DIN_CORE := 7.7
const MINI_DIN_SKIRT := [9.0, 0.3, 6.3]


## The socket at the bottom of a round hole of radius `hole`: its face at z 0, the skirt's ring cut
## in it, the insert with its holes.
static func mini_din_socket(s: Sink, hole: float) -> void:
	var bore := circle(MINI_DIN_BORE * 0.5, 24)
	band(s, "core", circle(hole, 24), circle(MINI_DIN_BORE * 0.5 + 0.4, 24), -0.3)
	band(s, "metal", circle(MINI_DIN_BORE * 0.5 + 0.4, 24), bore, 0.0)
	walls(s, "metal", bore, -5.0, 0.0, true)
	face(s, "cavity", bore, -5.0)
	slab(s, "core", circle(MINI_DIN_CORE * 0.5, 20), -5.0, -1.2)
	box(s, "cavity", Vector3(-0.72, 2.9, -1.3), Vector3(0.72, 3.8, -1.17), ["-z"])
	for c: Vector2 in MINI_DIN_8:
		dot(s, "cavity", c, 0.5, -1.16, 8)


# ── Atari's SIO ────────────────────────────────────────────────────────────────

## Atari's 13-pin serial connector, by its own drawing (RetroXR-models atari/800xl/common/sio.py):
## the receptacle's block, its mouth (as wide as this at the foot, its sides leaning in 10 degrees
## to the top) and the mouth's foot from the block's middle; its pins, SEVEN along the wide foot
## and six over them, their tips behind the face.
const SIO_BLOCK := Vector2(31.37, 14.99)
const SIO_MOUTH := Vector2(29.21, 11.43)
const SIO_FOOT := -5.59
const SIO_PITCH := 3.556
const SIO_ROWS := [-1.4, 1.65]
const SIO_PIN_R := 0.51
const SIO_TIP := 2.8


## The 13 contacts' middles, +Y toward the row of six; the two faces are each other's mirror,
## the same set.
static func sio_spots() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i in 7:
		out.append(Vector2((float(i) - 3.0) * SIO_PITCH, SIO_ROWS[0]))
	for i in 6:
		out.append(Vector2((float(i) - 2.5) * SIO_PITCH, SIO_ROWS[1]))
	return out


## The receptacle: a black block of `outer`, its mouth `depth` deep with the pins standing in it,
## its sides drawn `proud` back from the face.
static func sio_socket(s: Sink, proud: float, depth: float, outer := SIO_BLOCK) -> void:
	var foot := SIO_MOUTH.x * 0.5
	var top := foot - SIO_MOUTH.y * tan(deg_to_rad(DSUB_SLOPE))
	var y1 := SIO_FOOT + SIO_MOUTH.y
	var mouth := _fillet([Vector2(-foot, SIO_FOOT), Vector2(foot, SIO_FOOT), Vector2(top, y1), Vector2(-top, y1)], [1.0, 1.0, 1.0, 1.0], 2)
	var block := rrect(outer.x, outer.y, 1.0, 2)
	walls(s, "core", block, -proud, 0.0)
	band(s, "core", block, mouth, 0.0)
	walls(s, "core", mouth, -depth, 0.0, true)
	face(s, "cavity", mouth, -depth)
	for at in sio_spots():
		post(s, "metal", at, SIO_PIN_R, -depth, -SIO_TIP)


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


# ── building a mesh ────────────────────────────────────────────────────────────

## The roles every built mesh offers a builder (plus whatever its paint names).
const MESH_ROLES := ["body", "groove", "metal", "core", "cavity", "pin", "light", "clear", "gold", "rubber"]


## One ArrayMesh from a builder: `draw` is called with a Sink (in `frame`, metres) holding a
## SurfaceTool for every MESH_ROLES role and every key of `paint`, and may return a
## Dictionary; a surface per role drawn, each on _role_material(role, paint). Returns what
## `draw` returned plus {"mesh", "tris"}. How a host with no SurfaceTools of its own wears a
## connector (MultiAvPort's drawn DIN socket):
##   var b := ConnectorShapes.mesh_of(func(s: ConnectorShapes.Sink) -> Dictionary:
##       ConnectorShapes.din_socket(s, "262", 0.8, 0.5)
##       return {})
static func mesh_of(draw: Callable, paint := {}, frame := Transform3D.IDENTITY) -> Dictionary:
	var roles: Array = MESH_ROLES.duplicate()
	for k: String in paint:
		if not roles.has(k):
			roles.append(k)
	var sts := {}
	for r: String in roles:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		sts[r] = st
	var s := Sink.new(sts, frame)
	var got: Variant = draw.call(s)
	var out: Dictionary = got if got is Dictionary else {}
	var colors: Dictionary = paint.duplicate()
	colors.merge(out.get("paint", {}) as Dictionary, true)
	var mesh := ArrayMesh.new()
	for r: String in roles:
		var arrays := (sts[r] as SurfaceTool).commit_to_arrays()
		if typeof(arrays[Mesh.ARRAY_VERTEX]) != TYPE_PACKED_VECTOR3_ARRAY or (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			continue
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _role_material(r, colors))
	out["mesh"] = mesh
	out["tris"] = s.tris
	return out


# ── generic plugs ──────────────────────────────────────────────────────────────
#
# Each draws one kind of plug into a Sink in the plug frame (the mating stop at z 0, the
# connector on +Z, the cord leaving -Z, +Y the key / the D's wide side) and returns
# {"exit": the CordExit transform (metres, plug frame: -Z the way the cord goes), "size":
# the box a collider fits from the origin back (metres), "tris": triangles drawn}. `opts`
# overrides the defaults, named in each one's note. The Commodore and Amiga plugs further
# down are presets over them; a new console's plug should be one too.

static func _f(opts: Dictionary, key: String, def: float) -> float:
	return float(opts.get(key, def))


## A strain relief out of z along -Z: `segs` [r at its start, r at its end, length], the
## last capped. Returns the z it ends at.
static func _relief(s: Sink, role: String, z: float, segs: Array) -> float:
	for i in segs.size():
		var g: Array = segs[i]
		post(s, role, Vector2.ZERO, float(g[0]), z, z - float(g[2]), 16, float(g[1]), i == segs.size() - 1)
		z -= float(g[2])
	return z


## Rings round a relief that starts at z0: [n, first ring's start behind z0, pitch, r of the
## first, r's step, width].
static func _relief_rings(s: Sink, role: String, z0: float, spec: Array) -> void:
	for i in int(spec[0]):
		var z := z0 - float(spec[1]) - float(spec[2]) * float(i)
		post(s, role, Vector2.ZERO, float(spec[3]) + float(spec[4]) * float(i), z, z - float(spec[5]), 16, -1.0, false)


## Two knurled thumbscrew knobs `spacing` apart on X, from z back `len` (and a 0.6 cap).
static func _thumbscrews(s: Sink, spacing: float, z: float, len := 6.0, r := 3.3) -> void:
	for sx: float in [-1.0, 1.0]:
		var at := Vector2(sx * spacing * 0.5, 0.0)
		post(s, "metal", at, r, z, z - len, 12, -1.0, false)
		post(s, "metal", at, r - 0.7, z - len, z - len - 0.6, 12)


## A D-sub plug of `size` ("E" the DE-9, "B" the DB-25, "B23" the Amiga's DB-23).
##   male: the metal pin shell round the pins, the flange and its two screw bosses behind;
##     the origin on the insulator's face, where a female socket's shell stops. opts
##     "shell" the shell's OUTSIDE [w, h, corner r] (default: clearing the female socket's
##     shell by 0.09 a side), "sheet" its wall (DSUB_SHEET), "nose" how far its lip stands
##     out (MALE_INS), "flange_at" the flange's face behind the lip (6.0), "pin_role".
##   female: the socket shell round the insert's holes, its lip `nose` (MALE_INS) out, its
##     root at "front" (-0.57): the origin is where the computer's pin shell's mouth lands.
##     opts "molded" true: one plastic D ("light", sharp corners, `nose` 6.0, root at 0)
##     with the holes on its face (the 1351's); "pitch"/"row" the holes' spacing.
## The hood (opts "hood"): "straight" (a ribbed body tapering back, the relief out of its
## end), "right_angle" (a block, the cord out of a neck at its bottom), "diecast"
## (shoulders, a front bar, a body drawing in, a boss; thumbscrews by default), "block" (a
## collar, a front block, a box hood with flutes), "none". "screws": true puts thumbscrews
## behind a male's flange holes. Each style's own numbers are in _dsub_hood_*.
##   ConnectorShapes.dsub_plug(s, "E", true, {"hood": "straight", "screws": true})
static func dsub_plug(s: Sink, size: String, male: bool, opts := {}) -> Dictionary:
	var t0 := s.tris
	var spec: Dictionary = DSUB[size]
	var fl_spec: Array = spec["flange"]
	var hz := 0.0
	var has_flange := false
	if male:
		var sheet := _f(opts, "sheet", DSUB_SHEET)
		var outer: Array = opts.get("shell", d_offset(d_offset(spec["female"], 0.09), sheet))
		var inner := d_offset(outer, -sheet)
		var mouth := _f(opts, "nose", MALE_INS)
		var fl := mouth - _f(opts, "flange_at", 6.0)
		var po := d_outline(outer[0], outer[1], outer[2])
		var pi_ := d_outline(inner[0], inner[1], inner[2])
		walls(s, "metal", po, fl, mouth)
		band(s, "metal", po, pi_, mouth)
		walls(s, "metal", pi_, 0.0, mouth, true)
		face(s, "core", pi_, 0.0)
		for c: Vector2 in dsub_contacts(size):
			post(s, str(opts.get("pin_role", "pin")), c, PIN_D * 0.5, 0.0, mouth - PIN_TOP)
		var plate := rrect(float(fl_spec[0]), float(fl_spec[1]), 1.0, 2)
		slab(s, "metal", plate, fl - FLANGE_T, fl)
		for sx: float in [-1.0, 1.0]:
			post(s, "metal", Vector2(sx * float(fl_spec[2]) * 0.5, 0.0), 1.4, fl - 0.2, fl + 0.3, 8)
		hz = fl - FLANGE_T
		has_flange = true
	elif bool(opts.get("molded", false)):
		var outer: Array = spec["female"]
		var nose := _f(opts, "nose", 6.0)
		slab(s, "light", d_outline(outer[0], outer[1], 0.0), 0.0, nose, false)
		for c: Vector2 in dsub_contacts(size, _f(opts, "pitch", -1.0), _f(opts, "row", -1.0)):
			dot(s, "cavity", Vector2(-c.x, c.y), _f(opts, "hole_r", 0.62), nose + 0.1, 10)
		hz = 0.0
	else:
		var outer: Array = spec["female"]
		var inner := d_offset(outer, -DSUB_SHEET)
		var nose := _f(opts, "nose", MALE_INS)
		var front := _f(opts, "front", -0.57)
		var po := d_outline(outer[0], outer[1], outer[2])
		var pi_ := d_outline(inner[0], inner[1], inner[2])
		walls(s, "metal", po, front, nose)
		band(s, "metal", po, pi_, nose)
		walls(s, "metal", pi_, nose - FEMALE_INS, nose, true)
		face(s, "core", pi_, nose - FEMALE_INS)
		for c: Vector2 in dsub_contacts(size, _f(opts, "pitch", -1.0), _f(opts, "row", -1.0)):
			dot(s, "cavity", Vector2(-c.x, c.y), SOCKET_D * 0.5, nose - FEMALE_INS + 0.04, 6)
		hz = front
	var hood := str(opts.get("hood", "straight"))
	var out := {}
	match hood:
		"diecast":
			out = _dsub_hood_diecast(s, fl_spec, hz, opts)
		"straight":
			out = _dsub_hood_straight(s, hz, opts)
		"right_angle":
			out = _dsub_hood_right_angle(s, hz, opts)
		"block":
			out = _dsub_hood_block(s, hz, opts)
		_:
			out = {"exit": Transform3D(Basis.IDENTITY, Vector3(0, 0, hz) * MM),
				"size": Vector3(float(fl_spec[0]), float(fl_spec[1]), maxf(-hz, 1.0)) * MM}
	if has_flange and bool(opts.get("screws", hood == "diecast")):
		_thumbscrews(s, float(fl_spec[2]), hz - _f(opts, "screw_at", 5.0))
	out["tris"] = s.tris - t0
	return out


## The die-cast hood (the 1010's): "shoulders" [w, h, r, length] (the flange's outline less a
## little, 5 deep), "bar" [w, h, r, y, length] over the middle, "body" [front w, h, back w, h,
## r, its back behind the hood's face], "boss" [r, length], "top_ribs" [n, y, first z behind
## the face, pitch, half width]. Widths default to the 1010's scaled by the flange's.
static func _dsub_hood_diecast(s: Sink, fl: Array, hz: float, opts: Dictionary) -> Dictionary:
	var k := float(fl[0]) / 50.27
	var sh: Array = opts.get("shoulders", [float(fl[0]) - 0.4, float(fl[1]) - 0.2, 1.6, 5.0])
	slab(s, "body", rrect(float(sh[0]), float(sh[1]), float(sh[2]), 2), hz - float(sh[3]), hz, true)
	var bar: Array = opts.get("bar", [38.0 * k, 16.0, 1.5, 1.75, 9.0])
	slab(s, "body", rrect(float(bar[0]), float(bar[1]), float(bar[2]), 2, Vector2(0.0, float(bar[3]))), hz - float(bar[4]), hz + 0.01, true)
	var b: Array = opts.get("body", [27.0 * k, 15.0, 22.0 * k, 13.0, 1.6, 41.0])
	var body_front := rrect(float(b[0]), float(b[1]), float(b[4]), 2)
	var body_back := rrect(float(b[2]), float(b[3]), float(b[4]), 2)
	var bz := hz - float(b[5])
	_loft(s, "body", body_back, bz, body_front, hz - float(sh[3]))
	face(s, "body", body_back, bz, true)
	var boss: Array = opts.get("boss", [6.0, 5.0])
	var end := bz - float(boss[1])
	post(s, "body", Vector2.ZERO, float(boss[0]), bz, end, 16)
	var rb: Array = opts.get("top_ribs", [3, 7.5, 35.0, 2.0, 8.0])
	var top := float(rb[1])
	for i in int(rb[0]):
		var z := hz - float(rb[2]) + float(rb[3]) * float(i)
		box(s, "body", Vector3(-float(rb[4]), top - 0.6, z - 0.45), Vector3(float(rb[4]), top - 0.6 + 0.9, z + 0.45), ["-y"])
	return {"exit": Transform3D(Basis.IDENTITY, Vector3(0, 0, end) * MM),
		"size": Vector3(float(fl[0]), float(bar[1]), -end) * MM}


## The straight ribbed hood (the A500 tank mouse's): "hood_size" [front w, back w, h,
## length, r], "ribs" [n, first behind the face, pitch, width] as dark grooves across its top
## ("groove"; 0 for none), "relief" segments (_relief), "exit_in" how far before the
## relief's end the cord's cut face is.
static func _dsub_hood_straight(s: Sink, hz: float, opts: Dictionary) -> Dictionary:
	var hd: Array = opts.get("hood_size", [22.0, 20.4, 12.5, 44.0, 2.5])
	var f0 := rrect(float(hd[0]), float(hd[2]), float(hd[4]), 2)
	var f1 := rrect(float(hd[1]), float(hd[2]), float(hd[4]), 2)
	var back := hz - float(hd[3])
	_loft(s, "body", f1, back, f0, hz)
	face(s, "body", f0, hz)
	face(s, "body", f1, back, true)
	var rb: Array = opts.get("ribs", [16, 18.2, 1.2, 16.0])
	var top := float(hd[2]) * 0.5 + 0.03
	for i in int(rb[0]):
		var zc := hz - float(rb[1]) - float(rb[2]) * float(i + 1)
		var hw := float(rb[3]) * 0.5
		s.quad("groove", Vector3(-hw, top, zc - 0.3), Vector3(hw, top, zc - 0.3), Vector3(hw, top, zc + 0.3),
			Vector3(-hw, top, zc + 0.3), Vector3.UP)
	var end := _relief(s, "body", back, opts.get("relief", [[3.6, 3.6, 1.8], [3.1, 2.7, 11.5], [3.1, 3.1, 1.5]]))
	if opts.has("relief_rings"):
		_relief_rings(s, "body", back, opts["relief_rings"])
	return {"exit": Transform3D(Basis.IDENTITY, Vector3(0, 0, end + _f(opts, "exit_in", 0.65)) * MM),
		"size": Vector3(float(hd[0]), float(hd[2]), -back) * MM, "top": top, "front": hz}


## The right-angle block (the A1000 mouse's): "block" [w, top, bottom, depth, the lower
## corner's cut across, its cut up] (the cut on -X), "screw_hole" true, "neck" [x, lean
## (degrees toward +X), r, r at its end, rings]; the cord leaves the neck's end.
static func _dsub_hood_right_angle(s: Sink, hz: float, opts: Dictionary) -> Dictionary:
	var bk: Array = opts.get("block", [23.0, 6.0, -31.0, 20.0, 9.5, 8.0])
	var hw := float(bk[0]) * 0.5
	var top := float(bk[1])
	var bottom := float(bk[2])
	var depth := float(bk[3])
	var prof := _fillet([Vector2(-hw, bottom + float(bk[5])), Vector2(-hw + float(bk[4]), bottom), Vector2(hw, bottom),
		Vector2(hw, top), Vector2(-hw, top)], [1.5, 1.0, 2.0, 2.5, 2.5], 2)
	slab(s, "body", prof, hz - depth, hz, false)
	if bool(opts.get("screw_hole", true)):
		dot(s, "cavity", Vector2(0.0, -2.0), 0.65, hz - depth - 0.04, 8)
	var nk: Array = opts.get("neck", [7.0, 32.0, 4.5, 4.3, 3])
	var lean := deg_to_rad(float(nk[1]))
	var d := Vector3(sin(lean), -cos(lean), 0.0)
	var root := Vector3(float(nk[0]), bottom, hz - depth * 0.5)
	var basis := Basis.looking_at(d, Vector3.BACK)
	var ns := Sink.new(s.sts, s.xf * Transform3D(basis, root * MM), s.colors)
	var r0 := float(nk[2])
	post(ns, "body", Vector2.ZERO, r0, 4.0, -3.6, 16, -1.0, false)
	var z := -3.6
	var rings := int(nk[4])
	for i in rings:
		post(ns, "groove", Vector2.ZERO, r0 - 1.5, z, z - 1.0, 12, -1.0, false)
		z -= 1.0
		var r := lerpf(r0, float(nk[3]), float(i + 1) / float(rings))
		post(ns, "body", Vector2.ZERO, r, z, z - 1.8, 16, -1.0, i == rings - 1)
		z -= 1.8
	s.tris += ns.tris
	return {"exit": Transform3D(basis, (root + d * (-z - 0.65)) * MM),
		"size": Vector3(float(bk[0]), top - bottom, depth) * MM}


## The box hood (the 1351's): "collar" [w, h, length] round the D's root, "front" [w, h,
## length, x] the light front block behind it, "hood_size" [w, h, length, x], "flutes" [n,
## width, first z behind the face, pitch] dark across its top, "relief" segments,
## "relief_rings" (_relief_rings), "exit_in".
static func _dsub_hood_block(s: Sink, hz: float, opts: Dictionary) -> Dictionary:
	var col: Array = opts.get("collar", [18.0, 9.6, 0.6])
	box(s, "light", Vector3(-float(col[0]) * 0.5, -float(col[1]) * 0.5, hz - float(col[2])),
		Vector3(float(col[0]) * 0.5, float(col[1]) * 0.5, hz))
	var fr: Array = opts.get("front", [23.6, 11.4, 1.8, 0.5])
	var fz := hz - float(col[2])
	box(s, "light", Vector3(float(fr[3]) - float(fr[0]) * 0.5, -float(fr[1]) * 0.5, fz - float(fr[2])),
		Vector3(float(fr[3]) + float(fr[0]) * 0.5, float(fr[1]) * 0.5, fz))
	var hd: Array = opts.get("hood_size", [24.0, 13.0, 21.4, 0.5])
	var hz2 := fz - float(fr[2])
	var back := hz2 - float(hd[2])
	box(s, "body", Vector3(float(hd[3]) - float(hd[0]) * 0.5, -float(hd[1]) * 0.5, back),
		Vector3(float(hd[3]) + float(hd[0]) * 0.5, float(hd[1]) * 0.5, hz2))
	var fl: Array = opts.get("flutes", [7, 14.0, 6.6, 2.03])
	var y := float(hd[1]) * 0.5 + 0.05
	for i in int(fl[0]):
		var z := hz - float(fl[2]) - float(fl[3]) * float(i)
		box(s, "cavity", Vector3(float(hd[3]) - float(fl[1]) * 0.5, y - 0.1, z - 0.45), Vector3(float(hd[3]) + float(fl[1]) * 0.5, y + 0.1, z + 0.45))
	var end := _relief(s, "body", back, opts.get("relief", [[4.5, 4.5, 3.0], [4.3, 3.6, 7.5]]))
	_relief_rings(s, "body", back, opts.get("relief_rings", [4, 3.8, 1.7, 4.5, -0.25, 0.6]))
	return {"exit": Transform3D(Basis.IDENTITY, Vector3(0, 0, end + _f(opts, "exit_in", 0.65)) * MM),
		"size": Vector3(float(hd[0]), float(hd[1]), -back) * MM}


## A round DIN plug of `layout` (DIN_LAYOUTS: "240-6" the serial bus's 6-pin, "262" the
## 8-pin, "240" the 5-pin, "270-7" the 7-pin), the origin on the body's front face (it stops
## on the socket's shell), the skirt along +Z with its key channel on +Y (opts "key"), the
## insert "insert_in" (1.5) inside its mouth, the pins din_spots(layout, true).
## opts "skirt" [across, wall, length] (DIN_SKIRT); "body" "round" (a barrel "body_size"
## [across, length] with a rounded nose and "body_rings" over its back) or "boxy" ("body_size"
## [w, h, length, r]); "relief" segments (_relief), "relief_grooves" [n, from, to, r, w]
## dark rings in it, measured back from its start.
##   ConnectorShapes.din_plug(s, "262", {"body": "boxy", "body_size": [16.0, 16.0, 30.0, 2.0]})
static func din_plug(s: Sink, layout: String, opts := {}) -> Dictionary:
	var t0 := s.tris
	var sk: Array = opts.get("skirt", DIN_SKIRT)
	var rs := float(sk[0]) * 0.5
	var rin := rs - float(sk[1])
	var sl := float(sk[2])
	var ins := sl - _f(opts, "insert_in", 1.5)
	var po := circle(rs, 16)
	var pi_ := circle(rin, 16)
	walls(s, "metal", po, 0.0, sl)
	band(s, "metal", po, pi_, sl)
	walls(s, "metal", pi_, ins, sl, true)
	face(s, "core", pi_, ins)
	for c: Vector2 in din_spots(layout, true):
		post(s, "pin", c, DIN_PIN * 0.5, ins, sl - 0.2, 6, DIN_PIN * 0.2)
	if bool(opts.get("key", true)):
		box(s, "core", Vector3(-0.7, rs - 0.38, 0.2), Vector3(0.7, rs + 0.02, sl), ["-y", "-z"])
	var size: Vector3
	var back: float
	if str(opts.get("body", "round")) == "boxy":
		var bs: Array = opts.get("body_size", [16.0, 16.0, 30.0, 2.0])
		back = -float(bs[2])
		var outline := rrect(float(bs[0]), float(bs[1]), float(bs[3]), 2)
		slab(s, "body", outline, back, 0.0, false)
		size = Vector3(float(bs[0]), float(bs[1]), -back)
	else:
		var bs: Array = opts.get("body_size", [18.5, 50.0])
		var r := float(bs[0]) * 0.5
		var length := float(bs[1])
		back = -length
		post(s, "body", Vector2.ZERO, rs + 0.6, 0.0, 0.0001, 16, r - 1.8, false)
		face(s, "body", circle(r - 1.8, 16), 0.0)
		post(s, "body", Vector2.ZERO, r - 1.8, 0.0, -0.6, 16, r - 0.5, false)
		post(s, "body", Vector2.ZERO, r - 0.5, -0.6, -1.8, 16, r, false)
		post(s, "body", Vector2.ZERO, r, -1.8, back + 12.5, 16, r, false)
		post(s, "body", Vector2.ZERO, r, back + 12.5, back, 16, r - 0.45, false)
		var br: Array = opts.get("body_rings", [7, 12.0, 1.0])
		if int(br[0]) > 0:
			_rings(s, "body", r - 0.3, r - 0.75, back + float(br[1]), back + float(br[2]), int(br[0]), 0.7, 0.3)
		face(s, "body", circle(r - 0.45, 16), back, true)
		size = Vector3(float(bs[0]), float(bs[0]), length)
	var end := _relief(s, "body", back, opts.get("relief", [[6.2, 4.0, 4.0], [4.0, 6.2, 4.0], [6.2, 5.9, 14.0]]))
	var gr: Array = opts.get("relief_grooves", [4, 10.0, 20.0, 5.95, 1.0])
	if int(gr[0]) > 0:
		_rings(s, "cavity", float(gr[3]), float(gr[3]), back - float(gr[1]), back - float(gr[2]), int(gr[0]), float(gr[4]), 0.02)
	return {"exit": Transform3D(Basis.IDENTITY, Vector3(0, 0, end) * MM), "size": size * MM, "tris": s.tris - t0}


## The square 5-pin DIN plug (commodore/common/square_din.py's plug; the C128's and the
## A500's supplies): the tin skirt ("metal") "skirt" (13.3) across and "skirt_len" (8) out
## of the hood, its top wall pressed in as a trapezoid groove over the rib inside
## (SQUARE_DIN_PLUG_GROOVE), the dark insert ("cavity") to "face" (2) out with the five round
## pins ("pin") on it to 1 inside the mouth; the hood ("body") "hood" [w, h, length] stepped
## in 0.6 for its back half; the ribbed relief "relief" [length, across at the hood, across
## at the cord]. Also returns "body": the hood and relief's AABB (metres).
##   ConnectorShapes.square_din_plug(s, {"hood": [16.5, 15.0, 30.5], "relief": [14.0, 10.0, 7.2]})
static func square_din_plug(s: Sink, opts := {}) -> Dictionary:
	var t0 := s.tris
	var skirt := _f(opts, "skirt", 13.3)
	var skirt_l := _f(opts, "skirt_len", 8.0)
	var face_z := _f(opts, "face", 2.0)
	var hd: Array = opts.get("hood", [15.0, 15.0, 14.0])
	var rl: Array = opts.get("relief", [14.0, 12.0, 9.0])
	var wall := 0.6
	var top_y := (skirt - wall) * 0.5
	var g_w := float(SQUARE_DIN_PLUG_GROOVE[0])
	var g_d := float(SQUARE_DIN_PLUG_GROOVE[1])
	var g_f := float(SQUARE_DIN_PLUG_GROOVE[2])
	var g_end := SQUARE_DIN_PLUG_GROOVE_END
	var run := skirt_l - g_end
	_cbox(s, "metal", Vector3(skirt, wall, g_end), Vector3(0, top_y, g_end * 0.5))
	var side_w := (skirt - g_w) * 0.5
	var slope_w := (g_w - g_f) * 0.5
	for sx: float in [-1.0, 1.0]:
		_cbox(s, "metal", Vector3(side_w, wall, run), Vector3(sx * (g_w + side_w) * 0.5, top_y, g_end + run * 0.5))
		_cbox(s, "metal", Vector3(slope_w, wall, run), Vector3(sx * (g_f + slope_w) * 0.5, top_y - g_d * 0.5, g_end + run * 0.5))
	_cbox(s, "metal", Vector3(g_f, wall, run), Vector3(0, top_y - g_d, g_end + run * 0.5))
	_cbox(s, "metal", Vector3(skirt, wall, skirt_l), Vector3(0, -top_y, skirt_l * 0.5))
	for side: float in [-1.0, 1.0]:
		_cbox(s, "metal", Vector3(wall, skirt - 2.0 * wall, skirt_l), Vector3(side * (skirt - wall) * 0.5, 0, skirt_l * 0.5))
	var inner := skirt - 2.0 * wall
	_cbox(s, "cavity", Vector3(inner, inner, face_z), Vector3(0, 0, face_z * 0.5))
	for p: Vector2 in SQUARE_DIN_PLUG_PINS:
		post(s, "pin", p, SQUARE_DIN_PLUG_PIN * 0.5, face_z, skirt_l - 1.0, 8)
	var hood_w := float(hd[0])
	var hood_h := float(hd[1])
	var hood_l := float(hd[2])
	var half := hood_l * 0.5
	_cbox(s, "body", Vector3(hood_w, hood_h, half), Vector3(0, 0, -half * 0.5))
	_cbox(s, "body", Vector3(hood_w - 1.2, hood_h - 1.2, half), Vector3(0, 0, -half * 1.5))
	var relief_l := float(rl[0])
	var r0 := float(rl[1]) * 0.5
	var r1 := float(rl[2]) * 0.5
	var end := _relief(s, "body", -hood_l, [[r0, r1, relief_l]])
	for i in 9:
		var t := 0.3 + 0.65 * float(i) / 9.0
		var z := -hood_l - relief_l * t
		post(s, "body", Vector2.ZERO, lerpf(r0, r1, t) + 0.35, z + 0.3, z - 0.3, 16, -1.0, false)
	return {"exit": Transform3D(Basis.IDENTITY, Vector3(0, 0, end) * MM), "size": Vector3(hood_w, hood_h, -end) * MM,
		"body": AABB(Vector3(-hood_w * 0.5, -hood_h * 0.5, end) * MM, Vector3(hood_w, hood_h, -end) * MM), "tris": s.tris - t0}


## A box of `size` about `at` (mm).
static func _cbox(s: Sink, role: String, size: Vector3, at: Vector3, skip: Array = []) -> void:
	box(s, role, at - size * 0.5, at + size * 0.5, skip)


## A modular plug of `contacts` (4: 4P4C handset, 6: 6P6C, 8: 8P8C) (MODULAR_PLUGS): the
## origin on its axis `tip` (8.4) behind its tip (a jack's face when latched home); the clear
## body from the tip back 12.32, the contact slots on -Y with a gold blade per contact, the
## latch on +Y flexing back to its tab, a wire per contact seen through it (MODULAR_PAINT's
## wire_* roles) and the cord's stub out of its entry. The A1000 keyboard's 4P4C is
## modular_plug(s) (L-com TSP3044).
##   ConnectorShapes.modular_plug(s, 8)
static func modular_plug(s: Sink, contacts := 4, opts := {}) -> Dictionary:
	var t0 := s.tris
	var spec: Dictionary = MODULAR_PLUGS.get(contacts, MODULAR_PLUGS[4])
	if not MODULAR_PLUGS.has(contacts):
		push_warning("[Connectors] no %dP modular plug; drawing the 4P4C" % contacts)
	var n := int(spec["contacts"])
	var pitch := float(spec["pitch"])
	var tip := _f(opts, "tip", 8.4)
	var back := tip - 12.32
	var w := float(spec["w"]) * 0.5
	var h := float(spec["h"]) * 0.5
	var body := rrect(float(spec["w"]), float(spec["h"]), 0.45, 2)
	slab(s, "clear", body, back, tip - 1.16, false)
	box(s, "clear", Vector3(-w, -h, tip - 1.16), Vector3(w, -h + 3.7, tip), ["-z"])
	for i in n:
		var x := (float(i) - float(n - 1) * 0.5) * pitch
		box(s, "gold", Vector3(x - 0.17, -h - 0.02, tip - 4.3), Vector3(x + 0.17, -h + 2.6, tip - 0.25), ["+y"])
	var wires: Array = opts.get("wires", spec["wires"])
	for i in n:
		var x := (float(i) - float(n - 1) * 0.5) * pitch
		post(s, str(wires[i % wires.size()]), Vector2(x, -0.4), 0.42, back + 0.2, tip - 1.4, 6, -1.0, false)
	# The latch: its root block ahead of the body's top, the blade rising back to the catch,
	# then the tab.
	var lw := float(spec["latch"]) * 0.5
	box(s, "clear", Vector3(-lw, h, tip - 2.18), Vector3(lw, h + 1.12, tip - 1.16))
	_blade(s, Vector3(0, h + 1.12, tip - 2.18), Vector3(0, h + 2.75, tip - 7.04), lw, 0.64)
	_blade(s, Vector3(0, h + 2.75, tip - 7.04), Vector3(0, h + 2.22, tip - 9.45), 2.54 * 0.5, 0.64)
	_blade(s, Vector3(0, h + 2.22, tip - 9.45), Vector3(0, h + 4.97, tip - 12.96), 2.54 * 0.5, 0.64)
	# The cord's stub out of the entry.
	var cw := float(spec["cord"]) * 0.5
	box(s, "rubber", Vector3(-cw, -1.2, back - 6.0), Vector3(cw, 1.2, back), ["+z"])
	return {"exit": Transform3D(Basis.IDENTITY, Vector3(0, 0, back - 6.0) * MM),
		"size": Vector3(float(spec["w"]), float(spec["h"]) + 4.97, -(back - 6.0)) * MM, "paint": MODULAR_PAINT, "tris": s.tris - t0}


## A card-edge plug, the board's slot `width` (mm) across with `contacts` ways (half a
## side; only the lower side's are seen, under the insert): the head ("body") "head" [w, h,
## length] round the mouth (width x "mouth_h") with its lip, the light insert over the slot
## and the "keys" (x, mm) in it, the contacts at "pitch", the grip's "ribs" [n, half width]
## and the screw's recess on top, the narrower "rear" [w, h, length] and its ribs, the
## cord's dark exit. The Datasette's 12-way: edge_plug(s, 31.5, 12).
##   ConnectorShapes.edge_plug(s, 44.0, 24, {"pitch": 2.54, "keys": [-6.35]})
static func edge_plug(s: Sink, width: float, contacts: int, opts := {}) -> Dictionary:
	var t0 := s.tris
	var hd: Array = opts.get("head", [width + 3.5, 12.0, 42.0])
	var hw := float(hd[0])
	var hh := float(hd[1])
	var hl := float(hd[2])
	var mh := _f(opts, "mouth_h", 8.4)
	var head := rrect(hw, hh, 1.5, 2)
	var mouth := rrect(width, mh, 0.6, 2)
	var lip := rrect(hw - 1.6, hh - 1.6, 0.8, 2)
	walls(s, "body", head, -hl, -0.8)
	_loft(s, "body", head, -0.8, lip, 0.0)
	band(s, "body", lip, mouth, 0.0)
	face(s, "body", head, -hl, true)
	walls(s, "body", mouth, -0.8, 0.0, true)
	# Inside the mouth: the light insert over the upper part, the dark slot under it, the
	# lower contacts and the keys.
	var half := width * 0.5
	box(s, "light", Vector3(-half, -0.3, -1.6), Vector3(half, mh * 0.5, -0.8), ["-z", "+y", "+x", "-x"])
	face(s, "cavity", rrect(width, 4.5, 0.0, 0, Vector2(0.0, -1.95)), -1.6)
	var per_side := maxi(1, contacts / 2)
	var pitch := _f(opts, "pitch", 3.96)
	for i in per_side:
		var x := (float(i) - float(per_side - 1) * 0.5) * pitch
		box(s, "gold", Vector3(x - 0.9, -2.8, -1.58), Vector3(x + 0.9, -2.4, -1.0), ["-z"])
	for k: float in opts.get("keys", [-4.0]):
		box(s, "light", Vector3(k - 0.6, -mh * 0.5, -1.6), Vector3(k + 0.6, -0.3, -0.9), ["-z"])
	# The grip: ribs on the head's top, the screw's recess behind them.
	var top := hh * 0.5
	var rb: Array = opts.get("ribs", [8, 8.0])
	for i in int(rb[0]):
		var z := -8.0 - 1.4 * float(i)
		box(s, "body", Vector3(-float(rb[1]), top, z - 0.4), Vector3(float(rb[1]), top + 0.35, z + 0.4), ["-y"])
	var at := Vector3(0.0, top, -36.0 * hl / 42.0)
	for i in 8:
		var a0 := TAU * float(i) / 8.0
		var a1 := TAU * float(i + 1) / 8.0
		s.tri("core", at + Vector3(0, 0.02, 0), at + Vector3(cos(a0) * 1.8, 0.02, sin(a0) * 1.8),
			at + Vector3(cos(a1) * 1.8, 0.02, sin(a1) * 1.8), Vector3.UP)
	# The rear part, its ribs, the cord's exit.
	var rr: Array = opts.get("rear", [22.0, 11.0, 21.0])
	var end := -hl - float(rr[2])
	slab(s, "body", rrect(float(rr[0]), float(rr[1]), 1.5, 2), end, -hl + 0.01, false)
	for i in 5:
		var z := -hl - 6.0 - 1.4 * float(i)
		box(s, "body", Vector3(-6.0, float(rr[1]) * 0.5, z - 0.4), Vector3(6.0, float(rr[1]) * 0.5 + 0.3, z + 0.4), ["-y"])
	dot(s, "cavity", Vector2.ZERO, 2.6, end - 0.04, 12)
	return {"exit": Transform3D(Basis.IDENTITY, Vector3(0, 0, end) * MM), "size": Vector3(hw, hh, -end) * MM, "tris": s.tris - t0}


## The PC-KD854n's lead at the computer (nec/pc98/rgb-plug): a male DA-15 in a gray hood, its frame
## 41.8 x 15, the body drawing in from 30.3 to 17, two ribbed thumbscrews.
static func _pc98_rgb_plug(s: Sink) -> Dictionary:
	var out := dsub_plug(s, "A", true, {"pin_role": "gold", "hood": "straight", "hood_size": [30.3, 17.0, 13.0, 28.0, 2.4],
		"ribs": [0, 0.0, 0.0, 0.0], "relief": [[6.0, 4.8, 13.5]], "exit_in": 0.6})
	slab(s, "body", rrect(41.8, 15.0, 2.5, 3), -3.6, -0.45, false)
	for sx: float in [-1.0, 1.0]:
		var at := Vector2(sx * 16.66, 0.0)
		post(s, "body", at, 3.9, -5.4, -22.1, 16)
		face(s, "body", circle(3.9, 16, at), -5.4)
		for i in 8:
			var a := at + Vector2.from_angle(TAU * float(i) / 8.0) * 3.85
			box(s, "groove", Vector3(a.x - 0.35, a.y - 0.35, -21.6), Vector3(a.x + 0.35, a.y + 0.35, -5.9))
	_rings(s, "groove", 5.8, 5.1, -31.0, -40.5, 4, 1.0, 0.05)
	out["size"] = Vector3(41.8, 15.0, 42.0) * MM
	out["tris"] = s.tris
	var gray := Color8(176, 176, 170)
	out["paint"] = {"body": gray, "groove": gray.darkened(0.35), "metal": Color8(200, 200, 204), "gold": Color8(214, 178, 98)}
	return out


## The PC-9800 keyboard's plug (nec/pc98/keyboard-plug): an 8-pin mini-DIN on a gray barrel 12.3
## across and 17 long, a flat body across its end. Which way the cord leaves against the key is not
## known (the item's README): it is drawn leaving to the side (+X), key up, as straight down would run
## into the table under the PC-9801RX2's socket.
static func _pc98_keyboard_plug(s: Sink) -> Dictionary:
	var rs := float(MINI_DIN_SKIRT[0]) * 0.5
	var rin := rs - float(MINI_DIN_SKIRT[1])
	var sl := float(MINI_DIN_SKIRT[2])
	walls(s, "metal", circle(rs, 20), 0.0, sl)
	band(s, "metal", circle(rs, 20), circle(rin, 20), sl)
	walls(s, "metal", circle(rin, 20), 1.7, sl, true)
	face(s, "core", circle(rin, 20), 1.7)
	box(s, "core", Vector3(-0.6, 3.0, 1.7), Vector3(0.6, rin, sl - 0.6), ["-z"])
	for c: Vector2 in MINI_DIN_8:
		post(s, "pin", Vector2(-c.x, c.y), 0.4, 1.7, sl - 0.4, 6)
	face(s, "body", circle(6.05, 20), 0.0)
	post(s, "body", Vector2.ZERO, 6.05, 0.0, -17.0, 20, 6.25, false)
	# The body: round about the barrel's axis, drawing in to 8.6 at the cord's end.
	var plan := PackedVector2Array()
	for i in 13:
		plan.append(Vector2.from_angle(PI * 0.5 + PI * float(i) / 12.0) * 6.25)
	plan.append(Vector2(21.75, -4.3))
	plan.append(Vector2(21.75, 4.3))
	slab(s, "body", plan, -26.5, -17.0, false)
	var side := Sink.new(s.sts, s.xf * Transform3D(Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0)), Vector3(21.75, 0.0, -21.75) * MM), s.colors)
	post(side, "body", Vector2.ZERO, 4.15, 0.0, -8.5, 16, 3.6)
	_rings(side, "groove", 4.1, 3.65, -1.0, -8.0, 5, 0.8, 0.05)
	s.tris += side.tris
	var gray := Color8(153, 155, 155)
	return {"exit": Transform3D(Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0)), Vector3(30.25, 0.0, -21.75) * MM),
		"size": Vector3(12.5, 12.5, 26.5) * MM, "tris": s.tris,
		"paint": {"body": gray, "groove": gray.darkened(0.35), "metal": Color8(190, 190, 188), "pin": Color8(196, 194, 188)}}


## The PC-9871 mouse's plug (nec/pc98/mouse-plug): a male DE-9 in a cream block 30.5 x 18.2, an open
## channel down each side, a raised grip behind it. The cord comes out of the back with no relief.
static func pc98_mouse_plug() -> Dictionary:
	if _plugs.has("pc98_mouse"):
		return _plugs["pc98_mouse"]
	var cream := Color8(219, 210, 186)
	var paint := {"body": cream, "groove": cream.darkened(0.45), "metal": Color8(206, 176, 104), "gold": Color8(214, 178, 98)}
	var draw := func(s: Sink) -> Dictionary:
		var out := dsub_plug(s, "E", true, {"pin_role": "gold", "hood": "none"})
		slab(s, "body", rrect(30.9, 18.2, 0.9, 2), -31.3, 1.8, false)
		slab(s, "groove", rrect(29.0, 16.2, 0.5, 1), -32.3, -31.3)
		slab(s, "body", rrect(30.9, 23.0, 1.2, 2), -38.0, -32.3, false)
		_loft(s, "body", rrect(30.0, 11.4, 1.2, 2), -40.3, rrect(30.9, 23.0, 1.2, 2), -38.0)
		face(s, "body", rrect(30.0, 11.4, 1.2, 2), -40.3, true)
		for sx: float in [-1.0, 1.0]:
			var x := 15.47 * sx
			box(s, "groove", Vector3(minf(x, x - 0.2 * sx), -3.8, -31.0), Vector3(maxf(x, x - 0.2 * sx), 3.8, 1.5))
		dot(s, "cavity", Vector2.ZERO, 2.15, -40.34, 12)
		out["exit"] = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -39.5) * MM)
		return out
	var out := mesh_of(draw, paint)
	_plugs["pc98_mouse"] = {"mesh": out["mesh"], "exit": out["exit"], "tris": out["tris"]}
	print("[Connectors] built the PC-98 mouse's DE-9 plug: %d triangles" % int(out["tris"]))
	return _plugs["pc98_mouse"]


## The FM TOWNS monitor's lead at the computer (fujitsu/fmtowns/rgb-plug): a male DA-15 in a charcoal
## hood, its frame 41.8 x 15, the body drawing in from 30.3 to 17, two thumbscrews.
static func _fmtowns_rgb_plug(s: Sink) -> Dictionary:
	var out := dsub_plug(s, "A", true, {"pin_role": "gold", "hood": "straight", "hood_size": [30.3, 17.0, 13.0, 28.0, 2.4],
		"ribs": [0, 0.0, 0.0, 0.0], "relief": [[6.0, 4.8, 13.5]], "exit_in": 0.6})
	slab(s, "body", rrect(41.8, 15.0, 2.5, 3), -3.6, -0.45, false)
	for sx: float in [-1.0, 1.0]:
		var at := Vector2(sx * 16.66, 0.0)
		post(s, "body", at, 3.9, -5.4, -22.1, 16)
		face(s, "body", circle(3.9, 16, at), -5.4)
	_rings(s, "groove", 5.8, 5.1, -31.0, -40.5, 4, 1.0, 0.05)
	out["size"] = Vector3(41.8, 15.0, 42.0) * MM
	out["tris"] = s.tris
	var dark := Color8(46, 46, 48)
	out["paint"] = {"body": dark, "groove": dark.darkened(0.45), "metal": Color8(200, 200, 204), "gold": Color8(214, 178, 98)}
	return out


## The FM TOWNS keyboard's plug (fujitsu/fmtowns/keyboard-plug): a round Hirose of eight ways, its head a
## short dome 17 long, the cord leaving square to it. Drawn leaving to +X: the way the real one lies on
## the computer's front, along it to the left.
static func _fmtowns_keyboard_plug(s: Sink) -> Dictionary:
	walls(s, "metal", circle(5.3, 20), 0.0, 4.6)
	band(s, "metal", circle(5.3, 20), circle(4.7, 20), 4.6)
	walls(s, "metal", circle(4.7, 20), 4.6, 6.4)
	band(s, "metal", circle(4.7, 20), circle(4.1, 20), 6.4)
	walls(s, "core", circle(4.1, 20), 2.2, 6.4, true)
	face(s, "core", circle(4.1, 20), 2.2)
	for i in 8:
		post(s, "pin", Vector2.ZERO if i == 7 else Vector2.from_angle(PI * 0.5 + TAU * float(i) / 7.0) * 2.7, 0.4, 2.2, 5.0, 6)
	face(s, "body", circle(5.5, 20), 0.0)
	var head := [Vector2(0.0, 5.5), Vector2(-10.6, 6.15), Vector2(-12.1, 6.7), Vector2(-13.8, 7.6), Vector2(-14.5, 7.35),
		Vector2(-15.7, 6.4), Vector2(-16.6, 4.4), Vector2(-17.0, 2.0)]
	for i in head.size() - 1:
		post(s, "body", Vector2.ZERO, head[i].y, head[i].x, head[i + 1].x, 20, head[i + 1].y, i == head.size() - 2)
	var out_way := Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0))
	var side := Sink.new(s.sts, s.xf * Transform3D(out_way, Vector3(0.0, 0.0, -12.2) * MM), s.colors)
	post(side, "body", Vector2.ZERO, 4.95, -2.0, -14.2, 18)
	post(side, "body", Vector2.ZERO, 3.75, -14.2, -26.3, 14, 3.55)
	_rings(side, "groove", 3.72, 3.6, -15.2, -25.4, 6, 0.8, 0.05)
	s.tris += side.tris
	var dark := Color8(38, 39, 41)
	return {"exit": Transform3D(out_way, Vector3(26.0, 0.0, -12.2) * MM), "size": Vector3(15.2, 15.2, 17.6) * MM, "tris": s.tris,
		"paint": {"body": dark, "groove": dark.darkened(0.45), "metal": Color8(178, 172, 156), "core": Color8(48, 30, 26), "pin": Color8(196, 180, 140)}}


## The FM TOWNS pad's and mouse's plug (fujitsu/fmtowns/pad-plug): a DE-9 with holes (the computer has the
## pins), a black block standing out of its shell, in a dark molding that widens at the cord's end.
static func fmtowns_pad_plug() -> Dictionary:
	if _plugs.has("fmtowns_pad"):
		return _plugs["fmtowns_pad"]
	var dark := Color8(50, 51, 51)
	var paint := {"body": dark, "groove": dark.darkened(0.5), "rubber": Color8(38, 39, 40), "metal": Color8(186, 184, 178),
		"core": Color8(24, 24, 25), "pin": Color8(150, 140, 118)}
	var out := mesh_of(func(s: Sink) -> Dictionary:
		var shell: Array = DSUB["E"]["female"]
		walls(s, "metal", d_outline(shell[0], shell[1], shell[2]), 0.0, 4.4)
		var inner := d_offset(shell, -DSUB_SHEET)
		band(s, "metal", d_outline(shell[0], shell[1], shell[2]), d_outline(inner[0], inner[1], inner[2]), 4.4)
		slab(s, "core", d_outline(inner[0], inner[1], inner[2]), 4.3, 5.5)
		for c: Vector2 in dsub_contacts("E"):
			dot(s, "cavity", c, 0.6, 5.54, 6)
		var body := rrect(19.0, 9.85, 3.4, 3, Vector2(0.0, 0.275))
		var barrel := rrect(20.7, 16.1, 6.0, 3, Vector2(0.0, -0.05))
		slab(s, "body", body, -25.3, 0.0)
		_loft(s, "body", barrel, -31.0, body, -25.3)
		slab(s, "body", barrel, -44.0, -31.0, false)
		slab(s, "body", rrect(6.0, 1.2, 0.3, 1, Vector2(0.0, 5.2)), -25.2, -11.0, false)
		for i in 14:
			var z := -12.3 - 0.97 * float(i)
			box(s, "groove", Vector3(-2.8, 5.7, z - 0.2), Vector3(2.8, 5.84, z + 0.2), ["-y"])
		for z: float in [-39.56, -40.78, -42.0]:
			walls(s, "groove", rrect(20.8, 16.2, 6.0, 3, Vector2(0.0, -0.05)), z - 0.15, z + 0.15)
		post(s, "rubber", Vector2.ZERO, 3.75, -44.0, -45.2, 14)
		post(s, "rubber", Vector2.ZERO, 3.55, -45.2, -59.5, 14, 3.2)
		return {"exit": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -59.0) * MM)}, paint)
	_plugs["fmtowns_pad"] = {"mesh": out["mesh"], "exit": out["exit"], "tris": out["tris"]}
	print("[Connectors] built the FM TOWNS pad's DE-9 plug: %d triangles" % int(out["tris"]))
	return _plugs["fmtowns_pad"]


# ── plugs (the presets) ─────────────────────────────────────────────────────────

## Whether plug_mesh builds `connector`'s plug.
static func has_plug(connector: String) -> bool:
	return connector in ["amiga_disk_plug", "cbm_serial", "cbm_cassette", "amiga1000_keyboard_plug",
		"atari_sio", "atari_st_floppy", "atari_st_monitor_plug", "msx_tape", "msx_av_plug",
		"amstrad_monitor_plug", "amstrad_monitor_5v", "amstrad_ddi1_ribbon", "pc98_rgb_plug", "pc98_keyboard_plug", "fmtowns_rgb_plug", "fmtowns_keyboard_plug",
		"x68000_rgb_plug", "x68000_keyboard_plug", "x68000_mouse_plug"]


## A lead's plug in the game's plug frame (the mating stop at the origin, the connector on
## +Z, the cord leaving -Z): {mesh, exit (CordExit: the cord's cut face, -Z the way it
## goes), size (the box a collider fits, from the origin back along -Z)}. Built once per
## connector and shared.
static func plug_mesh(connector: String) -> Dictionary:
	if _plugs.has(connector):
		return _plugs[connector]
	if not has_plug(connector):
		return {}
	var draw := func(s: Sink) -> Dictionary:
		match connector:
			"amiga_disk_plug":
				return _db23_plug(s)
			"cbm_serial":
				return _serial_plug(s)
			"cbm_cassette":
				return _cassette_plug(s)
			"atari_sio":
				return _sio_plug(s)
			"atari_st_floppy":
				return _st_plug(s, "14", 21.2, 35.4)
			"atari_st_monitor_plug":
				return _st_plug(s, "13", 18.7, 24.3)
			"msx_tape":
				return _msx_tape_plug(s)
			"msx_av_plug":
				return _msx_tape_plug(s, "240-6")
			"amstrad_monitor_plug":
				return _amstrad_picture_plug(s)
			"amstrad_monitor_5v":
				return _amstrad_5v_plug(s)
			"amstrad_ddi1_ribbon":
				return _amstrad_ribbon_plug(s)
			"pc98_rgb_plug":
				return _pc98_rgb_plug(s)
			"pc98_keyboard_plug":
				return _pc98_keyboard_plug(s)
			"fmtowns_rgb_plug":
				return _fmtowns_rgb_plug(s)
			"fmtowns_keyboard_plug":
				return _fmtowns_keyboard_plug(s)
			"x68000_rgb_plug":
				return _x68000_rgb_plug(s)
			"x68000_keyboard_plug":
				return _mini_din_plug(s, "7", 3.0)
			"x68000_mouse_plug":
				return _mini_din_plug(s, "5", 1.5)
			_:
				return modular_plug(s)
	var out := mesh_of(draw, MODULAR_PAINT if connector == "amiga1000_keyboard_plug" else {})
	var built := {"mesh": out["mesh"], "exit": out["exit"], "size": out["size"], "tris": out["tris"]}
	_plugs[connector] = built
	print("[Connectors] built the %s plug: %d triangles" % [connector, int(out["tris"])])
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
## screw knobs behind the shoulders. A preset: dsub_plug's die-cast hood.
static func _db23_plug(s: Sink) -> Dictionary:
	var out := dsub_plug(s, "B23", true, {"shell": [36.19, 8.36, 2.5], "sheet": 0.2, "pin_role": "gold", "hood": "diecast"})
	out["paint"] = {"body": Color8(150, 152, 154), "metal": Color8(130, 132, 134), "gold": Color8(212, 175, 90)}
	return out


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
## rings over its back, the ringed strain relief 22 long to the cord. A preset: din_plug's
## defaults.
static func _serial_plug(s: Sink) -> Dictionary:
	var out := din_plug(s, "240-6")
	out["paint"] = {"body": Color8(32, 32, 33), "metal": Color8(196, 196, 196), "pin": Color8(196, 196, 196), "core": Color8(20, 20, 20)}
	return out


## Atari's 13-pin SIO plug (atari/800xl/sio-plug): the block 12 into the socket, wide on the side of
## its seven contacts (-Y), the black hood 32.8 x 15.5 ribbed on that side, the ringed relief.
static func _sio_plug(s: Sink) -> Dictionary:
	var t0 := s.tris
	slab(s, "core", _fillet([Vector2(-13.75, -5.22), Vector2(13.75, -5.22), Vector2(12.4, 4.74), Vector2(-12.4, 4.74)], [0.6, 0.6, 0.6, 0.6], 2), 0.0, 12.0)
	for at in sio_spots():
		dot(s, "cavity", at, 1.0, 12.02)
	slab(s, "body", rrect(32.8, 15.5, 2.4, 2), -20.0, 0.0, false)
	for i in 6:
		var z := -4.0 - 2.4 * float(i)
		box(s, "body", Vector3(-11.0, -8.15, z - 0.6), Vector3(11.0, -7.75, z + 0.6), ["+y"])
	slab(s, "body", rrect(17.0, 12.6, 3.0, 2), -31.0, -20.0, false)
	var end := _relief(s, "body", -31.0, [[5.2, 3.9, 17.3]])
	_relief_rings(s, "body", -31.0, [5, 2.0, 2.8, 5.4, -0.2, 1.1])
	return {"exit": Transform3D(Basis.IDENTITY, Vector3(0, 0, end) * MM), "size": Vector3(32.8, 15.5, -end) * MM, "tris": s.tris - t0,
		"paint": {"body": Color8(28, 28, 29), "core": Color8(20, 20, 20)}}


## The Atari ST's round gray plugs (atari/520st/floppy-plug, monitor-plug): the nickel shell 16
## across and 8.8 out, its pins, the ringed molding `across` by `length`, the slotted relief 20.
static func _st_plug(s: Sink, layout: String, across: float, length: float) -> Dictionary:
	var out := din_plug(s, layout, {"skirt": [16.0, 0.4, 8.8], "insert_in": 1.35, "body_size": [across, length],
		"body_rings": [6, length - 17.0, 2.0], "relief": [[6.6, 5.6, 20.0]], "relief_grooves": [5, 3.0, 18.0, 6.3, 1.1]})
	out["paint"] = {"body": Color8(150, 148, 141), "metal": Color8(196, 196, 196), "pin": Color8(200, 196, 180), "core": Color8(24, 24, 24)}
	return out


## The SDC-500's 8-pin DIN for the MSX's TAPE socket (sony/msx/tape-plug): a plain black body
## and its ringed relief, 51 to the cord.
static func _msx_tape_plug(s: Sink, layout := "262") -> Dictionary:
	var out := din_plug(s, layout, {"body_size": [15.8, 29.0], "body_rings": [4, 14.0, 2.0], "relief": [[4.6, 3.2, 22.0]]})
	out["paint"] = {"body": Color8(30, 30, 31), "metal": Color8(196, 196, 196), "pin": Color8(196, 196, 196), "core": Color8(20, 20, 20)}
	return out


## The X68000's browner gray, its plugs' and its cords'.
const X68000_GRAY := Color8(126, 121, 110)


## The X68000's RGB lead's DA-15 (sharp/x68000/rgb-plug): the pin shell 6 out of its flange, the hood 41
## wide and 38 long, the two screws' knobs behind its shoulders, the short round neck.
static func _x68000_rgb_plug(s: Sink) -> Dictionary:
	var t0 := s.tris
	dsub_plug(s, "A", true, {"sheet": 0.2, "hood": "none", "pin_role": "gold", "nose": 5.7})
	slab(s, "body", rrect(41.0, 16.6, 1.8, 2), -39.5, -1.3, false)
	for sy: float in [-1.0, 1.0]:
		# The label's bed, and the lines across the panel.
		for i in 7:
			var half := 9.75 if i < 2 else 5.2
			var z := -20.9 - 1.9 * float(i)
			var y := 8.33 * sy
			s.quad("groove", Vector3(-half, y, z - 0.35), Vector3(half, y, z - 0.35), Vector3(half, y, z + 0.35), Vector3(-half, y, z + 0.35), Vector3(0, sy, 0))
	for sx: float in [-1.0, 1.0]:
		post(s, "body", Vector2(sx * 16.66, 0.0), 3.0, -39.5, -44.2, 12)
	post(s, "body", Vector2.ZERO, 4.8, -39.5, -44.0, 16, 4.4)
	return {"exit": Transform3D(Basis.IDENTITY, Vector3(0, 0, -43.5) * MM), "size": Vector3(41.0, 16.6, 44.0) * MM, "tris": s.tris - t0,
		"paint": {"body": X68000_GRAY, "groove": Color8(62, 59, 53), "metal": Color8(200, 200, 204), "gold": Color8(214, 178, 98), "core": Color8(30, 30, 30)}}


## Mini-DIN pins as the plug's face is seen, the key up (RetroXR-models common/minidin.py, mirrored).
const MINI_DIN_PINS := {
	"5": [Vector2(1.93, 1.62), Vector2(-1.93, 1.62), Vector2(2.48, -0.32), Vector2(-2.48, -0.32), Vector2(-1.0, -2.25)],
	"7": [Vector2(1.93, 1.62), Vector2(0.0, 1.62), Vector2(-1.93, 1.62), Vector2(2.48, -0.32), Vector2(-2.48, -0.32), Vector2(1.0, -2.25), Vector2(-1.0, -2.25)],
}


## The X68000's keyboard's and mouse's plugs (sharp/x68000/keyboard-plug, mouse-plug), one molding: the
## metal shell 9 across and 6.3 out, the body 12.6 across its ringed grip, the cone of the relief.
static func _mini_din_plug(s: Sink, layout: String, cord: float) -> Dictionary:
	var t0 := s.tris
	walls(s, "metal", circle(4.5, 16), 0.0, 6.3)
	band(s, "metal", circle(4.5, 16), circle(4.2, 16), 6.3)
	walls(s, "metal", circle(4.2, 16), 5.4, 6.3, true)
	face(s, "core", circle(4.2, 16), 5.4)
	for at: Vector2 in MINI_DIN_PINS[layout]:
		post(s, "pin", at, 0.3, 5.0, 5.75, 6)
	box(s, "core", Vector3(-0.55, 4.1, 0.2), Vector3(0.55, 4.53, 6.2), ["-y", "-z"])
	post(s, "body", Vector2.ZERO, 5.9, 0.0, -11.8, 16, 5.65)
	face(s, "body", circle(5.9, 16), 0.0)
	post(s, "body", Vector2.ZERO, 6.0, -11.8, -20.8, 16, 5.9)
	_rings(s, "body", 6.0, 5.95, -12.4, -19.6, 6, 0.75, 0.3)
	# The arrow on top, toward the shell: up as it goes in.
	s.tri("groove", Vector3(-1.8, 5.98, -4.5), Vector3(1.8, 5.98, -4.5), Vector3(0.0, 5.98, -2.9), Vector3.UP)
	s.quad("groove", Vector3(-0.8, 5.95, -6.8), Vector3(0.8, 5.95, -6.8), Vector3(0.8, 5.95, -4.5), Vector3(-0.8, 5.95, -4.5), Vector3.UP)
	var end := _relief(s, "body", -20.8, [[3.9, maxf(2.9, cord), 12.3]])
	_rings(s, "groove", 3.75, 3.1, -22.0, -32.0, 5, 0.9, 0.05)
	return {"exit": Transform3D(Basis.IDENTITY, Vector3(0, 0, end + 0.4) * MM), "size": Vector3(12.6, 12.6, 33.1) * MM, "tris": s.tris - t0,
		"paint": {"body": X68000_GRAY, "groove": Color8(50, 48, 42), "metal": Color8(205, 200, 186), "pin": Color8(212, 190, 140), "core": Color8(46, 46, 51)}}


## The DDI-1 ribbon's 34-way plug (amstrad/cpc/disk-plug): the black socket whose nose goes 8.8 into
## the drive's header, its two rows of holes, an ear at each end, the bar over the ribbon, and the
## ribbon folded over its back and away below it, 43.2 wide.
static func _amstrad_ribbon_plug(s: Sink) -> Dictionary:
	box(s, "body", Vector3(-23.93, -3.0, 0.0), Vector3(23.93, 3.0, 8.8), ["-z"])
	box(s, "body", Vector3(-2.1, 3.0, 0.0), Vector3(2.1, 3.9, 8.4), ["-z", "-y"])
	for i in 17:
		for y: float in [-1.27, 1.27]:
			var x := (float(i) - 8.0) * 2.54
			s.quad("cavity", Vector3(x - 0.4, y - 0.4, 8.83), Vector3(x + 0.4, y - 0.4, 8.83), Vector3(x + 0.4, y + 0.4, 8.83),
				Vector3(x - 0.4, y + 0.4, 8.83), Vector3.BACK)
	box(s, "body", Vector3(-25.0, -3.4, -5.8), Vector3(25.0, 3.4, 0.0))
	for x: float in [-31.0, 25.0]:
		box(s, "body", Vector3(x, -3.0, -5.8), Vector3(x + 6.0, 3.0, -3.2))
	# The ribbon: up the back in a roll, under the bar, away below.
	box(s, "light", Vector3(-21.6, 0.2, -8.0), Vector3(21.6, 4.6, -5.0))
	box(s, "light", Vector3(-21.6, -6.9, -8.7), Vector3(21.6, -4.0, -5.8))
	box(s, "body", Vector3(-25.0, -4.0, -7.6), Vector3(25.0, 0.2, -5.8), ["+z"])
	return {"exit": Transform3D(Basis.IDENTITY, Vector3(0.0, -6.4, -8.7) * MM), "size": Vector3(62.0, 11.9, 8.7) * MM, "tris": s.tris,
		"paint": {"body": Color8(27, 27, 29), "light": Color8(132, 128, 132)}}


## The Amstrad monitors' picture plug (amstrad/cpc/monitor-plug-din6): the nickel skirt 13.2 across
## and 9.5 out, the round gray body 17.2 by 20.3 with fine rings over its back, the relief 22.4 in
## ten rows of slots.
static func _amstrad_picture_plug(s: Sink) -> Dictionary:
	var out := din_plug(s, "240-6", {"body_size": [17.2, 20.3], "body_rings": [8, 10.0, 2.3],
		"relief": [[4.95, 4.17, 22.4]], "relief_grooves": [0]})
	_rings(s, "groove", 4.9, 4.17, -21.5, -42.0, 10, 1.15, 0.04)
	out["tris"] = s.tris
	out["paint"] = AMSTRAD_PLUG
	return out


## Their 5 V plug (monitor-plug-5v): the 5.5 barrel 11 out with its black tip ring, the gray body
## widening from 9.0 to 10.6 over 22.9, the relief 20.2.
static func _amstrad_5v_plug(s: Sink) -> Dictionary:
	post(s, "metal", Vector2.ZERO, 2.75, 0.0, 9.75, 16, -1.0, false)
	post(s, "core", Vector2.ZERO, 2.75, 9.75, 11.0, 16)
	dot(s, "metal", Vector2.ZERO, 1.9, 11.02, 12)
	dot(s, "cavity", Vector2.ZERO, 1.05, 11.04, 10)
	face(s, "body", circle(4.1, 20), 0.0)
	post(s, "body", Vector2.ZERO, 4.1, 0.0, -0.5, 20, 4.55, false)
	post(s, "body", Vector2.ZERO, 4.55, -0.5, -16.5, 20, 5.1, false)
	post(s, "body", Vector2.ZERO, 5.3, -16.5, -21.7, 20, -1.0, false)
	band(s, "body", circle(5.3, 20), circle(5.0, 20), -16.5)
	post(s, "body", Vector2.ZERO, 5.3, -21.7, -22.9, 20, 4.2)
	_rings(s, "groove", 5.3, 5.3, -17.0, -21.6, 5, 0.35, 0.03)
	var end := _relief(s, "body", -22.9, [[4.0, 3.59, 20.2]])
	_rings(s, "groove", 4.0, 3.62, -23.9, -42.3, 10, 1.0, 0.04)
	return {"exit": Transform3D(Basis.IDENTITY, Vector3(0, 0, end) * MM), "size": Vector3(10.6, 10.6, -end) * MM, "tris": s.tris,
		"paint": AMSTRAD_PLUG}


const AMSTRAD_PLUG := {"body": Color8(72, 74, 77), "groove": Color8(34, 35, 37), "metal": Color8(205, 203, 196),
	"pin": Color8(214, 210, 200), "core": Color8(20, 20, 21)}


## The Datasette's 12-way edge plug (commodore/c64/datasette-plug): the light gray head 35 x 12
## and 42 long, the rim round its 31.5 x 8.4 mouth, the light contact insert over the board's
## dark slot with the six lower contacts glinting in it, the key, the ribbed grip on top and
## the screw; the narrower rear part 22 x 11 to 63 behind the face, the cord out of its end.
## A preset: edge_plug's defaults.
static func _cassette_plug(s: Sink) -> Dictionary:
	var out := edge_plug(s, 31.5, 12)
	out["paint"] = {"body": Color8(178, 176, 167), "light": Color8(214, 212, 204), "gold": Color8(212, 175, 90),
		"core": Color8(70, 70, 68)}
	return out


## The Amiga tank mouse's DE-9 plug (commodore/amiga/mouse-plug), in ControllerPlug's frame
## (the origin on the computer's pin shell mouth, the D along +Z, wide side +Y): the metal
## socket shell to 5.6 ahead with the insert's nine holes 1.0 under its lip, molded into
## its front face 0.57 behind the origin. "a500": the straight hood 22 -> 20.4 x 12.5 and 44
## long, the ribbed panel and the C= well on its top, the ringed relief. "a1000": the
## lopsided right-angle block 23 x 20 with the ringed neck leaning 32 degrees down and
## outboard (+X). {mesh, exit (README CordExit), tris}. Built once per edition. Presets over
## dsub_plug's female straight and right-angle hoods.
static func amiga_mouse_plug(edition: String) -> Dictionary:
	var key := "amiga_mouse_" + edition
	if _plugs.has(key):
		return _plugs[key]
	var hood_color := Color8(170, 163, 148) if edition == "a1000" else Color8(180, 176, 162)
	var paint := {"body": hood_color, "groove": hood_color.darkened(0.3), "metal": Color8(176, 176, 170), "core": Color8(22, 22, 22)}
	var draw := func(s: Sink) -> Dictionary:
		if edition == "a1000":
			return dsub_plug(s, "E", false, {"hood": "right_angle"})
		var out := dsub_plug(s, "E", false, {"hood": "straight"})
		_commodore_mark(s, float(out["top"]), float(out["front"]) - 14.5)
		return out
	var out := mesh_of(draw, paint)
	var built := {"mesh": out["mesh"], "exit": out["exit"], "tris": out["tris"]}
	_plugs[key] = built
	print("[Connectors] built the %s mouse's DE-9 plug: %d triangles" % [edition, int(out["tris"])])
	return built


## The Atari STM1 mouse's DE-9 (RetroXR-models atari/520st/mouse-plug: 19.4 x 11.27 x 60.24 mm):
## a plastic D with no metal shell, a flat hood grooved across, a flat relief.
static func atari_st_mouse_plug() -> Dictionary:
	var key := "atari_st_mouse"
	if _plugs.has(key):
		return _plugs[key]
	var gray := Color8(176, 174, 163)
	var paint := {"light": gray, "body": gray, "groove": gray.darkened(0.3), "cavity": Color(0.03, 0.03, 0.035)}
	var draw := func(s: Sink) -> Dictionary: return dsub_plug(s, "E", false, {"molded": true, "hood": "straight",
		"hood_size": [19.4, 17.0, 11.27, 39.6, 2.0], "ribs": [6, 10.0, 3.0, 14.0]})
	var out := mesh_of(draw, paint)
	var built := {"mesh": out["mesh"], "exit": out["exit"], "tris": out["tris"]}
	_plugs[key] = built
	print("[Connectors] built the STM1 mouse's DE-9 plug: %d triangles" % int(out["tris"]))
	return built


## The two DE-9s of Sony's MSX peripherals, each one black molding with a plastic D: "joystick"
## the JS-55's (RetroXR-models sony/msx/joystick-plug: 21.9 x 12.6 x 21.5, the cord out of its +X
## side through a ringed relief), "mouse" the MOS-1's (mouse-plug: 18.3 x 11.5 x 53.3, straight).
static func sony_msx_plug(kind: String) -> Dictionary:
	var key := "sony_msx_" + kind
	if _plugs.has(key):
		return _plugs[key]
	var black := Color8(27, 28, 31)
	var paint := {"light": black, "body": black, "groove": black.darkened(0.4), "cavity": Color(0.02, 0.02, 0.02)}
	var draw := func(s: Sink) -> Dictionary:
		if kind == "mouse":
			return dsub_plug(s, "E", false, {"molded": true, "hood": "straight",
				"hood_size": [18.3, 16.0, 11.5, 33.0, 2.0], "ribs": [6, 10.0, 3.0, 12.0]})
		var out := dsub_plug(s, "E", false, {"molded": true, "hood": "none"})
		slab(s, "body", rrect(21.9, 12.6, 1.8, 3), -21.5, 0.0, false)
		var side := Basis.looking_at(Vector3.RIGHT, Vector3.UP)
		var ns := Sink.new(s.sts, s.xf * Transform3D(side, Vector3(11.0, 0.0, -16.26) * MM), s.colors)
		post(ns, "groove", Vector2.ZERO, 2.4, 0.5, -17.0, 12, -1.0, false)
		for i in 7:
			var z := -2.56 * float(i)
			post(ns, "body", Vector2.ZERO, lerpf(4.0, 3.55, float(i) / 6.0), z, z - 1.6, 16)
		s.tris += ns.tris
		out["exit"] = Transform3D(side, Vector3(28.4, 0.0, -16.26) * MM)
		out["size"] = Vector3(21.9, 12.6, 21.5) * MM
		return out
	var out := mesh_of(draw, paint)
	var built := {"mesh": out["mesh"], "exit": out["exit"], "tris": out["tris"]}
	_plugs[key] = built
	print("[Connectors] built Sony's MSX %s DE-9 plug: %d triangles" % [kind, int(out["tris"])])
	return built


## The JY-2 joystick's DE-9 (RetroXR-models amstrad/cpc/joystick-plug): one black molding, a hood
## 20.5 x 14.6 x 21.3 with round shoulders behind, then the ribbed relief to 46.6.
static func amsoft_jy2_plug() -> Dictionary:
	if _plugs.has("amsoft_jy2"):
		return _plugs["amsoft_jy2"]
	var black := Color8(31, 31, 34)
	var paint := {"light": black, "body": black, "groove": black.darkened(0.4), "cavity": Color(0.02, 0.02, 0.02)}
	var draw := func(s: Sink) -> Dictionary:
		var out := dsub_plug(s, "E", false, {"molded": true, "hood": "none"})
		slab(s, "body", rrect(20.5, 14.6, 2.0, 3), -21.3, 0.0, false)
		post(s, "body", Vector2.ZERO, 7.2, -21.3, -25.5, 20, 4.6)
		_relief(s, "body", -25.5, [[4.4, 3.3, 21.1]])
		for i in 4:
			post(s, "body", Vector2.ZERO, 4.9 - 0.2 * float(i), -28.0 - 4.2 * float(i), -30.4 - 4.2 * float(i), 16)
		out["exit"] = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -46.6) * MM)
		return out
	var out := mesh_of(draw, paint)
	var built := {"mesh": out["mesh"], "exit": out["exit"], "tris": out["tris"]}
	_plugs["amsoft_jy2"] = built
	print("[Connectors] built the JY-2's DE-9 plug: %d triangles" % int(out["tris"]))
	return built


## The C= well on a hood's top at height `top`, its middle at z `wz`: the dark well 6.8
## square and the C='s ring (opening toward -X) and its two flags raised in it.
static func _commodore_mark(s: Sink, top: float, wz: float) -> void:
	s.quad("groove", Vector3(-3.4, top, wz - 3.4), Vector3(3.4, top, wz - 3.4), Vector3(3.4, top, wz + 3.4),
		Vector3(-3.4, top, wz + 3.4), Vector3.UP)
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
