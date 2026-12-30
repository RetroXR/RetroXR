## Link-cable self-tests — the decisions a link lead makes, headless.
##
##     "$godot" --headless --path RetroXR res://Tests/link_tests.tscn
##
## Exits 0 when everything passes, 1 otherwise, so it can gate a commit.
##
## What is here is what can be decided without a core: which sockets will take a
## link plug, which machine a socket belongs to, and the connect/disconnect
## bookkeeping that decides whether two cores are told they share a wire. Whether
## a linked pair actually trades bytes needs two real cores and lives in the
## coordinator's own C++ tests (extensions/libretro-godot/tests/run_tests.py), which is also
## where the deadlock and determinism cases are.
##
## Two of these are the regression record for traps this feature can fall into.
## A link lead that reported itself to AvGraph would put a television in the
## business of routing serial traffic, and a cable that stayed joined after being
## carried out of the room would leave two cores waiting on each other over a
## lead that no longer exists.
extends "res://Tests/test_suite.gd"


func _ready() -> void:
	suite_tag = "link"
	get_tree().create_timer(60.0).timeout.connect(func() -> void:
		print("[link] TIMEOUT")
		get_tree().quit(1))
	_test_plug_gating()
	_test_port_pins_its_channel()
	_test_machine_lookup()
	_test_libretro_lookup()
	_test_cable_is_not_av()
	_test_netplay_cable_guard()
	await _test_disconnect_is_idempotent()
	await _test_cable_scene()
	await _test_a_cord_leaves_along_its_cord_exit()
	await _test_port_scene()
	_test_cable_is_spawnable()
	_test_link_rows_name_a_missing_bios()
	await _test_gc_gba_cable()
	await _test_lid_clears_the_socket()
	await _test_bus_head_is_the_same_on_every_peer()
	await _test_the_lead_will_seat()
	await _test_a_seated_plug_sits_outside()
	await _test_a_junction_plug_keeps_up()
	await _test_the_junction_is_a_body_between_two_cords()
	await _test_the_cords_hang_from_a_held_junction()
	await _test_a_seated_plug_does_not_shove_the_junction()
	await _test_the_junction_pose_is_saved()
	await _test_a_machine_takes_a_plug_the_same_way()
	await _test_each_end_says_what_it_is()
	await _test_every_socket_can_be_saved()
	_test_psx_plug_gating()
	_test_psx_cable_is_not_av()
	_test_psx_cable_is_spawnable()
	await _test_psx_socket_follows_the_hardware()
	await _test_psx_socket_is_in_the_panel()
	await _test_psx_lead_will_seat()
	await _test_psx_cable_joins_a_pair()
	_test_saturn_plug_gating()
	_test_saturn_cable_is_spawnable()
	await _test_saturn_socket_follows_the_hardware()
	await _test_saturn_lead_will_seat()
	await _test_saturn_cable_joins_a_pair()
	_test_jag_plug_gating()
	_test_jag_cable_is_spawnable()
	await _test_jag_socket_follows_the_hardware()
	await _test_jag_lead_will_seat()
	await _test_jag_cable_joins_a_pair()
	_test_ilink_plug_gating()
	_test_ilink_is_spawnable()
	await _test_ilink_socket_follows_the_hardware()
	await _test_ilink_hub_scene()
	await _test_ilink_bus_through_a_hub()
	await _test_ilink_hubs_chain_and_pairs_still_pair()
	await _test_console_leads_join_the_sweep()
	_test_every_lead_fits_only_its_own_machines()
	await _test_every_lead_states_its_bus()
	_test_dmg_adapter_scene()
	await _test_a_color_reaches_an_original_through_the_adapter()
	await _test_a_color_lead_goes_into_an_advance()
	_test_no_reset_path()
	_test_sockets_write_their_connector()
	await _test_a_baked_default_still_takes_its_own_plug()
	await _test_handhelds_take_their_adapter()
	_finish()


class _NetplayStub extends RefCounted:
	var covered: Array = []
	var scheduled: Array = []

	func netplay_running() -> bool:
		return true

	func netplay_covers(machine: Object) -> bool:
		return covered.has(machine)

	func is_host() -> bool:
		return true

	func netplay_schedule_link(op: int, entries: Array) -> void:
		scheduled.append({"op": op, "entries": entries.duplicate(true)})


## A link lead's row says what BIOS its console cannot start without, as a
## unit's row does: the Lynx's lynxboot.img is REQUIRED, and the ComLynx row must
## name it while it is gone and say nothing once it is there. Driven on the REAL
## mednafen_lynx system folder: a player's dump is renamed aside and put back.
## Gambatte's boot ROMs are optional, so a Game Boy's lead never carries a line.
func _test_link_rows_name_a_missing_bios() -> void:
	var core := "mednafen_lynx"
	if FirmwareRequirements.for_core(core).is_empty():
		_ok(false, "bios_note/mednafen_lynx's .info declares its firmware")
		return
	var dest := FirmwareRequirements.destination(core, "lynxboot.img")
	var aside := dest + ".link_tests_backup"
	if FileAccess.file_exists(aside) and not FileAccess.file_exists(dest):
		DirAccess.rename_absolute(aside, dest)
		print("[link] bios_note/ restored lynxboot.img left aside by an earlier run")
	var real := FileAccess.file_exists(dest)
	if real:
		DirAccess.rename_absolute(dest, aside)
	var refresh := func() -> void:
		FirmwareState.shared().evaluate(core, FirmwareRequirements.for_core(core))

	refresh.call()
	_ok(SpawnCatalog.link_bios_note("atarilynx", core) == "BIOS missing: lynxboot.img",
		"bios_note/ with no Lynx BIOS the ComLynx row names lynxboot.img (%s)"
			% SpawnCatalog.link_bios_note("atarilynx", core))
	var card_note := SpawnCatalog.link_bios_note("atarilynx")
	var row_note := "<no row>"
	for item: Dictionary in SpawnCatalog.items_for("atarilynx"):
		if str(item.get("spawn", "")) == "comlynx_cable":
			row_note = str(item.get("missing", ""))
	_ok(row_note == card_note, "bios_note/ the card's ComLynx row carries that note (%s)" % row_note)

	DirAccess.make_dir_recursive_absolute(dest.get_base_dir())
	var f := FileAccess.open(dest, FileAccess.WRITE)
	f.store_buffer(PackedByteArray([0]))
	f.close()
	refresh.call()
	_ok(SpawnCatalog.link_bios_note("atarilynx", core).is_empty(),
		"bios_note/ with the file there the row says nothing")
	_ok(SpawnCatalog.link_bios_note("gb", "gambatte").is_empty(),
		"bios_note/ an optional boot ROM never marks a Game Boy lead")

	DirAccess.remove_absolute(dest)
	if real:
		DirAccess.rename_absolute(aside, dest)
	refresh.call()
	_ok(FileAccess.file_exists(dest) == real, "bios_note/ the player's Lynx BIOS is as it was")


func _test_netplay_cable_guard() -> void:
	var a := Node.new()
	var b := Node.new()
	var outside := Node.new()
	var manager := _NetplayStub.new()
	manager.covered = [a, b]
	var cable := CompositeCable.new()
	cable.netplay_manager_override = manager
	var bus: Array = [{"machine": a, "port": 0}, {"machine": b, "port": 0}]
	_ok(cable.netplay_took_bus(bus, []), "netplay/a covered join is claimed")
	_eq(manager.scheduled.size(), 1, "netplay/and scheduled once")
	_ok(cable.netplay_took_bus(bus, []),
		"netplay/re-resolving the same seated lead does not schedule twice")
	_eq(manager.scheduled.size(), 1, "netplay/the duplicate join was coalesced")
	_ok(cable.netplay_took_bus([], []), "netplay/a pull before the join lands is still claimed")
	_eq(manager.scheduled.size(), 2, "netplay/and schedules the inverse operation")
	if manager.scheduled.size() >= 2:
		_eq(manager.scheduled[1]["op"], 0, "netplay/the inverse is a pull")

	manager.scheduled.clear()
	var partial: Array = [{"machine": a, "port": 0}, {"machine": outside, "port": 0}]
	_ok(cable.netplay_took_bus(partial, []),
		"netplay/a cable crossing the session boundary is claimed and refused")
	_eq(manager.scheduled.size(), 0, "netplay/so no local or scheduled partial bus is made")
	a.free()
	b.free()
	outside.free()
	cable.free()


# -- The console-to-handheld lead --------------------------------------------
# The only asymmetric cable in the room, and every one of these is about that
# asymmetry: two ends that fit different sockets, joining two machines that are
# not peers, over a protocol neither of the handheld leads speaks.

func _test_gc_gba_cable() -> void:
	var scene := load("res://Scenes/Objects/cables/gc_gba_cable.tscn") as PackedScene
	_ok(scene != null, "the lead has a scene")
	if scene == null:
		return
	var lead := scene.instantiate() as GcGbaCable
	_ok(lead != null, "and it is a GcGbaCable")
	if lead == null:
		return
	add_child(lead)
	await get_tree().process_frame

	var gc_end := lead.get_node_or_null("PlugA0") as GcLinkPlug
	var gba_end := lead.get_node_or_null("PlugB0") as LinkPlug
	_ok(gc_end != null, "one end is a GameCube plug")
	_ok(gba_end != null, "the other is a handheld plug")
	if gc_end == null or gba_end == null:
		lead.queue_free()
		return

	# The whole point of the two ends being different. A console socket filters
	# on "controller_plug" and a GBA's EXT port on "agb_link_plug", and neither
	# end answers to both, so neither can be pushed into the wrong machine.
	_ok(gc_end.is_in_group("controller_plug"), "the console end answers a controller socket")
	_ok(gc_end.connector != gba_end.connector, "and is not a handheld plug")
	_ok(gba_end.is_in_group("agb_link_plug"), "the handheld end answers a GBA's EXT port")
	_ok(not gba_end.is_in_group("link_plug"), "and not a Color's, which its key keeps it out of")
	_ok(not gba_end.is_in_group("controller_plug"), "and is not a controller plug")

	# Which console's ports will take it. A GameCube lead is not a Wii lead, and
	# the socket says so before anything electrical is decided.
	_eq(gc_end.connector, Connectors.controller_port_of("gc"), "the console end fits a GameCube")

	# Seating it announces a handheld to the core, the same way any pad announces
	# itself: there is no separate step and nothing else to configure.
	_eq(gc_end.device_type, (7 << 8) | 0, "and announces a Game Boy Advance")

	# It carries neither picture nor sound, so AvGraph must walk straight past it.
	_ok(lead.links().is_empty(), "the lead is not an A/V cable")

	# Nothing is seated, so it is joined to nothing and says so without faulting.
	lead._resolve()
	_ok(lead.linked_machines().is_empty() and lead.held_machines().is_empty(),
		"an unseated lead joins nothing")

	lead.queue_free()
	await get_tree().process_frame


## Every lead that can put two cores on a wire has to be able to SAY so.
##
## Netplay asks each lead what bus it makes, because a cabled pair is one
## session over two machines that every peer replicates — a link cable never
## crosses the network. A lead that cannot answer is a lead the session cannot
## put in a group, and the far machine is then ungated on the host and not
## running at all on a client, whose core then sits on a bus whose other end
## never publishes.
##
## This is here rather than in netplay_tests because it is a fact about the
## LEADS. It is also the case that would have caught the GameCube lead being
## left out: it was the one whose wide end sits in a controller socket, so a
## search from the machine's own link ports could never have found it, and
## nothing said so out loud.
func _test_every_lead_states_its_bus() -> void:
	var leads := {
		"res://Scenes/Objects/cables/link_cable.tscn": "the handheld lead",
		"res://Scenes/Objects/cables/gc_gba_cable.tscn": "the GameCube lead",
		"res://Scenes/Objects/cables/psx_link_cable.tscn": "the PlayStation lead",
		"res://Scenes/Objects/cables/ilink_cable.tscn": "the i.LINK lead",
		"res://Scenes/Objects/cables/gb_link_adapter.tscn": "the Game Boy link adapter",
	}
	for path: String in leads:
		var scene := load(path) as PackedScene
		_ok(scene != null, "%s has a scene" % leads[path])
		if scene == null:
			continue
		var lead := scene.instantiate()
		add_child(lead)
		await get_tree().process_frame
		_ok(lead.has_method("linked_machines"), "%s can state its bus" % leads[path])
		_ok(lead.has_method("held_machines"), "%s can name what it holds" % leads[path])
		# RetroSystem rejoins a bus after restarting a core, and it finds the
		# method by NAME — so a lead that does not answer to it is skipped in
		# silence, and its pair keeps a bus pointing at Libretro nodes
		# StopContent already removed from LinkCoordinator. All three must
		# answer, which is why rejoin() sits on CompositeCable and not on the
		# one subclass that happened to need it first.
		_ok(lead.has_method("rejoin"), "%s can be rejoined after a core restart"
			% leads[path])
		if lead.has_method("linked_machines"):
			# Seated in nothing, so it joins nothing — and must say that rather
			# than fault, because _resolve asks before anything is plugged in.
			_ok((lead.linked_machines() as Array).is_empty(),
				"%s joins nothing while unseated" % leads[path])
			_ok((lead.held_machines() as Array).is_empty(),
				"%s holds nothing while unseated" % leads[path])
		# And it must defer to a session the same way, which with no session
		# running means taking the decision itself.
		_ok(not lead.netplay_took_bus([], []), "%s acts alone when no game is running" % leads[path])
		lead.queue_free()
		await get_tree().process_frame

	# The above can only tell that a METHOD is there, and CompositeCable now
	# supplies an empty default for both — so a lead that lost its override
	# would sail through it. What cannot be faked is a lead that has actually
	# joined a pair naming them, which is also the harder half: a pull has to
	# name machines the walk can no longer reach.
	await _joined_lead_names_its_pair()


func _joined_lead_names_its_pair() -> void:
	var m1 := _StubMachine.new()
	var m2 := _StubMachine.new()
	add_child(m1)
	add_child(m2)
	m1.libretro = Libretro.new()
	m2.libretro = Libretro.new()
	m1.add_child(m1.libretro)
	m2.add_child(m2.libretro)

	var psx := PsxLinkCable.new()
	add_child(psx)
	psx._join({"libretro": m1.libretro, "machine": m1, "port": 0},
		{"libretro": m2.libretro, "machine": m2, "port": 0})
	var psx_held: Array = psx.held_machines()
	_eq(psx_held.size(), 2, "a joined PlayStation lead names two machines")
	if psx_held.size() == 2:
		_ok(psx_held[0]["machine"] == m1 and psx_held[1]["machine"] == m2,
			"and they are the two it joined")
	psx._disconnect()
	_eq((psx.held_machines() as Array).size(), 0, "a parted PlayStation lead names none")

	var gc := GcGbaCable.new()
	add_child(gc)
	# Console first, the end handed to LinkConnect — the same rule the handheld
	# lead follows for its purple end.
	gc._join({"libretro": m1.libretro, "machine": m1, "port": 2}, m2.libretro)
	var gc_held: Array = gc.held_machines()
	_eq(gc_held.size(), 2, "a joined GameCube lead names two machines")
	if gc_held.size() == 2:
		_ok(gc_held[0]["machine"] == m1, "console first")
		_ok(gc_held[1]["machine"] == m2, "then the handheld")
		_eq(int(gc_held[0]["port"]), 2, "the console keeps its own port number")
		_eq(int(gc_held[1]["port"]),
			GcGbaCable.GBA_JOY_PORT, "and the handheld its GameCube conversation")
	gc._disconnect()
	_eq((gc.held_machines() as Array).size(), 0, "a parted GameCube lead names none")

	var handheld := LinkCable.new()
	add_child(handheld)
	handheld._join([{"libretro": m1.libretro, "machine": m1, "port": 0},
		{"libretro": m2.libretro, "machine": m2, "port": 0}])
	var hh_held: Array = handheld.held_machines()
	_eq(hh_held.size(), 2, "a joined handheld lead names two machines")
	if hh_held.size() == 2:
		_ok(hh_held[0]["machine"] == m1 and hh_held[1]["machine"] == m2,
			"and they are the two it joined")
	handheld._disconnect()
	_eq((handheld.held_machines() as Array).size(), 0, "a parted handheld lead names none")

	psx.queue_free()
	gc.queue_free()
	handheld.queue_free()
	m1.queue_free()
	m2.queue_free()
	await get_tree().process_frame


## A socket in the tree, so _ready has run. Caller frees it.
func _port() -> LinkPort:
	var p := LinkPort.new()
	add_child(p)
	return p


# ── The gate ────────────────────────────────────────────────────────────────
# `connector` is the whole of what stops a lead going somewhere it could not go
# on real hardware, and it only works if both halves agree.

func _test_plug_gating() -> void:
	var port := _port()
	var plug := LinkPlug.new()
	add_child(plug)

	_eq(port.connector, plug.connector, "port and plug name the same group")
	_eq(port.connector, "link_plug", "the group is link_plug")

	# A link lead must not fit an A/V socket, and a phono cord must not fit this
	# one. Asserted against the real classes rather than string literals, so
	# renaming a group cannot quietly open the gate.
	var rca := RcaPort.new()
	add_child(rca)
	_ok(port.connector != rca.connector, "a link socket does not take a phono plug")

	var trs := TrsPort.new()
	add_child(trs)
	_ok(port.connector != trs.connector, "a link socket does not take a stereo plug")

	# The gate is enforced through the snap zone, so the requirement has to have
	# actually been applied and not just be available to read.
	_eq(port.snap_require, port.connector, "the socket requires that group to snap")

	port.queue_free()
	plug.queue_free()
	rca.queue_free()
	trs.queue_free()


