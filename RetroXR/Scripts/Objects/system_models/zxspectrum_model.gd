## RetroSystemModelZxSpectrum -- a primitive ZX Spectrum (the 48K with the rubber keys), at the
## sizes of RetroXR-models' sinclair/zx-spectrum/console. Built in code; nothing is loaded.
## What it shares with the ZX81 is RetroSystemModelSinclair.
##
##   the case     233 x 144 x 31: widest at the parting line, the sides leaning in to rolled
##                top edges, the glossy faceplate wrapped over the keyboard, the step up to
##                the rear band, the four-color stripe across the front right corner;
##   the keys     40 rubber keys pressed 1.5, each with its letter, its red symbol and its
##                keyword (in K mode J is LOAD); CAPS SHIFT is left shift, SYMBOL SHIFT
##                left Ctrl (Fuse: both shifts are CAPS SHIFT);
##   the back     TV, EAR, MIC, the expansion edge and 9V DC, left to right from behind's right;
##   the sound    its own beeper under the case (audio_gate): the TV socket has no sound here;
##   joysticks    none of its own. The Interface 2 on its edge brings two
##                (on_units_changed): Fuse's "Sinclair 1" and "Sinclair 2" joysticks.
##
## The row yields to a mod's own ZX Spectrum.
class_name RetroSystemModelZxSpectrum
extends RetroSystemModelSinclair

const INTERFACE_2 := "zx_interface2"
const FT := 1.2
const BACK := -72.03
const FRONT := 72.0
## The top's height by depth behind the front, over the feet.
const TOP_MM: Array[Vector2] = [Vector2(0.0, 23.0), Vector2(98.0, 24.8), Vector2(101.4, 29.2), Vector2(144.0, 29.8)]
const HALF := 116.5
const SEAM_Y := 11.4
const LIP_Y := 6.9
const BASE_HALF := 111.75
const BASE_FRONT := 64.3
const LEAN := 0.2
const EDGE_R := 8.5
const PLATE_D := Vector2(3.2, 97.0)
const PLATE_LOW := 16.2
## TV, EAR, MIC and 9V DC's openings: [middle x, middle height, width, height].
const OPEN := {"tv": [-93.6, 16.8, 14.2, 15.0], "ear": [-47.2, 12.15, 10.8, 11.7], "mic": [-32.6, 12.15, 11.6, 11.7], "dc": [99.2, 12.9, 11.7, 14.0]}
const OPEN_DEPTH := 8.0
const LEGEND_RED := Color8(196, 44, 40)
const PLATE_BLACK := Color8(12, 12, 13)
## The stripe's bands, and its left edge: x at the plate's front, x at depth 77.6.
const STRIPE := [Color8(206, 44, 40), Color8(236, 208, 50), Color8(60, 160, 74), Color8(58, 168, 200)]
const STRIPE_X := Vector2(82.4, 116.5)
const STRIPE_W := 4.9
## Interface 2's own figures (sinclair/zx-spectrum/interface-2): its PlugAnchor, its bounds and
## its two ports' rims, in its GLB frame.
const IF2_PLUG := Vector3(10.9, 7.6, 50.95)
const IF2_LO := Vector3(-59.3, 0.0, -38.08)
const IF2_HI := Vector3(59.3, 29.85, 50.95)
const IF2_PORTS: Array[Vector3] = [Vector3(-43.5, 18.1, -7.05), Vector3(-20.5, 18.1, -7.05)]
## Fuse's names for what the two ports are: 1 reads as keys 6 to 0, 2 as keys 1 to 5. A plain
## RetroPad on its ports does nothing.
const JOYSTICKS := ["Sinclair 1", "Sinclair 2"]

