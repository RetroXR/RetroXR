## ForcedCoreOptions — the core options a machine pins for a run.
##
## Some options are not preferences: they are what makes the hardware that
## hardware. A 64DD with its drive switched off has nothing to load a disk into;
## an N64 whose core defaults to "Expansion Pak installed" has 8 MB whether or
## not a player ever placed the pack. Each function here answers one such
## question, and every answer was MEASURED against the core rather than guessed
## — the comments say which probe and what it showed.
##
## Lifted out of RetroSystem, which had grown eight subsystems' vocabularies in
## one class. These decisions need no node: they are questions about a core and
## a machine's description, so they take that description as arguments and this
## file has no scene, no state and no side effects.
##
## RetroSystem.all_forced_options is still the entry point, and merges what the
## model demands on top of these. One place, so the .opt seam and the options
## panel can never disagree about which keys the player is allowed to move.
class_name ForcedCoreOptions
extends RefCounted


## Everything this machine pins for a run, in the order the layers apply.
static func all(core: String, systemid: String, rom_path: String,
		expansions: Array, card_family: String, seated_cards: Array[bool],
		media_path: String) -> Dictionary:
	var out: Dictionary = {}
	out.merge(removable_media(core, card_family, seated_cards), true)
	out.merge(disk_drive(core, systemid, expansions, media_path), true)
	out.merge(expansion_pak(core, expansions), true)
	out.merge(fm_sound_unit(core, systemid, expansions), true)
	out.merge(sonic_knuckles_lock_on(core, systemid, rom_path, expansions), true)
	out.merge(jaguar_memory_track(core, systemid, expansions), true)
	out.merge(saturn_cart(core, systemid, expansions), true)
	out.merge(ds_slot2(core, systemid, expansions), true)
	out.merge(saturn_mpeg_card(core, systemid, expansions), true)
	out.merge(bios_pinned(core, systemid, rom_path), true)
	out.merge(declared_frame_rate(core), true)
	out.merge(naomi2_frame_swap(core, systemid), true)
	out.merge(vmu_sound(core), true)
	out.merge(no_debug_break(core), true)
	out.merge(microphone_hotkey(core, systemid), true)
	out.merge(dolphin_console(core, systemid), true)
	out.merge(game_boy_model(core, systemid), true)
	out.merge(ethernet_adapter(core, systemid, expansions), true)
	out.merge(mod_platform(core, systemid), true)
	out.merge(paddle_input(core), true)
	out.merge(vita_touch(core), true)
	out.merge(dosbox_cpu_core(core), true)
	out.merge(dosbox_mouse(core, OS.has_feature("android")), true)
	out.merge(cdi_mouse(core), true)
	return out


## systemid -> {core, options: {key: value}, owner}: what a mod platform pins
## on the core it rides (ModApi.register_core_options).
static var _mod_options: Dictionary = {}


## "" on success, else why it was refused. Only a platform a mod put on a core
## may pin, and only on that core: a mod pinning a shipped machine's options
## would be changing hardware this file measured.
static func register_mod_options(systemid: String, options: Dictionary,
		owner_id: String = "") -> String:
	var core := CoreInfoDatabase.mod_core_of(systemid)
	if core.is_empty():
		return "%s is not on a core; register_core_system first" % systemid
	if _mod_options.has(systemid) \
			and str((_mod_options[systemid] as Dictionary)["owner"]) != owner_id:
		return "%s's core options are already pinned by mod '%s'" \
			% [systemid, (_mod_options[systemid] as Dictionary)["owner"]]
	var clean := {}
	for k: Variant in options:
		var key := str(k).strip_edges()
		if key.is_empty():
			return "an option key is empty"
		clean[key] = str(options[k])
	if clean.is_empty():
		return "no options given"
	_mod_options[systemid] = {"core": core, "options": clean, "owner": owner_id}
	return ""


## Every key a mod platform pins on this core, for the options panel to lock.
static func mod_pinned_keys(core: String) -> Dictionary:
	var out := {}
	for sid: String in _mod_options:
		var row: Dictionary = _mod_options[sid]
		if str(row["core"]) == core:
			for key: String in (row["options"] as Dictionary):
				out[key] = true
	return out


static func drop_mod(owner_id: String) -> void:
	for sid: String in _mod_options.keys():
		if str((_mod_options[sid] as Dictionary)["owner"]) == owner_id:
			_mod_options.erase(sid)


## A mod platform's own pins, last so its machine is what it says it is: the
## core's .opt is shared with the shipped machine it also runs, and whatever
## that machine's last run saved would otherwise carry over.
static func mod_platform(core: String, systemid: String) -> Dictionary:
	var row: Dictionary = _mod_options.get(systemid, {})
	if row.is_empty() or str(row["core"]) != core:
		return {}
	return (row["options"] as Dictionary).duplicate()


## A network adapter in the console: its socket is the frontend's link bus
## (EthernetBus), protocol "ethernet", so an Ethernet cable from it to a hub
## puts the console on a LAN. Both directions, for the Expansion Pak's reason:
## a console with no adapter has no network, whatever a previous run left in the
## option file.
##
## Dolphin's SP1 device: "15" is the Ethernet Link Cable (the fork's
## EXIDeviceType::EthernetLink), "255" nothing. Pinned on the Wii too, which
## shares the one dolphin.opt with the GameCube: a "15" left by a GameCube run
## would otherwise reach a Wii playing a GameCube disc. Read at boot.
##
## The PS2 fork's pcsx2_dev9_eth: "link" is the cable, "disabled" no adapter.
## "enabled" (Sockets, the host's network) is not a piece of hardware and is not
## offered by the room. Read when content loads.
##
## flycast: the Dreamcast's Broadband Adapter in its bay in place of the Modem
## Adapter. reicast_emulate_bba is the adapter instead of the modem, and our fork's
## reicast_bba_link makes its port the cable rather than flycast's Internet; both
## are read at load and both are pinned, on with the adapter and off without
## (docs/dev/ethernet-lan.md, "The Dreamcast").
static func ethernet_adapter(core: String, systemid: String, expansions: Array) -> Dictionary:
	if core.begins_with("flycast") and SystemIds.canonical(systemid) == "dreamcast":
		var on := "enabled" if expansions.has("dreamcast_broadband_adapter") else "disabled"
		return {"reicast_emulate_bba": on, "reicast_bba_link": on}
	if core.begins_with("dolphin") and (systemid == "gc" or systemid == "wii"):
		var bba := systemid == "gc" and expansions.has("gamecube_broadband_adapter")
		return {"dolphin_gc_sp1": "15" if bba else "255"}
	if core == "pcsx2" and systemid == "ps2":
		return {"pcsx2_dev9_eth": "link" if expansions.has("ps2_network_adapter") else "disabled"}
	return {}


## The highest link number the cores take (both forks offer 1 to 16).
const MAX_LINK_CONSOLES := 16


## Which console this is on a link, so cabled consoles never share an identity.
## `number` is LinkBusSweep.console_number: 1 to MAX_LINK_CONSOLES, distinct per
## machine of the system in the room, and the same on every netplay peer.
##
## The PS2 fork's pcsx2_link_console salts the i.LINK ID and sets the network
## adapter's MAC (00:04:1f:01:00:<n>). Read at content load.
##
## flycast's reicast_bba_link_mac (our fork) is the Broadband Adapter's MAC and
## address on the cable. Its default, "random", differs every run, which a
## netplay peer or a replay cannot reproduce, so it is always pinned. Read at load.
##
## Dolphin's dolphin_gc_sp1_link_address (our fork) is the GameCube Ethernet Link
## adapter's MAC, 00:09:bf:4c:00:0N, and takes only 1 to 8 besides its default
## "random", which is never left. The number WRAPS into 1-8 (9 is 1 again)
## rather than clamping, so up to eight GameCubes stay distinct and a ninth
## repeats the first instead of every one past eight sharing 8. Read at boot.
static func link_console(core: String, systemid: String, number: int) -> Dictionary:
	var n := str(clampi(number, 1, MAX_LINK_CONSOLES))
	if core.begins_with("pcsx2") and SystemIds.canonical(systemid) == "ps2":
		return {"pcsx2_link_console": n}
	if core.begins_with("flycast") and SystemIds.canonical(systemid) == "dreamcast":
		return {"reicast_bba_link_mac": n}
	if core.begins_with("dolphin") and SystemIds.canonical(systemid) == "gc":
		return {"dolphin_gc_sp1_link_address": str((maxi(number, 1) - 1) % MAX_DOLPHIN_LINK + 1)}
	return {}