func _test_port_pins_its_channel() -> void:
	var port := _port()
	# A link port used to inherit these from RcaPort and pin them. It is a plain
	# Port now (a link lead carries neither picture nor sound), so there is no
	# channel or jack for a scene to set wrong, and the A/V sweeps over RcaPort.GROUP
	# never visit it.
	_ok(not ("channel" in port), "a link port has no A/V channel to pin")
	_ok(not ("show_jack" in port), "and no jack visual to switch off")
	_ok(not port.is_in_group(RcaPort.GROUP), "and the A/V sweeps do not visit it")
	port.queue_free()


# ── Finding the machine ─────────────────────────────────────────────────────

func _test_machine_lookup() -> void:
	var loose := _port()
	_eq(loose.get_machine(), null, "a socket owned by nobody has no machine")
	loose.queue_free()

	var machine := _StubMachine.new()
	add_child(machine)
	var shell := Node3D.new()
	machine.add_child(shell)          # a socket may sit any depth inside a machine
	var port := LinkPort.new()
	shell.add_child(port)

	_eq(port.get_machine(), machine, "a socket finds the machine that owns it")
	machine.queue_free()


func _test_libretro_lookup() -> void:
	var machine := _StubMachine.new()
	add_child(machine)
	var port := LinkPort.new()
	machine.add_child(port)

	# A cable seated into a console that has not been switched on is ordinary,
	# not an error: the link should simply come up when it is powered.
	_eq(port.get_libretro(), null, "an unpowered machine yields no core")
	machine.queue_free()


# ── Not an A/V lead ─────────────────────────────────────────────────────────

func _test_cable_is_not_av() -> void:
	var cable := LinkCable.new()
	add_child(cable)
	# AvGraph duck-types on links(), so an empty list is how a lead says "not
	# mine". A link cable reporting itself here would drag televisions into
	# routing serial traffic.
	_eq(cable.links().size(), 0, "a link cable reports no A/V links")
	cable.queue_free()


# ── Coming apart ────────────────────────────────────────────────────────────

func _test_disconnect_is_idempotent() -> void:
	var cable := LinkCable.new()
	add_child(cable)

	# Never joined, so there is nothing to undo. This runs on every unseated
	# resolve and on the way out of the tree, so it has to be safe to call at any
	# time and any number of times.
	cable._disconnect()
	cable._disconnect()
	_eq(cable._linked.size(), 0, "a cable that was never joined records no link")

	# Neither machine is running, and the cable joins them anyway. That is the
	# behaviour a cable has: seating one into a console that is switched off is
	# an ordinary thing to do, and the link comes alive when both cores attach
	# their serial hardware. Refusing here would mean a player had to power both
	# handhelds before plugging them together, which no cable has ever required.
	var m1 := _StubMachine.new()
	var m2 := _StubMachine.new()
	add_child(m1)
	add_child(m2)
	m1.libretro = Libretro.new()
	m2.libretro = Libretro.new()
	m1.add_child(m1.libretro)
	m2.add_child(m2.libretro)
	var p1 := LinkPort.new()
	var p2 := LinkPort.new()
	m1.add_child(p1)
	m2.add_child(p2)

	var g2: Array[Dictionary] = [
		{"libretro": m1.libretro, "port": 0},
		{"libretro": m2.libretro, "port": 0},
	]
	cable._join(g2)
	_eq(cable._linked.size(), 2, "two idle machines are still cabled together")

	# Re-stating the same set changes nothing, which matters because every cable
	# in a chain resolves whenever any plug in it moves.
	cable._join(g2)
	_eq(cable._linked.size(), 2, "re-stating the same group is a no-op")
	cable._disconnect()

	# The guard against a machine cabled to itself, which the room can present as
	# two sockets on one handheld.
	cable._join([
		{"libretro": m1.libretro, "port": 0},
		{"libretro": m1.libretro, "port": 0},
	] as Array[Dictionary])
	_eq(cable._linked.size(), 0, "a machine cabled to itself is not recorded")

	# Disconnect has to survive the ends being gone. A machine can be carried out
	# of the room, or the room torn down, between joining and pulling.
	cable._linked = [
		{"libretro": m1.libretro, "port": 0},
		{"libretro": m2.libretro, "port": 0},
	]
	m2.libretro.free()
	cable._disconnect()
	_eq(cable._linked.size(), 0, "disconnect clears even when an end is gone")

	m1.queue_free()
	m2.queue_free()
	cable.queue_free()
	await get_tree().process_frame


# ── The scenes ──────────────────────────────────────────────────────────────
# Importing a scene proves it parses. Only building one proves the scripts and
# node types actually fit together.

const CABLE_SCENE := "res://Scenes/Objects/cables/link_cable.tscn"
const PORT_SCENE := "res://Scenes/Objects/cables/link_port.tscn"


func _test_cable_scene() -> void:
	var packed: PackedScene = load(CABLE_SCENE)
	_ok(packed != null, "the cable scene loads")
	if packed == null:
		return
	var cable := packed.instantiate() as LinkCable
	_ok(cable != null, "it builds as a LinkCable")
	if cable == null:
		return
	add_child(cable)

	var a := cable.get_node_or_null("PlugA0") as LinkPlug
	var b := cable.get_node_or_null("PlugB0") as LinkPlug
	_ok(a != null and b != null, "both ends are link plugs")
	if a == null or b == null:
		cable.queue_free()
		return

	# One cord, so CompositeCable takes its single-rope path. A miscount here
	# would send it down the ribbon path looking for a breakout that does not
	# exist.
	_eq(cable.cord_count(), 1, "it is a one-cord lead")
	_ok(cable.get_node_or_null("VerletRope") != null, "it has a rope")

	# Both ends answer to the group their sockets require, which is the whole of
	# what decides where this lead will go.
	_ok(a.is_in_group("agb_link_plug"), "end A is in the GBA link group")
	_ok(b.is_in_group("agb_link_plug"), "end B is in the GBA link group")
	_ok(not a.is_in_group("link_plug") and not b.is_in_group("link_plug"),
		"and neither goes into a Color's socket")

	# The trap the two-mesh split exists for. RcaPlug derives the cord's exit from
	# PlugTip's AABB alone, so folding the keyed nose into that mesh would drag
	# the anchor forward of the mating face and run the tail out through the
	# barrel. The shell is 20 mm deep behind an origin that sits on that face, so
	# the cord has to leave 20 mm back.
	_ok(absf(a.cable_anchor.z - -0.02) < 0.0005,
		"the cord leaves the back of the shell", "anchor z = %f" % a.cable_anchor.z)
	_ok(absf(a.cable_anchor.x) < 0.0005 and absf(a.cable_anchor.y) < 0.0005, "and on the axis")

	# The two ends are not interchangeable and the shells have to say so. End A is
	# always handed to LinkConnect first, so its machine owns the clock, and on
	# the real cable that end is purple against a grey secondary. CompositeCable
	# would repaint both from the cord palette, which is why LinkCable overrides
	# _tint_plug — drop that override and this goes red rather than silently
	# turning a two-tone lead into one colour.
	var ma := (a.get_node("PlugTip") as MeshInstance3D).get_surface_override_material(0) as StandardMaterial3D
	var mb := (b.get_node("PlugTip") as MeshInstance3D).get_surface_override_material(0) as StandardMaterial3D
	_ok(ma != null and mb != null, "both shells are painted")
	if ma != null and mb != null:
		_ok(ma.albedo_color != mb.albedo_color,
			"the two ends are different colours", "both %s" % str(ma.albedo_color))
		# The master end is the purple one, so it has to be the bluer of the two.
		_ok(ma.albedo_color.b > ma.albedo_color.r + 0.1,
			"end A is the purple shell", "A = %s" % str(ma.albedo_color))
		_ok(absf(mb.albedo_color.b - mb.albedo_color.r) < 0.06,
			"end B is the grey shell", "B = %s" % str(mb.albedo_color))

	# The junction, which is what makes a third and fourth player possible. A
	# socket that looked real and refused a plug would be worse than none, so it
	# is a full LinkPort and has to answer as one.
	var j := cable.junction_port()
	_ok(j != null, "the lead carries a junction")
	if j != null:
		_eq(j.snap_require, "agb_link_plug", "it takes the same plugs a GBA does")
		# The two kinds of socket have to be told apart during the chain walk:
		# a machine port answers get_machine, a junction answers get_cable.
		_eq(j.get_machine(), null, "it belongs to no machine")
		_eq(j.get_cable(), cable, "it belongs to this cable")

	cable.queue_free()
	await get_tree().process_frame


## A lead's cord leaves each plug the way that plug's CordExit points (its -Z), not
## always out of the plug's back: the WonderSwan lead's plug is right-angled, its
## cord coming out of the strain relief SIDEWAYS, and the mod says so by turning
## the marker. The game read the marker's position and threw its turn away, so the
## cord left the relief's tip at a right angle to it. Asserted by SIGN both ways: a
## plug with no turned marker keeps -Z, a marker turned R_y(+90) sends it along -X.
func _test_a_cord_leaves_along_its_cord_exit() -> void:
	# The Color's lead is one cord plug to plug (CompositeCable's path, and the
	# WonderSwan lead's, which inherits it); the Advance's is two cords off a block
	# (LinkCable._wire_cord). Both must honour the marker.
	for scene_path: String in [GBC_CABLE_SCENE, CABLE_SCENE]:
		await _cord_exit_case(scene_path)


func _cord_exit_case(scene_path: String) -> void:
	var tag := scene_path.get_file().get_basename()
	var packed: PackedScene = load(scene_path)
	_ok(packed != null, "exit/ %s loads" % tag)
	if packed == null:
		return
	var cable := packed.instantiate() as LinkCable
	var turned := cable.get_node_or_null("PlugA0") as RcaPlug
	var plain := cable.get_node_or_null("PlugB0") as RcaPlug
	_ok(turned != null and plain != null, "exit/ %s: both ends are there" % tag)
	if turned == null or plain == null:
		cable.free()
		return
	var old := turned.get_node_or_null(PlugExit.MARKER)
	if old != null:
		turned.remove_child(old)
		old.free()
	var marker := Node3D.new()
	marker.name = PlugExit.MARKER
	# R_y(+90): the marker's -Z is the plug's -X.
	marker.transform = Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0.004, 0.0, -0.03))
	turned.add_child(marker)
	add_child(cable)
	await get_tree().physics_frame
	await get_tree().physics_frame

	_ok(turned.cable_exit_axis.x < -0.9, "exit/ %s: the turned plug says its cord leaves along -X (%s)" % [tag, turned.cable_exit_axis])
	_ok(plain.cable_exit_axis.z < -0.9, "exit/ %s: a plug with no turned marker keeps -Z (%s)" % [tag, plain.cable_exit_axis])
	var seen := 0
	for child in cable.get_children():
		var rope := child as VerletRope
		if rope == null:
			continue
		for end: String in ["start", "end"]:
			var node: Variant = rope.get(end + "_node")
			var way: Vector3 = rope.get(end + "_exit_axis")
			var at: Vector3 = rope.get(end + "_anchor_offset")
			if node == turned:
				seen += 1
				_ok(way.x < -0.9 and absf(way.z) < 0.1,
					"exit/ %s: the rope leaves the turned plug along -X (%s)" % [tag, way])
				_ok(at.is_equal_approx(marker.transform.origin),
					"exit/ %s: from the marker's point (%s)" % [tag, at])
			elif node == plain:
				seen += 1
				_ok(way.z < -0.9, "exit/ %s: the rope leaves the straight plug along -Z (%s)" % [tag, way])
	_eq(seen, 2, "exit/ %s: each plug has its cord" % tag)
	cable.queue_free()
	await get_tree().process_frame


func _test_port_scene() -> void:
	var packed: PackedScene = load(PORT_SCENE)
	_ok(packed != null, "the port scene loads")
	if packed == null:
		return
	var port := packed.instantiate() as LinkPort
	_ok(port != null, "it builds as a LinkPort")
	if port == null:
		return
	add_child(port)

	# The gate, as the socket actually enforces it rather than as the class
	# merely reports it.
	_eq(port.snap_require, "link_plug", "it requires a link plug")

	# Named LinkJack rather than RcaJack, as it was when the channel tinting was
	# inherited; it still says which jack is the link's own.
	_ok(port.get_node_or_null("RcaJack") == null, "its jack is no RcaJack")
	_ok(port.get_node_or_null("LinkJack") != null, "but it has one")

	# A Port beside RcaPort, not one of them: a plug finds it, the A/V graph
	# does not, and its seating line names its plug rather than a channel.
	_ok(not ((port as Object) is RcaPort), "it is not an A/V socket")
	_ok(port.is_in_group(Port.ANY_GROUP), "a plug can find it among every socket")
	_ok(not port.is_in_group(RcaPort.GROUP), "the A/V sweeps never visit it")
	_eq(port.port_label(), "a Game Boy Color link plug", "its seating line names its plug, not VIDEO")

	port.queue_free()
	await get_tree().process_frame


# ── Reachable from the room ─────────────────────────────────────────────────

func _test_cable_is_spawnable() -> void:
	# The lead existed for a while as a scene nobody could get hold of: built,
	# tested, rendered, and offered by no menu. A cable that cannot be spawned is
	# not a feature, so this asserts the catalogue actually lists it.
	var items: Array = SpawnCatalog.items_for("gba")
	var found: Dictionary = {}
	for item: Dictionary in items:
		if str(item.get("spawn", "")) == "link_cable":
			found = item
			break
	_ok(not found.is_empty(), "it is offered under the Game Boy Advance",
		"%d items, none of them the link cable" % items.size())
	if not found.is_empty():
		_ok(not str(found.get("label", "")).is_empty(), "and it is labelled")

	# Offered only where there is a socket to put it in. A console with no EXT
	# port listing a link lead would be an invitation to nothing.
	var console: Array = SpawnCatalog.items_for("psx")
	var stray := false
	for item: Dictionary in console:
		if str(item.get("spawn", "")) == "link_cable":
			stray = true
	_ok(not stray, "and not offered where nothing takes it")


## A machine that answers the question LinkPort walks for, without being one.
class _StubMachine extends Node3D:
	var libretro: Libretro = null

	func get_libretro_node() -> Libretro:
		return libretro


# -- The clamshell over its own socket ----------------------------------------
# A Game Boy Advance SP hinges at the same edge its EXT socket sits on, so the
# lid and the lead are competing for one strip of plastic. Get the pivot or the
# open stop wrong and the lid closes on a plugged-in cable, which is a thing no
# real machine does and a thing the room cannot recover from: the plug is held
# by a snap zone and the lid is driven by a hand, so they simply interpenetrate.
#
# This walks the hinge across its whole travel with a lead seated and measures
# the gap, rather than trusting a render. Two more cases hold the geometry that
# makes the gap possible in the first place: a barrel narrow enough to leave the
# socket outboard of it, and a pivot high enough that the lid swings above the
# deck instead of through it.

const SP_SCENE := "res://Scenes/Objects/system_models/game_boy_advance_sp_primitive.tscn"
const GC_GBA_SCENE := "res://Scenes/Objects/cables/gc_gba_cable.tscn"


