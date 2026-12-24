## RetroSystemModelC64Wedge -- a primitive Commodore 64, the breadbin wedge, at the
## sizes of RetroXR-models' commodore/c64/console (README "Empties", MEASUREMENTS.md).
## Built in code from boxes, prisms and tubes; nothing is loaded.
##
## Its frame is that item's GLB frame: meters, +Y up with the feet on y = 0, the
## keyboard's front edge toward +Z, the right side (ports, power) toward +X. The case
## is 403 wide and 206 deep, 74.3 high at the rear band: the upright front, the nose,
## the top rising 7.3 degrees over the keyboard, the flat band, the rear face leaning
## 15 degrees down to the seam.
##
## It IS the keyboard: 66 caps, each a node of its own, typing their RETROK codes
## (the positional map VICE reads, the item's exports/keymap.json) while the machine
## is on. A fingertip or a pointer on a key holds its code down for as long as it
## stays there, and at least KEY_MIN_HOLD. SHIFT LOCK latches: one press holds left
## SHIFT down, the next lets it go. Every key that reaches the core, from anywhere
## (a physical keyboard bound to the computer, the game's keyboard, a menu), moves
## its cap 4 mm down the switch plate's normal (on_core_key).
##
## Its hookups, each where the real one is:
##   the expansion port   back right: a cartridge goes in along +Z, label up; it takes
##                        cartridges only (a tape goes in the Datasette, a disk in the
##                        1541, the game's units for the 64);
##   CONTROL PORT 1, 2    the right side: the Atari DE-9 family (Connectors), a plug
##                        going in along -X, its wide side up;
##   POWER                the 7-pin DIN on the right side (DCInPort): the game's
##                        primitive Commodore 64 power supply (PowerBrickCatalog
##                        "c64_power_supply"); the ON rocker behind it, the red lamp
##                        on the top;
##   CASSETTE, SERIAL     the Datasette's board edge and the 1541's 6-pin DIN on the
##                        back (configure_lead_socket), a plug going in along +Z, key up;
##   A/V                  the 8-pin AUDIO/VIDEO DIN on the back (c64_av_port.tscn, a
##                        MultiAvPort taking c64_av_plug): picture and mono sound on the
##                        game's A/V Cable (c64_av_cable.tscn), the DIN at the computer and
##                        a yellow and a white phono at the set;
##   the RF jack, the channel switch and the user port are drawn, not wired.
##
## The row yields to a mod's own C64 (SystemModelRegistry, `yields`): with xenu.c64
## installed its breadbin is the default and this is not offered.
##
## The constants are the 64's. What differs on another machine in the same case (the
## VIC-20, RetroSystemModelVic20Wedge) is in the vars below them, which a subclass sets
## in _init: the profile, the openings, the anchors, the keys' places, the colors.
class_name RetroSystemModelC64Wedge
extends RetroSystemModel

# --- the case -------------------------------------------------------------------

## Half the width and half the depth.
const HW := 0.2015
const HD := 0.103
## The underside above the table (the feet), the seam between the shells, the band.
const FLOOR := 0.0038
const SEAM := 0.0294
const BAND_TOP := 0.0743
## The top shell's side profile, (f, h): f behind the front face, h above the table.
const UPPER_PROFILE: Array[Vector2] = [
	Vector2(0.0, SEAM), Vector2(0.0, 0.046), Vector2(0.0025, 0.0525), Vector2(0.008, 0.0553),
	Vector2(0.0189, 0.0563), Vector2(0.1593, BAND_TOP), Vector2(0.194, BAND_TOP), Vector2(0.206, SEAM),
]
## The bottom shell back to where the back's openings begin (the edge windows' 26 deep).
const STRIP_F := 0.180
const LOWER_PROFILE: Array[Vector2] = [
	Vector2(0.0, SEAM), Vector2(0.0, 0.0198), Vector2(0.0047, 0.0085), Vector2(0.016, FLOOR),
	Vector2(STRIP_F, FLOOR), Vector2(STRIP_F, SEAM),
]
## The back's openings: [x0, x1, h0, h1, depth in from the back face].
const OPENINGS := {
	"user": [-0.1879, -0.1121, FLOOR, 0.0178, 0.026],
	"cassette": [-0.1031, -0.0518, FLOOR, 0.0178, 0.026],
	"serial": [-0.0413, -0.0193, 0.009, SEAM, 0.006],
	"rf": [0.0307, 0.0439, 0.0175, SEAM, 0.006],
	"channel": [0.0574, 0.0681, 0.0171, 0.029, 0.004],
	# 73.6 wide in the real shell; 3 mm more on the left here, where a cartridge's
	# box (68.47 about the socket's middle) would otherwise meet the wall.
	"cart": [0.0825, 0.1592, 0.0058, SEAM, 0.023],
}
## The top rising over the keyboard: from (f 18.9, h 56.3), 7.3 degrees.
const SLOPE_F := 0.0189
const SLOPE_H := 0.0563
const SLOPE_TAN := 0.12810

const CASE_COLOR := Color8(186, 172, 136)
const KEY_COLOR := Color8(50, 37, 20)
const FKEY_COLOR := Color8(92, 86, 72)
const WELL_COLOR := Color8(34, 27, 18)
const BLACK := Color(0.045, 0.045, 0.05)
const METAL := Color(0.62, 0.62, 0.6)
const BOARD := Color(0.09, 0.22, 0.12)
const GOLD := Color(0.82, 0.66, 0.28)
const GROOVE := Color8(150, 138, 106)
const LEGEND := Color(0.93, 0.9, 0.82)

# --- the anchors (the item's README "Empties", mm there) ---------------------------

## The cartridge socket's slot: a cartridge's edge goes in along +Z, label up.
const CART_ANCHOR := Vector3(0.1177, 0.0158, -0.089)
## CONTROL PORT 1 and 2's mouths, on the DE-9 shells' faces (the shells stand 1.3 proud).
const PORT_ANCHORS: Array[Vector3] = [Vector3(0.2028, 0.0172, -0.0013), Vector3(0.2028, 0.0172, -0.0324)]
## The 7-pin DIN's mouth on the right side.
const POWER_ANCHOR := Vector3(0.2015, 0.0184, -0.0728)
## The ON rocker on the right side.
const ROCKER_AT := Vector3(0.2015, 0.0175, -0.0543)
const ROCKER_SIZE := Vector3(0.003, 0.0138, 0.0121)
const POWER_PRESS := 0.0025
## The power rocker turns this far either side of flat (the models' README: 8 degrees in all).
const ROCKER_THROW_DEG := 4.0
## The SERIAL DIN's mouth and the cassette port's board edge: plugs go in along +Z.
const SERIAL_ANCHOR := Vector3(-0.0303, 0.0205, -0.099)
const CASSETTE_ANCHOR := Vector3(-0.0775, 0.008515, -0.1005)
## The AUDIO/VIDEO DIN's mouth on the back, where a seated plug's body stops.
const AV_ANCHOR := Vector3(0.0002, 0.0205, -HD)
## The socket the A/V DIN is (a MultiAvPort scene): the 64's 8-pin.
const AV_PORT_SCENE := "res://Scenes/Objects/cables/c64_av_port.tscn"
## The red lamp in the POWER plate's right end, on the band.
const LED_AT := Vector3(0.152, BAND_TOP, -0.069)
## The lamp lit: the lens's emission, and what its glow casts. Tuned by the NES's rule
## (nes_model.gd LED_ENERGY): the glow's PEAK on the plastic beside the lens is the
## lens's own emission (spill cannot outshine what spills it), so its energy is that
## times LED_STANDOFF squared. A small red LED: about the NES's lens (red reads dark, so
## it takes more than a green one). Before 2026-12-13 the glow was 0.25, a peak of about
## 7000 on the case: the lamp lit the whole top white.
const LED_COLOR := Color(1.0, 0.08, 0.05)
const LED_GLOW_COLOR := Color(1.0, 0.15, 0.08)
const LED_LIT := 2.5

