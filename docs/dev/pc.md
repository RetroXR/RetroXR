# PC (IBM Compatible)

The Systems menu offers one modular tower for all entries in `SystemIds.PC_MEDIA`, under two tiles: "DOS" (its name before the modular PC, back since 2026-12-26; the machine itself is "PC (IBM Compatible)") for DOS and
Windows, and ScummVM's own (since 2026-12-26: folded into the PC's it read as removed), whose card is the PC's. Keep the library IDs
`dos`, `win`, `win3x`, `win9x` and `scummvm` when searching for games, syncing with RomM or resolving
save paths. The old folder aliases still belong to their original libraries. A saved closed PC gets
a populated modular case. A legacy ScummVM core selection becomes the machine’s ScummVM override.

The fitted drives determine what the computer accepts. Both Desktop and XR use the same snap filters.
An installed 3.5-inch drive accepts floppy images even on Windows machines whose default medium is a CD.
The CD and floppy can be present together. The Media tab selects which object owns the save actions.
Room records keep the first object under `cartridge` and the other under `pc_extra_media`.

Deleting the tower through Trash removes the fitted parts, including the motherboard’s socketed
components. The CD, floppy and any hard disk backed by an image stay loose in the room. A blank
disk can already have an ID, so `PcDiskStorage.has_image` checks the VHD and the mount or install
manifest. A room unload skips this deletion policy. Loose spare parts are unaffected.

RomLibrary already selects the target marker inside a ScummVM folder. PcBoot recognizes that marker
from the core database. For ZIP files it uses `RomCompat.evaluate` to check the archive for a marker. With an installed OS,
the BIOS lists the adventure alongside DOS games and normal boot. Only choosing the adventure starts
ScummVM. DOSBox never mounts a ScummVM target as a disk image. The System tab stores separate choices in `core_name` and
`scummvm_core_name`. Options uses each core’s own settings file and sends live changes only to the
running core. Debug shows both selections and the active core’s runtime data.

## Software libraries

The three Windows IDs are secondary systems in `libretro-core-info/dosbox_pure_libretro.info`.
Use `Tools/merge_core_info.py` when refreshing that file to keep these mappings.

| id | spawns | why |
|---|---|---|
| `dos` | 3.5" floppy | floppy images and archives are floppies; a CD image (iso cue chd mdf nrg) is a disc, for the PC's tray (`MediaForm.EXTENSIONS`) |
| `win3x` | 3.5" floppy (`FLOPPY_SYSTEMS`) | Windows 3.x came on floppies |
| `win`, `win9x` | CD-ROM (`DISC_DIAMETERS`, 12 cm) | Floppy images override the CD default |
| `scummvm` | CD-ROM | The game folder contains a target marker |

Where each id is read: `SystemInfo/<id>.tres`, `MediaDimensions`, `SystemIds.PC_MEDIA`, `RommPlatforms.SLUG_MAP`,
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

Not the PC's own: the real keyboard and mouse reach a PC through upstream's `PhysicalKeyboard` and `PhysicalMouse`
(F3 / Scroll Lock at a computer, `docs/dev/desktop.md`), as for every keyboard machine.

## Phase 3: the PC built from parts (2026-12-09)

A second tower model, **`pc_modular`** ("PC Tower (build your own)", `RetroSystemModelPCModular`, offered on the dos / win /
win3x / win9x cards beside the classic `pc_tower`, which stays the DEFAULT and untouched, so saved rooms do not change). It is
the tower's own shell and sockets with the closed case hidden and replaced by walls, and an empty inside the player fills.

**Data**: `PcPartCatalog` (rows: board / cpu / ram / video / voodoo / sound / cd / floppy35 / floppy525 / hdd; every
`cpu_type`, `cycles`, `sblaster`, `svga`, `voodoo` value is dosbox_pure's OWN, held to the core's vocabulary by `pc_build_tests`)
and `PcBuild` (arithmetic: what a set of part ids is, what is missing as a POST message, which core options and which back-panel
connectors it yields). **Objects**: `PcPart` (a pickable, one scene `pc_part.tscn`, the id picks the model, dressed by
`PcPartLook`: "The parts' models" below). **Where things go** (`PcCaseLayout`, all in the case's frame):
the board stands on the +X wall (its up is the case's -X, so the cards stick out toward the open side); `BoardSeat`, `CdBay`,
`Floppy525Bay`, `Floppy35Bay`, `HddBay0/1` are snap zones under `PcSeats` (group `MOD_ZONE_GROUP`: a save records what is in each);
the board's own sockets (`Cpu`, `Ram<i>`, `Slot<i>`) are zones under the board part, filtered by `snap_filter` (processor class,
SIMM or DIMM, ISA or PCI bus, one video and one sound card at most). The side panel is a `PortCover` on the -X side
(`CoverSlots.on(host).build`); **with it on, every seat and every socket refuses** (`enabled`), and `PcPart.set_sockets_enabled`
carries that to the parts seated in the board. While it is off the case's pointer box is swapped for wall boxes (`OpenWall*`, direct children of the area, or they are no shapes at all) so a ray reaches the parts, and the machine's BODY, one box, is
marked `InteractionResolver.POINTER_BY_AREA` so the desktop's crosshair passes it too (before 2026-12-26 every seated part answered as the PC on a
desktop; a headset's laser meets no body). `pc_modular_tests aim/`.

**What the build does**: `refresh()` reads the seats into a `PcBuild` after every change. `power_gap()` (new hook on
`RetroSystemModel`, asked by `RetroSystem.power_on` before the core starts) returns the POST ("no processor, no memory...") and
the machine does not start; a part pulled while it runs stops it (`[PcModular]` line). `get_forced_core_options()` is the build's
options once whole, so the core runs with the CPU, memory, video, Voodoo and sound card that are in the case (read at load; a
change needs a restart as every forced option). `accepted_media_kinds()` is the drives seated: no CD-ROM, no disc; no 3.5"
drive, no 3.5" floppy. A missing drive's face is a blank plate and its eject key is dead. Connectors live on the cards: the
board brings the PS/2 pair and the game port, a video card its VGA, a sound card line out; a card pulled drops its lead once the
case has settled (2 s after it is built, so a restore seats leads first).

`pc_modular_tests` (233 checks, mutation-tested: seats that never open, an empty `power_gap`, a disc taken with no CD-ROM,
a processor socket that takes anything each turn cases red), `DevTools/models/pc_modular_probe` (windowed; `--build=486|p5|p6`).

**The core's own option table is the oracle** (`DevTools/cores/pc_options_probe`, headless, peeks the installed dosbox_pure and checks every
value any part or memory size can pin): it caught `dosbox_pure_svga = et4000`, which is `svga_et4000` (the binary's strings had the name
without its prefix, so the vocabulary read from them was wrong and every test built on it agreed with it). Memory 4 and 8 ARE offered.
Rerun it after a core update.

