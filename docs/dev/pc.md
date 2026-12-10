# The PC: DOS, Windows 3.x and Windows 9x, and the modular tower

The PC is the `pc_tower` model (`Scripts/Objects/system_models/pc_tower_model.gd`, `Scenes/Objects/system_models/pc_tower.tscn`),
shared by every `computer` system (`SystemModelRegistry._COMPUTER_PLATFORMS`), running `dosbox_pure`. This page is the PC's
design record: the plan lives in `TODO - PLAN - PC.md`, the order of work in the four phases below, and what each phase
measured next to it. Add to it as phases land; CLAUDE.md only holds the row that points here.

## Phase 1: the Windows systemids (2026-12-09)

`win`, `win3x` and `win9x` are RomM's three Windows slugs. Each is a `computer` system of its own with the tower for
its model and `dosbox_pure` for its core (a SECONDARY systemid of the core: `secondary_systemids` in
`libretro-core-info/dosbox_pure_libretro.info`, which `Tools/merge_core_info.py` keeps through a refresh and `cp` would wipe).

| id | spawns | why |
|---|---|---|
| `dos` | 3.5" floppy | unchanged (a CD of a DOS game is still a floppy: the table is per system, not per file) |
| `win3x` | 3.5" floppy (`FLOPPY_SYSTEMS`) | Windows 3.x came on floppies |
| `win`, `win9x` | CD-ROM (`DISC_DIAMETERS`, 12 cm) | Windows 95/98/ME installers and apps came on a CD |

Where each id is read: `SystemInfo/<id>.tres`, `MediaDimensions`, `SystemModelRegistry._COMPUTER_PLATFORMS`, `RommPlatforms.SLUG_MAP`,
`SystemIds.FOLDER_ALIASES` (ES-DE's `windows`, `windows3x`, `windows9x` folders, and its IBM `pc` folder, which is `dos`), the
`.info`, `CoreRecommendations`, `SystemMakers`, `RaConsoles.UNSUPPORTED`. `pc_systems_tests` pins them.

Left open on purpose: **no icons** (the Systematic set has no Windows art, so the default draws), and **no ScreenScraper ids**
(unverified: a wrong id scrapes the wrong art; `screenscraper_systems.gd` has none for these).

## What dosbox_pure does when you install an OS (measured 2026-12-09, a real Windows 98 SE install)

"Boot and Install New Operating System" (offered when the content is a bootable CD, or a CD and a bootable floppy) makes a
**dynamic VHD**, not a raw image: `system/dosbox_pure/<content name>.vhd` with `conectix` at the start and the end, a
`cxsparse` header, 2 MiB blocks (a 524 MiB disk was 374 MB in the file). It is formatted FAT32 over 2 GB, sized 8 MB to 64 GB at
install. A `save/dosbox_pure/<content name>.sav` of about 500 bytes sits beside it. "Run Installed Operating System" boots it
later. The core's **OS Disk Modifications** option picks between writing C: into the image (the default) and **Save Difference
Per Content** (the image is never written again and the changes go to the save file; the image must then never be modified,
or the saved differences are unusable).

So the "dynamic hard disk" the PC needs already exists and RetroXR writes no image format of its own.

## Phase 2: the desktop's keyboard and mouse are the PC's (2026-12-09)

Grabbing a PC's keyboard or mouse with the desktop hand gives the machine the REAL keyboard and mouse: every key (WASD
and F3 included), the pointer as relative counts, its buttons and wheel; the crosshair hides, walking is blocked and the
mouse-look stands still. It is the controller's F3 capture (`ScrollLockCapture`) taken further, because a PC reads the whole
keyboard and a pointer. Headsets are untouched (`PcCapture.eligible` is false under XR).

