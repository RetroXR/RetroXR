## Cbm1084sShell -- the Commodore 1084S-P, the Amiga 500's 14-inch stereo monitor
## (RetroXR-models commodore/amiga/monitor-1084s, U.S., Philips chassis). 350 x 306 x
## 387 mm, the front leaning back 3 degrees.
##
## Inputs on the back: COMPOSITE on CVBS and AUDIO L / R; LUMA/CHROMA on the same CVBS
## phono (its LUMA at LCA) with CHROMA beside it and the same AUDIO L / R (2026-12-16: the
## 1084 user's guide, "NTSC LCA Switch for separate Luma-Chroma Audio (LCA) 8 pin DIN cable
## or for composite video", and the CVBS jack "NTSC (Composite video Signal) or Luminance
## (Luma-Chroma Audio) Input"), which the C64 / C128 Monitor Cable reaches; LIN. RGB, a
## 6-pin DIN with its key down (TvInputKinds "rgb_din6"), which CABLE 1084 (6 TO 23) from
## the Amiga's RGB port reaches; and SCART (an RGB SCART lead's picture and sound). TTL RGB
## (8-pin DIN) is drawn only: no machine here sends digital RGB. Stereo: a speaker each
## side, a 3.5 mm PHONES jack in the left grille (the set's own headphone jack).
##
## Controls (CommodoreMonitorShell): POWER with its red lamp; the fold-down door under the
## screen, and behind it the six knobs (VOLUME the set's volume, BRIGHTNESS its brightness,
## HUE, CONTRAST, COLOR and SHARPNESS turn only) and the CVBS / RGB slide: CVBS shows the
## phonos, as COMPOSITE or LUMA/CHROMA by the rear CVBS / LCA slide, and RGB the LIN. RGB
## DIN, or the SCART when only it has a lead in it. Both slides follow the set's source.
## The mains cord is the set's own.
##
## Every place is the item's README / GLB empties (mm, its frame). The stand-in's knob,
## door, lamp and speaker places are ESTIMATES drawn round them.
class_name Cbm1084sShell
extends CommodoreMonitorShell

const CABINET := Color8(204, 197, 180)
const BEZEL := Color8(128, 129, 126)
const BLACK := Color8(20, 20, 20)
const NICKEL := Color8(186, 186, 182)
const DIN_SHELL := Color8(180, 180, 176)
const LAMP := Color8(78, 40, 36)

const TUBE_CENTER := Vector3(0.0, 165.0, 158.949)
const GLASS := Vector2(272.0, 204.0)
const KNOBS := ["KnobHuePivot", "KnobBrightnessPivot", "KnobContrastPivot", "KnobColorPivot",
	"KnobSharpnessPivot", "KnobVolumePivot"]
const KNOB_X := [-44.4, -17.0, 10.2, 36.2, 62.7, 87.5]
const KNOB_AT := Vector2(23.5, 179.5)
const DOOR_AT := Vector3(29.8, 24.734, 211.785)
const POWER_AT := Vector3(129.7, 24.75, 194.3)
const SIGNAL_AT := Vector3(99.4, 23.6, 182.5)
const LCA_AT := Vector3(99.5, 29.95, -163.5)
const VCR_AT := Vector3(-51.3, 27.8, -162.7)
const ANCHORS := {"AnalogRGBAnchor": Vector3(31.5, 31.8, -161.3), "TtlRGBAnchor": Vector3(50.5, 31.8, -161.3),
	"ScartAnchor": Vector3(-10.3, 30.8, -162.5), "CvbsAnchor": Vector3(88.5, 31.8, -165.0),
	"ChromaAnchor": Vector3(84.0, 44.3, -165.0), "AudioLAnchor": Vector3(72.5, 31.8, -165.0),
	"AudioRAnchor": Vector3(68.5, 44.3, -165.0), "PhonesAnchor": Vector3(-164.0, 97.62, -113.5),
	"CordExit": Vector3(78.0, 5.4894, -153.606)}