**Known estimates and OWED**: the boards' layout is an estimate (the parts are modeled at their real sizes). The seats' feel (the
board's capture distance, 5 cm, against the cards) in a headset; Quest cost; a part seated in netplay is NOT announced (a
session boots the host's build only if the host spawns the same parts: same limit as a console stand); the classic card spawn
still makes the classic tower (decision for the owner: make the modular tower the card default and offer prebuilts, Phase 4).
**Prebuilt PCs** (`PcPresets`, tokens `pc_preset:<preset>:<systemid>`, rows at the top of the PC card's peripherals): `dos` (486DX2-66,
16 MB, ISA ET4000, SB16), `win3x`, `win9x` (Pentium III 500, 128 MB, S3 Trio64, Voodoo 8 MB, SB16, 8 GB disk) and `bare`. The spawn
menu sets the `pc_preset` meta on the machine BEFORE it enters the room and the model seats the parts (`install_preset`), the panel
left ON; a machine a save restores has no meta, so nothing is made twice. The rows hold part ids only, so a preset and the same
parts built by hand run the same options (`pc_modular_tests preset/`).

**Blank floppies** (`BlankFloppy`, tokens `pc_blank_floppy:<kind>:<systemid>`, two rows on the PC card): a raw FAT12 image (3.5 inch
1.44 MB, 5.25 inch 1.2 MB, the standard geometry; `fsck.fat -n` accepts both, which is the check that is not the code's own) written
into `<data root>/roms/<systemid>/Blank floppy N.img` and spawned as that disk; a name is never reused, so a disk the player saved
to is never overwritten. `pc_blank_floppy_tests`. **A 1,228,800 byte raw image is the 5.25 inch disk** on every PC library
(`MediaForm.kind_for`, by size: only that disk held it), blank or not; every other raw image stays a 3.5 inch one, 360 KB dumps
included. **Each floppy drive has a slot of its own** (`FloppySlot`, `Floppy525Slot`) and takes its own size of disk only; no prebuilt
PC comes with a 5.25 inch drive. The core reads one floppy drive, so a second floppy is refused while the other drive has one
(`RetroSystem._floppy_elsewhere`). `pc_modular_tests floppy525/`. OWED: DOS formatting/saving to it in a real dosbox_pure session; whether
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


## Phase 5: the tower itself, the BIOS screen, the sounds and the manual (2026-12-10)

The PC card offers one tower, `pc_modular`. The closed `pc_tower` still serves the computers
in `_SHARED_TOWER_PLATFORMS`. `SpawnMenuController._give_default_pc` uses `PcPresets.default_for`
to populate a newly spawned machine. Saved closed PCs get a diskless preset so they can still
boot their original media. See `pc_modular_tests` for registry and room restore coverage.

**Every piece in the case is a real part**: the shell's own bay plates (`Bay35Blank`, `Bay525Blank`) are hidden (`SHELL_BLANKS`) and a missing
drive's front is a plain plate of the tower's own plastic (`Blank_<kind>`); the old dark "cage" slab (it stuck out of the roof) is gone. The
**power supply** is a black block on the floor at the back behind the mains inlet (`OpenCase/PowerSupply`, `PSU_SIZE`/`PSU_AT`), the case's own, not a
part, not removable. **The spare bay** (`ExtraBay`, `PcCaseLayout.EXTRA_*`, the gap between the 5.25 and the 3.5 inch bays) takes a second CD-ROM
or floppy drive (`snap_filter` on kind); its seat is moved in depth when a drive is in so the drive's front stands at the fascia whatever its
depth. It counts in the build's `drives`, but **media is still read through the main drive of each kind** (the shell has one tray and two
floppy seats): a second drive is hardware, not a second slot. **Two hard disks** were already two bays (`HddBay0/1`); the core lists every disk
in its folder. `pc_modular_tests front/ extra/ ports/ reach/`.

**Parts**: a loose part is taken from anywhere on its body (`PcPart.give_reach`: a body-sized `reach_box` on the seat's snap zone, the
zone's ball grown to hold it; the board's zone yields to the parts seated in its own sockets, `_board_gate`); a part is named for what it
is ("CPU Intel Pentium III 500"), not "RigidBody3D". **The connectors live on the parts and show wherever the part is** (`PcPartLook.connector`):
on the board's back edge the game's own socket models (the PS/2 jacks) and procedural D-subs, mouth toward -Z; on a card's bracket the
card model's own sockets, a `Port_<connector>` holder standing at the model's `Out_*` marker. They are MODELS, not ports: a lead is not plugged into a loose
card (the case's back panel still owns the working sockets and shows each only while the part that brings it is in).

**The BIOS screen** (`PcPost` text, `PreCoreScreen` the picture, `RetroSystem._run_pre_core_screen`, the model's `pre_core_lines`): between the
power-on checks and the start of the core (before anything is staged) the sets that are sent the machine's picture get a black text screen
(DejaVu Sans Mono, 80 x 25, a SubViewport redrawn only per line) typed out in about three seconds: the board, the processor, the memory, the
cards, what it detects on each drive, and then **"Hard disk <RETROXR VHD-id (size)> found. Booting in normal mode"** with a disk seated or
**"Hard disk not found, booting <media> directly"** without one (media = the file's name, or the DOSBox Pure menu). `get_video_texture()` returns it
while it shows; switching off during it cancels the start (`power_off` while `_post_running`). Not used on the netplay start (`net_start_core` never
reaches `power_on`) and not on `core_start_stand_in`. The text is RetroXR's own (no vendor's name). `pc_post_tests`.

**Sounds and drive lights.** The beep, fan and floppy calibration at POST use the original recordings.
The floppy check runs with an empty drive too. The CD tray keeps its own open and close sounds.
`PcSfx.DriveVoice` plays a separate recorded attack and sustained loop per drive. The WAV importer sets the loop
points in frames. `Tools/audio/cut_drive_reads.py` prepares the crossfaded loop and the release from each source.
The two floppy sizes have their own lens, the CD has its own and both HDD bays share the amber case light.

On Linux and Android the archive extension exposes `DiskReadMonitor`. `PcDiskStorage` polls every 60 ms while
images are mounted, watching the active files (including D:, CUE tracks and staged floppy aliases) for `IN_ACCESS`.
ScummVM uses the files beside its marker. Replacing or ejecting media drops that drive's watch.
Read bursts extend the current voice and blink its lamp every 85 ms. After 180 ms of inactivity for an HDD,
260 ms for a floppy or 420 ms for a CD, the lamp goes dark and the recording crossfades to its release in 65 ms.
Other platforms play the boot read only. Reads served entirely from emulator memory do not generate file events.

**The manual** (`PcManual`, `SimplePdf`): the PC Building Manual is a seven-page PDF the game WRITES (a minimal PDF writer, base-14 fonts, one drawn
figure; plain ASCII) into `user://manuals/` when the spawn row `pc_manual` is used and spawns as an ordinary PDFBook, so no file ships and the
export filter is untouched. It explains the parts, the assembly, the two modes, BIOS messages and ScummVM game folders, markers and ZIP files. `pc_post_tests manual/` (the book's own
renderer opens it).


## What the PC boots (2026-12-10)

The BIOS screen now runs BEFORE the core's start is refused for want of a media, and the machine decides (`PcBoot`, pure):

| hard disk with an OS | media in a drive | what boots | the BIOS says |
|---|---|---|---|
| yes | any | **the OS** (the media is ignored) | "Hard disk X found. Booting in normal mode" |
| no (none, or a blank one) | yes | the media (the install, DOS, a game) | "Hard disk X found, no operating system on it. Booting M directly" / "Hard disk not found, booting M directly" |
| no | no | **nothing**: the error screen is held 6 s, the PC stays off, a toast says "No boot media" | "Boot error: no operating system on the hard disk and no media inserted." / "Insert a floppy disk or a CD-ROM, then switch the PC on again." |

"Has an OS" = the disk object's file in `pc_disks/` exists, is 7 MiB or more and a whole number of 512-byte sectors (what the core would list as a
boot image; an install adopted by the disk, `PcBoot.has_os`). **How the OS is started without the core's menu**: dosbox_pure remembers "Run
Installed Operating System" in an `AUTOBOOT.DBP` file inside the content's save (`<save dir>/<content name>.pure.zip`, line 1 `O*<image name without
.vhd>`; source: `dosbox_pure_run.h` `ReadAutoBoot`/`WriteAutoBoot`). So an OS boot hands the core a **stub content of ours** (`<core root>/temp/RetroXR PC
Boot.zip`, one note in it) and `PcDiskStorage._note_os_boot` writes that save naming the staged disk (`PC Hard Disk <id>`). Stub and save are RetroXR's
alone (rewritten every run); no media or save of the player's is touched. `RetroSystem.power_on` asks the model's `boot_plan` right after the hardware
check, swaps `rom_path` for the stub on an OS boot, and runs the error screen (`_run_pre_core_screen(true)`) when there is nothing to boot; `_post_media`
keeps what the player had in the drive for the screen's words. `pc_boot_tests` (52; mutation-tested: plan, stub swap, boot note).

OWED: **the real core.** The AUTOBOOT mechanism is read from the source, not run (the Linux extension here is stale: `SetSaveRegion*` missing), so a
real Windows install booted from its disk with no media in the drive is the thing to try first. If the core ignores the note it shows its own menu,
where "Run Installed Operating System" lists the staged disk. With an OS on disk and a media in the drive the media is NOT readable from that
system (one content at a time); a second drive's media likewise.


**A computer has no composite video (2026-12-10):** the case's own RCA row and its legend are always hidden, no card lists `composite_out` (CGA / Hercules / EGA now carry a `vga` D-sub, the nearest thing the room draws), and `PcPartLook.connector` has no RCA branch. **The back wall draws nothing of its own (2026-12-10).** The connectors and their silkscreen icons are the PARTS' (`PcPartLook.connector` / `.glyph`): the board's sit on a steel strip (`IoBlock`) at the TOP of its back edge (keyboard, mouse, then the game port; `IO_KEYBOARD_X`), a card's on its bracket, and they stand 1.5 mm proud of the wall, mouths outside (`PcCaseLayout.BOARD_AT.z`: the board's back edge on the wall's outer face). The case keeps only the plug ZONES, and `RetroSystemModelPCModular._follow_connectors` stands each on its part's connector (`_authored_pose` remembers where the scene put it, the authored standoff from `BACK_FACE_Z` is kept, a seated plug is carried along; it re-reads for `FOLLOW_SECONDS` after every change, because a part is carried into its seat). The shell's PS/2 meshes, the zones' own jack models and the wall's glyph labels are hidden; the fan grille moved to the other side (`FAN_SHIFT_X`). The composite (RCA) row is still the case's own. `pc_modular_tests` `gap/`; stills 6, 10, 11, 12, 14 of `pc_modular_probe`. A card seated with a lead in it, a saved room from before this and the headset OWED.

**The CD tray and the floppy drive are two slots (2026-12-10).** The CD-ROM is the machine's disc drive on EVERY platform: `RetroSystemModelPCModular.disc_loader()` is `LOADER_TRAY` and `forces_disc_loader()` makes `SystemTray.build` take it even where the platform has no disc loader (DOS, Windows 3.x), so the tray is the general `SystemTray` / `MediaTray` (EJECT, gating, seating, spin, core disk control, save, netplay) with no PC copy of any of it. On a floppy platform the floppy drive is a SECOND slot beside it: the model builds `FloppySlot` (a copy of the primary zone at the platform's floppy seat), says which medium goes there (`secondary_media_zone`: floppy kinds) and `RetroSystem.attach_secondary_slot` listens to it. **The machine reads ONE medium at a time**: while the floppy holds one, `_cartridge_slot` IS that zone (so the seat animation, collision lending, save and netplay read the right one) and goes back to the tray's when it leaves; each drive refuses while the other holds a medium, and `restore_cartridge` routes a floppy to its zone. `SystemTray.seated_disc_path()` is only what is IN the tray (`content_in_other_drive()`), so an open tray does not block a floppy boot. A CD image is a disc on the floppy platforms too (`MediaForm.EXTENSIONS` rows for `dos` / `win3x`: iso cue chd mdf nrg; before, a DOS list's Windows ISO spawned as a floppy and no tray took it). Both tray moves make the tray sound (`play_open` / `play_close`). The loose CD drive part draws its dark opening (without it a spawned drive was a bare rectangle) and `PcPart._dress_opening` hides it once the part is seated, so the tray's plate shows and no black hole is left. **A Windows or DOS disc fits any PC**: a machine keeps its own systemid, but `RetroSystemModel.also_takes_media_of()` (the modular PC: dos, win3x, win, win9x) widens `accepts_media`'s gate, because the same ISO is listed under `dos` and `windows9x` and a disc of the "other" system was refused without a word. `pc_modular_tests tray/`. Owed: a real boot from a CD or a floppy on a DOS PC through the new slots, netplay, a restored room with a disc / floppy in a DOS PC, headset.

## SELinux and the dynamic CPU core (2026-12-10)

**The Windows 98 installer killed the whole app at its disk size menu** (three identical coredumps in one day: SIGSEGV, SEGV_ACCERR,
rip on a heap page, ONE core frame under it at the same offset). The journal had it: `AVC denied { execheap }`. dosbox_pure's "auto" CPU
core uses the DYNAMIC recompiler for protected mode (Windows 9x, its installer), which keeps its code cache on the heap and makes
it executable; Fedora's SELinux, enforcing with `selinuxuser_execheap` off, refuses, and the first compiled block faults. DOS in real
mode (the interpreter) never met it, which is why only the installer did. **`ForcedCoreOptions.dosbox_cpu_core`** pins
`dosbox_pure_cpu_core = normal` (the interpreter) when `/sys/fs/selinux/enforce` is 1 and `/sys/fs/selinux/booleans/selinuxuser_execheap`
reads 0 (Linux only, read once, one `[Core]` warning): slower, and it runs. The cure that keeps the speed is the player's:
`sudo setsebool -P selinuxuser_execheap 1`. `pc_build_tests selinux/` holds the policy reading (the pin is the machine's own, so the
suite checks the pin FOLLOWS it, not that it is on). OWED: a Windows 98 install through the interpreter at 500000 cycles (speed
unmeasured), and the same install with the boolean on.

## The parts' models (2026-12-25)

All 35 parts wear models made in RetroXR-models (`generic/pc-boards`, `pc-processors`, `pc-memory`, `pc-cards`, `pc-drives`), brought to
`imported-assets/pc_parts/<id>/` by that repo's `common/boardkit/export_retroxr.py`: **never edit a file there, and re-run it after a
change**. Most of a card's or a stick's face is a CC BY-SA photograph of the real one: `LICENSE-pc-parts.md` beside them and the About
panel must keep crediting them. A new file's `.import` is set by hand as the others' are (the pictures streamed, the ORM ones High
Quality; the GLBs with no LODs of Godot's).

- **Three levels by distance** (`PcPartLook.LEVEL_ENDS`: 1.2 and 2.6 m), one material a level. What moves on a drive (`Eject`, `Latch`,
  `Led`, `Opening`, `Tray`) is the closest level's at every distance.
- **A shut case draws nothing of its insides** (`RetroSystemModelPCModular._hide_insides`, `PcPart.set_shut_in`). The exporter splits each
  model where the case's wall is: a card's `Bracket`, a board's `IoBlock` (the plate round its sockets) and a drive's `Face` stay; `Board`,
  `Card`, `Processor`, `Module`, `Body`, the disks and the case's own insides (below) are not drawn until the panel is off. A Windows 9x PC in
  `pc_modular_probe`: 182,000 triangles open, 34,000 shut, before the case had its cables. A part that leaves a shut case is whole again.
- **An ISA card's parts are on its +X side and a PCI card's on its -X side**, so a PCI slot stands 13.6 mm over
  (`PcCaseLayout.PCI_SHIFT`) or an ISA card beside a PCI one stands in it. The board models have the same numbers
  (`generic/pc-boards/layout.py`): change both.
- **The front has open bays** (`tower_bezel_open.glb`, `Tools/glb/open_pc_bezel.py`): the shell's bezel is a plate right behind the drives'
  faces, and it filled their slots. An empty bay, the spare one included, wears a `Blank_<kind>`.
- **A plain color is a 64 pixel cell in a band under each sheet** (the exporter makes it): beside the photographs it took on their green from
  across a room.
- **EJECT is the seated CD drive's own key**: the machine's button stands there and wears its mesh (`_place_eject_button`), the drive's copy
  put away meanwhile.
- `pc_modular_tests` `shut/` `parts/` `ports/`; `DevTools/models/pc_modular_probe` (windowed, `--build=486|p5|p6`). Quest and headset OWED.

### The case's insides: steel, power supply, cables (2026-12-25)

`PcCaseInsides` (`Scripts/Objects/pc/pc_case_insides.gd`) draws RetroXR-models' `generic/pc-case`: the bare steel with the drive cage, the power
supply and the cables. **All three models are in the CASE's own frame, so the game places nothing**, and a cable runs from a header of the
boards to a drive's connector: move a seat (`PcCaseLayout`), a header (`generic/pc-boards/layout.py`; the three boards have IDE and floppy
headers at the same places) or a drive's connector, and the cables must be built again.

- **A cable is one node, drawn while what it joins is seated** (`cables_for(seated)`, pure; `RetroSystemModelPCModular._apply_cables` calls it
  from `refresh()`). CD-ROMs hang on the second IDE header, disks on the first, every floppy drive on one ribbon (`FddMid...` + `FddHop...`,
  its wires crossed before the last drive). A drive with no board has no cables. An AT board has its two plugs and a mains switch on a cable,
  the Pentium II/III board the ATX plug and no such cable.
- **They are models, not `VerletRope` cords**: nothing in the case moves them and nobody plugs them.
- Visual only: no collision, so a hand reaches the seats through cage and cables as before.
- The soft shadows are the models' vertex colors. A shut case draws none of it (`set_shut`): in `pc_modular_probe` 281,000-323,000 triangles open
  (every pass counted), 35,000-36,000 shut.
- `pc_modular_tests cables/` (every set of parts there can be has its cables in the model). Quest and headset OWED.

### The case's outside (2026-12-25)

The modular PC's cover, back, removable side and bay plates are one model, `pc_shell` (RetroXR-models `generic/pc-case`, in the case's frame),
put up by `RetroSystemModelPCModular._build_shell`. The front is still the shared tower's bezel, and the classic tower is untouched.

- `Cover` and `Back` are the case's. **`Panel` is never drawn by the case**: `_dress_panel` copies it onto the side panel's own part, which
  still has its plain block (hidden) for a size. Each `Blank_<kind>` is shown while its bay is empty.
- The tower scene's `FanGrille`, `FanHole`, `Screws` and `PowerInletVisual` are hidden: `Back` draws its own.
- **The mains inlet and the monitor outlet come from RetroXR-models' `common/boardkit/iec.py`**, a faceted builder on the sizes of
  `common/iec_inlet.py` (the game's own is `ConnectorShapes.iec_inlet`). A plug's origin is the inlet's mouth (power.md), so `PowerInlet` moves to
  `INLET_MOUTH_Z`: change the collar and that number together.
- The outlet and the red 115/230 V selector are drawn only: neither does anything.
- **The rocker beside the selector is the PC's main switch** (2026-12-26, `_build_supply_switch` over `RetroSystemModel.build_main_power_rocker`,
  power.md): off, the PC has no power whatever is plugged in, so the front button is refused and a running PC goes off; on again, it waits for the
  front button. It starts ON (a room saved before it had one too), and is saved and synced as any lever. `PowerRocker` is a node of the model's own
  at the two near levels, drawn FLAT, both hung on one pivot; the far level has it painted. The cap stands out of the case's box, so
  no pocket is carved for the laser. Its size is an estimate. `pc_modular_tests supply/`. Headset feel OWED.
- **A supply lost during the BIOS screen drops the start** (`SystemPower._on_power_changed` asks `is_post_running` too): it only looked at
  `is_powered_on`, so a PC unplugged while it typed started its core with no power.
- **The board's sockets and the card slots are SUNK in a pocket of the back** (2026-12-26, `SLOTS` / `IO` / `SUNK` in build_case.py;
  `PcCaseLayout.BOARD_AT` is the same 14 mm in). A card's bracket stands behind the pocket's floor and only its sockets come through the opening;
  its top end folds OUTWARD, as every real card's does, onto a ledge with the screws in the pocket, and ends level with the back. Two versions
  before it were wrong: brackets lying on the outside, and a field pressed OUT of the back with a strip over the folded ends. Move the board and
  the case's models together: the ribbon and power leads to the board are in the case's frame.
- **`SlotCover<n>` is a node a slot, hidden while a card is in it** (`_apply_slot_covers`); before, it stayed behind the card. A sound card's
  icon moves onto the sheet over its slot meanwhile (`PcPartLook.set_slot_glyphs`): the opening's edge cut it. `pc_modular_tests slots/`.
- The far level's back is a picture alone; what is modeled up close is painted under itself. Move a socket and move its painting too.
- `pc_modular_probe`: a shut PC is 45,000-47,000 triangles (every pass counted) in 112-115 draws; it was about 35,000 in 130-133.
  `pc_modular_tests gap/ shut/`. Quest and headset OWED.

## The floppy drives' faces (2026-12-10)

A disk lies in its drive's slot (`PcPartLook.FLOPPY_MOUTH_Y`, above the drive's middle). **The eject springs a disk out to HALF its length** (`_pop_of`, a hook the classic tower leaves at its old constants).
**Pushed home, the whole disk is in the drive** (`FLOPPY_IN_M`, 2 mm past the face `PcPartLook.FLOPPY_FACE_Z`, in front of the slot's dark back; it left 22 mm out
until 2026-12-26). **An ejected disk keeps the slot's collision exception until a hand lets it go** (`RetroSystemModelPCTower._hold_off`): frozen half inside the
case it shoved the PC 41 mm (3.5 in) or 78 mm (5.25 in).
**A plug's zone takes the TURN of the socket it stands on as well as its place** (`_follow_connectors`: a `Port_*` holder's +Y is the connector's up; a board's is the
case's -X), or a PS/2 plug goes in a quarter turn off its key.
**The machine's menu lists what is in every place** (`PcPartRows`, System tab, "Parts Installed"), under the Power section, whose MAIN POWER row is the supply's rocker.
**Which core a PC runs is decided by what is in the drive** (`PcBoot.is_scummvm`: a `.scummvm` marker, or a zip holding one, is ScummVM; everything else, and an installed
OS, is DOSBox). Its menu opens on that core's options, and with nothing in the drive on those of the page it was spawned from (`RetroSystem.shows_scummvm`).
Drives stand 1 mm proud of the case front (`PcCaseLayout.BAYS`, the spare bay's `EXTRA_FRONT_Z` 0.2315). `pc_modular_tests floppy/`.
**The case is dumb, the drive has and does everything (2026-12-10):** the floppy drives' faces, eject button (3.5 in) and turning latch (5.25 in) are the PART's (`PcPart._build_face_buttons`: VRButtons that call `RetroSystemModelPCModular.drive_button_pressed(kind)`; the shell's floppy faces and levers are never shown, `_build_floppy_controls` is a no-op), and **the disk slot follows the seated floppy drive wherever it is** (`_sync_floppy_zones`: its own bay or the spare one; no drive, no slot). Before, the slot stood at the main bay's height whatever held the drive, so a disk could not be put into a drive in the spare bay. The CD tray is still the case's (`TrayPivot`): the same move for the CD would take the tray model, `MediaTray` and the EJECT anchor into the part.

## The CD-ROM drive is a part of its own (2026-12-10)

The case is dumb: a drive carries its own model, the case draws nothing of it. A CD-ROM part has its lamp (`Led`), its EJECT key (`Eject`)
and its tray (`TrayRig/Tray`, at `CD_TRAY_REST`, flush with the plate: `PcPartLook._cd_rig`), so a loose drive shows its tray in the opening.
The machine's own tray code (`SystemTray`/`MediaTray`) needs a stable `TrayPivot` at build time and slides it, so the
case keeps that pivot as an invisible CARRIER (the disc rides on it; the shell's `DriveCD*` faces and its `Tray` stay hidden) and
`_sync_cd_drive()` puts a `RemoteTransform3D` (`CdTrayFollow`) under it that moves the seated part's `TrayRig`; a drive taken out has
its rig put back at rest, and EJECT is placed at the part's key. Not done: a CD drive in the spare bay (no tray logic there).


## A floppy drive in the spare bay (2026-12-10)

**The media gate counts the spare bay.** `accepted_media_kinds()` asked `has_drive(kind)`, which looks at the drive's OWN bay only, so a
floppy drive seated in `ExtraBay` was a drive the slot (which follows it, see above) stood at and the machine's gate still refused every
disk: `_accepts_secondary` said no, the log said only "its own test refused it". `_has_floppy(kind)` looks in the own bay and the spare
one. A real zone was driven with a held disk to find it (the main bay took it, the spare one did not): a `[Snap] ... _accepts_secondary
refused it` line with no `[Media]` line after it is this gate. `pc_modular_tests extra/`.

## The disk is linked when its image appears (2026-12-10)

A first install used to be adopted only when the core stopped: a kill, a crash or a power cut in an hour-long Windows install left the
image in `system/dosbox_pure/` under the ISO's name with nothing saying whose it was. Now the link is written the moment the file
exists: `PcDiskStorage` watches the running core every 2 s while a blank disk is in the case (`PcDisks.note_made`) and writes
`made: [{id, name}]` into the manifest in the core's folder (stage also writes `blank: [ids]`); the image itself stays where the core
holds it open. `PcDisks.adopt_run` moves linked images home when the core lets go (a held file stays, the link survives, the timer
retries), and `PcDisks.recover` (run at the next start before anything is staged) does the same after a crash, linking by order an
image nobody watched. The disk object's id is asked into the room's save at the same moments (`SceneManager.autosave_soon`, which
only brings the periodic autosave forward and respects its gates and switch). Owed: a kill mid-install on a real Windows 98 run.
`pc_disk_tests link/`.

**The pin did not apply until 2026-12-10 17:08.** `_read_small` used `FileAccess.get_file_as_string`, and Godot sees a sysfs file as 0 bytes long, so both files read `""`, `blocks_execheap` was false and the interpreter was never pinned (the suite only tested the pure `blocks_execheap(strings)`). A Win98 install then crashed at 17:05 with the same `AVC denied { execheap }` + `segfault at <heap address> ip <same>` as the first one. It reads the line through `FileAccess.open`+`get_line` now, with a case that reads a real kernel file (`/proc/sys/kernel/ostype`). Whether the interpreter then gets a full Windows 98 install through is not measured.

## One slot per drive: a CD and a floppy at once, swapped while running (2026-12-10)

**The report:** a floppy put in a running Windows 98 never appeared, and once the CD was taken out no other could be put in.
**Why (read from the log and dosbox_pure's source):** the OS boot hands the core a stub content whose disk control reports
`images=0`; `SystemTray.hot_swap_in` returns at once for a machine with a CD tray (the lid is the sensor), so a floppy put in a
running PC was never told to the core at all, and the lid's CLOSE went to `replace_image_index(disc_index, ...)`, which dosbox_pure
refuses past its list (and the extension then had no "add a slot first"). The machine also read ONE medium at a time.

**Now (`PcDrives`, `RetroSystem` `drive_slots_model()` / `pc_drive_changed()`, the model's `drive_slots()` / `floppy_zone()`):**
each drive has its own disk-control slot, made the first time it is used. dosbox_pure mounts per image and by type (a floppy image
-> A:, a CD -> D:) and `set_eject_state` only touches the CURRENT slot's drive, so one slot per drive swaps one drive without
touching the other. At power-on every medium that is not what the core booted on goes into its slot (an OS boot: both); while
running, the CD follows the LID (open = its slot emptied, shut over a disc = that disc in; a disc laid on an open tray says
nothing) and the floppy follows the disk coming and going. **The content stays ONE medium** (`_snapped_cartridge`, `rom_path`, what
a save keeps): the other seated one is `_drive_extra`, known to the core only through its drive's slot, and the one-medium-at-a-time
gates are gone for this model (the media gate, `_accepts_secondary`). Only one medium is saved in the room, as before.
Taking the BOOT medium out tells the core nothing (the PC keeps running on it; there is no slot of that drive to open).

**DOSBox Pure only** (`drive_slots_active()` compares with `PcDiskStorage.CORE`, 2026-12-26). The buildbot's `dosbox` core is DOSBox-X now
(libretro/dosbox-libretro), and its disk control (`libretro/libretro.cpp`, read, not run) answers false to `add_image_index` and
`replace_image_index`, only records an eject, and has ONE drive: it switches between the images an `.m3u` listed at load. So with it, or
any other core, a medium changed while the PC runs is logged (`[PcDrives] ... takes no disk while it runs`) and not sent. DOSBox-X itself
can change a mounted image (`DriveManager::ChangeDisk`, which re-attaches the IDE CD-ROM), so a core that did it is possible.

**`replace_image_index` unmounts the CURRENT index's drive** (dosbox_pure), so `AttachUnitImage` (the C64's units: replace first,
then select) would take out the CD when the floppy is attached. The extension grew `Libretro.AttachDriveImage` (libretro-godot
`feat/drive-slots`, 784bf95: the slot selected BEFORE its image is replaced, no tray normalising); `PcDrives` calls it and falls back
to `AttachUnitImage` with a log line when a build lacks it. **Both the submodule commit and a rebuild of the extension are needed
for the fix to reach the core.** `pc_modular_tests drives/` (a recorder in place of the core, `RetroSystem.drive_core_override`).
**Owed:** a real Windows 98 run (does the guest see the media change? does a floppy show in A:?); `.dosz`/`.zip` are not floppy images
(a game archive in the floppy zone is mounted by dosbox_pure as whatever its extension says).

## The hard disk's sticker: a name and a capacity (2026-12-10)

The white label on a hard disk object (`PcPartLook._sticker_text`, two `Label3D`s lying on the model's own white label, reading along it) says
what the player wrote and the image's size: `WINDOWS 98 SE` / `500 MB`, `NEW DISK` / `NEW` for a disk with no image yet. The name is
`PcPart.disk_label`, saved with the part (`disk_label` in the record, next to `disk_id`), upper case, one line, at most
`PcDisks.LABEL_MAX` (14) characters; it is NOT written into the image's FAT volume label (the core owns that file). The size is the
VHD footer's "current size" (`PcDisks.virtual_size`, big-endian at offset 48 of the last 512 bytes; the capacity the guest sees, not
the file's length, which grows as it is written), read when the sticker is drawn and again when a run's files are home
(`PcDiskStorage._refresh_stickers`); while a run holds the file the last known size stays. A Label3D has no shrink-to-fit, so
`PcPartLook.sticker_font` sizes the text to the sticker's width. It is edited in the object's menu: `ObjectOptions2D.set_texts` /
`text_committed` and `ObjectOptionsPanel` read `options_text()` / `options_set_text(row, text)` off any object (a general hook, the
way `options_choices()` is); a field being typed in is never rewritten, and Enter lets go of the focus so the kept (upper-case) text
shows. On a headset the field takes the system keyboard like the other fields (not verified on a Quest). Not done: pre-filling the
name from the ISO an install came from. `pc_modular_tests label/`; a still of the sticker was checked windowed.

**A PC with only hard disks (no CD-ROM, no floppy) boots from the disk's system** (`pc_boot_tests solo/`, the stand-in core): the
decision never looked at a drive. A crash on a real core there is dosbox_pure's dynamic recompiler on a machine whose SELinux denies
executable heap (the pin, 2026-12-10 "SELinux"), which only a rebuilt AppImage carries; not reproduced against a real core.

## Cycles: no processor is promised a fixed rate (2026-12-10)

The classic tower pins no cycles (dosbox_pure's own "auto": it keeps real time and gives the guest what the host can spare). The
modular PC pinned each processor's period figure as a FIXED rate, and numeric cycles are a promise (`cycles_numeric` in dosbox_pure:
no throttle target). 500000 cycles a millisecond is a Pentium III 500: the host has to execute that many guest cycles every
millisecond or the guest runs behind its own clock (Windows lags, the sound breaks up). Reported on Fedora with the SELinux pin on
(interpreter), where it cannot be met; a slower host cannot meet it either. **Every processor** (a first version limited this to the
Pentium II/III) now pins `cycles = auto` with `cycles_max` = its figure ("auto limit 500000": as fast as the host allows, never
faster than the processor was); only a processor with a non-numeric figure keeps it as is, with `cycles_max = none`.
`pc_build_tests options/`. Not measured on a running Windows, and old games' period timing under "auto limit" is not checked: if a
slow processor's games drift, a fixed rate for the slow ones is the way back (one line in `PcBuild.options`).

## D: was lost every run: the stub's time (2026-12-10)

**The report:** a game installed on D: of a Windows booted from the hard disk was gone the next run, and the second hard disk object
still said NEW DISK / NEW. **D: is not the second disk object.** While the core boots an OS image it gives the machine a writable
VIRTUAL disk (the D: of that Windows; `dosbox_pure_bootos_dfreespace` MB of free space) and saves it as `<save dir>/<content>-<HASH>.sav`
(dosbox_pure_libretro.cpp `DBP_GetSaveFile`, `SFT_VIRTUALDISK`): HASH is a CRC32 over the content's files' names, sizes, DOS dates and times,
started from `0x11111111 - 1024 + dfreespace`. The stub (`RetroXR PC Boot.zip`) was rewritten every run with ZIPPacker, which stamps the
clock: a new hash each run, so the next run looked for a save that did not exist. Both `.sav` files in the owner's save folder
(`-4DACA7A5` from a stub stamped 17:40:44, `-C07F9BFC` from 18:54:32) were reproduced from those times with the formula, which is
how it was proved.

**Now:** `PcBoot.write_stub` stamps its one entry with a FIXED time (`STUB_DOS_DATE/TIME`, local and central headers patched in place)
and the same bytes come out every run, so the virtual disk keeps its name. The stamp is 2026-12-10 18:54:32, the time whose hash is the
`-C07F9BFC.sav` the owner's last D: was saved under: that D: comes back with the next start. `PcBoot.virtual_disk_save_name` computes
the name from a stub (logged when the stub is written: `[PcBoot] stub stamped ... saved as ...`); a changed `bootos_dfreespace`
changes the hash, as it does in the core. `pc_boot_tests stub/`. The data in older `-HASH.sav` files of other stamps is not
recoverable by this, only by renaming a file to the current name. (Superseded 2026-12-10, below: **the second hard disk object is now the D:**, and the virtual disk of the stub is not made while it is
mounted.)

### The PC switches itself off when Windows is shut down or the game ends (2026-12-10)

Before, DOSBox Pure's own screen stayed up after "It's now safe to turn off your computer" or a game's exit (`Z:PUREMENU -FINISH`, the
start menu again), and the machine looked hung. Two halves, both needed:

1. **The core exits on its own:** `PcBuild.options` pins `dosbox_pure_menu_time = 0` ("exit emulator immediately after auto started
   game ends"). In the core's `Menu::Run` (dosbox_pure_osd.h) `-FINISH` with `menu_time` 0..98 and an auto-started game (`runsoloexe`
   or `DBP_Run::autoboot.use` -- our `AUTOBOOT.DBP` OS boot is the latter) sets `first_shell->exit`, and `retro_run` then answers
   `RETRO_ENVIRONMENT_SHUTDOWN` (dosbox_pure_libretro.cpp, `DBPSTATE_EXITED`). A Windows shutdown is `DBP_OnBIOSPoweroff` -> `-FINISH`,
   so it takes the same road; a Windows RESTART is `DBP_OnBIOSReboot` and does not. **A DOS disc with several programs still shows the
   core's menu** (it is a menu, not an auto-started game); only an unambiguous start ends the run.
2. **The room hears it:** libretro-godot's `Wrapper::Shutdown` (the SHUTDOWN env call) used to stop the thread and tell nobody, so the
   machine stayed `is_powered_on` over a dead core. It now emits `Libretro.core_shutdown` (deferred, before the stop is signalled);
   `RetroSystem._on_core_shutdown` calls `power_off()` where the model says `powers_off_on_core_quit()` (the PC only; a console whose
   core quits keeps the old behaviour). A library built before the signal exists logs `[RetroSystem] this libretro-godot build has no
   core_shutdown signal` and the PC hangs on the core's screen as before -- **rebuild the extension (every platform) for it**.
   `pc_modular_tests quit/`, `pc_build_tests options/`. A real Windows 98 shutdown and a real game's exit are OWED (no real core was run).

### The board's serial and parallel ports (2026-12-10)

Every board carries, besides the PS/2 pair and the game port, **two 9-pin serial ports (`serial_1` / `serial_2`, COM1 / COM2) and the long
25-pin parallel port (`parallel`, LPT1)** (`PcPartLook.DSUB_SIZES`: the DA-15 game port 38.4 mm, the DE-9 30.8 mm, the DB-25 53 mm; one
the shared `ConnectorShapes.dsub_socket` draws all of them (`PcPartLook.DSUBS`; the PC had a D-sub of its own until 2026-12-26), pins 8/7, 5/4, 13/12). **They lie BESIDE the first row, not under it** (the owner's first
build stacked them down the back wall, past the game port and into the cards' brackets): the I/O shield (`IoBlock`) is three rows deep up the
board's Y, which is across the back wall in the case -- row 1 keyboard / mouse / game port, row 2 COM1 and COM2 side by side, row 3 the
parallel port (`PcPartLook.IO_ROW_Y`); the column along X is as long as before. They are in `PcBuild.BOARD_CONNECTORS`, so the build
offers them, but **nothing plugs into them yet and the case's back wall has no zone for them**: they are put there for the serial/parallel
devices to come (a mouse, a modem, a printer). No `Connectors` kind exists for their plugs; add one (not the Atari `de9_controller`) when the
first device is built. `pc_modular_tests serial/`.

### The second disk is a real D: (2026-12-10)

A case with two hard disk objects ran with the second one mounted by nothing: only the system disk (C:) reached the core, and the "D:" the
owner saw in Windows was the content's writable VIRTUAL disk. Now, on a run of the boot stub (an installed system, `PcBoot`), **the first
seated disk that is not the one with the system is the machine's second hard disk** (`PcDiskStorage._second_disk`).

- **How the core takes it:** `dosbox_pure_run.h` `BootOS` mounts a file named `<content path>.img` (here `RetroXR PC Boot.zip.img`, beside the
  stub, `PcBoot.companion_path`) as the machine's THIRD IDE drive -- `imageDiskList['E']`, the secondary master (ide.cpp
  `IDE_SetupControllers`: C is the primary master, D (empty) is where the CD-ROM goes, E the secondary master) -- and, only when that mount
  fails, makes the content's virtual disk there instead. A `.vhd` is read by the same constructor as the OS image (a sparse VHD is found by
  its footer), so the disk object's own file goes there unchanged. Windows 98 therefore sees HD1 = C:, HD2 = **D:**, and the CD-ROM after
  them (E:): hard disks get their letters before CD-ROMs, as on a real PC. (The system disk keeps the primary master; the CD stays on
  the primary slave, which Windows 9x needs -- the core's comment: a hard disk on the slave would hide it.)
- **The file moves, as the others do** (`PcDisks.stage_companion`): `<data root>/pc_disks/<id>.vhd` goes to `<stub>.img` for the run and
  comes home with the others after the stop (`restore` reads the manifest entry's `path`; `recover` finds it after a crash). A file already at
  that path is set aside as `... (found).img`, never overwritten. The disk is NOT staged into the core's system folder as well (the core would list it as
  an OS to boot). A run on a disc (an install) has no stub to carry it: every disk is staged as before.
- **A blank second disk is made by RetroXR** (`PcBlankDisk`): a dynamic VHD of 1 GB (1023.75 MB, whole cylinders) with one FAT16 partition
  from sector 63, formatted, so Windows has a drive to give a letter to the moment it boots; only the first 2 MiB block is stored, so the file
  is ~2 MB until something is written. FAT16 stops at 2000 MB here (65524 clusters of 32 KB). Read back by the core's own rules in `pc_blank_disk_tests`;
  **checked once with qemu-img (`info`, `convert` to raw), sfdisk (one 0x0E partition at 63), fsck.fat (no errors, 65501 clusters of 16 KB) and
  mtools (a file copied in and read out)**, on 32 / 512 / 1024 / 2000 MB. Never over a file that exists.
- **What changes for the owner:** the old virtual D: (`RetroXR PC Boot-C07F9BFC.sav`) is not mounted while a second disk is in the case -- its
  file stays where it is untouched and comes back when the second disk is taken out. Windows asks for its drivers the first time it
  sees the new drive. The sticker of the second disk reads "1024 MB" after its first run.
- **Not verified:** a real Windows 98 boot with two disks (the core's CHS geometry from our boot sector, the IDE detection, a write to D: that
  survives the stop). `pc_boot_tests second/`, `pc_blank_disk_tests`.


## A drive's medium whose file is gone (2026-12-10)

A disc of a library entry whose file was never downloaded (or was moved) was put in the CD tray of a running Windows 98: the core said
`Unable to open CD-ROM image file`, the drive showed nothing, and taking the disc out again crashed the session -- on a build with the
older `AttachUnitImage`, which re-selects the slot and re-mounts before it ejects. `PcDrives._put` now hands the core only a file that
exists (`must_exist`, off in the suites that hand over made-up paths): a missing one logs `[PcDrives]`, shows a "Disc not found" toast
(`System._toast_missing_medium`) and leaves the drive as it was (a medium already in that slot is taken out, a drive with no slot opens
none). `pc_modular_tests` `drives/`. The crash itself is not reproduced against a real core; the guard keeps the path from being taken.

## Disks left in the core's folder by a crash are brought home BEFORE the boot is decided (2026-12-10)

`PcDisks.recover` ran only inside `stage_for_run`, i.e. after `boot_plan` had looked for an installed system in `<data root>/pc_disks/`.
A run that died (the CD-eject crash) left the Windows disk lent in `system/dosbox_pure/` with its manifest, so the next power-on said
"no operating system on the hard disk" and the PC stayed off. `System` now calls `PcDiskStorage.recover_left_disks()` right before
`boot_plan`: it reads the manifest of the core's folder and brings the disks home (the second disk beside the stub included), and does
nothing while this or another PC holds its disks (a running machine's files are in use). `pc_boot_tests` `lent/`.

## The board's I/O plate, drawn as the real parts are (2026-12-11)

`PcPartLook`: a D-sub is its FLANGE (the sizes the standard names: DE-9 30.8, DA-15 39.1, DB-25 53.0 mm wide, 12.5 high) with two hex
jackscrews, a narrower trapezoid shell 7.5 mm deep (`DSUB_DEPTH`) and, inside, **pins for a male (COM1/COM2) and sockets for a
female (LPT1, the game port)**; metal is matte (0.35 metallic), the shiny version blew out under the room's light. Positions are
`IO_AT` (offsets from the keyboard socket): COM1 and COM2 start at the line the parallel port starts at, 7 mm clear of the plate's end
(a 1 mm margin read as "sticking out"), 7.5 mm between COM1 and COM2 (their `PORT_LABELS` name stands in it); the plate is 114 mm long,
which stops 3 mm short of the highest card's bracket on a five-slot board; icons stand 2.5 mm off their sockets. **The classic tower keeps the
game port's grey `PortRecess` because it moulds no socket there; the modular one draws its own DA-15 and hides it** (it stood inside the shell as
a black block). `pc_modular_tests serial/` and `gap/`; `pc_modular_probe` shots 20-22 are the close-ups.

## The disk's own name on its sticker (2026-12-11)

A label set in the guest (Windows' Properties on D:, DOS `LABEL`) is read out of the VHD when the disk comes home (`PcVolumeLabel`, called from
`PcDiskStorage._refresh_stickers`; read-only, dynamic or fixed VHD, first partition or a bare volume; the root directory's volume entry
(attribute 0x08) wins, the boot sector's copy is the fallback, "NO NAME" is none). A label that is NEW since the last read goes on the sticker
(`PcPart.note_volume_label`; the last one read is saved as `disk_volume`), so a name the player typed by hand stays until the guest renames the
volume again. FAT32's root is read from its first cluster only. `pc_disk_tests volume/`, `storage/`. Not yet seen against a real Windows 98
rename (the suite writes the entry the way DOS does).

## What DOSBox Pure takes as a floppy (2026-12-11, read from its source)

In the disk-control list the core mounts a medium by EXTENSION (`dosbox_pure_libretro.cpp`, the mount function): **IMG, IMA, VHD, JRC are disks**;
ZIP / DOSZ / DOSC are game archives mounted as a DOS-level FOLDER drive (letter D when the name gives none, refused silently when D is
taken, and never a disk the guest could read); anything else is tried as a CD image. So: a `.dosz` in the floppy drive is not a floppy, and a
`.flp` / `.vfd` dump (the Windows 3.1 set's) is only mounted under an `.img` name. `PcDrives.core_path` lays a `.flp`/`.vfd` out as an `.img`
copy in `save/dosbox_pure/RetroXR Floppies/` (never one of the player's files; the guest writes to the copy, so it is made once and laid out again only when the DUMP changes), and `System._toast_not_a_disk`
says so when an archive is put in the floppy drive. `pc_modular_tests floppy/`. NOT verified: a floppy read from inside a booted Windows 98
(the suite checks what the core is given, not what the guest sees); try an `.img` first.

## The startup menu for an installed OS and games

After POST the BIOS lists each game once, in drive order. A ScummVM marker or ZIP containing one
uses the same selection mechanism as a DOSZ game (`PcBoot.games`, `RetroSystemModelPCModular.startup_items`).
For example, with a ScummVM CD and a DOSZ floppy inserted the menu offers these choices.

```
1. Start ScummVM: monkey
2. Start DOSZ: Commander Keen
3. Start computer normally
```

- **30 seconds, default = start normally** (`MENU_TIMEOUT`). Several games: one item per game (its title), "Start computer normally"
  last, at most nine (picked by number). A disc or a floppy image asks nothing; nor does a PC with no system on its disk (the game
  boots as the consolized PC always did, `PcBoot.plan` ignores the choice then).
- **Answered on the machine's own keyboard** (`RetroSystem._core_key` gives the keys to the menu while it is up and not to a core: a
  number, the keypad's, Up/Down, Enter, so a hand pressing the caps works and so does a captured desktop keyboard) and by `ui_up`/
  `ui_down`/`ui_accept` (a pad). A headset's virtual keyboard is OWED.
- **The answer is not remembered.** `boot_choice` is reset by `begin_startup` at every power-on.
- **A game chosen** = `rom_path` is the selected marker or archive (`_apply_startup_choice`), the plan is `KIND_MEDIA` with `game: true`, and the hard disk is
  left alone for the run (`RetroSystem.pc_game_boot`: `PcDiskStorage.stage_for_run` stages nothing). The menu runs where the OS plan is
  made (before the verdict), and the POST is not typed twice (`post_shown`). Netplay: a game archive is the content as it was in the
  original version; an OS boot keeps the behaviour it had (not decided).
- If a `.dosz` is ever mounted as a disk, `archives()` is the one place to change.
- Tests: `pc_boot_tests menu/` `power/` (a fake medium in the floppy zone, the screen driven by `_process`), `pc_post_tests menu/`.
  Not run against a real core: the game starting from the menu with a real `dosbox_pure`, the headset and the Quest are OWED.

### The consolized PC is no longer offered (2026-12-11)

With the startup menu, "a PC with no disk" and "a real PC" need not be two spawn choices. The cards offer `dos_pc`, `win3x_pc`,
`win9x_pc` and `bare` (`PcPresets.offered_ids`), and a PC spawned bare is the `_pc` one (`default_for`). A disk with no system on it
boots a floppy or a disc directly (`PcBoot.plan`, `KIND_MEDIA`), exactly as the consolized PC did, so nothing is lost; taking the disk out
still gives the no-disk machine. The rows `dos`/`win3x`/`win9x` stay in `PcPresets.ROWS` (`hidden`) for suites and for any room that names
them. Labels lost "with a hard disk". The manual's first page says so.

### The card: the Empty PC Tower, then the prebuilt PCs, all under Consoles (2026-12-20)

The `bare` row was the tower row over again (the owner: "duplicates"). So the card's `pc_modular` row is the empty case, named
**Empty PC Tower** on the card (`card_label` in its registry row; in the room the machine is still the PC Tower): a `model:` token
for it sets the `bare` preset (`SpawnMenuController`, MODEL branch), while a PC spawned with no model named (a game's machine) still
gets `default_for`'s whole one. `bare` is `hidden` (an old room can still name it), and the prebuilt rows (`dos_pc`, `win3x_pc`,
`win9x_pc`) moved from the accessories to **Consoles**, right after the tower (`SpawnMenuSpawnView._system_section` files
`TokenKind.PC_PRESET` there). No row on a PC card is marked "default": what the game reaches for is a prebuilt, not the empty case.
`pc_modular_tests preset/`, `DevTools/models/pc_preset_spawn_probe`.

## The reset key and the disk's automatic label (2026-12-11)

- **RESET** (`RetroSystemModelPCModular._dress_reset`): a round beige cap (r 5 mm) in a dark ring, 50 mm LEFT of the power bezel on its line, with "RESET" printed under it. It is the machine's own `ResetButton` (`RetroSystem.reset`, `retro_reset`: the core restarts, the BIOS screen is not typed again). Its hit box is the cap's, not the stand-in's 30 mm block. The classic tower keeps none. `pc_modular_tests front/` (`reset/`); `DevTools/models/pc_modular_probe` stills 23/24 (the probe now keeps the system's keys on screen).
- **A disk's label follows the operating system by default** (`PcPart.disk_label_auto`, on; saved only when off). The object's menu has a "Label from the operating system" On/Off row; writing a name in the Label field switches it off and the name stays (the size line is never touched). On, the part reads the label out of its VHD ON ITS OWN whenever the file is home in `pc_disks/` and was written since the last read (`sync_volume_label`, a 2 s timer, one stat), not only after a run's stop; turning it On reads again at once. `pc_disk_tests volume/`.

## Disk images: adopting and managing them (2026-12-11)

- **The PC card**: no composite lead; a computer **Monitor** (the TVs tab's Plain Monitor, `tv:crt_plain`), the VGA/DVI/DisplayPort leads, the Speakers pair and the 3.5 mm lead (the old condition `serves("pc_tower")` was false for the modular tower, so the PC cards had listed none of them). Other computers keep their own leads.
- **An image belongs to ONE disk.** The `.vhd` files in `pc_disks/` that no disk of the room holds (`PcDisks.unclaimed`: an `<id>.vhd` unless a disk has its id, and any other `.vhd` always) are offered in a disk's own menu ("Disk image" row, `PcPart.associate_image`): refused while that PC runs, for an image another disk holds, and for one that is not there. A file named like ours keeps its name; any other (a core's own VHD, one copied from elsewhere) is RENAMED to a fresh id when a disk takes it, never copied (`PcDisks.adopt_file`), and its sticker shows its file name while the guest gives none. The disk's old image is never touched and is offered in its turn. Images are never deleted by taking a disk out of the room. **The laser lifts a SEATED part since 2026-12-11** (it never did: `XRToolsFunctionPickup._process_pointer_highlight` skipped `is_picked_up()`, so the case's side panel was never lit in VR and only the hand's grip took it; the desktop pointer always could, `KIND_SNAP_PICKABLE`). The fork's `_seated_in_open_zone` asks the zone holding the body (its own `can_pick_up`, not clamped) and `_start_ray_grab` lets the zone go first (`drop_object`), as `_pick_up_object` does for a hand. This applies to everything a socket holds (cartridges, cards, plugs). `pc_modular_tests laser/`; headset OWED. A VRButton (an Area) hit by the beam still resolves to its parent pickable (`_resolve_pickable`): the beam can prefer a case to a button on it.
- **Options > Storage > "PC disk images..."** (`PcDiskImagesDialog`, a panel over the page like the QR scan): every `.vhd` of the folder, its size, the name the guest gave it, which disk of THIS room holds it, and the ROM list's two-stage trash (the can turns into the warning, a second tap not in the same instant and within 3 s removes the file for good; `PcDisks.remove_image` takes a bare `.vhd` name only). A disk saved in ANOTHER room is not named. `pc_disk_tests images/`. How it looks in the menu, and in a headset, is OWED.

## A disk moves across filesystems on a Quest (2026-12-11, decided 2026-12-12)

On a Quest the data root (`/sdcard/Android/data/<package>/files`, which the Web File Manager and adb reach) and the core's folder
(`user://libretro`, internal storage) are two filesystems, so the `rename` that staged a disk into `system/dosbox_pure/` failed (EXDEV),
the disk was never where the core looks, and the core showed its own start menu ("No executable file found", only "Go to Command Line")
after a POST that had said "Hard disk ... found. Booting in normal mode" (it reads the file where it is).

**Decision: on a Quest `pc_disks/` is in internal storage, beside `libretro/`** (`PcDisks.disks_root()`: `user://pc_disks` on Android,
`<data root>/pc_disks` everywhere else, so desktop is unchanged). Staging a disk is a rename again. The price, accepted: the Web File Manager
and adb do not reach it, so a `.vhd` cannot be copied INTO a Quest or pulled from it (`run-as` is refused on the `.side` build); a disk is made
by an install on the Quest, or the player lives without one. The images a Quest already had in the old folder are moved in, once and in the
background (`PcDisks.migrate_legacy_async`, from a disk object's `_ready` and the Storage page's modal; `legacy_root()` is "" off Android; a name taken
in the new folder is never overwritten, a file touched in the last 20 s is left, so the old folder still works as an inbox while the app runs).
`PcDisks.move_file` stays as the safety net for a move that cannot be a rename (a copy in 4 MiB blocks to `<to>.part`, a size check, a rename,
and only then the removal of the original). `pc_disk_tests move/ legacy/`. **A Quest run of a disk image is OWED.**

**The Web File Manager shows it** (`WebFileServer._roots()`: on Android a root of its own, `pc_disks`, beside `media` and `libretro`, because the
server is the app and reaches internal storage; elsewhere the disks are a folder of `media`). So a `.vhd` can be uploaded to and downloaded from a
Quest through the page; adb still cannot (`run-as` is refused on the `.side` build, `/data/user/0` is private).

**Edge cases of the split (read before touching any of this):**
- **A file put in the OLD folder** (`<data root>/pc_disks` on /sdcard: adb push, a file manager, an old Web File Manager) is imported only when something asks:
  a disk object's `_ready` or the Storage page's modal (`migrate_legacy_async`). It is not watched, so a file dropped while a disk is already in the room
  waits for the next trigger. It is a copy (two filesystems), in the background, one run at a time; a file touched in the last 20 s is left (an upload
  in progress); a name already taken in the new folder is never overwritten, the old file stays and is logged.
- **A file `adb push`ed there is shell-owned (0644)**: the app can read it, but whether it may REMOVE it from /sdcard after the copy is NOT known. If it
  cannot, `move_file` logs "copied ... but cannot remove the original: both stay" and still returns OK, so the image exists twice and the next import
  skips it ("in both disk folders"). Uploads through the Web File Manager are the app's own files and go clean.
- **The core's folder and the disks must stay on one filesystem**: a staging that cannot rename falls back to a copy of the whole image at every power on
  and every power off (`move_file`, on the main thread: seconds for 400 MB, longer for gigabytes, and the image's size in free space while it runs).
  Anything that moves `pc_disks/` or `libretro/` apart again brings that back.
- **Disks are not in a backup you can take**: internal storage is the app's alone, and goes with an uninstall.
- **A disk object restored before the import has finished** points at an id whose file is still in the old folder: it reads as "no operating system" until
  the copy is done (a power-on in that window boots as if the disk were blank).

## The Super and Menu keys, and the VR mouse/keyboard report (2026-12-12)

**DOSBox Pure reads neither the Windows keys nor the Menu key** (RETROK_LSUPER 311 / RETROK_MENU 319 reach the core and nothing
happens; measured with a copy of a Windows 98 install: Ctrl+Esc opened the Start menu, the Super key did not). So a PC answers
them with the chords Windows 9x has for them: Super (either) is Ctrl+Esc, Menu is Shift+F10 (the context menu).
`RetroSystemModel.core_key_chord()` names the chord (`RetroSystemModelPCTower` overrides it, the modular tower inherits),
`RetroSystem._core_key` sends it through the SAME path (sink, netplay, the model's hook), pressed in order and released in reverse.
`pc_boot_tests keys/`.

**The VR report "the mouse does not move, the keys do nothing" was measured on the desktop with the real core** (`DevTools/cores/
pc_disk_boot_probe --input --preset=win9x_pc`, a copy of the Windows 98 install, windowed stills with pixel diffs): the mouse
(`RetroMouse._accum` -> `SetMouseState`) moves the guest's cursor and the keyboard path (`_core_key`) reaches it. Two traps the probe
showed: the preset must match the video card Windows was installed with (the `dos_pc` ET4000 gave "Your display adapter is not
configured properly", the Add Hardware wizard and an illegal operation in Explorer; `win9x_pc`'s S3 Trio64 boots clean), and Windows
98 takes ~60 s to finish its startup under the core, so input sent earlier lands on a busy guest. What is NOT measured: the VR half
(a grip on the mouse that sticks to a desk within `stick_distance`, a fingertip or the laser on a cap), which has no log from a
headset yet.

## The mouse in a headset: tilted holds, fingertips, the wheel (2026-12-13)

On Android, DOSBox Pure defaults to touchscreen input. `ForcedCoreOptions.dosbox_mouse` selects
`dosbox_pure_mouse_input=virtual` so the core polls relative movement and buttons from the plugged mouse.

The report: "dragged on the desk, with a hand or a controller, it does not move and the cursor does not follow; I expect a hand on it to
move it, a finger on a button to press it, a finger pushing the wheel up or down to roll it" (the hand on a real mouse: index on the left
button and the wheel, middle on the right).

- **Near grip.** A generic pickup pulls the object's origin into the palm. On the mouse that puts its base above the desk,
  often beyond the 5 cm sensor range. `RetroMouse._get_grab_point` keeps the palm offset at the instant of the grab. The
  world-down surface ray still works with a tilted wrist. Lifting beyond twice the configured range disengages the sensor.
- **Ray grip.** XR Tools sets `ray_holder` and emits `ray_grabbed` and `ray_dropped` separately. The mouse accepts these
  holds for motion and buttons too. A loose-hand push is disabled while either grip owns the mouse.
  `mouse_vr_tests` uses a simulated XR controller to check a grip 9 cm above the desk, movement along both axes, the trigger,
  A/X and B/Y, and release.
- **A fingertip sinks the buttons** (LEFT / RIGHT, `ControlPoke` targets with the libretro mouse masks) **and rolls the wheel**
  (`ControlPoke.scroller`, forward is up; control-poke.md). The hand holding the mouse never pokes it (its trigger is LEFT, A is RIGHT,
  B is MIDDLE); the other hand does, and a loose mouse can be clicked. The wheel mesh turns about its own middle.
- **A hand laid on the mouse pushes it** (`RetroMouse._palm_tick`): a fingertip over the shell of a mouse that is NOT held (no
  grab needed, the grab is the other route) drags it over the desk after `PALM_DEAD_ZONE` (4 mm, so a tap on a button does not
  shove it); Jolt moves the body (a keyboard or the desk's edge stops it) and what it travelled is the pointer's motion, as for a held
  one. It stops dead when the hand lifts. No hand model touches the body: the player has no collision hands.
- **Pushing the wheel straight down is the middle button** (`scroller`'s `press_mask`, 3 mm in, let go at half): held back for
  0.15 s after any notch (wall clock), so rolling it while sinking is a roll.
- Headset feel, hand tracking and a real session OWED (the suite drives fake tips; no photo of the wheel turning or the mouse
  being pushed yet).

## Disks and drives: the rules easy to break

- **A disk image the core still holds open is never copied** (`PcDisks.move_file` answers ERR_BUSY): the copy would miss the last blocks. Only a move between filesystems copies.
- **The core's folder and its manifest are one run's at a time**, and an install onto a blank disk counts (`PcDiskStorage.is_using_core_folder`; `is_holding_files` does not see it). A PC with no hard disk leaves both alone.
- **No start is decided while this PC's own disks are still coming home** (`put_away`): the power key is refused with a card, the reset key waits up to `HOME_GIVE_UP_SEC`.
- **The content may leave before the second medium**, so a medium is the second one when it is in no drive any more, not only while the content is seated.
- **A drive pulled with a disk in it lets the disk go in front of the case.** A room being loaded seats the disk BEFORE the drive, and that disk stays.
- **A start keeps what it decided through its power-on screen** (`_run_pre_core_screen`'s `content`): a drive changed meanwhile rewrites `rom_path`. What it was to boot gone, it begins again; a part of the board pulled out ends it.
- **An `.flp`'s `.img` copy is the disk the guest writes to**: never refresh it because its bytes differ, never put it in the temp folder (Options > Storage empties that).
- The Super and Menu chords are the modular PC's (DOSBox Pure): the shared tower is ten other computers.
