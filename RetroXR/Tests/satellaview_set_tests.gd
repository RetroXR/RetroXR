## The Satellaview set's power and wiring: the SHVC-032 adapter, the unit's DC IN, DC OUT and BS IN, the SHVC-033
## relay into the Super Famicom, and the SHVC-030 AV selector.
##
##   godot --headless --path RetroXR res://Tests/satellaview_set_tests.tscn [-- --only=<group>]
##
## Groups: jacks/ relay/ save/ selector/ (and its leads/ power/ routing/ restore/ checks).
extends "res://Tests/test_suite.gd"

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const EXPANSION_SCENE := preload("res://Scenes/Objects/expansion.tscn")
const BRICK_SCENE := preload("res://Scenes/Objects/power/power_brick.tscn")
const OUTLET := preload("res://Scenes/Objects/room/wall_outlet.tscn")
const SELECTOR := preload("res://Scenes/Objects/appliances/satellaview_av_selector.tscn")
const TV_SCENE := preload("res://Scenes/Objects/tv.tscn")
const VCR_SCENE := preload("res://Scenes/Objects/appliances/vcr_player.tscn")
const SFC_AV_CABLE := preload("res://Scenes/Objects/system_models/nintendo_64/n64_av_cable.tscn")

var _only := ""
var _room: Node3D = null


func _ready() -> void:
	suite_tag = "svset"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		print("[svset] TIMEOUT")
		get_tree().quit(1))
	var sim_before := AppPrefs.power_simulation
	var region_before := AppPrefs.mains_region
	AppPrefs.mains_region = "jp"
	AppPrefs.power_simulation = true
	if _want("jacks"):
		await _test_jacks()
	if _want("relay"):
		await _test_relay()
	if _want("selector"):
		await _test_selector()
	if _want("held"):
		await _test_held()
	if _want("restore"):
		await _test_restore()
	if _want("picture"):
		await _test_picture()
	AppPrefs.power_simulation = sim_before
	AppPrefs.mains_region = region_before
	_finish()


func _want(group: String) -> bool:
	return _only.is_empty() or _only == group


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


## `secs` of the game's own clock. The selector looks at its inputs every POLL_S seconds: a count of frames was
## a tenth of that on a quick headless run under load, the selector had not looked yet, and which routing check
## failed changed from run to run.
func _seconds(secs: float) -> void:
	var until := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame


func _new_room() -> WallOutlet:
	_room = Node3D.new()
	_room.name = "SvRoom"
	add_child(_room)
	var plate := OUTLET.instantiate() as WallOutlet
	plate.name = "WallOutlet"
	plate.position = Vector3(0, 0.3, -1)
	_room.add_child(plate)
	return plate


func _clear() -> void:
	for n in get_tree().get_nodes_in_group("spawned"):
		if n.has_method("drop_and_free"):
			n.call("drop_and_free")
		else:
			n.queue_free()
	if is_instance_valid(_room):
		_room.queue_free()
	_room = null
	await _wait(3)


## A Super Famicom: the plain console with the 5.5 x 2.1 DC IN the Super Famicom has (its model comes with a mod).
func _machine() -> RetroSystem:
	PowerProfiles.extra["snes"] = {"inlet": "dc", "plug": "barrel_5_5x2_1"}
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = "snes"
	sys.model_id = "sfc"
	sys.position = Vector3(1, 0.5, 0)
	sys.freeze = true
	_room.add_child(sys)
	sys.add_to_group("spawned")
	await _wait(6)
	PowerProfiles.extra.erase("snes")
	sys._libretro.content_load_failed.disconnect(sys._on_content_load_failed)
	sys.core_start_stand_in = func() -> void: pass
	return sys


func _unit() -> RetroExpansion:
	var unit := EXPANSION_SCENE.instantiate() as RetroExpansion
	unit.expansion_id = "satellaview"
	unit.position = Vector3(-1, 0.5, 0)
	unit.freeze = true
	_room.add_child(unit)
	unit.add_to_group("spawned")
	await _wait(8)
	return unit