## A cartridge seated: the game seats it by its box's middle, flat, its label (+Z)
## up, its connector edge (-Y) into the port toward the front (+Z). Its edge
## (1.5 mm over its middle's plane... 8.5 up its 20.1 thickness) goes on the anchor
## and 5 mm further in (commodore/c64/cart, as xenu.c64 seats it).
const _CART := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))
const _CART_EDGE := Vector3(0.0, 0.0015, 0.0085)
const _CART_MIDDLE := Vector3(0.0, 0.044435, 0.01005)
const _CART_SEAT := 0.005

# --- the keyboard -----------------------------------------------------------------

## The press: 4 mm along the switch plate's normal (keymap.json), every key.
const PRESS_DIR := Vector3(0.0, -0.99255, -0.12187)
const KEY_TRAVEL := 0.004
const KEY_PITCH := 0.01905
## A cap: 18 at the base for one unit, its top 6 narrower and 5 shallower, and this
## tall from its top's middle (the part under the case's surface is never seen).
const CAP_BASE := 0.018
const CAP_TOP_IN := Vector2(0.006, 0.005)
const CAP_H := 0.0105
## A fingertip types a key within this of its top's middle: under half the pitch.
const KEY_REACH := 0.009
## The shortest a key is held down, so a laser's click lasts frames enough for the
## core's keyboard scan (VICE scans the matrix once a frame).
const KEY_MIN_HOLD := 0.1
const KEY_TWEEN := 0.04
## Legends are not drawn from further than this.
const LEGEND_RANGE := 2.5

## The 66 keys: [node name, legend, RETROK code, the middle of its top (m), width in
## key units, latches]. From the item's exports/keymap.json (its `pivot` and
## `retrok`, the letters and digits being their characters' codes, libretro.h).
const KEYS: Array = [
	["LeftArrow", "←", 96, Vector3(-0.1779, 0.07633, -0.01258), 1.0, false],
	["1", "1", 49, Vector3(-0.1589, 0.07633, -0.01258), 1.0, false],
	["2", "2", 50, Vector3(-0.1398, 0.07633, -0.01258), 1.0, false],
	["3", "3", 51, Vector3(-0.1208, 0.07633, -0.01258), 1.0, false],
	["4", "4", 52, Vector3(-0.1017, 0.07633, -0.01258), 1.0, false],
	["5", "5", 53, Vector3(-0.0827, 0.07633, -0.01258), 1.0, false],
	["6", "6", 54, Vector3(-0.0636, 0.07633, -0.01258), 1.0, false],
	["7", "7", 55, Vector3(-0.0446, 0.07633, -0.01258), 1.0, false],
	["8", "8", 56, Vector3(-0.0255, 0.07633, -0.01258), 1.0, false],
	["9", "9", 57, Vector3(-0.0065, 0.07633, -0.01258), 1.0, false],
	["0", "0", 48, Vector3(0.0126, 0.07633, -0.01258), 1.0, false],
	["Plus", "+", 45, Vector3(0.0316, 0.07633, -0.01258), 1.0, false],
	["Minus", "-", 61, Vector3(0.0507, 0.07633, -0.01258), 1.0, false],
	["Pound", "£", 279, Vector3(0.0697, 0.07633, -0.01258), 1.0, false],
	["ClrHome", "CLR\nHOME", 278, Vector3(0.0888, 0.07633, -0.01258), 1.0, false],
	["InstDel", "INST\nDEL", 8, Vector3(0.1078, 0.07633, -0.01258), 1.0, false],
	["Ctrl", "CTRL", 9, Vector3(-0.1732, 0.07167, 0.00604), 1.5, false],
	["Q", "Q", 113, Vector3(-0.1494, 0.07167, 0.00604), 1.0, false],
	["W", "W", 119, Vector3(-0.1303, 0.07167, 0.00604), 1.0, false],
	["E", "E", 101, Vector3(-0.1113, 0.07167, 0.00604), 1.0, false],
	["R", "R", 114, Vector3(-0.0922, 0.07167, 0.00604), 1.0, false],
	["T", "T", 116, Vector3(-0.0732, 0.07167, 0.00604), 1.0, false],
	["Y", "Y", 121, Vector3(-0.0541, 0.07167, 0.00604), 1.0, false],
	["U", "U", 117, Vector3(-0.0351, 0.07167, 0.00604), 1.0, false],
	["I", "I", 105, Vector3(-0.0160, 0.07167, 0.00604), 1.0, false],
	["O", "O", 111, Vector3(0.0030, 0.07167, 0.00604), 1.0, false],
	["P", "P", 112, Vector3(0.0221, 0.07167, 0.00604), 1.0, false],
	["At", "@", 91, Vector3(0.0411, 0.07167, 0.00604), 1.0, false],
	["Asterisk", "*", 93, Vector3(0.0602, 0.07167, 0.00604), 1.0, false],
	["UpArrow", "↑", 92, Vector3(0.0792, 0.07167, 0.00604), 1.0, false],
	["Restore", "RESTORE", 280, Vector3(0.1031, 0.07167, 0.00604), 1.5, false],
	["RunStop", "RUN\nSTOP", 27, Vector3(-0.1827, 0.06911, 0.02492), 1.0, false],
	["ShiftLock", "SHIFT\nLOCK", 301, Vector3(-0.1636, 0.06911, 0.02492), 1.0, true],
	["A", "A", 97, Vector3(-0.1446, 0.06911, 0.02492), 1.0, false],
	["S", "S", 115, Vector3(-0.1255, 0.06911, 0.02492), 1.0, false],
	["D", "D", 100, Vector3(-0.1065, 0.06911, 0.02492), 1.0, false],
	["F", "F", 102, Vector3(-0.0874, 0.06911, 0.02492), 1.0, false],
	["G", "G", 103, Vector3(-0.0684, 0.06911, 0.02492), 1.0, false],
	["H", "H", 104, Vector3(-0.0493, 0.06911, 0.02492), 1.0, false],
	["J", "J", 106, Vector3(-0.0303, 0.06911, 0.02492), 1.0, false],
	["K", "K", 107, Vector3(-0.0112, 0.06911, 0.02492), 1.0, false],
	["L", "L", 108, Vector3(0.0078, 0.06911, 0.02492), 1.0, false],
	["Colon", ":", 59, Vector3(0.0269, 0.06911, 0.02492), 1.0, false],
	["Semicolon", ";", 39, Vector3(0.0459, 0.06911, 0.02492), 1.0, false],
	["Equals", "=", 281, Vector3(0.0650, 0.06911, 0.02492), 1.0, false],
	["Return", "RETURN", 13, Vector3(0.0935, 0.06911, 0.02492), 2.0, false],
	["Commodore", "C=", 306, Vector3(-0.1827, 0.06765, 0.04394), 1.0, false],
	["LShift", "SHIFT", 304, Vector3(-0.1589, 0.06765, 0.04394), 1.5, false],
	["Z", "Z", 122, Vector3(-0.1351, 0.06765, 0.04394), 1.0, false],
	["X", "X", 120, Vector3(-0.1160, 0.06765, 0.04394), 1.0, false],
	["C", "C", 99, Vector3(-0.0970, 0.06765, 0.04394), 1.0, false],
	["V", "V", 118, Vector3(-0.0779, 0.06765, 0.04394), 1.0, false],
	["B", "B", 98, Vector3(-0.0589, 0.06765, 0.04394), 1.0, false],
	["N", "N", 110, Vector3(-0.0398, 0.06765, 0.04394), 1.0, false],
	["M", "M", 109, Vector3(-0.0208, 0.06765, 0.04394), 1.0, false],
	["Comma", ",", 44, Vector3(-0.0017, 0.06765, 0.04394), 1.0, false],
	["Period", ".", 46, Vector3(0.0173, 0.06765, 0.04394), 1.0, false],
	["Slash", "/", 47, Vector3(0.0364, 0.06765, 0.04394), 1.0, false],
	["RShift", "SHIFT", 303, Vector3(0.0602, 0.06765, 0.04394), 1.5, false],
	["CrsrUpDown", "CRSR\n↑↓", 274, Vector3(0.0840, 0.06765, 0.04394), 1.0, false],
	["CrsrLeftRight", "CRSR\n←→", 275, Vector3(0.1031, 0.06765, 0.04394), 1.0, false],
	["Space", "", 32, Vector3(-0.0565, 0.06521, 0.06283), 9.0, false],
	["F1", "f1", 282, Vector3(0.1554, 0.07633, -0.01258), 1.5, false],
	["F3", "f3", 284, Vector3(0.1554, 0.07167, 0.00604), 1.5, false],
	["F5", "f5", 286, Vector3(0.1554, 0.06911, 0.02492), 1.5, false],
	["F7", "f7", 288, Vector3(0.1554, 0.06765, 0.04394), 1.5, false],
]

