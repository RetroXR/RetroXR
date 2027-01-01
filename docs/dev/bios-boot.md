# §2d — the BIOS-boot survey

Moved verbatim out of `CLAUDE.md` on 2026-09-18; `CLAUDE.md` keeps the summary and links here.

### 2d. The BIOS-boot survey — a probe that must stay one core per process

`RetroXR/DevTools/cores/bios_boot_probe.tscn` + `Tools/bios_boot_survey.sh` are the provenance
of the `BiosBoot` table, and the only way to refresh it when a core is updated. The
probe reports one core's firmware status, its boot-ROM-ish option keys, and whether it
will start with no content; the survey drives every candidate and prints a table.

```bash
Tools/bios_boot_survey.sh                # every candidate
Tools/bios_boot_survey.sh mgba flycast   # just these
```

**Never loop cores inside one Godot process.** Starting a core with a game info it did
not expect runs code its author may never have exercised, and the extension is built
`-fno-exceptions` with no sandbox: of sixteen cores surveyed 2026-08-20, **six killed the
process** — mgba and parallel_n64 dereference a null `retro_game_info`, and
mednafen_saturn, neocd, dolphin and same_cdi die on a zeroed one. One process per attempt
is what makes a casualty cost one table row instead of the run.

Two things the survey settled that are easy to re-derive wrongly:

- **`supports_no_game` in the `.info` is useless here** — all sixteen candidates declare
  it `false`, yet flycast, pcsx2 (LRPS2) and the Dolphin fork's `retroxr` branch start
  with no content and draw their BIOS menus (measured 2026-09-15). Dolphin's core option
  `dolphin_gc_bios_region` picks which GameCube IPL: `auto` boots the first installed,
  USA then EUR then JAP. Upstream libretro Dolphin cannot start empty at all. The Wii's empty-tray boot is the System Menu in dolphin's NAND,
  chosen by `dolphin_console` — see `wii-menu.md`. The flag is not consulted anywhere; the table records what
  was measured. The installed pcee2 is refused before it is asked, because it does not
  declare `SET_SUPPORT_NO_GAME` to the bridge.
- **The usual mechanism is empty MEDIA, not an empty path.** Only pcsx_rearmed accepts a
  zero-byte image, and it gives the real PS1 BIOS. flycast (gdi/cdi/chd),
  mednafen_saturn, mednafen_pce and neocd all refuse one. mednafen_saturn takes a cue
  over one silent audio track instead (`BiosBoot` `empty_media_track`), which lands in
  the Saturn's CD player; a blank data track gets "Disc unsuitable for this system".

A disc console boots what its drive would read: the disc under a SHUT lid. An open lid,
or a disc taken out while the game ran, boots the BIOS where the table says the core can,
and otherwise refuses with "Lid open" / "No game inserted". Shutting a disc into a BIOS
run restarts the machine on it rather than swapping it in: measured 2026-09-15, neither
pcsx_rearmed's nor mednafen_saturn's BIOS boots a disc swapped in under it (20 s later,
still "Please insert PlayStation CD-ROM" / the CD player), and a core started with no
content has no disc list at all — flycast indexes that empty list when its tray shuts —
so those runs send the core no tray ops.

It **writes the player's real `core_options/`** — a core serialises its whole option set
on shutdown, and a crashed run can leave a key moved (a crashed mgba run flipped
`mgba_skip_bios` to `ON`). The survey snapshots the directory up front and restores it on
exit, including on failure. A probe run by hand does not, so restore by hand or re-run the
survey afterwards.

### The DS and DSi home screens (measured 2026-09-21)

