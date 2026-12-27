## ExpansionPower — an expansion unit that needs a supply of its own (docs/dev/power.md).
##
## The 32X takes its own AC adapter (an MK-2103 in its ADAPTOR jack), on top of the
## Genesis's: a console with an unpowered 32X on it shows no picture. PowerProfiles
## says which units take one, keyed by expansion id, with the console fields (`inlet`,
## `plug` / `takes`, `brick`). A unit with no row draws its power from the console,
## as a Satellaview or a 64DD does, and gets nothing here.
##
## The jack goes where the shell draws it: the shell's own marker (an empty named as
## SystemPower.MODEL_INLETS names one, which RetroXR-models' 32X exports as
## `DCInPort`), else the row's `power_jack` (a point in the shell's GLB frame, for a
## shipped shell exported before its marker), else low on the back of the unit's box.
## On a shell the stand-in jack's drawing is hidden, as on a console model.
##
## The console asks (SystemPower.allows_power_on) and is switched off when a unit
## on it loses its supply (SystemPower.on_expansion_power).
##
## A row's `dc_out` gives the unit a DC OUT as well, under a DcOutlet that has power
## while the unit's own DC IN does (the Satellaview's, which the SHVC-033 relay takes up
## into the Super Famicom). The expansion row's `signal_jacks` are sockets of its that
## take a lead's plug and carry nothing the game routes (the Satellaview's BS IN).
class_name ExpansionPower
extends RefCounted

const DC_PORT := preload("res://Scenes/Objects/cables/barrel_dc_port.tscn")
const C14_PORT := preload("res://Scenes/Objects/cables/iec_c14_port.tscn")
## Shell empties for a mains inlet's mouth (the 1541's PowerInletAnchor), looked for
## before the DC ones.
const MODEL_MAINS_INLETS: Array[String] = ["PowerInletAnchor"]
## The jack's name. A save names the socket a plug is in by it: never renamed.
const INLET_NAME := "PowerInlet"
## The DC OUT jack, and the DcOutlet it hangs under. Saved by name: never renamed.
const OUTLET_NAME := "PowerOutlet"
const OUTLET_HOLDER := "DcOutlet"
## Shell empties for the DC OUT, as MODEL_INLETS are for the DC IN.
const MODEL_OUTLETS: Array[String] = ["DCOutPort", "DCOut"]


## Give `unit` its supply if its row says it takes one. Returns its PowerInput, or null.
static func build(unit: RetroExpansion) -> PowerInput:
	_build_signal_jacks(unit)
	# Only the unit's own row: for_machine falls back to a stand-in's, which on a unit
	# with none (a 64DD, which runs off its console) is some machine's C14.
	if not PowerProfiles.has_row(unit.expansion_id):
		return null
	var profile := PowerProfiles.for_machine(unit.expansion_id, "")
	var inlet := str(profile.get("inlet", ""))
	if inlet == SystemPower.CORD_INLET:
		return _build_own_cord(unit)
	if inlet != "dc" and inlet != "c14":
		return null
	_build_bay(unit, profile)
	var input := PowerInput.on(unit)
	input.label = "%s (%s)" % [ExpansionCatalog.label_of(unit.expansion_id), unit.name]
	var jack: Port = null
	var where := ""
	if inlet == "c14":
		# A supply inside the unit (the 1541's): a kettle-lead inlet the Power Cord goes in.
		jack = C14_PORT.instantiate() as Port
		jack.name = INLET_NAME
		unit.add_child(jack)
		where = place(unit, jack, MODEL_MAINS_INLETS + SystemPower.MODEL_INLETS)
	else:
		var dc := DC_PORT.instantiate() as DcPort
		dc.name = INLET_NAME
		dc.connector = PowerProfiles.plug_of(profile)
		unit.add_child(dc)
		jack = dc
		where = place(unit, jack)
	input.add_inlet(jack)
	input.power_changed.connect(func(live: bool) -> void: _on_power_changed(unit, live))
	print("[Power] %s: its own %s (%s), %s" % [input.label, "C14 inlet" if inlet == "c14" else "DC IN",
		jack.connector, where])
	_build_outlet(unit, profile, input)
	_build_lamp(unit, str(profile.get("lamp", "")), input)
	return input


