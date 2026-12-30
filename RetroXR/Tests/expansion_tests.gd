## Console-expansion self-tests — the 64DD under an N64, the Mega-CD under a Mega
## Drive, the 32X on top of it. Headless, no core, no ROM, no headset.
##
##     "$godot" --headless --path RetroXR res://Tests/expansion_tests.tscn
##     "$godot" --headless --path RetroXR res://Tests/expansion_tests.tscn -- --only=tower
##
## Exits 0 when everything passes, 1 otherwise, so it can gate a commit.
##
## These need REAL objects in the tree — snap zones, grab points, measured
## bodies — which is why they are here and not in system_tests.gd, whose whole
## method is building RetroSystem with .new() and never adding it.
##
## Groups:
##   fit/     which unit accepts which console, and refuses everything else
##   join/    bolting a console on and taking it off, from both sides
##   builtin/ a model with the Expansion Pak's memory built in
##   tower/   Mega Drive + Mega-CD + 32X, assembled in both directions
##   media/   the unit's own bay, and which media the assembled machine boots from
##   launch/  which core the combination resolves to, and its pinned options
##   sgb/     the Super Game Boy adapters: the pairing they hand bsnes, the two
##            cartridges that make them different machines, and the BIOS gate
##   sufami/  the Sufami Turbo: two bays that do not alias, wells that line up
##            with the holes cut for them, and the Multi-Cart Link pairing
##   disk/    the 64DD's real shells: drive, development unit and disk, and which
##            dumps get the blue development shell
##   saturn/  a Saturn's own System Memory, its Backup RAM Cartridge, the slot
##            behind the lid, and staging the cartridge into Beetle Saturn
##   three_do/ a 3DO's own NVRAM, and staging it into the file Opera keeps it in
##   saturncart/ the Extended RAM and ROM cartridges that share that slot: what
##            each pins on Beetle and YabaSanshiro, the core a ROM cartridge
##            needs, and the dump gate
##   vcdcard/ the Saturn's Video CD Card: a socket of its own in the back panel,
##            in beside a cartridge and staying in when the cartridge comes out
##   segacd2/ the Sega CD Model 2 stand-in: a Genesis seated against its drive's
##            wall whatever its width, its lid and disc seat, the Model 1's spacer,
##            and the LINE OUT carrying the console (through the connector, or the
##            mixing lead from a Model 1's PHONES)
##   markets/ a mod's shell for a unit with another market's molding: a unit of
##            that market wears its own, at its own size, by its own tongue
##   passslot/ the Memory Track in the Jaguar CD's cartridge slot: its own bay, not the
##            disc's, bolted with the unit, the core option, the disc's boot, the save
##   voice/   The Voice of Odyssey 2: the game in its slot boots, its slider is the core's
##            voice volume (0 without the unit), the notice with no samples, the save
##   lead/    the units on a cord (MOUNT_LEAD): the C64's Datasette and 1541, their
##            sockets on the console, joined by the plug and parted by pulling it,
##            the kinds each bay takes, the boot order and the saved plug
##   serial/  the serial-bus drives' cable, a 6-pin DIN at both ends: the drive's two
##            SERIAL sockets, joined only with one end in the computer and the other in
##            the drive, parted by pulling either, either end in either socket, the
##            Datasette still hardwired, the saved `unit_end`, an old save's migration,
##            the seat on the wire (EV_RCA_PLUG named by the unit); the A1000
##            keyboard's coiled cord, the same with a 4P4C in its own jack
##   body/    the built bodies the Commodore units wear with no mod (UnitBody): their
##            parts and empties, their sizes and triangles, the doors' travel, a disk
##            clear of the VIC-1541's open door, and a mod's shell replacing the body
extends "res://Tests/test_suite.gd"

const SYSTEM_SCENE := preload("res://Scenes/Objects/system.tscn")
const EXPANSION_SCENE := preload("res://Scenes/Objects/expansion.tscn")
const CART_SCENE := preload("res://Scenes/Objects/media/cartridge.tscn")

var _only := ""
var _spawned: Array[Node] = []


func _ready() -> void:
	suite_tag = "exp"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
	get_tree().create_timer(180.0).timeout.connect(func() -> void:
		print("[exp] TIMED OUT")
		get_tree().quit(1))
	await _run()
	_finish()


func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _want(group: String) -> bool:
	return _only.is_empty() or _only == group


# ── fixtures ──────────────────────────────────────────────────────────────────


## A console in the tree, on the plain box — every platform below has one, and
## the port is measured off whatever body the model turned out to have.
func _console(systemid: String) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = systemid
	sys.position = Vector3(_spawned.size() * 2.0, 1, 0)
	sys.freeze = true
	add_child(sys)
	sys.add_to_group("spawned")
	_spawned.append(sys)
	await _wait(30)
	return sys


## A console built the way a save restore builds one — the flag set before
## add_child, exactly like scene_persistence.gd sets it, so a default-occupant
## accessory (the N64's Jumper Pak) does not seed itself on top of whatever the
## save's own restore_expansion call is about to seat.
func _restored_console(systemid: String) -> RetroSystem:
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = systemid
	sys.begin_restore()
	sys.position = Vector3(_spawned.size() * 2.0, 1, 0)
	sys.freeze = true
	add_child(sys)
	sys.add_to_group("spawned")
	_spawned.append(sys)
	await _wait(30)
	return sys


## `variant`: the market or color its row was held for, given before it enters.
func _unit(expansion_id: String, variant := "") -> RetroExpansion:
	var unit := EXPANSION_SCENE.instantiate() as RetroExpansion
	unit.expansion_id = expansion_id
	SystemModelRegistry.set_variant_of(unit, variant)
	unit.position = Vector3(_spawned.size() * 2.0, 1, 0)
	unit.freeze = true
	add_child(unit)
	unit.add_to_group("spawned")
	_spawned.append(unit)
	await _wait(10)
	return unit


func _cart(systemid: String, path: String, title := "") -> Node3D:
	var cart := CART_SCENE.instantiate() as Node3D
	cart.systemid = systemid
	cart.rom_path = path
	cart.game_label = title
	cart.position = Vector3(0, 3, 0)
	cart.freeze = true
	add_child(cart)
	_spawned.append(cart)
	await _wait(10)
	return cart


## The albedo a disk's model shows in its material named `mat_name`, override
## and all; an impossible color when the model has no such material.
func _disk_color(cart: Node3D, mat_name: String) -> Color:
	var model := cart.get_node_or_null("CartModel")
	if model == null:
		return Color(-1, -1, -1)
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for s in (mi.mesh.get_surface_count() if mi.mesh != null else 0):
			var mat := mi.get_active_material(s) as BaseMaterial3D
			if mat != null and mat.resource_name == mat_name:
				return mat.albedo_color
	return Color(-1, -1, -1)


func _run_voice() -> void:
	_ok(ForcedCoreOptions.odyssey2_voice("o2em", "odyssey2", -1.0) == {"o2em_voice_volume": "0"}
			and ForcedCoreOptions.odyssey2_voice("o2em", "odyssey2", 0.72) == {"o2em_voice_volume": "70"}
			and ForcedCoreOptions.odyssey2_voice("o2em", "odyssey2", 1.0) == {"o2em_voice_volume": "100"},
		"voice/ the core's steps of 5, and 0 with no unit")
	_ok(ForcedCoreOptions.odyssey2_voice("genesis_plus_gx", "genesis", 1.0).is_empty(), "voice/ no other core is told")
	_ok(_spawn_card_has("odyssey2", "odyssey2_voice"), "voice/ it is on the Odyssey 2's card")
	var o2 := await _console("odyssey2")
	_ok(o2.all_forced_options("o2em").get("o2em_voice_volume") == "0", "voice/ a bare console has no voice")
	var unit := await _unit("odyssey2_voice")
	var slide := unit.get_node_or_null(ExpansionSlide.NODE) as VRSlider
	_ok(slide != null and is_equal_approx(slide.value, 0.7), "voice/ it has a slider, at 0.7")
	if slide == null:
		return
	await _bolt(o2, unit)
	_ok(o2.expansion_ids() == ["odyssey2_voice"], "voice/ joined to the console (got %s)" % [o2.expansion_ids()])
	slide.set_value(0.5)
	_ok(o2.all_forced_options("o2em").get("o2em_voice_volume") == "50", "voice/ the slider is the volume")
	var cart := await _cart("odyssey2", "/roms/odyssey2/K.C. Munchkin.bin")
	_ok(unit._accepts_media(cart), "voice/ its slot takes a cartridge")
	unit.restore_media_in_slot(cart)
	await _wait(5)
	o2.expansion_launch().apply_expansion_launch()
	_ok(o2.rom_path == "/roms/odyssey2/K.C. Munchkin.bin" and str(o2.expansion_boot().get("core", "")) == "o2em",
		"voice/ the game in its slot boots on o2em (got %s)" % o2.rom_path)
	var folder := FirmwareRequirements.destination("o2em", "voice")
	if not DirAccess.dir_exists_absolute(folder):
		_ok(o2.expansion_launch().launch_notices.size() == 1, "voice/ with no samples, that is said")
	var sp := ScenePersistence.new()
	var rec: Dictionary = sp.serialize_node(unit, 2, {o2: 1, unit: 2, cart: 3})
	_ok(rec.get("media") == 3 and rec.has("articulated"), "voice/ the game and the slider are saved")
	var back := await _unit("odyssey2_voice")
	sp._restore_articulated_controls(back, JSON.parse_string(JSON.stringify(rec.get("articulated", []))))
	await _wait(3)
	_ok(is_equal_approx(back.slide_value, 0.5), "voice/ and it comes back (got %.2f)" % back.slide_value)
	await _unbolt(o2._cartridge_slot as XRToolsSnapZone, unit)
	_ok(o2.all_forced_options("o2em").get("o2em_voice_volume") == "0", "voice/ lifted off, the console has no voice")
	await _clear()


func _run_passslot() -> void:
	_ok(ExpansionCatalog.card_systemid("jaguar_memory_track") == "atarijaguarcd" and _spawn_card_has("atarijaguarcd", "jaguar_memory_track"),
		"passslot/ the Memory Track is on the Jaguar CD's card")
	var jag := await _console("atarijaguar")
	var cd := await _unit("jaguar_cd")
	var track := await _unit("jaguar_memory_track")
	_ok(cd.get_bay_count() == 2 and cd.get_node_or_null("PassSlot") != null, "passslot/ the CD has a cartridge slot beside its disc's bay")
	_ok(not cd._accepts_media(track), "passslot/ the disc's bay does not take it")
	var filter: Callable = cd._bays[1].snap_filter
	_ok(filter.call(track) and not filter.call(cd), "passslot/ the cartridge slot does, and not another CD")
	cd.restore_media_in_slot(track, 1)
	await _wait(5)
	_ok(absf(cd.to_local(track.global_position).x) < 0.001 and cd.to_local(track.global_position).y > 0.0, "passslot/ it stands in the slot")
	var floor_y: float = cd._bays[1].position.y - MediaDimensions.cart_size("atarijaguar").y * 0.5
	var foot_y := cd.to_local(track.global_position).y - track.size().y * 0.5
	_ok(absf(foot_y - floor_y) < 0.0005, "passslot/ its foot on the slot's floor (off by %.1f mm)" % ((foot_y - floor_y) * 1000.0))
	await _bolt(jag, cd)
	_ok(jag.expansion_ids() == ["jaguar_cd", "jaguar_memory_track"], "passslot/ joined to the console with the CD (got %s)" % [jag.expansion_ids()])
	_ok(jag.all_forced_options("virtualjaguar").get("virtualjaguar_memory_track") == "enabled", "passslot/ the core is told it is in")
	_ok(jag.game_media() == null, "passslot/ and it is no game")
	var disc := await _cart("atarijaguarcd", "/roms/atarijaguarcd/Blue Lightning.cue")
	cd.restore_media_in_slot(disc)
	await _wait(5)
	jag.expansion_launch().apply_expansion_launch()
	_ok(jag.rom_path == "/roms/atarijaguarcd/Blue Lightning.cue", "passslot/ the disc is what boots (got %s)" % jag.rom_path)
	var sp := ScenePersistence.new()
	var ids := {jag: 1, cd: 2, track: 3, disc: 4}
	var rec: Dictionary = sp.serialize_node(cd, 2, ids)
	_ok(rec.get("media") == 4 and rec.get("media_b") == 3, "passslot/ saved on the CD (got %s, %s)" % [rec.get("media"), rec.get("media_b")])
	_ok(sp._serialize_system(jag, 1, jag, ids).get("expansions", []) == [2], "passslot/ and not on the console")
	await _unbolt(cd._bays[1], track)
	_ok(track.get_host() == null and jag.expansion_ids() == ["jaguar_cd"]
			and jag.all_forced_options("virtualjaguar").get("virtualjaguar_memory_track") == "disabled",
		"passslot/ pulled out, the core is told so")
	_ok(not jag.all_forced_options("virtualjaguar").is_empty() and not ForcedCoreOptions.jaguar_memory_track("virtualjaguar", "atarijaguar", []).has("virtualjaguar_memory_track"),
		"passslot/ a Jaguar with no CD is told nothing")
	await _clear()


## Within one step of an 8-bit channel: a color that went through the GLB as linear
## floats and back.
func _color_near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.004 and absf(a.g - b.g) < 0.004 and absf(a.b - b.b) < 0.004


func _clear() -> void:
	for n in _spawned:
		if is_instance_valid(n):
			n.queue_free()
	_spawned.clear()
	await _wait(10)


## Bolt `sys` onto `unit`, whichever of the two owns the socket. The same call a
## hand makes, minus the hand: XRToolsSnapZone.pick_up_object is what a release
## into the zone ends in.
func _bolt(sys: RetroSystem, unit: RetroExpansion) -> void:
	if ExpansionCatalog.mount_of(unit.expansion_id) == ExpansionCatalog.MOUNT_LEAD:
		# A unit on a cord: its cord enters the room a frame after the unit, within reach
		# of the console, and restore_expansion then plugs it in.
		unit.global_position = sys.global_position + Vector3(-0.15, 0.1, 0.0)
		await _wait(5)
	if ExpansionCatalog.mount_of(unit.expansion_id) == ExpansionCatalog.MOUNT_BELOW:
		unit.get_socket().pick_up_object(sys)
	else:
		sys.restore_expansion(unit)
	await _wait(5)


## Take whatever `zone` is holding back off it.
##
## forget_object first, and not drop_object alone: a snap zone in DROPPED mode
## listens for the released object's `dropped` signal for as long as the object is
## still inside its grab sphere, so letting go of a console that has not MOVED yet
## puts it straight back in the socket. That is right in the room — you have to
## lift the machine clear — and wrong in a test, where nothing is carrying it away.
## This is the same call the netplay restore uses to close a socket it is about to
## move a plug out of.
func _unbolt(zone: XRToolsSnapZone, obj: Node3D) -> void:
	zone.forget_object(obj)
	zone.drop_object()
	await _wait(5)


# ── fit ───────────────────────────────────────────────────────────────────────


func _group_fit() -> void:
	var dd := await _unit("nintendo_64dd")
	var n64 := await _console("n64")
	var snes := await _console("snes")

	var socket := dd.get_socket()
	_ok(socket != null, "fit/ a unit the console stands on wears the socket")
	_ok(socket != null and socket.snap_require == ExpansionPort.GROUP_SYSTEM,
		"fit/ that socket takes consoles, so the snap ghost can draw")
	_ok(socket != null and socket.snap_filter.call(n64),
		"fit/ the 64DD socket takes a Nintendo 64")
	_ok(socket != null and not socket.snap_filter.call(snes),
		"fit/ and refuses a Super NES")
	# On the drive's deck, not the tips of its locating pins: the top of its box.
	_ok(socket != null and is_equal_approx(socket.position.y, ExpansionCatalog.seat_y_of("nintendo_64dd"))
		and socket.position.y < ExpansionCatalog.row("nintendo_64dd")["size"].y * 0.5 - 0.007,
		"fit/ the console rests on the 64DD's deck, 7.6 mm under its pins' tips")

	# The other kind: a unit that IS a cartridge. It goes into the console's own
	# slot and fills it, so neither machine grows a connector for it — a Mega
	# Drive has no port on its roof, and modelling the 32X as a box that stands
	# there put one on every console that takes one.
	var thirty_two_x := await _unit("sega_32x")
	var md := await _console("genesis")
	_ok(thirty_two_x.get_socket() == null, "fit/ a cartridge-shaped unit has no socket")
	_ok(thirty_two_x.get_node_or_null("ExpansionFoot") == null,
		"fit/ and no foot either — the console's cartridge slot takes it")
	_ok(md.get_node_or_null("ExpansionSocket") == null,
		"fit/ so the Mega Drive grows nothing on its roof")
	_ok(thirty_two_x.is_in_group("cartridge"),
		"fit/ it joins the group the cartridge slot accepts")
	_ok(md.accepts_media(thirty_two_x), "fit/ the Mega Drive's slot takes a 32X")
	_ok(not md.accepts_media(dd),
		"fit/ and refuses a 64DD, which belongs to another console entirely")

	# The Power Base Converter is shaped the same way: it IS a cartridge, so it
	# grows no socket or foot of its own either.
	var pbc := await _unit("power_base_converter")
	_ok(pbc.get_socket() == null, "fit/ the converter has no socket")
	_ok(pbc.get_node_or_null("ExpansionFoot") == null, "fit/ and no foot")
	_ok(md.accepts_media(pbc), "fit/ the Mega Drive's slot takes the converter")
	_ok(pbc.get_node_or_null("MediaBay") != null,
		"fit/ but unlike a 32X it has a bay of its own, for the Master System cartridge")

	# The FM Sound Unit is not a cartridge: on the Mark III it sits on the console's top
	# and joins it by a flat cable into the expansion slot, so here it stands on its own
	# and its cable's plug goes into the console's expansion socket (MOUNT_LEAD).
	var fm := await _unit("fm_sound_unit")
	var sms := await _console("mastersystem")
	_ok(ExpansionCatalog.mount_of("fm_sound_unit") == ExpansionCatalog.MOUNT_LEAD,
		"fit/ the FM unit stands on its own, on its flat cable")
	_ok(fm.get_socket() == null, "fit/ the FM unit has no socket")
	_ok(fm.get_node_or_null("ExpansionFoot") == null, "fit/ and no foot")
	_ok(not sms.accepts_media(fm), "fit/ a Master System's cartridge slot refuses it: it has no card edge of its own")
	_ok(fm.get_node_or_null("MediaBay") == null, "fit/ and it has no cartridge slot: the game stays in the console")
	_ok(sms.lead_socket("sms_expansion") != null and sms.lead_socket("sms_expansion").connector == "sms_expansion",
		"fit/ the Master System grows the expansion socket its flat cable goes into")

	# The Expansion Pak is the first MOUNT_ABOVE row: the console grows a socket
	# of its own, on its roof by default (the N64 model relocates it forward
	# onto its own deck — see model tests), entirely separate from the
	# cartridge slot — unlike the Mega Drive above (nothing mounts above IT),
	# a Nintendo 64 now DOES grow one, whether or not a player has ever put
	# anything in it.
	var pak := await _unit("expansion_pak")
	var pak_socket := n64.get_node_or_null("ExpansionSocket") as XRToolsSnapZone
	_ok(pak_socket != null,
		"fit/ the Nintendo 64 grows an ExpansionSocket for the Expansion Pak")
	_ok(n64.expansion_ids() == ["jumper_pak"],
		"fit/ and a Jumper Pak seats itself there the moment the socket is built")
	_ok(pak_socket != null and pak_socket.snap_filter.call(pak),
		"fit/ the socket takes an Expansion Pak")
	_ok(pak_socket != null and not pak_socket.snap_filter.call(dd),
		"fit/ and refuses a 64DD, which mounts the other way round")
	_ok(pak.get_socket() == null, "fit/ the pak itself wears no socket")
	_ok(pak.get_node_or_null("ExpansionFoot") != null,
		"fit/ it wears the foot instead, on its underside")
	_ok(pak.get_node_or_null("MediaBay") == null,
		"fit/ and no bay — it carries no media of its own")
	_ok(n64.get_node_or_null("ExpansionFoot") != null,
		"fit/ the console still stands on the 64DD too, independent of the pak's socket")

	# The N64's own model relocates that socket forward, off the cartridge
	# deck and onto the top surface in front of the cart slot, under a
	# lift-off cover — configure_expansion_socket, RetroSystemModelNintendo64.
	var cart_seat := n64.get_model().get_node_or_null("CartSeat") as Node3D
	_ok(pak_socket != null and cart_seat != null
			and pak_socket.position.z > cart_seat.position.z,
		"fit/ and the N64 model moves it in front of the cart slot, not centred over it")

	# A fresh console comes with the lid ON, which shuts the bay: no hand can
	# reach the pak and the pak is out of sight, exactly what the lid is for.
	var cover_slot := (n64.get_model() as RetroSystemModelNintendo64).expansion_cover_slot()
	_ok(cover_slot != null and cover_slot.has_snapped_object(),
		"fit/ and a fresh console wears its bay lid")
	_ok(n64.get_expansion_cover() != null,
		"fit/ which the console reports, so a save can record it")
	_ok(pak_socket != null and not pak_socket.enabled,
		"fit/ covered, the socket refuses a hand")
	_ok(pak_socket != null and not pak_socket.visible,
		"fit/ and stays out of sight — which is what hides the Jumper Pak inside")

	# Pull the lid OFF, the way a hand does: it is a separate pickable, so this
	# is an ordinary unsnap, and it leaves the lid loose in the room.
	var lid := n64.get_expansion_cover()
	await _unbolt(cover_slot, lid)
	_ok(n64.get_expansion_cover() == null, "fit/ pulled off, the console has no lid on it")
	_ok(is_instance_valid(lid), "fit/ and the lid still exists, loose, to be put back")
	_ok(pak_socket != null and pak_socket.enabled,
		"fit/ uncovered, the socket takes a hand again")
	_ok(pak_socket != null and pak_socket.visible,
		"fit/ and the Jumper Pak inside is visible")

	# The upgrade itself: seating the Expansion Pak into the SAME occupied
	# socket evicts the Jumper Pak — XRToolsSnapZone.pick_up_object drops
	# whatever it is already holding before it takes the new object. This is
	# the whole mechanism behind "pull the Jumper Pak, put the Expansion Pak
	# in its place": no bespoke swap code, just one socket that holds one thing.
	await _bolt(n64, pak)
	_ok(n64.expansion_ids() == ["expansion_pak"],
		"fit/ seating the Expansion Pak evicts the Jumper Pak from the same socket")
	_ok(pak.get_host() == n64, "fit/ and the Expansion Pak is now what's bolted on")

	# And the lid goes back on over the upgrade, shutting the bay again.
	n64.restore_expansion_cover(lid)
	await _wait(5)
	_ok(n64.get_expansion_cover() == lid, "fit/ the lid goes back on over the new pak")
	_ok(pak_socket != null and not pak_socket.enabled,
		"fit/ shutting the bay once more")
	await _clear()

	# A console being RESTORED must not seed one at all — the save's own
	# restore_expansion call (driven by whatever it actually recorded: a
	# Jumper Pak, a real Expansion Pak, or nothing) is the only source of
	# truth there.
	var restored := await _restored_console("n64")
	_ok(restored.expansion_ids().is_empty(),
		"fit/ a console flagged as restoring seeds no default occupant of its own")
	await _clear()

	# And that the real deserializer sets that flag, which is a separate fact
	# from the one above and the one that was actually broken: the assignment
	# was missing from scene_persistence for a while and every case here still
	# passed, because the fixture sets it by hand rather than calling the code
	# that ships. A lid the player took off came back on every load.
	var sp := ScenePersistence.new()
	var rebuilt := sp.deserialize_object({"type": "system", "systemid": "n64"})
	_ok(rebuilt != null and bool(rebuilt.get("_restoring_from_save")),
		"fit/ the deserializer flags a rebuilt system as restoring")
	if rebuilt != null:
		rebuilt.free()

	# A short save is rebuilt and rewired in ONE frame, and the bay is built on
	# a deferred call: the lid and the pak used to be handed back to a console
	# that had neither slot nor socket yet, and were left lying on it.
	var room := Node3D.new()
	add_child(room)
	_spawned.append(room)
	var back := sp.instantiate_objects(room, [
		{"id": 1, "type": "system", "systemid": "n64", "position": [30.0, 1.0, 0.0], "rotation": [0.0, 0.0, 0.0],
			"expansions": [2], "expansion_cover": 3, "ignore_gravity": true},
		{"id": 2, "type": "expansion", "expansion_id": "jumper_pak", "position": [30.0, 1.05, 0.0], "rotation": [0.0, 0.0, 0.0]},
		{"id": 3, "type": "expansion_cover", "position": [30.0, 1.07, 0.0], "rotation": [0.0, 0.0, 0.0]},
	])
	var same_frame := back.get(1) as RetroSystem
	_ok(same_frame != null and same_frame.get_expansion_cover() == back.get(3),
		"fit/ a console rebuilt and rewired in one frame has its lid back on")
	_ok(same_frame != null and back.get(2) != null and (back.get(2) as RetroExpansion).get_host() == same_frame
		and same_frame.get_node_or_null("ExpansionSocket") != null
		and (same_frame.get_node("ExpansionSocket") as XRToolsSnapZone).picked_up_object == back.get(2),
		"fit/ and its pak seated in the bay, not only bound to it")
	await _wait(10)
	_ok(same_frame != null and Array(same_frame.expansion_ids()) == ["jumper_pak"] and same_frame.get_expansion_cover() == back.get(3),
		"fit/ and the deferred build that follows adds nothing to it")


# ── builtin ───────────────────────────────────────────────────────────────────

const _BUILTIN_OWNER := "t.builtin"
const _BUILTIN_MODEL := "t.builtin:clone"
const _BUILTIN_FIXTURE := preload("res://Tests/builtin_unit_model_fixture.gd")


## A console on the fixture model, which lists `listed` as built in.
func _clone_console(listed: Array[String]) -> RetroSystem:
	_BUILTIN_FIXTURE.listed = listed
	var sys := SYSTEM_SCENE.instantiate() as RetroSystem
	sys.systemid = "n64"
	sys.model_id = _BUILTIN_MODEL
	sys.position = Vector3(_spawned.size() * 2.0, 1, 0)
	sys.freeze = true
	add_child(sys)
	sys.add_to_group("spawned")
	_spawned.append(sys)
	await _wait(30)
	return sys


## The two cores' Expansion Pak keys, as "<mupen64plus_next>/<parallel_n64>".
func _pak_pins(sys: RetroSystem) -> String:
	return "%s/%s" % [sys.all_forced_options("mupen64plus_next").get("mupen64plus-ForceDisableExtraMem"),
		sys.all_forced_options("parallel_n64").get("parallel-n64-disable_expmem")]


## A model with the Expansion Pak's memory built in has no bay, and the core is
## told it has 8 MB.
func _group_builtin() -> void:
	_eq(SystemModelRegistry.register_mod_row(_BUILTIN_MODEL, {"platform": "n64", "label": "Clone",
		"script": "res://Tests/builtin_unit_model_fixture.gd"}, _BUILTIN_OWNER), "",
		"builtin/ the fixture's row registers")

	# The control is the same model with nothing listed. It must look like any N64.
	var plain := await _clone_console([])
	var plain_spec := {}
	plain._stamp_builtin_units(plain_spec)
	_ok(not plain_spec.has("builtin_units"), "builtin/ a console with none built in stamps nothing")
	_ok(plain._builtin_units_match({}), "builtin/ and boots against a host with none")
	_ok(not plain._builtin_units_match({"builtin_units": ["expansion_pak"]}),
		"builtin/ but not against a host with the memory built in")
	_ok(plain.get_node_or_null("ExpansionSocket") != null, "builtin/ with nothing built in the console has its bay socket")
	_eq(Array(plain.expansion_ids()), ["jumper_pak"], "builtin/ and a fresh one seats a Jumper Pak")
	_eq(_pak_pins(plain), "True/disabled", "builtin/ and the core runs with 4 MB")
	await _clear()

	var clone := await _clone_console(["expansion_pak"])
	_eq(Array(clone.expansion_hardware().builtin_ids()), ["expansion_pak"], "builtin/ the model's list is read")
	_eq(clone.get_node_or_null("ExpansionSocket"), null, "builtin/ a console with the memory built in has no bay socket")
	_ok(clone.expansion_ids().is_empty(), "builtin/ so a fresh one seats no Jumper Pak, and nothing counts as seated")
	_eq(clone.get_expansion_cover(), null, "builtin/ and it has no lid")
	_eq(_pak_pins(clone), "False/enabled", "builtin/ the core is told the Expansion Pak is in, on both cores")
	_ok(clone.expansion_hardware().filled_by_builtin(""), "builtin/ the shared socket is the built-in memory's")
	var pak := await _unit("expansion_pak")
	var jumper := await _unit("jumper_pak")
	_ok(not clone.expansion_hardware().accepts_unit(pak, ""), "builtin/ it takes no Expansion Pak")
	_ok(not clone.expansion_hardware().accepts_unit(jumper, ""), "builtin/ and no Jumper Pak")
	# A live join (a probe's, a MOUNT_ABOVE join) is refused, never freed: only a save
	# restore sets a unit aside.
	clone.restore_expansion(pak)
	await _wait(5)
	_ok(is_instance_valid(pak) and pak.get_host() == null,
		"builtin/ a live join of the built-in kind is refused and the unit stays in the room")
	_ok(not pak.can_hold_things(), "builtin/ an Expansion Pak can hold nothing")
	# The cached list is the console's, not the caller's.
	var copy := clone.expansion_hardware().builtin_ids()
	copy.append("jumper_pak")
	_eq(Array(clone.expansion_hardware().builtin_ids()), ["expansion_pak"],
		"builtin/ a caller changing the list it was given changes nothing")
	# Netplay: each peer pins the core from its own model, so the host's list goes
	# with the boot and a peer whose model differs is refused.
	var spec := {}
	clone._stamp_builtin_units(spec)
	_eq(spec.get("builtin_units"), ["expansion_pak"], "builtin/ the host's built-in units go with the boot")
	_ok(clone._builtin_units_match(spec), "builtin/ a peer with the same built-in units boots")
	_ok(not clone._builtin_units_match({}), "builtin/ a host with none refuses this peer")
	_ok(clone.net_boot_failure.contains("built in"), "builtin/ and says why", clone.net_boot_failure)
	_ok(clone.get_node_or_null("ExpansionFoot") != null, "builtin/ it still stands on a 64DD")
	var dd := await _unit("nintendo_64dd")
	await _bolt(clone, dd)
	_eq(Array(clone.expansion_ids()), ["nintendo_64dd"], "builtin/ and bolted to one, the drive is all that is seated")
	_eq(_pak_pins(clone), "False/enabled", "builtin/ with the memory still counted")
	await _clear()

	# An id that is not a unit with a socket on this console is ignored.
	var odd := await _clone_console(["nintendo_64dd", "t.builtin:nothing"])
	_ok(odd.expansion_hardware().builtin_ids().is_empty(), "builtin/ ids of the wrong kind are ignored")
	_ok(odd.get_node_or_null("ExpansionSocket") != null, "builtin/ and the console keeps its bay socket")
	await _clear()

	# This room was saved before the model listed the memory as built in. Its console
	# holds the old hidden pak and a Jumper Pak.
	_BUILTIN_FIXTURE.listed = ["expansion_pak"]
	var room := Node3D.new()
	add_child(room)
	_spawned.append(room)
	var sp := ScenePersistence.new()
	var back := sp.instantiate_objects(room, [
		{"id": 1, "type": "system", "systemid": "n64", "model_id": _BUILTIN_MODEL,
			"position": [40.0, 1.0, 0.0], "rotation": [0.0, 0.0, 0.0], "expansions": [2, 3], "ignore_gravity": true},
		{"id": 2, "type": "expansion", "expansion_id": "expansion_pak", "position": [40.0, 1.05, 0.0], "rotation": [0.0, 0.0, 0.0]},
		{"id": 3, "type": "expansion", "expansion_id": "jumper_pak", "position": [40.0, 1.05, 0.0], "rotation": [0.0, 0.0, 0.0]},
	])
	# The same room again, with the lid on the bay and two Jumper Paks.
	var room2 := Node3D.new()
	add_child(room2)
	_spawned.append(room2)
	var back2 := ScenePersistence.new().instantiate_objects(room2, [
		{"id": 1, "type": "system", "systemid": "n64", "model_id": _BUILTIN_MODEL,
			"position": [60.0, 1.0, 0.0], "rotation": [0.0, 0.0, 0.0], "expansions": [2, 3],
			"expansion_cover": 4, "ignore_gravity": true},
		{"id": 2, "type": "expansion", "expansion_id": "jumper_pak", "position": [60.0, 1.05, 0.0], "rotation": [0.0, 0.0, 0.0]},
		{"id": 3, "type": "expansion", "expansion_id": "jumper_pak", "position": [60.0, 1.05, 0.0], "rotation": [0.0, 0.0, 0.0]},
		{"id": 4, "type": "expansion_cover", "position": [60.0, 1.05, 0.0], "rotation": [0.0, 0.0, 0.0]},
	])
	var saved := back.get(1) as RetroSystem
	var saved_jumper := back.get(3) as RetroExpansion
	var saved_pak: Variant = back.get(2)
	await _wait(10)
	_ok(not is_instance_valid(saved_pak), "builtin/ a saved pak for the built-in memory is taken out of the room")
	_ok(saved != null and saved.expansion_ids().is_empty(), "builtin/ and the restored console counts nothing as seated")
	_ok(saved != null and saved.get_node_or_null("ExpansionSocket") == null, "builtin/ and grows no bay socket")
	_ok(is_instance_valid(saved_jumper) and saved_jumper.get_host() == null,
		"builtin/ a saved unit of another kind is left loose")
	if saved != null and is_instance_valid(saved_jumper):
		var local := saved.global_transform.affine_inverse() * saved_jumper.global_position
		_ok(local.x > saved.body_aabb().end.x, "builtin/ and set down beside the console", str(local))
	var saved2 := back2.get(1) as RetroSystem
	var j1 := back2.get(2) as RetroExpansion
	var j2 := back2.get(3) as RetroExpansion
	var lid := back2.get(4) as Node3D
	_ok(is_instance_valid(lid) and saved2.get_expansion_cover() == null,
		"builtin/ a saved lid over the built-in bay is on no bay")
	if is_instance_valid(lid):
		var lid_local := saved2.global_transform.affine_inverse() * lid.global_position
		_ok(lid_local.x > saved2.body_aabb().end.x, "builtin/ and is set down beside the console, not left where the bay was", str(lid_local))
	if is_instance_valid(j1) and is_instance_valid(j2):
		var a := saved2.global_transform.affine_inverse() * j1.global_position
		var b := saved2.global_transform.affine_inverse() * j2.global_position
		_ok(absf(a.x - b.x) >= j1.size().x, "builtin/ two units set down in one restore do not start inside each other", "%s %s" % [a, b])
	_BUILTIN_FIXTURE.listed = []
	SystemModelRegistry.drop_mod(_BUILTIN_OWNER)
	await _clear()