## The collision: under the keys in front (they are buttons of their own, and a box
## over their tops would take the rays meant for them), the whole band behind them.
const FRONT_TOP := 0.055
const KEYS_BACK_Z := -0.024

# --- one machine's: the 64's, unless a subclass's _init says otherwise ---------------

var hw := HW
var hd := HD
var floor_h := FLOOR
var seam := SEAM
var band_top := BAND_TOP
var upper_profile: Array[Vector2] = UPPER_PROFILE
var strip_f := STRIP_F
var lower_profile: Array[Vector2] = LOWER_PROFILE
var openings: Dictionary = OPENINGS
var slope_f := SLOPE_F
var slope_h := SLOPE_H
var slope_tan := SLOPE_TAN
## The keyboard's well: how far the top is let down under the keys (0: the plate lies
## on the slope, the 64's).
var key_well_depth := 0.0
var case_color := CASE_COLOR
var fkey_color := FKEY_COLOR
var well_color := WELL_COLOR
var groove_color := GROOVE
var feet: Array[Vector2] = [Vector2(-0.134, 0.064), Vector2(0.134, 0.064), Vector2(-0.163, -0.066), Vector2(0.163, -0.066)]
var cart_anchor := CART_ANCHOR
var port_anchors: Array[Vector3] = PORT_ANCHORS
var power_anchor := POWER_ANCHOR
var rocker_at := ROCKER_AT
var rocker_size := ROCKER_SIZE
## The angle a model draws its rocker cap at: 0 for these primitives; a mod's GLB sets
## +ROCKER_THROW_DEG (drawn ON: the C64, the VIC-20) or -ROCKER_THROW_DEG (drawn OFF: the C128).
var rocker_drawn_deg := 0.0
var serial_anchor := SERIAL_ANCHOR
var cassette_anchor := CASSETTE_ANCHOR
var av_anchor := AV_ANCHOR
## The A/V socket's scene (av_multi_port_scene): the 64's 8-pin DIN, the 128's VIDEO DIN,
## the VIC-20's 5-pin.
var av_port_scene := AV_PORT_SCENE
## The A/V socket's DIN (common/din.py layouts): the 64's 8-pin 262 degrees.
var av_din_layout := "262"
var led_at := LED_AT
## How hard the lamp is driven when lit (LED_LIT): a larger window takes less.
var led_lit := LED_LIT
var cart_edge := _CART_EDGE
var cart_mid := _CART_MIDDLE
var cart_seat := _CART_SEAT
## The expansion socket's body across and up, and its color.
var cart_socket := Vector2(0.062, 0.013)
var cart_socket_color := BLACK
var press_dir := PRESS_DIR
var keys: Array = KEYS
var front_top := FRONT_TOP
## The right side's black panel: [z0, z1, y0, y1].
var side_panel: Array = [-0.090, 0.018, 0.0061, 0.0343]
## How deep the panel sits in a recess cut into the end (0: on the face, the 64's), and
## the recess's margin round it.
var side_recess := 0.0
var side_recess_rim := 0.002
var legend_y := 0.0285
var badge_text := "commodore 64"
var badge_plate := METAL
var badge_ink := Color(0.12, 0.12, 0.14)
var power_plate := Color(0.42, 0.42, 0.41)
var power_ink := Color(0.9, 0.9, 0.88)
## The meta each key button carries its RETROK code under, and the log's tag.
var key_meta := &"c64_key"
var log_tag := "C64Wedge"

var _host: Node3D = null
var _rocker: MeshInstance3D = null
## RETROK code -> [cap node, its rest position].
var _caps: Dictionary = {}
var _tweens: Dictionary = {}
var _keys: Array[VRButton] = []
## Codes held down at the core -> [their button, the msec they went down].
var _down: Dictionary = {}
## The codes of the keys that latch (SHIFT LOCK), and whether each is latched now.
var _latching: Dictionary = {}
var _mats: Dictionary = {}


func _ready() -> void:
	_build_case()
	_build_keyboard()
	_build_details()


func attach_to_host(host: Node3D) -> void:
	_host = host


func brings_own_body() -> bool:
	return true


func prints_own_name() -> bool:
	return true


## The computer is its own keyboard: the game offers to bind a physical keyboard to
## it (System Settings, Controllers), as it does a pad to a virtual pad.
func builtin_keyboard() -> bool:
	return true


func get_controller_port_count() -> int:
	return port_anchors.size()


## CONTROL PORT 1 and 2 (the VIC-20's one), whatever SystemInfo says the machine has:
## its native count was the PC tower's, whose third socket is the game port.
func port_count_is_fixed() -> bool:
	return true


func card_slot_count() -> int:
	return 0


func is_handheld() -> bool:
	return false


func has_eject_button() -> bool:
	return false


## Pulled out by hand: the expansion port has no eject.
func has_cartridge_eject() -> bool:
	return false


## The computer's own port takes cartridges only: a tape goes in the Datasette and a
## disk in the 1541, the game's units for the 64.
func accepted_media_kinds() -> Array:
	return ["cart"]


# --- the case -------------------------------------------------------------------

func _mat(color: Color, roughness := 0.55, metallic := 0.0) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [color.to_html(), roughness, metallic]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	_mats[key] = m
	return m


## The builder for one color in `builders` (made on first use): every part of one
## color is one mesh, one draw.
func _st(builders: Dictionary, color: Color) -> SurfaceTool:
	var key := color.to_html()
	if not builders.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		builders[key] = [st, color]
	return (builders[key] as Array)[0]


## Where a ConnectorShapes socket's triangles go in this model: each role's color is a
## builder of `builders` (one draw per color, shared with the rest of the details), the
## socket's frame (mm, its face along +Z) placed by `xf`.
func _connector_sink(builders: Dictionary, xf: Transform3D, roles: Dictionary) -> ConnectorShapes.Sink:
	var sts := {}
	for role: String in roles:
		sts[role] = _st(builders, roles[role])
	return ConnectorShapes.Sink.new(sts, xf)


## A socket's frame on the back (its face looking out along -Z, +X to the right as it is
## seen from behind, +Y up), its mouth at `at` (m).
static func _rear_frame(at: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI), at)


## A socket's frame on the right end (its face looking out along +X), its mouth at `at`.
static func _right_frame(at: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3(0, 0, -1), Vector3.UP, Vector3.RIGHT), at)


## The intervals of [x0, x1] between `windows`' x spans ([x0, x1, cut] each, sorted, inside
## it): [[a, b, cuts covering it]], so a prism drawn slab by slab has each window cut out.
static func _window_slabs(x0: float, x1: float, windows: Array) -> Array:
	var out: Array = []
	var x := x0
	for w: Array in windows:
		var a := maxf(float(w[0]), x0)
		var c := minf(float(w[1]), x1)
		if a > x:
			out.append([x, a, []])
		out.append([a, c, [w[2]]])
		x = c
	if x < x1:
		out.append([x, x1, []])
	return out


## `polys` (in a profile's (f, h) frame) with `holes` taken out (each [lo, hi] corners), as
## polygons none of which has a hole inside it: cut in strips between the holes' bottom and
## top edges, so every hole is a notch in its strip (Geometry2D's clip leaves an inside hole
## as a second outline, which a prism would draw solid).
static func _cut_holes(polys: Array, holes: Array) -> Array:
	if holes.is_empty():
		return polys
	var ys: Array[float] = [-1000.0, 1000.0]
	for h: Array in holes:
		ys.append((h[0] as Vector2).y)
		ys.append((h[1] as Vector2).y)
	ys.sort()
	var out: Array = []
	for i in ys.size() - 1:
		if ys[i + 1] - ys[i] < 1e-7:
			continue
		var strip := PackedVector2Array([Vector2(-1000.0, ys[i]), Vector2(1000.0, ys[i]), Vector2(1000.0, ys[i + 1]), Vector2(-1000.0, ys[i + 1])])
		for p: PackedVector2Array in polys:
			for q: PackedVector2Array in Geometry2D.intersect_polygons(p, strip):
				var pieces: Array = [q]
				for h: Array in holes:
					var lo: Vector2 = h[0]
					var hi: Vector2 = h[1]
					var r := PackedVector2Array([lo, Vector2(hi.x, lo.y), hi, Vector2(lo.x, hi.y)])
					var next: Array = []
					for pc: PackedVector2Array in pieces:
						next.append_array(Geometry2D.clip_polygons(pc, r))
					pieces = next
				out.append_array(pieces)
	return out


