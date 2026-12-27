## FmTownsMonitorShell -- Fujitsu's gray 14-inch Trinitron for the FM TOWNS (RetroXR-models
## fujitsu/fmtowns/monitor): 345 x 330 x 434 mm on its foot.
##
## CommodoreMonitorShell's arrangement (the stand-in built here, or a mod's model on `model_levels`),
## with what this one does otherwise:
##   the input     one, the picture plug of the computer's lead (TvInputKinds "fmtowns_rgb"). On the real
##                 one the lead is fixed and comes out of the back: the socket is where it comes out;
##   the controls  POWER, in the front's lower right, and its lamp. Its knobs are drawn only on the
##                 model: what each does is not known, so brightness is the menu's;
##   the foot      drawn, and does not turn.
##
## It has no loudspeaker.
class_name FmTownsMonitorShell
extends CommodoreMonitorShell

const CASE := Color8(102, 103, 112)
const TUBE_BLACK := Color8(30, 32, 34)
const DARK := Color8(24, 24, 26)
const LAMP_GREEN := Color(0.25, 1.0, 0.3)
## Where the picture lead and the mains cord come out of the back (GLB frame, mm).
const VIDEO_AT := Vector3(-48.0, 110.0, -220.5)
const MAINS_AT := Vector3(48.0, 110.0, -220.5)
## The picture socket's mouth stands this far out of the back (mm); a plug's origin stops there.
const DSUB_PROUD := 3.8
const TUBE_CENTER := Vector3(0.0, 198.8, 160.0)
const POWER_AT := Vector3(138.7, 56.4, 205.1)
const LAMP_AT := Vector3(128.6, 64.6, 201.1)
## The front bows this far toward the viewer over its half width.
const BOW := 20.2
const FACE := 212.5
const HALF := 168.5


func _ready() -> void:
	super._ready()
	_lit_lamp.albedo_color = Color(0.3, 0.9, 0.3)
	_lit_lamp.emission = LAMP_GREEN


func _monitor_name() -> String:
	return "FM TOWNS monitor"


func _height_mm() -> float:
	return 330.0


## The detailed model's own glass is the picture, about its ScreenSeat; the stand-in's is the stock tube.
func _tube_center_mm() -> Vector3:
	return TUBE_CENTER if _stand_in else Vector3(0.0, 198.8, 186.654)


func _tube_scale() -> Vector3:
	return Vector3(0.745, 0.80, 1.0)


func _power_travel() -> float:
	return 0.0025


func _pivots() -> Array:
	return ["PowerButtonPivot"]


func _markers() -> Dictionary:
	var middle := Transform3D(Basis(), Vector3(0.0, 198.8, 0.0))
	return {
		"AmbilightSeat": Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 198.8, 190.0)),
		"SpeakerLSeat": middle,
		"SpeakerRSeat": middle,
		"PowerCordExit": Transform3D(Basis(), MAINS_AT),
	}


## Clear of POWER, of the socket and of the picture.
func _boxes_mm() -> Array:
	return [
		[Vector3(-172.0, 84.0, 60.0), Vector3(172.0, 330.0, 190.0)],
		[Vector3(-172.0, 40.0, 60.0), Vector3(118.0, 84.0, 192.0)],
		[Vector3(118.0, 40.0, 60.0), Vector3(172.0, 84.0, 186.0)],
		[Vector3(-147.0, 60.0, -90.0), Vector3(147.0, 300.0, 60.0)],
		[Vector3(-118.0, 78.0, -220.0), Vector3(118.0, 236.0, -90.0)],
		[Vector3(-120.0, 0.0, -80.0), Vector3(120.0, 40.0, 165.0)],
	]


## Its zone +Y down, the D lying flat with its wide side up.
func input_layout() -> Array:
	return [{"kind": "fmtowns_rgb", "at": _socket_pose()}]


func _socket_pose() -> Transform3D:
	var at := VIDEO_AT - Vector3(0.0, _height_mm() * 0.5, DSUB_PROUD)
	return Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.BACK, PI), at * MM)


func default_source() -> int:
	return RetroTV.Source.FMTOWNS_RGB


func _build_controls() -> void:
	_draw_picture_socket()