# ── join ──────────────────────────────────────────────────────────────────────


func _group_join() -> void:
	var dd := await _unit("nintendo_64dd")
	var n64 := await _console("n64")
	await _bolt(n64, dd)

	# The Jumper Pak seats itself in the roof socket the moment that socket is
	# built (see fit/), entirely independent of the 64DD underneath — the two
	# use different sockets and coexist without either test needing to know
	# about the other.
	_ok(n64.expansion_ids() == ["nintendo_64dd", "jumper_pak"],
		"join/ the console knows what is under it, and its own Jumper Pak too")
	_ok(dd.get_host() == n64, "join/ and the unit knows what is on it")
	_ok("Nintendo 64DD" in n64._display_name(),
		"join/ the assembled machine says what it has become")

	# The console rides the base through the scene graph: moving the base moves
	# the machine standing on it, which is the whole point of a physical join.
	var before := n64.global_position
	dd.global_position += Vector3(0.5, 0, 0)
	await _wait(5)
	_ok(n64.global_position.distance_to(before + Vector3(0.5, 0, 0)) < 0.05,
		"join/ the console travels with the base it is standing on")

	await _unbolt(dd.get_socket(), n64)
	_ok(n64.expansion_ids() == ["jumper_pak"],
		"join/ lifting the console off unbolts it, leaving only its own Jumper Pak")
	_ok(dd.get_host() == null, "join/ from the unit's side too")
	await _clear()

	# The other direction, driven by the console's own socket.
	var md := await _console("genesis")
	var thirty_two_x := await _unit("sega_32x")
	await _bolt(md, thirty_two_x)
	_ok(md.expansion_ids() == ["sega_32x"], "join/ a unit in the cartridge slot is bolted on")
	_ok(thirty_two_x.get_host() == md, "join/ and knows which console it is on")
	await _unbolt(md._cartridge_slot, thirty_two_x)
	_ok(md.expansion_ids().is_empty(), "join/ taking it out of the slot unbolts it")
	await _clear()

	var md2 := await _console("genesis")
	var pbc := await _unit("power_base_converter")
	await _bolt(md2, pbc)
	_ok(md2.expansion_ids() == ["power_base_converter"],
		"join/ the converter in the cartridge slot is bolted on")
	_ok(pbc.get_host() == md2, "join/ and knows which console it is on")
	await _unbolt(md2._cartridge_slot, pbc)
	_ok(md2.expansion_ids().is_empty(), "join/ taking it out of the slot unbolts it")
	await _clear()

	# The FM Sound Unit: joined by its flat cable's plug in the console's expansion
	# socket, parted by pulling it.
	var sms := await _console("mastersystem")
	var fm := await _unit("fm_sound_unit")
	fm.global_position = sms.global_position + Vector3(-0.1, 0.1, 0.0)
	await _wait(5)
	var fm_lead := fm.get_lead()
	var fm_port := sms.lead_socket("sms_expansion")
	_ok(fm_lead != null and fm_lead.plug.connector == "sms_expansion",
		"join/ the FM unit wears its flat cable, ending in the expansion plug")
	if fm_lead != null and fm_port != null:
		fm_lead.park_plug()
		await _wait(5)
		_ok(fm.get_host() == null, "join/ loose, the FM unit is joined to nothing")
		fm_port.pick_up_object(fm_lead.plug)
		await _wait(5)
		_ok(sms.expansion_ids() == ["fm_sound_unit"] and fm.get_host() == sms,
			"join/ its plug in the expansion socket joins it to the Master System")
		fm_port.drop_object()
		await _wait(5)
		_ok(sms.expansion_ids().is_empty() and fm.get_host() == null,
			"join/ pulled out, it is parted")
	_ok(bool(ExpansionCatalog.field_of("fm_sound_unit", "read_at_load")),
		"join/ it says that a change counts at the next power-on (its option is read at load)")
	await _clear()

	# The third direction: the console owns the socket, same as a 64DD, but the
	# UNIT is what stands on top rather than what the console stands on.
	var n64b := await _console("n64")
	var pak := await _unit("expansion_pak")
	await _bolt(n64b, pak)
	_ok(n64b.expansion_ids() == ["expansion_pak"], "join/ the pak in the roof socket is bolted on")
	_ok(pak.get_host() == n64b, "join/ and knows which console it is on")
	await _unbolt(n64b.get_node("ExpansionSocket") as XRToolsSnapZone, pak)
	_ok(n64b.expansion_ids().is_empty(), "join/ taking it off the roof unbolts it")
	_ok(pak.get_host() == null, "join/ from the unit's side too")
	await _clear()


# ── tower ─────────────────────────────────────────────────────────────────────


func _group_tower() -> void:
	# Mega-CD on the floor, Mega Drive on it, 32X on the Mega Drive. Two
	# independent joins, no code anywhere that knows what a tower is.
	var cd := await _unit("sega_cd")
	var md := await _console("genesis")
	var x := await _unit("sega_32x")
	await _bolt(md, cd)
	await _bolt(md, x)

	_ok(md.expansion_ids() == ["sega_cd", "sega_32x"],
		"tower/ the Mega Drive reports both, in catalog order")
	_ok(md._display_name().ends_with("Sega CD + 32X"),
		"tower/ and names the machine it has become")
	_ok(md.resolve_core_name() == "picodrive",
		"tower/ the full tower is a picodrive machine, not a genesis_plus_gx one")
	await _clear()

	# Assembled the other way round — 32X first, base second. The reported
	# combination must not depend on the order a player built it in.
	var cd2 := await _unit("sega_cd")
	var md2 := await _console("genesis")
	var x2 := await _unit("sega_32x")
	await _bolt(md2, x2)
	await _bolt(md2, cd2)
	_ok(md2.expansion_ids() == ["sega_cd", "sega_32x"],
		"tower/ built top-down, the same combination comes out")
	await _clear()


# ── media ─────────────────────────────────────────────────────────────────────


func _group_media() -> void:
	var dd := await _unit("nintendo_64dd")
	var n64 := await _console("n64")
	await _bolt(n64, dd)

	var disk := await _cart("n64dd", "/roms/n64dd/disk.ndd")
	var wrong := await _cart("nes", "/roms/nes/other.nes")
	var bay := dd.get_node("MediaBay") as XRToolsSnapZone
	_ok(bay != null, "media/ a 64DD has a bay of its own")
	_ok(bay != null and bay.snap_filter.call(disk), "media/ which takes a 64DD disk")
	_ok(bay != null and not bay.snap_filter.call(wrong), "media/ and refuses an NES cart")

	dd.restore_media_in_slot(disk)
	await _wait(5)
	_ok(dd.get_media_path() == "/roms/n64dd/disk.ndd", "media/ the bay reports its disk")

	# A slot bay swallows its media and makes it neither grabbable nor pointable
	# while it is in there, so the button is the only way a disk comes back out.
	var eject := dd.get_node_or_null("EjectButton") as VRButton
	_ok(eject != null, "media/ a slot unit has an eject button")
	_ok(disk.enabled == false, "media/ a seated disk cannot be grabbed")
	if eject != null:
		eject.button_pressed.emit()
		await _wait(2)
	_ok(disk.enabled == true, "media/ pressing eject hands the disk back")
	# And takes it back rather than leaving it parked for a hand that is not
	# coming, which is what the rest of this group goes on to read.
	if eject != null:
		eject.button_pressed.emit()
		await _wait(2)
	_ok(dd.get_media_path() == "/roms/n64dd/disk.ndd", "media/ and pressed again draws it in")

	# The cartridge in the CONSOLE and the disk in the DRIVE are two different
	# pieces of media on one machine, which is the fact this whole feature exists
	# to represent.
	var cart := await _cart("n64", "/roms/n64/game.z64")
	n64.restore_cartridge(cart)
	await _wait(5)
	var spec := n64.expansion_boot()
	var roms: Array = n64.expansion_launch().expansion_roms(spec)
	_ok(roms.size() == 2, "media/ the assembled machine has two pieces of media")
	_ok(roms.size() == 2 and roms[0] == "/roms/n64/game.z64" and roms[1] == "/roms/n64dd/disk.ndd",
		"media/ the cartridge is what the core is handed, the disk is what it finds")

	# The list is resolved from the CARTRIDGE, not from rom_path — which
	# _apply_expansion_launch moves onto the boot media. Without that, asking twice
	# reported the disk as the console's own cart and handed the same path in twice.
	n64.expansion_launch().apply_expansion_launch()
	var again: Array = n64.expansion_launch().expansion_roms(n64.expansion_boot())
	_ok(again == roms, "media/ and asking again after a launch gives the same two")

	# A machine booted from the STACK still gets a save file. The path is composed
	# from the console's own cartridge, and with the slot empty that returned "" --
	# so a 64DD disk or a Mega-CD disc, both battery-backed, ran with nowhere to
	# write and silently never saved. The bay's medium is the fallback.
	n64._snapped_cartridge = null
	var stack_save := n64.memcards()._compose_sram_path("mupen64plus_next")
	_ok(not stack_save.is_empty(),
		"save/ media in an expansion bay still resolves a save path")
	_ok(stack_save.contains(str(dd.get_media().get("save_id"))),
		"save/ and it is keyed by that medium's own save_id")

	# The console's own slot still wins when both are loaded: the cartridge is the
	# game, the disk is its expansion. Set back the way it was cleared, since
	# restore_cartridge is a no-op on a cart already seated in the slot.
	n64._snapped_cartridge = cart
	_ok(n64.memcards()._compose_sram_path("mupen64plus_next")
			.contains(str(cart.get("save_id"))),
		"save/ a cartridge in the console still takes precedence")
	await _clear()

	# The Satellaview is the exception: a base station with NO mouth on it. Its
	# cartridge goes into the Super Famicom standing on top of it, so the unit must
	# build no bay at all -- one on its roof is under the console, and the pack
	# disappeared into the join between the two machines.
	var bs := await _unit("satellaview")
	var sfc := await _console("snes")
	await _bolt(sfc, bs)
	_ok(bs.get_node_or_null("MediaBay") == null,
		"media/ a Satellaview has no bay of its own")
	_ok(bs.get_media() == null, "media/ and reports nothing in one")

	var pack := await _cart("satellaview", "/roms/satellaview/BS-X.bs")
	var not_ours := await _cart("nes", "/roms/nes/other.nes")
	var slot := sfc._cartridge_slot as XRToolsSnapZone
	_ok(slot != null and slot.snap_filter.call(pack),
		"media/ the console's own slot takes the pack instead")
	_ok(slot != null and slot.snap_filter.call(await _cart("snes", "/roms/snes/g.sfc")),
		"media/ without losing its own cartridges")
	_ok(slot != null and not slot.snap_filter.call(not_ours),
		"media/ and still refuses an NES cart")

	sfc.restore_cartridge(pack)
	await _wait(5)
	var bs_spec := sfc.expansion_boot()
	_ok(str(bs_spec.get("core", "")) == "snes9x", "media/ the stack pins snes9x")
	_ok(sfc.expansion_launch().expansion_roms(bs_spec) == ["/roms/satellaview/BS-X.bs"],
		"media/ and boots the pack from the console's slot, not the unit's")
	await _clear()

	# The BS-X CARTRIDGE: the middle layer of the real three, and the only object
	# here that a player puts a cartridge into and then puts into a console. The
	# pack goes in its slot, it goes in the Super Famicom's.
	var nest_bsx := await _unit("bsx_cart")
	var nest_sfc := await _console("snes")
	_ok(nest_bsx.is_in_group("cartridge"),
		"nest/ the BS-X cart is itself a cartridge")
	var nest_slot := nest_sfc._cartridge_slot as XRToolsSnapZone
	_ok(nest_slot != null and nest_slot.snap_filter.call(nest_bsx),
		"nest/ and the console's slot takes it")
	_ok(nest_bsx.get_node_or_null("MediaBay") != null,
		"nest/ unlike the base station it HAS a slot of its own")

	var nest_pack := await _cart("satellaview", "/roms/satellaview/PACK.bs")
	_ok(nest_bsx._accepts_media(nest_pack), "nest/ that slot takes an 8M pack")
	_ok(not nest_bsx._accepts_media(await _cart("nes", "/roms/nes/x.nes")),
		"nest/ and refuses what is not one")

	nest_sfc.restore_cartridge(nest_bsx)
	nest_bsx.restore_media_in_slot(nest_pack)
	await _wait(5)
	var nest_boot := nest_sfc.expansion_boot()
	_ok(str(nest_boot.get("core", "")) == "snes9x", "nest/ the stack pins snes9x")
	# The PACK is the content. The BS-X cartridge is never handed over: snes9x
	# sources BS-X.bin from the system directory itself.
	_ok(nest_sfc.expansion_launch().expansion_roms(nest_boot) == ["/roms/satellaview/PACK.bs"],
		"nest/ and the core is handed the pack, not the cartridge carrying it")

	# It must also run with no base station bolted on, as the hardware does.
	_ok(not ExpansionCatalog.boot_for("snes", ["bsx_cart"]).is_empty(),
		"nest/ the cartridge alone is a bootable machine")
	_ok(not ExpansionCatalog.boot_for("snes", ["bsx_cart", "satellaview"]).is_empty(),
		"nest/ and so is the full stack")

	# A BS-X cartridge spawned from the shell ROM carries that ROM itself, and an
	# empty one is still a bootable machine -- the hardware boots the town with no
	# pack in it. The bay outranks it: put a pack in and the pack is the content.
	nest_bsx.rom_path = "/roms/satellaview/BS-X.sfc"

	# Shell + pack as a PAIR, in the core's declared order. This is the only way
	# the shell in the cartridge is the one that runs: handed a pack alone, the
	# core takes its shell from BS-X.bin in the system directory instead, so a
	# translated BS-X was silently dropped the moment a pack went in.
	var nest_sub: Dictionary = nest_sfc.expansion_boot().get("subsystem", {})
	_ok(str(nest_sub.get("ident", "")) == "bsx", "nest/ the stack declares the bsx pairing")
	_ok(nest_sfc.expansion_launch().expansion_roms(nest_sub)
			== ["/roms/satellaview/BS-X.sfc", "/roms/satellaview/PACK.bs"],
		"nest/ which is the shell first, then the pack")

	# An empty bay must NOT complete the pair. The plain token falls back to the
	# shell, so a pairing that fell back too would hand the core the same ROM
	# twice and look perfectly valid doing it.
	await _unbolt(nest_bsx.get_node("MediaBay") as XRToolsSnapZone, nest_pack)
	_ok(nest_sfc.expansion_launch().expansion_roms(nest_sub).size() == 1,
		"nest/ an empty bay leaves the pair incomplete, so the plain load runs")
	_ok(nest_sfc.expansion_launch().expansion_roms(nest_sfc.expansion_boot())
			== ["/roms/satellaview/BS-X.sfc"],
		"nest/ an empty BS-X cart boots the shell it carries")
	nest_bsx.restore_media_in_slot(nest_pack)
	await _wait(5)
	_ok(nest_sfc.expansion_launch().expansion_roms(nest_sfc.expansion_boot())
			== ["/roms/satellaview/PACK.bs"],
		"nest/ and a pack in the bay outranks it")

	# Which half of the pair is the writable MEDIUM, not a read-only ROM. The
	# bridge writes a download back over that file, so an index naming the shell
	# would flush the pack's contents over the BS-X cartridge itself.
	_ok(int(nest_sub.get("writable", -1)) == 1,
		"nest/ the pack is the writable half of the pair")
	_ok(nest_sfc.expansion_launch().expansion_roms(nest_sub)[int(nest_sub["writable"])]
			== "/roms/satellaview/PACK.bs",
		"nest/ and that index really lands on the pack")

	# The BS-X cartridge holds its OWN battery: the 32 KB is the player's name and
	# town, and it belongs to the cart, not to whatever pack is in its bay. Keyed
	# to the medium, every new pack read as a different BS-X and the shell asked
	# for a name again.
	_ok(ExpansionCatalog.save_owner_of("bsx_cart") == ExpansionCatalog.SAVE_OWNER_UNIT,
		"nest/ the BS-X cartridge owns its own save")
	_ok(ExpansionCatalog.save_owner_of("nintendo_64dd") == ExpansionCatalog.SAVE_OWNER_MEDIA,
		"nest/ while a 64DD disk saves onto itself")
	# A save path only exists for a machine that has content loaded -- the guard
	# at the top of _compose_sram_path says so -- and a launched BS-X stack has
	# the pack as its rom_path.
	nest_sfc.rom_path = "/roms/satellaview/PACK.bs"
	var save_a := nest_sfc.memcards()._compose_sram_path("snes9x")
	var slot_a := nest_sfc.memcards()._sram_slot()
	_ok(save_a.contains("bsx_cart"),
		"nest/ so the save is filed under the cartridge, not the pack")
	_ok(not save_a.contains("PACK"),
		"nest/ and carries nothing of the pack's name")

	# Swap the pack. The town must not move with it.
	await _unbolt(nest_bsx.get_node("MediaBay") as XRToolsSnapZone, nest_pack)
	var other := await _cart("satellaview", "/roms/satellaview/OTHER.bs")
	nest_bsx.restore_media_in_slot(other)
	await _wait(5)
	_ok(nest_sfc.memcards()._compose_sram_path("snes9x") == save_a,
		"nest/ a different pack keeps the same save")
	_ok(nest_sfc.memcards()._sram_slot() == slot_a,
		"nest/ and is not treated as a different save source")
	await _unbolt(nest_bsx.get_node("MediaBay") as XRToolsSnapZone, other)
	_ok(nest_sfc.memcards()._compose_sram_path("snes9x") == save_a,
		"nest/ and an empty cart still has the town on it")
	nest_bsx.restore_media_in_slot(nest_pack)
	await _wait(5)


	# ── the front-panel lamps ───────────────────────────────────────────────
	# The real unit wears POWER and ACCESS, and nothing else. Both report the
	# MACHINE: POWER follows the console, ACCESS is $2194 bit 2 as the core
	# reports it. The broadcast client deliberately drives neither.
	var lamp := await _unit("satellaview")
	# The lamps are a panel of their own, hung on the unit -- the expansion builds
	# a box out of the catalog and knows nothing about what is printed on it.
	var panel := lamp.get_node_or_null("SatellaviewPanel") as SatellaviewPanel
	_ok(panel != null, "led/ the unit wears a front panel")
	_ok(panel.get_node_or_null("LedPower") != null, "led/ the unit wears a POWER lamp")
	_ok(panel.get_node_or_null("LedAccess") != null, "led/ and an ACCESS lamp")

	# Named on the case, and far enough apart to be read. At the spacing the two
	# lamps started at, POWER and ACCESS overlapped into one word. The set's
	# manual puts them 27.3 mm apart; half of each name is about 6 and 7.5 mm.
	var pl := panel.get_node_or_null("LabelPower") as Label3D
	var al := panel.get_node_or_null("LabelAccess") as Label3D
	_ok(pl != null and pl.text == "POWER", "led/ POWER is named under its lamp")
	_ok(al != null and al.text == "ACCESS", "led/ and ACCESS under its own")
	if pl != null and al != null:
		var gap: float = absf(al.position.x - pl.position.x)
		_ok(gap > 0.025, "led/ the two names are far enough apart not to run together")
		_ok(pl.position.y < (panel.get_node("LedPower") as Node3D).position.y,
			"led/ and they sit UNDER the lamps they name")

	var power_mat: StandardMaterial3D = panel.get("_led_power_mat")
	var access_mat: StandardMaterial3D = panel.get("_led_access_mat")
	panel.call("_update_lamps")
	_ok(power_mat.emission_energy_multiplier == 0.0,
		"led/ POWER is dark with no console under it")
	_ok(access_mat.emission_energy_multiplier == 0.0, "led/ and so is ACCESS")

	var lamp_sfc := await _console("snes")
	await _bolt(lamp_sfc, lamp)
	lamp_sfc.is_powered_on = true
	panel.call("_update_lamps")
	_ok(power_mat.emission_energy_multiplier > 0.0,
		"led/ POWER follows the console it is under")
	lamp_sfc.is_powered_on = false
	panel.call("_update_lamps")
	_ok(power_mat.emission_energy_multiplier == 0.0, "led/ and goes out with it")

	# ACCESS answers the core and nothing else.
	panel.call("_on_core_led", 0, true)
	_ok(access_mat.emission_energy_multiplier > 0.0,
		"led/ ACCESS lights when the core reports the register")
	panel.call("_on_core_led", 0, false)
	_ok(access_mat.emission_energy_multiplier == 0.0, "led/ and clears when it drops")
	panel.call("_on_core_led", 3, true)
	_ok(access_mat.emission_energy_multiplier == 0.0,
		"led/ an index that is not ACCESS is ignored")

	# The client's state must not reach a lamp: that was invented signalling the
	# hardware never had, and removing it is the point of this group. Asserted by
	# ABSENCE -- this used to call the handler and check the lamp afterwards, but
	# calling a method that is gone aborts the group instead of failing a check,
	# so this and the two media checks below it had stopped running at all.
	_ok(not panel.has_method("_on_client_state"),
		"led/ and the broadcast client drives neither lamp")
	_ok(access_mat.emission_energy_multiplier == 0.0,
		"led/ and ACCESS is dark with nothing but the core to light it")

	# Empty both zones before the objects go: a snap zone that is still holding one
	# walks it on the body_exited a queue_free fires, and reads a freed instance.
	# Which is why the clear comes after: it frees the unit this reaches through.
	await _unbolt(nest_bsx.get_node("MediaBay") as XRToolsSnapZone, nest_pack)
	await _clear()

	# Unbolted, the same cartridge still fits: a BS-X cart boots its menu in a bare
	# Super Famicom, and a silent refusal is the worst way to say otherwise.
	var lone := await _console("snes")
	var lone_pack := await _cart("satellaview", "/roms/satellaview/BS-X.bs")
	_ok(lone._cartridge_slot.snap_filter.call(lone_pack),
		"media/ and fits a Super Famicom with no base station under it")
	await _clear()

	# The Power Base Converter's own bay takes a Master System cartridge, and
	# the assembled machine boots from IT — the converter passes the cartridge
	# through, so the core is handed the converter's bay, not the empty Genesis
	# slot underneath.
	var pbc := await _unit("power_base_converter")
	var genesis := await _console("genesis")
	await _bolt(genesis, pbc)

	var sms_cart := await _cart("mastersystem", "/roms/mastersystem/game.sms")
	var not_sms := await _cart("genesis", "/roms/genesis/other.md")
	_ok(pbc.get_node_or_null("MediaBay") != null, "media/ the converter has a bay of its own")
	_ok(pbc._accepts_media(sms_cart),
		"media/ which takes a Master System cartridge")
	_ok(not pbc._accepts_media(not_sms), "media/ and refuses a Genesis cartridge")

	pbc.restore_media_in_slot(sms_cart)
	await _wait(5)
	var pbc_boot := genesis.expansion_boot()
	_ok(str(pbc_boot.get("core", "")) == "genesis_plus_gx",
		"media/ the converter stacks a genesis_plus_gx machine")
	_ok(genesis.expansion_launch().expansion_roms(pbc_boot) == ["/roms/mastersystem/game.sms"],
		"media/ and boots from the converter's bay")
	await _clear()

	# The FM Sound Unit carries no medium: the game stays in the console's own slot,
	# and the machine boots it on genesis_plus_gx (the FM is a pinned option).
	var fm := await _unit("fm_sound_unit")
	var sms := await _console("mastersystem")
	await _bolt(sms, fm)
	var sms_cart2 := await _cart("mastersystem", "/roms/mastersystem/other.sms")
	_ok(not fm._accepts_media(sms_cart2), "media/ the FM unit takes no cartridge")
	sms.restore_cartridge(sms_cart2)
	await _wait(5)
	var fm_boot := sms.expansion_boot()
	_ok(str(fm_boot.get("core", "")) == "genesis_plus_gx",
		"media/ the FM unit stacks a genesis_plus_gx machine")
	_ok(sms.expansion_launch().expansion_roms(fm_boot) == ["/roms/mastersystem/other.sms"],
		"media/ and boots the console's own cartridge", str(sms.expansion_launch().expansion_roms(fm_boot)))
	# VIDEO OUT on its back is one more output of the console (dock_av_adds): its 5-pin DIN.
	var fm_av := ExpansionDockAv.sockets(fm)
	_ok(fm_av.size() == 1 and fm_av[0].name == "VideoOut" and fm_av[0].connector == "pce_av_plug"
			and ExpansionDockAv.adds(fm),
		"media/ its VIDEO OUT is a 5-pin DIN beside the console's own outputs")
	await _wait(5)
	_ok(ExpansionDockAv.carrier(fm) == sms, "media/ and carries the Master System it is joined to")
	await _clear()

	# A Genesis cartridge in a 32X plays as it would in the bare console: the 32X
	# passes the cartridge through, so it boots on the console's own core.
	var x32 := await _unit("sega_32x")
	var md := await _console("genesis")
	md.restore_cartridge(x32)
	await _wait(5)
	var empty_seat: Vector3 = x32._bays[0].position
	var md_cart := await _cart("genesis", "/roms/genesis/sonic.md")
	_ok(x32._accepts_media(md_cart), "media/ the 32X's slot takes a Genesis cartridge")
	_ok(x32._accepts_media(await _cart("sega32x", "/roms/sega32x/x.32x")),
		"media/ as well as its own")
	_ok(not x32._accepts_media(await _cart("mastersystem", "/roms/mastersystem/x.sms")),
		"media/ and refuses a Master System one")
	x32.restore_media_in_slot(md_cart)
	await _wait(5)
	var pass_boot := md.expansion_boot()
	_ok(not pass_boot.has("core") and md.resolve_core_name() == md._bare_core_default(),
		"media/ a Genesis game in a 32X runs on the console's own core, not picodrive")
	_ok(md.expansion_launch().expansion_roms(pass_boot) == ["/roms/genesis/sonic.md"],
		"media/ and boots from the 32X's slot")
	var drop: float = empty_seat.y - x32._bays[0].position.y
	_ok(is_equal_approx(drop, (MediaDimensions.cart_size("sega32x").y
			- MediaDimensions.cart_size("genesis").y) * 0.5),
		"media/ and stands on the slot's floor at its own height (dropped %.4f)" % drop)
	await _clear()

	var own_x32 := await _unit("sega_32x")
	var own_md := await _console("genesis")
	own_md.restore_cartridge(own_x32)
	own_x32.restore_media_in_slot(await _cart("sega32x", "/roms/sega32x/knuckles.32x"))
	await _wait(5)
	_ok(str(own_md.expansion_boot().get("core", "")) == "picodrive",
		"media/ while a 32X game still runs on picodrive")
	await _clear()


# ── launch ────────────────────────────────────────────────────────────────────


func _group_launch() -> void:
	# A bare console is untouched by any of this: no unit, no recipe, and the
	# core resolution it always had.
	var bare := await _console("genesis")
	_ok(bare.expansion_boot().is_empty(), "launch/ a bare console has no recipe")
	await _clear()

	var cd := await _unit("sega_cd")
	var md := await _console("genesis")
	await _bolt(md, cd)
	_ok(md.resolve_core_name() == "genesis_plus_gx",
		"launch/ a Mega Drive on a Sega CD resolves to the combination's core")
	_ok(md.all_forced_options("genesis_plus_gx") != null,
		"launch/ and the forced-options path survives a combination with none")
	await _clear()

	var dd := await _unit("nintendo_64dd")
	var n64 := await _console("n64")
	await _bolt(n64, dd)
	# With the console's slot empty the recipe names no core, so the machine takes
	# the player's own -- either N64 core, both of which take a bare disk.
	_ok(not n64.expansion_boot().has("core"),
		"launch/ a 64DD with nothing in the console names no core of its own")
	n64.core_name = "parallel_n64"
	_ok(n64.resolve_core_name() == "parallel_n64",
		"launch/ so a player on parallel_n64 keeps it")
	n64.core_name = "mupen64plus_next"
	_ok(n64.resolve_core_name() == "mupen64plus_next",
		"launch/ and a player on mupen64plus_next keeps that instead")
	# Android's own recommended N64 core, and the same rule.
	n64.core_name = "mupen64plus_next_gles3"
	_ok(n64.resolve_core_name() == "mupen64plus_next_gles3",
		"launch/ and mupen64plus_next_gles3 the same way")
	n64.core_name = ""
	var disk := await _cart("n64dd", "/roms/n64dd/disk.ndd")
	dd.restore_media_in_slot(disk)
	await _wait(5)
	n64.expansion_launch().apply_expansion_launch()
	_ok(n64.rom_path == "/roms/n64dd/disk.ndd", "launch/ and boots from the disk")
	# An Expansion Pak in the roof does not take the drive away: no recipe names
	# the pak, so it is left out of the key rather than spoiling the lookup.
	var dd_recipe := ExpansionCatalog.boot_for("n64", ["nintendo_64dd"])
	_ok(ExpansionCatalog.boot_for("n64", ["nintendo_64dd", "expansion_pak"]) == dd_recipe
			and not dd_recipe.is_empty(),
		"launch/ a 64DD with an Expansion Pak beside it resolves to the drive's recipe")
	_ok(ExpansionCatalog.boot_for("n64", ["nintendo_64dd", "jumper_pak", "expansion_pak"]) == dd_recipe,
		"launch/ and with the Jumper Pak too")
	var pak := await _unit("expansion_pak")
	await _bolt(n64, pak)
	_ok(n64.expansion_ids().has("expansion_pak") and n64.expansion_ids().has("nintendo_64dd"),
		"launch/ the assembled stack carries both units")
	var stack := n64.expansion_boot()
	_ok(not stack.is_empty() and stack.get("subsystem") == dd_recipe.get("subsystem"),
		"launch/ and still boots through the drive")

	# The cart+disk core is named per platform, because the buildbot publishes it
	# under one name on Windows and another on Android. The row must carry both,
	# and they must be the names the buildbot actually uses -- a desktop run
	# cannot exercise the Android branch of expansion_boot(), so assert the DATA
	# the branch reads. Without the override a Quest resolved to a core that
	# cannot exist there, and the machine reported it missing on power-on.
	var dd_boot: Dictionary = ExpansionCatalog.BOOT["n64|nintendo_64dd"]
	_ok(ExpansionCatalog.core_of(dd_boot, false) == "mupen64plus_next",
		"launch/ the 64DD resolves its desktop core")
	_ok(ExpansionCatalog.core_of(dd_boot, true) == "mupen64plus_next_gles3",
		"launch/ and on Android the name the buildbot publishes there")
	# A row with no override is the same core either way, which is every other
	# row: the substitution must not fire where nothing asked for it.
	var tower: Dictionary = ExpansionCatalog.BOOT["genesis|sega_cd|sega_32x"]
	_ok(ExpansionCatalog.core_of(tower, false) == "picodrive"
		and ExpansionCatalog.core_of(tower, true) == "picodrive",
		"launch/ while a row with no override is the same core on both")

	# Put a cartridge in and the SAME hardware becomes a different machine: the
	# core that takes a cart and finds the disk beside it.
	var cart := await _cart("n64", "/roms/n64/game.z64")
	n64.restore_cartridge(cart)
	await _wait(5)
	_ok(n64.resolve_core_name() == "mupen64plus_next",
		"launch/ with a cartridge in, it is a mupen64plus_next machine")
	n64.expansion_launch().apply_expansion_launch()
	_ok(n64.rom_path == "/roms/n64/game.z64",
		"launch/ and the core is handed the cartridge, not the disk")
	_ok(not n64.all_forced_options("mupen64plus_next").has("mupen64plus-64dd-hardware"),
		"launch/ and pins no 64dd option, because that core has none")
	await _clear()

	var pbc := await _unit("power_base_converter")
	var pbc_host := await _console("genesis")
	var bare_options := (await _console("genesis"))._all_forced_options("genesis_plus_gx")
	await _bolt(pbc_host, pbc)
	_ok(pbc_host.resolve_core_name() == "genesis_plus_gx",
		"launch/ a Mega Drive with a converter on it is still a genesis_plus_gx machine")
	_ok(pbc_host.all_forced_options("genesis_plus_gx") == bare_options,
		"launch/ and the converter pins no option beyond what a bare console already pins — "
		+ "the core sees the cartridge as-is")
	await _clear()

	# The FM Sound Unit: genesis_plus_gx_ym2413 defaults to "auto", which follows
	# the ROM's own region byte and knows nothing about this room, so a bare
	# Master System is pinned "disabled" rather than left on the core's default.
	var sms_bare := await _console("mastersystem")
	_ok(sms_bare.all_forced_options("genesis_plus_gx")
			.get("genesis_plus_gx_ym2413", "") == "disabled",
		"launch/ a bare Master System pins FM off rather than trusting auto")
	await _clear()

	var sms_fm := await _console("mastersystem")
	var fm := await _unit("fm_sound_unit")
	await _bolt(sms_fm, fm)
	_ok(sms_fm.resolve_core_name() == "genesis_plus_gx",
		"launch/ a Master System with an FM unit on it is still a genesis_plus_gx machine")
	_ok(sms_fm.all_forced_options("genesis_plus_gx")
			.get("genesis_plus_gx_ym2413", "") == "enabled",
		"launch/ and with the unit on, FM is pinned on")

	# The key is Master System-specific: a Mega Drive on the very same core must
	# not be pinned by it, or every Genesis in the room would show a meaningless
	# "pinned" FM option in its options panel.
	var md_check := await _console("genesis")
	_ok(not md_check.all_forced_options("genesis_plus_gx").has("genesis_plus_gx_ym2413"),
		"launch/ and a Mega Drive on the same core is not pinned at all")
	await _clear()

	# The Expansion Pak has no BOOT row at all — it changes no core and carries
	# no media, so the forced-option pin is the only thing it does. Both cores
	# were measured (DevTools/cores/core_options_probe.gd) to already emulate WITH
	# the pak installed by default, so a BARE console is what needs pushing off
	# the core's own default, not the attached one.
	var n64_bare := await _console("n64")
	_ok(ExpansionCatalog.boot_for("n64", ["expansion_pak"]).is_empty(),
		"launch/ the pak alone has no launch recipe")
	_ok(n64_bare.all_forced_options("mupen64plus_next")
			.get("mupen64plus-ForceDisableExtraMem", "") == "True",
		"launch/ a bare N64 is pushed off mupen64plus_next's own pak-enabled default")
	_ok(n64_bare.all_forced_options("parallel_n64")
			.get("parallel-n64-disable_expmem", "") == "disabled",
		"launch/ and off parallel_n64's own default the same way")
	await _clear()

	var n64_pak := await _console("n64")
	var epak := await _unit("expansion_pak")
	await _bolt(n64_pak, epak)
	_ok(n64_pak.all_forced_options("mupen64plus_next")
			.get("mupen64plus-ForceDisableExtraMem", "") == "False",
		"launch/ with a pak bolted on, mupen64plus_next is pinned back to its own default")
	_ok(n64_pak.all_forced_options("parallel_n64")
			.get("parallel-n64-disable_expmem", "") == "enabled",
		"launch/ and parallel_n64 is pinned to match")
	await _clear()