`RetroXR/DevTools/cores/ds_boot_probe.tscn` — windowed, one core per process, against a
THROWAWAY root (`--root=`; it writes that root's `core_options/`). `--opt=key=value`
pins options, `--gba=` loads melonDS DS's Slot-2 subsystem beside `--rom=`, `--press=`
takes `12:touch=x:y` (bottom-screen pixels) as well as buttons, `--options` dumps every key.

| core | empty slot | DSi (`console_mode`) | card listed | GBA listed |
|---|---|---|---|---|
| melondsds | no content (NULL) | DSi Menu | DS + DSi menus | yes, Slot-2 subsystem |
| melonds | zero-byte `.nds` (no SET_SUPPORT_NO_GAME) | DSi Menu (touch mode Touch) | DS + DSi menus | no subsystem |
| desmume | refuses both → "no cartridge" | none | DS menu (`desmume_use_external_bios` + `desmume_boot_into_bios`) | no subsystem |

The menu is in `firmware.bin` and runs on `bios7.bin`/`bios9.bin`, so the rows use
`also_needs` (all-of) beside the any-of `boot_rom`. DS vs DSi is the player's core
option on a DS. A DSi or DSi XL (`RetroSystemModelDSi`) pins `melonds_console_mode=dsi` for its own run, and only when
every file DSi mode opens is there (`DSI_FILES`: the core refuses the load rather than falling back); without them it runs
as a DS and the power-on says which file is missing. At power-off the option goes back to what it was
(`expansion-carts.md` §2j). Not run on a core yet. The DSi's first screen is the health warning; a touch
reaches the DSi Menu, whose card-slot icon sits next to System Settings.

Three traps found on a REAL data root that a fresh probe root hides:

- **The NULL no-content flag raced.** `Libretro.SetNoContentPassesNull` wrote a global
  the emulation thread read LATER, after `system.gd` had already put it back to false,
  so every no-content start got a zeroed struct. xemu takes either, which hid it;
  melonDS DS says "Loaded an empty file as content". `Wrapper::StartSubsystemContent`
  now latches it per run.
- **melonDS DS saves `melonds_firmware_nds_path = "/notfound"`** when first run with no
  firmware, and keeps it after the files arrive ("Oh no! melonDS DS couldn't start").
  The row pins both firmware paths to the standard names.
- **`system/melondsds/melonDS DS/wfcsettings.bin`** — the built-in firmware's "melonAP"
  Wi-Fi profile from such a run — is merged into real firmware and the menu dies
  (ARM9 "PC in non executable region 00800204", white screen; control leg: same
  `firmware.bin` boots without it). The row's `retire_files` renames it to
  `.retroxr-retired` before the boot. melonDS DS also REWRITES `firmware.bin` on
  shutdown, so a crashed run leaves the merged state behind — restore the dump.

### The PSP's XMB (measured 2026-12-22)

PPSSPP 2.0 (2026-12-09) and later runs Sony's own XMB: **any content whose file name is
`vshmain.prx` boots it**, on every front end, with no option to set. The NAND comes from a
game disc that carries an updater (below), or from PPSSPP's own app: its `PSP/NAND` folder copied to
`<data root>/libretro/save/ppsspp/PSP/NAND`. Measured with firmware 2.81.

The row is `save_media`: a file of the installed firmware, in the core's SAVE folder, handed over as
the content of an empty machine. `save_media_needs` (`vsh/etc/version.txt`) tells an install from a
NAND that holds only fonts. With it missing the PSP says "no game", as before. The shell is the
machine's `rom_path` once it has run, so everything that asks "is there a game" goes through
`BiosBoot.is_empty_media` (`boot_disc_path` for a machine with no loader). A session is refused it
(`net_boot_spec`): the NAND, its settings and the memory stick are the player's own.

**Starting a game FROM the XMB needs RetroXR's PPSSPP branch** (`RetroXR/ppsspp`, `retroxr`,
five commits on v2.0.2, all in `libretro/` but one in `Core/PSPLoaders.cpp`). The XMB asks the front end to boot the game
(`PSP_RequestBoot`) and the libretro front end never looked, so it stayed on the PSP logo for good.
With the branch the game boots, a game that exits goes back to the XMB, and a reset goes back to the
XMB too. The games listed are the UMD in the drive, the `.iso` / `.cso` files in
`save/ppsspp/ISO/` and the folders in `PSP/GAME/`, NOT RetroXR's own `roms/psp`.

**The UMD drive is live in the XMB** on that branch, which has libretro's disc control: a UMD shut
into a PSP in its XMB appears in the Game column, and opening the door takes it away, with no
restart (`SystemTray.shell_reads_drive`). On a core without disc control, and for a UMD in a
`.zip`, which only a power-on unpacks, the PSP is restarted on the disc as before. The running
core's own answer decides, because the `.info` still says `disk_control = "false"`; it comes some
frames after the start, so a door already open by then is told to the core when it does
(`on_disk_control_ready`). In a GAME an opened door says nothing to the core: only another disc does.

