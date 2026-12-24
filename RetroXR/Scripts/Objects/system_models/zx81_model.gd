## RetroSystemModelZx81 -- a primitive ZX81, at the sizes of RetroXR-models'
## sinclair/zx81/console. Built in code; nothing is loaded. What it shares with the ZX
## Spectrum is RetroSystemModelSinclair.
##
##   the case     167 x 175 x 40: the high back falling to the step, the keyboard's deck, the
##                undercut nose;
##   the keys     40 on one flat membrane: a key gives a fifth of a millimeter. Each has its
##                letter, its red symbol and its keyword (P is PRINT); NEW LINE is Enter;
##   the left     TV, then EAR, MIC and 9V DC in one pocket, plugs going in along +X;
##   the back     the expansion edge, where the 16K RAM pack goes on. The emulated machine
##                always has 16K, so the pack is worn, not needed (zx81_ram_pack.gd);
##   the sound    none: the ZX81 is silent.
##
## The row yields to a mod's own ZX81.
class_name RetroSystemModelZx81
extends RetroSystemModelSinclair

const FT := 1.0
const HD_MM := 87.5
const HALF := 83.5
const INSET := 7.5
const EDGE_R := 4.0
## By depth from the back: the top's height, and the widest line's.
const TOP_MM: Array[Vector2] = [Vector2(0.0, 38.9), Vector2(4.6, 38.7), Vector2(28.0, 33.4), Vector2(98.5, 27.0), Vector2(106.0, 21.9), Vector2(173.0, 16.42), Vector2(175.0, 15.6)]
const BELT_MM: Array[Vector2] = [Vector2(0.0, 18.5), Vector2(15.7, 16.4), Vector2(28.6, 13.2), Vector2(41.0, 12.0), Vector2(57.0, 11.2), Vector2(99.0, 9.8), Vector2(135.0, 8.3), Vector2(169.0, 7.3), Vector2(175.0, 7.1)]
const NOSE := Vector2(165.2, 9.0)
## The TV opening and the jacks' pocket in the left side: [depths from the back, heights].
const TV_OPEN := [36.2, 50.7, 12.6, 25.5]
const JACKS_OPEN := [56.1, 98.4, 12.0, 20.5]
const POCKET_IN := 3.9
const SHEET := [Vector2(-78.0, 78.0), Vector2(-31.8, 31.8), 139.5]
const RED := Color8(196, 62, 46)
const SHEET_BLACK := Color8(18, 18, 19)
## The 16K RAM pack's own figures (sinclair/zx81/ram-pack), in its GLB frame.
const PACK_PLUG := Vector3(4.4, 6.75, 29.0)
const PACK_LO := Vector3(-38.2, -2.9, -20.15)
const PACK_HI := Vector3(38.2, 75.9, 29.0)