# ── sgb ───────────────────────────────────────────────────────────────────────


## The Super Game Boy: the second object in the room a player puts a cartridge
## into and then puts into a console, and the first whose own program is a BIOS
## rather than something spawned out of the library.
func _group_sgb() -> void:
	var sgb := await _unit("super_game_boy")
	var sfc := await _console("snes")

	_ok(sgb.is_in_group("cartridge"), "sgb/ the adapter is itself a cartridge")
	var slot := sfc._cartridge_slot as XRToolsSnapZone
	_ok(slot != null and slot.snap_filter.call(sgb),
		"sgb/ and the Super Famicom's slot takes it")
	_ok(sgb.get_node_or_null("MediaBay") != null,
		"sgb/ while having a slot of its own")

	var gb := await _cart("gb", "/roms/gb/game.gb")
	_ok(sgb._accepts_media(gb), "sgb/ that slot takes a Game Boy cartridge")
	_ok(not sgb._accepts_media(await _cart("snes", "/roms/snes/x.sfc")),
		"sgb/ and refuses a Super Famicom one")
	# The Color library's cartridges go in too, as on the hardware: a black
	# dual-mode one plays, a Color-only one shows its own "Game Boy Color only".
	_ok(sgb._accepts_media(await _cart("gbc", "/roms/gbc/game.gbc")),
		"sgb/ that slot takes a Game Boy Color cartridge")

	sfc.restore_cartridge(sgb)
	sgb.restore_media_in_slot(gb)
	await _wait(5)

	# snes9x defines RETRO_GAME_TYPE_SUPER_GAME_BOY and then never advertises it,
	# so a machine pinned to the console's own default would refuse to start.
	var boot := sfc.expansion_boot()
	_ok(str(boot.get("core", "")) == "bsnes",
		"sgb/ the stack pins bsnes, not the console's own default")

	# Order is the CORE's, and it is the reverse of the BS-X pairing above: bsnes
	# declares sgb_roms[] as { "Game Boy ROM", "Super Game Boy ROM" } and assigns
	# gameBoy.location = info[0]. Handing those over the other way round would
	# give a core a .sfc where it expects a .gb and look like a broken dump.
	var sub: Dictionary = boot.get("subsystem", {})
	_ok(str(sub.get("ident", "")) == "sgb", "sgb/ and declares the sgb pairing")
	var pair := sfc.expansion_launch().expansion_roms(sub)
	_ok(pair.size() == 2 and pair[0] == "/roms/gb/game.gb",
		"sgb/ whose FIRST half is the handheld's cartridge")
	_ok(pair.size() == 2 and pair[1].get_file() == "SGB1.sfc",
		"sgb/ and whose second is the adapter's own, taken from the BIOS folder")

	# A Game Boy cartridge's save is ordinary SRAM. `writable` binds a path to the
	# SNES memory-pack region specifically, which is the BS-X pack's flash and
	# nothing else's.
	_ok(not sub.has("writable"),
		"sgb/ with neither half marked writable, unlike a memory pack")

	# Which object RetroXR thinks owns the save. Three routes could claim it and
	# only the third is right: the adapter names no save_owner so it is not a
	# unit-battery like the BS-X cartridge, and what sits in the console's own slot
	# is the adapter, which carries no save_id to key off -- so _compose_sram_path
	# falls through to the medium in the adapter's bay, the Game Boy cartridge,
	# which is where the battery physically is.
	#
	# READ WHAT THIS DOES AND DOES NOT SAY. It pins RetroXR's own answer, and that
	# answer is right. It does NOT say the file it names is the one bsnes writes,
	# because bsnes does not write it: that core returns nullptr from
	# retro_get_memory_data for every id, so SetSramPath reaches nothing, and it
	# saves through its own vfs instead -- GET_SAVE_DIRECTORY plus the ROM's base
	# name, giving save/bsnes/<rom>.srm. Measured, not deduced: playing a Game Boy
	# game through the adapter leaves exactly that file and no cart_save_dir at
	# all. So a bsnes save is keyed to a FILENAME where every other core's is keyed
	# to a cartridge, and renaming a ROM orphans it. Proving that needs a real core
	# and belongs in DevTools/cores/sgb_probe, not here.
	gb.save_id = "dk_gb"
	_ok(sfc.memcards()._expansion_holding_battery() == null,
		"sgb/ the adapter holds no battery of its own")
	# _apply_expansion_launch first, because that is what fills rom_path and
	# _compose_sram_path returns "" without one. Asking before it runs gives an
	# empty string that passes any "does not contain" check by doing nothing --
	# which is how the first draft of the case below fooled itself.
	sfc.expansion_launch().apply_expansion_launch()
	var sram := sfc.memcards()._compose_sram_path("bsnes")
	_ok(not sram.is_empty(), "sgb/ an assembled stack resolves a save path at all")
	_ok(sram.get_file() == "dk_gb.srm",
		"sgb/ so the save is keyed to the Game Boy cartridge in its bay")
	_ok(not sram.contains("super_game_boy"),
		"sgb/ and names neither adapter, so one cartridge is one save across both")

	# The adapter is spawned from a menu, never from the library, so rom_path is
	# empty for the whole of its life -- without the firmware fallback the pair is
	# one short and degrades to a plain load, silently.
	_ok(sgb.rom_path.is_empty(),
		"sgb/ the unit carries no rom_path of its own")
	await _unbolt(sgb.get_node("MediaBay") as XRToolsSnapZone, gb)
	_ok(sfc.expansion_launch().expansion_roms(sub).size() == 1,
		"sgb/ an empty bay leaves the pair incomplete, so the plain load runs")
	# Indexed defensively. Breaking rom_from_firmware empties this list, and an
	# unguarded [0] aborted the whole group on the exact regression the case is
	# here to catch -- so the later checks, including the BIOS gate, never ran.
	var alone := sfc.expansion_launch().expansion_roms(sfc.expansion_boot())
	_ok(alone.size() == 1 and alone[0].get_file() == "SGB1.sfc",
		"sgb/ and an empty adapter still boots its own cartridge")
	await _clear()

	# The 1998 revision is a different machine, and the ONLY thing that makes it
	# one is which dump it is handed. A fallback to the first firmware that
	# happens to be on disk would hand a player with both dumps the wrong one.
	var one := ExpansionCatalog.firmware_rom_path("super_game_boy")
	var two := ExpansionCatalog.firmware_rom_path("super_game_boy_2")
	_ok(one.get_file() == "SGB1.sfc" and two.get_file() == "SGB2.sfc",
		"sgb/ the two adapters run two different cartridges")
	_ok(one != two, "sgb/ which is the whole of the difference between them")
	_ok(ExpansionCatalog.firmware_rom_path("bsx_cart").is_empty(),
		"sgb/ and a unit spawned from the library keeps its own ROM")

	var boot2 := ExpansionCatalog.boot_for("snes", ["super_game_boy_2"])
	_ok(str(boot2.get("core", "")) == "bsnes"
			and str((boot2.get("subsystem", {}) as Dictionary).get("ident", "")) == "sgb",
		"sgb/ the 2 has a recipe of its own, which is what gates it separately")

	# The gate the whole feature hangs on, and the card it hangs on. Filed under
	# super_nes by the row's `card` override rather than under game_boy, which is
	# where the media rule would put it: an adapter is looked for on the card of
	# the console it goes into. Both directions are asserted, because a unit that
	# appeared on BOTH cards would pass a check that only looked at one.
	for id: String in ["super_game_boy", "super_game_boy_2"]:
		var listed := false
		for item: Dictionary in SpawnCatalog.items_for("snes"):
			if str(item.get("spawn", "")) == "expansion:%s" % id:
				listed = true
		_ok(listed,
			"sgb/ the Super Famicom card offers %s whether or not its BIOS is installed" % id)
		_ok(not _spawn_card_has("gb", id),
			"sgb/ and the Game Boy card does not also offer it")

	# The claim the comment above _units_carded_here makes. Asked of
	# ids_carded_on, which files a unit WITHOUT consulting its firmware -- the
	# menu itself cannot answer this, because a BS-X cartridge with no BS-X.bin
	# installed is absent from every card and that says nothing about which one it
	# belongs to. Getting those two confused is what this case is guarding.
	var on_sfc: Array[String] = ExpansionCatalog.ids_carded_on("snes")
	var on_gb: Array[String] = ExpansionCatalog.ids_carded_on("gb")
	var on_sv: Array[String] = ExpansionCatalog.ids_carded_on("satellaview")
	_ok(on_sfc == ["super_game_boy", "super_game_boy_2"],
		"sgb/ and the two of them are the whole of what that card carries")
	_ok(on_gb.is_empty(),
		"sgb/ with nothing left filed on the Game Boy card")
	_ok(on_sv == ["bsx_cart"],
		"sgb/ while the BS-X cartridge is filed on the Satellaview card, not here")

	await _sgb_gate_positive()
	_sgb_from_library()


## A dump in the ROM library IS the adapter, and the header is what says so.
##
## Fixtures written here rather than borrowed from the player's snes folder: the
## case has to hold on a machine that owns no Super Game Boy at all. A real dump
## is 256 KB of program and this needs 32 KB of zeroes with 21 bytes of title in
## the right place, because the only thing under test is the recognition.
func _sgb_from_library() -> void:
	var dir := "user://__sgb_selftest"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var made: Array[String] = []
	for pair: Array in [["sgb1.sfc", "Super GAMEBOY"], ["sgb2.sfc", "Super GAMEBOY2"],
			["game.sfc", "SOME OTHER GAME"]]:
		var path: String = dir.path_join(str(pair[0]))
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			_ok(false, "sgb/ can write a library fixture")
			return
		var blob := PackedByteArray()
		blob.resize(0x8000)
		f.store_buffer(blob)
		f.seek(0x7FC0)
		f.store_buffer(str(pair[1]).rpad(21).to_ascii_buffer())
		f.close()
		made.append(path)

	_ok(ExpansionCatalog.adapter_for_rom(made[0]) == "super_game_boy",
		"sgb/ a dump whose header says Super GAMEBOY spawns the adapter")
	# The one a filename rule gets wrong. "Super Game Boy 2 (Japan)" and "Super
	# Game Boy (World) (Rev 2)" both contain a 2, and only one of them is the
	# other machine.
	_ok(ExpansionCatalog.adapter_for_rom(made[1]) == "super_game_boy_2",
		"sgb/ and the 1998 header spawns the OTHER adapter, not that one")
	_ok(ExpansionCatalog.adapter_for_rom(made[2]).is_empty(),
		"sgb/ while an ordinary Super Famicom game stays a cartridge")
	_ok(ExpansionCatalog.adapter_for_rom("").is_empty()
			and ExpansionCatalog.adapter_for_rom(dir.path_join("nope.sfc")).is_empty(),
		"sgb/ and a missing file is not an adapter either")

	# A copier-headered dump is the same ROM shifted 512 bytes. Detected from the
	# size, which is the only thing that distinguishes one.
	var padded: String = dir.path_join("headered.smc")
	var g := FileAccess.open(padded, FileAccess.WRITE)
	if g != null:
		var pad := PackedByteArray()
		pad.resize(512)
		g.store_buffer(pad)
		g.store_buffer(FileAccess.get_file_as_bytes(made[0]))
		g.close()
		made.append(padded)
		_ok(ExpansionCatalog.adapter_for_rom(padded) == "super_game_boy",
			"sgb/ including one carrying a copier header")

	for path: String in made:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dir))


## Drive the gate BOTH ways, whichever way this machine happens to be set up.
##
## The path is derived from the core name and cannot be pointed elsewhere, so
## this works on the REAL bsnes BIOS folder -- the same bargain romm_tests makes
## with the roms root, and restored at both ends the same way.
##
## Two routes to the same four checks, because the count must not depend on
## whether the player owns a dump. With no dump installed a scratch file is
## written and removed; with one installed it is moved ASIDE and put back, which
## is the only way to see the shut direction on a machine that can already play.
## A rename within one directory, never a copy: a 256 KB read-write of somebody's
## BIOS to prove a menu row is the wrong trade.
func _sgb_gate_positive() -> void:
	var dest := ExpansionCatalog.firmware_rom_path("super_game_boy")
	if dest.is_empty():
		_ok(false, "sgb/ the adapter names a firmware path at all")
		return
	var aside := dest + ".expansion_tests_backup"
	# A previous run that died mid-swap left the player with no BIOS and a file
	# they would never think to look for. Put it back before doing anything else.
	if FileAccess.file_exists(aside) and not FileAccess.file_exists(dest):
		DirAccess.rename_absolute(aside, dest)
		print("[exp] sgb/ restored an SGB1.sfc left aside by an earlier run")

	var real := FileAccess.file_exists(dest)
	if real:
		DirAccess.rename_absolute(dest, aside)
		_refresh_firmware()
		_ok(not ExpansionCatalog.firmware_present("super_game_boy"),
			"sgb/ with the dump moved away the adapter cannot start")
		_ok(_spawn_card_has("snes", "super_game_boy")
				and str(ExpansionCatalog.missing_row("super_game_boy").get("path", "")) == "SGB1.sfc",
			"sgb/ but the Super Famicom card keeps its row, and power-on names SGB1.sfc")
		DirAccess.rename_absolute(aside, dest)
		_refresh_firmware()
		_ok(FileAccess.file_exists(dest), "sgb/ and the player's dump is put back")
		_ok(ExpansionCatalog.firmware_present("super_game_boy"),
			"sgb/ which brings the adapter back with it")
		return

	DirAccess.make_dir_recursive_absolute(dest.get_base_dir())
	var f := FileAccess.open(dest, FileAccess.WRITE)
	if f == null:
		_ok(false, "sgb/ can write to the BIOS folder to drive the gate")
		return
	f.store_string("retroxr expansion_tests scratch, safe to delete")
	f.close()
	_refresh_firmware()
	_ok(ExpansionCatalog.firmware_present("super_game_boy"),
		"sgb/ a dump on disk makes the adapter available")
	_ok(_spawn_card_has("snes", "super_game_boy"),
		"sgb/ and the Super Famicom card grows a row for it")
	DirAccess.remove_absolute(dest)
	_refresh_firmware()
	_ok(not FileAccess.file_exists(dest), "sgb/ and the scratch dump is cleaned up")
	_ok(not ExpansionCatalog.firmware_present("super_game_boy"),
		"sgb/ which withdraws the adapter again")


## Drop the cached verdict. FirmwareState keys on size and mtime, so a file that
## appeared or vanished since the last look is simply not noticed.
func _refresh_firmware() -> void:
	FirmwareState.shared().evaluate("bsnes", FirmwareRequirements.for_core("bsnes"))


func _spawn_card_has(systemid: String, expansion_id: String) -> bool:
	for item: Dictionary in SpawnCatalog.items_for(systemid):
		if str(item.get("spawn", "")) == "expansion:%s" % expansion_id:
			return true
	return false


# ── sufami ────────────────────────────────────────────────────────────────────


## The Sufami Turbo: the only unit here that takes TWO cartridges, and the reason
## a bay is addressed by index at all.
func _group_sufami() -> void:
	var unit := await _unit("sufami_turbo")
	var sfc := await _console("snes")

	_ok(unit.get_bay_count() == 2, "sufami/ the adapter has two bays")
	var a := unit.get_node_or_null("MediaBay") as XRToolsSnapZone
	var b := unit.get_node_or_null("MediaBay2") as XRToolsSnapZone
	_ok(a != null and b != null and a != b,
		"sufami/ which are two distinct snap zones")

	# The geometry, computed rather than eyeballed, so it keeps holding if either
	# the box or the cartridge is retuned later.
	var cart := MediaDimensions.cart_size("sufami")
	var box := ExpansionCatalog.size_of("sufami_turbo")
	_ok(a != null and b != null and absf(a.position.x - b.position.x) >= cart.x,
		"sufami/ far enough apart that two cartridges do not overlap")
	_ok(a != null and b != null
			and absf(a.position.x) + cart.x * 0.5 <= box.x * 0.5
			and absf(b.position.x) + cart.x * 0.5 <= box.x * 0.5,
		"sufami/ and near enough in that neither hangs off the shell")

	# The mouths are placed independently of the zones, so a unit can catch a
	# cartridge where no hole is drawn. Match them up by X.
	var mouths: Array[float] = []
	for child in unit._body.get_children():
		if str(child.name).begins_with("WellMouth"):
			mouths.append((child as Node3D).position.x)
	mouths.sort()
	_ok(mouths.size() == 2, "sufami/ with a visible mouth cut for each")
	_ok(mouths.size() == 2 and a != null and b != null
			and is_equal_approx(mouths[0], minf(a.position.x, b.position.x))
			and is_equal_approx(mouths[1], maxf(a.position.x, b.position.x)),
		"sufami/ and each mouth over the bay it belongs to")

	# The case that catches a missing bind: two zones both writing slot 0 look
	# perfectly healthy until you ask which cartridge is in which.
	var cart_a := await _cart("sufami", "/roms/sufami/A.sfc")
	var cart_b := await _cart("sufami", "/roms/sufami/B.sfc")
	_ok(unit._accepts_media(cart_a), "sufami/ a bay takes a Sufami Turbo cart")
	_ok(not unit._accepts_media(await _cart("nes", "/roms/nes/x.nes")),
		"sufami/ and refuses what is not one")
	unit.restore_media_in_slot(cart_a, 0)
	unit.restore_media_in_slot(cart_b, 1)
	await _wait(5)
	_ok(unit.get_media(0) == cart_a and unit.get_media(1) == cart_b,
		"sufami/ the two slots hold two different cartridges")
	_ok(unit.get_media_path(0) == "/roms/sufami/A.sfc"
			and unit.get_media_path(1) == "/roms/sufami/B.sfc",
		"sufami/ and report them apart")

	sfc.restore_cartridge(unit)
	await _wait(5)
	var boot := sfc.expansion_boot()
	_ok(str(boot.get("core", "")) == "snes9x", "sufami/ the stack pins snes9x")

	# snes9x defines RETRO_GAME_TYPE_SUFAMI_TURBO and advertises no subsystem for
	# it, so the reachable path is the Multi-Cart Link, cart A first.
	var sub: Dictionary = boot.get("subsystem", {})
	_ok(str(sub.get("ident", "")) == "multicart_addon",
		"sufami/ and pairs the carts through the Multi-Cart Link")
	var pair := sfc.expansion_launch().expansion_roms(sub)
	_ok(pair == ["/roms/sufami/A.sfc", "/roms/sufami/B.sfc"],
		"sufami/ handing over slot A first, then slot B")
	_ok(not sub.has("writable"),
		"sufami/ with neither cartridge marked writable")

	# Two cartridges, two batteries. snes9x answers RETRO_MEMORY_SAVE_RAM with
	# slot A's SRAM alone, so slot B needs a file of its own or a linked pair
	# keeps half its progress and loses the rest without saying so.
	var path_a := SramPaths.cart_save_path("sufami", "snes9x", sfc.rom_path,
		str(cart_a.get("save_id")))
	var path_b := sfc.slot_b_save_path("snes9x")
	_ok(path_b.get_file() == str(cart_b.get("save_id")) + ".srm",
		"sufami/ the second cartridge has a save file of its own")
	_ok(not path_b.is_empty() and path_b != path_a,
		"sufami/ which is not the first cartridge's")

	# Keyed off the CARTRIDGE and not the well it happens to be in, so a game
	# lent to a different pairing brings its progress and does not overwrite
	# whatever was there.
	var cart_c := await _cart("sufami", "/roms/sufami/C.sfc")
	await _unbolt(b, cart_b)
	unit.restore_media_in_slot(cart_c, 1)
	await _wait(5)
	_ok(sfc.slot_b_save_path("snes9x").get_file()
			== str(cart_c.get("save_id")) + ".srm",
		"sufami/ and the save follows the cartridge, not the slot")
	await _unbolt(b, cart_c)
	unit.restore_media_in_slot(cart_b, 1)
	await _wait(5)
	_ok(sfc.slot_b_save_path("snes9x") == path_b,
		"sufami/ so putting the first one back finds its own save again")

	# One cartridge is a machine in its own right: the core sniffs a lone cart's
	# header and maps slot B empty. The pair must come up SHORT rather than
	# doubling the one cartridge it has.
	await _unbolt(b, cart_b)
	_ok(sfc.expansion_launch().expansion_roms(sub).size() == 1,
		"sufami/ one empty slot leaves the pair incomplete, so the plain load runs")
	_ok(sfc.expansion_launch().expansion_roms(sfc.expansion_boot()) == ["/roms/sufami/A.sfc"],
		"sufami/ and a single cartridge boots on its own")
	await _clear()

	# The regression guard for every OTHER unit: slot 1 must answer "nothing",
	# not crash and not quietly hand back slot 0's cartridge.
	var one_bay := await _unit("sega_32x")
	_ok(one_bay.get_bay_count() == 1, "sufami/ a 32X still has one bay")
	_ok(one_bay.get_media(1) == null and one_bay.get_media_path(1) == "",
		"sufami/ whose second slot is empty rather than an alias of its first")
	var md := await _console("genesis")
	md.restore_cartridge(one_bay)
	await _wait(5)
	_ok(md.slot_b_save_path("picodrive").is_empty(),
		"sufami/ and asks for no second save file at all")
	await _clear()

	await _sufami_gate()


## The BIOS gate, driven both ways. Same bargain as the Super Game Boy's: the
## path is derived from the core name and cannot be pointed elsewhere, so a real
## dump is moved aside and put straight back.
func _sufami_gate() -> void:
	var dest := FirmwareRequirements.destination("snes9x", "STBIOS.bin")
	var aside := dest + ".expansion_tests_backup"
	if FileAccess.file_exists(aside) and not FileAccess.file_exists(dest):
		DirAccess.rename_absolute(aside, dest)
		print("[exp] sufami/ restored an STBIOS.bin left aside by an earlier run")

	if FileAccess.file_exists(dest):
		DirAccess.rename_absolute(dest, aside)
		_refresh_snes9x_firmware()
		_ok(not ExpansionCatalog.firmware_present("sufami_turbo"),
			"sufami/ with the shell moved away the adapter cannot start")
		_ok(_spawn_card_has("sufami", "sufami_turbo")
				and str(ExpansionCatalog.missing_row("sufami_turbo").get("path", "")) == "STBIOS.bin",
			"sufami/ but its card still offers it, and power-on names STBIOS.bin")
		DirAccess.rename_absolute(aside, dest)
		_refresh_snes9x_firmware()
		_ok(FileAccess.file_exists(dest), "sufami/ and the player's dump is put back")
		_ok(ExpansionCatalog.firmware_present("sufami_turbo"),
			"sufami/ which brings the adapter back with it")
		return

	DirAccess.make_dir_recursive_absolute(dest.get_base_dir())
	var f := FileAccess.open(dest, FileAccess.WRITE)
	if f == null:
		_ok(false, "sufami/ can write to the BIOS folder to drive the gate")
		return
	f.store_string("retroxr expansion_tests scratch, safe to delete")
	f.close()
	_refresh_snes9x_firmware()
	_ok(ExpansionCatalog.firmware_present("sufami_turbo"),
		"sufami/ a shell on disk makes the adapter available")
	_ok(_spawn_card_has("sufami", "sufami_turbo"),
		"sufami/ and its card offers it")
	DirAccess.remove_absolute(dest)
	_refresh_snes9x_firmware()
	_ok(not FileAccess.file_exists(dest), "sufami/ and the scratch shell is cleaned up")
	_ok(not ExpansionCatalog.firmware_present("sufami_turbo"),
		"sufami/ which withdraws the adapter again")


func _refresh_snes9x_firmware() -> void:
	FirmwareState.shared().evaluate("snes9x", FirmwareRequirements.for_core("snes9x"))


func _run() -> void:
	if _want("fit"):
		await _group_fit()
	if _want("join"):
		await _group_join()
	if _want("builtin"):
		await _group_builtin()
	if _want("tower"):
		await _group_tower()
	if _want("media"):
		await _group_media()
	if _want("launch"):
		await _group_launch()
	if _want("sgb"):
		await _group_sgb()
	if _want("sufami"):
		await _group_sufami()
	if _want("slot2"):
		await _group_slot2()
	if _want("disk"):
		await _group_disk()
	if _want("memory"):
		await _group_memory()
	if _want("scd_storage"):
		await _group_scd_storage()
	if _want("scd_boot"):
		await _group_scd_boot()
	if _want("scd_missing"):
		await _group_scd_missing()
	if _want("saturn"):
		await _group_saturn()
	if _want("three_do"):
		await _group_three_do()
	if _want("saturncart"):
		await _group_saturncart()
	if _want("vcdcard"):
		await _group_vcdcard()
	if _want("spacer"):
		await _group_spacer()
	if _want("segacd2"):
		await _group_segacd2()
	if _want("markets"):
		await _group_markets()
	if _want("lockon"):
		await _group_lockon()
	if _want("passslot"):
		await _run_passslot()
	if _want("voice"):
		await _run_voice()
	if _want("ramadapter"):
		await _group_ramadapter()
	if _want("lead"):
		await _group_lead()
	if _want("body"):
		await _group_body()
	if _want("serial"):
		await _group_serial()
	if _want("n64body"):
		await _group_n64body()


# ── n64body/ — the Nintendo 64 shell's own keys, flaps, lamp and sockets ──


func _group_n64body() -> void:
	var n64 := await _console("n64")
	var model := n64.get_model() as RetroSystemModelNintendo64
	var power := model.get_node("Shell/PowerSwitch") as MeshInstance3D
	var reset := model.get_node("Shell/ResetButton") as MeshInstance3D
	var rows := [["PowerButton", power, Vector3(0, 0, -0.003)], ["ResetButton", reset, Vector3(0, -0.002, 0)]]
	var to_sys := n64.global_transform.affine_inverse()
	for row: Array in rows:
		var btn := n64.get_node(row[0] as String) as VRButton
		var key := row[1] as MeshInstance3D
		var what := "n64body/%s: " % row[0]
		_ok(not (btn.get_node("ButtonMesh") as Node3D).visible, what + "the cabinet's own cap is put away")
		# Its box is on the key, and over the case's collision: a box standing over the keys
		# once made both of them unreachable.
		var at := to_sys * (btn.get_node("CollisionShape3D") as Node3D).global_position
		var mid := (to_sys * key.global_transform) * key.get_aabb().get_center()
		_ok(Vector2(at.x - mid.x, at.z - mid.z).length() < 0.001, what + "its box is on the case's key")
		for col: CollisionShape3D in n64.find_children("*CollisionShape3D", "CollisionShape3D", false, false):
			if col.shape is BoxShape3D:
				var half := (col.shape as BoxShape3D).size * 0.5
				_ok(not AABB(col.position - half, half * 2.0).has_point(at), what + "and not inside the case's %s" % col.name)
		var rest := key.position
		btn.set_latched_pressed(true)
		await get_tree().create_timer(0.3).timeout
		_ok((key.position - rest).distance_to(row[2] as Vector3) < 0.0004, what + "pressed, it moves its key the right way")
		btn.set_latched_pressed(false)
		await get_tree().create_timer(0.3).timeout
		_ok(key.position.distance_to(rest) < 0.0002, what + "and let go, back")

	var off := power.position
	var lens := (model.get_node("Shell/PowerLED") as MeshInstance3D).get_active_material(0) as StandardMaterial3D
	_ok(lens.emission_energy_multiplier == 0.0, "n64body/switched off, the lamp is dark")
	model.on_power_on()
	await get_tree().create_timer(0.3).timeout
	_ok(lens.emission_energy_multiplier > 1.0, "n64body/switched on, it is lit")
	_ok(power.position.z < off.z - 0.0025, "n64body/and POWER stays slid back")
	model.on_power_off()
	await get_tree().create_timer(0.3).timeout
	_ok(lens.emission_energy_multiplier == 0.0 and power.position.distance_to(off) < 0.0002,
		"n64body/switched off, both go back")

	var front := model.get_node("Shell/CartridgeFlapFront") as Node3D
	var rear := model.get_node("Shell/CartridgeFlapRear") as Node3D
	model.play_cartridge_insert(null, null)
	await get_tree().create_timer(0.3).timeout
	# Each hinges on its outer edge and must swing DOWN: the front one's free edge is behind
	# its hinge and the rear one's in front.
	_ok((front.transform * Vector3(0, 0, -0.008)).y < front.position.y - 0.006
		and (rear.transform * Vector3(0, 0, 0.008)).y < rear.position.y - 0.006,
		"n64body/a cartridge pushes both flaps down into the slot")
	model.play_cartridge_eject(null, null)
	await get_tree().create_timer(0.3).timeout
	_ok(absf(front.rotation.x) < 0.01 and absf(rear.rotation.x) < 0.01, "n64body/and they shut behind it")

	var hidden := 0
	for i in range(1, 5):
		var recess := n64.get_node("ControllerPort%d" % i).get_node_or_null("PortRecess") as Node3D
		hidden += 1 if recess != null and not recess.visible else 0
	_ok(hidden == 4, "n64body/the case's own four sockets, not the cabinet's", str(hidden))
	_ok(model.has_baked_shell() and not (n64.get_node("SystemNameLabel") as Node3D).visible, "n64body/its badge stays blank: no plate is laid over it")
	# What the shell draws itself is not drawn a second time by the game's plain parts.
	var plate := n64.find_child("ExpansionSocket", true, false).get_node_or_null("ConnectorPlate") as Node3D
	_ok(plate != null and not plate.visible, "n64body/the bay's connector is the shell's own")
	var jacks := 0
	for port: Node in n64.find_children("*", "RcaPort", true, false):
		for child in port.get_children():
			jacks += 1 if str(child.name).ends_with("AvJack") and (child as Node3D).visible else 0
	_ok(jacks == 0, "n64body/and so is MULTI OUT", str(jacks))
	# No logo: the lettering texture the export came with had the oval in an unused corner.
	var marks := (load("res://imported-assets/consoles/nintendo_64/n64_emboss.png") as Texture2D).get_image()
	if marks.is_compressed():
		marks.decompress()
	var inked := 0
	for x in range(int(marks.get_width() * 0.52), marks.get_width() - 2, 2):
		for y in range(int(marks.get_height() * 0.80), int(marks.get_height() * 0.92), 2):
			inked += 1 if marks.get_pixel(x, y).a > 0.1 else 0
	_ok(inked == 0, "n64body/no logo in the lettering", str(inked))

	# The supply is its own plug, and its back rests behind the case: at another marker of the
	# same name (the export has one at the bay's plug) it stood buried, out through the side.
	var dock := n64.get_node_or_null("PowerInlet") as Node3D
	_ok(dock != null and dock.global_position.distance_to((model.get_node("Rear/PsuSeat") as Node3D).global_position) < 0.001,
		"n64body/the power supply docks with its back behind the case", str(n64.to_local(dock.global_position) if dock != null else Vector3.ZERO))

	# The cover over the EXT opening makes way for the 64DD's plug.
	var ext := model.get_node("Shell/EXTCover") as Node3D
	_ok(ext.visible, "n64body/its EXT cover is on")
	var drive := await _unit("nintendo_64dd")
	await _bolt(n64, drive)
	_ok(not ext.visible, "n64body/on the 64DD it is off, the drive's plug goes up there")
	_unbolt(drive.get_socket(), n64)
	await _wait(5)
	_ok(ext.visible, "n64body/and lifted off the drive, on again")

	# A second console's lamp is its own.
	var other := await _console("n64")
	other.get_model().on_power_on()
	_ok(lens.emission_energy_multiplier == 0.0, "n64body/one console's lamp does not light another's")

	# xenu.n64 extends the class with none of these parts and still calls into it.
	var bare := RetroSystemModelNintendo64.new()
	add_child(bare)
	bare.play_cartridge_insert(null, null)
	bare.on_power_on()
	bare.on_power_off()
	# Its shell is called "Shell" too, so the name alone must not be taken for the game's.
	var theirs := Node3D.new()
	theirs.name = "Shell"
	var cover := MeshInstance3D.new()
	cover.name = "EXTCover"
	theirs.add_child(cover)
	bare.add_child(theirs)
	bare.block_port_cover("n64_ext", true)
	_ok(bare._own_shell() == null and cover.visible, "n64body/a model that extends it keeps its own shell's parts to itself")
	bare.free()
	await _clear()


