# VTech V.Flash

Added 2027-01-01. VTech's V.Flash (2006; V.Smile Pro in Europe): plain stand-ins at the sizes of the RetroXR-models ones
(`vtech/vflash`, from photographs). The detailed models are mods (`xenu.vflash`, `xenu.vflashpad`, `xenu.vdisc`), which
wear these and add no behavior.

| | |
|---|---|
| systemid | `vflash` |
| core | `flashem` |
| console | `vflash_primitive` (`yields`), `RetroSystemModelVFlash` on `RetroSystemModelStandIn` ([hyperscan.md](hyperscan.md)) |
| pad | `vflash_controller`, `VFlashController`, two ports |
| game | `RetroVDisc` (`v_disc.tscn`): a 12 cm disc in a caddy it never leaves |
| adapter | `vflash_ac_adapter`: 9 V, a 5.5 x 2.1 barrel; the plug's size is not known |

- **The lid and the tray.** EJECT swings the lid up 51 degrees and the tray after it; a hand can work the lid. The V.Disc
  lies in the tray and rides it. Only a V.Disc goes in.
- **ON and OFF are two buttons.** ON does nothing while the machine runs. **RESTART** switches off and on: the core has no
  reset (`reset_is_power_cycle`).
- **The strip** is FlashEm's keyboard: 5 PLAY, 6 STOP, 7 NEXT, 8 and 9 the volume. Its LED 0 is ON's lamp, LED 1 PLAY's.
- **The pad**: the stick on the d-pad, A red, B yellow, X green, Y blue, START ENTER, SELECT EXIT, L2 HELP, R2 MENU.
- **A V.Disc has no case**: `GameCase.NO_CASE` keeps the card from offering one. `RetroVDisc` leaves the group `case_disc`.
  The caddy is a child `Shell`; a mod puts its own there before the disc is ready.
- The A/V lead is the game's captive composite one: the round 4-pin plug was this console's only. The microphone, its
  switch and the memory card are for show. The headphone jack works.
- **Not run here with the core or a game.**

`Tests/vflash_tests.tscn`.
