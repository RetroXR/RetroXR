# §2h, §2i, §2j — Super Game Boy, Sufami Turbo, DS Slot-2

Moved verbatim out of `CLAUDE.md` on 2026-09-18; `CLAUDE.md` keeps the summary and links here.

### 2h. The Super Game Boy — an adapter cartridge, and the core that can run one

A Super Game Boy is a Super Famicom cartridge with a Game Boy slot in its roof, so
it is the same three-layer object as the BS-X cartridge and is modelled the same
way: `ExpansionCatalog.MOUNT_CARTRIDGE`, a cartridge to the console and a console
to the cartridge. Two units, `super_game_boy` and `super_game_boy_2`.

**Snes9x cannot serve it at any price, and this is not obvious from the source.**
`libretro/libretro.cpp` defines `RETRO_GAME_TYPE_SUPER_GAME_BOY 0x104|0x1000`
right beside the BS-X and Sufami Turbo constants, so grepping for it finds a hit
and suggests support. It is vestigial: the `subsystems[]` array actually passed to
`RETRO_ENVIRONMENT_SET_SUBSYSTEM_INFO` holds only `multicart_addon` and `bsx`, and
`retro_load_game_special` drops that game type into `default:` and reports the load
failed. The row therefore pins **bsnes**, which is why `RetroSystem._resolve_core`
letting a stack's core beat the console's default is load-bearing here rather than
a nicety — a Super Famicom is a snes9x machine until one of these goes into it.

Verified in bsnes-libretro, `bsnes/target-libretro/libretro.cpp`:

```c
sgb_roms[]   = { "Game Boy ROM" (gb|gbc), "Super Game Boy ROM" (smc|sfc|swc|fig) }
subsystems[] = { "Super Game Boy", "sgb", sgb_roms, 2, RETRO_GAME_TYPE_SGB }
```
with `retro_load_game_special` assigning `gameBoy.location = info[0]` and
`superFamicom.location = info[1]`. So the ident is `sgb` and the **handheld's**
cartridge goes FIRST — the reverse of the BS-X pairing, which is shell-first. The
two orders are written out per row for exactly that reason; do not assume one from
the other.

**A BIOS is required, and it is the adapter's own cartridge**: `SGB1.sfc`
(md5 `b15ddb15721c657d82c5bab6db982ee9`) and `SGB2.sfc`, declared in
`bsnes_libretro.info` and installed to `libretro/system/bsnes/`. Each unit names
one and is gated on it independently, so a player with one dump can start one
adapter. `rom_from_firmware` on the row is what lets the adapter find its own
program there: unlike the BS-X cartridge, which is spawned from a `.sfc` in the
library and carries it in `rom_path`, a Super Game Boy is spawned from a menu and
has no library file at all — without that flag its `rom_path` stays empty, the
pair comes up one short and degrades to a plain load **silently**.

The SGB2 is a real difference and costs nothing to model: the original derives its
clock from the SNES and runs the handheld about 2.4% fast, the revision carries its
own crystal. Because the cartridge IS the program the console runs, handing the
core a different dump is the whole of the change — a core that emulated the adapter
internally would have needed an option instead.

**What actually picks the revision is the dump's own SNES header, not its
filename.** Verified at source and against both files: the titles at `0x7FC0` read
`Super GAMEBOY` and `Super GAMEBOY2`, bsnes matches those against its bundled board
database, and `Cartridge::loadICD` reads `icd.Revision`/the oscillator out of the
board that matched. `icd.cpp` then branches on that single number, with its own
comment saying why — *"SGB1 uses the CPU oscillator (~2.4% faster than a real Game
Boy), SGB2 uses a dedicated oscillator"* — and it settles three things at once:

```cpp
if(Frequency == 0) { GB_init(&sameboy, GB_MODEL_SGB_NO_SFC);
                     GB_load_boot_rom_from_buffer(&sameboy, &SGB1BootROM[0], 256); }
else               { GB_init(&sameboy, GB_MODEL_SGB2_NO_SFC);
                     GB_load_boot_rom_from_buffer(&sameboy, &SGB2BootROM[0], 256); }
```
with `frequency()` returning `Frequency ? Frequency : system.cpuFrequency()`.

Two things follow. **The boot ROMs are compiled into bsnes**, so `sgb1.boot.rom` and
`sgb2.boot.rom` are never wanted here even though higan and bsnes-mercury ask for
them — a Super Game Boy runs on this core with nothing but the two `.sfc`. And
**`SGB1.sfc`/`SGB2.sfc` are only where RetroXR looks**: an SGB1 dump installed under
the other name yields two adapters that are both an SGB1, and the spawn gate will
not catch it, because `firmware_present` accepts a `MISMATCH` md5 on purpose (see
BS-X.bin). The BIOS / Extras tab is where that verdict is visible.

They are carded on the **Game Boy** tile, not the Super Famicom's, because
`ExpansionCatalog.card_systemid` files a unit under its media and these run Game
Boy cartridges. That is also where a player is standing when they want one.

`RetroXR/DevTools/cores/sgb_probe.tscn` is the measurement, and it needs a real core,
a real `.gb` and the SGB dump, so it is a probe. **The oracle is the frame size,
and it cannot pass by accident**: a Game Boy frame is 160×144 and a Super Game Boy
frame is 256×224, because in SGB mode the SNES is the machine drawing. It does not
depend on the ROM having any SGB support — a game that sends no border packets
still gets the adapter's default frame — so a generated test ROM answers it.

```bash
"$godot" --path RetroXR --resolution 320x240 --position 20,20 \
  res://DevTools/cores/sgb_probe.tscn -- --core=bsnes \
  --rom="$HOME/retroxr/roms/gb/game.gb" --leg=subsystem --shot=res://sgb.png
```

One core AND one leg per process.

**Measured 2026-08-30, and the half that needs no copyrighted dump is settled.**
bsnes publishes, at runtime:

```
Subsystem 'sgb' (Super Game Boy): 2 rom(s), id=4353
Subsystem 'bsx' (BS-X Satellaview): 2 rom(s), id=4368
```

so the ident and the rom count in the catalog row are confirmed against the
running core, not only against its source. **Note the two ids**: bsnes calls SGB
4353, and snes9x calls BS-X 4353. The same number means two different machines in
two different cores, which is exactly why `_start_subsystem_content` resolves by
IDENT and lets the core's own published table supply the id. Never hardcode one.

**bsnes refuses a bare `.gb`** — `retro_load_game` came back false, "This core
refused the game", zero frames — so there is no plain-load path to fall back on
and the subsystem really is the mechanism. (That control run had no `SGB1.sfc`
installed, so it does not distinguish "bsnes has no standalone Game Boy mode"
from "bsnes wanted SGB mode and could not find the cartridge"; either reading
leaves the row as written.)

**The subsystem leg passes end to end**, measured against Donkey Kong (World)
(Rev A) (SGB Enhanced) with the No-Intro `SGB1.sfc`
(md5 `b15ddb15721c657d82c5bab6db982ee9`, 256 KB) in `libretro/system/bsnes/`:
1596 frames at **256×224**, and the arcade-cabinet border rendered in colour with
the Game Boy screen inset. The whole path is proven — catalog row, ident, pair
order, firmware lookup and core.

**Two traps the picture cost, and neither shows up in a log.** The core's frame
carries an alpha channel it never fills, so a straight `img.save_png` writes a
fully transparent image — 13 KB of real picture that every viewer paints as a
blank white rectangle. `sgb_probe` flattens to `FORMAT_RGB8` before saving. And
`--headless` gives back a correctly SIZED frame with nothing drawn into it, so
the size oracle reads 256×224 and passes while the shot is blank; run windowed
whenever the border is what you are checking.

Sample late, and more than once. The frame is 256×224 from the very first frame,
because the SNES draws the whole field whether or not the border has arrived —
the border lands when the game sends its SGB packets, which for Donkey Kong is
somewhere past ten seconds. `--at=8,16,26` rather than one fixed moment.

**bsnes saves through its own VFS, not through RetroXR's SRAM path, and this is
true of every bsnes machine rather than only the Super Game Boy.** Read at source
and confirmed on disk:

```cpp
void *retro_get_memory_data(unsigned id) { return nullptr; }
size_t retro_get_memory_size(unsigned id) { return 0; }
```

Every id, `RETRO_MEMORY_SAVE_RAM` included — so `SetSramPath` and everything
`SramPaths` composes reaches nothing. bsnes instead answers `save.ram` out of
`program.cpp`'s VFS by asking for `RETRO_ENVIRONMENT_GET_SAVE_DIRECTORY` and
appending the loaded ROM's base name, which lands at
`libretro/save/bsnes/<rom>.srm`. Playing a Game Boy game through the adapter
leaves exactly that file, and no `cart_save_dir` subdirectory is created at all.

The save is therefore the Game Boy cartridge's, which is right — the battery is
in the cartridge, not the adapter, and `ExpansionCatalog` deliberately gives the
adapter no `save_owner` for that reason. But it is keyed to the ROM's **filename**
where every other core's is keyed to the cartridge's `save_id`, so renaming a ROM
orphans its save, and two copies under different names keep separate ones. The
Saves panel, save backup and netplay's SRAM transfer all read the `SramPaths`
file, which for this core is not the one being written. Not yet reconciled;
`expansion_tests` pins RetroXR's half and says in as many words that it is not
claiming the core's.

### 2i. The Sufami Turbo — two cartridges in one adapter

The Bandai adapter that goes in a Super Famicom slot and takes **two** small
cartridges, nine of whose thirteen games link the one in slot B into the game in
slot A. It is the only unit in `ExpansionCatalog` with more than one bay, and the
reason a bay is addressed by index at all.

**snes9x has the same dead constant here that it has for the Super Game Boy.**
`RETRO_GAME_TYPE_SUFAMI_TURBO` is `#define`d *and* has a working `case` in
`retro_load_game_special`, and is registered in no subsystem — so no frontend can
reach it. Do not be fooled by the grep hit; that is twice now in one core.

What IS advertised, confirmed at runtime, is:

```
Subsystem 'multicart_addon' (Multi-Cart Link): 2 rom(s), id=4357
Subsystem 'bsx' (BS-X): 2 rom(s), id=4353
```

The Multi-Cart Link case sniffs the FIRST cartridge with `is_SufamiTurbo_Cart`
(size in `0x80000..0x100000`, `"BANDAI SFC-ADX"` at 0, and *not* `"SFC-ADX BACKUP"`
at 0x10 — that marker is what makes STBIOS.bin the BIOS rather than a cartridge),
loads `STBIOS.bin`, and calls `LoadMultiCartMem(A, B, bios)`. One cartridge is a
first-class configuration, not half a pair: `retro_load_game` sniffs the same
header and maps slot B empty.

**A missing STBIOS.bin does not silently degrade** — measured, because the obvious
guess was wrong. `rom_loaded` stays false and the load is refused outright: zero
frames, `content_load_failed`. Note `Cart is Sufami Turbo...` prints in that case
too, so that line alone is not a pass. The line that means it really mapped is
`Map_SufamiTurboLoROMMap`.

**Measured 2026-08-30** with the No-Intro set: SD Ultra Battle Ultraman Densetsu
in slot A and Seven Densetsu in slot B, 767 frames at 256×224, and the game
itself reporting the B cassette's backup state — which is the proof the link is
live, since a game that could not see slot B would not mention it. Poi Poi Ninja
World runs the single-cartridge path.

**Both cartridges keep their saves, and it took a bridge change to do it.**
`retro_get_memory_size` answers `RETRO_MEMORY_SAVE_RAM` and
`RETRO_MEMORY_SNES_SUFAMI_TURBO_A_RAM` from the same case — slot A alone — while
slot B sits under `_B_RAM` at `(4 << 8) | RETRO_MEMORY_SAVE_RAM`, a core-specific
id defined in snes9x's own `libretro.cpp` rather than in `libretro.h`. Reading
only `SAVE_RAM` gave 16384 bytes whether one cartridge was in or two, so a linked
pair kept half its progress; SD Ultra Battle said as much every launch, reporting
that the B cassette's backup was not initialised.

`Libretro.SetSramBPath` now carries slot B to a file of its own, with ordinary
save semantics — read back at content load, written when it changes — unlike
`SetPackPath`, which writes over the medium and never reads. The A id is
deliberately NOT used: the core answers it and plain `SAVE_RAM` from one case, so
asking for both would write one cartridge's save to two files.

The path is keyed off the **cartridge**, not the slot (`RetroSystem._slot_b_save_path`),
so a game carries its save between the two wells and lending it to a different
pairing does not overwrite it.

**Every dump is named `.sfc`, not `.st`.** `libretro-core-info-retroxr/snes9x_libretro.info`
overrides `sufami_turbo:st,sfc` for that reason — otherwise the library files them
under `snes` and the adapter's bay refuses them. That override is a WHOLE
copy of the vendored file: the overlay replaces an entry rather than merging, so
a one-line file would delete snes9x's firmware declarations with it.

```bash
"$godot" --path RetroXR --resolution 320x240 --position 20,20 \
  res://DevTools/cores/sufami_probe.tscn -- \
  "--a=$HOME/retroxr/roms/sufami_turbo/<A>.sfc" \
  "--b=$HOME/retroxr/roms/sufami_turbo/<B>.sfc" --sram=/tmp/t.srm
```

The probe cannot read its own log — `Libretro` publishes no log signal — so the
branch is asserted by the CALLER grepping the run. `--sram` reports the flushed
size, which is how the save limit above was measured.