## The colors a 64DD's slot lip is drawn in, over every level of its shell: one, or it changes
## with distance.
func _lip_colors(unit: RetroExpansion) -> Array:
	var seen: Array = []
	for n in unit.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in (mi.mesh.get_surface_count() if mi.mesh != null else 0):
			var mat := mi.get_active_material(i) as BaseMaterial3D
			if mat != null and mat.resource_name == "DD_Fascia" and not seen.has(mat.albedo_color):
				seen.append(mat.albedo_color)
	return seen


# ── segacd2/ — the Sega CD Model 2 ──────────────────────────────────────────

const _MIXING_CABLE := preload("res://Scenes/Objects/cables/sega_cd_mixing_cable.tscn")
const _CD2_SPACER := preload("res://Scenes/Objects/peripherals/sega_cd2_spacer.tscn")
const _DISC := preload("res://Scenes/Objects/media/disc.tscn")
const _TV_SCENE := preload("res://Scenes/Objects/tv.tscn")
const _COMPOSITE := preload("res://Scenes/Objects/cables/composite_cable.tscn")
const _TRS_PORT := preload("res://Scenes/Objects/cables/trs_port.tscn")


## A world point in the drive's shell frame (the RetroXR-models model's), in mm.
func _in_shell_mm(cd: RetroExpansion, world: Vector3) -> Vector3:
	var shell := cd.get_node("Shell") as Node3D
	return shell.global_transform.affine_inverse() * world * 1000.0


## The drive's wall in its shell's frame, mm: the patent's 22.5 stretched to Sega's
## published 396 width (SegaCd2Primitive.SX), as the model's ConsoleSeats are.
const _CD2_WALL := 22.5 * SegaCd2Primitive.SX


func _group_segacd2() -> void:
	var cd := await _unit("sega_cd")
	var shell := cd.get_node_or_null("Shell") as Node3D
	_ok(shell is SegaCd2Primitive, "segacd2/ the drive wears the Model 2 stand-in")
	_ok(shell != null and (shell.scale - Vector3.ONE).length() < 0.001,
		"segacd2/ fitted 1:1: the row's size is its true bounds")
	if shell == null:
		await _clear()
		return
	# The console's foot lands on the drive's left wall, on the deck.
	var socket := cd.get_socket()
	var at := _in_shell_mm(cd, socket.global_position)
	_ok(at.distance_to(Vector3(_CD2_WALL, 43.0, 0.0)) < 0.1,
		"segacd2/ the socket is at the drive's wall, on the deck (%s)" % at)
	_ok(cd.get_node_or_null("CollisionShape3D2") != null and cd.get_node_or_null("PointerArea/CollisionShape3D2") != null,
		"segacd2/ two boxes, the base and the drive, so the console is not inside the unit's")

	var md := await _console("genesis")
	await _bolt(md, cd)
	_ok(md.expansion_ids().has("sega_cd"), "segacd2/ the Genesis bolts on")
	# The ACCESS lamp follows genesis_plus_gx's LED 1 (the sub-CPU's LEDR bit), not its
	# LED 0 (the Z80), which the lamp followed when the index was the Satellaview's 0.
	var lib := md.get_libretro_node()
	var lamp_mat := (cd.get_node("Shell/AccessLed") as MeshInstance3D).get_active_material(0) as BaseMaterial3D
	lib.emit_signal("led_state", 0, true)
	_ok(not lamp_mat.emission_enabled, "segacd2/ the core's LED 0 (the Z80) leaves the ACCESS lamp dark")
	lib.emit_signal("led_state", 1, true)
	_ok(lamp_mat.emission_enabled, "segacd2/ its LED 1 lights the ACCESS lamp")
	lib.emit_signal("led_state", 1, false)
	_ok(not lamp_mat.emission_enabled, "segacd2/ and puts it out again")
	lib.emit_signal("led_state", 0, false)
	var box := md.body_aabb()
	# Its right side (its expansion edge) against the wall, its underside on the deck,
	# centred in depth: a Model 2's origin lands at the model's ConsoleSeat (-86.61).
	var right := _in_shell_mm(cd, md.global_transform * Vector3(box.end.x, box.position.y, box.get_center().z))
	_ok(right.distance_to(Vector3(_CD2_WALL, 43.0, 0.0)) < 0.5,
		"segacd2/ its right side is against the drive's wall (%s)" % right)
	var origin := _in_shell_mm(cd, md.global_position)
	_ok(absf(origin.x + 86.61) < 1.0,
		"segacd2/ a Model 2 (%.1f wide) stands at the model's ConsoleSeat x -86.61 (%.1f)" % [box.size.x * 1000.0, origin.x])
	# A Model 1 is 280 wide (the xenu.genesis1 shell's report): the same foot puts its
	# origin at -116.61, where the spacer's model seats it.
	var wide := RetroSystemModelGenesis.new()
	var foot := wide.expansion_foot(AABB(Vector3(-0.140, 0.0, -0.106), Vector3(0.280, 0.0688, 0.212)))
	wide.free()
	_ok(absf((_CD2_WALL - foot.x * 1000.0) + 116.61) < 0.01 and is_zero_approx(foot.z),
		"segacd2/ a Model 1's foot is its right side too, putting it at -116.61")

	# The lid and the disc: the shell's own.
	var tray := cd.get("_tray") as MediaTray
	var shell_lid := cd.get_node("Shell/LidPivot") as Node3D
	var hinge := cd.get("_lid_hinge") as VRSpringLatchedHinge
	# Spring-loaded, as a PlayStation's: the hinge moves the shell's lid, not the tray.
	_ok(tray != null and tray.lid_pivot == null and hinge != null and cd.get("_spring_lid") == shell_lid,
		"segacd2/ the lid that swings is the shell's, on a spring-latched hinge")
	_ok(hinge != null and hinge.is_latched_closed() and is_zero_approx(shell_lid.rotation.x),
		"segacd2/ it starts latched shut")
	var bay := cd.get_node("MediaBay") as Node3D
	_ok(_in_shell_mm(cd, bay.global_position).distance_to(Vector3(106.0 * SegaCd2Primitive.SX, 72.6, 8.0)) < 0.1,
		"segacd2/ a disc lies on the hub, at the model's DiscSeat")
	if tray != null and hinge != null:
		tray.set_open(true, false)
		_ok(is_equal_approx(shell_lid.rotation_degrees.x, -85.0) and not hinge.is_latched_closed(),
			"segacd2/ the lid opens 85 degrees, front edge up")
		tray.set_open(false, false)
		_ok(is_zero_approx(shell_lid.rotation.x) and hinge.is_latched_closed(), "segacd2/ and a restored close latches it")
		# OPEN releases the latch and the spring takes it up; OPEN again does nothing.
		cd.call("_on_open_pressed")
		await _wait(30)
		_ok(tray.is_open() and shell_lid.rotation_degrees.x < -80.0,
			"segacd2/ OPEN springs the lid up (%.1f degrees)" % shell_lid.rotation_degrees.x)
		cd.call("_on_open_pressed")
		await _wait(10)
		_ok(tray.is_open() and shell_lid.rotation_degrees.x < -80.0, "segacd2/ OPEN again leaves it open")
		# A hand pushes it home: it latches, and the tray closes behind it.
		hinge.latch_closed()
		_ok(not tray.is_open() and is_zero_approx(shell_lid.rotation.x), "segacd2/ pushed home by hand, it latches and the tray closes")
		# A disc on the hub in the open drive is what the desktop ray takes: the drive's
		# boxes stop at the well's floor under the lid's opening.
		tray.set_open(true, false)
		var disc := _DISC.instantiate() as RetroDisc
		disc.systemid = "segacd"
		disc.rom_path = "/roms/segacd/game.chd"
		disc.position = Vector3(0, 3, 0)
		disc.freeze = true
		add_child(disc)
		_spawned.append(disc)
		await _wait(6)
		cd.restore_media_in_slot(disc)
		await _wait(6)
		var grabber := Node3D.new()
		add_child(grabber)
		_spawned.append(grabber)
		var dspace := get_viewport().get_world_3d().direct_space_state
		var took := 0
		for eye: Vector3 in [Vector3(0.0, 0.45, 0.35), Vector3(0.15, 0.4, 0.3), Vector3(-0.1, 0.35, 0.4)]:
			var from := disc.global_position + eye
			var t := InteractionResolver.resolve_desktop(dspace, from, from + (disc.global_position - from).normalized() * 2.0, grabber)
			if t.is_valid() and t.can_grab and t.highlight_node == disc:
				took += 1
			else:
				print("[exp] the reticle from %s took %s at %s" % [eye,
					t.hit_node.name if t.is_valid() and t.hit_node else "nothing", _in_shell_mm(cd, t.position)])
		_ok(took == 3, "segacd2/ the desktop reticle aimed at a disc in the open drive takes the disc (%d of 3)" % took)
		tray.set_open(false, false)
	var eject := cd.get_node_or_null("EjectButton") as VRButton
	var knob := cd.get_node("Shell/EjectButton") as MeshInstance3D
	_ok(eject != null and knob.visible and eject.depress_depth == 0.002,
		"segacd2/ OPEN is the knob on the drive's front, pressed 2 mm")
	# It lies in the gray nose's slope and presses square into it: its face's normal
	# and its press both run along the nose's (54 degrees, falling to the front).
	var nose_out := Vector3(0.0, 16.0, 22.0).normalized()
	var face := (cd.global_transform.basis.inverse() * knob.global_transform.basis.y).normalized()
	var press := (cd.global_transform.basis.inverse() * (eject.global_transform.basis * eject.depress_axis)).normalized() 		if eject != null else Vector3.ZERO
	_ok(face.dot(nose_out) > 0.999, "segacd2/ the OPEN plate lies in the nose's slope (%s)" % face)
	_ok(press.dot(-nose_out) > 0.99, "segacd2/ and presses square into it (%s)" % press)
	var size := knob.get_aabb().size * 1000.0
	_ok(size.x >= 23.0, "segacd2/ and is the larger plate, %.0f mm across" % size.x)
	# The desktop pointer reaches it: the resolver the reticle runs, aimed at the knob
	# from a seat in front, above and to the right. Its box was once on the drive's
	# right face, and the drive's box stood in front of the knob.
	var kc := knob.global_transform * knob.get_aabb().get_center()
	var space := get_viewport().get_world_3d().direct_space_state
	var hits := 0
	for eye: Vector3 in [Vector3(0.0, 0.45, 0.6), Vector3(0.25, 0.3, 0.5), Vector3(0.2, 0.05, 0.6)]:
		var from := cd.global_position + eye
		var t := InteractionResolver.resolve_desktop(space, from, from + (kc - from).normalized() * 2.0, null)
		if t.is_valid() and t.action_node == eject:
			hits += 1
		else:
			print("[exp] the reticle from %s took %s" % [eye, t.action_node.name if t.is_valid() and t.action_node else "nothing"])
	_ok(hits == 3, "segacd2/ the desktop reticle aimed at the knob takes OPEN from every seat (%d of 3)" % hits)

	# The spacer clips on at the platform's left end, in the drive's frame.
	var spacer := _CD2_SPACER.instantiate() as SegaCd2Spacer
	spacer.freeze = true
	add_child(spacer)
	_spawned.append(spacer)
	await _wait(5)
	# Let go where its ghost shows it: the mount takes only a body inside its sphere,
	# and at the shell's origin it was 22 cm from the bar, so the ghost lit and the
	# spacer fell away. Through the zone's real release path, not a restore.
	var mount := cd.get_node("AccessoryMount") as XRToolsSnapZone
	# In a hand, as a real offer is: an empty zone watches only while one holds something.
	XRToolsSnapZone.note_hold(spacer, true)
	spacer.global_transform = mount.snap_pose_for(spacer)
	await _wait(10)
	_ok(mount.get("_object_in_grab_area").has(spacer),
		"segacd2/ offered where its ghost shows it, the spacer's body is in the mount's reach")
	XRToolsSnapZone.note_hold(spacer, false)
	mount.call("_on_target_dropped", spacer)
	await _wait(5)
	_ok(cd.get_accessory() == spacer and spacer.get_unit() == cd,
		"segacd2/ let go there, it clips on and each knows the other")
	if cd.get_accessory() != spacer:
		cd.restore_accessory(spacer)
		await _wait(5)
	_ok(spacer.global_position.distance_to(shell.global_position) < 0.001,
		"segacd2/ in the drive's frame, as modelled")
	_ok(_in_shell_mm(cd, (spacer.get_node("Model/Bar") as Node3D).global_position).x < -198.0,
		"segacd2/ beyond the base's left end")
	_ok(md.get_collision_exceptions().has(spacer), "segacd2/ and exempt from the console standing over it")

	# LINE OUT and MIXING on the back.
	var line_l := cd.get_node_or_null(ExpansionAudio.LEFT_NAME) as HostLineOut
	var line_r := cd.get_node_or_null(ExpansionAudio.RIGHT_NAME) as HostLineOut
	var mix := cd.get_node_or_null(ExpansionAudio.MIXING_NAME) as TrsPort
	_ok(line_l != null and line_r != null and mix != null, "segacd2/ LINE OUT L and R and MIXING are built")
	if line_l == null or line_r == null or mix == null:
		await _clear()
		return
	_ok(line_l.channel == RcaPort.Channel.AUDIO_L and line_r.channel == RcaPort.Channel.AUDIO_R
		and line_l.direction == RcaPort.Direction.OUT and mix.direction == RcaPort.Direction.IN,
		"segacd2/ LEFT, RIGHT out and MIXING in")
	for port: Node3D in [line_l, line_r, mix]:
		var p := _in_shell_mm(cd, port.global_position)
		var face_out := port.global_transform.basis.z.normalized().dot(-cd.global_transform.basis.z.normalized())
		_ok(p.z < -110.0 and face_out > 0.99, "segacd2/ %s on the back, facing out (%s)" % [port.name, p])
	_ok(_in_shell_mm(cd, line_l.global_position).x < _in_shell_mm(cd, line_r.global_position).x,
		"segacd2/ LEFT is left of RIGHT seen from the front (the model's x -37.4 and -24.9)")

	# A Model 2 Genesis on it: its sound reaches the drive through the connector.
	_ok(ExpansionAudio.carrier(cd) == md and line_l.get_device() == md,
		"segacd2/ with a Model 2 on it, the LINE OUT is the console's")
	_ok(line_l.save_owner() == cd, "segacd2/ and a lead in it is saved under the drive")
	var tv := _TV_SCENE.instantiate() as RetroTV
	tv.freeze = true
	tv.position = Vector3(_spawned.size() * 2.0, 1, 3)
	add_child(tv)
	tv.add_to_group("spawned")
	_spawned.append(tv)
	var lead := _COMPOSITE.instantiate() as Node3D
	lead.position = tv.position + Vector3(0, 0, 0.6)
	add_child(lead)
	_spawned.append(lead)
	await _wait(20)
	line_l.pick_up_object(lead.get_node("PlugA1") as RcaPlug)
	(tv.get_node("AudioLIn") as RcaPort).pick_up_object(lead.get_node("PlugB1") as RcaPlug)
	line_r.pick_up_object(lead.get_node("PlugA2") as RcaPlug)
	(tv.get_node("AudioRIn") as RcaPort).pick_up_object(lead.get_node("PlugB2") as RcaPlug)
	await _wait(25)
	var feed := AvSource.resolve(md, true)
	_ok(feed.audio_sink == tv and feed.left == 0 and feed.right == 1,
		"segacd2/ a set on the LINE OUT plays the Genesis, left and right (%s)" % feed.summary())

	# A console with a PHONES jack (a Model 1: the xenu.genesis1 shell's PhonesAnchor,
	# here a jack fitted by hand) is heard only through the mixing lead into MIXING.
	var phones := _TRS_PORT.instantiate() as TrsPort
	phones.name = "PhonesOut"
	phones.direction = RcaPort.Direction.OUT
	md.add_child(phones)
	phones.position = Vector3(-0.092, 0.011, 0.11)
	ExpansionAudio.refresh(cd)
	await _wait(5)
	_ok(ExpansionAudio.carrier(cd) == null and line_l.get_device() == null,
		"segacd2/ a Model 1 with no mixing lead: the LINE OUT carries nothing")
	_ok(AvSource.resolve(md, true).audio_sink != tv, "segacd2/ so the set on it does not play the console")
	var mixing := _MIXING_CABLE.instantiate() as Node3D
	mixing.position = md.position + Vector3(0, 0.3, 0)
	add_child(mixing)
	_spawned.append(mixing)
	await _wait(20)
	phones.pick_up_object(mixing.get_node("PlugA0") as RcaPlug)
	mix.pick_up_object(mixing.get_node("PlugB0") as RcaPlug)
	await _wait(25)
	_ok(ExpansionAudio.mixing_from(cd) == phones and ExpansionAudio.carrier(cd) == md,
		"segacd2/ the mixing lead from its PHONES into MIXING: the LINE OUT is the console's")
	_ok(AvSource.resolve(md, true).audio_sink == tv, "segacd2/ and the set on it plays the console")
	var av: Variant = md.get("_av")
	_ok(av != null and av.get("audio_sink") == tv, "segacd2/ the console itself routed its sound there")
	mix.forget_object(mix.seated_plug())
	mix.drop_object()
	await _wait(25)
	_ok(ExpansionAudio.carrier(cd) == null and (av == null or av.get("audio_sink") != tv),
		"segacd2/ pulled out of MIXING, the set loses the console again")
	await _clear()


# ── ramadapter/ — the Disk System on a Famicom ─────────────────────────────────

## The RAM Adapter (HVC-023) is the half of the Disk System that goes into the
## Famicom's own cartridge slot; the drive (`fds`) is the half the Famicom stands
## on. A Famicom boots a disk only with both, and an NES on the drive keeps the
## stand-in row it always had.
func _group_ramadapter() -> void:
	_ok(ExpansionCatalog.mount_of("fds_ram_adapter") == ExpansionCatalog.MOUNT_CARTRIDGE
			and ExpansionCatalog.host_of("fds_ram_adapter") == "famicom",
		"ramadapter/ the adapter is a Famicom cartridge-slot unit")
	_ok(_spawn_card_has("fds", "fds_ram_adapter"),
		"ramadapter/ the Disk System's card offers it, beside the drive")
	_ok(ExpansionCatalog.takes_host("fds", "famicom") and ExpansionCatalog.takes_host("fds", "nes")
			and not ExpansionCatalog.takes_host("fds", "snes"),
		"ramadapter/ the drive takes a Famicom as well as an NES, and nothing else")
	_ok(ExpansionCatalog.boot_for("famicom", ["fds"]).is_empty(),
		"ramadapter/ a Famicom on the drive alone has no Disk System recipe")
	_ok(ExpansionCatalog.boot_for("famicom", ["fds_ram_adapter"]).is_empty(),
		"ramadapter/ nor has the adapter with no drive")
	_ok(str(ExpansionCatalog.boot_for("famicom", ["fds_ram_adapter", "fds"]).get("core", "")) == "fceumm",
		"ramadapter/ with both, the machine is a Disk System on fceumm")
	_ok(str(ExpansionCatalog.boot_for("nes", ["fds"]).get("core", "")) == "fceumm",
		"ramadapter/ and an NES on the drive keeps its stand-in row")

	var fam := await _console("famicom")
	var adapter := await _unit("fds_ram_adapter")
	_ok(adapter.is_in_group("cartridge"), "ramadapter/ the adapter is itself a cartridge")
	var slot := fam._cartridge_slot as XRToolsSnapZone
	_ok(slot != null and slot.snap_filter.call(adapter), "ramadapter/ the Famicom's slot takes it")
	var nes := await _console("nes")
	_ok(nes._cartridge_slot == null or not (nes._cartridge_slot as XRToolsSnapZone).snap_filter.call(adapter),
		"ramadapter/ an NES's slot refuses it")
	var shell := adapter.get_node_or_null("Shell") as Node3D
	_ok(shell != null and shell.find_child("Leg", true, false) != null,
		"ramadapter/ it wears its stand-in shell, leg and all")

	var drive := await _unit("fds")
	var base := drive.get_socket() as XRToolsSnapZone
	_ok(base != null and base.snap_filter.call(fam) and base.snap_filter.call(nes),
		"ramadapter/ the drive's socket takes a Famicom, and an NES as before")
	await _bolt(fam, drive)
	_ok(fam.expansion_ids() == ["fds"], "ramadapter/ a Famicom stands on the drive")
	await _bolt(fam, adapter)
	_ok(fam.expansion_ids() == ["fds", "fds_ram_adapter"],
		"ramadapter/ and with the adapter in its slot the stack is the Disk System")
	# The leg goes in as a cartridge's lower end: its tip where a Famicom
	# cartridge's bottom edge would be, half the game's cartridge below the seat.
	var leg := shell.find_child("Leg", true, false) as MeshInstance3D if shell != null else null
	var tip := leg.global_transform * leg.get_aabb().position if leg != null else Vector3.INF
	var floor_y := slot.global_position.y - MediaDimensions.cart_size("famicom").y * 0.5
	_ok(absf(tip.y - floor_y) < 0.001,
		"ramadapter/ its leg's tip rests where a cartridge's bottom edge does (%.4f vs %.4f)" % [tip.y, floor_y])
	_ok(str(fam.expansion_launch().expansion_boot().get("core", "")) == "fceumm",
		"ramadapter/ the assembled machine boots on fceumm")
	await _ramadapter_cord(fam, drive, adapter)
	await _unbolt(slot, adapter)
	_ok(fam.expansion_ids() == ["fds"], "ramadapter/ taking the adapter out leaves the drive")
	await _clear()


## The adapter's cord: from the boot on its back to a plug that seats in the RAM
## socket on the drive's back. It was not drawn at all. Asserted by SIGN: the cord
## leaves the adapter backward (its exit's -Z along the adapter's -Z), the socket's
## mouth faces out of the drive's back, the plug seated there points its nose INTO
## the drive, and seating or pulling it never changes what the stack is.
func _ramadapter_cord(fam: RetroSystem, drive: RetroExpansion, adapter: RetroExpansion) -> void:
	var lead := adapter.get_lead()
	_ok(lead != null, "ramadapter/ the adapter has its cord")
	_ok(drive.get_lead() == null, "ramadapter/ and the drive has none of its own")
	var port := drive.get_node_or_null(UnitLeadPort.node_name_for("fds_ram")) as UnitLeadPort
	_ok(port != null, "ramadapter/ the drive has a RAM socket for it")
	if lead == null or port == null:
		return
	await _wait(5)
	_ok(not lead.binds_host(), "ramadapter/ the cord is drawn, it joins nothing")
	var back := -adapter.global_basis.z.normalized()
	var out := -lead.exit.global_basis.z.normalized()
	_ok(out.dot(back) > 0.9, "ramadapter/ the cord leaves the adapter's back (%.2f)" % out.dot(back))
	var drive_back := -drive.global_basis.z.normalized()
	var mouth := port.global_basis.z.normalized()
	_ok(mouth.dot(drive_back) > 0.9, "ramadapter/ the socket's mouth faces out of the drive's back (%.2f)" % mouth.dot(drive_back))
	_ok(drive.to_local(port.global_position).z < 0.0,
		"ramadapter/ and it is on the drive's back half (%s)" % drive.to_local(port.global_position))
	_ok(lead.plug.connector == "fds_ram" and lead.plug.is_in_group(port.snap_require),
		"ramadapter/ the plug is the socket's connector")
	_ok(port.snap_filter.call(lead.plug), "ramadapter/ the drive's socket takes the adapter's plug")
	port.pick_up_object(lead.plug)
	await _wait(10)
	_ok(lead.seated_port() == port, "ramadapter/ the plug seats in the socket")
	var nose := lead.plug.global_basis.z.normalized()
	_ok(nose.dot(-drive_back) > 0.9, "ramadapter/ its nose points into the drive (%.2f)" % nose.dot(-drive_back))
	_ok(fam.expansion_ids() == ["fds", "fds_ram_adapter"], "ramadapter/ seating it changes nothing of the stack")
	# A save names the drive and its socket, and a restore finds the socket by that name.
	var rec := lead.save_record()
	_ok(rec.get("device") == drive and str(rec.get("port", "")) == String(port.name)
			and CompositeCable.port_named(drive, str(rec.get("port", ""))) == port,
		"ramadapter/ a save records the drive's socket, and a restore finds it (%s)" % rec.get("port", ""))
	port.drop_object()
	await _wait(5)
	_ok(lead.seated_port() == null and fam.expansion_ids() == ["fds", "fds_ram_adapter"],
		"ramadapter/ nor does pulling it")


# ── lockon/ — Sonic & Knuckles, a cartridge with a Genesis slot in its roof ────

## The lock-on cartridge: the content is the game in its TOP slot, the S&K half
## is sk.bin + sk2chip.bin in genesis_plus_gx's system folder, and the core only
## locks on under genesis_plus_gx_lock_on = "sonic & knuckles". What the room
## decides is all checked here; that the core then plays Sonic 3 & Knuckles is
## DevTools/cores/sk_lockon_probe's (a real core and ROMs).
func _group_lockon() -> void:
	_ok(_spawn_card_has("genesis", "sonic_knuckles"),
		"lockon/ the Genesis card offers the Sonic & Knuckles cartridge")
	var boot := ExpansionCatalog.boot_for("genesis", ["sonic_knuckles"])
	_ok(str(boot.get("core", "")) == "genesis_plus_gx",
		"lockon/ the stack pins genesis_plus_gx (picodrive has no lock-on)")

	var bare := await _console("genesis")
	_ok(bare.all_forced_options("genesis_plus_gx").get("genesis_plus_gx_lock_on", "") == "disabled",
		"lockon/ a bare Genesis pins lock-on OFF, so a stale .opt value cannot reach it")
	_ok(not bare.all_forced_options("picodrive").has("genesis_plus_gx_lock_on"),
		"lockon/ and another core is not pinned with genesis_plus_gx's key")
	await _clear()
	var sms := await _console("mastersystem")
	_ok(not sms.all_forced_options("genesis_plus_gx").has("genesis_plus_gx_lock_on"),
		"lockon/ nor is a Master System on the same core")
	await _clear()

	var md := await _console("genesis")
	var sk := await _unit("sonic_knuckles")
	_ok(sk.is_in_group("cartridge"), "lockon/ the adapter is itself a cartridge")
	var slot := md._cartridge_slot as XRToolsSnapZone
	_ok(slot != null and slot.snap_filter.call(sk), "lockon/ and the Genesis slot takes it")
	var top := await _cart("genesis", "/roms/genesis/Sonic The Hedgehog 3 (USA).md")
	_ok(sk._accepts_media(top), "lockon/ its own slot takes a Genesis cartridge")
	_ok(not sk._accepts_media(await _cart("snes", "/roms/snes/x.sfc")),
		"lockon/ and refuses a Super NES one")

	md.restore_cartridge(sk)
	await _wait(5)
	md.expansion_launch().apply_expansion_launch()
	_ok(md.rom_path.get_file() == "sk.bin",
		"lockon/ with its slot empty the machine boots the adapter's own sk.bin")
	_ok(md.all_forced_options("genesis_plus_gx").get("genesis_plus_gx_lock_on", "") == "disabled",
		"lockon/ and lock-on stays OFF (S&K alone, never locked onto itself)")

	sk.restore_media_in_slot(top)
	await _wait(5)
	md.expansion_launch().apply_expansion_launch()
	_ok(md.rom_path == "/roms/genesis/Sonic The Hedgehog 3 (USA).md",
		"lockon/ with a game in its slot, that game is the content")
	_ok(md.all_forced_options("genesis_plus_gx").get("genesis_plus_gx_lock_on", "") == "sonic & knuckles",
		"lockon/ and lock-on is pinned ON")
	await _clear()

	await _nested_past_freed()
	await _lockon_in_32x()
	await _lockon_firmware_gate()


## A medium freed in its slot (a cartridge deleted there) does not hide the units in the other slots.
func _nested_past_freed() -> void:
	var outer := await _unit("sega_32x")
	var inner := await _unit("sonic_knuckles")
	var gone := Node3D.new()
	var held := outer._media.duplicate()
	outer._media.assign([gone, inner])
	gone.free()
	var found: Variant = outer._nested_units()
	_ok(found is Array and (found as Array).size() == 1 and (found as Array)[0] == inner,
		"lockon/ a freed medium does not hide a nested unit", str(found))
	outer._media.assign(held)
	await _clear()


## S&K in a 32X's slot, as on the hardware (the 32X passes the cartridge bus
## through): it joins the console's stack through the 32X, boots with lock-on on
## genesis_plus_gx, leaves with either piece, and the save puts it back in the 32X
## rather than in the console's own slot.
func _lockon_in_32x() -> void:
	_ok(ExpansionCatalog.nests_in("sonic_knuckles", "sega_32x"),
		"lockon/ S&K nests in a 32X")
	_ok(not ExpansionCatalog.nests_in("sega_32x", "sega_32x")
			and not ExpansionCatalog.nests_in("super_game_boy", "sega_32x"),
		"lockon/ and nothing else does (not a 32X in itself, not a Super NES unit)")

	var md := await _console("genesis")
	var x := await _unit("sega_32x")
	var sk := await _unit("sonic_knuckles")
	_ok(x._accepts_media(sk), "lockon/ the 32X's slot takes the S&K cartridge")
	_ok(not sk._accepts_media(x), "lockon/ and S&K's roof does not take a 32X")
	# The S&K first, the 32X onto the console after: the join carries it along.
	x.restore_media_in_slot(sk)
	await _wait(5)
	_ok(sk.get_host() == null, "lockon/ in a loose 32X it is bolted to nothing")
	await _bolt(md, x)
	_ok(md.expansion_ids() == ["sega_32x", "sonic_knuckles"],
		"lockon/ the 32X seated, the console's stack is 32X + S&K (got %s)" % [md.expansion_ids()])
	var top := await _cart("genesis", "/roms/genesis/Sonic The Hedgehog 3 (USA).md")
	sk.restore_media_in_slot(top)
	await _wait(5)
	_ok(str(md.expansion_boot().get("core", "")) == "genesis_plus_gx",
		"lockon/ which boots on genesis_plus_gx, not the 32X's picodrive")
	md.expansion_launch().apply_expansion_launch()
	_ok(md.rom_path == "/roms/genesis/Sonic The Hedgehog 3 (USA).md"
			and md.all_forced_options("genesis_plus_gx").get("genesis_plus_gx_lock_on", "") == "sonic & knuckles",
		"lockon/ the game in S&K's roof is the content, with lock-on ON")

	var sp := ScenePersistence.new()
	var rec := sp._serialize_system(md, 1, md, {md: 1, x: 2, sk: 3, top: 4})
	_ok(rec.get("expansions", []) == [2],
		"lockon/ the console saves only the 32X; S&K is the 32X's media (got %s)" % [rec.get("expansions", [])])

	# Out of the 32X's slot: off the console with it.
	await _unbolt(x._bays[0], sk)
	_ok(md.expansion_ids() == ["sega_32x"] and sk.get_host() == null and sk.nested_in() == null,
		"lockon/ lifted out of the 32X, it leaves the stack (got %s)" % [md.expansion_ids()])
	x.restore_media_in_slot(sk)
	await _wait(5)
	_ok(md.expansion_ids() == ["sega_32x", "sonic_knuckles"], "lockon/ and back in, it rejoins")
	# The 32X off the console takes S&K with it, and the console's slot is empty.
	await _unbolt(md._cartridge_slot as XRToolsSnapZone, x)
	_ok(md.expansion_ids().is_empty() and sk.get_host() == null and x.get_host() == null,
		"lockon/ the 32X lifted off takes S&K with it (got %s)" % [md.expansion_ids()])
	await _clear()

	# A room saved that way comes back that way: S&K in the 32X, both on the console.
	var room := Node3D.new()
	add_child(room)
	_spawned.append(room)
	var back := sp.instantiate_objects(room, [
		{"id": 1, "type": "system", "systemid": "genesis", "position": [40.0, 1.0, 0.0],
			"rotation": [0.0, 0.0, 0.0], "expansions": [2], "ignore_gravity": true},
		{"id": 2, "type": "expansion", "expansion_id": "sega_32x", "media": 3,
			"position": [40.0, 1.1, 0.0], "rotation": [0.0, 0.0, 0.0]},
		{"id": 3, "type": "expansion", "expansion_id": "sonic_knuckles",
			"position": [40.0, 1.3, 0.0], "rotation": [0.0, 0.0, 0.0]},
	])
	await _wait(10)
	var md2 := back.get(1) as RetroSystem
	var x2 := back.get(2) as RetroExpansion
	var sk2 := back.get(3) as RetroExpansion
	_ok(md2 != null and x2 != null and sk2 != null and x2.get_media() == sk2
			and md2.expansion_ids() == ["sega_32x", "sonic_knuckles"]
			and x2.get_host() == md2 and sk2.get_host() == md2,
		"lockon/ restored: S&K in the 32X, the 32X in the console, the stack whole")
	await _clear()


