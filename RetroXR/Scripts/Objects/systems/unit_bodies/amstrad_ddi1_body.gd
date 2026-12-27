## AmstradDdi1Body -- the Amstrad DDI-1 3-inch disc drive, built (UnitBody).
##
## 105 x 75 x 280 mm, laid out from RetroXR-models amstrad/cpc/disk-drive (params.py; Y up from the
## table, +Z the front, the lid's front at z 140): a charcoal lid over a bottom that both lean in from
## their seam, slots down both edges of the lid and in two columns at the back, the drive's black
## front with the wide slot, the flap that hangs in it (FlapPivot), the eject button (EjectButtonPivot)
## and the red disc lamp (LampDisc), the badge and the green power lamp below, and on the back the
## power switch (drawn), the 34-way header (DriveAnchor) and the mains cord's relief (PowerCordExit).
class_name AmstradDdi1Body
extends UnitBody

const SEAM := 31.3
const TOP := 75.0
const LID_Z := 140.0
const PANEL_Z := 142.0
## The lid is solid behind this: the slot is open in front of it.
const SOLID_Z := 129.0
const BASE_FRONT := 138.5
const BASE_BACK := -137.2
const BUTTON_Z := 144.8
const FLAP := Vector3(0.0, 63.4, 133.6)
const EJECT := Vector3(32.5, 39.45, 144.8)
const HEADER := Vector3(-2.0, 16.8, -137.0)
const CORD := Vector3(41.5, 30.0, -186.0)

const CASE := Color8(72, 74, 76)
const SLOT := Color8(46, 47, 49)
const BLACK := Color8(22, 22, 23)