func _brick(id: String, at: Vector3) -> PowerBrick:
	var brick := BRICK_SCENE.instantiate() as PowerBrick
	brick.brick_id = id
	brick.variant = "jpn"
	brick.position = at
	_room.add_child(brick)
	brick.add_to_group("spawned")
	return brick


## The unit's three jacks, where the shell draws them, and the adapter powering it and its DC OUT.
func _test_jacks() -> void:
	var plate := _new_room()
	var unit := await _unit()
	var dc_in := unit.get_node_or_null(ExpansionPower.INLET_NAME) as DcPort
	var dc_out := unit.get_node_or_null("%s/%s" % [ExpansionPower.OUTLET_HOLDER, ExpansionPower.OUTLET_NAME]) as DcPort
	var bs_in := unit.get_node_or_null("BsIn") as DcPort
	_ok(dc_in != null and dc_out != null and bs_in != null, "jacks/the Satellaview has a DC IN, a DC OUT and a BS IN")
	if dc_in == null or dc_out == null or bs_in == null:
		await _clear()
		return
	_eq(dc_in.connector, "snes_dc_plug", "jacks/its DC IN takes the Super NES's fat plug")
	_eq(dc_out.connector, "snes_dc_plug", "jacks/and so does its DC OUT")
	_eq(bs_in.connector, "satellaview_bs", "jacks/its BS IN takes the BS lead's pin")
	var s := unit.size()
	for jack: DcPort in [dc_in, dc_out, bs_in]:
		var at := unit.to_local(jack.global_position)
		_ok(at.z < -s.z * 0.4, "jacks/%s is on the back" % jack.name, str(at))
		_ok(jack.global_transform.basis.z.dot(unit.global_transform.basis.z) < -0.99, "jacks/%s faces out of it" % jack.name)
	var a := unit.to_local(dc_in.global_position)
	var b := unit.to_local(dc_out.global_position)
	var c := unit.to_local(bs_in.global_position)
	_ok(absf(a.x - b.x - 0.015) < 0.002 and absf(c.x - a.x - 0.0156) < 0.002, "jacks/DC OUT, DC IN, BS IN 15 mm apart in a row",
		"%s %s %s" % [b, a, c])
	# No supply: the unit is dead, and so is its DC OUT.
	_ok(not PowerInput.of(unit).is_live(), "jacks/nothing in its DC IN: no power", PowerInput.of(unit).describe())
	_ok(not MainsPower.socket_live(dc_out), "jacks/and none at its DC OUT")
	# The SHVC-032 straight into its DC IN, in the wall.
	var brick := _brick("shvc032_ac_adapter", Vector3(0.5, 0.3, 0.5))
	await _wait(4)
	_eq(brick.form, "inline", "jacks/the SHVC-032 is a desk brick")
	_ok(brick.dc_plug.is_in_group(dc_in.snap_require), "jacks/its plug fits the Satellaview's DC IN")
	dc_in.pick_up_object(brick.dc_plug)
	(plate.get_node("TopPort") as PowerPort).pick_up_object(brick.wall_plug)
	await _wait(4)
	_ok(PowerInput.of(unit).is_live(), "jacks/the SHVC-032 in the wall: the Satellaview has power", PowerInput.of(unit).describe())
	_ok(MainsPower.socket_live(dc_out), "jacks/and its DC OUT has power")
	(plate.get_node("TopPort") as PowerPort).drop_object()
	await _wait(4)
	_ok(not MainsPower.socket_live(dc_out), "jacks/pulled from the wall: its DC OUT has none")
	await _clear()