## Both files or the adapter refuses: the core locks on only when sk2chip.bin
## ALSO loads, so sk.bin alone must still say "missing". Driven on the REAL
## genesis_plus_gx system folder, as _sgb_gate_positive is: a player's dumps are
## renamed aside and put back, scratch files written and removed, so the count
## and the outcome do not depend on what this machine has installed.
func _lockon_firmware_gate() -> void:
	var names: Array[String] = ["sk.bin", "sk2chip.bin"]
	var dests: Array[String] = []
	for name in names:
		dests.append(FirmwareRequirements.destination("genesis_plus_gx", name))
	for dest in dests:
		var aside := dest + ".expansion_tests_backup"
		if FileAccess.file_exists(aside) and not FileAccess.file_exists(dest):
			DirAccess.rename_absolute(aside, dest)
			print("[exp] lockon/ restored %s left aside by an earlier run" % dest.get_file())
	var moved: Array[bool] = []
	for dest in dests:
		var real := FileAccess.file_exists(dest)
		moved.append(real)
		if real:
			DirAccess.rename_absolute(dest, dest + ".expansion_tests_backup")
	DirAccess.make_dir_recursive_absolute(dests[0].get_base_dir())

	_refresh_gpgx_firmware()
	_ok(not ExpansionCatalog.firmware_present("sonic_knuckles")
			and str(ExpansionCatalog.missing_row("sonic_knuckles").get("path", "")) == "sk.bin",
		"lockon/ with neither file the adapter cannot start, and power-on names sk.bin")
	_ok(str(_lockon_spawn_item().get("missing", "")) == "BIOS missing: sk.bin, sk2chip.bin",
		"lockon/ and the Genesis card's row names BOTH missing files")
	_lockon_scratch(dests[0])
	_refresh_gpgx_firmware()
	_ok(not ExpansionCatalog.firmware_present("sonic_knuckles")
			and str(ExpansionCatalog.missing_row("sonic_knuckles").get("path", "")) == "sk2chip.bin"
			and not ExpansionCatalog.missing_row("sonic_knuckles").has("any_of"),
		"lockon/ sk.bin ALONE is not enough: power-on names sk2chip.bin")
	_ok(str(_lockon_spawn_item().get("missing", "")) == "BIOS missing: sk2chip.bin",
		"lockon/ and the row then names only sk2chip.bin")
	_lockon_scratch(dests[1])
	_refresh_gpgx_firmware()
	_ok(ExpansionCatalog.firmware_present("sonic_knuckles")
			and ExpansionCatalog.missing_row("sonic_knuckles").is_empty(),
		"lockon/ with both files the adapter can start")

	for i in dests.size():
		DirAccess.remove_absolute(dests[i])
		if moved[i]:
			DirAccess.rename_absolute(dests[i] + ".expansion_tests_backup", dests[i])
	_refresh_gpgx_firmware()
	var restored := true
	for i in dests.size():
		restored = restored and FileAccess.file_exists(dests[i]) == moved[i]
	_ok(restored, "lockon/ and the player's files are back exactly as they were")


func _lockon_spawn_item() -> Dictionary:
	for item: Dictionary in SpawnCatalog.items_for("genesis"):
		if str(item.get("spawn", "")) == "expansion:sonic_knuckles":
			return item
	return {}