const KEYS_SPECTRUM: Array = [
	["1", "1  !", 49, Vector3(-0.097700, 0.029327, -0.008400), 13.5, false],
	["2", "2  @", 50, Vector3(-0.077801, 0.029327, -0.008400), 13.5, false],
	["3", "3  #", 51, Vector3(-0.057902, 0.029327, -0.008400), 13.5, false],
	["4", "4  $", 52, Vector3(-0.038004, 0.029327, -0.008400), 13.5, false],
	["5", "5  %\n←", 53, Vector3(-0.018105, 0.029327, -0.008400), 13.5, false],
	["6", "6  &\n↓", 54, Vector3(0.001794, 0.029327, -0.008400), 13.5, false],
	["7", "7  '\n↑", 55, Vector3(0.021693, 0.029327, -0.008400), 13.5, false],
	["8", "8  (\n→", 56, Vector3(0.041592, 0.029327, -0.008400), 13.5, false],
	["9", "9  )\nGRAPH", 57, Vector3(0.061491, 0.029327, -0.008400), 13.5, false],
	["0", "0  _\nDELETE", 48, Vector3(0.081389, 0.029327, -0.008400), 13.5, false],
	["Q", "Q\nPLOT", 113, Vector3(-0.087898, 0.028963, 0.011415), 13.5, false],
	["W", "W\nDRAW", 119, Vector3(-0.067999, 0.028963, 0.011415), 13.5, false],
	["E", "E\nREM", 101, Vector3(-0.048101, 0.028963, 0.011415), 13.5, false],
	["R", "R  <\nRUN", 114, Vector3(-0.028202, 0.028963, 0.011415), 13.5, false],
	["T", "T  >\nRAND", 116, Vector3(-0.008303, 0.028963, 0.011415), 13.5, false],
	["Y", "Y\nRETURN", 121, Vector3(0.011596, 0.028963, 0.011415), 13.5, false],
	["U", "U\nIF", 117, Vector3(0.031495, 0.028963, 0.011415), 13.5, false],
	["I", "I\nINPUT", 105, Vector3(0.051394, 0.028963, 0.011415), 13.5, false],
	["O", "O  ;\nPOKE", 111, Vector3(0.071292, 0.028963, 0.011415), 13.5, false],
	["P", "P  \"\nPRINT", 112, Vector3(0.091191, 0.028963, 0.011415), 13.5, false],
	["A", "A\nNEW", 97, Vector3(-0.082945, 0.028599, 0.031229), 13.5, false],
	["S", "S\nSAVE", 115, Vector3(-0.063046, 0.028599, 0.031229), 13.5, false],
	["D", "D\nDIM", 100, Vector3(-0.043147, 0.028599, 0.031229), 13.5, false],
	["F", "F\nFOR", 102, Vector3(-0.023248, 0.028599, 0.031229), 13.5, false],
	["G", "G\nGOTO", 103, Vector3(-0.003349, 0.028599, 0.031229), 13.5, false],
	["H", "H  ↑\nGOSUB", 104, Vector3(0.016550, 0.028599, 0.031229), 13.5, false],
	["J", "J  -\nLOAD", 106, Vector3(0.036448, 0.028599, 0.031229), 13.5, false],
	["K", "K  +\nLIST", 107, Vector3(0.056347, 0.028599, 0.031229), 13.5, false],
	["L", "L  =\nLET", 108, Vector3(0.076246, 0.028599, 0.031229), 13.5, false],
	["Z", "Z  :\nCOPY", 122, Vector3(-0.073037, 0.028235, 0.051044), 13.5, false],
	["X", "X  £\nCLEAR", 120, Vector3(-0.053138, 0.028235, 0.051044), 13.5, false],
	["C", "C  ?\nCONT", 99, Vector3(-0.033240, 0.028235, 0.051044), 13.5, false],
	["V", "V  /\nCLS", 118, Vector3(-0.013341, 0.028235, 0.051044), 13.5, false],
	["B", "B  *\nBORDER", 98, Vector3(0.006558, 0.028235, 0.051044), 13.5, false],
	["N", "N  ,\nNEXT", 110, Vector3(0.026457, 0.028235, 0.051044), 13.5, false],
	["M", "M  .\nPAUSE", 109, Vector3(0.046356, 0.028235, 0.051044), 13.5, false],
	["ENTER", "ENTER", 13, Vector3(0.096229, 0.028599, 0.031229), 13.5, false],
	["CAPS", "CAPS\nSHIFT", 304, Vector3(-0.095276, 0.028235, 0.051044), 19.0, false],
	["SYMBOL", "SYMBOL\nSHIFT", 306, Vector3(0.066297, 0.028235, 0.051044), 13.5, false],
	["SPACE", "BREAK\nSPACE", 32, Vector3(0.091170, 0.028235, 0.051044), 23.8, false],
]

var _joysticks := false