## The SHVC-033 in the Super Famicom's DC IN carries the Satellaview's DC OUT up: the set runs off one adapter.
func _test_relay() -> void:
	var plate := _new_room()
	var sfc := await _machine()
	var unit := await _unit()
	unit.bind_to_host(sfc)
	await _wait(3)
	_ok(sfc.expansion_ids() == ["satellaview"], "relay/the Super Famicom stands on the Satellaview")
	var sfc_jack := PowerInput.of(sfc).inlets()[0] as DcPort
	var dc_in := unit.get_node(ExpansionPower.INLET_NAME) as DcPort
	var dc_out := unit.get_node("%s/%s" % [ExpansionPower.OUTLET_HOLDER, ExpansionPower.OUTLET_NAME]) as DcPort
	var relay := _brick("shvc033_relay", Vector3(0.0, 0.3, 0.5))
	var brick := _brick("shvc032_ac_adapter", Vector3(0.5, 0.3, 0.5))
	await _wait(4)
	_eq(relay.form, "relay", "relay/the SHVC-033 is a relay")
	_ok(relay.wall_plug == null, "relay/with no mains side")
	_ok(relay.spawn_hold_target() == relay.dc_plug, "relay/held by its body, which is its plug")
	_ok(relay.dc_plug.is_in_group(sfc_jack.snap_require), "relay/its plug fits the Super Famicom's DC IN",
		"%s needs %s; plug %s in %s" % [sfc_jack.connector, sfc_jack.snap_require, relay.dc_plug.connector, str(relay.dc_plug.get_groups())])
	_ok(dc_out.snap_filter.is_valid() and dc_out.snap_filter.call(brick.dc_plug),
		"relay/before it is seated the DC OUT takes a plug (the control)")
	sfc_jack.pick_up_object(relay.dc_plug)
	await _wait(3)
	_ok(relay.relay_outlet() == dc_out, "relay/seated, it draws from the Satellaview's DC OUT")
	_ok(not PowerInput.of(sfc).is_live(), "relay/nothing feeds the Satellaview: the console has no power",
		PowerInput.of(sfc).describe())
	dc_in.pick_up_object(brick.dc_plug)
	(plate.get_node("TopPort") as PowerPort).pick_up_object(brick.wall_plug)
	await _wait(4)
	_ok(PowerInput.of(sfc).is_live(), "relay/the SHVC-032 in the wall: the console has power through the relay",
		PowerInput.of(sfc).describe())
	_ok(PowerInput.of(sfc).describe().to_lower().contains("power relay"), "relay/and says it is the relay",
		PowerInput.of(sfc).describe())
	sfc.toggle_power()
	await _wait(2)
	_ok(sfc.is_powered_on, "relay/and the pair starts")
	# Its second connector is in the DC OUT: another plug brought to it is refused.
	var other := _brick("shvc032_ac_adapter", Vector3(-0.5, 0.3, 0.5))
	await _wait(3)
	_ok(not dc_out.can_preview(other.dc_plug) and not dc_out.snap_filter.call(other.dc_plug),
		"relay/while it is seated the DC OUT is taken: another plug is refused")
	_ok(dc_in.snap_filter.is_null() or dc_in.snap_filter.call(other.dc_plug), "relay/(the DC IN still takes one)")
	# Something else in the DC OUT anyway (a save from before, or a network seat): the relay's own plug has nowhere to go.
	dc_out.pick_up_object(other.dc_plug)
	await _wait(4)
	_ok(relay.relay_outlet() == null and not PowerInput.of(sfc).is_live(),
		"relay/another plug in the DC OUT: the relay has no power")
	dc_out.drop_object()
	await _wait(3)
	# Off the Satellaview, the relay feeds nothing.
	sfc.power_off()
	unit.unbind_from_host()
	await _wait(3)
	_ok(relay.relay_outlet() == null and not PowerInput.of(sfc).is_live(),
		"relay/the console off the Satellaview: no power through the relay", "%s %s %s" % [relay.relay_outlet(), sfc.expansion_ids(), PowerInput.of(sfc).describe()])
	# A save names the console's jack for the relay's plug.
	var seat: Dictionary = {}
	for s: Dictionary in relay.seating():
		if int(s["end"]) == PowerBrick.END_DC:
			seat = s
	_ok(seat.get("device") == sfc, "save/the relay's plug is saved against the console", str(seat))
	await _clear()


func _selector(restoring := false) -> SatellaviewSelector:
	var sel := SELECTOR.instantiate() as SatellaviewSelector
	sel.position = Vector3(0.0, 0.5, 0.6)
	sel.freeze = true
	if restoring:
		sel.set_meta(CoverSlots.RESTORING, true)
	_room.add_child(sel)
	sel.add_to_group("spawned")
	await _wait(30)
	return sel