func _lockon_scratch(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		_ok(false, "lockon/ can write %s to drive the gate" % path.get_file())
		return
	f.store_string("retroxr expansion_tests scratch, safe to delete")
	f.close()


func _refresh_gpgx_firmware() -> void:
	FirmwareState.shared().evaluate("genesis_plus_gx", FirmwareRequirements.for_core("genesis_plus_gx"))


# ── spacer/ — the 32X's Model 2 spacer, a clip-on accessory ───────────────────

## Sega's riser for the Model 2: its own object, spawned from the 32X's card,
## clipped into the unit's AccessoryMount and carried into the Mega Drive's slot.
func _group_spacer() -> void:
	var menu := SpawnCatalog.items_for("sega32x")
	var offered := false
	var consoles := 0
	for item: Dictionary in menu:
		if str(item.get("spawn", "")) == "sega32x_spacer":
			offered = true
		if str(item.get("kind", "")) == "system":
			consoles += 1
	_ok(offered, "spacer/ the 32X's card offers the Model 2 spacer")
	_ok(_spawn_card_has("sega32x", "sega_32x"), "spacer/ beside the 32X itself")
	_ok(consoles == 0, "spacer/ and a unit's card still grows no console")

	var spacer := ScenePersistence.instantiate("sega32x_spacer") as Sega32xSpacer
	_ok(spacer != null, "spacer/ its spawn token builds one")
	if spacer == null:
		return
	add_child(spacer)
	spacer.freeze = true
	spacer.position = Vector3(_spawned.size() * 2.0, 1, 0)
	_spawned.append(spacer)
	_ok(spacer.is_in_group("spawned") and spacer.is_in_group(Sega32xSpacer.GROUP),
		"spacer/ it is a room object, in the group the mount takes")

	var x32 := await _unit("sega_32x")
	var mount := x32.get_node_or_null("AccessoryMount") as XRToolsSnapZone
	var shell := x32.get_node_or_null("Shell") as Node3D
	_ok(mount != null, "spacer/ the 32X grows a mount for it")
	_ok(mount != null and shell != null and mount.position.distance_to(shell.position) < 0.0005,
		"spacer/ at the shell's own origin, its resting plane")
	var cd := await _unit("nintendo_64dd")
	_ok(cd.get_node_or_null("AccessoryMount") == null, "spacer/ and a unit whose row names none grows none")
	await _wait(10)

	x32.restore_accessory(spacer)
	await _wait(5)
	_ok(x32.get_accessory() == spacer and spacer.get_unit() == x32,
		"spacer/ clipped on, each knows the other")
	_ok(shell != null and spacer.global_position.distance_to(shell.global_position) < 0.001,
		"spacer/ exactly where it was modelled, under the unit")
	_ok(x32.get_collision_exceptions().has(spacer),
		"spacer/ exempt from the unit whose box it sits inside")

	var md := await _console("genesis")
	md.restore_cartridge(x32)
	await _wait(10)
	_ok(x32.get_host() == md, "spacer/ the 32X goes into the slot with it on")
	_ok(md.get_collision_exceptions().has(spacer),
		"spacer/ and it is exempt from the console it rests on")
	_ok(shell != null and spacer.global_position.distance_to(shell.global_position) < 0.001,
		"spacer/ still under the unit once the unit is seated")
	# Its floor on the console: the spacer's underside follows the Model 2's top, so
	# the highest point of it (the downward faces only) is where it rests on the
	# slot's hump, the console's roof -- the gap the plug leaves on a Model 2.
	var contact := _spacer_contact_y(spacer, md)
	# Tight: the unit seats by a Genesis cartridge's middle, so a change to that
	# cartridge's height once sank it 1.5 mm into the console unnoticed.
	_ok(absf(contact - md.body_aabb().end.y) < 0.0005,
		"spacer/ its underside rests on the Model 2's roof (%.1f mm off)" % [(contact - md.body_aabb().end.y) * 1000.0])

	x32.unbind_from_host()
	await _wait(3)
	_ok(not md.get_collision_exceptions().has(spacer),
		"spacer/ taken off the console, that exemption goes with it")
	await _clear()


## The highest point of the spacer's underside -- its model's downward-facing
## vertices, not the hand poses' -- in `host`'s frame, or -INF without a mesh.
func _spacer_contact_y(spacer: Node3D, host: Node3D) -> float:
	var best := -INF
	for mi: MeshInstance3D in spacer.get_node("Model").find_children("*", "MeshInstance3D", true, false):
		var to_host := host.global_transform.affine_inverse() * mi.global_transform
		for s in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for i in verts.size():
				if (to_host.basis * norms[i]).normalized().y < -0.5:
					best = maxf(best, (to_host * verts[i]).y)
	return best


# ── scd_missing/ — a Sega CD with no BIOS is offered, and says so at power-on ─

## The spawn menu offers every unit with or without its firmware, so power-on is
## where a missing file is named. Driven on the REAL genesis_plus_gx system
## directory, as the sgb/ and sufami/ gates are: any installed CD BIOS is moved
## ASIDE (a rename in one directory) and put straight back, so the case count
## does not depend on whether the player owns one.
func _group_scd_missing() -> void:
	var regions := ["bios_CD_U.bin", "bios_CD_E.bin", "bios_CD_J.bin"]
	var moved: Array[String] = []
	for name: String in regions:
		var dest := FirmwareRequirements.destination("genesis_plus_gx", name)
		var aside := dest + ".expansion_tests_backup"
		# A previous run that died mid-swap: put the player's BIOS back first.
		if FileAccess.file_exists(aside) and not FileAccess.file_exists(dest):
			DirAccess.rename_absolute(aside, dest)
			print("[exp] scd_missing/ restored a %s left aside by an earlier run" % name)
		if FileAccess.file_exists(dest):
			DirAccess.rename_absolute(dest, aside)
			moved.append(dest)
	_refresh_genesis_firmware()

	_ok(not ExpansionCatalog.firmware_present("sega_cd") and _spawn_card_has("segacd", "sega_cd"),
		"scd_missing/ with no CD BIOS the Sega CD card still offers the unit")
	var note := ""
	for item: Dictionary in SpawnCatalog.items_for("segacd"):
		if str(item.get("spawn", "")) == "expansion:sega_cd":
			note = str(item.get("missing", ""))
	_ok(note.begins_with("BIOS missing") and note.contains("bios_CD_U.bin")
			and note.contains("bios_CD_J.bin"),
		"scd_missing/ and its row carries the red BIOS missing line, naming the files (%s)" % note)

	var cd := await _unit("sega_cd")
	var md := await _console("genesis")
	await _bolt(md, cd)
	var spec := md.expansion_launch().apply_expansion_launch()
	var miss := md.expansion_launch().missing_firmware(spec)
	_ok(miss.size() == 1 and miss[0].get("any_of", []) == regions
			and str(miss[0].get("path", "")) == "bios_CD_U.bin",
		"scd_missing/ an empty tray needs the BIOS, any one of the three regions")
	var verdict := RetroSystem.power_on_verdict("genesis_plus_gx", "genesis", md.rom_path, miss, "")
	_ok(not bool(verdict["start"]) and str(verdict["title"]) == "BIOS required"
			and str(verdict["description"]).contains("bios_CD_U.bin")
			and str(verdict["description"]).contains("BIOS / Extras"),
		"scd_missing/ and power-on refuses with BIOS required, naming the file and where it goes")

	cd.restore_media_in_slot(await _cart("segacd", "/roms/segacd/game.chd"))
	await _wait(5)
	spec = md.expansion_launch().apply_expansion_launch()
	_ok(md.expansion_launch().missing_firmware(spec).size() == 1,
		"scd_missing/ a disc in the tray needs it too")

	cd._tray.set_open(true, false)
	md.restore_cartridge(await _cart("genesis", "/roms/genesis/game.md"))
	await _wait(5)
	spec = md.expansion_launch().apply_expansion_launch()
	_ok(md.rom_path == "/roms/genesis/game.md"
			and md.expansion_launch().missing_firmware(spec).is_empty(),
		"scd_missing/ but the console's own cartridge boots without the drive's BIOS")
	await _clear()

	var rows: Array[Dictionary] = [{"path": "e-Reader dump (PEAJ)", "desc": "e-Reader", "dest": "",
		"where": "Put it in the Game Boy Advance games folder."}]
	var where := RetroSystem.power_on_verdict("mgba", "gba", "", rows, "")
	_ok(str(where["description"]).contains("games folder")
			and not str(where["description"]).contains("BIOS / Extras"),
		"scd_missing/ a row's own `where` replaces the BIOS / Extras line")

	for dest: String in moved:
		DirAccess.rename_absolute(dest + ".expansion_tests_backup", dest)
	_refresh_genesis_firmware()
	var restored := true
	for dest: String in moved:
		restored = restored and FileAccess.file_exists(dest)
	_ok(restored and ExpansionCatalog.firmware_present("sega_cd") == not moved.is_empty(),
		"scd_missing/ and the player's BIOS is put back as it was")


func _refresh_genesis_firmware() -> void:
	FirmwareState.shared().evaluate("genesis_plus_gx", FirmwareRequirements.for_core("genesis_plus_gx"))


# ── scd_boot/ — what a Sega CD hands the core ─────────────────────────────────

func _group_scd_boot() -> void:
	var regions := ["bios_CD_U.bin", "bios_CD_E.bin", "bios_CD_J.bin"]
	_ok(ExpansionCatalog.pick_firmware(regions, {"bios_CD_J.bin": true}) == "bios_CD_J.bin",
		"scd_boot/ the BIOS handed over is a region that is installed")
	_ok(ExpansionCatalog.pick_firmware(regions, {}) == "bios_CD_U.bin",
		"scd_boot/ with none installed, the first, so a refusal still names one")

	var cd := await _unit("sega_cd")
	var md := await _console("genesis")
	await _bolt(md, cd)
	var bios := ExpansionCatalog.firmware_rom_path("sega_cd")
	_ok(bios.get_file().begins_with("bios_CD_"), "scd_boot/ a Sega CD's own program is its BIOS")
	md.expansion_launch().apply_expansion_launch()
	_ok(md.rom_path == bios, "scd_boot/ an empty tray boots the BIOS")
	_ok(md._media_systemid() == "segacd", "scd_boot/ and is checked for a Sega CD BIOS")

	var disc := await _cart("segacd", "/roms/segacd/game.chd")
	cd.restore_media_in_slot(disc)
	await _wait(5)
	md.expansion_launch().apply_expansion_launch()
	_ok(md.rom_path == "/roms/segacd/game.chd", "scd_boot/ a disc in a shut tray boots")
	cd._tray.set_open(true, false)
	_ok(cd.is_tray_open() and cd.get_loaded_media_path().is_empty(),
		"scd_boot/ a disc lying in an open tray is not loaded")
	md.expansion_launch().apply_expansion_launch()
	_ok(md.rom_path == bios, "scd_boot/ so the BIOS boots instead")

	var game := await _cart("genesis", "/roms/genesis/game.md")
	md.restore_cartridge(game)
	await _wait(5)
	md.expansion_launch().apply_expansion_launch()
	_ok(md.rom_path == "/roms/genesis/game.md",
		"scd_boot/ a cartridge in the console boots before the BIOS")
	cd._tray.set_open(false, false)
	md.expansion_launch().apply_expansion_launch()
	_ok(md.rom_path == "/roms/segacd/game.chd",
		"scd_boot/ and a loaded disc still boots before the cartridge")
	await _clear()

	var tower_cd := await _unit("sega_cd")
	var x32 := await _unit("sega_32x")
	var tower := await _console("genesis")
	await _bolt(tower, tower_cd)
	tower.restore_expansion(x32)
	await _wait(10)
	_ok(tower.expansion_ids() == ["sega_cd", "sega_32x"]
		and tower.expansion_launch().expansion_roms(tower.expansion_boot()).is_empty(),
		"scd_boot/ the 32X tower on picodrive is not handed genesis_plus_gx's BIOS")
	tower_cd.restore_media_in_slot(await _cart("segacd", "/roms/segacd/tower.chd"))
	await _wait(5)
	tower.expansion_launch().apply_expansion_launch()
	_ok(tower.rom_path == "/roms/segacd/tower.chd", "scd_boot/ the tower boots its disc")
	var tower_cart := await _cart("genesis", "/roms/genesis/tower.md")
	x32.restore_media_in_slot(tower_cart)
	await _wait(5)
	tower.expansion_launch().apply_expansion_launch()
	_ok(tower.rom_path == "/roms/genesis/tower.md"
		and not tower.expansion_boot().has("core"),
		"scd_boot/ until a Genesis cartridge in its 32X boots first, on the console's core")
	await _unbolt(x32._bays[0], tower_cart)
	tower.expansion_launch().apply_expansion_launch()
	_ok(tower.rom_path == "/roms/segacd/tower.chd"
		and str(tower.expansion_boot().get("core", "")) == "picodrive",
		"scd_boot/ and with it out, the disc again on picodrive")
	await _clear()


# ── scd_storage/ — staging a Sega CD's memory into the core and back ──────────

## A unit with a fixed test id, minted, so its image is created in the real card
## folder under a name nobody else uses; _scd_cleanup removes it.
func _scd_unit(expansion_id: String, card_id: String) -> RetroExpansion:
	var unit := EXPANSION_SCENE.instantiate() as RetroExpansion
	unit.expansion_id = expansion_id
	unit.card_id = card_id
	unit.position = Vector3(_spawned.size() * 2.0, 1, 0)
	unit.freeze = true
	add_child(unit)
	unit.add_to_group("spawned")
	_spawned.append(unit)
	unit.minted = true
	await _wait(10)
	return unit


func _scd_cleanup(root: String, ids: Array) -> void:
	for id: String in ids:
		for family: String in [SegaCdStorage.MEMORY_FAMILY, SegaCdStorage.CART_FAMILY]:
			var path := SramPaths.find_card(id, family)
			if not path.is_empty():
				DirAccess.remove_absolute(path)
	_remove_tree(root)


func _remove_tree(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	for d: String in DirAccess.get_directories_at(dir):
		_remove_tree(dir.path_join(d))
	DirAccess.remove_absolute(dir)


func _group_scd_storage() -> void:
	var core := "genesis_plus_gx"
	var o := SegaCdStorage.forced_options(core, true, 0)
	_ok(o.get("genesis_plus_gx_system_bram") == "per bios" and o.get("genesis_plus_gx_cart_bram") == "per cart",
		"scd_storage/ the core is pointed at one memory file per region and one per cartridge size")
	_ok(o.get("genesis_plus_gx_cart_size") == "disabled", "scd_storage/ with no cartridge, none is fitted")
	_ok(SegaCdStorage.forced_options(core, true, 0x4000).get("genesis_plus_gx_cart_size") == "128k"
		and SegaCdStorage.forced_options(core, true, 0x80000).get("genesis_plus_gx_cart_size") == "4meg",
		"scd_storage/ a seated cartridge's own size is the one fitted")
	_ok(SegaCdStorage.forced_options("picodrive", true, 0).is_empty()
		and SegaCdStorage.forced_options(core, false, 0).is_empty(),
		"scd_storage/ nothing is pinned on another core or without a Sega CD")
	var held := SegaCdStorage.held_while_running(core, true,
		{"genesis_plus_gx_bios": "enabled", "genesis_plus_gx_vdp_mode": "auto", "genesis_plus_gx_ym2413": "auto"})
	_ok(held.size() == 2 and held.has("genesis_plus_gx_bios") and not held.has("genesis_plus_gx_ym2413"),
		"scd_storage/ while running, the options that would wipe its memory are held")

	var root := ProjectSettings.globalize_path("user://__scd_storage_selftest")
	var ids := ["__SCD SELFTEST A", "__SCD SELFTEST B", "__SCD SELFTEST CART", "__SCD SELFTEST NEW"]
	_scd_cleanup(root, ids)
	var save_dir := root.path_join("save").path_join(core)

	var drive := await _scd_unit("sega_cd", ids[0])
	var genesis := await _console("genesis")
	await _bolt(genesis, drive)
	var storage := genesis.sega_cd_storage()
	storage.stage_before_start(root, core)
	var image_a := SramPaths.find_card(ids[0], SegaCdStorage.MEMORY_FAMILY)
	_ok(not image_a.is_empty() and SegaCdBram.is_card_image(FileAccess.get_file_as_bytes(image_a)),
		"scd_storage/ a new unit's memory is created, formatted")
	var staged_all := true
	for name: String in SegaCdStorage.REGION_FILES:
		staged_all = staged_all and FileAccess.get_file_as_bytes(save_dir.path_join(name)) \
			== FileAccess.get_file_as_bytes(image_a)
	_ok(staged_all, "scd_storage/ and staged into every region's file")
	_ok(FileAccess.file_exists(save_dir.path_join(SegaCdStorage.MANIFEST)),
		"scd_storage/ with a manifest saying whose it is")

	# The core writes its region's file as it unloads. The unit is swapped out
	# first: the write must still go home to the unit that filled the file.
	var saved := SegaCdBram.write_file(SegaCdBram.blank_image(), "SONICCD____".to_ascii_buffer(),
		SegaCdBram.MODE_RAW, _scd_payload(64))
	await _unbolt(drive.get_socket(), genesis)
	var other := await _scd_unit("sega_cd", ids[1])
	await _bolt(genesis, other)
	FileAccess.open(save_dir.path_join("scd_U.brm"), FileAccess.WRITE).store_buffer(saved)
	storage.drain_after_stop()
	_ok(FileAccess.get_file_as_bytes(image_a) == saved,
		"scd_storage/ the core's write goes back to the unit that filled the file")
	_ok(SramPaths.find_card(ids[1], SegaCdStorage.MEMORY_FAMILY).is_empty(),
		"scd_storage/ not to the unit seated now")
	storage._finish()
	_ok(not FileAccess.file_exists(save_dir.path_join("scd_U.brm"))
		and not FileAccess.file_exists(save_dir.path_join(SegaCdStorage.MANIFEST)),
		"scd_storage/ and the folder is cleared once it is done")

	# A run that never drained -- a crash -- is put right by the next start.
	await _unbolt(other.get_socket(), genesis)
	await _bolt(genesis, drive)
	storage.stage_before_start(root, core)
	var more := SegaCdBram.write_file(saved, "SONICCD__01".to_ascii_buffer(),
		SegaCdBram.MODE_PROTECTED, _scd_payload(32))
	FileAccess.open(save_dir.path_join("scd_J.brm"), FileAccess.WRITE).store_buffer(more)
	storage._staged.clear()
	_ok(SegaCdStorage.recover(save_dir) == 1 and FileAccess.get_file_as_bytes(image_a) == more,
		"scd_storage/ a crashed run's write is recovered from its manifest")

	# Saves from before a unit kept its own are kept, and a new unit starts from them.
	FileAccess.open(save_dir.path_join("scd_J.brm"), FileAccess.WRITE).store_buffer(more)
	var fresh := await _scd_unit("sega_cd", ids[3])
	await _unbolt(drive.get_socket(), genesis)
	await _bolt(genesis, fresh)
	storage.stage_before_start(root, core)
	var image_new := SramPaths.find_card(ids[3], SegaCdStorage.MEMORY_FAMILY)
	_ok(not image_new.is_empty() and FileAccess.get_file_as_bytes(image_new) == more,
		"scd_storage/ unclaimed saves become a new unit's memory")
	_ok(FileAccess.file_exists(save_dir.path_join(SegaCdStorage.LEGACY_DIR).path_join("scd_J.brm.imported")),
		"scd_storage/ and are set aside, not written over")

	# A cartridge is staged under its size's name, and pinned at that size.
	var cart := await _scd_unit("sega_cd_ram_cart", ids[2])
	genesis.restore_expansion(cart)
	await _wait(10)
	storage.stage_before_start(root, core)
	_ok(FileAccess.file_exists(save_dir.path_join("128Kbit_cart.brm")),
		"scd_storage/ a new cartridge is staged as Sega's 128 Kbit one")
	_ok(genesis.all_forced_options(core).get("genesis_plus_gx_cart_size") == "128k",
		"scd_storage/ and the machine pins that size")

	var second := await _console("genesis")
	var second_drive := await _scd_unit("sega_cd", ids[1])
	await _bolt(second, second_drive)
	_ok(not second.sega_cd_storage().busy_elsewhere(core).is_empty(),
		"scd_storage/ a second Sega CD cannot start while the folder is in use")
	storage._finish()
	_ok(second.sega_cd_storage().busy_elsewhere(core).is_empty(),
		"scd_storage/ and can once it is free")

	await _clear()
	_scd_cleanup(root, ids)


func _scd_payload(bytes: int) -> PackedByteArray:
	var out := PackedByteArray()
	for i in bytes:
		out.append((i * 29 + 11) & 0xFF)
	return out


# ── saturn/ — a Saturn's own memory, its cartridge, and the slot for it ──────

func _saturn_cleanup(root: String, ids: Array) -> void:
	for id: String in ids:
		for family: String in ["sega_saturn_memory", SaturnStorage.CART_FAMILY]:
			var path := SramPaths.find_card(id, family)
			if not path.is_empty():
				DirAccess.remove_absolute(path)
	_remove_tree(root)


## An image of `size` holding one save called `name` of `bytes` bytes.
func _saturn_image(size: int, name: String, bytes: int) -> PackedByteArray:
	return SaturnBram.write_file(SaturnBram.blank_image(size), name.to_ascii_buffer(), 0,
		"SELFTEST".to_ascii_buffer(), 0, _scd_payload(bytes))


func _group_saturn() -> void:
	var core := "mednafen_saturn"
	_ok(ExpansionCatalog.memory_of("sega_saturn_ram_cart") == SaturnStorage.CART_FAMILY,
		"saturn/ the Backup RAM Cartridge is memory")
	_ok(ExpansionCatalog.ids_carded_on("saturn").has("sega_saturn_ram_cart"),
		"saturn/ offered on the Saturn's card")
	_ok(SpawnMenuSpawnView.memory_cart_family("expansion:sega_saturn_ram_cart") == SaturnStorage.CART_FAMILY,
		"saturn/ its spawn row opens a card shelf")
	_ok(ExpansionCatalog.boot_for("saturn", ["sega_saturn_ram_cart"]).is_empty(),
		"saturn/ seated, it changes nothing about what boots")

	var o := SaturnStorage.forced_options(core)
	_ok(o.get("beetle_saturn_save_method") == "libretro" and o.get("beetle_saturn_shared_ext") == "enabled",
		"saturn/ the core hands the System Memory over and keeps one cartridge file")
	_ok(not o.has("beetle_saturn_cart"),
		"saturn/ and leaves what is in the slot to ForcedCoreOptions, which knows every cartridge")
	_ok(ForcedCoreOptions.saturn_cart(core, "saturn", []).get("beetle_saturn_cart") == "None",
		"saturn/ with no cartridge seated, none is fitted")
	_ok(ForcedCoreOptions.saturn_cart(core, "saturn", ["sega_saturn_ram_cart"]).get("beetle_saturn_cart")
		== "Backup Memory", "saturn/ with one seated, a Backup Memory cartridge is")
	_ok(SaturnStorage.forced_options("yabasanshiro").is_empty(),
		"saturn/ nothing is pinned on another core")

	var root := ProjectSettings.globalize_path("user://__saturn_selftest")
	var ids := ["__SATURN SELFTEST MEMORY", "__SATURN SELFTEST CART", "__SATURN SELFTEST CART B",
		"__SATURN SELFTEST RESTORED"]
	_saturn_cleanup(root, ids)

	# The System Memory is the console's.
	var saturn := await _console("saturn")
	var other := await _console("saturn")
	var own := saturn.console_memory()
	_ok(own != null and own.family == "sega_saturn_memory" and not own.card_id.is_empty(),
		"saturn/ a Saturn has System Memory of its own")
	_ok(own != null and other.console_memory() != null and own.card_id != other.console_memory().card_id,
		"saturn/ and two Saturns spawned together keep two")
	var genesis := await _console("genesis")
	_ok(genesis.console_memory() == null, "saturn/ a console with none built in has none")
	_ok(CardSaveOps.holder_of(get_tree(), own.card_id) == saturn, "saturn/ the console holds its own memory")

	var restored := SYSTEM_SCENE.instantiate() as RetroSystem
	restored.systemid = "saturn"
	restored.console_memory_id = ids[3]
	restored.begin_restore()
	restored.position = Vector3(_spawned.size() * 2.0, 1, 0)
	restored.freeze = true
	add_child(restored)
	_spawned.append(restored)
	await _wait(30)
	_ok(restored.console_memory().card_id == ids[3],
		"saturn/ a restored Saturn keeps the memory it was saved with")

	own.card_id = ids[0]
	var image_path := SramPaths.card_save_path("sega_saturn_memory", ids[0])
	saturn.rom_path = ""
	_ok(saturn.memcards()._compose_sram_path(core) == image_path,
		"saturn/ with nothing in the drive, Beetle Saturn saves to the System Memory")
	saturn.rom_path = "/roms/saturn/game.chd"
	_ok(saturn.memcards()._compose_sram_path(core) == image_path,
		"saturn/ and with a disc in it, too")
	_ok(saturn.memcards()._compose_sram_path("yabasanshiro") != image_path,
		"saturn/ while another core keeps the route it had")
	var made := own.ensure_image(core, saturn.systemid)
	var made_bytes := FileAccess.get_file_as_bytes(made)
	_ok(made == image_path and made_bytes.size() == SaturnBram.INTERNAL_SIZE
		and SaturnBram.is_card_image(made_bytes), "saturn/ the image is made formatted at power-on")

	var disc_saves := root.path_join("discsaves")
	DirAccess.make_dir_recursive_absolute(disc_saves.path_join("Game A"))
	FileAccess.open(disc_saves.path_join("Game A").path_join("GAMEA.srm"), FileAccess.WRITE) \
		.store_buffer(_saturn_image(SaturnBram.INTERNAL_SIZE, "GAMEA_01", 100))
	var adopted := ConsoleMemory.adopt_disc_saves(disc_saves, SaturnBram.blank_image())
	_ok(SaturnBram.index_of(adopted, "GAMEA_01") >= 0
		and FileAccess.file_exists(disc_saves.path_join("Game A").path_join("GAMEA.srm")),
		"saturn/ a first System Memory takes the saves games kept per disc, and leaves them")

	# The slot behind the lid. The lid reaches z = -0.088 on this box, and its roof is y = 0.05.
	var socket := saturn.get_node_or_null("ExpansionSocket") as XRToolsSnapZone
	_ok(socket != null, "saturn/ a Saturn grows a socket for the cartridge")
	_ok(socket != null and socket.position.z < -0.095 and socket.position.y < 0.05,
		"saturn/ in a slot behind the lid, below the roof (at %s)"
			% (socket.position if socket != null else Vector3.ZERO))
	_ok(saturn.get_node_or_null("RearSlotMouth") != null, "saturn/ with the slot's mouth drawn")
	var cart := await _scd_unit("sega_saturn_ram_cart", ids[1])
	saturn.restore_expansion(cart)
	await _wait(10)
	_ok(saturn.expansion_ids().has("sega_saturn_ram_cart"), "saturn/ the cartridge seats in it")
	var at := saturn.to_local(cart.global_position)
	_ok(at.y - cart.size().y * 0.5 < 0.05 and at.y + cart.size().y * 0.5 > 0.05 and at.z < -0.095,
		"saturn/ standing in the slot, partly inside the box (centre %s)" % at)
	_ok(cart.global_transform.basis.z.dot(saturn.global_transform.basis.z) > 0.99,
		"saturn/ with its face to the front of the console")
	_ok(cart._label.position.y > 0.0, "saturn/ and its name on the half that is out")
	_ok(CardSaveOps.holder_of(get_tree(), cart.card_id) == saturn,
		"saturn/ its console holds the cartridge's memory")
	_ok(saturn.all_forced_options(core).get("beetle_saturn_cart") == "Backup Memory",
		"saturn/ and pins a Backup Memory cartridge")
	var driver := CoreOptionsPanel.new()
	driver._system = saturn
	var units := driver._memory_units()
	_ok(units.size() == 2 and units[0] == own and units[1] == cart,
		"saturn/ its Saves tab lists the System Memory first, then the cartridge")
	driver.free()

	# Staging the cartridge into the core's file.
	var save_dir := root.path_join("save").path_join(core)
	DirAccess.make_dir_recursive_absolute(save_dir)
	FileAccess.open(save_dir.path_join("Game A.bcr"), FileAccess.WRITE) \
		.store_buffer(_saturn_image(SaturnBram.CART_SIZE, "OLDCART_01", 700))
	other.saturn_storage().stage_before_start(root, core)
	_ok(FileAccess.file_exists(save_dir.path_join("Game A.bcr"))
		and not FileAccess.file_exists(save_dir.path_join(SaturnStorage.CART_FILE)),
		"saturn/ a Saturn with no cartridge leaves the folder alone")

	var storage := saturn.saturn_storage()
	storage.stage_before_start(root, core)
	var cart_image := SramPaths.find_card(ids[1], SaturnStorage.CART_FAMILY)
	var cart_bytes := FileAccess.get_file_as_bytes(cart_image)
	_ok(not cart_image.is_empty() and SaturnBram.index_of(cart_bytes, "OLDCART_01") >= 0,
		"saturn/ a new cartridge starts with the saves an unclaimed cartridge file held")
	_ok(FileAccess.file_exists(save_dir.path_join(SaturnStorage.LEGACY_DIR).path_join("Game A.bcr.imported")),
		"saturn/ which is set aside, not written over")
	_ok(FileAccess.get_file_as_bytes(save_dir.path_join(SaturnStorage.CART_FILE)) == cart_bytes
		and FileAccess.file_exists(save_dir.path_join(SaturnStorage.MANIFEST)),
		"saturn/ staged into the core's one cartridge file, with a manifest")

	var cart_b := await _scd_unit("sega_saturn_ram_cart", ids[2])
	other.restore_expansion(cart_b)
	await _wait(10)
	_ok(not other.saturn_storage().busy_elsewhere(core).is_empty(),
		"saturn/ a second Saturn with a cartridge cannot start while the file is in use")

	# The core's write goes home to the cartridge that filled the file, even once
	# that cartridge has been swapped for another.
	var written := SaturnBram.write_file(cart_bytes, "NEWSAVE_01".to_ascii_buffer(), 0,
		"SELFTEST".to_ascii_buffer(), 0, _scd_payload(300))
	await _unbolt(socket, cart)
	FileAccess.open(save_dir.path_join(SaturnStorage.CART_FILE), FileAccess.WRITE).store_buffer(written)
	_ok(storage.drain() and FileAccess.get_file_as_bytes(cart_image) == written,
		"saturn/ the core's write goes back to the cartridge that filled the file")
	storage._finish()
	_ok(not FileAccess.file_exists(save_dir.path_join(SaturnStorage.CART_FILE))
		and not FileAccess.file_exists(save_dir.path_join(SaturnStorage.MANIFEST)),
		"saturn/ and the folder is cleared once it is done")
	_ok(other.saturn_storage().busy_elsewhere(core).is_empty(),
		"saturn/ which frees it for the other Saturn")

	# A run that never drained -- a crash -- is put right by the next start.
	saturn.restore_expansion(cart)
	await _wait(10)
	storage.stage_before_start(root, core)
	var more := SaturnBram.write_file(written, "NEWSAVE_02".to_ascii_buffer(), 0,
		"SELFTEST".to_ascii_buffer(), 0, _scd_payload(40))
	FileAccess.open(save_dir.path_join(SaturnStorage.CART_FILE), FileAccess.WRITE).store_buffer(more)
	storage._staged.clear()
	_ok(SaturnStorage.recover(save_dir) and FileAccess.get_file_as_bytes(cart_image) == more,
		"saturn/ a crashed run's write is recovered from its manifest")

	await _clear()
	_saturn_cleanup(root, ids)


# ── saturncart/ — the other cartridges for the slot behind a Saturn's lid ─────

const _SATURN_RAM_CARTS := ["sega_saturn_extram_1m", "sega_saturn_extram_4m"]
const _SATURN_ROM_CARTS := ["sega_saturn_kof95_rom", "sega_saturn_ultraman_rom"]


func _group_saturncart() -> void:
	var beetle := "mednafen_saturn"
	var yaba := "yabasanshiro"
	for id: String in _SATURN_RAM_CARTS + _SATURN_ROM_CARTS:
		_ok(ExpansionCatalog.host_of(id) == "saturn"
			and ExpansionCatalog.mount_of(id) == ExpansionCatalog.MOUNT_ABOVE,
			"saturncart/ %s goes in a Saturn's own socket" % id)
		_ok(ExpansionCatalog.size_of(id) == ExpansionCatalog.size_of("sega_saturn_ram_cart"),
			"saturncart/ %s is the Backup RAM Cartridge's shell" % id)
		_ok(ExpansionCatalog.memory_of(id).is_empty()
			and SpawnMenuSpawnView.memory_cart_family("expansion:%s" % id).is_empty(),
			"saturncart/ %s keeps no saves, so its row spawns it rather than a card shelf" % id)
		_ok(ExpansionCatalog.ids_carded_on("saturn").has(id),
			"saturncart/ %s belongs on the Saturn's card" % id)
	for id: String in _SATURN_RAM_CARTS:
		_ok(ExpansionCatalog.boot_for("saturn", [id]).is_empty()
			and ExpansionCatalog.firmware_of(id).is_empty(),
			"saturncart/ %s changes nothing about what boots and needs no dump" % id)
		_ok(_spawn_card_has("saturn", id), "saturncart/ %s is always offered" % id)
	for id: String in _SATURN_ROM_CARTS:
		_ok(str(ExpansionCatalog.boot_for("saturn", [id]).get("core", "")) == beetle,
			"saturncart/ %s runs Beetle Saturn, the core that has it" % id)

	_ok(ForcedCoreOptions.saturn_cart(beetle, "segacd", ["sega_saturn_extram_4m"]).is_empty(),
		"saturncart/ nothing is pinned on a machine that is not a Saturn")
	_ok(ForcedCoreOptions.saturn_cart("kronos", "saturn", ["sega_saturn_extram_4m"]).is_empty(),
		"saturncart/ nor on a core whose cartridge option nobody has read")
	_ok(ForcedCoreOptions.saturn_cart(yaba, "saturn", ["sega_saturn_ram_cart"])
		.get("yabasanshiro_addon_cart") == "none",
		"saturncart/ YabaSanshiro has no Backup RAM Cartridge, so its slot is empty for one")

	# Through the real socket, so expansion_ids and the merge order are what is tested:
	# SaturnStorage's options land after ForcedCoreOptions', and used to pin the slot.
	var saturn := await _console("saturn")
	saturn.core_name = yaba
	var socket := saturn.get_node_or_null("ExpansionSocket") as XRToolsSnapZone
	_ok(saturn.all_forced_options(beetle).get("beetle_saturn_cart") == "None"
		and saturn.all_forced_options(yaba).get("yabasanshiro_addon_cart") == "none",
		"saturncart/ a bare Saturn has an empty slot on both cores, not either core's default")

	var four := await _unit("sega_saturn_extram_4m")
	saturn.restore_expansion(four)
	await _wait(10)
	_ok(saturn.expansion_ids().size() == 1 and saturn.expansion_ids().has("sega_saturn_extram_4m"),
		"saturncart/ the 4 MB cartridge seats behind the lid")
	_ok(saturn.all_forced_options(beetle).get("beetle_saturn_cart") == "Extended RAM (4MB)"
		and saturn.all_forced_options(yaba).get("yabasanshiro_addon_cart") == "4M_extended_ram",
		"saturncart/ and both cores are given 4 MB")
	_ok(saturn.resolve_core_name() == yaba, "saturncart/ a RAM cartridge leaves the player's core alone")
	_ok(saturn.saturn_storage().cart_of(saturn.get_expansions()) == null,
		"saturncart/ and is not a Backup RAM Cartridge, so nothing is staged for it")

	var one := await _unit("sega_saturn_extram_1m")
	saturn.restore_expansion(one)
	await _wait(10)
	_ok(saturn.expansion_ids().size() == 1 and saturn.expansion_ids().has("sega_saturn_extram_1m"),
		"saturncart/ one slot: the 1 MB cartridge takes the 4 MB one's place")
	_ok(saturn.all_forced_options(yaba).get("yabasanshiro_addon_cart") == "1M_extended_ram",
		"saturncart/ and a Quest's YabaSanshiro is given 1 MB, which two SNK games need rather than 4")

	var kof := await _unit("sega_saturn_kof95_rom")
	saturn.restore_expansion(kof)
	await _wait(10)
	_ok(saturn.resolve_core_name() == beetle,
		"saturncart/ a ROM cartridge runs Beetle, over the player's YabaSanshiro")
	_ok(saturn.all_forced_options(beetle).get("beetle_saturn_cart") == "The King of Fighters '95",
		"saturncart/ and Beetle maps the KOF '95 cartridge")
	saturn.rom_path = "/roms/saturn/kof95.chd"
	saturn.expansion_launch().apply_expansion_launch()
	_ok(saturn.rom_path == "/roms/saturn/kof95.chd",
		"saturncart/ while the disc in the console is still what boots")

	await _unbolt(socket, kof)
	_ok(saturn.expansion_ids().is_empty()
		and saturn.all_forced_options(beetle).get("beetle_saturn_cart") == "None"
		and saturn.resolve_core_name() == yaba,
		"saturncart/ taken out, the slot is empty and the player's core is back")
	await _clear()

	await _saturn_dump_gate(_SATURN_ROM_CARTS)


func _refresh_saturn_firmware() -> void:
	FirmwareState.shared().evaluate("mednafen_saturn", FirmwareRequirements.for_core("mednafen_saturn"))


## The dump gate, driven both ways, as the Sufami Turbo's is: the path is the core's
## system directory and cannot be pointed elsewhere, so a real dump is moved aside
## and put straight back, and a scratch one is written and removed.
func _saturn_dump_gate(ids: Array) -> void:
	var core := "mednafen_saturn"
	for id: String in ids:
		var wanted := ExpansionCatalog.firmware_of(id)
		_ok(wanted.size() == 1, "saturncart/ %s names the one dump it cannot work without" % id)
		if wanted.size() != 1:
			continue
		var name := str(wanted[0])
		var declared := false
		for status_row: Dictionary in FirmwareState.shared().evaluate(
				core, FirmwareRequirements.for_core(core)):
			if str(status_row.get("path", "")) == name:
				declared = true
		_ok(declared, "saturncart/ %s is a file Beetle Saturn's .info names" % name)

		var dest := FirmwareRequirements.destination(core, name)
		var aside := dest + ".expansion_tests_backup"
		if FileAccess.file_exists(aside) and not FileAccess.file_exists(dest):
			DirAccess.rename_absolute(aside, dest)
			print("[exp] saturncart/ restored a %s left aside by an earlier run" % name)
		var had := FileAccess.file_exists(dest)
		if had:
			DirAccess.rename_absolute(dest, aside)
		_refresh_saturn_firmware()
		_ok(not ExpansionCatalog.firmware_present(id) and _spawn_card_has("saturn", id)
				and str(ExpansionCatalog.missing_row(id).get("path", "")) == name,
			"saturncart/ without %s, the Saturn's card still offers %s and power-on names it" % [name, id])

		if had:
			DirAccess.rename_absolute(aside, dest)
		else:
			DirAccess.make_dir_recursive_absolute(dest.get_base_dir())
			var f := FileAccess.open(dest, FileAccess.WRITE)
			if f == null:
				_ok(false, "saturncart/ can write to the BIOS folder to drive the gate")
				return
			f.store_string("retroxr expansion_tests scratch, safe to delete")
			f.close()
		_refresh_saturn_firmware()
		_ok(ExpansionCatalog.firmware_present(id) and _spawn_card_has("saturn", id),
			"saturncart/ with it on disk, the card offers %s" % id)
		if not had:
			DirAccess.remove_absolute(dest)
			_refresh_saturn_firmware()
			_ok(not FileAccess.file_exists(dest), "saturncart/ and the scratch %s is cleaned up" % name)


# ── three_do/ — a 3DO's own NVRAM, staged into the file Opera keeps it in ─────

func _three_do_cleanup(root: String, ids: Array) -> void:
	for id: String in ids:
		var path := SramPaths.find_card(id, ThreeDoStorage.MEMORY_FAMILY)
		if not path.is_empty():
			DirAccess.remove_absolute(path)
	_remove_tree(root)


## An NVRAM image holding one file called `name` of `bytes` bytes.
func _three_do_image(name: String, bytes: int) -> PackedByteArray:
	return ThreeDoNvram.write_file(ThreeDoNvram.blank_image(), name, ThreeDoNvram.BLANK_TYPE, 0,
		bytes, _scd_payload(bytes))


func _group_three_do() -> void:
	var core := "opera"
	var o := ThreeDoStorage.forced_options(core, true)
	_ok(o.get("opera_nvram_storage") == "shared" and o.get("opera_nvram_version") == "0",
		"three_do/ Opera keeps one NVRAM for every game, in one known file")
	_ok(ThreeDoStorage.forced_options(core, false).is_empty()
		and ThreeDoStorage.forced_options("mednafen_saturn", true).is_empty(),
		"three_do/ nothing is pinned without the memory or on another core")

	var root := ProjectSettings.globalize_path("user://__three_do_selftest")
	var ids := ["__3DO SELFTEST NVRAM", "__3DO SELFTEST OTHER", "__3DO SELFTEST RESTORED"]
	_three_do_cleanup(root, ids)

	var three_do := await _console("3do")
	var other := await _console("3do")
	var own := three_do.console_memory()
	_ok(own != null and own.family == ThreeDoStorage.MEMORY_FAMILY and not own.card_id.is_empty(),
		"three_do/ a 3DO has NVRAM of its own")
	_ok(own != null and other.console_memory() != null and own.card_id != other.console_memory().card_id,
		"three_do/ and two 3DOs spawned together keep two")
	_ok(CardSaveOps.holder_of(get_tree(), own.card_id) == three_do, "three_do/ the console holds its own NVRAM")
	var driver := CoreOptionsPanel.new()
	driver._system = three_do
	var units := driver._memory_units()
	_ok(units.size() == 1 and units[0] == own, "three_do/ its Saves tab manages the NVRAM")
	driver.free()
	_ok(three_do.all_forced_options(core).get("opera_nvram_storage") == "shared",
		"three_do/ and the machine pins Opera to it")

	var restored := SYSTEM_SCENE.instantiate() as RetroSystem
	restored.systemid = "3do"
	restored.console_memory_id = ids[2]
	restored.begin_restore()
	restored.position = Vector3(_spawned.size() * 2.0, 1, 0)
	restored.freeze = true
	add_child(restored)
	_spawned.append(restored)
	await _wait(30)
	_ok(restored.console_memory().card_id == ids[2],
		"three_do/ a restored 3DO keeps the NVRAM it was saved with")

	var disc := await _cart("3do", "/roms/3do/game.chd")
	disc.set("save_id", "selftest")
	three_do.restore_cartridge(disc)
	await _wait(10)
	three_do.rom_path = "/roms/3do/game.chd"
	_ok(three_do.get_snapped_cartridge() == disc
		and not three_do.memcards()._compose_sram_path("othercore").is_empty(),
		"three_do/ a disc in the tray has a file of its own on another core")
	_ok(three_do.memcards()._compose_sram_path(core).is_empty(),
		"three_do/ but none on Opera, which has no SAVE_RAM to fill it")
	_ok(three_do.memcards().rtc_path_for_run(core).is_empty(), "three_do/ nor a clock")

	var per_game := root.path_join("pergame")
	DirAccess.make_dir_recursive_absolute(per_game.path_join(ThreeDoStorage.PER_GAME_DIR))
	FileAccess.open(per_game.path_join(ThreeDoStorage.PER_GAME_DIR).path_join("Game A.0.srm"),
		FileAccess.WRITE).store_buffer(_three_do_image("GAME_A", 400))
	var adopted := ThreeDoStorage.adopt_per_game(per_game, ThreeDoNvram.blank_image())
	_ok(ThreeDoNvram.index_of(adopted, "GAME_A") >= 0
		and FileAccess.file_exists(per_game.path_join(ThreeDoStorage.PER_GAME_DIR).path_join("Game A.0.srm")),
		"three_do/ the first NVRAM takes the saves Opera kept per game, and leaves them")

	# Staging into the core's file. An unclaimed shared file -- the player had
	# switched the option on -- is set aside and becomes the new NVRAM.
	own.card_id = ids[0]
	var save_dir := root.path_join("save").path_join(core)
	var shared := save_dir.path_join(ThreeDoStorage.NVRAM_FILE)
	DirAccess.make_dir_recursive_absolute(shared.get_base_dir())
	FileAccess.open(shared, FileAccess.WRITE).store_buffer(_three_do_image("OLDSAVE", 700))
	var storage := three_do.three_do_storage()
	storage.stage_before_start(root, "mednafen_saturn")
	_ok(not storage.is_holding_files(), "three_do/ another core stages nothing")
	storage.stage_before_start(root, core)
	var image := SramPaths.find_card(ids[0], ThreeDoStorage.MEMORY_FAMILY)
	var image_bytes := FileAccess.get_file_as_bytes(image)
	_ok(not image.is_empty() and ThreeDoNvram.index_of(image_bytes, "OLDSAVE") >= 0,
		"three_do/ a new NVRAM starts with the saves an unclaimed shared file held")
	_ok(FileAccess.file_exists(save_dir.path_join(ThreeDoStorage.LEGACY_DIR).path_join("nvram.0.srm.imported")),
		"three_do/ which is set aside, not written over")
	_ok(FileAccess.get_file_as_bytes(shared) == image_bytes
		and FileAccess.file_exists(save_dir.path_join(ThreeDoStorage.MANIFEST)),
		"three_do/ staged into the core's one file, with a manifest")
	_ok(not other.three_do_storage().busy_elsewhere(core).is_empty(),
		"three_do/ a second 3DO cannot start while the file is in use")

	# The core's write goes home to the console that filled the file.
	var written := ThreeDoNvram.write_file(image_bytes, "NEWSAVE", ThreeDoNvram.BLANK_TYPE, 0, 300,
		_scd_payload(300))
	FileAccess.open(shared, FileAccess.WRITE).store_buffer(written)
	_ok(storage.drain() and FileAccess.get_file_as_bytes(image) == written,
		"three_do/ the core's write goes back to the console's NVRAM")
	storage._finish()
	_ok(not FileAccess.file_exists(shared) and not FileAccess.file_exists(save_dir.path_join(ThreeDoStorage.MANIFEST)),
		"three_do/ and the folder is cleared once it is done")
	_ok(other.three_do_storage().busy_elsewhere(core).is_empty(), "three_do/ which frees it for the other 3DO")

	# A run that never drained -- a crash -- is put right by the next start.
	storage.stage_before_start(root, core)
	var more := ThreeDoNvram.write_file(written, "NEWSAVE2", ThreeDoNvram.BLANK_TYPE, 0, 40,
		_scd_payload(40))
	FileAccess.open(shared, FileAccess.WRITE).store_buffer(more)
	storage._staged.clear()
	_ok(ThreeDoStorage.recover(save_dir) and FileAccess.get_file_as_bytes(image) == more,
		"three_do/ a crashed run's write is recovered from its manifest")

	await _clear()
	_three_do_cleanup(root, ids)


# ── vcdcard/ — the Saturn's Video CD Card, in a slot of its own in the back ───

func _group_vcdcard() -> void:
	var beetle := "mednafen_saturn"
	var card_id := "sega_saturn_vcd_card"
	var sockets := ExpansionCatalog.unit_sockets_for_host("saturn")
	_ok(ExpansionCatalog.socket_of(card_id) == "mpeg_card"
		and sockets.size() == 1 and sockets[0] == "mpeg_card",
		"vcdcard/ the card has a socket of its own, and the Saturn grows one")
	_ok(ExpansionCatalog.host_takes_top_unit("saturn"),
		"vcdcard/ beside the slot behind the lid, which the cartridges still share")
	_ok(ExpansionCatalog.firmware_of(card_id) == ["mpeg_card.bin"],
		"vcdcard/ it cannot work without the card's ROM")
	var declared := false
	for status_row: Dictionary in FirmwareState.shared().evaluate(
			beetle, FirmwareRequirements.for_core(beetle)):
		if str(status_row.get("path", "")) == "mpeg_card.bin":
			declared = true
	_ok(declared, "vcdcard/ which RetroXR's Beetle Saturn .info declares")

	_ok(ForcedCoreOptions.saturn_mpeg_card(beetle, "saturn", []).get("beetle_saturn_mpeg_card") == "disabled"
		and ForcedCoreOptions.saturn_mpeg_card(beetle, "saturn", [card_id]).get("beetle_saturn_mpeg_card") == "enabled",
		"vcdcard/ Beetle has the card exactly while it is seated")
	_ok(ForcedCoreOptions.saturn_mpeg_card("yabasanshiro", "saturn", [card_id]).is_empty()
		and ForcedCoreOptions.saturn_mpeg_card(beetle, "segacd", [card_id]).is_empty(),
		"vcdcard/ and nothing is pinned on another core or another machine")
	for ids: Array in [[card_id], ["sega_saturn_kof95_rom", card_id],
			["sega_saturn_ultraman_rom", card_id], ["sega_saturn_extram_4m", card_id]]:
		_ok(str(ExpansionCatalog.boot_for("saturn", ids).get("core", "")) == beetle,
			"vcdcard/ %s runs Beetle, the one core with the card" % " + ".join(ids))

	var saturn := await _console("saturn")
	saturn.core_name = "yabasanshiro"
	var slot := saturn.get_node_or_null("MpegCardSocket") as XRToolsSnapZone
	var rear := saturn.get_node_or_null("ExpansionSocket") as XRToolsSnapZone
	_ok(slot != null and rear != null and slot != rear, "vcdcard/ a Saturn grows a second socket for it")
	if slot == null or rear == null:
		await _clear()
		return
	# The back face of the placeholder box is z = -0.125; the card goes in flat.
	_ok(slot.position.z > -0.125 and slot.position.z < 0.0 and absf(slot.position.y) < 0.05,
		"vcdcard/ inside the back panel, at mid-height (at %s)" % slot.position)
	_ok(slot.transform.basis.y.dot(Vector3(0, 0, -1)) > 0.99,
		"vcdcard/ facing out of the back, so a card slides in along the box")
	var mouth := saturn.get_node_or_null("RearSlotMouth") as MeshInstance3D
	_ok(mouth != null and is_equal_approx((mouth.mesh as BoxMesh).size.x,
		ExpansionCatalog.size_of("sega_saturn_ram_cart").x + ProceduralDiscBay.REAR_SLOT_CLEARANCE),
		"vcdcard/ and the slot behind the lid is still sized to a cartridge, not to it")

	var slot_plate := slot.get_node_or_null("ConnectorPlate") as Node3D
	_ok(slot_plate == null or not slot_plate.visible, "vcdcard/ with no connector plate drawn on the box")

	# A model that does not place the socket -- the Saturn mod, built before the
	# hook -- must not leave it on the roof: that drew a connector over the disc well.
	var bare := RetroSystemModel.new()
	var spare := ExpansionPort.build_socket(saturn, 0.05, Vector2(0.3, 0.25),
		ExpansionPort.GROUP_EXPANSION, func(_o: Node3D) -> bool: return false)
	bare.configure_unit_socket("mpeg_card", spare)
	var body: AABB = saturn.body_aabb()
	var spare_plate := spare.get_node_or_null("ConnectorPlate") as Node3D
	_ok(spare.transform.basis.y.dot(Vector3(0, 0, -1)) > 0.99
		and absf(spare.position.x - body.get_center().x) < 0.001
		and spare.position.z > body.position.z and spare.position.z < 0.0
		and (spare_plate == null or not spare_plate.visible),
		"vcdcard/ a model that does not place it gets it through its back, no plate (at %s)" % spare.position)
	spare.free()
	bare.free()

	var card := await _unit(card_id)
	saturn.restore_expansion(card)
	await _wait(10)
	_ok(slot.picked_up_object == card and not rear.has_snapped_object(),
		"vcdcard/ the card seats in its own socket, not the cartridge slot")
	var at := saturn.to_local(card.global_position)
	_ok(at.z + card.size().y * 0.5 > -0.125 and at.z - card.size().y * 0.5 < -0.125,
		"vcdcard/ mostly inside the box, the end of it out of the panel (centre %s)" % at)
	_ok(card.global_transform.basis.z.dot(-saturn.global_transform.basis.y) > 0.99,
		"vcdcard/ lying flat, label side down, as the real cassette goes in")
	_ok(saturn.resolve_core_name() == beetle, "vcdcard/ seated, the machine runs Beetle")
	_ok(saturn.all_forced_options(beetle).get("beetle_saturn_mpeg_card") == "enabled",
		"vcdcard/ with the card switched on")

	var four := await _unit("sega_saturn_extram_4m")
	_ok(not saturn.expansion_hardware().accepts_unit(card, "")
		and not saturn.expansion_hardware().accepts_unit(four, "mpeg_card"),
		"vcdcard/ neither slot takes the other's kind")
	saturn.restore_expansion(four)
	await _wait(10)
	_ok(saturn.expansion_ids().size() == 2 and saturn.expansion_ids().has(card_id)
		and saturn.expansion_ids().has("sega_saturn_extram_4m"),
		"vcdcard/ a cartridge goes in behind the lid with the card in")
	var both := saturn.all_forced_options(beetle)
	_ok(both.get("beetle_saturn_cart") == "Extended RAM (4MB)" and both.get("beetle_saturn_mpeg_card") == "enabled",
		"vcdcard/ and Beetle has both")

	await _unbolt(rear, four)
	_ok(saturn.expansion_ids().size() == 1 and saturn.expansion_ids().has(card_id)
		and card.get_host() == saturn,
		"vcdcard/ taking the cartridge out leaves the card in")
	_ok(saturn.all_forced_options(beetle).get("beetle_saturn_mpeg_card") == "enabled"
		and saturn.all_forced_options(beetle).get("beetle_saturn_cart") == "None",
		"vcdcard/ still switched on, with the cartridge slot empty")

	await _unbolt(slot, card)
	_ok(saturn.expansion_ids().is_empty() and card.get_host() == null
		and saturn.all_forced_options(beetle).get("beetle_saturn_mpeg_card") == "disabled"
		and saturn.resolve_core_name() == "yabasanshiro",
		"vcdcard/ taken out, the card is off and the player's core is back")
	await _clear()

	await _saturn_dump_gate([card_id])


# ── memory/ — a unit that keeps backup memory of its own ─────────────────────

func _group_memory() -> void:
	var a := await _unit("sega_cd")
	var b := await _unit("sega_cd")
	_ok(a.family == "sega_cd_memory", "memory/ a Sega CD keeps backup memory of its own")
	_ok(not a.card_id.is_empty() and a.card_label == a.card_id, "memory/ named for its image")
	_ok(a.card_id != b.card_id, "memory/ and two units spawned together keep two")
	_ok(a.minted and b.minted, "memory/ a new unit's memory is this session's to create")
	var dd := await _unit("nintendo_64dd")
	_ok(dd.family.is_empty() and dd.card_id.is_empty(),
		"memory/ a unit that keeps no memory has no identity for it")

	# A restore sets the id before the unit enters the tree, as scene_persistence does.
	var restored := EXPANSION_SCENE.instantiate() as RetroExpansion
	restored.expansion_id = "sega_cd"
	restored.card_id = "MY SEGA CD"
	add_child(restored)
	_spawned.append(restored)
	await _wait(5)
	_ok(restored.card_id == "MY SEGA CD" and not restored.minted,
		"memory/ a restored unit keeps the memory it was saved with")

	var md := await _console("genesis")
	await _bolt(md, a)
	_ok(CardSaveOps.holder_of(get_tree(), a.card_id) == md,
		"memory/ the console a unit is bolted to holds its memory")
	_ok(CardSaveOps.holder_of(get_tree(), b.card_id) == null,
		"memory/ and a loose unit's is held by nobody")

	var disc := await _cart("segacd", "/roms/segacd/game.chd")
	a.restore_media_in_slot(disc)
	await _wait(5)
	md.rom_path = "/roms/segacd/game.chd"
	_ok(md.memcards()._compose_sram_path("genesis_plus_gx").is_empty(),
		"memory/ a disc in it binds no save file of its own on genesis_plus_gx")
	_ok(not md.memcards()._compose_sram_path("picodrive").is_empty(),
		"memory/ while picodrive's route is left as it was")

	# The console menu's Saves tab, driven by the unit's own panel.
	var ui := (load("res://Scenes/UI/core_options_2d.tscn") as PackedScene).instantiate() as CoreOptions2D
	add_child(ui)
	_spawned.append(ui)
	await _wait(5)
	var driver := CoreOptionsPanel.new()
	driver._system = md
	driver._populate_saves_tab(ui)
	_ok(not ui._tabs.is_tab_hidden(ui._saves_tab_idx), "memory/ the console's menu shows a Saves tab")
	var panel := a.ensure_saves_panel()
	_ok(panel != null and panel == a.ensure_saves_panel(), "memory/ driven by the unit's one panel")
	_ok(panel != null and ui.saves_ui().restore_requested.is_connected(panel._on_restore_requested),
		"memory/ which answers the tab's buttons")
	await _unbolt(a.get_socket(), md)
	driver._populate_saves_tab(ui)
	_ok(ui._tabs.is_tab_hidden(ui._saves_tab_idx), "memory/ and hides the tab once the unit comes off")
	_ok(panel != null and not ui.saves_ui().restore_requested.is_connected(panel._on_restore_requested),
		"memory/ letting go of its buttons")
	driver.free()
	await _clear()

	# The Backup RAM Cartridge: memory that goes in the Mega Drive's own slot.
	_ok(ExpansionCatalog.memory_of("sega_cd_ram_cart") == "sega_cd_ram_cart",
		"memory/ the Backup RAM Cartridge is memory")
	_ok(ExpansionCatalog.card_systemid("sega_cd_ram_cart") == "segacd",
		"memory/ offered on the Sega CD's card")
	_ok(ExpansionCatalog.unit_for_memory("sega_cd_ram_cart") == "sega_cd_ram_cart",
		"memory/ and found again from its card family")
	_ok(SpawnMenuSpawnView.memory_cart_family("expansion:sega_cd_ram_cart") == "sega_cd_ram_cart"
		and SpawnMenuSpawnView.memory_cart_family("expansion:sega_cd").is_empty(),
		"memory/ its spawn row opens a card shelf, and the Sega CD's does not")
	var disc_boot := ExpansionCatalog.boot_for("genesis", ["sega_cd"])
	_ok(not disc_boot.is_empty()
		and ExpansionCatalog.boot_for("genesis", ["sega_cd", "sega_cd_ram_cart"]) == disc_boot,
		"memory/ seated, it leaves the disc as what boots")

	var drive := await _unit("sega_cd")
	var ram := await _unit("sega_cd_ram_cart")
	var genesis := await _console("genesis")
	await _bolt(genesis, drive)
	genesis.restore_expansion(ram)
	await _wait(10)
	_ok(genesis.expansion_ids().has("sega_cd_ram_cart"), "memory/ the cartridge seats in the Mega Drive's slot")
	_ok(CardSaveOps.holder_of(get_tree(), ram.card_id) == genesis,
		"memory/ and its console holds its memory")

	var ui2 := (load("res://Scenes/UI/core_options_2d.tscn") as PackedScene).instantiate() as CoreOptions2D
	add_child(ui2)
	_spawned.append(ui2)
	await _wait(5)
	var driver2 := CoreOptionsPanel.new()
	driver2._system = genesis
	driver2._populate_saves_tab(ui2)
	_ok(ui2._saves_switch.visible and ui2._saves_switch.get_child_count() == 2,
		"memory/ with both, the Saves tab offers a switch")
	var drive_panel := drive.ensure_saves_panel()
	var ram_panel := ram.ensure_saves_panel()
	_ok(ui2.saves_ui().restore_requested.is_connected(drive_panel._on_restore_requested),
		"memory/ showing the unit's own memory first")
	driver2._saves_index = 1
	driver2._populate_saves_tab(ui2)
	_ok(ui2.saves_ui().restore_requested.is_connected(ram_panel._on_restore_requested)
		and not ui2.saves_ui().restore_requested.is_connected(drive_panel._on_restore_requested),
		"memory/ and the cartridge's once picked, answering for it alone")

	genesis.is_powered_on = true
	genesis._on_cartridge_removed()
	_ok(genesis.is_powered_on, "memory/ pulling the cartridge does not stop the machine")
	genesis.is_powered_on = false
	driver2.free()
	await _clear()


# ── disk/ — the 64DD's real shells: the drive, the development unit, the disk ─

const _DEV_DISK_STEMS := [
	"DDDiskD-DMTJ0-0", "DDDiskD", "NUD-TEST-JPN", "NUD-4567-JPN",
	"DB-104_DDDiskD-DRDJ0-0", "H0000819_DDDiskD-DRDJ0-0_1", "T0000017_DDDiskD-DRDJ0-0_2",
]
const _RETAIL_DISK_STEMS := [
	"Dezaemon DD (Japan) (Proto)", "F-Zero X - Expansion Kit (Japan)",
	"Kyojin no Doshin - Kaihou Sensen Chibikko Chikko Daishuugou (Japan) [b]",
	"Kyojin no Doshin (Japan) (Demo) (Kiosk) [b]", "Kyojin no Doshin (Japan)",
	"Mario Artist - Communication Kit (Japan)",
	"Mario Artist - Paint Studio (Japan) (Beta) (1999-02-11)",
	"Mario Artist - Paint Studio (Japan)", "Mario Artist - Polygon Studio (Japan)",
	"Mario Artist - Talent Studio (Japan)", "Nihon Pro Golf Tour 64 (Japan) [b]",
	"Randnet Disk (Japan) (Rev 1) [b]", "Randnet Disk (Japan) [b]", "SimCity 64 (Japan)",
	"Super Mario 64 - Disk Version (Japan) (Proto)",
]


## What the desktop pointer resolves when aimed straight at `button` on `unit`
## from 40 cm in front of it.
func _beam_at(unit: RetroExpansion, button: VRButton, hand: Node3D) -> InteractionTarget:
	return InteractionResolver.resolve_desktop(unit.get_world_3d().direct_space_state,
		unit.to_global(button.position + Vector3(0.0, 0.0, 0.4)),
		unit.to_global(button.position - Vector3(0.0, 0.0, 0.2)), hand)


## Scratch disk stems whose sticker and spine images this suite writes under the
## real roms root (the media path is derived from the systemid and cannot be
## pointed elsewhere), and removes at both ends.
const _LABEL_FIXTURE := "__64dd_label_selftest"
var _made_spine_dir := false


func _label_fixture_files() -> Array[String]:
	var media := RomLibrary.rom_dir_for_system("n64dd").path_join("media")
	return [
		media.path_join("label").path_join(_LABEL_FIXTURE + ".png"),
		media.path_join("label").path_join(_LABEL_FIXTURE + "_spine.png"),
		media.path_join("spine").path_join(_LABEL_FIXTURE + "_spine.png"),
	]


func _write_label_fixture() -> void:
	_clear_label_fixture()
	var files := _label_fixture_files()
	_made_spine_dir = not DirAccess.dir_exists_absolute(files[2].get_base_dir())
	for f in files:
		DirAccess.make_dir_recursive_absolute(f.get_base_dir())
	var sticker := Image.create(171, 100, false, Image.FORMAT_RGBA8)
	sticker.fill(Color(0.8, 0.1, 0.1, 1.0))
	sticker.fill_rect(Rect2i(0, 0, 14, 14), Color(0, 0, 0, 0))
	sticker.save_png(files[0])
	sticker.save_png(files[1])
	var spine := Image.create(200, 18, false, Image.FORMAT_RGBA8)
	spine.fill(Color(0.1, 0.2, 0.8, 1.0))
	spine.save_png(files[2])


func _clear_label_fixture() -> void:
	var files := _label_fixture_files()
	for f in files:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	var spine_dir := files[2].get_base_dir()
	if _made_spine_dir and DirAccess.dir_exists_absolute(spine_dir):
		var d := DirAccess.open(spine_dir)
		if d != null and d.get_files().is_empty() and d.get_directories().is_empty():
			DirAccess.remove_absolute(spine_dir)
		_made_spine_dir = false


func _group_disk() -> void:
	for stem in _DEV_DISK_STEMS:
		_ok(Nintendo64DD.is_dev_disk("/roms/n64dd/%s.ndd" % stem),
			"disk/ a development dump is a dev disk: %s" % stem)
	for stem in _RETAIL_DISK_STEMS:
		_ok(not Nintendo64DD.is_dev_disk("/roms/n64dd/%s.ndd" % stem),
			"disk/ a retail title is not: %s" % stem)

	# The development unit is the retail drive in another case: same bay, same
	# media, same recipe, offered from the same tile.
	_ok(ExpansionCatalog.has("nintendo_64dd_dev"), "disk/ the development unit is a unit")
	_ok(ExpansionCatalog.card_systemid("nintendo_64dd_dev") == "n64dd",
		"disk/ offered from the 64DD tile")
	_ok(ExpansionCatalog.shell_of("nintendo_64dd") == ExpansionCatalog.shell_of("nintendo_64dd_dev")
			and not ExpansionCatalog.shell_of("nintendo_64dd").is_empty(),
		"disk/ both units wear the same shell")
	_ok(not ExpansionCatalog.shell_paint_for("nintendo_64dd_dev", "").is_empty()
			and ExpansionCatalog.shell_paint_for("nintendo_64dd", "").is_empty(),
		"disk/ and only the development unit is painted")
	_ok(ExpansionCatalog.boot_for("n64", ["nintendo_64dd_dev"])
			== ExpansionCatalog.boot_for("n64", ["nintendo_64dd"])
			and not ExpansionCatalog.boot_for("n64", ["nintendo_64dd_dev"]).is_empty(),
		"disk/ a console on the development unit boots by the retail recipe")
	# Offered as a VARIANT of the drive's row (2026-12-14, the owner's ask), not a row of its own.
	var spawns: Array = []
	var dd_row := {}
	for item: Dictionary in SpawnCatalog.items_for("n64dd"):
		spawns.append(item.get("spawn", ""))
		if item.get("spawn", "") == "expansion:nintendo_64dd":
			dd_row = item
	_ok(spawns.has("expansion:nintendo_64dd") and not spawns.has("expansion:nintendo_64dd_dev"),
		"disk/ the 64DD tile offers the drive, and no second row for the development unit")
	var dd_variants: Array = []
	for v: Dictionary in dd_row.get("variants", []):
		dd_variants.append(str(v.get("id", "")))
	_ok(dd_variants == ["retail", "dev"], "disk/ the drive's row comes as retail and as the development unit (%s)" % str(dd_variants))
	_ok(SystemModelRegistry.variants_error(dd_row.get("variants", [])).is_empty(), "disk/ and those variants are well formed")
	_ok(ExpansionCatalog.shell_paint_for("nintendo_64dd", "dev") == ExpansionCatalog.shell_paint_for("nintendo_64dd_dev", "")
			and ExpansionCatalog.shell_paint_for("nintendo_64dd", "retail").is_empty(),
		"disk/ the dev variant takes the development unit's paint, retail none")
	_ok(ExpansionCatalog.is_unlisted("nintendo_64dd_dev") and ExpansionCatalog.has("nintendo_64dd_dev"),
		"disk/ the old row stays for saved rooms, unlisted")

	# The shell replaces the box, and the mouth moves to where the shell's socket
	# marker says a seated disk sits rather than a fraction of the box's height.
	var dd := await _unit("nintendo_64dd")
	var shell := dd.get_node_or_null("Shell") as Node3D
	_ok(shell != null, "disk/ the drive wears its shell")
	_ok(shell == null or not (dd.get_node("Body") as Node3D).visible, "disk/ and the box is hidden")
	_ok(shell == null or not (dd.get_node("NameLabel") as Node3D).visible,
		"disk/ and so is the nameplate")
	_ok(shell == null or dd.get_node_or_null("Body/SlitMouth") == null,
		"disk/ no slit is cut into a shell with its own mouth")
	_ok(shell == null or dd.get_node_or_null("ExpansionSocket/ConnectorPlate") == null,
		"disk/ nor a connector plate laid on a shell with its own port")
	var plain := await _unit("pc_engine_cd")
	_ok(plain.get_node_or_null("ExpansionSocket/ConnectorPlate") != null,
		"disk/ while the primitive box keeps its plate")
	# The same for a unit standing ON its console: a pak given a shell (as the
	# N64 paks mod does) has no plate hanging under it as a block.
	var box_pak := await _unit("jumper_pak")
	_ok(box_pak.get_node_or_null("ExpansionFoot/ConnectorPlate") != null,
		"disk/ a Jumper Pak drawn as a box stands on a plate")
	var refused := ExpansionCatalog.register_mod_shell("jumper_pak",
		{"shell": "res://imported-assets/consoles/sega_32x/sega32x.glb", "size": Vector3(0.05, 0.05, 0.02)},
		"test.pakshell")
	_ok(refused.is_empty(), "disk/ a test shell for the Jumper Pak registers %s" % refused)
	var shelled_pak := await _unit("jumper_pak")
	_ok(shelled_pak.get_node_or_null("Shell") != null
		and shelled_pak.get_node_or_null("ExpansionFoot") != null
		and shelled_pak.get_node_or_null("ExpansionFoot/ConnectorPlate") == null,
		"disk/ one wearing a shell has its foot and no plate under it")
	ExpansionCatalog.drop_mod("test.pakshell")
	var marker := dd.get_node_or_null("Shell/SocketMarker") as Node3D
	var bay := dd.get_node("MediaBay") as Node3D
	_ok(marker != null and absf(bay.position.y - dd.to_local(marker.global_position).y) < 0.001,
		"disk/ the bay sits at the socket marker's height")
	_ok(bay.position.z > 0.09, "disk/ on the front face")
	var eject := dd.get_node_or_null("EjectButton") as VRButton
	_ok(eject != null and eject._mesh != null and eject._mesh.name == "EjectButton",
		"disk/ the shell's own button is the eject cap")
	# The desktop beam walks past a pickable's own pointer box to a control only
	# within ENCLOSURE_DEPTH of it; the modelled cap is recessed 16 mm, so the
	# hit box has to sit at the face plane or the beam stops on the box.
	if eject != null:
		await _wait(2)
		var hand := Node3D.new()
		add_child(hand)
		var t := _beam_at(dd, eject, hand)
		_ok(t.kind == InteractionTarget.KIND_BUTTON and t.action_node == eject,
			"disk/ a desktop beam aimed at the button reaches it through the unit's pointer box")
		var cd_unit := await _unit("sega_cd")
		var cd_eject := cd_unit.get_node("EjectButton") as VRButton
		var t2 := _beam_at(cd_unit, cd_eject, hand)
		_ok(t2.kind == InteractionTarget.KIND_BUTTON and t2.action_node == cd_eject,
			"disk/ as it does on a primitive unit")
		hand.queue_free()
	var dev := await _unit("nintendo_64dd_dev")
	var dev_shell := dev.get_node_or_null("Shell") as Node3D
	_ok(dev_shell != null, "disk/ the development unit wears the shell too")
	_ok(_lip_colors(dev) == [Nintendo64DD.DEV_PAINT["DD_Fascia"]], "disk/ in the dev kit's colour, at every level (%s)" % [_lip_colors(dev)])
	var dev_var := await _unit("nintendo_64dd", "dev")
	_ok(_lip_colors(dev_var) == [Nintendo64DD.DEV_PAINT["DD_Fascia"]],
		"disk/ the drive asked for as its dev variant wears the dev kit's colour")
	_ok(_lip_colors(dd).size() == 1 and _lip_colors(dd) != _lip_colors(dev),
		"disk/ while the retail drive keeps its own (%s)" % [_lip_colors(dd)])
	_ok((shell.scale - Vector3.ONE).length() < 0.001, "disk/ the shell is worn at its own size (%s)" % shell.scale)
	_ok(dd.get_node_or_null("ShellLOD1") != null and dd.get_node_or_null("ShellLOD2") != null, "disk/ with its two lower levels")

	# The slot's door is sprung: a disk pushes it in, and it shuts behind one taken out.
	var sprung := await _unit("nintendo_64dd")
	var door := sprung.get_node("Shell").find_child("SlotDoorPivot", true, false) as Node3D
	_ok(door != null and absf(door.rotation.x) < 0.01, "disk/ empty, its slot door is shut")
	var pushed := await _cart("n64dd", "/roms/n64dd/door.ndd")
	sprung.restore_media_in_slot(pushed)
	await get_tree().create_timer(0.4).timeout
	_ok(door != null and absf(door.rotation.x - PI * 0.5) < 0.02, "disk/ a disk in, the door has swung in")
	sprung.call("_on_media_out", 0)
	await get_tree().create_timer(0.4).timeout
	_ok(door != null and absf(door.rotation.x) < 0.02, "disk/ and out, it shuts")

	# The disk: a real shell in place of the black floppy dress, blue for a
	# development dump.
	var retail := await _cart("n64dd", "/roms/n64dd/Mario Artist - Paint Studio (Japan).ndd")
	_ok(retail.has_node("CartModel"), "disk/ a disk wears the model")
	_ok(not retail.has_node("Shutter"), "disk/ and not the floppy dress")
	# The physics box is what the disk rests on and what a hand closes on, so it
	# has to be the model's own bounds and nothing looser.
	var col := retail.get_node("CollisionShape3D") as CollisionShape3D
	var box := col.shape as BoxShape3D
	var model := retail.get_node("CartModel") as Node3D
	var mb: AABB = retail._cart_model_aabb(model)
	var to_cart: Transform3D = retail.global_transform.affine_inverse() * model.global_transform
	var world_lo: Vector3 = to_cart * mb.position
	var world_hi: Vector3 = to_cart * mb.end
	var mlo := Vector3(minf(world_lo.x, world_hi.x), minf(world_lo.y, world_hi.y), minf(world_lo.z, world_hi.z))
	var mhi := Vector3(maxf(world_lo.x, world_hi.x), maxf(world_lo.y, world_hi.y), maxf(world_lo.z, world_hi.z))
	print("[exp] disk collision %s at %s; model %s..%s" % [box.size, col.position, mlo, mhi])
	_ok((mhi - mlo).is_equal_approx(box.size) or (mhi - mlo - box.size).length() < 0.0005,
		"disk/ the collision box is the model's size")
	_ok(((mlo + mhi) * 0.5 - col.position).length() < 0.0005,
		"disk/ and sits where the model sits")
	var size := MediaDimensions.cart_size("n64dd")
	_ok(size.is_equal_approx(Vector3(0.10025, 0.10165, 0.0100)), "disk/ sized as a 64DD disk, not a floppy")
	_ok(model.scale.is_equal_approx(Vector3.ONE), "disk/ at the model's own size, not stretched to it")
	_ok(_color_near(_disk_color(retail, "DDD_Case"), Color8(170, 170, 168))
			and _color_near(_disk_color(retail, "DDD_Shutter"), Color8(110, 110, 112)),
		"disk/ a retail disk is gray, its shutter darker")
	# The floppy frame: the shutter's edge goes into the drive first (+Y), the
	# index label trails (-Y).
	var shutter_mi := retail.find_child("Shutter", true, false) as MeshInstance3D
	var top_mi := retail.find_child("LabelTop", true, false) as MeshInstance3D
	var shutter_box: AABB = retail._label_face_bounds(shutter_mi, 1) if shutter_mi != null else AABB()
	var top_box: AABB = retail._label_face_bounds(top_mi, 1) if top_mi != null else AABB()
	_ok(shutter_mi != null and top_mi != null and shutter_box.end.y > 0.045 and top_box.position.y < -0.045,
		"disk/ its shutter leads into the drive and its index label trails")
	# The label: a sticker in the front recess, a spine image on the edge strip,
	# and the title on the strip when there is no sticker. All on plain paper.
	_write_label_fixture()
	var media_root := RomLibrary.rom_dir_for_system("n64dd")
	var stuck := await _cart("n64dd", media_root.path_join(_LABEL_FIXTURE + ".ndd"))
	var recess: AABB = stuck._label_face_bounds(stuck._model_label)
	var sticker_art := stuck.get_node_or_null("ModelLabelArt") as MeshInstance3D
	_ok(sticker_art != null, "disk/ a sticker is laid on the disk")
	if sticker_art != null:
		var sq := sticker_art.mesh as QuadMesh
		_ok(absf(sticker_art.position.x - recess.get_center().x) < 0.001
				and absf(sticker_art.position.y - recess.get_center().y) < 0.001
				and sticker_art.position.z > recess.position.z,
			"disk/ centred on the label recess")
		_ok(sq.size.x <= recess.size.x + 0.0001 and sq.size.y <= recess.size.y + 0.0001
				and sq.size.x > recess.size.x * 0.9,
			"disk/ filling it without running past it")
		var art_mat := sticker_art.get_active_material(0) as BaseMaterial3D
		_ok(art_mat != null and art_mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR,
			"disk/ with the sticker's cut-out corners transparent")
	var paper_mi := stuck._model_label as MeshInstance3D
	var paper_mat: BaseMaterial3D = paper_mi.get_active_material(0) as BaseMaterial3D if paper_mi != null else null
	_ok(paper_mi != null and paper_mi.visible and paper_mat != null and paper_mat.albedo_texture == null,
		"disk/ over plain paper, not the model's placeholder art")
	_ok(stuck.get_node_or_null("ModelSpineArt") == null and stuck.get_node_or_null("SpineTitle") == null,
		"disk/ a sticker with no spine image leaves the edge strip blank")

	var spined := await _cart("n64dd", media_root.path_join(_LABEL_FIXTURE + "_spine.ndd"))
	var edge: AABB = spined._label_face_bounds(spined.spine_strip_mesh(), 1)
	_ok(spined.spine_strip_mesh() != spined._model_label and spined.spine_strip_mesh().name == "LabelTop",
		"disk/ the edge strip is the disk's own index label")
	_ok(edge.get_center().y < -0.04 and edge.size.y < 0.001,
		"disk/ the edge strip is the trailing edge, opposite the shutter")
	var spine_art := spined.get_node_or_null("ModelSpineArt") as MeshInstance3D
	_ok(spine_art != null, "disk/ a spine image is laid on the edge strip")
	if spine_art != null:
		var sb := spine_art.transform.basis
		_ok(sb.z.y < -0.9 and sb.y.z > 0.9, "disk/ facing out of the edge, top toward the label side")
		_ok(absf(spine_art.position.y - edge.position.y) < 0.001
				and absf(spine_art.position.x - edge.get_center().x) < 0.001,
			"disk/ on the strip itself")
	_ok(spined.get_node_or_null("SpineTitle") == null, "disk/ with no title printed over it")

	var bare_disk := await _cart("n64dd", media_root.path_join(_LABEL_FIXTURE + "_bare.ndd"),
		"SimCity 64")
	_ok(bare_disk.get_node_or_null("ModelLabelArt") == null,
		"disk/ no sticker leaves the recess blank paper")
	var spine_title := bare_disk.get_node_or_null("SpineTitle") as Label3D
	_ok(spine_title != null and spine_title.visible and spine_title.text == "SimCity 64",
		"disk/ and prints the title on the edge strip instead")
	_ok(spine_title != null and spine_title.transform.basis.z.y < -0.9, "disk/ facing out of the edge")
	var face_title := bare_disk.get_node_or_null("GameLabel") as Label3D
	_ok(face_title == null or not face_title.visible, "disk/ and not on the face")
	_clear_label_fixture()
	var devdisk := await _cart("n64dd", "/roms/n64dd/NUD-TEST-JPN.ndd")
	_ok(_color_near(_disk_color(devdisk, "DDD_Case"), Nintendo64DD.DISK_DEV_COLORS["shell"])
			and _color_near(_disk_color(devdisk, "DDD_CaseSmooth"), Nintendo64DD.DISK_DEV_COLORS["shell"]),
		"disk/ a development disk is blue, its smooth sides and marks too")
	_ok(_color_near(_disk_color(devdisk, "DDD_Shutter"), Nintendo64DD.DISK_DEV_COLORS["shutter"])
			and _color_near((_disk_color(devdisk, "DDD_ShutterMolded").srgb_to_linear()
				* Nintendo64DD.DISK_RETAIL_SHUTTER.srgb_to_linear()).linear_to_srgb(), Nintendo64DD.DISK_DEV_COLORS["shutter"]),
		"disk/ its shutter khaki, the symbols molded in it too")
	_ok(_color_near(_disk_color(retail, "DDD_Case"), Color8(170, 170, 168)),
		"disk/ and the retail disk beside it stays gray")

	# And it still goes in: the retail unit takes it and reports it.
	dd.restore_media_in_slot(retail)
	await _wait(5)
	_ok(dd.get_media_path().ends_with("Mario Artist - Paint Studio (Japan).ndd"),
		"disk/ the shelled drive seats a disk")
	await _wait(60)
	var proud := dd.to_local(retail.global_position).z + size.y * 0.5 - dd.size().z * 0.5
	print("[exp] seated disk proud of the face by %.1f mm" % (proud * 1000.0))
	_ok(proud > -0.012 and proud < -0.004, "disk/ swallowed past the face, not left a third out")

	# The model's own button is what a hand or a beam presses: the cap travels
	# into the case for the press, comes back on release, and the disk comes out.
	if eject != null and eject._mesh != null:
		var cap: MeshInstance3D = eject._mesh
		var rest := cap.position
		var at := eject.global_position
		eject.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.PRESSED, null, eject, at, at))
		var pressed_z := dd.to_local(cap.global_transform * cap.get_aabb().get_center()).z
		var rest_z := dd.to_local(cap.global_transform.translated_local(rest - cap.position)
			* cap.get_aabb().get_center()).z
		_ok(pressed_z < rest_z - 0.001, "disk/ a press sinks the model's button into the case")
		_ok(rest_z - pressed_z < 0.006, "disk/ but not through it")
		eject.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.RELEASED, null, eject, at, at))
		_ok(cap.position.is_equal_approx(rest), "disk/ and it comes back on release")
		await _wait(3)
		_ok(retail.enabled, "disk/ which hands the disk back")
		eject.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.PRESSED, null, eject, at, at))
		eject.pointer_event(XRToolsPointerEvent.new(XRToolsPointerEvent.Type.RELEASED, null, eject, at, at))
		await _wait(3)

	# The ACCESS lamp is the drive's own: it follows the core's LED interface
	# through the console standing on the unit, as the Satellaview's does, and
	# stops listening when that console is lifted off.
	var led := dd.get_node_or_null("Shell/AccessLed") as MeshInstance3D
	var led_mat: BaseMaterial3D = led.get_active_material(0) as BaseMaterial3D if led != null else null
	_ok(led_mat != null and not led_mat.emission_enabled, "disk/ the lamp is dark with no console")
	var n64 := await _console("n64")
	await _bolt(n64, dd)
	var core: Libretro = n64.get_libretro_node()
	_ok(core != null and core.led_state.is_connected(dd._on_core_led),
		"disk/ a console on the unit puts its core's lamp on the watch")
	_ok(led_mat != null and not led_mat.emission_enabled, "disk/ still dark with no activity")
	if core != null:
		core.led_state.emit(0, true)
		await _wait(1)
		_ok(led_mat != null and led_mat.emission_enabled, "disk/ lit when the core reports access")
		core.led_state.emit(1, false)
		await _wait(1)
		_ok(led_mat != null and led_mat.emission_enabled, "disk/ and another lamp's state is not this one's")
		core.led_state.emit(0, false)
		await _wait(1)
		_ok(led_mat != null and not led_mat.emission_enabled, "disk/ dark again when the access ends")
		core.led_state.emit(0, true)
		await _wait(1)
	await _unbolt(dd.get_socket(), n64)
	_ok(led_mat != null and not led_mat.emission_enabled
			and (core == null or not core.led_state.is_connected(dd._on_core_led)),
		"disk/ lifting the console off darkens the lamp and drops the watch")
	await _clear()