func _init() -> void:
	super()
	hw = HALF * MM
	hd = FRONT * MM
	band_top = (29.8 + FT) * MM
	keys = KEYS_SPECTRUM
	key_meta = &"zxspectrum_key"
	log_tag = "ZxSpectrum"
	press_dir = Vector3(0.0, -0.99983, -0.01836)
	tv_at = Vector3(-93.6, 16.8, -71.2)
	ear_at = Vector3(-47.2, 13.35, -70.0)
	mic_at = Vector3(-32.6, 13.35, -70.0)
	dc_at = Vector3(99.2, 14.1, -69.8)
	edge_at = Vector3(46.3, 9.6, -69.0)
	edge_socket = "zx_edge"
	edge_ways = 28
	edge_key = 4
	edge_window = [9.05, 83.55, 1.0 + FT, 11.6 + FT]
	badge_text = "sinclair"
	badge_ink = Color8(150, 152, 156)
	badge_at = Vector3(-63.8, 30.95, -61.5)
	badge_tilt = atan(0.6 / 42.6)
	badge_size = Vector3(86.0, 1.0, 13.0)


static func top_y(d: float) -> float:
	for i in TOP_MM.size() - 1:
		if d <= TOP_MM[i + 1].x:
			return FT + lerpf(TOP_MM[i].y, TOP_MM[i + 1].y, (d - TOP_MM[i].x) / (TOP_MM[i + 1].x - TOP_MM[i].x))
	return FT + TOP_MM[TOP_MM.size() - 1].y


func top_at(z: float) -> float:
	return top_y(FRONT - z / MM) * MM


## The side's x at height `y`, above the seam, `grow` proud of the case.
static func _side_x(y: float) -> float:
	return HALF - (y - FT - SEAM_Y) * LEAN


## The upper shell's right half from the side's height `from` up: the wall, the rolled edge,
## the flat top, `grow` outside the case.
static func _upper(z: float, from: float, grow := 0.0) -> PackedVector2Array:
	var top := top_y(FRONT - z)
	var r := EDGE_R
	# The roll: tangent to the top and to the leaning side, its middle r in from both.
	var cy := top - r
	var cx := _side_x(cy) - r * sqrt(1.0 + LEAN * LEAN)
	var out := PackedVector2Array([Vector2(_side_x(from) + grow, from)])
	var a0 := atan(LEAN)
	for i in 5:
		var a := lerpf(a0, PI * 0.5, float(i) / 4.0)
		out.append(Vector2(cx, cy) + Vector2(cos(a), sin(a)) * (r + grow))
	return out


func half_section(z: float) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(BASE_HALF, FT + LIP_Y)])
	out.append_array(_upper(z, FT + SEAM_Y))
	return out


func stations() -> Array[float]:
	return [BACK, FRONT - 101.4, FRONT - 98.0, FRONT]


## Above the lip only: what opens lower down goes through the base's own back.
func back_openings() -> Array:
	var out: Array = [edge_window]
	for key: String in OPEN:
		var o: Array = OPEN[key]
		out.append([float(o[0]) - float(o[2]) * 0.5, float(o[0]) + float(o[2]) * 0.5, float(o[1]) - float(o[3]) * 0.5, float(o[1]) + float(o[3]) * 0.5])
	return out


func _build_case() -> void:
	var b := {}
	var shell := _st(b, case_color)
	_shell(shell)
	# The base under the lip, set back at the front, its back wall cut by the same openings.
	var y0 := FT
	var y1 := FT + LIP_Y
	var holes: Array = back_openings().map(func(o: Array) -> Array: return [Vector2(o[0], o[2]), Vector2(o[1], o[3])])
	_end_cap(shell, PackedVector2Array([Vector2(-BASE_HALF, y0), Vector2(BASE_HALF, y0), Vector2(BASE_HALF, y1), Vector2(-BASE_HALF, y1)]), BACK, Vector3.FORWARD, holes)
	_box(shell, Vector3(-BASE_HALF, y0, BACK) * MM, Vector3(BASE_HALF, y1, BASE_FRONT) * MM, ["-z", "+y"])
	var feet_st := _st(b, Color8(150, 152, 150))
	for at: Vector4 in [Vector4(98.6, 47.6, 10.0, 13.0), Vector4(-98.8, 47.6, 10.0, 13.0), Vector4(91.0, -53.2, 13.0, 10.0), Vector4(-93.0, -52.4, 13.0, 10.0)]:
		_box(feet_st, Vector3(at.x - at.z * 0.5, 0.0, at.y - at.w * 0.5) * MM, Vector3(at.x + at.z * 0.5, FT, at.y + at.w * 0.5) * MM, ["+y"])
	_commit(b, "Case")


