## ExpansionDockAv — a unit whose own A/V sockets carry the console docked in it (the
## PC Engine CD-ROM²).
##
## With a PC Engine docked, the set is cabled to the CD unit, not to the console: the
## console's picture and sound reach the unit through its EXT BUS, and the unit mixes
## in the CD's sound and puts the lot out of its own sockets. NEC's Interface Unit
## IFU-30 (Japan) and the TurboGrafx-CD's base (North America) have phono VIDEO and
## AUDIO L / R jacks; the SUPER CD-ROM² has the PC Engine's 5-pin DIN AV OUT, which
## NEC's AV cable takes. The console's own RF OUT (or A/V OUT) then carries nothing
## here: what the unit puts out is the machine.
##
## The row's `dock_av` says which sockets, {socket name: spec}, and a mod's shell gives
## its own per variant (each market's molding has its own sockets):
##   connector  "composite_plug" (a phono jack) or "pce_av_plug" (the 5-pin DIN);
##              SCENES is the list
##   channel    a phono jack's signal: "video", "audio_l" or "audio_r"
##   at         where the shell draws it, a point in its GLB frame (metres), as the
##              row's power_jack; an empty named "<socket name>Port" in the shell wins.
##              Neither: on the back of the unit's box, side by side
##   drawn      whether the shell draws the socket itself (default: true where it is
##              placed on the shell, false on the box, where the socket draws its jack)
##
## The sockets are DockAvPort / DockMultiAvPort: their device is the console docked in
## the unit while it carries it (carrier), so a lead from one is one of the console's
## own outputs to AvSource and AvGraph, and the set files the console. And while a unit
## carries a console, AvGraph leaves the console's OWN outputs out of the wiring
## (superseded), so a set still cabled to its RF OUT loses it: the picture has moved to
## the unit's sockets, as it does when the console is docked.
##
## The core gives one mixed stereo stream, so the unit's sockets carry all of it; with
## AUDIO R on the unit (or its DIN) the console is heard in stereo however its own
## sockets were wired (SystemAvPorts.on_topology_changed asks `stereo`).
class_name ExpansionDockAv
extends RefCounted

## The socket scene for each connector a dock's socket can be.
const SCENES := {
	"composite_plug": "res://Scenes/Objects/cables/dock_av_port.tscn",
	"vga_plug": "res://Scenes/Objects/cables/vga_dock_port.tscn",
	"pce_av_plug": "res://Scenes/Objects/cables/pce_av_dock_port.tscn",
}
## A phono jack's `channel`.
const CHANNELS := {
	"video": RcaPort.Channel.VIDEO,
	"audio_l": RcaPort.Channel.AUDIO_L,
	"audio_r": RcaPort.Channel.AUDIO_R,
}
## A shell's empty for a socket: its name and this.
const MARKER_SUFFIX := "Port"

## A phono socket's zone stands 10 mm off the face its jack is in (rca_port.tscn); a
## DIN's is on the face, where the plug's body stops (0.5 mm proud on a plain box, whose
## drawn jack is that far behind it, as ExpansionAv's).
const _PHONO_PROUD := 0.010
const _BOX_PROUD := 0.0005
## On a plain box, the sockets side by side on these centres (the NES's 18 mm).
const _BOX_PITCH := 0.018

## The names of the sockets built, on the unit.
const _META_SOCKETS := &"dock_av_sockets"
## The console the unit carried last, so a change tells both.
const _META_CARRIER := &"dock_av_carrier"
## A settle is queued for the end of the frame.
const _META_PENDING := &"dock_av_pending"
## The plug seated in a socket, so its release undoes the exemption its seating made.
const _META_PLUG := &"dock_av_plug"


## "" when `jacks` is a `dock_av` value the game can build, else why not.
static func problem(jacks: Variant) -> String:
	if not jacks is Dictionary:
		return "dock_av is {socket name: {connector, channel, at}}"
	for key: Variant in (jacks as Dictionary):
		var spec: Variant = (jacks as Dictionary)[key]
		if not key is String or str(key).is_empty() or not spec is Dictionary:
			return "dock_av is {socket name: {connector, channel, at}}"
		var c := str((spec as Dictionary).get("connector", ""))
		if not SCENES.has(c):
			return "dock_av %s: connector '%s' is not one a dock's socket can be (%s)" % [key, c, ", ".join(SCENES.keys())]
		if c == Connectors.PHONO and not CHANNELS.has(str((spec as Dictionary).get("channel", ""))):
			return "dock_av %s: a phono jack's channel is one of %s" % [key, ", ".join(CHANNELS.keys())]
		var at: Variant = (spec as Dictionary).get("at")
		if at != null and not at is Vector3:
			return "dock_av %s: at is a Vector3" % key
		var drawn: Variant = (spec as Dictionary).get("drawn")
		if drawn != null and not drawn is bool:
			return "dock_av %s: drawn is a bool" % key
	return ""