## _prism_cut with `holes` ([lo, hi] rectangles in (f, h)) through the slab as well.
func _prism_holed(st: SurfaceTool, profile: Array[Vector2], x0: float, x1: float, cuts: Array, holes: Array) -> void:
	var pieces: Array = [PackedVector2Array(profile)]
	for cut: PackedVector2Array in cuts:
		var next: Array = []
		for piece: PackedVector2Array in pieces:
			next.append_array(Geometry2D.clip_polygons(piece, cut))
		pieces = next
	for piece: PackedVector2Array in _cut_holes(pieces, holes):
		var pts: Array[Vector2] = []
		for p in piece:
			pts.append(p)
		_prism(st, pts, x0, x1)


## The right side's holes round its sockets, [lo, hi] in (f, h): each DE-9's pin shell and the
## power DIN's shell (the 64's and the VIC-20's; a model with its own side overrides).
func side_holes() -> Array:
	var out: Array = []
	for at: Vector3 in port_anchors:
		var f := hd - at.z
		out.append([Vector2(f - SIDE_HOLE_D.x * 0.5, at.y - SIDE_HOLE_D.y * 0.5), Vector2(f + SIDE_HOLE_D.x * 0.5, at.y + SIDE_HOLE_D.y * 0.5)])
	var fp := hd - power_anchor.z
	var r := SIDE_HOLE_DIN * 0.5
	out.append([Vector2(fp - r, power_anchor.y - r), Vector2(fp + r, power_anchor.y + r)])
	return out


func _commit(builders: Dictionary, node_name: String, roughness := {}) -> Node3D:
	var holder := Node3D.new()
	holder.name = node_name
	add_child(holder)
	for key: String in builders:
		var row: Array = builders[key]
		var mi := MeshInstance3D.new()
		mi.name = "%s_%s" % [node_name, key]
		mi.mesh = (row[0] as SurfaceTool).commit()
		var color: Color = row[1]
		mi.material_override = _mat(color, float(roughness.get(key, 0.55)),
			0.6 if color == METAL or color == GOLD else 0.0)
		holder.add_child(mi)
	return holder


## One triangle facing `n` (Godot's front faces wind clockwise).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b
		b = c
		c = t
	st.set_normal(n)
	st.add_vertex(a)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_normal(n)
	st.add_vertex(c)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	_tri(st, a, b, c, n)
	_tri(st, a, c, d, n)


## An axis-aligned box from `lo` to `hi`, every face drawn (`skip` names faces not
## to draw: "-x", "+y", ...).
static func _box(st: SurfaceTool, lo: Vector3, hi: Vector3, skip: Array = []) -> void:
	var p := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z)
	if not skip.has("+x"):
		_quad(st, p.call(hi.x, lo.y, lo.z), p.call(hi.x, hi.y, lo.z), p.call(hi.x, hi.y, hi.z), p.call(hi.x, lo.y, hi.z), Vector3.RIGHT)
	if not skip.has("-x"):
		_quad(st, p.call(lo.x, lo.y, lo.z), p.call(lo.x, hi.y, lo.z), p.call(lo.x, hi.y, hi.z), p.call(lo.x, lo.y, hi.z), Vector3.LEFT)
	if not skip.has("+y"):
		_quad(st, p.call(lo.x, hi.y, lo.z), p.call(hi.x, hi.y, lo.z), p.call(hi.x, hi.y, hi.z), p.call(lo.x, hi.y, hi.z), Vector3.UP)
	if not skip.has("-y"):
		_quad(st, p.call(lo.x, lo.y, lo.z), p.call(hi.x, lo.y, lo.z), p.call(hi.x, lo.y, hi.z), p.call(lo.x, lo.y, hi.z), Vector3.DOWN)
	if not skip.has("+z"):
		_quad(st, p.call(lo.x, lo.y, hi.z), p.call(hi.x, lo.y, hi.z), p.call(hi.x, hi.y, hi.z), p.call(lo.x, hi.y, hi.z), Vector3.BACK)
	if not skip.has("-z"):
		_quad(st, p.call(lo.x, lo.y, lo.z), p.call(hi.x, lo.y, lo.z), p.call(hi.x, hi.y, lo.z), p.call(lo.x, hi.y, lo.z), Vector3.FORWARD)


## A box turned by `basis` about its middle `at`.
static func _box_turned(st: SurfaceTool, at: Vector3, size: Vector3, basis: Basis) -> void:
	var h := size * 0.5
	var c := func(sx: float, sy: float, sz: float) -> Vector3: return at + basis * Vector3(h.x * sx, h.y * sy, h.z * sz)
	_quad(st, c.call(1, -1, -1), c.call(1, 1, -1), c.call(1, 1, 1), c.call(1, -1, 1), basis.x)
	_quad(st, c.call(-1, -1, -1), c.call(-1, 1, -1), c.call(-1, 1, 1), c.call(-1, -1, 1), -basis.x)
	_quad(st, c.call(-1, 1, -1), c.call(1, 1, -1), c.call(1, 1, 1), c.call(-1, 1, 1), basis.y)
	_quad(st, c.call(-1, -1, -1), c.call(1, -1, -1), c.call(1, -1, 1), c.call(-1, -1, 1), -basis.y)
	_quad(st, c.call(-1, -1, 1), c.call(1, -1, 1), c.call(1, 1, 1), c.call(-1, 1, 1), basis.z)
	_quad(st, c.call(-1, -1, -1), c.call(1, -1, -1), c.call(1, 1, -1), c.call(-1, 1, -1), -basis.z)


## A side profile, (f behind the front, h up), drawn out across x0..x1.
func _prism(st: SurfaceTool, profile: Array[Vector2], x0: float, x1: float) -> void:
	var pts: Array[Vector2] = []
	for q in profile:
		pts.append(Vector2(hd - q.x, q.y))     # (z, y)
	var area := 0.0
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		area += a.x * b.y - b.x * a.y
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		var d := b - a
		if d.length() < 1e-7:
			continue
		# Outward in the (z, y) plane: right of the edge for a counter-clockwise loop.
		var out := Vector2(d.y, -d.x).normalized() * (1.0 if area > 0.0 else -1.0)
		var n := Vector3(0.0, out.y, out.x)
		_quad(st, Vector3(x0, a.y, a.x), Vector3(x1, a.y, a.x), Vector3(x1, b.y, b.x), Vector3(x0, b.y, b.x), n)
	var flat := PackedVector2Array(pts)
	var tris := Geometry2D.triangulate_polygon(flat)
	for x: float in [x0, x1]:
		var n := Vector3.RIGHT if x == x1 else Vector3.LEFT
		for t in range(0, tris.size(), 3):
			var a := flat[tris[t]]
			var b := flat[tris[t + 1]]
			var c := flat[tris[t + 2]]
			_tri(st, Vector3(x, a.y, a.x), Vector3(x, b.y, b.x), Vector3(x, c.y, c.x), n)


## A round post along `axis` (a unit axis) from `at`, `length` long, capped at its far end.
static func _tube(st: SurfaceTool, at: Vector3, axis: Vector3, r: float, length: float, segs := 16) -> void:
	var u := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := axis.cross(u).normalized()
	var tip := at + axis * length
	for i in segs:
		var a0 := TAU * float(i) / segs
		var a1 := TAU * float(i + 1) / segs
		var d0 := u * cos(a0) + v * sin(a0)
		var d1 := u * cos(a1) + v * sin(a1)
		_quad(st, at + d0 * r, tip + d0 * r, tip + d1 * r, at + d1 * r, (d0 + d1).normalized())
		_tri(st, tip, tip + d0 * r, tip + d1 * r, axis)