## The unit's own power lamp (`lamp`): lit while its supply is live.
static func _build_lamp(unit: RetroExpansion, mesh_name: String, input: PowerInput) -> void:
	var shell := unit.get_node_or_null("Shell") as Node3D
	var lamp := shell.find_child(mesh_name, true, false) as MeshInstance3D if shell != null and not mesh_name.is_empty() else null
	if lamp == null or not lamp.get_active_material(0) is BaseMaterial3D:
		return
	var mat := (lamp.get_active_material(0) as BaseMaterial3D).duplicate() as BaseMaterial3D
	mat.emission = Color(1.0, 0.12, 0.05)
	mat.emission_energy_multiplier = 2.5
	mat.emission_enabled = input.is_live()
	lamp.set_surface_override_material(0, mat)
	input.power_changed.connect(func(live: bool) -> void: mat.emission_enabled = live)


## A supply inside the unit on a mains cord that does not come off (the HBD-50's), from the
## shell's or the built body's PowerCordExit (its -Z the way the cord goes), as a deck's.
static func _build_own_cord(unit: RetroExpansion) -> PowerInput:
	var shell := unit.get_node_or_null("Shell")
	var input := ApplianceMains.hook_up(unit, shell if shell != null else unit)
	input.label = "%s (%s)" % [ExpansionCatalog.label_of(unit.expansion_id), unit.name]
	input.power_changed.connect(func(live: bool) -> void: _on_power_changed(unit, live))
	return input


## The row's DC OUT: a jack under a DcOutlet fed by the unit's own supply.
static func _build_outlet(unit: RetroExpansion, profile: Dictionary, input: PowerInput) -> void:
	var plug := str(profile.get("dc_out", ""))
	if plug.is_empty():
		return
	var holder := DcOutlet.new()
	holder.name = OUTLET_HOLDER
	holder.feed = input
	unit.add_child(holder)
	var jack := DC_PORT.instantiate() as DcPort
	jack.name = OUTLET_NAME
	jack.connector = plug
	holder.add_child(jack)
	# Taken while a seated relay draws from it (its second connector is in it): DcOutlet.accepts.
	jack.snap_filter = holder.accepts.bind(jack)
	var where := place(unit, jack, MODEL_OUTLETS, "power_out_jack")
	print("[Power] %s: a DC OUT (%s), %s" % [input.label, plug, where])


## The row's signal jacks (signal_jacks): a socket each that takes its lead's plug.
static func _build_signal_jacks(unit: RetroExpansion) -> void:
	var jacks: Variant = ExpansionCatalog.row(unit.expansion_id).get("signal_jacks", {})
	if not jacks is Dictionary:
		return
	for jack_name: String in (jacks as Dictionary):
		var spec: Dictionary = jacks[jack_name]
		var jack := DC_PORT.instantiate() as DcPort
		jack.name = jack_name
		jack.connector = str(spec.get("connector", ""))
		unit.add_child(jack)
		var where := place(unit, jack, [jack_name + "Port"], "", spec.get("at"))
		print("[Expansion] %s: %s (%s), %s" % [unit.expansion_id, jack_name, jack.connector, where])


## The profile's battery bay (the Disk System drive's six C cells), cut into the
## underside of the unit's box as a handheld stand-in's is (BatteryBay). A unit
## whose box is hidden under a shell still gets its seats and cover.
static func _build_bay(unit: RetroExpansion, profile: Dictionary) -> void:
	var drawn: Dictionary = profile.get("shell_bay", {})
	var shell := unit.get_node_or_null("Shell") as Node3D
	if not drawn.is_empty() and shell != null:
		var door := shell.find_child(str(drawn.get("door", "")), true, false) as MeshInstance3D
		if door != null:
			CoverSlots.shell_cover(door, str(drawn.get("cover", "")), drawn.get("out", Vector3.DOWN))
		var cells := CellSlots.build_seats(shell)
		print("[Power] %s: its shell's battery bay, %d seats" % [unit.expansion_id, cells.size()])
		return
	var bay: Dictionary = profile.get("bay", {})
	if bay.is_empty():
		return
	var body := unit.get_node_or_null("Body") as MeshInstance3D
	var s := unit.size()
	var seats := BatteryBay.build(unit, AABB(-s * 0.5, s), bay, "%s_battery_cover" % unit.expansion_id,
		Color(0.38, 0.38, 0.40), body)
	print("[Power] %s: battery bay built, %d %s seats" % [unit.expansion_id, seats, str(bay.get("size", "AA"))])