### 2j. The DS's Slot-2 — a second slot on the console, not an expansion

A Nintendo DS has a GBA cartridge slot moulded into its front edge, and some DS
games read it (the Pokémon dual-slot transfer, Mega Man ZX, Portrait of Ruin).
It is the one console with a second NATIVE slot, so it is not an
`ExpansionCatalog` unit: `Slot2Catalog` (one row, `nds` → `gba`)
tells `RetroSystem` to build a `Slot2` snap zone, `handheld_model.configure_slot2`
poses it on the front edge (an authored `Slot2Seat` marker wins, as `CartSeat`
does), and `ExpansionLaunch` reads the row as a launch recipe with two new tokens,
`slot2` and `slot2_save`. The recipe exists only while a GBA cartridge is seated,
which is what pins `melondsds` — DeSmuME publishes no such subsystem.

**Verified in JesseTG/melonds-ds (`src/libretro/info.cpp`, `core/core.cpp`):**

```
slot_1_2_roms[] = { "Nintendo DS (Slot 1)" nds, "GBA (Slot 2)" gba, "GBA Save Data" srm|sav (need_fullpath, optional) }
subsystems[]    = { "gba" (3 roms), "gbanosav" (2 roms) }
```
`game[0]` is the DS card, `game[1]` the GBA ROM (the core asserts its data was
read into memory — the bridge does that for every `need_fullpath=false` entry),
`game[2]` the GBA save PATH. **The GBA save never goes through
`retro_get_memory_data`**: the core opens that path itself and **throws on a path
that does not exist** ("Failed to open GBA save file", load refused) **and on an
EMPTY one too** (measured 2026-09-21 — it sizes the cart's save memory from the file),
and writes the SRAM back to it itself. So the `slot2_save` token CREATES the file
when it is missing or empty, seeded as erased (0xFF) memory of the size the GBA ROM's
own save-type string declares (`Slot2Catalog.blank_gba_save`: `EEPROM_V` 8 KB,
`SRAM_V` 32 KB, `FLASH_V`/`FLASH512_V` 64 KB, `FLASH1M_V` 128 KB, none → 32 KB), keyed off the GBA cartridge's own `save_id`
under the GBA game's stem (the save follows the GBA game between DS games).
`gbanosav` is not a fallback: it never writes a save.

The bridge needed no change; `WrapperEmuThread.cpp` already handles per-rom
`need_fullpath` and refuses a missing file up front. Netplay starts every
machine through the single-ROM path, so a DS with a GBA cartridge boots its
DS card alone in a session — not extended.

`expansion_tests` `slot2/` (27 cases) pins the gates, the pose (printed basis:
top edge out of +Z, label down), the recipe order and the save file's existence.
What no suite covers is the core actually taking the pair: that needs melondsds,
the DS firmware, a DS ROM and a GBA ROM. MEASURED 2026-09-21 with
`DevTools/cores/ds_boot_probe` (`--rom= --gba=`): Super Mario 64 DS + a never-played
Classic NES Donkey Kong, seeded blank, boots; with `melonds_boot_mode=native` the DS
home screen lists both ("Start GBA game."). The log line is
`Loading subsystem 'gba' (id=...) with 3 file(s)`.

**The Rumble Pak and the Memory Expansion Pak** (`nds_rumble_pak`, `nds_memory_expansion_pak`) go in the same slot. They are
`ExpansionCatalog` units of `MOUNT_CARTRIDGE`, named in the row's `cart_slot_units`, so SLOT-2 takes them and the card slot
does not; `needs_model` with `RetroSystemModelNDS.has_slot2` keeps the slot off a DSi. What the core is told is
`melonds_slot2_device` (`rumble-pak`, `expansion-pak`; `ForcedCoreOptions.ds_slot2`), which it reads once at start and ignores
with a GBA ROM in the slot or in DSi mode.

- **Pinned only while a Pak is in, and put back at power-off.** The option's other values are hardware the room has no object
  for (the solar sensors, the Motion Paks), so an empty slot leaves it to the player. `RetroSystem._DISPLACED_MACHINE` lists
  the options that are one machine's alone; what a pin took is restored, and a key the file did NOT have is taken out again
  (`CoreOptionsStore.erase_values`), or the next DS in the room would run with a Pak it has not got.
- **Rumble** comes through the ordinary rumble interface on port 0. `slot2_rumble` shakes the Pak (`UnitShake`: the drawing
  moves, never the body) and passes it on; once a Pak the run started with is pulled the hand gets nothing, though the core
  goes on driving it.
- A shell with a dust cover takes it out of the way in `slot2_unit_changed(unit)`; a shorter slot (the DS Lite's) needs the
  Lite's own Paks, which are a mod's variants with a `connector` of their own.

`ds_family_tests` (`paks/`, `restore/`, `rumble/`). Not run on a core yet: that a game finds either Pak is read at melonDS
DS's source, not measured.

### 2j′. The 32X — a scanned shell, seated by its plug

The 32X wears `imported-assets/consoles/sega_32x/sega32x.glb`: RetroXR-models'
laser-scanned unit, debranded (the "32X" badge is left off; the scan has no
moulded marks), at its distance level (24.7 k triangles, 1024 px normal and
occlusion maps, about the Genesis shell's budget). Sega's Genesis Model 2 spacer
is a separate accessory beside it (`sega32x_spacer.glb`, below).
`Tools/glb/prepare_sega32x.py` builds both; the LICENSE beside them says what is
scanned and what is not. The GLB is real size, faces +Z, and has
y = 0 on the plane the unit rests on, with the plug hanging 35.7 mm below.

**`size` is the GLB's true bounds, plug included**:
`Vector3(0.20781, 0.09906, 0.11225)`. `_build_shell` fits a shell to `size` per
axis, so this is what keeps the scan at 1:1 (the probe prints the scale:
0.99995-1.00001). Do not round it; a millimetre off is a visible stretch. The
catalog box is then centred on those bounds, 13.9 mm above the resting plane.

**The plug seats at a cartridge's depth.** The row's `connector` (the key the e-Reader rows introduced)
is the middle of a Genesis cartridge standing on the shell's `PlugSeat` marker
(the plug board's bottom edge), in the unit frame: `(0, PLUG_EDGE_Y + h / 2,
0.0111)`, with `PLUG_EDGE_Y` = -0.0485 and `h` the `genesis` row of
`MediaDimensions.CART_SIZES`. **Derived, never a number**: the console seats a
cartridge by its middle, so when that row went from 70 to 67 mm a fixed
`-0.0135` sank the unit and its spacer 1.5 mm into the console, inside the
spacer test's old 2 mm tolerance (now 0.5 mm). Every console's slot already
seats a cartridge there, so no console is measured. On the Model 2 this puts the board edge at y = 0.0375 and
z = -0.0319, the slot's own cart seat, and the unit faces +Z like the console
(no `seat_yaw`). Measured by `DevTools/models/sega32x_probe`.

**On the Model 2 that leaves the unit standing 13.1 mm up.** The console's top
(the slot's hump) is at 59.0 mm, the 32X's resting plane at 72.1 mm. That is the
real hardware, not a seating bug: on a Model 2 the plug bottoms out in the edge
connector with the unit clear of the console, and Sega packed a black plastic
riser that clips under the 32X to fill the gap (gametrog.com's Model 2 hook-up
guide). Owners describe it as about half an inch; a level photo of a 32X on a
printed copy puts the 32X body's underside ~21 mm (+-4) over the slot ring, and
here it is 22.6 (the 32X's own 9.5 mm neck plus 13.1). **This number is the
Genesis's**: it was 21.7 while the Model 2 shell was modelled 16 mm too flat
(43 mm against Sega's 59), which is what made
the spacer look tall.
**The spacer is its own accessory**, as it was in the box: "Model 2 Spacer" on the
32X's card (`SpawnCatalog._PERIPHERALS["sega32x"]`; `items_for` appends a unit
card's own rows after its units, and still never a console). It is
`Sega32xSpacer` (`Scenes/Objects/peripherals/sega32x_spacer.tscn`), shaped after
the N64 paks: a pickable in group `sega32x_spacer` with an identity grab point
and no state. The 32X's row names that group as its `accessory_group`, so the unit
grows an `AccessoryMount` snap zone at its shell's origin (30 mm capture, like the
paks' ports, so it never wins a grab meant for the unit). The spacer's model shares
the 32X's frame, so clipped on it lands exactly where it was modelled, and from
then on it rides the unit -- in a hand, and into the slot, where its underside
lands on the console's roof (0.0 mm: the highest of its downward faces, on the
slot's hump). Clipped on, it is exempt from the unit (whose box
runs down to the plug tip, enclosing it) and, while the unit is seated, from the
console (`_except_accessory_from`, following `_bind_host` / `_unbind_host`).
**Saved on the UNIT** as `"accessory"` (in `_REFERENCE_FIELDS`); the spacer's own
entry is a pose, like the paks'. Live attach is not a net event -- nor is seating
the 32X itself; a late joiner gets both from the snapshot. `expansion_tests
--only=spacer` and `scene_tests --only=spacer` (the save/clear/load round trip)
pin it.

The spacer was built in RetroXR-models (`sega-32x/build_spacer.py`, not scanned: its
outline is the 32X's own underside collar, its top follows the collar's uneven
bottom edge; 5,120 triangles). **Its underside is THIS Genesis's top**:
`genesis_top_map.py` maps genesis_console.glb under the seated 32X and the floor lies
on that map, as the moulded part does; a flat floor stood up to 8 mm clear at the
corners. Both were rebuilt on 2026-12-29, when the Genesis took our own unbranded
shell (`unbranded-shells.md`). Rebuild both again if the Genesis shell or its cart seat
changes (the map takes the resting plane, `--rest-y`, which the probe prints). A Model 1 needs no
spacer: the 32X rests on that console.

**Its own slot is modelled, so its bay follows the shell.** `_build_well_bay`
puts the bay on the `CartFloor` marker (the plate at the bottom of the slot
funnel) plus half the cartridge's height, and draws no dark `WellMouth` plate.
The box roof, which every other well unit uses, is 18 mm in front of the real
slot and 2 mm high. The probe measures the seated cart's bottom on the floor at
0.0 mm and centred in z. The cart standing in it is the photographed 32X cartridge
(`sega32x-cartridges.md`), 112.8 × 73 × 17 mm; the slot is 114.0 × 18.5 mm at its
narrowest, 5 mm above the floor, so it clears by 0.6 mm a side. `Flap_Front` /
`Flap_Back` are origined on their hinges and swing ±80° while a cartridge is in
(`_swing_flaps`), the Mega Drive's own figures. The flaps reach the funnel walls
at about 82°.

```bash
"$godot" --path RetroXR --resolution 960x720 --position 20,20 \
  res://DevTools/models/sega32x_probe.tscn -- --out=C:/path/to/stills
```

Windowed. It spawns the spacer beside the unit, clips it on, seats the pair and
loads a cartridge. It hides every visual except the shell, the spacer, the
console's model and the cartridge (the room's panels stand in front of its
cameras; it only ever hides, so hidden hand poses and highlights stay hidden), and
prints facing, gap, plug depth, spacer contact, the cart against `CartFloor`, and
the flap angles.

### 2j″. The 32X's A/V IN and A/V OUT, and the Video Link Cable (2026-11-02)

On the real hookup the console's picture goes THROUGH the 32X: Sega packed every 32X
with the **Video Link Cable (600-6411)**, a short patch lead with the Genesis Model 2's
9-pin mini-DIN at both ends, from the console's A/V OUT into the 32X's A/V IN. The 32X
lays its own picture over the console's and the set is cabled to the 32X's A/V OUT
(chromagi.com's 600-6411 / 600-6412 pages; the **Conversion Cable, 600-6412**, adapted
a Model 1's 8-pin DIN, and RetroXR has only the Model 2, so it is not built). Sega's
length is not on record; replacement leads for this hookup are sold at 30 cm, so this
one is 30 cm.

- **Sockets.** The row's `av_socket` (the Genesis's own `genesis_av_port.tscn`) and
  `av_in` / `av_out`, points in the shell's GLB frame: RetroXR-models'
  `prep_scan.py` `MINIDIN` centres (-1.8, 31.3) and (17.2, 31.3) on the socket's black
  face 1.2 mm inside the panel (y 53.66 − 1.2), in glTF's (x, z, −y). An `AvInPort` /
  `AvOutPort` empty in the shell wins (the models' export carries none yet).
  `ExpansionAv.build` makes them, named `AvIn` / `AvOut` (saved: never rename), the IN
  as `MultiAvPort.input`, turned exactly as the Genesis's own A/V OUT is so the plug
  stands upright in all three (+Z out of the panel, +Y down, composed with the plug's
  half turn about X).
- **The unit is the sockets' device**: `RetroExpansion` answers
  `on_av_topology_changed`, so `Port.get_device()` stops there, and a plug in them is
  saved and sent against the unit by the socket's name, as its ADAPTOR jack is.
  `EthernetPort.get_device` already treated a unit as a device; `DcPort`'s fallback
  gives the same answer.
- **What passes is `AvGraph`'s** (`av-suite.md`, "Pass-throughs"): a console whose
  A/V OUT reaches the 32X's A/V IN is given the 32X's onward links as its own, so the
  set files the Genesis on its input and the console sends it picture and sound, with
  no code in either. The 32X only tells the console when to look again (a cord moved
  on one of its sockets, its supply came or went): the set's lead on the A/V OUT never
  touches the console, so nothing else would.
- **An unpowered 32X passes nothing** (`ExpansionAv.passes`: its `PowerInput`, the
  MK-2103 in its ADAPTOR jack). With power simulation off everything has a supply.
- **The console's own A/V OUT still carries the whole picture with a 32X fitted.**
  The core draws the 32X's layer and the Mega Drive's as ONE frame, so a set cabled
  straight to the Genesis still shows a 32X game, as it always has. On the hardware
  that lead shows the Mega Drive's layer alone; there is no way to get it from the
  core. Rooms saved before this keep working.
- **The mini-DIN plug is the connector's REAL size** (`gen_genesis_av.gd`: an 8.95 mm
  shield, the Kycon KMDLAX drawing's; an 11.5 mm head; pins on the 32X socket's
  `DIN_PINS` layout), for every lead that wears it. Until 2026-11-02 it was 5.6 / 7.2 mm,
  sized to RetroXR's Genesis shell, a third-party Model 2 whose moulded A/V OUT opens to
  only 6.2 mm with its DC jack 9 mm away; in the 32X's sockets, modelled to the real
  hardware (a 9.7 mm shell in a 13 mm hole), it sat loose with a ring of socket round
  it. On the Genesis shell the bigger head covers the small mouth and is seated 2 mm
  off-centre, away from the DC jack (`genesis_model.gd` `_AV_NUDGE`): centred, it would
  overlap the MK-2103's 9.8 mm plug in that jack by 1.6 mm; 2 mm over it clears by
  0.35 mm and still covers the mouth. The shield goes into the case behind the head.
  The leads' plug colliders and the socket's ghost are the head's size.
- **The Genesis's adapter goes in its moulded DC jack** (fixed 2026-11-02). The shell
  carries no inlet marker, so `genesis_model.gd` adds one, `DCInPort` at `_DC_IN`
  (-0.0489, 0.0262, -0.1043): the middle of the moulded socket, measured off an
  orthographic render of the shell's back by the method that reads `_AV_OUT` back exactly.
  `SystemPower.seat_on_model_inlet` puts the socket there and hides the stand-in's drawn
  jack. With the MK-2103 in it, `sega32x_av_probe` measures the Video Link Cable's plug
  in A/V OUT 11.1 mm from the DC plug's axis, 0.45 mm clear (it was 80 mm off, in a
  stand-in jack low on the right of the back).
- **The primitive box takes both leads too.** The box stands in for a Genesis only
  when its shell is not there (a checkout without the GLB, a room naming the
  placeholder), and it wore a phono row that took neither the A/V Cable nor the Video
  Link Cable. `RetroSystemModelDefault._MULTI_OUT_SCENES` now gives a `genesis` box the
  Genesis's own socket where the SNES box wears its Multi Out: on the back panel at
  (0.1, 0, -0.1255), turned about X as `genesis_model.gd` turns its own.
- **A socket drawn where nothing moulds one.** `genesis_av_port.tscn` carries a
  `PanelJack`, HIDDEN (the Genesis's shell and the 32X's mould their own, and a second
  drawn over either would z-fight it); a surface that moulds none turns it on with
  `MultiAvPort.draw_jack(true)` -- the primitive box, and a 32X on its plain box
  (`ExpansionAv.place`, `BOX_PROUD` off the face). The mesh is
  `DevTools/gen/gen_genesis_av_jack.gd`'s, the 32X socket's sizes: a 12.4 mm chrome flange,
  a dark 9.7 mm mouth and the 7.7 mm insert with nine contact holes on the plug's pins,
  all FLAT and 0.2-0.4 mm proud of the panel. A first bake with a real 7 mm bore drew its mouth behind the solid box's face,
  which hid it, and the socket read as a chrome ring round a patch of box.

Tested by `av_tests` `routing/` (the 32X's six cases: sockets, keying, the hookup in
every order with a no-cable control, an unpowered 32X, the primitive box through the
whole hookup, and the drawn jack shown only on a bare face), mutation-checked (no
splice, a 32X that tells nobody, a 32X that always passes, the box back on its phono
row, a jack never drawn). How it looks:

```bash
"$godot" --path RetroXR --resolution 960x720 --position 20,20 \
  res://DevTools/models/sega32x_av_probe.tscn -- --out=C:/path/to/stills [--nolink] [--primitive]
```

Windowed. It seats the 32X with its spacer on a Genesis, shoots the empty sockets,
plugs an MK-2103 into the console's DC jack and the 32X's ADAPTOR, cables both leads
(a set off camera), prints which input the set files the Genesis on, which way the
32X's plug stands and how far each A/V plug's head clears the nearest DC plug, and
shoots the back of the stack, the console's A/V OUT and the 32X's panel. `--nolink` leaves the Video Link Cable out: the set must
then have no Genesis on it. `--primitive` puts the 32X on the primitive box. Headset,
Quest and netplay OWED.

### 2j-scd. The Sega CD Model 2 — a stand-in the Genesis stands BESIDE (2026-11-08)

The `sega_cd` unit is now the **Model 2** (MK-4102, the 1993 top-loader). Until
2026-11-08 it was a 320 x 80 x 280 box with a front drawer that the console sat
square on top of; the Model 1 (MK-4100, the front-loading drawer) is not built yet.
The id, its memory, firmware, boot recipe and power profile are unchanged.

**What the hardware is** (Sega's Model 2 manual, `Sega CD System Manual - Model 2 (U)`
on archive.org; RetroXR-models `sega/sega-cd/console-2`, read off Sega's design patent
USD351,385 at the published 220 mm depth): a long low base whose platform takes the
console, and on the right the drive's housing with its lid hinged at the back. The
console is slid on "sideways, from left to right" until the expansion edge in its
RIGHT side (behind the panel that comes off) is in the receptacle on the drive's left
wall. The back has AC ADAPTOR (5.5 x 2.1, MK-1602, 9 V 1.2 A), MIXING (3.5 mm stereo)
and LINE OUT RIGHT / LEFT (phonos). The front has the ACCESS lamp and the OPEN knob,
a lever pressed down. Sega packed an **extension spacer and its plate** and a **sound
mixing cable**, both "for use with the original Genesis model".

**The shell is a primitive in the models' frame** (`SegaCd2Primitive`,
`Scripts/Objects/systems/sega_cd2_primitive.gd`, built in code because most faces are
slopes; `Scenes/Objects/expansions/sega_cd2_primitive.tscn`). It uses the model's frame
(+X right, +Y up, +Z front, y = 0 under the feet, x = 0 mid-plan) and its marker names:
`LidPivot`, `DiscSeat`, `DCInPort`, `MixingAnchor`, `LineOutLAnchor`,
`LineOutRAnchor`, `ExpansionAnchor`, plus the expansion code's `EjectButton` (the
model's `KnobOpen`) and `AccessLed` (its `LampAccess`). **The detailed model can
replace it as the unit's `shell` without a seat or jack moving** (rename those two
meshes, or teach `_build_eject_button` / `_build_shell` the model's names). Simplified:
square corners (the real ones are rounded, and the front-right is swept round 72),
the drive's convex front as two planes, the knob on the nose, the jacks on the back
face (not 7 mm into an inset), and the rails and windows drawn as inlays. `size` is
its true bounds, 396 x 84.3 x 220.6 (the DC mouth stands 0.6 mm proud), so the fit
is 1:1. **396 is Sega's published width**, chosen over the patent drawing's 381 on
2026-11-08: the constants stay the patent's as params.py reads them, and `_stretch`
multiplies every x by 396 / 381 once the parts are built (`SegaCd2Primitive.SX`), as
the model does.

**New row fields** (`ExpansionCatalog`), all shell-overridable except the two audio flags:
- `seat`: where the console's foot lands, in the shell's frame. Here it is the drive's wall on
  the deck, (23.39, 43, 0) mm (the patent's 22.5 x SX).
- `boxes`: collision and pointer AABBs in the shell's frame. Here they are the base, and the
  drive above it, so a console on the platform is not inside the unit's box.
- `lid_open_deg`: -85.
- `line_out` and `mixing`: the audio sockets, below.

A shell with `LidPivot` and `DiscSeat` supplies its own lid and disc seat
(`_build_tray_bay`). The OPEN knob is `eject_axis` down, 2 mm.

**The console's foot is its expansion edge.** `RetroSystemModel.expansion_foot(aabb)`
puts the foot mid-underside by default. `RetroSystemModelGenesis` puts it at its RIGHT
side, half way along its depth. So a Genesis Model 2 (220 wide) lands at x -86.61 and a
Model 1 (the `xenu.genesis1` mod's 280-wide shell, which extends this model) at
-116.61: both are the models' own `ConsoleSeat`s, with no per-model number anywhere.
The Sega CD is the only unit a Genesis stands on, so nothing else moved.

**The extension spacer** (`SegaCd2Spacer`, `Scenes/Objects/peripherals/sega_cd2_spacer.tscn`)
is the 32X spacer's arrangement: a stateless pickable, row `accessory_group`
`sega_cd2_spacer`, clipped into the drive's `AccessoryMount` (at the shell origin).
It is saved on the DRIVE as `accessory`. Its geometry, from `console-2-spacer/params.py`
in the drive's frame, is LOW confidence (read off auction photographs): a ribbed bar 52
mm out from the platform's left end (x -250.5 to -198.1, moved 7.5 left with the base's
end at the 396 width), level with the rim, with the rails carried on as
slots, the steel plate under both, and two feet. It changes nothing the machine does.
A Model 1 seats without it and overhangs, as on the hardware. It is spawned from the
Sega CD's card ("Extension Spacer (Model 1)").

**An accessory's mount must sit where its BODY is** (row `accessory_at`, shell frame,
2026-11-08). A snap zone takes on release only a body inside its grab sphere, but its
ghost is placed by the object's grab point. The spacer's mount sat at the shell's
origin, 22 cm from the bar, so the ghost lit ("it slots in") and the release let it
fall. The mount and the spacer's `GrabPoint` are now both the bar's middle (x -224.3,
24 up), the same point in the same frame, so it seats exactly as before, and the hand
holds the bar. The 32X's spacer has its body at its origin and needs none.

**The ACCESS lamp is genesis_plus_gx's LED 1** (row `access_led`, 2026-11-09). The core
publishes libretro's LED interface: LED 0 is the Z80 running (`zstate`), LED 1 the sub-CPU's
LEDR bit (its LED register at $FF8000, the red ACCESS lamp the BIOS drives). libretro-godot
hands the core the interface and re-emits each change as the `Libretro` node's
`led_state(led, on)`. The unit's `AccessLed` mesh follows the LED its row names: 1 for the
Sega CD, the default 0 for snes9x's Satellaview. It used to be a fixed 0, so the Sega CD's
lamp followed the Z80. A mod's shell must name its lamp mesh `AccessLed` (with a
`BaseMaterial3D` on surface 0) for the lamp to light. Measured with the real core
(`DevTools/cores/sega_cd_led_probe`, `--leg=bios`, a US BIOS, no disc): LED 1 flashed, on
about 20 frames and off about 10, 73 changes in 20 s, as the manual says it does with no
disc. The drive's lamp followed it with 0 frames out of step, and LED 0 changed 3 times.
`--leg=disc --disc=<a Sega CD disc>` is the reading leg (not run yet). `segacd2/` emits
both LEDs at the lamp, mutation-tested.

**The OPEN knob is pressed down, so its hit box is the knob's own.** `_build_eject_button`
used to put a cap's box on a SIDE face whenever the cap sat proportionally nearer a side
than the front (meant for the Game Boy Player's sideways lever). Once the 396 width moved
the knob 89% of the way out, its box went to the drive's right face. It now does that only
for a sideways `eject_axis`. The drive's collision and pointer box stops where the front
falls to the nose (z 90); a low box covers the nose's foot, so nothing stands in front of
the knob. `segacd2/` aims `InteractionResolver.resolve_desktop` at the knob from three seats.

**Sound: LINE OUT and MIXING** (`ExpansionAudio`, `HostLineOut`):
- The LINE OUT phonos are `HostLineOut` sockets, the `AdapterJack` arrangement. Their
  `get_device()` is the console on the drive while that console's sound reaches it, and
  null otherwise. So the console's own `AvSource.resolve` counts them among its outputs,
  with no change to AvSource. They are saved under the drive (`save_owner`).
- The sound reaches the drive (`ExpansionAudio.carrier`) from a console with no PHONES
  jack (a Model 2, through the connector). From a console WITH one (a Model 1), it
  reaches it only while a lead runs from that jack into MIXING.
- `carrier` reads the MIXING plug's own cable, never `AvGraph`: `own_links` asks every
  socket for its device, the line out's included, which would recurse.
- `ExpansionAudio.refresh` (deferred, via `RetroExpansion.settle_line_out`) re-resolves
  the console that carried it before and the one that carries it now, and the leads in
  the line out. It runs when the console is seated or lifted, when a plug moves in one of
  the three sockets, and when a cord moves anywhere on the drive (`on_av_topology_changed`).
- The core gives ONE mixed stream, so this is coarser than the hardware. A real Model 1
  with no mixing lead still puts the CD's own audio on the line out. Here the line out is
  the whole machine or nothing, and the console's A/V OUT carries the whole machine either
  way. A machine plays through one sink (the first AvSource finds).

**The Genesis Model 1's PHONES** is built from the shell's `PhonesAnchor`
(`RetroSystemModelGenesis.headphone_jack`, `drawn`). `SystemAvPorts.build_phones` used
to skip any console with phono sockets. A model now opts in with
`phones_with_av_ports()` (Genesis: true when its shell has the anchor; every other
model: false). `phones_carry_sound` stays a handheld's: on a console a lead from the
jack reaches a sink through AvSource like any of its sockets, so headphones in a Model
1's PHONES play it.

**The sound mixing cable** (`Scenes/Objects/cables/sega_cd_mixing_cable.tscn`) is the
3.5 mm lead in black (its plug handles take a surface override, because the baked TRS
plug takes no tint). Its 1.0 m length is an ESTIMATE. It is spawned from the Sega CD's
card.

Tests: `expansion_tests segacd2/` (31 checks: the 1:1 fit, the socket at the wall, the
two boxes, a Model 2 at -86.61 and a Model 1's foot at -116.61, the shell's lid at -85 and
the disc on the DiscSeat, the knob, the spacer in the drive's frame, the three sockets on
the back facing out, a set on the LINE OUT playing a Model 2, and a PHONES-jack console
silent there until the mixing lead goes in and again once it is out). Mutation-tested:
the foot back at the middle fails 3, the line out always carrying fails 3. The suites
boot with no mods, so the real Model 1 is the probe's:
`DevTools/models/sega_cd2_probe` (windowed) mounts the checkout's
`mods/xenu.genesis1.zip` in-process, never the player's mods folder. It prints a Model 2
at -86.6 and the real Model 1 280 wide at -116.6 with its PHONES built, and the line out
carrying nothing until the mixing lead goes in. Its stills are the drive, the lid open,
the back, a Model 2 seated, the spacer on, and a Model 1 on it with the lead in.
Headset, Quest, a real game's audio through the LINE OUT, and netplay are OWED.

## Firmware never hides a unit (2026-10-26)

Every expansion unit is offered on its spawn card whether or not its firmware is
installed. A unit naming `firmware` (or an e-Reader's `rom_code` dump) that is
absent gets a small red line under its row (`SpawnCatalog._unit_item`'s `missing`:
"BIOS missing: <files>", or "Not in your library: ..." for an e-Reader), and
switching on a machine built with it refuses with the usual "BIOS required" toast
(`ExpansionLaunch.missing_firmware` -> `ExpansionCatalog.missing_row`, appended to
`missing` in `power_on`). The one exception is the console's OWN cartridge
booting past a drive -- a Mega Drive game on a Mega Drive standing on a Sega CD --
found by the first resolving token of the recipe being `host`. Before this the
units were left off every card, so a player with Sega CD discs and no BIOS saw no
Sega CD at all and nothing said why. `expansion_tests scd_missing/`.

### 2j-sk. Sonic & Knuckles — Lock-On Technology

`sonic_knuckles` (`Scripts/Data/systems/expansions/sonic_knuckles.gd`) is a Genesis
cartridge with a Genesis slot under a lid in its roof: `MOUNT_CARTRIDGE`, `media`
`genesis`, offered on the Genesis card. Seat Sonic 3 in it and the console plays
Sonic 3 & Knuckles; Sonic 2 makes Knuckles in Sonic 2; anything else S&K does not
recognise gives Blue Sphere.

**The core does all of it; the room only builds the machine.** Our genesis_plus_gx
fork carries upstream's lock-on unchanged (`core/cart_hw/md_cart.c`, `TYPE_SK`):
the content is the TOP cartridge, and with `genesis_plus_gx_lock_on = "sonic &
knuckles"` it loads `system/sk.bin` (2 MB, header `SONIC & KNUCKLES` at 0x120)
over $000000-$1FFFFF and `system/sk2chip.bin` (256 KB, the Sonic 2 "UPMEM" chip)
at $300000. The option is read at load (`reinit`), so a game seated while the
console runs plays on its next power-on. Refused for a top ROM over 4 MB.

**Both files, or nothing.** sk2chip.bin is read INSIDE the sk.bin branch and the
lock-on flag set only when it loads too, so without it the console plays the top
cartridge alone, silently, for every game and not only Sonic 2. Hence the row's
`firmware_all` (a new catalog field: `firmware` as a checklist rather than
alternatives; `ExpansionCatalog.firmware_missing`, and `missing_row` names the
first missing file), so power-on refuses with "BIOS required" naming it.
The adapter's own program is the firmware (`rom_from_firmware`, the Super Game
Boy's arrangement): with its slot empty the plain `expansion:` token falls back
to sk.bin, which plays plain Sonic & Knuckles.

`ForcedCoreOptions.sonic_knuckles_lock_on`, Genesis + genesis_plus_gx only, both
ways: ON when the unit is in the stack and `rom_path` (which the stack has set by
then, `ExpansionLaunch.apply_expansion_launch`) is not sk.bin; OFF with the slot
empty (S&K locked onto its own ROM) and on a bare Genesis (the key lives in the
one shared `.opt`). The BOOT row pins genesis_plus_gx: picodrive has no lock-on.
Power-on logs `[Expansion] Sonic & Knuckles lock-on <value> (top slot <rom>)`.

**Measured 2026-11-01** with `DevTools/cores/sk_lockon_probe` (windowed, one leg per
process: `lock`, `bare` the control, `alone`), No-Intro dumps, the room's own
RetroSystem: Sonic 3 -> the SONIC 3 & KNUCKLES title and S&K's Data Select (the
bare leg differs at every sample); Sonic 2 -> Knuckles in Sonic 2; Sonic 1 ->
the "NO WAY?" screen, then Blue Sphere on A+B+C (`--press=abc`); **The Lion King
(3 MB) -> plain Sonic & Knuckles, frame for frame the alone leg's**. That last is
the real hardware: the cartridge's mapper shows a large game's LAST 2 MB, finds
no header there and boots S&K alone, so it is not a bug to fix.

**It goes into a 32X too** (2026-11-03), as on the hardware, where the 32X passes
the cartridge bus straight through. `ExpansionCatalog.nests_in(unit, outer)`: a
`MOUNT_CARTRIDGE` unit of a console whose games `outer` `passes` -- so the 32X's
slot (`_accepts_media`) takes S&K and nothing else of the kind. Seated there, the
32X binds it to the console the 32X is on (`RetroExpansion._bind_nested`), when it
is seated or, for an S&K put into a loose 32X, when the 32X goes in later; it
leaves the stack when lifted out of the 32X or with the 32X. The console's stack
then reads `genesis|sega_32x|sonic_knuckles`, a BOOT row of its own (genesis_plus_gx,
lock-on: a cartridge in S&K never needs the 32X; rows for a Sega CD under the
console too). **A nested unit is the OUTER unit's media and nothing else's**:
`nested_in()` keeps it out of the console's saved `expansions` list (restore would
reseat it in the console's own slot, on top of the 32X), out of the console's
`_on_cartridge_removed` (which unbinds the first cartridge-type unit it finds), and
out of `SeatedCollision.lend` to the console (the 32X already carries its box).
Measured: `sk_lockon_probe --leg=lock32x` with Sonic 3 gives the S3&K title, its
later frames byte-identical to the `lock` leg's.

`expansion_tests --only=lockon` drives the gate on the REAL genesis_plus_gx system
folder (a player's files moved aside and back, scratch ones written and removed).

Owed: a model (the box is a primitive, size ESTIMATED, no hinged lid), the
headset, the Quest, and netplay (peers need identical sk.bin/sk2chip.bin; what
the session fingerprint covers there is unchecked).

### 2j-mt. The Memory Track — a cartridge in the Jaguar CD's own slot (2026-12-29)

`jaguar_memory_track` (J8911) goes in the cartridge slot on the Jaguar CD's hood, not in the
console. The CD's row says `pass_slot`: `RetroExpansion._build_pass_slot` adds one more snap zone
after the unit's bays (so slot 1 of the CD; the disc is slot 0), which takes only a cartridge unit
of the same console that carries no media (`ExpansionCatalog.passes_through`). Game cartridges are
not taken there. The Memory Track is then the CD's media: it joins the console through the CD
(`_bind_nested`), leaves with it, and is saved as the CD's `media_b`. A shell gives the slot a
marker, `PassCartFloor`, where a cartridge's foot rests; a shell without one has no slot. The
stand-in grows a block behind its box.

virtualjaguar has a Memory Track in by default, read at load, so with a CD unit on the console
`ForcedCoreOptions.jaguar_memory_track` pins `virtualjaguar_memory_track` to whether the
cartridge is there. Its 128 KB is a part of the disc's own save (256 bytes of EEPROM, then the
cartridge), and the core reports the same size with it out, so pulling it loses nothing (read in
the core's `retro_get_memory_size`, not tried with a game).

### 2j-voice. The Voice of Odyssey 2 — a unit in the cartridge slot with its volume on a slide (2026-12-29)

`odyssey2_voice` goes in the Odyssey 2's cartridge slot and takes the game in its own top. Its
row's `slide_travel` makes `ExpansionSlide` build a `VRSlider`, `VolumeSlide`: from the shell's mesh
under a marker named `VolumeKnobPivot` (modeled at the quiet end, travel along +X), or a stand-in
knob on the front. It is saved with the articulated controls, so the unit writes nothing of its own.

o2em always has the voice in; what it has is a volume, `o2em_voice_volume` (0 to 100 by 5, read on
every variable update). `ForcedCoreOptions.odyssey2_voice` pins it for every Odyssey 2: the slide's
place with the unit on, 0 without, and `RetroSystem.refresh_voice_option` sends a move of the slide
to a running game. The speech is samples, `voice/*.wav` in the core's system folder; the core skips
missing ones silently, so `ExpansionLaunch` puts up a card when there are none. Not tried with a game.

The stand-in is 150 mm wide where the unit is 348: at full width it covers the primitive console's
POWER key, which the real one has an opening over. A mod's shell gives its own size and boxes.

### 2j-pbc. The Power Base Converter — a stand-in the mod seats by its tongue (2026-12-15)

`power_base_converter` (`Scripts/Data/systems/expansions/power_base_converter.gd`) is
Sega's MODEL No. 1620 (North America; the Mega Adaptor in Japan, the Master System
Converter in Europe): a `MOUNT_CARTRIDGE` unit on the Genesis card whose bay takes
`mastersystem` media, run by genesis_plus_gx as the bare Master System is. The row has
NO `connector`, so its box stands on the console's roof; that is deliberate, because a
box sunk by its middle into the slot would bury itself in the dome.

The `xenu.powerbase` mod (RetroXR-models `sega/genesis/power-base-converter`, the
debranded chain with two lower levels) gives the shell, its true bounds
(186 x 63.06 x 183 mm) and a `connector` of half the game's own Genesis cartridge above
the tongue's board edge, so the tongue goes into the slot as deep as a cartridge and
the base comes down on a Model 1's dome. A Master System cartridge seats on the model's
`CartFloor` (the roof slot's floor, label to the front, 33 mm standing out); the mod's
`pbc_flap.gd` lifts the dust flap on every level's `FlapPivot` (-100 degrees about its X)
while the bay holds or is offered a cartridge, as `xenu.sonicknuckles`' lid does. The
model also carries `CardSlotAnchor` (the Sega Card slot's mouth) and a `ButtonPause`
node on `PausePivot`: neither is wired. A Sega Card is not a media kind here, and PAUSE
on the real unit is the Master System's pause line, which genesis_plus_gx gives to the
pad's START in this mode.

The model was measured through a camera solved on the photograph of one on a Model 1,
so it fits that console; a Model 2 (which the real one fits awkwardly) gets the same
seat, overhanging. `mods/probes/expunits_probe --id=xenu.powerbase --host=xenu.genesis1`
seats it in the stand-in and the modeled Genesis, a cartridge in its roof, the flap open
and shut. Owed: the card slot and PAUSE wired, a real Master System game through the
modeled unit, the headset and the Quest.

### 2j-fm. The FM Sound Unit (FM-70) — on its flat cable (2026-12-15)

`fm_sound_unit` (`Scripts/Data/systems/expansions/fm_sound_unit.gd`) is Sega's YM2413 add-on
for the Mark III (Japan, 1987). The real unit sits on the left of the Mark III's top, its two
hooks down in the vents, and joins the console by a **flat cable into the front expansion slot**
(a 50-way card edge under a cover); a pigtail takes the console's A/V OUT (a 5-pin DIN), and the
picture with the FM mixed in leaves by the unit's own 5-pin DIN, VIDEO OUT (Sega's SD-80 cord or
the Telecon Pack, whose pin goes into the round guide hole beside it). The Mark III's RF still
carries the picture and the PSG sound, without the FM. Sega's leaflet and the reading of every
photograph are in RetroXR-models `sega/master-system/fm-sound-unit/research/notes.md`.

It was a `MOUNT_CARTRIDGE` unit with a cartridge slot of its own (2026-09-04), which the hardware
never had. **The game has no Mark III**: its Master System is the US console, whose expansion
port is underneath. So the unit is now `MOUNT_LEAD`: it stands on its own and its flat cable's plug
(`lead_connector` `sms_expansion`, 0.35 m) goes into the console's expansion socket
(`SystemExpansions.build_lead_sockets`; the default model puts it on the back panel, where a hand
can reach it). The seat is the join, as for the C64's 1541: plugged in, the console is a Mark III
with FM; pulled out, it is not. The game stays in the console's own slot (BOOT `roms: ["host"]`,
genesis_plus_gx pinned).

**VIDEO OUT** is `dock_av` `VideoOut` (`pce_av_plug`: the game's 5-pin DIN A/V lead, 180 degrees,
as the SD-80 is) with `dock_av_adds`: one more output of the console while the unit is joined, the
console's own outputs still carrying. The pigtail into the console's A/V OUT is not drawn (that
socket stays free), and the core's one stream carries the FM on every output, where the real RF
had none.

**The FM chip is a core option** (`ForcedCoreOptions.fm_sound_unit`, both ways, Master System
only): genesis_plus_gx's `genesis_plus_gx_ym2413` `enabled` / `disabled` (never its default
`auto`, which follows the ROM's region byte) and PicoDrive's `picodrive_smsfm` `on` / `off`
(peeked with `core_options_probe`, 2026-12-15). Both are read at load: the row's new field
**`read_at_load`** makes a unit joined to or pulled from a running console say "Switch the console
off and on again for it to count" (`SystemExpansions._notice_adapter_change`, the network
adapters' toast), and every power-on with the unit logs `[Expansion] FM Sound Unit:
genesis_plus_gx_ym2413 enabled for this power-on (read at load)`.

The model is RetroXR-models' `sega/master-system/fm-sound-unit` (the unit and the plug on its
cable; every size an estimate from photographs), worn through the mod `xenu.fmsoundunit`
(`override_expansion_shell`: shell, size, LODs, `lead_plug_model`); without it the unit is the
plain box of `size`. Its `CableAnchor` (the flat cable's exit in the front's foot, turned so its
-Z points out of the front) and `VideoOutPort` are what the game reads. Tests: `expansion_tests`
`fit/` `join/` `media/` `launch/`, `cores_data_tests` `forced/`. A real FM game through it, the
headset, the Quest and netplay (peers need the same unit; the option is in the boot's pinned set)
are OWED.

## A unit the console has built in (2026-11-28)

Any console model can list the units its shell has built in, with
`RetroSystemModel.builtin_expansions()`. The rule is the same on every console. A unit
can be listed when it belongs to that console's system and plugs into a socket on the
console (`MOUNT_ABOVE`). `SystemExpansions.builtin_ids()` keeps those ids and logs a
warning for any other id. For example, an N64 clone with the Expansion Pak's memory on
its board returns `["expansion_pak"]`.

A built-in unit fills its socket, so the console builds no socket there. A fresh console
therefore gets no default unit and no cover in that socket, and nothing else can be
seated there. On an N64 this means no Jumper Pak and no bay lid. `hardware_ids()`
counts the built-in unit, so the forced core options treat it as installed. On an N64
this pins the core to 8 MB. `ids()` leaves it out, because boot recipes and saves list
only seated units. When a saved room lists a unit for that socket, `set_aside_restored`
frees a unit of the built-in kind that can hold nothing (a pak; `RetroExpansion.can_hold_things`)
and sets any other unit down beside the console, a built-in kind with a bay, an accessory
mount or a socket included, so a game or lead in it is never freed with it. Things set down
in one restore stand side by side, each clear of the shell by its own half width. A saved
bay lid or port cover over a socket a built-in unit fills is set down beside the console the
same way (the N64 model builds its lid's slot only with the bay socket). Only the save
restore does this: `restore_expansion` outside a restore (a probe's or a MOUNT_ABOVE join)
refuses the unit and leaves it where it is.

`builtin_ids()` also drops an id whose socket the model does not have (`has_unit_socket`:
a TurboGrafx-16 model listing an EXT BUS unit), and returns a copy.

**Netplay:** each peer pins the core from its OWN copy of the model, so the host's
built-in ids go with the boot (`builtin_units` in `net_boot_spec`, left out when there are
none) and a peer whose console has different ones is refused with `net_boot_failure`
naming both lists. Without it, a peer missing the mod would boot an N64 with 4 MB against
the host's 8 MB.

Some units keep a feature on the unit object itself, and a built-in unit has no object.
A network adapter's RJ45 socket and a Backup RAM Cartridge's save file are two such
features, so a model that lists those units does not get them. The cases in
`expansion_tests builtin/` use an N64.


## Units on their own cord: MOUNT_LEAD (2026-12-08)

`ExpansionDefs.MOUNT_LEAD` is a unit that stands free and joins its console by a plug: the
C64's `c64_datasette` (`lead_connector` `cbm_cassette`, `media_kinds` `[tape]`, a lidded
tray) and `c1541` (`cbm_serial`, `[floppy525]`, a slot with a door lever, `swap_live`).
The unit builds no foot and no socket (`_build_connector`); `_build_lead` hangs a `UnitLead`
(`Scripts/Objects/cables/unit_lead.gd`, `CaptiveMainsCord`'s arrangement: the rope from
the shell's `CableAnchor` or a back-face `LeadExit`, a `UnitLeadPlug` of the connector,
reeled by `PlugTether`, pulled out by `MainsSync.release` when the unit is carried past
its reach). The console builds one `UnitLeadPort` per connector its units' rows name
(`SystemExpansions.build_lead_sockets`, `<Connector>LeadSocket`), placed by
`RetroSystemModel.configure_lead_socket` (default: across the back panel;
`place_lead_socket_at(socket, anchor)` for a model's anchor whose +Z is the way in). The
port's `snap_filter` takes only the plug of a unit for that console's system.

The seat is the join: `Port._announce` -> `UnitLead.on_plug_seating_changed` ->
`RetroExpansion.bind_to_host` / `unbind_from_host`, the calls a docked unit uses, without
the collision exception or `SeatedCollision` (the unit stands apart). `restore_expansion`
plugs the cord in. The console's `expansions` list leaves lead units out; the unit's entry
carries `unit_lead` ({position, rotation, device, port}, `UnitLead.save_record`), restored in
`_restore_expansion` and validated like `mains_cord`.

Boot: `c1541.gd`'s BOOT rows (`c64|c1541`, `c64|c64_datasette`, `c64|c1541|c64_datasette`)
list `host` (the cartridge in the C64's port), then `expansion_media:c1541`, then
`expansion_media:c64_datasette`, with no core pinned. A disk changed in a powered 1541 goes
through `SystemTray.request_disk_op` (`RetroSystem._swap_unit_media_live`, row
`swap_live`); with no disk control it waits for the next power-on and says so. The 1541's
`access_led` is 0, unverified against vice_x64sc. Tests: `expansion_tests lead/`.

**A cord that comes off at both ends (2026-12-16).** The serial-bus drives (`c1541`,
`c128_1541`, `c128_1571`, `c128_1581`, `vic20_1541`) and the A1000 keyboard
(`amiga1000_keyboard`) have no hardwired cord: Commodore's serial cable has a 6-pin DIN at
both ends and either of the drive's two sockets takes it; the A1000's coiled cord has a
4P4C at both ends. The row's **`lead_sockets`** names the shell's empties of the unit's OWN
sockets (`Serial1Anchor`/`Serial2Anchor`; the 1581's `SerialAnchor`/`InterfaceAnchor`; the
keyboard's `KeyboardJackAnchor`, turned by **`lead_socket_roll_deg`** 180 because its latch
slot is under the opening). `RetroExpansion._build_own_lead_sockets` puts a `UnitLeadPort`
(`own_cord`: it takes either end of THIS unit's cord and no other's) at each, named
`<empty less Anchor>LeadSocket`, and `UnitLead` grows a second plug, `unit_plug`; the rope
runs plug to plug (`CompositeCable._clamp_pair`'s tether: only a loose end is reeled; both
seated and pulled past the cord's length, the end not in the unit comes out). The unit is
JOINED while one end is in a console's socket that takes it and the other in one of its own
(`UnitLead._resolve_cable`, either end either way round), and parted, with the reason
logged, when either comes out. A new unit comes with its `unit_plug` in its first socket
(`seat_home`); `restore_expansion` seats it there too. Datasettes and the 1010 stay
hardwired (an empty `lead_sockets`). Mods need nothing: the drive and keyboard GLBs carry the
same empties, and a mod's `lead_plug_model` is worn at both ends (the unit end at its
transform's basis, origin on the mouth: the offset a mod gives is for the console's socket).
A `Shell` + `CordExit` from `imported-assets/connectors/` (`UnitLead.PLUG_GLBS`) replaces the
built plug when it ships. The stand-in bodies draw the DINs with `ConnectorShapes.din_socket`
(`UnitBody.serial_din`, 1.4 proud: the case has no hole) and move their serial empties to
the drawn mouths; the keyboard's empty is its jack's face, and the plug once drawn latched
in it is gone (the real plug seats there).
- **Saves**: `unit_lead` gains `unit_end` ({position, rotation, device, port}, the device
  usually the unit itself; validated). A room saved before has none: `UnitLead._apply_record`
  puts that end in the unit's first socket as it loads, and the next save writes it.
- **Netplay**: the cord is no object on the wire. `UnitLead.on_plug_seating_changed` calls
  `MainsSync.report(unit)`, so each end's seat goes out as EV_RCA_PLUG / EV_RCA_UNPLUG with
  `cable` the UNIT (`end` 0 the far plug, 1 `unit_plug`; `RetroExpansion.seating` /
  `net_seat_plug` / `net_release_plug`). The far plug of every lead unit is reported now
  (it was never sent before). A peer's seat moves a plug out of another socket first.
- **Daisy chain: not wired.** A drive's second socket takes its own cable's end (either
  socket works) and refuses another drive's, so drive 9 behind drive 8 waits: it needs a
  second lead unit on one host (BOOT rows, `unit_drive` slots, `Drive9Type`) and the cable
  walk through drives.
- Tests: `expansion_tests serial/`, `netplay_tests --only=serialcable`. Pictures:
  `DevTools/models/serial_cable_probe` (windowed; `--unit=`, `--no-mods`, `--before` the old
  hardwired cord via `UnitLead.probe_hardwired`, `--film`). A 1541 boots Frogger (.nib) on
  vice_x64sc through the cable; with the drive end out nothing joins and BASIC comes up
  (2026-12-16, a throwaway probe).

A cord between two UNITS (2026-12-14): the Disk System's RAM Adapter (`fds_ram_adapter`,
MOUNT_CARTRIDGE in the Famicom's slot) has its cord drawn to the drive's back. Its row names
`lead_to: "fds"`, `lead_connector: "fds_ram"` and `lead_length` 0.8 (an estimate); the `fds`
row names `lead_socket: "fds_ram"`. `_build_lead` gives a non-lead unit with a `lead_to` the
same `UnitLead` (`_build_cord_to_unit`, from `CableAnchor`), and `_build_lead_socket` builds
a `UnitLeadPort` (`FdsRamLeadSocket`) on the drive at its shell's `lead_socket_anchor`
(default `RamAdapterAnchor`, whose +Z is the way in, so the port is it turned R_y(180)),
else in the middle of the box's back face. `UnitLeadPort._takes_plug` on a unit takes the
plug of a unit whose `lead_to` is that unit's id. The cord BINDS NOTHING
(`UnitLead.binds_host` is MOUNT_LEAD only): the console's stack is still what makes the
Disk System. `ExpansionCatalog.lead_connector_of` stays MOUNT_LEAD-only, so no console grows a
socket for it (`cord_connector_of` is any unit's cord). `xenu.ramadapter` 0.1.1 puts the
model's plug on it (`lead_plug_model`). Saved as `unit_lead` like a MOUNT_LEAD unit's, the
device being the drive. Tests: `expansion_tests ramadapter/`.

The Commodore 128 (2026-12-12) has four lead units of its own (a unit row has one host):
`c128_1571` (`cbm_serial`, `[floppy525]`, built body `c1571`, a turn lever, `DriveLED`,
cord from `Serial1Anchor`), `c128_1581` (`cbm_serial`, `[floppy]`: the game's 3.5-inch
kind, a .d81; built body `c1581`, no lever, its `EjectButton` under `EjectPivot` pressed
`eject_travel` 2 mm), `c128_1541` (the 64's drive and body) and `c128_datasette` (the
64's). `c128_1571.gd` holds the BOOT rows for every combination: `host`, then whichever
drive is on the cord, then `expansion_media:c128_datasette`. No drive-type option is set:
vice_x128 has none, and sets `Drive8Type` from each image it attaches
(`autodetect_drivetype`: a .d71 is a 1571, a .d81 a 1581, a .g64 a 1541-II, a .d64 the
machine's default, the 1571 on x128). The 1581's own brick is not drawn (no PowerProfiles
row: the unit runs without power). Tests: `expansion_tests lead/` and `body/`,
`c128_flat_tests`.

The 64's software on the C128 (2026-12-12). A unit row may name `also_media`: other
systems' media its bay takes as its own (`RetroExpansion._accepts_media`). The four C128
units carry `"also_media": ["c64"]`, and `RetroSystem._MEDIA_COMPAT` lets the C128's own
cartridge slot take the 64's carts. (`passes` is not used for this, because it would let a
64 unit nest in a C128 one.) The core is still the host's, so a 64 title runs on
vice_x128. `ForcedCoreOptions.vice_go64` sets `vice_c128_go64` to `enabled` when the game
medium is a `c64` one (C64 mode at power on) and to `disabled` otherwise.

40/80 DISPLAY (2026-12-14) is a locking cap whose position is the truth: it sends no key.
`ForcedCoreOptions.vice_c128_video` sets `vice_c128_video_output` to `VDC` (80 columns)
when the cap is down (`RetroSystem.c128_display_80`, asking the model's
`display_80_down`) and to `VICII` when it is up or when go64 is in force (a C64 medium). A
press while the machine runs flips the cap and calls `RetroSystem.refresh_vice_c128_video`,
which sets the option on the running core (vice_x128 applies it at once); off, a press only
moves the cap, and power-off leaves it where it is (CAPS LOCK still pops up). The model's
state is not saved with the room, so the cap (like SHIFT LOCK) starts up after a load. An
F7 from a physical keyboard still reaches the core and switches the output without moving
the cap. xenu.c128's model does the same on a build with `refresh_vice_c128_video`, and
taps F7 on an older one. Tests: `c128_flat_tests keys/`, `registry/`, `system/`.

RomM name-tag routing. `RommPlatforms.NAME_TAG_ROUTES` sends a platform's files to
another systemid by a tag in the file name: on a `c64` platform, any name containing
"(C128" belongs to `commodore_c128` (case-blind). When a server has no c128 platform of
its own, `collapse_by_systemid` gives `commodore_c128` a copy of the c64 platform marked
`routed_from: "c64"`. Each sync then keeps only the files that `belongs_in` its page
(`RommCatalog.drop_unbelonging`): tagged files leave the 64's page, and the C128's routed
page keeps only those. On a system with an EXTENSIONS row, a file whose extension isn't in
that row is dropped too (zip/7z/m3u archives are kept), which is how the VIC-20's .ue1/.ud7
ROM chips stay off every page. A server that has a real `c128` platform maps it by slug,
with no route. Tests: `c128_flat_tests library/` and `c64/`.

## A unit's finishes are VARIANTS of its row (2026-12-14)

An expansion row may list `variants` (`[{id, label, color[, shell_albedo][, shell_paint]}]`, the first the
unit as it comes), offered when the row is held on its card (`SpawnCatalog._unit_item`) and
spawned as `as:<variant>:expansion:<id>`; the unit keeps it as `model_variant` (saved, as a
console's). A variant's `shell_albedo` (a color map) or `shell_paint` (`{material name: Color}`, every level of the
shell) is laid on the GAME's shell (`ExpansionCatalog.shell_albedo_for`, `shell_paint_for`); a mod's shell paints its own. The 64DD's development unit (the lip round its slot blue, Rerez's
2021 photographs of a new-in-box kit) is the `nintendo_64dd` row's `dev` variant; its old row
`nintendo_64dd_dev` stays for saved rooms, `unlisted` (on no card). xenu.n64dd 0.2.0 dresses
both and paints `DD_Fascia` blue. `expansion_tests disk/`.

## The Amiga 500 and 1000 and their units (2026-12-14)

systemid `amiga` (unchanged; PUAE, `puae`/`puae2021`; **`puae` is RetroXR's build**,
`CoreSources` RetroXR/libretro-uae at `retroxr-puae-libretro-v1`, its `AGENTS.md` the notes;
`puae2021` stays the buildbot's). Three primitives, each a
`RetroSystemModel` built in code from RetroXR-models' measured anchors (commit 99a527715):
`amiga500_wedge` (`RetroSystemModelAmiga500`, the default) and `amiga1000_desktop`
(`RetroSystemModelAmiga1000`), and since 2026-12-27 `amiga1200_wedge`
(`RetroSystemModelAmiga1200`, "The Amiga 1200" below). All rows `yields`; the ids are persisted. The Amiga was a
`_SHARED_TOWER_PLATFORMS` tower machine before: `RETIRED_ON` keeps `pc_tower` loadable for
it. A mod row may say which stand-in it `replaces` (`SystemModelRegistry`): `xenu.amiga500`
naming `amiga500_wedge` leaves the A1000 offered; a mod row with no `replaces` hides every
yielding row of its platform, as before (`mod_tests registry/`).

**Emulated machine.** `ForcedCoreOptions.puae_machine` pins `puae_model`: the A500 is
`A500OG` (Kickstart 1.3, 512K chip) bare and `A500` with the A501 in its trapdoor
(`puae_bogomem_size` 2 = 0.5M slow RAM; read at load, so seating it asks for a power
cycle). **PUAE has no A1000 preset**: the A1000 runs as `A500OG` (same OCS chipset and
512K; no WCS/Kickstart-disk boot), which is a stand-in, not the machine. `puae_floppy_multidrive`
is `enabled` only while a 1010 is on DISK DRIVE. `puae_floppy_multidrive_dc` is pinned
`drive per index` always (the fork's option; nothing without a multidrive list, ignored by the
stock core): entry N of the list is DFN:, `replace_image_index(N, path)` changes that drive
alone and an empty path empties it. Whether the RUNNING core is the fork is
`ForcedCoreOptions.per_drive_disk_control`, read off the definitions options_ready reported
(`RetroSystem.core_swaps_per_drive`), never off the core's name. BiosBoot row `puae/amiga` (`kick34005.A500`
or `amiga-os-130.rom`, no-content start) is MEASURED (2026-12-15): Kickstart 1.3's insert-disk
screen on both models. It carries **`machine_firmware`**: PUAE's .info also marks the A1200's
Kickstart 3.1 and the CD32's two ROMs required, so `BiosBoot.missing_required(core, systemid)`
asks this machine for its `boot_rom` group alone. Without it the power button refused every
Amiga for want of `kick40068.A1200`. `puae2021` has no row, so it still asks for all three.

**Ports.** The joystick map is PUAE's (libretro port 0 is Amiga port 2, the joystick port),
so `joypad_libretro_port` gives socket 0 -> 1, socket 1 -> 0; a mouse is read from libretro
port N = UAE mouse N (`mouse_libretro_port`), and a mouse in CONTROL PORT 2 pins
`puae_physicalmouse` `double` (`RetroSystem.refresh_amiga_mouse_option`). The tank mouse
(`AmigaMouse`, editions `amiga500` and `amiga1000`) is a C1351 subclass on DE-9.

**Connectors drawn (2026-12-16).** Every socket on the Amiga 500, Amiga 1000, C128, C64 and
VIC-20 primitives, and the plug on every Commodore lead unit, is built by `ConnectorShapes`
(`Scripts/Objects/cables/connector_shapes.gd`) at RetroXR-models' shared builders' sizes:
`common/dsub.py` (the D outline, the shells, the Amiga's own DB-23), `amiga_ports.py`
(flanges, standoffs, pin shells, the phono jack, the 4P4C jack), `square_din.py`, `din.py`.
A model draws a socket through `_connector_sink(builders, frame, roles)` (one draw per colour,
shared with its details) in `_rear_frame` / `_right_frame`, the socket's mouth on its anchor.
- **A socket whose mouth is at or behind the case's face needs a hole cut**, or the face hides
  its insert: the rear windows are notches in the side profile (`_window_slabs`, the A500's
  `PORT_WINDOWS`, the A1000's `REAR_WINDOWS`); a hole INSIDE a profile (the C128's band, the
  A1000's and the 64's right side) goes through `_prism_holed` / `_cut_holes`, which cuts in
  strips so every hole is a notch. Geometry2D's clip returns an inner hole as a second outline,
  which a prism then draws SOLID (that is how the first try filled every side hole).
- A window's floor must lie BEHIND every insert and hole in it: the A1000's phono and TV MOD
  counterbores are cut 3.5 / 4.0 deep here (the model's 2 / 1.5), the A500's POWER 5; a pocket
  socket whose anchor lies behind its pocket's wall (the VIC-20's DINs, 0.4) is drawn 0.8 out
  of the wall (`_pocket_din`).
- Lead plugs (`UnitLead._size_plug`): `ConnectorShapes.plug_mesh(connector)` for
  `amiga_disk_plug`, `cbm_serial`, `cbm_cassette`, `amiga1000_keyboard_plug`, built once and
  shared; the collider is the box round the plug's body (it was 22 x 14 x 30 for the DB-23's
  50 mm flange) and the cord leaves the plug's own CordExit. A mod's `lead_plug_model` still
  hides PlugTip. The tank mice wear `ConnectorShapes.amiga_mouse_plug(edition)` (mouse-plug's
  a500 straight ribbed hood, a1000 right-angle block, its cord leaving down and 32 degrees out).
- RETURN on both Amiga keyboards is one inverted-L cap (`AmigaKeycaps._l_cap`, keycaps.py's
  inset orthogonal outline, inner corner filleted), its legend on the upper limb.
- `amiga_probe` / `c128_flat_probe` take close-ups of every panel bare and with its plugs in
  (`*_close_*.png`; the C128 probe also stands a bare 64 and VIC-20) and `-- --orbit` films
  each panel.

**Units.**
- `amiga_1010` (MOUNT_LEAD, `amiga_disk_plug`, DB-23 into DISK DRIVE, 1.0 m): DF1. Its BOOT
  row sets `drive_list`: `ExpansionLaunch.write_drive_list` writes `user://drive_lists/<stem> (MD).m3u`
  (DF0 the computer's disk, DF1 the 1010's); PUAE puts each "(MD)" entry in its own drive.
  **On the fork a disk put into or taken out of a powered 1010 reaches the game live**: the
  row's `drive_index` 1 sends `ReplaceDiskImage(1, path)` ALONE, `""` for disk out
  (`RetroSystem._swap_drive_unit_live` -> `SystemTray.request_drive_swap`). Never
  `SetDiskEjectState` (it acts on the SELECTED image, DF0:) nor `AttachUnitImage` (it appends
  image 2 = DF2:). Only when the run booted the computer's own disk as image 0
  (`ExpansionLaunch.own_disk_first`; a 1010 disk that booted alone is DF0: to the core). In a
  session it is an EV_DISK_OP swap carrying its index (an empty md5 = disk out; each peer finds
  its copy in its own 1010 first, `net_resolve_drive_disk`), and libretro-godot's
  `Wrapper::ApplyScheduledDiscOps` skips the tray calls for an index that is not the selected
  one (they bounced DF0:). Lockstep only, as every disc swap. **On the stock core** a 1010 disk
  waits for the next power-on (its disk control is DF0's), and so does a different disk put
  into the computer's OWN drive while the core runs from a list (`ExpansionLaunch.drive_list_swap`,
  `SystemTray.hot_swap_in`): stock PUAE's `replace_image_index` empties every drive and, on a
  two-drive list, crashed the whole process (measured 2026-12-15, `amiga_core_probe --leg=swap`).
  EJECT alone is safe and leaves DF1 alone; the same disk put back only shuts the drive
  (`"close"`); any other disk leaves DF0 empty to the core (`"wait"`) until the next power-on
  writes a new list. **The fork lifts that guard**: there the replace call changes DF0: alone,
  so the swap is live and DF1: keeps its disk. A machine with no 1010 swaps live on either.
  `access_led` 4 is PUAE's DF1 LED. Its pass-through socket is drawn, not wired.
- `amiga_a501` (MOUNT_ABOVE, socket `amiga_trapdoor` = `AmigaTrapdoorSocket`): seats lid
  down under the case; a fresh A500 has the trapdoor cover on (`PortCover`). **The cover goes
  back on OVER the card** (row `under_cover`, 2026-12-16), as Commodore's does: the cover slot
  stays open with the A501 in (`RetroSystemModel._gate_port_cover`), and with the cover on the
  socket is shut, so the card stays in until the cover is off. Every other covered unit socket
  is as before (the unit is where the cover went: the GameCube's BBA). **The desktop ray takes a
  seated unit through its console's boxes from the bay's open side** (`InteractionResolver`
  `_unit_in`, `UNIT_DEPTH` 20 mm, a zone in `ExpansionPort.GROUP`, the ray against the zone's +Y):
  the A501 lies 4 mm inside the A500's grab and pointer boxes, and the pointer gave the computer,
  never the card. Through the case from the other side it stays the computer. `amiga_tests
  trapdoor/`; `DevTools/room/a501_trapdoor_probe` (windowed; the computer turned over, the
  stand-in and `xenu.amiga500` when installed, or `--no-mods --mods=<zip>`; it also films the bay
  empty and its header close, and measures the card against the cover).
  **The stand-in's bay is a pocket in its underside** (`RetroSystemModelAmiga500._bay_slabs` cuts
  the case, `_build_bay` draws the rest; both are overridden by a pack's model, so none of it
  shows under `xenu.amiga500`): the cover's seat 2.05 deep, ledges 1 mm along the front and back
  and 2 mm at the outer end, the ceiling 19.5 up under a METAL shield sheet with two screws past
  the card's end, the latch's catch, and the 2 x 28 header at A501Seat
  (`ConnectorShapes.pin_header`). Before it the bay was a painted rectangle in a solid case and
  the seated card was invisible inside it. The stand-in's cover is the case's plastic once
  seated (the plain block is gray) and 0.4 in from its seat (the seam). **`A501_FOOT` is 19.3 up,
  not 18.5**: the card is 14.2 thick and the cover's inside face is 5.0 up, so its lid stood 0.7
  into the cover put back over it (both on the stand-in and the pack, which places the card off
  the same constant); it clears it by 0.1 now. The pack's own bay is 16 deep (14 between cover
  and shield, for a 14.2 card), so there the card's tray stands 0.3 into its shield, out of
  sight: the models repo's bay wants 16.5. There is no RAM card for the A1000's front slot
  yet (its 256K card; PUAE runs it as a 512K A500 regardless).
- `amiga_a520` (MOUNT_ABOVE, socket `amiga_rgb`): its composite VIDEO OUT is a `dock_av`
  socket with **`dock_av_adds`**: an output ADDED to the computer's, not one that supersedes its
  own (`ExpansionDockAv.adds`). RF OUT, AUDIO IN and the channel switch are drawn only.
- `amiga1000_keyboard` (MOUNT_LEAD, `amiga1000_keyboard_plug`, 4P4C into KYBD, 1.2 m drawn
  straight): its keys are a **`UnitKeyboard`** built from the row's `keyboard` ("amiga1000"):
  a `VRButton` on each `Key_<n>` cap under `Key_<n>Pivot`, sending through the host's
  `_core_key` only while it is plugged in and the computer is ON (released at power-off), CAPS
  LOCK's lamp from the core's word.
  Its body and pointer boxes are a strip per key row, just under the caps (`_step_case`): one box
  to the back row's height hid every front key from the desktop pointer.

- `amiga_vga_adapter` (MOUNT_ABOVE, socket `amiga_rgb`, 2026-12-27): Commodore's 390682-01, the
  DB-23 to HD-15 adapter. Its VGA OUT is a `dock_av` socket that ADDS an output, as the A520's
  composite does; the row's `vga_plug` scene (`vga_dock_port.tscn`, `DockVgaPort`) makes it a VGA
  socket. **`foot_at`** (new row field, `ExpansionCatalog.foot_at_of`): where the unit's own seat
  point is, for a unit whose connector is not at the middle of its foot.

**The Amiga 1200** (`amiga1200_wedge`, 2026-12-27; RetroXR-models `commodore/amiga1200/console`).
Every key presses, the drive is DF0:, and its supply is `amiga1200_power_supply` (391029, the A500's
square DIN). It is `A1200OG` to PUAE (`ForcedCoreOptions.puae_machine`, id `a1200`), and it boots
Kickstart 3.1, not 1.3: BiosBoot has a row of its own, `puae/amiga:a1200` (`kick40068.A1200`),
chosen by `BiosBoot.machine_row_id` from `RetroSystem._bios_id`. The trapdoor and the PCMCIA slot
are drawn; nothing plugs into either yet. MEASURED 2026-12-27 on the real core
(`amiga_core_probe --model=a1200`): `nodisk` (3.1's purple insert-disk screen, its field 0.92 of the
picture) and `keyboard` (CTRL + both Amiga keys reset it). A disk game on it is OWED, and so are
the headset and the Quest.

The A500 draws its supply (`amiga500_power_supply`, 312503-01, square DIN with round pins)
and the A1000 a C14 (power.md). `amiga_tests` holds all of it; `expansion_tests lead/ body/`,
`bay_tests floppy/`, `power_tests amiga/`, `system_tests table/`. How they look is
`DevTools/models/amiga_probe` (windowed). The headset and the Quest are OWED.

**On the real core** (`DevTools/cores/amiga_core_probe`, windowed, one leg a process, each
with a `--control` leg that must fail; 2026-12-15, PUAE 5.3.1 f239f06, Kickstart 1.3 rev 34.5,
capsimg from the system dir, the owner's RomM .ipf disks): `nodisk` (the insert-disk screen;
control: no Kickstart, refused), `turrican` (Turrican's title on a 1084S by CABLE 1084, its
music on the buses at about -9 dB; control: no disk, silent), `keyboard` (CTRL + both Amiga
keys on the A500's caps and on the A1000's keyboard unit reset the machine: the screen leaves
the hand and the POWER lamp, core LED 0, blinks), `mouse` (the tank mouse in CONTROL PORT 1
moves Lemmings' pointer; control: unplugged), `joystick` (the card's Primitive Controller, or
`--pad=atari_2600_cx40`, in CONTROL PORT 2 starts and runs Turrican; control: CONTROL PORT 1,
whose FIRE still starts the title but whose stick moves nothing), `lemmings` (disk 2 in a
cabled 1010: DF1's lamp, core LED 4, lights and the menu comes up; control: no 1010, "Please
insert the Lemmings disk 2 into any drive"), `a501` (the savestate's BRAM chunk is 512K;
control: none), `swap` (above; `--same` puts the first disk back), `swap1010` (Lemmings disk 1
in DF0 and Turrican in the 1010, then the 1010's EJECT and disk 2 pushed in at 15 s). `--expect=fork|stock`
asserts which PUAE ran and `--leg=install` fetches the core through `CoreDownloadManager` as the
Cores tab does. **On RetroXR's build (`retroxr-puae-libretro-v1`, 2026-12-15)**: `swap1010` empties
DF1 alone on the eject, has disk 2 in DF1 with DF0 untouched, lights DF1's lamp and reaches the menu
with no power cycle; `swap` puts Speedball 2 into DF0 live, DF1 keeping disk 2. **Controls, the stock
core**: `swap1010` leaves Turrican in DF1 and Lemmings asks for disk 2; `swap` guards (DF0 empty
until a power cycle, then Speedball 2 and disk 2). Probe runs want
`--disable-vsync`: with the display asleep a windowed run is held to 4 fps. Lemmings' menu is
~130 s after power-on, Turrican's title ~35 s. Seen of PUAE: the core LEDs are 0 power, 1 and 3
DF0, 4 DF1; a bare A500's savestate carries a DSK1 chunk (an empty DF1) with the multidrive
option off.
## The Apple IIe and its Disk II drives (2026-12-22)

- `apple2e_primitive` (`RetroSystemModelApple2e`, on the C64 wedge) is the Apple II's only
  shipped model (`yields`; the PC tower is retired for it). It takes NO medium of its own:
  `accepted_media_kinds()` is `["none"]` (an EMPTY list takes everything).
- `apple2_disk2` and `apple2_disk2_second` are drives 1 and 2 of its one Disk II card: the same
  body (`DiskIIBody`), each with a connector of its own (`apple2_disk_1`, `apple2_disk_2`) for
  the two openings in the computer's back. No supply: they run off the computer.
- AppleWin's disk control moves ONE drive, drive 1. So drive 1 is `swap_live` and drive 2 waits
  for the next power-on; both filled boot as a `(MD)` drive list, whose second image AppleWin
  puts in its DRIVE_2. Never `unit_drive` here: `AttachUnitImage` is VICE's bus units.
- The body draws its door OPEN; `lever_closed_deg` 90 with `lever_closed_move` 10.8 mm shuts it.
  A shell that draws it shut sets `lever_drawn_shut`: its open pose is the drawn one less that turn and move.
- **Sound**: the machine has a picture jack and no sound jack. `audio_gate()` keeps it from being
  silenced as a console with no audio cord is, and `audio_speaker_positions()` plays it from its
  own speaker.
- Its game port is `apple2_controller` (a DE-9 like the Atari's, wired for analog paddles).
- RESET is RETROK_END, AppleWin's reset key. Tests: `apple2e_tests`; pictures: `apple2e_probe`.

## The ZX81 and the ZX Spectrum (2026-12-23)

- `zx81_primitive` (`RetroSystemModelZx81`) and `zxspectrum_primitive` (`RetroSystemModelZxSpectrum`)
  are their platforms' only shipped models (`yields`; the PC tower is retired for both). Both are
  `RetroSystemModelSinclair` on the C64 wedge: a lofted case, forty keys, and the sizes and sockets
  of the models repo's `sinclair/` items. Neither takes a medium of its own (`["none"]`).
- **POWER is the name on the case.** Neither machine had a switch (the plug was the switch), so the
  raised name badge is the POWER button's cap. No RESET, no power light.
- **Sound**: the ZX81 has none (it plays silence from its own case). The Spectrum's beeper plays
  from the case, whatever the television gets: `audio_gate()`, as the IIe's.
- **Ports that come with a unit**: `on_units_changed(ids)` on the model says its controller sockets
  came or went, and `RetroSystem._update_unit_ports` builds the zones again and lets go of a plug in
  one that went. The Spectrum has none until the Interface 2 (`zx_interface2`) is on its edge.
- **A pad is what its SOCKET is**: `port_device_names(socket)`. Fuse gives a plain RetroPad on a port
  no keys at all; a pad in the Interface 2 is announced as "Sinclair 1 Joystick" (keys 6 to 0) or
  "Sinclair 2 Joystick" (1 to 5), by name from the core's own list. A peripheral with names of its own keeps them.
- **`.rom` is a cartridge.** Fuse's libretro port opens no bare ROM, but its .szx snapshot has an
  Interface 2 block, so `ZxCartridge` writes a power-on 48K snapshot around the ROM into
  `user://zx_cartridges/` at launch and hands over that. No core lists `rom`, so
  `CoreInfoDatabase.GAME_EXTENSIONS` adds it to the platform's library.
- **Everything else is a cassette** (`MediaForm.EXTENSIONS`, `DEFAULT_KINDS`), snapshots and other
  machines' disk images included: the recorder is the one thing a 48K Spectrum loads them from here.
- `zxspectrum_recorder` and `zx81_recorder` are one body (`cassette_recorder`) on two hosts, its
  plug (`zx_ear`) in EAR. The Spectrum's is `swap_live` (Fuse has disk control); 81 has none, so its
  tape is read at power-on. `81` also refuses the null game: with no tape it gets a 0-byte `.p`.
- `zx81_ram_pack` is worn only: 81 always gives the machine 16K. It has no `BOOT` row, which a stack's
  key leaves out.
- The Interface 2's slot door is its `lever_node`: up while a cartridge is in. `_find_lever` looks for
  one on every unit; before, only a unit on a lead had its door found.
- **Typing goes to the port the core reads** (`SystemPorts.KEYBOARD_PORTS`). Fuse polls the keyboard
  on its third port and 81 on its second, and keys sent to port 0 did nothing. OWED: netplay's key
  schedule still sets them on port 0 (`WrapperNetplay.cpp`), so typing in a shared Sinclair does nothing.
- **SYMBOL SHIFT is left Ctrl** to Fuse: both of a PC's shift keys are CAPS SHIFT.
- **A save restores a machine with units first** (`ScenePersistence._wiring_order`): a pad spawned
  before its Spectrum was refused, the Interface 2's ports not being there yet.
- `ZxCartridge` hands over a real path: the core's loader does not know `user://`.
- **Not here, for the core's sake**: the ZX Printer, Interface 1, and the Microdrive with its
  cartridges. Neither core gives a frontend a way to use them. The models repo has all four.
- Tests: `sinclair_tests`; pictures: `DevTools/models/sinclair_probe`; on the real cores:
  `DevTools/cores/sinclair_probe`, which runs `--headless` (both cores draw in software). All seven
  legs passed 2026-12-23 on cores built from source, with tapes and a ROM written for the test. A
  headset and a commercial tape are OWED.

## The Atari 800XL and 520ST (2026-12-24)

- `atari800xl_primitive` (`RetroSystemModelAtari800XL`) and `atari520st_primitive`
  (`RetroSystemModelAtari520ST`) are their platforms' only shipped models (`yields`; the PC tower is
  retired for both). They share `RetroSystemModelAtariWedge`, on the C64 wedge: a drawn-out side
  profile, 62 and 94 keys in a table, a rocker POWER on the back, two DE-9s in the right end. Sizes and
  sockets are those of the models repo's `atari/800xl` and `atari/520st`.
- **What the core reads for a key is the model's to say**: `core_key_code(retrok, down)`, asked by
  `RetroSystem._core_key`. atari800 reads both SHIFTs as the right one and some keys by the character
  they type; hatari has no minus on its row. The model keeps what it sent for each key held, and lets
  that go. The console keys are atari800's F2 (OPTION), F3 (SELECT), F4 (START), F5 (RESET, the warm
  start), F6 (HELP), so a physical keyboard has them too.
- **SHIFT or CONTROL held on atari800 came out inverted from then on, before libretro-godot
  c52f581.** The core toggles SHIFT on each edge it sees, and its `retro_get_system_av_info` forgets
  which keys were down; `Wrapper::RefreshCoreDebug` called that once a second for the Debug tab, and
  now reads `m_system_av_info`. An extension library built before that commit still has the fault.
- **SIO is a daisy chain** (`lead_chain`): the 1050 (`atari_1050`) and the 1010 (`atari_1010`) each
  have two sockets and a cable loose at both ends, and `UnitLead.resolve_chain` joins every unit that
  reaches a computer through however many cables. Pulling one parts all past it.
- **The core has one drive** (`one_drive`): its disk control holds a disk in D1: or a cassette, never
  both. The machine starts the cartridge, else the disk, else the tape; a medium put in while it runs
  takes the drive over. A second 1050's disk is used only where the first is empty.
- **atari800's own reset opens the file it was started with**, so a disk changed while it runs starts
  by POWER off and on, or by the OS's cold start (`X=USR(58487)` in BASIC); DOS and a game that asks
  for its second disk just read it. The 800XL shows no RESET button of the game's: its RESET is a key.
- **A cassette loads at its real 600 baud** (`ForcedCoreOptions.atari800_sio`): with the core's fast
  SIO the ROM it brings stops on a tape. A disk keeps the fast one.
- **Paddles** (the 2600's CX30): the core turns the pot itself while the axis is off its middle, so
  `PADDLE_RATE` sends a direction and turns the knob at the core's rate. `paddle_active` is on only
  while a pair is in, and sticks do nothing then. The second paddle's trigger is read as the third's
  (the core's wiring).
- Media by extension (`MediaForm`): `.car .rom .bin` cartridges, `.cas` cassettes, `.atr .xfd .dcm
  .atx .xex .com` 5.25-inch disks. The ST's are all 3.5-inch, for the SF354 (`atari_sf354`), drive A
  on the Floppy Disk socket; the plain 520ST has none of its own.
- **The ST's ports**: 0 takes the STM1 mouse (`AtariStMouse`) or a stick, 1 a stick. hatari numbers
  them the other way round (`joypad_libretro_port`), reads one mouse, on libretro port 0
  (`mouse_libretro_port`), and a stick in port 0 only when told (`hatari_joystick_port0`).
- **Its monitors** are av-suite.md's; **its operating system** is bios-boot.md's.
- **Drawn and not wired**: the 800XL's parallel bus, SWITCH BOX and channel switch; the ST's MIDI,
  Printer, Modem, Hard Disk and cartridge port; the SF354's OUT (hatari's core cannot be given a disk
  in drive B alone). No unit's busy lamp follows the core: neither uses the LED interface.
- Tests: `atari_computer_tests`; pictures: `DevTools/models/atari_computer_probe`; on the real cores:
  `DevTools/cores/atari_computer_probe` (`--headless`), with programs `DevTools/cores/atari_test_media.py`
  writes. Its legs passed 2026-12-24 on cores built from source. That `tos.img` is a test program:
  a real TOS or EmuTOS, a commercial disk, tape or cartridge, a headset and a Quest are OWED.

## The MSX: the Sony Hit Bit HB-75P (2026-12-25)

- `sony_hb75p_primitive` (`RetroSystemModelSonyHb75p`, on the Atari wedge) is the MSX's only shipped
  model (`yields`; the PC tower is retired for it). 74 keys and RESET, POWER a latching key, a captive
  mains lead (`PowerProfiles` `inlet: "cord"`). Sizes and sockets are the models repo's `sony/msx`.
- **`MsxMachine` decides every power-on** (bios-boot.md): which machine profile, what the content is,
  what goes in the second slot, or a refusal. `ExpansionLaunch.msx_facts()` gives it what is where.
- **Two cartridge slots.** The top one is the machine's own; the back one is `Slot2Catalog`'s "msx" row
  (`needs_model`, `stops_machine`: the program may run from either). The second game goes in by the
  option `bluemsx_additional_cart`, an absolute path read at load, 255 bytes at most (the core copies it
  unchecked). With one cartridge, in either slot, that one is the content.
- **The HBD-50 is two units**: `sony_hbd50_interface`, a cartridge that goes in slot 2 alone
  (`cart_slot_units`), and `sony_hbd50`, the box its cord ends in (`joined_by`). The box's host is the
  interface's. Its disk is changed while it runs by `AttachUnitImage`, only when the run began with a
  drive (`msx_disks_live`: the core gives a run without disk content no disk control).
- **An empty drive is a list naming a disk that is not there** (`no_disc_in_drive.m3u`): the extension
  refuses content that does not exist, and the core keeps its disk control for a list. BASIC reads it as
  "not ready", and a disk put in later is read.
- `sony_sdc500` is the recorder, on `msx_tape`. The cassette is the core's content, so only one of disk
  and tape goes in: **the disk wins, and a notice says so**. With both slots full the cartridges win.
  A program on tape is loaded by hand (`RUN"CAS:"`, `BLOAD"CAS:",R`); the notice says that too.
- **SELECT and STOP are keys here, and a pad's SELECT is not sent** (`RetroSystem.filter_port_input`):
  a RetroPad's SELECT opens blueMSX's own on-screen keyboard. The JS-55 (`SonyJs55`) has a stick and two
  triggers and sends nothing else.
- **`MsxCoreLimits` is the one place for what the core as shipped does not do**: read a mouse, know the
  CODE key, light CAPS or the drive's IN USE. The MOS-1 (`MsxMouse`) plugs in and moves; a port with one
  says so on the machine's notice card. A core build that lists a mouse device on a port is given it with
  nothing changed here; CODE and the lamps are a constant each.
- blueMSX is ColecoVision's, SG-1000's and the Spectravideo's core too and saves options per core:
  `ForcedCoreOptions.bluemsx_machine` pins the machine type both ways, so an MSX's profile never stays.
- Which MSX a game is for: `.mx1`/`.mx2`, a tag or folder in its name, the core's own database, else MSX2.
  The machine's options panel has By Game / MSX / MSX2 (`RetroSystem.msx_generation`, saved).
- **Drawn and not wired**: RF, PRINTER, the earth screw, the monitor's BNC and DIGITAL.
- Tests: `msx_tests`; pictures: `DevTools/models/msx_model_probe`; on the real core:
  `DevTools/cores/msx_probe`, with `DevTools/cores/msx_test_media.py`'s own cartridges, disks and tape
  and C-BIOS. All its legs passed 2026-12-25. C-BIOS has no BASIC and no disk ROM, so a real HB-75P BIOS,
  Disk BASIC, a commercial game, a headset, a Quest and netplay are OWED (units are not synced to peers).

## The Amstrad CPC 464 (2026-12-26)

- `amstrad_cpc464_primitive` (`RetroSystemModelAmstradCpc464`, on the Atari wedge) is the CPC's only
  shipped model (`yields`; the PC tower is retired for it). 74 keys; the cassette deck is the machine's
  own slot, under a lid STOP/EJECT opens and a hand shuts; VOLUME is its loudspeaker's own, which a set
  leaves alone (`RetroSystemModel.sets_own_volume`). Sizes and sockets are the models repo's `amstrad/cpc`.
- **It has no supply.** Its 5 V comes up the monitor's lead while the monitor is plugged in and on
  (av-suite.md). Switching the monitor off switches the computer off; POWER stays at ON, and the machine
  comes back with the monitor.
- **`CpcMachine` decides every power-on.** cap32's own "464DDI" is a 6128, and a plain 464 with a disc
  has no AMSDOS. So a machine with the disc interface **starts as a 6128 with a disc in it and is made a
  464 once the core is up** (`ExpansionLaunch.settle_cpc`), which keeps AMSDOS. With the drive empty the
  disc is a blank one of ours, taken out at once: BASIC says "Drive A: disc missing".
- **Discs and tapes are changed while it runs** by `AttachUnitImage`, each in its own slot of the core's
  one list (`sync_cpc`). The list holds 20 and does not check: `CpcMachine.MAX_IMAGES` stops at 18.
- **The core types for what goes in**: `|TAPE` and `RUN"` for every cassette, at any time; a disc's
  program only at the start. With a disc and a cassette at the start **the disc goes first and a notice
  says so**; the cassette taken out and put back is loaded. Tapes load at the real speed.
- **The DDI-1 is two units**: `amstrad_ddi1_interface`, on the FLOPPY DISC edge (`cpc_floppy_edge`), and
  `amstrad_ddi1`, the drive its ribbon ends in, on its own mains cord. `lead_ribbon` draws a cord flat.
- **The 3-inch disc is a medium of its own** (`MediaForm.KIND_FLOPPY_3`, `CompactFloppyShell`): .dsk,
  .m3u, an archive and a .sna snapshot. No 3.5-inch drive takes it. A .cpr is the Plus machines'
  cartridge and has nowhere to go here. The .zip, .tap and .voc the core declares it does not open
  (`RomCompat._UNREAD`): archives are unpacked first.
- **One JOYSTICK port, two players**: the second joystick plugs into the JY-2's base (`AmsoftJy2`) and is
  port 2. The core is told `joystick_port1`/`2`; on "auto" both pads are the first. Thumb is fire 1, the
  one most games read; which of the real stick's two is which was not found.
- Never sent: F9, F10, HOME, END, PAGE UP, PAGE DOWN, INSERT. They open menus of the core's own, and it
  then takes no more keys or pads.
- **Drawn and not wired**: PRINTER, the stereo jack, the drive's power switch and its lamp (the core
  reports none); REC, REW, F.F and PAUSE only move.
- Tests: `cpc_tests`; on the real core `DevTools/cores/cpc_probe`, one leg a run, with
  `DevTools/cores/cpc_test_media.py`'s own discs and tapes. All seven legs passed 2026-12-26. A commercial
  game, a headset, a Quest and netplay are OWED (cap32 is not in the netplay cores' list).

## The NEC PC-9801RX2 (2026-12-27)

- `pc9801rx2_desktop` (`RetroSystemModelPc9801Rx2`) is the PC-98's only shipped model (`yields`; the PC
  tower is retired for it). Sizes and sockets are the models repo's `nec/pc98`. np2kai is its core.
- **Drive 1 is the machine's slot**, a 5.25-inch one (`FLOPPY_525_SYSTEMS`). Its lever is EJECT: level, it
  lets the disk out; it turns down behind one. **Drive 2 is drawn only**, and neither drive's lamp nor the
  DISK lamp lights: the core reports no access.
- **Disks are changed while it runs** by `AttachUnitImage` on the core's disk control, which its
  `np2kai_drive` option points at FDD1 (`ForcedCoreOptions.np2kai_machine`). The core's own eject only sets
  a flag, so a disk taken out is a path where nothing is put in (`Pc98Machine.no_disk_path`). A hard disk
  image waits for the next start.
- **The keyboard is a unit on a lead** (`pc98_keyboard`, `UnitKeyboard`): 106 keys, codes from np2kai's
  106-key table. **CAPS stays down until pressed again and is sent as held** (`UnitKeyboard.LOCKING`), with
  its lamp. vf1 to vf5, KANA and the keypad's comma have no code in the core: they move and send nothing.
- **F12 and a third mouse button open np2kai's own menu, so neither reaches it**, from any keyboard or
  mouse (`core_key_code`, `RetroSystem._core_mouse`). A PC keyboard's ` types @.
- **The mouse** (`Pc98Mouse`, `pc98_controller`) is the one thing MOUSE takes: `native_ports` is 1.
- **Drawn and not wired**: DIGITAL RGB, RS-232C, PRINTER, 1MB FLOPPY DISK, the two AC outlets, the CLOCK
  slide. Where the loudspeaker is was not found; it is put behind the front's grooves.
- Tests: `pc98_tests`; pictures by `DevTools/models/pc98_model_probe`. **Everything about the core is read
  from its source, not run.** The core itself, a disk, a headset, a Quest and netplay are OWED.

## The Sharp X68000 (2026-12-27)

- `sharp_x68000_primitive` (`RetroSystemModelSharpX68000`) is the X68000's only shipped model (`yields`;
  the PC tower is retired for it). Sizes and sockets are the models repo's `sharp/x68000`.
- **Two drives read at once.** Drive 0 is the machine's own slot, whose disk is the content; drive 1 is a
  `SecondDrive`, its disk a second medium (`second_drive_media` in the save). px68k has one tray and an
  option naming the drive it is, so every change is the option, then the tray's call. A disk in drive 1
  alone starts the machine with no content and goes in once the core is up. **Never put in an empty path
  to take a disk out**: the core does not check it.
- **The keyboard is a unit** (`x68000_keyboard`, 113 keys) on the KEYBOARD socket. Keys a PC's keyboard
  lacks have codes of their own (`0x5800` + the scan code) that `OWN_KEYS` turns into the chord px68k
  listens for; COMPOSE is let go 0.05 s late. COPY has nothing to say to the core. Seven keys have lamps.
- **The mouse** (`X68000Mouse`) plugs into MOUSE and drives port 0 beside JOYSTICK 1, which is where px68k
  reads it whatever the port is said to hold. The real one turns over into a trackball; this one does not.
- Two joystick ports, DE-9, one at the front and one at the back; the count is fixed by the model.
- **Drawn and not wired**: INTERRUPT, HD BUSY, TIMER, TV CONTROL and the expansion slots. The
  keyboard's own two mouse sockets are not built.
- Tests: `x68000_tests`; on the real core `DevTools/cores/x68000_probe`, one leg a run, with
  `DevTools/cores/x68000_test_media.py`'s own boot disks. All five legs passed 2026-12-27: a start from
  either drive, both read at once, disks changed while it runs, RESET, keys, the mouse beside a joystick.
  **With no disk, px68k stops at "an error occurred, please reset" on the first machine's ROM** (`iplrom.dat`
  1.0; the core alone does it too); on the later ones it asks for a disk. A disk and RESET start it either way.
  A commercial game, a headset, a Quest and netplay are OWED.