# ── slot2/ — the DS's GBA slot, a second slot moulded into the console ─────────

func _group_slot2() -> void:
	_ok(Slot2Catalog.media_of("nds") == "gba",
		"slot2/ the DS takes a GBA cartridge in its second slot")
	_ok(Slot2Catalog.media_of("n3ds").is_empty() and Slot2Catalog.media_of("gba").is_empty(),
		"slot2/ and no other console has one")

	var ds := await _console("nds")
	var slot := ds.get_node_or_null("Slot2") as XRToolsSnapZone
	_ok(slot != null, "slot2/ the console built a second snap zone")
	var gba := await _console("gba")
	_ok(gba.get_node_or_null("Slot2") == null,
		"slot2/ which a console with one slot does not get")
	if slot == null:
		await _clear()
		return

	# The pose, printed rather than eyeballed. The GBA cart lies label-DOWN
	# (its local +Z, the label, pointing world -Y) with its top edge out of the
	# FRONT face (+Z) -- the mirror of the DS card, which goes in from the back.
	var b := slot.transform.basis
	print("[exp] slot2 basis x=%s y=%s z=%s origin=%s" % [b.x, b.y, b.z, slot.position])
	_ok(b.y.z > 0.9, "slot2/ the cartridge's top edge points out of the front face")
	_ok(b.z.y < -0.9, "slot2/ with its label facing down")
	var back := ds.get_node("CartridgeSlot") as Node3D
	_ok(slot.position.z > 0.0 and back.position.z < 0.0,
		"slot2/ on the opposite edge from the DS card slot")

	# Nothing in it: a plain DS, on whatever core the player chose.
	_ok(ds.expansion_boot().is_empty(),
		"slot2/ an empty second slot leaves the launch recipe empty")

	# Gates. A GBA cartridge goes in the front slot and not the back one; a Game
	# Boy cartridge fits neither, because the DS never played one.
	var gba_cart := await _cart("gba", "/roms/gba/game.gba")
	gba_cart.save_id = "gbagame"
	var gb_cart := await _cart("gb", "/roms/gb/game.gb")
	var ds_cart := await _cart("nds", "/roms/nds/dsgame.nds")
	_ok(ds._accepts_slot2_media(gba_cart), "slot2/ takes a GBA cartridge")
	_ok(not ds._accepts_slot2_media(gb_cart), "slot2/ refuses a Game Boy cartridge")
	_ok(not ds._accepts_slot2_media(ds_cart), "slot2/ refuses a DS card")
	_ok(not ds.accepts_media(gba_cart), "slot2/ and the DS card slot refuses the GBA cartridge")

	slot.pick_up_object(gba_cart)
	await _wait(5)
	_ok(ds.get_slot2_cartridge() == gba_cart, "slot2/ a seated GBA cartridge is reported")
	_ok(ds.slot2_media_path() == "/roms/gba/game.gba",
		"slot2/ with its path")

	# The recipe: melonDS DS's `gba` subsystem, in the core's own order -- DS
	# card, GBA ROM, GBA save PATH -- and the pin on the core that publishes it.
	ds.restore_cartridge(ds_cart)
	await _wait(5)
	var boot := ds.expansion_boot()
	_ok(str(boot.get("core", "")) == "melondsds",
		"slot2/ a filled second slot pins melondsds, the core with the subsystem")
	var sub: Dictionary = boot.get("subsystem", {})
	_ok(str(sub.get("ident", "")) == "gba", "slot2/ and names the gba pairing")
	var paths := ds.expansion_launch().expansion_roms(sub, "melondsds")
	_ok(paths.size() == 3 and paths[0] == "/roms/nds/dsgame.nds",
		"slot2/ whose first entry is the DS card")
	_ok(paths.size() == 3 and paths[1] == "/roms/gba/game.gba",
		"slot2/ second the GBA ROM")
	var save := ds.slot2_save_path("melondsds")
	_ok(paths.size() == 3 and paths[2] == save and save.ends_with("gbagame.srm"),
		"slot2/ and third the GBA cartridge's own save, keyed off its save_id")
	# The two stems differ on purpose, so this can go red: keyed off the DS card
	# the path would read .../dsgame/gbagame.srm.
	_ok(save.get_base_dir().get_base_dir() == SramPaths.carts_root().path_join("gba")
			and SramPaths.game_stem(save.get_base_dir()) == "game"
			and not save.contains("dsgame"),
		"slot2/ under the GBA's own save dir for the GBA game, not the DS game's")
	# The core opens that path itself and refuses the load when it is missing,
	# so resolving the recipe is what brings the file into existence.
	_ok(FileAccess.file_exists(save), "slot2/ and the save file exists once resolved")
	# And an EMPTY file is refused as surely as a missing one (measured on
	# melondsds 2026-09-21), so it is seeded as erased memory. This ROM path does
	# not exist, so it takes the no-save-type size.
	var seeded := FileAccess.get_file_as_bytes(save)
	_ok(seeded.size() == 32768 and seeded[0] == 0xFF and seeded[32767] == 0xFF,
		"slot2/ a first-run save is erased memory, never an empty file")
	var kept := PackedByteArray([1, 2, 3, 4])
	var kf := FileAccess.open(save, FileAccess.WRITE)
	kf.store_buffer(kept)
	kf.close()
	ds.expansion_launch().expansion_roms(sub, "melondsds")
	_ok(FileAccess.get_file_as_bytes(save) == kept, "slot2/ a save already there is never re-seeded")
	var fake_rom := "user://slot2_savetype_probe.gba"
	for row: Array in [["FLASH1M_V103", 131072], ["FLASH_V126", 65536],
			["EEPROM_V124", 8192], ["SRAM_V113", 32768]]:
		var rf := FileAccess.open(fake_rom, FileAccess.WRITE)
		rf.store_buffer(PackedByteArray([0, 0xF, 0xF]))
		rf.store_buffer(str(row[0]).to_ascii_buffer())
		rf.close()
		_ok(Slot2Catalog.blank_gba_save(fake_rom).size() == int(row[1]),
			"slot2/ a cartridge naming %s gets a %d-byte save" % [row[0], row[1]])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fake_rom))
	_ok(ds.expansion_launch().apply_expansion_launch().has("subsystem")
			and ds.rom_path == "/roms/nds/dsgame.nds",
		"slot2/ the machine still boots from the DS card")
	if FileAccess.file_exists(save):
		DirAccess.remove_absolute(save)
		DirAccess.remove_absolute(save.get_base_dir())
		DirAccess.remove_absolute(save.get_base_dir().get_base_dir())

	# Pulling the GBA cartridge: the pairing comes up short, the plain load is
	# taken, and the pin is gone with it.
	slot.drop_object()
	await _wait(5)
	_ok(ds.get_slot2_cartridge() == null, "slot2/ pulling the cartridge empties the slot")
	_ok(ds.expansion_launch().expansion_roms(sub, "melondsds").size() < 3,
		"slot2/ and the pairing comes up short, so the plain load is taken")
	_ok(ds.expansion_boot().is_empty(), "slot2/ with no core pinned any more")

	# Restore path, which a save and a remote peer both use.
	ds.restore_slot2_cartridge(gba_cart)
	await _wait(5)
	_ok(ds.get_slot2_cartridge() == gba_cart, "slot2/ restore_slot2_cartridge seats it again")
	ds.net_release_slot2_cartridge()
	await _wait(5)
	_ok(ds.get_slot2_cartridge() == null, "slot2/ and net_release_slot2_cartridge lets it go")

	await _clear()


# ── markets/ — a mod's shell with another market's molding ────────────────────

## A unit sold in two moldings (the Super Game Boy: the North American shell and
## the Super Famicom one, in Japan and Europe): a mod's shell carries the other as
## a variant of its row. A unit of that variant wears it, at its own size, seated
## by its own tongue; every other wears the shell's own. What the unit is stays.
func _group_markets() -> void:
	var id := "super_game_boy"
	var owner := "t.markets"
	var plain: Dictionary = ExpansionCatalog.row(id).duplicate(true)
	# Any two of the game's models will do, at sizes that are neither's own.
	var model := ExpansionCatalog.shell_of("ereader_usa")
	var other := ExpansionCatalog.shell_of("sega_32x")
	var us := Vector3(0.13, 0.12, 0.022)
	var jp := Vector3(0.12, 0.125, 0.025)
	var tongue := Vector3(0.0, -0.02, -0.003)
	_ok(not model.is_empty() and not other.is_empty() and model != other,
		"markets/ two shells to dress the unit in")
	_ok(not ExpansionCatalog.register_mod_shell(id, {"shell": model, "size": us,
		"variants": {"jpn": {"shell": "res://nope.glb"}}}, owner).is_empty(),
		"markets/ a market's shell that is not there is refused")
	_ok(not ExpansionCatalog.register_mod_shell(id, {"shell": model, "size": us,
		"variants": {"jpn": {"media": "gb"}}}, owner).is_empty(),
		"markets/ and a market cannot say what the unit is")
	_ok(not ExpansionCatalog.register_mod_shell(id, {"shell": model, "size": us,
		"variants": {"j@n": {"size": jp}}}, owner).is_empty(),
		"markets/ nor be named with the mark that joins it to the unit")
	_ok(not ExpansionCatalog.register_mod_shell(id, {"shell": model, "size": us,
		"variants": [jp]}, owner).is_empty(), "markets/ nor be anything but a dictionary")
	_ok(ExpansionCatalog.row(id) == plain, "markets/ none of which dressed the unit")

	var err := ExpansionCatalog.register_mod_shell(id, {"shell": model, "size": us,
		"variants": {"jpn": {"shell": other, "size": jp, "connector": tongue}}}, owner)
	_ok(err.is_empty(), "markets/ a shell may carry another market's molding %s" % err)
	var key := ExpansionCatalog.shell_key(id, "jpn")
	_ok(key == id + ExpansionCatalog.VARIANT_MARK + "jpn", "markets/ a unit of that market reads its own")
	_ok(ExpansionCatalog.shell_key(id, "") == id and ExpansionCatalog.shell_key(id, "usa") == id,
		"markets/ any other the shell's")
	_ok(ExpansionCatalog.shell_key("super_game_boy_2", "jpn") == "super_game_boy_2",
		"markets/ and a unit whose shell has no such market its own")
	_ok(ExpansionCatalog.shell_of(key) == other and ExpansionCatalog.size_of(key) == jp
		and ExpansionCatalog.connector_of(key) == tongue and ExpansionCatalog.shell_lods_of(key).is_empty(),
		"markets/ the market's molding at its size, by its tongue, at one level")
	_ok(ExpansionCatalog.shell_of(id) == model and ExpansionCatalog.size_of(id) == us
		and ExpansionCatalog.connector_of(id) == plain.get("connector"),
		"markets/ the shell's own at its size, by the game's tongue")
	_ok(ExpansionCatalog.host_of(key) == ExpansionCatalog.host_of(id)
		and ExpansionCatalog.media_of(key) == ExpansionCatalog.media_of(id)
		and ExpansionCatalog.label_of(key) == ExpansionCatalog.label_of(id), "markets/ still the same unit")
	_ok(ExpansionCatalog.shell_owner_of(key) == owner, "markets/ whose it is")

	# A dump that IS the unit is the unit of its own market (the spawn and its tile).
	var dumps := "user://expansion_tests_markets"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dumps))
	var dump_of := func(name: String) -> String:
		var path := dumps.path_join(name)
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_buffer(PackedByteArray([0, 0, 0, 0]))
		f.close()
		return path
	var jp_dump: String = dump_of.call("Super Game Boy (Japan).sfc")
	var us_dump: String = dump_of.call("Super Game Boy (USA).sfc")
	_eq(ExpansionCatalog.variant_for_rom(id, jp_dump), "jpn", "markets/ a Japanese dump is the Japanese unit")
	_eq(ExpansionCatalog.variant_for_rom(id, us_dump), "",
		"markets/ one of a market the shell has no molding for wears the shell as it comes")
	_eq(ExpansionCatalog.variant_for_rom("super_game_boy_2", jp_dump), "",
		"markets/ and a unit with no market moldings has none to give")
	_eq(ExpansionCatalog.variant_for_rom(id, ""), "", "markets/ nor does a unit spawned with no dump")
	for path: String in [jp_dump, us_dump]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dumps))

	# In the room: given its market before it enters, as a held row and a load do.
	var japan := await _unit(id, "jpn")
	var america := await _unit(id)
	var shell := japan.get_node_or_null("Shell") as Node3D
	_ok(japan.size() == jp and shell != null and shell.scene_file_path == other,
		"markets/ the Japanese unit wears its molding at its size")
	_ok(america.size() == us and (america.get_node("Shell") as Node3D).scene_file_path == model,
		"markets/ and the other the shell's own at its")
	var seat := japan.get_node_or_null("CartridgeConnector") as Node3D
	_ok(seat != null and seat.position.is_equal_approx(tongue), "markets/ seated by its own tongue")
	var sfc := await _console("snes")
	var slot := sfc._cartridge_slot as XRToolsSnapZone
	_ok(slot != null and slot.snap_filter.call(japan) and slot.snap_filter.call(america),
		"markets/ and either goes in the console's slot")
	await _clear()

	ExpansionCatalog.drop_mod(owner)
	_ok(ExpansionCatalog.row(id) == plain and ExpansionCatalog.row(key) == plain
		and ExpansionCatalog.shell_key(id, "jpn") == id, "markets/ withdrawn, the unit is exactly what it was")


# ── lead/ — units on their own cord (MOUNT_LEAD) ──────────────────────────────


