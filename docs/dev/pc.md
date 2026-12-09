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