func _test_lid_clears_the_socket() -> void:
	var sp: Node3D = load(SP_SCENE).instantiate()
	add_child(sp)
	# Both leads, because either fits that socket and the lid has to clear the
	# fatter of them. They are not the same shell: one carries a metal shroud.
	var leads: Array[Node3D] = []
	for path: String in [GC_GBA_SCENE, CABLE_SCENE]:
		var l: Node3D = load(path).instantiate()
		add_child(l)
		leads.append(l)
	await get_tree().process_frame

	var port := sp.get_node_or_null("LinkPort") as Node3D
	var lid := sp.get_node_or_null("LidPivot/Lid") as MeshInstance3D
	var barrel := sp.get_node_or_null("HingeBarrel") as MeshInstance3D
	var body := sp.get_node_or_null("HandheldBody") as MeshInstance3D
	_ok(port != null and lid != null and barrel != null and body != null,
		"the SP has a socket, a lid, a barrel and a body")
	if port == null or lid == null or barrel == null or body == null:
		sp.queue_free()
		for l: Node3D in leads:
			l.queue_free()
		return

	# Seated, which for this purpose is the plug sitting at the socket's own
	# transform. That is what the snap zone does to it, and the shell is the part
	# that can be hit: the cord is a rope and will simply drape aside.
	# Measured against the SHELL, which is what a player watches the lid meet.
	# The collision box is deliberately deeper than the shell so a hand can find
	# it, and it reaches back inside the machine where the lid is entitled to be.
	var shells: Array[MeshInstance3D] = []
	for l: Node3D in leads:
		var plug := l.get_node_or_null("PlugB0") as RigidBody3D
		if plug == null:
			continue
		plug.freeze = true
		# The same move the snap zone makes, not the socket's bare transform. A
		# zone lands the object's GRAB POINT on itself, and this plug's grab
		# point is turned about X, so seating it on the socket transform alone
		# puts the shell inside the machine and the cord out through the screen.
		# That is a plug nothing could clash with, which would make this whole
		# case pass for free.
		var gp := plug.get_node_or_null("SnapGrabPoint") as Node3D
		plug.global_transform = port.global_transform * (gp.transform.affine_inverse() if gp != null else Transform3D())
		for child in plug.get_children():
			var mi := child as MeshInstance3D
			if mi != null and mi.mesh != null:
				shells.append(mi)
	_ok(shells.size() >= 4,
		"both leads have a shell to measure", "%d meshes over %d leads" % [shells.size(), leads.size()])
	var lid_box := (lid.mesh as BoxMesh).size

	# Every degree of the travel, because the clash does not have to be at either
	# end: a lid that clears when shut and clears at the stop can still sweep
	# through the plug on the way past.
	var worst := INF
	var worst_at := -1.0
	for step in range(0, 181):
		var open_deg := float(step)
		sp.set_lid_angle_deg(open_deg)
		# Read back rather than trusting the request: the hinge owns the limits
		# and clamps, so the angles actually reachable are the ones to test.
		var reached: float = sp.get_lid_angle_deg()
		for mi: MeshInstance3D in shells:
			var box := mi.mesh.get_aabb()
			var t := mi.global_transform.translated_local(box.get_center())
			var gap := _obb_gap(lid.global_transform, lid_box, t, box.size)
			if gap < worst:
				worst = gap
				worst_at = reached
	print("[link] lid clearance over a seated lead: %.2f mm, closest at %.0f degrees open"
		% [worst * 1000.0, worst_at])
	_ok(worst > 0.0,
		"the lid never touches a seated lead", "closest %.1f mm at %.0f degrees open" % [worst * 1000.0, worst_at])

	# And with room to spare, because a hand-driven lid overshoots and a snapped
	# plug wobbles in its zone. A hair's clearance reads as a clash on a headset.
	_ok(worst > 0.001,
		"and clears it by more than a millimetre", "closest %.1f mm" % (worst * 1000.0))

	# The socket is outboard of the barrel. This is the whole reason the barrel
	# was narrowed: on the real machine the hinge takes the middle of that edge
	# and the sockets live either side of it.
	var barrel_half: float = absf((barrel.mesh as CylinderMesh).height) * 0.5
	var port_x: float = absf(port.position.x)
	var plug_half := 0.0
	for mi: MeshInstance3D in shells:
		plug_half = maxf(plug_half, mi.mesh.get_aabb().size.x * 0.5)
	_ok(port_x - plug_half > barrel_half,
		"the socket sits outboard of the hinge barrel", "socket edge %.1f mm, barrel end %.1f mm" % [(port_x - plug_half) * 1000.0, barrel_half * 1000.0])
	_ok(barrel_half * 2.0 < (body.mesh as BoxMesh).size.x,
		"and the barrel is narrower than the machine")

	# The pivot stands proud of the deck. A hinge buried in the top face turns the
	# lid about a line inside the shell, which is what put it through its own back
	# edge, and it is also just visibly wrong: a real SP's hinge is a raised boss.
	var deck_y: float = (body.mesh as BoxMesh).size.y * 0.5
	_ok(barrel.position.y + barrel_half * 0.0 > deck_y,
		"the hinge stands proud of the deck", "barrel axis at %.1f mm, deck at %.1f mm" % [barrel.position.y * 1000.0, deck_y * 1000.0])
	var pivot := sp.get_node_or_null("LidPivot") as Node3D
	_ok(pivot != null and pivot.position.distance_to(barrel.position) < 0.0005,
		"and the lid turns about the barrel, not beside it")

	# Shut still means shut. Raising the pivot moves every child of it, so the
	# compensating drop is what keeps a closed lid lying on the body rather than
	# floating above it.
	sp.set_lid_angle_deg(0.0)
	var shut_y: float = lid.global_position.y
	var want_y: float = deck_y + lid_box.y * 0.5
	_ok(absf(shut_y - want_y) < 0.0005,
		"a shut lid lies flush on the body", "lid centre at %.1f mm, flush would be %.1f mm" % [shut_y * 1000.0, want_y * 1000.0])

	sp.queue_free()
	for l: Node3D in leads:
		l.queue_free()
	await get_tree().process_frame


## Separating-axis gap between two boxes, in metres. Positive is the width of the
## smallest gap found along any separating axis, which is a lower bound on the
## real distance; zero or less means they overlap. A lower bound is the safe side
## of the question being asked here.
func _obb_gap(ta: Transform3D, sa: Vector3, tb: Transform3D, sb: Vector3) -> float:
	var ax: Array[Vector3] = [ta.basis.x.normalized(), ta.basis.y.normalized(), ta.basis.z.normalized()]
	var bx: Array[Vector3] = [tb.basis.x.normalized(), tb.basis.y.normalized(), tb.basis.z.normalized()]
	var ea := sa * 0.5
	var eb := sb * 0.5
	var axes: Array[Vector3] = [ax[0], ax[1], ax[2], bx[0], bx[1], bx[2]]
	for u: Vector3 in ax:
		for v: Vector3 in bx:
			var c := u.cross(v)
			# Parallel edges give a degenerate axis. The face normals already
			# cover that case, so dropping it loses nothing.
			if c.length_squared() > 1e-12:
				axes.append(c.normalized())
	var d := tb.origin - ta.origin
	var best := -INF
	for axis: Vector3 in axes:
		var ra: float = absf(ax[0].dot(axis)) * ea.x + absf(ax[1].dot(axis)) * ea.y + absf(ax[2].dot(axis)) * ea.z
		var rb: float = absf(bx[0].dot(axis)) * eb.x + absf(bx[1].dot(axis)) * eb.y + absf(bx[2].dot(axis)) * eb.z
		best = maxf(best, absf(d.dot(axis)) - (ra + rb))
	return best


# -- Who joins the bus, seen from two headsets --------------------------------
# Every lead on a wire walks to the same machines, so exactly one of them has to
# perform the join, and the one that does decides which machine takes bus index
# zero, which is to say who is player one. Under replication both peers run both
# cores and must reach the same answer from the same room.
#
# The tie-break used to be the lowest instance id. That is a per-process
# allocation: the same two leads can come out in either order on two headsets, so
# the two peers could seat the machines differently and diverge from frame one,
# with no message on the wire to disagree about. This asserts the key that
# replaced it does not move with allocation order.

func _test_bus_head_is_the_same_on_every_peer() -> void:
	var first: LinkCable = load(CABLE_SCENE).instantiate()
	var second: LinkCable = load(CABLE_SCENE).instantiate()
	add_child(first)
	add_child(second)
	first.name = "LeadOne"
	second.name = "LeadTwo"
	await get_tree().process_frame

	_ok(first.get_instance_id() < second.get_instance_id(),
		"allocation order is what it looks like")

	var wire: Array[Node3D] = [first, second]
	# Numbered against the allocation order on purpose. A head picked by instance
	# id answers "first" here and a head picked by the minted id answers "second",
	# so this case cannot pass by accident.
	first.set_meta("net_id", 7)
	second.set_meta("net_id", 3)
	_ok(first._bus_head(wire) == second,
		"the head follows the minted id, not the allocation order")

	# And the other way about, so the case is not just reading a fixed answer.
	first.set_meta("net_id", 2)
	second.set_meta("net_id", 9)
	_ok(first._bus_head(wire) == first, "and it moves when the minted ids move")

	# Both leads agree, which is the property the wire actually needs: they each
	# run this walk separately and only one of them may conclude it is the head.
	_ok(first._bus_head(wire) == second._bus_head(wire), "and both leads name the same head")

	# With nothing minted, the fallback is the node path. Cables are not
	# registered today, so this is the case that runs in a real session.
	first.remove_meta("net_id")
	second.remove_meta("net_id")
	_ok(LinkCable.stable_key(first) == str(first.get_path()),
		"an unregistered lead is keyed by its path")
	_ok(LinkCable.stable_key(first) != LinkCable.stable_key(second),
		"and two of them are keyed apart")
	var by_path: Node3D = first if str(first.get_path()) < str(second.get_path()) else second
	_ok(first._bus_head(wire) == by_path, "the head is the lower path")

	# A minted lead never sorts into the middle of unregistered ones. Mixed keys
	# are a transient, but a transient that reordered the bus would restart both
	# machines for no reason a player could see.
	second.set_meta("net_id", 999999)
	_ok(first._bus_head(wire) == second, "a minted lead outranks an unminted one")

	first.queue_free()
	second.queue_free()
	await get_tree().process_frame


# -- Will the lead actually go in? --------------------------------------------
# Every other case here asks what a seated lead MEANS. This one asks whether the
# room lets a hand seat it at all, which is a different question and was never
# being asked: the probes seat their leads with pick_up_object, and that skips
# the gate entirely. So a lead could pass every test in this file and still be
# unpluggable in the room.
#
# The gate is XRToolsSnapZone.can_preview: the required group, the excluded
# group, and the owner's own filter. That is exactly what a hand runs into.

func _test_the_lead_will_seat() -> void:
	var sys_scene := load("res://Scenes/Objects/system.tscn") as PackedScene
	_ok(sys_scene != null, "the machine scene loads")
	if sys_scene == null:
		return

	var console: Node3D = sys_scene.instantiate()
	console.systemid = "gc"
	add_child(console)
	var handheld: Node3D = sys_scene.instantiate()
	handheld.systemid = "gba"
	add_child(handheld)
	var lead: Node3D = load(GC_GBA_SCENE).instantiate()
	add_child(lead)
	var pair: Node3D = load(CABLE_SCENE).instantiate()
	add_child(pair)
	await get_tree().process_frame
	await get_tree().process_frame

	var slot := console.find_child("ControllerPort1", true, false) as XRToolsSnapZone
	var ext := handheld.find_child("LinkPort", true, false) as XRToolsSnapZone
	_ok(slot != null, "the console has a controller socket")
	_ok(ext != null, "the handheld has an EXT socket")
	if slot == null or ext == null:
		console.queue_free()
		handheld.queue_free()
		lead.queue_free()
		pair.queue_free()
		return

	var gc_end := lead.get_node_or_null("PlugA0") as Node3D
	var gba_end := lead.get_node_or_null("PlugB0") as Node3D
	var link_end := pair.get_node_or_null("PlugA0") as Node3D

	# The two that must work. Either one refusing makes the lead a prop.
	_ok(slot.can_preview(gc_end),
		"the console end goes into a controller socket", "require '%s', plug in %s" % [slot.snap_require, str(gc_end.get_groups())])
	_ok(ext.can_preview(gba_end),
		"the handheld end goes into an EXT socket", "require '%s', plug in %s" % [ext.snap_require, str(gba_end.get_groups())])

	# And the four that must not, which is the whole reason the ends are
	# different shapes.
	_ok(not ext.can_preview(gc_end), "the console end does not go into an EXT socket")
	_ok(not slot.can_preview(gba_end), "the handheld end does not go into a controller socket")
	_ok(not slot.can_preview(link_end),
		"a handheld link lead does not go into a controller socket")
	_ok(ext.can_preview(link_end), "but it does go into an EXT socket")

	# Seat the asymmetric lead through the real socket APIs, then ask the real
	# machine discovery method for its bus. The GameCube end exists only in the
	# controller_plug group; a scan limited to link_plug passes every electrical
	# cable test above but silently leaves the console out of netplay.
	slot.pick_up_object(gc_end)
	ext.pick_up_object(gba_end)
	await get_tree().process_frame
	lead._resolve()
	# Remove the handheld end as an alternate discovery route. The cable remains
	# physically seated and can still state its bus; only the GameCube end's
	# controller_plug membership can make the room-wide scan find it now.
	gba_end.remove_from_group("agb_link_plug")
	var console_bus: Array = console.net_link_bus()
	_eq(console_bus.size(), 2, "netplay finds a bus through the controller socket")
	_ok(console_bus.any(func(entry: Dictionary) -> bool: return entry.get("machine") == console),
		"and that bus contains the GameCube")
	_ok(console_bus.any(func(entry: Dictionary) -> bool: return entry.get("machine") == handheld),
		"and that bus contains the handheld")
	gba_end.add_to_group("agb_link_plug")

	console.queue_free()
	handheld.queue_free()
	lead.queue_free()
	pair.queue_free()
	await get_tree().process_frame


# -- Which way a socket faces -------------------------------------------------
# A port's +Z points OUT of whatever it is a socket on: that is where the seated
# shell ends up, and the nose travels the other way. Turn one round and the shell
# goes in and the nose comes out, which on the link lead's junction block meant a
# 20 mm plug buried in a 17 mm box with its nose in the air.
#
# Not something a reader can check by eye: the transform is authored as rows, the
# grab point carries its own half-turn, and the two cancel in a way that reads
# plausibly whichever way round it is. So this measures it, in the frame of the
# thing being plugged into, the same way the fault was found.

const SHELL := "PlugTip"


func _test_a_seated_plug_sits_outside() -> void:
	var lead: LinkCable = load(CABLE_SCENE).instantiate()
	var other: LinkCable = load(CABLE_SCENE).instantiate()
	add_child(lead)
	add_child(other)
	await get_tree().process_frame
	await get_tree().process_frame

	var junction := lead.junction_port()
	_ok(junction != null, "the lead carries a junction socket")
	var plug := other.get_node_or_null("PlugA0") as RigidBody3D
	if junction == null or plug == null:
		lead.queue_free()
		other.queue_free()
		return

	junction.pick_up_object(plug)
	for i in range(20):
		await get_tree().process_frame
	# The block rides the cord and the cord swings, so it is stopped before
	# anything is measured. Everything below is in the block's OWN frame.
	lead.set_physics_process(false)
	other.set_physics_process(false)
	await get_tree().process_frame

	var block := lead.get_node_or_null("Junction") as Node3D
	var into := block.global_transform.affine_inverse()
	var shell := plug.get_node_or_null(SHELL) as MeshInstance3D
	_ok(block != null and shell != null, "the block and the plug's shell are both there")
	if block == null or shell == null:
		lead.queue_free()
		other.queue_free()
		return

	# 17 mm cube, so its faces are 8.5 mm out. A shell whose centre is inside
	# that is a shell that has been swallowed.
	var half := 0.0085
	var box: BoxMesh = (lead.get_node("Junction/Box") as MeshInstance3D).mesh
	half = box.size.x * 0.5
	var at: Vector3 = into * shell.global_position
	_ok(absf(at.x) > half,
		"the shell sits outside the junction block", "shell centre %.1f mm out, the block's face is at %.1f mm" % [at.x * 1000.0, half * 1000.0])

	# And on the side the socket is on, rather than out through the far wall.
	var port_at: Vector3 = into * junction.global_position
	_ok(signf(at.x) == signf(port_at.x),
		"and on the socket's own side", "shell at %.1f mm, socket at %.1f mm" % [at.x * 1000.0, port_at.x * 1000.0])

	# The nose is the other half of the same fact and fails the opposite way, so
	# a socket turned round cannot pass both.
	var nose := plug.get_node_or_null("PlugNose") as MeshInstance3D
	if nose != null:
		var nose_at: Vector3 = into * nose.global_position
		_ok(absf(nose_at.x) < half,
			"and the nose is inside it", "nose centre %.1f mm out" % (nose_at.x * 1000.0))

	lead.queue_free()
	other.queue_free()
	await get_tree().process_frame


## A plug in the junction has to move WITH it, not a tick behind it.
##
## When the block rode the cord and was moved by a script, the plug's grab driver
## ran first and placed the plug where the block had been on the previous tick:
## 14 mm behind at hand speed, snapping back each time the cord turned. Now the
## block is a body hanging on its two cords, moved by Jolt (and by the lead's haul,
## which runs ahead of the drivers), so a plug in it is what a plug in any loose
## machine is: at most the block's own last tick behind while it swings, and seated
## exactly once it settles. Standing still that is invisible; with the cord moving at
## hand speed the plug trailed the block by 14 mm and snapped back every time the
## cord changed direction, dragging the second lead with it.
func _test_a_junction_plug_keeps_up() -> void:
	var room := Node3D.new()
	add_child(room)
	var holder_a := StaticBody3D.new()
	holder_a.collision_layer = 1
	holder_a.collision_mask = 0
	room.add_child(holder_a)
	holder_a.global_position = Vector3(-0.35, 0.9, 0)
	var holder_b := StaticBody3D.new()
	holder_b.collision_layer = 1
	holder_b.collision_mask = 0
	room.add_child(holder_b)
	holder_b.global_position = Vector3(0.35, 0.9, 0)
	var port_a: LinkPort = load(PORT_SCENE).instantiate()
	holder_a.add_child(port_a)
	var port_b: LinkPort = load(PORT_SCENE).instantiate()
	holder_b.add_child(port_b)

	# The lead hangs between the two sockets, the way it does between two
	# machines, so its junction dangles on a cord that can actually move.
	var lead: LinkCable = load(CABLE_SCENE).instantiate()
	room.add_child(lead)
	lead.global_position = Vector3(0, 0.9, 0)
	await get_tree().physics_frame
	port_a.pick_up_object(lead.get_node("PlugA0"))
	port_b.pick_up_object(lead.get_node("PlugB0"))
	for i in range(90):
		await get_tree().physics_frame

	var other: LinkCable = load(CABLE_SCENE).instantiate()
	room.add_child(other)
	other.global_position = Vector3(0, 0.6, 0.3)
	await get_tree().physics_frame
	var junction := lead.junction_port()
	var plug := other.get_node("PlugA0") as Node3D
	junction.pick_up_object(plug)
	for i in range(60):
		await get_tree().physics_frame

	# Sweep the NEAR machine (end A's 0.30 m cord) the way a hand carries one, so
	# the block is pulled about, and ask each tick how far each seated plug is from
	# the seat it is supposed to be in.
	var base := holder_a.global_position
	var seated_plug := lead.get_node("PlugA0") as Node3D
	var worst_junction := 0.0
	var worst_lag := 0.0
	var worst_machine := 0.0
	var travelled := 0.0
	var block := lead.get_node("Junction") as Node3D
	var was: Vector3 = block.global_position
	for f in range(120):
		holder_a.global_position = base + Vector3(
			0.25 * sin(float(f) / 90.0 * TAU * 0.5), 0.1 * sin(float(f) / 45.0 * TAU * 0.5), 0)
		await get_tree().physics_frame
		var step := block.global_position.distance_to(was) * 1000.0
		var off := plug.global_position.distance_to(junction.snap_pose_for(plug).origin) * 1000.0
		worst_junction = maxf(worst_junction, off)
		# Behind by more than the block's own last tick would be the old fault back.
		worst_lag = maxf(worst_lag, off - step)
		worst_machine = maxf(worst_machine, seated_plug.global_position.distance_to(
			port_a.snap_pose_for(seated_plug).origin) * 1000.0)
		travelled = maxf(travelled, step)
		was = block.global_position
	holder_a.global_position = base
	for i in range(180):
		await get_tree().physics_frame
	var settled := plug.global_position.distance_to(junction.snap_pose_for(plug).origin) * 1000.0

	# The sweep has to have MOVED the block, or the case below is measuring a
	# cord standing still and cannot fail.
	_ok(travelled > 2.0, "the sweep moves the junction", "%.2f mm/tick at the peak" % travelled)
	# A plug in a machine's socket is the control: same driver, same sweep, and
	# it has never had this problem.
	_ok(worst_machine < 0.5,
		"a plug in a machine socket stays seated", "%.2f mm out at the peak" % worst_machine)
	_ok(worst_lag < 0.5,
		"a plug in the junction is never more than the block's last tick behind",
		"%.2f mm out at the peak (%.2f past that tick's travel), against %.2f mm/tick of junction travel" % [
			worst_junction, worst_lag, travelled])
	_ok(settled < 0.5, "and sits exactly in its seat once the block settles", "%.2f mm out" % settled)

	room.queue_free()
	await get_tree().process_frame


