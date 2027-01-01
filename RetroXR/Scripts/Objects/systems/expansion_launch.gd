## ExpansionLaunch — what a stacked expansion hands the core at boot.
##
## The six functions that turn an expansion stack into a launch: which ROMs the
## unit contributes, which of them the console should boot from, the subsystem
## call for an adapter that takes two cartridges, and the warning when a sidecar
## file the row promised is not on disk.
##
## Split from the expansion HARDWARE, which stays on RetroSystem. That half
## parents sockets to the console, reads its global_position and touches
## fourteen of its private names — moving it would need thirteen new accessors
## and leave a helper reaching back on every line, which is not a boundary. This
## half reaches three, so it is one.
##
## Held like MemoryCardController and SaveStateController: a child node built in
## RetroSystem._init with a `_host` back-reference.
class_name ExpansionLaunch
extends Node

var _host: RetroSystem = null

## True while the console's rom_path holds a path the STACK chose rather than
## its own cartridge. Only such a path may be taken back out when the stack
## stops offering one. Moved here with the launch half: nothing else reads it.
var _stack_set_rom_path := false

## The drive list this power-on handed the core (write_drive_list), or "" when it booted
## a single disk. A live disk change in the computer's own drive asks it
## (drive_list_swap): the stock PUAE's replace call on a list crashes.
var drive_list := ""

## True when this power-on's drive row (`drive_list`) booted the COMPUTER's own disk as
## the core's image 0 (DF0:), with or without a list: then a unit drive's disk is image
## `drive_index` (the 1010's DF1:), and a core with a drive per index
## (ForcedCoreOptions.per_drive_disk_control) can take it live
## (RetroSystem._swap_drive_unit_live). False when the unit's own disk booted as DF0:
## (the computer's drive empty), or nothing booted.
var own_disk_first := false

## What an MSX's plan (MsxMachine) says of this power-on. `launch_refusal`: {} to start, or
## {title, description, log}, which RetroSystem.power_on shows in place of its own verdict.
## `launch_notices`: said once it has started. `msx_disks_live`: whether a disk changed now
## reaches the core (SystemTray.request_disk_op); it does only when the run began with a drive.
var launch_refusal: Dictionary = {}
var launch_notices: Array[Dictionary] = []
var msx_disks_live := false
## The plan the machine runs on: what it was started as, whatever is changed in the room since.
var _msx_running: Dictionary = {}


func setup(host: RetroSystem) -> void:
	_host = host


## The launch recipe for the machine as assembled, or {} when this combination
## has none -- which is the ordinary state of a bare console.
func expansion_boot() -> Dictionary:
	var spec := ExpansionCatalog.boot_for(_host.systemid, _host.expansion_ids())
	# A console's own second slot, for the one console that has one. Only while
	# something is in it: the recipe pins a core, and an empty Slot-2 is a plain
	# DS that keeps the player's own choice.
	if spec.is_empty() and _host.get_slot2_cartridge() != null:
		spec = Slot2Catalog.boot_for(_host.systemid)
	# A cartridge that is itself hardware only one core emulates: the Game Boy
	# Camera, whose picture mGBA alone takes and which Gambatte will not load at
	# all. Only while it is in the slot, for the Slot-2 reason.
	if spec.is_empty():
		spec = GbCameraShell.boot_for(_host.systemid, host_media_path())
	if spec.is_empty():
		return spec
	# A row that pins its core only while the console's own slot is filled drops
	# that core for a lone disk, so the machine resolves one the way a bare
	# console does -- the player's own pick, or the manager's default. Every
	# other row keeps its core whether or not a cartridge is in the console.
	if spec.get("core_only_with_host", false) and host_media_path().is_empty():
		spec = spec.duplicate()
		spec.erase("core")
		return spec
	# A cartridge the unit passes straight through (a Genesis game in a 32X) is the
	# console's own game, and boots on the console's own core: on the hardware the
	# 32X sits idle under it.
	if _passed_through():
		spec = spec.duplicate()
		spec.erase("core")
		return spec
	# `core` is a desktop core_name, and the buildbot does not publish every core
	# under one name on every platform -- mupen64plus_next is plain on Windows and
	# only _gles2/_gles3 on Android. A row naming one of those carries an
	# `android` override, read here the way CoreRecommendations reads its own:
	# without it a Quest resolved to a core that cannot be installed there, and
	# the machine reported the core missing when it was asked to start.
	var resolved := ExpansionCatalog.core_of(spec, OS.get_name() == "Android")
	if resolved != str(spec.get("core", "")):
		spec = spec.duplicate()
		spec["core"] = resolved
	return spec