## Give `unit` the sockets its row (or its variant's shell) lists.
static func build(unit: RetroExpansion) -> void:
	var key := ExpansionCatalog.shell_key(unit.expansion_id, SystemModelRegistry.variant_of(unit))
	var jacks := ExpansionCatalog.dock_av_of(key)
	if jacks.is_empty():
		return
	var err := problem(jacks)
	if not err.is_empty():
		push_warning("[ExpansionDockAv] %s: %s -- no A/V sockets" % [key, err])
		return
	var names := PackedStringArray()
	var placed := PackedStringArray()
	var index := 0
	for jack_name: String in jacks:
		var spec: Dictionary = jacks[jack_name]
		var connector := str(spec["connector"])
		var packed := load(str(SCENES[connector])) as PackedScene
		var port := packed.instantiate() as RcaPort if packed != null else null
		if port == null:
			push_warning("[ExpansionDockAv] %s: the %s socket scene did not load" % [key, connector])
			index += 1
			continue
		port.name = jack_name
		port.connector = connector
		port.direction = RcaPort.Direction.OUT
		if connector == Connectors.PHONO:
			port.channel = CHANNELS[str(spec["channel"])]
		unit.add_child(port)
		placed.append("%s (%s) %s" % [jack_name, connector, _place(unit, port, jack_name, spec, index, jacks.size())])
		names.append(jack_name)
		_watch(unit, port)
		index += 1
	unit.set_meta(_META_SOCKETS, names)
	unit.host_changed.connect(func(_sys: RetroSystem) -> void: refresh(unit))
	var supply := PowerInput.of(unit)
	if supply != null:
		supply.power_changed.connect(func(_live: bool) -> void: refresh(unit))
	print("[ExpansionDockAv] %s: %s" % [key, "; ".join(placed)])


## Stand a socket at its mouth, its +Z out of the face. Returns where, for the log.
static func _place(unit: RetroExpansion, port: RcaPort, jack_name: String, spec: Dictionary,
		index: int, count: int) -> String:
	var s := unit.size()
	var box := AABB(-s * 0.5, s)
	var shell := unit.get_node_or_null("Shell") as Node3D
	var mouth := Vector3.ZERO
	var from := ""
	if shell != null:
		var marker := shell.find_child(jack_name + MARKER_SUFFIX, true, false) as Node3D
		if marker != null and not marker is Port:
			mouth = unit.to_local(marker.global_position) if marker.is_inside_tree() \
				else shell.transform * marker.position
			from = "the shell's %s" % marker.name
		elif spec.get("at") is Vector3:
			mouth = shell.transform * (spec["at"] as Vector3)
			from = "the shell's socket (row)"
	var on_box := from.is_empty()
	if on_box and ExpansionCatalog.mount_of(unit.expansion_id) == ExpansionCatalog.MOUNT_ABOVE \
			and not ExpansionCatalog.socket_of(unit.expansion_id).is_empty():
		# A unit in a socket of the console's own goes in as a card does, its +Y out of
		# the console (ExpansionPort.seat_through_back): the jacks on that end.
		mouth = Vector3((float(count - 1) * 0.5 - float(index)) * _BOX_PITCH, box.end.y, 0.0)
		from = "the outer end of its box"
	elif on_box:
		# Side by side across the back, low, the first on the right seen from the front.
		mouth = Vector3((float(count - 1) * 0.5 - float(index)) * _BOX_PITCH,
			box.position.y + minf(0.03, s.y * 0.4), box.position.z)
		from = "the back of its box"
	var drawn := bool(spec.get("drawn", not on_box))
	var out := SystemPower._outward(mouth, box)
	if port is MultiAvPort:
		# Turned as ExpansionAv turns the 32X's mini-DINs: +Y down, so the plug, whose
		# grab point carries a half turn about X, stands key up.
		var down := Vector3.DOWN if absf(out.y) < 0.9 else Vector3.FORWARD
		var x := down.cross(out).normalized()
		port.transform = Transform3D(Basis(x, out.cross(x), out), mouth)
		if not drawn:
			port.position += out * _BOX_PROUD
			(port as MultiAvPort).draw_jack(true)
	else:
		var up := Vector3.UP if absf(out.y) < 0.9 else Vector3.BACK
		var x := up.cross(out).normalized()
		port.transform = Transform3D(Basis(x, out.cross(x), out), mouth + out * (_PHONO_PROUD if port.connector == Connectors.PHONO else 0.0))
		port.show_jack = not drawn
		var vga := port.get_node_or_null("VgaJack") as Node3D
		if vga != null:
			vga.visible = not drawn
	return "at %s, facing %s" % [from, str(out)]


## A plug in one of the sockets rides in it: exempt from the unit.
static func _watch(unit: RetroExpansion, port: Port) -> void:
	port.has_picked_up.connect(func(what: Node3D) -> void:
		var body := what as PhysicsBody3D
		if body != null and is_instance_valid(unit):
			unit.add_collision_exception_with(body)
			port.set_meta(_META_PLUG, body))
	port.has_dropped.connect(func() -> void:
		var body: Variant = port.get_meta(_META_PLUG) if port.has_meta(_META_PLUG) else null
		if is_instance_valid(body) and is_instance_valid(unit):
			unit.remove_collision_exception_with(body as PhysicsBody3D)
		port.remove_meta(_META_PLUG))