func _ports(dev: Node, names: Array) -> Array[RcaPort]:
	var out: Array[RcaPort] = []
	for n: String in names:
		out.append(dev.get_node_or_null(n) as RcaPort)
	return out


func _filed(tv: RetroTV, dev: Node3D) -> bool:
	return (tv.panel()._connected_systems as Array).has(dev)


## The SHVC-030: its three leads come with it, its lead powers the Satellaview from its DC IN, and it passes the Super
## Famicom's picture while the console is on and the back's (a VCR's) otherwise.
func _test_selector() -> void:
	var offered := false
	for item: Dictionary in SpawnCatalog.items_for("satellaview"):
		if str(item.get("spawn", "")) == "satellaview_av_selector":
			offered = true
	_ok(offered, "selector/menu/the Satellaview's card offers the AV selector")
	var plate := _new_room()
	var sel := await _selector()
	var leads := sel.leads()
	_eq(leads.size(), 3, "selector/leads/a fresh one comes with its TV cable, its Satellaview lead and its black pin lead")
	var tv_lead: CompositeCable = null
	var sv_lead: SatellaviewAvLead = null
	var pin_lead: SatellaviewPinLead = null
	for lead: CompositeCable in leads:
		if lead is SatellaviewAvLead:
			sv_lead = lead
		elif lead is SatellaviewPinLead:
			pin_lead = lead
		else:
			tv_lead = lead
	_ok(tv_lead != null and sv_lead != null and pin_lead != null, "selector/leads/one of each")
	if tv_lead == null or sv_lead == null or pin_lead == null:
		await _clear()
		return
	# Every captive cord leaves from the model's anchor for its cable (the boots' ends, the black lead's hole), its
	# plug buried in the box and not solid. They stood a plug's length out of it, the cords starting in the air.
	var wanted := {"TvVideo": SatellaviewSelector.TV_CORD, "SatellaviewDc": SatellaviewSelector.SV_CORD,
		"PinLead": SatellaviewSelector.PIN_CORD}
	for port_name: String in wanted:
		var port := sel.get_node(port_name) as XRToolsSnapZone
		var p := port.picked_up_object as RcaPlug
		var at := sel.global_transform.affine_inverse() * (p.global_transform * p.cable_anchor) * 1000.0
		var off := at.distance_to(wanted[port_name] as Vector3)
		var solid := false
		for shape: Node in p.find_children("*", "CollisionShape3D", true, false):
			solid = solid or not (shape as CollisionShape3D).disabled
		print("[svset] %s: cord leaves at %s mm, %.1f mm from the model's anchor" % [port_name, at, off])
		_ok(off < 3.0 and not solid, "selector/leads/%s's cord leaves the box at its boot (%.1f mm off), its plug not solid"
				% [port_name, off])
	_ok(tv_lead.wire_color.is_equal_approx(SatellaviewAvLead.CORD_GRAY) and sv_lead.wire_color.is_equal_approx(
			SatellaviewAvLead.CORD_GRAY), "selector/leads/the TV cable and the twin lead are gray")
	for lead: CompositeCable in [tv_lead, sv_lead]:
		var rope := lead.get_node("VerletRope")
		_ok(int(rope.get("fray_segments_end")) == 0 and rope.get("end_node") == lead.get_node("PlugB0"),
			"selector/leads/%s leaves the box as one cable from its boot (no tails pinned side by side in it)" % lead.name)
	var pin_rope := pin_lead.get_node("VerletRope")
	_ok((pin_rope.get("rope_color") as Color).is_equal_approx(SatellaviewSelector.PIN_BLACK),
		"selector/leads/the pin lead is black")
	_eq((pin_lead.get_node("PlugA0") as RcaPlug).connector, "satellaview_bs", "selector/leads/the black lead ends in the pin")
	# Not phono plugs as well: dressed after the plugs' _ready, they stayed in the phono groups and both seated in the
	# Super Famicom's RF OUT.
	var phono := false
	for plug: RcaPlug in [sv_lead.get_node("PlugA0"), sv_lead.get_node("PlugA1"), pin_lead.get_node("PlugA0")]:
		for group: String in Connectors.groups_of(Connectors.PHONO):
			phono = phono or plug.is_in_group(group)
	_ok(not phono, "selector/leads/no plug of its leads fits a phono jack (the Super Famicom's RF OUT)")
	var far := tv_lead.get_node("PlugB0") as RcaPlug
	_ok(far.seated_port() == sel.get_node("TvVideo") and not far.enabled and not far.visible,
		"selector/leads/the TV cable's far plugs are captive in it, locked and not drawn")
	# Carried off, its leads' captive ends go with it.
	sel.global_position += Vector3(0.4, 0.3, -0.2)
	await _wait(10)
	var worst := 0.0
	for lead: CompositeCable in leads:
		for plug: Node in lead.find_children("PlugB*", "RigidBody3D", false, false):
			var p := plug as RcaPlug
			var port := p.seated_port() as Node3D
			var d := p.global_position.distance_to(port.global_position) if port != null else INF
			print("[svset] %s/%s %.1f mm from %s" % [lead.name, p.name, d * 1000.0, port.name if port else "-"])
			worst = maxf(worst, d)
	_ok(worst < 0.002, "selector/leads/moved, the captive ends stay in their sockets (worst %.1f mm)" % (worst * 1000.0))
	_eq((sv_lead.get_node("PlugA0") as RcaPlug).connector, "snes_dc_plug", "selector/leads/the lead's DC plug is the fat one")
	_eq((sv_lead.get_node("PlugA1") as RcaPlug).connector, "satellaview_bs", "selector/leads/and its pin is the BS lead's")
	# Power: the SHVC-032 in the selector, the lead into the unit.
	var unit := await _unit()
	var dc_in := unit.get_node(ExpansionPower.INLET_NAME) as DcPort
	var bs_in := unit.get_node("BsIn") as DcPort
	dc_in.pick_up_object(sv_lead.get_node("PlugA0") as RcaPlug)
	bs_in.pick_up_object(sv_lead.get_node("PlugA1") as RcaPlug)
	await _wait(4)
	_ok(not PowerInput.of(unit).is_live(), "selector/power/nothing in the selector: the Satellaview has no power")
	var brick := _brick("shvc032_ac_adapter", Vector3(0.5, 0.3, 0.5))
	await _wait(4)
	(sel.get_node("DCIn") as DcPort).pick_up_object(brick.dc_plug)
	(plate.get_node("TopPort") as PowerPort).pick_up_object(brick.wall_plug)
	await _wait(4)
	_ok(sel.powered(), "selector/power/the SHVC-032 in its DC IN: the selector has power")
	_ok(PowerInput.of(unit).is_live(), "selector/power/and its lead powers the Satellaview", PowerInput.of(unit).describe())
	_ok(PowerInput.of(unit).describe().to_lower().contains("av selector lead"), "selector/power/which says so",
		PowerInput.of(unit).describe())
	(plate.get_node("TopPort") as PowerPort).drop_object()
	await _wait(4)
	_ok(not PowerInput.of(unit).is_live(), "selector/power/the adapter out of the wall: the Satellaview has none")
	# Routing, power simulation off: the console on its front, a VCR on its back, the set on its TV cable.
	AppPrefs.power_simulation = false
	MainsPower.changed(get_tree())
	var tv := TV_SCENE.instantiate() as RetroTV
	tv.position = Vector3(0, 1, -3)
	_room.add_child(tv)
	tv.add_to_group("spawned")
	await _wait(20)
	var tv_in := _ports(tv, ["CompositePort4", "AudioLIn4", "AudioRIn4"])
	for c in 3:
		tv_in[c].pick_up_object(tv_lead.get_node("PlugA%d" % c) as RcaPlug)
		await _wait(3)
	var sfc := await _machine()
	var cable := SFC_AV_CABLE.instantiate() as Node3D
	cable.position = Vector3(0.6, 0.6, 0.6)
	_room.add_child(cable)
	cable.add_to_group("spawned")
	await _wait(20)
	(sfc.find_child("AvMultiOut", true, false) as RcaPort).pick_up_object(cable.get_node("PlugA0") as RcaPlug)
	var front := _ports(sel, ["FrontVideo", "FrontAudioL", "FrontAudioR"])
	for c in 3:
		front[c].pick_up_object(cable.get_node("PlugB%d" % c) as RcaPlug)
		await _wait(3)
	var deck := VCR_SCENE.instantiate() as VCRPlayer
	deck.position = Vector3(-0.6, 0.6, 0.6)
	deck.freeze = true
	_room.add_child(deck)
	deck.add_to_group("spawned")
	await _wait(10)
	var deck_lead := (load("res://Scenes/Objects/cables/composite_cable.tscn") as PackedScene).instantiate() as CompositeCable
	_room.add_child(deck_lead)
	deck_lead.add_to_group("spawned")
	await _wait(10)
	var deck_out := _ports(deck, ["VideoOut", "AudioLOut", "AudioROut"])
	var rear := _ports(sel, ["RearVideo", "RearAudioL", "RearAudioR"])
	for c in 3:
		deck_out[c].pick_up_object(deck_lead.get_node("PlugA%d" % c) as RcaPlug)
		rear[c].pick_up_object(deck_lead.get_node("PlugB%d" % c) as RcaPlug)
		await _wait(3)
	await _seconds(SatellaviewSelector.POLL_S * 3.0)
	_eq(sel.selected, 1, "selector/routing/the console off: it passes the back (the VCR)")
	_ok(_filed(tv, deck) and not _filed(tv, sfc), "selector/routing/and the set files the VCR")
	sfc.is_powered_on = true
	await _seconds(SatellaviewSelector.POLL_S * 3.0)
	_eq(sel.selected, 0, "selector/routing/the console on: it passes the Super Famicom")
	_ok(_filed(tv, sfc) and sfc.connected_tv == tv, "selector/routing/and the set files the console, as if cabled directly")
	_ok(AvGraph.source_of(sel.get_node("TvVideo") as RcaPort).get_device() == sfc,
		"selector/routing/AvGraph follows its TV cable back to the console's own output")
	sfc.is_powered_on = false
	await _seconds(SatellaviewSelector.POLL_S * 3.0)
	_eq(sel.selected, 1, "selector/routing/the console off again: back to the VCR")
	AppPrefs.power_simulation = true
	# A box a save restores makes no leads: the save has them.
	var restored := await _selector(true)
	_eq(restored.leads().size(), 0, "selector/restore/a restored box makes no leads of its own")
	await _clear()