| piece | job |
|---|---|
| `PcCapture` (static) | one state per SYSTEM: the keyboard and mouse plug into the same machine and either one held keeps it. `begin/end/exit`, `register/unregister` (what is plugged in, held or not), `dress_hint/undress_hint` |
| `PcCaptureHub` (a child of the PC while captured) | reads `_input`, AHEAD of every `_unhandled_input` (the hand's clicks and wheel, the mouse-look), and consumes what it takes. Blocks `CHANNEL_DESKTOP_MOVE` (WASD is polled, not an event) |
| `PcExitGesture` (pure) | the way out: see below |
| `RetroKeyboard` / `RetroMouse` | register on plug, `begin` on a desktop grab (`AppPrefs.pc_auto_capture`), `end` on drop/unplug/free; `pc_os_key`, `pc_raw_motion`, `pc_set_button`, `pc_wheel`, `pc_capture_changed` are the hub's doors |

**The way out (both on by default, Options > General, desktop)**: F3 is a key a DOS shell wants (recall the last line), so it
cannot be the toggle it is for a controller. **HOLD F3** one second (the ring round the crosshair the long grab draws; the
crosshair comes back while it fills) lets go; a QUICK F3 is held back until it comes up and then sent as a press of
`TAP_SECONDS`, so the core sees it. **The chord** (Ctrl+Alt, Right Ctrl alone, or none; `pc_exit_chord`) acts when it is let
go with NOTHING typed between, so Ctrl+Alt+Del and Ctrl+C reach the PC and only a clean tap lets go: a key already down, a
key typed meanwhile and a mouse click each make it the PC's (`other_input`). F3 and Scroll Lock start the capture again.
A gamepad's R3 is a synthetic F3 (`DesktopPad`), so it works the same way: tap = the PC's F3, hold = out.

Things that cost something to find: the grabbing click's RELEASE must reach the hand, so the hub takes no mouse event
until every button is up after `begin` (`_armed`); the mouse is taken only when a mouse is PLUGGED IN, otherwise the pointer
stays the player's (look and clicks); with no keyboard plugged in the hub types straight to the machine and keeps its own
list of keys down; everything the PC saw go down is let go of at the end (`release_all`), including on a lost window focus;
the ring and the toggle keys are skipped while `ScrollLockCapture.is_suspended()` (a focused text field).

`pc_capture_tests` (163 checks, mutation-tested: a swallowed tap, a typed key not spoiling the chord, no `release_all`, no
re-arming each turn a case red). OWED: a real DOS/Windows session at a desk (the feel of the mouse speed against the OS
pointer, an actual F3 in a DOS prompt), the ring's look (windowed probe), a headset (not eligible, so nothing changes there).

### Capture, part 2: virtual keyboards, what is seen in the room, the pad (2026-12-10)

- **A key with a character and no keycode** (what a virtual keyboard may send: Android's overlay, Steam's on-screen one) is
  mapped to the US key by `PcVirtualKeys.expand` (capitals and shifted symbols come as Shift down, key down, and the reverse
  on release; a character with no key on a US layout is logged and dropped). Both doors use it: `PcCaptureHub._on_key` and
  `RetroKeyboard._handle_os_key`.
- **A cap must be seen to sink**: a release that comes before `PcCaptureHub.KEY_DWELL` (80 ms) is held back until then
  (`_deliver`), and a strike of the same key while its release is held back sends the release first. `release_all` flushes.
- **The mouse on the desk moves with the real one** (`RetroMouse._desk_follow`, Options "Mouse Moves on the Desk",
  `AppPrefs.pc_mouse_desk_travel`): the visual slides by counts / `sensitivity` metres in its own frame, within
  `DESK_TRAVEL_LIMIT` (15 cm, a mat) and only where a ray finds the desk (it slides along an edge), and drifts back to the
  hand after a second still. The counts the core gets are unchanged. Only while stuck to a surface.
- **The pad as the mouse** (`AppPrefs.pc_pad_mouse`, default `left`): the left stick points (`PcCaptureHub.pad_counts`, the
  pad's own curve), RT / LT click left / right, the right stick still looks (the hub does not consume the pad's synthetic
  mouse events, `SYNTH_DEVICE`), LB lends the right stick to the pointer. `off`: the pad's mouse events (right stick, RT, LT) are
  the PC's mouse as they were.
- **A headset's keyboard** (`AppPrefs.pc_system_keyboard`, Android only): the hub raises Godot's overlay keyboard while it
  lives and puts it away after.
- OWED, on hardware: what Meta's overlay keyboard really sends (keycode? unicode? both? **spike Q1**), Steam Deck's trackpad
  in game mode (it should arrive as relative mouse motion; **spike D1**), the feel of the pad pointer's speed, and a real PC session.

## Phase 3: the PC built from parts (2026-12-09)

A second tower model, **`pc_modular`** ("PC Tower (build your own)", `RetroSystemModelPCModular`, offered on the dos / win /
win3x / win9x cards beside the classic `pc_tower`, which stays the DEFAULT and untouched, so saved rooms do not change). It is
the tower's own shell and sockets with the closed case hidden and replaced by walls, and an empty inside the player fills.

**Data**: `PcPartCatalog` (rows: board / cpu / ram / video / voodoo / sound / cd / floppy35 / floppy525 / hdd; every
`cpu_type`, `cycles`, `sblaster`, `svga`, `voodoo` value is dosbox_pure's OWN, held to the core's vocabulary by `pc_build_tests`)
and `PcBuild` (arithmetic: what a set of part ids is, what is missing as a POST message, which core options and which back-panel
connectors it yields). **Objects**: `PcPart` (a pickable, one scene `pc_part.tscn`, the id picks the body; built in code by
`PcPartLook` with stable node names so a GLB can replace it later). **Where things go** (`PcCaseLayout`, all in the case's frame):
the board stands on the +X wall (its up is the case's -X, so the cards stick out toward the open side); `BoardSeat`, `CdBay`,
`Floppy525Bay`, `Floppy35Bay`, `HddBay0/1` are snap zones under `PcSeats` (group `MOD_ZONE_GROUP`: a save records what is in each);
the board's own sockets (`Cpu`, `Ram<i>`, `Slot<i>`) are zones under the board part, filtered by `snap_filter` (processor class,
SIMM or DIMM, ISA or PCI bus, one video and one sound card at most). The side panel is a `PortCover` on the -X side
(`CoverSlots.on(host).build`); **with it on, every seat and every socket refuses** (`enabled`), and `PcPart.set_sockets_enabled`
carries that to the parts seated in the board. While it is off the case's pointer box is swapped for wall boxes (`OpenWalls`) so a ray reaches the parts.

**What the build does**: `refresh()` reads the seats into a `PcBuild` after every change. `power_gap()` (new hook on
`RetroSystemModel`, asked by `RetroSystem.power_on` before the core starts) returns the POST ("no processor, no memory...") and
the machine does not start; a part pulled while it runs stops it (`[PcModular]` line). `get_forced_core_options()` is the build's
options once whole, so the core runs with the CPU, memory, video, Voodoo and sound card that are in the case (read at load; a
change needs a restart as every forced option). `accepted_media_kinds()` is the drives seated: no CD-ROM, no disc; no 3.5"
drive, no 3.5" floppy. A missing drive's face is a blank plate and its eject key is dead. Connectors live on the cards: the
board brings the PS/2 pair, a video card its VGA, a sound card line out and the game port; a card pulled drops its lead once the
case has settled (2 s after it is built, so a restore seats leads first).

`pc_modular_tests` (233 checks, mutation-tested: seats that never open, an empty `power_gap`, a disc taken with no CD-ROM,
a processor socket that takes anything each turn cases red), `DevTools/models/pc_modular_probe` (windowed; `--build=486|p5|p6`).

**The core's own option table is the oracle** (`DevTools/cores/pc_options_probe`, headless, peeks the installed dosbox_pure and checks every
value any part or memory size can pin): it caught `dosbox_pure_svga = et4000`, which is `svga_et4000` (the binary's strings had the name
without its prefix, so the vocabulary read from them was wrong and every test built on it agreed with it). Memory 4 and 8 ARE offered.
Rerun it after a core update.

**Known estimates and OWED**: every part size and the layout are estimates; the look is primitive boxes. The seats' feel (the
board's capture distance, 5 cm, against the cards) in a headset; Quest cost; a part seated in netplay is NOT announced (a
session boots the host's build only if the host spawns the same parts: same limit as a console stand); the classic card spawn
still makes the classic tower (decision for the owner: make the modular tower the card default and offer prebuilts, Phase 4).
**Prebuilt PCs** (`PcPresets`, tokens `pc_preset:<preset>:<systemid>`, rows at the top of each PC card's peripherals): `dos` (486DX2-66,
16 MB, ISA ET4000, SB16), `win3x`, `win9x` (Pentium III 500, 128 MB, S3 Trio64, Voodoo 8 MB, SB16, 8 GB disk) and `bare`. The spawn
menu sets the `pc_preset` meta on the machine BEFORE it enters the room and the model seats the parts (`install_preset`), the panel
left ON; a machine a save restores has no meta, so nothing is made twice. The rows hold part ids only, so a preset and the same
parts built by hand run the same options (`pc_modular_tests preset/`).

**Blank floppies** (`BlankFloppy`, tokens `pc_blank_floppy:<kind>:<systemid>`, two rows on each PC card): a raw FAT12 image (3.5 inch
1.44 MB, 5.25 inch 1.2 MB, the standard geometry; `fsck.fat -n` accepts both, which is the check that is not the code's own) written
into `<data root>/roms/<systemid>/Blank floppy N.img` and spawned as that disk; a name is never reused, so a disk the player saved
to is never overwritten. `pc_blank_floppy_tests`. OWED: DOS formatting/saving to it in a real dosbox_pure session; whether
dosbox_pure writes the .img back (it should, floppy images are written in place).

## Phase 3.4 / 4: the disk, the RomM sync and the CD burner

## The disk (built 2026-12-10; spikes S1-S3 read from dosbox_pure's source, codeberg.org/schelling/dosbox-pure)

**Two modes, one machine**: a PC with NO hard disk is the "consolized" one (put in a floppy or a disc and it boots, as before); a PC
with a disk seated is a real PC where an OS is installed and stays. Prebuilt rows come both ways (`dos`/`dos_pc`, `win3x`/`win3x_pc`,
`win9x`/`win9x_pc`); they are only shortcuts, the parts come out like any others.

**What the core does (source-verified, not guessed)**: "Boot and Install New Operating System" makes a NEW dynamic VHD at
`system/dosbox_pure/<content name>.vhd` (" (2)" if taken) at a size picked in ITS menu (16 MB ... 64 GB; over 2 GB is FAT32), and
**can be handed no empty disk of ours** (spike S2: the install always creates its own file; the plan's "RetroXR makes the empty
VHD" is therefore NOT possible, so there is no `VhdWriter` and a disk object has NO size: the old sized `hdd_*` rows are `legacy`,
loadable, not offered; one `hdd_disk` is). "Run Installed Operating System" lists every .vhd/.img/.ima in that folder (S1: a .vhd as
CONTENT is mounted as a FAT drive, not booted, so the disk must be in the folder). One content at a time is enough (S3: the
installer CD, or later a game CD, is the content; the disk is in the folder), so no C++ change.

**So a disk object is a FILE moved in and out** (`PcDisks` pure, `PcDiskStorage` the lifecycle, registered on every machine like the
console storages): `HDD part.disk_id` (8 hex, saved with the part) names `<data root>/pc_disks/<id>.vhd`. Before a dosbox_pure start
the seated disks' files are MOVED into the core's folder as `PC Hard Disk <id>.vhd` (a manifest `.retroxr_pc_disks.json` records it);
after the stop they are moved back (retried for 20 s: Windows will not move an open file; a crash is repaired at the next start from
the manifest); an image the core MADE during the run (not in the folder before, not staged) is ADOPTED by a blank disk of the
machine, one each, the rest left where the core put them. **Nothing is copied, overwritten or deleted**: a file in the way is set
aside by name (`(found)`), a disk that cannot be moved stays and is logged, the player's own `.vhd` files in that folder are never
touched (they simply show in the core's list too). `dosbox_pure_bootos_ramdisk=false` is pinned while a disk is seated, so a saved
"Discard" cannot throw an install away. One PC with disks at a time (`busy_elsewhere`: the folder is the core's, shared).
`pc_disk_tests` (54, mutation-tested), `pc_modular_tests` (`preset/`, `roundtrip/` keeps the `disk_id`).

OWED: a Win98 install driven through the room onto a seated disk and booted again (never run: the moves are tested on files, not
against the core, and the first install's real file name and timing are the source's, not measured); adopting the player's EXISTING
install (`Windows 98 SE (Full Boot CD).vhd`) as a disk object needs a UI row and the player's explicit yes (the pure side is `PcDisks.adopt`);
a disk across file systems (rename only: a relocated data root on another volume would refuse to mount, logged).

**RomM sync of the disks** (not built): measured facts only. A real Windows 98 SE install is a 524 MiB virtual disk, 374 MB used, a
dynamic VHD (block size 2 MiB). RomM's save upload takes whole files; RetroXR's upload builds its body in memory with a 30 s timeout
(`romm_http`), so a streamed upload would be needed, and the file must not be read while the core holds it (wait after the stop, as
the Xbox's hard disk does). With the core's "Save Difference Per Content" the disk stays immutable and only the small difference
file would travel, which is the cheaper design; choose after measuring the sizes of a played-in install.

**CD burner / blank CD-R**: not feasible INSIDE the PC. dosbox_pure emulates no CD writing, so Nero and friends have nothing to
write to. What could exist is a burner object in the ROOM (a folder or ISO in, a "burned" disc image out into `roms/<systemid>/`);
it is a separate feature and was not scheduled.