## The junction is a BODY between two cords (the PowerBrick / RfSwitch model), not
## a block placed on one rope: end A's cord runs from the block to the purple plug,
## end B's from the block to the grey one, 1.2 m in all.
func _test_the_junction_is_a_body_between_two_cords() -> void:
	var lead: LinkCable = load(CABLE_SCENE).instantiate()
	add_child(lead)
	await get_tree().process_frame
	await get_tree().process_frame

	var block := lead.get_node_or_null("Junction")
	_ok(block is RigidBody3D, "the junction is a rigid body", "it is %s" % (block.get_class() if block != null else "missing"))
	_ok(block is XRToolsPickable, "and can be picked up by itself")
	var rope_a := lead.get_node_or_null("VerletRope") as VerletRope
	var rope_b := lead.get_node_or_null("RopeB") as VerletRope
	_ok(rope_a != null and rope_b != null, "the lead has two cords")
	if not block is RigidBody3D or rope_a == null or rope_b == null:
		lead.queue_free()
		await get_tree().process_frame
		return
	_eq(rope_a.start_node, lead.get_node("Junction/AttachA"), "end A's cord leaves the block")
	_eq(rope_a.end_node, lead.get_node("PlugA0"), "and ends at the purple plug")
	_eq(rope_b.start_node, lead.get_node("Junction/AttachB"), "end B's cord leaves the block")
	_eq(rope_b.end_node, lead.get_node("PlugB0"), "and ends at the grey plug")
	var len_a := float(rope_a.segment_count) * rope_a.segment_length
	var len_b := float(rope_b.segment_count) * rope_b.segment_length
	_ok(absf(len_a + len_b - 1.2) < 0.001, "the two cords are the AGB-005's 1.2 m",
		"%.3f + %.3f m" % [len_a, len_b])
	_ok(len_a < len_b, "the junction is nearer the master end", "A %.2f m, B %.2f m" % [len_a, len_b])
	# The block's own plugs never shove it (the cord leaves a plug 30 mm behind it).
	# Held by the plug that asked (PhysicsBody3D keeps an exception on the caller).
	_ok((lead.get_node("PlugA0") as RigidBody3D).get_collision_exceptions().has(block)
			and (lead.get_node("PlugB0") as RigidBody3D).get_collision_exceptions().has(block),
		"the lead's own plugs do not collide with its block")

	lead.queue_free()
	await get_tree().process_frame


## Held by its block, a lead's loose plugs hang from it on their cords, each within
## its OWN cord's reach. A block placed on one rope could not be held at all, and a
## single plug-to-plug clamp would let plug A drift to 1.2 m from it.
func _test_the_cords_hang_from_a_held_junction() -> void:
	var room := Node3D.new()
	add_child(room)
	var lead: LinkCable = load(CABLE_SCENE).instantiate()
	room.add_child(lead)
	lead.global_position = Vector3(0, 1.5, 0)
	await get_tree().physics_frame
	await get_tree().physics_frame

	var block := lead.get_node("Junction") as RigidBody3D
	var plug_a := lead.get_node("PlugA0") as RcaPlug
	var plug_b := lead.get_node("PlugB0") as RcaPlug
	var rope_a := lead.get_node("VerletRope") as VerletRope
	var rope_b := lead.get_node("RopeB") as VerletRope
	var attach_a := lead.get_node("Junction/AttachA") as Node3D
	var attach_b := lead.get_node("Junction/AttachB") as Node3D
	# What a hand does to a pickable it holds.
	block.freeze = true
	var start := block.global_position
	for f in range(240):
		rope_a.wake()
		rope_b.wake()
		block.global_position = start + Vector3(0.6 * minf(float(f) / 60.0, 1.0), 0, 0)
		await get_tree().physics_frame

	var reach_a := float(rope_a.segment_count) * rope_a.segment_length
	var reach_b := float(rope_b.segment_count) * rope_b.segment_length
	var d_a := attach_a.global_position.distance_to(plug_a.global_transform * plug_a.cable_anchor)
	var d_b := attach_b.global_position.distance_to(plug_b.global_transform * plug_b.cable_anchor)
	_ok(block.global_position.distance_to(start) > 0.55, "the held block was carried",
		"%.2f m" % block.global_position.distance_to(start))
	_ok(d_a <= reach_a + 0.01, "the purple plug hangs within its own cord of the block",
		"%.3f m against %.2f m" % [d_a, reach_a])
	_ok(d_b <= reach_b + 0.01, "the grey plug hangs within its own cord of the block",
		"%.3f m against %.2f m" % [d_b, reach_b])
	_ok(plug_a.global_position.y < block.global_position.y - 0.1
			and plug_b.global_position.y < block.global_position.y - 0.1,
		"and both hang BELOW it", "block %.2f, A %.2f, B %.2f" % [
			block.global_position.y, plug_a.global_position.y, plug_b.global_position.y])

	room.queue_free()
	await get_tree().process_frame


## A plug seated in the junction runs its nose into the block, so the two must not
## collide while it is there (TrsRcaAdapter's rule), and must again once it is out.
func _test_a_seated_plug_does_not_shove_the_junction() -> void:
	var lead: LinkCable = load(CABLE_SCENE).instantiate()
	add_child(lead)
	var other: LinkCable = load(CABLE_SCENE).instantiate()
	add_child(other)
	other.position = Vector3(0.2, 0, 0.1)
	await get_tree().process_frame
	await get_tree().process_frame

	var block := lead.get_node("Junction") as RigidBody3D
	var plug := other.get_node("PlugA0") as RigidBody3D
	lead.junction_port().pick_up_object(plug)
	await get_tree().process_frame
	_ok(block.get_collision_exceptions().has(plug), "a plug seated in the junction does not collide with its block")
	lead.junction_port().drop_object()
	await get_tree().process_frame
	_ok(not block.get_collision_exceptions().has(plug), "and does again once it is pulled")

	lead.queue_free()
	other.queue_free()
	await get_tree().process_frame


## The block is a body in world space, so a save records its pose (ScenePersistence's
## "body", through carried_body_pose) and a restore puts it back.
func _test_the_junction_pose_is_saved() -> void:
	var lead: LinkCable = load(CABLE_SCENE).instantiate()
	add_child(lead)
	await get_tree().process_frame
	var block := lead.get_node("Junction") as RigidBody3D
	block.freeze = true
	block.global_position = Vector3(0.31, 0.42, -0.53)
	block.global_rotation_degrees = Vector3(0, 30, 0)
	var pose: Dictionary = lead.carried_body_pose()
	_ok(pose.has("position") and pose.has("rotation"), "the lead reports its block's pose", str(pose))

	var copy: LinkCable = load(CABLE_SCENE).instantiate()
	add_child(copy)
	await get_tree().process_frame
	var copy_block := copy.get_node("Junction") as RigidBody3D
	copy_block.freeze = true
	copy.restore_carried_body(pose)
	_ok(copy_block.global_position.distance_to(Vector3(0.31, 0.42, -0.53)) < 0.001,
		"and a restore puts the block back", str(copy_block.global_position))
	_ok(absf(copy_block.global_rotation_degrees.y - 30.0) < 0.1,
		"turned as it was", str(copy_block.global_rotation_degrees))

	# A lead with no block has no pose to save, so its entry is unchanged.
	var plain: LinkCable = load("res://Scenes/Objects/cables/gb_link_cable.tscn").instantiate()
	add_child(plain)
	await get_tree().process_frame
	_ok(plain.carried_body_pose().is_empty(), "a lead without a junction saves no body")

	lead.queue_free()
	copy.queue_free()
	plain.queue_free()
	await get_tree().process_frame


func _test_a_machine_takes_a_plug_the_same_way() -> void:
	# The same measurement against a real machine, because the junction is only
	# unusual in being small enough to notice.
	var sys_scene := load("res://Scenes/Objects/system.tscn") as PackedScene
	var handheld: Node3D = sys_scene.instantiate()
	handheld.systemid = "gba"
	add_child(handheld)
	var lead: LinkCable = load(CABLE_SCENE).instantiate()
	add_child(lead)
	await get_tree().process_frame
	await get_tree().process_frame

	var port := handheld.find_child("LinkPort", true, false) as XRToolsSnapZone
	var plug := lead.get_node_or_null("PlugA0") as RigidBody3D
	_ok(port != null and plug != null, "the handheld has a socket to measure")
	if port == null or plug == null:
		handheld.queue_free()
		lead.queue_free()
		return

	port.pick_up_object(plug)
	for i in range(20):
		await get_tree().process_frame
	lead.set_physics_process(false)
	await get_tree().process_frame

	# Measured along the socket's own axis rather than the machine's, so this
	# holds for a socket on any face of any shell. A port's +Z is the way OUT:
	# it is where the shell ends up, and the nose travels the other way.
	var shell := plug.get_node_or_null(SHELL) as MeshInstance3D
	var out: Vector3 = port.global_basis.z.normalized()
	var reach: float = (shell.global_position - port.global_position).dot(out)
	_ok(reach > 0.0,
		"the shell sits outside the machine", "shell centre %.1f mm along the socket's axis, and out is positive" % (reach * 1000.0))

	handheld.queue_free()
	lead.queue_free()
	await get_tree().process_frame


# -- Telling the two ends apart -----------------------------------------------
# The one thing a two-ended lead has to be able to say. A socket that declines a
# plug is silent, so a player holding the wrong end of this cable gets no signal
# at all, and both ends of it were reached for wrongly in one evening. Each plug
# names itself, and a release that lands nowhere says which end it is and where
# the socket that takes it actually is.

func _test_each_end_says_what_it_is() -> void:
	var lead: Node3D = load(GC_GBA_SCENE).instantiate()
	var pair: Node3D = load(CABLE_SCENE).instantiate()
	add_child(lead)
	add_child(pair)
	await get_tree().process_frame

	var console_end := lead.get_node_or_null("PlugA0") as RcaPlug
	var handheld_end := lead.get_node_or_null("PlugB0") as RcaPlug
	var link_end := pair.get_node_or_null("PlugA0") as RcaPlug
	_ok(console_end != null and handheld_end != null and link_end != null,
		"both ends of the console lead are there")
	if console_end == null or handheld_end == null or link_end == null:
		lead.queue_free()
		pair.queue_free()
		return

	_ok(console_end.plug_label().contains("GameCube"),
		"the console end names itself", console_end.plug_label())
	_ok(handheld_end.plug_label().contains("Game Boy Advance"),
		"the handheld end names itself", handheld_end.plug_label())
	# The point of the labels: a player who cannot tell the ends apart by shape
	# can tell them apart by what the room calls them.
	_ok(console_end.plug_label() != handheld_end.plug_label(),
		"and the two ends are not called the same thing")
	# The handheld end of a console lead and a plain link lead's end are the same
	# connector, so they must be called the same thing. Calling them differently
	# would be a distinction the hardware does not make.
	_ok(handheld_end.plug_label() == link_end.plug_label(),
		"a link lead's end is the same connector as the console lead's handheld end")
	# Every plug has to answer this, not just the ones added for the console
	# lead: the message that uses it is on RcaPlug and runs for all of them.
	_ok(not RcaPlug.new().plug_label().is_empty(), "and the base connector has a name too")

	lead.queue_free()
	pair.queue_free()
	await get_tree().process_frame


# -- Coming back to the socket you were left in ------------------------------
# A save records where each end of a lead sits as an owner and a socket name. A
# socket that pair cannot describe is a socket the plug never returns to, and it
# fails silently: the room reloads with the lead on the floor and nothing says
# why. Two of them could not be described, and both were found by a player
# rather than by this suite.

func _test_every_socket_can_be_saved() -> void:
	var sys_scene := load("res://Scenes/Objects/system.tscn") as PackedScene
	var console: Node3D = sys_scene.instantiate()
	console.systemid = "gc"
	console.name = "GameCube"
	add_child(console)
	var handheld: Node3D = sys_scene.instantiate()
	handheld.systemid = "gba"
	handheld.name = "Handheld"
	add_child(handheld)
	var lead: Node3D = load(GC_GBA_SCENE).instantiate()
	add_child(lead)
	var pair: LinkCable = load(CABLE_SCENE).instantiate()
	add_child(pair)
	var chained: LinkCable = load(CABLE_SCENE).instantiate()
	add_child(chained)
	await get_tree().process_frame
	await get_tree().process_frame

	# The console end, into a controller socket. A plain snap zone, so the plug
	# is the only thing that knows where it went.
	var port1 := console.get_node_or_null("ControllerPort1") as XRToolsSnapZone
	var gc_end := lead.get_node_or_null("PlugA0") as RcaPlug
	if port1 != null and gc_end != null:
		port1.pick_up_object(gc_end)
	# And a link lead into another lead's junction, which is an RcaPort but sits
	# on a CABLE rather than on a machine.
	var junction := pair.junction_port()
	var chained_end := chained.get_node_or_null("PlugA0") as RcaPlug
	if junction != null and chained_end != null:
		junction.pick_up_object(chained_end)
	await get_tree().process_frame

	var console_seat := {}
	for seat: Dictionary in lead.seating():
		if seat.get("plug") == gc_end:
			console_seat = seat
	_ok(console_seat.get("device") != null and not str(console_seat.get("port", "")).is_empty(),
		"a controller socket can be described in a save", "owner %s, port '%s'" % [str(console_seat.get("device")), str(console_seat.get("port", ""))])
	_ok(console_seat.get("device") == console, "and it names the console it is on")

	var junction_seat := {}
	for seat: Dictionary in chained.seating():
		if seat.get("plug") == chained_end:
			junction_seat = seat
	_ok(junction_seat.get("device") != null and not str(junction_seat.get("port", "")).is_empty(),
		"a junction can be described in a save", "owner %s, port '%s'" % [str(junction_seat.get("device")), str(junction_seat.get("port", ""))])
	_ok(junction_seat.get("device") == pair, "and it names the lead the junction is moulded into")

	# The round trip that matters: what was written has to find the socket again.
	for spec in [[lead, console_seat], [chained, junction_seat]]:
		var owner_node: Node = spec[1].get("device")
		var pname: String = str(spec[1].get("port", ""))
		var found: XRToolsSnapZone = CompositeCable.port_named(owner_node, pname)
		_ok(found != null,
			"and the saved pair finds that socket again on load", "looked for '%s' under %s" % [pname, str(owner_node)])

	console.queue_free()
	handheld.queue_free()
	lead.queue_free()
	pair.queue_free()
	chained.queue_free()
	await get_tree().process_frame


# -- The PlayStation's serial port --------------------------------------------
# A second kind of link lead, and every case below is about it being a DIFFERENT
# one. The console's serial socket is SIO1, on the back panel; the controller
# bus on the front is SIO0 and shares nothing with it but a register layout. The
# lead between two of them is a null modem -- transmit crossed to receive, DTR to
# DSR, RTS to CTS -- so the two consoles are peers, either end goes in either
# console, and there is no junction and no third player.

## A layer nothing in the room uses, so the trimesh the panel is measured against
## meets no real body and no real body meets it.
const _PANEL_LAYER := 1 << 19
const PSX_CABLE_SCENE := "res://Scenes/Objects/cables/psx_link_cable.tscn"
const PSX_PORT_SCENE := "res://Scenes/Objects/cables/psx_link_port.tscn"


func _test_psx_plug_gating() -> void:
	var port := PsxLinkPort.new()
	add_child(port)
	var plug := _link_plug("psx_link_plug")
	add_child(plug)

	_eq(port.connector,
		plug.connector, "the PlayStation port and plug name the same group")
	_eq(port.connector, "psx_link_plug", "the group is psx_link_plug")
	_eq(port.snap_require, port.connector, "the socket requires that group to snap")

	# The case this class exists for. Reusing the handheld group would have let a
	# Game Boy Advance lead seat in a console's serial socket and look right doing
	# it -- the refusal would still have come, one layer down, where the bus
	# declines to join two cores publishing different protocol ids, but it would
	# have arrived as a line in a log with the cable sitting there looking
	# connected. Asserted against the real classes so renaming a group cannot
	# quietly open the gate.
	var gba := LinkPort.new()
	add_child(gba)
	var gba_plug := LinkPlug.new()
	add_child(gba_plug)
	_ok(port.connector != gba_plug.connector,
		"a PlayStation socket does not take a handheld link plug")
	_ok(gba.connector != plug.connector,
		"a handheld socket does not take a PlayStation link plug")

	var rca := RcaPort.new()
	add_child(rca)
	_ok(port.connector != rca.connector, "nor does it take a phono plug")

	# link_port is inherited and a PlayStation has exactly one serial socket, so
	# it stays where it started. The export exists for hardware that has more.
	_eq(port.link_port, 0, "the console's one serial socket is port 0")

	port.queue_free()
	plug.queue_free()
	gba.queue_free()
	gba_plug.queue_free()
	rca.queue_free()


