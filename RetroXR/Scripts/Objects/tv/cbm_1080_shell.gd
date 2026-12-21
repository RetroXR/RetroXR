## Cbm1080Shell -- the Commodore Amiga 1080, the Amiga 1000's 13-inch monitor
## (RetroXR-models commodore/c128/monitor-1902, model `a1080`: the 1902's cabinet with the
## Amiga's AMIGA plate, a C14 inlet and an analog RGB INPUT). 360 x 327.5 x 376 mm.
## Power: a C13 kettle lead into its C14 (RetroTV.is_monitor), as the Plain Monitor's.
##
## Inputs: COMPOSITE on the rear VIDEO and AUDIO phonos (one AUDIO jack: the group's R is
## tucked away); LUMA/CHROMA on the same VIDEO phono (its LUMA at SEP.), CHROMA and the same
## AUDIO (2026-12-16: the 1080A service manual, PN 314041-02, "Video Mode Switch
## (Comp./Sep./RGB)", "Audio/Video/Chroma IN"; the 1902 user's guide, same cabinet and
## jacks, yellow into VIDEO, red into CHROMA, "Set the VIDEO MODE SWITCH to SEP (for
## separated luma and chroma)"), which the C64 / C128 Monitor Cable reaches; and RGB INPUT,
## a male DE-9 (TvInputKinds "rgb_de9"), which the Amiga 1080 cable from the computer's RGB
## port reaches. One AUDIO phono in every mode. Mono: one speaker, on the left.
##
## Controls (CommodoreMonitorShell): POWER and its lamp; the control door along the
## front's foot, and behind it the seven thumbwheels (VOLUME the set's volume, BRIGHT its
## brightness, the rest turn only) and VIDEO MODE: COMP. shows COMPOSITE, SEP. LUMA/CHROMA,
## RGB the RGB INPUT, and it follows the set's source. RGB MODE on the back (POS., NEG.,
## ANALOG) moves and routes nothing.
##
## Every number is the item's README / the a1080 GLB's empties (mm, its frame). The
## stand-in's thumbwheels, door, lamp and plate sizes are ESTIMATES drawn round them.
class_name Cbm1080Shell
extends CommodoreMonitorShell

const CABINET := Color8(200, 186, 164)
const BEZEL := Color8(142, 143, 145)
const PANEL_BLACK := Color8(22, 22, 22)
const WHEEL := Color8(58, 56, 52)
const NICKEL := Color8(186, 186, 182)
const LAMP := Color8(78, 40, 36)
const PLATE_WHITE := Color8(236, 236, 232)

const TUBE_CENTER := Vector3(3.5, 178.5, 158.0)
const GLASS := Vector2(271.0, 204.0)
const WHEELS := ["KnobHPositionPivot", "KnobVHoldPivot", "KnobColorPivot", "KnobTintPivot",
	"KnobBrightPivot", "KnobContrastPivot", "KnobVolumePivot"]
const WHEEL_X := [-100.5, -80.5, -60.5, -40.5, -20.5, -0.5, 19.5]
const WHEEL_AT := Vector2(9.8, 175.2)
const DOOR_AT := Vector3(-39.75, 1.6, 183.27)
const POWER_AT := Vector3(144.25, 15.0, 187.7)
const VIDEO_MODE_AT := Vector3(41.0, 8.5, 181.7)
const RGB_MODE_AT := Vector3(41.45, 25.5, -106.5)
const ANCHORS := {"ACAnchor": Vector3(98.6, 44.3, -104.0), "AudioAnchor": Vector3(64.5, 51.4, -108.6),
	"VideoAnchor": Vector3(64.5, 36.9, -108.6), "ChromaAnchor": Vector3(64.5, 22.4, -108.6),
	"RGBIAnchor": Vector3(-0.3, 23.5, -109.4), "PhonesAnchor": Vector3(-180.0, 9.0, 170.0)}
