## SatellaviewSelector — the Satellaview set's AV selector (SHVC-030): the light gray box between the Super Famicom,
## the Satellaview and the set (RetroXR-models nintendo/snes/satellaview-av-selector).
##
## ── What it has ──────────────────────────────────────────────────────────────
## On its front three phono jacks for the Super Famicom's AV (its Stereo AV Cable), on its back three more for another
## AV device (a VCR) and the BS tuner's bit stream jack, on its right side a DC IN for the set's adapter (SHVC-032,
## the Super NES's fat plug), and three leads that never come off: the gray TV cable to the set (three phono plugs), the
## gray twin lead to the Satellaview (its DC plug into the unit's DC IN, its pin plug into BS IN), and the thin black
## lead out of its back ending in a pin plug (SatellaviewPinLead; on the real set a BS tuner's, which the room lacks).
##
## ── Routing ─────────────────────────────────────────────────────────────────
## A pass-through as AvSwitch is (AvGraph "Several sockets through"): its TV cable is a plain composite lead whose far
## plugs are captive in three hidden OUT jacks at the cable's exit, and `av_through_map()` gives those to the front trio
## or the back one. It chooses by itself, as the real one does: the Super Famicom's while the box has power and a live
## machine is on its front, the AV device's otherwise (so a VCR on the back still reaches the set with the console off).
## Sources do not say when they are switched on, so the choice is looked at twice a second and everyone cabled to it is
## told when it changes.
##
## ── Power ───────────────────────────────────────────────────────────────────
## Its DC IN (PowerInput) lights the POWER lamp and is what its twin lead's DC plug passes on to the Satellaview: the
## lead's plug in the unit asks the lead (SatellaviewAvLead), the lead asks the socket its far plug is captive in, and
## that socket asks this box (`mains_live_at`), which answers with its DC IN.
##
## ── Its leads ───────────────────────────────────────────────────────────────
## Spawned with a fresh box (not with one a save restores: the save has its leads, seated in its sockets by name).
## A plug seated in one of the captive sockets is locked there, hidden and not solid, and the socket stands so that its
## cord leaves from the model's cord anchor (a boot's end, or the black lead's hole): the plug itself is buried in the
## box. The lead takes that cable's jacket colour and leaves the box as ONE cable (CompositeCable.bundle_end), splitting
## only at its far end, as the manual draws both. Binning the box bins its leads. A box saved before the black lead
## existed comes back without it.
##
## Its frame is the model's: origin on the base under the middle, +Y up, the front (the Super Famicom's jacks) +Z, the
## DC IN on the right (+X). Every socket stands where the model's empty of the same name is, so a mod's shell goes on
## untransformed. Pose only in a save.
class_name SatellaviewSelector
extends XRToolsPickable

const GROUP := "satellaview_selector"
## The box, metres (the model's 106.5 x 27 x 99.1).
const SIZE := Vector3(0.1065, 0.027, 0.0991)
const BODY_COLOR := Color(0.70, 0.70, 0.68)
const LAMP_ON := Color(1.0, 0.12, 0.08)
const LAMP_OFF := Color(0.25, 0.05, 0.04)
## How often the choice looks at its sources (s).
const POLL_S := 0.5

const RCA_PORT := preload("res://Scenes/Objects/cables/rca_port.tscn")
const DC_PORT := preload("res://Scenes/Objects/cables/barrel_dc_port.tscn")
const TV_LEAD := preload("res://Scenes/Objects/cables/composite_cable.tscn")
const SV_LEAD := preload("res://Scenes/Objects/cables/satellaview_av_lead.tscn")
const PIN_LEAD := preload("res://Scenes/Objects/cables/satellaview_pin_lead.tscn")

## The jacks' mouths and which way each faces, from the model's empties (mm). Names are saved: never renamed.
const CHANNELS := ["Video", "AudioL", "AudioR"]
const FRONT := {"FrontVideo": Vector3(-31.6, 14.3, 49.6), "FrontAudioL": Vector3(-17.1, 14.3, 49.6),
	"FrontAudioR": Vector3(-2.5, 14.3, 49.6)}
