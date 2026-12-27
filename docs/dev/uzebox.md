# Uzebox

Added 2026-12-26. Plain stand-ins at the real sizes: a board with blocks for its chips, using nothing from the project's
own (GPL) files. The detailed models are mods (RetroXR-models `uzebox/uzebox`: `xenu.uzebox`, `xenu.uzeboxcard`,
`xenu.uzenet`), which wear these and add no behavior. The base class is described in [supracan.md](supracan.md).

| | |
|---|---|
| systemid | `uzebox` |
| core | `uzem` |
| console | model `uzebox_primitive` (`yields`), `RetroSystemModelUzebox`: a bare board on four feet |
| pads | the Super NES's: its two sockets are `snes_controller` |
| media | an SD card, 24 x 32 x 2.1 mm (`MediaDimensions`), face up into the holder from behind |
| module | expansion `uzenet_module`, on the EXT header (socket `uzebox_ext`) |
| adapter | `uzebox_ac_adapter`: 9 V, center positive. A plain one |

## How it works

- **The Uzenet module is shown only**: the core has no network, so the module changes nothing a game is given.
- **Mono**: one yellow and one red jack, so its lead is the Mono Composite Cable. S-Video is beside them.
- The ISP header takes nothing.