## The Fujitsu FM TOWNS model 20F (2026-12-27)

- `fmtowns20f_primitive` (`RetroSystemModelFmTowns20F`) is the FM TOWNS' only shipped model (`yields`; the PC
  tower is retired for it). Sizes and sockets are the models repo's `fujitsu/fmtowns`. Geartowns is its core.
- **Two media, one at a time.** The machine's slot is the CD spindle behind the door: OPEN drops the door 40
  degrees, a CD stands upright on it, and the door is shut by hand. Drive 0 is a 3.5-inch zone of the model's
  own (`floppy_zone`). A game is a CD or a disk by its file (`MediaForm`), and a disk is sized as one though the
  system's usual medium is a CD (`Cartridge._has_box_size`). A CD and a disk together are not started.
- **Disks are changed while it runs** through the core's disk control. Drive 0's button stands out 5 mm behind
  a disk and lets it out. **Drive 1 is drawn only**, and the drive lamps do not light: the core reports no access.
- **The keyboard is a unit on a lead** (`fmtowns_keyboard`, `UnitKeyboard`): 117 keys. Thirteen have no code in
  the core (`DUMB_KEYS` in the suite): they move and send nothing. The core's layout option is held at `jis`.
- **PAD & MOUSE 1 and 2** (`fmtowns_controller`) take `FmTownsPad` and `FmTownsMouse`, behind covers that come
  off. The core reads one mouse, always from the port it is told of; a middle click does not reach it.
- **Drawn and not wired**: MIC, EXT-FDD, PRINTER, RS-232C, SCSI, the card flap, the AC outlet, AUDIO IN.
- Tests: `fmtowns_tests`; pictures by `DevTools/models/fmtowns_model_probe`. **Everything about the core is read
  from its source, not run.** The core itself, a CD, a disk, a headset, a Quest and netplay are OWED.