const KEYS_ZX81: Array = [
	["1", "1\nEDIT", 49, Vector3(-0.066500, 0.021823, 0.031668), 11.05, false],
	["2", "2\nAND", 50, Vector3(-0.052700, 0.021823, 0.031668), 11.05, false],
	["3", "3\nTHEN", 51, Vector3(-0.038900, 0.021823, 0.031668), 11.05, false],
	["4", "4\nTO", 52, Vector3(-0.025100, 0.021823, 0.031668), 11.05, false],
	["5", "5\n←", 53, Vector3(-0.011300, 0.021823, 0.031668), 11.05, false],
	["6", "6\n↓", 54, Vector3(0.002500, 0.021823, 0.031668), 11.05, false],
	["7", "7\n↑", 55, Vector3(0.016300, 0.021823, 0.031668), 11.05, false],
	["8", "8\n→", 56, Vector3(0.030100, 0.021823, 0.031668), 11.05, false],
	["9", "9\nGRAPH", 57, Vector3(0.043900, 0.021823, 0.031668), 11.05, false],
	["0", "0\nRUBOUT", 48, Vector3(0.057700, 0.021823, 0.031668), 11.05, false],
	["Q", "Q\nPLOT", 113, Vector3(-0.059050, 0.020727, 0.045073), 11.05, false],
	["W", "W\nUNPLOT", 119, Vector3(-0.045250, 0.020727, 0.045073), 11.05, false],
	["E", "E\nREM", 101, Vector3(-0.031450, 0.020727, 0.045073), 11.05, false],
	["R", "R\nRUN", 114, Vector3(-0.017650, 0.020727, 0.045073), 11.05, false],
	["T", "T\nRAND", 116, Vector3(-0.003850, 0.020727, 0.045073), 11.05, false],
	["Y", "Y\nRETURN", 121, Vector3(0.009950, 0.020727, 0.045073), 11.05, false],
	["U", "U  $\nIF", 117, Vector3(0.023750, 0.020727, 0.045073), 11.05, false],
	["I", "I  (\nINPUT", 105, Vector3(0.037550, 0.020727, 0.045073), 11.05, false],
	["O", "O  )\nPOKE", 111, Vector3(0.051350, 0.020727, 0.045073), 11.05, false],
	["P", "P  \"\nPRINT", 112, Vector3(0.065150, 0.020727, 0.045073), 11.05, false],
	["A", "A\nNEW", 97, Vector3(-0.055700, 0.019655, 0.058179), 11.05, false],
	["S", "S\nSAVE", 115, Vector3(-0.041900, 0.019655, 0.058179), 11.05, false],
	["D", "D\nDIM", 100, Vector3(-0.028100, 0.019655, 0.058179), 11.05, false],
	["F", "F\nFOR", 102, Vector3(-0.014300, 0.019655, 0.058179), 11.05, false],
	["G", "G\nGOTO", 103, Vector3(-0.000500, 0.019655, 0.058179), 11.05, false],
	["H", "H\nGOSUB", 104, Vector3(0.013300, 0.019655, 0.058179), 11.05, false],
	["J", "J  -\nLOAD", 106, Vector3(0.027100, 0.019655, 0.058179), 11.05, false],
	["K", "K  +\nLIST", 107, Vector3(0.040900, 0.019655, 0.058179), 11.05, false],
	["L", "L  =\nLET", 108, Vector3(0.054700, 0.019655, 0.058179), 11.05, false],
	["NEWLINE", "NEW\nLINE", 13, Vector3(0.068500, 0.019655, 0.058179), 11.05, false],
	["SHIFT", "SHIFT", 304, Vector3(-0.061900, 0.018562, 0.071535), 11.05, false],
	["Z", "Z  :\nCOPY", 122, Vector3(-0.048100, 0.018562, 0.071535), 11.05, false],
	["X", "X  ;\nCLEAR", 120, Vector3(-0.034300, 0.018562, 0.071535), 11.05, false],
	["C", "C  ?\nCONT", 99, Vector3(-0.020500, 0.018562, 0.071535), 11.05, false],
	["V", "V  /\nCLS", 118, Vector3(-0.006700, 0.018562, 0.071535), 11.05, false],
	["B", "B  *\nSCROLL", 98, Vector3(0.007100, 0.018562, 0.071535), 11.05, false],
	["N", "N  <\nNEXT", 110, Vector3(0.020900, 0.018562, 0.071535), 11.05, false],
	["M", "M  >\nPAUSE", 109, Vector3(0.034700, 0.018562, 0.071535), 11.05, false],
	["PERIOD", ".  ,", 46, Vector3(0.048500, 0.018562, 0.071535), 11.05, false],
	["SPACE", "£ SPACE", 32, Vector3(0.062300, 0.018562, 0.071535), 11.05, false],
]


func _init() -> void:
	super()
	hw = HALF * MM
	hd = HD_MM * MM
	band_top = (38.9 + FT) * MM
	keys = KEYS_ZX81
	key_meta = &"zx81_key"
	log_tag = "Zx81"
	press_dir = Vector3(0.0, -0.99667, -0.08152)
	key_travel = 0.0002
	key_reach = 0.0065
	cap_mm = [11.05, 8.2, 0.3, 0.0]
	cap_lift = 0.4
	key_color = Color8(176, 178, 178)
	key_ink = Color8(20, 20, 22)
	key_roughness = 0.45
	jacks_out = Vector3.LEFT
	tv_insulator = Color8(150, 38, 36)
	tv_at = Vector3(-81.3, 20.3, -43.3)
	ear_at = Vector3(-78.1, 15.4, -24.9)
	mic_at = Vector3(-78.1, 15.4, -10.1)
	dc_at = Vector3(-78.1, 15.4, 4.9)
	edge_at = Vector3(42.6, 9.8, -83.9)
	edge_socket = "zx81_edge"
	edge_ways = 23
	edge_key = 2
	edge_window = [11.7, 74.3, 2.9 + FT, 14.4 + FT]
	left_edge = 1
	badge_text = "sinclair"
	badge_ink = Color8(150, 152, 156)
	badge_tilt = atan(5.3 / 23.4)
	badge_at = Vector3(-37.5, 37.4, -71.0)
	badge_size = Vector3(76.0, 1.0, 15.0)


static func _at(table: Array[Vector2], d: float) -> float:
	for i in table.size() - 1:
		if d <= table[i + 1].x:
			return FT + lerpf(table[i].y, table[i + 1].y, clampf((d - table[i].x) / (table[i + 1].x - table[i].x), 0.0, 1.0))
	return FT + table[table.size() - 1].y


func top_at(z: float) -> float:
	return _at(TOP_MM, z / MM + HD_MM) * MM