## Spawned as the menu does it: put in a hand the moment it is in the room, its leads made while it is held. Carried
## off, their captive ends go with it.
func _test_held() -> void:
	_new_room()
	var hand := Node3D.new()
	hand.name = "Hand"
	_room.add_child(hand)
	hand.global_position = Vector3(0.0, 1.0, 0.3)
	var pickup := (load("res://addons/godot-xr-tools/functions/function_pickup.tscn") as PackedScene).instantiate() as XRToolsFunctionPickup
	# It holds; it reads no controller (there is none here).
	pickup.process_mode = Node.PROCESS_MODE_DISABLED
	hand.add_child(pickup)
	await _wait(2)
	var sel := SELECTOR.instantiate() as SatellaviewSelector
	_room.add_child(sel)
	sel.add_to_group("spawned")
	sel.global_position = hand.global_position
	sel.pick_up(pickup)
	await _wait(30)
	_ok(sel.is_picked_up(), "held/(the hand holds it)")
	var leads := sel.leads()
	_eq(leads.size(), 3, "held/its leads are made while it is in a hand")
	for step in 3:
		hand.global_position += Vector3(0.3, 0.1, -0.2)
		await _wait(15)
	var worst := 0.0
	var cord_worst := 0.0
	for lead: CompositeCable in leads:
		for plug: Node in lead.find_children("PlugB*", "RigidBody3D", false, false):
			var p := plug as RcaPlug
			var port := p.seated_port() as Node3D
			var d := p.global_position.distance_to(port.global_position) if port != null else INF
			var rope := lead.get("_rope") as Node
			var pts: PackedVector3Array = rope.call("get_points") if rope != null else PackedVector3Array()
			var anchor := p.global_transform * p.cable_anchor
			var cord := INF
			for q: Vector3 in pts:
				cord = minf(cord, q.distance_to(anchor))
			print("[svset] held %s/%s %.1f mm from %s; its cord's nearest point %.1f mm away (%d points)" % [lead.name, p.name, d * 1000.0, port.name if port else "-", cord * 1000.0, pts.size()])
			worst = maxf(worst, d)
			cord_worst = maxf(cord_worst, cord)
	_ok(worst < 0.002, "held/carried off, the captive ends stay in their sockets (worst %.1f mm)" % (worst * 1000.0))
	_ok(cord_worst < 0.03, "held/and their cords run into the box (worst %.1f mm)" % (cord_worst * 1000.0))
	sel.let_go(pickup, Vector3.ZERO, Vector3.ZERO)
	await _clear()