const REAR := {"RearVideo": Vector3(-2.7, 14.3, -49.6), "RearAudioL": Vector3(-17.7, 14.3, -49.6),
	"RearAudioR": Vector3(-32.0, 14.3, -49.6)}
const BITSTREAM := Vector3(15.3, 14.3, -49.6)
const DC_IN := Vector3(51.4, 14.3, 14.6)
const LAMP := Vector3(41.0, 25.6, -13.3)
## Where the leads leave, the model's empties: the TV cable's boot end out of the left side (TVCordAnchor), the twin
## lead's out of the front (SatellaviewCordAnchor), the black lead from its hole in the back (TunerCordAnchor).
const TV_CORD := Vector3(-76.3, 14.3, 1.0)
const SV_CORD := Vector3(24.7, 14.3, 72.5)
const PIN_CORD := Vector3(34.4, 14.3, -46.1)
const TV_OUT_NAMES := ["TvVideo", "TvAudioL", "TvAudioR"]
const SV_DC_NAME := "SatellaviewDc"
const SV_BS_NAME := "SatellaviewBs"
const PIN_NAME := "PinLead"
## The black lead's jacket, the model's SVAV_Lead (34, 34, 36).
const PIN_BLACK := Color(0.133, 0.133, 0.141)

## 0 the front (the Super Famicom), 1 the back (an AV device).
var selected := 1

var _inputs: Array = []                 # [[video, left, right] front, [...] rear]
var _tv_out: Array[RcaPort] = []
var _dc_in: DcPort = null
var _sv_dc: DcPort = null
var _sv_bs: DcPort = null
var _pin: DcPort = null
var _input: PowerInput = null
var _lamp: MeshInstance3D = null
var _lamp_mat: StandardMaterial3D = null
var _poll := 0.0
var _told: Array = []
static var _busy := {}


func _ready() -> void:
	super()
	add_to_group("spawned")
	add_to_group(GROUP)
	_build_box()
	for trio: Dictionary in [FRONT, REAR]:
		var ports: Array[RcaPort] = []
		var k := 0
		for port_name: String in trio:
			ports.append(_rca(port_name, trio[port_name], RcaPort.Direction.IN, k))
			k += 1
		_inputs.append(ports)
	_rca("RearBitstream", BITSTREAM, RcaPort.Direction.IN, 0)
	for k in TV_OUT_NAMES.size():
		var port := _rca(TV_OUT_NAMES[k], TV_CORD, RcaPort.Direction.OUT, k)
		port.show_jack = false
		_captive(port, TV_CORD, SatellaviewAvLead.CORD_GRAY)
		_tv_out.append(port)
	_dc_in = _dc("DCIn", DC_IN, "snes_dc_plug")
	_sv_dc = _dc(SV_DC_NAME, SV_CORD, "snes_dc_plug")
	_sv_bs = _dc(SV_BS_NAME, SV_CORD, "satellaview_bs")
	_pin = _dc(PIN_NAME, PIN_CORD, "satellaview_bs")
	var cords := [SV_CORD, SV_CORD, PIN_CORD]
	var jackets := [SatellaviewAvLead.CORD_GRAY, SatellaviewAvLead.CORD_GRAY, PIN_BLACK]
	var jacks: Array[DcPort] = [_sv_dc, _sv_bs, _pin]
	for k in jacks.size():
		_hide_drawing(jacks[k])
		_captive(jacks[k], cords[k], jackets[k])
	_input = PowerInput.on(self)
	_input.label = "AV Selector (SHVC-030) (%s)" % name
	_input.add_inlet(_dc_in)
	_input.power_changed.connect(func(_live: bool) -> void: _choose("its supply changed"))
	if not has_meta(CoverSlots.RESTORING):
		_make_leads.call_deferred()
	_choose("ready")
	print("[SatellaviewSelector] %s: ready, passing the %s" % [name, _side_words(selected)])


# ── building it ──────────────────────────────────────────────────────────────