func half_section(z: float) -> PackedVector2Array:
	var d := z + HD_MM
	var top := _at(TOP_MM, d)
	var belt := _at(BELT_MM, d)
	# The nose is undercut: the underside rises to 9 at the front.
	var low := FT + maxf(0.0, (d - NOSE.x) / (175.0 - NOSE.x)) * (NOSE.y - 2.6)
	var wall_top := top - EDGE_R
	var out := PackedVector2Array([Vector2(HALF - INSET * clampf((belt - low) / 8.0, 0.0, 1.0), low), Vector2(HALF, belt)])
	var lean := (wall_top - belt) * 0.05
	for i in 4:
		var a := PI * 0.5 * float(i) / 3.0
		out.append(Vector2(HALF - lean - EDGE_R + EDGE_R * cos(a), wall_top + EDGE_R * sin(a)))
	return out


func stations() -> Array[float]:
	var out: Array[float] = []
	for d: float in [0.0, 4.6, 15.7, 28.0, 57.0, 98.5, 106.0, 135.0, 165.2, 173.0, 175.0]:
		out.append(d - HD_MM)
	return out


func back_openings() -> Array:
	return [edge_window]


func left_openings() -> Array:
	var out: Array = []
	for o: Array in [TV_OPEN, JACKS_OPEN]:
		out.append([float(o[0]) - HD_MM, float(o[1]) - HD_MM, float(o[2]) + FT, float(o[3]) + FT])
	return out


func _build_feet(st: SurfaceTool) -> void:
	for at: Vector2 in [Vector2(66.6, 55.0), Vector2(-66.2, 55.0), Vector2(66.6, -71.1), Vector2(-64.7, -69.7)]:
		_box(st, Vector3(at.x - 7.2, 0.0, at.y - 5.0) * MM, Vector3(at.x + 7.2, FT, at.y + 5.0) * MM, ["+y"])


## The two openings' walls run in from the leaning side; the jacks stand on the pocket's floor.
func _build_sockets(b: Dictionary) -> void:
	var depths := [9.0, 9.0]
	for i in left_openings().size():
		var o: Array = left_openings()[i]
		var mid := Vector3(-HALF + 0.05, (float(o[2]) + float(o[3])) * 0.5, (float(o[0]) + float(o[1])) * 0.5)
		_pocket(b, out_frame(mid * MM), float(o[1]) - float(o[0]), float(o[3]) - float(o[2]), depths[i])
	ConnectorShapes.rca_jack(_connector_sink(b, out_frame(tv_at * MM), _roles(tv_insulator)), 9.0 - (HALF + tv_at.x) - 0.1)
	for at: Vector3 in [ear_at, mic_at, dc_at]:
		_mini_jack(b, at, 9.0 - (HALF + at.x) - 0.1)
	var side := Basis(Vector3.UP, -PI * 0.5)
	for pair: Array in [["TV", -43.3], ["EAR", -24.3], ["MIC", -9.8], ["9V DC", 5.7]]:
		# On the lower wall, which runs in under the widest line.
		var z := float(pair[1])
		var half := half_section(z)
		var y := FT + 4.2
		var x := -lerpf(half[0].x, half[1].x, (y - half[0].y) / (half[1].y - half[0].y))
		var tilt := atan2(half[1].x - half[0].x, half[1].y - half[0].y)
		_print("Legend%s" % str(pair[0]).replace(" ", ""), pair[0], Vector3(x - 0.08, y, z) * MM, side * Basis(Vector3.RIGHT, tilt), 0.0032, LEGEND_WHITE)


## The membrane's black sheet on the deck, and the red name over it.
func _build_extras(b: Dictionary) -> void:
	var tilt := Basis(Vector3.RIGHT, atan(5.48 / 67.0))
	var d := float(SHEET[2])
	var y := top_at((d - HD_MM) * MM) / MM
	var xs: Vector2 = SHEET[0]
	var span: Vector2 = SHEET[1]
	_box_turned(_st(b, SHEET_BLACK), Vector3(0.0, y + 0.02, d - HD_MM) * MM, Vector3(xs.y - xs.x, 0.3, span.y - span.x) * MM, tilt)
	var name_z := 89.1 - HD_MM
	var slope := Basis(Vector3.RIGHT, atan(6.4 / 70.5))
	_print("ModelName", "ZX81", Vector3(-62.6, top_at(name_z * MM) / MM + 0.2, name_z) * MM, slope * Basis(Vector3.RIGHT, -PI * 0.5), 0.0088, RED)


func edge_unit() -> Array:
	return [PACK_PLUG, PACK_LO, PACK_HI]


## Silent, whatever it is cabled to.
func audio_gate() -> Dictionary:
	return {"gated": true, "left": true, "right": true}


func audio_speaker_positions() -> PackedVector3Array:
	return PackedVector3Array([Vector3.ZERO, Vector3.ZERO])


func body_boxes() -> Array[AABB]:
	var split := 104.0 - HD_MM
	return [AABB(Vector3(-HALF, 0.0, split), Vector3(HALF * 2.0, 17.0, HD_MM - split)),
		AABB(Vector3(-HALF, 0.0, -HD_MM), Vector3(HALF * 2.0, 36.0, split + HD_MM))]