const HALF_W := 175.0
const HEIGHT := 306.0
const FRONT_Z := 193.5
const BACK_Z := -160.0
## The well behind the door, round the knobs: its sides, its floor and its top.
const WELL := [-58.2, 117.8, 10.0, 40.0]
## The door: shut over the well, the hinge 18.3 in front of the band; it opens -60 degrees.
const DOOR_OPEN_DEG := -60.0
## CVBS / RGB slides 4 mm down to RGB, CVBS / LCA on the back the same.
const SLIDE_THROW := 0.004
## How far the leaned front (frame, bezel, the tube's walls) stands back of the tube's middle
## along its own lean, so its foot is 3 mm behind the band, as on the model.
const FACE_SETBACK := 9.3
## The LUMA/CHROMA input's jacks that are Composite's: CVBS is LUMA at LCA, and the sound
## is AUDIO L / R in either.
const SHARED_JACKS := {"LumaIn": "CompositePort", "AudioLInY": "AudioLIn", "AudioRInY": "AudioRIn"}


func _monitor_name() -> String:
	return "Commodore 1084S"


func _height_mm() -> float:
	return HEIGHT


func _tube_center_mm() -> Vector3:
	return TUBE_CENTER


func _tube_lean_deg() -> float:
	return 3.0


func _tube_scale() -> Vector3:
	return Vector3(0.783, 0.808, 1.79)


func _power_travel() -> float:
	return 0.0025


func _door_open_deg() -> float:
	return DOOR_OPEN_DEG


func _door_reach_deg() -> float:
	return 40.0


func _pivots() -> Array:
	return ["ControlDoorPivot", "SignalSwitchPivot", "LcaSwitchPivot"] + KNOBS


func _markers() -> Dictionary:
	var lean := Basis(Vector3.RIGHT, -deg_to_rad(3.0))
	return {
		"AmbilightSeat": Transform3D(Basis(Vector3.UP, PI), TUBE_CENTER + lean * Vector3(0, 0, 30)),
		# A speaker each side, toward the back where the grilles are (ESTIMATED).
		"SpeakerLSeat": Transform3D(Basis(), Vector3(-HALF_W, 150.0, -40.0)),
		"SpeakerRSeat": Transform3D(Basis(), Vector3(HALF_W, 150.0, -40.0)),
		# PHONES in the left grille, a plug in along +X: the seat's +Z out (-X), 2 mm proud.
		"PhonesSeat": Transform3D(Basis(Vector3.UP, -PI * 0.5), ANCHORS["PhonesAnchor"] + Vector3(-2, 0, 0)),
		# The mains cord out of its strain relief under the back, on along -Z and 35 down.
		"PowerCordExit": Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(35.0)), ANCHORS["CordExit"]),
	}


## Clear of the well behind the door (the knobs at 179.5), of POWER (its face 194.3) and
## of the jacks (161 to 165 behind the middle).
func _boxes_mm() -> Array:
	return [
		[Vector3(-HALF_W, 0, -150), Vector3(HALF_W, WELL[2], FRONT_Z)],
		[Vector3(-HALF_W, WELL[2], -150), Vector3(HALF_W, WELL[3] + 5, 178)],
		[Vector3(-HALF_W, WELL[2], 178), Vector3(WELL[0], WELL[3] + 5, FRONT_Z)],
		[Vector3(WELL[1], WELL[2], 178), Vector3(HALF_W, WELL[3] + 5, 188)],
		[Vector3(-HALF_W, WELL[3] + 5, -150), Vector3(HALF_W, HEIGHT, FRONT_Z)],
		[Vector3(-100, WELL[3] + 5, -193.5), Vector3(100, 290, -150)],
	]


func _behind_door() -> Array:
	return ["SignalSwitch"]


## The TV menu's Cabinet Controls (CabinetControlRows): the slides' printed positions.
func cabinet_control_labels() -> Dictionary:
	return {
		"SignalSwitchControl": {"label": "CVBS / RGB", "positions": ["CVBS", "RGB"]},
		"LcaSwitchControl": {"label": "CVBS / LCA (rear)", "positions": ["CVBS", "LCA"]},
	}


func _input_slide() -> String:
	return "SignalSwitch"