## Saved and loaded: the leads come back with their far ends in the box's hidden sockets, and go with it.
func _test_restore() -> void:
	const SLOT := "__svselector_selftest"
	get_tree().current_scene = self
	var sel := SELECTOR.instantiate() as SatellaviewSelector
	sel.position = Vector3(0.0, 0.5, 0.6)
	add_child(sel)
	sel.add_to_group("spawned")
	await _wait(30)
	sel.freeze = true
	_eq(sel.leads().size(), 3, "restore/a fresh one has its three leads")
	var sp := ScenePersistence.new("arcade")
	_ok(sp.save_slot(self, SLOT), "restore/the room saves")
	sp.clear_scene(self)
	await _wait(20)
	await sp.load_slot_async(self, SLOT)
	await _wait(40)
	var back: SatellaviewSelector = null
	var all_leads := 0
	for n in get_tree().get_nodes_in_group("spawned"):
		if n is SatellaviewSelector:
			back = n
		elif n is CompositeCable:
			all_leads += 1
	_ok(back != null, "restore/the box comes back")
	if back == null:
		return
	_eq(all_leads, 3, "restore/with three leads, no more")
	_eq(back.leads().size(), 3, "restore/all captive in it again")
	back.freeze = true
	back.global_position += Vector3(0.4, 0.3, -0.2)
	await _wait(10)
	var worst := 0.0
	for lead: CompositeCable in back.leads():
		for plug: Node in lead.find_children("PlugB*", "RigidBody3D", false, false):
			var p := plug as RcaPlug
			var port := p.seated_port() as Node3D
			var d := p.global_position.distance_to(port.global_position) if port != null else INF
			print("[svset] restored %s/%s %.1f mm from %s, visible %s" % [lead.name, p.name, d * 1000.0, port.name if port else "-", p.visible])
			worst = maxf(worst, d)
	_ok(worst < 0.002, "restore/moved, the captive ends go with it (worst %.1f mm)" % (worst * 1000.0))
	sp.clear_scene(self)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://scenes/arcade/%s.json" % SLOT))
	await _wait(5)


## The spawn menu's picture of it (MenuThumbBaker: out of every group before and after it enters) makes no leads: they
## were left in the room, falling from the menu.
func _test_picture() -> void:
	_new_room()
	var before := get_tree().get_nodes_in_group("spawned").size()
	var copy := SELECTOR.instantiate() as SatellaviewSelector
	copy.freeze = true
	_room.add_child(copy)
	for group: StringName in copy.get_groups():
		copy.remove_from_group(group)
	await _wait(10)
	var leads := 0
	for n in get_tree().get_nodes_in_group("spawned"):
		if n is CompositeCable:
			leads += 1
	_eq(leads, 0, "picture/the menu's picture of it makes no leads")
	_eq(get_tree().get_nodes_in_group("spawned").size(), before, "picture/and puts nothing in the room")
	copy.queue_free()
	await _clear()