## True when a unit's bay holds media it only passes through to the console --
## ExpansionCatalog.passes_of -- such as a Genesis cartridge in a 32X.
func _passed_through() -> bool:
	for unit in _host.get_expansions():
		var m := unit.get_media()
		if m != null and "systemid" in m \
				and ExpansionCatalog.passes_of(unit.expansion_id).has(str(m.get("systemid"))):
			return true
	return false


## What is in the CONSOLE's own slot -- read from the cartridge, not from
## _host.rom_path, which the launch path overwrites with whatever the stack boots
## from. Asking twice must give the same answer.
func host_media_path() -> String:
	if is_instance_valid(_host.get_snapped_cartridge()) \
			and "rom_path" in _host.get_snapped_cartridge():
		return str(_host.get_snapped_cartridge().get("rom_path"))
	return ""


## The paths the recipe names, in its order, skipping any bay that is empty. An
## empty result means the stack has nothing to run, which is the ordinary state
## of a drive with no disk in it and not a fault.
##
## The core is handed the FIRST survivor and no more: every combination in the
## catalog loads through a plain retro_load_game with one path, because that is
## what the cores themselves do. The rest of the list is not dead -- it is what
## makes "cartridge if there is one, otherwise the disk" fall out of an ordered
## list rather than a special case.
## Public because expansion_tests asserts against it directly - 23 call sites.
## An underscore would promise the name may change freely, and a suite that
## names it is a caller that cannot.
func expansion_roms(spec: Dictionary, core := "") -> Array[String]:
	var out: Array[String] = []
	for token: String in spec.get("roms", []):
		var path := ""
		if token == "host":
			path = host_media_path()
		elif token == "slot2":
			path = _host.slot2_media_path()
		elif token == "slot2_save":
			# melonDS DS opens this path itself and refuses the load when it is
			# not there, so the file is made to exist before the call. Keyed off
			# the core, which the recipe pins; a caller that knows it says so.
			path = _ensure_slot2_save(core if not core.is_empty()
				else str(expansion_boot().get("core", "")))
		else:
			# Three ways to name a unit's content, because the BS-X cartridge has
			# two of them: the shell moulded into the cartridge and the pack in
			# its bay. The plain form prefers the bay and falls back to the shell,
			# which is what makes an empty BS-X cart still bootable. The two
			# explicit forms do NOT fall back -- a subsystem pairing needs the
			# halves kept apart, and a fallback there would hand the core the
			# shell twice whenever the bay stood empty.
			var kind := "expansion"
			var id := ""
			# No prefix here may be a literal prefix of another, or the order of
			# this list silently starts deciding which one matches.
			# "expansion_media_b:" and "expansion_media:" diverge at the
			# sixteenth character -- "_" against ":" -- so neither contains the
			# other. The longer is listed first regardless, as the house rule for
			# whoever adds the next one.
			for prefix in ["expansion_media_b:", "expansion_rom:",
					"expansion_media:", "expansion:"]:
				if token.begins_with(prefix):
					kind = prefix.trim_suffix(":")
					id = token.substr(prefix.length())
					break
			for unit in _host.get_expansions():
				if unit.expansion_id != id:
					continue
				match kind:
					"expansion_rom":
						path = unit.rom_path
						if path.is_empty():
							path = ExpansionCatalog.firmware_rom_path(id)
					"expansion_media":
						path = unit.drive_media_path()
					# The second cartridge of a unit that takes two. No fallback,
					# for the same reason the first has none: a pairing needs its
					# halves kept apart, and a unit with only one bay filled must
					# come up SHORT so the count check sends it to the plain load.
					"expansion_media_b":
						path = unit.get_loaded_media_path(1)
					_:
						path = unit.get_loaded_media_path()
						if path.is_empty():
							path = unit.rom_path
							if path.is_empty():
								path = ExpansionCatalog.firmware_rom_path(id)
				# A broadcast that cannot start from its dump alone is handed to
				# the core as a PATCHED COPY, never as the player's file. With no
				# patch beside it this is the same path back again.
				path = BsPatch.resolved_path(path)
				# A Spectrum cartridge's bare ROM goes to Fuse as a snapshot made from it.
				if ExpansionCatalog.media_of(id) == ZxCartridge.SYSTEMID:
					path = ZxCartridge.resolved_path(path)
				# Two of a kind on a daisy chain (`lead_chain`): the nearest with a medium.
				if not path.is_empty() or not ExpansionCatalog.chains(id):
					break
		if not path.is_empty():
			out.append(path)
	return out


