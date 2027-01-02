# Casio Loopy

Added 2027-01-01. Plain stand-ins at the sizes of the RetroXR-models ones (`casio/loopy`, from photographs). The detailed
models are mods (`xenu.loopy`, `xenu.loopypad`, `xenu.loopymouse`, `xenu.loopycart`), which wear these and add no behavior.

| | |
|---|---|
| systemid | `loopy` |
| core | `gloopy` |
| console | `loopy_primitive` (`yields`), `RetroSystemModelLoopy` on the anchored base ([supracan.md](supracan.md)) |
| pad | `loopy_controller`, `LoopyController` |
| mouse | `console_mouse:loopy` ([console-mice.md](console-mice.md)) |
| cartridge | 117.5 x 100.18 x 16.58 mm (`MediaDimensions`) |
| adapter | `loopy_ac_adapter`: 24 V, a 5.5 x 2.1 barrel; the plug's size is not known |

- **POWER** slides, back for ON. **EJECT** lifts the cartridge out; the slot's lid turns down as one goes in.
- **One port.** The pad or the mouse goes in it. Gloopy has to be told which at the start, by a core option:
  `ForcedCoreOptions.loopy_mouse`, set from what is in the port (`system.gd` `refresh_loopy_mouse_option`).
- **The pad's bits** are crossed, as Gloopy reads them: A on RetroPad B, B on A, C on Y, D on X.
- **The printer is for show**: its door, OPEN, the cutter and CONTRAST do nothing. Gloopy writes a printed seal as a
  picture in the save folder; the game does not fetch it.
- Firmware is the core's own list. **Not run here with the core or a game.**

`Tests/loopy_tests.tscn`; the mouse is in `console_mouse_tests`.