func _build_sockets(b: Dictionary) -> void:
	for key: String in OPEN:
		var o: Array = OPEN[key]
		_pocket(b, _rear_frame(Vector3(o[0], o[1], BACK) * MM), float(o[2]), float(o[3]), OPEN_DEPTH)
	ConnectorShapes.rca_jack(_connector_sink(b, _rear_frame(tv_at * MM), _roles(tv_insulator)), OPEN_DEPTH + BACK - tv_at.z)
	_mini_jack(b, ear_at, OPEN_DEPTH + BACK - ear_at.z)
	_mini_jack(b, mic_at, OPEN_DEPTH + BACK - mic_at.z)
	_barrel_jack(b, dc_at, OPEN_DEPTH + BACK - dc_at.z)
	for pair: Array in [["TV", -93.6, 26.6], ["EAR", -47.2, 20.8], ["MIC", -32.6, 20.8], ["9V DC", 99.2, 22.4]]:
		_print("Legend%s" % str(pair[0]).replace(" ", ""), pair[0], Vector3(pair[1], pair[2], BACK - 0.05) * MM, Basis(Vector3.UP, PI), 0.0032, LEGEND_RED)


## The 9V DC jack: a round body, a 5.5 bore 4 deep and its 2.1 pin.
func _barrel_jack(b: Dictionary, at: Vector3, depth: float) -> void:
	var s := _connector_sink(b, _rear_frame(at * MM), _roles())
	var body := ConnectorShapes.circle(4.9, 16)
	var bore := ConnectorShapes.circle(2.75, 16)
	ConnectorShapes.walls(s, "core", body, -depth, 0.0)
	ConnectorShapes.band(s, "core", body, bore, 0.0)
	ConnectorShapes.walls(s, "cavity", bore, -4.0, 0.0, true)
	ConnectorShapes.face(s, "cavity", bore, -4.0)
	ConnectorShapes.post(s, "metal", Vector2.ZERO, 1.05, -4.0, -0.6, 8)


## The faceplate over the keyboard, wrapped down both sides, and the stripe on it.
func _build_extras(b: Dictionary) -> void:
	var plate := _st(b, PLATE_BLACK)
	var z0 := FRONT - PLATE_D.y
	var z1 := FRONT - PLATE_D.x
	var a := _upper(z0, PLATE_LOW + FT, 0.15)
	var c := _upper(z1, PLATE_LOW + FT, 0.15)
	for s: float in [1.0, -1.0]:
		for i in a.size() - 1:
			var p := [Vector3(a[i].x * s, a[i].y, z0), Vector3(c[i].x * s, c[i].y, z1), Vector3(c[i + 1].x * s, c[i + 1].y, z1), Vector3(a[i + 1].x * s, a[i + 1].y, z0)]
			var n := Vector3(-(a[i + 1].y - a[i].y) * -s, a[i].x - a[i + 1].x, 0.0).normalized()
			_quad(plate, p[0] * MM, p[1] * MM, p[2] * MM, p[3] * MM, n)
	var k := a.size() - 1
	_quad(plate, Vector3(-a[k].x, a[k].y, z0) * MM, Vector3(a[k].x, a[k].y, z0) * MM, Vector3(c[k].x, c[k].y, z1) * MM, Vector3(-c[k].x, c[k].y, z1) * MM, Vector3.UP)
	_print("ModelName", "ZX Spectrum", Vector3(-90.2, top_y(FRONT + 48.0) + 0.1, -48.0) * MM, Basis(Vector3.RIGHT, badge_tilt - PI * 0.5), 0.0052, LEGEND_WHITE)
	for i in STRIPE.size():
		_stripe(_st(b, STRIPE[i]), STRIPE_X.x + STRIPE_W * float(i))