## The back's jack plate (its face) and the front well's floor of the stand-in.
const BACK_Z := -104.0
const FRONT_Z := 188.0
## VIDEO MODE slides 4.5 mm along +X from COMP. to SEP., 9 to RGB; RGB MODE 4.25 along -X
## from POS. to NEG., 8.5 to ANALOG.
const VIDEO_MODE_THROW := 0.009
const RGB_MODE_THROW := 0.0085
## The LUMA/CHROMA input's jacks that are Composite's: VIDEO is LUMA at SEP., the one AUDIO
## serves both (its R tucked away in either).
const SHARED_JACKS := {"LumaIn": "CompositePort", "AudioLInY": "AudioLIn", "AudioRInY": "AudioRIn"}


func _monitor_name() -> String:
	return "Amiga 1080"


func _height_mm() -> float:
	return 327.5


func _tube_center_mm() -> Vector3:
	return TUBE_CENTER


func _tube_scale() -> Vector3:
	return Vector3(0.774, 0.816, 1.78)


func _pivots() -> Array:
	return ["ControlDoorPivot", "VideoModePivot", "RGBModePivot"] + WHEELS


func _markers() -> Dictionary:
	return {
		"AmbilightSeat": Transform3D(Basis(Vector3.UP, PI), TUBE_CENTER + Vector3(0, 0, 30)),
		# One speaker, on the left: both seats on it (RetroTVShell: both or neither).
		"SpeakerLSeat": Transform3D(Basis(), Vector3(-175.0, 103.75, 60.0)),
		"SpeakerRSeat": Transform3D(Basis(), Vector3(-175.0, 103.75, 60.0)),
		# PHONES on the left side, a plug in along +X: the seat's +Z out (-X), 2 mm proud.
		"PhonesSeat": Transform3D(Basis(Vector3.UP, -PI * 0.5), ANCHORS["PhonesAnchor"] + Vector3(-2, 0, 0)),
		# The C14 inlet (RetroTV.is_monitor: a C13 kettle lead goes in, as on a 1902), its
		# socket looking straight back.
		"PowerCordExit": Transform3D(Basis(), ANCHORS["ACAnchor"]),
	}


## The lower band to 26.5 up stops short of the front well (168) and of the jack plate
## (100 behind the middle); the cabinet above it is the full depth to the neck box.
func _boxes_mm() -> Array:
	return [
		[Vector3(-180, 0, -100), Vector3(180, 26.5, 168)],
		[Vector3(-180, 26.5, -100), Vector3(180, 65, 188)],
		[Vector3(-180, 65, -130), Vector3(180, 327.5, 188)],
		[Vector3(-80, 65, -188), Vector3(80, 300, -130)],
	]


func _behind_door() -> Array:
	return ["VideoMode"]


## A C13 kettle lead goes into its C14 (RetroTVShell.takes_kettle_lead).
func takes_kettle_lead() -> bool:
	return true


## The TV menu's Cabinet Controls (CabinetControlRows): the slides' printed positions.
func cabinet_control_labels() -> Dictionary:
	return {
		"VideoModeControl": {"label": "Video Mode", "positions": ["COMP.", "SEP.", "RGB"]},
		"RGBModeControl": {"label": "RGB Mode", "positions": ["POS.", "NEG.", "ANALOG"]},
	}


func _input_slide() -> String:
	return "VideoMode"


## COMP. (0): COMPOSITE; SEP. (0.5): LUMA/CHROMA; RGB (1): the RGB INPUT.
func _source_for_slide(value: float) -> int:
	if value > 0.75:
		return RetroTV.Source.RGB_DE9
	return RetroTV.Source.LUMA_CHROMA if value > 0.25 else RetroTV.Source.COMPOSITE_1


func _slide_for_source(source: int) -> float:
	match source:
		RetroTV.Source.RGB_DE9:
			return 1.0
		RetroTV.Source.LUMA_CHROMA:
			return 0.5
		RetroTV.Source.COMPOSITE_1:
			return 0.0
	return -1.0


## An Amiga's monitor: on RGB as it comes.
func default_source() -> int:
	return RetroTV.Source.RGB_DE9