**Switched on with a UMD in, a PSP starts the game.** The branch's core option "Start in the XMB"
(`ppsspp_start_in_xmb`, off, the player's own: nothing pins it) starts the XMB with the disc listed
instead. With no firmware installed it starts the game and logs why. A session pins it off
(`session_options`), the NAND being each player's own.

**Firmware 2.81 auto-starts a UMD it finds at power-on whatever `umd_autoboot` says** (it read the
value, 0, 24 times and started the disc all the same; holding R does not stop it). What stops it is
being told that it comes back from a game: 0x400 bytes of vshmain args with the word at 0x40 set,
which is what it passes itself. Blank args and the 0x20 byte form do not. The branch passes them when
`umdAutoboot` is explicitly false. Only 2.81 was measured.

**PPSSPP installs a game disc's own firmware by itself** (`bAutoUpgradeFirmware`): starting Ace
Combat X on a root with no NAND left a complete 2.81 with its XMB. So most players get one by playing.

| leg | result |
|---|---|
| v2.0.2 as released, a game started from the XMB | PSP logo, still there 26 s later |
| branch, Vulkan and OpenGL: Ace Combat X | boots to its opening |
| branch, Vulkan, OpenGL and D3D11: a program that exits at once | back in the XMB |
| branch, Vulkan: reset in the game | the XMB |
| branch, Vulkan: a game started the ordinary way, and reset | as before |
| branch, Vulkan and OpenGL: UMD in, out and in again in the XMB, then started | listed, gone, listed, boots |
| branch, Vulkan: "Start in the XMB", the game started, then reset | XMB with the disc, game, XMB with the disc |
| branch, Vulkan: a program that exits, with a UMD in the drive | back in the XMB, the disc not started |
| branch, Vulkan and OpenGL: another disc put in during a game | the game plays on |
| v2.0.2 as released, a UMD put in during the XMB (`--stock`) | restarted on the disc |

`ds_boot_probe` drives it (`--rom=<…>/vshmain.prx --press=10:down,12:b,17:b`, Cross is `b`;
`--reset=30`, `--disc=12:<image>`, `--disc=18:eject`); `psp_xmb_room_probe` is the machine object
(`--umd=<image>` for the drive), with `--expect-off` on a root with no NAND
as its control. **Give a probe on this machine 300 s**: the mods take up to 45 s to mount before the
probe's own clock starts, and a 110 s `timeout` cut runs short in a way that looked like the core
hanging. OWED: a Quest, a headset, a game that really asks for a second UMD, firmware other than
2.81, a UMD Video, and savestates across the XMB and a game started from it.

### The Atari 800XL and 520ST (2026-12-24)

**The 800XL needs no file.** atari800 carries AltirraOS and Altirra BASIC and uses them for every ROM
it does not find (`rom_in_core`); all of its `.info`'s ROMs are optional, in `system/atari800/`. With
nothing in it the machine starts to BASIC (`empty_options`: `atari800_internalbasic` enabled), and with
a game the option goes back to `auto`. Both are pinned, since the core saves its options.

**The 520ST needs `system/hatari/tos.img`** and does nothing without it, disk or no disk: hatari reads
it once as it starts, and has no OS of its own. The `.info`'s md5 is one version's of many (1.02 US),
so the row says `any_dump`: a file that does not match counts as there, and TOS 1.00 to 1.04 of any
language, or EmuTOS (free), will do. Without the file the machine does not switch on and says why.
With it and no disk, the ST's own desktop. Both rows measured with the core's own ROMs and with
`DevTools/cores/atari_test_media.py`'s `tos.img`, a test program: no real TOS was tried.

**The Amstrad CPC needs no file**: cap32 has the 464's, the 6128's and AMSDOS's ROMs inside
(`rom_in_core`) and starts to BASIC with nothing in it. How it is made a 464 with a disc interface is in
expansion-carts.md.

**The NEC PC-9801 needs no file, as np2kai's source reads** (`rom_in_core`, no content): it has a BIOS of
its own and starts with nothing in it. Its five files (`font.bmp`, `FONT.ROM`, `bios.rom`, `itf.rom`,
`sound.rom` in `system/np2kai`) are all optional; without a font file Japanese text may be blank. **None of
this has been run**: no np2kai core was on the machine it was written on.

**The Sharp X68000 needs two files**, `system/px68k/keropi/iplrom.dat` and `keropi/cgrom.dat` (`also_needs`):
px68k has neither inside. With them and no disk it starts to its own request for one (an error message on the 1.0 ROM). The
files' check and the start were run on the real core, 2026-12-27.

**The FM TOWNS needs its ROMs, as Geartowns' source reads**: `FMT_SYS.ROM`, `FMT_DOS.ROM`, `FMT_FNT.ROM` and
`FMT_DIC.ROM` in `system/geartowns`, and `FMT_F20.ROM` if there is one. With them it starts with nothing in it
(row `geartowns/fmtowns`). **None of this has been run**: the core was read, not run.

### The MSX: blueMSX's machine profiles (2026-12-25)

blueMSX's `bluemsx_msxtype` is the name of a folder in the `Machines/` of its system folder, taken
unchecked. **A profile whose ROM files are missing loads and then its first frame never returns**, and
"Auto" picks an MSX2+ for any content and an SC-3000 for none, so a machine is never left on it.
`MsxMachine` writes profiles of its own (`Machines/RetroXR .../config.ini`, text only) and names one
only after finding every ROM in it, by size, whatever the file name's case.

| for | first | then | then |
|---|---|---|---|
| MSX | `Machines/MSX - Sony HB-75P/75pbios.rom` (and `75pnote.rom`) | `Machines/Shared Roms/MSX.rom` | C-BIOS |
| MSX2 | `Machines/Shared Roms/MSX2.rom` and `MSX2EXT.rom` | C-BIOS MSX2 | an MSX, unless the game says MSX2 |
| the drive | `hbd-50.rom`, beside the HB-75P's or in `Shared Roms` | `Shared Roms/PHILIPSDISK.rom` | |

C-BIOS has no BASIC, disk ROM or cassette routines: **cartridges only**. A disk or a tape with only
C-BIOS, a disk with no disk ROM, an `.mx2` with no MSX2 BIOS and a machine with nothing at all are each
refused with a card that says which file is wanted. The profiles name a PAL picture chip and
`bluemsx_vdp_synctype` is pinned to 50 Hz (50.16 frames a second measured).