func _test_psx_cable_is_not_av() -> void:
	# Same trap the handheld lead has: a link cord that reported itself to AvGraph
	# would put a television in the business of routing serial traffic.
	var cable := PsxLinkCable.new()
	add_child(cable)
	_eq(cable.links().size(), 0, "a PlayStation link cable carries no A/V links")
	cable.queue_free()


func _test_psx_cable_is_spawnable() -> void:
	var items: Array = SpawnCatalog.items_for("psx")
	var found := false
	for item: Dictionary in items:
		if str(item.get("spawn", "")) == "psx_link_cable":
			found = true
			_ok(not str(item.get("label", "")).is_empty(), "and it is labelled")
	_ok(found,
		"it is offered under the PlayStation", "%d items, none of them the PlayStation link cable" % items.size())

	# Offered only where there is a socket to put it in.
	var handheld: Array = SpawnCatalog.items_for("gba")
	var stray := false
	for item: Dictionary in handheld:
		if str(item.get("spawn", "")) == "psx_link_cable":
			stray = true
	_ok(not stray, "and not offered to a machine with no serial port")


func _test_psx_socket_follows_the_hardware() -> void:
	# The socket is on the primitive body, and which consoles wear one is a fact
	# about the hardware rather than about the model: SystemInfo.serial_port is the
	# same kind of switch as memory_cards, which is what shows the card slot.
	var sys_scene := load("res://Scenes/Objects/system.tscn") as PackedScene
	_ok(sys_scene != null, "the machine scene loads")
	if sys_scene == null:
		return

	var psx: Node3D = sys_scene.instantiate()
	psx.systemid = "psx"
	add_child(psx)
	# A Dreamcast, NOT a NES. The gate being tested lives on the primitive body,
	# and a console with a model scene of its own never reaches it -- a negative
	# case picked from those passes whether the gate works or not. The Dreamcast
	# has no model row, so it wears the same box the PlayStation does and the
	# only thing telling them apart is SystemInfo.serial_port.
	var plain: Node3D = sys_scene.instantiate()
	plain.systemid = "dreamcast"
	add_child(plain)
	await get_tree().process_frame
	await get_tree().process_frame

	var on_psx := psx.find_child("PsxLinkPort", true, false) as PsxLinkPort
	_ok(on_psx != null, "a PlayStation wears a serial socket")
	var on_plain := plain.find_child("PsxLinkPort", true, false)
	_ok(on_plain == null, "a console with no serial port does not, on the same body")

	if on_psx != null:
		# Behind the machine, not inside it: the socket has to be reachable by a
		# hand coming at the back panel, and it sits alongside the A/V row rather
		# than on top of it.
		# Against the machine's OWN panel and its OWN A/V row. Both of these were
		# constants of the primitive box -- z < -0.12, and the row at x = 0.082 --
		# and both stopped describing a PlayStation the moment it grew a shell:
		# a real SCPH-1001 is 187 mm deep against the box's 250, so its panel sits
		# at -0.093 and a socket correctly on it failed a threshold written for a
		# machine 60 mm longer.
		var panel := _panel_face_z(psx, psx.to_local(on_psx.global_position))
		_ok(on_psx.position.z <= panel + 0.002,
			"it is on the back panel", "z = %.4f against a panel at %.4f" % [on_psx.position.z, panel])
		var av_gap := _nearest_av_gap(psx, on_psx.position.x)
		# Room for both plugs side by side: half the serial plug's 18 mm body and half a
		# phono plug. The shell has the two sockets where the real panel does, 16.5 mm apart.
		var phono := load("res://Scenes/Objects/cables/rca_plug_yellow.res") as Mesh
		var room := 0.009 + (phono.get_aabb().size.x * 0.5 if phono != null else 1.0)
		_ok(room > 0.011 and av_gap > room,
			"and clear of the A/V sockets", "nearest A/V socket is %.1f mm away, the plugs need %.1f" % [av_gap * 1000.0, room * 1000.0])
		# The machine behind the socket is the one it is bolted to, which is what
		# the cable resolves through.
		_eq(on_psx.get_machine(), psx, "and it belongs to that machine")

	psx.queue_free()
	plain.queue_free()
	await get_tree().process_frame


func _test_psx_lead_will_seat() -> void:
	var sys_scene := load("res://Scenes/Objects/system.tscn") as PackedScene
	if sys_scene == null:
		return
	var a: Node3D = sys_scene.instantiate()
	a.systemid = "psx"
	add_child(a)
	var handheld: Node3D = sys_scene.instantiate()
	handheld.systemid = "gba"
	add_child(handheld)
	var lead: Node3D = load(PSX_CABLE_SCENE).instantiate()
	add_child(lead)
	var gba_lead: Node3D = load(CABLE_SCENE).instantiate()
	add_child(gba_lead)
	await get_tree().process_frame
	await get_tree().process_frame

	var serial := a.find_child("PsxLinkPort", true, false) as XRToolsSnapZone
	var ext := handheld.find_child("LinkPort", true, false) as XRToolsSnapZone
	var pad := a.find_child("ControllerPort1", true, false) as XRToolsSnapZone
	_ok(serial != null, "the console has a serial socket")
	_ok(ext != null, "the handheld has an EXT socket")
	if serial == null or ext == null or pad == null:
		a.queue_free()
		handheld.queue_free()
		lead.queue_free()
		gba_lead.queue_free()
		return

	var end_a := lead.get_node_or_null("PlugA0") as Node3D
	var end_b := lead.get_node_or_null("PlugB0") as Node3D
	var gba_end := gba_lead.get_node_or_null("PlugA0") as Node3D

	# Symmetric, unlike the GameCube lead: this is a null modem between peers, so
	# either end goes in either console and there is no wrong way round.
	_ok(serial.can_preview(end_a) and serial.can_preview(end_b),
		"either end goes into a serial socket", "require '%s', plug in %s" % [serial.snap_require, str(end_a.get_groups())])

	# And the three that must not.
	_ok(not ext.can_preview(end_a), "a PlayStation lead does not go into a handheld's EXT socket")
	_ok(not pad.can_preview(end_a), "nor into a controller socket")
	_ok(not serial.can_preview(gba_end),
		"and a handheld link lead does not go into a serial socket")

	a.queue_free()
	handheld.queue_free()
	lead.queue_free()
	gba_lead.queue_free()
	await get_tree().process_frame


func _test_psx_cable_joins_a_pair() -> void:
	var cable := PsxLinkCable.new()
	add_child(cable)

	# Safe at any time and any number of times: this runs on every unseated
	# resolve and on the way out of the tree.
	cable._disconnect()
	cable._disconnect()
	_eq(cable._linked.size(), 0, "a lead that was never joined records no link")

	var m1 := _StubMachine.new()
	var m2 := _StubMachine.new()
	add_child(m1)
	add_child(m2)
	m1.libretro = Libretro.new()
	m2.libretro = Libretro.new()
	m1.add_child(m1.libretro)
	m2.add_child(m2.libretro)

	var a := {"libretro": m1.libretro, "machine": m1, "port": 0}
	var b := {"libretro": m2.libretro, "machine": m2, "port": 0}

	# Neither console is running, and the lead joins them anyway. Seating a cable
	# into a machine that is switched off is an ordinary thing to do, and the link
	# comes alive when both cores attach their serial hardware.
	cable._join(a, b)
	_eq(cable._linked.size(), 6, "two idle consoles are still cabled together")

	# Re-stating the same pair changes nothing, which matters because a lead
	# resolves whenever either of its plugs moves.
	var was: Variant = cable._linked
	cable._join(a, b)
	_ok(cable._linked == was, "re-stating the same pair is a no-op")

	cable._disconnect()
	_eq(cable._linked.size(), 0, "pulling a plug parts them")

	# A machine cabled to itself, which the room cannot present -- one console has
	# one serial socket -- but which the guard exists for anyway.
	cable._join(a, {"libretro": m1.libretro, "machine": m1, "port": 0})
	_eq(cable._linked.size(), 0, "a console is not cabled to itself")

	cable.queue_free()
	m1.queue_free()
	m2.queue_free()
	await get_tree().process_frame


# --- the Sega Saturn Link Cable ---------------------------------------------
#
# A PlayStation lead's shape -- two consoles, peers, no junction -- plugged into
# the Saturn's Communication Connector instead of a serial socket. What the room
# has to get right is that the two leads do not fit each other's consoles: the
# connectors are nothing alike, and the cores' wires (saturn-sci, psx-sio)
# would refuse the join one layer down anyway, as a log line nobody reads.

const SATURN_CABLE_SCENE := "res://Scenes/Objects/cables/saturn_link_cable.tscn"


func _test_saturn_plug_gating() -> void:
	var port := _psx_port("saturn_link_plug")
	add_child(port)
	var plug := _link_plug("saturn_link_plug")
	add_child(plug)
	var psx_port := PsxLinkPort.new()
	add_child(psx_port)
	var psx_plug := _link_plug("psx_link_plug")
	add_child(psx_plug)

	_eq(port.connector, plug.connector, "the Saturn port and plug name the same group")
	_eq(port.connector, "saturn_link_plug", "the group is saturn_link_plug")
	_eq(port.snap_require, port.connector, "the socket requires that group to snap")
	# Both directions, because the Saturn's socket IS a PsxLinkPort: a scene that
	# forgot its connector would inherit psx_link_plug and open the gate the wrong way.
	_ok(port.connector != psx_plug.connector, "a Saturn socket does not take a PlayStation plug")
	_ok(psx_port.connector != plug.connector, "nor a PlayStation socket a Saturn plug")

	for n: Node in [port, plug, psx_port, psx_plug]:
		n.queue_free()


func _test_saturn_cable_is_spawnable() -> void:
	var found := false
	for item: Dictionary in SpawnCatalog.items_for("saturn"):
		if str(item.get("spawn", "")) == "saturn_link_cable":
			found = true
			_ok(not str(item.get("label", "")).is_empty(), "and it is labelled")
	_ok(found, "a Saturn link cable is offered under the Saturn")
	var stray := false
	for item: Dictionary in SpawnCatalog.items_for("psx"):
		if str(item.get("spawn", "")) == "saturn_link_cable":
			stray = true
	_ok(not stray, "and not under the PlayStation")
	# A lead that cannot be rebuilt from a saved room comes back as nothing.
	_ok(ScenePersistence.LEAD_SCENES.has("saturn_link_cable"), "and a saved room can rebuild it")


func _test_saturn_socket_follows_the_hardware() -> void:
	var sys_scene := load("res://Scenes/Objects/system.tscn") as PackedScene
	if sys_scene == null:
		_ok(false, "the machine scene loads")
		return
	var sat: Node3D = sys_scene.instantiate()
	sat.systemid = "saturn"
	add_child(sat)
	var psx: Node3D = sys_scene.instantiate()
	psx.systemid = "psx"
	add_child(psx)
	await get_tree().process_frame
	await get_tree().process_frame

	var on_sat := sat.find_child("SaturnLinkPort", true, false) as PsxLinkPort
	_ok(on_sat != null, "a Saturn wears a Communication Connector")
	_ok(sat.find_child("PsxLinkPort", true, false) == null, "and not a PlayStation serial socket")
	_ok(psx.find_child("SaturnLinkPort", true, false) == null, "a PlayStation does not wear a Saturn's")
	if on_sat != null:
		_eq(on_sat.get_machine(), sat, "the connector belongs to the Saturn it is on")

	sat.queue_free()
	psx.queue_free()
	await get_tree().process_frame


func _test_saturn_lead_will_seat() -> void:
	var sys_scene := load("res://Scenes/Objects/system.tscn") as PackedScene
	if sys_scene == null:
		return
	var sat: Node3D = sys_scene.instantiate()
	sat.systemid = "saturn"
	add_child(sat)
	var psx: Node3D = sys_scene.instantiate()
	psx.systemid = "psx"
	add_child(psx)
	var lead: Node3D = load(SATURN_CABLE_SCENE).instantiate()
	add_child(lead)
	var psx_lead: Node3D = load(PSX_CABLE_SCENE).instantiate()
	add_child(psx_lead)
	await get_tree().process_frame
	await get_tree().process_frame

	var comm := sat.find_child("SaturnLinkPort", true, false) as XRToolsSnapZone
	var serial := psx.find_child("PsxLinkPort", true, false) as XRToolsSnapZone
	_ok(comm != null and serial != null, "both consoles have their sockets")
	if comm != null and serial != null:
		var end_a := lead.get_node_or_null("PlugA0") as Node3D
		var end_b := lead.get_node_or_null("PlugB0") as Node3D
		var psx_end := psx_lead.get_node_or_null("PlugA0") as Node3D
		_ok(lead is SaturnLinkCable, "the scene is a SaturnLinkCable")
		_ok(comm.can_preview(end_a) and comm.can_preview(end_b),
			"either end of a Saturn lead goes into a Saturn",
			"require '%s', plug in %s" % [comm.snap_require, str(end_a.get_groups())])
		_ok(not serial.can_preview(end_a), "a Saturn lead does not go into a PlayStation")
		_ok(not comm.can_preview(psx_end), "and a PlayStation lead does not go into a Saturn")

	for n: Node in [sat, psx, lead, psx_lead]:
		n.queue_free()
	await get_tree().process_frame


func _test_saturn_cable_joins_a_pair() -> void:
	var cable := SaturnLinkCable.new()
	add_child(cable)
	var m1 := _StubMachine.new()
	var m2 := _StubMachine.new()
	add_child(m1)
	add_child(m2)
	m1.libretro = Libretro.new()
	m2.libretro = Libretro.new()
	m1.add_child(m1.libretro)
	m2.add_child(m2.libretro)

	cable._join({"libretro": m1.libretro, "machine": m1, "port": 0},
		{"libretro": m2.libretro, "machine": m2, "port": 0})
	_eq(cable._linked.size(), 6, "two Saturns are cabled together")
	cable._disconnect()
	_eq(cable._linked.size(), 0, "pulling a plug parts them")

	cable.queue_free()
	m1.queue_free()
	m2.queue_free()
	await get_tree().process_frame


## The console leads' plugs are RcaPlugs of their own, not LinkPlugs, and the
## sweep that finds a machine's bus (RetroSystem._link_cables, and focus mode)
## looks only in LinkPlug.ANY_GROUP. Left out of it, a netplay session never
## saw a cabled Saturn's far end: not in the group, its core never started, and
## the session wedged at frame 0.
func _test_console_leads_join_the_sweep() -> void:
	for path: String in [PSX_CABLE_SCENE, SATURN_CABLE_SCENE, JAG_CABLE_SCENE, ILINK_CABLE_SCENE]:
		var lead := (load(path) as PackedScene).instantiate() as Node3D
		add_child(lead)
		await get_tree().process_frame
		for end: String in ["PlugA0", "PlugB0"]:
			var plug := lead.get_node(end)
			_ok(plug.is_in_group(LinkPlug.ANY_GROUP),
				"%s %s is in the link-lead sweep group" % [path.get_file(), end])
		lead.queue_free()
		await get_tree().process_frame


# --- the JagLink cable ------------------------------------------------------
#
# The Saturn lead's shape again, into an Atari Jaguar's DSP port. The core's
# wire is jag-uart; what the room must get right is the plug group.

const JAG_CABLE_SCENE := "res://Scenes/Objects/cables/jag_link_cable.tscn"


func _test_jag_plug_gating() -> void:
	var port := _psx_port("jag_link_plug")
	add_child(port)
	var plug := _link_plug("jag_link_plug")
	add_child(plug)
	var psx_port := PsxLinkPort.new()
	add_child(psx_port)
	var psx_plug := _link_plug("psx_link_plug")
	add_child(psx_plug)

	_eq(port.connector, plug.connector, "the Jaguar port and plug name the same group")
	_eq(port.connector, "jag_link_plug", "the group is jag_link_plug")
	_eq(port.snap_require, port.connector, "the socket requires that group to snap")
	# Both directions, because the Jaguar's socket IS a PsxLinkPort: a scene that
	# forgot its connector would inherit psx_link_plug and open the gate the wrong way.
	_ok(port.connector != psx_plug.connector, "a Jaguar socket does not take a PlayStation plug")
	_ok(psx_port.connector != plug.connector, "nor a PlayStation socket a Jaguar plug")

	for n: Node in [port, plug, psx_port, psx_plug]:
		n.queue_free()


func _test_jag_cable_is_spawnable() -> void:
	var found := false
	for item: Dictionary in SpawnCatalog.items_for("atarijaguar"):
		if str(item.get("spawn", "")) == "jag_link_cable":
			found = true
			_ok(not str(item.get("label", "")).is_empty(), "and it is labelled")
	_ok(found, "a Jaguar link cable is offered under the Jaguar")
	var stray := false
	for item: Dictionary in SpawnCatalog.items_for("psx"):
		if str(item.get("spawn", "")) == "jag_link_cable":
			stray = true
	_ok(not stray, "and not under the PlayStation")
	# A lead that cannot be rebuilt from a saved room comes back as nothing.
	_ok(ScenePersistence.LEAD_SCENES.has("jag_link_cable"), "and a saved room can rebuild it")