## COMPOSITE on VIDEO and AUDIO (the group's R tucked away), the same jacks with CHROMA
## as LUMA/CHROMA (VIDEO MODE says which they are: `shares`), and the DE-9 RGB INPUT.
func input_layout() -> Array:
	var poses := [_port_pose("VideoAnchor", PHONO_PROUD), _port_pose("AudioAnchor", PHONO_PROUD)]
	poses.append(_tucked(poses[0]))
	return [{"kind": "composite", "at": poses[0], "poses": poses, "osd": "COMPOSITE"},
		{"kind": "luma_chroma", "at": poses[0], "shares": SHARED_JACKS,
			"poses": [poses[0], _port_pose("ChromaAnchor", PHONO_PROUD), poses[1], poses[2]]},
		{"kind": "rgb_de9", "at": _port_pose("RGBIAnchor", 0.0)}]


func _tucked_jacks() -> Array:
	return ["AudioRIn"]


func _build_controls() -> void:
	for i in WHEELS.size():
		var pivot := get_node_or_null(str(WHEELS[i])) as Node3D
		if pivot == null:
			continue
		var wheel_name := str(WHEELS[i]).trim_suffix("Pivot")
		var wheel := pivot.get_node_or_null(wheel_name) as MeshInstance3D
		# VRKnob turns its target about the target's Z; a thumbwheel turns about the
		# cabinet's Y, so it hangs from a turner laid over (its Z up).
		var turner := Node3D.new()
		turner.name = wheel_name + "Turner"
		pivot.add_child(turner)
		turner.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
		var radius := 0.006
		if wheel != null:
			wheel.reparent(turner, true)
			var drawn := wheel.transform * wheel.get_aabb()
			radius = maxf(drawn.size.x, drawn.size.y) * 0.5
		_knob(str(WHEELS[i]), turner, true, pivot.position + Vector3(0, 0, radius))
	_wire_knobs("KnobVolume", "KnobBright")
	_slider("VideoModePivot", Vector3.RIGHT, VIDEO_MODE_THROW, 3)
	_slider("RGBModePivot", Vector3.LEFT, RGB_MODE_THROW, 3)


# ── the stand-in ─────────────────────────────────────────────────────────────