## Stand the jack in the unit's mouth for it. Returns where it went, for the log.
## `markers` are the shell's empties that name its place, `row_key` the expansion row's
## point for it (or `point` itself). A jack other than the DC IN, on a unit with no
## shell, goes where its point would be on the box (the shell's origin under its middle).
static func place(unit: RetroExpansion, jack: Port, markers: Array = SystemPower.MODEL_INLETS,
		row_key := "power_jack", point: Variant = null) -> String:
	var s := unit.size()
	var box := AABB(-s * 0.5, s)
	var shell := unit.get_node_or_null("Shell") as Node3D
	var mouth := Vector3.ZERO
	var on_model := false
	var from := ""
	if shell != null:
		for mouth_name: String in markers:
			var marker := shell.find_child(mouth_name, true, false) as Node3D
			if marker != null and not marker is Port:
				mouth = (unit.global_transform.affine_inverse() * marker.global_transform).origin \
					if marker.is_inside_tree() else shell.transform * marker.position
				on_model = true
				from = "the shell's %s" % mouth_name
				break
	if point == null and not row_key.is_empty():
		point = ExpansionCatalog.row(unit.expansion_id).get(row_key)
	if shell != null and not on_model and point is Vector3:
		mouth = shell.transform * (point as Vector3)
		on_model = true
		from = "the shell's jack (row %s)" % (row_key if not row_key.is_empty() else jack.name)
	if not on_model and shell == null and point is Vector3 and _by_points(unit):
		mouth = (point as Vector3) + Vector3(0.0, -s.y * 0.5, 0.0)
		mouth.z = maxf(mouth.z, box.position.z)
		from = "its place on the box"
	elif not on_model:
		# The box: low and toward the right as seen from the front, on its back.
		mouth = Vector3(box.end.x - minf(0.035, s.x * 0.25), box.position.y + minf(0.022, s.y * 0.35),
			box.position.z)
		from = "the back of its box"
	var out := SystemPower._outward(mouth, box)
	var up := Vector3.UP if absf(out.y) < 0.9 else Vector3.BACK
	var x := up.cross(out).normalized()
	var basis := Basis(x, out.cross(x), out)
	var inlet := jack.get_node_or_null("Inlet") as MeshInstance3D
	var depth := (inlet.transform * inlet.get_aabb()).end.z if inlet != null and inlet.mesh != null else 0.0
	# On a plain box an inlet drawn standing out of its face goes that far out (inlet_proud).
	if not on_model and ApplianceMains.inlet_proud(jack) < 0.0:
		depth = ApplianceMains.inlet_proud(jack)
	jack.transform = Transform3D(basis, mouth - out * depth)
	if on_model:
		for drawn: String in ["Inlet", "DcMouth", "DcPin"]:
			var part := jack.get_node_or_null(drawn) as Node3D
			if part != null:
				part.visible = false
	return "at %s, facing %s" % [from, str(out)]


## Whether a unit with no shell stands its jacks at their points on the box: one with a row of
## them (a DC OUT or signal jacks), so they keep their order. A lone DC IN keeps its old place.
static func _by_points(unit: RetroExpansion) -> bool:
	var row := ExpansionCatalog.row(unit.expansion_id)
	return row.get("power_out_jack") is Vector3 or not (row.get("signal_jacks", {}) as Dictionary).is_empty()


## The unit's supply came or went: tell the console it is on, which decides. A unit
## on its own cord (the 1541) is a device of its own: the console runs on, and the
## drive's disk is there for it or not (RetroExpansion.drive_media_path).
static func _on_power_changed(unit: RetroExpansion, live: bool) -> void:
	if not is_instance_valid(unit):
		return
	var host := unit.get_host()
	if own_device(unit):
		print("[Power] %s: %s" % [unit.expansion_id, "on" if live else "off"])
		if host != null:
			host.on_expansion_media_changed(unit)
		return
	if host != null and host._power_ctl != null:
		host._power_ctl.on_expansion_power(unit, live)


## The first unit on `host` whose own supply is dead, or null.
static func dead_unit(host: RetroSystem) -> RetroExpansion:
	if host == null or host._expansions == null:
		return null
	for unit: RetroExpansion in host._expansions.units():
		var input := PowerInput.of(unit)
		if is_instance_valid(unit) and input != null and not input.is_live() and not own_device(unit):
			return unit
	return null


## A unit on its own cord (a disk drive on the serial bus): switched off, the console
## still runs, and only what is in it is missing, as on the real machine.
static func own_device(unit: RetroExpansion) -> bool:
	return ExpansionCatalog.mount_of(unit.expansion_id) == ExpansionCatalog.MOUNT_LEAD