func _test_jag_socket_follows_the_hardware() -> void:
	var sys_scene := load("res://Scenes/Objects/system.tscn") as PackedScene
	if sys_scene == null:
		_ok(false, "the machine scene loads")
		return
	var jag: Node3D = sys_scene.instantiate()
	jag.systemid = "atarijaguar"
	add_child(jag)
	var psx: Node3D = sys_scene.instantiate()
	psx.systemid = "psx"
	add_child(psx)
	await get_tree().process_frame
	await get_tree().process_frame

	var on_jag := jag.find_child("JagLinkPort", true, false) as PsxLinkPort
	_ok(on_jag != null, "a Jaguar wears a DSP port")
	_ok(jag.find_child("PsxLinkPort", true, false) == null, "and not a PlayStation serial socket")
	_ok(psx.find_child("JagLinkPort", true, false) == null, "a PlayStation does not wear a Jaguar's")
	if on_jag != null:
		_eq(on_jag.get_machine(), jag, "the connector belongs to the Jaguar it is on")

	jag.queue_free()
	psx.queue_free()
	await get_tree().process_frame


func _test_jag_lead_will_seat() -> void:
	var sys_scene := load("res://Scenes/Objects/system.tscn") as PackedScene
	if sys_scene == null:
		return
	var jag: Node3D = sys_scene.instantiate()
	jag.systemid = "atarijaguar"
	add_child(jag)
	var psx: Node3D = sys_scene.instantiate()
	psx.systemid = "psx"
	add_child(psx)
	var lead: Node3D = load(JAG_CABLE_SCENE).instantiate()
	add_child(lead)
	var psx_lead: Node3D = load(PSX_CABLE_SCENE).instantiate()
	add_child(psx_lead)
	await get_tree().process_frame
	await get_tree().process_frame

	var dsp := jag.find_child("JagLinkPort", true, false) as XRToolsSnapZone
	var serial := psx.find_child("PsxLinkPort", true, false) as XRToolsSnapZone
	_ok(dsp != null and serial != null, "both consoles have their sockets")
	if dsp != null and serial != null:
		var end_a := lead.get_node_or_null("PlugA0") as Node3D
		var end_b := lead.get_node_or_null("PlugB0") as Node3D
		var psx_end := psx_lead.get_node_or_null("PlugA0") as Node3D
		_ok(lead is JagLinkCable, "the scene is a JagLinkCable")
		_ok(dsp.can_preview(end_a) and dsp.can_preview(end_b),
			"either end of a Jaguar lead goes into a Jaguar",
			"require '%s', plug in %s" % [dsp.snap_require, str(end_a.get_groups())])
		_ok(not serial.can_preview(end_a), "a Jaguar lead does not go into a PlayStation")
		_ok(not dsp.can_preview(psx_end), "and a PlayStation lead does not go into a Jaguar")

	for n: Node in [jag, psx, lead, psx_lead]:
		n.queue_free()
	await get_tree().process_frame


func _test_jag_cable_joins_a_pair() -> void:
	var cable := JagLinkCable.new()
	add_child(cable)
	var m1 := _StubMachine.new()
	var m2 := _StubMachine.new()
	add_child(m1)
	add_child(m2)
	m1.libretro = Libretro.new()
	m2.libretro = Libretro.new()
	m1.add_child(m1.libretro)
	m2.add_child(m2.libretro)

	cable._join({"libretro": m1.libretro, "machine": m1, "port": 0},
		{"libretro": m2.libretro, "machine": m2, "port": 0})
	_eq(cable._linked.size(), 6, "two Jaguars are cabled together")
	cable._disconnect()
	_eq(cable._linked.size(), 0, "pulling a plug parts them")

	cable.queue_free()
	m1.queue_free()
	m2.queue_free()
	await get_tree().process_frame


## The socket is IN the back panel, not floating off it.
##
## The regression record for the one bug a render could not show. A port is
## placed where the seated plug's ORIGIN belongs, and the two connectors on this
## panel put their origin in different places: a phono plug's is 10 mm out with
## its barrel reaching back, this one's is its mating face. Copying the phono
## row's z left the socket hanging 10 mm off the back of the console with the
## plug's nose stopping 3 mm short of it -- and photographed head-on that reads
## as a plug resting against the panel, which is why it survived two rounds of
## looking at pictures.
##
## So this measures rather than looks: the mouth of the recess against the body's
## own back face, and the nose of a seated plug against the same plane.
func _test_psx_socket_is_in_the_panel() -> void:
	var sys_scene := load("res://Scenes/Objects/system.tscn") as PackedScene
	if sys_scene == null:
		return
	var psx: Node3D = sys_scene.instantiate()
	psx.systemid = "psx"
	add_child(psx)
	var lead: Node3D = load(PSX_CABLE_SCENE).instantiate()
	add_child(lead)
	await get_tree().process_frame
	await get_tree().process_frame

	var body := psx.find_child("SystemBody", true, false) as MeshInstance3D
	var port := psx.find_child("PsxLinkPort", true, false) as Node3D
	var jack := port.find_child("PsxLinkJack", true, false) as MeshInstance3D if port != null else null
	_ok(body != null and port != null and jack != null, "the console has a body and a socket")
	if body == null or port == null or jack == null:
		psx.queue_free()
		lead.queue_free()
		return

	# The back face of whatever this machine actually wears, in its own frame.
	# NOT body.get_aabb(): a console with a shell of its own keeps the primitive
	# SystemBody in the tree and merely HIDDEN, so measuring it compares the
	# socket against a box no player can see -- and the PlayStation's box reaches
	# 32 mm further back than its shell does.
	var panel_z: float = _panel_face_z(psx, psx.to_local(port.global_position))

	# On a machine with a shell of its own the port draws NOTHING. The console
	# moulds the socket and prints its name; the port's recess laid over that is a
	# black box stuck on the back panel, and the plate over the print is a black
	# rectangle. Both were shipped and both were reported.
	_ok(not jack.is_visible_in_tree(), "a shelled console draws its own socket, not the port's")

	# Where it puts the SEAT is still its whole job, and the failure is invisible
	# once nothing is drawn -- so measure it against the shell's own socket, which
	# is the thing a plug has to go into.
	var mouth := psx.find_child("SerialPortSeat", true, false) as Node3D
	_ok(mouth != null, "the shell has the socket the seat is measured from")
	if mouth != null:
		var want: Vector3 = psx.to_local(mouth.global_position)
		var got: Vector3 = psx.to_local(port.global_position)
		_ok(got.distance_to(want) < 0.002,
			"and the seat is on its mouth, not out in the air", "seat %.4v against the socket's %.4v, panel %.4f" % [got, want, panel_z])
		_ok(want.z >= panel_z - 0.004,
			"which is on the back panel, not behind the console", "socket mouth %.4f against a panel at %.4f" % [want.z, panel_z])

	# A console does not always stand square to the room, and it has to be turned
	# BEFORE it is built: the socket is posed once, at spawn. Posed by world
	# rotation it was twisted off the panel by however far the console faced away
	# from dead ahead, and the seat -- and any lead in it -- went in crooked.
	# Turning a console already standing proves nothing, because the port is a
	# child and rides along either way.
	var angled: Node3D = sys_scene.instantiate()
	angled.systemid = "psx"
	angled.rotation = Vector3(0.0, deg_to_rad(37.0), 0.0)
	add_child(angled)
	for i in range(4):
		await get_tree().process_frame
	var turned: Node3D = angled.find_child("PsxLinkPort", true, false)
	_ok(turned != null and turned.global_basis.z.normalized().dot( -angled.global_basis.z.normalized()) > 0.999,
		"a console standing at an angle keeps its socket on its panel", "socket +Z . panel normal = %.3f" % (turned.global_basis.z.normalized().dot( -angled.global_basis.z.normalized()) if turned != null else 0.0))
	angled.queue_free()
	await get_tree().process_frame

	# And a seated plug actually enters. A connector whose nose stops short of the
	# panel is a connector resting against the outside of the console.
	port.pick_up_object(lead.get_node("PlugA0"))
	for i in range(12):
		await get_tree().process_frame
	var nose := lead.get_node("PlugA0").find_child("PlugNose", true, false) as MeshInstance3D
	if nose != null:
		var nb := nose.get_aabb()
		var n0: Vector3 = psx.to_local(nose.global_transform * nb.position)
		var n1: Vector3 = psx.to_local(nose.global_transform * (nb.position + nb.size))
		_ok(maxf(n0.z, n1.z) > panel_z,
			"a seated plug's nose is inside the panel", "nose reaches %.4f, panel at %.4f" % [maxf(n0.z, n1.z), panel_z])
		# And the shell stays out, or the lead has been swallowed.
		var tip := lead.get_node("PlugA0").find_child("PlugTip", true, false) as MeshInstance3D
		var t0: Vector3 = psx.to_local(tip.global_transform * tip.get_aabb().position)
		_ok(t0.z < panel_z,
			"and its shell stays outside", "shell at %.4f, panel at %.4f" % [t0.z, panel_z])

	# The lettering has to read from OUTSIDE the console. The port is turned to
	# face out, which flips the frame the glyphs are laid out in; the plate undoes
	# that turn, and a plate that stopped undoing it would print SERIAL I/O
	# backwards without anything else noticing.
	var legend := port.find_child("Legend", true, false) as Node3D
	_ok(legend != null, "the socket carries a legend")
	if legend != null:
		var label := legend.find_child("Label", true, false) as Label3D
		_ok(label != null and label.text == "SERIAL I/O",
			"and it says what the socket is", label.text if label != null else "no label")
		# Its own +X must end up pointing the same way the machine's does, or the
		# text runs right to left.
		var right: Vector3 = legend.global_transform.basis.x.normalized()
		var machine_right: Vector3 = psx.global_transform.basis.x.normalized()
		_ok(right.dot(machine_right) < -0.9,
			"and it reads the right way round", "legend +X . machine +X = %.2f" % right.dot(machine_right))

	psx.queue_free()
	lead.queue_free()
	await get_tree().process_frame


## The back panel of the body this machine actually wears, AT a given point on
## it, in the machine's own frame.
##
## Measured off the SHELL when there is one and the primitive SystemBody only
## when there is not, rather than over every mesh in the machine: the serial port
## is a child of the machine too, and its recess sits a millimetre proud of the
## panel, so a blanket sweep would measure the socket against itself and pass no
## matter where it was put.
##
## RAYCAST, and it has to be. This was the shell's rearmost mesh CORNER, which is
## what playstation_model was using to place the socket -- so both sides of
## "the mouth of the recess is level with the panel" agreed on a number that was
## 9.5 mm out, the case passed, and the console wore a black cube on its back
## panel through several rounds of review. A check that shares the code's own
## mistake cannot fail. measure-shell-panel-by-raycast says an AABB will lie
## about a panel; this is what that looks like when a test believes it too.
## The back panel of the body this machine actually wears, AT a given point on
## it, in the machine's own frame.
##
## Measured off the SHELL when there is one and the primitive SystemBody only
## when there is not, rather than over every mesh in the machine: the serial port
## is a child of the machine too, and its recess sits a millimetre proud of the
## panel, so a blanket sweep would measure the socket against itself and pass no
## matter where it was put.
##
## RAYCAST, and it has to be. This was the shell's rearmost mesh CORNER, which is
## exactly what playstation_model was using to place the socket -- so both sides
## of "the mouth of the recess is level with the panel" agreed on a number 9.5 mm
## out, the case passed, and the console wore a black cube on its back panel
## through several rounds of review. A check that shares the code's own mistake
## cannot fail. measure-shell-panel-by-raycast says an AABB will lie about a
## panel; this is what it looks like when the test believes it too.
##
## Cast against the TRIANGLES rather than through the physics server, which the
## note's recipe uses. One ray does not need bodies, a physics frame or the
## machine held still, and a shell carries meshes Jolt will not take: SilverTrim
## builds a shape it rejects outright, one loud error per call, for a trim that
## could never be the panel anyway.
func _panel_face_z(machine: Node3D, at: Vector3) -> float:
	var shell := machine.find_child("Shell", true, false) as Node3D
	if shell == null:
		var body := machine.find_child("SystemBody", true, false) as MeshInstance3D
		return body.get_aabb().position.z if body != null else 0.0

	# A RING around the point, not the point itself, and the nearest face of the
	# lot. Aim a single ray at a socket and it goes through the opening and
	# reports whatever is 2.5 mm further in -- a number that is neither the panel
	# nor the connector. The ring clears the 16 x 4.8 mm mouth by about 2 mm on
	# every side and still lands well short of the phono row 20 mm away.
	var best := INF
	for ix in [-0.010, -0.005, 0.0, 0.005, 0.010]:
		for iy in [-0.004, 0.0, 0.004]:
			if absf(ix) < 0.009 and absf(iy) < 0.003:
				continue                    # inside the mouth
			best = minf(best, _first_face_z(machine, shell,
				Vector3(at.x + ix, at.y + iy, 0.0)))
	return best if is_finite(best) else NAN


## Where a ray from behind the machine first meets the shell, in machine-local z.
##
## Cast against the TRIANGLES rather than through the physics server, which
## measure-shell-panel-by-raycast's recipe uses. One ray needs no bodies, no
## physics frame and no holding the machine still, and a shell carries meshes
## Jolt will not take: SilverTrim builds a shape it rejects outright, one loud
## error per call, for a trim that could never be the panel anyway.
func _first_face_z(machine: Node3D, shell: Node3D, at: Vector3) -> float:
	var from: Vector3 = machine.to_global(Vector3(at.x, at.y, -0.5))
	var dir: Vector3 = (machine.to_global(Vector3(at.x, at.y, 0.5)) - from).normalized()
	var best := INF
	for n in shell.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var to_local := mi.global_transform.affine_inverse()
		var lf: Vector3 = to_local * from
		var ld: Vector3 = (to_local.basis * dir).normalized()
		if not mi.get_aabb().grow(0.001).intersects_ray(lf, ld):
			continue
		var faces := mi.mesh.get_faces()
		for i in range(0, faces.size() - 2, 3):
			var p: Variant = Geometry3D.ray_intersects_triangle(
				lf, ld, faces[i], faces[i + 1], faces[i + 2])
			if p == null:
				continue
			best = minf(best, machine.to_local(mi.global_transform * (p as Vector3)).z)
	return best


## How far the nearest phono socket on this machine is from a given x.
##
## Asked of the machine rather than written down, because the two bodies do not
## agree: the stand-in box puts its row at x = 0.082 with the serial socket 37 mm
## away, while the real shell's nearest jack -- red AUDIO_R at 0.0236 against the
## serial at 0.0440 -- leaves barely 20 mm. That is the hardware, not a spacing
## anyone chose, and it is why this asserts a clearance rather than a position.
##
## Only RcaPorts count. The serial socket is a LinkPort, a Port beside RcaPort
## rather than one of them, so it is never measured against itself -- it was
## once, when LinkPort extended RcaPort, and had to be left out by hand.
func _nearest_av_gap(machine: Node3D, x: float) -> float:
	var best := INF
	for n in machine.find_children("*", "Node3D", true, false):
		if n is RcaPort:
			best = minf(best, absf((n as Node3D).position.x - x))
	return best if is_finite(best) else INF


# -- The cable never power-cycles anybody -------------------------------------
# A console rebooting itself is not something a link cable does. GBATEK has the
# roles physical and live -- SIOCNT bit 2 is the SI terminal, "0=Parent,
# 1=Child" -- and the ID bits "undefined until the first transfer has
# completed", so they are a result of each transfer rather than a setting. Games
# are written to cope: the homebrew LinkCable library carries a timeout in
# "frames without receiving data from other player before marking them as
# disconnected", and 0xFFFF is the reserved value for a client that is not
# there. If a game cannot cope it shows a link error and the player decides.
#
# The room used to power-cycle a machine on two occasions, and both are gone:
#
#   meeting the cable for the first time -- a driver fault, not the hardware.
#   SIOCNT's id and slave bits are decided by the cable and were only refreshed
#   when the guest WROTE SIOCNT, which a game waiting on a menu does not do, so
#   a machine that booted with an empty socket stayed marked a slave for ever
#   and a slave never originates. mGBA fcf53f2ba. Measured after it: a lead
#   seated around a running pair carries 9.0 transfers a frame, nobody reset.
#
#   its seat moving -- real, and unsurvivable: move a playing pair's seats and
#   the traffic stops dead for 3600 frames. But a reset does not rescue that
#   session either, and it destroys anything else the machine was holding,
#   including a single-cartridge program that only exists in its RAM.
#
# So there is no reset path left, and this is the case that says so. It fails
# the moment one is reintroduced, which no functional assertion can do once the
# mechanism it watched is gone.
func _test_no_reset_path() -> void:
	var cable: LinkCable = load(CABLE_SCENE).instantiate()
	_ok(not cable.has_signal("machine_restarted"),
		"reset/the cable declares no machine_restarted signal")
	_ok(not cable.has_method("_restart"), "reset/and carries no _restart")
	var found := false
	for m: Dictionary in cable.get_method_list():
		if str(m.get("name", "")).contains("restart"):
			found = true
	_ok(not found, "reset/nor anything else named for one")
	cable.free()


# ---------------------------------------------------------------------------
# Every link lead against every link socket. The Game Gear, WonderSwan, Lynx and
# Neo Geo Pocket leads began as the Game Boy's and GBA's scenes under other names,
# which left all of them seating in all of those handhelds; the wire caught the
# mismatch only as a log line, with the cable sitting there looking connected.