func _build_box() -> void:
	var body := MeshInstance3D.new()
	body.name = "Box"
	var box := BoxMesh.new()
	box.size = SIZE
	var mat := StandardMaterial3D.new()
	mat.albedo_color = BODY_COLOR
	mat.roughness = 0.6
	box.material = mat
	body.mesh = box
	body.position = Vector3(0, SIZE.y * 0.5, 0)
	add_child(body)
	_lamp = MeshInstance3D.new()
	_lamp.name = "PowerLamp"
	var dome := SphereMesh.new()
	dome.radius = 0.0018
	dome.height = 0.0024
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.albedo_color = LAMP_OFF
	_lamp_mat.emission_enabled = true
	_lamp_mat.emission = LAMP_OFF
	dome.material = _lamp_mat
	_lamp.mesh = dome
	_lamp.position = Vector3(LAMP.x, SIZE.y * 1000.0, LAMP.z) * 0.001
	add_child(_lamp)


## The face a point on the box is on, outward.
static func _out_of(at: Vector3) -> Vector3:
	var p := at * 0.001
	var gaps := [p.x + SIZE.x * 0.5, SIZE.x * 0.5 - p.x, p.z + SIZE.z * 0.5, SIZE.z * 0.5 - p.z]
	var normals := [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]
	var best := 0
	for i in gaps.size():
		if float(gaps[i]) < float(gaps[best]):
			best = i
	return normals[best]


static func _facing(out: Vector3) -> Basis:
	var up := Vector3.UP if absf(out.y) < 0.9 else Vector3.BACK
	var x := up.cross(out).normalized()
	return Basis(x, out.cross(x), out)


## A phono jack at `at` (mm, its mouth): the zone 10 mm proud of the mouth, as rca_port.tscn is built.
func _rca(port_name: String, at: Vector3, direction: RcaPort.Direction, channel: int) -> RcaPort:
	var port := RCA_PORT.instantiate() as RcaPort
	port.name = port_name
	port.direction = direction
	port.channel = channel as RcaPort.Channel
	var out := _out_of(at)
	port.transform = Transform3D(_facing(out), at * 0.001 + out * 0.010)
	add_child(port)
	return port


## A DC jack at `at` (mm, its face), facing out of the box, as ExpansionPower stands one.
func _dc(port_name: String, at: Vector3, connector: String) -> DcPort:
	var jack := DC_PORT.instantiate() as DcPort
	jack.name = port_name
	jack.connector = connector
	add_child(jack)
	var out := _out_of(at)
	var inlet := jack.get_node_or_null("Inlet") as MeshInstance3D
	var depth := (inlet.transform * inlet.get_aabb()).end.z if inlet != null and inlet.mesh != null else 0.0
	jack.transform = Transform3D(_facing(out), at * 0.001 - out * depth)
	return jack


static func _hide_drawing(jack: Node) -> void:
	for drawn: String in ["Inlet", "DcMouth", "DcPin"]:
		var part := jack.get_node_or_null(drawn) as Node3D
		if part != null:
			part.visible = false


## A socket a lead's far plug is captive in: whatever it takes is locked there, not drawn and not solid, its cord
## leaves from `cord_at` (mm, the box's frame) and its lead wears `jacket`.
func _captive(port: XRToolsSnapZone, cord_at: Vector3, jacket: Color) -> void:
	port.has_picked_up.connect(func(what: Variant) -> void: _lock(what as XRToolsPickable, port, cord_at, jacket))


static func _lock(plug: XRToolsPickable, port: XRToolsSnapZone, cord_at: Vector3, jacket: Color) -> void:
	if plug == null:
		return
	plug.enabled = false
	plug.visible = false
	# Buried in the box, every plug of a cable on the one anchor: solid, it would shove the box it is inside.
	for shape: Node in plug.find_children("*", "CollisionShape3D", true, false):
		(shape as CollisionShape3D).set_deferred("disabled", true)
	var rca := plug as RcaPlug
	_fit_cord(port, rca, cord_at * 0.001)
	var lead := rca.cable as CompositeCable if rca != null and is_instance_valid(rca.cable) else null
	if lead != null:
		lead.set_wire_color(jacket)
		# One cable out of the boot, split only at the far end, as the real leads are.
		lead.bundle_end(CompositeCable.End.B if str(plug.name).begins_with("PlugB") else CompositeCable.End.A)