## The highest address dolphin_gc_sp1_link_address takes.
const MAX_DOLPHIN_LINK := 8


## A light gun in a port. Current MAME reads a gun only when `mame_lightgun_mode` says so (its default,
## `none`, ignores a gun on the port: the cabinet's guns "did not work"), and it lists NO light-gun
## device among its controllers, so announcing one does nothing by itself. Pinned for the run while
## any port holds a gun; FinalBurn Neo lists a "Lightgun" device and needs nothing. Measured:
## arcade_load_probe --controllers on both cores.
##
## The older MAME cores name the same choice differently, and each defaults to the MOUSE for a game's
## X-Y input: with a gun that never moves a mouse, the crosshair sat in the middle and every shot went
## there (Quest 3, 2026-10-21; mame2003_plus is the Quest's arcade core). Option names read out of the
## cores' own binaries and then measured with `arcade_load_probe --options` on 2026-10-21: mame2003_plus
## `mame2003-plus_xy_device` (mouse|pointer|lightgun|disabled, default mouse), mame2010
## `mame_current_xy_type` (mouse|lightgun|none, default mouse), mame `mame_lightgun_mode` (none|lightgun|
## touchscreen, default none). mame2003 / mame2003_midway: see GUN_AS_POINTER (not measured with a game).
const LIGHTGUN_OPTION: Dictionary = {
	"mame": {"mame_lightgun_mode": "lightgun"},
	# Current MAME's other builds (the Quest's `mamearcade` is MAME 0.289 and registered the same 28
	# options as `mame` does here; the MESS build shares the source).
	"mamearcade": {"mame_lightgun_mode": "lightgun"},
	"mamemess": {"mame_lightgun_mode": "lightgun"},
	"mame2003_plus": {"mame2003-plus_xy_device": "lightgun"},
	"mame2010": {"mame_current_xy_type": "lightgun"},
	# MAME 2003 has no gun value at all: its X-Y device is mouse | pointer | disabled. The gun is
	# read as a POINTER, which LightGun feeds alongside its own state (gun_feeds_pointer).
	"mame2003": {"mame2003_mouse_device": "pointer"},
	"mame2003_midway": {"mame2003-mouse_device": "pointer"},
}

## The cores that can only read an aimed gun as an absolute POINTER.
const GUN_AS_POINTER: Array[String] = ["mame2003", "mame2003_midway"]


static func lightgun(core: String, has_gun: bool) -> Dictionary:
	if has_gun and LIGHTGUN_OPTION.has(core):
		return (LIGHTGUN_OPTION[core] as Dictionary).duplicate()
	return {}


## The VICE cores a Commodore 1351 mouse can be on (the 64's and the 128's).
const VICE_MOUSE_CORES: Array[String] = ["vice_x64sc", "vice_x64", "vice_x128"]


## A Commodore 1351 mouse (C1351Mouse) in a CONTROL PORT. VICE reads a mouse only when told
## one is there: `vice_joyport_type` "3" is "Mouse (1351)", and it goes in the port that
## `vice_joyport` names ("1" or "2"); libretro port 0 then drives that port, which is where
## C1351Mouse reports (libretro-mapper.c, read 2026-12-12 from vice-libretro master; not
## run here: no VICE core on this machine). `port` is the CONTROL PORT it is in from 0,
## or -1 for none, which pins nothing: RetroSystem.refresh_vice_mouse_option hands a
## running core back its joystick when the mouse is pulled.
static func vice_mouse(core: String, port: int) -> Dictionary:
	if port < 0 or not VICE_MOUSE_CORES.has(core):
		return {}
	return {"vice_joyport_type": "3", "vice_joyport": str(clampi(port, 0, 1) + 1)}


## A C128 running a C64 game: x128 starts in its C64 mode (GO 64) when its option
## `vice_c128_go64` is "enabled" (vice-libretro libretro_core_options.h, "Start in C64
## compatibility mode", default "disabled", read 2026-12-12; not run here). The 64's
## library plays on a 128 (RetroSystem._MEDIA_COMPAT, the units' `also_media`), and its
## games go 64; the 128's own, and an empty machine, start in C128 mode.
static func vice_go64(core: String, media_systemid: String) -> Dictionary:
	if core != "vice_x128":
		return {}
	return {"vice_c128_go64": "enabled" if media_systemid == "c64" else "disabled"}


## The C128's picture by its 40/80 DISPLAY key, a locking key whose cap is the truth: x128's
## option `vice_c128_video_output` is "VICII" (40 columns, its default) or "VDC" (80), and
## applying it sets VICE's C128ColumnKey and c128_vdc, at run time too (vice-libretro
## libretro-core.c, read 2026-12-13; not run here: no VICE core on this machine). The cap
## down (`vdc_down`) is "VDC", up "VICII"; a C64 game (`vice_c128_go64` enabled, which forces
## C128ColumnKey 1) is "VICII" whichever way the cap is. Nothing for another core.
static func vice_c128_video(core: String, vdc_down: bool, media_systemid: String) -> Dictionary:
	if core != "vice_x128":
		return {}
	var vdc := vdc_down and media_systemid != "c64"
	return {"vice_c128_video_output": "VDC" if vdc else "VICII"}


## The PUAE builds the Amiga's models pin (the Amiga has one systemid, "amiga").
const PUAE_CORES: Array[String] = ["puae", "puae2021"]