## Socket scenes, each with the family its LinkPort (or subclass) must take.
const _LINK_SOCKETS := {
	# The original Game Boy's connector is the LARGE one; the Pocket and the Color
	# shrank it, and the Advance kept theirs.
	"res://Scenes/Objects/system_models/game_boy_primitive.tscn": "dmg_link_plug",
	"res://Scenes/Objects/system_models/game_boy_color_primitive.tscn": "link_plug",
	# The Advance's own keyed plug, which a Color's lead fits as well.
	"res://Scenes/Objects/system_models/game_boy_advance.tscn": "agb_link_plug",
	"res://Scenes/Objects/system_models/game_boy_advance_sp_primitive.tscn": "agb_link_plug",
	"res://Scenes/Objects/system_models/game_gear.tscn": "gg_link_plug",
	"res://Scenes/Objects/system_models/wonderswan.tscn": "ws_link_plug",
	"res://Scenes/Objects/system_models/atari_lynx.tscn": "comlynx_plug",
	"res://Scenes/Objects/system_models/neo_geo_pocket.tscn": "ngp_link_plug",
	"res://Scenes/Objects/system_models/virtual_boy_primitive.tscn": "vb_link_plug",
	"res://Scenes/Objects/cables/psx_link_port.tscn": "psx_link_plug",
	"res://Scenes/Objects/cables/saturn_link_port.tscn": "saturn_link_plug",
	"res://Scenes/Objects/cables/jag_link_port.tscn": "jag_link_plug",
	"res://Scenes/Objects/cables/ilink_port.tscn": "ilink_plug",
	# Not a machine with a CPU but a socket all the same: the Game Boy Printer's
	# EXT.IN is the Pocket's small socket (Nintendo: "the size of the Game Boy
	# Pocket's link cable socket (small)"), not the original Game Boy's.
	"res://Scenes/Objects/peripherals/gb_printer.tscn": "link_plug",
}

## Spawn id -> the family both its ends (and any junction) must be.
const _LINK_LEADS := {
	"link_cable": "agb_link_plug",
	"gb_link_cable": "link_plug",
	"dmg_link_cable": "dmg_link_plug",
	"gg_link_cable": "gg_link_plug",
	"ws_link_cable": "ws_link_plug",
	"comlynx_cable": "comlynx_plug",
	"ngp_link_cable": "ngp_link_plug",
	"vb_link_cable": "vb_link_plug",
	"psx_link_cable": "psx_link_plug",
	"saturn_link_cable": "saturn_link_plug",
	"jag_link_cable": "jag_link_plug",
	"ilink_cable": "ilink_plug",
}

## What the spawn menu offers each machine. The original Game Boy's card has the
## small lead as well, for the printer it also offers.
const _LINK_OFFERS := {
	"gb": ["dmg_link_cable", "gb_link_cable"], "gbc": "gb_link_cable", "gba": "link_cable", "gamegear": "gg_link_cable",
	"wonderswan": "ws_link_cable", "atarilynx": "comlynx_cable", "ngp": "ngp_link_cable",
	"virtualboy": "vb_link_cable",
	"psx": "psx_link_cable", "saturn": "saturn_link_cable", "atarijaguar": "jag_link_cable",
	"ps2": "ilink_cable",
}


func _link_nodes(root: Node, out: Array) -> void:
	if root is LinkPort or root is RcaPlug:
		out.append(root)
	for c: Node in root.get_children():
		_link_nodes(c, out)


func _test_every_lead_fits_only_its_own_machines() -> void:
	# The socket side: each machine wears a socket of its own family, and only one.
	var socket_family := {}
	for path: String in _LINK_SOCKETS:
		var node := (load(path) as PackedScene).instantiate()
		var found: Array = []
		_link_nodes(node, found)
		var ports := found.filter(func(n: Node) -> bool: return n is LinkPort)
		_eq(ports.size(), 1, "%s wears one link socket" % path.get_file())
		if ports.size() == 1:
			socket_family[path] = (ports[0] as LinkPort).connector
			_eq(socket_family[path], _LINK_SOCKETS[path], "%s takes %s" % [path.get_file(), _LINK_SOCKETS[path]])
		node.free()

	# The lead side: both ends, and a junction if it has one, are the one family.
	for id: String in _LINK_LEADS:
		var scene := ScenePersistence.load_scene(ScenePersistence.LEAD_SCENES.get(id))
		_ok(scene != null, "%s is a spawnable lead" % id)
		if scene == null:
			continue
		var cable := scene.instantiate()
		var found: Array = []
		_link_nodes(cable, found)
		var plugs := found.filter(func(n: Node) -> bool: return n is RcaPlug)
		_eq(plugs.size(), 2, "%s has two ends" % id)
		for n: Node in found:
			_eq(n.get("connector"), _LINK_LEADS[id], "%s: %s is %s" % [id, n.name, _LINK_LEADS[id]])
		# The whole matrix: a plug of this lead fits exactly the sockets of its
		# family -- and the one socket the hardware lets another family into, a
		# Color's small plug in an Advance, said here outright rather than read
		# back from Connectors.ALSO_FITS, so dropping that row goes red.
		for path: String in socket_family:
			var fits: bool = plugs.size() > 0 and Connectors.groups_of(str(plugs[0].get("connector"))).has(socket_family[path])
			var should: bool = _LINK_SOCKETS[path] == _LINK_LEADS[id] \
					or (_LINK_LEADS[id] == "link_plug" and _LINK_SOCKETS[path] == "agb_link_plug")
			_eq(fits, should, "%s %s %s" % [id, "fits" if should else "is refused by", path.get_file()])
		cable.free()

	# And the menu hands each machine its own lead.
	for sys: String in _LINK_OFFERS:
		var want: Array = _LINK_OFFERS[sys] if _LINK_OFFERS[sys] is Array else [_LINK_OFFERS[sys]]
		var got: Array = []
		for item: Dictionary in SpawnCatalog.items_for(sys):
			var spawn := str(item.get("spawn", ""))
			if _LINK_LEADS.has(spawn):
				_ok(want.has(spawn), "%s is offered %s, one of %s" % [sys, spawn, str(want)])
				got.append(spawn)
		for spawn: String in want:
			_ok(got.has(spawn), "%s is offered %s" % [sys, spawn])


# ---------------------------------------------------------------------------
# The DMG-14 adapter. The Color's lead is the small connector at both ends and
# the original Game Boy's socket is the large one, so a Color (or the Printer)
# reaches an original only through this: a large plug with a small socket in its
# back, which conducts as a lead's junction does.

const DMG_ADAPTER_SCENE := "res://Scenes/Objects/cables/gb_link_adapter.tscn"
const GBC_CABLE_SCENE := "res://Scenes/Objects/cables/gb_link_cable.tscn"


func _test_dmg_adapter_scene() -> void:
	var adapter := (load(DMG_ADAPTER_SCENE) as PackedScene).instantiate() as LinkAdapter
	_ok(adapter != null, "adapter/ the scene is a LinkAdapter")
	if adapter == null:
		return
	var found: Array = []
	_link_nodes(adapter, found)
	var plugs := found.filter(func(n: Node) -> bool: return n is RcaPlug)
	var ports := found.filter(func(n: Node) -> bool: return n is LinkPort)
	_eq(plugs.size(), 1, "adapter/ it has one plug and no cord")
	_eq(ports.size(), 1, "adapter/ and one socket")
	if plugs.size() == 1 and ports.size() == 1:
		_eq(plugs[0].get("connector"), "dmg_link_plug", "adapter/ the plug is the large one")
		_eq(ports[0].get("connector"), "link_plug", "adapter/ the socket takes the small one")
		_ok(adapter.junction_port() == ports[0], "adapter/ and that socket is its junction")
		# A port's +Z is the way out of what it is on: out of the BACK, which is
		# the plug's -Z, or a seated lead would come out through the large nose.
		var port := ports[0] as Node3D
		var out := port.transform.basis.z
		_ok(out.z < -0.9, "adapter/ the socket faces out of the back", "port +Z in the plug's frame %s" % str(out))
		_ok(port.position.z < 0.0, "adapter/ and sits behind the mating face", "%.1f mm" % (port.position.z * 1000.0))
		# Its key away from the adapter's own +Y, so a small plug's lettered face
		# lands on the GAME BOY face; turned about Y instead it lands on the other.
		_ok(port.transform.basis.y.y < -0.9, "adapter/ with the small plug's lettering on its GAME BOY side",
			"port +Y in the plug's frame %s" % str(port.transform.basis.y))
	_ok(ScenePersistence.LEAD_SCENES.has("gb_link_adapter"), "adapter/ a saved room can rebuild it")
	for sys: String in ["gb", "gbc"]:
		_ok(SpawnCatalog.items_for(sys).any(func(i: Dictionary) -> bool:
				return str(i.get("spawn", "")) == "gb_link_adapter"),
			"adapter/ the %s card offers it" % sys)
	adapter.free()


func _test_a_color_reaches_an_original_through_the_adapter() -> void:
	var sys_scene := load("res://Scenes/Objects/system.tscn") as PackedScene
	var dmg: Node3D = sys_scene.instantiate()
	dmg.systemid = "gb"
	dmg.name = "Dmg"
	dmg.position = Vector3(-0.4, 1, 0)
	add_child(dmg)
	var cgb: Node3D = sys_scene.instantiate()
	cgb.systemid = "gbc"
	cgb.name = "Cgb"
	cgb.position = Vector3(0.4, 1, 0)
	add_child(cgb)
	var adapter: LinkAdapter = load(DMG_ADAPTER_SCENE).instantiate()
	add_child(adapter)
	var lead: LinkCable = load(GBC_CABLE_SCENE).instantiate()
	add_child(lead)
	await get_tree().process_frame
	await get_tree().process_frame

	var dmg_port := dmg.find_child("LinkPort", true, false) as LinkPort
	var cgb_port := cgb.find_child("LinkPort", true, false) as LinkPort
	_ok(dmg_port != null and cgb_port != null, "adapter/ both handhelds wear a socket")
	if dmg_port == null or cgb_port == null:
		for n: Node in [dmg, cgb, adapter, lead]:
			n.queue_free()
		return
	_eq(dmg_port.connector, "dmg_link_plug", "adapter/ the original's socket is the large one")
	_eq(cgb_port.connector, "link_plug", "adapter/ the Color's the small one")
	var small := lead.get_node("PlugB0") as RcaPlug
	var large := adapter.get_node("PlugB0") as RcaPlug
	# What a snap zone filters on: its snap_require, as a group the plug is in.
	_ok(not small.is_in_group(dmg_port.snap_require), "adapter/ the Color's lead is refused by the original")
	_ok(large.is_in_group(dmg_port.snap_require), "adapter/ the adapter is taken by it")
	_ok(not large.is_in_group(cgb_port.snap_require), "adapter/ and refused by the Color")
	_ok(small.is_in_group(adapter.junction_port().snap_require), "adapter/ which takes the Color's lead")

	dmg_port.pick_up_object(large)
	cgb_port.pick_up_object(lead.get_node("PlugA0"))
	adapter.junction_port().pick_up_object(small)
	await get_tree().process_frame
	await get_tree().process_frame
	lead._resolve()
	adapter._resolve()

	for spec in [[lead, "the Color's lead"], [adapter, "the adapter"]]:
		var bus: Array = spec[0].linked_machines()
		_eq(bus.size(), 2, "adapter/ %s states a bus of two" % spec[1])
		_ok(bus.any(func(e: Dictionary) -> bool: return e.get("machine") == dmg)
				and bus.any(func(e: Dictionary) -> bool: return e.get("machine") == cgb),
			"adapter/ %s puts the original and the Color on it" % spec[1])
	_eq((adapter.held_machines() as Array).size(), 2, "adapter/ the bus is joined, by the head")
	_eq((lead.held_machines() as Array).size(), 0, "adapter/ and once: the lead in it is not the head")
	_eq(cgb.net_link_bus().size(), 2, "adapter/ netplay's sweep finds the original from the Color")

	# Saved as a junction's is: by the lead the socket is on.
	var seat := {}
	for s: Dictionary in lead.seating():
		if s.get("plug") == small:
			seat = s
	_ok(seat.get("device") == adapter, "adapter/ a plug in it is saved against the adapter")
	_ok(CompositeCable.port_named(adapter, str(seat.get("port", ""))) == adapter.junction_port(),
		"adapter/ and found again on load")

	# Out of the original: nothing joined, by either.
	_pull(dmg_port)
	await get_tree().process_frame
	adapter._resolve()
	_eq((adapter.linked_machines() as Array).size(), 0, "adapter/ pulled, it joins nothing")
	_eq((adapter.held_machines() as Array).size(), 0, "adapter/ and holds nothing")
	_eq((lead.held_machines() as Array).size(), 0, "adapter/ nor does the lead in it")

	for n: Node in [dmg, cgb, adapter, lead]:
		n.queue_free()
	await get_tree().process_frame


# A Color's lead in an Advance, as on the hardware, and an Advance's lead kept
# out of a Color by its key -- through the real sockets, not the connector table.
func _test_a_color_lead_goes_into_an_advance() -> void:
	var sys_scene := load("res://Scenes/Objects/system.tscn") as PackedScene
	var agb: Node3D = sys_scene.instantiate()
	agb.systemid = "gba"
	agb.position = Vector3(-0.4, 1, 2)
	add_child(agb)
	var cgb: Node3D = sys_scene.instantiate()
	cgb.systemid = "gbc"
	cgb.position = Vector3(0.4, 1, 2)
	add_child(cgb)
	var color_lead: LinkCable = load(GBC_CABLE_SCENE).instantiate()
	add_child(color_lead)
	var agb_lead: LinkCable = load(CABLE_SCENE).instantiate()
	add_child(agb_lead)
	await get_tree().process_frame
	await get_tree().process_frame

	var agb_port := agb.find_child("LinkPort", true, false) as LinkPort
	var cgb_port := cgb.find_child("LinkPort", true, false) as LinkPort
	_ok(agb_port != null and cgb_port != null, "agb/ both handhelds wear a socket")
	if agb_port != null and cgb_port != null:
		var small := color_lead.get_node("PlugA0") as RcaPlug
		var keyed := agb_lead.get_node("PlugA0") as RcaPlug
		_ok(small.is_in_group(agb_port.snap_require), "agb/ a Color's lead fits an Advance")
		_ok(not keyed.is_in_group(cgb_port.snap_require), "agb/ an Advance's lead does not fit a Color")
		agb_port.pick_up_object(small)
		cgb_port.pick_up_object(color_lead.get_node("PlugB0"))
		await get_tree().process_frame
		await get_tree().process_frame
		color_lead._resolve()
		_ok(agb_port.picked_up_object == small, "agb/ seated in the Advance")
		var bus: Array = color_lead.linked_machines()
		_ok(bus.size() == 2 and bus.any(func(e: Dictionary) -> bool: return e.get("machine") == agb)
				and bus.any(func(e: Dictionary) -> bool: return e.get("machine") == cgb),
			"agb/ and the Color's lead puts the Advance and the Color on one wire")
	for n: Node in [agb, cgb, color_lead, agb_lead]:
		n.queue_free()
	await get_tree().process_frame


# ---------------------------------------------------------------------------
# The PlayStation 2's i.LINK -- a bus, not a pair.
#
# A PlayStation lead's shape at each end, but 1394 puts every node on the wire
# on one bus, and a hub joins everything plugged into it. So what these check is
# the walk ILinkBus does through hubs, with real consoles, real sockets and real
# seating, and that netplay's sweep (RetroSystem.net_link_bus) sees the whole bus
# rather than one cord of it.

const ILINK_CABLE_SCENE := "res://Scenes/Objects/cables/ilink_cable.tscn"
const ILINK_HUB_SCENE := "res://Scenes/Objects/cables/ilink_hub.tscn"


func _test_ilink_plug_gating() -> void:
	var port := ILinkPort.new()
	add_child(port)
	var plug := _link_plug("ilink_plug")
	add_child(plug)
	var psx_port := PsxLinkPort.new()
	add_child(psx_port)
	var psx_plug := _link_plug("psx_link_plug")
	add_child(psx_plug)

	_eq(port.connector, plug.connector, "the i.LINK port and plug name the same group")
	_eq(port.connector, "ilink_plug", "the group is ilink_plug")
	_eq(port.snap_require, port.connector, "the socket requires that group to snap")
	# Both directions, because ILinkPort EXTENDS PsxLinkPort.
	_ok(port.connector != psx_plug.connector, "an i.LINK socket does not take a PlayStation plug")
	_ok(psx_port.connector != plug.connector, "nor a PlayStation socket an i.LINK plug")
	# What RetroSystem._link_cables sweeps. A PlayStation plug is not in it; an
	# i.LINK plug must be, or a hub's far consoles drop out of a netplay group.
	_ok(plug.is_in_group(LinkPlug.ANY_GROUP), "an i.LINK plug is one netplay's lead sweep can see")

	for n: Node in [port, plug, psx_port, psx_plug]:
		n.queue_free()


func _test_ilink_is_spawnable() -> void:
	var lead := false
	var hub := false
	for item: Dictionary in SpawnCatalog.items_for("ps2"):
		var spawn := str(item.get("spawn", ""))
		lead = lead or spawn == "ilink_cable"
		hub = hub or spawn == "ilink_hub"
	_ok(lead, "an i.LINK cable is offered under the PlayStation 2")
	_ok(hub, "and so is an i.LINK hub")
	var stray := false
	for item: Dictionary in SpawnCatalog.items_for("psx"):
		var spawn := str(item.get("spawn", ""))
		stray = stray or spawn == "ilink_cable" or spawn == "ilink_hub"
	_ok(not stray, "and neither under the PlayStation")
	_ok(ScenePersistence.LEAD_SCENES.has("ilink_cable"), "a saved room can rebuild the lead")
	_ok(ScenePersistence.PLAIN_SCENES.has("ilink_hub"), "and the hub")


