## RetroSystemModelVic20Wedge -- a primitive Commodore VIC-20 CR, the cost-reduced
## breadbin the C64 later took over, at the sizes of RetroXR-models'
## commodore/vic20/console (README "Empties", MEASUREMENTS.md, exports/keymap.json).
## The C64's wedge (RetroSystemModelC64Wedge) with the VIC-20's own numbers: the same
## tooling and the same 66 keys, so only what differs is here.
##
## What differs from the 64's:
##   the case       off-white; 70.4 at the rear band, the seam 28.7 up, the top rising
##                  7.7 degrees from 52.3 at 18.9 behind the front; the keys in a well
##                  let 4 mm into the top (the space bar's top is under the side's
##                  outline: the real one has a floor of its own);
##   the keys       the same layout and RETROK codes, each row at its own height off
##                  the side photograph (keymap.json), pressed 4 mm along the 7.7-degree
##                  plate's normal; f1 to f7 tan;
##   the right side ONE CONTROL PORT; the black panel sits in a recess, the ON rocker
##                  and the 7-pin DIN POWER socket in it (the C64's supply: the CR takes
##                  the same plug and voltages);
##   the back       the expansion window 142.6 wide with the blue-green 44-way socket
##                  12 in, which takes the VIC-20's wide cartridges (138 x 78 x 15);
##                  the serial and A/V DINs in pockets; the cassette and user ports'
##                  board edges; no RF jack or channel switch (a modulator went on the
##                  A/V DIN). The A/V DIN is the 5-pin socket (vic20_av_port.tscn, taking
##                  vic20_av_plug), the game's A/V Cable (vic20_av_cable.tscn) its lead;
##                  xenu.vic20 brings its own.
##
## Anchors and the cartridge's seat are xenu.vic20's (vic20_model.gd), the README's.
class_name RetroSystemModelVic20Wedge
extends RetroSystemModelC64Wedge

## The rows' (height, depth) of their tops' middles, by the 64's row depth: the x of
## every key is the 64's (keymap.json).
const _ROWS := {
	-0.01258: Vector2(0.074996, -0.0124),
	0.00604: Vector2(0.071026, 0.006286),
	0.02492: Vector2(0.06783, 0.025078),
	0.04394: Vector2(0.065922, 0.044043),
	0.06283: Vector2(0.0545, 0.061722),
}


func _init() -> void:
	floor_h = 0.004
	seam = 0.0287
	band_top = 0.0704
	slope_f = 0.0189
	slope_h = 0.0523
	slope_tan = 0.13518
	upper_profile = [
		Vector2(0.0, seam), Vector2(0.0, 0.042), Vector2(0.0025, 0.0485), Vector2(0.008, 0.0513),
		Vector2(slope_f, slope_h), Vector2(0.1528, band_top), Vector2(0.1981, band_top), Vector2(0.206, seam),
	]
	# The bottom shell back to where the expansion window's 30 mm begins.
	strip_f = 0.176
	lower_profile = [
		Vector2(0.0, seam), Vector2(0.0, 0.020), Vector2(0.0047, 0.0087), Vector2(0.016, floor_h),
		Vector2(strip_f, floor_h), Vector2(strip_f, seam),
	]
	# [x0, x1, h0, h1, depth in from the back face]: the DIN pockets stop at the seam here.
	openings = {
		"user": [-0.1863, -0.1103, floor_h, 0.0184, 0.026],
		"cassette": [-0.1007, -0.0503, floor_h, 0.0184, 0.026],
		"serial": [-0.0404, -0.0201, 0.0106, seam, 0.004],
		"av": [-0.0107, 0.0096, 0.0106, seam, 0.004],
		"cart": [0.0184, 0.161, 0.012, seam, 0.030],
	}
	key_well_depth = 0.004
	case_color = Color8(222, 218, 198)
	fkey_color = Color8(150, 125, 90)
	well_color = Color8(34, 31, 27)
	groove_color = Color8(178, 174, 158)
	feet = [Vector2(-0.134, 0.064), Vector2(0.134, 0.064), Vector2(-0.1685, -0.066), Vector2(0.1685, -0.066)]
	cart_anchor = Vector3(0.0887, 0.0178, -0.091)
	port_anchors = [Vector3(0.199, 0.0185, -0.0073)]
	power_anchor = Vector3(0.1986, 0.0211, -0.0732)
	serial_anchor = Vector3(-0.0303, 0.0217, -0.099)
	cassette_anchor = Vector3(-0.0755, 0.008715, -0.1005)
	av_anchor = Vector3(-0.0007, 0.0217, -0.099)
	av_port_scene = "res://Scenes/Objects/cables/vic20_av_port.tscn"
	av_din_layout = "240"
	led_at = Vector3(0.152, band_top, -0.069)
	# The cartridge (commodore/vic20/cart): its board edge's middle (0, 0, 4.8 mm) on the
	# socket's slot face, then 8 further in; its box's middle (0, 39.0, 7.5).
	cart_edge = Vector3(0.0, 0.0, 0.0048)
	cart_mid = Vector3(0.0, 0.039, 0.0075)
	cart_seat = 0.008
	cart_socket = Vector2(0.1065, 0.0106)
	cart_socket_color = Color8(56, 104, 108)
	press_dir = Vector3(0.0, -0.99098, -0.13399)
	var placed: Array = []
	for row: Array in KEYS:
		var at: Vector3 = row[3]
		var yz: Vector2 = Vector2(at.y, at.z)
		for key: float in _ROWS:
			if absf(key - at.z) < 1e-5:
				yz = _ROWS[key]
		var copy := row.duplicate()
		copy[3] = Vector3(at.x, yz.x, yz.y)
		placed.append(copy)
	keys = placed
	front_top = 0.050
	# The black panel, 2 mm inside a recess whose floor the DE-9's shell stands 1.3 off.
	side_panel = [-0.0874, 0.0184, 0.011, 0.0348]
	side_recess = hw - (port_anchors[0].x - 0.0013)
	rocker_at = Vector3(panel_x(), 0.0185, -0.0405)
	rocker_size = Vector3(0.003, 0.0135, 0.0129)
	legend_y = 0.0318
	badge_text = "commodore VIC 20"
	badge_plate = Color(0.05, 0.05, 0.055)
	badge_ink = Color(0.78, 0.78, 0.76)
	power_plate = Color(0.05, 0.05, 0.055)
	power_ink = Color(0.78, 0.78, 0.76)
	key_meta = &"vic20_key"
	log_tag = "VIC20Wedge"