## Stand `port` so the plug it holds has its cord anchor on `cord_at` (m, the box's frame). A snap zone holds a plug at
## zone * grab point^-1, so the anchor in the zone's frame is the grab point's inverse applied to the plug's anchor.
## The sockets used to stand 10 mm out of the box, a plug's length short of where its cord leaves, and the cords began
## in the air beside the boots.
static func _fit_cord(port: XRToolsSnapZone, plug: RcaPlug, cord_at: Vector3) -> void:
	if port == null or plug == null:
		return
	var point := plug.get_active_grab_point()
	var held := point.transform.affine_inverse() if point != null else Transform3D.IDENTITY
	var anchor := held * plug.cable_anchor
	port.position = cord_at - port.basis * anchor
	print("[SatellaviewSelector] %s: %s's cord leaves at %s mm (its anchor %.1f mm from the socket)" % [port.name,
			plug.name, cord_at * 1000.0, anchor.length() * 1000.0])


## A fresh box's three leads, their far plugs put in its captive sockets and their own plugs laid out in front of it.
## Only for a box in the room: the spawn menu's picture of one is taken out of every group (MenuThumbBaker), and
## its leads were left in the room, falling from the menu. Made and seated in one go, so none is left half made.
func _make_leads() -> void:
	var parent := get_parent()
	if parent == null or not is_inside_tree() or is_queued_for_deletion() or not is_in_group("spawned"):
		return
	var tv := TV_LEAD.instantiate() as CompositeCable
	tv.name = "%sTvCable" % name
	var sv := SV_LEAD.instantiate() as CompositeCable
	sv.name = "%sLead" % name
	var pin := PIN_LEAD.instantiate() as CompositeCable
	pin.name = "%sPinLead" % name
	for lead: CompositeCable in [tv, sv, pin]:
		parent.add_child(lead)
		lead.global_transform = global_transform
		lead.add_to_group("spawned")
	var tv_at := global_transform * (TV_CORD * 0.001 + Vector3(-0.25, 0, 0))
	for k in TV_OUT_NAMES.size():
		var far := tv.get_node("PlugB%d" % k) as RcaPlug
		var near := tv.get_node("PlugA%d" % k) as RcaPlug
		near.global_position = tv_at + global_basis * Vector3(0, 0.01, (k - 1) * 0.012)
		_tv_out[k].pick_up_object(far)
	var sv_at := global_transform * (SV_CORD * 0.001 + Vector3(0, 0, 0.2))
	var sockets := [_sv_dc, _sv_bs]
	for k in 2:
		var far := sv.get_node("PlugB%d" % k) as RcaPlug
		var near := sv.get_node("PlugA%d" % k) as RcaPlug
		near.global_position = sv_at + global_basis * Vector3((k - 0.5) * 0.02, 0.01, 0)
		(sockets[k] as DcPort).pick_up_object(far)
	var pin_near := pin.get_node("PlugA0") as RcaPlug
	pin_near.global_position = global_transform * (PIN_CORD * 0.001 + Vector3(0, 0.01, -0.2))
	_pin.pick_up_object(pin.get_node("PlugB0") as RcaPlug)
	print("[SatellaviewSelector] %s: its TV cable, Satellaview lead and black pin lead made and fixed in" % name)


## The leads whose far plugs are captive in this box.
func leads() -> Array[CompositeCable]:
	var out: Array[CompositeCable] = []
	var captive: Array = []
	captive.append_array(_tv_out)
	captive.append_array([_sv_dc, _sv_bs, _pin])
	for port: XRToolsSnapZone in captive:
		var plug := port.picked_up_object as RcaPlug if port != null else null
		var lead := plug.cable as CompositeCable if plug != null and is_instance_valid(plug.cable) else null
		if lead != null and not out.has(lead):
			out.append(lead)
	return out