## How high the top is at depth z, over the keyboard's slope.
func top_at(z: float) -> float:
	var f := hd - z
	return minf(slope_h + (f - slope_f) * slope_tan, band_top)


## A profile with `cuts` (polygons in its (f, h) frame) taken out of it, drawn out
## across x0..x1, each piece left a prism of its own. A cut must open the profile from
## an edge (a notch), never leave a hole in it.
func _prism_cut(st: SurfaceTool, profile: Array[Vector2], x0: float, x1: float, cuts: Array) -> void:
	var pieces: Array = [PackedVector2Array(profile)]
	for cut: PackedVector2Array in cuts:
		var next: Array = []
		for piece: PackedVector2Array in pieces:
			next.append_array(Geometry2D.clip_polygons(piece, cut))
		pieces = next
	for piece: PackedVector2Array in pieces:
		var pts: Array[Vector2] = []
		for p in piece:
			pts.append(p)
		_prism(st, pts, x0, x1)


## The keyboard's well in the side profile over one span of WELL_SPANS: the top let
## down by key_well_depth between the span's front and back.
func _well_cut(span: Array) -> PackedVector2Array:
	var f0 := hd - float(span[3])
	var f1 := hd - float(span[2])
	return PackedVector2Array([Vector2(f0, top_at(hd - f0) - key_well_depth), Vector2(f1, top_at(hd - f1) - key_well_depth),
		Vector2(f1, 1.0), Vector2(f0, 1.0)])


## The recess the right side's panel sits in, in the side profile.
func _recess_cut() -> PackedVector2Array:
	var f0 := hd - (float(side_panel[1]) + side_recess_rim)
	var f1 := hd - (float(side_panel[0]) - side_recess_rim)
	var h0 := float(side_panel[2]) - side_recess_rim
	var h1 := float(side_panel[3]) + side_recess_rim
	return PackedVector2Array([Vector2(f0, h0), Vector2(f1, h0), Vector2(f1, h1), Vector2(f0, h1)])


## Where the right side's panel's face is: the end's face, or the recess's floor.
func panel_x() -> float:
	return hw - side_recess


func _build_case() -> void:
	var b := {}
	var shell := _st(b, case_color)
	# Across the width in slabs, where the keyboard's well or the side's recess cuts
	# the profile; one slab, uncut, for the 64.
	var xs: Array[float] = [-hw, hw]
	if key_well_depth > 0.0:
		for span: Array in WELL_SPANS:
			xs.append_array([float(span[0]), float(span[1])])
	if side_recess > 0.0:
		xs.append(panel_x())
	xs.append(panel_x() - SIDE_HOLE_DEPTH)
	xs.sort()
	for i in xs.size() - 1:
		var x0 := xs[i]
		var x1 := xs[i + 1]
		if x1 - x0 < 1e-6:
			continue
		var mid := (x0 + x1) * 0.5
		var slab_cuts: Array = []
		if key_well_depth > 0.0:
			for span: Array in WELL_SPANS:
				if mid > float(span[0]) and mid < float(span[1]):
					slab_cuts.append(_well_cut(span))
		if side_recess > 0.0 and mid > panel_x():
			slab_cuts.append(_recess_cut())
		var holes: Array = side_holes() if absf(x1 - panel_x()) < 1e-6 else []
		_prism_holed(shell, upper_profile, x0, x1, slab_cuts, holes)
		_prism_holed(shell, lower_profile, x0, x1, slab_cuts, holes)
	# The back strip, cut by its openings.
	var strip_z := hd - strip_f
	var cuts: Array = openings.values()
	cuts.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
	var x := -hw
	for cut: Array in cuts:
		var x0 := float(cut[0])
		var x1 := float(cut[1])
		if x0 > x:
			_box(shell, Vector3(x, floor_h, -hd), Vector3(x0, seam, strip_z))
		var h0 := float(cut[2])
		var h1 := float(cut[3])
		var depth := float(cut[4])
		if h0 > floor_h:
			_box(shell, Vector3(x0, floor_h, -hd), Vector3(x1, h0, strip_z))
		if h1 < seam:
			_box(shell, Vector3(x0, h1, -hd), Vector3(x1, seam, strip_z))
		if -hd + depth < strip_z:
			_box(shell, Vector3(x0, h0, -hd + depth), Vector3(x1, h1, strip_z))
		x = x1
	_box(shell, Vector3(x, floor_h, -hd), Vector3(panel_x(), seam, strip_z))
	if side_recess > 0.0:
		var strip: Array[Vector2] = [Vector2(strip_f, floor_h), Vector2(strip_f, seam), Vector2(hd * 2.0, seam), Vector2(hd * 2.0, floor_h)]
		_prism_cut(shell, strip, panel_x(), hw, [_recess_cut()])
	# The feet.
	var pads := _st(b, BLACK)
	for at: Vector2 in feet:
		_box(pads, Vector3(at.x - 0.0052, 0.0, at.y - 0.0052), Vector3(at.x + 0.0052, floor_h, at.y + 0.0052))
	_commit(b, "Case")


# --- the details ------------------------------------------------------------------

## The right side's holes (m): round a DE-9's pin shell (its 17.4 x 8.8 D) and round the power
## DIN's shell (15.2 across), running SIDE_HOLE_DEPTH in from the side's face.
const SIDE_HOLE_D := Vector2(0.018, 0.0094)
const SIDE_HOLE_DIN := 0.0156
const SIDE_HOLE_DEPTH := 0.008

## The keyboard's dark plate in plan, [x0, x1, z0, z1]: the main keys and f1 to f7.
const WELL_SPANS := [[-0.1925, 0.1182, -0.0222, 0.0725], [0.1394, 0.1714, -0.0222, 0.0535]]