## The Commodore 64's Datasette and 1541 stand free and join the computer by their
## cords' plugs: seated in the console's socket of their connector they are its
## units, as a docked unit is; pulled out, they are not. Each bay takes only its
## medium, and the machine boots the cartridge in its own port, else the disk in
## the 1541, else the tape.
func _group_lead() -> void:
	_ok(ExpansionCatalog.mount_of("c64_datasette") == ExpansionCatalog.MOUNT_LEAD
			and ExpansionCatalog.mount_of("c1541") == ExpansionCatalog.MOUNT_LEAD,
		"lead/the Datasette and the 1541 stand on their own cords")
	_ok(Array(ExpansionCatalog.lead_connectors_for_host("c64")) == ["cbm_serial", "cbm_cassette"],
		"lead/a C64 grows a serial and a cassette socket", str(ExpansionCatalog.lead_connectors_for_host("c64")))
	_ok(_spawn_card_has("c64", "c64_datasette") and _spawn_card_has("c64", "c1541"),
		"lead/both are offered on the C64's card")
	_ok(ExpansionCatalog.lead_connectors_for_host("nes").is_empty(), "lead/a console with none grows none")
	# The VIC-20 takes the same two units on the same plugs: rows of its own (a unit row
	# has one host), its tape in the Datasette and its disk in the 1541.
	_ok(Array(ExpansionCatalog.ids_for_host("vic20")) == ["vic20_1541", "vic20_datasette"]
			and ExpansionCatalog.mount_of("vic20_datasette") == ExpansionCatalog.MOUNT_LEAD,
		"lead/the VIC-20 has its own 1541 and Datasette on cords", str(ExpansionCatalog.ids_for_host("vic20")))
	_ok(Array(ExpansionCatalog.lead_connectors_for_host("vic20")) == ["cbm_serial", "cbm_cassette"],
		"lead/a VIC-20 grows a serial and a cassette socket", str(ExpansionCatalog.lead_connectors_for_host("vic20")))
	_ok(_spawn_card_has("vic20", "vic20_datasette") and _spawn_card_has("vic20", "vic20_1541"),
		"lead/both are offered on the VIC-20's card")
	_ok(not ExpansionCatalog.boot_for("vic20", ["vic20_1541"]).is_empty()
			and not ExpansionCatalog.boot_for("vic20", ["vic20_datasette"]).is_empty()
			and not ExpansionCatalog.boot_for("vic20", ["vic20_datasette", "vic20_1541"]).is_empty(),
		"lead/the VIC-20 boots with either unit or both")
	# The C128 takes its 1571 and 1581, the 64's 1541 and the Datasette on the same plugs
	# (rows of its own); the 1581's disk is the 3.5-inch one.
	var c128_units := ["c128_1571", "c128_1581", "c128_1541", "c128_datasette"]
	_ok(Array(ExpansionCatalog.ids_for_host("commodore_c128")) == c128_units,
		"lead/the C128 has a 1571, a 1581, a 1541 and a Datasette on cords", str(ExpansionCatalog.ids_for_host("commodore_c128")))
	_ok(Array(ExpansionCatalog.lead_connectors_for_host("commodore_c128")) == ["cbm_serial", "cbm_cassette"],
		"lead/a C128 grows a serial and a cassette socket", str(ExpansionCatalog.lead_connectors_for_host("commodore_c128")))
	var c128_carded := true
	var c128_boots := true
	for id: String in c128_units:
		c128_carded = c128_carded and _spawn_card_has("commodore_c128", id)
		c128_boots = c128_boots and not ExpansionCatalog.boot_for("commodore_c128", [id]).is_empty()
		if id != "c128_datasette":
			c128_boots = c128_boots and ExpansionCatalog.boot_for("commodore_c128", [id, "c128_datasette"]).get("roms", []) \
				== ["host", "expansion_media:" + id, "expansion_media:c128_datasette"]
	_ok(c128_carded, "lead/all four are offered on the C128's card")
	_ok(c128_boots, "lead/the C128 boots its cartridge, else the drive's disk, else the tape")
	_ok(ExpansionCatalog.field_of("c128_1581", "media_kinds") == [MediaForm.KIND_FLOPPY]
			and ExpansionCatalog.field_of("c128_1571", "media_kinds") == [MediaForm.KIND_FLOPPY_525]
			and MediaForm.EXTENSIONS["commodore_c128"]["d81"] == MediaForm.KIND_FLOPPY
			and MediaForm.EXTENSIONS["commodore_c128"]["d71"] == MediaForm.KIND_FLOPPY_525,
		"lead/the 1581 takes the 3.5-inch disk (.d81), the 1571 the 5.25-inch (.d64, .d71)")
	var c128_hold := true
	for id: String in c128_units:
		c128_hold = c128_hold and ExpansionCatalog.field_of(id, "unit_drive") == true \
			and ExpansionCatalog.field_of(id, "swap_live") == true
	_ok(c128_hold, "lead/each holds its media whatever boots, and takes a change while the machine runs")
	# What does not boot stays in its unit's drive, through a disk-control slot of
	# its own (c64_units_probe runs it with VICE); every other unit keeps the old way.
	_ok(ExpansionCatalog.field_of("c1541", "unit_drive") == true
			and ExpansionCatalog.field_of("c64_datasette", "unit_drive") == true
			and ExpansionCatalog.field_of("c64_datasette", "swap_live") == true
			and ExpansionCatalog.field_of("sega_cd", "unit_drive") == false,
		"lead/the 1541 and the Datasette hold their media whatever boots; a Sega CD does not")
	# The Amiga: the 1010 drive on DISK DRIVE (both machines) and the A1000's keyboard on KYBD;
	# the A501 and A520 go into sockets of the A500's own (amiga_tests seats them).
	_ok(Array(ExpansionCatalog.ids_for_host("amiga")) == ["amiga_1010", "amiga_a501", "amiga_a520", "amiga_vga_adapter", "amiga1000_keyboard"]
			and Array(ExpansionCatalog.lead_connectors_for_host("amiga")) == ["amiga_disk_plug", "amiga1000_keyboard_plug"]
			and Array(ExpansionCatalog.unit_sockets_for_host("amiga")) == ["amiga_trapdoor", "amiga_rgb"],
		"lead/the Amiga has the 1010 and the A1000 keyboard on cords, the A501 and A520 in its own sockets",
		str(ExpansionCatalog.ids_for_host("amiga")))
	_ok(ExpansionCatalog.field_of("amiga_1010", "unit_drive") == false and ExpansionCatalog.field_of("amiga_1010", "swap_live") == false
			and ExpansionCatalog.field_of("amiga_1010", "media_kinds") == [MediaForm.KIND_FLOPPY]
			and ExpansionCatalog.boot_for("amiga", ["amiga_1010"]).get("drive_list", false) == true
			and ExpansionCatalog.boot_for("amiga", ["amiga_a501"]).is_empty(),
		"lead/the 1010's disk reaches PUAE in the boot's drive list (DF1), not a disk-control slot; the A501 changes no boot")

	var c64 := await _console("c64")
	var serial := c64.lead_socket("cbm_serial")
	var cassette := c64.lead_socket("cbm_cassette")
	_ok(serial != null and cassette != null and serial.connector == "cbm_serial"
			and cassette.connector == "cbm_cassette",
		"lead/the console's two lead sockets, each of its connector")
	if serial == null or cassette == null:
		await _clear()
		return
	# The 64's own model (the wedge) puts them at its SerialAnchor and CassetteAnchor,
	# in the back panel's openings, facing out of it.
	var model := c64.get_model()
	var at := c64.global_transform.affine_inverse() * serial.global_position
	var anchors_ok := true
	for pair: Array in [[serial, "SerialAnchor"], [cassette, "CassetteAnchor"]]:
		var anchor := model.get_node_or_null(str(pair[1])) as Node3D if model != null else null
		anchors_ok = anchors_ok and anchor != null \
				and (pair[0] as Node3D).global_position.distance_to(anchor.global_position) < 0.0005 \
				and (pair[0] as Node3D).global_basis.z.dot(-c64.global_basis.z) > 0.99
	_ok(anchors_ok and at.z < 0.0, "lead/the model places them on the back panel, facing out of it", str(at))
	var tape_deck := await _unit("c64_datasette")
	var drive := await _unit("c1541")
	# Beside the computer, within their cords' reach of its back.
	tape_deck.global_position = c64.global_position + Vector3(-0.3, 0.0, -0.3)
	drive.global_position = c64.global_position + Vector3(0.35, 0.0, -0.35)
	await _wait(5)
	tape_deck.get_lead().park_plug()
	drive.get_lead().park_plug()
	await _wait(5)
	var deck_lead := tape_deck.get_lead()
	var drive_lead := drive.get_lead()
	_ok(deck_lead != null and drive_lead != null and deck_lead.is_inside_tree()
			and deck_lead.plug.connector == "cbm_cassette" and drive_lead.plug.connector == "cbm_serial",
		"lead/each wears a cord ending in its own plug")
	_ok(tape_deck.get_host() == null and drive.get_host() == null, "lead/loose, neither is joined")
	_ok(not drive_lead.plug.is_in_group(cassette.snap_require)
			and not deck_lead.plug.is_in_group(serial.snap_require),
		"lead/the 1541's DIN does not fit the cassette edge")

	# Joined by the plug, parted by pulling it.
	serial.pick_up_object(drive_lead.plug)
	await _wait(5)
	_ok(drive.get_host() == c64 and c64.expansion_ids().has("c1541"),
		"lead/the 1541's plug in the serial port joins it to the C64")
	_ok(not drive.has_method("get_socket") or drive.get_socket() == null,
		"lead/with no socket or foot of its own")
	serial.drop_object()
	await _wait(5)
	_ok(drive.get_host() == null and not c64.expansion_ids().has("c1541"),
		"lead/pulled out, it is parted from the C64")
	c64.restore_expansion(drive)
	c64.restore_expansion(tape_deck)
	await _wait(5)
	_ok(drive.get_host() == c64 and tape_deck.get_host() == c64,
		"lead/restore_expansion plugs each cord into its socket", str(c64.expansion_ids()))

	# The kinds each bay takes.
	var tape := await _cart("c64", "/roms/c64/Game.tap", "Game")
	var disk := await _cart("c64", "/roms/c64/Game.d64", "Game")
	var cart := await _cart("c64", "/roms/c64/Game.crt", "Game")
	_ok(tape_deck._accepts_media(tape) and not tape_deck._accepts_media(disk)
			and not tape_deck._accepts_media(cart),
		"lead/the Datasette takes a tape and refuses a disk and a cartridge")
	_ok(drive._accepts_media(disk) and not drive._accepts_media(tape),
		"lead/the 1541 takes a disk and refuses a tape")

	# Boot order: cartridge, else disk, else tape.
	tape_deck.restore_media_in_slot(tape)
	drive.restore_media_in_slot(disk)
	await _wait(5)
	var spec := c64.expansion_boot()
	_ok(not spec.is_empty() and str(spec.get("core", "")).is_empty(),
		"lead/the C64 with both units has a recipe, on its own core")
	_ok(c64.expansion_launch().expansion_roms(spec)[0] == "/roms/c64/Game.d64",
		"lead/no cartridge: the disk in the 1541 boots", str(c64.expansion_launch().expansion_roms(spec)))
	# An extension older than the scripts (the Quest's .so without AttachUnitImage):
	# a unit's medium is left for the next power-on, said once, and nothing is called.
	_ok(RetroSystem.can_attach_unit_images(), "lead/this build's extension binds AttachUnitImage")
	var stale_was: PackedStringArray = RetroSystem._stale_libretro.duplicate()
	var warned_was: bool = RetroSystem._unit_images_warned
	RetroSystem._stale_libretro.append("AttachUnitImage")
	RetroSystem._unit_images_warned = false
	c64._unit_drive_slots.clear()
	c64._attach_unit_image(tape_deck, "/roms/c64/Game.tap")
	c64._attach_unit_drives()
	_ok(not RetroSystem.can_attach_unit_images() and RetroSystem._unit_images_warned
			and c64._unit_drive_slots.is_empty(),
		"lead/without AttachUnitImage the units' media wait for the next power-on, no call made",
		str(c64._unit_drive_slots))
	RetroSystem._stale_libretro = stale_was
	RetroSystem._unit_images_warned = warned_was
	var slot := c64.get_node("CartridgeSlot") as XRToolsSnapZone
	slot.pick_up_object(cart)
	await _wait(20)
	_ok(c64.expansion_launch().expansion_roms(c64.expansion_boot())[0] == "/roms/c64/Game.crt",
		"lead/a cartridge in the computer boots first")
	slot.drop_object()
	await _wait(5)
	serial.drop_object()
	await _wait(5)
	_ok(c64.expansion_launch().expansion_roms(c64.expansion_boot()) == ["/roms/c64/Game.tap"],
		"lead/the 1541 unplugged: the tape boots",
		str(c64.expansion_launch().expansion_roms(c64.expansion_boot())))
	# The lever turned shut behind the disk.
	_ok(drive.lever_closed(), "lead/the 1541's door lever turned shut behind the disk")
	# The VIC-20's drive's door slides down shut instead of turning (lever_closed_move).
	var vdrive := await _unit("vic20_1541")
	var door := vdrive.get("_lever") as Node3D
	var door_at: Vector3 = door.position if door != null else Vector3.ZERO
	vdrive.call("_turn_lever", true)
	await _wait(20)
	_ok(door != null and vdrive.lever_closed() and (door.position - door_at).is_equal_approx(Vector3(0.0, -0.0027, 0.0))
			and door.basis.is_equal_approx(vdrive.get("_lever_rest")),
		"lead/the VIC-20 drive's door slides 2.7 mm down shut, unturned", str(door.position - door_at) if door != null else "no door")
	vdrive.call("_turn_lever", false)
	await _wait(20)
	_ok(door != null and door.position.is_equal_approx(door_at), "lead/and back up when the disk leaves")
	# A door of two parts (lever_parts): a flap swinging on its own axis closes and opens with the lever.
	var flap := Node3D.new()
	flap.name = "FlapProbe"
	vdrive.add_child(flap)
	(vdrive.get("_lever_parts") as Array).append([flap, flap.basis, flap.position,
		{"node": "FlapProbe", "axis": Vector3.RIGHT, "closed_deg": -27.0, "closed_move": Vector3(0.0, 0.001, 0.0)}])
	vdrive.call("_turn_lever", true)
	await _wait(20)
	_ok(is_equal_approx(rad_to_deg(flap.basis.get_euler().x), -27.0) and flap.position.is_equal_approx(Vector3(0.0, 0.001, 0.0)),
		"lead/a door's second part turns and moves shut with the lever", str(flap.basis.get_euler()) + " " + str(flap.position))
	vdrive.call("_turn_lever", false)
	await _wait(20)
	_ok(flap.basis.is_equal_approx(Basis.IDENTITY) and flap.position.is_zero_approx(), "lead/and opens with it")

	# A shell that draws its door shut (lever_drawn_shut) starts open, and shuts to the drawn pose.
	ExpansionCatalog._mod_shells["vic20_1541"] = {"owner": "test.shut", "fields": {"lever_drawn_shut": true}, "variants": {}}
	var shut := await _unit("vic20_1541")
	var shut_door := shut.get("_lever") as Node3D
	_ok(shut_door != null and (shut_door.position - door_at).is_equal_approx(Vector3(0.0, 0.0027, 0.0)),
		"lead/a shell drawn shut starts with its door open", str(shut_door.position - door_at) if shut_door != null else "no door")
	shut.call("_turn_lever", true)
	await _wait(20)
	_ok(shut_door != null and shut_door.position.is_equal_approx(door_at), "lead/and shuts to the drawn pose")
	ExpansionCatalog.drop_mod("test.shut")

	# Saved and put back: the plug's socket on the unit's entry, not the console's list.
	var persistence := ScenePersistence.new()
	var ids := {c64: 1, tape_deck: 2, drive: 3}
	var fields: Dictionary = persistence._expansion_fields(tape_deck, ids)
	_ok(fields.has("unit_lead") and str((fields["unit_lead"] as Dictionary).get("port", "")) == "CbmCassetteLeadSocket",
		"lead/the Datasette's entry records its plug's socket", str(fields.get("unit_lead", {})))
	var dfields: Dictionary = persistence._expansion_fields(drive, ids)
	_ok(dfields.has("unit_lead") and str((dfields["unit_lead"] as Dictionary).get("port", "")).is_empty(),
		"lead/and the unplugged 1541's, none")
	await _clear()


# ── serial/ — the serial-bus drives' cable: a plug at both ends ─────────────────

func _group_serial() -> void:
	for id: String in ["c1541", "c128_1541", "c128_1571", "c128_1581", "vic20_1541"]:
		_ok(ExpansionCatalog.lead_sockets_of(id).size() == 2,
			"serial/%s's cord is a cable, two SERIAL sockets of its own" % id, str(ExpansionCatalog.lead_sockets_of(id)))
	for id: String in ["c64_datasette", "c128_datasette", "vic20_datasette", "amiga_1010"]:
		_ok(ExpansionCatalog.lead_sockets_of(id).is_empty(), "serial/%s's cord stays hardwired" % id)

	var c64 := await _console("c64")
	var serial := c64.lead_socket("cbm_serial")
	var drive := await _unit("c1541")
	var deck := await _unit("c64_datasette")
	drive.global_position = c64.global_position + Vector3(0.35, 0.0, -0.35)
	deck.global_position = c64.global_position + Vector3(-0.3, 0.0, -0.3)
	await _wait(8)
	var lead := drive.get_lead()
	var own := drive.own_lead_sockets()
	_ok(own.size() == 2 and own[0].name == &"Serial1LeadSocket" and own[1].name == &"Serial2LeadSocket"
			and own[0].connector == "cbm_serial" and own[0].own_cord,
		"serial/the 1541 has its two SERIAL sockets", str(own.map(func(p: Node) -> String: return p.name)))
	if serial == null or lead == null or own.size() != 2:
		await _clear()
		return
	# Each socket where the body draws it: on the shell's empty, its mouth facing out of the back.
	var anchor := drive.find_child("Serial2Anchor", true, false) as Node3D
	_ok(anchor != null and own[1].global_position.distance_to(anchor.global_position) < 0.0005
			and own[1].global_basis.z.dot(-drive.global_basis.z) > 0.99,
		"serial/its sockets stand on Serial1/2Anchor, facing out of the back")
	_ok(lead.detachable() and lead.unit_plug != null and lead.unit_plug.connector == "cbm_serial"
			and lead.rope.start_node == lead.unit_plug and lead.rope.end_node == lead.plug,
		"serial/the cord is a cable: a DIN plug at each end, the rope plug to plug")
	_ok(lead.unit_plug.seated_port() == own[0], "serial/a new drive comes with its cable's end in its first SERIAL")
	_ok(deck.get_lead().unit_plug == null and deck.own_lead_sockets().is_empty(),
		"serial/the Datasette's cord still grows out of it, one plug")
	_ok(drive.get_host() == null, "serial/one end in the drive alone joins nothing")

	serial.pick_up_object(lead.plug)
	await _wait(5)
	_ok(drive.get_host() == c64, "serial/the other end in the computer's SERIAL joins it")
	own[0].drop_object()
	await _wait(5)
	_ok(drive.get_host() == null and lead.plug.seated_port() == serial,
		"serial/its end pulled out of the drive parts it, the computer end still in")
	own[1].pick_up_object(lead.unit_plug)
	await _wait(5)
	_ok(drive.get_host() == c64, "serial/into the drive's second SERIAL, joined again")
	serial.drop_object()
	await _wait(5)
	_ok(drive.get_host() == null, "serial/the computer end pulled, parted")
	# Either end is either end: the unit's plug in the computer, the other in the drive.
	own[1].drop_object()
	await _wait(3)
	serial.pick_up_object(lead.unit_plug)
	own[0].pick_up_object(lead.plug)
	await _wait(5)
	_ok(drive.get_host() == c64, "serial/the cable turned round joins as well")
	serial.drop_object()
	own[0].drop_object()
	await _wait(5)
	# A drive's socket takes its own cable, not another drive's (the chain is not wired).
	var drive2 := await _unit("c1541")
	drive2.global_position = c64.global_position + Vector3(0.8, 0.0, -0.35)
	await _wait(8)
	var other := drive2.get_lead()
	_ok(not own[1]._takes_plug(other.plug) and not own[1]._takes_plug(other.unit_plug)
			and own[1]._takes_plug(lead.plug),
		"serial/a drive's socket takes its own cable's ends and no other drive's")

	# On the wire: the unit names its plugs, and a peer's seat goes through the unit.
	var seats := drive.seating()
	_ok(seats.size() == 2 and int(seats[0]["end"]) == UnitLead.END_PLUG and int(seats[1]["end"]) == UnitLead.END_UNIT,
		"serial/the unit reports both ends' seats (MainsSync's shape)", str(seats))
	drive.net_seat_plug(UnitLead.END_UNIT, 0, drive, "Serial2LeadSocket")
	drive.net_seat_plug(UnitLead.END_PLUG, 0, c64, String(serial.name))
	await _wait(5)
	_ok(lead.unit_plug.seated_port() == own[1] and drive.get_host() == c64,
		"serial/a peer's seats (EV_RCA_PLUG) land in the same sockets and join it")
	drive.net_release_plug(UnitLead.END_UNIT, 0)
	await _wait(5)
	_ok(drive.get_host() == null and lead.unit_plug.seated_port() == null,
		"serial/a peer's pull of the drive end (EV_RCA_UNPLUG) parts it")
	own[1].pick_up_object(lead.unit_plug)
	await _wait(5)

	# Saved: both ends.
	var persistence := ScenePersistence.new()
	var ids := {c64: 1, drive: 3}
	var fields: Dictionary = persistence._expansion_fields(drive, ids)
	var rec: Dictionary = fields.get("unit_lead", {})
	var end_rec: Dictionary = rec.get("unit_end", {})
	_ok(str(rec.get("port", "")) == "CbmSerialLeadSocket" and rec.get("device") == 1
			and str(end_rec.get("port", "")) == "Serial2LeadSocket" and end_rec.get("device") == 3,
		"serial/the save records both ends' sockets", str(rec))
	_ok(ScenePersistence._entry_validation_error({"type": "expansion", "position": [0, 0, 0], "rotation": [0, 0, 0],
			"unit_lead": {"unit_end": {"port": 4}}}, {}).contains("unit_end"),
		"serial/a broken unit_end is refused by the validator")

	# A save from before the cable came off: `unit_lead` with no `unit_end`. Both ends out,
	# then the old record: the far end in the computer and the drive end back in Serial1.
	serial.drop_object()
	own[1].drop_object()
	await _wait(5)
	lead.restore_record({"position": [0, 1, 0], "rotation": [0, 0, 0], "device": c64, "port": "CbmSerialLeadSocket"})
	await _wait(8)
	_ok(lead.plug.seated_port() == serial and lead.unit_plug.seated_port() == own[0] and drive.get_host() == c64,
		"serial/an old save loads with the cable seated at both ends, joined")
	# And a new record with the drive end loose keeps it loose.
	lead.restore_record({"position": [0, 1, 0], "rotation": [0, 0, 0], "device": c64, "port": "CbmSerialLeadSocket",
		"unit_end": {"position": [0.5, 1.0, 0.0], "rotation": [0, 0, 0], "device": null, "port": ""}})
	await _wait(8)
	_ok(lead.unit_plug.seated_port() == null and drive.get_host() == null,
		"serial/a saved loose drive end stays loose, the drive not joined")
	await _clear()
	await _serial_a1000_keyboard()


## The Amiga 1000 keyboard's coiled cord comes off at both ends too: a 4P4C at each, the
## keyboard's own jack (latch slot down) and the computer's KYBD.
func _serial_a1000_keyboard() -> void:
	_ok(ExpansionCatalog.lead_sockets_of("amiga1000_keyboard") == ["KeyboardJackAnchor"],
		"serial/the A1000 keyboard's cord is a cable, its own jack for one end")
	var amiga := SYSTEM_SCENE.instantiate() as RetroSystem
	amiga.systemid = "amiga"
	amiga.model_id = "amiga1000_desktop"
	amiga.position = Vector3(_spawned.size() * 2.0, 1, 0)
	amiga.freeze = true
	add_child(amiga)
	amiga.add_to_group("spawned")
	_spawned.append(amiga)
	await _wait(30)
	var kb := await _unit("amiga1000_keyboard")
	kb.global_position = amiga.global_position + Vector3(0.0, 0.0, 0.45)
	await _wait(8)
	var lead := kb.get_lead()
	var own := kb.own_lead_sockets()
	_ok(lead != null and lead.detachable() and own.size() == 1 and own[0].name == &"KeyboardJackLeadSocket",
		"serial/the keyboard has its jack, the cord a plug at each end")
	if lead == null or own.size() != 1:
		await _clear()
		return
	_ok(own[0].global_basis.y.dot(-kb.global_basis.y) > 0.99 and own[0].global_basis.z.dot(-kb.global_basis.z) > 0.99,
		"serial/the jack faces out of the back with its latch side down", str(own[0].global_basis))
	var anchor := kb.find_child("KeyboardJackAnchor", true, false) as Node3D
	_ok(anchor != null and own[0].global_position.distance_to(anchor.global_position) < 0.0005,
		"serial/on KeyboardJackAnchor")
	_ok(lead.unit_plug.seated_port() == own[0], "serial/a new keyboard comes with its cord in its jack")
	var kybd := amiga.lead_socket("amiga1000_keyboard_plug")
	_ok(kybd != null, "serial/the Amiga grows its KYBD socket")
	if kybd == null:
		await _clear()
		return
	kybd.pick_up_object(lead.plug)
	await _wait(5)
	_ok(kb.get_host() == amiga, "serial/the cord's other end in KYBD joins the keyboard")
	own[0].drop_object()
	await _wait(5)
	_ok(kb.get_host() == null, "serial/its end out of the keyboard's jack parts it")
	lead.restore_record({"position": [0, 1, 0], "rotation": [0, 0, 0], "device": amiga, "port": String(kybd.name)})
	await _wait(8)
	_ok(lead.unit_plug.seated_port() == own[0] and kb.get_host() == amiga,
		"serial/an old save (no unit_end) loads the keyboard with its cord in at both ends")
	await _clear()


# ── body/ — the Commodore units' built bodies (UnitBody) ──────────────────────


## A unit's mesh `mi`'s bounds in the unit's frame, from its vertices (a turned part's
## own box turned would be loose).
func _box_in(unit: Node3D, mi: MeshInstance3D) -> AABB:
	var xf := unit.global_transform.affine_inverse() * mi.global_transform
	var box := AABB()
	var first := true
	for i in mi.mesh.get_surface_count():
		for v: Vector3 in mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			var p := xf * v
			box = AABB(p, Vector3.ZERO) if first else box.expand(p)
			first = false
	return box


## With no mod's shell, each Commodore unit wears its built body: the real unit's shape at
## its row's size, with the empties its slot, door, lid, cord and lamp are placed by.
func _group_body() -> void:
	var parts := {
		"c64_datasette": ["Body", "EjectButton", "LidPivot/Lid", "CassetteAnchor", "CableAnchor"],
		"vic20_datasette": ["Body", "EjectButton", "LidPivot/Lid", "CassetteAnchor", "CableAnchor"],
		"c1541": ["Body", "LeverPivot/Lever", "ActivityLED", "DiskAnchor", "Serial1Anchor", "PowerInletAnchor"],
		"vic20_1541": ["Body", "LeverPivot/Lever", "FlapPivot/Flap", "ActivityLED", "DiskAnchor", "Serial1Anchor",
			"PowerInletAnchor"],
		"c128_1571": ["Body", "LeverPivot/Lever", "DriveLED", "PowerLED", "DiskAnchor", "Serial1Anchor", "Serial2Anchor",
			"PowerInletAnchor", "PowerSwitchPivot/PowerSwitch"],
		"c128_1581": ["Body", "EjectPivot/EjectButton", "DriveLED", "PowerLED", "DiskAnchor", "SerialAnchor",
			"InterfaceAnchor", "PowerAnchor", "PowerSwitchPivot/PowerSwitch", "DeviceSwitch1Pivot/DeviceSwitch1"],
		"c128_1541": ["Body", "LeverPivot/Lever", "ActivityLED", "DiskAnchor", "Serial1Anchor", "PowerInletAnchor"],
		"c128_datasette": ["Body", "EjectButton", "LidPivot/Lid", "CassetteAnchor", "CableAnchor"],
		"amiga_1010": ["Body", "Rear", "EjectPivot/EjectButton", "BusyLED", "DiskFlapPivot", "DiskAnchor",
			"PassThroughAnchor", "CordExit"],
		"amiga_a501": ["Body", "ConnectorAnchor"],
		"amiga_a520": ["Body", "Jacks", "SwitchPivot/Switch", "RGBAnchor", "AudioInAnchor", "VideoOutAnchor", "RFOutAnchor"],
		"amiga_vga_adapter": ["Adapter", "VgaAnchor"],
	}
	# The A501 is a tray, a lid and a receptacle: a plain box is all of it.
	var fewest := {"amiga_a501": 100}
	for id: String in parts:
		var kind := str(ExpansionCatalog.field_of(id, "body"))
		var tris := UnitBody.triangle_count(kind)
		_ok(tris >= int(fewest.get(id, 300)) and tris <= 3000, "body/%s's body (%s) is cheap: %d triangles" % [id, kind, tris])
		var unit := await _unit(id)
		var shell := unit.get_node_or_null("Shell") as Node3D
		_ok(shell != null and shell.scene_file_path.is_empty() and unit.get("_shell") == shell,
			"body/%s wears its built body as its shell" % id)
		if shell == null:
			continue
		var missing: Array = []
		for path: String in parts[id]:
			if shell.get_node_or_null(path) == null:
				missing.append(path)
		_ok(missing.is_empty(), "body/%s has its parts and empties" % id, str(missing))
		_ok(not (unit.get_node("NameLabel") as Node3D).visible and not (unit.get_node("Body") as Node3D).visible,
			"body/%s: no gray box and no name written on it" % id)
		var s := unit.size()
		var ab := AABB()
		var first := true
		var surfaces := 0
		for n in shell.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var b := _box_in(unit, mi)
			ab = b if first else ab.merge(b)
			first = false
			surfaces += mi.mesh.get_surface_count()
		_ok(absf(ab.size.x - s.x) < 0.001 and absf(ab.position.y + s.y * 0.5) < 0.0005 and ab.end.y < s.y * 0.5 + 0.0035
				and ab.position.z > -s.z * 0.5 - 0.012 and ab.end.z < s.z * 0.5 + 0.0145,
			"body/%s is the row's size (%s), only its knobs and sockets standing off it" % [id, str(s)], str(ab))
		_ok(surfaces <= 16, "body/%s draws in few surfaces" % id, str(surfaces))
	await _clear()

	# The 1541's lever: along the top of the slot open, a quarter turn down across it shut.
	var drive := await _unit("c1541")
	var lever := drive.get("_lever") as Node3D
	var lever_mesh := drive.get_node("Shell/LeverPivot/Lever") as MeshInstance3D
	var anchor := drive.get_node("Shell/DiskAnchor") as Node3D
	var disk_y := (drive.global_transform.affine_inverse() * anchor.global_transform).origin.y
	var open_box := _box_in(drive, lever_mesh)
	_ok(lever != null and lever.name == "LeverPivot" and open_box.position.y > disk_y + 0.002,
		"body/the 1541's lever lies above the slot open", str(open_box))
	drive.call("_turn_lever", true)
	await _wait(20)
	var shut_box := _box_in(drive, lever_mesh)
	_ok(drive.lever_closed() and shut_box.position.y < disk_y - 0.02 and shut_box.end.y > disk_y,
		"body/and turned shut it hangs down across the slot", str(shut_box))
	await _clear()

	# The 1571's lever turns as the 1541's; the 1581 has none, its EJECT button the press.
	var d71 := await _unit("c128_1571")
	var lever71 := d71.get_node("Shell/LeverPivot/Lever") as MeshInstance3D
	var seat71 := (d71.global_transform.affine_inverse() * (d71.get_node("Shell/DiskAnchor") as Node3D).global_transform).origin.y
	_ok(_box_in(d71, lever71).position.y > seat71 + 0.002, "body/the 1571's lever lies above the slot open")
	d71.call("_turn_lever", true)
	await _wait(20)
	var shut71 := _box_in(d71, lever71)
	_ok(d71.lever_closed() and shut71.position.y < seat71 - 0.02 and shut71.end.y > seat71,
		"body/and turned shut it hangs down across the slot", str(shut71))
	var d81 := await _unit("c128_1581")
	_ok(d81.get("_lever") == null and d81.get_node_or_null("Shell/LeverPivot") == null
			and d81.get_node_or_null("Shell/EjectPivot/EjectButton") != null,
		"body/the 1581 has no lever, an EJECT button under its slot")
	await _clear()

	# The VIC-1541's door: open, a disk slides in under the bar and over the flap, from the
	# front to its seat; shut, the bar is down across its path and the flap upright.
	var vdrive := await _unit("vic20_1541")
	var bar := vdrive.get_node("Shell/LeverPivot/Lever") as MeshInstance3D
	var flap := vdrive.get_node("Shell/FlapPivot/Flap") as MeshInstance3D
	var seat := vdrive.global_transform.affine_inverse() * (vdrive.get_node("Shell/DiskAnchor") as Node3D).global_transform
	var vs := vdrive.size()
	const DISK := 0.1333
	const THICK := 0.0019
	var path := AABB(Vector3(seat.origin.x - DISK * 0.5, seat.origin.y - THICK * 0.5, seat.origin.z - DISK * 0.5),
		Vector3(DISK, THICK, vs.z * 0.5 + 0.01 - (seat.origin.z - DISK * 0.5)))
	_ok(not path.intersects(_box_in(vdrive, bar)) and not path.intersects(_box_in(vdrive, flap)),
		"body/the VIC-1541's door open: a disk passes it, front to seat",
		"path %s bar %s flap %s" % [path, _box_in(vdrive, bar), _box_in(vdrive, flap)])
	var flap_pivot := vdrive.get_node("Shell/FlapPivot") as Node3D
	var flap_rest := flap_pivot.basis
	vdrive.call("_turn_lever", true)
	await _wait(20)
	var bar_shut := _box_in(vdrive, bar)
	var flap_shut := _box_in(vdrive, flap)
	_ok(bar_shut.position.y < seat.origin.y - THICK * 0.5 and bar_shut.end.y > seat.origin.y + THICK * 0.5,
		"body/shut, its bar is down across the disk's path", str(bar_shut))
	_ok(flap_pivot.basis.is_equal_approx(flap_rest * Basis(Vector3.RIGHT, deg_to_rad(-32.0))) and flap_shut.size.z < 0.005
			and flap_shut.size.y > 0.018,
		"body/and its flap swung 32 degrees up to stand upright", str(flap_shut))
	await _clear()

	# A mod's shell replaces the body.
	var owner := "t.body"
	var model := ExpansionCatalog.shell_of("ereader_usa")
	_eq(ExpansionCatalog.register_mod_shell("c1541", {"shell": model, "size": Vector3(0.2, 0.097, 0.374)}, owner), "",
		"body/a mod dresses the 1541")
	var dressed := await _unit("c1541")
	var worn := dressed.get_node_or_null("Shell") as Node3D
	_ok(worn != null and not worn.scene_file_path.is_empty() and worn.get_node_or_null("DiskAnchor") == null,
		"body/and it wears the mod's shell, not the built body", str(worn.scene_file_path) if worn != null else "none")
	ExpansionCatalog.drop_mod(owner)
	await _clear()