## The Amiga the room's model IS, on PUAE (libretro-uae core.c, read 2026-12-14; its
## `puae_model` values are the core's own machine presets, read at load: "Core restart"):
##   machine "a500": the Amiga 500. Bare, "A500OG" (Kickstart 1.3, 0.5M Chip) with no Slow
##     RAM; with the A501 in its trapdoor (`expansions` has "amiga_a501"), "A500" (0.5M Chip
##     + 0.5M Slow), the A501's 512K of trapdoor RAM. `puae_bogomem_size` is pinned with it
##     ("0" None, "2" 0.5M) so a value the player left behind cannot add or take the card.
##   machine "a1000": the Amiga 1000. PUAE HAS NO A1000 MODEL (no Kickstart disk, no WCS):
##     it is pinned "A500OG", the same OCS chips and Kickstart 1.3 with 512K of Chip RAM,
##     which is the A1000 with its front 256K expansion fitted. Said plainly in the log.
##   machine "a1200": the Amiga 1200 as it was sold, "A1200OG" (Kickstart 3.1, AGA, 2M Chip, no
##     Fast RAM), not the core's "A1200" preset, which adds an 8M card in the trapdoor.
##   anything else (a mod's other Amiga): nothing pinned.
## `puae_chipmem_size` "auto" lets the model decide the Chip RAM. A mouse in CONTROL PORT 2
## (`mouse_socket` 1) is read on libretro port 1 only with `puae_physicalmouse` "double";
## `puae_floppy_multidrive` (default "enabled": every disk of a multi-disk list goes in a
## drive of its own, DF0: to DF3:) is "enabled" only with a 1010 on DISK DRIVE (`expansions`
## has "amiga_1010"), whose drive list's second disk is then DF1: (ExpansionLaunch), and
## "disabled" without one: a bare Amiga has the one drive, and a game's other disks are
## swapped into DF0: (the core's disk control), as on the real machine.
## `puae_floppy_multidrive_dc` "drive per index" is RetroXR's PUAE build's (CoreSources
## "puae", libretro-uae `retroxr`): on a multidrive list entry N is drive DFN:, so a disk
## changed in the 1010 is replace_image_index(1, path) and changes DF1: alone, and one
## changed in the computer's own drive leaves DF1: alone. Pinned always: without a
## multidrive list it does nothing, and the stock core has no such key and ignores it.
## Whether the RUNNING core has it is per_drive_disk_control().
static func puae_machine(core: String, systemid: String, machine: String, expansions: Array,
		mouse_socket: int) -> Dictionary:
	if systemid != "amiga" or not PUAE_CORES.has(core):
		return {}
	var out := {}
	var a501 := expansions.has("amiga_a501")
	match machine:
		"a500":
			out["puae_model"] = "A500" if a501 else "A500OG"
			out["puae_bogomem_size"] = "2" if a501 else "0"
		"a1000":
			out["puae_model"] = "A500OG"
			out["puae_bogomem_size"] = "0"
		"a1200":
			out["puae_model"] = "A1200OG"
			out["puae_bogomem_size"] = "0"
		_:
			return {}
	out["puae_chipmem_size"] = "auto"
	if mouse_socket == 1:
		out["puae_physicalmouse"] = "double"
	out["puae_floppy_multidrive"] = "enabled" if expansions.has("amiga_1010") else "disabled"
	out[PUAE_DRIVE_PER_INDEX] = "drive per index"
	return out


## RetroXR's PUAE build's per-drive disk control option (puae_machine pins it).
const PUAE_DRIVE_PER_INDEX := "puae_floppy_multidrive_dc"


## Whether the core whose option `definitions` these are (the running core's, as
## options_ready reported them) gives each image of a multidrive list a drive of its own:
## RetroXR's PUAE build declares `puae_floppy_multidrive_dc`, the buildbot's does not.
## Asked of the core, never of the core's name: a player's own stock puae_libretro has
## the same name.
static func per_drive_disk_control(definitions: Dictionary) -> bool:
	return definitions.has(PUAE_DRIVE_PER_INDEX)


## Whether a gun on this core's port has to be reported as a pointer too.
static func gun_feeds_pointer(core: String) -> bool:
	return GUN_AS_POINTER.has(core)


## Which Game Boy mGBA is. Left on Autodetect it reads the cartridge, and a
## header that says "Super Game Boy enhanced" (0x146 = 03, which the Game Boy
## Camera's does) boots as a Super Game Boy; `mgba_sgb_borders` defaults ON, so
## the picture comes out as the TV border, 256x224, on a handheld's 160x144
## screen. A handheld is not a Super Game Boy whatever is in it.
##
## The model is pinned where the machine says which one it is. A Game Boy
## Advance keeps Autodetect and loses only the border: the model there would
## recolour every Game Boy cartridge on the core that machine runs by default,
## which is a change to make on its own evidence, not in passing.
## gb_camera_feed_probe reads the picture size back from the core.
##
## Gambatte's model is gambatte_gb_hwmode, which defaults to Auto: a Color
## cartridge in a Game Boy would boot in color. "GB" is the core's FORCE_DMG,
## the machine a Color cartridge actually finds: a dual-mode game (Pokemon Gold)
## plays in four shades, and a Color-only one puts up its own "Game Boy Color
## only" screen. "GBC" is Auto unless the player has a gbc_bios.bin and boots it,
## when it forces the Color's boot ROM even for an original Game Boy game.
##
## A Game Boy Color colors an original Game Boy game itself, from the boot
## ROM's table of per-game palettes: that is gambatte_gb_colorization "GBC". The
## Game Boy keeps it off. Its panel (gameboy_lcd) quantizes brightness into the
## DMG's four greens, which a palette would only muddy. Both are pinned, because
## the two machines share one gambatte.opt and a Color's palette would otherwise
## follow the next cartridge into a Game Boy. gb_model_probe reads both back.
static func game_boy_model(core: String, systemid: String) -> Dictionary:
	if core.begins_with("gambatte"):
		match systemid:
			"gb":
				return {"gambatte_gb_hwmode": "GB", "gambatte_gb_colorization": "disabled"}
			"gbc":
				return {"gambatte_gb_hwmode": "GBC", "gambatte_gb_colorization": "GBC"}
		return {}
	if not core.begins_with("mgba"):
		return {}
	match systemid:
		"gb":
			return {"mgba_gb_model": "Game Boy", "mgba_sgb_borders": "OFF"}
		"gbc":
			return {"mgba_gb_model": "Game Boy Color", "mgba_sgb_borders": "OFF"}
		"gba":
			return {"mgba_sgb_borders": "OFF"}
	return {}


## Which console dolphin is. A disc says so itself, but an empty drive does not,
## and one dolphin.opt serves both machines: without this a GameCube started
## after a Wii would read the Wii's "boot discs through the menu" and boot a Wii
## menu. The fork boots the System Menu from an empty drive only for "wii", and
## honours the menu option only when it is not "gamecube". Pinned on every run,
## not only an empty one, because a disc run reads it too.
static func dolphin_console(core: String, systemid: String) -> Dictionary:
	if not core.begins_with("dolphin"):
		return {}
	if systemid == "wii":
		return {"dolphin_console": "wii"}
	if systemid == "gc":
		return {"dolphin_console": "gamecube"}
	return {}


## The PlayStation Multitap: which controller ports hold one (`taps`, one bool per
## console port), as the core option that turns the core's multitap on. Both
## ways, as the Expansion Pak's: a console with no tap has none, whatever a
## previous run left in the option file.
##
## pcsx_rearmed's pcsx_rearmed_multitap, read live (update_multitap -> padChanged),
## so a tap plugged in mid-game is heard at once. Its port layout is what
## PsMultitap routes for (pad.c: a tap in port 1 is players 1-4, the console's
## port 2 then reads libretro port 4). No other PlayStation core is pinned: their
## layouts were not read.
##
## The PlayStation 2 Multitap (Ps2Multitap): pcee2's pcsx2_multitap (disabled /
## port1 / port2 / both, read live: retro_run re-reads it and ApplySettings), and
## RetroXR's LRPS2 build (pcsx2, fork v7+) answers the SAME key with the same
## values and pcee2's layout (pcsx2/PAD/PAD.cpp build_pad_map): 1A, 1B-1D with a
## tap in port 1, 2A, 2B-2D with a tap in port 2 -- pcsx_rearmed's layout again.
## RetroXR's ARMSX2 build takes the same values and layout as armsx2_multitap.
## A build without the key (the buildbot's, our v6 and older) drops it, and keeps
## its two ports (RetroSystem.refresh_multitap_option says so).
##
## The Saturn's 6Player Adaptor: beetle-saturn's two switches, read live. The PC Engine's Multitap: on by default in
## its cores, so it is said only with one plugged in, and the player's own choice stands without
## (mednafen_pce_fast has no such option: its tap is always there).
static func ps_multitap(core: String, systemid: String, taps: Array[bool]) -> Dictionary:
	var one := taps.size() > 0 and taps[0]
	var two := taps.size() > 1 and taps[1]
	if systemid == "psx" and core.begins_with("pcsx_rearmed"):
		var mode := "ports 1 and 2" if one and two else ("port 1" if one else ("port 2" if two else "disabled"))
		return {"pcsx_rearmed_multitap": mode}
	if systemid == "ps2" and (core.begins_with("pcee2") or core.begins_with("pcsx2") or core.begins_with("armsx2")):
		var key := "armsx2_multitap" if core.begins_with("armsx2") else "pcsx2_multitap"
		return {key: "both" if one and two else ("port1" if one else ("port2" if two else "disabled"))}
	if systemid == "saturn" and core == "mednafen_saturn":
		return {"beetle_saturn_multitap_port1": "enabled" if one else "disabled",
			"beetle_saturn_multitap_port2": "enabled" if two else "disabled"}
	if one and core in ["mednafen_pce", "mednafen_supergrafx"]:
		return {"%s_multitap" % PCE_KEYS[core]: "enabled"}
	return {}