func _build_details() -> void:
	var b := {}
	var black := _st(b, BLACK)
	var metal := _st(b, METAL)
	var well := _st(b, well_color)
	# The keyboard's well: the dark plate the caps stand out of, on the slope (or on
	# the well's floor).
	var tilt := Basis(Vector3.RIGHT, atan(slope_tan))
	for span: Array in WELL_SPANS:
		var z0 := float(span[2])
		var z1 := float(span[3])
		var zm := (z0 + z1) * 0.5
		var len_z := (z1 - z0) / cos(atan(slope_tan))
		_box_turned(well, Vector3((float(span[0]) + float(span[1])) * 0.5, top_at(zm) - key_well_depth + 0.0002, zm),
			Vector3(float(span[1]) - float(span[0]), 0.0008, len_z), tilt)
	# The rear band's six grooves, 4.1 apart from f 161.
	var groove := _st(b, groove_color)
	for i in 6:
		var z := hd - (0.161 + 0.0041 * i)
		_box(groove, Vector3(-hw, band_top, z - 0.0009), Vector3(hw, band_top + 0.00015, z + 0.0009), ["-y"])
	# Inside the back's openings: their back walls.
	for key: String in openings:
		var cut: Array = openings[key]
		var wall := -hd + float(cut[4])
		_box(black, Vector3(float(cut[0]), float(cut[2]), wall - 0.0004), Vector3(float(cut[1]), float(cut[3]), wall - 0.0001), ["+z"])
	# The cassette and user ports: the board's edge, gold fingers on it.
	var board := _st(b, BOARD)
	var gold := _st(b, GOLD)
	for key: String in ["cassette", "user"]:
		var cut: Array = openings[key]
		var x0 := float(cut[0]) + 0.002
		var x1 := float(cut[1]) - 0.002
		_box(board, Vector3(x0, cassette_anchor.y - 0.000785, cassette_anchor.z), Vector3(x1, cassette_anchor.y + 0.000785, -hd + float(cut[4]) - 0.0004))
		_box(gold, Vector3(x0 + 0.001, cassette_anchor.y - 0.00088, cassette_anchor.z - 0.0001), Vector3(x1 - 0.001, cassette_anchor.y + 0.00088, cassette_anchor.z + 0.007))
	_build_wedge_ports(b)
	if openings.has("channel"):
		_box(black, Vector3(0.0611, 0.0196, -hd + 0.0035), Vector3(0.0643, 0.0236, -hd + 0.0039))
	# The expansion port: the card-edge socket's body, its face on the anchor.
	var socket := _st(b, cart_socket_color)
	_box(socket, Vector3(cart_anchor.x - cart_socket.x * 0.5, cart_anchor.y - cart_socket.y * 0.5, cart_anchor.z),
		Vector3(cart_anchor.x + cart_socket.x * 0.5, cart_anchor.y + cart_socket.y * 0.5, -hd + float(openings["cart"][4]) - 0.0004))
	# The right side: the black panel (holed round the sockets), the sockets, the rocker.
	var px := panel_x()
	var side_plate := PackedVector2Array([Vector2(hd - float(side_panel[1]), float(side_panel[2])), Vector2(hd - float(side_panel[0]), float(side_panel[2])),
		Vector2(hd - float(side_panel[0]), float(side_panel[3])), Vector2(hd - float(side_panel[1]), float(side_panel[3]))])
	for piece: PackedVector2Array in _cut_holes([side_plate], side_holes()):
		var pts: Array[Vector2] = []
		for q in piece:
			pts.append(q)
		_prism(black, pts, px, px + 0.0003)
	_build_side_ports(b)
	# The top: the badge's plate and the POWER plate with the lamp's ring.
	var badge := _st(b, badge_plate)
	_box(badge, Vector3(-0.176, band_top, -0.065 - 0.00535), Vector3(-0.069, band_top + 0.0004, -0.065 + 0.00535), ["-y"])
	var plate := _st(b, power_plate)
	_box(plate, Vector3(0.1305, band_top, led_at.z - 0.0035), Vector3(0.1555, band_top + 0.0003, led_at.z + 0.0035), ["-y"])
	_tube(black, led_at, Vector3.UP, 0.004, 0.0012)
	_commit(b, "Details", {GOLD.to_html(): 0.3, METAL.to_html(): 0.35})
	# The lamp: a red dome of its own, so it can glow.
	var lens := MeshInstance3D.new()
	lens.name = "PowerLed"
	var dome := SphereMesh.new()
	dome.radius = 0.0025
	dome.height = 0.0036
	dome.radial_segments = 12
	dome.rings = 4
	dome.is_hemisphere = true
	lens.mesh = dome
	lens.material_override = null
	lens.set_surface_override_material(0, _mat(Color(0.45, 0.04, 0.03), 0.3))
	add_child(lens)
	lens.position = led_at + Vector3(0.0, 0.0012, 0.0)
	_power_light_mesh = lens
	prep_power_light(LED_COLOR, LED_GLOW_COLOR, led_glow_energy(), led_lit)
	lift_power_glow(Vector3.UP)
	# The ON rocker: a mesh of its own, the power button's cap.
	_rocker = MeshInstance3D.new()
	_rocker.name = "PowerSwitch"
	var rocker_box := BoxMesh.new()
	rocker_box.size = rocker_size
	_rocker.mesh = rocker_box
	_rocker.set_surface_override_material(0, _mat(Color(0.17, 0.17, 0.18), 0.45))
	add_child(_rocker)
	_rocker.position = rocker_at + Vector3(rocker_size.x * 0.5, 0.0, 0.0)
	# The printing.
	_print("Badge", badge_text, Vector3(-0.1225, band_top + 0.0005, -0.065), Basis(Vector3.RIGHT, -PI * 0.5), 0.0065, badge_ink)
	_print("PowerPlate", "POWER", Vector3(0.140, band_top + 0.0004, led_at.z), Basis(Vector3.RIGHT, -PI * 0.5), 0.0042, power_ink)
	var side := Basis(Vector3.UP, PI * 0.5)
	for i in port_anchors.size():
		var mouth: Vector3 = port_anchors[i]
		var words := "CONTROL PORT %d" % (i + 1) if port_anchors.size() > 1 else "CONTROL PORT"
		_print("PortLegend%d" % (i + 1), words, Vector3(px + 0.0005, legend_y, mouth.z), side, 0.0028, Color(0.85, 0.85, 0.82))
	_print("PowerLegend", "POWER", Vector3(px + 0.0005, legend_y, power_anchor.z), side, 0.0028, Color(0.85, 0.85, 0.82))
	_print("OnLegend", "ON", Vector3(px + 0.0005, legend_y, rocker_at.z), side, 0.0028, Color(0.85, 0.85, 0.82))
	# The inlet's mouth, under the name SystemPower looks for (MODEL_INLETS).
	var dc := Marker3D.new()
	dc.name = "DCInPort"
	dc.set_meta(&"out", Vector3.RIGHT)
	add_child(dc)
	dc.position = power_anchor
	var marks: Array = [["CartridgeAnchor", cart_anchor], ["SerialAnchor", serial_anchor],
			["CassetteAnchor", cassette_anchor], ["AVAnchor", av_anchor], ["PowerAnchor", power_anchor]]
	for i in port_anchors.size():
		marks.append(["ControlPort%dAnchor" % (i + 1), port_anchors[i]])
	for pair: Array in marks:
		var m := Marker3D.new()
		m.name = str(pair[0])
		add_child(m)
		m.position = pair[1]


## The back's DINs and RF (ConnectorShapes, the 64's and VIC-20's sizes from
## commodore/c64/console and common/din.py): SERIAL's 6-pin in its pocket, A/V's DIN on the
## back (in its pocket on the VIC-20), RF's phono in its window. Each mouth on its anchor; a
## socket with only its pocket's floor behind it keeps its insert in front of that floor.
func _build_wedge_ports(b: Dictionary) -> void:
	var roles := {"metal": METAL, "core": BLACK, "cavity": Color(0.02, 0.02, 0.02)}
	_pocket_din(b, roles, serial_anchor, -hd + float(openings["serial"][4]) - 0.0004, "240-6")
	if openings.has("av"):
		_pocket_din(b, roles, av_anchor, -hd + float(openings["av"][4]) - 0.0004, av_din_layout)
	else:
		# On the back's face itself: the shell's rim 0.8 out, the insert 0.5 under it.
		ConnectorShapes.din_socket(_connector_sink(b, _rear_frame(av_anchor + Vector3(0.0, 0.0, -0.0008)), roles), av_din_layout, 0.8, 0.5)
	if openings.has("rf"):
		var tip := Vector3(0.0355, 0.0239, -hd + 0.006 - 0.0004 - 0.004)
		ConnectorShapes.rca_jack(_connector_sink(b, _rear_frame(tip), roles), 4.0, 3.2, 1.6)


## A DIN in a pocket whose back wall's face is at `floor_z`: its mouth on the anchor, or
## 0.8 out of the wall where the anchor is nearer it than that (the VIC-20's are 0.4 BEHIND
## it), its insert 0.2 in front of the wall so nothing lies on it.
func _pocket_din(b: Dictionary, roles: Dictionary, at: Vector3, floor_z: float, layout: String) -> void:
	var mouth := at
	mouth.z = minf(at.z, floor_z - 0.0008)
	var proud := (floor_z - mouth.z) / 0.001
	ConnectorShapes.din_socket(_connector_sink(b, _rear_frame(mouth), roles), layout, proud, minf(2.0, proud - 0.2))


## The right side's sockets in their holes: each CONTROL PORT's male DE-9 (its flange 6 in),
## POWER's round DIN, the holes' dark walls.
func _build_side_ports(b: Dictionary) -> void:
	var roles := {"metal": METAL, "core": BLACK, "cavity": Color(0.02, 0.02, 0.02)}
	var px := panel_x()
	for at: Vector3 in port_anchors:
		var s := _connector_sink(b, _right_frame(at), roles)
		var face := (px - at.x) / 0.001
		ConnectorShapes.dsub_socket(s, "E", true, -6.0, false)
		ConnectorShapes.walls(s, "cavity", ConnectorShapes.rrect(SIDE_HOLE_D.x / 0.001 - 0.1, SIDE_HOLE_D.y / 0.001 - 0.1, 0.0, 0),
			face - SIDE_HOLE_DEPTH / 0.001, face, true)
	var ps := _connector_sink(b, _right_frame(power_anchor), roles)
	var pface := (px - power_anchor.x) / 0.001
	ConnectorShapes.din_socket(ps, "270-7", maxf(-pface, 0.0) + 1.0)
	ConnectorShapes.walls(ps, "cavity", ConnectorShapes.circle(SIDE_HOLE_DIN / 0.001 * 0.5 - 0.05, 24), pface - SIDE_HOLE_DEPTH / 0.001, pface, true)