func _build() -> void:
	offset_mm = Vector3(0.0, -TOP * 0.5, (LID_Z - BUTTON_Z) * 0.5)
	var case := [SOLID, CASE]
	var cavity := [CAVITY, Color8(4, 4, 4)]
	var panel := [GLOSS, Color8(29, 28, 30)]
	var lid := PackedVector2Array([Vector2(-52.0, SEAM), Vector2(52.0, SEAM), Vector2(48.6, 71.5), Vector2(47.6, 74.0),
		Vector2(45.1, TOP), Vector2(-45.1, TOP), Vector2(-47.6, 74.0), Vector2(-48.6, 71.5)])
	extrude(case, lid, -LID_Z, SOLID_Z)
	extrude(case, PackedVector2Array([Vector2(-48.45, 1.0), Vector2(48.45, 1.0), Vector2(52.5, SEAM), Vector2(-52.5, SEAM)]),
		BASE_BACK, BASE_FRONT)
	# The lid's front edge round the black panel.
	extrude(case, PackedVector2Array([Vector2(-48.86, 68.4), Vector2(48.86, 68.4), Vector2(48.6, 71.5), Vector2(47.6, 74.0),
		Vector2(45.1, TOP), Vector2(-45.1, TOP), Vector2(-47.6, 74.0), Vector2(-48.6, 71.5)]), SOLID_Z, LID_Z)
	extrude(case, PackedVector2Array([Vector2(48.2, SEAM), Vector2(52.0, SEAM), Vector2(48.86, 68.4), Vector2(48.2, 68.4)]), SOLID_Z, LID_Z)
	extrude(case, PackedVector2Array([Vector2(-52.0, SEAM), Vector2(-48.2, SEAM), Vector2(-48.2, 68.4), Vector2(-48.86, 68.4)]), SOLID_Z, LID_Z)
	_slots(case)
	_front(panel, cavity)
	_back(cavity)
	for x: float in [-38.0, 38.0]:
		for z: float in [-122.0, 122.0]:
			tube([SOLID, BLACK], Vector3(x, 1.2, z), Vector3.DOWN, 5.0, 1.2, 14)
	node("Body", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	_badge()

	_at = FLAP
	box([SOLID, Color8(46, 49, 56)], Vector3(-40.7, 45.9, 133.0), Vector3(40.7, 63.0, 134.2))
	box([SOLID, Color8(46, 49, 56)], Vector3(-17.2, 63.0, 133.0), Vector3(17.1, 64.0, 134.2), ["-y"])
	node("FlapPivot", "", FLAP)
	node("Flap", "FlapPivot", FLAP, Quaternion.IDENTITY, true)

	_at = EJECT
	box([GLOSS, Color8(15, 14, 15)], Vector3(24.9, 36.4, 136.0), Vector3(40.1, 42.5, BUTTON_Z), ["-z"])
	node("EjectButtonPivot", "", EJECT)
	node("EjectButton", "EjectButtonPivot", EJECT, Quaternion.IDENTITY, true)

	_at = Vector3(-19.3, 37.1, -139.3)
	box([SOLID, BLACK], Vector3(-22.6, 34.5, -141.2), Vector3(-16.0, 39.7, -139.0), ["+z"])
	node("PowerSwitchPivot", "", _at)
	node("PowerSwitch", "PowerSwitchPivot", _at, Quaternion.IDENTITY, true)

	_at = Vector3.ZERO
	box([UnitBody.lamp(Color8(105, 14, 26)), Color.WHITE], Vector3(-39.6, 37.3, PANEL_Z - 0.5), Vector3(-34.1, 39.8, PANEL_Z + 0.12), ["-z"])
	node("LampDisc", "", Vector3.ZERO, Quaternion.IDENTITY, true)

	node("DiscSeatAnchor", "", Vector3(0.0, 51.9, 90.4), Quaternion(-0.70711, 0.0, 0.0, 0.70711))
	# +Z the way a plug goes in, which is identity on a back face.
	node("DriveAnchor", "", HEADER)
	node("PowerCordExit", "", CORD)


## Half the case's width at height `y`: both halves lean in from the seam.
static func _half(y: float) -> float:
	return lerpf(48.45, 52.5, (y - 1.0) / (SEAM - 1.0)) if y < SEAM else lerpf(52.0, 48.6, (y - SEAM) / (71.5 - SEAM))


## A dark band on both sides about `z`, from `y0` (hw0 half long) up to `y1` (hw1).
func _side_band(paint: Array, z: float, hw0: float, hw1: float, y0: float, y1: float, proud := 0.05) -> void:
	for s: float in [-1.0, 1.0]:
		var a := s * (_half(y0) + proud)
		var b := s * (_half(y1) + proud)
		quad(paint, Vector3(a, y0, z - hw0), Vector3(a, y0, z + hw0), Vector3(b, y1, z + hw1), Vector3(b, y1, z - hw1),
			Vector3(s, 0.0, 0.0))


## The slots: 46 over each edge of the lid, two columns of 19 behind, 38 a side in the bottom; and
## the two screws a side, each in an arch over a channel.
func _slots(case: Array) -> void:
	var slot := [SOLID, SLOT]
	var open := [CAVITY, Color8(14, 14, 15)]
	for i in 46:
		var z := 109.0 - 5.08 * float(i)
		var paint: Array = open if (i >= 26 and i < 34) or (i >= 38 and i < 42) else slot
		for s: float in [-1.0, 1.0]:
			top(paint, minf(s * 36.1, s * 45.1), maxf(s * 36.1, s * 45.1), z - 1.1, z + 1.1, TOP + 0.05)
			quad(paint, Vector3(s * 45.1, TOP + 0.05, z - 1.1), Vector3(s * 45.1, TOP + 0.05, z + 1.1),
				Vector3(s * 48.68, 71.5, z + 1.1), Vector3(s * 48.68, 71.5, z - 1.1), Vector3(s, 0.8, 0.0).normalized())
			if i >= 27:
				top(open if i < 42 else slot, minf(s * 2.04, s * 17.0), maxf(s * 2.04, s * 17.0), z - 1.1, z + 1.1, TOP + 0.05)
		_side_band(slot, z, 1.1, 1.1, 57.4, 71.5)
	for i in 41:
		if i < 9 or i > 11:
			_side_band(slot, 97.0 - 5.03 * float(i), 1.0, 1.0, 1.2, 16.0)
	var recess := [SOLID, CASE.darkened(0.22)]
	for z: float in [107.0, 46.7]:
		_side_band(recess, z, 7.0, 4.3, 1.2, SEAM)
		_side_band(recess, z, 4.3, 4.3, SEAM, 37.0)
		_side_band(recess, z, 4.3, 2.0, 37.0, 39.6)
		for s: float in [-1.0, 1.0]:
			tube([METAL, Color8(158, 159, 160)], Vector3(s * _half(36.1), 35.6, z), Vector3(s, 0.0, 0.0), 2.4, 0.15, 10)
	# The seam: the lid's foot is a little narrower than the bottom's top.
	for s: float in [-1.0, 1.0]:
		quad(case, Vector3(s * 52.0, SEAM, -LID_Z), Vector3(s * 52.5, SEAM, BASE_BACK), Vector3(s * 52.5, SEAM, BASE_FRONT),
			Vector3(s * 52.0, SEAM, LID_Z), Vector3.UP)


## The drive's own front, built round its slot; the lamps' windows and the button's well.
func _front(panel: Array, cavity: Array) -> void:
	box(panel, Vector3(-48.2, 31.5, SOLID_Z), Vector3(48.2, 48.6, PANEL_Z), ["-z"])
	for s: float in [-1.0, 1.0]:
		box(panel, Vector3(minf(s * 41.4, s * 48.2), 48.6, SOLID_Z), Vector3(maxf(s * 41.4, s * 48.2), 68.4, PANEL_Z), ["-z", "-y"])
		box(panel, Vector3(minf(s * 17.35, s * 41.4), 60.2, SOLID_Z), Vector3(maxf(s * 17.35, s * 41.4), 68.4, PANEL_Z), ["-z"])
	box(panel, Vector3(-17.35, 63.0, SOLID_Z), Vector3(17.35, 68.4, PANEL_Z), ["-z", "-x", "+x"])
	face(cavity, -41.4, 41.4, 48.6, 63.0, SOLID_Z + 0.1)
	# The thin blade in the lower lip, its face leaning back.
	quad([GLOSS, Color8(38, 38, 40)], Vector3(-17.35, 45.3, PANEL_Z + 0.9), Vector3(17.35, 45.3, PANEL_Z + 0.9),
		Vector3(17.35, 49.3, PANEL_Z), Vector3(-17.35, 49.3, PANEL_Z), Vector3(0.0, 0.2, 1.0).normalized())
	face(cavity, -17.35, 17.35, 44.6, 45.3, PANEL_Z + 0.05)
	face(cavity, 22.9, 42.0, 35.7, 43.5, PANEL_Z + 0.05)
	face(cavity, -40.0, -33.0, 36.4, 40.4, PANEL_Z + 0.05)
	face([UnitBody.lamp(Color8(46, 92, 82)), Color.WHITE], -8.1, -2.5, 10.2, 13.1, BASE_FRONT + 0.06)


## The switch's opening, the header in its window, the relief in its notch.
func _back(cavity: Array) -> void:
	var black := [SOLID, BLACK]
	face(cavity, -24.0, -9.0, 33.4, 40.8, -LID_Z - 0.05, Vector3.FORWARD)
	face(cavity, HEADER.x - 26.0, HEADER.x + 26.0, 11.4, 22.2, BASE_BACK - 0.05, Vector3.FORWARD)
	face(black, HEADER.x - 25.0, HEADER.x + 25.0, 12.1, 21.5, BASE_BACK - 0.1, Vector3.FORWARD)
	face(cavity, HEADER.x - 24.15, HEADER.x + 24.15, 13.3, 20.3, BASE_BACK - 0.15, Vector3.FORWARD)
	face(cavity, HEADER.x - 2.2, HEADER.x + 2.2, 20.3, 21.5, BASE_BACK - 0.15, Vector3.FORWARD)
	for i in 17:
		var x := HEADER.x + (float(i) - 8.0) * 2.54
		for y: float in [HEADER.y - 1.27, HEADER.y + 1.27]:
			face([METAL, Color8(158, 159, 160)], x - 0.32, x + 0.32, y - 0.32, y + 0.32, BASE_BACK - 0.2, Vector3.FORWARD)
	face(cavity, CORD.x - 6.2, CORD.x + 6.2, 24.0, SEAM, BASE_BACK - 0.05, Vector3.FORWARD)
	face(cavity, CORD.x - 6.2, CORD.x + 6.2, SEAM, 36.0, -LID_Z - 0.05, Vector3.FORWARD)
	tube(black, Vector3(CORD.x, CORD.y, BASE_BACK), Vector3.FORWARD, 3.0, absf(CORD.z - BASE_BACK) - 0.5, 12)
	var z := BASE_BACK
	for l: float in [20.0, 5.2, 5.2, 11.5]:
		tube(black, Vector3(CORD.x, CORD.y, z), Vector3.FORWARD, 4.2, l, 14)
		z -= l + 1.9


## The badge's plate and its word, in the game's own type squeezed to the real one's 28.8 x 8.1.
func _badge() -> void:
	box([SOLID, CASE], Vector3(-47.0, 9.5, BASE_FRONT - 0.2), Vector3(-14.9, 21.0, BASE_FRONT + 0.35), ["-z"])
	node("Badge", "", Vector3.ZERO, Quaternion.IDENTITY, true)
	var word := TextMesh.new()
	word.text = "AMSTRAD"
	word.font_size = 32
	word.pixel_size = 0.0005
	word.depth = 0.0001
	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color8(224, 224, 222)
	word.material = ink
	var b := word.get_aabb()
	var fit := Vector3(28.8 * MM / maxf(b.size.x, 1e-4), 8.1 * MM / maxf(b.size.y, 1e-4), 1.0)
	var at := Vector3(-31.1, 15.2, BASE_FRONT + 0.4)
	var mid := b.get_center() * fit
	_nodes.append(["BadgeWord", "", Transform3D(Basis.from_scale(fit), at * MM - Vector3(mid.x, mid.y, 0.0)), word, at])