## Which toys-to-life bases the Wii U has on its USB sockets, to Cemu: each of
## `cemu_emulate_skylander_portal`, `cemu_emulate_infinity_base` and
## `cemu_emulate_dimensions_toypad` is "enabled" while that base's lead is in one,
## "disabled" otherwise, so the room is what the game finds. Cemu attaches a base
## when a title starts, so a change reaches the game at its next start. `kinds`
## are ToyBase.BASES keys.
static func toy_bases(core: String, systemid: String, kinds: Array[String]) -> Dictionary:
	if systemid != "wiiu" or not (core.begins_with("cemu") or core.begins_with("parallel_gx2")):
		return {}
	return {
		"cemu_emulate_skylander_portal": "enabled" if ToyBase.PORTAL in kinds else "disabled",
		"cemu_emulate_infinity_base": "enabled" if ToyBase.INFINITY in kinds else "disabled",
		"cemu_emulate_dimensions_toypad": "enabled" if ToyBase.TOY_PAD in kinds else "disabled",
	}


## Which of a PlayStation 2's front USB sockets hold an EyeToy (EyeToy), to
## RetroXR's PS2 cores: LRPS2 (pcsx2, fork past v7) `pcsx2_usb{1,2}` and ARMSX2
## `armsx2_usb{1,2}`, "eyetoy" or "none". Both read it live and plug the camera in
## or out of their emulated USB port, and ask the frontend for its picture
## through the libretro camera interface. Pinned both ways, so an empty socket is
## "none" whatever a previous run left. `sockets` is one bool per USB socket.
## docs/dev/ps2-usb.md "The EyeToy".
static func eyetoy(core: String, systemid: String, sockets: Array[bool]) -> Dictionary:
	if systemid != "ps2":
		return {}
	var prefix := ""
	if core.begins_with("pcsx2"):
		prefix = "pcsx2_usb"
	elif core.begins_with("armsx2"):
		prefix = "armsx2_usb"
	else:
		return {}
	var out := {}
	for k in 2:
		out["%s%d" % [prefix, k + 1]] = "eyetoy" if k < sockets.size() and sockets[k] else "none"
	return out


## What is in each PlayStation card slot, to RetroXR's pcsx_rearmed (fork v6+):
## `pcsx_rearmed_memcard{1,2}_device` = "pocketstation" for a seated PocketStation,
## whose own kernel (Pokket's core, linked into the fork) then answers the console, so
## a game offers its PocketStation download -- Spyro the Dragon (J) and Spyro x Sparx (J)
## send 58h and show nothing to a plain card. Pinned both ways, as the Multitap's: an
## empty slot or a plain card is "card", whatever a previous run left. Read live.
## `pocketstations` is one bool per slot. docs/dev/pocketstation.md.
static func pocketstation_slots(core: String, systemid: String, pocketstations: Array[bool]) -> Dictionary:
	if systemid != "psx" or not core.begins_with("pcsx_rearmed"):
		return {}
	var out := {}
	for slot in 2:
		var on := slot < pocketstations.size() and pocketstations[slot]
		out["pcsx_rearmed_memcard%d_device" % (slot + 1)] = "pocketstation" if on else "card"
	return out


## The group SystemPorts.ps_multitap_sockets counts for a console: the taps its
## games read (a SCPH-1070 in a PlayStation, a SCPH-10090 in a PlayStation 2).
static func multitap_group(systemid: String) -> String:
	return str({"ps2": "ps2_multitap", "saturn": "saturn_6player", "tg16": "pce_multitap", "tg-cd": "pce_multitap",
		"supergrafx": "pce_multitap"}.get(systemid, "ps_multitap"))


## The GameCube Microphone's button. Dolphin reads it from the joypad bit this
## option names, on any port; GcMicrophone holds R3, which no GameCube pad sends.
static func microphone_hotkey(core: String, systemid: String) -> Dictionary:
	if core.begins_with("dolphin") and systemid == "gc":
		return {"dolphin_hotkey_activate_microphone": "R3"}
	# The Famicom's Controller II microphone, which RetroXR's build of fceumm
	# reads as player 2's Start. An upstream build never declares the key and
	# OptionsHandler drops one the core did not declare without failing, so the
	# machine simply plays as an NES with a second pad.
	if core.begins_with("fceumm") and systemid == "famicom":
		return {"fceumm_famicom_microphone": "enabled"}
	return {}


## Make the console report an EMPTY slot when no card is seated.
##
## The SAVE_RAM interface cannot express this: it always hands back a 128 KB
## buffer, so an unbacked run still looks like a card — merely a blank one, and
## the game offers to format it instead of saying no card is present.
## pcsx_rearmed's own memcard1 option can, because "none" disables the slot down
## at the SIO level (McdDisable -> no_device), which is what the hardware does.
##
## Read by the core at content load, so it is composed here with the other
## start-time options rather than swapped mid-run. Cores built before the option
## shipped ignore the key harmlessly, so this is safe on an older build.
## `seated_cards` is one entry per slot: whether a card is in it right now.
static func removable_media(core: String, card_family: String,
		seated_cards: Array[bool]) -> Dictionary:
	# The PlayStation FAMILY, not merely any console with card slots. These keys
	# are pcsx_rearmed's own and mean nothing to another console's core, so a
	# GameCube must not write them into a .opt on the strength of having slots.
	if card_family != "playstation" or not core.begins_with("pcsx_rearmed"):
		return {}
	var out: Dictionary = {}
	for slot in 2:
		var seated: bool = slot < seated_cards.size() and seated_cards[slot]
		# "libretro" is what hands the card's bytes to the frontend. Slot 2 goes
		# through a core-specific memory id; the core's default for it is a shared
		# card every game can see and no object in the room accounts for.
		out["pcsx_rearmed_memcard%d" % (slot + 1)] = "libretro" if seated else "none"
		# Whether the card is actually IN the slot, which is a different question
		# from what kind of card the slot holds and the only one that can change
		# while the game runs. Set here too so a machine starts up agreeing with
		# the room: the key is read at load like the others, and _set_card_presence
		# keeps it honest from then on.
		out["pcsx_rearmed_memcard%d_inserted" % (slot + 1)] = \
			"enabled" if seated else "disabled"
	return out


## Any unit whose bay takes 64DD disks: the retail drive or the development unit.
static func _has_disk_drive(expansions: Array) -> bool:
	for id in expansions:
		if ExpansionCatalog.media_of(str(id)) == "n64dd":
			return true
	return false