## The unit's dock sockets, in the order its row lists them.
static func sockets(unit: RetroExpansion) -> Array[RcaPort]:
	var out: Array[RcaPort] = []
	if unit == null or not is_instance_valid(unit):
		return out
	for jack_name: String in (unit.get_meta(_META_SOCKETS, PackedStringArray()) as PackedStringArray):
		var port := unit.get_node_or_null(jack_name) as RcaPort
		if port != null:
			out.append(port)
	return out


## The console whose picture and sound leave by `unit`'s sockets now, or null: the one
## docked in it, while the unit has sockets and a supply (with none modelled, always).
static func carrier(unit: RetroExpansion) -> RetroSystem:
	if unit == null or not is_instance_valid(unit) or not unit.has_meta(_META_SOCKETS):
		return null
	var host := unit.get_host()
	if host == null or not ExpansionAv.passes(unit):
		return null
	return host


## The unit carrying `sys`'s picture and sound, or null.
static func unit_carrying(sys: RetroSystem) -> RetroExpansion:
	if sys == null or not is_instance_valid(sys):
		return null
	for unit: RetroExpansion in sys.get_expansions():
		if carrier(unit) == sys:
			return unit
	return null


## Whether what `unit` puts out is stereo: it has an AUDIO R jack, or a multi-way
## socket (the PC Engine's DIN carries left and right).
static func stereo(unit: RetroExpansion) -> bool:
	for port: RcaPort in sockets(unit):
		if port is MultiAvPort or port.channel == RcaPort.Channel.AUDIO_R:
			return true
	return false


## Whether `port` is a console's own output that a unit it is docked in has taken over:
## AvGraph leaves its links out, so nothing cabled to it sees the console.
static func superseded(port: RcaPort) -> bool:
	if port == null or port.direction != RcaPort.Direction.OUT or port.has_method("dock_unit"):
		return false
	var dev := port.get_device()
	if dev == null or not dev.has_method("av_out_unit"):
		return false
	var unit := dev.call("av_out_unit") as RetroExpansion
	# A unit whose sockets are one MORE output (`dock_av_adds`, the A520) takes nothing over.
	return unit != null and not adds(unit)


## Whether `unit`'s sockets are one more output of its console beside the console's own
## (the row's `dock_av_adds`), rather than taking them over.
static func adds(unit: RetroExpansion) -> bool:
	return unit != null and bool(ExpansionCatalog.field_of(unit.expansion_id, "dock_av_adds"))


## Who the unit carries may have changed (a console docked or lifted off, the supply
## came or went): once the frame's seats settle, the leads in its sockets and in both
## consoles' own sockets re-tell their far ends, and both consoles resolve again.
static func refresh(unit: RetroExpansion) -> void:
	if not is_instance_valid(unit) or bool(unit.get_meta(_META_PENDING, false)):
		return
	unit.set_meta(_META_PENDING, true)
	# On the unit, so a unit freed before the frame ends drops the call.
	unit.call_deferred("settle_dock_av")


static func settle(unit: RetroExpansion) -> void:
	if not is_instance_valid(unit) or not unit.is_inside_tree():
		return
	unit.set_meta(_META_PENDING, false)
	var was: Variant = unit.get_meta(_META_CARRIER) if unit.has_meta(_META_CARRIER) else null
	if not is_instance_valid(was):
		was = null
	var now := carrier(unit)
	if was == now:
		return
	unit.set_meta(_META_CARRIER, now)
	print("[ExpansionDockAv] %s: its A/V sockets carry %s" % [unit.expansion_id,
		(now as Node).name if now != null else "nothing"])
	var cables: Array = []
	for port: RcaPort in sockets(unit):
		_cable_in(port, cables)
	for node: Node in unit.get_tree().get_nodes_in_group(RcaPort.GROUP):
		var port := node as RcaPort
		if port == null or port.has_method("dock_unit"):
			continue
		var dev := port.get_device()
		if dev != null and (dev == was or dev == now):
			_cable_in(port, cables)
	for cable: Node in cables:
		cable.call("on_plug_seating_changed")
	# Each console resolves again, and the sets it stays on file it again: its picture
	# may have moved to another input of the same set (the unit's lead) with no plug
	# moving, which a set otherwise hears of only when a machine arrives or leaves.
	for dev: Variant in [was, now]:
		if not is_instance_valid(dev):
			continue
		if (dev as Node).has_method("refile_av_sinks"):
			(dev as Node).call("refile_av_sinks")
		elif (dev as Node).has_method("on_av_topology_changed"):
			(dev as Node).call("on_av_topology_changed", [])


static func _cable_in(port: RcaPort, cables: Array) -> void:
	var plug := port.seated_plug() as RcaPlug
	if plug != null and is_instance_valid(plug.cable) and plug.cable.has_method("on_plug_seating_changed") \
			and not cables.has(plug.cable):
		cables.append(plug.cable)


## Let go of every lead in the unit's sockets before it goes, or each is left pointing
## at a freed snap zone.
static func drop_plugs(unit: RetroExpansion) -> void:
	for port: RcaPort in sockets(unit):
		if port.seated_plug() != null:
			port.drop_object()
