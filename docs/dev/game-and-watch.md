# §2u⁵ — Nintendo's Game & Watches

Added 2026-12-25. The sixteen units the libretro `gw` core has a game for, as plain stand-ins built of boxes and
rods. The detailed ones are a mod (RetroXR-models `nintendo/game-watch`: `xenu.gameandwatch`), which wears the same
sixteen rows.

| | |
|---|---|
| systemid (ES-DE folder) | `gameandwatch` (`lcdgames` and `handheld_electronic` read as it: `SystemIds`) |
| core | `gw`, the buildbot's; a game is a `.mgw` |
| in the room | `game_and_watch_<unit>`, sixteen ids, all PERSISTED (`pr21` `mc25` `eg26` `tl28` `sp30` Wide Screen, `dk52` `jr55` `mw56` `tc58` Multi Screen, `sm91` `cj93` `tb94` `dc95` `mk96` Panorama, `cj71` `sm73` Table Top) |
| cells | two LR43 (Wide Screen), LR44 (Multi Screen, Panorama) or C (Table Top) |

**A unit is its game** (`OwnGame`, a row's `"games"`): the game's tile spawns the unit with the game sealed in it, and
that is the only place it comes from (not the Systems page). A game is known by its file's name, `(Nintendo, Multi
Screen)` part and all. The
core's other games are other makers' handhelds: they have no unit and are cards for the Primitive System, which the
card keeps for them (`SpawnCatalog`, `one_game_only`). The sixteen are not in the boot warm (`ModelWarmer`), and lend their
cells to no other machine of the platform (`PowerProfiles._base_for`).

**The game cannot be taken out**: a hand near a slot makes the slot drop what it holds before the thing itself can refuse,
so sealing shuts the SLOT to hands (`reach_gate`), not only the cartridge.

## Where things are

| | |
|---|---|
| `Scripts/Objects/system_models/game_and_watch_model.gd` | what every unit does: the picture, the controls, the lid, the bay (`RetroSystemModelGameAndWatch`) |
| `Scripts/Objects/system_models/game_and_watch_units.gd` | the table, one row a unit. **MADE**: never edit |
| `Scripts/Objects/system_models/game_and_watch_shell.gd` | builds a stand-in shell from its row |
| `Scenes/Objects/system_models/game_and_watch/` | a scene a unit. **MADE** |
| `Tools/gen/gen_game_and_watch.py` | makes both: how each family is put together of boxes and rods |
| `Tools/gen/game_and_watch_measures.json` | the sizes, colors, controls and screens it reads. **MADE** in RetroXR-models from the measured shells (`mods/tools/make_gameandwatch.py --game <this checkout>`) |

## How it plays

- **The picture.** The core draws the whole unit, buttons and all. Each screen shows its own part of that (`screens`)
  on its own mesh, which goes with the lid. A Panorama and a Table Top show it twice: on the panel, and in the mirror
  the player looks at. A Wide and a Multi Screen's LCD is lit by the room; the other two glow.
- **GAME A, GAME B, TIME** have no pad button in the core, only its pointer, which it reads on **port 2**: a press is a
  touch where the core draws that button. On a unit that is off, any of the three switches it on.
- **ACL**, the steel pin, is the power button: it is how a unit is switched off.
- **The lid** is a `VRHinge` that turns a node of its own (`LidDriver`) and the shell's pivots follow it, since a
  Panorama's mirror and lid turn together and not in proportion.
- **The battery door** is a cover (`game_and_watch_<unit>_battery_cover`, saved) and the cells sit in `CellSlots`.

## A detailed shell

A mod overrides the row in place, with a scene of a script that extends `RetroSystemModelGameAndWatch`, its `unit` set
and its model as the child `Shell`. The model's nodes carry the stand-in's names: `Shell`, `Lid`, `MirrorPlate`,
`Screen…`, `Button_…`, `DPad`, `Rocker…`, `Stick`, `BatteryCover`, each under a pivot of its own name with `Pivot`
after it where it moves, and `Cell1Pivot`, `Cell2Pivot`. +X is the player's right, +Y the top edge, +Z out of the face.
`_shell_row()` gives what is that shell's own: `acl`, `plus`, `body`, `pointer`, `lid` (the head of
`game_and_watch_units.gd` says what each is).

## Checked, and owed

`game_and_watch_tests` holds every unit to its table; `own_game_tests` the sealed game. All sixteen were run on the real
core on Linux, the stand-ins and the mod's shells (RetroXR-models `mods/probes/gameandwatchplay_probe`). OWED: a headset,
a Quest, two peers.