## The 64DD is a drive bolted under an N64, and parallel_n64 models it behind an
## option: with parallel-n64-64dd-hardware disabled there is no drive and a disk
## has nothing to load into. So this machine pins it on, the way the Virtual Boy
## pins its stereo split -- it is what makes the hardware that hardware, not a
## preference.
##
## Keyed on the systemid as well as the core, and deliberately not added to
## CoreOptionsStore.HARDWARE_PINNED: that table is per key, and the same core
## runs the plain nintendo_64, where the drive really is the player's choice.
static func disk_drive(core: String, systemid: String, expansions: Array,
		media_path: String) -> Dictionary:
	# A 64DD reaches a machine two ways, and the systemid only says one of them.
	# Launching a disk from the library makes a nintendo_64dd machine; bolting
	# the drive under a console leaves the console a nintendo_64 with an
	# expansion, and asking only about the systemid misses it entirely -- which
	# left the assembled machine running with its drive switched off, on the one
	# machine that visibly has one.
	if systemid != "n64dd" and not _has_disk_drive(expansions):
		return {}
	if core == "parallel_n64":
		return {"parallel-n64-64dd-hardware": "enabled"}
	# mupen64plus_next boots a bare disk correctly and then draws nothing at all
	# under GLideN64, which is its default renderer. Measured on the same core,
	# the same disk and the same machine, changing only this option: GLideN64
	# reaches the 64DD IPL logo and goes black and stays black, while parallel
	# and angrylion both reach Mario Artist's title screen. The emulation is
	# fine either way -- the frame counter climbs identically in all three -- so
	# this is a renderer that cannot draw a cartridge-less boot, not a machine
	# that fails to start.
	#
	# parallel rather than angrylion because angrylion is a software rasteriser
	# and this has to run on a headset. Pinned for the same reason the drive
	# above is: with the default the player gets a black screen, and no amount
	# of fiddling elsewhere fixes it.
	#
	# Only while this core is actually being offered Vulkan, which is the
	# default for every core and can be overridden per core in CORES > Manager >
	# FRONTEND. ParaLLEl-RDP is a Vulkan renderer: pinning it on a core the
	# player has moved to GL would turn a black screen into a refused load,
	# which is a worse answer to the same question. Angrylion is the fallback
	# because it needs no API at all -- slow, and still a picture.
	#
	# Only when the cartridge slot is empty, which is the boot GLideN64 cannot
	# draw. With a cartridge in, the same core and the same drive render
	# perfectly on the stock renderer -- measured -- and forcing a different one
	# there would be changing the player's picture for no reason, on a file
	# every nintendo_64 machine shares.
	#
	# Cartridge-less is a fact about what the CORE is handed, not about whether
	# the console's own slot is occupied, and the two come apart here. A machine
	# spawned as a nintendo_64dd holds its disk in that very slot and still boots
	# with no cartridge; an assembled machine keeps the cartridge in the console
	# and the disk in the drive underneath. Reading the slot alone got this
	# backwards for the standalone machine -- the case the pin was written for --
	# and it went black again.
	#
	# Not ParaLLEl on the Android builds (the Quest's mupen64plus_next_gles3):
	# measured on a Quest 3 with Ocarina of Time (video_transfer_probe,
	# 2026-12-11), ParaLLEl-RDP ran at 0.65 fps after a minute -- the Adreno has
	# no VK_EXT_external_memory_host, and the core forces the LLE RSP with it --
	# while Angrylion ran at 84.6 fps. Until 2026-12-11 this compared the core
	# to "mupen64plus_next" only, so a Quest never got the pin at all and its
	# 64DD went black under GLideN64.
	var cartridge_less := systemid == "n64dd" or media_path.is_empty()
	if is_mupen64plus_next(core) and cartridge_less:
		if core != "mupen64plus_next":
			return {"mupen64plus-rdp-plugin": "angrylion"}
		var api := AppPrefs.hw_render_for(core)
		return {"mupen64plus-rdp-plugin": "parallel" if api == "vulkan" else "angrylion"}
	return {}


## mupen64plus_next under any of its names: the desktop build, and the Android
## builds the buildbot names mupen64plus_next_gles2 / _gles3 (the Quest runs
## _gles3). One core with one set of option keys, so a pin written for it must
## hold for all of them -- an exact match on the desktop name silently skipped
## every Quest.
static func is_mupen64plus_next(core: String) -> bool:
	return core == "mupen64plus_next" or core.begins_with("mupen64plus_next_")


## The Expansion Pak is a physical RAM module with no media of its own -- unlike
## the 64DD above, there is no launch recipe for it, so this is the only thing
## it does at all.
##
## Both cores were measured (DevTools/cores/core_options_probe.gd) rather than
## guessed, and both already emulate WITH the pak installed by default:
## mupen64plus_next's mupen64plus-ForceDisableExtraMem defaults to False (the
## description reads "Disable Expansion Pak", so False means the pak stays in),
## and parallel_n64's parallel-n64-disable_expmem defaults to "enabled" (its own
## description is "Enable Expansion Pak RAM", so "enabled" names the RAM, not
## the disabling). That is why this pins BOTH directions and not only the
## attached one, unlike _disk_drive_options above -- a bare console has to be
## pushed OFF the core's own default, or every Nintendo 64 in the room would
## already have 8 MB whether or not a player ever placed the pack.
static func expansion_pak(core: String, expansions: Array) -> Dictionary:
	var attached := expansions.has("expansion_pak")
	if is_mupen64plus_next(core):
		return {"mupen64plus-ForceDisableExtraMem": "False" if attached else "True"}
	if core == "parallel_n64":
		return {"parallel-n64-disable_expmem": "enabled" if attached else "disabled"}
	return {}


## The FM Sound Unit adds a YM2413 chip an export Master System never had.
## genesis_plus_gx_ym2413 (measured, DevTools/cores/core_options_probe.gd) defaults
## to "auto", which follows the ROM's own region byte -- a fact about the
## cartridge, not about whether this room's player ever placed the accessory.
## So "auto" is left alone for nothing: pinned "enabled" with the unit on and
## "disabled" with it off, the same both-directions shape as the Expansion Pak
## above and for the same reason.
##
## Gated on systemid rather than only on expansions, unlike the Pak: this
## core also runs the Mega Drive, Game Gear and SG-1000, none of which this key
## means anything for, and expansions is empty on all of them regardless --
## without the gate every one of those machines would be pinned "disabled" too.
##
## PicoDrive has the same unit: picodrive_smsfm, off/on, default off (peeked with
## core_options_probe, 2026-12-15), pinned the same both ways. Both are read at load
## only: the unit joined to a running console counts at its next power-on (its row's
## `read_at_load`; ExpansionLaunch logs the value each power-on).
static func fm_sound_unit(core: String, systemid: String, expansions: Array) -> Dictionary:
	if systemid != "mastersystem":
		return {}
	var on := expansions.has("fm_sound_unit")
	if core == "genesis_plus_gx":
		return {"genesis_plus_gx_ym2413": "enabled" if on else "disabled"}
	if core == "picodrive":
		return {"picodrive_smsfm": "on" if on else "off"}
	return {}


## Sonic & Knuckles' lock-on (the `sonic_knuckles` unit): ON only while a game
## stands in the adapter's own slot, which is when the stack hands the core that
## game rather than the adapter's sk.bin; then genesis_plus_gx maps the S&K ROM
## over it (md_cart.c TYPE_SK). OFF with the slot empty -- S&K locked onto its own
## ROM is not a machine anyone can build -- and OFF on a bare Genesis, for the
## Expansion Pak's reason: the key lives in the one shared .opt, and a value left
## by a lock-on run would make the next plain Genesis load try to lock on.
##
## Genesis only, as fm_sound_unit is Master System only: the same core runs the
## Game Gear, Master System and Sega CD, and this key means nothing to them. Read
## at load, so a game seated while the console runs plays on its next power-on.
static func sonic_knuckles_lock_on(core: String, systemid: String, rom_path: String,
		expansions: Array) -> Dictionary:
	if systemid != "genesis" or core != "genesis_plus_gx":
		return {}
	var on := false
	if expansions.has("sonic_knuckles") and not rom_path.is_empty():
		var own := ExpansionCatalog.firmware_rom_path("sonic_knuckles")
		on = own.is_empty() or rom_path.simplify_path() != own.simplify_path()
	return {"genesis_plus_gx_lock_on": "sonic & knuckles" if on else "disabled"}