## The Voice speaks from recordings; with none installed it plays its game in silence, which is said.
func _note_silent_voice() -> void:
	if _host.voice_slide() < 0.0:
		return
	var folder := FirmwareRequirements.destination("o2em", "voice")
	for file in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray():
		if file.get_extension().to_lower() == "wav":
			return
	launch_notices.append({"title": "The Voice has nothing to say",
		"description": "Its speech samples (E480.WAV and on) go in the o2em system folder, in \"voice\"."})


## A DSi without its own system files runs as a DS (RetroSystemModelDSi), which is said.
func _note_dsi_as_ds() -> void:
	if _host.get_model() is RetroSystemModelDSi and not RetroSystemModelDSi.missing_files().is_empty():
		launch_notices.append({"title": "Running as a Nintendo DS",
			"description": "DSi mode needs %s.\nAdd it in OPTIONS > Cores > BIOS / Extras." % RetroSystemModelDSi.missing_files()[0]})


## The units in this stack whose firmware is not installed, as BiosBoot rows for
## the power-on verdict, which refuses with "BIOS required" naming the first.
##
## Every unit is offered in the spawn menu whether or not its file is there, so
## this is where a missing one is finally said out loud. A Sega CD, Super Game
## Boy or ROM cartridge without its file would otherwise start into a black
## screen or a game short of its other half.
##
## None when the console's OWN cartridge is what boots: a Mega Drive game played
## on a Mega Drive standing on a Sega CD never touches the drive's BIOS. Only the
## Sega CD's recipe names `host`, so for every other unit the stack is the boot.
func missing_firmware(spec: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for unit in _host.get_expansions():
		var miss := ExpansionCatalog.missing_row(unit.expansion_id)
		if not miss.is_empty():
			out.append(miss)
	if out.is_empty():
		return out
	for token: String in spec.get("roms", []):
		# Resolved one token at a time to find which one boots. Asked only now,
		# with something missing, since "slot2_save" creates a file: no unit
		# naming firmware shares a recipe with it.
		if expansion_roms({"roms": [token]}).is_empty():
			continue
		if token == "host":
			print("[Expansion] %s boots its own cartridge; %s not needed"
				% [_host.systemid, str(out[0]["path"])])
			out.clear()
		break
	return out


## Say so when a disk is in the drive and the core is about to ignore it.
##
## mupen64plus_next attaches a 64DD disk to a cartridge only when the disk sits
## beside the cartridge named after it, which is a convention no arrangement of
## objects in a room can satisfy. The cartridge boots and looks completely
## correct; the only tell is a missing line on the title screen. Better to say
## it out loud than to let it pass for working.
func warn_missing_sidecar(spec: Dictionary) -> void:
	var sidecar := str(spec.get("sidecar", ""))
	if sidecar.is_empty() or host_media_path().is_empty():
		return
	var disk := ""
	for unit in _host.get_expansions():
		var p := unit.get_media_path()
		if not p.is_empty():
			disk = p
			break
	if disk.is_empty():
		return
	var expected := host_media_path() + sidecar
	if FileAccess.file_exists(expected):
		return
	push_warning("[RetroSystem] %s can only read a disk named %s from the cartridge's own folder; %s will be IGNORED and the cartridge will boot without the drive attached (see ExpansionCatalog)"
		% [str(spec.get("core", "")), expected.get_file(), disk.get_file()])


## Point _host.rom_path at whatever the ASSEMBLED machine boots from, and return the
## recipe so power_on can also ask about the sidecar and the pinned options.
##
## _host.rom_path itself, rather than a second field carried alongside it: everything
## downstream of here -- the power-on verdict, the content resolver, the SRAM
## path, the achievements claim, the netplay hash -- reads that one field, and a
## second source of truth would have to be threaded through all of them. The
## console's own cartridge is not lost by this; it is still in the slot, which is
## what host_media_path asks, and the field is recomputed from scratch on the
## next power-on.
func apply_expansion_launch() -> Dictionary:
	var spec := expansion_boot()
	var roms := expansion_roms(spec) if not spec.is_empty() else ([] as Array[String])
	drive_list = ""
	own_disk_first = false
	launch_refusal = {}
	launch_notices.clear()
	_note_silent_voice()
	_note_dsi_as_ds()
	msx_disks_live = false
	if is_msx():
		_apply_msx()
		return spec
	if is_cpc():
		_apply_cpc()
		return spec

	if roms.is_empty():
		# Nothing to boot from the stack: either it has been unbolted, or every
		# bay in it is empty, which is the ordinary state of a drive with no disk
		# in it. Either way the last disk this machine saw is not in it any more,
		# and only what WE put in _host.rom_path may be taken back out -- a cartridge
		# in the console's own slot is not ours to clear.
		if _stack_set_rom_path:
			_host.rom_path = host_media_path()
			_stack_set_rom_path = false
		return spec

	_host.rom_path = roms[0]
	own_disk_first = spec.get("drive_list", false) and roms[0] == host_media_path()
	# A row whose units are DRIVES of the machine's own (the Amiga's 1010 on DISK DRIVE)
	# hands the core every disk at once: a drive list, its first line DF0:, its second
	# DF1: (write_drive_list).
	if spec.get("drive_list", false) and roms.size() >= 2:
		var listed := write_drive_list(roms)
		if not listed.is_empty():
			_host.rom_path = listed
			drive_list = listed
	_stack_set_rom_path = true
	var core := str(spec.get("core", ""))
	print("[Expansion] %s boots %s on %s" % [str(_host.systemid), roms[0].get_file(),
		core if not core.is_empty() else "the console's core"])
	# genesis_plus_gx says nothing when lock-on does not happen (a missing
	# sk2chip.bin plays the top game alone), so say which way it was asked.
	var lock := ForcedCoreOptions.sonic_knuckles_lock_on(core, str(_host.systemid),
		roms[0], _host.get_expansions().map(func(u: RetroExpansion) -> String: return u.expansion_id))
	if not lock.is_empty() and _host.get_expansions().any(
			func(u: RetroExpansion) -> bool: return u.expansion_id == "sonic_knuckles"):
		print("[Expansion] Sonic & Knuckles lock-on %s (top slot %s)" % [
			lock["genesis_plus_gx_lock_on"],
			"empty: S&K alone" if lock["genesis_plus_gx_lock_on"] == "disabled" else roms[0].get_file()])
	# The FM Sound Unit is a core option and nothing else: say which way it went, since
	# genesis_plus_gx reads it here, at load, and not again until the next power-on.
	var fm := ForcedCoreOptions.fm_sound_unit(core, str(_host.systemid),
		_host.get_expansions().map(func(u: RetroExpansion) -> String: return u.expansion_id))
	if not fm.is_empty():
		var key: String = fm.keys()[0]
		print("[Expansion] FM Sound Unit: %s %s for this power-on (read at load)" % [key, fm[key]])
	return spec


# ── the Amstrad CPC (CpcMachine) ─────────────────────────────────────────────

## The plan the machine runs on; whether the core is already what it is to stay; what is in its drive
## and its recorder as far as the core knows; and every image its list has been given.
var _cpc_running: Dictionary = {}
var cpc_settled := false
var _cpc_in := {CpcMachine.DRIVE: "", CpcMachine.RECORDER: ""}
var _cpc_images: Dictionary = {}
var _cpc_start := 0
## A cassette left alone at the start, for the disc: not taken for one put in since.
var _cpc_passed_over := ""


## Whether this is an Amstrad CPC on cap32 (`core` when the caller has it).
func is_cpc(core := "") -> bool:
	return _host.systemid == CpcMachine.SYSTEM \
		and (core if not core.is_empty() else _host.resolve_core_name()) == CpcMachine.CORE


## What is in the machine, for CpcMachine.plan. A disc in the machine's own slot (one put in
## rom_path with no object, or an old save's) stands in for the drive too.
func cpc_facts() -> Dictionary:
	var facts := {"blank": CpcMachine.blank_path()}
	var own := _msx_own_path()
	if not own.is_empty():
		match own.get_extension().to_lower():
			"cdt":
				facts["tape"] = own
			"dsk", "m3u":
				facts["interface"] = true
				facts["disc"] = own
			_:
				facts["other"] = own
	for unit in _host.get_expansions():
		if unit.expansion_id == "amstrad_ddi1_interface":
			facts["interface"] = true
		elif ExpansionCatalog.media_kinds_of(unit.expansion_id).has(MediaForm.KIND_FLOPPY_3):
			var medium := unit.drive_media_path()
			facts["drive_dark"] = medium.is_empty() and not unit.get_loaded_media_path().is_empty()
			# A snapshot comes on a disc.
			var kept := medium.get_extension().to_lower() in ["dsk", "m3u", ""]
			facts["disc" if kept else "other"] = medium
	return facts


func cpc_plan() -> Dictionary:
	if _host.is_powered_on and not _cpc_running.is_empty():
		return _cpc_running
	return CpcMachine.plan(cpc_facts())


func _apply_cpc() -> void:
	if not _unpack_media(CpcMachine.CORE, CpcMachine.SYSTEM):
		return
	var own := _msx_own_path()
	_cpc_running = CpcMachine.plan(cpc_facts())
	cpc_settled = false
	_cpc_start += 1
	_cpc_images.clear()
	_cpc_passed_over = str(cpc_facts().get("tape", "")) if str(_cpc_running["tape"]).is_empty() else ""
	_cpc_in = {CpcMachine.DRIVE: "", CpcMachine.RECORDER: ""}
	var content := str(_cpc_running["content"])
	if content == CpcMachine.blank_path() and CpcMachine.write_blank().is_empty():
		launch_refusal = {"title": "The disc drive cannot be set up",
			"description": "A file could not be written in the temp folder.",
			"log": "no blank disc at %s" % content}
		return
	launch_notices.assign(_cpc_running["notices"])
	_host.rom_path = content
	_stack_set_rom_path = content != own
	print("[CPC] %s: a %s%s with %s" % [_host.name, _cpc_running["model"],
		" and its disc interface" if _cpc_running["drive"] else "",
		content.get_file() if not str(_cpc_running["disc"]).is_empty() else "nothing in the drive"])


## The rest of the start, once the core is up: turned into the machine it is to be, and its media in.
func settle_cpc() -> void:
	if not is_cpc() or not _host.is_powered_on:
		return
	var start := _cpc_start
	var lib := _host.get_libretro_node()
	while not _host.disc_tray().has_disk_control or int(lib.call("GetFrameCount")) < 2:
		await get_tree().process_frame
		if start != _cpc_start or not _host.is_powered_on or not is_instance_valid(lib):
			return
	cpc_settled = true
	if _cpc_running["model"] != _cpc_running["start_model"]:
		_host.set_core_option("cap32_model", str(_cpc_running["model"]))
	if _cpc_running["drive"]:
		# Named to the core as the drive's, so that it can be taken out as the drive's.
		_cpc_insert(CpcMachine.DRIVE, CpcMachine.image_of(str(_cpc_running["content"])))
	sync_cpc()


## The core's drive and recorder made what the room's are: called when a medium went in or came out.
func sync_cpc() -> void:
	if not cpc_settled or not _host.is_powered_on or not str(cpc_facts().get("other", "")).is_empty():
		return
	var facts := cpc_facts()
	var want := {CpcMachine.DRIVE: CpcMachine.image_of(str(facts.get("disc", ""))),
		CpcMachine.RECORDER: str(facts.get("tape", ""))}
	if want[CpcMachine.RECORDER] == _cpc_passed_over:
		want[CpcMachine.RECORDER] = ""
	else:
		_cpc_passed_over = ""
	if not _cpc_running["drive"]:
		if not str(want[CpcMachine.DRIVE]).is_empty():
			print("[CPC] %s: a disc in while running, and this run has no disc interface" % _host.name)
			_host.machine_toast().show_notice(_host.display_name_for_toast(), "A disc is in the drive",
				"Switch the computer off and on again for it to be read.", AchievementToast.ACCENT_WAITING)
		want[CpcMachine.DRIVE] = ""
	for unit: String in want:
		var path := str(want[unit])
		if path != _cpc_in[unit]:
			_cpc_insert(unit, path)


func _cpc_insert(unit: String, path: String) -> void:
	if not RetroSystem.can_attach_unit_images():
		return
	if not path.is_empty() and not _cpc_images.has(path) and _cpc_images.size() >= CpcMachine.MAX_IMAGES:
		print("[CPC] %s: %s not put in: the core has been given %d images" % [_host.name, path.get_file(), _cpc_images.size()])
		_host.machine_toast().show_notice(_host.display_name_for_toast(), "That is a lot of discs and tapes",
			"Switch the computer off and on again for %s to be read." % path.get_file(), AchievementToast.ACCENT_WAITING)
		return
	_cpc_in[unit] = path
	# With the drive just emptied the core's list stands open, and to open it on the tape it would first
	# shut it there: the tape goes in once more, and is typed for. It stays in instead, unseen.
	if path.is_empty() and unit == CpcMachine.RECORDER and _host.disc_tray().disc_ejected:
		return
	if not path.is_empty():
		_cpc_images[path] = true
	print("[CPC] %s: %s, %s" % [_host.name, "drive" if unit == CpcMachine.DRIVE else "recorder",
		path.get_file() if not path.is_empty() else "empty"])
	_host.disc_tray().attach_cpc_image(unit, path)


# ── the PC-9801 (Pc98Machine) ─────────────────────────────────────────────────

## Whether this is a PC-9801 on np2kai (`core` when the caller has it).
func is_pc98(core := "") -> bool:
	return _host.systemid == Pc98Machine.SYSTEM \
		and (core if not core.is_empty() else _host.resolve_core_name()) == Pc98Machine.CORE


# ── the MSX (MsxMachine) ──────────────────────────────────────────────────────

## Whether this is an MSX on blueMSX (`core` when the caller has it).
func is_msx(core := "") -> bool:
	return _host.systemid == MsxMachine.SYSTEM \
		and (core if not core.is_empty() else _host.resolve_core_name()) == MsxMachine.CORE


## What is in the machine, for MsxMachine.plan. A disk or a tape in the machine's own slot is
## the PC Tower's: it stands in for the drive and the recorder too.
func msx_facts() -> Dictionary:
	var facts := {"sys_dir": CoreDownloadManager.default_system_dir(MsxMachine.CORE),
		"slot2": _host.slot2_media_path(), "generation": _host.msx_generation,
		"no_disk": MsxMachine.no_disk_list_path()}
	_msx_own_medium(facts, _msx_own_path())
	for unit in _host.get_expansions():
		var kinds := ExpansionCatalog.media_kinds_of(unit.expansion_id)
		if Slot2Catalog.takes_unit(_host.systemid, unit.expansion_id):
			facts["drive"] = true
		elif kinds.has(MediaForm.KIND_FLOPPY):
			facts["drive"] = true
			facts["disk"] = unit.drive_media_path()
			facts["drive_dark"] = str(facts["disk"]).is_empty() and not unit.get_loaded_media_path().is_empty()
		elif kinds.has(MediaForm.KIND_TAPE):
			facts["tape"] = unit.drive_media_path()
	return facts


## What is in the machine's own slot, or was put in rom_path with no object (never by us).
func _msx_own_path() -> String:
	var own := host_media_path()
	if own.is_empty() and not _stack_set_rom_path and not BiosBoot.is_empty_media(_host.rom_path):
		own = _host.rom_path
	return own


static func _msx_own_medium(facts: Dictionary, path: String) -> void:
	if path.is_empty():
		return
	match MediaForm.kind_for(MsxMachine.SYSTEM, path):
		MediaForm.KIND_TAPE:
			facts["tape"] = path
		MediaForm.KIND_CART:
			facts["slot1"] = path
		_:
			facts["drive"] = true
			facts["disk"] = path


## The plan for the machine as it stands, or the one it is running on.
func msx_plan() -> Dictionary:
	if _host.is_powered_on and not _msx_running.is_empty():
		return _msx_running
	return MsxMachine.plan(msx_facts())


## Point the host at the plan's content, its profile written; or say why it may not start.
func _apply_msx() -> void:
	if not _unpack_media(MsxMachine.CORE, MsxMachine.SYSTEM):
		return
	var own := _msx_own_path()
	_take_msx_plan(MsxMachine.plan(msx_facts()))
	if not launch_refusal.is_empty():
		return
	_host.rom_path = str(_msx_running["content"])
	_stack_set_rom_path = _host.rom_path != own
	print("[MSX] %s: %s with %s%s" % [_host.name, _msx_running["machine"],
		_host.rom_path.get_file() if not _host.rom_path.is_empty() else "nothing in it",
		", and %s in the other slot" % str(_msx_running["additional"]).get_file()
			if not str(_msx_running["additional"]).is_empty() else ""])


func _take_msx_plan(planned: Dictionary) -> void:
	_msx_running = planned
	launch_refusal = planned["refusal"]
	if not launch_refusal.is_empty():
		return
	var empty_drive := str(planned["content"]) == MsxMachine.no_disk_list_path()
	if not MsxMachine.write_profile(CoreDownloadManager.default_system_dir(MsxMachine.CORE), planned) \
			or (empty_drive and not MsxMachine.write_no_disk_list()):
		launch_refusal = {"title": "The MSX cannot be set up",
			"description": "Its machine file could not be written in the system folder.",
			"log": "profile %s could not be written: the core would hang on it" % planned["machine"]}
		return
	launch_notices.assign(planned["notices"])
	msx_disks_live = bool(planned["disks_live"])
	_host.disc_tray().msx_drive_empty = msx_disks_live and empty_drive


## A session starts every machine from rom_path alone: the plan for that one file, its profile
## written. False when the machine must stay off.
func prepare_msx_session(core: String) -> bool:
	if not is_msx(core):
		return true
	var facts := {"sys_dir": CoreDownloadManager.default_system_dir(MsxMachine.CORE),
		"generation": _host.msx_generation, "no_disk": MsxMachine.no_disk_list_path()}
	_msx_own_medium(facts, _host.rom_path)
	_take_msx_plan(MsxMachine.plan(facts))
	if not launch_refusal.is_empty():
		push_error("[MSX] %s: not started: %s" % [_host.name, launch_refusal["log"]])
		return false
	return true


## Every medium that is still a .zip unpacked, and its object pointed at what came out: the core
## reads no archive, and RetroSystem._resolve_content sees only the one file it is handed.
func _unpack_media(core: String, systemid: String) -> bool:
	var media: Array[Node3D] = [_host.get_snapped_cartridge(), _host.get_slot2_cartridge()]
	for unit in _host.get_expansions():
		media.append(unit.get_media())
	for medium in media:
		if not is_instance_valid(medium) or not "rom_path" in medium:
			continue
		var path := str(medium.get("rom_path"))
		if path.get_extension().to_lower() != "zip":
			continue
		var got := RomCompat.resolve(path, core, systemid)
		if int(got["verdict"]) == RomCompat.Verdict.UNSUPPORTED:
			launch_refusal = {"title": "Cannot run this game", "description": str(got["message"]),
				"log": str(got["message"])}
			return false
		medium.set("rom_path", str(got["path"]))
	return true


## Where write_drive_list keeps its lists.
const DRIVE_LIST_DIR := "user://drive_lists"


## A drive list for a machine whose units are drives of its own (a BOOT row's
## `drive_list`): an .m3u, one disk a line, its own disk (`roms[0]`) first. PUAE puts
## each line of a list whose name carries "(MD)" in a drive of its own, DF0: to DF3:
## (libretro-uae core.c; ForcedCoreOptions.puae_machine also pins
## `puae_floppy_multidrive` on while a 1010 is cabled), so the A500's disk is DF0: and
## the 1010's DF1:, as on the machine. A disk that is itself a list (a multi-disk .m3u)
## cannot be nested in one: then "" and the machine boots its first disk alone, logged.
## Returns the list's absolute path, or "" when none was written.
static func write_drive_list(roms: Array[String]) -> String:
	for rom in roms:
		if rom.get_extension().to_lower() == "m3u":
			print("[Expansion] drive list not written: %s is a disk list itself (lists do not nest); DF0: alone" % rom.get_file())
			return ""
	if DirAccess.make_dir_recursive_absolute(DRIVE_LIST_DIR) != OK:
		push_warning("[Expansion] drive list: cannot make %s" % DRIVE_LIST_DIR)
		return ""
	var path := ProjectSettings.globalize_path("%s/%s (MD).m3u" % [DRIVE_LIST_DIR, roms[0].get_file().get_basename()])
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("[Expansion] drive list: cannot write %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return ""
	for rom in roms:
		f.store_line(ProjectSettings.globalize_path(rom))
	f.close()
	print("[Expansion] drive list %s: %s" % [path.get_file(), ", ".join(roms.map(
		func(r: String) -> String: return "DF%d: %s" % [roms.find(r), r.get_file()]))])
	return path


## What a disk put into the computer's own drive while the core runs from a drive list
## (`list`, write_drive_list) may do, for `disk`:
##   "close"  it is the list's first disk, the one DF0: already held: shut the core's drive
##            on it, nothing replaced;
##   "wait"   any other disk: the core's DF0: stays empty until the next power-on, which
##            writes a new list with it.
## The STOCK PUAE (libretro-uae, measured 2026-12-15 with DevTools/cores/amiga_core_probe
## --leg=swap) empties EVERY drive in its replace_image_index and then took the whole
## process down on a two-drive list; eject and insert alone are safe. Asked only of that
## core: RetroXR's build (ForcedCoreOptions.per_drive_disk_control) replaces DF0: alone,
## and SystemTray.hot_swap_in swaps live on it. "" when `list` is not a drive list.
static func drive_list_swap(list: String, disk: String) -> String:
	if list.is_empty() or not FileAccess.file_exists(list):
		return ""
	var f := FileAccess.open(list, FileAccess.READ)
	if f == null:
		return ""
	var first := f.get_line().strip_edges()
	f.close()
	return "close" if ProjectSettings.globalize_path(disk) == first else "wait"


## Hand the core every piece of the assembled machine at once, and say whether
## that happened.
##
## This is what a cartridge and its expansion disk actually need. The single-path
## load can only attach the two by filename convention -- the disk has to sit
## beside the cartridge, named after it -- which no arrangement of objects in a
## room can satisfy, so a stack that is plainly loaded boots as if the drive were
## empty. libretro's own answer is a subsystem: the core publishes what
## combinations it accepts and the frontend hands over the ordered set.
##
## Returns false whenever the ordinary load should be used instead: a combination
## with no subsystem, a core bridge too old to have the call, or a bay standing
## empty. An empty bay is the ordinary state of a drive with no disk in it, not a
## fault, and the machine should still start on whatever IS loaded.
##
## The order is the CORE's, not the preference order the rest of this file uses.
## For the 64DD the core declares its disk first and the cartridge second, which
## is the reverse of which one a lone machine would boot from.
func start_subsystem_content(dir: String, core: String, spec: Dictionary) -> bool:
	var sub: Dictionary = spec.get("subsystem", {})
	if sub.is_empty():
		return false
	var ident := str(sub.get("ident", ""))
	if ident.is_empty():
		return false
	if not _host.get_libretro_node().has_method("StartSubsystemContent"):
		return false
	var wanted: Array = sub.get("roms", [])
	var paths := expansion_roms(sub, core)
	if paths.size() != wanted.size():
		return false
	# One of the pair can be a WRITABLE medium rather than a read-only ROM: a
	# BS-X memory pack is flash, and the .bs handed over IS the flash, so what the
	# core writes has to go back to that same file. Named by index because only
	# the recipe knows which half of a pairing is the medium.
	var writable := int(sub.get("writable", -1))
	if writable >= 0 and writable < paths.size() and _host.get_libretro_node().has_method("SetPackPath"):
		_host.get_libretro_node().SetPackPath(paths[writable])
	# A second cartridge has a second battery, and the core keeps it in a region
	# of its own. Set before the load, because the bridge reads the file back
	# into the core as the content comes up.
	var slot_b := _host.slot_b_save_path(core)
	if not slot_b.is_empty() and _host.get_libretro_node().has_method("SetSramBPath"):
		_host.get_libretro_node().SetSramBPath(slot_b)
	print("[RetroSystem] subsystem load: %s %s <- %s" % [core, ident, str(paths)])
	_host.get_libretro_node().StartSubsystemContent(dir, core, _host.rom_path, ident, PackedStringArray(paths))
	return true


## The GBA cartridge's save file for this run, created empty when it does not
## exist yet. "" when no GBA cartridge is seated, so the pairing comes up short
## and the plain load is taken instead.
func _ensure_slot2_save(core: String) -> String:
	var path := _host.slot2_save_path(core)
	if path.is_empty():
		return ""
	# An EMPTY file is refused just like a missing one (measured): the core sizes
	# the cartridge's save memory from the file, so it is seeded blank at the size
	# the cartridge declares. A file that already holds a save is never touched.
	var existing := FileAccess.open(path, FileAccess.READ)
	var size := existing.get_length() if existing != null else 0
	if existing != null:
		existing.close()
	if size == 0:
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			push_warning("[RetroSystem] cannot create GBA save file %s (%s)"
				% [path, error_string(FileAccess.get_open_error())])
			return ""
		f.store_buffer(Slot2Catalog.blank_gba_save(_host.slot2_media_path()))
		f.close()
	return path