func _test_ilink_socket_follows_the_hardware() -> void:
	var sys_scene := load("res://Scenes/Objects/system.tscn") as PackedScene
	if sys_scene == null:
		_ok(false, "the machine scene loads")
		return
	var ps2: Node3D = sys_scene.instantiate()
	ps2.systemid = "ps2"
	add_child(ps2)
	var psx: Node3D = sys_scene.instantiate()
	psx.systemid = "psx"
	add_child(psx)
	await get_tree().process_frame
	await get_tree().process_frame

	var on_ps2 := ILinkPort.on(ps2)
	_ok(on_ps2 != null, "a PlayStation 2 wears an i.LINK socket")
	_ok(ps2.find_child("PsxLinkPort", true, false) == null, "and not a PlayStation serial socket")
	_ok(ILinkPort.on(psx) == null, "a PlayStation does not wear an i.LINK socket")
	if on_ps2 != null:
		_eq(on_ps2.get_machine(), ps2, "the socket belongs to the PlayStation 2 it is on")
		_eq(on_ps2.get_hub(), null, "and to no hub")
		_eq(on_ps2.link_port, 0, "it is link port 0, the one the core attaches")

	ps2.queue_free()
	psx.queue_free()
	await get_tree().process_frame


func _test_ilink_hub_scene() -> void:
	var hub: ILinkHub = load(ILINK_HUB_SCENE).instantiate()
	add_child(hub)
	var psx_lead: Node3D = load(PSX_CABLE_SCENE).instantiate()
	add_child(psx_lead)
	var lead: Node3D = load(ILINK_CABLE_SCENE).instantiate()
	add_child(lead)
	await get_tree().process_frame

	var ports := hub.sockets()
	_eq(ports.size(), ILinkHub.PORT_COUNT, "a hub has six sockets")
	_eq(ILinkHub.PORT_COUNT, 6, "six, the most a PlayStation 2 game puts on one bus")
	_ok(hub.is_in_group("spawned"), "a hub is saved with the room")
	for port in ports:
		_eq(port.get_machine(), null, "%s belongs to no machine" % port.name)
		_eq(port.get_hub(), hub, "%s belongs to the hub" % port.name)
		# What a lead's save names as the owner of the socket it is in.
		_eq(port.get_device(), hub, "%s is saved against the hub" % port.name)
		_ok(port.can_preview(lead.get_node("PlugA0")), "%s takes an i.LINK plug" % port.name)
		_ok(not port.can_preview(psx_lead.get_node("PlugA0")), "%s refuses a PlayStation plug" % port.name)
		# Facing, measured in the hub's frame: a socket's +Z points where a plug
		# arrives FROM, which has to be out of the box. Authored inside out, this
		# is negative -- a symmetric recess would render the same either way.
		var out_of_box: float = hub.to_local(port.global_position + port.global_basis.z).z \
			- hub.to_local(port.global_position).z
		_ok(out_of_box > 0.9, "%s faces out of the hub" % port.name, "local +Z step %.3f" % out_of_box)

	# And a seated plug's shell lies OUTSIDE the box, which is what a player sees.
	var plug := lead.get_node("PlugA0") as RigidBody3D
	ports[0].pick_up_object(plug)
	await get_tree().physics_frame
	await get_tree().process_frame
	var shell := plug.get_node("PlugTip") as Node3D
	var shell_z := hub.to_local(shell.global_position).z
	_ok(shell_z > 0.0425, "a seated plug's shell stands outside the hub", "shell at z %.4f" % shell_z)
	_ok(hub.get_collision_exceptions().has(plug), "and does not shove the hub it is in")
	ports[0].drop_object()
	await get_tree().process_frame
	_ok(not hub.get_collision_exceptions().has(plug), "pulled, it collides with the hub again")

	for n: Node in [hub, psx_lead, lead]:
		n.queue_free()
	await get_tree().process_frame


## Pull a plug and keep it pulled. A plug let go of is fair game for any empty
## socket whose 60 mm zone it is in -- a hub's are 20 mm apart -- and that
## socket's next _process teleports it in, before a move away can register
## (area membership only updates on the physics step). So the test does what
## av_suite's `_unplug` does for the same reason: the plug is made ungrabbable.
## Re-enable it before seating it anywhere again.
func _pull(port: XRToolsSnapZone) -> void:
	var plug := port.picked_up_object as XRToolsPickable
	port.drop_object()
	if plug != null:
		plug.enabled = false
		plug.freeze = true


## Three real PlayStation 2s, one hub, three leads: one bus of three.
func _test_ilink_bus_through_a_hub() -> void:
	var sys_scene := load("res://Scenes/Objects/system.tscn") as PackedScene
	if sys_scene == null:
		return
	var consoles: Array[Node3D] = []
	for k in range(3):
		var ps2: Node3D = sys_scene.instantiate()
		ps2.systemid = "ps2"
		ps2.name = "PS2_%d" % k
		add_child(ps2)
		consoles.append(ps2)
	var hub: ILinkHub = load(ILINK_HUB_SCENE).instantiate()
	add_child(hub)
	var leads: Array[ILinkCable] = []
	for k in range(3):
		var lead: ILinkCable = load(ILINK_CABLE_SCENE).instantiate()
		lead.name = "ILinkLead_%d" % k
		add_child(lead)
		leads.append(lead)
	await get_tree().process_frame
	await get_tree().process_frame

	var hub_ports := hub.sockets()
	for k in range(3):
		var socket := ILinkPort.on(consoles[k])
		socket.pick_up_object(leads[k].get_node("PlugA0"))
		hub_ports[k].pick_up_object(leads[k].get_node("PlugB0"))
	await get_tree().process_frame
	for lead in leads:
		lead._resolve()

	for k in range(3):
		_eq((leads[k].linked_machines() as Array).size(), 3,
			"lead %d states the whole three-console bus, not its own pair" % k)
	var bus: Array = consoles[2].net_link_bus()
	_eq(bus.size(), 3, "netplay's sweep finds the whole bus from any console")
	for ps2 in consoles:
		_ok(bus.any(func(e: Dictionary) -> bool: return e.get("machine") == ps2),
			"and %s is on it" % ps2.name)
	_eq((leads[0].held_machines() as Array).size(), 3, "and the bus is joined, not just described")
	var heads := PackedStringArray()
	for lead in leads:
		heads.append(String((lead.linked_machines()[0] as Dictionary)["machine"].name))
	_ok(heads[0] == heads[1] and heads[1] == heads[2], "every lead names the same bus head",
		", ".join(heads))

	# A core restarting rejoins every lead that touches its console, and on a hub
	# that is every spoke of one bus. Each rejoin is a reset for every console on
	# the wire, so it has to happen once, not once per lead.
	var before := ILinkBus.joins
	consoles[0].net_refresh_link_cables()
	_eq(ILinkBus.joins - before, 1, "a console restarting on a hub rejoins its bus once, not per spoke")
	_eq((leads[2].held_machines() as Array).size(), 3, "and the bus is whole after it")
	await get_tree().process_frame
	before = ILinkBus.joins
	consoles[1].net_refresh_link_cables()
	_eq(ILinkBus.joins - before, 1, "and a later restart still rejoins it")

	# One spoke pulled at the hub: the other two are still a bus.
	_pull(hub_ports[1])
	await get_tree().process_frame
	leads[1]._resolve()
	_eq((leads[0].linked_machines() as Array).size(), 2, "pulling one spoke leaves a bus of two")
	_eq((leads[1].linked_machines() as Array).size(), 0, "and the pulled lead joins nothing")
	_eq((leads[1].held_machines() as Array).size(), 0, "nor holds anything")
	_eq((leads[2].held_machines() as Array).size(), 2, "and the two left are joined as two")
	_eq(consoles[1].net_link_bus().size(), 0, "the unplugged console is on no bus")

	# Down to one console on the hub: a bus of one is no bus.
	_pull(hub_ports[2])
	await get_tree().process_frame
	leads[2]._resolve()
	_eq((leads[0].linked_machines() as Array).size(), 0, "one console on a hub is on no bus")
	_eq((leads[0].held_machines() as Array).size(), 0, "and holds none")

	var all: Array = []
	all.append_array(consoles)
	all.append(hub)
	all.append_array(leads)
	for n: Node in all:
		n.queue_free()
	await get_tree().process_frame


## Two hubs joined by a lead are one bus, and a plain lead is still a pair.
func _test_ilink_hubs_chain_and_pairs_still_pair() -> void:
	var sys_scene := load("res://Scenes/Objects/system.tscn") as PackedScene
	if sys_scene == null:
		return
	var consoles: Array[Node3D] = []
	for k in range(4):
		var ps2: Node3D = sys_scene.instantiate()
		ps2.systemid = "ps2"
		ps2.name = "ChainPS2_%d" % k
		add_child(ps2)
		consoles.append(ps2)
	var hub_a: ILinkHub = load(ILINK_HUB_SCENE).instantiate()
	var hub_b: ILinkHub = load(ILINK_HUB_SCENE).instantiate()
	add_child(hub_a)
	add_child(hub_b)
	var leads: Array[ILinkCable] = []
	for k in range(4):
		var lead: ILinkCable = load(ILINK_CABLE_SCENE).instantiate()
		add_child(lead)
		leads.append(lead)
	await get_tree().process_frame
	await get_tree().process_frame

	# Consoles 0 and 1 on hub A, console 2 on hub B, hub A to hub B.
	var sock := func(i: int) -> ILinkPort:
		return ILinkPort.on(consoles[i])
	(sock.call(0) as ILinkPort).pick_up_object(leads[0].get_node("PlugA0"))
	hub_a.sockets()[0].pick_up_object(leads[0].get_node("PlugB0"))
	(sock.call(1) as ILinkPort).pick_up_object(leads[1].get_node("PlugA0"))
	hub_a.sockets()[1].pick_up_object(leads[1].get_node("PlugB0"))
	(sock.call(2) as ILinkPort).pick_up_object(leads[2].get_node("PlugA0"))
	hub_b.sockets()[0].pick_up_object(leads[2].get_node("PlugB0"))
	hub_a.sockets()[5].pick_up_object(leads[3].get_node("PlugA0"))
	hub_b.sockets()[5].pick_up_object(leads[3].get_node("PlugB0"))
	await get_tree().process_frame
	for lead in leads:
		lead._resolve()
	_eq((leads[3].linked_machines() as Array).size(), 3,
		"a lead between two hubs carries both hubs' consoles")
	_eq(consoles[0].net_link_bus().size(), 3, "and netplay sees one bus of three")
	_eq(consoles[3].net_link_bus().size(), 0, "a console on no lead is on no bus")

	# Unhook hub B's console and the hub link; cable 0 and 1 stay on hub A. Then a
	# plain lead between console 2 and console 3 is its own, separate pair.
	for lead in [leads[2], leads[3]]:
		for plug_name in ["PlugA0", "PlugB0"]:
			var plug := lead.get_node(plug_name) as RcaPlug
			var at := plug.seated_port()
			if at != null:
				_pull(at)
	await get_tree().process_frame
	for plug_name in ["PlugA0", "PlugB0"]:
		(leads[2].get_node(plug_name) as XRToolsPickable).enabled = true
	(sock.call(2) as ILinkPort).pick_up_object(leads[2].get_node("PlugA0"))
	(sock.call(3) as ILinkPort).pick_up_object(leads[2].get_node("PlugB0"))
	await get_tree().process_frame
	for lead in leads:
		lead._resolve()
	_eq(consoles[2].net_link_bus().size(), 2, "a lead between two consoles is a pair")
	_ok(consoles[2].net_link_bus().any(func(e: Dictionary) -> bool: return e.get("machine") == consoles[3]),
		"of those two consoles")
	_eq(consoles[0].net_link_bus().size(), 2, "and the hub's bus is its own two")
	_ok(not consoles[0].net_link_bus().any(func(e: Dictionary) -> bool: return e.get("machine") == consoles[2]),
		"with nothing of the pair's on it")

	var all: Array = []
	all.append_array(consoles)
	all.append_array([hub_a, hub_b])
	all.append_array(leads)
	for n: Node in all:
		n.queue_free()
	await get_tree().process_frame


## A link plug of `connector`, as a lead's scene makes one: every link lead is a
## LinkPlug and differs only in what it is.
func _link_plug(connector: String) -> LinkPlug:
	var plug := LinkPlug.new()
	plug.connector = connector
	return plug


## A console's serial-style link socket taking `connector`, as its scene makes one.
func _psx_port(connector: String) -> PsxLinkPort:
	var port := PsxLinkPort.new()
	port.connector = connector
	return port


## A socket's family has to be in its own SCENE, not only in its script's _init.
## Exporting converts scenes to binary, and for a node that instances another
## scene and swaps its script the converter writes the base class's default
## `connector` (a phono plug) over what _init set -- so every exported build had
## the Color, the Printer and every other socket below refusing its own lead,
## while every run from source, these tests included, saw them right. Read off
## the scene state, which is what the export keeps.
const SOCKET_SCENES := {
	"res://Scenes/Objects/cables/coax_port.tscn": "coax_plug",
	"res://Scenes/Objects/cables/ethernet_port.tscn": "ethernet_plug",
	"res://Scenes/Objects/cables/ilink_port.tscn": "ilink_plug",
	"res://Scenes/Objects/cables/link_port.tscn": "link_plug",
	"res://Scenes/Objects/cables/dmg_link_port.tscn": "dmg_link_plug",
	"res://Scenes/Objects/cables/psx_link_port.tscn": "psx_link_plug",
	"res://Scenes/Objects/cables/trs_port.tscn": "trs_plug",
	"res://Scenes/Objects/cables/vga_port.tscn": "vga_plug",
	"res://Scenes/Objects/cables/hdmi_port.tscn": "hdmi_plug",
	"res://Scenes/Objects/cables/dmg_dc_port.tscn": "barrel_3_5x1_35",
	"res://Scenes/Objects/cables/gbc_dc_port.tscn": "eiaj_01",
	"res://Scenes/Objects/cables/nds_dc_port.tscn": "ext2_plug",
	"res://Scenes/Objects/cables/dsi_dc_port.tscn": "dsi_dc_plug",
	"res://Scenes/Objects/cables/psp_dc_port.tscn": "eiaj_02",
	"res://Scenes/Objects/cables/gg_dc_port.tscn": "eiaj_03",
}


func _test_sockets_write_their_connector() -> void:
	for path: String in SOCKET_SCENES:
		var state := (load(path) as PackedScene).get_state()
		var written := ""
		for i in state.get_node_property_count(0):
			if state.get_node_property_name(0, i) == &"connector":
				written = str(state.get_node_property_value(0, i))
		_eq(written, SOCKET_SCENES[path], "%s writes its connector in the scene" % path.get_file())


## A scene that instances one of these sockets is converted the same way, and
## the socket arrives with the declared default no matter what its own scene says.
## That default is Port's "" now, and was RcaPort's phono before Port existed, so
## arrive both ways here: each socket must still ask for its own plug, and the
## Game Boy's, whose family was set on purpose, must keep it.
func _test_a_baked_default_still_takes_its_own_plug() -> void:
	for baked: String in ["", Connectors.PHONO]:
		for path: String in SOCKET_SCENES:
			var port := (load(path) as PackedScene).instantiate() as Port
			var meant := port.connector
			if path.get_file() != "dmg_link_port.tscn":
				port.connector = baked
			add_child(port)
			await get_tree().process_frame
			_eq(port.snap_require, meant, "%s arriving with the default %s asks for %s"
				% [path.get_file(), "\"\"" if baked.is_empty() else baked, meant])
			port.queue_free()


## Every handheld whose adapter RetroXR-models builds has its DC IN socket: a
## DcInPort asking for that adapter's plug, standing on a face of the body (the
## zone on the face, as every socket's is) with its +Z pointing straight out of
## it, so a seated plug sits outside the shell. The Game Boy Advance has none (its
## adapter takes the battery cover's place) and the SP's is its EXT.2 socket.
const DC_IN := {
	"res://Scenes/Objects/system_models/game_boy_primitive.tscn": "barrel_3_5x1_35",
	"res://Scenes/Objects/system_models/game_boy_color_primitive.tscn": "eiaj_01",
	"res://Scenes/Objects/system_models/nds_primitive.tscn": "ext2_plug",
	"res://Scenes/Objects/system_models/n3ds_primitive.tscn": "dsi_dc_plug",
	"res://Scenes/Objects/system_models/psp_primitive.tscn": "eiaj_02",
	"res://Scenes/Objects/system_models/game_gear.tscn": "eiaj_03",
	"res://Scenes/Objects/system_models/ngage_primitive.tscn": "barrel_3_5x1_35",
	"res://Scenes/Objects/system_models/ngage_qd_primitive.tscn": "barrel_3_5x1_35",
}


func _test_handhelds_take_their_adapter() -> void:
	for path: String in DC_IN:
		var model: Node3D = load(path).instantiate()
		add_child(model)
		await get_tree().process_frame
		var port := model.get_node_or_null("DcInPort") as Port
		var body := model.get_node_or_null("HandheldBody") as MeshInstance3D
		_ok(port != null and body != null and body.mesh is BoxMesh,
			"%s has a DcInPort and a box body" % path.get_file())
		if port == null or body == null or not body.mesh is BoxMesh:
			model.queue_free()
			continue
		_eq(port.snap_require, DC_IN[path], "%s's DC IN asks for its adapter's plug" % path.get_file())
		# In the body's frame: the zone on one face, within half a millimeter, and
		# +Z along that face's outward normal.
		var half := (body.mesh as BoxMesh).size / 2.0
		var local := body.global_transform.affine_inverse() * port.global_transform
		var out := local.basis.z.normalized()
		var axis := out.abs().max_axis_index()
		_ok(absf(out[axis]) > 0.999, "%s's DC IN looks square out of a face" % path.get_file(),
			"its +Z is %s" % out)
		_ok(absf(local.origin[axis] - signf(out[axis]) * half[axis]) < 0.0005,
			"%s's DC IN stands on the face it looks out of" % path.get_file(),
			"at %s on a body %s" % [local.origin, half * 2.0])
		for other: int in 3:
			if other != axis:
				_ok(absf(local.origin[other]) < half[other],
					"%s's DC IN is inside that face's edges" % path.get_file(),
					"at %s on a body %s" % [local.origin, half * 2.0])
		model.queue_free()
		await get_tree().process_frame