## The cable flycast tells a Dreamcast it is on, with a VGA Box on its AV OUT; read at load. With none, the player's own
## choice, which RetroSystem hands back after a run with one (_displaced_options).
static func dreamcast_cable(core: String, systemid: String, box: VgaBox) -> Dictionary:
	if systemid != "dreamcast" or core != "flycast" or box == null:
		return {}
	return {"reicast_cable_type": "VGA" if box.is_vga() else "TV (Composite)"}


## The Voice of Odyssey 2: o2em's voice volume, in its steps of 5. `slide` is the unit's slider, or -1 with none on
## the console. Read while a game runs.
static func odyssey2_voice(core: String, systemid: String, slide: float) -> Dictionary:
	if systemid != "odyssey2" or core != "o2em":
		return {}
	return {"o2em_voice_volume": str(roundi(clampf(slide, 0.0, 1.0) * 20.0) * 5)}


## The Memory Track in the Jaguar CD's cartridge slot. The core has one in by default; read at load. The disc's save is
## the same size either way, so what the cartridge held is there when it goes back in.
static func jaguar_memory_track(core: String, systemid: String, expansions: Array) -> Dictionary:
	if systemid != "atarijaguar" or core != "virtualjaguar" or not expansions.has("jaguar_cd"):
		return {}
	return {"virtualjaguar_memory_track": "enabled" if expansions.has("jaguar_memory_track") else "disabled"}


## The Paks for a DS's SLOT-2, by unit id, as melonDS DS's melonds_slot2_device names them (read at its source: the Rumble
## Pak and the Memory Expansion Pak since 1.2.0). Read when the core starts, and ignored with a Game Boy Advance cartridge
## in the slot or in DSi mode.
const DS_SLOT2_DEVICES := {
	"nds_rumble_pak": "rumble-pak",
	"nds_memory_expansion_pak": "expansion-pak",
}


## Pinned only while a Pak is in. Not the both-ways shape of the Saturn's slot below: the core's other values are
## hardware the room has no object for (the solar sensors, the Motion Pak), and with the slot empty they stay the
## player's. RetroSystem puts back what the pin displaced at power-off.
static func ds_slot2(core: String, systemid: String, expansions: Array) -> Dictionary:
	if systemid != "nds" or core != "melondsds":
		return {}
	for id: Variant in expansions:
		if DS_SLOT2_DEVICES.has(str(id)):
			return {"melonds_slot2_device": DS_SLOT2_DEVICES[str(id)]}
	return {}


## What is in the cartridge slot behind a Saturn's lid, by unit id, as each core
## names it. One slot, so at most one of these is ever seated; "" is the empty
## slot. Read at source, not guessed: Beetle Saturn's values are the ones its
## libretro_core_options.h declares for beetle_saturn_cart, YabaSanshiro's the
## strings its libretro.c compares yabasanshiro_addon_cart against.
##
## YabaSanshiro has RAM cartridges and nothing else -- no backup cartridge, no ROM
## cartridges -- so those leave its slot empty. The two ROM cartridges never reach
## it anyway: their BOOT rows run Beetle. "none" is not in the list YabaSanshiro
## DECLARES (that is "4M_extended_ram|1M_extended_ram") but it is a branch its
## code takes, and libretro-godot hands a pinned value over unchecked.
const SATURN_CARTS := {
	"": {"beetle": "None", "yabasanshiro": "none"},
	"sega_saturn_ram_cart": {"beetle": "Backup Memory", "yabasanshiro": "none"},
	"sega_saturn_extram_1m": {"beetle": "Extended RAM (1MB)", "yabasanshiro": "1M_extended_ram"},
	"sega_saturn_extram_4m": {"beetle": "Extended RAM (4MB)", "yabasanshiro": "4M_extended_ram"},
	"sega_saturn_kof95_rom": {"beetle": "The King of Fighters '95", "yabasanshiro": "none"},
	"sega_saturn_ultraman_rom": {"beetle": "Ultraman: Hikari no Kyojin Densetsu", "yabasanshiro": "none"},
}


## Pinned in both directions, the Expansion Pak's shape and for its reason: Beetle
## left on Auto Detect fits a cartridge from its own game database (a Backup RAM
## Cartridge for anything it does not list), and YabaSanshiro defaults to the 4 MB
## cartridge, so without the empty pin every Saturn in the room would have a
## cartridge nobody put in it -- on a Quest, a 4 MB one, which Beetle's database
## says two of the 1 MB games refuse.
static func saturn_cart(core: String, systemid: String, expansions: Array) -> Dictionary:
	if systemid != "saturn":
		return {}
	var fitted := ""
	for id: Variant in expansions:
		if SATURN_CARTS.has(str(id)) and not str(id).is_empty():
			fitted = str(id)
			break
	var values: Dictionary = SATURN_CARTS[fitted]
	if core.begins_with("mednafen_saturn"):
		return {"beetle_saturn_cart": values["beetle"]}
	if core == "yabasanshiro":
		return {"yabasanshiro_addon_cart": values["yabasanshiro"]}
	return {}


## The Video CD Card in the slot in a Saturn's back. Beetle's
## beetle_saturn_mpeg_card defaults to disabled, so this pins ON what a player
## seated -- and OFF what they did not, the same both-ways shape as the slot
## above, so an option somebody turned on in a menu is not a card nobody put in.
## Restart-time in the core, which a pin always is: it is written before boot.
## Netplay pins it off for a session (NetplayCores), whatever is seated.
static func saturn_mpeg_card(core: String, systemid: String, expansions: Array) -> Dictionary:
	if systemid != "saturn" or not core.begins_with("mednafen_saturn"):
		return {}
	return {"beetle_saturn_mpeg_card":
		"enabled" if expansions.has("sega_saturn_vcd_card") else "disabled"}


## The measured options that make this machine show its own boot screen, unless
## the player has taken them back in OPTIONS > Systems.
##
## Which half of the row applies is decided from what is in the slot, not from
## the table: an empty slot reaches the BIOS by different keys from a loaded
## game, and reading it from rom_path means the options panel shows the pin that
## matches what the machine would actually start with right now.
##
## Pinned rather than seeded because a pin is the only kind of write that beats a
## saved value. A core serialises its whole option set on shutdown, so one run
## that left mgba_skip_bios "ON" behind would otherwise skip the BIOS for ever.
static func bios_pinned(core: String, systemid: String, rom_path: String) -> Dictionary:
	if AppPrefs.bios_boot_override:
		return {}
	var empty := rom_path.is_empty() and BiosBoot.can_boot_empty(core, systemid)
	return BiosBoot.pinned_options(core, systemid, empty)

## Make flycast say when a game's frame rate changes, because with threaded
## rendering on it decides how much time a retro_run covers.
##
## MEASURED against Goin' Quackers, which runs at double speed without this.
## flycast's retro_run, under config::ThreadedRendering, is
##
##     for (int i = 0; i < 5 && is_dupe; i++)
##         is_dupe = !emu.render();
##
## — it keeps emulating until a frame comes out that is not a duplicate. A game
## locked to 30 fps renders every OTHER vblank, so one call advances two of them.
## Call that sixty times a second, as a core declaring 59.94 invites, and the
## machine lives 120 vblanks per second. Twice as fast, and only in the parts
## that are locked below 60: Goin' Quackers' menus and gameplay run at double
## speed while its FMV, which does render every vblank, is perfect.
##
## The option is how the core tells the frontend, through SET_SYSTEM_AV_INFO,
## that the rate has changed. Measured with DevTools/cores/pacing_probe: at 35 s
## the core announced 29.972650 and the call rate fell from 60.00/s to 30.00/s
## inside a second, because Wrapper stores the new fps and the emulation loop
## re-reads it every pass. With the option off that announcement never comes and
## the call rate stays pinned at the stale 59.9453.
##
## Forced rather than recommended, and the trade is deliberate. flycast's own
## text says to disable it for games whose frame rate is UNLOCKED (it names Ecco
## the Dolphin and Unreal Tournament), where the rate wobbles and the
## renegotiation wobbles with it. That costs smoothness. Leaving it off costs
## correct speed, on every locked-30 game there is, and a player cannot be
## expected to know that a menu running at double speed is a frontend option.
## The core ignores the key when Auto Skip Frame is on, which is its own
## documented interaction and harmless here.
static func declared_frame_rate(core: String) -> Dictionary:
	if not core.begins_with("flycast"):
		return {}
	return {"reicast_detect_vsync_swap_interval": "enabled"}