func _build_stand_in(root: Node3D) -> void:
	var cabinet := mat(CABINET, 0.55)
	var bezel := mat(BEZEL, 0.55)
	var black := mat(PANEL_BLACK, 0.5)
	var metal := mat(NICKEL, 0.3, 0.85)
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	# The case: the lower band and the cabinet back to the jack plate, the upper cabinet
	# back to the neck, the neck box.
	box(body, "Band", Vector3(-180, 0, BACK_Z), Vector3(180, 26.5, 168), cabinet)
	box(body, "Lower", Vector3(-180, 26.5, BACK_Z), Vector3(180, 65, 170), cabinet)
	# The upper cabinet stops behind the glass (the stock tube's glass bulges 16 mm out of
	# its seat), and a collar closes it round the glass up to the bezel.
	box(body, "Upper", Vector3(-180, 65, -130), Vector3(180, 327.5, 150), cabinet)
	box(body, "Neck", Vector3(-80, 65, -188.8), Vector3(80, 300, -130), cabinet)
	# The front well's cheeks and the block under POWER, round the door.
	box(body, "WellLeft", Vector3(-180, 0, 168), Vector3(-123, 26.5, FRONT_Z), cabinet)
	box(body, "WellRight", Vector3(158, 0, 168), Vector3(180, 26.5, FRONT_Z), cabinet)
	box(body, "WellMiddle", Vector3(43, 0, 168), Vector3(158, 26.5, 180), cabinet)
	box(body, "WellBack", Vector3(-123, 0, 168), Vector3(43, 26.5, 172), black)
	# The bezel round the glass, and the tube's walls back to the glass.
	var hole_lo := Vector2(TUBE_CENTER.x - GLASS.x * 0.5, TUBE_CENTER.y - GLASS.y * 0.5)
	var hole_hi := Vector2(TUBE_CENTER.x + GLASS.x * 0.5, TUBE_CENTER.y + GLASS.y * 0.5)
	box(body, "BezelBottom", Vector3(-180, 26.5, 170), Vector3(180, hole_lo.y, FRONT_Z), bezel)
	box(body, "BezelTop", Vector3(-180, hole_hi.y, 170), Vector3(180, 327.5, FRONT_Z), bezel)
	box(body, "BezelLeft", Vector3(-180, hole_lo.y, 170), Vector3(hole_lo.x, hole_hi.y, FRONT_Z), bezel)
	box(body, "BezelRight", Vector3(hole_hi.x, hole_lo.y, 170), Vector3(180, hole_hi.y, FRONT_Z), bezel)
	box(body, "CollarBottom", Vector3(-180, 65, 150), Vector3(180, hole_lo.y, 170), cabinet)
	box(body, "CollarTop", Vector3(-180, hole_hi.y, 150), Vector3(180, 327.5, 170), cabinet)
	box(body, "CollarLeft", Vector3(-180, hole_lo.y, 150), Vector3(hole_lo.x, hole_hi.y, 170), cabinet)
	box(body, "CollarRight", Vector3(hole_hi.x, hole_lo.y, 150), Vector3(180, hole_hi.y, 170), cabinet)
	var wall := mat(BEZEL.darkened(0.35), 0.7)
	box(body, "WallTop", Vector3(hole_lo.x, hole_hi.y - 3, 150), Vector3(hole_hi.x, hole_hi.y, FRONT_Z - 1), wall)
	box(body, "WallBottom", Vector3(hole_lo.x, hole_lo.y, 150), Vector3(hole_hi.x, hole_lo.y + 3, FRONT_Z - 1), wall)
	box(body, "WallLeft", Vector3(hole_lo.x, hole_lo.y, 150), Vector3(hole_lo.x + 3, hole_hi.y, FRONT_Z - 1), wall)
	box(body, "WallRight", Vector3(hole_hi.x - 3, hole_lo.y, 150), Vector3(hole_hi.x, hole_hi.y, FRONT_Z - 1), wall)
	# The AMIGA plate on the bezel's top left (ESTIMATED place and size).
	box(body, "AmigaPlate", Vector3(-160, 300, FRONT_Z), Vector3(-100, 314, FRONT_Z + 0.8), mat(PLATE_WHITE, 0.4))
	# The back: the black jack plate, the male DE-9, the C14. VIDEO, AUDIO and CHROMA are
	# the set's own jacks.
	box(body, "JackPlate", Vector3(-25, 6, BACK_Z - 0.8), Vector3(80, 60, BACK_Z), black)
	dsub_male(body, "RgbInput", ANCHORS["RGBIAnchor"], 16.9, 30.8, BACK_Z - 0.8, metal, black)
	for anchor_name: String in ANCHORS:
		empty(root, anchor_name, ANCHORS[anchor_name])
	# The moving parts, each on its pivot.
	var door := empty(root, "ControlDoorPivot", DOOR_AT)
	box(door, "ControlDoor", Vector3(-82, 0, -3), Vector3(82, 24.5, 0), cabinet)
	var power := empty(root, "PowerButtonPivot", POWER_AT)
	box(power, "PowerButton", Vector3(-9, -6, -6), Vector3(9, 6, 0), cabinet)
	box(root, "PowerLamp", Vector3(122, 13, 185.5), Vector3(127, 17, 186.5), mat(LAMP, 0.2))
	var wheel_mat := mat(WHEEL, 0.6)
	for i in WHEELS.size():
		var pivot := empty(root, str(WHEELS[i]), Vector3(WHEEL_X[i], WHEEL_AT.x, WHEEL_AT.y))
		cylinder(pivot, str(WHEELS[i]).trim_suffix("Pivot"), Vector3.ZERO, 8.0, 5.0, Vector3.UP, wheel_mat, 16)
	var video := empty(root, "VideoModePivot", VIDEO_MODE_AT)
	box(video, "VideoMode", Vector3(-1.5, -2.5, -3), Vector3(1.5, 2.5, 0), black)
	var rgb := empty(root, "RGBModePivot", RGB_MODE_AT)
	box(rgb, "RGBMode", Vector3(-1.5, -2.5, 0), Vector3(1.5, 2.5, 2.5), black)