## Binned, the box takes its leads with it; other leads' plugs in its jacks are let go first (RfSwitch says why).
func drop_and_free() -> void:
	var own := leads()
	for port: Node in get_children():
		var zone := port as XRToolsSnapZone
		if zone == null or zone.picked_up_object == null:
			continue
		var plug := zone.picked_up_object as RcaPlug
		if plug != null and plug.cable is CompositeCable and own.has(plug.cable as CompositeCable):
			continue
		zone.enabled = false
		zone.drop_object()
	for lead: CompositeCable in own:
		lead.drop_and_free()
	super.drop_and_free()


# ── power ────────────────────────────────────────────────────────────────────

func power_input() -> PowerInput:
	return _input


func powered() -> bool:
	return _input == null or _input.is_live()


## The twin lead's far plug asks here (MainsPower): its DC socket has power while the DC IN does.
func mains_live_at(at: Node, seen: Dictionary) -> bool:
	if at != _sv_dc:
		return false
	var held := _dc_in.picked_up_object as Node3D if _dc_in != null else null
	return held != null and is_instance_valid(held) and MainsPower.plug_live(held, seen)


func mains_wall_plug() -> Node3D:
	var held := _dc_in.picked_up_object as Node3D if _dc_in != null else null
	return PowerInput.lead_wall_plug(held) if held != null else null


func mains_noun() -> String:
	return "AV selector"


# ── routing ──────────────────────────────────────────────────────────────────

## {TV cable's jack: the chosen input's}, video for video, left for left, right for right.
func av_through_map() -> Dictionary:
	var out := {}
	if _inputs.size() < 2 or _tv_out.size() < CHANNELS.size():
		return out
	var trio: Array = _inputs[selected]
	for k in CHANNELS.size():
		out[_tv_out[k]] = trio[k]
	return out


func on_av_topology_changed(_links: Array) -> void:
	_choose("a cord moved", true)


## The machine on input `index` (0 front, 1 back), through any chain of switches, or null.
func source_device(index: int) -> Node3D:
	if index < 0 or index >= _inputs.size():
		return null
	for port: RcaPort in _inputs[index]:
		var feed := AvGraph.feeding_at(self, port)
		if feed != null:
			var dev := AvGraph.source_of(feed).get_device()
			return null if dev == self else dev
	return null


func input_live(index: int) -> bool:
	return AvSwitch.source_live(source_device(index))


## The input it would pass now: the Super Famicom's while it has power and a live machine is there, else the back's.
func wanted() -> int:
	return 0 if powered() and input_live(0) else 1


func _process(delta: float) -> void:
	_poll += delta
	if _poll < POLL_S:
		return
	_poll = 0.0
	_choose("its sources changed")


func _choose(why: String, force_notify := false) -> void:
	_show_lamp()
	var now := wanted()
	if now == selected and not force_notify:
		return
	var was := selected
	selected = now
	if was != now:
		print("[SatellaviewSelector] %s (%s): passing the %s" % [name, why, _side_words(now)])
	_notify()


static func _side_words(index: int) -> String:
	return "Super Famicom's (front)" if index == 0 else "AV device's (back)"


func _show_lamp() -> void:
	if _lamp_mat == null:
		return
	var on := powered() and _input != null and _input.supplied()
	_lamp_mat.emission = LAMP_ON if on else LAMP_OFF
	_lamp_mat.emission_energy_multiplier = 2.0 if on else 0.2
	var shell_lamp := find_child("LampPower", true, false) as Node
	if shell_lamp != null and shell_lamp.has_method("set_lit"):
		shell_lamp.call("set_lit", on)


## Tell every device cabled to it, now and last time, to look again.
func _notify() -> void:
	if not is_inside_tree() or _busy.has(self):
		return
	_busy[self] = true
	var now: Array = []
	for link: Dictionary in AvGraph.own_links(self):
		for end: String in ["out", "in"]:
			var dev := (link[end] as RcaPort).get_device()
			if dev != null and dev != self and not now.has(dev):
				now.append(dev)
	var told: Array = []
	for dev: Variant in _told + now:
		if not is_instance_valid(dev) or told.has(dev):
			continue
		if not (dev as Object).has_method("on_av_topology_changed"):
			continue
		told.append(dev)
		(dev as Object).call("on_av_topology_changed", [])
	_told = now
	_busy.erase(self)