## A NAOMI 2 game on flycast's Vulkan renderer loses the GPU with "Delay Frame Swapping" on: Virtua Fighter 4
## (a GD-ROM game through the DIMM board) showed the NAOMI 2 logo, then died with vk::DeviceLostError about 8 s
## in, the moment its 3D started (2026-11-12, an RTX 5070, caught under gdb). With it off the same run played on
## past 40 s into the game; internal resolution, alpha sorting, threaded rendering and framebuffer emulation
## made no difference. Measured on NAOMI 2 only; NAOMI and the Dreamcast are left as they are.
static func naomi2_frame_swap(core: String, systemid: String) -> Dictionary:
	if not core.begins_with("flycast") or SystemIds.canonical(systemid) != "naomi2":
		return {}
	return {"reicast_delay_frame_swapping": "disabled"}


## flycast sounds VMU beeps only with this on. Our fork hands each card's beep to
## the controller audio interface, so it plays from the card.
static func vmu_sound(core: String) -> Dictionary:
	if not core.begins_with("flycast"):
		return {}
	return {"reicast_vmu_sound": "enabled"}


## Xenia Edge ships "Break on Unimplemented Instructions" ON. In Xenia that is a
## debugger break, and with no debugger attached it ends the PROCESS; the core's
## own docs say it "ends RetroArch". Here the process is the whole room, so one
## unimplemented PowerPC instruction in one game would take every running
## machine with it. Off, the instruction is skipped and logged, the game may
## misbehave, and the player is still standing in the room. Read at load.
## NOT measured against a game: no 360 title has run here (seventh-gen.md).
##
## parallel_xbox360 is a fork of the same core, pinned by the same key on the
## guess that the fork kept Xenia Edge's option names: it has no build anywhere
## yet to peek. A key a core does not declare is ignored, so a wrong guess costs
## nothing but the protection; check it when a build appears.
static func no_debug_break(core: String) -> Dictionary:
	if core != "xenia_edge" and core != "parallel_xbox360":
		return {}
	return {"xenia_break_on_unimplemented_instructions": "disabled"}


## SAME CDi reads no mouse until this is on, and the CD-i's mice, trackball and roller (CdiMouse) are all
## mice to it. Set at every start, for one plugged in later. Not seen in a running game.
static func cdi_mouse(core: String) -> Dictionary:
	return {"same_cdi_mouse_enable": "enabled"} if core == "same_cdi" else {}


## The Loopy's one port: Gloopy lists the pad alone on it and takes the mouse by `loopy_input_device`
## (gloopy_libretro.cpp, read 2026-12-28; not run here). Nothing is pinned for the pad, so the player may
## still pick the core's "virtual_mouse"; RetroSystem.refresh_loopy_mouse_option puts "controller" back
## when the mouse is pulled.
static func loopy_mouse(core: String, has_mouse: bool) -> Dictionary:
	return {"loopy_input_device": "mouse"} if has_mouse and core == "gloopy" else {}


## Android defaults to touchscreen gestures ("pad"), which ignore the relative
## RETRO_DEVICE_MOUSE counts and buttons sent by a physical mouse in the room.
## Set this at startup so a mouse plugged in after boot also works.
static func dosbox_mouse(core: String, android: bool) -> Dictionary:
	if android and core == "dosbox_pure":
		return {"dosbox_pure_mouse_input": "virtual"}
	return {}


## dosbox_pure's DYNAMIC CPU core (what its "auto" picks for protected mode: Windows 9x, its installer) keeps the compiled code on the
## HEAP and makes it executable. Fedora's SELinux, enforcing with `selinuxuser_execheap` off, refuses that (AVC "execheap" denied):
## the first compiled block faults (SIGSEGV, SEGV_ACCERR, a core stack of one frame) and the whole app is gone, the Windows 98
## installer's disk size menu being where a player meets it (2026-12-10). Under that policy the core is pinned to its interpreter
## ("normal"): slower, and it runs. The cure that keeps the speed is the player's: `sudo setsebool -P selinuxuser_execheap 1`.
static func dosbox_cpu_core(core: String) -> Dictionary:
	if core != "dosbox_pure" or not selinux_blocks_execheap():
		return {}
	return {"dosbox_pure_cpu_core": "normal"}


static var _execheap_blocked := -1


## Whether this process may not run code it put on the heap. Linux only; asked once. Both files are the kernel's own and are
## absent without SELinux.
static func selinux_blocks_execheap() -> bool:
	if _execheap_blocked < 0:
		_execheap_blocked = 0
		if OS.get_name() == "Linux":
			var enforce := _read_small("/sys/fs/selinux/enforce")
			var execheap := _read_small("/sys/fs/selinux/booleans/selinuxuser_execheap")
			if blocks_execheap(enforce, execheap):
				_execheap_blocked = 1
				push_warning("[Core] SELinux is enforcing with selinuxuser_execheap off: dosbox_pure's dynamic CPU core cannot run, so it is pinned to the interpreter (sudo setsebool -P selinuxuser_execheap 1 gives the speed back)")
	return _execheap_blocked == 1


## The two files' contents: enforce is "1" when enforcing; the boolean reads "<now> <pending>".
static func blocks_execheap(enforce: String, execheap: String) -> bool:
	return enforce.strip_edges() == "1" and execheap.strip_edges().begins_with("0")


static func _read_small(path: String) -> String:
	# A sysfs file reports a length of 0 to Godot, so get_file_as_string reads NOTHING from it (the pin never applied, 2026-12-10):
	# open it and read the line.
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	return f.get_line()


## Stella reads a paddle off its port's left-stick X, by default as a RATE
## (libretro.cxx retro_analog_paddle: += x / 50 a frame) behind a 15% deadzone.
## A CX30 sends where its knob is (Atari2600CX30), so the axis is a position and
## nothing around the middle is dead. Nothing else on a 2600 sends that axis.
## Declared by the stella core (DevTools/cores/core_options_probe.gd): absolute
## enabled/disabled, deadzone 0 and up.
static func paddle_input(core: String) -> Dictionary:
	if core != "stella":
		return {}
	return {"stella_paddle_analog_absolute": "enabled", "stella_paddle_analog_deadzone": "0"}


## The cores that read a paddle's axis as a direction and turn the pot themselves, at a rate of
## their own: the knob's rate there, in radians a second (Atari2600CX30). atari800 adds
## `paddle_movement_speed` (3) to the pot each frame the axis is off its middle, whatever its size
## (core-mapper.c), over the pot's 1 to 228: the knob's 300 degrees in 76 frames.
const PADDLE_RATE := {"atari800": deg_to_rad(300.0 * 3.0 * 60.0 / 227.0)}


## An Atari 8-bit computer reads its paddles or its joysticks, never both: `paddle_active` is on
## only while a CX30 is in a port (RetroSystem.refresh_atari_ports turns a running core). Said both
## ways, since a pinned value stays in the core's saved options.
static func atari800_ports(core: String, systemid: String, paddles: bool) -> Dictionary:
	if core != "atari800" or systemid != "atari800":
		return {}
	return {"paddle_active": "enabled" if paddles else "disabled"}