## The glow's energy: its peak on the case, led_lit, times LED_STANDOFF squared.
func led_glow_energy() -> float:
	return led_lit * LED_STANDOFF * LED_STANDOFF


## The glow LED_STANDOFF out of the lens along `normal` (this model's frame), so the case
## round the lens is that far from it. RetroSystemModel hangs it in front of the lens
## (+Z), for a lamp in a front panel; on a top that left it a millimeter or two over the
## plastic, which then took the inverse square of THAT and burned white.
func lift_power_glow(normal: Vector3) -> void:
	if _power_light_glow == null or _power_light_mesh == null:
		return
	var lens := _power_light_mesh.transform * _power_light_mesh.get_aabb().get_center()
	_power_light_glow.position = lens + normal.normalized() * LED_STANDOFF


func _print(node_name: String, text: String, at: Vector3, basis: Basis, height: float, color: Color) -> Label3D:
	var l := _label(text, height, color)
	l.name = node_name
	add_child(l)
	l.transform = Transform3D(basis, at)
	return l


func _label(text: String, line_h: float, color: Color) -> Label3D:
	var l := Label3D.new()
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
	l.visibility_range_end = LEGEND_RANGE
	return l


# --- the keyboard -------------------------------------------------------------------

## A cap's frame: its local -Y is the press, x across.
func cap_basis() -> Basis:
	var up := -press_dir.normalized()
	var z := Vector3.RIGHT.cross(up).normalized()
	return Basis(Vector3.RIGHT, up, z)


## The press in this model's frame.
func press() -> Vector3:
	return press_dir.normalized() * KEY_TRAVEL


## One key's press, for a keyboard whose keys do not all go as far (the Ataris' console and
## function keys): the same as every other's here.
func press_of(_code: int) -> Vector3:
	return press()


## A cap's mesh, its top's middle at its origin, hanging down its -Y.
static func _cap_mesh(units: float) -> ArrayMesh:
	var base := Vector2(units * KEY_PITCH - (KEY_PITCH - CAP_BASE), CAP_BASE)
	var top := base - CAP_TOP_IN
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var t := [Vector3(-top.x, 0, -top.y), Vector3(top.x, 0, -top.y), Vector3(top.x, 0, top.y), Vector3(-top.x, 0, top.y)]
	var bt := [Vector3(-base.x, -CAP_H * 2.0, -base.y), Vector3(base.x, -CAP_H * 2.0, -base.y),
		Vector3(base.x, -CAP_H * 2.0, base.y), Vector3(-base.x, -CAP_H * 2.0, base.y)]
	for i in 4:
		t[i] = t[i] * Vector3(0.5, 1.0, 0.5)
		bt[i] = bt[i] * Vector3(0.5, 0.5, 0.5)
	_quad(st, t[0], t[1], t[2], t[3], Vector3.UP)
	for i in 4:
		var a: Vector3 = t[i]
		var b: Vector3 = t[(i + 1) % 4]
		var c: Vector3 = bt[(i + 1) % 4]
		var d: Vector3 = bt[i]
		var n := (b - a).cross(d - a).normalized()
		var mid := (a + b + c + d) * 0.25
		if n.dot(Vector3(mid.x, 0.0, mid.z)) < 0.0:
			n = -n
		_quad(st, a, b, c, d, n)
	return st.commit()


func _build_keyboard() -> void:
	var holder := Node3D.new()
	holder.name = "Keys"
	add_child(holder)
	var basis := cap_basis()
	var meshes := {}
	var key_mat := _mat(KEY_COLOR, 0.62)
	var fkey_mat := _mat(fkey_color, 0.62)
	for row: Array in keys:
		var units := float(row[4])
		if not meshes.has(units):
			meshes[units] = _cap_mesh(units)
		var cap := MeshInstance3D.new()
		cap.name = "Key_%s" % str(row[0])
		cap.mesh = meshes[units]
		var is_f := str(row[0]).begins_with("F") and str(row[0]).length() == 2
		cap.material_override = fkey_mat if is_f else key_mat
		holder.add_child(cap)
		cap.transform = Transform3D(basis, row[3])
		var legend := str(row[1])
		if not legend.is_empty():
			var l := _label(legend, _legend_height(legend, units), LEGEND)
			l.name = "Legend"
			cap.add_child(l)
			l.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 0.0002, 0.0))
		var code := int(row[2])
		_caps[code] = [cap, cap.position]
		if bool(row[5]):
			_latching[code] = false
		_add_key(cap, code, units)
	print("[%s] keyboard: %d keys wired, %d latching" % [log_tag, _caps.size(), _latching.size()])


## A legend's line height: as big as its cap's top lets it be, 4.5 mm at most.
static func _legend_height(text: String, units: float) -> float:
	var lines := text.split("\n")
	var longest := 0
	for line in lines:
		longest = maxi(longest, line.length())
	var top_w := units * KEY_PITCH - (KEY_PITCH - CAP_BASE) - CAP_TOP_IN.x
	var top_d := CAP_BASE - CAP_TOP_IN.y
	return minf(0.0045, minf(top_d * 0.8 / float(lines.size()), top_w * 0.85 / (0.62 * float(longest))))


## A button of the game's on each cap: a touch zone whose hover outline is the cap's
## (set_outline_mesh); the cap itself moves in _show_key, for a press from anywhere.
func _add_key(cap: MeshInstance3D, code: int, units: float) -> void:
	var key := VRButton.new()
	key.name = str(cap.name).replace("Key_", "KeyButton_")
	key.trigger_radius = KEY_REACH
	key.depress_depth = 0.001
	key.state_tint = false
	key.set_meta(key_meta, code)
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(units * KEY_PITCH - (KEY_PITCH - CAP_BASE) - 0.002, 0.006, CAP_BASE - 0.002)
	col.shape = box
	col.position = Vector3(0.0, -0.003, 0.0)
	key.add_child(col)
	var mark := MeshInstance3D.new()
	mark.name = "ButtonMesh"
	var speck := BoxMesh.new()
	speck.size = Vector3(0.001, 0.001, 0.001)
	mark.mesh = speck
	mark.visible = false
	key.add_child(mark)
	key.transform = cap.transform
	add_child(key)
	key.set_outline_mesh(cap)
	key.depress_axis = Vector3.DOWN
	key.button_pressed.connect(_on_key.bind(key))
	_keys.append(key)


## The key buttons, for tests and probes.
func key_buttons() -> Array[VRButton]:
	return _keys


## The cap of a RETROK code, or null.
func cap_of(code: int) -> Node3D:
	var entry: Variant = _caps.get(code)
	return (entry as Array)[0] as Node3D if entry is Array else null


## Where a cap rests, in this model's frame.
func cap_rest(code: int) -> Vector3:
	var entry: Variant = _caps.get(code)
	return (entry as Array)[1] if entry is Array else Vector3.ZERO


func _powered() -> bool:
	return _host != null and is_instance_valid(_host) and bool(_host.get("is_powered_on")) \
		and _host.has_method("_core_key")


## A key down at the core while its finger or pointer stays on it, and at least
## KEY_MIN_HOLD. A latching key goes down on one press and up on the next. Nothing
## goes to a computer that is off.
func _on_key(key: VRButton) -> void:
	var code := int(key.get_meta(key_meta))
	if not _powered():
		return
	if _latching.has(code):
		var latched := not bool(_latching[code])
		_latching[code] = latched
		_send(code, latched)
		return
	if _down.has(code):
		return
	_down[code] = [key, Time.get_ticks_msec()]
	_send(code, true)