## CVBS: Composite 1, or LUMA/CHROMA with the rear slide at LCA. RGB: the LIN. RGB DIN,
## or the SCART when only it holds a lead.
func _source_for_slide(value: float) -> int:
	if value < 0.5:
		return RetroTV.Source.LUMA_CHROMA if _rear_at_lca() else RetroTV.Source.COMPOSITE_1
	var din := _tv.get_node_or_null("RgbDinIn") as XRToolsSnapZone
	var scart := _tv.get_node_or_null("ScartIn") as XRToolsSnapZone
	if scart != null and is_instance_valid(scart.picked_up_object) \
			and (din == null or not is_instance_valid(din.picked_up_object)):
		return RetroTV.Source.SCART
	return RetroTV.Source.RGB_DIN


func _slide_for_source(source: int) -> float:
	match source:
		RetroTV.Source.COMPOSITE_1, RetroTV.Source.LUMA_CHROMA:
			return 0.0
		RetroTV.Source.RGB_DIN, RetroTV.Source.SCART:
			return 1.0
	return -1.0


## An Amiga's monitor: on LIN. RGB as it comes.
func default_source() -> int:
	return RetroTV.Source.RGB_DIN


## The rear slide's position: LCA (down) makes CVBS the luma jack beside CHROMA.
func _rear_at_lca() -> bool:
	var rear := sliders.get("LcaSwitch") as VRSlider
	return rear != null and rear.value > 0.5


## CVBS / LCA follows the set: LUMA/CHROMA puts it at LCA, Composite at CVBS; any other
## input leaves it where it is.
func _follow_source(source: int) -> void:
	var rear := sliders.get("LcaSwitch") as VRSlider
	if rear == null:
		return
	var want := 1.0 if source == RetroTV.Source.LUMA_CHROMA \
		else 0.0 if source == RetroTV.Source.COMPOSITE_1 else -1.0
	if want >= 0.0 and not is_equal_approx(rear.value, want):
		rear.set_value_no_signal(want)


## CVBS / LCA moved: with the front at CVBS the set shows what the jacks now are; at RGB
## nothing shows from them until the front comes back.
func _on_rear_slide(value: float) -> void:
	var front := sliders.get(_input_slide()) as VRSlider
	print("[TV] %s: CVBS / LCA at %s%s" % [_monitor_name(), "LCA" if value > 0.5 else "CVBS",
		"" if front == null or front.value < 0.5 else " (the front is at RGB: shown when it comes back to CVBS)"])
	if front != null and front.value < 0.5:
		_on_input_slide(front.value)


## Composite on CVBS, AUDIO L and AUDIO R, and the same jacks with CHROMA as LUMA/CHROMA
## (the rear CVBS / LCA slide says which they are); LIN. RGB; SCART. One CVBS phono: at
## LCA it is LUMA (`shares`), so a lead in it stays in it and is filed on whichever input
## the slides pick.
func input_layout() -> Array:
	var poses := [_port_pose("CvbsAnchor", PHONO_PROUD), _port_pose("AudioLAnchor", PHONO_PROUD),
		_port_pose("AudioRAnchor", PHONO_PROUD)]
	return [{"kind": "composite", "at": poses[0], "poses": poses, "osd": "COMPOSITE"},
		{"kind": "luma_chroma", "at": poses[0], "shares": SHARED_JACKS,
			"poses": [poses[0], _port_pose("ChromaAnchor", PHONO_PROUD), poses[1], poses[2]]},
		{"kind": "rgb_din6", "at": _port_pose("AnalogRGBAnchor", 0.0)},
		{"kind": "scart", "at": _port_pose("ScartAnchor", 0.0)}]


func _build_controls() -> void:
	for i in KNOBS.size():
		var pivot := get_node_or_null(str(KNOBS[i])) as Node3D
		if pivot == null:
			continue
		# A knob turns about the cabinet's Z, which is its pivot's own: the pivot is the
		# target, the knob's box over its cap.
		_knob(str(KNOBS[i]), pivot, false, pivot.position + Vector3(0, 0, 0.008))
	_wire_knobs("KnobVolume", "KnobBrightness")
	_slider("SignalSwitchPivot", Vector3.DOWN, SLIDE_THROW, 2)
	var rear := _slider("LcaSwitchPivot", Vector3.DOWN, SLIDE_THROW, 2)
	if rear != null:
		rear.value_changed.connect(_on_rear_slide)
	# A model draws its own SCART socket: the set's would be a second one over it.
	var scart := _tv.get_node_or_null("ScartIn") as Node3D
	if scart != null and not is_stand_in():
		var socket := scart.get_node_or_null("ScartSocket") as Node3D
		if socket != null:
			socket.hide()