## One band of the stripe, from the plate's front to where it runs over the right edge: cut
## along the plate's own facets, so it lies flat on each, a fifth of a millimeter over it.
func _stripe(st: SurfaceTool, x0: float) -> void:
	var slope := (STRIPE_X.y - STRIPE_X.x) / (77.6 - PLATE_D.x)
	var far := PLATE_D.y
	var run := (far - PLATE_D.x) * slope
	var edge := pts_limit()
	var band := PackedVector2Array([Vector2(x0, PLATE_D.x), Vector2(x0 + STRIPE_W, PLATE_D.x), Vector2(x0 + STRIPE_W + run, far), Vector2(x0 + run, far)])
	var near_pts := _upper(FRONT - PLATE_D.x, PLATE_LOW + FT, 0.35)
	var far_pts := _upper(FRONT - far, PLATE_LOW + FT, 0.35)
	var n_pts := near_pts.size()
	for i in range(1, n_pts):
		var a0 := near_pts[i]
		var a1 := far_pts[i]
		var b0 := near_pts[i + 1] if i + 1 < n_pts else Vector2(0.0, a0.y)
		var b1 := far_pts[i + 1] if i + 1 < n_pts else Vector2(0.0, a1.y)
		var facet := PackedVector2Array([Vector2(b0.x, PLATE_D.x), Vector2(minf(a0.x, edge), PLATE_D.x), Vector2(minf(a1.x, edge), far), Vector2(b1.x, far)])
		if facet[1].x <= facet[0].x or facet[2].x <= facet[3].x:
			continue
		var o := Vector3(a0.x, a0.y, FRONT - PLATE_D.x)
		var n := (Vector3(b0.x, b0.y, o.z) - o).cross(Vector3(a1.x, a1.y, FRONT - far) - o).normalized()
		n = n if n.y > 0.0 else -n
		var lift := func(q: Vector2) -> Vector3:
			var z := FRONT - q.y
			return Vector3(q.x, o.y - (n.x * (q.x - o.x) + n.z * (z - o.z)) / n.y, z)
		for piece: PackedVector2Array in Geometry2D.intersect_polygons(band, facet):
			_flat_piece(st, piece, lift, n)


## How far round the right edge the stripe is drawn.
static func pts_limit() -> float:
	return 113.6


# --- the Interface 2's joystick ports -----------------------------------------------

func edge_unit() -> Array:
	return [IF2_PLUG, IF2_LO, IF2_HI]


func has_controller_sockets() -> bool:
	return _joysticks


func get_controller_port_count() -> int:
	return JOYSTICKS.size() if _joysticks else 0


## True when the joystick ports came or went with the Interface 2.
func on_units_changed(ids: Array) -> bool:
	var now := ids.has(INTERFACE_2)
	if now == _joysticks:
		return false
	_joysticks = now
	print("[%s] joystick ports: %s" % [log_tag, "two, on the Interface 2" if now else "none"])
	return true


## The two DE-9s stand on end in the Interface 2's top: a plug goes in along -Y, its wide row
## to +X.
func configure_controller_ports(port_zones: Array) -> void:
	for i in mini(port_zones.size(), IF2_PORTS.size()):
		var zone := port_zones[i] as Node3D
		if zone != null:
			zone.transform = Transform3D(Basis(Vector3.FORWARD, Vector3.LEFT, Vector3.UP), (edge_at - IF2_PLUG + IF2_PORTS[i]) * MM)
	hide_port_placeholders(port_zones)


func port_device_names(socket: int) -> PackedStringArray:
	return PackedStringArray([JOYSTICKS[socket]]) if socket >= 0 and socket < JOYSTICKS.size() else PackedStringArray()


# --- the sound ----------------------------------------------------------------------

## The beeper under the case plays both channels, whatever the TV lead reaches.
func audio_gate() -> Dictionary:
	return {"gated": true, "left": true, "right": true}


func audio_speaker_positions() -> PackedVector3Array:
	var at := Vector3(-85.0, 1.2, -47.0) * MM
	return PackedVector3Array([at, at])


func body_boxes() -> Array[AABB]:
	var split := FRONT - 98.0
	return [AABB(Vector3(-HALF, 0.0, split), Vector3(HALF * 2.0, 24.5, FRONT - split)),
		AABB(Vector3(-HALF, 0.0, BACK), Vector3(HALF * 2.0, 31.0, split - BACK))]