func _process(_delta: float) -> void:
	if _down.is_empty():
		return
	var now := Time.get_ticks_msec()
	for code: int in _down.keys():
		var entry: Array = _down[code]
		var key := entry[0] as VRButton
		if (not is_instance_valid(key) or not key.is_held()) and now - int(entry[1]) >= int(KEY_MIN_HOLD * 1000.0):
			_down.erase(code)
			_send(code, false)


## To the machine; the cap moves at once (the machine also reports the key back
## through on_core_key, which moves it to where it already is).
func _send(code: int, down: bool) -> void:
	_show_key(code, down)
	if _host != null and is_instance_valid(_host) and _host.has_method("_core_key"):
		_host.call("_core_key", code, down)


## The game's word that a key reached the core, from any source.
func on_core_key(retrok: int, down: bool) -> void:
	if _latching.has(retrok):
		_latching[retrok] = down
	_show_key(retrok, down)


## Moves the cap for `code` down or back up. Only the cap moves: nothing is sent.
func _show_key(code: int, down: bool) -> void:
	var entry: Variant = _caps.get(code)
	if entry == null:
		return
	var cap := (entry as Array)[0] as Node3D
	var rest: Vector3 = (entry as Array)[1]
	if not is_instance_valid(cap):
		return
	var target := rest + press_of(code) if down else rest
	var running: Variant = _tweens.get(cap)
	if running is Tween and (running as Tween).is_valid() and (running as Tween).is_running():
		# A quick tap: the press lands before the cap comes back up, so every press
		# shows its full travel even on a long frame. A tween that has started takes
		# no new steps (Godot refuses them, and the cap stayed down), so the press is
		# finished by a new one that then brings the cap back.
		(running as Tween).kill()
		if not down:
			var pressed := rest + press_of(code)
			var left := cap.position.distance_to(pressed) / maxf(press_of(code).length(), 1e-6)
			var tw := create_tween()
			tw.tween_property(cap, "position", pressed, KEY_TWEEN * clampf(left, 0.0, 1.0))
			tw.tween_property(cap, "position", target, KEY_TWEEN)
			_tweens[cap] = tw
			return
	if not is_inside_tree():
		cap.position = target
		return
	var tw := create_tween()
	tw.tween_property(cap, "position", target, KEY_TWEEN)
	_tweens[cap] = tw


func _release_all_keys() -> void:
	for code: int in _down.keys():
		_send(code, false)
	_down.clear()
	for code: int in _latching.keys():
		if bool(_latching[code]):
			_latching[code] = false
			_send(code, false)


func _exit_tree() -> void:
	_release_all_keys()


# --- power --------------------------------------------------------------------

func on_power_on() -> void:
	super()
	set_power_light(true)


## Off, the lamp goes out and every key still down is let go: a core that never sees
## the key-up believes it held for the rest of the session.
func on_power_off() -> void:
	super()
	set_power_light(false)
	_release_all_keys()


## The rocker on the right side is POWER; the 64 has no RESET and nothing to eject.
func configure_buttons(power_btn: VRButton, reset_btn: VRButton, eject_btn: VRButton) -> void:
	for btn: VRButton in [reset_btn, eject_btn]:
		if btn != null:
			btn.set_active(false)
	# POWER is the rocker on the right side, a switch that stays where it is thrown: its
	# upper half in for ON (the models' README: it rocks 8 degrees about the front-to-back
	# axis). The C64's, the VIC-20's and the C128's alike; their GLBs draw it at an end
	# (rocker_drawn_deg), these primitives flat.
	if _rocker != null:
		build_power_rocker(power_btn, _rocker, Vector3.RIGHT, Vector3.UP, ROCKER_THROW_DEG, rocker_drawn_deg)
	for btn: VRButton in [power_btn, reset_btn, eject_btn]:
		if btn == null:
			continue
		var lbl := btn.get_node_or_null("ButtonLabel") as Label3D
		if lbl != null:
			lbl.hide()


# --- the cartridge ------------------------------------------------------------------

func configure_cartridge_slot(slot: Node3D) -> void:
	slot.transform = Transform3D(_CART, cartridge_middle())
	var visual := slot.get_node_or_null("SlotVisual") as MeshInstance3D
	if visual != null:
		visual.hide()


## Where a seated cartridge's box has its middle, in this model's frame.
func cartridge_middle() -> Vector3:
	return cart_anchor + _CART * (cart_mid - cart_edge) + Vector3(0.0, 0.0, cart_seat)


## Into the back, toward the front: the cartridge's own -Y.
func get_cartridge_insert_direction() -> Vector3:
	return global_transform.basis.z.normalized()


# --- the units' cords ------------------------------------------------------------

## The Datasette's plug goes onto the cassette port's board edge and the 1541's into
## the SERIAL DIN, both on the back and both along +Z: the anchors carry no turn, so
## their +Z is the way the plug goes in, as place_lead_socket_at wants.
func configure_lead_socket(connector: String, socket: Node3D, index := 0, count := 1) -> void:
	var anchor: Node3D = null
	match connector:
		"cbm_cassette":
			anchor = get_node_or_null("CassetteAnchor") as Node3D
		"cbm_serial":
			anchor = get_node_or_null("SerialAnchor") as Node3D
	if anchor == null:
		super(connector, socket, index, count)
		return
	place_lead_socket_at(socket, anchor)


# --- the joystick ports ---------------------------------------------------------------

## CONTROL PORT 1 and 2 on the right side, port 1 nearer the front. A zone's +Z points
## out of the face its socket is in, so here it is turned to +X, and a plug travels in
## along the zone's -Z; rolled half round about that axis to undo the grab point's
## flip, so the plug's wide side (+Y) is up (as xenu.c64's breadbin).
func configure_controller_ports(port_zones: Array) -> void:
	var into_side := Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, PI)
	for i in range(mini(port_zones.size(), port_anchors.size())):
		var zone: Node3D = port_zones[i]
		if zone != null:
			zone.transform = Transform3D(into_side, port_anchors[i])
	hide_port_placeholders(port_zones)


# --- A/V --------------------------------------------------------------------------

## Picture and mono sound, both out of the one A/V DIN.
func av_port_channels() -> Array:
	return [RcaPort.Channel.VIDEO, RcaPort.Channel.AUDIO_L]


## One socket for both: the DIN (a MultiAvPort tells the lead's two cords apart).
func av_ports_are_multi_way() -> bool:
	return true


func av_multi_port_scene() -> String:
	return av_port_scene


## At the DIN's mouth, turned half round about X: its +Z out of the back and its +Y down,
## so a seated plug (its grab point's half turn) stands key up, as xenu.c64's socket.
func configure_av_ports(ports: Array) -> void:
	for port: Node3D in ports:
		port.position = av_anchor
		port.rotation = Vector3(PI, 0.0, 0.0)


## No plate: a multi-way socket gets none (SystemAvPorts), and the back is too low for one.
func configure_av_legend(legend: AvLegend) -> void:
	if legend != null:
		legend.hide()


func configure_cable_attach(attach_point: Node3D) -> void:
	attach_point.position = av_anchor
	var v := attach_point.get_node_or_null("PortVisual") as MeshInstance3D
	if v != null:
		v.visible = false


# --- placement ----------------------------------------------------------------------

## The case up to under the keys in front, and the whole rear band behind them.
func configure_collision(host: Node3D) -> void:
	var front := AABB(Vector3(-hw, 0.0, KEYS_BACK_Z), Vector3(hw * 2.0, front_top, hd - KEYS_BACK_Z))
	var rear := AABB(Vector3(-hw, 0.0, -hd), Vector3(hw * 2.0, band_top, KEYS_BACK_Z + hd))
	for path in ["CollisionShape3D", "PointerArea/CollisionShape3D"]:
		var col := host.get_node_or_null(path) as CollisionShape3D
		if col == null or not (col.shape is BoxShape3D):
			continue
		col.shape = col.shape.duplicate()
		(col.shape as BoxShape3D).size = front.size
		col.position = front.get_center()
		var body := col.get_parent()
		if body == null or body.has_node("RearBandShape3D"):
			continue
		var back := CollisionShape3D.new()
		back.name = "RearBandShape3D"
		var shape := BoxShape3D.new()
		shape.size = rear.size
		back.shape = shape
		body.add_child(back)
		back.position = rear.get_center()