const COLECO_SPINNER := "gearcoleco_spinners"


## The ColecoVision's spinner by what is in port 1 (ConsoleController.spinner_option). With none of them there it is the
## player's own. The sensitivity goes with it: the pulses are worked out for the core's 1.
static func coleco_spinner(core: String, spinner: String) -> Dictionary:
	if core != "gearcoleco" or spinner.is_empty():
		return {}
	return {COLECO_SPINNER: spinner, "gearcoleco_spinner_sensitivity": "1"}


## What each PC Engine core's option keys begin with.
const PCE_KEYS := {"mednafen_pce": "pce", "mednafen_pce_fast": "pce_fast", "mednafen_supergrafx": "sgx"}


## A six-button PC Engine pad's own switch, by port (ConsoleController): mednafen takes a port's 2 or 6 from these when it
## starts, and only then. A port with an ordinary pad is not named, so the player's own choice stands.
static func pce_pads(core: String, six: Dictionary) -> Dictionary:
	var out := {}
	if PCE_KEYS.has(core):
		for port: int in six:
			if port < 5:
				out["%s_default_joypad_type_p%d" % [PCE_KEYS[core], port + 1]] = "6 Buttons" if six[port] else "2 Buttons"
	return out


## The Atari 8-bits' disk and tape by the core's patched SIO (`atari800_sioaccel`, its default):
## a disk loads at once, but a cassette does not load at all through the ROM the core brings
## (AltirraOS stops the processor; tried 2026-12-24 with DevTools/cores/atari_test_media.py's
## tape), and does with the patch off, at the recorder's own 600 baud.
static func atari800_sio(core: String, systemid: String, medium: String) -> Dictionary:
	if core != "atari800" or systemid != "atari800":
		return {}
	return {"atari800_sioaccel": "disabled" if medium.get_extension().to_lower() == "cas" else "enabled"}


## The Atari ST's monitor and what is in its port 0, on hatari (options.c). The monitor is its
## cable's (RetroSystem.atari_st_monitor): the SM124 is "mono", the 640 x 400 high resolution, any
## other "rgb"; read at a power on, as the real machine reads the monitor's detect line. Port 0
## takes the mouse, or a joystick on libretro port 1, which hatari reads only when told so ("real").
## The core's own on-screen keyboard is off: the room's keys are the keyboard.
static func hatari_machine(core: String, systemid: String, monitor: String, joystick0: bool) -> Dictionary:
	if core != "hatari" or systemid != "atarist":
		return {}
	return {"hatari_monitor_type": monitor, "hatari_joystick_port0": "real" if joystick0 else "none",
		"hatari_vkbd": "disabled"}


## np2kai's PC-9801: the drive its disk control acts on is the one that works in the room (Pc98Machine:
## FDD1, the core's default being FDD2), the mouse is the machine's, and the keyboard is Japanese: by
## the "Us" one the core renames the keys the room's keyboard has legends for.
static func np2kai_machine(core: String, systemid: String) -> Dictionary:
	if core != Pc98Machine.CORE or systemid != Pc98Machine.SYSTEM:
		return {}
	return {"np2kai_drive": "FDD1", "np2kai_inputmouse": "ON", "np2kai_keyboard": "Ja"}


## Geartowns' FM TOWNS: the keyboard is the machine's Japanese one (FmTownsKeyboardBody.core_code goes by that
## layout), and no pad opens the core's own drawn keyboard.
static func geartowns_machine(core: String, systemid: String) -> Dictionary:
	if core != "geartowns" or systemid != "fmtowns":
		return {}
	return {"geartowns_keyboard_layout": "jis", "geartowns_virtual_keyboard": "off"}


## blueMSX's machine, for an MSX and for the others it runs. Its options are one file for the core,
## so what an MSX pins would reach a ColecoVision: every system on it is told its own.
##   msx      `planned` is MsxMachine.plan's answer. Never "Auto", and nothing at all when it
##            refused (the machine then does not start). 50 Hz: the HB-75P is a PAL machine, and on
##            "Auto" a profile that is not one of the core's own runs a fifth too fast.
##   others   "Auto" goes by the file (.col, .sg, .sc), but no file says Spectravideo. The player's
##            own choice of machine (`saved`) stays while it is one of that system's.
## `bluemsx_sunriseide_enable` takes a cartridge slot, and `bluemsx_overscan` is an MSX2's.
static func bluemsx_machine(core: String, systemid: String, planned: Dictionary, saved := "") -> Dictionary:
	if core != MsxMachine.CORE:
		return {}
	if systemid == MsxMachine.SYSTEM:
		var machine := str(planned.get("machine", ""))
		if machine.is_empty():
			return {}
		var second := str(planned.get("additional", ""))
		return {"bluemsx_msxtype": machine, "bluemsx_vdp_synctype": "50Hz",
			"bluemsx_additional_cart": second if not second.is_empty() else "disabled",
			"bluemsx_overscan": "disabled", "bluemsx_sunriseide_enable": "disabled"}
	var own: Array = _BLUEMSX_MACHINES.get(systemid, [])
	var machine_name := str(own[0]) if not own.is_empty() else "Auto"
	for prefix: String in own.slice(1):
		if saved.begins_with(prefix):
			machine_name = saved
	return {"bluemsx_msxtype": machine_name, "bluemsx_vdp_synctype": "Auto", "bluemsx_additional_cart": "disabled"}


## systemid -> [its machine, then how the names of the others a player may have chosen begin].
const _BLUEMSX_MACHINES := {
	"colecovision": ["Auto", "Coleco"],
	"sg-1000": ["Auto", "SEGA"],
	"spectravideo": ["SVI - Spectravideo SVI-328", "SVI"],
}


## cap32's CPC (CpcMachine.plan's answer, `running` once the core is up and is what it is to stay). A
## GT65 on its MONITOR socket is `green`. Its two joystick sockets are ports 1 and 2: on "auto" the core
## gives both to the first. Said both ways where another start would want the other, since a pinned
## value stays in the core's saved options.
static func cap32_machine(core: String, systemid: String, planned: Dictionary, running: bool, green: bool) -> Dictionary:
	if core != CpcMachine.CORE or systemid != CpcMachine.SYSTEM:
		return {}
	return {"cap32_model": str(planned["model"] if running else planned["start_model"]),
		"cap32_autorun": "enabled" if planned["autorun"] else "disabled",
		"cap32_scr_tube": "green" if green else "color", "cap32_statusbar": "disabled",
		"cap32_retrojoy0": "joystick_port1", "cap32_retrojoy1": "joystick_port2"}


## px68k's one tray is the drive this names (SecondDrive, which changes it as disks go in and out).
static func px68k_drive(core: String, systemid: String, drive: int) -> Dictionary:
	if core != SecondDrive.CORE or systemid != "x68000":
		return {}
	return {SecondDrive.OPTION: "FDD%d" % drive}


## The Vita in the room has a touch screen on its face and a touchpad on its back,
## each its own surface: RetroSystem sends the front on port 0's pointer and the
## rear on port 1's (feed_touch_point), and RetroXR's vita3k reads them so under
## "pointer_port2" (RetroXR/vita3k-libretro). Left at the core's default, "l2",
## the rear is port 0's pointer while L2 is held, which a Vita has no L2 for, so
## the back would never be touched. And a handheld is not a PlayStation TV.
## A key the core does not declare (the buildbot's build has no vita3k_rear_touch)
## is ignored. Not yet measured against a game: docs/dev/psvita.md.
static func vita_touch(core: String) -> Dictionary:
	if core != "vita3k":
		return {}
	return {"vita3k_rear_touch": "pointer_port2", "vita3k_pstv_mode": "disabled"}