# ── the stand-in ─────────────────────────────────────────────────────────────

func _build_stand_in(root: Node3D) -> void:
	var cabinet := mat(CABINET, 0.55)
	var bezel := mat(BEZEL, 0.55)
	var black := mat(BLACK, 0.45)
	var din := mat(DIN_SHELL, 0.3, 0.85)
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	# The lower body (the jack panel its back), the cabinet above, the neck box. Both stop
	# 0.2 inside the sides, where the leaned frame overlaps them: never two coplanar faces.
	box(body, "Lower", Vector3(-HALF_W + 0.2, 0, BACK_Z), Vector3(HALF_W - 0.2, 60, 175), cabinet)
	# The upper cabinet stops behind the glass (the stock tube's glass bulges out of its
	# seat); the leaned frame closes it from there.
	box(body, "Upper", Vector3(-HALF_W + 0.2, 60, -150), Vector3(HALF_W - 0.2, HEIGHT, 140), cabinet)
	box(body, "Neck", Vector3(-100, 45, -193.5), Vector3(100, 290, -150), cabinet)
	# The front band under the screen round the well, and the well's back.
	box(body, "BandFoot", Vector3(-HALF_W, 0, 175), Vector3(HALF_W, WELL[2], FRONT_Z), cabinet)
	box(body, "BandLeft", Vector3(-HALF_W, WELL[2], 175), Vector3(WELL[0], 45, FRONT_Z), cabinet)
	box(body, "BandRight", Vector3(WELL[1], WELL[2], 175), Vector3(HALF_W, 45, FRONT_Z), cabinet)
	box(body, "BandTop", Vector3(WELL[0], WELL[3], 175), Vector3(WELL[1], 45, FRONT_Z), cabinet)
	box(body, "WellBack", Vector3(WELL[0], WELL[2], 175), Vector3(WELL[1], WELL[3], KNOB_AT.y), black)
	# The front: a beige frame, the gray bezel panel round the glass (leaning back 3), the
	# tube's walls back to the glass.
	var lean := Basis(Vector3.RIGHT, -deg_to_rad(3.0))
	var face := Node3D.new()
	face.name = "Front"
	# Set back FACE_SETBACK along its own lean: leaned about the tube's middle, the frame's
	# foot stood 6.3 in front of the band and its back 7 behind the upper cabinet's front,
	# a lip and a slit down each side. Its foot now sits 3 behind the band (the model's
	# ledge) and its back overlaps the cabinet; the glass stays inside the bezel's walls.
	face.transform = Transform3D(lean, TUBE_CENTER * MM + lean * Vector3(0, 0, -FACE_SETBACK * MM))
	body.add_child(face)
	var lo := -GLASS * 0.5
	var hi := GLASS * 0.5
	var bottom := 45.0 - TUBE_CENTER.y
	var top := HEIGHT - TUBE_CENTER.y
	var front := FRONT_Z - TUBE_CENTER.z
	var back := -18.0
	box(face, "FrameLeft", Vector3(-HALF_W, bottom, back), Vector3(-HALF_W + 12, top, front), cabinet)
	box(face, "FrameRight", Vector3(HALF_W - 12, bottom, back), Vector3(HALF_W, top, front), cabinet)
	box(face, "FrameTop", Vector3(-HALF_W + 12, top - 12, back), Vector3(HALF_W - 12, top, front), cabinet)
	box(face, "BezelBottom", Vector3(-HALF_W + 12, bottom, back), Vector3(HALF_W - 12, lo.y, front - 3), bezel)
	box(face, "BezelTop", Vector3(-HALF_W + 12, hi.y, back), Vector3(HALF_W - 12, top - 12, front - 3), bezel)
	box(face, "BezelLeft", Vector3(-HALF_W + 12, lo.y, back), Vector3(lo.x, hi.y, front - 3), bezel)
	box(face, "BezelRight", Vector3(hi.x, lo.y, back), Vector3(HALF_W - 12, hi.y, front - 3), bezel)
	var wall := mat(BEZEL.darkened(0.35), 0.7)
	box(face, "WallTop", Vector3(lo.x, hi.y - 3, back), Vector3(hi.x, hi.y, front - 4), wall)
	box(face, "WallBottom", Vector3(lo.x, lo.y, back), Vector3(hi.x, lo.y + 3, front - 4), wall)
	box(face, "WallLeft", Vector3(lo.x, lo.y, back), Vector3(lo.x + 3, hi.y, front - 4), wall)
	box(face, "WallRight", Vector3(hi.x - 3, lo.y, back), Vector3(hi.x, hi.y, front - 4), wall)
	# The badge on the frame's left foot (ESTIMATED).
	box(body, "Badge", Vector3(-150, 22, FRONT_Z), Vector3(-100, 32, FRONT_Z + 0.8), mat(BEZEL.lightened(0.3), 0.4))
	# The grilles: a dark panel on each side toward the back, 0.5 proud of the cabinet's side
	# (sunk into it, its face was the side's own plane and z-fought it).
	for side in [-1.0, 1.0]:
		var x: float = side * (HALF_W - 0.2)
		box(body, "Grille%s" % ("Left" if side < 0 else "Right"),
			Vector3(x - (0.5 if side < 0 else 0.0), 70, -140), Vector3(x + (0.5 if side > 0 else 0.0), 200, 20), black)
	# The back panel: the DINs, the SCART bezel (the set's own SCART socket stands in its
	# mouth), the CVBS / LCA tab, VCR. The four phonos are the set's own jacks.
	box(body, "JackPanel", Vector3(-80, 15, BACK_Z - 0.8), Vector3(110, 55, BACK_Z), black)
	for anchor_name: String in ["AnalogRGBAnchor", "TtlRGBAnchor"]:
		var at: Vector3 = ANCHORS[anchor_name]
		var stem := anchor_name.trim_suffix("Anchor")
		cylinder(body, stem + "Socket", Vector3(at.x, at.y, (at.z + BACK_Z) * 0.5), 7.6, absf(at.z - BACK_Z) + 0.8,
			Vector3.BACK, din)
		cylinder(body, stem + "Insert", Vector3(at.x, at.y, at.z - 0.2), 6.0, 0.6, Vector3.BACK, black)
	for anchor_name: String in ANCHORS:
		empty(root, anchor_name, ANCHORS[anchor_name])
	var vcr := empty(root, "VcrButtonPivot", VCR_AT)
	box(vcr, "VcrButton", Vector3(-4, -3, 0), Vector3(4, 3, BACK_Z - VCR_AT.z), black)
	var lca := empty(root, "LcaSwitchPivot", LCA_AT)
	box(lca, "LcaSwitch", Vector3(-1.5, -4, 0), Vector3(1.5, 0, BACK_Z - LCA_AT.z), black)
	# The moving parts on the front, each on its pivot.
	var door := empty(root, "ControlDoorPivot", DOOR_AT)
	box(door, "ControlDoor", Vector3(WELL[0] - DOOR_AT.x, WELL[2] - DOOR_AT.y - 0.5, FRONT_Z - DOOR_AT.z - 3.0),
		Vector3(WELL[1] - DOOR_AT.x, WELL[3] - DOOR_AT.y + 0.5, FRONT_Z - DOOR_AT.z), cabinet)
	var power := empty(root, "PowerButtonPivot", POWER_AT)
	box(power, "PowerButton", Vector3(-10, -7, -6), Vector3(10, 7, 0), cabinet)
	box(power, "PowerLamp", Vector3(-1.5, 3.5, 0), Vector3(1.5, 5.5, 0.6), mat(LAMP, 0.2))
	var knob_mat := mat(BLACK, 0.45)
	for i in KNOBS.size():
		var pivot := empty(root, str(KNOBS[i]), Vector3(KNOB_X[i], KNOB_AT.x, KNOB_AT.y))
		cylinder(pivot, str(KNOBS[i]).trim_suffix("Pivot"), Vector3(0, 0, 5), 5.5, 10.0, Vector3.BACK, knob_mat, 16)
	var signal_switch := empty(root, "SignalSwitchPivot", SIGNAL_AT)
	# Light grey so it reads against the black well (the model's is its own colour).
	box(signal_switch, "SignalSwitch", Vector3(-2.5, -4, -3), Vector3(2.5, 1, 1), mat(BEZEL.lightened(0.35), 0.5))