## The picture socket, drawn on a mod's model as well: the real monitor has a cord there.
func _draw_picture_socket() -> void:
	var drawn := MeshInstance3D.new()
	drawn.name = "MonitorSocket"
	drawn.mesh = ConnectorShapes.mesh_of(func(s: ConnectorShapes.Sink) -> Dictionary:
		ConnectorShapes.dsub_socket(s, "A", false, -DSUB_PROUD + 1.0, true)
		return {})["mesh"]
	add_child(drawn)
	drawn.transform = Transform3D(Basis(Vector3.UP, PI), _socket_pose().origin)


# ── the stand-in ─────────────────────────────────────────────────────────────

static func _face_z(x: float) -> float:
	return FACE - BOW * pow(x / HALF, 2.0)


func _build_stand_in(root: Node3D) -> void:
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	empty(root, "VideoCordExit", VIDEO_AT)
	empty(root, "CordExit", MAINS_AT)
	var gray := mat(CASE, 0.5)
	var tube := mat(TUBE_BLACK, 0.2)
	var dark := mat(DARK, 0.6)
	var flat := func(half: float, y0: float, y1: float, z: float) -> PackedVector3Array:
		return AmstradMonitorShell._loop(8, func(u: float, v: float) -> Vector3: return Vector3(u * half, lerpf(y0, y1, v), z))
	var bowed := func(half: float, y0: float, y1: float, deep: float) -> PackedVector3Array:
		return AmstradMonitorShell._loop(8, func(u: float, v: float) -> Vector3:
			var x := u * half
			return Vector3(x, lerpf(y0, y1, v), _face_z(x) - deep))
	# The case behind the seam, the front round the frame, the dark frame in to the glass.
	AmstradMonitorShell._loft(body, "Case", [flat.call(147.0, 60.0, 300.0, 60.0), flat.call(172.6, 42.0, 329.5, 120.0), flat.call(172.6, 42.0, 329.5, 178.0)], gray, true)
	AmstradMonitorShell._loft(body, "Front", [flat.call(168.5, 40.0, 330.0, 178.0), bowed.call(168.5, 40.0, 330.0, 2.0), bowed.call(166.5, 42.0, 328.0, 0.0),
		bowed.call(162.5, 95.7, 301.7, 0.0)], gray)
	AmstradMonitorShell._loft(body, "Frame", [bowed.call(162.5, 95.7, 301.7, 0.0), bowed.call(160.0, 97.0, 300.5, 4.0), bowed.call(128.1, 104.2, 293.4, 11.0),
		flat.call(128.1, 104.2, 293.4, 166.0)], tube)
	box(body, "Behind", Vector3(-130.0, 102.0, 138.0), Vector3(130.0, 296.0, 141.0), tube)
	AmstradMonitorShell._loft(body, "Tub", [flat.call(118.0, 78.0, 236.0, -90.0), flat.call(147.0, 60.0, 300.0, 40.0), flat.call(147.0, 60.0, 300.0, 62.0)], gray, true)
	AmstradMonitorShell._loft(body, "RearBox", [flat.call(116.0, 80.0, 234.0, -221.5), flat.call(118.0, 78.0, 236.0, -218.0), flat.call(118.0, 78.0, 236.0, -88.0)], gray, true)
	for i in 16:
		var x := -90.0 + 12.0 * float(i)
		box(body, "Vent", Vector3(x - 1.5, 235.5, -205.0), Vector3(x + 1.5, 236.3, -110.0), dark)
	box(empty(root, "PowerButtonPivot", POWER_AT), "PowerButton", Vector3(-6.0, -6.0, -8.0), Vector3(6.0, 6.0, 0.0), dark)
	box(empty(root, "PowerLampPivot", LAMP_AT), "PowerLamp", Vector3(-2.2, -1.1, -3.0), Vector3(2.2, 1.1, 0.4), mat(Color8(40, 62, 42), 0.3))
	var stand := Node3D.new()
	stand.name = "Stand"
	empty(root, "StandPivot", Vector3(0.0, 0.0, 42.3)).add_child(stand)
	cylinder(stand, "Neck", Vector3(0.0, 28.0, 0.0), 70.0, 28.0, Vector3.UP, gray, 32)
	AmstradMonitorShell._loft(stand, "Foot", [flat.call(116.0, 1.0, 13.0, -122.0), flat.call(120.0, 0.0, 15.0, -118.0), flat.call(120.0, 0.0, 15.0, 118.0), flat.call(116.0, 1.0, 13.0, 122.0)], gray, true, true)
	print("[TV] FM TOWNS monitor: the stand-in built")
